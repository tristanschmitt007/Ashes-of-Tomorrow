class_name MapView
extends Node2D
## Renders one map (see docs/ARCHITECTURE.md for the JSON format) and runs exploration on it.
## Logical grid: hexes. Hex (c, r) lives in tile (c, r); odd rows are shifted half a tile.

const Facing = preload("res://scripts/systems/facing.gd")
const Ground = preload("res://scripts/world/ground.gd")
const RareWeapons = preload("res://scripts/systems/rare_weapons.gd")
const Lakes = preload("res://scripts/systems/lakes.gd")
const Stream = preload("res://scripts/world/stream.gd")
var stream: Stream                          # what is near the screen (scripts/world/stream.gd)
var _doors: Array = []                     # runtime props with a door
var _low_walls := {}                       # walls cut down right now
var _wall_caps := {}                       # front tile of four wall tiles in a square -> what lies on top between them (a wall two tiles thick)
var floor_tones := {}                      # floor -> Vector3: how this map tints its grounds towards each other (Ground.tones)
const FLOOR_ORDER := ["tiles_clinic", "tiles_dark", "carpet_red", "wood_planks", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play", "metal_plate", "deck_steel", "metal_grate", "concrete", "concrete_cracked", "asphalt", "asphalt_overgrown", "cobble",
	"gravel", "rock", "alpine_rock", "glass_ground", "salt_flat", "sand", "sand_wet", "dirt", "farmland", "mud", "swamp_mud", "grass_dry", "heather_ground", "leaf_litter", "forest_floor",
	"orchard_grass", "grass_lush", "meadow", "moss", "snow", "ash", "rubble", "water", "toxic"]      # A15: biome grounds of tools/art_biome_floors.py (later = bleeds over earlier)
const HARD := ["tiles_clinic", "tiles_dark", "carpet_red", "wood_planks", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play", "metal_plate", "deck_steel", "metal_grate"]
const STEP := {"metal_plate": "metal", "deck_steel": "metal", "metal_grate": "metal", "concrete": "concrete", "concrete_cracked": "concrete", "asphalt": "concrete", "cobble": "concrete",
	"tiles_clinic": "concrete", "tiles_dark": "concrete", "rock": "concrete", "wood_planks": "wood", "carpet_red": "wood", "mall_terrazzo": "concrete", "mall_lino": "concrete", "mall_carpet": "wood", "mall_parquet": "wood", "mall_play": "wood"}

var def: Dictionary = {}
var id := ""
var w := 0
var h := 0
var blocked := PackedByteArray()        # per tile: 1 = cannot stand here
var opaque := PackedByteArray()         # per tile: 1 = blocks line of sight
var coverg := PackedByteArray()         # per tile: cover value given by a prop
var lake_tile := {}                     # tile -> what of a pond or lake lies there (scripts/systems/lakes.gd)
var block_tile := {}                         # tile -> 1 (nobody sees across) | 2 (cover) for def["blocks"]
var floor_type: Array = []
var actors: Array = []
var occ := {}                           # hex -> Actor
var props := {}                         # id -> runtime prop {def, node, tiles, ...}
var prop_tile := {}                     # tile -> prop
var walls := {}                         # tile -> {s, full, low, afull, alow, low_on}
var zones: Array = []
var lights: Array = []                  # {node, energy, flicker, always}
var player: Actor
var combat: Combat
var in_combat: bool:
	get: return combat != null and combat.active
var hover_actor: Actor = null
var hover_prop = null
var hover_hex := Vector2i(-1, -1)
var attack_mode := false
var paused := false                     # a window or dialogue is open
var weather := "clear"                  # a kind of data/weather.json; drawn by ext/sky.gd
var amb_col := Color.WHITE              # the light of the map without lightning
var fx: Node2D
var cam: Camera2D
var lean := 0.0                         # radians, clockwise

var _astar := AStar2D.new()
var _floor_root: Node2D
var _decals: Node2D
var _overlay: Node2D
var _ysort: Node2D
var _modulate: CanvasModulate
var _weather_layer: CanvasLayer
var _grade: ColorRect
var _pending := Callable()
var _pending_target := Vector2i.ZERO
var _pending_range := 1
var _clock := 0.0
var _ai_clock := 0.0
var _path_preview: Array = []
var _shake := 0.0
var _zone_in = null
var _weather_t := 0.0
var _light_tex: Texture2D
var _player_light: PointLight2D
var _soft_tex: Texture2D
var _dyn := 0
var cam_free := false

# ---------------------------------------------------------------- geometry helpers
static func w2s(x: float, y: float) -> Vector2: return Vector2((x - y) * 48.0, (x + y) * 24.0)
static func s2w(p: Vector2) -> Vector2:
	var a := p.x / 48.0
	var b := p.y / 24.0
	return Vector2((a + b) * 0.5, (b - a) * 0.5)
static func hex_center(hx: Vector2i) -> Vector2: return Vector2(hx.x + 0.25 + 0.5 * (hx.y & 1), hx.y + 0.5)
static func hex_pos(hx: Vector2i) -> Vector2:
	var c := hex_center(hx)
	return w2s(c.x, c.y)
static func hex_at(world: Vector2) -> Vector2i:
	var r := int(floor(world.y))
	return Vector2i(int(floor(world.x + 0.25 - 0.5 * (r & 1))), r)
static func neighbors(hx: Vector2i) -> Array:
	var o := hx.y & 1
	return [Vector2i(hx.x + 1, hx.y), Vector2i(hx.x - 1, hx.y), Vector2i(hx.x - 1 + o, hx.y - 1), Vector2i(hx.x + o, hx.y - 1), Vector2i(hx.x - 1 + o, hx.y + 1), Vector2i(hx.x + o, hx.y + 1)]
static func hex_dist(a: Vector2i, b: Vector2i) -> int:
	var ax := a.x - (a.y - (a.y & 1)) / 2
	var bx := b.x - (b.y - (b.y & 1)) / 2
	var dx := ax - bx
	var dz := a.y - b.y
	return maxi(maxi(absi(dx), absi(dz)), absi(dx + dz))

func inside(t: Vector2i) -> bool: return t.x >= 0 and t.y >= 0 and t.x < w and t.y < h
func ti(t: Vector2i) -> int: return t.y * w + t.x
func is_blocked(t: Vector2i) -> bool: return not inside(t) or blocked[ti(t)] == 1
func is_opaque(t: Vector2i) -> bool: return not inside(t) or opaque[ti(t)] == 1
func actor_at(hx: Vector2i): return occ.get(hx)
func item_used(c: Dictionary, item_id: String) -> void:
	## Somebody on the map used an item (G.use_item): the figure makes the movement for it.
	for a in actors:
		if is_same(a.c, c):
			a.use_item(item_id)
			return
func can_step(a: Actor, hx: Vector2i) -> bool:
	if is_blocked(hx) and not (a.has_meta("swims") and a.get_meta("swims").has(hx)): return false      # (ext/croc.gd: water is its floor)
	var o = occ.get(hx)
	return o == null or o == a

# ---------------------------------------------------------------- loading
func _tidy_stored() -> void:
	## A generated place that an older save built before the placement rules existed gets them now, once. Plants that
	## break a rule are marked removed and nothing changes its place in the list, so every crate and door keeps the state
	## the save has for it. If carrying a bench or a lamp somewhere would cut a way off, only the plants are tidied.
	var Placement = load("res://scripts/systems/placement.gd")
	var Sites = load("res://scripts/systems/sites.gd")
	var before: Array = (def.get("props", []) as Array).duplicate(true)
	var bad: int = (Sites.check(def) as Array).size()
	Placement.tidy(def, true, true, func() -> bool: return (Sites.check(def) as Array).size() <= bad)
	if (Sites.check(def) as Array).size() > bad:
		def["props"] = before
		Placement.tidy(def, true, false)
	def["tidy"] = true

func _grow_stored() -> void:
	## A place an older save knows from the time when maps were small gets its wide land now, to the south and east.
	if int(def.get("lvl", 0)) > 0 or not (def.has("loc") or id.begins_with("wild_") or id.begins_with("enc_")): return
	load("res://scripts/systems/outland.gd").for_saved(def)

func load_map(map_id: String, spawn := "default") -> void:
	id = map_id
	var saved: Dictionary = G.state["maps"].get(map_id, {})
	def = saved["def"] if saved.has("def") else DB.map(map_id)
	if def.is_empty():
		push_error("Map not found: " + map_id)
		return
	if saved.has("def") and not bool(def.get("tidy", false)): _tidy_stored()
	if saved.has("def") and bool(def.get("outdoor", true)) and not bool(def.get("grown", false)): _grow_stored()
	if saved.has("def"): preload("res://scripts/systems/undertown.gd").way_in(map_id, def)
	if saved.has("def"): load("res://scripts/systems/bunkers.gd").fit(map_id)      # numbered bunkers: door, stores, strongroom, keycards
	w = int(def["w"]); h = int(def["h"])
	G.mapview = self
	G.state["map"] = map_id
	_a39_prefetch(saved)      # A39: frees art no map uses any more, loads the big art of this map on worker threads
	_build_nodes()
	_build_grids()
	_build_walls()
	_build_props(saved)
	_build_zones()
	_build_astar()
	_spawn_actors(saved, spawn)
	_load_seen(saved)
	_load_ext()
	_build_floor()            # after the extensions: flora knows the land beyond the edge
	DB.tex_end()              # A39
	var first: bool = not saved.get("visited", false)
	if not G.state["maps"].has(map_id): G.state["maps"][map_id] = {}
	G.state["maps"][map_id]["visited"] = true
	weather = ext["sky"].kind_for(String(G.state.get("weather", "overcast")))
	_apply_weather()
	_update_ambient(true)
	Audio.music(def.get("music", "wasteland"))
	Audio.amb(def.get("amb", "wind"))
	_center_cam(true)
	_update_cutaway()
	if first: G.run(def.get("first_enter"))
	G.run(def.get("on_enter"))
	if not G.request.is_connected(_on_request): G.request.connect(_on_request)
	if not G.time_passed.is_connected(_on_time): G.time_passed.connect(_on_time)
	_check_triggers()

func _a39_prefetch(saved: Dictionary) -> void:
	## A39 (docs/PERFORMANCE.md): tells the texture cache what this map will show. Character sheets, building shells,
	## props and floors are then decoded on worker threads while the map is built; a wrong guess only costs time.
	var want := {}                 # in the order the map is built: the small ones first, so that the build never waits long
	var fk: Dictionary = def.get("floor_key", {})
	for ch in fk:
		if Ground.WET.has(String(fk[ch])): continue              # water is painted by its shader, without a picture
		for row in def.get("floor", []):
			if String(row).contains(String(ch)):
				want["floors/%s.png" % String(fk[ch])] = true
				break
	for q in _floor_patches():
		if not Ground.WET.has(String(q["floor"])): want["floors/%s.png" % String(q["floor"])] = true
	var pm: Dictionary = DB.manifests["props"]
	for pd in def.get("props", []):
		var n := String(pd.get("prop", ""))
		if n != "" and not (pd.has("if") and not G.eval(pd["if"])): want["props/%s.png" % _prop_sprite_name(pd)] = true
	for l in def.get("lakes", []):
		for suffix in ["", "_w", "_t"]: want["lakes/%s%s.png" % [l["id"], suffix]] = true
	for zd in def.get("zones", []):
		if zd.has("roof") and not (zd.has("if") and not G.eval(zd["if"])): want["roofs/%s_%dx%d.png" % [zd["roof"], int(zd["w"]), int(zd["h"])]] = true
	var sa: Dictionary = saved.get("actors", {})
	for aid in sa:
		if sa[aid] is Dictionary and sa[aid].get("c") is Dictionary and not sa[aid].get("removed", false): want["chars/%s.png" % String(sa[aid]["c"].get("sprite", "m_villager"))] = true
	for ad in def.get("actors", []):
		if sa.has(String(ad.get("id", ""))) or G.flag("gone_" + String(ad.get("id", ""))) or (ad.has("if") and not G.eval(ad["if"])): continue
		want["chars/%s.png" % String(DB.actors.get(String(ad.get("tpl", "")), {}).get("sprite", "m_villager"))] = true
	for c in G.party(): want["chars/%s.png" % String(c.get("sprite", "m_villager"))] = true
	for f in want.keys():
		if String(f).begins_with("chars/") and DB.manifests["chars"].get(String(f).get_file().get_basename(), {}).has("cut"): want[String(f).get_basename() + "_b.png"] = true
		if String(f).begins_with("chars/"):
			for i in range(1, int(DB.manifests["chars"].get(String(f).get_file().get_basename(), {}).get("atlas", 1))): want["%s_p%d.png" % [String(f).get_basename(), i]] = true
	DB.tex_begin(want.keys())
	if is_inside_tree(): get_tree().create_timer(1.0).timeout.connect(DB.tex_trim)      # once more when the map before this one is really gone

## Map extensions: every script res://scripts/world/ext/<name>.gd (extends Node) is added as a child named <name>
## after the map is built and gets attach(map) called. Order as listed. A missing file is skipped.
const EXT := ["lakes", "caravans", "flora", "ambient", "pathing", "survival", "puzzles", "events", "companions", "boss", "sitelife", "questmarks", "wildlife", "doorsigns", "flashlight", "freemove", "fire", "sleep", "sewer", "sky", "daily", "blood", "longroad", "tide", "critters", "small", "croc", "tiny", "lit", "height", "wehr", "afloat", "voices", "beacon", "dam", "rig", "lurk", "trade", "patrol", "display", "tannoy", "halls", "home", "front", "river", "cables"]      # caravans first: no grass grows through a trader's cart
var ext := {}
func _load_ext() -> void:
	for n in EXT:
		var p := "res://scripts/world/ext/%s.gd" % n
		if not ResourceLoader.exists(p): continue
		var scr = load(p)
		if scr == null: continue
		var node: Node = scr.new()
		node.name = n
		add_child(node)
		ext[n] = node
		if node.has_method("attach"): node.attach(self)

func _exit_tree() -> void:
	if G.request.is_connected(_on_request): G.request.disconnect(_on_request)
	if G.time_passed.is_connected(_on_time): G.time_passed.disconnect(_on_time)
	if G.mapview == self: G.mapview = null

func _build_nodes() -> void:
	_floor_root = Node2D.new(); _floor_root.z_index = -20; add_child(_floor_root)
	_decals = Node2D.new(); _decals.z_index = -10; add_child(_decals)
	_overlay = _Overlay.new(); _overlay.map = self; _overlay.z_index = -5; add_child(_overlay)
	_ysort = Node2D.new(); _ysort.y_sort_enabled = true; add_child(_ysort)
	stream = Stream.new(); stream.map = self; add_child(stream)
	fx = Node2D.new(); fx.z_index = 60; add_child(fx)
	_modulate = CanvasModulate.new(); add_child(_modulate)
	cam = Camera2D.new(); add_child(cam); cam.make_current()
	cam.position_smoothing_enabled = true; cam.position_smoothing_speed = 6.0
	lean = deg_to_rad(float(def.get("lean", 0.0)))       # a floor that is not level (Platform Nordstern): the picture leans, people stand upright in it
	if lean != 0.0:
		cam.ignore_rotation = false
		cam.rotation = -lean
	combat = Combat.new(); combat.map = self; add_child(combat)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(0, 0, 0, 1))
	for i in range(1, 10):
		var t := i / 10.0
		var v := pow(1.0 - t, 2.4)
		g.add_point(t, Color(v, v, v, 1))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 256; gt.height = 256
	_light_tex = gt
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1)); g2.set_color(1, Color(1, 1, 1, 0))
	g2.add_point(0.5, Color(1, 1, 1, 0.45))
	var gt2 := GradientTexture2D.new()
	gt2.gradient = g2; gt2.fill = GradientTexture2D.FILL_RADIAL; gt2.fill_from = Vector2(0.5, 0.5); gt2.fill_to = Vector2(1.0, 0.5); gt2.width = 128; gt2.height = 128
	_soft_tex = gt2
	_weather_layer = CanvasLayer.new(); _weather_layer.layer = 2; add_child(_weather_layer)
	var gl := CanvasLayer.new(); gl.layer = 3; add_child(gl)
	_grade = ColorRect.new()
	_grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := ShaderMaterial.new()
	sh.shader = load("res://scripts/world/grade.gdshader")
	_grade.material = sh
	_grade.visible = bool(G.settings.get("grade", true))
	gl.add_child(_grade)

