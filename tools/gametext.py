"""Reads the game's extracted text tables (.zldbmt): {joaat(key): text}."""
import os, struct

def joaat(t):
    h = 0
    for c in t.lower().encode(): h = (h + c) & 0xffffffff; h = (h + (h << 10)) & 0xffffffff; h ^= h >> 6
    h = (h + (h << 3)) & 0xffffffff; h ^= h >> 11
    return (h + (h << 15)) & 0xffffffff

def read(path, slip=None):
    """slip: from this text number on, the numbers are one too high (seen in the main table, at about 22700)."""
    b = open(path, "rb").read(); n = len(b) // 8; Q = struct.unpack_from(f"<{n}Q", b)
    ptr = lambda v: v - 0x50000000 if 0x50000060 <= v < 0x50000000 + len(b) else None
    for i in range(n - 2):
        if Q[i] & 0xffffffff != 0x101 or not ptr(Q[i + 1]): continue
        size, at = Q[i] >> 32, ptr(Q[i + 1])
        if size == 0 or size % 0x110 or at + size > len(b): continue
        strings, j = [], i + 2
        while j + 1 < n and Q[j] & 0xffffffff == 0x10 and ptr(Q[j + 1]):
            s = b[ptr(Q[j + 1]):ptr(Q[j + 1]) + (Q[j] >> 32)].rstrip(b"\0").split(b"\0"); strings += s; j += 2
        out = {}
        for g in range(at, at + size, 0x110):
            for k in range(16):
                if b[g + k] < 0x80:
                    key, v = struct.unpack_from("<QQ", b, g + 16 + 16 * k)
                    v = (v >> 24) - (1 if slip and v >> 24 >= slip else 0)
                    if v < len(strings): out[key] = strings[v].decode("utf8", "replace")
        return out
    return {}

def folder(d):
    t = {}
    for f in sorted(os.listdir(d)):
        p = os.path.join(d, f)
        if f.endswith(".zldbmt") and os.path.isfile(p):
            for k, v in read(p).items(): t.setdefault(k, v)
    return t
