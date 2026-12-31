# Ashes of Tomorrow

Isometric post-apocalyptic RPG (Godot 4, GDScript). Central Europe, 2197. Every clock stopped at 03:17.

## Run it

You need **Godot 4.8 stable** (the standard build, not .NET). It is free: https://godotengine.org/download

- **Windows:** put the Godot program (for example `Godot_v4.8-stable_win64.exe`) into this folder, or have it in the
  PATH, and start `start_windows.bat`. The first start prepares the pictures and sounds, which takes one to two
  minutes. If no Godot is found, the file says in plain words what to do. (The file was written on a Linux build
  machine and has not been run on Windows yet.)
- **Any system:** open `project.godot` with Godot (the first start imports all assets), then press F5.
  Command line: `godot --path <this folder>`

## Controls

The help window in the game (menu, HELP) lists everything; this is the same list in short.

| Input | What it does |
|---|---|
| Left click | walk there; talk to a person; use a door, crate or switch; search a body; attack an enemy |
| Hold left button | keep walking towards the cursor |
| `W` `A` `S` `D` | walk yourself: up, left, down, right on the screen; two keys together go along the tiles |
| `Shift` | the other pace while held, or for one click (walk if you run, run if you walk) |
| Right click | look at what is under the cursor; held with a gun or something to throw in the hand: aim |
| Hold right button | with a weapon in the hand: raise it and aim at the cursor, also while walking; a left click then attacks who is under the cursor and starts the fight |
| Mouse wheel | zoom |
| Middle button drag, arrow keys | move the camera; `Home` brings it back |
| `E` | use what is in reach: a door, a crate, a body, somebody to talk to |
| `G` | walk or run |
| `Ctrl` | sneak on or off |
| `L` or `F` | flashlight on or off (you need one in the pack) |
| `B` | attack mode: the next click attacks anyone |
| `V` or `Q` | FOCUS: aimed shots at the target under the cursor |
| `R`, `X` | reload; swap between your two weapons |
| `N` | non-lethal blows on or off |
| `1` to `9` | use an ability of the ability bar (mutations) |
| `Space` or `Enter` | end your turn in a fight |
| `I`, `C`, `M` | inventory, character, mutations |
| `J`, `P`, `K` | journal, companions, crafting |
| `T`, `H` | rest and wait; medical |
| `Tab` | map of the area |
| `Esc` | menu, or close the open window |
| `F5`, `F9`, `F12` | quicksave, load the quicksave, screenshot |

In conversations `1` to `9` and `0` pick an answer. In the inventory a double click uses or wears a thing and a right
click opens its menu. At a trader Shift + click moves ten and a right click moves all.
The game window scales to the screen; switch to fullscreen in the settings for the sharpest picture.

## Honest status (build 0.4, work in progress)

The full picture, phase by phase, is in `docs/ROADMAP.md`. In short:

In the game and covered by automated tests (`tools/run_tests.sh`, 55 suites): character creation, character sheet
with level-up and 68 perks, inventory, barter, crafting, weapons and armour with random perks on rare finds, a rare variant with a special property for each of the 82 normal weapons (marked with a star),
turn-based combat with aimed shots and the FOCUS mode, save and load, settings, journal with quest tracking, the map
of the area, the world map with free travel and random encounters. Every one of the 161 world locations can be
entered (10 with hand-made maps, 151 generated, with generated dungeon levels below them). Eleven biomes with their own
ground, plants and weather, a vegetation layer that moves in the wind, 24 mutations, survival and medicine, six
companions, eleven bosses, environmental puzzles, traps and dungeon events, job boards, six factions with standing and
entry quest lines, side quests, the roadhouse "The Last Litre", the amusement park Lunapark Seebad, the alien crash site.

New in the fourth wave: sixteen 3D building shells that can be entered (filling station, diner, garage, shop, farm
houses, barn, greenhouse, infirmary, brick block, camp gate, factory ruin, shack, caravan, container) stand in
generated villages, towns, farmsteads, camps and ruins and at the roadhouse, furnished with sixteen pieces of 3D
furniture that can be searched; 3D trees, bushes and ground plants grow in the biomes; six mutation quests; a bot
that plays the main chain and one that presses every button (`docs/QA_REPORT.md`); load times and memory were cut
(`docs/PERFORMANCE.md`); the help window lists every key.

Honest limits:

- Nobody has played the game by hand from the first minute to an ending. The bots are not a player.
- Generated places and dungeon levels are checked by reachability tests, not walked one by one.
- Frame rate was measured only with a software renderer on the build machine, never on a graphics card.
- Balance of ammunition, prices and mutations is simulated, not play-tested.
- Vehicles cannot be obtained. Water cannot be swum. Companions do not feel hunger. Patrols do not walk.
- The main quest runs to the First Door and the seals; the nine endings exist, but not every path to one was played.
- `start_windows.bat` has not been run on a Windows machine.
- When a building shell is closed, people on its porch are hidden; a tree can stand in front of an opened interior.
- The new 3D trees do not yet turn transparent when you walk behind them (the painted ones do).

## Credits

- Ground textures: photo scans from [Poly Haven](https://polyhaven.com) (CC0), baked for this game by `tools/art_ph_floors.py`.
- Characters, creatures, buildings and props: models generated for this project and rendered to sprites by the `tools/art_*.py` scripts.
- Wolf, stag and doe: models made for this project, rendered to sprites by `tools/art_tripo_chars.py --beast`; their calls are synthesised by `tools/audio_sfx.py`.
- The star glyph (`assets/fonts/AshesStar.ttf`) was drawn for this project.
- Footsteps: recordings from Kenney's "Impact Sounds" and "RPG Audio" packs (CC0, www.kenney.nl), cut and levelled by `tools/audio_steps.py`.
