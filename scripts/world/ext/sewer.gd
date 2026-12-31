extends Node
## Map extension "sewer": what makes a sewer one. Vapour on the water, streams out of the pipe mouths, drops from the vault
## with rings and an echo, groaning iron far off, shafts of daylight that follow the hour, and something in the channel that
## follows the player, keeps out of the light and goes under when it is looked at.
##   pipe mouths      props "sw_outlet" on any map ("flow": 0..1, default by chance)
##   shafts           a prop with a light and "shaft": {r, h, lean}: a beam, and both follow the light of the sky
##   the follower     indoor maps with water: "wake": a condition in the map, or a living Tunnel Lurker (generated levels)
## Everything else works on indoor maps whose water has the look "sewage". See docs/ARCHITECTURE.md, section 27.
const Ground = preload("res://scripts/world/ground.gd")
const ZPX := 58.8                       # logical pixels per metre upwards
const DEEP := 0.26                      # how far the water stands below the walkway, in metres
const STONE := 0.20                     # width of a kerb stone
const DRIPS := ["drip1", "drip2", "drip3"]
const KEEP := 3.4                       # metres the follower keeps to the player
const SHY := 2.3                        # nearer than this it goes under

var map
var water: Array = []                   # tiles of water
var falls: Array = []                   # the streams: {node, foot, flow}
var kerbs := 0
var shafts: Array = []                  # {light, beam, e, a}
var mist: MeshInstance2D = null
var wake: MeshInstance2D = null         # null where nothing swims
var up := false                         # the follower shows itself
var at := Vector2.ZERO                  # where it is, in tiles
var seen := 0                           # how often it has come up (tests)
var _dir := Vector2(1, 0)
var _amp := 0.0
var _pace := 0.0
var _rest := 4.0
var _goal := Vector2.ZERO
var _think := 0.0
var _is_water := {}
var _drip := 1.0
var _groan := 30.0
var _hour := -1.0

func attach(m) -> void:
	map = m
	if map.is_sewer() and map.def.get("generated", false): _masonry()
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if String(pd.get("prop", "")) == "sw_outlet": _fall(pd)
		if pd.get("light") is Dictionary and pd.get("shaft") is Dictionary: _shaft(map.props[pid])
	if not map.is_sewer():
		if falls.is_empty() and shafts.is_empty(): set_process(false)
		return
	for y in map.h:
		for x in map.w:
			var t := Vector2i(x, y)
			if map.floor_type[y * map.w + x] == "water":
				water.append(t)
				_is_water[t] = true
	_kerbs()
	if water.is_empty(): return
	_mist()
	if swims(): _make_wake()

func _masonry() -> void:
	## Generated sewers: vault ribs along the channels and pipe mouths where the water stands at a back wall. Only looks,
	## made anew every time the level is entered: nothing of it is in the level or in a save.
	for y in range(1, map.h):
		for x in range(1, map.w):
			var t := Vector2i(x, y)
			var ft: String = map.floor_type[map.ti(t)]
			if ft == "" or map._wall_mat(x, y) != "" or map.prop_tile.has(t) or map.occ.has(t): continue
			for r in 2:
				var o := Vector2i(0, -1) if r == 0 else Vector2i(-1, 0)
				var s := Vector2i(1, 0) if r == 0 else Vector2i(0, 1)
				var along: int = x if r == 0 else y
				# only on a straight stretch of brick beside a channel
				if map._wall_mat(x + o.x, y + o.y) != "brick" or map._wall_mat(x + o.x + s.x, y + o.y + s.y) != "brick" or map._wall_mat(x + o.x - s.x, y + o.y - s.y) != "brick": continue
				var wet := ft == "water"
				if not wet and (not map.inside(t - o) or map.floor_type[map.ti(t - o)] != "water"): continue
				var kind := ""
				if posmod(along, 5) == 1: kind = "sw_rib"
				elif wet and posmod(along, 5) == 3 and absi(hash("pipe:%d:%d" % [x, y])) % 3 > 0: kind = "sw_outlet"
				if kind == "": continue
				map._add_prop({"prop": kind, "x": x, "y": y, "r": r, "id": "sw_look_%d_%d" % [x, y]})
				break

