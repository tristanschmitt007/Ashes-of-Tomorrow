extends Node
## The Harrow, the mutant that hunts everything (scripts/world/ext/hunter.gd):
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_hunter [--only=name,name] [--speed=6] [--v=1]
## Runs on a generated piece of Black Forest. Prints HUNTER OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var c: Combat
var p: Actor
var wl                                 # the animals it eats
var hu
var lg: Array = []
var fails: Array = []
var checks := 0
var map_id := ""

const TESTS := ["data", "hunt_deer", "fights_back", "spares", "stalks_player", "loses_trail", "sides", "roar", "places", "encounters"]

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

func logs(sub: String) -> int:
	var n := 0
	for l in lg:
		if String(l).find(sub) >= 0: n += 1
	return n

func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, false).timeout      # game time: it runs faster with --speed

func until(cond: Callable, max_s := 30.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func my_turn(max_s := 90.0) -> bool:
	return await until(func(): return not c.active or (c.player_turn and not c.busy), max_s)

func pass_turn() -> void:
	c.end_turn()
	await get_tree().process_frame
	await my_turn()

func d(a, b) -> int:
	return MapView.hex_dist(a.hex, b.hex)

func clear() -> void:
	## Ends a fight, removes every animal and every other actor, heals and re-arms the player.
	if c.active: c.stop()
	await get_tree().process_frame
	for a in m.actors.duplicate():
		if a == p: continue
		if m.occ.get(a.hex) == a: m.occ.erase(a.hex)
		m.actors.erase(a)
		a.queue_free()
	wl._st.clear()
	hu._st.clear()
	hu.oblivious = false
	G.player["mods"] = {"max_hp": 600, "skill_rifles": 250}      # plenty of health, and a shot that goes where it is aimed
	G.player["hp"] = Rules.max_hp(G.player)
	G.player["ap"] = 0
	G.player.erase("walk")
	var inst = Rules.weapon_inst(G.player)
	if inst != null:
		inst["ammo"] = int(Rules.weapon_of(inst).get("mag", 5)); inst["cond"] = 100
	if p.sneaking: m.toggle_sneak()
	p.stop()
	m.refresh_hostility()
	lg.clear()
	await get_tree().process_frame

func open_spot(from: Vector2i, dist: int, need_los := true) -> Vector2i:
	## A free hex about `dist` from `from` that can be walked to (and seen, if asked).
	for r in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		for i in 24:
			var ang := TAU * float(i) / 24.0
			var t := MapView.hex_at(MapView.hex_center(from) + Vector2(cos(ang), sin(ang)) * float(dist + r))
			if not m.inside(t) or t.x < 3 or t.y < 3 or t.x > m.w - 4 or t.y > m.h - 4: continue
			if m.is_blocked(t) or m.occ.has(t): continue
			if absi(MapView.hex_dist(t, from) - dist) > 2: continue
			if need_los and not m.los(from, t): continue
			if (m.find_path(from, t, null, 1) as Array).is_empty(): continue
			return t
	return Vector2i(-1, -1)

func centre_player() -> void:
	## Puts the player on open ground near the middle of the map, where there is room in every direction.
	var cr: Array = m.def.get("core", [0, 0, m.w, m.h])      # the heart of the wide map: open country, no camp in the way
	var mid := Vector2i(int(cr[0]) + int(cr[2]) / 2, int(cr[1]) + int(cr[3]) / 2)
	var best := mid
	var bn := -1
	for dy in range(-8, 9, 2):
		for dx in range(-8, 9, 2):
			var t := mid + Vector2i(dx, dy)
			if m.is_blocked(t): continue
			var n := 0
			for i in 16:
				var q := MapView.hex_at(MapView.hex_center(t) + Vector2(cos(TAU * i / 16.0), sin(TAU * i / 16.0)) * 9.0)
				if m.inside(q) and not m.is_blocked(q) and m.los(t, q): n += 1
			if n > bn: bn = n; best = t
	p.teleport(best)
	m._center_cam(true)

func _ready() -> void:
	await get_tree().process_frame
	Engine.time_scale = float(_arg("speed", "6"))
	G.reset()
	G.settings["combat"] = 1
	G.state["player"] = G.new_player({"name": "Kessler", "background": "hunter", "tags": ["rifles", "survival", "stealth"]})
	G.state["time"] = 12 * 60
	G.logged.connect(func(t, _k): lg.append(t))
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	load("res://scripts/world/ext/hunter.gd").ambient = true      # main.gd switches chance animals off for automated runs; this one is about them
	var MG = load("res://scripts/systems/mapgen.gd")
	map_id = String(MG.prepare(4711, "black_forest", {"id": "", "kind": "event", "title": "Open country", "text": "", "region": ["black_forest"], "weight": 1, "danger": 1, "actors": []}))
	await gs.enter_map(map_id, "default")
	gs.close_window()
	m = gs.map; c = m.combat; p = m.player
	wl = m.ext.get("wildlife")
	hu = m.ext.get("hunter")
	m.set_weather("clear")
	if wl == null or hu == null:
		print("HUNTER FAILED: the extension did not load")
		get_tree().quit(1)
		return
	print("MAP ", map_id, " ", m.w, "x", m.h, " biome ", m.def.get("biome", "?"))
	var only := _arg("only", "")
	for t in TESTS:
		if only != "" and not only.split(",").has(t): continue
		print("TEST ", t)
		var n0 := fails.size()
		var t0 := Time.get_ticks_msec()
		await clear()
		centre_player()
		await call("_t_" + t)
		print("  %s  (%d ms)" % ["ok" if fails.size() == n0 else "FAILED", Time.get_ticks_msec() - t0])
		if fails.size() > n0 and _arg("v", "0") == "1":
			for l in lg.slice(-8): print("      log: ", l)
	Engine.time_scale = 1.0
	print("CHECKS %d  FAILS %d" % [checks, fails.size()])
	for f in fails: print("  FAILED: ", f)
	print("HUNTER OK (%d checks)" % checks if fails.is_empty() else "HUNTER FAILED")
	get_tree().quit(0 if fails.is_empty() else 1)

# ---------------------------------------------------------------- data
func _t_data() -> void:
	for id in ["harrow_young", "harrow"]:
		var t: Dictionary = DB.actors.get(id, {})
		var man: Dictionary = DB.manifests["chars"].get(String(t.get("sprite", "")), {})
		ok(not man.is_empty() and (man.get("run", []) as Array).size() == 2, "%s has a sprite sheet with a run cycle" % id)
		ok(DB.loot.has(String(t.get("loot", ""))), "%s has a loot table" % id)
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % String(t.get("portrait", ""))), "%s has a portrait" % id)
		ok(G.make_char(id).get("apex", false), "%s is an apex hunter" % id)
	ok(DB.items.has("harrow_claw") and ResourceLoader.exists("res://assets/ui/icons/harrow_claw.png"), "the claw with its icon")
	ok(ResourceLoader.exists("res://assets/audio/sfx/harrow_roar.ogg"), "the roar")

