extends RefCounted
## World travel rules: distance, speed, time, fuel, discovery and encounter rolls.
## Static functions only, no game state of their own (the world-map window drives them).
## Load with: const Travel = preload("res://scripts/systems/travel.gd")
##
## World positions are map units, 1500x1250, 1.25 per km: pixels of assets/ui/worldmap_zones.png. That picture holds the biome of
## every point (ZONES); tools/art_worldmap.py paints the visible map assets/ui/worldmap.webp from it, and zone_at() gives it to
## whoever builds the map the player arrives in, so the land one clicks on is the land one walks into.
## Terrain classes: plain, hills, forest, ruins, waste, swamp, coast, mountain, snow, water.
## Vehicle definition (data/vehicles.json): {name, desc, speed (km/h on good ground), fuel_per_100km (litres),
##   tank (litres), cargo (kg bonus), seats, terrain {class: speed factor, 0 = cannot drive there},
##   regions? [region ids it is limited to], water? (may cross the sea), encounter_mult?, flee_bonus?}

const PX_PER_KM := 1.25
const MAP_SIZE := Vector2(1500, 1250)
const MAP_MARGIN := 24.0
const WALK_KMH := 4.0
const STEP_KM := 5.0             # one "stretch of road": an encounter is rolled once per stretch
const ARRIVE_PX := 5.0           # standing this close to a location counts as being there
const TERRAIN_SPEED := {"plain": 1.0, "waste": 0.9, "hills": 0.85, "forest": 0.8, "ruins": 0.8, "coast": 0.8, "swamp": 0.6, "mountain": 0.5, "snow": 0.45, "water": 0.5}
const TERRAIN_NAME := {"plain": "open country", "waste": "wasteland", "hills": "hill country", "forest": "forest", "ruins": "ruins",
	"swamp": "swamp", "coast": "shore", "mountain": "mountains", "snow": "deep snow", "water": "open water"}
const ZONES := ["sea", "wasteland", "coast", "heath", "ruins", "swamp", "plains", "forest", "deadzone", "mountains", "snowfield", "orchard", "overgrown"]      # value in the picture = 16 * index
const _TERRAIN_WORDS := [
	["snow", ["snow"]], ["coast", ["coast", "shore"]],
	["mountain", ["mountain", "alpine", "alps", "peak", "glacier", "summit"]],
	["swamp", ["swamp", "marsh", "bog", "fen", "sunken", "drowned", "flood", "wetland", "mire", "lowland"]],
	["forest", ["forest", "wood", "orchard", "jungle", "thicket"]],
	["ruins", ["ruin", "overgrown", "urban", "city", "hollows", "rubble"]],
	["hills", ["hill", "highland", "ridge", "upland"]],
	["waste", ["ash", "waste", "glass", "dead", "desert", "salt", "heath", "burnt", "scorch", "crater", "silent"]]]

# ---------------------------------------------------------------- geometry
static func km(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / PX_PER_KM

static func clamp_to_map(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, MAP_MARGIN, MAP_SIZE.x - MAP_MARGIN), clampf(p.y, MAP_MARGIN, MAP_SIZE.y - MAP_MARGIN))

static func seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	## distance from point p to the segment a-b
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.000001: return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func loc_pos(loc: Dictionary) -> Vector2:
	return Vector2(float(loc.get("x", 0)), float(loc.get("y", 0)))

# ---------------------------------------------------------------- zones: the biome of every point of the map
static var _zones: Image = null

static func zone_image() -> Image:
	if _zones == null:
		var t: Texture2D = DB.tex("ui/worldmap_zones.png")
		var im: Image = t.get_image() if t != null else null
		if im != null and not im.is_empty():
			if im.is_compressed(): im.decompress()
			_zones = im
	return _zones

static func zone_at(pos: Vector2) -> String:
	## "sea" or a biome id of data/biomes.json; "" off the map
	var im := zone_image()
	var x := int(pos.x); var y := int(pos.y)
	if im == null or x < 0 or y < 0 or x >= im.get_width() or y >= im.get_height(): return ""
	var i := int(round(im.get_pixel(x, y).r * 255.0 / 16.0))
	return ZONES[i] if i >= 0 and i < ZONES.size() else ""

static func land_zone(pos: Vector2) -> String:
	## the biome a traveller at this point walks into: the shore for somebody who stands at the water's edge
	var z := zone_at(pos)
	return "coast" if z == "sea" else z