func swims() -> bool:
	## Is there anything down here that could follow somebody along the water?
	if map.def.has("wake"): return bool(G.eval(map.def["wake"]))
	for a in map.actors:
		if not a.dead and String(a.c.get("tpl", "")) == "tunnel_lurker": return true
	return false

# ---------------------------------------------------------------- what is drawn
static func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> ArrayMesh:
	## a, b: the upper edge, c, d: the lower one (c under b, d under a).
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([a, b, c, a, c, d])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("noise_tex", DB.floor_noise())
	return m

func _mist() -> void:
	var img := Image.create(map.w, map.h, false, Image.FORMAT_L8)
	for t: Vector2i in water:
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := t + Vector2i(dx, dy)
				if not map.inside(n) or map.floor_type[map.ti(n)] == "": continue
				var v := 1.0 if n == t else 0.35
				if img.get_pixelv(n).r < v: img.set_pixelv(n, Color(v, v, v))
	mist = MeshInstance2D.new()
	mist.mesh = _quad(map.w2s(0, 0), map.w2s(map.w, 0), map.w2s(map.w, map.h), map.w2s(0, map.h))
	mist.texture = ImageTexture.create_from_image(img)
	mist.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mist.material = _mat("sewer_mist")
	mist.z_index = -9                   # over the floor and what lies on it, under everything that stands
	map.add_child(mist)

func _bed() -> Dictionary:
	## The tiles of the channels: water, and the mud that is left where it has run off ("patches" of the map).
	var bed := _is_water.duplicate()
	for q in map._floor_patches():
		if String(q["floor"]) != "mud": continue
		for y in range(int(q["y"]), int(q["y"]) + int(q["h"])):
			for x in range(int(q["x"]), int(q["x"]) + int(q["w"])):
				if map.inside(Vector2i(x, y)) and map.floor_type[y * map.w + x] == "mud": bed[Vector2i(x, y)] = true
	return bed

