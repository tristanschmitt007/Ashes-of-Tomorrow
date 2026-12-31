extends Node
## Map extension "lakes": draws the ponds and lakes of the map (def["lakes"], scripts/systems/lakes.gd, tools/art_lakes.py).
## The bank and the bed lie on the ground, over the floors and under everything else; the water moves over them
## (shaders/lake.gdshader); reeds, rocks and dead wood stand in the y-sorted layer, in slices one tile deep, so people walk
## behind and in front of them. Rocks that hide a person go see-through like walls do (ext/ambient.gd asks tall()).
const Lakes = preload("res://scripts/systems/lakes.gd")
const TALL := 78.0                      # logical px: slices that a person can disappear behind

var map
var _tall: Array = []                   # what ext/ambient.gd fades: {node, tex, rect, k, reg}

func attach(m) -> void:
	map = m
	for l in map.def.get("lakes", []): _draw_lake(l)

func tall() -> Array:
	return _tall

func _draw_lake(l: Dictionary) -> void:
	var id := String(l["id"])
	var e := Lakes.art(id)
	if e.is_empty(): return
	var k := float(e.get("s", 2))
	var q := k / float(e.get("s0", k))              # low texture detail: the pictures are half as large as the entry says
	var at: Vector2 = map.w2s(float(l["x"]), float(l["y"]))
	var tl := at - Vector2(e["anchor"][0], e["anchor"][1])
	var bank := DB.tex("lakes/%s.png" % id)
	var mask := DB.tex("lakes/%s_w.png" % id)
	var stand := DB.tex("lakes/%s_t.png" % id)
	if bank == null: return
	var root := Node2D.new()
	root.z_index = -12                  # over the ground (-20), under the traces and stains (-10)
	map.add_child(root)
	var s := Sprite2D.new()
	s.centered = false
	s.texture = bank
	s.position = tl
	s.scale = Vector2(1.0 / k, 1.0 / k)
	root.add_child(s)
	if mask != null:
		var wt := Sprite2D.new()
		wt.centered = false
		wt.texture = mask
		wt.position = tl
		wt.scale = Vector2(1.0 / k, 1.0 / k)
		wt.material = DB.water_mat("", String(l.get("look", map.water_look())), "lake")
		root.add_child(wt)
	if stand == null: return
	var g := Node2D.new()
	g.y_sort_enabled = true
	map._ysort.add_child(g)
	var mid := int(l["x"]) + int(l["y"])
	for sl in e["slices"]:
		var key := (mid + int(sl[6]) + 0.5) * 24.0
		var p := Sprite2D.new()
		p.centered = false
		p.texture = stand
		p.region_enabled = true
		p.region_rect = Rect2(sl[0] * q, sl[1] * q, sl[2] * q, sl[3] * q)
		p.position = Vector2(at.x + float(sl[4]), key)
		p.scale = Vector2(1.0 / k, 1.0 / k)
		p.offset = Vector2(0, (at.y + float(sl[5]) - key) * k)
		g.add_child(p)
		if float(sl[3]) * q / k >= TALL:
			_tall.append({"node": p, "tex": stand, "k": k, "rect": Rect2(at + Vector2(sl[4], sl[5]), Vector2(sl[2], sl[3]) * q / k), "reg": Vector2(sl[0], sl[1]) * q, "size": Vector2i.ONE, "def": {}})
