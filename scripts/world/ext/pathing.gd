extends Node
## A14 Movement and pathfinding. Map extension "pathing": reach it with G.mapview.ext["pathing"].
##
## data/floors.json, one entry per floor id: {name, move, ap, noise, soil, road?, step?, walk?}
##   move   time one hex takes compared with firm ground (1.0). Real time speed is divided by it, A* weighs by it.
##   ap     action points one hex costs in combat on top of Rules.move_cost(c) - 1. Roads cost 0.75: the saved quarter
##          is kept as credit for the rest of the turn, so every fourth road hex is free.
##   noise  how loud a step is (dirt 0.8, carpet 0.3, steel grating 1.8). See noise_radius().
##   soil   plants grow here. road: paved way. step: footstep sound (dirt, concrete, metal, wood). walk false: never walkable.
## An id that is missing from the file gets defaults guessed from its name (floor_def).
##
## What lives here (MapView, Actor and Combat only carry one-line hooks marked "# A14"):
##   find_path()      one A* search for all target hexes, terrain weights, exits are avoided unless they are the target,
##                    friends who make way are passable, doors the player holds the key for are passable,
##                    and when only other actors close the way the path leads up to the first of them.
##   step_ap / path_ap / afford / charge / to_pay / reach_hexes   combat movement costs by terrain.
##   can_swap / before_step   the party swaps places with companions, bystanders and the unconscious; keyed doors open.
##   pace()           real time speed by floor and gait. G (or Caps Lock) toggles run and walk, Shift uses the other gait
##                    for one click-walk, or while it is held on a walk with the keys (ext/freemove.gd).
##   click()          walk to a person, a body or a thing and use it when there; tries again when the way was blocked.
##   detect()         sight and hearing of hostiles: noise by floor and gait, a detection meter per enemy,
##                    "?" and "!" over their heads, HIDDEN / CAUTION / DANGER over the sneaking player.
##   cam_target()     camera target with a little look-ahead; the wheel zooms smoothly; arrow keys scroll.
##   unstick()        once a second: nobody stands inside something solid, two on one hex or outside the occupancy table.
## Mod flag introduced here: "sure_footed" (slow ground costs and slows that character like firm ground).

const RUN_SPEED := 4.6
const WALK_K := 0.6                    # walking pace compared with running
const SWAP_W := 5.0                    # A* weight of a hex held by somebody who would make way (walk round when that is short)
const QUEUE_W := 12.0                  # weight of a hex held by somebody who will not
const FIRE_W := 9.0                    # weight of burning ground (ext/fire.gd): walked round, unless that is far longer
const EXIT_W := 6.0                    # exit tiles are only crossed on purpose
const GAIT_NOISE := {"run": 6.0, "walk": 3.2, "sneak": 1.6}      # hexes a step carries on a floor of noise 1.0
const TICK := 0.3                      # seconds between two detect() calls for one actor (MapView._explore_ai)
const SEE_RATE := 2.4
const HEAR_RATE := 1.2
const SUSPICIOUS := 0.4
const LEAD := 56.0                     # camera look-ahead in pixels
const ZOOM_MIN := 0.6
const ZOOM_MAX := 1.8

static var _floors: Dictionary = {}
static var _floors_ok := false
static var _guess: Dictionary = {}

var map: MapView
var goal := {}                         # what the player is walking to: {kind, actor | prop, rng, cb, tries, plan}
var swaps := 0                         # how often somebody made way on this map (tests)
var unstuck := 0                       # how often unstick() had to repair something (tests)
var last_search_ms := 0.0

var _n := 0
var _ap := PackedFloat32Array()        # per tile: AP for one hex
var _mv := PackedFloat32Array()        # per tile: time factor
var _noise := PackedFloat32Array()
var _wt := PackedFloat32Array()        # per tile: A* weight (>= 1)
var _bhash := 0
var _thash := 0                       # map.floor_type as it was when the tile costs were last worked out
var _nprops := -1
var _doors: Array = []                 # runtime props that are doors
var _at_target := false
var _now := 0.0
var _heavy := false                     # the player carries too much
var _flip := false                     # this move uses the other gait (Shift+click)
var _hold := false                     # left button held after a ground click: keep following the cursor
var _hold_t := 0.0
var _hold_hex := Vector2i(-1, -1)
var _det := {}                         # Actor -> {m, src, heard, shown, inv_t, away}
var _displaced := {}                   # Actor -> time when it walks back to its post
var _noise_at := Vector2i.ZERO
var _noise_r := 0.0
var _noise_t := -99.0
var _lead := Vector2.ZERO
var _zoom_goal := 1.0
var _zooming := false
var _zoom_seen := 1.0
var _tick_t := 0.0
var _reach_key: Array = []
var _reach_val := {}
var _pv_key: Array = []
var _pv := {}
var _pv_state: Array = []
var _ov: Node2D

# ---------------------------------------------------------------- floor data
static func floors() -> Dictionary:
	if not _floors_ok:
		_floors_ok = true
		var d = DB.read_json("res://data/floors.json", {})
		_floors = d if d is Dictionary else {}
	return _floors

static func floor_def(ft: String) -> Dictionary:
	var f := floors()
	if f.has(ft): return f[ft]
	if _guess.has(ft): return _guess[ft]
	var d := {"name": ft.replace("_", " ").capitalize(), "move": 1.0, "ap": 1.0, "noise": 0.8, "soil": false, "step": "dirt"}
	if ft == "": d = {"name": "Nothing", "move": 1.0, "ap": 1.0, "noise": 0.8, "soil": false, "step": "dirt", "walk": false}
	for k in ["grass", "meadow", "moss", "forest", "soil", "dirt", "earth", "field", "farm", "heath", "leaf", "garden", "reed"]:
		if ft.contains(k): d["soil"] = true
	for k in ["concrete", "tile", "stone", "rock", "brick", "marble", "glass", "salt"]:
		if ft.contains(k): d["step"] = "concrete"; d["noise"] = 1.0
	for k in ["wood", "plank", "carpet", "parquet"]:
		if ft.contains(k): d["step"] = "wood"; d["noise"] = 0.3 if ft.contains("carpet") else 1.3
	for k in ["metal", "steel", "grate", "iron"]:
		if ft.contains(k): d["step"] = "metal"; d["noise"] = 1.6
	for k in ["asphalt", "road", "cobble", "pave"]:
		if ft.contains(k): d["move"] = 0.9; d["ap"] = 0.75; d["road"] = true; d["step"] = "concrete"; d["noise"] = 1.0
	for k in ["mud", "swamp", "bog", "marsh", "snow", "rubble", "debris", "sludge", "toxic", "shallow"]:
		if ft.contains(k): d["move"] = 1.7; d["ap"] = 2.0; d["noise"] = 1.2; d.erase("road")
	for k in ["deep", "lava", "void", "chasm"]:
		if ft.contains(k): d["walk"] = false
	_guess[ft] = d
	return d

