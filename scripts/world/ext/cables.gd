extends Node
## Map extension "cables": what connects one thing with another. A map with the key "cables" gets it:
##   "cables": [{"kind": "cable", "at": [[x, y, h], ..]}, {"kind": "pipe", "at": [..], "r": .1}]
## Points are tiles (with halves), h metres over the ground (default 0). A cable lies in loose bends where it lies on the ground and hangs between two
## points that are up; a pipe is straight, has a light side and stands on short feet. They are drawn on the ground, under everything that stands;
## what goes up beside a thing ("up": true) is drawn among the things, sorted by its lowest point.
const ZPX := 58.8
const INK := Color(0.060, 0.057, 0.052)
const STEEL := Color(0.285, 0.240, 0.205)

var map
var count := 0

func attach(m) -> void:
	map = m
	set_process(false)
	var l: Array = map.def.get("cables", [])
	if l.is_empty(): return
	var root := Node2D.new()
	root.z_index = -11
	map.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = String(map.id).hash()
	for c in l:
		var pts := PackedVector2Array()
		var at: Array = c["at"]
		var pipe := String(c.get("kind", "cable")) == "pipe"
		var low := -INF
		for i in at.size():
			var a := _p(at[i])
			low = maxf(low, MapView.w2s(float(at[i][0]), float(at[i][1])).y)
			if i == 0:
				pts.append(a)
				continue
			if pipe:
				pts.append(a)
				continue
			var b := _p(at[i - 1])
			var n := maxi(2, int(a.distance_to(b) / 9.0))
			var up: bool = maxf(float(at[i][2]) if at[i].size() > 2 else 0.0, float(at[i - 1][2]) if at[i - 1].size() > 2 else 0.0) > 0.3
			var side := (a - b).orthogonal().normalized()
			var k1 := rng.randf_range(-1.0, 1.0) * minf(a.distance_to(b) * 0.10, 16.0)
			var k2 := rng.randf_range(-1.0, 1.0) * minf(a.distance_to(b) * 0.05, 8.0)
			for j in range(1, n + 1):
				var t := float(j) / n
				var q := b.lerp(a, t)
				if up: q.y += a.distance_to(b) * 0.10 * 4.0 * t * (1.0 - t)
				else: q += side * (sin(PI * t) * k1 + sin(TAU * 1.5 * t) * k2) * Vector2(1, 0.6)
				pts.append(q)
		var to: Node2D = root
		var off := Vector2.ZERO
		if c.get("up", false):
			to = Node2D.new()
			to.position = Vector2(0, low + 2.0)
			off = -to.position
			map._ysort.add_child(to)
		var r := float(c.get("r", 0.11 if pipe else 0.030)) * ZPX
		for i in pts.size(): pts[i] += off
		_line(to, pts, r * 2.0 + 2.0, Color(0, 0, 0, 0.30), Vector2(-1.5, r * 0.9))            # its shadow
		_line(to, pts, r * 2.0, (STEEL * 0.50 if pipe else INK * 0.72) + Color(0, 0, 0, 1), Vector2.ZERO)
		_line(to, pts, r * 1.25, STEEL if pipe else INK * 1.7 + Color(0, 0, 0, 1), Vector2(0, -r * 0.30))
		if pipe:
			_line(to, pts, r * 0.30, STEEL * 1.35 + Color(0, 0, 0, 1), Vector2(0, -r * 0.55))
			for i in range(pts.size() - 1): _joints(to, pts[i], pts[i + 1], r)
		count += 1

func _p(a: Array) -> Vector2:
	return MapView.w2s(float(a[0]), float(a[1])) - Vector2(0, (float(a[2]) if a.size() > 2 else 0.0) * ZPX)

func _line(to: Node2D, pts: PackedVector2Array, wide: float, col: Color, off: Vector2) -> void:
	var l := Line2D.new()
	l.points = pts
	l.width = wide + 1.5
	l.default_color = col
	l.position = off
	l.joint_mode = Line2D.LINE_JOINT_ROUND
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	l.texture = _soft()                                                      # soft edges, so that a thin cable does not look like a row of steps
	l.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	to.add_child(l)

func _joints(to: Node2D, a: Vector2, b: Vector2, r: float) -> void:
	## Flanges, one every three metres or so.
	var n := int(a.distance_to(b) / 150.0)
	var d := (b - a).normalized()
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / (n + 1))
		_line(to, PackedVector2Array([q - d * 2.2, q + d * 2.2]), r * 2.9, STEEL * 0.62 + Color(0, 0, 0, 1), Vector2.ZERO)
		_line(to, PackedVector2Array([q - d * 1.2, q + d * 1.2]), r * 2.2, STEEL * 1.15 + Color(0, 0, 0, 1), Vector2(0, -r * 0.4))

static var _tex: GradientTexture2D
static func _soft() -> Texture2D:
	if _tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
		_tex = GradientTexture2D.new()
		_tex.gradient = g
		_tex.width = 4
		_tex.height = 16
		_tex.fill_to = Vector2(0, 1)
	return _tex
