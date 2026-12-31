extends Node
## Vegetation layer test (headless):  godot --headless --path . -- --test=t_flora
## Checks the sprite manifest (18 sets), determinism per map, the tile rules of the contract (floor listed in "on",
## never on walls, prop tiles or roofed zones), counts per Vegetation setting, the land beyond the map edge and that
## indoor maps get nothing, and every biome of data/biomes.json on a small map of its own.
## With a window (not headless) it has three more modes:
##   --perf=1 [--map=eisenheim --at=31,29 --frames=40]   frame time with vegetation off and full
##   --sway=1                                            proves that the wind moves the plants: two frames in a calm and two in a storm
##   --shots=forest,plains --out=/tmp/a02                a picture of the flora of each named biome on a test map
##   --views="eisenheim,31,29,12,clear,1.0;eisenheim,61,27,23,rain,1.0"   pictures of real maps: map,x,y,hour,weather,zoom
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=t_flora --perf=1
var main
var fails := 0

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _enter(map_id: String) -> MapView:
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map(map_id, "default")
	gs.close_window()
	return gs.map

func _signature(fl) -> Array:
	## [number of plants, hash over every plant of every tile of the map and of the land beyond its edge]
	var m: MapView = fl.map
	var n := 0
	var parts: Array = []
	for y in range(-fl.BORDER, m.h + fl.BORDER):
		for x in range(-fl.BORDER, m.w + fl.BORDER):
			for p in fl.plants_at(x, y):
				n += 1
				parts.append("%s %.3f %.3f %.3f %s" % [p["sprite"], p["x"], p["y"], p["scale"], p["flip"]])
	return [n, hash("|".join(parts))]

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var keep = G.settings.get("flora", 2)
	G.settings["flora"] = 2
	if _arg("perf", "0") == "1" or _arg("sway", "0") == "1" or _arg("shots") != "" or _arg("views") != "":
		if _arg("perf", "0") == "1": await _perf()
		if _arg("sway", "0") == "1": await _sway()
		if _arg("shots") != "": await _shots()
		if _arg("views") != "": await _views()
		G.settings["flora"] = keep
		get_tree().quit()
		return

	print("MANIFEST")
	var man: Dictionary = DB.manifests.get("flora", {})
	var names := ["grass_dry", "grass_lush", "grass_tall", "meadow_flowers", "weeds", "ferns", "reeds", "heather", "moss_tufts", "ash_scrub", "dead_grass",
		"crop_stubble", "mushrooms_small", "rubble_weeds", "salt_scrub", "ivy_ground", "sward_lush", "sward_dry"]
	var sets: Dictionary = man.get("sets", {})
	var sprites: Dictionary = man.get("sprites", {})
	var all_sets := true
	for s in names:
		if not sets.has(s) or (sets[s] as Array).size() < 6:
			all_sets = false
			print("    set ", s, " has ", (sets.get(s, []) as Array).size(), " variants")
		else:
			for pair in sets[s]:
				var e: Dictionary = sprites.get(pair[0], {})
				if not e.has("anchor") or not e.has("rect") or float(e.get("s", 0)) != 2.0 or float(e.get("h", 0)) <= 0.0:
					all_sets = false
					print("    sprite ", pair[0], " is incomplete")
				elif not FileAccess.file_exists("res://assets/flora/%s.png" % pair[0]):
					all_sets = false
					print("    sprite file missing: ", pair[0])
	ok(all_sets, "all 18 flora sets exist with at least 6 complete variants (%d sprites)" % sprites.size())
	ok(DB.tex("flora/atlas.png") != null, "the atlas texture loads")
	ok(FileAccess.file_exists("res://shaders/flora_sway.gdshader") and load("res://shaders/flora_sway.gdshader") is Shader, "the sway shader loads")
	var biomes_ok := true
	for bid in DB.biomes:
		if not (DB.biomes[bid] is Dictionary) or not DB.biomes[bid].has("flora"): continue
		for e in DB.biomes[bid]["flora"]:
			if not sets.has(String(e.get("set", ""))):
				biomes_ok = false
				print("    biome ", bid, " asks for the unknown set ", e.get("set"))
	ok(biomes_ok, "every set named in data/biomes.json exists")

	print("EISENHEIM")
	var m: MapView = await _enter("eisenheim")
	var fl = m.ext.get("flora")
	ok(fl != null and fl.active, "the flora extension is attached and active on an outdoor map")
	if fl == null or not fl.active:
		print("FLORA FAILED (%d)" % (fails + 1))
		get_tree().quit()
		return
	var sig_a: Array = _signature(fl)
	var tb := Time.get_ticks_usec()
	fl.build_all()
	var st: Dictionary = fl.stats()
	print("    stats ", st)
	print("    attach %.1f ms; building all %d chunks %.1f ms (%.2f ms per chunk; in play one chunk per frame)" % [st["attach_ms"], st["chunks"],
		(Time.get_ticks_usec() - tb) / 1000.0, (Time.get_ticks_usec() - tb) / 1000.0 / maxi(1, int(st["chunks"]))])
	ok(sig_a[0] >= 2000, "thousands of plants on the map and around it (%d)" % sig_a[0])
	ok(int(st["low"]) + int(st["tall"]) == sig_a[0], "the built chunks hold exactly the plants of plants_at (%d low + %d tall)" % [st["low"], st["tall"]])
	ok(int(st["tall"]) > 0 and int(st["low"]) > int(st["tall"]), "most plants are batched low cover, some are y-sorted")
	ok(int(st["objects"]) >= 10, "trees, bushes and rocks stand beyond the edge (%d)" % st["objects"])
	# tile rules
	var bad := 0
	var inside_n := 0
	var by_set := {}
	var on_of := {}
	for e in fl.biome.get("flora", []):
		if not on_of.has(e["set"]): on_of[e["set"]] = {}
		for ft in e["on"]: on_of[e["set"]][ft] = true
	var roofed := {}
	for z in m.zones:
		if String(z["def"].get("roof", "")) == "": continue
		var r: Rect2i = z["rect"]
		for yy in range(r.position.y, r.end.y):
			for xx in range(r.position.x, r.end.x): roofed[Vector2i(xx, yy)] = true
	var prop_tiles := {}
	for pid in m.props:
		for t in m.props[pid]["tiles"]: prop_tiles[t] = true
	var tall_low_mix := true
	for y in m.h:
		for x in m.w:
			var ps: Array = fl.plants_at(x, y)
			if ps.is_empty(): continue
			var t := Vector2i(x, y)
			var ft := String(m.floor_type[y * m.w + x])
			for p in ps:
				inside_n += 1
				by_set[p["set"]] = int(by_set.get(p["set"], 0)) + 1
				var why := ""
				if m.walls.has(t): why = "on a wall"
				elif prop_tiles.has(t): why = "on a prop tile"
				elif m.blocked[y * m.w + x] == 1: why = "on a blocked tile"
				elif roofed.has(t): why = "under a roof"
				elif not on_of.get(p["set"], {}).has(ft): why = "set %s on floor %s" % [p["set"], ft]
				elif int(floor(p["x"])) != x or int(floor(p["y"])) != y: why = "outside its tile"
				if float(p["h"]) >= 0.5 and not p["tall"]: tall_low_mix = false
				if why != "":
					bad += 1
					if bad <= 5: print("    plant at %d,%d %s" % [x, y, why])
	print("    inside the map: ", inside_n, " plants ", by_set)
	ok(bad == 0, "no plant breaks a tile rule (floor in 'on', no wall, no prop tile, no roofed zone)")
	ok(tall_low_mix, "every plant of 0.5 m or more is y-sorted")
	ok(inside_n >= 1000, "at least a thousand plants inside the map (%d)" % inside_n)
	ok(sig_a[0] > inside_n, "plants also grow beyond the map edge (%d)" % (sig_a[0] - inside_n))
	ok(m.blocked == m.blocked and m.find_path(Vector2i(56, 27), Vector2i(31, 56), m.player).size() > 0, "plants block nothing: the gate road is still walkable")
	# beyond the edge
	ok(fl.floor_at(-3, 10) != "" and fl.floor_at(m.w + 5, m.h + 5) != "" and fl.floor_at(-fl.BORDER - 1, 0) == "", "ground continues %d tiles past every edge" % fl.BORDER)
	ok(fl.floor_at(m.w, 27) == String(m.floor_type[27 * m.w + m.w - 1]) and fl.floor_at(m.w + 9, 27) == fl.floor_at(m.w, 27), "the east road runs on beyond the edge")
	m.stream.finish_ground()                    # a wide map makes its far ground later
	var far_ground := false                     # the ground beyond the edge is drawn by the map together with its own
	for ch in m._floor_root.get_children():
		if ch is MeshInstance2D and ch.mesh.get_aabb().position.y < -200.0: far_ground = true
	ok(fl.ring() == fl.BORDER and far_ground and fl._fog.mesh != null and fl._back != null, "border ground, haze and backdrop exist")
	ok(not m.inside(Vector2i(-1, 5)) and m.is_blocked(Vector2i(m.w, 5)), "the land beyond the edge is not walkable")

	print("SETTING")
	G.settings["flora"] = 1
	await get_tree().process_frame
	await get_tree().process_frame
	ok(fl.level == 1, "the layer follows G.settings['flora']")
	var sig_low: Array = _signature(fl)
	ok(sig_low[0] > 0 and sig_low[0] < int(sig_a[0] * 0.7), "low has clearly fewer plants (%d of %d)" % [sig_low[0], sig_a[0]])
	G.settings["flora"] = 0
	await get_tree().process_frame
	await get_tree().process_frame
	fl.build_all()
	ok(_signature(fl)[0] == 0 and int(fl.stats()["low"]) + int(fl.stats()["tall"]) == 0, "off: no plants")
	ok(far_ground and m._floor_root.get_child_count() > 0, "off: the ground beyond the edge stays (no black void)")
	G.settings["flora"] = 2
	await get_tree().process_frame
	await get_tree().process_frame
	ok(_signature(fl) == sig_a, "back to full: the same plants as before")

	print("DETERMINISM")
	var m2: MapView = await _enter("eisenheim")
	var fl2 = m2.ext.get("flora")
	var sig_b: Array = _signature(fl2)
	ok(sig_a == sig_b, "entering the map again grows the same plants (%d, hash %d)" % [sig_b[0], sig_b[1]])
	if DB.has_map("kreuzweg"):
		var m3: MapView = await _enter("kreuzweg")
		var sig_c: Array = _signature(m3.ext.get("flora"))
		ok(sig_c[0] > 500 and sig_c[1] != sig_a[1], "another map grows its own plants (%d)" % sig_c[0])

	print("BIOMES")
	for bid in DB.biomes:
		if not (DB.biomes[bid] is Dictionary) or not DB.biomes[bid].has("flora"): continue
		var mb: MapView = await _enter(_biome_map(bid))
		var flb = mb.ext.get("flora")
		flb.build_all()
		var sb: Dictionary = flb.stats()
		var used := {}
		var wrong := 0
		var on_b := {}
		for e in flb.biome.get("flora", []):
			if not on_b.has(e["set"]): on_b[e["set"]] = {}
			for ft in e["on"]: on_b[e["set"]][ft] = true
		for y in mb.h:
			for x in mb.w:
				for p in flb.plants_at(x, y):
					used[p["set"]] = true
					if not on_b.get(p["set"], {}).has(String(mb.floor_type[y * mb.w + x])) or mb.blocked[y * mb.w + x] == 1: wrong += 1
		var asked := {}
		for e in flb.biome.get("flora", []): asked[e["set"]] = true
		ok(flb.biome_id == bid and wrong == 0 and int(sb["low"]) + int(sb["tall"]) > 300 and used.size() >= mini(asked.size(), 2),
			"biome %s: %d low + %d tall plants, %d objects beyond the edge, sets %s" % [bid, sb["low"], sb["tall"], sb["objects"], used.keys()])

	print("INDOOR")
	if DB.has_map("e2_b1"):
		var m4: MapView = await _enter("e2_b1")
		var fl4 = m4.ext.get("flora")
		ok(fl4 != null and not fl4.active and fl4.plants_at(5, 5).is_empty() and fl4._low_root == null, "an indoor map gets no flora and no border")

	G.settings["flora"] = keep
	print("FLORA OK" if fails == 0 else "FLORA FAILED (%d)" % fails)
	get_tree().quit()

