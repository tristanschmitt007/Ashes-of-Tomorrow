extends Node
## What people do all day (scripts/world/ext/daily.gd), headless:  godot --headless --path . -- --test=t_daily
##  * Raiders at a campfire sit round it in the evening, sleep there at night, one keeps watch, the watch changes at two.
##  * Steps near a sleeper wake them, sneaking does not; a fight gets everybody up.
##  * Somebody with a day of their own sits on the chair, works, lies in the bed, and walks from one to the other.
##  * Rain drives people under a roof, at night they sleep there. Somebody whose "if" comes true walks in from "arrive".
##  * Two near each other talk, each conversation once a day. Far away nobody walks: they are simply where they should be.
##  * Companions sit by the fire after dark and sleep round the player's bag.
##  * Eisenheim: everybody of data/daily.json finds their place at any hour; a caravan has a fire and sleeps by it.
const RS := preload("res://scripts/world/restsheet.gd")
var main
var fails := 0
var gs: GameScreen
var m: MapView
var d                       # ext/daily.gd
var _day := 10

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _field(id: String, props: Array, actors: Array, w := 34, h := 24, zones: Array = []) -> Dictionary:
	var rows: Array = []
	for y in h: rows.append("c".repeat(w))
	return {"id": id, "name": "Test " + id, "w": w, "h": h, "outdoor": true, "safe": true, "ambient": [0.6, 0.6, 0.6],
		"floor": rows, "floor_key": {"c": "dirt"}, "walls": [], "wall_key": {"#": "concrete"}, "props": props, "actors": actors,
		"exits": [], "zones": zones, "triggers": [], "spawns": {"default": [3, 3]}}

func _enter(id: String, def: Dictionary, h: float, spawn := "default") -> void:
	G.state["time"] = _day * 1440 + int(h * 60.0)
	if not def.is_empty(): G.state["maps"][id] = {"def": def}
	G.state["weather"] = "clear"
	await gs.enter_map(id, spawn)
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	d = m.ext.get("daily")
	d.set_process(false)                      # the test moves the hands
	d._talk_t = 1e9
	m.set_weather("clear")

func _at(h: float) -> void:
	## That hour of this day; the clock never runs back.
	var t := _day * 1440 + int(h * 60.0)
	if t < int(G.state["time"]):
		_day += 1
		t += 1440
	G.state["time"] = t
	d._process(0.5)

func _walk(who: Array, secs: float) -> void:
	for i in int(secs / 0.1):
		for a in who: a._process(0.1)
		if i % 5 == 0: d._process(0.5)

func _who(id: String) -> Actor:
	for a in m.actors:
		if a.id == id: return a
	return null

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await _test_camp()
	await _test_own()
	await _test_inside()
	await _test_rain_and_arrival()
	await _test_rain_at_night()
	await _test_movement()
	await _test_far()
	await _test_party()
	await _test_eisenheim()
	if fails == 0: print("DAILY OK")
	else: print("DAILY: %d checks FAILED" % fails)
	get_tree().quit()

func _camp_men() -> Array:
	return ["r1", "r2", "r3"].map(func(i): return _who(i))

func _count(kind: String) -> int:
	return _camp_men().filter(func(a): return a.rest != "" and (a.rest == "lie") == (kind == "lie")).size()

