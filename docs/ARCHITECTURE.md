# Ashes of Tomorrow: architecture and contracts

Godot **4.8**, GDScript only, GL Compatibility renderer, 1600x900 base (stretch canvas_items/expand).
Everything is built in code; the only scene is `scenes/main.tscn`. Design brief: `docs/BRIEF.md`. Art contract: `docs/ART_SPEC.md`.

## 1. Rules for everyone working in this repository

1. **Stay inside the files you own** (given in your assignment). New logic goes into new files. If you truly need a change
   in a file you do not own, make the smallest additive edit with the Edit tool (never rewrite the whole file, re-read
   right before editing, other people edit at the same time) and list it in your report.
2. New scripts **must not use `class_name`** and you must **not run `godot --import`** or the editor: both rewrite shared
   caches while others are running tests. Load your scripts by path: `preload("res://scripts/systems/x.gd")`.
   Reusable logic modules: `scripts/systems/<name>.gd` with static functions. Windows: `scripts/ui/windows/<name>.gd`.
3. Do not run git commands that change the repository (no commit, checkout, stash, reset). The lead commits.
4. Data is JSON under `data/`. Every category is either `data/<cat>.json` or a folder `data/<cat>/*.json`; all files of a
   folder are merged into one dictionary by id. **Put your content into your own file inside the folder** and prefix your
   ids so they cannot collide. JSON must be strict (no comments, no trailing commas). Inside JSON strings, scripts use
   single quotes: `"if": "skill('science') >= 40"`.
5. All player-visible text is English, original, and fits `docs/BRIEF.md`. No names or terms from existing games.
6. **Honesty:** test what you build and report exactly what you ran and what it showed. If something does not work or
   was not tested, say so. Do not leave buttons that do nothing: either make them work or show a clear
   "not available in this build" message.
7. The machine has 4 cores shared by many workers. Prefer `--headless` logic tests. Take a screenshot only when you need
   to see a layout (a few per task, not dozens). Always wrap Godot in `timeout` (a script error can hang a test forever).
8. Temp files: use your own directory `/tmp/<your short name>/`. Never touch other files in `/tmp`.

## 2. Running and testing

```
GODOT=~/tools/godot                      # Godot 4.8 binary
cd /home/user/ashes-of-tomorrow
# headless logic test: tests/<name>.gd is a Node script with `var main`; it must end with get_tree().quit()
timeout 120 $GODOT --headless --path . -- --test=<name> 2>&1 | grep -v -E "ALSA|alsa|dummy"
# screenshot of the running game (software renderer, about 15 s):
timeout 120 tools/shot.sh /tmp/<you>/a.png --map=eisenheim --at=33,27 --hour=12 --weather=clear --wait=2 \
     --do="give('medkit',2);window('inventory')"
```
`tools/shot.sh` options: `--map --spawn --at=x,y --hour --weather --zoom --wait=seconds --live=1` (unpaused),
`--do="expr;expr"` (G effects, see section 4), `--win=<window name>`, `--keep=1` (do not close the intro text).
Write your own `tests/t_<topic>.gd` (see `tests/shot.gd`, `tests/combat.gd`, `tests/menu.gd` as patterns: they create a
player with `G.new_player`, a `GameScreen`, call `enter_map`). Headless mode has no rendering but all logic, UI nodes and
signals work, so windows can be opened and their buttons pressed from a test (`button.pressed.emit()`).
A script error prints `SCRIPT ERROR:` to the output; grep for it. A test passes only when it prints its own OK line.

## 3. Code map

| File | Role |
|---|---|
| `scripts/core/db.gd` (autoload `DB`) | loads all JSON categories (`DB.items`, `DB.actors`, `DB.dialogues`, `DB.quests`, `DB.perks`, `DB.traits`, `DB.backgrounds`, `DB.mutations`, `DB.affixes`, `DB.loot`, `DB.factions`, `DB.locations`, `DB.regions`, `DB.encounters`, `DB.recipes`, `DB.lore`, `DB.statuses`, `DB.endings`, `DB.events`, `DB.vehicles`, `DB.skills`, `DB.attrs`), `DB.map(id)`, `DB.tex("ui/x.png")` (path under `assets/`), `DB.icon(item_id)`, `DB.item(id)`, `DB.item_name(inst)`, `DB.manifests["chars"|"props"|"walls"|"roofs"]`, `DB.read_json(path, default)` |
| `scripts/core/game.gd` (autoload `G`) | game state, script API (section 4), characters, items, time, save/load |
| `scripts/core/rules.gd` (`Rules`, static) | all formulas: attributes, skills, hp, ap, hit chance, damage, prices, modifiers |
| `scripts/core/audio.gd` (autoload `Audio`) | `Audio.sfx(id)`, `Audio.music(id)`, `Audio.amb(id)`; ids = file names in `assets/audio/{sfx,music,amb}` |
| `scripts/ui/ui.gd` (autoload `UI`) | theme, colours, widget helpers (section 6) |
| `scripts/main.gd` | root: `show_menu()`, `show_creation()`, `start_game(char_data)`, `load_slot(slot)`, `show_ending(id)` |
| `scripts/ui/game_screen.gd` (`GameScreen`) | owns the map, HUD and the single open window: `open_window(name, arg)`, `close_window()`, hotkeys |
| `scripts/ui/hud.gd` (`Hud`) | bottom console |
| `scripts/world/map_view.gd` (`MapView`) | isometric map, props, doors, containers, lights, weather, exploration, input |
| `scripts/world/actor.gd` (`Actor`) | a character on the map: `.c` (character dict), `.hex`, `.id`, `.dead`, `.hostile_now`, `play()`, `walk()` |
| `scripts/world/combat.gd` (`Combat`) | turn-based combat (`map.combat`) |
| `scripts/ui/windows/*.gd` | one window per file (dialogue, loot, text, pause, death exist) |

### Game state `G.state` (everything here is saved)
`player` (character dict), `companions` (array of character dicts), `flags` {name: value}, `quests` {id: {stage, log:[{t,text}], done, failed}},
`rep` {faction: int}, `karma`, `time` (minutes since day 1 00:00), `map`, `maps` {map_id: {visited, def?, props, actors...}},
`world` {x, y (world-map pixels), known {loc: true}, visited {loc: true}, vehicle, fuel}, `hostile` {team: bool}, `stats`,
`notes` [{t, text}], `bestiary` {actor tpl: kills}, `lore` {id: true}, `sim` (free for world simulation), `uid`.
Only JSON-compatible values (no Objects, no Vector2; use arrays).

### Character dict (player, companions, NPCs)
`id, name, level, xp, attrs {STR..WIL}, hp, ap, team, inv [item instances], eq {weapon, weapon2, armor, head, back},
statuses {id: turns_or_minutes}, muts {id: {lvl, active, spec, xp}}, perks {id: rank}, traits [ids] (empty for new characters, kept for old saves), rad, sprite, portrait`.
Player only: `skill_pts {skill: points}`, `tags [3 skills]`, `background`, `unspent_skill`, `unspent_perk`, `hunger`, `thirst`,
`fatigue`, `gender` ("m"/"f"), `age`, `body`. NPCs: `skills {skill: value}`, `ai`, `tpl`, optional `natural` (natural weapon), `hp_max`.
Item instance: `{id, n}` plus for weapons and armour `cond` (0-100), `uid`, optional `rarity`, `affixes [ids]`, `ammo` (rounds loaded).

### Modifier system (how traits, perks, mutations, statuses, armour and affixes change the rules)
Every such definition may carry `"mods": {key: number}` and `"flags": [names]`; `Rules.mod(c, key)` sums all sources,
`Rules.has_flag(c, flag)` tests. **Mod keys understood by the rules today:**
`attr_<ATTR>`, `skill_<skill>`, `skill_all`, `skill_points` (per level), `max_hp`, `max_hp_pct`, `ap`, `ap_first_round`, `ap_move`
(extra AP per hex), `ap_aimed`, `ac`, `dr_<dtype>`, `dr_all` (% resistance), `dt_<dtype>`, `dt_all` (flat threshold),
`taken_pct_<dtype>`, `taken_pct` (% more damage taken), `dmg_pct`, `dmg_pct_<skill>`, `melee_dmg`, `to_hit`, `to_hit_melee`,
`to_hit_ranged`, `aim_pct`, `crit`, `crit_mult`, `sneak_dmg_pct`, `sequence`, `sight`, `bright_penalty`, `carry`, `carry_pct`,
`regen`, `rad_resist`, `med_pct`, `hunger_pct`, `thirst_pct`, `price_pct`, `xp_pct`, `wear_pct`, `stability`, `mut_slots`.
Damage types (`dtype`): normal, blunt, fire, energy, electric, poison, psychic, cold, explosive.
Flags used by code: `ironhide, rapid_knit, spare_heart, scar_memory, bone_bloom, shared_pain, night_vision, fearless,
mechanical, immune_<status>`. You may introduce new keys or flags, but then **you** must implement where they act and say so.

## 4. Script API (conditions and effects in data)

Conditions (`"if"`) and effects (`"do": [..]`) are Godot `Expression` strings evaluated on `G`. No assignments, no
statements, one call per string. `{name}` and `{bg}` in texts are replaced by `G.fmt`.

Queries: `flag(n)`, `num(n)`, `attr('INT')`, `skill('science')`, `level()`, `has_item(id, n=1)`, `money()`, `quest(id)` (stage),
`quest_done(id)`, `rep(faction)`, `karma()`, `has_mut(id)`, `knows_mut(id)`, `mut_count()`, `visible_mut()`, `has_perk(id)`,
`has_trait(id)`, `bg(id)`, `gender('f')`, `companion(id)`, `companions()`, `hour()`, `day()`, `night()`, `rand(n)`, `chance(pct)`,
`check(skill, dc)`, `acheck(attr, min)`, `wearing(item_id)`, `armed()`, `member(faction)`, `visited(map_id)`, `alive(actor_id)`.

Effects: `set_flag(n, v=true)`, `add_num(n, v)`, `give(id, n=1)`, `give_random(id, min_rarity='rare')`, `take(id, n=1)`, `pay(n)`,
`xp(n)`, `quest_set(id, stage)`, `rep_add(faction, n)`, `karma_add(n)`, `heal(n)`, `hurt(n)`, `rads(n)`, `add_status(id, dur=-1)`,
`cure(id)`, `add_time(hours)`, `quench(n)`, `feed(n)`, `rest(hours)`, `mutate(id)` (offer with confirmation), `grant_mut(id)`,
`add_companion(actor_tpl)`, `remove_companion(id)`, `loyalty(id, n)`, `goto_map(map_id, spawn='default')`, `world_map()`,
`barter(actor_id='')`, `dialogue(id)`, `start_combat(team='')`, `set_hostile(team, v=true)`, `sfx(id)`, `music(id)`, `note(text)`,
`lore(id)`, `discover(loc_id)`, `ending(id)`, `window(name)`, `show_text(title, text)`, `spawn(tpl, x, y, team='')`,
`kill(actor_id)`, `remove_actor(actor_id)`, `set_prop(prop_id, key, value)`, `unlock(prop_id)`, `shake(amount)`, `weather(kind)`,
`train(skill, n)`, `perk(id)`, `mut_slot()`, `only(condition, "effect", "otherwise")`.
Conditions and effects are Godot expressions, which know no `a if b else c`: an effect that depends on something is written with `only()`, e.g.
`only(quest('a') < 20, "quest_set('a', 20)")`. `{time}` in a text is the hour on the clock.
`G.say(text, kind)` writes to the log (kinds: info, good, bad, loot, quest, xp, combat, mut, dim).
Signals: `G.changed` (any state change, refresh your UI), `G.logged`, `G.quest_changed(id)`, `G.time_passed(minutes)`,
`G.request(what, arg)`. If you need a new effect, append it to the section `# === extensions` at the end of
`scripts/core/game.gd` with the Edit tool (create the section if missing) and document it in your report.

Useful helpers on `G`: `make_char(tpl)`, `make_item(id, n, min_rarity)`, `roll_loot(table)`, `add_item(c, inst)`,
`remove_item(c, id, n)`, `remove_inst(c, inst, n)`, `count_item(c, id)`, `equip(c, inst, slot='')`, `unequip(c, slot)`,
`swap_weapons(c)`, `use_item(c, inst)`, `add_xp(n)`, `learn_mutation(c, id)`, `pass_time(minutes)`, `party()`, `time_text()`,
`save_game(slot)`, `list_saves()`, `load_game(slot)`, `settings` + `save_settings()`.
`Rules`: `attr, skill, max_hp, max_ap, ac, resist, threshold, carry_cap, inv_weight, sequence, crit_chance, move_cost, sight,
xp_for_level, skill_points_per_level, stability, mut_slots, active_muts, weapon(c), weapon_of(inst), hit_chance, roll_damage,
item_value, item_rarity, buy_price, sell_price`, constants `ATTRS, PARTS, RARITY, RARITY_COLOR`.

## 5. Data schemas

**Items** `data/items/*.json`: `{id: {name, short?, type, icon?, weight, value, desc, rarity?, fixed?, weapon?, armor?, use?, text?, read_do?}}`
- `type`: weapon, armor, ammo, med, food, drink, misc, material, book, quest, tech, mutagen. `icon`: file name in
  `assets/ui/icons/` without `.png` (default = item id; `ls assets/ui/icons` shows what exists; reuse the closest one, do not invent names).
- `weapon`: `{skill, dmg:[min,max], ap, range (hexes; 1-2 = melee), ammo?: item id, mag?, burst?: rounds, dtype?, pen?: % armour ignored,
  crit?, acc?, status?: status id applied on hit, blast?: radius, flags?: [], sfx, sprite: "w_pistol|w_rifle|w_blade|w_club|w_heavy|w_energy"}`
- `armor`: `{slot: "armor"|"head", mods: {...}, flags?: []}`. `use`: `{heal, rad, food, water, fatigue, medical: true, cure: [status],
  status: [[id, dur]], addict: pct, do: [effects], sfx}`. `text` makes the item readable; `read_do` runs once.
- `rarity` sets the base rarity. `"fixed": true` items (uniques) never roll affixes; put their special rules into the item itself.
**Affixes** `data/affixes/*.json` or `data/affixes.json`: `{id: {name, suffix?: true, for: "weapon"|"armor", only?: ["melee","ranged",<skill id>],
desc, weapon?: {dmg_pct, dmg, ap, crit, pen, acc, range, mag, dtype, status, flags}, mods?: {...} (armour)}}`. Non-suffix names
are shown before the item name ("Vicious 9mm Pistol"), suffix after ("... of Wounds"). Rare items roll 1, epic 2, legendary 3.
**Actors** `data/actors/*.json`: `{id: {name, desc, sprite (id in assets/chars/manifest.json), portrait, level, attrs {}, skills {},
hp_max?, ap_max?, ac_base?, natural?: weapon dict, eq: {weapon, armor}, inv: [[item, n | [a,b], chance%?]], loot?: table id, team, ai,
tags: ["human"|"beast"|"robot"|"mutant"|...], mods?, flags?, morale?: 0-100, xp?, boss?, dialogue?, barter?, barks?: [], sfx?: {hurt, die}, scale?, tint?}}`
- `team`: `player`, `neutral`, or a faction/creature team. Teams hostile by default: raiders, beasts, hollows, machines, hostile.
  `G.set_hostile(team, true|false)` overrides. `ai`: `guard` (fights hostiles, defends), `civilian` (flees), default = fighter;
  wandering and other placement options are set per map actor.
- `barter`: `{stock: loot table id, money: [min,max], markup: 1.4, buys: "all" | [types], restock_days: 3}` (merchants).
**Loot** `data/loot/*.json`: `{id: {rolls: n | [a,b], items: [[item id | "@table" | "", weight, n | [a,b], min_rarity?]], always?: [[item, n]]}}`.
**Statuses** `data/statuses.json`: `{id: {name, desc, icon?, dur, dot?, skip?, mods?, flags?}}`.
**Backgrounds / Traits / Perks**: `{id: {name, desc, mods?, flags?}}`; backgrounds add `eq`, `items`; perks add `ranks` (default 1),
`req: {level?, attrs?: {AGI: 6}, skills?: {pistols: 50}, perks?: [ids]}`, `cat`. Player stores `traits: [ids]`, `perks: {id: rank}`.
**Mutations** `data/mutations/*.json`: `{id: {name, cat, desc, good, bad, visible: bool, look?, instability: n, incompatible: [ids],
levels: [{mods, flags, desc} x3], specs: [{id, name, desc, mods, flags} x2], synergy: [{with: id, name, desc, mods, flags}], unlock: text}}`.
**Dialogues** `data/dialogues/*.json`: `{dlg_id: {start: [{if?, to}] | "node", nodes: {node_id: {text: "..." | [{if?, text}], speaker?,
portrait?, do?: [], goto?, options: [{text, to, if?, once?, skill?: [skill, dc], attr?: [ATTR, min], cost?: tokens, tag?: "LIE"|"THREAT"|..,
dumb?: true, any?: true, do?: [], fail?: node, fail_do?: []}]}}}}`. `to: "end"` closes, `to: "barter"` opens trade with the speaker.
Skill and attribute options show their requirement; on failure the option goes to `fail`. If a node has `dumb` options, a player
with INT 3 or less sees only the `dumb` and `any` options of that node (write both voices for important talks).
**Quests** `data/quests/*.json`: `{id: {name, cat: "main"|"side"|"faction"|"companion"|"mutation", desc, giver?, loc?, stages: {"10": {log, xp?, do?,
done?: true, failed?: true}}}}`. Stages only move forward: `quest_set(id, n)` is ignored when `n` is not larger than the current stage.
**Factions** `data/factions.json`: `{id: {name, desc, hq, leader, hostile?: bool, mut_attitude: -2..2, ranks?: [[rep, title]]}}`.
**Regions** `data/regions.json`: `{id: {name, n: 1-16, desc, biome, weather: [kinds, see section 22], danger: 1-5, center: [x, y], music?}}`.
**Locations** `data/locations/*.json`: `{id: {name, region, x, y, type, desc, map?: map id, spawn?: "from_world", known?: bool, faction?,
tier?: 1-5, danger?: 1-5}}`. `x, y` are map units (1500x1250, 1.25 per km; sea in the north, high
mountains along the south edge), the pixels of `assets/ui/worldmap_zones.png`. That picture holds the biome of every point; the
visible map `assets/ui/worldmap.webp` is painted from it (docs/WORLD.md section 1). A location without `map` is not enterable yet and the UI must say so.
`type`: settlement, town, camp, ruin, dungeon, bunker, park, landmark, facility, cave.
**Encounters** `data/encounters/*.json`: `{id: {region: [ids] | "any", weight, if?, danger: 1-5, kind: "hostile"|"neutral"|"merchant"|"event",
title, text, actors: [[tpl, n | [a,b], team?]], biome?, do?: []}}`.
**Recipes** `data/recipes/*.json`: `{id: {name, cat, out: [item, n], in: [[item, n]], tools?: [items], skill?: [skill, min],
station?: "workbench"|"chem"|"campfire", time: minutes, xp?, desc}}`.
**Lore** `data/lore/*.json`: `{id: {title, cat, text}}` (unlocked by `lore(id)`). **Endings** `data/endings.json`: free for the story owner.

## 6. UI

