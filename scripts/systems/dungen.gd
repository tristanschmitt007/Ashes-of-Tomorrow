extends RefCounted
## DunGen: procedural dungeon levels (theme tables in data/dungen.json).
##   const DunGen = preload("res://scripts/systems/dungen.gd")
##   var def: Dictionary = DunGen.build({"id": "kessel_l1", "seed": 77, "theme": "bunker", "w": 52, "h": 48, "danger": 2, "level": 1,
##       "levels": 2, "name": "Kesselwerk", "region": "iron_basin", "enemies": ["giant_rat", "hollow_clerk"], "boss": "",
##       "up": "world", "down": {"map": "kessel_l2", "spawn": "from_up"}})
##   G.state["maps"][def["id"]] = {"def": def};  G.goto_map(def["id"], "from_up")
## spec: id, seed, theme (bunker cave mine sewer metro lab factory crypt), w, h, danger 1..5, level, levels, name, region,
##   enemies [actor template ids] (empty = theme defaults), boss (template id or ""), up ({"map","spawn"} or "world"),
##   down ({"map","spawn"} or null). Optional: "no_decorate": true (skip the puzzle and event decorators).
## Result: a complete indoor map definition (format of data/maps/*.json, JSON-compatible) with spawns "default", "from_up",
##   "from_down" and def["gen"] = {"rooms": [{"x","y","w","h","kind","name","lit","zone","main","dead"}], "main_path": [room
##   indices, entrance first], "dead_ends": [room indices], "doors": [[x,y]..], "locks": [{"door": prop id, "x","y","kind":
##   "key"|"switch"|"pick", "main": bool, "key": item id, "holder": prop id, "room": room index of the key or switch}],
##   "entry": room, "exit": room, "boss": {"room","actor","x","y"} or absent, "secret": [room indices], "keep": [tile indices
##   y*w+x that must stay walkable], "stairs_up": [x,y], "stairs_down": [x,y] or absent, "theme", "danger", "level"}.
##   "dead_ends" lists the dead ends that are free for decoration; "reserved" lists rooms with a job nobody should gate or
##   refill: the room of a main key or switch, locked side rooms, the hidden room. Junctions (corridor crossings) are not rooms.
## Same spec gives the same definition. The layout is a grid of cells: one room (or corridor junction, or cave chamber) per
## cell, corridors only run in the gaps between neighbouring cells, so a corridor can never cut through a foreign room.
## Locked doors of the main path are tree edges of the room graph; loops are only added inside one lock zone, and the key
## (or the switch) of lock k always lies in a zone before it. validate() proves this by flooding the tile grid.
## Helpers for decorators: validate(def, strict), free_spots(def, room), blocked_grid(def), room_at(def, x, y).

const DATA_PATH := "res://data/dungen.json"
const THEMES := ["bunker", "cave", "mine", "sewer", "metro", "lab", "factory", "crypt"]
const BASE_FLOORS := ["dirt", "grass_dry", "mud", "ash", "sand", "rubble", "rock", "gravel", "asphalt", "concrete", "concrete_cracked", "tiles_clinic",
	"tiles_dark", "metal_plate", "metal_grate", "wood_planks", "carpet_red", "cobble", "water", "toxic", "deck_steel"]
const WALLS := ["concrete", "brick", "scrap", "plaster", "bunker", "wood", "rock"]
const WALL_CH := "CBSPKWR"
const FLAT := ["water_puddle", "blood_stain", "crater", "bridge_plank", "stairs_down", "ladder_down", "hatch_open", "hatch_closed",
	"sw_sludge_a", "sw_sludge_b", "sw_litter_a", "sw_litter_b"]
const NON_SOLID := ["water_puddle", "blood_stain", "crater", "bridge_plank", "stairs_down", "ladder_down", "hatch_open", "hatch_closed", "grass_tuft",
	"mushroom_glow", "bush_dry", "bone_pile", "stairs_up", "ladder_up", "corpse_bag", "grave_marker", "chair", "sack_pile", "w_mushrooms"]
const DECORATORS := ["res://scripts/systems/puzzles.gd", "res://scripts/systems/dungeon_events.gd"]
const MIN_SIZE := 22
const MAX_SIZE := 110

static var _data: Dictionary = {}
static var _tex_ok: Dictionary = {}

# ---------------------------------------------------------------- data
static func data() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json(DATA_PATH, {})
		if not (d is Dictionary) or not d.has("themes") or not d.has("tiers") or not d.has("kinds"):
			push_error("DunGen: data/dungen.json is missing or broken; using the bare built-in tables")
			d = _fallback()
		_data = d
	return _data

static func _fallback() -> Dictionary:
	var tiers := {}
	for i in range(1, 6):
		tiers[str(i)] = {"name": "Tier %d" % i, "occupancy": 0.3 + 0.1 * i, "group": [1, 1 + i / 2], "max_enemies": 4 + 3 * i, "locks": mini(2, i / 2), "lit": 0.6, "dark": 12, "vault": 0.3, "pick": 25 + 10 * i}
	var th := {}
	for t in THEMES:
		th[t] = {"name": t.capitalize(), "organic": t == "cave" or t == "mine", "cell": 12, "wall": "rock" if (t == "cave" or t == "mine") else "concrete",
			"floor": "rock" if (t == "cave" or t == "mine") else "concrete", "corridor_floor": "concrete_cracked", "door": "metal", "rooms": {"room": 1}, "enemies": {}}
	return {"tiers": tiers, "themes": th, "kinds": {"room": {"name": "Room", "props": []}}, "lights": {}, "prop_lights": {}, "keys": {}}

# ---------------------------------------------------------------- hex helpers (same grid as MapView)
static func neighbors(x: int, y: int) -> Array:
	var o := y & 1
	return [Vector2i(x + 1, y), Vector2i(x - 1, y), Vector2i(x - 1 + o, y - 1), Vector2i(x + o, y - 1), Vector2i(x - 1 + o, y + 1), Vector2i(x + o, y + 1)]

static func _flood(w: int, h: int, blocked: PackedByteArray, starts: Array) -> PackedByteArray:
	## Tiles reachable on the hex grid from the start tile indices. Returns a byte per tile.
	var seen := PackedByteArray()
	seen.resize(w * h)
	var q := PackedInt32Array()
	for s in starts:
		var si := int(s)
		if si >= 0 and si < w * h and blocked[si] == 0 and seen[si] == 0:
			seen[si] = 1
			q.append(si)
	var k := 0
	while k < q.size():
		var cur := q[k]
		k += 1
		var x := cur % w
		var y := cur / w
		var o := y & 1
		for d in 6:
			var nx := x
			var ny := y
			match d:
				0: nx = x + 1
				1: nx = x - 1
				2:
					nx = x - 1 + o
					ny = y - 1
				3:
					nx = x + o
					ny = y - 1
				4:
					nx = x - 1 + o
					ny = y + 1
				5:
					nx = x + o
					ny = y + 1
			if nx < 0 or ny < 0 or nx >= w or ny >= h: continue
			var ni := ny * w + nx
			if seen[ni] == 1 or blocked[ni] == 1: continue
			seen[ni] = 1
			q.append(ni)
	return seen

static func _sprite_ok(name: String) -> bool:
	if not _tex_ok.has(name):
		var p := "res://assets/props/%s" % name
		_tex_ok[name] = ResourceLoader.exists(p + ".png") or ResourceLoader.exists(p + ".webp") or FileAccess.file_exists(p + ".png") or FileAccess.file_exists(p + ".webp")
	return _tex_ok[name]

static func _prop_size(prop: String, r: int) -> Vector2i:
	var man: Dictionary = DB.manifests["props"]
	var n := prop + "_r" if r == 1 and man.has(prop + "_r") else prop
	var s: Array = man.get(n, {}).get("size", [1, 1])
	return Vector2i(int(s[0]), int(s[1]))

static func _pd_solid(pd: Dictionary) -> bool:
	## What MapView._add_prop will decide for this prop (data/props.json defaults included).
	if pd.has("door"): return false
	if pd.has("solid"): return bool(pd["solid"])
	if not pd.has("prop"): return false
	var dflt: Dictionary = DB.props.get(String(pd["prop"]), {})
	if dflt.has("solid"): return bool(dflt["solid"])
	return not bool(pd.get("flat", false))

static func _pd_interactive(pd: Dictionary) -> bool:
	for k in ["use", "dialogue", "container", "door", "to", "text"]:
		if pd.has(k) and pd[k] != null: return true
	if pd.has("prop"):
		var dflt: Dictionary = DB.props.get(String(pd["prop"]), {})
		for k in ["container", "station", "look"]:
			if dflt.has(k) and not (pd.has(k) and pd[k] == null): return true
	return false

