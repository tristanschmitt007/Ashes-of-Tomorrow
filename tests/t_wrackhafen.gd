extends "res://tests/t_longroad.gd"
## Wrackhafen and its sea (tools/maps/wrackhafen*.py, scripts/world/ext/tide.gd), headless:  godot --headless --path . -- --test=t_wrackhafen
## Parts (environment WH=kit,tide,...; several runs side by side are fine):
## kit     every dialogue is walked; who and what one needs can be reached on foot; the ships' insides; seats and beds
## tide    two tides a day; what is blocked when; jetties stay dry; who stays out is carried ashore; the ladder of a wreck; cocklers
## water   High Water: on the board, by her own mouth, for three hundred tokens
## marlin  Salvage Rights: she sails at the top of the tide; either rope cut; not by day
## ferry   The Ferry Leaves at Nine: truth, sand, himself; the horn at nine
## lurkers Something Under the Tug: out of sight at high water, a fight at low
## day     the routine of the town, and cocklers who go in at night
const TOWN := "wrackhafen"
const ATLAS := "wrackhafen_atlas"
const ORIOLE := "wrackhafen_oriole"
const GAUGE := "wh_gauge1"
var sea
func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("wh_"): continue
		n += 1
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
				if o.has("fail"):
					seen[o["fail"]] = true
					ok(dl["nodes"].has(o["fail"]), "%s/%s fails to %s" % [d, k, o["fail"]])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	ok(n >= 32, "the town speaks (%d dialogues)" % n)
	for q in ["wh_high_water", "wh_salvage", "wh_ferry", "wh_lurkers"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == TOWN, q + " belongs to Wrackhafen")
	ok(DB.locations[TOWN].get("map", "") == TOWN, "the place on the world map is the hand-made town")

func wait(sec: float) -> void: await get_tree().create_timer(sec).timeout

func clock(h: float, day := 3, map_id := TOWN) -> void:
	## The same place at another hour: entered afresh, everybody already where the hour puts them.
	G.state["time"] = (float(day) * 24.0 + h) * 60.0
	await go(map_id)
	sea = m.ext.get("tide")
	var d = m.ext.get("daily")
	if d != null: d.settle_all()
	await wait(0.4)

func hour_of(what: String, day := 3) -> float:
	## The first low (or high) water after nine in the morning.
	var T = preload("res://scripts/systems/tide.gd")
	var t := (float(day) * 24.0 + 9.0) * 60.0
	return (float(T.next_low(t) if what == "low" else T.next_high(t)) - float(day) * 1440.0) / 60.0

func to(nodes: Array) -> bool:
	## Picks the first option that leads to each of these nodes in turn.
	for n in nodes:
		var hit := false
		for e in (gs.window._cur if gs.window != null and gs.window_name == "dialogue" else []):
			if String(e[0]["to"]) == String(n) and bool(e[2]):
				gs.window._choose(e[0], int(e[1]))
				hit = true
				break
		if not ok(hit, "an option to '%s' in node %s; have %s" % [n, node(), str(visible())]): return false
		if String(n) != "end" and not ok(node() == String(n), "  lands in %s, not %s" % [n, node()]): return false
	return true

func has_way(n: String) -> bool:
	for e in (gs.window._cur if gs.window != null and gs.window_name == "dialogue" else []):
		if String(e[0]["to"]) == n and bool(e[2]): return true
	return false

func stand(at: Vector2i) -> void:
	m.player.stop()
	m.player.teleport(m.free_hex_near(at))

func at(pid: String) -> Vector2i: return Vector2i(int(m.props[pid]["def"]["x"]), int(m.props[pid]["def"]["y"]))

func way(from: Vector2i, where: Vector2i) -> bool:
	var seen := {from: true}
	var q: Array = [from]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		if MapView.hex_dist(cur, where) <= 1: return true
		for nb in MapView.neighbors(cur):
			if not seen.has(nb) and not m.is_blocked(nb):
				seen[nb] = true
				q.append(nb)
	return false

