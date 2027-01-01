extends RefCounted
## Outland: the wide land around every outdoor place. A generator (scripts/systems/sites.gd, scripts/systems/mapgen.gd) or an
## author (data/maps) makes the heart of a map, the core; grow() lays that core into a map several times as wide and deep:
##   * the ground of the core runs on (the same noise fields, def["gn"]), its roads wind on to the new edges (def["ways"]);
##   * about every 36 tiles there is something to find: farms, ruined streets, filling stations, camps, graveyards, orchards,
##     breakers' yards, craters ... each on a footpath that leads to the road network, with its name on the map of the area;
##   * enemies wait at some of them, never near the arrival point or near people who live in the core;
##   * lakes, and the trees, bushes and rocks of the biome in between.
## Same definition and seed give the same land. Nothing in the core changes but its place: with an offset every coordinate
## of the definition is shifted; maps with fixed coordinates in quests and saves (hand-made ones, places of older saves)
## only grow to the south and east, so that their coordinates stay what they were.
## The result carries "core": [x, y, w, h], "grown": true and "places": [{name, x, y, w, h}..].

const WILD := Vector2i(256, 256)         # open country
const SITE := Vector2i(288, 288)         # villages, camps, ruins, landmarks, entrances
const TOWN := Vector2i(304, 304)         # towns and parks
const STEP := 36                         # one thing to find per square of this size
const CONF := "res://data/outland.json"  # sizes, danger and enemy groups of the hand-made maps
const ROADS := ["asphalt", "asphalt_overgrown", "cobble", "gravel", "concrete", "concrete_cracked"]
const EDGES := ["n", "e", "s", "w"]
const DISCOVER_XP := 5

const BOX := {"farm": Vector2i(30, 23), "station": Vector2i(32, 20), "street": Vector2i(28, 18), "camp": Vector2i(15, 14), "traders": Vector2i(15, 14), "graves": Vector2i(15, 12),
	"yard": Vector2i(20, 14), "stones": Vector2i(14, 13), "rest": Vector2i(10, 9), "crater": Vector2i(14, 12), "dump": Vector2i(14, 11), "orchard": Vector2i(20, 15), "mast": Vector2i(16, 13)}
const NAMES := {"farm": ["Abandoned farm", "Hollow Acre", "The old homestead", "Rust Barn farm", "Silent farmstead", "Crow Acre"],
	"station": ["Dead filling station", "Roadside ruin", "The empty works", "Forgotten rest stop", "Shuttered roadhouse"],
	"street": ["Ruined street", "Broken hamlet", "Burnt row", "Nameless village", "Roofless houses"],
	"camp": ["Campsite in the wild", "Hidden camp", "Smouldering camp", "Drifters' hollow"], "traders": ["Travellers' fire", "Scavengers' rest"],
	"graves": ["Forgotten graveyard", "Field of markers", "Quiet ground"], "yard": ["Breakers' yard", "Car graveyard", "Rust row"],
	"stones": ["Standing rocks", "Boulder ring", "Wolf Stones"], "rest": ["Old well", "Wayside well", "Pilgrims' well"],
	"crater": ["Impact crater", "Scorched hollow", "Shell field"], "dump": ["Scrap heap", "Old tip", "Refuse hollow"],
	"orchard": ["Overgrown orchard", "Lost orchard", "Bitter orchard"], "mast": ["Relay mast", "Old listening post", "Signal hut"]}
const MORE := ["Far", "Lower", "Upper", "Northern", "Southern", "Little", "Lonely", "Last", "Second", "Outer", "Bleak", "Windy"]      # when a map has more places than names
const MIX := {"": {"farm": 3, "station": 2, "street": 3, "camp": 3, "traders": 1.2, "graves": 1.4, "yard": 1.6, "stones": 1.6, "rest": 1.4, "crater": 1, "dump": 1.4, "orchard": 0.8, "mast": 1.2},
	"ruins": {"street": 8, "station": 5, "yard": 3, "dump": 3, "farm": 0.4, "orchard": 0, "stones": 0.2}, "overgrown": {"street": 7, "station": 5, "yard": 3, "farm": 1, "stones": 0.4},
	"snowfield": {"stones": 5, "camp": 4, "street": 1, "station": 0.8, "farm": 1, "orchard": 0, "mast": 3}, "mountains": {"stones": 5, "camp": 4, "street": 1.5, "station": 0.8, "farm": 1.5, "orchard": 0, "mast": 3}, "deadzone": {"crater": 5, "graves": 3, "dump": 3, "farm": 1.5, "orchard": 0, "traders": 0.4},
	"forest": {"stones": 3, "camp": 4, "farm": 2, "station": 1.2, "street": 2, "graves": 2}, "orchard": {"orchard": 6, "farm": 5}, "plains": {"farm": 5, "orchard": 1.5},
	"swamp": {"camp": 4, "graves": 3, "station": 1, "orchard": 0.2, "crater": 0.5}, "heath": {"stones": 3, "graves": 2.5}, "coast": {"camp": 4, "dump": 2.5, "orchard": 0.2}}
const AT_FOES := ["camp", "street", "station", "farm", "yard", "stones", "dump", "crater", "mast"]
const HARMLESS := ["traders", "rest", "graves", "orchard"]

static var _S = null
static func S():
	if _S == null: _S = load("res://scripts/systems/sites.gd")
	return _S

# ================================================================ who calls it
static func for_site(def: Dictionary, c: Dictionary, rng_seed: int) -> void:
	## A place Sites has just built. A door in the rock stays on its edge.
	var gen := String(c.get("gen", ""))
	var stick := ""
	for e in def.get("border_force", {}): stick += String(e)
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	var settled := ["village", "town", "farm"].has(gen)
	grow(def, c, rng_seed, TOWN if gen == "town" or gen == "park" else SITE, stick, {"danger": danger, "groups": (danger if settled else 2 + danger), "settled": settled})

static func for_wild(def: Dictionary, enc: Dictionary, rng_seed: int) -> void:
	## Open country around an encounter: the way in stays at the edge of the map, so running away is as short as before.
	var c := {"region": String(def.get("region", "")), "danger": clampi(int(enc.get("danger", 1)), 1, 5), "name": String(def.get("name", ""))}
	if enc.has("biome"): c["biome"] = enc["biome"]
	var edge := String((def.get("road_edges", ["s"]) as Array)[0])
	grow(def, c, rng_seed, WILD, edge, {"danger": c["danger"], "groups": 2 + int(c["danger"]) / 2, "settled": false})

