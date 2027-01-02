extends Node
## Map extension "display": figures that stand like shop dummies for as long as somebody looks at them, and walk when nobody does.
## An actor of the map with "display": true (or a template with that flag) belongs to it. "Somebody looks" = the player or a companion can see it
## and is turned towards it: one has to turn round, or walk backwards. It comes nearer step by step, and when it is beside somebody
## who looks the other way it begins. map "display": {"if": condition under which they walk at all, "hear": hexes from which they notice somebody (16)}.
## They do not see like other enemies (meta wl_hold: MapView leaves them alone), and a fight one starts oneself is a fight as always.
const TICK := 0.2
const CONE := 0.10                      # cosine of the half angle within which one sees something from the corner of one's eye (84 degrees)
const SIGHT := 17
var map
var list: Array = []                    # Actor
var _still := {}                        # Actor -> true while it stands frozen
var _t := 0.0
var _creak := 0.0
var _hear := 16
var moved := 0                          # how often one of them has taken a step unseen (tests, remarks)

func attach(m) -> void:
	map = m
	_hear = int((map.def.get("display", {}) as Dictionary).get("hear", 16))
	_gather()
	set_process(not list.is_empty())

func _gather() -> void:
	list = []
	for a in map.actors:
		if a.dead or a == map.player: continue
		if a.def.get("display", false) or a.c.get("display", false):
			list.append(a)
			a.set_meta("wl_hold", true)

func awake() -> bool:
	var d: Dictionary = map.def.get("display", {})
	return bool(G.eval(d["if"])) if d.has("if") else true

func looked_at(a) -> bool:
	## Does the player or a companion have it in view?
	for w in map.actors:
		if w.dead or not (w == map.player or w.c.get("companion", false)): continue
		if sees(w, a): return true
	return false

func sees(w, a) -> bool:
	if map.hex_dist(w.hex, a.hex) > SIGHT: return false
	var d: Vector2 = MapView.hex_center(a.hex) - MapView.hex_center(w.hex)
	if d.length() < 0.1: return true
	var f := float(w.facing) * PI / 4.0
	if d.normalized().dot(Vector2(cos(f), sin(f))) < CONE: return false
	return map.los(w.hex, a.hex)

func _process(dt: float) -> void:
	_t += dt
	_creak -= dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.paused: return
	if map.in_combat:
		for a in list: _freeze(a, false)
		return
	var up := awake()
	for a in list:
		if not is_instance_valid(a) or a.dead or not a.hostile_now or a.has_meta("standoff"): continue
		var d: int = map.hex_dist(a.hex, map.player.hex)
		if d > 40: continue
		if not up or d > _hear or looked_at(a):
			if a.moving: a.stop()
			else: _freeze(a, true)
			continue
		_freeze(a, false)
		if a.moving: continue
		if d <= 1:
			map.combat.start(a)
			return
		var path: Array = map.find_path(a.hex, map.player.hex, a, 1)
		if path.is_empty() or path.size() > _hear * 2: _freeze(a, true); continue
		a.speed = 2.6
		a.walk(path.slice(0, 2))                                   # a step or two, then it listens again
		moved += 1
		if _creak <= 0.0 and d <= 9:
			_creak = randf_range(2.5, 6.0)
			Audio.sfx("dummy_step", 0.12, -13.0)

func _freeze(a, v: bool) -> void:
	if not is_instance_valid(a) or a.dead: return
	if v == _still.has(a): return
	if v:
		_still[a] = true
		a.set_process(false)
	else:
		_still.erase(a)
		a.set_process(true)