Green phosphor text on dark screens inside rusted metal frames. Use only `UI` helpers so everything looks alike:
`UI.make_window(title, Vector2(w, h), on_close) -> {root, body, header, vbox, frame}` (add `root` to yourself, fill `body`),
`UI.label(text, size, color, font)` (fonts: "mono", "cond", "condb", "stencil", "crt"), `UI.button(text, callable, min_w, tip)`
(metal button), `UI.screen_button(text, callable, size)` (green text line button), `UI.frame()`, `UI.screen()`, `UI.inset()`,
`UI.vbox(sep)`, `UI.hbox(sep)`, `UI.rich(bbcode, size, fit)`, `UI.scroll(child, min_size)`, `UI.spacer(w, h, expand)`,
`UI.bar(color, min_size)`, `UI.icon_rect(tex, size)`, `UI.title(text)`, `UI.col(text, color)` (bbcode colour), `UI.item_tooltip(inst)`,
`UI.mod_name(key)`; colours `UI.GREEN, GREEN_DIM, GREEN_DARK, AMBER, RED, BRASS, INK`, `Rules.RARITY_COLOR`.
A window is a `Control` script with `func open(gs, arg) -> void` (and optional `func on_close()`); `gs` is the GameScreen
(`gs.close_window()`, `gs.map`, `gs.hud`, `gs.open_window(name, arg)`). Look at `scripts/ui/windows/loot.gd` and `text.gd` first.
Only one window is open at a time; opening pauses the map. Window names bound to keys and HUD buttons: `inventory` (I),
`character` (C), `mutations` (M), `journal` (J), `companions` (P), `crafting` (K), `automap` (Tab), `pause` (Esc), `worldmap`,
`barter` (arg: merchant actor id or ""), `saveload` (arg "save" | "load"), `settings`, `help`, `focus`, `mutation_offer` (arg: mutation id).
`worldmap` with the arg `{"show": location id, "back": [window, arg]}` is only to look at (SHOW ON MAP in the journal): nobody walks, and its button leads back.
The main menu also opens `saveload` and `settings` with itself as `gs` (it only offers `close_window()`).
Target size 1600x900; test that nothing is cut off. Every list that can grow must scroll.

## 7. Maps

A map is `data/maps/<id>.json`, generated by a Python script `tools/maps/<id>.py` using `tools/maplib.py`
(`~/tools/venv/bin/python tools/maps/<id>.py`). **Read `tools/maps/eisenheim.py` and `tools/maplib.py` first**; they show floors,
walls, buildings with roofs and zones, doors, containers, lights, props, actors, exits, spawns, triggers and `validate()`.
1 tile = 1 m. +x is screen right-down, +y is screen left-down. The combat hex grid is the tile grid with odd rows shifted.
- Floors: `ls assets/floors`. Walls: concrete, brick, scrap, plaster, bunker, wood, rock. Props: ids in
  `assets/props/manifest.json` (with footprint sizes; view a PNG with the Read tool before using an unfamiliar prop).
  Roofs and whole building exteriors: `assets/roofs/manifest.json` (`<type>_<w>x<h>`); a zone with `roof` is drawn closed from
  outside and fades when the player enters. Character sprites: `assets/chars/manifest.json`; prefer the `tp_*` sheets
  (rendered from the high-quality models): tp_player, tp_player_f, tp_mara, tp_raider, tp_soldier, tp_villager_m,
  tp_villager_f, tp_merchant, tp_cultist, tp_hollow, tp_scientist, tp_elias, tp_ada, tp_oren, tp_hound.
- Map JSON keys read by the engine: `id, name, w, h, outdoor, ambient [r,g,b] (indoor light), dark, cutaway ("zone"|"all" for
  dungeons), music, amb, region, weather [kinds], spawn_face, first_enter [effects], on_enter [effects], floor, floor_key, walls,
  wall_key, zones [{id,x,y,w,h,roof,name,indoor,enter [effects],once}], props [{id,prop,x,y,r,solid,name,desc,use [effects],once,
  req (condition),req_fail (text),used_text,dialogue,text,to,container {items,loot,lock,key},door {type,open,lock (lockpick dc),key,req,
  req_fail},light {color,r,e,flicker,z,always},if,tint}], actors [{id,tpl,x,y,face,team,name,dialogue,ai,barter,if,wander,hostile,
  on_death [effects]}], exits [{x,y,w,h,to}], spawns {name: [x,y]}, triggers [{id,x,y,w,h,once,if,do,stop}]`.
- `patches [{x,y,w,h,floor,if}]`: other ground in a rectangle while the condition holds, read when the map is entered (water that
  has fallen and left mud). `door.type` `"grate"`: one sees and shoots through it. `water_look`, `wake`, `light.shaft`: section 21.
- `to`: `"world"` (opens the world map) or `"map:<map id>:<spawn name>"`. Indoor levels: `outdoor: false`, `cutaway: "all"`.
- Runtime map definitions (procedural): put a complete map dict into `G.state["maps"][id] = {"def": dict}` then `G.goto_map(id)`.
- Always finish with `validate()` clean and look at the result with `tools/shot.sh` at two or three places.

## 8. Reserved ids and places in the first region (The Iron Basin)

| Owner | Location id / name | World x,y | Map ids | Id prefix for actors, dialogues, quests, flags |
|---|---|---|---|---|
| lead | `eisenheim` Eisenheim | 455, 540 | eisenheim | (none) |
| dungeon | Anlage Morgenrot service levels (below Eisenheim) | (inside Eisenheim) | e2_b1, e2_b2, e2_b3 | `e2_` |
| settlements | `kreuzweg` Kreuzweg, trading town at an old motorway junction | 512, 528 | kreuzweg | `kw_` |
| enemies | `rustpit` Rustpit, raider camp in a scrapyard | 486, 566 | rustpit | `rp_` |
| enemies | `bonefield` The Bonefield, camp of the Brutes | 424, 508 | bonefield | `bf_` |
Existing quest: `main_silence` ("03:17", stages 10, 20, 30; stage 30 = the player heard the radio and must go down hatch E-2).
Currency: item `coin` ("ration tokens"). Existing items: see `data/items/core.json`.

## 9. World canon shared by all content (binding)

World map pixels (1500x1250, 1.25 px per km). North edge = sea, south edge = high Alps, the burnt lower right corner of the
map is The Silent District. **Region centres** (id, name, centre):
`iron_basin` The Iron Basin 455,540 · `drowned_coast` The Drowned Coast 360,235 · `glass_heath` The Glass Heath 575,335 ·
`berlin_hollows` The Berlin Hollows 955,330 · `elbe_march` The Elbe March 745,300 · `salt_kingdoms` The Salt Kingdoms 760,560 ·
`black_forest` The Black Forest 310,900 · `rhine_republics` The Rhine Republics 235,610 · `bavarian_dead_zone` The Bavarian
Dead Zone 820,930 · `alpine_vaults` The Alpine Vaults 610,1110 · `bohemian_ring` The Bohemian Ring 1090,760 ·
`amber_railway` The Amber Railway 1240,450 · `sunken_lowlands` The Sunken Lowlands 150,360 · `red_orchard` The Red Orchard
590,760 · `ash_plains` The Ash Plains 1010,560 · `silent_district` The Silent District 1350,1060.

**Faction ids and headquarters** (location id, name, region, x,y):
`directorate` The Iron Directorate: `bastion_halden` Bastion Halden, iron_basin, 388,566 ·
`free_cities` The Free Cities: `dreistrom` Dreistrom, rhine_republics, 236,628 ·
`children_of_ash` The Children of Ash: `aschendom` Aschendom (the Cinder Cathedral), ash_plains, 1010,575 ·
`archive` The Archive: `stack_zero` Stack Zero, alpine_vaults, 640,1118 ·
`scrap_kings` The Scrap Kings: `kingsyard` Kingsyard, amber_railway, 1235,470 ·
`roots` The Roots: `gruenwehr` Grünwehr, black_forest, 318,905.

**The three Registrar Seals** needed for the First Door: the *Seal of the Census* lies in the Directorate vault at Bastion
Halden; the *Seal of the Record* is kept by the Archive in Stack Zero; the *Seal of the Passage* was carried off by the
Children of Ash and is venerated as a relic in Aschendom. Free Cities, Scrap Kings and Roots each offer another way to
get at them (buy, steal, bury). Item ids: `seal_census`, `seal_record`, `seal_passage`. Quest ids: `main_silence` (Eisenheim
and the way down; its last stage hands over to) `main_seals` (the three seals, any order), later `main_second_door`.

**Creature and character sprites** (ids for `sprite`; some are still rendering while you work, the ids are final):
humans `tp_player, tp_player_f, tp_mara, tp_elias, tp_ada, tp_oren (mutant historian, 2.15 m), tp_raider, tp_soldier, tp_villager_m,
tp_villager_f, tp_merchant, tp_cultist, tp_scientist, tp_hollow`; creatures `tp_hound, tp_rat (giant rat), tp_beetle (slag beetle),
tp_tusker (mutated boar), tp_bear (ash bear), tp_lurker (tunnel lurker), tp_brass (dog)`; brutes `tp_brute` (2.3 m, club),
`tp_brute_chief` (2.55 m, cleaver); machines `tp_secbot` (security robot, 2 m), `tp_pip` (small tracked robot), `tp_drone`
(hovering combat drone), `tp_foreman` (boss, four-legged crane mech, 3.6 m); `tp_alien`. Variation: `tint` ("#rrggbb") and `scale`.
Portrait ids (`assets/portraits`): player_m1, player_f1, mara_voss, elias_reed, ada_flint, oren, m_raider, m_soldier, m_villager,
f_villager, m_merchant, m_cultist, f_scientist, hollow, brute, brute_chief, alien, secbot, brass, pip, foreman, computer, radio.
New large props and buildings: props `t_car, t_car_r` (car wreck), `t_stall, t_stall_r` (market stall), `t_bunker, t_bunker_r` (bunker
entrance, door on +x / +y side), `t_ruin, t_ruin_r` (ruined brick house), `t_carousel`, `t_ferris, t_ferris_r`, `t_tower` (clock
tower), `t_pc`, `t_radio`; building exteriors (zone `roof`): `t_house` 6x7, `t_houseb` 7x6, `t_clinic` 9x7, `t_fachwerk` 5x6,
`t_fachwerkb` 6x5 (half-timbered house). Check `assets/props/manifest.json` and `assets/roofs/manifest.json` for what is ready.

**Actor template namespaces** (generic templates anyone may *use*, only the owner defines them):
wildlife and travellers (world generation): `giant_rat, slag_beetle, tusker, ash_bear, tunnel_lurker, wild_dog, combat_drone,
scavenger_*, caravan_*, pilgrim_*, traveller_*`; enemies of the camps: `raider_*, brute_*`; dungeon: `hollow_*, secbot_*`, `e2_*`;
existing: `mara_voss`, `mutant_hound` (Ash Hound). Teams hostile by default: `raiders, beasts, hollows, machines, hostile`.
A camp or group that should talk first uses its own team name (for example `rustpit`) and turns hostile with `set_hostile`.


## 10. Additions since the second wave (binding)

**High resolution art.** A manifest entry may carry `"s": 2`: the texture has two pixels per logical pixel. `anchor`,
`frame` and all positions stay in logical pixels (1 tile = 96x48), the engine scales the sprite by `1/s`
(`MapView._set_spr`, `_make_sprite(..., k)`, `Actor._mk`). Character sheets with `s` are stored as `.webp`, floors as
1024 px `.webp`; `DB.tex("x/y.png")` falls back to `.webp`, so always ask for `.png`. All generators under `tools/art_*`
write high resolution by default. Never cut regions out of a sheet without multiplying by `s`.

**Map library** (`tools/maplib.py`): `scatter(props, n, rect, floors=(...))` only places on the given floor types and is
meant for nature and rubble. Things people put somewhere go in deliberate groups: `row(prop, x, y, dx, dy, n)`,
`fence(x0, y0, x1, y1, prop, gaps)`, `yard(x, y, w, h, prop, gaps)`, and a footpath (`road(..., width=1)`) from every
door to the nearest road. `validate()` prints `~` lines for solid props that overlap. Nothing interactive directly
behind (north or west of) a building, because the building hides it.

**New script API** (all in `scripts/core/game.gd`): `craft_at(station)`, `risk(pct, status, dur)`, `repair(slot, pct, refund)`,
`quest_advance(id, stage)` (only moves a quest that has started), `autosave_soon(map_id)`, `can_save()`,
`difficulty_damage(dmg, target_c)`, `type_out(label)`. `set_hostile(team)` now refreshes the current map itself.
Timed statuses also run down outside combat (one game minute = one round) in `pass_time`.

**New character and state keys:** player `focus` (0..100, the FOCUS charge), NPC `defeated`, merchant `stock_t`,
`G.state["world"]["away"]` (party is travelling), `G.state["maps"][id]["seen"]` (explored tiles), dropped-item bags are
`dyn` container props with id `bag_<x>_<y>`. Companion ids are the template ids (`mara_voss`, `elias_reed`, `pip`, `oren`,
`brass`, `ada_flint`), and the map actor of a recruitable person must use that id.

**New mod keys:** `loot_luck`, `leech`, `dmg_vs_<tag>`. Perks may carry `"when": "solo" | "party"`. Weapon keys: `blast`,
`vs {tag: pct}`, `leech`, `crit_mult`, `str` (minimum Strength), flags `thrown`, `scoped`, `close`. Affix keys: `mag_pct`,
`burst`, `vs`, `leech`, `crit_mult`, `status` + `status_chance`, `weight_pct`, `group`, `only` / `not` (also `ammo`, `burst`,
`armor`, `head`). Actors need `tags` (`human`, `animal`, `mutant`, `robot`) for the versus bonuses.

**Combat API** (`scripts/world/combat.gd`): `ambush(tgt)`, `chance(att, tgt, part)`, `part_cost`, `attack(att, tgt, part, decisive)`,
`focus_charge/full/gain/budget/check/execute`, `health_estimate(tgt)`, `turn_limit`. A whole settlement that should turn
hostile together needs its own team name; team `neutral` only turns the victim and witnesses.

**Seals** (see `docs/STORY.md` section 12): hand-over is `give('seal_<x>')` then `quest_set('seal_<x>', 100)`.
Lore entries use `title` (old `name` still read). Locations may carry `hidden` (section 43), `boss`; encounters `faction`.
Encounter maps are entered with `G.goto_map(MapGen.prepare(seed, region_id, enc))`.

**Tests:** `tools/run_tests.sh [names]` runs the validator and every `tests/t_*.gd`; a test passes when it prints its own
`... OK` line and no `SCRIPT ERROR` appears. A test script that fails to load now quits with an error instead of hanging.

## 11. Additions of the third and fourth wave (binding)

Written from the headers of the scripts. Where this section and a script header disagree, the header is right.

**Map extensions.** `MapView._load_ext()` loads `scripts/world/ext/<name>.gd` for every name in `MapView.EXT`, adds it as a
child node and calls `attach(map)`. Reach one with `G.mapview.ext["<name>"]`. MapView, Actor and Combat only carry
one-line hooks for them. `shells` is not in `EXT`: a map starts it itself (`"on_enter": ["shells()"]`).

| Extension | Author | What it does |
|---|---|---|
| `flora` | A02 | vegetation layer from the biome: chunks of 8x8 tiles, low cover as one mesh per chunk, wind shader. The sets `sward_lush` and `sward_dry` are closed turf in patches 1.5 m across that overlap to meadows; tufts, flowers and tall grass stand in it. Setting `flora` 0/1/2. Map keys `flora` (false or a list), `flora_density` |
| `ambient` | A15 | biome tint, haze, particles, fireflies, snow; trees in front of the player fade |
| `pathing` | A14 | A* with terrain weights (`data/floors.json`: move, ap, noise, soil), path preview with AP, run and walk, walking to a thing and using it, swapping places, noise and the detection meter |
| `survival` | A10 | hazard zones (map key `hazards`, or zone keys `rad`, `heat`, `cold`, `toxic`, `dust`), the keys T and H |
| `puzzles` | A19 | props that are parts of a puzzle (`data/puzzles.json`), flood and gas |
| `events` | A20 | traps (prop key `trap`) and dungeon events at run time (`data/dungeon_events.json`) |
| `companions` | A24 | party behaviour, orders, loyalty, personal quests |
| `boss` | A25 | boss phases, specials announced one turn ahead, arena hazards, boss bar (`data/bosses.json`) |
| `sitelife` | A16 | generated places: builds the next level down, marks the place visited, sends residents home at night |
| `questmarks` | A28 | markers over quest givers and targets, notice boards as job boards, reports kills to the quest rules |
| `shells` | A40 | building shells: see below |

**Rule modules** (`scripts/systems/`, static functions, loaded with `preload`): `mutations.gd` (A08, `G.Mut`),
`survival.gd` (A10, `G.sv()`), `sites.gd` (A16), `dungen.gd` (A17), `puzzles.gd` (A19), `dungeon_events.gd` (A20),
`quests.gd` (A28, `G.quests()`), `factions.gd` (A29, `G.fac_sys()`), `buildings.gd` (A40), `mapgen.gd`, `travel.gd`.
`DB` loads the new categories `props`, `biomes`, `sites`, `bosses`, `puzzles` like every other one.

**Script API added to `scripts/core/game.gd`** (conditions and effects for data; each block is commented there):

| Area | Conditions | Effects |
|---|---|---|
| Dialogue (A27) | `talks()`, `days_since_talk()`, `voice(n)`, `here_region()`, `in_region(id)`, `npc_faction()`, `npc_rep()`, `npc_standing()`, `npc_member()`, `mut_view()`, `npc_flag(key)`, `npc_num(key)`, `can_trade()`, `eq_cond(slot)`, `hp_pct()`, `has_rumour(scope)` | `npc_set(key, v)`, `npc_rep_add(n)`, `rumour(scope)` |
| Bosses (A25) | `minute()` | `wait_until(hour)`, `dismiss_team(team)` |
| Factions (A29) | `fac_standing(f)`, `fac_rank(f)`, `fac_bounty(f)`, `fac_cost(f, broker)`, `fac_pardon_cost(f)`, `fac_access(f, lvl)`, `fac_disguised(f)`, `fac_seen(f)`, `fac_due(f)`, `fac_issue_due(f)`, `fac_price(buying)`, `fac_cut_ok(f)` | `fac_join(f)`, `fac_leave(f)`, `fac_crime(f, kind, seen_only)`, `fac_steal(f, item, n)`, `fac_pay(f, broker)`, `fac_cut(f, pct)`, `fac_pardon(f)`, `fac_clear(f)`, `fac_stipend(f)`, `fac_issue(f)`, `fac_meet(f, leader)`, `fac_tell(f)`, `fac_quote(skip)` |
| Quests (A28) | `quest_tracked()`, `quest_active(id)`, `quest_failed(id)`, `quest_count(id, key)`, `quest_hours_left(id)`, `job_stage()` | `quest_track(id)`, `quest_fail(id, text)`, `quest_deadline(id, hours, late_stage)`, `reward(tier, faction, item)`, `job_event(what)` |
| Survival (A10) | `sick(disease)`, `injured()`, `need(name)`, `rad()`, `dependent()` | `rest_at(kind)`, `clinic(price_mult)`, `injure(part)`, `sicken(disease, pct)`, `treat_all()` |
| Dungeon events (A20) | `dun(key)` | `dun_set(key, v)`, `dun_event(kind, arg)`, `dun_reward(tier, theme, into_container)` |
| Companions (A24) | `comp_here(id)`, `comp_known(id)`, `comp_waiting(id)`, `loyalty(id)` | `comp_wait(id, on)`, `comp_order(id, order)`, `comp_leave(id, how)`, `deed(kind, weight)` |
| Sites (A16) | `site_level()`, `site_loc()` | `enter_site(loc_id, level)`, `read_lore(id)` |
| Puzzles (A19) | `puzzle_gate(id)` (as `door.req`), `puzzle_solved(id)`, flag `pz_<id>` | `puzzle(id, part)` |
| Mutations (A08, A37) | `mut_stage(id)`, `mut_spec(id)`, `stability()`, `mut_tier()`, `mut_reaction(faction)`, `voice_team(team)`, `voice_of(actor_id)` | `mutate(id)`, `mutagen(cat)`, `mut_grow(id, n)`, `mut_remove(id)`, `mut_clinic(price_mult)`, `mut_offer(id, refund)` |
| QA (A37, A38) | `jobs_done()` | `actor_leave(map_id, actor_id)` |
| Performance (A39) | `perf_level(key)` for the settings `tex_quality`, `lights`, `particles` | |
| Buildings (A40) | | `shells()` |

