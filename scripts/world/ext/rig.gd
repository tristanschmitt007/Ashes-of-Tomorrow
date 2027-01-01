extends Node
## Map extension "rig": something far larger than a house that stands over the map, leans, and burns (Platform Nordstern).
## Map key "lean": degrees. The whole picture leans by so much to the right, people excepted (map_view.gd); loose things lie where that took them.
## Map key "rig", everything in it may be left out:
##   "whole": {"pic": "np_full", "x", "y", "night": true, "drop": 14, "box": [x, y, w, h]}
##        the thing seen from below, with the middle of its foot at (x, y). It hangs over everybody, and fades as soon as the player stands where it would hide
##        them (its picture says where: "mask" in assets/rig/<pic>.json). box = the floor of it: its shadow lies on the ground under that.
##        "alt": condition = while it holds, those squares are shown that rig_cut.py --alt has made with something missing (the container on the hook).
##   "body": {"pic": "np_body", "x", "y", "drop": 20}         the thing seen from its own deck: its sides and legs, under the floor of the map, its foot `drop` metres below
##   "rope": {"x", "y", "from", "to", "if"}       a wire from `from` down to `to` metres over (x, y)
##   "below": {"map": id, "at": [x, y], "here": [x, y], "drop": 20}
##        what lies down there is another map with a tide: its sand and its sea, as they are at this minute. `at` there is under `here` here.
##        "hole": [x, y, w, h] = it is seen only through these tiles (the moon pool); they have no floor. By day, daylight comes up out of it.
##   "flares": [{"id", "x", "y", "h", "size", "r", "if", "low"}]
##        a gas flame with its foot h metres over (x, y), `size` metres long; by night it lights everything within r metres. if = it burns, low = it is turned down.
##   "plumb": [{"pic" (a prop's picture), "x", "y", "h", "if"}]      what hangs on a rope and does not lean with the rest: it is fixed h metres over (x, y)
##        {"len": metres, "x", "y", "h", "if"} = only the rope
## The pictures are cut into squares by tools/rig_cut.py; empty ones are left out.
const Tide = preload("res://scripts/systems/tide.gd")
const Flats = preload("res://scripts/world/ext/tide.gd")
const Z := 58.8
const SEEN := 0.07                      # what is left of it when one stands under it
const FADE := 2.6
const DEEP_MASK := 2                    # light masks of their own: the sea below the deck, and the rig over the flats
const RIG_MASK := 4

var map
var _whole: Node2D = null
var _mask: Array = []                   # rows of "0" and "1", one letter for 32 by 32 pixels of the world
var _mask_at := Vector2.ZERO
var _sea: ShaderMaterial = null
var _flares: Array = []                 # {def, node, mat, lights: [[light, energy]], halo, power}
var _glow: Array = []
var _hung: Array = []
var _alt: Array = []                    # {if, on, tiles: [[sprite, as always, with something missing]]}
var _t := 0.0
var _tick := 0.0
var _pool: Array = []                   # [[light, energy at noon]]: the daylight down in the hole, and what of it gets up into the room
static var _round: ImageTexture = null

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("rig", {})
	set_process(false)
	if d.is_empty(): return
	if d.has("below"): _below(d["below"])
	if d.has("body"): _picture(d["body"], -27, DEEP_MASK)
	if d.has("whole"):
		_whole = _picture(d["whole"], 42, RIG_MASK)
		_shadow(d["whole"])
	for p in d.get("plumb", []): _plumb(p)
	if d.has("rope"): _plumb({"x": d["rope"]["x"], "y": d["rope"]["y"], "h": d["rope"]["from"], "len": float(d["rope"]["from"]) - float(d["rope"]["to"]), "if": d["rope"].get("if", "true"), "z": 43})
	for f in d.get("flares", []): _flare(f)
	_slow()
	for f in _flares: f["power"] = f["want"]
	_show()
	set_process(true)

