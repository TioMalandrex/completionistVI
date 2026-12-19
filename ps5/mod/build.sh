#!/usr/bin/env bash
# Builds the PS5 mod image (build/ps5/mod.bin). Needs ../get_tools.sh, a built Luau and VISE's scripts/lib.
set -euo pipefail
LUAU=${LUAU:-~/ps5dev/luau}; KIT=${KIT:-~/ps5dev/kit}; LLVM=${LLVM:-~/ps5dev/llvm}
export PS5_PAYLOAD_SDK=${PS5_PAYLOAD_SDK:-~/ps5dev/sdk/ps5-payload-sdk} LLVM_CONFIG=$LLVM/bin/llvm-config
here=$(cd "$(dirname "$0")" && pwd); cd "$here"; b=build/ps5; mkdir -p $b
python3 gen.py "$LUAU/luau-compile" "$KIT" $b
F="-Os -fno-asynchronous-unwind-tables -std=c++17 -march=znver2 -fPIC -fvisibility=hidden -fno-exceptions -fno-rtti -fno-stack-protector -fno-threadsafe-statics
 -ffunction-sections -fdata-sections -ffile-prefix-map=$HOME=. -DNDEBUG -DLUA_USE_LONGJMP=1 -I$LUAU/VM/include -I$LUAU/VM/src -I$LUAU/Common/include -I$LUAU/Bytecode/include -I$here"
CC=$PS5_PAYLOAD_SDK/bin/prospero-clang++
if [ ! -f $b/vm.a ]; then
    rm -rf $b/vm; mkdir $b/vm
    (cd $b/vm; ls "$LUAU"/VM/src/*.cpp | grep -v lgcdebug | xargs -P 8 -n 1 "$CC" $F -c)
    "$LLVM/bin/llvm-ar" rcs $b/vm.a $b/vm/*.o
fi
for f in mod game; do "$CC" $F -Wall -c $f.cpp -o $b/$f.o; done
"$CC" $F -c $b/gen.cpp -o $b/gen.o
"$LLVM/bin/ld.lld" -shared -Bsymbolic --gc-sections -z max-page-size=64 -z common-page-size=64 -z norelro -z notext --build-id=none --hash-style=sysv \
    -u mod_entry -u shared -u back -u constructors -o $b/mod.so $b/mod.o $b/game.o $b/gen.o $b/vm.a
python3 pack.py $b/mod.so $b/mod.bin
# For the tests: the same mod with everything in another place, as another version would have it.
echo '__attribute__((used, visibility("hidden"))) int elsewhere[40] = {1, 2, 3, 4, 5, 6}; __attribute__((used, visibility("hidden"))) int elsewhere_code(int n) { volatile int x = n; for (int i = 0; i < 9; i++) x = x * 31 + elsewhere[(x + i) & 31]; return x; }' > $b/elsewhere.cpp
"$CC" $F -c $b/elsewhere.cpp -o $b/elsewhere.o
"$LLVM/bin/ld.lld" -shared -Bsymbolic --gc-sections -z max-page-size=64 -z common-page-size=64 -z norelro -z notext --build-id=none --hash-style=sysv \
    -u mod_entry -u shared -u back -u constructors -u elsewhere -u elsewhere_code -o $b/other.so $b/elsewhere.o $b/mod.o $b/game.o $b/gen.o $b/vm.a
python3 pack.py $b/other.so $b/other.bin > /dev/null
"$PS5_PAYLOAD_SDK/bin/prospero-clang" -O1 -std=gnu17 -Wall -Wextra -ffile-prefix-map=$HOME=. -o ../completionist-ps5.elf loader.c image.S
ls -l ../completionist-ps5.elf
