extends "res://tests/t_kaltwasser.gd"
## Platform Nordstern (tools/maps/nordstern*.py, scripts/world/ext/rig.gd), headless:  godot --headless --path . -- --test=t_nordstern
## Parts (environment NS=reach,clock,...; several runs side by side are fine):
## reach   every dialogue is walked; who and what one needs can be reached on foot at low water on all five maps; every ladder and stair leads on
## tide    the way over the sand, the water in the tubes and how the pump lowers it, the hole in leg two, the sea under the deck
## clock   The Star in the Wrong Place: four things, the watch, leg three, Ommen's hand         burn  the gas goes down instead of up
## out     the light goes out for one night      dark  the light goes out for good              clear everything in the legs is killed
## eleven  Eleven Men: the tags, the log, the helicopter, the wall, Pastor Ulfert               fourth  The Fourth Man: soup, the deck, the sand
## boat    Focko Tammen, out and back, and where one is on the world map afterwards
const FLAT := "platform_nordstern"
const MACH := "nordstern_machine"
const LEGS := "nordstern_legs"
const HOUSE := "nordstern_quarters"
const DECK := "nordstern_top"
const T = preload("res://scripts/systems/tide.gd")

func graph() -> void:
	var ours: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues/nordstern.json"))
	for d in ours:
		var dl: Dictionary = DB.dialogues[d]
		var seen := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			seen[s["to"]] = true
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for k in dl["nodes"]:
			var t = dl["nodes"][k].get("text", "")
			if t is Array:
				for v in t:
					if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
			for o in dl["nodes"][k].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				seen[o["to"]] = true
				ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
				if o.has("fail"): seen[o["fail"]] = true
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	for q in ["ns_flare", "ns_eleven", "ns_fourth"]: ok(DB.quests.has(q), q + " is there")
	ok(DB.locations[FLAT].get("map", "") == FLAT, "the place on the world map is the hand-made rig")

func low(id: String, spawn := "default", day := 3) -> void:
	## The same place at the first low water after nine in the morning.
	G.state["time"] = float(T.next_low((float(day) * 24.0 + 9.0) * 60.0))
	await go(id, spawn)
	await wait(0.3)

func high(id: String, spawn := "default", day := 3) -> void:
	G.state["time"] = float(T.next_high((float(day) * 24.0 + 9.0) * 60.0))
	await go(id, spawn)
	await wait(0.3)

func at_hour(h: float, id: String, spawn := "default", day := 3) -> void:
	G.state["time"] = (float(day) * 24.0 + h) * 60.0
	await go(id, spawn)

func exits_near() -> Array:
	var ends: Array = []
	for p in m.props:
		if m.props[p]["def"].has("to"): ends.append([String(m.props[p]["def"]["to"]), at(p)])
	for e in m.def["exits"]: ends.append([String(e["to"]), Vector2i(int(e["x"]), int(e["y"]))])
	return ends.filter(func(e):
		for dx in range(-1, 4):
			for dy in range(-1, 4):
				var t: Vector2i = e[1] + Vector2i(dx, dy)
				if m.inside(t) and not m.is_blocked(t) and way(m.player.hex, t): return true
		return false)

