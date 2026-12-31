extends Node
## The drains under Eisenheim and what makes a sewer (headless):  godot --headless --path . -- --test=t_sewer
##  * Ways in and out: manhole, outfall and hatch lead to their places and back; every room can be reached.
##  * The water falls: "patches" (docs/ARCHITECTURE.md, section 7) turn water into mud, open the way and lift out what lay under it.
##  * High Water (data/quests/sewer.json): both orders of the gates, the Lodger stands up or leaves by the open grate, and the
##    three endings: the secret kept, told to Raabe, Irmel Sasse comes up.
##  * The look (scripts/world/ext/sewer.gd): mist, kerbs, falling water, daylight by the hour, and what follows the player in
##    the water: it keeps off, hides from the flashlight, and is gone with the water.
##  * Generated sewers get the same water and masonry, without any of it in the save.
const Ground = preload("res://scripts/world/ground.gd")
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)
	return cond

func _frames(n := 3) -> void:
	for i in n: await get_tree().process_frame

func _new(map_id: String, spawn := "default", before := []) -> void:
	if gs != null and is_instance_valid(gs):
		gs.close_window()
		if gs.map != null:                      # the map of the game before must not store itself into the new one
			if gs.map.in_combat: gs.map.combat.end()
			gs.map.queue_free()
			gs.map = null
			await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	G.run(before)
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await _go(map_id, spawn)

func _go(map_id: String, spawn := "default") -> void:
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	m = gs.map

func _use(id: String) -> void:
	gs.close_window()
	if not ok(m.props.has(id), "%s is on the map" % id): return
	m.interact(m.props[id])
	await _frames(4)
	for i in 60:
		if gs.map != null and gs.map.player != null and gs.map.is_inside_tree(): break
		await get_tree().process_frame
	m = gs.map
	m._on_player_step()          # the triggers under the feet
	await _frames(1)

func _door(t: Vector2i) -> bool:
	return m.prop_tile.has(t) and m.prop_tile[t]["def"].has("door")

func _reach(from: Vector2i, doors := true) -> Dictionary:
	## tiles one can walk to (doors count as open)
	var seen := {from: true}
	var todo: Array = [from]
	while not todo.is_empty():
		var t: Vector2i = todo.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + o
			if seen.has(n) or not m.inside(n): continue
			if m.blocked[m.ti(n)] != 0 and not (doors and _door(n)): continue
			seen[n] = true
			todo.append(n)
	return seen

func _talk(id: String) -> bool:
	gs.close_window()
	var a = m.actor_by_id(id)
	if not ok(a != null, "%s is there" % id): return false
	m.talk(a)
	return ok(gs.window != null and gs.window_name == "dialogue", "%s talks" % id)

func _say(part: String) -> bool:
	if gs.window == null or gs.window_name != "dialogue": return ok(false, "nobody to say '%s' to" % part)
	for e in gs.window._cur:
		if G.fmt(String(e[0].get("text", ""))).begins_with(part):
			gs.window._choose(e[0], int(e[1]))
			return true
	var all: Array = []
	for e in gs.window._cur: all.append(e[0].get("text", ""))
	return ok(false, "'%s' can be said here %s" % [part, all])

