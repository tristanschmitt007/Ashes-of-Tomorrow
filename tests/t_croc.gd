extends "res://tests/t_zoo.gd"
## The crocodile of the Sage Zoo (scripts/world/ext/croc.gd), headless:  godot --headless --path . -- --test=t_croc
## Parts (environment CROC=lurk,fight,hunt,bell,wrong; several runs side by side are fine):
## lurk    it lies in the water, keeps level with whoever comes, comes for who stays on the mud, lets who leaves go
## fight   announced lunge; stepped aside: it lies on the bank; stood still: dragged in, held, let go when hurt, rolled when not
## hunt    nobody in reach: it comes out; last phase; killed in the water its body comes to the bank; the loot and the quest
## bell    the register, the bell, the collar, and life afterwards
## wrong   the collar slips, or somebody shoots it while it waits
var x                                   # the extension
var b                                   # the beast
var cb
const BANK := Vector2i(176, 164)
const FAR_OFF := Vector2i(177, 200)

func enter(h := 12.0) -> void:
	await new_game(TOWN)
	await clock(h)
	x = m.ext["croc"]; b = x.beast; cb = m.combat
	G.player["hp"] = Rules.max_hp(G.player)
	G.player["mods"] = {"max_hp": 3000, "ap": 4}
	G.player["hp"] = Rules.max_hp(G.player)

func until(cond: Callable, sec := 30.0) -> bool:
	var t := 0.0
	while t < sec:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func my_go() -> bool: return await until(func(): return not cb.active or (cb.player_turn and not cb.busy), 60.0)

func pend() -> String: return String(m.ext["boss"].pending(b)[0]["ab"]["id"]) if not m.ext["boss"].pending(b).is_empty() else ""

func hit(dmg: int, dtype := "normal") -> int:
	## A hit of the player's, through the same hooks as a real one.
	var was := int(b.c["hp"])
	var w := Rules._wdefault({"name": "Test", "dmg": [dmg, dmg], "skill": "rifles", "range": 30, "dtype": dtype})
	var mods: Dictionary = b.c.get("mods", {}).duplicate()
	b.c["mods"] = {}
	cb._apply_hit(m.player, b, {"dmg": dmg, "crit": false, "dtype": dtype, "part": "torso"}, "torso", w)
	if mods.is_empty(): b.c.erase("mods")
	else: b.c["mods"] = mods
	return was - int(b.c["hp"])

func lurk_check() -> void:
	await enter()
	ok(b != null and x.in_water() and not b.hostile_now, "it lies in the water and minds its own business")
	ok(x.deep.size() > 300 and x.wet.size() > 700, "the lagoon is deep enough (%d of %d)" % [x.deep.size(), x.wet.size()])
	ok(String(b.c["name"]) == "Two eyes in the water", "nobody knows what it is")
	ok(x.spot_for(BANK).x >= 0, "the bank is in its reach")
	ok(x.spot_for(Vector2i(180, 178)).x < 0, "Ruben's place is not")
	for t in [Vector2i(150, 150), Vector2i(200, 150), Vector2i(176, 118)]: ok(x.spot_for(t).x < 0, "through the rocks it gets nobody (%s)" % str(t))
	ok(not m.find_path(Vector2i(177, 190), BANK, m.player).is_empty(), "one can walk down to the bank")
	stand(BANK)
	await until(func(): return cb.active, 90.0)      # in seconds of the game: it has to swim there, and a fast computer has 400 frames in no time
	ok(G.flag("croc_seen"), "one sees the eyes")
	ok(cb.active and b.hostile_now, "who stays on the mud has a fight")
	await my_go()
	ok(pend() == "lunge", "and it says what it is going to do (%s)" % pend())
	ok(String(b.c["name"]) == "Bailiff", "its name")
	stand(FAR_OFF)
	cb.stop()
	await until(func(): return x.in_water(), 10.0)
	ok(x.in_water() and not b.hostile_now and not G.hostile_to_player("boss_croc"), "one can get away from it, and it goes back")
	# only passing by
	stand(BANK)
	for i in 8: x.tick(0.2)
	stand(FAR_OFF)
	for i in 60: x.tick(0.2); await get_tree().process_frame
	ok(not cb.active and x.bait == 0.0, "who goes on is left alone")

func begin(at := BANK) -> void:
	stand(at)
	m.ext["boss"].provoke(b)
	await my_go()

