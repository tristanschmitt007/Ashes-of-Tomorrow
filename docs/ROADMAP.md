# Ashes of Tomorrow: roadmap and honest status

The owner's brief asks for a roadmap that stays with the project. This is it: the seven phases of `docs/BRIEF.md`,
and for each one what is done, what is partly done and what is open. Version 0.4, end of the fourth development wave.

How to read it:

- **Done** means: it is in the game and an automated test exercises it (`tools/run_tests.sh`, 62 suites in `tests/`).
  It does not mean that a person has played it. Where a person or a screenshot has looked at something, it says so.
- **Partial** means: it works in a narrower way than the brief asks for. The limit is named.
- **Open** means: it is not in the game. Nothing in the game may pretend otherwise.

Three limits stand over everything below:

1. Nobody has played the game by hand from the first minute to an ending. Wave 4 added a bot that drives the real
   screens along the main chain (`tests/t_playthrough.gd`) and a test that presses every button
   (`tests/t_ui_buttons.gd`). What they found and what is still broken belongs in `docs/QA_REPORT.md`, which the QA
   agent of wave 4 writes; this roadmap was written before that report and does not repeat its results.
2. The build machine has no graphics card. Everything about frame rate was measured with a software renderer
   (`docs/PERFORMANCE.md`, section "what was never measured on a GPU").
3. Generated places and dungeon levels (151 places, 176 levels) are checked by reachability tests, not walked one by one.

## Phase 1: core foundation

| Item | Status | Notes |
|---|---|---|
| Main menu, settings, save and load | Done | quicksave, autosave on entering a place, twelve named slots; no saving in a fight |
| Character creation | Done | eight attributes, up to two starting mutations, tagged skills, backgrounds |
| Movement and camera | Done | click to walk, run, walk and sneak, terrain costs, path preview, zoom, free camera |
| Inventory, equipment, barter, crafting | Done | 488 items, 119 recipes, random perks on rare finds |
| Combat | Done | turns on a hex grid, action points, aimed shots, the FOCUS mode, non-lethal blows |
| Interaction | Done | doors, locks, containers, terminals, keypads, look-at texts |
| Help | Done | the help window lists every key the code reads (collected from the input handlers in wave 4) |
| Starting on Windows | Partial | `start_windows.bat` is written and was not run: the build machine has no Windows |

## Phase 2: playable first region

| Item | Status | Notes |
|---|---|---|
| Eisenheim, the opening (03:17, the clinic, the radio) | Done | hand-made map, tested by `t_story` |
| Kreuzweg, the trading town, with three linked quests | Done | `t_kreuzweg` |
| Dialogue with skill checks, merchants, rumours | Done | 131 dialogues, 16 generic ones for generated people |
| First companion (Mara Voss) | Done | |
| World map with free travel and random encounters | Done | |
| Side content of the region | Done | Rustpit, Bonefield, the roadhouse "The Last Litre" (rebuilt in wave 4 from the four 3D buildings), eight side quests |
| Played by a person | Open | see limit 1 |

## Phase 3: mutations

| Item | Status | Notes |
|---|---|---|
| 25 mutations in six categories, stages, two final forms, stability, synergies | Done | rules in `scripts/systems/mutations.gd`, content and tables in `docs/MUTATIONS.md` |
| Ability bar, mutation screen, offers that can be refused | Done | |
| What people make of visible mutations | Done | faction standing and dialogue react |
| Quest pages in the journal | Done | what is wanted, counters, time left, the pay (of the notice, of a promise, or the range over the endings), the place with distance and direction, a button that opens the world map there; tests `t_quests`, `t_journal` |
| Six mutation quests | Done in wave 4 by another agent | `tests/t_mutation_quests.gd`; this file does not vouch for their result |
| Gill Lungs | Partial | crosses water only through the Dive ability; water tiles stay unwalkable (`docs/MUTATIONS.md`) |
| Static Veil | Partial | works against machines in a fight; not against every camera and tripwire (`docs/MUTATIONS.md`) |

## Phase 4: dungeons

