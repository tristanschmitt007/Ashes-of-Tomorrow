extends Node
## Map extension "sky": the weather (G.mapview.ext["sky"]). The kinds and all their numbers are in data/weather.json.
##
##  * What falls and what hangs in the air: two full-screen sheets (shaders/sky_fall, sky_veil) that belong to the world and
##    leave out the room the player stands in. show_weather(kind, smooth) changes them; the map calls it from set_weather().
##  * The ground remembers. `wet` and `snow` (0..1) grow while it rains or snows and go down again afterwards; they are kept
##    in G.state["sky"] for the biome the player is in. Wet ground darkens, then puddles stand on it (shaders/sky_wet); snow
##    lies in patches that grow together (shaders/sky_snow), on roofs, trees and walls as well (shaders/snow_cap). A biome
##    with "snow" in data/biomes.json is never without: OLD_SNOW stays.
##  * Prints. People and animals leave footprints in snow, and in wet soil.
##  * Thunderstorms. Lightning lights the whole map for a moment (setting "lightning": soft or full), the thunder follows by
##    the distance, and now and then a bolt strikes something tall in view. Nobody is hurt by it.
##  * Sound: a loop of its own beside the ambience of the map (Audio.weather), another one under a roof.
##  * Rules, outdoors only: sight_k() for how far people see, noise_k() for how far a step carries, haze(a, b) for the
##    points a shot from hex a to hex b loses, dust() for the lungs. None of them counts for somebody under a roof.
## kind_for(kind): what a kind becomes on this map (rain is snow in the mountains, no sandstorm in a forest).

const Warmup = preload("res://scripts/world/warmup.gd")
const TILE := 96.0
const REACH := [5.0, 8.0, 14.0, 22.0, 32.0, 46.0, 64.0, 90.0, 125.0]      # how far down snow lies on a thing, logical px: few steps, few materials
const WARM := ["campfire", "fire_barrel", "w_barrel_stove"]      # no snow stays on what burns
const BARE := ["tree_dead_conifer", "g_dead_conifer"]      # hundreds of thin dead twigs: snow lies along their upper edges and not in every gap between them
const BURIED := ["tree_spruce_black", "tree_fir_wind", "tree_fir_young", "tree_fir_young_b", "bush_juniper_low"]      # white all over in their second picture: the shader lets the needles show
const OLD_SNOW := 0.42                  # snow that never melts in a biome with snow ("snow_lies" in data/biomes.json says otherwise)
const DRY := 0.006                      # wetness lost per minute without rain (about three hours)
const DRY_SUN := 0.012                  # the same under a clear sky by day
const MELT := 0.0025
const FADE := 5.0                       # seconds the weather takes to change by itself
const PRINTS := 420                     # footprints kept
const PRINT_FROM := 0.34                # snow from which one sinks in
const MUD_FROM := 0.45
const STRIDE := 0.72                    # metres between two prints
const NOBLE := ["grass_lush", "meadow", "orchard_grass", "moss", "grass_dry", "heather_ground"]      # grass closes over a print
const POOL := {"asphalt": 1.0, "asphalt_overgrown": 0.85, "concrete": 0.8, "concrete_cracked": 0.95, "cobble": 0.7, "mud": 1.0, "swamp_mud": 1.0, "dirt": 0.8, "farmland": 0.85,
	"sand_wet": 0.7, "gravel": 0.45, "rubble": 0.4, "rock": 0.6, "alpine_rock": 0.6, "salt_flat": 0.7, "glass_ground": 0.6, "ash": 0.55, "forest_floor": 0.5, "leaf_litter": 0.4,
	"grass_dry": 0.35, "grass_lush": 0.35, "meadow": 0.35, "orchard_grass": 0.35, "moss": 0.45, "heather_ground": 0.3, "sand": 0.12, "snow": 0.0}
const PAVED := ["asphalt", "asphalt_overgrown", "concrete", "concrete_cracked", "cobble", "rock", "alpine_rock", "salt_flat", "glass_ground"]