func _build_grids() -> void:
	blocked.resize(w * h); blocked.fill(0)
	opaque.resize(w * h); opaque.fill(0)
	coverg.resize(w * h); coverg.fill(0)
	floor_type.resize(w * h)
	var fk: Dictionary = def.get("floor_key", {})
	var rows: Array = def.get("floor", [])
	for y in h:
		var row: String = rows[y] if y < rows.size() else ""
		for x in w:
			var ch := row[x] if x < row.length() else " "
			var ft: String = fk.get(ch, "")
			floor_type[y * w + x] = ft
			if ft == "" or ft == "water" or ft == "toxic_deep": blocked[y * w + x] = 1
	for q in _floor_patches():
		for y in range(int(q["y"]), int(q["y"]) + int(q["h"])):
			for x in range(int(q["x"]), int(q["x"]) + int(q["w"])):
				var t := Vector2i(x, y)
				if not inside(t): continue
				floor_type[ti(t)] = q["floor"]
				blocked[ti(t)] = 1 if q["floor"] in ["", "water", "toxic_deep"] else 0
	block_tile.clear()
	for b in def.get("blocks", []):                    # [x, y, w, h, kind]: walls, pillars and wrecks that are part of a picture (tools/kit.py)
		for y in range(int(b[1]), int(b[1]) + int(b[3])):
			for x in range(int(b[0]), int(b[0]) + int(b[2])):
				var t := Vector2i(x, y)
				if not inside(t): continue
				blocked[ti(t)] = 1
				block_tile[t] = int(b[4])
				if int(b[4]) == 1: opaque[ti(t)] = 1
				else: coverg[ti(t)] = 40
	lake_tile = Lakes.tiles(def)                       # ponds and lakes with modelled banks: their water and rocks
	for t: Vector2i in lake_tile:
		if not inside(t): continue
		var lk: String = lake_tile[t]
		if lk != ",": blocked[ti(t)] = 1
		if lk == "H": opaque[ti(t)] = 1
		elif lk == "#": coverg[ti(t)] = 25

func _floor_patches() -> Array:
	## "patches": [{x, y, w, h, floor, if?}] lay another floor where something has happened: water that has run off, a fire
	## that has passed. Looked at when the map is built, like "if" on props.
	return def.get("patches", []).filter(func(q): return not q.has("if") or bool(G.eval(q["if"])))

func is_water(t: Vector2i) -> bool:
	## Water a person cannot walk on: the floor of that name, and the middle of ponds and lakes.
	return inside(t) and (floor_type[ti(t)] == "water" or lake_tile.get(t, "") == "~" or (def.has("tide") and ext.has("tide") and ext["tide"].wet(t)))

func _build_floor() -> void:
	## The ground as meshes, one per floor type and pass (scripts/world/ground.gd). Built after the extensions are
	## loaded: where the flora extension knows the land beyond the edge, map and surroundings are made in one go, so
	## that a patch of ground runs across the edge of the map without a seam.
	for ch in _floor_root.get_children(): ch.queue_free()
	var fl = ext.get("flora")
	var ring: int = int(fl.ring()) if fl != null and fl.has_method("ring") else 0
	var type_at := func(x: int, y: int) -> String:
		return floor_type[y * w + x] if (x >= 0 and y >= 0 and x < w and y < h) else ""
	if ring > 0: type_at = fl.floor_at
	var wall_at := func(x: int, y: int) -> bool:
		return _wall_mat(x, y) != ""
	# a floor in one piece takes the light of sixteen lamps and no more (GL Compatibility), so a map with many lamps is laid in squares as well
	if w * h > Stream.WHOLE or (w * h > 900 and (def.get("props", []) as Array).filter(func(pd): return (pd as Dictionary).has("light")).size() > 14):      # a wide map: in squares, those on screen first
		var walled := PackedByteArray()
		walled.resize(w * h)
		var area := {}
		var used := {}
		for y in range(-ring, h + ring):
			for x in range(-ring, w + ring):
				var ft: String = type_at.call(x, y)
				var wl: bool = x >= 0 and y >= 0 and x < w and y < h and _wall_mat(x, y) != ""
				if wl: walled[y * w + x] = 1          # also where no floor lies under it: the ground next to it then reaches up to the wall
				if ft == "": continue
				used[ft] = true
				if not wl and not Ground.WET.has(ft) and not HARD.has(ft): area[ft] = int(area.get(ft, 0)) + 1
		var ww := w
		var hh := h
		var is_wall := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < ww and y < hh and walled[y * ww + x] == 1
		floor_tones = Ground.tones(area, HARD, DB.floor_rgb())
		for ft in used:
			if Ground.WET.has(ft): continue                     # water has a look of its own: its old picture (5 MB) is not needed
			if DB.tex("floors/%s.png" % ft) != null: DB.floor_mat(ft).set_shader_parameter("tone", floor_tones.get(ft, Vector3.ONE))
		_center_cam(true)
		stream.start_ground(-ring, -ring, w + ring, h + ring, [FLOOR_ORDER, HARD, type_at, is_wall, is_sewer()])
		stream.refresh(true)
		_water_weather()
		return
	var res: Dictionary = Ground.build(-ring, -ring, w + ring, h + ring, FLOOR_ORDER, HARD, type_at, wall_at, is_sewer())
	floor_tones = Ground.tones(res["area"], HARD, DB.floor_rgb())
	for pd in [res["base"], res["over"]]:
		for ft in pd: DB.floor_mat(ft).set_shader_parameter("tone", floor_tones.get(ft, Vector3.ONE))
	add_ground(res)
	_water_weather()

func add_ground(res: Dictionary) -> void:
	## The meshes of one result of Ground.build().
	if res.is_empty(): return
	var order: Array = FLOOR_ORDER.duplicate()
	for pass_d in [res["base"], res["over"]]:
		for ft in pass_d:
			if not order.has(ft): order.append(ft)
	for pass_d in [res["base"], res["over"]]:
		for ft in order:
			if not pass_d.has(ft): continue
			var tex := DB.tex("floors/%s.png" % ft)
			if tex == null: continue
			var arr: Array = pass_d[ft]
			var m := ArrayMesh.new()
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = arr[0]
			arrays[Mesh.ARRAY_TEX_UV] = arr[1]
			arrays[Mesh.ARRAY_COLOR] = arr[2]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance2D.new()
			mi.mesh = m
			mi.texture = tex
			mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			mi.material = DB.floor_mat(ft)
			_floor_root.add_child(mi)
	for ft in res["water"]:
		var wa: Array = res["water"][ft]
		if (wa[0] as PackedVector2Array).is_empty(): continue
		var wm := ArrayMesh.new()
		var warr := []
		warr.resize(Mesh.ARRAY_MAX)
		warr[Mesh.ARRAY_VERTEX] = wa[0]
		warr[Mesh.ARRAY_TEX_UV] = wa[1]
		warr[Mesh.ARRAY_COLOR] = wa[2]
		wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, warr)
		var wi := MeshInstance2D.new()
		wi.mesh = wm
		wi.material = DB.water_mat(ft, water_look())
		_floor_root.add_child(wi)

func water_look() -> String:
	## Which of the waters of data/water.json lies on this map: the map says so ("water_look"), or its biome.
	var b := String(def.get("biome", ""))
	if b == "": b = String(DB.regions.get(String(def.get("region", "")), {}).get("biome", "wasteland"))
	return String(def.get("water_look", "sewage" if String(def.get("theme", "")) == "sewer" else DB.water_of_biome(b)))

func is_sewer() -> bool:
	## Dirty water between walls: channels with straight sides, and what ext/sewer.gd does in them.
	return not def.get("outdoor", true) and (water_look() == "sewage" or def.get("sewer", false))

func _water_weather() -> void:
	DB.water_rain(float(DB.weather(weather).get("rings", 0.0)) if def.get("outdoor", true) else 0.0)

func _wall_mat(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= w or y >= h: return ""
	var rows: Array = def.get("walls", [])
	if y >= rows.size(): return ""
	var row: String = rows[y]
	if x >= row.length(): return ""
	return def.get("wall_key", {}).get(row[x], "")

func _back_wall(x: int, y: int) -> bool:
	## Is there something for furniture to stand against? (scripts/systems/facing.gd)
	return _wall_mat(x, y) != "" or int(block_tile.get(Vector2i(x, y), 0)) == 1

func _is_wallish(x: int, y: int) -> bool:
	if _wall_mat(x, y) != "": return true
	var p = prop_tile.get(Vector2i(x, y))
	return p != null and p["def"].has("door")

func _build_walls() -> void:
	# doors must be known for wall masks: pre-scan props
	var door_tiles := {}
	for pd in def.get("props", []):
		if pd.has("door"): door_tiles[Vector2i(int(pd["x"]), int(pd["y"]))] = true
	var man: Dictionary = DB.manifests["walls"]
	for y in h:
		for x in w:
			var mat := _wall_mat(x, y)
			if mat == "": continue
			var mask := 0
			if _wall_mat(x, y - 1) != "" or door_tiles.has(Vector2i(x, y - 1)): mask |= 1
			if _wall_mat(x + 1, y) != "" or door_tiles.has(Vector2i(x + 1, y)): mask |= 2
			if _wall_mat(x, y + 1) != "" or door_tiles.has(Vector2i(x, y + 1)): mask |= 4
			if _wall_mat(x - 1, y) != "" or door_tiles.has(Vector2i(x - 1, y)): mask |= 8
			var nm := "%s_%d" % [mat, mask]
			var suffix := ""
			if mask == 5 or mask == 10:
				var v := (x * 7 + y * 13) % 3
				if v > 0 and man.has("%s_full_v%d" % [nm, v]): suffix = "_v%d" % v
			var fn := nm + "_full" + suffix
			var ln := nm + "_low" + suffix
			if not man.has(fn): fn = nm + "_full"
			if not man.has(ln): ln = nm + "_low"
			if not man.has(fn): continue
			var s := Sprite2D.new()
			s.centered = false
			s.position = w2s(x + 0.5, y + 0.5)
			_set_spr(s, "walls", fn)
			stream.put(s, x, y, Rect2(s.position - Vector2(60, 200), Vector2(120, 240)), false)
			walls[Vector2i(x, y)] = {"s": s, "full": fn, "low": ln, "low_on": false, "mask": mask, "mat": mat}
			blocked[y * w + x] = 1
			opaque[y * w + x] = 1
	for t: Vector2i in walls:                  # a wall two tiles thick is closed on top, full or cut down
		if not (walls.has(t + Vector2i(-1, 0)) and walls.has(t + Vector2i(0, -1)) and walls.has(t + Vector2i(-1, -1))): continue
		var nm := "%s_cap_" % _wall_mat(t.x, t.y)
		if not man.has(nm + "full"): continue
		var s := Sprite2D.new()
		s.centered = false
		_set_spr(s, "walls", nm + "full")
		s.scale = Vector2.ONE                      # (a child of the front wall: that one is scaled already, and when it goes thin this goes with it)
		(walls[t]["s"] as Sprite2D).add_child(s)
		_wall_caps[t] = {"s": s, "full": nm + "full", "low": nm + "low", "low_on": false}

func _cap_low(t: Vector2i) -> void:
	## The top between four wall tiles lies as low as the lowest of them.
	var c = _wall_caps.get(t)
	if c == null: return
	var low := false
	for o in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]: low = low or walls[t + o]["low_on"]
	c["s"].visible = not low or walls[t]["low_on"]      # cut down behind a wall that stays up: that wall hides it
	if low == c["low_on"]: return
	c["low_on"] = low
	_set_spr(c["s"], "walls", c["low"] if low else c["full"])
	c["s"].scale = Vector2.ONE

