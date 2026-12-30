extends Node
## Map extension "sitelife" (A16): what a generated place (scripts/systems/sites.gd) needs while the player is in it.
## Reach it with G.mapview.ext["sitelife"]. It does nothing on maps that Sites did not build (no "loc" in the definition).
##  * the level below is generated when the level above it is entered, so the stairs down always lead somewhere
##    (prepare() builds level 1 together with the surface, this builds level n + 1 when level n loads);
##  * the location counts as visited on the world map;
##  * residents whose placement carries "night": [x, y] go home in the evening and come back in the morning. If the
##    player arrives while they should be elsewhere, they already are.
## Public: loc (location id), level (0 = surface), is_night(), residents() (actors with a night spot).

const Sites = preload("res://scripts/systems/sites.gd")
const NIGHT_FROM := 21             # hour the streets empty
const NIGHT_TO := 6                # hour people come out again
const TICK := 1.5

var map
var loc := ""
var level := 0
var _t := 0.0
var _folk: Array = []

func attach(m) -> void:
	map = m
	loc = String(m.def.get("loc", ""))
	if loc == "" or not DB.locations.has(loc) or not String(m.def.get("id", "")).begins_with("s_"):
		loc = ""
		set_process(false)
		return
	level = int(m.def.get("lvl", 0))
	if Sites.levels(loc) > level: Sites.ensure_level(loc, level + 1)
	if G.state.get("world") is Dictionary:
		if not (G.state["world"].get("visited") is Dictionary): G.state["world"]["visited"] = {}
		G.state["world"]["visited"][loc] = true
	for a in m.actors:
		if a.def.get("night") is Array and (a.def["night"] as Array).size() >= 2 and a.def.has("x"): _folk.append(a)
	if _folk.is_empty():
		set_process(false)
		return
	for a in _folk:                              # time went by while the player was away
		if not _calm(a): continue
		var tgt := _spot(a)
		a.home = tgt
		if map.hex_dist(a.hex, tgt) > 3 and map.inside(tgt) and not map.is_blocked(tgt):
			var spot: Vector2i = map.free_hex_near(tgt)          # two people may share a house
			if map.hex_dist(spot, tgt) <= 3: a.teleport(spot)

func is_night() -> bool:
	var hr := G.hour()
	return hr >= NIGHT_FROM or hr < NIGHT_TO

func residents() -> Array:
	return _folk

func _calm(a) -> bool:
	return is_instance_valid(a) and not a.dead and not a.hostile_now and not a.c.get("companion", false) and not a.c.get("asleep", false)

func _spot(a) -> Vector2i:
	if is_night(): return Vector2i(int(a.def["night"][0]), int(a.def["night"][1]))
	return Vector2i(int(a.def["x"]), int(a.def["y"]))

func _process(dt: float) -> void:
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.combat == null or map.combat.active: return
	var night := is_night()
	for a in _folk:
		if not _calm(a) or a.moving: continue
		var tgt := _spot(a)
		a.home = tgt
		var d: int = map.hex_dist(a.hex, tgt)
		if d > maxi(2, int(a.def.get("wander", 0)) + 1):
			var p: Array = map.find_path(a.hex, tgt, a, 1)
			if not p.is_empty():
				a.speed = 2.6
				a.walk(p)
		elif night:
			a.wander_t = 20.0                        # indoors and staying there until morning