| Item | Status | Notes |
|---|---|---|
| First three-floor dungeon (hatch E-2 below Eisenheim) with a puzzle chain | Done | `t_e2`, `t_puzzles` |
| Dungeon generator | Done | eight themes, 47 kinds of room, a level below every generated place that has one |
| Puzzles | Done | power routing, valves, keypads, a terminal game, pressure plates, flooding and gas |
| Traps and dungeon events | Done | |
| Bosses | Partial | eleven are defined with phases and announced attacks; four have hand-made lairs, the others are placed by the generators. Their lairs carry no mark on the world map until one stands before them (rumours name a direction, a sign is seen from afar). To do: fitting rooms for Stahl, the Choir and the Glass Walker; new figures for the Choir, the Surveyor and the Mother; Hollow King, Glass Walker, Brute Chief and Shambler become ordinary enemies. Ground markers of boss attacks were never looked at in a picture |
| Former bosses as normal enemies | Done | Hollow Alderman, Glass Walker, Brute Headsman and Spore Shambler in their own country, alone or in small groups, each with one weaker announced blow, no bar and no boss music; the King of the Hollow Court and the walker of the Mirror Field are strong single enemies now (`t_boss`). Open: groups of them in the two lairs |
| South Seven, the War Walker's place | Done | A crossroads in the south that asks for the word, and the word is the weather; the post underneath it; three quests; it can be relieved, switched off, weakened or shot, leaves one unique gun, and may end up at the player's own gate. Test `t_sued` |
| Alternative routes for different builds | Partial | locks, hacking, talking and sneaking exist everywhere; routes that need a jump or a dive exist only where a generator happens to place them |
| Ten posts between the factions | Done | `t_fronts`; they change hands by themselves, the player can take a side, supply, mediate or watch (ARCHITECTURE 51) |
| Patrols | Done | `t_rounds`; eight hand-made places and every generated town have rounds, night watchmen carry a lamp, generated dungeons walk their waypoints (ARCHITECTURE 52); Rustpit comes with the arena |

## Phase 5: world expansion