func step_sound(ft: String) -> String:
	return String(floor_def(ft).get("step", "dirt"))

func floor_at(hx: Vector2i) -> Dictionary:
	return floor_def(String(map.floor_type[map.ti(hx)])) if map.inside(hx) else floor_def("")

# ---------------------------------------------------------------- setup
func attach(m) -> void:
	map = m
	_n = m.w * m.h
	_ap.resize(_n); _mv.resize(_n); _noise.resize(_n); _wt.resize(_n)
	_wt.fill(1.0)
	_calc_tiles(true)
	_thash = hash(m.floor_type)
	# markers are drawn on a layer of their own that moves with the camera: night and weather tint do not darken them
	var layer := CanvasLayer.new()
	layer.layer = 1
	layer.follow_viewport_enabled = true
	m.add_child(layer)
	_ov = _Ov.new()
	_ov.px = self
	layer.add_child(_ov)
	if m.player != null:
		m.player.step_done.connect(_on_player_step)
		m.player.arrived.connect(_on_player_arrived)
	if m.combat != null:
		m.combat.turn_started.connect(_on_turn)
		m.combat.ended.connect(_on_combat_end)
	if m.cam != null:
		_zoom_goal = m.cam.zoom.x
		_zoom_seen = m.cam.zoom.x

func _calc_tiles(first: bool) -> void:
	## Costs of every tile from the floor under it. Runs again when the map changes: a drained basin is no longer water.
	var m := map
	var min_mv := 1.0
	for id in floors(): min_mv = minf(min_mv, maxf(0.3, float(floors()[id].get("move", 1.0))))
	var ex := {}
	for e in m.def.get("exits", []):
		for y in range(int(e["y"]), int(e["y"]) + int(e.get("h", 1))):
			for x in range(int(e["x"]), int(e["x"]) + int(e.get("w", 1))):
				if m.inside(Vector2i(x, y)): ex[y * m.w + x] = true
	var ast: AStar2D = m._astar
	var cache := {}
	for i in _n:
		var ft := String(m.floor_type[i])
		if not cache.has(ft): cache[ft] = floor_def(ft)
		var fd: Dictionary = cache[ft]
		_ap[i] = maxf(0.25, float(fd.get("ap", 1.0)))
		_mv[i] = clampf(float(fd.get("move", 1.0)), 0.3, 4.0)
		_noise[i] = float(fd.get("noise", 0.8))
		var wt := maxf(1.0, _mv[i] / min_mv)
		if ex.has(i): wt *= EXIT_W
		if wt != _wt[i]:
			_wt[i] = wt
			if ast.has_point(i): ast.set_point_weight_scale(i, wt)
		if first and not fd.get("walk", true) and ft != "" and m.blocked[i] == 0: m.set_blocked(Vector2i(i % m.w, i / m.w), true)
	_pv_key = []

func _sync() -> void:
	## Keeps A* in step with map.blocked (props and hazards added while the map runs) and knows the doors.
	var hsh := hash(map.blocked)
	if hsh != _bhash:
		var fh := hash(map.floor_type)      # the costs hang on the floor alone: a wide map is not worked out again for every crate
		if fh != _thash:
			_thash = fh
			_calc_tiles(false)
		_bhash = hsh
		var ast: AStar2D = map._astar
		for i in _n:
			var b := map.blocked[i] == 1
			if ast.is_point_disabled(i) != b: ast.set_point_disabled(i, b)
	if map.props.size() != _nprops:
		_nprops = map.props.size()
		_doors = []
		for pid in map.props:
			if map.props[pid]["def"].has("door"): _doors.append(map.props[pid])

func _door_at(hx: Vector2i):
	var p = map.prop_tile.get(hx)
	return p if p != null and p["def"].has("door") else null

func _key_opens(p: Dictionary) -> bool:
	## A closed, locked door that the player can open with a key from the pack.
	var d: Dictionary = p["def"]["door"]
	if d.get("open", false) or d.get("unlocked", false): return false
	var key := String(d.get("key", ""))
	if key == "" or not G.has_item(key): return false
	return not d.has("req") or bool(G.eval(d["req"]))

# ---------------------------------------------------------------- A*
func find_path(from: Vector2i, to: Vector2i, a = null, near := 0, partial := false) -> Array:
	## Path of hexes without the start. near > 0: stop within that distance of `to`; a blocked or occupied `to` means
	## "next to it". partial: when there is no way, go to the reachable hex closest to `to` (ground clicks of the player).
	return _route(from, to, a, near, partial, [])