# ---------------------------------------------------------------- outside a fight
func _t_hunt_deer() -> void:
	var caught := 0
	var tries := int(_arg("hunts", "0"))
	for i in maxi(tries, 8):
		await clear()
		hu.oblivious = true
		var at := open_spot(p.hex, 14)
		var doe: Actor = wl.spawn_herd(at, 1, false)[0]
		var h: Actor = hu.spawn(open_spot(doe.hex, 9), "harrow")
		if i == 0: ok(h != null and h.hostile_now and h.has_meta("wl_hold"), "a Harrow stands on the map, an enemy, and led by its own extension")
		var after := await until(func(): return hu.mode(h) == "hunt", 8.0)
		if i == 0: ok(after, "it smells the doe and goes after it")
		await until(func(): return not is_instance_valid(doe) or not m.actors.has(doe) or doe.dead, 30.0)
		var killed: bool = is_instance_valid(doe) and doe.dead
		print("      hunt %d: doe %s" % [i + 1, "killed" if killed else "escaped"])
		if not killed: continue
		caught += 1
		if caught == 1:
			ok(hu.mode(h) == "feed", "after the kill it feeds")
			if tries == 0: break
	ok(caught >= 1, "it catches a deer now and then (%d)" % caught)
	ok(not c.active, "all of it without a fight for the player")