static func own_biome(pos: Vector2, region: Dictionary) -> String:
	## the biome at this point when it is another one than the region's, else "" (then the region's own overrides count)
	var z := land_zone(pos)
	return "" if z == "" or z == String(region.get("biome", "")) or not DB.biomes.has(z) else z

# ---------------------------------------------------------------- regions and terrain
static func region_at(pos: Vector2, regions: Dictionary) -> String:
	## the region whose centre is nearest ("" when no region has a centre)
	var best := ""
	var bd := INF
	for id in regions:
		var c = regions[id].get("center") if regions[id] is Dictionary else null
		if not (c is Array) or c.size() < 2: continue
		var d := pos.distance_squared_to(Vector2(float(c[0]), float(c[1])))
		if d < bd:
			bd = d; best = id
	return best

static func terrain_of(region_id: String, region: Dictionary) -> String:
	## terrain class from the region's biome text (falls back to the region id)
	for src in [String(region.get("biome", "")).to_lower(), region_id.to_lower()]:
		if src == "": continue
		for e in _TERRAIN_WORDS:
			for word in e[1]:
				if src.find(word) >= 0: return e[0]
	return "plain"

static func is_water(img: Image, pos: Vector2) -> bool:
	## sea test on the picture of the zones (sea = 0): most samples around pos are sea
	if img == null or img.is_empty(): return false
	var hits := 0
	var n := 0
	for o in [Vector2.ZERO, Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5), Vector2(4, 4), Vector2(-4, 4), Vector2(4, -4), Vector2(-4, -4)]:
		var q: Vector2 = pos + o
		var x := int(q.x); var y := int(q.y)
		if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height(): continue
		n += 1
		if img.get_pixel(x, y).r < 0.03: hits += 1
	return n > 0 and hits * 2 > n

static func ashore(img: Image, pos: Vector2, reach := 12) -> Vector2:
	## the nearest point that is land itself; pos when it is land already, or when there is none within reach
	if img == null or img.is_empty(): return pos
	var c := Vector2i(pos.floor())
	var land := func(q: Vector2i) -> bool: return q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and img.get_pixelv(q).r >= 0.03
	if land.call(c): return pos
	var best := pos
	var far := INF
	for r in range(1, reach + 1):
		if far < r: break                  # nothing on this ring or beyond it can be nearer
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r: continue
				var q := c + Vector2i(dx, dy)
				var d := (Vector2(q) + Vector2(0.5, 0.5)).distance_to(pos)
				if d < far and land.call(q):
					far = d
					best = Vector2(q) + Vector2(0.5, 0.5)
	return best

static func clip_to_land(img: Image, a: Vector2, b: Vector2) -> Vector2:
	## the last point on the way from a to b before the sea begins (b itself when the way is dry)
	## It is always land itself: is_water() asks for most of what lies around, and on a ragged coast the middle of that may be wet.
	if img == null or img.is_empty(): return b
	var d := a.distance_to(b)
	var steps := int(d / 3.0)
	var last := a
	for i in range(1, steps + 1):
		var p := a.lerp(b, float(i) / float(steps))
		if is_water(img, p): return ashore(img, last)
		last = p
	return b

const CELL := 5                         # px of the world map to one step of the search for a way round the water
static var _dry: AStarGrid2D = null

static func _dry_grid(img: Image) -> AStarGrid2D:
	if _dry != null: return _dry
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, img.get_width() / CELL, img.get_height() / CELL)
	g.cell_size = Vector2(CELL, CELL)
	g.offset = Vector2(CELL, CELL) * 0.5
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	for y in g.region.size.y:
		for x in g.region.size.x:
			var px := x * CELL + CELL / 2
			var py := y * CELL + CELL / 2
			if img.get_pixel(px, py).r < 0.03: g.set_point_solid(Vector2i(x, y))
			elif px > 5 and py > 5 and px < img.get_width() - 5 and py < img.get_height() - 5 and is_water(img, Vector2(px, py)): g.set_point_solid(Vector2i(x, y))
	_dry = g
	return g