# ---------------------------------------------------------------- pictures
func _picture(q: Dictionary, z: int, mask: int) -> Node2D:
	var me: Dictionary = DB.read_json("res://assets/rig/%s.json" % q["pic"], {})
	var n := Node2D.new()
	n.z_index = z
	map.add_child(n)
	if me.is_empty(): return n
	var k := 1.0 / float(me["s"])
	n.position = MapView.w2s(float(q["x"]), float(q["y"])) - Vector2(float(me["anchor"][0]), float(me["anchor"][1])) * k
	if z < 0: n.position.y += float(q.get("drop", 0.0)) * Z
	var changing: Array = []
	for t in me["tiles"]:
		for night in [false, true]:
			if night and int(t[2]) == 0: continue
			var s := Sprite2D.new()
			s.centered = false
			s.texture = load("res://assets/rig/%s%s_%d_%d.webp" % [q["pic"], "_glow" if night else "", int(t[0]), int(t[1])])
			s.scale = Vector2(k, k)
			s.position = Vector2(float(t[0]), float(t[1])) * float(me["cut"]) * k
			s.light_mask = mask
			if night:
				var mt := CanvasItemMaterial.new()
				mt.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
				mt.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				s.material = mt
				_glow.append(s)
			if not night and q.has("alt"):
				var other := "res://assets/rig/%s_alt_%d_%d.webp" % [q["pic"], int(t[0]), int(t[1])]
				if ResourceLoader.exists(other): changing.append([s, s.texture, load(other)])
			n.add_child(s)
	if not changing.is_empty(): _alt.append({"if": String(q["alt"]), "on": false, "tiles": changing})
	if z > 0:
		_mask = me.get("mask", [])
		_mask_at = n.position
	return n

func _shadow(q: Dictionary) -> void:
	if not q.has("box"): return
	var b: Array = q["box"]
	var p := Polygon2D.new()
	var dr := float(q.get("drop", 14.0))
	var o := Vector2(dr * 0.89, -dr * 0.37)      # where the sun of all the pictures throws it
	var r := Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])).grow(5.0)
	r.position += o * 0.5
	p.polygon = PackedVector2Array([MapView.w2s(r.position.x, r.position.y), MapView.w2s(r.end.x, r.position.y), MapView.w2s(r.end.x, r.end.y), MapView.w2s(r.position.x, r.end.y)])
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var e := minf(minf(x, 63 - x), minf(y, 63 - y)) / 9.0
			im.set_pixel(x, y, Color(0.02, 0.025, 0.035, 0.62 * smoothstep(0.0, 1.0, e)))
	p.texture = ImageTexture.create_from_image(im)
	p.uv = PackedVector2Array([Vector2(0, 0), Vector2(64, 0), Vector2(64, 64), Vector2(0, 64)])
	p.z_index = -7
	p.light_mask = 1
	map.add_child(p)

func _plumb(q: Dictionary) -> void:
	if q.has("len"):
		var l := Line2D.new()
		l.position = MapView.w2s(float(q["x"]), float(q["y"])) - Vector2(0, float(q["h"]) * Z)
		l.rotation = -map.lean
		l.z_index = int(q.get("z", 31))
		l.width = 3.0
		l.default_color = Color(0.075, 0.072, 0.068)
		l.points = PackedVector2Array([Vector2.ZERO, Vector2(0, float(q["len"]) * Z)])
		map.add_child(l)
		_hung.append({"def": q, "node": l})
		return
	var me: Dictionary = DB.manifests["props"].get(String(q["pic"]), {})
	var tex := DB.tex("props/%s.png" % q["pic"])
	if tex == null or me.is_empty(): return
	var n := Node2D.new()
	n.position = MapView.w2s(float(q["x"]), float(q["y"])) - Vector2(0, float(q["h"]) * Z)
	n.rotation = -map.lean
	n.z_index = int(q.get("z", 31))
	var s := Sprite2D.new()
	var k := 1.0 / float(me.get("s", 1))
	s.centered = false
	s.texture = tex
	s.scale = Vector2(k, k)
	s.position = -Vector2(float(me["anchor"][0]), float(me["anchor"][1])) - Vector2(0, float(q.get("up", 0.0)) * Z)
	n.add_child(s)
	map.add_child(n)
	_hung.append({"def": q, "node": n})

