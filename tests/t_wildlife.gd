extends Node
## Wolves and deer (scripts/world/ext/wildlife.gd):
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_wildlife [--only=name,name] [--speed=6] [--v=1]
## Runs on a generated piece of Black Forest. Prints WILDLIFE OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var c: Combat
var p: Actor
var wl
var lg: Array = []
var fails: Array = []
var checks := 0
var map_id := ""

const TESTS := ["data", "sprites", "graze", "approach", "hunt", "herd_shot", "stag", "stalk_night", "stalk_day", "flank", "wolves_hunt", "places", "encounters"]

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
	wl._collect()
	wl._st.clear()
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
	load("res://scripts/world/ext/wildlife.gd").ambient = true      # main.gd switches chance animals off for automated runs; this one is about them
	var MG = load("res://scripts/systems/mapgen.gd")
	map_id = String(MG.prepare(4711, "black_forest", {"id": "", "kind": "event", "title": "Open country", "text": "", "region": ["black_forest"], "weight": 1, "danger": 1, "actors": []}))
	await gs.enter_map(map_id, "default")
	gs.close_window()
	m = gs.map; c = m.combat; p = m.player
	wl = m.ext.get("wildlife")
	m.set_weather("clear")
	if wl == null:
		print("WILDLIFE FAILED: the extension did not load")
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
	print("WILDLIFE OK (%d checks)" % checks if fails.is_empty() else "WILDLIFE FAILED")
	get_tree().quit(0 if fails.is_empty() else 1)

# ---------------------------------------------------------------- data
func _t_data() -> void:
	for id in ["wolf", "stag", "doe"]:
		var t: Dictionary = DB.actors.get(id, {})
		ok(not t.is_empty() and DB.manifests["chars"].has(String(t.get("sprite", ""))), "%s exists and has a sprite sheet" % id)
		var man: Dictionary = DB.manifests["chars"].get(String(t.get("sprite", "")), {})
		ok((man.get("run", []) as Array).size() == 2, "%s has a run cycle" % id)
		if id != "wolf": ok((man.get("graze", []) as Array).size() == 2, "%s can graze" % id)
		ok(DB.loot.has(String(t.get("loot", ""))), "%s has a loot table" % id)
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % String(t.get("portrait", ""))), "%s has a portrait" % id)
	for id in ["venison", "venison_roast", "hide_deer", "pelt_wolf", "antlers"]:
		ok(DB.items.has(id) and ResourceLoader.exists("res://assets/ui/icons/%s.png" % String(DB.items.get(id, {}).get("icon", ""))), "item %s with icon" % id)
	for id in ["r_roast_venison", "r_dry_venison", "r_leather_deer"]:
		ok(DB.recipes.has(id), "recipe %s" % id)
	ok(not G.hostile_to_player("wildlife") and G.hostile_to_player("beasts"), "deer are nobody's enemy, wolves are")
	for s in ["wolf_howl", "wolf_growl", "wolf_yelp", "deer_bleat"]:
		ok(ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % s), "sound %s" % s)
	var doe: Dictionary = G.make_char("doe")
	ok(doe.get("prey", false) and doe.get("wild", "") == "deer" and G.count_item(doe, "venison") >= 1, "a doe is game and carries venison")
	var stag: Dictionary = G.make_char("stag")
	ok(G.count_item(stag, "antlers") == 1 and G.count_item(stag, "venison") >= 2 and stag.get("brain", "") == "stag", "a stag carries antlers and more meat")
	var n := 0
	for i in 40:
		if G.count_item(G.make_char("wolf"), "pelt_wolf") > 0: n += 1
	ok(n >= 12 and n <= 38, "a wolf pelt is common but not certain (%d of 40)" % n)
	var hp0 := int(G.player["hp"])
	G.player["hp"] = hp0 - 30
	G.add_item(G.player, G.make_item("venison_roast", 1))
	G.use_item(G.player, G.player["inv"][-1])
	ok(int(G.player["hp"]) > hp0 - 30 and G.count_item(G.player, "venison_roast") == 0, "roast venison feeds and heals a little")

