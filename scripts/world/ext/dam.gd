extends Node
## Map extension "dam": a wall twenty-five metres high, seen from its crest downwards or from its foot upwards (Talsperre Kaltwasser), and the
## water that comes down it. A map with the key "dam" gets it, everything in it may be left out:
##   "face": [[prop, x, y], ..]     pieces of wall or rock, set with their near edge at (x, y); they lie under the floor and everything on it
##   "deep": {"drop": 25, "things": [[prop, x, y] | ["roof:<file>", x, y], ..], "river": [[x, y], ..]}
##        the map ends in the air along its front edges: below it lie a wood, a river and a few roofs, and mist that gets thicker downwards.
##        ext/flora.gd draws no land and no haze beyond the edges s and e of such a map (see `open_edges`).
##   "falls": [{"id", "x", "y", "w", "top", "foot", "slope", "lean", "flow", "if"}]
##        water on a slope w metres wide with its middle at x: from height `top` to `foot` (metres; y = where the slope has height 0),
##        every metre down it comes `slope` metres forward, the first `lean` metres hang straight. flow 0..1: threads .. a sheet.
##   "foam": [{"x", "y", "w", "h", "flow", "if"}]      white water running off in +y, thinning out on its way
##   "spray": [{"x", "y", "r", "e", "if"}]             the cloud that stands over it
##   "ropes": [[x0, y0, h0, x1, y1, h1, sag], ..]      cables and lines in the air
##   "rotors": [{"x", "y", "h", "r", "spokes", "speed", "line", "if"}]      the crown of a machine, turning; line = the y it is sorted by
##   "bell": {"if", "sfx", "every": [s, s], "db", "at": [x, y]}            something that rings out there, now and then
## "flow" may be a number or a list [[condition, number], .., number]: the first condition that holds decides.
const Z := 58.8
const RING := 40
const FACE := -27
const NIGHT := [0.80, 0.25]

var map
var _glow: Array = []
var _mats: Array = []
var _root: Node2D
var _rotors: Array = []                 # {node, speed, r, n}
var _bell: Dictionary = {}
var _ring := 0.0
var _dark := -1.0
var _t := 0.0

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("dam", {})
	set_process(false)
	if d.is_empty(): return
	_root = Node2D.new()
	map.add_child(_root)
	if d.has("deep"): _deep(d["deep"])
	var face := _layer(FACE if d.has("deep") else -14, 1)
	for p in d.get("face", []): _piece(face, String(p[0]), float(p[1]), float(p[2]), 0.0)
	var wet := _layer((FACE if d.has("deep") else -14) + 1, 1)
	for f in d.get("falls", []): _fall(wet, f)
	if d.has("deep"): _mist(-25, 0.62, Vector2(-0.0044, 0.0036), true)
	var ground := _layer(-11, 1)
	for f in d.get("foam", []): _foam(ground, f)
	var air := _layer(30, 0)
	for f in d.get("spray", []): _spray(air, f)
	for r in d.get("ropes", []): _rope(air, r)
	for r in d.get("rotors", []):
		if _on(r): _rotor(r)
	if d.has("bare") and map.ext.has("sky"): map.ext["sky"].bare(d["bare"])
	_bell = d.get("bell", {})
	_ring = randf_range(8.0, 30.0)
	set_process(not _glow.is_empty() or not _bell.is_empty() or not _rotors.is_empty())

static func value(v) -> float:
	## A number, or the first of [[condition, number], .., number] that holds.
	if not (v is Array): return float(v)
	for q in v:
		if not (q is Array): return float(q)
		if bool(G.eval(String(q[0]))): return float(q[1])
	return 0.0

