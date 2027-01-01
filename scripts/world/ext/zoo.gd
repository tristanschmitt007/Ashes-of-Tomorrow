extends Node
## Map extension "zoo": the Sage Zoo and its hours (data/maps/sage_zoo.json, tools/maps/sage_zoo.py). Started by the effect zoo().
##  * Every prop with "zoo_gate": <enclosure> is the leaf of a gate that runs on a rail. The map shows it pushed open. At eight
##    in the evening a bell rings and the leaves roll shut; at five they open again. The one of the lions' enclosure does it the
##    other way round: that is where the Director lives, and she has the paths by night. A gate waits for whoever is on
##    the way through it. Everybody can lift the latch (zoo('gate', <enclosure>)): it falls shut again after a few seconds.
##  * From nine on ash hounds roam the paths, in packs, unless the old bear is well (flag zoo_bear_well: then she makes her
##    rounds and no hound shows itself) or her recorded voice does it (flag zoo_roar). They cannot come in to where people are: they come
##    to the bars and look. Whoever is outside with them has a fight. At dawn they are gone.
##  * While she has toothache she lies on her coats (the last picture of her sheet) and breathes.
##  * When the bear was shot the nights ask for somebody (flag zoo_oswin_dead).
## Public: gates, shut(plot), inside_of(hex), beasts, hounds_out(), clock() (looks at everything at once, for tests).
const OPEN := 5.0
const CLOSE := 20.0
const HUNT := 21.0
const DAWN := 4.8
const LYING := 25                       # column of the sheet
const LEAF := 6                         # width of a gate in tiles
const HOLD := 7.0                       # seconds a lifted latch stays up
const ROLL := 2.1                       # seconds a leaf needs
const TICK := 0.25
const PACKS := 3
const FAR := 26                         # hexes: no beast appears nearer to the player than this
const XS := [-133, -67, 0, 67, 133]     # the paths, in metres from the middle of the park
const ZS := [-82, 0, 82]
const NAMES := {"lions": "the lions", "palm_hall": "the palm house", "bears": "the bears", "bison": "the bison", "savanna": "the visitors", "sky_cage": "the aviary", "lagoon": "the lagoon", "reptiles": "the reptile house"}

var map
var mid := Vector2i.ZERO                # the middle of the park in tiles
var gates := {}                         # enclosure -> {id, node, home, tiles, k: 0 open .. 1 shut, shut, hold, rect}
var beasts: Array = []
var _packs: Array = []                  # {all: [Actor], goal, next, cool, growl}
var _t := 0.0
var _now := 0.0
var _clock := -1.0
var _voice := 30.0
var _seen_out := false
var rng := RandomNumberGenerator.new()

func attach(m) -> void:
	map = m
	rng.randomize()
	var c: Array = map.def.get("zoo", [145, 110])
	mid = Vector2i(int(c[0]), int(c[1]))
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if not pd.has("zoo_gate"): continue
		var at := Vector2i(int(pd["x"]) - LEAF, int(pd["y"]))         # the map has the leaf beside the gateway
		var tiles: Array = []
		for i in LEAF: tiles.append(at + Vector2i(i, 0))
		var node = map.props[pid]["node"]
		if node != null: node.position += MapView.w2s(0, 0.35)        # it runs on the outside of the bars
		gates[String(pd["zoo_gate"])] = {"id": pid, "node": node, "home": node.position if node != null else Vector2.ZERO, "tiles": tiles, "k": 0.0, "shut": false, "hold": -1.0,
			"rect": Rect2i(at + Vector2i(-20, -60), Vector2i(46, 60))}
	for a in map.actors:
		if a.c.get("zoo_beast", false) and not a.dead: beasts.append(a)
	clock()

# ---------------------------------------------------------------- what time it is
func hour() -> float: return fposmod(float(G.state["time"]), 1440.0) / 60.0
func dark() -> bool: return hour() >= CLOSE or hour() < OPEN
func well() -> bool: return G.flag("zoo_bear_well") and not G.flag("zoo_bear_dead")
func roar() -> bool: return G.flag("zoo_roar")
func hounds_out() -> bool: return (hour() >= HUNT or hour() < DAWN) and not well() and not roar()

func shut(plot: String) -> bool: return gates.has(plot) and bool(gates[plot]["shut"])

func inside_of(hx: Vector2i) -> String:
	for k in gates:
		if (gates[k]["rect"] as Rect2i).has_point(hx): return k
	return ""

func _wants_shut(plot: String) -> bool:
	return not dark() if plot == "lions" else dark()

func _busy(g: Dictionary) -> bool:
	## Somebody stands in the gateway or is about to walk through it.
	var c: Vector2i = g["tiles"][LEAF / 2]
	for a in map.actors:
		if a.dead or a.c.get("zoo_beast", false): continue
		var dx: int = absi(a.hex.x - c.x)
		var dy: int = absi(a.hex.y - c.y)
		if dy == 0 and dx <= 4: return true
		if a != map.player and a.moving and dx <= 6 and dy <= 6: return true
	return false

