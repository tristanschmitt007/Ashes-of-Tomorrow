# QA report: the game played from the first minute (agent A38, wave 4)

This file says what was played, what was fixed on the way, what is still broken, and where the test bot cheats.
Everything stated as "works" was run; everything not run is marked as such.

## 1. In one paragraph

A bot (`tests/t_playthrough.gd`) plays the real screens from the main menu to an ending screen: character creation,
Eisenheim, three levels of E-2, the First Door, the world map, Kreuzweg and its three quests, the roadhouse, a generated
town with a job from the board, a generated ruin and a two-level mine, the Mother Shaft, three seals, the hearing and
the ending "Nobody's Tomorrow". The last four complete runs all reached the ending screen with 0 failed checks and 0
script errors: 15 to 22 fights, 11 to 13 shortcuts, game time Day 32 to 48, about 170 s wall time each. In one of
the four the bot died at the Mother Shaft, loaded its last save and got through on the second attempt. Without
shortcuts the bot gets from the menu to the bottom of the mine and back to the surface (game day 7). Everything after that needs a shortcut, and the reason is not a broken link
but distance: the three seal holders and the boss lair are 115 to 525 km apart on foot.

Before this wave **no ending could be reached at all**: no data gave any seal, nothing set Three Seals to its last
stage and `ending()` was called nowhere. The end has been a place of its own since 31 December (section 5).

## 2. What the bot does, stage by stage

| Stage | Played how | Honest? |
|---|---|---|
| menu | NEW GAME button | yes |
| create | name, background, tags, BEGIN through the creation screen | yes |
| eisenheim | quest 03:17, clinic terminal, Mara joins, key from the Anvil's Bar, pump house, three ash hounds, the hatch | yes |
| e2 | B1 to B3 with the puzzle chain (login, fuses, keypad, keycards), rats, beetles, Hollows, the intercom, the First Door terminal | yes |
| world | world map, road Eisenheim - roadhouse - Kreuzweg with random encounters, EAT / DRINK / REST buttons | yes |
| kreuzweg | Sixty-One Seconds, Six Wagons West, Two Sermons, Kranz's reward, a night in the bunk | yes |
| roadhouse | shops of Wilma and Lotte, Road Tax ("Take it in kind."), Room 2 key, a night in the bed | yes |
| town | Bastion Halden (made by hand since January 2027): the Count Gate, doctor if needed, six counters, notice board, TAKE THE JOB | yes |
| dungeon | clearance job at Altstadt Sankt Gereon, COLLECT PAY, Zeche Morgenstern down to level 2 and up again | honest except: the mine is not on the map yet |
| boss | Mutterschacht: pilgrim's brood scent, approach dialogue, Fitter's locker, feed line, the Mother spared without a fight | the lair is honest, the 345 km road is not |
| seals | Kohl at Aschendom, Lenz at Stack Zero, Brenner at Bastion Halden | dialogues honest, roads not |
| ending | First Door terminal, the Registry on foot (cabin 213, the paper copy, the hearing in the chair, the way back through the hall), ending screen read to the last page, MAIN MENU | honest; the eight other decisions are taken in `t_registry`, here their endings are only shown |

How the bot fights: real combat, torso shots from 40 % upward, reloads, heals under 45 % health, takes a crowbar or
better against rats, dogs and beetles to save rounds, goes back to the gun under 55 % health, unloads guns taken off
the dead (UNLOAD), spends skill points through the character window (+ and CONFIRM), buys water, food, medicine and
rounds, sees a doctor when something festers. It does not spend perk points, never sneaks, never throws anything.

## 3. Every shortcut the bot takes

A shortcut is where a broken link can hide. The test prints each one as `SHORTCUT n:`.

1. **Travel to a place that is not on the map yet** (Zeche Morgenstern, Mutterschacht, Aschendom, Stack Zero). The
   bot knows the coordinates. Whether a player learns of these four places in time from a rumour, a job or the main
   quest text was **not tested**.
2. **The long roads** (345, 115, 525, 485 and 57 km): road encounters are switched off and water and bread are put
   into the pack when it runs dry (40 to 70 water and 32 to 72 bread per run). A walk of 525 km takes 213 to 336 game hours.