var map
var kind := "clear"
var w: Dictionary = {}                  # DB.weather(kind)
var wet := 0.0
var snow := 0.0
const GLARE := 0.34                     # snow throws the daylight back: so much brighter is a white land at noon
var tint := Color.WHITE                 # what the daylight is multiplied by right now (MapView._update_ambient)
var flash := 0.0                        # 0..1: the light of a flash of lightning right now
var show_flash := -1.0                  # a flash that stays (pictures)
var strikes := 0                        # flashes so far, and bolts that came down in view
var bolts := 0
var cold := false                       # a biome with snow
var old_snow := 0.0                     # what always lies on this map
var _open := false                      # the map has a sky at all
var _fall: ColorRect
var _veil: ColorRect
var _fall_k := 0.0
var _veil_k := 0.0
var _fall_of := {}                      # the entry the sheet is showing right now
var _veil_of := {}
var _wet_node: MeshInstance2D
var _snow_node: MeshInstance2D
var _cover: Image                       # what the two sheets of wet and snow read: r = open and dry ground, g = puddles, b = paved
var _cover_tex: ImageTexture
var _ring := 0
var _mask: PackedByteArray              # per tile of the map: 1 = under the open sky
var _pool: PackedByteArray              # per tile of the map: 1 = soil that takes a print when wet
var _wet_s := 0.0                       # what is drawn, a little behind `wet` and `snow`
var _snow_s := -1.0
var _tint_to := Color.WHITE
var _glare_s := 0.0
var _room := Rect2i()
var _room_k := 0.0
var _under := false
var _next := 0.0                        # seconds to the next flash
var _pulses: Array = []                 # [seconds left until it starts, strength, seconds since]
var _thunder: Array = []                # [seconds left, sound, dB]
var _tall: Array = []                   # props a bolt may strike
var _snowy := {}                       # prop -> it has a second picture with snow
var _caps := {}                         # "scale|what|reach|own picture" -> material
var _prints: MultiMeshInstance2D
var _print_i := 0
var _print_a := PackedFloat32Array()    # strength of each print
var _print_mud := PackedByteArray()
var _foot := {}                         # actor instance id -> [last position in tiles, side]
var _print_t := 0.0
var _said := ""

# ---------------------------------------------------------------- wiring
func attach(m) -> void:
	map = m
	_open = bool(map.def.get("outdoor", true))
	DB.water_ice(0.0, 0.0)
	if not _open:
		Audio.weather("")
		return
	var amb = map.ext.get("ambient")
	cold = amb != null and bool(amb.biome.get("snow", false))
	if cold: old_snow = clampf(float(amb.biome.get("snow_lies", OLD_SNOW)), 0.0, 1.0)
	map.weather = kind_for(String(G.state.get("weather", "overcast")))      # (daily, the next extension, sends people under a roof)
	_restore()
	_build_ground()
	_fall = _sheet("sky_fall")
	_veil = _sheet("sky_veil")
	_veil.material.set_shader_parameter("noise_tex", DB.floor_noise())
	map._weather_layer.add_child(_veil)
	map._weather_layer.add_child(_fall)
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if float(p.get("height", 0.0)) >= 4.0 and not bool(p["def"].get("flat", false)) and not (p["tiles"] as Array).is_empty(): _tall.append(p)
	if cold: _dress()
	if _open:                                             # the first step in the snow would hold the picture up
		_foot_mesh()
		Warmup.draw(map, [_prints])

func _exit_tree() -> void:
	if G.mapview == null or G.mapview == map: Audio.weather("")

func _sheet(shader: String) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/%s.gdshader" % shader)
	r.material = sm
	r.visible = false
	return r

# ---------------------------------------------------------------- what the weather is
func kind_for(k: String) -> String:
	## The kind this map makes of `k`.
	if not _open: return "clear"
	var e: Dictionary = DB.weather(k)
	if e.is_empty(): return "overcast"
	if cold and e.has("cold"): return String(e["cold"])
	if not cold and e.has("warm"): return String(e["warm"])
	if k == "sandstorm" and not (map.def.get("weather", []) as Array).has(k): return "overcast"
	return k

func show_weather(k: String, smooth := false) -> void:
	kind = k
	w = DB.weather(k)
	if not _open: return
	_tint_to = Color(String(w.get("tint", "#ffffff")))
	if w.has("bolts"):
		_next = randf_range(2.0, 6.0)
		_warm_bolt()
	if not smooth:
		tint = _tint_to
		_fall_of = {}
		_veil_of = {}
	_drive(999.0 if not smooth else 0.0)
	_sound()

func fall_level() -> float: return _fall_k if _fall != null and _fall.visible else 0.0
func veil_level() -> float: return _veil_k if _veil != null and _veil.visible else 0.0

func settle() -> void:
	## The ground as it is after hours of this weather (pictures, tests).
	if not _open: return
	if float(w.get("wet", 0.0)) > 0.0: wet = 1.0
	if float(w.get("snow", 0.0)) > 0.0: snow = 1.0
	_store()
	_ground(999.0)

func pass_minutes(minutes: int) -> void:
	## Called by the map when time has passed.
	if not _open or minutes <= 0: return
	var r := float(w.get("wet", 0.0))
	if r > 0.0: wet = minf(1.0, wet + r * minutes)
	else: wet = maxf(0.0, wet - (DRY_SUN if kind == "clear" and map.daylight() > 0.5 else DRY) * minutes)
	var s := float(w.get("snow", 0.0))
	if s > 0.0:
		snow = minf(1.0, snow + s * minutes)
		for i in _print_a.size():
			if _print_a[i] > 0.0 and _print_mud[i] == 0: _fade_print(i, _print_a[i] - s * minutes * 1.6)      # new snow fills the prints
	else: snow = maxf(old_snow, snow - MELT * minutes * (1.0 if cold else 6.0))
	if r > 0.0 or wet < 0.2:
		for i in _print_a.size():
			if _print_a[i] > 0.0 and _print_mud[i] == 1: _fade_print(i, _print_a[i] - (0.02 if r > 0.0 else 0.006) * minutes)
	_store()

