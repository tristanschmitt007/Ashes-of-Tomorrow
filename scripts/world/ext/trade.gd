extends Node
## Map extension "trade": people who sell do something, and people who buy look at the goods (G.mapview.ext["trade"]).
##
##  * Whoever sells (a day entry "sell" in data/daily.json, or anybody with something to sell who keeps to one place) leans on the
##    counter, sorts and wipes, crosses the arms, goes to the other end of the stall, waves to passers-by, and turns to the player
##    who comes near. What lies on a counter is known from data/stalls.json: only there are hands laid on it.
##  * Whoever shops (day entry "browse": from stall to stall) looks at the goods, takes something up, and now and then the two
##    talk and something is handed over the counter.
##  * Two who talk use their hands (ext/daily.gd calls speaks()).
## The movements are Actor.gesture(); a figure without that sheet stands as before.
## Public: sellers(), counter_of(actor), speaks(actor, seconds), deal(seller, customer).
const NEAR := 3.4                       # metres from which a seller attends to the player
const HAIL := 7.0                       # and from which one waves
const SEEN := 26                        # hexes round the player in which anybody bothers
const TICK := 0.25

static var _data: Dictionary = {}
var map
var _t := 0.0
var _scan_t := 0.0
var _st := {}                           # Actor -> {role, t, act, edge, front, face, hail, spot, with}
var _talk := {}                         # Actor -> seconds it still uses its hands

static func data() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json("res://data/stalls.json", {})
		_data = d if d is Dictionary else {}
	return _data

func attach(m) -> void:
	map = m
	data()
	_scan()

func sellers() -> Array:
	return _st.keys().filter(func(a): return is_instance_valid(a) and _st[a]["role"] == "sell")

# ---------------------------------------------------------------- who
func _sells(a) -> bool:
	if a.hostile_now or a.c.get("companion", false) or a == map.player or not a.can_gesture(): return false
	var d = map.ext.get("daily")
	var st := String(d.state(a)) if d != null else ""
	if st == "sell": return true
	if st != "" and st != "post": return false
	if int(a.def.get("wander", 0)) > 0 or a.hex != a.home: return false
	return _barters(String(a.c.get("dialogue", "")))

static var _shops := {}                 # dialogue id -> has a shop
static func _barters(id: String) -> bool:
	if id == "": return false
	if not _shops.has(id): _shops[id] = JSON.stringify(DB.dialogues.get(id, {})).contains("barter")
	return _shops[id]

func _scan() -> void:
	for a in _st.keys():
		if not is_instance_valid(a) or a.dead: _st.erase(a)
	for a in map.actors:
		if not is_instance_valid(a) or a.dead: continue
		var role := ""
		if _sells(a): role = "sell"
		elif map.ext.has("daily") and map.ext["daily"].state(a) == "browse" and a.can_gesture(): role = "buy"
		if role == "":
			if _st.has(a): _drop(a)
			continue
		if not _st.has(a) or _st[a]["role"] != role:
			_st[a] = {"role": role, "t": randf_range(0.0, 2.0), "act": "", "edge": 0.0, "front": 0.0, "face": a.facing, "hail": randf_range(2.0, 12.0), "hex": Vector2i(-1, -1), "with": null}

func _drop(a) -> void:
	_st.erase(a)
	if is_instance_valid(a): a.gesture("")

func counter_of(a, face := -1) -> Dictionary:
	## The counter in front of somebody: {edge, front} in metres, {} when there is none the hands can lie on. step: how far it has
	## to step up to it (along x the rows of hexes lie a quarter of a metre to the left and to the right of the middle of a tile).
	var f: int = a.facing if face < 0 else face
	if f % 2 == 1: return {}
	var dir := Vector2i(Vector2.from_angle(f * PI / 4.0).round())
	var at := MapView.hex_center(a.hex)
	for n in [1, 2]:
		var t := Vector2i(floori(at.x), floori(at.y)) + dir * int(n)
		for pr in _props_at(t):
			var kind := String(pr["def"].get("prop", ""))
			var e = _counter(kind)
			if e == null: continue
			var sz: Vector2i = pr.get("size", Vector2i.ONE)
			var x := float(pr["def"]["x"])
			var y := float(pr["def"]["y"])
			var near := 0.0
			match f:
				0: near = x - at.x
				4: near = at.x - (x + sz.x)
				2: near = y - at.y
				6: near = at.y - (y + sz.y)
			var edge := minf(0.5 + float(e[0]), 0.5)
			if absf(near - 0.5) > 0.3 or edge < 0.2: continue
			return {"edge": edge, "front": edge + float(e[1]) - float(e[0]), "step": near + float(e[0]) - edge}
	return {}

