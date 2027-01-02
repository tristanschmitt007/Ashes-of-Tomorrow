extends Node
## Map extension "daily": what people do all day and where they are at night (G.mapview.ext["daily"]).
##
##  * data/daily.json gives people of hand-made maps a day of their own: {map id: {actor id: [[hour, what, x, y, more], ...]}}
##    hour   from when on (19.5 = half past seven in the evening); what holds until the next entry, the last one over midnight
##    post   back to where the map put them            stand  there, facing `more` (0..7)      stroll  walks about, `more` hexes round it
##    seat   on the chair or bench on that tile        fire   on the ground round that fire   sleep   in the bed on that tile, or in a
##    lie    in a bedroll on that spot, the feet towards `more`
##    inside goes to x, y (a door) and is out of sight in a house nobody else can enter: `more` = x, y of a tile within its walls
##    A day may depend on what happened: {condition: [...], "": [...]}, the first one that holds is lived.
##    sell   stands there behind a counter, facing `more[0]`; `more[1]` = [[x, y], ...]: other places behind it (ext/trade.gd)
##    browse goes from stall to stall: x = [[x, y, face], ...]
##    round  walks with its patrol (the map's "patrols" with "shift": true, ext/patrol.gd does the walking)
##    work   stands there facing `more[0]` and works   guard  walks from point to point: x = [[x, y], ...]     bedroll beside that fire
##  * Everybody else who lives beside a campfire (raiders, travellers, traders on the road) sits round it in the evening and
##    sleeps there from ten to six. Where two or more sleep, one keeps watch; the second takes over at two.
##  * People of generated places who go home at night (ext/sitelife.gd) lie in bed there.
##  * In a downpour or a dust storm whoever has no post goes under the nearest roof and comes back when it is over; whoever
##    slept in the open lies down on the floor there and stays till the morning.
##  * Who sleeps sees nothing. Steps wake: running three hexes away does, sneaking only right beside them (WAKE_K).
##  * The player's companions sit down by a fire when the player stops there after dark, and lie down round the player's
##    bedroll (ext/sleep.gd calls party_rest, party_settle, party_up); of two or more one stays up.
##  * Two people near each other talk now and then: data/smalltalk.json, lines over their heads.
## The figure sits and lies with Actor.settle() (pictures: tools/art_sleep.py); one without pictures stands.
## Public: plan_of(actor), entry(actor), state(actor), sleepers(), fires, settle_all(), spoken_to(actor), chatter(),
## party_rest(at, dir), party_settle(), party_up(), resting(companion).
const Survival = preload("res://scripts/systems/survival.gd")
const TICK := 0.4
const EVENING := 19.0
const BEDTIME := 22.0
const MORNING := 6.0
const CHANGE := 2.0                     # the watch changes at this hour
const NEAR_FIRE := 8                    # hexes between somebody's place and a fire that counts as theirs
const AWAY := 56                        # tiles from the player beyond which nobody is seen walking (MapView.FAR: people there stand still)
const JUMP := 45.0                      # minutes that passed at once: nobody walks, everybody already is where they should be
const WAKE_K := 0.55
const SITS := ["cross", "cross", "fire", "fire", "warm", "warm", "back", "doze"]
const CHAIRS := ["seat", "seat", "lean", "talk"]
const SHELTER := ["rain", "storm", "sandstorm", "radstorm"]

static var _data: Dictionary = {}
static var _talks: Array = []
static var _read := false

const Facing = preload("res://scripts/systems/facing.gd")
var map
var benches: Array = []                 # props to sit on, and to sleep in (looked up once: a wide map has thousands of props)
var beds: Array = []
var fires: Array = []                   # {id, at: metres, open: burns on the ground (sit round it), sits: [], beds: []}
var _st := {}                           # Actor -> {list, i, state, t, spot, ...}
var _n := -1
var _t := 0.0
var _clock := -1.0
var _new_t := 5.0
var _hid := {}                          # Actor -> grass that stands aside
var _talk_t := 5.0
var _talk := {}                         # the conversation going on: {a, b, lines, i, t}
var _said := {}                         # what was said lately: index -> time
var _props_n := -1
var _party := {}                        # companion -> {do, hex, at, face, low}: where they rest while the player does
var _party_bed := false                 # the player sleeps: nobody is called back
var _still := 0.0                       # seconds the player has not moved

static func data() -> Dictionary:
	if not _read:
		_read = true
		var d = DB.read_json("res://data/daily.json", {})
		_data = d if d is Dictionary else {}
		var s = DB.read_json("res://data/smalltalk.json", [])
		_talks = s if s is Array else []
	return _data

func attach(m) -> void:
	map = m
	data()
	_find_fires()
	_take_new()
	settle_all()

func hour() -> float:
	return fposmod(float(G.state["time"]), 1440.0) / 60.0

# ---------------------------------------------------------------- who has which day
func _find_fires() -> void:
	## (again when something was put on the map: the fires known already keep who sits there)
	_props_n = map.props.size()
	var known := {}
	for f in fires: known[f["id"]] = f
	fires = []
	benches = []
	beds = []
	for pid in map.props:
		var pr: Dictionary = map.props[pid]
		var pd: Dictionary = pr["def"]
		var kind := String(pd.get("prop", ""))
		if kind.begins_with("bench"): benches.append(pr)
		elif _is_bed(pd): beds.append(pr)
		var ground: bool = kind == "campfire" or String(pd.get("station", "")) == "campfire"
		if not ground and kind != "fire_barrel": continue
		var sz: Vector2i = pr.get("size", Vector2i.ONE)
		var at := Vector2(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5)
		var twin := false
		for f in fires:                               # a big fire is laid out of several props
			if f["open"] and ground and (f["at"] as Vector2).distance_to(at) < 2.0:
				(f["all"] as Array).append(at)
				twin = true
		if twin: continue
		if known.has(pid): fires.append(known[pid])
		else: fires.append({"id": pid, "at": at, "all": [at], "open": ground, "sits": [], "beds": [], "ready": false})

func fire_near(hx: Vector2i, rng: int, open := true) -> Dictionary:
	var best := {}
	var bd := rng + 1
	for f in fires:
		if open and not f["open"]: continue
		if not map.props.has(f["id"]) or String(map.props[f["id"]]["def"].get("prop", "")) == "campfire_out": continue
		var d: int = map.hex_dist(hx, MapView.hex_at(f["at"]))
		if d < bd: bd = d; best = f
	return best

func plan_of(a) -> Array:
	return _st[a]["list"] if _st.has(a) else []

func state(a) -> String:
	return String(_st[a]["state"]) if _st.has(a) else ""

func sleepers() -> Array:
	return map.actors.filter(func(a): return is_instance_valid(a) and not a.dead and a.rest == "lie")