# ---------------------------------------------------------------- working state of one build
class Ctx:
	var S: Dictionary
	var D: Dictionary
	var T: Dictionary
	var tier: Dictionary
	var rng: RandomNumberGenerator
	var w := 0
	var h := 0
	var danger := 1
	var organic := false
	var bare := false
	var fl := PackedStringArray()
	var wl := PackedStringArray()
	var rid := PackedInt32Array()       # node index per tile, -1 = none, -2 = corridor
	var blk := PackedByteArray()        # a solid prop stands here
	var used := PackedByteArray()       # taken by a prop, an actor or a reserved spot
	var keep := PackedByteArray()       # must stay walkable: door fronts, ways through rooms, corridors
	var cols := 0
	var rows := 0
	var cxs: Array = []
	var cys: Array = []
	var nodes: Array = []
	var edges: Array = []
	var entry := 0
	var exit := 0
	var main: Array = []
	var props: Array = []
	var actors: Array = []
	var triggers: Array = []
	var zones: Array = []
	var spawns := {}
	var locks: Array = []
	var gen := {}
	var n := 0
	var na := 0
	var man: Dictionary
	var missing: Array = []
	var kind_n := {}
	func ti(x: int, y: int) -> int: return y * w + x
	func inside(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h
	func walkable(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= w or y >= h: return false
		var i := y * w + x
		return fl[i] != "" and fl[i] != "water" and wl[i] == "" and blk[i] == 0
	func is_wall(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= w or y >= h: return true
		return wl[y * w + x] != "" or fl[y * w + x] == ""
	func pick(a: Array):
		return a[rng.randi() % a.size()]
	func shuffle(a: Array) -> void:
		for i in range(a.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = a[i]
			a[i] = a[j]
			a[j] = tmp
	func roll(v) -> int:
		if v is Array: return rng.randi_range(int(v[0]), int(v[1]))
		return int(v)

# ---------------------------------------------------------------- public: build
static func build(spec: Dictionary) -> Dictionary:
	var S := _norm(spec)
	var D := data()
	var def := {}
	var ok := false
	var tries := 0
	for attempt in 10:
		tries = attempt + 1
		def = _generate(S, D, attempt, attempt >= 7)
		if def.is_empty(): continue
		var res := validate(def, true)
		if res["ok"]:
			ok = true
			break
	if def.is_empty():
		push_error("DunGen: could not lay out %s (%dx%d)" % [S["id"], S["w"], S["h"]])
		return def
	if not ok: push_warning("DunGen: %s did not validate after %d attempts" % [S["id"], tries])
	load("res://scripts/systems/furnish.gd").tidy(def, func() -> bool: return not ok or bool(validate(def, true)["ok"]))
	def["gen"]["attempts"] = tries
	def["gen"]["valid"] = ok
	if not bool(S.get("no_decorate", false)): _decorate(def, S)
	return def

static func _norm(spec: Dictionary) -> Dictionary:
	var S := spec.duplicate(true)
	S["seed"] = int(S.get("seed", 1))
	S["theme"] = String(S.get("theme", "bunker"))
	if not data()["themes"].has(S["theme"]): S["theme"] = "bunker" if data()["themes"].has("bunker") else String(data()["themes"].keys()[0])
	S["w"] = clampi(int(S.get("w", 48)), MIN_SIZE, MAX_SIZE)
	S["h"] = clampi(int(S.get("h", 48)), MIN_SIZE, MAX_SIZE)
	S["danger"] = clampi(int(S.get("danger", 1)), 1, 5)
	S["level"] = maxi(1, int(S.get("level", 1)))
	S["levels"] = maxi(int(S["level"]), int(S.get("levels", 1)))
	S["id"] = String(S.get("id", "dg_%d_%d" % [int(S["seed"]) & 0x7fffffff, int(S["level"])]))
	S["name"] = String(S.get("name", ""))
	if S["name"] == "": S["name"] = String(data()["themes"][S["theme"]].get("name", "Dungeon"))
	S["region"] = String(S.get("region", ""))
	if not (S.get("enemies") is Array): S["enemies"] = []
	S["boss"] = String(S.get("boss", "")) if S.get("boss") != null else ""
	if not S.has("up") or S["up"] == null: S["up"] = "world"
	if not S.has("down"): S["down"] = null
	return S

static func _link(v) -> String:
	## spec.up / spec.down -> the `to` string of a stairs prop
	if v is Dictionary: return "map:%s:%s" % [String(v.get("map", "")), String(v.get("spawn", "default"))]
	if v is String:
		if v == "world" or String(v).begins_with("map:"): return v
		return "map:%s:default" % v
	return "world"

static func _decorate(def: Dictionary, S: Dictionary) -> void:
	## Puzzles (A19) and events, traps, rewards (A20) add to the finished level. A decorator that breaks the level is undone.
	var rng := RandomNumberGenerator.new()
	rng.seed = _mix(int(S["seed"]), int(S["level"]), 977)
	var ran: Array = []
	for path in DECORATORS:
		if not ResourceLoader.exists(path): continue
		var scr = load(path)
		if scr == null or not (scr is Script): continue
		var has := false
		for m in (scr as Script).get_script_method_list():
			if String(m.get("name", "")) == "decorate": has = true
		if not has: continue
		var backup := def.duplicate(true)
		scr.decorate(def, rng, S)
		var res := validate(def, false)
		if res["ok"]:
			ran.append(path.get_file().get_basename())
		else:
			push_warning("DunGen: %s.decorate broke %s (%s); its changes were dropped" % [path.get_file(), S["id"], String(res["errors"][0])])
			def.clear()
			def.merge(backup, true)
			if not def["gen"].has("dropped"): def["gen"]["dropped"] = []
			def["gen"]["dropped"].append(path.get_file().get_basename())
	def["gen"]["decorated"] = ran

static func _mix(a: int, b: int, c: int) -> int:
	var v := (a * 1000003) ^ (b * 7919 + 104729) ^ (c * 15485863 + 31)
	v = (v ^ (v >> 13)) * 1274126177
	return (v ^ (v >> 16)) & 0x7fffffffffff

# ---------------------------------------------------------------- generation pipeline
static func _generate(S: Dictionary, D: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var c := Ctx.new()
	c.S = S
	c.D = D
	c.T = D["themes"][S["theme"]]
	c.tier = D["tiers"].get(str(S["danger"]), {})
	c.rng = RandomNumberGenerator.new()
	c.rng.seed = _mix(int(S["seed"]), int(S["level"]), attempt)
	c.w = int(S["w"])
	c.h = int(S["h"])
	c.danger = int(S["danger"])
	c.organic = bool(c.T.get("organic", false))
	c.bare = bare
	c.man = DB.manifests["props"]
	var n := c.w * c.h
	c.fl.resize(n)
	c.wl.resize(n)
	c.rid.resize(n)
	c.rid.fill(-1)
	c.blk.resize(n)
	c.used.resize(n)
	c.keep.resize(n)
	if not _plan(c): return {}
	_assign_kinds(c)
	_light_states(c)
	_carve_rooms(c)
	for e in c.edges:
		if c.organic: _tunnel(c, e)
		else: _corridor(c, e)
	_pools(c)
	_enclose(c)
	_keep_paths(c)
	_stairs(c)
	_doors(c)
	if not bare:
		for i in c.nodes.size():
			if not c.nodes[i]["junction"]: _furnish(c, i)
	_keys(c)
	_secret(c)
	if not bare: _min_loot(c)
	_lights(c)
	_boss(c)
	_enemies(c)
	if not bare: _dress(c)
	_lurkers(c)
	return _emit(c)

static func _split(a: int, b: int, n: int) -> Array:
	var out: Array = []
	var total := b - a + 1
	var pos := a
	for i in n:
		var ln := total / n + (1 if i < total % n else 0)
		out.append([pos, pos + ln - 1])
		pos += ln
	return out

static func _cell_rect(c: Ctx, ci: int) -> Array:
	var cx: Array = c.cxs[ci % c.cols]
	var cy: Array = c.cys[ci / c.cols]
	return [int(cx[0]), int(cy[0]), int(cx[1]), int(cy[1])]

static func _cells_connected(c: Ctx, cn: Array) -> bool:
	var start := -1
	var total := 0
	for i in cn.size():
		if int(cn[i]) >= 0:
			total += 1
			if start < 0: start = i
	if start < 0: return false
	var seen := {start: true}
	var q: Array = [start]
	var k := 0
	while k < q.size():
		var ci: int = q[k]
		k += 1
		var cx := ci % c.cols
		var cy := ci / c.cols
		for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = cx + d[0]
			var ny: int = cy + d[1]
			if nx < 0 or ny < 0 or nx >= c.cols or ny >= c.rows: continue
			var ni := ny * c.cols + nx
			if int(cn[ni]) < 0 or seen.has(ni): continue
			seen[ni] = true
			q.append(ni)
	return seen.size() == total

static func _plan(c: Ctx) -> bool:
	## Cells -> nodes -> spanning tree -> main path -> lock zones -> loops.
	var rng := c.rng
	var cell := float(c.T.get("cell", 11))
	c.cols = clampi(int(round((c.w - 2) / cell)), 2, 10)
	c.rows = clampi(int(round((c.h - 2) / cell)), 2, 10)
	c.cxs = _split(1, c.w - 2, c.cols)
	c.cys = _split(1, c.h - 2, c.rows)
	var nc := c.cols * c.rows
	var cn: Array = []
	for i in nc: cn.append(i)
	var n_empty := int(float(c.T.get("empty", 0.0)) * nc + rng.randf()) if nc >= 6 else 0
	for k in n_empty:
		var ci := rng.randi() % nc
		if int(cn[ci]) < 0: continue
		cn[ci] = -1
		if not _cells_connected(c, cn): cn[ci] = ci
	var merged := {}
	var n_merge := int(float(c.T.get("merge", 0.0)) * nc + rng.randf()) if (not c.organic and nc >= 6) else 0
	for k in n_merge * 4:
		if n_merge <= 0: break
		var ci := rng.randi() % nc
		var dir := rng.randi() % 2
		if dir == 0 and ci % c.cols == c.cols - 1: continue
		var cj := ci + 1 if dir == 0 else ci + c.cols
		if cj >= nc or int(cn[ci]) != ci or int(cn[cj]) != cj or merged.has(ci) or merged.has(cj): continue
		cn[cj] = ci
		merged[ci] = true
		merged[cj] = true
		n_merge -= 1
	# nodes
	var cell_node: Array = []
	cell_node.resize(nc)
	cell_node.fill(-1)
	for ci in nc:
		if int(cn[ci]) != ci: continue
		var cells: Array = []
		for cj in nc:
			if int(cn[cj]) == ci: cells.append(cj)
		var bx0 := 9999
		var by0 := 9999
		var bx1 := -1
		var by1 := -1
		for cj in cells:
			var r := _cell_rect(c, cj)
			bx0 = mini(bx0, r[0]); by0 = mini(by0, r[1]); bx1 = maxi(bx1, r[2]); by1 = maxi(by1, r[3])
			cell_node[cj] = c.nodes.size()
		c.nodes.append({"cells": cells, "bx0": bx0, "by0": by0, "bx1": bx1, "by1": by1, "merged": cells.size() > 1, "deg": 0, "kind": "", "junction": false,
			"zone": 0, "depth": 0, "main": false, "dead": false, "edges": [], "gi": -1, "lit": "lit"})
	if c.nodes.size() < 2: return false
	# candidate links between neighbouring cells
	var cands: Array = []
	var adj: Array = []
	for i in c.nodes.size(): adj.append([])
	for ci in nc:
		if int(cell_node[ci]) < 0: continue
		for dir in 2:
			if dir == 0 and ci % c.cols == c.cols - 1: continue
			var cj := ci + 1 if dir == 0 else ci + c.cols
			if cj >= nc or int(cell_node[cj]) < 0 or cell_node[cj] == cell_node[ci]: continue
			adj[cell_node[ci]].append(cands.size())
			adj[cell_node[cj]].append(cands.size())
			cands.append({"a": cell_node[ci], "b": cell_node[cj], "dir": dir, "ca": ci, "cb": cj})
	# entrance: a cell on the rim
	var rim: Array = []
	for ci in nc:
		if int(cell_node[ci]) < 0: continue
		var cx := ci % c.cols
		var cy := ci / c.cols
		if (cx == 0 or cy == 0 or cx == c.cols - 1 or cy == c.rows - 1) and not c.nodes[cell_node[ci]]["merged"]: rim.append(cell_node[ci])
	if rim.is_empty():
		for i in c.nodes.size(): rim.append(i)
	c.entry = int(c.pick(rim))
	# growing tree: mostly depth first (long winding ways), sometimes a branch from an older room
	var wind := float(c.T.get("wind", 0.55))
	var parent := {}
	var in_tree := {c.entry: true}
	var active: Array = [c.entry]
	var tree := {}
	while not active.is_empty():
		var k := active.size() - 1 if rng.randf() < wind else rng.randi() % active.size()
		var a: int = active[k]
		var opts: Array = []
		for ei in adj[a]:
			var o: int = cands[ei]["b"] if cands[ei]["a"] == a else cands[ei]["a"]
			if not in_tree.has(o) and not tree.has(ei): opts.append(ei)
		if opts.is_empty():
			active.remove_at(k)
			continue
		var ei: int = c.pick(opts)
		var o: int = cands[ei]["b"] if cands[ei]["a"] == a else cands[ei]["a"]
		in_tree[o] = true
		tree[ei] = true
		parent[o] = [a, ei]
		c.nodes[o]["depth"] = int(c.nodes[a]["depth"]) + 1
		active.append(o)
	if in_tree.size() != c.nodes.size(): return false
	# exit: the deepest room
	var best := -1
	var deep: Array = []
	for i in c.nodes.size():
		var d := int(c.nodes[i]["depth"])
		if d > best:
			best = d
			deep = [i]
		elif d == best: deep.append(i)
	# a boss wants the big hall, a plain stairwell does not
	var want_big := String(c.S["boss"]) != ""
	var pref: Array = deep.filter(func(i): return bool(c.nodes[i]["merged"]) == want_big)
	c.exit = int(c.pick(pref if not pref.is_empty() else deep))
	var path: Array = [c.exit]
	var path_e: Array = []
	while int(path[-1]) != c.entry:
		var p: Array = parent[path[-1]]
		path_e.append(p[1])
		path.append(p[0])
	path.reverse()
	path_e.reverse()
	c.main = path
	for i in path: c.nodes[i]["main"] = true
	# locks on the main path
	var m := path.size()
	var nl := int(c.tier.get("locks", 0)) + int(c.T.get("locks_add", 0))
	nl = clampi(nl, 0, int(c.T.get("locks_max", 3)))
	nl = mini(nl, (m - 1) / 2)
	var lock_at := {}                 # main edge index -> lock number (1..)
	if nl > 0 and m >= 3:
		var prev := 0
		for k in nl:
			var pos := int(round(lerpf(1.0, float(m - 2), float(k + 1) / float(nl + 1)) + rng.randf_range(-0.6, 0.6)))
			if k == nl - 1 and String(c.S["boss"]) != "": pos = m - 2          # the last door stands before the boss
			pos = clampi(pos, prev + 1, m - 2)
			if pos <= prev or pos > m - 2: break
			lock_at[pos] = lock_at.size() + 1
			prev = pos
	# edges
	for ei in cands.size():
		if not tree.has(ei): continue
		var e: Dictionary = cands[ei]
		e["tree"] = true
		e["lock"] = 0
		e["opt"] = false
		c.edges.append(e)
		e["i"] = c.edges.size() - 1
	for i in path_e.size():
		var e: Dictionary = cands[path_e[i]]
		e["main"] = true
		if lock_at.has(i): e["lock"] = int(lock_at[i])
	# zones: number of locked doors between the entrance and the room
	var order: Array = [c.entry]
	var seen := {c.entry: true}
	var k2 := 0
	while k2 < order.size():
		var a: int = order[k2]
		k2 += 1
		for e in c.edges:
			if e["a"] != a and e["b"] != a: continue
			var o: int = e["b"] if e["a"] == a else e["a"]
			if seen.has(o): continue
			seen[o] = true
			c.nodes[o]["zone"] = int(c.nodes[a]["zone"]) + (1 if int(e["lock"]) > 0 else 0)
			order.append(o)
	# loops inside one zone
	var loops: Array = []
	for ei in cands.size():
		if tree.has(ei): continue
		var e: Dictionary = cands[ei]
		if int(c.nodes[e["a"]]["zone"]) == int(c.nodes[e["b"]]["zone"]): loops.append(e)
	c.shuffle(loops)
	var n_loop := int(round(float(c.T.get("loops", 0.25)) * loops.size()))
	if loops.size() >= 2 and float(c.T.get("loops", 0.25)) > 0.0: n_loop = maxi(1, n_loop)
	for i in mini(n_loop, loops.size()):
		var e: Dictionary = loops[i]
		e["tree"] = false
		e["lock"] = 0
		e["opt"] = false
		c.edges.append(e)
		e["i"] = c.edges.size() - 1
	for e in c.edges:
		c.nodes[e["a"]]["deg"] = int(c.nodes[e["a"]]["deg"]) + 1
		c.nodes[e["b"]]["deg"] = int(c.nodes[e["b"]]["deg"]) + 1
		c.nodes[e["a"]]["edges"].append(e["i"])
		c.nodes[e["b"]]["edges"].append(e["i"])
	# junctions (corridor crossings instead of rooms) and dead ends
	var pj := float(c.T.get("junctions", 0.2))
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if i == c.entry or i == c.exit: continue
		if int(nd["deg"]) == 1:
			nd["dead"] = true
			continue
		if nd["merged"]: continue
		if rng.randf() < pj * (1.6 if int(nd["deg"]) >= 3 else 1.0): nd["junction"] = true
	# never two junctions with nothing but junctions around the entrance: keep at least three real rooms
	var real := 0
	for nd in c.nodes:
		if not nd["junction"]: real += 1
	if real < 3:
		for nd in c.nodes: nd["junction"] = false
	return true

static func _kind(c: Ctx, name: String) -> Dictionary:
	return c.D["kinds"].get(name, {})

static func _assign_kinds(c: Ctx) -> void:
	var rng := c.rng
	var table: Dictionary = c.T.get("rooms", {})
	var has_boss := String(c.S["boss"]) != ""
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]:
			nd["kind"] = "junction"
			continue
		var capw := int(nd["bx1"]) - int(nd["bx0"]) - 3
		var caph := int(nd["by1"]) - int(nd["by0"]) - 3
		if i == c.entry:
			nd["kind"] = String(c.T.get("entry", "entry"))
			continue
		if i == c.exit:
			nd["kind"] = String(c.T.get("boss_room", "boss")) if has_boss else (String(c.T.get("exit", "exit")) if c.S["down"] != null else String(c.T.get("final", "final")))
			continue
		var names: Array = []
		var weights: Array = []
		var total := 0.0
		for k in table:
			var K := _kind(c, k)
			var mn: Array = K.get("min", [3, 3])
			if (int(mn[0]) > capw or int(mn[1]) > caph) and (int(mn[1]) > capw or int(mn[0]) > caph): continue
			var used_n := int(c.kind_n.get(k, 0))
			if used_n >= int(K.get("max", 3)): continue
			var wgt := float(table[k]) / (1.0 + 2.5 * used_n)
			var where := String(K.get("where", "any"))
			if where == "dead": wgt *= 5.0 if nd["dead"] else 0.12
			elif where == "main": wgt *= 3.0 if nd["main"] else 0.35
			elif where == "side": wgt *= 0.4 if nd["main"] else 2.0
			if bool(K.get("big", false)): wgt *= 6.0 if nd["merged"] else 0.5
			elif bool(K.get("hall", false)): wgt *= 3.0 if nd["merged"] else 1.0
			elif nd["merged"]: wgt *= 0.15
			if int(K.get("min_danger", 1)) > c.danger: continue
			names.append(k)
			weights.append(wgt)
			total += wgt
		var kind := "room"
		if total > 0.0:
			var r := rng.randf() * total
			for j in names.size():
				r -= float(weights[j])
				if r <= 0.0:
					kind = names[j]
					break
		nd["kind"] = kind
		c.kind_n[kind] = int(c.kind_n.get(kind, 0)) + 1
	# optional locked side rooms
	var pv := float(c.tier.get("vault", 0.3))
	for e in c.edges:
		if int(e["lock"]) > 0 or e.get("main", false) or not e["tree"]: continue
		for side in ["a", "b"]:
			var nd: Dictionary = c.nodes[e[side]]
			if nd["dead"] and not nd["junction"] and bool(_kind(c, nd["kind"]).get("vault", false)) and rng.randf() < pv and int(c.T.get("locks_max", 3)) > 0:
				e["opt"] = true
				nd["vault"] = true
	# one hidden room: a dead end whose doorway somebody blocked up
	if not c.bare and rng.randf() < float(c.T.get("secret", 0.55)):
		var cand: Array = []
		for e in c.edges:
			if int(e["lock"]) > 0 or e["opt"] or e.get("main", false) or not e["tree"]: continue
			for side in ["a", "b"]:
				var nd: Dictionary = c.nodes[e[side]]
				var other: Dictionary = c.nodes[e["b" if side == "a" else "a"]]
				if nd["dead"] and not nd["junction"] and not nd.get("vault", false) and not nd["merged"] and int(e[side]) != c.entry and int(e[side]) != c.exit and (c.organic or not other["junction"]):
					cand.append([e, int(e[side])])
		if not cand.is_empty():
			var pick: Array = c.pick(cand)
			pick[0]["secret"] = int(pick[1])
			var snd: Dictionary = c.nodes[int(pick[1])]
			c.kind_n[snd["kind"]] = int(c.kind_n.get(snd["kind"], 1)) - 1
			snd["kind"] = String(c.T.get("secret_room", "secret"))
			snd["vault"] = true
			snd["secret"] = true
			snd["lit"] = "dark"

# ---------------------------------------------------------------- carving
static func _carve_rooms(c: Ctx) -> void:
	var rng := c.rng
	var fl_def := String(c.T.get("floor", "concrete"))
	var fl_cor := String(c.T.get("corridor_floor", fl_def))
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		var K := _kind(c, nd["kind"])
		var lx := int(nd["bx0"]) + 2
		var ly := int(nd["by0"]) + 2
		var hx := int(nd["bx1"]) - 2
		var hy := int(nd["by1"]) - 2
		var capw := hx - lx + 1
		var caph := hy - ly + 1
		var floor_t := String(K.get("floor", fl_def))
		if K.get("floor") is Array: floor_t = String(c.pick(K["floor"]))
		if c.T.has("floors") and (c.T["floors"] as Dictionary).has(nd["kind"]): floor_t = String(c.T["floors"][nd["kind"]])
		var built := not c.organic or bool(K.get("built", false))
		if nd["junction"]:
			var s := 1 + rng.randi() % 2 if int(c.T.get("corridor_w", 1)) < 2 else 2 + rng.randi() % 2
			if c.organic: s = 2
			var x0 := rng.randi_range(lx + 1, maxi(lx + 1, hx - s))
			var y0 := rng.randi_range(ly + 1, maxi(ly + 1, hy - s))
			nd["x0"] = x0; nd["y0"] = y0; nd["x1"] = x0 + s - 1; nd["y1"] = y0 + s - 1
			for y in range(y0, y0 + s):
				for x in range(x0, x0 + s):
					c.fl[c.ti(x, y)] = fl_cor
					c.rid[c.ti(x, y)] = -2
			if c.organic and rng.randf() < 0.6:
				for t in [[x0 - 1, y0], [x0 + s, y0 + 1], [x0, y0 - 1], [x0 + 1, y0 + s]]:
					if rng.randf() < 0.5 and t[0] >= lx and t[0] <= hx and t[1] >= ly and t[1] <= hy:
						c.fl[c.ti(t[0], t[1])] = fl_cor
						c.rid[c.ti(t[0], t[1])] = -2
			nd["c"] = [x0, y0]
			nd["tiles"] = s * s
			continue
		if built:
			var mn: Array = K.get("min", [4, 4])
			var mw := mini(maxi(3, int(mn[0])), capw)
			var mh := mini(maxi(3, int(mn[1])), caph)
			if capw < mw or (int(mn[0]) > capw and int(mn[1]) <= capw):
				var t := mw
				mw = mini(mh, capw)
				mh = mini(t, caph)
			var rw := rng.randi_range(maxi(mw, capw - 3), capw)
			var rh := rng.randi_range(maxi(mh, caph - 3), caph)
			if bool(K.get("small", false)):
				rw = rng.randi_range(mw, mini(capw, mw + 2))
				rh = rng.randi_range(mh, mini(caph, mh + 2))
			elif bool(K.get("big", false)) or nd["merged"] or i == c.exit:
				rw = capw - rng.randi() % 2
				rh = caph - rng.randi() % 2
			var x0 := rng.randi_range(lx, hx - rw + 1)
			var y0 := rng.randi_range(ly, hy - rh + 1)
			nd["x0"] = x0; nd["y0"] = y0; nd["x1"] = x0 + rw - 1; nd["y1"] = y0 + rh - 1
			for y in range(y0, y0 + rh):
				for x in range(x0, x0 + rw):
					c.fl[c.ti(x, y)] = floor_t
					c.rid[c.ti(x, y)] = i
			nd["c"] = [x0 + rw / 2, y0 + rh / 2]
			nd["tiles"] = rw * rh
			nd["built"] = true
		else:
			# cave chamber: a lumpy ellipse inside the cell
			var cxm := (lx + hx) / 2 + rng.randi_range(-1, 1)
			var cym := (ly + hy) / 2 + rng.randi_range(-1, 1)
			var rx := rng.randf_range(2.4, maxf(2.6, capw / 2.0))
			var ry := rng.randf_range(2.4, maxf(2.6, caph / 2.0))
			if bool(K.get("small", false)):
				rx = minf(rx, 2.6); ry = minf(ry, 2.6)
			elif bool(K.get("big", false)) or i == c.exit:
				rx = capw / 2.0; ry = caph / 2.0
			var ph1 := rng.randf() * TAU
			var ph2 := rng.randf() * TAU
			var x0 := 9999
			var y0 := 9999
			var x1 := -1
			var y1 := -1
			var cnt := 0
			for y in range(ly, hy + 1):
				for x in range(lx, hx + 1):
					var dx := (x - cxm) / rx
					var dy := (y - cym) / ry
					var a := atan2(dy, dx)
					var rr := 1.0 + 0.22 * sin(a * 3.0 + ph1) + 0.13 * sin(a * 5.0 + ph2)
					var near := absi(x - cxm) + absi(y - cym) <= 1
					if dx * dx + dy * dy <= rr * rr or near:
						c.fl[c.ti(x, y)] = floor_t
						c.rid[c.ti(x, y)] = i
						cnt += 1
						x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
			nd["x0"] = x0; nd["y0"] = y0; nd["x1"] = x1; nd["y1"] = y1
			nd["c"] = [cxm, cym]
			nd["tiles"] = cnt
			nd["built"] = false
		nd["floor"] = floor_t

static func _span(nd: Dictionary, dir: int, lo: int, hi: int) -> Array:
	## Range of door positions of a node across the corridor axis, limited to the band lo..hi.
	var a := maxi(int(nd["y0"]) if dir == 0 else int(nd["x0"]), lo)
	var b := mini(int(nd["y1"]) if dir == 0 else int(nd["x1"]), hi)
	if not nd["junction"] and b - a >= 2:
		a += 1
		b -= 1
	if a > b:
		a = clampi(int(nd["c"][1]) if dir == 0 else int(nd["c"][0]), lo, hi)
		b = a
	return [a, b]

static func _corridor(c: Ctx, e: Dictionary) -> void:
	var rng := c.rng
	var A: Dictionary = c.nodes[e["a"]]
	var B: Dictionary = c.nodes[e["b"]]
	var dir := int(e["dir"])
	var ra := _cell_rect(c, e["ca"])
	var lo: int = int(ra[1] if dir == 0 else ra[0]) + 2
	var hi: int = int(ra[3] if dir == 0 else ra[2]) - 2
	var sa := _span(A, dir, lo, hi)
	var sb := _span(B, dir, lo, hi)
	var start := (int(A["x1"]) if dir == 0 else int(A["y1"])) + 1
	var end := (int(B["x0"]) if dir == 0 else int(B["y0"])) - 1
	var ya := 0
	var yb := 0
	var olo := maxi(sa[0], sb[0])
	var ohi := mini(sa[1], sb[1])
	if olo <= ohi:
		ya = rng.randi_range(olo, ohi)
		yb = ya
	else:
		ya = rng.randi_range(sa[0], sa[1])
		yb = rng.randi_range(sb[0], sb[1])
	var leg := rng.randi_range(start + 1, end - 1) if end - start >= 2 else start
	var tiles: Array = []
	for along in range(start, leg + 1): tiles.append([along, ya])
	var step := 1 if yb >= ya else -1
	var ac := ya
	while ac != yb:
		ac += step
		tiles.append([leg, ac])
	for along in range(leg + 1, end + 1): tiles.append([along, yb])
	var wide := int(c.T.get("corridor_w", 1)) >= 2 and ya == yb and rng.randf() < float(c.T.get("wide", 0.7))
	var lane: Array = []
	if wide:
		var l2 := ya + 1 if ya + 1 <= hi + 1 else ya - 1
		for along in range(start + 1, end): lane.append([along, l2])
	var fl_cor := String(c.T.get("corridor_floor", c.T.get("floor", "concrete")))
	var channel := String(c.T.get("channel", ""))            # sewers: the second lane is the water
	var out: Array = []
	var k := 0
	for t in tiles + lane:
		var x: int = t[0] if dir == 0 else t[1]
		var y: int = t[1] if dir == 0 else t[0]
		var i := c.ti(x, y)
		if c.fl[i] == "":
			c.fl[i] = channel if (k >= tiles.size() and channel != "") else fl_cor
			c.rid[i] = -2
		out.append([x, y])
		k += 1
	e["tiles"] = out
	e["n_main"] = tiles.size()
	var pa: Array = out[0]
	var pb: Array = out[tiles.size() - 1]
	e["pa"] = pa
	e["pb"] = pb
	# one door per link, at the room it leads into; none between two junctions unless the link is locked
	var locked := int(e["lock"]) > 0 or bool(e["opt"])
	var door = null
	if e["opt"]:
		door = pa if (A["dead"] and not A["junction"]) else pb
	elif not B["junction"]: door = pb
	elif not A["junction"]: door = pa
	elif locked: door = pb
	if door != null and not locked and rng.randf() < float(c.T.get("open_arch", 0.12)): door = null
	if e.has("secret"):
		door = null
		e["block"] = pb if int(e["secret"]) == int(e["a"]) else pa      # the opening on the side people come from
	e["door"] = door

static func _trail(c: Ctx, a: Vector2i, b: Vector2i, rect: Array, wobble: float) -> Array:
	## 4-connected wandering line of tiles from a to b that stays inside rect [x0, y0, x1, y1].
	var rng := c.rng
	var out: Array = []
	var d := Vector2(b - a)
	var n := int(maxf(absf(d.x), absf(d.y)) * 3.0) + 1
	var perp := Vector2(-d.y, d.x).normalized()
	var ph := rng.randf() * TAU
	var k := 1.0 + rng.randf() * 1.5
	var prev := Vector2i(-99, -99)
	for i in n + 1:
		var t := float(i) / float(n)
		var p := Vector2(a).lerp(Vector2(b), t) + perp * sin(t * PI) * sin(t * PI * k + ph) * wobble
		var q := Vector2i(clampi(int(round(p.x)), rect[0], rect[2]), clampi(int(round(p.y)), rect[1], rect[3]))
		if q == prev: continue
		if prev.x != -99:
			# walk from prev to q in single steps, x first
			var cur := prev
			while cur != q:
				if cur.x != q.x: cur.x += signi(q.x - cur.x)
				else: cur.y += signi(q.y - cur.y)
				out.append(cur)
		else:
			out.append(q)
		prev = q
	return out

static func _tunnel(c: Ctx, e: Dictionary) -> void:
	## Cave passage: two wandering halves inside the two cells and a straight neck across the cell border,
	## the only place where the passage is guaranteed to be one tile wide (a gate can stand there).
	var rng := c.rng
	var A: Dictionary = c.nodes[e["a"]]
	var B: Dictionary = c.nodes[e["b"]]
	var dir := int(e["dir"])
	var ra := _cell_rect(c, e["ca"])
	var rb := _cell_rect(c, e["cb"])
	var ina := [ra[0] + 2, ra[1] + 2, ra[2] - 2, ra[3] - 2]
	var inb := [rb[0] + 2, rb[1] + 2, rb[2] - 2, rb[3] - 2]
	var ac := Vector2i(int(A["c"][0]), int(A["c"][1]))
	var bc := Vector2i(int(B["c"][0]), int(B["c"][1]))
	var neck: Array = []
	var a_end: Vector2i
	var b_start: Vector2i
	var gate: Array
	if dir == 0:
		var yn := clampi((ac.y + bc.y) / 2 + rng.randi_range(-2, 2), ra[1] + 3, ra[3] - 3)
		for x in range(ra[2] - 1, ra[2] + 3): neck.append([x, yn])
		a_end = Vector2i(ra[2] - 2, yn)
		b_start = Vector2i(ra[2] + 3, yn)
		gate = [ra[2] + 1, yn]
	else:
		var xn := clampi((ac.x + bc.x) / 2 + rng.randi_range(-2, 2), ra[0] + 3, ra[2] - 3)
		for y in range(ra[3] - 1, ra[3] + 3): neck.append([xn, y])
		a_end = Vector2i(xn, ra[3] - 2)
		b_start = Vector2i(xn, ra[3] + 3)
		gate = [xn, ra[3] + 1]
	var wob := float(c.T.get("wobble", 2.2))
	var ta := _trail(c, ac, a_end, ina, wob)
	var tb := _trail(c, b_start, bc, inb, wob)
	var fl_cor := String(c.T.get("corridor_floor", c.T.get("floor", "rock")))
	var out: Array = []
	var widen := float(c.T.get("tunnel_wide", 0.35))
	for part in [[ta, ina], [neck, null], [tb, inb]]:
		for t in part[0]:
			var x := int(t.x) if t is Vector2i else int(t[0])
			var y := int(t.y) if t is Vector2i else int(t[1])
			var i := c.ti(x, y)
			if c.fl[i] == "":
				c.fl[i] = fl_cor
				c.rid[i] = -2
			out.append([x, y])
			c.keep[i] = 1
			if part[1] != null and rng.randf() < widen:
				var o: Array = [[1, 0], [-1, 0], [0, 1], [0, -1]][rng.randi() % 4]
				var wx: int = x + o[0]
				var wy: int = y + o[1]
				var rc: Array = part[1]
				if wx >= rc[0] and wx <= rc[2] and wy >= rc[1] and wy <= rc[3] and c.fl[c.ti(wx, wy)] == "":
					c.fl[c.ti(wx, wy)] = fl_cor
					c.rid[c.ti(wx, wy)] = -2
	e["tiles"] = out
	e["n_main"] = out.size()
	e["pa"] = [a_end.x, a_end.y]
	e["pb"] = [b_start.x, b_start.y]
	var locked := int(e["lock"]) > 0 or bool(e["opt"])
	e["door"] = gate if locked else null
	if e.has("secret"): e["block"] = gate
	elif not locked and rng.randf() < float(c.T.get("gates", 0.0)): e["door"] = gate

static func _pools(c: Ctx) -> void:
	## Water or sludge basins in the middle of big built rooms; a walkway of two tiles stays all around.
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"] or not nd.get("built", false): continue
		var K := _kind(c, nd["kind"])
		if not K.has("pool"): continue
		var x0 := int(nd["x0"]) + 2
		var y0 := int(nd["y0"]) + 2
		var x1 := int(nd["x1"]) - 2
		var y1 := int(nd["y1"]) - 2
		if x1 - x0 < 1 or y1 - y0 < 1: continue
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				c.fl[c.ti(x, y)] = String(K["pool"])
				if String(K["pool"]) != "water": c.used[c.ti(x, y)] = 1
		nd["pool"] = [x0, y0, x1, y1]

static func _enclose(c: Ctx) -> void:
	var mat := String(c.T.get("wall", "concrete"))
	for y in c.h:
		for x in c.w:
			if c.fl[c.ti(x, y)] != "": continue
			var m := ""
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx: int = x + dx
					var ny: int = y + dy
					if not c.inside(nx, ny) or c.fl[c.ti(nx, ny)] == "": continue
					if m == "": m = mat
					var r := c.rid[c.ti(nx, ny)]
					if r >= 0:
						var K := _kind(c, c.nodes[r]["kind"])
						if K.has("wall"): m = String(K["wall"])
						elif c.T.has("walls") and (c.T["walls"] as Dictionary).has(c.nodes[r]["kind"]): m = String(c.T["walls"][c.nodes[r]["kind"]])
			if m != "": c.wl[c.ti(x, y)] = m

static func _keep_line(c: Ctx, ax: int, ay: int, bx: int, by: int) -> void:
	## L-shaped way from a to b, x first; only walkable tiles are marked.
	var x := ax
	var y := ay
	while true:
		if c.inside(x, y) and c.fl[c.ti(x, y)] != "" and c.fl[c.ti(x, y)] != "water": c.keep[c.ti(x, y)] = 1
		if x != bx: x += signi(bx - x)
		elif y != by: y += signi(by - y)
		else: break

static func _keep_paths(c: Ctx) -> void:
	## Corridors stay free; inside a room a way leads from every opening to the room's anchor tile.
	for e in c.edges:
		var tiles: Array = e["tiles"]
		for k in int(e["n_main"]):
			c.keep[c.ti(tiles[k][0], tiles[k][1])] = 1
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]:
			for y in range(int(nd["y0"]), int(nd["y1"]) + 1):
				for x in range(int(nd["x0"]), int(nd["x1"]) + 1): c.keep[c.ti(x, y)] = 1
			continue
		var ax := int(nd["c"][0])
		var ay := int(nd["c"][1])
		if nd.has("pool"):
			# the anchor moves onto the walkway; the ring around the basin is kept free
			var p: Array = nd["pool"]
			ax = int(p[0]) - 1
			ay = int(p[1]) - 1
			nd["c"] = [ax, ay]
			for x in range(int(p[0]) - 1, int(p[2]) + 2):
				c.keep[c.ti(x, int(p[1]) - 1)] = 1
				c.keep[c.ti(x, int(p[3]) + 1)] = 1
			for y in range(int(p[1]) - 1, int(p[3]) + 2):
				c.keep[c.ti(int(p[0]) - 1, y)] = 1
				c.keep[c.ti(int(p[2]) + 1, y)] = 1
		c.keep[c.ti(ax, ay)] = 1
		if not nd.get("built", false): continue          # cave chambers: the passages themselves run to the anchor
		var fronts: Array = []
		for ei in nd["edges"]:
			var e: Dictionary = c.edges[ei]
			var t: Array = e["pa"] if int(e["a"]) == i else e["pb"]
			var dir := int(e["dir"])
			var fx := int(t[0])
			var fy := int(t[1])
			if int(e["a"]) == i:
				if dir == 0: fx -= 1
				else: fy -= 1
			else:
				if dir == 0: fx += 1
				else: fy += 1
			fronts.append([fx, fy])
		nd["fronts"] = fronts
		for f in fronts:
			if nd.has("pool"):
				# straight in to the ring
				var p: Array = nd["pool"]
				var tx := clampi(int(f[0]), int(p[0]) - 1, int(p[2]) + 1)
				var ty := clampi(int(f[1]), int(p[1]) - 1, int(p[3]) + 1)
				if tx > int(p[0]) - 1 and tx < int(p[2]) + 1 and ty > int(p[1]) - 1 and ty < int(p[3]) + 1:
					ty = int(p[1]) - 1 if absi(int(f[1]) - (int(p[1]) - 1)) <= absi(int(f[1]) - (int(p[3]) + 1)) else int(p[3]) + 1
				_keep_line(c, int(f[0]), int(f[1]), tx, ty)
			else:
				_keep_line(c, int(f[0]), int(f[1]), ax, ay)

# ---------------------------------------------------------------- placing things
static func _room_tiles(c: Ctx, i: int) -> Array:
	var nd: Dictionary = c.nodes[i]
	var out: Array = []
	for y in range(int(nd["y0"]), int(nd["y1"]) + 1):
		for x in range(int(nd["x0"]), int(nd["x1"]) + 1):
			if c.rid[c.ti(x, y)] == i: out.append(Vector2i(x, y))
	return out

static func _room_ok(c: Ctx, i: int) -> bool:
	## Every walkable tile of the room can still be reached from its anchor (no furniture pockets).
	var nd: Dictionary = c.nodes[i]
	var x0 := int(nd["x0"])
	var y0 := int(nd["y0"])
	var x1 := int(nd["x1"])
	var y1 := int(nd["y1"])
	var total := 0
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if c.rid[c.ti(x, y)] == i and c.walkable(x, y): total += 1
	var ax := int(nd["c"][0])
	var ay := int(nd["c"][1])
	if not c.walkable(ax, ay): return false
	var seen := {Vector2i(ax, ay): true}
	var q: Array = [Vector2i(ax, ay)]
	var k := 0
	while k < q.size():
		var cur: Vector2i = q[k]
		k += 1
		for nb in neighbors(cur.x, cur.y):
			if nb.x < x0 or nb.y < y0 or nb.x > x1 or nb.y > y1 or seen.has(nb): continue
			if c.rid[c.ti(nb.x, nb.y)] != i or not c.walkable(nb.x, nb.y): continue
			seen[nb] = true
			q.append(nb)
	return seen.size() == total

static func _put(c: Ctx, pd: Dictionary, room := -1) -> bool:
	## Adds a prop if its sprite exists, its footprint is free and (solid props) nothing gets cut off.
	## Interactive props keep one neighbouring tile free for the person using them.
	var prop := String(pd.get("prop", ""))
	var r := int(pd.get("r", 0))
	var x := int(pd["x"])
	var y := int(pd["y"])
	var size := Vector2i(1, 1)
	if prop != "":
		if not c.man.has(prop): return false
		if r == 1 and not c.man.has(prop + "_r"):
			r = 0
			pd.erase("r")
		if not _sprite_ok(prop + "_r" if r == 1 else prop): return false
		size = _prop_size(prop, r)
		if FLAT.has(prop): pd["flat"] = true
		if NON_SOLID.has(prop) and not pd.has("solid"): pd["solid"] = false
	var solid := _pd_solid(pd)
	var tiles: Array = []
	for dy in size.y:
		for dx in size.x:
			var tx := x + dx
			var ty := y + dy
			if not c.inside(tx, ty): return false
			var i := c.ti(tx, ty)
			if c.fl[i] == "" or c.fl[i] == "water" or c.wl[i] != "" or c.used[i] == 1: return false
			if solid and c.keep[i] == 1: return false
			if room >= 0 and c.rid[i] != room: return false
			tiles.append(i)
	var access := -1
	if solid:
		for i in tiles: c.blk[i] = 1
		var ok := true
		if room >= 0: ok = _room_ok(c, room)
		if ok and _pd_interactive(pd):
			access = _access(c, x, y, size)
			if access < 0: ok = false
		if not ok:
			for i in tiles: c.blk[i] = 0
			return false
	for i in tiles: c.used[i] = 1
	if access >= 0: c.keep[access] = 1
	if not pd.has("id"):
		c.n += 1
		pd["id"] = "dg%d" % c.n
	c.props.append(pd)
	return true

static func _access(c: Ctx, x: int, y: int, size: Vector2i) -> int:
	## A walkable tile beside the footprint (4-neighbours are always hex neighbours), preferring one that is kept free anyway.
	var best := -1
	for dy in size.y:
		for dx in size.x:
			for o in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
				var nx: int = x + dx + o[0]
				var ny: int = y + dy + o[1]
				if not c.walkable(nx, ny): continue
				var i := c.ti(nx, ny)
				if c.keep[i] == 1: return i
				if best < 0 and c.used[i] == 0: best = i
	return best

static func _free(c: Ctx, x: int, y: int, room: int) -> bool:
	if not c.inside(x, y): return false
	var i := c.ti(x, y)
	return c.rid[i] == room and c.used[i] == 0 and c.wl[i] == "" and c.fl[i] != "" and c.fl[i] != "water"

static func _spots(c: Ctx, room: int, at: String, prop: String) -> Array:
	## Candidate placements [x, y, r] for a prop in a room, best first within a shuffled order.
	var nd: Dictionary = c.nodes[room]
	var out: Array = []
	var s0 := _prop_size(prop, 0)
	var has_r := c.man.has(prop + "_r")
	var s1 := _prop_size(prop, 1) if has_r else s0
	var cx := int(nd["c"][0])
	var cy := int(nd["c"][1])
	for t in _room_tiles(c, room):
		var x: int = t.x
		var y: int = t.y
		if c.used[c.ti(x, y)] == 1: continue
		var wn := c.is_wall(x, y - 1)
		var ws := c.is_wall(x, y + s0.y)
		var ww := c.is_wall(x - 1, y)
		var we := c.is_wall(x + s1.x, y)
		match at:
			"wall":
				if wn: out.append([x, y, 0, 0.0])
				elif ww: out.append([x, y, 1 if has_r else 0, 0.1])
				elif ws: out.append([x, y, 0, 1.0])
				elif we: out.append([x, y, 1 if has_r else 0, 1.0])
			"back":
				if wn: out.append([x, y, 0, 0.0])
				elif ww: out.append([x, y, 1 if has_r else 0, 0.0])
			"corner":
				if (wn or c.is_wall(x, y + 1)) and (ww or c.is_wall(x + 1, y)): out.append([x, y, 0 if wn else (1 if has_r else 0), 0.0 if (wn and ww) else 0.5])
			"center":
				var open := true
				for o in [[1, 0], [-1, 0], [0, 1], [0, -1], [1, 1], [-1, -1], [1, -1], [-1, 1]]:
					if c.is_wall(x + o[0], y + o[1]): open = false
				if open: out.append([x, y, c.rng.randi() % 2 if has_r else 0, 0.15 * (absi(x - cx) + absi(y - cy))])
			"mid":
				out.append([x, y, 0, float(absi(x + s0.x / 2 - cx) + absi(y + s0.y / 2 - cy))])
			_:
				out.append([x, y, c.rng.randi() % 2 if has_r else 0, 0.0])
	for o in out: o[3] = float(o[3]) + c.rng.randf() * (0.9 if at != "mid" else 0.2)
	out.sort_custom(func(a, b): return a[3] < b[3])
	return out

static func _rule_pd(c: Ctx, rule: Dictionary, prop: String, x: int, y: int, r: int, room: int) -> Dictionary:
	var pd := {"prop": prop, "x": x, "y": y}
	if r == 1: pd["r"] = 1
	for k in ["name", "desc", "tint", "see_through"]:
		if rule.has(k): pd[k] = rule[k]
	if rule.has("solid"): pd["solid"] = bool(rule["solid"])
	if rule.has("names"): pd["name"] = String(c.pick(rule["names"]))
	var rich := room >= 0 and (bool(_kind(c, c.nodes[room]["kind"]).get("rich", false)) or bool(rule.get("cache", false)))
	var loot_f := 1.0 if rich else float(c.T.get("loot_f", 0.62))
	if DB.props.get(prop, {}).has("container") and not rule.has("c") and not rich and c.rng.randf() > loot_f + 0.15: pd["container"] = null      # empty: just a crate
	if rule.has("c") and c.rng.randf() < float(rule.get("cch", 1.0)) * loot_f:
		var table := String(rule["c"])
		if c.danger >= 3 and rule.has("c_hi"): table = String(rule["c_hi"])
		if DB.loot.has(table):
			var cd := {"loot": table}
			if rule.has("lock"): cd["lock"] = c.roll(rule["lock"]) + (c.danger - 1) * 5
			pd["container"] = cd
	elif rule.has("alt") and rule.has("c"):
		pd["prop"] = String(rule["alt"])
	if rule.has("text"):
		var txt = rule["text"]
		pd["text"] = String(c.pick(txt)) if txt is Array else String(txt)
	if bool(rule.get("note", false)):
		var notes: Array = c.T.get("notes", [])
		if notes.is_empty(): return {}
		pd["text"] = String(notes[c.rng.randi() % notes.size()])
		pd["name"] = "Notice board"
	if bool(rule.get("cache", false)):
		# the reward at the end: the tier cache of data/loot/dungeon.json when it exists
		var table := "de_cache_t%d" % c.danger
		if not DB.loot.has(table): table = "safe" if c.danger >= 3 else "footlocker_military"
		if DB.loot.has(table): pd["container"] = {"loot": table, "lock": int(c.tier.get("pick", 30))}
		var theme_table := "de_theme_%s" % String(c.S["theme"])
		if DB.loot.has(theme_table) and prop != "w_chest_locked": pd["container"] = {"loot": theme_table}
	if rule.has("use"): pd["use"] = rule["use"]
	if rule.has("station"): pd["use"] = ["craft_at('%s')" % String(rule["station"])]
	var lit := String(c.nodes[room]["lit"]) if room >= 0 else "lit"
	var pl: Dictionary = c.D.get("prop_lights", {})
	if bool(rule.get("light_off", false)):
		pass
	elif pl.has(prop):
		var L: Dictionary = pl[prop]
		if bool(L.get("always", false)) or lit == "lit" or lit == "dim":
			if not bool(L.get("always", false)) or c.rng.randf() < 0.8: pd["light"] = L.duplicate()
	elif DB.props.get(prop, {}).has("light") and (lit == "dark" or lit == "red") and not bool(rule.get("on", false)):
		pd["light"] = null
	return pd

static func _furnish(c: Ctx, room: int) -> void:
	var nd: Dictionary = c.nodes[room]
	var K := _kind(c, nd["kind"])
	var rules: Array = K.get("props", [])
	var extra: Dictionary = c.T.get("props", {})
	if extra.has(nd["kind"]): rules = rules + (extra[nd["kind"]] as Array)
	var budget := int(float(nd["tiles"]) * float(K.get("fill", 0.34)))
	var area_f := clampf(sqrt(float(nd["tiles"]) / 36.0), 0.8, 2.2)        # bigger rooms hold more of everything
	var placed := 0
	for rule in rules:
		if placed >= budget: break
		if rule.has("ch") and c.rng.randf() > float(rule["ch"]): continue
		if int(rule.get("min_danger", 1)) > c.danger or int(rule.get("max_danger", 5)) < c.danger: continue
		if rule.has("theme") and not (rule["theme"] as Array).has(c.S["theme"]): continue
		var plist := _avail(c, rule.get("p", ""))
		if plist.is_empty(): continue
		var n := c.roll(rule.get("n", 1))
		var at := String(rule.get("at", "wall"))
		if n >= 2 and at != "rows" and at != "mid": n = int(round(n * area_f))
		if at == "rows":
			placed += _rows(c, room, rule, n, plist)
			continue
		for k in n:
			var prop := String(c.pick(plist))
			var done := false
			var tries := 0
			for s in _spots(c, room, at, prop):
				tries += 1
				if tries > 14: break
				var pd := _rule_pd(c, rule, prop, s[0], s[1], s[2], room)
				if pd.is_empty(): break
				if _put(c, pd, room):
					done = true
					var sz := _prop_size(String(pd["prop"]), int(pd.get("r", 0)))
					placed += sz.x * sz.y
					if rule.has("with"): _beside(c, room, pd, rule["with"])
					break
			if not done: break

static func _beside(c: Ctx, room: int, pd: Dictionary, with: Dictionary) -> void:
	## A companion piece next to a prop that was just placed (chair at a desk, lamp on a table).
	var sz := _prop_size(String(pd["prop"]), int(pd.get("r", 0)))
	var x := int(pd["x"])
	var y := int(pd["y"])
	var cand: Array = []
	for dx in sz.x:
		cand.append([x + dx, y + sz.y])
		cand.append([x + dx, y - 1])
	for dy in sz.y:
		cand.append([x + sz.x, y + dy])
		cand.append([x - 1, y + dy])
	c.shuffle(cand)
	var prop := String(with.get("p", ""))
	for t in cand:
		if not _free(c, t[0], t[1], room): continue
		var q := _rule_pd(c, with, prop, t[0], t[1], 0, room)
		if q.is_empty() or _put(c, q, room): return

static func _avail(c: Ctx, p) -> Array:
	## The props of a rule that exist right now (manifest entry and picture).
	var out: Array = []
	for q in (p if p is Array else [p]):
		if c.man.has(String(q)) and _sprite_ok(String(q)): out.append(String(q))
	return out

static func _rows(c: Ctx, room: int, rule: Dictionary, n_max: int, plist: Array) -> int:
	## Parallel rows of one prop with aisles between them (shelves, bunks, benches, pods).
	var nd: Dictionary = c.nodes[room]
	var step := int(rule.get("step", 3))
	var off := int(rule.get("off", 1))
	var gap := int(rule.get("gap", 0))
	var axis := String(rule.get("axis", "auto"))
	var x0 := int(nd["x0"])
	var y0 := int(nd["y0"])
	var x1 := int(nd["x1"])
	var y1 := int(nd["y1"])
	if axis == "auto": axis = "x" if (x1 - x0) >= (y1 - y0) else "y"
	var placed := 0
	var count := 0
	var first := String(plist[0])
	var r := 0 if axis == "x" else (1 if c.man.has(first + "_r") else 0)
	var sz := _prop_size(first, r)
	var inset := int(rule.get("inset", 1))
	if axis == "x":
		var y := y0 + off
		while y + sz.y - 1 <= y1 - (0 if off == 0 else 1):
			var x := x0 + inset
			while x + sz.x - 1 <= x1 - inset:
				if count >= n_max: return placed
				var prop := String(c.pick(plist))
				if _put(c, _rule_pd(c, rule, prop, x, y, r, room), room):
					placed += sz.x * sz.y
					count += 1
				x += sz.x + gap
			y += step
	else:
		var x := x0 + off
		while x + sz.x - 1 <= x1 - (0 if off == 0 else 1):
			var y := y0 + inset
			while y + sz.y - 1 <= y1 - inset:
				if count >= n_max: return placed
				var prop := String(c.pick(plist))
				if _put(c, _rule_pd(c, rule, prop, x, y, r, room), room):
					placed += sz.x * sz.y
					count += 1
				y += sz.y + gap
			x += step
	return placed

# ---------------------------------------------------------------- stairs, doors, locks
static func _stair_spot(c: Ctx, room: int, prop: String, far_from: Array) -> Array:
	## [x, y, r] for a stairs prop: against a back wall, away from the openings (far_from: tiles).
	var best: Array = []
	var best_s := -1e9
	for r in 2:
		if r == 1 and not c.man.has(prop + "_r"): continue
		var sz := _prop_size(prop, r)
		for t in _room_tiles(c, room):
			var ok := true
			var wall := 0.0
			for dy in sz.y:
				for dx in sz.x:
					var x: int = t.x + dx
					var y: int = t.y + dy
					if not _free(c, x, y, room) or c.keep[c.ti(x, y)] == 1: ok = false
					elif c.is_wall(x, y - 1) or c.is_wall(x - 1, y): wall += 1.0
					elif c.is_wall(x, y + 1) or c.is_wall(x + 1, y): wall += 0.4
			if not ok: continue
			var d := 99.0
			for f in far_from: d = minf(d, float(absi(int(f[0]) - t.x) + absi(int(f[1]) - t.y)))
			var s := wall * 3.0 + minf(d, 9.0) + c.rng.randf()
			if s > best_s:
				best_s = s
				best = [t.x, t.y, r]
	return best

static func _stairs(c: Ctx) -> void:
	var S := c.S
	var up_prop := String(c.T.get("up", "stairs_up"))
	var down_prop := String(c.T.get("down", "stairs_down"))
	for which in ["up", "down"]:
		var room := c.entry if which == "up" else c.exit
		var nd: Dictionary = c.nodes[room]
		var fronts: Array = nd.get("fronts", [nd["c"]])
		if fronts.is_empty(): fronts = [nd["c"]]
		var spawn_name := "from_up" if which == "up" else "from_down"
		var has_link: bool = which == "up" or S["down"] != null
		var at: Array = []
		if has_link:
			var prop := up_prop if which == "up" else down_prop
			if not c.man.has(prop) or not _sprite_ok(prop): prop = "stairs_up" if which == "up" else "stairs_down"
			var spot := _stair_spot(c, room, prop, fronts)
			if not spot.is_empty():
				var names: Dictionary = c.D.get("stair_names", {})
				var pd := {"id": "dg_" + which, "prop": prop, "x": spot[0], "y": spot[1], "to": _link(S["up"] if which == "up" else S["down"])}
				if int(spot[2]) == 1: pd["r"] = 1
				pd["name"] = String(names.get(prop, prop.replace("_", " ").capitalize()))
				if which == "up":
					pd["desc"] = "The way back up and out." if (S["up"] is String and S["up"] == "world") or int(S["level"]) <= 1 else "Back up to level %d." % (int(S["level"]) - 1)
				else:
					pd["desc"] = "Further down. Level %d of %d." % [int(S["level"]) + 1, int(S["levels"])]
				if _put(c, pd, room):
					var sz := _prop_size(prop, int(spot[2]))
					at = [int(spot[0]), int(spot[1])]
					c.gen["stairs_" + which] = at
					# arrival tile: beside the stairs, inside the room
					var bestt: Array = []
					for dy in range(-1, sz.y + 1):
						for dx in range(-1, sz.x + 1):
							var x: int = at[0] + dx
							var y: int = at[1] + dy
							if (dx >= 0 and dx < sz.x and dy >= 0 and dy < sz.y) or not _free(c, x, y, room) or not c.walkable(x, y): continue
							if (dx < 0 or dx >= sz.x) and (dy < 0 or dy >= sz.y): continue      # no diagonals
							if bestt.is_empty() or c.keep[c.ti(x, y)] == 1: bestt = [x, y]
					if not bestt.is_empty(): at = bestt
		if at.is_empty(): at = [int(nd["c"][0]), int(nd["c"][1])]
		c.spawns[spawn_name] = at
		c.keep[c.ti(at[0], at[1])] = 1
		c.used[c.ti(at[0], at[1])] = 1
		_keep_line(c, at[0], at[1], int(nd["c"][0]), int(nd["c"][1]))
	c.spawns["default"] = c.spawns["from_up"]

static func _key_item(c: Ctx, n: int) -> String:
	var ks: Array = c.T.get("keys", c.D.get("keys", {}).get("default", []))
	for k in range(n, n + ks.size()):
		var kid := String(ks[k % ks.size()])
		if DB.items.has(kid): return kid
	return ""

static func _doors(c: Ctx) -> void:
	var rng := c.rng
	var dtype := String(c.T.get("door", "metal"))
	var pick_dc := int(c.tier.get("pick", 30))
	var n_key := 0
	for e in c.edges:
		if e.get("door") == null: continue
		var t: Array = e["door"]
		var x := int(t[0])
		var y := int(t[1])
		c.n += 1
		var d := {"type": dtype, "open": false}
		var pd := {"id": "dgd%d" % c.n, "x": x, "y": y, "door": d, "name": "Door"}
		var lock_n := int(e["lock"])
		var into: Dictionary = c.nodes[e["b"]]
		if lock_n > 0 or e["opt"]:
			var kind := "key"
			var modes: Array = c.T.get("lock_kinds", ["key", "key", "switch"])
			kind = String(c.pick(modes))
			if e["opt"]: kind = "key" if rng.randf() < 0.5 else "pick"
			var key := _key_item(c, n_key) if kind == "key" else ""
			if kind == "key" and key == "": kind = "switch" if lock_n > 0 else "pick"
			var L := {"door": pd["id"], "x": x, "y": y, "kind": kind, "main": lock_n > 0, "n": lock_n, "edge": int(e["i"])}
			if kind == "key":
				n_key += 1
				d["key"] = key
				d["lock"] = pick_dc + (10 if e["opt"] else 0)
				pd["use"] = ["take('%s', 1)" % key]
				L["key"] = key
				pd["name"] = "Locked door"
				pd["desc"] = "Locked. The %s fits it; a good set of picks might too." % String(DB.item(key).get("name", "key")).to_lower()
			elif kind == "switch":
				d["lock"] = 999
				d["type"] = String(c.T.get("door_heavy", "blast"))
				pd["name"] = "Sealed door"
				pd["desc"] = "Sealed from somewhere else. No keyhole on this side, only a dead indicator lamp."
			else:
				d["lock"] = pick_dc + 15
				pd["name"] = "Locked door"
				pd["desc"] = "Locked, and nobody left the key. A lock like this gives way to patience and picks."
			c.locks.append(L)
			e["lock_rec"] = L
		else:
			if not into["junction"] and _kind(c, into["kind"]).has("door"): d["type"] = String(_kind(c, into["kind"])["door"])
			if rng.randf() < float(c.T.get("open_doors", 0.2)): d["open"] = true
			var names: Dictionary = c.D.get("door_names", {})
			if not into["junction"] and names.has(into["kind"]): pd["name"] = String(names[into["kind"]])
		if not ResourceLoader.exists("res://assets/props/door_%s_closed.png" % d["type"]) and not c.man.has("door_%s_closed" % d["type"]): d["type"] = "metal"
		c.fl[c.ti(x, y)] = c.fl[c.ti(x, y)] if c.fl[c.ti(x, y)] != "" else String(c.T.get("floor", "concrete"))
		c.used[c.ti(x, y)] = 1
		c.keep[c.ti(x, y)] = 1
		c.props.append(pd)
		e["door_id"] = pd["id"]

static func _zone_rooms(c: Ctx, max_zone: int, avoid: Array) -> Array:
	## Real rooms in a lock zone <= max_zone, dead ends and side rooms first.
	var out: Array = []
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"] or int(nd["zone"]) > max_zone or avoid.has(i) or nd.get("vault", false): continue
		var score := c.rng.randf()
		if int(nd["zone"]) == max_zone: score += 2.0
		if nd["dead"]: score += 1.5
		elif not nd["main"]: score += 0.8
		if i == c.entry: score -= 1.0
		out.append([score, i])
	out.sort_custom(func(a, b): return a[0] > b[0])
	var res: Array = []
	for o in out: res.append(o[1])
	return res

static func _behind(c: Ctx, e: Dictionary) -> Array:
	## Nodes that lie behind a tree edge, seen from the entrance.
	var far: int = e["b"] if int(c.nodes[e["b"]]["depth"]) > int(c.nodes[e["a"]]["depth"]) else e["a"]
	var out: Array = [far]
	var k := 0
	while k < out.size():
		var a: int = out[k]
		k += 1
		for ei in c.nodes[a]["edges"]:
			var f: Dictionary = c.edges[ei]
			if f == e: continue
			var o: int = f["b"] if int(f["a"]) == a else f["a"]
			if not out.has(o) and int(c.nodes[o]["depth"]) > int(c.nodes[a]["depth"]) and f["tree"]: out.append(o)
			elif not out.has(o) and not f["tree"]: out.append(o)
	return out

static func _keys(c: Ctx) -> void:
	## The key or the switch of every lock goes into a room that can be reached before the door.
	var rng := c.rng
	for L in c.locks:
		if String(L["kind"]) == "pick": continue
		var e: Dictionary = c.edges[int(L["edge"])]
		var rooms: Array = []
		if L["main"]:
			rooms = _zone_rooms(c, int(L["n"]) - 1, [])
		else:
			var avoid := _behind(c, e)
			var zmax := 0
			for nd in c.nodes: zmax = maxi(zmax, int(nd["zone"]))
			rooms = _zone_rooms(c, zmax, avoid)
			# a vault key may lie anywhere, also deeper in: shuffle the best half
			var half: Array = rooms.slice(0, maxi(1, rooms.size() / 2))
			c.shuffle(half)
			rooms = half + rooms.slice(half.size())
		var done := false
		for room in rooms:
			if String(L["kind"]) == "key": done = _hide_key(c, room, L)
			else: done = _place_switch(c, room, L)
			if done:
				L["node"] = room
				break
		if not done:
			# no room took it: the door loses its lock rather than the level its exit
			L["kind"] = "open"
			for pd in c.props:
				if String(pd.get("id", "")) == String(L["door"]):
					pd["door"].erase("key")
					pd["door"]["lock"] = 0
					pd.erase("use")
					pd["name"] = "Door"
					pd.erase("desc")
	var _unused := rng

static func _hide_key(c: Ctx, room: int, L: Dictionary) -> bool:
	var key := String(L["key"])
	var cands: Array = []
	for pd in c.props:
		if not pd.has("container") or pd["container"] == null: continue
		var cd: Dictionary = pd["container"]
		if int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != "": continue
		if c.rid[c.ti(int(pd["x"]), int(pd["y"]))] != room: continue
		cands.append(pd)
	var holder = null
	if not cands.is_empty(): holder = c.pick(cands)
	else:
		# nothing to hide it in: somebody dropped a satchel, or died holding it
		var opts: Array = c.T.get("key_holders", [["sack_pile", "Abandoned satchel"], ["bone_pile", "Old bones"], ["footlocker", "Footlocker"]])
		var o: Array = c.pick(opts)
		for s in _spots(c, room, "wall", String(o[0])) + _spots(c, room, "any", String(o[0])):
			var pd := {"prop": String(o[0]), "x": s[0], "y": s[1], "name": String(o[1]), "container": {"loot": "corpse_civilian" if DB.loot.has("corpse_civilian") else ""}}
			if String(pd["container"]["loot"]) == "": pd["container"].erase("loot")
			if _put(c, pd, room):
				holder = pd
				break
	if holder == null: return false
	var cd: Dictionary = holder["container"]
	var items: Array = cd.get("items", [])
	items.append([key, 1])
	cd["items"] = items
	L["holder"] = String(holder["id"])
	return true

static func _place_switch(c: Ctx, room: int, L: Dictionary) -> bool:
	var sw: Array = c.T.get("switches", [["lever_panel", "Door control"], ["fuse_box", "Breaker box"]])
	var o: Array = c.pick(sw)
	var prop := String(o[0])
	if not c.man.has(prop): prop = "lever_panel"
	for s in _spots(c, room, "wall", prop):
		var pd := {"prop": prop, "x": s[0], "y": s[1], "name": String(o[1]), "once": true,
			"desc": "One switch is taped over with a strip of cloth, as if somebody wanted to find it again in the dark.",
			"used_text": "The switch is thrown. Whatever it held shut is open now.",
			"use": ["say('Something heavy unlatches, far off in the dark.', 'good')", "sfx('door_blast')", "unlock('%s')" % String(L["door"]), "xp(%d)" % (10 + 5 * c.danger)]}
		if int(s[2]) == 1: pd["r"] = 1
		if _put(c, pd, room):
			L["holder"] = String(pd["id"])
			return true
	return false

static func _has_loot(pd: Dictionary) -> bool:
	if not pd.has("prop"): return false
	if pd.has("container"): return pd["container"] != null
	return DB.props.get(String(pd["prop"]), {}).has("container")

static func _min_loot(c: Ctx) -> void:
	## No level is empty-handed: small caves and drains get a few stashes in their side rooms and deepest corners.
	var want := 3 + int(c.w * c.h / 1600.0)
	var have := 0
	for pd in c.props:
		if _has_loot(pd): have += 1
	if have >= want: return
	var order: Array = []
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"] or i == c.entry or bool(nd.get("vault", false)) or bool(nd.get("secret", false)): continue
		order.append([(1000 if int(nd["deg"]) == 1 else 0) + int(nd["depth"]) * 10 + c.rng.randi() % 10, i])
	order.sort_custom(func(a, b): return a[0] > b[0])
	var stash: Array = _avail(c, c.T.get("stash", ["w_crate_wood", "w_trunk_duffel", "w_toolbox", "w_ammo_box"]))
	if stash.is_empty(): return
	var tables: Array = []
	for t in c.T.get("stash_loot", ["crate", "toolbox", "locker", "corpse_civilian"]):
		if DB.loot.has(String(t)): tables.append(t)
	if tables.is_empty(): return
	for pass_i in 2:
		for o in order:
			if have >= want: return
			var prop := String(c.pick(stash))
			var tries := 0
			for s in _spots(c, int(o[1]), "wall" if pass_i == 0 else "any", prop):
				tries += 1
				if tries > 10: break
				var pd := {"prop": prop, "x": s[0], "y": s[1], "container": {"loot": String(c.pick(tables))}}
				if int(s[2]) == 1: pd["r"] = 1
				if _put(c, pd, int(o[1])):
					have += 1
					break

static func _secret(c: Ctx) -> void:
	## The hidden room: its doorway is blocked by something that can be shifted. Never needed, always worth it.
	for e in c.edges:
		if not e.has("secret") or not e.has("block"): continue
		var t: Array = e["block"]
		var x := int(t[0])
		var y := int(t[1])
		var i := c.ti(x, y)
		if c.used[i] == 1 or not c.walkable(x, y): continue
		var room := int(e["secret"])
		var other: Dictionary = c.nodes[int(e["b"]) if int(e["a"]) == room else int(e["a"])]
		var opts: Array = c.T.get("blockers", [])
		if opts.is_empty(): opts = c.D.get("blockers", {}).get("rock" if (c.organic or other["junction"]) else "room", [])
		var avail: Array = []
		for o in opts:
			if c.man.has(String(o["p"])) and _sprite_ok(String(o["p"])) and _prop_size(String(o["p"]), 0) == Vector2i(1, 1): avail.append(o)
		if avail.is_empty(): avail = [{"p": "rubble_pile", "name": "Heap of rubble", "desc": "Stacked, not fallen.", "open": "You drag the rubble aside. There is a way through.", "fail": "Too heavy to shift with bare hands. A lever would do it, or a stronger back.", "hint": "A draught comes through the rubble. There is a space behind it."}]
		var o: Dictionary = c.pick(avail)
		c.n += 1
		var pid := "dgs%d" % c.n
		var along_y := c.is_wall(x, y - 1) and c.is_wall(x, y + 1)
		var pd := {"id": pid, "prop": String(o["p"]), "x": x, "y": y, "secret": true, "solid": true, "name": String(o.get("name", "Obstruction")), "desc": String(o.get("desc", "")),
			"req": "attr('STR') >= 6 or has_item('crowbar') or has_item('tool_kit') or skill('engineering') >= 35",
			"req_fail": String(o.get("fail", "It will not shift. A lever would do it, or a stronger back.")),
			"use": ["say('%s', 'good')" % _q(String(o.get("open", "It shifts. There is a way through."))), "sfx('door_metal')", "set_prop('%s', 'removed', true)" % pid, "xp(%d)" % (15 + 5 * c.danger)]}
		if along_y and c.man.has(String(o["p"]) + "_r"): pd["r"] = 1
		c.props.append(pd)
		c.blk[i] = 1
		c.used[i] = 1
		c.gen["secret_nodes"] = [room]
		# people with sharp eyes get a hint when they pass
		var hx := x
		var hy := y
		for nb in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = x + nb[0]
			var ny: int = y + nb[1]
			if c.walkable(nx, ny) and c.rid[c.ti(nx, ny)] != room and not _leads_to(c, e, nx, ny, room):
				hx = nx
				hy = ny
		c.triggers.append({"id": "dg_hint_%s" % pid, "x": hx - 1, "y": hy - 1, "w": 3, "h": 3, "once": true, "stop": false, "if": "attr('PER') >= 6 or skill('survival') >= 40",
			"do": ["say('%s', 'good')" % _q(String(o.get("hint", "Something here is not where it belongs.")))]})

static func _leads_to(c: Ctx, e: Dictionary, x: int, y: int, room: int) -> bool:
	## Is this corridor tile of link e on the hidden room's side of the blocked tile?
	var tiles: Array = e["tiles"]
	var bi := -1
	var ti := -1
	for k in tiles.size():
		if int(tiles[k][0]) == int(e["block"][0]) and int(tiles[k][1]) == int(e["block"][1]): bi = k
		if int(tiles[k][0]) == x and int(tiles[k][1]) == y: ti = k
	if bi < 0 or ti < 0: return false
	var toward_b := int(e["b"]) == room
	return (ti > bi) == toward_b

# ---------------------------------------------------------------- light
static func _lights(c: Ctx) -> void:
	var rng := c.rng
	var LT: Dictionary = c.D.get("lights", {})
	var base: Dictionary = LT.get(String(c.T.get("light", "cold")), {"color": "#bfe0ff", "r": 6, "e": 0.7, "flicker": 0.06, "z": 2.4})
	var red: Dictionary = LT.get("red", {"color": "#ff5a40", "r": 4.5, "e": 0.55, "flicker": 0.25, "z": 2.2})
	var lamp := String(c.T.get("lamp", "lamp_bunker"))
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]: continue
		var state := String(nd["lit"])
		var K := _kind(c, nd["kind"])
		var cx := int(nd["c"][0])
		var cy := int(nd["c"][1])
		var rw := int(nd["x1"]) - int(nd["x0"]) + 1
		var rh := int(nd["y1"]) - int(nd["y0"]) + 1
		if state == "lit":
			var L := base.duplicate()
			if K.has("light") and LT.has(String(K["light"])): L = (LT[String(K["light"])] as Dictionary).duplicate()
			if i == c.entry and int(c.S["level"]) == 1 and bool(c.T.get("daylight", false)) and LT.has("day"): L = (LT["day"] as Dictionary).duplicate()      # the way in still lets the day through
			L["r"] = clampf(maxf(rw, rh) * 0.75, 4.5, 9.0)
			var pts: Array = [[cx, cy]]
			if maxi(rw, rh) >= 13:
				pts = [[int(nd["x0"]) + rw / 4, int(nd["y0"]) + rh / 4], [int(nd["x1"]) - rw / 4, int(nd["y1"]) - rh / 4]] if rw >= rh else [[int(nd["x0"]) + rw / 4, int(nd["y0"]) + rh / 4], [int(nd["x1"]) - rw / 4, int(nd["y1"]) - rh / 4]]
			for p in pts:
				c.n += 1
				c.props.append({"id": "dgl%d" % c.n, "x": p[0], "y": p[1], "solid": false, "light": L.duplicate()})
			if c.man.has(lamp) and rng.randf() < 0.6:
				for s in _spots(c, i, "corner", lamp):
					var pd := {"prop": lamp, "x": s[0], "y": s[1]}
					if c.D.get("prop_lights", {}).has(lamp): pd["light"] = (c.D["prop_lights"][lamp] as Dictionary).duplicate()
					if _put(c, pd, i): break
		elif state == "dim":
			var dl: Array = c.T.get("dim_lamps", ["w_lantern", "lamp_floor"])
			var prop := String(c.pick(dl))
			for s in _spots(c, i, "wall", prop):
				var pd := {"prop": prop, "x": s[0], "y": s[1]}
				if c.D.get("prop_lights", {}).has(prop): pd["light"] = (c.D["prop_lights"][prop] as Dictionary).duplicate()
				if _put(c, pd, i): break
		elif state == "red":
			var done := false
			if c.man.has("w_warning_light") and _sprite_ok("w_warning_light"):
				for s in _spots(c, i, "wall", "w_warning_light"):
					if _put(c, {"prop": "w_warning_light", "x": s[0], "y": s[1]}, i):
						done = true
						break
			if not done:
				c.n += 1
				c.props.append({"id": "dgl%d" % c.n, "x": cx, "y": cy, "solid": false, "light": red.duplicate()})
	# corridors: a lamp now and then, long dark stretches in between
	var p_cor := float(c.tier.get("lit", 0.6)) * float(c.T.get("corridor_lit", 0.5))
	for e in c.edges:
		var tiles: Array = e["tiles"]
		var nm := int(e["n_main"])
		if nm < 5 or rng.randf() > p_cor: continue
		var t: Array = tiles[nm / 2]
		var L := base.duplicate() if rng.randf() < 0.75 else red.duplicate()
		L["r"] = 4.5
		L["e"] = float(L.get("e", 0.7)) * 0.85
		c.n += 1
		c.props.append({"id": "dgl%d" % c.n, "x": t[0], "y": t[1], "solid": false, "light": L})

static func _light_states(c: Ctx) -> void:
	## Which rooms have power: lit, dim (one lantern), red (emergency light) or dark.
	var p_lit := float(c.tier.get("lit", 0.6)) * float(c.T.get("lit", 1.0)) * maxf(0.55, 1.0 - 0.12 * (int(c.S["level"]) - 1))
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]:
			nd["lit"] = "dark"
			continue
		var r := c.rng.randf()
		var K := _kind(c, nd["kind"])
		var p := clampf(p_lit + float(K.get("lit_add", 0.0)), 0.0, 1.0)
		if i == c.entry: p = 1.0 if bool(c.T.get("daylight", false)) else maxf(p, 0.85)
		if r < p: nd["lit"] = "lit"
		elif r < p + (1.0 - p) * 0.35: nd["lit"] = "dim"
		elif r < p + (1.0 - p) * 0.6: nd["lit"] = "red" if not c.organic else "dark"
		else: nd["lit"] = "dark"

# ---------------------------------------------------------------- inhabitants
static func _face(dx: int, dy: int) -> int:
	if dx == 0 and dy == 0: return 2
	var a := atan2(float(dy), float(dx))            # 0 = +x, PI/2 = +y
	return posmod(int(round(a / (PI / 4.0))), 8)

static func _actor_spot(c: Ctx, room: int, near: Array, dmin: int, dmax: int) -> Array:
	var best: Array = []
	var best_s := 1e9
	for t in _room_tiles(c, room):
		if c.used[c.ti(t.x, t.y)] == 1 or not c.walkable(t.x, t.y): continue
		var d := absi(t.x - int(near[0])) + absi(t.y - int(near[1]))
		var s := float(maxi(0, dmin - d) * 4 + maxi(0, d - dmax)) + c.rng.randf() * 1.5
		if s < best_s:
			best_s = s
			best = [t.x, t.y]
	return best

static func _add_actor(c: Ctx, tpl: String, x: int, y: int, extra := {}) -> Dictionary:
	c.na += 1
	var ad := {"id": "%s_a%d" % [String(c.S["id"]), c.na], "tpl": tpl, "x": x, "y": y, "face": c.rng.randi() % 8}
	# what lives in a dungeon attacks on sight, whatever team its template has above ground (the boss keeps its own)
	var team := String(DB.actors.get(tpl, {}).get("team", "neutral"))
	if not extra.has("id") and not ["raiders", "beasts", "hollows", "machines", "hostile"].has(team) and not bool(DB.factions.get(team, {}).get("hostile", false)): ad["team"] = "hostile"
	for k in extra: ad[k] = extra[k]                         # where it looks, how far it wanders, the round it walks
	c.actors.append(ad)
	c.used[c.ti(x, y)] = 1
	return ad

static func _enemy_pool(c: Ctx) -> Array:
	## Templates sorted by level. spec.enemies first, the theme's own list for this danger otherwise.
	var ids: Array = []
	for t in c.S["enemies"]:
		if DB.actors.has(String(t)): ids.append(String(t))
		elif not c.missing.has(String(t)): c.missing.append(String(t))
	if ids.is_empty():
		var by: Dictionary = c.T.get("enemies", {})
		var d := c.danger
		while d >= 1 and not by.has(str(d)): d -= 1
		for t in by.get(str(d), []):
			if DB.actors.has(String(t)): ids.append(String(t))
	ids.sort_custom(func(a, b): return int(DB.actors[a].get("level", 1)) < int(DB.actors[b].get("level", 1)))
	return ids

static func _boss(c: Ctx) -> void:
	var boss := String(c.S["boss"])
	if boss == "": return
	if not DB.actors.has(boss):
		c.missing.append(boss)
		return
	var nd: Dictionary = c.nodes[c.exit]
	var fronts: Array = nd.get("fronts", [])
	var door: Array = fronts[0] if not fronts.is_empty() else nd["c"]
	var at := _actor_spot(c, c.exit, door, maxi(4, (int(nd["x1"]) - int(nd["x0"])) / 2 + 1), 99)
	if at.is_empty(): return
	var ad := _add_actor(c, boss, at[0], at[1], {"id": "%s_boss" % String(c.S["id"]), "face": _face(int(door[0]) - int(at[0]), int(door[1]) - int(at[1]))})
	c.gen["boss"] = {"room": c.exit, "actor": ad["id"], "x": at[0], "y": at[1], "tpl": boss}
	# a word of warning on the threshold, and something to patch up with in the room before
	var warn: Array = c.D.get("boss_warn", ["Whatever lives down here lives behind this door. If you mean to go in, this is the moment to load, to bandage and to think."])
	c.triggers.append({"id": "dg_boss_warn", "x": int(door[0]) - 1, "y": int(door[1]) - 1, "w": 3, "h": 3, "once": true,
		"do": ["say('%s', 'quest')" % _q(String(warn[c.rng.randi() % warn.size()]))]})
	if c.main.size() >= 2:
		for k in range(c.main.size() - 2, -1, -1):
			var pn: int = c.main[k]
			if c.nodes[pn]["junction"]: continue
			if c.man.has("w_medkit_box") and _sprite_ok("w_medkit_box"):
				for s in _spots(c, pn, "wall", "w_medkit_box"):
					if _put(c, {"prop": "w_medkit_box", "x": s[0], "y": s[1], "name": "First aid box", "desc": "Left by the door on purpose, by somebody who went in."}, pn): break
			break

static func _enemies(c: Ctx) -> void:
	var rng := c.rng
	var pool := _enemy_pool(c)
	if pool.is_empty(): return
	var occ := float(c.tier.get("occupancy", 0.5))
	var grp: Array = c.tier.get("group", [1, 2])
	var area_f := clampf(float(c.w * c.h) / 2304.0, 0.5, 3.0)
	if area_f > 1.0: area_f = pow(area_f, 0.45)      # a level three times as large holds about 1.6 times as many: room to breathe and to look around
	var cap := int(round(float(c.tier.get("max_enemies", 10)) * area_f))
	var maxd := 1
	for nd in c.nodes: maxd = maxi(maxd, int(nd["depth"]))
	var order: Array = []
	for i in c.nodes.size(): order.append(i)
	c.shuffle(order)
	var total := 0
	var guards := 0
	for i in order:
		if total >= cap: break
		var nd: Dictionary = c.nodes[i]
		if i == c.entry: continue
		var K := _kind(c, nd["kind"])
		var depth_f := float(nd["depth"]) / float(maxd)
		var p := occ * float(K.get("enemy", 1.0))
		if nd["junction"]: p = occ * 0.35
		if nd.get("secret", false): continue
		if int(nd["depth"]) <= 1: p *= 0.4
		if i == c.exit and String(c.S["boss"]) != "": p = 1.0
		if rng.randf() > p: continue
		var n := c.roll(grp)
		if nd["junction"]: n = 1
		if int(nd["depth"]) <= 1: n = 1
		if i == c.exit and String(c.S["boss"]) != "": n = clampi(c.danger - 1, 1, 3)
		var fronts: Array = nd.get("fronts", [])
		for k in n:
			if total >= cap: break
			# deeper rooms draw from the stronger half
			var idx := rng.randi() % pool.size()
			if pool.size() > 1:
				if rng.randf() < 0.25 + 0.5 * depth_f: idx = pool.size() / 2 + rng.randi() % (pool.size() - pool.size() / 2)
				else: idx = rng.randi() % maxi(1, (pool.size() + 1) / 2)
			var tpl := String(pool[idx])
			var extra := {}
			var at: Array = []
			if nd["junction"]:
				# a patrol: wanders the crossing and the corridors around it
				var tl: Array = []
				for y in range(int(nd["y0"]), int(nd["y1"]) + 1):
					for x in range(int(nd["x0"]), int(nd["x1"]) + 1):
						if c.used[c.ti(x, y)] == 0 and c.walkable(x, y): tl.append([x, y])
				if tl.is_empty(): continue
				at = c.pick(tl)
				extra = {"wander": 5, "role": "patrol", "patrol": _patrol_route(c, i)}
			elif k == 0 and nd["main"] and not fronts.is_empty() and guards < 1 + c.danger and rng.randf() < 0.55:
				# a guard: stands a few steps inside and watches the door
				var f: Array = fronts[rng.randi() % fronts.size()]
				at = _actor_spot(c, i, f, 2, 4)
				if at.is_empty(): continue
				tpl = String(pool[pool.size() - 1 - (rng.randi() % maxi(1, pool.size() / 3))])
				extra = {"face": _face(int(f[0]) - int(at[0]), int(f[1]) - int(at[1])), "role": "guard"}
				guards += 1
			else:
				at = _actor_spot(c, i, nd["c"], 0, 3)
				if at.is_empty(): continue
				extra = {"wander": 1 + rng.randi() % 2}
			_add_actor(c, tpl, at[0], at[1], extra)
			total += 1
	# never an empty level from danger 2 on: the deepest rooms get the missing ones
	var need := mini(cap, int(c.tier.get("min_enemies", c.danger - 1)))
	if total < need:
		var deep: Array = []
		for i in c.nodes.size():
			if i != c.entry and not c.nodes[i]["junction"] and not c.nodes[i].get("secret", false): deep.append(i)
		deep.sort_custom(func(a, b): return int(c.nodes[a]["depth"]) > int(c.nodes[b]["depth"]))
		var k := 0
		while total < need and not deep.is_empty() and k < need * 4:
			var i: int = deep[k % deep.size()]
			k += 1
			var at := _actor_spot(c, i, c.nodes[i]["c"], 0, 3)
			if at.is_empty(): continue
			_add_actor(c, String(pool[rng.randi() % pool.size()]), at[0], at[1], {"wander": 1})
			total += 1

static func _lurkers(c: Ctx) -> void:
	## Where water has stood long enough, something has moved in: the basins of the drains, and the washrooms of deep shelters
	## whose drain has come up. Own dice, and last of all, so that nothing else in a level changes by it.
	if c.danger < 2: return
	var dice: int = c.rng.state
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lurk:%s" % String(c.S["id"]))
	var left := 1 + (1 if c.danger >= 4 else 0)
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if left <= 0 or i == c.entry or nd["junction"] or nd.get("secret", false) or int(nd["depth"]) <= 1: continue
		var wet := String(_kind(c, nd["kind"]).get("pool", "")) == "water"
		if not wet and not (String(nd["kind"]) == "washroom" and c.danger >= 3): continue
		if rng.randf() > (0.6 if wet else 0.35): continue
		var at := _actor_spot(c, i, nd["c"], 0, 3)
		if at.is_empty(): continue
		_add_actor(c, "cellar_lurker", at[0], at[1], {"wander": 1})
		left -= 1
	c.rng.state = dice

static func _patrol_route(c: Ctx, node: int) -> Array:
	var out: Array = []
	var nd: Dictionary = c.nodes[node]
	out.append([int(nd["c"][0]), int(nd["c"][1])])
	for ei in nd["edges"]:
		var e: Dictionary = c.edges[ei]
		if e.get("door") != null and (int(e.get("lock", 0)) > 0 or e.get("opt", false)): continue
		var tiles: Array = e["tiles"]
		var t: Array = tiles[int(e["n_main"]) / 2]
		out.append([int(t[0]), int(t[1])])
	return out

# ---------------------------------------------------------------- dressing: litter, notes, zones
static func _dress(c: Ctx) -> void:
	var rng := c.rng
	# litter in rooms: things that fell where they fell
	var litter: Array = c.T.get("litter", [])
	if not litter.is_empty():
		for i in c.nodes.size():
			var nd: Dictionary = c.nodes[i]
			if nd["junction"]: continue
			var n := int(float(nd["tiles"]) * float(c.T.get("litter_density", 0.03)) + rng.randf())
			var tiles := _room_tiles(c, i)
			for k in n:
				var t: Vector2i = tiles[rng.randi() % tiles.size()]
				var prop := String(c.pick(litter))
				var pd := {"prop": prop, "x": t.x, "y": t.y}
				if not NON_SOLID.has(prop) and not FLAT.has(prop): continue        # only things one can step over
				_put(c, pd, i)
	# the worse the place, the more it shows what happened to the last visitors
	var grim: Array = c.tier.get("litter", [])
	if not grim.is_empty():
		for i in c.nodes.size():
			var nd: Dictionary = c.nodes[i]
			if nd["junction"] or i == c.entry or rng.randf() > 0.5: continue
			var tiles := _room_tiles(c, i)
			for k in 1 + rng.randi() % 2:
				var t: Vector2i = tiles[rng.randi() % tiles.size()]
				var prop := String(c.pick(grim))
				if NON_SOLID.has(prop) or FLAT.has(prop): _put(c, {"prop": prop, "x": t.x, "y": t.y}, i)
	# contamination (tier 3 and worse): sludge on the floor beside the ways, leaking barrels, a dose for lingering
	var p_con := float(c.tier.get("contam", 0.0)) * float(c.T.get("contam", 1.0))
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"] or i == c.entry: continue
		var K := _kind(c, nd["kind"])
		if K.has("rad"): nd["rad"] = float(K["rad"])
		if p_con <= 0.0 or rng.randf() > p_con: continue
		var tiles := _room_tiles(c, i)
		c.shuffle(tiles)
		var n := 2 + rng.randi() % 5
		var seedt := Vector2i(-1, -1)
		for t in tiles:
			if c.keep[c.ti(t.x, t.y)] == 0 and c.used[c.ti(t.x, t.y)] == 0 and c.walkable(t.x, t.y):
				seedt = t
				break
		if seedt.x < 0: continue
		var blob: Array = [seedt]
		var k := 0
		while k < blob.size() and blob.size() < n:
			var cur: Vector2i = blob[k]
			k += 1
			for o in [[1, 0], [0, 1], [-1, 0], [0, -1]]:
				var q := Vector2i(cur.x + o[0], cur.y + o[1])
				if blob.has(q) or not c.inside(q.x, q.y) or c.rid[c.ti(q.x, q.y)] != i: continue
				if c.keep[c.ti(q.x, q.y)] == 1 or c.used[c.ti(q.x, q.y)] == 1 or not c.walkable(q.x, q.y) or rng.randf() < 0.3: continue
				if blob.size() < n: blob.append(q)
		for q in blob: c.fl[c.ti(q.x, q.y)] = "toxic"
		for s in _spots(c, i, "wall", "barrel_toxic").slice(0, 6):
			if _put(c, _rule_pd(c, {}, "barrel_toxic", s[0], s[1], 0, i), i): break
		nd["rad"] = maxf(float(nd.get("rad", 0.0)), 0.5 + 0.5 * rng.randi_range(0, c.danger - 2))
		nd["contaminated"] = true

# ---------------------------------------------------------------- output
static func _emit(c: Ctx) -> Dictionary:
	var S := c.S
	var T := c.T
	# rooms of the contract: real rooms only; junctions are part of the corridors
	var rooms: Array = []
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]: continue
		nd["gi"] = rooms.size()
		var K := _kind(c, nd["kind"])
		rooms.append({"x": int(nd["x0"]), "y": int(nd["y0"]), "w": int(nd["x1"]) - int(nd["x0"]) + 1, "h": int(nd["y1"]) - int(nd["y0"]) + 1, "kind": String(nd["kind"]),
			"name": String(K.get("name", String(nd["kind"]).capitalize())), "lit": String(nd["lit"]), "zone": int(nd["zone"]), "main": bool(nd["main"]), "dead": bool(nd["dead"]),
			"cx": int(nd["c"][0]), "cy": int(nd["c"][1]), "organic": not bool(nd.get("built", false)), "rad": float(nd.get("rad", 0.0))})
	var main: Array = []
	for i in c.main:
		if int(c.nodes[i]["gi"]) >= 0: main.append(int(c.nodes[i]["gi"]))
	# dead ends that are free for decoration; rooms with a job (key or switch of the main path, locked side room, hidden
	# room) are listed in gen.reserved instead, so that nobody gates the room the way down depends on
	var reserved: Array = []
	for L in c.locks:
		if L.has("node") and String(L["kind"]) != "open" and int(c.nodes[int(L["node"])]["gi"]) >= 0 and not reserved.has(int(c.nodes[int(L["node"])]["gi"])):
			reserved.append(int(c.nodes[int(L["node"])]["gi"]))
	for i in c.nodes.size():
		if (c.nodes[i].get("vault", false) or c.nodes[i].get("secret", false)) and int(c.nodes[i]["gi"]) >= 0 and not reserved.has(int(c.nodes[i]["gi"])): reserved.append(int(c.nodes[i]["gi"]))
	var dead: Array = []
	for i in c.nodes.size():
		if c.nodes[i]["dead"] and int(c.nodes[i]["gi"]) >= 0 and not reserved.has(int(c.nodes[i]["gi"])): dead.append(int(c.nodes[i]["gi"]))
	var doors: Array = []
	for e in c.edges:
		if e.get("door") != null: doors.append([int(e["door"][0]), int(e["door"][1])])
	var locks: Array = []
	for L in c.locks:
		if String(L["kind"]) == "open": continue
		var o := {"door": L["door"], "x": L["x"], "y": L["y"], "kind": L["kind"], "main": L["main"]}
		if L.has("key"): o["key"] = L["key"]
		if L.has("holder"): o["holder"] = L["holder"]
		if L.has("node"): o["room"] = int(c.nodes[int(L["node"])]["gi"])
		locks.append(o)
	var keep: Array = []
	for i in c.keep.size():
		if c.keep[i] == 1: keep.append(i)
	var gen := c.gen
	if gen.has("boss"): gen["boss"]["room"] = int(c.nodes[c.exit]["gi"])
	gen["rooms"] = rooms
	gen["main_path"] = main
	gen["dead_ends"] = dead
	gen["reserved"] = reserved
	var n_loops := 0
	for e in c.edges:
		if not e["tree"]: n_loops += 1
	gen["loops"] = n_loops
	gen["junctions"] = c.nodes.size() - rooms.size()
	gen["doors"] = doors
	gen["locks"] = locks
	gen["entry"] = int(c.nodes[c.entry]["gi"])
	gen["exit"] = int(c.nodes[c.exit]["gi"])
	gen["keep"] = keep
	gen["theme"] = String(S["theme"])
	gen["danger"] = c.danger
	gen["level"] = int(S["level"])
	gen["levels"] = int(S["levels"])
	gen["bare"] = c.bare
	gen["secret"] = []
	for i in gen.get("secret_nodes", []): gen["secret"].append(int(c.nodes[int(i)]["gi"]))
	gen.erase("secret_nodes")
	if not c.missing.is_empty(): gen["missing_actors"] = c.missing
	# zones: one per room, so the room has a name and can greet the player once
	var says: Dictionary = {}
	for i in c.nodes.size():
		var nd: Dictionary = c.nodes[i]
		if nd["junction"]: continue
		var K := _kind(c, nd["kind"])
		var z := {"id": "r%d" % int(nd["gi"]), "x": int(nd["x0"]), "y": int(nd["y0"]), "w": int(nd["x1"]) - int(nd["x0"]) + 1, "h": int(nd["y1"]) - int(nd["y0"]) + 1,
			"name": String(K.get("name", "")), "indoor": true}
		if float(nd.get("rad", 0.0)) > 0.0: z["rad"] = float(nd["rad"])
		var lines: Array = K.get("say", [])
		if not c.bare and not lines.is_empty() and i != c.entry and not says.has(nd["kind"]) and c.rng.randf() < 0.7:
			says[nd["kind"]] = true
			z["enter"] = ["say('%s', 'dim')" % _q(String(c.pick(lines)))]
			z["once"] = true
		c.zones.append(z)
	# floor and wall rows
	var letters := "abcdefghijklmnopqrstuvwxyz"
	var floors: Array = BASE_FLOORS.duplicate()
	for i in c.fl.size():
		if c.fl[i] != "" and not floors.has(c.fl[i]): floors.append(c.fl[i])
	var floor_key := {}
	var code := {}
	for i in mini(floors.size(), 26):
		floor_key[letters[i]] = floors[i]
		code[floors[i]] = letters[i]
	var wall_key := {}
	var wcode := {}
	for i in WALLS.size():
		wall_key[WALL_CH[i]] = WALLS[i]
		wcode[WALLS[i]] = WALL_CH[i]
	var rows: Array = []
	var wrows: Array = []
	for y in c.h:
		var s := ""
		var ws := ""
		for x in c.w:
			var i := c.ti(x, y)
			s += String(code.get(c.fl[i], " ")) if c.fl[i] != "" else " "
			ws += String(wcode.get(c.wl[i], "C")) if c.wl[i] != "" else "."
		rows.append(s)
		wrows.append(ws)
	var amb: Array = T.get("ambient", [0.24, 0.26, 0.3])
	var dark := int(T.get("dark", 13)) + int(c.tier.get("dark_add", 0))
	var first: Array = []
	var enter: Array = T.get("enter", [])
	if not enter.is_empty(): first.append("say('%s', 'quest')" % _q(String(enter[c.rng.randi() % enter.size()])))
	var nd0: Dictionary = c.nodes[c.entry]
	var sp: Array = c.spawns["from_up"]
	var def := {"id": String(S["id"]), "name": String(S["name"]), "w": c.w, "h": c.h, "outdoor": false, "cutaway": "all", "ambient": amb.duplicate(), "dark": dark,
		"music": String(T.get("music", "dungeon_bunker")), "amb": String(T.get("amb", "bunker_hum")), "region": String(S["region"]), "weather": ["clear"],
		"spawn_face": _face(int(nd0["c"][0]) - int(sp[0]), int(nd0["c"][1]) - int(sp[1])), "generated": true, "seed": int(S["seed"]), "theme": String(S["theme"]),
		"danger": c.danger, "level": int(S["level"]), "levels": int(S["levels"]), "tier": String(c.tier.get("name", "")),
		"floor_key": floor_key, "floor": rows, "wall_key": wall_key, "walls": wrows, "zones": c.zones, "props": c.props, "actors": c.actors, "exits": [],
		"spawns": c.spawns, "triggers": c.triggers, "gen": gen}
	if not first.is_empty(): def["first_enter"] = first
	return def

