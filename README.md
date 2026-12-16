# Completionist

A menu for GTA VI on PC that shows what is left for 100% and takes you there. It reads your progress live from the game.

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
- **Safe codes:** stay hidden until you ask for them.
- Works with keyboard and controller.

## What you need

- GTA VI build 1.0.2.1 on PC, story mode.
- [VISE](https://github.com/letilav0/VISE) 0.6.0 or newer, with its Luau plugin and the `scripts/lib` files it comes with.

Tested with the Vodka runner. Other runners that support VISE may work, but have not been tested.

## Install

1. Install VISE and start the game once.
2. Download the zip from the [latest release](https://github.com/bigFloofster/completionist/releases/latest).
3. Copy its `scripts` folder next to your runner's `.exe`, and let it merge with the one that is there.

**Update:** delete `scripts/completionist.luau` and every `scripts/lib/completionist_*.luau` first, then install the new version. Your settings and ticks are kept in `scripts/.data/completionist.json`.

**Remove:** delete the same files, and `scripts/.data/completionist.json` if you do not want to keep your ticks.

## Use

Open the menu with **F3**, or hold **R3** and press **D-pad down**. You can change both on the Settings page. The bottom of the menu shows what each button does.

## Good to know

- The menu is in English.
- Some lists cannot be read from the game. You tick those yourself.
- For offline story mode only. It does not change your progress or your save.

## For developers

`scripts/` is the mod, `tests/` runs with VISE's `vise-mod-test`. The scripts in `tools/` made the lists. They need data extracted from your own copy of the game, which is not included.

Every push to `main` is tested and built by GitHub: the PC zip and the PS5 `.elf` are on the run's page under Actions. A tag like `v1.0.0` also makes a draft release with both. The PS5 part is in [ps5](ps5).

## Credits and licence

The code is under the [MIT License](LICENSE). Positions come partly from other projects: see [CREDITS.md](CREDITS.md) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).

This is an unofficial fan project, not connected to Rockstar Games or Take-Two Interactive. It contains no game files.
