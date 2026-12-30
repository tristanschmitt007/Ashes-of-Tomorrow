extends Node
## Screenshot harness for one building shell on an empty lot (A40). Not a test (run_tests.sh only runs t_*.gd).
##   xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- \
##       --test=shot_buildings --b=tb_diner [--layout=diner] [--at=x,y] [--alpha=0.5] [--zoom=0.8] [--hour=12] --out=/tmp/x.png
## --at is relative to the footprint corner (default: the tile in front of the door, outside); --alpha freezes the
## shell half transparent over the visible walls, which shows whether the door tiles sit where the picture has its doors.
const Buildings = preload("res://scripts/systems/buildings.gd")
var main

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

static func lot(id: String, layout := "", W := 46, H := 46, ox := 14, oy := 14, ground := "asphalt") -> Dictionary:
	var def := {"id": "tb_lot", "name": "Lot", "w": W, "h": H, "outdoor": true, "region": "iron_basin", "flora": false, "weather": ["clear"],
		"floor_key": {"a": ground}, "wall_key": {}, "floor": [], "walls": [], "zones": [], "props": [], "actors": [], "exits": [], "triggers": [], "spawns": {}}
	for y in H:
		def["floor"].append("a".repeat(W))
		def["walls"].append(".".repeat(W))
	var st := Buildings.stamp(id, ox, oy, {"layout": layout, "door": {"open": true}})
	Buildings.apply(def, st)
	var out: Vector2i = st["out"]
	def["spawns"]["default"] = [out.x + (2 if st["side"] == "e" else 0), out.y + (0 if st["side"] == "e" else 2)]
	def["st"] = {"out": [out.x, out.y], "keeper": [st["keeper"].x, st["keeper"].y]}
	return def

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = int(float(_arg("hour", "12")) * 60)
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var dir := _arg("dir", "/tmp/a40")
	var views := _arg("views", "out,in").split(",")
	for id in _arg("b", "tb_diner").split(","):
		var lay := _arg("layout")
		var def := lot(id, lay)
		def["id"] = "tb_lot_" + id
		if _arg("props") != "":                          # --props=name:x:y:r;...  replaces the furniture (to look at single pieces)
			def["props"] = (def["props"] as Array).filter(func(p): return not p.has("prop"))
			for e in _arg("props").split(";"):
				var f := e.split(":")
				def["props"].append({"id": "x%d" % def["props"].size(), "prop": f[0], "x": 14 + int(f[1]), "y": 14 + int(f[2]), "r": int(f[3]) if f.size() > 3 else 0})
		G.state["maps"][def["id"]] = {"def": def}
		await gs.enter_map(def["id"], "default")
		var m: MapView = gs.map
		m.paused = true
		m.set_weather("clear")
		gs.close_window()
		for view in views:
			var st := Buildings.stamp(id, 14, 14, {"layout": lay})
			var at: Vector2i = m.player.hex
			if view == "in" or view == "inz": at = (st["door"] as Vector2i) + (st["inward"] as Vector2i)
			if _arg("at") != "" and view == "in":
				var p := _arg("at").split(",")
				at = Vector2i(14 + int(p[0]), 14 + int(p[1]))
			m.player.teleport(at)
			m._update_cutaway()
			m.cam_free = true
			var r: Rect2i = st["rect"]
			m.cam.position = MapView.w2s(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.5) + Vector2(0, -90 if view != "in" else -30)
			m.cam.zoom = Vector2.ONE * float(_arg("zoom", "0.75" if maxi(r.size.x, r.size.y) > 10 else "1.0"))
			if m.ext.has("shells"):
				var e = m.ext["shells"]
				e.set_process(true)
				if view == "mix":
					e.set_process(false)
					for s in e._sh:
						e._show(s, true)
						s["node"].visible = true
						s["node"].modulate.a = 0.5
			# No GPU here: draw nothing while the fade runs (it is driven by _process, not by drawn frames), then four real frames.
			RenderingServer.render_loop_enabled = false
			await get_tree().create_timer(0.9).timeout
			if view == "mix" and m.ext.has("shells"):
				for s in m.ext["shells"]._sh: s["node"].modulate.a = 0.5
			await get_tree().create_timer(0.1).timeout
			RenderingServer.render_loop_enabled = true
			for i in 4: await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var path := "%s/%s_%s.png" % [dir, id, view]
			img.save_png(path)
			print("SHOT ", path, " shells=", m.ext["shells"].count() if m.ext.has("shells") else -1, " player=", m.player.hex)
	get_tree().quit()
