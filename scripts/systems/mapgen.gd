extends RefCounted
## Procedural wilderness maps for world-map encounters (see docs/WORLD.md).
##   const MapGen = preload("res://scripts/systems/mapgen.gd")
##   G.goto_map(MapGen.prepare(rng_seed, region_id, DB.encounters[enc_id]))      # the usual way
##   var def: Dictionary = MapGen.wilderness(rng_seed, region_id, enc)           # only the definition
## The result is a complete outdoor map definition in the format of data/maps/*.json. Same seed, region and encounter
## give the same map. The generator never executes the encounter's `do` effects; that is the caller's business.
## Every map gets its own id ("wild_<seed>"): MapView.store_state() of the map being left writes into G.state["maps"][its id],
## so two consecutive encounters must never share an id. prepare() takes care of that and drops stale wilderness maps.

const W := 44
const H := 44
const FLOORS := ["dirt", "grass_dry", "mud", "ash", "sand", "rubble", "rock", "gravel", "asphalt", "concrete", "concrete_cracked", "tiles_clinic",
	"tiles_dark", "metal_plate", "metal_grate", "wood_planks", "carpet_red", "cobble", "water", "toxic"]
const WALLS := ["concrete", "brick", "scrap", "plaster", "bunker", "wood", "rock"]
const WALL_CH := "CBSPKWR"
const FLAT := ["water_puddle", "blood_stain", "crater", "bridge_plank"]
const NON_SOLID := ["water_puddle", "blood_stain", "crater", "bridge_plank", "grass_tuft", "mushroom_glow", "bush_dry", "bone_pile", "corpse_bag", "grave_marker"]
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
	"plains": {"ground": ["grass_dry", "dirt", "gravel", "grass_dry"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 48, "junk_n": 16,
		"veg": {"grass_tuft": 12, "bush_dry": 6, "tree_dead": 1.5, "tree_dead_b": 1.5},
		"junk": {"rock_small": 5, "rock_large": 1, "fence_wood": 2, "car_wreck": 0.8, "bone_pile": 1, "scrap_pile": 1, "sign_post": 0.5, "windmill_small": 0.25}},
	"deadzone": {"ground": ["ash", "dirt", "rubble", "gravel"], "pool": "toxic", "pool_at": 0.5, "track": "asphalt", "veg_n": 26, "junk_n": 32,
		"veg": {"tree_dead": 5, "tree_dead_b": 5, "mushroom_glow": 2, "bush_dry": 1},
		"junk": {"rock_small": 4, "crater": 4, "bone_pile": 3, "barrel_toxic": 1.5, "car_wreck": 1.5, "truck_wreck": 0.6, "rubble_pile": 3, "tank_trap": 1, "grave_marker": 0.8}},
	"orchard": {"ground": ["grass_dry", "dirt", "mud", "grass_dry"], "pool": "", "pool_at": 1.0, "track": "dirt", "veg_n": 40, "junk_n": 14, "rows": true,
		"veg": {"grass_tuft": 10, "bush_dry": 5},
		"junk": {"rock_small": 3, "fence_wood": 3, "crate": 0.7, "bone_pile": 0.6, "sack_pile": 0.5}}}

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
	var def := wilderness(rng_seed, region_id, enc)
	var cur := String(G.state.get("map", ""))
	if String(def["id"]) == cur: def["id"] = cur + "b"
	var maps: Dictionary = G.state["maps"]
	for k in maps.keys():
		if String(k).begins_with("wild_") and k != cur: maps.erase(k)       # the one being left is dropped on the next call
	maps[def["id"]] = {"def": def}
	return def["id"]

static func wilderness(rng_seed: int, region_id: String, enc: Dictionary) -> Dictionary:
	var def := _build(rng_seed, region_id, enc, false)
	if not def.get("ok", false): def = _build(rng_seed, region_id, enc, true)     # bare fallback: no solid scatter, no ponds
	def.erase("ok")
	return def

