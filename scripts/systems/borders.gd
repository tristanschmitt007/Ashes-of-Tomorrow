extends RefCounted
## Map borders (data/borders.json): what closes an edge of a map. Not every edge of every map is a way out any more.
##
## Edges: "n" (y = 0) and "w" (x = 0) are the rear edges on screen, "s" (y = h - 1) and "e" (x = w - 1) the front ones.
## Kinds:
##   "<kit>"       a rock face of that kit (rear edges only): panels in a row just outside the map, their foot on the
##                 edge row, one to three tiers stepping back and up, so the top is often out of view. The two
##                 families of walls (the mesa kit "oed"/"tod" and the Tripo faces) are never mixed on a map: a map
##                 uses one kit.
##   "low:<kit>"   low rocks, rubble and spires of a mesa kit (front edges: they do not hide the map behind them and
##                 turn see-through like any big object while somebody stands behind, scripts/world/ext/ambient.gd)
##   "trees"       a dense line of the biome's trees and bushes on the edge row and a few rows beyond it
##   "fence_chain", "fence_wood"   a fence along the edge row
##   "water"       a band of water along the edge (the caller lays the water: scripts/systems/mapgen.gd)
##
## plan(seed, biome, open, room) decides, apply(def, plan, seed, bio) builds: it adds props with "border": true,
## removes the exits of the closed edges and notes def["border"] = {"closed": {edge: kind}, "rects": [[x, y, w, h]..]}
## (the rects are where rock stands outside the map: scripts/world/ext/flora.gd grows nothing there).
## Wall sprites are made by tools/art_cliffs.py; a prop may carry "lift" (metres above the ground, MapView._add_prop).

const FILE := "res://data/borders.json"
const EDGES := ["n", "e", "s", "w"]

static var _data: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json(FILE, {})
		_data = d if d is Dictionary else {}
	return _data

static func kit(id: String) -> Dictionary:
	return (data().get("kits", {}) as Dictionary).get(id, {})

static func style(biome_id: String) -> Dictionary:
	var b: Dictionary = data().get("biomes", {})
	return b.get(biome_id, b.get("default", {}))

static func is_rear(edge: String) -> bool: return edge == "n" or edge == "w"
static func along_x(edge: String) -> bool: return edge == "n" or edge == "s"

static func edge_of(rect: Dictionary, w: int, h: int) -> String:
	## Which edge an exit rectangle lies on ("" = none: a gate inside the map).
	var rw := int(rect.get("w", 1)); var rh := int(rect.get("h", 1))
	var x := int(rect.get("x", 0)); var y := int(rect.get("y", 0))
	if rh == 1 and rw > 1: return "n" if y == 0 else ("s" if y == h - 1 else "")
	if rw == 1 and rh > 1: return "w" if x == 0 else ("e" if x == w - 1 else "")
	return ""

static func _weighted(rng: RandomNumberGenerator, table: Array) -> String:
	if table.is_empty(): return ""
	var total := 0.0
	for e in table: total += float(e[1])
	var r := rng.randf() * total
	for e in table:
		r -= float(e[1])
		if r <= 0.0: return String(e[0])
	return String(table[table.size() - 1][0])

static func pieces(kind: String, edge: String) -> Array:
	## The sprites a kind can use on an edge: [[prop id, weight]..], only those that exist.
	var man: Dictionary = DB.manifests["props"]
	var low := kind.begins_with("low:")
	var k := kit(kind.substr(4) if low else kind)
	var out: Array = []
	for e in k.get(("low_" if low else "") + ("x" if along_x(edge) else "y"), []):
		if man.has(String(e[0])): out.append(e)
	return out

static func usable(kind: String, edge: String, room: bool) -> bool:
	## Can this kind close this edge? Rock faces only stand at the rear; water needs room inside the map.
	if kind == "water": return room
	if kind == "trees": return true
	if kind.begins_with("fence_"): return (DB.manifests["props"] as Dictionary).has(kind)
	if not kind.begins_with("low:") and not is_rear(edge): return false
	return not pieces(kind, edge).is_empty()

