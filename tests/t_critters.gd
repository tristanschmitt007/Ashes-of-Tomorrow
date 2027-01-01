extends Node
## Birds (scripts/world/ext/critters.gd):
##   timeout 200 ~/tools/godot --headless --path . -- --test=t_critters [--only=name,name] [--v=1]
## Runs on a generated piece of the Berlin Hollows at ten in the morning. Prints CRITTERS OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var p: Actor
var cr
var fails: Array = []
var checks := 0

const TESTS := ["data", "layout", "ground", "seat", "walk_up", "sneak", "pigeons", "shot", "ring", "carrion", "dusk", "noise", "half"]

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

func run(sec: float) -> void:
	## Time for the birds without waiting for it.
	var n := int(sec / 0.05)
	for i in n: cr._process(0.05)

func clear() -> void:
	for f in cr.flocks: cr._sleep_flock(f)
	cr.flocks.clear()
	G.state["time"] = 10 * 60
	cr._dark = false
	cr._dead_at = 1e9
	p.stop()

func free_near(t: Vector2i, r := 12) -> Vector2i:
	for d in range(0, r):
		for dy in range(-d, d + 1):
			for dx in range(-d, d + 1):
				var q := t + Vector2i(dx, dy)
				if cr._open(q) and cr._open(q + Vector2i(1, 0)) and cr._open(q + Vector2i(0, 1)): return q
	return Vector2i(-1, -1)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "hunter", "tags": ["rifles", "survival", "stealth"]})
	G.state["time"] = 10 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var MG = load("res://scripts/systems/mapgen.gd")
	var id := String(MG.prepare(811, "berlin_hollows", {"id": "", "kind": "event", "title": "Open country", "text": "", "region": ["berlin_hollows"], "weight": 1, "danger": 1, "options": []}))
	await gs.enter_map(id, "default")
	gs.close_window()
	m = gs.map
	p = m.player
	cr = m.ext.get("critters")
	m.set_weather("clear")
	if cr == null:
		print("CRITTERS FAILED: the extension did not load")
		get_tree().quit(1)
		return
	for a in (m.actors as Array).duplicate():
		if a != p and not a.c.get("companion", false): m._on_request("remove_actor", a.id)
	print("MAP ", id, " ", m.w, "x", m.h, " seats ", cr._seats.size())
	cr.set_process(false)                          # the test turns the clock itself
	var only := _arg("only", "")
	for t in TESTS:
		if only != "" and not only.split(",").has(t): continue
		var n0 := fails.size()
		var t0 := Time.get_ticks_msec()
		clear()
		await call("_t_" + t)
		print("  %s %s  (%d ms)" % [t, "ok" if fails.size() == n0 else "FAILED", Time.get_ticks_msec() - t0])
	clear()
	print("CRITTERS %s (%d checks, %d failed)" % ["OK" if fails.is_empty() else "FAILED", checks, fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)

func _t_data() -> void:
	for k in cr.KINDS:
		var me: Dictionary = cr._man.get(k, {})
		ok(not me.is_empty(), "picture entry of %s" % k)
		var tx := DB.tex("critters/%s.png" % k)
		ok(tx != null and tx.get_width() % int(me["cols"]) == 0 and tx.get_height() * int(me["cols"]) == tx.get_width() * 8, "%s has 8 rows of %s square pictures" % [k, me.get("cols")])
		for a in ["stand", "walk", "peck", "fly", "glide", "land"]: ok((me["anims"] as Dictionary).has(a) and int(me["anims"][a][0]) + int(me["anims"][a][1]) <= int(me["cols"]), "%s can %s" % [k, a])
		for s in (KIND_SOUNDS(k)): ok(ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % s), "sound %s" % s)
	var bad := 0
	for n in cr._perch:
		if not (DB.manifests["props"] as Dictionary).has(n): bad += 1
	ok(bad == 0 and cr._perch.size() > 60, "every perch belongs to a prop picture")

func KIND_SOUNDS(k: String) -> Array:
	var d: Dictionary = cr.KINDS[k]
	var out: Array = (d["call"] as Array).duplicate()
	out.append(d["up"])
	if d["alarm"] != "": out.append(d["alarm"])
	return out

func _t_layout() -> void:
	ok(cr.flocks.is_empty(), "no chance birds in automated runs")
	cr.populate()
	ok(cr.flocks.size() >= 1, "the map gets flocks (%d)" % cr.flocks.size())
	var kinds := {}
	for f in cr.flocks:
		kinds[f["kind"]] = true
		if f["how"] == "ground": ok(cr._open(f["at"]), "a flock on the ground stands on open ground %s" % f["at"])
	ok(not kinds.has("gull"), "no gulls in Berlin")
	var cf: Dictionary = cr.conf()
	ok(float(cf.get("hooded", 0)) > float(cf.get("crow", 0)), "the crows of Berlin are hooded crows")
	clear()
	m.def["birds"] = false
	cr.populate()
	ok(cr.flocks.is_empty(), "\"birds\": false keeps them away")
	m.def["birds"] = {"gull": 1.0, "density": 2.0}
	cr.populate()
	var only_gulls: bool = not cr.flocks.is_empty()
	for f in cr.flocks: only_gulls = only_gulls and f["kind"] == "gull"
	ok(only_gulls, "a map can say which ones it wants")
	m.def.erase("birds")
	clear()
	var r0 := String(m.def.get("region", ""))
	m.def["region"] = "silent_district"
	ok(cr.conf().is_empty(), "none in the Silent District")
	m.def["region"] = r0

