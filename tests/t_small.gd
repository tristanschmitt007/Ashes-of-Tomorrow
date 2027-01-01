extends Node
## Hares, foxes, cats, dogs and hens (scripts/world/ext/small.gd):
##   timeout 200 ~/tools/godot --headless --path . -- --test=t_small [--only=name,name] [--v=1]
## Out of doors on a generated piece of the Rhine country, then in Eisenheim. Prints SMALL OK only when every check passed.
const Small = preload("res://scripts/world/ext/small.gd")
var main
var gs: GameScreen
var m: MapView
var p: Actor
var sm
var fails: Array = []
var checks := 0

const WILD := ["data", "layout", "graze", "bolt", "sneak", "fox", "shot", "half"]
const TOWN := ["town", "hens", "dog", "stroke", "night", "cost", "tiny"]

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("    FAIL: ", what)
	elif _arg("v", "0") == "1": print("    ok    ", what)

func run(sec: float, each := Callable()) -> void:
	for i in int(sec / 0.05):
		sm._process(0.05)
		if each.is_valid(): each.call()

func clear() -> void:
	for a in sm.animals: sm._unmake(a)
	sm.animals.clear()
	G.state["time"] = 10 * 60
	p.stop()
	p.moving = false

func room(t: Vector2i, r := 5) -> Vector2i:
	## Open ground with r free tiles to all sides, as near to t as there is.
	for d in range(0, 34):
		for dy in range(-d, d + 1):
			for dx in range(-d, d + 1):
				if maxi(absi(dx), absi(dy)) != d: continue
				var q := t + Vector2i(dx, dy)
				var c := Vector2(q) + Vector2(0.5, 0.5)
				var free := true
				for k in 8:
					if not sm._clear(c, c + Vector2.from_angle(k * PI / 4.0) * r): free = false; break
				if free: return q
	return Vector2i(-1, -1)

func put(t: Vector2i) -> void:
	p.stop()
	m.move_actor(p, t)
	p.position = MapView.hex_pos(t)
	m._center_cam(true)
	m.cam.reset_smoothing()
	await get_tree().process_frame
	m.stream.refresh(true)

func enter(id: String) -> void:
	await gs.enter_map(id, "default")
	gs.close_window()
	m = gs.map
	p = m.player
	sm = m.ext.get("small")
	m.set_weather("clear")
	sm.set_process(false)                          # the test turns the clock itself

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "hunter", "tags": ["rifles", "survival", "stealth"]})
	G.state["time"] = 10 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var only := _arg("only", "")
	var MG = load("res://scripts/systems/mapgen.gd")
	var id := String(MG.prepare(811, "rhine_republics", {"id": "", "kind": "event", "title": "Open country", "text": "", "region": ["rhine_republics"], "weight": 1, "danger": 1, "options": []}))
	for part in [[id, WILD], ["eisenheim", TOWN]]:
		var todo: Array = (part[1] as Array).filter(func(t): return only == "" or only.split(",").has(t))
		if todo.is_empty(): continue
		await enter(part[0])
		if sm == null:
			ok(false, "the extension did not load")
			break
		if part[1] == WILD:
			for a in (m.actors as Array).duplicate():
				if a != p and not a.c.get("companion", false): m._on_request("remove_actor", a.id)
		print("MAP ", part[0], " ", m.w, "x", m.h)
		for t in todo:
			print("  ", t)
			clear()
			seed(7)
			sm.rng.seed = 7
			await call("_" + t)
	print("SMALL OK (%d checks)" % checks if fails.is_empty() else "SMALL FAILED: %d of %d: %s" % [fails.size(), checks, fails])
	get_tree().quit(0 if fails.is_empty() else 1)

func _data() -> void:
	for k in Small.KINDS:
		ok(Small._man.has(k), "%s is in the manifest" % k)
		var t := DB.tex("critters/%s.png" % k)
		ok(t != null and t.get_width() == int(Small._man[k]["cols"]) * int(Small._man[k]["frame"]) * int(Small._man[k]["s"]), "%s: the sheet has the size the manifest says" % k)
		for a in ["stand", "walk", "run", "low", "sit", "lie"]: ok((Small._man[k]["anims"] as Dictionary).has(a), "%s can %s" % [k, a])
	for s in ["hen_cluck1", "hen_cluck2", "hen_alarm", "cat_meow", "cat_purr", "dog_woof", "dog_bark", "fox_bark"]: ok(ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % s), "sound %s" % s)
	ok(Small.ambient == false, "nothing by chance in other tests")

func _layout() -> void:
	sm.rng.seed = 5
	sm.populate()
	var n := {}
	for a in sm.animals: n[a.kind] = int(n.get(a.kind, 0)) + 1
	print("    ", n)
	ok(int(n.get("hare", 0)) >= 1, "there are hares in open country")
	ok(not n.has("hen") and not n.has("dog"), "no farm animals where nobody lives")
	for a in sm.animals:
		ok(sm._open(sm._tile(a.p)), "%s stands on free ground" % a.kind)
		ok(a.p.distance_to(MapView.hex_center(p.hex)) >= 8.0, "%s is not laid out in front of the player" % a.kind)
	clear()
	m.def["small"] = false
	sm.populate()
	ok(sm.animals.is_empty(), "a map can say no")
	m.def["small"] = {"hare": 3, "fox": 0}
	sm.populate()
	ok(sm.animals.filter(func(a): return a.kind == "hare").size() >= 3 and sm.animals.filter(func(a): return a.kind == "fox").is_empty(), "a map can say how many")
	m.def.erase("small")