static func plan(rng_seed: int, biome_id: String, open: Array, room: bool) -> Dictionary:
	## Which edges close and with what: {edge: kind}. `open`: edges that must stay a way out (the way in, roads).
	## Rock faces of two different kits never meet on one map.
	var st := style(biome_id)
	var out := {}
	if st.is_empty(): return out
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed ^ 0x5bd1e995
	var rock := ""
	for e in EDGES:
		var roll := rng.randf()
		var sub := rng.randi()
		if open.has(e) or roll >= float(st.get("close", 0.5)): continue
		var table: Array = []
		for c in st.get("rear" if is_rear(e) else "front", []):
			var kind := String(c[0])
			if not usable(kind, e, room): continue
			var fam := _family(kind)
			if fam != "" and rock != "" and fam != rock: continue
			table.append(c)
		if table.is_empty(): continue
		var r2 := RandomNumberGenerator.new()
		r2.seed = sub
		out[e] = _weighted(r2, table)
		if _family(String(out[e])) != "": rock = _family(String(out[e]))
	return out

static func _family(kind: String) -> String:
	## "mesa" or "tripo" for kinds made of rock sprites, "" for the rest.
	var k := kit(kind.substr(4) if kind.begins_with("low:") else kind)
	return String(k.get("family", ""))

static func rock_of(biome_id: String) -> String:
	## The rock face of a biome's rear edges ("alp" where the biome has none): what a door in the rock stands in.
	for c in style(biome_id).get("rear", []):
		if _family(String(c[0])) != "" and not String(c[0]).begins_with("low:"): return String(c[0])
	return "alp"

static func closed(def: Dictionary) -> Dictionary:
	return (def.get("border", {}) as Dictionary).get("closed", {})

static func apply(def: Dictionary, plan_: Dictionary, rng_seed: int, bio: Dictionary = {}) -> void:
	if plan_.is_empty(): return
	var w := int(def["w"]); var h := int(def["h"])
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed ^ 0x2c1b3c6d
	var props: Array = def["props"]
	var taken := {}
	for p in props: taken[Vector2i(int(p.get("x", 0)), int(p.get("y", 0)))] = true
	for a in def.get("actors", []): taken[Vector2i(int(a.get("x", 0)), int(a.get("y", 0)))] = true
	var rects: Array = []
	for e in EDGES:
		if not plan_.has(e): continue
		var kind := String(plan_[e])
		if kind == "trees": _trees(props, taken, rng, e, w, h, bio)
		elif kind.begins_with("fence_"): _fence(props, taken, e, w, h, kind)
		elif kind == "water": pass
		else: _rock(props, rects, rng, e, w, h, kind)
	var keep: Array = []
	for ex in def.get("exits", []):
		var ed := edge_of(ex, w, h)
		if ed == "" or not plan_.has(ed): keep.append(ex)
	def["exits"] = keep
	def["border"] = {"closed": plan_.duplicate(), "rects": rects}

static func _rock(props: Array, rects: Array, rng: RandomNumberGenerator, e: String, w: int, h: int, kind: String) -> void:
	var man: Dictionary = DB.manifests["props"]
	var low := kind.begins_with("low:")
	var k := kit(kind.substr(4) if low else kind)
	var table := pieces(kind, e)
	if table.is_empty(): return
	var ax := along_x(e)
	var span := w if ax else h
	var tr: Array = k.get("tiers", [1, 1])
	var tiers := 1 if low else rng.randi_range(int(tr[0]), int(tr[1]))
	var nm_ := String(k.get("low_name" if low else "name", "Rock"))
	for t in tiers:
		var p := -rng.randi_range(2, 5) - t * 3
		var stop := span + 2 + t * 3
		var back := t * int(k.get("back", 3))
		var i := 0
		var chain: Array = []
		while p < stop:
			var nm := _weighted(rng, table)
			var sz: Array = man[nm]["size"]
			chain.append([nm, p])
			p += int(sz[0]) if ax else int(sz[1])
		var end := String(k.get("end_x" if ax else "end_y", ""))
		if not low and end != "" and man.has(end): chain.append([end, p])       # where the wall stops it turns away from the map
		for c in chain:
			var nm := String(c[0])
			var sz: Array = man[nm]["size"]
			var d := int(sz[1]) if ax else int(sz[0])
			var pd := {"id": "bd_%s%d_%d" % [e, t, i], "prop": nm, "solid": true, "border": true}
			if t == 0: pd["name"] = nm_                  # no "look": a wall that lit up panel by panel under the mouse would show its joints
			match e:
				"n": pd["x"] = int(c[1]); pd["y"] = 1 - d - back
				"w": pd["x"] = 1 - d - back; pd["y"] = int(c[1])
				"s": pd["x"] = int(c[1]); pd["y"] = h - 1 + back
				_: pd["x"] = w - 1 + back; pd["y"] = int(c[1])
			if t > 0:
				pd["lift"] = t * float(k.get("rise", 5.0))
				pd["tint"] = String(k.get("far_tint", "#dcdde2"))
			props.append(pd)
			rects.append([int(pd["x"]) - 1, int(pd["y"]) - 1, int(sz[0]) + 2, int(sz[1]) + 2])
			i += 1