static func for_hand(def: Dictionary, map_id: String) -> void:
	## A hand-made map (DB.map): grows to the south and east, by the entry of data/outland.json.
	var conf: Dictionary = (DB.read_json(CONF, {}) as Dictionary).get(map_id, {})
	if not bool(def.get("outdoor", true)): return
	if conf.is_empty():
		if def.has("dam") and def.has("border_force"): _rock_only(def, map_id)
		return
	var c := {"region": String(def.get("region", "")), "danger": int(conf.get("danger", 1)), "name": String(def.get("name", ""))}
	if def.has("biome"): c["biome"] = def["biome"]
	grow(def, c, String(map_id).hash() & 0x7fffffff, Vector2i(int(conf["w"]), int(conf["h"])), "nw", {"danger": c["danger"], "groups": int(conf.get("groups", 2)), "settled": true})
	if def.has("border_force"):                      # rock along the two edges the core stands at: {"n": "tod", "w": "tod"}
		def["edge_busy"] = {"n": true, "e": true, "s": true, "w": true}
		S().Borders.for_site(def, String(map_id).hash() & 0x7fffffff, S().biome(c))

static func _rock_only(def: Dictionary, map_id: String) -> void:
	## A map that does not grow, but has rock along its rear edges (Talsperre Kaltwasser). "border_gap": {"n": [from, to]} = no rock there:
	## the wall of the dam stands in its place, and nothing takes root behind it.
	var c := {"region": String(def.get("region", "")), "biome": String(def.get("biome", "")), "name": String(def.get("name", ""))}
	def["edge_busy"] = {"n": true, "e": true, "s": true, "w": true}
	S().Borders.for_site(def, String(map_id).hash() & 0x7fffffff, S().biome(c))
	var gap: Dictionary = def.get("border_gap", {})
	for e in gap:
		var a := int(gap[e][0])
		var b := int(gap[e][1])
		var keep: Array = []
		for p in def["props"]:
			var q := int(p["x"]) if e == "n" or e == "s" else int(p["y"])
			if not (String(p.get("id", "")).begins_with("bd_" + String(e)) and q >= a and q < b): keep.append(p)
		def["props"] = keep
		if def.has("border"): def["border"]["rects"].append([a, -24, b - a, 24] if e == "n" else [-24, a, 24, b - a])

static func for_saved(def: Dictionary) -> void:
	## A small place out of an older save: it grows to the south and east, so everything the save knows stays where it is.
	if not bool(def.get("outdoor", false)) or bool(def.get("grown", false)) or int(def.get("lvl", 0)) > 0: return
	var c := {"region": String(def.get("region", "")), "danger": 2, "name": String(def.get("name", ""))}
	if def.has("biome"): c["biome"] = def["biome"]
	var loc := String(def.get("loc", ""))
	if loc != "": c = S().conf(loc)
	for pd in def.get("props", []):                  # what closed the two old edges is taken away
		var id := String(pd.get("id", ""))
		if bool(pd.get("border", false)) and (id.begins_with("bd_s") or id.begins_with("bd_e")): pd["removed"] = true
	var closed: Dictionary = (def.get("border", {}) as Dictionary).get("closed", {})
	closed.erase("s")
	closed.erase("e")
	var gen := String(c.get("gen", ""))
	var settled := ["village", "town", "farm"].has(gen)
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	grow(def, c, String(def.get("id", "x")).hash() & 0x7fffffff, SITE, "nw", {"danger": danger, "groups": danger if settled else 2 + danger, "settled": settled})
	# the new edges in the south and east; what the save has closed in the north and west stays closed
	var old: Dictionary = def.get("border", {})
	def.erase("border")
	var n0 := (def["props"] as Array).size()
	var busy: Dictionary = def.get("edge_busy", {})
	busy["n"] = true
	busy["w"] = true
	def["edge_busy"] = busy
	S().Borders.for_site(def, String(def.get("id", "x")).hash() & 0x7fffffff, S().biome(c))
	for i in range(n0, (def["props"] as Array).size()): def["props"][i]["id"] = "g" + String(def["props"][i]["id"])
	if not old.is_empty():
		var bd: Dictionary = def.get("border", {"closed": {}, "rects": []})
		bd["closed"].merge(old.get("closed", {}))
		for r in old.get("rects", []):
			if int(r[0]) < 0 or int(r[1]) < 0: bd["rects"].append(r)
		def["border"] = bd
	def["tidy"] = true

# ================================================================ the work
static func grow(def: Dictionary, c: Dictionary, rng_seed: int, size: Vector2i, stick: String, opt: Dictionary) -> void:
	## stick: letters of the edges the core stays at ("" = it goes to the middle, "nw" = no coordinate changes).
	var cw := int(def["w"])
	var ch := int(def["h"])
	var W := maxi(size.x, cw)
	var H := maxi(size.y, ch) + ((maxi(size.y, ch) - ch) & 1)      # an even shift: odd rows of hexes stay odd rows
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("outland:%d" % rng_seed)
	var ox := (W - cw) / 2 + rng.randi_range(-10, 10)
	var oy := (H - ch) / 2 + rng.randi_range(-10, 10)
	if stick.contains("w"): ox = 0
	elif stick.contains("e"): ox = W - cw
	if stick.contains("n"): oy = 0
	elif stick.contains("s"): oy = H - ch
	ox = clampi(ox, 0, W - cw)
	oy = clampi(oy & ~1, 0, H - ch)
	var core := Rect2i(ox, oy, cw, ch)
	var bio: Dictionary = S().biome(c)
	var st: Dictionary = S()._style(c)
	var b = S().B.new()
	b.setup(W, H, hash("land:%d" % rng_seed), String(bio["ground"][0][0]))
	for e in bio["ground"]: b.soil.append(String(e[0]))
	_ground(b, def, bio, core, rng)
	var ways := _ways(def, core, b)
	_paste(b, def, core)
	var first_prop: int = b.props.size()
	var first_actor: int = b.actors.size()
	var ctx := {"b": b, "c": c, "bio": bio, "st": st, "core": core, "rng": rng, "net": [], "roads": [], "busy": {"n": false, "e": false, "s": false, "w": false},
		"danger": int(opt.get("danger", 1)), "sites": [], "boxes": [], "path": String(bio["path"])}
	for wy in ways: _road(ctx, wy)
	_choose(ctx, def)
	for p in ctx["sites"]: _link(ctx, p)
	for p in ctx["sites"]: _build(ctx, p)
	var sp: Array = b.spawns.get("from_world", b.spawns.get("default", [ox + cw / 2, oy + ch / 2]))
	var from := Vector2i(int(sp[0]), int(sp[1]))
	_foes(ctx, from, int(round(int(opt.get("groups", 2)) * W * H / 43000.0)), bool(opt.get("settled", false)))
	_road_life(ctx)
	var lakes := _lakes(ctx, def, rng_seed)
	S()._wild(b, bio, core)
	_turned(b, first_prop)
	_prune(b, from, first_prop, first_actor, lakes)
	b.props.append_array(S().MapGen.Lakes.banks(lakes, rng_seed, DB.biomes.get(String(bio["id"]), {}).get("banks", [])))
	_emit(ctx, def, lakes, first_prop, first_actor)