func _store() -> void:
	G.state["sky"] = {"biome": _biome(), "wet": snappedf(wet, 0.001), "snow": snappedf(snow, 0.001), "t": int(G.state["time"])}

func _biome() -> String:
	var amb = map.ext.get("ambient")
	return String(amb.biome_id) if amb != null else ""

func _restore() -> void:
	## Wet and snow as the last map in the same biome left them; anywhere else what this weather would have made of it.
	var k := kind_for(String(G.state.get("weather", "overcast")))
	var e: Dictionary = DB.weather(k)
	var st = G.state.get("sky")
	if st is Dictionary and String(st.get("biome", "")) == _biome() and int(G.state["time"]) >= int(st.get("t", 0)):
		var gone := int(G.state["time"]) - int(st.get("t", 0))
		wet = clampf(float(st.get("wet", 0.0)) + (float(e["wet"]) if e.has("wet") else -DRY) * gone, 0.0, 1.0)
		snow = clampf(float(st.get("snow", 0.0)) + (float(e["snow"]) if e.has("snow") else -MELT) * gone, old_snow, 1.0)
	else:
		wet = minf(0.8, float(e.get("wet", 0.0)) * 30.0)
		snow = maxf(old_snow, minf(1.0, old_snow + float(e.get("snow", 0.0)) * 30.0) if e.has("snow") else 0.0)

# ---------------------------------------------------------------- rules
func open_at(hx: Vector2i) -> bool:
	## Is this hex under the open sky?
	return _open and map.inside(hx) and _mask[map.ti(hx)] == 1

func sight_k() -> float:
	return float(w.get("sight", 1.0)) if _open and not map.in_zone_indoor() else 1.0

func noise_k(hx: Vector2i) -> float:
	return float(w.get("noise", 1.0)) if open_at(hx) else 1.0

func dust() -> float:
	return float(w.get("dust", 0.0)) if _open else 0.0

func haze(a: Vector2i, b: Vector2i) -> int:
	## Points a shot from hex a to hex b loses to the weather.
	if not w.has("haze") or not (open_at(a) or open_at(b)): return 0
	var d: int = MapView.hex_dist(a, b)
	return int(clampf((d - float(w["haze"][0])) * float(w["haze"][1]), 0.0, float(w.get("haze_max", 20))))

# ---------------------------------------------------------------- the ground
func _build_ground() -> void:
	var fl = map.ext.get("flora")
	var ring: int = int(fl.ring()) if fl != null and fl.has_method("ring") else 0
	var gw: int = map.w + 2 * ring
	var gh: int = map.h + 2 * ring
	_mask.resize(map.w * map.h); _mask.fill(1)
	_pool.resize(map.w * map.h); _pool.fill(0)
	for z in map.zones:
		if not bool(z["def"].get("indoor", true)): continue
		var rc: Rect2i = (z["rect"] as Rect2i).intersection(Rect2i(0, 0, map.w, map.h))
		for y in range(rc.position.y, rc.end.y):
			for x in range(rc.position.x, rc.end.x): _mask[y * map.w + x] = 0
	var data := PackedByteArray()
	data.resize(gw * gh * 3)
	for y in gh:
		for x in gw:
			var tx: int = x - ring
			var ty: int = y - ring
			var on: bool = tx >= 0 and ty >= 0 and tx < map.w and ty < map.h
			var ft := String(map.floor_type[ty * map.w + tx]) if on else String(fl.floor_at(tx, ty))
			var o: int = (y * gw + x) * 3
			var dry: bool = ft != "" and not ["water", "toxic", "toxic_deep"].has(ft) and not (on and map.lake_tile.get(Vector2i(tx, ty), ",") != ",")
			data[o] = 255 if dry and (not on or _mask[ty * map.w + tx] == 1) else 0
			data[o + 1] = int(255.0 * float(POOL.get(ft, 0.3 if dry else 0.0)))
			data[o + 2] = 255 if PAVED.has(ft) else 0
			if on and dry and _mask[ty * map.w + tx] == 1 and data[o + 1] >= 100 and not PAVED.has(ft) and not NOBLE.has(ft): _pool[ty * map.w + tx] = 1
	_cover = Image.create_from_data(gw, gh, false, Image.FORMAT_RGB8, data)
	_cover_tex = ImageTexture.create_from_image(_cover)
	_ring = ring
	var tex := _cover_tex
	_wet_node = _ground_sheet("sky_wet", tex, ring, gw, gh, -19)
	var look := {"shallow": Color(0.115, 0.105, 0.085), "deep": Color(0.045, 0.05, 0.052), "sky": Color(0.47, 0.51, 0.55), "murk": 0.60, "mirror": 0.40, "scum": 0.0, "speed": 0.6}
	for k in look: _wet_node.material.set_shader_parameter(k, look[k])
	if cold: _snow_node = _ground_sheet("sky_snow", tex, ring, gw, gh, -9)      # over the roads and stains that are decals, under the plants
	_ground(999.0)