func _layer(z: int, lit: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	n.light_mask = lit
	_root.add_child(n)
	return n

func _piece(to: Node2D, name: String, x: float, y: float, down: float) -> void:
	var cat := "props"
	var file := name
	if name.begins_with("roof:"):
		cat = "roofs"
		file = name.substr(5)
	var me: Dictionary = DB.manifests[cat].get(file, {})
	var tex := DB.tex("%s/%s.png" % [cat, file])
	if tex == null or me.is_empty(): return
	var s := Sprite2D.new()
	var k := float(me.get("s", 1))
	s.centered = false
	s.texture = tex
	s.scale = Vector2.ONE / k
	s.light_mask = to.light_mask
	s.position = MapView.w2s(x, y) - Vector2(me["anchor"][0], me["anchor"][1]) + Vector2(0, down)
	to.add_child(s)
	var gl := DB.tex("%s/%s_glow.png" % [cat, file]) if ResourceLoader.exists("res://assets/%s/%s_glow.png" % [cat, file]) else null
	if gl == null: return
	var g := Sprite2D.new()
	var mt := CanvasItemMaterial.new()
	mt.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	mt.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	g.centered = false
	g.texture = gl
	g.scale = s.scale * (float(tex.get_width()) / maxf(1.0, gl.get_width()))
	g.light_mask = 0
	g.material = mt
	g.position = s.position
	g.visible = false
	to.add_child(g)
	_glow.append(g)

# ---------------------------------------------------------------- what lies below
func _deep(d: Dictionary) -> void:
	var drop := float(d.get("drop", 25.0)) * Z
	_sheet(-36)
	var low := _layer(-35, 0)
	if d.has("river"):
		var pts := PackedVector2Array()
		for q in d["river"]: pts.append(MapView.w2s(float(q[0]), float(q[1])) + Vector2(0, drop))
		var p := Polygon2D.new()
		p.polygon = pts
		p.color = Color(0.105, 0.150, 0.150)
		p.light_mask = 0
		low.add_child(p)
	_wood(d, drop, _layer(-34, 0))
	var things := _layer(-33, 0)
	things.modulate = Color(0.62, 0.68, 0.70)
	for t in d.get("things", []): _piece(things, String(t[0]), float(t[1]), float(t[2]), drop)
	_mist(-32, 0.55, Vector2(0.0060, -0.0022), false)

func _sheet(z: int) -> void:
	var p := Polygon2D.new()
	p.polygon = _far()
	p.z_index = z
	p.light_mask = 0
	p.texture = DB.tex("floors/forest_floor.png")
	p.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/height_floor.gdshader")
	mt.set_shader_parameter("noise_tex", DB.floor_noise())
	mt.set_shader_parameter("moss_tex", DB.tex("floors/moss.png"))
	mt.set_shader_parameter("haze", HAZE)
	p.material = mt
	_root.add_child(p)

const HAZE := Color(0.215, 0.245, 0.262)
const TREES := [["tree_spruce_black", 5.0], ["tree_spruce", 4.0], ["tree_fir_young", 1.5], ["tree_pine_green", 1.0]]

func _far() -> PackedVector2Array:
	var c := MapView.w2s(map.w * 0.5, map.h * 0.5)
	var far: float = (map.w + map.h) * 48.0 + 6000.0
	return PackedVector2Array([c + Vector2(-far, -far), c + Vector2(far, -far), c + Vector2(far, far), c + Vector2(-far, far)])

func _wood(d: Dictionary, drop: float, to: Node2D) -> void:
	## Only where the map itself does not cover it: a tree for every square of 5 metres of the valley floor.
	var rng := RandomNumberGenerator.new()
	rng.seed = String(map.id).hash()
	var poly := PackedVector2Array()
	for q in d.get("river", []): poly.append(Vector2(float(q[0]), float(q[1])))
	var open: Array = d.get("open", [])
	var mats := {}
	var steps := int(round(drop / 48.0))
	var y := -float(steps)
	while y < map.h + 8:
		var x := -float(steps) + rng.randf() * 5.0
		while x < map.w + 8:
			var p := Vector2(x + rng.randf_range(-1.7, 1.7), y + rng.randf_range(-1.7, 1.7))
			var nm := String(TREES[rng.rand_weighted(PackedFloat32Array([5.0, 4.0, 1.5, 1.0]))][0])
			var flip := rng.randf() < 0.5
			var big := rng.randf_range(0.84, 1.16)
			x += 5.0
			var t := Vector2i(int(p.x) + steps, int(p.y) + steps)
			if map.inside(t) and String(map.floor_type[map.ti(t)]) != "": continue
			if poly.size() > 2 and (Geometry2D.is_point_in_polygon(p, poly) or Geometry2D.is_point_in_polygon(p + Vector2(2, 2), poly)): continue
			if open.any(func(r): return Rect2(r[0], r[1], r[2], r[3]).has_point(p)): continue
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
			to.add_child(s)
		y += 5.0

func _mist(z: int, e: float, drift: Vector2, by_depth: bool) -> void:
	## A bank of haze. by_depth: none at the edge one looks over, and thicker the further down the picture goes.
	var p := Polygon2D.new()
	p.polygon = _far()
	p.z_index = z
	p.light_mask = 0
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/dam_mist.gdshader")
	mt.set_shader_parameter("noise_tex", DB.floor_noise())
	mt.set_shader_parameter("haze", HAZE)
	mt.set_shader_parameter("mist", e)
	mt.set_shader_parameter("drift", drift)
	if by_depth:
		mt.set_shader_parameter("down_tex", _down())
		mt.set_shader_parameter("size", Vector2(map.w, map.h))
		mt.set_shader_parameter("ring", float(RING))
	else: mt.set_shader_parameter("flat_", 1.0)
	p.material = mt
	_root.add_child(p)

func _down() -> ImageTexture:
	## For every tile of air: how far below the land above it in the picture it is (0 at the edge, 1 from 34 tiles on).
	var w: int = map.w + 2 * RING
	var h: int = map.h + 2 * RING
	var a := PackedFloat32Array()
	a.resize(w * h)
	for y in h:
		for x in w:
			var t := Vector2i(x - RING, y - RING)
			var land: bool = map.inside(t) and String(map.floor_type[map.ti(t)]) != ""
			a[y * w + x] = 0.0 if land else minf(1.0, (a[(y - 1) * w + x - 1] if x > 0 and y > 0 else 1.0) + 1.0 / 34.0)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, a.to_byte_array())
	img.convert(Image.FORMAT_R8)
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- water
func _mesh(to: Node2D, pts: Array, uvs: Array, shader: String, par: Dictionary) -> ShaderMaterial:
	## A strip of quads: pts and uvs in pairs, left and right.
	var v := PackedVector2Array()
	var u := PackedVector2Array()
	for i in range(0, pts.size() - 2, 2):
		for k in [0, 1, 2, 1, 3, 2]:
			v.append(pts[i + k])
			u.append(uvs[i + k])
	var ar := []
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX] = v
	ar[Mesh.ARRAY_TEX_UV] = u
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
	var n := MeshInstance2D.new()
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/%s.gdshader" % shader)
	mt.set_shader_parameter("noise_tex", DB.floor_noise())
	for k in par: mt.set_shader_parameter(k, par[k])
	n.mesh = me
	n.material = mt
	n.light_mask = to.light_mask
	to.add_child(n)
	return mt

