extends Node
## Wilderness generator test.
##   timeout 170 ~/tools/godot --headless --path . -- --test=t_mapgen            validates 30+ maps, loads one, prints MAPGEN OK
## Screenshot of one generated map (needs a display, see docs/WORLD.md):
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
##       --test=t_mapgen --shot=/tmp/a11/a.png --region=black_forest --enc=enc_tusker_sounder --seed=7 [--zoom=0.6] [--at=x,y|focus]
var main
const MapGen = preload("res://scripts/systems/mapgen.gd")
var fails: Array = []

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _fail(tag: String, msg: String) -> void:
	fails.append("%s: %s" % [tag, msg])

func _size(pd: Dictionary) -> Vector2i:
	var man: Dictionary = DB.manifests["props"]
	var n: String = pd["prop"]
	if int(pd.get("r", 0)) == 1 and man.has(n + "_r"): n += "_r"
	var s: Array = man.get(n, {}).get("size", [1, 1])
	return Vector2i(int(s[0]), int(s[1]))

func _validate(tag: String, def: Dictionary, enc: Dictionary) -> void:
	## Independent check of one generated map against what MapView will build from it.
	for k in ["id", "name", "w", "h", "outdoor", "music", "amb", "region", "weather", "spawn_face", "floor", "floor_key", "walls", "wall_key",
			"zones", "props", "actors", "exits", "spawns", "triggers"]:
		if not def.has(k): _fail(tag, "missing key " + k)
	var w := int(def.get("w", 0))
	var h := int(def.get("h", 0))
	if w < 40 or w > 48 or h < 40 or h > 48: _fail(tag, "size %dx%d" % [w, h])
	var rows: Array = def.get("floor", [])
	var wrows: Array = def.get("walls", [])
	var fk: Dictionary = def.get("floor_key", {})
	var wk: Dictionary = def.get("wall_key", {})
	if rows.size() != h or wrows.size() != h: _fail(tag, "row count"); return
	for k in fk:
		if DB.tex("floors/%s.png" % fk[k]) == null: _fail(tag, "floor texture missing: %s" % fk[k])
	for k in wk:
		if not ["concrete", "brick", "scrap", "plaster", "bunker", "wood", "rock"].has(wk[k]): _fail(tag, "unknown wall %s" % wk[k])
	var blocked := PackedByteArray()
	blocked.resize(w * h); blocked.fill(0)
	var kinds := {}
	for y in h:
		if String(rows[y]).length() != w or String(wrows[y]).length() != w: _fail(tag, "row %d length" % y); return
		for x in w:
			var ch: String = rows[y][x]
			if not fk.has(ch): _fail(tag, "floor char %s not in key" % ch); return
			kinds[fk[ch]] = true
			if fk[ch] == "water" or fk[ch] == "": blocked[y * w + x] = 1
			var wc: String = wrows[y][x]
			if wc != ".":
				if not wk.has(wc): _fail(tag, "wall char %s not in key" % wc)
				blocked[y * w + x] = 1
	if kinds.size() < 2: _fail(tag, "ground is a single floor type")
	var man: Dictionary = DB.manifests["props"]
	var ids := {}
	var prop_tiles := {}
	var solid_n := 0
	for pd in def.get("props", []):
		if ids.has(pd.get("id", "")): _fail(tag, "duplicate prop id %s" % pd.get("id", ""))
		ids[pd.get("id", "")] = true
		if not man.has(pd.get("prop", "")): _fail(tag, "prop not in manifest: %s" % pd.get("prop", "")); continue
		var size := _size(pd)
		var sprite: String = pd["prop"] + ("_r" if int(pd.get("r", 0)) == 1 and man.has(pd["prop"] + "_r") else "")
		if not ResourceLoader.exists("res://assets/props/%s.png" % sprite) and not FileAccess.file_exists("res://assets/props/%s.png" % sprite): _fail(tag, "prop texture not loadable: %s" % sprite)      # A15: fresh art is read from disk in development runs (DB.tex)
		var solid: bool = pd.get("solid", not pd.get("flat", false))
		if solid: solid_n += 1
		for dy in size.y:
			for dx in size.x:
				var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
				if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h:
					if not pd.get("border", false): _fail(tag, "prop %s outside the map" % pd["prop"])      # rock of a closed edge stands outside, its foot on the edge row
					continue
				if prop_tiles.has(t): _fail(tag, "props overlap at %s (%s, %s)" % [t, pd["prop"], prop_tiles[t]])
				prop_tiles[t] = pd["prop"]
				if blocked[t.y * w + t.x] == 1 and solid and not pd.get("border", false): _fail(tag, "prop %s on a blocked tile %s" % [pd["prop"], t])
		if pd.has("container") and not DB.loot.has(pd["container"].get("loot", "")): _fail(tag, "container loot table missing")
	for pd in def.get("props", []):
		if not man.has(pd.get("prop", "")): continue
		if pd.get("solid", not pd.get("flat", false)):
			var size := _size(pd)
			for dy in size.y:
				for dx in size.x:
					var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
					if t.x >= 0 and t.y >= 0 and t.x < w and t.y < h: blocked[t.y * w + t.x] = 1
	if solid_n < 8: _fail(tag, "only %d solid props" % solid_n)
	# reachability from the spawn (the engine's own hex neighbours)
	var sp: Array = def.get("spawns", {}).get("default", [])
	if sp.size() != 2: _fail(tag, "no default spawn"); return
	var spawn := Vector2i(int(sp[0]), int(sp[1]))
	if blocked[spawn.y * w + spawn.x] == 1: _fail(tag, "spawn blocked"); return
	if mini(mini(spawn.x, spawn.y), mini(w - 1 - spawn.x, h - 1 - spawn.y)) > 5: _fail(tag, "spawn not near an edge")
	var seen := {spawn: true}
	var q: Array = [spawn]
	var qi := 0
	while qi < q.size():
		var cur: Vector2i = q[qi]
		qi += 1
		for n in MapView.neighbors(cur):
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n) or blocked[n.y * w + n.x] == 1: continue
			seen[n] = true
			q.append(n)
	if seen.size() < w * h / 2: _fail(tag, "only %d tiles reachable" % seen.size())
	var edges := [false, false, false, false]
	for e in def.get("exits", []):
		if e.get("to", "") != "world": _fail(tag, "exit not to world")
		var hit := false
		for y in range(int(e["y"]), int(e["y"]) + int(e["h"])):
			for x in range(int(e["x"]), int(e["x"]) + int(e["w"])):
				if seen.has(Vector2i(x, y)): hit = true
		if not hit: _fail(tag, "exit unreachable: %s" % e.get("name", "?"))
		if int(e["y"]) == 0 and int(e["w"]) > 1: edges[0] = true
		if int(e["y"]) == h - 1: edges[1] = true
		if int(e["x"]) == 0 and int(e["h"]) > 1: edges[2] = true
		if int(e["x"]) == w - 1: edges[3] = true
		if Rect2i(int(e["x"]), int(e["y"]), int(e["w"]), int(e["h"])).has_point(spawn): _fail(tag, "spawn stands on an exit")
	# an edge is a way out unless a border closes it (scripts/systems/borders.gd); at least the road's two edges are open
	var shut: Dictionary = (def.get("border", {}) as Dictionary).get("closed", {})
	var names := ["n", "s", "w", "e"]
	for i in 4:
		if edges[i] == shut.has(names[i]): _fail(tag, "edge %s: exit %s, border %s" % [names[i], edges[i], shut.get(names[i], "none")])
	if shut.size() > 2: _fail(tag, "more than two edges closed")
	for pd in def.get("props", []):
		if pd.has("container"):
			var near := false
			for n in MapView.neighbors(Vector2i(int(pd["x"]), int(pd["y"]))):
				if seen.has(n): near = true
			if not near: _fail(tag, "container unreachable")
	# actors
	var at := {}
	var lo := 0
	var hi := 0
	for e in enc.get("actors", []):
		if not DB.actors.has(e[0]): continue
		var n = e[1] if e.size() > 1 else 1
		lo += int(n[0]) if n is Array else int(n)
		hi += int(n[1]) if n is Array else int(n)
	var an: int = (def.get("actors", []) as Array).size()
	if an < mini(lo, 12) or an > mini(hi, 12): _fail(tag, "%d actors, expected %d to %d" % [an, lo, hi])
	for ad in def.get("actors", []):
		var t := Vector2i(int(ad["x"]), int(ad["y"]))
		if not DB.actors.has(ad.get("tpl", "")): _fail(tag, "unknown actor template %s" % ad.get("tpl", ""))
		if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h: _fail(tag, "actor outside"); continue
		if blocked[t.y * w + t.x] == 1: _fail(tag, "actor %s on a blocked tile %s" % [ad["tpl"], t])
		if not seen.has(t): _fail(tag, "actor %s unreachable at %s" % [ad["tpl"], t])
		if at.has(t) or prop_tiles.has(t): _fail(tag, "actor tile %s taken" % t)
		at[t] = true
		var d := MapView.hex_dist(t, spawn)
		if d < 12 or d > 18: _fail(tag, "actor %s is %d hexes from the spawn" % [ad["tpl"], d])
	for e in enc.get("actors", []):
		if e.size() > 2 and DB.actors.has(e[0]):
			var found := false
			for ad in def.get("actors", []):
				if ad["tpl"] == e[0] and ad.get("team", "") == e[2]: found = true
			if not found and int(e[1][0] if e[1] is Array else e[1]) > 0: _fail(tag, "team %s not applied" % e[2])
	if ["neutral", "merchant"].has(enc.get("kind", "")):
		var fc: Array = def.get("focus", [0, 0])
		var okf := false
		for pd in def.get("props", []):
			if not ["campfire", "car_wreck", "tent"].has(pd["prop"]): continue
			var size := _size(pd)                    # nearest tile of the footprint, not its corner
			for dy in size.y:
				for dx in size.x:
					if MapView.hex_dist(Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy), Vector2i(int(fc[0]), int(fc[1]))) <= 6: okf = true
		if not okf: _fail(tag, "no campfire or wreck at the focus")

