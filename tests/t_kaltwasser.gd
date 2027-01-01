extends "res://tests/t_wrackhafen.gd"
## Talsperre Kaltwasser (tools/maps/talsperre*.py, scripts/world/ext/dam.gd), headless:  godot --headless --path . -- --test=t_kaltwasser
## Parts (environment KW=reach,truth,...; several runs side by side are fine):
## reach   every dialogue is walked; who and what one needs can be reached on foot, on the crest, below and inside; the cable car and every stair
## water   the lake, the chutes and the dials answer to what has been decided
## truth   The Fourth Dial: clues, the Warden, four chairs, the lake let down
## mend    the gate mended in secret    iron  Captain Ruhl let in    flood  all four gates
## pledge  Seven Years on Thursday: Dorli, the lake, a lie    bell  What Rings    grete  Grete Coughs
const TOP := "talsperre_kaltwasser"
const FOOT := "kaltwasser_foot"
const WALL := "kaltwasser_wall"
func town_data() -> void:
	var ours: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues/kaltwasser.json"))
	var n := 0
	for d in DB.dialogues:
		if not ours.has(d): continue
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
	ok(n >= 44, "the dam speaks (%d dialogues)" % n)
	for q in ["kw_four", "kw_pledge", "kw_bell", "kw_grete"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == TOP, q + " belongs to Kaltwasser")
	ok(DB.locations[TOP].get("map", "") == TOP, "the place on the world map is the hand-made dam")

func settle_map(id: String) -> void:
	for i in 300:
		await get_tree().process_frame
		if gs.map != null and gs.map.id == id and gs.map.player != null: break
	await wait(0.2)
	gs.close_window()
	m = gs.map
	ok(m.id == id, "now on %s (%s)" % [id, m.id])

func risk(n: String) -> void:
	for e in (gs.window._cur if gs.window != null and gs.window_name == "dialogue" else []):
		if String(e[0]["to"]) == n and bool(e[2]):
			gs.window._choose(e[0], int(e[1]))
			return
	ok(false, "an option to risk: %s in %s" % [n, node()])

func speak(id: String, nodes: Array) -> void:
	## a thing that talks
	use_prop(id)
	ok(node() != "", "%s opens" % id)
	to(nodes)
	gs.close_window()

func tell(id: String, nodes: Array) -> void:
	talk(id)
	to(nodes)
	gs.close_window()

func shut(id: String) -> void:
	for p in m.props:
		if m.props[p]["def"].has("door") and String(p).begins_with(id): m.props[p]["def"]["door"]["locked"] = false

func people(ids: Array, there := true) -> void:
	for id in ids: ok((m.actor_by_id(id) != null) == there, "%s %s on %s" % [id, "is" if there else "is not", m.id])

func needed(ids: Array) -> void:
	for id in ids:
		if ok(m.props.has(id), "%s is on %s" % [id, m.id]): reach(id)

func walk_to(ids: Array) -> void:
	for id in ids:
		var a = m.actor_by_id(id)
		if ok(a != null, "%s is on %s" % [id, m.id]):
			var h: Vector2i = m.free_hex_near(a.hex + Vector2i(0, 1))
			ok(way(m.player.hex, h), "  one can walk to %s at %s" % [id, str(a.hex)])

