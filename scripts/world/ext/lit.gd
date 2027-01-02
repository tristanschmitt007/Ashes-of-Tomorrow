extends Node
## Map extension "lit": windows with a lamp behind them. A ship or a house that somebody lives in gets "lit" on the map (a prop or a zone with a roof):
##   "lit": {"from": 17.5, "to": 22.5, "morning": [5, 8], "if": "<condition>", "e": 1.0, "tint": "#ffffff"}     everything may be left out: {} = from dusk to dawn
## and its picture a second one with nothing in it but the light of its panes (tools/kit_glow.py; "glow" in the manifests says which strips have any).
## The light is laid over the picture strip by strip, so that somebody in front of the house stays in front of it. By day it is off and costs nothing.
##
## Street lamps need no second picture: "shine": [x, y, half width, half height] in the props manifest says where (in pixels of the picture) the rim
## of the shade is. As long as the light of such a lamp burns, a bright edge and a haze lie under the shade.
const TICK := 0.5

var map
var _all: Array = []                    # {node, e, def, off, now}
var _lamps: Array = []                  # {node, L: the entry of it in map.lights}
var _shine: ImageTexture
var _mat: CanvasItemMaterial
var _t := 0.0
var _ready_ := false

func attach(m) -> void:
	map = m

func _collect() -> void:
	## Not in attach(): the shells of houses (ext/shells.gd) are taken over after it.
	_ready_ = true
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if p["def"].get("lit") is Dictionary and p["node"] is Node2D: _light(p["node"], "props", map._prop_sprite_name(p["def"]), p["def"]["lit"], String(pid))
	var shells = map.ext.get("shells")
	for z in map.zones:
		var zd: Dictionary = z["def"]
		if not (zd.get("lit") is Dictionary): continue
		var node = z["roof"]
		if node == null and shells != null:
			for s in shells._sh:
				if s["zid"] == String(zd.get("id", "")) and s["pos"] == Vector2i(int(zd["x"]), int(zd["y"])): node = s["node"]
		if node is Node2D: _light(node, "roofs", "%s_%dx%d" % [zd.get("roof", ""), int(zd["w"]), int(zd["h"])], zd["lit"], String(zd.get("id", "")))
	for L in map.lights:
		var p = L["prop"]
		if p is Dictionary and p.get("node") is Node2D and p.has("rect"):
			var sh: Array = DB.manifests["props"].get(String(map._prop_sprite_name(p["def"])), {}).get("shine", [])
			if sh.size() == 4: _lamp(p, sh, L)
	if _all.is_empty() and _lamps.is_empty(): set_process(false)

static func _haze() -> ImageTexture:
	## What is to be seen of a lamp that looks down, from above: the near edge of the shade lit from inside, and the light in the air below it.
	## The shade is 32 pixels to either side of the middle of this picture, the rim of it an ellipse half as high.
	var im := Image.create(192, 144, false, Image.FORMAT_RGBA8)
	for y in 144:
		for x in 192:
			var u := (x - 95.5) / 32.0
			var v := (y - 47.5) / 16.0
			var r := sqrt(u * u + v * v)
			var rim := exp(-pow((r - 0.97) / 0.055, 2.0)) * smoothstep(-0.05, 0.55, v) if r > 0.01 else 0.0
			var below := smoothstep(0.90, 1.12, r) if v > 0.0 else smoothstep(1.0, 1.9, r) * 0.35      # the shade keeps the light from going up
			var air := exp(-(u * u * 0.55 + pow(maxf(0.0, (v - 0.9) * 0.5), 2.0) * 0.60 + pow(minf(0.0, (v - 0.9) * 0.5), 2.0) * 2.4)) * below
			var edge := clampf(minf(minf(x, 191 - x) / 24.0, minf(y, 143 - y) / 20.0), 0.0, 1.0)
			var a := clampf(rim + air * 0.42, 0.0, 1.0) * edge
			im.set_pixel(x, y, Color(a, a, a, 1.0))
	return ImageTexture.create_from_image(im)

func _lamp(p: Dictionary, sh: Array, L: Dictionary) -> void:
	if _shine == null: _shine = _haze()
	if _mat == null: _mat = _add_mat()
	var k: float = p["k"]
	var at: Vector2 = (p["rect"] as Rect2).position + Vector2(float(sh[0]), float(sh[1])) / k      # the middle of the rim, on the map
	var s := Sprite2D.new()
	s.name = "shine"
	s.texture = _shine
	s.material = _mat
	s.light_mask = 0
	var host: Node2D = p["node"]
	var key := -1e9
	for c in host.get_children():
		if c is Sprite2D and (c as Sprite2D).region_enabled: key = maxf(key, c.position.y)
	var kk := Vector2(float(sh[2]) / 32.0, float(sh[3]) / 16.0) / k                                  # size of the haze on the map
	var mid := Vector2(0.0, 24.0) * kk                                                               # the rim is above the middle of the picture
	if host is Sprite2D:
		s.position = (at + mid - host.position) / host.scale
		s.scale = kk / host.scale
	else:
		s.position = Vector2(at.x, key + 0.1)
		s.scale = kk
		s.offset = Vector2(0.0, (at.y + mid.y - key - 0.1) / kk.y)
	s.modulate = Color(0, 0, 0)
	s.visible = false
	host.add_child(s)
	_lamps.append({"node": s, "L": L, "c": (L["node"] as PointLight2D).color.lerp(Color.WHITE, 0.45)})