func _trim(t: Vector2i) -> void:
	## Masonry several tiles thick that is cut down in part: what stays up ends in a straight face, without the stumps that would have
	## reached into the tiles now gone (they stood there like battlements).
	var wd = walls.get(t)
	if wd == null: return
	if wd.has("foot"): wd["foot"].visible = false
	if wd["low_on"]: return
	var thick := false
	for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: thick = thick or _wall_caps.has(t + o)
	if not thick: return
	var mask := int(wd["mask"])
	for i in 4:
		var q = walls.get(t + [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][i])
		if q != null and q["low_on"]: mask &= ~(1 << i)
	var nm: String = wd["full"] if mask == int(wd["mask"]) else "%s_%d_full" % [wd["mat"], mask]
	if DB.manifests["walls"].has(nm): _set_spr(wd["s"], "walls", nm)
	if mask == int(wd["mask"]): return
	if not wd.has("foot"):                     # down below it goes on into its neighbours as before
		var f := Sprite2D.new()
		f.centered = false
		f.show_behind_parent = true
		_set_spr(f, "walls", wd["low"])
		f.scale = Vector2.ONE
		(wd["s"] as Sprite2D).add_child(f)
		wd["foot"] = f
	wd["foot"].visible = true

func _set_spr(s: Sprite2D, cat: String, nm: String) -> void:
	## Texture, anchor and resolution scale of a single sprite from a manifest entry.
	## Manifest anchors are in logical pixels; "s" says how many texture pixels one logical pixel has (2 = high resolution art).
	var me: Dictionary = DB.manifests[cat][nm]
	var k := float(me.get("s", 1))
	s.texture = DB.tex("%s/%s.png" % [cat, nm])
	s.scale = Vector2(1.0 / k, 1.0 / k)
	s.offset = -Vector2(me["anchor"][0], me["anchor"][1]) * k

func seat_of(pd: Dictionary, size := Vector2i.ONE) -> Array:
	## [which way a chair or a bench of this map looks, how far it is pushed up to its table]: scripts/systems/facing.gd
	var sort := func(tx, ty): return int(_sit_at.get(Vector2i(tx, ty), 0))
	if Facing.is_bench(String(pd["prop"])): return Facing.bench(int(pd["x"]), int(pd["y"]), size, sort)
	return Facing.seat(int(pd["x"]), int(pd["y"]), sort)
func seat_push(pd: Dictionary, size := Vector2i.ONE) -> Vector2:
	## A chair stands at its table, not in the middle of its tile with a gap before it.
	if pd.has("face") or pd.has("view"): return Vector2.ZERO
	var st := seat_of(pd, size)
	return Vector2(Facing.DIRS[st[0]]) * float(st[1]) if st[0] != "" else Vector2.ZERO

func _prop_sprite_name(pd: Dictionary) -> String:
	var man: Dictionary = DB.manifests["props"]
	if pd.has("door"):
		var d: Dictionary = pd["door"]
		var along_y := _wall_mat(int(pd["x"]), int(pd["y"]) - 1) != "" or _wall_mat(int(pd["x"]), int(pd["y"]) + 1) != ""
		return "door_%s_%s%s" % [d.get("type", "wood"), "open" if d.get("open", false) else "closed", "_r" if along_y else ""]
	var n: String = pd.get("prop", "")
	if pd.has("state_sprite") and pd.get("used", false): n = pd["state_sprite"]
	elif Facing.base(n) != "":
		# furniture with a front shows it to the room: its back goes to the wall it stands at (scripts/systems/facing.gd)
		var fb := Facing.base(n)
		if Facing.is_seat(fb) and not pd.has("face"):
			var st := seat_of(pd)
			if st[0] != "": return Facing.picture(fb, st[0], man)
		var to := String(pd.get("face", ""))
		if to == "" and Facing.is_desk(fb):
			var ds: Array = man.get(fb + "_r" if int(pd.get("r", 0)) == 1 and fb == n else n, {}).get("size", [1, 1])
			to = Facing.desk(int(pd["x"]), int(pd["y"]), Vector2i(int(ds[0]), int(ds[1])), func(tx, ty): return _sit_at.get(Vector2i(tx, ty), 0) == -1)
		return Facing.pick(fb, 1 if fb != n else int(pd.get("r", 0)), int(pd["x"]), int(pd["y"]), man, _back_wall, to)
	if int(pd.get("r", 0)) == 1 and man.has(n + "_r"): n += "_r"
	return n

var _sit_at := {}                       # tile -> Facing.kind() of what stands on it (2 a table, 1 a stove), -1 a chair: chairs turn to their tables, desks to their chairs
func _find_seats(list: Array) -> void:
	var man: Dictionary = DB.manifests["props"]
	for pd in list:
		var n := String(pd.get("prop", ""))
		var k := -1 if Facing.is_seat(n) else Facing.kind(n)
		if k == 0 or pd.has("lift"): continue
		if int(pd.get("r", 0)) == 1 and man.has(n + "_r"): n += "_r"
		var sz: Array = man.get(n, {}).get("size", [1, 1])
		for dy in int(sz[1]):
			for dx in int(sz[0]):
				var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
				if k > int(_sit_at.get(t, 0)) or not _sit_at.has(t): _sit_at[t] = k

func _build_props(saved: Dictionary) -> void:
	var man: Dictionary = DB.manifests["props"]
	_find_seats(def.get("props", []))
	var sp: Dictionary = saved.get("props", {})
	var i := 0
	for src in def.get("props", []):
		i += 1
		var pd: Dictionary = src.duplicate(true)
		if not pd.has("id"): pd["id"] = "p%d" % i
		if sp.has(pd["id"]):
			var st: Dictionary = sp[pd["id"]]
			for k in st:
				if k == "door" and pd.has("door"): pd["door"].merge(st[k], true)
				elif k == "container" and pd.has("container"): pd["container"].merge(st[k], true)
				else: pd[k] = st[k]
		if pd.get("removed", false): continue
		if pd.has("if") and not G.eval(pd["if"]): continue
		_add_prop(pd)
	for pid in sp.keys():                       # bags of dropped items (see drop_items); empty ones are forgotten
		var bd = sp[pid]
		if not (bd is Dictionary) or not bd.get("dyn", false) or props.has(pid): continue
		if bd.get("camp", false) or bd.get("road", false):      # a campfire the player built (ext/fire.gd); what stands there for a quest (ext/longroad.gd)
			_add_prop(bd)
			continue
		if not (bd.get("container") is Dictionary): continue
		if (bd["container"].get("inv", []) as Array).is_empty(): sp.erase(pid)
		else: _add_prop(bd)

func _add_prop(pd: Dictionary) -> void:
	var man: Dictionary = DB.manifests["props"]
	var dflt: Dictionary = DB.props.get(String(pd.get("prop", "")), {})      # data/props.json: lamps shine, crates hold loot
	for dk in dflt:
		if dk == "container" and pd.has("dialogue"): continue               # what one can talk about is not rummaged through
		if not pd.has(dk): pd[dk] = dflt[dk].duplicate(true) if dflt[dk] is Dictionary else dflt[dk]
	for dk in ["light", "container", "station", "look"]:
		if pd.has(dk) and pd[dk] == null: pd.erase(dk)                      # a map can switch a default off with null
	if not _interactive(pd):
		if pd.has("station"): pd["use"] = "craft_at('%s')" % pd["station"]
		elif pd.has("look"): pd["text"] = pd["look"]
	var name := _prop_sprite_name(pd)
	var me: Dictionary = man.get(name, {})
	var size := Vector2i(1, 1)
	if me.has("size"): size = Vector2i(int(me["size"][0]), int(me["size"][1]))
	elif pd.has("size"): size = Vector2i(int(pd["size"][0]), int(pd["size"][1]))      # something without a picture of its own: part of a hull that can sail away
	var p := {"def": pd, "id": pd["id"], "node": null, "tiles": [], "size": size, "height": float(me.get("height", 1.0)), "tex": null, "rect": Rect2()}
	var x := int(pd["x"]); var y := int(pd["y"])
	var flat: bool = pd.get("flat", false)
	if me.has("anchor"):
		var tex := DB.tex("props/%s.png" % name)
		if tex == null:
			push_warning("prop texture missing: %s" % name)
		else:
			var k := float(me.get("s", 1))
			var tl := w2s(x + size.x * 0.5, y + size.y * 0.5) - Vector2(me["anchor"][0], me["anchor"][1])
			if pd.has("lift"): tl.y -= float(pd["lift"]) * 58.8       # an upper tier of a rock wall (scripts/systems/borders.gd)
			if Facing.base(String(pd.get("prop", ""))) != "" and not (pd.has("state_sprite") and pd.get("used", false)):
				# a cupboard stands against its wall, not in the middle of its tile with a gap behind it
				var push: Vector2 = Facing.push(Facing.base(String(pd["prop"])), name, x, y, man, _back_wall) if not Facing.is_seat(String(pd["prop"])) else seat_push(pd)
				tl += w2s(push.x, push.y)
			elif Facing.is_bench(String(pd.get("prop", ""))):
				var push := seat_push(pd, size)
				tl += w2s(push.x, push.y)
			var node := _make_sprite(tex, tl, x, y, size.x, size.y, flat, float(pd.get("zb", 0.0)), k, _sat_on(String(pd.get("prop", ""))), me)
			if pd.has("tint"): node.modulate = Color(pd["tint"])
			p["node"] = node
			p["tex"] = tex
			p["k"] = k
			p["rect"] = Rect2(tl, tex.get_size() / k)
	var solid: bool = pd.get("solid", not flat)
	for dy in size.y:
		for dx in size.x:
			var t := Vector2i(x + dx, y + dy)
			if not inside(t): continue
			p["tiles"].append(t)
			if _interactive(pd) or solid: prop_tile[t] = p
			if solid and not pd.has("door"):
				blocked[ti(t)] = 1
				if float(p["height"]) >= 1.9 and not pd.get("see_through", false): opaque[ti(t)] = 1
				elif float(p["height"]) >= 0.6: coverg[ti(t)] = 25 if float(p["height"]) < 1.2 else 40
	if pd.has("door"):
		prop_tile[Vector2i(x, y)] = p
		_door_state(p)
	if pd.has("light"):
		var L: Dictionary = pd["light"]
		_add_light(w2s(x + size.x * 0.5, y + size.y * 0.5) + Vector2(0, -float(L.get("z", 1.0)) * 58.8), Color(L.get("color", "#ffc070")), float(L.get("r", 5)), float(L.get("e", 1.0)), float(L.get("flicker", 0.0)), L.get("always", false), p)
	props[pd["id"]] = p
	if p["node"] != null: stream.cell(x, y)["props"].append(pd["id"])
	if pd.has("door"): _doors.append(p)
	if pd.has("hang"): _hung.append(p)

static func _sat_on(kind: String) -> bool:
	return DB.props.get(kind, {}).get("sat", false) or kind.begins_with("bench") or kind.begins_with("bed") and kind != "bedroll" or kind.begins_with("bunk") or kind == "wh_bollard"

