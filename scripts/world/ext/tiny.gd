extends Node
## Map extension "tiny": what flits and glides, drawn with a few lines and no pictures. Reach it with G.mapview.ext["tiny"].
##   moths   round lamps that burn outdoors at night, not in the cold, not in rain or a storm
##   bats    one or two cross the picture now and then: outdoors at night, and under the ground where it drips
##   fish    dark backs under the surface of ponds, lakes and harbours; they dart off when somebody walks along the bank, and now and then one
##           comes up and leaves a ring. None where the water is foul or frozen.
## Nothing of this is saved. Public: moths, bats, shoals, send_bat(), lamps_near(), BARREN (biomes without any of it).
const BARREN := ["deadzone", "snowfield", "glass"]
const FOUL := ["sewage", "toxic", "acid", "sludge", "tar", "ice"]
const MAX_LAMPS := 9

static var ambient := true             # false in automated runs (scripts/main.gd)

var map
var rng := RandomNumberGenerator.new()
var moths: Array = []                  # {at (px), n, seed}: lamps with moths round them now
var bats: Array = []                   # {p (px), v, ph, z, k}
var shoals: Array = []                 # {c (tiles), tiles {}, fish [], r}
var _pool := {}                        # water tiles with water on all sides
var _t := 0.0
var _now := 0.0
var _bat_at := 4.0
var _ring_at := 3.0
var _rings: Array = []                 # {p (tiles), t}
var _air: _Air
var _wet: _Wet
var _alive := false
var _bats_here := false

class _Air extends Node2D:
	var o
	func _draw() -> void:
		for m in o.moths:
			for i in int(m["n"]):
				var s := float(m["seed"]) + i * 7.31
				var t: float = o._now
				var r: float = 9.0 + 15.0 * (0.5 + 0.5 * sin(t * (0.55 + 0.21 * i) + s))
				var a: float = t * (2.3 + 0.37 * i) * (1.0 if i % 2 == 0 else -1.0) + s + 0.9 * sin(t * 3.1 + s)
				var p: Vector2 = m["at"] + Vector2(cos(a) * r, sin(a) * r * 0.62 + 5.0 * sin(t * 5.3 + s * 2.0))
				var w: float = 2.4 * (0.35 + 0.65 * absf(sin(t * 31.0 + s)))
				var near: float = clampf(1.25 - r / 30.0, 0.35, 1.0)
				var c := Color(1.0, 0.95, 0.8, 0.85 * near)
				draw_line(p - Vector2(w, 0.9), p, c, 1.5)
				draw_line(p, p + Vector2(w, -0.9), c, 1.5)
		for b in o.bats:
			var p: Vector2 = b["p"]
			var k: float = b["k"]
			var f: float = sin(float(b["ph"]) * TAU)
			var d: Vector2 = (b["v"] as Vector2).normalized()
			var side := Vector2(-d.y, d.x * 0.6) * k
			var tip := Vector2(0, -5.5 * f * k)
			var c := Color(0.045, 0.042, 0.055, 0.94)
			draw_line(p - d * 2.6 * k, p + d * 3.0 * k, c, 2.8 * k)
			for s in [-1.0, 1.0]:
				var mid: Vector2 = p + side * 5.0 * s + tip * 0.8
				var end: Vector2 = p + side * 10.5 * s + tip * (0.1 if f > 0.0 else 1.25) - d * 2.0 * k
				# two triangles of its own: at some beats the four points lie on one line, and a polygon cannot be cut up then
				for w in [[p + d * 2.0 * k, mid + d * 1.6 * k, mid - d * 2.6 * k], [mid + d * 1.6 * k, end, mid - d * 2.6 * k]]:
					draw_primitive(PackedVector2Array(w), PackedColorArray([c, c, c]), PackedVector2Array())

class _Wet extends Node2D:
	var o
	func _draw() -> void:
		for s in o.shoals:
			for f in s["fish"]:
				var d: Vector2 = Vector2.from_angle(f["a"])
				var n := Vector2(-d.y, d.x)
				var l: float = f["l"]
				var wag: float = sin(float(f["ph"]) * TAU) * l * 0.16
				var q: Vector2 = f["p"]
				var pts := PackedVector2Array()
				for e in [[0.5, 0.0, 0.0], [0.32, 0.09, 0.0], [0.05, 0.125, 0.1], [-0.28, 0.05, 0.5], [-0.5, 0.12, 1.15], [-0.44, 0.0, 0.95], [-0.5, -0.12, 1.15], [-0.28, -0.05, 0.5], [0.05, -0.125, 0.1], [0.32, -0.09, 0.0]]:
					var w: Vector2 = q + d * l * float(e[0]) + n * (l * float(e[1]) + wag * float(e[2]))
					pts.append(MapView.w2s(w.x, w.y))
				draw_colored_polygon(pts, Color(0.02, 0.035, 0.03, float(f["dim"])))
		for r in o._rings:
			var g: Vector2 = MapView.w2s(r["p"].x, r["p"].y)
			for k in 2:
				var u: float = (float(r["t"]) - k * 0.28) / 1.7
				if u <= 0.0 or u >= 1.0: continue
				draw_set_transform(g, 0.0, Vector2(1.0, 0.5))
				draw_arc(Vector2.ZERO, 3.0 + 25.0 * u, 0.0, TAU, 28, Color(0.86, 0.93, 0.95, 0.3 * (1.0 - u)), 1.5)
				draw_set_transform(Vector2.ZERO)

