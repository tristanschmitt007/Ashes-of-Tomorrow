# Ashes of Tomorrow

Isometric post-apocalyptic RPG (Godot 4, GDScript). Central Europe, 2197. Every clock stopped at 03:17.

## Run it

1. Install or unpack **Godot 4.8 stable** (standard build, not .NET).
2. Open `project.godot` with Godot (first start imports all assets, this takes one to two minutes), then press F5.
   Command line: `Godot_v4.8-stable_win64.exe --path <this folder>`

## Controls

Left click: walk, talk, use, attack. Right click: examine.
`I` inventory, `C` character, `J` journal, `M` mutations, `Tab` map, `A` attack mode, `S` sneak, `R` reload,
`X` switch weapon, `Space` end turn, `F5` quick save, `F9` quick load, `F12` screenshot, `Esc` menu.

## Honest status (early build 0.1.0)

Works: main menu, the town of Eisenheim (walk around, enter buildings, day and night, weather, containers,
doors, the clinic terminal and the emergency radio, talking to Mara Voss), bottom console.

Not finished yet: character creation, inventory and character windows, journal, barter, world map, save and
load menus, crafting, mutations. Turn-based combat is implemented but not tested yet. Buttons for unfinished
windows print "not available in this build yet".

See `docs/ART_SPEC.md` for the art pipeline. Tools under `tools/` regenerate maps and sprites.
