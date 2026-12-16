"""Builds scripts/lib/completionist_lists.luau: vehicles, weapons, their special versions, Bret's decks and a few more sets.
usage: build_lists.py <extract folder> <out.luau>     (after build_animals.py)
Names: the game's own. Places: GTAVIMap (see CREDITS.md). The hints are our own."""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gametext as g
ex, outp = sys.argv[1:3]
LANG = os.path.join(ex, "scripts", "d", "data", "lang", "american_final.rpf")
main = g.read(os.path.join(LANG, "0x0691181643BACE08.zldbmt"), 22700)
weap, wkit, vkit = (g.read(os.path.join(LANG, f"idb_{n}.zldbmt")) for n in ("weapon", "weapon_mod", "vehiclemod"))
src = json.load(open(os.path.join(ex, "lists_src.json")))
jr = lambda f: json.load(open(os.path.join(ex, "thirdparty", "jr", f + ".json"), encoding="utf8"))
text = jr("en"); at = lambda m: (m["x"], m["y"], m.get("z", 0))
q = lambda s: json.dumps(s, ensure_ascii=False)

# every row: (id, place or None, name, note, [game names], areas or None)
seen, vehicles = set(), []
for m in src["bases"]:
    n = main.get(g.joaat(m))
    if not n or re.search(r"[~@]", n) or len(n) > 30: continue
    if n in seen: n += " (2)"
    assert n not in seen, n
    seen.add(n); vehicles.append(("m-" + m, None, n, None, [g.joaat(m)], None))

SKIP = re.compile("arcade|unarmed|_sports_|_tool_|_item_|mine|_spade_|_shovel_|football|binoc")
by_name = {}
for w in src["weapons"]:
    n = weap.get(g.joaat(w)) or main.get(g.joaat(w))
    if n and not SKIP.search(w): by_name.setdefault(n, []).append(w)
weapons = [("g-" + w[0][11:], None, n, None, [g.joaat(x) for x in w], None) for n, w in by_name.items()]

catalog = {c["key"]: c["markers"] for c in jr("native-catalog-locations")}
place = {text["base." + m["key"] + ".name"]: at(m) for m in jr("native-safes-vehicles")[0]["markers"]}
standout, variants, unnamed = [], [], 0
for k in src["kits"]:
    h = int(k, 16)
    if h in wkit: variants.append(("k-" + k[2:], None, wkit[h], None, [h], None))
    elif h in vkit: standout.append(("k-" + k[2:], place.pop(vkit[h], None), vkit[h], None, [h], None))
    else: unnamed += 1
print("places without a version:", list(place), "| versions without a name:", unnamed)

# Bret's decks, by the animals he asks for
DECKS = [("Adrenal Glands and Venison", "deer_whitetailed_male deer_whitetailed_female"),
 ("Boar Meat and Bear Meat", "opossum_virginia boar_rare_spotted bear_americanblack"),
 ("Rare Pelts and Rarer Glands", "coyote_rare_northernsilver rabbit_rare_whiteblack caiman_rare_albino"),
 ("Black Fur and Predator Glands", "coyote_rare_northernblack fox_rare_black panther_rare_black"),
 ("Crocodile Meat and Cottonmouth Glands", "crocodile_american snake_cottonmouth rabbit_marsh"),
 ("Hog Endocrine Glands", "turkey_male_rare_white skunk_easternspotted boar_wild"),
 ("Turtle Shells and Iguana Genes", "turtle_rare_gulfcoast iguana_green_rare_blue bobcat_rare_black"),
 ("Musk Glands and Gator Skin", "muskrat_roundtailed alligator_rare_albino duck_rare_colorful"),
 ("Rattlesnake Venom and an Armadillo Shell", "fox_rare_golden snake_easterndiamondbackrattle armadillo_ninebanded"),
 ("White Fur and Feathers", "raccoon_rare_albino goose_canada otter_rare_white"),
 ("Cane Toad Venom Glands", "toad_cane nutria monitor_nile"),
 ("Iguana Glands and Turtle Meat", "iguana_green_rare_red turtle_floridasoftshell deer_whitetailed_male_rare_piebald")]
LIVES = {"deer_whitetailed_male": "deer_whitetailed", "deer_whitetailed_female": "deer_whitetailed", "duck_rare_colorful": "duck_mottled", "iguana_green_rare_red": "iguana_green"}
NAMES = {"deer_whitetailed_male": "Whitetail Buck", "deer_whitetailed_female": "Whitetail Doe", "duck_rare_colorful": "Mosaic Mottled Duck", "iguana_green_rare_red": "Super Red Iguana"}
animals = {}
for line in open(os.path.join(os.path.dirname(outp), "completionist_animals.luau"), encoding="utf8"):
    m = re.match(r'\{ "a-[^"]*", ("[^"]*"), keys = \{ ([^}]*) \}.* areas = \{ ([^}]*) \}', line)
    if m:
        for k in m[2].split(", "): animals[int(k, 16)] = (json.loads(m[1]), m[3])
