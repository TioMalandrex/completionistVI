"""Builds scripts/lib/completionist_animals.luau: where each animal lives, as circles to shade on the map.
usage: build_animals.py <extract folder> <out.luau>
The animal spots come from GTAVIMap's wildlife data (see CREDITS.md)."""
import collections, glob, json, math, os, sys
ex, outp = sys.argv[1:3]
jr = os.path.join(ex, "thirdparty", "jr")
text = json.load(open(os.path.join(jr, "en.json"), encoding="utf8"))
BIG, SMALL, MOST, SHARE = 350, 60, 24, 0.9   # circle sizes in metres, circles for one animal, part of its spots to cover
spots = {l.split("\t")[1].replace("Fishing - ", ""): tuple(map(float, l.split("\t")[2:5])) for l in open(os.path.join(ex, "thirdparty", "mapblips_locations.tsv"), encoding="utf8") if l.startswith("fishing\t")}
FISH = ("bass_", "bluegill", "barracuda", "catfish", "chubsucker", "cobia", "dolphinfish", "drum_", "eel_", "gar_", "grouper_tiger", "grouper_black", "grunt_", "herring_",
        "hogfish", "jack_", "lionfish", "mackerel", "parrotfish", "permit", "pickerel", "porgy", "salt_fish", "snapper", "snook", "spadefish", "sugarfish", "sunfish", "tarpon", "tuna")

HOT = {"Florida Gar": "Leonida Gar", "Blue Striped Grunt": "Bluestriped Grunt", "Red Northern Snapper": "Northern Red Snapper", "Sea Rock Bass": "Rock Sea Bass",
       "Spanish Mackerel": "Atlantic Spanish Mackerel", "Atlantic Herring": "Atlantic Thread Herring"}
spots = {HOT.get(k, k): v for k, v in spots.items()}

# The game's own name for an animal where it differs from the map data's.
ALIAS = dict(p.split(":") for p in """alligator_legendary:alligator_legendary_swamp bear_black_legendary:bear_americanblack_legendary bobcat_florida_rare_black:bobcat_rare_black
 caiman_spectacled_rare_albino:caiman_rare_albino cattle_holstein:group_holstein_cattle cobia:cobia_generic coyote_rare_black:coyote_rare_northernblack crab_stone:crab_floridastone
 crocodile_american_mutated:crocodile_mutated deer_whitetailed:group_deer_whitetailed,deer_whitetailed_female,deer_whitetailed_male dog_pitbullterrier:dog_americanpitbullterrier
 dog_poodle:dog_standardpoodle dolphin:dolphin_bottlenose,dolphin_shortbeakedcommon duck_mottled_mutated:duck_mutated duck_pekin:duck_americanpekin finch_americangold:finch_american_gold
 flamingo:flamingo_american fox_americanred_rare_golden:fox_rare_golden fox_gray_rare_black:fox_rare_black frog_greentree:frog_americangreentree gallinule_purple:gallinule_americanpurple
 ibis_americanwhite:ibis_whiteamerican killdeer:killdeer_generic manatee:manatee_florida monkey_capuchin:monkey_whiteheadedcapuchin mouse_house:mouse otter_river:otter_northamericanriver
 otter_river_rare_white:otter_rare_white owl_barn:owl_americanbarn owl_greathorned:owl_easterngreathorned panther_florida_rare_black:panther_rare_black parrot_amazonredcrowned:parrot_redcrowned
 peafowl_indian:peafowl_indian_male,peafowl_indian_female pelican_easternbrown_mutated:pelican_mutated permit:permit_generic raccoon_northern_rare_albino:raccoon_rare_albino
 seagull_americanherring:gull_americanherring seagull_americanherring_mutated:seagull_mutated seagull_laughing:gull_laughing shark_greathammerhead:shark_hammerhead
 sheep_gulfcoast:sheep_gulfcoast_female,sheep_gulfcoast_male snakes_corn:snake_corn snake_kingflorida:snake_floridaking snake_pythonburmese:snake_burmesepython tiger:tiger_bengal
 turkey_wild:turkey_floridawild turkey_wild_male_rare_white:turkey_male_rare_white turtle_snapping:turtle_floridasnapping turtle_softshell:turtle_floridasoftshell
 chicken_cubalaya:chicken_cubalaya,chicken_cubalaya_male""".split())