static func _counter(kind: String):
	var c: Dictionary = data().get("counters", {})
	if c.has(kind): return c[kind]
	var k := kind
	for suf in ["_x", "_y", "_r"]: k = k.trim_suffix(suf)
	while k.length() > 2 and (k[-1].is_valid_int() or k[-1] == "_"): k = k.left(-1)
	return c.get(k)

func _props_at(t: Vector2i) -> Array:
	var out: Array = []
	var p = map.prop_tile.get(t)
	if p is Dictionary: out.append(p)
	var d = map.ext.get("daily")
	if out.is_empty() and d != null:
		var q: Dictionary = d._prop_at(t.x, t.y)
		if not q.is_empty(): out.append(q)
	return out

# ---------------------------------------------------------------- what
func _process(dt: float) -> void:
	if map == null or map.player == null: return
	_t += dt
	_scan_t -= dt
	if _t < TICK: return
	var step := _t
	_t = 0.0
	if map.in_combat:
		for a in _st.keys(): _drop(a)
		_talk = {}
		return
	if _scan_t <= 0.0:
		_scan_t = 1.5
		_scan()
	for a in _talk.keys():
		_talk[a] = float(_talk[a]) - step
		if not is_instance_valid(a) or a.dead: _talk.erase(a)
		elif float(_talk[a]) <= 0.0 or a.moving or a.rest != "":
			_talk.erase(a)
			if not _st.has(a): a.gesture("")
	for a in _st.keys():
		if not is_instance_valid(a) or a.dead: _st.erase(a); continue
		if map.hex_dist(a.hex, map.player.hex) > SEEN: continue
		if a.moving or a.rest != "": continue
		if _st[a]["role"] == "sell": _sell(a, _st[a], step)
		else: _buy(a, _st[a], step)

func _do(a, s: Dictionary, act: String, secs: float, held := "") -> void:
	s["act"] = act
	s["t"] = secs
	if Actor.ON_TOP.has(act) and float(s["edge"]) > 0.0: a.gesture(act, float(s["edge"]), float(s["front"]), held)
	else: a.gesture(act, 0.0, 0.0, held)

func _stand(a, s: Dictionary) -> void:
	## (again when it has moved): which way it faces when it attends to the stall, and what lies in front of it
	if s["hex"] == a.hex: return
	s["hex"] = a.hex
	var d = map.ext.get("daily")
	var f := int(a.def.get("face", a.facing))
	if d != null and d._st.has(a): f = int((d._st[a]["spot"] as Dictionary).get("face", f))
	if f < 0: f = a.facing
	var c := counter_of(a, f)
	if c.is_empty() and s["role"] == "sell":
		for g in [2, 0]:                                   # somebody who was put down facing the wrong way turns to the counter
			var c2 := counter_of(a, g)
			if not c2.is_empty(): c = c2; f = g; break
	s["face"] = f
	s["edge"] = float(c.get("edge", 0.0))
	s["front"] = float(c.get("front", 0.0))
	var up := float(c.get("step", 0.0))
	if absf(up) > 0.01:                                 # right up to the board, not half a step away from it
		var v := Vector2.from_angle(f * PI / 4.0) * up
		var to: Vector2 = MapView.hex_pos(a.hex) + MapView.w2s(v.x, v.y)
		if a.position.distance_to(MapView.hex_pos(a.hex)) < 1.0: a.create_tween().tween_property(a, "position", to, 0.3)

func _sell(a, s: Dictionary, dt: float) -> void:
	_stand(a, s)
	s["t"] = float(s["t"]) - dt
	s["hail"] = float(s["hail"]) - dt
	var p = map.player
	var d: float = MapView.hex_center(a.hex).distance_to(MapView.s2w(p.position))
	if s["act"] == "give" and float(s["t"]) > 0.0: return
	if d < NEAR and map.los(a.hex, p.hex):
		var f := _towards(a, p)
		if s["act"] != "attend":
			a.turn_to(f)
			_do(a, s, "talk" if f != int(s["face"]) or float(s["edge"]) <= 0.0 else "lean", 2.5)
			s["act"] = "attend"
		elif a.facing != f: a.turn_to(f); s["act"] = ""
		elif float(s["t"]) <= 0.0:
			_do(a, s, ["talk", "cross", "talk", "lean"][randi() % 4] if f == int(s["face"]) and float(s["edge"]) > 0.0 else ["talk", "cross"][randi() % 2], randf_range(3.0, 6.0))
			s["act"] = "attend"
		return
	if s["act"] == "attend": s["t"] = 0.0
	if float(s["t"]) > 0.0: return
	if a.facing != int(s["face"]): a.turn_to(int(s["face"]))
	if float(s["hail"]) <= 0.0:
		var who = _passer(a)
		if who != null:
			s["hail"] = randf_range(25.0, 60.0)
			_do(a, s, "wave", 1.7)
			if who == p or randf() < 0.35: a.bark(_call(a))
			return
		s["hail"] = 3.0
	var board: bool = float(s["edge"]) > 0.0
	var r := randf()
	if board and r < 0.30: _do(a, s, "lean", randf_range(6.0, 11.0))
	elif board and r < 0.58: _do(a, s, "sort", randf_range(4.5, 9.0), _thing() if randf() < 0.5 else "")
	elif board and r < 0.76: _do(a, s, "wipe", randf_range(4.0, 7.0))
	elif r < 0.88: _do(a, s, "cross", randf_range(4.0, 8.0))
	elif not _shift(a, s): _do(a, s, "" if not board else "lean", randf_range(3.0, 6.0))

