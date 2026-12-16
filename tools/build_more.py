"""Builds scripts/lib/completionist_more.luau: secrets, safes, SCOOP containers and garages.
usage: build_more.py <extract folder> <out.luau>
Positions and safe codes: GTAVIMap, partly through Map Blips (see CREDITS.md). The hints are our own."""
import json, math, os, re, sys
ex, outp = sys.argv[1:3]
jr = lambda f: {s["key"]: s["markers"] for s in json.load(open(os.path.join(ex, "thirdparty", "jr", f + ".json"), encoding="utf8"))}
text = json.load(open(os.path.join(ex, "thirdparty", "jr", "en.json"), encoding="utf8"))
at = lambda m: (m["x"], m["y"], m.get("z", 0))

P, E = "native_vice_city_portal_", "easter_egg_"
HINTS = {  # marker: (name, hint)
 P+"tower": ("Portal: Badger R&D Tower", "Start here. Pull the lever upstairs and press the button, then do the 12 substations in order."),
 P+"substation_01": ("Portal 1: L", "Press the button marked D."), P+"substation_02": ("Portal 2: iF", "Press the button marked D."),
 P+"substation_03": ("Portal 3: Ei", "Press the button marked with a dot."), P+"substation_04": ("Portal 4: S", "Press the button marked A."),
 P+"substation_05": ("Portal 5: P", "Pull the lever marked with a dot."), P+"substation_06": ("Portal 6: A", "Pull the lever marked A."),
 P+"substation_07": ("Portal 7: Ss", "Press the button marked A."), P+"substation_08": ("Portal 8: iN", "Press the button marked A."),
 P+"substation_09": ("Portal 9: G", "Pull the lever marked with a dot."), P+"substation_10": ("Portal 10: Me", "Pull the lever marked W."),
 P+"substation_11": ("Portal 11: B", "Pull the lever marked D."), P+"substation_12": ("Portal 12: Y", "Pull the lever marked W."),
 P+"reactor": ("Portal: Reactor 2", "After the reactor text, go in as Jason between 19:00 and 06:00."),
 "native_ufo_abduction_abandoned_car": ("UFO: Abandoned Car", "Alone, at night. Follow the trail into the woods."),
 "native_ufo_abduction_gellhorn": ("UFO: South Gellhorn Car", "Alone, at night."),
 "ufo_abduction_hamlet_bunker": ("UFO: Hamlet Bunker", "After the first encounter, sleep as the same character and look at Earth in the dream."),
 "native_presidential_bunkers_memorial": ("Bunkers 1: Memorial", "Talk to José Bermúdez."),
 "native_presidential_bunkers_apartment": ("Bunkers 2: Apartment", "Play the recording and check the photo."),
 "native_presidential_bunkers_sharktooth": ("Bunkers 3: Sharktooth Island", "Turn the power on and play the recordings.", "010317"),
 "native_presidential_bunkers_big_pine": ("Bunkers 4: Big Pine", "The keypad is on the tree.", "085355"),
 "native_crab_research_station_laboratory": ("Crab Research Station", "Turn the power on at the back, then use the lab computer."),
 "native_crab_research_station_boathouse": ("Crab Station Boathouse", "Its code is in the laboratory safe."),
 "native_skunk_ape_mystery_cottonmouth": ("Skunk Ape: Cottonmouth Lake", "Search the woods south of the lake."),
 "native_skunk_ape_mystery_skeeters": ("Skunk Ape: Kirk's Flyer", "The flyer at Skeeter's starts Kirk's search."),
 "easter_egg_skunk_ape_camper": ("Skunk Ape: Hunter's Camper", "The phone inside has a recording."),
 "native_moreau_mysteries_watchtower": ("Moreau Watchtower", "Look around the cabin at the top."),
 "native_moreau_mysteries_mine": ("Abandoned Mine", "The bones are farther inside."),
 E+"stone_hills_logbook": ("Stone Hills Logbook", "In the shed below the tower.", "69185"),
 "grayson_ghost_cat_benson_rentals": ("Ghost Cat: Marlin's Bait Shop", "Seen somewhere in front of the shop."),
 "grayson_ghost_cat_ledford": ("Ghost Cat: Ledford Motorcycles", "Seen somewhere near the workshop."),
 "grayson_mystery_interior": ("Benson Rentals", "A tattoo magazine is under a table. If it is locked, find the ghost cat first."),
 E+"dexter_rooftop": ("Trinity Apartments Rooftop", "A toolbox near the round stairwell."),
 E+"dexter_garage": ("Dexter's Garage", "White garage door under the raised house."),
 "native_arthur_morgan_hat_yard_sale": ("Arthur Morgan's Hat", "At the yard sale, by day."),
 "native_marbelle_hotel_building": ("Haunted Marbelle Hotel", "Go in from the back and look for red numbers upstairs."),
 "native_freddie_bunker_door": ("Freddie's Bunker", "The tunnel is under the shipping container on the east side."),
 E+"bluegrass_radio_mast": ("Painted Easter Egg", "Climb the mast, take an egg from the nest and throw it off."),
 E+"belville_house": ("Belville Mystery House", "Notes on the garage walls."),
 E+"capri_fountain": ("Capri's Fountain of Youth", "Drink for a short boost."),
 E+"sos_island": ("SOS Island", "Take a boat. A phone lies near the first S."),
 E+"riquezas_bird_shrine": ("Bird Shrine", "In the empty building on the radar dome island."),
 E+"narco_sub": ("Abandoned Narco Sub", "Check the hatch."), E+"keys_viewing_scope": ("Bay Viewing Scope", "Look at the flamingos across the bay."),
 E+"key_lento_los_santos_gps": ("Los Santos on the GPS", "Zoom in on the sailboat's screen in Jason's yard."),
 E+"flamingo_garage": ("Flamingo Garage", "Open it and look up."), E+"prosthetic_leg": ("Prosthetic Leg", "In the shallow water."),
 E+"scarface_sunlite_motel": ("Scarface: Sunlite Motel", "Around noon. Try the first door upstairs, then take the far stairs down."),
 E+"garage_gta_themes": ("GTA Themes in the Garage", "Play the instrument inside."),
 E+"domestobot": ("Domestobot", "Back door of the machine shop. Give the robot the finger."),
 E+"keyboard_demos": ("Classic GTA Keyboard Demos", "Press the keyboard's demo button."), E+"cat_farmhouse": ("Cat Farmhouse", "Look in the living room."),
 E+"vercetti_gnome": ("Vercetti Gnome", "On the motel roof, on the air conditioner."),
 E+"ambrosia_ufo_sighting": ("Spaceship House", "After 02:00, sit in the roof chair and watch the sky."),
 E+"lawton_mario_block": ("Mario Block", "Use the bong in the ruins, then break the floating block."),
 E+"kalaga_party_cave": ("Hidden Party Cave", "Crouch through the low gap in the rocks."),
 E+"frampton_bunker": ("Frampton Island Bunker", "There is a keypad by the door.", "3612"),
 E+"hyde_island_manhunt": ("Manhunt: Hyde Island", "Land on the island and explore on foot."),
 E+"beached_whale": ("Beached Whale", "On the beach. It can explode."), E+"radio_tower_prosthetic_leg": ("Prosthetic Leg: Radio Tower", "Near the foot of the tower."),
 E+"bridge_fireworks": ("Fireworks Under the Bridge", "A box beneath the bridge."), E+"wishing_well": ("Wishing Well", "At Lovers' Lookout."),
 E+"halloween_house": ("Halloween House", "The one with police tape."),
 E+"ghost_ship_lighthouse": ("Ghost Ship 1: Lighthouse", "After 22:00. Look up when you hear the argument."),
 E+"ghost_ship_journal": ("Ghost Ship 2: Journal", "By the fireplace."),
 E+"ghost_ship_wreck": ("Ghost Ship 3: Wreck", "Dive for the Cursed Knife, then look northeast from the lighthouse before dawn."),
 E+"hellhouse": ("Circles of Hell 1: House", "At night, from chapter 2. Talk to the two in the garage and ride along."),
 E+"circles_of_hell_camp": ("Circles of Hell 2: Campsite", "Look at the bonfire. The reward is by the throne."),
}
marks = [m for v in jr("native-easter-eggs").values() for m in v]
assert {m["key"] for m in marks} == set(HINTS), {m["key"] for m in marks} ^ set(HINTS)
eggs = [(m["key"].replace("native_", "").replace(E, ""), at(m), *HINTS[m["key"]]) for m in marks]

