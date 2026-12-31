extends Node
## Long frames: hits one raider again and again and writes down the longest frame after every hit. Not a test, a measuring tool:
##   godot --path . -- --test=hitch --map=eisenheim --at=x,y [--hits=6] [--modes=0,1,2] [--off=air,glow,ground] [--gap=1.2]
## Every line: setting, number of the hit, longest frame and the one before it in ms, the time scripts took in it, new objects.
func _arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n): return a.substr(n.length() + 3)
	return d

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 60 * (24 * (int(_arg("day", "4")) - 1) + float(_arg("hour", "12")))
	G.settings["blood"] = 1                        # (before the map: what a fight needs is drawn once while it fades in)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)      # a window beyond the edge of the screen is held at 30 ms a frame otherwise
	var gs := GameScreen.new()
	add_child(gs)
	var id := _arg("map", "eisenheim")
	if _arg("wild", "") != "":                     # --wild=<region>:<seed>: a wilderness map
		var wf := _arg("wild", "").split(":")
		id = String(load("res://scripts/systems/mapgen.gd").prepare(int(wf[1]), wf[0], {"id": "hitch", "kind": "event", "title": "Wilderness", "danger": 1, "actors": []}))
	if _arg("field", "") != "":                    # --field=1: an empty piece of ground, for slow machines
		var rows: Array = []
		for y in 26: rows.append("c".repeat(36))
		id = "hitch_field"
		G.state["maps"][id] = {"def": {"id": id, "name": "Field", "w": 36, "h": 26, "outdoor": true, "safe": true, "ambient": [0.6, 0.6, 0.6], "floor": rows, "floor_key": {"c": "dirt"}, "walls": [],
			"wall_key": {"#": "concrete"}, "props": [], "actors": [], "exits": [], "zones": [], "triggers": [], "spawns": {"default": [18, 13]}}}
	await gs.enter_map(id, "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	var m: MapView = gs.map
	m.set_weather("clear")
	var at := _arg("at", "")
	if at != "": m.player.place(Vector2i(int(at.get_slice(",", 0)), int(at.get_slice(",", 1)))) if m.player.has_method("place") else null
	var h: Vector2i = m.player.hex
	G.spawn("raider_scav", h.x + 3, h.y)
	var foe: Actor = m.actors[-1]
	foe.hostile_now = false
	foe.c["hp"] = 100000
	m.combat.set_process(false)
	var b = m.ext["blood"]
	for w in _arg("off", "").split(",", false):
		if w == "air": b._air_node.visible = false
		if w == "ground": b._root.position.x = 1e6
	if _arg("count", "") != "":                    # --count=1: only what one frame draws, without and with drops in the air
		G.settings["blood"] = 1
		for k in 8: await get_tree().process_frame
		for k in 2:
			if k == 1: for q in 3: b.splash(MapView.s2w(foe.position), Vector2(1, 0), "red", 1.0)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			print("count: warming up done %s, drops %d, draw calls %d, objects %d, primitives %d" % [not m.has_node("warm"), b._air.size(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		get_tree().quit()
		return
	await _wait(float(_arg("settle", "4")))
	for md in _arg("modes", "0,1,2").split(","):
		G.settings["blood"] = int(md)
		await _wait(1.0)
		for n in int(_arg("hits", "6")):
			var w := {"name": "Gun", "dtype": "normal", "melee": false, "ammo": "ammo_9mm", "skill": "pistols", "sfx": "shot_pistol"}
			var t0 := Time.get_ticks_usec()
			m.combat._apply_hit(m.player, foe, {"dmg": 14, "crit": n % 3 == 2, "status": ""}, "torso", w)
			var own := Time.get_ticks_usec() - t0
			var worst := [0, 0, 0.0, 0.0]
			var over: Array = []
			var last := Time.get_ticks_usec()
			var t := 0.0
			var f := 0
			var sum := 0.0
			while t < float(_arg("gap", "1.2")):
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				var d := now - last
				last = now
				t += d / 1e6
				f += 1
				sum += d
				over.append([d / 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
			var srt := over.duplicate()
			srt.sort_custom(func(x, y): return x[0] > y[0])
			var mid: float = srt[srt.size() / 2][0]
			var s := ""
			for i in over.size():
				if over[i][0] > mid * 1.6 + 2.0: s += " #%d:%.0f(cpu %.0f)" % [i, over[i][0], over[mini(i + 1, over.size() - 1)][1]]
			print("blood %s hit %d: hit itself %.1f ms, frames %d, median %.1f, longest %.1f, long ones:%s  stains %d" % [md, n, own / 1000.0, f, mid, srt[0][0], s, b.stains.size()])
	get_tree().quit()

func _wait(s: float) -> void:
	var e := Time.get_ticks_msec() + int(s * 1000)
	while Time.get_ticks_msec() < e: await get_tree().process_frame
