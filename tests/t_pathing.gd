extends Node
## A14 movement and pathfinding (scripts/world/ext/pathing.gd, data/floors.json).
##   timeout 400 ~/tools/godot --headless --path . -- --test=t_pathing [--only=floors,terrain,...] [--speed=6]
## Sections: floors, terrain, combat, corridor, use, recover, sneak, camera, input, perf, maps, real.
## Prints PATHING OK only when every check of every section passed.
var main
var gs: GameScreen
var m: MapView
var px
var p: Actor
var c: Combat
var fails: Array = []
var checks := 0
var notes: Array = []                    # figures for the report (timings, counts)

const SECTIONS := ["floors", "terrain", "combat", "corridor", "use", "recover", "sneak", "camera", "input", "perf", "maps", "real"]
const FLOOR_IDS := ["ash", "asphalt", "carpet_red", "cobble", "concrete", "concrete_cracked", "dirt", "grass_dry", "gravel", "metal_grate",
	"metal_plate", "mud", "rock", "rubble", "sand", "tiles_clinic", "tiles_dark", "toxic", "water", "wood_planks",
	"grass_lush", "meadow", "forest_floor", "moss", "swamp_mud", "sand_wet", "salt_flat", "heather_ground", "glass_ground", "alpine_rock",
	"snow", "orchard_grass", "farmland", "asphalt_overgrown", "leaf_litter"]
## Interactive props that cannot be walked to on purpose: "map_id/prop_id" (reported, not counted as failures).
const Ground = preload("res://scripts/world/ground.gd")
const KNOWN_UNREACHABLE: Array = []
const Puzzles := preload("res://scripts/systems/puzzles.gd")

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails.append(what)
		print("    FAIL: ", what)
	return cond

