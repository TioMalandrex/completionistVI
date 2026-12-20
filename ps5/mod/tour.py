"""Writes a script of buttons for sim and whole. usage: tour.py <first frame> <button>... ; "+30" waits 30 frames, "left*40" holds it for 40, "~left" is the stick"""
import os, sys
CODE = dict(up="0x911CB09E", down="0x4403F97F", left="0xAD7FCC5B", right="0x65F9EC5B", accept="0x43DBF61F", back="0x308588E6",
            alt="0xFBD7B3E6", extra="0xD596CFB0", l1="0xCBD5B26E", r1="0x110AD1D2")
at = int(sys.argv[1])
for b in sys.argv[2:]:
    if b[0] == "+":
        at += int(b[1:])
        continue
    b, _, held = b.partition("*")
    stick = b[0] == "~" # the stick: the game says the same as for the button, the controller does not
    b = b.lstrip("~")
    way = dict(open="DOWN", nearest="UP").get(b) # the two shortcuts: R3 and the D-pad
    pad = ["PAD_R3", "PAD_" + way] if way else ["PAD_" + b.upper()]
    game = ["INPUT_SCRIPT_RS", "INPUT_SCRIPT_PAD_" + way] if way else [CODE[b]]
    if b == "nearest": # first the stick, then the D-pad
        print(at, pad[0]), print(at, game[0])
        at += 1
    for i in range(int(held or 3)):
        # RAW, as on a vehicle: only the controller knows
        for c in game if stick else pad if os.environ.get("RAW") else pad + game:
            print(at + i, c)
    at += 5 + int(held or 3)
print(at + 40, "end")