# ---------------------------------------------------------------- ways
func _t_ways() -> void:
	print("ways in and out")
	await _new("eisenheim")
	var town := _reach(m.player.hex)
	for id in ["sew_manhole", "sew_outfall", "sew_workshop"]:
		var p = m.props.get(id)
		var near := false
		if p != null:
			var c := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if town.has(c + Vector2i(dx, dy)): near = true
		ok(near, "%s can be walked up to in the town" % id)
	await _use("sew_workshop")
	ok(m.id == "eisenheim", "the hatch in the workshop is bolted from below")
	await _use("sew_manhole")
	ok(m.id == "eisenheim_sewer" and m.player.hex == Vector2i(14, 10), "the manhole leads into the shaft under the square")
	var dry := _reach(m.player.hex)
	for e in [["the warden's post", Vector2i(24, 13)], ["the west sluice", Vector2i(12, 28)], ["the east sluice", Vector2i(54, 23)], ["the tool store", Vector2i(21, 27)], ["the rats", Vector2i(30, 30)], ["the catwalk", Vector2i(43, 22)], ["the hatch", Vector2i(45, 34)], ["the outfall", Vector2i(4, 24)]]:
		ok(dry.has(e[1]), "one can walk to %s" % e[0])
	ok(not dry.has(Vector2i(38, 32)), "the still behind the flooded crawl is out of reach while the water stands")
	var wet_actors: Array = []
	for a in m.actors:
		if m.floor_type[m.ti(a.hex)] == "water": wet_actors.append(a.id)
	ok(wet_actors.is_empty() and m.actor_by_id("sew_lodger") == null, "nobody stands in the water, and what lives in it is not seen %s" % str(wet_actors))
	await _use("sew_hatch")
	ok(m.id == "eisenheim" and G.flag("sew_hatch_open") and m.player.hex == Vector2i(47, 40), "the ladder comes out in the workshop")
	await _use("sew_workshop")
	ok(m.id == "eisenheim_sewer" and m.player.hex == Vector2i(45, 34), "and from then on the hatch opens from above too")
	await _go("eisenheim", "outfall")
	await _use("sew_outfall")
	ok(m.id == "eisenheim_sewer" and m.player.hex == Vector2i(4, 24), "the outfall in the south wall leads in behind the bars")
	ok(_door(Vector2i(7, 23)) and m.blocked[m.ti(Vector2i(7, 23))] == 1 and m.opaque[m.ti(Vector2i(7, 23))] == 0, "the grate is locked, and one sees through it")
	G.give("sew_keys", 1, true)
	m.interact(m.props["sew_grate"])
	await _frames(2)
	ok(m.blocked[m.ti(Vector2i(7, 23))] == 0 and G.flag("sew_grate_open"), "the warden's keys open it")

# ---------------------------------------------------------------- water and quest
func _start_quest() -> void:
	await _go("eisenheim_sewer", "post")
	await _talk("sew_irmel")
	_say("{name}".replace("{name}", G.player["name"]) + ". I was out on patrol")
	_say("What do you do down here?")
	_say("The water.")
	_say("I'll open them.")
	ok(G.quest("sew_high_water") == 10 and G.has_item("sew_keys"), "Irmel Sasse asks for the two gates and hands over her keys")
	gs.close_window()

func _gates(order: Array) -> void:
	for id in order:
		await _use("sew_sluice_" + id)
		ok(m.id == "eisenheim_sewer", "the %s gate goes up" % id)
		gs.close_window()

func _t_water() -> void:
	print("the water falls")
	await _new("eisenheim_sewer", "sluice_w")
	await _start_quest()
	await _go("eisenheim_sewer", "sluice_w")
	await _use("sew_sluice_w")
	ok(int(G.num("sew_sluices")) == 0, "without the sluice key the wheel does not turn")
	var full: int = m.ext["sewer"].water.size()
	var lip := Vector2i(20, 22)
	ok(m.floor_type[m.ti(lip)] == "water" and m.blocked[m.ti(lip)] == 1, "the channel is full to the walkway")
	G.give("sew_sluice_key", 1, true)
	await _gates(["w"])
	ok(G.quest("sew_high_water") == 20 and int(G.num("sew_sluices")) == 1, "one gate up: the quest moves on")
	var half: int = m.ext["sewer"].water.size()
	ok(half < full and m.floor_type[m.ti(lip)] == "mud" and m.blocked[m.ti(lip)] == 0, "a strip of mud has come up beside the walkway (%d tiles of water, then %d)" % [full, half])
	ok(m.floor_type[m.ti(Vector2i(13, 21))] == "metal_grate", "the bridges stay what they are")
	var box := false
	for pid in m.props:
		if String(m.props[pid]["def"].get("name", "")) == "Locker under water": box = true
	ok(box, "a locker has come out of the water in the tool store")
	await _use("sew_sluice_w")
	ok(int(G.num("sew_sluices")) == 1, "the same gate cannot be opened twice")
	await _gates(["e"])
	ok(G.quest("sew_high_water") == 30 and m.ext["sewer"].water.size() < half, "both gates up: the quest moves on and the basin runs dry (%d tiles of water left)" % m.ext["sewer"].water.size())
	var dry := _reach(m.player.hex)
	ok(dry.has(Vector2i(38, 32)), "the crawl to the still is open")
	var l = m.actor_by_id("sew_lodger")
	ok(l != null and l.hostile_now and m.floor_type[m.ti(l.hex)] != "water" and m.actor_by_id("sew_lodger_w") == null, "what lived in the water stands in the mud of the basin, once")
	ok(m.ext["sewer"].wake != null and not m.ext["sewer"].swims() or m.ext["sewer"].wake == null, "and nothing swims any more")
	# the other order, with the way out open
	await _new("eisenheim_sewer", "sluice_e", ["set_flag('sew_grate_open')", "quest_set('sew_high_water', 10)", "give('sew_sluice_key', 1)"])
	await _gates(["e", "w"])
	ok(G.quest("sew_high_water") == 30 and m.actor_by_id("sew_lodger") == null and m.actor_by_id("sew_lodger_w") == null, "with the grate open it leaves instead of fighting, in the other order of the gates too")
	await _new("eisenheim_sewer", "sluice_e", ["quest_set('sew_high_water', 10)", "give('sew_sluice_key', 1)"])
	await _gates(["e", "w"])
	ok(m.actor_by_id("sew_lodger_w") != null and m.actor_by_id("sew_lodger") == null, "with the grate shut it waits near the gate that was opened last")

