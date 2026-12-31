extends RefCounted
## Dungeon events, traps and rewards (agent A20). No class_name: load by path.
##   const DunEvents = preload("res://scripts/systems/dungeon_events.gd")
##   DunEvents.decorate(def, rng, spec)      called by DunGen.build() at its end: adds traps, events and a locked cache
##   DunEvents.check(def) -> Array[String]   problems of a decorated definition (reachability, free tiles, ids); [] = fine
##   DunEvents.reward(tier, theme, boss)     item instances of one dungeon reward (tier table + theme + perk weapon + maybe a unique)
##   DunEvents.grant(tier, theme, into)      gives that reward to the player, or puts it into the container being opened
##   DunEvents.trap_def(trap, tier)          full parameters of a trap prop;  notice_score / disarm_skill / disarm_chance
## Run time (noticing, springing and disarming traps, hunters, the follower): scripts/world/ext/events.gd.
## Data: data/dungeon_events.json, data/loot/dungeon.json, data/items/dungeon.json.
##
## What decorate() writes into the definition:
##   props     traps {id "detN", x, y, solid false, trap {kind, tier, ev?, rubble?}}, the cache "deN_cache", key box, alarm relay, rubble
##   actors    "deN_surv" (survivor), "deN_riv0..2" (rival scavengers, team de_rivals), "deN_keeper" (carries the cache key)
##   triggers  "deN" -> dun_event('ambush' | 'stalk', 'deN')
##   def["de"] {tier, theme, events {deN: {kind, ...}}}   read by the map extension
## Nothing it adds can cut a room off: every tile it blocks is tested first (see _can_block).

const DATA_PATH := "res://data/dungeon_events.json"
const AVOID_KINDS := ["boss", "secret", "entry", "start", "stairs", "exit", "vault"]
const TRAP_GAP := 5                     # hexes between two traps
const RareWeapons = preload("res://scripts/systems/rare_weapons.gd")
static var _data := {}

static func data() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json(DATA_PATH, {})
		if d is Dictionary: _data = d
	return _data

# ================================================================ small helpers
static func nb(t: Vector2i) -> Array: return Grid.nb(t)
static func hdist(a: Vector2i, b: Vector2i) -> int: return Grid.hdist(a, b)

static func mine(id: String) -> bool:
	## Ids this module hands out: "det<N>" (traps, their rubble) and "de<N>_..." (everything that belongs to an event).
	if id.begins_with("det"): return id.length() > 3 and id.substr(3, 1).is_valid_int()
	return id.begins_with("de") and id.length() > 2 and id.substr(2, 1).is_valid_int()

static func _pick(rng: RandomNumberGenerator, arr: Array):
	if arr.is_empty(): return null
	return arr[rng.randi_range(0, arr.size() - 1)]

static func _wpick(rng: RandomNumberGenerator, table: Array):
	## table: [[value, weight], ...]; rng null = global randomness
	var total := 0.0
	for e in table: total += float(e[1])
	if total <= 0.0: return null
	var r := (rng.randf() if rng != null else randf()) * total
	for e in table:
		r -= float(e[1])
		if r <= 0.0: return e[0]
	return table[table.size() - 1][0]

static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

static func _range(rng: RandomNumberGenerator, v) -> int:
	if v is Array and v.size() >= 2: return rng.randi_range(int(v[0]), int(v[1]))
	return int(v)

static func tier_data(tier: int) -> Dictionary:
	return data().get("tiers", {}).get(str(clampi(tier, 1, 5)), {})

static func theme_data(theme: String) -> Dictionary:
	var th: Dictionary = data().get("themes", {})
	return th.get(theme, th.get("bunker", {}))

