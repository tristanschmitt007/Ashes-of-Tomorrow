extends Node
## Performance measurements and budgets (A39). docs/PERFORMANCE.md explains the numbers.
##   TEST_TIMEOUT=400 tools/run_tests.sh t_perf                      quick run with budgets, prints PERF OK
##   timeout 600 ~/tools/godot --headless --path . -- --test=t_perf --perf=<mode> [--out=/tmp/a39/x.json]
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=t_perf --perf=frame
## Modes (several with commas):
##   quick   what the test suite runs: texture cache rules, three map entries, path and AI timings, save, a short leak run
##   maps    time to enter every hand-made map, generated places and dungeon levels (cold and warm), texture bytes per map
##   frame   needs a real renderer: frame time, draw calls, objects, video memory per map, and what each layer costs
##   ai      A* and AI turn times with 20 actors
##   save    save and load time and save size after visiting 40 generated places
##   leak    memory, objects and nodes over 30 map changes
##   same    needs a renderer: proves that a change which should not show changes no pixel of a still frame
##   bc7     needs a renderer: one still frame with the sheets as imported and with their lossless .ctex (--png=<prefix>)
##   shot    needs a renderer: a still picture with the settings of the command line (--map --at=x,y --hour --zoom --weather --png=file)
## Options: --maps=a,b,c (map ids, or site:<location id>[:<level>]), --reps=n, --frames=n, --label=text, --out=file.json,
##   --tq=0|1 (texture detail half | full), --lights=0|1, --particles=0|1|2, --flora=0|1|2 (settings for this run),
##   --old=1 (texture cache as before A39: main thread only, nothing freed), --dbg=1.
## Timings on the build machine are noisy (4 shared cores, software renderer): every timing is a median of repeats.
var Sites = null                  # scripts/systems/sites.gd, loaded in _ready (a preload would stop this whole test when that script is being edited)
const CHAR := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]}
const HAND := ["eisenheim", "kreuzweg", "rustpit", "bonefield", "roadhouse", "seebad_luna", "e2_b1", "e2_b2", "e2_b3", "roadhouse_under", "kladivo_works", "hollow_court", "mutterschacht", "fallen_star"]

var main
var gs: GameScreen
var res := {}
var fails: Array = []
var checks := 0
var headless := true

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if cond: print("  ok    ", what)
	else:
		fails.append(what)
		print("  FAIL  ", what)
	return cond

func _frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func _median(a: Array) -> float:
	if a.is_empty(): return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[b.size() / 2])

func _ms(t0: int) -> float:
	return float(Time.get_ticks_usec() - t0) / 1000.0

func _mb(bytes) -> float:
	return snappedf(float(bytes) / 1048576.0, 0.1)

# ---------------------------------------------------------------- helpers
func _new_game(hour := 12.0) -> void:
	G.reset()
	G.state["player"] = G.new_player(CHAR)
	G.state["time"] = int(hour * 60)
	G.state["weather"] = "clear"
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs

func _resolve(spec: String) -> Dictionary:
	## "eisenheim" | "site:<location id>" | "site:<location id>:<level>" -> {id, gen_ms}
	if not spec.begins_with("site:"): return {"id": spec, "gen_ms": 0.0}
	if Sites == null: return {"id": "", "gen_ms": 0.0}
	var parts := spec.split(":")
	var t0 := Time.get_ticks_usec()
	var mid := String(Sites.prepare(parts[1]))
	if parts.size() > 2 and mid != "" and Sites.hand_map(parts[1]) == "":
		for i in range(1, int(parts[2]) + 1):
			var l := String(Sites.ensure_level(parts[1], i))
			if l != "": mid = l
	return {"id": mid, "gen_ms": _ms(t0)}

func _enter(map_id: String, spawn := "default") -> float:
	## Wall time of GameScreen.enter_map. With a real renderer nothing is drawn meanwhile (a software frame takes
	## hundreds of milliseconds and would hide what the game itself needs).
	var rl := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = false
	var t0 := Time.get_ticks_usec()
	await gs.enter_map(map_id, spawn)
	var ms := _ms(t0)
	RenderingServer.render_loop_enabled = rl
	gs.close_window()
	return ms

func _pose_bytes(unused_only := false) -> int:
	## Bytes of the sheets with the extra poses of figures (chars/<figure>_x, _y, _z, _w) and of their depth sheets in the texture cache; a figure
	## loads such a sheet when it first shows one of its poses.
	var n := 0
	for path in DB._tex_info:
		var ps := String(path)
		if not (ps.contains("chars/") and (ps.ends_with("_x.png") or ps.ends_with("_y.png") or ps.ends_with("_z.png") or ps.ends_with("_w.png") or ps.ends_with("_d.png"))): continue
		if unused_only and (DB._tex_used(path) or int(DB._tex_info[path][1]) >= DB._tex_clock): continue      # what this map has shown stays until the next one
		n += int(DB._tex_info[path][0])
	return n

func _tex_stats() -> Dictionary:
	## Bytes of video memory the texture cache of DB stands for (worked out from sizes and formats, also without a GPU).
	if DB.has_method("tex_stats"): return DB.tex_stats()
	var n := 0
	var bytes := 0
	for k in DB._tex:
		var t: Texture2D = DB._tex[k]
		if t == null: continue
		n += 1
		bytes += int(t.get_width() * t.get_height() * 4 * 4 / 3)
	return {"n": n, "bytes": bytes, "big": 0}

func _monitors() -> Dictionary:
	return {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)), "orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"static_mb": _mb(Performance.get_monitor(Performance.MEMORY_STATIC)),
		"video_mb": _mb(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)), "texture_mb": _mb(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), "render_objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))}

