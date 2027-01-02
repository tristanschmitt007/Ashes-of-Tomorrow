extends Node
## People who sell and people who buy (scripts/world/ext/trade.gd), headless:  godot --headless --path . -- --test=t_trade
##  * A seller stands behind a counter, looks at it, lays the hands on its board (leans, sorts, wipes), changes places behind it,
##    waves to somebody who walks by, and turns to the player who comes near.
##  * A customer goes from stall to stall, looks at the goods; the two talk and something is handed over the counter.
##  * The hands are drawn once more over the counter, and only while they lie on it. A fight ends all of it.
##  * Every seller of the towns by hand who has a counter stands where the hands reach it, and a customer can walk up to them.
var main
var fails := 0
var gs: GameScreen
var m: MapView
var d
var t

func ok(cond: bool, what: String) -> void:
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _enter(id: String, def: Dictionary, h: float, spawn := "default") -> void:
	G.state["time"] = 10 * 1440 + int(h * 60.0)
	if not def.is_empty(): G.state["maps"][id] = {"def": def}
	G.state["weather"] = "clear"
	await gs.enter_map(id, spawn)
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	d = m.ext.get("daily")
	t = m.ext.get("trade")
	for e in [d, t]: if e != null: e.set_process(false)          # the test moves the hands
	d._talk_t = 1e9

func _who(id: String) -> Actor:
	for a in m.actors:
		if is_instance_valid(a) and a.id == id: return a
	return null

func _run(who: Array, secs: float, seen := {}) -> Dictionary:
	## Lives through that time; what each one did with the hands on the way.
	for i in int(secs / 0.1):
		for a in who:
			a._process(0.1)
			if not seen.has(a.id): seen[a.id] = {}
			if a.gesture_id != "": seen[a.id][a.gesture_id] = int(seen[a.id].get(a.gesture_id, 0)) + 1
			if a.gesture_id != "" and Actor.ON_TOP.has(a.gesture_id) and a._over != null and a._over.visible: seen[a.id]["over"] = true
		if i % 5 == 0: d._process(0.5)
		t._process(0.1)
	return seen

func _put(a: Actor, hx: Vector2i) -> void:
	a.stop()
	a.moving = false
	m.move_actor(a, hx)
	a.position = MapView.hex_pos(hx)
	a.home = hx

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await _stall()
	await _towns()
	if fails == 0: print("TRADE OK")
	else: print("TRADE: %d checks FAILED" % fails)
	get_tree().quit()