func _route(from: Vector2i, to: Vector2i, a, near: int, partial: bool, goals: Array) -> Array:
	## goals: when not empty, the hexes any of which ends the way (`to` is then only the place they lie around).
	var m := map
	if m == null or not m.inside(to) or not m.inside(from): return []
	var t0 := Time.get_ticks_usec()
	_sync()
	var ast: AStar2D = m._astar
	var w: int = m.w
	var fi := from.y * w + from.x
	var blockers := PackedInt32Array()
	var heavy := PackedInt32Array()
	for o in m.actors:
		if o == a or o.dead or (o.hex == to and goals.is_empty()) or not m.inside(o.hex): continue
		var oi: int = o.hex.y * w + o.hex.x
		if oi == fi or ast.is_point_disabled(oi): continue
		if a != null and can_swap(a, o):
			ast.set_point_weight_scale(oi, _wt[oi] * SWAP_W); heavy.append(oi)
		else:
			ast.set_point_disabled(oi, true); blockers.append(oi)
	var fx = m.ext.get("fire")
	if fx != null and a != null and not Rules.has_flag(a.c, "mechanical"):
		for t in fx.burning_ground():
			var bi: int = t.y * w + t.x
			if bi == fi or ast.is_point_disabled(bi): continue
			ast.set_point_weight_scale(bi, _wt[bi] * FIRE_W); heavy.append(bi)
	var keyed := PackedInt32Array()
	if a != null and a == m.player:
		for p in _doors:
			var di: int = int(p["def"]["y"]) * w + int(p["def"]["x"])
			if di >= 0 and di < _n and ast.is_point_disabled(di) and not blockers.has(di) and _key_opens(p):
				ast.set_point_disabled(di, false); keyed.append(di)
	var from_off := ast.is_point_disabled(fi)
	if from_off: ast.set_point_disabled(fi, false)
	_at_target = false
	var ids := _search(fi, from, to, a, near, partial, goals)
	if ids.is_empty() and not _at_target and blockers.size() > 0:
		# only other people close the way: walk up to the first of them instead of standing around
		for i in blockers:
			ast.set_point_disabled(i, false)
			ast.set_point_weight_scale(i, _wt[i] * QUEUE_W)
		ids = _search(fi, from, to, a, near, false, goals)
		for k in ids.size():
			if k > 0 and blockers.has(int(ids[k])):
				ids.resize(k)
				break
		for i in blockers: ast.set_point_weight_scale(i, _wt[i])
	else:
		for i in blockers: ast.set_point_disabled(i, false)
	for i in heavy: ast.set_point_weight_scale(i, _wt[i])
	for i in keyed: ast.set_point_disabled(i, true)
	if from_off: ast.set_point_disabled(fi, true)
	var out: Array = []
	for k in range(1, ids.size()): out.append(Vector2i(int(ids[k]) % w, int(ids[k]) / w))
	last_search_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return out

func _search(fi: int, from: Vector2i, to: Vector2i, a, near: int, partial: bool, goals: Array) -> PackedInt64Array:
	var m := map
	var ast: AStar2D = m._astar
	var w: int = m.w
	var tid := to.y * w + to.x
	var cands := PackedInt32Array()
	var gpos := MapView.hex_center(to)
	var gw := 1.0
	if goals.size() > 0:
		gpos = Vector2.ZERO
		gw = 0.0
		for g in goals:
			gpos += MapView.hex_center(g) / float(goals.size())
			if not m.inside(g): continue
			var gi: int = g.y * w + g.x
			if ast.is_point_disabled(gi): continue
			var og = m.occ.get(g)
			if og != null and og != a: continue
			if g == from:
				_at_target = true
				return PackedInt64Array()
			cands.append(gi)
	else:
		var occ_to = m.occ.get(to)
		if near <= 0 and not ast.is_point_disabled(tid) and (occ_to == null or occ_to == a):
			return ast.get_id_path(fi, tid, partial)
		var ring: Array = [to]
		var seen := {to: true}
		for d in maxi(near, 1):
			var nxt: Array = []
			for r in ring:
				for nb in MapView.neighbors(r):
					if seen.has(nb): continue
					seen[nb] = true
					nxt.append(nb)
					if not m.inside(nb): continue
					var ni: int = nb.y * w + nb.x
					if ast.is_point_disabled(ni): continue
					var o = m.occ.get(nb)
					if o != null and o != a: continue
					if nb == from:
						_at_target = true
						return PackedInt64Array()
					cands.append(ni)
			ring = nxt
	if cands.is_empty():
		return ast.get_id_path(fi, tid, true) if partial else PackedInt64Array()
	if cands.size() == 1: return ast.get_id_path(fi, cands[0], false)
	# one search for all candidates: a temporary goal point that every candidate leads to
	var gid := _n
	ast.add_point(gid, gpos, gw)
	for c in cands: ast.connect_points(c, gid, false)
	var ids := ast.get_id_path(fi, gid, false)
	ast.remove_point(gid)
	if ids.size() > 0: ids.resize(ids.size() - 1)
	if ids.is_empty() and partial: ids = ast.get_id_path(fi, tid, true)
	return ids

func touches(hx: Vector2i, p: Dictionary) -> bool:
	## Can somebody who stands on `hx` use the prop? On it (when it is not solid), on a hex next to one of its tiles,
	## or on a tile that touches it corner to corner (maps are drawn in tiles) unless a wall corner lies between.
	var m := map
	for t in p["tiles"]:
		if t == hx: return not p["def"].has("door")
		if MapView.hex_dist(hx, t) <= 1: return true
		var d: Vector2i = t - hx
		if absi(d.x) == 1 and absi(d.y) == 1 and not p["def"].has("door"):
			if not (m.is_opaque(Vector2i(hx.x + d.x, hx.y)) and m.is_opaque(Vector2i(hx.x, hx.y + d.y))): return true
	return false

func path_to_prop(p: Dictionary, a = null) -> Array:
	## Way to the nearest hex from which the prop can be used (see touches). Empty: no way, or already there.
	var m := map
	if a == null: a = m.player
	var w: int = m.w
	var tiles: Array = p["tiles"]
	if tiles.is_empty(): return find_path(a.hex, Vector2i(int(p["def"]["x"]), int(p["def"]["y"])), a, 1)
	var cands := {}
	for t in tiles:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var nb := Vector2i(t.x + dx, t.y + dy)
				if cands.has(nb) or not m.inside(nb) or m.blocked[nb.y * w + nb.x] == 1: continue
				if touches(nb, p): cands[nb] = true
	if cands.is_empty() or cands.has(a.hex): return []
	var path := _route(a.hex, tiles[0], a, 0, false, cands.keys())
	for i in path.size():                  # the first hex that touches the prop is enough
		if cands.has(path[i]):
			path = path.slice(0, i + 1)
			break
	return path

