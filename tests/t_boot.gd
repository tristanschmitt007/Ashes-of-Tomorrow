extends Node
## Boot and smoke test (headless):  godot --headless --path . -- --test=t_boot
## Main menu -> new game (as scripts/main.gd does) -> walk across Eisenheim -> open and close every window in
## scripts/ui/windows/ -> open a container and take everything -> walk to Mara and click through one dialogue branch.
## Every script error and every push_error raised on the way is captured (Logger) and fails the test.
## Prints "BOOT OK" only when nothing failed. Owner: testing. See docs/TESTING.md.
var main

## windows that need an argument; everything else is opened with null
const DOCUMENTED := ["inventory", "character", "mutations", "journal", "companions", "crafting", "automap", "pause", "worldmap", "barter",
	"saveload", "settings", "help", "focus", "mutation_offer"]

class _Log extends Logger:
	var script_errors: Array = []      # GDScript runtime / parse errors
	var pushed: Array = []             # push_error() from game code
	var engine: Array = []             # other engine errors (reported, not fatal)
	var _m := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == 1: return     # warning
		var msg := "%s%s (%s:%d)" % [code, (" | " + rationale) if rationale != "" else "", file, line]
		_m.lock()
		if error_type == 2 or file.ends_with(".gd"): script_errors.append(msg)
		elif file.ends_with("variant_utility.cpp"): pushed.append(rationale if rationale != "" else code)
		else: engine.append(msg)
		_m.unlock()
	func total() -> int: return script_errors.size() + pushed.size()

var _log: _Log
var _fails: Array = []
var _t0 := 0

func _fail(msg: String) -> void:
	_fails.append(msg)
	print("BOOT FAIL: ", msg)