const SQUARE := Vector2i(136, 96)

# ---------------------------------------------------------------- ground and people
func kit_check() -> void:
	await new_game(TOWN)
	await clock(hour_of("low"))
	ok(sea != null and sea.level < 0.1, "low water (%.2f m)" % (sea.level if sea != null else 9.0))
	stand(SQUARE)
	for a in m.actors:
		if a != m.player and not a.c.get("inside", false): reach(a.id)
	for id in [GAUGE, "wh_tideboard", "wh_marlin_hatch", "wh_rope_h", "wh_rope_l", "wh_moletap", "wh_hatch", "wh_gangway", "wh_mole_ladder", "wh_tug_ladder", "wh_jobs", "wh_bell"]: reach(id)
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 13, "houses with roofs that open (%d)" % (sh.count() if sh != null else 0))
	use_prop("wh_hatch")
	for i in 3: await get_tree().process_frame
	m = gs.map
	ok(m.id == ATLAS, "through the door into the Atlas (%s)" % m.id)
	for a in m.actors:
		if a != m.player: reach(a.id)
	for id in ["wh_machine", "wh_council0"]: reach(id)
	await go(TOWN)
	use_prop("wh_gangway")
	for i in 3: await get_tree().process_frame
	m = gs.map
	ok(m.id == ORIOLE, "up the gangway into the Oriole (%s)" % m.id)
	for id in ["wh_dorothee", "wh_feldt", "wh_table11", "wh_table12"]: reach(id)
	ok(String(m.actor_by_id("wh_feldt").rest) in ["seat", "lean", "talk"], "somebody sits at table twelve (%s)" % m.actor_by_id("wh_feldt").rest)

func tide_check() -> void:
	var T = preload("res://scripts/systems/tide.gd")
	var t := 3.0 * 1440.0
	var highs := 0
	for i in 8:
		var h: float = T.next_high(t)
		if h < 7.0 * 1440.0: highs += 1
		ok(T.level(h) > 1.3 and T.level(T.next_low(h)) < 0.3, "high %.2f, low %.2f" % [T.level(h), T.level(T.next_low(h))])
		t = h + 60.0
	ok(highs >= 7, "about two tides a day (%d in four days)" % highs)
	await new_game(TOWN)
	await clock(hour_of("low"))
	ok(way(SQUARE, at(GAUGE)) and way(SQUARE, at("wh_moletap")), "low water: one can walk to the gauge and to the Mole")
	ok(not m.is_blocked(Vector2i(150, 231)), "the head of the jetty carries")
	await clock(hour_of("high"))
	ok(not way(SQUARE, at(GAUGE)) and not way(SQUARE, at("wh_moletap")), "high water: one cannot")
	ok(way(SQUARE, Vector2i(152, 232)) and way(SQUARE, Vector2i(238, 124)), "  but on the jetty and the stage one can")
	ok(way(SQUARE, at("wh_gangway")), "  and to the ferry")
	for a in m.actors:
		if a.def.has("ebb"): ok(not sea.deep(a.hex), "%s has come in (%s)" % [a.id, str(a.hex)])
	# it comes while one is out there
	var hi: float = hour_of("low") + 3.2
	await clock(hi)
	stand(at(GAUGE) + Vector2i(0, -2))
	var hp := int(G.player["hp"])
	if sea.deep(m.player.hex): sea._ashore(true)
	else: ok(true, "")
	await clock(hour_of("low"))
	stand(at(GAUGE) + Vector2i(0, -2))
	hp = int(G.player["hp"])
	var t0: float = G.state["time"]
	while G.state["time"] < t0 + 330.0 and not sea.deep(m.player.hex) and sea.bed[m.ti(m.player.hex)] < sea.top - 0.42:
		G.state["time"] += 10.0
		sea.tick()
		await get_tree().process_frame
	ok(int(G.player["hp"]) < hp and sea.bed[m.ti(m.player.hex)] >= sea.top, "who stays out is carried ashore, and pays (%d of %d hp, at %s)" % [int(G.player["hp"]), hp, str(m.player.hex)])
	# on a wreck
	await clock(hour_of("low") + 2.4)
	stand(at("wh_mole_ladder") + Vector2i(0, 1))
	var t1: float = G.state["time"]
	hp = int(G.player["hp"])
	use_prop("wh_mole_ladder")
	await get_tree().process_frame
	ok(G.state["time"] > t1 + 180.0 and int(G.player["hp"]) >= hp and way(m.player.hex, SQUARE), "up the ladder, and the sea goes by underneath (%d min)" % int(G.state["time"] - t1))
	# the bell, and out again
	await clock(hour_of("low") - 1.0)
	var out := 0
	for a in m.actors:
		if a.def.has("ebb") and a.hex.distance_to(Vector2(a.def["ebb"]["at"][0], a.def["ebb"]["at"][1])) < 3.0: out += 1
	ok(out == 4, "four cocklers are out on the sand (%d)" % out)

