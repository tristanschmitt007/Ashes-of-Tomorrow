extends Node
## Measurement, not a check of rules: what a wide map costs per frame on the CPU while the player walks across it.
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=t_outcost [--map=eisenheim] [--png=file]
var main
func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return def

func _drawn() -> void:
	# without a screen (tools/run_tests.sh) nothing is ever drawn: the next frame has to do
	if DisplayServer.get_name() == "headless": await get_tree().process_frame
	else: await RenderingServer.frame_post_draw

func _ready() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.state["time"] = 720
	G.state["weather"] = _arg("weather", "clear")
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var mid := _arg("map", "kreuzweg")
	if mid.begins_with("site:"): mid = String(load("res://scripts/systems/sites.gd").prepare(mid.substr(5)))
	elif mid.begins_with("wild:"): mid = String(load("res://scripts/systems/mapgen.gd").prepare(int(_arg("seed", "77")), mid.substr(5), {"id": "", "kind": "event", "title": "Open country", "actors": [], "danger": 2}))
	var t0 := Time.get_ticks_msec()
	await gs.enter_map(mid, "default")
	var m: MapView = gs.map
	print("COST %s %dx%d enter %d ms, props %d actors %d ground left %d" % [mid, m.w, m.h, Time.get_ticks_msec() - t0, m.props.size(), m.actors.size(), m.stream.ground_left()])
	gs.close_window()
	var spots: Array = [Vector2i(-1, -1)]
	for p in m.def.get("places", []): spots.append(Vector2i(int(p["x"]) + int(p["w"]) / 2, int(p["y"]) + int(p["h"]) / 2))
	var n := 0
	var show: Array = [0, spots.size() / 3, spots.size() / 2, spots.size() - 1]
	if _arg("kinds", "") != "":                          # --kinds=farm,row: places whose names contain these words
		show = []
		for k in _arg("kinds", "").split(","):
			for i in range(1, spots.size()):
				if String(m.def["places"][i - 1]["name"]).to_lower().contains(k):
					show.append(i)
					break
	for s in show:
		if spots[s].x >= 0:
			var hx := m.free_hex_near(spots[s])
			m.occ.erase(m.player.hex)
			m.player.hex = hx
			m.occ[hx] = m.player
			m.player.position = MapView.hex_pos(hx)
			m._on_player_step()
			m._center_cam(true)
			gs.close_window()
		RenderingServer.render_loop_enabled = false      # the drawing itself is a graphics card's work: here only the game's own part counts
		for i in 5: await get_tree().process_frame
		var pr := 0.0
		var worst := 0.0
		var dir := Vector2(3, 1.5)
		for i in 240:
			m.cam_free = true
			m.cam.position += dir * 1.0
			var u0 := Time.get_ticks_usec()
			await get_tree().process_frame
			var ms := (Time.get_ticks_usec() - u0) / 1000.0
			pr += ms
			worst = maxf(worst, ms)
		RenderingServer.render_loop_enabled = true
		await _drawn()
		await _drawn()
		print("COST spot %d %s process %.2f ms worst %.1f draw calls %d objects %d nodes %d ground left %d flora %s" % [s, spots[s], pr / 240.0, worst, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), m.stream.ground_left(), m.ext["flora"].stats().get("built", 0)])
		m._center_cam(true)
		if _arg("png", "") != "":
			await _drawn()
			await _drawn()
			get_viewport().get_texture().get_image().save_png("%s_%d.png" % [_arg("png", ""), n])
		n += 1
	if _arg("png", "") != "":
		m.cam_free = true
		gs.open_window("automap")
		for i in 4: await _drawn()
		get_viewport().get_texture().get_image().save_png("%s_map.png" % _arg("png", ""))
	print("COST OK")
	get_tree().quit()
