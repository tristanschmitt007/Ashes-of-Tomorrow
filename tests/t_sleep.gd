extends Node
## A night in the open, as it is shown (headless):  godot --headless --path . -- --test=t_sleep
##  * The pictures exist for both player figures and hold the poses the night needs (assets/fx/rest.json).
##  * Where the player lies down: on free ground, two metres long, beside the fire and not in it.
##  * SLEEP in the rest window: the player walks there, kneels, rolls out the bag, lies down; it gets dark, the hours pass
##    under the rules of the window, it gets light at sunrise; then everything is as before and the window is gone.
##  * Without a bedroll there is no bag; in a bed or where there is no room only the dark is shown; WAIT shows nothing.
##  * Esc wakes the player with the hours slept so far, a fight or a closed window ends it at once.
const Survival = preload("res://scripts/systems/survival.gd")
var main
var fails := 0
var gs: GameScreen
var m: MapView
var p: Actor
var sl

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

## (a safe place: whoever finds the sleeper here is sent by the test, not by chance)
func _field(id: String, extra: Array = [], walls: Array = []) -> Dictionary:
	var rows: Array = []
	for y in 16: rows.append("c".repeat(24))
	return {"id": id, "name": "Test " + id, "w": 24, "h": 16, "outdoor": true, "safe": true, "ambient": [0.6, 0.6, 0.6],
		"floor": rows, "floor_key": {"c": "dirt"}, "walls": walls, "wall_key": {"#": "concrete"}, "props": extra, "actors": [],
		"exits": [], "zones": [], "triggers": [], "spawns": {"default": [10, 8]}}