func _set_shut(plot: String, v: bool, quick := false) -> void:
	var g: Dictionary = gates[plot]
	if bool(g["shut"]) == v and not quick: return
	g["shut"] = v
	for t in g["tiles"]:
		if map.inside(t): map.set_blocked(t, v)
	if quick:
		g["k"] = 1.0 if v else 0.0
		_lay(g)
	elif _near(g["tiles"][0], 40): Audio.sfx("gate_slide", 0.04, -6.0 - 0.3 * map.hex_dist(map.player.hex, g["tiles"][0]))

func _lay(g: Dictionary) -> void:
	if g["node"] != null and is_instance_valid(g["node"]): g["node"].position = (g["home"] as Vector2) + MapView.w2s(-LEAF * smoothstep(0.0, 1.0, float(g["k"])), 0)

func _near(hx: Vector2i, n: int) -> bool: return map.player != null and map.hex_dist(hx, map.player.hex) <= n

func clock() -> void:
	## Everything as it is at this hour, at once: on arrival and after hours that were slept or waited away.
	_clock = float(G.state["time"])
	for k in gates: _set_shut(k, _wants_shut(k) and not (map.player != null and map.player.hex in (gates[k]["tiles"] as Array)), true)
	if hounds_out():
		if beasts.is_empty(): _let_out()
	else: _call_off(true)
	_toll()

func _toll() -> void:
	## The bear is dead and nothing took her place: the first morning after it somebody is missing.
	if not G.flag("zoo_bear_dead") or G.flag("zoo_oswin_dead") or roar(): return
	if G.day() <= int(G.num("zoo_bear_day")) or hour() < OPEN: return
	G.set_flag("zoo_oswin_dead")
	map._on_request("remove_actor", "zoo_oswin")      # not by way of G: on arrival nobody listens there yet
	G.say("On the path by the lagoon stands a lamp, upright, still burning. It is Oswin's. There is a good deal of blood, and no Oswin.", "bad")

# ---------------------------------------------------------------- tick
func _process(dt: float) -> void:
	_now += dt
	for k in gates:
		var g: Dictionary = gates[k]
		var to := 1.0 if g["shut"] else 0.0
		if float(g["k"]) != to:
			g["k"] = move_toward(float(g["k"]), to, dt / ROLL)
			_lay(g)
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.paused: return
	var now := float(G.state["time"])
	if now - _clock > 45.0 or now < _clock:
		clock()
		return
	var was := fposmod(_clock, 1440.0) / 60.0
	_clock = now
	if was < CLOSE and hour() >= CLOSE and hour() < CLOSE + 1.0: _bell()
	if was < OPEN and hour() >= OPEN and hour() < OPEN + 1.0:
		_toll()
		if _near(mid, 200): Audio.sfx("zoo_bell", 0.0, -9.0)
	for k in gates:
		var g: Dictionary = gates[k]
		var want: bool = _wants_shut(k) and _now > float(g["hold"])
		if want != bool(g["shut"]) and not (want and _busy(g)): _set_shut(k, want)
	_lie()
	if map.in_combat: return
	if hounds_out():
		if beasts.is_empty() and was < HUNT and hour() >= HUNT: _let_out()
	elif not beasts.is_empty(): _call_off(false)
	for pk in _packs: _pack(pk)
	if map.ext.has("sky") and roar() and dark(): _speak(TICK)

func _lie() -> void:
	## The Director with toothache. Whoever attacks her makes her get up.
	var b = map.actor_by_id("zoo_director")
	if b == null or b.dead: return
	var low: bool = not well() and not map.in_combat and not b.moving and float(b.c.get("hp", 1)) >= float(Rules.max_hp(b.c)) * 0.98
	if low:
		if b.is_processing():
			b.stop()
			b.set_process(false)
			b.facing = 1
			b._set_frame(LYING)
	elif not b.is_processing():
		b.set_process(true)
		b.play("idle")

func _bell() -> void:
	Audio.sfx("zoo_bell", 0.0, -3.0)
	if inside_of(map.player.hex) == "" and map.player.hex.y < mid.y + 108: G.say("The feeding bell. All over the park gates begin to roll. It is eight o'clock, and you are on the wrong side of them.", "bad")
	else: G.say("The feeding bell. All over the park gates begin to roll.", "info")

func _speak(dt: float) -> void:
	_voice -= dt
	if _voice > 0.0: return
	_voice = rng.randf_range(35.0, 70.0)
	Audio.sfx("bear_roar", 0.0, -7.0)

func gate(plot: String) -> void:
	## Somebody lifts the latch.
	if not gates.has(plot): return
	var g: Dictionary = gates[plot]
	if not bool(g["shut"]):
		if not _wants_shut(plot): G.say("It runs on a rail, and the rail is greased. At eight it will be shut." if plot != "lions" else "Open. She has gone out.", "info")
		return
	if map.in_combat:
		G.say("Not now.", "bad")
		return
	g["hold"] = _now + HOLD
	_set_shut(plot, false)
	G.say("You lift the latch. It is at the height of a hand, and nothing that walks out here at night has one." if plot != "lions" else "You lift the latch of the only gate in the zoo that is shut by day.", "dim")

