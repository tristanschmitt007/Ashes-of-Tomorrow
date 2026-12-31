# Testing Ashes of Tomorrow

Three layers, cheapest first. Everything runs headless, nothing needs a display, nothing writes into the repository.

```
cd /home/user/ashes-of-tomorrow
~/tools/venv/bin/python tools/validate_data.py          # 1. static data check, about one second, no Godot
tools/run_tests.sh                                      # 2. validator + every tests/t_*.gd, PASS / FAIL per test
tools/run_tests.sh t_boot t_data                        # only the named tests (validator skipped)
timeout 120 ~/tools/godot --headless --path . -- --test=t_boot 2>&1 | grep -v -E "ALSA|alsa|dummy"   # one test by hand
```

Run `tools/validate_data.py` after every change to a JSON file and `tools/run_tests.sh` before you report work as done.

## 1. tools/validate_data.py (static, plain Python)

Loads every category exactly as `scripts/core/db.gd` does (`data/<cat>.json`, then `data/<cat>/*.json` sorted by name, merged
by id, later file wins; the category list is read from `CATS` in db.gd), plus `data/maps/*.json` and `data/start.json`.
Exit code 1 if there is at least one ERROR. Warnings never fail.

| Flag | Meaning |
|---|---|
| `--only cat[,cat]` | run and show only these categories |
| `--quiet` | errors and the summary table only |
| `--by-file` | group the findings by data file (handy for forwarding to the owner of a file) |

Each finding is `LEVEL file [id] message`. Categories:

| Category | What it reports |
|---|---|
| `json` | syntax errors, a key that appears twice inside one object, a top level that is not an object, files and folders under `data/` that no category and no script loads (for example a misspelled folder) |
| `dupes` | the same id defined in two files of one category (the later file silently overrides the earlier) |
| `items` | unknown item ids in actor `eq` / `inv`, loot tables (`@table` nesting, missing tables, endless nesting), recipes (`out`, `in`, `tools`), backgrounds, map containers, door and container keys, weapon `ammo`, and in `give()`, `take()`, `has_item()`, `give_random()`, `wearing()` inside any expression; unknown loot tables (`loot`, `barter.stock`, `container.loot`); weapon skill / dtype / status, `use.cure` and `use.status` ids |
| `actors` | unknown actor templates in maps, encounters, `spawn()`, `add_companion()`; unknown attribute, skill, mutation or dialogue ids inside a template; unknown encounter regions |
| `assets` | sprites not in `assets/chars/manifest.json`, portraits, item icons, sfx, music and ambience ids without a file. Ids that ARCHITECTURE.md announces but that are not rendered yet are warnings. Files that exist but have no `.import` next to them are warnings (Godot cannot load them until the lead imports the project) |
| `dialogues` | `start`, `to`, `fail`, `goto` targets that do not exist; nodes that cannot be reached; nodes from which the conversation can never reach `end`; nodes where every option can be hidden or disabled (cost / skill / attr without `fail`): the player would be stuck, because Esc does not close a dialogue; unknown skill or attribute ids on options; dialogues nobody uses; unknown dialogue ids on actors, props and in `dialogue()` |
| `quests` | `quest_set`, `quest`, `quest_done` with an unknown quest; `quest_set` to a stage the quest does not have; stages that nothing ever sets; comparisons that can never be true; quests without any `done` / `failed` stage |
| `maps` | props not in `assets/props/manifest.json`, door types without sprites, floors and wall materials that do not exist, wrong `floor` / `walls` dimensions, exits / prop `to` / `goto_map()` leading to a missing map or spawn, missing `spawns.default`, spawns and actors inside walls or on void tiles (on a solid prop: warning), duplicate prop / actor / trigger ids, several triggers without `id`, exits that are fully blocked, spawns / exits / actors that cannot be reached on foot from the default spawn (warning), roofs not in the roof manifest (warning), maps nothing leads to (warning) |
| `locations` | unknown region, coordinates outside 1500x1250, `map` that does not exist, missing arrival spawn, region centres, faction headquarters, `start.json`, `discover()` |
| `mods` | `mods` keys and `flags` in perks, traits, backgrounds, statuses, mutations (levels, specs, synergies), affixes, armour and actor templates that no code reads. The known keys are the list in ARCHITECTURE.md section 3 plus every `mod(x, "key")` / `has_flag(x, "flag")` found by scanning `scripts/`; a key that appears as a quoted literal anywhere in `scripts/` is accepted too. Also perk requirements, mutation `incompatible` / `synergy` ids, affix `only` |
| `scripts` | every condition and effect string: unbalanced quotes or brackets, assignments, functions that do not exist on `G`, wrong number of arguments (signatures are read from `scripts/core/game.gd`), unknown skill / attribute / mutation / perk / trait / background / status / lore / faction ids in the first argument, `window()` names without a script, flags that are read but never set |