Standing levels of `fac_standing`: -2 Hunted, -1 Distrusted, 0 Neutral, 1 Accepted, 2 Trusted, 3 Honoured, 4 Exalted.
Data keys of the factions: item `faction` (a uniform), prop `owner` (taking from that container in view is theft),
actor `faction`, `greets`. Quest stage keys `obj`, `count`, `next`, `hours`, `late`, `mark`, `loc` are explained at the top
of `quests.gd`. A quest with `"template": true` is a job template: `quests.gd` copies it for the notice board.

**The wide land** around every outdoor map: `scripts/systems/outland.gd` and `scripts/world/stream.gd`, see docs/WORLD.md
and docs/PERFORMANCE.md.

**Generated places** (`scripts/systems/sites.gd`, `data/sites.json`). `Sites.conf(loc_id)` merges, later wins: the
generator of the location type (`types`), the location's own keys, `places[loc_id]` of sites.json, the location's `site`
block. `Sites.build(loc_id)` returns a map definition; generators (`gen`): village, town, camp, ruin, landmark, park,
facility, entrance, farm. `Sites.prepare(loc_id)` stores it and the first level below; `Sites.check(def)` lists what the
spawn cannot reach. `rooms` in sites.json furnish a building by role: `[prop | [alternatives], side, {options}]`,
side = walls to try (`n w e s`), `c` centre, `t` beside the previous piece, `on` on top of it, `bar` a counter with
the keeper behind it. Dungeon levels come from `scripts/systems/dungen.gd` (`build(spec)`, `validate(def, strict)`).

**Additions to hand-made maps.** `data/map_adds/*.json`: `{map id: {actors: [], props: [], triggers: [], zones: []}}` is
appended to `data/maps/<id>.json` when `DB.map()` reads it. Only lists are merged, so a file has no `_doc` key at the
top level. Use it for content on a map of another author. The validator checks the result as one map.

**Prop defaults** (`data/props.json`, key = sprite name without `_r`). `MapView._add_prop` and the Sites builder copy
every key a map prop does not set itself: `name`, `desc`, `look` (click text of a thing that does nothing else), `solid`,
`see_through`, `light`, `container {loot, lock}`, `station`, `front`. A map switches a default off with `null`
(`"container": null`).

**Furniture facing.** The furniture `f_*` has two pictures, plain and `"r": 1`. `front` in props.json says which way
they look: `"x"`: the plain picture faces +x (screen right-down) and belongs to the wall on the small-x side, the
turned one faces +y (left-down) and belongs to the wall on the small-y side. `"y"` (`f_desk_metal`, `f_locker_green`):
the plain picture faces +y and the turned one shows the back. Furniture with a front stands only at the two far walls
of a room. `Sites._furnish`, `tools/buildings.py` (`orient`, `orient_map`) and the validator read the key;
`tests/t_buildings.gd` checks every generated place, the roadhouse, Eisenheim and Kreuzweg.

**Building shells** (A40: `assets/roofs/tb_*`, `tools/buildings.py` -> `data/buildings.json`, `scripts/systems/buildings.gd`,
`scripts/world/ext/shells.gd`). A shell is the rendered outside of a whole building: its footprint is the bounding box
of the model, so porches and canopies lie inside it. The `plan` names every tile of the footprint:

| Letter | Tile |
|---|---|
| `#` | wall |
| `_` | floor inside |
| `D` / `d` | outer door / inner door |
| `G` / `g` | open gap in an outer / inner wall |
| `,` | porch or steps: walkable, the shell fades here |
| `:` | open ground under a canopy: the shell fades here |
| `.` | open ground inside the footprint: the shell stays closed |
| `x` | blocked: the building's `block` prop stands there (default `barrel`) |
| `-` / `\|` | railing along x / along y |
| `P` | a thing of the `legend` (the fuel pumps of the station) |

A building has `side` (`e` or `s`: where the main door is), `out` (the tile in front of the door outside the footprint,
where a path has to end), `layouts` (`{id, role, keeper, free, props}`: furniture per Sites role) and `base` (the lowest
opaque pixel row per 12 px column, for depth sorting). On the map a building is two zones: `<id>_shell` (the footprint,
carries `roof`) and `<id>` (the rooms, the zone the player is "in"). The extension hides walls, props and people of the
interior while the shell is closed; people on `,` and `:` tiles and in front of the building stay visible, which is why
shopkeepers of a shell stand outside at the porch counter. API: `Buildings.ids()`, `for_role(role, side, max_w, max_h)`,
`stamp(id, x, y, opts)`, `furniture(id, x, y, opts)`, `apply(def, stamp)`; extension `count()`, `is_open(zone_id)`,
`shell_at(tile)`; map scripts use `buildings.stamp(m, id, x, y, ...)` of `tools/buildings.py`. Where shells stand in
generated places is the `tb` block of sites.json: `chance` per role, `village_column` and `town_column` (sets of lots
written `role[:keeper][@tb | @<shell id>]`), `camp`, `ruin` (`[shell, layout]`), `farm`.

**Tools and tests.** `tools/validate_data.py` has the category `sites` (sites.json, buildings.json, furniture facing) and
reads `data/map_adds`. `tools/shot.sh out.png --site=<location id>` photographs a generated place;
`godot -- --test=shot_buildings --b=<shell id>` one shell on an empty lot. `tests/t_buildings.gd` prints which shell
stands where. `start_windows.bat` starts the game on Windows (imports the assets on the first start).

## 12. Things in the hand and armour on the figure

Written from the headers of `scripts/systems/hands.gd`, `tools/art_hands.py` and `tools/art_tripo_chars.py`; the headers win.

A figure is one sheet. What it holds or wears is laid over it at run time from three kinds of pictures:

| What | Pictures | Placed by |
|---|---|---|
| a weapon or item in the hand | `assets/hands/<model>.webp`: the model turned through 24 headings x 7 pitches, the middle of the closed fist at the tile centre (`tools/art_hands.py`) | the hand tracks of the figure |
| a helmet or mask | the same, hold `head`: 36 headings x 13 pitches, the joint of head and neck at the tile centre; the wearer's skull is rendered as a mask that only covers | the head track |
| a stiff vest or plate | `assets/wear/<vest>__<figure>.webp`: the vest rendered on that figure in every frame, the figure itself only covering it (`tools/art_tripo_chars.py --wear`), cut out and packed; `assets/wear/manifest.json` has the six numbers a frame (`x, y, w, h` in the sheet, `dx, dy` in the frame) | nothing: it is already in the frame's place |

`assets/chars/hands.json` holds the tracks of every figure that has hands: flat arrays, index
`(facing * cols + column) * n`. The hands `gun1`, `gun2`, `melee`, `melee2`, `fist`, `left` have `n = st` numbers a frame:
`[x*10, y*10, picture 0-167, before the body 0/1, nearness in mm, turn in degrees]` (`"st": 6`; the figures with a skeleton
of the old kind have the first four only); `head` and `chest` have four: `[x*10, y*10, heading 0-35, pitch 0-12]` (pitch 6
is level). `tools/art_tripo_chars.py --hands --extra` computes the tracks and the depth sheets and renders all sheets of a
figure in one run (`--sheet xy`: only those; `--cols 12,13`: only these columns of it). `<figure>_x` holds drawing,
reloading, using (columns 26-34) and carrying a long gun low with both hands (`idle2`, `walk2`, 35-46).

**A hand that closes round the grip.** The poses are not the hands of the clips, which are flat and open. `khand()` in
`tools/art_tripo_chars.py` puts a hand round a handle: the middle of the fist comes to a point, the handle runs through it
in a given direction, elbow and forearm follow, `kfingers()` closes the fingers (`CURL`: round a handle, a pistol grip, the
fore-end, or loose). The weapon is then hung into that fist: the track carries the fist's middle, the weapon's direction,
the rest of the angle the 24 x 7 pictures leave over (`turn`) and how near the fist is to the camera. `MODELS` in
`tools/art_hands.py` names the matching point of every weapon (`grip`), measured on the model, and turns each long gun by a
few degrees so that its fore-end lies in the other hand (`SUP`).

**Fingers before the grip, the grip before the palm.** Figure and weapon each have a depth sheet, `<sheet>_d.png`, of the
same layout: grey 1-254 is how near a pixel is to the camera (figures +-0.75 m from the feet, a weapon +-`dz` from its
grip), 0 is nothing. `shaders/held.gdshader` draws a pixel of the weapon only where nothing of the figure lies in front of
it. So the fingers of a hand lie over the grip, a sleeve crosses the stock, and a gun held in front of the chest vanishes
behind the back when the figure turns round. The number `before the body` only decides then whether the weapon lies over or
under a vest and a helmet. Things on the fist (`hold` `fist`), on the head, and figures without depth sheets are laid over or
behind the figure as a whole.

**Where the models come from.** `tools/art_hands.py` `MODELS` names a source file for every hand model: the weapon
and equipment models made with Tripo (`/mnt/project-files/assets/tripo/ausruestung`, the `_godot.glb` files), with the
direction the muzzle or tip points in that file, the real length, the hold and the grip. Only the bottle, the
flashlight, the can, the bandage, the bucket helmet and the cap are still built from boxes in the tool. The inventory
picture of an item is cut from the preview of the same model (`tools/art_tripo_icons.py`, `assets/ui/icons/t_*.png`);
`tools/apply_equipment.py` writes the icon ids into `data/items`. Which item uses which hand model is `data/hands.json`:
gloves show nothing, brass knuckles sit on the fist (hold `fist`).

**One hand or two** is decided by the hand model, not the item: a model with `"hold": "gun2"` (rifles, shotguns,
machine guns, launchers, flamers, crossbows, submachine guns) is carried low with both hands (`idle2`, `walk2` instead of
the plain standing and walking frames), a launcher lies on the shoulder (`shoulder`, `walk_tube`), and `"hold": "melee2"`
(spear, sledgehammer, fire axe) is carried across the body in both fists (`idle3`, `walk3`). Pistols, the sawn-off shotgun,
blades, clubs and grenades (`palm`) keep the plain frames. Who is hit with a long gun in both hands keeps hold of it
(`hit2`). A figure whose track has no `idle2` (commander, Brute, Brute chief) carries as before. A vest sheet that lacks
such a column shows its plain standing or walking frame (`Actor._plain_col`).

**Movements by kind of weapon.** Three more things hang on the hand model (`data/hands.json`):

| what | where | how |
|---|---|---|
| the movement of an attack | `"moves"`: model -> `stab`, `thrust`, `swing2`, `hip`, `shoulder`, `shoot1`, or `-` for the plain one. Not named: a model held like a pistol (`gun1`) is fired with one hand (`shoot1`), a fist or knuckles punch (`stab`) | `Actor.strike()` starts the plain `melee` or `shoot` and then swaps its frames for the movement's (`Actor.MOVES`: frame order, frames a second, the plain movement it stands for). Bare fists and gloves punch with `stab` too. A figure without the frames (animals, Brutes, the commander, old sheets) plays the plain movement |
| reloading | `"reload"`: model -> `shells` (one round after the other), `quick` (a magazine), `slow` (a belt, a rocket, a bolt) | `Actor.reload_move()`: the same three poses in another rhythm (`Actor.RELOADS`) |
| a lever | `"cycle"`: model -> the same model with its lever open | `Actor.strike()`: after the shot the hand takes the lever down and up again; for a tenth of a second the open model is in the hand (`lever` / `lever_open`, the Sundown Repeater and Seven Good Reasons, sound `shot_lever`) |
| both hands on a long melee weapon | hold `melee2` (spear, sledgehammer, fire axe) | carried in the poses `idle3`, `walk3` with the track `melee2`, which is the `melee` track elsewhere |

The frames are in further sheets, loaded when first shown like `<figure>_x`: `<figure>_y` (17 columns from column 47:
`shoot1` 3, `stab` 3, `thrust` 3, `swing2` 4, `hip` 2, `shoulder` 2) and `<figure>_z` (14 columns from 64: `idle3` 4,
`walk3` 8, `hit2` 2) for all 14 figures with extra poses, and `<figure>_w` (24 columns from 78: `walk_aim2`, `walk_aim1`,
walking with the gun held up with both hands or one, `walk_tube`) for the two figures the player walks (`--aimwalk`).
`hands.json` `anims` names the columns; the manifest entry of a sheet has `first` and `n`. `Actor.aim_cols()` picks what
holding a weapon up looks like (right mouse button, `ext/freemove.gd`): the first frame of the weapon's movement while
standing, the gun-up walk while walking.

Every pose is a function (`p_low2`, `p_thrust`, `p_slash` ...) that takes a frame of the standing or walking clip, leans and
twists the chest (`ktorso()`) and places the hands with `khand()`, `klong()` (a long gun) or `kpole()` (a long handle);
`plan` lists them in the order of the columns. Which way the weapon points is not read from the hand: the pose writes it
into `HINT`, and `--hands` puts that into the tracks. The plain blow (columns 12-15, machete, club, a thrown grenade) is such
a pose as well: the clip the models came with is a chop with both arms over the head, which left the frame.
`--wear all --add --keep 26 --fresh 12-18` renders the vests of a figure anew in the columns 12-18 and from 26 on.

`tests/shot_grips.gd` takes close-ups of figures with things in their hands (`tools/shot.sh out.png --test=shot_grips --rows=...`).

Which item shows which model: `data/hands.json` (weapons and things used) and `data/wear.json` (head items and body armour).
Coats, jackets and whole suits are in neither: they would need figures of their own. Only the player's party is dressed
from its equipment (`Hands.worn`); everybody else wears what the figure shows, unless the character has `show_gear`.
What a companion wore when joining is part of the figure and is not laid over it again.

`scripts/systems/hands.gd` is loaded with `preload` (no `class_name`), so that a copy of the game that was started
without a fresh import pass still finds it. Tests: `t_hands`, `t_wear`.

## 13. Travelling traders

Written from the headers of `scripts/systems/caravans.gd` and `scripts/world/ext/caravans.gd`; the headers win.

- **Data** `data/caravans.json`: `settings` (cart speed, hailing distance, chances, caps for ammunition and stock, pay),
  `region_goods` (region id to loot table) and `traders` (`actor` template in `data/actors/caravans.json`, `guards`
  templates, `cart` prop, `route` of location ids, `stay_h`, `start`). The guards are hired village hands, not soldiers:
  four templates `cv_guard`, `cv_guard_f`, `cv_guard_b`, `cv_guard_c` on the two villager figures, in leather or a
  scavenger's vest, with a wool cap, a bucket helm or bare-headed. Stock tables are in `data/loot/caravans.json`:
  `cv_<trader>` is the trader's own line, `cv_r_<region>` what a stop in that region adds.
- **State** `G.state["sim"]["caravans"]`: `list[id]` holds leg, phase (`stay`, `road`, `dead`, `gone`), times, trust,
  and the trader's and guards' character dicts. Nothing runs in the background: `Caravans.tick()` catches up with the
  clock whenever a map opens, time passes or the world map is shown.
- **On a map** the extension `caravans` puts trader, living guards and the cart on the surface map of the settlement
  the trader is staying at. A hand-made map can name the place with `"caravan_spots": [[x, y], ...]`; otherwise open
  ground near the `from_world` spawn is used. These actors are guests (`"guest": true` in the placement): the map does
  not save them. A wilderness map made for a meeting carries `def["caravan"] = {id, mode, spots}`.
- **World map** (`worldmap.gd`): `show_caravan(id, mode)` builds the card (`meet`, `raid`, `ambush`); walking with a
  cart uses `Caravans.escort_start`, `_escort_go()` and ends in `Caravans.escort_done()` or `escort_leave()`.
- **Dialogue** `caravan_trader` (shared) uses the `car_*` functions of `G` and the placeholders `{cv_name}`, `{cv_next}`,
  `{cv_when}`, `{cv_route}`, `{cv_wares}`, `{cv_home}`, `{cv_pay}`, `{cv_km}`.
- **Consequences**: trust (-3 to 5) lowers the trader's markup; a robbery or an attack ends the trade with that
  caravan for good and raises every other trader's prices for `word_days`; a caravan's team is `cv_<id>`, so drawing
  on one does not turn the settlement or other caravans hostile by itself.
- The handcart is built by `tools/art_handcart.py` and rendered with `tools/art_tripo_props.py` (which also takes a
  `.blend`). Test: `t_caravans`.

## 14. Map borders, rock walls and bunker doors

- **What closes an edge** is decided by `scripts/systems/borders.gd` (static, `RefCounted`) from `data/borders.json`:
  `kits` (the wall sprites of one kind of rock, its `family`, how many `tiers` it may have, `rise` in metres and `back`
  in tiles per tier, `end_x`/`end_y` pieces, `low_x`/`low_y` pieces for front edges) and `styles` per biome (`close`
  chance, weighted `rear` and `front` kinds). Kinds: a kit id (rock at a rear edge), `low:<kit>` (low rock at a front
  edge), `trees`, `fence_wood`, `fence_chain`, `water`.
- **Edges**: `n` (y = 0) and `w` (x = 0) are the rear edges at the top of the screen, `s` and `e` the front edges. Rock
  taller than a person only stands at rear edges; at front edges everything is low or see-through.
- **Two families of rock never share a map**: `tripo` (alp, moss, blocks, slope) and `mesa` (oed, tod, the ChatGPT
  kit). `Borders.plan()` and `for_site()` drop the second family.
- **Where the rock stands**: outside the map, the last row of its footprint on the edge row, so nothing inside the map
  moves. Upper tiers stand `back` tiles further out and are raised with the prop key `lift` (metres, read by
  `MapView._add_prop`). `def["border"] = {"closed": {edge: kind}, "rects": [...]}`; the flora layer grows nothing
  inside `rects`. The exit of a closed edge is removed, so `def["exits"]` has between two and four entries.
- **Wilderness** (`MapGen.wilderness`): only the two edges the road does not use may close; `def["road_edges"]` names
  the road's two. `enc["no_border"] = true` leaves all four open (camps build on the map first).
- **Generated places** (`Sites.build`): `B.to_def()` notes `def["edge_busy"]` (roads and kept yards at an edge);
  `Borders.for_site()` closes free edges, never one within five tiles of a spawn. A builder can demand an edge with
  `def["border_force"] = {"w": "<kind>"}` (the blast door). Tree lines never use props that hold something to pick.
- **Wall sprites** are rendered by `tools/art_cliffs.py` (`list`, `<id>`, `--test`) into `assets/props/cl_*.png`: each
  panel with a slice of its neighbours on both sides, so that two panels overlap instead of meeting at a cut.
- **Bunker doors**: a location with `"number": n` (1..99, `data/locations/world.json`) gets it on its entrance prop
  (`pd["number"]`, name "Blast door 12"). `Sites.entrance_props()` picks the prop: the place's own `entrance`, then
  `themes.<id>.entrance_by_biome` in `data/sites.json`, then the theme's default. `bunker_gate` stands on the west
  edge rows in the rock (`_gen_entrance`, branch `cliff`). The map extension `doorsigns` paints the two digits from
  `assets/decals/digits.png` into the plane of the door, placed by the prop's `sign` in `data/props.json`
  (`at` [x, y, z] in metres from the prop's tile, `h`, `face`, `gap`). Test: `t_borders`.
- **Bunkers: way in, strongroom, stores** (`scripts/systems/bunkers.gd`, texts and codes in `data/bunkers.json`, loot in
  `data/loot/bunkers.json`, cards `bk_card_NN` in `data/items/bunkers.json`): `MapView.load_map` calls `Bunkers.fit(map_id)`,
  which adds the door puzzle or card reader (surface), better stores (every level) and the strongroom with its two notes
  (deepest level) to the stored map, once (`def["bk"]`). Older saves get it too; levels already visited stay as they are,
  and a bunker already entered stays open. `entry.kind`: `open`, `card` (`at` = place where the card lies; must be reachable
  without a card of its own chain) or a puzzle. Never put `card` on a bunker a quest names. Test: `t_bunkers`.

## 15. The flashlight

`scripts/world/ext/flashlight.gd` is the map extension `flashlight` (`G.mapview.ext["flashlight"]`). The lamp is the
item `flashlight`; whether it burns is `G.state["lamp_on"]` (saved with the game), the status `lamp` shows it on the
console. `GameScreen` calls `toggle()` on L and F.

- The light is one `PointLight2D` with a wedge texture made in code, under a node scaled (1, 0.5): that node is the
  ground plane, so the wedge is turned by the figure's facing as an angle on the ground (`facing * 45` degrees, plus 45
  for the way the map lies on the screen) and one metre is 67.882 px. `_measure()` walks along the middle of the beam
  and ends it one metre behind the first opaque tile (`MapView.is_opaque`).
