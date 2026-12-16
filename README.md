# CompletionistVI

A menu for GTA VI on PC and PS5 that shows what is left for 100% and takes you there. It reads your progress live from the game.

<!-- pictures -->
[![Preview of the showcase video](docs/showcase.webp)](docs/showcase.mp4)

| What next | Animal areas | Tours |
|---|---|---|
| ![What Next page](docs/what-next.png) | ![Animals list](docs/animals.png) | ![Tour on the game map](docs/tour-map.png) |
<!-- /pictures -->

## What it does

- **What Next:** what still counts for 100%, closest to done first.
- **Over 4,000 entries in 50 lists:** story, exploration, activities, discovery, stunts, secrets and more.
- **Routes:** pick a spot and the game sets it as your destination.
- **Tours:** one button plans a route through the closest spots and moves on when you arrive.
- **Animals and fish:** shows the areas where they live on the game's map.
- **Nearby alerts:** tells you when you pass something you have not found yet.
- **Hint level:** see the exact spot of hidden things, or only a circle of 50, 100 or 150 m to search.
- **Safe codes:** stay hidden until you ask for them.
- Works with keyboard and controller.

## PC

You need:

- GTA VI build 1.0.2.1 on PC, story mode.
- [VISE](https://github.com/letilav0/VISE) 0.6.0 or newer, with its Luau plugin and the `scripts/lib` files it comes with.

Tested with the Vodka runner. Other runners that support VISE may work, but have not been tested.

Install:

1. Install VISE and start the game once.
2. Download the zip from the [latest release](https://github.com/bigFloofster/completionistVI/releases/latest).
3. Copy its `scripts` folder next to your runner's `.exe`, and let it merge with the one that is there.

**Update:** delete `scripts/completionist.luau` and every `scripts/lib/completionist_*.luau` first, then install the new version. Your settings and ticks are kept in `scripts/.data/completionist.json`.

**Remove:** delete the same files, and `scripts/.data/completionist.json` if you do not want to keep your ticks.

## PS5

You need:

- A jailbroken PS5 that can load `.elf` files, with ps5debug running. Tested on system software 13.60.
- GTA VI (PPSA38500) version 01.002.001. Other versions are refused, and nothing is changed.
- No other mod menu in the game, except LeonidaLoader: see below.

Start:

1. Start GTA VI, load into story mode and save.
2. Download the `.elf` from the [latest release](https://github.com/bigFloofster/completionistVI/releases/latest).
3. Send it to your PS5 with your payload sender (port 9021).
4. Wait for "CompletionistVI is ready", then hold **R3** and press **D-pad down**.

Do this again each time you start the game. **Update:** send the new version while the game runs and is not paused. Your ticks and settings stay on the PS5, in `/data/completionist`.

**With LeonidaLoader:** both can run together. Load LeonidaLoader first, then this. Tested with v0.7; v0.5b and v0.6 share the game in the same way but have not been tested. Open one menu at a time, and do not give a Leonida hotkey R3 + Down.

It is new and has been tested on one console, so save before you load it. If it says that ps5debug stopped answering, restart the PS5.

## Use

Open the menu with **F3** on PC, or hold **R3** and press **D-pad down**. You can change this on the Settings page. The bottom of the menu shows what each button does.

## Good to know

- The menu is in English.
- Some lists cannot be read from the game. You tick those yourself.
- For offline story mode only. It does not change your progress or your save.

## For developers

`scripts/` is the mod, `tests/` runs with VISE's `vise-mod-test`. The scripts in `tools/` made the lists. They need data extracted from your own copy of the game, which is not included.

Every push to `main` is tested and built by GitHub: the PC zip and the PS5 `.elf` are on the run's page under Actions. A tag like `v1.0.0` also makes a draft release with both. The PS5 part is in [ps5](ps5).

## Credits and licence

The code is under the [MIT License](LICENSE). The built PS5 `.elf` contains parts of the PS5 payload SDK, so that file as a whole is under the GPL, version 3 or later. Positions come partly from other projects: see [CREDITS.md](CREDITS.md) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).

This is an unofficial fan project, not connected to Rockstar Games or Take-Two Interactive. It contains no game files.