static func _ground(b, def: Dictionary, bio: Dictionary, core: Rect2i, rng: RandomNumberGenerator) -> void:
	var W: int = b.w
	var H: int = b.h
	var layers: Array = def.get("gn", [])
	var own := layers.is_empty()
	if own: layers = _own_layers(bio, rng)
	elif def.has("gbase"): b.fl.fill(String(def["gbase"]))
	var dx := 0 if own else core.position.x
	var dy := 0 if own else core.position.y
	for L in layers:
		var nz := _noise(L)
		var th := float(L["th"])
		var k := float(L.get("k", 1.0))
		var ax := float(L.get("dx", 0.0)) - dx
		var ay := float(L.get("dy", 0.0)) - dy
		var ft := String(L["fl"])
		for y in H:
			var r := y * W
			var ny := (y + ay) * k
			for x in W:
				if nz.get_noise_2d((x + ax) * k, ny) > th: b.fl[r + x] = ft
	if own:
		# the ground at the edge of a core without noise fields reaches out in tongues
		var nz := FastNoiseLite.new()
		nz.seed = int(rng.randi() & 0x7fffffff)
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = 0.13
		var fk: Dictionary = def["floor_key"]
		for y in range(maxi(0, core.position.y - 7), mini(H, core.end.y + 7)):
			for x in range(maxi(0, core.position.x - 7), mini(W, core.end.x + 7)):
				if core.has_point(Vector2i(x, y)): continue
				var cx := clampi(x, core.position.x, core.end.x - 1)
				var cy := clampi(y, core.position.y, core.end.y - 1)
				var ft := String(fk.get(String(def["floor"][cy - core.position.y])[cx - core.position.x], ""))
				if b.soil.has(ft) and maxi(absi(x - cx), absi(y - cy)) < 1.6 + (nz.get_noise_2d(x, y) + 1.0) * 2.8: b.fl[y * W + x] = ft

static func _noise(L: Dictionary) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = int(L["s"])
	nz.frequency = float(L["f"])
	nz.fractal_octaves = int(L.get("o", 2))
	return nz