func reach_check() -> void:
	graph()
	await new_game(FLAT)
	await low(FLAT)
	walk_to(["ns_krol", "ns_joost", "ns_pim"])
	needed(["ns_board", "np_stage", "ns_boat4_hull"])
	people(["ns_wim_shore"], false)
	ok(m.ext["rig"]._whole != null, "the rig stands over the sand")
	# every ladder, stair and hole, from one map to the next
	G.set_flag("ns_third_open")
	var todo := [[FLAT, "default"]]
	var been := {}
	while not todo.is_empty():
		var q: Array = todo.pop_back()
		if been.has(str(q)): continue
		been[str(q)] = true
		await low(q[0], q[1])
		for e in exits_near():
			var s: PackedStringArray = String(e[0]).split(":")
			if s.size() == 3: todo.append([s[1], s[2]])
	print("   ", been.keys())
	for q in [[MACH, "leg1"], [LEGS, "hole"], [FLAT, "hole"], [MACH, "leg1in"], [DECK, "stair_a"], [DECK, "stair_b"], [MACH, "stair_a"], [MACH, "stair_b"], [HOUSE, "deck"], [HOUSE, "up1"], [HOUSE, "up2"], [HOUSE, "bridge"], [DECK, "quarters"]]: ok(been.has(str(q)), "one gets to %s, %s" % q)
	await low(MACH, "leg1")
	needed(["ns_log", "ns_tags", "ns_ballast", "ns_bell"])
	ok(int(m.props["ns_door3"]["def"]["door"].get("lock", 0)) > 0, "the hall of leg three is locked")
	await low(MACH, "leg3")
	needed(["ns_third", "ns_vent"])
	await low(LEGS, "leg1")
	needed(["nl_pump"])
	await low(LEGS, "leg3")
	needed(["nl_tin", "nl_up3"])
	walk_to(["ns_listener"])
	await at_hour(10.0, HOUSE, "bridge")
	walk_to(["ns_ruta"])
	needed(["nq_bed", "nq_table", "nq_flarebook"])
	await at_hour(10.0, DECK, "quarters")
	needed(["nt_valve", "nt_crane", "nt_wreck", "nt_boat"])
	people(["ns_ruta_valve", "ns_wim_deck", "ns_up0"], false)
	await at_hour(15.2, DECK, "quarters")
	walk_to(["ns_ruta_valve"])
	await at_hour(15.2, HOUSE, "bridge")
	people(["ns_ruta"], false)
	ok(m.props.has("nq_table2") and m.prop_on("nq_table2") if m.has_method("prop_on") else true, "a card says where she is")

func tide_check() -> void:
	await new_game(FLAT)
	await low(FLAT)
	var stage_ := at("np_stage")
	ok(way(m.player.hex, m.free_hex_near(stage_ + Vector2i(1, 2))), "at low water one can walk to leg one")
	await high(FLAT)
	ok(not way(m.player.hex, m.free_hex_near(stage_ + Vector2i(1, 2))), "at high water one cannot")
	await low(LEGS, "leg1")
	var td = m.ext["tide"]
	var dry: float = td.level
	ok(way(m.player.hex, Vector2i(18, 17)), "at low water one gets from leg one to the hole")
	ok(way(m.player.hex, Vector2i(77, 12)), "and to leg three")
	await high(LEGS, "leg1")
	td = m.ext["tide"]
	ok(td.level > dry + 1.0, "the sea comes in (%.2f, %.2f)" % [dry, td.level])
	ok(not way(m.player.hex, Vector2i(60, 14)), "and the tube is under")
	var up: float = td.level
	G.set_flag("ns_pumped")
	for i in 25: td.tick()
	ok(td.level < up - 0.4, "the pump works against it (%.2f)" % td.level)
	await high(LEGS, "leg1")
	ok(absf(m.ext["tide"].level - (up - 0.75)) < 0.12, "three quarters of a metre less (%.2f, %.2f)" % [up, m.ext["tide"].level])
	await high(DECK)
	var rig = m.ext["rig"]
	ok(rig._sea != null and float(rig._sea.get_shader_parameter("level")) > 1.0, "the sea under the deck stands as high as it does below")
	ok(rig.burning("ns") == 1.0, "the flare burns")
	G.set_flag("ns_dropped")
	await low(FLAT)
	rig = m.ext["rig"]
	ok(rig._alt.size() == 1 and rig._alt[0]["on"] and rig._alt[0]["tiles"].size() == 2, "the container no longer hangs on the hook")
	needed(["ns_box"])

