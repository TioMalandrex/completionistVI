"""Makes ps5/mod/natives.txt. usage: make_natives.py <VISE natives.1.0.2.1.json> <ML6 natives_ppsa38500_01002001.json> <VISE scripts/lib folder>
The names and hashes are VISE's (MIT), the PS5 addresses are ML6's (MIT)."""
import json, re, sys
from pathlib import Path

root = Path(__file__).resolve().parent.parent
names = {n["name"]: n["hash"].lower() for n in json.load(open(sys.argv[1], encoding="utf8"))["natives"]}
rvas = {n["hash"].lower(): n["rva"] for n in json.load(open(sys.argv[2], encoding="utf8"))["natives"]}
text = "".join(p.read_text("utf8") for p in [root / "scripts/completionist.luau", *(root / "scripts/lib").glob("*.luau"), *Path(sys.argv[3]).glob("*.luau")]
               if p.name.startswith(("completionist", "ui_kit", "game_ui", "list_menu", "prompt_h")))
used = {n for n in re.findall(r'"([A-Z_0-9]+::[A-Z_0-9]+)"', text) if n in names}
used |= {n for n in names if n.startswith(("COLLECTABLE::", "STATS::STAT_ID_GET_"))}
lines = [f"{n} {names[n]} {rvas[names[n]]}" for n in sorted(used) if names[n] in rvas]
(root / "ps5/mod/natives.txt").write_text("# name, hash, address in PPSA38500 01.002.001 (made by tools/make_natives.py)\n" + "\n".join(lines) + "\n")
print(len(lines), "of", len(used))