static func _own_layers(bio: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	var g: Array = bio["ground"]
	var total := 0.0
	for e in g: total += float(e[1])
	for i in range(1, mini(4, g.size())):
		if ROADS.has(String(g[i][0])): continue
		var L := {"s": int(rng.randi() & 0x7fffffff), "f": 0.04, "o": 2, "fl": String(g[i][0]), "th": 0.0}
		var nz := _noise(L)
		var vals := PackedFloat32Array()
		for y in range(0, 200, 5):
			for x in range(0, 200, 5): vals.append(nz.get_noise_2d(x, y))
		vals.sort()
		L["th"] = vals[clampi(int((1.0 - clampf(float(g[i][1]) / total, 0.0, 0.9)) * vals.size()), 0, vals.size() - 1)]
		out.append(L)
	return out

static func _ways(def: Dictionary, core: Rect2i, b) -> Array:
	## The roads that leave the core: [{"e": edge, "p": first tile along that edge, "n": width}..], in tiles of the core.
	if def.has("ways"): return def["ways"]
	var out: Array = []
	var fk: Dictionary = def.get("floor_key", {})
	for ex in def.get("exits", []):
		var ew := int(ex.get("w", 1))
		var eh := int(ex.get("h", 1))
		var ex0 := int(ex["x"])
		var ey0 := int(ex["y"])
		var e := ""
		if eh == 1 and ey0 == 0: e = "n"
		elif eh == 1 and ey0 == core.size.y - 1: e = "s"
		elif ew == 1 and ex0 == 0: e = "w"
		elif ew == 1 and ex0 == core.size.x - 1: e = "e"
		if e == "": continue
		var along := e == "n" or e == "s"
		var best := Vector2i(0, 0)
		var run := 0
		var a0 := ex0 if along else ey0
		var n := ew if along else eh
		for i in n + 1:
			var ft := ""
			if i < n: ft = String(fk.get(String(def["floor"][ey0 if along else ey0 + i])[ex0 + i if along else ex0], ""))
			if ROADS.has(ft) and not (b.soil.has(ft) and n > 20): run += 1
			else:
				if run > best.y: best = Vector2i(a0 + i - run, run)
				run = 0
		if best.y == 0: best = Vector2i(a0 + n / 2 - 1, mini(2, n))
		if best.y > 10: best = Vector2i(best.x + (best.y - 10) / 2, 10)
		out.append({"e": e, "p": best.x, "n": best.y})
	return out

static func _paste(b, def: Dictionary, core: Rect2i) -> void:
	## The core with everything in it, shifted to its place.
	var o := core.position
	var fk: Dictionary = def["floor_key"]
	var wk: Dictionary = def.get("wall_key", {})
	var wrows: Array = def.get("walls", [])
	for y in core.size.y:
		var row := String(def["floor"][y])
		var wrow := String(wrows[y]) if y < wrows.size() else ""
		for x in core.size.x:
			var i: int = (y + o.y) * b.w + x + o.x
			b.fl[i] = String(fk.get(row[x], "")) if x < row.length() else ""
			if x < wrow.length(): b.wl[i] = String(wk.get(wrow[x], ""))
	b.props = def.get("props", [])
	b.actors = def.get("actors", [])
	b.zones = def.get("zones", [])
	b.spawns = def.get("spawns", {})
	b.triggers = def.get("triggers", [])
	if o != Vector2i.ZERO:
		for list in [b.props, b.actors, b.zones, b.triggers, def.get("lakes", [])]:
			for e in list:
				if not e.has("x"): continue
				e["x"] = int(e["x"]) + o.x
				e["y"] = int(e["y"]) + o.y
				if e.get("night") is Array: e["night"] = [int(e["night"][0]) + o.x, int(e["night"][1]) + o.y]
		for k in b.spawns: b.spawns[k] = [int(b.spawns[k][0]) + o.x, int(b.spawns[k][1]) + o.y]
		for k in ["focus"]:
			if def.get(k) is Array: def[k] = [int(def[k][0]) + o.x, int(def[k][1]) + o.y]
		if def.get("caravan_spots") is Array:
			var cs: Array = []
			for s in def["caravan_spots"]: cs.append([int(s[0]) + o.x, int(s[1]) + o.y])
			def["caravan_spots"] = cs
	for pd in b.props:
		if bool(pd.get("removed", false)): continue
		var nm := String(pd.get("prop", ""))
		var sol: bool = bool(pd.get("solid", DB.props.get(nm, {}).get("solid", not pd.get("flat", false)))) and not pd.has("door") and not pd.has("if")
		var s: Vector2i = b.size(nm, int(pd.get("r", 0)))
		for dy in s.y:
			for dx in s.x:
				var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
				b.used[t] = true
				if sol: b.hard[t] = true
	for q in def.get("blocks", []):                  # walls and wrecks that are part of a picture (tools/kit.py)
		for dy in int(q[3]):
			for dx in int(q[2]):
				var t := Vector2i(int(q[0]) + dx, int(q[1]) + dy)
				b.used[t] = true
				b.hard[t] = true
	for ad in b.actors: b.used[Vector2i(int(ad["x"]), int(ad["y"]))] = true
	for l in def.get("lakes", []):
		var pl: Dictionary = S().MapGen.Lakes.plan(String(l["id"]), int(l["x"]), int(l["y"]))
		for t in pl:
			b.used[t] = true
			if pl[t] != ",": b.hard[t] = true

# ---------------------------------------------------------------- roads and paths
static func _dry(b, t: Vector2i, ft: String, kp: bool) -> void:
	b.setf(t.x, t.y, ft, kp)

static func _road(ctx: Dictionary, wy: Dictionary) -> void:
	## Carries a road on from the edge of the core to the edge of the map, in a wide bend, with the shoulders it had.
	var b = ctx["b"]
	var core: Rect2i = ctx["core"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var e := String(wy["e"])
	var n := int(wy["n"])
	var ax := e == "n" or e == "s"                              # its cross-section lies along x
	var l0: int = int(wy["p"]) + (core.position.x if ax else core.position.y)
	var at: int = {"n": core.position.y, "s": core.end.y - 1, "w": core.position.x, "e": core.end.x - 1}[e]
	var dir := -1 if e == "n" or e == "w" else 1
	var D: int = {"n": core.position.y, "s": b.h - core.end.y, "w": core.position.x, "e": b.w - core.end.x}[e]
	(ctx["busy"] as Dictionary)[e] = true
	if D <= 0: return
	var prof: Array = []                                        # [offset, floor, kept]
	for i in range(-3, n + 3):
		var t := Vector2i(l0 + i, at) if ax else Vector2i(at, l0 + i)
		var ft: String = b.f(t.x, t.y)
		var on := i >= 0 and i < n
		if on: prof.append([i, ft if ft != "" and ft != "water" else String(ctx["path"]), true])
		elif ROADS.has(ft) and not b.soil.has(ft): prof.append([i, ft, false])
	var span: int = b.w if ax else b.h
	var amp := minf(D * 0.34, 26.0)
	var goal := clampi(l0 + int(rng.randf_range(-amp, amp)), 9, span - 10 - n)
	var ph := rng.randf() * TAU
	var prev := 0
	for k in range(1, D + 1):
		var t := float(k) / D
		var off := int(round((goal - l0) * smoothstep(0.0, 1.0, t) + sin(t * PI) * sin(t * 7.0 + ph) * minf(4.0, D * 0.05)))
		var y := at + dir * k
		for q in prof:
			for o in range(mini(prev, off), maxi(prev, off) + 1):
				var l := l0 + o + int(q[0])
				var p := Vector2i(l, y) if ax else Vector2i(y, l)
				if not q[2] and b.keep.has(p): continue
				_dry(b, p, String(q[1]), bool(q[2]))
		prev = off
		var mid := Vector2i(l0 + off + n / 2, y) if ax else Vector2i(y, l0 + off + n / 2)
		if k % 3 == 0: (ctx["net"] as Array).append(mid)
		(ctx["roads"] as Array).append([mid, ax, n])

static func _free_box(ctx: Dictionary, r: Rect2i) -> bool:
	var b = ctx["b"]
	if r.position.x < 5 or r.position.y < 5 or r.end.x > b.w - 5 or r.end.y > b.h - 5: return false
	if (ctx["core"] as Rect2i).grow(3).intersects(r): return false
	for q in ctx["boxes"]:
		if (q as Rect2i).grow(3).intersects(r): return false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if b.keep.has(Vector2i(x, y)): return false
	return true

static func _choose(ctx: Dictionary, _def: Dictionary) -> void:
	## What lies where: one thing per square of STEP tiles, never the same one twice in a row.
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var mix: Dictionary = (MIX[""] as Dictionary).duplicate()
	mix.merge(MIX.get(String(ctx["bio"]["id"]), {}), true)
	var table: Array = []
	for k in mix: table.append([k, float(mix[k])])
	var nx := maxi(1, int(round(float(b.w) / STEP)))
	var ny := maxi(1, int(round(float(b.h) / STEP)))
	var last := ""
	var names := {}
	for gy in ny:
		for gx in nx:
			for tries in 5:
				var total := 0.0
				for e in table: total += e[1]
				var roll := rng.randf() * total
				var kind := "camp"
				for e in table:
					roll -= e[1]
					if roll <= 0.0:
						kind = e[0]
						break
				if kind == last: continue
				var bx: Vector2i = BOX[kind]
				var cell := Vector2(float(b.w) / nx, float(b.h) / ny)
				var p := Vector2i(int(gx * cell.x + rng.randf_range(0.0, maxf(1.0, cell.x - bx.x))), int(gy * cell.y + rng.randf_range(0.0, maxf(1.0, cell.y - bx.y))))
				p = Vector2i(clampi(p.x, 5, b.w - 6 - bx.x), clampi(p.y, 5, b.h - 6 - bx.y))
				var r := Rect2i(p, bx)
				if not _free_box(ctx, r): continue
				(ctx["boxes"] as Array).append(r)
				var nm := String(NAMES[kind][rng.randi() % (NAMES[kind] as Array).size()])
				if names.has(nm):
					for alt in NAMES[kind]:
						if not names.has(alt): nm = alt
					for k in 12:
						if not names.has(nm): break
						nm = "%s %s" % [MORE[rng.randi() % MORE.size()], String(NAMES[kind][rng.randi() % (NAMES[kind] as Array).size()]).trim_prefix("The ").to_lower()]
				names[nm] = true
				(ctx["sites"] as Array).append({"kind": kind, "r": r, "name": nm, "hub": r.position + bx / 2, "foes": false})
				last = kind
				break

static func _link(ctx: Dictionary, p: Dictionary) -> void:
	## A trodden path from the thing to the nearest road or path.
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var hub: Vector2i = p["hub"]
	var best := Vector2i(-1, -1)
	var bd := 1.0e9
	for q: Vector2i in ctx["net"]:
		var d := float((q - hub).length_squared())
		if d < bd:
			bd = d
			best = q
	if best.x < 0: best = (ctx["core"] as Rect2i).get_center()
	var a := Vector2(hub)
	var z := Vector2(best)
	var n := int(maxf(absf(z.x - a.x), absf(z.y - a.y)) * 3.0) + 1
	var side := Vector2(-(z - a).y, (z - a).x).normalized()
	var wob := minf(5.0, a.distance_to(z) * 0.12)
	var ph := rng.randf() * TAU
	var prev := hub
	var ft := String(ctx["path"])
	if ft.begins_with("asphalt"): ft = "gravel"
	for i in n + 1:
		var t := float(i) / n
		var q := a.lerp(z, t) + side * sin(t * PI) * sin(t * 5.0 + ph) * wob
		var c := Vector2i(int(round(q.x)), int(round(q.y)))
		if c == prev and i > 0: continue
		for s in [c, Vector2i(prev.x, c.y)]:
			if not b.inb(s.x, s.y) or (ctx["core"] as Rect2i).has_point(s): continue
			var here: String = b.f(s.x, s.y)
			if b.keep.has(s) and ROADS.has(here): continue
			b.setf(s.x, s.y, ft if rng.randf() < 0.8 or here == "water" or here == "toxic" else here, true)
		prev = c
		if i % 9 == 0: (ctx["net"] as Array).append(c)

static func _lane(ctx: Dictionary, a: Vector2i, z: Vector2i) -> void:
	## A short path with one corner inside a place.
	var b = ctx["b"]
	for x in range(mini(a.x, z.x), maxi(a.x, z.x) + 1): b.setf(x, a.y, String(ctx["path"]), true)
	for y in range(mini(a.y, z.y), maxi(a.y, z.y) + 1): b.setf(z.x, y, String(ctx["path"]), true)

# ---------------------------------------------------------------- the things to find
static func _clear(b, r: Rect2i, kept := false) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			if b.used.has(t) or b.is_wall(x, y) or (not kept and b.keep.has(t)): return false
	return true

static func _house(ctx: Dictionary, id: String, r: Rect2i, lay: String, name: String, hub: Vector2i) -> Dictionary:
	## One of the 3D buildings somewhere in `r`, its door joined to the hub of the place.
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var B: Dictionary = S().Buildings.db()
	if not S().Buildings.has(id): return {}
	var sz := Vector2i(int(B[id]["size"][0]), int(B[id]["size"][1]))
	for tries in 14:
		var p := Vector2i(rng.randi_range(r.position.x, maxi(r.position.x, r.end.x - sz.x)), rng.randi_range(r.position.y, maxi(r.position.y, r.end.y - sz.y)))
		if not _clear(b, Rect2i(p, sz).grow(1)): continue
		var info: Dictionary = S()._tb_at(b, id, p.x, p.y, "house", name, {"open": rng.randf() < 0.6}, lay)
		if info.is_empty(): return {}
		var out: Vector2i = info["out"]
		if String(B[id].get("side", "e")) == "e": _lane(ctx, out, Vector2i(maxi(out.x, hub.x), hub.y))
		else:
			for y in range(mini(out.y, hub.y), maxi(out.y, hub.y) + 1): b.setf(out.x, y, String(ctx["path"]), true)
			_lane(ctx, Vector2i(out.x, hub.y), hub)
		S()._furnish(b, info, int(ctx["danger"]), 0.7)
		b.keep_rect(p.x - 1, p.y - 1, sz.x + 4, sz.y + 4)       # no tree against its walls or right in front of it
		return info
	return {}

static func _cache(ctx: Dictionary, at: Vector2i, chance := 1.0) -> void:
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	if rng.randf() > chance: return
	var danger := int(ctx["danger"])
	var good := rng.randf() < 0.12 + 0.07 * danger
	for o in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0)]:
		var cont := {"loot": "wl_cache_good" if good else "wl_cache"}
		if good: cont["lock"] = 15 + 10 * danger
		if not b.put(["footlocker"] if good else ["w_crate_wood", "crate"], at.x + o.x, at.y + o.y, 0, {"container": cont, "name": "Hidden footlocker" if good else "Abandoned crate"}).is_empty(): return