func _on(f: Dictionary) -> bool: return not f.has("if") or bool(G.eval(String(f["if"])))

func _fall(to: Node2D, f: Dictionary) -> void:
	var flow := value(f.get("flow", 0.6))
	if not _on(f) or flow <= 0.0: return
	var top := float(f["top"])
	var foot := float(f["foot"])
	var w := float(f.get("w", 9.6)) * 0.5
	var sl := float(f.get("slope", 0.3))
	var lean := float(f.get("lean", 0.0))
	var pts: Array = []
	var uvs: Array = []
	var n := 16
	for i in n + 1:
		var h := lerpf(top, foot, float(i) / n)
		var z := maxf(0.0, -h - lean) * sl if top <= 0.0 else -h * sl      # seen from above: height 0 is the crest; from below: it is the ground
		for s in [-1.0, 1.0]:
			pts.append(MapView.w2s(float(f["x"]) + s * w, float(f["y"]) + z + 0.16) - Vector2(0, h * Z))
			uvs.append(Vector2((s + 1.0) * w, top - h))
	_mats.append(_mesh(to, pts, uvs, "dam_fall", {"flow": flow, "len": top - foot, "wide": w * 2.0, "fade": 1.0 if top <= 0.0 else 0.0}))

func _foam(to: Node2D, f: Dictionary) -> void:
	var flow := value(f.get("flow", 0.6))
	if not _on(f) or flow <= 0.0: return
	var x := float(f["x"])
	var y := float(f["y"])
	var w := float(f["w"])
	var h := float(f["h"])
	_mats.append(_mesh(to, [MapView.w2s(x, y), MapView.w2s(x + w, y), MapView.w2s(x, y + h), MapView.w2s(x + w, y + h)], [Vector2(0, 0), Vector2(w, 0), Vector2(0, h), Vector2(w, h)],
		"dam_foam", {"flow": flow, "size": Vector2(w, h), "seed": x * 0.137}))