func _make_sprite(tex: Texture2D, tl: Vector2, x: int, y: int, sw: int, sh: int, flat := false, zb := 0.0, k := 1.0, far := false, me := {}) -> CanvasItem:
	## Sprite whose image top-left is at `tl`. Big footprints are cut into vertical strips with their own
	## depth keys so that characters in front of either visible face are drawn over the object and others behind it.
	## far: sorted by the edge away from the camera, for what people sit and lie on: they are drawn over all of it.
	## me (manifest entry) may say it better: "edge" [x, y] = where the near faces really are, "base" = for every 24 px the
	## lowest row with something in it, for pictures of several things (tools/kit.py).
	if flat or (sw == 1 and sh == 1 and not me.has("base")):
		var s := Sprite2D.new()
		s.centered = false
		s.texture = tex
		s.position = w2s(x + sw * 0.5, y + sh * 0.5) + Vector2(0, zb)
		s.scale = Vector2(1.0 / k, 1.0 / k)
		s.offset = (tl - s.position) * k
		stream.put(s, x, y, Rect2(tl, tex.get_size() / k), flat)
		return s
	var g := Node2D.new()
	g.y_sort_enabled = true
	stream.put(g, x, y, Rect2(tl, tex.get_size() / k), false)
	var tw := int(tex.get_width() / k)      # logical size; k = texture pixels per logical pixel
	var th := int(tex.get_height() / k)
	var ex := x + float(me["edge"][0]) if me.has("edge") else float(x + sw)
	var ey := y + float(me["edge"][1]) if me.has("edge") else float(y + sh)
	var base: Array = me.get("base", [])
	var d0 := ex - ey
	var px := 0
	while px < tw:
		var wd := mini(24, tw - px)
		var d := (tl.x + px + wd * 0.5) / 48.0
		var key := 24.0 * ((2.0 * ex - d) if d >= d0 else (2.0 * ey + d)) - 3.0 + zb
		if px / 24 < base.size(): key = tl.y + float(base[px / 24]) - 3.0 + zb
		if far: key = minf(24.0 * ((2.0 * y + d) if d >= float(x - y) else (2.0 * x - d)), 24.0 * (x + y + (sw + sh) * 0.5) - 1.0) + zb
		var s := Sprite2D.new()
		s.centered = false
		s.texture = tex
		s.region_enabled = true
		s.region_rect = Rect2(px * k, 0, wd * k, th * k)
		s.position = Vector2(tl.x + px, key)
		s.scale = Vector2(1.0 / k, 1.0 / k)
		s.offset = Vector2(0, (tl.y - key) * k)
		g.add_child(s)
		px += wd
	return g

func _interactive(pd: Dictionary) -> bool:
	return pd.has("use") or pd.has("dialogue") or pd.has("container") or pd.has("door") or pd.has("to") or pd.has("text")

func _door_state(p: Dictionary) -> void:
	var pd: Dictionary = p["def"]
	var d: Dictionary = pd["door"]
	var t := Vector2i(int(pd["x"]), int(pd["y"]))
	var open: bool = d.get("open", false)
	var locked: bool = int(d.get("lock", 0)) > 0 or String(d.get("key", "")) != "" and not d.get("unlocked", false)
	if int(d.get("lock", 0)) == 0 and d.get("unlocked", false): locked = false
	blocked[ti(t)] = 1 if (not open and locked) else 0
	opaque[ti(t)] = 0 if open or d.get("type", "") == "grate" else 1          # one sees through bars
	_swap_tex(p, _prop_sprite_name(pd))
	if _astar.has_point(ti(t)): _astar.set_point_disabled(ti(t), blocked[ti(t)] == 1)

func _build_zones() -> void:
	var man: Dictionary = DB.manifests["roofs"]
	for zd in def.get("zones", []):
		if zd.has("if") and not G.eval(zd["if"]): continue      # (a house that is gone, a boat that has left)
		var z := {"def": zd, "rect": Rect2i(int(zd["x"]), int(zd["y"]), int(zd["w"]), int(zd["h"])), "roof": null}
		var rn := "%s_%dx%d" % [zd.get("roof", ""), int(zd["w"]), int(zd["h"])]
		if zd.has("roof") and man.has(rn):
			var tex := DB.tex("roofs/%s.png" % rn)
			var tl := w2s(int(zd["x"]), int(zd["y"])) - Vector2(man[rn]["anchor"][0], man[rn]["anchor"][1])
			z["roof"] = _make_sprite(tex, tl, int(zd["x"]), int(zd["y"]), int(zd["w"]), int(zd["h"]), false, 0.0, float(man[rn].get("s", 1)))
			# lamps stand below the eaves: point lights (above all the ones indoors) must not shine onto the roof from underneath
			z["roof"].light_mask = 0
			for ch in z["roof"].get_children(): ch.light_mask = 0
		zones.append(z)

func _build_astar() -> void:
	_astar.clear()
	_astar.reserve_space(w * h)
	for y in h:
		for x in w:
			_astar.add_point(y * w + x, hex_center(Vector2i(x, y)))
			if blocked[y * w + x] == 1: _astar.set_point_disabled(y * w + x, true)
	for y in h:
		for x in w:
			var hx := Vector2i(x, y)
			for n in neighbors(hx):
				if inside(n) and ti(n) > ti(hx): _astar.connect_points(ti(hx), ti(n))

func set_blocked(t: Vector2i, v: bool) -> void:
	blocked[ti(t)] = 1 if v else 0
	_astar.set_point_disabled(ti(t), v)

func _spawn_actors(saved: Dictionary, spawn: String) -> void:
	var sa: Dictionary = saved.get("actors", {})
	var i := 0
	for src in def.get("actors", []):
		i += 1
		var ad: Dictionary = src.duplicate(true)
		if not ad.has("id"): ad["id"] = "a%d" % i
		var aid: String = ad["id"]
		if G.companion(ad.get("tpl", "")) or G.companion(aid): continue
		if sa.has(aid):
			var st: Dictionary = sa[aid]
			if st.get("removed", false): continue
			# A38 fix: "if" was only asked on the first visit; somebody a quest sent away while the player was on another map
			# (Thal after the provost took him, Agathe after Vesna left) stood there for good. The dead stay where they fell.
			if ad.has("if") and int(st["c"].get("hp", 1)) > 0 and not G.eval(ad["if"]): continue
			_add_actor(st["c"], Vector2i(int(st["hex"][0]), int(st["hex"][1])), ad, int(st.get("face", 2)))
			continue
		if ad.has("if") and not G.eval(ad["if"]): continue
		if G.flag("gone_" + aid): continue
		var c: Dictionary = G.make_char(ad["tpl"])
		c["id"] = aid
		for k in ["team", "name", "dialogue", "ai", "barter"]:
			if ad.has(k): c[k] = ad[k]
		_add_actor(c, free_hex_near(Vector2i(int(ad["x"]), int(ad["y"]))), ad, int(ad.get("face", randi() % 8)))
	for aid in sa:
		if sa[aid].get("dyn", false) and not sa[aid].get("removed", false) and actor_by_id(aid) == null:      # (a guest who came home may stand in the map file as well)
			_add_actor(sa[aid]["c"], Vector2i(int(sa[aid]["hex"][0]), int(sa[aid]["hex"][1])), {"id": aid, "dyn": true}, int(sa[aid].get("face", 2)))
	# party
	var sp = def.get("spawns", {}).get(spawn, def.get("spawns", {}).get("default", [w / 2, h / 2]))
	if spawn == "_saved" and G.state.has("pos"): sp = G.state["pos"]
	var ph := free_hex_near(Vector2i(int(sp[0]), int(sp[1])))
	if spawn == "_saved": ph = _out_of_pocket(ph)
	player = _add_actor(G.player, ph, {"id": "player", "face": int(def.get("spawn_face", 2))}, int(def.get("spawn_face", 2)))
	_player_light = PointLight2D.new()
	_player_light.texture = _light_tex
	_player_light.color = Color(1.0, 0.82, 0.58)
	_player_light.texture_scale = 2.6
	_player_light.scale = Vector2(1, 0.62)
	_player_light.position = Vector2(0, -40)
	_player_light.set_meta("keep", true)              # Actor.rebuild() leaves it alone
	player.add_child(_player_light)
	player.step_done.connect(_on_player_step)
	player.footfall.connect(_on_player_footfall)
	player.arrived.connect(_on_player_arrived)
	if G.player.get("statuses", {}).has("sneaking"): player.sneaking = true; player.modulate.a = 0.6    # sneaking survives map changes and loading
	for c in G.state["companions"]:
		if int(c.get("hp", 1)) <= 0 and c.get("perma_dead", false): continue
		_add_actor(c, free_hex_near(ph, 1), {"id": c["id"]}, 2)

func _add_actor(c: Dictionary, hx: Vector2i, placement: Dictionary, face := 2) -> Actor:
	var a := Actor.new()
	placement["face"] = face
	a.setup(self, c, hx, placement)
	a.rotation = -lean
	_ysort.add_child(a)
	actors.append(a)
	if not a.dead: occ[hx] = a
	a.hostile_now = G.hostile_to_player(c.get("team", "neutral")) and not c.get("surrendered", false) and not c.get("prey", false)
	if placement.get("hostile", false): a.hostile_now = true
	if c.has("light"):
		var L: Dictionary = c["light"]
		var pl := PointLight2D.new()
		pl.texture = _light_tex; pl.color = Color(L.get("color", "#80ff80")); pl.texture_scale = float(L.get("r", 2)) * 0.75; pl.energy = float(L.get("e", 0.8))
		pl.scale = Vector2(1, 0.62); pl.position = Vector2(0, -30)
		a.add_child(pl)
	return a

func free_hex_near(hx: Vector2i, min_d := 0) -> Vector2i:
	if min_d == 0 and not is_blocked(hx) and not occ.has(hx): return hx
	var seen := {hx: true}
	var q: Array = [hx]
	while q.size() > 0:
		var cur: Vector2i = q.pop_front()
		for n in neighbors(cur):
			if seen.has(n) or not inside(n): continue
			seen[n] = true
			if not is_blocked(n):
				if not occ.has(n): return n
				q.append(n)
			elif seen.size() < 40: q.append(n)
		if seen.size() > 600: break
	return hx

const POCKET := 420                     # (behind the fallen bridge of Kreuzweg there are 131)
func _pocket(from: Vector2i) -> Dictionary:
	## The tiles one can walk to from here, when they are few and lead nowhere: no door, no exit, no spawn, nothing to go through.
	## Empty when this is a part of the map proper.
	var ways := {}
	for s in def.get("spawns", {}).values(): ways[Vector2i(int(s[0]), int(s[1]))] = true
	var seen := {from: true}
	var q: Array = [from]
	while q.size() > 0:
		var cur: Vector2i = q.pop_back()
		if ways.has(cur): return {}
		for e in def.get("exits", []):
			if Rect2i(int(e["x"]), int(e["y"]), int(e.get("w", 1)), int(e.get("h", 1))).has_point(cur): return {}
		for n in neighbors(cur):
			var p = prop_tile.get(n)
			if p != null and (p["def"].has("door") or p["def"].has("to") or str(p["def"].get("use", "")).contains("goto_map")): return {}
		for i in _astar.get_point_connections(ti(cur)):
			var t := Vector2i(int(i) % w, int(i) / w)
			if seen.has(t) or is_blocked(t): continue
			seen[t] = true
			if seen.size() > POCKET: return {}
			q.append(t)
	return seen

func _out_of_pocket(hx: Vector2i) -> Vector2i:
	## A saved game from before a place was rebuilt: where one stood there may now be a gap behind a row of beds. The nearest
	## free tile that belongs to the rest of the map takes its place.
	var shut := {} if is_blocked(hx) else _pocket(hx)      # blocked: a house stands there now, and free_hex_near found nothing close by
	if shut.is_empty() and not is_blocked(hx): return hx
	var seen := {hx: true}
	var q: Array = [hx]
	var k := 0
	while k < q.size() and k < 4000:
		var cur: Vector2i = q[k]
		k += 1
		if not is_blocked(cur) and not shut.has(cur) and not occ.has(cur):
			var more := _pocket(cur)
			if more.is_empty(): return cur
			shut.merge(more)
		for n in neighbors(cur):
			if inside(n) and not seen.has(n):
				seen[n] = true
				q.append(n)
	return hx

func move_actor(a: Actor, hx: Vector2i) -> void:
	if occ.get(a.hex) == a: occ.erase(a.hex)
	a.hex = hx
	if not a.dead: occ[hx] = a
	var p = prop_tile.get(hx)
	if p != null and p["def"].has("door") and not p["def"]["door"].get("open", false):
		p["def"]["door"]["open"] = true
		_door_state(p)
		Audio.sfx("door_" + ("metal" if p["def"]["door"].get("type", "wood") != "wood" else "wood"))

func actor_by_id(aid: String):
	for a in actors:
		if a.id == aid: return a
	return null

func actor_alive(aid: String) -> bool:
	var a = actor_by_id(aid)
	if a == null: return not G.flag("dead_" + aid)
	return not a.dead