func fight_check() -> void:
	await enter()
	await begin()
	ok(pend() == "lunge", "the lunge is announced")
	var p = m.ext["boss"].pending(b)[0]
	ok(p["hexes"].has(m.player.hex), "where one stands")
	var dry := true
	for h in p["hexes"]: dry = dry and not m.is_blocked(h)
	ok(dry, "marked is only what one can stand on")
	var h3 := [hit(40), hit(20, "explosive"), hit(20, "electric")]
	ok(h3[0] <= h3[1] * 0.7 and h3[1] >= 18 and h3[2] > h3[1], "the water takes most of a bullet, and nothing of a blast %s" % str(h3))
	# aside
	var out := Vector2i(-1, -1)
	var reach: Dictionary = m.reach_hexes(m.player, int(G.player["ap"]))
	for h in reach: if not p["hexes"].has(h) and not m.occ.has(h) and (out.x < 0 or reach[h] < reach[out]): out = h
	ok(out.x >= 0, "there is a way out of its line")
	cb.player_move(out); await get_tree().process_frame; await my_go()
	var hp := int(G.player["hp"])
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(int(G.player["hp"]) == hp, "who steps aside is not hit")
	ok(not x.in_water() and x.beached and pend() == "", "it lies on the bank, and announces nothing")
	ok(String(b.c["sprite"]) == "tp_croc" and hit(20) >= 18, "there it can be hit (%s)" % b.c["sprite"])
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.in_water() and String(b.c["sprite"]) == "tp_croc_u", "then it goes back under")
	ok(pend() == "lunge", "and comes again")
	# stood still
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.held == m.player and m.is_water(m.player.hex), "who stands still is in the water (%s, %s, %s)" % [str(m.player.hex), x.held, str(b.hex)])
	ok(int(G.player["hp"]) < hp and G.player["statuses"].has("held"), "bitten, and held")
	ok(MapView.hex_dist(b.hex, m.player.hex) <= 4, "by what is behind them")
	ok(pend() == "roll", "it is going to roll (%s)" % pend())
	var at: Vector2i = m.player.hex
	cb.player_move(BANK); await get_tree().process_frame
	ok(m.player.hex == at, "nobody walks away from that")
	hit(30)
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.held == null and not m.is_blocked(m.player.hex) and not G.player["statuses"].has("held"), "hurt enough, it lets go")
	ok(pend() == "", "and needs a moment")
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(pend() == "lunge", "before it comes again")
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.held == m.player, "a second time")
	hp = int(G.player["hp"])
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(int(G.player["hp"]) <= hp - 10 and x.held == null and not m.is_blocked(m.player.hex), "not hurt enough, it rolls, and throws one out (%d)" % (hp - int(G.player["hp"])))
	# while it holds somebody the fight ends
	for i in 4:
		if x.held != null: break
		cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.held == m.player, "and a third")
	cb.stop(); await until(func(): return x.held == null and not m.player.moving, 5.0); await wait(1.0)
	ok(not m.is_blocked(m.player.hex) and not G.player["statuses"].has("held"), "nobody is left in the water when the fight is over")

func hunt_check() -> void:
	await enter()
	await begin(FAR_OFF)
	var n := 0
	while x.in_water() and n < 6: n += 1; cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(not x.in_water() and n <= 4, "with nobody in reach it comes out (%d turns)" % n)
	var d0 := MapView.hex_dist(b.hex, m.player.hex)
	cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(MapView.hex_dist(b.hex, m.player.hex) < d0, "and looks for one")
	stand(BANK)
	for i in 5: cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(x.in_water() or x.beached or x.held != null or pend() == "lunge", "after that it goes back")
	if x.held != null: await x.let_go()
	var mx := Rules.max_hp(b.c)
	b.c["hp"] = int(mx * 0.36)
	hit(40, "explosive")
	ok(String(m.ext["boss"].phase_of(b)["id"]) == "ashore", "badly hurt (%s)" % m.ext["boss"].phase_of(b)["id"])
	for i in 3: cb.end_turn(); await get_tree().process_frame; await my_go()
	ok(not x.in_water(), "it does not go back any more")
	# dead in the water
	x._put(x.deep[0]); x._look("tp_croc_u")
	cb.kill(b, m.player)
	await until(func(): return not m.is_blocked(b.hex) and String(b.c["sprite"]) == "tp_croc", 20.0)
	ok(b.dead and not m.is_blocked(b.hex), "its body comes to the bank (%s)" % str(b.hex))
	ok(G.has_item("u_croc_jaw") and G.has_item("u_croc_hide") and not G.has_item("u_keeper_cap"), "what it leaves")
	ok(G.quest("zoo_lagoon") == 40, "Ruben wants to hear it")
	await until(func(): return not cb.active, 10.0)
	await clock(12.0, 4)
	if await talk("zoo_ruben"):
		await to(["dead", "end"])
		ok(G.quest("zoo_lagoon") == 100, "and pays")
	x = m.ext["croc"]; b = x.beast
	ok(b == null or b.dead, "dead it stays")

