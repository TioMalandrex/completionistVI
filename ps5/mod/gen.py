"""Makes build/gen.cpp: the scripts (compiled) and the game functions they call.
usage: gen.py <luau-compile> <VISE scripts/lib folder, with ui_kit_atlas.png> <build folder>"""
import re, struct, subprocess, sys, zlib
from pathlib import Path

compiler, kit, build = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
here = Path(__file__).resolve().parent
mod = here.parent.parent / "scripts"

# Every module the mod asks for, and the ones those ask for.
files = {"prelude": here / "prelude.luau", "completionist": mod / "completionist.luau"}
todo, sources = list(files), {}
while todo:
    name = todo.pop()
    sources[name] = files[name].read_text("utf8")
    if name == "prelude":
        continue
    for m in re.findall(r"""require[\s(,]*["']([\w./@]+)["']""", sources[name]):
        m = m.split("/")[-1]
        path = next((p for p in (mod / "lib" / f"{m}.luau", kit / f"{m}.luau") if p.exists()), None)
        if path and m not in files:
            files[m] = path
            todo.append(m)

out = ['#include "mod.h"\n']
rows, load = [], bytearray()
def put(data): # into the load; returns where
    load.extend(bytes(-len(load) % 16))
    load.extend(data)
    return len(load) - len(data)

for name in sorted(files):
    code = subprocess.run([compiler, "--binary", "-O2", "-g1", str(files[name])], capture_output=True, check=True).stdout
    if not code or code[0] == 0:
        sys.exit(f"{name}: {code[1:200]!r}")
    rows.append(f'    {{"{name}", {put(code)}, {len(code)}}},')
assert len(rows) <= 64 # asked[] in mod.cpp
out.append("const struct script scripts[] = {\n" + "\n".join(rows) + f"\n}};\nconst uint32_t scripts_n = {len(rows)};\n")

def fnv(s):
    h = 0xCBF29CE484222325
    for b in s.encode():
        h = ((h ^ b) * 0x100000001B3) & (2**64 - 1)
    return h

# The letter sheet: PNG to runs of equal pixels (u8 length - 1, then how solid it is). The colour is always white.
def png(path):
    d, at, data = path.read_bytes(), 8, b""
    while at < len(d):
        n, kind = struct.unpack_from(">I4s", d, at)
        if kind == b"IHDR":
            w, h, depth, colour, _, _, lace = struct.unpack_from(">IIBBBBB", d, at + 8)
            assert (depth, colour, lace) == (8, 6, 0), "the sheet must be plain RGBA"
        elif kind == b"IDAT":
            data += d[at + 8:at + 8 + n]
        at += 12 + n
    data, line, out, at = zlib.decompress(data), bytearray(w * 4), bytearray(), 0
    for _ in range(h):
        f, row = data[at], bytearray(data[at + 1:at + 1 + w * 4])
        at += 1 + w * 4
        if f == 2:
            row = bytearray((a + b) & 255 for a, b in zip(row, line))
        elif f:
            for i in range(len(row)):
                a, b, c = (row[i - 4], line[i], line[i - 4]) if i >= 4 else (0, line[i], 0)
                if f == 1:
                    p = a
                elif f == 3:
                    p = (a + b) // 2
                else:
                    e = a + b - c
                    p = min((abs(e - a), 0, a), (abs(e - b), 1, b), (abs(e - c), 2, c))[2]
                row[i] = (row[i] + p) & 255
        out += row
        line = row
    return w, h, bytes(out)

w, h, pixels = png(kit / "ui_kit_atlas.png")
assert (w, h) == (2048, 1024)
pixels = bytearray(pixels[3::4])
# The menu's own picture goes into the empty rows under the letters (prelude.luau says where).
aw, ah, art = png(mod / "lib" / "completionist_art.png")
ART_AT = 920
assert aw == w and ART_AT + ah <= h and not any(pixels[(ART_AT - 4) * w:]), "no room for the menu's picture"
pixels[ART_AT * w:(ART_AT + ah) * w] = art[3::4]
runs, i = bytearray(), 0
while i < len(pixels):
    n = 1
    while n < 256 and i + n < len(pixels) and pixels[i + n] == pixels[i]:
        n += 1
    runs += bytes((n - 1, pixels[i]))
    i += n
(build / "sheet.bin").write_bytes(runs)
out.append(f"const uint32_t sheet_at = {put(runs)}, sheet_n = {len(runs)};\n")
(build / "load.bin").write_bytes(load)

natives = [l.split() for l in (here / "natives.txt").read_text().splitlines() if l and l[0] != "#"]
natives = [(n, int(h, 16), int(r, 16)) for n, h, r in natives]
for what, key in (("name", lambda n: fnv(n[0])), ("hash", lambda n: n[1])):
    out.append(f"const struct native natives_by_{what}[] = {{\n" +
               "\n".join(f"    {{{key(n):#x}ull, {n[1]:#x}ull, {n[2]:#x}}}, // {n[0]}" for n in sorted(natives, key=key)) +
               f"\n}};\nconst uint32_t natives_by_{what}_n = {len(natives)};\n")
(build / "gen.cpp").write_text("\n".join(out), "utf8")
used = set(re.findall(r'"([A-Z_0-9]+::[A-Z_0-9]+)"', "".join(v for k, v in sources.items())))
missing = sorted(n for n in used if n not in {n[0] for n in natives})
print(len(files), "modules,", len(load), "bytes to load,", len(natives), "game functions; not on PS5:", " ".join(missing) or "none")
