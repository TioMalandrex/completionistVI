#!/usr/bin/env bash
# Downloads the compiler and the PS5 payload SDK into ~/ps5dev (Linux x64, needs curl, zstd, python3).
set -euo pipefail
mkdir -p ~/ps5dev/{llvm,sdk}
cd ~/ps5dev
curl -fsSL --retry 3 -o llvm.tar.zst https://github.com/llvm/llvm-project/releases/download/llvmorg-23.1.8/LLVM-23.1.8-Linux-X64.tar.zst
curl -fsSL --retry 3 -o sdk.zip https://github.com/ps5-payload-dev/sdk/releases/download/v0.50/ps5-payload-sdk.zip
echo "d14d3b1a4aa77813d489e79ea27c9dd8f9d560f6be416ece307dffaf8e3a4c0b  llvm.tar.zst" | sha256sum -c
echo "2993a69e52fea04a32bf1753318fc60b3f918ab635bdf946870e7d1849557bb2  sdk.zip" | sha256sum -c
zstd -dc --long=31 llvm.tar.zst | tar -x -C llvm --strip-components=1 --wildcards \
    '*/bin/clang' '*/bin/clang-23' '*/bin/clang++' '*/bin/clang-cpp' '*/bin/lld' '*/bin/ld.lld' '*/bin/llvm-config' \
    '*/bin/llvm-ar' '*/bin/llvm-nm' '*/bin/llvm-objcopy' '*/bin/llvm-ranlib' '*/bin/llvm-readelf' '*/bin/llvm-readobj' \
    '*/bin/llvm-strip' '*/lib/clang/*/include/*'
python3 -c "import zipfile; zipfile.ZipFile('sdk.zip').extractall('sdk')"
chmod +x sdk/ps5-payload-sdk/bin/*
rm llvm.tar.zst sdk.zip