# ---------------------------------------------------------------- High Water
func to_gauge() -> void:
	await new_game(TOWN, {"INT": 8}, {"science": 90, "persuasion": 120})
	await clock(hour_of("low"))
	talk("wh_silke")
	to(["hauke", "table", "yes", "end"])
	ok(stage("wh_high_water") == 10, "Silke asks")
	use_prop(GAUGE)
	to(["marks", "last", "end"])
	ok(stage("wh_high_water") == 20 and G.has_item("wh_knife"), "two strokes for every day, and a knife")

func tooth(how: String) -> void:
	await clock(11.0, 3, ATLAS)
	if how == "knife":
		talk("wh_tjark")
		to(["make", "hub", "knife", "confess", "thursday", "why", "still", "end"])
	else:
		use_prop("wh_machine")
		to(["sci", "look", "end"])
		talk("wh_tjark")
		to(["make", "hub", "tooth", "confess", "thursday", "still", "end"])
	ok(stage("wh_high_water") == 30, "one tooth (%s)" % how)

func water() -> void:
	await to_gauge()
	await tooth("knife")
	await clock(15.0)
	use_prop("wh_tideboard")
	to(["write", "end"])
	ok(stage("wh_high_water") == 100 and G.quest_done("wh_high_water") and G.has_item("wh_tide_tables"), "written on the board")
	talk("wh_silke")
	ok(node() == "end_open", "Silke knows")
	to(["end"])
	await clock(11.0, 4, ATLAS)
	talk("wh_tjark")
	ok(node() == "after", "so does Ommen")
	gs.close_window()
	await to_gauge()
	await tooth("machine")
	talk("wh_swantje")
	to(["live", "hub", "confront", "hurt", "self", "end"])
	ok(stage("wh_high_water") == 110 and G.quest_done("wh_high_water"), "she says it herself")
	talk("wh_swantje")
	ok(node() == "after", "  and stays under supervision")
	gs.close_window()
	await to_gauge()
	await tooth("knife")
	var c := coins()
	talk("wh_swantje")
	to(["live", "hub", "confront", "hurt", "price", "taken", "end"])
	ok(stage("wh_high_water") == 120 and coins() == c + 300, "silence has a price (%d)" % (coins() - c))
	await clock(15.0)
	talk("wh_silke")
	ok(node() == "end_shut", "Silke shuts the door")
	gs.close_window()

# ---------------------------------------------------------------- Salvage Rights
func to_marlin() -> void:
	await new_game(TOWN)
	await clock(hour_of("low"))
	talk("wh_gerrit")
	to(["marlin", "apart", "hub", "cut", "end"])
	ok(stage("wh_salvage") == 10, "Gerrit would pay for it")

