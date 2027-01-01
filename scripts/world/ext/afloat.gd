extends Node
## Map extension "afloat": a town that swims (Drijfmarkt). The water is the tide extension's ("tide": {"still": metres, ...}); this draws what lies on it.
## A map with the key "afloat" gets it:
##   "afloat": {"ponts": [[x, y, "a_x"], ..], "sides": [[x, y, "a_x"], ..]}     4 x 4 m of street (dm_pont_*), and the near edge of one, 4 m long (dm_side_*)
## The decks of everything, pontoons and boats, are at height 0; the water stands DROP metres lower. So whatever is below the decks is drawn before all of
## them: first the water, then what it mirrors, then the sides of hulls and pontoons (props with "low": true too), then the streets, then the decks of the boats.
## Props and zones with "mirror" are seen again in the water: "mirror": true = it stands on a deck, 0 = it stands in the water itself, a number = that share of it.
## "when": "<condition>" on a prop = it is only seen while that holds; looked at again whenever the town has moved on (the shore it lies at is another one then).
## "lady": {"path": [[x, y], ..], "until": "<condition>"} = something large and old swims round under the streets, and one sees its back.
const DROP := 0.76
const PX := 58.8

var map
var _glow: Array = []                     # {m: ShaderMaterial, src: Node2D (the lit windows it copies), node}
var _t := 0.0
var _lady: Lady = null
var _when: Array = []                     # {if, nodes}
var _n := -1                              # how often it had moved when that was looked at last

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("afloat", {})
	set_process(false)
	if d.is_empty(): return
	var deep := _layer(-12)
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		var pd: Dictionary = p["def"]
		if not (p["node"] is CanvasItem): continue
		if pd.get("low", false): (p["node"] as CanvasItem).z_index = -1       # one under what lies flat (-10)
		var n0 := deep.get_child_count()
		if pd.has("mirror"): _mirror(deep, "props", map._prop_sprite_name(pd), p["rect"], pd["mirror"], p["node"], bool(pd.get("low", false)))
		if pd.has("when"): _when.append({"if": String(pd["when"]), "nodes": [p["node"]] + deep.get_children().slice(n0)})
	for z in map.zones:
		var zd: Dictionary = z["def"]
		if zd.has("mirror") and zd.has("roof") and z["roof"] != null or zd.has("mirror") and _shell(zd) != null:
			var nm := "%s_%dx%d" % [zd.get("roof", ""), int(zd["w"]), int(zd["h"])]
			var me: Dictionary = DB.manifests["roofs"].get(nm, {})
			var tex := DB.tex("roofs/%s.png" % nm)
			if me.is_empty() or tex == null: continue
			_mirror(deep, "roofs", nm, Rect2(MapView.w2s(int(zd["x"]), int(zd["y"])) - Vector2(me["anchor"][0], me["anchor"][1]), tex.get_size() / float(me.get("s", 1))), zd["mirror"], z["roof"] if z["roof"] != null else _shell(zd), false)
	var low := _layer(-11)
	for e in d.get("sides", []): _piece(low, "dm_side_%s" % e[2], int(e[0]), int(e[1]))
	var deck := _layer(-11)
	for k in d.get("ponts", []): _piece(deck, "dm_pont_%s" % k[2], int(k[0]), int(k[1]))
	var ld: Dictionary = d.get("lady", {})
	if not ld.is_empty() and not bool(G.eval(String(ld.get("until", "false")))):
		_lady = Lady.new()
		_lady.way = ld["path"].map(func(q): return Vector2(q[0], q[1]))
		_lady.z_index = -13
		map.add_child(_lady)
		map.move_child(_lady, deep.get_index())                       # above the water, below what the water mirrors
	_look()
	set_process(not _glow.is_empty() or not _when.is_empty())

func lady(): return _lady if is_instance_valid(_lady) else null