def code(m):
    for k in (m.get("descriptionI18nKey"), m["key"]):
        t = text.get(f"base.{k}.desc", "")
        c = re.match(r"Configured code: (\d+)\.|Try (\d+)\.", t)
        if c: return [c.group(1) or c.group(2)]
        c = re.match(r"Possible codes: ([\d /]+)\.", t)
        if c: return c.group(1).split(" / ")
safes, plain, seen = [], [], []
for m in sorted(jr("native-safes-vehicles")["native_keypad_safes"], key=lambda m: code(m) is None):
    if m.get("hidden") or any(math.dist(at(m), p) < 1 for p in seen): continue
    seen.append(at(m)); c, i = code(m), "v" + m["key"][-16:]
    if c: safes.append((i, at(m), None, None if len(c) == 1 else f"The game picks one of {len(c)} codes.", ", ".join(c)))
    else: plain.append((i, at(m), None, "It has a code. Look for a note nearby." if m.get("descriptionI18nKey") == "native_safe_runtime_code" else None))
scoop = [(m["key"], at(m), None, None) for m in jr("native-scoop-containers")["native_scoop_containers"]]

tsv = {}
for line in open(os.path.join(ex, "thirdparty", "mapblips_locations.tsv"), encoding="utf8"):
    f = line.rstrip("\n").split("\t"); tsv.setdefault(f[0], []).append((f[1], tuple(map(float, f[2:5]))))