static func _build(rng_seed: int, region_id: String, enc: Dictionary, bare: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var region: Dictionary = DB.regions.get(region_id, {})
	var biome_id: String = enc.get("biome", region.get("biome", "wasteland"))
	if not BIOMES.has(biome_id): biome_id = "wasteland"
	var B: Dictionary = BIOMES[biome_id]
	var ground: Array = region["ground"] if region.has("ground") and not enc.has("biome") else B["ground"]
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
	var paths: Array = []
	paths.append_array(_trail(rng, Vector2(mid), Vector2(side_a), 4.0))
	paths.append_array(_trail(rng, Vector2(mid), Vector2(side_b), 4.0))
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
	var fl: Array = []
	for y in H:
		var row: Array = []
		for x in W:
			var a: float = noise[0].get_noise_2d(x, y)
			var b: float = noise[1].get_noise_2d(x, y)
			var ft: String = ground[0]
			if a > 0.2: ft = ground[1]
			elif a < -0.3: ft = ground[2]
			if b > 0.5 and ground.size() > 3: ft = ground[3]
			if not bare and String(B["pool"]) != "" and not keep.has(Vector2i(x, y)) and noise[2].get_noise_2d(x, y) > float(B["pool_at"]): ft = B["pool"]
			row.append(ft)
		fl.append(row)
	var track: String = B["track"]
	for t in road:                                  # a worn double track with gaps
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var q: Vector2i = t + o
			if not _inside(q) or String(fl[q.y][q.x]) == "water": continue
			if o == Vector2i(0, 0) or rng.randf() < 0.7: fl[q.y][q.x] = track
	if biome_id == "swamp" or biome_id == "coast":
		for t in paths:
			if rng.randf() < 0.6: fl[t.y][t.x] = "dirt" if biome_id == "swamp" else "gravel"

	var blocked := PackedByteArray()
	blocked.resize(W * H); blocked.fill(0)
	var used := {}                                   # tiles taken by any prop or actor
	for y in H:
		for x in W:
			if String(fl[y][x]) == "water": blocked[y * W + x] = 1

	var props: Array = []
	var ctx := {"props": props, "blocked": blocked, "used": used, "keep": keep, "fl": fl, "man": man, "n": 0, "tex": {}}

	# --- focus point: something to stand around
	var has_actors: bool = (enc.get("actors", []) as Array).size() > 0
	var fire := false
	if kind == "merchant":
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
		if B.get("rows", false):                     # orchard: fruit trees planted in rows
			var ox := rng.randi_range(2, 4)
			var oy := rng.randi_range(2, 4)
			for y in range(oy, H - 2, 4):
				for x in range(ox, W - 2, 3):
					if rng.randf() < 0.8: _put(ctx, "tree_dead" if rng.randf() < 0.6 else "tree_dead_b", x, y, 0, {"tint": "#d8907a"})
		var placed := 0
		var tries := 0
		while placed < int(B["veg_n"]) and tries < int(B["veg_n"]) * 30:
			tries += 1
			var x := rng.randi_range(1, W - 2)
			var y := rng.randi_range(1, H - 2)
			var dens := clampf((float(noise[3].get_noise_2d(x, y)) + 0.15) * 2.2, 0.04, 1.0)
			if rng.randf() > dens: continue
			if _put(ctx, _pick(rng, B["veg"]), x, y, 0): placed += 1
		placed = 0
		tries = 0
		while placed < int(B["junk_n"]) and tries < int(B["junk_n"]) * 30:
			tries += 1
			if _put(ctx, _pick(rng, B["junk"]), rng.randi_range(1, W - 3), rng.randi_range(1, H - 3), rng.randi() % 2): placed += 1

	# --- reachability: the spawn must reach all four edges and the focus
	blocked = ctx["blocked"]
	var reach := flood(blocked, spawn)
	var ok := reach.has(spawn)
	for e in 4:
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
	for i in FLOORS.size():
		floor_key[letters[i]] = FLOORS[i]
		code[FLOORS[i]] = letters[i]
	for i in WALLS.size(): wall_key[WALL_CH[i]] = WALLS[i]
	var rows: Array = []
	var wrows: Array = []
	for y in H:
		var s := ""
		for x in W: s += String(code.get(String(fl[y][x]), "a"))
		rows.append(s)
		wrows.append(".".repeat(W))
	var weather: Array = region.get("weather", ["overcast", "overcast", "clear", "ash", "fog", "rain"])
	return {"ok": ok, "id": "wild_%d" % (rng_seed & 0x7fffffff), "name": String(enc.get("title", "Wilderness")), "w": W, "h": H, "outdoor": true, "music": "wasteland", "amb": "wind",
		"region": region_id, "weather": weather.duplicate(), "spawn_face": [2, 4, 6, 0][edge], "generated": true, "seed": rng_seed, "biome": biome_id,
		"kind": kind, "focus": [focus.x, focus.y], "campfire": fire, "missing_actors": missing,
		"floor_key": floor_key, "floor": rows, "wall_key": wall_key, "walls": wrows, "zones": [], "props": props, "actors": actors,
		"exits": [{"x": 0, "y": 0, "w": W, "h": 1, "to": "world", "name": "North"}, {"x": 0, "y": H - 1, "w": W, "h": 1, "to": "world", "name": "South"},
			{"x": 0, "y": 1, "w": 1, "h": H - 2, "to": "world", "name": "West"}, {"x": W - 1, "y": 1, "w": 1, "h": H - 2, "to": "world", "name": "East"}],
		"spawns": {"default": [spawn.x, spawn.y]}, "triggers": []}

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
	if not tex.has(sprite): tex[sprite] = ResourceLoader.exists("res://assets/props/%s.png" % sprite)
	if not tex[sprite]: return false
	var size := prop_size(prop, r)
	var solid := not NON_SOLID.has(prop)
	for dy in size.y:
		for dx in size.x:
			var t := Vector2i(x + dx, y + dy)
			if not _free_tile(ctx, t): return false
			if ctx["keep"].has(t) and not on_keep and solid: return false
			if String(ctx["fl"][t.y][t.x]) == "toxic" and solid: return false
	ctx["n"] = int(ctx["n"]) + 1
	var pd := {"id": "g%d" % int(ctx["n"]), "prop": prop, "x": x, "y": y}
	if r == 1: pd["r"] = 1
	if FLAT.has(prop): pd["flat"] = true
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