- `Actor.show_lamp(on)` puts the hand model `lamp` at the `left` track of the figure; it takes the direction of the
  `gun2` track, so with a long gun in both hands it lies under the barrel. `Actor._build()` now keeps children that
  carry the meta `keep` (the player's own light) and puts the lamp back after a rebuild.
- Rules read the lamp only through three functions of `MapView`: `lamp_shines()`, `dark_for(att, tgt)` (the darkness
  that `Combat.shot_ctx` hands to `Rules.hit_chance`) and `sight_k(a)` (factor on an enemy's sight: 0.75 in the dark,
  `SEEN` = 1.3 under a burning lamp). `ext/pathing.gd detect()` and `Factions.witnesses()` use them. The lamp counts
  from darkness 8 (`DARK_FROM`); by day it burns and changes nothing.
- `MapView.darkness()` reads `"dark": true` of a generated level as 14 (it used to read it as 1).
- `tests/shot.gd`: `--lamp=1 --face=n` for pictures, `+lamp` among the items of a line-up figure.

## 16. Walking with the keys and aiming

`scripts/world/ext/freemove.gd` is the map extension `freemove` (`G.mapview.ext["freemove"]`). It only acts outside
fights; fights count hexes and action points as before.

- **Walking.** While W, A, S or D is held the player's figure is moved directly: `Actor.free_walk(world, speed, back)`
  sets where it is drawn and how fast the legs go, `Actor.free_move` tells everybody that no path is being walked.
  W is up the screen, D right; two keys together run along the tiles, so the eight key directions are the eight
  facings. Speed follows the keys with `ACCEL` and `BRAKE`, the figure turns an eighth every `TURN` seconds. The pace
  is `ext/pathing.gd pace()` as on a click-walk (floor, gait), times 0.55 when sneaking and `AIM_K` when aiming.
- **Solid things.** The middle of the figure keeps `RADIUS` (0.3 m) from blocked tiles, taken as squares of one metre,
  and `BODY` (0.72 m) from the feet of anybody who does not make way; it is pushed out along the shortest way, which
  makes it slide. `RADIUS` is more than a quarter of a metre on purpose: the middle of a hex lies a quarter from the
  edge of its tile, so the hex under the feet (`MapView.hex_at`) can never be a blocked one.
- **The hex follows the feet.** When the feet come onto another hex, `_enter()` does what a step of a path does:
  `pathing.before_step` (friends make way, a door opens with the key), `MapView.move_actor`, `Actor.step_done`
  (triggers, exits, noise, what the player has seen). `_door_ahead()` opens an unlocked door a step early.
- **Giving the figure back.** `Actor.walk()`, `shift_to()` and `teleport()` call `free_end()`; the extension notices and
  lets go. `Actor.stop()` counts in `stop_n`: a trigger or a script that halts the player halts this walk, and the
  keys must be let go once. When a fight starts the figure glides onto the middle of its hex.
- **Aiming.** `MapView._unhandled_input` asks `aim_press()` on the right button (true only when `aims()`: something
  that shoots or is thrown is equipped; with blades, clubs and fists the right button only looks),
  `aim_release()` when it comes up (true if it was a tap under `TAP` seconds: then the old "look at" happens) and
  `fire()` on a left click while aiming. The figure faces the cursor (measured from its chest, `AIM_H`), stands in
  `Actor.aim_pose` (column `AIM_COL`, the first frame of the shot), and `_Ov` draws the reticle with
  `Combat.chance()` or the reason no attack is possible. `fire()` attacks through the same path as attack mode, so
  the first shot opens the fight in turns. Nothing here knows about turns, so a fight in real time could reuse it.
- **Camera.** `pathing.cam_target()` adds `freemove.lead()`: a little ahead of the walk, and towards the cursor while
  aiming.
- **Keys.** W A S D walk; the old meanings moved: G (or Caps Lock) walk or run, Shift held the other gait, Ctrl sneak,
  B attack mode, E `use_near()` (the nearest thing, body or person in reach, what is in front first).
- **Open.** While walking with the weapon up the figure shows the carrying walk, not a raised weapon; W A S D do
  nothing during a fight; a gap between two tiles that touch only at their corners can be passed by a click-walk but
  not with the keys.
- `tests/shot.gd`: `--keys=x,y` holds the keys until the picture, `--aim=x,y` holds the right button on that hex.

## 17. The ground

- **Where it is made.** `MapView._build_floor()` asks `scripts/world/ground.gd` (`Ground.build`) for the meshes of the
  whole floor: one mesh per ground and pass, "base" first, then "over", each in `MapView.FLOOR_ORDER` (later lies over
  earlier). It runs after the extensions are loaded, because outdoors the flora extension knows the land beyond the
  edge (`ring()`, `floor_at(x, y)`): map and surroundings are built in one go, so a patch of ground crosses the edge of
  the map without a seam. Nothing else draws ground.
- **How two grounds meet.** Not along the tile grid. For every ground there is a field over the tiles ("this ground or
  one above it lies here"), smoothed over five tiles; the upper ground is drawn with that field as vertex alpha and
  `shaders/floor.gdshader` puts its edge where the field crosses one half, pushed about by noise and by the height of
  the ground (tufts, single stones) and a little darker along the rim. The edge therefore sits where the tiles meet,
  rounded, and wanders by up to most of a tile.
- **What a map author has to know.** Ground is seen as areas. A single tile of another ground mostly disappears in the
  picture (it still counts for steps, action points and plants); a strip one tile wide (a track, a path, a bed) keeps
  its place because it weighs more in the smoothing; roads and yards (`Ground.FIRM`) weigh a little more, so what grows
  beside them stays off them. Laid floors (`MapView.HARD`) keep whole tiles with a clean edge; under a wall the ground
  from outside runs up to the wall. Water is no ground but a sheet over it, see section 20.
- **Tones.** `Ground.tones()` draws the grown grounds of one map towards their common mean colour, by `TONE_K` of the
  way and never by more than about a sixth; roads, laid floors and water stay as they are and do not count.
  `MapView.floor_tones` holds the result and sets the `tone` parameter of the floor materials (`DB.floor_mat`). The
  average colour of each texture is in `data/floor_tones.json`: **run `tools/art_floor_tones.py` again after changing
  or adding a ground texture** (`t_ground` fails if a texture is missing there).
- **Generators.** Wilderness (`MapGen._build`) and generated places (`Sites`) lay the grounds of a biome
  (`data/biomes.json` `ground`: the first is the base) as patches of ten tiles and more; a generated place shows at
  most three of the other grounds. Maps that a save already holds keep their tiles.
- **Cost.** The ground of Eisenheim with fourteen tiles of land around it takes about a quarter of a second to build
  (measured in `t_ground`, which fails above 2.5 s).
- **Open.** The ground is flat: no slopes, no height. Never looked at on a graphics card, only in software rendering.
  The maps made by hand were not redrawn for it; where they hold single odd tiles those no longer show.

## 18. Fire

- **Flames are data.** A prop kind with `"fire": {"z", "size", "smoke", "sparks", "flame"}` in `data/props.json` gets a
  moving flame from the map extension `scripts/world/ext/fire.gd`; its own picture shows only wood, embers and stones
  (`tools/art_env_props_b.py`). A single prop with `"lit": false` is cold; the kind `campfire_out` is a dead fire.
  Kinds with a painted flame left in them must not get `"fire"`, or there are two.
- **The frames** (`assets/fx/flame.webp`, `flame_low.webp`, `smoke.webp`, `ember.png`) come from `tools/art_fire.py`: a small gas simulation, coloured by heat and stored premultiplied, so that
  the bright parts add light and the sooty parts cover. The same tool writes the two portraits of the fire's dialogue.
- **The player's own fire.** Item `wood`, USE, calls `campfire_build()`: three pieces, ten minutes, a free hex beside the
  player, not in a fight, not on wood, carpet or water. It is a dynamic prop (`"dyn": true, "camp": true`, `"fuel"`: the
  minute of game time at which it goes out) and is saved with the map. Options of its dialogue (`data/dialogues/generic.json`
  "campfire"): cook, rest, add wood, put out, light again, clear away; `fire_state()` tells which apply. Fires that belong
  to a map burn for ever and can only be cooked and rested at.
- **Burning ground.** `ext["fire"].ignite(hex, radius, rounds)`; `Combat._blast` calls it for weapons with `dtype` "fire"
  (fire bottles). It burns three rounds of a fight, or six seconds a round outside one; who stands in it gets the status
  `burning`, machines do not. Path finding weighs such hexes nine times (`Pathing.FIRE_W`): walked round unless that is
  far longer. Water does not burn.
- **Figures and flamethrowers.** Every figure with the status `burning` carries flames. A weapon with `dtype` "fire" and
  the flag `close` shoots a jet (`jet(from, to)`) instead of a tracer.
- **Plants** keep one tile away from a fire (`flora.gd`).
- **Open.** No sound of its own for a crackling fire beyond the ambience; the cooking pot (`cooking_pot`) still has its
  small painted flame; a direct hit with a fire weapon can still set a machine burning (an older combat rule); flames
  were only looked at in software rendering.

## 19. Sleeping

- **Who does what.** The rest window (`scripts/ui/windows/rest.gd`) keeps the hours, needs, dangers and rules. Its SLEEP
  button calls `lie_down()`: the window hides and gives the night to the map extension `scripts/world/ext/sleep.gd`,
  which shows it and calls the window's `step()` for every hour. Without that extension, or where nothing can be shown,
  the hours run in the window as before (`start(true)`, which tests use too).
- **The course** (`phase`): walk to the place, kneel, roll the bag out, get in, lie down, `fall` (it grows dark), `night`
  (the clock in the dark, `HOUR_S` seconds an hour), `dawn`, rise, get out, pack, stand. Any key or click runs it five
  times as fast; Esc wakes the player at once with the hours slept so far. Whoever finds the sleeper ends it on the spot
  (`break_off()`), and the fight starts with the player on their feet.
- **The place** (`find_place()`): free ground two metres long within three steps, beside a fire if one burns within four
  and a half metres: about 1.3 m from it, along its side, and so that neither hides the other on the picture. Tall grass
  under the bag is hidden while it lies there.
- **Pictures** (section 23): `roll` of the sheet `rest_bedroll` (rolled up to open), and for both player figures `kneel`, `in`
  (sitting up to lying down in the bag), `lie` (breathing) and `bare` (the same on bare ground, without a bag). Between two
  pictures both are seen, one melting into the other (`_frame()` takes a broken number).
- **In the evening** (19:00 to 03:00) the window proposes to sleep until six when the player rests in the open. Everybody
  sets out with a bedroll (`data/backgrounds.json`).
- **To see it:** `tools/shot.sh out.png --wild=ashlands:7 --at=30,30 --hour=22 --do="give('wood',9);campfire_build()" --sleep=fall:0.2`.
- **Companions:** at `kneel` the extension calls `party_rest()` of `ext/daily.gd` (section 23): they lie down round the same
  fire, one of two or more sits up; `party_settle()` when it is dark, `party_up()` in the morning.
- **Open.** In a bed or a tent only the dark and the clock are shown. What the player
  wears over the coat (vest, helmet) is not seen in the bag.

## 20. Water, ponds and lakes

- **Two kinds of water.** Tiles of the floors `water`, `toxic` and `toxic_deep` (pools, the sea, flooded cellars), and
  ponds and lakes with modelled banks, which are pictures placed on a map. Both are painted by the same shader code,
  `shaders/water.gdshaderinc`: colour by depth, small ripples that only drift, the sky in it, light on the bottom of the
  shallows, a film of scum or duckweed, and rings of drops while it rains (`DB.water_rain`, set by `MapView.set_weather`).
- **Looks** are data: `data/water.json` names the waters (muddy, peat, swamp, sea, pond, clear, toxic, toxic_deep, sewage)
  and which biome has which. A map may name another one with `"water_look"`.
- **Water tiles** (`Ground._water`, `shaders/water.gdshader`): a mesh over the ground. Vertex alpha is the smoothed field
  "here is water", the shore is where it crosses one half, pushed about by noise, with a wet dark rim on the land side; red
  is a much wider field, the depth. The nearest dry ground runs on underneath.
- **Ponds and lakes** (`"lakes": [{"id", "x", "y", "look"?}]` in a map, x and y the middle): `tools/art_lakes.py` renders a
  basin of the Stillwater kit into three pictures in `assets/lakes/`: the bank and the bed lying on the ground, a mask of the
  water (red depth, green how much of the pixel is water), and everything that stands on the bank, cut into slices one tile
  deep. `scripts/world/ext/lakes.gd` draws them; `scripts/systems/lakes.gd` knows the ground plan: `~` water and `#` rock
  cannot be walked (`#` gives cover, `H` blocks the view as well), `,` is bank, walkable and kept free of props and grass.
  `MapView.lake_tile` holds it for the loaded map, `MapView.is_water(tile)` answers for both kinds of water.
- **Where they come from.** Wild maps get one or two from `data/biomes.json` `"lakes"` (`chance`, `list` of ids with weights),
  placed by `Lakes.place()` before anything else, never on a trail, at the spawn or the meeting point, and further away from an
  edge that is closed. The five sets (`oed_`, `wald_`, `alp_`, `kue_`, `tod_`) are never mixed.
- **Boulders** (`assets/props/rk_<set>_a..h`, `tools/art_boulders.py`) are cut out of the same banks, so that the rocks of a
  region are of the stone its lakes lie in; a biome names its set with `"stone"`.
- **Pictures without a map:** `--test=shot_water` shows every water side by side in a few seconds.
- **Open.** Water cannot be entered or swum in, and nobody fishes or drinks from it; generated places and the maps made by
  hand have no modelled lakes yet; only looked at in software rendering.

## 21. Sewers

- **What makes a sewer.** An indoor map whose water has the look `sewage` (`"water_look"`, or the theme `sewer` of
  `data/dungen.json`): `MapView.is_sewer()`. `Ground` then keeps the edges of the water straight (masonry, only mud and
  the like still make a shore: `Ground.SOFT`) and closes the gap between a channel and the wall behind it with a ledge.
- **`scripts/world/ext/sewer.gd`** adds the rest: kerb stones and the sides of the channel, mist on the water, a stream
  out of every `sw_outlet` (into water, or onto mud once the water has fallen), drops that fall from the vault with a ring
  and a sound, groaning pipes, and daylight: a light with `"shaft": {"r", "h"}` on its prop follows the hour of the day and
  shows a beam (`shaders/light_shaft.gdshader`; `r` 0: only the light).
- **What swims there.** With the map key `"wake"` (a condition), or where a `tunnel_lurker` lives, a wake follows the
  player in the water: it keeps `KEEP` metres off, waits when the player waits, and goes under when the flashlight finds it or
  it comes nearer than `SHY`. It is only a picture and a sound; the creature itself is an actor that appears when the water
  has gone.
- **Under Eisenheim** (`tools/maps/eisenheim_sewer.py`, additions to the town in `data/map_adds/sewer.json`): three ways in
  (manhole in the square, outfall in the south wall, hatch in the workshop once it is unbolted from below), the drain
  warden Irmel Sasse, two sluices, and the quest `sew_high_water` with three endings. The level of the water is
  `num('sew_sluices')` (0 to 2); `patches` lay mud where it has gone and props with `"if"` appear on it. Whether what lived in
  the basin attacks or leaves depends on the outfall grate being open (`sew_grate_open`).
- **Generated sewers** (theme `sewer`: The Hollow Court, Lock Nine, Pompstation De Reus) get the same water; ribs of brick and
  pipe mouths are set along straight stretches of wall at every visit (`_masonry()`), they are not part of the level or
  of a save. Sludge and litter come with the level (`data/dungen.json` `litter`).
- **Pictures:** `tools/shot.sh out.png --map=eisenheim_sewer --at=20,23 --bright=0.5` lights a dark place evenly; `--wake=x,y,dx,dy`
  shows what swims at that place; `--site=lock_nine:1` enters the first level below a place.
- **Other towns:** five more have drains of their own, see section 35. **Open.** The player cannot wade. Nothing in the water can be attacked.

## 22. Weather

- **Data.** `data/weather.json` holds every kind with its picture, sound and rules (`DB.weather(kind)`, `DB.weathers()`): clear,
  overcast, fog, ash, rain, storm, snow, sandstorm, radstorm. Which kinds a place gets is the `"weather"` list of the map, else
  of its region, else of its biome; an entry that stands there twice comes up twice as often. A new kind falls every 150
  minutes of game time (`MapView._on_time`). `G.weather(kind)` sets one at once.
- **`scripts/world/ext/sky.gd`** draws and applies it. `kind_for()` turns a kind into what the place can have: rain and storm
  into snow where the biome has `"snow": true`, snow into rain elsewhere, a sandstorm into an overcast sky unless the map's
  list names it, anything into `clear` indoors. Weather that changes by itself fades over about five seconds; set by a script
  it is there at once.
- **In the air:** two full-screen sheets on the weather layer, `shaders/sky_fall.gdshader` (what falls: streaks or flakes in
  up to three depths) and `shaders/sky_veil.gdshader` (banks of fog, sand, haze; thinner around the player). Both are laid
  out in the world, not on the screen, take the light of the hour, and leave out the open room the player stands in
  (`shaders/sky.gdshaderinc`: `sky_inside`).
- **On the ground:** `wet` and `snow` (0..1) grow by the kind's `wet` and `snow` per minute and go down again (`DRY`, `DRY_SUN`,
  `MELT`). `G.state["sky"]` keeps them for the biome the player is in, with the minute they were true. Puddles stand by a noise
  field and by how well the ground holds water (`POOL`); `shaders/sky_wet.gdshader` and `sky_snow.gdshader` are single sheets
  over the whole map with a mask of one texel a tile (open sky, standing water, paved). In a biome with snow at least
  `"snow_lies"` of `data/biomes.json` (default 0.42) always lies, and everything outside gets a material that lets it lie on
  upper edges, twigs and roofs (`cap()`, `shaders/snow_cap.gdshaderinc`; the window of `ext/ambient.gd` includes it).
- **How snow looks** is written once, in `shaders/snow_ground.gdshaderinc` (drifts, depth, colour), and used by the sheet on the
  ground, the ice, the lake banks and the plants, so that a tuft stands in the same drift the ground shows. Its colour does not
  depend on how dark the picture below is; `sky.glare()` brightens the light of a snowy day a little.
- **A second picture with snow.** `assets/props/<id>_snow.png` has the same frame and anchor as `<id>.png`; `cap_prop()` mixes it in by
  the depth of the snow as soon as the file is there. Everything without one gets its snow from the shader alone.
  Made by `tools/art_boulders.py --snow` (rocks), `tools/art_world2d.py snow` (painted trees and shrubs), `tools/art_env_props.py --snow <ids>`
  (everything built there; `AOT_HD` = the `s` of its manifest entry), `tools/art_tripo_props.py <model> <id> --snow` (everything that
  comes from a 3D model: it finds the size and turn from the picture that is there), all with `tools/art_snow.py` (snow on any Blender model, by which
  way a face looks). Each refuses to save a picture that does not lie exactly over the first one. **A new object that stands outdoors
  in a snow biome needs one**: the shader alone cannot tell the top of a tent from its side. Lakes have `<id>_snow.webp` and `<id>_t_snow.webp` (`tools/art_lakes.py --snow`).
- **Whole houses** (`assets/roofs/t_*`, `tb_*`) hold their walls in the same picture: `<name>_top.png` (a quarter of the size, white = roof,
  outlines in `tools/art_snow_roofs.py`) says where snow may lie all over (`top_tex` in the shader). A new house needs an entry there.
- **Leafy trees in the snow:** the town and landmark builder (`B.first()` in `sites.gd`) puts a bare oak or birch wherever a list names a leafy one.
- **Winter plants** (`tree_spruce_black`, `tree_fir_wind`, `tree_fir_young`, `tree_snag`, `log_fallen`, `g_cattails` ...) come from the kit
  Rimewood, each with its picture in the snow. Those of the dense conifers are white all over; `BURIED` in `ext/sky.gd` names them, and
  the shader (`thin_k`) keeps only the snow that lies on top, so the needles show and more of it comes with every hour of snowfall.
  `"banks"` of `data/biomes.json` lists what grows at the water's edge (`Lakes.banks()`), on the walkable bank tiles of ponds.
- **Ice:** ponds, lakes and streams freeze where snow lies (`DB.water_ice(ice, snow)`, `frozen()` in `shaders/water.gdshaderinc`).
  It is a look only: nobody can walk on the ice.
- **Prints:** everybody who walks leaves footprints in snow and in wet soil, `PRINTS` of them in one MultiMesh. New snow and
  rain take them away; they are not saved.
- **Lightning** (`"bolts"`: shortest and longest pause in seconds): `strike(near)` lights the map through the
  CanvasModulate (`MapView.amb_col` is the light without it), the thunder follows by the distance, and a very near one
  comes down as a bolt into something tall in view, never within three steps of anybody. Setting `lightning` 0 (SOFT):
  one slow brightening, no flicker.
- **Rules, in the open only:** `sight` (how far people see, both sides), `noise` (how far a step carries), `haze` (points a shot loses
  per step beyond the first ones: `MapView.haze(a, b)`, `ctx.haze` of `Rules.hit_chance`), `dust` (section on survival). Under a roof
  none of them counts. The clock's tooltip shows the kind's `note`.
- **Sound:** `Audio.weather(id, dB)` is a loop of its own beside the ambience; `"sound"` names one for outside and one for under a roof
  (`tools/audio_amb.py`, thunder in `tools/audio_sfx.py`).
- **Pictures:** `tools/shot.sh out.png --weather=storm` shows the ground after hours of it (`--fresh=1`: only just begun),
  `--flash=0..1` holds the light of a flash, `--bolt=x,y[,height]` a bolt.
- **Open.** Snow lies only in biomes with snow. Nobody can walk on ice. Bolts are for show.
  The world map knows no weather.

## 23. What people do all day

- **Who does it.** The map extension `scripts/world/ext/daily.gd` moves people, `Actor.settle(kind, face, at, lift)` shows them:
  sitting on the ground (`fire`, `warm`, `doze`), on a bench or chair (`seat`, `lean`, `talk`) or lying (`lie`);
  `Actor.get_up()` ends it, and so does every step, hit or fight. The hex somebody stands on stays theirs.
- **A day of one's own:** `data/daily.json`, `{map: {actor: [[hour, what, x, y, more], ...]}}`; what holds until the next entry, the
  last one over midnight. `what` is one of `post`, `stand`, `stroll`, `seat`, `fire`, `sleep`, `lie`, `work`, `guard`, `inside` (the head of
  `daily.gd` explains each). `[8, "inside", doorX, doorY, x, y]`: walks to the door and is gone; until the next entry nobody sees, hits or wakes them
  (`c["inside"]`), and they come out of the same door again. `x, y` is any tile within the walls of a house the player cannot enter. `{condition: [...], "": [...]}` gives different days by what has happened. A placement can carry
  the same list as `"daily"`. `tools/validate_data.py --only daily` checks that hours rise, that a bench, bed or fire is
  where the entry says, and that nobody is sent into a wall.
- **Everybody else** who lives within `NEAR_FIRE` hexes of a campfire (raiders, travellers, `guest`s, everybody on a wilderness map
  with a camp) sits round it from seven in the evening and sleeps from ten to six. Of two or more sleepers one is awake
  (`_watch()`), another from two o'clock on. People with a `"night"` place (generated towns) lie in the bed there.
- **Places** round a fire are worked out once (`_lay_out()`): benches that stand near it, eight seats on the ground, up to seven
  sleeping places with the side to the flames, none across another.
- **Time.** Less than `JUMP` minutes at once: people walk to their next place. More (waiting, travelling, sleeping): they are
  there. The same for everybody more than `AWAY` tiles from the player, who would not be seen walking.
- **Asleep** (`c["asleep"]`): sees nothing, says nothing. Steps wake (`WAKE_K` of the range `ext/pathing.gd` gives a step), so
  sneaking past a camp works and running does not. Speaking to a sleeper wakes them (`spoken_to()`).
- **New people:** `"arrive": [x, y]` in a placement with an `"if"`: when the condition comes true while the player is there, they
  come in at that spot and walk to their place.
- **Small talk:** `data/smalltalk.json`, `{a, b, lines, fire?, hostile?, map?, weather?, from?, to?, if?, w?}`; `a` and `b` are an actor id,
  a template, a team or a kind (`folk`, `raider`, `soldier`, `trader`, `pilgrim`, `scholar`, `any`). Each is heard once a day.
  An entry with `"alone": true` is no conversation: any one of its lines is what somebody says who sits up by the fire (`night_line()`),
  in place of the usual `barks`. Whoever sleeps says nothing.
  A map with `"own_talk": true` knows only the lines with its own id under `map` (the Registry: nobody down there talks about the sky).
- **Rain at night:** whoever would lie in the open gets two metres of floor under a roof within 15 hexes (`_roof_bed`) and keeps it till the
  morning; without one it sleeps in the rain. `sky` is attached before `daily`, so the weather is known when people are placed.
- **Pictures:** `tools/art_sleep.py` writes one atlas `assets/fx/rest_<sprite>.webp` of cropped cells for each figure and its line in
  `assets/fx/rest.json` (`{"s", "poses": {name: [first cell, pictures, rows]}, "cells": [[x, y, w, h, left, top]]}`);
  `scripts/world/restsheet.gd` finds the cell for a pose, a direction and a picture. What the ground, the seat or the bars of a bunk hide is
  cut away in the picture, and the shadow where somebody touches the ground is part of it. A figure without them stays on its feet.
  The cloth is simulated over the body (`tools/bedding.py`): an army bag with hood and zip, a lined camp bag, a wool blanket on a
  straw tick, patchwork on a hide; which one a figure has is `--kind`. After a new figure sheet run the tool again (about ten minutes).
- **Poses:** on the ground `cross`, `fire`, `warm`, `back`, `doze`; on a bench or chair `seat`, `lean`, `talk`; lying `lie`, `side`, `up` (sitting up in
  it), `bed`, `bunk`; `left` is the empty bed on the ground, which stays there when its owner gets up (`Actor._bed_left()`, rolled up in the morning); on the way `down` and `drop`. `Actor.settle(kind, face, at, lift, quick)` slides the figure from where it stood
  through the pictures on the way to its place; then `_rest_tick()` changes between the pictures of the pose (breath, hands, head).
  `get_up(true)` goes the same way back, and the first step waits for it; a blow, a fight or free walking ends it at once.
- **Sorting:** benches, beds and bunks are sorted by the edge away from the camera (`MapView._sat_on()`), so whoever is on them is
  drawn over all of it. Beds carry people at `BED_LIFT`, bunks on the upper one at `BUNK_LIFT` (metres).
- **To see it:** `tools/shot.sh out.png --map=eisenheim --at=12,22 --hour=21 --day=4`; a camp at night:
  `--wild=iron_basin:5:hostile:raider_scav*3 --near=campfire:3,5 --peace=1 --hour=23 --day=4`.

## 24. Blood and oil

- `scripts/world/ext/blood.gd` listens to `combat.hit` and `combat.killed` (the result carries the weapon as `res["w"]` and the part that was hit
  as `res["part"]`). A stain is a dictionary (`cell`, `at` in metres, `rot`, `size`, `kind`, `grow`, `keep`, `born`); all stains of one kind in one
  12 x 12 piece of the map are one MultiMesh, so a battlefield costs a handful of draw calls. At most 420 at once, 170 in a save.
- **Kinds** (`data/blood.json`): colour, colour when dry, colour on snow, shine, glow, sparks. `sprites` wins over `tags`. How a weapon sprays
  stands under `weapons` (`spread`, `amount`, `around`).
- **Pictures:** `tools/art_blood.py` paints `assets/fx/blood.png` (8 x 4 cells: thickness, slope, and in alpha a field that says from which growth on
  a pixel is wet, so a pool can grow without frames). `--bodies` works out `assets/fx/bodies.json`: where the middle of a dead body lies for each
  figure and direction. **Run it again after new figure sheets**, or the pool lies at the feet.
- **Shader:** `shaders/blood.gdshader`; `INSTANCE_CUSTOM` = cell + 32 * kind, growth, wetness, snow under it. One material for all kinds.
- **No long frames in a fight:** a hit makes no new material, node or buffer. All drops in the air are one MultiMesh (`blood_air.gdshader`), all
  sparks another; pieces of ground for stains lie ready (`SPARE`); everything is drawn once, unseen, while the map fades in
  (`scripts/world/warmup.gd`, also for the footprints in snow and mud), so that the graphics driver has built its shaders before the first hit
  (the first bolt of a thunderstorm likewise, `ext/sky.gd _warm_bolt`). Before, every drop was nine drawing commands, 3000 for one hit.
- **Rule for every MultiMesh of the game: the number of drawn instances never changes.** Measured on the PC (RX 7900 XTX): every new value of
  `visible_instance_count` or `instance_count` that is drawn costs one frame of about 100 ms. Slots not in use get a transform of zeros
  (`_blank`); when a piece of ground has its 64 stains (`ROOMY`), a second one lies over it. Measure with `tests/hitch.gd` (docs/TESTING.md).
- **Setting:** `G.settings["blood"]` 0 / 1 / 2. Off hides what is there and adds nothing.
- **To see it:** `tools/shot.sh out.png --land=1001,1249:3 --hour=12 --day=4 --weather=snow --zoom=1.6 --hurt="raider_scav:3:9:dead;wolf:3:6:dead" --hold=14`.

## 25. The Registry (the end of the main quest)

- **The place:** `tools/maps/registry.py` writes `data/maps/registry.json` ("The Registry", 46 x 76): the landing inside the First Door, Cold Hall A
  (18 banks of 12 drawers, 216), the Voice Room with cabin 213, the clerks' gallery, the pressroom, the Ledger and the Session Hall. The way in is
  the First Door on the third level of E-2 once the three seals are set (`reg_open` in `data/dialogues/registry.json`). Spawns: `default` (First
  Door), `hall`, `chair`.
- **Pictures:** `tools/art_env_props_e.py` (`rg_drawers*`, `rg_drawer_open`, `rg_cabin*`, `rg_table`, `rg_chair*`, `rg_clerk`, `rg_ledger`, `rg_files`,
  `rg_press`, `door_office_*`), rendered at three times the logical size.
- **The hearing** is `a38_hearing` in `data/dialogues/a38_main.json`, opened at the empty chair. What was read or done in the other rooms gives
  arguments: the paper copy of the amendment (`reg_file_am`), the dead man's stamp (`reg_file_deaths`), the voice in cabin 213 (`reg_voice`), Brandt's
  drawer (`reg_brandt`).
- **The ushers:** waking the town (decisions 1, 2, 6) is against the Committee. It takes one of: the hearing won, the main fuse of the press pulled
  (`reg_press_dead`), the ushers stood down by the Registrar (`reg_ushers_down`), or both ushers dead. Otherwise they stand up and fight.
- **The decision:** `add_num('reg_end', k)` with 1 restoration, 2 free_settlements, 3 dictatorship, 4 mutant_dawn, 5 scientific_rule,
  6 green_return, 7 empire, 8 collapse (petition signed), 9 collapse (hall sold), then `quest_set('main_second_door', 90)` and the map is entered
  again at `chair`. The people of that decision stand in the hall because their map entries carry `"if": "num('reg_end') == k"`; after 1, 2, 6 and 8 the drawers stand
  open (`rg_drawers_woken*`) and the hall lights are on. The ending screen
  comes only when the player leaves through the First Door (`reg_leave`: stage 100 and `ending(..)`). The Echo's ending skips the hall.
- **To see it:** `tools/shot.sh out.png --map=registry --at=22,60 --day=40 --zoom=1.0`, with `--pre="add_num('reg_end',1)"` for the hall afterwards.
- **Test:** `t_registry` (107 checks): every room can be walked to, every argument, each of the four ways past the ushers, all nine decisions with
  their people and the way up to the ending. `t_playthrough` goes the whole way once.

## 26. The long road (paid work far from home)

Six jobs that pay in tokens and lead to strange places a long way off: `lr_well` (bring Hedwig Amsel to the glass village), `lr_train` (relieve a guard
that has waited sixty years under Heath Halt), `lr_cage` (hunt what rides the cage of the Zeche Morgenstern), `lr_stag` (the antlers of the White
Stag, or not), `lr_paper` (a bundle of newspapers from Druckhaus Merkur) and `lr_fruit` (Luise from Kelterhof wants to be brought away). Four are taken
in Kreuzweg, two at the Last Litre. Each can end two to four ways, with different pay.

- **Files:** `data/quests/longroad.json`, `data/dialogues/longroad.json`, `data/actors/longroad.json`, `data/items/longroad.json`,
  `data/map_adds/longroad.json` (who offers the work), `data/longroad.json` (who and what waits at the places), `scripts/world/ext/longroad.gd`.
- **Places that are generated when first visited** cannot be furnished by hand, so an entry says how far from the entrance (`near`, `mid`, `far`)
  or beside what (`by`) it belongs, on which level (`-1` = the deepest) and when (`if`, `gone`). It is put there once and saved with the map.
- **Guests** (`guest_join`, `guest_leave`, `guest`) walk with the party beside the two companions, keep out of a fight and cannot be sent home. When one
  dies the quest goes to the stage named under `guests`.
- **Ground of their own:** a location in `data/locations/world.json` may name a `"biome"` other than that of its region; Glasdorf has `glassfield`
  (sand fused to glass, `tools/art_biome_floors.py glass_ground`), Heath Halt `heath`. The painted world map shows it after `tools/art_worldmap.py`.
- **White animals:** `"pale": 0..1` in `data/actors` takes the brown out of a sheet (`shaders/pale.gdshader`), used by the White Stag.
- **Test:** `t_longroad` (20 scenarios, about 1,900 checks) plays every job through the real dialogue window along each way it can end.
- **To see it:** `tools/shot.sh out.png --site=heath_halt --level=last --who=lr_kranich:2,3 --day=4 --hour=12 --pre="quest_set('lr_train', 10)"`.

## 27. The city kit (big houses one can walk into)

Tristan's car parks, hospital, water tower, office towers and houses are .blend files with named layers. They come into the game as a *closed house* (one
picture, drawn as the roof of a zone like every building shell) and as *rooms*: a flat floor picture and single sorted pictures for walls, pillars, wrecks, beds.