func _take_new() -> void:
	_n = map.actors.size()
	var wild: bool = map.def.get("campfire") is bool and map.def["campfire"]      # a meeting in the open: everybody there camps
	for a in map.actors:
		if a == map.player or _st.has(a) or a.dead or a.c.get("companion", false) or a.c.get("team", "") == "player": continue
		if a.c.get("immobile", false) or a.c.get("static", false): continue
		var own = data().get(String(map.id), {}).get(String(a.id), [])
		if own.is_empty() and not (a.c.get("tags", []) as Array).has("human"): continue       # a beast has a day only if it was written down
		var list: Array = _which(own)
		var kind := "own"
		if list.is_empty() and a.def.get("daily") is Array: list = a.def["daily"]
		if list.is_empty() and a.def.get("night") is Array and a.def.has("x"): kind = "home"; list = [[MORNING, "free"], [21.0, "home"]]
		if list.is_empty() and a.can_rest() and (int(a.def.get("wander", 0)) > 0 or a.def.get("guest", false) or a.def.get("camp", false) or wild):
			var f := fire_near(a.home, NEAR_FIRE)
			if not f.is_empty():
				var fx := [int(f["at"].x), int(f["at"].y)]
				kind = "camp"
				list = [[MORNING, "post"], [EVENING + absf(float(hash(a.id) % 10)) * 0.08, "fire", fx[0], fx[1]], [BEDTIME + absf(float(hash(a.id) % 7)) * 0.1, "sleep", fx[0], fx[1]]]
		if list.is_empty(): continue
		a.c.erase("asleep")
		_st[a] = {"by": own if own is Dictionary else {}, "list": list, "kind": kind, "i": -1, "state": "", "t": 0.0, "spot": {}, "wander": int(a.def.get("wander", 0)), "face": int(a.def.get("face", a.facing)), "post": a.home, "m": 0.0}
		if a.def.has("x"): _st[a]["post"] = Vector2i(int(a.def["x"]), int(a.def["y"]))

static func _which(own) -> Array:
	if own is Array: return own
	for cond in own:
		if String(cond) == "" or G.eval(cond): return own[cond]
	return []

func entry(a) -> Array:
	## What this one should be doing now.
	var list: Array = _st[a]["list"]
	return list[_index(list)]

func _index(list: Array) -> int:
	var h := hour()
	var at := list.size() - 1
	for i in list.size():
		if float(list[i][0]) <= h: at = i
	if h < float(list[0][0]): at = list.size() - 1
	return at

# ---------------------------------------------------------------- places
func _open(p: Vector2, who = null) -> bool:
	## Ground somebody can sit or lie on.
	var t := Vector2i(floori(p.x), floori(p.y))
	if not map.inside(t) or map.blocked[map.ti(t)] == 1 or map.prop_tile.has(t): return false
	var ft: String = map.floor_type[map.ti(t)]
	if ft == "" or ft == "water" or ft.begins_with("toxic") or ft.begins_with("sewage") and ft != "sewage_dry": return false
	var o = map.occ.get(MapView.hex_at(p))
	return o == null or o == who or o.moving or _st.has(o) or o.c.get("companion", false)      # (whoever has a day or follows the player moves on)

func _stand_hex(p: Vector2, who) -> Vector2i:
	## The hex somebody belongs to who sits at p: that one, or the nearest free one beside it.
	var h := MapView.hex_at(p)
	if map.inside(h) and not map.is_blocked(h) and (not map.occ.has(h) or map.occ[h] == who): return h
	var best := Vector2i(-1, -1)
	var bd := 99.0
	for n in map.neighbors(h):
		if not map.inside(n) or map.is_blocked(n) or (map.occ.has(n) and map.occ[n] != who): continue
		var d := MapView.hex_center(n).distance_to(p)
		if d < bd: bd = d; best = n
	return best

func _lay_out(f: Dictionary) -> void:
	## Works out the seats and sleeping places round a fire, once.
	f["ready"] = true
	var c := Vector2.ZERO
	for q in f["all"]: c += q
	c /= float((f["all"] as Array).size())
	var rad := 1.15 + (0.55 if (f["all"] as Array).size() > 1 else 0.0)
	for pr: Dictionary in benches:                  # benches near it first
		var sz: Vector2i = pr["size"]
		var mid := Vector2(float(pr["def"]["x"]) + sz.x * 0.5, float(pr["def"]["y"]) + sz.y * 0.5)
		if mid.distance_to(c) > 3.4: continue
		for s in bench_seats(pr, c): f["sits"].append(s)
	for k in [4, 6, 2, 0, 3, 7, 5, 1]:              # first where the faces are seen, opposite each other, then the gaps
		var dir := Vector2.from_angle(k * PI / 4.0)
		var at := c + dir * rad
		if not _open(at) or not _open(at + dir * 0.3): continue
		var near_bench := false
		for s in f["sits"]:
			if (s["at"] as Vector2).distance_to(at) < 0.8: near_bench = true
		if not near_bench: f["sits"].append({"at": at, "face": (k + 4) % 8, "low": true, "by": null})
	# sleeping places: two metres of open ground, the side to the fire, none across another
	var cand: Array = []
	for iy in range(-8, 9):
		for ix in range(-8, 9):
			var at := c + Vector2(ix, iy) * 0.5
			var off := at - c
			if off.length() < rad + 0.75 or off.length() > 4.3: continue
			for g in [0, 2, 4, 6]:
				var dir := Vector2.from_angle(g * PI / 4.0)
				var side := absf(off.normalized().dot(dir))
				if side > 0.75: continue
				var score := -absf(off.length() - rad - 1.05) - side * 0.6 + (0.15 if g == 0 or g == 2 else 0.0)
				cand.append([score, at, g])
	cand.sort_custom(func(x, y): return x[0] > y[0])
	for q in cand:
		if (f["beds"] as Array).size() >= 7: break
		var at: Vector2 = q[1]
		var dir := Vector2.from_angle(int(q[2]) * PI / 4.0)
		var good := true
		for b in f["beds"]:
			if (b["at"] as Vector2).distance_to(at) < 1.0: good = false; break
			var bd := Vector2.from_angle(int(b["face"]) * PI / 4.0)
			for u in [-0.9, 0.0, 0.9]:
				var d: Vector2 = at + dir * u - b["at"]
				if absf(d.dot(bd)) < 1.15 and absf(d.dot(bd.orthogonal())) < 0.75: good = false
		if not good: continue
		for u in [-0.95, -0.5, 0.0, 0.5, 0.95]:
			for v in [-0.33, 0.33]:
				if good and not _open(at + dir * u + dir.orthogonal() * v, map.player): good = false
		if good: f["beds"].append({"at": at, "face": int(q[2]), "low": true, "by": null})

