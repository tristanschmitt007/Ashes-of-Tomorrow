extends Node
## Picture of every water of data/water.json on a small made-up pond, side by side (no map, a few seconds):
##   godot --path . --resolution 1600x900 -- --test=shot_water --out=/tmp/w.png [--looks=clear,swamp] [--zoom=1] [--rain=1] [--night=1]
const Ground = preload("res://scripts/world/ground.gd")
const POND := ["............", "...wwww.....", "..wwwwwww...", ".wwwwwwwww..", ".wwwwwwwwww.", ".wwwwwwwwww.", "..wwwwwwwww.", "...wwwwwww..", "....wwwww...", "......w..w..", "............", "............"]
var main

func _arg(n: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n): return a.substr(n.length() + 3)
	return d

func _ready() -> void:
	for c in main.get_children():
		if c != self and c is CanvasItem: c.visible = false
	var looks: Array = DB.water_data()["looks"].keys()
	if _arg("looks") != "": looks = Array(_arg("looks").split(","))
	var grounds := {"muddy": "dirt", "peat": "forest_floor", "swamp": "swamp_mud", "sea": "sand_wet", "pond": "grass_lush", "clear": "alpine_rock", "toxic": "ash", "toxic_deep": "ash", "sewage": "concrete_cracked"}
	var root := Node2D.new()
	add_child(root)
	if _arg("night", "0") == "1":
		var cm := CanvasModulate.new()
		cm.color = Color(0.2, 0.235, 0.36)
		root.add_child(cm)
	var cols := 3
	var z := float(_arg("zoom", "0.45"))
	DB.water_rain(float(_arg("rain", "0")))
	for i in looks.size():
		var gr := String(grounds.get(looks[i], "dirt"))
		var at := func(x: int, y: int) -> String:
			if x < 0 or y < 0 or x >= 12 or y >= 12: return ""
			return "water" if POND[y][x] == "w" else gr
		var res := Ground.build(0, 0, 12, 12, MapView.FLOOR_ORDER, MapView.HARD, at, func(_x, _y): return false)
		var n := Node2D.new()
		n.scale = Vector2.ONE * z
		n.position = Vector2(270 + (i % cols) * 530, 8 + (i / cols) * 295) if looks.size() > 1 else Vector2(800, 450 - 288 * z)
		root.add_child(n)
		for ps in [["base", false], ["over", false], ["water", true]]:
			for ft in res[ps[0]]:
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = res[ps[0]][ft][0]
				arr[Mesh.ARRAY_TEX_UV] = res[ps[0]][ft][1]
				arr[Mesh.ARRAY_COLOR] = res[ps[0]][ft][2]
				var m := ArrayMesh.new()
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var mi := MeshInstance2D.new()
				mi.mesh = m
				mi.texture = DB.tex("floors/%s.png" % ft)
				mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
				mi.material = DB.water_mat("water", looks[i]) if ps[1] else DB.floor_mat(ft)
				n.add_child(mi)
	await get_tree().create_timer(float(_arg("wait", "0.6"))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_arg("out", "/tmp/shot.png"))
	print("SHOT ", _arg("out", "/tmp/shot.png"))
	get_tree().quit()