- **Making the pictures:** `tools/art_kit.py <file.blend> <out> <jobs.json>` renders layers with the camera and the suns of all other props.
  `tools/kit.py <folder of raw pictures> [--only ids] [--ascii]` puts them into `assets/props/k_*`, `assets/roofs/k_*`, both manifests and `data/kit.json`.
  Ground plans and part boxes: `tools/data/kit_plans.json`. The gate of Halden is modelled by `tools/art_halden_gate.py`.
- **`data/kit.json`** (generated, do not edit): for every building `plan` (letters as in `data/buildings.json`), `flat`, `parts`, `inner`, `paved`, `base`
  and `blocks` = `[x, y, w, h, kind]`, kind 1 stops feet and eyes, kind 2 is cover to shoot over.
- **On a map:** `m.kit("k_mercy", x, y, id=..., name=...)` in `tools/maplib.py` lays one out with the origin of the model on tile (x, y) and returns its parts,
  so that a wreck or a shelf can be given a name, a container or a lock. The map needs `on_enter=["shells()"]`. Blocks go into the map's `"blocks"`.
- **In the engine:** `MapView.block_tile` (walls without a wall picture), `Buildings.shell(id)`, `ext/shells.gd` (props with `"shell": zone id` are
  seen only while that house is open). A manifest entry may carry `"edge"` (where the near faces really are) or `"base"` (lowest row every 24 px) for sorting.
- **Houses** are cut into the floor (flat), the back walls (`_hinten`, sorted, so that bushes behind the house stay behind it) and what stands in front of the room (`_front`).
- Towers and ruins are scenery: one block, no rooms. In `tools/kit.py` a tower has `line=(x0, x1, z)`, the near edge of the house behind its canopy (who stands
  under the canopy is drawn in front of the house), and `extra=[(x0, z0, x1, z1, letter)]` for the recess of the door and the posts.

## 28. Bastion Halden

The capital of the Iron Directorate is made by hand: `tools/maps/bastion_halden.py` (206 x 146 tiles) and `tools/maps/halden_under.py` (drains, intake basin,
laundry, Lower Ward, mine gallery, Count Room). `data/locations/world.json` names the map, `data/outland.json` lets the country around it grow.

- **People, talk, quests:** `data/actors/halden.json`, `data/dialogues/halden.json`, `data/quests/halden.json` (`hd_short` Short Measure, `hd_well` The Dry
  Well, `hd_lower` Lower Down, `hd_count` An Hour and a Half), `data/items/halden.json`, `data/loot/halden.json`. Flags begin with `hd_`.
- **What hangs together with the main story:** the Seal of the Census can be taken out of the machine in the Count Room (`hd_seal_stolen`; Colonel Brenner
  then has a start node `stolen`). Mara's quest `comp_mara` has its scene in the Lower Ward; `lower_ward_freed` is set by Mara or by Major Wieland.
- **The Count Room** cannot be walked to, only entered by `goto_map` (stairs, gallery grating), because its guards carry an `if`: from 5:00 to 6:30 they are upstairs.
- **Days:** the map script writes the town's block in `data/daily.json` (`maplib.daily`). At half past eleven people gather on the Square; who has no
  house sleeps between the wrecks in the Issue Hall.
- **Test:** `t_halden` (about 760 checks). One part alone: `HALDEN=kit|short|well|lower|mara|count|day`.
- **To see it:** `tools/shot.sh out.png --map=bastion_halden --at=184,68 --hour=12 --day=4`.

## 29. Small animals

`scripts/world/ext/critters.gd` (`G.mapview.ext["critters"]`) keeps the birds of an outdoor map. Nothing of it is saved and nobody fights it.

- **Pictures:** `assets/critters/<kind>.webp` with `manifest.json`, made by `tools/art_birds.py` from one Tripo crow
  (`/mnt/project-files/assets/tripo/52_kraehe.blend`, outside the repository). Eight directions, twenty columns: stand, walk, peck, fly, glide,
  land. The hooded crow, the pigeon and the gull are the same model in another size and colour. Wings are single feathers, there is no skeleton.
- **Who lives where:** `BIOMES`, `EAST` and `conf()`. Carrion crows in the west, hooded crows east of the Elbe, gulls on the coast and in the
  flooded west, pigeons where at least six people live and in the dead cities. None on glass, none in the Silent District.
  A map can say `"birds": false` or `"birds": {"gull": 1.0, "density": 1.5}`.
- **Flocks** are laid out over the whole map on entry (seed: map and day). A flock has nodes only while it is near the picture.
  `how` is `ground`, `seat` or `ring`. Seats come from `data/perches.json` (`tools/perches.py` reads them off the outlines of trees, lamps,
  poles, fences and wrecks; run it again when such a picture changes). A bird on a tree fades with the tree.
- **Going up:** `ALARM` (run, walk, sneak) times the shyness of the kind; a person who stands still may come much closer. Pigeons only step
  aside. `scare(hex, radius)` is called by the start of a fight, by every hit and by traps and explosions. A flock the player frightens is
  heard like a loud step (`LOUD` hexes), so walking into crows can give a sneaker away.
- **Carrion:** some time after something has died and nobody is near it, two to four crows come down beside it.
- **Night:** at 20:00 the ground empties, those in the trees stay. They call only by day.
- Automated runs have no chance birds (`ambient`, switched off in `scripts/main.gd`). Test: `t_critters`. Pictures:
  `tools/shot.sh out.png ... --birds=1`, or `--birds="crow:+3:-1:6:ground;..."` (offsets from the player), `--birdup=x:y`.

