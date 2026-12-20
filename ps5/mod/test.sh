#!/usr/bin/env bash
# Tests the PS5 mod on this PC: the scripts in sim, then the real PS5 image and loader in the fake console. Run build.sh first.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); cd "$here"; mkdir -p build; b=$here/build
export KIT=${KIT:-~/ps5dev/kit}
bad() { echo "FAIL $1"; tail -40 "$b/log.txt"; exit 1; }
want() { grep -qF -- "$2" "$b/log.txt" || bad "$1: no \"$2\""; }
no() { ! grep -qE -- "$2" "$b/log.txt" || bad "$1: has \"$2\""; }

# Every page, a list, a tick, a destination, a setting.
python3 tour.py 400 open +40 accept +20 accept +20 alt +20 back +20 extra +40 $(printf 'r1 +20 %.0s' 1 2 3 4 5 6 7 8 9 10 11) accept +20 > "$b/all.txt"
rm -f "$b/save.json"
bash sim.sh "$b/all.txt" > "$b/log.txt" 2>&1 || bad sim
want sim "state 4"; want sim ": destination"; want sim ", 0 bytes after the stop"; no sim "the mod failed|saves 0"
python3 - "$b/save.json" <<'P'
import json, sys
s = json.load(open(sys.argv[1]))
assert s.get("ticked") and s.get("settings"), s
P
cp "$b/save.json" "$b/first.json"
echo "ok   sim"

# Next to a spot: its message shows by itself, and waits while the menu is open.
python3 tour.py 1 +799 open +5 > "$b/near.txt"
rm -f "$b/save.json"
ME=1590,1270 bash sim.sh "$b/near.txt" near-pieces.txt > "$b/log.txt" 2>&1 || bad near
want near "nearby: "; no near "refused|hud failed"
awk '$1 < 780 {n[$1]++} END {for (f in n) if (n[f] > 20) c++; exit !(c > 90 && c < 400)}' "$b/near-pieces.txt" || bad "near: the message is not there, or stays"
echo "ok   near: the message shows, then goes"

# A gym membership bought at a gym ticks that gym. Far from every gym it ticks nothing. What was found is kept as a session.
python3 tour.py 1 +3600 open +5 > "$b/gym.txt"
for me in -820,-555 5000,5000; do
    rm -f "$b/save.json"
    ME=$me GYM=900 bash sim.sh "$b/gym.txt" gym-pieces.txt > "$b/log.txt" 2>&1 || bad gym
    if [ $me = 5000,5000 ]; then no gym "gym-.* ticked"; else want gym "gym--825--558 ticked"; grep -q "gym--825--558" "$b/save.json" || bad "gym: not saved"; grep -qE '"sessions": *"[0-9]+\|[0-9]+\|1\|' "$b/save.json" || bad "gym: no session"; fi
done
echo "ok   gym: a new membership ticks its gym, and counts in the session"

# Low hints: a flamingo gets a circle and a pin beside it; right shows the exact spot.
low="60 open +40 l1 +10 l1 +10 down +10 down +10 right +10 r1 +10 r1 +10 r1 +10 r1 +10 $(printf 'down +8 %.0s' 1 2 3 4 5 6 7) accept +10 accept +20 right +20"
python3 tour.py $low > "$b/low.txt"
rm -f "$b/save.json"
ME=-820,-555 bash sim.sh "$b/low.txt" low-pieces.txt > "$b/log.txt" 2>&1 || bad low
want low "settings: hint 150"; want low "look: 1 of 1 areas"; want low "destination f--1151--592 (-1237.1, -609.6)"; want low "look: off the map"
want low "destination f--1151--592 (-1151.5, -591.5)"; no low "refused|hud failed"
echo "ok   low: an area first, the exact spot when asked"

# The biggest list, all of it on the map: drawn over some ticks, and the menu goes on.
python3 tour.py 60 open +40 r1 +10 r1 +10 down +8 accept +20 alt +10 up +8 right +8 right +8 down +10 left +60 left +60 > "$b/map.txt"
rm -f "$b/save.json"
ME=-820,-555 bash sim.sh "$b/map.txt" map-pieces.txt > "$b/log.txt" 2>&1 || bad map
want map "list-card: the whole list, 480 of 480 on the map, 1 found"; want map "list-card: off the map"; want map ": faded 3e96b5a9"; want map " (Found)"; grep -qE "^pin [0-9]+: Lexi Campbell \(Gold\)" "$b/log.txt" || bad "map: no names"; no map "refused|hud failed|update failed|the mod failed"
echo "ok   map: a whole list goes on the map and off again"