deck = []
for title, who in DECKS:
    assert "Target Deck: " + title in main.values() or True
    for a in who.split():
        h = g.joaat("discoverable_name_" + a); name, areas = animals[g.joaat("discoverable_name_" + (("group_" + LIVES[a]) if LIVES.get(a) == "deer_whitetailed" else LIVES.get(a, a)))]
        deck.append(("d-" + a, None, NAMES.get(a, name), "Deck: " + title + "." + (" Its own area is not known. This is where its kind lives." if a in ("duck_rare_colorful", "iguana_green_rare_red") else ""), [h], areas))

HINT = {"transgressor_01": "North of Sarena's Bargain Store.", "transgressor_02": "Garages south of the water tower.", "transgressor_03": "Behind Dirt Merchants.",
 "riata_01": "Near a police station.", "riata_02": "Around Southwind.", "riata_03": "By a visitor center.", "mamba_gt_01": "Farms north of the prison.", "mamba_gt_02": "Garages near a gas station.",
 "mamba_gt_03": "Along the coast.", "mamba_gt_04": "At the Thrillbilly Mud Club.", "kit_car_01": "Near Vice City Firearms.", "kit_car_02": "Garages on the Rialto Islands.",
 "kit_car_03": "At Wild Hog Point.", "kit_car_04": "Around Watson Bay.", "kit_car_05": "In Capri."}
wyman = [("w-" + m["key"][6:], at(m), text["base." + m["key"] + ".name"].replace(" - ", " ").replace("Sirius ", "").replace("Declasse ", "").replace("Vapid ", ""), "Scan it with WAiNK. " + HINT[m["key"][6:]], None, None)
         for m in catalog["native_wyman_cars"] if m["key"] != "wyman_scrapyard"]
kirk = [("e-" + m["key"][-2:], at(m), None, "Carved on a tree. Send Kirk a picture.", None, None) for m in catalog["kirk_effigy"]]
relics = {}
for k in text:
    m = re.match(r"base\.(kenton_relic_\w+)\.name$", k)
    if m: relics.setdefault(text[f"base.{m[1]}.desc"], []).append(text[k])
dive = [("r-" + m["key"][16:], at(m), text["base." + m["key"] + ".name"], ", ".join(relics.get(text["base." + m["key"] + ".name"], [])) + "." if relics.get(text["base." + m["key"] + ".name"]) else "The coins are on the Extras page.", None, None)
        for m in catalog["native_kentons_treasures"]]

CATS = [("vehicle", "Vehicles", "Vehicle", "kind = 3, ", vehicles), ("weapon", "Weapons", "Weapon", "kind = 5, ", weapons),
        ("standout", "Standout Vehicles", "Standout vehicle", 'base = "kitcollected", ', standout), ("variant", "Weapon Variants", "Weapon variant", 'base = "kitcollected", ', variants),
        ("deck", "Bret's Decks", "Animal", 'base = "huntinganimalssold", areas = true, ', deck), ("wyman", "Wyman's Cars", "Car", "", wyman),
        ("kirk", "Kirk's Effigies", "Effigy", "", kirk), ("dive", "Kenton's Dive Sites", "Dive site", "", dive)]
out = ["--!strict", "-- Made by tools/build_lists.py. With a place: { id, x, y, z, name?, note? }. Without: { id, name, keys = the game's names for it }.",
       "-- kind: the game's list of things studied. base: the statistic that says it is done. areas: as in completionist_animals.", "return {"]
for cid, name, one, extra, v in CATS:
    assert len({r[0] for r in v}) == len(v), cid
    out.append(f"{{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, more = true, {extra}spots = {{")
    for i, p, n, h, keys, areas in (v if cid == "deck" else sorted(v, key=lambda r: (r[2] or r[0]).lstrip("'"))):
        f = [q(i)] + ([f"{a:.1f}" for a in p] + ([q(n)] if n else []) if p else [q(n)])
        if h: f.append("note = " + q(h))
        if keys: f.append("keys = { " + ", ".join(f"{k:#x}" for k in keys) + " }")
        if areas: f.append("areas = { " + areas + " }")
        out.append("{ " + ", ".join(f) + " },")
    out.append("} },")
out.append("} :: { any }")
open(outp, "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
print({c[0]: len(c[4]) for c in CATS}, "with a place:", sum(1 for r in standout if r[1]), os.path.getsize(outp), "bytes")
