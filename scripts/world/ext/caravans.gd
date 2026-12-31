extends Node
## Map extension "caravans": the travelling traders (scripts/systems/caravans.gd) as guests on a map.
## Reach it with G.mapview.ext["caravans"].
##  * In a settlement where a trader is staying, the trader, the living guards and the handcart stand near the way in.
##    They are guests: their characters belong to the caravan, not to the map, so the map does not save them
##    (MapView.store_state skips placements with "guest"). When time passes they pack up and leave, or a new cart comes in.
##  * On a wilderness map made for a meeting on the road (def["caravan"] = {id, mode, spots}) the same people stand where
##    the generator made room for them. mode "trade": a camp. "raid" / "ambush": raiders are on the cart; when the last
##    of them is down and the trader lives, the caravan is rescued. Walking away before that leaves it to the raiders.
##  * Where no fire burns near the cart they make one of their own: they sit round it in the evening and sleep there, one
##    keeping watch (ext/daily.gd). It goes when they go.
##  * It notices what the party does to a caravan: an attack (the caravan's team turns hostile), a dead guard, a dead
##    trader. A guest who dies becomes an ordinary body of the map, so it can be searched and is still there later.
## Public: loc, meeting, here {caravan id: {actors, cart}}, people(id), cart(id), bring(id), send_off(id), unfinished(), party_left().

const Caravans = preload("res://scripts/systems/caravans.gd")
const TICK := 0.5
const FIRE := {"color": "#ff9a4a", "r": 6, "e": 1.0, "flicker": 0.35, "z": 0.4, "always": true}

var map
var loc := ""
var meeting := {}
var here := {}
var _t := 0.0
var _age := 0.0
var _resolved := false
var _kicked := false
var _wired := false
var _left := false

func attach(m) -> void:
	map = m
	if Caravans.defs().is_empty():
		set_process(false)
		return
	Caravans.tick()
	var cv = m.def.get("caravan")
	if cv is Dictionary and String(cv.get("id", "")) != "":
		meeting = cv
		bring(String(cv["id"]), cv.get("spots", []))
	else:
		loc = _settlement()
		if loc != "":
			for id in Caravans.at(loc): bring(id)
			G.time_passed.connect(_on_time)
	_wire()
	set_process(loc != "" or not here.is_empty())

func _wire() -> void:
	if _wired or map == null or map.get("combat") == null: return
	map.combat.killed.connect(_on_killed)
	_wired = true

func _exit_tree() -> void:
	if G.time_passed.is_connected(_on_time): G.time_passed.disconnect(_on_time)
	party_left()

func unfinished() -> bool:
	## a raid on the cart is still being fought on this map
	return not _left and not _resolved and not meeting.is_empty() and ["raid", "ambush"].has(String(meeting.get("mode", ""))) and _foes() > 0

func party_left() -> void:
	## the party walks away from this map for good (the world map moves on, or another map loads): raiders left
	## alive take the cart, a caravan the party attacked is gone, a raid that was beaten off counts as a rescue
	if _left or map == null: return
	_left = true
	for id in here.keys():
		var s: Dictionary = Caravans.state(id)
		if s.is_empty() or not Caravans.active(s): continue
		if s.get("enemy", false):
			Caravans.on_left(id)
		elif not meeting.is_empty() and ["raid", "ambush"].has(String(meeting.get("mode", ""))) and not _resolved:
			_resolved = true
			if _foes() > 0: Caravans.abandoned(id, String(meeting.get("mode", "")) == "ambush")
			else: Caravans.rescued(id, String(meeting.get("mode", "")) == "ambush")

func _settlement() -> String:
	## the settlement this map is the surface of ("" = none, or a level below ground)
	var d: Dictionary = map.def
	if int(d.get("lvl", 0)) != 0: return ""
	var l := String(d.get("loc", ""))
	if l != "" and DB.locations.has(l): return l
	for id in DB.locations:
		var L = DB.locations[id]
		if L is Dictionary and String(L.get("map", "")) == String(map.id): return String(id)
	return ""

# ---------------------------------------------------------------- guests
func people(id: String) -> Array:
	var out: Array = []
	for a in here.get(id, {}).get("actors", []):
		if is_instance_valid(a): out.append(a)
	return out

func cart(id: String):
	return map.props.get(String(here.get(id, {}).get("cart", "")))

