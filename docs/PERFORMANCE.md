# Performance

What the game costs in memory and time, what was changed in wave 4 (agent A39) and how to measure it again.
All numbers come from `tests/t_perf.gd`.

**Read this first.** The build machine has no graphics card. Load times, texture sizes, path finding, AI and saves
were measured headless and are real. Everything about drawing was measured with a software renderer (Mesa llvmpipe
under xvfb, 4 shared CPU cores): those numbers are only good for comparing one variant with another in the same run.
Section 8 lists what has never been measured on a GPU.

## 1. Summary

| What | Before | After |
|---|---|---|
| Enter a map, nothing cached (32 maps: median / slowest) | 1267 ms / 2852 ms | 335 ms / 837 ms |
| Hand-made maps over the 2 s target | 4 of 14 (Kreuzweg, Bonefield, Roadhouse, Seebad Luna) | none |
| Enter a map again (median / slowest) | 60 ms / 154 ms | 61 ms / 157 ms |
| First map after starting the game | 1348 ms | 862 ms |
| Texture memory of one map, estimate (median / largest) | 482 MB / 1076 MB | 193 MB / 426 MB; texture detail HALF 80 MB / 167 MB |
| Texture cache after 30 map changes over 6 maps | 2100 MB, never shrinks | at most 622 MB, 388 MB at the end |
| Video memory the renderer reports: Eisenheim, then Kreuzweg, e2_b1, Glashuette | 597, 1430, 1725, 1764 MB | 322, 564, 414, 499 MB |
| One 7488x2304 character sheet: load time / video memory | 150 to 240 ms / 92 MB | 4 to 8 ms / 23 MB |
| Frame cost at full quality, software renderer, 6 outdoor cases | 100 % | 84 to 89 % |
| Nodes, resources, orphan nodes gained over 30 map changes | 0 / 0 / 0 | 0 / 0 / 0 |

Not changed because nothing was wrong: path finding (median 0.12 ms across Eisenheim), AI with 20 hostile actors
(99 % of frames under 8.2 ms), saving after 40 generated places (61 ms, 1.3 MB). Details in sections 6 and 7.

## 2. Textures

The art is drawn at double resolution. The 36 big character sheets alone are 924 megapixels: 4.9 GB as plain RGBA
with mipmaps. Before wave 4 `DB.tex()` loaded a texture the first time it was asked for and kept it until the game
ended, so video memory only ever grew.

### 2.1 The cache (`scripts/core/db.gd`, block "A39: texture cache")

* `MapView.load_map()` calls `_a39_prefetch()`, which lists what the map will show (floors that occur in the floor
  rows, props, roofs, the sheets of its actors and of the party) and hands the list to `DB.tex_begin(paths)`.
* `tex_begin()` first frees world art that only the cache still holds (`tex_trim()`): least recently used first,
  until the unused rest fits into `DB.tex_keep_bytes` (256 MB), so the way back to the map before stays fast.
  A texture counts as used while any node holds it (reference count), so nothing on screen can lose its picture.
  Only paths under `chars/ props/ roofs/ walls/ floors/ flora/` are ever freed; interface art stays.
* The missing textures are then loaded by up to six `Thread`s (cores minus one) while the main thread builds the
  map. `DB.tex(path)` hands out a finished texture, takes the job over if no thread has started it, or waits for it.
  `DB.tex_end()` at the end of `load_map()` collects the rest and joins the threads.
* One second after a map is built `tex_trim()` runs again, when the nodes of the old map are gone.
* `DB.tex_stats()` returns `{n, bytes, unused, world, loads, ms, freed, half}`. Bytes are an estimate: width x height
  x 4 (1 for a block compressed texture) x 4/3 for the mipmaps.
* The sheets with the extra poses of a figure (`chars/<figure>_x`: drawing, reloading, using, and carrying a long gun
  in both hands) are not in the prefetch list. A figure loads its sheet when it first shows one of those poses, about
  18 MB per kind of figure by the estimate above. Whoever carries a long gun openly (the player, companions, guards)
  therefore holds one all the time; `t_perf` counts these sheets apart and limits them to 160 MB.

Two engine facts found on the way, both worth knowing before anybody changes this code:
`ResourceLoader.load_threaded_request()` runs as a low priority pool task (one thread on four cores, no gain), and
`ResourceLoader.load()` inside a `WorkerThreadPool` task was three times faster but made the engine hang at exit in
three of four runs. Own `Thread` objects do neither.