func _spray(to: Node2D, f: Dictionary) -> void:
	var e := value(f.get("e", 0.6))
	if not _on(f) or e <= 0.0: return
	var c := MapView.w2s(float(f["x"]), float(f["y"]))
	var r := float(f.get("r", 6.0)) * 48.0
	_mats.append(_mesh(to, [c + Vector2(-r, -r * 0.95), c + Vector2(r, -r * 0.95), c + Vector2(-r, r * 0.35), c + Vector2(r, r * 0.35)], [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)], "dam_spray", {"e": e, "seed": c.x * 0.001}))

func _rope(to: Node2D, r: Array) -> void:
	var a := MapView.w2s(float(r[0]), float(r[1])) - Vector2(0, float(r[2]) * Z)
	var b := MapView.w2s(float(r[3]), float(r[4])) - Vector2(0, float(r[5]) * Z)
	var sag := float(r[6]) * Z if r.size() > 6 else 40.0
	var l := Line2D.new()
	var pts := PackedVector2Array()
	for i in 25:
		var t := i / 24.0
		pts.append(a.lerp(b, t) + Vector2(0, sag * 4.0 * t * (1.0 - t)))
	l.points = pts
	l.width = 2.0
	l.default_color = Color(0.07, 0.07, 0.075, 0.85)
	l.antialiased = true
	l.light_mask = 0
	to.add_child(l)

func _rotor(r: Dictionary) -> void:
	## A ring of brass marks on a crown that one looks down on: a circle, half as high as it is wide.
	var y := MapView.w2s(float(r["x"]), float(r["line"])).y if r.has("line") else MapView.w2s(float(r["x"]), float(r["y"])).y
	var at := MapView.w2s(float(r["x"]), float(r["y"])) - Vector2(0, float(r["h"]) * Z)
	var n := Node2D.new()
	n.position = Vector2(at.x, y)
	var R_ := float(r.get("r", 0.8)) * 67.9                                        # a metre on the ground is as long as this across the picture
	var spokes := int(r.get("spokes", 6))
	for i in spokes:
		var l := Line2D.new()
		l.width = 3.0 if i > 0 else 4.5
		l.default_color = Color(0.50, 0.38, 0.17, 0.9) if i > 0 else Color(0.74, 0.60, 0.30)
		l.points = PackedVector2Array([Vector2.ZERO, Vector2.ONE])
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		n.add_child(l)
	map._ysort.add_child(n)
	_rotors.append({"node": n, "speed": float(r.get("speed", 2.6)), "r": R_, "up": at.y - y, "a": randf() * TAU})

func _turn(dt: float) -> void:
	for q in _rotors:
		if not is_instance_valid(q["node"]): continue
		q["a"] = fposmod(float(q["a"]) + dt * float(q["speed"]), TAU)
		var kids: Array = q["node"].get_children()
		for i in kids.size():
			var a: float = float(q["a"]) + TAU * i / kids.size()
			var d := Vector2(cos(a), sin(a) * 0.5) * float(q["r"])
			kids[i].set_point_position(0, d * 0.52 + Vector2(0, float(q["up"])))
			kids[i].set_point_position(1, d * 0.90 + Vector2(0, float(q["up"])))

func _ding(dt: float) -> void:
	## The drowned belfry: it rings when there is air round the bell, and the louder the nearer one stands.
	_ring -= dt
	if _ring > 0.0: return
	_ring = randf_range(float(_bell["every"][0]), float(_bell["every"][1]))
	if map.player == null or map.in_combat or (_bell.has("if") and not bool(G.eval(String(_bell["if"])))): return
	var far := Vector2(map.player.hex).distance_to(Vector2(float(_bell["at"][0]), float(_bell["at"][1])))
	if far < 120.0: Audio.sfx(String(_bell["sfx"]), 0.03, float(_bell.get("db", -18)) - far * 0.06)

# ---------------------------------------------------------------- lamps on the wall
func _process(dt: float) -> void:
	if not _rotors.is_empty(): _turn(dt)
	if not _bell.is_empty(): _ding(dt)
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var k := clampf((float(NIGHT[0]) - map.daylight()) / float(NIGHT[1]), 0.0, 1.0)
	if map.def["dam"].has("lamps_if") and not bool(G.eval(String(map.def["dam"]["lamps_if"]))): k = 0.0
	if absf(k - _dark) < 0.01: return
	_dark = k
	for g in _glow:
		g.visible = k > 0.01
		g.modulate = Color(1, 1, 1, k)

func count() -> int: return _mats.size()
