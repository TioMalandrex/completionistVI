"""Builds the PC zip. usage: package.py <version>   ->  dist/CompletionistVI-<version>.zip"""
import re, sys, zipfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
version = sys.argv[1]
if not re.fullmatch(r"[A-Za-z0-9.-]+", version):
    sys.exit("bad version")

# The readme's pictures are not in the zip.
readme = (root / "README.md").read_text("utf8")
readme = re.sub(r"<!-- pictures -->.*?<!-- /pictures -->\n+", "", readme, flags=re.S)
files = {"README.md": readme.encode()}
for name in ("LICENSE", "CREDITS.md", "THIRD_PARTY_NOTICES.txt"):
    files[name] = (root / name).read_bytes()
for path in [root / "scripts/completionist.luau", root / "scripts/completionist_import.luau", *sorted((root / "scripts/lib").glob("completionist_*.*"))]:
    files[path.relative_to(root).as_posix()] = path.read_bytes()

out = root / "dist" / f"CompletionistVI-{version}.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for name, data in files.items():
        info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = 0o644 << 16
        z.writestr(info, data if name.endswith(".png") else data.replace(b"\r\n", b"\n"))
print(out.name, len(files), "files")
