# The world: regions, locations, encounters, wilderness maps

Owner: world generation. Files: `data/regions.json`, `data/locations/world.json`, `data/encounters/core.json`,
`data/actors/wildlife.json`, `data/loot/wildlife.json`, `scripts/systems/mapgen.gd`, `tools/world_layout.py`, `tests/t_mapgen.gd`.
Canon (region centres, faction headquarters) comes from `docs/ARCHITECTURE.md` section 9 and is not repeated here.

## 1. Regions (`data/regions.json`)

| n | id | Name | Biome | Danger | Speed | Weather kinds |
|---|---|---|---|---|---|---|
| 1 | `iron_basin` | The Iron Basin | wasteland | 1 | 1.0 | overcast, ash, fog, rain, clear |
| 2 | `drowned_coast` | The Drowned Coast | coast | 2 | 0.8 | fog, rain, overcast, clear |
| 3 | `glass_heath` | The Glass Heath | heath | 3 | 0.9 | clear, overcast, ash, radstorm, fog |
| 4 | `berlin_hollows` | The Berlin Hollows | ruins | 4 | 0.7 | overcast, ash, fog, rain, radstorm |
| 5 | `elbe_march` | The Elbe March | swamp | 2 | 0.7 | fog, rain, overcast, clear |
| 6 | `salt_kingdoms` | The Salt Kingdoms | plains | 2 | 1.0 | clear, overcast, rain, ash |
| 7 | `black_forest` | The Black Forest | forest | 3 | 0.7 | fog, rain, overcast, clear |
| 8 | `rhine_republics` | The Rhine Republics | plains | 2 | 1.1 | clear, overcast, rain, fog |
| 9 | `bavarian_dead_zone` | The Bavarian Dead Zone | deadzone | 4 | 0.8 | ash, overcast, radstorm, clear |
| 10 | `alpine_vaults` | The Alpine Vaults | mountains | 4 | 0.5 | clear, overcast, fog, rain |
| 11 | `bohemian_ring` | The Bohemian Ring | forest | 3 | 0.8 | overcast, rain, fog, clear, ash |
| 12 | `amber_railway` | The Amber Railway | wasteland | 3 | 1.1 | clear, overcast, ash, rain, fog |
| 13 | `sunken_lowlands` | The Sunken Lowlands | swamp | 3 | 0.6 | rain, fog, overcast, clear |
| 14 | `red_orchard` | The Red Orchard | orchard | 2 | 0.9 | clear, overcast, rain, fog, ash |
| 15 | `ash_plains` | The Ash Plains | plains (ash ground) | 3 | 0.9 | ash, overcast, clear, radstorm |
| 16 | `silent_district` | The Silent District | deadzone (burnt city ground) | 5 | 0.7 | overcast, ash, fog, radstorm |

Fields of a region: `name, n, center [x, y], desc, biome, weather, danger, speed, hazards, resources, architecture`, optional `ground`.
- `weather` is a weighted list (a kind that appears twice is twice as likely); generated maps copy it into their own `weather`.
- `speed` is a travel speed factor for the world map (1.0 = open country on foot; the world map decides how to use it).
- `hazards`, `resources`, `architecture` are plain text for writers and map builders, not read by code.
- `ground` (optional, four floor names: base, high ground, low ground, specks) replaces the biome's floor mix in generated maps.
- A point on the world map belongs to the region with the nearest `center`. Three centres (Drowned Coast, Glass Heath, Sunken
  Lowlands) lie in the water by canon; their land is the coast around them.

### The map picture and its zones
`tools/art_worldmap.py` (numpy, scipy, pillow, numba; about two minutes) writes both files:
- `assets/ui/worldmap_zones.png`, 1500x1250: one biome per map unit (value = 16 * index in `Travel.ZONES`, 0 = sea). Mostly the
  region's biome with ragged borders, plus woods, clearings and bogs, a strip of `coast` along every shore, `mountains` and
  above them `snowfield` by height, and a patch of the right biome under places whose map is fixed.
