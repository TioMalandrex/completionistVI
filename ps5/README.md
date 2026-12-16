# PS5

For now this is a small test: it shows one message in the game with your story progress, then takes its hook out again.
It only reads. It needs a jailbroken PS5 with ps5debug running and GTA VI (PPSA38500) 01.002.001, loaded into the story. Load no other menu.

- `get_tools.sh` downloads the compiler and the PS5 SDK (Linux x64).
- `build.sh` makes `completionist-ps5-test.elf`.
- `test.sh` tries the loader against `fake_game.c` on the PC.
- `python send.py <PS5 address> <elf>` sends it to the PS5 (port 9021).

The source here is MIT. The built `.elf` contains parts of the [PS5 payload SDK](https://github.com/ps5-payload-dev/sdk), so the `.elf` as a whole is under the GPL, version 3 or later.
