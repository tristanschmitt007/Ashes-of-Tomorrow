extends Node
## Biome ambience (A15). Map extension: reach it with G.mapview.ext["ambient"].
##
## For every outdoor map it reads the biome (the map's own "biome", else the biome of the map's region, see
## data/biomes.json) and adds what the biome looks like in the air:
##   tint             multiplied into the daylight colour by MapView._update_ambient() through grade()
##   fog              a standing haze over the screen, thicker at dawn, dusk and night
##   particles        drifting ambience by day: pollen, leaves, leaves_red, ash, mist, dust, snow, spores, glints
##   night_particles  fireflies (world space, they glow in the dark)
##   snow             in a biome with "snow": true rain falls as snow and some of it always lies (ext/sky.gd draws the weather)
##   weather          a map without its own weather list gets the list of its biome
## Tall trees, bushes and signs standing in front of the player fade so that he is never hidden behind a crown.
## At night the wind ambience gives way to the night ambience. Indoor maps ("outdoor": false) get nothing.
## Other scripts: biome_id, biome (the entry, with the overrides of the region), static biome_of(def), static biome_entry(def).

const MAPGEN := "res://scripts/systems/mapgen.gd"
const FADE_PREFIX := ["tree_", "bush_", "sign_", "reed_", "g_cattails", "g_oak", "g_birch", "g_pine", "g_acacia", "g_joshua", "g_dead", "g_sapling", "g_bush"]
const FADE_MIN_H := 2.4            # metres: lower things cannot hide a person
const FADE_ALPHA := 0.2
const SOLID_ALPHA := 0.74          # houses, roofs, walls, wrecks, towers: only slightly see-through, the house stays a house;
                                   # the person behind it is seen through a soft window (shaders/see_through.gdshader)
const SOLID_MIN_H := 1.9           # metres: a container or a lorry hides a person, a car does not
const FADE_BODY := [Vector2(0, -96), Vector2(0, -52), Vector2(0, -12), Vector2(-14, -60), Vector2(14, -60)]      # sample points on a person, from the feet
const FADE_NEAR := [Vector2(0, -96), Vector2(0, -52), Vector2(0, -12), Vector2(-14, -60), Vector2(14, -60),      # the player also keeps a clear ring around him
	Vector2(-64, -50), Vector2(64, -50), Vector2(-46, -112), Vector2(46, -112), Vector2(0, -140), Vector2(-52, 6), Vector2(52, 6)]

var map
var biome_id := ""
var biome: Dictionary = {}
var tint := Color.WHITE
var fog := 0.0
var _layer: CanvasLayer
var _veil: ColorRect
var _nodes: Array = []                                  # screen-space particle nodes of the current state
var _world_nodes: Array = []                            # world-space particle nodes (fireflies)
var _state := ""
var _poll := 0.0
var _tall: Array = []                                   # [{p, a, solid}] runtime props that can hide the player
var _roofs: Array = []                                  # [{z, tex, tl, k, a, t}] roofs and whole-building pictures
var _wall_a := {}                                       # wall or door tile -> alpha now (only tiles that are or were faded)
var _wall_t := {}                                       # wall or door tile -> true while it should be see-through
var _hole_mat: ShaderMaterial                           # shared by everything that is in the way of somebody
var _hole_snow := {}                                    # material of a thing with snow on it -> its window
var _hole_at: Array = []                                # the people the window opens for (actors)
var _in_hidden := {}                                    # instance id -> {n, p}: furniture and people in a house that is shown thin
var _fade_t := 0.0
var _last_hex := Vector2i(-99, -99)
var _soft: Texture2D
var _leaf: Texture2D
var _flake: Texture2D
var _amb_night := false

# ---------------------------------------------------------------- biome lookup
static func biome_of(def: Dictionary) -> String:
	## Biome id of a map definition: its own "biome", else the biome of its region, else "wasteland".
	var b := String(def.get("biome", ""))
	if b == "": b = String(DB.regions.get(String(def.get("region", "")), {}).get("biome", "wasteland"))
	if not DB.biomes.has(b): b = "wasteland"
	return b