# ---------------------------------------------------------------- persistence
func store_state() -> void:
	var st: Dictionary = G.state["maps"].get(id, {})
	st["visited"] = true
	var sa := {}
	for a in actors:
		if a == player or a.c.get("companion", false): continue
		if a.def.get("guest", false): continue      # a travelling trader and the guards: kept by the caravan, not by this map (ext/caravans.gd)
		sa[a.id] = {"c": a.c, "hex": [a.hex.x, a.hex.y], "face": a.facing, "dyn": a.def.get("dyn", false)}
	for aid in st.get("actors", {}):
		if st["actors"][aid].get("removed", false): sa[aid] = st["actors"][aid]
	st["actors"] = sa
	var sp: Dictionary = st.get("props", {})
	for pid in props:
		var pd: Dictionary = props[pid]["def"]
		var e := {}
		if pd.has("door"): e["door"] = pd["door"]
		if pd.has("container"): e["container"] = pd["container"]
		for k in ["used", "lock", "state"]:
			if pd.has(k): e[k] = pd[k]
		if pd.get("dyn", false): e = pd
		if not e.is_empty(): sp[pid] = e
	st["props"] = sp
	if seen_tiles.size() == w * h and w * h > 0: st["seen"] = Marshalls.raw_to_base64(seen_tiles.compress(FileAccess.COMPRESSION_DEFLATE))
	for x in ext.values():
		if x.has_method("store"): x.store(st)
	G.state["maps"][id] = st
	G.state["pos"] = [player.hex.x, player.hex.y]
	G.state["weather"] = weather

# ---------------------------------------------------------------- pathing and sight
func find_path(from: Vector2i, to: Vector2i, a: Actor = null, near := 0) -> Array:
	## Path of hexes (without the start). near > 0: stop within that distance of `to`.
	if ext.has("pathing"): return ext["pathing"].find_path(from, to, a, near)      # A14: terrain weights, one search for all targets, friends make way
	if not inside(to) or not inside(from): return []
	var disabled: Array = []
	for o in actors:
		if o == a or o.dead: continue
		if o.hex != to and not _astar.is_point_disabled(ti(o.hex)):
			_astar.set_point_disabled(ti(o.hex), true); disabled.append(ti(o.hex))
	var best: Array = []
	var targets: Array = [to]
	if near > 0 or is_blocked(to) or (occ.has(to) and occ[to] != a):
		targets = []
		var ring: Array = [to]
		var seen := {to: true}
		for d in maxi(near, 1):
			var nxt: Array = []
			for r in ring:
				for n in neighbors(r):
					if seen.has(n): continue
					seen[n] = true; nxt.append(n)
					if not is_blocked(n) and (not occ.has(n) or occ[n] == a): targets.append(n)
			ring = nxt
		if targets.has(from):
			for i in disabled: _astar.set_point_disabled(i, false)
			return []
	for t in targets:
		if _astar.is_point_disabled(ti(t)): continue
		var ids := _astar.get_id_path(ti(from), ti(t))
		if ids.size() > 0 and (best.is_empty() or ids.size() < best.size()): best = Array(ids)
	for i in disabled: _astar.set_point_disabled(i, false)
	var out: Array = []
	for k in range(1, best.size()): out.append(Vector2i(int(best[k]) % w, int(best[k]) / w))
	return out

func los(a: Vector2i, b: Vector2i) -> bool:
	var pa := hex_center(a)
	var pb := hex_center(b)
	var n := int(pa.distance_to(pb) * 3.0) + 1
	for i in range(1, n):
		var p := pa.lerp(pb, float(i) / n)
		var t := Vector2i(int(floor(p.x)), int(floor(p.y)))
		if t == a or t == b: continue
		if is_opaque(t): return false
	return true

func cover_between(from: Vector2i, target: Vector2i) -> int:
	var pa := hex_center(target)
	var pb := hex_center(from)
	var d := pa.distance_to(pb)
	if d < 1.6: return 0
	var best := 0
	for i in range(1, 6):
		var p := pa.lerp(pb, minf(1.0, (i * 0.35) / d))
		var t := Vector2i(int(floor(p.x)), int(floor(p.y)))
		if t == target or not inside(t): continue
		best = maxi(best, int(coverg[ti(t)]))
	return best

func lamp_shines() -> bool:
	## A flashlight burns in the dark (ext/flashlight.gd): the party sees what it shows and is seen from far away.
	return ext.has("flashlight") and ext["flashlight"].shines()

func dark_for(att, tgt) -> int:
	## The darkness that counts for an attack: none on what a burning flashlight shows, none on whoever carries it.
	return ext["flashlight"].dark_for(att, tgt) if ext.has("flashlight") else darkness()

func sight_k(a) -> float:
	## Factor on how far `a` sees the party: less in the dark, more when the party carries a light through it.
	var k: float = ext["sky"].sight_k() if ext.has("sky") else 1.0
	if ext.has("flashlight"): return ext["flashlight"].sight_k(a) * k
	return k * (0.75 if darkness() > 12 and not Rules.has_flag(a.c, "night_vision") else 1.0)

func weather_sight() -> float:
	## Factor on how far people see each other in this weather (1 under a roof).
	return ext["sky"].sight_k() if ext.has("sky") else 1.0

func haze(from: Vector2i, to: Vector2i) -> int:
	## Points a shot loses to fog, rain or sand between the two.
	return ext["sky"].haze(from, to) if ext.has("sky") else 0

func darkness() -> int:
	if def.get("outdoor", true): return int((1.0 - daylight()) * 25.0)
	var d = def.get("dark", 15)
	if d is bool: return 14 if d else 0              # generated levels only say that they are dark
	return int(d)

func daylight() -> float:
	var hr := float(int(G.state["time"]) % 1440) / 60.0
	if hr < 5.0 or hr >= 21.5: return 0.0
	if hr < 7.5: return (hr - 5.0) / 2.5
	if hr > 19.0: return (21.5 - hr) / 2.5
	return 1.0

# ---------------------------------------------------------------- lights, ambience, weather
func _add_light(pos: Vector2, color: Color, radius: float, energy: float, flicker: float, always: bool, owner_prop = null) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _light_tex
	l.color = color
	l.texture_scale = radius * 0.75
	l.scale = Vector2(1, 0.62)
	l.position = pos
	l.energy = energy
	l.blend_mode = Light2D.BLEND_MODE_ADD
	add_child(l)
	lights.append({"node": l, "energy": energy, "flicker": flicker, "always": always, "prop": owner_prop, "seed": randf() * 100.0})
	return l

func flash_light(pos: Vector2, color: Color, dur: float) -> void:
	var l := PointLight2D.new()
	l.texture = _light_tex; l.color = color; l.texture_scale = 3.0; l.scale = Vector2(1, 0.62); l.position = pos; l.energy = 1.6
	add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "energy", 0.0, dur)
	tw.tween_callback(l.queue_free)

func _update_ambient(instant := false) -> void:
	var col: Color
	var nf := 1.0
	if def.get("outdoor", true):
		var dl := daylight()
		var hr := float(int(G.state["time"]) % 1440) / 60.0
		var night := Color(0.2, 0.235, 0.36)
		var day := Color(0.93, 0.9, 0.84)
		var warm := Color(0.95, 0.66, 0.5)
		col = night.lerp(day, dl)
		if dl > 0.02 and dl < 0.98: col = col.lerp(warm, sin(dl * PI) * 0.45)
		if ext.has("sky"): col = col * ext["sky"].tint * ext["sky"].glare(dl)
		var noon := smoothstep(8.0, 11.0, hr) * (1.0 - smoothstep(15.0, 18.5, hr))      # around noon it is bright enough to see far, also under clouds
		col *= clampf(1.12 / maxf(0.1, col.get_luminance()), 1.0, 1.0 + 0.38 * noon)
		nf = clampf(1.0 - dl * 0.9, 0.1, 1.0)
		nf = maxf(nf, float(DB.weather(weather).get("lamps", 0.0)))
	else:
		var am = def.get("ambient", [0.3, 0.32, 0.34])
		col = Color(am[0], am[1], am[2])
		if ext.has("halls"): col = ext["halls"].shade(col)
	if ext.has("ambient") and def.get("outdoor", true): col = ext["ambient"].grade(col)      # A15: tint and haze of the biome (data/biomes.json)
	amb_col = col
	_modulate.color = col
	var by_day := 0.45 if not (ext.has("sky") and ext["sky"].cold) else 0.28      # what a fire adds to the light of the day; snow is bright already
	for L in lights:
		L["base"] = float(L["energy"]) * (1.0 if not def.get("outdoor", true) else (maxf(nf, by_day) if L["always"] else nf))
		L["node"].energy = L["base"]
	if _player_light:
		_player_light.energy = 0.0 if (def.get("outdoor", true) and daylight() > 0.4) else (0.5 if def.get("outdoor", true) else 0.8)
		if Rules.has_flag(G.player, "night_vision"): _player_light.color = Color(0.6, 1.0, 0.75)

func set_weather(kind: String, smooth := false) -> void:
	## Changes the weather, at once or (smooth) over a few seconds. The map may make something else of it: see Sky.kind_for().
	weather = ext["sky"].kind_for(kind) if ext.has("sky") else kind
	G.state["weather"] = weather
	_apply_weather(smooth)
	_water_weather()
	_update_ambient()

func _apply_weather(smooth := false) -> void:
	if ext.has("sky"): ext["sky"].show_weather(weather, smooth)

func _on_time(minutes: int) -> void:
	_update_ambient()
	if not def.get("outdoor", true): return
	ext["sky"].pass_minutes(minutes)
	_weather_t += minutes
	if _weather_t > 150:
		_weather_t = 0
		var table: Array = def.get("weather", ["overcast", "overcast", "clear", "ash", "fog", "rain", "ash"])
		var nw: String = table[randi() % table.size()]
		if nw != weather: set_weather(nw, true)
	if weather == "radstorm" and minutes > 0 and not in_zone_indoor():
		# A38 fix: a storm lasts one weather period (150 minutes). One long step (a script's add_time(10), a night at an
		# inn) was charged at storm rate for all of it: 1200 rads in a single line, dead at the gate of Aschendom.
		G.rads(mini(minutes, 150) * 2)

func in_zone_indoor() -> bool:
	return _zone_in != null and _zone_in["def"].get("indoor", true)

# ---------------------------------------------------------------- cutaway / roofs
var _room := PackedInt32Array()            # maps that are all indoors: the room each floor tile belongs to (doors part them), -1 = none
var _behind := {}                          # wall tile -> the rooms it covers when it stands at full height
var _mine := -1                            # the room the player is in
var _hung: Array = []                      # props that hang on a wall ("hang": "n" | "w"): gone while the wall behind them is cut down

func _find_rooms() -> void:
	_room.resize(w * h); _room.fill(-1)
	var door_at := {}
	for p in _doors: door_at[Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))] = true
	var n := 0
	for i in w * h:
		if _room[i] != -1 or floor_type[i] == "": continue
		var t0 := Vector2i(i % w, i / w)
		if walls.has(t0) or door_at.has(t0): continue
		var todo: Array[Vector2i] = [t0]
		_room[i] = n
		while not todo.is_empty():
			var t: Vector2i = todo.pop_back()
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := t + o
				if not inside(q) or _room[ti(q)] != -1 or floor_type[ti(q)] == "" or walls.has(q) or door_at.has(q): continue
				_room[ti(q)] = n
				todo.append(q)
		n += 1

func _in_the_way(t: Vector2i) -> bool:
	## Does this wall, at full height, cover floor one wants to see? The back wall of the player's own room never does, nor does one with nothing behind it.
	var b = _behind.get(t)
	if b == null:
		b = []
		for k in 4:
			for o: Vector2i in [Vector2i(-k, -k - 1), Vector2i(-k - 1, -k), Vector2i(-k - 1, -k - 1)]:
				var q := t + o
				if inside(q) and _room[ti(q)] >= 0 and not b.has(_room[ti(q)]): b.append(_room[ti(q)])
		_behind[t] = b
	if b.is_empty(): return false
	if _mine < 0 or b.has(_mine): return true
	for o: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 2), Vector2i(2, 0)]:
		if inside(t + o) and _room[ti(t + o)] == _mine: return false
	return true

func _hangs() -> void:
	for p in _hung:
		if p["node"] == null or not is_instance_valid(p["node"]): continue
		var n := 0
		var low := 0
		var along_x: bool = String(p["def"]["hang"]) == "n"
		for i in (p["size"] as Vector2i).x if along_x else (p["size"] as Vector2i).y:
			var wd = walls.get(Vector2i(int(p["def"]["x"]) + i, int(p["def"]["y"]) - 1) if along_x else Vector2i(int(p["def"]["x"]) - 1, int(p["def"]["y"]) + i))
			n += 1
			if wd == null or wd["low_on"]: low += 1
		p["node"].modulate.a = 0.0 if low * 2 > n else 1.0