func _ready() -> void:
	await get_tree().process_frame
	if _arg("shot") != "":
		await _shot()
		get_tree().quit()
		return
	var regions: Array = DB.regions.keys()
	var encs: Array = DB.encounters.keys()
	encs.sort()
	if _arg("sweep") != "":                          # robustness sweep: --sweep=N maps per region, every one validated
		var n_fallback := 0
		var n_maps := 0
		for r in regions:
			for i in int(_arg("sweep")):
				var e: Dictionary = DB.encounters[encs[(i * 13 + n_maps) % encs.size()]]
				var sd := i * 7919 + n_maps
				if not MapGen._build(sd, r, e, false).get("ok", false): n_fallback += 1
				var before := fails.size()
				var dd: Dictionary = MapGen.wilderness(sd, r, e)
				_validate("%s/%d" % [r, sd], dd, e)
				if fails.size() > before:
					var near: Array = []
					for pd in dd["props"]:
						if ["campfire", "car_wreck", "tent", "truck_wreck"].has(pd["prop"]): near.append([pd["prop"], pd["x"], pd["y"]])
					print("  detail: enc=", encs[(i * 13 + n_maps) % encs.size()], " kind=", dd["kind"], " focus=", dd["focus"], " spawn=", dd["spawns"]["default"], " ", near)
				n_maps += 1
		for f in fails: print("FAIL ", f)
		print("SWEEP %d maps, %d needed the bare fallback, %d problems" % [n_maps, n_fallback, fails.size()])
		get_tree().quit()
		return
	var cases: Array = []
	# synthetic encounters so that the test does not depend on the content file
	var synth := [
		{"id": "syn_pack", "kind": "hostile", "title": "Test pack", "danger": 2, "actors": [["mutant_hound", [2, 4]], ["wild_dog", 2]]},
		{"id": "syn_camp", "kind": "neutral", "title": "Test camp", "danger": 1, "actors": [["traveller_m", 1], ["traveller_f", [1, 2]], ["scavenger_armed", 1, "neutral"]]},
		{"id": "syn_trade", "kind": "merchant", "title": "Test caravan", "danger": 1, "actors": [["caravan_trader", 1], ["caravan_guard", [2, 3]]]},
		{"id": "syn_event", "kind": "event", "title": "Test find", "danger": 1, "actors": []},
		{"id": "syn_horde", "kind": "hostile", "title": "Test horde", "danger": 5, "actors": [["giant_rat", 9], ["slag_beetle", 3], ["no_such_template", 2]]},
		{"id": "syn_team", "kind": "hostile", "title": "Test team", "danger": 3, "actors": [["scavenger_loner", 3, "hostile"], ["combat_drone", 1]]}]
	for i in regions.size():
		cases.append([regions[i], synth[i % synth.size()], 1000 + i * 37])
	for i in maxi(20, encs.size()):
		if encs.is_empty(): break
		var e: Dictionary = DB.encounters[encs[i % encs.size()]].duplicate(true)
		e["id"] = encs[i % encs.size()]
		var reg: String = regions[(i * 5 + 3) % regions.size()]
		if e.get("region", "any") is Array and (e["region"] as Array).size() > 0: reg = e["region"][i % (e["region"] as Array).size()]
		cases.append([reg, e, 77 + i * 101])
	var biomes := {}
	var kinds := {}
	var regs := {}
	var total_actors := 0
	var missing := {}
	var t0 := Time.get_ticks_msec()
	for c in cases:
		var def: Dictionary = MapGen.wilderness(int(c[2]), String(c[0]), c[1])
		var tag := "%s/%s/%d" % [c[0], c[1].get("id", "?"), c[2]]
		_validate(tag, def, c[1])
		biomes[def.get("biome", "")] = true
		kinds[def.get("kind", "")] = true
		regs[c[0]] = true
		total_actors += (def.get("actors", []) as Array).size()
		for m in def.get("missing_actors", []): missing[m] = true
		if def.get("region", "") != c[0]: _fail(tag, "region not set")
		if (def.get("weather", []) as Array) != (DB.regions[c[0]].get("weather", []) as Array): _fail(tag, "weather is not the region's")
	print("generated %d maps in %d ms: %d regions, biomes %s, kinds %s, %d actors placed" % [cases.size(), Time.get_ticks_msec() - t0, regs.size(), biomes.keys(), kinds.keys(), total_actors])
	if not missing.is_empty(): print("note: actor templates not defined yet and therefore skipped: ", missing.keys())
	if cases.size() < 30: _fail("suite", "only %d maps" % cases.size())
	if regs.size() != regions.size(): _fail("suite", "not all regions covered")
	if biomes.size() < 10: _fail("suite", "only %d biomes seen" % biomes.size())
	# determinism
	var a := JSON.stringify(MapGen.wilderness(4242, "black_forest", synth[0]))
	var b := JSON.stringify(MapGen.wilderness(4242, "black_forest", synth[0]))
	var c2 := JSON.stringify(MapGen.wilderness(4243, "black_forest", synth[0]))
	if a != b: _fail("determinism", "same seed gave different maps")
	if a == c2: _fail("determinism", "different seeds gave the same map")
	# a real MapView
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 11 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var mid: String = MapGen.prepare(2197, "iron_basin", synth[2])
	var def: Dictionary = G.state["maps"][mid]["def"]
	if JSON.stringify(def) != JSON.stringify(MapGen.country(2197, "iron_basin", synth[2])): _fail("prepare", "prepare() and country() differ")
	if int(def["w"]) < 190 or int(def["h"]) < 190: _fail("prepare", "the map the player walks on is not wide")
	await gs.enter_map(mid)
	gs.close_window()
	var m: MapView = gs.map
	if m == null or m.player == null:
		_fail("mapview", "map did not load")
	else:
		var others := 0
		var merchant := false
		for act in m.actors:
			if act == m.player: continue
			others += 1
			if m.is_blocked(act.hex): _fail("mapview", "actor %s stands on a blocked hex" % act.id)
			if act.c.has("barter"): merchant = true
			if act.hostile_now and not String(act.id).begins_with("ola"): _fail("mapview", "caravan actor %s is hostile" % act.id)
		if others != (def["actors"] as Array).size() or others < 3: _fail("mapview", "%d actors on the map, %d in the definition" % [others, (def["actors"] as Array).size()])
		if not merchant: _fail("mapview", "no merchant actor")
		var sp: Array = def["spawns"]["default"]
		if m.player.hex != Vector2i(int(sp[0]), int(sp[1])): _fail("mapview", "player not on the spawn: %s" % m.player.hex)
		var first: Dictionary = def["actors"][0]
		var path := m.find_path(m.player.hex, Vector2i(int(first["x"]), int(first["y"])), m.player, 1)
		if path.is_empty(): _fail("mapview", "no path from the player to the caravan")
		var shut2: Dictionary = (def.get("border", {}) as Dictionary).get("closed", {})
		for ek in {"w": Vector2i(0, 20), "e": Vector2i(43, 20), "n": Vector2i(20, 0), "s": Vector2i(20, 43)}:
			if shut2.has(ek): continue                  # a closed edge is no way out
			var edge: Vector2i = {"w": Vector2i(0, 20), "e": Vector2i(43, 20), "n": Vector2i(20, 0), "s": Vector2i(20, 43)}[ek]
			if m.find_path(m.player.hex, m.free_hex_near(edge), m.player).is_empty(): _fail("mapview", "no path to edge %s" % edge)
		print("mapview: %d actors, path to caravan %d hexes, props %d, weather %s" % [others, path.size(), m.props.size(), m.weather])
		# a hostile map: the pack must be hostile in the engine
		var mid2: String = MapGen.prepare(31, "glass_heath", synth[0])
		var def2: Dictionary = G.state["maps"][mid2]["def"]
		await gs.enter_map(mid2)
		gs.close_window()
		m = gs.map
		var hostile := 0
		for act in m.actors:
			if act != m.player and act.hostile_now and not String(act.id).begins_with("ola"): hostile += 1
		if hostile != (def2["actors"] as Array).filter(func(q): return not String(q.get("id", "")).begins_with("ola")).size() or hostile < 4: _fail("mapview", "%d hostile actors, expected %d" % [hostile, (def2["actors"] as Array).size()])
		print("mapview: hostile pack of %d" % hostile)
		# a third one: the first wilderness map must be gone from the state, and a json round trip must not break the map
		var mid3: String = MapGen.prepare(32, "elbe_march", synth[1])
		G.state["maps"][mid3]["def"] = JSON.parse_string(JSON.stringify(G.state["maps"][mid3]["def"]))
		await gs.enter_map(mid3)
		gs.close_window()
		if G.state["maps"].has(mid): _fail("prepare", "stale wilderness map kept in the state")
		if gs.map.actors.size() != (G.state["maps"][mid3]["def"]["actors"] as Array).size() + 1: _fail("mapview", "actors after json round trip")
		# creatures whose sprite sheets may not be rendered yet must still load (invisible, but present and hostile)
		var mid4: String = MapGen.prepare(33, "berlin_hollows", synth[4])
		await gs.enter_map(mid4)
		gs.close_window()
		var beasts := 0
		for act in gs.map.actors:
			if act != gs.map.player and act.hostile_now and not String(act.id).begins_with("ola"): beasts += 1
		if beasts != 12: _fail("mapview", "%d of 12 rats and beetles on the map" % beasts)
		print("mapview: json round trip ok, horde of %d" % beasts)
	# every encounter script must parse and execute on the real script API (conditions and effects)
	var n_expr := 0
	for eid in encs:
		var e: Dictionary = DB.encounters[eid]
		var texts: Array = []
		if e.has("if"): texts.append(e["if"])
		texts.append_array(e.get("do", []))
		for tx in texts:
			G.player["hp"] = Rules.max_hp(G.player)
			var ex := Expression.new()
			if ex.parse(String(tx)) != OK:
				_fail(eid, "parse error in %s: %s" % [tx, ex.get_error_text()])
				continue
			ex.execute([], G, false)
			if ex.has_execute_failed(): _fail(eid, "execute error in %s: %s" % [tx, ex.get_error_text()])
			n_expr += 1
		for ae in e.get("actors", []):
			if not DB.actors.has(ae[0]): _fail(eid, "actor template %s is not defined" % ae[0])
		if e.get("region", "any") is Array:
			for r in e["region"]:
				if not DB.regions.has(r): _fail(eid, "unknown region %s" % r)
	if not encs.is_empty() and not G.state["world"]["known"].has("fallen_star"): _fail("enc_fallen_star", "did not discover fallen_star")
	print("encounters: %d, %d script expressions executed" % [encs.size(), n_expr])
	for tpl in DB.actors:
		if DB.actors[tpl].has("barter") and not DB.loot.has(DB.actors[tpl]["barter"].get("stock", "")): _fail(tpl, "barter stock table missing")
		if DB.actors[tpl].has("loot") and not DB.loot.has(DB.actors[tpl]["loot"]): _fail(tpl, "loot table missing")
	for f in fails: print("FAIL ", f)
	if fails.is_empty(): print("MAPGEN OK")
	else: print("MAPGEN FAILED (%d problems)" % fails.size())
	get_tree().quit()