pos = lambda k, p: f"{k}-{p[0]:.0f}-{p[1]:.0f}"
sale = [at(m) for m in jr("native-transport-garages")["purchasable_garages"]]
garages = [(pos("garage", p), p, n, "Look for the sale sign." if any(math.dist(p[:2], s[:2]) < 5 for s in sale) else None) for n, p in tsv["garages"]]

q = lambda s: json.dumps(s, ensure_ascii=False)
out = ["--!strict", "-- Made by tools/build_more.py. Each spot: { id, x, y, z, name?, note?, code = shown only on a button press }.", "-- more: not part of Closest To You.", "return {"]
CATS = [("egg", "Secrets & Easter Eggs", "Secret", eggs), ("safe", "Safes With a Code", "Safe", safes), ("safeb", "Other Safes", "Safe", plain),
        ("scoop", "SCOOP Containers", "SCOOP container", scoop), ("garage", "Garages", "Garage", garages)]
for cid, name, one, v in CATS:
    assert len({s[0] for s in v}) == len(v), cid
    out.append(f"{{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, more = true, spots = {{")
    for i, p, n, h, *c in v:
        assert not h or len(h) <= 95, h
        out.append("{ " + ", ".join([q(i)] + [f"{a:.1f}" for a in p] + ([q(n)] if n else []) + ([f"note = {q(h)}"] if h else []) + ([f"code = {q(c[0])}"] if c else [])) + " },")
    out.append("} },")
out.append("} :: { any }")
open(outp, "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
json.dump([[*s[1], s[4]] for s in safes], open(os.path.join(ex, "safe_codes.json"), "w"))
print({c[0]: len(c[3]) for c in CATS}, sum(len(c[3]) for c in CATS))