# ---------------------------------------------------------------- sprites
func _t_sprites() -> void:
	var at := open_spot(p.hex, 14)
	var doe: Actor = wl.spawn_herd(at, 1, false)[0]
	ok(doe._run.size() == 2 and doe._graze.size() == 2, "the doe's actor knows its run and graze frames")
	wl._st[doe] = {"mode": "alert", "until": wl._now + 99.0, "plan": 0.0, "spook_at": -1.0, "spook_from": Vector2i.ZERO}      # holds still for the pictures
	doe.stop()
	await until(func(): return not doe.moving, 3.0)
	doe.play("graze")
	await wait(0.5)
	ok(doe._cur_frame >= 32 and doe._cur_frame < 38, "grazing shows the graze frames (frame %d)" % doe._cur_frame)
	var far := open_spot(doe.hex, 6, false)
	var path: Array = m.find_path(doe.hex, far, doe)
	doe.speed = 7.2
	doe.walk(path)
	await wait(0.25)
	ok(doe.moving and doe._cur_frame >= 26 and doe._cur_frame < 32, "a running doe shows the run frames (frame %d)" % doe._cur_frame)
	await until(func(): return not doe.moving, 6.0)
	doe.speed = 1.5
	doe.walk(m.find_path(doe.hex, at, doe))
	await wait(0.4)
	ok(doe.moving and doe._cur_frame >= 4 and doe._cur_frame < 12, "an ambling doe shows the walk frames (frame %d)" % doe._cur_frame)

# ---------------------------------------------------------------- deer left alone
func _t_graze() -> void:
	var at := open_spot(p.hex, 13)
	var herd: Array = wl.spawn_herd(at, 2, true)
	ok(herd.size() == 3 and wl.deer().size() == 3, "a herd of a stag and two does stands on the map")
	var grazed := false
	var walked := false
	var from := {}
	for a in herd: from[a] = a.hex
	for i in 80:                                            # twenty seconds, and up to twenty more until one of them has taken a few steps:
		await wait(0.5)                                     # what a deer does next is a roll of the dice
		for a in herd:
			if a._anim == "graze": grazed = true
			if (a.moving and a.speed < 2.0) or (a.hex != from[a] and wl.mode(a) != "flee"): walked = true
		if i >= 39 and grazed and walked: break
	var calm := true
	var near := true
	var mid := Vector2.ZERO                                 # "together" is about each other: an ambling herd drifts a little as a whole
	for a in herd: mid += Vector2(a.hex) / float(herd.size())
	var mid_h := Vector2i(int(round(mid.x)), int(round(mid.y)))
	if MapView.hex_dist(mid_h, at) > 10: near = false
	for a in herd:
		if a.dead or a.hostile_now or wl.mode(a) == "flee": calm = false
		if MapView.hex_dist(a.hex, mid_h) > 8: near = false
	if not (calm and near):
		for a in herd: print("      ", a.c.get("name", "?"), " at ", a.hex, " home ", a.home, " herd at ", at, " mode ", wl.mode(a), " player ", p.hex, " dist ", d(a, p))
	ok(grazed and walked, "left alone they graze and amble about (grazed %s, walked %s)" % [grazed, walked])
	ok(calm and near and not c.active, "nobody bolts from a player who stands still at a distance, and they stay together")

