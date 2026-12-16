#!/usr/bin/env bash
# Builds completionist-ps5-test.elf. Needs get_tools.sh first.
set -e
cd "$(dirname "$0")"
LLVM=${LLVM:-~/ps5dev/llvm}; export PS5_PAYLOAD_SDK=${PS5_PAYLOAD_SDK:-~/ps5dev/sdk/ps5-payload-sdk} LLVM_CONFIG=$LLVM/bin/llvm-config
mkdir -p build
UI="-DUI_KIND_HASH=0x4EF5FD08u -DUI_PARENT_HASH=0xB6F1FDC2u -DUI_TITLE_AT=0x28 -DUI_BODY_AT=0x18 -DUI_SECONDS_AT=0x04"
$LLVM/bin/clang -target x86_64-pc-freebsd12-elf -ffreestanding -fno-builtin -nostdlib -fPIC -fvisibility=hidden -fno-stack-protector -fno-jump-tables -mno-red-zone -O1 -std=gnu17 -Wall -Wextra -Werror $UI -c game.c -o build/game.o
$LLVM/bin/ld.lld -T game.ld -nostdlib --no-undefined --build-id=none -o build/game.elf build/game.o
$LLVM/bin/llvm-readelf -r build/game.o | grep -E 'R_X86_64_(64|32|GOT)' && { echo "has absolute addresses"; exit 1; } || true
$LLVM/bin/llvm-objcopy -O binary build/game.elf build/game.bin
"$PS5_PAYLOAD_SDK/bin/prospero-clang" -O1 -std=gnu17 -Wall -Wextra -o completionist-ps5-test.elf loader.c image.S
ls -l build/game.bin completionist-ps5-test.elf