func _kerbs() -> void:
	## Masonry along the channels: a row of kerb stones on the walkway, and below the ones across the water the side of the
	## channel, wet and green at the bottom. The near side shows only its stones.
	var bed := _bed()
	if bed.is_empty(): return
	var top := [PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
	var side := [PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
	var low := Vector2(0, DEEP * ZPX)
	for t: Vector2i in bed:
		for o: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]:
			var n: Vector2i = t + o
			if bed.has(n) or not map.inside(n): continue
			var ft: String = map.floor_type[map.ti(n)]
			var wall: bool = map._wall_mat(n.x, n.y) != ""
			if not wall and (ft == "" or ft in Ground.SOFT): continue
			# the edge between the two tiles, and the outward direction of the stones
			var a := Vector2(t) + Vector2(1.0 if o.x > 0 else 0.0, 1.0 if o.y > 0 else 0.0)
			var b := a + (Vector2(1, 0) if o.x == 0 else Vector2(0, 1))
			var iron := ft == "metal_grate" or ft == "wood_planks"
			var wide := 0.07 if iron else STONE
			for i in 2:                 # two stones a metre, no two alike
				var p := a.lerp(b, i * 0.5 + 0.012)
				var q := a.lerp(b, i * 0.5 + 0.488)
				var k := 0.80 + 0.24 * float(absi(hash("kerb:%d:%d:%d:%d" % [t.x * 2 + o.x, t.y * 2 + o.y, i, 7])) % 100) / 99.0
				var out := Vector2(o) * wide
				var c := (Color(0.34, 0.32, 0.29) if iron else Color(0.78, 0.76, 0.68)) * k
				c.a = 1.0
				_strip(top, map.w2s(p.x, p.y), map.w2s(q.x, q.y), map.w2s(q.x + out.x, q.y + out.y), map.w2s(p.x + out.x, p.y + out.y), p, q, out, c, c * Color(0.9, 0.9, 0.9, 1))
			if o.x + o.y > 0: continue
			var p0: Vector2 = map.w2s(a.x, a.y)
			var p1: Vector2 = map.w2s(b.x, b.y)
			var cu := Color(0.20, 0.19, 0.17) if iron else Color(0.42, 0.40, 0.34)
			# where the channel turns, the near edge of the next stretch of walkway hides the lower corner
			var ends: bool = not bed.has(t + (Vector2i(1, 0) if o.x == 0 else Vector2i(0, 1)))
			var c1 := p1 + (low if not ends else Vector2(-48.0 if o.x == 0 else 48.0, 24.0) * low.y / 48.0)
			_strip(side, p0, p1, c1, p0 + low, a, b, Vector2(0.0, DEEP), cu, Color(0.10, 0.13, 0.05))
	for m: Array in [side, top]:
		if (m[0] as PackedVector2Array).is_empty(): continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = m[0]
		arr[Mesh.ARRAY_TEX_UV] = m[1]
		arr[Mesh.ARRAY_COLOR] = m[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance2D.new()
		mi.mesh = am
		mi.texture = DB.tex("floors/concrete.png")
		mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		mi.z_index = -19                # over the ground and its water (-20), under everything that lies on it
		map.add_child(mi)
		kerbs += (m[0] as PackedVector2Array).size() / 6

static func _strip(m: Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2, ta: Vector2, tb: Vector2, out: Vector2, near: Color, far: Color) -> void:
	var v: PackedVector2Array = m[0]
	var u: PackedVector2Array = m[1]
	var k: PackedColorArray = m[2]
	for e in [[a, ta, near], [b, tb, near], [c, tb + out, far], [a, ta, near], [c, tb + out, far], [d, ta + out, far]]:
		v.append(e[0])
		u.append((e[1] as Vector2) / 4.0)
		k.append(e[2])
	m[0] = v
	m[1] = u
	m[2] = k

func _fall(pd: Dictionary) -> void:
	## The mouth of the pipe opens a quarter of a metre inside the back edge of its tile (tools/art_env_props_d.py).
	var x := float(pd["x"])
	var y := float(pd["y"])
	var flow := float(pd.get("flow", 0.25 + 0.75 * float(absi(hash("flow:%d:%d" % [int(x), int(y)])) % 100) / 99.0))
	if flow <= 0.0: return
	var half := 0.17 + 0.09 * flow
	var lip := Vector2(0, -0.44 * ZPX)
	var r: bool = int(pd.get("r", 0)) == 1
	var spots: Array = [Vector2(0.5 - half, 0.27), Vector2(0.5 + half, 0.27), Vector2(0.5 + half * 0.85, 0.50), Vector2(0.5 - half * 0.85, 0.50)]
	var pts: Array = []
	for i in 4:
		var s: Vector2 = spots[i]
		if r: s = Vector2(s.y, 1.0 - s.x)
		pts.append(map.w2s(x + s.x, y + s.y) + (lip if i < 2 else Vector2.ZERO))
	var foot: Vector2 = map.w2s(x + 0.5, y + 0.5)
	var node := MeshInstance2D.new()
	node.position = foot + Vector2(0, 1)
	node.mesh = _quad(pts[0] - node.position, pts[1] - node.position, pts[2] - node.position, pts[3] - node.position)
	node.material = _mat("sewer_fall")
	node.material.set_shader_parameter("flow", flow)
	node.material.set_shader_parameter("seed", x * 0.37 + y * 0.61)
	map._ysort.add_child(node)
	falls.append({"node": node, "foot": foot, "flow": flow, "t": randf() * 0.5, "wet": map.is_water(Vector2i(int(x), int(y)))})

func _shaft(p: Dictionary) -> void:
	var pd: Dictionary = p["def"]
	var sp: Dictionary = pd["shaft"]
	var L = null
	for l in map.lights:
		if l.get("prop") != null and is_same(l["prop"], p): L = l
	if L == null: return
	var r := float(sp.get("r", 0.6))        # 0: only the light, no beam (an opening one does not see)
	var hgt := float(sp.get("h", 3.0)) * ZPX
	var beam = null
	if r > 0.0:
		var c: Vector2 = map.w2s(float(pd["x"]) + 0.5, float(pd["y"]) + 0.5)
		var half := r * 48.0 * 2.0
		beam = MeshInstance2D.new()
		beam.position = c
		beam.mesh = _quad(Vector2(-half, -hgt), Vector2(half, -hgt), Vector2(half, half * 0.36), Vector2(-half, half * 0.36))
		beam.material = _mat("light_shaft")
		beam.z_index = 2
		map.add_child(beam)
	shafts.append({"light": L, "beam": beam, "e": float(L["energy"]), "color": Color(String(pd["light"].get("color", "#b7c6cf")))})

func sky(hr: float) -> Array:
	## [strength, colour] of what falls down a shaft at this hour: day, dusk, moon.
	var d: float = map.daylight()
	var moon := Color("#5d7396")
	var day := Color("#c3d0d4")
	var warm := Color("#d9a878")
	var c := moon.lerp(day, d)
	if d > 0.0 and d < 1.0: c = c.lerp(warm, 0.55 * (1.0 - absf(d * 2.0 - 1.0)))
	return [0.16 + 0.84 * d, c]

func _shine() -> void:
	var hr := float(int(G.state["time"]) % 1440) / 60.0
	if absf(hr - _hour) < 0.02: return
	_hour = hr
	var s := sky(hr)
	for q in shafts:
		var L: Dictionary = q["light"]
		L["energy"] = q["e"] * float(s[0])
		L["base"] = L["energy"]
		if is_instance_valid(L["node"]):
			L["node"].energy = L["energy"]
			L["node"].color = (q["color"] as Color).lerp(s[1], 0.6)
		if q["beam"] != null: q["beam"].modulate = Color(s[1].r, s[1].g, s[1].b, float(s[0]))

# ---------------------------------------------------------------- drops, rings, sounds
class Ring:
	extends Node2D
	var t := 0.0
	var life := 1.1
	var size := 1.0
	var col := Color(0.66, 0.70, 0.58)
	func _process(dt: float) -> void:
		t += dt
		if t > life: queue_free()
		else: queue_redraw()
	func _draw() -> void:
		for i in 2:
			var k := (t - i * 0.16) / life
			if k <= 0.0: continue
			var r := (2.0 + 22.0 * k) * size
			var pts := PackedVector2Array()
			for j in 25: pts.append(Vector2(cos(j * TAU / 24.0) * r, sin(j * TAU / 24.0) * r * 0.5))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.42 * (1.0 - k) * (1.0 - k)), 1.3, true)