# ---------------------------------------------------------------- the beasts
func _path_tile() -> Vector2i:
	## Somewhere on the paths.
	var x: int = XS[rng.randi() % XS.size()]
	var z: int = ZS[rng.randi() % ZS.size()]
	if rng.randf() < 0.5: x = rng.randi_range(-133, 133)
	else: z = rng.randi_range(-82, 82)
	return mid + Vector2i(x, z)

func _let_out() -> void:
	beasts = []
	_packs = []
	var lvl := int(G.player.get("level", 1))
	for i in PACKS:
		var at := Vector2i(-1, -1)
		for k in 40:
			var t := _path_tile()
			if map.inside(t) and not map.is_blocked(t) and inside_of(t) == "" and map.hex_dist(t, map.player.hex) >= FAR: at = t; break
		if at.x < 0: continue
		var pk := {"all": [], "goal": at, "next": 0.0, "cool": 0.0, "growl": 0.0}
		for j in clampi(2 + int(i == 0) + lvl / 6, 2, 4):
			var c: Dictionary = G.make_char("zoo_hound")
			c["id"] = "zoo_h_%d_%d%d" % [int(G.state["time"]), i, j]
			c["zoo_beast"] = true
			var hx: Vector2i = map.free_hex_near(at + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2)))
			var a = map._add_actor(c, hx, {"id": c["id"], "dyn": true}, rng.randi() % 8)
			a.home = hx
			a.set_meta("wl_hold", true)
			(pk["all"] as Array).append(a)
			beasts.append(a)
		_packs.append(pk)

func _call_off(quick: bool) -> void:
	## Morning, or the Director is well again. One the player has just fought stays where it fell.
	for a in beasts:
		if not is_instance_valid(a) or a.dead: continue
		if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
		map.actors.erase(a)
		if map.hover_actor == a: map.hover_actor = null
		a.stop()
		if quick or not is_inside_tree(): a.queue_free()
		else:
			var tw := create_tween()
			tw.tween_property(a, "modulate:a", 0.0, 0.8)
			tw.tween_callback(a.queue_free)
	beasts = []
	_packs = []

func _pack(pk: Dictionary) -> void:
	var all: Array = (pk["all"] as Array).filter(func(a): return is_instance_valid(a) and not a.dead)
	if all.is_empty(): return
	for a in all:
		if a.has_meta("standoff"): return               # left over from a fight nobody could reach: MapView waits it out
	var p = map.player
	var lead = all[0]
	var d: int = map.hex_dist(lead.hex, p.hex)
	var room := inside_of(p.hex)
	var safe: bool = room != "" and shut(room)
	var sight: float = 13.0 * map.weather_sight()
	if p.sneaking: sight *= clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.15, 1.0)
	if not safe and _now >= float(pk["cool"]) and map.combat != null:
		for a in all:
			if map.hex_dist(a.hex, p.hex) <= int(sight) and map.los(a.hex, p.hex):
				for b in all: b.aware = true
				pk["cool"] = _now + 6.0
				map.combat.start(a)
				return
	if safe and d <= 22 and _now >= float(pk["growl"]):  # to the bars, to have a look at the people
		pk["growl"] = _now + rng.randf_range(5.0, 10.0)
		Audio.sfx("creature_growl", 0.12, -10.0)
		_go(all, _bars(room, p.hex), 2.6)
		return
	if _now < float(pk["next"]): return
	pk["next"] = _now + rng.randf_range(7.0, 13.0)
	if map.hex_dist(lead.hex, pk["goal"]) <= 5: pk["goal"] = _path_tile()
	var step: Vector2 = Vector2(pk["goal"] - lead.hex)
	_go(all, lead.hex + Vector2i(step.limit_length(18.0)), 2.6)

func _bars(room: String, hx: Vector2i) -> Vector2i:
	var r: Rect2i = (gates[room]["rect"] as Rect2i).grow(2)
	var best := hx
	var bd := 9999
	for t in [Vector2i(r.position.x, hx.y), Vector2i(r.end.x, hx.y), Vector2i(hx.x, r.position.y), Vector2i(hx.x, r.end.y + 1)]:
		var q: int = absi(t.x - hx.x) + absi(t.y - hx.y)
		if q < bd and map.inside(t): bd = q; best = t
	return best

func _go(all: Array, to: Vector2i, speed: float) -> void:
	for a in all:
		if a.moving: continue
		var t := to + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
		if not map.inside(t) or map.is_blocked(t) or map.occ.has(t) or inside_of(t) != "": continue
		var path: Array = map.find_path(a.hex, t, a)
		if path.is_empty() or path.size() > 44: continue
		a.speed = speed
		a.walk(path)
		a.home = t
