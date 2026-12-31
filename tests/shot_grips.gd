extends Node
## Close-ups of figures with things in their hands:
##   RES=2400x1350 tools/shot.sh out.png --test=shot_grips --rows="entry entry ...;entry ..." [--zoom=4] [--cell=300,360] [--up=52] [--floor=concrete]
## entry = sprite:item[+item..]:facing:column[:hand model], as for --lineup in tests/shot.gd; "-" as item = empty hands, "." = an
## empty place. Every row of the picture is one row of figures on plain ground; --up = logical pixels above the feet that
## the middle of a cell looks at.
var main

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return d

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var rows: Array = []
	for y in 40: rows.append("c".repeat(40))
	G.state["maps"]["grips"] = {"def": {"id": "grips", "name": "", "w": 40, "h": 40, "outdoor": true, "ambient": [0.8, 0.8, 0.8],
		"floor": rows, "floor_key": {"c": _arg("floor", "concrete")}, "walls": [], "wall_key": {}, "props": [], "actors": [], "exits": [], "zones": [], "triggers": [],
		"spawns": {"default": [20, 20]}}}
	await gs.enter_map("grips", "default")
	gs.close_window()
	var m: MapView = gs.map
	m.paused = true
	m.set_weather("clear")
	m.player.visible = false
	if gs.hud != null: gs.hud.visible = false
	var zoom := float(_arg("zoom", "4")) / get_viewport().get_screen_transform().get_scale().x      # screen pixels per logical pixel
	var cell := _arg("cell", "300,360").split(",")
	var cw := float(cell[0]) / float(_arg("zoom", "4"))
	var ch := float(cell[1]) / float(_arg("zoom", "4"))
	var list := _arg("rows").split(";", false)
	var widest := 1
	for r in list: widest = maxi(widest, r.split(" ", false).size())
	var c0: Vector2 = m.player.position
	for ry in list.size():
		var es := list[ry].split(" ", false)
		for rx in es.size():
			if es[rx] == ".": continue
			var f := es[rx].split(":")
			var c: Dictionary = G.player.duplicate(true)
			c["id"] = "grip_%d_%d" % [ry, rx]
			c["sprite"] = f[0]
			c["eq"] = {}
			c.erase("tint")
			var lamp := false
			for iid in f[1].split("+"):
				if iid == "-": continue
				if iid == "lamp":
					lamp = true
					continue
				var it := G.make_item(iid, 1)
				c["eq"][G.slot_for(it)] = it
			var a := Actor.new()
			a.setup(m, c, m.player.hex, {"face": int(f[2])})
			m._ysort.add_child(a)
			a.position = c0 + Vector2((rx - (widest - 1) * 0.5) * cw, (ry - (list.size() - 1) * 0.5) * ch + float(_arg("up", "52")))
			a._sync_hand(true)
			if f.size() > 4: a.show_hand(f[4])
			if lamp: a.show_lamp(true)
			a._set_frame(int(f[3]))
			if _arg("plain") == "1" and a._hand != null: a._hand.material = null      # without the depth test: what the shader hides
			a.set_process(false)
	m.cam.set_process(false)
	m.set_process(false)
	m.cam.position = c0
	m.cam.zoom = Vector2(zoom, zoom)
	m.cam.reset_smoothing()
	for i in 6: await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("out", "/tmp/grips.png"))
	print("SHOT ", img.get_size())
	get_tree().quit()
