extends Node
## Button sweep (A38): presses every button of every screen and window once and checks that something happens.
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_ui_buttons [--only=<context>] [--verbose=1]
## "Something happens" = after the press at least one of these is different: the screen, the open window, the text /
## state / number of the controls in the swept part of the tree, a simple member variable of the window's script
## (zoom, tab, selection ...), the game state, the settings, the log, the fight state of the map.
## Things that change by themselves between two looks (clocks, animations) are found first and left out.
## A button that changes nothing is printed as "DEAD" and fails the test, unless it stands in QUIET below with the
## reason why nothing can be seen from here. Buttons that would end the program (QUIT) are not pressed: for them the
## test only checks that a handler is connected besides the click sound.
## A disabled button is not pressed; the contexts are set up so that most are enabled (see _fixture). The disabled
## ones are listed at the end so that somebody can look at them.
var main
var gs: GameScreen
var fails: Array = []
var lines: Array = []
var total := 0
var dead: Array = []
var quiet_hits: Array = []
var second: Array = []                # buttons that did something only after a neighbour was pressed (they were the chosen one)
var not_pressed: Array = []
var disabled_seen := {}
var per_ctx := {}
var _log: _Log
var verbose := false
var refixtured := 0

## context -> [button text prefix, reason]: presses that are allowed to show no change in this fixture.
const QUIET := {
	"window:barter": [["CLEAR", "the table is empty when CLEAR is its turn"]],
	"window:worldmap": [["STOP", "not travelling when pressed"], ["RETURN", "pressed while standing on the place"]],
	"window:rest": [["STOP", "nothing to interrupt"]],
}

class _Log extends Logger:
	var errors: Array = []
	var _m := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == 1: return
		_m.lock()
		if error_type == 2 or file.ends_with(".gd") or file.ends_with("variant_utility.cpp"): errors.append("%s%s (%s:%d)" % [code, (" | " + rationale) if rationale != "" else "", file, line])
		_m.unlock()

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _fail(msg: String) -> void:
	fails.append(msg)
	print("UI FAIL: ", msg)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

# ================================================================ looking at the screen
func _buttons(n: Node, out: Array) -> Array:
	if n is Control and not (n as Control).visible: return out
	if n is BaseButton and n.is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out

func _label(b: BaseButton) -> String:
	var t := ""
	if b is Button: t = String((b as Button).text).strip_edges().replace("\n", " ")
	if t == "": t = String(b.tooltip_text).strip_edges().replace("\n", " ")
	if t == "": t = "<%s>" % b.get_class()
	for pre in ["> ", "[x] ", "[X] ", "[ ] ", "* "]:          # markers of "selected" / "ticked" are not part of the name
		if t.begins_with(pre): t = t.substr(pre.length())
	return t.strip_edges().substr(0, 60)

func _scan(root: Node) -> Array:
	## [[key, button], ...] in tree order; key = label + running number among equal labels.
	var out: Array = []
	var seen := {}
	if root == null or not is_instance_valid(root): return out
	for b in _buttons(root, []):
		var lb := _label(b)
		seen[lb] = int(seen.get(lb, 0)) + 1
		out.append(["%s #%d" % [lb, int(seen[lb])], b])
	return out

func _press(b: BaseButton) -> void:
	if b.toggle_mode: b.button_pressed = not b.button_pressed
	if b is OptionButton and (b as OptionButton).item_count > 1:
		var ob := b as OptionButton
		ob.select((ob.selected + 1) % ob.item_count)
		ob.item_selected.emit(ob.selected)
	else:
		b.button_down.emit()
		b.pressed.emit()
		b.button_up.emit()