func _test_camp() -> void:
	print("raiders at a fire")
	var folk: Array = []
	for i in 3: folk.append({"tpl": "raider_scav", "id": "r%d" % (i + 1), "x": 19 + i, "y": 12 + i, "wander": 2})
	await _enter("t_daily_a", _field("t_daily_a", [{"id": "f", "prop": "campfire", "x": 18, "y": 14}], folk), 12.0)
	for a in _camp_men(): a.aware = false
	ok(_camp_men().all(func(a): return d.plan_of(a).size() == 3 and a.rest == ""), "three with a day each, and on their feet at noon")
	_at(20.5)
	ok(_count("sit") == 3, "half past eight: they sit round the fire (%s)" % [_camp_men().map(func(a): return a.rest)])
	_at(23.5)
	ok(_count("lie") == 2 and _count("sit") == 1, "half past eleven: two lie, one sits up (%s)" % [_camp_men().map(func(a): return a.rest)])
	var first: Actor = _camp_men().filter(func(a): return a.rest != "lie")[0]
	ok(d.state(first) == "watch" and not first.c.get("asleep", false), "  %s keeps watch" % first.id)
	ok(d.sleepers().size() == 2 and d.sleepers().all(func(a): return a.c.get("asleep", false)), "  those who lie sleep")
	var ats: Array = _camp_men().map(func(a): return a._rest_at[1])
	var fire := Vector2(18.5, 14.5)
	ok(ats.all(func(q): return q.distance_to(fire) > 0.9 and q.distance_to(fire) < 4.5), "  all beside the fire, nobody in it (%s)" % [ats.map(func(q): return snappedf(q.distance_to(fire), 0.1))])
	ok(ats[0].distance_to(ats[1]) > 0.9 and ats[1].distance_to(ats[2]) > 0.9 and ats[0].distance_to(ats[2]) > 0.9, "  and nobody on another (%s)" % [ats])
	# --- the one who sits up: legs out, but not into the fire, and no shop talk at midnight
	var near := 9.0
	var backs := 0
	for i in 40:
		d._wake(first, false)
		d._place(first)
		if first.rest != "back": continue
		backs += 1
		near = minf(near, (first._rest_at[1] as Vector2).distance_to(fire))
		d._carry_on(first, d._st[first], d._st[first]["spot"])
		if first.rest != "back": near = 0.0
	ok(backs == 0 or near >= 1.6, "  who leans back sits further off: %d of 40 times, never nearer than %.2f m" % [backs, near])
	ok(d.night_line(first) != "" and d.night_line(d.sleepers()[0]) == "", "  it has something to say at night, those asleep have not (%s)" % d.night_line(first))
	m._bark_cd = 0.0
	for a in _camp_men(): a.bark_t = 0.0
	for i in 20:
		m._bark_cd = 0.0
		m._ambient_bark()
	ok(d.sleepers().all(func(a): return a.bark_t <= 0.0), "  nobody talks asleep")
	_at(3.0)
	var second: Array = _camp_men().filter(func(a): return a.rest != "lie")
	ok(second.size() == 1 and second[0] != first, "three in the morning: somebody else sits up")
	# --- steps
	var s: Actor = d.sleepers()[0]
	var px = m.ext["pathing"]
	m.player.teleport(m.free_hex_near(s.hex + Vector2i(-2, 0)))
	for i in 12: d._process(0.5)
	ok(s.rest == "lie", "somebody who stands still beside a sleeper does not wake them")
	for i in 12:
		px._noise_t = px._now
		px._noise_at = m.player.hex
		px._noise_r = 9.0
		d._process(0.5)
	ok(s.rest == "" and not s.c.get("asleep", false), "running steps two hexes away do")
	_at(4.0)
	d._process(0.5)
	m.player.teleport(Vector2i(3, 3))
	ok(_count("lie") >= 1, "at four they sleep again")
	m.combat.active = true
	d._process(0.5)
	ok(_camp_men().all(func(a): return a.rest == "" and not a.c.get("asleep", false)), "a fight: everybody is up")
	m.combat.active = false
	_at(8.0)
	d._process(0.5)
	ok(_camp_men().all(func(a): return a.rest == ""), "at eight nobody is in bed")
	# --- what they say to each other
	_at(20.5)
	m.player.teleport(m.free_hex_near(Vector2i(15, 14)))
	for a in _camp_men():
		a.hostile_now = false
		a.aware = false
	var lines := {}
	var talks := 0
	for i in 6:
		d._talk = {}
		if not d.begin_talk(): continue
		talks += 1
		lines[d.chatter()["lines"]] = true
		d._chat(0.1)
	ok(talks >= 3 and lines.size() == talks, "by the fire they talk: %d conversations, none of them twice" % talks)
	d._talk = {}
	d._said = {}
	d.begin_talk()
	var one: Dictionary = d.chatter()
	d._chat(0.1)
	ok(not one.is_empty() and one["i"] == 1 and one["a"].bark_t > 0.0, "  the first line stands over the first one's head")
	d._chat(9.0)
	ok(d.chatter().get("i", 0) == 2 and one["b"].bark_t > 0.0, "  the second one answers")