static func _pool(bio: Dictionary, key: String, fallback: Array) -> Array:
	var man: Dictionary = DB.manifests["props"]
	var out: Array = []
	for e in bio.get(key, []):
		if not (e is Array and e.size() >= 2 and man.has(String(e[0]))): continue
		var pdef: Dictionary = DB.props.get(String(e[0]), {})
		if pdef.has("container") or pdef.has("station") or pdef.has("use"): continue      # nothing to pick or open where nobody can get to (berry bushes)
		out.append(e)
	if out.is_empty():
		for f in fallback:
			if man.has(String(f)): out.append([f, 1])
	return out

static func _trees(props: Array, taken: Dictionary, rng: RandomNumberGenerator, e: String, w: int, h: int, bio: Dictionary) -> void:
	## The edge of a wood: trunk beside trunk on the edge row, thinner for three rows beyond it.
	var trees := _pool(bio, "trees", ["tree_dead", "tree_dead_b"])
	var bushes := _pool(bio, "bushes", ["bush_dry"])
	var ax := along_x(e)
	var span := w if ax else h
	var out_dir := -1 if is_rear(e) else 1
	var base := 0 if is_rear(e) else ((h - 1) if ax else (w - 1))
	var i := 0
	for row in 4:
		var chance := [0.62, 0.5, 0.4, 0.3][row] as float
		for p in range(-3 if row > 0 else 0, span + (3 if row > 0 else 0)):
			var q := base + out_dir * row
			var t := Vector2i(p, q) if ax else Vector2i(q, p)
			if taken.has(t): continue
			var r := rng.randf()
			var nm := ""
			if r < chance: nm = _weighted(rng, trees)
			elif row == 0 or r < chance + 0.2: nm = _weighted(rng, bushes)
			if nm == "": continue
			var pd := {"id": "bd_%s_t%d" % [e, i], "prop": nm, "x": t.x, "y": t.y, "border": true}
			if row == 0: pd["solid"] = true              # nobody squeezes through the hedge on the edge row
			props.append(pd)
			taken[t] = true
			i += 1

static func _fence(props: Array, taken: Dictionary, e: String, w: int, h: int, kind: String) -> void:
	var ax := along_x(e)
	var span := w if ax else h
	var q := 0 if is_rear(e) else ((h - 1) if ax else (w - 1))
	for p in span:
		var t := Vector2i(p, q) if ax else Vector2i(q, p)
		if taken.has(t): continue
		props.append({"id": "bd_%s_f%d" % [e, p], "prop": kind, "x": t.x, "y": t.y, "r": 0 if ax else 1, "solid": true, "border": true})
		taken[t] = true

static func for_site(def: Dictionary, rng_seed: int, bio: Dictionary) -> void:
	## Closes edges of a finished site where nothing leads out: not the way in, no road (def["edge_busy"], set by the
	## site builder). Nothing inside the map moves: rock stands outside it, fences and trees on the free edge row.
	var busy: Dictionary = def.get("edge_busy", {})
	def.erase("edge_busy")
	var force: Dictionary = def.get("border_force", {})      # an edge the builder wants closed with a given kind (a door in the rock)
	def.erase("border_force")
	if not def.get("outdoor", false) or def.has("border"): return
	var w := int(def["w"]); var h := int(def["h"])
	var open: Array = []
	for e in EDGES:
		if busy.get(e, true): open.append(e)
	var sp: Dictionary = def.get("spawns", {})
	for k in sp:
		var s: Array = sp[k]
		var x := int(s[0]); var y := int(s[1])
		if y <= 5 and not open.has("n"): open.append("n")
		if x <= 5 and not open.has("w"): open.append("w")
		if y >= h - 6 and not open.has("s"): open.append("s")
		if x >= w - 6 and not open.has("e"): open.append("e")
	var pl := {} if open.size() >= 4 else plan(rng_seed, String(bio.get("id", def.get("biome", ""))), open, false)
	for e in force:
		var kind := String(force[e])
		if not usable(kind, e, false): continue
		pl[e] = kind
		for o in pl.keys():                             # the two families of rock never meet on a map
			if o != e and _family(String(pl[o])) != "" and _family(String(pl[o])) != _family(kind): pl.erase(o)
	apply(def, pl, rng_seed, bio)