static func biome_entry(def: Dictionary) -> Dictionary:
	## The biome entry for a map, with the overrides its region carries in data/regions.json (not for a map with its own "biome").
	var region_id := String(def.get("region", ""))
	if ResourceLoader.exists(MAPGEN):
		var enc := {}
		if String(def.get("biome", "")) != "" and String(def.get("biome", "")) != String(DB.regions.get(region_id, {}).get("biome", "")): enc["biome"] = def["biome"]
		return load(MAPGEN).biome_data(region_id, enc)
	var e: Dictionary = (DB.biomes.get(biome_of(def), {}) as Dictionary).duplicate(true)
	e["id"] = biome_of(def)
	return e

# ---------------------------------------------------------------- wiring
func attach(m) -> void:
	map = m
	if not map.def.get("outdoor", true): return
	biome = biome_entry(map.def)
	biome_id = String(biome.get("id", biome_of(map.def)))
	tint = Color(String(biome.get("tint", "#ffffff")))
	fog = clampf(float(biome.get("fog", 0.0)), 0.0, 1.0)
	if not map.def.has("weather") and biome.get("weather", []) is Array and not (biome.get("weather", []) as Array).is_empty():
		map.def["weather"] = (biome["weather"] as Array).duplicate()
	_soft = map._soft_tex
	_leaf = _make_leaf()
	_flake = _make_flake()
	_layer = CanvasLayer.new()
	_layer.layer = 1
	add_child(_layer)
	_veil = ColorRect.new()
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.color = Color(1, 1, 1, 0)
	_layer.add_child(_veil)
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if p.get("node") == null or p.get("tex") == null: continue
		var nm := String(p["def"].get("prop", ""))
		var plant := false
		for pre in FADE_PREFIX:
			if nm.begins_with(pre): plant = true
		if plant:
			if float(p.get("height", 0.0)) >= FADE_MIN_H: _tall.append({"p": p, "a": 1.0, "solid": false})
		elif float(p.get("height", 0.0)) >= SOLID_MIN_H and not bool(p["def"].get("flat", false)) and not p["def"].has("door"):
			_tall.append({"p": p, "a": 1.0, "solid": true})      # wrecks, containers, towers, tanks, cupboards: anything a person disappears behind
	if map.ext.has("lakes"):
		for e in map.ext["lakes"].tall(): _tall.append({"p": e, "a": 1.0, "solid": true})      # the rocks on the bank of a lake
	_hole_mat = ShaderMaterial.new()
	_hole_mat.shader = load("res://shaders/see_through.gdshader")
	var rman: Dictionary = DB.manifests["roofs"]
	for z in map.zones:
		var zd: Dictionary = z["def"]
		var rn := "%s_%dx%d" % [zd.get("roof", ""), int(zd["w"]), int(zd["h"])]
		if not zd.has("roof") or not rman.has(rn): continue      # (the roof node of a building shell belongs to ext/shells.gd)
		_roofs.append({"z": z, "tex": DB.tex("roofs/%s.png" % rn), "tl": map.w2s(int(zd["x"]), int(zd["y"])) - Vector2(rman[rn]["anchor"][0], rman[rn]["anchor"][1]),
			"k": float(rman[rn].get("s", 1)), "a": 1.0, "t": 1.0})
	_refresh()

func _exit_tree() -> void:
	_hide_inside({})
	for n in _world_nodes:
		if is_instance_valid(n): n.queue_free()
	_world_nodes.clear()

# ---------------------------------------------------------------- called by MapView
func grade(col: Color) -> Color:
	## Daylight colour of the map -> the same with the biome's tint. Also keeps the haze as dark as the light.
	if biome.is_empty(): return col
	var out := Color(col.r * tint.r, col.g * tint.g, col.b * tint.b, col.a)
	_update_veil(out)
	return out