func _test_own() -> void:
	print("a day of one's own")
	var own := [[7, "seat", 10, 10], [12, "work", 20, 12, 6], [18, "guard", [[8, 16, 0], [12, 16, 4]]], [21, "sleep", 24, 6]]
	await _enter("t_daily_b", _field("t_daily_b", [{"id": "c", "prop": "bench", "x": 10, "y": 10}, {"id": "b", "prop": "bed", "x": 24, "y": 6}],
		[{"tpl": "traveller_m", "id": "t1", "x": 15, "y": 8, "daily": own}, {"tpl": "traveller_f", "id": "t2", "x": 25, "y": 15}]), 9.0)
	var a := _who("t1")
	var b := _who("t2")
	ok(a.rest in d.CHAIRS and (a._rest_at[1] as Vector2).distance_to(Vector2(11, 10.5)) < 1.2, "at nine on the bench (%s)" % a.rest)
	ok(d.plan_of(b).is_empty() and b.rest == "", "somebody without a day and without a fire just stands there")
	_at(11.9)
	_at(12.05)
	ok(a.rest == "" and a.moving, "at noon: up and on the way")
	_walk([a], 20.0)
	ok(a.hex == Vector2i(20, 12) and d.state(a) == "work" and a.facing == 6, "  to work (%s, %s)" % [a.hex, d.state(a)])
	_at(17.95)
	_at(18.1)
	_walk([a], 60.0)
	ok(d.state(a) in ["guard", ""] and a.hex.y >= 13, "in the evening on the rounds (%s, %s)" % [a.hex, d.state(a)])
	_at(20.95)
	_at(21.1)
	_walk([a], 40.0)
	ok(a.rest == "lie" and (a._rest_at[1] as Vector2).distance_to(Vector2(25, 6.5)) < 1.0 and float(a._rest_at[2]) > 0.2, "at nine in bed (%s at %s)" % [a.rest, a._rest_at])
	d.spoken_to(a)
	ok(a.rest == "" and a.bark_t > 0.0, "spoken to: gets up and says so")
	d._process(0.5)
	ok(a.rest == "", "  and stays up for a while")
	_at(3.0)
	ok(a.rest == "lie", "  later back in bed")

func _test_inside() -> void:
	print("in a house nobody else can enter")
	var own := [[8, "inside", 20, 11, 20, 7], [17, "stand", 8, 16, 0]]
	var def := _field("t_daily_in", [], [{"tpl": "traveller_m", "id": "t1", "x": 15, "y": 14, "daily": own}, {"tpl": "raider_thug", "id": "r1", "x": 21, "y": 13}])
	def["blocks"] = [[18, 5, 5, 5, 1]]
	await _enter("t_daily_in", def, 7.0)
	var a := _who("t1")
	var r := _who("r1")
	ok(a.visible and a.hex != Vector2i(20, 7), "at seven outside (%s)" % a.hex)
	_at(7.95)
	_at(8.1)
	ok(a.visible and a.moving, "at eight on the way to the door")
	_walk([a], 20.0)
	ok(not a.visible and a.hex == Vector2i(20, 7) and a.c.get("inside", false), "  in at the door and out of sight (%s, %s)" % [a.hex, d.state(a)])
	ok(not d._talks_now(a), "  nobody hears them talk")
	m.combat.start(r)
	await get_tree().process_frame
	ok(m.in_combat and not m.combat.order.has(a), "a fight before the door is none of theirs")
	d._process(0.5)
	ok(not a.visible, "  and does not bring them out")
	m.combat.stop()
	r.hostile_now = false
	r.c["team"] = "neutral"
	for i in 5: await get_tree().process_frame
	_at(16.9)
	_at(17.05)
	ok(a.visible and not a.c.get("inside", false), "at five out again")
	_walk([a], 30.0)
	ok(a.hex == Vector2i(8, 16), "  and to where they belong (%s)" % a.hex)
	await _enter("t_daily_in2", def.duplicate(true), 12.0)
	a = _who("t1")
	ok(not a.visible and a.hex == Vector2i(20, 7), "who comes at noon finds them inside already")
	_at(20.0)
	ok(a.visible, "  and sees them come out")