func _graze() -> void:
	var t := room(p.hex)
	ok(t.x >= 0, "there is room")
	await put(t + Vector2i(0, 9) if sm._open(t + Vector2i(0, 9)) else t + Vector2i(9, 0))
	p.sneaking = true
	var h = sm.spawn("hare", t)
	var seen := {}
	run(0.3)
	ok(h.node != null, "it has a picture near the player")
	var bad := [0]
	run(150.0, func():
		seen[h.mode] = true
		if not sm._open(sm._tile(h.p)): bad[0] += 1)
	print("    ", seen.keys())
	for k in ["low", "walk"]: ok(seen.has(k), "a hare left alone does this: %s" % k)
	ok(seen.has("sit") or seen.has("lie"), "and sits or lies")
	ok(bad[0] == 0, "it never stands in something solid (%d)" % bad[0])
	ok(h.p.distance_to(h.home) < 9.0, "it stays about")
	p.sneaking = false

func _bolt() -> void:
	var t := room(p.hex)
	await put(t)
	var h = sm.spawn("hare", t + Vector2i(4, 0))
	h.mode = "low"
	h.until = 1e9
	run(1.0)
	ok(h.mode != "run", "somebody who stands still four steps away is borne (%s)" % h.mode)
	p.moving = true
	var legs := {}
	var was: Vector2 = h.p
	var far := [0.0]
	run(6.0, func():
		if h.mode == "run": legs[h.legs] = true
		far[0] = maxf(far[0], h.p.distance_to(was)))
	p.moving = false
	print("    ran ", far[0], " in ", legs.size(), " legs")
	ok(far[0] > 8.0, "it runs when he walks on (%.1f)" % far[0])
	ok(legs.size() >= 2, "in a zigzag")
	ok(h.p.distance_to(MapView.hex_center(p.hex)) > 8.0, "and is well away from him")
	run(3.0)
	ok(h.mode != "run", "then it stops")
	ok(sm._open(sm._tile(h.p)), "on free ground")

func _sneak() -> void:
	var t := room(p.hex)
	await put(t)
	var h = sm.spawn("hare", t + Vector2i(3, 0))
	h.mode = "low"
	h.until = 1e9
	p.sneaking = true
	p.moving = true
	run(0.5)
	ok(h.mode != "run", "a sneaker gets within three steps")
	p.sneaking = false
	run(0.5)
	ok(h.mode == "run", "a walker does not")
	p.moving = false

func _fox() -> void:
	var t := room(p.hex)
	await put(t)
	var f = sm.spawn("fox", t + Vector2i(5, 0))
	run(0.5)
	ok(f.node == null, "no fox at ten in the morning")
	G.state["time"] = 22 * 60
	run(0.5)
	ok(f.node != null, "but at ten at night")
	p.moving = true
	run(0.4)
	ok(f.mode == "run", "it runs")
	run(25.0)
	p.moving = false
	ok(f.p.distance_to(MapView.hex_center(p.hex)) > 11.0 or not f in sm.animals, "and is gone (%.1f)" % f.p.distance_to(MapView.hex_center(p.hex)))

func _shot() -> void:
	var t := room(p.hex)
	await put(t)
	var h = sm.spawn("hare", t + Vector2i(8, 0))
	run(0.3)
	m.ext["events"]._noise(t, 20) if m.ext["events"].has_method("_noise") and m.ext["events"].get_method_argument_count("_noise") == 2 else sm.scare(t, 20)
	run(0.1)
	ok(h.mode == "run", "a shot sends it off")

func _half() -> void:
	var h = sm.spawn("hare", p.hex + Vector2i(1, 0))
	sm._make(h)
	var k: float = float(h.spr.texture.get_width()) / 24.0 / float(Small._man["hare"]["frame"])
	ok(absf(h.spr.scale.x * k - 1.0) < 0.01, "right size whatever the size of the sheet")
	for mode in ["stand", "walk", "run", "low", "sit", "lie"]:
		h.mode = mode
		for i in 20:
			h.ph = i / 20.0
			h.pose = i % 4
			var c: int = sm.column(h)
			var an: Array = Small._man["hare"]["anims"][mode]
			if c < int(an[0]) or c >= int(an[0]) + int(an[1]): ok(false, "%s shows a picture of its own (%d)" % [mode, c])

