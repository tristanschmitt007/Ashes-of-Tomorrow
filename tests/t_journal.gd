extends Node
## Journal and local map test.  godot --headless --path . -- --test=t_journal     Prints JOURNAL OK when everything passed.
var main
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func has_text(win, needle: String) -> bool:
	for t in win.texts():
		if String(t).find(needle) >= 0: return true
	return false

func need(win, needle: String, where: String) -> void:
	ok(has_text(win, needle), "%s: expected text '%s'" % [where, needle])

func need_not(win, needle: String, where: String) -> void:
	ok(not has_text(win, needle), "%s: text '%s' must not be shown" % [where, needle])

func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code; ev.physical_keycode = code; ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = code; up.physical_keycode = code; up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame

func _dungeon() -> Dictionary:
	## Two rooms joined by a closed door; a locker in the far room.
	var floor_rows: Array = []
	var wall_rows: Array = []
	for y in 9:
		var f := ""
		var wl := ""
		for x in 21:
			var edge := x == 0 or y == 0 or x == 20 or y == 8
			var mid := x == 10
			f += "a"
			wl += "K" if (edge or (mid and y != 4)) else "."
		floor_rows.append(f); wall_rows.append(wl)
	return {"id": "t34_cellar", "name": "Test Cellar", "w": 21, "h": 9, "outdoor": false, "cutaway": "all", "ambient": [0.4, 0.4, 0.4],
		"floor_key": {"a": "concrete"}, "floor": floor_rows, "wall_key": {"K": "bunker"}, "walls": wall_rows,
		"zones": [{"id": "west", "x": 1, "y": 1, "w": 9, "h": 7, "name": "West Vault"}, {"id": "east", "x": 11, "y": 1, "w": 9, "h": 7, "name": "East Vault"}],
		"props": [{"id": "t34_door", "x": 10, "y": 4, "door": {"type": "metal", "open": false}, "name": "Bulkhead"},
			{"id": "t34_locker", "prop": "locker", "x": 17, "y": 2, "name": "Rusty locker", "container": {"items": [["coin", 3]]}},
			{"id": "t34_stairs", "prop": "stairs_up", "x": 2, "y": 2, "name": "Stairs up", "to": "map:eisenheim:default"},
			{"id": "t34_pc", "prop": "console", "x": 5, "y": 1, "name": "Vault terminal", "text": "READY."}],
		"actors": [], "exits": [{"x": 19, "y": 6, "w": 1, "h": 1, "to": "map:eisenheim:default", "name": "Service tunnel"}],
		"spawns": {"default": [4, 4]}}

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 10 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var m: MapView = gs.map

	# ---------------------------------------------------------- empty journal: every tab says something
	gs.open_window("journal")
	var j = gs.window
	ok(j != null and gs.window_name == "journal", "journal window opens")
	G.state["quests"] = {}; G.state["notes"] = []; G.state["lore"] = {}; G.state["bestiary"] = {}; G.state["rep"] = {}
	var saved_factions: Dictionary = DB.factions
	DB.factions = {}
	for t in j.TABS:
		j.show_tab(t[0])
		ok(j.tab == t[0], "tab %s selected" % t[0])
		ok(j.texts().size() >= 9, "empty tab %s is not blank (%d texts)" % [t[0], j.texts().size()])
	j.show_tab("quests"); need(j, "NO ENTRIES", "empty quests")
	j.show_tab("notes"); need(j, "THE PAGE IS BLANK", "empty notes")
	j.show_tab("lore"); need(j, "NO RECORDS", "empty lore")
	j.show_tab("bestiary"); need(j, "NO FIELD NOTES", "empty bestiary")
	j.show_tab("factions"); need(j, "NO STANDING", "empty factions")
	DB.factions = saved_factions
	gs.close_window()

	# ---------------------------------------------------------- fill the state
	DB.quests["t34_side"] = {"name": "Test Errand", "cat": "side", "desc": "Carry the test parcel.", "stages": {"10": {"log": "Took the parcel."}, "20": {"log": "Delivered the parcel.", "done": true}}}
	DB.quests["t34_fail"] = {"name": "Test Promise", "cat": "faction", "desc": "A promise to break.", "stages": {"10": {"log": "Gave my word."}, "90": {"log": "Broke my word.", "failed": true}}}
	DB.lore["t34_a"] = {"title": "Test Record Alpha", "cat": "Test Files", "text": "Alpha body text."}
	DB.lore["t34_b"] = {"title": "Test Record Beta", "cat": "Test Files", "text": "Beta body text."}
	DB.lore["t34_c"] = {"title": "Test Record Gamma", "cat": "Hidden Things", "text": "Gamma body text."}
	if not DB.factions.has("directorate"):
		DB.factions["directorate"] = {"name": "The Iron Directorate", "desc": "Order, at any price.", "hq": "bastion_halden", "leader": "", "mut_attitude": -2, "ranks": [[20, "Auxiliary"], [60, "Sergeant"]]}
	DB.factions["t34_guild"] = {"name": "Test Guild", "desc": "A guild that exists for this test.", "hq": "", "leader": "", "mut_attitude": 2, "ranks": [[-100, "Stranger"], [30, "Friend of the Guild"]]}
	G.state["time"] = 10 * 60
	G.quest_set("main_silence", 10)
	G.state["time"] = 26 * 60 + 5
	G.quest_set("main_silence", 20)
	G.quest_set("t34_side", 10); G.quest_set("t34_side", 20)
	G.quest_set("t34_fail", 10); G.quest_set("t34_fail", 90)
	G.note("Mara said the pump key is in the Council house.")
	G.lore("t34_a")
	G.state["bestiary"] = {"mutant_hound": 1}
	G.state["stats"]["kills"] = 1
	G.rep_add("t34_guild", 45)
	G.rep_add("directorate", -70)
	G.set_flag("member_t34_guild")
	G.karma_add(120)

	# ---------------------------------------------------------- quests
	gs.open_window("journal", "quests")
	j = gs.window
	ok(j.tab == "quests", "journal opens on the tab given as argument")
	need(j, "ACTIVE (1)", "quests"); need(j, "COMPLETED (1)", "quests"); need(j, "FAILED (1)", "quests")
	need(j, "MAIN STORY", "quests"); need(j, "SIDE WORK", "quests"); need(j, "FACTION WORK", "quests")
	need(j, "03:17", "quests"); need(j, "Test Errand", "quests"); need(j, "Test Promise", "quests")
	j.select_quest("main_silence")
	need(j, String(DB.quests["main_silence"]["desc"]), "quest detail")
	need(j, "Day 1, 10:00", "quest detail"); need(j, "Day 2, 02:05", "quest detail")
	var tx: Array = j.texts()
	var i_new := -1; var i_old := -1
	for i in tx.size():
		if String(tx[i]).find("death certificate") >= 0 and i_new < 0: i_new = i
		if String(tx[i]).find("came back from night patrol") >= 0 and i_old < 0: i_old = i
	ok(i_new >= 0 and i_old >= 0 and i_new < i_old, "quest log is newest first (%d before %d)" % [i_new, i_old])
	j.select_quest("t34_side")
	need(j, "Carry the test parcel.", "side quest detail"); need(j, "Delivered the parcel.", "side quest detail"); need(j, "COMPLETED", "side quest detail")
	j.select_quest("t34_fail")
	need(j, "Broke my word.", "failed quest detail")
	# the list rows are real buttons
	var pressed := false
	for b in j.find_children("*", "Button", true, false):
		if String(b.text).find("Test Errand") >= 0:
			b.pressed.emit(); pressed = true
			break
	ok(pressed and j.sel["quests"] == "t34_side", "pressing a quest row selects it")

	# ---------------------------------------------------------- notes
	j.show_tab("notes")
	need(j, "pump key is in the Council house", "notes"); need(j, "NOTES (1)", "notes")
	ok(j.add_note("  Buy rope before going down.  "), "add_note accepts text")
	ok(not j.add_note("   "), "add_note rejects blank text")
	need(j, "Buy rope before going down.", "notes"); need(j, "NOTES (2)", "notes")
	ok(G.state["notes"].size() == 2 and G.state["notes"][1]["text"] == "Buy rope before going down.", "personal note stored in G.state")
	var edits: Array = j.find_children("*", "LineEdit", true, false)
	ok(edits.size() == 1, "notes tab has an input field")
	if edits.size() == 1:
		edits[0].text = "Typed into the field."
		edits[0].text_submitted.emit(edits[0].text)
		need(j, "Typed into the field.", "notes")
		ok(G.state["notes"].size() == 3, "field submit stores the note")
		j.delete_note(G.state["notes"][2])
		need_not(j, "Typed into the field.", "notes after erase")

	# ---------------------------------------------------------- lore
	j.show_tab("lore")
	need(j, "Test Record Alpha", "lore"); need(j, "TEST FILES", "lore"); need(j, "Alpha body text.", "lore")
	need_not(j, "Test Record Beta", "lore"); need_not(j, "Test Record Gamma", "lore"); need_not(j, "HIDDEN THINGS", "lore")
	need(j, "??? (1 undiscovered)", "lore")
	need(j, "%d still undiscovered" % (DB.lore.size() - 1), "lore")
	G.lore("t34_c")
	j.select_lore("t34_c")
	need(j, "Gamma body text.", "lore"); need(j, "HIDDEN THINGS", "lore")

	# ---------------------------------------------------------- bestiary
	j.show_tab("bestiary")
	var hound: Dictionary = DB.actors["mutant_hound"]
	need(j, String(hound["name"]), "bestiary"); need(j, String(hound["desc"]), "bestiary"); need(j, "Killed: 1", "bestiary")
	need(j, "Hit points", "bestiary 1 kill"); need(j, "Level", "bestiary 1 kill")
	need_not(j, "Natural attack", "bestiary 1 kill"); need_not(j, "Often carries", "bestiary 1 kill")
	need(j, "Kill 2 more", "bestiary 1 kill")
	ok(j.find_children("*", "TextureRect", true, false).size() >= 1, "bestiary shows a portrait")
	G.state["bestiary"]["mutant_hound"] = 3
	j.select_creature("mutant_hound")
	need(j, "Natural attack", "bestiary 3 kills"); need(j, "Bite", "bestiary 3 kills"); need(j, "Resistances", "bestiary 3 kills")
	need_not(j, "Often carries", "bestiary 3 kills")
	G.state["bestiary"]["mutant_hound"] = 6
	j.select_creature("mutant_hound")
	need(j, "Often carries", "bestiary 6 kills"); need(j, "Killed: 6", "bestiary 6 kills")

	# ---------------------------------------------------------- factions
	j.show_tab("factions")
	need(j, "Test Guild", "factions"); need(j, "A guild that exists for this test.", "factions")
	need(j, "Reputation +45", "factions"); ok(j.texts().has("LIKED"), "factions: standing word LIKED"); ok(j.texts().has("MEMBER"), "factions: member status"); need(j, "Rank: Friend of the Guild", "factions")
	need(j, "Reveres mutation", "factions")
	need(j, String(DB.factions["directorate"]["name"]), "factions"); need(j, "Reputation -70", "factions"); ok(j.texts().has("HATED"), "factions: standing word HATED"); ok(j.texts().has("NOT A MEMBER"), "factions: non-member status")
	var bars: Array = j.find_children("*", "ProgressBar", true, false)
	ok(bars.size() == DB.factions.size(), "one reputation bar per faction (%d / %d)" % [bars.size(), DB.factions.size()])
	var found_bar := false
	for b in bars:
		if int(b.value) == 45 and int(b.min_value) == -100 and int(b.max_value) == 100: found_bar = true
	ok(found_bar, "reputation bar carries the value")
	ok(j.standing(-100) == "Hated" and j.standing(-30) == "Disliked" and j.standing(0) == "Neutral" and j.standing(30) == "Liked" and j.standing(80) == "Honoured", "standing words")

	# ---------------------------------------------------------- stats
	j.show_tab("stats")
	need(j, "KESSLER", "stats"); need(j, "Enemies killed", "stats"); need(j, "Quests completed", "stats"); need(j, "Days survived", "stats")
	need(j, "+120", "stats"); need(j, j.karma_title(120), "stats"); need(j, "Day 2, 02:05", "stats")
	var days_ok := false
	var txs: Array = j.texts()
	for i in txs.size() - 1:
		if txs[i] == "Days survived" and txs[i + 1] == "0": days_ok = true
	ok(days_ok, "days survived is 0 after 21 hours")
	G.state["time"] = G.START_TIME + 3 * 1440 + 30
	j.show_tab("stats")
	txs = j.texts(); days_ok = false
	for i in txs.size() - 1:
		if txs[i] == "Days survived" and txs[i + 1] == "3": days_ok = true
	ok(days_ok, "days survived is 3 after three days")
	gs.close_window()
	ok(gs.window == null, "journal closes")
	gs.open_window("journal")
	ok(gs.window != null and gs.window.tab == "stats", "journal remembers the last tab")
	gs.close_window()

	# ---------------------------------------------------------- kills reach the bestiary (combat.gd)
	var before := int(G.state["bestiary"].get("mutant_hound", 0))
	var hd = m.actor_by_id("hound1")
	ok(hd != null, "hound1 exists on the map")
	if hd != null:
		m.combat.kill(hd, m.player)
		ok(int(G.state["bestiary"].get("mutant_hound", 0)) == before + 1, "a kill by the player is counted in the bestiary")
		ok(int(G.state["stats"]["kills"]) == 2, "a kill by the player is counted in stats")

	# ---------------------------------------------------------- local map, Eisenheim (outdoor: complete)
	gs.open_window("automap")
	var a = gs.window
	ok(a != null and gs.window_name == "automap", "automap window opens")
	await get_tree().process_frame
	await get_tree().process_frame
	need(a, "MAP: EISENHEIM", "automap title"); need(a, "LEGEND", "automap"); need(a, "Door, locked", "automap legend"); need(a, "Enemy in sight", "automap legend")
	ok(a.marks("player").size() == 1, "player marker")
	ok(a.zone_names().has("Clinic"), "zone names include the Clinic: %s" % str(a.zone_names()))
	ok(a.exit_labels().size() == 2 and String(a.exit_labels()[0]).find("East road") >= 0, "exits with names: %s" % str(a.exit_labels()))
	ok(a.marks("door_locked").has("Pump house door (locked)"), "locked door: %s" % str(a.marks("door_locked")))
	ok(a.marks("door_open").has("Clinic door (open)"), "open door: %s" % str(a.marks("door_open")))
	ok(a.marks("terminal").has("Clinic computer"), "terminal: %s" % str(a.marks("terminal")))
	ok(a.marks("stairs").size() >= 1, "hatch listed as a way down: %s" % str(a.marks("stairs")))
	ok(a.marks("hostile").is_empty(), "hounds far away are not drawn: %s" % str(a.marks("hostile")))
	ok(a.explored_percent() == 100 and a.explored_tiles() > 3000, "outdoor map is drawn completely (%d tiles)" % a.explored_tiles())
	ok(not a.marks("npc").has("Mara Voss"), "Mara is not known before she was seen: %s" % str(a.marks("npc")))      # a trader's cart may stand in plain sight near the gate
	# pan, zoom, views
	var s0: float = a._scale
	a.zoom_by(1.5); ok(a._scale > s0 * 1.4, "zoom in")
	a.zoom_by(1.0 / 1.5); ok(absf(a._scale - s0) < 0.01, "zoom out")
	var p0: Vector2 = a.xf() * Vector2(10, 10)
	a.pan_by(Vector2(40, -25))
	ok(((a.xf() * Vector2(10, 10)) - p0).distance_to(Vector2(40, -25)) < 0.5, "pan moves the map by the dragged distance")
	a.center_on_player()
	ok(((a.xf() * MapView.hex_center(m.player.hex)) - a._canvas.size * 0.5).length() < 1.0, "FIND ME centres the player")
	a.set_iso(false); ok(not a.iso and has_text(a, "TILTED VIEW"), "plan view")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP; wheel.pressed = true; wheel.position = Vector2(100, 100)
	s0 = a._scale
	a._on_canvas_input(wheel); ok(a._scale > s0, "mouse wheel zooms")
	a.set_iso(true); a.fit()
	var mark_pos: Vector2 = a.xf() * Vector2(52.5, 16.5)
	ok(a.hover_text(mark_pos) == "Pump house door (locked)", "hover names the marker: %s" % a.hover_text(mark_pos))
	gs.close_window()
	# seeing Mara and the hounds
	m.player.teleport(m.free_hex_near(Vector2i(46, 20)))
	m.mark_seen()
	gs.open_window("automap"); a = gs.window
	ok(a.marks("npc").has("Mara Voss"), "Mara is drawn once seen: %s" % str(a.marks("npc")))
	gs.close_window()
	m.player.teleport(m.free_hex_near(Vector2i(38, 9)))      # south of the palisade: no line of sight
	gs.open_window("automap"); a = gs.window
	ok(a.marks("hostile").is_empty(), "hounds behind the palisade are not drawn: %s" % str(a.marks("hostile")))
	gs.close_window()
	m.player.teleport(m.free_hex_near(Vector2i(39, 6)))      # north of it
	gs.open_window("automap"); a = gs.window
	ok(a.marks("hostile").size() >= 1, "hounds in sight are drawn red: %s" % str(a.marks("hostile")))
	gs.close_window()

	# ---------------------------------------------------------- local map, dungeon (only what was seen)
	G.state["maps"]["t34_cellar"] = {"def": _dungeon()}
	await gs.enter_map("t34_cellar", "default")
	gs.close_window()
	m = gs.map
	ok(m.seen_tiles.size() == 21 * 9, "exploration memory allocated")
	ok(m.seen_tiles[4 * 21 + 4] == 1 and m.seen_tiles[4 * 21 + 10] == 1, "the start room and the door are seen")
	ok(m.seen_tiles[2 * 21 + 17] == 0 and m.seen_tiles[4 * 21 + 15] == 0, "the far room behind the closed door is not seen")
	gs.open_window("automap"); a = gs.window
	need(a, "MAP: TEST CELLAR", "dungeon automap title"); need(a, "INTERIOR", "dungeon automap")
	var n_west: int = a.explored_tiles()
	ok(n_west > 40 and n_west < 21 * 9 - 50, "only part of the dungeon is drawn (%d of %d)" % [n_west, 21 * 9])
	ok(a.zone_names() == ["West Vault"], "only the seen room is named: %s" % str(a.zone_names()))
	ok(a.marks("container").is_empty() and a.exit_labels().is_empty(), "unseen container and exit are hidden")
	ok(a.marks("door_closed") == ["Bulkhead (closed)"], "closed door: %s" % str(a.marks("door_closed")))
	ok(a.marks("stairs") == ["Stairs up (to Eisenheim)"], "stairs with target: %s" % str(a.marks("stairs")))
	ok(a.marks("terminal") == ["Vault terminal"], "terminal: %s" % str(a.marks("terminal")))
	need(a, "Explored:", "dungeon automap")
	gs.close_window()
	# walk through the door: stepping marks tiles (no manual mark_seen here)
	var path: Array = m.find_path(m.player.hex, Vector2i(14, 4), m.player)
	ok(path.size() > 0, "path through the door exists")
	m.player.walk(path)
	var guard := 0
	while m.player.hex != Vector2i(14, 4) and guard < 400:
		guard += 1
		await get_tree().create_timer(0.05).timeout
	ok(m.player.hex == Vector2i(14, 4), "player walked into the far room (%s)" % str(m.player.hex))
	ok(m.seen_tiles[2 * 21 + 17] == 1, "walking reveals the far room")
	gs.open_window("automap"); a = gs.window
	ok(a.explored_tiles() > n_west, "more of the dungeon is drawn (%d > %d)" % [a.explored_tiles(), n_west])
	ok(a.zone_names().has("East Vault"), "far room named now")
	ok(a.marks("container") == ["Rusty locker (not searched)"], "seen container: %s" % str(a.marks("container")))
	ok(a.exit_labels() == ["Service tunnel (to Eisenheim)"], "exit with target name: %s" % str(a.exit_labels()))
	ok(a.marks("door_open") == ["Bulkhead (open)"], "door opened by walking through: %s" % str(a.marks("door_open")))
	gs.close_window()
	# persistence
	var seen_count := 0
	for v in m.seen_tiles: seen_count += int(v)
	m.store_state()
	ok(G.state["maps"]["t34_cellar"].get("seen", "") is String and String(G.state["maps"]["t34_cellar"].get("seen", "")) != "", "store_state writes the seen tiles")
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	await gs.enter_map("t34_cellar", "default")
	gs.close_window()
	m = gs.map
	var again := 0
	for v in m.seen_tiles: again += int(v)
	ok(again >= seen_count and m.seen_tiles[2 * 21 + 17] == 1, "seen tiles survive leaving and returning (%d >= %d)" % [again, seen_count])

	# ---------------------------------------------------------- keys: J and Tab open and close again
	for pair in [[KEY_J, "journal"], [KEY_TAB, "automap"]]:
		await _key(pair[0])
		ok(gs.window_name == pair[1], "key opens %s (got '%s')" % [pair[1], gs.window_name])
		await _key(pair[0])
		ok(gs.window == null, "the same key closes %s again (got '%s')" % [pair[1], gs.window_name])
	await _key(KEY_J)
	await _key(KEY_3)
	ok(gs.window != null and gs.window_name == "journal" and gs.window.tab == "lore", "number keys switch journal tabs")
	await _key(KEY_ESCAPE)
	ok(gs.window == null, "Esc closes the journal")

	print("CHECKS ", checks, " FAILS ", fails)
	if fails == 0: print("JOURNAL OK")
	get_tree().quit()
