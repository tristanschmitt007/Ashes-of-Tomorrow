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

## Honest status (build 0.4, work in progress)

In the game and covered by automated tests (`tools/run_tests.sh`, 33 suites, all passing on the build machine):
character creation, character sheet with level-up and 68 perks, inventory, barter, crafting, 83 weapons and 38
armours with random perks on rare finds, turn-based combat with aimed shots and the FOCUS mode, save and load,
settings, journal with quest tracking, local map, the world map with free travel and random encounters.
New in 0.4: every one of the 161 world locations can be entered (10 hand-made maps, 151 generated ones, 176
generated dungeon levels below them), eleven biomes with their own ground, plants, trees and weather, a vegetation
layer that moves in the wind, 24 mutations, survival and medicine (needs, radiation, injuries, diseases, rest), six
companions with orders and personal quests, eleven bosses with announced special attacks and peaceful ways out,
environmental puzzles, traps and dungeon events, a job board, faction standing with six entry quest lines, eight
side quests, the overgrown roadhouse "The Last Litre", the amusement park Lunapark Seebad, the alien crash site.

Honest limits: generated places and dungeon levels are checked by reachability tests, not played by hand one by one.
Nobody has played the game from the first minute to an ending yet. Balance of ammunition, prices and mutations is a
first pass. Vehicles cannot be obtained yet. Water cannot be swum. Companions do not feel hunger. The main quest
runs to the First Door and the seals; the nine endings exist, the path to each has not been played through.
Frame rate was measured only with a software renderer on the build machine, not on a graphics card.
