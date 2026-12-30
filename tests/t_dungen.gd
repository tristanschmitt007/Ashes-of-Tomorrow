extends Node
## Dungeon generator test (headless):
##   TEST_TIMEOUT=400 tools/run_tests.sh t_dungen           30 seeds per theme and size, validated; prints DUNGEN OK
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_dungen --seeds=5        a shorter run
##   timeout 60 ~/tools/godot --headless --path . -- --test=t_dungen --dump=1 --theme=cave --seed=3 --w=48 --h=44 --danger=2 [--boss=raider_boss]
##       prints one level as text (# wall, . floor, + door, L locked door, < > stairs, c container, e enemy, B boss, o prop, * light)
## Screenshot of a generated level (needs a display):
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
##       --test=t_dungen --shot=/tmp/a17/a.png --theme=bunker --seed=7 --danger=2 [--w=48 --h=44] [--at=x,y | --room=kind] [--zoom=0.7]
var main
const DunGen = preload("res://scripts/systems/dungen.gd")
const SIZES := [[36, 34], [48, 46], [64, 56]]
var fails: Array = []

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _fail(tag: String, msg: String) -> void:
	fails.append("%s: %s" % [tag, msg])
	if fails.size() <= 40: print("  FAIL %s: %s" % [tag, msg])

func _spec(theme: String, sd: int, w: int, h: int, danger: int) -> Dictionary:
	return {"id": "t_%s_%d" % [theme, sd], "seed": sd, "theme": theme, "w": w, "h": h, "danger": danger, "level": 1, "levels": 2, "name": "Test " + theme,
		"region": "iron_basin", "enemies": [], "boss": "", "up": "world", "down": {"map": "t_below", "spawn": "from_up"}, "no_decorate": true}

func _arg_spec() -> Dictionary:
	var s := _spec(_arg("theme", "bunker"), int(_arg("seed", "7")), int(_arg("w", "48")), int(_arg("h", "46")), int(_arg("danger", "2")))
	s["boss"] = _arg("boss", "")
	if _arg("last", "0") == "1": s["down"] = null
	if _arg("decor", "0") == "1": s.erase("no_decorate")
	if _arg("enemies") != "": s["enemies"] = Array(_arg("enemies").split(","))
	return s

static func ascii(def: Dictionary) -> String:
	var w := int(def["w"])
	var h := int(def["h"])
	var g: Array = []
	for y in h:
		var row: Array = []
		for x in w:
			var ft := String(def["floor_key"].get(String(def["floor"][y])[x], ""))
			var ch := " "
			if String(def["walls"][y])[x] != ".": ch = "#"
			elif ft == "water": ch = "~"
			elif ft == "toxic": ch = ","
			elif ft != "": ch = "."
			row.append(ch)
		g.append(row)
	for pd in def["props"]:
		var x := int(pd["x"])
		var y := int(pd["y"])
		var ch := "o"
		if pd.has("door"): ch = "L" if (int(pd["door"].get("lock", 0)) > 0 or String(pd["door"].get("key", "")) != "") else ("'" if pd["door"].get("open", false) else "+")
		elif pd.has("to"): ch = "<" if String(pd["id"]) == "dg_up" else ">"
		elif not pd.has("prop"): ch = "*"
		elif pd.has("container") or DB.props.get(String(pd["prop"]), {}).has("container"): ch = "c"
		elif pd.has("use"): ch = "s"
		elif not DunGen._pd_solid(pd): ch = ":"
		var sz := DunGen._prop_size(String(pd.get("prop", "")), int(pd.get("r", 0))) if pd.has("prop") else Vector2i(1, 1)
		for dy in sz.y:
			for dx in sz.x:
				if y + dy < h and x + dx < w and (ch != "*" or g[y + dy][x + dx] == "."): g[y + dy][x + dx] = ch
	for ad in def["actors"]: g[int(ad["y"])][int(ad["x"])] = "B" if String(ad["id"]).ends_with("_boss") else "e"
	for sn in def["spawns"]: g[int(def["spawns"][sn][1])][int(def["spawns"][sn][0])] = "@"
	var out := ""
	for row in g: out += "".join(row) + "\n"
	return out