3. **Disease on the long road**: a disease carried onto these roads with no cure in the pack is removed by fiat
   (last run: Rust Lung, caught on the ash plains). Untreated it would have killed.
4. **Tokens for Brenner's bond**: when the bot has less than 500 tokens the difference is granted (54 and 57 in two
   runs, nothing in the others).
   Its other ways to the Seal of the Census were closed: Persuasion 45 of 55, 1 of 3 board jobs done.
5. **Eight of nine endings** are opened with `main.show_ending()`; only their screens, slides and epilogue conditions
   run. One ending (free_settlements) is earned through the hearing.
6. **Rescue**: in optional fights after Kreuzweg, a bot under 35 % health with nothing left to heal with is set back
   to full health. Used 0 times in the last four runs; it was used in earlier runs.
7. **Stalemate**: a fight in which the enemy sees the player, cannot be reached, cannot be hit and does not come is
   stopped by the bot after eight idle turns. Used 0 times in the last run; seen in earlier runs (section 6).
8. `--from=<stage>` starts from the bot's own save of the stage before, `--kill_in=<stage>` forces a death to test
   the reload. Development aids, not used by the suite.

**Reload after a death** is not counted as a shortcut, because it is what a player does: when the bot dies after
Kreuzweg it loads the save it made after the stage before and plays the stage again, at most twice. Every death is
printed (`PLAY RELOAD`, `RELOAD after a death:`) and counted in the summary line. A run with a death therefore still
ends in `PLAYTHROUGH OK`; read the summary line, not only the last one.

Not shortcuts but limits of the bot: it avoids gas rooms instead of solving them, takes the peaceful way through the
Mother Shaft (no boss fight is played), and takes only one of several solutions of every quest.

## 4. What was fixed

Marked `# A38 fix` in scripts. JSON has no comments, so data changes are listed here in full.

**The chain was cut**
- *Eisenheim, minute 5*: the pump house door needed Lockpicking 60 and nothing else opened it. A character without
  the skill could not continue the main quest. Now a key lies on the shelf of the Anvil's Bar, the notice board
  mentions it, the door takes key or skill (`data/maps/eisenheim.json`, `tools/maps/eisenheim.py`).
- *No seal, no hearing, no ending* (see section 5): `data/dialogues/a38_main.json`, `data/actors/a38_main.json`,
  three entries in `SCENES` of `scripts/world/ext/companions.gd`, `e2_door_terminal` in `data/dialogues/e2.json`,
  stages 20 and 100 of `main_second_door` in `data/quests/story.json`, `G.jobs_done()` in `scripts/core/game.gd`.
- *Clearance jobs could stay open for good*: when the last human of a place surrendered ("I yield!") the job still
  waited for a kill. The player had to murder somebody who had given up (karma -10) to be paid. Now who surrendered
  or lies unconscious counts as put down, and the job is looked at again when a fight ends
  (`scripts/systems/quests.gd`, `scripts/world/ext/questmarks.gd`). Seen in play before and after the fix.
- *"You cannot reach that."*: two hexes from somebody with a wall between, a click on them ended in this message
  instead of a walk around the wall (`scripts/world/ext/pathing.gd`).

**It killed the player without a fair warning**
- *Radstorm*: 2 rads a minute were charged for the whole length of one time step. A script's `add_time(10)` or a paid
  night outdoors during a storm gave 1200 rads in one line: dead on the spot (seen at the gate of Aschendom). The
  dose of one step is now capped at one weather period, 300 rads (`scripts/world/map_view.gd`).
- *No doctor for an infection in the first two towns*: Mara Voss and Dr. Falk only restored health. An infected
  wound from E-2 turns into blood poisoning after 48 hours and kills; the bot died of it on day 4, and of gnaw fever
  on day 11. Both now open the surgery window that the generated towns already had (`clinic()`): three options in
  `data/dialogues/eisenheim.json`, two in `data/dialogues/kreuzweg.json`. Mara's was played (two visits in the last
  run); **Dr. Falk's was not played**, only validated.