# ---------------------------------------------------------------- haze
func _update_veil(light: Color) -> void:
	if _veil == null: return
	var dl: float = map.daylight()
	var edge := sin(clampf(dl, 0.0, 1.0) * PI)                        # dawn and dusk: the haze stands thickest
	var a := fog * (0.16 + 0.10 * edge + 0.06 * (1.0 - dl))
	if map.weather == "fog": a *= 0.5                                  # the weather draws its own veil on top
	var lum := clampf(light.r * 0.3 + light.g * 0.59 + light.b * 0.11, 0.0, 1.0)
	var c := Color(0.80, 0.84, 0.82).lerp(tint, 0.6)
	_veil.color = Color(c.r * lum, c.g * lum, c.b * lum, clampf(a, 0.0, 0.3))

# ---------------------------------------------------------------- particles
func _state_key() -> String:
	var night: bool = map.daylight() < 0.25
	return "%s|%s|%d|%d" % [biome_id, map.weather, 1 if night else 0, G.perf_level("particles")]      # A39: the particle setting rebuilds them too

func _refresh() -> void:
	if biome.is_empty() or _layer == null: return
	_state = _state_key()
	for n in _nodes:
		if is_instance_valid(n): n.queue_free()
	for n in _world_nodes:
		if is_instance_valid(n): n.queue_free()
	_nodes.clear()
	_world_nodes.clear()
	var night: bool = map.daylight() < 0.25
	var quiet: bool = not bool(DB.weather(map.weather).get("calm", true))      # washes pollen, leaves and fireflies out of the air
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1600, 900)
	vs = Vector2(maxf(vs.x, 1600.0) + 100.0, maxf(vs.y, 900.0) + 100.0)
	var kind := String(biome.get("particles", ""))
	match kind:
		"pollen":
			if not night and not quiet and map.weather != "ash" and map.weather != "fog":
				_emit(_soft, 70, 11.0, Vector2(1, -0.25), 10, 30, 0.012, 0.028, Color(1.0, 0.96, 0.7, 0.55), vs, 40.0)
		"leaves":
			if not quiet: _emit(_leaf, 26 if not night else 10, 9.0, Vector2(0.45, 1), 40, 85, 0.7, 1.3, Color(0.62, 0.52, 0.22, 0.9), vs, 22.0, true)
		"leaves_red":
			if not quiet: _emit(_leaf, 34 if not night else 12, 9.0, Vector2(0.45, 1), 40, 85, 0.7, 1.3, Color(0.78, 0.26, 0.14, 0.92), vs, 22.0, true)
		"ash":
			if map.weather != "ash" and not quiet: _emit(_soft, 60, 10.0, Vector2(0.35, 1), 18, 48, 0.012, 0.026, Color(0.78, 0.76, 0.72, 0.45), vs, 30.0)
		"dust":
			if not quiet and map.weather != "ash": _emit(_soft, 46, 9.0, Vector2(1, 0.12), 26, 70, 0.012, 0.03, Color(0.8, 0.7, 0.54, 0.34), vs, 16.0)
		"mist":
			_emit(_soft, 16, 20.0, Vector2(1, 0.08), 6, 18, 5.0, 10.0, Color(0.84, 0.9, 0.88, 0.05 + 0.05 * fog), vs, 0.0)
		"snow":
			if not quiet:
				_emit(_flake, 70, 8.0, Vector2(-0.3, 1), 40, 90, 0.25, 0.6, Color(0.95, 0.97, 1.0, 0.7), vs, 16.0)
		"spores":
			if not quiet: _emit(_soft, 50, 12.0, Vector2(0.2, -1), 6, 20, 0.012, 0.026, Color(0.6, 0.95, 0.5, 0.5), vs, 60.0)
		"glints":
			if not night and (map.weather == "clear" or map.weather == "overcast"):
				_emit(_flake, 36, 0.9, Vector2(0, -1), 0, 4, 0.25, 0.7, Color(0.8, 1.0, 0.9, 0.9), vs, 180.0)
	if night and not quiet and String(biome.get("night_particles", "")) == "fireflies" and map.weather != "ash":
		_fireflies(vs)