func bell_check() -> void:
	await enter()
	if await talk("zoo_ruben"): await to(["else", "ask", "end"])
	ok(G.quest("zoo_lagoon") == 10, "Ruben asks")
	for pid in ["zoo_register", "zoo_feedbell"]: ok(m.props.has(pid), pid + " is there")
	G.request.emit("dialogue", {"id": "zoo_feedbell"}); await still()
	ok(not visible().any(func(v): return String(v).contains("Three short")), "nobody knows how to ring")
	await to(["once", "end"])
	G.request.emit("dialogue", {"id": "zoo_register"}); await still()
	await to(["card", "end"])
	ok(G.quest("zoo_lagoon") == 20 and G.flag("croc_card"), "the card")
	stand(Vector2i(172, 169))
	G.request.emit("dialogue", {"id": "zoo_feedbell"}); await still()
	await to(["three", "end"])
	ok(G.quest("zoo_lagoon") == 30, "three short")
	for i in 900:
		if not x.in_water() and not b.moving: break
		x.tick(0.2); await get_tree().process_frame
	await wait(3.0)
	ok(not x.in_water() and MapView.hex_dist(b.hex, x._feed_hex()) <= 2, "it comes out and lies there (%s)" % str(b.hex))
	for i in 60: x.tick(0.2)
	ok(not cb.active, "and does nothing to anybody")
	ok(String(b.c.get("dialogue", "")) == "zoo_croc", "one can talk to it")
	G.player["attrs"]["STR"] = 9
	G.request.emit("dialogue", {"id": "zoo_croc", "actor": b}); await still()
	for e in gs.window._cur: if String(e[0]["text"]).contains("both hands"): ok(bool(e[2]), "strong enough"); gs.window._choose(e[0], int(e[1])); break
	await to(["end"])
	await wait(0.5)
	ok(G.flag("croc_free") and G.has_item("u_keeper_cap") and G.quest("zoo_lagoon") == 50, "the collar is off")
	ok(m.ext["boss"].state(b).get("off", false) and not b.dead, "it has nothing against anybody any more")
	if await talk("zoo_ruben"): await to(["free", "end"])
	ok(G.quest("zoo_lagoon") == 110, "Ruben hears it")
	await clock(13.0, 5)
	x = m.ext["croc"]; b = x.beast
	for i in 900:
		if not x.in_water() and not b.moving: break
		x.tick(0.2); await get_tree().process_frame
	ok(not x.in_water() and not b.hostile_now, "by day it lies in the sun")
	ok(m.props.has("zoo_bailiff_sign"), "it has a sign")
	G.state["time"] += 9 * 60
	for i in 400:
		if x.in_water(): break
		x.tick(0.2); await get_tree().process_frame
	await wait(1.5)
	ok(x.in_water(), "by night it is in the water")

func wrong_check() -> void:
	# the other way: a slip, and a shot
	for how in ["slip", "shoot"]:
		await enter()
		G.set_flag("croc_card"); G.set_flag("croc_fed"); G.set_flag("croc_fed_at", G.state["time"])
		stand(Vector2i(172, 169))
		for i in 900:
			if not x.in_water() and not b.moving: break
			x.tick(0.2); await get_tree().process_frame
		await wait(3.0)
		var hp := int(b.c["hp"])
		G.request.emit("dialogue", {"id": "zoo_croc", "actor": b}); await still()
		if how == "slip":
			G.run(DB.dialogues["zoo_croc"]["nodes"]["slip"]["do"])
			if gs.window != null: gs.close_window()
		else: await to(["shoot", "end"])
		await until(func(): return cb.active, 5.0)
		ok(cb.active and b.hostile_now, how + ": it defends itself")
		await my_go()
		if how == "shoot": ok(int(b.c["hp"]) < hp, "shot: hurt already")
		cb.stop()

func _ready() -> void:
	await get_tree().process_frame
	Engine.time_scale = 5.0
	var only := OS.get_environment("CROC")
	for p in [["lurk", lurk_check], ["fight", fight_check], ["hunt", hunt_check], ["bell", bell_check], ["wrong", wrong_check]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("CROC %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
