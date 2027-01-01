extends RefCounted
## Furnish: furniture in a generated place stands where somebody would use it (the rules chair_lost, bench_lost, front_blocked and
## desk_bare of tools/placement.py, which looks at the result).
##   const Furnish = preload("res://scripts/systems/furnish.gd")
##   Furnish.tidy(def, still_ok)         # still_ok: is every way still open? The move that closes one is found by halving, and taken back
## In this order:
##   1. Nothing stands directly in front of a cupboard, a desk or a console ("_fronts" in data/facing.json): what blocks it steps aside to a wall,
##      or the cupboard turns, or it moves to another wall of the room. Rubble that is still in the way goes.
##   2. A chair stands at a table or a desk of its room, or with its back to a wall. A bench in a house the same.
##   3. A desk has a chair.
## Nothing here is random: the same place comes out the same way every time.
const Facing = preload("res://scripts/systems/facing.gd")
const Placement = preload("res://scripts/systems/placement.gd")
const D4: Array[Vector2i] = [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 0)]
const HEAVY := ["counter", "bed", "bunk", "stairs", "ladder", "elevator", "door", "blast_door", "hatch", "t_stall", "market_stall", "generator", "w_generator", "pipe_", "reactor", "pillar", "column"]      # stays where it was built
const RUBBLE := ["rubble_pile", "w_crate_broken", "scrap_pile", "rubble"]

static func _heavy(n: String) -> bool:
	for p in HEAVY:
		if n.begins_with(p): return true
	return false

static func _sort(g) -> Callable:
	return func(x: int, y: int) -> int:
		var best := 0
		for q in g.at(x, y):
			if bool(q["dead"]) or (q["pd"] as Dictionary).has("lift"): continue
			if Facing.is_seat(String(q["n"])): best = -1 if best == 0 else best
			else: best = maxi(best, Facing.kind(String(q["n"])))
		return best

static func drawn(g, e: Dictionary) -> String:
	## The picture the map will show for this piece (MapView._prop_sprite_name).
	var pd: Dictionary = e["pd"]
	var b := Facing.base(String(e["n"]))
	if b == "": return String(e["pic"])
	var wall := func(x: int, y: int) -> bool: return g.wall(x, y)
	var to := String(pd.get("face", ""))
	if to == "" and Facing.is_desk(b):
		var sort := _sort(g)
		to = Facing.desk(int(e["x"]), int(e["y"]), Vector2i(int(e["w"]), int(e["h"])), func(x: int, y: int) -> bool: return sort.call(x, y) == -1)
	return Facing.pick(b, int(pd.get("r", 0)) if String(pd["prop"]) == b else 1, int(e["x"]), int(e["y"]), g.man, wall, to)

static func _row(x: int, y: int, w: int, h: int, d: Vector2i) -> Array:
	## The tiles along side d of a footprint.
	var out: Array = []
	if d.x != 0:
		for j in h: out.append(Vector2i(x + w if d.x > 0 else x - 1, y + j))
	else:
		for i in w: out.append(Vector2i(x + i, y + h if d.y > 0 else y - 1))
	return out

static func front(g, e: Dictionary) -> Array:
	## The tiles one stands on to use a cupboard. [] when its picture has no front.
	var code := Facing.code_of(drawn(g, e))
	if not Facing.DIRS.has(code): return []
	return _row(int(e["x"]), int(e["y"]), int(e["w"]), int(e["h"]), Facing.DIRS[code])

static func _stops(g, t: Vector2i, me: Dictionary):
	## What stands on this tile so that nobody can step there.
	for q in g.at(t.x, t.y):
		if q == me or bool(q["dead"]) or not bool(q["solid"]) or float(q["hgt"]) <= 0.25: continue
		if Facing.is_seat(String(q["n"])) or (q["pd"] as Dictionary).has("door") or (q["pd"] as Dictionary).has("lift"): continue
		return q
	return null

static func _around(g, at: Vector2i, r: int) -> Array:
	## The floor of the same room, nearest first: walls and doors end it.
	var seen := {at: 0}
	var out: Array = [at]
	var i := 0
	while i < out.size():
		var t: Vector2i = out[i]
		i += 1
		if int(seen[t]) >= r: continue
		for d in D4:
			var n := t + d
			if seen.has(n) or g.wall(n.x, n.y) or g.doors.has(n) or g.floor_at(n.x, n.y) == "": continue
			seen[n] = int(seen[t]) + 1
			out.append(n)
	return out

static func _alone(g, e: Dictionary) -> bool:
	## Nothing stands on top of it (a lantern on a table would stay behind in the air).
	for t in g.tiles(e):
		for q in g.at(t.x, t.y):
			if q != e and not bool((q["pd"] as Dictionary).get("flat", false)): return false
	return true