class Drop:
	extends Node2D
	## One drop on its way from the vault to the floor.
	var z := 0.0
	var v := 0.0
	var done := Callable()
	func _process(dt: float) -> void:
		v += 9.8 * dt
		z -= v * dt
		if z <= 0.0:
			done.call()
			queue_free()
		else: queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, -z * 58.8 - 2.0 - v * 1.6), Vector2(0, -z * 58.8), Color(0.72, 0.76, 0.68, 0.55), 1.2, true)

func ring(pos: Vector2, size := 1.0) -> void:
	var r := Ring.new()
	r.position = pos
	r.size = size
	r.z_index = -9
	map.add_child(r)

func _loud(tile: Vector2) -> float:
	return -4.0 - 1.7 * tile.distance_to(MapView.hex_center(map.player.hex))

func drop() -> void:
	## A drop falls somewhere near: mostly into the water, now and then on the walkway.
	var c: Vector2 = MapView.hex_center(map.player.hex)
	for i in 12:
		var t := Vector2i(int(c.x) + randi_range(-9, 9), int(c.y) + randi_range(-9, 9))
		if not map.inside(t) or map.floor_type[map.ti(t)] == "" or map._wall_mat(t.x, t.y) != "": continue
		var wet := _is_water.has(t)
		if not wet and randf() < 0.65: continue
		var p := Vector2(t) + Vector2(randf(), randf())
		var d := Drop.new()
		d.position = map.w2s(p.x, p.y)
		d.z = 3.2
		d.z_index = 1
		d.done = func() -> void:
			if wet: ring(d.position)
			Audio.sfx(DRIPS[randi() % DRIPS.size()] if wet else "drip3", 0.18, _loud(p) - (0.0 if wet else 7.0))
		map.add_child(d)
		return

# ---------------------------------------------------------------- the follower
func _make_wake() -> void:
	wake = MeshInstance2D.new()
	var s := 3.0
	wake.mesh = _quad(map.w2s(-s, -s), map.w2s(s, -s), map.w2s(s, s), map.w2s(-s, s))
	wake.material = _mat("sewer_wake")
	wake.material.set_shader_parameter("size", s * 2.0)
	wake.material.set_shader_parameter("where", mist.texture)
	wake.z_index = -11                  # on the water, under what lies on the walkways
	wake.visible = false
	map.add_child(wake)