# ================================================================ the walkable grid of a definition
class Grid:
	var w := 0
	var h := 0
	var solid := PackedByteArray()      # 1 = nobody can stand here (void, water, wall, solid prop)
	var used := {}                      # Vector2i -> true: tile holds something already (prop, actor, spawn, exit, trap)
	var doors := {}                     # Vector2i -> true
	var keep := {}                      # Vector2i -> true: must stay walkable (from gen.keep)

	static func nb(t: Vector2i) -> Array:
		var o := t.y & 1
		return [Vector2i(t.x + 1, t.y), Vector2i(t.x - 1, t.y), Vector2i(t.x - 1 + o, t.y - 1), Vector2i(t.x + o, t.y - 1), Vector2i(t.x - 1 + o, t.y + 1), Vector2i(t.x + o, t.y + 1)]

	static func hdist(a: Vector2i, b: Vector2i) -> int:
		var ax := a.x - (a.y - (a.y & 1)) / 2
		var bx := b.x - (b.y - (b.y & 1)) / 2
		var dx := ax - bx
		var dz := a.y - b.y
		return maxi(maxi(absi(dx), absi(dz)), absi(dx + dz))

	static func _mine(id: String) -> bool:
		if id.begins_with("det"): return id.length() > 3 and id.substr(3, 1).is_valid_int()
		return id.begins_with("de") and id.length() > 2 and id.substr(2, 1).is_valid_int()

	func setup(def: Dictionary, skip_mine := false) -> void:
		w = int(def.get("w", 0)); h = int(def.get("h", 0))
		solid.resize(w * h); solid.fill(0)
		var gen = def.get("gen")
		if gen is Dictionary and w > 0:         # tiles the generator wants kept walkable (door fronts, ways through rooms)
			for i in gen.get("keep", []): keep[Vector2i(int(i) % w, int(i) / w)] = true
		var fk: Dictionary = def.get("floor_key", {})
		var rows: Array = def.get("floor", [])
		var wk: Dictionary = def.get("wall_key", {})
		var wrows: Array = def.get("walls", [])
		for y in h:
			var row: String = rows[y] if y < rows.size() else ""
			var wrow: String = wrows[y] if y < wrows.size() else ""
			for x in w:
				var ft: String = fk.get(row[x] if x < row.length() else " ", "")
				if ft == "" or ft == "water" or ft == "toxic_deep": solid[y * w + x] = 1
				elif x < wrow.length() and String(wk.get(wrow[x], "")) != "": solid[y * w + x] = 1
		var man: Dictionary = DB.manifests.get("props", {})
		for pd in def.get("props", []):
			if skip_mine and _mine(String(pd.get("id", ""))): continue
			var t := Vector2i(int(pd.get("x", 0)), int(pd.get("y", 0)))
			if pd.has("door"):
				doors[t] = true
				if inside(t): solid[t.y * w + t.x] = 0
				used[t] = true
				continue
			var name := String(pd.get("prop", ""))
			var dflt: Dictionary = DB.props.get(name, {})
			var flat: bool = pd.get("flat", false)
			var is_solid: bool = pd.get("solid", dflt.get("solid", not flat)) and name != ""
			if int(pd.get("r", 0)) == 1 and man.has(name + "_r"): name += "_r"
			var size: Array = man.get(name, {}).get("size", [1, 1])
			for dy in int(size[1]):
				for dx in int(size[0]):
					var q := Vector2i(t.x + dx, t.y + dy)
					if not inside(q): continue
					used[q] = true
					if is_solid: solid[q.y * w + q.x] = 1
		for ad in def.get("actors", []):
			if skip_mine and _mine(String(ad.get("id", ""))): continue
			used[Vector2i(int(ad.get("x", 0)), int(ad.get("y", 0)))] = true
		var sp: Dictionary = def.get("spawns", {})
		for k in sp:
			var s := Vector2i(int(sp[k][0]), int(sp[k][1]))
			used[s] = true
			for n in nb(s): used[n] = true
		for e in def.get("exits", []):
			for dy in int(e.get("h", 1)):
				for dx in int(e.get("w", 1)): used[Vector2i(int(e["x"]) + dx, int(e["y"]) + dy)] = true

	func inside(t: Vector2i) -> bool: return t.x >= 0 and t.y >= 0 and t.x < w and t.y < h
	func walk(t: Vector2i) -> bool: return inside(t) and solid[t.y * w + t.x] == 0
	func is_free(t: Vector2i) -> bool: return walk(t) and not used.has(t)
	func block(t: Vector2i) -> void:
		if inside(t): solid[t.y * w + t.x] = 1
		used[t] = true

	func flood(from: Vector2i) -> Dictionary:
		var seen := {}
		if not walk(from): return seen
		seen[from] = true
		var q: Array = [from]
		var i := 0
		while i < q.size():
			var cur: Vector2i = q[i]
			i += 1
			for n in nb(cur):
				if seen.has(n) or not walk(n): continue
				seen[n] = true
				q.append(n)
		return seen

	func can_block(t: Vector2i) -> bool:
		## True when making `t` solid cannot separate anything: all walkable neighbours of `t` still reach each other
		## without `t` inside a small neighbourhood. Conservative (a long way round counts as "no") and cheap.
		if not walk(t) or doors.has(t) or keep.has(t): return false
		var ns: Array = []
		for n in nb(t):
			if doors.has(n): return false          # never stand anything in front of a door
			if walk(n): ns.append(n)
		if ns.size() <= 1: return ns.size() == 1    # a dead-end tile: blocking it strands nothing
		var seen := {ns[0]: true}
		var q: Array = [ns[0]]
		var i := 0
		while i < q.size() and seen.size() < 90:
			var cur: Vector2i = q[i]
			i += 1
			for n in nb(cur):
				if n == t or seen.has(n) or not walk(n): continue
				if hdist(n, t) > 4: continue
				seen[n] = true
				q.append(n)
		for n in ns:
			if not seen.has(n): return false
		return true