**Loose ends of wave 3**
- Pip issues the works order (`comp_pip` in `data/dialogues/companions.json`: `give('bs_work_order')`). Not played.
- VIGIL issues the K-1 order at the First Door terminal (`give('bs_k1_order')`). Played.
- Flags now set by something: `choir_filed` and `walker_home` (hearing, with the petition / the relay core),
  `archive_has_copy`, `eisenheim_lost`, `lohe_exposed` (seal dialogues and hearing), `mutants_purged` (Bonefield
  wiped out, `scripts/systems/quests.gd`), `echo_trust` (radio, intercom, cabin 213). Only `echo_trust` in cabin 213
  and the flags of the free_settlements route were played.
- Flags now read by an epilogue: `mother_spared`, `mother_dead`, `king_adjourned` (two groups in `data/endings.json`).
- `deed(...)` in five quest outcomes (`data/dialogues/side.json`, `data/dialogues/kreuzweg.json`) and in the seal
  dialogues.
- `bedroll`: always on Lotte's counter (`rh_stock_shop` in `data/loot/side.json`). Bought there in every run.
- Actors with `if` on a map already visited: a living actor whose condition turned false while the player was
  elsewhere came back from the saved map for good (Thal after the provost took him, Agathe after Vesna left). The
  condition is now asked again; the dead stay where they fell (`scripts/world/map_view.gd`). **Not played.** An actor
  whose condition turns true or false while the player stands on the same map still changes only on the next visit.

**Small**
- Loot window: the row of a quest item in the player's pack was a button that did nothing. It now says why
  (`scripts/ui/windows/loot.gd`). Found by the button sweep.

**Ammunition**: section 7.

## 5. How finished the main quest is

State of 31 December. The end is no longer a dialogue at a door: behind the First Door lies the Registry (`docs/ARCHITECTURE.md` section 25), seven
rooms with the town in its drawers, the hearing in the Session Hall and a hall that shows what was decided before the ending screen comes.

- All nine decisions were taken through the dialogue by `tests/t_registry.gd`, with reputation, flags and seals **set by the test**. Only
  free_settlements was earned by the bot in a run from the main menu.
- Still missing: the three seal holders (Colonel Brenner, Archivist Lenz, Mother Kohl) are single people who stand a few steps from where the player
  enters Bastion Halden, Stack Zero and Aschendom. They are not in a headquarters, nobody guards them, and each seal has two to four ways in a
  dialogue. The routes by theft, by force and through a third faction from STORY section 5 **do not exist**.
- Halls B and C are flooded and closed: a staircase with a chain, nothing to enter.

## 6. Still broken, unfinished, or worth knowing

Each of these was seen in a run unless it says otherwise.

0. **The peaceful way to the Mother Below does not always open.** In 1 of 5 runs the brood attacked on the walk up
   the tunnel before her dialogue came up ("The Mother Below" and four broodlings); the bot died, reloaded, and the
   same walk worked on the second attempt. Cause not examined. `t_boss` passes.
1. **Fights that cannot end.** An enemy who sees the player, cannot reach him and is out of the player's reach keeps
   the fight open; END COMBAT only works unseen. Seen in generated places in earlier runs, not in the last one. A
   player has to find a line of fire or leave the map.
2. **Death outside a fight is only a window.** `G.hurt` opens the death window but does not mark the actor dead; an
   early version of the bot walked on at -31 health in a gas room. For a human the window blocks play. Not fixed.
3. **Distances.** On foot the party makes about 45 km a day. Mutterschacht is 345 km from the mine, Stack Zero 525 km
   from Aschendom: one to two weeks each, with about one water and one meal per eight hours. The bot needed 70 water
   and 72 bread by fiat for the second half of the game. Whether vehicles or caravans shorten this was not tested.
4. **Untreated conditions kill, quietly.** Infection: 48 h, then blood poisoning. Gnaw fever from rat bites: about
   five days to lockjaw. The log says so in single lines between travel messages. This is the design working, but a
   player who does not open the MED window will die on the road without understanding why.
5. **The world map window is replaced by a new one** in some moments of a trip (after a card, after a fight). Only a
   problem for test code: a stale reference to the old window crashed the engine with signal 11 once (typed
   assignment from a freed object). The bot no longer keeps the reference.
6. **Place names overlap on the world map** at the first zoom: "Eisenheim", "The Last Litre" and "Kreuzweg" are drawn
   over each other (screenshot 03).
7. **Skill growth is fast.** 8 + 2 x Intelligence points a level, double value on tagged skills: the bot's watchman
   had Pistols 99 at level 3 and 135 at level 5 (cap 200).
