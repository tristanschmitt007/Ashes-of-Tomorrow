extends Node
## Map extension "croc": the crocodile in the lagoon of the Sage Zoo (actor template boss_croc). Reach it with G.mapview.ext["croc"].
##
## It lives in the water and it looks at whoever comes to the edge: two eyes, a hand apart, that were not there before. It
## keeps level with them, and whoever stands on the mud within its reach for a while (WAIT seconds, twice that crouching)
## has a fight.
##
## The fight (data/bosses.json "boss_croc", abilities with "ext": "croc"; the boss engine asks this extension):
##  * In the water it is hardly hit at all (soak): blasts and current go through water, the rest mostly does not.
##  * lunge: announced. It comes out of the water along the marked line. Whoever still stands there is bitten and pulled
##    back into the shallows with it (status "held"); if nobody does, it lies on the bank for a whole round.
##  * roll: announced, with somebody in its jaws. Hurt it enough before (interrupt) and it lets go; else it rolls, and
##    throws them back on the bank.
##  * Nobody in reach for DRY turns: it comes out and looks for them. In its last phase it does not go back any more.
##
## The other way: three short rings of the feeding bell (flag croc_fed) and it comes out by itself, lies down and waits. Then
## one can talk to it (dialogue zoo_croc) and take the iron off its neck (flag croc_free).
## Pictures: sprite tp_croc on land, tp_croc_u in the water (only what is above the surface).
## Public: beast, in_water(), held, spot_for(hex), go(mode).

const TPL := "boss_croc"
const LAND := "tp_croc"
const WET := "tp_croc_u"
const FREE := "tp_croc_f"                # after the collar: a pale ring in its place (as soon as the sheet is there)
const DEEP := 3                         # so many tiles of water on every side it needs, to lie in it with all its length
const RANGE := 9                        # hexes from its middle to somebody it can still get
const LAND_LEN := 6                     # ... of which so many may be dry
const WAIT := 5.0                       # seconds somebody may stand in its reach before it comes
const SEEN := 17                        # from here on it takes an interest
const DRY := 2                          # turns without anybody in reach until it comes out
const FED := 240                        # minutes for which the bell keeps it on the bank
const HOLD_COL := 26                    # columns of tp_croc_u in which it has something in its jaws

var map
var beast = null                        # the actor, null on every other map
var wet := {}                           # the water it lives in: tile -> tiles to the nearest edge
var deep: Array = []                    # where it can lie
var held = null                         # whom it has in its jaws
var prey = null                         # whom it is going for
var beached := false                    # it lies on the bank after a lunge that hit nobody
var _rest := false                      # it has just done something: nothing new this turn
var hunting := 0                        # turns it stays out of the water
var dry := 0
var bait := 0.0                         # how long somebody has been standing there
var mode := "lurk"                      # lurk | fed | free
var _t := 0.0
var _next := 0.0
var _churn: Node2D
var _told := false

func attach(m) -> void:
	map = m
	for a in map.actors: if String(a.c.get("tpl", "")) == TPL: beast = a
	if beast == null: set_process(false); return
	_survey()
	map.combat.ended.connect(_over)
	map.combat.killed.connect(_killed)
	if beast.dead: return
	beast.set_meta("wl_hold", true)                                  # MapView._explore_ai leaves it to this extension
	beast.set_meta("swims", wet)
	mode = "free" if G.flag("croc_free") else "lurk"
	if mode == "free" and _by_day(): _put(_feed_hex()); _look(LAND)      # who comes in the daytime finds it on the mud
	elif in_water(): _look(WET)
	elif mode == "lurk": _put(_nearest(deep, beast.hex)); _look(WET)
	_names()

func in_water() -> bool: return beast != null and wet.has(beast.hex)

