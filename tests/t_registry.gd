extends Node
## The Registry behind the First Door and the end of the main quest (headless):  godot --headless --path . -- --test=t_registry
##  * The way in from the antechamber, and every room of it can be walked to.
##  * The hearing: the paper copy, the dead man's stamp, a woken witness; the pressroom's fuse; the ushers when nobody saw to them.
##  * All nine decisions: entered, the people of that ending stand in the hall, and the First Door leads to its ending screen.
const ENDS := {1: "restoration", 2: "free_settlements", 3: "dictatorship", 4: "mutant_dawn", 5: "scientific_rule", 6: "green_return", 7: "empire", 8: "collapse", 9: "collapse"}
const SAYS := {1: "Strike the amendment", 2: "Break the three seals", 3: "[To the officer", 4: "[To the singing", 5: "The Archive lent me", 6: "Then let the Roots", 7: "I keep the seals", 8: "Sign the petition", 9: "Sell the hall"}
const CROWD := {1: 13, 2: 13, 3: 5, 4: 5, 5: 3, 6: 13, 7: 0, 8: 5, 9: 4}
var main
var fails := 0
var checks := 0
var gs: GameScreen
var m: MapView
var ended := ""

func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _frames(n := 3) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void:
	G.reset()
	seed(7)
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.player = G.state["player"]
	G.state["time"] = 40.0 * 1440.0 + 600.0
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await _enter()
	G.request.connect(func(kind, arg): if kind == "ending": ended = String(arg))
	await _test_place()
	await _test_talks()
	await _test_ushers()
	for k in ENDS: await _test_end(k)
	print("REGISTRY OK" if fails == 0 else "REGISTRY: %d checks FAILED" % fails, "  (%d checks)" % checks)
	get_tree().quit(0 if fails == 0 else 1)

func _enter(map_id := "registry", spawn := "default") -> void:
	await gs.enter_map(map_id, spawn)
	await _frames(4)
	m = gs.map

func _talk(id: String) -> void:
	gs.close_window()
	G.ctx = {}
	gs.open_window("dialogue", {"id": id})
	await _frames(2)

func _opts() -> Array:
	return (gs.window._cur as Array).map(func(q): return String(q[0].get("text", ""))) if gs.window != null and gs.window_name == "dialogue" else []

func _pick(part: String) -> bool:
	if gs.window == null or gs.window_name != "dialogue": return false
	var o: Array = gs.window._cur
	for i in o.size():
		if String(o[i][0].get("text", "")).contains(part) and o[i][2]:
			gs.window._choose(o[i][0], o[i][1])
			await _frames(2)
			return true
	return false

func _has(part: String) -> bool:
	return _opts().any(func(t): return String(t).contains(part))

func _node() -> String:
	return String(gs.window._node_id) if gs.window != null and gs.window_name == "dialogue" else ""

func _test_place() -> void:
	print("the place")
	ok(m.id == "registry" and m.actors.filter(func(a): return is_instance_valid(a) and a.id.begins_with("reg_usher")).size() == 2, "two ushers by the wall, nobody else (%d)" % m.actors.size())
	ok(not m.actors.any(func(a): return String(a.c.get("dialogue", "")) == "reg_woken"), "everybody is asleep")
	for pid in ["reg_brandt", "reg_212", "reg_cabin", "reg_file_am", "reg_file_deaths", "reg_vigil", "reg_press", "reg_press_power", "reg_chair", "reg_first_door", "reg_temp", "reg_ledger_desk"]:
		var p: Dictionary = m.props.get(pid, {})
		if p.is_empty(): ok(false, pid + " is there"); continue
		var way := false
		var sz: Vector2i = p["size"]
		for y in range(int(p["def"]["y"]) - 1, int(p["def"]["y"]) + sz.y + 1):
			for x in range(int(p["def"]["x"]) - 1, int(p["def"]["x"]) + sz.x + 1):
				if not way and not m.is_blocked(Vector2i(x, y)) and not m.find_path(m.player.hex, Vector2i(x, y), m.player, 0).is_empty(): way = true
		ok(way, "one can walk to %s" % pid)
	var tags := {}
	for pid in m.props:
		if String(m.props[pid]["def"].get("prop", "")).begins_with("rg_drawers"): tags[pid] = true
	ok(tags.size() * 12 == 216, "eighteen banks of twelve drawers (%d)" % tags.size())