# The closest ones on the minimap, everything for 100% on the map; the next start puts that back; one line clears it.
python3 tour.py 60 open +40 l1 +10 l1 +10 accept +30 down +8 down +8 down +8 right +200 > "$b/mini.txt"
rm -f "$b/save.json"
ME=-820,-555 bash sim.sh "$b/mini.txt" mini-pieces.txt > "$b/log.txt" 2>&1 || bad mini
want mini "minimap: within 200 m"; want mini ": faded eecd11c8"; want mini "all-100: the whole list, 200 of 200 on the map"; no mini "refused|hud failed|update failed|the mod failed"; want mini ", 0 bytes after the stop"
grep -q '"on_map": *"all-100"' "$b/save.json" || bad "mini: the map is not saved"
python3 tour.py 1500 open +40 l1 +10 l1 +10 down +8 accept +30 > "$b/mini.txt"
ME=-820,-555 bash sim.sh "$b/mini.txt" mini-pieces.txt > "$b/log.txt" 2>&1 || bad mini
want mini "all-100: the whole list, 200 of 200 on the map"; want mini "all-100: off the map"; grep -q '"on_map": *""' "$b/save.json" || bad "mini: not cleared"
awk '{n[$1]++} END {for (f in n) if (n[f] > 355) exit 1}' "$b/map-pieces.txt" || bad "mini: the menu is too big for a frame"
echo "ok   mini: the minimap, everything for 100%, kept and cleared"

# The closest spot without the menu, then the next one; a trophy ticked by hand; a name typed with the D-pad, the matches sorted by name, and the first one as the route.
python3 tour.py 300 nearest +60 nearest +60 open +40 l1 +8 l1 +8 l1 +8 l1 +8 $(printf 'down +6 %.0s' 1 2 3 4 5 6 7 8 9 10 11 12) accept +8 \
    l1 +8 l1 +8 down +8 accept +20 down +8 $(printf 'right +6 %.0s' 1 2 3 4 5 6 7) accept +8 $(printf 'left +6 %.0s' 1 2 3 4 5 6 7) accept +8 \
    down +8 $(printf 'right +6 %.0s' 1 2 3 4 5) accept +60 extra +30 up +8 up +8 right +8 down +8 down +8 accept +30 back +8 back +60 > "$b/new.txt"
rm -f "$b/save.json"
ME=-820,-555 bash sim.sh "$b/new.txt" new-pieces.txt > "$b/log.txt" 2>&1 || bad new
[ "$(grep -F ": closest: " "$b/log.txt" | sort -u | wc -l)" = 2 ] || bad "new: the shortcut does not go on"
want new "trophy by hand, done: trophy:strangers"; want new "search \"kan\": "; want new "sorted by name"; want new "progress box: can be seen"
no new "refused|hud failed|update failed|the mod failed|cannot ask|match: 0"; grep -q "trophy:strangers" "$b/save.json" || bad "new: the trophy is not saved"
awk '{n[$1]++} END {for (f in n) if (n[f] > 355) exit 1}' "$b/new-pieces.txt" || bad "new: too big for a frame"
echo "ok   new: the nearest shortcut, trophies, search, sorting and the progress box"

# The minimap is still on, at 200 m (the saved settings of the check above).
# The mod goes while a whole list is on the map: no pin may stay, whichever of the game's scripts made it.
RAW=1 python3 tour.py 60 open +40 r1 +10 r1 +10 down +8 accept +20 alt +10 up +8 right +8 right +8 down +10 left*50 +90 "~up" +10 "~left*20" +30 > "$b/stay.txt"
CAR=1 ME=-1185,7132 bash sim.sh "$b/stay.txt" stay-pieces.txt > "$b/log.txt" 2>&1 || bad stay
grep -qE "pins before the stop: (48[1-9]|49[0-9]|500)" "$b/log.txt" || bad "stay: the pins before the stop"; no stay "off the map"; want stay "pins after the stop: 0"; want stay ", 0 bytes after the stop"
want stay "in a vehicle"; want stay "weapons held while the menu is open: call true"; no stay "not_found|the mod failed|some pins stay"
echo "ok   stay: no pins left behind, and the vehicle is seen"

# On a vehicle the game's controls leave the D-pad out: the same buttons from the system do the same.
RAW=1 python3 tour.py $low > "$b/raw.txt"
cp "$b/low-pieces.txt" "$b/low-was.txt"; rm -f "$b/save.json"
ME=-820,-555 bash sim.sh "$b/raw.txt" raw-pieces.txt > "$b/log.txt" 2>&1 || bad vehicle
want vehicle "the controller: 55"; want vehicle "destination f--1151--592 (-1237.1, -609.6)"; want vehicle "destination f--1151--592 (-1151.5, -591.5)"; no vehicle "refused|hud failed|is read as"
cmp "$b/low-was.txt" "$b/raw-pieces.txt" || bad "vehicle: another picture"
echo "ok   vehicle: the menu opens and works with the system's buttons"