func _shot() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = int(float(_arg("hour", "12")) * 60)
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var enc: Dictionary = DB.encounters.get(_arg("enc"), {"kind": "hostile", "title": "Wilderness", "actors": [["wild_dog", 3]]})
	var def: Dictionary = MapGen.wilderness(int(_arg("seed", "1")), _arg("region", "iron_basin"), enc)
	await gs.enter_map(MapGen.prepare(int(_arg("seed", "1")), _arg("region", "iron_basin"), enc))
	gs.close_window()
	var m: MapView = gs.map
	m.paused = true
	m.set_weather(_arg("weather", "clear"))
	var at := _arg("at", "focus")
	var p := Vector2i(int(def["focus"][0]), int(def["focus"][1]))
	if at.find(",") > 0: p = Vector2i(int(at.split(",")[0]), int(at.split(",")[1]))
	if at != "spawn":
		m.player.teleport(m.free_hex_near(p, 2))
		m._update_cutaway()
		m._center_cam(true)
	m.cam.zoom = Vector2.ONE * float(_arg("zoom", "0.6"))
	await get_tree().create_timer(float(_arg("wait", "1.6"))).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("shot"))
	print("SHOT ", _arg("shot"), " biome=", def["biome"], " actors=", (def["actors"] as Array).size(), " props=", (def["props"] as Array).size())
