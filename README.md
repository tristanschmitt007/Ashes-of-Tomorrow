# Ashes of Tomorrow

Isometric post-apocalyptic RPG (Godot 4, GDScript). Central Europe, 2197. Every clock stopped at 03:17.

## Run it

1. Install or unpack **Godot 4.8 stable** (standard build, not .NET).
2. Open `project.godot` with Godot (first start imports all assets, this takes one to two minutes), then press F5.
   Command line: `Godot_v4.8-stable_win64.exe --path <this folder>`

## Controls

Left click: walk, talk, use, attack. Right click: examine. Mouse wheel: zoom. Middle mouse: move the camera.
`I` inventory, `C` character, `J` journal, `K` crafting, `Tab` local map, `A` attack mode, `V` or `Q` FOCUS (aimed fire),
`S` sneak, `R` reload, `X` switch weapon, `Space` end turn, `F5` quick save, `F9` quick load, `F12` screenshot, `Esc` menu.
The game window scales to the screen; switch to fullscreen in the settings for the sharpest picture.

## Honest status (build 0.3, work in progress)

In the game and covered by automated tests (`tools/run_tests.sh`, 18 suites):
character creation (attributes, traits, backgrounds, tag skills), character sheet with level-up and 68 perks,
inventory with drag and drop, barter, crafting (119 recipes), 83 weapons and 38 armours with random perks on rare
finds, turn-based hex combat with aimed shots and the FOCUS mode, save and load slots, settings, journal, local map,
the world map with free travel and random encounters, the town of Eisenheim, the trading town Kreuzweg with three
linked quests, the raider camp Rustpit, the Brute camp Bonefield, and the three dungeon levels below Eisenheim
that end at the First Door.

Not in the game yet: mutations, the companions menu, survival beyond hunger, thirst and fatigue, bosses, vehicles
you can obtain, and every world map location except the five above (the map says so when you arrive).
The main quest currently ends at the First Door. The nine endings exist as a screen but cannot be reached.

Known rough edges: nobody has played it from start to finish by hand yet, so balance is a first guess.
Graphics are being re-rendered at double resolution; until that is complete some sprites are sharper than others.

See `docs/ARCHITECTURE.md` (code and data contracts), `docs/STORY.md`, `docs/WORLD.md`, `docs/BALANCE.md`,
`docs/TESTING.md` and `docs/ART_SPEC.md`. Tools under `tools/` regenerate maps and sprites.
