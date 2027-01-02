extends Node
## Map extension "river": a river between banks, lower than the land, that flows, comes down a weir and stands at two levels at a lock.
## Everything runs along +y (down the map to the left). A map with the key "river" gets it; its tiles are "water" as ever (nobody walks there):
##   "river": {"look": "peat",
##     "land":    [[x, y, w, h], ..]                       what stands beside or in the water: it hides what lies behind and below it
##     "sides":   [["op_quay_y", x, y], ..]                walls and banks, drawn under the water: it covers what is below its surface
##     "reaches": [{"rect": [x, y, w, h], "level": -1.75, "run": .8, "foam": 1, "reach": 9, "jet": [x, x], "fade": [0, 3], "under": [y0, y1, .5]}, ..]
##     "weir":    {"x": 10, "y": 17, "w": 12, "h0": -.45, "h1": -1.75, "l": 2.2, "bed": "op_weir_low"}
##     "over":    [["op_cap_y", x, y], ..]                 stones and decks over the water, under everything that stands
##     "float":   [["wh_skiff_a", x, y, level], ..]        boats; they lie on the water of their level and move with it
##     "jets":    [[x, y, level of the hole, level of the water, width, towards +y], ..]   what shoots out of a gate that is shut }
## Levels are metres, 0 is the land. 1 m = 58.8 px upwards. A point that lies lower is drawn lower, so the near bank hides a strip of the water.
const ZPX := 58.8
const BEYOND := 26                      # tiles the river goes on past the edge of the map

var map
var root: Node2D
var boats: Array = []                   # {node, at, k}
var jets: Array = []
var _t := 0.0
var _n := 0

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("river", {})
	if d.is_empty():
		set_process(false)
		return
	root = Node2D.new()
	root.z_index = -12                  # over the ground (-20), under the traces (-10)
	map.add_child(root)
	for s in d.get("sides", []): _piece(root, String(s[0]), float(s[1]), float(s[2]))
	var land: Array = d.get("land", [])
	var look := String(d.get("look", map.water_look()))
	if d.has("weir") and d["weir"].has("bed"): _piece(root, String(d["weir"]["bed"]), float(d["weir"]["x"]), float(d["weir"]["y"]) - 1.0)
	for r in d.get("reaches", []): _reach(r, land, look)
	if d.has("weir"): _weir(d["weir"], land)
	for b in d.get("float", []):
		var s := _piece(root, String(b[0]), float(b[1]), float(b[2]), -float(b[3]) * ZPX)
		if s != null: boats.append({"node": s, "at": s.position, "k": randf() * TAU})
	for s in d.get("over", []): _piece(root, String(s[0]), float(s[1]), float(s[2]))
	for j in d.get("jets", []): _jet(j)
	set_process(not boats.is_empty())

func _process(dt: float) -> void:
	_t += dt
	for b in boats: b["node"].position = b["at"] + Vector2(sin(_t * 0.43 + b["k"]) * 1.1, sin(_t * 0.9 + b["k"]) * 1.3)

static func at(x: float, y: float, h: float) -> Vector2:
	return Vector2((x - y) * 48.0, (x + y) * 24.0 - h * ZPX)

func _block(r: Array, deep: float) -> PackedVector2Array:
	## The outline on the screen of a piece of land that goes down `deep` metres: its top, and the two sides one sees.
	var x0 := float(r[0])
	var y0 := float(r[1])
	var x1 := x0 + float(r[2])
	var y1 := y0 + float(r[3])
	return PackedVector2Array([at(x0, y0, 0), at(x1, y0, 0), at(x1, y0, deep), at(x1, y1, deep), at(x0, y1, deep), at(x0, y1, 0)])

func _mesh(poly: PackedVector2Array, o: Vector2, du: Vector2, dv: Vector2, off: Vector2) -> ArrayMesh:
	## A flat piece of some plane: du, dv are what one metre of its two directions is on the screen; UV = metres + off.
	var ix := Geometry2D.triangulate_polygon(poly)
	if ix.is_empty(): return null
	var inv := Transform2D(du, dv, o).affine_inverse()
	var uv := PackedVector2Array()
	for p in poly: uv.append(inv * p + off)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = poly
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _seen(poly: PackedVector2Array, land: Array, deep: float) -> Array:
	## What is left of it when the land in front has been taken away. Its sides count down to where the water stands.
	var out := [poly]
	for r in land:
		var l := _block(r, deep)
		var nxt := []
		for p in out: nxt.append_array(Geometry2D.clip_polygons(p, l).filter(func(q): return not Geometry2D.is_polygon_clockwise(q) == not Geometry2D.is_polygon_clockwise(p)))
		out = nxt
	return out

