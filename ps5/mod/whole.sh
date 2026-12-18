#!/usr/bin/env bash
# Puts the real PS5 image (build.sh first) into the fake console with the real loader. usage: whole.sh <script of buttons> [out] [mode]
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); b=$here/build; cd "$here"
g++ -O1 -g -std=c++17 -DWHOLE -Wall -o "$b/whole" sim.cpp -rdynamic -lm -lpthread
gcc -O1 -g -DHOST_TEST -Wall -o "$b/host" loader.c image.S
gcc -O1 -g -DHOST_TEST -DPLACE=5 -Wall -o "$b/host_5" loader.c image.S
gcc -O1 -g -DHOST_TEST -DOTHER -Wall -o "$b/host_other" loader.c image.S
python3 - <<'P' # an older version: the same size, other scripts
d = open("build/ps5/load.bin", "rb").read(); a = b"could not save the found list"
assert d.count(a) == 1
open("build/ps5/old.bin", "wb").write(d.replace(a, b"Could not save the found list"))
P
gcc -O1 -g -DHOST_TEST -DOLD -Wall -o "$b/host_old" loader.c image.S
export NATIVES=$here/natives.txt
export IMPORTS=$(python3 - <<'P'
import struct
d = open("build/ps5/mod.bin", "rb").read()
h = struct.unpack_from("<8I", d)
at = 32 + h[1] + 8 * h[2]
print(" ".join(sorted({d[at + 32*i + 4:at + 32*i + 32].rstrip(b"\0").decode() for i in range(h[3])})))
P
)
cd "$b"; exec ./whole "$1" "${2:-whole.txt}" ./host "${3:-}"
