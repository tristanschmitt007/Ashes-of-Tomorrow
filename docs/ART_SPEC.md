# Ashes of Tomorrow: art and audio contract
Visual target: the pre-rendered 3D sprite look of late-90s isometric CRPGs, but sharper. Grim, mature, readable.
Palette: rust brown, dusty yellow, dark gray, muted green, oxidized copper, radioactive green, deep red, amber light. No clean plastic, no toy look, everything worn.
Original designs only. Never copy logos, characters or items of an existing game.

## Tools
Python: `~/tools/venv/bin/python` (3.13; bpy 5.3.1, numpy, scipy, pillow). Render with **Cycles CPU** (no GPU, EEVEE will not work).
Low samples + OIDN denoise are enough at these sizes. The machine has 4 cores shared by several agents: use at most 2 render threads.
Every asset is made by a script in `tools/` so it can be regenerated; scripts take ids as arguments to re-render a subset. No downloads of third-party art.
Look at your output (Read tool on PNGs, contact sheets) and iterate until it is good.

## Projection (fixed)
World: 1 tile = 1 metre, game coords (x,y). Screen: `sx=(x-y)*48, sy=(x+y)*24`. +x = right-down, +y = left-down.
Blender coords = (game x, -game y, z). Orthographic camera at azimuth from (+1,-1), elevation exactly 30 deg above the horizon
(rotation_euler = (60deg,0,45deg)). Scale: 67.882 px per metre in the view plane (a 1x1 tile renders 96x48 px). 1 m of height = 58.79 px.
Key light: soft sun from screen upper-left, weak neutral fill. Render neutral daylight: the game multiplies its own light map.
Transparent film, no baked ground shadow except a very soft contact shadow (alpha <= 0.35). PNG RGBA.

## Floors  `assets/floors/<id>.png`
Top-down seamless 512x512, covering 8x8 tiles, world aligned (u = x/8, v = y/8). Average brightness 25-50 %, low repetition.
Ids: dirt, grass_dry, mud, ash, sand, rubble, rock, gravel, asphalt, concrete, concrete_cracked, tiles_clinic, tiles_dark, metal_plate, metal_grate, wood_planks, carpet_red, cobble, water, toxic.

## Walls  `assets/walls/<mat>_<mask>_<h>.png` + `assets/walls/manifest.json`
mask 0-15 = connected neighbours: 1 = -y, 2 = +x, 4 = +y, 8 = -x. h = `full` (2.6 m) or `low` (0.45 m, cut-away top visible, dark cut face).
Walls are 0.3 m thick, centred in the tile and running to the tile edge on connected sides; a cave wall (`rock`) is a chunky full-tile rock mass.
Mats: concrete, brick, scrap, plaster (clinic, with a dado), bunker (riveted metal), wood, rock.
Adjacent wall tiles must join without visible seams. Vary dirt, cracks.
manifest: {"<name>": {"anchor":[px,py]}}; anchor = pixel in the image where the tile centre at z=0 lies. All manifests use this meaning.

## Doors, props  `assets/props/<id>.png` + `assets/props/manifest.json`
manifest: {"<id>": {"anchor":[px,py], "size":[w,h], "height":m}}; size = footprint in tiles, anchor = footprint centre at z=0. Crop tight.
Rotatable props have `<id>` and `<id>_r` (turned 90 deg, size swapped).
Doors (thickness/height match walls, door runs along x; `_r` runs along y): door_<wood|metal|blast>_<closed|open>[_r].

## Characters  `assets/chars/<id>.png` + `assets/chars/manifest.json`
Sheet of 144x144 frames. 8 rows = facing direction k, world angle k*45deg measured atan2(dy,dx) in game coords (0 = +x = screen right-down, 1 = screen down, 2 = +y = left-down ... 6 = right-up, 7 = right).
26 columns: idle 0-3, walk 4-11 (loop), melee 12-15, shoot 16-18, hit 19-20, death 21-25 (last = lying dead).
Anchor (feet, tile centre) = pixel (72,112) in every frame. Bigger creatures may use a larger square frame, written in the manifest:
{"<id>": {"frame":144, "anchor":[72,112], "layer":"body|hair|weapon|mutation"}}.
Person height ~1.78 m. Layers (hair, weapon, mutation) are separate sheets rendered from the same rig and poses with the body as holdout, so they can be drawn on top.

## Portraits  `assets/portraits/<id>.png`
192x192, looks like a face on an old amber CRT: rendered bust, amber monochrome ramp (#120a02 .. #ffb648), light dithering and scanlines, individual and expressive.

## UI  `assets/ui/`  rusted metal nine-patch frames, buttons, gauges, item icons (64x64, transparent, painted look, `icons/<item id or category>.png`).

## Audio `assets/audio/{music,sfx,amb}/<id>.ogg` music/ambience: seamless loops, stereo 44.1 kHz, ~-18 LUFS; sfx: mono, short, ~-14 LUFS peak-limited.

## Title screen  `assets/ui/menu_base.webp`, `menu_fire.webp`, `menu_logo.png`
2560x1440 picture in two layers: everything in moonlight, and what the camp fire adds (drawn additively with a flicker). Made with
`tools/art_menu_models.py` (thins out the Tripo scans), `art_menu_scene.py` (Cycles), `art_menu_comp.py` (sky, fog, colour) and `art_menu_logo.py`.
The menu rows sit on the screen of the painted terminal: `SCR` in `art_menu_scene.py` and `SCREEN` in `scripts/ui/main_menu.gd` must stay equal.
Pictures of it: `godot -- --test=menu_shot --out=/tmp/menu`.
