"""Writes a script of buttons for sim and whole. usage: tour.py <first frame> <button>... ; "+30" waits 30 frames"""
import os, sys
CODE = dict(up="0x911CB09E", down="0x4403F97F", left="0xAD7FCC5B", right="0x65F9EC5B", accept="0x43DBF61F", back="0x308588E6",
            alt="0xFBD7B3E6", extra="0xD596CFB0", l1="0xCBD5B26E", r1="0x110AD1D2")
at = int(sys.argv[1])
for b in sys.argv[2:]:
    if b[0] == "+":
        at += int(b[1:])
        continue
    for i in range(3):
        if os.environ.get("RAW"): # as on a vehicle: only the system knows
            names = ["PAD_R3", "PAD_DOWN"] if b == "open" else ["PAD_" + b.upper()]
        else:
            names = ["INPUT_SCRIPT_RS", "INPUT_SCRIPT_PAD_DOWN"] if b == "open" else [CODE[b]]
        for c in names:
            print(at + i, c)
    at += 8
print(at + 40, "end")