static func route(img: Image, a: Vector2, b: Vector2) -> Array:
	## The way from a to b on dry land, as the corners one walks to, b last: [b] when nothing lies between, [] when the
	## sea lies all round b. The corners are pulled tight, so a party that goes round a bay follows its shore.
	if img == null or img.is_empty() or clip_to_land(img, a, b).distance_to(b) <= 1.0: return [b]
	var g := _dry_grid(img)
	var near := func(p: Vector2) -> Vector2i:          # the dry cell that somebody at the water's edge starts from
		var c := Vector2i(p / CELL).clamp(Vector2i.ZERO, g.region.size - Vector2i.ONE)
		for r in 4:
			var best := Vector2i(-1, -1)
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var q := c + Vector2i(dx, dy)
					if g.is_in_boundsv(q) and not g.is_point_solid(q) and (best.x < 0 or g.get_point_position(q).distance_to(p) < g.get_point_position(best).distance_to(p)): best = q
			if best.x >= 0: return best
		return Vector2i(-1, -1)
	var ca: Vector2i = near.call(a)
	var cb: Vector2i = near.call(b)
	if ca.x < 0 or cb.x < 0: return []
	var way := g.get_point_path(ca, cb)
	if way.is_empty(): return []
	var out: Array = []
	var at := a
	var i := 0
	while i < way.size():                 # the furthest corner one can see from here, then from there
		var k := i
		var step := way.size() - 1 - i
		while step > 0:
			while k + step < way.size() and clip_to_land(img, at, way[k + step]).distance_to(way[k + step]) <= 1.0: k += step
			step /= 2
		at = way[k]
		out.append(at)
		if clip_to_land(img, at, b).distance_to(b) <= 1.0: break
		i = k + 1
	if out.is_empty() or (out[-1] as Vector2).distance_to(b) > 0.5: out.append(b)
	return out

static func length(from: Vector2, way: Array) -> float:
	## km along these corners
	var d := 0.0
	for p in way:
		d += km(from, p)
		from = p
	return d

# ---------------------------------------------------------------- vehicles, speed, time, fuel
static func vehicle_of(world: Dictionary, vehicles: Dictionary) -> Dictionary:
	var id := String(world.get("vehicle", ""))
	if id == "" or not vehicles.has(id) or not (vehicles[id] is Dictionary): return {}
	return vehicles[id]

static func vehicle_factor(v: Dictionary, terrain: String, region_id := "") -> float:
	## speed factor of a vehicle on this ground; 0 = it cannot be used here
	if v.is_empty(): return 0.0
	if v.has("regions") and v["regions"] is Array and not v["regions"].has(region_id): return 0.0
	var t = v.get("terrain", {})
	return float(t.get(terrain, 1.0)) if t is Dictionary else 1.0

static func cargo_bonus(world: Dictionary, vehicles: Dictionary) -> float:
	return float(vehicle_of(world, vehicles).get("cargo", 0.0))

static func walk_kmh(c: Dictionary, terrain: String, cargo := 0.0) -> float:
	var v := WALK_KMH * float(TERRAIN_SPEED.get(terrain, 1.0))
	if not c.is_empty():
		v *= 1.0 + 0.15 * clampf(Rules.skill(c, "survival") / 100.0, 0.0, 1.0)
		if c.get("statuses", {}).has("tired"): v *= 0.85
		if c.has("inv") and Rules.inv_weight(c) > Rules.carry_cap(c) + cargo: v *= 0.6
	return maxf(0.5, v)

static func speed_kmh(c: Dictionary, terrain: String, world: Dictionary, vehicles: Dictionary, region_id := "") -> float:
	## current travel speed: the vehicle if one is owned, fuelled and usable on this ground, else walking
	var v := vehicle_of(world, vehicles)
	var walk := walk_kmh(c, terrain, float(v.get("cargo", 0.0)))
	var f := vehicle_factor(v, terrain, region_id)
	if f <= 0.0: return walk
	if float(v.get("fuel_per_100km", 0.0)) > 0.0 and float(world.get("fuel", 0.0)) <= 0.0: return walk
	return maxf(walk, float(v.get("speed", WALK_KMH)) * f)

static func travel_minutes(dist_km: float, kmh: float) -> float:
	return dist_km / maxf(0.1, kmh) * 60.0

static func fuel_used(v: Dictionary, dist_km: float) -> float:
	return float(v.get("fuel_per_100km", 0.0)) * dist_km / 100.0