func no_snow(wet_at: Callable) -> void:
	## Water that is no floor of its own but lies over one (ext/tide.gd with "still"): no snow and no puddles on it. Beyond the edge of
	## the map it goes on as it was at the edge.
	for y in _cover.get_height():
		for x in _cover.get_width():
			if wet_at.call(Vector2i(clampi(x - _ring, 0, map.w - 1), clampi(y - _ring, 0, map.h - 1))): _cover.set_pixel(x, y, Color(0, 0, 0))
	_cover_tex.update(_cover)

func bare(rects: Array) -> void:
	## Strips of ground that something else is drawn over, flat and standing up (ext/dam.gd): [x, y, w, h] in tiles, beyond the edge as well.
	for r in rects:
		for y in range(maxi(0, int(r[1]) + _ring), mini(_cover.get_height(), int(r[1]) + int(r[3]) + _ring)):
			for x in range(maxi(0, int(r[0]) + _ring), mini(_cover.get_width(), int(r[0]) + int(r[2]) + _ring)): _cover.set_pixel(x, y, Color(0, 0, 0))
	_cover_tex.update(_cover)

func _ground_sheet(shader: String, mask_tex: Texture2D, ring: int, gw: int, gh: int, z: int) -> MeshInstance2D:
	var m := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var vs := PackedVector2Array()
	var us := PackedVector2Array()
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		var t := Vector2(-ring + c.x * gw, -ring + c.y * gh)
		vs.append(MapView.w2s(t.x, t.y))
		us.append(t / 8.0)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = us
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance2D.new()
	mi.mesh = m
	mi.z_index = z
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/%s.gdshader" % shader)
	sm.set_shader_parameter("noise_tex", DB.floor_noise())
	sm.set_shader_parameter("mask", mask_tex)
	sm.set_shader_parameter("org", Vector2(-ring, -ring))
	sm.set_shader_parameter("size", Vector2(gw, gh))
	mi.material = sm
	mi.visible = false
	map.add_child(mi)
	return mi

func _ground(dt: float) -> void:
	_wet_s = move_toward(_wet_s, wet, dt * 0.06)
	_wet_node.visible = _wet_s > 0.01
	if _wet_node.visible:
		_wet_node.material.set_shader_parameter("wet", _wet_s)
		_wet_node.material.set_shader_parameter("rain", _rings())
	var s := move_toward(maxf(_snow_s, 0.0), snow, dt * 0.05)
	if s != _snow_s:
		_snow_s = s
		if _snow_node != null:
			_snow_node.visible = s > 0.01
			_snow_node.material.set_shader_parameter("snow", s)
			for k in _caps: _caps[k].set_shader_parameter("snow", s)
			if absf(s - _glare_s) > 0.03 or s == snow:
				_glare_s = s
				map._update_ambient()
			var amb = map.ext.get("ambient")
			if amb != null: amb.window_snow(s)
			if map.ext.has("lakes"): map.ext["lakes"].snow(s)
			DB.water_ice(clampf(old_snow * 1.5, 0.0, 1.0), s)      # a rim of ice in the high rock, all of it where snow never goes
			var fl = map.ext.get("flora")
			if fl != null and fl._mat_low != null:
				fl._mat_low.set_shader_parameter("snow", s)
				fl._mat_tall.set_shader_parameter("snow", s)

func _rings() -> float:
	return float(w.get("rings", 0.0)) * _fall_k

func _dress() -> void:
	## Gives everything that stands outside a material that lets snow lie on its upper edges, and roofs one that covers them.
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if p.get("node") == null or bool(p["def"].get("flat", false)) or bool(p["def"].get("no_snow", false)): continue
		var at := Vector2i(int(p["def"].get("x", 0)), int(p["def"].get("y", 0)))
		if not map.inside(at) or open_at(at): cap_prop(p["node"], String(p["def"].get("prop", "")), float(p.get("k", 1.0)))
	for t in map.walls:
		var node = map.walls[t].get("s")
		if node != null: cap(node, float(DB.manifests["walls"].get(map.walls[t]["full"], {}).get("s", 1)), "thing", 6.0)
	for t in map._wall_caps: cap(map._wall_caps[t]["s"], 2.0, "roof", 6.0)      # the broad top of a wall two tiles thick
	for z in map.zones:
		if z.get("roof") == null: continue                       # (the roofs of building shells too: ext/shells.gd takes them over later)
		var rn := "%s_%dx%d" % [String(z["def"].get("roof", "")), int(z["def"]["w"]), int(z["def"]["h"])]
		var top: Texture2D = null                                  # a house whose picture holds the walls too: where its roof is (tools/art_snow_roofs.py)
		if ResourceLoader.exists("res://assets/roofs/%s_top.png" % rn): top = DB.tex("roofs/%s_top.png" % rn)
		cap(z["roof"], float(DB.manifests["roofs"].get(rn, {}).get("s", 2)), "roof", 7.0, rn if top != null else "", null, top)