func _ready() -> void:
	await get_tree().process_frame
	if _arg("dump") != "":
		var def: Dictionary = DunGen.build(_arg_spec())
		print(ascii(def))
		var gen: Dictionary = def["gen"]
		for i in gen["rooms"].size(): print("  room %d %s" % [i, JSON.stringify(gen["rooms"][i])])
		print("main_path ", gen["main_path"], " dead_ends ", gen["dead_ends"], " locks ", JSON.stringify(gen["locks"]), " attempts ", gen["attempts"], " decorated ", gen.get("decorated", []))
		print(JSON.stringify(DunGen.validate(def, true)))
		get_tree().quit()
		return
	if _arg("shot") != "":
		await _shot()
		get_tree().quit()
		return
	var seeds := int(_arg("seeds", "30"))
	var t_all := Time.get_ticks_msec()
	print("DUNGEN: %d seeds x %d sizes x %d themes" % [seeds, SIZES.size(), DunGen.THEMES.size()])
	var bosses: Array = []
	for b in ["raider_boss", "brute_chief", "e2_warden"]:
		if DB.actors.has(b): bosses.append(b)
	var grand := 0
	for theme: String in DunGen.THEMES:
		var st := {"n": 0, "bad": 0, "rooms": 0, "doors": 0, "locks": 0, "actors": 0, "cont": 0, "lights": 0, "retry": 0, "bare": 0, "opt": 0, "ms": 0, "main": 0, "dead": 0, "kinds": {}, "key": 0, "switch": 0, "pick": 0, "boss": 0, "loops": 0}
		for si in SIZES.size():
			for k in seeds:
				var sd := 1000 + k * 7919 + si * 131 + theme.hash() % 977
				var spec := _spec(theme, sd, SIZES[si][0], SIZES[si][1], 1 + k % 5)
				if k % 6 == 5 and not bosses.is_empty(): spec["boss"] = bosses[k % bosses.size()]
				if k % 7 == 3: spec["down"] = null
				if k % 4 == 1: spec["up"] = {"map": "t_above", "spawn": "from_down"}
				var tag := "%s/%d/%dx%d/d%d" % [theme, sd, spec["w"], spec["h"], spec["danger"]]
				var t0 := Time.get_ticks_msec()
				var def: Dictionary = DunGen.build(spec)
				st["ms"] += Time.get_ticks_msec() - t0
				st["n"] += 1
				if def.is_empty():
					_fail(tag, "no definition")
					st["bad"] += 1
					continue
				var res: Dictionary = DunGen.validate(def, true)
				if not res["ok"]:
					st["bad"] += 1
					_fail(tag, String(res["errors"][0]) + (" (+%d more)" % (res["errors"].size() - 1) if res["errors"].size() > 1 else ""))
				_contract(tag, def, spec)
				var gen: Dictionary = def["gen"]
				st["rooms"] += int(res["rooms"]); st["doors"] += int(res["doors"]); st["locks"] += int(res["locks"]); st["actors"] += int(res["actors"])
				st["cont"] += int(res["containers"]); st["lights"] += int(res["lights"]); st["opt"] += int(res["optional_rooms"])
				st["retry"] += int(gen.get("attempts", 1)) - 1
				if gen.get("bare", false): st["bare"] += 1
				st["main"] += (gen["main_path"] as Array).size()
				st["dead"] += (gen["dead_ends"] as Array).size()
				for r in gen["rooms"]: st["kinds"][r["kind"]] = true
				for L in gen["locks"]: st[String(L["kind"])] = int(st.get(String(L["kind"]), 0)) + 1
				if gen.has("boss"): st["boss"] += 1
				if spec["boss"] != "" and not gen.has("boss"): _fail(tag, "boss %s was not placed" % spec["boss"])
				if spec["danger"] >= 2 and int(res["actors"]) == 0: _fail(tag, "no enemies at danger %d" % spec["danger"])
				if int(res["containers"]) < 2: _fail(tag, "only %d containers" % int(res["containers"]))
				if int(res["rooms"]) < 3: _fail(tag, "only %d rooms" % int(res["rooms"]))
		var n := float(maxi(1, st["n"]))
		grand += int(st["n"])
		print("  %-8s %3d levels, %d invalid | avg rooms %.1f (main path %.1f, dead ends %.1f, %d kinds) doors %.1f locks %.2f (key %d, switch %d, pick %d) optional rooms %.2f | enemies %.1f containers %.1f lights %.1f | bosses %d | retries %d, bare %d | %.0f ms each" % [
			theme, st["n"], st["bad"], st["rooms"] / n, st["main"] / n, st["dead"] / n, st["kinds"].size(), st["doors"] / n, st["locks"] / n, st["key"], st["switch"], st["pick"], st["opt"] / n,
			st["actors"] / n, st["cont"] / n, st["lights"] / n, st["boss"], st["retry"], st["bare"], st["ms"] / n])
		if int(st["kinds"].size()) < 5: _fail(theme, "only %d room kinds seen" % st["kinds"].size())
	# determinism, and a json round trip keeps the level valid
	var a := JSON.stringify(DunGen.build(_spec("bunker", 4242, 48, 46, 3)))
	var b := JSON.stringify(DunGen.build(_spec("bunker", 4242, 48, 46, 3)))
	var c2 := JSON.stringify(DunGen.build(_spec("bunker", 4243, 48, 46, 3)))
	if a != b: _fail("determinism", "same spec gave different levels")
	if a == c2: _fail("determinism", "different seeds gave the same level")
	var rt: Dictionary = JSON.parse_string(a)
	var rr: Dictionary = DunGen.validate(rt, true)
	if not rr["ok"]: _fail("json", "level does not validate after a json round trip: %s" % String(rr["errors"][0]))
	# odd specs must not break it
	for odd in [{"seed": 5}, {"seed": 6, "theme": "nonsense", "w": 10, "h": 500}, {"seed": 7, "theme": "cave", "w": 24, "h": 24, "danger": 9, "boss": "no_such_boss", "enemies": ["no_such_rat"]},
			{"seed": 8, "theme": "mine", "w": 100, "h": 30, "danger": 5, "down": null, "up": "kreuzweg"}]:
		odd["no_decorate"] = true
		var od: Dictionary = DunGen.build(odd)
		var orr: Dictionary = DunGen.validate(od, true) if not od.is_empty() else {"ok": false, "errors": ["empty"]}
		if not orr["ok"]: _fail("odd spec %s" % JSON.stringify(odd), String(orr["errors"][0]))
	# the validator itself must notice a broken level
	_negative()
	# helpers for the decorators
	var hd: Dictionary = DunGen.build(_spec("lab", 99, 48, 46, 2))
	var spots: Array = DunGen.free_spots(hd, int(hd["gen"]["main_path"][1]))
	if spots.is_empty(): _fail("free_spots", "no free spot in a main path room")
	var crates := 0
	for ri in hd["gen"]["rooms"].size():
		for i in 4:                                  # one at a time, asking again after each
			spots = DunGen.free_spots(hd, ri)
			if spots.is_empty(): break
			var sp: Array = spots[(i * 7 + ri) % spots.size()]
			hd["props"].append({"id": "x%d_%d" % [ri, i], "prop": "crate", "x": sp[0], "y": sp[1]})
			crates += 1
	var hres: Dictionary = DunGen.validate(hd, true)
	if not hres["ok"]: _fail("free_spots", "%d crates on free spots broke the level: %s" % [crates, String(hres["errors"][0])])
	else: print("  free_spots: %d crates added one by one, level still valid" % crates)
	# with the decorators of the other systems, if their scripts exist
	var deco := {"n": 0, "ok": 0, "strict": 0, "dropped": 0, "ran": {}}
	for theme: String in DunGen.THEMES:
		for k in 3:
			var spec := _spec(theme, 500 + k * 31, 48, 46, 1 + (k * 2) % 5)
			spec.erase("no_decorate")
			var def: Dictionary = DunGen.build(spec)
			deco["n"] += 1
			if def.is_empty(): continue
			if DunGen.validate(def, false)["ok"]: deco["ok"] += 1
			else: _fail("decorated %s/%d" % [theme, k], String(DunGen.validate(def, false)["errors"][0]))
			if DunGen.validate(def, true)["ok"]: deco["strict"] += 1
			else: print("    decorated %s/%d strict: %s" % [theme, k, String(DunGen.validate(def, true)["errors"][0])])
			deco["dropped"] += (def["gen"].get("dropped", []) as Array).size()
			for d in def["gen"].get("decorated", []): deco["ran"][d] = int(deco["ran"].get(d, 0)) + 1
	print("  decorated: %d levels, %d reachable, %d also pass the no-skill proof, decorators run %s, dropped %d" % [deco["n"], deco["ok"], deco["strict"], JSON.stringify(deco["ran"]), deco["dropped"]])
	await _in_engine()
	print("built %d levels in %.1f s" % [grand, (Time.get_ticks_msec() - t_all) / 1000.0])
	for f in fails.slice(40): print("  FAIL ", f)
	print("DUNGEN OK" if fails.is_empty() else "DUNGEN FAILED (%d)" % fails.size())
	get_tree().quit()