- `assets/ui/worldmap.webp`, 4500x3750: the relief painted from the zones.

What the map shows is what is there: `Travel.zone_at(pos)` gives the biome at a point ("sea", "coast", "snowfield" ...). The world
map window puts it into the encounter (`enc.biome`) when it differs from the region's own biome, and `Sites.conf()` does the same for
generated places. Hand-made maps and places with a `biome` of their own keep it; the tool paints it under them. Danger, encounters
and names still come from the region. After a change to regions, places or biomes: run the tool, then the test `t_zones`.

## 2. Locations (`data/locations/world.json`)

157 locations in this file; with `kreuzweg`, `rustpit` and `bonefield` (other files) the world has 160. Counts by region
and type over **all** location files, as printed by `tools/world_layout.py stats`:

| Region | settlement | town | camp | ruin | dungeon | bunker | park | landmark | facility | cave | total | populated | dungeons (tier) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| The Iron Basin | 1 | 2 | 2 | 1 | 1 | 1 | 0 | 1 | 0 | 1 | 10 | 3 | 6 |
| The Drowned Coast | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 1 | 2 | 0 | 10 | 2 | 4 |
| The Glass Heath | 2 | 0 | 1 | 1 | 2 | 1 | 0 | 1 | 2 | 0 | 10 | 2 | 5 |
| The Berlin Hollows | 2 | 0 | 1 | 1 | 3 | 1 | 1 | 1 | 0 | 0 | 10 | 2 | 4 |
| The Elbe March | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 2 | 0 | 10 | 3 | 4 |
| The Salt Kingdoms | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 0 | 2 | 10 | 3 | 4 |
| The Black Forest | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | 10 | 3 | 4 |
| The Rhine Republics | 2 | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 0 | 10 | 4 | 3 |
| The Bavarian Dead Zone | 2 | 0 | 1 | 1 | 1 | 2 | 1 | 0 | 1 | 1 | 10 | 2 | 5 |
| The Alpine Vaults | 2 | 1 | 1 | 0 | 2 | 1 | 0 | 0 | 2 | 1 | 10 | 3 | 6 |
| The Bohemian Ring | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | 10 | 3 | 4 |
| The Amber Railway | 2 | 1 | 2 | 0 | 2 | 1 | 0 | 1 | 1 | 0 | 10 | 3 | 4 |
| The Sunken Lowlands | 2 | 1 | 1 | 1 | 2 | 1 | 0 | 1 | 1 | 0 | 10 | 3 | 4 |
| The Red Orchard | 2 | 1 | 1 | 1 | 1 | 1 | 0 | 1 | 1 | 1 | 10 | 3 | 4 |
| The Ash Plains | 2 | 1 | 1 | 1 | 2 | 0 | 0 | 1 | 1 | 1 | 10 | 3 | 4 |
| The Silent District | 2 | 0 | 0 | 1 | 2 | 1 | 0 | 2 | 2 | 0 | 10 | 2 | 5 |
| **all** | 30 | 14 | 17 | 14 | 24 | 16 | 4 | 14 | 18 | 9 | 160 | 44 | 70 |

"populated" = type `settlement` or `town`. "dungeons (tier)" = every location that carries a `tier` (1 Abandoned to 5 Nightmare).
In `world.json` alone: 43 populated places, 67 tiered dungeons (types `dungeon`, `bunker`, `facility`, `cave`), 4 amusement parks
(`seebad_luna`, `wunderland_spree`, `maerchenwald`, `volksfest_ewigkeit`), 14 ruins, 15 camps, 14 landmarks.