func _retry(ctx: String, open: Callable, key: String) -> bool:
	## A press that changed nothing may be a press on what is already chosen (a tab, a list row, a radio button, a
	## fourth tag when three are allowed). Press a neighbour first, then the button again, up to four neighbours.
	var root: Node = await open.call()
	var list := _scan(root)
	var at := -1
	for i in list.size():
		if String(list[i][0]) == key: at = i
	if at < 0: return false
	var order: Array = []
	for d in [1, -1, 2, -2, 3, -3, 4, -4]:
		if at + d >= 0 and at + d < list.size(): order.append(String(list[at + d][0]))
	var tried := 0
	for alt in order:
		if tried >= 4: break
		root = await open.call()
		var nb: BaseButton = null
		for e in _scan(root):
			if String(e[0]) == alt: nb = e[1]
		if nb == null or nb.disabled or _label(nb).to_upper().begins_with("QUIT") or _label(nb).to_upper().begins_with("CLOSE") or _label(nb).to_upper() == "X": continue
		tried += 1
		_press(nb)
		await _frames(4)
		root = await open.call()
		var b: BaseButton = null
		for e in _scan(root):
			if String(e[0]) == key: b = e[1]
		if b == null or b.disabled: continue
		var s1 := _snap(root)
		await _frames(2)
		var s1b := _snap(root)
		var vol := {}
		for k in _changed(s1, s1b, {}): vol[k] = true
		_press(b)
		await _frames(4)
		var s2 := _snap(root if is_instance_valid(root) else null)
		if not _changed(s1b, s2, vol).is_empty(): return true
	return false

func _tree_sig(n: Node, out: PackedStringArray) -> void:
	if n is Control and not (n as Control).visible:
		out.append("~"); return
	if n is Label: out.append((n as Label).text)
	elif n is RichTextLabel: out.append((n as RichTextLabel).text)
	elif n is LineEdit: out.append((n as LineEdit).text)
	elif n is Range: out.append(str((n as Range).value))
	elif n is TabContainer: out.append(str((n as TabContainer).current_tab))
	elif n is ColorRect: out.append(str((n as ColorRect).color))
	elif n is TextureRect: out.append(str((n as TextureRect).texture))
	if n is Button: out.append((n as Button).text)
	if n is BaseButton: out.append(("d" if (n as BaseButton).disabled else "e") + ("p" if (n as BaseButton).button_pressed else ""))
	if n is OptionButton: out.append(str((n as OptionButton).selected))
	if n is Control: out.append(str((n as Control).modulate))
	out.append(str(n.get_child_count()))
	for c in n.get_children(): _tree_sig(c, out)