func _flock(kind: String, dist: int, n := 4, how := "ground") -> Dictionary:
	var at := Vector2i(-1, -1)
	for dir in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		at = free_near(p.hex + dir * dist, 4)
		if at.x >= 0: break
	ok(at.x >= 0, "a free place %d steps off" % dist)
	var f: Dictionary = cr.spawn_flock(kind, at, n, how)
	cr._wake(f)
	return f

func _modes(f: Dictionary) -> Dictionary:
	var d := {}
	for b in f["birds"]: d[b.mode] = int(d.get(b.mode, 0)) + 1
	return d

func _t_ground() -> void:
	var f := _flock("hooded", 9)
	ok((f["birds"] as Array).size() == 4, "four birds")
	var seen := {}
	for i in 80:
		run(0.25)
		for b in f["birds"]:
			seen[b.mode] = true
			if b.mode in ["stand", "walk", "peck"]: ok(not m.is_blocked(Vector2i(floori(b.p.x), floori(b.p.y))), "a bird walks where it can") if m.is_blocked(Vector2i(floori(b.p.x), floori(b.p.y))) else null
	ok(seen.has("peck") and seen.has("walk") and seen.has("stand"), "they look about, hop and peck (%s)" % [seen.keys()])
	ok(not seen.has("fly"), "nobody flies while nobody comes")
	var b0 = f["birds"][0]
	ok(b0.node.get_parent() == m._ysort and b0.node.z_index == 0, "on the ground a bird is sorted with the people")
	cr._sleep_flock(f)
	ok((f["birds"] as Array).is_empty() and not f["awake"], "far away the birds are taken off")

func _t_seat() -> void:
	if cr._seats.is_empty():
		ok(false, "the map has branches or lamps to sit on")
		return
	var s: Dictionary = cr._seats[0]
	var f: Dictionary = cr.spawn_flock("crow", s["tile"], 3, "seat")
	cr._wake(f)
	ok((f["birds"] as Array).size() >= 1, "somebody sits there")
	var used := {}
	for b in f["birds"]:
		ok(b.z > 0.5 and not b.seat.is_empty(), "above the ground (%.1f m)" % b.z)
		var key := "%s:%d" % [b.seat["pid"], b.seat["i"]]
		ok(not used.has(key), "one bird to a perch")
		used[key] = true
		var pr: Dictionary = m.props[b.seat["pid"]]
		var tip: Vector2 = b.node.position + b.spr.position
		ok((pr["rect"] as Rect2).grow(4).has_point(tip), "its feet are on the thing (%s in %s)" % [tip, pr["rect"]])
		ok(not b.shade.visible, "no shadow on the ground while it sits up there")

func _t_walk_up() -> void:
	var f := _flock("crow", 12)
	p.stop()
	var at0: Vector2i = f["at"]
	# walk towards them
	var px = m.ext["pathing"]
	p.moving = true
	var hx: Vector2i = p.hex
	m.occ.erase(p.hex)
	p.hex = at0 + Vector2i(3, 0)
	run(0.3)
	var md := _modes(f)
	ok(md.has("wait") or md.has("fly"), "somebody three steps off: up they go (%s)" % [md])
	run(0.9)
	md = _modes(f)
	ok(int(md.get("fly", 0)) == (f["birds"] as Array).size(), "the whole flock is in the air (%s)" % [md])
	run(1.2)
	var high := 0.0
	for b in f["birds"]: high = maxf(high, b.z)
	ok(high > 2.5, "they climb (%.1f m)" % high)
	p.hex = hx
	p.moving = false
	run(9.0)
	md = _modes(f)
	ok(not md.has("fly") or (f["birds"] as Array).is_empty(), "they have come down again or are gone (%s)" % [md])
	if not (f["birds"] as Array).is_empty(): ok(Vector2(f["at"]).distance_to(Vector2(at0)) > 8.0, "somewhere else, %.0f steps on" % Vector2(f["at"]).distance_to(Vector2(at0)))
	for b in f["birds"]: ok(b.z < 0.06 or not b.seat.is_empty(), "feet on the ground or on a branch")

