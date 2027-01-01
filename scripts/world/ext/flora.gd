extends Node
## Vegetation and detail layer: map extension "flora" (reach it with G.mapview.ext["flora"]).
##
## What it draws on every outdoor map:
##  * ground cover from the eighteen flora sets of assets/flora (tools/art_flora.py), chosen per floor type by the biome
##    (data/biomes.json "flora": [{"set", "density", "on": [floor ids]}]). Low plants are batched into one mesh per
##    chunk of 8x8 tiles and lie under the characters; plants taller than 0.5 m, and plants that stand right in front
##    of a wall or a solid object, are sprites in the y-sorted layer so that people wade through them.
##  * wind (shaders/flora_sway.gdshader): tips move, roots stay, stronger in rain and storms, gusts cross the map.
##  * the land beyond the map edge: ground, plants, a few trees, bushes and rocks for 14 tiles past every edge, not
##    walkable, fading into haze (shaders/flora_fog.gdshader), and a haze coloured backdrop behind everything, so
##    that black is never visible.
##
## Rules (binding contract): ground cover only, never blocks movement, deterministic per map (seeded by the map id,
## every tile has its own random stream, so the order in which chunks are built does not matter), not saved, grows
## only on tiles whose floor is listed in "on", never on walls, tiles that carry a prop, or roofed zones.
## Density: biome density x plants per tile of the set (manifest "place") x G.settings["flora"] (0 off, 1 low, 2 full);
## denser in clumps (noise) and beside walls and fences, thinner on roads, at doors and wherever people walk.
## A map may carry "flora": false (none) or "flora": [entries like the biome's] (added to the biome's own).
##
## Nothing here is created for maps with "outdoor": false. Chunks are built when they come near the screen and are
## hidden when they leave it. Public: stats(), plants_at(x, y), allowed(x, y), build_all(), rebuild(), set_wind(f).

const CH := 8                      # tiles per chunk edge
const PAD := 16                    # the chunk grid starts this many tiles outside the map (multiple of CH, >= BORDER)
const BORDER := 14                 # tiles of land drawn beyond every edge
const TALL := 0.5                  # metres; taller plants are y-sorted with the characters
const FOG0 := 2.5                  # tiles past the edge where the haze begins ...
const FOG1 := 12.5                 # ... and where nothing shows through any more
const PLANT_REACH := 12            # no plants further out than this
const LEVEL_MULT := [0.0, 0.45, 1.0]
const KEEP := 5200.0               # px from the middle of the screen within which plants of a wide map stay built
const HAZE := Color(0.62, 0.61, 0.58)
const DRY_SETS := ["grass_tall", "grass_dry", "dead_grass"]
const GREEN_FLOORS := ["lush", "meadow", "moss", "orchard", "forest", "swamp", "overgrown"]
## Used when data/biomes.json has no entry for the map's biome.
const DEFAULT_BIOME := {
	"name": "Slag waste", "ground": [["dirt", 46], ["ash", 22], ["grass_dry", 12]], "path": "gravel",
	"flora": [{"set": "grass_dry", "density": 0.22, "on": ["dirt", "grass_dry"]}, {"set": "dead_grass", "density": 0.2, "on": ["dirt", "ash", "grass_dry"]},
		{"set": "ash_scrub", "density": 0.14, "on": ["ash", "gravel"]}, {"set": "rubble_weeds", "density": 0.12, "on": ["rubble", "gravel"]}],
	"trees": [["tree_dead", 3], ["tree_dead_b", 2], ["tree_pine_sick", 2]], "tree_density": 0.012,
	"bushes": [["bush_dry", 1]], "bush_density": 0.018, "rocks": [["rock_small", 5], ["rock_large", 3]], "rock_density": 0.008,
	"tint": "#f2e9da", "fog": 0.1}

var map: MapView
var active := false                # false on indoor maps: nothing was built
var _tide: Array = []              # the rows of a shore the sea covers
var _air := false                       # the front edges of the map lie in the air (ext/dam.gd, "deep")
var _clear: Array = []                  # edges without haze
var _rock: Array = []              # Rect2i beyond the edge where a border wall stands (scripts/systems/borders.gd): no tree grows out of the rock
var biome_id := ""
var biome: Dictionary = {}
var level := 2                     # G.settings["flora"] as it was when the layer was built
var fog_color := HAZE
var attach_ms := 0.0               # what attach() cost at map load

var _man: Dictionary = {}
var _atlas: Texture2D
var _sp_name: Array = []           # per sprite index
var _sp_uv: Array = []             # Rect2 in 0..1 of the atlas
var _sp_rect: Array = []           # Rect2 in atlas px
var _sp_anchor: Array = []         # Vector2, logical px
var _sp_size: Array = []           # Vector2, logical px
var _sp_h: PackedFloat32Array = PackedFloat32Array()
var _sp_k := 2.0                   # atlas px per logical px
var _sets := {}                    # set name -> {ids, cum, total, n, clump, wall, s0, s1, grid, noflip, z, name}
var _by_floor := {}                # floor id -> [[set dict, plants per tile], ..]
var _roads := {}                   # floor ids people walk and drive on
var _seed := 0
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _ok := PackedByteArray()       # per map tile: 1 = plants may stand here
var _solid := PackedByteArray()    # per map tile: 1 = wall or solid object
var _near := PackedByteArray()     # per map tile: bits of solid neighbours (1 -y, 2 +x, 4 +y, 8 -x, 16 the one behind: -x -y)
var _wear := PackedFloat32Array()  # per map tile: 0 untouched .. 1 trodden bare
var _ew := 0
var _eh := 0
var _ext_ft: Array = []            # floor id for every tile of the padded rectangle (map + PAD on every side)
var _objs := {}                    # "trees" | "bushes" | "rocks" -> {ids: [], cum: [], total, density}
var _chunks: Array = []            # {cx, cy, rect, low, tall, built, on}
var _cw := 0
var _chh := 0
var _order: Array = []             # chunk indices back to front
var _low_root: Node2D
var _fog: MeshInstance2D
var _back: Polygon2D
var _mat_low: ShaderMaterial
var _mat_tall: ShaderMaterial
var _wind := 0.6
var _wind_to := 0.6
var _wind_fixed := -1.0
var _last_view := Rect2()
var _pending: Array = []
var _n_low := 0
var _n_tall := 0
var _n_obj := 0
var _n_built := 0
var _empty: Array = []

