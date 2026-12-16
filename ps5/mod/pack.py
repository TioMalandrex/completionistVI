"""Turns the linked mod into what the loader places in the game: usage: pack.py <mod.so> <out.bin>
File: u32 size in memory, u32 bytes, u32 relocations, u32 imports, u32 at of mod_entry, next_lock, back, shared, then the bytes,
the relocations (u32 at, u32 value), and the imports (u32 at, then the name padded to 28 bytes)."""
import struct, sys

d = open(sys.argv[1], "rb").read()
shoff, = struct.unpack_from("<Q", d, 40)
phoff, = struct.unpack_from("<Q", d, 32)
phnum, _, shnum = struct.unpack_from("<HHH", d, 56)
mem = bytearray()
for i in range(phnum):
    t, _, off, va, _, fs, ms, _ = struct.unpack_from("<IIQQQQQQ", d, phoff + 56 * i)
    if t == 1:
        mem.extend(bytes(max(0, va + ms - len(mem))))
        mem[va:va + fs] = d[off:off + fs]
secs = [struct.unpack_from("<IIQQQQIIQQ", d, shoff + 64 * i) for i in range(shnum)]
dynsym = next(s for s in secs if s[1] == 11)
strs = secs[dynsym[6]][4]

def symbol(i):
    name, info, other, shndx, value, size = struct.unpack_from("<IBBHQQ", d, dynsym[4] + 24 * i)
    return d[strs + name:d.index(b"\0", strs + name)].decode(), shndx, value

names = {symbol(i)[0]: symbol(i)[2] for i in range(dynsym[5] // 24)}
relocs, imports = [], []
for s in secs:
    if s[1] != 4:
        continue
    for at in range(s[4], s[4] + s[5], 24):
        where, info, add = struct.unpack_from("<QQq", d, at)
        kind, sym = info & 0xFFFFFFFF, info >> 32
        if kind == 8:
            relocs.append((where, add))
        elif kind in (1, 6, 7):
            name, shndx, value = symbol(sym)
            if shndx:
                relocs.append((where, value + add))
            else:
                assert add == 0 and len(name) < 28, name
                imports.append((where, name))
        else:
            sys.exit(f"relocation type {kind}")
# The functions to run before anything else (run_constructors in game.cpp)
labels = secs[struct.unpack_from("<H", d, 62)[0]]
def label(s):
    return d[labels[4] + s[0]:].split(b"\0")[0]
ctors = [s for s in secs if label(s) == b".ctors"]
if len(ctors) != 1 or any(s[1] in (14, 15, 16) for s in secs):
    sys.exit("the constructors are not where expected")
ctors = ctors[0]
inits = ctors[5] // 8
where = names["constructors"]
assert all(any(r[0] == ctors[3] + 8 * i for r in relocs) for i in range(inits))
relocs.append((where, ctors[3]))
struct.pack_into("<Q", mem, where + 8, inits)
# The linker's own tables come first in memory. Nothing uses them in the game, so they stay out.
low = min(s[3] for s in secs if s[2] & 2 and s[1] in (1, 8)) & ~63
assert all(w >= low and v >= low for w, v in relocs) and all(w >= low for w, _ in imports)
mem = mem[low:]
relocs = [(w - low, v - low) for w, v in relocs]
imports = [(w - low, n) for w, n in imports]
names = {n: v - low for n, v in names.items()}
size = (len(mem) + 0x3FFF) & ~0x3FFF
if size > 0x40000:
    sys.exit(f"too big: {size} bytes")
used = len(mem.rstrip(b"\0"))
out = struct.pack("<8I", size, used, len(relocs), len(imports), names["mod_entry"], names["next_lock"], names["back"], names["shared"]) + mem[:used]
out += b"".join(struct.pack("<II", *r) for r in relocs) + b"".join(struct.pack("<I28s", a, n.encode()) for a, n in imports)
open(sys.argv[2], "wb").write(out)
print(f"{size} bytes in the game, {used} to send, {len(relocs)} relocations, {inits} constructors, imports: {' '.join(sorted({n for _, n in imports}))}")
