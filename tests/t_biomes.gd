extends Node
## Biome test (A15):  timeout 300 ~/tools/godot --headless --path . -- --test=t_biomes      prints BIOMES OK
## Checks data/biomes.json, the props and floors it names, the generator's use of the biomes, and the ambient extension
## on real maps (tint, haze, particles by day and night, snow, every weather, tree fading).
## Screenshots of generated biome maps (needs a display); one game start can take several pictures:
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
##       --test=t_biomes --shot=/tmp/a15/%s.png --biome=forest,swamp [--name=a,b] [--seed=3,2] [--hour=12,22] [--weather=clear]
##       [--zoom=1,2] [--at=x,y|focus|spawn] [--region=black_forest] [--hud=0]      (lists: the last entry repeats)
var main
const MapGen = preload("res://scripts/systems/mapgen.gd")
const Ambient = preload("res://scripts/world/ext/ambient.gd")
const IDS := ["wasteland", "coast", "heath", "ruins", "swamp", "plains", "forest", "deadzone", "mountains", "orchard", "overgrown", "snowfield"]
const GREEN := ["coast", "swamp", "plains", "forest", "orchard", "overgrown"]
const BLEAK := ["wasteland", "deadzone", "heath", "ruins"]
const GREEN_FLOORS := ["grass_lush", "meadow", "forest_floor", "moss", "orchard_grass", "swamp_mud", "leaf_litter", "asphalt_overgrown", "farmland", "sand_wet"]
const LUSH_FLOORS := ["grass_lush", "meadow", "moss", "orchard_grass", "forest_floor", "asphalt_overgrown"]
const FLORA_SETS := ["grass_dry", "grass_lush", "grass_tall", "meadow_flowers", "weeds", "ferns", "reeds", "heather", "moss_tufts", "ash_scrub", "dead_grass",
	"crop_stubble", "mushrooms_small", "rubble_weeds", "salt_scrub", "ivy_ground", "sward_lush", "sward_dry"]
const WEATHER := ["clear", "overcast", "rain", "storm", "fog", "ash", "radstorm", "sandstorm", "snow"]
const FIXED := ["tree_pine", "tree_birch", "tree_acacia", "tree_joshua", "tree_dead_conifer", "tree_dead_gnarled", "tree_dead_forked", "tree_dead_broken",
	"bush_sloe", "bush_rosehip", "bush_thornfruit", "bush_dead_thorn", "bush_desert_tree",
	"sign_motel", "sign_gas", "sign_trade", "sign_clinic", "sign_stop", "sign_radiation", "sign_road_closed", "sign_shelter", "w_vending", "w_terminal", "w_gas_pump"]
const NEW_FLOORS := ["grass_lush", "meadow", "forest_floor", "moss", "swamp_mud", "sand_wet", "salt_flat", "heather_ground", "glass_ground", "alpine_rock", "snow",
	"orchard_grass", "farmland", "asphalt_overgrown", "leaf_litter"]
var fails := 0

func ok(cond: bool, what: String) -> void:
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _enc(biome: String) -> Dictionary:
	return {"id": "syn_" + biome, "kind": "event", "title": "Test " + biome, "danger": 1, "actors": [], "biome": biome}

func _ready() -> void:
	await get_tree().process_frame
	if _arg("shot") != "":
		await _shot()
		get_tree().quit()
		return
	print("DATA")
	_data()
	print("GENERATOR")
	_generator()
	print("MAP")
	await _map()
	print("BIOMES OK" if fails == 0 else "BIOMES FAILED (%d)" % fails)
	get_tree().quit()