A saved game loaded from inside the game holds the old and the new map for about one second, until the trim
(read from the code, not measured).

### 2.2 GPU texture compression (`assets/chars/*.import`)

Tested on real sprites, as asked:

| Format | Size | Error on one row of `tp_player` | Seen at 100 % and enlarged | Decision |
|---|---|---|---|---|
| Lossless (as before) | 4 bytes a pixel | none | reference | props, roofs, walls, floors, flora, small sheets |
| S3TC / DXT5 | 1 byte a pixel | PSNR 35 dB | 4x4 blocks clearly visible on faces and cloth | rejected |
| BPTC / BC7 (`compress/mode=2`, `compress/high_quality=true`) | 1 byte a pixel | PSNR 42.5 dB | no difference found | used for the 36 big sheets |

How BC7 was checked: `--perf=bc7` draws one still frame at 2560x1440 with the sheets as imported, swaps every
compressed sheet on screen for its lossless import and draws the frame again. Two frames without a swap differ in
0 pixels, so every difference comes from the compression.

| Frame | Sprites / sheets | Largest difference (of 255) | Pixels off by more than 8 |
|---|---|---|---|
| Eisenheim, player and Mara, zoom 1.8 | 5 / 3 | 9 | 1 |
| Eisenheim, hounds, zoom 1.8 | 5 / 3 | 9 | 3 |
| Kreuzweg | 39 / 10 | 10 | 2 |
| Bonefield, zoom 1.6 | 17 / 6 | 13 | 5 |
| Kladivo works, the Foreman, zoom 1.8 | 4 / 3 | 13 | 21 |
| Mutterschacht, the Mother, zoom 1.8 | 6 / 3 | 14 | 21 |

No pixel was off by more than 16. The crops were viewed at 100 % and enlarged four times: the pictures cannot be
told apart. All 36 sheets were also compared whole against their lossless import (alpha weighted): PSNR 43.9 to
52.8 dB, the lowest being `tp_foreman`, `tp_mother` and `tp_pip`.

The 36 sheets are every `assets/chars/tp_*.webp` plus `tp_foreman.png`, `tp_mother.png` and `foreman.png`
(17 to 69 megapixels each). The smaller, older sheets (4 to 10 megapixels) stay lossless.

Cost of this choice:

* The import pass compresses the sheets once: 8 minutes 20 seconds on the 4-core build machine. **The first start of
  the editor on another machine does the same once** (`.godot/` is not in the repository).
* `.godot/imported` grew from about 650 MB to 1.8 GB (1174 MB of `.bptc.ctex` files). The repository does not grow.
  An exported game would carry those 1.2 GB.
* BC7 needs a desktop graphics card from about 2012 on. Without it Godot should decompress the sheet when it loads
  (engine behaviour, not tested here).

To go back: set `compress/mode=0` and `compress/high_quality=false` in those 36 `.import` files and import again.
To go further: props (536 MB), roofs (344 MB) and floors (196 MB, all maps together) are still lossless. They were
left alone because each kind needs its own look at 100 % first; a map now holds 50 to 300 MB of them.

### 2.3 Texture detail HALF

Setting `tex_quality` 0. `DB.apply_quality()` sets the scale `"s"` of every double resolution manifest entry
(chars, props, walls, roofs) from 2 to 1 and halves the flora atlas rectangles, then `DB.tex()` hands out each such
texture without its largest mipmap (the same pixels the GPU would use for a figure at half size: no resampling,
works for compressed and lossless art). Nothing else in the game has to know. It applies from the next map.
Measured with the renderer in Eisenheim: 318 MB of video memory at FULL, 142 MB at HALF.

## 3. Entering a map

Median of three entries each. "Cold": none of the map's textures cached. "Warm": coming back.
Generated places (`s_...`) include generating the map. Texture columns are the estimate of section 2.1.