func _update_cutaway() -> void:
	if player == null: return
	var pt := player.hex
	var zin = null
	for z in zones:
		if (z["rect"] as Rect2i).has_point(pt): zin = z
	if zin == null:                           # "peek": [x, y, w, h], a place outside from which one looks in, such as the yard before a counter
		for z in zones:
			if z["def"].has("peek") and Rect2i(int(z["def"]["peek"][0]), int(z["def"]["peek"][1]), int(z["def"]["peek"][2]), int(z["def"]["peek"][3])).has_point(pt): zin = z
	if zin != _zone_in:
		if _zone_in != null and _zone_in["roof"]: _fade(_zone_in["roof"], 1.0)
		_zone_in = zin
		if zin != null:
			if zin["roof"]: _fade(zin["roof"], 0.0)
			var zd: Dictionary = zin["def"]
			if zd.has("enter") and not (zd.get("once", true) and G.flag("zone_%s_%s" % [id, zd.get("id", "")])):
				G.set_flag("zone_%s_%s" % [id, zd.get("id", "")])
				G.run(zd["enter"])
	var all_cut: bool = def.get("cutaway", "zone") == "all"
	var reach := int(def.get("cut_reach", 11))                 # halls so large that one sees their far wall need more
	var ps := pt.x + pt.y
	var man: Dictionary = DB.manifests["walls"]
	if all_cut:
		if _room.is_empty(): _find_rooms()
		if inside(pt) and _room[ti(pt)] >= 0: _mine = _room[ti(pt)]
	var changed := false
	var edge := {}                            # walls beside one that changed
	var near := {}                            # walls that may have to change: those down now, and those of the room or around the player
	for t in _low_walls: near[t] = true
	var zr := Rect2i()
	if all_cut: zr = Rect2i(pt.x - reach, pt.y - reach, reach * 2 + 1, reach * 2 + 1)
	elif zin != null: zr = zin["rect"]
	for y in range(zr.position.y, zr.end.y):
		for x in range(zr.position.x, zr.end.x):
			var t := Vector2i(x, y)
			if walls.has(t): near[t] = true
	for t in near:
		var wd = walls.get(t)
		if wd == null: continue
		var low := false
		if all_cut:
			low = (t.x + t.y) > ps and absi(t.x - pt.x) <= reach and absi(t.y - pt.y) <= reach and _in_the_way(t)
		elif zin != null and (zin["rect"] as Rect2i).has_point(t):
			low = (t.x + t.y) > ps
		if low != wd["low_on"]:
			wd["low_on"] = low
			changed = true
			if low: _low_walls[t] = true
			else: _low_walls.erase(t)
			var nm: String = wd["low"] if low else wd["full"]
			_set_spr(wd["s"], "walls", nm)
			if not _wall_caps.is_empty():
				for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]: _cap_low(t + o)
				for o in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]: edge[t + o] = true
	for t in edge: _trim(t)
	if changed and not _hung.is_empty(): _hangs()
	for p in _doors:
		if p["node"] and is_instance_valid(p["node"]):
			var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
			var cut := false
			if all_cut: cut = (t.x + t.y) > ps and absi(t.x - pt.x) <= reach and absi(t.y - pt.y) <= reach
			elif zin != null and (zin["rect"] as Rect2i).has_point(t): cut = (t.x + t.y) > ps
			p["node"].modulate.a = 0.35 if cut else 1.0

func _fade(n: CanvasItem, a: float) -> void:
	var tw := n.create_tween()
	tw.tween_property(n, "modulate:a", a, 0.35)

# ---------------------------------------------------------------- per-frame
func _process(dt: float) -> void:
	if player == null: return
	if not cam_free:
		cam.position = ext["pathing"].cam_target(dt) if ext.has("pathing") else player.position + Vector2(0, -40)      # A14: look-ahead, follows whoever acts in a fight
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - dt * 14.0)
		cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	var t := Time.get_ticks_msec() / 1000.0
	for L in lights:
		if float(L["flicker"]) > 0.0:
			L["node"].energy = float(L.get("base", L["energy"])) * (1.0 - float(L["flicker"]) * (0.5 + 0.5 * sin(t * 9.0 + float(L["seed"])) * sin(t * 23.0 + float(L["seed"]) * 2.0)))
	_a39_lights(dt)      # A39
	if paused: return
	if not in_combat:
		_clock += dt
		if _clock >= 1.0:
			_clock -= 1.0
			G.pass_time(1)
		_ai_clock += dt
		if _ai_clock >= 0.3:
			_ai_clock = 0.0
			_explore_ai()
	_overlay.queue_redraw()

var _a39_lt := 0.0
var _a39_simple := false
var _a39_part := -1
func _a39_lights(dt: float) -> void:
	## A39 (docs/PERFORMANCE.md): every light on screen is worked out for every pixel it could reach, so lights are the
	## most expensive part of a frame on a weak graphics card. A light without energy is switched off (no change to
	## the picture). Setting "lights" 0 (SIMPLE): lamps that barely show by day are off, and only the eight lights
	## that matter most around the camera are on.
	if _player_light != null: _player_light.visible = _player_light.energy > 0.001
	if G.perf_level("particles") != _a39_part:
		if _a39_part >= 0: _apply_weather()      # the setting changed while the map is open
		_a39_part = G.perf_level("particles")
	if G.perf_level("lights") > 0:
		if _a39_simple:
			_a39_simple = false
			for L in lights: L["node"].visible = true
		return
	_a39_lt -= dt
	if _a39_simple and _a39_lt > 0.0: return
	_a39_lt = 0.25
	_a39_simple = true
	var near: Array = []
	for L in lights:
		var n: PointLight2D = L["node"]
		if float(L.get("base", L["energy"])) < 0.2: n.visible = false
		else: near.append([n.position.distance_to(cam.position) / maxf(n.texture_scale, 0.1), near.size(), n])
	near.sort()
	for i in near.size(): near[i][2].visible = i < 8

const FAR := 64                           # tiles from the player beyond which people do not wander and enemies do not look around
func _explore_ai() -> void:
	_ambient_bark()                          # A27
	var party_hexes: Array = []
	for a in actors:
		if a.c.get("team", "") == "player" and not a.dead: party_hexes.append(a.hex)
	for a in actors:
		if a.dead or a == player: continue
		if absi(a.hex.x - player.hex.x) + absi(a.hex.y - player.hex.y) > FAR and not a.c.get("companion", false): continue      # too far to matter: they stand and wait
		if a.c.get("companion", false):
			if ext.has("companions"): ext["companions"].follow(a)      # A24: following, waiting, making way
			elif hex_dist(a.hex, player.hex) > 3 and not a.moving:
				a.speed = 5.2
				a.walk(find_path(a.hex, player.hex, a, 2))
			continue
		if a.hostile_now and not a.c.get("asleep", false) and not a.c.get("inside", false):
			if String(a.c.get("ai_state", "")) == "flee" and float(a.c.get("hp", 0)) <= Rules.max_hp(a.c) * 0.5:
				# a wounded runaway does not come back to pick a fight (a fight that would end at once, again and again,
				# and stop the player at every step): it keeps away. Attacking it starts a fight as always.
				if not a.moving and hex_dist(a.hex, player.hex) <= 10: _run_from(a, player.hex)
				continue
			if a.has_meta("standoff"):             # left over from a fight nobody could fight: wait for a way or a line of fire
				var n := int(a.get_meta("standoff")) + 1
				a.set_meta("standoff", n)
				if n % 5 != 0 or not combat.standoff_over(a): continue
				a.remove_meta("standoff")
			if a.has_meta("wl_hold"): continue     # A40: wolves stalk and circle before they come in (ext/wildlife.gd starts their fight)
			if ext.has("pathing"):                 # A14: sight, hearing by floor noise and the detection meter live in ext/pathing.gd
				if ext["pathing"].detect(a, party_hexes): return
				continue
			var rng := float(Rules.sight(a.c)) * sight_k(a)
			if player.sneaking: rng *= clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.15, 1.0)
			for ph in party_hexes:
				if hex_dist(a.hex, ph) <= int(rng) and los(a.hex, ph):
					a.aware = true
					combat.start(a)
					return
			continue
		# idle life
		a.wander_t -= 0.3
		if a.wander_t <= 0.0 and not a.moving:
			a.wander_t = randf_range(3.0, 9.0)
			var r := int(a.def.get("wander", 0))
			if r > 0:
				var tgt: Vector2i = a.home + Vector2i(randi_range(-r, r), randi_range(-r, r))
				if inside(tgt) and not is_blocked(tgt) and not occ.has(tgt):
					a.speed = a.stroll()
					var p := find_path(a.hex, tgt, a)
					if p.size() <= r * 3: a.walk(p)

func _on_player_step() -> void:
	_update_cutaway()
	mark_seen()
	_check_triggers()

func _on_player_footfall() -> void:
	## A foot of the player comes down (Actor.footfall, in time with the walk cycle): the step sound of the floor under it.
	if player == null: return
	var ft: String = floor_type[ti(player.hex)] if inside(player.hex) else "dirt"
	var px = ext.get("pathing")
	var gait := 0 if player.sneaking else (1 if (px != null and px.walking()) else 2)
	var td = ext.get("tide")
	if td != null and td.on_boards(player.hex):
		Audio.step("wood", gait)
		return
	Audio.step(px.step_sound(ft) if px != null else STEP.get(ft, "dirt"), gait)      # A14: step sound from data/floors.json

func _check_triggers() -> void:
	if player == null: return
	var t := player.hex
	for e in def.get("exits", []):
		if Rect2i(int(e["x"]), int(e["y"]), int(e.get("w", 1)), int(e.get("h", 1))).has_point(t):
			if in_combat:
				continue
			if e.has("if") and not G.eval(e["if"]):
				if e.has("else"): G.say(e["else"])
				continue
			player.stop()
			var to: String = e.get("to", "world")
			if to == "world": G.request.emit("worldmap", null)
			else:
				var parts := to.split(":")
				G.request.emit("map", {"map": parts[1] if parts.size() > 1 else to, "spawn": parts[2] if parts.size() > 2 else "default"})
			return
	var done: Dictionary = G.state["maps"][id].get("triggers", {})
	for tr in def.get("triggers", []):
		var tid: String = tr.get("id", "")
		if tr.get("once", true) and done.has(tid): continue
		if not Rect2i(int(tr["x"]), int(tr["y"]), int(tr.get("w", 1)), int(tr.get("h", 1))).has_point(t): continue
		if tr.has("if") and not G.eval(tr["if"]): continue
		done[tid] = true
		G.state["maps"][id]["triggers"] = done
		if tr.get("stop", true): player.stop()
		G.run(tr.get("do"))

func _on_player_arrived() -> void:
	if _pending.is_valid():
		var cb := _pending
		_pending = Callable()
		if hex_dist(player.hex, _pending_target) <= _pending_range: cb.call()

func _center_cam(instant := false) -> void:
	if player == null: return
	cam.position = player.position + Vector2(0, -40)
	if instant: cam.reset_smoothing()

# ---------------------------------------------------------------- input
func mouse_world() -> Vector2:
	return get_global_mouse_position()

func _unhandled_input(ev: InputEvent) -> void:
	if paused or player == null: return
	if ev is InputEventMouseMotion:
		if ev.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			cam_free = true
			cam.position -= (ev.relative / cam.zoom).rotated(-lean)
		_update_hover()
	elif ev is InputEventMouseButton and not ev.pressed:
		if ev.button_index == MOUSE_BUTTON_RIGHT and ext.has("freemove") and ext["freemove"].aim_release():
			_update_hover()                        # the weapon was up for a moment only: that was a look
			_examine()
	elif ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP: cam.zoom = (cam.zoom * 1.1).clamp(Vector2(0.6, 0.6), Vector2(1.8, 1.8))
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam.zoom = (cam.zoom / 1.1).clamp(Vector2(0.6, 0.6), Vector2(1.8, 1.8))
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			_update_hover()
			if ext.has("freemove") and ext["freemove"].aiming: ext["freemove"].fire()      # weapon up: attack what is under the cursor
			else: _click()
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			_update_hover()
			if not (ext.has("freemove") and ext["freemove"].aim_press()): _examine()      # with a gun or something to throw in the hand the button aims while held

func _update_hover() -> void:
	var mp := mouse_world()
	var ha: Actor = null
	var best := -1e9
	for a in actors:
		if a == player or not a.visible: continue
		if a.screen_rect().has_point(mp) and a.position.y > best and not (a.dead and a.c.get("inv", []).is_empty() and a.c.get("eq", {}).is_empty()):
			best = a.position.y; ha = a
	var hp = null
	if ha == null:
		var bestp := -1e9
		for pid in stream.near_props():
			var p = props.get(pid)
			if p == null or p["node"] == null or not _interactive(p["def"]): continue
			var r: Rect2 = p["rect"]
			if r.has_point(mp) and r.end.y > bestp:
				if _alpha_at(p["tex"], (mp - r.position) * float(p.get("k", 1.0))):
					bestp = r.end.y; hp = p
	if ha != hover_actor:
		if hover_actor: hover_actor.set_highlight(false); hover_actor.refresh_bar()
		hover_actor = ha
		if ha: ha.set_highlight(true, Color(1, 0.4, 0.3) if ha.hostile_now else Color(1, 1, 0.8)); ha.refresh_bar()
	if hp != hover_prop:
		if hover_prop != null and is_instance_valid(hover_prop["node"]): hover_prop["node"].modulate = Color(1, 1, 1, hover_prop["node"].modulate.a)
		hover_prop = hp
		if hp != null: hp["node"].modulate = Color(1.35, 1.35, 1.2, hp["node"].modulate.a)
	hover_hex = hex_at(s2w(mp))
	_path_preview = []
	if in_combat and combat.player_turn and not combat.busy and ha == null and hp == null and inside(hover_hex) and not is_blocked(hover_hex):
		_path_preview = find_path(player.hex, hover_hex, player)