func until(cond: Callable, max_s := 30.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func still() -> bool:
	return not p.moving and p.path.is_empty()

func _fresh() -> void:
	G.reset()
	G.settings["combat"] = 1
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60

func _enter(id: String, def := {}) -> void:
	if not def.is_empty(): G.state["maps"][id] = {"def": def}
	var td: Dictionary = DB.read_json("res://data/maps/%s.json" % id, {}).get("tide", {}) if def.is_empty() and FileAccess.file_exists("res://data/maps/%s.json" % id) else {}
	if not td.is_empty() and not td.has("still"):      # a shore is judged at low water: that is when one is meant to cross it
		G.state["time"] = load("res://scripts/systems/tide.gd").next_low(float(G.state["time"]))
	await gs.enter_map(id, "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	px = m.ext.get("pathing")
	p = m.player
	c = m.combat
	m.paused = true
	m.set_weather("clear")

func _mapdef(id: String, w: int, h: int, fl: Callable, key: Dictionary, extra := {}) -> Dictionary:
	## fl(x, y) -> floor character (" " = nothing there). Walls come through extra.
	var rows: Array = []
	for y in h:
		var s := ""
		for x in w: s += String(fl.call(x, y))
		rows.append(s)
	var d := {"id": id, "name": "Test " + id, "w": w, "h": h, "outdoor": false, "dark": 0, "ambient": [0.9, 0.9, 0.9], "cutaway": "all",
		"floor": rows, "floor_key": key, "walls": [], "wall_key": {"#": "concrete"}, "props": [], "actors": [], "exits": [], "zones": [], "triggers": [],
		"spawns": {"default": [2, 2]}}
	d.merge(extra, true)
	return d

func _defs() -> void:
	var base := {"sprite": "tp_raider" if DB.tex("chars/tp_raider.png") != null else "tp_mara", "portrait": "m_raider", "level": 1,
		"attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1}, "team": "hostile", "tags": ["human"], "desc": "Test actor."}
	var defs := {
		"t_px_dummy": {"name": "Straw Man", "hp_max": 3000, "ac_base": 0, "skills": {"unarmed": 1, "melee": 1}, "morale": 100, "flags": ["fearless"], "xp": 1},
		"t_px_npc": {"name": "Bystander", "hp_max": 60, "team": "neutral", "ai": "civilian", "xp": 1},
	}
	for id in defs:
		var d: Dictionary = base.duplicate(true)
		d.merge(defs[id], true)
		DB.actors[id] = d
	DB.items["t_px_key"] = {"id": "t_px_key", "name": "Test Key", "type": "quest", "icon": "misc", "weight": 0, "value": 0, "desc": "Opens the test door."}

func spawn(tpl: String, x: int, y: int, team := "") -> Actor:
	G.spawn(tpl, x, y, team)
	return m.actors[-1]

func _clear_actors() -> void:
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	await get_tree().process_frame

func _valid(path: Array, from: Vector2i) -> bool:
	var cur := from
	for hx in path:
		if not MapView.neighbors(cur).has(hx) or m.is_blocked(hx): return false
		cur = hx
	return true

func _count(path: Array, ft: String) -> int:
	var n := 0
	for hx in path:
		if String(m.floor_type[m.ti(hx)]) == ft: n += 1
	return n

func _walk_to(hx: Vector2i, max_s := 40.0) -> void:
	px.go_hex(hx, false)
	p.speed = 40.0
	await until(still, max_s)

func _my_turn() -> bool:
	return await until(func(): return not c.active or (c.player_turn and not c.busy), 60.0)

func _ready() -> void:
	await get_tree().process_frame
	Engine.time_scale = float(_arg("speed", "6"))
	_defs()
	_fresh()
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	if _arg("shots", "0") == "1":
		Engine.time_scale = 1.0
		await _shots()
		get_tree().quit()
		return
	var only := _arg("only", "")
	for s in SECTIONS:
		if only != "" and not only.split(",").has(s): continue
		var f0 := fails.size()
		var t0 := Time.get_ticks_msec()
		print("SECTION ", s)
		await call("s_" + s)
		print("  %s  (%d ms)" % ["ok" if fails.size() == f0 else "FAILED", Time.get_ticks_msec() - t0])
	Engine.time_scale = 1.0
	print("NOTES")
	for n in notes: print("  ", n)
	print("CHECKS ", checks, "  FAILS ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "": print("PATHING OK")
	elif fails.is_empty(): print("PATHING PARTIAL (", only, ")")
	else: print("PATHING FAILED")
	get_tree().quit()

# ================================================================ floors.json
func s_floors() -> void:
	var PX = load("res://scripts/world/ext/pathing.gd")
	var fl: Dictionary = DB.read_json("res://data/floors.json", {})
	ok(fl.size() >= FLOOR_IDS.size(), "data/floors.json has %d entries" % fl.size())
	for id in FLOOR_IDS:
		var d: Dictionary = fl.get(id, {})
		ok(not d.is_empty() and String(d.get("name", "")) != "" and d.has("move") and d.has("ap") and d.has("noise") and d.get("soil") is bool, "floor '%s' has name, move, ap, noise, soil" % id)
		if d.is_empty(): continue
		ok(float(d["move"]) >= 0.5 and float(d["move"]) <= 3.0 and float(d["ap"]) >= 0.5 and float(d["ap"]) <= 3.0 and float(d["noise"]) >= 0.0 and float(d["noise"]) <= 2.0, "floor '%s' has values in range" % id)
		ok(Audio.step_count(String(d.get("step", "dirt"))) >= 3, "floor '%s' has a step sound with at least three recordings (%s)" % [id, d.get("step", "dirt")])
	ok(float(fl["mud"]["ap"]) == 2.0 and float(fl["rubble"]["ap"]) == 2.0 and float(fl["swamp_mud"]["ap"]) >= 2.0, "mud, rubble and swamp cost 2 AP a hex")
	ok(float(fl["asphalt"]["ap"]) < 1.0 and float(fl["cobble"]["ap"]) < 1.0 and float(fl["asphalt"]["move"]) < 1.0, "roads are fast")
	ok(not fl["water"].get("walk", true), "deep water is not walkable")
	ok(fl["grass_lush"]["soil"] and fl["farmland"]["soil"] and fl["dirt"]["soil"] and not fl["concrete"]["soil"] and not fl["metal_plate"]["soil"] and not fl["snow"]["soil"], "soil flags")
	for f in DirAccess.get_files_at("res://assets/floors"):
		var id := f.get_basename()
		if f.ends_with(".import") or not (f.ends_with(".webp") or f.ends_with(".png")): continue
		ok(fl.has(id), "the floor texture '%s' has an entry in data/floors.json" % id)
	# unknown ids get sane defaults
	var g1: Dictionary = PX.floor_def("xx_swamp_pool")
	var g2: Dictionary = PX.floor_def("xx_road_old")
	var g3: Dictionary = PX.floor_def("xx_steel_floor")
	var g4: Dictionary = PX.floor_def("xx_whatever")
	ok(float(g1["ap"]) == 2.0 and float(g1["move"]) > 1.3, "unknown swamp floor is slow")
	ok(float(g2["ap"]) < 1.0 and g2.get("road", false), "unknown road floor is fast")
	ok(String(g3["step"]) == "metal" and float(g3["noise"]) > 1.2, "unknown steel floor is loud")
	ok(float(g4["ap"]) == 1.0 and float(g4["move"]) == 1.0 and g4.get("walk", true) and String(g4["name"]) == "Xx Whatever", "unknown floor falls back to firm ground")
	ok(not PX.floor_def("xx_deep_water").get("walk", true), "unknown deep floor is not walkable")

# ================================================================ terrain: A* weights and pace
func _field_def() -> Dictionary:
	# dirt; a mud field x 8..17, y 0..9; an asphalt road along row 12; steel grating and carpet in the east
	var fl := func(x: int, y: int) -> String:
		if y == 12: return "r"
		if x >= 8 and x <= 17 and y <= 9: return "m"
		if x >= 22 and x <= 30 and y <= 3: return "g"
		if x >= 22 and x <= 30 and y >= 5 and y <= 8: return "c"
		return "d"
	return _mapdef("t_px_field", 32, 14, fl, {"d": "dirt", "m": "mud", "r": "asphalt", "g": "metal_grate", "c": "carpet_red"}, {"spawns": {"default": [3, 4]}})

func s_terrain() -> void:
	await _enter("t_px_field", _field_def())
	if not ok(px != null, "the pathing extension is attached to the map"): return
	var a := Vector2i(3, 9)
	var b := Vector2i(20, 9)
	p.teleport(a)
	var path: Array = m.find_path(a, b, p)
	ok(path.size() > 0 and path[-1] == b and _valid(path, a), "a path across the map exists and is valid (%d hexes)" % path.size())
	ok(_count(path, "mud") == 0, "the path walks round the mud field (mud hexes: %d)" % _count(path, "mud"))
	m.ext.erase("pathing")
	var ast: AStar2D = m._astar
	for i in m.w * m.h: ast.set_point_weight_scale(i, 1.0)
	var old: Array = m.find_path(a, b, p)
	for i in m.w * m.h: ast.set_point_weight_scale(i, px._wt[i])
	m.ext["pathing"] = px
	ok(_count(old, "mud") >= 8 and old.size() < path.size(), "without terrain weights the way led straight through the mud (%d hexes, %d mud)" % [old.size(), _count(old, "mud")])
	var into: Array = m.find_path(a, Vector2i(12, 4), p)
	ok(into.size() > 0 and into[-1] == Vector2i(12, 4), "a target inside the mud is still reached")
	var along: Array = m.find_path(Vector2i(2, 11), Vector2i(28, 11), p)
	ok(_count(along, "asphalt") >= along.size() - 3, "a way beside the road uses the road (%d of %d hexes)" % [_count(along, "asphalt"), along.size()])
	# pace
	var mud := Vector2i(10, 4); var dirt := Vector2i(4, 4); var road := Vector2i(5, 12)
	G.player.erase("walk")
	ok(px.pace(p, road) > px.pace(p, dirt) and px.pace(p, dirt) > px.pace(p, mud), "pace: road %.2f > dirt %.2f > mud %.2f" % [px.pace(p, road), px.pace(p, dirt), px.pace(p, mud)])
	ok(px.gait() == "run", "the default gait is running")
	px.toggle_gait()
	ok(px.gait() == "walk" and absf(px.pace(p, dirt) - px.WALK_K) < 0.01, "W: walking is slower (pace %.2f)" % px.pace(p, dirt))
	px.toggle_gait()
	ok(px.gait() == "run" and px.pace(p, dirt) == 1.0, "W again: running")
	G.player["flags"] = ["sure_footed"]
	ok(px.pace(p, mud) == 1.0 and px.step_ap(p, mud) == 1.0, "flag sure_footed: mud like firm ground")
	G.player.erase("flags")
	# real walking time: six hexes of road against six hexes of mud
	var times := {}
	for leg in [["road", Vector2i(2, 12), Vector2i(8, 12)], ["mud", Vector2i(9, 2), Vector2i(15, 2)]]:
		p.teleport(leg[1])
		var wp: Array = m.find_path(leg[1], leg[2], p)
		var wn := wp.size()
		p.speed = 4.0
		var t := 0.0
		p.walk(wp)
		while not still() and t < 60.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		times[leg[0]] = t
		ok(p.hex == leg[2] and wn == 6, "walked six hexes of %s (%d, at %s)" % [leg[0], wn, p.hex])
	var ratio: float = times["mud"] / maxf(0.001, times["road"])
	ok(ratio > 1.5 and ratio < 2.6, "mud takes about twice as long as road (%.2f s against %.2f s, factor %.2f)" % [times["mud"], times["road"], ratio])
	notes.append("real time: 6 hexes of road %.2f s, of mud %.2f s at speed 4 (factor %.2f)" % [times["road"], times["mud"], ratio])
	ok(px.step_sound("metal_grate") == "metal" and px.step_sound("wood_planks") == "wood" and px.step_sound("mud") == "mud" and px.step_sound("dirt") == "dirt" and px.step_sound("gravel") == "gravel" and px.step_sound("snow") == "snow", "step sounds come from floors.json")
	# footfalls: the step sound follows the walk cycle (two per cycle of eight frames), quicker when running than when walking
	var falls := [0]
	var count := func(): falls[0] += 1
	p.footfall.connect(count)
	var rate := {}
	for g in ["run", "walk"]:
		if px.gait() != g: px.toggle_gait()
		p.teleport(Vector2i(2, 12))
		var fp: Array = m.find_path(Vector2i(2, 12), Vector2i(14, 12), p)
		p.speed = px.RUN_SPEED
		falls[0] = 0
		var ft := 0.0
		var frames_ok := true
		p.walk(fp)
		while not still() and ft < 30.0:
			var before: int = falls[0]
			await get_tree().process_frame
			ft += get_process_delta_time()
			if falls[0] > before and p._anim == "walk" and (p._cur_frame - 4) % 4 != 0: frames_ok = false
		rate[g] = falls[0] / maxf(0.001, ft)
		ok(falls[0] >= 4 and frames_ok, "%s: %d footfalls on twelve hexes, each on a frame where a foot comes down" % [g, falls[0]])
	if px.gait() != "run": px.toggle_gait()
	p.footfall.disconnect(count)
	ok(rate["run"] > rate["walk"] * 1.15 and rate["run"] < 4.6 and rate["walk"] > 1.5, "running steps come faster than walking steps (%.1f against %.1f a second)" % [rate["run"], rate["walk"]])
	notes.append("footfalls: %.1f a second running, %.1f walking" % [rate["run"], rate["walk"]])
	for sf in ["concrete", "dirt", "grass", "gravel", "metal", "wood", "carpet", "mud", "snow"]:
		ok(Audio.step_count(sf) >= 3, "surface %s has %d step recordings" % [sf, Audio.step_count(sf)])

# ================================================================ combat: action points by terrain
func s_combat() -> void:
	await _enter("t_px_field", _field_def())
	await _clear_actors()
	p.teleport(Vector2i(3, 4))
	var d := spawn("t_px_dummy", 15, 4)
	d.teleport(Vector2i(15, 4))
	c.start(null, true)
	await _my_turn()
	if not ok(c.active and c.player_turn, "the fight starts with the player's turn"): return
	p.c["ap"] = 12
	await c.player_move(Vector2i(6, 4))
	ok(p.hex == Vector2i(6, 4) and int(p.c["ap"]) == 9, "three hexes of dirt cost 3 AP (left %d)" % int(p.c["ap"]))
	p.c["ap"] = 12
	var pth: Array = m.find_path(p.hex, Vector2i(9, 4), p)
	ok(px.to_pay(p, pth) == 5 and px.afford(p, pth) == 3, "the way of 1 dirt + 2 mud hexes is priced at 5 AP")
	await c.player_move(Vector2i(9, 4))
	ok(p.hex == Vector2i(9, 4) and int(p.c["ap"]) == 7, "one hex of dirt and two of mud cost 5 AP (left %d)" % int(p.c["ap"]))
	p.c["ap"] = 3
	await c.player_move(Vector2i(12, 4))
	ok(p.hex == Vector2i(10, 4) and int(p.c["ap"]) == 1, "with 3 AP only one mud hex is walked, the odd point stays (at %s, left %d)" % [p.hex, int(p.c["ap"])])
	# reach
	p.c["ap"] = 4
	var reach: Dictionary = m.reach_hexes(p, 4)
	ok(int(reach.get(Vector2i(11, 4), -1)) == 2 and int(reach.get(Vector2i(12, 4), -1)) == 4 and not reach.has(Vector2i(13, 4)), "reach in mud: 2 AP a hex, two hexes with 4 AP")
	var worst := 0
	for hx in reach: worst = maxi(worst, int(reach[hx]))
	ok(worst <= 4 and reach.size() > 4, "no hex in reach costs more than the AP (%d hexes, worst %d)" % [reach.size(), worst])
	var again: Dictionary = m.reach_hexes(p, 4)
	ok(is_same(again, reach), "reach is cached while nothing changes")
	# preview and HUD line
	m.hover_actor = null; m.hover_prop = null
	m.hover_hex = Vector2i(13, 4)
	m._path_preview = m.find_path(p.hex, m.hover_hex, p)
	var pv: Dictionary = px.preview()
	ok(int(pv.get("ok", -1)) == 2 and int(pv.get("pay", -1)) == 4 and int(pv.get("total", -1)) == 6, "preview: 2 of 3 hexes for 4 AP, 6 AP for all (%s)" % str([pv.get("ok"), pv.get("pay"), pv.get("total")]))
	var info: Dictionary = m.hover_info()
	ok(String(info.get("name", "")).begins_with("MOVE  4 AP of 6") and String(info.get("name", "")).contains("Mud: slow"), "HUD line: '%s'" % info.get("name", ""))
	# road: every fourth hex is free
	p.teleport(Vector2i(2, 12))
	px._on_turn(p)
	p.c["ap"] = 10
	await c.player_move(Vector2i(6, 12))
	ok(p.hex == Vector2i(6, 12) and int(p.c["ap"]) == 7, "four hexes of road cost 3 AP (left %d)" % int(p.c["ap"]))
	await c.player_move(Vector2i(7, 12))
	await c.player_move(Vector2i(8, 12))
	await c.player_move(Vector2i(10, 12))
	ok(p.hex == Vector2i(10, 12) and int(p.c["ap"]) == 4, "eight hexes of road in four moves cost 6 AP in all (left %d)" % int(p.c["ap"]))
	G.status_add(G.player, "crippled_leg")
	p.c["ap"] = 10
	px._on_turn(p)
	ok(px.step_ap(p, Vector2i(3, 4)) == float(Rules.move_cost(G.player)) and px.step_ap(p, Vector2i(10, 4)) == float(Rules.move_cost(G.player)) + 1.0, "a crippled leg adds to the terrain cost")
	G.player["statuses"].erase("crippled_leg")
	# the enemy pays for mud too
	p.teleport(Vector2i(9, 4))
	d.teleport(Vector2i(15, 4))
	p.c["ap"] = 10
	var ap_max := Rules.max_ap(d.c)
	c.end_turn()
	await get_tree().process_frame
	await _my_turn()
	var moved := MapView.hex_dist(Vector2i(15, 4), d.hex)
	ok(moved == ap_max / 2 and int(d.c["ap"]) == ap_max - moved * 2, "the enemy wades %d hexes of mud with %d AP (left %d)" % [moved, ap_max, int(d.c["ap"])])
	c.stop()
	ok(not p.has_meta("mv_credit") and not d.has_meta("mv_credit"), "road credit is gone when the fight ends")

# ================================================================ corridor: doors, swap places, queue
func _corr_def() -> Dictionary:
	var fl := func(x: int, y: int) -> String: return "j" if (y == 3 and x >= 1 and x <= 28) else " "
	return _mapdef("t_px_corr", 30, 7, fl, {"j": "concrete"}, {
		"spawns": {"default": [2, 3]},
		"props": [
			{"id": "d1", "x": 6, "y": 3, "door": {"type": "wood"}},
			{"id": "d2", "x": 12, "y": 3, "door": {"type": "metal", "key": "t_px_key"}},
			{"id": "c1", "prop": "crate", "x": 28, "y": 3, "name": "Test Crate", "container": {"items": [["coin", 3]]}}],
		"triggers": [{"id": "tr1", "x": 20, "y": 3, "once": true, "do": ["set_flag('t_px_trig')"]}]})

func s_corridor() -> void:
	await _enter("t_px_corr", _corr_def())
	await _clear_actors()
	var npc := spawn("t_px_npc", 9, 3)
	ok(npc.hex == Vector2i(9, 3) and not npc.hostile_now, "a bystander stands in the corridor")
	ok(px.can_swap(p, npc) and not px.can_swap(npc, p), "the player may push past a bystander, not the other way round")
	var path: Array = m.find_path(p.hex, Vector2i(10, 3), p)
	ok(path.size() == 8 and path.has(Vector2i(9, 3)) and path.has(Vector2i(6, 3)), "the way leads through the closed door and past the bystander (%d hexes)" % path.size())
	var d1: Dictionary = m.props["d1"]
	ok(not d1["def"]["door"].get("open", false), "the door is closed")
	await _walk_to(Vector2i(10, 3))
	ok(p.hex == Vector2i(10, 3), "the player got through (at %s)" % p.hex)
	ok(d1["def"]["door"].get("open", false), "the door opened on the way")
	ok(px.swaps == 1 and npc.hex == Vector2i(8, 3) and m.occ.get(npc.hex) == npc and m.occ.get(p.hex) == p, "the bystander swapped places (now at %s, swaps %d)" % [npc.hex, px.swaps])
	m.paused = false
	var back: bool = await until(func(): return npc.hex == Vector2i(9, 3) and not npc.moving, 12.0)
	m.paused = true
	ok(back, "and walks back to its post afterwards (at %s)" % npc.hex)
	# keyed door
	var d2: Dictionary = m.props["d2"]
	ok(m.find_path(p.hex, Vector2i(15, 3), p).is_empty(), "no way through the locked door without the key")
	await _walk_to(Vector2i(15, 3))
	ok(p.hex == Vector2i(11, 3) and not d2["def"]["door"].get("open", false), "a click beyond it walks up to the door (at %s)" % p.hex)
	G.give("t_px_key")
	ok(m.find_path(p.hex, Vector2i(15, 3), p).size() == 4, "with the key in the pack the way is open")
	await _walk_to(Vector2i(15, 3))
	ok(p.hex == Vector2i(15, 3) and d2["def"]["door"].get("open", false) and d2["def"]["door"].get("unlocked", false), "the keyed door is unlocked and opened on the way (at %s)" % p.hex)
	ok(m.find_path(npc.hex, Vector2i(15, 3), npc).size() > 0, "others can follow through the opened door")
	# a trigger stops a walk to a thing; the next click finishes it
	var crate: Dictionary = m.props["c1"]
	m.paused = false
	px.go_prop(crate)
	p.speed = 40.0
	await until(still, 30.0)
	for i in 2: await get_tree().process_frame
	ok(p.hex == Vector2i(20, 3) and G.flag("t_px_trig") and px.goal.is_empty() and gs.window == null, "a trigger on the way stops the walk (at %s)" % p.hex)
	px.go_prop(crate)
	p.speed = 40.0
	await until(func(): return gs.window_name == "loot", 30.0)
	ok(gs.window_name == "loot" and p.hex == Vector2i(27, 3), "walking to the crate opens it on arrival (at %s, window '%s')" % [p.hex, gs.window_name])
	gs.close_window()
	m.paused = true
	# companions swap, hostiles do not: the way ends behind them
	var mara := spawn("t_px_npc", 24, 3, "player")           # a party member (the companion system itself is tested elsewhere)
	mara.c["companion"] = true
	mara.teleport(Vector2i(24, 3))
	ok(px.can_swap(p, mara) and not px.can_swap(mara, p) and px.can_swap(mara, npc), "player swaps with a companion; a companion only with bystanders")
	var s0: int = px.swaps
	await _walk_to(Vector2i(22, 3))
	ok(p.hex == Vector2i(22, 3) and px.swaps == s0 + 1 and mara.hex == Vector2i(25, 3), "the companion made way in the corridor (companion at %s)" % mara.hex)
	var foe := spawn("t_px_dummy", 18, 3)
	foe.teleport(Vector2i(18, 3))
	ok(not px.can_swap(p, foe), "nobody swaps places with an enemy")
	var q: Array = m.find_path(p.hex, Vector2i(16, 3), p)
	ok(q.size() == 3 and q[-1] == Vector2i(19, 3), "blocked by an enemy only: the way leads up to him (%s)" % str(q))
	ok(m.find_path(p.hex, Vector2i(5, 0), p).is_empty(), "no way to a place that is walled in")
	m._on_request("remove_actor", foe.id)
	await _clear_actors()

# ================================================================ walking to people and things
func s_use() -> void:
	await _enter("t_px_field", _field_def())
	await _clear_actors()
	p.teleport(Vector2i(3, 4))
	var npc := spawn("t_px_npc", 20, 6)
	var hit := [0]
	m.paused = false
	px.go_actor(npc, 2, func(): hit[0] += 1)
	p.speed = 40.0
	await until(func(): return hit[0] > 0, 30.0)
	ok(hit[0] == 1 and MapView.hex_dist(p.hex, npc.hex) <= 2 and still(), "walking to a person ends two hexes away and then acts (distance %d)" % MapView.hex_dist(p.hex, npc.hex))
	# the person walks off while the player is on the way
	p.teleport(Vector2i(3, 11))
	hit[0] = 0
	px.go_actor(npc, 2, func(): hit[0] += 1)
	p.speed = 40.0
	await get_tree().process_frame
	npc.teleport(Vector2i(28, 10))
	await until(func(): return hit[0] > 0, 30.0)
	ok(hit[0] == 1 and MapView.hex_dist(p.hex, npc.hex) <= 2, "the target moved away: the way is planned again (distance %d)" % MapView.hex_dist(p.hex, npc.hex))
	# click path: a living, peaceful person is talked to
	p.teleport(Vector2i(3, 4))
	m.hover_actor = npc; m.hover_prop = null
	ok(px.click() and not px.goal.is_empty() and px.goal["kind"] == "actor", "a click on a person starts the walk")
	p.stop()
	px.goal = {}
	m.hover_actor = null
	await until(still, 10.0)
	# a thing with two tiles that can only be used from its far side
	m.paused = true
	npc.teleport(Vector2i(20, 6))
	p.teleport(Vector2i(3, 4))
	var t1 := Vector2i(26, 10); var t2 := Vector2i(27, 10)
	var fake := {"id": "fake", "def": {"x": 26, "y": 10}, "tiles": [t1, t2]}
	var keep: Array = []
	for y in range(9, 12):
		for x in range(25, 29):
			if Vector2i(x, y) != t1 and Vector2i(x, y) != t2: keep.append(Vector2i(x, y))
	var open_side := Vector2i(28, 10)
	for nb in keep:
		if nb != open_side: m.set_blocked(nb, true)
	m.set_blocked(t1, true); m.set_blocked(t2, true)
	var wp: Array = px.path_to_prop(fake, p)
	ok(wp.size() > 0 and wp[-1] == open_side, "a two-tile thing walled in on three sides is reached from its open side (%s)" % str(wp[-1] if wp.size() > 0 else "no path"))
	ok(px.touches(open_side, fake) and px.touches(Vector2i(28, 9), fake) and px.touches(Vector2i(28, 11), fake) and not px.touches(Vector2i(29, 10), fake), "a thing is in reach from the hexes beside it and from the tiles that touch its corners")
	for nb in keep: m.set_blocked(nb, false)
	m.set_blocked(t1, false); m.set_blocked(t2, false)
	# ground click on something solid walks next to it
	m.set_blocked(Vector2i(25, 6), true)
	await _walk_to(Vector2i(25, 6))
	ok(MapView.hex_dist(p.hex, Vector2i(25, 6)) == 1, "a click on a solid hex walks next to it (at %s)" % p.hex)
	m.set_blocked(Vector2i(25, 6), false)
	m._on_request("remove_actor", npc.id)

# ================================================================ nobody gets stuck
func s_recover() -> void:
	await _enter("t_px_field", _field_def())
	await _clear_actors()
	p.teleport(Vector2i(3, 4))
	ok(px.unstick() == 0, "a healthy map needs no repair")
	var a := spawn("t_px_npc", 6, 6)
	var b := spawn("t_px_npc", 8, 11)
	# a wall grows where somebody stands
	m.blocked[m.ti(a.hex)] = 1
	var at0 := a.hex
	ok(px.unstick() >= 1 and a.hex != at0 and not m.is_blocked(a.hex) and m.occ.get(a.hex) == a, "an actor inside something solid is put on the next free hex (%s -> %s)" % [at0, a.hex])
	ok(m.find_path(p.hex, at0, p).size() > 0 and m._astar.is_point_disabled(m.ti(at0)), "A* learns about a hex that was blocked behind its back")
	m.blocked[m.ti(at0)] = 0
	ok(m.find_path(p.hex, at0, p).size() > 0 and m.find_path(p.hex, at0, p)[-1] == at0, "and about one that was freed again")
	# two on one hex
	m.occ.erase(b.hex)
	b.hex = a.hex
	b.position = MapView.hex_pos(a.hex)
	ok(px.unstick() >= 1 and b.hex != a.hex and m.occ.get(b.hex) == b and m.occ.get(a.hex) == a, "two actors on one hex are pulled apart")
	# stale and missing occupancy
	m.occ[Vector2i(1, 1)] = a
	m.occ.erase(b.hex)
	ok(px.unstick() == 2 and not m.occ.has(Vector2i(1, 1)) and m.occ.get(b.hex) == b, "the occupancy table is repaired")
	# the player's own way: blocked on the way to a thing, then free again
	var hit := [0]
	var far := spawn("t_px_npc", 20, 11)
	p.teleport(Vector2i(2, 13))
	var foe := spawn("t_px_npc", 4, 13)
	foe.teleport(Vector2i(4, 13))
	foe.c["static"] = true                   # somebody who never makes way
	ok(not px.can_swap(p, foe), "a person marked static does not make way")
	m.paused = false
	px.go_actor(far, 2, func(): hit[0] += 1)
	p.speed = 40.0
	await until(func(): return hit[0] > 0, 30.0)
	ok(hit[0] == 1 and foe.hex == Vector2i(4, 13), "somebody who will not move is walked round")
	m._on_request("remove_actor", foe.id)
	# the timer does the same without being asked
	a.stop()
	m.blocked[m.ti(a.hex)] = 1
	var at1 := a.hex
	var u0: int = px.unstuck
	await until(func(): return a.hex != at1, 8.0)
	m.paused = true
	ok(a.hex != at1 and px.unstuck > u0, "the once-a-second check frees a stuck actor by itself")
	m.blocked[m.ti(at1)] = 0
	await _clear_actors()

# ================================================================ sneaking: noise by floor, detection meter
func _room_def() -> Dictionary:
	# steel grating in the west room (x <= 5), a wall at x = 6 (gap y 9..11), concrete, carpet from x = 14
	var walls: Array = []
	for y in 12:
		var s := ""
		for x in 26: s += "#" if (x == 6 and y <= 8) else " "
		walls.append(s)
	var fl := func(x: int, _y: int) -> String:
		if x <= 5: return "g"
		if x >= 14: return "c"
		return "j"
	return _mapdef("t_px_room", 26, 12, fl, {"g": "metal_grate", "j": "concrete", "c": "carpet_red"}, {"walls": walls, "spawns": {"default": [20, 5]}})

func _ticks_until_found(foe: Actor, max_n: int) -> int:
	for i in max_n:
		if px.detect(foe, [p.hex]): return i + 1
	return -1

func s_sneak() -> void:
	await _enter("t_px_room", _room_def())
	await _clear_actors()
	G.player["statuses"].erase("sneaking")
	p.sneaking = false
	var grate := Vector2i(3, 3); var carpet := Vector2i(18, 5); var conc := Vector2i(10, 5)
	ok(px.noise_radius(grate, "run") > px.noise_radius(conc, "run") and px.noise_radius(conc, "run") > px.noise_radius(carpet, "run"), "noise by floor: grating %.1f > concrete %.1f > carpet %.1f hexes (running)" % [px.noise_radius(grate, "run"), px.noise_radius(conc, "run"), px.noise_radius(carpet, "run")])
	ok(px.noise_radius(conc, "run") > px.noise_radius(conc, "walk") and px.noise_radius(conc, "walk") > px.noise_radius(conc, "sneak"), "noise by gait: run %.1f > walk %.1f > sneak %.1f" % [px.noise_radius(conc, "run"), px.noise_radius(conc, "walk"), px.noise_radius(conc, "sneak")])
	notes.append("noise radius in hexes (run / walk / sneak): grating %.1f / %.1f / %.1f, carpet %.1f / %.1f / %.1f" % [px.noise_radius(grate, "run"), px.noise_radius(grate, "walk"), px.noise_radius(grate, "sneak"), px.noise_radius(carpet, "run"), px.noise_radius(carpet, "walk"), px.noise_radius(carpet, "sneak")])
	var foe := spawn("t_px_dummy", 15, 5)
	foe.teleport(Vector2i(15, 5))
	foe.facing = 4                           # looks west
	ok(px.arc(foe, Vector2i(10, 5)) == 1.0 and px.arc(foe, Vector2i(20, 5)) == 0.12 and px.arc(foe, Vector2i(15, 1)) == 0.45, "field of view: front, side, back")
	# seen at once when not sneaking
	p.teleport(Vector2i(10, 5))
	ok(px.detect(foe, [p.hex]) and m.in_combat and foe.aware, "walking upright into view starts the fight at once")
	c.stop()
	foe.aware = false
	# sneaking in front of him
	m.toggle_sneak()
	ok(p.sneaking and px.gait() == "sneak" and px.detection_state() == "hidden", "sneaking: state HIDDEN")
	foe.facing = 4
	ok(not px.detect(foe, [p.hex]) and px.meter(foe) > 0.05 and px.meter(foe) < 1.0 and px.detection_state() == "caution", "seen from the front the meter rises (%.2f): CAUTION" % px.meter(foe))
	var n_front := 1
	var danger := false
	for i in 40:
		n_front += 1
		if px.detection_state() == "danger": danger = true
		if px.detect(foe, [p.hex]): break
	ok(m.in_combat and danger, "then DANGER, then found after %d ticks (%.1f s)" % [n_front, n_front * px.TICK])
	ok(not p.sneaking, "being found ends sneaking")
	c.stop()
	foe.aware = false
	# sneaking behind his back, same distance
	foe.teleport(Vector2i(15, 5))
	p.teleport(Vector2i(20, 5))
	foe.facing = 4
	m.toggle_sneak()
	var n_back := _ticks_until_found(foe, n_front * 4)
	ok(n_back < 0 and px.meter(foe) < 0.9, "behind his back he needs more than four times as long (meter %.2f after %d ticks)" % [px.meter(foe), n_front * 4])
	notes.append("sneaking five hexes away with Stealth %d: found after %.1f s from the front, meter %.2f after %.1f s from behind" % [Rules.skill(G.player, "stealth"), n_front * px.TICK, px.meter(foe), n_front * 4 * px.TICK])
	if m.in_combat: c.stop()
	foe.aware = false
	px._det.clear()
	# hearing through a wall: running on steel grating
	if p.sneaking: m.toggle_sneak()
	foe.teleport(Vector2i(9, 7))
	foe.home = foe.hex
	foe.facing = 0                           # looks east, away from the wall
	p.teleport(Vector2i(3, 7))
	ok(not m.los(foe.hex, p.hex), "a wall stands between the player and the enemy")
	var at0 := foe.hex
	var heard := false
	for i in 30:
		px._on_player_step()
		px._now += px.TICK
		if px.detect(foe, [p.hex]): break
		if px.meter(foe) >= px.SUSPICIOUS: heard = true
		if foe.moving or foe.path.size() > 0: break
	ok(heard and not m.in_combat, "steps on steel grating behind the wall make him suspicious, no fight yet (meter %.2f)" % px.meter(foe))
	ok(foe.moving or foe.path.size() > 0, "he goes to look where the noise came from")
	foe.stop()
	await until(func(): return not foe.moving, 5.0)
	px._det.clear()
	# sneaking on carpet is not heard
	foe.teleport(Vector2i(16, 2))
	foe.facing = 6                           # looks north, the player comes from the south
	p.teleport(Vector2i(16, 9))
	m.toggle_sneak()
	var quiet := true
	for i in 12:
		px._on_player_step()
		px._now += px.TICK
		if px.detect(foe, [p.hex]): quiet = false
	ok(quiet and px.meter(foe) < px.SUSPICIOUS, "sneaking on carpet behind his back stays unnoticed (meter %.2f)" % px.meter(foe))
	if m.in_combat: c.stop()
	m.toggle_sneak()
	px._det.clear()
	# the map's own exploration tick uses the same code
	foe.aware = false
	foe.teleport(Vector2i(15, 5)); foe.facing = 4
	p.teleport(Vector2i(10, 5))
	m._explore_ai()
	ok(m.in_combat, "MapView._explore_ai finds the player through the extension")
	c.stop()
	var hi: Dictionary = {}
	m.toggle_sneak()
	m.hover_actor = null; m.hover_prop = null; m.hover_hex = grate
	hi = m.hover_info()
	ok(String(hi.get("name", "")) == "Steel grating: loud", "HUD line while sneaking: '%s'" % hi.get("name", ""))
	m.hover_hex = carpet
	ok(String(m.hover_info().get("name", "")) == "Carpet: quiet", "and '%s'" % m.hover_info().get("name", ""))
	m.toggle_sneak()
	ok(m.hover_info().is_empty(), "no floor line when not sneaking")
	await _clear_actors()

# ================================================================ camera
func s_camera() -> void:
	await _enter("t_px_field", _field_def())
	await _clear_actors()
	p.teleport(Vector2i(2, 11))
	px._lead = Vector2.ZERO
	ok(px.cam_target(0.016).distance_to(p.position + Vector2(0, -40)) < 0.01, "standing: the camera target is the player")
	var path: Array = m.find_path(p.hex, Vector2i(28, 11), p)
	m.paused = false
	p.speed = 4.6
	p.walk(path)
	var far := 0.0
	var worst := 0.0
	var first := -1.0
	var t := 0.0
	while not still() and t < 30.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		var lead: float = (px._lead as Vector2).length()
		if first < 0.0 and lead > 0.0: first = lead
		far = maxf(far, lead)
		worst = maxf(worst, lead - px.LEAD)
	m.paused = true
	ok(far > 20.0 and worst < 0.5, "walking: the camera target leads by up to %.0f px, never more than %d" % [far, int(px.LEAD)])
	ok(first >= 0.0 and first < far, "the lead builds up over several frames (first %.1f px, later %.1f px)" % [first, far])
	for i in 200: px.cam_target(0.016)
	ok(px.cam_target(0.016).distance_to(p.position + Vector2(0, -40)) < 1.0, "after arriving the lead settles back on the player")
	# zoom
	m.cam.zoom = Vector2.ONE
	px._zooming = false
	px._zoom_seen = 1.0
	px.zoom_by(1.1)
	px._process(0.016)
	var z1: float = m.cam.zoom.x
	for i in 90: px._process(0.016)
	ok(z1 > 1.0 and z1 < 1.09 and absf(m.cam.zoom.x - 1.1) < 0.001, "the wheel zooms smoothly (first frame %.3f, then %.3f)" % [z1, m.cam.zoom.x])
	for i in 12: px.zoom_by(1.1)
	for i in 200: px._process(0.016)
	ok(absf(m.cam.zoom.x - px.ZOOM_MAX) < 0.001, "zoom stops at %.1f" % px.ZOOM_MAX)
	m.cam.zoom = Vector2(0.9, 0.9)
	px._process(0.016)
	ok(absf(m.cam.zoom.x - 0.9) < 0.001, "a zoom set by somebody else is left alone")
	m.cam.zoom = Vector2.ONE

# ================================================================ real input events: key, wheel, mouse click
func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _mouse_to(want: Vector2) -> Vector2:
	## Moves the pointer (Input singleton) until the map reads it at the world position `want`.
	var sp: Vector2 = m.get_viewport().get_canvas_transform() * want
	for i in 8:
		var mo := InputEventMouseMotion.new()
		mo.position = sp
		mo.global_position = sp
		Input.parse_input_event(mo)
		await _frames(1)
		var got: Vector2 = m.mouse_world()
		if got.distance_to(want) < 3.0: break
		sp += (want - got) * m.cam.zoom.x
	return sp

func _mouse_click(want: Vector2) -> void:
	## The pointer is moved through the Input singleton; the button event is handed to the map as the engine would do it
	## (without a window the viewport does not pass mouse buttons on by itself).
	var sp: Vector2 = await _mouse_to(want)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = sp
		b.global_position = sp
		px._unhandled_input(b)
		m._unhandled_input(b)
		await _frames(2)

func s_input() -> void:
	await _enter("t_px_field", _field_def())
	await _clear_actors()
	m.paused = false
	G.player.erase("walk")
	for want in ["walk", "run"]:
		var k := InputEventKey.new()
		k.keycode = KEY_G
		k.physical_keycode = KEY_G
		k.pressed = true
		Input.parse_input_event(k)
		await _frames(2)
		ok(px.gait() == want, "key G: gait is now '%s'" % px.gait())
	# the wheel: one notch is one step, however many handlers see the event
	m.cam.zoom = Vector2.ONE
	px._zooming = false
	px._zoom_seen = 1.0
	var wh := InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_UP
	wh.pressed = true
	wh.position = Vector2(800, 300)
	Input.parse_input_event(wh)
	await _frames(40)
	ok(absf(m.cam.zoom.x - 1.1) < 0.005, "one notch of the wheel zooms one step (zoom %.3f)" % m.cam.zoom.x)
	m.cam.zoom = Vector2.ONE
	px._zooming = false
	# a click on the ground
	p.teleport(Vector2i(4, 5))
	m._center_cam(true)
	await _frames(3)
	var tgt := Vector2i(7, 7)
	await _mouse_click(MapView.hex_pos(tgt))
	ok(m.hover_hex == tgt, "the mouse position is read as hex %s (wanted %s)" % [m.hover_hex, tgt])
	p.speed = 40.0
	await until(still, 20.0)
	ok(p.hex == tgt, "a left click on the ground walks there (at %s)" % p.hex)
	# a click on a person walks up and talks (a bark, as the bystander has no dialogue)
	var npc := spawn("t_px_npc", 12, 11)
	npc.teleport(Vector2i(12, 11))
	m._center_cam(true)
	await _frames(3)
	await _mouse_click(npc.position + Vector2(0, -40))
	ok(m.hover_actor == npc, "the pointer is on the person")
	var started: bool = not px.goal.is_empty() and px.goal.get("kind", "") == "actor"
	p.speed = 40.0
	await until(func(): return px.goal.is_empty() and still(), 20.0)
	ok(started and MapView.hex_dist(p.hex, npc.hex) <= 2 and npc.bark_t > 0.0, "a left click on a person walks up and talks to it (distance %d, started %s)" % [MapView.hex_dist(p.hex, npc.hex), started])
	m.paused = true
	await _clear_actors()

# ================================================================ performance on 120 x 120
func _big_def() -> Dictionary:
	var fl := func(x: int, y: int) -> String:
		if x >= 59 and x <= 63 and y >= 59 and y <= 63:
			return "d" if (x >= 60 and x <= 62 and y >= 60 and y <= 62) else " "      # a sealed pocket
		if x % 12 == 0 and y % 17 != 5 and y % 17 != 11: return " "                 # walls of nothing with gaps
		if y % 20 == 10: return "r"
		if (x * 7 + y * 13) % 11 < 2: return "m"
		return "d"
	return _mapdef("t_px_big", 120, 120, fl, {"d": "dirt", "m": "mud", "r": "asphalt"}, {"spawns": {"default": [3, 3]}})

func s_perf() -> void:
	var t0 := Time.get_ticks_msec()
	await _enter("t_px_big", _big_def())
	notes.append("120 x 120 map: enter_map took %d ms (all of it, headless)" % (Time.get_ticks_msec() - t0))
	await _clear_actors()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	# a few people on the map, as in a town
	for i in 30: spawn("t_px_npc", rng.randi_range(2, 117), rng.randi_range(2, 117))
	var pairs: Array = []
	while pairs.size() < 300:
		var a := Vector2i(rng.randi_range(1, 118), rng.randi_range(1, 118))
		var b := Vector2i(rng.randi_range(1, 118), rng.randi_range(1, 118))
		if m.is_blocked(a) or m.is_blocked(b) or a == b or m.occ.has(a) or m.occ.has(b): continue
		if a.x >= 59 and a.x <= 63 and a.y >= 59 and a.y <= 63: continue
		if b.x >= 59 and b.x <= 63 and b.y >= 59 and b.y <= 63: continue
		pairs.append([a, b])
	var res := {}
	for mode in ["new", "old"]:
		if mode == "old": m.ext.erase("pathing")
		var total := 0.0; var worst := 0.0; var hops := 0; var found := 0; var bad := 0
		for pr in pairs:
			var u0 := Time.get_ticks_usec()
			var path: Array = m.find_path(pr[0], pr[1], null)
			var ms := (Time.get_ticks_usec() - u0) / 1000.0
			total += ms; worst = maxf(worst, ms); hops += path.size()
			if path.size() > 0: found += 1
			if path.size() > 0 and (path[-1] != pr[1] or not _valid(path, pr[0])): bad += 1
		var near_total := 0.0; var near_hops := 0
		for i in 100:
			var u1 := Time.get_ticks_usec()
			var np: Array = m.find_path(pairs[i][0], pairs[i][1], null, 2)
			near_total += (Time.get_ticks_usec() - u1) / 1000.0
			near_hops += np.size()
		var u2 := Time.get_ticks_usec()
		var none: Array = []
		for i in 10: none = m.find_path(pairs[i][0], Vector2i(61, 61), null, 2)
		var island := (Time.get_ticks_usec() - u2) / 10000.0
		res[mode] = {"avg": total / pairs.size(), "worst": worst, "hops": hops, "found": found, "bad": bad, "near": near_total / 100.0, "near_hops": near_hops, "island": island, "none": none.size()}
		if mode == "old": m.ext["pathing"] = px
	var n: Dictionary = res["new"]; var o: Dictionary = res["old"]
	notes.append("120 x 120, 300 random ways: new %.2f ms average, %.2f ms worst; old code %.2f / %.2f ms" % [n["avg"], n["worst"], o["avg"], o["worst"]])
	notes.append("120 x 120, 100 ways to within 2 hexes: new %.2f ms, old %.2f ms; target that cannot be reached: new %.2f ms, old %.2f ms" % [n["near"], o["near"], n["island"], o["island"]])
	ok(int(n["found"]) == 300 and int(n["bad"]) == 0, "all 300 random ways are found and valid (found %d, invalid %d)" % [n["found"], n["bad"]])
	ok(int(n["hops"]) == int(o["hops"]), "the same ways as the old search for plain targets (hexes %d against %d)" % [n["hops"], o["hops"]])
	ok(absi(int(n["near_hops"]) - int(o["near_hops"])) <= 100, "ways to within 2 hexes are as short as before within one hex each (%d against %d)" % [n["near_hops"], o["near_hops"]])
	ok(float(n["avg"]) < 6.0 and float(n["worst"]) < 60.0, "a way on 120 x 120 takes %.2f ms on average" % n["avg"])
	ok(int(n["none"]) == 0 and int(o["none"]) == 0 and float(n["island"]) < float(o["island"]), "a target that cannot be reached is given up faster than before (%.2f ms against %.2f ms)" % [n["island"], o["island"]])
	var u3 := Time.get_ticks_usec()
	var pp: Array = px.find_path(pairs[0][0], Vector2i(61, 61), null, 0, true)
	notes.append("120 x 120, partial way towards a sealed pocket: %.2f ms, ends %d hexes from it" % [(Time.get_ticks_usec() - u3) / 1000.0, MapView.hex_dist(pp[-1], Vector2i(61, 61)) if pp.size() > 0 else -1])
	ok(pp.size() > 0 and MapView.hex_dist(pp[-1], Vector2i(61, 61)) <= 4, "a ground click into a sealed place walks as near as possible")
	# reach during a fight on the big map
	p.c["ap"] = 12
	var u4 := Time.get_ticks_usec()
	var r: Dictionary = px.reach_hexes(p, 12)
	notes.append("reach with 12 AP: %d hexes in %.2f ms (cached afterwards)" % [r.size(), (Time.get_ticks_usec() - u4) / 1000.0])
	await _clear_actors()

# ================================================================ every hand-made map
func _in_reach(pr: Dictionary) -> bool:
	return px.touches(p.hex, pr) or px.path_to_prop(pr, p).size() > 0

func _exit_reach(e: Dictionary) -> bool:
	var tried := 0
	for y in range(int(e["y"]), int(e["y"]) + int(e.get("h", 1))):
		for x in range(int(e["x"]), int(e["x"]) + int(e.get("w", 1))):
			var t := Vector2i(x, y)
			if m.is_blocked(t): continue
			if t == p.hex: return true
			var path: Array = m.find_path(p.hex, t, p)
			if path.size() > 0 and path[-1] == t: return true
			tried += 1
			if tried >= 24: return false
	return false

func s_maps() -> void:
	var ids: Array = []
	for f in DirAccess.get_files_at("res://data/maps"):
		if f.ends_with(".json"): ids.append(f.get_basename())
	ids.sort()
	var only_map := _arg("map", "")
	var total_props := 0; var total_exits := 0; var total_spawns := 0
	for id in ids:
		if only_map != "" and id != only_map: continue
		_fresh()
		await _enter(id)
		if not ok(m != null and not m.def.is_empty() and px != null, "map %s loads with the pathing extension" % id): continue
		await _clear_actors()
		gs.close_window()
		m.paused = true
		var spawns: Dictionary = m.def.get("spawns", {})
		var inter: Array = []
		for pid in m.props:
			if m._interactive(m.props[pid]["def"]) and not m.props[pid]["def"].get("dyn", false): inter.append(m.props[pid])
		# first with the locks as they are (for the record), then with every door open
		var locked := 0
		var sp0: Array = spawns.get("default", [m.w / 2, m.h / 2])
		p.teleport(m.free_hex_near(Vector2i(int(sp0[0]), int(sp0[1]))))
		for pr in inter:
			if not _in_reach(pr): locked += 1
		px._sync()
		for d in px._doors: m.set_blocked(Vector2i(int(d["def"]["x"]), int(d["def"]["y"])), false)
		if m.ext.has("wehr"):                            # every gap of the hedge that moves, all three days at once (which of them on which: t_gruenwehr)
			m.ext["wehr"].set_process(false)
			for g in m.ext["wehr"].gates: m.ext["wehr"]._shut(g, true)
		var bad: Array = []
		var miss: Array = []                  # [spawn hex, exit or prop, is exit, text]
		var known := 0
		for sn in spawns:
			var sp: Array = spawns[sn]
			var st: Vector2i = m.free_hex_near(Vector2i(int(sp[0]), int(sp[1])))
			if MapView.hex_dist(st, Vector2i(int(sp[0]), int(sp[1]))) > 3: bad.append("spawn %s at %s lies inside something solid (next free hex %s)" % [sn, str(sp), st])
			p.teleport(st)
			var ei := 0
			for e in m.def.get("exits", []):
				ei += 1
				if not _exit_reach(e): miss.append([st, e, true, "spawn %s cannot reach exit %d (%s, %s) to %s" % [sn, ei, e["x"], e["y"], e.get("to", "world")]])
			for pr in inter:
				if _in_reach(pr): continue
				if KNOWN_UNREACHABLE.has("%s/%s" % [id, pr["id"]]): known += 1
				else: miss.append([st, pr, false, "spawn %s cannot reach prop %s (%s) at %s,%s" % [sn, pr["id"], pr["def"].get("name", pr["def"].get("prop", "door")), pr["def"]["x"], pr["def"]["y"]]])
		# what lies behind a flooded or gassed stretch is meant to be out of reach until that puzzle is solved:
		# solve the hazards of this map the way the game does (flag, then the puzzle extension drains the tiles) and look again
		var gated := {}
		if miss.size() > 0 and m.ext.has("puzzles"):
			var drained := 0
			var pz: Dictionary = Puzzles.on_map(id, m.def)
			for pid in pz:
				if String(pz[pid].get("kind", "")) != "hazard" or Puzzles.solved(pid): continue
				G.state["flags"]["pz_" + pid] = true
				m.ext["puzzles"].refresh(pid)
				drained += 1
			if drained > 0:
				px._sync()
				var stale := 0
				for i in m.w * m.h:
					var fd: Dictionary = px.floor_def(String(m.floor_type[i]))
					if absf(px._ap[i] - maxf(0.25, float(fd.get("ap", 1.0)))) > 0.001 or absf(px._noise[i] - float(fd.get("noise", 0.8))) > 0.001: stale += 1
				ok(stale == 0, "map %s: after %d hazard(s) are cleared every tile costs what its new floor costs (%d stale)" % [id, drained, stale])
		# the same for ground that a map lays once something has happened ("patches": the water of a sewer has fallen)
		var laid := 0
		for q in m.def.get("patches", []):
			if Ground.WET.has(String(q["floor"])): continue
			for y in range(int(q["y"]), int(q["y"]) + int(q["h"])):
				for x in range(int(q["x"]), int(q["x"]) + int(q["w"])):
					var i := m.ti(Vector2i(x, y))
					if not Ground.WET.has(String(m.floor_type[i])): continue
					m.floor_type[i] = String(q["floor"])
					if not m.prop_tile.has(Vector2i(x, y)): m.set_blocked(Vector2i(x, y), false)
					laid += 1
		if laid > 0: px._sync()
		# rooms of a map that one only gets to by a jump ("apart": its spawns there): enough when one side of the jump reaches the thing
		var apart: Array = m.def.get("apart", [])
		if not apart.is_empty():
			var rest: Array = miss
			for sn in spawns:
				if rest.is_empty(): break
				p.teleport(m.free_hex_near(Vector2i(int(spawns[sn][0]), int(spawns[sn][1]))))
				rest = rest.filter(func(ms): return not (_exit_reach(ms[1]) if ms[2] else _in_reach(ms[1])))
			miss = rest
		for ms in miss:
			p.teleport(ms[0])
			if (_exit_reach(ms[1]) if ms[2] else _in_reach(ms[1])): gated[ms[1].get("id", str(ms[1]))] = true
			else: bad.append(ms[3])
		total_props += inter.size(); total_exits += (m.def.get("exits", []) as Array).size(); total_spawns += spawns.size()
		print("    %-18s %3dx%-3d spawns %d  exits %d  things %3d  behind locks %2d  behind hazards %d  known %d  unreachable %d" % [id, m.w, m.h, spawns.size(), (m.def.get("exits", []) as Array).size(), inter.size(), locked, gated.size(), known, bad.size()])
		for b in bad.slice(0, 12): print("        ", b)
		ok(bad.is_empty(), "map %s: every spawn reaches every exit and every thing that can be used (%d problems, first: %s)" % [id, bad.size(), bad[0] if bad.size() > 0 else ""])
	notes.append("hand-made maps checked: %d (%d spawns, %d exits, %d things to use)" % [ids.size() if only_map == "" else 1, total_spawns, total_exits, total_props])

# ================================================================ a real walk on Eisenheim
func s_real() -> void:
	_fresh()
	await _enter("eisenheim")
	if not ok(px != null, "Eisenheim has the pathing extension"): return
	m.paused = true
	# the unlocked container that is furthest away on foot
	var best = null
	var bl := 0
	var score := 0
	for pid in m.props:
		var pr: Dictionary = m.props[pid]
		var pd: Dictionary = pr["def"]
		if not pd.has("container") or int(pd["container"].get("lock", 0)) > 0 or String(pd["container"].get("key", "")) != "": continue
		if absi(int(pd["x"]) - p.hex.x) + absi(int(pd["y"]) - p.hex.y) > 90: continue      # not across the whole wide map
		var path: Array = px.path_to_prop(pr, p)
		var closed := 0
		for hx in path:
			var dp = px._door_at(hx)
			if dp != null and not dp["def"]["door"].get("open", false): closed += 1
		if path.size() + closed * 1000 > score:
			score = path.size() + closed * 1000
			bl = path.size()
			best = pr
	if not ok(best != null and bl > 10, "a container far from the gate can be walked to (%d hexes)" % bl): return
	var doors := 0
	for d in px._doors:
		if d["def"]["door"].get("open", false): doors += 1
	var t0 := Time.get_ticks_msec()
	var tries := 0
	while gs.window_name != "loot" and tries < 6:
		tries += 1
		gs.close_window()
		m.paused = false
		px.go_prop(best)
		p.speed = 40.0
		await until(func(): return gs.window != null or (still() and px.goal.is_empty()), 60.0)
		for i in 2: await get_tree().process_frame
	var doors2 := 0
	for d in px._doors:
		if d["def"]["door"].get("open", false): doors2 += 1
	ok(gs.window_name == "loot", "walked %d hexes to '%s' and opened it (%d clicks, triggers on the way stop a walk)" % [bl, best["def"].get("name", best["id"]), tries])
	notes.append("Eisenheim: %d hexes to '%s' in %d ms real time, %d doors opened on the way, %d clicks" % [bl, best["def"].get("name", best["id"]), Time.get_ticks_msec() - t0, doors2 - doors, tries])
	gs.close_window()
	ok(px.unstick() == 0, "nothing on Eisenheim needs unsticking")

# ================================================================ pictures (xvfb):  ... -- --test=t_pathing --shots=1 --out=/tmp/a14/shot
func _snap(name: String) -> void:
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(1.2).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [_arg("out", "/tmp/a14/shot"), name])
	print("SHOT ", name, " ", img.get_size())

func _shots() -> void:
	var which := _arg("which", "combat,sneak,route")
	if which.contains("combat"):
		# the path under the cursor in a fight: dirt, then mud, more than the action points pay for
		await _enter("t_px_field", _field_def())
		await _clear_actors()
		p.teleport(Vector2i(4, 5))
		var d := spawn("t_px_dummy", 13, 8)
		d.teleport(Vector2i(13, 8))
		c.start(null, true)
		await _my_turn()
		p.c["ap"] = 7
		m.hover_actor = null; m.hover_prop = null
		m.hover_hex = Vector2i(11, 4)
		m._path_preview = m.find_path(p.hex, m.hover_hex, p)
		m._center_cam(true)
		c.changed.emit()
		await _snap("combat")
		c.stop()
	if which.contains("sneak"):
		await _enter("t_px_room", _room_def())
		await _clear_actors()
		var foe := spawn("t_px_dummy", 15, 5)
		foe.teleport(Vector2i(15, 5))
		foe.facing = 4
		var foe2 := spawn("t_px_dummy", 17, 8)
		foe2.teleport(Vector2i(17, 8))
		foe2.facing = 2
		p.teleport(Vector2i(19, 5))
		m.toggle_sneak()
		for i in 22: px.detect(foe, [p.hex])
		for i in 3: px.detect(foe2, [p.hex])
		px._noise_at = p.hex
		px._noise_r = px.noise_radius(p.hex)
		px._noise_t = px._now - 0.3
		m.hover_actor = null; m.hover_prop = null; m.hover_hex = Vector2i(18, 6)
		m._center_cam(true)
		await _snap("sneak")
		if m.in_combat: c.stop()
	if which.contains("route"):
		# a night walk along the main street, sneaking: way dots, HIDDEN, the ring of the last step
		_fresh()
		G.state["time"] = 23 * 60
		await _enter("eisenheim")
		m.paused = false
		m.toggle_sneak()
		px.go_hex(Vector2i(36, 27))
		m._center_cam(true)
		await _snap("route")