`scripts/world/ext/small.gd` (`G.mapview.ext["small"]`) keeps what runs about on the ground: hare, fox, cat, farm dog, hen, rat.

- **Pictures:** `tools/art_critters.py <folder with the models> [kinds]` makes one sheet for each from a standing Tripo model without a skeleton: eight
  directions, 24 columns (stand, walk, run, low, sit, lie). Legs are chains of joints with soft weights; where the joints are is in `KIND`. Look at a
  new pose with `--test` first (`/tmp/crit_test_<kind>.jpg`, half a minute).
- **Who lives where:** `plan()`. Hares and foxes by biome, away from people. Where at least six people live there are hens on open earth, cats and a dog or
  two, near somebody's door. Dead cities have shy cats. A map can say `"small": false` or
  `"small": {"hare": 3, "dog": 1, "hen": 2, "at": {"hen": [[x, y]]}}` (hens counted in flocks).
- **Rats** (`tools/art_rat.py` builds one from a few shapes) come out after dark round the houses of towns and ruins, and are about at any hour below
  ground where it drips (`_rats_below()`). One that has run to a wall is often gone.
- **What they do:** `_choose()` picks the next thing (graze, sit, lie, wander). Wild ones first stop and look, then bolt (`ALARM`, as with the birds);
  a hare runs in a zigzag. Hens step aside and go indoors at 20:00, a fox is about from 18:00 to 8:00 and leaves for good once it has run. The dog comes to
  look at a stranger, trots along for a while and barks at what is hostile within 15 tiles, whether you have seen it or not.
- A click on a dog, a cat or a hen strokes it (`click()`, `stroke()`): a line of text and a sound, no more.
- `scripts/world/ext/tiny.gd` (`ext["tiny"]`) draws without pictures: moths round lamps at night, bats at night and below ground, the backs of fish in clear
  ponds, lakes and harbours with a ring now and then. Picture option `--tiny=1` or `--tiny=bat`. A map can say `"tiny": false`.
- Not in automated runs (`ambient`). Test: `t_small`. Pictures: `--small=1` or `--small="hare:+3:-1:low:2;dog:-2:0:sit:1"` (kind, place, what it does, facing).

**Dying creatures.** The five dying columns of the Tripo creatures were drawn with the body sinking below its frame, so bears, boars and
lurkers were cut in half. `tools/art_tripo_chars.py ... --death` draws only these columns again, with the lowest point on the ground, and lets
the frame grow if the body does not fit. `"die_face"` in `assets/chars/manifest.json` says which way a beast falls when it looked another way:
from some sides an animal on its flank looks as if it stood.


## 30. The Meridian Quarter

The dead capital's avenue, made by hand: `tools/maps/meridian_quarter.py` (212 x 152 tiles, region berlin_hollows, danger 3). Everything tall stands on
the back side of the avenue with its front to it; what stands behind a tower of 120 m would never be seen. The car park Orbit is Deck Zero, the
salvagers' camp: only its ground floor can be entered. The towers Meridian, Vesper and Beacon and the two ruins are scenery.

- **People, talk, quests:** `data/{actors,dialogues,quests,items,loot}/meridian.json`. `mn_six` He Said Six, `mn_payday` Payday, `mn_visitor` Visitors Will Be Called. Flags begin with `mn_`.
- **Thirty-six Hollows keep office hours** (`DAYS` in the map script, written to `data/daily.json`): they come, sit, eat, queue at the cash van at
  five and go home. They are not hostile while nobody harms them.
- **Test:** `t_meridian`; one part alone: `MERIDIAN=kit|cards|six|six2|six3|sold|visitor|visitor2|day`.


## 31. The Sage Zoo

A town of the Rhine Republics whose people live inside the enclosures, because the bars keep the beasts out: `tools/maps/sage_zoo.py` (290 x 290 tiles), park
plan `tools/data/zoo_plan.json`, kit jobs `tools/data/zoo_jobs.py`. The ponds are the game's own water with the look `pond`.

- **`scripts/world/ext/zoo.gd`** is started by the map's effect `zoo()`. It rolls the gates shut at 20:00 and open at 5:00 (the lions' gate the other way
  round), rings the bell, lets the hounds onto the paths from 21:00 to 4:48, and keeps the Director: sick and lying until `zoo_bear_well`, then she walks
  her round and the hounds stay away. `zoo_bear_dead`: nothing keeps them away any more.
- **People, talk, quests:** `data/{actors,dialogues,quests,items,loot}/zoo.json`. `zoo_feeding` Feeding Time, `zoo_gates` Somebody Opens the Gate, `zoo_sign` Homo Sapiens, Wandering. Flags begin with `zoo_`.
- A beast walks a day of its own only if it has an entry in `data/daily.json` (`scripts/world/ext/daily.gd`).
- **Test:** `t_zoo`; one part alone: `ZOO=kit|sign|gates|hounds|tooth|theo|shot|day`.

**Cut pieces of a kit** (`tools/art_kit.py`): `"cap": 1` closes what a clip cuts open; it needs `"alone": 1`, or the closed face lies inside the
uncut original and comes out black. Two pieces in one place (a post at the corner of two fences) are reduced to one. A part that lies across others
gets a depth of its own with `zb={part: px}` in `tools/kit.py`.


## 32. Wrackhafen and the tide

A harbour town of the Drowned Coast, built from beached ships between two giants: `tools/maps/wrackhafen.py` (290 x 280 tiles, nothing grows around it, the sea is its
front edge), inside the ships `tools/maps/wrackhafen_in.py` (`wrackhafen_atlas`, `wrackhafen_oriole`), own pieces `tools/art_wrackhafen.py`, rope, planks, lamps and hulls.

- **The clock of the sea** is `scripts/systems/tide.gd`: one tide takes 745 minutes, so low water comes about 50 minutes later every day. Conditions, also in
  talks and on maps without water: `sea()` (height in metres), `ebb()` (one can go out), `flood()` (it is coming in), `tide_at('high')`. Effects: `tide('wait')`,
  `tide('high')`, `tide('bell')`, `tide('sail')` (the Marlin floats), `tide('table')`.
- **On the map** it is `scripts/world/ext/tide.gd`, for every map with the key `tide`: `rows` (one letter a tile, the height of the bed; `~` is always dry) and
  `decks` (planks and jetties: the water goes under them). What is deeper than 0.42 m is blocked and opens again as the water falls. Hulls stand in the
  water up to where it reaches (`shaders/tide_hull.gdshader`), the water itself is one sheet (`shaders/tide.gdshader`).
- A prop with `"float": metres` rides on the water and lies on the mud without it; one with `"dry": true` is never drawn wet.
- People with `"ebb": {"at", "home", "door"}` go out to the flats at low water and come back in time; at night they are behind the door. Beasts whose
  template says `"under": true` cannot be seen, and see nobody, while it is deep where they lie.
- Whoever is caught by the water is carried ashore and pays for it in hit points. Ladders on four wrecks (`tide('wait')`) let one sit it out. The bell rings when the water turns.
- **People, talk, quests:** `data/{actors,dialogues,quests,items,loot}/wrackhafen.json`. `wh_high_water` High Water, `wh_salvage` Salvage Rights, `wh_ferry` The Ferry
  Leaves at Nine, `wh_lurkers` Something Under the Tug. Flags begin with `wh_`.
- No plants grow beyond an edge of the map that is sea (`flora.gd`, `_at_sea()`), and none through planks. Props without `prop` but with `"size"` and `"solid"` are
  invisible walls, for hulls whose picture is only one piece.
- **Lit windows** (`scripts/world/ext/lit.gd`): a prop or a zone with a roof and the key `"lit": {"from", "to", "morning", "if", "e"}` shows a second picture with only the
  light of its panes at night. It is rendered by `tools/art_kit.py` (job key `glow`, by name of the material) and put in with `tools/kit_glow.py`; the manifest entry then has
  `"glow"`, the strips with light in them. Everything from a `.blend` file whose panes have a material of their own can have it.
- **Test:** `t_wrackhafen`; one part alone: `WH=kit|tide|water|marlin|ferry|lurkers|day`. Where one can walk at which height of the sea: `tools/maps/wrackhafen.py --flood`.

## 33. Gruenwehr, the hedge and the view down

A town of the Roots in the Black Forest, on three maps: the forest floor `tools/maps/gruenwehr.py` (188 x 176), the inside of the Great Fir `tools/maps/gruenwehr_fir.py`
(64 x 40: Root Hall, seed vault, Station 1) and the decks between the firs `tools/maps/gruenwehr_up.py` (108 x 104, "the Crowns"). Own pieces: `tools/art_gruenwehr.py`
(it uses the materials and helpers of `tools/art_wrackhafen.py`), put in with `tools/kit.py`.

- **The hedge that moves:** `scripts/systems/wehr.gd` is its clock, a new morning every day at five and three ways in turn. Conditions, also in talks and on other maps:
  `wehr_way()` (0, 1 or 2), `wehr_left()` (hours until five), `wehr_cut()` (somebody has cut it open today). Effect: `wehr('cut', '<gate>')`.
  On the map it is `scripts/world/ext/wehr.gd`, for every map with the key `wehr`: gates with `days`, `props` (the thicket), `rects` (what it blocks) and `caps` (foxfire
  that marks an open gap at night). It never closes on somebody who stands in it, and from every chamber one gets out within three days (`t_gruenwehr`, part `hedge`).
- **Looking down from a height:** `scripts/world/ext/height.gd`, for every map with the key `height`. The floor of the forest far below with its
  trees, two banks of mist that drift, and the trunks that go down into it. The picture has no perspective, so nothing moves against the decks with the camera: what is
  deep simply lies further down. Nothing of it can be walked on; the edges of the decks are blocked.
- **Pictures that fade:** a piece in `tools/kit.py` with `fade=(from, to)` in metres loses itself upwards (trunks above the camera) or downwards (trunks below a deck).
- **Foxfire windows:** `tools/kit_glow.py --fox` tints the light of the panes green; nobody up there burns a flame.
- A fire spec with `"dense"` smokes thick and white (`scripts/world/ext/fire.gd`), for the charcoal clamp.
- A bench with `"view": true` may stand alone: the view is the point (`tools/placement.py`).
- **People, talk, quests:** `data/{actors,dialogues,quests,items,loot}/gruenwehr.json`. `gw_load` What the Forest Asks, `gw_jar` Sixty-One Jars, `gw_three` Three Went In,
  `gw_burner` Nine Days Awake. Flags begin with `gw_`.
- **Test:** `t_gruenwehr`; one part alone: `GW=kit|hedge|load|jar|three|burner|day`. `t_pathing` opens all gaps of a hedge at once.

## 34. Drijfmarkt, the town that moves

A town of houseboats in the Sunken Lowlands, one map: `tools/maps/drijfmarkt.py` (256 x 236). Four kinds of boat from `tools/boat_blend.py` (it cuts a boat below its water
line, sorts its parts into layers and writes `tools/data/boats.json`: which tile is what), the rest from `tools/art_drijfmarkt.py`, all put in with `tools/kit.py`.

- **The calendar:** `scripts/systems/drift.gd`. A place in `data/locations` with `"moorings": [[x, y], ..]` and `"stay": days` lies at one of them after the other and casts
  off at four in the morning. Worked out from the clock alone; saves hold nothing of it. It writes the coordinates into `DB.locations`, so the map on the wall, the traders
  and the quests follow by themselves. Conditions, also on other maps: `drift_at()` (0 mill, 1 ribs, 2 steeple), `drift_next()`, `drift_days()`, `drift_count()`.
- **Afloat:** `scripts/world/ext/afloat.gd`, for every map with the key `afloat`: pontoons, their barrels, and everything seen again in the water (`shaders/mirror.gdshader`
  turns a picture over along its foot line; `mirror_glow` does the lamps). A prop says `"mirror": true` (it stands on the deck) or `0` (it lies in the water). Where a picture meets the
  water is measured by `tools/kit.py`: `water` in the manifest, one value exactly at every 24th px. `"when": "<condition>"` shows a picture only while it holds and is asked
  again when the town moves; that is how the shore changes while one stands there. `afloat.lady` is the catfish under the boards.
- **Still water:** `"still"` in the key `tide` (`scripts/world/ext/tide.gd`): the sea of Wrackhafen without the ebb.
- **Zones with `"if"`** are left out when the map is built (a boat that has gone).
- **Cots:** a prop with `"cot": [x, y, height, feet]` is a bed somewhere else than on its own tile, and above the floor (`scripts/world/ext/daily.gd`, `actor.settle`).
- **People, talk, quests:** `data/{actors,dialogues,quests,items,loot}/drijfmarkt.json`. `dm_lantern` Two Hundred and One, `dm_weight` Fair Weight,
  `dm_old_lady` Nine Years of Bait, `dm_letter` One Day Late. Flags begin with `dm_`.
- **Test:** `t_drijfmarkt`; one part alone: `DM=kit|drift|lantern|weight|lady|letter|day`.

## 35. The drains under five towns

Dreistrom, Hradek, Salzthron, Dijkfort Zeven and Kingsyard are generated towns with a hand-made map under them. Each has its own look, its own people and one quest with three or four ends.

- **The way down** (`scripts/systems/undertown.gd`, `data/undertown.json`): one line per town: `map`, `spawn`, and name, description and hint of the cover. The streets above are generated and may
  lie in a save since long before there was anything under them, so the cover is put into the finished map when somebody walks in: on a paved tile in the open, the nearest to the middle of the town,
  always the same one. It gives the town the spawn `under`; the map below leads back to `map:s_<location>:under`. A new town needs a map, a line here, and nothing else.
- **The maps** (`tools/maps/drains_<name>.py`, shared parts in `tools/maps/drains.py`): `drain()` makes the map with `"sewer": true`, which gives it everything of section 21 (mist, drops, kerbs),
  `masonry()` ribs and pipe mouths along brick channels, `dirt()` litter. What is in the channel is a look of `data/water.json`: `sewage`, `lager` (Hradek), `brine`, `sump`, `oil`.
- **`"drowns": true`** in a map with `patches`: the map is meant to be shut off when the patches come (the sluice in Dijkfort Zeven). Reachability is then checked without them.
- **Sounds from a place** (`scripts/world/ext/voices.gd`, map key `"voices"`): a choir behind a wall, a treadwheel, a pump, clicking in a firebox. Loudness falls with the distance, a wall takes a few
  decibels more, and a condition switches the voice off. Works on every map.
- **Pieces:** `tools/art_drains.py` (tuns, casks, treadwheel, beam pump, flush gate, the engine, the bricked-up door, the wedding cake and so on) through `tools/kit.py`.
  The salt people of Salzthron are made by `tools/art_salt_people.py` out of the figures of the game: colour away, folds kept, crystals and icicles of salt added.
- **Figures that stand elsewhere the next time:** in Salzthron `sa_in` counts the visits (`on_enter`), and a few of the salt people have `int(num('sa_in')) % 3 != k` as their condition.
  (`num()` can be a float after `add_num` or a save: always `int()` before `%`.)
- **After a decision** the scene is shown by entering the map again (`goto_map` to the same map): people, props and floors with an `"if"` are then built anew.
- **Quests:** `du_votes` Fourteen to Thirteen, `hr_sixth` The Sixth Verse, `sa_count` Three Hundred and Twelve, `wc_steps` Forty Steps a Minute, `ap_ninety` Ninety-Nine. Data in
  `data/{actors,dialogues,quests,items,loot}/drains_<name>.json`.
- **Test:** `t_drains`; one part alone: `DR=kit|dreistrom|hradek|salzthron|dijkfort|kingsyard`.

## 36. Beaches, wrecks and the tanker

Wherever the land on the world map meets the sea one can walk down to the water: a click on the sea leads to the shore and, on arrival, straight on to the beach; standing by the sea, the button
LOOK AROUND HERE says WALK THE BEACH (`worldmap.gd: walk_beach()`).

- **`scripts/systems/shore.gd`** builds a beach of 224 x 176 m in about a quarter of a second. `near(pos)` says whether a point is a shore and on which side the sea lies; a stretch of coast of 22 map units is
  one beach, always the same one (seed = its id, `shore_<x>_<y>_<side>`). Six are remembered, older ones are forgotten and built again. A beach is made in its own coordinates, `u` along the water and `v` from
  the land to the sea, and turned to its side by `t()`. The country behind the dunes comes from `outland.gd`.
- **Scenes:** one every forty metres, at least two of them ships: wrecks, a launch, beach chairs, bathing huts, a lifeguard tower, a pier, lost containers, a whale, sea mines, a pillbox, a pleasure boat, graves,
  a camp of beachcombers, a hermit. Ships with names and logs, names of beaches and the weights of the scenes are in `data/shores.json`.
- **The sea:** the bed goes into `def["tide"]` (section 32). `"surf": 1.0` gives breakers (`shaders/tide.gdshader`); `tide.line` holds the edge of the highest tide, so that they run along the shore and not
  along lines of equal depth. In a storm they are higher. Sound: `assets/audio/amb/sea.ogg`.
- **Inside a wreck:** `data/maps/wreck_{sloop,trawler,tug}.json` (by `tools/maps/shore_in.py`) are patterns (`meta.pattern`) with `@SHIP`, `@LOG` and the exit `map:@OUT`. `ensure_inside()` makes
  `<beach>_in<n>` out of them when somebody climbs in; `"odds"` on a prop or an actor throws the dice then.
- **Three places** with `"gen": "shore"` in `data/sites.json`: **Red Sand Light** (quest `sh_ships`, the lamp keeper LT-3 in `red_light_in`), **Strand Seven** (`sh_six`, the lifeguard) and **the Blackwater**
  (`bw_nine`, a tanker of 238 m with sixty people in it who believe they are at sea; `blackwater_in`). `bp_bottles`: letters in bottles on six of ten beaches, seven in all, from the keeper of Platform Nordstern.
- **`scripts/world/ext/beacon.gd`**: a prop with `"beacon"` is a lamp that goes round: two beams over the ground and through the air, by night, with a condition, and red between two directions.
- **Effects:** `shore('gone')` takes away the prop one has just used, `shore('boom')` is a sea mine (14 to 26 points, never the last one).
- **Hulls and pieces:** `tools/art_beach.py` (dune fence, chairs, huts, lighthouse, pier and so on) and the plans `wf_*` in `tools/data/kit_plans.json`, both through `tools/kit.py`.
- **Pictures:** `tools/shot.sh out.png --shore=<x>,<y>` (world map coordinates). **Test:** `t_shore`; one part alone: `SH=near|build|world|inside|bottles|six|ships|nine|mine`.

Two rules that came out of this:

- **Sixteen lights:** in the Compatibility renderer a canvas item takes at most 16 lights and ignores the rest. A floor in one piece therefore stayed dark in rooms with many lamps. `_build_floor()` lays it in
  squares when a map is large or has more than 14 lamps.
- **Open kit houses:** what stands in the room must not be painted on the floor picture (`*_offen`), or people stand on top of it. `tools/kit_floor.py` takes posts out of the floors of alder, aspen, dune and
  solis; they stay in the `*_front` picture. Run it after `tools/kit.py` for these four. The back walls (`*_hinten`) are sorted 14 px further back than their foot, so that a bed against the wall is in front of them.

## 37. Talsperre Kaltwasser

Three hand-made maps: the crest and the lake (`talsperre_kaltwasser`, 216 x 116), the foot of the wall with the power house and the hamlet (`kaltwasser_foot`, 150 x 104; it lies under the crest at x + 24, y + 64)
and the inside (`kaltwasser_wall`: control room, two galleries, gate chambers, turbine hall). Generators: `tools/maps/talsperre.py`, `talsperre_fuss.py`, `talsperre_wand.py`. The cable car and the stairs join them.