| Map | Size | Sheets | Enter cold before | after | Enter warm after | Textures before | after FULL | after HALF |
|---|---|---|---|---|---|---|---|---|
| eisenheim | 66x60 | 4 | 1575 ms | 532 ms | 126 ms | 569 MB | 294 MB | 118 MB |
| kreuzweg | 70x64 | 10 | 2852 ms | 620 ms | 142 ms | 1076 MB | 421 MB | 154 MB |
| rustpit | 60x56 | 4 | 1384 ms | 430 ms | 110 ms | 473 MB | 210 MB | 93 MB |
| bonefield | 60x56 | 6 | 2120 ms | 352 ms | 102 ms | 885 MB | 284 MB | 103 MB |
| roadhouse | 64x56 | 6 | 2474 ms | 837 ms | 129 ms | 872 MB | 426 MB | 167 MB |
| seebad_luna | 72x66 | 5 | 2042 ms | 747 ms | 143 ms | 689 MB | 360 MB | 150 MB |
| e2_b1 | 48x42 | 3 | 878 ms | 224 ms | 26 ms | 414 MB | 152 MB | 70 MB |
| e2_b2 | 50x53 | 3 | 957 ms | 190 ms | 32 ms | 362 MB | 132 MB | 61 MB |
| e2_b3 | 46x46 | 2 | 726 ms | 172 ms | 23 ms | 261 MB | 97 MB | 44 MB |
| roadhouse_under | 36x24 | 3 | 934 ms | 273 ms | 12 ms | 414 MB | 152 MB | 70 MB |
| kladivo_works | 44x42 | 3 | 1118 ms | 182 ms | 23 ms | 393 MB | 131 MB | 78 MB |
| hollow_court | 42x42 | 3 | 854 ms | 185 ms | 23 ms | 371 MB | 122 MB | 51 MB |
| mutterschacht | 42x42 | 3 | 1074 ms | 174 ms | 21 ms | 415 MB | 134 MB | 78 MB |
| fallen_star | 40x34 | 1 | 667 ms | 233 ms | 54 ms | 253 MB | 106 MB | 51 MB |
| s_apfelhain | 74x66 | 5 | 1927 ms | 674 ms | 157 ms | 646 MB | 336 MB | 120 MB |
| s_bernsteingrube | 58x54 | 5 | 1733 ms | 504 ms | 108 ms | 608 MB | 312 MB | 114 MB |
| s_blade_camp | 44x44 | 2 | 811 ms | 354 ms | 76 ms | 266 MB | 168 MB | 62 MB |
| s_altstadt_sankt_gereon | 56x48 | 4 | 1345 ms | 465 ms | 98 ms | 544 MB | 236 MB | 99 MB |
| s_maerchenwald | 60x52 | 3 | 1223 ms | 484 ms | 110 ms | 428 MB | 258 MB | 97 MB |
| s_amber_arrow_wreck | 44x44 | 2 | 748 ms | 293 ms | 71 ms | 271 MB | 149 MB | 61 MB |
| s_bunker_hochwacht | 40x40 | 2 | 814 ms | 338 ms | 69 ms | 280 MB | 182 MB | 70 MB |
| s_bunker_hochwacht_L1 | 52x52 | 5 | 1486 ms | 515 ms | 36 ms | 558 MB | 196 MB | 85 MB |
| s_bunker_hochwacht_L2 | 58x58 | 6 | 1586 ms | 325 ms | 42 ms | 647 MB | 220 MB | 91 MB |
| s_basistunnel_sued | 40x40 | 2 | 1182 ms | 348 ms | 70 ms | 491 MB | 180 MB | 89 MB |
| s_basistunnel_sued_L1 | 52x52 | 5 | 1386 ms | 328 ms | 38 ms | 502 MB | 173 MB | 67 MB |
| s_basistunnel_sued_L4 | 62x62 | 5 | 1369 ms | 271 ms | 48 ms | 585 MB | 205 MB | 83 MB |
| s_agrarkolleg_rotenfels | 56x50 | 3 | 1179 ms | 387 ms | 92 ms | 445 MB | 196 MB | 89 MB |
| s_agrarkolleg_rotenfels_L1 | 52x52 | 4 | 1312 ms | 414 ms | 38 ms | 465 MB | 169 MB | 70 MB |
| s_agrarkolleg_rotenfels_L2 | 58x58 | 6 | 1579 ms | 235 ms | 43 ms | 640 MB | 212 MB | 81 MB |
| s_baerenschlucht | 40x40 | 2 | 906 ms | 332 ms | 67 ms | 334 MB | 190 MB | 76 MB |
| s_baerenschlucht_L1 | 52x52 | 5 | 1168 ms | 233 ms | 31 ms | 515 MB | 154 MB | 55 MB |
| s_baerenschlucht_L2 | 58x58 | 6 | 1334 ms | 189 ms | 40 ms | 716 MB | 205 MB | 67 MB |

"Before" is the old behaviour (`--old=1`: one thread, nothing freed) with the lossless sheets. Generating a place
takes 12 to 220 ms, the deepest dungeon level measured 548 ms. These times do not contain the upload of the
textures to a graphics card (headless run): see section 8.

