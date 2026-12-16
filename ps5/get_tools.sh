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

# Luau: the PS5 version carries its own copy of the script engine, and its compiler runs here.
git clone -q --depth 1 --branch 0.750 https://github.com/luau-lang/luau luau
[ "$(git -C luau rev-parse HEAD)" = d87dca357ec377579c12e68651356f7d08fbedfb ]
make -s -C luau -j"$(nproc)" config=release luau-compile

# VISE's UI kit and its letter sheet
curl -fsSL --retry 3 -o vise.zip https://github.com/letilav0/VISE/releases/download/v0.6.0/VISE-Runner-Bundle-0.6.0-windows-x64.zip
echo "b4ca6e45c62f8eab523cbfc78bdc386831e7e908ee271f745964c14f002515ae  vise.zip" | sha256sum -c
python3 - <<'P'
import pathlib, zipfile
out = pathlib.Path("kit"); out.mkdir(exist_ok=True)
for n in (z := zipfile.ZipFile("vise.zip")).namelist():
    if "/scripts/lib/" in "/" + n and not n.endswith("/"):
        (out / n.split("/")[-1]).write_bytes(z.read(n))
P
rm vise.zip