- **`scripts/world/ext/dam.gd`**, map key `"dam"`: the wall seen downwards from its crest (`face`, `deep`) or upwards from its foot, falling water (`falls`), white water (`foam`), its cloud (`spray`), cables in the
  air (`ropes`), turning crowns of machines (`rotors`), something that rings now and then (`bell`). The head of the file explains every key. With `deep` the front edges of the map end in the air:
  below lie a wood, a river, roofs and two layers of mist. `ext/flora.gd` then draws no land there; `bare` are strips of ground that the wall is drawn over (no plants, no snow).
- **Numbers with conditions:** `[["<condition>", number], .., number]` in `dam` and in `tide.still`. The first condition that holds decides, when the map is entered. So one map shows the full lake and the empty one.
- **`tide.steep`**: the edge of the lake is masonry; its soft average would let the water run over the wall. Still water takes the snow off (`sky.no_snow()`), also where it has just been let down.
  A prop with `"no_snow": true` has none on it. Houses whose picture holds the walls too need a `_top.png` for the snow (`tools/art_snow_roofs.py`).
- **`border_gap`** with `border_force`: rock along the rear edges of a map that does not grow, with a gap for the wall (`outland.gd: _rock_only()`).
- **`lit.tint`**: panes in another colour than their picture (`shaders/lit_tint.gdshader`).
- **States** (flags): `kw_truth` (the lake let down, the lamps out), `kw_fixed` (the fourth gate mended in secret), `kw_ruhl` (the Directorate holds the wall), `kw_drowned` (all gates open, the hamlet gone).
- **Quests:** `kw_four` with the four endings 100, 110, 120, 130, `kw_pledge`, `kw_bell` (dye at a gate tower, then the troughs in the lower gallery), `kw_grete`. Data: `data/{actors,dialogues,quests,items,loot}/kaltwasser.json`.
  An option that leaves the map (`goto_map`) carries the effect itself; on a node it would run before anybody has read the text.
- **Models:** `tools/art_talsperre.py` and `art_talsperre_b.py` (own work, no Tripo), rendered by `tools/art_kit.py`, brought in by `tools/kit.py` and `tools/kit_glow.py`. `rocky()` is broken rock that repeats every
  12 m. The wall pieces are 12 m wide and fade out in the haze.
- **Sound:** loops `weir` and `turbines` (`tools/audio_amb.py`). **Test:** `t_kaltwasser`; one part alone: `KW=reach|water|truth|mend|iron|flood|pledge|bell|grete`.

## 38. Furniture stands where somebody would use it

A rule for everything that is built, indoors and outdoors: a chair stands at a table and looks at it, a desk has a chair, nothing stands in front of a cupboard, a bench has a table, a fire, a wall or a
view, no boulder lies on a road, a camp has a layout. Three places keep it:

- **What the pictures do** (`scripts/systems/facing.gd`, data `data/facing.json`): chairs have four pictures (`chair`, `chair_r`, `chair_back`, `chair_r_back`) and turn to the nearest table, desk, stove or
  counter; they are also pushed towards it a little (`seat_push`), and whoever sits there is pushed with them. `_seats`, `_tables`, `_focus`, `_benches`, `_desks` and `_fronts` in the file say what is what.
  A chair that belongs elsewhere says so with `"face"`; a bench with a view has `"view": true`; `"lint": false` means placed like this on purpose.
- **Generated places** (`scripts/systems/furnish.gd`, called by `sites.gd` and `dungen.gd` after `Placement.tidy`): frees the fronts of cupboards, moves lost chairs and benches, gives desks a chair. Where people
  stand by day or go at night stays free. If a move closes a way, it is found by halving and taken back. The same place comes out the same way every time. Places that are already in a saved game keep what
  they have; only their chairs turn.
- **The check** (`tools/placement.py [maps]`, `--dir` for dumped places, `--rule`): rules `chair_lost`, `bench_lost`, `front_blocked`, `desk_bare`, `rock_on_road` besides the older ones. All hand-made maps pass it.
- In map scripts: `m.seats((x, y), ...)` sets chairs; `m.tidy()` also takes scattered boulders off the roads.
- **Thick walls are closed on top:** a wall two tiles thick is drawn by four wall tiles, and what lies between them was open. `assets/walls/<material>_cap_full|low.png` (made by `cap()` in `tools/art_env_walls.py`) lies
  on it, as a child of the front wall tile, so that it goes thin and low with it (`_wall_caps` and `_cap_low` in `map_view.gd`). Snow lies on it as on a roof.
- **Snow on roofs** melts in uneven patches (`snow_patch` in `shaders/snow_cap.gdshaderinc`), not in a pattern.
- **Sound as a voice:** an entry in `"voices"` with `"amb": "<loop>"` plays an ambient loop from a place (the weir on the crest of the dam).
- **Tests:** `t_placement` (the rules and a room that furnishes itself), `t_buildings`, `t_sites`.

## 39. Platform Nordstern, the rig that leans and burns

Five hand-made maps: the flats with the rig over them (`platform_nordstern`, 216 x 156, tidal), its deck (`nordstern_top`, 116 x 100), the machine deck with the moon pool (`nordstern_machine`), the living
quarters (`nordstern_quarters`) and the three legs one can enter (`nordstern_legs`). Generators: `tools/maps/nordstern.py`, `nordstern_top.py`, `nordstern_in.py`. Two ways on: across the flats and up a leg at
low water, or for pay with Focko Tammen's boat from Wrackhafen, at any tide, up to the lifeboat deck.

- **`scripts/world/ext/rig.gd`**, map keys `"rig"` and `"lean"`: the rig as one picture over everybody's head that fades where the player stands under it, its sides and legs under its own deck, the real
  flats seen from above (`below`: sand and water of the other map at this minute), the flame, what hangs on a rope, the moon pool. The head of the file explains every key. The pictures
  (`assets/rig/`) are cut into squares by `tools/rig_cut.py`; `tools/rig_build.py` puts the rig together from its parts, the crane and the helicopter.
- **The tide** (`tide.gd`, `ext/tide.gd`): low water by day falls into other hours every day. Whoever is out on the flats when it turns is warned (`tide.warn`) and cut off. `t_pathing` enters tidal maps at low water.
- **Script functions:** `arrive("<actor id>")` brings somebody in whose `"if"` has just come true (`spawn` would make a second person that nobody can remove); `landed("<location>")` sets where the player is on
  the world map after being taken to another place.
- **Watch robots** (`ns_unit`, `ns_unit2`, team `ns_units`): they let pass whoever carries one of the eleven tags (`ns_tags11`).
- **States** (flags): `ns_dark` (the flame is out), `ns_low` (turned down), `ns_cleared` (the legs are empty), `ns_salv` and `ns_eleven_done`, `ns_ruta_gone`, `ns_burnt`. Quests `ns_flare`, `ns_eleven`, `ns_fourth`. Data:
  `data/{actors,dialogues,quests,items,loot}/nordstern.json`; what Wrackhafen says about it is in its own files (nodes `ns_*`).
- **Inside:** every room was furnished for one reason that one can see at a glance, and looked at as a whole. The steel walls are the materials `hull` (wet and rusty up to the high-water mark) and `hulldry`
  (`tools/art_env_walls.py`). Maps with `"cutaway": "all"` keep the back walls of the player's own room at full height; a wall is only cut low where it covers floor one wants to see (`MapView._find_rooms`, `_in_the_way`).
  What hangs on such a wall (pipes, weed, scratches) has the prop key `"hang": "n" | "w"` and disappears while that wall is low.
- **Models:** `tools/art_nordstern.py`, `art_nordstern_b.py` and `art_nordstern_c.py` (own work); crane and helicopter come from the kits. **Sound:** loop `flare` (`tools/audio_amb.py`), a voice of the deck.
- **Test:** `t_nordstern`; one part alone: `NS=reach|tide|clock|burn|out|dark|clear|eleven|fourth|boat`.

## 40. Four-legged creatures posed by hand

Most creatures came with one clip, a walk. Their other movements used to be that walk, frozen and tilted, so they stood on the tips of their claws in the middle of a step. `tools/pose_beast.py` poses them instead:
a movement is a function of time that says where the body is, how back, neck, head, jaw and tail bend and where each foot stands; the legs follow from the feet, so a foot on the ground stays there, flat.
`KIND` names the bones of a model, `MOVES` its movements (`idle listen walk run attack hit die`). Near the ground `_settle()` turns the foot until the sole lies flat and then bends every toe by itself until it touches
(`"plant"` in `KIND`: how the heel stands and how far the toes spread). `contact()` in `tools/art_tripo_chars.py` adds a soft dark shadow where hands, feet or a lying body touch the ground. `_clean()` repairs skins whose claws also hang on a bone at the other end of the animal.

    python tools/art_tripo_chars.py <glb> tp_lurker 1.105 --frame 192 --pose lurker       # the whole sheet, 38 columns (--part 0/3 .. 2/3 side by side, then --join 3)

`--cols 4-11` with `--part` and `--join` draws only those columns again (the parts of the last whole run must still lie in `/tmp`). The manifest key `"stride"` says how many metres one round of the legs covers, walking and
running: `actor.gd` lets the legs keep time with the ground, so that no foot slides, and lets the animal stroll at a pace that suits it (`stroll()`).

The sheet has the blocks `run` (26-31, shown from 4 tiles a second on) and `listen` (32-37, manifest key `"listen"`): now and then, outside a fight, the animal raises its head and turns it (`actor.gd`, `_ear`).
`tools/film.sh out.mp4 <seconds> <sprite> "<steps>" [options of shot.sh]` films figures in the game; the steps are explained in `tests/shot.gd`, `_film`.

Hound, rat, boar, bear, Brass, the slag beetle and the Foreman are posed the same way, each with its own gait. What a new kind needs:

- `quad(crouch, step, duty, lift, stride, ...)` makes the movements of a four-legged animal from a few numbers: how low it stands, how far front and hind feet reach, which part of a round a foot is on the ground,
  how high it is lifted. `stride` goes into the manifest as well. `knee=dict(...)` bends a knee that came out straight; `drag` lets a long tail lie on the floor.
- A model that stands on the tips of its claws gets `plant` (`heel`, `toe` for front and hind feet, in degrees). Find them with the model alone on a plain floor, from the side, before drawing a sheet.
- A model whose skeleton is no use gets a new one: `build=dict(face, below, parts, hang, girth, slabs, rigid)` lists bones by their two ends, and `Rig._build()` gives every vertex to the nearest of them (`parts`: only bones of that limb
  may have it, `hang`: what the bone hangs from, `girth`: how thick a limb is, `slabs`: a whole slice of the body for one bone, `rigid`: metal, each vertex one bone). The beetle's six legs and the Foreman's crane arm are made this way.
- A frame is at most 215 px wide at double resolution (WebP ends at 16383 px); the Foreman needs 384 and is therefore drawn at single resolution.
- **Look at it in the game in all eight directions, standing and walking, on a plain light floor, enlarged,** before anything is shown to anybody: a sheet hides a foot that slides.

## 41. Backpacks

A backpack is an item with `"pack": {"mods": {...}}` (`data/items/backpacks.json`), worn in the slot `eq.back`. `G.slot_for`
answers `back` for it and `Rules.sources` adds its mods while it is worn; packs inside the pack add nothing. `mods.carry`
is required (the validator checks it), other mods are allowed (`sequence`, `skill_stealth`). Packs have no condition, no uid
and no affixes, so equal ones stack. Their `type` is `armor`: who buys armour buys them, and the list shows them under ARMOUR.

| Pack | Carry | Also | kg | Value |
|---|---|---|---|---|
| `pack_road`, `pack_pouch` (the start) | +5 | | 0.9 / 0.5 | 20 |
| `pack_satchel` School Satchel | +10 | | 1.2 | 45 |
| `pack_day` Canvas Day Pack | +15 | | 1.3 | 110 |
| `pack_courier` Post Runner's Pack | +20 | Initiative +1 | 1.1 | 340 |
| `pack_army` Conscript's Rucksack | +25 | | 2.6 | 360 |
| `pack_porter` Porter's Frame | +40 | Initiative -2, Stealth -15 | 5.5 | 780 |
| `pack_expedition` Expedition Pack | +45 | Stealth -5 | 2.9 | 1900 |