func _town() -> void:
	sm.rng.seed = 5
	sm.populate()
	var n := {}
	for a in sm.animals: n[a.kind] = int(n.get(a.kind, 0)) + 1
	print("    ", n, " people ", sm.folk().size())
	for k in ["hen", "cat", "dog"]: ok(int(n.get(k, 0)) >= 1, "Eisenheim has a %s" % k)
	for a in sm.animals:
		if a.kind == "hen": ok(sm._open(sm._tile(a.p)), "a hen stands on free ground %s" % a.p)
		if a.tame: ok(sm.folk().any(func(f): return Vector2(f).distance_to(a.p) < 18.0), "%s lives near people" % a.kind)
	var bad := [0]
	for a in sm.animals: if a.tame: sm._make(a)
	for i in 1200:
		sm._now += 0.05
		for a in sm.animals:
			if a.node == null: continue
			sm._move(a, 0.05)
			if not sm._open(sm._tile(a.p)): bad[0] += 1
	ok(bad[0] == 0, "a minute in town without standing in a wall (%d)" % bad[0])

func _hens() -> void:
	var t := room(p.hex, 4)
	await put(t)
	for i in 4: sm.spawn("hen", t + Vector2i(1, i - 1), true, Vector2(t) + Vector2(1.5, 0.5))
	var pecks := [0]
	run(20.0, func(): for a in sm.animals: if a.mode == "low": pecks[0] += 1)
	ok(pecks[0] > 100, "hens peck (%d)" % pecks[0])
	ok(sm.animals.all(func(a): return a.p.distance_to(a.home) < 5.5), "and stay together")
	var h = sm.animals[0]
	h.p = MapView.hex_center(p.hex) + Vector2(0.7, 0)
	p.moving = true
	run(0.3)
	p.moving = false
	ok(h.mode == "run", "somebody who walks through them makes them run")
	var was: Vector2 = h.p
	run(3.0)
	ok(h.p.distance_to(was) < 4.0 and h.mode != "run", "but not far")

func _dog() -> void:
	var t := room(p.hex, 5)
	await put(t)
	var d = sm.spawn("dog", t + Vector2i(5, 0), true)
	var near := [99.0]
	run(8.0, func(): near[0] = minf(near[0], d.p.distance_to(MapView.hex_center(p.hex))))
	ok(near[0] < 2.2, "the dog comes to see who is there (%.1f)" % near[0])
	ok(d.mode in ["sit", "stand"], "and sits down in front of him (%s)" % d.mode)
	run(40.0)
	ok(d.follow < sm._now, "after a while it goes its own way")
	var a = m._add_actor(G.make_char("wild_dog"), m.free_hex_near(sm._tile(d.p) + Vector2i(7, 0)), {})
	a.hostile_now = true
	run(0.6)
	ok(d.alert > sm._now and d.mode == "stand", "it stands and barks at what is hostile (%s)" % d.mode)
	m._on_request("remove_actor", a.id)

func _stroke() -> void:
	var t := room(p.hex, 4)
	await put(t)
	for k in ["dog", "cat", "hen"]:
		clear()
		var a = sm.spawn(k, t + Vector2i(1, 0), true)
		run(0.3)
		sm.hover = a
		ok(String(sm.hover_info().get("name", "")) == String(Small.KINDS[k]["name"]), "the mouse over a %s says so" % k)
		ok(sm.click(), "a click on it counts")
		ok(sm.stroke(a) != "", "and the hand reaches it")
		ok(a.face == posmod(roundi((MapView.hex_center(p.hex) - a.p).angle() / (PI / 4.0)), 8), "it looks up")
	sm.hover = null
	ok(not sm.click(), "a click beside it is a click on the ground")

func _night() -> void:
	var t := room(p.hex, 4)
	await put(t)
	var h = sm.spawn("hen", t + Vector2i(30, 0), true)
	G.state["time"] = 23 * 60
	run(0.5)
	ok(h.node == null, "hens are indoors at night")
	var c = sm.spawn("cat", t + Vector2i(3, 0), true)
	run(0.5)
	ok(c.node != null, "cats are not")
	sm.scare(p.hex)
	run(0.1)
	ok(c.mode == "run", "a fight clears the street")

func _cost() -> void:
	var t := room(p.hex, 4)
	await put(t)
	for i in 30: sm.spawn(["hen", "cat", "rat"][i % 3], t + Vector2i(i % 6 - 3, i / 6 - 2), true)
	G.state["time"] = 19 * 60
	run(0.5)
	var t0 := Time.get_ticks_usec()
	for i in 400: sm._process(0.016)
	var ms := (Time.get_ticks_usec() - t0) / 400000.0
	print("    %.2f ms a frame for 30 animals" % ms)
	ok(ms < 2.5, "thirty animals at once cost little (%.2f ms)" % ms)

func _tiny() -> void:
	var tn = m.ext.get("tiny")
	ok(tn != null and not tn.is_processing(), "moths, bats and fish are off in other tests")
	G.state["time"] = 23 * 60
	m._update_ambient(true)
	tn.start()
	tn.set_process(false)
	tn.tick()
	tn.send_bat()
	ok(tn.bats.size() >= 1, "a bat")
	for i in 400: tn._process(0.033)
	ok(tn.bats.size() < 6, "that is soon gone")
	for s in tn.shoals: for f in s["fish"]: ok(tn._pool.has(Vector2i(floori(f["p"].x), floori(f["p"].y))), "a fish stays in the water")
