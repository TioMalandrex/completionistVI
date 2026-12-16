# PS5

`mod/` is CompletionistVI for PS5: the same scripts as on PC, with their own copy of the script engine (Luau), because VISE does not run on PS5.
It needs a jailbroken PS5 with ps5debug running and GTA VI (PPSA38500) 01.002.001, loaded into the story. Load no other menu, except LeonidaLoader before it.

Send `completionist-ps5.elf` to the PS5 (port 9021). When it says it is ready, press R3 + Down. Load it again after each start of the game.
To update, send the new version while the game runs and is not paused: it takes the place of the old one.
Your ticks, your settings and the log are in `/data/completionist` on the PS5.

Building (Linux x64):

- `get_tools.sh` downloads the compiler, the PS5 SDK, Luau and VISE's UI kit.
- `mod/build.sh` makes `completionist-ps5.elf`.
- `mod/test.sh` runs it on the PC against a fake game. `mod/sim.sh` runs only the scripts, and `mod/render.py` draws what they show.
- `python send.py <PS5 address> <elf>` sends it.

The other files here are a small first test: it shows one message with your story progress, then takes its hook out again (`build.sh`, `test.sh`).

The source here is MIT. The built `.elf` contains parts of the [PS5 payload SDK](https://github.com/ps5-payload-dev/sdk), so the `.elf` as a whole is under the GPL, version 3 or later.