# ---------------------------------------------------------------- what lies below
func _below(q: Dictionary) -> void:
	var file := "res://data/maps/%s.json" % q["map"]
	var there: Dictionary = DB.read_json(file, {})
	var td: Dictionary = there.get("tide", {})
	if td.is_empty(): return
	var w := int(there["w"])
	var h := int(there["h"])
	var top: float = Tide.MEAN + Tide.WIDE + Tide.MORE
	var deep := Node2D.new()
	deep.z_index = -36
	deep.rotation = -map.lean
	deep.position = MapView.w2s(float(q["here"][0]), float(q["here"][1])) + Vector2(0, float(q.get("drop", 20.0)) * Z).rotated(-map.lean)
	if q.has("hole"):                        # indoors: a hole in the floor, and the sea at the bottom of it
		var b: Array = q["hole"]
		var r := Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
		var win := Polygon2D.new()
		win.polygon = PackedVector2Array([MapView.w2s(r.position.x, r.position.y), MapView.w2s(r.end.x, r.position.y), MapView.w2s(r.end.x, r.end.y), MapView.w2s(r.position.x, r.end.y)])
		win.color = Color(0.05, 0.06, 0.07)
		win.light_mask = 0
		win.z_index = -19
		win.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		deep.z_index = 0
		win.add_child(deep)
		map.add_child(win)
		var mid := MapView.w2s(r.get_center().x, r.get_center().y)
		_pool = [_lamp(mid, 2600.0, false, DEEP_MASK, 0.85), _lamp(mid, maxf(r.size.x, r.size.y) * 90.0, true, 1, 0.34)]
		for l in _pool: l[0].color = Color(0.80, 0.90, 1.0)
	else: map.add_child(deep)
	var inner := Node2D.new()
	inner.position = -MapView.w2s(float(q["at"][0]), float(q["at"][1]))
	deep.add_child(inner)
	var ring := 60
	var quad := PackedVector2Array([MapView.w2s(-ring, -ring), MapView.w2s(w + ring, -ring), MapView.w2s(w + ring, h + ring), MapView.w2s(-ring, h + ring)])
	var sand := Polygon2D.new()
	sand.polygon = quad
	sand.texture = DB.tex("floors/sand_wet.png")
	sand.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sand.color = Color(0.66, 0.66, 0.64)
	sand.light_mask = DEEP_MASK
	inner.add_child(sand)
	var s := Flats.soft(Flats.heights(td.get("rows", []), w, h), w, h, top)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RF, s.to_byte_array())
	img.convert(Image.FORMAT_RH)
	_sea = DB.water_mat("", "tide", "tide").duplicate()
	_sea.set_shader_parameter("bed_tex", ImageTexture.create_from_image(img))
	_sea.set_shader_parameter("size", Vector2(w, h))
	_sea.set_shader_parameter("top", top)
	_sea.set_shader_parameter("own", true)
	var p := Polygon2D.new()
	p.polygon = quad
	p.material = _sea
	p.light_mask = DEEP_MASK
	inner.add_child(p)
	for t in q.get("things", []):
		var me: Dictionary = DB.manifests["props"].get(String(t[0]), {})
		var tex := DB.tex("props/%s.png" % t[0])
		if tex == null or me.is_empty(): continue
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture = tex
		sp.scale = Vector2.ONE / float(me.get("s", 1))
		sp.position = MapView.w2s(float(t[1]), float(t[2])) - Vector2(float(me["anchor"][0]), float(me["anchor"][1]))
		sp.light_mask = DEEP_MASK
		inner.add_child(sp)
	var haze := Polygon2D.new()              # twenty metres of sea air
	haze.polygon = quad
	haze.color = Color(0.32, 0.37, 0.40, 0.20)
	haze.light_mask = 0
	inner.add_child(haze)

# ---------------------------------------------------------------- the flame
static func round_light() -> ImageTexture:
	if _round != null: return _round
	var im := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
			var e := pow(clampf(1.0 - r, 0.0, 1.0), 1.7)
			im.set_pixel(x, y, Color(e, e, e, 1.0))
	_round = ImageTexture.create_from_image(im)
	return _round

func _lamp(at: Vector2, px: float, flat: bool, mask: int, e: float) -> Array:
	var l := PointLight2D.new()
	l.texture = round_light()
	l.texture_scale = px / 64.0
	l.color = Color(1.0, 0.60, 0.27)
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.range_item_cull_mask = mask
	l.range_z_min = -4096
	l.range_z_max = 4096
	var n := Node2D.new()                    # seen from above, a circle on the ground is pressed flat
	n.position = at
	if flat: n.scale = Vector2(1.0, 0.56)
	n.add_child(l)
	map.add_child(n)
	return [l, e]