static func _add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

func _light(node: Node2D, cat: String, name: String, d: Dictionary, id: String) -> void:
	var strips: Array = DB.manifests[cat].get(name, {}).get("glow", [])
	if strips.is_empty(): return
	var tex := DB.tex("%s/%s_glow.png" % [cat, name])
	if tex == null: return
	if _mat == null: _mat = _add_mat()
	var g := Node2D.new()
	g.name = "lit"
	g.y_sort_enabled = true
	var parts: Array = node.get_children().filter(func(c): return c is Sprite2D and (c as Sprite2D).region_enabled)
	for i in strips:
		if int(i) >= parts.size(): continue
		var of: Sprite2D = parts[int(i)]
		var k := float(tex.get_width()) / maxf(1.0, of.texture.get_width())        # either picture may have been made smaller (texture quality)
		var s := Sprite2D.new()
		s.centered = false
		s.texture = tex
		s.region_enabled = true
		s.region_rect = Rect2(of.region_rect.position * k, of.region_rect.size * k)
		s.position = of.position + Vector2(0, 0.05)                                 # right after the strip it belongs to
		s.scale = of.scale / k
		s.offset = (of.offset - Vector2(0, 0.05) / of.scale) * k
		s.material = _mat
		s.light_mask = 0
		g.add_child(s)
	node.add_child(g)
	g.visible = false
	if d.has("tint"):                        # foxfire behind the same panes as a lamp, or the other way round: the picture in grey, and then the colour
		var sh := ShaderMaterial.new()
		sh.shader = load("res://shaders/lit_tint.gdshader")
		sh.set_shader_parameter("tint", Color(String(d["tint"])))
		for s in g.get_children(): s.material = sh
	_all.append({"node": g, "def": d, "off": float(absi(hash(id)) % 100) / 100.0, "now": -1.0, "want": 0.0, "id": id})

func want(L: Dictionary) -> float:
	## How bright these windows should be now. Nobody lights the lamps at the same minute as the neighbours.
	var d: Dictionary = L["def"]
	if d.has("if") and not G.eval(d["if"]): return 0.0
	var off: float = L["off"]
	var h: float = fposmod(float(G.state["time"]) / 60.0, 24.0)
	var dark := clampf((0.80 - 0.25 * off - map.daylight()) / 0.25, 0.0, 1.0)
	if dark <= 0.0: return 0.0
	var on := not d.has("from") or _within(h, float(d["from"]), float(d.get("to", 6.0)) + (off - 0.5) * 0.9)
	if not on and d.has("morning"): on = _within(h, float(d["morning"][0]) + off * 0.8, float(d["morning"][1]))
	return dark * float(d.get("e", 1.0)) if on else 0.0

static func _within(h: float, a: float, b: float) -> bool:
	a = fposmod(a, 24.0)
	b = fposmod(b, 24.0)
	return h >= a and h < b if a <= b else h >= a or h < b

func lamps_on() -> int: return _lamps.filter(func(q): return is_instance_valid(q["node"]) and q["node"].visible).size()

func count() -> int: return _all.filter(func(L): return float(L["now"]) > 0.05).size()

func _process(dt: float) -> void:
	if not _ready_: _collect()
	_t -= dt
	var look := _t <= 0.0
	if look: _t = TICK
	for q in _lamps:
		if not is_instance_valid(q["node"]) or not is_instance_valid(q["L"]["node"]): continue
		var e := clampf(((q["L"]["node"] as PointLight2D).energy / maxf(0.01, float(q["L"]["energy"])) - 0.13) / 0.7, 0.0, 1.0)      # with the flicker of its light; by day a tenth of it is left, which is not to be seen
		if e < 0.02:
			if q["node"].visible: q["node"].visible = false
			continue
		q["node"].visible = true
		q["node"].modulate = Color(q["c"].r * e, q["c"].g * e, q["c"].b * e)
	for L in _all:
		if not is_instance_valid(L["node"]): continue            # the ship has sailed
		var g: Node2D = L["node"]
		if look: L["want"] = want(L)
		if float(L["now"]) == float(L["want"]): continue
		L["now"] = float(L["want"]) if float(L["now"]) < 0.0 else move_toward(float(L["now"]), float(L["want"]), dt * 1.6)
		g.visible = float(L["now"]) > 0.004
		g.modulate = Color(1, 1, 1, float(L["now"]))