# ---------------------------------------------------------------- data
func _data() -> void:
	var man: Dictionary = DB.manifests["props"]
	for f in NEW_FLOORS:
		var t := DB.tex("floors/%s.png" % f)
		ok(t != null and t.get_width() >= 1024, "floor %s is at least a 1024 px texture" % f)
		ok(MapView.FLOOR_ORDER.has(f), "floor %s is drawn by MapView" % f)
	var bad_fixed: Array = []
	for pid in FIXED:
		var me: Dictionary = man.get(pid, {})
		var t: Texture2D = DB.tex("props/%s.png" % pid) if not me.is_empty() else null
		if me.is_empty() or t == null or int(me.get("s", 1)) != 2 or me.get("size", []) != [1.0, 1.0] or not DB.props.has(pid): bad_fixed.append(pid); continue
		var a: Array = me["anchor"]
		if float(a[0]) < 0 or float(a[1]) < 0 or float(a[0]) * 2 > t.get_width() or float(a[1]) * 2 > t.get_height(): bad_fixed.append(pid + " (anchor)")
		var hpx := float(a[1]) / 58.79                         # the anchor lies at the base: the picture above it is about the stated height
		if absf(hpx - float(me["height"])) > 0.45: bad_fixed.append("%s (height %.1f, picture %.1f)" % [pid, float(me["height"]), hpx])
	ok(bad_fixed.is_empty(), "the 24 fixed props exist at s 2 on 1x1 with anchor, height and defaults %s" % [bad_fixed])
	for pid in ["tree_pine", "tree_birch", "tree_dead_forked", "bush_sloe"]:
		ok(DB.props.get(pid, {}).get("see_through", false) and not DB.props.get(pid, {}).has("look"), "%s blocks the tile, not the view, and is not a click target" % pid)
	var doms := {}
	for id in IDS:
		var b: Dictionary = DB.biomes.get(id, {})
		ok(not b.is_empty(), "biome %s exists" % id)
		if b.is_empty(): continue
		var floors: Array = []
		var problems: Array = []
		for g in b.get("ground", []):
			floors.append(g[0])
			if DB.tex("floors/%s.png" % g[0]) == null: problems.append("no texture for " + String(g[0]))
		for k in ["path", "water"]:
			if b.has(k):
				floors.append(b[k])
				if DB.tex("floors/%s.png" % b[k]) == null: problems.append("no texture for " + String(b[k]))
		if floors.size() < 3: problems.append("fewer than three floors")
		floors.append_array(b.get("beach", []))      # what its beaches lay besides (shore.gd)
		doms[b["ground"][0][0]] = id
		for fl in b.get("flora", []):
			if not FLORA_SETS.has(fl.get("set", "")): problems.append("unknown flora set " + String(fl.get("set", "")))
			if float(fl.get("density", -1)) < 0.0 or float(fl.get("density", -1)) > 1.0: problems.append("flora density")
			for f in fl.get("on", []):
				if not floors.has(f): problems.append("flora %s on %s, which this biome never lays" % [fl.get("set", ""), f])
		for w in b.get("weather", []):
			if not WEATHER.has(w): problems.append("unknown weather " + String(w))
		if (b.get("weather", []) as Array).is_empty(): problems.append("no weather")
		if not String(b.get("tint", "")).is_valid_html_color(): problems.append("tint")
		if float(b.get("fog", -1)) < 0.0 or float(b.get("fog", -1)) > 1.0: problems.append("fog")
		if float(b.get("tree_density", -1)) < 0.0 or float(b.get("tree_density", -1)) > 0.2: problems.append("tree_density")
		for k in ["trees", "bushes", "rocks"]:
			var have := 0
			for e in b.get(k, []):
				if man.has(e[0]) and DB.tex("props/%s.png" % e[0]) != null: have += 1
			if have == 0: problems.append("none of the %s exist" % k)
			elif have < (b.get(k, []) as Array).size(): print("       note: %s %s: %d of %d props exist" % [id, k, have, (b.get(k, []) as Array).size()])
		for k in ["name", "amb", "particles"]:
			if String(b.get(k, "")) == "": problems.append("no " + k)
		ok(problems.is_empty(), "biome %s is complete %s" % [id, problems])
	ok(doms.size() == IDS.size(), "every biome has its own dominant ground (%d different)" % doms.size())
	for r in DB.regions:
		if String(r).begins_with("_"): continue
		ok(DB.biomes.has(DB.regions[r].get("biome", "")), "region %s has a known biome (%s)" % [r, DB.regions[r].get("biome", "")])