func _rss_mb() -> float:
	var parts := _proc("statm").split(" ")
	return snappedf(float(parts[1]) * 4096.0 / 1048576.0, 0.1) if parts.size() > 1 else 0.0

func _drop_textures() -> void:
	## Forget every cached texture, so that the next map entry is a cold one.
	if DB.has_method("tex_clear"): DB.tex_clear()
	else: DB._tex.clear()

func _leave_map() -> void:
	if gs != null and gs.map != null:
		gs.map.store_state()
		gs.map.queue_free()
		gs.map = null
	await _frames(2)

# ---------------------------------------------------------------- main
func _ready() -> void:
	await get_tree().process_frame
	headless = DisplayServer.get_name() == "headless"
	Sites = load("res://scripts/systems/sites.gd")
	if _arg("tq") != "": G.settings["tex_quality"] = int(_arg("tq"))
	if _arg("lights") != "": G.settings["lights"] = int(_arg("lights"))
	if _arg("particles") != "": G.settings["particles"] = int(_arg("particles"))
	if _arg("flora") != "": G.settings["flora"] = int(_arg("flora"))
	if DB.has_method("apply_quality"): DB.apply_quality()
	if _arg("old", "0") == "1":                      # the texture cache as it was before A39: one thread, nothing is ever freed
		DB.tex_threads = false
		DB.tex_keep_bytes = 1 << 40
	var modes := _arg("perf", "quick").split(",")
	res["label"] = _arg("label", "")
	res["headless"] = headless
	res["renderer"] = RenderingServer.get_video_adapter_name() if not headless else "none (headless)"
	res["res"] = str(get_viewport().get_visible_rect().size)
	for mode in modes:
		print("=== ", mode)
		match mode:
			"quick": await _quick()
			"maps": await _maps()
			"frame": await _frame()
			"ai": await _ai()
			"save": await _save()
			"leak": await _leak(int(_arg("changes", "30")))
			"shot": await _shot()
			"same": await _same()
			"bc7": await _bc7()
			_: print("unknown mode ", mode)
	if _arg("out") != "":
		var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(res, "  "))
			f.close()
	print("%d checks, %d failed" % [checks, fails.size()])
	if fails.is_empty(): print("PERF OK")
	else: print("PERF FAILED (%d): %s" % [fails.size(), str(fails)])
	get_tree().quit()

# ---------------------------------------------------------------- maps: time to enter, texture bytes
func _map_list() -> Array:
	if _arg("maps") != "": return Array(_arg("maps").split(","))
	var out: Array = []
	for m in HAND:
		if DB.has_map(m): out.append(m)
	# generated: a town, a village, a camp, a ruin, a park, a bunker with its first two levels, a boss place
	for want in ["town", "settlement", "camp", "ruin", "park", "landmark", "bunker", "dungeon", "facility", "cave"]:
		var ids: Array = DB.locations.keys()
		ids.sort()
		for id in ids:
			var loc = DB.locations[id]
			if not (loc is Dictionary) or String(loc.get("type", "")) != want or Sites.hand_map(id) != "" or not Sites.can_enter(id): continue
			out.append("site:" + id)
			if Sites.levels(id) > 0:
				out.append("site:%s:1" % id)
				if Sites.levels(id) > 1: out.append("site:%s:%d" % [id, Sites.levels(id)])
			break
	return out

