extends Node
## Map extension "halls": an indoor map is not equally bright everywhere. A zone of the map may have its own brightness, which comes up while the
## player walks into it: zone "ambient": [r, g, b]; "sky": 0..1 = so much of the daylight comes through its roof of glass (after dark it has only its own);
## "amb_if": condition (otherwise the map's brightness). Zones of an outdoor map are not touched. MapView._update_ambient asks shade().
const PACE := 1.6                       # how fast the eye gets used to it, per second
var map
var _zones: Array = []
var _cur := Color(0, 0, 0, 0)
var _t := 0.0

func attach(m) -> void:
	map = m
	if not map.def.get("outdoor", true):
		_zones = (map.def.get("zones", []) as Array).filter(func(z): return z.has("ambient") or z.has("sky"))
	set_process(not _zones.is_empty())

func _want() -> Color:
	var am: Array = map.def.get("ambient", [0.3, 0.32, 0.34])
	var base := Color(float(am[0]), float(am[1]), float(am[2]))
	if map.player == null: return base
	var h: Vector2i = map.player.hex
	for z in _zones:
		if h.x < int(z["x"]) or h.y < int(z["y"]) or h.x >= int(z["x"]) + int(z["w"]) or h.y >= int(z["y"]) + int(z["h"]): continue
		if z.has("amb_if") and not bool(G.eval(z["amb_if"])): continue
		var a: Array = z.get("ambient", am)
		var c := Color(float(a[0]), float(a[1]), float(a[2]))
		if z.has("sky"):
			var d: float = clampf(map.daylight(), 0.0, 1.0) * float(z["sky"])
			c = c.lerp(Color(0.86, 0.88, 0.78), d)
		return c
	return base

func shade(col: Color) -> Color:
	if _zones.is_empty(): return col
	if _cur.a == 0.0: _cur = _want()
	return _cur

func _process(dt: float) -> void:
	_t += dt
	if _t < 0.06: return
	var d := _t
	_t = 0.0
	if _cur.a == 0.0:                          # the map was lit before this extension was there
		map._update_ambient()
		return
	var w := _want()
	if absf(w.r - _cur.r) + absf(w.g - _cur.g) + absf(w.b - _cur.b) < 0.004: return
	_cur = _cur.lerp(w, clampf(d * PACE, 0.0, 1.0))
	map._update_ambient()