class Lady extends Node2D:
	## A catfish as long as a boat, seen from above through green water: a dark back that bends as it swims, and is gone under the next street.
	const LONG := 9.5
	const WIDE := [.10, .62, .92, 1.0, .98, .9, .76, .62, .48, .36, .26, .19, .15, .24, .42, .05]      # half its width, from the nose to the end of the tail
	var way: Array = []
	var s := 0.0
	var _len := 0.0
	var _seg: Array = []
	var _t := 0.0
	func _ready() -> void:
		var pts: Array = []                            # the corners are swum round
		for i in way.size():
			for k in 8: pts.append((way[i - 1] as Vector2).cubic_interpolate(way[i], way[i - 2], way[(i + 1) % way.size()], k / 8.0))
		for i in pts.size():
			_seg.append([_len, pts[i]])
			_len += (pts[i] as Vector2).distance_to(pts[(i + 1) % pts.size()])
		s = fmod(float(G.state["time"]) * 7.0, _len)
	func at(q: float) -> Vector2:
		q = fposmod(q, _len)
		var i := _seg.bsearch_custom(q, func(e, v): return float(e[0]) < float(v)) - 1
		i = posmod(i, _seg.size())
		var j := (i + 1) % _seg.size()
		var l: float = (float(_seg[j][0]) if j > 0 else _len) - float(_seg[i][0])
		return (_seg[i][1] as Vector2).lerp(_seg[j][1], clampf((q - float(_seg[i][0])) / maxf(l, 0.01), 0.0, 1.0))
	func _process(dt: float) -> void:
		_t += dt
		s = fposmod(s + dt * (0.9 + 0.35 * sin(_t * 0.23)), _len)
		queue_redraw()
	func _shape(grow: float) -> PackedVector2Array:
		var l := PackedVector2Array()
		var r := PackedVector2Array()
		for i in WIDE.size():
			var f := float(i) / (WIDE.size() - 1)
			var p := at(s - f * LONG)
			var d := (at(s - f * LONG + 0.4) - at(s - f * LONG - 0.4)).normalized().orthogonal()
			p += d * sin(_t * 1.5 - f * 5.0) * 0.55 * f * f
			var w := (float(WIDE[i]) + grow) * 0.95
			l.append(MapView.w2s(p.x + d.x * w, p.y + d.y * w) + Vector2(0, 62))
			r.append(MapView.w2s(p.x - d.x * w, p.y - d.y * w) + Vector2(0, 62))
		r.reverse()
		l.append_array(r)
		return l
	func _draw() -> void:
		for q in [[0.34, 0.05], [0.18, 0.07], [0.04, 0.10], [-0.06, 0.12]]:
			var poly := _shape(q[0])
			if not Geometry2D.triangulate_polygon(poly).is_empty(): draw_colored_polygon(poly, Color(0.01, 0.025, 0.02, q[1]))

func _look() -> void:
	if _n == G.drift_count(): return
	_n = G.drift_count()
	for e in _when:
		var on := bool(G.eval(e["if"]))
		for c in e["nodes"]: if is_instance_valid(c): (c as CanvasItem).visible = on

func _shell(zd: Dictionary):
	var sh = map.ext.get("shells")
	if sh == null: return null
	for s in sh._sh:
		if s["zid"] == String(zd.get("id", "")): return s["node"]
	return null

func _layer(z: int) -> Node2D:
	var n := Node2D.new()
	n.z_index = z
	map.add_child(n)
	return n

func _piece(to: Node2D, name: String, x: int, y: int) -> void:
	var me: Dictionary = DB.manifests["props"].get(name, {})
	var tex := DB.tex("props/%s.png" % name)
	if tex == null or me.is_empty(): return
	var s := Sprite2D.new()
	s.centered = false
	s.texture = tex
	s.scale = Vector2.ONE / float(me.get("s", 1))
	s.position = MapView.w2s(x + float(me["size"][0]) * 0.5, y + float(me["size"][1]) * 0.5) - Vector2(me["anchor"][0], me["anchor"][1])
	to.add_child(s)