# ---------------------------------------------------------------- coming closer
func _t_approach() -> void:
	var at := open_spot(p.hex, 14)
	var herd: Array = wl.spawn_herd(at, 2, false)
	await wait(0.6)
	for a in herd: a.stop()
	for a in herd: wl._state(a)["until"] = wl._now + 120.0      # they keep grazing where they stand: a doe that strolls into the player would bolt, rightly, and say nothing about sneaking
	# sneaking gets close
	m.toggle_sneak()
	var path: Array = []
	for hx in m.find_path(p.hex, at, p, 1):                 # up to five steps from the nearest doe, wherever in the herd she stands
		var near := 99
		for a in herd: near = mini(near, MapView.hex_dist(hx, a.hex))
		if near <= 4: break
		path.append(hx)
	p.walk(path)
	await until(func(): return not p.moving, 40.0)
	await wait(1.0)
	var dmin := 99
	for a in herd:
		if is_instance_valid(a) and m.actors.has(a): dmin = mini(dmin, d(a, p))
	var fled := 0
	for a in herd:
		if not is_instance_valid(a) or not m.actors.has(a) or wl.mode(a) == "flee": fled += 1
	if dmin > 8 or fled > 0:
		print("      player at ", p.hex, " sneaking ", p.sneaking, " gait ", m.ext["pathing"].gait(), " path ", path.size())
		for a in herd:
			if is_instance_valid(a) and m.actors.has(a): print("      doe at ", a.hex, " mode ", wl.mode(a), " moving ", a.moving, " dist ", d(a, p), " los ", m.los(a.hex, p.hex))
	ok(dmin <= 8 and fled == 0, "sneaking brings the player within %d steps without a deer bolting (%d bolted)" % [dmin, fled])
	# running at them does not
	m.toggle_sneak()
	var a0: Actor = herd[0]
	var d0 := d(a0, p)
	p.walk(m.find_path(p.hex, a0.hex, p, 1))
	var bolted := await until(func():
		for a in herd:
			if not is_instance_valid(a) or not m.actors.has(a): return true
			if wl.mode(a) == "flee": return true
		return false, 6.0)
	ok(bolted, "running at them makes them bolt")
	await wait(3.5)
	p.stop()
	var away := true
	for a in herd:
		if is_instance_valid(a) and m.actors.has(a) and d(a, p) <= 5: away = false      # 5 = how near a standing person may be
	if not away:
		print("      player at ", p.hex, " d0 ", d0)
		for a in herd:
			if is_instance_valid(a) and m.actors.has(a): print("      doe at ", a.hex, " mode ", wl.mode(a), " moving ", a.moving, " dist ", d(a, p), " los ", m.los(a.hex, p.hex), " threat ", wl._threat(a))
	ok(away, "a few seconds later every deer is out of reach or off the map")
	ok(not c.active and int(G.player["hp"]) == Rules.max_hp(G.player), "no fight came of it")

# ---------------------------------------------------------------- hunting
func _t_hunt() -> void:
	var k0 := G.karma()
	var xp0 := int(G.player.get("xp", 0))
	# too far: no fight is opened
	var far := open_spot(p.hex, 13, false)
	var doe: Actor = wl.spawn_herd(far, 1, false)[0]
	var inst = Rules.weapon_inst(G.player)
	var range_ := int(Rules.weapon(G.player)["range"])
	if d(doe, p) <= range_ and m.los(p.hex, doe.hex):
		G.player["eq"].erase("weapon")                    # bare hands reach one step
	m.hover_actor = doe
	m._click()
	await wait(0.3)
	ok(not c.active and logs("Get closer") == 1, "a deer out of reach is not attacked, the log says to get closer")
	if inst != null: G.player["eq"]["weapon"] = inst
	wl._remove(doe)
	# in range: one click, one shot, the fight is over with the deer
	var at := open_spot(p.hex, 6)
	doe = wl.spawn_herd(at, 1, false)[0]
	doe.c["hp"] = 1
	await get_tree().process_frame
	ok(not doe.hostile_now, "a doe is not an enemy before the shot")
	m.hover_actor = doe
	ok(String(m.hover_info().get("name", "")).contains("click to shoot"), "the tip under the cursor says it can be shot")
	var ammo0 := int(inst.get("ammo", 0)) if inst != null else 0
	var shots := 0
	while not doe.dead and shots < 8:                       # a shot is never surer than 95 in 100: a miss is shot again
		shots += 1
		if c.active: G.player["ap"] = maxi(int(G.player.get("ap", 0)), 12)      # in the same breath: this is about the kill, not about action points
		m.hover_actor = doe
		m._click()
		await until(func(): return doe.dead or (c.active and c.player_turn and not c.busy and int(inst.get("ammo", 0)) == ammo0 - shots), 10.0)
		if not doe.dead and not c.active: break
	await until(func(): return not c.active, 10.0)
	if not doe.dead:                                        # what the hunter saw, for whoever reads the log of a failed run
		print("      player at ", p.hex, " doe at ", doe.hex if is_instance_valid(doe) else "gone", " on map ", is_instance_valid(doe) and m.actors.has(doe), " dist ", d(doe, p) if is_instance_valid(doe) else -1,
			" los ", m.los(p.hex, doe.hex) if is_instance_valid(doe) else false, " fight ", c.active, " turn ", c.player_turn, " busy ", c.busy, " ammo ", inst.get("ammo", 0) if inst != null else -1, " of ", ammo0, " weapon ", Rules.weapon(G.player).get("name", "?"))
		print("      log: ", lg.slice(maxi(0, lg.size() - 8)))
	ok(doe.dead and not c.active, "a hit on a weak doe kills it and the fight ends by itself (%d shot(s))" % shots)
	ok(inst == null or int(inst.get("ammo", 0)) == ammo0 - shots, "every shot cost one round")
	ok(G.karma() == k0 and not G.state["hostile"].has("wildlife"), "hunting costs no karma and turns nobody hostile")
	ok(int(G.player.get("xp", 0)) > xp0, "it gives a little experience")
	ok(G.count_item(doe.c, "venison") >= 1, "the carcass holds venison")
	# a doe that survives the shot runs, and the fight ends when it is far enough away
	await clear()
	at = open_spot(p.hex, 5)
	doe = wl.spawn_herd(at, 1, false)[0]
	doe.c["mods"] = {"max_hp": 5000}
	doe.c["hp"] = 5000
	await get_tree().process_frame
	m.hover_actor = doe
	m._click()
	await my_turn()
	var rounds := 0
	while c.active and rounds < 6:
		rounds += 1
		await pass_turn()
	ok(not c.active and rounds <= 4, "a doe that lives runs and the fight is over after %d more rounds" % rounds)
	ok(is_instance_valid(doe) and (not m.actors.has(doe) or (not doe.dead and not doe.hostile_now and d(doe, p) > 10)), "it got away and is no enemy afterwards")
	ok(logs("Doe hits") == 0 and logs("Doe misses") == 0, "a doe never fights back")