func _step(msg: String) -> void:
	print("BOOT [%5.1fs] %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, msg])

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _wait(cond: Callable, secs: float) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call(): return true
		await get_tree().process_frame
	return cond.call()

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_log = _Log.new()
	OS.add_logger(_log)
	await get_tree().process_frame
	await _run()
	await _frames(3)
	OS.remove_logger(_log)
	for e in _log.script_errors: print("BOOT SCRIPT-ERROR: ", e)
	for e in _log.pushed: print("BOOT PUSHED-ERROR: ", e)
	for e in _log.engine: print("BOOT engine error (not counted): ", e)
	print("BOOT summary: %d failed checks, %d script errors, %d pushed errors, %d engine errors" % [_fails.size(), _log.script_errors.size(), _log.pushed.size(), _log.engine.size()])
	if _fails.is_empty() and _log.total() == 0: print("BOOT OK")
	else: print("BOOT FAILED")
	get_tree().quit()

func _buttons(n: Node, out: Array) -> void:
	if n is BaseButton: out.append(n)
	for c in n.get_children(): _buttons(c, out)

# ---------------------------------------------------------------- the scenario
func _run() -> void:
	# 1. main menu
	main.show_menu()
	await _frames(3)
	if main.screen == null or main.screen.get_script() == null or not String(main.screen.get_script().resource_path).ends_with("main_menu.gd"):
		_fail("main menu did not appear"); return
	var bs: Array = []
	_buttons(main.screen, bs)
	var labels: Array = []
	for b in bs:
		if b is Button: labels.append(b.text)
	_step("main menu shown, buttons: %s" % [labels])
	if not labels.has("NEW GAME"): _fail("main menu has no NEW GAME button")

	# 2. new game, the same call main.show_creation() makes when there is no creation screen
	await main.start_game({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	await _frames(3)
	var gs = main.game
	if gs == null or gs.map == null or gs.map.player == null:
		_fail("start_game did not produce a map with a player"); return
	var m = gs.map
	_step("new game on map '%s' at %s, window open: '%s', hp %s" % [G.state["map"], m.player.hex, gs.window_name, G.player.get("hp")])
	if G.state["map"] != "eisenheim": _fail("new game does not start in eisenheim but in '%s'" % G.state["map"])
	if gs.window != null: gs.close_window()
	await _frames(2)
	if m.paused: _fail("map is still paused after closing the intro window")

	# 3. walk across town (into the clock trigger on the square)
	var before: Vector2i = m.player.hex
	var target: Vector2i = m.free_hex_near(Vector2i(34, 27))
	var first: Array = m.find_path(m.player.hex, target, m.player)
	if first.is_empty():
		_fail("find_path found no way from %s to %s" % [before, target])
	else:
		var ok := await _walk_to(m, target)
		_step("walked %s -> %s (path %d hexes), flag saw_clock=%s, time %s" % [before, m.player.hex, first.size(), G.flag("saw_clock"), G.time_text()])
		if not ok: _fail("player did not arrive at %s, stands at %s" % [target, m.player.hex])
		if not G.flag("saw_clock"): _fail("the clock trigger on the square did not fire (flag saw_clock)")
	if m.in_combat: _fail("combat started during the walk"); return

	# 4. every window (the dialogue window runs Mara's first node; put flags and quests back afterwards)
	var keep_flags: Dictionary = G.state["flags"].duplicate(true)
	var keep_quests: Dictionary = G.state["quests"].duplicate(true)
	await _windows(gs)
	G.state["flags"] = keep_flags
	G.state["quests"] = keep_quests
	if main.game != gs or gs.map != m:
		_fail("a window replaced the game screen or the map"); return

	# 5. a container
	await _container(gs, m)

	# 6. Mara
	await _mara(gs, m)

func _walk_to(m, target: Vector2i) -> bool:
	## Walks with the actor's own walk(); triggers may stop the player, so re-path a few times.
	for attempt in 6:
		if m.player.hex == target: return true
		var path: Array = m.find_path(m.player.hex, target, m.player)
		if path.is_empty(): return false
		m.player.speed = 40.0
		m.player.walk(path)
		await _wait(func(): return not m.player.moving and m.player.path.is_empty(), 15.0)
		await _frames(2)
	return m.player.hex == target

func _go(m, gs, target: Vector2i, rng: int, cb: Callable, want_window: String) -> bool:
	## The same call a mouse click makes (MapView._go), repeated when a trigger interrupts the walk.
	for attempt in 5:
		m._go(target, rng, cb)
		m.player.speed = 40.0
		if await _wait(func(): return gs.window_name == want_window, 12.0): return true
		if gs.window != null: return false
	return false

func _window_arg(name: String):
	match name:
		"dialogue": return {"id": "mara"}
		"text": return {"title": "Test", "text": "Boot test text window."}
		"loot": return {"name": "Test crate", "inv": [G.make_item(DB.items.keys()[0], 1)] if DB.items.size() > 0 else []}
		"barter": return ""
		"saveload": return "load"
		"mutation_offer": return DB.mutations.keys()[0] if DB.mutations.size() > 0 else null
	return null

func _windows(gs) -> void:
	var names: Array = []
	for f in DirAccess.get_files_at("res://scripts/ui/windows"):
		if String(f).ends_with(".gd"): names.append(String(f).get_basename())
	names.sort()
	var missing: Array = []
	for d in DOCUMENTED:
		if not names.has(d): missing.append(d)
	_step("windows found: %s" % [names])
	if missing.size() > 0: print("BOOT note: documented windows without a script yet: %s" % [missing])
	var opened := 0
	for name in names:
		if name == "mutation_offer" and DB.mutations.is_empty():
			print("BOOT note: window mutation_offer skipped (no mutations in the data)")
			continue
		var args: Array = [_window_arg(name)]
		if name == "saveload": args = ["save", "load"]
		for arg in args:
			var e0 := _log.total()
			gs.open_window(name, arg)
			await _frames(3)
			var stayed: bool = gs.window != null and gs.window_name == name
			var kids: int = gs.window.get_child_count() if gs.window != null else 0
			gs.close_window()
			await _frames(2)
			var errs := _log.total() - e0
			opened += 1
			if errs > 0: _fail("window '%s' (arg %s): %d error(s) while opening / closing" % [name, arg, errs])
			elif not stayed: print("BOOT note: window '%s' (arg %s) closed itself or was replaced right after opening" % [name, arg])
			elif kids == 0: _fail("window '%s' (arg %s) opened empty (no child nodes)" % [name, arg])
			if gs.window != null: _fail("window '%s' did not close" % name)
			if main.game != gs: return
	_step("opened and closed %d windows" % opened)

func _container(gs, m) -> void:
	var best = null
	var best_d := 9999
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		var cd = p["def"].get("container")
		if not (cd is Dictionary) or int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != "": continue
		if (cd.get("items", []) as Array).is_empty() or (p["tiles"] as Array).is_empty(): continue
		var t: Vector2i = p["tiles"][0]
		if m.hex_dist(m.player.hex, t) > 1 and (m.find_path(m.player.hex, t, m.player, 1) as Array).is_empty(): continue
		var d: int = m.hex_dist(m.player.hex, t)
		if d < best_d:
			best_d = d; best = p
	if best == null:
		_fail("no unlocked, reachable container found on the map"); return
	var have := 0
	for it in G.player["inv"]: have += int(it.get("n", 1))
	var p: Dictionary = best
	if not await _go(m, gs, p["tiles"][0], 1, func(): m.interact(p), "loot"):
		_fail("container '%s' at %s did not open the loot window (player at %s, window '%s')" % [p["id"], p["tiles"][0], m.player.hex, gs.window_name]); return
	await _frames(2)
	var inv: Array = p["def"]["container"].get("inv", [])
	var n := 0
	for it in inv: n += int(it.get("n", 1))
	_step("container '%s' (%s) opened with %d item(s)" % [p["id"], p["def"].get("name", p["def"].get("prop", "")), n])
	if n == 0: _fail("container '%s' rolled no items although its definition lists some" % p["id"])
	if gs.window.has_method("_take_all"): gs.window.call("_take_all")
	else: gs.close_window()
	await _frames(2)
	var now := 0
	for it in G.player["inv"]: now += int(it.get("n", 1))
	if now != have + n: _fail("TAKE ALL: inventory went from %d to %d items, expected %d" % [have, now, have + n])
	if gs.window != null:
		_fail("loot window still open after TAKE ALL"); gs.close_window()
	await _frames(1)

func _mara(gs, m) -> void:
	var a = null
	for x in m.actors:                                          # found by template, whatever id the map gives her
		if x.c.get("tpl", "") == "mara_voss": a = x
	if a == null or a.dead:
		_fail("no living actor with template 'mara_voss' on the map"); return
	if not await _go(m, gs, a.hex, 2, func(): m.talk(a), "dialogue"):
		_fail("walking to Mara at %s did not open her dialogue (player at %s, window '%s')" % [a.hex, m.player.hex, gs.window_name]); return
	await _frames(2)
	var win = gs.window
	var trail: Array = []
	var used := {}
	var steps := 0
	while is_instance_valid(win) and gs.window == win and steps < 40:
		var cur: Array = win.get("_cur")
		var node_id: String = win.get("_node_id")
		if trail.is_empty() or trail[-1] != node_id: trail.append(node_id)
		var pick = null
		var fallback = null
		for c in cur:
			if not c[2]: continue                               # disabled option
			if fallback == null or String(c[0].get("to", "end")) == "end": fallback = c
			if pick == null and not used.has("%s#%d" % [node_id, int(c[1])]): pick = c
		if pick == null: pick = fallback
		if pick == null:
			_fail("dialogue node '%s' shows no enabled option" % node_id); break
		used["%s#%d" % [node_id, int(pick[1])]] = true
		steps += 1
		if int(pick[1]) < 0: gs.close_window()                   # the automatic [End] line
		else: win.call("_choose", pick[0], int(pick[1]))
		await _frames(2)
	_step("Mara: %d choices through nodes %s, ended with window '%s', companions %d, quest main_silence %d" % [steps, trail, gs.window_name, G.companions(), G.quest("main_silence")])
	for c in G.state["companions"]:
		print("BOOT note: companion id '%s' name '%s' level %s, %d skills, %d inventory stacks, weapon %s" % [c.get("id"), c.get("name"), c.get("level"),
			(c.get("skills", {}) as Dictionary).size(), (c.get("inv", []) as Array).size(), c.get("eq", {}).get("weapon", {}).get("id", "none")])
	if steps == 0: _fail("Mara's dialogue offered nothing to choose")
	if is_instance_valid(win) and gs.window == win:
		_fail("Mara's dialogue did not end after 40 choices"); gs.close_window()
	elif gs.window != null: gs.close_window()
	await _frames(2)