# ---------------------------------------------------------------- frame time (needs a window)
func _frames(n: int) -> float:
	## Average frame time in milliseconds over n drawn frames.
	for i in 20: await RenderingServer.frame_post_draw
	var t0 := Time.get_ticks_usec()
	for i in n: await RenderingServer.frame_post_draw
	return float(Time.get_ticks_usec() - t0) / 1000.0 / n

func _perf() -> void:
	var map_id := _arg("map", "eisenheim")
	var at := _arg("at", "31,29").split(",")
	G.state["time"] = 12 * 60
	G.settings["flora"] = 0
	var m: MapView = await _enter(map_id)
	m.paused = true
	m.player.teleport(m.free_hex_near(Vector2i(int(at[0]), int(at[1]))))
	m._update_cutaway()
	m._center_cam(true)
	m.set_weather("clear")
	var n := int(_arg("frames", "60"))
	var fl = m.ext.get("flora")
	var res := {}
	for lv in [0, 2, 0, 2]:
		G.settings["flora"] = lv
		await get_tree().process_frame
		await get_tree().process_frame
		var ms: float = await _frames(n)
		var st: Dictionary = fl.stats()
		print("PERF %s flora=%d  %.1f ms/frame  (%d low, %d tall, %d objects in %d built chunks, draw calls %d)" % [map_id, lv, ms, st["low"], st["tall"], st["objects"], st["built"],
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
		res[lv] = minf(float(res.get(lv, 1e9)), ms)
	print("PERF RESULT %s: vegetation off %.1f ms, full %.1f ms per frame" % [map_id, res[0], res[2]])

# ---------------------------------------------------------------- a small map per biome
func _biome_map(bid: String) -> String:
	## Puts a 30x30 outdoor test map of this biome into the game state (ground of the biome in noise patches, a wall,
	## a fence, a crate) and returns its id.
	var b: Dictionary = DB.biomes[bid]
	var letters := "abcdefghijklmnop"
	var key := {}
	var cum: Array = []
	var total := 0.0
	for g in b["ground"]:
		if cum.size() >= letters.length(): break
		key[letters[cum.size()]] = String(g[0])
		total += float(g[1])
		cum.append(total)
	var nz := FastNoiseLite.new()
	nz.seed = int(bid.hash()) & 0xffff
	nz.frequency = 0.08
	var rows: Array = []
	var wrows: Array = []
	for y in 30:
		var row := ""
		var wrow := ""
		for x in 30:
			var v := clampf((nz.get_noise_2d(x, y) + 0.75) / 1.5, 0.0, 0.999) * total
			var i := 0
			while i < cum.size() - 1 and v > float(cum[i]): i += 1
			row += letters[i]
			wrow += "B" if (y == 9 and x >= 11 and x <= 17) or (x == 11 and y >= 9 and y <= 12) else "."
		rows.append(row)
		wrows.append(wrow)
	var props: Array = [{"prop": "crate", "x": 20, "y": 14}]
	for i in 6: props.append({"prop": "fence_wood", "x": 6 + i, "y": 20})
	var id := "t_flora_" + bid
	G.state["maps"][id] = {"def": {"id": id, "name": "Flora test: " + String(b.get("name", bid)), "w": 30, "h": 30, "outdoor": true, "biome": bid, "region": "iron_basin",
		"floor_key": key, "floor": rows, "wall_key": {"B": "brick"}, "walls": wrows, "zones": [], "props": props, "actors": [], "exits": [],
		"spawns": {"default": [15, 16]}}}
	return id

# ---------------------------------------------------------------- pictures and wind (need a window)
func _grab() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _changed(a: Image, b: Image, save := "") -> int:
	## Number of pixels (every second one is looked at) that differ clearly between two frames.
	var n := 0
	var out: Image = null
	if save != "": out = Image.create(a.get_width() / 2, a.get_height() / 2, false, Image.FORMAT_RGB8)
	for y in range(0, a.get_height() - 1, 2):
		for x in range(0, a.get_width() - 1, 2):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var d := absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			if d > 0.08: n += 1
			if out != null: out.set_pixel(x / 2, y / 2, Color(minf(1.0, d * 4.0), ca.g * 0.5, ca.b * 0.5))
	if out != null: out.save_png(save)
	return n

func _sway() -> void:
	var dir := _arg("out", "/tmp/a02")
	G.state["time"] = 12 * 60
	var m: MapView = await _enter("eisenheim")
	m.paused = true
	m.player.teleport(m.free_hex_near(Vector2i(61, 27)))
	m._update_cutaway()
	m._center_cam(true)
	m.set_weather("clear")
	m._grade.visible = false                    # the film grain changes every frame
	for L in m.lights: L["flicker"] = 0.0
	var fl = m.ext.get("flora")
	for a in m.actors: a.set_process(false)     # nobody breathes while we compare frames
	var res := {}
	for wv in [0.0, 2.2]:
		fl.set_wind(wv)
		fl._wind = wv
		fl._mat_low.set_shader_parameter("wind", wv)
		fl._mat_tall.set_shader_parameter("wind", wv)
		for i in 6: await RenderingServer.frame_post_draw
		var a: Image = await _grab()
		await get_tree().create_timer(0.5).timeout
		var b: Image = await _grab()
		res[wv] = _changed(a, b, "%s/sway_diff_%d.png" % [dir, int(wv * 10)])
		if wv > 0.0:
			a.save_png(dir + "/sway_a.png")
			b.save_png(dir + "/sway_b.png")
	print("SWAY changed pixels between two frames half a second apart: no wind %d, storm %d (of %d looked at)" % [res[0.0], res[2.2], 800 * 450])
	print("SWAY PASSED" if res[2.2] > res[0.0] * 5 + 2000 else "SWAY FAILED")

func _shots() -> void:
	var dir := _arg("out", "/tmp/a02")
	G.state["time"] = int(float(_arg("hour", "12")) * 60.0)
	for bid in _arg("shots").split(","):
		if not DB.biomes.has(bid): continue
		var m: MapView = await _enter(_biome_map(bid))
		m.paused = true
		m.set_weather(_arg("weather", "clear"))
		if _arg("at") != "":
			var p := _arg("at").split(",")
			m.player.teleport(m.free_hex_near(Vector2i(int(p[0]), int(p[1]))))
			m._center_cam(true)
		if _arg("zoom") != "": m.cam.zoom = Vector2.ONE * float(_arg("zoom"))
		# no GPU on the build machine: draw nothing while the chunks are built, then a few real frames for the picture
		RenderingServer.render_loop_enabled = false
		await get_tree().create_timer(0.8).timeout
		RenderingServer.render_loop_enabled = true
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/biome_%s.png" % [dir, bid])
		print("SHOT %s/biome_%s.png  %s" % [dir, bid, m.ext["flora"].stats()])

func _views() -> void:
	var dir := _arg("out", "/tmp/a02")
	var i := 0
	for v in _arg("views").split(";"):
		var a := v.split(",")
		if a.size() < 6: continue
		i += 1
		G.state["time"] = int(float(a[3]) * 60.0)
		var m: MapView = await _enter(a[0])
		m.paused = true
		m.player.teleport(m.free_hex_near(Vector2i(int(a[1]), int(a[2]))))
		m._update_cutaway()
		m._center_cam(true)
		m.set_weather(a[4])
		m.cam.zoom = Vector2.ONE * float(a[5])
		RenderingServer.render_loop_enabled = false
		await get_tree().create_timer(1.2).timeout
		RenderingServer.render_loop_enabled = true
		for k in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/view_%d.png" % [dir, i])
		print("SHOT %s/view_%d.png  %s  %s" % [dir, i, v, m.ext["flora"].stats()])