# ---------------------------------------------------------------- generator
func _share(def: Dictionary, floors: Array) -> float:
	var fk: Dictionary = def["floor_key"]
	var n := 0
	for row in def["floor"]:
		for ch in String(row):
			if floors.has(fk.get(ch, "")): n += 1
	return float(n) / float(int(def["w"]) * int(def["h"]))

func _count(def: Dictionary, prefix: String) -> int:
	var n := 0
	for pd in def["props"]:
		if String(pd["prop"]).begins_with(prefix): n += 1
	return n

func _generator() -> void:
	var tree_n := {}
	for id in IDS:
		var b: Dictionary = DB.biomes[id]
		var allowed: Array = [b.get("path", ""), b.get("water", ""), MapGen.BIOMES.get(id, {}).get("track", "")]
		for g in b["ground"]: allowed.append(g[0])
		var bare := 0
		var bad_floor := ""
		var green := 0.0
		var lush := 0.0
		var trees := 0
		var bushes := 0
		var overlap := false
		var blocked_spawn := false
		for sd in [11, 222, 3333]:
			if not MapGen._build(sd, "iron_basin", _enc(id), false).get("ok", false): bare += 1
			var def: Dictionary = MapGen.wilderness(sd, "iron_basin", _enc(id))
			for k in def["floor_key"]:
				var used := false
				for row in def["floor"]:
					if String(row).contains(k): used = true; break
				# a map edge closed by water has a shore, whatever the biome (scripts/systems/borders.gd)
				var shore: bool = def["floor_key"][k] == "water" and (def.get("border", {}).get("closed", {}) as Dictionary).values().has("water")
				if used and not allowed.has(def["floor_key"][k]) and not shore: bad_floor = def["floor_key"][k]
			green += _share(def, GREEN_FLOORS) / 3.0
			lush += _share(def, LUSH_FLOORS) / 3.0
			trees += _count(def, "tree_")
			bushes += _count(def, "bush_") + _count(def, "reed_")
			# the rock of a closed edge stands in tiers behind each other outside the map and its panels overlap by design;
			# inside the map nothing else may stand where a border piece stands
			var taken := {}
			var rock := {}
			for pd in def["props"]:
				if not pd.get("border", false): continue
				var s := MapGen.prop_size(pd["prop"], int(pd.get("r", 0)))
				for dy in s.y:
					for dx in s.x: rock[Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)] = true
			for pd in def["props"]:
				if pd.get("border", false): continue
				var s := MapGen.prop_size(pd["prop"], int(pd.get("r", 0)))
				for dy in s.y:
					for dx in s.x:
						var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
						if taken.has(t) or rock.has(t): overlap = true
						taken[t] = true
			var sp: Array = def["spawns"]["default"]
			for pd in def["props"]:
				if pd.get("solid", not pd.get("flat", false)) and Vector2i(int(pd["x"]), int(pd["y"])) == Vector2i(int(sp[0]), int(sp[1])): blocked_spawn = true
			if def["biome"] != id: bad_floor = "biome key " + String(def["biome"])
		tree_n[id] = trees / 3
		ok(bad_floor == "", "%s: only its own floors are laid %s" % [id, bad_floor])
		ok(bare == 0, "%s: three maps built without the bare fallback" % id)
		ok(not overlap and not blocked_spawn, "%s: no overlapping props, spawn free" % id)
		ok(trees > 0 and bushes > 0, "%s: trees %d and bushes %d per map" % [id, trees / 3, bushes / 3])
		if GREEN.has(id): ok(green > 0.6 and lush > 0.18, "%s is green: %d%% green ground, %d%% lush" % [id, int(green * 100), int(lush * 100)])
		if BLEAK.has(id): ok(lush < 0.08, "%s is bleak: %d%% lush ground" % [id, int(lush * 100)])
		if BLEAK.has(id):
			var green_trees := 0
			var defb: Dictionary = MapGen.wilderness(11, "iron_basin", _enc(id))
			for pd in defb["props"]:
				if String(pd["prop"]).begins_with("tree_") and (String(pd["prop"]).ends_with("_green") or ["tree_oak", "tree_beech", "tree_spruce", "tree_willow", "tree_apple"].has(pd["prop"])): green_trees += 1
			ok(green_trees == 0, "%s has no lush trees" % id)
	ok(tree_n["forest"] > tree_n["plains"] * 3 and tree_n["forest"] > tree_n["wasteland"] * 3, "the forest is the densest (%s)" % [tree_n])
	# a region decides through its biome; the region's own ground still overrides (the Ash Plains)
	var f: Dictionary = MapGen.wilderness(5, "black_forest", {"kind": "event", "title": "t", "actors": []})
	ok(f["biome"] == "forest" and _share(f, ["forest_floor", "moss", "leaf_litter", "grass_lush"]) > 0.7 and _count(f, "tree_") > 45, "the Black Forest is forest: %d trees" % _count(f, "tree_"))
	ok(f["weather"] == DB.regions["black_forest"]["weather"], "a region map keeps the region's weather")
	var ap: Dictionary = MapGen.wilderness(5, "ash_plains", {"kind": "event", "title": "t", "actors": []})
	ok(_share(ap, ["ash"]) > 0.3 and _share(ap, LUSH_FLOORS) < 0.05, "the Ash Plains stay ashen (%d%% ash)" % int(_share(ap, ["ash"]) * 100))
	var ap_green := 0
	for p in ap["props"]:
		var s := String(p["prop"])
		if s.begins_with("tree_") and not (s.contains("dead") or s.contains("sick")): ap_green += 1
	ok(ap_green == 0 and MapGen.biome_data("ash_plains").get("particles", "") == "ash", "no green tree stands in the Ash Plains, and ash drifts there")
	var og: Dictionary = MapGen.wilderness(5, "iron_basin", _enc("overgrown"))
	ok(og["weather"] == DB.biomes["overgrown"]["weather"], "a map with its own biome gets that biome's weather")
	var wrecks_off_road := 0
	for sd in [1, 2, 3, 4, 5, 6]:
		var d: Dictionary = MapGen.wilderness(sd, "berlin_hollows", {"kind": "hostile", "title": "t", "actors": []})
		var fk: Dictionary = d["floor_key"]
		for pd in d["props"]:
			if not String(pd["prop"]).begins_with("w_wreck"): continue
			var near := false
			var s := MapGen.prop_size(pd["prop"], int(pd.get("r", 0)))
			for y in range(int(pd["y"]) - 4, int(pd["y"]) + s.y + 4):
				for x in range(int(pd["x"]) - 4, int(pd["x"]) + s.x + 4):
					if x >= 0 and y >= 0 and x < 44 and y < 44 and fk[d["floor"][y][x]] == "asphalt": near = true
			if not near: wrecks_off_road += 1
	ok(wrecks_off_road == 0, "wrecks stand beside the road")
	var a := JSON.stringify(MapGen.wilderness(77, "red_orchard", {"kind": "event", "title": "t", "actors": []}))
	var b2 := JSON.stringify(MapGen.wilderness(77, "red_orchard", {"kind": "event", "title": "t", "actors": []}))
	ok(a == b2, "the same seed gives the same map")
	var t0 := Time.get_ticks_msec()
	for i in 10: MapGen.wilderness(900 + i, "black_forest", {"kind": "event", "title": "t", "actors": []})
	print("       10 forest maps in %d ms" % (Time.get_ticks_msec() - t0))