static func _people(def: Dictionary) -> Dictionary:
	## Where somebody stands by day or goes at night, and where one comes in.
	var out := {}
	for a in def.get("actors", []):
		if a.has("x"): out[Vector2i(int(a["x"]), int(a["y"]))] = true
		if a.get("night") is Array and (a["night"] as Array).size() >= 2: out[Vector2i(int(a["night"][0]), int(a["night"][1]))] = true
	for k in def.get("spawns", {}):
		var t = def["spawns"][k]
		if t is Array and t.size() >= 2: out[Vector2i(int(t[0]), int(t[1]))] = true
	return out

static func _fronts(g, people := {}) -> Dictionary:
	var out := people.duplicate()
	for e in g.es:
		if not bool(e["dead"]) and Facing.has_open_front(String(e["n"])):
			for t in front(g, e): out[t] = true
	return out

static func _walls_at(g, x: int, y: int, w: int, h: int, d: Vector2i) -> bool:
	for t in _row(x, y, w, h, d):
		if not g.wall(t.x, t.y): return false
	return true

static func _shift(g, e: Dictionary, t: Vector2i, log: Array) -> void:
	var pd: Dictionary = e["pd"]
	log.append([e, Vector2i(int(e["x"]), int(e["y"])), pd.get("face", null), t, null, int(pd.get("r", 0))])
	Placement._move(g, e, t.x, t.y)

static func _undo(g, rec: Array) -> void:
	var e: Dictionary = rec[0]
	Placement._move(g, e, rec[1].x, rec[1].y)
	if rec[2] == null: (e["pd"] as Dictionary).erase("face")
	else: (e["pd"] as Dictionary)["face"] = rec[2]
	_turn(e["pd"], int(rec[5]))

static func _turn(pd: Dictionary, r: int) -> void:
	if r == 1: pd["r"] = 1
	else: pd.erase("r")

static func _face(e: Dictionary, i: int) -> void:
	## Turned to picture i of its four; r says the same, for whoever only looks at that.
	var pd: Dictionary = e["pd"]
	var b := Facing.base(String(e["n"]))
	pd["face"] = String(Facing.data()[b][i])
	if String(pd["prop"]) == b: _turn(pd, i % 2)

static func _redo(g, rec: Array, done: Array) -> void:
	var e: Dictionary = rec[0]
	Placement._move(g, e, rec[3].x, rec[3].y)
	if rec[4] != null: _face(e, int(rec[4]))
	done.append(rec)

static func _plain(pd: Dictionary) -> bool:
	## Nothing hangs on this piece: no text, no task, no lock, only an ordinary name and ordinary contents.
	for k in ["desc", "text", "use", "to", "dialogue", "if", "items", "lint", "door", "req", "once"]:
		if pd.has(k): return false
	var c = pd.get("container")
	if c is Dictionary and (c.has("items") or c.has("lock") or c.has("key")): return false
	var id := String(pd.get("id", "p0"))
	for p in ["p", "g", "ol"]:
		if id.begins_with(p) and id.trim_prefix(p).is_valid_int(): return true
	return false

static func _clash(g, x: int, y: int, e: Dictionary, keep: Dictionary) -> bool:
	for j in int(e["h"]):
		for i in int(e["w"]):
			if keep.has(Vector2i(x + i, y + j)): return true
	return false

static func _aside(g, e: Dictionary, keep: Dictionary, log: Array) -> bool:
	## Something without a front steps to the nearest wall, or else beside some other piece, out of everybody's way.
	var w := int(e["w"])
	var h := int(e["h"])
	for loose in [false, true]:
		for t in _around(g, Vector2i(int(e["x"]), int(e["y"])), 8):
			if not g.open_at(t.x, t.y, w, h, e) or g.near_door(t.x, t.y, w, h) or _clash(g, t.x, t.y, e, keep): continue
			var held := false
			for d in D4:
				if g.wall(t.x + d.x, t.y + d.y) or (loose and _stops(g, t + d, e) != null): held = true
			if not held: continue
			_shift(g, e, t, log)
			return true
	return false

static func _to_wall(g, e: Dictionary, keep: Dictionary, log: Array) -> bool:
	## A cupboard goes to another wall of its room, where its front is free.
	if not _alone(g, e): return false
	var w := int(e["w"])
	var h := int(e["h"])
	var b := Facing.base(String(e["n"]))
	if b == "": return _aside(g, e, keep, log)
	var codes: Array = Facing.data()[b]
	for t in _around(g, Vector2i(int(e["x"]), int(e["y"])), 10):
		if not g.open_at(t.x, t.y, w, h, e) or g.near_door(t.x, t.y, w, h) or _clash(g, t.x, t.y, e, keep): continue
		for i in mini(4, codes.size()):
			if not Facing.DIRS.has(String(codes[i])) or not g.man.has(b + Facing.SUF[i]) or Facing._size(g.man, b + Facing.SUF[i]) != Vector2i(w, h): continue
			var d: Vector2i = Facing.DIRS[String(codes[i])]
			if not _walls_at(g, t.x, t.y, w, h, -d): continue
			var free := true
			for q in _row(t.x, t.y, w, h, d):
				if g.wall(q.x, q.y) or _stops(g, q, e) != null: free = false
			if not free: continue
			_shift(g, e, t, log)
			_face(e, i)
			log[-1][4] = i
			for q in front(g, e): keep[q] = true
			return true
	return false