# ---------------------------------------------------------------- the flare
func need(how := "") -> void:
	await new_game(HOUSE, {"INT": 8, "STR": 8}, {"persuasion": 140, "engineering": 120, "rifles": 130, "stealth": 120})
	await at_hour(10.0, HOUSE, "bridge")
	talk("ns_ruta")
	to(["real", "what", "alone", "need", "hub", "end"])
	ok(stage("ns_flare") == 10, "she has asked for four things")

func to_watch() -> void:
	await need()
	for i in ["ns_wick", "ns_onions"]: G.give(i, 1)
	await go(FLAT)
	talk("ns_krol")
	to(["stop", "hub", "spanner"])
	risk("sp_ok")
	gs.close_window()
	ok(G.has_item("ns_spanner"), "the thirty-two out of Krol's chest")
	await at_hour(11.0, HOUSE, "bridge")
	talk("ns_ruta")
	to(["wick", "hub", "onions", "hub", "spanner", "hub", "news", "n_eis", "n_end", "hub", "end"])
	ok(stage("ns_flare") == 20, "wick, onions, spanner, news")
	talk("ns_ruta")
	to(["watch2", "end"])
	await at_hour(20.0, DECK, "quarters")
	use_prop("nt_valve")
	to(["w1", "w2"])
	risk("w2a")
	to(["w3", "w4", "end"])
	gs.close_window()
	await wait(0.3)
	var C := m.actors.filter(func(a): return String(a.c.get("tpl", a.id)).contains("ns_climber") or String(a.id).contains("ns_climber"))
	ok(C.size() == 3, "three of them on the deck (%d)" % C.size())
	for a in C: m.combat.kill(a, null)
	await wait(0.3)
	if m.in_combat: m.combat.end_combat()
	await wait(0.2)
	gs.close_window()
	use_prop("nt_valve")
	ok(node() == "w5", "and then it is quiet")
	to(["end"])
	ok(G.flag("ns_watched") and G.hour() == 7, "morning (%d)" % G.hour())
	await at_hour(7.3, HOUSE, "bridge", 4)
	talk("ns_ruta")
	to(["voice", "key", "keygo", "end"])
	ok(stage("ns_flare") == 30 and G.has_item("ns_key3"), "the key to leg three")

func to_third() -> void:
	await to_watch()
	await low(MACH, "leg1in", 4)
	use_prop("ns_third")
	ok(node() == "key", "three padlocks")
	to(["end"])
	await settle_map(LEGS)
	ok(m.player.hex.x > 76, "down the good ladder, on the shelf")
	use_prop("nl_tin")
	to(["b", "c", "end"])
	talk("ns_listener")
	to(["who", "name", "still", "radio", "know", "want", "out", "end"])
	ok(stage("ns_flare") == 40, "both of it: who was there, and who is there now")
	await at_hour(10.0, HOUSE, "bridge", 5)
	talk("ns_ruta")
	to(["me", "know"])

func clock_check() -> void:
	await to_third()
	to(["hand", "handgo", "end"])
	G.give("gears", 4)
	await at_hour(10.0, "wrackhafen_atlas", "default", 5)
	talk("wh_tjark")
	to(["make", "hub", "ns_hand1", "ns_hand2", "ns_wheels2", "end"])
	ok(not G.has_item("gears", 1), "four wheels")
	talk("wh_tjark")
	to(["ns_wait", "hub", "end"])
	await at_hour(10.0, "wrackhafen_atlas", "default", 6)
	talk("wh_tjark")
	to(["ns_ready", "ns_ready2", "end"])
	ok(G.has_item("ns_hand"), "Ommen's hand")
	await at_hour(10.0, DECK, "quarters", 6)
	use_prop("nt_valve")
	to(["hand", "end"])
	ok(stage("ns_flare") == 100 and G.quest_done("ns_flare") and not G.has_item("ns_hand"), "tock")
	await go(HOUSE, "bridge")
	talk("ns_ruta")
	to(["gift", "end"])
	ok(G.has_item("ns_thirtytwo"), "her thirty-two")
	await at_hour(10.0, "wrackhafen_atlas", "default", 7)
	talk("wh_tjark")
	to(["ns_tock", "hub", "end"])
	await at_hour(15.2, HOUSE, "bridge", 7)
	people(["ns_ruta"])

