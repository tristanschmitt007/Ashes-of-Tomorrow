extends Node
## Map extension "height": a town in the crowns of trees. The map is void with islands of planks (floor "wood_planks"); this draws what the
## islands are made of and what lies below them. A map with the key "height" gets it:
##   "height": {"drop": 17, "decks": [[x, y, "a_x"], ..], "edges": [[x, y, "a_x"], ..], "bridges": [[x, y, "x"], ..], "trunks": [[x, y, "a"], ..]}
##   decks are 4 x 4 tiles (gw_deck_*), edges are what hangs under their two near sides (gw_edge_*_low), bridges 4 x 2 (gw_bridge_*_deck),
##   trunks 5 x 5: the fir goes on down from there (gw_up_*_low). Railings, trunks above the planks and houses are props of the map.
## From below: the floor of the forest, other trees, two banks of mist that drift between them, the trunks and the undersides, then the planks.
## Nothing here moves with the camera on its own: the picture has no perspective, so what is deep simply lies further down on the screen.
## Maps with this key have no land beyond their edge (ext/flora.gd leaves them alone).
const TREES := [["tree_spruce_black", 5.0], ["tree_spruce", 4.0], ["tree_pine_green", 1.6], ["tree_beech", 1.4]]
const RING := 34                         # tiles of forest beyond the edge of the map
const STEP := 4.6                        # one tree to a square of this size
const HAZE := Color(0.150, 0.190, 0.170)

var map
var _root: Node2D

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("height", {})
	set_process(false)
	if d.is_empty(): return
	var drop := float(d.get("drop", 17.0)) * 58.8
	_root = _layer(-34, 0)
	_sheet(-35, 0.0, Vector2.ZERO)
	_forest(d, drop)
	_sheet(-32, 0.42, Vector2(0.0060, -0.0022))
	var low := _layer(-28, 1)
	for t in d.get("trunks", []): _piece(low, "gw_up_%s_low" % t[2], int(t[0]), int(t[1]))
	_sheet(-26, 0.24, Vector2(-0.0044, 0.0036))
	var under := _layer(-13, 1)
	for e in d.get("edges", []): _piece(under, "gw_edge_%s_low" % e[2], int(e[0]), int(e[1]))
	var deck := _layer(-12, 1)
	for b in d.get("bridges", []): _piece(deck, "gw_bridge_%s_deck" % b[2], int(b[0]), int(b[1]))
	for k in d.get("decks", []): _piece(deck, "gw_deck_%s" % k[2], int(k[0]), int(k[1]))

func _layer(z: int, lit: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	n.light_mask = lit
	map.add_child(n)
	return n

func _piece(to: Node2D, name: String, x: int, y: int) -> void:
	var me: Dictionary = DB.manifests["props"].get(name, {})
	var tex := DB.tex("props/%s.png" % name)
	if tex == null or me.is_empty(): return
	var s := Sprite2D.new()
	var k := float(me.get("s", 1))
	s.centered = false
	s.texture = tex
	s.scale = Vector2.ONE / k
	s.light_mask = to.light_mask
	s.position = MapView.w2s(x + float(me["size"][0]) * 0.5, y + float(me["size"][1]) * 0.5) - Vector2(me["anchor"][0], me["anchor"][1])
	to.add_child(s)

func _sheet(z: int, mist: float, drift: Vector2) -> void:
	var p := Polygon2D.new()
	var c := MapView.w2s(map.w * 0.5, map.h * 0.5)
	var far: float = (map.w + map.h) * 48.0 + 6000.0
	p.polygon = PackedVector2Array([c + Vector2(-far, -far), c + Vector2(far, -far), c + Vector2(far, far), c + Vector2(-far, far)])
	p.z_index = z
	p.light_mask = 0
	p.texture = DB.tex("floors/forest_floor.png")
	p.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/height_floor.gdshader")
	mt.set_shader_parameter("noise_tex", DB.floor_noise())
	mt.set_shader_parameter("moss_tex", DB.tex("floors/moss.png"))
	mt.set_shader_parameter("haze", HAZE)
	mt.set_shader_parameter("mist", mist)
	mt.set_shader_parameter("drift", drift)
	p.material = mt
	map.add_child(p)

func _forest(d: Dictionary, drop: float) -> void:
	## The other trees: their tips end a few metres below the planks. The same map has the same forest every time.
	var rng := RandomNumberGenerator.new()
	rng.seed = String(map.id).hash()
	var sum := 0.0
	for t in TREES: sum += float(t[1])
	var mats := {}
	var y := -float(RING)
	while y < map.h + RING:
		var x := -float(RING) + rng.randf() * STEP
		while x < map.w + RING:
			var p := Vector2(x + rng.randf_range(-1.5, 1.5), y + rng.randf_range(-1.5, 1.5))
			var r := rng.randf() * sum
			var flip := rng.randf() < 0.5
			var big := rng.randf_range(0.86, 1.16)
			var thin := rng.randf() < 0.16                    # a clearing here and there
			x += STEP
			if thin or _near_trunk(d, p): continue
			var nm := ""
			for t in TREES:
				r -= float(t[1])
				if r <= 0.0 or t == TREES[-1]:
					nm = t[0]
					break
			var me: Dictionary = DB.manifests["props"].get(nm, {})
			var tex := DB.tex("props/%s.png" % nm)
			if tex == null or me.is_empty(): continue
			if not mats.has(nm):
				var mt := ShaderMaterial.new()
				mt.shader = load("res://shaders/height_tree.gdshader")
				mt.set_shader_parameter("haze", HAZE)
				mats[nm] = mt
			var s := Sprite2D.new()
			var k := float(me.get("s", 1))
			s.centered = false
			s.texture = tex
			s.scale = Vector2(-big if flip else big, big) / k
			s.light_mask = 0
			s.material = mats[nm]
			s.position = MapView.w2s(p.x, p.y) + Vector2(0, drop) - Vector2(float(me["anchor"][0]) * (-big if flip else big), float(me["anchor"][1]) * big)
			_root.add_child(s)
		y += STEP

func _near_trunk(d: Dictionary, p: Vector2) -> bool:
	for t in d.get("trunks", []):
		if p.distance_to(Vector2(float(t[0]) + 2.5, float(t[1]) + 2.5)) < 5.0: return true
	return false
