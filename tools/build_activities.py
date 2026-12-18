"""Builds scripts/lib/completionist_activities.luau: stunts, meditation, races and the other activities.
usage: build_activities.py <extract folder> <out.luau>
Jumps, meditation and labs come from the game's own map data. Bridges, knife flights and the
venues come from GTAVIMap and Map Blips (see CREDITS.md)."""
import json, os, re, sys
ex, outp = sys.argv[1:3]
J = lambda *p: json.load(open(os.path.join(ex, *p), encoding="utf8"))
def joaat(s):
    h = 0
    for c in s.lower().encode(): h = (h + c) & 0xFFFFFFFF; h = (h + (h << 10)) & 0xFFFFFFFF; h ^= h >> 6
    h = (h + (h << 3)) & 0xFFFFFFFF; h ^= h >> 11; return (h + (h << 15)) & 0xFFFFFFFF
marks = lambda f, key: next(s["markers"] for s in J("thirdparty", "jr", f + ".json") if s["key"] == key)
xyz = lambda m: (m["x"], m["y"], m["z"])
by_pos = lambda v: sorted(v, key=lambda i: (i["at"][0], i["at"][1]))
hid = lambda m: int(m["key"].split("_")[-1], 16)

# Stunt jumps: our ramp, the challenge the game shows for it
ours = {o["stat"]: o for o in J("shapes", "jump_points.json")}
def challenge(t):
    chain = re.match(r"Chain both jumps ?(.*)", t)
    if chain: return "Chain both jumps " + chain.group(1)
    t = re.sub(r"^Land (the|your) jump ?", "", re.sub(r"^Land (an? (?:double )?(?:front|back) ?flip)", r"\1", t))
    t = re.sub(r"a vehicle from the (\w+?)s? category", lambda m: f"a {m.group(1).lower()} vehicle" if m.group(1) == "Muscle" else f"a {m.group(1).lower()}", t)
    t = t.replace("a law enforcement vehicle with the siren on", "a police car with the siren on").replace("using a personal vehicle", "in your own vehicle")
    return t[0].upper() + t[1:]
jumps = []
for m in marks("native-stunt-jumps", "native_stunt_jumps"):
    it = m["checklist"][0]["items"][0]; stat = int(it["key"].split("_")[-1], 16)
    o = ours.get(stat)
    at = min(o["at"], key=lambda p: (p[0] - m["x"]) ** 2 + (p[1] - m["y"]) ** 2) if o else xyz(m)
    jumps.append(dict(at=at, stat=[stat], note="Challenge: " + challenge(it["label"])))
base = [dict(at=o["at"][0], stat=[o["stat"]]) for o in ours.values() if o["kind"] == "base"]
flights = lambda key: [dict(at=xyz(m), stat=[hid(m)]) for m in marks("native-aerial-stunts", key)]
bridges, knives = flights("native_under_bridges"), flights("native_knife_flights")

# Meditation: each place counts once for Lucia and once for Jason
SIT = [("Swamp", "On the dock by the lookout tower in Buckskin Swamp."), ("Water Wheel", "By the old water wheel at the ruined paper mill in Moreau."),
       ("Waterfall", "Riverbank above the waterfall, northwest of Tallaloko."), ("Seaside", "Rocks on the beach east of Waning Sands."),
       ("Red Rocks", "Where the railway crosses the highway in Manifest Canyon."), ("Jutting Cliff", "Cliff by a tower over the mine in Mount Kalaga."),
       ("Worn Stone", "Emerald River bank at Camp Moonflower."), ("Smooth Sand", "Sandbar off the west coast of Capri. Take a boat.")]
place = {m["key"]: xyz(m) for m in marks("native-catalog-locations", "native_meditations")}
sit = [dict(at=place["meditation_" + n.lower().replace(" ", "_")], name=n, note=h, both=True,
            stat=[joaat(f"meditationspot_lucia_{i:02d}"), joaat(f"meditationspot_jason_{i:02d}")]) for i, (n, h) in enumerate(SIT, 1)]
sit.append(dict(at=place["meditation_learn_together"], name="Learn to Meditate", stat=[joaat("meditationspot_lucia_tutorial_01")], note="Only if you skipped it at Jason's house in chapter 1."))
sit.append(dict(at=place["meditation_ascent"], name="Ascent", stat=[joaat("meditationspot_outro")], note="Stone circle on Mount Kalaga. Opens after the others."))