func _t_ends() -> void:
	print("the endings")
	var done := ["set_flag('sew_met')", "set_flag('sew_grate_open')", "quest_set('sew_high_water', 10)", "add_num('sew_sluices', 2)", "set_flag('sew_last_w', true)", "quest_set('sew_high_water', 30)"]
	await _new("eisenheim_sewer", "post", done)
	await _talk("sew_irmel"); _say("The sluices are open."); _say("Nobody. There's nobody down here.")
	ok(G.quest("sew_high_water") == 100 and G.quest_done("sew_high_water") and G.has_item("sew_gaff") and G.flag("sew_hatch_open") and not G.flag("sew_irmel_gone"), "the secret kept: her gaff, and she stays")
	await _new("eisenheim_sewer", "post", done + ["set_flag('sew_case')"])
	await _talk("sew_irmel"); _say("There was a case on the floor"); _say("Then nobody else will do for warden.")
	ok(G.quest("sew_high_water") == 120 and G.flag("sew_irmel_up") and m.actor_by_id("sew_irmel") == null, "told what was in the main, she comes up")
	gs.close_window()
	await _go("eisenheim")
	ok(m.actor_by_id("sew_irmel_up") != null and await _talk("sew_irmel_up"), "and stands in the square of Eisenheim")
	await _new("eisenheim_sewer", "post", done)
	G.player["skill_pts"]["persuasion"] = -200
	await _talk("sew_irmel"); _say("The sluices are open."); _say("Come up. There's a whole town")
	ok(G.quest("sew_high_water") == 30, "fine words alone do not bring her up when one is bad at them")
	# told to the Directorate
	G.set_flag("sew_met", true)
	var rep := int(G.rep("directorate")); var coins := G.money()
	var hub: Dictionary = {}
	for d in DB.dialogues:
		var nodes: Dictionary = DB.dialogues[d].get("nodes", {})
		if nodes.has("sew_tell"): hub = nodes
	ok(not hub.is_empty(), "Sergeant Raabe can be told")
	G.run(["quest_set('sew_high_water', 110)"])
	ok(G.quest_done("sew_high_water") and G.flag("sew_irmel_gone") and int(G.rep("directorate")) > rep and G.money() == coins + 80, "that is paid for")
	await _go("eisenheim_sewer", "post")
	ok(m.actor_by_id("sew_irmel") == null and G.flag("sew_told"), "and the room behind the green door is empty")