run() { rm -rf "$b/data"; [ -z "${2:-}" ] || { mkdir "$b/data"; cp "$2" "$b/data/completionist.json"; }
        bash whole.sh "${3:-$b/open.txt}" "whole-$1.txt" "$1" > "$b/log.txt" 2>&1 || bad "$1"; no "$1" "CRASH|BAD|BROKEN|UNEXPECTED|the mod failed|damaged"; }
python3 tour.py 400 open +60 > "$b/open.txt"

run normal "" "$b/all.txt"
want normal "CompletionistVI is ready"; want normal "the mod is in"; want normal ": destination"; want normal "textures 1"; want normal "GAME GETS BACK"
python3 - "$b" <<'P'
import json, sys
b = sys.argv[1]
a, w = json.load(open(b + "/first.json")), json.load(open(b + "/data/completionist.json"))
a.pop("last", None); w.pop("last", None) # "since last time": its counts depend on how fast each one runs
assert a == w, "the PS5 image saved something else than the scripts do"
from pathlib import Path
import importlib.util, os, re
def last(path): # the last picture, to a thousandth
    rows = [l.split() for l in open(path)]
    return [[round(float(v), 3) for v in r[1:]] for r in rows if r[0] == rows[-1][0]]
x, y = last(b + "/pieces.txt"), last(b + "/whole-normal.txt")
assert x == y and len(x) > 100, (len(x), len(y), [p for p in zip(x, y) if p[0] != p[1]][:3])
runs = open(b + "/ps5/sheet.bin", "rb").read()
sheet = b"".join(runs[i + 1:i + 2] * (runs[i] + 1) for i in range(0, len(runs), 2))
assert sheet == open(b + "/texture.bin", "rb").read(), "the letter sheet changed on the way"
P
echo "ok   normal: the same picture, the same save file, the right letter sheet"
python3 tour.py 400 open +40 r1 +10 r1 +10 down +8 accept +20 alt +10 up +8 right +8 right +8 down +10 left +60 left +60 > "$b/pins.txt" # the mod is in by then
ME=-820,-555 run pins "" "$b/pins.txt"; want pins ": Lexi Campbell (Gold)"; want pins ": faded 3e96b5a9"; want pins " (Found)"; want pins "480 of 480 on the map, 1 found"
echo "ok   pins: names from the real image"
run keep "$b/first.json"; want keep "the mod is in"; cmp "$b/first.json" "$b/data/completionist.json" || bad keep; echo "ok   keep: a saved file is read and stays as it is"
rm -rf "$b/data"; mkdir "$b/data"; cp "$b/first.json" "$b/data/completionist.json" # a PC's ticks, put there as import.json
printf '{"settings":{"key":"F4"},"ticked":"imp-one\\nimp-two","ticked2":"imp-three"}' > "$b/data/import.json"
bash whole.sh "$b/open.txt" whole-import.txt import > "$b/log.txt" 2>&1 || bad import
no import "CRASH|BAD|BROKEN|UNEXPECTED|the mod failed|damaged"; want import "ticks from import.json added"; want import "3 ticks brought over"
python3 - "$b/data" <<'P'
import json, os, sys
d = sys.argv[1]; s = json.load(open(d + "/completionist.json"))
assert "import" not in s and {"imp-one", "imp-two", "imp-three"} <= set(s["ticked"].split("\n")), s.keys()
assert os.path.exists(d + "/import.used.json") and not os.path.exists(d + "/import.json")
P
echo "ok   import: ticks from a PC copy are added once"
python3 - "$b" <<'P' # many ticks: the save goes back and forth in several pieces
import json, sys
s = json.load(open(sys.argv[1] + "/first.json")); s["settings"].pop("pad"); s["ticked"] += "".join(f"\nk{i:08x}" for i in range(0x1000, 0x1000 + 5000))
json.dump(s, open(sys.argv[1] + "/big.json", "w"))
P
run big "$b/big.json" "$b/all.txt"; want big "the mod is in"
python3 - "$b" <<'P'
import json, os, sys
n = sys.argv[1] + "/data/completionist.json"; s = json.load(open(n))
t = set("\n".join(v for k, v in s.items() if k.startswith("ticked")).split("\n"))
assert max(len(v) for k, v in s.items() if k.startswith("ticked")) <= 16000, "a text too long for a PC"
assert os.path.getsize(n) > 50000 and sum(f"k{i:08x}" in t for i in range(0x1000, 0x1000 + 5000)) == 5000, "ticks were lost"
assert open(n).read() != open(sys.argv[1] + "/big.json").read(), "nothing was saved"
P
echo "ok   big: 5000 ticks survive"
run again; want again "the first loader left"; want again "textures 1"; want again "the mod is in"; echo "ok   again"
python3 - <<'P'
import struct
at = [struct.unpack_from("<8I", open(f"build/ps5/{n}.bin", "rb").read())[7] for n in ("mod", "other")]
assert at[0] != at[1], "the other version is not different"
starts = [struct.unpack_from("<8I", open(f"build/ps5/{n}.bin", "rb").read())[4] for n in ("mod", "other")]
assert starts[0] != starts[1], "the other version starts at the same place"
P
python3 tour.py 850 open +60 > "$b/late.txt" # the menu opens in the second one
run update "" "$b/late.txt"; want update "the first loader left"; want update "textures 1"; want update "GAME GIVES 8704 KB"; want update "the mod is in"
[ "$(grep -c "GAME GIVES 8704 KB" "$b/log.txt")" = 1 ] || bad "update: took the memory twice"
[ "$(awk 'END {print $1}' "$b/whole-update.txt")" -gt 850 ] || bad "update: drew nothing"
echo "ok   update: another version takes over, with the same memory and letters"
run renew "" "$b/late.txt"; want renew "the first loader left"; want renew "textures 2"; want renew "the mod is in"
[ "$(grep -c "GAME GIVES 8704 KB" "$b/log.txt")" = 1 ] || bad "renew: took the memory twice"
echo "ok   renew: a version from before the menu's own picture gets a new one"
python3 tour.py 2400 open +60 > "$b/slow.txt"
for late in 20 80 140 200 400 600; do # frames until the first loader goes on
    export LATE=$late; run slow "" "$b/slow.txt"; want slow "WAKES UP"; want slow "the first loader left"; want slow "the mod is in"; no slow "in one piece|it failed"
    [ "$(grep -c "is ready" "$b/log.txt")" = 2 ] || bad "slow $late: the second one is not ready"