Conventions beyond the schema in ARCHITECTURE.md:
- Only `eisenheim` has a `map` and is `known`. Everything else is not built yet; the UI must say so.
- `boss` (text) marks the six boss lairs: `hollow_court` (The Hollow King, Berlin Hollows), `kladivo_works` (The Foreman,
  Bohemian Ring), `mutterschacht` (The Mother Below, Salt Kingdoms), `fort_letzte_wacht` (The Last Commander, Bavarian Dead Zone),
  `kantorei` (The Choir, Silent District), `spiegelgrund` (The Glass Walker, Glass Heath).
- `fallen_star` (Silent District) is the alien crash site: `"known": false, "hidden": true`. It must never be revealed by
  walking past it or by a map item, only by `discover('fallen_star')` (the encounter `enc_fallen_star` does that). It lies
  more than 100 px from every other place.
- Coordinates: at least 16 px between any two places (the closest pair in `world.json` is 36 px apart), at least 14 px from
  the reserved first-region places, on land, inside the region named in `region`.

### tools/world_layout.py
```
~/tools/venv/bin/python tools/world_layout.py check            # all location files: land, region, distances (exit code 1 on errors)
~/tools/venv/bin/python tools/world_layout.py assign [seed]    # gives coordinates to entries of world.json that have none
~/tools/venv/bin/python tools/world_layout.py plot OUT.png     # all places over the map, coloured by type, region borders dotted
~/tools/venv/bin/python tools/world_layout.py stats            # the table above
```
To add a place: write the entry into `world.json` without `x`/`y` (optional hints `"_near": [x, y, radius]`, `"_coast": true`,
`"_far": true`), run `assign`, then `check`. Existing coordinates never move. "Land" means: not sea on
`assets/ui/worldmap_zones.png`, and at least 44 px inside the rim. Then run `tools/art_worldmap.py`.

## 3. Encounters (`data/encounters/core.json`)

62 encounters: 20 hostile (beasts, raiders, Brutes, drones), 16 neutral (travellers, scavengers, pilgrims, one patrol per faction),
4 merchants, 22 events (finds, weather, radiation, terrain, strange). Every region has at least 20 that can occur in it.
- `region` is `"any"` or a list of region ids; `weight` is relative; `if` gates by level, time of day, flags or quest stage.
- `danger` 1 to 5 is meant to be compared with the region's `danger` and the player's level by whoever rolls encounters.
- `faction` (optional) names the faction of a patrol. Patrols are on team `neutral` for now.
- One-off encounters set their own flag in `do` and test it in `if` (`enc_watch`, `enc_paper_rain`, `enc_echo_radio`,
  `enc_fallen_star`, `enc_cousins`, `enc_throne`, `enc_levy`).
- `enc_fallen_star` (weight 0.25, east and south-east only) gives only a hint and calls `discover('fallen_star')`.
- Counters for writers: `red_fruit_eaten` (Red Orchard windfall), `choir_exposure` (Silent District), flag `saw_glass_double`.
- Actor templates used: everything in `data/actors/wildlife.json`, `mutant_hound`, and the camp templates `raider_scav`,
  `raider_gunner`, `brute_warrior`.

### Actor templates (`data/actors/wildlife.json`, 24)
Beasts (team `beasts`): `giant_rat` (L1), `wild_dog` (L1), `slag_beetle` (L2, armoured), `tusker` (L4, knocks down), `tunnel_lurker`
(L5, poison), `ash_bear` (L7). Machine (team `machines`): `combat_drone` (L5, ranged energy). Hostile people (team `hostile`):
`scavenger_desperate`. Neutral people: `scavenger_loner`, `scavenger_armed`, `caravan_guard`, `caravan_trader` (barter),
`caravan_apothecary` (barter, medicine), `pilgrim_ash`, `pilgrim_warden`, `pilgrim_bell`, `traveller_m`, `traveller_f`,
`traveller_hermit`, `traveller_courier` (Free Cities), `traveller_trooper` (Directorate), `traveller_surveyor` (Archive),
`traveller_runner` (Scrap Kings), `traveller_warden` (Roots). None has a dialogue yet; they answer with `barks`.
Loot tables (`data/loot/wildlife.json`, prefix `wl_`): creature drops, `wl_scav_pack`, `wl_corpse`, `wl_cache`, `wl_cache_good`
(containers on generated maps), `wl_caravan_stock`, `wl_apothecary_stock` (merchant stock).