func _enter(id: String, def: Dictionary) -> void:
	G.state["maps"][id] = {"def": def}
	await gs.enter_map(id, "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	p = m.player
	sl = m.ext.get("sleep")
	sl.set_process(false)
	m.set_weather("clear")

func _run(until := "", limit := 2000) -> Array:
	## Steps the night by hand until that phase begins ("" = to the end). Returns the phases it went through.
	var seen: Array = []
	for i in limit:
		if sl.phase != "" and (seen.is_empty() or seen[-1] != sl.phase): seen.append(sl.phase)
		if sl.phase == until: break
		if sl.phase == "walk": p._process(0.05)
		sl._process(0.05)
	return seen

func _bedroll(n: int) -> void:
	G.remove_item(G.player, "bedroll", G.count_item(G.player, "bedroll"))
	if n > 0: G.add_item(G.player, G.make_item("bedroll", n))

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	ok(G.count_item(G.player, "bedroll") == 1, "a new character carries a bedroll")
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	_test_pictures()
	await _test_night()
	await _test_ends()
	await _test_plain()
	if fails == 0: print("SLEEP OK")
	else: print("SLEEP: %d checks FAILED" % fails)
	get_tree().quit()

func _test_pictures() -> void:
	print("pictures")
	const RS := preload("res://scripts/world/restsheet.gd")
	var want := {"rest_tp_player": {"kneel": [4, 8], "in": [6, 4], "lie": [2, 4], "side": [2, 4], "bare": [7, 4]}, "rest_bedroll": {"roll": [6, 4]}}
	want["rest_tp_player_f"] = want["rest_tp_player"]
	for sheet in want:
		var e: Dictionary = RS.man().get(sheet, {})
		var t := DB.tex("fx/%s.png" % sheet)
		ok(t != null and not e.is_empty(), "%s is there" % sheet)
		if t == null or e.is_empty(): continue
		var n := 0
		for pose in want[sheet]:
			var ps: Array = e["poses"].get(pose, [0, 0, 0])
			ok(int(ps[1]) == want[sheet][pose][0] and int(ps[2]) == want[sheet][pose][1], "  %s: %d pictures, %d ways" % [pose, int(ps[1]), int(ps[2])])
			n += int(ps[1]) * int(ps[2])
		ok(n == (e["cells"] as Array).size() and (e["cells"] as Array).all(func(c): return c[0] + c[2] <= t.get_width() and c[1] + c[3] <= t.get_height() and c[2] > 60 and c[3] > 60), "  %d pictures, all on the sheet" % n)

func _shows(sp: Sprite2D, pose: String) -> bool:
	## Is it a picture of that pose?
	const RS := preload("res://scripts/world/restsheet.gd")
	var sheet := "rest_" + String(p.c["sprite"])
	for f in 8: for k in RS.count(sheet, pose):
		var c: Array = RS.cell(sheet, pose, f, k)
		if sp.region_rect.position == Vector2(c[0], c[1]): return true
	return false

func _test_night() -> void:
	print("a night by the fire")
	await _enter("t_sleep_a", _field("t_sleep_a", [{"id": "f", "prop": "campfire", "x": 12, "y": 8}]))
	var fire := Vector2(12.5, 8.5)
	var pl: Dictionary = sl.find_place(true)
	ok(not pl.is_empty(), "there is room to lie down")
	var d := (pl["at"] as Vector2).distance_to(fire)
	ok(d > 1.0 and d < 2.4, "beside the fire (%.2f m)" % d)
	var dir := Vector2.from_angle(int(pl["dir"]) * PI / 4.0)
	var near := 9.0
	for u in [-1.0, -0.5, 0.0, 0.5, 1.0]: near = minf(near, ((pl["at"] as Vector2) + dir * u).distance_to(fire))
	ok(near > 0.75, "  no end of the bag lies in it (%.2f m)" % near)
	ok(absf(dir.dot(Vector2.from_angle(int(pl["face"]) * PI / 4.0))) < 0.01, "  the figure kneels at its side")
	G.state["time"] = 3 * 1440 + 22 * 60
	G.player["fatigue"] = 60.0
	gs.open_window("rest")
	var w = gs.window
	ok(w.spot["kind"] == "bedroll" and w.spot["fire"] and w.hours == 8, "in the evening the window proposes to sleep until sunrise (%s, %d h)" % [w.spot["kind"], w.hours])
	var a0 := p.modulate.a
	var z0: Vector2 = m.cam.zoom
	w.lie_down()
	ok(sl.phase == "walk" and not w._panel.visible and gs.window == w, "SLEEP: the window hides and stays in charge")
	var seen := _run("night")
	ok(seen == ["walk", "kneel", "roll", "in", "lie", "fall", "night"], "walk, kneel, roll out, get in, lie down, dark %s" % [seen])
	ok(p.modulate.a == 0.0 and sl._s["sleeper"].visible and not sl._s["kneel"].visible, "the player lies in the bag")
	ok(p.hex == sl.place["hex"], "  and the figure waits beside it")
	ok(w.running and w._dark.modulate.a > 0.95, "it is dark, the hours run")
	seen = _run()
	ok(seen == ["night", "dawn", "rise", "out", "pack", "stand"], "light, sit up, get out, pack, stand %s" % [seen])
	ok(int(G.state["time"]) == 4 * 1440 + 6 * 60, "it is six in the morning (%s)" % G.time_text())
	ok(float(G.player["fatigue"]) < 20.0, "  and the player is rested (%.0f)" % float(G.player["fatigue"]))
	for i in 2: await get_tree().process_frame
	ok(gs.window == null and not m.paused, "the window is gone, the world goes on")
	ok(sl.phase == "" and is_equal_approx(p.modulate.a, a0) and m.cam.zoom.is_equal_approx(z0), "the player stands as before")
	ok(sl._root == null and sl._s.is_empty(), "  the bag is packed")
	ok(G.count_item(G.player, "bedroll") == 1, "  and still theirs")

func _begin(hour: int, h: int) -> Control:
	G.state["time"] = 5 * 1440 + hour * 60
	gs.open_window("rest")
	gs.window.set_hours(h)
	gs.window.lie_down()
	return gs.window

func _test_ends() -> void:
	print("how it can end")
	var w = _begin(21, 9)
	_run("night")
	for i in 40:
		sl._process(0.05)
		if w.done >= 2: break
	sl.wake()
	ok(sl.phase == "dawn" and not w.running and w.done == 2, "Esc in the night: awake after %d h" % w.done)
	_run()
	for i in 2: await get_tree().process_frame
	ok(int(G.state["time"]) == 5 * 1440 + 23 * 60 and gs.window == null, "  the hours slept count, no more (%s)" % G.time_text())
	_begin(21, 9)
	_run("roll")
	sl.wake()
	_run()
	for i in 2: await get_tree().process_frame
	ok(int(G.state["time"]) == 5 * 1440 + 21 * 60 and gs.window == null and p.modulate.a > 0.5, "Esc before that: nothing happened")
	_begin(21, 9)
	_run("fall")
	gs.close_window()
	for i in 2: await get_tree().process_frame
	ok(sl.phase == "" and p.modulate.a > 0.5 and not m.paused, "the window closed from outside: on the feet at once")
	w = _begin(21, 9)
	_run("night")
	G.spawn("raider_bruiser", 20, 3)
	for i in 2: await get_tree().process_frame
	var foe: Actor = m.actors[-1]
	foe.aware = false
	w.running = true
	# what Survival.interrupt() does when something finds the sleeper
	w.interrupted = true
	w.running = false
	gs.close_window()
	ok(Survival.interrupt(m, true) and m.in_combat and sl.phase == "" and p.modulate.a > 0.5, "found by an enemy: on the feet, the fight starts")
	foe.die()
	m.combat.end() if m.combat.has_method("end") else null

func _test_plain() -> void:
	print("without a bag, without room, in a bed")
	await _enter("t_sleep_b", _field("t_sleep_b"))
	_bedroll(0)
	var w = _begin(21, 2)
	ok(w.spot["kind"] == "ground", "bare ground")
	var seen := _run("night")
	ok(not seen.has("nothing") and not sl._s.has("bag") and _shows(sl._s["sleeper"], "bare"), "no bag is rolled out")
	_run()
	for i in 2: await get_tree().process_frame
	gs.open_window("rest")
	w = gs.window
	w.set_hours(1)
	w.start(false)
	ok(sl.phase == "" and w.running, "WAIT: the hours run in the window")
	w.run_all()
	gs.close_window()
	# a cell of three by three: nowhere to stretch out
	var props: Array = []
	for y in range(5, 12):
		for x in range(7, 14):
			if absi(x - 10) >= 2 or absi(y - 8) >= 2: props.append({"id": "c%d_%d" % [x, y], "prop": "crate_wood", "x": x, "y": y})
	await _enter("t_sleep_c", _field("t_sleep_c", props))
	_bedroll(1)
	var room: Dictionary = sl.find_place(false)
	w = _begin(21, 1)
	seen = _run("night")
	if room.is_empty(): ok(seen == ["fall", "night"] and p.modulate.a > 0.5, "no room: only the dark %s" % [seen])
	else: ok(seen.has("roll"), "a small place, and still room %s" % [seen])
	_run()
	for i in 2: await get_tree().process_frame
	await _enter("t_sleep_d", _field("t_sleep_d", [{"id": "b", "prop": "bed", "x": 11, "y": 7}]))
	w = _begin(21, 1)
	ok(w.spot["kind"] == "bed" and sl.phase == "fall" and sl._s.is_empty(), "a bed: only the dark")
	_run()
	for i in 2: await get_tree().process_frame
	ok(gs.window == null and int(G.state["time"]) % 1440 == 22 * 60, "  and the hour is over")