func bench_seats(pr: Dictionary, to := Vector2.INF) -> Array:
	## The places on a bench or chair. `to`: what the sitters look at (a fire).
	var pd: Dictionary = pr["def"]
	var kind := String(pd.get("prop", ""))
	if pd.has("r") and int(pd["r"]) % 2 == 1 and not kind.ends_with("_r"): kind += "_r"
	var sz: Vector2i = pr["size"]
	var mid := Vector2(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5)
	var own: Array = DB.props.get(String(pd.get("prop", "")), {}).get("seats", [])      # [[x, y from its middle, looks towards], ..]: sofas, a round bench, the chair behind a till
	if not own.is_empty(): return own.map(func(q): return {"at": mid + Vector2(float(q[0]), float(q[1])), "face": int(q[2]), "low": false, "by": null})
	if Facing.is_seat(kind):                 # whoever sits on a chair looks where the chair looks: at the table (scripts/systems/facing.gd)
		var code := Facing.code_of(map._prop_sprite_name(pd))
		return [{"at": mid + map.seat_push(pd), "face": {"+x": 0, "+y": 2, "-x": 4, "-y": 6}.get(code, 2), "low": false, "by": null}]
	if kind == "wh_bollard": return [{"at": mid, "face": 2, "low": false, "by": null}]
	var along := Vector2(1, 0) if sz.x >= sz.y else Vector2(0, 1)
	var front := Vector2(0, 1) if sz.x >= sz.y else Vector2(1, 0)
	var tb: Array = map.seat_of(pd, sz) if Facing.is_bench(kind) and not pd.has("view") else ["", 0.0]
	if tb[0] != "" and to == Vector2.INF:                     # at a table one looks at the table
		front = Vector2(Facing.DIRS[tb[0]])
		mid += map.seat_push(pd, sz)
	elif to != Vector2.INF and front.dot(to - mid) < 0.0: front = -front
	elif to == Vector2.INF and not _open(mid + front): front = -front
	var fc := posmod(int(round(front.angle() / (PI / 4.0))), 8)
	return [{"at": mid - along * 0.48 + front * 0.06, "face": fc, "low": false, "by": null}, {"at": mid + along * 0.48 + front * 0.06, "face": fc, "low": false, "by": null}]

func _give(list: Array, a) -> Dictionary:
	for s in list:
		if s["by"] == a: return s
	for s in list:
		if s["by"] == null or not is_instance_valid(s["by"]) or s["by"].dead:
			var hx := _stand_hex(s["at"], a)
			if hx.x < 0: continue
			s["by"] = a
			s["hex"] = hx
			return s
	return {}

func _leave(a) -> void:
	for f in fires:
		for k in ["sits", "beds"]:
			for s in f[k]:
				if s["by"] == a: s["by"] = null
	for n in _hid.get(a, []):
		if is_instance_valid(n): n.visible = true
	_hid.erase(a)

func _prop_at(x: int, y: int) -> Dictionary:
	var p = map.prop_tile.get(Vector2i(x, y))
	if p is Dictionary: return p
	for pid in map.props:
		var pr: Dictionary = map.props[pid]
		if int(pr["def"]["x"]) == x and int(pr["def"]["y"]) == y: return pr
	for pid in map.props:                                    # the far end of a bench one can walk through
		var pr: Dictionary = map.props[pid]
		var sz: Vector2i = pr.get("size", Vector2i.ONE)
		if (sz.x > 1 or sz.y > 1) and Rect2i(Vector2i(int(pr["def"]["x"]), int(pr["def"]["y"])), sz).has_point(Vector2i(x, y)) and not pr["def"].get("flat", false): return pr
	return {}

func _in_bed(x: int, y: int) -> bool:
	var pd: Dictionary = _prop_at(x, y).get("def", {})
	return pd.has("cot") or String(pd.get("prop", "")).begins_with("b")

static func _is_bed(pd: Dictionary) -> bool:
	## "cot": [x, y, metres above the floor, feet towards] on a prop = a bed that is part of a bigger picture, as the bunk in the cabin of a houseboat.
	var kind := String(pd.get("prop", ""))
	return pd.has("cot") or DB.props.get(kind, {}).has("cots") or kind.begins_with("bed") or kind.begins_with("bunk")

func _bed_spot(pr: Dictionary, a, which := 0) -> Dictionary:
	## The way somebody lies in a bed: the head on the pillow. data/props.json "cots": [[x, y from its middle, metres above the floor, feet towards], ..]
	## for a bed in which several people sleep, or one above the other; `which` of them is the fifth entry of a day's line.
	var sz: Vector2i = pr["size"]
	var pd: Dictionary = pr["def"]
	var mid := Vector2(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5)
	var spot := {"at": mid, "face": 0 if sz.x >= sz.y else 6, "low": false, "lift": BUNK_LIFT if String(pd.get("prop", "")).begins_with("bunk") else BED_LIFT, "by": a}
	if pd.has("cot"):
		var q: Array = pd["cot"]
		mid = Vector2(q[0], q[1])
		spot.merge({"at": mid, "lift": float(q[2]), "face": int(q[3]), "ahead": 40.0}, true)      # (the back of a cabin sorts by the edge of its free floor, and the bunk is behind that)
	var cots: Array = DB.props.get(String(pd.get("prop", "")), {}).get("cots", [])
	if not cots.is_empty():
		var c: Array = cots[posmod(which, cots.size())]
		mid += Vector2(float(c[0]), float(c[1]))
		spot.merge({"at": mid, "lift": float(c[2]), "face": int(c[3])}, true)
	var hx := _stand_hex(mid, a)
	if hx.x < 0:
		for d in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
			hx = _stand_hex(mid + d, a)
			if hx.x >= 0: break
	if hx.x < 0: return {}
	spot["hex"] = hx
	return spot
const BED_LIFT := 0.47                   # the top of the mattress; of a bunk the upper one
const BUNK_LIFT := 1.39

func _wet(hx: Vector2i) -> bool:
	var sky = map.ext.get("sky")
	return sky != null and sky.open_at(hx) and SHELTER.has(String(map.weather))

func _roof_near(a) -> Vector2i:
	## A free hex under a roof, not far.
	var sky = map.ext.get("sky")
	if sky == null: return Vector2i(-1, -1)
	var best := Vector2i(-1, -1)
	var bd := 99
	for dy in range(-13, 14):
		for dx in range(-13, 14):
			var h: Vector2i = a.hex + Vector2i(dx, dy)
			if not map.inside(h) or map.is_blocked(h) or map.occ.has(h) or sky.open_at(h): continue
			if String(map.floor_type[map.ti(h)]) == "" or map.prop_tile.has(h): continue      # (nobody waits in the doorway and holds the door open)
			var d: int = map.hex_dist(a.hex, h) * 4 + (hash(a.id) + dx * 7 + dy * 3) % 4
			if d < bd: bd = d; best = h
	return best

