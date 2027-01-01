extends RefCounted
## Shore: beaches. Wherever the land on the world map meets the sea one can walk down to the water (worldmap.gd: a click on the sea leads
## there), and the sea lies on that side of the map on which it lies on the world map.
##   near(pos)        {} or {"side": n|e|s|w, "id": map id}: is this point of the world map a shore?
##   prepare(pos)     makes the beach (or finds it: the same stretch of coast is the same beach again) and returns its map id
##   for_place(..)    the beach of a location whose data/sites.json entry says "gen": "shore" (Red Sand Light, Strand Seven, the Blackwater)
##   ensure_inside(id)  the inside of a wreck, "<beach>_in<n>": one of the small maps wreck_* with the name and the log of this ship in it
## A beach is built in its own coordinates, u along the water and v from the land to the sea, and turned to its side by t(). s[u] is
## where the highest tide ends; q = v - s is the distance from there. The bed of the sea goes into def["tide"], so that it comes and goes twice
## a day (scripts/world/ext/tide.gd). Behind the dunes the country is made by Outland. What lies on the strand are "scenes": one every forty
## metres or so, at least two of them ships. Ships, beach names and scene weights: data/shores.json; hulls: data/kit.json (wf_*).
const CONF := "res://data/shores.json"
const KIT := "res://data/kit.json"
const Travel = preload("res://scripts/systems/travel.gd")
const KEEP := 6                         # so many beaches are remembered; the sea changes the others
const CELL := 22.0                      # map units: one beach for a stretch of coast this long
const LONG := 224
const DEEP := 176
const SIDES := ["n", "e", "s", "w"]

static var _conf: Dictionary = {}
static var _kit: Dictionary = {}
static func conf() -> Dictionary:
	if _conf.is_empty(): _conf = DB.read_json(CONF, {})
	return _conf
static func kit() -> Dictionary:
	if _kit.is_empty():
		var all: Dictionary = DB.read_json(KIT, {})
		for k in all:
			if String(k).begins_with("wf_"): _kit[k] = all[k]
	return _kit

# ================================================================ the world map
static func near(pos: Vector2) -> Dictionary:
	pos = Travel.ashore(Travel.zone_image(), pos)          # somebody who stands at the water's edge may have it all round their boots
	var here := Travel.zone_at(pos)
	if here == "" or here == "sea" or here == "mountains" or here == "snowfield": return {}
	var sum := Vector2.ZERO
	var n := 0
	var close := 99.0
	for dy in range(-12, 13, 2):
		for dx in range(-12, 13, 2):
			var o := Vector2(dx, dy)
			if o.length() > 12.5 or Travel.zone_at(pos + o) != "sea": continue
			sum += o
			n += 1
			close = minf(close, o.length())
	if n < 4 or close > 7.0 or sum.length() < 1.0: return {}
	var side := ("e" if sum.x > 0 else "w") if absf(sum.x) > absf(sum.y) else ("s" if sum.y > 0 else "n")
	var c := Vector2i((pos / CELL).floor())
	return {"side": side, "id": "shore_%d_%d_%s" % [c.x, c.y, side], "cell": c}

static func prepare(pos: Vector2) -> String:
	var at := near(pos)
	if at.is_empty(): return ""
	var maps: Dictionary = G.state["maps"]
	var id := String(at["id"])
	if maps.has(id) and (maps[id] as Dictionary).has("def"): return id
	var region := Travel.region_at(pos, DB.regions)
	var danger := clampi(int(DB.regions.get(region, {}).get("danger", 2)), 1, 5)
	var def := build({"id": id, "seed": hash(id) & 0x7fffffff, "side": at["side"], "region": region, "danger": danger})
	if def.is_empty(): return ""
	var mine: Array = []
	for k in maps:
		if String(k).begins_with("shore_") and not String(k).contains("_in") and (maps[k] as Dictionary).has("def"): mine.append([int(maps[k]["def"].get("made", 0)), k])
	mine.sort()
	while mine.size() >= KEEP:
		var old := String(mine.pop_front()[1])
		if old == String(G.state.get("map", "")) or String(G.state.get("map", "")).begins_with(old + "_in"): continue
		for k in maps.keys():
			if k == old or String(k).begins_with(old + "_in"): maps.erase(k)
	def["made"] = int(G.state.get("time", 0))
	maps[id] = {"def": def}
	return id

static func for_place(loc_id: String, c: Dictionary, map_id: String, rng_seed: int) -> Dictionary:
	var q: Dictionary = (c.get("shore", {}) as Dictionary).duplicate(true)
	q.merge({"id": map_id, "seed": rng_seed, "region": String(c.get("region", "")), "danger": clampi(int(c.get("danger", 2)), 1, 5), "name": String(c.get("name", "Beach"))})
	if not q.has("side"): q["side"] = near(Travel.loc_pos(DB.locations.get(loc_id, {}))).get("side", "n")
	return build(q)

static func ensure_inside(map_id: String) -> void:
	## The inside of a wreck is made when somebody climbs in for the first time.
	var i := map_id.rfind("_in")
	var maps: Dictionary = G.state["maps"]
	if i < 0 or (maps.get(map_id, {}) as Dictionary).has("def"): return
	var outer := map_id.substr(0, i)
	var ships: Array = ((maps.get(outer, {}) as Dictionary).get("def", {}) as Dictionary).get("ships", [])
	var n := int(map_id.substr(i + 3))
	if n < 0 or n >= ships.size(): return
	var sh: Dictionary = ships[n]
	var src: Dictionary = DB.map("wreck_%s" % sh["k"])
	if src.is_empty(): return
	var esc := func(s: String) -> String: return JSON.stringify(s).trim_prefix("\"").trim_suffix("\"")
	var txt := JSON.stringify(src).replace("@SHIP", esc.call(String(sh["n"]))).replace("@LOG", esc.call(String(sh["log"]))).replace("map:@OUT", "map:%s:ship%d" % [outer, n])
	var def: Dictionary = JSON.parse_string(txt)
	def["id"] = map_id
	var rng := RandomNumberGenerator.new()          # "odds": not every wreck still holds everything
	rng.seed = hash(map_id)
	for key in ["props", "actors"]:
		var left: Array = []
		for e in def.get(key, []):
			if not (e as Dictionary).has("odds") or rng.randf() < float(e["odds"]): left.append(e)
		def[key] = left
	def["region"] = String(maps[outer]["def"].get("region", ""))
	if not maps.has(map_id): maps[map_id] = {}
	maps[map_id]["def"] = def