func _maps() -> void:
	var rows: Array = []
	var reps := int(_arg("reps", "3"))
	# the first map of a session also compiles the scripts of the map extensions: not part of what is compared here
	_new_game()
	var t_first := await _enter("fallen_star" if DB.has_map("fallen_star") else "eisenheim")
	res["first_map_of_session_ms"] = snappedf(t_first, 0.1)
	await _leave_map()
	for spec in _map_list():
		var cold: Array = []
		var warm: Array = []
		var gen: Array = []
		var row := {"map": spec}
		for r in reps:
			_new_game()
			_drop_textures()
			await _frames(2)
			var info := _resolve(spec)
			if info["id"] == "":
				row["error"] = "cannot be entered"
				break
			gen.append(info["gen_ms"])
			var spawn := "default"
			var ldef: Dictionary = G.state["maps"].get(info["id"], {}).get("def", DB.map(info["id"]))
			if not (ldef.get("spawns", {}) as Dictionary).has("default"): spawn = (ldef.get("spawns", {}) as Dictionary).keys()[0] if not (ldef.get("spawns", {}) as Dictionary).is_empty() else "default"
			var before := _tex_stats()
			cold.append(await _enter(info["id"], spawn))
			var m: MapView = gs.map
			if r == 0:
				var ts := _tex_stats()
				row["id"] = info["id"]
				row["size"] = "%dx%d" % [m.w, m.h]
				row["actors"] = m.actors.size()
				row["props"] = m.props.size()
				row["lights"] = m.lights.size()
				row["tex_n"] = int(ts["n"]) - int(before["n"])
				row["tex_mb"] = _mb(int(ts["bytes"]) - int(before["bytes"]))
				row["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
				row["flora_ms"] = snappedf(float(m.ext["flora"].attach_ms), 0.1) if m.ext.has("flora") else 0.0
				var sheets := {}
				for a in m.actors: sheets[String(a.c.get("sprite", ""))] = true
				row["sheets"] = sheets.size()
				row["tex_ms"] = snappedf(float(ts.get("ms", 0.0)) - float(before.get("ms", 0.0)), 0.1)
				row["unused_mb"] = _mb(ts.get("unused", 0))
				if _arg("dbg") != "" and DB.get("_tex_info") != null:
					var un: Array = []
					for path in DB._tex_info:
						if not DB._tex_info[path][2] and not DB._tex_used(path): un.append("%s %.1f" % [path, float(DB._tex_info[path][0]) / 1048576.0])
					print("   loaded but shown by nothing: ", un)
				if not headless:
					RenderingServer.render_loop_enabled = true
					for i in 3: await RenderingServer.frame_post_draw
					row["video_mb"] = _mb(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
					row["texture_mb"] = _mb(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
			# warm: leave and come back with everything still in the cache
			await _leave_map()
			warm.append(await _enter(info["id"], spawn))
			await _leave_map()
		if not row.has("error"):
			row["gen_ms"] = snappedf(_median(gen), 0.1)
			row["cold_ms"] = snappedf(_median(cold), 0.1)
			row["warm_ms"] = snappedf(_median(warm), 0.1)
		rows.append(row)
		print("MAP ", JSON.stringify(row))
	res["maps"] = rows

# ---------------------------------------------------------------- frame: needs a renderer
func _proc(file: String) -> String:
	## A file of /proc for this process ("" on systems without one). FileAccess sees these files as empty.
	var out: Array = []
	if OS.get_name() != "Linux" or OS.execute("cat", ["/proc/%d/%s" % [OS.get_process_id(), file]], out) != 0 or out.is_empty(): return ""
	return String(out[0])

func _cpu_ticks() -> float:
	## CPU time of this process (all threads) in milliseconds. On the shared build machine wall time swings by a
	## factor of two with what the other workers do; CPU time does not, and the software renderer is all CPU.
	var txt := _proc("stat")
	var parts := txt.substr(txt.rfind(")") + 2).split(" ")
	return (float(parts[11]) + float(parts[12])) * 10.0 if parts.size() > 12 else 0.0

func _frame_time(n: int) -> Dictionary:
	## {ms: median wall time of a drawn frame, cpu: CPU milliseconds per frame (mean over n frames)}
	var ts: Array = []
	await RenderingServer.frame_post_draw
	var t := Time.get_ticks_usec()
	var c0 := _cpu_ticks()
	for i in n:
		await RenderingServer.frame_post_draw
		var t2 := Time.get_ticks_usec()
		ts.append(float(t2 - t) / 1000.0)
		t = t2
	return {"ms": snappedf(_median(ts), 0.1), "cpu": snappedf((_cpu_ticks() - c0) / float(n), 0.1)}

func _frame() -> void:
	if headless:
		print("  frame mode needs a renderer (xvfb + --rendering-driver opengl3): skipped")
		return
	var n := int(_arg("frames", "6"))
	var rows: Array = []
	var list: Array = Array(_arg("maps", "eisenheim,kreuzweg,e2_b1,site:glashuette").split(","))
	var hours: Array = [12.0, 23.0]
	if _arg("hour") != "": hours = [float(_arg("hour"))]
	for spec in list:
		for hour in hours:
			_new_game(hour)
			var info := _resolve(spec)
			if info["id"] == "": continue
			await _enter(info["id"])
			var m: MapView = gs.map
			_place(m)
			gs.close_window()
			RenderingServer.render_loop_enabled = true
			await get_tree().create_timer(1.3).timeout         # the texture cache lets go of the map before this one
			await _frames(3)
			var row := {"map": info["id"], "hour": hour, "weather": m.weather, "actors": m.actors.size(), "lights": m.lights.size()}
			var lit := 0
			for L in m.lights:
				if L["node"].visible and get_viewport().get_visible_rect().grow(float(L["node"].texture_scale) * 128.0).has_point(m.get_global_transform_with_canvas() * (L["node"] as Node2D).position): lit += 1
			row["lights_in_view"] = lit
			row["frame"] = await _frame_time(n)
			var mon := _monitors()
			for k in ["draw_calls", "render_objects", "primitives", "nodes", "video_mb", "texture_mb"]: row[k] = mon[k]
			# what each part costs: change one thing, measure, put it back
			var parts := {}
			var fl = m.ext.get("flora")
			if fl != null and fl.active:
				# as it was before A39: the hidden backdrop is lit, and the player's lamp is worked out even with no energy
				fl._back.light_mask = 1
				var e0: float = m._player_light.energy
				if e0 <= 0.001: m._player_light.energy = 0.0011
				await _frames(2)
				parts["as_before"] = await _frame_time(n)
				fl._back.light_mask = 0
				m._player_light.energy = e0
			G.settings["lights"] = 0
			await _frames(3)
			parts["lights_simple"] = await _frame_time(n)
			var on := 0
			for L in m.lights:
				if L["node"].visible: on += 1
			row["lights_on_simple"] = on
			G.settings["lights"] = 1
			await _frames(2)
			var vis: Array = []
			for L in m.lights:
				vis.append(L["node"].visible)
				L["node"].visible = false
			var pe: float = m._player_light.energy
			m._player_light.energy = 0.0
			await _frames(2)
			parts["lights_none"] = await _frame_time(n)
			for i in m.lights.size(): m.lights[i]["node"].visible = vis[i]
			m._player_light.energy = pe
			var pk := int(G.settings.get("particles", 2))
			for lv in [1, 0]:
				G.settings["particles"] = lv
				await get_tree().create_timer(0.7).timeout       # ext/ambient.gd looks at the setting twice a second
				await _frames(2)
				parts["particles_%s" % ["off", "few"][lv]] = await _frame_time(n)
			G.settings["particles"] = pk
			await get_tree().create_timer(0.7).timeout
			if fl != null and fl.active:
				var keep := int(G.settings.get("flora", 2))
				for lv in [1, 0]:
					G.settings["flora"] = lv
					await _frames(3)
					parts["flora_%s" % ["off", "low"][lv]] = await _frame_time(n)
				G.settings["flora"] = keep
				await _frames(3)
			m._grade.visible = false
			parts["grade_off"] = await _frame_time(n)
			m._grade.visible = bool(G.settings.get("grade", true))
			row["parts"] = parts
			rows.append(row)
			print("FRAME ", JSON.stringify(row))
	res["frame"] = rows

# ---------------------------------------------------------------- A* and AI with 20 actors
func _open_field(m: MapView, fw: int, fh: int) -> Vector2i:
	for y in range(2, m.h - fh - 2):
		for x in range(2, m.w - fw - 2):
			var free := true
			for dy in fh:
				for dx in fw:
					if m.is_blocked(Vector2i(x + dx, y + dy)) or m.occ.has(Vector2i(x + dx, y + dy)): free = false
				if not free: break
			if free: return Vector2i(x, y)
	return Vector2i(-1, -1)

func _ai() -> void:
	_new_game()
	await _enter("eisenheim")
	var m: MapView = gs.map
	m.paused = true
	# --- A*: long ways across the whole map, to walkable tiles spread over it
	var goals: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	while goals.size() < 60:
		var t := Vector2i(rng.randi_range(1, m.w - 2), rng.randi_range(1, m.h - 2))
		if not m.is_blocked(t) and not m.occ.has(t): goals.append(t)
	var times: Array = []
	var lens: Array = []
	var found := 0
	for g in goals:
		var t0 := Time.get_ticks_usec()
		var p: Array = m.find_path(m.player.hex, g, m.player)
		times.append(_ms(t0))
		if not p.is_empty():
			found += 1
			lens.append(p.size())
	times.sort()
	var astar := {"map": "eisenheim %dx%d" % [m.w, m.h], "searches": times.size(), "found": found, "median_ms": snappedf(_median(times), 0.001), "max_ms": snappedf(float(times[-1]), 0.001), "median_len": _median(lens)}
	# near searches (walk next to a person): the ring of candidates
	var near_t: Array = []
	for a in m.actors:
		if a == m.player: continue
		var t0 := Time.get_ticks_usec()
		m.find_path(m.player.hex, a.hex, m.player, 2)
		near_t.append(_ms(t0))
	astar["near_median_ms"] = snappedf(_median(near_t), 0.001)
	print("ASTAR ", JSON.stringify(astar))
	res["astar"] = astar
	# --- exploration AI tick with the people of the map plus 20 hostile strangers around the player (spawned as events do)
	var spawned: Array = []
	var tpl := "raider_grunt" if DB.actors.has("raider_grunt") else String(DB.actors.keys()[0])
	for i in 20:
		var ang := TAU * float(i) / 20.0
		var hx: Vector2i = m.free_hex_near(m.player.hex + Vector2i(roundi(cos(ang) * (5.0 + i % 3 * 2.0)), roundi(sin(ang) * (5.0 + i % 3 * 2.0))))
		var before: int = m.actors.size()
		G.spawn(tpl, hx.x, hx.y)
		if m.actors.size() <= before: continue
		var a = m.actors[m.actors.size() - 1]
		a.c["team"] = "hostile"
		spawned.append(a)
	var tick: Array = []
	for i in 30:
		var t0 := Time.get_ticks_usec()
		m._explore_ai()
		tick.append(_ms(t0))
		for a in m.actors: a.path = []
	var ai := {"actors": m.actors.size(), "explore_tick_median_ms": snappedf(_median(tick), 0.001)}
	tick.sort()
	ai["explore_tick_max_ms"] = snappedf(float(tick[-1]), 0.001)
	# --- a fight: 20 hostile actors, the worst and the median frame of script time over their turns (no rendering)
	for a in spawned:
		a.hostile_now = true
		a.aware = true
	G.player["hp"] = 100000; G.player["hp_max"] = 100000
	m.paused = false
	Engine.time_scale = 6.0
	m.combat.start(null, false)
	var frames: Array = []
	var reach_t: Array = []
	var t_end := Time.get_ticks_msec() + int(float(_arg("fight_s", "14")) * 1000.0)
	var turns := 0
	var last = null
	while Time.get_ticks_msec() < t_end and m.combat.active:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		frames.append(_ms(t0))
		if m.combat.current != last:
			last = m.combat.current
			turns += 1
		if m.combat.player_turn and not m.combat.busy:
			var t1 := Time.get_ticks_usec()
			m.reach_hexes(m.player, int(G.player.get("ap", 0)))
			reach_t.append(_ms(t1))
			m.combat.end_turn()
	Engine.time_scale = 1.0
	frames.sort()
	ai["fight_actors"] = spawned.size()
	ai["fight_turns"] = turns
	ai["fight_frame_median_ms"] = snappedf(_median(frames), 0.001)
	ai["fight_frame_p99_ms"] = snappedf(float(frames[int(frames.size() * 0.99)]) if frames.size() > 0 else 0.0, 0.001)
	ai["fight_frame_max_ms"] = snappedf(float(frames[-1]) if frames.size() > 0 else 0.0, 0.001)
	ai["fight_frames"] = frames.size()
	ai["reach_hexes_median_ms"] = snappedf(_median(reach_t), 0.001)
	print("AI ", JSON.stringify(ai))
	res["ai"] = ai
	if m.combat.active: m.combat.stop()
	await _frames(3)

# ---------------------------------------------------------------- save and load after 40 generated places
func _gen_places(n: int) -> Array:
	var out: Array = []
	var ids: Array = DB.locations.keys()
	ids.sort()
	for id in ids:
		if out.size() >= n: break
		if Sites.hand_map(id) != "" or not Sites.can_enter(id): continue
		out.append(id)
	return out

func _save() -> void:
	_new_game()
	await _enter("eisenheim")
	var slot := "t_a39_perf"
	var t0 := Time.get_ticks_usec()
	G.save_game(slot, "", true)
	var fresh := {"save_ms": snappedf(_ms(t0), 0.1), "kb": snappedf(float(FileAccess.get_file_as_bytes(G.save_path(slot)).size()) / 1024.0, 0.1)}
	var places := _gen_places(int(_arg("places", "40")))
	var enter_t: Array = []
	var gen_t: Array = []
	var walk := int(_arg("walk", "40"))            # how many of them are really entered (the others are only generated, as the world map does)
	var i := 0
	for id in places:
		var t1 := Time.get_ticks_usec()
		var mid := String(Sites.prepare(id))
		gen_t.append(_ms(t1))
		if mid == "": continue
		if i < walk:
			enter_t.append(await _enter(mid, String(DB.locations[id].get("spawn", "from_world"))))
			G.state["world"]["visited"][id] = true
		i += 1
	await _enter("eisenheim")
	var save_t: Array = []
	for r in 5:
		t0 = Time.get_ticks_usec()
		G.save_game(slot, "", true)
		save_t.append(_ms(t0))
	var bytes := FileAccess.get_file_as_bytes(G.save_path(slot)).size()
	var load_t: Array = []
	for r in 5:
		t0 = Time.get_ticks_usec()
		var okl := G.load_game(slot)
		load_t.append(_ms(t0))
		if not okl: ok(false, "the save with %d places loads" % places.size())
	var maps_n := (G.state["maps"] as Dictionary).size()
	var defs := 0
	var def_bytes := 0
	for mid in G.state["maps"]:
		if (G.state["maps"][mid] as Dictionary).has("def"):
			defs += 1
			def_bytes += JSON.stringify(G.state["maps"][mid]["def"]).length()
	var row := {"places": places.size(), "entered": enter_t.size(), "maps_in_state": maps_n, "stored_defs": defs, "defs_kb": snappedf(def_bytes / 1024.0, 0.1),
		"fresh": fresh, "save_ms": snappedf(_median(save_t), 0.1), "load_ms": snappedf(_median(load_t), 0.1), "kb": snappedf(bytes / 1024.0, 0.1),
		"gen_median_ms": snappedf(_median(gen_t), 0.1), "enter_median_ms": snappedf(_median(enter_t), 0.1)}
	enter_t.sort(); gen_t.sort()
	row["enter_max_ms"] = snappedf(float(enter_t[-1]) if enter_t.size() > 0 else 0.0, 0.1)
	row["gen_max_ms"] = snappedf(float(gen_t[-1]) if gen_t.size() > 0 else 0.0, 0.1)
	print("SAVE ", JSON.stringify(row))
	res["save"] = row
	G.delete_save(slot)
	ok(not FileAccess.file_exists(G.save_path(slot)), "the test save is removed again")

# ---------------------------------------------------------------- leaks over map changes
func _leak(changes: int) -> void:
	_new_game()
	var cycle: Array = ["eisenheim", "e2_b1", "kreuzweg", "site:glashuette", "rustpit", "e2_b2"]
	var ids: Array = []
	for spec in cycle:
		var info := _resolve(spec)
		if info["id"] != "": ids.append(info["id"])
	var rows: Array = []
	for i in changes:
		var mid: String = ids[i % ids.size()]
		var ldef: Dictionary = G.state["maps"].get(mid, {}).get("def", DB.map(mid))
		await _enter(mid, "default" if (ldef.get("spawns", {}) as Dictionary).has("default") else "from_world")
		await _frames(3)
		var mon := _monitors()
		var ts := _tex_stats()
		var row := {"i": i, "map": mid, "nodes": mon["nodes"], "objects": mon["objects"], "resources": mon["resources"], "orphans": mon["orphans"], "static_mb": mon["static_mb"],
			"rss_mb": _rss_mb(), "tex_n": ts["n"], "tex_mb": _mb(ts["bytes"]), "video_mb": mon["video_mb"]}
		rows.append(row)
		if i < ids.size() or i >= changes - ids.size(): print("LEAK ", JSON.stringify(row))
	# compare the last visit of every map with its second visit (the first one still fills caches)
	var growth := {}
	if changes >= ids.size() * 3:
		for k in ids.size():
			var first: Dictionary = rows[ids.size() + k]
			var last: Dictionary = rows[changes - ids.size() + ((k - changes) % ids.size() + ids.size()) % ids.size()]
			if String(first["map"]) != String(last["map"]):
				for r in rows.slice(changes - ids.size()):
					if String(r["map"]) == String(first["map"]): last = r
			growth[first["map"]] = {"nodes": int(last["nodes"]) - int(first["nodes"]), "objects": int(last["objects"]) - int(first["objects"]), "resources": int(last["resources"]) - int(first["resources"]),
				"static_mb": snappedf(float(last["static_mb"]) - float(first["static_mb"]), 0.1), "rss_mb": snappedf(float(last["rss_mb"]) - float(first["rss_mb"]), 0.1), "tex_mb": snappedf(float(last["tex_mb"]) - float(first["tex_mb"]), 0.1)}
		print("LEAK GROWTH (last visit minus second visit) ", JSON.stringify(growth))
	var peak_tex := 0.0
	for r in rows: peak_tex = maxf(peak_tex, float(r["tex_mb"]))
	res["leak"] = {"changes": changes, "rows": rows, "growth": growth, "orphans_end": rows[-1]["orphans"] if rows.size() > 0 else 0, "peak_tex_mb": peak_tex}
	print("LEAK peak texture cache %.1f MB, orphans at the end %d" % [peak_tex, int(res["leak"]["orphans_end"])])

# ---------------------------------------------------------------- pictures (need a renderer)
func _place(m: MapView) -> void:
	if _arg("at") != "":
		var p := _arg("at").split(",")
		m.player.teleport(m.free_hex_near(Vector2i(int(p[0]), int(p[1]))))
		m._update_cutaway()
	if _arg("weather") != "": m.set_weather(_arg("weather"))
	if _arg("zoom") != "": m.cam.zoom = Vector2.ONE * float(_arg("zoom"))
	m._center_cam(true)

func _still(m: MapView) -> void:
	## Nothing moves any more: two frames drawn after this are the same picture unless something was changed.
	Engine.time_scale = 0.0
	m.paused = true
	for L in m.lights: L["flicker"] = 0.0
	m._update_ambient(true)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true              # quest markers and the like pulse with the wall clock

func _unstill() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0

func _grab(n := 3) -> Image:
	RenderingServer.render_loop_enabled = true
	for i in n: await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _shot() -> void:
	## --perf=shot --map=<id | site:loc> --at=x,y --hour=h --zoom=z --weather=w --png=file.png with the settings of the command line
	if headless:
		print("  shot mode needs a renderer: skipped")
		return
	_new_game(float(_arg("hour", "12")))
	var info := _resolve(_arg("map", "eisenheim"))
	await _enter(info["id"])
	var m: MapView = gs.map
	_place(m)
	gs.close_window()
	await _frames(3)
	if _arg("still", "1") == "1": _still(m)
	var img := await _grab(4)
	img.save_png(_arg("png", "/tmp/a39/shot.png"))
	_unstill()
	var ts := _tex_stats()
	print("SHOT %s %s  texture cache %.1f MB, video memory %.1f MB" % [_arg("png", "/tmp/a39/shot.png"), str(img.get_size()), _mb(ts["bytes"]), _mb(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))])

func _diff(a: Image, b: Image) -> Dictionary:
	var da := a.get_data()
	var db := b.get_data()
	if da.size() != db.size(): return {"pixels": -1, "max": 255}
	var n := 0
	var mx := 0
	var i := 0
	var step := 4 if a.get_format() == Image.FORMAT_RGBA8 else 3
	while i < da.size():
		var d: int = maxi(maxi(absi(da[i] - db[i]), absi(da[i + 1] - db[i + 1])), absi(da[i + 2] - db[i + 2]))
		if d > 0:
			n += 1
			mx = maxi(mx, d)
		i += step
	return {"pixels": n, "max": mx}

func _same() -> void:
	## Full quality must look as it did: the same still frame with and without each change that should not show.
	if headless:
		print("  same mode needs a renderer: skipped")
		return
	var rows: Array = []
	for spec in Array(_arg("maps", "eisenheim,kreuzweg").split(",")):
		for hour in [12.0, 22.5]:
			_new_game(hour)
			var info := _resolve(spec)
			await _enter(info["id"])
			var m: MapView = gs.map
			_place(m)
			gs.close_window()
			await _frames(3)
			_still(m)
			var a := await _grab(4)
			var b := await _grab(2)
			var row := {"map": info["id"], "hour": hour, "repeat": _diff(a, b)}
			if m.ext.has("flora") and m.ext["flora"].active:
				m.ext["flora"]._back.light_mask = 1               # as it was: the hidden backdrop is lit like everything else
				row["backdrop_lit"] = _diff(a, await _grab(2))
				m.ext["flora"]._back.light_mask = 0
			rows.append(row)
			print("SAME ", JSON.stringify(row))
			ok(int(row["repeat"]["pixels"]) == 0, "%s %s h: two still frames are the same picture" % [info["id"], hour])
			if row.has("backdrop_lit"): ok(int(row["backdrop_lit"]["pixels"]) == 0, "%s %s h: the unlit backdrop changes no pixel" % [info["id"], hour])
			_unstill()
	res["same"] = rows

func _sprites(n: Node, out: Array) -> void:
	if n is Sprite2D and (n as Sprite2D).texture is CompressedTexture2D: out.append(n)
	for c in n.get_children(): _sprites(c, out)

func _bc7() -> void:
	## --perf=bc7 --map= --at= --zoom= --png=<prefix>: one still frame drawn with the sheets as imported (VRAM compressed where the
	## .import says so) and again with the lossless .ctex of the same sheets that is still in .godot/imported. Same run, same frame.
	if headless:
		print("  bc7 mode needs a renderer: skipped")
		return
	_new_game(float(_arg("hour", "12")))
	var info := _resolve(_arg("map", "eisenheim"))
	await _enter(info["id"])
	var m: MapView = gs.map
	_place(m)
	gs.close_window()
	await _frames(3)
	_still(m)
	var a := await _grab(4)
	var again := await _grab(2)
	var sprites: Array = []
	_sprites(m, sprites)
	var swapped := {}
	var n := 0
	for s in sprites:
		var lp: String = (s.texture as CompressedTexture2D).load_path
		if not lp.contains(".bptc."): continue
		if not swapped.has(lp):
			var t := CompressedTexture2D.new()
			var err := t.load(lp.replace(".bptc.ctex", ".ctex"))
			swapped[lp] = t if err == OK else null
		if swapped[lp] != null:
			s.texture = swapped[lp]
			n += 1
	var b := await _grab(4)
	var pre := _arg("png", "/tmp/a39/bc7")
	a.save_png(pre + "_bc7.png")
	b.save_png(pre + "_lossless.png")
	var row := {"map": info["id"], "sheets": swapped.size(), "sprites": n, "repeat": _diff(a, again), "bc7_vs_lossless": _diff(a, b)}
	res["bc7"] = row
	print("BC7 ", JSON.stringify(row))
	_unstill()

# ---------------------------------------------------------------- quick: what the test suite runs
func _quick() -> void:
	## Rules of the texture cache and loose budgets. The budgets are several times what a free machine needs, so that
	## a busy build machine does not fail them; docs/PERFORMANCE.md has the real numbers.
	# --- 0. the three settings survive the settings file, and one that is at its default is not kept as a key of G.settings
	var keep_set: Dictionary = G.settings.duplicate(true)
	var sp := "user://t_a39_settings.json"
	G.perf_keys(true)
	ok(G.settings.has("lights") and G.settings.has("particles") and G.settings.has("tex_quality"), "perf_keys(true): the three keys exist")
	G.settings["lights"] = 0
	G.settings["particles"] = 7
	G.save_settings(sp)
	G.settings = keep_set.duplicate(true)
	G.perf_keys(true)
	G.load_settings(sp)
	G.perf_keys(false)
	ok(G.settings.has("lights") and G.perf_level("lights") == 0 and G.perf_level("particles") == 2 and not G.settings.has("tex_quality") and G.perf_level("tex_quality") == 1,
		"a changed setting comes back from the file, a value out of range is clamped, a default is not kept (%s)" % str(G.settings))
	G.settings = keep_set
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sp))
	var keep0: int = DB.tex_keep_bytes
	# --- 1. the cache: counts, frees what nothing shows, keeps what a node holds
	DB.tex_clear()
	var prop := "props/barrel.png"
	var t: Texture2D = DB.tex(prop)
	if ok(t != null, "a prop texture loads"):
		var s := Sprite2D.new()
		s.texture = t
		t = null
		ok(DB._tex_used(prop), "a texture a sprite shows counts as used")
		ok(DB.tex_trim(0) == 0 or DB._tex.has(prop), "trimming never takes a texture a sprite shows")
		s.free()
		ok(not DB._tex_used(prop), "after the sprite is gone the texture counts as unused")
		DB._tex_clock += 1
		var freed: int = DB.tex_trim(0)
		ok(freed > 0 and not DB._tex.has(prop), "trimming frees it (%d bytes)" % freed)
	var icon: Texture2D = DB.tex("ui/icons/misc.png")
	icon = null
	DB._tex_clock += 1
	DB.tex_trim(0)
	ok(DB._tex.has("ui/icons/misc.png"), "interface art is never freed")
	ok(DB.tex("props/no_such_thing_a39.png") == null and DB.tex("props/no_such_thing_a39.png") == null, "a missing texture is null, twice")
	# --- 2. loader threads: what tex_begin() asks for arrives, also when nobody collects it
	DB.tex_clear()
	var paths: Array = ["chars/tp_hound.png", "props/barrel.png", "floors/dirt.png", "props/no_such_thing_a39.png"]
	DB.tex_begin(paths)
	var hound: Texture2D = DB.tex("chars/tp_hound.png")
	ok(hound != null and hound.get_width() >= 3744, "a character sheet asked for with tex_begin() arrives (%s)" % (str(hound.get_size()) if hound != null else "null"))
	DB.tex_end()
	ok(DB._tex_pending.is_empty() and DB._tex_workers.is_empty() and DB._tex.has("floors/dirt.png"), "tex_end() collects the rest and stops the threads")
	hound = null
	# --- 3. three map entries: time, memory, and the art of the map before is let go
	_new_game()
	var t_first := await _enter("eisenheim")
	var m: MapView = gs.map
	var st: Dictionary = DB.tex_stats()
	print("  eisenheim: first entry of the session %.0f ms, %d textures, %.0f MB of video memory by estimate" % [t_first, int(st["n"]), _mb(st["bytes"])])
	ok(m != null and m.player != null and m.player._body != null, "the player has a sprite")
	ok(t_first < 12000.0, "the first map of a session opens in under 12 s (%.0f ms)" % t_first)
	var eis_bytes := int(st["world"]) - _pose_bytes()
	DB.tex_keep_bytes = 64 * 1024 * 1024
	var t_b1 := await _enter("e2_b1", "default" if (DB.map("e2_b1").get("spawns", {}) as Dictionary).has("default") else (DB.map("e2_b1").get("spawns", {}) as Dictionary).keys()[0])
	await _frames(3)
	DB.tex_trim()
	st = DB.tex_stats()
	print("  e2_b1: %.0f ms, texture cache %.0f MB (unused %.0f MB), freed so far %.0f MB" % [t_b1, _mb(st["bytes"]), _mb(st["unused"]), _mb(st["freed"])])
	ok(int(st["unused"]) <= DB.tex_keep_bytes, "unused art stays inside the keep budget (%.0f of %.0f MB)" % [_mb(st["unused"]), _mb(DB.tex_keep_bytes)])
	ok(int(st["freed"]) > 0, "art of the map before was freed")
	ok(gs.map.player._body != null and gs.map.player._body.texture != null, "the player still has a sprite on the next map")
	var t_back := await _enter("eisenheim")
	await _frames(3)
	DB.tex_trim()
	st = DB.tex_stats()
	# the sheets with the extra poses come with whoever is in town and shows one of them (a trader's guards carry their long
	# guns in both hands). The player alone has 180 MB of them in full detail, another kind of figure 70 to 120. They are counted apart, with a limit of their own
	var back_bytes := int(st["world"]) - _pose_bytes()
	ok(back_bytes <= eis_bytes + DB.tex_keep_bytes + 8 * 1024 * 1024, "back in Eisenheim the cache is no bigger than the first time plus the budget (%.0f MB, first %.0f MB, extra poses apart)" % [_mb(back_bytes), _mb(eis_bytes)])
	ok(_pose_bytes(true) <= DB.tex_keep_bytes and _pose_bytes() <= 640 * 1024 * 1024, "sheets with extra poses: a few in use, the unused ones inside the keep budget (%.0f MB, unused %.0f MB)" % [_mb(_pose_bytes()), _mb(_pose_bytes(true))])
	ok(t_back < 8000.0 and t_b1 < 8000.0, "later maps open in under 8 s (%.0f and %.0f ms)" % [t_b1, t_back])
	DB.tex_keep_bytes = keep0
	# --- 4. texture detail HALF: high resolution art at half size, the manifests say so, sprites keep their size on screen
	var body: Sprite2D = gs.map.player._body
	var full_px := body.texture.get_width()
	var full_w := float(body.region_rect.size.x) * body.scale.x
	G.settings["tex_quality"] = 0
	await _enter("e2_b1", "default" if (DB.map("e2_b1").get("spawns", {}) as Dictionary).has("default") else (DB.map("e2_b1").get("spawns", {}) as Dictionary).keys()[0])
	body = gs.map.player._body
	ok(DB.tex_half and body.texture.get_width() * 2 == full_px, "HALF: the player's sheet is half as wide (%d of %d px)" % [body.texture.get_width(), full_px])
	ok(is_equal_approx(float(body.region_rect.size.x) * body.scale.x, full_w), "HALF: the figure is as large on screen as before (%.1f px)" % (float(body.region_rect.size.x) * body.scale.x))
	var half_mb := _mb(DB.tex_stats()["world"])
	G.settings["tex_quality"] = 1
	await _enter("eisenheim")
	body = gs.map.player._body
	ok(not DB.tex_half and body.texture.get_width() == full_px, "FULL again: the sheet has its full size")
	print("  texture detail HALF: e2_b1 holds %.0f MB of world art" % half_mb)
	# --- 5. settings: lights and particles
	m = gs.map
	G.settings["lights"] = 0
	await _frames(3)
	var on := 0
	for L in m.lights:
		if L["node"].visible: on += 1
	ok(on <= 8 and m.lights.size() > 8, "lights SIMPLE: at most eight of the %d lights of Eisenheim are on (%d)" % [m.lights.size(), on])
	G.settings["lights"] = 1
	await _frames(3)
	on = 0
	for L in m.lights:
		if L["node"].visible: on += 1
	ok(on == m.lights.size(), "lights FULL: all are on again")
	m.set_weather("rain")
	var drops := 0
	for n in m._weather_nodes:
		if n is CPUParticles2D: drops += (n as CPUParticles2D).amount
	G.settings["particles"] = 0
	await _frames(3)
	var none := 0
	for n in m._weather_nodes:
		if n is CPUParticles2D and is_instance_valid(n) and not n.is_queued_for_deletion(): none += (n as CPUParticles2D).amount
	G.settings["particles"] = 2
	await _frames(3)
	var again := 0
	for n in m._weather_nodes:
		if n is CPUParticles2D and is_instance_valid(n) and not n.is_queued_for_deletion(): again += (n as CPUParticles2D).amount
	ok(drops > 0 and none == 0 and again == drops, "particles OFF removes the rain drops, FULL brings them back (%d, %d, %d)" % [drops, none, again])
	m.set_weather("clear")
	# --- 6. path finding and a short fight, save and load
	var goals: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	while goals.size() < 30:
		var g := Vector2i(rng.randi_range(1, m.w - 2), rng.randi_range(1, m.h - 2))
		if not m.is_blocked(g) and not m.occ.has(g): goals.append(g)
	var times: Array = []
	var found := 0
	for g in goals:
		var t0 := Time.get_ticks_usec()
		var path: Array = m.find_path(m.player.hex, g, m.player)
		times.append(_ms(t0))
		if not path.is_empty(): found += 1
	print("  path search across Eisenheim: median %.2f ms, %d of %d goals reached" % [_median(times), found, goals.size()])
	ok(found >= goals.size() / 2, "most of the random goals in Eisenheim can be reached (%d of %d)" % [found, goals.size()])
	ok(_median(times) < 25.0, "a path across the map is found in under 25 ms (median %.2f ms)" % _median(times))
	var slot := "t_a39_quick"
	var t1 := Time.get_ticks_usec()
	ok(G.save_game(slot, "", true), "the game saves")
	var save_ms := _ms(t1)
	t1 = Time.get_ticks_usec()
	var loaded := G.load_game(slot)
	var load_ms := _ms(t1)
	G.delete_save(slot)
	ok(loaded and save_ms < 3000.0 and load_ms < 3000.0, "saving and loading stay under 3 s (%.0f and %.0f ms)" % [save_ms, load_ms])
	# --- 7. a short leak run: the same two maps four times, counts must not climb
	_new_game()
	var nodes: Array = []
	var objs: Array = []
	for i in 8:
		await _enter("fallen_star" if i % 2 == 0 else "roadhouse_under", "default")
		await _frames(3)
		if i >= 2 and i % 2 == 0:
			nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			objs.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	print("  nodes on the same map over three visits: %s, objects: %s" % [str(nodes), str(objs)])
	ok(nodes.size() == 3 and absi(int(nodes[2]) - int(nodes[0])) <= 60, "the node count does not climb over map changes %s" % str(nodes))
	ok(int(objs[2]) - int(objs[0]) <= 4000, "the object count does not climb by much over map changes %s" % str(objs))
	ok(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= 5, "no orphan nodes pile up (%d)" % int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