func _contract(tag: String, def: Dictionary, spec: Dictionary) -> void:
	## What the other systems rely on (wave 3 contract).
	var gen: Dictionary = def["gen"]
	for k in ["rooms", "main_path", "dead_ends", "doors"]:
		if not (gen.get(k) is Array): _fail(tag, "gen.%s missing" % k)
	for sn in ["from_up", "from_down", "default"]:
		if not def["spawns"].has(sn): _fail(tag, "spawn %s missing" % sn)
	if def.get("outdoor", true) != false: _fail(tag, "not an indoor map")
	if String(def["id"]) != String(spec["id"]): _fail(tag, "id changed")
	for r in gen["rooms"]:
		for k in ["x", "y", "w", "h", "kind"]:
			if not r.has(k): _fail(tag, "room without %s" % k)
	if (gen["main_path"] as Array).size() < 2: _fail(tag, "main path of %d rooms" % (gen["main_path"] as Array).size())
	var up_ok := false
	var down_ok := false
	for pd in def["props"]:
		if not pd.has("to"): continue
		if String(pd["to"]) == DunGen._link(spec["up"]): up_ok = true
		if spec["down"] != null and String(pd["to"]) == DunGen._link(spec["down"]): down_ok = true
	if not up_ok: _fail(tag, "no stairs up to %s" % str(spec["up"]))
	if spec["down"] != null and not down_ok: _fail(tag, "no stairs down")
	if spec["down"] == null:
		for pd in def["props"]:
			if pd.has("to") and String(pd["id"]) == "dg_down": _fail(tag, "stairs down on the last level")
	# the level must survive the save file
	for ad in def["actors"]:
		if not String(ad["id"]).begins_with(String(def["id"])): _fail(tag, "actor id %s is not unique to the map" % ad["id"])

