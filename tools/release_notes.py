"""Print the release notes of one version: its part of CHANGELOG.md, then what to download.

python tools/release_notes.py v1.2.0
"""
import pathlib
import re
import sys

FOOTER = """\
**Download:** the `.zip` for PC, the `.elf` for a jailbroken PS5. How to install: [README](https://github.com/bigFloofster/completionistVI#readme).
The `.elf` as a whole is under the GPL, version 3 or later. Its source is in this repository."""

tag = sys.argv[1]
text = (pathlib.Path(__file__).parent.parent / "CHANGELOG.md").read_text(encoding="utf-8")
parts = re.split(r"^#+ (v\S+)[ \t]*$", text, flags=re.M)
notes = dict(zip(parts[1::2], parts[2::2])).get(tag, "").strip()
if not notes:
    sys.exit(f"CHANGELOG.md has no notes for {tag}")
if FOOTER.splitlines()[1] not in notes:
    notes += "\n\n" + FOOTER
sys.stdout.buffer.write((notes + "\n").encode("utf-8"))