static func advance(world: Dictionary, c: Dictionary, terrain: String, dist_km: float, vehicles: Dictionary, region_id := "") -> Dictionary:
	## Covers dist_km. Burns fuel from world["fuel"]; when the tank runs dry the rest is walked.
	## Returns {minutes, fuel (used), mode: "walk"|"vehicle"|"mixed", dry: bool}.
	var out := {"minutes": 0.0, "fuel": 0.0, "mode": "walk", "dry": false}
	var v := vehicle_of(world, vehicles)
	var walk := walk_kmh(c, terrain, float(v.get("cargo", 0.0)))
	var left := maxf(0.0, dist_km)
	var f := vehicle_factor(v, terrain, region_id)
	if f > 0.0:
		var per_km := float(v.get("fuel_per_100km", 0.0)) / 100.0
		var fuel := float(world.get("fuel", 0.0))
		var can := left
		if per_km > 0.0: can = minf(left, fuel / per_km)
		if can > 0.0:
			out["minutes"] += travel_minutes(can, maxf(walk, float(v.get("speed", WALK_KMH)) * f))
			out["fuel"] = can * per_km
			world["fuel"] = maxf(0.0, fuel - can * per_km)
			if float(world["fuel"]) < 0.0001: world["fuel"] = 0.0
			left -= can
			out["mode"] = "vehicle"
		if left > 0.00001 and per_km > 0.0: out["dry"] = true
	if left > 0.00001:
		out["minutes"] += travel_minutes(left, walk)
		out["mode"] = "mixed" if out["mode"] == "vehicle" else "walk"
	return out

# ---------------------------------------------------------------- sight and discovery
static func sight_km(c: Dictionary, night := false) -> float:
	## how far off the route a place is noticed; grows with Perception and the survival skill
	var v := 6.0
	if not c.is_empty(): v += Rules.attr(c, "PER") * 1.2 + Rules.skill(c, "survival") * 0.08
	return v * (0.6 if night else 1.0)

static func discover_along(a: Vector2, b: Vector2, locations: Dictionary, known: Dictionary, range_km: float, heard := {}) -> Array:
	## ids of unknown locations within range of the stretch a-b. A location with "hidden": true is never found this way; one
	## with "hidden": "near" (the lair of a boss) only from close by, and from further off by those who have heard of it.
	var out: Array = []
	var r := range_km * PX_PER_KM
	for id in locations:
		var loc = locations[id]
		if known.has(id) or not (loc is Dictionary) or not loc.has("x") or not loc.has("y"): continue
		var h = loc.get("hidden", false)
		if h is bool and h: continue
		if seg_dist(loc_pos(loc), a, b) <= r * (1.0 if h is bool else (HEARD if heard.has(id) else UNHEARD)): out.append(id)
	out.sort()
	return out

const UNHEARD := 0.6                 # of the usual sight: a hidden place nobody has spoken of
const HEARD := 1.6                   # the same for somebody who knows what to look for
const SIGN_KM := 42.0                # so far off one sees what gives a hidden place away

static func signs_along(a: Vector2, b: Vector2, locations: Dictionary, known: Dictionary) -> Array:
	## Hidden places with a "sign" (smoke, a light, a sound) that the stretch a-b passes: [[id, which way from b], ...]
	var out: Array = []
	for id in locations:
		var loc = locations[id]
		if known.has(id) or not (loc is Dictionary) or not loc.has("sign") or not loc.has("x"): continue
		var d := loc_pos(loc) - b
		if seg_dist(loc_pos(loc), a, b) <= SIGN_KM * PX_PER_KM: out.append([id, WAYS[posmod(roundi(d.angle() / (PI / 4.0)), 8)]])
	out.sort()
	return out
const WAYS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

static func location_at(pos: Vector2, locations: Dictionary, known: Dictionary, radius_px := ARRIVE_PX) -> String:
	## the nearest known location within radius_px of pos ("" if none)
	var best := ""
	var bd := radius_px
	for id in known:
		var loc = locations.get(id)
		if not (loc is Dictionary) or not loc.has("x"): continue
		var d := pos.distance_to(loc_pos(loc))
		if d <= bd:
			bd = d; best = id
	return best

# ---------------------------------------------------------------- encounters
static func is_night(hour: int) -> bool:
	return hour >= 21 or hour < 6