def joaat(t):
    h = 0
    for c in t.encode(): h = (h + c) & 0xffffffff; h = (h + (h << 10)) & 0xffffffff; h ^= h >> 6
    h = (h + (h << 3)) & 0xffffffff; h ^= h >> 11
    return (h + (h << 15)) & 0xffffffff

def keys(k): return ", ".join(f"{joaat('discoverable_name_' + n):#x}" for n in ALIAS.get(k, k).split(","))

def circles(P):
    left, out, total = list(P), [], len(P)
    while left and len(out) < MOST and total - len(left) < SHARE * total:
        grid = collections.Counter((math.floor(p[0] / 100), math.floor(p[1] / 100)) for p in left)
        near = lambda c: sum(grid.get((c[0] + x, c[1] + y), 0) for x in range(-3, 4) for y in range(-3, 4) if x * x + y * y <= 10)
        best = max(sorted(grid), key=near)
        c = ((best[0] + .5) * 100, (best[1] + .5) * 100)
        for _ in range(3):
            got = [p for p in left if math.dist(p[:2], c) <= BIG]
            if not got: break
            c = (sum(p[0] for p in got) / len(got), sum(p[1] for p in got) / len(got))
        got = [p for p in left if math.dist(p[:2], c) <= BIG]
        if not got: got = [min(left, key=lambda p: math.dist(p[:2], c))]; c = got[0][:2]
        d = sorted(math.dist(p[:2], c) for p in got)
        r = min(BIG, max(SMALL, d[int(len(d) * .95)] + 30)) if len(d) > 1 else SMALL
        z = sorted(p[2] for p in got)[len(got) // 2]
        out.append((c[0], c[1], z, r, len(got)))
        gone = set(map(id, got)); left = [p for p in left if id(p) not in gone]
    return out

def hours(d):
    """The times shared by nearly all its spots; None when they differ or are not known."""
    w = d.get("appearanceWindows") or {}
    c = collections.Counter(json.dumps(v) for v in w.values())
    if not c or c.most_common(1)[0][1] < 0.8 * len(d["positions"]): return None
    v = json.loads(c.most_common(1)[0][0])
    if len(v) != 1 or v[0] == [0, 1440]: return None
    t = lambda m: f"{m // 60 % 24:02d}:{m % 60:02d}"
    return f"{t(v[0][0])} to {t(v[0][1])}."

q = lambda s: json.dumps(s, ensure_ascii=False)
rows, fishes, n = [], [], 0
for f in sorted(glob.glob(os.path.join(jr, "wildlife", "*.json"))):
    k = os.path.basename(f)[:-5]
    d = json.load(open(f, encoding="utf8")); c = circles(d["positions"]); n += len(c)
    name = text["ui.wildlife." + k].split(" / ")[0] if k != "dolphin" else "Dolphins"
    if k.startswith(FISH):
        hot = spots.pop(name, None)
        assert hot, (name, sorted(spots))
        if min(math.dist(hot[:2], a[:2]) - a[3] for a in c) > 0: c.insert(0, (*hot, 100, 1))
        fishes.append((name, k, hours(d), c))
    else: rows.append((name, k, hours(d), c))
assert not spots, spots
names = collections.Counter(r[0] for r in rows); assert max(names.values()) == 1, names.most_common(3)
out = ["--!strict", "-- Made by tools/build_animals.py. Each animal: { id, name, keys = the game's names for it, note?, areas = x, y, z, radius, ... best first }.", "return {"]
for cid, title, one, v, told in (("animal", "Animals", "Animal", rows, "kind = 1"), ("fish", "Fish Species", "Fish", fishes, "base = \"totalcaught\"")):
  out.append(f'{{ id = "{cid}", name = "{title}", one = "{one}", more = true, areas = true, {told}, spots = {{')
  for name, k, h, c in sorted(v):
    out.append(f"{{ {q('a-' + k)}, {q(name)}, keys = {{ {keys(k)} }}, " + (f"note = {q(h)}, " if h else "") + "areas = { " + ", ".join(f"{v:.0f}" for a in c for v in a[:4]) + " } },")
  out.append("} },")
out.append("} :: { any }")
open(outp, "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
print(len(rows), "animals", len(fishes), "fish", n, "areas", os.path.getsize(outp), "bytes; with hours", sum(1 for r in rows if r[2]))