func _ramp() -> Gradient:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 1))
	g.add_point(0.8, Color(1, 1, 1, 1))
	return g

func _emit(tex: Texture2D, amount: int, life: float, dir: Vector2, v0: float, v1: float, s0: float, s1: float, col: Color, area: Vector2, spread: float, tumble := false) -> CPUParticles2D:
	var lv: int = G.perf_level("particles")      # A39: setting "particles" 0 off | 1 half as many | 2 full
	if lv <= 0: return null
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = maxi(1, amount if lv >= 2 else amount / 2)
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = area * 0.6
	p.position = area * 0.5 - dir.normalized() * 120.0
	p.direction = dir.normalized()
	p.spread = spread
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = v0
	p.initial_velocity_max = v1
	p.scale_amount_min = s0
	p.scale_amount_max = s1
	p.color = col
	p.color_ramp = _ramp()
	if tumble:
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -160.0
		p.angular_velocity_max = 160.0
		p.gravity = Vector2(0, 14)
	_layer.add_child(p)
	_nodes.append(p)
	return p

func _fireflies(area: Vector2) -> void:
	## World space: they stay where they are when the camera moves. Unshaded and additive, so the night does not dim them.
	var lv: int = G.perf_level("particles")      # A39
	if lv <= 0: return
	var p := CPUParticles2D.new()
	p.texture = _soft
	p.amount = 46 if lv >= 2 else 23
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = area * 0.75
	p.direction = Vector2(1, 0)
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 16.0
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.07
	p.color = Color(0.78, 1.0, 0.42, 0.95)
	p.color_ramp = _ramp()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	p.material = mat
	p.z_index = 61
	p.position = map.cam.position if map.cam != null else Vector2.ZERO
	map.add_child(p)
	_world_nodes.append(p)