# ---------------------------------------------------------------- swap places, doors on the way, pace
func can_swap(a, o) -> bool:
	## May `a` walk onto the hex of `o` (o then steps onto the hex a came from)?
	if a == null or o == null or o == a or o.dead or o == map.player or o.hostile_now: return false
	if a.c.get("team", "") != "player": return false                 # only the party pushes past people
	if o.c.get("boss", false) or o.c.get("static", false) or o.c.get("immobile", false) or o.def.get("fixed", false): return false
	var party_o: bool = o.c.get("team", "") == "player"
	if a == map.player:
		if map.in_combat: return party_o or o.c.get("unconscious", false)
		return true                                                   # companions, bystanders, the unconscious
	# a companion on the move: bystanders make way, other party members never (no ping-pong)
	return not party_o and not map.in_combat and not o.c.get("unconscious", false)

func before_step(a, nb: Vector2i) -> void:
	## Called by Actor._next_step before it checks the next hex of its path.
	var m := map
	if m == null or not m.inside(nb): return
	var o = m.occ.get(nb)
	if o != null and o != a:
		if is_instance_valid(o) and can_swap(a, o) and not m.is_blocked(nb): _swap(a, o, nb)
		return
	if a == m.player and m.is_blocked(nb):
		var p = _door_at(nb)
		if p != null and _key_opens(p): m._use_door(p)

func _swap(a, o, nb: Vector2i) -> void:
	var m := map
	var old: Vector2i = a.hex
	m.occ.erase(nb)
	if m.occ.get(old) == a: m.occ.erase(old)
	o.hex = old
	m.occ[old] = o
	if o.c.get("unconscious", false): o.position = MapView.hex_pos(old)      # dragged aside, stays down
	elif o.has_method("shift_to"): o.shift_to(old)
	else: o.position = MapView.hex_pos(old)
	swaps += 1
	if o.c.get("team", "") != "player" and int(o.def.get("wander", 0)) == 0 and not o.c.get("unconscious", false):
		_displaced[o] = _now + 2.5

func pace(a, nb: Vector2i) -> float:
	## Speed factor of the step onto `nb`: floor, and for the player outside combat the gait and the load. What weighs tons
	## has a "pace" of its own in its actor data (boss_mother, boss_choir): it never breaks into a run.
	var m := map
	var k := 1.0
	if m != null and m.inside(nb) and not a.has_meta("swims"):
		k = 1.0 / _mv[nb.y * m.w + nb.x]
		if k < 1.0 and Rules.has_flag(a.c, "sure_footed"): k = 1.0
	var own := float(DB.actors.get(String(a.c.get("tpl", "")), {}).get("pace", 1.0))
	if m != null and m.in_combat: return clampf(k, 0.5, 1.2) * own
	if m != null and a == m.player: k *= _load()
	if a == m.player and not a.sneaking and walking(): k *= WALK_K
	return clampf(k, 0.35, 1.3) * own

func _load() -> float:
	## Too much in the pack slows the player down (Rules.load_pace); said once when it begins and once when it is over.
	var k := Rules.load_pace(G.player)
	if (k < 1.0) != _heavy:
		_heavy = k < 1.0
		G.say("You are carrying more than you can. Every step is slow until you put something down." if _heavy else "The load is bearable again.", "bad" if _heavy else "")
	return k

func walking() -> bool:
	return bool(G.player.get("walk", false)) != _flip

func gait() -> String:
	if map.player != null and map.player.sneaking: return "sneak"
	return "walk" if walking() else "run"

func toggle_gait() -> void:
	G.player["walk"] = not bool(G.player.get("walk", false))
	_flip = false
	G.say("You slow to a walk. Quieter, and easier on the ground." if G.player["walk"] else "You pick up the pace.")
	G.changed.emit()

# ---------------------------------------------------------------- combat movement costs
func _tile_ap(i: int, base: int, sure: bool) -> float:
	var f := _ap[i]
	if sure and f > 1.0: f = 1.0
	return maxf(0.25, float(base - 1) + f)

func step_ap(a, hx: Vector2i) -> float:
	if not map.inside(hx): return float(Rules.move_cost(a.c))
	return _tile_ap(hx.y * map.w + hx.x, Rules.move_cost(a.c), Rules.has_flag(a.c, "sure_footed"))

func path_ap(a, path: Array, n := -1) -> float:
	var base := Rules.move_cost(a.c)
	var sure := Rules.has_flag(a.c, "sure_footed")
	var s := 0.0
	var cnt := path.size() if n < 0 else mini(n, path.size())
	for i in cnt:
		var hx: Vector2i = path[i]
		s += _tile_ap(hx.y * map.w + hx.x, base, sure) if map.inside(hx) else float(base)
	return s

func credit(a) -> float:
	## Part of an action point already paid for this turn and not walked yet (roads).
	return float(a.get_meta("mv_credit", 0.0)) if map.in_combat else 0.0

func afford(a, path: Array) -> int:
	## How many hexes of the path the actor's action points pay for.
	var base := Rules.move_cost(a.c)
	var sure := Rules.has_flag(a.c, "sure_footed")
	var left := float(a.c.get("ap", 0)) + credit(a) + 0.001
	var cnt := 0
	for hx in path:
		left -= _tile_ap(hx.y * map.w + hx.x, base, sure) if map.inside(hx) else float(base)
		if left < 0.0: break
		cnt += 1
	return cnt

func to_pay(a, path: Array, n := -1) -> int:
	return maxi(0, ceili(path_ap(a, path, n) - credit(a) - 0.001))

func charge(a, path: Array, walked: int) -> void:
	## Takes the action points for the first `walked` hexes of the path.
	if walked <= 0: return
	var need := path_ap(a, path, walked) - credit(a)
	var pay := maxi(0, ceili(need - 0.001))
	a.c["ap"] = maxi(0, int(a.c.get("ap", 0)) - pay)
	a.set_meta("mv_credit", maxf(0.0, float(pay) - need))