| Item | Status | Notes |
|---|---|---|
| 16 regions, 161 locations, every one can be entered | Done | 10 places have hand-made maps (14 map files with their lower levels); 151 places are generated when first visited |
| Eleven biomes with their own ground, plants, weather and light | Done | wave 4 added the 3D trees, bushes and ground plants to the plant lists |
| Enterable buildings | Done | every building of a generated place has a door and a furnished interior. Wave 4: the sixteen 3D building shells stand in generated villages, towns, farms, camps and ruins and at the roadhouse, mixed with the older roofs; sixteen pieces of 3D furniture furnish them. Each shell was looked at in a screenshot from outside and inside |
| Beaches along the whole coast | Done | about 220 stretches, two tides a day, wrecks one can climb into, three places with quests (Red Sand Light, Strand Seven, the Blackwater); `t_shore`. Looked at in pictures; nobody has heard the surf |
| Talsperre Kaltwasser, by hand | Done | the crest with the lake on one side and twenty-five metres of air on the other, the hamlet at its foot, two galleries and the turbine hall inside; 18 people, four quests, four endings that change all three maps; `t_kaltwasser`. Looked at in pictures; nobody has heard the weir or the turbines |
| The Weltkauf, a shopping centre by hand | Done | seven departments about two arcades, a garage with 155 bays, a strong room, offices, the car park in front; about 70 people who were born there, two bands of robbers who walk through the halls, dummies that move when nobody looks, a voice from the loudspeakers; nine quests, the main one with seven ends that change the place; `t_weltkauf`. Looked at in pictures; nobody has heard the music or the chime |
| A home of one's own | Done | Signal Box North and the Brenner shelter: fourteen and seven things to build, lockers the bench can reach, beds for up to five companions, hired guards, trophies of the bosses, raids one can pay, frighten, fight or leave to the walls; two quests; `t_home` (about 700 checks). Looked at in pictures; whether the prices and the raids feel right over twenty hours of play nobody knows yet |
| Platform Nordstern, by hand | Done | the leaning rig over its flats, deck, machine deck, living quarters and three legs; on foot at low water or by boat from Wrackhafen; 7 people, three quests, five endings, lurkers and old watch robots; `t_nordstern`. Looked at in pictures; nobody has heard the flame. All figures on it are reused models |
| Lurkers in other places | Done | lakes, ponds, rivers, bogs, dead harbours, beaches at night, the Kaltwasser lake, one drain and the flooded rooms of bunkers and sewers; four local breeds with fitting colours; about every fourth wild map with water has a den, never in snow, in towns or near people; `t_lurk`. Looked at in pictures |
| The way round a bay | Done | one click on the world map is enough: the party finds the dry way by itself and the map shows it (`Travel.route`); `t_travel` |
| Creatures posed by hand | Done | lurker, hound, rat, boar, bear, Brass, slag beetle and the Foreman stand flat on their feet with a contact shadow under each and have movements of their own: walk, run, listen, attack, flinch, collapse; their legs keep time with the ground (`tools/pose_beast.py`). Looked at in the game in eight directions, standing and walking. Wolf and stag keep the clips they came with |
| Sellers and customers | Done | sellers stand behind a counter and work: lean, sort, wipe, wave, hand things over, turn to the player; customers look at the goods. New wooden stalls with striped canvas, fifteen kinds of goods; markets of Halden, Drijfmarkt, Wrackhafen, the Atlas, Grünwehr, Kreuzweg, the Rustpit, the Sage Zoo and the Meridian rebuilt, thirteen new stallholders with their own goods and conversations; generated towns too (`t_trade`). Looked at in pictures and one film. Towns already stored in a saved game keep their old stalls |
| Furniture that makes sense | Done | chairs turn to their table, fronts of cupboards stay free, desks have chairs; all hand-made maps gone through, generated places tidy themselves up (`t_placement`). In about 210 generated places some 225 odd pieces are left that the rules cannot place, about one each. Places already stored in a saved game keep their furniture |
| Farmsteads | Done | three farms are built entirely from the 3D shells (generator `farm`) |
| Six factions: standing, ranks, crimes, bounties, disguise, an entry quest line each | Done | ranks give pay, issue and a discount only; factions have no stock tables of their own |
| Survival and medicine | Done | hunger, thirst, fatigue, radiation, injuries, diseases, rest; for the player only, companions do not hunger |
| Six companions with orders, loyalty and personal quests | Done | three of the personal quests end in generated places; only one of those was entered in a test |
| Job boards | Partial | five kinds of job; clearance jobs only for places of one map |
| Economy | Partial | prices, restocking merchants, scarce ammunition are in; the balance is a first pass (`docs/BALANCE.md`, `docs/QA_REPORT.md`) |
| Vehicles | Open | five vehicles are defined in the data and the travel rules know fuel; none can be obtained |
| Caravans, trains, boats | Partial | travelling traders are in (see the Phase 7 table); the party cannot ride with a caravan as a faster way to travel, and there are no trains or boats |
| Swimming | Open | water cannot be entered |

## Phase 6: full game

| Item | Status | Notes |
|---|---|---|
| Main quest to the First Door and the three seals | Partial | the stages and the seals exist; the chain was driven by a bot, not by a person. Missing: the seal holders stand near the gate instead of in a headquarters, and the ways by theft, force or a third faction |
| Nine endings | Partial | all nine decisions can be taken in the Session Hall and show their consequences in the hall before the ending screen (`t_registry`, 107 checks); some epilogue flags are set by nothing (`docs/QA_REPORT.md`) |
| 160 authored locations | Partial | 161 exist, 14 maps are authored by hand, the rest is generated from templates |
| 32 settlements | Partial | 45 settlements and towns exist; three are hand-made (Eisenheim, Kreuzweg, the roadhouse) |
| 48 dungeons | Partial | 49 dungeon, bunker and cave locations exist; hand-made are the three floors of E-2, three boss lairs and the cellar of the roadhouse, the rest is generated |
| Faction headquarters with leaders and inner conflicts | Partial | the entry quest lines exist; the headquarters are generated towns, not authored places |
| The Echo, the Second Door | Done | the Registry, a hand-made map of seven rooms behind the First Door: the town in its drawers, cabin 213, the paper archive, the press, the hearing with ushers who can be out-argued, switched off, stood down or fought (`docs/ARCHITECTURE.md` section 25) |

