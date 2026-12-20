# CompletionistVI

A menu for GTA VI on PC and PS5 that shows what is left for 100% and takes you there. It reads your progress live from the game.

*Ein Menü für GTA VI auf PC und PS5: Es zeigt, was dir bis 100 % noch fehlt, und bringt dich hin. Deinen Fortschritt liest es live aus dem Spiel.*

<!-- pictures -->
![The menu on the Exploration page](docs/portwatch/2-exploration.jpg)

| What Next | A list, open under its line | Nearby on the minimap, and the progress box |
|---|---|---|
| ![What Next page](docs/portwatch/1-what-next.jpg) | ![Cards, open under their line](docs/portwatch/3-cards.jpg) | ![Minimap with a pin, and the progress box](docs/portwatch/4-minimap.jpg) |

| Lists on the map | Trophies | Search |
|---|---|---|
| ![Cards and art on the game's map](docs/portwatch/6-map.jpg) | ![Trophies page](docs/portwatch/10-trophies.jpg) | ![Searching by name](docs/portwatch/11-search.jpg) |

| Map page | Themes |
|---|---|
| ![Map page](docs/portwatch/5-map-page.jpg) | ![The six themes](docs/portwatch/7-themes.jpg) |

| The Ember theme | The menu in German |
|---|---|
| ![Exploration page in the Ember theme](docs/portwatch/9-ember.jpg) | ![Exploration page in German](docs/portwatch/8-german.jpg) |
<!-- /pictures -->

## What it does

**Shows what is left**

- **What Next:** what still counts for 100%, closest to done first.
- **Over 4,000 entries in 52 lists:** story, exploration, activities, discovery, stunts, secrets and more.
- **Live from your game:** the counts and many of the ticks come from the game itself. What the game does not tell, you tick yourself.
- **Trophies:** all 55 on one page, with what to do for each. The ones the game counts fill in by themselves; the rest you tick yourself.
- **Progress box:** a small box on the screen with your percentage and the count of the list you are busy with. Move it or turn it off on the Settings page.
- **Sessions:** what you found since you started the game, how fast, and the sessions before.
- **Since last time:** when you open the menu, it says what went up since you last opened it.

**Takes you there**

- **Routes:** pick a spot and the game sets it as your destination.
- **Nearest:** one button sends you to the closest one you have not found. A shortcut does it without opening the menu, and goes on to the next one when you press it again. It picks from your lists on the map, or else from everything that counts for 100%.
- **Search:** find any spot or list by name. It is on the Extras page.
- **Sorting:** lists by distance, name or card set; pages by name or with the closest to done first.
- **Tours:** one button plans a route through the closest spots and moves on when you arrive.
- **Show on map:** draws a list on the game's map as you view it (To find, Found or All): the closest ones still to find, the found ones, or all of them to see your progress. On PC every pin has its name and an icon for its list, grey once found. On PS5 the pins have their names and the game's own icon, small and faded once found.
- **Several lists at once:** press left on any line of a page to put its list on the map. The Map page shows the 200 closest spots that still count for 100% instead (picking a list turns that off again), or clears the map. Your lists are put back the next time you play.
- **Nearby on the minimap:** collectibles you have not found show on the minimap when you come close. You pick how close, from 10 to 300 m, and whether you get a message as well. With lists on the map, it only shows those lists.
- **Animals and fish:** shows the areas where they live on the game's map.

**Spoils only what you want**

- **Hint area:** see the exact spot of hidden things, or only a circle of 5, 10, 25, 50, 100 or 150 m to search.
- **Safe codes:** stay hidden until you ask for them.

**Fits how you play**

- **Only a nudge:** set Hint Area to a circle and Nearby on Minimap to 10 or 25 m. You still do the searching.
- **Everything, fast:** set Hint Area to the exact spot, Nearby on Minimap to 300 m, and use tours and Everything for 100%.
- **PC and PS5:** your ticks can go from one to the other (see [below](#your-ticks-on-pc-and-ps5)).
- **Keyboard and controller,** with Xbox or PlayStation button names.
- **Six themes** for the menu: Vice, Tide, Dusk, Paper, Night and Ember.
- **English, Spanish, Romanian, German and Brazilian Portuguese.** The German and Brazilian Portuguese names are the ones those games use.
- **Where you got it:** most special vehicles and weapons have no known place. When the game ticks one, the menu keeps where you were.

## PC

You need:

- [VISE](https://github.com/letilav0/VISE) 0.6.0 or newer, with its Luau plugin and the `scripts/lib` files it comes with.

Tested with the Vodka runner. Other runners that support VISE may work, but have not been tested.

Install:

1. Install VISE and start the game once.
2. Download the zip from the [latest release](https://github.com/bigFloofster/completionistVI/releases/latest).
3. Copy its `scripts` folder next to your runner's `.exe`, and let it merge with the one that is there.

**Update:** delete `scripts/completionist.luau`, `scripts/completionist_import.luau` and every file in `scripts/lib` that starts with `completionist_` first, then install the new version. Your settings and ticks are kept in `scripts/.data/completionist.json`.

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

Do this again each time you start the game, or let it load by itself (below). **Update:** send the new version while the game runs and is not paused. Your ticks and settings stay on the PS5, in `/data/completionist`.

**With LeonidaLoader:** both can run together. Load LeonidaLoader first, then this. Tested with v0.7; v0.5b and v0.6 share the game in the same way but have not been tested. Open one menu at a time, and do not give a Leonida hotkey R3 + Down or R3 + Up.

**Load it by itself:** add the `.elf` to your payload manager's autoload list, after ps5debug. Started before the game, it waits for GTA VI and loads each time the game starts.

See [Known issues](#known-issues) first.

## Use

Open the menu with **F3** on PC, or hold **R3** and press **D-pad down**. The same buttons close it. **R3** and **D-pad up** send you to the closest spot still to find, with the menu closed; you can pick a key for it too. You can change them all on the Settings page. The icons at the top are the pages; a star means that a line counts for 100%.

| | Keyboard | PlayStation | Xbox |
|---|---|---|---|
| Move | Arrows | D-pad | D-pad |
| Change page | Q / E | L1 / R1 | LB / RB |
| Open a list under its line and close it again, set or clear a route, show an animal's areas | Enter | Cross | A |
| Close the list, then the menu | Backspace | Circle | B |
| On a page: start a tour, or clear the route. In a list: mark as found or not found | Space | Square | X |
| Go to the nearest one. For animals: route to the closest area | F | Triangle | Y |
| Show a list's spots on the map, or take them off | Left | D-pad left | D-pad left |
| In a list: show a safe's code, or the exact spot of a hidden thing | Right | D-pad right | D-pad right |

On top of an open list, **Sort** picks its order (closest, name, or the set a card belongs to) and **Show** what it shows: the ones to find, the found ones, or all. Change them with left and right. Lists with no places, like Vehicles, only have Show.

The bottom of the menu shows what the main buttons do where you are. Things with no place on the map, like most vehicles and weapons, are ticked with Enter / Cross / A too.

**Two kinds of numbers:** the numbers on a page are the game's own whenever the game has one. Marking something as found by hand only changes the list inside, so the game's number does not move until the game counts it.

**Settings,** on the Map and Settings pages:

| Setting | What it does |
|---|---|
| Keyboard Shortcut, Controller Shortcut | What opens and closes the menu. If another mod uses F3, pick another F key, Home or End. |
| Nearest: Keyboard, Nearest: Controller | What sends you to the closest spot still to find without opening the menu: of your lists on the map, or else of everything that counts for 100%. The keyboard one is off until you pick a key. |
| Hint Area | How close the menu leads you to hidden things. |
| Nearby on Minimap | How close you must be for a collectible you have not found to show on the minimap (and the map): 10, 25, 50, 100, 200 or 300 m, or off. |
| Nearby Messages | A message too when one of them shows up, or only the minimap. |
| Auto Next Destination | When you find the spot you were sent to, go on to the next one of that kind. |
| Tour Length | 5 to 20 stops. |
| Spots on the Map | How many of the closest spots still to find "Show on map" draws: 12, 24 or 48. The Found and All views always show every one. |
| Circle Size | How big those circles are. |
| Progress Box | Where the box with your percentage is, or off. |
| Sort Pages | The order of the lines on a page: standard, closest to done, or by name. |
| Theme | The colours of the menu: Vice, Tide, Dusk, Paper, Night or Ember. |
| Button Names | PlayStation, Xbox or automatic. |
| Language | English, Spanish, Romanian, German or Brazilian Portuguese. Restart the game after changing it: the names of places change at the next start. |

## Your ticks on PC and PS5

Your ticks are in one file: `scripts/.data/completionist.json` on PC, `/data/completionist/completionist.json` on PS5 (copy it with FTP).

- **To PC:** put the other file in `scripts/.data/` and name it `completionist_import.json`. Start the game: the ticks are added to yours.
- **To PS5:** put the other file in `/data/completionist/` and name it `import.json`. Load the mod: the ticks are added to yours.

Ticks are only added, never taken away. Trophies you ticked stay where they are: PC and PS5 have their own. Each file is used once. Update both copies first, and start each one once before you copy its file: from v1.6.0 on, a long list of ticks is saved in a way that PC can read.

## Known issues

**Controls**

- **PC, controller, in a vehicle:** while the menu is open, the D-pad, L1 and R1 also reach the game, so it may aim, attack or use something. The menu can only read a button that the game still gets. Stop somewhere quiet first, or use the keyboard. On foot the menu keeps these buttons to itself, and you can only walk.
- **PC:** VISE only recognises Xbox controllers. With any other, Automatic shows PlayStation names. If that is wrong, change Button Names.

**Lists**

- **Challenges** only show a count. The game has no list of them that the mod can read: see Progress, Challenges in the pause menu.
- **Trophies:** the game does not tell a mod which trophies you have. The menu can only see the ones that are a count, so you tick the rest yourself.
- **Books & Comics** and some other lists are not kept by the game, so you tick them yourself.
- **Standout Vehicles and Weapon Variants:** only 28 of the vehicles have a known place.
- **Positions** come partly from players, so a few may be off, or lead to something you cannot use, like an arcade machine that is only there for show. Please report them.

**Languages**

- The names the game gives things stay in English, except in German and Brazilian Portuguese: there they are the names of the German and the Brazilian Portuguese game. Letters the menu's font does not have, like á or ș, are written plainly. Trophy names are in English in every language.

**PS5**

- It has been played on one console only, so save before you load it. If it says that ps5debug stopped answering, restart the PS5.

## Report a problem

On the Settings page, pick **Report a Problem**. It writes what is needed to the log: `vise.log` next to your runner's `.exe` on PC, `/data/completionist/log.txt` on PS5. Open an [issue](https://github.com/bigFloofster/completionistVI/issues) and attach that file. For a wrong position, the list and the name of the spot are enough.

## Is it safe?

It is for offline story mode only. It reads your progress and sets destinations and map markers. It does not change your progress or your save.

## For developers

`scripts/` is the mod, `tests/` runs with VISE's `vise-mod-test`. The scripts in `tools/` made the lists. They need data extracted from your own copy of the game, which is not included.

Every push to `main` is tested and built by GitHub: the PC zip and the PS5 `.elf` are on the run's page under Actions. A tag like `v1.0.0` also makes a draft release with both. The PS5 part is in [ps5](ps5).

## Credits and licence

The code is under the [MIT License](LICENSE). The built PS5 `.elf` contains parts of the PS5 payload SDK, so that file as a whole is under the GPL, version 3 or later. Positions come partly from other projects: see [CREDITS.md](CREDITS.md) and [THIRD_PARTY_NOTICES.txt](THIRD_PARTY_NOTICES.txt).

This is an unofficial fan project, not connected to Rockstar Games or Take-Two Interactive. It contains no game files.