func _foot(cat: String, name: String, r: Rect2) -> PackedFloat32Array:
	## For every 24 px of the picture how far down it stands on the ground.
	var out := PackedFloat32Array()
	var me: Dictionary = DB.manifests[cat].get(name, {})
	if me.has("water"):                       # measured exactly there
		for v in me["water"]: out.append(float(v))
		return out
	var base: Array = me.get("line", me.get("base", []))
	var step := 24.0
	if cat == "roofs":
		var b: Dictionary = preload("res://scripts/systems/buildings.gd").shell(name.get_slice("_%dx" % int(me["size"][0]), 0))
		base = b.get("base", [])
		step = float(b.get("step", 12))
	var n := int(ceil(r.size.x / 24.0)) + 1
	out.resize(n)
	if base.is_empty():                       # one thing on its tiles: the line through the middle of its near faces
		var sz: Array = me.get("size", [1, 1])
		var an: Array = me.get("anchor", [0, 0])
		var cx := float(an[0]) + (float(sz[0]) - float(sz[1])) * 24.0
		var cy := float(an[1]) + (float(sz[0]) + float(sz[1])) * 12.0 - 12.0
		for i in n: out[i] = clampf(cy - absf(i * 24.0 - cx) * 0.5, 0.0, r.size.y)
		return out
	for i in n:
		var v := 0.0
		var k := int(i * 24.0 / step)
		var near: Array = []                 # the poles of an awning are not the foot of a house: the middle one of a few neighbours
		for j in range(k - int(60.0 / step), k + int(60.0 / step) + 1):
			if j >= 0 and j < base.size() and float(base[j]) > 0.0: near.append(float(base[j]))
		if not near.is_empty() and k < base.size() + 2:
			near.sort()
			v = near[near.size() / 2]
		out[i] = v
	return out

func _mirror(to: Node2D, cat: String, name: String, r: Rect2, how, src, low: bool) -> void:
	var tex := DB.tex("%s/%s.png" % [cat, name])
	if tex == null: return
	var ft := _foot(cat, name, r)
	var in_water: bool = low or ((how is float or how is int) and float(how) == 0.0)
	var gap := 0.0 if in_water else DROP * PX
	var hi := 1.0e9
	var deepest := 0.0
	for v in ft:
		if v > 0.0: hi = minf(hi, v)
		deepest = maxf(deepest, v)
	if hi > 9.0e8: return
	var tall := minf(deepest, 300.0)
	var q := Rect2(r.position + Vector2(0, hi + gap), Vector2(r.size.x, deepest - hi + tall + gap))
	var img := Image.create_from_data(ft.size(), 1, false, Image.FORMAT_RF, ft.to_byte_array())
	img.convert(Image.FORMAT_RH)
	var foot := ImageTexture.create_from_image(img)
	var k := 0.62 * (1.0 if how is bool or in_water else float(how))
	_quad(to, tex, q, foot, r.size, hi + gap, gap, k, "res://shaders/mirror.gdshader")
	if not (DB.manifests[cat].get(name, {}) as Dictionary).has("glow"): return
	var g := _quad(to, DB.tex("%s/%s_glow.png" % [cat, name]), q, foot, r.size, hi + gap, gap, 0.0, "res://shaders/mirror_glow.gdshader")
	if g != null: _glow.append({"node": g, "src": src, "k": k * 1.5, "now": -1.0})

func _quad(to: Node2D, tex: Texture2D, q: Rect2, foot: Texture2D, pic: Vector2, top: float, gap: float, k: float, sh: String) -> Polygon2D:
	if tex == null: return null
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([q.position, q.position + Vector2(q.size.x, 0), q.end, q.position + Vector2(0, q.size.y)])
	var s := tex.get_size()
	var v := q.size.y / pic.y                                                      # (a Polygon2D counts its uv in pixels of the texture)
	p.uv = PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * v), Vector2(0, s.y * v)])
	p.texture = tex
	var m := ShaderMaterial.new()
	m.shader = load(sh)
	m.set_shader_parameter("noise_tex", DB.floor_noise())
	m.set_shader_parameter("foot", foot)
	m.set_shader_parameter("pic", pic)
	m.set_shader_parameter("strips", float(foot.get_width()))
	m.set_shader_parameter("top", top)
	m.set_shader_parameter("gap", gap)
	m.set_shader_parameter("strength", k)
	p.material = m
	to.add_child(p)
	return p

func _process(dt: float) -> void:
	## The lamps in the water are as bright as the lamps themselves (ext/lit.gd).
	_t -= dt
	if _t > 0.0: return
	_t = 0.4
	if not _when.is_empty(): _look()
	for g in _glow:
		var v := 0.0
		if is_instance_valid(g["src"]):
			var l = (g["src"] as Node).get_node_or_null("lit")
			if l != null and l.visible: v = (l as CanvasItem).modulate.a * maxf((l as CanvasItem).modulate.r, 0.0)
		if is_equal_approx(v, g["now"]): continue
		g["now"] = v
		g["node"].visible = v > 0.01
		(g["node"].material as ShaderMaterial).set_shader_parameter("strength", v * float(g["k"]))