func reach_check() -> void:
	town_data()
	await new_game(TOP)
	walk_to(["kw_ruhl", "kw_soldier0", "kw_soldier1", "kw_soldier2", "kw_soldier3", "kw_kari", "kw_luzi", "kw_nell", "kw_urs"])
	needed(["kw_board", "kw_gauge", "kw_drawer", "kw_cable", "kw_tower1", "kw_tower2", "kw_tower3", "kw_tower4", "kw_table"])
	people(["kw_guest0", "kw_ottla_out", "kw_vreni_out"], false)
	speak("kw_cable", ["down", "end"])
	await settle_map(FOOT)
	walk_to(["kw_dorli", "kw_matthis", "kw_sepp"])
	needed(["kw_cabin", "kw_stones", "kw_pole", "kw_drawings", "kw_lowdoor", "kw_signpost"])
	people(["kw_guest0", "kw_foot0"], false)
	speak("kw_cabin", ["up", "end"])
	await settle_map(TOP)
	await go(WALL)
	walk_to(["kw_ottla", "kw_toni"])
	needed(["kw_desk", "kw_phone", "kw_log", "kw_fourchairs"])
	# every stair and every way out: each part of the inside is reached from some other part, and back
	var todo := ["default"]
	var been := {}
	var leads := {}
	while not todo.is_empty():
		var sp: String = todo.pop_back()
		if been.has(sp): continue
		been[sp] = true
		await go(WALL, sp)
		var ends: Array = []
		for p in m.props:
			if m.props[p]["def"].has("to"): ends.append([String(m.props[p]["def"]["to"]), at(p)])
		for e in m.def["exits"]: ends.append([String(e["to"]), Vector2i(int(e["x"]), int(e["y"]))])
		for e in ends:
			var near := false
			for dx in range(-1, 3):
				for dy in range(-1, 3):
					var t: Vector2i = e[1] + Vector2i(dx, dy)
					if not near and not m.is_blocked(t) and way(m.player.hex, t): near = true
			if not near: continue
			leads[e[0]] = true
			if e[0].begins_with("map:" + WALL + ":"): todo.append(e[0].get_slice(":", 2))
		if sp == "lower2": ok(way(m.player.hex, m.free_hex_near(Vector2i(49, 68))), "from the lower gallery into the hall")
	print("   parts seen: ", been.keys(), "  ways out: ", leads.keys())
	ok(been.size() >= 7, "both galleries are reached on foot")
	ok(leads.has("map:%s:hall" % FOOT) and leads.has("map:%s:lower" % FOOT) and leads.has("map:%s:control" % TOP), "and the ways out")
	await go(WALL, "hall")
	walk_to(["kw_balz"])
	needed(["kw_gen4"])
	await go(WALL, "upper")
	needed(["kw_plumb", "kw_gate1", "kw_gate2", "kw_gate3"])
	await go(WALL, "upper2")
	walk_to(["kw_vreni"])
	await go(WALL, "lower")
	needed(["kw_seep1", "kw_seep2", "kw_seep3", "kw_seep4", "kw_pump"])
	ok(m.actors.filter(func(a): return String(a.id).begins_with("kw_lurk")).size() == 5, "five lurkers")

# ---------------------------------------------------------------- water
func state(flags: Array, id := TOP, spawn := "default") -> void:
	for f in ["kw_truth", "kw_fixed", "kw_ruhl", "kw_drowned", "kw_ruhl_gone"]: G.state["flags"].erase(f)
	for f in flags: G.set_flag(f)
	await go(id, spawn)

func water_check() -> void:
	await new_game(TOP)
	var D = load("res://scripts/world/ext/dam.gd")
	var full := []
	for f in [[], ["kw_truth", "kw_ruhl_gone"], ["kw_drowned"], ["kw_fixed"]]:
		await state(f)
		var t = m.ext.get("tide")
		ok(t != null and m.ext.get("dam") != null, "lake and dam are there with %s" % str(f))
		var wet := 0
		for y in range(0, m.h, 2):
			for x in range(0, m.w, 2):
				if t.depth(Vector2i(x, y)) > .42: wet += 1
		full.append(wet)
		print("   ", f, " deep tiles ", wet, " ", m.ext["dam"].count())
	ok(full[0] > 800 and full[1] < full[0] / 2 and full[2] <= full[1] + 5 and full[3] == full[0], "the lake is down when it has been let down: %s" % str(full))
	await state(["kw_truth", "kw_ruhl_gone"])
	people(["kw_ottla_out", "kw_vreni_out", "kw_urs"])
	people(["kw_soldier0"], false)
	walk_to(["kw_ottla_out", "kw_vreni_out"])
	needed(["kw_church"])
	await state(["kw_truth", "kw_ruhl_gone"], FOOT)
	people(["kw_guest0", "kw_guest1", "kw_guest2", "kw_dorli", "kw_matthis", "kw_sepp"])
	walk_to(["kw_guest0", "kw_guest1", "kw_guest2"])
	await state(["kw_ruhl"])
	people(["kw_guard0", "kw_ruhl2"] if m.actor_by_id("kw_ruhl2") != null else ["kw_guard0"])
	await state(["kw_ruhl"], WALL)
	people(["kw_ottla"], false)
	ok(m.actor_by_id("kw_ruhl_in") != null or m.actor_by_id("kw_in0") != null, "the Directorate is in the control room")
	await state(["kw_drowned"])
	people(["kw_kari", "kw_luzi", "kw_nell", "kw_urs"], false)