# ================================================================ decorate
static func decorate(def: Dictionary, rng: RandomNumberGenerator, spec: Dictionary) -> void:
	var gen: Dictionary = def.get("gen", {})
	var rooms: Array = gen.get("rooms", [])
	if rooms.is_empty() or data().is_empty(): return
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = int(spec.get("seed", 1)) * 7919 + 17
	var tier := clampi(int(spec.get("danger", 1)), 1, 5)
	var theme := String(spec.get("theme", "bunker"))
	var g := Grid.new()
	g.setup(def)
	var S := {"def": def, "rng": rng, "spec": spec, "g": g, "gen": gen, "rooms": rooms, "tier": tier, "theme": theme,
		"td": tier_data(tier), "th": theme_data(theme), "n": 0, "tn": 0, "events": {}, "taken": {}, "traps": [], "door_tiles": []}
	for d in gen.get("doors", []): S["door_tiles"].append(Vector2i(int(d[0]), int(d[1])))
	for pd in def.get("props", []):
		if pd.has("door"):
			var dt := Vector2i(int(pd["x"]), int(pd["y"]))
			if not S["door_tiles"].has(dt): S["door_tiles"].append(dt)
	var main: Array = gen.get("main_path", [])
	var boss := String(spec.get("boss", "")) != ""
	var avoid := {}
	for i in rooms.size():
		var kind := String(rooms[i].get("kind", ""))
		for a in AVOID_KINDS:
			if kind.find(a) >= 0: avoid[i] = true
	if main.size() > 0: avoid[int(main[0])] = true                      # the room the party arrives in
	if boss and main.size() > 1: avoid[int(main[main.size() - 1])] = true  # the boss keeps its room to itself
	for si in gen.get("secret", []): avoid[int(si)] = true              # hidden rooms stay as their maker left them
	if gen.get("boss") is Dictionary: avoid[int(gen["boss"].get("room", -1))] = true
	for k in ["entry", "exit"]:
		if gen.has(k) and (gen[k] is int or gen[k] is float): avoid[int(gen[k])] = true
	S["avoid"] = avoid
	# ---- events: a few different ones per level, chosen by weight
	var want := _range(rng, S["td"].get("events", [1, 2]))
	var table: Array = []
	var evd: Dictionary = data().get("events", {})
	for k in ["survivor", "rivals", "cache", "ambush", "alarm", "collapse", "stalker"]:
		table.append([k, float(evd.get(k, {}).get("weight", 1))])
	var chosen: Array = []
	if spec.get("de_events") is Array:      # the author of the level asks for exactly these events
		for k in spec["de_events"]: chosen.append(String(k))
		want = 0
	while chosen.size() < want and table.size() > 0:
		var k = _wpick(rng, table)
		chosen.append(k)
		for e in table:
			if e[0] == k:
				table.erase(e); break
	# people first: a survivor or a rival crew may hold the key of the cache
	for k in ["survivor", "rivals", "cache", "ambush", "alarm", "collapse", "stalker"]:
		if not chosen.has(k): continue
		match k:
			"survivor": _ev_survivor(S)
			"rivals": _ev_rivals(S)
			"cache": _ev_cache(S)
			"ambush": _ev_ambush(S)
			"alarm": _ev_alarm(S)
			"collapse": _ev_collapse(S)
			"stalker": _ev_stalker(S)
	_place_traps(S)
	def["de"] = {"tier": tier, "theme": theme, "events": S["events"], "traps": S["traps"].size()}

static func _eid(S: Dictionary) -> String:
	S["n"] = int(S["n"]) + 1
	return "de%d" % int(S["n"])

static func _props(S: Dictionary) -> Array:
	if not S["def"].has("props"): S["def"]["props"] = []
	return S["def"]["props"]

static func _actors(S: Dictionary) -> Array:
	if not S["def"].has("actors"): S["def"]["actors"] = []
	return S["def"]["actors"]

static func _room_rect(room: Dictionary) -> Rect2i:
	return Rect2i(int(room.get("x", 0)), int(room.get("y", 0)), maxi(1, int(room.get("w", 1))), maxi(1, int(room.get("h", 1))))

static func _room_of(S: Dictionary, t: Vector2i) -> int:
	var rooms: Array = S["rooms"]
	for i in rooms.size():
		if _room_rect(rooms[i]).has_point(t): return i
	return -1

static func _room_free(S: Dictionary, ri: int) -> Array:
	## Free tiles of a room (nothing on them, not in front of a door), in reading order.
	var out: Array = []
	var g: Grid = S["g"]
	var r := _room_rect(S["rooms"][ri])
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			if not g.is_free(t): continue
			var near_door := false
			for n in nb(t):
				if g.doors.has(n): near_door = true
			if not near_door: out.append(t)
	return out

static func _rooms(S: Dictionary, kind: String, min_free := 4) -> Array:
	## Room indices of one kind ("dead", "side", "main") that are still unused by an event and large enough; shuffled.
	var gen: Dictionary = S["gen"]
	var main: Array = gen.get("main_path", [])
	var dead: Array = gen.get("dead_ends", [])
	var out: Array = []
	for i in S["rooms"].size():
		if S["avoid"].has(i) or S["taken"].has(i): continue
		var is_main := main.has(i) or main.has(float(i))
		var is_dead := dead.has(i) or dead.has(float(i))
		if kind == "dead" and not is_dead: continue
		if kind == "main" and not is_main: continue
		if kind == "side" and (is_main or is_dead): continue
		if _room_free(S, i).size() < min_free: continue
		out.append(i)
	_shuffle(S["rng"], out)
	return out

static func _first_room(S: Dictionary, kinds: Array, min_free := 4) -> int:
	for k in kinds:
		var r := _rooms(S, k, min_free)
		if r.size() > 0: return int(r[0])
	return -1

static func _spot(S: Dictionary, ri: int, far_from_doors := true, taken: Array = []) -> Vector2i:
	## A tile in the room that can be blocked without cutting anything off; prefers the far corner or a random one.
	var g: Grid = S["g"]
	var cand := _room_free(S, ri)
	if cand.is_empty(): return Vector2i(-1, -1)
	var r := _room_rect(S["rooms"][ri])
	var doors: Array = []
	for d in S["door_tiles"]:
		if r.grow(1).has_point(d): doors.append(d)
	if far_from_doors and doors.size() > 0:
		cand.sort_custom(func(a, b):
			var da := 999
			var db := 999
			for d in doors:
				da = mini(da, hdist(a, d)); db = mini(db, hdist(b, d))
			if da != db: return da > db
			return a.y * 1000 + a.x < b.y * 1000 + b.x)
	else:
		_shuffle(S["rng"], cand)
	for t in cand:
		if taken.has(t): continue
		var close := false
		for o in taken:
			if hdist(o, t) < 2: close = true
		if close: continue
		if g.can_block(t): return t
	return Vector2i(-1, -1)