func _roof_bed(a) -> Dictionary:
	## Two metres of free floor under a roof, not far, clear of doors and of everybody who lies there already.
	var sky = map.ext.get("sky")
	if sky == null: return {}
	var near: Array = []
	for dy in range(-15, 16):
		for dx in range(-15, 16):
			var h: Vector2i = a.hex + Vector2i(dx, dy)
			if map.inside(h) and not map.is_blocked(h) and not map.prop_tile.has(h) and not sky.open_at(h) and String(map.floor_type[map.ti(h)]) != "": near.append([map.hex_dist(a.hex, h), h])
	near.sort_custom(func(x, y): return x[0] < y[0])
	for q in near:
		var h: Vector2i = q[1]
		if map.occ.has(h) and map.occ[h] != a and not map.occ[h].moving: continue
		var at := Vector2(h) + Vector2(0.5, 0.5)
		if MapView.hex_at(at) != h: at = MapView.hex_center(h)
		for g in [2, 0, 6, 4]:
			var dir := Vector2.from_angle(g * PI / 4.0)
			var good := true
			for u in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				for v in [-0.33, 0.33]:
					var p := at + dir * float(u) + dir.orthogonal() * float(v)
					if good and (not _open(p, a) or sky.open_at(MapView.hex_at(p))): good = false
			if not good: continue
			for b in _st:
				if not good or b == a or not is_instance_valid(b): continue
				var o: Dictionary = _st[b].get("roof_bed", {})
				if o.is_empty() and b.rest == "lie": o = _st[b]["spot"]
				if not o.is_empty() and o.has("at") and _across(at, true, g, o["at"], int(o.get("face", 0))): good = false
			if good and _at_door(at): good = false
			if good and map.player != null and MapView.s2w(map.player.position).distance_to(at) < 1.3: good = false
			if good: return {"do": "sleep", "at": at, "face": g, "low": true, "hex": h}
	return {}

func _at_door(at: Vector2) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var pr = map.prop_tile.get(Vector2i(floori(at.x) + dx, floori(at.y) + dy))
			if pr is Dictionary and String(pr["def"].get("prop", "")).begins_with("door"): return true
	return false

# ---------------------------------------------------------------- doing it
func target(a) -> Dictionary:
	## Where this one should be now and what it does there: {do, hex, face, at, low, lift, r}. {} = nothing to do about it.
	var s: Dictionary = _st[a]
	var e := entry(a)
	var what := String(e[1])
	var x := int(e[2]) if e.size() > 2 and not (e[2] is Array) else 0
	var y := int(e[3]) if e.size() > 3 and not (e[3] is Array) else 0
	var out := {"do": what}
	if what == "round" or what == "guard":
		a.set_meta("round", true)                         # (ext/patrol.gd: a lamp, the hour, a word at night)
		if what == "round": return {}
	elif a.has_meta("round"): a.remove_meta("round")
	match what:
		"free", "home":
			if what == "free": return {}
			var nx := Vector2i(int(a.def["night"][0]), int(a.def["night"][1]))
			if map.hex_dist(a.hex, nx) > 3 or a.moving: return {}
			out["do"] = "sleep"
			var bed := _free_bed(nx, a)
			if bed.is_empty(): return {}
			out.merge(bed, true)
			return out
		"post":
			out["hex"] = s["post"]; out["face"] = s["face"]; out["r"] = s["wander"]
		"stand", "work":
			out["hex"] = Vector2i(x, y); out["face"] = int(e[4]) if e.size() > 4 else s["face"]
			if e.size() > 5: out["how"] = String(e[5])
		"sell":
			out["hex"] = Vector2i(x, y); out["face"] = int(e[4]) if e.size() > 4 else s["face"]
			out["spots"] = [Vector2i(x, y)]
			for q in (e[5] if e.size() > 5 else []):        # the rows lie a quarter to one side: a place that would come out beside the counter does not count
				var at := Vector2i(int(q[0]), int(q[1]))
				var off := MapView.hex_center(at) - Vector2(x + 0.5, y + 0.5)
				if absf(off.x if int(out["face"]) % 4 == 2 else off.y) <= 1.05: out["spots"].append(at)
			if s["state"] == "sell" and (out["spots"] as Array).has((s["spot"] as Dictionary).get("hex")): out["hex"] = s["spot"]["hex"]      # (wherever behind the counter it is just now)
		"browse":
			var stops: Array = e[2]
			var n := (int(s.get("leg", posmod(hash(a.id), stops.size())))) % stops.size()
			out["hex"] = Vector2i(int(stops[n][0]), int(stops[n][1])); out["face"] = int(stops[n][2])
		"lie":
			out["do"] = "sleep"
			var c := Vector2(x + 0.5, y + 0.5)
			var lh := _stand_hex(c, a)
			if lh.x < 0 or not a.can_rest(): return {"do": "stand", "hex": s["post"], "face": s["face"]}
			out.merge({"at": c, "face": int(e[4]) if e.size() > 4 else 0, "low": true, "hex": lh}, true)
		"inside":
			out["hex"] = Vector2i(x, y); out["in"] = Vector2i(int(e[4]), int(e[5]))
		"stroll":
			out["hex"] = Vector2i(x, y); out["r"] = int(e[4]) if e.size() > 4 else 4
		"guard":
			var pts: Array = e[2]
			var i := int(s.get("leg", 0)) % pts.size()
			out["hex"] = Vector2i(int(pts[i][0]), int(pts[i][1])); out["face"] = int(pts[i][2]) if (pts[i] as Array).size() > 2 else -1
		"seat":
			var pr := _prop_at(x, y)
			if pr.is_empty(): return {"do": "stand", "hex": Vector2i(x, y), "face": s["face"]}
			var seats: Array = pr.get("seats", [])
			if seats.is_empty():
				var f0 := fire_near(Vector2i(x, y), 4)
				seats = bench_seats(pr, f0["at"] if not f0.is_empty() else Vector2.INF)
				pr["seats"] = seats
			var st := _give(seats, a)
			if st.is_empty(): return {"do": "post", "hex": s["post"], "face": s["face"], "r": s["wander"]}
			out.merge(st, true)
		"fire", "sleep":
			var pr2 := _prop_at(x, y)
			var kind := String(pr2.get("def", {}).get("prop", ""))
			if what == "sleep" and _is_bed(pr2.get("def", {})) and a.can_rest():
				var b := _bed_spot(pr2, a, int(e[4]) if e.size() > 4 and not (e[4] is Array) else 0)
				if not b.is_empty():
					out.merge(b, true)
					return _dry(a, out)
			var f := fire_near(Vector2i(x, y), 3)
			if f.is_empty(): return {"do": "stand", "hex": Vector2i(x, y), "face": s["face"]} if what == "fire" else {"do": "post", "hex": s["post"], "face": s["face"], "r": 0}
			if not f["ready"]: _lay_out(f)
			if what == "sleep" and _watch(f) == a: out["do"] = "watch"; what = "fire"
			var sp := _give(f["beds"] if what == "sleep" else (_watch_seats(f) if out["do"] == "watch" else f["sits"]), a) if a.can_rest() else {}
			if sp.is_empty() and what == "sleep": sp = _give(f["sits"], a); out["do"] = "fire"
			if sp.is_empty(): return _dry(a, {"do": "stand", "hex": map.free_hex_near(MapView.hex_at(f["at"]), 2) if map.hex_dist(a.hex, MapView.hex_at(f["at"])) > 3 else a.hex, "look": f["at"]})
			out.merge(sp, true)
	return _dry(a, out)