static var _fog_noise: Texture2D
static var _color_cache := {}

# ---------------------------------------------------------------- life cycle
func attach(m: MapView) -> void:
	map = m
	if not bool(map.def.get("outdoor", true)) or map.def.has("height") or (map.def.get("rig", {}) as Dictionary).has("below") or map.w <= 0 or map.h <= 0:      # (up in the trees and on a steel deck nothing grows: ext/height.gd, ext/rig.gd)
		set_process(false)
		return
	active = true
	var t0 := Time.get_ticks_usec()
	_seed = int(String(map.id).hash())
	_rock.clear()
	for r in (map.def.get("border", {}) as Dictionary).get("rects", []):      # rock of a closed edge stands outside the map here
		_rock.append(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	_noise.seed = _seed & 0x7fffffff
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.085
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_resolve_biome()
	_load_manifest()
	_build_masks()
	_build_ext_floor()
	_prepare_objects()
	_build_static()
	_setup(int(G.settings.get("flora", 2)))
	attach_ms = float(Time.get_ticks_usec() - t0) / 1000.0

func _exit_tree() -> void:
	active = false

func rebuild() -> void:
	## Throws the plants away and grows them again (after the Vegetation setting changed).
	if not active: return
	_free_chunks()
	_setup(int(G.settings.get("flora", 2)))

func set_wind(f: float) -> void:
	## Fixes the wind strength (0.3 calm .. 2.2 storm); a negative value hands it back to the weather.
	_wind_fixed = f

func stats() -> Dictionary:
	return {"active": active, "biome": biome_id, "level": level, "low": _n_low, "tall": _n_tall, "objects": _n_obj, "chunks": _chunks.size(), "built": _n_built,
		"sets": _sets.size(), "sprites": _sp_name.size(), "attach_ms": attach_ms}

func _process(dt: float) -> void:
	if not active: return
	var lv := clampi(int(G.settings.get("flora", 2)), 0, 2)
	if lv != level:
		rebuild()
	# wind follows the weather, slowly
	_wind_to = _wind_fixed if _wind_fixed >= 0.0 else float(DB.weather(map.weather).get("wind", 0.7))
	if absf(_wind_to - _wind) > 0.002:
		_wind = move_toward(_wind, _wind_to, dt * 0.35)
		_mat_low.set_shader_parameter("wind", _wind)
		_mat_tall.set_shader_parameter("wind", _wind)
	_update_view()

# ---------------------------------------------------------------- data
func _resolve_biome() -> void:
	biome_id = String(map.def.get("biome", ""))
	if biome_id == "":
		var reg = DB.regions.get(String(map.def.get("region", "")), {})
		biome_id = String(reg.get("biome", "wasteland")) if reg is Dictionary else "wasteland"
	var b = DB.biomes.get(biome_id)
	if not (b is Dictionary) or not b.has("ground"):
		b = DB.biomes.get("wasteland")
		if not (b is Dictionary) or not b.has("ground"): b = DEFAULT_BIOME
	biome = b
	_roads = {"asphalt": true, "cobble": true, "gravel": true}
	var fl = DB.read_json("res://data/floors.json", {})
	if fl is Dictionary:
		for k in fl:
			if fl[k] is Dictionary and fl[k].get("road", false): _roads[k] = true
	if String(biome.get("path", "")) != "" and String(biome.get("path", "")) != _dominant(): _roads[String(biome["path"])] = true

func _dominant() -> String:
	var g = biome.get("ground", [])
	if g is Array and g.size() > 0 and g[0] is Array and g[0].size() > 0: return String(g[0][0])
	return "dirt"

func _load_manifest() -> void:
	_man = DB.manifests.get("flora", {})
	_sp_name.clear(); _sp_uv.clear(); _sp_rect.clear(); _sp_anchor.clear(); _sp_size.clear(); _sp_h = PackedFloat32Array(); _sets.clear()
	var at: Dictionary = _man.get("atlas", {})
	if not _man.has("sprites") or not at.has("file"): return
	_atlas = DB.tex("flora/%s" % String(at["file"]))
	if _atlas == null: return
	var asz := Vector2(float(at["size"][0]), float(at["size"][1]))
	var index := {}
	var sprites: Dictionary = _man["sprites"]
	var names: Array = sprites.keys()
	names.sort()
	for nm in names:
		var e: Dictionary = sprites[nm]
		if not e.has("rect"): continue
		var k := float(e.get("s", 2))
		_sp_k = k
		var r := Rect2(float(e["rect"][0]), float(e["rect"][1]), float(e["rect"][2]), float(e["rect"][3]))
		index[nm] = _sp_name.size()
		_sp_name.append(nm)
		_sp_rect.append(r)
		_sp_uv.append(Rect2(r.position / asz, r.size / asz))
		_sp_anchor.append(Vector2(float(e["anchor"][0]), float(e["anchor"][1])))
		_sp_size.append(r.size / k)
		_sp_h.append(float(e.get("h", 0.3)))
	var place: Dictionary = _man.get("place", {})
	var zi := 0
	var set_names: Array = (_man.get("sets", {}) as Dictionary).keys()
	set_names.sort()
	for sn in set_names:
		zi += 1
		var ids := PackedInt32Array()
		var cum := PackedFloat32Array()
		var total := 0.0
		for pair in _man["sets"][sn]:
			if not index.has(pair[0]): continue
			total += float(pair[1])
			ids.append(int(index[pair[0]]))
			cum.append(total)
		if ids.is_empty(): continue
		var pl: Dictionary = place.get(sn, {})
		var sc: Array = pl.get("scale", [0.85, 1.15])
		_sets[sn] = {"name": sn, "ids": ids, "cum": cum, "total": total, "n": float(pl.get("n", 2.0)), "clump": float(pl.get("clump", 0.5)), "wall": float(pl.get("wall", 0.5)),
			"s0": float(sc[0]), "s1": float(sc[1]), "grid": bool(pl.get("grid", false)), "noflip": bool(pl.get("noflip", false)), "z": zi * 37.0}

func _setup(lv: int) -> void:
	level = clampi(lv, 0, 2)
	_by_floor.clear()
	var mult: float = LEVEL_MULT[level] * float(map.def.get("flora_density", 1.0))
	var ents: Array = []
	if not (map.def.get("flora", true) is bool and map.def.get("flora", true) == false):
		ents = (biome.get("flora", []) as Array).duplicate()
		if map.def.get("flora") is Array: ents.append_array(map.def["flora"])
	if mult > 0.0 and _atlas != null:
		for e in ents:
			if not (e is Dictionary) or not _sets.has(String(e.get("set", ""))): continue
			var sd: Dictionary = _sets[String(e["set"])]
			for ft in e.get("on", []):
				var rate := float(e.get("density", 0.3)) * float(sd["n"]) * mult
				# grass belongs on grassy ground: thicker there, thinner on bare soil
				if sd["name"] == "grass_dry" or sd["name"] == "grass_lush" or sd["name"] == "meadow_flowers":
					rate *= 1.7 if (String(ft).contains("grass") or String(ft).contains("meadow")) else 0.75
				# straw coloured sets that stand on green ground are not dead yet: a green cast
				var tint := Color.WHITE
				if DRY_SETS.has(sd["name"]) and _is_green(String(ft)): tint = Color(0.8, 1.0, 0.66)
				if not _by_floor.has(ft): _by_floor[ft] = []
				_by_floor[ft].append([sd, rate, tint])
	_n_low = 0; _n_tall = 0; _n_obj = 0; _n_built = 0
	_make_chunks()
	_last_view = Rect2()

func _is_green(ft: String) -> bool:
	for g in GREEN_FLOORS:
		if ft.contains(g): return true
	return false

# ---------------------------------------------------------------- where plants may stand
func allowed(x: int, y: int) -> bool:
	## May ground cover stand on this map tile? (floor rules of the sets come on top of this)
	if not active or x < 0 or y < 0 or x >= map.w or y >= map.h: return false
	return _ok[y * map.w + x] == 1

func _build_masks() -> void:
	var w := map.w
	var h := map.h
	_ok.resize(w * h); _ok.fill(1)
	_solid.resize(w * h); _solid.fill(0)
	_near.resize(w * h); _near.fill(0)
	_wear.resize(w * h); _wear.fill(0.0)
	for i in w * h:
		if String(map.floor_type[i]) == "": _ok[i] = 0
	for t in map.lake_tile:
		if t.x >= 0 and t.y >= 0 and t.x < w and t.y < h: _ok[t.y * w + t.x] = 0
	var tr: Array = (map.def.get("tide", {}) as Dictionary).get("rows", [])      # where the sea comes twice a day nothing takes root (scripts/world/ext/tide.gd)
	for y in mini(h, tr.size()):
		var r := String(tr[y])
		for x in mini(w, r.length()):
			if r.unicode_at(x) != 126: _ok[y * w + x] = 0
	for b in (map.def.get("tide", {}) as Dictionary).get("decks", []):           # and nothing through the planks of a street
		for y in range(maxi(0, int(b[1])), mini(h, int(b[1]) + int(b[3]))):
			for x in range(maxi(0, int(b[0])), mini(w, int(b[0]) + int(b[2]))): _ok[y * w + x] = 0
	for t in map.walls:
		_ok[t.y * w + t.x] = 0
		_solid[t.y * w + t.x] = 1
	var sources: Array = []          # [x, y, radius]: places people walk to
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		var pd: Dictionary = p["def"]
		var solid: bool = pd.get("solid", not pd.get("flat", false)) and not pd.has("door")
		var thin: bool = pd.get("thin", false)                             # a ring of rocks, a cage: grass grows wherever one can walk
		for t in p["tiles"]:
			if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h: continue
			if thin and map.blocked[t.y * w + t.x] == 0: continue
			_ok[t.y * w + t.x] = 0
			if solid: _solid[t.y * w + t.x] = 1
		if DB.props.get(String(pd.get("prop", "")), {}).has("fire"):      # nothing grows at the edge of a fire
			for yy in range(maxi(0, int(pd["y"]) - 1), mini(h, int(pd["y"]) + int(p["size"].y) + 1)):
				for xx in range(maxi(0, int(pd["x"]) - 1), mini(w, int(pd["x"]) + int(p["size"].x) + 1)): _ok[yy * w + xx] = 0
		if pd.has("door"):
			sources.append([int(pd["x"]), int(pd["y"]), 2.8])
		elif pd.has("use") or pd.has("container") or pd.has("dialogue") or pd.has("to") or pd.has("station"):
			sources.append([int(pd["x"]) + int(p["size"].x) / 2, int(pd["y"]) + int(p["size"].y) / 2, 1.8])
	for z in map.zones:
		var zd: Dictionary = z["def"]
		if String(zd.get("roof", "")) == "" and not (zd.get("indoor", false) is bool and zd.get("indoor", false) == true): continue
		if zd.get("grass_in", false): continue                            # a cage: it rains in
		var r: Rect2i = z["rect"]
		for yy in range(maxi(0, r.position.y), mini(h, r.end.y)):
			for xx in range(maxi(0, r.position.x), mini(w, r.end.x)):
				_ok[yy * w + xx] = 0
	for e in map.def.get("exits", []):
		var ew := int(e.get("w", 1)); var eh := int(e.get("h", 1))
		for yy in range(int(e["y"]), int(e["y"]) + eh):
			for xx in range(int(e["x"]), int(e["x"]) + ew):
				if (xx + yy) % 2 == 0: sources.append([xx, yy, 2.2])
	var spawns: Dictionary = map.def.get("spawns", {})
	for sn in spawns: sources.append([int(spawns[sn][0]), int(spawns[sn][1]), 2.2])
	for ad in map.def.get("actors", []):
		if ad.has("x") and ad.has("y"): sources.append([int(ad["x"]), int(ad["y"]), 1.5])
	for s in sources:
		var rad := float(s[2])
		var ri := int(ceil(rad))
		for yy in range(maxi(0, int(s[1]) - ri), mini(h, int(s[1]) + ri + 1)):
			for xx in range(maxi(0, int(s[0]) - ri), mini(w, int(s[0]) + ri + 1)):
				var d := Vector2(xx - int(s[0]), yy - int(s[1])).length()
				var v := clampf(1.0 - d / (rad + 0.5), 0.0, 1.0)
				if v > _wear[yy * w + xx]: _wear[yy * w + xx] = v
	for y in h:
		for x in w:
			var i := y * w + x
			if _ok[i] == 0: continue
			var ft := String(map.floor_type[i])
			var bits := 0
			if y > 0 and _solid[i - w] == 1: bits |= 1
			if x < w - 1 and _solid[i + 1] == 1: bits |= 2
			if y < h - 1 and _solid[i + w] == 1: bits |= 4
			if x > 0 and _solid[i - 1] == 1: bits |= 8
			if x > 0 and y > 0 and _solid[i - w - 1] == 1: bits |= 16
			_near[i] = bits
			# roads: bare in the middle, thin at the verges
			if _roads.has(ft):
				_wear[i] = maxf(_wear[i], 0.8)
			else:
				var by_road := (x > 0 and _roads.has(map.floor_type[i - 1])) or (x < w - 1 and _roads.has(map.floor_type[i + 1])) \
					or (y > 0 and _roads.has(map.floor_type[i - w])) or (y < h - 1 and _roads.has(map.floor_type[i + w]))
				if by_road: _wear[i] = maxf(_wear[i], 0.4)

# ---------------------------------------------------------------- the land beyond the edge
func edge_dist(fx: float, fy: float) -> float:
	## How many tiles a point lies outside the map (0 inside).
	return maxf(maxf(-fx, fx - map.w), maxf(maxf(-fy, fy - map.h), 0.0))

func ring() -> int:
	## How many tiles of land beyond every edge of the map are to be drawn (0: none, the map is indoors).
	return BORDER if not _ext_ft.is_empty() else 0

func floor_at(x: int, y: int) -> String:
	## Floor id of any tile, also beyond the edge ("" where there is none).
	if x < -PAD or y < -PAD or x >= map.w + PAD or y >= map.h + PAD: return ""
	return _ext_ft[(y + PAD) * _ew + x + PAD]

func _build_ext_floor() -> void:
	_tide = (map.def.get("tide", {}) as Dictionary).get("rows", [])
	var dam: Dictionary = map.def.get("dam", {})
	_air = dam.has("deep")
	_clear = ["e", "s"] if _air else dam.get("no_haze", [])
	var bare: Array = dam.get("bare", []).map(func(r): return Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
	var w := map.w
	var h := map.h
	_ew = w + 2 * PAD
	_eh = h + 2 * PAD
	_ext_ft.resize(_ew * _eh)
	# ground of the biome: the first is the plain, the others come as patches where their own noise field is high
	var grounds: Array = []
	var total := 0.0
	for g in biome.get("ground", []):
		if g is Array and g.size() >= 2 and DB.tex("floors/%s.png" % String(g[0])) != null and not MapView.HARD.has(String(g[0])):
			grounds.append([String(g[0]), float(g[1])])
			total += float(g[1])
	if grounds.is_empty():
		grounds = [["dirt", 1.0]]; total = 1.0
	var dom: String = grounds[0][0]
	var patch: Array = []            # [floor, threshold, z]
	for i in range(1, grounds.size()):
		if _roads.has(grounds[i][0]): continue          # no stray road pieces out there
		var share: float = float(grounds[i][1]) / total
		patch.append([grounds[i][0], 0.62 - 1.5 * share, 100.0 + i * 53.0])
	for ey in _eh:
		var y := ey - PAD
		for ex in _ew:
			var x := ex - PAD
			if x >= 0 and y >= 0 and x < w and y < h:
				_ext_ft[ey * _ew + ex] = map.floor_type[y * w + x]
				continue
			var dx := maxi(-x, x - (w - 1)) if (x < 0 or x >= w) else 0
			var dy := maxi(-y, y - (h - 1)) if (y < 0 or y >= h) else 0
			var d := maxi(dx, dy)
			if d > BORDER:
				_ext_ft[ey * _ew + ex] = ""
				continue
			if _at_sea(x, y):
				_ext_ft[ey * _ew + ex] = "sand_wet"
				continue
			var edge := String(map.floor_type[clampi(y, 0, h - 1) * w + clampi(x, 0, w - 1)])
			if bare.any(func(r): return (r as Rect2i).has_point(Vector2i(x, y))):       # something stands in front of it (the wall of a dam)
				_ext_ft[ey * _ew + ex] = "concrete"
				continue
			if edge == "" and _air:                                    # the map ends in the air here (ext/dam.gd)
				_ext_ft[ey * _ew + ex] = ""
				continue
			var ft := ""
			if edge != "" and not MapView.HARD.has(edge):
				if _roads.has(edge):
					if dx == 0 or dy == 0: ft = edge                       # a road runs on into the haze
				elif edge == "water" or edge == "toxic":
					if d <= 2 + int((_noise.get_noise_3d(x * 1.3, y * 1.3, 7.0) + 1.0) * 2.5): ft = edge
				elif d <= 1 or float(d) < 1.5 + (_noise.get_noise_3d(x * 1.7, y * 1.7, 19.0) + 1.0) * 2.6:
					ft = edge                                              # the ground of the edge reaches out in tongues
			if ft == "":
				ft = dom
				for p in patch:
					if _noise.get_noise_3d(x * 0.8, y * 0.8, float(p[2])) > float(p[1]):
						ft = p[0]
						break
			_ext_ft[ey * _ew + ex] = ft

func _prepare_objects() -> void:
	## Trees, bushes and rocks for the land beyond the edge: what the map itself uses, mixed with what the biome grows.
	var pm: Dictionary = DB.manifests.get("props", {})
	var own := {"trees": {}, "bushes": {}, "rocks": {}}
	for pd in map.def.get("props", []):
		var n := String(pd.get("prop", ""))
		var kind := "trees" if n.begins_with("tree_") else ("bushes" if n.begins_with("bush_") else ("rocks" if n.begins_with("rock_") or n.begins_with("rk_") else ""))
		if kind == "" or pd.has("use") or pd.has("container") or pd.has("dialogue") or pd.has("text"): continue
		own[kind][n] = float(own[kind].get(n, 0.0)) + 1.0
	for kind in ["trees", "bushes", "rocks"]:
		var w := {}
		var bt := 0.0
		for e in biome.get(kind, []):
			var n := String(e[0]) if e is Array else String(e)
			var wt := float(e[1]) if (e is Array and e.size() > 1) else 1.0
			w[n] = wt; bt += wt
		var ot := 0.0
		for n in own[kind]: ot += float(own[kind][n])
		if ot >= 4.0:                       # the map has its own look: carry it on, with a share of the biome's
			var scale := (bt * 1.5 / ot) if bt > 0.0 else 1.0
			for n in own[kind]: w[n] = float(w.get(n, 0.0)) + float(own[kind][n]) * scale
		var ids: Array = []
		var cum: Array = []
		var total := 0.0
		var keys: Array = w.keys()
		keys.sort_custom(func(a, b): return float(w[a]) > float(w[b]) or (float(w[a]) == float(w[b]) and String(a) < String(b)))
		for n in keys:
			var me: Dictionary = pm.get(n, {})
			if not me.has("anchor"): continue
			if me.has("size") and (int(me["size"][0]) > 2 or int(me["size"][1]) > 2): continue
			if ids.size() >= (6 if kind == "trees" else 4): break           # a handful of kinds is enough out there
			total += float(w[n])
			ids.append(n); cum.append(total)
		var dk: String = {"trees": "tree_density", "bushes": "bush_density", "rocks": "rock_density"}[kind]
		var dflt: float = {"trees": 0.012, "bushes": 0.018, "rocks": 0.008}[kind]
		_objs[kind] = {"ids": ids, "cum": cum, "total": total, "density": clampf(float(biome.get(dk, dflt)), 0.0, 0.2)}

func _floor_color(ft: String) -> Color:
	## Average colour of a floor texture (remembered: reading a texture back is slow).
	if _color_cache.has(ft): return _color_cache[ft]
	var c := _floor_color_read(ft)
	_color_cache[ft] = c
	return c

func _floor_color_read(ft: String) -> Color:
	var t := DB.tex("floors/%s.png" % ft)
	if t == null: return Color(0.33, 0.27, 0.2)
	var img := t.get_image()
	if img == null: return Color(0.33, 0.27, 0.2)
	if img.is_compressed(): img.decompress()
	img = img.duplicate()
	img.resize(4, 4, Image.INTERPOLATE_BILINEAR)
	var c := Color(0, 0, 0)
	for y in 4:
		for x in 4: c += img.get_pixel(x, y)
	return Color(c.r / 16.0, c.g / 16.0, c.b / 16.0)

func _build_static() -> void:
	## Backdrop, ground beyond the edge and the haze over it. These stay whatever the Vegetation setting says.
	var w := map.w
	var h := map.h
	var fogv := clampf(float(biome.get("fog", 0.15)), 0.0, 1.0)
	fog_color = _floor_color(_dominant()).lerp(HAZE, 0.5 + 0.35 * fogv)
	if biome.has("tint"): fog_color = fog_color * Color(String(biome["tint"]))
	fog_color.a = 1.0
	_back = Polygon2D.new()
	_back.name = "FloraBackdrop"
	var c := MapView.w2s(w * 0.5, h * 0.5)
	var far := float(w + h) * 48.0 + 60000.0
	_back.polygon = PackedVector2Array([c + Vector2(-far, -far), c + Vector2(far, -far), c + Vector2(far, far), c + Vector2(-far, far)])
	_back.color = fog_color
	_back.z_index = -30
	_back.visible = not _air
	_back.light_mask = 0      # A39: it lies under the ground everywhere a lamp can reach; lighting the whole screen once more for nothing was a quarter of the light cost
	map.add_child(_back)
	# the ground beyond the edge is drawn by MapView._build_floor together with the map's own (see ring())
	# haze: rings around the map, alpha in the vertex colour
	var rings := [[FOG0, 0.0], [(FOG0 + FOG1) * 0.5, 0.5], [FOG1, 1.0], [float(BORDER) + 70.0, 1.0]]
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	for k in rings.size() - 1:
		var r0: float = rings[k][0]; var a0: float = rings[k][1]
		var r1: float = rings[k + 1][0]; var a1: float = rings[k + 1][1]
		var p0 := [Vector2(-r0, -r0), Vector2(w + r0, -r0), Vector2(w + r0, h + r0), Vector2(-r0, h + r0)]
		var p1 := [Vector2(-r1, -r1), Vector2(w + r1, -r1), Vector2(w + r1, h + r1), Vector2(-r1, h + r1)]
		for s in 4:
			if _clear.has(["n", "e", "s", "w"][s]): continue
			var q := [p0[s], p0[(s + 1) % 4], p1[(s + 1) % 4], p1[s]]
			var qa := [a0, a0, a1, a1]
			for i in [0, 1, 2, 0, 2, 3]:
				verts.append(MapView.w2s(q[i].x, q[i].y))
				cols.append(Color(fog_color.r, fog_color.g, fog_color.b, qa[i]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	var fm := ArrayMesh.new()
	fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_fog = MeshInstance2D.new()
	_fog.name = "FloraHaze"
	_fog.mesh = fm
	_fog.z_index = -6
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/flora_fog.gdshader")
	if _fog_noise == null:
		var fn := FastNoiseLite.new()
		fn.seed = 1977
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.02
		fn.fractal_octaves = 3
		_fog_noise = ImageTexture.create_from_image(fn.get_seamless_image(128, 128))
	sm.set_shader_parameter("noise", _fog_noise)
	_fog.material = sm
	map.add_child(_fog)
	_low_root = Node2D.new()
	_low_root.name = "FloraLow"
	_low_root.z_index = -8
	map.add_child(_low_root)
	var sh: Shader = load("res://shaders/flora_sway.gdshader")
	_mat_low = ShaderMaterial.new()
	_mat_low.shader = sh
	_mat_low.set_shader_parameter("mesh_mode", 1.0)
	_mat_low.set_shader_parameter("px_scale", 1.0)
	_mat_low.set_shader_parameter("noise_tex", DB.floor_noise())
	_mat_tall = ShaderMaterial.new()
	_mat_tall.shader = sh
	_mat_tall.set_shader_parameter("mesh_mode", 0.0)
	_mat_tall.set_shader_parameter("px_scale", _sp_k)
	_mat_tall.set_shader_parameter("noise_tex", DB.floor_noise())
	_wind = float(DB.weather(map.weather).get("wind", 0.7))
	_mat_low.set_shader_parameter("wind", _wind)
	_mat_tall.set_shader_parameter("wind", _wind)

# ---------------------------------------------------------------- growing
func _tile_seed(x: int, y: int, salt: int) -> int:
	return hash(Vector4i(x, y, _seed, salt))

func _fog_at(d: float) -> float:
	return smoothstep(FOG0, FOG1, d)

func _at_sea(x: int, y: int) -> bool:
	## Beyond an edge of the map that the tide covers (scripts/world/ext/tide.gd): sand under water, and nothing takes root.
	if _tide.is_empty() or _tide.size() < map.h: return false
	return String(_tide[clampi(y, 0, map.h - 1)]).unicode_at(clampi(x, 0, map.w - 1)) != 126

func _gen_tile(x: int, y: int, out: Array) -> void:
	## Appends the plants of one tile: [screen y, screen x, sprite, scale, flip, r, g, b, ysort (0/1), alpha, set name, lift].
	var w := map.w
	var inside := x >= 0 and y >= 0 and x < w and y < map.h
	var ft: String
	var near := 0
	var wear := 0.0
	if inside:
		var i := y * w + x
		if _ok[i] == 0: return
		ft = map.floor_type[i]
		near = _near[i]
		wear = _wear[i]
	else:
		if x < -PLANT_REACH or y < -PLANT_REACH or x >= w + PLANT_REACH or y >= map.h + PLANT_REACH or _at_sea(x, y): return
		ft = _ext_ft[(y + PAD) * _ew + x + PAD]
		if _roads.has(ft): wear = 0.8
	var ents: Array = _by_floor.get(ft, _empty)
	if ents.is_empty(): return
	_rng.seed = _tile_seed(x, y, 1)
	for e in ents:
		var sd: Dictionary = e[0]
		var lam: float = e[1]
		var tint: Color = e[2]
		var clump: float = sd["clump"]
		if clump > 0.0:
			lam *= clampf(1.0 + clump * 2.6 * _noise.get_noise_3d(float(x), float(y), sd["z"]), 0.0, 2.6)
		if near != 0: lam *= 1.0 + float(sd["wall"])
		lam *= 1.0 - 0.92 * wear
		var n := 0
		if sd["grid"]:
			n = 1 if _rng.randf() < lam else 0
		else:
			n = int(lam)
			if _rng.randf() < lam - float(n): n += 1
		for k in n:
			var ox := _rng.randf()
			var oy := _rng.randf()
			var r_var := _rng.randf() * float(sd["total"])
			var r_sc := _rng.randf()
			var r_flip := _rng.randf()
			var r_v := _rng.randf()
			var r_h := _rng.randf()
			if sd["grid"]:
				ox = 0.5; oy = 0.5
			else:
				# weeds gather at the foot of walls and fences
				if near & 8: ox *= 0.6
				elif near & 2: ox = 1.0 - (1.0 - ox) * 0.6
				if near & 1: oy *= 0.6
				elif near & 4: oy = 1.0 - (1.0 - oy) * 0.6
			var ids: PackedInt32Array = sd["ids"]
			var cum: PackedFloat32Array = sd["cum"]
			var vi := 0
			while vi < cum.size() - 1 and r_var > cum[vi]: vi += 1
			var si := ids[vi]
			var sc: float = lerpf(sd["s0"], sd["s1"], r_sc)
			var fx := float(x) + ox
			var fy := float(y) + oy
			var ysort := 0
			if _sp_h[si] * sc >= TALL: ysort = 1
			# right in front of a wall or a solid thing: must be drawn over its foot, so it joins the y-sorted layer
			# (not the wide patches of sward: they lie on the ground, and would hide half a fallen trunk)
			elif _sp_size[si].x * sc > 76.0 and _sp_h[si] * sc < 0.36: pass
			elif ((near & 8) and ox < 0.55) or ((near & 1) and oy < 0.55) or ((near & 16) and ox < 0.45 and oy < 0.45): ysort = 1
			# a big thing is cut into upright strips, each sorted where its foot is; beside its front corner the foot runs on towards the camera,
			# so blades that reach that far would be cut off straight. `lift`: how much further in front the plant is sorted.
			var lift := 0.0
			if ysort == 1 and near & 25:
				var fl: bool = not (sd["noflip"] or r_flip < 0.5)
				var ra: float = (_sp_size[si].x - _sp_anchor[si].x) * sc
				var la: float = _sp_anchor[si].x * sc
				if fl:
					var q := ra
					ra = la
					la = q
				if near & 17: lift = maxf(lift, ra * 0.5 - 48.0 * oy)
				if near & 24: lift = maxf(lift, la * 0.5 - 48.0 * ox)
				lift = minf(lift, 30.0)
			var alpha := 1.0
			if not inside:
				var d := edge_dist(fx, fy)
				alpha = 1.0 - _fog_at(d)
				if alpha < 0.06: continue
			var v := 0.86 + 0.22 * r_v
			out.append([(fx + fy) * 24.0, (fx - fy) * 48.0, si, sc, 0.0 if (sd["noflip"] or r_flip < 0.5) else 1.0,
				v * (0.97 + 0.06 * r_h) * tint.r, v * tint.g, v * (1.03 - 0.06 * r_h) * tint.b, ysort, alpha, sd["name"], lift])

func plants_at(x: int, y: int) -> Array:
	## The plants of one tile as dictionaries (tests, tools): {set, sprite, x, y (tile coordinates), scale, flip, tall, h}.
	var raw: Array = []
	if active: _gen_tile(x, y, raw)
	var out: Array = []
	for p in raw:
		var a: float = float(p[1]) / 48.0
		var b: float = float(p[0]) / 24.0
		out.append({"set": p[10], "sprite": _sp_name[int(p[2])], "x": (a + b) * 0.5, "y": (b - a) * 0.5, "scale": p[3], "flip": p[4] > 0.5,
			"tall": int(p[8]) == 1, "h": _sp_h[int(p[2])] * float(p[3])})
	return out

func _gen_objects(x: int, y: int, out: Array) -> void:
	## Trees, bushes and rocks of one tile beyond the edge: [kind, prop id, scale, alpha].
	var dx := maxi(-x, x - (map.w - 1)) if (x < 0 or x >= map.w) else 0
	var dy := maxi(-y, y - (map.h - 1)) if (y < 0 or y >= map.h) else 0
	var d := maxi(dx, dy)
	if d < 2 or d > PLANT_REACH or _at_sea(x, y): return
	for rr in _rock:
		if (rr as Rect2i).has_point(Vector2i(x, y)): return
	var ft := floor_at(x, y)
	if ft == "" or _roads.has(ft) or ft == "water" or ft == "toxic": return
	var alpha := 1.0 - _fog_at(float(d) + 0.5)
	if alpha < 0.08: return
	_rng.seed = _tile_seed(x, y, 2)
	var r := _rng.randf()
	var grove := smoothstep(-0.15, 0.45, _noise.get_noise_3d(x * 0.9, y * 0.9, 311.0))
	var lm := 1.0 if level == 2 else (0.6 if level == 1 else 0.35)
	var acc := 0.0
	for kind in ["trees", "bushes", "rocks"]:
		var o: Dictionary = _objs.get(kind, {})
		if o.is_empty() or (o["ids"] as Array).is_empty(): continue
		var p: float = float(o["density"]) * lm * (1.3 if kind != "trees" else (0.25 + 2.2 * grove))
		acc += p
		if r < acc:
			var pick := _rng.randf() * float(o["total"])
			var ids: Array = o["ids"]
			var cum: Array = o["cum"]
			var i := 0
			while i < cum.size() - 1 and pick > float(cum[i]): i += 1
			out.append([kind, ids[i], 0.88 + 0.24 * _rng.randf(), alpha])
			return

# ---------------------------------------------------------------- chunks
func _make_chunks() -> void:
	_cw = int(ceil(float(_ew) / CH))
	_chh = int(ceil(float(_eh) / CH))
	_chunks.clear()
	_order.clear()
	for cy in _chh:
		for cx in _cw:
			var x0 := cx * CH - PAD
			var y0 := cy * CH - PAD
			var r := Rect2(Vector2((x0 - (y0 + CH)) * 48.0, (x0 + y0) * 24.0), Vector2(CH * 96.0, CH * 48.0))
			_chunks.append({"cx": cx, "cy": cy, "x0": x0, "y0": y0, "rect": r.grow_individual(140.0, 660.0, 140.0, 40.0), "low": null, "tall": null, "built": false, "on": false})
			_order.append(_chunks.size() - 1)
	_order.sort_custom(func(a, b):
		var ca: Dictionary = _chunks[a]
		var cb: Dictionary = _chunks[b]
		var sa: int = int(ca["cx"]) + int(ca["cy"])
		var sb: int = int(cb["cx"]) + int(cb["cy"])
		return sa < sb or (sa == sb and int(ca["cx"]) < int(cb["cx"])))
	# the low meshes are children in back to front order, so a chunk never paints over the one in front of it
	for i in _order:
		var mi := MeshInstance2D.new()
		mi.texture = _atlas
		mi.material = _mat_low
		mi.visible = false
		_low_root.add_child(mi)
		_chunks[i]["low"] = mi

func _free_chunks() -> void:
	for c in _chunks:
		if c["low"] != null and is_instance_valid(c["low"]): c["low"].queue_free()
		if c["tall"] != null and is_instance_valid(c["tall"]): c["tall"].queue_free()
	_chunks.clear()
	_order.clear()
	_pending.clear()

func build_all() -> void:
	## Builds every chunk now (tests, measurements). In play chunks are built as they come near the screen.
	if not active: return
	for i in _chunks.size():
		if not _chunks[i]["built"]: _build_chunk(i)

func _build_chunk(ci: int) -> void:
	var c: Dictionary = _chunks[ci]
	c["built"] = true
	_n_built += 1
	var x0: int = c["x0"]
	var y0: int = c["y0"]
	var plants: Array = []
	var objs: Array = []        # [x, y, kind, id, scale, alpha]
	var w := map.w
	var h := map.h
	for y in range(y0, y0 + CH):
		for x in range(x0, x0 + CH):
			if _by_floor.size() > 0: _gen_tile(x, y, plants)
			if x < 0 or y < 0 or x >= w or y >= h:
				var o: Array = []
				_gen_objects(x, y, o)
				if o.size() > 0: objs.append([x, y, o[0][0], o[0][1], o[0][2], o[0][3]])
	if plants.is_empty() and objs.is_empty(): return
	plants.sort()               # arrays compare element by element: back to front by screen y
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var tall: Node2D = null
	var nv := 0
	for p in plants:
		var si: int = p[2]
		var sc: float = p[3]
		var flip: bool = p[4] > 0.5
		var pos := Vector2(p[1], p[0])
		var anc: Vector2 = _sp_anchor[si]
		var size: Vector2 = _sp_size[si]
		if int(p[8]) == 1:
			if tall == null: tall = _tall_node(c)
			var s := Sprite2D.new()
			s.texture = _atlas
			s.centered = false
			s.region_enabled = true
			s.region_rect = _sp_rect[si]
			s.flip_h = flip
			var lift: float = p[11]
			s.position = pos
			s.scale = Vector2(sc / _sp_k, sc / _sp_k)
			s.offset = Vector2(-(size.x - anc.x) if flip else -anc.x, -anc.y) * _sp_k
			s.modulate = Color(p[5], p[6], p[7], p[9])
			s.material = _mat_tall
			if lift > 0.5:                                    # (the shader needs the root at the origin of the sprite)
				var at := Node2D.new()
				at.position = pos + Vector2(0, lift)
				s.position = Vector2(0, -lift)
				at.add_child(s)
				tall.add_child(at)
			else: tall.add_child(s)
			_n_tall += 1
			continue
		var uv: Rect2 = _sp_uv[si]
		var left := pos.x - (size.x - anc.x if flip else anc.x) * sc
		var top := pos.y - anc.y * sc
		var right := left + size.x * sc
		var bottom := top + size.y * sc
		var u0 := uv.position.x
		var u1 := uv.end.x
		if flip:
			u0 = uv.end.x; u1 = uv.position.x
		var hw := clampf(anc.y * sc / 96.0, 0.0, 1.0)         # height of the top edge above the root, for the sway
		verts.append(Vector2(left, top)); verts.append(Vector2(right, top)); verts.append(Vector2(right, bottom)); verts.append(Vector2(left, bottom))
		uvs.append(Vector2(u0, uv.position.y)); uvs.append(Vector2(u1, uv.position.y)); uvs.append(Vector2(u1, uv.end.y)); uvs.append(Vector2(u0, uv.end.y))
		var ct := Color(p[5], p[6], p[7], hw)
		var cb := Color(p[5], p[6], p[7], 0.0)
		cols.append(ct); cols.append(ct); cols.append(cb); cols.append(cb)
		idx.append(nv); idx.append(nv + 1); idx.append(nv + 2); idx.append(nv); idx.append(nv + 2); idx.append(nv + 3)
		nv += 4
		_n_low += 1
	if nv > 0:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		(c["low"] as MeshInstance2D).mesh = m
	var pm: Dictionary = DB.manifests.get("props", {})
	for o in objs:
		var me: Dictionary = pm.get(o[3], {})
		var tex := DB.tex("props/%s.png" % String(o[3]))
		if tex == null or not me.has("anchor"): continue
		if tall == null: tall = _tall_node(c)
		var k := float(me.get("s", 1))
		var sw := 1; var sh := 1
		if me.has("size"):
			sw = int(me["size"][0]); sh = int(me["size"][1])
		var s := Sprite2D.new()
		s.texture = tex
		s.centered = false
		s.position = MapView.w2s(int(o[0]) + sw * 0.5, int(o[1]) + sh * 0.5)
		s.scale = Vector2(float(o[4]) / k, float(o[4]) / k)
		s.offset = -Vector2(me["anchor"][0], me["anchor"][1]) * k
		s.modulate = Color(1, 1, 1, float(o[5]))
		tall.add_child(s)
		if map.ext.has("sky"): map.ext["sky"].cap_prop(s, String(o[3]), k)      # snow lies on it as well
		_n_obj += 1

func _tall_node(c: Dictionary) -> Node2D:
	var n := Node2D.new()
	n.y_sort_enabled = true
	n.visible = c["on"]
	map._ysort.add_child(n)
	c["tall"] = n
	return n

func _update_view() -> void:
	## Shows the chunks near the screen, hides the others, builds what is missing (at once when it is already on
	## screen, otherwise one chunk per frame).
	var vp := map.get_viewport()
	if vp == null: return
	var inv := map.get_global_transform_with_canvas().affine_inverse()
	var view: Rect2 = inv * Rect2(Vector2.ZERO, vp.get_visible_rect().size)
	if _last_view.size != Vector2.ZERO and view.position.distance_to(_last_view.position) < 24.0 and absf(view.size.x - _last_view.size.x) < 8.0:
		_build_pending(1)
		return
	_last_view = view
	var near := view.grow(260.0)
	_pending.clear()
	var c0 := view.get_center()
	for i in _chunks.size():
		var c: Dictionary = _chunks[i]
		var on: bool = near.intersects(c["rect"])
		if on and not c["built"]:
			if view.intersects(c["rect"]): _build_chunk(i)
			else: _pending.append([(c["rect"] as Rect2).get_center().distance_squared_to(c0), i])
		if on != c["on"]:
			c["on"] = on
			if c["low"] != null: c["low"].visible = on
			if c["tall"] != null: c["tall"].visible = on
		elif not on and c["built"] and _chunks.size() > 400 and (c["rect"] as Rect2).get_center().distance_squared_to(c0) > KEEP * KEEP:
			_drop_chunk(c)                                # a wide map: what lies far behind is grown again when somebody comes back
		elif on and c["built"]:
			if c["low"] != null and not c["low"].visible: c["low"].visible = true
			if c["tall"] != null and not c["tall"].visible: c["tall"].visible = true
	_pending.sort()
	_build_pending(1)

func _drop_chunk(c: Dictionary) -> void:
	c["built"] = false
	_n_built -= 1
	(c["low"] as MeshInstance2D).mesh = null
	if c["tall"] != null and is_instance_valid(c["tall"]): c["tall"].queue_free()
	c["tall"] = null

func _build_pending(n: int) -> void:
	while n > 0 and _pending.size() > 0:
		var e: Array = _pending.pop_front()
		var c: Dictionary = _chunks[int(e[1])]
		if c["built"]: continue
		_build_chunk(int(e[1]))
		if c["low"] != null: c["low"].visible = c["on"]
		if c["tall"] != null: c["tall"].visible = c["on"]
		n -= 1