# ---------------------------------------------------------------- the shot scatters the herd
func _t_herd_shot() -> void:
	var at := open_spot(p.hex, 7)
	var herd: Array = wl.spawn_herd(at, 3, false)
	var tgt: Actor = herd[0]
	tgt.c["mods"] = {"max_hp": 5000}
	tgt.c["hp"] = 5000
	await wait(0.5)
	var start: Dictionary = {}
	for a in herd: start[a] = a.hex
	m.hover_actor = tgt
	m._click()
	await my_turn()
	ok(c.active and c.order.has(tgt), "the doe that was shot at is in the fight")
	var others_in := 0
	for a in herd:
		if a != tgt and c.order.has(a): others_in += 1
	ok(others_in == 0, "the rest of the herd is not drawn into the fight")
	var count := func() -> int:
		var k := 0
		for a in herd:
			if a == tgt: continue
			if not is_instance_valid(a) or not m.actors.has(a) or MapView.hex_dist(a.hex, start[a]) >= 4: k += 1
		return k
	await until(func(): return count.call() == 2, 12.0)      # not a fixed wait: on a busy machine a frame can be half a second of game time
	var moved: int = count.call()
	if moved < 2:
		for a in herd:
			if is_instance_valid(a) and m.actors.has(a): print("      doe at ", a.hex, " from ", start[a], " mode ", wl.mode(a), " moving ", a.moving, " in fight ", c.order.has(a))
	ok(moved == 2, "the others run from the shot while the fight goes on (%d of 2)" % moved)

# ---------------------------------------------------------------- a cornered stag
func _t_stag() -> void:
	var at := Vector2i(-1, -1)
	for nb in MapView.neighbors(p.hex):
		if not m.is_blocked(nb): at = nb; break
	var stag: Actor = wl.spawn_herd(at, 0, true)[0]
	stag.teleport(at)
	stag.c["mods"] = {"max_hp": 5000}
	stag.c["hp"] = 5000
	var shut: Array = []
	for nb in MapView.neighbors(stag.hex):                 # walls on every side but the player's
		if nb == p.hex or m.is_blocked(nb): continue
		shut.append(nb)
		m.set_blocked(nb, true)
	G.player["eq"].erase("weapon")
	m.hover_actor = stag
	m._click()
	await my_turn()
	var rounds := 0
	while c.active and rounds < 3 and logs("Stag hits") + logs("Stag misses") == 0:
		rounds += 1
		await pass_turn()
	ok(logs("Stag hits") + logs("Stag misses") >= 1, "a stag with nowhere to run uses his antlers")
	for nb in shut: m.set_blocked(nb, false)

