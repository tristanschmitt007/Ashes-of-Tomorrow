extends Node
## The long road: paid work in dark places far from home (quests lr_*, data/quests/longroad.json, docs/ARCHITECTURE.md
## section 26). Most of those places are generated when first visited; data/longroad.json says who and what waits there:
##   {"loc": location id, "lvl": 0 = surface | n | -1 = deepest level, "id": unique id, "if": condition,
##    "at": "near" | "mid" | "far" (how far from where the player comes in) or "by": [id of an earlier entry, dx, dy],
##    "floor": it belongs on this ground (beginning of the floor's id, "concrete": the forecourt of a station),
##    "gone": condition under which they are not here any more: people walk away out of sight, or are not there the next time one comes,
##    "tpl": actor template [+ "name", "hostile", "tint", "scale"]   or   "prop": sprite [+ any key of a map prop]}
## An entry is put on the map once, when its condition holds, and is saved with the map like everything else there.
##
## Guests: somebody who is brought from one place to another (G.guest_join(id, quest), G.guest_leave(id), G.guest(id)).
## They walk with the party beside the two companions, keep out of a fight, cannot be sent home, and when they die the
## quest is lost: it goes to the stage named under "guests" in the data file.

const Sites = preload("res://scripts/systems/sites.gd")
const Companions = preload("res://scripts/world/ext/companions.gd")
const Quests = preload("res://scripts/systems/quests.gd")

static var _data = null
var map
var _busy := false
var _off := {}                # who is walking away: actor id -> seconds left
var _t := 0.0

static func data() -> Dictionary:
	if _data == null:
		var d = DB.read_json("res://data/longroad.json", {})
		_data = d if d is Dictionary else {}
	return _data

# ================================================================ guests (static)
static func guest(id: String) -> bool:
	## Is this guest with the party, alive?
	var c := Companions.find(id)
	return not c.is_empty() and int(c.get("hp", 1)) > 0

static func guest_join(id: String, quest: String) -> void:
	if not Companions.find(id).is_empty(): return
	var c: Dictionary = {}
	var a = G.mapview.actor_by_id(id) if G.mapview != null and is_instance_valid(G.mapview) else null
	c = a.c if a != null else G.make_char(id)
	c["id"] = id
	Companions.enlist(c)
	c["guest"] = quest
	c["home"] = {}
	G.state["companions"].append(c)
	G.say("%s travels with you." % c.get("name", id), "good")
	G.request.emit("companion_joined", id)
	G.changed.emit()

static func guest_leave(id: String, stay := true) -> void:
	## The road with this guest is over. stay: they remain standing where they are, else they go their way.
	var c := Companions.find(id)
	if c.is_empty(): return
	G.state["companions"].erase(c)
	for k in ["companion", "wait", "leaving", "ai_state", "guest", "brain"]: c.erase(k)
	c["team"] = "neutral"
	c["ai"] = "civilian"
	if int(c.get("hp", 1)) <= 0: c["hp"] = 1
	var a = G.mapview.actor_by_id(id) if G.mapview != null and is_instance_valid(G.mapview) else null
	if a != null:
		a.hostile_now = false
		a.def["dyn"] = true
		if not stay: G.remove_actor(id)
	G.changed.emit()

# ================================================================ the map
func attach(m) -> void:
	map = m
	place(true)
	if not G.quest_changed.is_connected(_on_quest): G.quest_changed.connect(_on_quest)
	map.combat.killed.connect(_on_killed)

func _exit_tree() -> void:
	if G.quest_changed.is_connected(_on_quest): G.quest_changed.disconnect(_on_quest)

func _on_quest(_id) -> void:
	if not _busy: place.call_deferred()

func _process(dt: float) -> void:
	## Those whose business here is over walk away, and are gone when nobody can see where to.
	if map == null or map.player == null: return
	for id in _off.keys():
		_off[id] = float(_off[id]) - dt
		var a = map.actor_by_id(id)
		if a == null: _off.erase(id)
		elif float(_off[id]) <= 0.0 or map.in_combat:
			_off.erase(id)
			map._on_request("remove_actor", id)
		else: a.modulate.a = clampf(float(_off[id]) / 1.2, 0.0, 1.0)
	_t += dt
	if _t < 0.4 or map.in_combat: return
	_t = 0.0
	for e in data().get("places", []):
		if not (e is Dictionary) or not e.has("gone") or not e.has("tpl") or _off.has(e["id"]) or not here(e): continue
		var a = map.actor_by_id(String(e["id"]))
		if a != null and not a.dead and G.eval(e["gone"]): _see_off(a)