## 4. Drawing a frame

Software renderer, 1600x900, CPU milliseconds per frame summed over all cores. Compare columns, not machines.
"As before" restores the two things section 4.1 changed, in the same run and the same frame.

| Map, hour | As before | Now, all FULL | Lights SIMPLE | No lights at all (reference) | Vegetation OFF |
|---|---|---|---|---|---|
| Eisenheim, 12 h | 593 | 508 | 392 | 248 | 460 |
| Eisenheim, 23 h | 640 | 538 | 525 | 273 | 457 |
| Kreuzweg, 12 h | 857 | 758 | 342 | 282 | 710 |
| Kreuzweg, 23 h | 928 | 782 | 607 | 383 | 743 |
| Glashuette (generated), 12 h | 582 | 515 | 235 | 230 | 392 |
| Glashuette (generated), 23 h | 583 | 495 | 477 | 283 | 412 |
| e2_b1 (indoors), 12 h | - | 210 | 205 | 135 | - |
| Eisenheim, 23 h, 2560x1440 | 1543 | 1393 | 1253 | 665 | 1175 |

Counts (Eisenheim): 668 draw calls, 960 canvas items, 25 953 primitives, 2747 nodes, 21 lights, 11 of them reaching
the screen. Kreuzweg: 600 draw calls, 43 lights, 24 reaching the screen. e2_b1: 211 draw calls.

What the numbers say: **lights are about half of a frame** (36 to 63 %). Every light whose circle touches the screen
is worked out for every pixel of every item it could reach, and the lamps of this game are large (5 to 8 hexes).
Vegetation is 5 to 24 %, the colour grade 0 to 14 %. Weather particles are within the noise: Eisenheim in rain 519 (FULL), 502
(FEW), 504 (OFF).

### 4.1 Changed at full quality (no pixel changes)

* `ext/flora.gd`: the dark backdrop polygon under the ground is no longer lit (`light_mask = 0`). It covers the
  whole screen and was shaded by every light although the ground hides it wherever a lamp reaches.
* `map_view.gd`: the player's lamp is switched off while its energy is zero (outdoors by day).

`--perf=same` proves it: Eisenheim, Kreuzweg and Roadhouse at 12 h and 22.5 h, a still frame with and without the
backdrop change: 0 differing pixels, 12 checks.

### 4.2 Looked at and left alone

* Cutting the ground mesh into chunks so that each piece meets fewer lights: the light circles are as large as the
  screen, so every chunk on screen would meet the same lights.
* There are no dynamic 2D shadows in the game (no light occluders, only the blob under each figure), so there is no
  shadow setting to add.
* Godot culls canvas items and lights outside the screen by itself; the item counts above are what is on screen.
* `project.godot` was not changed.

## 5. Settings (Settings window, DISPLAY)

| Row | Key in `G.settings` | Values | Effect |
|---|---|---|---|
| Vegetation (A02) | `flora` | OFF, LOW, FULL | ground cover |
| Lights | `lights` | SIMPLE, FULL | SIMPLE: lamps under 20 % energy are off (lamps by day), and only the eight lights nearest to the camera shine, checked four times a second |
| Weather and dust | `particles` | OFF, FEW, FULL | what falls (`ext/sky.gd`: no sheet, one layer, three layers) and the ambience particles of `ext/ambient.gd` (none, half, all). Fog, puddles, snow on the ground and the rules stay |
| Texture detail | `tex_quality` | HALF, FULL | section 2.3, from the next map |

Defaults are FULL everywhere, and FULL draws what was drawn before. The keys and their ranges are `G.PERF_SETTINGS`
at the end of `scripts/core/game.gd`; always read them with `G.perf_level(key)`, because a key that is at its
default is not kept in `G.settings` (`G.perf_keys()`: the keys exist while the settings file is read and while the
settings window is open). The reason is `tests/t_save.gd`, which compares `G.settings` with a fixed list of keys.
If that list gets the three keys, `perf_keys(false)` can go.

For a machine with 4 GB of video memory: by the estimate FULL fits now (the largest map holds 426 MB of textures
plus up to 256 MB kept from the map before). If the frame rate is low there, Lights SIMPLE is the setting to try first.

## 6. Path finding and AI

Eisenheim, 66x60 hexes, headless, three runs.