var _alpha_cache := {}
func _alpha_at(tex: Texture2D, p: Vector2) -> bool:
	var img: Image = _alpha_cache.get(tex)
	if img == null:
		img = tex.get_image()
		if img == null: return true
		if img.is_compressed(): img.decompress()
		_alpha_cache[tex] = img
	if p.x < 0 or p.y < 0 or p.x >= img.get_width() or p.y >= img.get_height(): return false
	return img.get_pixel(int(p.x), int(p.y)).a > 0.2

func hover_info() -> Dictionary:
	if hover_actor != null:
		var a := hover_actor
		var info := {"name": a.c.get("name", "?"), "kind": "actor", "hostile": a.hostile_now, "dead": a.dead}
		if a.c.get("prey", false) and not a.dead and not in_combat: info["name"] = "%s   (game: click to shoot)" % info["name"]
		if in_combat and a.hostile_now and not a.dead:
			var d := hex_dist(player.hex, a.hex)
			var wpn := Rules.weapon(G.player)
			info["chance"] = (combat.chance(player, a, combat.aim_part) if combat.has_method("chance") else Rules.hit_chance(G.player, a.c, d, combat.aim_part, {"cover": cover_between(player.hex, a.hex), "dark": darkness()})) if (d <= int(wpn["range"]) and los(player.hex, a.hex)) else 0
			info["hp"] = "%d/%d" % [int(a.c["hp"]), Rules.max_hp(a.c)]
		return info
	if hover_prop != null:
		return {"name": hover_prop["def"].get("name", String(hover_prop["def"].get("prop", "door")).replace("_", " ").capitalize()), "kind": "prop"}
	if ext.has("small") and ext["small"].hover != null: return ext["small"].hover_info()
	if ext.has("pathing"): return ext["pathing"].hover_info()      # A14: move cost in a fight, floor noise while sneaking
	return {}

func _examine() -> void:
	if hover_actor != null:
		var a := hover_actor
		var hpf := float(a.c.get("hp", 0)) / float(Rules.max_hp(a.c))
		var cond := "dead" if a.dead else ("unhurt" if hpf > 0.95 else ("wounded" if hpf > 0.5 else ("badly wounded" if hpf > 0.2 else "almost dead")))
		G.say("You see %s. %s (%s)" % [a.c.get("name", "someone"), DB.actors.get(a.c.get("tpl", ""), {}).get("desc", ""), cond])
	elif hover_prop != null:
		var pd: Dictionary = hover_prop["def"]
		G.say(pd.get("desc", "You see %s." % String(pd.get("name", pd.get("prop", "a door"))).replace("_", " ")))
	elif inside(hover_hex):
		var p = prop_tile.get(hover_hex)
		if p != null: G.say(p["def"].get("desc", "You see %s." % String(p["def"].get("name", p["def"].get("prop", "something"))).replace("_", " ")))

func _click() -> void:
	cam_free = false
	if in_combat:
		if not combat.player_turn or combat.busy: return
		if hover_actor != null and not hover_actor.dead and (hover_actor.hostile_now or attack_mode or hover_actor.c.get("prey", false)):
			combat.player_attack(hover_actor)
		elif hover_actor != null and hover_actor.dead:
			if hex_dist(player.hex, hover_actor.hex) <= 1: _loot_actor(hover_actor)
		elif hover_prop != null:
			if _prop_dist(hover_prop) <= 1 and combat.spend(player, 2): interact(hover_prop)
		elif inside(hover_hex) and not is_blocked(hover_hex):
			combat.player_move(hover_hex)
		return
	if hover_actor == null and hover_prop == null and ext.has("small") and ext["small"].click(): return      # a dog, a cat, a hen: stroke it
	if ext.has("pathing") and ext["pathing"].click(): return      # A14: walk to a person or a thing and use it (retries), ground clicks, gait
	if hover_actor != null:
		var a := hover_actor
		if a.dead:
			_go(a.hex, 1, func(): _loot_actor(a))
		elif a.hostile_now or attack_mode or a.c.get("prey", false):      # game (deer) is hunted with a plain click
			if a.c.get("prey", false) and not a.hostile_now and not attack_mode:
				var why: String = combat.can_attack(player, a)
				if why != "":
					G.say("%s Get closer to the %s, and do it quietly." % [why, String(a.c.get("name", "animal")).to_lower()], "bad")
					return
			attack_mode = false
			combat.start(null, true)
			combat.player_attack(a)
		else:
			_go(a.hex, 2, func(): talk(a))
	elif hover_prop != null:
		var p: Dictionary = hover_prop
		var tgt: Vector2i = p["tiles"][0] if p["tiles"].size() > 0 else Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
		var best := tgt
		var bd := 999
		for t in p["tiles"]:
			var d := hex_dist(player.hex, t)
			if d < bd: bd = d; best = t
		_go(best, 1, func(): interact(p))
	elif inside(hover_hex) and not is_blocked(hover_hex):
		_pending = Callable()
		player.speed = 4.6
		var path := find_path(player.hex, hover_hex, player)
		player.walk(path)
		_click_marker(hover_hex)

func _prop_dist(p: Dictionary) -> int:
	var bd := 999
	for t in p["tiles"]: bd = mini(bd, hex_dist(player.hex, t))
	return bd

func _go(target: Vector2i, rng: int, cb: Callable) -> void:
	if hex_dist(player.hex, target) <= rng and (rng <= 1 or los(player.hex, target)):
		player.stop()
		player.face_hex(target)
		cb.call()
		return
	_pending = cb
	_pending_target = target
	_pending_range = rng
	player.speed = 4.6
	var path := find_path(player.hex, target, player, rng)
	if path.is_empty():
		_pending = Callable()
		G.say("You cannot reach that.")
		return
	player.walk(path)

func _click_marker(hx: Vector2i) -> void:
	var m := _Ring.new()
	m.position = hex_pos(hx)
	m.z_index = -4
	add_child(m)
	var tw := m.create_tween()
	tw.tween_property(m, "modulate:a", 0.0, 0.5)
	tw.tween_callback(m.queue_free)

# ---------------------------------------------------------------- interaction
func talk(a: Actor) -> void:
	if ext.has("daily"): ext["daily"].spoken_to(a)
	player.face_hex(a.hex)
	a.face_hex(player.hex)
	var dlg: String = a.c.get("dialogue", "")
	if dlg != "" and DB.dialogues.has(dlg):
		G.request.emit("dialogue", {"id": dlg, "actor": a})
	else:
		var line: String = load("res://scripts/ui/windows/dialogue.gd").bark_line(a.c)      # A27: `barks` as texts or {if, text}
		a.bark(line if line != "" else "...")

# --- A27 barks: now and then somebody near the player says a line above the head (dialogue `barks`, else template `barks`)
var _bark_cd := 6.0
func _ambient_bark() -> void:
	_bark_cd -= 0.3
	if _bark_cd > 0.0 or player == null: return
	_bark_cd = randf_range(8.0, 16.0)
	var near: Array = []
	for a in actors:
		if a == player or a.dead or a.hostile_now or a.c.get("companion", false) or a.c.get("asleep", false) or a.rest == "lie" or a.c.get("defeated", false): continue
		if hex_dist(a.hex, player.hex) <= 6 and los(a.hex, player.hex): near.append(a)
	if near.is_empty(): return
	var who: Actor = near[randi() % near.size()]
	var line := String(ext["daily"].night_line(who)) if ext.has("daily") else ""      # nobody calls out prices at midnight
	if line == "": line = load("res://scripts/ui/windows/dialogue.gd").bark_line(who.c)
	if line != "": who.bark(line)

func _loot_actor(a: Actor) -> void:
	for slot in a.c.get("eq", {}).keys():
		var it = a.c["eq"][slot]
		if it is Dictionary and not DB.item(it["id"]).get("no_loot", false): a.c["inv"].append(it)
		a.c["eq"].erase(slot)
	# A38 fix (ammunition is scarce): hand-written packs and full magazines escaped G.AMMO_SCARCITY, so every dead gunman
	# paid back more rounds than he cost. What a body still holds is counted once, with the factor of every other find.
	# Companions keep what they were given.
	if not a.c.get("picked_over", false) and not a.c.get("companion", false):
		a.c["picked_over"] = true
		for it in a.c["inv"]:
			if String(DB.item(it["id"]).get("type", "")) == "ammo": it["n"] = G._scarce(it["id"], int(it.get("n", 1)))
			elif DB.item(it["id"]).has("weapon") and int(it.get("ammo", 0)) > 1: it["ammo"] = maxi(1, int(round(int(it["ammo"]) * G.AMMO_SCARCITY)))
	G.request.emit("loot", {"name": a.c.get("name", "Body"), "inv": a.c["inv"]})

func interact(p: Dictionary) -> void:
	var pd: Dictionary = p["def"]
	G.ctx = {"prop": pd}
	if pd.has("door"):
		_use_door(p)
	elif pd.has("container"):
		_open_container(p)
	elif pd.has("dialogue"):
		G.request.emit("dialogue", {"id": pd["dialogue"], "prop": pd})
	elif pd.has("text"):
		G.show_text(pd.get("name", ""), pd["text"])
		if pd.has("use") and not pd.get("used", false):
			pd["used"] = true
			G.run(pd["use"])
	elif pd.has("to"):
		if pd.has("gate") and not G.eval(pd["gate"]): return      # a bunker door that wants a keycard or a code
		var parts := String(pd["to"]).split(":")
		if parts[0] == "world": G.request.emit("worldmap", null)
		else: G.request.emit("map", {"map": parts[1] if parts.size() > 1 else parts[0], "spawn": parts[2] if parts.size() > 2 else "default"})
	elif pd.has("use"):
		if pd.get("once", false) and pd.get("used", false):
			G.say(pd.get("used_text", "Nothing more to do here."))
			return
		if pd.has("req") and not G.eval(pd["req"]):
			G.say(pd.get("req_fail", "You cannot use this yet."))
			return
		pd["used"] = true
		G.run(pd["use"])
		if pd.has("state_sprite"): _refresh_prop(p)

func _refresh_prop(p: Dictionary) -> void:
	_swap_tex(p, _prop_sprite_name(p["def"]))

func _swap_tex(p: Dictionary, name: String) -> void:
	var me: Dictionary = DB.manifests["props"].get(name, {})
	if p["node"] is Sprite2D and me.has("anchor"):
		var s: Sprite2D = p["node"]
		var k := float(me.get("s", 1))
		var anc := Vector2(me["anchor"][0], me["anchor"][1])
		s.texture = DB.tex("props/%s.png" % name)
		s.scale = Vector2(1.0 / k, 1.0 / k)
		s.offset = -anc * k
		p["tex"] = s.texture
		p["k"] = k
		p["rect"] = Rect2(s.position - anc, s.texture.get_size() / k)

func _try_lock(lock: int, key: String, what: String) -> bool:
	## Returns true when the lock is now open.
	if key != "" and G.has_item(key):
		G.say("You unlock the %s with the %s." % [what, DB.item(key).get("name", "key")]); Audio.sfx("lock_open")
		return true
	if lock <= 0: return key == ""
	if lock >= 999:
		G.say("The %s cannot be opened from here." % what); Audio.sfx("lock_fail")
		return false
	var bonus := 20 if G.has_item("lockpick") else 0
	if G.skill("lockpicking") + bonus >= lock:
		G.say("You pick the lock. [Lockpicking %d]" % lock, "good"); Audio.sfx("lock_open")
		G.add_xp(lock / 2)
		return true
	G.say("The lock is beyond your skill. [Lockpicking %d required%s]" % [lock, "" if bonus > 0 else ", lockpicks would help"], "bad"); Audio.sfx("lock_fail")
	return false

func _use_door(p: Dictionary) -> void:
	var d: Dictionary = p["def"]["door"]
	var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
	if d.get("open", false):
		if occ.has(t): return
		d["open"] = false
	else:
		if (int(d.get("lock", 0)) > 0 or String(d.get("key", "")) != "") and not d.get("unlocked", false):
			if d.has("req") and not G.eval(d["req"]):
				G.say(d.get("req_fail", "It will not open.")); Audio.sfx("lock_fail")
				return
			if not _try_lock(int(d.get("lock", 0)), d.get("key", ""), "door"): return
			d["unlocked"] = true; d["lock"] = 0
		d["open"] = true
		if p["def"].has("use") and not p["def"].get("used", false):
			p["def"]["used"] = true
			G.run(p["def"]["use"])
	Audio.sfx("door_" + {"wood": "wood", "metal": "metal", "blast": "blast", "grate": "metal"}.get(d.get("type", "wood"), "wood"))
	_door_state(p)
	_update_cutaway()