func _is_plant(nm: String) -> bool:
	for pre in ["tree_", "bush_", "g_", "reed_", "hedge"]:
		if nm.begins_with(pre): return true
	return false

const SAME_ROCK := {"rock_large": "rk_alp_a", "rock_small": "rk_alp_e"}      # the brown boulders are these two in another stone, and these two have a picture with snow

func cap_prop(node, nm: String, k: float) -> void:
	## Snow for a prop. Seen from above, the top of a thing is the upper part of its picture: as deep as the thing is.
	if not cold or nm in WARM: return
	nm = String(SAME_ROCK.get(nm, nm))
	if not _snowy.has(nm): _snowy[nm] = DB.manifests.get("props", {}).has(nm) and ResourceLoader.exists("res://assets/props/%s_snow.png" % nm)
	var white := DB.tex("props/%s_snow.png" % nm) if _snowy[nm] else null      # a second picture with snow on it: tools/art_world2d.py snow, art_boulders.py --snow
	if nm in BARE:
		cap(node, k, "thing", 4.5, "bare")
		return
	if white != null or _is_plant(nm):
		cap(node, k, "plant" if _is_plant(nm) else "thing", 5.0, nm if white != null else ("bush" if nm.contains("bush") else ""), white)
		return
	var e: Dictionary = DB.manifests.get("props", {}).get(nm, {})
	var size: Array = e.get("size", [1, 1])
	var d := 48.0 * minf(float(size[0]), float(size[1]))
	if nm.begins_with("rk_") or nm.begins_with("w_rock") or nm.begins_with("rock_"): d *= 0.80
	else:
		d *= 0.60
		if float(e.get("height", 1.0)) > 1.6 and int(size[0]) == 1 and int(size[1]) == 1: d = 8.0      # a post, a sign, a lamp
	for step in REACH:
		if d <= step:
			d = step
			break
	cap(node, k, "thing", minf(d, REACH[-1]))

func cap(node, k: float, what: String, reach := 7.0, id := "", white: Texture2D = null, top: Texture2D = null) -> void:
	## what: "thing" (snow on everything that lies on top, down to `reach` logical px below its upper edges), "plant" (on the
	## upper side of every clump too) or "roof" (all over). white: a picture of its own for the thing in the snow, called id. top: where on the picture there is roof.
	if not cold: return
	var key := "%.1f|%s|%d|%s" % [k, what, int(reach), id]
	if not _caps.has(key):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/snow_cap.gdshader")
		sm.set_shader_parameter("cap_px", k)
		sm.set_shader_parameter("cap_max", reach)
		sm.set_shader_parameter("flat_k", 1.0 if what == "roof" else 0.0)
		sm.set_shader_parameter("top_k", 1.0 if top != null else 0.0)
		if top != null: sm.set_shader_parameter("top_tex", top)
		sm.set_shader_parameter("twig_k", 1.0 if what == "plant" else 0.0)
		if id.begins_with("bush"): sm.set_shader_parameter("bark_k", 0.0)
		sm.set_shader_parameter("own_k", 1.0 if white != null else 0.0)
		if white != null: sm.set_shader_parameter("white_tex", white)
		sm.set_shader_parameter("thin_k", 1.0 if BURIED.has(id) else 0.0)
		sm.set_shader_parameter("snow", maxf(_snow_s, 0.0))
		_caps[key] = sm
	if node is Sprite2D and (node as Sprite2D).material == null: (node as Sprite2D).material = _caps[key]
	for ch in node.get_children():
		if ch is Sprite2D and (ch as Sprite2D).material == null: (ch as Sprite2D).material = _caps[key]

# ---------------------------------------------------------------- prints
func _foot_mesh() -> void:
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in 32:
		for x in 16:
			var u := (x - 7.5) / 7.0
			var ball := 1.0 - Vector2(u, (y - 10.0) / 9.5).length()
			var heel := 1.0 - Vector2(u * 1.25, (y - 24.0) / 6.0).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(maxf(ball, heel) * 2.6, 0.0, 1.0)))
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = PRINTS
	for i in PRINTS:
		mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(-99999, -99999)))
		mm.set_instance_color(i, Color(1, 1, 1, 0))
	_print_a.resize(PRINTS); _print_a.fill(0.0)
	_print_mud.resize(PRINTS); _print_mud.fill(0)
	_prints = MultiMeshInstance2D.new()
	_prints.multimesh = mm
	_prints.texture = ImageTexture.create_from_image(img)
	_prints.z_index = -9
	map.add_child(_prints)