done
echo "ok   slow: the old loader does not get in the way of the new one"
run left; want left "an earlier start left"; want left "in place at 0x10000"; want left "is ready"; echo "ok   left: uses the room of a start that stopped early"
RAW=1 python3 tour.py 400 open +60 > "$b/raw.txt"
run vehicle "" "$b/raw.txt"; want vehicle "the controller: 55"; want vehicle "the mod is in"
[ "$(awk 'END {print $1}' "$b/whole-vehicle.txt")" -gt 400 ] || bad "vehicle: the menu did not open"
NOPAD=1 run nopad "" "$b/open.txt"; want nopad "is ready"; want nopad "the mod is in"; no nopad "the controller:"
[ "$(awk 'END {print $1}' "$b/whole-nopad.txt")" -gt 400 ] || bad "nopad: the menu did not open"
echo "ok   vehicle and nopad in the real image"
run nomem; want nomem "no memory left for it"; want nomem "the game's own code"; no nomem "is ready"; echo "ok   nomem"
run retry; want retry "no memory left for it"; want retry "is ready"; want retry "the mod is in"; echo "ok   retry: works after a start that failed"
run full; want full "left for the letter sheet"; want full "it failed"; want full "the game's own code"; echo "ok   full"
run version; want version "not supported"; want version "writes 0, the game's own code"; echo "ok   version"
run menu; want menu "another menu"; want menu "writes 0,"; echo "ok   menu"
# LeonidaLoader next to it, loaded before or after ours, also when ours is replaced or cannot start.
for m in first after first-update after-update; do
    at=400; [ $m = first ] || [ $m = after ] || at=850
    run $m "" "$b/$([ $at = 400 ] && echo open || echo late).txt"
    want $m "LEONIDA IS IN"; want $m "LEONIDA STILL RUNS"; want $m "is ready"; want $m "the mod is in"; no $m "BLOCKED"
    [ $m = after ] || want $m "sharing the game"
    [ "$(awk 'END {print $1}' "$b/whole-$m.txt")" -gt $at ] || bad "$m: the menu did not open"
    [ $at = 400 ] || { want $m "the first loader left"; [ "$(grep -c "is ready" "$b/log.txt")" = 2 ] || bad "$m: the second one is not ready"; }
done
run first-full; want first-full "it failed"; want first-full "LEONIDA STILL RUNS"
echo "ok   leonida: both run, whichever came first"
run dead; want dead "the mod is in"; no dead "is ready"; echo "ok   dead"
if grep -aF -e "$HOME" -e "$USER" ../completionist-ps5.elf build/ps5/mod.bin > /dev/null; then echo "FAIL: names this PC"; exit 1; fi
echo "ok   private"
