extends Node
## Lurkers in lakes, bogs and the sea (scripts/world/ext/lurk.gd), and in flooded rooms (scripts/systems/dungen.gd):
##   timeout 200 ~/tools/godot --headless --path . -- --test=t_lurk [--only=name,name] [--v=1]
## "share" counts on how many generated maps of each kind there is a den. Prints LURK OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var p: Actor
var lk
var fails: Array = []
var checks := 0
const TESTS := ["data", "share", "still", "sneak", "walk", "shot", "gone", "day", "sea", "town", "flooded", "save"]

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
	for i in int(sec / 0.2): lk.tick(0.2)

func wild(region: String, sd: int, biome := "") -> String:
	var e := {"id": "", "kind": "event", "title": "Open country", "text": "", "region": [region], "weight": 1, "danger": 1, "options": []}
	if biome != "": e["biome"] = biome
	return String(load("res://scripts/systems/mapgen.gd").prepare(sd, region, e))

func go(id: String, hour := 23.0) -> void:
	G.state["time"] = int((3 * 24 + hour) * 60)
	await gs.enter_map(id, "default")
	gs.close_window()
	m = gs.map
	p = m.player
	p.stop()
	lk = m.ext["lurk"]
	lk.set_process(false)
	for a in (m.actors as Array).duplicate():
		if a != p and a.hostile_now: m._on_request("remove_actor", a.id)
	m.set_weather("clear")
	lk.settle()

func beside(d: Dictionary, n: int) -> void:
	## The player stands n steps from the den, on land.
	var best := Vector2i(-1, -1)
	var bd := 1e9
	for dy in range(-n - 1, n + 2):
		for dx in range(-n - 1, n + 2):
			var t: Vector2i = d["at"] + Vector2i(dx, dy)
			if not m.inside(t) or m.is_blocked(t) or m.is_water(t) or m.occ.has(t): continue
			var e := absf(m.hex_dist(t, d["at"]) - n)
			if e < bd and not (m.find_path(d["at"], t, null, 1) as Array).is_empty(): bd = e; best = t
	p.teleport(best)
	p.stop()

var _lake := ""
func lake() -> void:
	## A generated map with a den, at night.
	if _lake == "":
		for s in range(1, 30):
			await go(wild("sunken_lowlands", 300 + s))
			if not lk.dens.is_empty(): _lake = String(m.id); break
	else: await go(_lake)
	(G.state["maps"].get(m.id, {}) as Dictionary).erase("lk")
	G.player["hp"] = Rules.max_hp(G.player)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "hunter", "tags": ["rifles", "survival", "stealth"]})
	G.state["time"] = 23 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var only := _arg("only", "")
	for t in TESTS:
		if only != "" and not only.split(",").has(t): continue
		var n0 := fails.size()
		var t0 := Time.get_ticks_msec()
		await call("_t_" + t)
		print("  %s %s  (%d ms)" % [t, "ok" if fails.size() == n0 else "FAILED", Time.get_ticks_msec() - t0])
	print("LURK %s (%d checks, %d failed)" % ["OK" if fails.is_empty() else "FAILED", checks, fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)

func _t_data() -> void:
	for t in ["lake_lurker", "bog_lurker", "canal_lurker", "cellar_lurker", "sh_lurker", "tunnel_lurker"]:
		var d: Dictionary = DB.actors.get(t, {})
		ok(String(d.get("sprite", "")) == "tp_lurker", "%s is a lurker" % t)
		ok(DB.loot.has(String(d.get("loot", ""))), "%s has something on it" % t)
	for s in ["water_swirl", "water_splash", "creature_growl"]: ok(ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % s), "sound %s" % s)

func _t_share() -> void:
	## Scarce enough to stay a fright: some maps with water have one, most maps have none, the cold ones never.
	for e in [["sunken_lowlands", 5], ["black_forest", 4], ["berlin_hollows", 4], ["alpine_vaults", 3]]:
		var n := 0
		var wet := 0
		var who := {}
		for s in int(e[1]):
			await go(wild(String(e[0]), 500 + s))
			if not lk.banks().is_empty(): wet += 1
			if not lk.dens.is_empty(): n += 1
			if not lk.dens.is_empty() and _arg("v", "0") == "1": print("    den on %s seed %d: %s at %s" % [e[0], 500 + s, m.id, lk.dens[0]["at"]])
			for d in lk.dens:
				who[d["tpl"]] = int(who.get(d["tpl"], 0)) + int(d["n"])
				ok(not m.is_blocked(d["at"]) and m.is_water(d["wet"]), "a den lies between land and water")
				ok(m.hex_dist(d["at"], p.hex) >= 12, "not where one arrives")
		print("    %s: %d maps, %d with water, %d with a den %s" % [e[0], e[1], wet, n, who])
		if String(e[0]) == "alpine_vaults": ok(n == 0, "none in the mountains")
		else: ok(n <= wet and (n < int(e[1])), "not on every map")

func _t_still() -> void:
	await lake()
	ok(not lk.dens.is_empty(), "the bog has a den")
	var d: Dictionary = lk.dens[0]
	var at: Vector2i = d["at"]
	lk.settle()
	ok(lk.dens[0]["at"] == at, "always in the same place")
	d = lk.dens[0]
	beside(d, 20)
	run(6.0)
	ok(d["mode"] == "down", "nobody comes up for somebody far away")
	beside(d, 5)
	run(0.5)
	ok(d["mode"] == "ring", "rings on the water when somebody comes near (%s)" % d["mode"])
	run(3.4)
	ok(d["mode"] == "up" and lk.lurkers().size() == int(d["n"]), "it climbs out (%s, %d)" % [d["mode"], lk.lurkers().size()])
	ok(not m.in_combat, "and nobody fights")
	ok(G.flag("lurk_told"), "the player has been told what to do")
	for a in lk.lurkers(): ok(a.has_meta("wl_hold") and a.hostile_now, "it is an enemy, and it waits")
	run(11.0)
	ok(not m.in_combat and d["mode"] in ["up", "back"], "who stands still is not found")
	run(8.0)
	ok(d["mode"] == "down" and lk.lurkers().is_empty(), "it goes back under (%s)" % d["mode"])
	ok(not m.actors.any(func(a): return String(a.c["id"]).begins_with("lk_")), "nothing of it is left on the bank")
	run(20.0)
	ok(d["mode"] == "down", "and stays there for a while")
	run(60.0)
	ok(d["mode"] != "down", "until it comes again")