## 4. The wilderness generator (`scripts/systems/mapgen.gd`)

```gdscript
const MapGen = preload("res://scripts/systems/mapgen.gd")
G.goto_map(MapGen.prepare(rng_seed, region_id, DB.encounters[enc_id]))     # generate, store in G.state["maps"], enter
var def: Dictionary = MapGen.wilderness(rng_seed, region_id, enc)          # only the map definition
```
`prepare()` stores the map the player walks on: `country()`, which lays the result of `wilderness()` (the heart with the
encounter) into 256 x 256 tiles of land, see *The wide land* below.

`wilderness()` returns a complete outdoor map definition (44 x 44 tiles) in exactly the format of `data/maps/*.json`:
`id, name (the encounter title), w, h, outdoor, music, amb, region, weather, spawn_face, floor, floor_key, walls, wall_key, zones,
props, actors, exits, spawns, triggers`, plus the informative keys `generated, seed, biome, kind, focus [x, y], campfire,
missing_actors`. The same seed, region and encounter always give the same map. It does **not** run the encounter's `do`.

`prepare()` stores the definition under its own id `wild_<seed>` and returns that id. Each map needs its own id because
`MapView.store_state()` of the map being left writes into `G.state["maps"][<its id>]`; with a shared id the old actors would
leak into the new map. `prepare()` also removes older `wild_*` maps from the state (except the one the player is on).

How a map is built:
1. **Biome**: `enc.biome` if given, else the region's `biome`; floor mix from the biome (or the region's `ground`).
2. **Spawn and trails**: the spawn `default` lies 3 tiles inside a random edge. An old road runs from that edge through the
   spawn and a jittered midpoint to the opposite edge; two footpaths lead from the midpoint to the other two edges. Trail
   tiles are "kept": no water and no solid prop is ever placed on them, so all four edges are reachable by construction.
3. **Focus**: a tile 14 to 16 hexes from the spawn, linked to the midpoint by another kept trail, with a kept clearing of
   radius 2. Merchants get a campfire, tent, crates and sacks there; neutral groups a campfire (sometimes a tent) or a car
   wreck; hostile people a campfire and a barricade; beasts bone piles; events without actors a wreck.
4. **Ground**: four layers of simplex noise choose between the biome's floors and place ponds (`water`, blocked) or toxic
   pools; the road is painted in the biome's track floor with gaps.
5. **Scatter**: clustered vegetation (noise density) and evenly spread junk from the biome's weighted tables; the Red Orchard
   plants reddish dead trees in rows. A prop is used only if it is in `assets/props/manifest.json` **and** its texture is
   imported (the new `t_*` props are skipped until then). The outermost ring of tiles stays empty for the exits.
6. **Container**: 40% of maps (85% of events) get a footlocker or crate with `wl_cache` or `wl_cache_good` beside a trail.
7. **Check**: a flood fill from the spawn must reach all four edges and the focus; otherwise the map is rebuilt without
   ponds and scatter. (In a sweep of 960 maps this fallback was never needed.)
8. **Actors**: the encounter's `[tpl, n | [a, b], team?]` entries are rolled (12 actors at most) and placed on free, reachable
   tiles around the focus, each 12 to 18 hexes from the spawn. `team` comes from the entry or from `enc.team`; without it the
   template's own team applies (`beasts`, `raiders`, `machines`, `hostile` attack on sight). Templates that do not exist are
   skipped and listed in `missing_actors`. Animals wander 3 tiles, people 2, merchants stay put.