func _open_container(p: Dictionary) -> void:
	var cd: Dictionary = p["def"]["container"]
	if (int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != "") and not cd.get("unlocked", false):
		if not _try_lock(int(cd.get("lock", 0)), cd.get("key", ""), String(p["def"].get("name", "container")).to_lower()): return
		cd["unlocked"] = true; cd["lock"] = 0
	if not cd.has("inv"):
		var inv: Array = []
		for e in cd.get("items", []):
			var n = e[1] if e.size() > 1 else 1
			if n is Array: n = randi_range(int(n[0]), int(n[1]))
			# A38 fix (ammunition is scarce): rounds written into a map by hand were not scaled like the loot tables
			# (278 rounds in the hand-made maps, 107 of them in E-2). Parts are left alone: a quest may count them.
			if String(DB.item(e[0]).get("type", "")) == "ammo": n = G._scarce(e[0], int(n))
			if DB.items.has(e[0]): inv.append(G.make_item(e[0], int(n), e[2] if e.size() > 2 else ""))
		if cd.has("loot"): inv.append_array(RareWeapons.upgrade(G.roll_loot(cd["loot"])))
		cd["inv"] = inv
		if p["def"].has("use") and not p["def"].get("used", false):
			p["def"]["used"] = true
			G.run(p["def"]["use"])
	Audio.sfx("footlocker")
	G.request.emit("loot", {"name": p["def"].get("name", "Container"), "inv": cd["inv"]})

func drop_items(hx: Vector2i, items: Array) -> bool:
	## Leaves a lootable bag with `items` (item instances) on or next to a hex (inventory window: DROP).
	## Bags are dynamic props ("dyn"), saved with the map. Returns false when there is no room for a bag.
	if items.is_empty(): return false
	var cand: Array = [hx]
	cand.append_array(neighbors(hx))
	var p = null
	for t in cand:
		if props.has("bag_%d_%d" % [t.x, t.y]):
			p = props["bag_%d_%d" % [t.x, t.y]]; break
	if p == null:
		for t in cand:
			if not inside(t) or is_blocked(t) or prop_tile.has(t): continue
			_add_prop({"id": "bag_%d_%d" % [t.x, t.y], "prop": "sack_pile", "x": t.x, "y": t.y, "solid": false, "dyn": true, "name": "Dropped Items",
				"desc": "A bundle of things somebody left lying here.", "container": {"inv": []}})
			p = props.get("bag_%d_%d" % [t.x, t.y])
			break
	if p == null: return false
	p["def"]["container"]["inv"].append_array(items)
	return true

# ---------------------------------------------------------------- world requests from scripts
func _on_request(what: String, arg) -> void:
	match what:
		"spawn":
			var c: Dictionary = G.make_char(arg["tpl"])
			_dyn += 1
			c["id"] = "dyn_%s_%d_%d" % [arg["tpl"], int(G.state["time"]), _dyn]
			if String(arg.get("team", "")) != "": c["team"] = arg["team"]
			_add_actor(c, free_hex_near(Vector2i(int(arg["x"]), int(arg["y"]))), {"id": c["id"], "dyn": true}, randi() % 8)
		"arrive":                # somebody of this map whose "if" has just come true
			for ad in def.get("actors", []):
				if String(ad.get("id", "")) != String(arg) or actor_by_id(arg) != null or G.flag("gone_" + String(arg)): continue
				if ad.has("if") and not G.eval(ad["if"]): continue
				var cn: Dictionary = G.make_char(ad["tpl"])
				cn["id"] = String(arg)
				for k in ["team", "name", "dialogue", "ai", "barter"]:
					if ad.has(k): cn[k] = ad[k]
				_add_actor(cn, free_hex_near(Vector2i(int(ad["x"]), int(ad["y"]))), ad.duplicate(true), int(ad.get("face", 2)))
		"kill":
			var a = actor_by_id(arg)
			if a and not a.dead: combat.kill(a, null)
		"remove_actor":
			var a = actor_by_id(arg)
			G.set_flag("gone_" + String(arg))
			var kept = G.state["maps"].get(id, {}).get("actors", {}).get(String(arg))
			if kept is Dictionary and kept.get("dyn", false): G.state["maps"][id]["actors"].erase(String(arg))      # else they stood there again on the next visit
			if a:
				if occ.get(a.hex) == a: occ.erase(a.hex)
				actors.erase(a)
				a.queue_free()
		"set_prop":
			var p = props.get(arg["id"])
			if p != null:
				var pd: Dictionary = p["def"]
				if arg["key"] == "removed" and arg["value"]:
					for t in p["tiles"]:
						if prop_tile.get(t) == p: prop_tile.erase(t)
						set_blocked(t, false); opaque[ti(t)] = 0
					if p["node"]: p["node"].queue_free()
					pd["removed"] = true
					var st: Dictionary = G.state["maps"][id].get("props", {})
					st[arg["id"]] = {"removed": true}
					G.state["maps"][id]["props"] = st
					props.erase(arg["id"])
				elif pd.has("door") and ["open", "lock", "unlocked", "key"].has(arg["key"]):
					pd["door"][arg["key"]] = arg["value"]
					if arg["key"] == "lock" and int(arg["value"]) == 0: pd["door"]["unlocked"] = true
					_door_state(p)
				elif pd.has("container") and ["lock", "unlocked"].has(arg["key"]):
					pd["container"][arg["key"]] = arg["value"]
				else:
					pd[arg["key"]] = arg["value"]
					_refresh_prop(p)
		"combat":
			if String(arg) != "":
				G.set_hostile(String(arg), true)
			refresh_hostility()
			combat.start(null, false)
		"shake":
			_shake = float(arg)
		"weather":
			set_weather(String(arg))
		"companion_joined":
			var a = actor_by_id(String(arg))
			if a:
				for c in G.state["companions"]:
					if c["id"] == String(arg):
						# the person who joins is the one standing here: keep their pack, wounds and gear
						for k in ["inv", "eq", "hp", "statuses", "name", "portrait", "sprite"]:
							if a.c.has(k): c[k] = a.c[k]
						c.merge(a.c, false)
						a.c = c
				a.hostile_now = false
			else:
				# recruited by a script while not standing on this map: they walk in beside the player
				for c in G.state["companions"]:
					if c["id"] == String(arg) and player != null:
						_add_actor(c, free_hex_near(player.hex, 1), {"id": c["id"]}, 2)
		"companion_left":
			var a = actor_by_id(String(arg))
			if a:
				a.c.erase("companion")
				a.c["team"] = DB.actors.get(a.c.get("tpl", ""), {}).get("team", "neutral")
				a.home = a.hex

func _run_from(a: Actor, from: Vector2i) -> void:
	## Some steps away from a place, each one further from it than the last (a wounded animal keeping its distance).
	var cur := a.hex
	var path: Array = []
	for i in 6:
		var cand := cur
		var bd := hex_dist(cur, from)
		for nb in MapView.neighbors(cur):
			if is_blocked(nb) or occ.has(nb) or path.has(nb): continue
			var d := hex_dist(nb, from)
			if d > bd:
				bd = d; cand = nb
		if cand == cur: break
		path.append(cand); cur = cand
	if path.size() > 0:
		a.speed = 5.0
		a.walk(path)

func refresh_hostility() -> void:
	for a in actors:
		if a.dead or a == player: continue
		# A40: game (deer) is never an enemy, except the one the player is hunting in the fight that is running
		var hunted: bool = a.c.get("prey", false) and a.hostile_now and combat != null and combat.active and combat.order.has(a)
		a.hostile_now = hunted or (G.hostile_to_player(a.c.get("team", "neutral")) and not a.c.get("surrendered", false) and not a.c.get("companion", false) and not a.c.get("prey", false))

func toggle_sneak() -> void:
	player.sneaking = not player.sneaking
	player.modulate.a = 0.6 if player.sneaking else 1.0
	G.say("You move quietly." if player.sneaking else "You stop sneaking.")
	if player.sneaking: G.player["statuses"]["sneaking"] = 99999
	else: G.player["statuses"].erase("sneaking")
	G.changed.emit()

func reach_hexes(a: Actor, ap: int) -> Dictionary:
	## hex -> AP cost for all hexes the actor can walk to with the given action points.
	if ext.has("pathing"): return ext["pathing"].reach_hexes(a, ap)      # A14: terrain costs, cached between frames
	var cost := Rules.move_cost(a.c)
	var out := {a.hex: 0}
	var q: Array = [a.hex]
	while q.size() > 0:
		var cur: Vector2i = q.pop_front()
		var cc: int = out[cur]
		if cc + cost > ap: continue
		for n in neighbors(cur):
			if out.has(n) or is_blocked(n) or occ.has(n): continue
			out[n] = cc + cost
			q.append(n)
	return out

# ---------------------------------------------------------------- exploration memory (local map window)
var seen_tiles := PackedByteArray()     # per tile: 1 = the player has looked at it; saved as G.state["maps"][id]["seen"]

func _load_seen(saved: Dictionary) -> void:
	seen_tiles = PackedByteArray()
	if saved.has("seen"): seen_tiles = Marshalls.base64_to_raw(String(saved["seen"])).decompress(w * h, FileAccess.COMPRESSION_DEFLATE)
	var cr: Array = def.get("core", [])
	if saved.has("seen") and seen_tiles.size() != w * h and cr.size() == 4 and int(cr[0]) == 0 and int(cr[1]) == 0:
		# an older save, from the time when this map was its core only: what was seen stays seen
		var cw := int(cr[2])
		var old := Marshalls.base64_to_raw(String(saved["seen"])).decompress(cw * int(cr[3]), FileAccess.COMPRESSION_DEFLATE)
		seen_tiles = PackedByteArray()
		seen_tiles.resize(w * h); seen_tiles.fill(0)
		if old.size() == cw * int(cr[3]):
			for i in old.size(): seen_tiles[(i / cw) * w + i % cw] = old[i]
	if seen_tiles.size() != w * h:
		seen_tiles.resize(w * h); seen_tiles.fill(0)
	mark_seen()

func mark_seen(radius := 10) -> void:
	## Marks what the player sees from the current hex: rays to the rim of a circle, stopped by opaque tiles
	## (the opaque tile itself counts as seen). About 1700 cheap steps; runs once per player step, never per frame.
	if player == null or seen_tiles.size() != w * h or not inside(player.hex): return
	var o := Vector2(player.hex.x + 0.5, player.hex.y + 0.5)
	seen_tiles[ti(player.hex)] = 1
	var n := radius * 2
	for i in range(-radius, radius + 1):
		for e in [Vector2(i, -radius), Vector2(i, radius), Vector2(-radius, i), Vector2(radius, i)]:
			var d: Vector2 = e.normalized() * (float(radius) / n)
			var p := o
			for s in n:
				p += d
				var tx := int(floor(p.x))
				var ty := int(floor(p.y))
				if tx < 0 or ty < 0 or tx >= w or ty >= h: break
				seen_tiles[ty * w + tx] = 1
				if opaque[ty * w + tx] == 1: break

class _Ring extends Node2D:
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.4, 1.0, 0.55, 0.9), 2.0)

class _Overlay extends Node2D:
	var map: MapView
	func hex_poly(hx: Vector2i, shrink := 0.94) -> PackedVector2Array:
		var c := MapView.hex_center(hx)
		var pts := PackedVector2Array()
		for o in [Vector2(0, -0.6667), Vector2(0.5, -0.3333), Vector2(0.5, 0.3333), Vector2(0, 0.6667), Vector2(-0.5, 0.3333), Vector2(-0.5, -0.3333)]:
			pts.append(MapView.w2s(c.x + o.x * shrink, c.y + o.y * shrink))
		return pts
	func outline(hx: Vector2i, col: Color, wd := 1.5) -> void:
		var p := hex_poly(hx)
		p.append(p[0])
		draw_polyline(p, col, wd, true)
	func _draw() -> void:
		if map.player == null: return
		if map.in_combat:
			var cb: Combat = map.combat
			if cb.player_turn and not cb.busy:
				var reach: Dictionary = map.reach_hexes(map.player, int(G.player.get("ap", 0)))
				for hx in reach:
					if hx == map.player.hex: continue
					draw_colored_polygon(hex_poly(hx), Color(0.3, 1.0, 0.45, 0.07))
					outline(hx, Color(0.35, 1.0, 0.5, 0.42), 1.2)
				if map._path_preview.size() > 0 and not map.ext.has("pathing"):      # A14: ext/pathing.gd draws the path with its AP cost
					var cost := Rules.move_cost(G.player)
					var i := 0
					for hx in map._path_preview:
						i += 1
						var ok: bool = i * cost <= int(G.player.get("ap", 0))
						draw_colored_polygon(hex_poly(hx, 0.7), Color(0.4, 1.0, 0.5, 0.3) if ok else Color(1.0, 0.3, 0.2, 0.25))
			for a in map.actors:
				if a.dead or not a.visible: continue
				if a.hostile_now:
					outline(a.hex, Color(1.0, 0.25, 0.18, 0.75), 2.0)
				elif a.c.get("team", "") == "player":
					outline(a.hex, Color(0.4, 1.0, 0.5, 0.8), 2.0)
			if cb.current != null and not cb.current.dead:
				outline(cb.current.hex, Color(1, 1, 1, 0.9), 2.5)
		elif map.hover_actor == null and map.hover_prop == null and map.inside(map.hover_hex) and not map.is_blocked(map.hover_hex):
			outline(map.hover_hex, Color(0.4, 1.0, 0.55, 0.5), 1.5)
		if map.hover_actor != null and not map.hover_actor.dead:
			outline(map.hover_actor.hex, Color(1.0, 0.3, 0.2, 0.95) if map.hover_actor.hostile_now else Color(1, 0.95, 0.6, 0.9), 2.5)