static func _q(text: String) -> String:
	## Text inside a single-quoted script string.
	return text.replace("\\", "").replace("'", "`").replace("\n", " ")

# ---------------------------------------------------------------- public: checks and helpers for decorators
static func blocked_grid(def: Dictionary, open_doors := true) -> PackedByteArray:
	## One byte per tile (index y*w+x): 1 = nobody can stand there. Doors count as open unless open_doors is false
	## (then every door with a lock or a key is shut). Props marked "secret" (removable blockers) count as open.
	var w := int(def.get("w", 0))
	var h := int(def.get("h", 0))
	var b := PackedByteArray()
	b.resize(w * h)
	var fk: Dictionary = def.get("floor_key", {})
	var wk: Dictionary = def.get("wall_key", {})
	var rows: Array = def.get("floor", [])
	var wrows: Array = def.get("walls", [])
	for y in h:
		var row: String = rows[y] if y < rows.size() else ""
		var wrow: String = wrows[y] if y < wrows.size() else ""
		for x in w:
			var ft := String(fk.get(row[x] if x < row.length() else " ", ""))
			if ft == "" or ft == "water" or ft == "toxic_deep": b[y * w + x] = 1
			elif x < wrow.length() and wk.has(wrow[x]): b[y * w + x] = 1
	for pd in def.get("props", []):
		var x := int(pd.get("x", 0))
		var y := int(pd.get("y", 0))
		if x < 0 or y < 0 or x >= w or y >= h: continue
		if pd.has("door"):
			var d: Dictionary = pd["door"]
			var locked := (int(d.get("lock", 0)) > 0 or String(d.get("key", "")) != "") and not bool(d.get("unlocked", false))
			b[y * w + x] = 1 if (locked and not open_doors) else 0
			continue
		if not _pd_solid(pd) or not pd.has("prop"): continue
		if bool(pd.get("secret", false)) and open_doors: continue
		var sz := _prop_size(String(pd["prop"]), int(pd.get("r", 0)))
		for dy in sz.y:
			for dx in sz.x:
				if x + dx < w and y + dy < h: b[(y + dy) * w + x + dx] = 1
	return b