Where expressions are found: the keys `if`, `req` (conditions) and `do`, `fail_do`, `read_do`, `first_enter`, `on_enter`,
`enter`, `on_death`, `use` (effects) anywhere in the data. A string under another key that looks like a call of a `G`
function is checked too and reported once as "not a documented key".

What it cannot check: anything that needs the engine (does the expression really evaluate, is a tile really walkable
at run time, does a window lay out correctly), maps created at run time (`G.state["maps"][id]["def"]`), ids built from
variables, text quality, balance, and whether a new mod key that a script mentions is actually applied correctly.

## 2. tests/t_data.gd (headless Godot)

Collects the same strings as the validator, then
1. compiles every one with `Expression.parse` exactly as `G.eval` does and reports parse errors,
2. checks every called function with `G.has_method` and compares the number of arguments with `G.get_method_list()`,
3. evaluates every condition (`if`, `req`) against a fresh player (`G.reset()` + `G.new_player`, first background) with
   `Expression.execute([], G, false)`. A condition must return without an error. A condition that returns nothing is a warning.

Effects are compiled but not executed. Output: `DATA ERROR file [id] where: message   in: <expression>`, a summary line
and `DATA OK` only when there were no errors.

## 3. tests/t_boot.gd (headless Godot)

A smoke run through the real game:
main menu (checks the NEW GAME button) -> `main.start_game(...)` with the same data `main.show_creation()` uses ->
closes the intro text -> walks from the gate to the square with `MapView.find_path` + `Actor.walk` and checks that the
clock trigger fired -> opens and closes every script in `scripts/ui/windows/` through `GameScreen.open_window`
(arguments: `dialogue` `{"id": "mara"}`, `text`, `loot`, `barter` `""`, `saveload` `"save"` and `"load"`, `mutation_offer`
first mutation id, everything else `null`) -> walks to the nearest unlocked container with `MapView._go` + `interact`,
presses TAKE ALL and counts the inventory -> walks to Mara, `talk()`, and clicks through one branch with the dialogue
window's `_choose` until the conversation ends.

A `Logger` records every script error and every `push_error` during the run; any of them fails the test, and each one is
printed as `BOOT SCRIPT-ERROR:` / `BOOT PUSHED-ERROR:` together with the window or step that caused it.
`BOOT OK` is printed only when no check failed and nothing was logged.

## 4. tools/run_tests.sh

Runs the validator, then every `tests/t_*.gd` one after another (`timeout 120` each; the machine is shared, so nothing
runs in parallel). One line per test:

```
PASS  t_data               3s  DATA OK
FAIL  t_boot               4s  1 SCRIPT ERROR line(s), OK line 'BOOT OK' not printed  (log: /tmp/a05/run/t_boot.log)
----
SUMMARY: 5 passed, 1 failed (of 6) in 31s   failed: t_boot
```

A test passes only if it printed its own OK line, printed no `SCRIPT ERROR`, did not time out and did not crash.
Exit code 1 if anything failed. The first error lines of a failed test are shown under its FAIL line, the whole log
is in `$TEST_LOG_DIR` (default `/tmp/a05/run/<test>.log`). Options: test names to run a subset, `--no-validate`, `--list`,
`-v` (whole log on failure). Environment: `GODOT`, `PYTHON`, `TEST_TIMEOUT`, `TEST_LOG_DIR`.