func _dry(a, out: Dictionary) -> Dictionary:
	## In the rain: under a roof instead, unless this one has a post to hold.
	var s: Dictionary = _st[a]
	if not out.has("hex") or a.hostile_now or out["do"] == "guard" or (out["do"] == "post" and int(out.get("r", 0)) == 0 and String(a.c.get("ai", "")) == "guard"):
		return out
	if out["do"] != "sleep": s.erase("roof_bed")
	elif s.has("roof_bed") and not (s["roof_bed"] as Dictionary).is_empty(): return (s["roof_bed"] as Dictionary).duplicate()      # stays there for the night, also when it is dry again
	if not _wet(out["hex"]):
		s.erase("roof")
		return out
	if out["do"] == "sleep" and a.can_rest():
		if not s.has("roof_bed"): s["roof_bed"] = _roof_bed(a)
		if not (s["roof_bed"] as Dictionary).is_empty(): return (s["roof_bed"] as Dictionary).duplicate()
	if not s.has("roof"): s["roof"] = _roof_near(a)
	var r: Vector2i = s["roof"]
	if r.x < 0: return out
	return {"do": "shelter", "hex": r, "face": s["face"]}

func _free_bed(near: Vector2i, a) -> Dictionary:
	if not a.can_rest(): return {}
	var close: Array = beds.filter(func(p): return map.hex_dist(near, Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))) <= 5)
	close.sort_custom(func(p, q): return map.hex_dist(near, Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))) < map.hex_dist(near, Vector2i(int(q["def"]["x"]), int(q["def"]["y"]))))
	for pr: Dictionary in close:
		var by = pr.get("sleeper")
		if by != null and is_instance_valid(by) and by != a and not by.dead: continue
		var b := _bed_spot(pr, a)
		if b.is_empty() or map.hex_dist(a.hex, b["hex"]) > 6: continue
		pr["sleeper"] = a
		return b
	return {}

func _watch(f: Dictionary):
	## Who of those who sleep round this fire is awake now. null: only one is there.
	var who: Array = []
	for a in _st:
		if not is_instance_valid(a) or a.dead: continue
		var e := entry(a)
		if String(e[1]) == "sleep" and e.size() > 3 and fire_near(Vector2i(int(e[2]), int(e[3])), 3) == f and not _in_bed(int(e[2]), int(e[3])): who.append(a)
	if who.size() < 2: return null
	who.sort_custom(func(p, q): return String(p.id) < String(q.id))
	var h := hour()
	return who[0 if h >= 12.0 or h < CHANGE else 1]

func _watch_seats(f: Dictionary) -> Array:
	## The seats round a fire, those away from the sleepers first (the beds are filled in their order).
	var near := func(s) -> float:
		var n := 9.0
		for b in (f["beds"] as Array).slice(0, 3): n = minf(n, (b["at"] as Vector2).distance_to(s["at"]))
		return n
	var out: Array = (f["sits"] as Array).duplicate()
	out.sort_custom(func(p, q): return near.call(p) > near.call(q))
	return out

func settle_all() -> void:
	## Everybody is where they should be, at once: the map was just entered, or hours went by.
	_clock = float(G.state["time"])
	for a in _st:
		if _free(a): _place(a)

func _place(a) -> void:
	if a.rest != "" or _st[a]["state"] != "" or a.c.get("inside", false): _wake(a, false)
	var t := target(a)
	_st[a]["i"] = _index(_st[a]["list"])
	if t.is_empty(): return
	_aim(a, t)
	var hx: Vector2i = t["hex"]
	var there: int = 0 if t.has("at") or int(t.get("r", 0)) == 0 else int(t["r"])
	if map.hex_dist(a.hex, hx) > there and map.inside(hx):
		var to: Vector2i = hx if (not map.is_blocked(hx) and (not map.occ.has(hx) or map.occ[hx] == a)) else map.free_hex_near(hx)
		if map.hex_dist(to, hx) <= 3: a.teleport(to)
	if map.hex_dist(a.hex, hx) <= maxi(1, there): _arrive(a, t, true)

func _arrivals() -> void:
	## Somebody whose "if" came true while the player was here does not appear out of the air: with "arrive": [x, y] in the
	## placement they come in there and walk to their place.
	for src in map.def.get("actors", []):
		if not (src.get("arrive") is Array) or not src.has("id"): continue
		var aid := String(src["id"])
		if map.actors.any(func(q): return is_instance_valid(q) and q.id == aid) or G.companion(aid) or G.flag("gone_" + aid): continue
		if G.state["maps"].get(map.id, {}).get("actors", {}).get(aid, {}).get("removed", false): continue
		if src.has("if") and not G.eval(src["if"]): continue
		var ad: Dictionary = src.duplicate(true)
		var c: Dictionary = G.make_char(ad["tpl"])
		c["id"] = aid
		var a = map._add_actor(c, map.free_hex_near(Vector2i(int(ad["arrive"][0]), int(ad["arrive"][1]))), ad, int(ad.get("face", 4)))
		a.home = Vector2i(int(ad["x"]), int(ad["y"]))
		_take_new()
		if _st.has(a): _st[a]["i"] = -1

func _free(a) -> bool:
	return is_instance_valid(a) and not a.dead and not a.c.get("companion", false) and not a.c.get("unconscious", false) and not a.c.get("defeated", false)

func _aim(a, t: Dictionary) -> void:
	a.home = t["hex"]
	a.def["wander"] = int(t.get("r", 0))