func _script_vars(o: Object, prefix: String, snap: Dictionary) -> void:
	if o == null or not is_instance_valid(o) or o.get_script() == null: return
	for p in o.get_property_list():
		if (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0: continue
		var v = o.get(p["name"])
		match typeof(v):
			TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_COLOR: snap[prefix + String(p["name"])] = str(v)
			TYPE_ARRAY: snap[prefix + String(p["name"])] = str((v as Array).size()) + ":" + str(hash(str(v).substr(0, 4000)))
			TYPE_DICTIONARY: snap[prefix + String(p["name"])] = str((v as Dictionary).size()) + ":" + str(hash(str(v).substr(0, 4000)))

func _snap(root: Node) -> Dictionary:
	var s := {}
	s["screen"] = str(main.screen.get_instance_id()) if main.screen != null and is_instance_valid(main.screen) else "none"
	var g: GameScreen = main.screen as GameScreen
	if g != null:
		s["window"] = "%s#%s" % [g.window_name, str(g.window.get_instance_id()) if g.window != null and is_instance_valid(g.window) else ""]
		_script_vars(g.window, "w.", s)
		if g.map != null and is_instance_valid(g.map) and g.map.player != null:
			s["map"] = "%s %s %s %s" % [g.map.id, g.map.in_combat, g.map.player.sneaking, g.map.player.hex]
			s["cam"] = str(g.map.get("zoom_target")) + str(g.map.get("cutaway"))
			if g.map.combat != null: s["combat"] = "%s %s %s" % [g.map.combat.active, g.map.combat.player_turn, g.map.combat.round_no]
	else:
		_script_vars(main.screen, "s.", s)
		var sub = main.screen.get("_saves") if main.screen != null and is_instance_valid(main.screen) else null      # the menu hosts settings and load
		if sub is Node and is_instance_valid(sub):
			s["window"] = str(sub.get_instance_id())
			_script_vars(sub, "w.", s)
	s["log"] = str(lines.size())
	var st: Dictionary = G.state.duplicate(false)
	st.erase("play")
	s["state"] = str(hash(JSON.stringify(st)))
	s["settings"] = str(hash(JSON.stringify(G.settings)))
	s["saves"] = str(G.list_saves().size())
	s["paused"] = str(get_tree().paused) + str(Engine.time_scale)
	if root != null and is_instance_valid(root):
		var out := PackedStringArray()
		_tree_sig(root, out)
		s["tree"] = str(hash("\u0001".join(out)))
	else: s["tree"] = "gone"
	return s

func _changed(a: Dictionary, b: Dictionary, volatile: Dictionary) -> Array:
	var out: Array = []
	for k in b:
		if volatile.has(k): continue
		if not a.has(k) or a[k] != b[k]: out.append(k)
	for k in a:
		if not b.has(k) and not volatile.has(k): out.append(k)
	return out

# ================================================================ the sweep
func _sweep(ctx: String, open: Callable, cap := 160) -> void:
	## `open` puts the context on the screen again when it is gone and returns the node whose buttons are swept.
	if _arg("only") != "" and ctx.find(_arg("only")) < 0: return
	var done := {}
	var n := 0
	var capped := false
	for round in cap + 1:
		var root: Node = await open.call()
		await _frames(2)
		if root == null or not is_instance_valid(root):
			_fail("%s: the context could not be opened" % ctx); break
		var todo: BaseButton = null
		var key := ""
		for e in _scan(root):
			var k := String(e[0])
			var b: BaseButton = e[1]
			if done.has(k): continue
			if b.disabled:
				disabled_seen["%s: %s" % [ctx, _label(b)]] = true
				continue
			todo = b; key = k
			break
		if todo == null: break
		if round == cap:
			capped = true; break
		done[key] = true
		n += 1
		total += 1
		var lbl := _label(todo)
		if lbl.to_upper().begins_with("QUIT") or lbl.to_upper().find("DESKTOP") >= 0:
			if todo.pressed.get_connections().size() < 2: _fail("%s: '%s' has no handler connected" % [ctx, lbl])
			not_pressed.append("%s: %s (would end the program; %d handlers connected)" % [ctx, lbl, todo.pressed.get_connections().size()])
			continue
		if todo.pressed.get_connections().size() + todo.toggled.get_connections().size() + todo.button_down.get_connections().size() + todo.button_up.get_connections().size() == 0 and not (todo is OptionButton) and not (todo is MenuButton) and todo.button_group == null:
			_fail("%s: '%s' has no handler connected at all" % [ctx, lbl]); continue
		# what changes by itself is not evidence
		var s0 := _snap(root)
		await _frames(3)
		var s1 := _snap(root)
		var volatile := {}
		for k in _changed(s0, s1, {}): volatile[k] = true
		_press(todo)
		await _frames(4)
		var s2 := _snap(root if is_instance_valid(root) else null)
		var diff := _changed(s1, s2, volatile)
		if verbose: print("UI   %-22s %-44s -> %s" % [ctx, key, str(diff)])
		if diff.is_empty():
			var why := ""
			for q in QUIET.get(ctx, []):
				if lbl.to_upper().begins_with(String(q[0]).to_upper()): why = String(q[1])
			if why != "": quiet_hits.append("%s: %s (%s)" % [ctx, lbl, why])
			elif await _retry(ctx, open, key): second.append("%s: %s" % [ctx, key])
			else:
				dead.append("%s: %s" % [ctx, key])
				print("UI DEAD: %s: '%s' changed nothing (volatile here: %s)" % [ctx, key, str(volatile.keys())])
	per_ctx[ctx] = n
	if capped: print("UI NOTE: %s: more than %d buttons, the rest was not pressed" % [ctx, cap])

# ================================================================ fixture: a game in which the windows have content
func _fixture() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 10 * 60
	for it in [["coin", 400], ["ammo_9mm", 40], ["bandage", 4], ["stimpak", 2], ["bread", 4], ["water_clean", 4], ["knife", 1], ["leather_jacket", 1], ["scrap_metal", 6], ["cloth", 6], ["duct_tape", 2], ["wire", 3], ["lockpick", 2], ["bedroll", 1], ["death_certificate", 1]]:
		if DB.items.has(it[0]): G.give(it[0], it[1], true)
	G.player["xp"] = 5000
	G.state["world"]["known"]["kreuzweg"] = true
	G.state["world"]["known"]["roadhouse"] = true
	G.state["world"]["x"] = 455.0; G.state["world"]["y"] = 540.0
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	await _frames(4)
	gs.close_window()
	G.quest_set("main_silence", 10)
	G.quest_set("kw_missing_minute", 10)
	G.note("A note for the journal.")
	G.lore("e2_three_seals")
	G.add_xp(2500)
	G.add_companion("mara_voss")
	G.hurt(6)
	G.player["rad"] = 60.0
	await _frames(4)
	gs.close_window()
	if not G.save_game("ui_fixture", "button sweep", true): _fail("the fixture game cannot be saved: %s" % G.can_save())

func _game() -> bool:
	## Makes sure the game screen of the fixture is up (a button may have led to the menu, an ending, another map).
	if main.screen is GameScreen and is_instance_valid(main.screen) and main.game == main.screen and main.game.map != null and main.game.map.id == "eisenheim" and int(G.player.get("hp", 0)) > 0 and not main.game.map.in_combat:
		gs = main.game
		return true
	var there := false
	for sv in G.list_saves():
		if String(sv.get("slot", "")) == "ui_fixture": there = true
	if not there or not await main.load_slot("ui_fixture"):
		# the DELETE button of the save window removes it (and other test runs share user://saves_test): build it again
		refixtured += 1
		await _fixture()
		if not (main.screen is GameScreen) or main.game == null or main.game.map == null:
			_fail("the fixture game cannot be built again"); return false
	gs = main.game
	await _frames(4)
	if gs.window != null: gs.close_window()
	return true

func _win(name: String, arg = null) -> Node:
	if not await _game(): return null
	if gs.window != null and gs.window_name == name: return gs.window
	if gs.window != null: gs.close_window()
	await _frames(1)
	gs.open_window(name, arg)
	await _frames(2)
	return gs.window if gs.window_name == name else null

# ================================================================ run
func _ready() -> void:
	_log = _Log.new()
	OS.add_logger(_log)
	verbose = _arg("verbose") == "1"
	G.logged.connect(func(t, _k): lines.append(t))
	await get_tree().process_frame
	if G.list_saves().is_empty():                          # an empty save folder: LOAD GAME would be grey
		await _fixture()
		main.show_menu()
		await _frames(3)
	# --- the title screen and what it hosts
	await _sweep("screen:main_menu", func():
		if not (main.screen != null and is_instance_valid(main.screen) and String(main.screen.get_script().resource_path).ends_with("main_menu.gd")): main.show_menu()
		await _frames(3)
		var sub = main.screen.get("_saves")
		if sub is Node and is_instance_valid(sub): main.screen.call("close_window")      # each press starts from the bare menu
		await _frames(1)
		return main.screen)
	for host in [["SETTINGS", "menu:settings"], ["LOAD GAME", "menu:load"]]:
		await _sweep(host[1], func():
			if not (main.screen != null and is_instance_valid(main.screen) and String(main.screen.get_script().resource_path).ends_with("main_menu.gd")):
				main.show_menu(); await _frames(3)
			var sub = main.screen.get("_saves")
			if not (sub is Node and is_instance_valid(sub)):
				for b in _buttons(main.screen, []):
					if _label(b).to_upper().begins_with(host[0]) and not b.disabled: b.pressed.emit()
				await _frames(3)
				sub = main.screen.get("_saves")
			return sub if sub is Node and is_instance_valid(sub) else null)
	# --- character creation
	await _sweep("screen:char_create", func():
		if not (main.screen != null and is_instance_valid(main.screen) and String(main.screen.get_script().resource_path).ends_with("char_create.gd")):
			main.show_menu(); await _frames(2)
			for b in _buttons(main.screen, []):
				if _label(b).to_upper().begins_with("NEW GAME"): b.pressed.emit()
			await _frames(4)
		return main.screen if String(main.screen.get_script().resource_path).ends_with("char_create.gd") else null, 260)
	# --- the game: HUD and every window
	await _fixture()
	await _sweep("hud", func():
		if not await _game(): return null
		if gs.window != null: gs.close_window()
		await _frames(1)
		return gs.hud)
	var plain := ["inventory", "character", "journal", "automap", "companions", "crafting", "factions", "help", "medical", "mutations", "pause", "settings", "worldmap"]
	for w in plain:
		await _sweep("window:" + w, func():
			# the companions window can send Mara home; the patient list of the medical window needs two people for its
			# rows to be a choice, so that context starts from the saved fixture again
			if w == "medical" and G.party().size() < 2 and main.screen is GameScreen:
				if not await main.load_slot("ui_fixture"): return null
				gs = main.game
				await _frames(4)
			return await _win(w))
	await _sweep("window:rest", func(): return await _win("rest", "ground"))
	await _sweep("window:saveload save", func(): return await _win("saveload", "save"))
	await _sweep("window:saveload load", func(): return await _win("saveload", "load"))
	await _sweep("window:jobs", func(): return await _win("jobs", "kreuzweg"))
	await _sweep("window:text", func(): return await _win("text", {"title": "A note", "text": "Paper."}))
	await _sweep("window:loot", func(): return await _win("loot", {"name": "Crate", "inv": [G.make_item("bandage", 2), G.make_item("ammo_9mm", 5), G.make_item("bread", 1)]}))
	await _sweep("window:barter", func(): return await _win("barter", {"actor": G.make_char("rh_lotte")}))
	await _sweep("window:dialogue", func(): return await _win("dialogue", {"id": "rh_lotte", "actor": G.make_char("rh_lotte")}))
	await _sweep("window:mutation_offer", func():
		# ACCEPT makes the mutation known and the same offer cannot come twice: offer the next one the fixture lacks
		if not await _game(): return null
		var offer := ""
		for id in DB.mutations:
			if not G.knows_mut(id) and offer == "": offer = String(id)
		return await _win("mutation_offer", offer))
	await _sweep("window:death", func(): return await _win("death"))
	# keypad and terminal belong to puzzle props of E-2: opened the way the map opens them
	for pz in [["window:keypad", "e2pz_box", "keypad"], ["window:terminal", "e2pz_fuses", "terminal"]]:
		await _sweep(pz[0], func():
			if not (main.screen is GameScreen) or main.game.map == null or main.game.map.id != "e2_b1":
				if not await _game(): return null
				await gs.enter_map("e2_b1", "default")
				await _frames(4)
			gs = main.game
			if gs.window != null and gs.window_name == pz[2]: return gs.window
			if gs.window != null: gs.close_window()
			G.set_flag("pz_e2pz_flood")                      # the basin is drained: the strongbox can be reached
			if gs.map.props.has(pz[1]): gs.map.interact(gs.map.props[pz[1]])
			await _frames(3)
			return gs.window if gs.window_name == pz[2] else null)
	# --- an ending screen
	await _sweep("screen:ending", func():
		if not (main.screen != null and is_instance_valid(main.screen) and String(main.screen.get_script().resource_path).ends_with("ending.gd")):
			await _game()
			main.show_ending("free_settlements")
			await _frames(4)
			var sc = main.screen
			for i in 80:
				if sc.finished: break
				sc.advance(); await _frames(2)
		return main.screen if String(main.screen.get_script().resource_path).ends_with("ending.gd") else null)
	OS.remove_logger(_log)
	# --- result
	print("-- buttons pressed per context:")
	for c in per_ctx: print("   %-28s %3d" % [c, int(per_ctx[c])])
	for q in quiet_hits: print("UI QUIET: ", q)
	for q in not_pressed: print("UI NOT PRESSED: ", q)
	var dis: Array = disabled_seen.keys()
	dis.sort()
	print("-- %d button(s) were disabled in this fixture and not pressed:" % dis.size())
	for d in dis: print("   ", d)
	for e in _log.errors: print("UI SCRIPT-ERROR: ", e)
	for d in dead: fails.append("dead button: " + d)
	print("-- %d button(s) did nothing at first (already chosen) and worked after a neighbour was pressed" % second.size())
	print("UI summary: %d buttons pressed in %d contexts, %d dead, %d quiet by rule, %d not pressed, %d disabled, %d script errors" % [total, per_ctx.size(), dead.size(), quiet_hits.size(), not_pressed.size(), dis.size(), _log.errors.size()])
	if refixtured > 0: print("UI NOTE: the fixture game was built again %d time(s) because its save was gone or did not load" % refixtured)
	if fails.is_empty() and _log.errors.is_empty(): print("UI BUTTONS OK")
	else:
		print("UI BUTTONS FAILED (%d)" % (fails.size() + _log.errors.size()))
		for f in fails: print("   ", f)
	get_tree().quit()