They add up with the armour that carries (Scavenger's Vest +15 up to Bollwerk Assault Frame +70) and stay below the powered
frames. `G.start_pack` gives the player what the figure shows: the man his road pack, the woman her belt pouch, once in a
game (`player.pack0`), also to saves from before. The figure itself does not change with the pack.
Loot: `pool_packs` (lockers, crates, dead civilians, caches), `pool_packs_mil`, `pool_packs_trade` (shops) in
`data/loot/backpacks.json`; the general stores in Kreuzweg, Halden and at the Last Litre always have one. Icons:
`tools/art_backpacks.py`, in the look of the pack on the man's back. Test: `tests/t_backpacks.gd`.

**Too much load:** `Rules.load_pace` slows the player on foot (`pathing.gd`, `pace()`): 75% of the speed just above the limit, down
to 45% from half as much again. Not in a fight, where steps cost the same action points. On the world map it is 60% (`Travel.walk_kmh`).

## 42. Lurkers by the water, the rig's deck, the way round a bay

- **Lurkers outside Nordstern** (`scripts/world/ext/lurk.gd`, extension `lurk`). At night, outdoors, a den at the water's edge
  sends one to three lurkers ashore. A place without orders rolls for a den by its biome (`CHANCE`: none in snow and mountains) and never
  gets one where eight or more people live or on a map named in `OWN`; the den lies far from people. Orders go into the map's JSON:
  `"lurkers": false`, `{"tpl": "lake_lurker", "n": 2}` or `[{"at": [x, y], "n": 1, "tpl": ".."}]` (in a map script: `m.meta["lurkers"]`).
  The breeds are in `data/actors/lurkers.json`: lake, bog, canal and cellar. By day a den shows only old bones and prints.
  The cellar lurker lives in flooded rooms of generated bunkers, sewers and metros at any hour (`DunGen._lurkers`). On beaches they come
  out of the sea. They hear, they do not see: who stands still or sneaks is passed by. Tests switch the dens off (`ambient`); `t_lurk`
  switches them on. Pictures: `tools/shot.sh out.png --wild=black_forest:502 --hour=23 --lamp=1 --lurk=5:0:up`.
- **Deck of the rig.** The floor `deck_steel` comes from `tools/art_deck_floor.py`. New floors are appended to the end of maplib's list,
  because the letters in every map's JSON count from its start. Painted lanes, bays and KEEP CLEAR fields are flat pieces
  (`np_lane`, `np_bay_a..f`, `np_keep`, `np_cross`). The fire stair (`np_fire`) leads to a door on each floor of the quarters.
- **Two big pictures over the same footprint**: pictures are cut into strips of 24 px with a depth of their own, so the upper one needs `"zb"` of
  13 or more, otherwise the two show through each other in stripes (derrick and crane on the rig: 14).
- **The way round a bay** (`Travel.route(img, a, b)`): a search over cells of 5 px on the world map's picture, corners pulled tight. It gives `[b]`
  when the straight line is dry and `[]` when there is no way by land. `Travel.length(from, way)` counts the whole way.
- **Gifts.** A weapon with `"gift": true` belongs to a quest: the rare weapons' generator leaves it alone, so it never turns up in a crate.

## 43. Hidden lairs, and a market in a car park
- **Lairs of bosses are on no map.** A location has `"hidden": true` (found only through an event, as The Fallen Star) or `"hidden": "near"`:
  `Travel.discover_along` finds it from 0.6 of the usual sight, and from 1.6 of it once a rumour has told of the place (`state.world.heard`).
  `G.rumour()` and travellers never mark such a place; the text of the rumour names a direction from a known town. The key `"sign"` holds one
  sentence with `{way}`: it is said once, when the route passes within `SIGN_KM` (42 km) of the place. Known places of old saves stay known.
  `t_travel` checks that every boss with a `loc` has a hidden one with a sign, so a new lair needs both keys.
- **The Issue Hall of Bastion Halden** (`tools/maps/bastion_halden.py`, pieces `hd_*` from `tools/art_halden_market.py`): eight stalls in one row along one
  aisle, the goods in the empty bay behind each, counter, queue and scale at the head of the aisle, benches in front of what one waits for,
  carts in bays, bunks in the bays nobody parks in. The wrecks keep their bays. A new square is planned the same way: first the ways people
  walk, then what faces them, then what belongs behind it. Nothing is strewn.
- **Sixteen lights** is the most one picture takes under GL Compatibility, and the floor of a kit building is one picture. Count the lamps
  outside that reach into it, the fires and the player's lamp, or the last ones stay dark without a word.
- `"face"` of a seat is `"-y"`, `"+y"`, `"-x"` or `"+x"`, not a number.
- `tools/shot.sh`: `--cam=@<actor or template>[:metres up]`, `--who=<template>`, and `--peace=1` now also keeps bosses from speaking up.
- **Saves from before a place was rebuilt** (`MapView._out_of_pocket`, only for the spawn `_saved`): when the saved tile lies in a solid block now, or in a
  gap of at most `POCKET` tiles without a door, an exit or a spawn, the player wakes on the nearest free tile of the map proper. `t_halden` (part `saves`)
  tries every tile in and round the Issue Hall; a place that is rebuilt needs the same check.

## 44. Edges that show: wall tops, stall roofs, blankets

- The cap of a wall two tiles long runs from tile centre to tile centre (`tools/art_env_walls.py`, `CAPM`), with a soft edge at both ends. It used to end at the edge of the tile, and every second joint showed a step.
- A thin thing that hangs (a blanket on a line) is sorted by its thin side: `tools/kit.py` gives every piece with `blanket` in its name a footprint of .1 m, or a bed behind it is cut in two.
- Goods on a stall end below the canvas; nothing is painted through the roof (`tools/art_halden_market.py`).

## 45. Sellers

People who sell stand behind something and do something. Nobody stands stiffly beside a stall any more; this holds for every place that is built from now on.

- **Stalls.** A stall is two pictures with a tile between them: the shelf with its canvas, the seller's tile, the counter. `m.stall(goods, x, y, back, along)` in `tools/maplib.py`
  places both, a lantern and `see_through` on the counter (its posts are higher than 1.9 m and would block the seller's sight), keeps the seller's and the customers' tiles free and returns
  `{"sell": [...], "front": [...]}` for the day table. `along="x"` faces +y, `"y"` faces +x; a counter that faces away from the camera does not exist. Goods: `veg fish eel cloth junk rope
  brolly sausage tins lamps herbs tinker bread guns empty`, canvas `red blue green rust` (`tools/art_market.py`; Halden's own in `tools/art_halden_market.py`). `Sites._stall` does the same in generated towns.
- **Day table** (`data/daily.json`): `[hour, "sell", x, y, face, [[x, y], ...]]` with further places behind the same counter, `[hour, "browse", [[x, y, face], ...]]` from stall to stall. The validator
  wants a counter of `data/stalls.json` in front of every `sell` tile. Whoever has a shop, keeps to one place and has no entry is treated as a seller too.
- **`data/stalls.json`** says where the board of a counter begins and ends, measured from the edge of its footprint towards the seller, what is taken up in the hand, and what is called out to passers-by
  (by actor, by map, or `""`). A counter that is not in it is only a piece of furniture.
- **`scripts/world/ext/trade.gd`**: leans, sorts, wipes, crosses the arms, goes to the other end of the stall, waves to whoever walks by, turns to the player within 3.4 m, hands something over to a customer.
  A seller steps right up to the board (`counter_of(...)["step"]`): along x the rows of hexes lie a quarter of a metre off the middle of a tile.
- **Gestures** are a further sheet `<sprite>_s` (`tools/art_tripo_chars.py --stall --sheet s`), `Actor.gesture(id, edge, front, held)`. A figure without it stands as before.
- **Hands on a counter.** The seller is drawn behind the counter, so the hands would vanish under the board. `Actor._over_show` draws the figure once more on top, and `shaders/over.gdshader` keeps
  only what lies beyond the edge of the board, by the depth sheet.
- **Roofs over a counter.** A zone may have `"peek": [x, y, w, h]`: a place outside from which one looks in. The roof or shell opens there too (the porch counter of the roadhouse's shop).
- A sprite that is only a further sheet (`"first"` in the manifest) is no figure: the validator refuses actors that use one.
- `tests/shot.gd`: `--ges="<actor>:<gesture>[:<column>[:<hand model>]]"` freezes a movement. `t_trade` tests one stall through and then every `sell` entry of every town.
- `maplib` has 26 letters for floors. A map that needs more leaves out the common ones nobody walks on there (`Map._letters`).

## 46. Lesser bosses: an announced blow for a normal enemy

Four who used to be bosses walk the world now: the Hollow Alderman (`hollow_alderman`, dead cities, the queue and the delegation), the Glass Walker (`glass_walker`, only on the Glass Heath, in twos and threes after dark),
the Brute Headsman (`brute_headsman`, leads Brute camps, the wasteland) and the Spore Shambler (`spore_shambler`, damp overgrown country). Level 5 to 7, health and damage like any other enemy of that level, loot from
`data/loot/camps.json`, encounters in `data/encounters/core.json`, places in `data/dungen.json`.

- **`"lesser": true`** in `data/bosses.json` gives a normal template one phase with one weak special: it is announced on the ground like a boss's blow and can be stepped out of, but there is no bar, no name across the
  screen and no boss music (`BossExt.is_lesser`). Never combine it with `"boss": true` in the actor; `t_boss` checks that.
- `boss_hollow_king` (the figure in the chair, with its conversation) and `boss_glass_walker` of the Mirror Field stay where they are, in the strength of a strong single enemy. Old saves and rumours find them.
- Entries under `"always"` of a loot table may give a range, `["mushroom_glow", [1, 2]]`, like the rolled ones.

## 47. The bosses: lairs, loot and the crocodile

**Lairs made by hand.** Every boss has a room of its own now, built for its fight. Maps: `tools/maps/hollow_court.py` (session chamber with the Chair), `kantorei.py` (concert hall of The Choir), `spiegelgrund.py`
(the Mirror Field), `fort_hq.py` (General Stahl's operations level), `kladivo_works.py`, `mutterschacht.py`, `fallen_star.py`. Pieces: `tools/art_lairs.py` (ids `bo_...`, sizes in `SINGLE` of `tools/kit.py`, light in `tools/kit_glow.py`).

- High halls: `hall(m, x0, y0, nx, ny, kind, order_n, order_w, corner)` in `hollow_court.py` sets seven-metre walls in lengths of four metres on the two back sides (`k` concert hall, `c` chamber; the letters choose the piece).
- `enclose(m, solid=90)` in `kladivo_works.py` turns a gap of up to 90 tiles between rooms into masonry. Without it such a gap is a black hole in the floor.
- `fixture(..., piece="bo_...")` places a fixture of `data/bosses.json` with another picture. A hand-made lair must place them all: `t_boss --only=lairs` checks that they can be reached.
- **A hand-made level under generated ones:** `data/sites.json` `"hand_levels": {"fort_letzte_wacht": {"5": "fort_hq"}}`. `Sites.build_level()` gives the map the id of the level and ties its stair (`to: "map:s_..."`) to the level above;
  `Bunkers.fit()` digs the strongroom as always. A level that is already stored in a save stays as it was.
- A place that was generated when a save was made and has a map of its own now: `Sites._settled_before()` keeps a boss off it who was killed there.

**Loot.** `data/items/boss_loot.json`: one or two things for every boss that exist only once, also for the peaceful endings (`"do"` of a state). Models `tools/art_hands.py`, icons `tools/art_boss_items.py`; what is worn on the head or as a stiff vest
is listed in `data/wear.json`.

**A boss led by an extension.** `"ext": "<map extension>"` in `data/bosses.json`, for the boss (`prepare`, `turn`, `soak`) or for one ability of kind `ext` (`usable`, `aim`, `before`, `after`, `cut_short`). `"pace"` in the actor: how fast it walks
(a colossus of several tons never runs).

**The crocodile of the zoo** (`scripts/world/ext/croc.gd`, `boss_croc`) lives in the water (`set_meta("swims", tiles)`), shows two eyes, drags somebody in (status `held`), rolls, comes ashore. The bell on the mud is the other way. Test: `t_croc`, parts `CROC=lurk,fight,hunt,bell,wrong`.
Sheets: `tp_croc` on land, `tp_croc_u` with everything below the surface left out (`--water idle=1.12,walk=1.02,...`: metres of the model that are under water, by movement).

**Specials have a movement** (`anim` of an ability in `data/bosses.json`): `melee` and `shoot`, which every figure has, or `sp1` and `sp2`, which the four big ones have of their own (`tools/pose_beast.py`). `BossExt._gesture` plays it when the announced blow lands and waits until it does; a figure without `sp1` takes `melee`.

**Drawing a big creature** (`tools/art_tripo_chars.py`): a `.blend` may be given instead of a `.glb`; `--cut 19` puts the columns from 19 on into `<id>_b.webp` (manifest `"cut"`), because WebP ends at 16383 px; `--foot .62` says where in the frame the ground is;
`--fit` prints the frame it needs; `--resume` keeps every finished column in `/tmp/tripo_keep_<id>_<column>.png`, so that a long job can be started again.

## 48. The Weltkauf: a shopping centre whose people never left

Five hand-made maps of one place (`weltkauf` in `data/locations/world.json`): the car park and the front (`weltkauf`), the mall itself (`weltkauf_mall`, 202 x 150: seven departments about two arcades), level P with 155 bays (`weltkauf_deck`),
the strong room (`weltkauf_vault`) and the offices (`weltkauf_office`). Generators: `tools/maps/weltkauf.py`, `weltkauf_mall.py`, `weltkauf_deck.py` (also builds the strong room), `weltkauf_office.py`; who lives there, rounds and announcements: `weltkauf_people.py`
(writes `data/daily.json` for three of the maps). Data: `data/{actors,dialogues,quests,items,loot,lore}/weltkauf.json`.

- **`scripts/world/ext/patrol.gd`**, map key `"patrols"`: groups that really walk a route, stop, call to each other and keep together. In the mall two groups of Bargain Hunters, below it the Valets. Any map may have them; the head of the file explains every key.
- **`scripts/world/ext/display.gd`**: actors with `"display": true` stand like shop dummies for as long as the player or a companion looks at them, and come nearer when nobody does. Map key `"display"`: `if`, `hear`.
- **`scripts/world/ext/tannoy.gd`**, map key `"tannoy"`: a voice from loudspeakers (props with `"tannoy": true`), lines with conditions, fixed hours (`at`).
- **`scripts/world/ext/halls.gd`**: a zone of an indoor map may have its own brightness (`ambient`), daylight through a glass roof (`sky`) and a condition (`amb_if`). Large halls are lit this way, because Godot draws at most sixteen lights on one piece of floor.
- **Masonry cut down in part** (`MapView._trim`): a wall several tiles thick of which only the front goes low gets a straight face at the cut: the tile that stays up takes the piece without arms towards the tiles that went, and a low piece (`foot`) goes on below it. Without that the arms stood there like battlements.
- **`cut_reach`** (map key, normally 11): how many tiles away the front walls are cut low with `cutaway: "all"`. Halls in which one sees sixty tiles need more.
- **Seats and beds in larger pictures:** `data/props.json` `"seats": [[dx, dy, looks towards], ..]` and `"cots": [[dx, dy, metres above the floor, feet towards], ..]`, counted from the middle of the piece, with `"sat": true`. In `data/daily.json` a seat or bed line names any tile of the piece and gets the nearest place; the fifth entry of a `sleep` line chooses the bed (bunks have two).
- **Walls that are pictures** (`rear()`, `walls()` in `weltkauf_mall.py`) carry `zb=-14`, otherwise parts of them are drawn over beds that stand against them.
- **Rooms of the furniture store:** `walls(c, r, "<paper><left><right><side>", ..)` in `weltkauf_mall.py` builds a closed room out of `wk_rw_*` (4 m, rear), `wk_rw3_*` (3 m, side) and low front walls `wk_lw*`; rear and side wall share the corner tile, which is why the placement check reports "solid props overlap" there. `between()` floors the dead space between the halls with concrete nobody can reach, so that no black hole shows.
- **The building behind the front** (`tools/maps/weltkauf.py`) is scenery: roof fields `wk_roof_*`, the dome, the flank and the glass roofs `wk_ghr_*` stand at negative coordinates outside the map, `solid=False`, lifted (`lift`) and far back in the drawing order (`zb`). `border.rects` keeps trees away from where the building is. The validator allows props outside a map only if they are not solid.
- **Props with `"if"`** are looked at when a map is entered. An effect that changes them while one stands there ends with `goto_map` to a spawn beside it (`at_grille`, `at_cabin`, `by_hunters`).
- **States** (flags): `wk_open` (the gates are open; seven people stand outside then), `wk_dark` (main switch), `wk_stay` (the sale is extended), number `wk_rule` (1 Furniture, 2 Food, 3 Toys hold the microphone), `wk_hunters_gone`, `wk_dummies_off`, `wk_lodger_gone`, `wk_lorenz_out`.
- **Quests:** `wk_last_day` with the ends 100 (bought), 110 (struck off), 120 (extended), 130/131/132 (microphone), 140 (power cut), and `wk_flat`, `wk_tins`, `wk_birthday`, `wk_dummies`, `wk_advert`, `wk_feed`, `wk_komet`, `wk_reduced`.
- **Floors:** `mall_terrazzo`, `mall_lino`, `mall_carpet`, `mall_parquet`, `mall_play` (`tools/art_mall_floors.py`). **Pieces:** `tools/art_weltkauf.py`, `_b.py`, `_c.py`, `_d.py` (own work, no Tripo; ids `wk_...`), figures of the walking dummies and the plants `tools/art_weltkauf_fig.py`, where every frame is a model of its own.
- **Test:** `t_weltkauf`; one part alone: `WK=words|mall|alive|flat|tins|kids|small|deck|ninety|gates`.

## 49. A home of one's own

Two places can become the player's: Signal Box North (`sbn`: maps `stellwerk_nord`, `stellwerk_up`) and the shelter at the other end of its bell wire (`brs`: `brenner_shelter`, `brenner_in`). Everything about them stands in `data/homes.json`; another home needs an entry there, a map with the meta key `home`, and nothing else.

- **`scripts/systems/homes.gd`**: the rules, without a map. State `G.state["homes"][id]` (see the head of the file): what is built or broken, the lockers, who lives there, wages, the next raid, a log. `G.pass_time` calls `tick()`.
- **`scripts/world/ext/home.gd`**: what one sees of it: a raid that comes while the player is there, the day of companions who live there (written into the plan of `ext/daily.gd`), people who walk off.
- **`scripts/ui/windows/home.gd`**, window `home`: the house book (BUILD, PEOPLE, LOG). Opened by the prop effect `home_book()`.
- **Script functions** (`game.gd`, at the end): `home('<build>')` is the condition props use (`"if": "home('bench')"`; `home()` alone = is it mine), `home_own(id, how)`, `home_alarm()`, `home_trophy(k)`, effects `home_store()`, `home_craft()`, `home_cook()`, `home_water()`, `home_garden()`, `home_sleep()`. They mean the home whose map one is on.
- **Builds** cost things out of the lockers first, then out of the pack; hours pass (fewer with every companion); the map is entered again afterwards so that props with `"if"` appear. Repairs cost half. At home the bench and the stove reach into the lockers as well (`crafting.gd`).
- **Raids** every six to ten days, announced twenty hours before (34 with the watch platform) if somebody watches the road. Away from home `defence` against `threat` decides (`odds`, 5 to 97 per cent); a lost raid costs a good part of the tokens, some things, one or two builds, never a companion and never a quest item. At home they come down the road and talk first (dialogue `hm_raid`: pay, frighten, fight). A home with the key `"quiet"` is never raided.
- **Companions** get the button SEND TO ... in their window once a bed is free; from then on "home" is there for them (`companions.gd`, `home_of`).
- **Quests:** `hm_roof` (100 given, 110 taken from the old woman), `hm_317` (100 and 105 answered, 110 and 115 stopped; 105 and 115 when nobody is left to tell). Flags `hm_ott_done`, `hm_minna_gone`, `hm_answered`, `hm_clock_off`.
- **Maps** `tools/maps/stellwerk.py`, `tools/maps/brenner.py`; pieces `tools/art_homes.py` (own work; ids `hm_...`, `br_clock`). `Homes.complete(id)` builds everything at once, for pictures: `--pre="_homes().complete('sbn')"`.
- **Test:** `t_home`; one part alone: `HOME_T=words|tax|build|people|raid|bell|saved`.

## 50. South Seven: a boss that can be relieved

The War Walker's place (`sued_seven`, Red Orchard) and the post underneath it (`sued_post`). It fires at whoever does not give the word, and the word is whatever the weather is.

- **Files:** `tools/maps/sued.py` (both maps), `data/{actors,dialogues,quests,items,lore,loot}/sued.json`, the fight `boss_war_walker` in `data/bosses.json`, the gun `u_right_of_way` in `data/items/boss_loot.json` (model `boss_right` in `tools/art_hands.py`). Pieces `tools/art_sued.py` (own work; ids `sd_...`).
- **`sky()`** (`game.gd`): the weather in one plain word (clear, overcast, fog, rain, snow, dust) for conditions in dialogues and barks. Every answer about the weather stands in the dialogue twice, once for when it is true and once for when it is not.
- **`warn`** in a boss entry: `{dist, if, say}`, said once (flag `boss_warned_<id>`), stops the player's feet. It has to be farther out than `aggro`.
- **Ways in:** the word (to its face or on the telephone by the road), Theres's armband (`ss_armband`), the drain in the south (crowbar), sneaking, or force. **What weakens it:** the jammed ammunition hoist (`ss_belt`: no barrage), the dark ring (`ss_power_off`), sand in the joints (`ss_sand`: no stomp, no charge).
- **Ends** (flags): `ss_relieved` (card from the safe, General Stahl's countersign, Stahl relieved, the sergeant's own words, or a good argument), `ss_off` (the red ring under the hull), `dead_ww_walker`. All of them leave the gun. `ss_day` is the day it happened: two days later the crossroads have changed (`OPEN`: a kitchen and travellers; `CUT`: Harke's men and cut plate).
- **Afterwards** it stays (`ss_stay`), goes to Theres (`ss_theres_home`) or to the player's own gate (`ss_home`): `"allies": [[condition, defence, name]]` in `data/homes.json` counts for `Homes.defence`, and the actor `ss_seven_home` (team neutral, `ai: guard`) fights when they come.
- **Quests:** `ss_sunday` (100 served, 105 relieved, 110 gone), `ss_watch` (100 relieved, 110 not), `ss_iron` (100 paid, 110 the tanks instead).
- **Test:** `t_sued`; one part alone: `SUED=words|line|word|below|ends|jobs|home|saved`.

## 51. The line: ten posts that change hands

Ten small places (`op_*`) lie between the factions. Every two or three days one side sends people out for the post of another; they march over the world map, arrive, and it is fought out, whether the player is there or not.

- **`data/fronts.json`**: `cfg` (days between two marches, hours of a siege, how fast a post recovers), `forces` (who fights, with which templates, under which colours; `wild` = raiders and Brutes, with whom one cannot side), `posts` (first owner, strength, rivals, why). People: `data/actors/fronts.json`, talk: `data/dialogues/fronts.json`, places: `data/locations/fronts.json`.
- **`scripts/systems/fronts.gd`**: the rules, without a map. State `G.state["sim"]["fronts"]` (see the head of the file). Nothing runs in the background: `tick()` (called by `G.pass_time` and by the world map) catches up with whatever should have happened by now. `march()`, `decide()`, `taken()`, `beaten()`, `news()` / `tell()` (told by captains, by Long Ear and now and then as a rumour), `supply()`, `attack()`, `use()` (what each place is good for), `fill()` (the placeholders `{op_...}`), `talk` (who is meant in the conversation at hand; not saved).
- **`scripts/world/ext/front.gd`**: what one sees of it. The garrison are guests of the map, as many as the post has strength; the flag on `op_pole`; crosses for the dead; an attack with the question where the player stands (`op_siege`), fought at either side, talked out of (`parley`), or watched from the ditch. `"front_clash"` on a generated map: two patrols that have met; `"front_band"`: a band the party has stopped on the road. Props with `op_goods` belong to whoever holds the post.
- **World map** (`worldmap.gd`): pennants in the colours of the holder, a red ring for a siege, bands within sight; cards for a band (`show_band`: walk with them, let them pass, stop them) and for a clash (`show_clash`).
- **Script functions** (`game.gd`): `op('<question>')` as a condition (`owner`, `str`, `siege`, `fed`, `has`, `target`, `busy`, `held`, `helped`, `hates` ...), effects `op_do('own'|'foe'|'out'|'parley'|'raise', '<faction>')`, `op_supply()`, `op_attack()`, `op_news()`, `op_use('<what>')`, `op_reward()`.
- **Quest** `op_line` (10 heard of it, 100 five of ten for one side with the player's help).
- **Maps** `tools/maps/outposts.py` (meta key `front`: where they stand, lie, come from and are buried); pieces `tools/art_outposts.py` and the eight flags `tools/art_flags.py` (own work; ids `op_...`). The pumpjack is eight pictures on top of each other (`_pumpjack`).
- **Nothing lies about on its own** (Tristan, 2 January 2027; a rule for every new place). What goes together stands together: stores under a roof (`store()` in `tools/maps/outposts.py`), tools on a bench (`work()`), an engine under its own roof with a cable that leads to what it is for (`engine()`), pumps with pipes to their tanks (`tube()`), sandbags two by two with somebody's place behind them. A thing for which no such reason can be found is left out. Each place is looked at as a whole before it goes out.
- **Cables and pipes:** `scripts/world/ext/cables.gd`, map key `"cables"` (head of the file).
- **The river at the lock:** `scripts/world/ext/river.gd` with `shaders/river*.gdshader`, map key `"river"`: water that lies lower than the land, flows, and stands at two levels. `reaches` are its surfaces (`level` in metres, `run` in metres a second, `foam`, `jet` = where a sluice boils), `weir` is the slope it falls down, `land` what stands in front of it, `sides`/`over` the walls, banks and footbridges (`op_quay_*`, `op_bank_*`, `op_cap_*`, `op_lip_*`, `op_foot_*`), `float` the boats on it. Rain and ice reach it like any other water. Impassable tiles are ordinary water floors underneath; old saves with somebody standing there put them on the bank.
- **Test:** `t_fronts`; one part alone: `OP=days|words|maps|siege|road|saved`, single maps with `OPMAP=op_mill,...`. `days` plays ninety days four times and checks that posts change hands and nobody disappears.

## 52. Rounds: people who walk theirs

Guards, watchmen and robbers walk routes instead of standing where the map put them. One hears them first, then sees them, and at night their lamp.

- **`scripts/world/ext/patrol.gd`** reads the map's `"patrols"` (all keys in its head): who walks, the route, pauses, what they call out and what people answer, `shift` (only those whose day says `"round"` just now), `lamp` (the leader carries a burning lamp after dark, a cone of its own like the player's), `hours` (calls the hour), `halt` (stops for whoever it meets at night, not for somebody who sneaks). Without `route` only lamp and voice are added to a walker of `data/daily.json`. Actors with their own `"patrol": [[x, y], ..]` (the crossings of generated dungeons) walk them too.
- **Days:** `data/daily.json` knows the entry `"round"`; off duty the same people sit, eat and sleep. Whoever finds no way to any point of the route (behind their own locked front door) is put on it when nobody looks.
- **By hand:** `data/map_adds/rounds.json` (Kreuzweg with Alwin Krug, Halden with Corporal Pohl's squad, Eisenheim, Wrackhafen, Drijfmarkt, Grünwehr, Kaltwasser, the zoo), people and talk in `data/{actors,dialogues}/rounds.json`. **Generated towns:** `Sites._rounds` adds two watchmen by day and one with a lamp by night; it has dice of its own, so the rest of a place stays what it was.
- People on their round keep their weapon away until there is a reason (`actor.gd` `carried()`).
- **Test:** `t_rounds`; one part alone: `RD=words|maps|lamp|wild`, single maps with `ROUNDS=kreuzweg,...`.