func _test_rain_at_night() -> void:
	print("rain in the night")
	await _enter("t_daily_n", _field("t_daily_n", [{"id": "c", "prop": "campfire", "x": 12, "y": 12}],
		[{"tpl": "traveller_m", "id": "n1", "x": 14, "y": 12, "daily": [[0, "sleep", 12, 12], [8, "stand", 14, 14, 2]]},
		 {"tpl": "traveller_f", "id": "n2", "x": 10, "y": 12, "daily": [[0, "sleep", 12, 12], [8, "stand", 10, 14, 2]]},
		 {"tpl": "traveller_m", "id": "n3", "x": 12, "y": 14, "daily": [[0, "sleep", 12, 12], [8, "stand", 12, 16, 2]]}], 34, 24,
		[{"id": "h", "x": 16, "y": 8, "w": 6, "h": 5, "name": "Hut", "roof": "t_house"}]), 2.0)
	var sky = m.ext["sky"]
	var ns: Array = ["n1", "n2", "n3"].map(func(i): return _who(i))
	ok(ns.filter(func(x): return x.rest == "lie" and sky.open_at(x.hex)).size() == 2, "a dry night: two asleep by the fire, one on watch")
	m.set_weather("storm")
	for i in 60: d._process(0.5)
	_walk(ns, 20.0)
	for i in 20: d._process(0.5)
	var dry: Array = ns.filter(func(x): return x.rest == "lie" and not sky.open_at(x.hex))
	ok(dry.size() == 2 and ns.all(func(x): return not sky.open_at(x.hex)), "it rains: all under the roof, two of them asleep there")
	if dry.size() == 2: ok(dry[0]._rest_at[1].distance_to(dry[1]._rest_at[1]) > 0.9, "  not on top of each other")
	m.set_weather("clear")
	for i in 40: d._process(0.5)
	ok(dry.all(func(x): return x.rest == "lie" and not sky.open_at(x.hex)), "it stops: they sleep on")
	for x in ns: d._place(x)
	m.set_weather("storm")
	for x in ns: d._st[x].erase("roof_bed"); d._place(x)
	ok(ns.filter(func(x): return x.rest == "lie" and not sky.open_at(x.hex)).size() == 2, "entering the map in the rain: asleep under the roof at once")