func _t_fights_back() -> void:
	hu.oblivious = true
	var h: Actor = hu.spawn(open_spot(p.hex, 12), "harrow")
	var w: Actor = wl.spawn_pack(m.free_hex_near(h.hex), 1)[0]
	w.c["hp_max"] = 90
	w.c["hp"] = Rules.max_hp(w.c)
	var hp0 := int(h.c["hp"])
	var hurt := await until(func(): return int(h.c["hp"]) < hp0, 30.0)
	ok(hurt, "a wolf bites back while it is torn apart")
	ok(await until(func(): return w.dead, 30.0), "the wolf loses")
	ok(w.c.get("defeated", false) and not h.dead, "no experience for it, and the Harrow lives")

func _t_spares() -> void:
	var h: Actor = hu.spawn(open_spot(p.hex, 12), "harrow")
	var t := open_spot(p.hex, 5)
	DB.actors["t_trader"] = {"name": "Trader", "sprite": "tp_raider", "portrait": "m_raider", "level": 1, "hp_max": 20, "team": "neutral", "dialogue": "x", "tags": ["human"], "desc": "Test actor."}
	DB.actors["t_walker"] = {"name": "Traveller", "sprite": "tp_raider", "portrait": "m_raider", "level": 1, "hp_max": 20, "team": "neutral", "tags": ["human"], "desc": "Test actor."}
	var tr: Actor = m._add_actor(G.make_char("t_trader"), t, {"id": "t_tr", "dyn": true}, 0)
	var wa: Actor = m._add_actor(G.make_char("t_walker"), m.free_hex_near(t), {"id": "t_wa", "dyn": true}, 0)
	var bo: Dictionary = G.make_char("raider_scav")
	bo["boss"] = true
	var ba: Actor = m._add_actor(bo, m.free_hex_near(t), {"id": "t_bo", "dyn": true}, 0)
	ok(not hu.prey_ok(h, tr) and not hu.prey_ok(h, ba) and not hu.prey_ok(h, p) and not hu.prey_ok(h, h), "people with something to say and bosses are left alone")
	ok(hu.prey_ok(h, wa), "a nameless traveller is not")

# ---------------------------------------------------------------- the player
func _t_stalks_player() -> void:
	var h: Actor = hu.spawn(open_spot(p.hex, 12), "harrow")
	ok(await until(func(): return hu.mode(h) == "charge", 6.0), "it notices a player in the open")
	ok(logs("The Harrow has found you") == 1 and not c.active, "it roars first")
	var hp0 := int(G.player["hp"])
	ok(await until(func(): return c.active, 20.0), "then it comes, and the fight begins")
	ok(c.order.has(h) and d(h, p) <= 4, "close by (%d steps)" % d(h, p))
	await my_turn()
	var n := 0
	while c.active and n < 5 and logs("Harrow hits") == 0:
		n += 1
		await pass_turn()
	ok(logs("Harrow hits") >= 1 and int(G.player["hp"]) < hp0, "and its claws hurt")

func _t_loses_trail() -> void:
	var h: Actor = hu.spawn(open_spot(p.hex, 14), "harrow")
	await until(func(): return hu.mode(h) == "charge", 6.0)
	hu._state(h)["lost"] = 6.9
	hu._state(h)["next"] = 0.0
	h.stop()
	var far := Vector2i(-1, -1)
	for k in [30, 34, 28]:
		far = open_spot(h.hex, k, false)
		if far.x >= 0: break
	p.teleport(far)
	ok(await until(func(): return hu.mode(h) != "charge", 6.0), "out of sight for long enough, it gives up")
	ok(not c.active and logs("It has lost you") == 1, "without a fight")

