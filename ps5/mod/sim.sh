#!/usr/bin/env bash
# Builds the mod for this PC and runs it against the fake game. usage: sim.sh <script of buttons> [out file]
set -euo pipefail
LUAU=${LUAU:-~/ps5dev/luau}; KIT=${KIT:-~/ps5dev/kit}; CLANG=${CLANG:-g++}
here=$(cd "$(dirname "$0")" && pwd); b=${BUILD:-$here/build}; mkdir -p "$b"
python3 "$here/gen.py" "$LUAU/luau-compile" "$KIT" "$b"
F="-O1 -g -std=c++17 -I$here -I$LUAU/VM/include -I$LUAU/VM/src -I$LUAU/Common/include -I$LUAU/Bytecode/include -DLUA_USE_LONGJMP=1 ${SAN:-}"
if [ ! -f "$b/vm.a" ]; then
    (cd "$b"; rm -rf vm; mkdir vm; cd vm; for f in "$LUAU"/VM/src/*.cpp; do echo "$f"; done | xargs -P 8 -n 1 g++ $F -c; ar rcs ../vm.a *.o)
fi
g++ $F -Wall -o "$b/sim" "$here/mod.cpp" "$here/sim.cpp" "$b/gen.cpp" "$b/vm.a" -lm
cd "$b"; NATIVES=$here/natives.txt ./sim "$1" "${2:-pieces.txt}"