func _test_movement() -> void:
	print("sitting down, moving, getting up")
	var full := {"cross": 8, "fire": 8, "warm": 8, "back": 8, "doze": 8, "down": 8, "seat": 4, "lean": 4, "talk": 4, "drop": 4, "up": 4, "left": 4, "lie": 4, "side": 4, "bed": 2, "bunk": 2}
	for sheet in RS.man():
		if not RS.has(sheet, "cross"): continue
		var e: Dictionary = RS.man()[sheet]
		var t := DB.tex("fx/%s.png" % sheet)
		ok(t != null and full.keys().all(func(q): return RS.count(sheet, q) >= (1 if q in ["up", "left"] else 2) and int(e["poses"][q][2]) == full[q]) and (e["cells"] as Array).all(func(c): return c[0] + c[2] <= t.get_width() and c[1] + c[3] <= t.get_height()), "%s: %d pictures" % [sheet, (e["cells"] as Array).size()])
	await _enter("t_daily_m", _field("t_daily_m", [{"id": "c", "prop": "campfire", "x": 12, "y": 12}, {"id": "b", "prop": "bed", "x": 4, "y": 4}, {"id": "k", "prop": "bunk", "x": 8, "y": 4}, {"id": "s", "prop": "bench", "x": 20, "y": 10}],
		[{"tpl": "traveller_m", "id": "g1", "x": 14, "y": 12, "daily": [[0, "stand", 14, 12]]}]), 12.0)
	var a := _who("g1")
	var stood := a.position
	ok(a.settle("cross", 4, Vector2(13.7, 12.5)) and a._rpose == "down" and (a.position + a._rest.position).distance_to(stood) < 3.0, "it goes down from where it stood (%s)" % a._rpose)
	var seen := {}
	for i in 40:
		a._process(0.05)
		seen[a._rpose] = true
	ok(a._rpose == "cross" and seen.has("down") and (a.position + a._rest.position).distance_to(MapView.w2s(13.7, 12.5)) < 1.0, "and sits on the ground")
	seen = {}
	for i in 4000:                            # by chance: the next picture comes after some seconds, and may be the same one
		a._process(0.1)
		seen[a._rk] = true
		if seen.size() == RS.count("rest_" + String(a.c["sprite"]), "cross"): break
	ok(seen.size() == RS.count("rest_" + String(a.c["sprite"]), "cross"), "it moves a little now and then (%s)" % [seen.keys()])
	a.get_up(true)
	ok(a.rest == "" and a._rising and not a._body.visible, "on the way up")
	a.walk([a.hex + Vector2i(1, 0)])
	a._process(0.05)
	ok(a._rising and a.moving, "  the first step waits for it")
	for i in 30: a._process(0.05)
	ok(not a._rising and a._body.visible and a._rest == null, "up and walking")
	for i in 40: a._process(0.05)
	# --- the bed on the ground stays when its owner gets up, and is under them again when they lie down
	a.settle("lie", 0, Vector2(14.0, 14.0), 0.0, true)
	ok(a._bed == null and get_tree().get_nodes_in_group("left_beds").is_empty(), "asleep on the ground: one bed, the one in the picture")
	a.get_up(true)
	var left := get_tree().get_nodes_in_group("left_beds")
	ok(left.size() == 1 and left[0] == a._bed and left[0].position.distance_to(MapView.w2s(14.0, 14.0)) < 1.0 and left[0].z_index < 0, "up: the empty bed lies where it was, under everybody's feet")
	for i in 40: a._process(0.05)
	a.settle("lie", 0, Vector2(14.0, 14.0), 0.0, true)
	await get_tree().process_frame
	ok(a._bed == null and get_tree().get_nodes_in_group("left_beds").is_empty(), "  back in it: no second bed")
	a.get_up(false)
	a.settle("lie", 0, Vector2(5.0, 4.5), d.BED_LIFT, true)
	await get_tree().process_frame
	a.get_up(false)
	ok(a._bed == null, "  nothing is left of a bed with legs")
	a.settle("lie", 0, Vector2(5.0, 4.5), d.BED_LIFT, true)
	ok(a._rpose == "bed" and a._ra.visible, "in a bed at once")
	a.settle("lie", 0, Vector2(9.0, 4.5), d.BUNK_LIFT, true)
	a._process(0.7); a._process(0.7)
	ok(a._rpose == "bunk", "on the upper bunk (%s)" % a._rpose)
	a.play("hit")
	ok(a.rest == "" and not a._rising and a._body.visible, "who is hit is on their feet at once")
	for pid in ["b", "k", "s"]:
		var nd: Node2D = m.props[pid]["node"]
		var pd: Dictionary = m.props[pid]["def"]
		var mid := MapView.w2s(float(pd["x"]) + 1.0, float(pd["y"]) + 0.5).y
		ok(nd.get_children().all(func(q): return q.position.y <= mid + 1.0), "%s is drawn before whoever is on it" % pd["prop"])