func _see_off(a) -> void:
	a.hostile_now = false
	a.def["wander"] = 0
	var best: Vector2i = a.hex
	var far := -1
	for i in 40:                                     # the furthest from the player of forty spots around
		var h: Vector2i = a.hex + Vector2i(randi_range(-14, 14), randi_range(-14, 14))
		if map.inside(h) and not map.is_blocked(h) and map.hex_dist(h, map.player.hex) > far and not map.find_path(a.hex, h, a, 0).is_empty():
			far = map.hex_dist(h, map.player.hex)
			best = h
	if best != a.hex: a.walk(map.find_path(a.hex, best, a, 0))
	_off[a.id] = 5.5

func here(e: Dictionary) -> bool:
	var loc := String(e.get("loc", ""))
	if String(map.def.get("loc", "")) != loc and Sites.loc_of(String(map.id)) != loc and String(map.id) != loc: return false
	var lvl := int(map.def.get("lvl", Sites.level_of(String(map.id))))
	var want := int(e.get("lvl", 0))
	return lvl == (Sites.levels(loc) if want < 0 else want)

func place(first := false) -> void:
	## Puts everything that belongs here and is due on the map. first: the map was just entered.
	if map == null or not is_instance_valid(map) or map.player == null or _busy: return
	_busy = true
	var dist := {}
	for e in data().get("places", []):
		if not (e is Dictionary) or not here(e): continue
		var id := String(e["id"])
		if e.has("gone") and G.eval(e["gone"]):          # their business here is over
			if first and map.actor_by_id(id) != null: map._on_request("remove_actor", id)
			continue
		if map.actor_by_id(id) != null or map.props.has(id) or G.flag("gone_" + id) or G.flag("lr_put_" + id): continue
		if e.has("if") and not G.eval(e["if"]): continue
		if dist.is_empty(): dist = _walk()
		var hx := _spot(e, dist)
		if hx == Vector2i(-1, -1): continue
		G.state["flags"]["lr_put_" + id] = true
		if e.has("tpl"): _person(e, id, hx)
		else: _thing(e, id, hx)
	_busy = false

func _person(e: Dictionary, id: String, hx: Vector2i) -> void:
	var c: Dictionary = G.make_char(String(e["tpl"]))
	c["id"] = id
	for k in ["name", "tint", "scale", "dialogue", "team"]:
		if e.has(k): c[k] = e[k]
	var pd := {"id": id, "dyn": true}
	for k in ["hostile", "on_death"]:
		if e.has(k): pd[k] = e[k]
	var a: Actor = map._add_actor(c, hx, pd, int(e.get("face", 2)))
	if not e.has("face"): a.face_hex(map.player.hex)

func _thing(e: Dictionary, id: String, hx: Vector2i) -> void:
	var pd: Dictionary = e.duplicate(true)
	for k in ["loc", "lvl", "if", "at", "by", "floor"]: pd.erase(k)
	if pd.get("container") is Dictionary:
		var inv: Array = []
		for it in pd["container"].get("items", []): inv.append(G.make_item(String(it[0]), int(it[1])))
		if not inv.is_empty(): pd["container"]["inv"] = inv
		pd["container"].erase("items")
	pd["x"] = hx.x; pd["y"] = hx.y; pd["id"] = id; pd["dyn"] = true; pd["road"] = true
	map._add_prop(pd)

func _walk() -> Dictionary:
	## Steps from where the player stands to everything within reach, inside the place itself (not the wide land around it).
	var start: Vector2i = map.player.hex
	var d := {start: 0}
	var area := Rect2i(0, 0, map.w, map.h)
	var cr: Array = map.def.get("core", [])
	if cr.size() == 4: area = Rect2i(int(cr[0]), int(cr[1]), int(cr[2]), int(cr[3]))
	var q: Array = [start]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		for nb in MapView.neighbors(cur):
			if d.has(nb) or map.is_blocked(nb): continue
			if not area.has_point(nb) and area.has_point(cur): continue
			d[nb] = int(d[cur]) + 1
			q.append(nb)
	d["area"] = area
	return d

