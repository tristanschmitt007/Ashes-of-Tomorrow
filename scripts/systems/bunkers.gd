extends RefCounted
## Bunkers: doors with a number, keycards, riddles and strongrooms (data/bunkers.json).
##   const Bunkers = preload("res://scripts/systems/bunkers.gd")
##
## Every bunker with a number on its door has
##  * a way in: open, a keycard that lies in another place (the reader on the door says where), or a puzzle in the yard;
##  * better stores on every level (loot tables bk_supply_t<tier>);
##  * a strongroom on its deepest level, dug out below the last row of the map so that it fits levels of any size. Its
##    door asks a riddle; the clues lie on the same level. Inside: arms, armour, medicine, valuables and a prize case
##    with the things listed for this bunker and one rare weapon (scripts/systems/rare_weapons.gd).
## Each puzzle can be got round with a high skill, so no door is ever shut for good. The puzzles themselves are ordinary
## definitions of scripts/systems/puzzles.gd in def["puzzles"]: "bk_<loc>_gate" and "bk_<loc>_vault".
##
## fit(map id) is called by MapView.load_map() before a generated place is built, so places stored in older saves get all
## this too. What it adds goes to the end of the prop list (unnamed props are saved by their position in it). A level the
## player has already seen keeps its size, so it gets no strongroom; a bunker the player has already been in stays open.

const Puzzles = preload("res://scripts/systems/puzzles.gd")
const RareWeapons = preload("res://scripts/systems/rare_weapons.gd")
const PATH := "res://data/bunkers.json"
const SITES := "res://scripts/systems/sites.gd"         # loaded late: sites.gd is large and most callers have it already
const ROOM := Vector2i(8, 5)                            # floor of a strongroom
const POOR := ["locker", "crate", "toolbox", "desk", "footlocker_military", "pool_ammo", "pool_ammo_mil", "pool_materials", "pool_components"]

static var _data := {}

static func all() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json(PATH, {})
		if d is Dictionary and d.get("bunkers") is Dictionary: _data = d["bunkers"]
	return _data

static func of(loc: String) -> Dictionary:
	return all().get(loc, {})

static func gate_id(loc: String) -> String: return "bk_%s_gate" % loc
static func vault_id(loc: String) -> String: return "bk_%s_vault" % loc

static func holder_of(card: String) -> Dictionary:
	## {loc, level} of the place where a keycard lies, {} for an unknown card.
	for loc in all():
		var e: Dictionary = all()[loc]["entry"]
		if String(e.get("card", "")) == card: return {"loc": String(e["at"]), "level": int(e.get("level", 0))}
	return {}

