extends RefCounted
## Procedural wilderness maps for world-map encounters (see docs/WORLD.md).
##   const MapGen = preload("res://scripts/systems/mapgen.gd")
##   G.goto_map(MapGen.prepare(rng_seed, region_id, DB.encounters[enc_id]))      # the usual way
##   var def: Dictionary = MapGen.wilderness(rng_seed, region_id, enc)           # only the definition
## The result is a complete outdoor map definition in the format of data/maps/*.json. Same seed, region and encounter
## give the same map. The generator never executes the encounter's `do` effects; that is the caller's business.
## Every map gets its own id ("wild_<seed>"): MapView.store_state() of the map being left writes into G.state["maps"][its id],
## so two consecutive encounters must never share an id. prepare() takes care of that and drops stale wilderness maps.

const Placement = preload("res://scripts/systems/placement.gd")
const Borders = preload("res://scripts/systems/borders.gd")
const Lakes = preload("res://scripts/systems/lakes.gd")
const EDGE_ID := ["n", "e", "s", "w"]          # edge numbers of this file (0 north, 1 east, 2 south, 3 west) as border ids
const W := 44
const H := 44
const FLOORS := ["dirt", "grass_dry", "mud", "ash", "sand", "rubble", "rock", "gravel", "asphalt", "concrete", "concrete_cracked", "tiles_clinic",
	"tiles_dark", "metal_plate", "metal_grate", "wood_planks", "carpet_red", "cobble", "water", "toxic",
	"grass_lush", "meadow", "forest_floor", "moss", "swamp_mud", "sand_wet", "salt_flat", "heather_ground", "glass_ground", "alpine_rock", "snow",
	"orchard_grass", "farmland", "asphalt_overgrown", "leaf_litter", "deck_steel",
	"mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play"]      # A15: the biome grounds; any other floor id of data/biomes.json gets a key letter too
const WALLS := ["concrete", "brick", "scrap", "plaster", "bunker", "wood", "rock"]
const WALL_CH := "CBSPKWR"
const FLAT := ["water_puddle", "blood_stain", "crater", "bridge_plank"]
const NON_SOLID := ["water_puddle", "blood_stain", "crater", "bridge_plank", "grass_tuft", "mushroom_glow", "bush_dry", "bone_pile", "corpse_bag", "grave_marker"]
## A15: wrecks stand beside the old road, never out in the scatter. Decals only lie on floors that suit them (prefix of the prop id).
const WRECKS := ["car_wreck", "truck_wreck", "t_car"]
const WRECK_KINDS := ["w_wreck_wagon_green", "w_wreck_sedan", "w_wreck_burnt", "w_wreck_wagon_red", "w_wreck_van_yellow", "w_wreck_flipped", "car_wreck", "truck_wreck"]
const DECAL_ON := {
	"overgrowth_cracks": ["asphalt", "asphalt_overgrown", "concrete", "concrete_cracked", "cobble", "dirt", "ash", "gravel", "salt_flat", "glass_ground", "alpine_rock", "rock"],
	"overgrowth_ivy": ["asphalt", "asphalt_overgrown", "concrete", "concrete_cracked", "cobble", "rubble", "gravel", "dirt", "forest_floor", "leaf_litter"],
	"overgrowth_moss": ["asphalt", "asphalt_overgrown", "concrete", "concrete_cracked", "cobble", "rubble", "gravel", "rock", "alpine_rock", "dirt", "mud", "swamp_mud", "sand_wet", "forest_floor", "leaf_litter"],
	"overgrowth_leaves": ["orchard_grass", "meadow", "grass_lush", "dirt", "farmland", "leaf_litter", "asphalt_overgrown", "grass_dry"]}
const LIGHTS := {
	"campfire": {"color": "#ff9a4a", "r": 7, "e": 1.1, "flicker": 0.35, "z": 0.4, "always": true},
	"fire_barrel": {"color": "#ff9a4a", "r": 6, "e": 1.0, "flicker": 0.35, "z": 1.0, "always": true},
	"barrel_toxic": {"color": "#6dff5a", "r": 3.5, "e": 0.7, "flicker": 0.1, "z": 0.6, "always": true},
	"mushroom_glow": {"color": "#5affb0", "r": 2.5, "e": 0.6, "flicker": 0.1, "z": 0.2, "always": true}}