8. **The toll clock** offers no "Study it" line to a character with low Science; the bot takes it out without study.
9. The button sweep never pressed these because they were disabled in its fixture: BEGIN (creation), OFFER (trade),
   CRAFT, CRAFT ALL, WAIT (rest), FLEE and TURN (HUD outside a fight), CONFIRM / RESET / - (character). BEGIN, OFFER
   and CONFIRM are pressed by the playthrough bot. CRAFT is covered only by the existing `t_crafting`.
10. Not tested at all by A38: Rustpit, Seebad Luna, Kladivo Works, Hollow Court, Bonefield, Fallen Star (the other
    hand-made maps), every boss fight, companions other than Mara, mutations beyond refusing an offer, vehicles,
    crafting, stealth, any faction rank.

## 7. Ammunition and economy

**The owner's rule: ammunition is scarce and has to be handled with care.**

### What the data held (census, before any change)

`--census=1` on the playthrough test opens every container and makes every hostile actor and trader 200 times with
the game's own functions. Rounds per visit, seven places of the first ten hours (Eisenheim, E-2, Kreuzweg, roadhouse,
Bastion Halden, the ruin of the clearance job, the mine):

| Source | before | after |
|---|---|---|
| hand-placed in open containers | 75 | 35 |
| loot tables in open containers | 40 | 40 |
| behind a lock or a key | 140 | 67 |
| packs of hostile bodies | 64 | 29 |
| their magazines (UNLOAD) | 72 | 30 |
| **to be found** | **391** | **201** |
| for sale, one stock of every counter | 158 | 160 |

Plus 26 rounds at the start and 24 from Kranz as a quest reward. `AMMO_SCARCITY` (0.45) and `AMMO_MISS` (0.35) only
ever touched the loot tables, which were the smallest source. Rounds written into maps by hand (107 in E-2 alone),
the packs of enemies and their full magazines were not scaled. A dead gunman paid back about 19 rounds for the 6 to
10 it cost to kill him.

### What the bot found and fired

| Run | found | bought | fired | carried at the end | gun ran dry |
|---|---|---|---|---|---|
| before the change, shoots at everything, never unloads | 156 | 19 | 153 | 48 | never |
| after, same careless bot, town and two dungeons only (start 49) | 11 | 0 | 49 | 11 | in the mine; died there with a nail board |
| after, careful bot, whole game, run 1 | 123 (40 of them unloaded from guns) | 23 | 109 | 63 | once, in E-2 |
| run 2 | 117 (27 unloaded) | 27 | 109 | 61 | never |
| run 3 | 126 (37 unloaded) | 11 | 111 | 52 | 4 times |
| run 4 | 131 (31 unloaded) | 11 | 114 | 54 | twice |

Read: before the change a player who never thought about ammunition never ran out. After it, a player who shoots
rats with a pistol runs dry in the second dungeon; a player who uses a crowbar on animals, unloads what the dead
carried and buys a dozen rounds in town gets through with a reserve of about 55 rounds, and still stands with an
empty gun now and then. In E-2 the supply is tight on purpose: 26 rounds at the start, about 18 found before the
Hollows; in several runs the bot finished that fight with the crowbar. Honest doubt: a reserve of 55 rounds at the
end may still be more than "scarce" means. The next step, if the owner wants it harder, is `AMMO_SCARCITY` itself
or the 24 rounds Kranz gives away; neither was touched.

### What was changed

- `scripts/world/map_view.gd`, `_open_container`: hand-placed rounds are scaled with `G._scarce` like loot tables.
  Parts (casings, powder, lead, power cells) are not, a quest may count them.
- `scripts/world/map_view.gd`, `_loot_actor`: the first time a body is opened, the rounds in its pack and in its
  magazine are scaled once. Companions are exempt. Enemies fight with full packs; only what is left on them shrinks.
- `AMMO_SCARCITY` and `AMMO_MISS` themselves: unchanged.
- Crafting was closed in practice: 12 rounds of 9 mm need 12 casings, and the seven places held 1.5 casings and no
  reloading press. Now Kranz in Kreuzweg always has a Reloading Press, and every gun counter always has casings
  (about 11 after scaling), powder and lead (`data/loot/kreuzweg.json`, `data/loot/common.json`; press three times
  as likely on other gun counters). With Engineering 30, the press (about 270 tokens) and a workbench, a dozen
  rounds cost about 55 tokens in parts against 120 bought. **The crafting route was not played**, only counted.

