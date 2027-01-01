extends Node
## Rare weapons (headless):  godot --headless --path . -- --test=t_rare_weapons        [--shot=/tmp/dir  needs a display]
##  * data: every normal weapon has exactly one rare variant, better numbers, a special property, an attribute bonus,
##    a star and a tooltip that names all of it
##  * finding: containers and dungeon rewards hand out each one once; shops never have one
##  * fight: extra projectiles, rate of fire, streak, refund and the thrown weapon that comes back
const RareWeapons = preload("res://scripts/systems/rare_weapons.gd")
const DunEvents = preload("res://scripts/systems/dungeon_events.gd")
var main
var fails := 0
var checks := 0
var lg: Array = []

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL ", what)

func near(a: float, b: float, tol: float) -> bool: return absf(a - b) <= tol

func _data() -> void:
	print("data")
	var names := {}
	var used := {}
	for id in DB.items:
		var d: Dictionary = DB.items[id]
		if not d.has("weapon"): continue
		ok(not names.has(d["name"]), "%s: the name %s is used twice" % [id, d["name"]])
		names[d["name"]] = true
		if d.get("rarity", "") != "unique" and not d.get("gift", false): ok(RareWeapons.by_base().has(id), "%s has no rare variant" % id)
		if not d.has("base"): continue
		var b: Dictionary = DB.item(d["base"])
		ok(b.has("weapon") and (RareWeapons.by_base()[d["base"]] == id) != bool(d.get("gift", false)), "%s: base" % id)
		ok(DB.specials.has(d["special"]), "%s: special %s" % [id, d["special"]])
		used[d["special"]] = true
		var w := Rules.weapon_of({"id": id})
		var o := Rules.weapon_of({"id": d["base"]})
		ok(w["dmg"][0] > o["dmg"][0] and w["dmg"][1] > o["dmg"][1], "%s: damage %s over %s" % [id, w["dmg"], o["dmg"]])
		ok(w["ap"] <= o["ap"] and w["range"] >= o["range"] and w["acc"] >= o["acc"] and w["crit"] >= o["crit"] and w["pen"] >= o["pen"] and w["mag"] >= o["mag"], "%s: no value is worse" % id)
		ok(w["ammo"] == o["ammo"] and w["skill"] == o["skill"] and w["flags"] == o["flags"], "%s: same kind of weapon" % id)
		var sp: Dictionary = DB.specials[d["special"]].get("weapon", {})
		if sp.has("rate"): ok((String(w["ammo"]) == "") == (d["special"] == "flurry"), "%s: rate" % id)
		if sp.has("projectiles"): ok(String(w["ammo"]) != "", "%s: projectiles need a gun" % id)
		if sp.has("mag_pct"): ok(int(w["mag"]) >= 2 * int(o["mag"]), "%s: magazine" % id)
		if sp.has("blast"): ok(int(w["radius"]) == int(o["radius"]) + 1, "%s: blast radius" % id)
		if sp.has("keep"): ok(w["flags"].has("thrown"), "%s: only thrown weapons return" % id)
		var c := {"id": "x", "attrs": {}, "eq": {"weapon": {"id": id}}}
		var up := 0
		for a in Rules.ATTRS: up += Rules.attr(c, a) - 5
		ok(up >= 1 and up <= 3, "%s: attribute bonus %d" % [id, up])
		var it := G.make_item(id, 1)
		ok(not it.has("affixes") and Rules.item_rarity(it) == "unique", "%s is fixed" % id)
		ok(DB.item_name(it).begins_with("\u2605 "), "%s has a star" % id)
		var tip := UI.item_tooltip(it)
		ok(tip.find(DB.specials[d["special"]]["desc"]) > 0 and tip.find(b["name"]) > 0, "%s: tooltip" % id)
	for s in DB.specials: ok(used.has(s), "special %s is used" % s)
	for f in ["ShareTechMono-Regular", "VT323-Regular", "BarlowCondensed-Medium"]:
		var has := false
		for fb in (load("res://assets/fonts/%s.ttf" % f) as Font).fallbacks: has = has or fb.has_char(0x2605)
		ok(has, "%s can draw the star" % f)
	ok(not DB.item_name({"id": "pistol_9mm"}).begins_with("\u2605"), "a normal weapon has no star")