# ---------------------------------------------------------------- the look
func _t_look() -> void:
	print("the look")
	await _new("eisenheim_sewer")
	var e = m.ext["sewer"]
	ok(m.is_sewer() and e.water.size() > 100 and e.mist != null and e.kerbs > 60, "water (%d tiles), mist and kerb stones (%d)" % [e.water.size(), e.kerbs])
	var outlets := 0
	for pid in m.props:
		if String(m.props[pid]["def"].get("prop", "")) == "sw_outlet": outlets += 1
	ok(e.falls.size() == outlets and outlets >= 8, "something runs out of every pipe (%d)" % outlets)
	e._shine()
	var noon: Array = []
	for s in e.shafts: noon.append(float(s["light"].energy))
	G.state["time"] = 60
	e._shine()
	var night: Array = []
	for s in e.shafts: night.append(float(s["light"].energy))
	ok(e.shafts.size() == 2 and noon.min() > 2.0 * night.max(), "daylight falls through the manhole by day, next to nothing at night (%s, %s)" % [noon, night])
	# what follows in the water
	m.player.teleport(Vector2i(22, 23))
	await _frames(2)
	seed(3)
	ok(e.swims() and e.wake != null, "something swims in the full channel")
	e.dive(false)
	var near := 99.0
	var dry: Array = []
	e._rest = 0.0
	for i in 600:
		e._follow(0.05)
		if e.up:
			near = minf(near, e.at.distance_to(MapView.hex_center(m.player.hex)))
			var t := Vector2i(int(floor(e.at.x)), int(floor(e.at.y)))
			if m.floor_type[m.ti(t)] != "water": dry.append(t)
	ok(e.seen > 0 and near >= e.SHY and near < 6.0 and dry.is_empty(), "it comes up, stays in the water and keeps its distance (%.1f m at the nearest)" % near)
	e.show_at(MapView.hex_center(m.player.hex) + Vector2(1.0, -1.2), Vector2(1, 0))
	e._follow(0.05)
	ok(not e.up, "too near, it goes under")
	var fl = m.ext.get("flashlight")
	if ok(fl != null, "there is a flashlight to try"):
		G.give("flashlight", 1, true)
		var spot := Vector2i(26, 21)
		e.show_at(MapView.hex_center(spot), Vector2(1, 0))
		ok(e.up and not e._lit(spot), "in the dark it stays")
		var lit := _shine_at(fl, spot)
		if ok(lit, "the beam reaches that place"):
			e._follow(0.05)
			ok(not e.up, "in the light it goes under")
	var t0 := Time.get_ticks_usec()
	for i in 200: e._process(0.016)
	var ms := (Time.get_ticks_usec() - t0) / 200000.0
	ok(ms < 1.0, "all of it takes little time (%.3f ms a frame)" % ms)
	await _go("eisenheim")
	ok(m.ext["sewer"].water.is_empty() and m.ext["sewer"].mist == null, "in the town above there is none of it")

func _shine_at(fl, spot: Vector2i) -> bool:
	## The player turns to every side with the lamp on until it falls there.
	if not fl.on(): fl.toggle()
	for f in 8:
		m.player.facing = f
		for i in 40: fl._process(0.05)
		if fl.lit(spot): return true
	return false

func _t_generated() -> void:
	print("generated sewers")
	var Sites = load("res://scripts/systems/sites.gd")
	for loc in ["lock_nine", "pompstation_de_reus"]:
		await _new("eisenheim")
		var id := String(Sites.ensure_level(loc, 1))
		var stored := JSON.stringify(G.state["maps"][id]["def"])
		await _go(id, "from_up")
		var e = m.ext["sewer"]
		var look := 0; var on_floor := 0; var sludge := 0
		for pid in m.props:
			if String(pid).begins_with("sw_look_"): look += 1
			if String(m.props[pid]["def"].get("prop", "")).begins_with("sw_sludge") or String(m.props[pid]["def"].get("prop", "")).begins_with("sw_litter"): sludge += 1
		ok(m.is_sewer() and e.water.size() > 10 and look > 3 and e.kerbs > 10, "%s: dirty water (%d tiles), kerbs, %d ribs and pipes, %d heaps of dirt" % [loc, e.water.size(), look, sludge])
		var ways := _reach(m.player.hex)
		ok(ways.size() > 60, "%s: the masonry stands in nobody's way (%d tiles)" % [loc, ways.size()])
		m.store_state()
		ok(JSON.stringify(G.state["maps"][id]["def"]).find("sw_look_") < 0 and JSON.stringify(G.state["maps"][id].get("props", {})).find("sw_look_") < 0 and stored.length() > 0, "%s: none of the masonry is saved" % loc)

func _ready() -> void:
	await get_tree().process_frame
	Hints.muted = true
	var parts := {"ways": _t_ways, "water": _t_water, "ends": _t_ends, "look": _t_look, "generated": _t_generated}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="): parts = {a.substr(7): parts[a.substr(7)]}
	for p in parts: await parts[p].call()
	print("%d checks, %d failed" % [checks, fails])
	if fails == 0: print("SEWER OK")
	get_tree().quit()