func _arrive(a, t: Dictionary, quick := false) -> void:
	## quick: it sits or lies there already when it is first seen.
	var s: Dictionary = _st[a]
	s["state"] = String(t["do"])
	s["spot"] = t
	s["t"] = randf_range(5.0, 14.0)
	match String(t["do"]):
		"inside":
			a.teleport(t["in"])
			a.home = t["in"]
			a.visible = false
			a.c["inside"] = true
			s["door"] = t["hex"]
		"sleep":
			if a.settle("lie", int(t["face"]), t["at"], float(t.get("lift", 0.0)), quick, float(t.get("ahead", 3.0))):
				a.c["asleep"] = true
				s["m"] = 0.0
				if t.get("low", false): _part_grass(a, t["at"], int(t["face"]))
		"fire", "watch", "seat":
			var set_: Array = SITS if t.get("low", false) else CHAIRS
			var k: String = set_[randi() % set_.size()]
			if t["do"] == "watch" and k == "doze": k = "fire"
			if t.has("at"):
				var at: Vector2 = t["at"]
				if k == "back":
					at = _further(a, t)
					if at == Vector2.INF: k = "fire"; at = t["at"]
				a.settle(k, int(t["face"]), at, 0.0, quick)
				if t.get("low", false): _part_grass(a, at, int(t["face"]))
		"browse":
			a.turn_to(int(t["face"]))
			s["t"] = randf_range(14.0, 32.0)
		_:
			if t.has("look"): a.face_to(t["look"])
			elif int(t.get("face", -1)) >= 0 and int(t.get("r", 0)) == 0: a.turn_to(int(t["face"]))

func _further(a, t: Dictionary) -> Vector2:
	## Whoever leans back stretches the legs out, a metre of them: half a metre further from the fire than the other seats, or
	## the feet are in it. INF: no room for it there.
	var dir := Vector2.from_angle(int(t["face"]) * PI / 4.0)
	var at: Vector2 = t["at"] - dir * 0.55
	if not _open(at, a) or not _open(at - dir * 0.35, a): return Vector2.INF
	for f in fires:
		if (f["at"] as Vector2).distance_to(at) > 3.0: continue
		for b in f["beds"]:
			if b["by"] != null and is_instance_valid(b["by"]) and b["by"] != a and _across(at, false, 0, b["at"], int(b["face"])): return Vector2.INF
	return at

func night_line(a) -> String:
	## What somebody says who sits up by the fire while others sleep; "" by day, and for anybody who is not sitting.
	if a.rest == "" or a.rest == "lie": return ""
	var ks := kinds(a)
	var pool: Array = []
	for t: Dictionary in _talks:
		if t.get("alone", false) and ks.has(String(t.get("a", "any"))) and _in_hours(t): pool.append_array(t["lines"])
	return String(pool.pick_random()) if not pool.is_empty() else ""

func _in_hours(t: Dictionary) -> bool:
	if not t.has("from"): return true
	var h := hour()
	var from := float(t["from"])
	var to := float(t["to"])
	return (h >= from and h < to) if from < to else (h >= from or h < to)

func _wake(a, soft := true) -> void:
	a.c.erase("asleep")
	if a.c.get("inside", false):
		a.c.erase("inside")
		a.visible = true
		a.teleport(map.free_hex_near(_st[a].get("door", _st[a]["post"])))
	if a.rest != "": a.get_up(soft and not a.hostile_now)
	_leave(a)
	_st[a]["state"] = ""

func spoken_to(a) -> void:
	## map_view.talk(): who is asleep gets up for it, and stays up for a while.
	if not _st.has(a): return
	if a.rest == "lie":
		_wake(a)
		_st[a]["up"] = float(G.state["time"]) + 20.0
		a.bark(["What... what is it?", "Mh. This had better be important.", "I was asleep.", "Is it morning? It is not morning."][randi() % 4])
	elif a.rest in CHAIRS: a.settle("talk", -1, Vector2.INF)

func _process(dt: float) -> void:
	_t += dt
	_chat(dt)
	if _t < TICK: return
	var step := _t
	_t = 0.0
	if map == null or map.player == null: return
	if map.in_combat:
		party_up()
		for a in _st:
			if is_instance_valid(a) and (a.rest != "" or _st[a]["state"] != "") and not a.c.get("inside", false): _wake(a)
		_clock = float(G.state["time"])
		return
	if map.props.size() != _props_n: _find_fires()
	if map.actors.size() != _n: _take_new()
	_party_idle(step)
	_new_t -= step
	if _new_t <= 0.0:                                 # every few seconds: did a day change with what happened, did somebody arrive?
		_new_t = 5.0
		for a in _st:
			if is_instance_valid(a) and not (_st[a]["by"] as Dictionary).is_empty():
				var l := _which(_st[a]["by"])
				if l != _st[a]["list"]: _st[a]["list"] = l; _st[a]["i"] = -1
		_arrivals()
	var now := float(G.state["time"])
	if now - _clock > JUMP or now < _clock:
		for a in _st:
			if is_instance_valid(a) and not a.dead: _wake(a)
		settle_all()
		return
	_clock = now
	for a in _st.keys():
		if not is_instance_valid(a):
			_st.erase(a)
			continue
		if a.dead:
			_leave(a)
			_st.erase(a)
			continue
		if not _free(a): continue
		if absi(a.hex.x - map.player.hex.x) + absi(a.hex.y - map.player.hex.y) > AWAY:
			# far out of sight nobody walks: when the hour strikes they are simply where they should be
			if not a.moving and _index(_st[a]["list"]) != int(_st[a]["i"]) and not (a.hostile_now and a.aware): _place(a)
			continue
		_step(a, step, now)

func _step(a, dt: float, now: float) -> void:
	var s: Dictionary = _st[a]
	s["t"] = float(s["t"]) - dt
	if a.hostile_now and a.aware: return
	if a.rest == "lie" and _hears(a, s, dt): return
	if now < float(s.get("up", -1.0)): a.wander_t = 2.0; return
	if a.has_meta("wl_hold") or a.moving: return
	var i := _index(s["list"])
	var turn: bool = i != int(s["i"])
	# (the watch changes, the rain begins or ends: looked at every few seconds)
	if not turn and s["state"] != "" and float(s["t"]) > 0.0:
		if String(s["state"]) != "post" and String(s["state"]) != "stroll": a.wander_t = 5.0
		return
	var t := target(a)
	if t.is_empty():
		if turn and s["state"] != "": _wake(a)
		s["i"] = i
		s["t"] = 3.0
		return
	var same: bool = not turn and s["state"] == String(t["do"]) and (s["spot"] as Dictionary).get("hex") == t["hex"]
	if same:
		_carry_on(a, s, t)
		return
	if a.rest != "" or s["state"] != "":
		if a.rest != "" and not turn and s["state"] == "sleep" and a.hostile_now == false and t["do"] == "shelter" and (s["spot"] as Dictionary).has("lift"): return
		var keep: Dictionary = t.duplicate()
		_wake(a)
		if keep.has("by"):                              # the place it was just given stays its own
			for f in fires:
				for k in ["sits", "beds"]:
					for q in f[k]:
						if q["at"] == keep.get("at"): q["by"] = a
	s["i"] = i
	_aim(a, t)
	var hx: Vector2i = t["hex"]
	var r := int(t.get("r", 0))
	if map.hex_dist(a.hex, hx) <= r and (r > 0 or a.hex == hx):
		_arrive(a, t)
		return
	if float(s["t"]) > 0.0 and not turn: return
	var p: Array = map.find_path(a.hex, hx, a, 0)
	if p.is_empty() and map.hex_dist(a.hex, hx) <= 1:
		_arrive(a, t)
		return
	if p.is_empty():
		s["t"] = 6.0
		s["miss"] = int(s.get("miss", 0)) + 1
		if int(s["miss"]) >= 3: s["miss"] = 0; _arrive(a, {"do": "stand", "hex": a.hex, "face": a.facing})      # no way there: stays
		return
	a.speed = 4.4 if t["do"] == "shelter" else 2.5
	a.walk(p)
	s["t"] = 0.0
	s["state"] = ""