static func _free_fronts(g, log: Array, still: Dictionary, did: Dictionary, people: Dictionary) -> void:
	var keep := _fronts(g, people)
	for e in g.es:
		if bool(e["dead"]) or not Facing.has_open_front(String(e["n"])) or (e["pd"] as Dictionary).has("lint"): continue
		var fr := front(g, e)
		if fr.is_empty(): continue
		var bad = null
		var shut := true
		for t in fr:
			if not g.wall(t.x, t.y): shut = false
			if bad == null: bad = _stops(g, t, e)
		if bad == null and not shut: continue
		var x := int(e["x"])
		var y := int(e["y"])
		var w := int(e["w"])
		var h := int(e["h"])
		# the thing in the way steps aside: to a wall, out of everybody's front
		if bad != null and not still.has(int(bad["no"])) and not _heavy(String(bad["n"])) and not Facing.has_open_front(String(bad["n"])) and Facing.kind(String(bad["n"])) != 2 and _alone(g, bad):
			var done := false
			if RUBBLE.has(String(bad["n"])) and not Placement._own(bad["pd"]):
				bad["dead"] = true
				g.take(bad)
				(bad["pd"] as Dictionary)["_dead"] = true
				did["gone"] += 1
				done = true
			else:
				done = _aside(g, bad, keep, log)
				if done: did["fronts"] += 1
			if done: continue
		# or it turns its front somewhere else, its back still at a wall
		var turned := false
		for i in 4:
			var codes: Array = Facing.data()[Facing.base(String(e["n"]))]
			if i >= codes.size() or not Facing.DIRS.has(String(codes[i])): continue
			var nm: String = Facing.base(String(e["n"])) + Facing.SUF[i]
			if not g.man.has(nm) or Facing._size(g.man, nm) != Vector2i(w, h): continue
			var d: Vector2i = Facing.DIRS[String(codes[i])]
			if not _walls_at(g, x, y, w, h, -d): continue
			var free := true
			for t in _row(x, y, w, h, d):
				if g.wall(t.x, t.y) or _stops(g, t, e) != null: free = false
			if not free: continue
			_face(e, i)
			turned = true
			break
		if turned:
			for t in front(g, e): keep[t] = true
			did["fronts"] += 1
			continue
		# or it goes to another wall of the room, or what is in the way does, if that is a cupboard too
		if not still.has(int(e["no"])) and _to_wall(g, e, keep, log): did["fronts"] += 1
		elif bad != null and not _heavy(String(bad["n"])) and not still.has(int(bad["no"])):
			if Facing.has_open_front(String(bad["n"])) and _to_wall(g, bad, keep, log): did["fronts"] += 1
			elif _plain(bad["pd"]) and _alone(g, bad):
				bad["dead"] = true                         # no room for it anywhere: one piece less is better than two nobody can open
				g.take(bad)
				(bad["pd"] as Dictionary)["_dead"] = true
				did["gone"] += 1