# ---------------------------------------------------------------- a real map
func _enter(gs: GameScreen, biome: String, sd: int, hour: float) -> MapView:
	G.state["time"] = int(hour * 60)
	var mid: String = MapGen.prepare(sd, "iron_basin", _enc(biome))
	await gs.enter_map(mid)
	gs.close_window()
	return gs.map

func _particle_nodes(amb) -> int:
	var n := 0
	for c in amb._nodes:
		if is_instance_valid(c) and not c.is_queued_for_deletion(): n += 1
	return n

func _map() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var m: MapView = await _enter(gs, "plains", 21, 12.0)
	ok(m != null and m.ext.has("ambient"), "the ambient extension is attached")
	if m == null or not m.ext.has("ambient"): return
	var amb = m.ext["ambient"]
	ok(amb.biome_id == "plains" and Ambient.biome_of(m.def) == "plains", "it knows the biome of the map")
	m.set_weather("clear")
	var clock: int = G.state["time"]
	G.state["time"] = int(clock / 1440) * 1440 + 13 * 60
	m._update_ambient(true)
	var noon: float = m._modulate.color.get_luminance()
	G.state["time"] = int(clock / 1440) * 1440 + 8 * 60      # (full daylight, and not yet the brighter hours around noon)
	m._update_ambient(true)
	var base := Color(0.93, 0.9, 0.84)
	ok(noon > m._modulate.color.get_luminance() * 1.1, "noon is brighter than the morning")
	ok(m._modulate.color.is_equal_approx(amb.grade(base)) and not m._modulate.color.is_equal_approx(base), "daylight carries the biome tint %s" % m._modulate.color.to_html(false))
	G.state["time"] = clock
	m._update_ambient(true)
	amb._refresh()
	ok(_particle_nodes(amb) == 1, "pollen drifts over the plains at noon")
	var seen := {}
	for w in WEATHER:
		m.set_weather(w)
		amb._refresh()
		await get_tree().process_frame
		seen[w] = [m.ext["sky"].fall_level() + m.ext["sky"].veil_level(), _particle_nodes(amb)]
	ok(seen["rain"][0] > 0 and seen["rain"][1] == 0 and seen["fog"][0] > 0 and seen["clear"][0] == 0, "every weather still draws; rain washes the pollen out %s" % [seen])
	# night: fireflies, darker haze, light falls back
	G.state["time"] = 23 * 60
	m.set_weather("clear")
	amb._refresh()
	await get_tree().process_frame
	ok(amb._world_nodes.size() == 1 and _particle_nodes(amb) == 0, "fireflies at night, no pollen")
	ok(m._modulate.color.get_luminance() < 0.35, "the night is dark (%s)" % m._modulate.color.to_html(false))
	G.state["time"] = 6 * 60
	m._update_ambient()
	var dawn: Color = m._modulate.color
	G.state["time"] = 12 * 60
	m._update_ambient()
	ok(dawn.get_luminance() < m._modulate.color.get_luminance(), "day and night cycle: dawn is darker than noon")
	# the tints differ between biomes
	var tints := {}
	for id in IDS: tints[String(DB.biomes[id]["tint"]).to_lower()] = true
	ok(tints.size() == IDS.size(), "every biome has its own tint")
	# mountains: rain falls as snow
	m = await _enter(gs, "mountains", 22, 12.0)
	amb = m.ext["ambient"]
	m.set_weather("rain")
	await get_tree().process_frame
	ok(amb.biome_id == "mountains" and m.weather == "snow" and m.ext["sky"].fall_level() > 0.0, "in the mountains rain falls as snow")
	m.set_weather("clear")
	amb._refresh()
	ok(_particle_nodes(amb) == 1, "light snow drifts in clear weather")
	# swamp: standing haze
	m = await _enter(gs, "swamp", 23, 12.0)
	amb = m.ext["ambient"]
	m.set_weather("overcast")
	m._update_ambient()
	ok(amb._veil.color.a > 0.08, "the swamp has a standing haze (alpha %.2f)" % amb._veil.color.a)
	var hazy: float = amb._veil.color.a
	m = await _enter(gs, "forest", 24, 12.0)
	amb = m.ext["ambient"]
	m.set_weather("clear")
	m._update_ambient()
	ok(amb._veil.color.a < hazy and amb._veil.color.a > 0.0, "the forest less so (alpha %.2f)" % amb._veil.color.a)
	# a tree in front of the player fades, and comes back when he walks away
	ok(amb._tall.size() > 30, "%d tall plants are watched in the forest" % amb._tall.size())
	var tree = null
	var spot := Vector2i(-1, -1)
	for e in amb._tall:
		var d: Dictionary = e["p"]["def"]
		if not String(d["prop"]).begins_with("tree_"): continue
		var t := Vector2i(int(d["x"]) - 1, int(d["y"]) - 1)             # one tile behind the trunk
		if m.inside(t) and not m.is_blocked(t) and m.actor_at(t) == null:
			tree = e; spot = t; break
	ok(tree != null, "found a tree with a free tile behind it")
	if tree != null:
		m.player.teleport(spot)
		for i in 50: await get_tree().process_frame
		var hidden: float = tree["p"]["node"].modulate.a
		var far := m.free_hex_near(Vector2i(int(m.def["spawns"]["default"][0]), int(m.def["spawns"]["default"][1])))
		m.player.teleport(far)
		for i in 70: await get_tree().process_frame
		ok(hidden < 0.6 and tree["p"]["node"].modulate.a > 0.9, "the tree fades to %.2f while he stands behind it and returns to %.2f" % [hidden, tree["p"]["node"].modulate.a])
	# an indoor map gets nothing
	var indoor := "e2_b1" if DB.has_map("e2_b1") else ""
	if indoor != "":
		await gs.enter_map(indoor)
		gs.close_window()
		var ia = gs.map.ext.get("ambient")
		ok(ia != null and ia.biome.is_empty() and ia._layer == null, "an indoor map has no biome ambience")
	# a hand-made outdoor map takes the biome of its region
	if DB.has_map("eisenheim"):
		await gs.enter_map("eisenheim")
		gs.close_window()
		var ea = gs.map.ext.get("ambient")
		ok(ea != null and ea.biome_id == Ambient.biome_of(gs.map.def) and ea.biome_id != "", "Eisenheim has the biome of its region (%s)" % ea.biome_id)
		for w in WEATHER:
			gs.map.set_weather(w)
			await get_tree().process_frame
		ok(true, "every weather on Eisenheim without an error")