# ---------------------------------------------------------------- wolves at night
func _spread(ws: Array) -> float:
	## The biggest empty arc round the player, in degrees: 360 means all wolves on one line, 120 is three evenly spread.
	var angs: Array = []
	for w in ws:
		var v := MapView.hex_center(w.hex) - MapView.hex_center(p.hex)
		angs.append(atan2(v.y, v.x))
	angs.sort()
	var gap := 0.0
	for i in angs.size():
		var nx: float = angs[(i + 1) % angs.size()] + (TAU if i == angs.size() - 1 else 0.0)
		gap = maxf(gap, nx - float(angs[i]))
	return rad_to_deg(gap)

func _t_stalk_night() -> void:
	G.state["time"] = 23 * 60
	var at := open_spot(p.hex, 12)
	var ws: Array = wl.spawn_pack(at, 3)
	ok(ws.size() == 3 and wl.packs().size() == 1, "a pack of three")
	var held := true
	for w in ws:
		if not w.hostile_now or not w.has_meta("wl_hold"): held = false
	ok(held, "wolves are enemies, and the pack decides when to attack")
	var seen := await until(func(): return wl.mode(ws[0]) == "stalk", 5.0)
	ok(seen and logs("Wolves. They have seen you") == 1 and not c.active, "the pack notices the player and does not rush in")
	var best := 360.0
	var t := 0.0
	while not c.active and t < 30.0:
		await wait(0.5)
		t += 0.5
		if not c.active: best = minf(best, _spread(ws))
	ok(best <= 200.0, "while circling the wolves get round the player (largest gap %d degrees)" % int(best))
	ok(c.active and t >= 4.0, "at night the ring closes and the pack attacks after %.1f s" % t)
	var inn := 0
	for w in ws:
		if c.order.has(w): inn += 1
	ok(inn == 3, "the whole pack is in the fight")
	G.state["time"] = 12 * 60

# ---------------------------------------------------------------- wolves by day
func _t_stalk_day() -> void:
	G.state["time"] = 12 * 60
	var at := open_spot(p.hex, 12)
	var ws: Array = wl.spawn_pack(at, 2)
	var seen := await until(func(): return wl.mode(ws[0]) == "stalk", 5.0)
	ok(seen, "by day two wolves notice the player too")
	var t := 0.0
	var dmin := 99
	while not c.active and wl.mode(ws[0]) == "stalk" and t < 40.0:
		await wait(0.5)
		t += 0.5
		for w in ws: dmin = mini(dmin, d(w, p))
	ok(not c.active and wl.mode(ws[0]) == "leave" and logs("lose interest") == 1, "two wolves and a healthy player by daylight: they watch for %.0f s and trot off" % t)
	ok(dmin >= 4, "they kept their distance (nearest %d)" % dmin)
	# the same two wolves and a badly hurt player
	await clear()
	G.player["hp"] = int(Rules.max_hp(G.player) * 0.3)
	at = open_spot(p.hex, 12)
	ws = wl.spawn_pack(at, 2)
	await until(func(): return c.active or wl.mode(ws[0]) == "stalk", 30.0)      # first they have to find the player; the clock runs from there
	t = 0.0
	while not c.active and t < 45.0:
		await wait(0.5)
		t += 0.5
	ok(c.active, "a hurt player is worth it even by day (attack after %.0f s)" % t)