func _test_rain_and_arrival() -> void:
	print("rain, and somebody new")
	G.set_flag("t_daily_come", false)
	await _enter("t_daily_c", _field("t_daily_c", [{"id": "c", "prop": "bench", "x": 10, "y": 10}],
		[{"tpl": "traveller_m", "id": "t1", "x": 14, "y": 8, "daily": [[0, "stand", 14, 12, 2]]},
		 {"tpl": "traveller_f", "id": "t2", "x": 22, "y": 14, "arrive": [30, 20], "if": "flag('t_daily_come')", "daily": [[0, "post"]]}], 34, 24,
		[{"id": "h", "x": 16, "y": 8, "w": 6, "h": 5, "name": "Hut", "roof": "t_house"}]), 12.0)
	var a := _who("t1")
	var sky = m.ext["sky"]
	ok(a.hex == Vector2i(14, 12) and sky.open_at(a.hex), "in the open")
	m.set_weather("storm")
	for i in 40: d._process(0.5)
	_walk([a], 15.0)
	ok(not sky.open_at(a.hex) and d.state(a) == "shelter", "a storm: under the roof (%s)" % a.hex)
	m.set_weather("clear")
	for i in 40: d._process(0.5)
	_walk([a], 15.0)
	ok(a.hex == Vector2i(14, 12), "  and back when it is over (%s)" % a.hex)
	ok(_who("t2") == null, "one who has not come yet is not there")
	G.set_flag("t_daily_come", true)
	for i in 12: d._process(0.5)
	var b := _who("t2")
	ok(b != null and m.hex_dist(b.hex, Vector2i(30, 20)) <= 3, "when the time has come they stand at the way in (%s)" % [b.hex if b != null else null])
	if b == null: return
	_walk([b], 20.0)
	ok(b.hex == Vector2i(22, 14), "  and walk to their place (%s)" % b.hex)
	for i in 12: d._process(0.5)
	ok(m.actors.filter(func(q): return q.id == "t2").size() == 1, "  once")

func _test_far() -> void:
	print("far away")
	await _enter("t_daily_d", _field("t_daily_d", [], [{"tpl": "traveller_m", "id": "t1", "x": 110, "y": 8, "daily": [[0, "stand", 110, 12, 2], [12, "stand", 96, 12, 4]]}], 130, 24), 11.9)
	var a := _who("t1")
	ok(a.hex == Vector2i(110, 12), "a hundred steps away")
	_at(12.05)
	ok(a.hex == Vector2i(96, 12) and not a.moving, "nobody sees them walk: the hour strikes and they are there (%s)" % a.hex)

func _test_party() -> void:
	print("the player's companions")
	G.add_companion("mara_voss")
	G.add_companion("elias_reed")
	G.remove_item(G.player, "bedroll", G.count_item(G.player, "bedroll"))
	G.add_item(G.player, G.make_item("bedroll", 1))
	for fire in [true, false]:
		var id := "t_daily_e" if fire else "t_daily_f"
		var def := _field(id, [{"id": "f", "prop": "campfire", "x": 16, "y": 12}] if fire else [], [])
		def["spawns"] = {"default": [14, 12]}
		await _enter(id, def, 20.5)
		var folk: Array = m.actors.filter(func(a): return a.c.get("companion", false))
		ok(folk.size() == 2, "two travel along" if fire else "  (another evening, no fire)")
		if fire:
			for i in 16: d._process(0.5)
			ok(folk.all(func(a): return d._party.has(a)), "the player stands by the fire after dark: they look for a seat")
			_walk(folk, 12.0)
			ok(folk.all(func(a): return a.rest in d.SITS), "  and sit down (%s)" % [folk.map(func(a): return a.rest)])
			m.ext["companions"].follow(folk[0])
			ok(folk[0].rest != "", "  they stay seated while the player is near")
			m.player.teleport(Vector2i(28, 20))
			for a in folk: m.ext["companions"].follow(a)
			ok(folk.all(func(a): return a.moving and a.rest == ""), "  and come along when the player goes")
			m.player.teleport(Vector2i(14, 12))
			for k in 4:
				for a in folk: m.ext["companions"].follow(a)
				_walk(folk, 3.0)
		var sl = m.ext["sleep"]
		sl.set_process(false)
		gs.open_window("rest")
		gs.window.set_hours(3)
		gs.window.lie_down()
		for i in 2000:
			if sl.phase == "walk": m.player._process(0.05)
			for a in folk: a._process(0.05)
			sl._process(0.05)
			if i % 8 == 0: d._process(0.4)
			if sl.phase == "night" or sl.phase == "": break
		var rests: Array = folk.map(func(a): return a.rest)
		ok(rests.count("lie") == 1 and rests.filter(func(q): return q in d.SITS).size() == 1, "the player sleeps: one lies down, one sits up (%s)" % [rests])
		var bag: Vector2 = sl.place.get("at", Vector2.ZERO)
		ok(folk.all(func(a): return a.rest == "" or not d._across(a._rest_at[1], a.rest == "lie", int(a._rest_at[0]), bag, int(sl.place["dir"]))), "  beside the player's bag, not on it")
		for i in 3000:
			sl._process(0.05)
			if sl.phase == "": break
		ok(folk.all(func(a): return a.rest == "") and sl.phase == "", "  in the morning everybody is up")
		for i in 2: await get_tree().process_frame
		gs.close_window()

	G.state["companions"] = []