# ---------------------------------------------------------------- screenshot
func _pick_arg(name: String, i: int, default: String) -> String:
	## Comma lists: the i-th entry, or the last one when the list is shorter.
	var parts := _arg(name, default).split(";") if name == "at" else _arg(name, default).split(",")
	return parts[mini(i, parts.size() - 1)]

func _shot() -> void:
	## One run can take several pictures: --biome=forest,swamp --shot=/tmp/a15/shots/%s.png (seed, hour, weather, zoom
	## may be lists too; --at takes x,y pairs separated by ';'). Starting the game is the expensive part, not the picture.
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var biomes := _arg("biome", "forest").split(",")
	var names := _arg("name", "").split(",")
	for i in biomes.size():
		G.state["time"] = int(float(_pick_arg("hour", i, "12")) * 60)
		var enc := _enc(biomes[i])
		var region := _arg("region", "iron_basin")
		if _arg("region") != "": enc.erase("biome")
		var mid: String = MapGen.prepare(int(_pick_arg("seed", i, "1")), region, enc)
		var def: Dictionary = G.state["maps"][mid]["def"]
		RenderingServer.render_loop_enabled = true
		await gs.enter_map(mid)
		gs.close_window()
		var m: MapView = gs.map
		m.paused = true
		m.set_weather(_pick_arg("weather", i, "clear"))
		var at := _pick_arg("at", i, "focus")
		var p := Vector2i(int(def["focus"][0]), int(def["focus"][1]))
		if at.find(",") > 0: p = Vector2i(int(at.split(",")[0]), int(at.split(",")[1]))
		if at != "spawn":
			m.player.teleport(m.free_hex_near(p, 0))
			m._update_cutaway()
			m._center_cam(true)
		m.cam.zoom = Vector2.ONE * float(_pick_arg("zoom", i, "1.0"))
		if _arg("hud", "1") == "0": gs.hud.visible = false
		# No GPU on the build machine: draw nothing while waiting, then a few real frames for the picture (as tests/shot.gd does).
		# The wait is a real-time timer, so no --fixed-fps is needed; remove this switch if the game ever gets GPU particles.
		RenderingServer.render_loop_enabled = false
		await get_tree().create_timer(float(_arg("wait", "1.6"))).timeout
		RenderingServer.render_loop_enabled = true
		for k in 4: await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := _arg("shot")
		if path.find("%s") >= 0: path = path % (names[i] if i < names.size() and names[i] != "" else biomes[i])
		img.save_png(path)
		print("SHOT ", path, " biome=", def["biome"], " props=", (def["props"] as Array).size(), " trees=", _count(def, "tree_"), " bushes=", _count(def, "bush_"))