# ------------------------------------------------------------------ fitting a map
static func fit(mid: String) -> void:
	var rec = G.state["maps"].get(mid)
	if not (rec is Dictionary) or not (rec.get("def") is Dictionary) or not mid.begins_with("s_"): return
	var def: Dictionary = rec["def"]
	if def.has("bk"): return
	def["bk"] = 1
	var S = load(SITES)
	var loc: String = S.loc_of(mid)
	var lvl: int = S.level_of(mid)
	var seen := bool(rec.get("visited", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = S.seed_of(loc, 500 + lvl)
	if all().has(loc):
		if lvl == 0:
			if not been_inside(loc): _fit_door(def, loc, rng)
		elif not seen:
			_fit_stores(def, int(of(loc)["tier"]), rng)
			if lvl == S.levels(loc): fit_vault(def, loc, rng)
	for b in all():
		var e: Dictionary = all()[b]["entry"]
		if String(e.get("at", "")) == loc and int(e.get("level", 0)) == lvl: _fit_card(def, e, rng)

static func been_inside(loc: String) -> bool:
	return bool(G.state["maps"].get(load(SITES).map_id(loc, 1), {}).get("visited", false))

static func _ctx(def: Dictionary) -> Dictionary:
	## The puzzle generator's view of a map; "now" = tiles reached without passing a lock, a puzzle, gas or water.
	if not (def.get("props") is Array): def["props"] = []
	var c := Puzzles._gen_ctx(def)
	if c.is_empty(): return c
	var shut: Dictionary = (c["shut"] as Dictionary).duplicate()
	var pz = def.get("puzzles")
	if pz is Dictionary:
		for pid in pz:
			for r in pz[pid].get("tiles", []):
				for y in range(int(r[1]), int(r[1]) + int(r[3])):
					for x in range(int(r[0]), int(r[0]) + int(r[2])): shut[Vector2i(x, y)] = true
	c["now"] = Puzzles._reach(c, shut)
	return c

static func _pool(c: Dictionary, from: Vector2i, dmin: int, dmax: int) -> Array:
	## Reachable tiles between dmin and dmax steps from a tile, nearest first.
	var out: Array = []
	for t in c["now"]:
		var d := MapView.hex_dist(from, t)
		if d >= dmin and d <= dmax: out.append([d, t.y * 1000 + t.x, t])
	out.sort()
	return out.map(func(e): return e[2])

static func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	Puzzles._shuffle(a, rng)
	return a

static func _spot(c: Dictionary, rng: RandomNumberGenerator, pools: Array, taken: Array) -> Vector2i:
	## A tile for a one-tile object: by a wall if there is one, from the first pool that has any.
	for wall in [true, false]:
		for p in pools:
			var t: Array = Puzzles._pick(c, rng, (p as Array).duplicate(), 1, wall, taken)
			if not t.is_empty(): return t[0]
	return Vector2i(-1, -1)

static func _place(c: Dictionary, rng: RandomNumberGenerator, pools: Array, taken: Array, pd: Dictionary) -> bool:
	var t := _spot(c, rng, pools, taken)
	if t.x < 0:
		push_warning("Bunkers: no place for %s on %s" % [pd.get("id", "?"), c["def"].get("id", "?")])
		return false
	taken.append(t)
	pd["x"] = t.x; pd["y"] = t.y
	Puzzles._put(c, pd, [])
	return true

# ------------------------------------------------------------------ puzzles
static func _puzzle(src: Dictionary, tier: int, name: String, vault: bool) -> Dictionary:
	## A definition for scripts/systems/puzzles.gd from an entry of data/bunkers.json.
	var pz: Dictionary = src.duplicate(true)
	for k in ["at", "level", "holder", "where", "display"]: pz.erase(k)
	pz["name"] = name
	pz["xp"] = 25 + 20 * tier
	var dc := 45 + 9 * tier + (5 if vault else 0)
	pz["diag"] = ["computing", 30 + 8 * tier]
	pz["ways"] = [
		{"id": "crack", "group": "lock", "label": "Listen to the lock and feel for the bolts", "skill": ["lockpicking", dc], "item": "lockpick", "time": 45,
			"text": "It takes most of an hour with your ear on cold steel. Then something inside falls into place, and so do you."},
		{"id": "bypass", "group": "tech", "label": "Open the frame and talk to the bolt motor directly", "skill": ["engineering", dc], "item": "tool_kit", "time": 30, "sfx": "spark",
			"text": "Eleven screws, two seals, one very old promise that this cannot be done. The motor turns."},
		{"id": "blast", "group": "boom", "label": "Cut the hinges with shaped putty", "skill": ["explosives", dc - 5], "take": {"blast_putty": 2}, "sfx": "explosion",
			"text": "Two lines of putty, one long fuse, one short prayer. The door leans out of its frame like a drunk."}]
	pz["solved_text"] = "Bolts as thick as your arm draw back. The strongroom is open." if vault else "Deep in the frame the bolts draw back. The way down is open."
	pz["done_text"] = "It is open."
	match String(pz["kind"]):
		"sequence":
			pz["wrong_text"] = "{part} snaps back. Everything you had set lets go again, and the door has not moved."
			pz["fail_do"] = ["hurt(2)"]
	return pz

static func _clues(c: Dictionary, pid: String, pz: Dictionary, pools: Array, rng: RandomNumberGenerator, taken: Array) -> void:
	var i := 0
	var spots: Array = []
	for cl in pz.get("clues", []):
		# the pieces lie well apart, if the place is large enough for that
		var apart: Array = (pools[0] as Array).filter(func(t): return spots.all(func(o): return MapView.hex_dist(o, t) >= 9))
		if _place(c, rng, [apart] + pools, taken, {"id": "%s_clue%d" % [pid, i], "prop": String(cl["prop"]), "name": String(cl["name"]), "container": null, "solid": true,
			"desc": "Something has been left here, and it has been written on.", "text": String(cl["text"]), "use": ["puzzle('%s', 'clue:%d')" % [pid, i]]}):
			spots.append(taken[-1])
		i += 1

static func _levers(c: Dictionary, pid: String, pz: Dictionary, prop: String, pools: Array, rng: RandomNumberGenerator, taken: Array) -> void:
	for part in pz["parts"]:
		var nm := String(pz["parts"][part]["name"])
		_place(c, rng, pools, taken, {"id": "%s_%s" % [pid, String(part).replace(" ", "_")], "prop": prop, "name": nm, "desc": "An enamel plate: %s." % nm, "use": ["puzzle('%s', '%s')" % [pid, part]]})

static func _add_puzzle(def: Dictionary, pid: String, pz: Dictionary) -> void:
	if not (def.get("puzzles") is Dictionary): def["puzzles"] = {}
	def["puzzles"][pid] = pz

# ------------------------------------------------------------------ the door on the surface
static func _fit_door(def: Dictionary, loc: String, rng: RandomNumberGenerator) -> void:
	var b := of(loc)
	var e: Dictionary = b["entry"]
	if String(e["kind"]) == "open": return
	var door := {}
	for pd in def["props"]:
		if String(pd.get("to", "")).begins_with("map:%s:" % load(SITES).map_id(loc, 1)): door = pd
	var c := _ctx(def)
	if door.is_empty() or c.is_empty(): return
	var tier := int(b["tier"])
	var num := int(DB.locations[loc].get("number", 0))
	var pid := gate_id(loc)
	var at: Array = def["spawns"].get("entrance", def["spawns"]["default"])
	var front := Vector2i(int(at[0]), int(at[1]))
	var near := _pool(c, front, 2, 6)
	var pools := [near, _pool(c, front, 2, 14)]
	var taken: Array = []
	var pz := _puzzle(e, tier, "Bunker door %02d" % num, false)
	match String(e["kind"]):
		"card":
			var card := String(e["card"])
			pz["desc"] = "CARD READER, DOOR %02d.\nINSERT KEYCARD %02d.\n\nLAST ISSUED TO: %s." % [num, num, String(e["display"])]
			pz["ways"].push_front({"id": "card", "label": "Hold the keycard to the reader", "item": card, "text": "The reader thinks about it for longer than you like. Then the lamp turns green."})
			pz["first_do"] = ["note('Bunker door %02d wants keycard %02d. The reader says it went to %s.')" % [num, num, String(e["where"]).replace("'", "`")], "discover('%s')" % String(e["at"])]
		"power":
			pz.merge({"cap": 2, "goal": ["g"], "nodes": {"a": {"name": "YARD LIGHTS", "load": 1, "on": true, "fuse": true}, "b": {"name": "INSTRUMENTS", "load": 1, "on": true, "fuse": true},
				"g": {"name": "DOOR MAGNETS", "load": 2, "on": false, "fuse": true}}}, true)
			_place(c, rng, pools, taken, {"id": pid + "_gen", "prop": "w_generator", "name": "Standby set", "desc": "A standby set on a skid. It carries two units and not one more.", "use": ["puzzle('%s', 'gen')" % pid]})
			for n in pz["nodes"]:
				var nd: Dictionary = pz["nodes"][n]
				_place(c, rng, pools, taken, {"id": "%s_%s" % [pid, n], "prop": "lever_panel", "name": "Breaker: %s" % nd["name"], "desc": "%s. %d unit%s." % [nd["name"], nd["load"], "" if nd["load"] == 1 else "s"],
					"use": ["puzzle('%s', 'n:%s')" % [pid, n]]})
		"sequence": _levers(c, pid, pz, "valve_wheel", pools, rng, taken)
	# the reader or keypad beside the door carries the lamp: red = shut, green = open
	_place(c, rng, [_pool(c, front, 2, 3), near], taken, {"id": pid + "_reader", "prop": "w_terminal", "name": {"card": "Card reader", "keypad": "Door keypad"}.get(String(e["kind"]), "Door control"),
		"desc": "The post that belongs to door %02d. A small lamp shows whether the bolts are drawn." % num, "use": ["puzzle('%s', '%s')" % [pid, "open" if String(e["kind"]) == "keypad" else "panel"]]})
	_clues(c, pid, pz, [_shuffled(_pool(c, front, 5, 13), rng), pools[1]], rng, taken)
	_add_puzzle(def, pid, pz)
	door["gate"] = "bunker_gate('%s')" % loc

static func gate(loc: String) -> bool:
	## Condition of the bunker door: true = the player may go down. Otherwise shows what the door wants.
	var pid := gate_id(loc)
	var d := Puzzles.pdef(pid)
	if d.is_empty() or Puzzles.solved(pid) or been_inside(loc): return true
	if String(d["kind"]) == "card" and G.has_item(String(d["card"])):
		G.say("You hold %s to the reader." % DB.item(String(d["card"])).get("name", "the card"))
		Puzzles.solve(pid, "card")
		return true
	return Puzzles.gate(pid)

static func _fit_card(def: Dictionary, e: Dictionary, rng: RandomNumberGenerator) -> void:
	## The box with a keycard: away from the arrival, never behind a lock.
	var c := _ctx(def)
	if c.is_empty(): return
	var start: Vector2i = c["start"]
	var far := _pool(c, start, 14, 60)
	var core = def.get("core")                     # the place itself inside a wide stretch of land (scripts/systems/outland.gd)
	if core is Array and core.size() >= 4:
		var r := Rect2i(int(core[0]), int(core[1]), int(core[2]), int(core[3]))
		far = (c["now"] as Dictionary).keys().filter(func(t): return r.has_point(t) and MapView.hex_dist(start, t) >= 6)
		far.sort()
	_place(c, rng, [_shuffled(far, rng), _pool(c, start, 4, 400)], [], {"id": String(e["card"]) + "_box", "prop": "w_flightcase", "name": String(e["holder"]), "solid": true,
		"desc": "A hard case with a shelter administration seal. The seal is broken.", "container": {"items": [[String(e["card"]), 1], ["coin", [20, 60]]], "loot": "pool_valuables"}})

# ------------------------------------------------------------------ stores and strongroom
static func _fit_stores(def: Dictionary, tier: int, rng: RandomNumberGenerator) -> void:
	## Some of the poor boxes of a level hold military stores instead.
	var cand: Array = []
	for pd in def["props"]:
		var cont = pd.get("container")
		if cont == null and not pd.has("container"): cont = DB.props.get(String(pd.get("prop", "")), {}).get("container")
		if cont is Dictionary and POOR.has(String(cont.get("loot", ""))) and not cont.has("items"): cand.append([pd, cont])
	_shuffled(cand, rng)
	for i in mini(cand.size(), 2 + tier):
		var cont: Dictionary = (cand[i][1] as Dictionary).duplicate(true)
		cont["loot"] = "bk_supply_t%d" % tier
		cand[i][0]["container"] = cont

static func _dig(c: Dictionary, room: Vector2i) -> Vector2i:
	## Where the passage to the strongroom starts: the reachable tile closest to the bottom edge with nothing but rock
	## below it (three columns wide, so that the passage opens no other room). (-1, -1) if there is none.
	var w := int(c["w"])
	var h := int(c["h"])
	var walk: PackedByteArray = c["walk"]
	var wallish: PackedByteArray = c["wallish"]
	var best := Vector2i(-1, -1)
	var best_d := -1
	for t: Vector2i in c["now"]:
		if t.x < 2 or t.x > w - room.x / 2 or (c["doors"] as Dictionary).has(t): continue
		if best.x >= 0 and t.y < best.y: continue
		var free := true
		for y in range(t.y + 1, h):
			for x in [t.x - 1, t.x, t.x + 1]:
				if walk[y * w + x] == 1 or wallish[y * w + x] == 0: free = false
			if not free: break
		if not free: continue
		var d := int(c["now"][t])
		if best.x < 0 or t.y > best.y or d > best_d:
			best = t
			best_d = d
	return best

static func fit_vault(def: Dictionary, loc: String, rng: RandomNumberGenerator) -> bool:
	var b := of(loc)
	var tier := int(b["tier"])
	var c := _ctx(def)
	if c.is_empty(): return false
	var from := _dig(c, ROOM)
	if from.x < 0:
		push_warning("Bunkers: no place for a strongroom on %s" % def.get("id", "?"))
		return false
	var w := int(def["w"])
	var h := int(def["h"])
	var pid := vault_id(loc)
	# --- dig: the map grows at the bottom, so every tile keeps its place
	var fl: Array = (def["floor"] as Array).map(func(r): return String(r).rpad(w))
	var wl: Array = (def["walls"] as Array).map(func(r): return String(r).rpad(w, "."))
	for i in ROOM.y + 3:
		fl.append(" ".repeat(w))
		wl.append(".".repeat(w))
	var nh := h + ROOM.y + 3
	var fch := _letter(def["floor_key"], "metal_plate")
	var wch := _letter(def["wall_key"], "bunker")
	var door := Vector2i(from.x, h)
	var r0 := Vector2i(clampi(from.x - 3, 2, w - ROOM.x - 2), h + 1)
	var dug: Array = []
	for y in range(from.y + 1, h + 1): dug.append(Vector2i(from.x, y))
	for y in ROOM.y:
		for x in ROOM.x: dug.append(r0 + Vector2i(x, y))
	for t: Vector2i in dug:
		fl[t.y] = _put_ch(fl[t.y], t.x, fch)
		wl[t.y] = _put_ch(wl[t.y], t.x, ".")
	for t: Vector2i in dug:
		for dy in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var q := Vector2i(t.x + dx, t.y + dy)
				if fl[q.y][q.x] == " " and wl[q.y][q.x] == ".": wl[q.y] = _put_ch(wl[q.y], q.x, wch)
	def["floor"] = fl
	def["walls"] = wl
	def["h"] = nh
	# --- the door and what is behind it
	var dtype := "blast" if (DB.manifests["props"] as Dictionary).has("door_blast_closed") else "metal"
	var props: Array = def["props"]
	props.append({"id": pid + "_door", "x": door.x, "y": door.y, "name": "Strongroom door", "desc": "A steel door as thick as a mattress. It was not built to keep the weather out.",
		"door": {"type": dtype, "open": false, "lock": 999, "req": "puzzle_gate('%s')" % pid, "req_fail": "It does not move.", "puzzle": pid}})
	var spots: Array = []
	for x in ROOM.x:
		if absi(r0.x + x - door.x) > 1: spots.append(r0 + Vector2i(x, 0))      # along the far wall, on both sides of the door
	for y in range(2, ROOM.y): spots.append(r0 + Vector2i(0, y))
	var things := [
		{"id": "arms", "prop": "f_lockers_red", "name": "Arms lockers", "container": {"loot": "bk_arms_t%d" % tier}},
		{"id": "armour", "prop": "f_locker_green", "name": "Armour locker", "container": {"loot": "bk_armour_t%d" % tier}},
		{"id": "wealth", "prop": "safe", "name": "Paymaster's safe", "container": {"loot": "bk_wealth_t%d" % tier}},
		{"id": "ammo", "prop": "w_ammo_box", "name": "Ammunition reserve", "container": {"loot": "bk_ammo_t%d" % tier}},
		{"id": "med", "prop": "medical_cabinet", "name": "Field pharmacy", "container": {"loot": "bk_med_t%d" % tier}}]
	for i in things.size():
		var pd: Dictionary = things[i]
		pd["id"] = "%s_%s" % [pid, pd["id"]]
		pd["x"] = spots[i].x; pd["y"] = spots[i].y
		props.append(pd)
	var mid := r0 + Vector2i(ROOM.x / 2, ROOM.y / 2)
	props.append({"id": pid + "_prize", "prop": "w_flightcase", "x": mid.x, "y": mid.y, "solid": true, "name": "Sealed case %02d" % int(DB.locations[loc].get("number", 0)),
		"desc": "It stands alone in the middle of the room, the way people put down something they mean to come back for.",
		"container": {"items": (b["prize"] as Array).duplicate(true)}, "use": ["bunker_prize('%s')" % loc]})
	props.append({"id": pid + "_lamp", "prop": "lamp_floor", "x": r0.x + ROOM.x - 1, "y": r0.y + ROOM.y - 1, "name": "Work lamp", "light": {"color": "#ffd9a0", "r": 7, "e": 1.2, "flicker": 0.03, "z": 1.5, "always": true}})
	props.append({"id": pid + "_glow", "x": mid.x - 1, "y": mid.y - 1, "solid": false, "light": {"color": "#ffe9b0", "r": 8, "e": 1.3, "flicker": 0.04, "z": 2.2, "always": true}})
	props.append({"id": pid + "_lamp2", "x": from.x, "y": from.y, "solid": false, "light": {"color": "#ff6a4a", "r": 4, "e": 0.8, "flicker": 0.1, "z": 2.2}})
	def["zones"] = def.get("zones", [])
	def["zones"].append({"id": "bk_vault", "x": r0.x, "y": r0.y, "w": ROOM.x, "h": ROOM.y, "name": "Strongroom", "indoor": true, "once": true,
		"enter": ["say('Shelves, lockers, a case in the middle of the floor. Nobody has been here before you.', 'quest')"]})
	var gen = def.get("gen")
	if gen is Dictionary:
		if gen.get("rooms") is Array: gen["rooms"].append({"x": r0.x, "y": r0.y, "w": ROOM.x, "h": ROOM.y, "kind": "vault", "name": "Strongroom", "lit": "lit", "zone": 99, "main": false, "dead": false,
			"cx": mid.x, "cy": mid.y, "organic": false, "rad": 0.0})
		if gen.get("doors") is Array: gen["doors"].append([door.x, door.y])
		if gen.get("reserved") is Array: gen["reserved"].append((gen["rooms"] as Array).size() - 1)
		if gen.get("keep") is Array:
			for y in range(from.y, h + 2): gen["keep"].append(y * w + from.x)
	# --- the riddle: clues all over the level, levers near the door
	c = _ctx(def)
	var taken: Array = []
	var pz := _puzzle(b["vault"], tier, "Strongroom %02d" % int(DB.locations[loc].get("number", 0)), true)
	pz["opens"] = [pid + "_door"]
	var near := [_pool(c, from, 2, 8), _pool(c, from, 2, 20)]
	if String(pz["kind"]) == "sequence": _levers(c, pid, pz, "lever_panel", near, rng, taken)
	_clues(c, pid, pz, [_shuffled(_pool(c, from, 9, 400), rng), near[1]], rng, taken)
	_add_puzzle(def, pid, pz)
	return true

static func _put_ch(row: String, x: int, ch: String) -> String:
	return row.substr(0, x) + ch + row.substr(x + 1)

static func _letter(key: Dictionary, what: String) -> String:
	## The letter of a floor or wall in a map's key; a new one is added when the map did not have it yet.
	for ch in key:
		if String(key[ch]) == what: return String(ch)
	for ch in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
		if not key.has(ch):
			key[ch] = what
			return ch
	return String(key.keys()[0])

static func prize(loc: String) -> void:
	## Effect of the case in a strongroom: a rare weapon that was not found yet joins what lies in it.
	var cont = G.ctx.get("prop", {}).get("container")
	var id := RareWeapons.pick(int(of(loc).get("tier", 2)))
	if id == "" or not (cont is Dictionary) or not (cont.get("inv") is Array): return
	var it := RareWeapons.take(id)
	(cont["inv"] as Array).append(it)
	G.say("Under everything else lies a weapon with a name: %s." % DB.item_name(it), "loot")