func _negative() -> void:
	var def: Dictionary = DunGen.build(_spec("bunker", 31337, 48, 46, 4))
	var gen: Dictionary = def["gen"]
	var main_lock = null
	for L in gen["locks"]:
		if L["main"] and L.has("holder"): main_lock = L
	if main_lock == null:
		_fail("negative", "the danger 4 bunker has no main lock with a key or switch")
		return
	# 1. take the key or the switch away: the strict proof must fail, the plain reachability must still hold
	var broken: Dictionary = def.duplicate(true)
	for pd in broken["props"]:
		if String(pd.get("id", "")) == String(main_lock["holder"]):
			if pd.has("container"): pd["container"]["items"] = []
			pd.erase("use")
	if DunGen.validate(broken, true)["ok"]: _fail("negative", "a level without the key still passes the strict proof")
	if not DunGen.validate(broken, false)["ok"]: _fail("negative", "a level without the key fails plain reachability")
	# 2. wall up the locked door
	var walled: Dictionary = def.duplicate(true)
	var y := int(main_lock["y"])
	var x := int(main_lock["x"])
	walled["props"] = walled["props"].filter(func(pd): return String(pd.get("id", "")) != String(main_lock["door"]))
	walled["walls"][y] = String(walled["walls"][y]).substr(0, x) + "C" + String(walled["walls"][y]).substr(x + 1)
	walled["floor"][y] = String(walled["floor"][y]).substr(0, x) + " " + String(walled["floor"][y]).substr(x + 1)
	if DunGen.validate(walled, false)["ok"]: _fail("negative", "a walled-up main door is not noticed")
	# 3. a crate in a corridor
	var blocked: Dictionary = def.duplicate(true)
	var d0: Array = gen["doors"][0]
	var b := DunGen.blocked_grid(blocked)
	for nb in DunGen.neighbors(int(d0[0]), int(d0[1])):
		if b[nb.y * int(def["w"]) + nb.x] == 0 and DunGen.room_at(def, nb.x, nb.y) < 0:
			blocked["props"].append({"id": "neg_crate", "prop": "crate", "x": nb.x, "y": nb.y})
			blocked["props"].append({"id": "neg_crate2", "prop": "crate", "x": int(d0[0]), "y": int(d0[1])})
			break
	if DunGen.validate(blocked, false)["ok"]: _fail("negative", "crates in a doorway are not noticed")