func _numbers() -> void:
	print("numbers")
	ok(Rules.weapon_of({"id": "r_pistol_9mm"})["crit"] == Rules.weapon_of({"id": "pistol_9mm"})["crit"] + 15, "+15 critical chance")
	var n := 0
	for i in 20000: n += Rules.extra_shots(Rules.weapon_of({"id": "r_pistol_22"}), 1)
	ok(near(n / 20000.0, 0.26, 0.015), "26%% more shots (%.3f)" % (n / 20000.0))
	ok(Rules.extra_shots(Rules.weapon_of({"id": "pistol_22"}), 5) == 0, "a normal gun adds none")
	var a := {"hp": 10, "hp_max": 40}
	var t := {"hp": 100, "hp_max": 100}
	var sd := func(w: Dictionary, ctx := {}) -> float: return Rules.special_damage(a, t, w, ctx)
	ok(sd.call({"vs_unhurt": 60}) == 60.0 and sd.call({"vs_wounded": 50}) == 0.0, "unhurt target")
	t["hp"] = 49
	ok(sd.call({"vs_unhurt": 60}) == 0.0 and sd.call({"vs_wounded": 50}) == 50.0, "wounded target")
	ok(near(sd.call({"desperate": 75}), 56.25, 0.01), "last stand at a quarter of health")
	ok(sd.call({"streak": 15}, {"streak": 2}) == 30.0 and sd.call({"streak": 15}, {"streak": 9}) == 75.0, "streak with its limit")
	var p: Dictionary = G.player
	var ap := Rules.max_ap(p)
	p["eq"]["weapon"] = G.make_item("r_shock_baton", 1)
	ok(Rules.max_ap(p) == ap + 2, "swift: +2 AP")
	p["eq"]["weapon"] = G.make_item("r_rebar", 1)      # Endurance: more health while held, none of it kept
	p["hp"] = Rules.max_hp(p)
	G.unequip(p, "weapon")
	ok(int(p["hp"]) == Rules.max_hp(p), "health falls back with the bonus")

func _finding() -> void:
	print("finding")
	G.state["flags"] = {}
	var it: Array = RareWeapons.upgrade([G.make_item("knife", 1), G.make_item("bread", 2), G.make_item("knife", 1)], 100.0)
	ok(it[0]["id"] == "r_knife" and it[1]["id"] == "bread" and it[2]["id"] == "knife", "one knife turns rare, never two")
	ok(int(RareWeapons.take("r_dynamite")["n"]) == RareWeapons.THROWN, "thrown ones come as a set")
	var n := 0
	for i in 4000:
		G.state["flags"] = {}
		if RareWeapons.upgrade([G.make_item("pipe", 1)])[0]["id"] == "r_pipe": n += 1
	ok(near(n / 40.0, RareWeapons.swap_chance(), 1.6), "chance in a container %.1f%% (wanted %.1f)" % [n / 40.0, RareWeapons.swap_chance()])
	G.state["flags"] = {}
	var seen := {}
	var early := 0
	for tier in [1, 2, 3, 4, 5]:
		for i in 400:
			for x in DunEvents.reward(tier, "bunker", i % 4 == 0):
				var d := DB.item(x["id"])
				if not d.has("base"): continue
				ok(not seen.has(x["id"]), "%s found twice" % x["id"])
				seen[x["id"]] = true
				if int(d["tier"]) > mini(5, tier + 1): early += 1
	ok(seen.size() == RareWeapons.by_base().size(), "all can be found (%d of %d)" % [seen.size(), RareWeapons.by_base().size()])
	ok(early == 0, "none comes from a dungeon that is too easy (%d)" % early)
	for tb in DB.loot:
		for e in DB.loot[tb].get("items", []) + DB.loot[tb].get("always", []): ok(not DB.item(String(e[0])).has("base"), "loot table %s sells %s" % [tb, e[0]])

func _hits() -> int:
	var n := 0
	for l in lg:
		if String(l).begins_with("Tester hits") or String(l).begins_with("Tester misses"): n += 1
	return n

