"""Adds places to scripts/lib/completionist_data.luau that the game's own map pins leave out, from Map Blips (MIT)
and GTAVIMap (see CREDITS.md): gang operations, fast food stick ups, a few shops, book swaps and towable ATMs.
usage: add_places.py <extract folder>      (after build_data.py; running it again changes nothing)"""
import csv, json, math, os, re, sys

ex = sys.argv[1]
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "lib", "completionist_data.luau")
text = open(path, encoding="utf8").read()
blips = list(csv.reader(open(os.path.join(ex, "thirdparty", "mapblips_locations.tsv"), encoding="utf8"), delimiter="\t"))
def q(s): return '"' + s.replace("¡", "").replace("\\", "\\\\").replace('"', '\\"') + '"'

def block(cid):
    start = text.index(f'{{ id = "{cid}"')
    return start, text.index("    } },", start)

def spots(cid):
    a, b = block(cid)
    return [(i, float(x), float(y), n) for i, x, y, n in re.findall(r'\{ "([^"]+)", (-?[\d.]+), (-?[\d.]+), -?[\d.]+(?:, "([^"]*)")?', text[a:b])]

def add(cid, rows, prefix, near=20):
    """rows: (name, x, y, z). Skips what is within `near` metres of a spot the list has."""
    global text
    have = spots(cid)
    new = []
    for name, x, y, z in rows:
        if all(math.hypot(x - a, y - b) > near for _, a, b, _ in have):
            have.append(("", x, y, name))
            new.append(f'{{ "{prefix}-{round(x)}-{round(y)}", {round(x, 1)}, {round(y, 1)}, {round(z, 1)}' + (f', {q(name)}' if name else '') + ' },\n')
    a, b = block(cid)
    text = text[:b] + "".join(new) + text[b:]
    print(cid, "+", len(new))

def blip(groups, strip=""):
    return [(re.sub(strip, "", r[1]).strip(), float(r[2]), float(r[3]), float(r[4])) for r in blips if r[0] in groups]

# Two shops that sat on another shop's spot.
for sid, x, y in (("r-d1c33c01", -1274.0, 6342.1), ("r-cf3fa435", -3636.1, 733.2)):
    text = re.sub(r'\{ "' + sid + r'", -?[\d.]+, -?[\d.]+,', f'{{ "{sid}", {x}, {y},', text)

add("gang", blip({"gangs"}, r"^[^-]+ - "), "g", 100) # the game's pins sit up to 66 m from Map Blips'
add("stickup", blip({"fast_food", "groceries"}), "r", 40)

# New lists, at the end of the file.
def new_list(cid, name, one, hint, rows, prefix, more=False):
    global text
    if f'{{ id = "{cid}"' in text:
        return
    end = text.rindex("} :: { any }")
    text = text[:end] + f"    {{ id = {q(cid)}, name = {q(name)}, one = {q(one)}, hint = {q(hint)}, " + ("more = true, " if more else "") + "spots = {\n    } },\n" + text[end:]
    add(cid, rows, prefix)

jr = {c["key"]: c for c in json.load(open(os.path.join(ex, "thirdparty", "jr", "native-book-swaps.json"), encoding="utf8"))}
swaps = [(None, m["x"], m["y"], m["z"]) for m in jr["native_book_swaps"]["markers"]]
new_list("bookswap", "Book Swaps", "Book swap", "Shelves where you swap books.", swaps, "bs")
new_list("towatm", "Towable ATMs", "Towable ATM", "ATMs you can pull out with a vehicle.", [(None, x, y, z) for _, x, y, z in blip({"towable_atms"})], "atm", True)

open(path, "w", encoding="utf8", newline="\n").write(text)