func _in_engine() -> void:
	## Two connected levels in a real MapView: stairs link both ways, doors and locks behave, the way down can be walked.
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 11 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var s1 := _spec("bunker", 2197, 52, 46, 2)
	s1["id"] = "tdg_l1"
	s1["down"] = {"map": "tdg_l2", "spawn": "from_up"}
	var s2 := _spec("cave", 2198, 46, 44, 1)
	s2["id"] = "tdg_l2"
	s2["level"] = 2
	s2["up"] = {"map": "tdg_l1", "spawn": "from_down"}
	s2["down"] = null
	var d1: Dictionary = DunGen.build(s1)
	var d2: Dictionary = DunGen.build(s2)
	# through json, as after loading a save
	G.state["maps"]["tdg_l1"] = {"def": JSON.parse_string(JSON.stringify(d1))}
	G.state["maps"]["tdg_l2"] = {"def": JSON.parse_string(JSON.stringify(d2))}
	await gs.enter_map("tdg_l1", "from_up")
	gs.close_window()
	var m: MapView = gs.map
	if m == null or m.player == null:
		_fail("engine", "level 1 did not load")
		return
	var su: Array = d1["spawns"]["from_up"]
	if m.player.hex != Vector2i(int(su[0]), int(su[1])): _fail("engine", "player at %s, spawn from_up is %s" % [m.player.hex, su])
	var others := 0
	for act in m.actors:
		if act == m.player: continue
		others += 1
		if m.is_blocked(act.hex): _fail("engine", "actor %s stands on a blocked hex" % act.id)
	if others != (d1["actors"] as Array).size(): _fail("engine", "%d actors on the map, %d in the definition" % [others, (d1["actors"] as Array).size()])
	if m.props.size() != (d1["props"] as Array).size(): _fail("engine", "%d props built, %d defined" % [m.props.size(), (d1["props"] as Array).size()])
	if m.lights.size() < 3: _fail("engine", "only %d lights" % m.lights.size())
	# every prop the generator thinks is solid blocks in the engine, and nothing else does
	var bg := DunGen.blocked_grid(d1, false)
	var diff := 0
	for y in m.h:
		for x in m.w:
			if (bg[y * m.w + x] == 1) != m.is_blocked(Vector2i(x, y)): diff += 1
	if diff > 0: _fail("engine", "%d tiles differ between the generator's grid and MapView.blocked" % diff)
	# the locked door: shut for the pathfinder, opens with its key or switch
	var lock = null
	for L in d1["gen"]["locks"]:
		if L["main"]: lock = L
	var down: Dictionary = m.props.get("dg_down", {})
	if down.is_empty(): _fail("engine", "no stairs down prop")
	var sd: Array = d1["spawns"]["from_down"]
	var goal := Vector2i(int(sd[0]), int(sd[1]))
	if lock != null:
		if not m.find_path(m.player.hex, goal, m.player).is_empty(): _fail("engine", "the way down is open although the main door is locked")
		var holder: Dictionary = m.props.get(String(lock["holder"]), {})
		if holder.is_empty(): _fail("engine", "key holder prop missing")
		else:
			var ht: Vector2i = holder["tiles"][0]
			if m.find_path(m.player.hex, ht, m.player, 1).is_empty() and MapView.hex_dist(m.player.hex, ht) > 1: _fail("engine", "no path to the key holder %s" % lock["holder"])
			m.player.teleport(m.free_hex_near(ht, 1))
			if String(lock["kind"]) == "key":
				m.interact(holder)
				gs.close_window()
				for it in holder["def"]["container"].get("inv", []): G.add_item(G.player, it)
				if not G.has_item(String(lock["key"])): _fail("engine", "the key %s was not in its container" % lock["key"])
			else:
				m.interact(holder)
			var door: Dictionary = m.props[String(lock["door"])]
			m.player.teleport(m.free_hex_near(Vector2i(int(lock["x"]), int(lock["y"])), 1))
			if String(lock["kind"]) == "key": m.interact(door)
			await get_tree().process_frame
			if m.is_blocked(Vector2i(int(lock["x"]), int(lock["y"]))): _fail("engine", "the %s lock did not open" % lock["kind"])
			if String(lock["kind"]) == "key" and G.has_item(String(lock["key"])): _fail("engine", "the key was not used up")
		m.player.teleport(m.free_hex_near(Vector2i(int(su[0]), int(su[1]))))
	var path := m.find_path(m.player.hex, goal, m.player)
	if path.is_empty(): _fail("engine", "no path from the entrance to the stairs down")
	print("  engine: level 1 loaded, %d actors, %d props, %d lights, way down %d hexes, lock %s" % [others, m.props.size(), m.lights.size(), path.size(), "none" if lock == null else String(lock["kind"])])
	# down the stairs and back
	if not down.is_empty():
		m.player.teleport(goal)
		m.interact(down)
		for i in 6: await get_tree().process_frame
		gs.close_window()
		m = gs.map
		if String(G.state["map"]) != "tdg_l2": _fail("engine", "stairs down led to %s" % String(G.state["map"]))
		else:
			var su2: Array = d2["spawns"]["from_up"]
			if m.player.hex != Vector2i(int(su2[0]), int(su2[1])): _fail("engine", "arrival on level 2 at %s, expected %s" % [m.player.hex, su2])
			var up: Dictionary = m.props.get("dg_up", {})
			if up.is_empty(): _fail("engine", "no way up on level 2")
			else:
				m.interact(up)
				for i in 6: await get_tree().process_frame
				gs.close_window()
				m = gs.map
				if String(G.state["map"]) != "tdg_l1": _fail("engine", "stairs up led to %s" % String(G.state["map"]))
				elif m.player.hex != goal: _fail("engine", "back on level 1 at %s, expected from_down %s" % [m.player.hex, goal])
				elif lock != null and m.is_blocked(Vector2i(int(lock["x"]), int(lock["y"]))): _fail("engine", "the opened door is shut again after coming back")
				print("  engine: stairs down and up again work, door state kept")

func _shot() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var spec := _arg_spec()
	var def: Dictionary = DunGen.build(spec)
	G.state["maps"][def["id"]] = {"def": def}
	await gs.enter_map(def["id"], "from_up")
	var m: MapView = gs.map
	m.paused = true
	gs.close_window()
	var at := Vector2i(-1, -1)
	if _arg("at") != "":
		var p := _arg("at").split(",")
		at = Vector2i(int(p[0]), int(p[1]))
	elif _arg("room") != "":
		for r in def["gen"]["rooms"]:
			if String(r["kind"]) == _arg("room"): at = Vector2i(int(r["cx"]), int(r["cy"]))
	if at.x >= 0:
		m.player.teleport(m.free_hex_near(at))
		m._update_cutaway()
		m._center_cam(true)
	if _arg("zoom") != "": m.cam.zoom = Vector2.ONE * float(_arg("zoom"))
	if _arg("bright", "0") == "1": m._modulate.color = Color(0.8, 0.8, 0.8)
	print("rooms: ", def["gen"]["rooms"].map(func(r): return "%s@%d,%d" % [r["kind"], r["cx"], r["cy"]]))
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(float(_arg("wait", "1.6"))).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("shot"))
	print("SHOT ", _arg("shot"), " ", img.get_size())