static func room_at(def: Dictionary, x: int, y: int) -> int:
	var rooms: Array = def.get("gen", {}).get("rooms", [])
	for i in rooms.size():
		var r: Dictionary = rooms[i]
		if x >= int(r["x"]) and y >= int(r["y"]) and x < int(r["x"]) + int(r["w"]) and y < int(r["y"]) + int(r["h"]): return i
	return -1

static func free_spots(def: Dictionary, room: int, for_solid := true) -> Array:
	## Tiles [x, y] of a room where a 1x1 prop or an actor can be put: floor, nothing on it, and (for solid things) not on
	## the ways that must stay open. Putting ONE solid prop on such a tile cannot cut the room off; after several, call validate().
	var out: Array = []
	var gen: Dictionary = def.get("gen", {})
	var rooms: Array = gen.get("rooms", [])
	if room < 0 or room >= rooms.size(): return out
	var w := int(def["w"])
	var h := int(def["h"])
	var b := blocked_grid(def)
	var taken := {}
	for pd in def.get("props", []):
		var sz := _prop_size(String(pd.get("prop", "")), int(pd.get("r", 0))) if pd.has("prop") else Vector2i(1, 1)
		for dy in sz.y:
			for dx in sz.x: taken[(int(pd["y"]) + dy) * w + int(pd["x"]) + dx] = true
	for ad in def.get("actors", []): taken[int(ad["y"]) * w + int(ad["x"])] = true
	for sn in def.get("spawns", {}): taken[int(def["spawns"][sn][1]) * w + int(def["spawns"][sn][0])] = true
	var keep := {}
	if for_solid:
		for i in gen.get("keep", []): keep[int(i)] = true
	var r: Dictionary = rooms[room]
	for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
		for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
			if x < 0 or y < 0 or x >= w or y >= h: continue
			var i := y * w + x
			if b[i] == 1 or taken.has(i) or keep.has(i): continue
			# a solid thing must not be the only link between its free neighbours: walking once around the tile, the free
			# neighbours have to form one unbroken arc (then every way across the tile can go around it instead)
			if for_solid:
				var o := y & 1
				var ring := [Vector2i(x + 1, y), Vector2i(x + o, y + 1), Vector2i(x - 1 + o, y + 1), Vector2i(x - 1, y), Vector2i(x - 1 + o, y - 1), Vector2i(x + o, y - 1)]
				var fr: Array = []
				for nb in ring: fr.append(nb.x >= 0 and nb.y >= 0 and nb.x < w and nb.y < h and b[nb.y * w + nb.x] == 0)
				var changes := 0
				var free_n := 0
				for k in 6:
					if fr[k]: free_n += 1
					if fr[k] != fr[(k + 1) % 6]: changes += 1
				if free_n == 0 or changes > 2: continue
			out.append([x, y])
	return out