func _flare(q: Dictionary) -> void:
	var size := float(q.get("size", 7.0)) * Z
	var foot := MapView.w2s(float(q["x"]), float(q["y"]))
	var tip := foot - Vector2(0, float(q["h"]) * Z)
	var n := Node2D.new()
	n.position = tip
	n.rotation = -map.lean
	n.z_index = 46
	map.add_child(n)
	var halo := Sprite2D.new()
	halo.texture = round_light()
	var am := CanvasItemMaterial.new()
	am.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	am.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	halo.material = am
	halo.modulate = Color(1.0, 0.46, 0.16)
	halo.position = Vector2(size * 0.16, -size * 0.42)
	halo.scale = Vector2.ONE * size / 64.0 * 2.1
	n.add_child(halo)
	var p := Polygon2D.new()
	var wd := size * 1.1
	p.polygon = PackedVector2Array([Vector2(-wd * 0.225, -size * 1.13), Vector2(wd * 0.775, -size * 1.13), Vector2(wd * 0.775, size * 0.07), Vector2(-wd * 0.225, size * 0.07)])
	p.texture = round_light()                # (only so that there are UVs)
	p.uv = PackedVector2Array([Vector2(0, 0), Vector2(128, 0), Vector2(128, 128), Vector2(0, 128)])
	var mt := ShaderMaterial.new()
	mt.shader = load("res://shaders/flare.gdshader")
	p.material = mt
	n.add_child(p)
	var r := float(q.get("r", 55.0)) * 67.9
	var ls: Array = [_lamp(foot, r, true, 1, 1.15)]
	if map.def["rig"].has("whole"): ls.append(_lamp(tip, r * 0.95, false, RIG_MASK, 1.5))
	if map.def["rig"].has("below"): ls.append(_lamp(foot + Vector2(0, float(map.def["rig"]["below"].get("drop", 20.0)) * Z), r * 1.15, true, DEEP_MASK, 0.95))
	_flares.append({"def": q, "node": n, "mat": mt, "lights": ls, "halo": halo, "power": 0.0, "want": 0.0, "seed": randf() * 9.0})

func burning(id := "") -> float:
	## How strongly it burns: 0 = out, 0.35 = turned down, 1 = as always.
	for f in _flares:
		if id == "" or String(f["def"].get("id", "")) == id: return float(f["want"])
	return 0.0

func _slow() -> void:
	for f in _flares:
		var q: Dictionary = f["def"]
		f["want"] = 0.0 if q.has("if") and not bool(G.eval(q["if"])) else 0.38 if q.has("low") and bool(G.eval(q["low"])) else 1.0
	if _sea != null: _sea.set_shader_parameter("level", Tide.level(float(G.state["time"]) + (map._clock if not map.in_combat else 0.0)))
	for q in _alt:
		var on := bool(G.eval(q["if"]))
		if on == bool(q["on"]): continue
		q["on"] = on
		for t in q["tiles"]: (t[0] as Sprite2D).texture = t[2] if on else t[1]
	for h in _hung: h["node"].visible = bool(G.eval(h["def"]["if"])) if h["def"].has("if") else true

func _show() -> void:
	var dark: float = clampf((0.95 - map.daylight()) / 0.45, 0.0, 1.0)
	var gust: float = {"storm": 1.25, "rain": 0.8, "sandstorm": 1.2, "fog": 0.25}.get(String(G.state.get("weather", "")), 0.5)
	for f in _flares:
		var w: float = f["power"]
		var flick: float = 0.90 + 0.07 * sin(_t * 7.3 + f["seed"]) + 0.05 * sin(_t * 17.1 + f["seed"] * 2.0) + 0.04 * sin(_t * 2.1)
		f["node"].visible = w > 0.02
		f["mat"].set_shader_parameter("power", w)
		f["mat"].set_shader_parameter("wind", gust)
		f["halo"].modulate.a = (0.10 + 0.34 * dark) * w * flick
		for l in f["lights"]:
			var e: float = float(l[1]) * w * flick * (0.05 + 0.95 * dark)
			l[0].energy = e
			l[0].enabled = e > 0.02
	for g in _glow: g.visible = dark > 0.25
	for l in _pool: l[0].energy = float(l[1]) * (0.10 + 0.90 * map.daylight())

func covered(at: Vector2) -> bool:
	## Is there something of it in front of this point of the world?
	if _mask.is_empty(): return false
	var q := (at - _mask_at) / 32.0
	var y := int(floor(q.y))
	var x := int(floor(q.x))
	return y >= 0 and y < _mask.size() and x >= 0 and x < String(_mask[y]).length() and String(_mask[y])[x] == "1"

func hides_player() -> bool:
	if _whole == null or map.player == null: return false
	for o in [Vector2(0, -50), Vector2(-90, 0), Vector2(90, 0), Vector2(0, 50), Vector2(0, -130)]:
		if covered(map.player.position + o): return true
	return false

func _process(dt: float) -> void:
	_t += dt
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.5
		_slow()
	for f in _flares: f["power"] = move_toward(f["power"], f["want"], dt * 0.45)
	if _whole != null: _whole.modulate.a = move_toward(_whole.modulate.a, SEEN if hides_player() else 1.0, dt * FADE)
	_show()