func bring(id: String, spots: Array = []) -> bool:
	if here.has(id): return false
	var s: Dictionary = Caravans.state(id)
	if s.is_empty() or not Caravans.active(s): return false
	var folk: Array = [s["c"]]
	folk.append_array(Caravans.guards(id))
	var base: Vector2i
	if spots.size() > 0: base = Vector2i(int(spots[0][0]), int(spots[0][1]))
	else: base = _camp_spot()
	var ent := {"actors": [], "cart": ""}
	var cs := _cart_near(base)
	if cs.x >= 0:
		var pid := "cv_cart_" + id
		map._add_prop({"id": pid, "prop": String(Caravans.defs()[id].get("cart", "handcart")), "x": cs.x, "y": cs.y, "name": "%s's handcart" % Caravans.name_of(id),
			"look": "%s's handcart: %s, roped down and counted. A guard is watching your hands." % [Caravans.name_of(id), String(Caravans.defs()[id].get("wares", "goods"))]})
		ent["cart"] = pid
	var ring := [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 2), Vector2i(-2, 2), Vector2i(3, -1)]
	for i in folk.size():
		var want := base
		if i > 0: want = Vector2i(int(spots[i][0]), int(spots[i][1])) if i < spots.size() else base + ring[(i - 1) % ring.size()]
		var hx: Vector2i = map.free_hex_near(want)
		var a = map._add_actor(folk[i], hx, {"id": String(folk[i]["id"]), "guest": true, "caravan": id, "wander": 0 if i == 0 else 1}, 2)
		if i == 0: a.face_to(a.position + Vector2(0, 120))        # the trader looks out at whoever comes up to the cart
		ent["actors"].append(a)
	if spots.is_empty(): _own_fire(id, ent, base)
	here[id] = ent
	Caravans.meet(id)
	set_process(true)
	return true

func _own_fire(id: String, ent: Dictionary, base: Vector2i) -> void:
	## A small fire a few steps from the cart, with room to sit round it: not where one burns already, not under a roof.
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if String(pd.get("prop", "")) == "campfire" and map.hex_dist(base, Vector2i(int(pd["x"]), int(pd["y"]))) <= 8: return
	var best := Vector2i(-1, -1)
	var bs := 99.0
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var t := base + Vector2i(dx, dy)
			var score: float = map.hex_dist(t, base) + (2.0 if _road(t) else 0.0) - (0.5 if dy > 0 else 0.0)
			if map.hex_dist(t, base) < 3 or score >= bs: continue
			var ok := true
			for ry in range(-2, 3):
				for rx in range(-2, 3):
					if ok and not _open(t + Vector2i(rx, ry)) and not (map.occ.has(t + Vector2i(rx, ry)) and absi(rx) + absi(ry) > 1): ok = false
			if ok:
				bs = score
				best = t
	if best.x < 0: return
	var fid := "cv_fire_" + id
	map._add_prop({"id": fid, "prop": "campfire", "x": best.x, "y": best.y, "name": "Traders' fire", "light": FIRE.duplicate()})
	ent["fire"] = fid
	var fire = map.ext.get("fire")
	if fire != null and map.props.has(fid): fire._dress(map.props[fid])

func send_off(id: String) -> void:
	## the caravan leaves this map; bodies stay where they fell
	var ent: Dictionary = here.get(id, {})
	for a in ent.get("actors", []):
		if not is_instance_valid(a) or a.dead: continue
		if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
		map.actors.erase(a)
		a.queue_free()
	for key in ["cart", "fire"]:
		var p = map.props.get(String(ent.get(key, "")))
		if p == null: continue
		for i in range(map.lights.size() - 1, -1, -1):
			var L: Dictionary = map.lights[i]
			if L.get("prop") is Dictionary and is_same(L["prop"], p):
				if is_instance_valid(L["node"]): L["node"].queue_free()
				map.lights.remove_at(i)
		for t in p["tiles"]:
			if map.prop_tile.get(t) == p: map.prop_tile.erase(t)
			map.set_blocked(t, false)
		if p["node"] != null and is_instance_valid(p["node"]): p["node"].queue_free()
		map.props.erase(String(ent[key]))
		if key == "fire" and map.ext.has("fire"):
			p["def"]["lit"] = false
			map.ext["fire"]._dress(p)
	here.erase(id)

func _free(t: Vector2i) -> bool:
	return map.inside(t) and not map.is_blocked(t) and not map.occ.has(t) and not map.prop_tile.has(t)

func _open(t: Vector2i) -> bool:
	## free, under the sky and not in a doorway of the map
	if not _free(t) or t.x < 2 or t.y < 2 or t.x > map.w - 3 or t.y > map.h - 3: return false
	for z in map.zones:
		if (z["rect"] as Rect2i).grow(1).has_point(t): return false
	for e in map.def.get("exits", []):
		if Rect2i(int(e.get("x", 0)), int(e.get("y", 0)), int(e.get("w", 1)), int(e.get("h", 1))).grow(1).has_point(t): return false
	return not ["farmland", "water", "toxic"].has(_floor(t))      # nobody parks a cart in the turnips