static func tidy(def: Dictionary, still_ok := Callable()) -> Dictionary:
	var did := {"fronts": 0, "chairs": 0, "benches": 0, "added": 0, "gone": 0}
	if def.is_empty() or int(def.get("w", 0)) <= 0: return did
	var g = Placement._grid(def)
	for i in g.es.size(): g.es[i]["no"] = i
	var log: Array = []
	# ---- 1. fronts
	var people := _people(def)
	var still := {}                                          # pieces that had to go back because they closed a way
	_free_fronts(g, log, still, did, people)
	if still_ok.is_valid():
		for n in 8:
			if log.is_empty() or bool(still_ok.call()): break
			var lo := 0                                      # the first move that closes a way: halve the list until it is found
			var hi := log.size()
			var done := log.duplicate()
			while hi - lo > 1:
				var mid := (lo + hi) >> 1
				while done.size() > mid: _undo(g, done.pop_back())
				while done.size() < mid: _redo(g, log[done.size()], done)
				if bool(still_ok.call()): lo = mid
				else: hi = mid
			while done.size() > lo: _undo(g, done.pop_back())
			still[int((log[lo][0] as Dictionary)["no"])] = true
			log.assign(done)
			_free_fronts(g, log, still, did, people)
		while not log.is_empty() and not bool(still_ok.call()): _undo(g, log.pop_back())
	# ---- 2. chairs and benches
	var keep := _fronts(g, people)
	var sort := _sort(g)
	for e in g.es:
		var n := String(e["n"])
		var pd: Dictionary = e["pd"]
		if bool(e["dead"]) or pd.has("face") or pd.has("view") or pd.has("lint"): continue
		if Facing.is_seat(n):
			if _chair_ok(g, e, sort): continue
			var at := _chair_spot(g, e, sort, Vector2i(int(e["x"]), int(e["y"])), 6)
			if at.x >= 0:
				Placement._move(g, e, at.x, at.y)
				pd["solid"] = false
				did["chairs"] += 1
		elif Facing.is_bench(n) and (not bool(def.get("outdoor", true)) or g.zone(int(e["x"]), int(e["y"]), g.rooms) != null):
			if _bench_ok(g, e, sort) or not _alone(g, e): continue
			for t in _around(g, Vector2i(int(e["x"]), int(e["y"])), 7):
				var c := {"x": t.x, "y": t.y, "w": e["w"], "h": e["h"], "n": n}
				if not g.open_at(t.x, t.y, int(e["w"]), int(e["h"]), e) or g.near_door(t.x, t.y, int(e["w"]), int(e["h"])) or not _bench_ok(g, c, sort): continue
				var clash := false
				for q in g.tiles(c):
					if keep.has(q): clash = true
				if clash: continue
				_shift(g, e, t, log)
				did["benches"] += 1
				break
	# ---- 3. desks
	var extra: Array = []
	for e in g.es:
		if bool(e["dead"]) or not Facing.needs_chair(String(e["n"])) or (e["pd"] as Dictionary).has("lint"): continue
		var near := false
		for j in range(-2, int(e["h"]) + 2):
			for i in range(-2, int(e["w"]) + 2):
				if sort.call(int(e["x"]) + i, int(e["y"]) + j) == -1: near = true
		if near: continue
		for t in front(g, e):
			if g.wall(t.x, t.y) or g.doors.has(t) or g.taken.has(t) or g.floor_at(t.x, t.y) == "" or not g.open_at(t.x, t.y, 1, 1, {}): continue
			extra.append({"id": "furn%d" % [t.y * g.w + t.x], "prop": "chair", "x": t.x, "y": t.y, "solid": false})
			g.occ[t] = g.at(t.x, t.y) + [{"pd": extra[-1], "n": "chair", "pic": "chair", "x": t.x, "y": t.y, "w": 1, "h": 1, "hgt": 1.0, "solid": false, "dead": false}]
			did["added"] += 1
			break
	# ---- is every way still open? (benches moved last)
	if not log.is_empty() and still_ok.is_valid():
		while not log.is_empty() and not bool(still_ok.call()): _undo(g, log.pop_back())
	var out: Array = []
	for pd in def.get("props", []):
		if not (pd is Dictionary and pd.has("_dead")): out.append(pd)
	out.append_array(extra)
	def["props"] = out
	return did

static func _chair_ok(g, e: Dictionary, sort: Callable) -> bool:
	if Facing.seat(int(e["x"]), int(e["y"]), sort)[0] != "": return true
	for d in D4:
		if g.wall(int(e["x"]) + d.x, int(e["y"]) + d.y): return true
	return false

static func _chair_spot(g, e: Dictionary, sort: Callable, from: Vector2i, r: int) -> Vector2i:
	## Nearest place at a table or a desk (at its long side: there is a picture for that), else with the back to a wall.
	var wall := Vector2i(-1, -1)
	for t in _around(g, from, r):
		if not g.open_at(t.x, t.y, 1, 1, e): continue
		for d in D4:
			var q: Vector2i = t + d
			if sort.call(q.x, q.y) == 2:
				var long := true
				for k in g.at(q.x, q.y):
					if Facing.is_desk(String(k["n"])) and (int(k["w"]) > int(k["h"])) != (d.y != 0): long = false
				if long: return t
			elif wall.x < 0 and g.wall(q.x, q.y) and not g.near_door(t.x, t.y, 1, 1): wall = t
	return wall

static func _bench_ok(g, e: Dictionary, sort: Callable) -> bool:
	var x := int(e["x"])
	var y := int(e["y"])
	if Facing.bench(x, y, Vector2i(int(e["w"]), int(e["h"])), sort)[0] != "": return true
	for d in D4:
		for t in _row(x, y, int(e["w"]), int(e["h"]), d):
			if g.wall(t.x, t.y): return true
	var more := {}
	for j in range(-6, 7):
		for i in range(-6, 7):
			for q in g.at(x + i, y + j):
				if Facing.is_bench(String(q["n"])): more[Vector2i(int(q["x"]), int(q["y"]))] = true
	return more.size() >= 4                                   # rows for an audience