func _reach(r: Dictionary, land: Array, look: String) -> void:
	var q: Array = r["rect"]
	var h := float(r.get("level", -0.45))
	var x0 := float(q[0])
	var y0 := float(q[1])
	var x1 := x0 + float(q[2])
	var y1 := y0 + float(q[3])
	var m := DB.water_mat("", look, "river").duplicate() as ShaderMaterial
	var b: Array = r.get("banks", [x0, x1])      # the sides of the river, where a reach is only a part of its width
	m.set_shader_parameter("body", Vector4(float(b[0]), float(b[1]), y0, y1))
	for k in ["run", "foam", "reach"]:
		if r.has(k): m.set_shader_parameter(k, float(r[k]))
	for k in ["jet", "fade"]:
		if r.has(k): m.set_shader_parameter(k, Vector2(float(r[k][0]), float(r[k][1])))
	if r.has("under"): m.set_shader_parameter("under", Vector4(float(r["under"][0]), float(r["under"][1]), float(r["under"][2]), 0))
	for p in _seen(PackedVector2Array([at(x0, y0, h), at(x1, y0, h), at(x1, y1, h), at(x0, y1, h)]), land, h):
		_show(_mesh(p, at(0, 0, h), Vector2(48, 24), Vector2(-48, 24), Vector2.ZERO), m)
	_n += 1
	DB._water_mats["river:%s:%d" % [map.id, _n]] = m      # so that rain and frost reach it like every other water (DB.water_rain, DB.water_ice)

func _show(mesh: ArrayMesh, mat: ShaderMaterial) -> MeshInstance2D:
	if mesh == null: return null
	var mi := MeshInstance2D.new()
	mi.mesh = mesh
	mi.material = mat
	root.add_child(mi)
	return mi

func _weir(w: Dictionary, land: Array) -> void:
	var x := float(w["x"])
	var y := float(w["y"])
	var wide := float(w["w"])
	var h0 := float(w["h0"])
	var h1 := float(w["h1"])
	var l := float(w["l"])
	var slope := sqrt(l * l + (h0 - h1) * (h0 - h1))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/river_fall.gdshader")
	m.set_shader_parameter("noise_tex", DB.floor_noise())
	m.set_shader_parameter("len", slope)
	for p in _seen(PackedVector2Array([at(x, y, h0), at(x + wide, y, h0), at(x + wide, y + l, h1), at(x, y + l, h1)]), land, h1):
		_show(_mesh(p, at(x, y, h0), Vector2(48, 24), (at(x, y + l, h1) - at(x, y, h0)) / slope, Vector2.ZERO), m)

func _jet(j: Array) -> void:
	## A thick stream out of a sluice: it stands in the picture of the gate, so it is sorted just in front of it.
	var x := float(j[0])
	var y := float(j[1])
	var w := float(j[4]) * 0.5
	var far := float(j[5])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/river_jet.gdshader")
	m.set_shader_parameter("noise_tex", DB.floor_noise())
	m.set_shader_parameter("seed", x)
	var key: float = map.w2s(x, y + float(j[6]) if j.size() > 6 else y).y
	var mi := MeshInstance2D.new()
	var n := 10
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in n + 1:
		var t := float(i) / n
		var h := lerpf(float(j[2]), float(j[3]), t * t)                       # it shoots forward, and then it falls
		var c := Vector2(x, y + far * t)
		var g := w * (0.9 + 0.5 * t)
		v.append(at(c.x - g, c.y, h) - Vector2(0, key))
		v.append(at(c.x + g, c.y, h) - Vector2(0, key))
		uv.append(Vector2(0, t))
		uv.append(Vector2(1, t))
		if i < n: ix.append_array(PackedInt32Array([i * 2, i * 2 + 1, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var me := ArrayMesh.new()
	me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = me
	mi.material = m
	mi.position = Vector2(0, key)
	map._ysort.add_child(mi)
	jets.append(mi)

func _piece(to: Node2D, id: String, x: float, y: float, down := 0.0) -> Sprite2D:
	var me: Dictionary = DB.manifests["props"].get(id, {})
	var tex := DB.tex("props/%s.png" % id)
	if tex == null or me.is_empty(): return null
	var s := Sprite2D.new()
	var k := float(me.get("s", 1))
	s.centered = false
	s.texture = tex
	s.scale = Vector2.ONE / k
	s.position = at(x + float(me["size"][0]) * 0.5, y + float(me["size"][1]) * 0.5, 0) + Vector2(0, down) - Vector2(me["anchor"][0], me["anchor"][1])
	to.add_child(s)
	return s