9. **Exits**: four strips `to: "world"` along the whole north, south, west and east edge.

Biomes: `wasteland, forest, heath, swamp, coast, ruins, mountains, plains, deadzone, orchard` (table `BIOMES` in the script:
floors, pond type and frequency, track floor, vegetation and junk tables with weights and counts).

### Test
```
timeout 170 ~/tools/godot --headless --path . -- --test=t_mapgen                 # 78 maps validated, 4 loaded into MapView -> MAPGEN OK
timeout 280 ~/tools/godot --headless --path . -- --test=t_mapgen --sweep=60      # 960 maps validated -> SWEEP ... 0 problems
timeout 120 xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
    --test=t_mapgen --shot=/tmp/a11/a.png --region=berlin_hollows --enc=enc_caravan --seed=5 --zoom=0.75 [--at=x,y|spawn] [--weather=fog]
```
The test validates every map independently of the generator: sizes, key tables, floor textures, every prop in the manifest
with a loadable texture, no overlapping props, actors on free reachable tiles 12 to 18 hexes from the spawn, the spawn
reaching all four exits and every container, a focus object for neutral and merchant encounters, determinism, every
encounter `if` and `do` expression executed on the real script API (and `fallen_star` discovered by its encounter), and then
loads four maps into a real `MapView` (actor count, merchant present, hostile pack hostile, paths to the group and to all edges,
survival of a JSON round trip as in a save game).

## 5. Known gaps
- No location except `eisenheim` has a map. Travelling, discovery and rolling encounters belong to the world map.
- Creature sprites `tp_rat, tp_beetle, tp_tusker, tp_bear, tp_lurker, tp_drone` were not rendered when this was written; the
  templates already use these ids. Until the sheets exist those creatures are invisible on a map.
- Wilderness actors have no dialogues, only barks; the two merchants trade through their `barter` block.
- A save made on a generated map shows the map id (`wild_<seed>`) as the place name in the save list, because the save
  code looks the name up in `data/maps`.

## The wide land (`scripts/systems/outland.gd`)

Every outdoor map is a small **core** (what a generator of `sites.gd`, `mapgen.gd` or an author in `data/maps` makes) inside
wide land: open country 256 x 256 tiles, villages, camps, ruins and entrances 288 x 288, towns 304 x 304. The seven hand-made
outdoor maps have their size, danger and number of enemy bands in `data/outland.json`. Running straight across takes about
a minute (4.8 hexes a second); before, 44 to 74 tiles took 10 to 15 seconds.

* `Outland.grow(def, conf, seed, size, stick, opt)` works on a finished definition. Generated places are shifted (always by
  an even number of rows, or the hexes change their neighbours); hand-made maps and places of older saves only grow to the
  **south and east**, so no coordinate in a quest, script or save changes.
* The ground runs on without a seam because the generators hand over their noise fields (`def["gn"]`, `def["gbase"]`) and
  roads (`def["ways"]`); these keys are gone from the result.
* One thing to find per square of 36 tiles: farm, filling station, ruined street, camp, travellers' fire, graveyard,
  breakers' yard, standing rocks, well, crater, scrap heap, orchard, relay mast. `NAMES`, `BOX` and `MIX` (weights per
  biome) are at the top of the file. Each has a path to the road network, a trigger that names it (5 XP), and an entry in `def["places"]`
  that the automap shows once somebody has been there.
* Enemy bands: at most 2 to 5 heads, 38 tiles or more from the arrival point, 48 tiles from each other (a fight pulls in what is
  within 22 hexes). Their ids begin with `ola`; `Quests.roams()` keeps them out of clearance jobs and of "its people are all dead".
  Props have ids `ol<n>`.
* `def["core"]` = `[x, y, w, h]` of the heart, `def["grown"]` = true.
* Underground levels have 70 to 96 tiles a side (`Sites.level_spec`) and about 1.6 times the enemies of the old ones.