static func _build(ctx: Dictionary, p: Dictionary) -> void:
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var r: Rect2i = p["r"]
	var hub: Vector2i = p["hub"]
	var x := r.position.x
	var y := r.position.y
	var c: Dictionary = ctx["c"]
	var st: Dictionary = ctx["st"]
	var danger := int(ctx["danger"])
	var bid := String(ctx["bio"]["id"])
	for yy in range(y, r.end.y):                                  # dry ground
		for xx in range(x, r.end.x):
			if b.f(xx, yy) == "water" or b.f(xx, yy) == "toxic": b.setf(xx, yy, String(ctx["bio"]["ground"][0][0]))
	match String(p["kind"]):
		"farm":
			var hid: String = ["tb_farm_porch", "tb_ranch", "tb_farm"][rng.randi() % 3]
			_house(ctx, hid, Rect2i(x + 1, y + 1, 12, 13), "home_ruin" if rng.randf() < 0.75 else "home", "Farmhouse", hub)
			if rng.randf() < 0.6: _house(ctx, "tb_barn", Rect2i(x + 1, r.end.y - 8, 15, 8), "barn_ruin", "Barn", hub)
			var f := Rect2i(r.end.x - 11, y + 1, 11, 9)
			if _clear(b, f): S()._field(b, st, f, Vector2i(f.position.x, f.position.y + 4), ["w_spikefruit", "w_rosette", "bush_dry"])
			var f2 := Rect2i(r.end.x - 11, r.end.y - 9, 11, 9)
			if rng.randf() < 0.5 and _clear(b, f2): S()._field(b, st, f2, Vector2i(f2.position.x, f2.position.y + 4), ["bush_dry", "w_rosette"])
			b.put(["w_well", "well"], hub.x - 2, hub.y + 2, 0, {"name": "Farm well", "use": ["quench(100)", "sfx('drink')"]})
			b.put("sack_pile", hub.x + 2, hub.y - 2)
			b.put("barrel", hub.x + 3, hub.y - 2)
			_cache(ctx, hub + Vector2i(1, 4), 0.5)
		"station":
			var set_: Array = [["tb_station", "station_ruin"], ["tb_diner", "diner_ruin"], ["tb_garage", "garage_ruin"], ["tb_brick", "blockhouse_ruin"], ["tb_factory", "factory_ruin"], ["tb_shop", "shop_ruin"]]
			var k: Array = set_[rng.randi() % set_.size()]
			var fl: String = S()._floor(["asphalt_overgrown" if bid == "overgrown" or bid == "forest" else "asphalt", "asphalt"], "gravel")
			b.fill(hub.x - 2, y + 2, r.end.x - hub.x + 1, r.size.y - 4, fl)
			var info := _house(ctx, String(k[0]), Rect2i(x + 1, y + 1, 21, 17), String(k[1]), String(p["name"]), Vector2i(hub.x + 7, hub.y))
			_lane(ctx, hub, Vector2i(hub.x + 7, hub.y))
			for i in 4: S()._wreck(b, r.end.x - 7 + (i % 2), y + 2 + i * 4, true, false)
			b.put(["w_streetlamp_broken", "lamp_post"], r.end.x - 9, y + 3)
			b.put("barrel", r.end.x - 9, r.end.y - 3)
			if info.is_empty(): b.put("t_ruin", x + 4, y + 4, 0, {"name": "Collapsed building"})
			_cache(ctx, Vector2i(r.end.x - 9, hub.y + 3), 0.6)
		"street":
			var fl: String = S()._floor(["concrete_cracked"], "gravel")
			b.fill(x, hub.y - 1, r.size.x, 3, fl, true)
			var roles: Array = ["ruin_home", "ruin_shop", "ruin_home", "ruin_store", "ruin_office", "ruin_clinic"]
			var bx := x
			var q := rng.randi() % 6
			while bx + 7 <= r.end.x:
				var bw := mini(7 + rng.randi() % 3, r.end.x - bx)
				var lot := Rect2i(bx, y + 1, bw, 6)
				if rng.randf() < 0.85 and _clear(b, lot):
					var li: Dictionary = S()._ruin_lot(b, bx, y + 1, bw, 6, "s", String(roles[q % 6]), rng.randf() < 0.35, danger, false)
					var d: Vector2i = li["door"]
					for yy in range(d.y + 1, hub.y): b.setf(d.x, yy, fl, true)
				q += 1
				bx += bw + 1 + rng.randi() % 2
			b.put("t_ruin", x + 2, hub.y + 3, 0, {"name": "Collapsed house"})
			b.put("rubble_large", hub.x + 3, hub.y + 4)
			b.put("rubble_pile", hub.x + 6, hub.y + 3)
			S()._wreck(b, hub.x + 8, hub.y + 4, true, false)
			_cache(ctx, Vector2i(x + 10, hub.y + 5), 0.6)
		"camp", "traders":
			var friendly: bool = p["kind"] == "traders"
			b.put("campfire", hub.x, hub.y, 0, {}, true)
			for o in [Vector2i(-5, -3), Vector2i(3, -4), Vector2i(-4, 3)]: b.put("tent", hub.x + o.x, hub.y + o.y, rng.randi() % 2)
			b.put("bench", hub.x - 1, hub.y + 2)
			b.put("sack_pile", hub.x + 3, hub.y + 1)
			b.put(["w_barrel_stove", "barrel"], hub.x + 2, hub.y + 2)
			_cache(ctx, hub + Vector2i(1, -2))
			if friendly:
				S()._person(b, "scavenger", hub + Vector2i(1, 1), st, "", {"wander": 1})
				S()._person(b, "settler", hub + Vector2i(-2, 0), st, "", {"wander": 2})
		"graves":
			var gap := {}
			for t in b.keep:
				if r.has_point(t): gap[t] = true
			gap[hub + Vector2i(0, r.size.y / 2 - 1)] = true
			b.yard(x, y, r.size.x, r.size.y, "fence_wood", gap)
			for yy in range(y + 2, r.end.y - 2, 3):
				for xx in range(x + 2, r.end.x - 2, 2):
					if rng.randf() < 0.75: b.put("grave_marker", xx, yy)
			b.put("statue_broken", hub.x + 1, hub.y - 3)
			S()._note(b, c, hub.x - 2, hub.y + 1, ["corpse_bag"], "Somebody's last papers")
		"yard":
			for row in 3:
				var wx := x + 1
				while wx + 5 < r.end.x:
					if rng.randf() < 0.75: S()._wreck(b, wx, y + 1 + row * 4, true, false)
					wx += 6
			b.put("scrap_pile", hub.x - 3, hub.y + 2)
			b.put("scrap_pile", hub.x + 3, hub.y + 2)
			b.put(["w_toolbox", "crate"], hub.x + 1, hub.y + 1)
			b.put(["w_tow_truck", "truck_wreck"], x + 2, r.end.y - 3)
			_cache(ctx, hub + Vector2i(-1, -1), 0.7)
		"stones":
			for i in 7:
				var a := TAU * i / 7.0 + 0.2
				var q := hub + Vector2i(int(round(cos(a) * 5.0)) - 1, int(round(sin(a) * 4.6)) - 1)
				var own := "rk_%s_%s" % [String(DB.biomes.get(bid, {}).get("stone", "oed")), "abg"[rng.randi() % 3]]
				b.put([own, "rock_large"], q.x, q.y)
			b.put("bone_pile", hub.x - 1, hub.y + 1)
			_cache(ctx, hub + Vector2i(1, -1), 0.7)
		"rest":
			b.put(["w_well", "well"], hub.x + 1, hub.y - 2, 0, {"name": String(p["name"]), "use": ["quench(100)", "sfx('drink')"]})
			b.put("bench", hub.x - 2, hub.y - 1)
			b.put(["w_lantern", "lamp_floor"], hub.x - 1, hub.y - 2)
			S()._note(b, c, hub.x - 2, hub.y + 2, ["sign_post"], "Weathered board")
		"crater":
			b.disc(hub.x + 0.5, hub.y + 0.5, 5.2, S()._floor(["ash"], "dirt"))
			for o in [Vector2i(-4, -3), Vector2i(2, -4), Vector2i(3, 2), Vector2i(-3, 3)]: b.put("crater", hub.x + o.x, hub.y + o.y)
			b.put(["w_toxic_barrels", "barrel_toxic"], hub.x + 1, hub.y - 1)
			b.put("tank_trap", hub.x - 5, hub.y)
			b.put("tank_trap", hub.x - 5, hub.y + 2)
			b.put("truck_wreck", hub.x - 1, hub.y + 3)
			_cache(ctx, hub + Vector2i(-1, -2), 0.8)
		"dump":
			b.disc(hub.x + 0.5, hub.y + 0.5, 4.8, S()._floor(["rubble"], "gravel"))
			for o in [Vector2i(-4, -2), Vector2i(2, -3), Vector2i(3, 1), Vector2i(-3, 3), Vector2i(-1, -4), Vector2i(1, 3)]: b.put("scrap_pile", hub.x + o.x, hub.y + o.y, rng.randi() % 2)
			b.put(["w_crate_broken", "crate"], hub.x - 2, hub.y - 1)
			b.put("rubble_pile", hub.x + 1, hub.y - 1)
			_cache(ctx, hub + Vector2i(-2, 1))
		"orchard":
			var kinds: Array = ["tree_apple", "tree_apple_red"] if not ["deadzone", "wasteland", "ruins"].has(bid) else ["tree_dead", "tree_dead_b", "tree_apple"]
			for yy in range(y + 1, r.end.y - 1, 3):
				for xx in range(x + 1, r.end.x - 1, 3):
					if rng.randf() < 0.8: b.put(String(kinds[rng.randi() % kinds.size()]), xx, yy)
			b.fence(x, y, r.end.x - 1, y, "fence_wood", b.keep)
			b.put("sack_pile", hub.x + 1, hub.y + 1)
			_cache(ctx, hub + Vector2i(-2, 1), 0.5)
		"mast":
			b.put("radio_mast", hub.x + 3, hub.y - 4, 0, {"name": "Relay mast"})
			_house(ctx, "tb_container", Rect2i(x + 1, y + 1, 7, 11), "hut_ruin", "Signal hut", hub)
			b.put("sandbags", hub.x + 3, hub.y + 3)
			b.put(["w_generator", "generator"], hub.x + 5, hub.y - 1)
			S()._note(b, c, hub.x + 2, hub.y - 1, ["footlocker"], "Operator's log")