static func validate(def: Dictionary, strict := true) -> Dictionary:
	## Proves that a level works. Always: format, props on legal tiles, every spawn, room, actor, interactive prop and
	## stairs reachable from "from_up" with all doors open, no walled-in floor. strict: also that the way from "from_up" to
	## "from_down" (and to the boss) needs no skill at all: every lock on it opens with a key or a switch found before it.
	## Returns {"ok", "errors": [..], "rooms", "doors", "locks", "optional_rooms", "actors", "containers", "lights", "floor_tiles"}.
	var errs: Array = []
	var out := {"ok": false, "errors": errs, "rooms": 0, "doors": 0, "locks": 0, "optional_rooms": 0, "actors": 0, "containers": 0, "lights": 0, "floor_tiles": 0}
	for k in ["id", "name", "w", "h", "outdoor", "floor", "floor_key", "walls", "wall_key", "props", "actors", "spawns", "zones", "triggers", "exits", "gen"]:
		if not def.has(k): errs.append("missing key " + k)
	if not errs.is_empty(): return out
	var w := int(def["w"])
	var h := int(def["h"])
	var rows: Array = def["floor"]
	var wrows: Array = def["walls"]
	if rows.size() != h or wrows.size() != h:
		errs.append("row count")
		return out
	for y in h:
		if String(rows[y]).length() != w or String(wrows[y]).length() != w:
			errs.append("row %d length" % y)
			return out
	var man: Dictionary = DB.manifests["props"]
	var gen: Dictionary = def["gen"]
	var spawns: Dictionary = def["spawns"]
	for sn in ["default", "from_up", "from_down"]:
		if not spawns.has(sn): errs.append("spawn %s missing" % sn)
	if not errs.is_empty(): return out
	# static grid without props
	var base := PackedByteArray()
	base.resize(w * h)
	var fk: Dictionary = def["floor_key"]
	var wk: Dictionary = def["wall_key"]
	var floor_n := 0
	for y in h:
		for x in w:
			var ft := String(fk.get(String(rows[y])[x], ""))
			var wc: String = String(wrows[y])[x]
			if wc != "." and not wk.has(wc): errs.append("wall char %s" % wc)
			if ft == "" or ft == "water" or ft == "toxic_deep" or wk.has(wc): base[y * w + x] = 1
			else: floor_n += 1
			if ft != "" and wk.has(wc): errs.append("wall on floor at %d,%d" % [x, y])
	out["floor_tiles"] = floor_n
	# props
	var ids := {}
	var solid_at := {}
	var doors := {}
	for pd in def["props"]:
		var pid := String(pd.get("id", ""))
		if pid == "" or ids.has(pid): errs.append("prop id missing or double: '%s'" % pid)
		ids[pid] = true
		var x := int(pd.get("x", -1))
		var y := int(pd.get("y", -1))
		if x < 0 or y < 0 or x >= w or y >= h:
			errs.append("prop %s outside the map" % pid)
			continue
		if pd.has("light") and pd["light"] != null: out["lights"] = int(out["lights"]) + 1
		if pd.has("door"):
			doors[y * w + x] = pd
			if base[y * w + x] == 1: errs.append("door %s on a wall or void tile" % pid)
			var ns := (y > 0 and base[(y - 1) * w + x] == 1) and (y < h - 1 and base[(y + 1) * w + x] == 1)
			var we := (x > 0 and base[y * w + x - 1] == 1) and (x < w - 1 and base[y * w + x + 1] == 1)
			if not ns and not we: errs.append("door %s at %d,%d has no wall on both sides" % [pid, x, y])
			continue
		if not pd.has("prop"): continue
		var prop := String(pd["prop"])
		if not man.has(prop):
			errs.append("prop not in manifest: %s" % prop)
			continue
		if pd.has("container") and pd["container"] != null:
			out["containers"] = int(out["containers"]) + 1
			var cd: Dictionary = pd["container"]
			if cd.has("loot") and not DB.loot.has(String(cd["loot"])): errs.append("loot table missing: %s" % String(cd["loot"]))
			for it in cd.get("items", []):
				if not DB.items.has(String(it[0])): errs.append("item missing: %s" % String(it[0]))
		elif DB.props.get(prop, {}).has("container") and not pd.has("container"): out["containers"] = int(out["containers"]) + 1
		var solid := _pd_solid(pd)
		var sz := _prop_size(prop, int(pd.get("r", 0)))
		for dy in sz.y:
			for dx in sz.x:
				var tx := x + dx
				var ty := y + dy
				if tx >= w or ty >= h:
					errs.append("prop %s (%s) sticks out of the map" % [pid, prop])
					continue
				var i := ty * w + tx
				if solid:
					if base[i] == 1: errs.append("solid prop %s (%s) on a wall, void or water tile %d,%d" % [pid, prop, tx, ty])
					if solid_at.has(i): errs.append("solid props overlap at %d,%d (%s, %s)" % [tx, ty, prop, solid_at[i]])
					solid_at[i] = prop
	out["doors"] = doors.size()
	# reachability with every door open
	var open := blocked_grid(def, true)
	var su: Array = spawns["from_up"]
	var start := int(su[1]) * w + int(su[0])
	if start < 0 or start >= w * h or open[start] == 1:
		errs.append("spawn from_up is blocked")
		return out
	var seen := _flood(w, h, open, [start])
	var cut := 0
	for i in w * h:
		if open[i] == 0 and seen[i] == 0: cut += 1
	if cut > 0: errs.append("%d floor tiles cannot be reached" % cut)
	for sn in spawns:
		var sp: Array = spawns[sn]
		var si := int(sp[1]) * w + int(sp[0])
		if si < 0 or si >= w * h or seen[si] == 0: errs.append("spawn %s unreachable" % sn)
		elif doors.has(si): errs.append("spawn %s stands in a door" % sn)
	var rooms: Array = gen.get("rooms", [])
	out["rooms"] = rooms.size()
	for ri in rooms.size():
		var r: Dictionary = rooms[ri]
		var hit := false
		for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
			for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
				if x >= 0 and y >= 0 and x < w and y < h and seen[y * w + x] == 1: hit = true
		if not hit: errs.append("room %d (%s) unreachable" % [ri, String(r.get("kind", ""))])
	var a_ids := {}
	var a_at := {}
	for ad in def["actors"]:
		var aid := String(ad.get("id", ""))
		if aid == "" or a_ids.has(aid): errs.append("actor id missing or double: '%s'" % aid)
		a_ids[aid] = true
		if not DB.actors.has(String(ad.get("tpl", ""))): errs.append("actor template missing: %s" % String(ad.get("tpl", "")))
		var ai := int(ad.get("y", -1)) * w + int(ad.get("x", -1))
		if ai < 0 or ai >= w * h or seen[ai] == 0: errs.append("actor %s stands on an unreachable tile" % aid)
		elif a_at.has(ai): errs.append("two actors on one tile (%s)" % aid)
		a_at[ai] = true
	out["actors"] = (def["actors"] as Array).size()
	for pd in def["props"]:
		if not _pd_interactive(pd) or pd.has("door"): continue
		if not _touches(pd, seen, w, h): errs.append("interactive prop %s (%s) cannot be reached" % [String(pd.get("id", "")), String(pd.get("prop", ""))])
	for mk in gen.get("main_path", []):
		if int(mk) < 0 or int(mk) >= rooms.size(): errs.append("main_path index %s" % str(mk))
	for mk in gen.get("dead_ends", []):
		if int(mk) < 0 or int(mk) >= rooms.size(): errs.append("dead_ends index %s" % str(mk))
	for dt in gen.get("doors", []):
		if not doors.has(int(dt[1]) * w + int(dt[0])): errs.append("gen.doors lists %s but no door stands there" % str(dt))
	# the way down without any skill
	var nlock := 0
	for di in doors:
		var d: Dictionary = doors[di]["door"]
		if int(d.get("lock", 0)) > 0 or String(d.get("key", "")) != "": nlock += 1
	out["locks"] = nlock
	if strict:
		var shut := blocked_grid(def, false)
		for pd in def["props"]:
			if bool(pd.get("secret", false)) and pd.has("prop") and _pd_solid(pd):
				var sz := _prop_size(String(pd["prop"]), int(pd.get("r", 0)))
				for dy in sz.y:
					for dx in sz.x: shut[(int(pd["y"]) + dy) * w + int(pd["x"]) + dx] = 1
		var reach := _flood(w, h, shut, [start])
		var changed := true
		var guard := 0
		while changed and guard < 40:
			changed = false
			guard += 1
			for di in doors:
				if shut[di] == 0: continue
				var dp: Dictionary = doors[di]
				var d: Dictionary = dp["door"]
				var key := String(d.get("key", ""))
				var can := false
				for pd in def["props"]:
					if pd.has("door") or not _touches(pd, reach, w, h): continue
					if key != "" and pd.has("container") and pd["container"] != null:
						var cd: Dictionary = pd["container"]
						if int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != "": continue
						for it in cd.get("items", []):
							if String(it[0]) == key: can = true
					if pd.has("use"):
						var us = pd["use"]
						for u in (us if us is Array else [us]):
							if String(u).find("unlock('%s')" % String(dp.get("id", ""))) >= 0: can = true
				if not can:
					for tr in def["triggers"]:
						var inside_reach := false
						for y in range(int(tr["y"]), int(tr["y"]) + int(tr.get("h", 1))):
							for x in range(int(tr["x"]), int(tr["x"]) + int(tr.get("w", 1))):
								if x >= 0 and y >= 0 and x < w and y < h and reach[y * w + x] == 1: inside_reach = true
						if not inside_reach: continue
						for u in tr.get("do", []):
							if String(u).find("unlock('%s')" % String(dp.get("id", ""))) >= 0: can = true
				if can:
					shut[di] = 0
					changed = true
			if changed: reach = _flood(w, h, shut, [start])
		var sd: Array = spawns["from_down"]
		if reach[int(sd[1]) * w + int(sd[0])] == 0: errs.append("from_down cannot be reached without picking a lock")
		if gen.has("boss"):
			var bi := int(gen["boss"]["y"]) * w + int(gen["boss"]["x"])
			if reach[bi] == 0: errs.append("the boss cannot be reached without picking a lock")
		for pd in def["props"]:
			if pd.has("to") and not _touches(pd, reach, w, h): errs.append("stairs %s cannot be reached without picking a lock" % String(pd.get("id", "")))
		var opt := 0
		for r in rooms:
			var hit := false
			for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
				for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
					if x >= 0 and y >= 0 and x < w and y < h and reach[y * w + x] == 1: hit = true
			if not hit: opt += 1
		out["optional_rooms"] = opt
		# every main lock must really be a gate: with that door shut the way down is cut
		for L in gen.get("locks", []):
			if not bool(L.get("main", false)): continue
			var g := blocked_grid(def, true)
			g[int(L["y"]) * w + int(L["x"])] = 1
			var s2 := _flood(w, h, g, [start])
			if s2[int(sd[1]) * w + int(sd[0])] == 1: errs.append("lock %s can be walked around" % String(L["door"]))
	out["ok"] = errs.is_empty()
	return out

static func _touches(pd: Dictionary, seen: PackedByteArray, w: int, h: int) -> bool:
	## A reachable tile on or beside the prop (hex neighbours, as MapView measures the reach of a hand).
	var sz := _prop_size(String(pd.get("prop", "")), int(pd.get("r", 0))) if pd.has("prop") else Vector2i(1, 1)
	for dy in sz.y:
		for dx in sz.x:
			var x := int(pd["x"]) + dx
			var y := int(pd["y"]) + dy
			if x < 0 or y < 0 or x >= w or y >= h: continue
			if seen[y * w + x] == 1: return true
			for nb in neighbors(x, y):
				if nb.x >= 0 and nb.y >= 0 and nb.x < w and nb.y < h and seen[nb.y * w + nb.x] == 1: return true
	return false