| What | Result |
|---|---|
| 60 path searches from the player to random free hexes (all found, median length 41 hexes) | median 0.12 ms, slowest 0.85 ms |
| Path to a hex next to a person | median 0.12 ms |
| One tick of the exploration AI, 26 actors (6 of the town, 20 hostile strangers) | median 0.1 ms; 39 to 54 ms once, when the 20 strangers appear and all decide at the same moment |
| Fight against the 20, 184 turns at six times speed: time from frame to frame | median 6.9 ms (the headless frame rhythm), 99 % under 8.2 ms, longest 39 to 45 ms |
| Hexes the player can reach (`reach_hexes`) | median 0.5 ms |

The search runs in the engine (`AStar2D`). Nothing was changed.

## 7. Saves and memory over time

| What | Result |
|---|---|
| New game: save | 1.9 ms, 7.6 KB |
| After entering 40 generated places: save / load (median of 5) | 61 ms / 103 ms |
| Size of that save | 1339 KB, of which 1088 KB are the 58 stored map definitions |
| Entering those 40 places | median 230 ms, slowest 483 ms |

30 map changes over Eisenheim, e2_b1, Kreuzweg, Glashuette, Rustpit, e2_b2 (last visit of each map against its
second): nodes +0, resources +0, orphan nodes 0, engine memory +0.0 to 0.1 MB. The object count rises by 76 to 111
over 18 changes (128 to 168 before); these are neither nodes nor resources, their source was not found, and the
memory they hold is below what the measurement can show.

## 8. Not measured on a graphics card

* Frame rate and frame time on any real GPU, at 1600x900 or 2560x1440. Section 4 is a software renderer.
* Whether lights are also the largest part of a frame on a GPU (expected, not shown).
* Real video memory: the driver's own overhead, and how a 4 GB card behaves when it is nearly full.
* BC7 on real hardware. The software renderer decodes it correctly and the format is standard on desktop cards;
  sampling and filtering on an actual card were not seen.
* The time to upload textures when a map opens, and whether it causes a visible hitch. The entry times of section 3
  were taken without a renderer. Compressed sheets are a quarter of the data, so it should have become shorter.
* Loader threads together with a real graphics driver (the threads only read and decode; the upload is the
  engine's).
* Fullscreen, vsync, frame pacing.

## 9. Measuring again

```
TEST_TIMEOUT=400 tools/run_tests.sh t_perf      # 5 s: cache rules, budgets, settings, a short leak run; prints PERF OK
timeout 900 ~/tools/godot --headless --path . -- --test=t_perf --perf=maps,leak --out=/tmp/x.json
timeout 900 ~/tools/godot --headless --path . -- --test=t_perf --perf=maps,leak --old=1      # the cache as it was
timeout 600 ~/tools/godot --headless --path . -- --test=t_perf --perf=ai,save
xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=t_perf --perf=frame
```

On a machine with a graphics card leave out `xvfb-run` and `--rendering-driver`: `--perf=frame` then gives real
frame times and video memory, `--perf=same` and `--perf=bc7 --map=kreuzweg --png=/tmp/x` repeat the picture checks.
Modes and options are listed at the top of `tests/t_perf.gd`. Budgets the quick run enforces: first map of a
session under 12 s, later maps under 8 s (wide, because the test machines are shared), unused art inside the keep
budget, a path under 25 ms, save and load under 3 s, no node growth over map changes.

## Wide maps (`scripts/world/stream.gd`)

Outdoor maps have 65,000 to 92,000 tiles and up to 8,000 props. What keeps them cheap:

* Props, walls, roofs and flat things hang in y-sorted cells of 16 x 16 tiles under `MapView._ysort` and `_decals`; only cells
  near the screen are visible. Do not rely on the parent of a static sprite.
* The ground is made in squares of 24 tiles: those on screen while loading, the rest on worker threads afterwards
  (`stream.finish_ground()` makes everything at once, for tests and pictures). Maps up to 6,400 tiles are made in one piece.
* Hover, cutaway, fading trees and the search for burning camps only look at what is near; people more than 64 tiles away
  stand still; plants far behind the player are dropped and grown again.
* In a save file the definitions of generated maps are packed (`defz`, zstd); in memory they stay `def`.

Measured on the build machine (`tests/t_outcost.gd`, no graphics card, so only the game's own part): 0.6 to 2.6 ms a frame while the
camera crosses Kreuzweg (304 x 304) or the Black Forest (256 x 256), 240 to 700 draw calls, 3.6 to 5.1 s to enter with a cold cache under
the software renderer. After visiting 40 places a save has 5 MB, takes 0.25 s to write and 1.2 s to load.