# ---------------------------------------------------------------- The Fourth Dial
func clues() -> void:
	await new_game(TOP, {"STR": 8, "INT": 8, "CHA": 8}, {"persuasion": 140, "lockpicking": 140, "engineering": 140}, 20)
	await go(WALL)
	talk("kw_ottla")
	to(["hole", "end"])
	ok(stage("kw_four") == 10, "she says that it's nothing: The Fourth Dial begins")
	speak("kw_phone", ["l4", "l4b", "end"])
	await go(WALL, "hall")
	speak("kw_gen4", ["lift", "end"])
	await go(FOOT)
	speak("kw_stones", ["count", "end"])
	ok(stage("kw_four") == 10 and G.num("kw_clues") == 3, "three things (%d)" % G.num("kw_clues"))
	await go(TOP)
	speak("kw_drawer", ["open", "read", "end"])
	ok(stage("kw_four") == 20, "four: the Hintertal")
	await go(WALL)
	tell("kw_ottla", ["say1", "warned", "wall", "choose", "end"])
	ok(stage("kw_four") == 30, "the Warden has said it")

func truth_check() -> void:
	await clues()
	tell("kw_ottla", ["sayit", "who", "end"])
	ok(stage("kw_four") == 40, "four chairs")
	speak("kw_fourchairs", ["end"])
	await go(FOOT)
	tell("kw_dorli", ["hub", "seat", "seat2", "end"])
	tell("kw_matthis", ["seat", "yes", "end"])
	tell("kw_sepp", ["thursday", "ring", "end"])
	tell("kw_sepp", ["seat", "seat2", "end"])
	await go(WALL, "upper2")
	tell("kw_vreni", ["stones", "who", "know", "why", "hub", "seat", "yes", "end"])
	ok(G.num("kw_seats") == 4, "all four (%d)" % G.num("kw_seats"))
	await go(WALL)
	talk("kw_ottla")
	ok(has_way("ready"), "and she knows it")
	to(["ready", "end"])
	use_prop("kw_fourchairs")
	to(["vreni", "quiet", "ask", "ring", "levers", "end"])
	await settle_map(TOP)
	ok(G.quest_done("kw_four") and stage("kw_four") == 100 and G.quest_done("kw_pledge"), "said; the lake is let down (%d)" % stage("kw_four"))
	people(["kw_ottla_out", "kw_vreni_out"])
	people(["kw_ruhl", "kw_soldier0"], false)
	ok(way(m.player.hex, m.free_hex_near(m.actor_by_id("kw_ottla_out").hex)), "from the shore one can walk to her")
	var c := coins()
	tell("kw_ottla_out", ["coat", "end"])
	ok(G.has_item("kw_oilskin") and coins() == c + 320, "the oilskin and the collection")
	tell("kw_vreni_out", ["hand", "end"])
	speak("kw_church", ["ring", "end"])
	await go(WALL)
	speak("kw_desk", ["end"])
	speak("kw_phone", ["end"])

func mend_check() -> void:
	await clues()
	tell("kw_ottla", ["mend", "end"])
	await go(WALL, "hall")
	tell("kw_balz", ["some", "hub", "gate", "end"])
	ok(G.has_item("kw_key4"), "the black key")
	await go(WALL, "upper2")
	var d := ""
	for p in m.props:
		if m.props[p]["def"].has("lock") or m.props[p]["def"].get("key", "") == "kw_key4" or String(p).begins_with("kw_gd4"): d = p
	print("   the door: ", d, " ", m.props[d]["def"] if d != "" else {})
	use_prop(d)
	await wait(0.3)
	speak("kw_first", ["held", "plate", "end"])
	ok(G.has_item("kw_plate"), "the plate")
	reach("kw_gate4")
	G.give("kw_seal")
	speak("kw_gate4", ["mend", "slate", "turn", "end"])
	ok(G.quest_done("kw_four") and stage("kw_four") == 110 and not G.has_item("kw_seal"), "mended in secret")
	await go(WALL)
	tell("kw_ottla", ["sleep", "end"])
	speak("kw_desk", ["end"])

func iron_check() -> void:
	await clues()
	await go(TOP)
	talk("kw_ruhl")
	to(["want", "hub", "know", "tell", "eleven", "sure", "done"])
	var c := coins()
	to(["end"])
	await settle_map(TOP)
	ok(G.quest_done("kw_four") and stage("kw_four") == 120 and coins() == c + 520, "the Directorate has the desk (%d)" % (coins() - c))
	ok(m.actor_by_id("kw_guard0") != null, "soldiers on the crest")
	await go(WALL)
	speak("kw_desk", ["end"])
	var r = m.actor_by_id("kw_ruhl_in")
	if r != null: tell("kw_ruhl_in", ["log", "end"])