### Is there a fair way through for a fighter?

- **Buying**: 9 mm costs 10 to 11 tokens a round; a counter holds 3 to 21. Bastion Halden's six counters held 45
  rounds of 9 mm together. The clearance job paid 170 tokens, so one job buys 17 rounds. Kreuzweg's three quests
  left the bot with about 580 tokens. Fair, and limited by stock more than by price.
- **Melee**: a crowbar (E-2), tire iron, nail board and fire axe all turned up in play. With skill points on Melee
  the bot won every fight against rats, dogs and beetles with them, and lost none in the last run. With a knife
  against three ash hounds it died once: the first fight of the game needs the pistol.
- **Crafting**: possible on paper since the change above, not played.
- **Not looked at**: energy weapons, rifles, shotguns (the bot is a pistol character), prices of anything but
  rounds, and the economy after day 7.

Other numbers from the last run: road tax settled without tokens, 582 tokens after Kreuzweg, 173 before the job was
paid, 0 after Brenner's bond; the roadhouse sells no ammunition at all.

## 8. Button sweep (`tests/t_ui_buttons.gd`)

Presses every visible, enabled button of 31 contexts (main menu and the windows it hosts, character creation, HUD,
23 windows, keypad, terminal, ending screen) and compares a snapshot of the screen, the window's variables, the game
state, the settings and the save list before and after. A button that changes nothing fails the test. Last run:
527 buttons pressed, 0 dead, 16 worked only after a neighbour was pressed (they were the chosen tab or row), 17
disabled in the fixture (section 6, item 9), 2 not pressed on purpose (QUIT and QUIT GAME: checked that a handler is
connected), 0 script errors. One dead button was found and fixed (loot window, quest item row).

Limits: one fixture character in Eisenheim; a button counts as working when *anything* changes, not when the right
thing changes; trade rows and map clicks are not buttons and are not swept.

## 9. Screenshots at 2560x1440

Eight pictures in `/tmp/a38/shots/` (not in the repository): Eisenheim, inventory, world map, a dialogue, Bastion
Halden, E-2 B1, character window, trade window. Five were looked at (Eisenheim, the dialogue, the world map, Bastion
Halden, trade). Nothing off screen, no missing texture, no text running out of its box. Found: the overlapping place
names on the world map; the location banner stays over the screen while a dialogue is open in the first seconds
after arrival.

## 10. Tests run

- Whole suite once, `TEST_TIMEOUT=500 tools/run_tests.sh`, after every change to game files: **37 passed, 2 failed
  of 39** in 696 s. The two: `t_kreuzweg` (a prop with `"container": null` that another agent had just added in
  `data/map_adds/furniture.json`; the test did not expect null) and `t_playthrough` (the bot died in the mine,
  hit for 27 by a scavenger boss; this led to armour and reload-after-death in the bot).
- Both run again afterwards through the runner: `t_kreuzweg` PASS (the other agent's file or test had changed in the
  meantime, not by A38), `t_playthrough` PASS in 171 s. Only `tests/t_playthrough.gd` was changed after the full
  suite run, so the suite as a whole was **not** run again after that.
- `t_ui_buttons`: PASS in the suite (53 s).
- Validator: 0 errors (61 warnings) at the end.
- `t_playthrough` alone: 4 complete passes after the last change to game files; before that 7 runs, each of which
  ended at a death or a failed check that led to one of the fixes or to a change in the bot.

To run:

    TEST_TIMEOUT=500 tools/run_tests.sh t_playthrough t_ui_buttons
    ~/tools/godot --headless --windowed --resolution 1600x900 --path . -- --test=t_playthrough --census=1

`t_playthrough` needs about 170 s on a quiet machine and **fails by timeout with the default `TEST_TIMEOUT` of 120**.
It is random (encounters, loot, hit rolls, generated places that other agents were still changing). Four passes in a
row are not proof that it always passes: a third death in the same stage, or a death before the first save (the
hounds of Eisenheim), still fails it. When it fails, the first `PLAY FAIL` line says where.