func prints() -> int:
	var n := 0
	for a in _print_a:
		if a > 0.0: n += 1
	return n

func _fade_print(i: int, a: float) -> void:
	_print_a[i] = maxf(0.0, a)
	var c := Color(0.09, 0.075, 0.055) if _print_mud[i] == 1 else Color(0.36, 0.42, 0.53)
	_prints.multimesh.set_instance_color(i, Color(c.r, c.g, c.b, _print_a[i] * (0.55 if _print_mud[i] == 1 else 0.8)))

func _track() -> void:
	## Where somebody has gone another stride, a foot has been put down.
	var in_snow := snow >= PRINT_FROM and _snow_node != null
	if not in_snow and wet < MUD_FROM: return
	for a in map.actors:
		if not is_instance_valid(a) or a.dead or not a.visible: continue
		var here := MapView.s2w(a.position)
		var iid: int = a.get_instance_id()
		var f = _foot.get(iid)
		if f == null:
			_foot[iid] = [here, 1.0]
			continue
		var step: Vector2 = here - f[0]
		var l := step.length()
		if l < STRIDE: continue
		f[0] = here
		if l > 3.0: continue                                  # it was put there, it did not walk
		var hx := Vector2i(int(floor(here.x)), int(floor(here.y)))
		if not open_at(hx) or map.is_water(hx) or map.lake_tile.has(hx): continue
		if not in_snow and _pool[map.ti(hx)] == 0: continue
		f[1] = -float(f[1])
		var d := step / l
		var sp := String(a.c.get("sprite", "m_"))
		var human := sp.begins_with("tp_") or sp.begins_with("m_") or sp.begins_with("f_")
		_print(here + Vector2(-d.y, d.x) * 0.11 * float(f[1]), d, Vector2(0.15, 0.34) if human else Vector2(0.18, 0.20), not in_snow)

func _print(at: Vector2, d: Vector2, size: Vector2, mud: bool) -> void:
	if _prints == null: _foot_mesh()
	var x := MapView.w2s(-d.y * size.x, d.x * size.x)
	var y := MapView.w2s(d.x * size.y, d.y * size.y)              # the toes, at the top of the picture, point ahead
	_prints.multimesh.set_instance_transform_2d(_print_i, Transform2D(x, y, MapView.w2s(at.x, at.y)))
	_print_mud[_print_i] = 1 if mud else 0
	_fade_print(_print_i, 1.0)
	_print_i = (_print_i + 1) % PRINTS

# ---------------------------------------------------------------- lightning
func strike(near := -1.0) -> void:
	## One flash. near: 1 right here .. 0 far away (-1: by chance).
	if not _open: return
	strikes += 1
	var n := near if near >= 0.0 else pow(randf(), 1.6)
	var soft: bool = G.perf_level("lightning") == 0
	var top := lerpf(0.35, 1.0, n) * (0.35 if soft else 1.0)
	_pulses.append([0.0, top, 0.0])
	if not soft:
		_pulses.append([randf_range(0.07, 0.13), top * randf_range(0.5, 0.9), 0.0])
		if randf() < 0.5: _pulses.append([randf_range(0.24, 0.40), top * randf_range(0.3, 0.7), 0.0])
	var roof := -7.0 if _under else 0.0
	if n > 0.72: _thunder.append([lerpf(0.9, 0.1, (n - 0.72) / 0.28), "thunder_near%d" % (1 + randi() % 2), lerpf(-5.0, 0.0, n) + roof])
	else: _thunder.append([lerpf(8.0, 1.4, n / 0.72), "thunder_far%d" % (1 + randi() % 3), lerpf(-13.0, -4.0, n / 0.72) + roof])
	if n > 0.86: _bolt()

func _bolt() -> void:
	## A bolt that comes down in view: into something tall if there is any, never near anybody.
	var spots: Array = []
	for p in _tall:
		if p.get("node") == null or not is_instance_valid(p["node"]) or (p["tiles"] as Array).is_empty(): continue
		var t: Vector2i = p["tiles"][0]
		if _bolt_ok(t): spots.append([MapView.w2s(t.x + 0.5, t.y + 0.5) - Vector2(0, float(p["height"]) * 56.0), t])
	if spots.is_empty():
		for i in 24:
			var t: Vector2i = map.player.hex + Vector2i(randi_range(-14, 14), randi_range(-14, 14))
			if _bolt_ok(t) and open_at(t) and not map.is_blocked(t):
				spots.append([MapView.w2s(t.x + 0.5, t.y + 0.5), t])
				break
	if spots.is_empty(): return
	bolts += 1
	var s: Array = spots[randi() % spots.size()]
	_draw_bolt(s[0])
	map.flash_light(s[0], Color(0.75, 0.85, 1.0), 0.45)
	map._shake = maxf(map._shake, 4.0)