## Phase 7: polish

| Item | Status | Notes |
|---|---|---|
| Load times and memory | Done | wave 4, `docs/PERFORMANCE.md`: no hand-made map over two seconds on the build machine |
| Frame rate on a real graphics card | Open | never measured |
| Quality settings | Done | vegetation, texture detail, lights, particles |
| Balance of weapons, prices, ammunition, mutations | Partial | simulated, not play-tested |
| Sound and music | Partial | the ids the game plays exist; no pass on mixing |
| Portraits | Partial | some bosses share the radio portrait |
| Translation | Open | the game is English only, by decision |
| Ground from photo scans, compact console, slimmer windows | Done | `tools/art_ph_floors.py`, `tools/art_ui_chrome.py` |
| Grounds that run into each other | Partial | `scripts/world/ground.gd`, `tools/art_floor_tones.py`, test `t_ground` (33 checks): where two grounds meet they no longer follow the tile grid but fade into each other in a rounded, broken band; the grounds of one map are drawn towards each other in colour (roads, floors and water are left alone); wilderness and generated places lay ground in large patches instead of tile by tile; map and the land beyond its edge are one piece. Open: the ground stays flat; single odd tiles of hand-made maps no longer show; looked at only in software rendering, never on a graphics card. Pictures 63 to 65 (before and after) |
| Moving water, ponds and lakes | Partial | `shaders/water.gdshaderinc`, `data/water.json`, `tools/art_lakes.py`, `scripts/world/ext/lakes.gd`, tests `t_ground` and `t_lakes`: water has depth, a wet shore, drifting ripples, the sky in it, duckweed or scum and rings of rain, in nine kinds by region; ponds and small lakes with modelled banks (rocks, reeds, dead wood, in the dead zone pipes and barrels) lie in the wilderness, people walk behind and in front of what stands there. Open: water cannot be entered; generated places and hand-made maps have none of the modelled lakes yet; looked at only in software rendering |
| Weather | Done | `data/weather.json`, `scripts/world/ext/sky.gd`, shaders `sky_*` and `snow_cap`, test `t_sky` (69 checks): nine kinds; rain, thunderstorms with lightning and thunder, puddles that dry, snow that lies on ground, roofs and trees, footprints, sandstorms, drifting fog, own sounds outside and under a roof, dry rooms; sight, hearing and long shots suffer. Open: ice cannot be walked on, no weather on the world map |
| Snow on everything that stands in it | Done | `shaders/snow_ground.gdshaderinc`, `snow_cap.gdshaderinc`, `lake_bank.gdshader`, `cap_prop()` in `ext/sky.gd`, tools `art_snow.py`, `art_boulders.py --snow`, `art_lakes.py --snow`, `art_world2d.py snow`: rocks, firs, juniper, heather and the banks of the mountain lakes have a second picture with snow, everything else gets it from the shader; plants sink into the drifts, ponds and lakes freeze over; on the 21 whole houses it lies on the roof only (`tools/art_snow_roofs.py`). Tests `t_sky`, `t_lakes` |
| Winter trees and plants | Done | kit Rimewood, 18 kinds: black spruce, wind-shaped fir, young firs, broken pines, fallen trunks, bare birches and oak, creeping juniper, winterberry, bunchgrass, bracken, teasel, cattails at frozen ponds; copperleaf and sword lily in the slag waste. In `data/biomes.json` for high rock, snowfield, Black Forest. Tests `t_lakes`, `t_biomes`, `t_flora`. Open: trunks give cover, but nobody can climb over them |
| People's day and night | Partial | `scripts/world/ext/daily.gd`, `data/daily.json`, `data/smalltalk.json`, test `t_daily`: 50 people of Eisenheim, Kreuzweg, the roadhouse, Seebad Luna and Rustpit have a day of their own (work, a bench at noon, the fire in the evening, a bed at night); raiders, travellers and traders sit round their campfire after dark and sleep there in bedrolls while one keeps watch, the watch changes at two; running steps wake them, sneaking does not; travelling traders light a fire of their own; companions sit down by a fire and sleep round the player; rain drives people under a roof; two who stand near each other talk (76 conversations); whoever keeps watch has lines of the night, sleepers are silent; new people walk in through the gate. The Lindqvist family in Eisenheim has its own story and ending. Open: people of generated towns only go home and to bed; in bed and while sitting the vest and helmet are not seen; the two Brutes and creatures have no such pictures and stand. Reworked on 31 Dec: thirteen figures with eight ways to sit, sitting down and getting up in between, small movements, four kinds of bags and blankets with folds, on the back or on the side (`tools/art_sleep.py`, `tools/bedding.py`, `scripts/world/restsheet.gd`) |
| Blood effects | Done | spray in the direction of the shot (more from shotguns, blades and critical hits), pools that grow under the dead, drops behind the badly wounded, prints of the soles of whoever walks through; dries in an hour, goes in three days, rain and snow take it sooner, on snow it soaks in; brutes bleed green, hounds dark, aliens pale and glowing, robots lose oil and sparks; setting BLOOD Off / Normal / Strong; saved with the map (at most 170 stains a map). Walls and the figures themselves stay clean, nobody is torn apart, there is one way of falling. Test `t_blood` |
| Plants that fit their biome | Done | gone through biome by biome on 31 December: fresh green twins of seven trees (`tools/art_world2d.py fresh`) for plains, forest, overgrown land, coast and swamp; no desert plants on the heath, no meadow flowers in the high mountains, only dry bushes in cold towns. Tests `t_biomes`, `t_flora` |
| Sewers | Partial | `scripts/world/ext/sewer.gd`, `tools/maps/eisenheim_sewer.py`, `tools/art_env_props_d.py`, tests `t_sewer` (88 checks) and `t_ground`: under Eisenheim lies a walkable sewer with dirty water, mist, falling drops, streams out of pipes, daylight through the manhole and something that follows in the water; three ways in, a drain warden, two sluices that let the water fall, a side quest with three endings; the generated sewers (The Hollow Court, Lock Nine, Pompstation De Reus) look the same way. Open: the other towns have none yet; water cannot be entered |
| Boulders of the region's own stone | Done | `tools/art_boulders.py`: eight shapes for each of five regions replace the beige ones; the two old ones in hand-made maps have new pictures |
| Dense grass | Done | `sward_lush`, `sward_dry` of `tools/art_flora.py`, `data/biomes.json` `flora`: the green floors of nine biomes carry closed meadows instead of single tufts; roads, doors and trodden places stay bare. A patch of 8x8 tiles takes about 1.4 ms to build, one a frame (1.0 before). Tests `t_flora`, `t_biomes` |
| World map as terrain | Done | `tools/art_worldmap.py`: relief of 4500x3750 painted from `assets/ui/worldmap_zones.png` (one biome per map unit); open country and generated places take their biome from the same picture (`Travel.zone_at`, `Sites.conf`); new biome `snowfield`. Tests `t_zones`, `t_travel` |
| Intro slides and one-time tutorial hints | Done | `scripts/ui/intro.gd`, `scripts/systems/hints.gd`, test `t_intro` |
| Recorded footsteps | Partial | nine surfaces; steps in water have no recording yet |
| Timed autosave | Done | every five minutes of walking about, besides the one on entering a place; test `t_save` |
| Wolves and deer | Done | `scripts/world/ext/wildlife.gd`, test `t_wildlife` (93 checks); their calls are synthesised, not recorded |
| Birds | Done | `scripts/world/ext/critters.gd`, `tools/art_birds.py`, `data/perches.json`, test `t_critters` (161 checks): crows, hooded crows, pigeons and gulls stand, hop, peck, sit in trees and on lamps, wheel overhead, go up when somebody comes near or a shot falls, come down beside the dead. Their calls and wings are synthesised and nobody has listened to them yet |
| Hare, fox, hen, cat, farm dog, rats, moths, bats, fish | Done | `scripts/world/ext/small.gd`, `ext/tiny.gd`, `tools/art_critters.py`, `tools/art_rat.py`, test `t_small` (170 checks). Only for the eye and the ear: hares cannot be hunted, hens lay no eggs. The sounds are generated and have not been listened to |
| Dying creatures lie whole on the ground | Done | `tools/art_tripo_chars.py --death`, nineteen sheets; bears, boars and lurkers were cut in half before |
| Weapons and items in the hand | Partial | `scripts/systems/hands.gd`, test `t_hands` (92 checks): every weapon is seen in the hand by type, 57 hand models, since the pictures 59 and 60 all of them from the Tripo weapon models except six small things (bottle, flashlight, can, bandage, bucket, cap); brass knuckles sit on the fist, gloves show nothing; with drawing, putting away, reloading, throwing and using an item, and shots start at the muzzle. Long guns (rifles, shotguns, machine guns, launchers, flamers, crossbows, submachine guns) are carried with both hands while standing and walking, in poses of their own on 14 figures; pistols, the sawn-off shotgun, blades, clubs and grenades in one hand. Who shows a weapon: the player, companions and guards always; everybody else, raiders and other enemies too, draws only when they attack or are attacked (when they join a fight) and puts it away afterwards. Since the pictures 61 and 62 the hands close round the grip: the fingers lie over it, the other hand is on the fore-end, spear, axe and hammer are held in both fists, a launcher lies on the shoulder, and what the body covers of a weapon is hidden by depth sheets. Open: the commander, the Brute and the Brute chief have none of these poses and no depth sheets: they switch at once, hold weapons as before and carry a long gun in one hand; the left hand on the machine gun and the arc projector is partly hidden by the gun; the older `m_*`/`f_*` sheets keep their painted weapon layers |
| Sharp figures | Done | all twelve people, the four companions, Oren and the alien are drawn at three pixels per logical pixel, all with the poses above (`tools/art_tripo_chars.py --s 3`); every sheet is stored compressed for the graphics card (BPTC), about 160 MB a kind of figure, half of that and less with textures LOW. Open: vests on everybody but the player at two pixels; Brutes, chief, commander and animals at the old size |
| Movements by kind of weapon | Partial | `Actor.MOVES`, `data/hands.json` `moves` and `reload`, test `t_moves`: a pistol is fired with one hand, a knife stabs, fists and knuckles punch straight, a spear is thrust and a sledgehammer or fire axe swung with both hands (and both are carried across the body with both hands), a machete or club strikes from beside the ear across to the other hip, a machine gun or flamer fires from the hip, a launcher from the shoulder; shotguns, revolvers and hunting rifles reload round by round, pistols quickly, belts and rockets slowly; the player walks with the gun held up while aiming. 14 figures have the frames, with all nine vests. Open: the poses are built from the standing clip, so the legs do not step into a blow; the commander, the Brute and the Brute chief have none of them; walking with the weapon up exists for rifles, pistols and launchers and only for the player's two figures, others lower the launcher to walk; reloading differs in rhythm, not in pose |
| Helmets, masks and vests seen on the figure | Partial | `data/wear.json`, test `t_wear` (38 checks): 14 head items show one of 10 helmets and masks on every figure with a head track; 22 pieces of stiff body armour show one of 9 vests on both player figures. vest sheets also exist for Elias, Ada, Oren, the soldier, both villager figures, the cultist, the scientist and the raider. Open: coats, jackets and whole suits are not shown, they need figures of their own; scarf, goggles, bone mask and night sight have no model |
| Travelling traders | Partial | `data/caravans.json`, `scripts/systems/caravans.gd`, `scripts/world/ext/caravans.gd`, test `t_caravans` (63 checks): six named traders walk fixed rounds between settlements with a handcart and hired guards, stay one or two days at each stop, turn their goods over with the region and keep ammunition scarce; they stand in the settlement (beside the way in, not on it), hail the party on the road, can be traded with, walked with for pay, helped in a raid, threatened, robbed or attacked, with lasting consequences for prices and for whether they deal with the player at all. Open: a trader who dies is not replaced; carts cannot be stolen from, only traders robbed; the party cannot travel faster by joining a caravan; a trader is only raided when the party is there to see it; carts on the world map are drawn on a straight line between two places, also across water |
| Rock walls and closed map edges | Partial | `data/borders.json`, `scripts/systems/borders.gd`, `tools/art_cliffs.py`, test `t_borders` (71 checks): generated wilderness maps and generated places close up to two edges. At the two rear edges rock stands in up to three tiers, each further back and higher, so that the top is out of view; panels are cut so that they join without a seam. The Tripo walls (alpine rock, mossy forest wall, boulders, grass slope) and the ChatGPT walls (wasteland mesa, dead zone basalt) are never used on the same map. At the two front edges the border is a fence, a line of trees, a strip of water or low rock that turns see-through when someone stands behind it. The road's two ends and every way in always stay open. Open: hand-made maps (Eisenheim and the other story places) have no such borders yet; the upper tiers do not fade with distance haze; the rock cannot be climbed and has no caves besides the blast door; two of the eight wall kits (`alp2`, `niche`) are prepared in the tool but not rendered or used |
| Bunker doors with their number | Done | `scripts/world/ext/doorsigns.gd`, `tools/art_bunker_gate.py`, `tools/art_digits.py`, checked in `t_borders`: all 18 bunkers carry a number of their own, painted large on the door (07, 12, 05 and so on). In the mountains the way in is a steel blast door in the rock face, in green hill country an overgrown bunker with a round vault door, on flat and built-up land a freestanding concrete bunker. The blast door does not swing open: using it leads down like every other entrance |
| Flashlight | Partial | `scripts/world/ext/flashlight.gd`, test `t_flashlight` (55 checks): L or F switches the hand lamp; a cone of light ahead of the figure that ends at walls, the lamp in the left hand; in the dark a target in reach is hit as by day, the carrier is seen from further away than by day and hit as by day, and sneaking or stealing under it is hard. One lies in the player's footlocker in Eisenheim. Open: nobody but the player carries one; the cone is flat light on the ground and does not cast shadows of people and furniture; it needs no batteries; generated levels below ground now count as dark for shots (before, only the hand-made ones did), and that was not balanced |
| Walking with W A S D, aiming with the right button | Partial | `scripts/world/ext/freemove.gd`, test `t_freemove` (75 checks): the keys walk the figure directly with a soft start and stop, it slides along walls and round people, doors open, the hex follows the feet so triggers, exits and noise work as on a path; click-walks remain. With a gun or something to throw the right button held raises it and faces the cursor, also while walking, a reticle shows the chance to hit, a left click attacks and opens the fight in turns; a short right click still looks; blades, clubs and fists are not aimed. Keys moved: G walk or run, Ctrl sneak, B attack mode, E uses what is in reach. While aiming, a rifle or pistol stays up as the figure walks (frames of their own), a pistol in one stretched arm. Open: heavy guns show the carrying walk while aiming; no walking with the keys during a fight; never played by a person on a real machine, so "smooth" is measured, not felt. |
| Fire and campfires | Done | `scripts/world/ext/fire.gd`, `tools/art_fire.py`, test `t_fire`: campfires, fire barrels, torches and stoves burn with moving flames, sparks, smoke and flickering light; the player builds a fire of their own from three pieces of wood (USE), feeds it, puts it out, lights it again, cooks and rests at it; it burns down after about six hours. Fire bottles leave burning ground that paths lead round, burning figures carry flames, flamethrowers shoot a jet. Open: no crackling sound of its own; see ARCHITECTURE 18 |
| Sleeping, seen on the map | Partial | `scripts/world/ext/sleep.gd`, `scripts/ui/windows/rest.gd`, `tools/art_sleep.py`, test `t_sleep`: the player rolls out the bedroll beside the campfire, gets in, it grows dark, the clock runs, and at sunrise they get up and pack; any key hurries it, Esc wakes, an attacker breaks it off. Everybody starts with a bedroll. Companions lie down round the player or sit up. Open: in a bed or tent only the dark and the clock are shown; vest and helmet are not seen in the bag |
| Paid work in strange places far away | Done | `scripts/world/ext/longroad.gd`, `data/longroad.json`, `data/quests/longroad.json`, test `t_longroad`: six jobs for tokens that lead to Glasdorf, Heath Halt, the Zeche Morgenstern, the Hexenstein, Druckhaus Merkur and Kelterhof: finding things, hunting, bringing people somewhere. Each ends two to four ways with different pay; people who are escorted walk along beside the companions. Open: one place each, no work of this kind comes back once it is done. |

