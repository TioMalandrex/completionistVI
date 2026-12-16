"""Builds scripts/lib/completionist_extra.luau from the game's own map data.
usage: build_extra.py <extract folder> <collect_flat.json> <out.luau>"""
import json, os, re, sys
ex, flatp, outp = sys.argv[1:4]
pts = {}; art = []; magpts = {}
for line in open(os.path.join(ex, "points.jsonl"), encoding="utf8"):
    for p in json.loads(line)["points"]:
        t = p[0].upper()
        if t == "0X11F23F70": pts[int(p[1], 16)] = p[2:5]
        elif t == "0X4D0F7897": magpts[int(p[1], 16)] = p[2:5]
        elif t == "0X9D98C002": art.append((int(p[1], 16), p[2:5], None))
items = {}
for _, _, x in json.load(open(flatp)):
    if "Name" not in x or "Category" not in x: continue
    k = int(x["Name"], 16)
    if k not in pts: continue
    # where the game wants you to stand, if it says so
    at = next((c["Data"][:3] for c in x.get("CustomData") or [] if c["Id"] == "0x154D9B47"), None)
    items.setdefault(x["Category"], []).append((k, at if at and abs(at[0]) + abs(at[1]) > 1 else pts[k]))
# Magazines: the game's item list, with Map Blips' spots for the nine it keeps elsewhere
mags = {}
for line in open(os.path.join(ex, "thirdparty", "mapblips_locations.tsv"), encoding="utf8"):
    f = line.rstrip("\n").split("\t")
    if f[0] == "magazines": mags[f[1]] = [float(v) for v in f[2:5]]
MAGS = {"0xB4E7CCCF": None, "0xFA0E6F9A": "Lucia", "0xB04BDC3A": "Jason"}
style, seen = [], dict.fromkeys(MAGS, 0)
for _, _, x in json.load(open(flatp)):
    c = x.get("Category")
    if c not in MAGS or "Name" not in x: continue
    k = int(x["Name"], 16); seen[c] += 1
    if MAGS[c]:
        full = next(n for n in mags if re.match(rf"Style - Magazine {seen[c]} \({MAGS[c]}[,)]", n))
        name = f"Style, {MAGS[c]}" + (", hair" if "Hair" in full else "") + f" {seen[c]}"
    else:
        near = [n for n, p in mags.items() if k in magpts and abs(p[0] - magpts[k][0]) + abs(p[1] - magpts[k][1]) < 2]
        full, name = (near or [None])[0], None
    style.append([k, full, name])
left = [n for n in mags if n not in {s[1] for s in style}]
for s in style:
    if s[1] is None: assert len(left) == 1, left; s[1] = left.pop()
style = [(k, mags[f], n or "Tattoo, " + re.sub(r"^Magazine - (Tattoo Magazine - )?", "", f)) for k, f, n in style]
assert len(style) == 45
by_pos = lambda v: sorted(v, key=lambda i: (i[1][0], i[1][1]))
def named(cat, one): return [(k, p, f"{one} {n}") for n, (k, p) in enumerate(by_pos(items[cat]), 1)]
tags = named("0xEDA00091", "No Flusher Tag")
waink = (named("0x8251E323", "Landmark") + named("0x7095A553", "Sign") + named("0x8ED74522", "Statue")
         + named("0x96B35BDD", "Billboard") + tags)
MURALS = {0x59818DA8: "Loophole Architecture", 0x9C16F4D0: "Extraction Service", 0x8AC4522B: "Compliance Theater",
          0xC18EBFBF: "Privatized Pains", 0xAE5F1960: "You Signed the Terms"}
murals = [(k, p, MURALS[k]) for k, p in by_pos(items["0xC8922BEB"])]
under = [(k, p, None) for k, p in by_pos(items["0x3C1FF692"])]
# Kitty Litter labs: the middle of each lab's interior
labs = {}
for line in open(os.path.join(ex, "placements_all.bin.maps.tsv"), encoding="utf8"):
    f = line.split("\t")
    m = re.match(r"(\w+?_\d+c?)_\1_druglab_intact_int_interior_int_drg_\d_gfa_bespoke_milo_\.zmap$", f[0])
    if m:
        b = [float(v) for v in re.findall(r"-?\d+\.\d+", f[2])]
        labs[m.group(1)] = [(b[i] + b[i + 3]) / 2 for i in range(3)]
assert (len(labs), len(waink), len(tags), len(murals), len(under)) == (20, 108, 15, 5, 33), (len(labs), len(waink), len(tags), len(murals), len(under))
gangs = {g["name"]: g for g in json.load(open(os.path.join(ex, "gang_ops.json"), encoding="utf8"))}
drugs = ["La Perle Trap House", "Southside Trap House", "Stash House", "Weed Grow", "Industrial Weed Grow"]
CATS = [("art", "Street Art", "Art piece", by_pos(art)), ("style", "Magazines", "Magazine", by_pos(style)),
        ("waink", "WAiNK Locations", "Scan", waink), ("tag", "No Flusher Tags", "Tag", tags),
        ("mural", "1010 Murals", "Mural", murals), ("underwater", "Underwater Finds", "Find", under)]
q = lambda s: '"' + s + '"'
out = ["--!strict", "-- Made by tools/build_extra.py. Each spot: { id, x, y, z, name?, key = the game's item }.", "return {"]
for cid, name, one, v in CATS:
    ids = set(); out.append(f"{{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, spots = {{")
    for k, p, *n in v:
        i = f"k{k:08x}"; assert i not in ids; ids.add(i)
        out.append(f"{{ {q(i)}, {p[0]:.1f}, {p[1]:.1f}, {p[2]:.1f}, " + (f"{q(n[0])}, " if n and n[0] else "") + f"key = {k:#x} }},")
    out.append("} },"); print(cid, len(v))
out.append(f'{{ id = "kitty", name = "Kitty Litter Labs", one = "Lab", spots = {{')
state = json.load(open(os.path.join(ex, "lab_states.json")))  # name, and the burnt building that replaces a destroyed lab
assert set(state) == set(labs)
def title(n):
    place, kind = re.match(r"(\w+)(condo|lockup|trailer)$", n).groups()
    for a, b in (("laperle", "la perle"), ("littlecuba", "little cuba"), ("vicecity", "vice city"), ("vicedale", "vice-dale"),
                 ("north", "north "), ("south", "south "), ("east", "east "), ("west", "west "), ("central", "central ")):
        place = place.replace(a, b, 1) if place.startswith(a) or a == "laperle" else place
    return re.sub(r"\b[a-z]", lambda m: m.group().upper(), f"{place} {kind}".replace("  ", " "))
for a, p in sorted(labs.items()):
    out.append(f'{{ "l-{a}", {p[0]:.1f}, {p[1]:.1f}, {p[2]:.1f}, "{title(state[a]["name"])}", burnt = "{state[a]["burnt"]}" }},')
out.append("} },")
out.append('{ id = "drug", name = "Drug Labs", one = "Drug lab", spots = {')
for n in drugs:
    g = gangs[n]; out.append(f'{{ "g-{round(g["x"])}-{round(g["y"])}", {g["x"]}, {g["y"]}, 0, "{n}" }},')
out += ["} },", "} :: { any }"]
open(outp, "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
print("labs", len(labs), "bytes", os.path.getsize(outp))