static func _enemy_tpls(S: Dictionary, n: int) -> Array:
	var pool: Array = []
	for e in S["spec"].get("enemies", []):
		if DB.actors.has(String(e)): pool.append(String(e))
	if pool.is_empty():
		for e in S["th"].get("enemies", []):
			if DB.actors.has(String(e)): pool.append(String(e))
	var out: Array = []
	for i in n:
		if pool.is_empty(): break
		out.append(_pick(S["rng"], pool))
	return out

static func _prop_id(name: String, fallback: String) -> String:
	return name if DB.manifests.get("props", {}).has(name) else fallback

# ---------------------------------------------------------------- the events
static func _ev_survivor(S: Dictionary) -> void:
	var ri := _first_room(S, ["dead", "side"], 4)
	if ri < 0: return
	var t := _spot(S, ri)
	if t.x < 0: return
	var eid := _eid(S)
	var rng: RandomNumberGenerator = S["rng"]
	var ed: Dictionary = data().get("events", {}).get("survivor", {})
	var tpls: Array = []
	for tp in S["th"].get("survivor", ["de_survivor_m"]):
		if DB.actors.has(String(tp)): tpls.append(String(tp))
	if tpls.is_empty(): return
	var state: String = _pick(rng, ["hurt", "hurt", "pinned", "snared"])
	S["g"].block(t)
	S["taken"][ri] = true
	_actors(S).append({"id": eid + "_surv", "tpl": _pick(rng, tpls), "x": t.x, "y": t.y, "name": _pick(rng, ed.get("names", ["Trapped scavenger"])),
		"dialogue": "de_survivor", "team": "neutral", "ai": "civilian"})
	S["events"][eid] = {"kind": "survivor", "room": ri, "state": state, state: true, "med": 25 + int(S["tier"]) * 8}

static func _ev_rivals(S: Dictionary) -> void:
	if not DB.actors.has("de_rival_boss") or not DB.actors.has("de_rival"): return
	var ri := _first_room(S, ["side", "main", "dead"], 9)
	if ri < 0: return
	var rng: RandomNumberGenerator = S["rng"]
	var ed: Dictionary = data().get("events", {}).get("rivals", {})
	var spots: Array = []
	for i in 3:
		var t := _spot(S, ri, false, spots)
		if t.x < 0: break
		spots.append(t)
		S["g"].block(t)
	if spots.size() < 2: return
	var eid := _eid(S)
	S["taken"][ri] = true
	for i in spots.size():
		var a := {"id": "%s_riv%d" % [eid, i], "tpl": "de_rival_boss" if i == 0 else "de_rival", "x": spots[i].x, "y": spots[i].y, "team": "de_rivals",
			"name": _pick(rng, ed.get("names", ["Scavenger boss"]) if i == 0 else ed.get("crew", ["Scavenger"]))}
		if i == 0: a["dialogue"] = "de_rivals"
		_actors(S).append(a)
	# their lamp, on a free tile next to the boss (it blocks nothing)
	for n in nb(spots[0]):
		if S["g"].is_free(n):
			_props(S).append({"id": eid + "_lamp", "prop": _prop_id("w_lantern", "lamp_floor"), "x": n.x, "y": n.y, "solid": false})
			S["g"].used[n] = true
			break
	S["events"][eid] = {"kind": "rivals", "room": ri, "n": spots.size(), "price": 20 + int(S["tier"]) * 15, "talk": 35 + int(S["tier"]) * 9}

