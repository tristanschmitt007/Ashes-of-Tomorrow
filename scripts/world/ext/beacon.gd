extends Node2D
## Map extension "beacon": the lamp of a lighthouse that goes round. A prop with
##   "beacon": {"color": "#ffe9b8", "r": 46, "z": 18.5, "turn": 11.0, "from": 17, "to": 7, "if": "<condition>", "red": [60, 120, "<condition>"]}
## throws two beams from z metres up: a shaft in the air and a patch of light that runs over the ground (r tiles far) and everything on it.
## red = between these two directions (degrees on the ground, 0 = +x, 90 = +y) the glass is red, if the condition holds. Nothing is done by day.
const TICK := 0.5

var map
var _all: Array = []
var _t := 0.0
static var _cone: ImageTexture = null

func attach(m) -> void:
	map = m
	for pd in map.def.get("props", []):
		if pd.get("beacon") is Dictionary: _make(pd)
	set_process(not _all.is_empty())

static func cone() -> ImageTexture:
	## a wedge of light that points to +x, the lamp in the middle of the picture
	if _cone != null: return _cone
	var n := 256
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var v := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0) / (n / 2.0)
			var d := v.length()
			var a := absf(v.angle())
			var e := pow(clampf(1.0 - a / 0.20, 0.0, 1.0), 1.3) * smoothstep(0.03, 0.14, d) * pow(clampf(1.0 - d, 0.0, 1.0), 0.55)
			im.set_pixel(x, y, Color(e, e, e, 1.0))
	_cone = ImageTexture.create_from_image(im)
	return _cone

func _make(pd: Dictionary) -> void:
	var b: Dictionary = pd["beacon"]
	var sz := Vector2i(int(pd.get("w", 1)), int(pd.get("h", 1)))
	var at: Vector2 = map.w2s(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5)
	var flat := Node2D.new()                 # the ground seen from above, pressed flat as everything here: a turn in it runs along the sand
	flat.position = at
	flat.scale = Vector2(1.0, 0.5)
	add_child(flat)
	var air := Node2D.new()
	air.position = at - Vector2(0, float(b.get("z", 18.0)) * 58.8)
	air.scale = flat.scale
	add_child(air)
	var beams: Array = []
	var k := float(b.get("r", 40)) * 67.9 / 128.0      # a tile is 67.9 px wide before it is pressed flat
	for i in 2:
		var l := PointLight2D.new()
		l.texture = cone()
		l.texture_scale = k
		l.rotation = PI * i
		l.blend_mode = Light2D.BLEND_MODE_ADD
		l.range_z_min = -4096
		l.range_z_max = 4096
		flat.add_child(l)
		var s := Polygon2D.new()                 # the shaft, high up in the air: the same wedge, only narrower
		var n := float(cone().get_width())
		s.polygon = PackedVector2Array([Vector2.ZERO, Vector2(n * 0.5, -n * 0.5 * 0.21), Vector2(n * 0.5, n * 0.5 * 0.21)])
		s.uv = PackedVector2Array([Vector2(n, n) * 0.5, Vector2(n, n * (0.5 - 0.5 * 0.21)), Vector2(n, n * (0.5 + 0.5 * 0.21))])
		s.texture = cone()
		s.scale = Vector2(k * 0.9, k * 0.42)
		s.z_index = 45
		s.material = _add_mat()
		s.light_mask = 0
		air.add_child(s)
		beams.append({"light": l, "shaft": s, "off": PI * i})
	_all.append({"b": b, "flat": flat, "beams": beams, "ang": fmod(float(pd["x"]) * 0.7, TAU), "on": 0.0, "want": 0.0, "red": false})

static var _am: CanvasItemMaterial = null
static func _add_mat() -> CanvasItemMaterial:
	if _am == null:
		_am = CanvasItemMaterial.new()
		_am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_am.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _am

func look(o: Dictionary) -> void:
	## is it night, and does it burn?
	var b: Dictionary = o["b"]
	var h := float(int(G.state["time"]) % 1440) / 60.0
	var a := float(b.get("from", 17.5))
	var z := float(b.get("to", 7.0))
	o["want"] = 1.0 if (h >= a or h < z) and (not b.has("if") or bool(G.eval(b["if"]))) else 0.0
	var red = b.get("red")
	o["red"] = red is Array and (red.size() < 3 or bool(G.eval(red[2])))

func _process(dt: float) -> void:
	_t -= dt
	var ask := _t <= 0.0
	if ask: _t = TICK
	for o in _all:
		if ask: look(o)
		o["on"] = move_toward(float(o["on"]), float(o["want"]), dt * 0.5)
		var on: float = o["on"]
		(o["flat"] as Node2D).visible = on > 0.0
		var b: Dictionary = o["b"]
		o["ang"] = fmod(float(o["ang"]) + dt * TAU / float(b.get("turn", 11.0)), TAU)
		for bm in o["beams"]:
			var a := fmod(float(o["ang"]) + float(bm["off"]), TAU)
			var s: Polygon2D = bm["shaft"]
			s.visible = on > 0.0
			if on <= 0.0: continue
			var col := Color(String(b.get("color", "#ffe9b8")))
			if o["red"]:
				var g := rad_to_deg(a)
				var c0 := float(b["red"][0])
				var c1 := float(b["red"][1])
				if g >= c0 and g <= c1: col = Color(1.0, 0.16, 0.10)
			var l: PointLight2D = bm["light"]
			l.rotation = a + PI * 0.25                         # on the ground +x runs down to the right
			l.color = col
			l.energy = 1.15 * on
			s.rotation = l.rotation
			s.modulate = Color(col, 1.0) * (0.42 * on)
