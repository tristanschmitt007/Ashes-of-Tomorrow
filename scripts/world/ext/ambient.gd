extends Node
## Biome ambience (A15). Map extension: reach it with G.mapview.ext["ambient"].
##
## For every outdoor map it reads the biome (the map's own "biome", else the biome of the map's region, see
## data/biomes.json) and adds what the biome looks like in the air:
##   tint             multiplied into the daylight colour by MapView._update_ambient() through grade()
##   fog              a standing haze over the screen, thicker at dawn, dusk and night
##   particles        drifting ambience by day: pollen, leaves, leaves_red, ash, mist, dust, snow, spores, glints
##   night_particles  fireflies (world space, they glow in the dark)
##   snow             in a biome with "snow": true rain falls as snow (weather_override(), called by MapView._apply_weather())
##   weather          a map without its own weather list gets the list of its biome
## Tall trees, bushes and signs standing in front of the player fade so that he is never hidden behind a crown.
## At night the wind ambience gives way to the night ambience. Indoor maps ("outdoor": false) get nothing.
## Other scripts: biome_id, biome (the entry, with the overrides of the region), static biome_of(def), static biome_entry(def).

const MAPGEN := "res://scripts/systems/mapgen.gd"
const FADE_PREFIX := ["tree_", "bush_", "sign_", "reed_", "g_oak", "g_birch", "g_pine", "g_acacia", "g_joshua", "g_dead", "g_sapling", "g_bush"]
const FADE_MIN_H := 2.4            # metres: lower things cannot hide a person
const FADE_ALPHA := 0.2
const FADE_BODY := [Vector2(0, -96), Vector2(0, -52), Vector2(0, -12), Vector2(-14, -60), Vector2(14, -60)]      # sample points on a person, from the feet
const FADE_NEAR := [Vector2(0, -96), Vector2(0, -52), Vector2(0, -12), Vector2(-14, -60), Vector2(14, -60),      # the player also keeps a clear ring around him
	Vector2(-64, -50), Vector2(64, -50), Vector2(-46, -112), Vector2(46, -112), Vector2(0, -140), Vector2(-52, 6), Vector2(52, 6)]
const QUIET := ["rain", "radstorm"]                     # weather that washes pollen, leaves and fireflies out of the air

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
var _tall: Array = []                                   # [{p, a}] runtime props that can hide the player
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
		if p.get("node") == null or float(p.get("height", 0.0)) < FADE_MIN_H: continue
		var nm := String(p["def"].get("prop", ""))
		for pre in FADE_PREFIX:
			if nm.begins_with(pre):
				_tall.append({"p": p, "a": 1.0})
				break
	_refresh()

func _exit_tree() -> void:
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

func weather_override(weather: String, area: Vector2) -> bool:
	## True when this script has drawn the weather itself: in a snow biome rain falls as snow.
	if biome.is_empty() or not biome.get("snow", false) or weather != "rain": return false
	map._particles(_flake, 420, 5.5, Vector2(-0.35, 1), 110, 210, 0.35, 0.9, Color(0.95, 0.97, 1.0, 0.85), area, 12.0)
	map._particles(_soft, 20, 14.0, Vector2(-1, 0.15), 20, 46, 4.0, 8.0, Color(0.86, 0.9, 0.96, 0.07), area, 0.0)
	return true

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
	var quiet: bool = QUIET.has(map.weather)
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
			if map.weather != "rain" and map.weather != "radstorm":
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

func _fade_tall(dt: float) -> void:
	## Trees, tall bushes and signs in front of the player turn translucent while he stands behind them.
	if _tall.is_empty() or map.player == null: return
	_fade_t += dt
	var ph: Vector2i = map.player.hex
	var check := _fade_t >= 0.12 or ph != _last_hex
	if check:
		_fade_t = 0.0
		_last_hex = ph
	var who: Array = []                                  # the player, and in a fight everybody near him: nobody hides under a crown
	if check:
		who.append(map.player.position)
		if map.in_combat:
			for a in map.actors:
				if a != map.player and is_instance_valid(a) and not a.dead and a.visible and a.position.distance_to(map.player.position) < 900.0: who.append(a.position)
	for e in _tall:
		var p: Dictionary = e["p"]
		var node = p.get("node")
		if node == null or not is_instance_valid(node): continue
		if check:
			var hide := false
			var r: Rect2 = p["rect"]
			var k := float(p.get("k", 1.0))
			for wi in who.size():
				var pp: Vector2 = who[wi]
				if hide or node.position.y <= pp.y or p.get("tex") == null or not r.grow(70.0).has_point(pp + Vector2(0, -52)): continue      # only what is drawn over him
				for off in (FADE_NEAR if wi == 0 else FADE_BODY):
					if map._alpha_at(p["tex"], (pp + off - r.position) * k):
						hide = true
						break
			e["t"] = FADE_ALPHA if hide else 1.0
		var target: float = e.get("t", 1.0)
		if absf(float(e["a"]) - target) > 0.01:
			e["a"] = move_toward(float(e["a"]), target, dt * 2.6)
			node.modulate.a = float(e["a"])