func _test_eisenheim() -> void:
	print("Eisenheim")
	await _enter("eisenheim", {}, 12.5, "from_world")
	d.settle_all()                            # it may have rained in the moment of arrival, and then they came out of the wet
	var own: Array = m.actors.filter(func(a): return is_instance_valid(a) and not d.plan_of(a).is_empty())
	ok(own.size() >= 20, "%d people with a day of their own" % own.size())
	var cv = m.ext["caravans"]
	var ids: Array = cv.here.keys()
	ok(not ids.is_empty(), "a caravan is in town (%s)" % [ids])
	for h in [12.5, 20.6, 23.5, 3.5, 6.8, 9.5]:
		_at(h)
		var lost: Array = []
		var odd: Array = []
		for a in own:
			if not is_instance_valid(a) or a.dead or not d._st.has(a): continue
			var t: Dictionary = d.target(a)
			if t.is_empty(): continue
			var far: int = m.hex_dist(a.hex, t["hex"])
			if far > maxi(2, int(t.get("r", 0)) + 1): lost.append("%s %s %d away from %s" % [a.id, t["do"], far, t["hex"]])
			if a.rest == "" and m.is_blocked(a.hex): odd.append(a.id)
		ok(lost.is_empty(), "%04.1f: everybody is where the day says (%s)" % [h, ", ".join(lost)])
		ok(odd.is_empty(), "  nobody stands in a wall (%s)" % ", ".join(odd))
		var lie := own.filter(func(a): return is_instance_valid(a) and a.rest == "lie").size()
		var sit := own.filter(func(a): return is_instance_valid(a) and a.rest != "" and a.rest != "lie").size()
		if h == 12.5: ok(lie == 0, "  nobody sleeps at noon")
		if h == 20.6: ok(sit >= 5, "  %d sit" % sit)
		if h == 23.5 or h == 3.5: ok(lie >= 10, "  %d sleep, %d sit" % [lie, sit])
		if h == 9.5: ok(lie <= 1, "  the town is up (%d asleep)" % lie)
		if h == 23.5 and not ids.is_empty():
			var folk: Array = cv.people(ids[0])
			ok(folk.any(func(a): return a.rest == "lie"), "  the travellers sleep by a fire (%s)" % [folk.map(func(a): return a.rest)])
	for id in ["eisenheim", "kreuzweg"]:
		if m.id != id: await _enter("t_daily_c", _field("t_daily_c", [], [], 34, 24), 2.0)
		m.set_weather("rain")                 # (the map that is left hands it on)
		G.state["time"] = _day * 1440 + 120 + 1440
		_day += 1
		await gs.enter_map(id, "from_world")
		await get_tree().process_frame
		m = gs.map
		d = m.ext["daily"]
		d.set_process(false)
		var sky = m.ext["sky"]
		var bed: Array = m.actors.filter(func(a): return is_instance_valid(a) and a.rest == "lie")
		var wet: Array = bed.filter(func(a): return sky.open_at(MapView.hex_at(a._rest_at[1])) and not (d._st.has(a) and (d._st[a]["spot"] as Dictionary).has("lift")) and not a.id.begins_with("ola"))      # (ola: the camps out in the land have no roof)
		var up: Array = m.actors.filter(func(a): return is_instance_valid(a) and d._st.has(a) and d.state(a) == "shelter")
		ok(m.weather == "rain" and bed.size() >= 12 and wet.size() <= 1, "%s, two at night in the rain: %d asleep, %d of them in the wet %s, %d under a roof on their feet %s" % [id, bed.size(), wet.size(), wet.map(func(a): return a.id), up.size(), up.map(func(a): return a.id)])