func reach_hexes(a, ap: int) -> Dictionary:
	## hex -> action points to pay, for every hex the actor can walk to with `ap` points.
	var m := map
	_sync()
	var cr := credit(a)
	var key := [a.get_instance_id(), a.hex, ap, cr, hash(m.occ.keys()), _bhash, Rules.move_cost(a.c)]
	if key == _reach_key: return _reach_val
	var base := int(key[6])
	var sure := Rules.has_flag(a.c, "sure_footed")
	var budget := float(ap) + cr + 0.001
	var best := {a.hex: 0.0}
	var q: Array = [a.hex]
	var qi := 0
	var w: int = m.w
	while qi < q.size():
		var cur: Vector2i = q[qi]
		qi += 1
		var cc: float = best[cur]
		for nb in MapView.neighbors(cur):
			if not m.inside(nb): continue
			var ni: int = nb.y * w + nb.x
			if m.blocked[ni] == 1 or m.occ.has(nb): continue
			var nc := cc + _tile_ap(ni, base, sure)
			if nc > budget: continue
			if best.has(nb) and float(best[nb]) <= nc: continue
			best[nb] = nc
			q.append(nb)
	var out := {}
	for hx in best: out[hx] = maxi(0, ceili(float(best[hx]) - cr - 0.001))
	_reach_key = key
	_reach_val = out
	return out

func preview() -> Dictionary:
	## The combat path under the cursor: {path, costs [per hex], ok (hexes paid for), pay (AP for those), total (AP for all)}.
	var m := map
	var path: Array = m._path_preview
	if path.is_empty() or not m.in_combat: return {}
	var p := m.player
	var key := [hash(path), int(G.player.get("ap", 0)), credit(p), p.hex]
	if key == _pv_key: return _pv
	var costs: Array = []
	for hx in path: costs.append(step_ap(p, hx))
	var okn := afford(p, path)
	_pv = {"path": path, "costs": costs, "ok": okn, "pay": to_pay(p, path, okn), "total": to_pay(p, path)}
	_pv_key = key
	return _pv

func hover_info() -> Dictionary:
	## Text for the HUD line when the cursor is on plain ground.
	var m := map
	if m == null or m.player == null or not m.inside(m.hover_hex) or m.is_blocked(m.hover_hex): return {}
	var fd := floor_at(m.hover_hex)
	if m.in_combat:
		if not m.combat.player_turn or m.combat.busy: return {}
		var pv := preview()
		if pv.is_empty(): return {}
		var t := "MOVE  %d AP" % int(pv["pay"])
		if int(pv["ok"]) < (pv["path"] as Array).size(): t = "MOVE  %d AP of %d  (too far)" % [int(pv["pay"]), int(pv["total"])]
		if float(fd.get("ap", 1.0)) >= 2.0: t += "   %s: slow" % fd.get("name", "")
		elif fd.get("road", false): t += "   %s: fast" % fd.get("name", "")
		return {"name": t, "kind": "move"}
	if m.player.sneaking:
		var nz := float(fd.get("noise", 0.8))
		return {"name": "%s: %s" % [fd.get("name", "Ground"), "quiet" if nz <= 0.6 else ("loud" if nz >= 1.3 else "some noise")], "kind": "floor"}
	return {}

func _on_turn(actor) -> void:
	if is_instance_valid(actor) and actor.has_meta("mv_credit"): actor.remove_meta("mv_credit")

func _on_combat_end() -> void:
	for a in map.actors:
		if is_instance_valid(a) and a.has_meta("mv_credit"): a.remove_meta("mv_credit")
	_det.clear()

# ---------------------------------------------------------------- walking to things
func click() -> bool:
	## Left click outside combat (MapView._click). False: not handled here (an attack).
	var m := map
	if m == null or m.player == null or m.in_combat: return false
	_flip = Input.is_key_pressed(KEY_SHIFT)
	_hold = false
	if m.hover_actor != null:
		var a = m.hover_actor
		if a.dead: go_actor(a, 1, func(): m._loot_actor(a))
		elif a.hostile_now or m.attack_mode or a.c.get("prey", false): return false
		else: go_actor(a, 2, func(): m.talk(a))
		return true
	if m.hover_prop != null:
		go_prop(m.hover_prop)
		return true
	if m.inside(m.hover_hex):
		go_hex(m.hover_hex)
		_hold = true
		_hold_t = 0.0
		_hold_hex = m.hover_hex
		return true
	return false

func go_hex(hx: Vector2i, mark := true) -> bool:
	## Walk to a hex, or as near to it as there is a way.
	var m := map
	goal = {}
	m._pending = Callable()
	var path := find_path(m.player.hex, hx, m.player, 0, true)
	m.player.speed = RUN_SPEED
	m.player.walk(path)
	if mark and m.is_inside_tree(): m._click_marker(path[-1] if path.size() > 0 else (hx if not m.is_blocked(hx) else m.player.hex))
	return path.size() > 0

func go_actor(a, rng: int, cb: Callable) -> void:
	goal = {"kind": "actor", "actor": a, "rng": rng, "cb": cb, "tries": 0, "plan": []}
	map._pending = Callable()
	_advance()

func go_prop(p: Dictionary, cb := Callable()) -> void:
	if not cb.is_valid(): cb = func(): map.interact(p)
	goal = {"kind": "prop", "prop": p, "rng": 1, "cb": cb, "tries": 0, "plan": []}
	map._pending = Callable()
	_advance()

func _goal_in_reach() -> bool:
	var m := map
	var p := m.player
	if goal.get("kind", "") == "actor":
		var a = goal["actor"]
		if not is_instance_valid(a): return false
		var d := MapView.hex_dist(p.hex, a.hex)
		return d <= int(goal["rng"]) and (d <= 1 or m.los(p.hex, a.hex))
	return touches(p.hex, goal["prop"])