static func _ev_cache(S: Dictionary) -> void:
	var ri := _first_room(S, ["dead", "side", "main"], 3)
	if ri < 0: return
	var t := _spot(S, ri)
	if t.x < 0: return
	var eid := _eid(S)
	var rng: RandomNumberGenerator = S["rng"]
	var g: Grid = S["g"]
	var ed: Dictionary = data().get("events", {}).get("cache", {})
	var tier := int(S["tier"])
	var sprite := "footlocker"
	var opts: Array = []
	for c in S["th"].get("cache", []):
		if DB.manifests.get("props", {}).has(String(c)): opts.append(String(c))
	if opts.size() > 0: sprite = _pick(rng, opts)
	g.block(t)
	S["taken"][ri] = true
	_props(S).append({"id": eid + "_cache", "prop": sprite, "x": t.x, "y": t.y, "name": _pick(rng, ed.get("names", ["Sealed cache"])), "desc": ed.get("desc", ""),
		"container": {"loot": "de_cache_t%d" % tier, "lock": int(S["td"].get("lock", 40)), "key": "de_cache_key"},
		"use": ["dun_reward(%d, '%s', true)" % [tier, String(S["theme"])], "has_item('de_cache_key') and take('de_cache_key')"]})
	var ev := {"kind": "cache", "room": ri, "prop": eid + "_cache", "key": "lock"}
	# a trap on the way to it, more often than not
	if rng.randf() < 0.7:
		var front: Array = []
		for n in nb(t):
			if g.is_free(n): front.append(n)
		if front.size() > 0:
			var kinds: Array = []
			for e in S["th"].get("traps", []):
				if not ["ceiling", "alarm"].has(String(e[0])): kinds.append(e)
			var k = _wpick(rng, kinds)
			if k != null: _add_trap(S, _pick(rng, front), String(k), {})
	# where the key is: with people who are here anyway, on an enemy, or in a forgotten kit
	var holder := ""
	for e in S["events"]:
		if ["survivor", "rivals"].has(S["events"][e]["kind"]): holder = e
	if holder != "":
		S["events"][holder]["key"] = true
		ev["key"] = holder
	else:
		var kr := _first_room(S, ["side", "main", "dead"], 3)
		var kt := _spot(S, kr, false) if kr >= 0 else Vector2i(-1, -1)
		if kt.x >= 0:
			var tp := _enemy_tpls(S, 1)
			if tp.size() > 0 and rng.randf() < 0.55:
				g.block(kt)
				_actors(S).append({"id": eid + "_keeper", "tpl": tp[0], "x": kt.x, "y": kt.y,
					"on_death": ["say('%s', 'loot')" % String(_pick(rng, ed.get("key_holder", ["A key."]))).replace("'", "\\'"), "give('de_cache_key')"]})
				ev["key"] = "keeper"
			else:
				g.block(kt)
				_props(S).append({"id": eid + "_kit", "prop": _prop_id("w_crate_broken", "crate"), "x": kt.x, "y": kt.y, "name": "Abandoned kit", "desc": ed.get("key_box", ""),
					"container": {"items": [["de_cache_key", 1], ["de_scav_map", 1]], "loot": "de_survivor_pack"}})
				ev["key"] = "kit"
	S["events"][eid] = ev

static func _ev_ambush(S: Dictionary) -> void:
	var ri := _first_room(S, ["main", "side"], 8)
	if ri < 0: return
	var rng: RandomNumberGenerator = S["rng"]
	var n := _range(rng, S["td"].get("enemies", [2, 3]))
	var tpls := _enemy_tpls(S, n)
	if tpls.is_empty(): return
	var cand := _room_free(S, ri)
	_shuffle(rng, cand)
	var pts: Array = []
	for t in cand:
		if pts.size() >= tpls.size(): break
		var ok := true
		for p in pts:
			if hdist(Vector2i(int(p[0]), int(p[1])), t) < 2: ok = false
		if ok: pts.append([t.x, t.y])
	if pts.is_empty(): return
	var eid := _eid(S)
	S["taken"][ri] = true
	var r := _room_rect(S["rooms"][ri])
	if r.size.x >= 5 and r.size.y >= 5: r = r.grow(-1)
	if not S["def"].has("triggers"): S["def"]["triggers"] = []
	S["def"]["triggers"].append({"id": eid, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "do": ["dun_event('ambush', '%s')" % eid]})
	S["events"][eid] = {"kind": "ambush", "room": ri, "pts": pts, "tpls": tpls.slice(0, pts.size()), "warn": 45 + int(S["tier"]) * 8}

static func _ev_alarm(S: Dictionary) -> void:
	var rng: RandomNumberGenerator = S["rng"]
	var g: Grid = S["g"]
	var main: Array = S["gen"].get("main_path", [])
	if main.size() < 3: return
	var n := _range(rng, S["td"].get("enemies", [2, 3]))
	var tpls := _enemy_tpls(S, n)
	if tpls.is_empty(): return
	# the line: in front of a door of a room further down the main path, else anywhere in such a room
	var spot := Vector2i(-1, -1)
	var room := -1
	var order: Array = []
	for i in range(1, main.size()): order.append(int(main[i]))
	_shuffle(rng, order)
	for ri in order:
		if S["avoid"].has(ri): continue
		var r := _room_rect(S["rooms"][ri]).grow(1)
		var fronts: Array = []
		for d in S["door_tiles"]:
			if not r.has_point(d): continue
			for nn in nb(d):
				if g.is_free(nn) and _trap_ok(S, nn): fronts.append(nn)
		if fronts.is_empty():
			for t in _room_free(S, ri):
				if _trap_ok(S, t): fronts.append(t)
		if fronts.size() > 0:
			spot = _pick(rng, fronts); room = ri
			break
	if spot.x < 0: return
	var eid := _eid(S)
	var mode := String(S["th"].get("alarm", "rattle"))
	var sp: Dictionary = S["def"].get("spawns", {})
	var from = sp.get("from_up", sp.get("default", [spot.x, spot.y]))
	var ev := {"kind": "alarm", "mode": mode, "room": room, "tpls": tpls, "spawn": [int(from[0]), int(from[1])], "panel": "", "dc": 30 + int(S["tier"]) * 9}
	_add_trap(S, spot, "alarm", {"ev": eid})
	if mode == "siren":
		# the relay that the line is wired to: in the room before, so that a careful visitor finds it first
		var idx := main.find(room)
		if idx < 0: idx = main.find(float(room))
		var pr := int(main[maxi(0, idx - 1)])
		var pt := _spot(S, pr, false) if not S["avoid"].has(pr) or idx <= 1 else Vector2i(-1, -1)
		if pt.x >= 0:
			var ed: Dictionary = data().get("events", {}).get("alarm", {})
			g.block(pt)
			_props(S).append({"id": eid + "_relay", "prop": _prop_id("fuse_box", "lever_panel"), "x": pt.x, "y": pt.y, "name": ed.get("panel_name", "Alarm relay"),
				"desc": ed.get("panel_desc", ""), "use": ["dun_event('alarm_off', '%s')" % eid]})
			ev["panel"] = eid + "_relay"
	S["events"][eid] = ev