func _spot(e: Dictionary, dist: Dictionary) -> Vector2i:
	## A free place with room for the thing, that everybody can walk to and that blocks nobody's way.
	var sz := Vector2i.ONE
	if e.has("prop"):
		var man: Dictionary = DB.manifests["props"].get(String(e["prop"]) + ("_r" if int(e.get("r", 0)) == 1 and DB.manifests["props"].has(String(e["prop"]) + "_r") else ""), {})
		var s = man.get("size", [1, 1])
		sz = Vector2i(int(s[0]), int(s[1]))
	if e.has("by"):
		var o := Vector2i(-1, -1)
		var a = map.actor_by_id(String(e["by"][0]))
		if a != null: o = a.hex
		elif map.props.has(String(e["by"][0])): o = Vector2i(int(map.props[String(e["by"][0])]["def"]["x"]), int(map.props[String(e["by"][0])]["def"]["y"]))
		if o != Vector2i(-1, -1):
			var want := o + Vector2i(int(e["by"][1]), int(e["by"][2]))
			for r in 6:
				for y in range(want.y - r, want.y + r + 1):
					for x in range(want.x - r, want.x + r + 1):
						if maxi(absi(x - want.x), absi(y - want.y)) == r and _free(Vector2i(x, y), sz, dist, 0): return Vector2i(x, y)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(e["id"]))
	var far := 0
	var area: Rect2i = dist["area"]
	for hx in dist:
		if hx is Vector2i and area.has_point(hx): far = maxi(far, int(dist[hx]))
	var band: Array = {"near": [0.10, 0.28], "mid": [0.38, 0.62], "far": [0.72, 0.96]}.get(String(e.get("at", "far")), [0.72, 0.96])
	for grow in ([-1.0] if e.has("floor") else []) + [0.0, 0.12, 0.3, 1.0]:      # -1: on the floor it belongs on, wherever that is
		var pool: Array = []
		var hard: bool = grow < 0.0
		if hard: grow = 1.0
		for hx in dist:
			if not (hx is Vector2i) or not area.has_point(hx): continue
			if hard and not String(map.floor_type[map.ti(hx)]).begins_with(String(e["floor"])): continue
			var f: float = float(dist[hx]) / maxf(1.0, float(far))
			if f < float(band[0]) - grow or f > float(band[1]) + grow or int(dist[hx]) < 5: continue
			pool.append(hx)
		pool.sort()
		for t in 400:
			if pool.is_empty(): break
			var hx: Vector2i = pool[rng.randi() % pool.size()]
			if _free(hx, sz, dist, 1): return hx
	return Vector2i(-1, -1)

func _free(at: Vector2i, sz: Vector2i, dist: Dictionary, room: int) -> bool:
	## The footprint is free, and with room = 1 so is the ring around it (nothing is ever put into a doorway).
	for y in range(at.y - room, at.y + sz.y + room):
		for x in range(at.x - room, at.x + sz.x + room):
			var hx := Vector2i(x, y)
			if not dist.has(hx) or map.is_blocked(hx) or map.occ.has(hx) or map.prop_tile.has(hx): return false
	for ex in map.def.get("exits", []):
		if Rect2i(int(ex["x"]) - 1, int(ex["y"]) - 1, int(ex.get("w", 1)) + 2, int(ex.get("h", 1)) + 2).has_point(at): return false
	return true

func _on_killed(tgt, _att) -> void:
	var c: Dictionary = tgt.c
	if String(c.get("guest", "")) == "": return
	_lost.call_deferred(String(c["guest"]), String(c.get("id", "")), String(c.get("name", "Your guest")))

func _lost(quest: String, id: String, who: String) -> void:
	for c in G.state["companions"].duplicate():
		if String(c.get("id", "")) == id: G.state["companions"].erase(c)
	G.set_flag(id + "_dead")
	G.say("%s is dead. The road is over." % who, "bad")
	if Quests.is_active(quest): G.quest_set(quest, int(data().get("guests", {}).get(id, 190)))