func _goal_hex() -> Vector2i:
	if goal.get("kind", "") == "actor": return goal["actor"].hex
	var pr: Dictionary = goal["prop"]
	var best := Vector2i(int(pr["def"]["x"]), int(pr["def"]["y"]))
	var bd := 9999
	for t in pr["tiles"]:
		var d := MapView.hex_dist(map.player.hex, t)
		if d < bd:
			bd = d
			best = t
	return best

func _advance() -> void:
	## One step of "walk there, then use it": use it when in reach, else (re)plan the way.
	var m := map
	if goal.is_empty(): return
	var p := m.player
	if p == null or p.dead or m.in_combat:
		goal = {}
		return
	if goal["kind"] == "actor" and not is_instance_valid(goal["actor"]):
		goal = {}
		return
	if goal["kind"] == "prop" and not m.props.has(goal["prop"]["id"]):
		goal = {}
		return
	if _goal_in_reach():
		var cb: Callable = goal["cb"]
		var th := _goal_hex()
		goal = {}
		p.stop()
		if th != p.hex: p.face_hex(th)
		if cb.is_valid(): cb.call()
		return
	goal["tries"] = int(goal["tries"]) + 1
	var path: Array = []
	if int(goal["tries"]) <= 5:
		path = find_path(p.hex, goal["actor"].hex, p, int(goal["rng"])) if goal["kind"] == "actor" else path_to_prop(goal["prop"], p)
		# A38 fix: two hexes from somebody but with a wall in between, the search above answers "already there" (empty)
		# and the click ended in "You cannot reach that." Walk next to them instead.
		if path.is_empty() and goal["kind"] == "actor" and int(goal["rng"]) > 1 and MapView.hex_dist(p.hex, goal["actor"].hex) > 1:
			path = find_path(p.hex, goal["actor"].hex, p, 1)
	if path.is_empty():
		goal = {}
		G.say("You cannot reach that.")
		return
	goal["plan"] = path.duplicate()
	p.speed = RUN_SPEED
	p.walk(path)

func _on_player_arrived() -> void:
	if goal.is_empty() or map == null: return
	var p := map.player
	if map.paused or map.in_combat or p.moving or p.path.size() > 0:
		if map.paused or map.in_combat: goal = {}
		return
	if _goal_in_reach():
		_advance()
		return
	var plan: Array = goal.get("plan", [])
	var at := plan.find(p.hex)
	if at >= 0 and at < plan.size() - 1 and map.can_step(p, plan[at + 1]):
		goal = {}                      # stopped on purpose (a trigger, a script): do not walk on
		return
	_advance()                         # blocked on the way, or the target moved: plan again

func _on_player_step() -> void:
	var m := map
	if m == null or m.player == null: return
	_noise_at = m.player.hex
	_noise_r = noise_radius(m.player.hex)
	_noise_t = _now

# ---------------------------------------------------------------- noise and detection
func noise_radius(hx: Vector2i, g := "") -> float:
	## How many hexes a step on this hex carries with the given gait ("run", "walk", "sneak"; default: the current one).
	if g == "": g = gait()
	var k := float(GAIT_NOISE.get(g, 6.0))
	if g == "sneak": k *= clampf(1.0 - Rules.skill(G.player, "stealth") / 200.0, 0.4, 1.0)
	var nz := _noise[hx.y * map.w + hx.x] if map.inside(hx) and _n > 0 else 0.8
	return nz * k * (map.ext["sky"].noise_k(hx) if map.ext.has("sky") else 1.0)      # rain and wind swallow a step

func arc(a, hx: Vector2i) -> float:
	## How well `a` looks at the hex: 1 in front, 0.45 to the side, 0.12 behind its back.
	var d := MapView.hex_center(hx) - MapView.hex_center(a.hex)
	if d.length() < 0.01: return 1.0
	var diff := absf(angle_difference(float(a.facing) * PI / 4.0, atan2(d.y, d.x)))
	if diff <= deg_to_rad(68.0): return 1.0
	if diff <= deg_to_rad(113.0): return 0.45
	return 0.12

func meter(a) -> float:
	return float(_det[a]["m"]) if _det.has(a) else 0.0

func detection_state() -> String:
	## "hidden", "caution" (somebody is getting suspicious) or "danger" (about to be found).
	var worst := 0.0
	for a in _det:
		if is_instance_valid(a) and not a.dead and a.hostile_now: worst = maxf(worst, float(_det[a]["m"]))
	return "danger" if worst >= 0.7 else ("caution" if worst >= 0.08 else "hidden")

func detect(a, party: Array) -> bool:
	## Called for every waking hostile about three times a second. True: it found the party and the fight has begun.
	var m := map
	var p := m.player
	var rng := float(Rules.sight(a.c)) * m.sight_k(a)
	var st: Dictionary = _det.get(a, {})
	if st.is_empty():
		st = {"m": 0.0, "src": a.hex, "shown": false, "inv_t": 0.0, "away": false}
		_det[a] = st
	var sneaking: bool = p.sneaking
	var gain := 0.0
	var sees := false
	var turn := false                      # what is seen from the side or heard makes it turn its head, a shape behind its back does not
	var sk := clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.15, 1.0)
	var lightk := 1.3 if m.lamp_shines() else clampf(1.0 - float(m.darkness()) / 45.0, 0.4, 1.0)      # a burning flashlight gives the sneaker away
	for ph in party:
		var d := MapView.hex_dist(a.hex, ph)
		if d > int(rng) or not m.los(a.hex, ph): continue
		if not sneaking:
			return _alert(a)                                   # plain sight
		var ak := arc(a, ph)
		if d <= 1 and ak >= 0.45: return _alert(a)             # walked into them
		sees = true
		var e := (1.0 - float(d) / (rng + 1.0)) * ak * lightk * sk
		if ph == p.hex and not p.moving: e *= 0.6
		if e * SEE_RATE > gain:
			gain = e * SEE_RATE
			st["src"] = ph
			turn = ak >= 0.45
	# hearing: the last step of the player
	var heard := false
	if _now - _noise_t < 0.7 and _noise_r > 0.0:
		var hd := MapView.hex_dist(a.hex, _noise_at)
		var hr := _noise_r if m.los(a.hex, _noise_at) else _noise_r * 0.6
		if float(hd) <= hr:
			heard = true
			turn = true
			var hg := (1.0 - float(hd) / (hr + 1.0)) * HEAR_RATE
			if not sees: st["src"] = _noise_at
			# what is only heard makes suspicious, it does not give the position away unless it is very close
			if sees or hd <= 1 or float(st["m"]) < 0.85: gain += hg
	if gain > 0.0: st["m"] = minf(1.0, float(st["m"]) + gain * TICK)
	else: st["m"] = maxf(0.0, float(st["m"]) - 0.12 * TICK)
	var mv := float(st["m"])
	if mv >= 1.0 and (sees or MapView.hex_dist(a.hex, p.hex) <= 1): return _alert(a)
	if mv >= SUSPICIOUS:
		if not st["shown"]:
			st["shown"] = true
			a.float_text("?", Color("ffd24a"))
		if turn and not a.moving and st["src"] != a.hex: a.face_hex(st["src"])
		# go and look when the noise keeps coming and nothing is to be seen
		if heard and not sees and mv >= 0.7 and not a.moving and _now >= float(st["inv_t"]) and not a.c.get("immobile", false) and not a.c.get("static", false):
			var path := find_path(a.hex, st["src"], a, 1)
			if path.size() > 0 and path.size() <= 14:
				a.speed = 2.6
				a.walk(path.slice(0, 9))
				st["inv_t"] = _now + 3.5
				st["away"] = true
	elif mv < 0.05:
		st["shown"] = false
		if st["away"]:
			st["away"] = false
			if a.hex != a.home: _displaced[a] = _now + 1.0
	return false