func _test_talks() -> void:
	print("before the hearing")
	await _talk("reg_brandt")
	ok(not _has("pocket watch"), "no watch, no watch to give")
	G.give("e2_watch_brandt", 1, true)
	await _talk("reg_brandt")
	ok(await _pick("pocket watch") and G.flag("reg_watch_given") and not G.has_item("e2_watch_brandt"), "Brandt has his watch back")
	await _talk("reg_212")
	ok(await _pick("[Lie down in it") and G.flag("reg_212_tried"), "drawer 212 fits")
	var t0 := G.num("echo_trust")
	await _talk("reg_voice")
	ok(await _pick("I won't lie") and G.num("echo_trust") == t0 + 1.0 and _node() == "after", "cabin 213: an honest answer counts")
	await _talk("reg_voice")
	ok(_node() == "again" and await _pick("ushers") and G.flag("reg_knows_fuse"), "the voice knows about the fuse")
	await _talk("a38_hearing")
	ok(_node() == "sit" and await _pick("[Sit down") and await _pick("[Hear the rest.]") and _node() == "session", "the hearing is opened")
	ok(G.quest("main_second_door") == 20, "stage 20")
	ok(not _has("One seal is stamped") and not _has("dead for seven years"), "nothing read, nothing to argue with")
	await _talk("reg_file_am")
	ok(await _pick("One seal") and G.has_item("sb_amendment"), "the paper copy of the amendment")
	await _talk("reg_file_deaths")
	ok(await _pick("Who stamped it?") and _node() == "who" and G.flag("reg_read_lenz"), "the dead man's stamp")
	await _talk("reg_vigil")
	for part in ["my town", "the twelve", "Halls B and C", "worthless", "Two hundred and thirteen", "What do you want"]:
		ok(await _pick(part) and await _pick("[Go on.]"), "the Registrar answers: %s" % part)

func _test_ushers() -> void:
	print("the ushers")
	m.player.teleport(Vector2i(14, 9))
	G.state["flags"].erase("a38_hearing_won")
	await _talk("a38_hearing")
	await _pick("I have heard enough")
	ok(await _pick("Break the three seals") and _node() == "objection", "nobody saw to them: the Committee calls the ushers")
	await _pick("[Get out of the chair.]")
	await _frames(4)
	ok(m.in_combat and G.flag("reg_ushers_hostile"), "they stand up, and it is a fight")
	await _talk("a38_hearing")
	ok(_node() == "busy", "no hearing while they are on their feet")
	gs.close_window()
	for a in m.actors.duplicate():
		if is_instance_valid(a) and a.id.begins_with("reg_usher"): a.die()
	m.combat._check_end()
	await _frames(4)
	ok(not G.alive("reg_usher_a") and not G.alive("reg_usher_b"), "both are down")
	await _talk("a38_hearing")
	await _pick("I have heard enough")
	ok(_node() == "decide" and _has("Break the three seals"), "the chair may decide")
	await _pick("[Not yet.]")
	# the other ways, each with the ushers on their feet again
	for way in ["reg_press_dead", "reg_ushers_down", "a38_hearing_won"]:
		G.state["maps"].erase("registry")
		for q in ["reg_press_dead", "reg_ushers_down", "a38_hearing_won", "reg_ushers_hostile"]: G.state["flags"].erase(q)
		m.def = {}
		await _fresh()
		G.player["skill_pts"]["engineering"] = 90
		G.player["skill_pts"]["persuasion"] = 90
		if way == "reg_press_dead":
			await _talk("reg_press")
			ok(await _pick("pull the main fuse") and G.flag(way), "the main fuse is pulled")
		elif way == "reg_ushers_down":
			await _talk("reg_vigil")
			ok(await _pick("stand down") and G.flag(way), "the Registrar stands them down")
		else:
			await _talk("a38_hearing")
			ok(await _pick("One seal is stamped") and G.flag(way), "the objection is in order")
			await _pick("[Go on.]")
			ok(await _pick("dead for seven years") and G.flag("reg_lenz_exposed"), "one of them had to go up and do it")
			await _pick("[Go on.]")
			ok(await _pick("Call one of them") and G.flag("reg_brandt_heard"), "a sleeper is heard")
		await _talk("a38_hearing")
		await _pick("I have heard enough")
		ok(await _pick("Break the three seals") and _node() == "entered", "  and the decision stands without a fight")
		G.state["flags"].erase("reg_end")