func _bolt_ok(t: Vector2i) -> bool:
	var d: int = MapView.hex_dist(t, map.player.hex)
	if d < 5 or d > 15 or not map.inside(t): return false
	for a in map.actors:
		if is_instance_valid(a) and not a.dead and MapView.hex_dist(a.hex, t) < 3: return false
	return true

func hold_bolt(at: Vector2) -> void:
	_draw_bolt(at, true)

var _warmed := false

func _warm_bolt() -> void:
	## The first bolt would hold the picture up while the graphics driver builds its shader: one is drawn before, too faint to be seen.
	if _warmed or map.player == null or DisplayServer.get_name() == "headless": return
	_warmed = true
	for n in ["thunder_near1", "thunder_near2", "thunder_far1", "thunder_far2", "thunder_far3"]: Audio._stream("res://assets/audio/sfx/%s.ogg" % n)
	_draw_bolt(map.player.position, false, true)

func _draw_bolt(at: Vector2, stay := false, faint := false) -> void:
	var g := Node2D.new()
	g.z_index = 62
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var top := Vector2(at.x + randf_range(-160, 160), at.y - 1100.0)
	var main := _jag(top, at, 7, 0.16)
	var paths: Array = [[main, 1.0]]
	for i in 5:
		var from: Vector2 = main[randi_range(main.size() / 5, main.size() * 4 / 5)]
		var to := from + Vector2((1.0 if randf() < 0.5 else -1.0) * randf_range(70, 240), randf_range(110, 280))
		var arm := _jag(from, to, 5, 0.20)
		paths.append([arm, 0.55])
		if randf() < 0.6: paths.append([_jag(arm[arm.size() / 2], arm[arm.size() / 2] + Vector2(randf_range(-90, 90), randf_range(50, 130)), 4, 0.22), 0.3])
	for p in paths:
		for lay in [[30.0, Color(0.30, 0.42, 1.0, 0.10)], [11.0, Color(0.45, 0.60, 1.0, 0.30)], [3.4, Color(0.92, 0.96, 1.0, 1.0)]]:
			var ln := Line2D.new()
			ln.points = p[0]
			ln.width = maxf(1.2, float(lay[0]) * float(p[1]))
			ln.joint_mode = Line2D.LINE_JOINT_ROUND
			ln.default_color = lay[1]
			ln.material = mat
			if float(p[1]) < 1.0:                        # an arm runs out
				var c := Curve.new()
				c.add_point(Vector2(0, 1)); c.add_point(Vector2(1, 0.15))
				ln.width_curve = c
			g.add_child(ln)
	map.add_child(g)
	if stay: return
	var tw := g.create_tween()
	if faint:
		g.modulate.a = 0.004
		tw.tween_interval(0.4)
		tw.tween_callback(g.queue_free)
		return
	tw.tween_property(g, "modulate:a", 0.15, 0.07)
	tw.tween_property(g, "modulate:a", 0.9, 0.03)
	tw.tween_property(g, "modulate:a", 0.0, 0.28)
	tw.tween_callback(g.queue_free)

func _jag(a: Vector2, b: Vector2, deep: int, off: float) -> PackedVector2Array:
	## A line that is broken again and again, each time by a share `off` of its length.
	var out := PackedVector2Array([a, b])
	for d in deep:
		var n := PackedVector2Array()
		for i in out.size() - 1:
			var p := out[i]
			var q := out[i + 1]
			n.append(p)
			n.append((p + q) * 0.5 + (q - p).orthogonal() * randf_range(-off, off))
		n.append(out[out.size() - 1])
		out = n
	return out

# ---------------------------------------------------------------- sound
func _sound() -> void:
	_under = map.in_zone_indoor()
	var s = w.get("sound")
	if s is Array: Audio.weather(String(s[2 if _under else 0]), float(s[3 if _under else 1]))
	else: Audio.weather("")

# ---------------------------------------------------------------- per frame
func _put(node: ColorRect, e: Dictionary, veil: bool) -> void:
	var sm: ShaderMaterial = node.material
	var c := Color(String(e["col"]))
	c.a = float(e["a"])
	sm.set_shader_parameter("col", c)
	var keys := {"banks": 0.7, "near": 340.0, "thin": 0.35, "scale": 1.0} if veil else {"len": 40.0, "wide": 1.2, "speed": 1000.0, "sway": 0.0, "gap": 30.0}
	for k in keys: sm.set_shader_parameter(k, float(e.get(k, keys[k])))
	var v: Array = e.get("drift" if veil else "dir", [0, 1])
	sm.set_shader_parameter("drift" if veil else "dir", Vector2(float(v[0]), float(v[1])))
	if not veil:
		var full: bool = G.perf_level("particles") >= 2
		sm.set_shader_parameter("layers", int(e.get("layers", 3)) if full else 1)