static func _ev_collapse(S: Dictionary) -> void:
	var rng: RandomNumberGenerator = S["rng"]
	var g: Grid = S["g"]
	var ri := _first_room(S, ["main", "side", "dead"], 6)
	if ri < 0: return
	var cand := _room_free(S, ri)
	_shuffle(rng, cand)
	for t in cand:
		if not _trap_ok(S, t): continue
		var eid := _eid(S)
		var rubble := _rubble(S, eid, t, true)
		_add_trap(S, t, "ceiling", {"ev": eid, "rubble": rubble})
		S["events"][eid] = {"kind": "collapse", "room": ri, "rubble": rubble}
		return

static func _rubble(S: Dictionary, eid: String, t: Vector2i, with_pack: bool) -> Array:
	## Up to three rubble props around the tile; each is only allowed where it cuts nothing off. They exist in the
	## definition from the start but only appear once the roof has come down (prop key "if").
	var g: Grid = S["g"]
	var rng: RandomNumberGenerator = S["rng"]
	var sprites: Array = []
	for s in S["th"].get("rubble", ["rubble_pile"]):
		var me: Dictionary = DB.manifests.get("props", {}).get(String(s), {})
		var size: Array = me.get("size", [1, 1])
		if not me.is_empty() and int(size[0]) == 1 and int(size[1]) == 1: sprites.append(String(s))
	if sprites.is_empty(): sprites = ["rubble_pile"]
	var ns: Array = nb(t)
	_shuffle(rng, ns)
	var out: Array = []
	for n in ns:
		if out.size() >= 3: break
		if not g.is_free(n) or not g.can_block(n): continue
		var pid := "%s_r%d" % [eid, out.size()]
		var pd := {"id": pid, "prop": _pick(rng, sprites), "x": n.x, "y": n.y, "solid": true, "if": "dun('%s')" % pid, "name": "Roof fall", "desc": "What the ceiling was, a moment ago."}
		if with_pack and out.is_empty():
			pd["name"] = "Buried pack"
			pd["desc"] = data().get("events", {}).get("collapse", {}).get("dug", "")
			pd["container"] = {"loot": "de_rubble"}
		g.block(n)
		_props(S).append(pd)
		out.append(pid)
	return out

static func _ev_stalker(S: Dictionary) -> void:
	var main: Array = S["gen"].get("main_path", [])
	if main.size() < 4: return
	var tpl := String(S["th"].get("stalker", "de_stalker"))
	if not DB.actors.has(tpl): return
	var ri := int(main[1 + (S["rng"] as RandomNumberGenerator).randi_range(0, 1)])
	var r := _room_rect(S["rooms"][ri])
	var eid := _eid(S)
	if not S["def"].has("triggers"): S["def"]["triggers"] = []
	S["def"]["triggers"].append({"id": eid, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "stop": false, "do": ["dun_event('stalk', '%s')" % eid]})
	S["events"][eid] = {"kind": "stalker", "room": ri, "tpl": tpl, "beast": tpl == "de_stalker", "dc": 35 + int(S["tier"]) * 9, "gap": 16 + (S["rng"] as RandomNumberGenerator).randi_range(0, 8)}

# ---------------------------------------------------------------- traps
static func _trap_ok(S: Dictionary, t: Vector2i) -> bool:
	var g: Grid = S["g"]
	if not g.is_free(t): return false
	for o in S["traps"]:
		if hdist(o, t) < TRAP_GAP: return false
	var sp: Dictionary = S["def"].get("spawns", {})
	for k in sp:
		if hdist(Vector2i(int(sp[k][0]), int(sp[k][1])), t) < 4: return false
	var ri := _room_of(S, t)
	if ri >= 0 and S["avoid"].has(ri): return false
	return true

static func _add_trap(S: Dictionary, t: Vector2i, kind: String, extra: Dictionary) -> String:
	S["tn"] = int(S["tn"]) + 1
	var pid := "det%d" % int(S["tn"])
	var td: Dictionary = data().get("traps", {}).get(kind, {})
	var trap := {"kind": kind, "tier": int(S["tier"]), "luck": (S["rng"] as RandomNumberGenerator).randi_range(-8, 8)}
	trap.merge(extra, true)
	_props(S).append({"id": pid, "x": t.x, "y": t.y, "solid": false, "name": td.get("name", kind.capitalize()), "trap": trap})
	S["traps"].append(t)
	S["g"].used[t] = true
	return pid