# ---------------------------------------------------------------- in a fight
func _t_sides() -> void:
	hu.oblivious = true
	var at := open_spot(p.hex, 9)
	var h: Actor = hu.spawn(at, "harrow")
	var rs: Array = []
	for i in 2:
		var rc: Dictionary = G.make_char("raider_scav")
		rc["hp_max"] = 400
		rc["hp"] = Rules.max_hp(rc)
		rc["flags"] = ["fearless"]
		rs.append(m._add_actor(rc, m.free_hex_near(at + Vector2i(1, 0)), {"id": "t_r%d" % i, "dyn": true}, 0))
	m.refresh_hostility()
	var torn := func() -> bool: return rs.any(func(r): return int(r.c["hp"]) < Rules.max_hp(r.c))
	c.start(h)
	await my_turn()
	for r in rs:
		if not c.order.has(r): c.order.append(r)
	ok(c.enemies_of(rs[0]).has(h) and c.enemies_of(h).has(rs[0]) and c.enemies_of(h).has(p), "raiders and player are its enemies, and it is the raiders'")
	ok(not c.enemies_of(rs[0]).has(rs[1]), "the raiders are not each other's")
	var n := 0
	while c.active and n < 6:
		n += 1
		if torn.call(): break
		await pass_turn()
	ok(torn.call(), "it tears into the raiders next to it, not only into the player")

func _t_roar() -> void:
	hu.oblivious = true
	var h: Actor = hu.spawn(open_spot(p.hex, 8), "harrow")
	var rc: Dictionary = G.make_char("raider_scav")
	rc["morale"] = -50
	var r: Actor = m._add_actor(rc, m.free_hex_near(h.hex + Vector2i(4, 0)), {"id": "t_rr", "dyn": true}, 0)
	m.refresh_hostility()
	c.start(h)
	if not c.order.has(r): c.order.append(r)
	await my_turn()
	var n := 0
	while c.active and n < 3 and not h.has_meta("hu_roar"):
		n += 1
		await pass_turn()
	ok(h.has_meta("hu_roar") and (r.dead or String(r.c.get("ai_state", "")) == "flee"), "its first roar sends the faint-hearted running")

# ---------------------------------------------------------------- where
func _t_places() -> void:
	m.def["hunter"] = 1.0
	G.player["level"] = 9
	G.state["maps"].get(map_id, {}).erase("hu_t")
	hu.populate()
	ok(hu.hunters().size() == 1, "with the dice loaded one turns up")
	if not hu.hunters().is_empty(): ok(d(hu.hunters()[0], p) >= 26, "far from the player (%d)" % d(hu.hunters()[0], p))
	hu.populate()
	ok(hu.hunters().size() == 1, "and never two")
	await clear()
	m.def["hunter"] = false
	hu.populate(true)
	ok(hu.hunters().is_empty(), "a map can switch it off")
	m.def.erase("hunter")
	G.player["level"] = 1
	for i in 60:
		G.state["maps"].get(map_id, {}).erase("hu_t")
		hu.populate()
	ok(hu.hunters().is_empty(), "no beginner meets it by chance")
	var known: Dictionary = DB.read_json("res://data/biomes.json", {})
	for b in hu.HAUNT: ok(JSON.stringify(known).contains('"%s"' % b), "biome %s exists" % b)

func _t_encounters() -> void:
	var MG = load("res://scripts/systems/mapgen.gd")
	for id in ["enc_harrow_young", "enc_harrow_raiders", "enc_harrow_grown", "enc_harrow_brutes"]:
		var def: Dictionary = MG.wilderness(99, "iron_basin", DB.encounters.get(id, {}))
		var n := 0
		for a in def.get("actors", []):
			if String(a.get("tpl", "")).begins_with("harrow"): n += 1
		ok(n == 1, "%s brings one Harrow" % id)