func _carry_on(a, s: Dictionary, t: Dictionary) -> void:
	## Another few seconds of the same.
	s["t"] = randf_range(6.0, 16.0)
	match String(t["do"]):
		"fire", "watch", "seat":
			if a.rest == "": _arrive(a, t)
			else:
				var set_: Array = SITS if t.get("low", false) else CHAIRS
				var k: String = set_[randi() % set_.size()]
				if a.rest == "back": k = "back"                       # it sits further from the fire than the others, and stays there
				elif k == "back" or (t["do"] == "watch" and k == "doze"): k = "fire"
				a.settle(k, -1, Vector2.INF)
		"work":
			if t.get("how", "") == "hit": a.play("melee")
			else: a.play("use")
			if String(t.get("how", "")) == "hit" and map.hex_dist(a.hex, map.player.hex) <= 14: Audio.sfx("hit_metal" if Audio.has_method("has_sfx") and Audio.has_sfx("hit_metal") else "pickup")
			s["t"] = randf_range(1.6, 4.5)
		"guard":
			s["leg"] = int(s.get("leg", 0)) + 1
			s["state"] = ""
			s["t"] = 0.0
		"browse":
			s["leg"] = int(s.get("leg", posmod(hash(a.id), 97))) + 1 + randi() % 2
			s["state"] = ""
			s["t"] = 0.0

func _hears(a, s: Dictionary, dt: float) -> bool:
	## Steps near somebody asleep. True: awake now.
	var px = map.ext.get("pathing")
	if px == null: return false
	var gain := 0.0
	if px._now - px._noise_t < 0.7 and px._noise_r > 0.0:
		var d := float(map.hex_dist(a.hex, px._noise_at))
		var r: float = px._noise_r * WAKE_K
		if d <= r: gain = 1.4 * (1.0 - d / (r + 1.0))
	s["m"] = clampf(float(s["m"]) + (gain * dt if gain > 0.0 else -0.1 * dt), 0.0, 1.0)
	if float(s["m"]) < 1.0: return false
	_wake(a)
	s["up"] = float(G.state["time"]) + 12.0
	a.float_text("?", Color("ffd24a"))
	a.face_hex(map.player.hex)
	return true

func _part_grass(a, at: Vector2, face: int) -> void:
	var fl = map.ext.get("flora")
	if fl == null: return
	var dir := Vector2.from_angle(face * PI / 4.0)
	var out: Array = []
	var here: Vector2 = MapView.w2s(at.x, at.y)
	for ch in fl._chunks:
		if not (ch["rect"] as Rect2).has_point(here): continue
		var tall = ch["tall"]
		if tall == null or not is_instance_valid(tall): continue
		if (tall.position if tall is Node2D else Vector2.ZERO) == Vector2.INF: continue
		for n in tall.get_children():
			var q: Vector2 = MapView.s2w(n.position) - at
			if absf(q.dot(dir)) < 1.35 and absf(q.dot(dir.orthogonal())) < 1.2 and n.visible:
				n.visible = false
				out.append(n)
	if not out.is_empty(): _hid[a] = (_hid.get(a, []) as Array) + out

# ---------------------------------------------------------------- the party
func resting(a) -> bool:
	## ext/companions.gd: this one is not called after the player right now.
	if not _party.has(a): return false
	return _party_bed or (a.rest != "" and map.hex_dist(a.hex, map.player.hex) <= 7)

func _party_folk() -> Array:
	return map.actors.filter(func(a): return is_instance_valid(a) and not a.dead and a.c.get("companion", false) and a.can_rest() and not a.c.get("unconscious", false) \
		and not (a.c.get("wait") is Dictionary) and map.hex_dist(a.hex, map.player.hex) <= 12)

static func _across(p: Vector2, lying: bool, face: int, at: Vector2, dir: int) -> bool:
	## Does somebody at p touch the bag that lies at `at`?
	var d := Vector2.from_angle(dir * PI / 4.0)
	var f := Vector2.from_angle(face * PI / 4.0)
	for u in ([-0.95, -0.4, 0.4, 0.95] if lying else [0.0]):
		var q := p + f * float(u) - at
		if absf(q.dot(d)) < 1.35 and absf(q.dot(d.orthogonal())) < 0.95: return true
	return false

func party_rest(at: Vector2, dir: int) -> void:
	## The player beds down at `at` (metres), the feet towards `dir`: those who travel along look for a place round the same
	## fire, or beside the player where there is none. The first of two or more sits up.
	party_up()
	_party_bed = true
	var rings: Array = []
	var f := fire_near(MapView.hex_at(at), 5)
	if not f.is_empty(): rings.append(f)
	rings.append({"id": "", "at": at, "all": [at], "open": true, "sits": [], "beds": [], "ready": false})      # and round the player, if there is no fire or no room left at it
	var folk := _party_folk()
	for i in folk.size():
		var a = folk[i]
		var up: bool = folk.size() > 1 and i == 0
		for r in rings:
			if not r["ready"]: _lay_out(r)
			var free: Array = (_watch_seats(r) if up else r["beds"]).filter(func(s): return not _across(s["at"], not up, int(s["face"]), at, dir) \
				and s.get("hex", Vector2i(-1, -1)) != map.player.hex and (r == f or _apart(s, not up)))
			var sp := _give(free, a)
			if sp.is_empty(): continue
			_party[a] = {"do": "fire" if up else "sleep", "spot": sp}
			_go_rest(a)
			break

func _apart(s: Dictionary, lying: bool) -> bool:
	## Is this place clear of everybody who has one already?
	for q in map.actors:
		if is_instance_valid(q) and not q.dead and q.rest != "" and _across(s["at"], lying, int(s["face"]), q._rest_at[1], int(q._rest_at[0]) if q.rest == "lie" else 0): return false
	for c in _party:
		var o: Dictionary = _party[c]["spot"]
		if o != s and _across(s["at"], lying, int(s["face"]), o["at"], int(o["face"])): return false
	return true