func _alert(a) -> bool:
	a.aware = true
	_det.erase(a)
	if map.player.sneaking: a.float_text("!", Color("ff5a48"))
	map.combat.start(a)
	return map.in_combat

# ---------------------------------------------------------------- camera
func cam_target(dt: float) -> Vector2:
	## Where the camera wants to be: the player, a little ahead on the way, or between the player and whoever acts in a fight.
	var m := map
	var p := m.player
	var want := Vector2.ZERO
	if p.moving and p.path.size() > 0 and not m.in_combat:
		var ahead: Vector2i = p.path[mini(p.path.size() - 1, 3)]
		want = (MapView.hex_pos(ahead) - p.position).limit_length(LEAD)
	elif not m.in_combat and m.ext.has("freemove"):
		want = m.ext["freemove"].lead()            # walking with the keys, aiming
	_lead = _lead.lerp(want, clampf(dt * 2.5, 0.0, 1.0))
	var base := p.position + Vector2(0, -40)
	if m.in_combat:
		var cur = m.combat.current
		if cur != null and is_instance_valid(cur) and cur != p and not cur.dead and cur.visible and (cur.moving or m.combat.busy):
			var off: Vector2 = cur.position - p.position
			var view := get_viewport().get_visible_rect().size / m.cam.zoom if is_inside_tree() else Vector2(1600, 900)
			# keep the one who acts in view: go as far towards it as needed, never further than half way
			var need := maxf(absf(off.x) / (view.x * 0.42), absf(off.y) / (view.y * 0.36))
			if need > 1.0: return base + off * clampf(1.0 - 1.0 / need, 0.0, 0.5)
		return base
	return base + _lead

func zoom_by(f: float) -> void:
	var from := _zoom_goal if _zooming else _zoom_seen
	_zoom_goal = clampf(from * f, ZOOM_MIN, ZOOM_MAX)
	_zooming = true

func _unhandled_input(ev: InputEvent) -> void:
	if map == null or map.paused or map.player == null: return
	if ev is InputEventKey:
		if ev.pressed and not ev.echo and (ev.keycode == KEY_G or ev.keycode == KEY_CAPSLOCK) and not ev.ctrl_pressed and not ev.alt_pressed: toggle_gait()
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed: _hold = false
		elif ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			zoom_by(1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1)
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	var m := map
	if m == null or m.player == null or m.cam == null: return
	# smooth zoom
	if _zooming:
		var z := lerpf(m.cam.zoom.x, _zoom_goal, clampf(dt * 12.0, 0.0, 1.0))
		if absf(z - _zoom_goal) < 0.004:
			z = _zoom_goal
			_zooming = false
		m.cam.zoom = Vector2(z, z)
	_zoom_seen = m.cam.zoom.x
	if m.paused and not m.in_combat: return
	_now += dt
	if not m.paused:
		# arrow keys scroll the view (Home or a click brings it back)
		var pan := Vector2(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)), float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP)))
		if pan != Vector2.ZERO:
			m.cam_free = true
			m.cam.position += pan * 900.0 * dt / m.cam.zoom.x
		# button held after a ground click: keep walking towards the cursor
		if _hold and not m.in_combat:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): _hold = false
			else:
				_hold_t += dt
				if _hold_t >= 0.3:
					_hold_t = 0.0
					var hx := MapView.hex_at(MapView.s2w(m.mouse_world()))
					if hx != _hold_hex and m.inside(hx):
						_hold_hex = hx
						go_hex(hx, false)
	# the combat path under the cursor follows the player's position and action points
	if m.in_combat and m.combat.player_turn and not m.combat.busy:
		var stt := [m.player.hex, int(G.player.get("ap", 0))]
		if stt != _pv_state:
			_pv_state = stt
			if m.hover_actor == null and m.hover_prop == null and m.inside(m.hover_hex) and not m.is_blocked(m.hover_hex):
				m._path_preview = find_path(m.player.hex, m.hover_hex, m.player)
			else: m._path_preview = []
	_tick_t += dt
	if _tick_t >= 1.0:
		_tick_t = 0.0
		unstuck += unstick()
		_send_home()