func _drive(dt: float) -> void:
	## Brings both sheets towards the weather: out with the old one first, then in with the new one.
	var lv: int = G.perf_level("particles")
	var ft: Dictionary = w.get("fall", {}) if lv > 0 else {}
	if not is_same(_fall_of, ft):
		_fall_k = move_toward(_fall_k, 0.0, dt / FADE * 2.0)
		if _fall_k <= 0.0:
			_fall_of = ft
			if not ft.is_empty(): _put(_fall, ft, false)
	if is_same(_fall_of, ft) and not ft.is_empty(): _fall_k = move_toward(_fall_k, 1.0, dt / FADE)
	var vt: Dictionary = w.get("veil", {})
	if not is_same(_veil_of, vt):
		_veil_k = move_toward(_veil_k, 0.0, dt / FADE * 2.0)
		if _veil_k <= 0.0:
			_veil_of = vt
			if not vt.is_empty(): _put(_veil, vt, true)
	if is_same(_veil_of, vt) and not vt.is_empty(): _veil_k = move_toward(_veil_k, 1.0, dt / FADE)
	_fall.visible = _fall_k > 0.0
	_veil.visible = _veil_k > 0.0

func glare(daylight: float) -> float:
	## Snow on the ground makes the day brighter (MapView._update_ambient).
	return 1.0 + GLARE * maxf(_snow_s, 0.0) * daylight

func light_now() -> float:
	var c: Color = map.amb_col
	return clampf((c.r * 0.3 + c.g * 0.59 + c.b * 0.11) * 1.05, 0.0, 1.0)

func _process(dt: float) -> void:
	if map == null or not _open or map.player == null or map.cam == null: return
	_drive(dt)
	_ground(dt)
	if tint != _tint_to:
		var k := clampf(dt / FADE * 2.0, 0.0, 1.0)
		tint = Color(move_toward(tint.r, _tint_to.r, k * 0.35), move_toward(tint.g, _tint_to.g, k * 0.35), move_toward(tint.b, _tint_to.b, k * 0.35))
		map._update_ambient()
	# --- lightning
	if w.has("bolts") and not map.paused:
		_next -= dt
		if _next <= 0.0:
			_next = randf_range(float(w["bolts"][0]), float(w["bolts"][1]))
			strike()
	var f := 0.0
	var slow := 0.30 if G.perf_level("lightning") == 0 else 0.085
	for i in range(_pulses.size() - 1, -1, -1):
		var p: Array = _pulses[i]
		if float(p[0]) > 0.0:
			p[0] = float(p[0]) - dt
			continue
		f = maxf(f, float(p[1]) * exp(-float(p[2]) / slow))
		p[2] = float(p[2]) + dt
		if float(p[2]) > slow * 6.0: _pulses.remove_at(i)
	if show_flash >= 0.0: f = show_flash
	if f < 0.004: f = 0.0
	if f > 0.0 or flash > 0.0:
		flash = f
		map._modulate.color = map.amb_col.lerp(Color(1.02, 1.10, 1.30), f * 0.85)
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i][0] = float(_thunder[i][0]) - dt
		if float(_thunder[i][0]) <= 0.0:
			Audio.sfx(String(_thunder[i][1]), 0.10, float(_thunder[i][2]))
			_thunder.remove_at(i)
	# --- the sheets follow the camera; none of it in the room the player is in
	if map.in_zone_indoor():
		_room = map._zone_in["rect"]
		_room_k = move_toward(_room_k, 1.0, dt * 4.0)
	else: _room_k = move_toward(_room_k, 0.0, dt * 4.0)
	if _under != map.in_zone_indoor(): _sound()
	var l := light_now()
	for node: ColorRect in [_fall, _veil]:
		if not node.visible: continue
		var sm: ShaderMaterial = node.material
		sm.set_shader_parameter("cam", map.cam.get_screen_center_position())
		sm.set_shader_parameter("view", node.size)
		sm.set_shader_parameter("zoom", map.cam.zoom.x)
		sm.set_shader_parameter("room", Vector4(_room.position.x, _room.position.y, _room.end.x, _room.end.y))
		sm.set_shader_parameter("room_k", _room_k)
		sm.set_shader_parameter("lum", clampf(l + flash * 0.9, 0.0, 1.2))
	if _fall.visible: _fall.material.set_shader_parameter("amount", _fall_k * 0.85)
	if _veil.visible:
		_veil.material.set_shader_parameter("amount", _veil_k)
		_veil.material.set_shader_parameter("who", map.player.position)
	_print_t += dt
	if _print_t >= 0.08:
		_print_t = 0.0
		_track()