# ================================================================ the work
static func build(c: Dictionary) -> Dictionary:
	var w := Work.new()
	return w.run(c)

class Work extends RefCounted:
	var S = load("res://scripts/systems/sites.gd")
	var O = load("res://scripts/systems/outland.gd")
	var Sh = load("res://scripts/systems/shore.gd")
	var b
	var c: Dictionary
	var side := "n"
	var ax := true                          # the shore runs along x
	var long := LONG                        # how much of the coast this beach shows
	var rng := RandomNumberGenerator.new()
	var s := PackedFloat32Array()           # for every u: the v where the highest tide ends
	var bed := PackedFloat32Array()         # u, v -> metres; 9 = land
	var nz := FastNoiseLite.new()
	var ships: Array = []
	var blocks: Array = []
	var places: Array = []
	var names: Array = []
	var grp: Array = []                     # where enemies wait: [tile, [templates]]

	# ---------------- coordinates
	func t(u: float, v: float) -> Vector2i:
		var a := int(round(u))
		var z := int(round(v))
		match side:
			"n": return Vector2i(a, DEEP - 1 - z)
			"s": return Vector2i(a, z)
			"w": return Vector2i(DEEP - 1 - z, a)
		return Vector2i(z, a)
	func uv(p: Vector2i) -> Vector2i:
		match side:
			"n": return Vector2i(p.x, DEEP - 1 - p.y)
			"s": return Vector2i(p.x, p.y)
			"w": return Vector2i(p.y, DEEP - 1 - p.x)
		return Vector2i(p.y, p.x)
	func line(u: float) -> float: return s[clampi(int(u), 0, long - 1)]
	func at(u: float, q: float) -> Vector2i: return t(u, line(u) + q)
	func bed_at(p: Vector2i) -> float:
		var k := uv(p)
		return bed[k.y * long + k.x] if k.x >= 0 and k.y >= 0 and k.x < long and k.y < DEEP else -2.0
	func n2(x: float, y: float) -> float: return nz.get_noise_2d(x, y)

	# ---------------- putting things down
	func put(nm: String, u: float, q: float, extra := {}, dir := "", keep_ok := false) -> Dictionary:
		## dir "a": its long side lies along the shore, "c": across it, "": it has only one picture
		var id := nm + ("" if dir == "" else ("_x" if (dir == "a") == ax else "_y"))
		if not b.has(id): return {}
		var z: Vector2i = b.size(id)
		var p := at(u, q) - z / 2
		return b.put(id, p.x, p.y, 0, extra, keep_ok)
	func some(nm: String, u: float, q: float, r: float, extra := {}, dir := "") -> Dictionary:
		## the same, looking round for room
		for k in 14:
			var pd := put(nm, u + rng.randf_range(-r, r) * minf(k, 1.0), q + rng.randf_range(-r, r) * minf(k, 1.0), extra, dir)
			if not pd.is_empty(): return pd
		return {}
	func box(nm: String, u: float, q: float, loot: String, title: String, desc := "", r := 3.0, lock := 0) -> Dictionary:
		var e := {"name": title, "container": {"loot": loot}}
		if desc != "": e["desc"] = desc
		if lock > 0: e["container"]["lock"] = lock
		return some(nm, u, q, r, e)
	func pick(a: Array): return a[rng.randi() % a.size()]
	func place(nm: String, u: float, q: float, l: float, d: float) -> void:
		var p := at(u - l / 2, q - d / 2)
		var z := at(u + l / 2, q + d / 2)
		places.append({"name": nm, "x": mini(p.x, z.x), "y": mini(p.y, z.y), "w": absi(p.x - z.x) + 1, "h": absi(p.y - z.y) + 1})
	func say(x: String) -> String: return "say('%s')" % x.replace("'", "\\'")

	func hull(kid: String, u: float, q: float, sh := {}, ladder := true, tries := 10) -> bool:
		## A ship with everything that belongs to her. sh: {"n": name, "d": what one sees, "log", "k": inside map}
		var K: Dictionary = Sh.kit().get(kid, {})
		if K.is_empty() or not b.has(kid + "_hull"): return false
		var z := Vector2i(int(K["size"][0]), int(K["size"][1]))
		var o := Vector2i.ZERO
		var free := false
		for k in tries:
			o = at(u + (rng.randf_range(-6, 6) if k > 0 else 0.0), q + (rng.randf_range(-7, 7) if k > 0 else 0.0)) - z / 2
			free = true
			for r in K["blocks"]:
				for y in range(o.y + int(r[1]) - 1, o.y + int(r[1]) + int(r[3]) + 1):
					for x in range(o.x + int(r[0]) - 1, o.x + int(r[0]) + int(r[2]) + 1):
						if not b.tile_ok(Vector2i(x, y)) or x < 3 or y < 3 or x > b.w - 4 or y > b.h - 4: free = false
				if not free: break
			if free: break
		if not free: return false
		var n := ships.size()
		var id := "sh_ship%d" % n
		for r in K["blocks"]:
			blocks.append([o.x + int(r[0]), o.y + int(r[1]), int(r[2]), int(r[3]), int(r[4])])
			for y in range(o.y + int(r[1]), o.y + int(r[1]) + int(r[3])):
				for x in range(o.x + int(r[0]), o.x + int(r[0]) + int(r[2])):
					b.used[Vector2i(x, y)] = true
					b.hard[Vector2i(x, y)] = true
		for e in K["flat"]: b.props.append({"prop": e[0], "x": o.x + int(e[1]), "y": o.y + int(e[2]), "flat": true, "solid": false, "id": id + "_deb", "name": "Wreckage", "desc": "What has come off her. The sea has been through it, and after the sea somebody else."})
		for e in K["parts"]: b.props.append({"prop": e[0], "x": o.x + int(e[1]), "y": o.y + int(e[2]), "solid": false, "id": id, "name": sh.get("n", "A wreck"), "desc": sh.get("d", "")})
		ships.append({"n": sh.get("n", "a ship"), "k": sh.get("k", ""), "log": sh.get("log", "")})
		if ladder:
			# on the side one sees: the front of a hull along x is its south side, of one along y its east side
			var rows: Array = K["plan"]
			var lie: bool = z.x >= z.y
			var m: int = (z.x if lie else z.y) / 2
			for k in [0, 2, -2, 4, -4, 5, -5]:
				var far := -1
				for j in (z.y if lie else z.x):
					var ch := String(rows[j])[clampi(m + k, 0, z.x - 1)] if lie else String(rows[clampi(m + k, 0, z.y - 1)])[j]
					if ch == "#": far = j
				if far < 0: continue
				var p := o + (Vector2i(m + k, far + 1) if lie else Vector2i(far + 1, m + k))
				if not b.tile_ok(p, true): continue
				var e := {"name": "Ladder", "id": id + "_ladder", "solid": false}
				if String(sh.get("k", "")) != "":
					e["desc"] = "Up the side of her, and in."
					e["to"] = "map:%s_in%d:default" % [c["id"], n]
				else:
					e["desc"] = "Up the side of her. Whoever is caught out here by the water can sit it out on top."
					e["use"] = "tide('wait')"
				var ln := "be_ladder_x" if lie else "be_ladder_y"
				var pd: Dictionary = b.put(ln if b.has(ln) else "wh_ladder", p.x, p.y, 0, e, true)
				if pd.is_empty(): continue
				var out := p + (Vector2i(0, 1) if lie else Vector2i(1, 0))
				b.spawns["ship%d" % n] = [out.x, out.y]
				for d in [Vector2i.ZERO, out - p]:
					for dd in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]: b.keep[out + d + dd] = true
				break
		return true

	# ---------------- the lie of the land
	func shape() -> void:
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.seed = int(rng.randi() & 0x7fffffff)
		nz.frequency = 1.0
		nz.fractal_octaves = 2
		s.resize(long)
		for u in long: s[u] = 90.0 + 9.0 * n2(u * 0.011, 3.0) + 3.0 * n2(u * 0.04, 9.0)
		bed.resize(long * DEEP)
		for v in DEEP:
			for u in long:
				var q := v - s[u]
				var z := 9.0
				if q > -1.0:
					z = lerpf(2.06, 1.45, q / 14.0) if q < 14.0 else (lerpf(1.45, 0.34, (q - 14.0) / 44.0) if q < 58.0 else lerpf(0.34, -1.2, (q - 58.0) / 15.0))
					z += 0.20 * n2(u * 0.05, v * 0.09) * smoothstep(6.0, 20.0, q)
					var g := (q - 29.0 - 7.0 * n2(u * 0.02, 31.0)) / 3.6                    # the gully every beach has behind its first bank
					z -= 0.85 * exp(-g * g) * clampf(0.55 + 1.3 * n2(u * 0.03, 57.0), 0.1, 1.0)
					if q < 58.0: z = maxf(z, -0.12)
				bed[v * long + u] = z

	func ground(bio: Dictionary) -> void:
		var base := String(bio["ground"][0][0])
		for L in O._own_layers(bio, rng):
			var g: FastNoiseLite = O._noise(L)
			for i in b.w * b.h:
				if g.get_noise_2d(i % b.w, i / b.w) > float(L["th"]): b.fl[i] = String(L["fl"])
		for v in DEEP:
			for u in long:
				var q := v - s[u]
				var edge := -33.0 + 9.0 * n2(u * 0.045, v * 0.045)
				if q < edge: continue
				var p := t(u, v)
				var ft := "sand"
				var z := bed[v * long + u]
				var a := n2(u * 0.06, v * 0.06 + 200.0)
				if q < -7.0 + 3.0 * n2(u * 0.09, 77.0):
					if a > 0.22: ft = "grass_dry"
					elif a < -0.34: ft = "moss" if base != "dirt" and q < -20.0 else "grass_dry"
				elif z > 1.72:
					if n2(u * 0.10, v * 0.22 + 90.0) > 0.42: ft = "gravel"
				elif z > -0.05:
					ft = "sand_wet"
					if n2(u * 0.07 + 40.0, v * 0.10) > 0.44: ft = "swamp_mud"
					elif z > 1.1 and n2(u * 0.11, v * 0.2 + 300.0) > 0.5: ft = "gravel"
				else: ft = "swamp_mud"
				b.fl[p.y * b.w + p.x] = ft

	func track(pts: Array, ft: String, wide := 1) -> void:
		## a trodden way through the points [u, v]
		for k in pts.size() - 1:
			var a: Vector2 = pts[k]
			var z: Vector2 = pts[k + 1]
			var n := int(a.distance_to(z) * 2.0) + 1
			for i in n + 1:
				var p := a.lerp(z, float(i) / n)
				p += Vector2(n2(p.y * 0.05, 11.0), n2(p.x * 0.05, 17.0)) * 4.0 * sin(PI * float(i) / n)
				for dy in range(-wide, wide + 1):
					for dx in range(-wide, wide + 1):
						if absi(dx) + absi(dy) > wide: continue
						var h := t(p.x + dx, p.y + dy)
						if b.inb(h.x, h.y): b.setf(h.x, h.y, ft if rng.randf() < 0.86 else b.f(h.x, h.y), true)
				if i % 9 == 0: (net as Array).append(t(p.x, p.y))
	var net: Array = []

	# ================================================================ scenes: f(u) round the place u of the strand
	func ship_of(kind: String) -> Dictionary:
		var cf: Dictionary = Sh.conf()
		var pool: Array = cf["ships"].filter(func(e): return (e["k"] == kind or e["k"] == "") and not names.has(e["n"]))
		if pool.is_empty(): return {"n": "A wreck", "d": "No name on her any more.", "k": "", "log": ""}
		var e: Dictionary = pool[rng.randi() % pool.size()]
		names.append(e["n"])
		return {"n": "The " + String(e["n"]), "d": e["d"], "log": e["log"], "k": kind}

	func cargo(u: float, q: float, n: int, loot := "sh_wreck") -> void:
		## what lies round a ship, sorted by nobody
		var cf: Dictionary = Sh.conf()
		for i in n:
			var e: Array = pick(cf["cargo"])
			box(String(e[0]), u + rng.randf_range(-9, 9), q + rng.randf_range(-7, 7), loot, String(e[1]), String(e[2]))
		for i in 2 + rng.randi() % 3: some(pick(["wh_hook", "barrel", "wh_pots", "barrel", "w_crate_wood"]), u + rng.randf_range(-12, 12), q + rng.randf_range(-9, 9), 3.0)

	func wreck(u: float) -> void:
		var big := rng.randf()
		var kind := "tug" if big < 0.24 else ("trawler" if big < 0.62 else ("sloop" if big < 0.90 else ""))
		var list: Dictionary = {"tug": ["wf_brutus_g0", "wf_brutus_g1", "wf_brutus_k2", "wf_brutus_k3"], "trawler": ["wf_marlin_k0", "wf_marlin_k1", "wf_marlin_g1", "wf_marlin_v2", "wf_marlin_v3"],
			"sloop": ["wf_kite_g0", "wf_kite_k1", "wf_kite_o0", "wf_kite_v2", "wf_kite_v3"], "": ["wf_mole", "wf_mole_1"]}
		var l: Array = (list[kind] as Array).filter(func(k): return b.has(k + "_hull") and Sh.kit().has(k))
		if l.is_empty(): return
		var q := rng.randf_range(9, 24) if kind == "sloop" else rng.randf_range(15, 36)
		var sh := ship_of(kind) if kind != "" else {"n": "A dredger", "d": "She kept the channel open. It has closed over her.", "k": "", "log": ""}
		if not hull(pick(l), u, q, sh): return
		place(String(sh["n"]), u, q, 30, 22)
		cargo(u, q, 2 + rng.randi() % 2)
		if kind != "sloop" and int(c["danger"]) > 1 and rng.randf() < 0.55: lurkers(u + rng.randf_range(-14, 14), 50.0, 1 + rng.randi() % 2)

	func launch(u: float) -> void:
		## small boats at the edge of the dunes
		for i in 2:
			if hull(pick(["wf_wren_0", "wf_wren_1"]), u + 9 * (i * 2 - 1), rng.randf_range(-3, 7), {"n": "A launch", "d": "Forty persons, it says on the bow. There are two pairs of shoes in her."}, false): cargo(u + 9 * (i * 2 - 1), 3, 1, "sh_small")

	func baskets(u: float) -> void:
		place("The beach chairs", u, -2, 30, 14)
		put("be_sign", u - 15, -9, {"name": "Notice", "desc": "NO BATHING AFTER 18:00. THE MANAGEMENT."})
		for r in 3:
			for i in 7:
				if rng.randf() < 0.24: continue
				var k := rng.randf()
				put("be_basket_" + ("e" if k < 0.13 else "d" if k < 0.30 else ["a", "b", "c"][(i + r) % 3]), u - 12 + 4 * i + rng.randf_range(-0.6, 0.6), -8 + 5 * r + rng.randf_range(-0.7, 0.7),
					{"name": "Beach chair", "desc": pick(Sh.conf()["chairs"])}, "a")
		for i in 2: box("suitcase" if b.has("suitcase") else "crate", u + rng.randf_range(-12, 12), rng.randf_range(-8, 4), "sh_bather", pick(["Picnic hamper", "Beach bag", "Somebody's bag"]), "Packed for one afternoon.")
		if rng.randf() < 0.5: some("be_castle", u + rng.randf_range(-10, 10), 6.5, 2.0, {"solid": false, "name": "A sand castle", "desc": "The walls are smooth and the edges sharp. The last tide was this morning. Somebody has built it since."})

	func huts(u: float) -> void:
		place("The bathing huts", u, -9, 30, 9)
		var open := rng.randi() % 6
		for i in 6:
			if rng.randf() < 0.14: continue
			var k: String = "b" if i == open else ["a", "c", "d"][i % 3]
			var e := {"name": "Bathing hut %d" % (i + 1), "desc": pick(Sh.conf()["huts"])}
			if i == open or rng.randf() < 0.3: e["container"] = {"loot": "sh_hut"}
			if i != open and e.has("container"): e["container"]["lock"] = 25 + 5 * (rng.randi() % 4)
			put("be_hut_" + k, u - 13 + 5 * i, -10 + rng.randf_range(-0.6, 0.6), e, "a")

	func tower(u: float) -> void:
		put("be_tower", u, 0.0, {"id": "sh_tower", "name": "Lifeguard tower 7", "desc": "Four legs, a ladder, a red flag. The chair is still turned towards the water."})

	func pier(u: float) -> void:
		place("The pier", u, 14, 9, 36)
		for i in 7:
			if i == 4 and rng.randf() < 0.5: continue
			put("be_pier_" + ("a" if i < 3 else "b"), u, -3.5 + 6.0 * i, {"name": "Pier", "desc": "It went out four hundred metres, with a cafe at the end. The cafe was called The End."}, "c")
		for i in 2: box("crate", u + rng.randf_range(4, 7) * (i * 2 - 1), 4 + 9 * i, "sh_small", "Under the pier", "Driven in between the piles by the last high water.")

	func boxes(u: float) -> void:
		place("Lost cargo", u, 7, 34, 22)
		for i in 4:
			var k: String = ["a", "b", "c"][(i + rng.randi() % 2) % 3]
			var e := {"name": "Container %s %d" % [["KLNU", "MSKW", "HJCU", "TRLU"][rng.randi() % 4], 100000 + rng.randi() % 899999], "desc": pick(Sh.conf()["boxes"]), "container": {"loot": "sh_box"}}
			if k != "b": e["container"]["lock"] = 30 + 5 * (rng.randi() % 6)
			some("be_box_" + k, u - 13 + 9 * i, rng.randf_range(-4, 20), 4.0, e, pick(["a", "c"]))
		for i in 3: some(pick(["w_crate_wood", "barrel", "crate"]), u + rng.randf_range(-14, 14), rng.randf_range(0, 18), 3.0)

	func whale(u: float) -> void:
		place("The whale", u, 8, 16, 9)
		put("be_whale", u, 8, {"name": "A whale", "desc": "Eleven metres of it, scrubbed clean. Somebody has sat down in the curve of the ribs, often, out of the wind: the sand is pressed flat there."}, pick(["a", "c"]))
		box("footlocker", u + 3, 3, "sh_small", "A box in the lee of the ribs", "Tobacco, by the smell. And company, by the two cups.")

	func mines(u: float) -> void:
		place("Mined beach", u, 7, 24, 14)
		for i in 2 + rng.randi() % 2:
			some("be_mine", u - 8 + 8 * i, rng.randf_range(0, 12), 3.0, {"name": "Sea mine", "id": "sh_mine%d" % i, "dialogue": "sh_mine", "desc": "Horned, rusty, and older than anybody's grandfather. It has been through two wars without once being asked."})
		box("footlocker", u + rng.randf_range(-4, 4), -5, "sh_small", "A sapper's box", "He put it down well away from the mines. He did not put himself down well away from the mines.")

	func pillbox(u: float) -> void:
		place("The pillbox", u, -4, 9, 8)
		put("be_pillbox", u, -5, {"name": "Pillbox", "desc": "It stood on top of the dune, when there was a dune under it. Now it looks at the sky, and waits for the enemy to come from there. Which he did.", "container": {"loot": "sh_pillbox"}}, pick(["a", "c"]))
		some("barbed_wire" if b.has("barbed_wire") else "barricade", u + 6, -3, 2.0)

	func swan(u: float) -> void:
		some("be_swan", u, 6, 4.0, {"name": "A swan", "desc": "A pedal boat. SWAN LAKE 4, HOURLY OR DAILY. It has crossed the open sea, apparently, and would like to go home."}, pick(["a", "c"]))

	func graves(u: float) -> void:
		place("Sailors' graves", u, -18, 16, 8)
		for r in 2:
			for i in 5:
				if rng.randf() < 0.2: continue
				some("grave_marker", u - 7 + 3.4 * i, -20 + 4 * r, 0.6, {"name": "A grave", "solid": false, "desc": pick(Sh.conf()["graves"])})

	func camp(u: float) -> void:
		place(pick(["Wreckers' fire", "Beachcombers' camp", "Salvage camp"]), u, -12, 16, 11)
		put("campfire", u, -12, {"solid": true})
		for i in 2: some("tent", u - 5 + 10 * i, -14, 2.0)
		for i in 2: box(pick(["crate_large", "w_crate_wood", "footlocker"]), u + rng.randf_range(-6, 6), -10, "sh_wreck", "Salvage", "Other people's. They call it salvage.", 2.0, 20 if i == 0 else 0)
		some("wh_nets", u + 6, -8, 2.0)
		foes(u, -11)

	func foes(u: float, q: float) -> void:
		grp.append([u, q, ""])
	func lurkers(u: float, q: float, n: int) -> void:
		grp.append([u, q, "sh_lurker", n])

	# ---------------- of the three places that have a name
	func light(u: float) -> void:
		place("Red Sand Light", u, -6, 12, 12)
		put("be_light", u, -7, {"id": "sh_light", "name": "Red Sand Light", "desc": "Five rings, red and white. The paint is older than anybody, and the door has been oiled this year.", "to": "map:red_light_in:default", "lit": {"from": 17, "to": 7.0, "if": "quest('sh_ships') != 110"}})
		var p := at(u, -7)
		# "red" is the side of the land: 110 to 110 + 180 degrees round the way that looks up the beach
		b.props.append({"x": p.x, "y": p.y, "solid": false, "id": "sh_beam", "beacon": {"color": "#ffe9b8", "r": 50, "z": 17.6, "turn": 12.0, "from": 17, "to": 7.5, "if": "quest('sh_ships') != 110", "red": [5, 175, "quest('sh_ships') == 100"]}})
		b.spawns["from_light"] = [p.x + 1, p.y + 4]
		for y in range(3, 8):
			for x in range(-1, 4): b.keep[p + Vector2i(x, y)] = true
		some("be_brush", u - 7, -9, 2.0, {}, "a"); some("be_brush", u + 7, -9, 2.0, {}, "a")

	func guard(u: float) -> void:
		## Strand Seven: the man in the tower, and whom he is waiting for (quest sh_six)
		tower(u)
		var p := at(u + 2.5, 4.5)
		b.actors.append({"tpl": "sh_detlef", "id": "sh_detlef", "x": p.x, "y": p.y, "face": {"n": 6, "s": 2, "w": 4, "e": 0}[side], "if": "quest('sh_six') != 100"})
		b.used[p] = true
		some("be_castle", u - 7, 6, 1.5, {"solid": false, "name": "A sand castle", "desc": "Detlef builds it at low water and the sea takes it at high water. He says it keeps the two of them on speaking terms."})
		some("bench", u + 4, -3, 2.0, {"id": "sh_shoes", "name": "A pair of shoes", "dialogue": "sh_shoes", "desc": "Brown, a size 43, side by side under the bench. The socks are rolled up in the left one."})
		var k := at(u + 20, 50)
		for d in 12:
			var z := k + Vector2i(d % 4 - 2, d / 4 - 1)
			if bed_at(z) > 0.05 and not b.put("bone_pile", z.x, z.y, 0, {"id": "sh_bather", "name": "Something white", "dialogue": "sh_bather", "solid": false, "desc": "Out on the last bank, where the water only goes for an hour: something white, and something blue that is not a stone."}).is_empty(): break

	func giant(u: float) -> void:
		## the Blackwater: a tanker of 238 metres, along the whole beach (always with the sea in the north; quest bw_nine)
		var K: Dictionary = Sh.kit()
		if not K.has("wf_bw_a"): return
		var o := at(u, 27)
		var tx := {"wf_bw_a": "The stern of the Blackwater. Six storeys of deckhouse, and behind some of the portholes there's light. That is to say: behind the curtains behind some of the portholes.", "wf_bw_b": "The Blackwater, 238 metres. Two of her tanks have burst and stand open to the wind. Every other opening has been welded up, and from the inside.",
			"wf_bw_c": "The bow of the Blackwater. At the very top of it flies a flag, in good repair."}
		for kid in ["wf_bw_a", "wf_bw_b", "wf_bw_c"]:
			var k: Dictionary = K[kid]
			var q := o - Vector2i(int(k["org"][0]), int(k["org"][1]))
			for r in k["blocks"]:
				blocks.append([q.x + int(r[0]), q.y + int(r[1]), int(r[2]), int(r[3]), int(r[4])])
				for y in range(q.y + int(r[1]), q.y + int(r[1]) + int(r[3])):
					for x in range(q.x + int(r[0]), q.x + int(r[0]) + int(r[2])):
						b.used[Vector2i(x, y)] = true
						b.hard[Vector2i(x, y)] = true
			for e in k["flat"]: b.props.append({"prop": e[0], "x": q.x + int(e[1]), "y": q.y + int(e[2]), "flat": true, "solid": false, "id": kid + "_deb", "name": "Wreckage", "desc": "Plates, pipes, a lifeboat davit. None of it has been carried off. People don't stay here long: it hums."})
			for e in k["parts"]: b.props.append({"prop": e[0], "x": q.x + int(e[1]), "y": q.y + int(e[2]), "solid": false, "id": kid, "name": "The Blackwater", "desc": tx[kid]})
		place("The Blackwater", u, 24, 236, 44)
		var front := func(x: int) -> Vector2i:            # the first tile before the hull, on the side of the land
			for y in range(o.y, b.h - 2):
				if not b.used.has(Vector2i(x, y)) and b.used.has(Vector2i(x, y - 1)): return Vector2i(x, y + 1)      # her side leans out a little
			return Vector2i(x, o.y + 16)
		var l: Vector2i = front.call(o.x - 62)
		b.put("be_ladder_x", l.x, l.y, 0, {"name": "Ladder", "id": "bw_ladder", "solid": false, "dialogue": "bw_hatch", "desc": "Rungs, welded to the hull, and at the top a hatch. The rungs are as good as new. Nobody has ever climbed down them."}, true)
		b.spawns["from_ship"] = [l.x, l.y + 2]
		var d: Vector2i = front.call(o.x + 52)
		b.props.append({"x": d.x - 1, "y": d.y, "w": 3, "h": 1, "solid": false, "id": "bw_gate", "name": "Loading port", "to": "map:blackwater_in:port", "desc": "Three metres of steel, lying flat in the sand. Somebody has put a doormat on it.", "if": "quest('bw_nine') == 100 or quest('bw_nine') == 120", "light": {"color": "#ffdca8", "r": 6, "e": 0.9, "flicker": 0.02, "z": 2.0}})
		b.spawns["from_port"] = [d.x, d.y + 2]
		for e in [l, d]:
			for y in range(0, 5):
				for x in range(-2, 3): b.keep[e + Vector2i(x, y)] = true
		var n := 0
		for e in [["bw_wren", -3, 6, 2], ["bw_kit", 1, 7, 4], ["bw_folk5", 4, 4, 2], ["bw_folk6", -6, 4, 1]]:
			n += 1
			var z := d + Vector2i(int(e[1]), int(e[2]))
			b.actors.append({"tpl": e[0], "id": "bw_out%d" % n, "x": z.x, "y": z.y, "face": e[3], "wander": 4, "if": "quest('bw_nine') == 100"})
			b.used[z] = true

	# ================================================================ all of it
	func run(conf_: Dictionary) -> Dictionary:
		c = conf_
		side = String(c.get("side", "n"))
		ax = side == "n" or side == "s"
		long = int(c.get("long", LONG))
		rng.seed = hash("shore:%d" % int(c["seed"]))
		var bc := {"region": String(c.get("region", "")), "danger": int(c.get("danger", 2)), "biome": String(c.get("biome", "coast")), "name": String(c.get("name", ""))}
		var bio: Dictionary = S.biome(bc)
		b = S.B.new()
		b.setup(long if ax else DEEP, DEEP if ax else long, int(rng.randi() & 0x7fffffff), String(bio["ground"][0][0]))
		for e in bio["ground"]: b.soil.append(String(e[0]))
		if not b.soil.has("grass_dry"): b.soil.append("grass_dry")
		shape()
		ground(bio)
		# ways: one along the back of the dunes, one from the land down to the water
		var path := String(bio["path"])
		if path.begins_with("asphalt"): path = "gravel"
		var u0 := float(c.get("arrive", rng.randi_range(long / 2 - 26, long / 2 + 26)))
		var ur := clampf(u0 + rng.randf_range(-40, 40), 14, long - 15)
		track([Vector2(0, line(0) - 41), Vector2(long * 0.33, line(long * 0.33) - 44), Vector2(u0, line(u0) - 42), Vector2(long * 0.7, line(long * 0.7) - 45), Vector2(long - 1, line(long - 1) - 41)], path)
		track([Vector2(ur, 0), Vector2(u0, line(u0) - 42), Vector2(u0, line(u0) - 11)], path)
		var sp := at(u0, -13)
		for dy in range(-2, 3):
			for dx in range(-2, 3): b.keep[sp + Vector2i(dx, dy)] = true
		b.spawns["default"] = [sp.x, sp.y]
		b.spawns["from_world"] = [sp.x, sp.y]
		# the strand
		var list: Array = c.get("scenes", [])
		if list.is_empty(): list = draw()
		var n := list.size()
		for i in n:
			var e = list[i]
			var nm := String(e[0]) if e is Array else String(e)
			var u := float(e[1]) if e is Array else 24.0 + (long - 48.0) * (i + 0.5) / n + rng.randf_range(-5, 5)
			call(nm, u)
		groynes()
		litter(u0)
		# the country behind
		var ctx := {"b": b, "c": bc, "bio": bio, "st": S._style(bc), "core": Rect2i(sp - Vector2i(3, 3), Vector2i(7, 7)), "rng": rng, "net": net, "roads": [], "busy": {}, "danger": int(c["danger"]), "sites": [], "boxes": [], "path": path}
		var held: Array = []
		var inland: Array = []
		for v in DEEP:
			for u in long:
				if v - s[u] < -34.0: continue
				var p := t(u, v)
				if not b.keep.has(p):
					b.keep[p] = true
					if v - s[u] < -9.0: held.append(p)
		O._choose(ctx, {})
		for p in ctx["sites"]: O._link(ctx, p)
		for p in ctx["sites"]: O._build(ctx, p)
		O._foes(ctx, sp, 1 + int(c["danger"]) / 2, false)
		S._wild(b, bio, Rect2i(0, 0, 0, 0))
		# on the dunes only what stands the salt: pines bent by the wind, briar and sea thorn
		for p in held: b.keep.erase(p)
		var dune := bio.duplicate()
		dune.merge({"trees": [["tree_pine_green", 3], ["tree_dead_forked", 1], ["tree_dead_broken", 1]], "tree_density": 0.007, "bushes": [["bush_rosehip_green", 4], ["bush_thornfruit_green", 3], ["bush_juniper_low", 2], ["g_grass", 3]], "bush_density": 0.05, "rock_density": 0.001}, true)
		for y in b.h:
			for x in b.w:
				var p := Vector2i(x, y)
				if b.keep.has(p): continue
				var k := uv(p)
				if k.y - s[k.x] < -34.0:
					b.keep[p] = true
					inland.append(p)
		S._wild(b, dune, Rect2i(0, 0, 0, 0))
		for p in inland: b.keep.erase(p)
		people()
		O._prune(b, sp, 0, 0, [])
		return emit(ctx, bio)

	func draw() -> Array:
		## what this stretch of coast has to show: five things, two of them ships
		var out: Array = ["wreck", "wreck"]
		var table: Dictionary = (Sh.conf()["scenes"] as Dictionary).duplicate()
		while out.size() < 6:
			var sum := 0.0
			for k in table: sum += float(table[k])
			var roll := rng.randf() * sum
			for k in table:
				roll -= float(table[k])
				if roll <= 0.0:
					out.append(k)
					if k != "wreck": table.erase(k)
					break
		for i in range(out.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var h = out[i]
			out[i] = out[j]
			out[j] = h
		return out

	func groynes() -> void:
		var u := 8.0 + rng.randf() * 8.0
		var step := rng.randf_range(34, 46)
		if rng.randf() < 0.25 and not c.has("scenes"): return
		while u < long - 6:
			for k in 4 + rng.randi() % 2:
				var id := "be_groyne" + ("_y" if ax else "_x")
				var z: Vector2i = b.size(id)
				var p := at(u, 4.0 + 7.3 * k) - z / 2
				b.put(id, p.x, p.y, 0, {"name": "Groyne", "desc": "Posts in a row, to keep the sand here. The sand has gone round them."})
			u += step

	func litter(u0: float) -> void:
		for i in 13: some("wh_wrack", rng.randf_range(6, long - 7), rng.randf_range(0.5, 3.5), 2.0, {"flat": true, "solid": false, "name": "Seaweed", "desc": "The line the last tide drew. Corks, bottle tops, a doll's arm."})
		for i in 7: some("be_log_" + ("a" if i % 2 else "b"), rng.randf_range(8, long - 9), rng.randf_range(-6, 8), 3.0, {"name": "Driftwood", "desc": "A whole tree, bleached like a bone. There are no trees on this coast."}, pick(["a", "c"]))
		for i in 6: some("wh_mussels", rng.randf_range(10, long - 11), rng.randf_range(36, 54), 3.0, {"flat": true, "solid": false, "name": "Mussels"})
		for i in 5: some(pick(["wh_shells_x", "wh_shells_y"]), rng.randf_range(10, long - 11), rng.randf_range(2, 20), 3.0, {"flat": true, "solid": false, "name": "Shells"})
		for i in 3: some(pick(["wh_buoy_r", "wh_buoy_g"]), rng.randf_range(10, long - 11), rng.randf_range(4, 48), 4.0, {"name": "Buoy", "desc": "It has come a long way from whatever it was warning people of."})
		for i in 4: some("be_brush", rng.randf_range(10, long - 11), rng.randf_range(-16, -9), 3.0, {"name": "Brushwood fence", "desc": "To keep the dune at home."}, "a")
		for i in 2: box(pick(["crate", "w_crate_wood"]), rng.randf_range(16, long - 17), rng.randf_range(1, 30), "sh_small", "Washed ashore", "Nailed shut, and wet through.")
		# the bottle: not on every beach, and always where one would walk (quest bp_bottles)
		if rng.randf() < float(c.get("bottle", 0.62)):
			some("be_bottle", clampf(u0 + rng.randf_range(-34, 34), 12, long - 13), 1.6, 2.5, {"id": "sh_bottle", "solid": false, "name": "A bottle", "dialogue": "bp_bottle", "desc": "Green glass, a cork, sealing wax. There is paper in it.", "if": "num('bp_n') < 7"})

	func people() -> void:
		for g in grp:
			var p := at(float(g[0]), float(g[1]))
			if String(g[2]) != "":
				var left := int(g[3])
				for k in 60:
					if left <= 0: break
					var z := p + Vector2i(rng.randi_range(-6, 6), rng.randi_range(-4, 4))
					var d := bed_at(z)
					if d < -0.1 or d > 0.75 or not b.tile_ok(z, true): continue
					b.actors.append({"tpl": g[2], "x": z.x, "y": z.y, "face": rng.randi() % 8})
					b.used[z] = true
					left -= 1
				continue
			var lists: Array = S._foes({"danger": c["danger"], "region": c.get("region", "")}, rng, 3)
			for l in lists:
				if (l as Array).is_empty(): continue
				if not (DB.actors.get(String((l as Array)[0]), {}).get("tags", []) as Array).has("human"): continue
				(l as Array).resize(mini((l as Array).size(), 2 + int(c["danger"]) / 2 + rng.randi() % 2))
				S._group(b, l, p + Vector2i(1, 2))
				break
		if not c.has("scenes") and rng.randf() < 0.30:      # somebody who lives from what the sea brings
			for k in 20:
				var p := at(rng.randf_range(30, long - 31), rng.randf_range(-3, 3))
				if Vector2(p - Vector2i(int(b.spawns["default"][0]), int(b.spawns["default"][1]))).length() < 12 or not b.tile_ok(p, true): continue
				b.actors.append({"tpl": "sh_comber", "id": "sh_comber", "x": p.x, "y": p.y, "face": 2, "wander": 4})
				b.used[p] = true
				break

	func emit(ctx: Dictionary, bio: Dictionary) -> Dictionary:
		for i in b.props.size():
			if not b.props[i].has("id"): b.props[i]["id"] = "sh%d" % i
		for i in b.actors.size():
			if not b.actors[i].has("id"): b.actors[i]["id"] = "sha%d" % i
		var n := 0
		for p in ctx["sites"]:
			var r: Rect2i = p["r"]
			places.append({"name": p["name"], "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y})
		for p in places:
			n += 1
			b.triggers.append({"id": "sh_place%d" % n, "x": p["x"] - 1, "y": p["y"] - 1, "w": p["w"] + 2, "h": p["h"] + 2, "stop": false, "do": [say("Discovered: %s." % p["name"]), "xp(%d)" % O.DISCOVER_XP]})
		var cf: Dictionary = Sh.conf()
		var nm := String(c.get("name", ""))
		if nm == "": nm = String(cf["names"][int(c["seed"]) % (cf["names"] as Array).size()])
		var wt: Array = ["fog", "fog", "overcast", "overcast", "clear", "clear", "rain", "storm"]
		if DB.regions.get(String(c.get("region", "")), {}).has("weather"): wt = (DB.regions[String(c["region"])]["weather"] as Array).duplicate()
		var meta := {"id": c["id"], "name": nm, "outdoor": true, "region": String(c.get("region", "")), "biome": String(bio["id"]), "weather": wt, "music": "wasteland", "amb": "sea" if Sh.has_amb() else "wind", "generated": true, "seed": int(c["seed"]),
			"shore": side, "surf": 1.0, "ships": ships, "blocks": blocks, "places": places, "grown": true, "tidy": true, "spawn_face": {"n": 6, "s": 2, "w": 4, "e": 0}[side], "core": [0, 0, b.w, b.h]}
		if c.has("first"): meta["first_enter"] = c["first"]
		var rows: Array = []
		for y in b.h:
			var r := ""
			for x in b.w:
				var z := bed_at(Vector2i(x, y))
				r += "~" if z >= 2.0 else String.chr(97 + clampi(int(round((z + 1.2) / 0.15)), 0, 25))
			rows.append(r)
		meta["tide"] = {"rows": rows, "line": Array(s).map(func(v): return snappedf(v, 0.1))}
		var def: Dictionary = b.to_def(meta)
		for k in ["ways", "gn", "gbase", "edge_busy"]: def.erase(k)
		# out: the side of the land, and along the beach on both sides as far as one can walk
		var far := DEEP - 32
		var land := {"n": [0, b.h - 1, b.w, 1], "s": [0, 0, b.w, 1], "w": [b.w - 1, 0, 1, b.h], "e": [0, 0, 1, b.h]}[side] as Array
		var ex: Array = [{"x": land[0], "y": land[1], "w": land[2], "h": land[3], "to": "world", "name": "Inland"}]
		for u in [0, long - 1]:
			var p := t(u, 1)
			var z := t(u, far)
			ex.append({"x": mini(p.x, z.x), "y": mini(p.y, z.y), "w": absi(p.x - z.x) + 1, "h": absi(p.y - z.y) + 1, "to": "world", "name": "Along the beach"})
		def["exits"] = ex
		return def

static func has_amb() -> bool: return ResourceLoader.exists("res://assets/audio/amb/sea.ogg")