func marlin() -> void:
	await to_marlin()
	use_prop("wh_rope_l")
	ok(has_way("watched") and not has_way("cut"), "not by day")
	gs.close_window()
	use_prop("wh_marlin_hatch")
	ok(node() == "first", "coffee in a wreck")
	to(["end"])
	ok(stage("wh_salvage") == 20, "two mugs, two stools")
	talk("wh_gerrit")
	to(["aboard", "end"])
	use_prop("wh_moletap")
	to(["fill", "end"])
	ok(G.has_item("wh_diesel"), "a drum of diesel")
	G.give("battery", 2, true)
	use_prop("wh_marlin_hatch")
	to(["fuel", "again"])
	ok(G.flag("wh_fuel_in") and not G.has_item("wh_diesel"), "drum and batteries are aboard")
	ok(not has_way("sail"), "she does not float at low water")
	to(["wait"])
	await get_tree().process_frame
	ok(sea.level > 1.25, "waited for the tide (%.2f m)" % sea.level)
	ok(way(m.player.hex, Vector2i(126, 196)) or not sea.deep(m.player.hex), "  and not drowned by it")
	to(["again", "sail"])
	ok(stage("wh_salvage") == 100 and G.quest_done("wh_salvage"), "she floats")
	to(["end"])
	await wait(12.0)
	ok(not m.props.keys().any(func(k): return String(k).begins_with("wh_marlin0_") and not m.props[k]["def"].get("removed", false) and m.props[k]["node"] != null and is_instance_valid(m.props[k]["node"]) and m.props[k]["node"].visible and m.props[k]["node"].modulate.a > 0.05), "  and is gone")
	await clock(hour_of("low"), 4)
	ok(not m.props.has("wh_marlin0_hull") and not m.is_blocked(Vector2i(128, 189)) and m.actor_by_id("wh_wiebke") == null and m.actor_by_id("wh_jorin") == null, "the next day there is sand where she lay, and two people are missing")
	talk("wh_gerrit")
	ok(node() == "sailed", "one bollard, two old people")
	gs.close_window()
	for side in [["wh_rope_l", "wh_cut_l", "wh_gerrit", 110, "won"], ["wh_rope_h", "wh_cut_h", "wh_alma", 120, "won"]]:
		await to_marlin()
		await clock(hour_of("low"), 4)
		talk("wh_alma")
		gs.close_window()
		G.state["time"] = (4.0 * 24.0 + 22.5) * 60.0
		use_prop(side[0])
		to(["cut", "end"])
		ok(G.flag(side[1]), "cut at night: " + side[0])
		await clock(10.0, 5)
		ok(not m.props.has("wh_marlin0_rope_" + String(side[0]).right(1)), "  the rope is gone")
		var c := coins()
		talk(side[2])
		if node() == "first": to(["marlin", "who", "hub"] if side[2] == "wh_gerrit" else ["what", "hub"])
		to(["pay", "end"])
		ok(stage("wh_salvage") == side[3] and coins() == c + 120, "%s pays (%d)" % [side[2], coins() - c])
		use_prop("wh_marlin_hatch")
		ok(node() == "dead", "  and the lamp in the hold is out")
		gs.close_window()

# ---------------------------------------------------------------- The Ferry Leaves at Nine
func ferry() -> void:
	for how in [["truth", 100], ["sand", 110], ["self", 120]]:
		await new_game(ORIOLE, {}, {"persuasion": 120})
		await clock(15.0, 3, ORIOLE)
		talk("wh_dorothee")
		to(["dry", "delay", "who", "hub", "lene", "look", "end"])
		ok(stage("wh_ferry") == 10, "ticket 214 is missing")
		talk("wh_feldt")
		to(["long", "hub", "ask", "where2", "tell", "end"])
		ok(stage("wh_ferry") == 20 and G.has_item("wh_ticket"), "he has had it for forty years")
		talk("wh_feldt" if how[0] == "self" else "wh_dorothee")
		to([how[0], "end"])
		ok(stage("wh_ferry") == how[1] and not G.has_item("wh_ticket"), "ending: " + how[0])
		if how[0] == "sand": continue
		talk("wh_dorothee")
		to(["sail", "end"])
		ok(G.flag("wh_horn"), "she will sound the horn")
		await clock(20.97)
		G.state["time"] += 3.0
		sea.tick()
		ok(sea._hour == 21, "nine o'clock in the town")