## Known loose ends of the building work (wave 4)

- While a shell is closed, nobody on its porch can be seen; this is why the shopkeepers of shell shops stand outside.
- Stepping under a canopy or onto a porch opens the whole building.
- A tree or an older house can stand close in front of an opened shell and cover part of its interior.
- Raider and nomad camps get a caravan, shack or container only where the generator finds free ground (4 of 15 now).
- The greenhouse interior is sparse.
- The 3D trees and bushes (`g_*`) do not turn transparent when the player walks behind them, because
  `scripts/world/ext/ambient.gd` knows trees by the name prefixes `tree_`, `bush_`, `sign_`, `reed_` (`FADE_PREFIX`).
  Adding `"g_"` there is a one-line change in a file of another author. For the same reason the vegetation layer
  (`flora.gd`) does not thin itself out around them.
- `start_windows.bat` needs CRLF line ends on Windows; the repository's `.gitattributes` forces LF for all text files.
  The file is written without labels so that it should also run with LF, but that was not tried on a Windows machine.

## Agreed on 1 January, in this order

1. Done: sewers and cellars under other towns than Eisenheim (Bastion Halden has its own; Dreistrom, Hradek, Salzthron, Dijkfort Zeven, Kingsyard).
2. Done: beaches with wrecks where the land on the world map meets the sea.
3. By hand: Talsperre Kaltwasser (done), Platform Nordstern (done).
   Done since: sellers behind their counters; four former bosses as ordinary enemies; every boss with a lair made by hand and with loot of its own; the crocodile in the zoo. In the works: new figures for The Choir, The Mother Below and The Surveyor.