func flood_check() -> void:
	await new_game(WALL)
	use_prop("kw_desk")
	to(["lever", "sure"])
	ok(has_way("end") and has_way("done"), "one is asked twice")
	to(["done", "silence", "end"])
	ok(G.flag("kw_drowned") and stage("kw_four") == 130, "all four gates")
	await go(TOP)
	people(["kw_kari", "kw_nell", "kw_urs"], false)
	speak("kw_cable", ["end"])
	tell("kw_ruhl", ["end"])
	speak("kw_gauge", ["end"])
	await go(WALL, "hall")
	people(["kw_balz"], false)
	for e in m.def["exits"]:
		if not String(e["to"]).begins_with("map:" + FOOT): continue
		m.player.teleport(Vector2i(int(e["x"]), int(e["y"])))
		m._check_triggers()
		await wait(0.3)
		ok(gs.map.id == WALL, "nobody gets out at the foot of the wall any more")

# ---------------------------------------------------------------- the others
func pledge_start() -> void:
	await new_game(FOOT, {"CHA": 9}, {"persuasion": 140})
	tell("kw_sepp", ["thursday", "ring", "end"])
	ok(stage("kw_pledge") == 10, "line three")
	await go(WALL)
	speak("kw_phone", ["l3", "l3b", "l3c", "end"])
	ok(stage("kw_pledge") == 20, "they have managed without")

func pledge_check() -> void:
	await pledge_start()
	await go(FOOT)
	tell("kw_sepp", ["uncle", "truth1", "sit", "end"])
	tell("kw_dorli", ["hub", "sepp", "take", "end"])
	ok(stage("kw_pledge") == 100 and G.quest_done("kw_pledge"), "Dorli has a second bed")
	tell("kw_sepp", ["end"])
	await pledge_start()
	talk("kw_ottla")
	to(["end"])
	tell("kw_ottla", ["sepp", "free", "end"])
	await go(FOOT)
	tell("kw_sepp", ["uncle", "free", "left", "end"])
	ok(stage("kw_pledge") == 110 and m.actor_by_id("kw_sepp") == null, "off to the lake")
	await go(FOOT)
	people(["kw_sepp"], false)
	await pledge_start()
	await go(FOOT)
	tell("kw_sepp", ["uncle", "lie", "end"])
	ok(stage("kw_pledge") == 120, "in the spring")

func bell_check() -> void:
	await new_game(TOP)
	talk("kw_urs")
	to(["belfry", "falling", "yes", "end"])
	ok(stage("kw_bell") == 10 and G.count_item(G.player, "kw_dye") == 4, "four tins")
	speak("kw_gauge", ["rest", "end"])
	ok(stage("kw_bell") == 20, "one gate or another")
	speak("kw_tower1", ["dye", "end"])
	speak("kw_tower4", ["dye", "end"])
	ok(G.count_item(G.player, "kw_dye") == 2, "two used")
	await go(WALL, "lower")
	speak("kw_seep1", ["end"])
	ok(stage("kw_bell") == 20, "not the first")
	speak("kw_seep4", ["end"])
	ok(stage("kw_bell") == 30 and G.num("kw_clues") == 1, "the one without a number")
	await go(TOP)
	tell("kw_urs", ["spring", "end"])
	ok(G.quest_done("kw_bell") and G.count_item(G.player, "kw_char") >= 4, "and smoked char")

func grete_check() -> void:
	await new_game(WALL, {"END": 10, "INT": 9}, {"rifles": 120, "engineering": 120})
	await go(WALL, "hall")
	tell("kw_balz", ["some", "job", "end"])
	ok(stage("kw_grete") == 10, "she coughs")
	await go(WALL, "lower")
	var L := m.actors.filter(func(a): return String(a.id).begins_with("kw_lurk"))
	stand(L[0].hex + Vector2i(1, 0))
	for i in 40:
		if m.in_combat: break
		await wait(0.1)
	ok(m.in_combat, "they have heard the steps")
	for a in L: m.combat.kill(a, m.player)
	await wait(1.0)
	ok(G.num("kw_lurks") == 5, "all five (%d)" % G.num("kw_lurks"))
	speak("kw_pump", ["go", "end"])
	ok(stage("kw_grete") == 20, "it drinks")
	await go(WALL, "hall")
	var c := coins()
	tell("kw_balz", ["end"])
	ok(G.quest_done("kw_grete") and coins() == c + 180 and G.has_item("kw_spark"), "paid, and something off Ida")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("KW")
	for p in [["reach", reach_check], ["water", water_check], ["truth", truth_check], ["mend", mend_check], ["iron", iron_check], ["flood", flood_check], ["pledge", pledge_check], ["bell", bell_check], ["grete", grete_check]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("KALTWASSER %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