func _fight() -> void:
	print("fight")
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var m: MapView = gs.map
	m.set_weather("clear")
	m.paused = true
	for a in m.actors.duplicate():
		if a != m.player: m._on_request("remove_actor", a.id)
	Engine.time_scale = 8.0
	var me := m.player
	var p: Dictionary = G.player
	p["mods"] = {"max_hp": 500, "to_hit": 300}
	p["hp"] = Rules.max_hp(p)
	var h: Vector2i = m.free_hex_near(MapView.neighbors(me.hex)[0])
	G.spawn("raider_scav", h.x, h.y, "hostile")
	var foe: Actor = m.actors[-1]
	var c: Combat = m.combat
	var arm := func(id: String, n := 1) -> void:
		p["eq"].erase("weapon2")
		p["eq"]["weapon"] = G.make_item(id, n)
		if int(Rules.weapon(p)["mag"]) > 0: p["eq"]["weapon"]["ammo"] = int(Rules.weapon(p)["mag"])
		foe.c["hp_max"] = 100000; foe.c["hp"] = 100000
		p["ap"] = 30
		lg.clear()
	arm.call("r_rifle_pipe")
	ok(await c.attack(me, foe), "attack: %s" % c.can_attack(me, foe))
	ok(_hits() == 2 and int(p["eq"]["weapon"]["ammo"]) == 0, "twin shot: 2 projectiles, 1 round (%d, %d left)" % [_hits(), int(p["eq"]["weapon"]["ammo"])])
	arm.call("r_shotgun_double")
	await c.attack(me, foe)
	ok(_hits() == 4 and int(p["eq"]["weapon"]["ammo"]) == int(Rules.weapon(p)["mag"]) - 1, "volley: 4 projectiles, 1 round (%d)" % _hits())
	var shots := 0
	arm.call("r_blade_mono")
	for i in 60:
		p["ap"] = 30
		var ap0 := 30 - int(Rules.weapon(p)["ap"])
		await c.attack(me, foe)
		ok(int(p["ap"]) == ap0, "an extra blow costs nothing")
	shots = _hits()
	ok(shots >= 63 and shots <= 92, "flurry: %d blows from 60 attacks" % shots)
	arm.call("r_pistol_22")
	p["eq"]["weapon"]["ammo"] = 1
	await c.attack(me, foe)
	ok(_hits() == 1 and int(p["eq"]["weapon"]["ammo"]) == 0, "no extra shot without a round for it")
	arm.call("r_pipe")
	for i in 3: await c.attack(me, foe)
	var landed := 0
	for l in lg:
		if String(l).begins_with("Tester hits"): landed += 1
	ok(landed > 0 and c._streak(me, foe) == landed, "streak counts the hits (%d of %d)" % [c._streak(me, foe), landed])
	arm.call("r_knife_throwing", 1)
	G.remove_item(p, "r_knife_throwing", 99)
	var kept := 0
	for i in 40:
		p["eq"]["weapon"] = G.make_item("r_knife_throwing", 1)
		p["ap"] = 30
		await c.attack(me, foe)
		if p["eq"].get("weapon") is Dictionary: kept += 1
	ok(kept >= 9 and kept <= 31, "returning: %d of 40 throws come back" % kept)
	var h2: Vector2i = m.free_hex_near(MapView.neighbors(foe.hex)[0])
	G.spawn("raider_scav", h2.x, h2.y, "hostile")      # a second enemy keeps the fight going
	m.actors[-1].c["hp_max"] = 100000; m.actors[-1].c["hp"] = 100000
	arm.call("r_smg_45")
	c.start(null, true)
	foe.c["hp"] = 1
	p["ap"] = 5
	await c.attack(me, foe)
	ok(foe.dead and int(p["ap"]) == 3, "relentless: 3 AP back for a kill (%d)" % int(p["ap"]))
	Engine.time_scale = 1.0

func _shots(dir: String) -> void:
	RenderingServer.render_loop_enabled = false        # only the frames that are saved are drawn
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	G.player["inv"].clear()
	G.player["eq"]["weapon"] = G.make_item("pistol_22", 1)
	for id in ["r_pistol_22", "pistol_22", "r_shotgun_double", "r_pistol_9mm", "r_rifle_sniper", "r_plasma_pistol", "r_knife", "r_sledgehammer", "r_smg_9mm", "r_crossbow", "r_grenade_frag"]: G.add_item(G.player, RareWeapons.take(id) if id.begins_with("r_") else G.make_item(id, 1))
	gs.open_window("inventory")
	for n in ["r_pistol_22", "r_shotgun_double", "r_pistol_9mm"]:
		for it in G.player["inv"]:
			if it["id"] == n: gs.window._select(it)
		await get_tree().create_timer(1.0).timeout
		RenderingServer.render_loop_enabled = true
		for i in 4: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, n])
		RenderingServer.render_loop_enabled = false

func _ready() -> void:
	await get_tree().process_frame
	seed(317)
	G.reset()
	G.state["player"] = G.new_player({"name": "Tester", "background": "watchman"})
	G.state["time"] = 12 * 60
	G.logged.connect(func(t, _k): lg.append(t))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			await _shots(a.substr(7))
			get_tree().quit()
			return
	_data()
	_numbers()
	_finding()
	await _fight()
	print("CHECKS %d  FAILS %d" % [checks, fails])
	print("RARE WEAPONS OK" if fails == 0 else "RARE WEAPONS FAILED")
	get_tree().quit()