4. Done: a huge shopping centre whose people never left (the Weltkauf): big departments, each a small realm, raiders who roam through it, quests.
5. Done: a home of one's own (Signal Box North, and the shelter at the other end of its bell wire): building, lockers, companions who live there, raids.
6. A livelier world: patrols that walk, factions that fight over places (done: ten posts), and places that look different after what the player decided.
7. Big events: a horde attacks a town, a radiation storm drives everybody into the bunkers.
8. More ways to the three seals.
9. Weapon modding, portable radio, a dog of one's own, arena and gambling, fishing.
10. More to find on the way: caches, graves, radio calls, tracks.
11. Animations for eating, drinking and healing; a new story cutscene at the first start (the plan is shown first); wading, and a new creature of the shallows (a preview first).
12. Cleverer fights: enemies who flank and give up, levels of aggression, roles in the group, noise, surroundings, weak points, arenas that change, nightmare; death by difficulty.
13. A bounty board in every town, legendary animals, treasure maps.
14. The reactor at Isental, the glacier cave with the Ice Walker, the vault of the last family, the prison island with the Director: `docs/PLANNED_AREAS.md`.

## What comes next, in this order

1. A person plays the first two hours and the list in `docs/QA_REPORT.md` is worked off.
2. Frame rate on a graphics card; then decide about texture compression.
3. Vehicles: one obtainable motorcycle with fuel, before any other vehicle.
4. Authored headquarters for the six factions. Done: Bastion Halden (Iron Directorate). Other places made by hand: the
   Meridian Quarter (dead metropolis), the Sage Zoo, Wrackhafen (harbour of wrecks, with a tide) Grünwehr (a town in giant firs behind a hedge that moves)
   and Drijfmarkt (houseboats that lie somewhere else every six days).
5. Water that can be swum with Gill Lungs.