func _camp_spot() -> Vector2i:
	## a clear patch for cart and people: a place the map names ("caravan_spots"), else open ground near the way in
	var named = map.def.get("caravan_spots")
	if named is Array:
		for sp in named:
			var t := Vector2i(int(sp[0]), int(sp[1]))
			if _free(t) and _cart_near(t).x >= 0: return t
	var sps: Dictionary = map.def.get("spawns", {})
	var s0 = sps.get("from_world", sps.get("default", [map.w / 2, map.h / 2]))
	var from := Vector2i(int(s0[0]), int(s0[1]))
	var best := from
	var bs := 9999.0
	for y in range(from.y - 16, from.y + 17):
		for x in range(from.x - 16, from.x + 17):
			var t := Vector2i(x, y)
			var d: int = map.hex_dist(t, from)
			if d < 4 or d >= bs: continue
			var ok := true
			var road := 0
			for dy in range(-2, 2):                  # room for the cart behind the trader and a guard on either side
				for dx in range(-2, 3):
					if not _open(t + Vector2i(dx, dy)):
						ok = false
						break
					if _road(t + Vector2i(dx, dy)): road += 1
				if not ok: break
			var score := d + road * 2.5              # beside the road, not on it: a cart in the roadway is in everybody's way
			if ok and score < bs:
				bs = score
				best = t
	return best if bs < 9999.0 else map.free_hex_near(from + Vector2i(3, 3))

func _floor(t: Vector2i) -> String:
	var rows = map.def.get("floor")
	if not (rows is Array) or t.y < 0 or t.y >= rows.size() or t.x < 0 or t.x >= String(rows[t.y]).length(): return ""
	return String((map.def.get("floor_key", {}) as Dictionary).get(String(rows[t.y])[t.x], ""))

func _road(t: Vector2i) -> bool:
	return ["gravel", "asphalt", "asphalt_overgrown", "cobble", "concrete", "concrete_cracked"].has(_floor(t))

func _cart_near(base: Vector2i) -> Vector2i:
	## two free tiles side by side for the cart, behind the trader if there is room; (-1, -1) when there is none
	for off in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-2, -1), Vector2i(1, -1), Vector2i(-1, -2), Vector2i(0, -2), Vector2i(1, 0), Vector2i(-3, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-3, -2)]:
		var t: Vector2i = base + off
		if t == base or t + Vector2i(1, 0) == base: continue
		if _free(t) and _free(t + Vector2i(1, 0)): return t
	return Vector2i(-1, -1)

# ---------------------------------------------------------------- what happens while the party is here
func _on_time(_minutes: int) -> void:
	if loc == "" or map == null: return
	Caravans.tick()
	if map.combat != null and map.combat.active: return
	var now_here: Array = Caravans.at(loc)
	var gone := false
	for id in here.keys():
		if now_here.has(id) or Caravans.state(id).get("enemy", false): continue
		var s: Dictionary = Caravans.state(id)
		if Caravans.active(s): G.say("%s's cart rolls out through the gate, bound for %s." % [Caravans.name_of(id), Caravans.loc_name(Caravans.next_stop(id))], "info")
		send_off(id)
		gone = true
	var moved := false
	for id in now_here:
		if not here.has(id) and bring(id):
			moved = true
			G.say("A handcart comes in from the road: %s, with %s." % [Caravans.name_of(id), String(Caravans.defs()[id].get("wares", "goods"))], "info")
	if (moved or gone) and map.ext.has("flora") and map.ext["flora"].has_method("rebuild"): map.ext["flora"].rebuild()      # grass where a cart stood, none under a new one

func _foes() -> int:
	var n := 0
	for a in map.actors:
		if is_instance_valid(a) and not a.dead and a.hostile_now and a != map.player and Caravans.of(a.c) == "" and not a.c.get("surrendered", false) \
				and String(a.c.get("ai_state", "")) != "flee": n += 1
	return n

func _process(dt: float) -> void:
	_t += dt
	_age += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.get("player") == null: return
	_wire()
	for id in here.keys():
		var s: Dictionary = Caravans.state(id)
		if not s.is_empty() and not s.get("enemy", false) and G.state["hostile"].get(Caravans.team(id), false): Caravans.on_attacked(id)
	if meeting.is_empty() or _resolved: return
	var mode := String(meeting.get("mode", ""))
	if not ["raid", "ambush"].has(mode): return
	var id := String(meeting["id"])
	if not _kicked and _age > 1.2:
		_kicked = true
		if map.combat != null and not map.combat.active: map.combat.start(null, false)      # the shooting has already begun
	if map.combat == null or map.combat.active or _age < 2.5: return
	if _foes() == 0:
		_resolved = true
		if Caravans.alive(id) and not Caravans.state(id).get("enemy", false): Caravans.rescued(id, mode == "ambush")

func _on_killed(tgt, att) -> void:
	if tgt == null or not is_instance_valid(tgt): return
	var id := Caravans.of(tgt.c)
	if id == "" or not here.has(id): return
	tgt.def.erase("guest")                      # the body belongs to the map from now on
	tgt.def["dyn"] = true
	var by_party: bool = att != null and is_instance_valid(att) and (att == map.player or att.c.get("companion", false))
	if tgt.c.get("cv_guard", false): Caravans.on_guard_dead(id, tgt.c)
	else: Caravans.on_trader_dead(id, by_party)
