"""Builds scripts/lib/completionist_data.luau from the map pins.
usage: build_data.py <pins.json> <cards.json> <out.luau> [<state.json> <seed_out.json>]
The optional second pair writes the ids a save already has (personal, never shipped)."""
import json, sys
CATS = [  # id, name, one item, hint
 ("card", "Cards", "Card", "Collectible trading cards."),
 ("flamingo", "Flamingos", "Flamingo", "Shoot the pink ones with a black and white beak."),
 ("hoop", "Hoops", "Hoop", "Score one basket at each hoop."),
 ("doubloon", "Doubloons", "Doubloon", "Gold doubloons, most of them under water."),
 ("ocio", "Ocio Wreck", "Ocio doubloon", "Doubloons of the N.S. del Ocio wreck."),
 ("meteorite", "Meteorites", "Meteorite", "Probable spots taken from the map data."),
 ("stickup", "Stick Ups", "Store", "Rob stores, fast food and liquor shops."),
 ("smash", "Smash 'n' Grabs", "Shop", "Pawn shops and jewellers. Empty the back room safe."),
 ("bank", "Bank Jobs", "Bank", "Take the cash drawer and the safe."),
 ("payday", "Payday Loans", "Payday loan", "Opens after Credit Check in chapter 3."),
 ("gang", "Gang Operations", "Gang operation", "Take every valuable on the first run."),
]
# The game's own collectable categories, for its live found counts (probed in game, build 1.0.2.1).
LIVE = {"flamingo": [0x66D7B9DD], "hoop": [0xAEDA7008], "doubloon": [0x2F6D591B], "meteorite": [0x6F99FAD6, 0x364E85A0]}
def q(s): return '"' + s.replace("¡", "").replace("\\", "\\\\").replace('"', '\\"') + '"'
pins = json.load(open(sys.argv[1], encoding="utf8"))
if isinstance(pins, dict): pins = pins["pins"]
by = {}
# lab: those are the Kitty Litter labs, made from the map by build_extra.py
# card: all 480, with the game's ids, come from cards.json
pins = [p for p in pins if p["c"] not in ("lab", "card")] + [{"c": "card", **p} for p in json.load(open(sys.argv[2], encoding="utf8"))]
# four under water that the map data pass missed (positions: Map Blips)
for x, y, z in ((840.7, 5491.1, -29.3), (-9682.9, 3351.9, -30.5), (-7625.2, -4805.7, -25.0), (-1445.2, -6873.3, -38.9)):
    pins.append({"c": "meteorite", "i": f"m-{x:.0f}-{y:.0f}", "x": x, "y": y, "z": z})
for p in pins: by.setdefault(p["c"], []).append(p)
assert set(by) == {c[0] for c in CATS}, set(by) ^ {c[0] for c in CATS}
# a card that lies in a safe with a known code
CODES = json.load(open(sys.argv[2].replace("cards.json", "safe_codes.json")))
for p in pins:
    c = next((s[3] for s in CODES if p["c"] == "card" and abs(p["x"] - s[0]) < 1.5 and abs(p["y"] - s[1]) < 1.5 and abs(p["z"] - s[2]) < 1.5), None)
    if c: p["set"] += ". In a safe."; p["code"] = c
print("cards in safes:", sum("In a safe" in p.get("set", "") for p in pins))
out = ["--!strict", "-- Made by tools/build_data.py. Each spot: { id, x, y, z, name?, key = the game's item, note? }.",
       "return {"]
for cid, name, one, hint in CATS:
    out.append(f"    {{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, hint = {q(hint)}, "
               + (f"live = {{ {', '.join(hex(h) for h in LIVE[cid])} }}, " if cid in LIVE else "") + "spots = {")
    for p in by[cid]:
        nm = p.get("nm") or (p.get("k") if cid == "gang" else None)
        out.append(f"{{ {q(p['i'])}, {p['x']}, {p['y']}, {p['z']}" + (f", {q(nm)}" if nm else "")
                   + (f", key = {int(p['k'], 16):#x}" if cid in ("card", "ocio") and p.get("k") else "")
                   + (f", note = {q('Set: ' + p['set'] + ('' if p.get('k') else '. Tick this one yourself.'))}" if p.get("set") else "") + (f", code = {q(p['code'])}" if p.get("code") else "") + " },")
    out.append("    } },")
out.append("} :: { any }")
open(sys.argv[3], "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
print(sum(map(len, by.values())), "spots")
if len(sys.argv) > 5:
    s = json.load(open(sys.argv[4], encoding="utf8")); keys = set()
    for k in ("cards", "ocio"): keys |= set(s["collect"][k].get("keys", []))
    items = {i["k"]: i for i in s["items"]}
    line = {"gang": "line-gangs", "bank": "line-bankjobs", "smash": "line-smashngrabs", "stickup": "line-stickups"}
    for k in items:
        if "payday" in k: line["payday"] = k
        if "lab" in k and k.startswith("line-"): line["lab"] = k
    found = {}
    for p in pins:
        hit = p["c"] in ("card", "ocio") and p.get("k") in keys
        if p["c"] == "gang" and items["line-gangs"].get("done"): hit = True
        if p["c"] in line:
            for x in items[line[p["c"]]].get("s") or []:
                same = x["t"] == p.get("k") if p["c"] == "gang" else x["h"] == p.get("k") if x.get("h") else x["t"] == p.get("nm")
                hit = hit or (same and bool(x.get("d")))
        if hit: found[p["i"]] = True
    json.dump(found, open(sys.argv[5], "w"))
    from collections import Counter
    print("already found:", Counter(p["c"] for p in pins if p["i"] in found))