func _send_home() -> void:
	## People who made way or went to look for a noise walk back to their post.
	var m := map
	if m.in_combat or m.paused: return
	for a in _displaced.keys():
		if not is_instance_valid(a) or a.dead or a.c.get("team", "") == "player" or a.c.get("unconscious", false):
			_displaced.erase(a)
			continue
		if a.hex == a.home:
			_displaced.erase(a)
			continue
		if _now < float(_displaced[a]) or a.moving: continue
		if _det.has(a) and float(_det[a]["m"]) >= SUSPICIOUS: continue
		if m.occ.has(a.home):
			_displaced[a] = _now + 1.5
			continue
		var path := find_path(a.hex, a.home, a)
		if path.is_empty() or path[-1] != a.home: _displaced[a] = _now + 3.0
		else:
			a.speed = 2.2
			a.walk(path)
			_displaced[a] = _now + 2.0

func unstick() -> int:
	## Repairs what must never be: stale occupancy, an actor inside something solid, two on one hex. Returns the repairs.
	var m := map
	var fixed := 0
	for hx in m.occ.keys():
		var o = m.occ[hx]
		if o == null or not is_instance_valid(o) or o.is_queued_for_deletion() or o.dead or o.hex != hx:
			m.occ.erase(hx)
			fixed += 1
	for a in m.actors:
		if not is_instance_valid(a) or a.dead or a.moving or a.is_queued_for_deletion(): continue
		if a.has_meta("swims") or a.c["statuses"].has("held"): continue      # in the water on purpose (ext/croc.gd)
		var o = m.occ.get(a.hex)
		var bad: bool = not m.inside(a.hex)
		if not bad and m.blocked[m.ti(a.hex)] == 1 and _door_at(a.hex) == null: bad = true
		if not bad and o != null and o != a: bad = true
		if bad:
			var h: Vector2i = m.free_hex_near(Vector2i(clampi(a.hex.x, 0, m.w - 1), clampi(a.hex.y, 0, m.h - 1)), 1)
			if h != a.hex and not m.is_blocked(h) and not m.occ.has(h):
				a.teleport(h)
				fixed += 1
		elif o == null:
			m.occ[a.hex] = a
			fixed += 1
	return fixed

# ---------------------------------------------------------------- drawing
class _Ov extends Node2D:
	var px

	func _process(_dt: float) -> void:
		queue_redraw()

	func poly(hx: Vector2i, shrink := 0.94) -> PackedVector2Array:
		var c := MapView.hex_center(hx)
		var pts := PackedVector2Array()
		for o in [Vector2(0, -0.6667), Vector2(0.5, -0.3333), Vector2(0.5, 0.3333), Vector2(0, 0.6667), Vector2(-0.5, 0.3333), Vector2(-0.5, -0.3333)]:
			pts.append(MapView.w2s(c.x + o.x * shrink, c.y + o.y * shrink))
		return pts

	func text(pos: Vector2, s: String, col: Color, size := 18) -> void:
		var f: Font = UI.f_condb
		if f == null: return
		var wd := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var at := pos - Vector2(wd * 0.5, 0)
		draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85))
		draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

	func _draw() -> void:
		if px == null or px.map == null: return
		var m: MapView = px.map
		var p := m.player
		if p == null: return
		if m.in_combat:
			if m.combat.player_turn and not m.combat.busy:
				var pv: Dictionary = px.preview()
				if not pv.is_empty():
					var path: Array = pv["path"]
					var okn := int(pv["ok"])
					var base := float(Rules.move_cost(G.player))
					for i in path.size():
						var good := i < okn
						draw_colored_polygon(poly(path[i], 0.7), Color(0.4, 1.0, 0.5, 0.32) if good else Color(1.0, 0.3, 0.2, 0.26))
						if float(pv["costs"][i]) > base + 0.5:             # slow ground
							var o := poly(path[i], 0.7)
							o.append(o[0])
							draw_polyline(o, Color(1.0, 0.72, 0.28, 0.85), 1.6, true)
					if okn > 0:
						text(MapView.hex_pos(path[okn - 1]) + Vector2(0, -14), "%d AP" % int(pv["pay"]), Color(0.55, 1.0, 0.65), 20)
					if okn < path.size():
						text(MapView.hex_pos(path[-1]) + Vector2(0, -14), "%d AP" % int(pv["total"]), Color(1.0, 0.45, 0.35), 20)
		elif not m.paused:
			# the way the player is walking
			var route: Array = p.path
			if route.size() > 1:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
				for i in route.size() - 1:
					var c := MapView.hex_pos(route[i])
					draw_circle(Vector2(c.x, c.y * 2.0), 3.0, Color(0.4, 1.0, 0.55, 0.3))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if m.in_combat: return
		# what the enemies have noticed
		for a in px._det:
			if not is_instance_valid(a) or a.dead or not a.visible: continue
			var mv := float(px._det[a]["m"])
			if mv < 0.03: continue
			var hp: Vector2 = a.head_pos() + Vector2(0, -16)
			var col := Color(1.0, 0.82, 0.3).lerp(Color(1.0, 0.3, 0.22), clampf((mv - 0.4) / 0.6, 0.0, 1.0))
			draw_arc(hp, 9.0, 0.0, TAU, 20, Color(0, 0, 0, 0.6), 5.0, true)
			draw_arc(hp, 9.0, -PI * 0.5, -PI * 0.5 + TAU * mv, 20, col, 3.0, true)
			if mv >= px.SUSPICIOUS: text(hp + Vector2(0, -14), "?", col, 22)
		if p.sneaking:
			var stt: String = px.detection_state()
			var colp: Color = UI.GREEN if stt == "hidden" else (UI.AMBER if stt == "caution" else UI.RED)
			text(p.head_pos() + Vector2(0, -22), stt.to_upper(), Color(colp, 0.9), 15)
			# how far the last step carried
			var age: float = px._now - px._noise_t
			if age < 0.8 and px._noise_r > 0.3:
				var c := MapView.hex_pos(px._noise_at)
				draw_set_transform(Vector2(c.x, c.y), 0.0, Vector2(1.0, 0.5))
				draw_arc(Vector2.ZERO, px._noise_r * 67.9 * minf(1.0, 0.35 + age * 1.6), 0.0, TAU, 48, Color(1.0, 0.85, 0.5, 0.28 * (1.0 - age / 0.8)), 1.5, true)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