func _stall() -> void:
	print("one stall")
	var rows: Array = []
	for y in 24: rows.append("c".repeat(34))
	var def := {"id": "t_trade", "name": "Test", "w": 34, "h": 24, "outdoor": true, "safe": true, "ambient": [0.6, 0.6, 0.6],
		"floor": rows, "floor_key": {"c": "dirt"}, "walls": [], "wall_key": {"#": "concrete"},
		"props": [{"id": "ta", "prop": "hd_table_1", "x": 10, "y": 11, "see_through": true}, {"id": "st", "prop": "hd_stall_1", "x": 10, "y": 9}],
		"actors": [{"tpl": "hd_townswoman", "id": "t_sell", "x": 11, "y": 10, "face": 2}, {"tpl": "hd_townswoman", "id": "t_buy", "x": 11, "y": 12, "face": 6}],
		"exits": [], "zones": [], "triggers": [], "spawns": {"default": [30, 20], "near": [12, 13]}}
	var Daily = load("res://scripts/world/ext/daily.gd")
	Daily.data()["t_trade"] = {"t_sell": [[0, "sell", 11, 10, 2, [[10, 10], [12, 10]]]], "t_buy": [[0, "browse", [[11, 12, 6], [12, 12, 6]]]]}
	await _enter("t_trade", def, 11.0)
	var s := _who("t_sell")
	var b := _who("t_buy")
	ok(s != null and b != null and s.can_gesture() and b.can_gesture(), "the two figures have the sheet with the hands")
	t._scan()
	ok(t.sellers() == [s], "one of them sells")
	var c: Dictionary = t.counter_of(s, 2)
	ok(not c.is_empty() and c["edge"] > 0.25 and c["edge"] < 0.6 and c["front"] > 1.0, "the counter is within reach of the hands: %s" % [c])
	ok(t.counter_of(s, 6).is_empty() and t.counter_of(s, 3).is_empty(), "behind and askew there is none")
	# (the player stands far from the stall but within sight)
	_put(m.player, Vector2i(24, 16))
	var seen := await _slow([s, b], 150.0)
	# (what they do next is left to chance: look on a little when something has not come up yet)
	for i in 6:
		if ["lean", "sort", "wipe", "talk", "give"].all(func(g): return seen["t_sell"].has(g)) and ["look", "take", "talk"].all(func(g): return seen["t_buy"].has(g)): break
		await _slow([s, b], 40.0, seen)
	print("    ", seen)
	for g in ["lean", "sort", "wipe", "talk", "give"]: ok(int(seen["t_sell"].get(g, 0)) > 0, "the seller: " + g)
	for g in ["look", "take", "talk"]: ok(int(seen["t_buy"].get(g, 0)) > 0, "the customer: " + g)
	ok(seen["t_sell"].get("over", false), "the hands are drawn over the counter")
	ok([10, 11, 12].has(s.hex.x) and s.hex.y == 10, "the seller is still behind the counter: %s" % s.hex)
	# the player comes near
	_put(m.player, Vector2i(s.hex.x + 2, 12))
	s.gesture("")
	_run([s, b], 12.0)
	ok(s.facing == t._towards(s, m.player) and t._st[s]["act"] == "attend", "the seller turns to the player who comes near (%d)" % s.facing)
	# somebody walks by
	_put(m.player, Vector2i(24, 16))
	_run([s], 8.0)
	t._st[s]["hail"] = 0.0
	_put(b, Vector2i(8, 15))
	b.walk([Vector2i(9, 15), Vector2i(10, 15), Vector2i(11, 15), Vector2i(12, 15), Vector2i(13, 15), Vector2i(14, 15)])
	var waved := false
	for i in 60:
		if i % 10 == 0 and not b.moving: b.walk([Vector2i(13, 15), Vector2i(12, 15), Vector2i(11, 15), Vector2i(10, 15)] if b.hex.x > 11 else [Vector2i(9, 15), Vector2i(10, 15), Vector2i(11, 15), Vector2i(12, 15)])
		t._st[s]["t"] = 0.0
		t._st[s]["hail"] = minf(0.0, t._st[s]["hail"]) if not waved else 9.0
		b._process(0.1); s._process(0.1); t._process(0.25)
		waved = waved or s.gesture_id == "wave"
	ok(waved, "and waves to somebody who walks by")
	# a fight
	s.gesture("lean", 0.4, 1.3)
	s._process(0.1)
	var was = m.combat
	m.combat = Combat.new()
	m.combat.active = true
	t._process(0.3)
	ok(s.gesture_id == "" and (s._over == null or not s._over.visible), "a fight ends it")
	m.combat = was
	s.gesture("lean", 0.4, 1.3, "can")
	ok(s.carried() == "can", "what somebody sorts is in the hand")
	s.gesture("")
	ok(s.carried() == "", "and put down again")

func _slow(who: Array, secs: float, seen := {}) -> Dictionary:
	## The same with the timers of a deal (they run in real time, so the clock is put forward).
	Engine.time_scale = 20.0
	for i in int(secs / 1.0):
		_run(who, 1.0, seen)
		await get_tree().process_frame
		await get_tree().create_timer(0.9).timeout
	Engine.time_scale = 1.0
	return seen

func _towns() -> void:
	## Whoever sells behind a counter in a town by hand: the hands reach it, and there is room for a customer before it.
	print("every town")
	var day: Dictionary = load("res://scripts/world/ext/daily.gd").data()
	for id in day:
		if id == "t_trade": continue
		var any := false
		for who in day[id]:
			var e = day[id][who]
			if JSON.stringify(e).contains("\"sell\""): any = true
		if not any: continue
		await _enter(id, {}, 11.0)
		var n := 0
		t._scan()
		for who in day[id]:
			var a := _who(who)
			if a == null or d.state(a) != "sell": continue
			n += 1
			var spots: Array = (d._st[a]["spot"] as Dictionary).get("spots", [a.hex])
			for q in spots:
				var was := a.hex
				a.hex = q
				var c: Dictionary = t.counter_of(a, int((d._st[a]["spot"] as Dictionary).get("face", a.facing)))
				a.hex = was
				if c.is_empty(): ok(false, "%s %s at %s has no counter within reach" % [id, who, q])
				if m.is_blocked(q): ok(false, "%s %s at %s: blocked" % [id, who, q])
			var free := 0
			for b in m.actors:
				if b != a and is_instance_valid(b) and b.hex == a.hex: ok(false, "%s %s shares the place with %s" % [id, who, b.id])
			var f := Vector2i(Vector2.from_angle(int((d._st[a]["spot"] as Dictionary).get("face", 2)) * PI / 4.0).round())
			for k in [2, 3]:
				if not m.is_blocked(a.hex + f * int(k)): free += 1
			if free == 0: ok(false, "%s %s: nobody can stand before the counter" % [id, who])
		ok(n > 0, "%s: %d sellers behind counters" % [id, n])