func attach(m) -> void:
	map = m
	rng.seed = hash("%s:%d:tiny" % [String(map.id), G.day()])
	var biome := String(map.def.get("biome", DB.regions.get(String(map.def.get("region", "")), {}).get("biome", "")))
	var out: bool = map.def.get("outdoor", true)
	_alive = out and not biome in BARREN and String(map.def.get("region", "")) != "silent_district"
	_bats_here = _alive or (not out and (String(map.def.get("amb", "")) == "cave_drips" or String(map.def.get("theme", "")) in ["cave", "mine", "crypt", "metro", "sewer"]))
	if map.def.get("tiny", true) is bool and map.def.get("tiny", true) == false: _alive = false; _bats_here = false
	if not ambient or not (_alive or _bats_here):
		set_process(false)
		return
	start()

func start() -> void:
	_air = _Air.new()
	_air.o = self
	_air.z_index = 41
	map.add_child(_air)
	if _alive and not String(map.water_look()) in FOUL:
		for t in _water(): _pool[t] = true
		if not _pool.is_empty():
			_wet = _Wet.new()
			_wet.o = self
			_wet.z_index = -9
			map.add_child(_wet)
			_stock()
	set_process(true)

func _water() -> Array:
	## Tiles with water all round them.
	var out: Array = []
	var all := {}
	for t in map.lake_tile: if map.lake_tile[t] == "~": all[t] = true
	for i in map.floor_type.size():
		if map.floor_type[i] == "water": all[Vector2i(i % map.w, i / map.w)] = true
	for t: Vector2i in all:
		var ok := true
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if not all.has(t + Vector2i(dx, dy)): ok = false; break
			if not ok: break
		if ok: out.append(t)
	return out

func _stock() -> void:
	## A shoal for every patch of 12 x 12 tiles that has enough water.
	var cells := {}
	for t: Vector2i in _pool:
		var c := Vector2i(t.x / 12, t.y / 12)
		if not cells.has(c): cells[c] = []
		cells[c].append(t)
	for c in cells:
		var ts: Array = cells[c]
		if ts.size() < 7 or rng.randf() < 0.3: continue
		var at: Vector2i = ts[rng.randi_range(0, ts.size() - 1)]
		var s := {"fish": []}
		for i in rng.randi_range(2, 5):
			var q := Vector2(at) + Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9))
			s["fish"].append({"p": q, "a": rng.randf() * TAU, "to": q, "l": rng.randf_range(0.3, 0.62), "ph": rng.randf(), "dim": rng.randf_range(0.2, 0.42), "sp": 0.0, "until": 0.0, "fear": 0.0})
		s["c"] = Vector2(at)
		shoals.append(s)

static func night() -> bool:
	return G.hour() >= 21 or G.hour() < 5

func _dry() -> bool:
	return not String(map.weather) in ["rain", "storm", "sandstorm", "radstorm", "snow", "blizzard", "ash"]

func lamps_near() -> Array:
	## Lamps that burn in the picture, [px, ...].
	var v: Rect2 = map.stream.view_rect().grow(40.0)
	var out: Array = []
	for L in map.lights:
		var p = L["prop"]
		if p == null or not L["node"].visible or float(L.get("base", 0.0)) < 0.35 or not v.has_point(L["node"].position): continue
		if L["node"].color.b > L["node"].color.r or float(L["node"].texture_scale) < 2.4: continue
		out.append(L["node"].position)
		if out.size() >= MAX_LAMPS: break
	return out

func tick() -> void:
	moths.clear()
	if _alive and night() and _dry():
		for q in lamps_near(): moths.append({"at": q, "n": 3 + int(absf(q.x * 0.37 + q.y * 0.11)) % 4, "seed": fposmod(q.x * 0.013 + q.y * 0.029, 40.0)})
	if _bats_here and _now >= _bat_at:
		_bat_at = _now + rng.randf_range(9.0, 30.0)
		if (not map.def.get("outdoor", true)) or (night() and _dry()):
			for i in (1 if rng.randf() < 0.6 else 2): send_bat()