func _lit(t: Vector2i) -> bool:
	var fl = map.ext.get("flashlight")
	return fl != null and fl.on() and fl.lit(t)

func spot(near: float, far: float):
	## A tile of water at that distance from the player that no light falls on, or null.
	var c: Vector2 = MapView.hex_center(map.player.hex)
	var cand: Array = []
	for t: Vector2i in water:
		var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(c)
		if d >= near and d <= far and not _lit(t): cand.append(t)
	return cand[randi() % cand.size()] if not cand.is_empty() else null

func show_at(tile: Vector2, dir: Vector2) -> void:
	## Puts it there in full view, swimming (pictures, tests).
	if wake == null: return
	at = tile
	_goal = tile
	_dir = dir.normalized()
	up = true
	_amp = 1.0
	_pace = 1.0
	_draw_wake()

func dive(loud := true) -> void:
	if not up: return
	up = false
	_rest = randf_range(7.0, 16.0)
	if loud:
		ring(map.w2s(at.x, at.y), 1.8)
		Audio.sfx("water_swirl", 0.1, _loud(at) + 3.0)

func rise() -> bool:
	var t = spot(KEEP + 0.6, 7.5)
	if t == null:
		_rest = 2.0
		return false
	at = Vector2(t) + Vector2(0.5, 0.5)
	_goal = at
	up = true
	seen += 1
	Audio.sfx("water_swirl", 0.15, _loud(at) - 3.0)
	return true

func _follow(dt: float) -> void:
	var c: Vector2 = MapView.hex_center(map.player.hex)
	if map.combat.active or not swims():
		dive(false)
		_rest = maxf(_rest, 5.0)
	if up:
		var d := at.distance_to(c)
		if d < SHY or d > 11.0 or _lit(Vector2i(int(at.x), int(at.y))): dive(d <= 11.0)
	else:
		_rest -= dt
		if _rest <= 0.0: rise()
	_amp = move_toward(_amp, 1.0 if up else 0.0, dt * (0.7 if up else 2.2))
	if up:
		_think -= dt
		if _think <= 0.0:
			_think = 0.35
			var best := 1e9
			for t: Vector2i in water:
				var q := Vector2(t) + Vector2(0.5, 0.5)
				if absf(q.x - at.x) > 3.5 or absf(q.y - at.y) > 3.5: continue
				var s := absf(q.distance_to(c) - KEEP) + 0.12 * q.distance_to(at)
				if s < best:
					best = s
					_goal = q
		var v := _goal - at
		var want := 0.0
		if v.length() > 0.25:
			want = clampf(v.length() * 1.3, 0.5, 2.3)
			_dir = _dir.lerp(v.normalized(), clampf(dt * 3.0, 0.0, 1.0)).normalized()
			var nx := at + v.normalized() * want * dt
			if _is_water.has(Vector2i(int(floor(nx.x)), int(floor(nx.y)))): at = nx
			else: want = 0.0
		_pace = move_toward(_pace, clampf(want, 0.0, 1.0), dt * 1.4)
	_draw_wake()

func _draw_wake() -> void:
	wake.visible = _amp > 0.01
	if wake.visible:
		wake.position = map.w2s(at.x, at.y)
		wake.material.set_shader_parameter("at", at)
		wake.material.set_shader_parameter("dir", _dir)
		wake.material.set_shader_parameter("amp", _amp)
		wake.material.set_shader_parameter("pace", _pace)

func _process(dt: float) -> void:
	if map == null or map.player == null: return
	if not shafts.is_empty(): _shine()
	for f in falls:
		f["t"] -= dt
		if f["t"] <= 0.0:
			f["t"] = 0.34 + 0.5 * (1.0 - float(f["flow"]))
			if f["wet"] and absf(f["foot"].x - map.cam.position.x) < 1400.0 and absf(f["foot"].y - map.cam.position.y) < 800.0: ring(f["foot"] + Vector2(randf_range(-6, 6), randf_range(-2, 4)), 0.8)
	if water.is_empty(): return
	_drip -= dt
	if _drip <= 0.0:
		_drip = randf_range(0.5, 2.6)
		drop()
	_groan -= dt
	if _groan <= 0.0:
		_groan = randf_range(45.0, 110.0)
		if not map.combat.active: Audio.sfx("pipe_groan", 0.2, -7.0)
	if wake != null: _follow(dt)