func burn_check() -> void:
	await to_third()
	to(["burn", "burn2", "end"])
	await at_hour(12.0, MACH, "leg1in", 5)
	use_prop("ns_vent")
	to(["gas", "fire", "end"])
	ok(stage("ns_flare") == 110 and G.flag("ns_burnt"), "the nest is gone")
	await go(DECK)
	ok(m.ext["rig"].burning("ns") == 0.0, "and the flare is out")
	await low(LEGS, "leg1", 6)
	people(["ns_listener", "ns_l0", "ns_l1"], false)
	await at_hour(10.0, HOUSE, "bridge", 6)
	talk("ns_ruta")
	to(["end"])
	await at_hour(10.0, "wrackhafen", "default", 7)
	people(["ns_ruta_quay"])

func out_check() -> void:
	await to_third()
	to(["out2", "out3", "end"])
	await low(LEGS, "leg3", 5)
	talk("ns_listener")
	ok(node() == "ready", "they know")
	gs.close_window()
	await high(DECK, "quarters", 5)
	use_prop("nt_valve")
	to((["outwait"] if has_way("outwait") else []) + ["out", "out2", "out3", "end"])
	ok(stage("ns_flare") == 120 and G.flag("ns_gone"), "out they went")
	await go(DECK)
	ok(m.ext["rig"].burning("ns") == 1.0, "and she lit it again")
	await low(LEGS, "leg1", 6)
	people(["ns_listener", "ns_l0"], false)
	await at_hour(10.0, HOUSE, "bridge", 6)
	talk("ns_ruta")
	to(["gift2", "end"])
	ok(G.has_item("ns_thirtytwo") and G.has_item("ns_last_bottle"), "two presents")

func dark_check() -> void:
	await need()
	await low(FLAT)
	talk("ns_krol")
	to(["stop", "said", "hub", "deal", "deal2", "end"])
	await at_hour(10.0, DECK, "quarters")
	use_prop("nt_valve")
	to(["salv", "salv2"])
	gs.close_window()
	if m.in_combat: m.combat.end_combat()
	ok(stage("ns_flare") == 130 and G.flag("ns_dark"), "the wheel is in the sea")
	await wait(0.6)
	ok(m.ext["rig"].burning("ns") == 0.0, "dark")
	await low(FLAT, "default", 4)
	var c := coins()
	tell("ns_krol", ["end"])
	ok(coins() == c + 500, "five hundred")
	await low(FLAT, "default", 5)
	people(["ns_krol", "ns_joost", "ns_pim"], false)
	await at_hour(10.0, HOUSE, "bridge", 5)
	people(["ns_ruta"], false)
	await at_hour(10.0, DECK, "quarters", 5)
	people(["ns_up0", "ns_up1", "ns_up2"])
	await low("wrackhafen", "default", 5)
	people(["ns_coast0", "ns_coast1", "ns_coast2"])

func clear_check() -> void:
	await to_third()
	gs.close_window()
	await low(LEGS, "leg1", 5)
	for a in m.actors.duplicate():
		if a != m.player and not a.dead: m.combat.kill(a, null)
	ok(G.flag("ns_hunt") and int(G.num("ns_dead_in")) >= 5, "all five (%d)" % int(G.num("ns_dead_in")))
	await at_hour(10.0, HOUSE, "bridge", 6)
	talk("ns_ruta")
	to(["empty", "end"])
	ok(stage("ns_flare") == 140 and G.has_item("ns_thirtytwo"), "one, two, four")