# ---------------------------------------------------------------- in the fight
func _t_flank() -> void:
	G.state["time"] = 23 * 60
	var at := open_spot(p.hex, 8)
	var ws: Array = wl.spawn_pack(at, 3)
	for w in ws:
		w.c["mods"] = {"max_hp": 400}
		w.c["hp"] = 400
		w.c["morale"] = 100
	c.start(ws[0])
	await my_turn()
	var rounds := 0
	var adj: Array = []
	while c.active and rounds < 5:
		adj = ws.filter(func(w): return d(w, p) <= 1)
		if adj.size() >= 3: break
		rounds += 1
		await pass_turn()
	adj = ws.filter(func(w): return d(w, p) <= 1)
	ok(adj.size() >= 2, "the wolves close in (%d at the player after %d rounds)" % [adj.size(), rounds])
	var apart := 0
	for i in adj.size():
		for j in range(i + 1, adj.size()):
			apart = maxi(apart, MapView.hex_dist(adj[i].hex, adj[j].hex))
	ok(apart >= 2, "they do not stand shoulder to shoulder: two of them are on opposite sides")
	ok(logs("Wolf hits") + logs("Wolf misses") >= 1, "and they bite")
	G.state["time"] = 12 * 60

# ---------------------------------------------------------------- wolves hunt deer
func _t_wolves_hunt() -> void:
	m.toggle_sneak()                                       # the player watches from far off
	var caught := 0
	var hunted := 0
	var mid := p.hex
	var tries := int(_arg("hunts", "10"))
	wl.oblivious = true                                    # this is about the pack and the deer; the player only watches
	for attempt in tries:
		await clear()
		p.teleport(m.free_hex_near(Vector2i(int(m.def["core"][0]) + 4, int(m.def["core"][1]) + 4)))        # the player sits in a corner
		m.toggle_sneak()
		var doe: Actor = wl.spawn_herd(mid, 1, false)[0]
		var wat := Vector2i(-1, -1)
		for i in 24:                                      # the pack starts nine steps from the doe, on the side away from the player
			var t := MapView.hex_at(MapView.hex_center(doe.hex) + Vector2(cos(0.8 + i * 0.26), sin(0.8 + i * 0.26)).normalized() * 9.0)
			if m.inside(t) and not m.is_blocked(t) and m.los(doe.hex, t) and MapView.hex_dist(t, p.hex) >= 18: wat = t; break
		if wat.x < 0: continue
		var ws: Array = wl.spawn_pack(wat, 2)
		var pk: Dictionary = wl.packs()[0]
		var was_hunt := await until(func(): return String(pk["mode"]) == "hunt", 6.0)
		if was_hunt: hunted += 1
		await until(func(): return String(pk["mode"]) != "hunt", 40.0)
		print("      hunt %d: doe %s, pack %s" % [attempt + 1, "dead" if doe.dead else ("off the map" if not m.actors.has(doe) else "alive"), String(pk["mode"])])
		if doe.dead and String(pk["mode"]) == "feed":
			caught += 1
			var fed := await until(func():
				for w in ws:
					if d(w, doe) > 2: return false
				return true, 12.0)
			if caught == 1:
				ok(fed, "after the kill the pack gathers at the carcass")
				ok(not c.active, "all of it without a fight for the player")
			if _arg("hunts", "") == "": break
	wl.oblivious = false
	ok(hunted >= 1, "a pack that sees a deer goes after it")
	ok(caught >= 1, "and pulls it down (in at least one of %d hunts; about four in ten succeed)" % tries)