static func _place_traps(S: Dictionary) -> void:
	var rng: RandomNumberGenerator = S["rng"]
	var g: Grid = S["g"]
	var want := clampi(int(round(S["rooms"].size() * float(S["td"].get("traps", 0.2)))), 1, 14)
	if S["spec"].has("de_traps"): want = clampi(int(S["spec"]["de_traps"]), 0, 40)      # asked for by the level's author
	# candidates: the tile in front of a door, and corridor tiles
	var fronts: Array = []
	for d in S["door_tiles"]:
		for n in nb(d):
			if g.is_free(n) and not fronts.has(n): fronts.append(n)
	var corr: Array = []
	var spawn = S["def"].get("spawns", {}).get("from_up", S["def"].get("spawns", {}).get("default", null))
	if spawn != null:
		var reach := g.flood(Vector2i(int(spawn[0]), int(spawn[1])))
		for t in reach:
			if _room_of(S, t) < 0 and g.is_free(t): corr.append(t)
		corr.sort_custom(func(a, b): return a.y * 1000 + a.x < b.y * 1000 + b.x)
	_shuffle(rng, fronts)
	_shuffle(rng, corr)
	var cand: Array = []
	var i := 0
	while i < fronts.size() or i < corr.size():       # alternate, so that both kinds of place get traps
		if i < fronts.size(): cand.append(fronts[i])
		if i < corr.size(): cand.append(corr[i])
		i += 1
	if cand.is_empty():
		for ri in S["rooms"].size():
			if not S["avoid"].has(ri): cand.append_array(_room_free(S, ri))
		_shuffle(rng, cand)
	var kinds: Array = []
	for e in S["th"].get("traps", [["tripwire", 1]]):
		if String(e[0]) != "alarm" and data().get("traps", {}).has(String(e[0])): kinds.append(e)
	if kinds.is_empty(): return
	var placed := 0
	for t in cand:
		if placed >= want: break
		if not _trap_ok(S, t): continue
		var k := String(_wpick(rng, kinds))
		var extra := {}
		if k == "ceiling":                # rubble ids are derived from the trap id that _add_trap is about to hand out
			extra["rubble"] = _rubble(S, "det%d" % (int(S["tn"]) + 1), t, false)
		_add_trap(S, t, k, extra)
		placed += 1

# ================================================================ checking a decorated definition
static func check(def: Dictionary) -> Array:
	## Problems as strings. Compares what can be reached from the arrival point with and without everything this
	## module added (ids "de..."), with all rubble fallen: nothing that was reachable may be lost.
	var out: Array = []
	var sp: Dictionary = def.get("spawns", {})
	var s = sp.get("from_up", sp.get("default", null))
	if s == null: return ["no spawn"]
	var from := Vector2i(int(s[0]), int(s[1]))
	var g0 := Grid.new()
	g0.setup(def, true)
	var g1 := Grid.new()
	g1.setup(def)
	var r0 := g0.flood(from)
	var r1 := g1.flood(from)
	if r1.is_empty(): out.append("arrival tile is blocked")
	var lost := 0
	for t in r0:
		if g1.walk(t) and not r1.has(t): lost += 1
	if lost > 0: out.append("%d tiles were cut off by events or traps" % lost)
	var rooms: Array = def.get("gen", {}).get("rooms", [])
	for i in rooms.size():
		var r := _room_rect(rooms[i])
		var had := false
		var has := false
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if r0.has(Vector2i(x, y)): had = true
				if r1.has(Vector2i(x, y)): has = true
		if had and not has: out.append("room %d can no longer be reached" % i)
	var ids := {}
	var spots := {}
	for pd in def.get("props", []):
		var pid := String(pd.get("id", ""))
		if pid != "":
			if ids.has("p" + pid): out.append("duplicate prop id " + pid)
			ids["p" + pid] = true
		var t := Vector2i(int(pd.get("x", 0)), int(pd.get("y", 0)))
		if pd.has("trap"):
			if not g0.walk(t): out.append("trap %s is not on a walkable tile" % pid)
			elif not r0.has(t): out.append("trap %s lies where nobody can walk to" % pid)
			if not data().get("traps", {}).has(String(pd["trap"].get("kind", ""))): out.append("trap %s has an unknown kind" % pid)
		elif mine(pid) and pd.has("prop"):
			if not DB.manifests.get("props", {}).has(String(pd["prop"])): out.append("prop %s uses the unknown sprite %s" % [pid, pd["prop"]])
			if not g0.walk(t): out.append("prop %s stands in a wall" % pid)
			if pd.has("container") or pd.has("use"):
				var near := false
				for n in nb(t):
					if r1.has(n): near = true
				if not near: out.append("prop %s cannot be reached" % pid)
	for ad in def.get("actors", []):
		var aid := String(ad.get("id", ""))
		if aid != "":
			if ids.has("a" + aid): out.append("duplicate actor id " + aid)
			ids["a" + aid] = true
		if not mine(aid): continue
		var t := Vector2i(int(ad.get("x", 0)), int(ad.get("y", 0)))
		if not DB.actors.has(String(ad.get("tpl", ""))): out.append("actor %s has the unknown template %s" % [aid, ad.get("tpl", "")])
		if not g0.walk(t): out.append("actor %s stands in a wall" % aid)
		var near := false
		for n in nb(t):
			if r1.has(n): near = true
		if not near: out.append("actor %s cannot be reached" % aid)
		if spots.has(t): out.append("two actors on one tile: %s" % aid)
		spots[t] = true
	for tr in def.get("triggers", []):
		var tid := String(tr.get("id", ""))
		if ids.has("t" + tid): out.append("duplicate trigger id " + tid)
		ids["t" + tid] = true
	return out