## ground: [base, where the terrain noise is high, where it is low, small specks]. pool: floor of ponds ("" = none), pool_at: noise
## threshold (lower = more water). track: floor of the old road. veg: clustered plants, junk: evenly scattered objects (prop: weight).
const BIOMES := {
	"wasteland": {"ground": ["dirt", "gravel", "ash", "rock"], "pool": "", "pool_at": 1.0, "track": "asphalt", "veg_n": 26, "junk_n": 26,
		"veg": {"tree_dead": 3, "tree_dead_b": 3, "bush_dry": 6, "grass_tuft": 6},
		"junk": {"rock_small": 6, "rock_large": 3, "rubble_pile": 3, "scrap_pile": 3, "car_wreck": 1.5, "truck_wreck": 0.5, "bone_pile": 1.5, "crater": 1.5, "tank_trap": 0.6, "sign_post": 0.5, "barrel": 0.6}},
	"forest": {"ground": ["grass_dry", "dirt", "mud", "grass_dry"], "pool": "water", "pool_at": 0.66, "track": "dirt", "veg_n": 100, "junk_n": 12,
		"veg": {"tree_pine_sick": 10, "tree_dead": 3, "tree_dead_b": 2, "bush_dry": 6, "grass_tuft": 6, "mushroom_glow": 1},
		"junk": {"rock_small": 5, "rock_large": 2, "bone_pile": 1, "water_puddle": 1}},
	"heath": {"ground": ["sand", "grass_dry", "gravel", "rock"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 60, "junk_n": 22,
		"veg": {"bush_dry": 8, "grass_tuft": 10, "tree_dead_b": 1.5},
		"junk": {"rock_small": 6, "rock_large": 3, "crater": 3, "rubble_pile": 1, "bone_pile": 1}},
	"swamp": {"ground": ["mud", "grass_dry", "dirt", "mud"], "pool": "water", "pool_at": 0.3, "track": "dirt", "veg_n": 60, "junk_n": 16,
		"veg": {"tree_dead": 5, "tree_dead_b": 5, "bush_dry": 5, "grass_tuft": 9, "mushroom_glow": 1.5},
		"junk": {"rock_small": 3, "water_puddle": 5, "bone_pile": 1, "fence_wood": 1}},
	"coast": {"ground": ["sand", "gravel", "mud", "rock"], "pool": "water", "pool_at": 0.46, "track": "gravel", "veg_n": 34, "junk_n": 24,
		"veg": {"grass_tuft": 8, "bush_dry": 4, "tree_dead_b": 1},
		"junk": {"rock_small": 6, "rock_large": 3, "scrap_pile": 1.5, "cargo_container": 0.6, "water_puddle": 3, "bone_pile": 1, "car_wreck": 0.5}},
	"ruins": {"ground": ["rubble", "concrete_cracked", "asphalt", "gravel"], "pool": "", "pool_at": 1.0, "track": "asphalt", "veg_n": 16, "junk_n": 44,
		"veg": {"bush_dry": 4, "grass_tuft": 4, "tree_dead": 2},
		"junk": {"rubble_pile": 8, "rubble_large": 5, "car_wreck": 3, "truck_wreck": 1, "scrap_pile": 3, "t_ruin": 1.2, "statue_broken": 0.4, "barricade": 1, "tank_trap": 1, "crater": 2, "t_car": 1}},
	"mountains": {"ground": ["rock", "gravel", "dirt", "rock"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 30, "junk_n": 56,
		"veg": {"tree_pine_sick": 5, "bush_dry": 4, "grass_tuft": 4, "tree_dead_b": 1},
		"junk": {"rock_large": 8, "rock_small": 8, "rubble_pile": 1, "bone_pile": 1}},
	"snowfield": {"ground": ["snow", "rock", "gravel", "snow"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 20, "junk_n": 34,
		"veg": {"tree_pine_sick": 5, "tree_dead_b": 1},
		"junk": {"rock_large": 6, "rock_small": 6, "bone_pile": 1}},
	"plains": {"ground": ["grass_dry", "dirt", "gravel", "grass_dry"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 48, "junk_n": 16,
		"veg": {"grass_tuft": 12, "bush_dry": 6, "tree_dead": 1.5, "tree_dead_b": 1.5},
		"junk": {"rock_small": 5, "rock_large": 1, "fence_wood": 2, "car_wreck": 0.8, "bone_pile": 1, "scrap_pile": 1, "sign_post": 0.5, "windmill_small": 0.25}},
	"deadzone": {"ground": ["ash", "dirt", "rubble", "gravel"], "pool": "toxic", "pool_at": 0.5, "track": "asphalt", "veg_n": 26, "junk_n": 32,
		"veg": {"tree_dead": 5, "tree_dead_b": 5, "mushroom_glow": 2, "bush_dry": 1},
		"junk": {"rock_small": 4, "crater": 4, "bone_pile": 3, "barrel_toxic": 1.5, "car_wreck": 1.5, "truck_wreck": 0.6, "rubble_pile": 3, "tank_trap": 1, "grave_marker": 0.8}},
	"orchard": {"ground": ["grass_dry", "dirt", "mud", "grass_dry"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 40, "junk_n": 14, "rows": true,
		"veg": {"grass_tuft": 10, "bush_dry": 5},
		"junk": {"rock_small": 3, "fence_wood": 3, "crate": 0.7, "bone_pile": 0.6, "sack_pile": 0.5}},
	"overgrown": {"ground": ["asphalt", "grass_dry", "concrete_cracked", "rubble"], "pool": "", "pool_at": 1.0, "track": "asphalt_overgrown", "veg_n": 60, "junk_n": 22,
		"veg": {"bush_dry": 6, "grass_tuft": 10, "tree_dead": 1},
		"junk": {"rubble_pile": 4, "car_wreck": 4, "scrap_pile": 1.5, "sign_post": 0.6, "w_streetlamp_broken": 1, "barricade": 0.5, "w_newsbox": 0.3, "tank_trap": 0.4}}}

# ---------------------------------------------------------------- hex helpers (same grid as MapView)
static func neighbors(hx: Vector2i) -> Array:
	var o := hx.y & 1
	return [Vector2i(hx.x + 1, hx.y), Vector2i(hx.x - 1, hx.y), Vector2i(hx.x - 1 + o, hx.y - 1), Vector2i(hx.x + o, hx.y - 1), Vector2i(hx.x - 1 + o, hx.y + 1), Vector2i(hx.x + o, hx.y + 1)]

static func hex_dist(a: Vector2i, b: Vector2i) -> int:
	var ax := a.x - (a.y - (a.y & 1)) / 2
	var bx := b.x - (b.y - (b.y & 1)) / 2
	var dx := ax - bx
	var dz := a.y - b.y
	return maxi(maxi(absi(dx), absi(dz)), absi(dx + dz))

static func _inside(t: Vector2i) -> bool: return t.x >= 0 and t.y >= 0 and t.x < W and t.y < H

static func prop_size(prop: String, r: int) -> Vector2i:
	var man: Dictionary = DB.manifests["props"]
	var n := prop + "_r" if r == 1 and man.has(prop + "_r") else prop
	var s: Array = man.get(n, {}).get("size", [1, 1])
	return Vector2i(int(s[0]), int(s[1]))

static func flood(blocked: PackedByteArray, from: Vector2i) -> Dictionary:
	## All tiles reachable from `from` over free hexes.
	var seen := {}
	if not _inside(from) or blocked[from.y * W + from.x] == 1: return seen
	seen[from] = true
	var q: Array = [from]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		for n in neighbors(cur):
			if _inside(n) and not seen.has(n) and blocked[n.y * W + n.x] == 0:
				seen[n] = true
				q.append(n)
	return seen

static func _pick(rng: RandomNumberGenerator, table: Dictionary) -> String:
	var total := 0.0
	for k in table: total += float(table[k])
	var r := rng.randf() * total
	for k in table:
		r -= float(table[k])
		if r <= 0.0: return k
	return table.keys()[0] if not table.is_empty() else ""

static func _trail(rng: RandomNumberGenerator, a: Vector2, b: Vector2, wobble: float) -> Array:
	## Meandering, 4-connected line of tiles from a to b (4-connected tiles are always connected on the hex grid).
	var out: Array = []
	var d := b - a
	var n := int(maxf(absf(d.x), absf(d.y)) * 4.0) + 1
	var perp := Vector2(-d.y, d.x).normalized()
	var ph := rng.randf() * TAU
	var k := 1.0 + rng.randf() * 1.5
	var prev := Vector2i(-99, -99)
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t) + perp * sin(t * PI) * sin(t * PI * k + ph) * wobble
		var c := Vector2i(clampi(int(round(p.x)), 0, W - 1), clampi(int(round(p.y)), 0, H - 1))
		if c == prev: continue
		if prev.x != -99 and c.x != prev.x and c.y != prev.y: out.append(Vector2i(prev.x, c.y))
		out.append(c)
		prev = c
	return out

# ---------------------------------------------------------------- the generator
static func prepare(rng_seed: int, region_id: String, enc: Dictionary) -> String:
	## Generates a wilderness map, stores it in the game state and returns its map id for G.goto_map(id).
	var def := country(rng_seed, region_id, enc)
	var cur := String(G.state.get("map", ""))
	if String(def["id"]) == cur: def["id"] = cur + "b"
	var maps: Dictionary = G.state["maps"]
	for k in maps.keys():
		if String(k).begins_with("wild_") and k != cur: maps.erase(k)       # the one being left is dropped on the next call
	maps[def["id"]] = {"def": def}
	return def["id"]

static func country(rng_seed: int, region_id: String, enc: Dictionary) -> Dictionary:
	## The map the player walks on: wilderness() is its heart with the encounter, the land around it comes from Outland.
	var e2 := enc.duplicate(true)
	e2["no_border"] = true                           # edges are closed when the map has its full size
	var def := wilderness(rng_seed, region_id, e2)
	var bd := biome_data(region_id, enc)
	load("res://scripts/systems/outland.gd").for_wild(def, enc, rng_seed)
	Borders.for_site(def, rng_seed, bd)
	return def

static func wilderness(rng_seed: int, region_id: String, enc: Dictionary) -> Dictionary:
	var def := _build(rng_seed, region_id, enc, false)
	if not def.get("ok", false): def = _build(rng_seed, region_id, enc, true)     # bare fallback: no solid scatter, no ponds
	def.erase("ok")
	Placement.tidy(def, false, false)      # no tree on the trail or in front of a signpost (plants only: nothing moves)
	def["tidy"] = true
	return def

static func _build(rng_seed: int, region_id: String, enc: Dictionary, bare: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var region: Dictionary = DB.regions.get(region_id, {})
	var biome_id: String = enc.get("biome", region.get("biome", "wasteland"))
	if not BIOMES.has(biome_id): biome_id = "wasteland"
	var B: Dictionary = BIOMES[biome_id]
	var BD: Dictionary = biome_data(region_id, enc)             # A15: nature comes from data/biomes.json (ground, water, trees, bushes, rocks, decals)
	var ground: Array = BD["ground"]
	var man: Dictionary = DB.manifests["props"]
	var kind: String = enc.get("kind", "hostile")

	var noise := []
	for f in [0.055, 0.17, 0.075, 0.085]:
		var nz := FastNoiseLite.new()
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.seed = int(rng.randi() & 0x7fffffff)
		nz.frequency = f
		noise.append(nz)

	# --- spawn near one edge, facing into the map
	var edge := rng.randi() % 4                     # 0 north (y = 0), 1 east, 2 south, 3 west
	var along := rng.randi_range(13, W - 14)
	var spawn := [Vector2i(along, 3), Vector2i(W - 4, along), Vector2i(along, H - 4), Vector2i(3, along)][edge] as Vector2i
	var gate := [Vector2i(along, 0), Vector2i(W - 1, along), Vector2i(along, H - 1), Vector2i(0, along)][edge] as Vector2i
	var mid := Vector2i(W / 2 + rng.randi_range(-5, 5), H / 2 + rng.randi_range(-5, 5))
	var far_along := rng.randi_range(9, W - 10)
	var far := [Vector2i(far_along, H - 1), Vector2i(0, far_along), Vector2i(far_along, 0), Vector2i(W - 1, far_along)][edge] as Vector2i
	var s1 := rng.randi_range(9, W - 10)
	var s2 := rng.randi_range(9, W - 10)
	var side_a := (Vector2i(0, s1) if edge % 2 == 0 else Vector2i(s1, 0)) as Vector2i
	var side_b := (Vector2i(W - 1, s2) if edge % 2 == 0 else Vector2i(s2, H - 1)) as Vector2i

	# --- trails: the old road from the spawn edge across the map, two footpaths to the other edges. They stay free of obstacles.
	var keep := {}
	var road: Array = []
	road.append_array(_trail(rng, Vector2(gate), Vector2(spawn), 0.0))
	road.append_array(_trail(rng, Vector2(spawn), Vector2(mid), 3.0))
	road.append_array(_trail(rng, Vector2(mid), Vector2(far), 4.0))
	# --- borders (scripts/systems/borders.gd): the old road needs its two edges, the other two may be closed by rock,
	# a fence, a line of trees or water. A footpath only leads to an edge that is a way out.
	# enc.no_border: the caller builds on this map and closes its edges itself afterwards (camps, Sites._gen_camp)
	var bplan: Dictionary = {} if bool(enc.get("no_border", false)) else Borders.plan(rng_seed, biome_id, [EDGE_ID[edge], EDGE_ID[(edge + 2) % 4]], true)
	var paths: Array = []
	var path_a: Array = _trail(rng, Vector2(mid), Vector2(side_a), 4.0)
	var path_b: Array = _trail(rng, Vector2(mid), Vector2(side_b), 4.0)
	if not bplan.has("w" if edge % 2 == 0 else "n"): paths.append_array(path_a)
	if not bplan.has("e" if edge % 2 == 0 else "s"): paths.append_array(path_b)
	for t in road: keep[t] = true
	for t in paths: keep[t] = true
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := spawn + Vector2i(dx, dy)
			if _inside(t): keep[t] = true

	# --- where the encounter waits: 14 to 16 hexes from the spawn, so the whole group stays inside 12 to 18
	var cands: Array = []
	for y in range(6, H - 6):
		for x in range(6, W - 6):
			var d := hex_dist(Vector2i(x, y), spawn)
			if d >= 14 and d <= 16: cands.append(Vector2i(x, y))
	var focus: Vector2i = cands[rng.randi() % cands.size()] if cands.size() > 0 else mid
	var link: Array = _trail(rng, Vector2(focus), Vector2(mid), 2.0)
	for t in link: keep[t] = true
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := focus + Vector2i(dx, dy)
			if _inside(t) and hex_dist(t, focus) <= 2: keep[t] = true

	# --- ground
	# The first floor of the biome is the base. Every further floor comes as noise patches whose area follows its weight
	# (the threshold is the matching quantile of the noise over the map), big patches first, specks last.
	var fl: Array = []
	for y in H:
		var row: Array = []
		for x in W: row.append(String(ground[0][0]))
		fl.append(row)
	var gn: Array = []                               # the noise fields, for the land around (scripts/systems/outland.gd)
	var total_w := 0.0
	for g in ground: total_w += float(g[1])
	for gi in range(1, ground.size()):
		var nz: FastNoiseLite = noise[0] if gi <= 2 else (noise[3] if gi == 3 else noise[1])
		var sc := 0.8 if gi <= 2 else (0.7 if gi == 3 else 0.45)      # read coarser than the noise is: patches of ten tiles and more, the last ones of five
		var th := _quantile(nz, 137.0 * gi, -91.0 * gi, float(ground[gi][1]) / maxf(total_w, 0.001), sc)
		gn.append({"s": nz.seed, "f": nz.frequency, "o": nz.fractal_octaves, "k": sc, "dx": 137.0 * gi, "dy": -91.0 * gi, "th": th, "fl": String(ground[gi][0])})
		for y in H:
			for x in W:
				if nz.get_noise_2d((x + 137.0 * gi) * sc, (y - 91.0 * gi) * sc) > th: fl[y][x] = String(ground[gi][0])
	var pool: String = "" if bare else String(BD.get("water", ""))
	if pool != "" and float(BD.get("water_density", 0.0)) > 0.0:
		var pth := _quantile(noise[2], 0.0, 0.0, float(BD["water_density"]))
		gn.append({"s": noise[2].seed, "f": noise[2].frequency, "o": noise[2].fractal_octaves, "th": pth, "fl": pool})
		for y in H:
			for x in W:
				if not keep.has(Vector2i(x, y)) and noise[2].get_noise_2d(x, y) > pth: fl[y][x] = pool
	for be in bplan:                                # a closed edge of water: a shore three to six tiles deep
		if String(bplan[be]) != "water": continue
		for i in W:
			var deep := 3 + int(round((noise[1].get_noise_2d(i * 1.7, 40.0) + 1.0) * 1.5))
			for d in deep:
				var wt: Vector2i = {"n": Vector2i(i, d), "s": Vector2i(i, H - 1 - d), "w": Vector2i(d, i), "e": Vector2i(W - 1 - d, i)}[be]
				if not keep.has(wt): fl[wt.y][wt.x] = "water"
	var track: String = B["track"] if ["asphalt", "asphalt_overgrown"].has(String(B["track"])) else String(BD.get("path", B["track"]))
	for t in road:                                  # a worn double track with gaps
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var q: Vector2i = t + o
			if not _inside(q) or String(fl[q.y][q.x]) == "water": continue
			if o == Vector2i(0, 0) or rng.randf() < 0.7: fl[q.y][q.x] = track
	var footpath := String(BD.get("path", "dirt"))
	for t in paths:                                 # footpaths: trodden ground in the biome's path floor, with gaps
		if String(fl[t.y][t.x]) != "water" and String(fl[t.y][t.x]) != track and rng.randf() < 0.62: fl[t.y][t.x] = footpath

	var blocked := PackedByteArray()
	blocked.resize(W * H); blocked.fill(0)
	var used := {}                                   # tiles taken by any prop or actor
	for y in H:
		for x in W:
			if String(fl[y][x]) == "water": blocked[y * W + x] = 1

	# --- ponds and lakes with modelled banks (scripts/systems/lakes.gd): off the trails, on ground that is nothing else yet
	var lakes: Array = []
	var view := {}
	if not bare and not bool(enc.get("no_border", false)):
		var tight := {}
		for be in bplan: tight[String(be)[0]] = true
		lakes = Lakes.place(rng_seed, BD.get("lakes", {}), W, H, func(t: Vector2i, _k: String) -> bool:
			if not _inside(t) or keep.has(t) or hex_dist(t, spawn) < 5 or hex_dist(t, focus) < 4: return false
			return blocked[t.y * W + t.x] == 0 and String(fl[t.y][t.x]) != "toxic" and String(fl[t.y][t.x]) != track, tight)
		var lt := Lakes.tiles({"lakes": lakes})
		for t: Vector2i in lt:
			used[t] = true
			if lt[t] != ",": blocked[t.y * W + t.x] = 1
			if lt[t] == "~":                          # trees leave the view of the water free: none on the seven tiles in front of it
				for k in range(1, 8):
					for d in [Vector2i(k, k), Vector2i(k + 1, k), Vector2i(k, k + 1)]: view[t + d] = true

	var props: Array = []
	var ctx := {"props": props, "blocked": blocked, "used": used, "keep": keep, "fl": fl, "man": man, "n": 0, "tex": {}, "trees": {}, "view": view}

	# --- focus point: something to stand around
	var has_actors: bool = (enc.get("actors", []) as Array).size() > 0
	var fire := false
	if String(enc.get("focus", "")) == "none":
		pass                                         # animals in the open: nothing man-made to stand around
	elif kind == "merchant":
		fire = _put(ctx, "campfire", focus.x, focus.y, 0, {}, true)
		_put_near(ctx, rng, "tent", focus, 3, 5)
		_put_near(ctx, rng, "crate_large", focus, 2, 3)
		_put_near(ctx, rng, "sack_pile", focus, 2, 3)
		_put_near(ctx, rng, "crate", focus, 2, 3)
	elif kind == "neutral":
		if rng.randf() < 0.65:
			fire = _put(ctx, "campfire", focus.x, focus.y, 0, {}, true)
			if rng.randf() < 0.5: _put_near(ctx, rng, "tent", focus, 3, 5)
		elif not _put_near(ctx, rng, "car_wreck", focus, 3, 5):
			fire = _put(ctx, "campfire", focus.x, focus.y, 0, {}, true)      # no room for a wreck: a fire always fits
	elif kind == "hostile" and has_actors:
		var tags: Array = DB.actors.get(String(enc["actors"][0][0]), {}).get("tags", [])
		if tags.has("human"):
			fire = _put(ctx, "campfire", focus.x, focus.y, 0, {}, true)
			_put_near(ctx, rng, "barricade", focus, 3, 5)
		else:
			_put(ctx, "bone_pile", focus.x, focus.y, 0, {}, true)
			_put_near(ctx, rng, "bone_pile", focus, 1, 3)
	else:                                            # an event or a find: a wreck with something in it
		_put_near(ctx, rng, "truck_wreck" if rng.randf() < 0.4 else "car_wreck", focus, 2, 4)
		_put(ctx, "blood_stain", focus.x, focus.y, 0, {}, true)

	# --- sometimes a small container beside a trail
	var cache_roll := rng.randf()
	if cache_roll < (0.85 if kind == "event" else 0.4):
		var trail_tiles: Array = road + paths + link
		for attempt in 40:
			var k: Vector2i = trail_tiles[rng.randi() % trail_tiles.size()]
			if hex_dist(k, spawn) < 6 or k.x < 2 or k.y < 2 or k.x > W - 3 or k.y > H - 3: continue
			var spot := Vector2i(-1, -1)
			for n in neighbors(k):
				if _free_tile(ctx, n) and not keep.has(n): spot = n; break
			if spot.x < 0: continue
			var good := rng.randf() < 0.2 + 0.05 * float(enc.get("danger", 1))
			var cprop: String = ["footlocker", "crate", "crate_large"][rng.randi() % 3]
			_put(ctx, cprop, spot.x, spot.y, 0, {"name": "Weathered footlocker" if cprop == "footlocker" else "Abandoned crate",
				"container": {"loot": "wl_cache_good" if good else "wl_cache"}}, true)
			break

	# --- scatter
	if not bare:
		# A15: trees, bushes, rocks and decals of the biome. Trees gather in groves (noise) and keep one tile between trunks.
		var area := float((W - 2) * (H - 2))
		var trees: Dictionary = _table(ctx, BD.get("trees", []))
		var n_trees := int(float(BD.get("tree_density", 0.0)) * area)
		if BD.get("tree_rows", false) and not trees.is_empty():      # orchard: fruit trees planted in rows, with gaps where one died
			var ox := rng.randi_range(2, 4)
			var oy := rng.randi_range(2, 4)
			for y in range(oy, H - 2, 4):
				for x in range(ox, W - 2, 3):
					if rng.randf() < 0.72 and n_trees > 0 and _put(ctx, _pick(rng, trees), x, y, 0, {"tint": _leaf_tint(rng)}):
						ctx["trees"][Vector2i(x, y)] = true
						n_trees -= 1
			n_trees = maxi(n_trees, 0) / 3
		if trees.is_empty() and DB.biomes.is_empty():                 # no data/biomes.json: the old built-in vegetation
			_scatter(ctx, rng, noise[3], _table(ctx, _pairs(B["veg"])), int(B["veg_n"]), 0.15, false)
		_scatter(ctx, rng, noise[3], trees, n_trees, 0.12, true)
		_scatter(ctx, rng, noise[3], _table(ctx, BD.get("bushes", [])), int(float(BD.get("bush_density", 0.0)) * area), 0.30, false)
		_scatter(ctx, rng, null, _table(ctx, BD.get("rocks", [])), int(float(BD.get("rock_density", 0.0)) * area), 0.0, false)
		_scatter(ctx, rng, null, _table(ctx, BD.get("decals", [])), int(float(BD.get("decal_density", 0.0)) * area), 0.0, false)
		for e in Lakes.banks(lakes, rng_seed, BD.get("banks", [])):
			ctx["n"] = int(ctx["n"]) + 1
			e["id"] = "g%d" % int(ctx["n"])
			props.append(e)
		var placed := 0
		var tries := 0
		var junk_n := int(B["junk_n"]) * (2 if DB.biomes.is_empty() else 1) / 2      # rocks come from the biome now
		while placed < junk_n and tries < junk_n * 30:
			tries += 1
			var jp := _pick(rng, B["junk"])
			if jp == "rock_large" or jp == "rock_small":      # of the stone of this region
				var own := "rk_%s_%s" % [BD.get("stone", "oed"), ("abg" if jp == "rock_large" else "cdeeff")[rng.randi() % (3 if jp == "rock_large" else 6)]]
				if man.has(own): jp = own
			if WRECKS.has(jp):
				if _put_wreck(ctx, rng, road, spawn): placed += 1
			elif _put(ctx, jp, rng.randi_range(1, W - 3), rng.randi_range(1, H - 3), rng.randi() % 2): placed += 1

	# --- reachability: the spawn must reach all four edges and the focus
	blocked = ctx["blocked"]
	var reach := flood(blocked, spawn)
	var ok := reach.has(spawn)
	for e in 4:
		if bplan.has(EDGE_ID[e]): continue           # a closed edge is no way out
		var hit := false
		for i in W:
			var t := [Vector2i(i, 0), Vector2i(W - 1, i), Vector2i(i, H - 1), Vector2i(0, i)][e] as Vector2i
			if reach.has(t): hit = true; break
		if not hit: ok = false
	var focus_ok := false
	for n in neighbors(focus):
		if reach.has(n): focus_ok = true
	if not focus_ok: ok = false

	# --- the encounter's actors: a loose group around the focus
	var actors: Array = []
	var missing: Array = []
	var want: Array = []
	for e in enc.get("actors", []):
		var tpl := String(e[0])
		var n = e[1] if e.size() > 1 else 1
		if n is Array: n = rng.randi_range(int(n[0]), int(n[1]))
		if not DB.actors.has(tpl):
			if not missing.has(tpl): missing.append(tpl)
			continue
		for i in int(n):
			if want.size() < 12: want.append([tpl, String(e[2]) if e.size() > 2 else String(enc.get("team", ""))])
	var radius := 2
	var spots: Array = []
	while radius <= 6:
		spots.clear()
		for dy in range(-radius, radius + 1):
			for dx in range(-radius - 1, radius + 2):
				var t := focus + Vector2i(dx, dy)
				if not reach.has(t) or used.has(t): continue
				var ds := hex_dist(t, spawn)
				if hex_dist(t, focus) <= radius and ds >= 12 and ds <= 18: spots.append(t)
		if spots.size() >= want.size() * 2: break
		radius += 1
	for i in range(spots.size() - 1, 0, -1):         # deterministic shuffle
		var j := rng.randi_range(0, i)
		var tmp = spots[i]; spots[i] = spots[j]; spots[j] = tmp
	if spots.size() < want.size(): ok = false
	for i in mini(want.size(), spots.size()):
		var t: Vector2i = spots[i]
		var tags: Array = DB.actors[want[i][0]].get("tags", [])
		var ad := {"id": "enc%d" % (i + 1), "tpl": want[i][0], "x": t.x, "y": t.y, "face": rng.randi() % 8}
		if String(want[i][1]) != "": ad["team"] = want[i][1]
		if not tags.has("merchant"): ad["wander"] = 3 if tags.has("animal") else 2
		actors.append(ad)
		used[t] = true

	# --- output in the format of data/maps/*.json
	var letters := "abcdefghijklmnopqrstuvwxyz"
	var floor_key := {}
	var wall_key := {}
	var code := {}
	letters += "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	var all_floors: Array = FLOORS.duplicate()
	for y in H:
		for x in W:
			if not all_floors.has(String(fl[y][x])): all_floors.append(String(fl[y][x]))
	for i in mini(all_floors.size(), letters.length()):
		floor_key[letters[i]] = all_floors[i]
		code[all_floors[i]] = letters[i]
	for i in WALLS.size(): wall_key[WALL_CH[i]] = WALLS[i]
	var rows: Array = []
	var wrows: Array = []
	for y in H:
		var s := ""
		for x in W: s += String(code.get(String(fl[y][x]), "a"))
		rows.append(s)
		wrows.append(".".repeat(W))
	var weather: Array = region.get("weather", BD.get("weather", ["overcast", "overcast", "clear", "ash", "fog", "rain"]))
	if enc.has("biome") and BD.has("weather"): weather = BD["weather"]      # a place with its own biome has that biome's weather
	var out := {"ok": ok, "id": "wild_%d" % (rng_seed & 0x7fffffff), "name": String(enc.get("title", "Wilderness")), "w": W, "h": H, "outdoor": true, "music": "wasteland", "amb": "wind",
		"region": region_id, "weather": weather.duplicate(), "spawn_face": [2, 4, 6, 0][edge], "generated": true, "seed": rng_seed, "biome": biome_id,
		"kind": kind, "focus": [focus.x, focus.y], "campfire": fire, "missing_actors": missing,
		"floor_key": floor_key, "floor": rows, "wall_key": wall_key, "walls": wrows, "zones": [], "props": props, "actors": actors,
		"exits": [{"x": 0, "y": 0, "w": W, "h": 1, "to": "world", "name": "North"}, {"x": 0, "y": H - 1, "w": W, "h": 1, "to": "world", "name": "South"},
			{"x": 0, "y": 1, "w": 1, "h": H - 2, "to": "world", "name": "West"}, {"x": W - 1, "y": 1, "w": 1, "h": H - 2, "to": "world", "name": "East"}],
		"spawns": {"default": [spawn.x, spawn.y]}, "triggers": []}
	if not lakes.is_empty(): out["lakes"] = lakes
	out["gn"] = gn
	out["gbase"] = String(ground[0][0])
	out["ways"] = [{"e": EDGE_ID[(edge + 2) % 4], "p": far_along, "n": 2}, {"e": EDGE_ID[edge], "p": along, "n": 2}]
	out["road_edges"] = [EDGE_ID[edge], EDGE_ID[(edge + 2) % 4]]      # the two edges the road leaves by: they never close
	Borders.apply(out, bplan, rng_seed, BD)
	return out

# ---------------------------------------------------------------- prop placement
static func _free_tile(ctx: Dictionary, t: Vector2i) -> bool:
	if t.x < 1 or t.y < 1 or t.x > W - 2 or t.y > H - 2: return false       # the outermost ring belongs to the exits
	if ctx["used"].has(t) or ctx["blocked"][t.y * W + t.x] == 1: return false
	return true

static func _put(ctx: Dictionary, prop: String, x: int, y: int, r: int, extra := {}, on_keep := false) -> bool:
	## Places a prop if it exists in the manifest and its whole footprint is free. Solid props never go on kept trail tiles.
	var man: Dictionary = ctx["man"]
	if prop == "" or not man.has(prop): return false
	if r == 1 and not man.has(prop + "_r"): r = 0
	# a sprite that is listed but not imported yet would break MapView: leave such props out until they are ready
	var sprite := prop + "_r" if r == 1 else prop
	var tex: Dictionary = ctx["tex"]
	if not tex.has(sprite): tex[sprite] = ResourceLoader.exists("res://assets/props/%s.png" % sprite) or FileAccess.file_exists("res://assets/props/%s.png" % sprite)      # A15: DB.tex reads fresh art from disk in development runs
	if not tex[sprite]: return false
	var size := prop_size(prop, r)
	var dflt: Dictionary = DB.props.get(prop, {})                   # data/props.json: decals are flat, reeds and ferns can be walked through
	var flat: bool = FLAT.has(prop) or dflt.get("flat", false)
	var solid: bool = not NON_SOLID.has(prop) and not flat and dflt.get("solid", true)
	if flat:
		for pre in DECAL_ON:
			if prop.begins_with(pre) and _inside(Vector2i(x, y)) and not (DECAL_ON[pre] as Array).has(String(ctx["fl"][y][x])): return false
	for dy in size.y:
		for dx in size.x:
			var t := Vector2i(x + dx, y + dy)
			if not _free_tile(ctx, t): return false
			if ctx["keep"].has(t) and not on_keep and solid: return false
			if String(ctx["fl"][t.y][t.x]) == "toxic" and solid: return false
	ctx["n"] = int(ctx["n"]) + 1
	var pd := {"id": "g%d" % int(ctx["n"]), "prop": prop, "x": x, "y": y}
	if r == 1: pd["r"] = 1
	if flat: pd["flat"] = true
	if not solid: pd["solid"] = false
	if LIGHTS.has(prop): pd["light"] = (LIGHTS[prop] as Dictionary).duplicate()
	pd.merge(extra, true)
	(ctx["props"] as Array).append(pd)
	for dy in size.y:
		for dx in size.x:
			var t := Vector2i(x + dx, y + dy)
			ctx["used"][t] = true
			if solid: ctx["blocked"][t.y * W + t.x] = 1
	return true

static func _put_near(ctx: Dictionary, rng: RandomNumberGenerator, prop: String, c: Vector2i, rmin: int, rmax: int) -> bool:
	## Tries a few spots in a ring around c; the prop must not touch the kept trails.
	for attempt in 24:
		var r := rng.randi() % 2
		var size := prop_size(prop, r)
		var a := rng.randf() * TAU
		var d := rng.randf_range(rmin, rmax)
		var x := c.x + int(round(cos(a) * d)) - size.x / 2
		var y := c.y + int(round(sin(a) * d)) - size.y / 2
		if _put(ctx, prop, x, y, r): return true
	return false

# ---------------------------------------------------------------- A15: biomes (data/biomes.json)
static func biome_data(region_id: String, enc: Dictionary = {}) -> Dictionary:
	## The biome entry for a region (or the encounter's own `biome`) with `id` added. A region may override any biome key in
	## data/regions.json (ground, trees, tree_density, bushes, tint ...): the Ash Plains are plains under a layer of ash.
	## `ground` is always returned as [[floor, weight]..]; the older region form [base, high, low, specks] is converted.
	var region: Dictionary = DB.regions.get(region_id, {})
	var bid: String = enc.get("biome", region.get("biome", "wasteland"))
	if not DB.biomes.has(bid) and not BIOMES.has(bid): bid = "wasteland"
	var bd: Dictionary = (DB.biomes.get(bid, {}) as Dictionary).duplicate(true)
	bd["id"] = bid
	if not enc.has("biome"):
		for k in ["ground", "path", "water", "water_density", "flora", "trees", "tree_density", "tree_rows", "bushes", "bush_density", "rocks", "rock_density",
				"decals", "decal_density", "tint", "fog", "snow", "particles", "night_particles"]:
			if region.has(k): bd[k] = region[k]
	var g: Array = bd.get("ground", [])
	if g.is_empty(): g = BIOMES.get(bid, BIOMES["wasteland"])["ground"]
	if g[0] is String:
		var wts := [50, 22, 18, 10]
		var conv: Array = []
		for i in g.size():
			var found := false
			for c in conv:
				if c[0] == g[i]:
					c[1] += wts[mini(i, 3)]
					found = true
			if not found: conv.append([g[i], wts[mini(i, 3)]])
		g = conv
	bd["ground"] = g
	return bd

static func _quantile(nz: FastNoiseLite, ox: float, oy: float, share: float, sc := 1.0) -> float:
	## The noise value that the top `share` of all map tiles lie above (the noise read at `sc` times the tile grid).
	var vals := PackedFloat32Array()
	vals.resize(W * H)
	for y in H:
		for x in W: vals[y * W + x] = nz.get_noise_2d((x + ox) * sc, (y + oy) * sc)
	vals.sort()
	return vals[clampi(int((1.0 - clampf(share, 0.0, 0.95)) * W * H), 0, W * H - 1)]

static func _pairs(d: Dictionary) -> Array:
	var out: Array = []
	for k in d: out.append([k, d[k]])
	return out

static func _table(ctx: Dictionary, pairs: Array) -> Dictionary:
	## [[prop, weight]..] -> {prop: weight} with the props that exist in the manifest.
	var tb := {}
	for e in pairs:
		if (ctx["man"] as Dictionary).has(String(e[0])): tb[String(e[0])] = float(e[1])
	return tb

static func _leaf_tint(rng: RandomNumberGenerator) -> String:
	## A slightly different brightness and warmth for every tree, so a grove is not a row of copies.
	var v := rng.randf_range(0.9, 1.0)
	return "#" + Color(v, v * rng.randf_range(0.97, 1.0), v * rng.randf_range(0.9, 1.0)).to_html(false)

static func _scatter(ctx: Dictionary, rng: RandomNumberGenerator, nz, table: Dictionary, n: int, bias: float, spaced: bool) -> int:
	## Places n props from a weighted table on random free tiles. With a noise they gather in groves; `spaced` (trees)
	## keeps the eight tiles around every trunk free of other trunks and gives each tree its own tint.
	if table.is_empty() or n <= 0: return 0
	var placed := 0
	var tries := 0
	while placed < n and tries < n * 30:
		tries += 1
		var x := rng.randi_range(1, W - 2)
		var y := rng.randi_range(1, H - 2)
		if nz != null:
			var dens := clampf((float(nz.get_noise_2d(x, y)) + bias) * 2.2, 0.04, 1.0)
			if rng.randf() > dens: continue
		if spaced:
			if (ctx["view"] as Dictionary).has(Vector2i(x, y)): continue
			var near := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if (ctx["trees"] as Dictionary).has(Vector2i(x + dx, y + dy)): near = true
			if near: continue
		var prop := _pick(rng, table)
		var extra := {}
		if spaced: extra["tint"] = _leaf_tint(rng)
		if _put(ctx, prop, x, y, 0, extra):
			placed += 1
			if spaced: ctx["trees"][Vector2i(x, y)] = true
	return placed

static func _put_wreck(ctx: Dictionary, rng: RandomNumberGenerator, road: Array, spawn: Vector2i) -> bool:
	## A wreck stands where it was left: on the verge of the old road, away from the spawn.
	var kinds: Array = []
	for k in WRECK_KINDS:
		if (ctx["man"] as Dictionary).has(k): kinds.append(k)
	if kinds.is_empty() or road.is_empty(): return false
	for attempt in 16:
		var k: Vector2i = road[rng.randi() % road.size()]
		if hex_dist(k, spawn) < 7: continue
		var prop: String = kinds[rng.randi() % kinds.size()]
		var r := rng.randi() % 2
		var size := prop_size(prop, r)
		var x := k.x + rng.randi_range(-size.x - 1, 2)
		var y := k.y + rng.randi_range(-size.y - 1, 2)
		if _put(ctx, prop, x, y, r): return true
	return false