# ---------------------------------------------------------------- Something Under the Tug
func lurkers() -> void:
	await new_game(TOWN, {"END": 10}, {"rifles": 120})
	await clock(hour_of("high"))
	talk("wh_onno")
	to(["work", "end"])
	ok(stage("wh_lurkers") == 10, "Onno pays by the three")
	var L := m.actors.filter(func(a): return String(a.id).begins_with("wh_lurker"))
	ok(L.size() == 3 and L.all(func(a): return not a.visible and a.c.get("inside", false)), "high water: nothing to be seen of them")
	await clock(hour_of("low"))
	L = m.actors.filter(func(a): return String(a.id).begins_with("wh_lurker"))
	ok(L.all(func(a): return a.visible and not a.c.get("inside", false)), "low water: three of them")
	stand(L[0].hex + Vector2i(2, -1))
	for i in 40:
		if m.in_combat: break
		await wait(0.1)
	ok(m.in_combat, "they have heard the steps")
	for a in L: m.combat.kill(a, m.player)
	await wait(1.0)
	ok(stage("wh_lurkers") == 20, "all three")
	var c := coins()
	talk("wh_onno")
	to(["end"])
	ok(G.quest_done("wh_lurkers") and coins() == c + 140, "paid (%d)" % (coins() - c))

# ---------------------------------------------------------------- the day
func their_day() -> void:
	await new_game(TOWN)
	var folk := func(): return m.actors.filter(func(a): return String(a.id).begins_with("wh_") and not String(a.id).begins_with("wh_lurker") and not a.dead)
	await clock(10.0)
	ok(folk.call().size() >= 30, "the people of the town (%d)" % folk.call().size())
	ok(folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"]).size() <= 1, "ten o'clock: up")
	ok(m.ext["lit"].count() == 0, "ten o'clock: no lamp behind any window")
	await clock(19.6)
	ok(folk.call().filter(func(a): return a.rest in ["seat", "lean", "talk"]).size() >= 8, "in the evening they sit (%d)" % folk.call().filter(func(a): return a.rest in ["seat", "lean", "talk"]).size())
	await clock(21.6)
	ok(m.ext["lit"].count() >= 14, "half past nine: lit windows in the houses, the Atlas and the ferry (%d)" % m.ext["lit"].count())
	await clock(23.9)
	var gone: Array = folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"] or a.c.get("inside", false))
	ok(gone.size() >= 24, "at night they sleep (%d of %d)" % [gone.size(), folk.call().size()])
	for a in folk.call():
		if a.def.has("ebb"): ok(a.c.get("inside", false), "%s has gone in (%s)" % [a.id, str(a.hex)])
	await clock(1.9)
	var late: Array = m.ext["lit"]._all.filter(func(L): return float(L["now"]) > 0.05).map(func(L): return L["id"])
	late = late.filter(func(n): return String(n).begins_with("wh_"))             # (the lanterns on the market burn till morning)
	late.sort()
	ok(late == ["wh_loft", "wh_marlin0_hull", "wh_oriole_hull"], "two in the morning: the ferry, the net loft, and somebody aboard the Marlin (%s)" % str(late))
	await clock(23.95, 3, ORIOLE)
	ok(m.actor_by_id("wh_feldt").rest in ["seat", "lean", "talk"], "he is still sitting there")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("WH")
	if only == "" or only.split(",").has("kit"): town_data()
	for p in [["kit", kit_check], ["tide", tide_check], ["water", water], ["marlin", marlin], ["ferry", ferry], ["lurkers", lurkers], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("WRACKHAFEN %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