static func encounter_chance(danger: int, hour: int, survival: int, stretch_km := STEP_KM, mult := 1.0) -> float:
	## chance (0..0.6) of an encounter on one stretch: region danger, time of day and the survival skill
	var d := clampi(danger, 0, 5)
	var p := 0.015 + 0.015 * d
	if is_night(hour): p *= 1.5
	elif hour < 8 or hour >= 19: p *= 1.2
	p *= 1.0 - clampf(survival, 0, 150) / 300.0
	p *= maxf(0.0, stretch_km) / STEP_KM
	return clampf(p * maxf(0.0, mult), 0.0, 0.6)

static func encounter_fits(enc: Dictionary, region_id: String) -> bool:
	var r = enc.get("region", "any")
	if r is Array: return r.has(region_id) or r.has("any")
	return String(r) == "any" or String(r) == region_id

static func pick_encounter(encounters: Dictionary, region_id: String, roll: float, cond := Callable(), max_danger := 99) -> String:
	## weighted pick among the encounters of a region; roll is 0..1 (pass randf()); cond tests an "if" string
	var ids: Array = []
	var total := 0.0
	var keys := encounters.keys()
	keys.sort()
	for id in keys:
		var e = encounters[id]
		if not (e is Dictionary) or not encounter_fits(e, region_id): continue
		if int(e.get("danger", 1)) > max_danger: continue
		var w := float(e.get("weight", 1.0))
		if w <= 0.0: continue
		if e.has("if") and String(e["if"]) != "" and cond.is_valid() and not cond.call(e["if"]): continue
		ids.append(id)
		total += w
	if ids.is_empty(): return ""
	var r := clampf(roll, 0.0, 0.999999) * total
	for id in ids:
		r -= float(encounters[id].get("weight", 1.0))
		if r < 0.0: return id
	return ids[ids.size() - 1]

static func roll_group(enc: Dictionary) -> Array:
	## fixes the numbers of an encounter: [[tpl, n, team?], ...] with n rolled from [a, b]
	var out: Array = []
	for a in enc.get("actors", []):
		if not (a is Array) or a.is_empty(): continue
		var n = a[1] if a.size() > 1 else 1
		if n is Array: n = randi_range(int(n[0]), int(n[1])) if n.size() > 1 else int(n[0])
		if int(n) <= 0: continue
		var e: Array = [a[0], int(n)]
		if a.size() > 2: e.append(a[2])
		out.append(e)
	return out

static func spot_first_chance(c: Dictionary) -> float:
	## the player notices the others first (and may simply go around them)
	return clampf(0.08 + Rules.skill(c, "survival") / 220.0 + Rules.attr(c, "PER") * 0.025, 0.05, 0.9)

static func sneak_chance(c: Dictionary, danger: int) -> float:
	return clampf(0.2 + Rules.skill(c, "stealth") / 120.0 + Rules.attr(c, "AGI") * 0.015 - danger * 0.05, 0.05, 0.95)

static func flee_chance(c: Dictionary, danger: int, bonus := 0.0) -> float:
	return clampf(0.4 + Rules.attr(c, "AGI") * 0.04 + Rules.skill(c, "survival") / 300.0 - danger * 0.05 + bonus, 0.1, 0.95)

static func fmt_hours(minutes: float) -> String:
	var m := int(round(minutes))
	if m < 60: return "%d min" % m
	if m < 48 * 60: return "%d h %02d min" % [m / 60, m % 60]
	return "%d days %d h" % [m / 1440, (m % 1440) / 60]

# ---------------------------------------------------------------- window helper
static func reopen_later(gs) -> void:
	## Used by the world-map window when another window (a text, a dialogue) replaces it while the party is out
	## in the open: as soon as that window closes, the world map opens again. Stops by itself when the game
	## screen is gone, the map changed or the party is no longer marked "away".
	var tree: SceneTree = gs.get_tree()
	if tree == null: return
	var m0 = gs.get("map")
	var map_iid: int = m0.get_instance_id() if m0 != null else 0
	var h: Array = []
	h.append(func():
		var stop := false
		if not is_instance_valid(gs):
			stop = true
		else:
			var m = gs.get("map")
			var world: Dictionary = gs.get_node("/root/G").state["world"]
			if m == null or not is_instance_valid(m) or m.get_instance_id() != map_iid or not world.get("away", false):
				world.erase("away")
				stop = true
			elif gs.get("window") == null:
				stop = true
				gs.open_window("worldmap")
		if stop: tree.process_frame.disconnect(h[0]))
	tree.process_frame.connect(h[0])