func eleven_check() -> void:
	await new_game(MACH)
	await at_hour(10.0, MACH, "leg1")
	people(["ns_unit0", "ns_unit1"])
	ok(G.hostile_to_player("ns_units"), "the watch units want to see a tag")
	speak("ns_tags", ["take", "end"])
	ok(not G.hostile_to_player("ns_units"), "and now one has eleven")
	ok(stage("ns_eleven") == 10 and G.has_item("ns_tags11"), "eleven tags")
	await at_hour(10.0, "wrackhafen", "default", 4)
	tell("wh_ulfert", ["ns_half", "hub", "end"])
	await at_hour(10.0, MACH, "leg1", 4)
	speak("ns_log", ["b", "end"])
	await go(DECK, "quarters")
	speak("nt_wreck", ["end"])
	G.set_flag("ns_third_open")
	await low(LEGS, "leg3", 4)
	speak("nl_tin", ["b", "c", "end"])
	ok(stage("ns_eleven") == 20, "what became of them")
	await at_hour(10.0, "wrackhafen", "default", 5)
	tell("wh_ulfert", ["ns_tags", "ns_told", "ns_shed", "ns_done", "end"])
	ok(stage("ns_eleven") == 100 and not G.has_item("ns_tags11"), "eleven oars with names on them")
	await go(DECK, "stair_a")
	people(["ns_unit2"])
	ok(not G.hostile_to_player("ns_units"), "everybody is ashore: the units are content")
	await at_hour(10.0, "wrackhafen", "default", 6)
	reach("ns_oar0")
	tell("wh_ulfert", ["ns_after", "hub", "end"])

func fourth_check() -> void:
	await new_game(FLAT)
	G.give("flashlight", 1)
	await low(FLAT)
	talk("ns_krol")
	to(["four", "look", "seek", "end"])
	ok(stage("ns_fourth") == 10, "there were four of them")
	tell("ns_pim", ["rep", "end"])
	await at_hour(10.0, DECK, "stair_a", 4)
	use_prop("nt_crane")
	to(["who", "wim", "pim", "down", "down2", "end"])
	ok(stage("ns_fourth") == 30, "down")
	await wait(0.2)
	people(["ns_wim_deck"])
	ok(m.actors.filter(func(a): return a.c.get("name", "") == "Wim Tjaden").size() == 1, "one of him")
	talk("ns_wim_deck")
	if has_way("go"): to(["go", "end"])
	else: to(["wait", "go", "end"])
	await wait(0.2)
	people(["ns_wim_deck"], false)
	await go(DECK, "stair_a")
	people(["ns_wim_deck"], false)
	await low(FLAT, "default", 5)
	people(["ns_wim_shore"])
	var c := coins()
	tell("ns_krol", ["home32", "end"])
	ok(stage("ns_fourth") == 100 and coins() == c + 160, "counted twice")

func boat_check() -> void:
	await new_game("wrackhafen", {}, {}, )
	G.give("coin", 200)
	await high("wrackhafen", "default", 3)
	walk_to(["ns_focko"])
	talk("ns_focko")
	var t0: float = G.state["time"]
	to(["rig", "go", "end"])
	await settle_map(MACH)
	ok(G.state["time"] - t0 >= 110.0, "two hours")
	var l: Dictionary = DB.locations[FLAT]
	ok(absf(float(G.state["world"]["x"]) - float(l["x"])) < 1.0 and G.state["world"]["known"].has(FLAT), "on the world map one is at the rig")
	use_prop("ns_bell")
	to(["come", "end"])
	await settle_map("wrackhafen")
	l = DB.locations["wrackhafen"]
	ok(absf(float(G.state["world"]["x"]) - float(l["x"])) < 1.0, "and back in Wrackhafen")
	ok(way(m.player.hex, Vector2i(136, 60)), "the stage is part of the town")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("NS")
	for p in [["reach", reach_check], ["tide", tide_check], ["clock", clock_check], ["burn", burn_check], ["out", out_check], ["dark", dark_check], ["clear", clear_check], ["eleven", eleven_check], ["fourth", fourth_check], ["boat", boat_check]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("NORDSTERN %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