**On a computer somebody is using.** The game starts maximized, and `--windowed` does not change that: the project setting
wins. On Windows run a test that needs a window with `tools\quiet_windows.bat --test=t_perf`. The run then has its own user folder
(`%TEMP%\aot_quiet`), so it never touches the player's saves, and in it lies `start.cfg`, a copy of `tools/quiet.cfg`, which the
engine reads before it opens the window (`config/project_settings_override` in `project.godot`): never in front, never with the
keyboard, and 16 pixels small, because Windows keeps a third of a new window on the desktop. `--quiet-window` then moves it beyond
the edge and makes it 1280x720, or as big as `--size=2560x1440` says, and keeps it so when settings are applied. Confirmed on
Windows that it never takes the keyboard. The same by hand: put `tools/quiet.cfg` as `start.cfg` into the user folder of the run and
start with `-- --test=t_perf --quiet-window`. A normal start has no such file and opens as always.
**Long frames** (a stutter that no test can see without a graphics card): `tools\quiet_windows.bat --test=hitch --size=2560x1440
--map=eisenheim` hits one raider again and again with blood off, normal and strong and writes the longest frame after every hit;
`--off=air` or `--off=ground` leaves a layer out, `--wild=black_forest:3` takes a forest, `--count=1` counts what one frame draws.
Tests that need no picture run with `--headless` and open no window at all.

**How the runner finds the OK line:** it takes the last string literal in the test's source that contains the word `OK`
(for example `print("SAVE OK")`), cut at the first `%`. So print exactly one final success line and keep the literal
unique; do not print it when something failed. Literals containing `FAIL` or `NOT OK` are ignored.

**Saves of earlier versions** lie in `tests/saves/` and are loaded by `t_save`. They are real files as the game wrote them on that
day and are never rewritten. When a change makes one fail, the change needs a step in `Game._migrate()`. After a change to
what is saved, add a new file made with the version before it.

## 5. Writing a new test

Create `tests/t_<topic>.gd`. No `class_name`. The runner picks it up by its file name.

```gdscript
extends Node
## What this test covers.  godot --headless --path . -- --test=t_topic
var main                                  # set by scripts/main.gd

var _fails := 0
func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("TOPIC FAIL: ", what)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	# logic only: call G / Rules / your module directly
	_check(G.has_item("coin", 20), "watchman starts with 20 tokens")
	# with a map: a GameScreen like scripts/main.gd builds it
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	gs.open_window("inventory")
	await get_tree().process_frame
	_check(gs.window != null, "inventory window opens")
	gs.close_window()
	if _fails == 0: print("TOPIC OK")
	get_tree().quit()                      # always quit, also after a failure
```

Rules that keep the runner honest:
- Print the OK line once, at the very end, and only when every check passed. Print `... FAIL: reason` for each failed check.
- Always reach `get_tree().quit()`. A test that hangs is killed after 120 s and counts as failed.
- Never run `godot --import` and never use the editor. Keep temp files in your own `/tmp/<name>/`.
- Buttons can be pressed with `button.pressed.emit()`; wait a frame (`await get_tree().process_frame`) after opening
  or closing a window before you look at the tree, because nodes are freed at the end of the frame.
- After a window closed, the old reference is a freed object: test `is_instance_valid(win)` before you touch it.
- Walking: `m.player.walk(m.find_path(m.player.hex, target, m.player))`, then wait until
  `not m.player.moving and m.player.path.is_empty()`. Triggers call `player.stop()`, so re-path if you did not arrive.
  Set `m.player.speed = 40.0` to save time.
- To see errors inside the test itself, copy the small `_Log extends Logger` class from `tests/t_boot.gd`.
- Saves and settings go to `user://`, which all workers share: use your own slot names and delete them afterwards.