# ---------------------------------------------------------------- who lives where
func _t_places() -> void:
	m.def["wildlife"] = {"deer": 1.0, "wolf": 1.0}
	wl.populate(true)
	var dn: int = wl.deer().size()
	var wn: int = wl.wolves().size()
	ok(dn >= 1 and dn <= 16 and wn >= 2, "a wide forest map with the dice loaded gets its herds (%d) and a pack (%d)" % [dn, wn])
	var okd := true
	for a in wl.deer() + wl.wolves():
		if not a.c.get("amb", false) or not a.def.get("dyn", false) or d(a, p) < 12: okd = false
	ok(okd, "they are marked as animals of this visit and start away from the player")
	var ids: Dictionary = {}
	for a in wl.deer() + wl.wolves(): ids[a.id] = true
	ok(ids.size() == dn + wn, "every animal has its own id")
	# saved with the map, still there on coming back at once
	G.state["pos"] = [p.hex.x, p.hex.y]
	await gs.enter_map(map_id, "_saved")
	gs.close_window()
	m = gs.map; c = m.combat; p = m.player; wl = m.ext["wildlife"]
	ok(wl.deer().size() + wl.wolves().size() == dn + wn, "back at once: the same animals are still there (%d)" % (wl.deer().size() + wl.wolves().size()))
	var same := true
	for a in wl.deer() + wl.wolves():
		if not ids.has(a.id): same = false
	ok(same, "the very same ones")
	# hours later they have moved on and the dice are rolled again
	G.state["time"] = int(G.state["time"]) + 6 * 60
	m.store_state()
	await gs.enter_map(map_id, "_saved")
	gs.close_window()
	m = gs.map; c = m.combat; p = m.player; wl = m.ext["wildlife"]
	var again := false
	for a in wl.deer() + wl.wolves():
		if ids.has(a.id): again = true
	ok(not again, "six hours later none of the old ones is left")
	ok(wl.deer().size() + wl.wolves().size() >= 3, "and new ones have come (%d), without anybody asking" % (wl.deer().size() + wl.wolves().size()))
	# switched off, and indoors
	await clear()
	m.def["wildlife"] = false
	wl.populate(true)
	ok(wl.deer().is_empty() and wl.wolves().is_empty(), "a map can switch wildlife off")
	m.def["wildlife"] = {"deer": 1.0, "wolf": 1.0}
	m.def["outdoor"] = false
	wl.populate(true)
	ok(wl.deer().is_empty() and wl.wolves().is_empty(), "nothing lives indoors")
	m.def["outdoor"] = true
	# the biome decides
	ok(float(wl.DEER.get("forest", 0)) > float(wl.DEER.get("plains", 0)) and not wl.DEER.has("wasteland") and not wl.DEER.has("ruins") and not wl.DEER.has("deadzone"), "deer: most in the forest, none in wastes, dead cities and the dead zone")
	ok(float(wl.WOLF["forest"][1]) > float(wl.WOLF["forest"][0]) and not wl.WOLF.has("wasteland"), "wolves: mostly at night, none in the wastes")
	# people keep wolves away
	m.def["wildlife"] = {"deer": 1.0, "wolf": 1.0}
	DB.actors["t_folk"] = {"name": "Forester", "sprite": "tp_raider", "portrait": "m_raider", "level": 1, "hp_max": 20, "team": "neutral", "tags": ["human"], "desc": "Test actor."}
	for i in 4:
		var t := open_spot(p.hex, 5 + i, false)
		G.spawn("t_folk", t.x, t.y, "")
	await get_tree().process_frame
	wl.populate(true)
	ok(wl.wolves().is_empty(), "no wolves where people live")
	m.def.erase("wildlife")

# ---------------------------------------------------------------- encounters on the road
func _t_encounters() -> void:
	var MG = load("res://scripts/systems/mapgen.gd")
	for id in ["enc_wolf_pack", "enc_wolf_night", "enc_deer_glade", "enc_wolves_on_deer"]:
		ok(DB.encounters.has(id), "encounter %s" % id)
	var enc: Dictionary = DB.encounters.get("enc_deer_glade", {})
	var def: Dictionary = MG.wilderness(99, "black_forest", enc)
	var does := 0
	for a in def.get("actors", []):
		if String(a.get("tpl", "")) == "doe": does += 1
	var fire := false
	for pr in def.get("props", []):
		if ["campfire", "tent", "car_wreck", "truck_wreck"].has(String(pr.get("prop", ""))): fire = true
	ok(does >= 2 and not fire, "the deer encounter has deer (%d) and no camp" % does)
	ok(String(DB.encounters.get("enc_wolf_night", {}).get("if", "")) == "night()" and String(DB.encounters.get("enc_wolf_pack", {}).get("if", "")).contains("not night"), "big packs only at night")
	var regs: Array = DB.encounters.get("enc_wolf_pack", {}).get("region", [])
	ok(regs.has("black_forest") and not regs.has("iron_basin"), "wolves in the Black Forest, none round Eisenheim")