func _fresh() -> void:
	## The place as if nobody had been there.
	gs.close_window()
	await _enter("e2_b3", "from_door")
	G.state["maps"].erase("registry")
	await _enter()
	m.player.teleport(Vector2i(14, 9))

func _test_end(k: int) -> void:
	print("decision %d: %s" % [k, ENDS[k]])
	for q in ["reg_end", "a38_dir_officer", "a38_bearer", "a38_lenz_promise", "eisenheim_lost"]: G.state["flags"].erase(q)
	G.set_flag("a38_hearing_won")
	G.set_flag("a38_in_session")
	for q in ["a38_dir_officer", "a38_bearer", "a38_lenz_promise"]: G.set_flag(q)
	for f in ["directorate", "free_cities", "archive", "roots"]: G.state["rep"][f] = 60
	for q in ["seal_census", "seal_record", "seal_passage"]:
		if not G.has_item(q): G.give(q, 1, true)
	G.state["quests"]["main_second_door"] = {"stage": 20, "log": [], "done": false, "failed": false}
	await _fresh()
	await _talk("a38_hearing")
	await _pick("I have heard enough")
	ok(await _pick(SAYS[k]) and int(G.num("reg_end")) == k and G.quest("main_second_door") == 90, "it is entered")
	ok(_node() == "entered" and await _pick("[Get up from the chair.]"), "  and one gets up")
	for i in 40:
		await _frames(1)
		if gs.map != null and gs.map != m and gs.map.player != null: break
	await _frames(4)
	m = gs.map
	var who: Array = m.actors.filter(func(a): return is_instance_valid(a) and String(a.c.get("dialogue", "")) in ["reg_woken", "reg_guests"])
	ok(m.id == "registry" and who.size() == CROWD[k], "  %d people in the hall (%d)" % [CROWD[k], who.size()])
	var up := 0                                    # the drawers stand open once the town is awake
	for pid in m.props:
		if String(m.props[pid]["def"].get("prop", "")).begins_with("rg_drawers_woken"): up += 1
	ok(up == (18 if k in [1, 2, 6, 8] else 0), "  %d open banks of drawers" % up)
	var mute := []
	for a in who:
		gs.close_window()
		m.talk(a)
		await _frames(2)
		if _node() in ["", "any"]: mute.append(a.id)
		gs.close_window()
	ok(mute.is_empty(), "  each of them has something to say %s" % [mute])
	for d in ["reg_voice", "reg_212", "reg_vigil", "a38_hearing"]:
		await _talk(d)
		if _node() == "" or _opts().is_empty(): ok(false, "  %s has nothing to say afterwards" % d)
	ended = ""
	await _talk("reg_leave")
	ok(_node() == "e%d" % k and _has("[Go up. It is over.]"), "  the First Door leads up")
	# (the ending screen would replace the game; the request is what counts)
	var fx: Array = gs.window._cur[0][0].get("do", []) if gs.window != null else []
	ok(fx.has("ending('%s')" % ENDS[k]) and DB.endings.has(ENDS[k]) and fx.has("quest_set('main_second_door', 100)"), "  to its ending")
	gs.close_window()