func _thing() -> String:
	var h: Array = data().get("hold", [])
	return String(h.pick_random()) if not h.is_empty() else ""

func _call(a) -> String:
	var c: Dictionary = data().get("calls", {})
	var own: Array = c.get(String(a.id), c.get(String(map.id), c.get("", [])))
	return String(own.pick_random()) if not own.is_empty() else ""

func _towards(a, b) -> int:
	var d: Vector2 = MapView.s2w(b.position) - MapView.hex_center(a.hex)
	return posmod(int(round(d.angle() / (PI / 4.0))), 8)

func _passer(a):
	## Somebody who walks by in front of the stall.
	for b in map.actors:
		if b == a or not is_instance_valid(b) or b.dead or not b.moving or b.hostile_now: continue
		if not (b == map.player or (b.c.get("tags", []) as Array).has("human")): continue
		var d := MapView.hex_center(b.hex).distance_to(MapView.hex_center(a.hex))
		if d < 2.0 or d > HAIL: continue
		var off := absi(wrapi(_towards(a, b) - int(_st[a]["face"]), -4, 4))
		if off <= 1 and map.los(a.hex, b.hex): return b
	return null

func _shift(a, s: Dictionary) -> bool:
	## To another place behind the same counter.
	var d = map.ext.get("daily")
	if d == null or not d._st.has(a) or float(s["edge"]) <= 0.0: return false
	var spot: Dictionary = d._st[a]["spot"]
	var pts: Array = spot.get("spots", [])
	if pts.size() < 2: return false
	var to: Vector2i = pts.pick_random()
	if to == a.hex or map.is_blocked(to) or map.occ.has(to): return false
	var way: Array = map.find_path(a.hex, to, a, 0)
	if way.is_empty() or way.size() > 4: return false
	a.gesture("")
	a.home = to
	spot["hex"] = to
	a.speed = 1.6
	a.walk(way)
	s["t"] = 1.0
	s["act"] = ""
	return true

func _buy(a, s: Dictionary, dt: float) -> void:
	_stand(a, s)
	s["t"] = float(s["t"]) - dt
	if float(s["t"]) > 0.0: return
	var w = s["with"]
	if w == null or not is_instance_valid(w) or not _st.has(w): w = _keeper(a); s["with"] = w
	var r := randf()
	if w != null and r < 0.4 and _st[w]["act"] != "attend" and deal(w, a): return
	if r < 0.72: _do(a, s, "look", randf_range(4.0, 8.0))
	elif r < 0.9: _do(a, s, "take", 4.2, _thing())
	else: _do(a, s, "cross", randf_range(3.0, 5.0))

func _keeper(a):
	## Who sells at the stall this one stands in front of.
	for b in _st:
		if _st[b]["role"] != "sell" or not is_instance_valid(b) or b.moving: continue
		if MapView.hex_center(b.hex).distance_to(MapView.hex_center(a.hex)) < 3.3 and absi(wrapi(_towards(a, b) - a.facing, -4, 4)) <= 1: return b
	return null

func deal(seller, customer) -> bool:
	## The two talk, and something goes over the counter.
	if not _st.has(seller) or not _st.has(customer) or seller.moving or customer.moving: return false
	var ss: Dictionary = _st[seller]
	var cs: Dictionary = _st[customer]
	seller.turn_to(_towards(seller, customer) if float(ss["edge"]) <= 0.0 else int(ss["face"]))
	_do(seller, ss, "talk", 3.0)
	_do(customer, cs, "talk", 2.4)
	var what := _thing()
	get_tree().create_timer(3.0).timeout.connect(func():
		if not is_instance_valid(seller) or not is_instance_valid(customer) or not _st.has(seller) or not _st.has(customer) or seller.moving or customer.moving or ss["act"] == "attend": return
		_do(seller, ss, "give", 2.1, what)
		_do(customer, cs, "look", 1.1)
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(customer) and _st.has(customer) and not customer.moving: _do(customer, cs, "take", 4.1, what)))
	return true

func speaks(a, secs: float) -> void:
	## Somebody says something to another: the hands speak too.
	if a.rest != "" or a.moving or a.dead or not a.can_gesture() or a == map.player: return
	if _st.has(a): _do(a, _st[a], "talk", secs)
	else:
		if a.gesture("talk"): _talk[a] = secs