func _make_leaf() -> Texture2D:
	var img := Image.create(12, 6, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in 6:
		for x in 12:
			var u := (x + 0.5) / 12.0 * 2.0 - 1.0
			var v := (y + 0.5) / 6.0 * 2.0 - 1.0
			var d := absf(v) / maxf(0.05, pow(1.0 - u * u, 0.75))
			if d < 1.0: img.set_pixel(x, y, Color(1.0 - 0.25 * absf(v), 1.0 - 0.25 * absf(v), 1.0 - 0.25 * absf(v), clampf((1.0 - d) * 3.0, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _make_flake() -> Texture2D:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in 8:
		for x in 8:
			var d := Vector2(x - 3.5, y - 3.5).length() / 3.6
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d * d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if map == null or biome.is_empty() or _layer == null: return
	_poll += dt
	if _poll >= 0.5:
		_poll = 0.0
		if _state_key() != _state: _refresh()
		var night: bool = map.daylight() < 0.12
		if night != _amb_night and String(map.def.get("amb", "wind")) == "wind":
			_amb_night = night
			Audio.amb("night" if night else "wind")
	for n in _world_nodes:
		if is_instance_valid(n) and map.cam != null: n.position = map.cam.position
	_fade_tall(dt)

func _window(node, on: bool) -> void:
	## Gives a picture (or every strip of a big one) the shared window material, or takes it away again.
	if node is Sprite2D: _window_on(node, on)
	for ch in node.get_children():
		if ch is Sprite2D: _window_on(ch, on)

func _window_on(s: Sprite2D, on: bool) -> void:
	## (In a biome with snow things have a material of their own, ext/sky.gd: they get it back.)
	if on:
		if s.material == null: s.material = _hole_mat
		elif s.material is ShaderMaterial and (s.material as ShaderMaterial).shader.resource_path.ends_with("snow_cap.gdshader"):
			s.set_meta("mat0", s.material)
			s.material = _hole_for(s.material)
	elif s.material == _hole_mat: s.material = null
	elif s.has_meta("mat0"):
		s.material = s.get_meta("mat0")
		s.remove_meta("mat0")

func _hole_for(snowy: ShaderMaterial) -> ShaderMaterial:
	## The window for a thing with snow on it: the same window, and the snow stays where it was.
	if not _hole_snow.has(snowy):
		var h: ShaderMaterial = _hole_mat.duplicate()
		for q in ["snow", "flat_k", "top_k", "top_tex", "twig_k", "cap_max", "cap_px", "bark_k", "own_k", "white_tex", "thin_k"]:
			var v = snowy.get_shader_parameter(q)
			if v != null: h.set_shader_parameter(q, v)
		_hole_snow[snowy] = h
	return _hole_snow[snowy]

func window_snow(s: float) -> void:
	for m in _hole_snow: _hole_snow[m].set_shader_parameter("snow", s)

func _inside_of(rc: Rect2i, want: Dictionary) -> void:
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		var n = p.get("node")
		if n == null or not is_instance_valid(n) or p["def"].has("door") or bool(p["def"].get("flat", false)) or (p["tiles"] as Array).is_empty(): continue
		if rc.has_point(p["tiles"][0]): want[n.get_instance_id()] = {"n": n, "p": p}
	for a in map.actors:
		if a != map.player and is_instance_valid(a) and rc.has_point(a.hex): want[a.get_instance_id()] = {"n": a, "p": null}

func _hide_inside(want: Dictionary) -> void:
	## Props are switched off, people are veiled (Actor.set_veiled: hover, quest marks and bosses read "visible").
	for iid in want:
		if _in_hidden.has(iid): continue
		var n = want[iid]["n"]
		if n is Actor:
			(n as Actor).set_veiled(true)
			_in_hidden[iid] = want[iid]
		elif (n as CanvasItem).visible:
			(n as CanvasItem).visible = false
			_in_hidden[iid] = want[iid]
	var back: Array = []
	for iid in _in_hidden:
		if not want.has(iid): back.append(iid)
	for iid in back:
		var r: Dictionary = _in_hidden[iid]
		_in_hidden.erase(iid)
		var n = r["n"]
		if not is_instance_valid(n): continue
		if n is Actor: (n as Actor).set_veiled(false)
		elif r["p"] == null or not (r["p"]["tiles"] as Array).is_empty(): (n as CanvasItem).visible = true      # (a puzzle may have taken it away meanwhile)

func _strip_over(node: Node, at: Vector2) -> bool:
	## Is a big picture drawn over a person whose feet are at `at`? MapView._make_sprite cuts big pictures into 24 px
	## strips, each with its own depth (and ext/shells.gd moves those of a building to its real walls): the strip at
	## his screen column decides.
	for ch in node.get_children():
		if ch is Sprite2D and at.x >= ch.position.x and at.x < ch.position.x + 24.0: return ch.position.y > at.y
	return false

func people(fight: bool = map.in_combat) -> Array:
	## Whom things may turn see-through for: [{pos, seen, actor}], the player first. In a fight everybody near him is
	## looked at, but houses, walls and wrecks only open for those he has a line of sight to ("seen"): nobody is given
	## away by a wall going thin.
	var out: Array = [{"pos": map.player.position, "seen": true, "actor": map.player}]
	if fight:
		for a in map.actors:
			if a != map.player and is_instance_valid(a) and not a.dead and a.visible and a.position.distance_to(map.player.position) < 900.0:
				out.append({"pos": a.position, "seen": map.los(map.player.hex, a.hex), "actor": a})
	return out

var _tall_near: Array = []                              # the part of _tall around the player
var _tall_hex := Vector2i(-9999, -9999)
var _tall_n := -1
func _near_tall() -> void:
	## On a wide map only what stands around the player is looked at; the list is renewed when he has gone some way.
	var ph: Vector2i = map.player.hex
	if _tall_n == _tall.size() and maxi(absi(ph.x - _tall_hex.x), absi(ph.y - _tall_hex.y)) < 6: return
	_tall_hex = ph
	_tall_n = _tall.size()
	_tall_near.clear()
	var around := Rect2(map.player.position - Vector2(2400, 1700), Vector2(4800, 3400))
	for e in _tall:
		if float(e["a"]) < 1.0 or around.intersects(e["p"].get("rect", around)): _tall_near.append(e)

func _fade_tall(dt: float) -> void:
	## What stands between the camera and the player turns see-through while he is behind it: trees, tall bushes and
	## signs nearly all the way, and houses (roof, walls and all), wrecks, containers and towers only slightly, so the
	## place still reads as what it is. In a fight the same goes for everybody he can see, and only for them: nobody
	## the player has no line of sight to is given away by a wall going thin.
	if map.player == null or (_tall.is_empty() and _roofs.is_empty() and map.walls.is_empty()): return
	_fade_t += dt
	var ph: Vector2i = map.player.hex
	var check := _fade_t >= 0.12 or ph != _last_hex
	if check:
		_fade_t = 0.0
		_last_hex = ph
	var who: Array = []                                  # positions: the player first
	var seen: Array = []                                 # may a solid thing go thin for this one?
	if check:
		_hole_at.clear()
		for q in people():
			who.append(q["pos"])
			seen.append(q["seen"])
			if q["seen"] and _hole_at.size() < 4: _hole_at.append(q["actor"])
	# the window follows its people every frame, not only when the check runs
	var hp := PackedVector2Array()
	for a in _hole_at:
		if is_instance_valid(a): hp.append(a.position + Vector2(0, -50))
	var n_holes := hp.size()
	while hp.size() < 4: hp.append(Vector2(-99999, -99999))
	for hm: ShaderMaterial in [_hole_mat] + _hole_snow.values():
		hm.set_shader_parameter("hole", hp)
		hm.set_shader_parameter("holes", n_holes)
	_near_tall()
	for e in _tall_near:
		var p: Dictionary = e["p"]
		var node = p.get("node")
		if node == null or not is_instance_valid(node): continue
		var solid: bool = e.get("solid", false)
		if check:
			var hide := false
			var r: Rect2 = p["rect"]
			var k := float(p.get("k", 1.0))
			var size: Vector2i = p.get("size", Vector2i.ONE)
			var big: bool = size.x * size.y > 1 and not (node is Sprite2D)
			for wi in who.size():
				var pp: Vector2 = who[wi]
				if hide or (solid and not seen[wi]) or p.get("tex") == null or not r.grow(70.0).has_point(pp + Vector2(0, -52)): continue
				# only what is drawn over him
				if big:
					if not _strip_over(node, pp): continue
				elif node.position.y <= pp.y: continue
				for off in (FADE_NEAR if wi == 0 and not solid else FADE_BODY):
					if p.has("reg") and not r.has_point(pp + off): continue      # one slice of a larger picture
					if map._alpha_at(p["tex"], (pp + off - r.position) * k + (p.get("reg", Vector2.ZERO) as Vector2)):
						hide = true
						break
			e["t"] = (SOLID_ALPHA if solid else FADE_ALPHA) if hide else 1.0
		var target: float = e.get("t", 1.0)
		if absf(float(e["a"]) - target) > 0.01:
			e["a"] = move_toward(float(e["a"]), target, dt * 2.6)
			if absf(float(e["a"]) - target) <= 0.01: e["a"] = target
			node.modulate.a = float(e["a"])
			if solid: _window(node, float(e["a"]) < 0.995)
	# ---- roofs and whole-building pictures: the strips carry this alpha, the roof node itself belongs to MapView
	# (it fades the roof out completely while the player is inside)
	if check: _wall_t.clear()
	var want := {}                                       # what is inside the houses that are thin right now
	for e in _roofs:
		var z: Dictionary = e["z"]
		var roof = z.get("roof")
		var shell := {}                                  # a whole-building picture: ext/shells.gd owns the node and opens it
		if roof == null:
			if not map.ext.has("shells"): continue
			shell = map.ext["shells"].info(String(z["def"].get("id", "")))
			if shell.is_empty(): continue
			roof = shell["node"]
		if roof == null or not is_instance_valid(roof): continue
		if check:
			var hide := false
			var rc: Rect2i = z["rect"]
			var r := Rect2(e["tl"], (e["tex"] as Texture2D).get_size() / float(e["k"]))
			var inside: bool = bool(shell.get("open", false)) if not shell.is_empty() else rc.has_point(ph)      # he is in the house: the roof is gone anyway
			for wi in who.size():
				var pp: Vector2 = who[wi]
				if hide or inside or not seen[wi] or not r.grow(40.0).has_point(pp + Vector2(0, -52)): continue
				if not _strip_over(roof, pp): continue
				for off in FADE_BODY:
					if map._alpha_at(e["tex"], (pp + off - r.position) * float(e["k"])):
						hide = true
						break
			e["t"] = SOLID_ALPHA if hide else 1.0
			e["in"] = inside
			# The window is for whoever stands behind the house, not a look into its rooms: furniture and people inside
			# are not drawn while the roof is thin (a shell hides its own inside, ext/shells.gd).
			if shell.is_empty() and not inside and (hide or float(e["a"]) < 0.995): _inside_of(z["rect"], want)
			if hide and shell.is_empty():                # the house goes thin as a whole: its walls and doors with the roof
				for y in range(rc.position.y, rc.end.y):
					for x in range(rc.position.x, rc.end.x):
						var t := Vector2i(x, y)
						if map.walls.has(t) or (map.prop_tile.get(t) != null and map.prop_tile[t]["def"].has("door")): _wall_t[t] = true
		if absf(float(e["a"]) - float(e["t"])) > 0.01:
			e["a"] = move_toward(float(e["a"]), float(e["t"]), dt * 2.6)
			if absf(float(e["a"]) - float(e["t"])) <= 0.01: e["a"] = e["t"]
			if roof is Sprite2D: (roof as Sprite2D).self_modulate.a = float(e["a"])
			else:
				for ch in roof.get_children(): ch.modulate.a = float(e["a"])
			_window(roof, float(e["a"]) < 0.995)
	if check: _hide_inside(want)
	# ---- loose walls (palisades, ruins, yard walls): the tiles that stand right in front of somebody
	if check:
		for wi in who.size():
			if not seen[wi]: continue
			var pp: Vector2 = who[wi]
			var hx := Vector2i(int(floor(pp.x / 96.0 + pp.y / 48.0)), int(floor(pp.y / 48.0 - pp.x / 96.0)))
			for dd in range(1, 9):                       # a wall three metres high covers about seven rows of tiles behind it
				for i in range(-1, dd + 2):
					var t := Vector2i(hx.x + i, hx.y + dd - i)
					if absi((t.x - t.y) - (hx.x - hx.y)) > 1 or not map.walls.has(t) or bool(map.walls[t].get("low_on", false)): continue
					var wp: Vector2 = map.w2s(t.x + 0.5, t.y + 0.5)
					if wp.y > pp.y - 20.0 and wp.y - 196.0 < pp.y - 24.0: _wall_t[t] = true
		for t in _wall_t:
			if not _wall_a.has(t): _wall_a[t] = 1.0
	var done: Array = []
	for t in _wall_a:
		var target := SOLID_ALPHA if _wall_t.has(t) else 1.0
		var a := move_toward(float(_wall_a[t]), target, dt * 2.6)
		if target >= 1.0 and a >= 0.995: a = 1.0          # (it is let go below: it must not stay a little thin)
		_wall_a[t] = a
		var wd = map.walls.get(t)
		if wd != null and is_instance_valid(wd["s"]):
			(wd["s"] as CanvasItem).modulate.a = a
			_window(wd["s"], a < 0.995)
		var dp = map.prop_tile.get(t)
		if dp != null and dp["def"].has("door") and dp.get("node") != null and is_instance_valid(dp["node"]):
			dp["node"].modulate.a = a
			_window(dp["node"], a < 0.995)
		if a >= 0.995 and target >= 1.0: done.append(t)
	for t in done: _wall_a.erase(t)