# ================================================================ trap rules (used by the map extension and by tests)
static func trap_def(trap: Dictionary, tier_default := 1) -> Dictionary:
	## Kind defaults from the data, overridden by the keys of the prop's own trap dictionary, scaled by tier.
	var base: Dictionary = data().get("traps", {}).get(String(trap.get("kind", "")), {}).duplicate(true)
	var tier := clampi(int(trap.get("tier", tier_default)), 1, 5)
	var td := tier_data(tier)
	if not trap.has("notice") and base.has("notice"): base["notice"] = int(base["notice"]) + int(td.get("dc", 0))
	if not trap.has("disarm") and base.has("disarm"): base["disarm"] = int(base["disarm"]) + int(td.get("dc", 0))
	if not trap.has("dmg") and base.has("dmg"):
		var k := float(td.get("dmg", 1.0))
		base["dmg"] = [int(round(float(base["dmg"][0]) * k)), int(round(float(base["dmg"][1]) * k))]
	for key in trap: base[key] = trap[key]
	base["tier"] = tier
	return base

static func notice_score(c: Dictionary, sneaking := false) -> int:
	## How well a character spots hidden things: Perception first, a trained eye second, moving slowly helps.
	var s := Rules.attr(c, "PER") * 7 + int(Rules.skill(c, "survival") * 0.25) + int(Rules.skill(c, "explosives") * 0.15)
	if sneaking: s += 12
	if Rules.has_flag(c, "night_vision"): s += 4
	for m in ["echo_sense", "scent_reader"]:
		if c.get("muts", {}).has(m) and c["muts"][m].get("active", false): s += 8
	return s

static func disarm_skill(c: Dictionary, td: Dictionary) -> Array:
	## [skill id, value]: the best of the skills that can deal with this trap, tools included.
	var best := ""
	var val := -1
	for s in td.get("skills", ["engineering"]):
		var v := Rules.skill(c, String(s))
		if v > val:
			val = v; best = String(s)
	if G.count_item(c, "tool_kit") > 0: val += 10
	return [best, val]

static func disarm_chance(c: Dictionary, td: Dictionary) -> int:
	## Percent. At or above the difficulty it always works; more than 30 points short, it cannot be tried at all.
	var have := int(disarm_skill(c, td)[1])
	var need := int(td.get("disarm", 30))
	if have >= need: return 100
	if have < need - 30: return 0
	return clampi(100 - (need - have) * 3, 10, 95)

# ================================================================ rewards
static func unique_for(tier: int, theme := "", boss := false) -> String:
	## Id of a named reward that fits and was not found yet in this game, or "" (most of the time).
	var t := clampi(tier, 1, 5)
	var chance := float(tier_data(t).get("unique", 5)) * (3.0 if boss else 1.0)
	if boss: chance = maxf(chance, 60.0)
	if randf() * 100.0 >= chance: return ""
	var cand: Array = []
	var best := 0
	var uq: Dictionary = data().get("uniques", {})
	for id in uq:
		var u: Dictionary = uq[id]
		if not DB.items.has(id) or G.flag("de_u_" + id): continue
		if int(u.get("tier", 1)) > t: continue
		if theme != "" and not (u.get("themes", []) as Array).has(theme): continue
		cand.append(id)
		best = maxi(best, int(u.get("tier", 1)))
	var top: Array = []
	for id in cand:
		if int(uq[id].get("tier", 1)) >= best - 1: top.append(id)
	if top.is_empty(): return ""
	return top[randi() % top.size()]

static func reward(tier: int, theme := "", boss := false) -> Array:
	## Item instances. The tier table and the theme table give the bulk; on top a weapon or armour piece that rolls
	## random perks (rare one, epic two, legendary three: G.make_item), and now and then one of the named rewards.
	var t := clampi(tier + (1 if boss else 0), 1, 5)
	var out: Array = G.roll_loot("de_cache_t%d" % t)
	if theme != "" and DB.loot.has("de_theme_" + theme): out.append_array(G.roll_loot("de_theme_" + theme))
	var rar = _wpick(null, tier_data(t).get("rare", []))
	if rar != null and String(rar) != "":
		var pool: Array = []
		for id in data().get("rare_pool", {}).get(str(t), []):
			if DB.items.has(id): pool.append(id)
		if pool.size() > 0: out.append(G.make_item(pool[randi() % pool.size()], 1, String(rar)))
	var u := unique_for(t, theme, boss)
	if u != "":
		G.state["flags"]["de_u_" + u] = true
		out.append(G.make_item(u, 1))
	out.append_array(RareWeapons.dungeon_find(t, boss))
	return out

static func grant(tier: int, theme := "", into_container := false, boss := false) -> Array:
	## into_container: the reward joins the contents of the container that is being opened (G.ctx.prop), so that it
	## shows up in the loot window; otherwise the player receives it at once.
	var items := reward(tier, theme, boss)
	var cont = G.ctx.get("prop", {}).get("container") if into_container else null
	if cont is Dictionary and cont.get("inv") is Array:
		(cont["inv"] as Array).append_array(items)
		for it in items:
			if Rules.item_rarity(it) == "unique": G.say("Under everything else lies something with a name: %s." % DB.item_name(it), "loot")
	else:
		for it in items:
			G.add_item(G.player, it)
			G.say("You receive %s%s." % [DB.item_name(it), (" x%d" % int(it["n"])) if int(it.get("n", 1)) > 1 else ""], "loot")
	return items
