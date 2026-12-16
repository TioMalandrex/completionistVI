#!/usr/bin/env bash
# Runs the loader on this PC against fake_game.c: once normally, then each way it can go wrong. Run build.sh first.
set -euo pipefail
cd "$(dirname "$0")/build"
gcc -O1 -w -o fake ../fake_game.c -lpthread
cd ..
gcc -O1 -Wall -DHOST_TEST -o build/host loader.c image.S
cd build
check() { # mode, what the loader must say, whether the game must be as it was
    ./fake "$1" > game.log 2>&1 & local pid=$!
    sleep 0.5
    timeout 60 ./host > loader.log || true
    wait $pid || true
    grep -qF "$2" loader.log && grep -qF "$3" game.log && echo "ok   $1" || { echo "FAIL $1"; cat loader.log game.log; exit 1; }
}
check normal  "all good"                         "original call back"
grep -qF "Your progress: 75.3%" game.log || { echo "FAIL: wrong message"; cat game.log; exit 1; }
check version "this game version is not supported" "writes 0,"
check menu    "another menu is using the game"     "writes 0,"
check dead    "the game did not answer"            "original call back"
check nostat  "progress no"                        "original call back"
if strings -a ../completionist-ps5-test.elf | grep -F "$HOME"; then echo "FAIL: the elf names this PC's folders"; exit 1; fi