func send_bat() -> void:
	var v: Rect2 = map.stream.view_rect().grow(60.0)
	var a := rng.randf() * TAU
	var c := v.get_center()
	var from := c - Vector2.from_angle(a) * (v.size.length() * 0.5)
	from = Vector2(clampf(from.x, v.position.x, v.end.x), clampf(from.y, v.position.y, v.end.y))
	var aim := c + Vector2(rng.randf_range(-0.3, 0.3) * v.size.x, rng.randf_range(-0.3, 0.3) * v.size.y)
	bats.append({"p": from, "v": (aim - from).normalized() * rng.randf_range(250.0, 330.0), "ph": rng.randf(), "k": rng.randf_range(0.85, 1.15), "t": 0.0, "turn": 0.0})
	if rng.randf() < 0.5: Audio.sfx("bat_squeak", 0.1, -16.0)

func _process(dt: float) -> void:
	if map == null or map.player == null or map.paused: return
	_now += dt
	_t += dt
	if _t >= 0.25:
		_t = 0.0
		tick()
	var v: Rect2 = map.stream.view_rect()
	var i := bats.size() - 1
	while i >= 0:
		var b: Dictionary = bats[i]
		b["t"] += dt
		b["turn"] = clampf(float(b["turn"]) + rng.randf_range(-14.0, 14.0) * dt, -3.2, 3.2)
		b["v"] = (b["v"] as Vector2).rotated(float(b["turn"]) * dt)
		b["p"] += b["v"] * dt + Vector2(0, sin(b["t"] * 9.0) * 26.0 * dt)
		b["ph"] = fposmod(float(b["ph"]) + dt * 9.5, 1.0)
		if float(b["t"]) > 9.0 or (float(b["t"]) > 1.0 and not v.grow(90.0).has_point(b["p"])): bats.remove_at(i)
		i -= 1
	if not moths.is_empty() or not bats.is_empty() or _air.visible:
		_air.visible = not moths.is_empty() or not bats.is_empty()
		_air.queue_redraw()
	if _wet != null: _swim(dt, v)

func _swim(dt: float, v: Rect2) -> void:
	var any := false
	var me: Vector2 = map.hex_center(map.player.hex)
	for s in shoals:
		var g: Vector2 = MapView.w2s(s["c"].x, s["c"].y)
		if not v.grow(420.0).has_point(g): continue
		any = true
		for f in s["fish"]:
			var p: Vector2 = f["p"]
			if map.player.moving and p.distance_to(me) < 3.6 and float(f["fear"]) < _now:
				f["fear"] = _now + 2.2
				f["to"] = _spot(p, p + (p - me).normalized() * 4.0, 1.8)
				f["until"] = _now + 2.0
			elif _now >= float(f["until"]):
				f["until"] = _now + rng.randf_range(2.5, 8.0)
				f["to"] = _spot(p, s["c"], 4.5)
			var to: Vector2 = f["to"] - p
			var fast: bool = float(f["fear"]) > _now
			var want := (3.4 if fast else 0.55) * clampf(to.length() / 0.5, 0.0, 1.0)
			f["sp"] = lerpf(float(f["sp"]), want, minf(1.0, dt * (7.0 if fast else 1.6)))
			if to.length() > 0.12: f["a"] = lerp_angle(float(f["a"]), to.angle(), minf(1.0, dt * (8.0 if fast else 1.7)))
			var q := p + Vector2.from_angle(f["a"]) * float(f["sp"]) * dt
			if _pool.has(Vector2i(floori(q.x), floori(q.y))): f["p"] = q
			else: f["until"] = 0.0; f["a"] = float(f["a"]) + 2.5 * dt
			f["ph"] = fposmod(float(f["ph"]) + dt * (0.5 + 2.6 * float(f["sp"])), 1.0)
		if _now >= _ring_at and v.has_point(g):
			_ring_at = _now + rng.randf_range(6.0, 22.0)
			var f: Dictionary = s["fish"][rng.randi_range(0, s["fish"].size() - 1)]
			_rings.append({"p": f["p"], "t": 0.0})
			Audio.sfx("fish_plop", 0.12, -12.0 - 0.6 * me.distance_to(f["p"]))
	var i := _rings.size() - 1
	while i >= 0:
		_rings[i]["t"] += dt
		if float(_rings[i]["t"]) > 2.0: _rings.remove_at(i)
		i -= 1
	if any: _wet.queue_redraw()
	_wet.visible = any

func _spot(from: Vector2, c: Vector2, r: float) -> Vector2:
	## Somewhere in the water near c that can be swum to straight from `from`.
	for i in 12:
		var q := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		var ok := true
		for k in range(1, 7):
			var w := from.lerp(q, k / 6.0)
			if not _pool.has(Vector2i(floori(w.x), floori(w.y))): ok = false; break
		if ok: return q
	return from