func _t_sneak() -> void:
	ok(float(cr.ALARM["run"]) > float(cr.ALARM["walk"]) and float(cr.ALARM["walk"]) > float(cr.ALARM["sneak"]) * 2.0, "a runner is noticed from furthest off, a sneaker last")
	var f := _flock("crow", 10)
	var hx: Vector2i = p.hex
	p.hex = f["at"] + Vector2i(5, 0)
	p.moving = false
	run(1.0)
	ok(not _modes(f).has("fly"), "somebody standing five steps off is left alone")
	p.hex = hx

func _t_pigeons() -> void:
	var f := _flock("pigeon", 10, 6)
	var hx: Vector2i = p.hex
	p.hex = f["at"] + Vector2i(6, 0)
	p.moving = true
	run(0.5)
	ok(not _modes(f).has("fly"), "pigeons do not mind somebody six steps off (%s)" % [_modes(f)])
	p.hex = f["at"]
	run(0.9)
	ok(_modes(f).has("fly"), "in the middle of them they do")
	var to := Vector2(f["at"]).distance_to(Vector2(p.hex))
	ok(to < 13.0, "and go a few steps only (%.0f)" % to)
	p.hex = hx
	p.moving = false

func _t_shot() -> void:
	var f := _flock("crow", 14)
	var far: Dictionary = cr.spawn_flock("crow", f["at"] + Vector2i(60, 60), 3)
	cr.scare(p.hex, 30)
	run(1.0)
	ok(int(_modes(f).get("fly", 0)) == (f["birds"] as Array).size(), "a shot sends all of them up")
	for b in f["birds"]: ok(b.leave, "and away")
	ok(not far["gone"], "too far off to hear it")
	run(14.0)
	ok((f["birds"] as Array).is_empty() and f["gone"], "they have left the picture")
	ok(float(f["back"]) > cr._now + 30.0, "others come down here later")
	cr._now = float(f["back"]) + 1.0
	cr.tick()
	ok(f["awake"] and not (f["birds"] as Array).is_empty(), "later there are birds again")

func _t_ring() -> void:
	var f := _flock("crow", 8, 5, "ring")
	var zs: Array = []
	var faces := {}
	for i in 100:
		run(0.2)
		for b in f["birds"]:
			zs.append(b.z)
			faces[b.face] = true
			if b.p.distance_to(Vector2(f["at"])) > 12.0: ok(false, "a wheeling bird stays in its ring")
	ok(float(zs.min()) > 4.5 and float(zs.max()) < 12.0, "overhead (%.1f to %.1f m)" % [zs.min(), zs.max()])
	ok(faces.size() == 8, "they turn through all directions")
	ok(f["birds"][0].node.z_index > 0, "above the roofs")

func _t_carrion() -> void:
	var was: bool = cr.ambient
	cr.ambient = true
	var at := free_near(p.hex + Vector2i(13, 0), 6)
	var c: Dictionary = G.make_char("raider_scav") if DB.actors.has("raider_scav") else G.make_char("raider")
	var a: Actor = m._add_actor(c, at, {"id": "cr_dead", "dyn": true}, 2)
	a.dead = true
	a.c["hp"] = 0
	cr._dead_at = 0.0
	cr._carrion()
	ok(cr.flocks.size() == 1, "crows come to what lies dead")
	if cr.flocks.size() == 1:
		var f: Dictionary = cr.flocks[0]
		ok(_modes(f).has("fly"), "out of the sky")
		run(10.0)
		ok(not _modes(f).has("fly") and (f["birds"] as Array).size() >= 2, "and settle beside it (%s)" % [_modes(f)])
		for b in f["birds"]: ok(b.p.distance_to(Vector2(at)) < 6.0, "close by (%.1f)" % b.p.distance_to(Vector2(at)))
	cr._dead_at = 0.0
	cr._carrion()
	ok(cr.flocks.size() == 1, "one flock to a body")
	cr.ambient = was
	m._on_request("remove_actor", a.id)

func _t_dusk() -> void:
	var f := _flock("crow", 9)
	G.state["time"] = 20 * 60 + 5
	run(0.5)
	run(12.0)
	run(14.0)
	ok((f["birds"] as Array).is_empty(), "at dusk the ground empties (%s)" % [_modes(f)])
	clear()
	G.state["time"] = 23 * 60
	cr._dark = true
	cr.populate()
	for x in cr.flocks: ok(x["how"] == "seat", "by night they only sit in the trees")

func _t_noise() -> void:
	var px = m.ext["pathing"]
	px._noise_r = 1.0
	px._noise_t = -99.0
	cr._heard(p.hex)
	ok(float(px._noise_r) >= 12.0 and absf(float(px._noise_t) - float(px._now)) < 0.01, "a flock going up is heard like a loud step")

func _t_half() -> void:
	DB.tex_half = false
	var f := _flock("gull", 9, 1)
	var b = f["birds"][0]
	var w0: float = b.spr.region_rect.size.x * b.spr.scale.x
	ok(absf(w0 - float(cr._man["gull"]["frame"]) * float(cr.KINDS["gull"]["size"])) < 0.5, "a picture is as wide as its frame (%.1f)" % w0)