func _up(n := 5) -> Dictionary:
	await lake()
	var d: Dictionary = lk.dens[0]
	beside(d, n)
	run(4.0)
	ok(d["mode"] == "up", "it is up (%s)" % d["mode"])
	return d

func _t_sneak() -> void:
	var d: Dictionary = await _up()
	p.sneaking = true
	p.moving = true
	run(3.0)
	ok(not m.in_combat and d["mode"] == "up", "a sneaking player is not heard at five steps")
	p.moving = false
	p.sneaking = false

func _t_walk() -> void:
	var d: Dictionary = await _up()
	p.moving = true
	run(0.4)
	p.moving = false
	ok(m.in_combat and d["mode"] == "loose", "a step is enough (%s)" % d["mode"])
	for a in lk.lurkers(): ok(not a.has_meta("wl_hold"), "nothing holds it any more")
	m.combat.stop()

func _t_shot() -> void:
	var d: Dictionary = await _up(6)
	m.combat.start(lk.lurkers()[0])
	run(0.4)
	ok(d["mode"] == "loose", "a fight that the player starts sets it loose")
	m.combat.stop()

func _t_gone() -> void:
	var d: Dictionary = await _up()
	m.combat.start(lk.lurkers()[0])
	run(0.4)
	for a in lk.lurkers(): a.die(); a.c["hp"] = 0
	m.combat.stop()
	run(1.0)
	ok(G.state["maps"][m.id].get("lk", {}).has("gone"), "the den is empty once they are dead")
	await go(_lake)
	beside(lk.dens[0], 5)
	run(5.0)
	ok(lk.dens[0]["mode"] == "down", "nobody comes the next time")
	G.state["maps"][m.id]["lk"]["gone"] = G.day() - 6
	run(5.0)
	ok(lk.dens[0]["mode"] != "down", "after six days somebody else lives there")

func _t_day() -> void:
	await lake()
	G.state["time"] = (3 * 24 + 12) * 60
	beside(lk.dens[0], 4)
	run(8.0)
	ok(lk.dens[0]["mode"] == "down", "by day it stays under water")

func _t_sea() -> void:
	var Sh = load("res://scripts/systems/shore.gd")
	var tried := 0
	var had := 0
	for y in range(20, 1000, 90):
		for x in range(20, 1400, 70):
			if tried >= 5 or had >= 1: break
			var v := Vector2(x, y)
			if Sh.near(v).is_empty(): continue
			var id := String(Sh.prepare(v))
			if id == "": continue
			tried += 1
			await go(id, 23.5)
			if lk._shore == "": continue
			had += 1
			var td = m.ext["tide"]
			var folk: Array = lk._folk()
			for i in 4000:
				var t := Vector2i(randi_range(6, int(m.w) - 7), randi_range(6, int(m.h) - 7))
				if m.is_blocked(t) or td.wet(t) or folk.any(func(f): return m.hex_dist(f, t) < 26): continue
				if [Vector2i(4, 0), Vector2i(-4, 0), Vector2i(0, 4), Vector2i(0, -4)].any(func(o): return td.deep(t + o)):
					p.teleport(t)
					break
			for i in 60: if lk.dens.is_empty(): lk._from_the_sea()
			ok(lk.dens.size() == 1, "%s: one comes out of the sea beside whoever walks along the edge" % id)
			run(4.0)
			ok(lk.lurkers().size() >= 1 and String(lk.lurkers()[0].c["tpl"]) == "sh_lurker", "a tide lurker")
	print("    %d beaches looked at, %d with lurkers" % [tried, had])
	ok(had > 0, "some beaches have them")

func _t_town() -> void:
	for id in ["eisenheim", "gruenwehr", "drijfmarkt", "wrackhafen", "platform_nordstern"]:
		await go(id)
		for d in lk.dens: ok(not lk._folk().any(func(f): return m.hex_dist(f, d["at"]) < 16), "%s: not beside people" % id)
		print("    ", id, " ", lk.dens.size())

func _t_flooded() -> void:
	var D = load("res://scripts/systems/dungen.gd")
	var n := 0
	var k := 0
	for th in ["sewer", "bunker", "metro"]:
		for s in 14:
			var def: Dictionary = D.build({"id": "lk%s%d" % [th, s], "theme": th, "seed": 40 + s, "level": 2, "levels": 2, "danger": 2 + s % 4, "w": 48, "h": 40})
			if def.is_empty(): continue
			k += 1
			for a in def["actors"]: if String(a["tpl"]) == "cellar_lurker": n += 1
	print("    %d of them in %d levels" % [n, k])
	ok(k > 20 and n >= 3 and n < k, "some flooded rooms have one, most levels none")

func _t_save() -> void:
	var d: Dictionary = await _up()
	m.save_state() if m.has_method("save_state") else null
	lk.settle()
	ok(lk.lurkers().is_empty() and not m.actors.any(func(a): return String(a.c["id"]).begins_with("lk_") and not a.dead), "one that was on the bank when the game was saved has gone under")