static func _foes(ctx: Dictionary, from: Vector2i, groups: int, settled: bool) -> void:
	var b = ctx["b"]
	var cand: Array = []
	for p in ctx["sites"]:
		if not AT_FOES.has(p["kind"]): continue
		var hub: Vector2i = p["hub"]
		if Vector2(hub - from).length() < 38.0: continue
		if settled and (ctx["core"] as Rect2i).grow(20).has_point(hub): continue
		cand.append(p)
	var rng: RandomNumberGenerator = ctx["rng"]
	for i in range(cand.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	cand.sort_custom(func(a, z): return a["kind"] == "camp" and z["kind"] != "camp")      # a camp is never empty for long
	var apart: Array = []                    # never two bands so close that one fight brings both (Combat pulls in what is within 22 hexes)
	for p in cand:
		if apart.all(func(q) -> bool: return Vector2((q["hub"] as Vector2i) - (p["hub"] as Vector2i)).length() >= 48.0): apart.append(p)
	cand = apart
	var list: Array = S()._foes({"danger": ctx["danger"], "region": ctx["c"].get("region", "")}, rng, mini(groups, cand.size()))
	for i in mini(list.size(), cand.size()):
		(list[i] as Array).resize(mini((list[i] as Array).size(), 2 + int(ctx["danger"]) / 2 + rng.randi() % 2))
		S()._group(b, list[i], (cand[i]["hub"] as Vector2i) + Vector2i(1, 2))
		cand[i]["foes"] = true

static func _road_life(ctx: Dictionary) -> void:
	## Wrecks and signs along the roads.
	var b = ctx["b"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var k := 12 + rng.randi() % 14
	while k < (ctx["roads"] as Array).size():
		var e: Array = ctx["roads"][k]
		var m: Vector2i = e[0]
		var off := int(e[2]) / 2 + 2
		var roll := rng.randf()
		if roll < 0.5: S()._wreck(b, m.x - (off + 2 if e[1] else 2), m.y + (-1 if e[1] else off), not e[1], false)
		elif roll < 0.62: b.put(["sign_stop", "sign_post"], m.x + (off if e[1] else 0), m.y + (0 if e[1] else off))
		elif roll < 0.75: b.put("barricade", m.x + (off if e[1] else 0), m.y + (0 if e[1] else off))
		elif roll < 0.85: _cache(ctx, m + (Vector2i(off + 1, 0) if e[1] else Vector2i(0, off + 1)))
		k += 16 + rng.randi() % 20

static func _lakes(ctx: Dictionary, def: Dictionary, rng_seed: int) -> Array:
	var b = ctx["b"]
	var conf: Dictionary = DB.biomes.get(String(ctx["bio"]["id"]), {}).get("lakes", {})
	var L = S().MapGen.Lakes
	var table: Array = []
	for e in conf.get("list", []):
		if not L.art(String(e[0])).is_empty(): table.append(e)
	var out: Array = []
	if table.is_empty(): return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("outlakes:%d" % rng_seed)
	var want := int(round(float(conf.get("chance", 0.0)) * b.w * b.h / 5200.0))
	for k in want * 25:
		if out.size() >= want: break
		var total := 0.0
		for e in table: total += float(e[1])
		var roll := rng.randf() * total
		var id := String(table[0][0])
		for e in table:
			roll -= float(e[1])
			if roll <= 0.0:
				id = String(e[0])
				break
		var at := Vector2i(rng.randi_range(12, b.w - 13), rng.randi_range(12, b.h - 13))
		if (ctx["core"] as Rect2i).grow(7).has_point(at): continue
		var shape: Dictionary = L.plan(id, at.x, at.y)
		var ok := true
		for t: Vector2i in shape:
			if t.x < 9 or t.y < 9 or t.x > b.w - 10 or t.y > b.h - 10 or b.used.has(t) or b.keep.has(t) or (ctx["core"] as Rect2i).has_point(t) or b.is_wall(t.x, t.y) or ["water", "toxic"].has(b.f(t.x, t.y)):
				ok = false
				break
		if not ok: continue
		for q in ctx["boxes"]:
			if (q as Rect2i).has_point(at): ok = false
		if not ok: continue
		for t: Vector2i in shape:
			b.used[t] = true
			if shape[t] != ",": b.hard[t] = true
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: b.keep[t + d] = true
			if shape[t] == "~":
				for i in range(1, 8):                        # trees leave the view of the water free
					for d in [Vector2i(i, i), Vector2i(i + 1, i), Vector2i(i, i + 1)]: b.keep[t + d] = true
		out.append({"id": id, "x": at.x, "y": at.y})
	return out

static func _turned(b, first_prop: int) -> void:
	## Furniture with a front that ended up with its back to the open room (a wall of the ruin is missing there) goes.
	var man: Dictionary = DB.manifests["props"]
	for i in range(b.props.size() - 1, first_prop - 1, -1):
		var pd: Dictionary = b.props[i]
		var nm := String(pd.get("prop", ""))
		var front := String(DB.props.get(nm, {}).get("front", ""))
		if front == "" or nm.begins_with("f_table"): continue
		var r := int(pd.get("r", 0))
		var sz: Vector2i = b.size(nm, r)
		var x := int(pd["x"])
		var y := int(pd["y"])
		var west := 0
		var north := 0
		for j in sz.y: west += 1 if b.is_wall(x - 1, y + j) else 0
		for k in sz.x: north += 1 if b.is_wall(x + k, y - 1) else 0
		var faces := ("x" if r == 0 else "y") if front == "x" else ("y" if r == 0 else "back")
		if faces == "back" or (faces == "x" and north == sz.x and west == 0) or (faces == "y" and west == sz.y and north == 0): b.props.remove_at(i)

static func _prune(b, from: Vector2i, first_prop: int, first_actor: int, _lakes_: Array) -> void:
	## Takes back what the arrival point cannot walk to. The core is left alone.
	var bl := PackedByteArray()
	bl.resize(b.w * b.h)
	for i in b.w * b.h:
		if String(b.wl[i]) != "" or String(b.fl[i]) == "" or String(b.fl[i]) == "water": bl[i] = 1
	for t in b.hard:
		if b.inb(t.x, t.y): bl[t.y * b.w + t.x] = 1
	var seen := flood(b.w, b.h, bl, from)
	for i in range(b.actors.size() - 1, first_actor - 1, -1):
		if seen[int(b.actors[i]["y"]) * b.w + int(b.actors[i]["x"])] == 0: b.actors.remove_at(i)
	for i in range(b.props.size() - 1, first_prop - 1, -1):
		var pd: Dictionary = b.props[i]
		var nm := String(pd.get("prop", ""))
		if not (pd.has("door") or pd.has("container") or pd.has("use") or pd.has("text") or DB.props.get(nm, {}).has("container")): continue
		var s: Vector2i = b.size(nm, int(pd.get("r", 0)))
		var ok := false
		for dy in range(-1, s.y + 1):
			for dx in range(-1, s.x + 1):
				var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
				if not b.inb(t.x, t.y) or seen[t.y * b.w + t.x] == 0: continue
				for q in S().MapGen.neighbors(t) + [t]:
					if q.x >= int(pd["x"]) and q.y >= int(pd["y"]) and q.x < int(pd["x"]) + s.x and q.y < int(pd["y"]) + s.y: ok = true
		if ok: continue
		if pd.has("door"):
			b.props.remove_at(i)                              # a door nobody reaches: a wall
			b.wl[int(pd["y"]) * b.w + int(pd["x"])] = "brick"
		else: b.props.remove_at(i)

static func flood(w: int, h: int, bl: PackedByteArray, from: Vector2i) -> PackedByteArray:
	## 1 for every tile that can be walked to on the hex grid.
	var seen := PackedByteArray()
	seen.resize(w * h)
	var si := from.y * w + from.x
	if from.x < 0 or from.y < 0 or from.x >= w or from.y >= h or bl[si] == 1: return seen
	var q := PackedInt32Array([si])
	seen[si] = 1
	var k := 0
	while k < q.size():
		var i := q[k]
		k += 1
		var x := i % w
		var o := (i / w) & 1
		if x + 1 < w and bl[i + 1] == 0 and seen[i + 1] == 0:
			seen[i + 1] = 1
			q.append(i + 1)
		if x > 0 and bl[i - 1] == 0 and seen[i - 1] == 0:
			seen[i - 1] = 1
			q.append(i - 1)
		for base in [i - w - 1 + o, i + w - 1 + o]:
			if base < -1 or base >= w * h: continue
			var bx := x - 1 + o
			if bx >= 0 and base >= 0 and bl[base] == 0 and seen[base] == 0:
				seen[base] = 1
				q.append(base)
			if bx + 1 < w and base + 1 >= 0 and base + 1 < w * h and bl[base + 1] == 0 and seen[base + 1] == 0:
				seen[base + 1] = 1
				q.append(base + 1)
	return seen

# ---------------------------------------------------------------- output
static func _emit(ctx: Dictionary, def: Dictionary, lakes: Array, first_prop: int, first_actor: int) -> void:
	var b = ctx["b"]
	var core: Rect2i = ctx["core"]
	var o := core.position
	var old_exits: Array = def.get("exits", [])
	for i in range(first_prop, b.props.size()): b.props[i]["id"] = "ol%d" % i
	for i in range(first_actor, b.actors.size()): b.actors[i]["id"] = "ola%d" % i
	var places: Array = []
	var n := 0
	for p in ctx["sites"]:
		n += 1
		var r: Rect2i = p["r"]
		places.append({"name": p["name"], "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y})
		b.triggers.append({"id": "ol_place%d" % n, "x": r.position.x - 1, "y": r.position.y - 1, "w": r.size.x + 2, "h": r.size.y + 2, "stop": false,
			"do": ["say('Discovered: %s.')" % String(p["name"]).replace("'", "\\'"), "xp(%d)" % DISCOVER_XP]})
	var meta := {}
	for k in def:
		if not ["w", "h", "floor", "floor_key", "walls", "wall_key", "props", "actors", "zones", "spawns", "triggers", "exits", "ways", "gn", "gbase", "edge_busy"].has(k): meta[k] = def[k]
	var res: Dictionary = b.to_def(meta)
	res.erase("ways")
	res.erase("gn")
	res.erase("gbase")
	# ways out: the outer edges; at an edge the core stays at only what it had there before
	var by := {}
	for ex in old_exits:
		var e: String = S().Borders.edge_of(ex, core.size.x, core.size.y)
		if e != "": by[e] = ex
	var exits: Array = []
	for ex in res["exits"]:
		var e: String = S().Borders.edge_of(ex, b.w, b.h)
		if (e == "n" and o.y == 0) or (e == "w" and o.x == 0) or (e == "s" and core.end.y == b.h) or (e == "e" and core.end.x == b.w):
			if not by.has(e): continue
			var q: Dictionary = (by[e] as Dictionary).duplicate(true)
			var whole: bool = (int(q.get("w", 1)) if e == "n" or e == "s" else int(q.get("h", 1))) >= (core.size.x if e == "n" or e == "s" else core.size.y) - 2
			q["x"] = int(q["x"]) + o.x
			q["y"] = int(q["y"]) + o.y
			if whole:                                              # the whole edge was open: it still is
				for k in ["x", "y", "w", "h"]: q[k] = ex[k]
			exits.append(q)
			continue
		if by.has(e):
			for k in by[e]:
				if not ["x", "y", "w", "h"].has(k): ex[k] = by[e][k]
		exits.append(ex)
	for ex in old_exits:                                          # a way out inside the map (a gate, a hatch) stays
		if S().Borders.edge_of(ex, core.size.x, core.size.y) == "":
			var q: Dictionary = (ex as Dictionary).duplicate(true)
			q["x"] = int(q["x"]) + o.x
			q["y"] = int(q["y"]) + o.y
			exits.append(q)
	# in the order the author gave them, then what is new
	var rank := {}
	for i in old_exits.size(): rank[S().Borders.edge_of(old_exits[i], core.size.x, core.size.y)] = i
	exits.sort_custom(func(p, q) -> bool: return int(rank.get(S().Borders.edge_of(p, b.w, b.h), 99)) < int(rank.get(S().Borders.edge_of(q, b.w, b.h), 99)))
	res["exits"] = exits
	res["edge_busy"] = ctx["busy"]
	if not lakes.is_empty(): res["lakes"] = (def.get("lakes", []) as Array) + lakes
	res["core"] = [core.position.x, core.position.y, core.size.x, core.size.y]
	res["grown"] = true
	res["places"] = places
	def.clear()
	def.merge(res, true)