# ================================================================ the water
func _survey() -> void:
	## The lake it was put into, and how far every tile of it is from the edge.
	var from: Vector2i = beast.hex
	if not map.is_water(from):
		from = Vector2i(int(beast.def.get("x", from.x)), int(beast.def.get("y", from.y)))
		if not map.is_water(from): return
	var q: Array = [from]
	wet[from] = 99
	while not q.is_empty():
		var t: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if wet.has(n) or not map.is_water(n) or map.prop_tile.has(n) or map.is_opaque(n): continue
			wet[n] = 99
			q.append(n)
	var rim: Array = []
	for t in wet:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not wet.has(t + d): wet[t] = 1; rim.append(t); break
	var i := 0
	while i < rim.size():
		var t: Vector2i = rim[i]
		i += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var n := t + Vector2i(dx, dy)
				if wet.has(n) and int(wet[n]) > int(wet[t]) + 1: wet[n] = int(wet[t]) + 1; rim.append(n)
	for t in wet: if int(wet[t]) > DEEP: deep.append(t)

func _nearest(list: Array, to: Vector2i) -> Vector2i:
	var best: Vector2i = beast.hex
	var bd := 1e9
	for t in list:
		var d := Vector2(t - to).length_squared()
		if d < bd: bd = d; best = t
	return best

func _dry_near(t: Vector2i) -> Vector2i:
	## The nearest place on the bank where somebody can stand.
	var q: Array = [map.free_hex_near(_feed_hex())]
	var seen := {q[0]: true}
	var best: Vector2i = q[0]
	var i := 0
	while i < q.size() and i < 500:
		var h: Vector2i = q[i]
		i += 1
		if not map.occ.has(h) and Vector2(h - t).length_squared() < Vector2(best - t).length_squared(): best = h
		for n in MapView.neighbors(h): if not seen.has(n) and not map.is_blocked(n): seen[n] = true; q.append(n)
	return best

func _clear(from: Vector2i, to: Vector2i) -> bool:
	## Water, and then dry ground, and nothing in between: no rock, no fence. Not more dry ground than it can cross.
	var a := MapView.hex_center(from)
	var b := MapView.hex_center(to)
	var n := int(ceil(a.distance_to(b) * 2.0))
	var land := 0
	var last := from
	for i in range(1, n):
		var h := MapView.hex_at(a.lerp(b, i / float(n)))
		if h == last: continue
		last = h
		if wet.has(h):
			if land > 1: return false
			continue
		if map.is_blocked(h): return false
		if h != to: land += 1
	return land < LAND_LEN

func spot_for(to: Vector2i, near := Vector2i(-1, -1)) -> Vector2i:
	## Where in the water it has to lie to get at somebody who stands there; (-1, -1): nowhere.
	var best := Vector2i(-1, -1)
	var bs := 1e9
	for t in deep:
		var d := MapView.hex_dist(t, to)
		if d > RANGE or d < 3: continue
		var s := absf(d - 6.0) * 2.0 + (Vector2(t - near).length() * 0.3 if near.x >= 0 else 0.0)
		if s < bs and _clear(t, to): bs = s; best = t
	return best

func _swim_path(to: Vector2i) -> Array:
	if beast.hex == to: return []
	var from := {beast.hex: beast.hex}
	var q: Array = [beast.hex]
	var i := 0
	while i < q.size() and not from.has(to):
		var t: Vector2i = q[i]
		i += 1
		var nb: Array = MapView.neighbors(t)
		nb.sort_custom(func(x, y): return Vector2(x - to).length_squared() < Vector2(y - to).length_squared())
		for n in nb:
			if from.has(n) or not wet.has(n) or (map.occ.has(n) and map.occ[n] != beast): continue
			if int(wet[n]) < 2 and n != to: continue
			from[n] = t
			q.append(n)
	if not from.has(to): return []
	var out: Array = []
	var c := to
	while c != beast.hex: out.push_front(c); c = from[c]
	return out

# ================================================================ how it looks
func _look(sprite: String) -> void:
	if sprite == LAND and G.flag("croc_free") and DB.manifests["chars"].has(FREE): sprite = FREE
	if String(beast.c.get("sprite", "")) != sprite:
		beast.c["sprite"] = sprite
		if sprite == WET: beast.c["tint"] = "#a2b199"      # wet hide, half under water, is darker and takes the colour of the lagoon
		else: beast.c.erase("tint")
		beast.rebuild()
	if sprite == WET:
		for ch in beast.get_children():
			if ch is Node2D and ch.z_index == -1 and not (ch is Sprite2D): ch.visible = false      # no shadow on the water
	var r: Array = DB.manifests["chars"].get(WET, {}).get("run", [])      # the sheet of the water has the dragging where others have their gallop
	beast._ges = ([int(r[0]), int(r[1]), float(r[2]) if r.size() > 2 else 9.0, true] if r.size() >= 2 else [HOLD_COL, 6, 9.0, true]) if sprite == WET and held != null else []