func _go_rest(a) -> void:
	var sp: Dictionary = _party[a]["spot"]
	if a.hex == sp["hex"]: return
	var p: Array = map.find_path(a.hex, sp["hex"], a, 0)
	a.speed = 4.4
	if not p.is_empty(): a.walk(p)

func party_settle() -> void:
	## The night falls: whoever is still on the way lies where they wanted to.
	for a in _party:
		if not is_instance_valid(a) or a.dead: continue
		var hx: Vector2i = _party[a]["spot"]["hex"]
		if a.moving: a.stop()
		if a.hex != hx and not map.is_blocked(hx) and not map.occ.has(hx): a.teleport(hx)
		_party_down(a, true)

func _party_down(a, quick := false) -> void:
	var sp: Dictionary = _party[a]["spot"]
	if a.settle("lie" if _party[a]["do"] == "sleep" else (["cross", "fire", "warm"][randi() % 3] if sp.get("low", false) else "lean"), int(sp["face"]), sp["at"], 0.0, quick) and sp.get("low", false):
		if not _hid.has(a): _part_grass(a, sp["at"], int(sp["face"]))

func party_up() -> void:
	_party_bed = false
	for a in _party:
		if is_instance_valid(a):
			a.get_up(true)
			a.pack_up()
			_leave(a)
	_party = {}

func _party_idle(step: float) -> void:
	## Whoever has a place walks there and sits or lies down. After dark a fire the player stops at is one to sit down by.
	var pl = map.player
	if pl.moving or pl.free_move or pl.sneaking: _still = 0.0
	else: _still += step
	for a in _party.keys():
		if not is_instance_valid(a) or a.dead:
			_party.erase(a)
			continue
		if a.moving: continue
		var there: bool = a.hex == _party[a]["spot"]["hex"]
		if a.rest == "" and there: _party_down(a)
		elif not _party_bed and (a.rest == "" or not there):      # got up and walked on after the player
			_leave(a)
			_party.erase(a)
	if _party_bed or _still < 7.0 or (hour() < EVENING and hour() >= MORNING): return
	var f := fire_near(pl.hex, 4)
	if f.is_empty(): return
	if not f["ready"]: _lay_out(f)
	for a in _party_folk():
		if _party.has(a) or a.moving: continue
		var sp := _give((f["sits"] as Array).filter(func(s): return (s["at"] as Vector2).distance_to(MapView.hex_center(pl.hex)) > 0.8), a)
		if sp.is_empty(): continue
		_party[a] = {"do": "fire", "spot": sp}
		_go_rest(a)

# ---------------------------------------------------------------- talking
func chatter() -> Dictionary:
	return _talk

func _chat(dt: float) -> void:
	if not _talk.is_empty():
		var a = _talk["a"]
		var b = _talk["b"]
		if not is_instance_valid(a) or not is_instance_valid(b) or map.in_combat or not _talks_now(a) or not _talks_now(b) or a.moving or b.moving:
			_talk = {}
			return
		_talk["t"] = float(_talk["t"]) - dt
		if float(_talk["t"]) > 0.0: return
		var i := int(_talk["i"])
		var lines: Array = _talk["lines"]
		if i >= lines.size():
			_talk = {}
			return
		var who = a if i % 2 == 0 else b
		who.bark_t = 0.0
		who.bark(String(lines[i]))
		if who.rest in CHAIRS: who.settle("talk", -1, Vector2.INF)
		elif map.ext.has("trade"): map.ext["trade"].speaks(who, 2.0 + String(lines[i]).length() * 0.03)
		_talk["i"] = i + 1
		_talk["t"] = 2.2 + String(lines[i]).length() * 0.035
		map._bark_cd = 9.0
		return
	_talk_t -= dt
	if _talk_t > 0.0 or map == null or map.player == null or map.in_combat: return
	_talk_t = randf_range(9.0, 17.0)
	begin_talk()

func _talks_now(a) -> bool:
	return not a.dead and not a.aware and a.rest != "lie" and not a.c.get("inside", false) and not a.c.get("asleep", false) and not a.c.get("companion", false)

func begin_talk() -> bool:
	## Two who are near each other and near the player begin to talk. False: nobody, or nothing to say.
	var near: Array = []
	for a in map.actors:
		if a == map.player or a.moving or not (a.c.get("tags", []) as Array).has("human") or not _talks_now(a): continue
		if map.hex_dist(a.hex, map.player.hex) <= 11 and map.los(a.hex, map.player.hex): near.append(a)
	near.shuffle()
	for a in near:
		for b in near:
			if a == b or map.hex_dist(a.hex, b.hex) > 4 or a.hostile_now != b.hostile_now or not map.los(a.hex, b.hex): continue
			var k := _pick(a, b)
			if k < 0: continue
			_said[k] = float(G.state["time"])
			_talk = {"a": a, "b": b, "lines": _talks[k]["lines"], "i": 0, "t": 0.0}
			if a.rest == "" and b.rest == "":
				a.face_hex(b.hex)
				b.face_hex(a.hex)
			return true
	return false

static func kinds(a) -> Array:
	## What smalltalk.json calls this one: its id, its template, its team and what it looks like.
	var sp := String(a.c.get("sprite", ""))
	var out := ["any", String(a.id), String(a.c.get("tpl", "")), String(a.c.get("team", ""))]
	out.append({"tp_raider": "raider", "tp_soldier": "soldier", "tp_merchant": "trader", "tp_cultist": "pilgrim", "tp_scientist": "scholar"}.get(sp, "folk"))
	return out

func _pick(a, b) -> int:
	var ka := kinds(a)
	var kb := kinds(b)
	var pool: Array = []
	var now := float(G.state["time"])
	for i in _talks.size():
		var t: Dictionary = _talks[i]
		if t.get("alone", false): continue
		if _said.has(i) and now - float(_said[i]) < 1440.0: continue
		if not ka.has(String(t.get("a", "any"))) or not kb.has(String(t.get("b", "any"))): continue
		if t.get("hostile", false) != a.hostile_now: continue
		if t.get("fire", false) and not (a.rest in SITS or b.rest in SITS): continue
		if (String(t["map"]) != String(map.id)) if t.has("map") else bool(map.def.get("own_talk", false)): continue
		if t.has("weather") and not (t["weather"] as Array).has(String(map.weather)): continue
		if not _in_hours(t): continue
		if t.has("if") and not G.eval(t["if"]): continue
		for n in int(t.get("w", 1)): pool.append(i)
	return pool[randi() % pool.size()] if not pool.is_empty() else -1