# Venues
tsv = {}
for line in open(os.path.join(ex, "thirdparty", "mapblips_locations.tsv"), encoding="utf8"):
    f = line.rstrip("\n").split("\t"); tsv.setdefault(f[0], []).append(dict(at=tuple(map(float, f[2:5])), name=f[1]))
def venues(k, strip="", keep=lambda n: True):
    return [dict(v, name=re.sub(strip, "", v["name"]) if strip else v["name"]) for v in tsv[k] if keep(v["name"])]
trial = lambda n: bool(re.search(r"Trial|Stunt Run", n))
golf = venues("golf", "", lambda n: "Mini" in n or "Adventure" in n or "Dino" in n)
for g in golf:
    if "Dino" in g["name"]: g["note"] = "Players say this one is abandoned."
books = venues("books", r"^Reading - ", lambda n: not n.startswith("Book swap"))
for b in books: b["name"] = b["name"].replace("¡", "").replace("ê", "e")
watches = venues("watches", r"^Watch - ")
arcades = venues("arcades", r"^Arcade [Mm]achine ?\(?|\)$")
for a in arcades: a["name"] = a["name"] or None
# Machines that look like arcade machines but can't be played (found in game).
NOT_PLAYABLE = [(-284.1, -44.6)]
arcades = [a for a in arcades if not any(abs(a["at"][0] - x) < 2 and abs(a["at"][1] - y) < 2 for x, y in NOT_PLAYABLE)]

CATS = [("jump", "Stunt Jumps", "Jump", by_pos(jumps), 130, "completionstate"), ("base", "Base Jumps", "Base jump", by_pos(base), 25, "completionstate"),
        ("bridge", "Under the Bridge", "Bridge", by_pos(bridges), 202, "completionstate"), ("knife", "Knife Flights", "Gap", by_pos(knives), 40, "completionstate"),
        ("sit", "Meditation Spots", "Spot", sit, 10, "meditatedatspot"),
        ("race", "Races", "Race", venues("races", "", lambda n: not trial(n)), 17, None), ("trial", "Race Challenges", "Trial", venues("races", "", trial), 13, None),
        ("range", "Shooting Ranges", "Range", venues("ranges"), 16, None), ("drone", "Drone Trials", "Trial", venues("drones", r"^Top Fun Drones - "), 14, None),
        ("pool", "Pool Tables", "Table", venues("pool", r"^Pool - "), 17, None), ("golf", "Mini Golf", "Course", golf, 3, None),
        ("arcade", "Arcade Machines", "Arcade machine", arcades, 27, None), ("gym", "Gyms", "Gym", venues("gyms"), 10, None),
        ("playlist", "Playlists", "Playlist", [dict(at=p["at"]) for p in tsv["playlists"]], 7, None),
        ("book", "Books & Comics", "Book", books, 90, None), ("watch", "Luxury Watches", "Watch", watches, 39, None)]
LIVE = {"watch": 0x9050FF59}
q = lambda s: json.dumps(s, ensure_ascii=False)
out = ["--!strict", "-- Made by tools/build_activities.py. Each spot: { id, x, y, z, name?, note?, stat = what the game ticks }.", "return {"]
for cid, name, one, v, n, done in CATS:
    assert len(v) == n, (cid, len(v), n)
    ids = set()
    out.append(f"{{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, " + (f"done = {q(done)}, " if done else "") + (f"live = {{ {LIVE[cid]:#x} }}, " if cid in LIVE else "") + "spots = {")
    for s in v:
        i = f"s{s['stat'][0]:08x}" if s.get("stat") else f"{cid}-{round(s['at'][0])}-{round(s['at'][1])}"
        while i in ids: i += "b"
        ids.add(i)
        row = [q(i)] + [f"{a:.1f}" for a in s["at"]] + ([q(s["name"])] if s.get("name") else [])
        if s.get("stat"): row.append("stat = { " + ", ".join(f"{a:#x}" for a in s["stat"]) + " }")
        if s.get("both"): row.append("both = true")
        if s.get("note"): row.append("note = " + q(s["note"]))
        out.append("{ " + ", ".join(row) + " },")
    out.append("} },")
out.append("} :: { any }")
open(outp, "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
print(sum(c[4] for c in CATS), "spots,", os.path.getsize(outp), "bytes")