func _names() -> void:
	## Nobody knows what it is until it comes out, or until it has read the card.
	var known: bool = G.flag("croc_card") or G.flag("croc_met")
	beast.c["name"] = "Bailiff" if known else "Two eyes in the water"
	if mode == "lurk": beast.c.erase("dialogue")
	else: beast.c["dialogue"] = "zoo_croc"

func _put(h: Vector2i) -> void:
	beast.teleport(h)

func _slide(a, to: Vector2i, secs: float) -> void:
	## Moves somebody without a step of its own: thrown, pulled, or on its belly. It keeps looking where it looked.
	a.path = []
	a.moving = false
	map.move_actor(a, to)
	var tw := create_tween()
	tw.tween_property(a, "position", MapView.hex_pos(to), secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished

func _rings(t: Vector2i, size := 1.0) -> void:
	if map.ext.has("lurk"): map.ext["lurk"]._ring(t, size)

func _loud(t: Vector2i) -> float: return -1.0 - 0.7 * Vector2(t - map.player.hex).length()

class Churn:
	extends Node2D
	## Boiling water where it holds somebody: it covers the legs of whoever stands in it.
	var t := 0.0
	func _process(dt: float) -> void: t += dt; queue_redraw()
	func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
		var p := PackedVector2Array()
		for i in 25: p.append(c + Vector2(cos(i * TAU / 24.0) * rx, sin(i * TAU / 24.0) * ry))
		draw_colored_polygon(p.slice(0, 24), col)
	func _draw() -> void:
		_ell(Vector2(0, 2), 44, 17, Color(0.10, 0.13, 0.10, 0.90))
		for i in 11:
			var a := i * 2.4
			var k := fposmod(t * (0.8 + 0.13 * i) + i * 0.37, 1.0)
			var at := Vector2(cos(a) * (12 + 30 * k), 2 + sin(a) * (5 + 11 * k) - 15.0 * sin(k * PI) * (1.0 if i % 3 == 0 else 0.3))
			_ell(at, 8.0 * (1.0 - k) + 2.0, 4.0 * (1.0 - k) + 1.2, Color(0.72, 0.76, 0.70, 0.62 * (1.0 - k)))
		for i in 2:
			var k := fposmod(t * 0.7 + i * 0.5, 1.0)
			var pts := PackedVector2Array()
			for j in 29: pts.append(Vector2(cos(j * TAU / 28.0) * (40 + 40 * k), 2 + sin(j * TAU / 28.0) * (16 + 18 * k)))
			draw_polyline(pts, Color(0.72, 0.80, 0.78, 0.5 * (1.0 - k)), 1.6, true)

func _foam(on) -> void:
	if _churn != null and is_instance_valid(_churn): _churn.queue_free()
	_churn = null
	if on == null: return
	_churn = Churn.new()
	_churn.position = on.position + Vector2(0, 1)
	map._ysort.add_child(_churn)

# ================================================================ when nobody fights
func _process(dt: float) -> void:
	if map == null or map.player == null or beast == null or not is_instance_valid(beast) or beast.dead or wet.is_empty(): return
	if map.paused or map.in_combat: return
	_t += dt
	if _t < 0.2: return
	var s := _t
	_t = 0.0
	tick(s)

func tick(s: float) -> void:
	if beast.moving: return
	var want := "free" if G.flag("croc_free") else "fed" if _fed() else "lurk"
	if want != mode: go(want)
	match mode:
		"lurk": _lurk(s)
		"fed": _ashore(_feed_hex())
		"free": _free_life()

func _fed() -> bool: return G.flag("croc_fed") and int(G.state.get("time", 0)) - int(G.num("croc_fed_at")) < FED

func go(what: String) -> void:
	mode = what
	bait = 0.0
	_names()

func _feed_hex() -> Vector2i:
	var c: Array = map.def.get("croc", {}).get("feed", [beast.hex.x, beast.hex.y])
	return Vector2i(int(c[0]), int(c[1]))

func _ashore(to: Vector2i) -> void:
	## Out of the water to a place on the bank, and there it lies.
	if beast.hex == to or (not in_water() and MapView.hex_dist(beast.hex, to) <= 1): return
	beast.speed = 2.2
	if in_water():
		var off := _nearest(deep, to)
		if beast.hex != off and MapView.hex_dist(beast.hex, off) > 1:
			beast.walk(_swim_path(off))
			return
		_rings(beast.hex, 1.5)
		Audio.sfx("water_splash", 0.1, _loud(beast.hex) - 5.0)
		beast.face_hex(to)
		_look(LAND)
		var t := to
		if map.occ.has(t): t = map.free_hex_near(to)
		_slide(beast, t, 2.4)
		beast.play("idle")
	else: beast.walk(map.find_path(beast.hex, to, beast))

func _back() -> void:
	## From the bank into the water.
	if in_water(): return
	var off := _nearest(deep, beast.hex)
	beast.face_hex(off)
	await _slide(beast, off, 0.9)
	_look(WET)
	_rings(off, 1.6)
	Audio.sfx("water_splash", 0.1, _loud(off) - 3.0)

func _free_life() -> void:
	## Without the iron: by day it lies on the mud in the sun with its mouth open, by night it is somewhere out there.
	if _by_day(): _ashore(_feed_hex())
	elif not in_water(): _back()
	else: _drift()

func _by_day() -> bool:
	var h := fposmod(float(G.state["time"]), 1440.0) / 60.0
	return h >= 8.0 and h < 19.0

func _drift() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next: return
	_next = now + randf_range(9.0, 24.0)
	var t: Vector2i = deep[randi() % deep.size()]
	if MapView.hex_dist(t, beast.hex) > 14: return
	beast.speed = 1.3
	beast.walk(_swim_path(t))

func _lurk(s: float) -> void:
	var p = map.player
	if not in_water(): _back(); return
	var d := MapView.hex_dist(beast.hex, p.hex)
	var edge := _nearest(deep, p.hex)
	if MapView.hex_dist(edge, p.hex) > SEEN or p.dead: bait = 0.0; _drift(); return
	var spot := spot_for(p.hex, beast.hex)
	if spot.x < 0:
		# somebody walks along outside the rocks: it keeps level with them, well out
		bait = maxf(0.0, bait - s)
		if d > 9 and edge != beast.hex: beast.speed = 1.5; beast.walk(_swim_path(edge))
		elif d <= 12: beast.face_hex(p.hex)
		_notice(d)
		return
	_notice(d)
	bait += s * (0.5 if p.sneaking else 1.0)
	if bait > 1.5 and not _told:
		_told = true
		G.say("The eyes in the water have turned towards you. They are nearer than they were.", "bad")
	if beast.hex != spot and MapView.hex_dist(beast.hex, spot) > 2: beast.speed = 2.0; beast.walk(_swim_path(spot))
	else: beast.face_hex(p.hex)
	if bait > WAIT:
		bait = 0.0
		_told = false
		map.ext["boss"].provoke(beast)

func _notice(d: int) -> void:
	if d > 15 or G.flag("croc_seen") or not map.los(map.player.hex, beast.hex): return
	G.set_flag("croc_seen")
	_rings(beast.hex, 0.8)
	G.say("Two knobs lie on the water, a hand apart, that weren't there before. The leaves drift. They don't.", "quest")

# ================================================================ the fight: what the boss engine asks
func soak(_a, dmg: int, dtype: String, att) -> int:
	if not in_water() or held != null or att == beast: return dmg
	if dtype == "electric": return int(round(dmg * 1.3))
	if dtype == "explosive": return dmg
	if not get_meta("said", 0) == map.combat.round_no:
		set_meta("said", map.combat.round_no)
		G.say("Most of it goes into the water. Blasts and current would get through; or wait until it comes out.", "dim")
	return maxi(1, int(round(dmg * 0.3)))

func _foes() -> Array:
	var out: Array = map.combat.enemies_of(beast)
	out.sort_custom(func(x, y): return MapView.hex_dist(beast.hex, x.hex) < MapView.hex_dist(beast.hex, y.hex))
	return out

func prepare(_c, a, tok: int) -> void:
	## Its turn, before it announces anything: back into the water, and to where it can get at somebody.
	G.set_flag("croc_met")
	_names()
	if held != null: return
	if _rest:
		_rest = false
		prey = null
		return
	var last := String(map.ext["boss"].phase_of(a).get("id", "")) == "ashore"
	if last or hunting > 0:
		hunting -= 1
		if in_water(): await _come_out()
		return
	if not in_water():
		beached = false
		await _back()
		if map.combat._stale(a, tok): return
	var spot := Vector2i(-1, -1)
	for f in _foes():
		spot = spot_for(f.hex, a.hex)
		if spot.x >= 0: prey = f; break
	if spot.x < 0:
		dry += 1
		prey = null
		if dry >= DRY: dry = 0; hunting = 3; await _come_out()
		return
	dry = 0
	map.combat.progress()
	await map.combat._walk(a, _swim_path(spot), 7.0)
	if is_instance_valid(a) and not a.dead and prey != null: a.face_hex(prey.hex)

func _come_out() -> void:
	var foes := _foes()
	if foes.is_empty(): return
	var to := Vector2i(-1, -1)
	var bd := 9999
	for t in deep:
		if int(wet[t]) > DEEP + 1: continue
		for n in [Vector2i(0, 5), Vector2i(0, -5), Vector2i(5, 0), Vector2i(-5, 0)]:
			var b: Vector2i = t + n
			if not map.inside(b) or map.is_blocked(b) or map.occ.has(b) or not _clear(t, b): continue
			var d := MapView.hex_dist(b, foes[0].hex) + MapView.hex_dist(t, beast.hex) / 3
			if d < bd: bd = d; to = b
	if to.x < 0: return
	await map.combat._walk(beast, _swim_path(_nearest(deep, to)), 7.0)
	if beast.dead: return
	beast.face_hex(to)
	_look(LAND)
	Audio.sfx("water_splash", 0.05, 0.0)
	_rings(beast.hex, 1.6)
	await _slide(beast, to, 0.5)
	G.say("It comes out of the water. It is longer than you had been counting on.", "bad")
	map.combat.progress()

func turn(_c, a, _tok: int) -> bool:
	## What is left of its turn. In the water it waits; on land it goes on as any animal would (true: done, false: the stock AI).
	if not in_water() and not beached and held == null: return false
	a.c["ap"] = 0
	return true

func usable(a, ab: Dictionary) -> bool:
	match String(ab.get("id", "")):
		"lunge": return held == null and in_water() and prey != null and is_instance_valid(prey) and spot_for(prey.hex, a.hex).x >= 0
		"roll": return held != null
	return held == null and not in_water()

func aim(a, ab: Dictionary) -> Dictionary:
	if String(ab.get("id", "")) == "roll": return {"tgt": held, "at": held.hex, "hexes": [held.hex]}
	var t = prey
	var out: Array = []
	for h in map.ext["boss"]._line(a.hex, t.hex, LAND_LEN + 1): if not wet.has(h): out.append(h)
	if not out.has(t.hex): out.append(t.hex)
	return {"tgt": t, "at": t.hex, "hexes": out}

func before(a, p: Dictionary) -> void:
	if String(p["ab"].get("id", "")) != "lunge": return
	# as far as the first one in its way, or to the end of its line
	var stop: Vector2i = a.hex
	var way: Array = []
	for h in p["hexes"]:
		way.append(h)
		if map.occ.has(h) and map.occ[h] != a and not map.occ[h].dead: break
		if not map.is_blocked(h): stop = h
	p["hexes"] = way
	if not way.is_empty(): a.face_hex(way[-1])
	_look(LAND)
	Audio.sfx("water_splash", 0.05, 2.0)
	_rings(a.hex, 1.8)
	a.play("melee")
	if stop != a.hex: await _slide(a, stop, 0.34)
	else: await get_tree().create_timer(0.25).timeout

func after(a, p: Dictionary, victims: Array) -> void:
	match String(p["ab"].get("id", "")):
		"lunge":
			var v = null
			for o in victims:
				if is_instance_valid(o) and not o.dead and not o.c.get("unconscious", false) and (v == null or MapView.hex_dist(a.hex, o.hex) < MapView.hex_dist(a.hex, v.hex)): v = o
			if v == null or a.dead:
				beached = not a.dead and not in_water()
				_rest = true
				if in_water(): _look(WET)
				return
			await _drag(a, v)
		"roll":
			if held != null: await let_go(true)
			_rest = true

func _drag(a, v) -> void:
	## Back where it came from, with somebody in its jaws: they end up in the shallows, it behind them in the deep.
	var off := _nearest(deep, a.hex)
	var dir := (Vector2(v.hex - off)).normalized()
	var w := Vector2i((Vector2(off) + dir * 2.4).round())
	if not wet.has(w) or map.occ.has(w): w = off + Vector2i(signi(int(round(dir.x))), signi(int(round(dir.y))))
	a.face_hex(v.hex)
	held = v
	v.path = []
	v.moving = false
	if v.rest != "": v.get_up()
	G.status_add(v.c, "held", 4)
	G.say("It goes backwards, and %s with it. The water closes over the mud." % ("you go" if v == map.player else String(v.c.get("name", "somebody")) + " goes"), "bad")
	Audio.sfx("water_splash", 0.05, 0.0)
	_slide(a, off, 0.7)
	await _slide(v, w, 0.7)
	if not is_instance_valid(a) or a.dead: return
	_look(WET)
	a.face_hex(v.hex)
	v.float_text("Held", Color("ff5a48"))
	v.c["ap"] = mini(int(v.c.get("ap", 0)), Rules.max_ap(v.c))
	_foam(v)
	_rings(w, 1.4)
	G.changed.emit()

func let_go(thrown := false) -> void:
	## Whoever it had is back on the bank.
	var v = held
	held = null
	_foam(null)
	if beast != null and is_instance_valid(beast) and not beast.dead and in_water(): _look(WET)
	if v == null or not is_instance_valid(v): return
	if v.c.get("statuses") is Dictionary: v.c["statuses"].erase("held")
	if wet.has(v.hex) or map.is_blocked(v.hex):
		var to := _dry_near(v.hex)
		Audio.sfx("water_splash", 0.1, -2.0)
		await _slide(v, to, 0.45 if thrown else 0.8)
	G.changed.emit()

func cut_short(_a, p: Dictionary) -> bool:
	## Was it hurt so badly since it took hold that it lets go?
	if String(p["ab"].get("id", "")) != "roll" or held == null: return false
	if float(p.get("taken", 0)) < float(p["ab"].get("interrupt", 8)) / 100.0 * Rules.max_hp(beast.c): return false
	beast.float_text("It lets go", Color("7dffb0"))
	return true

# ================================================================ when it is over
func _over() -> void:
	if beast == null or not is_instance_valid(beast): return
	if held != null: let_go()
	beached = false
	_rest = false
	hunting = 0
	dry = 0
	bait = 0.0
	if beast.dead or G.flag("croc_free"): return
	# they have got away: it goes back to where it was, and licks its wounds
	G.set_hostile(String(beast.c.get("team", "")), false)
	beast.hostile_now = false
	beast.c["hp"] = mini(Rules.max_hp(beast.c), int(beast.c["hp"]) + int(Rules.max_hp(beast.c) * 0.35))
	beast.refresh_bar()
	map.refresh_hostility()
	if not in_water(): _back()

func _killed(tgt, _att) -> void:
	if tgt != beast:
		if tgt == held: let_go()
		return
	if held != null: let_go()
	if not wet.has(tgt.hex): return
	# nobody has to swim for what it leaves: the swell carries it to the bank
	var to := _dry_near(tgt.hex)
	await get_tree().create_timer(1.1).timeout
	if not is_instance_valid(tgt): return
	G.say("The swell turns it over, and pushes it against the bank.", "dim")
	await _slide(tgt, to, 2.2)
	if not is_instance_valid(tgt): return
	tgt.c["sprite"] = LAND
	tgt.rebuild()
	tgt._set_frame(25)
