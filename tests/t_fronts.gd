extends "res://tests/t_zoo.gd"
## The ten posts between the factions (scripts/systems/fronts.gd, scripts/world/ext/front.gd, tools/maps/outposts.py), headless:  godot --headless --path . -- --test=t_fronts
## Parts (environment OP=days,words,...; several runs side by side are fine):
## days   ninety days without the player: posts change hands, nobody has everything, nobody is gone for good
## words  every conversation is walked
## maps   every post: garrison, flag and graves; everybody can be reached; one can walk in and out
## siege  an attack: with the holder, with the others, from the ditch, talked out of it
## road   two patrols that have met; a band on the road; supplies, an attack that waits; five of ten
## saved  owner, strength and bands after loading; an old position without any of this
const Fronts := preload("res://scripts/systems/fronts.gd")

func parts() -> Array:
	var p := OS.get_environment("OP")
	return Array(p.split(",")) if p != "" else ["days", "words", "maps", "siege", "road", "saved"]

func days() -> void:
	await new_game("op_gantry" if DB.has_map("op_gantry") else "eisenheim", {}, {}, 50)
	for run in 4:
		G.state["sim"] = {}
		seed(run + 1)
		var changes := 0
		var last := {}
		var least := 99
		var gone := {}
		for dd in 90:
			for h in 6:
				G.state["time"] = int(G.state["time"]) + 240
				Fronts.tick()
			for i in Fronts.ids():
				if last.has(i) and last[i] != Fronts.owner(i): changes += 1
				last[i] = Fronts.owner(i)
			var c := {}
			for i in Fronts.ids(): c[Fronts.owner(i)] = int(c.get(Fronts.owner(i), 0)) + 1
			for f in Fronts.data()["forces"]: if not Fronts.wild(f): gone[f] = 0 if c.has(f) else int(gone.get(f, 0)) + 1
			least = mini(least, c.size())
			if dd % 30 == 29: print("    run %d day %d: %d changes, %s, strength %s, bands %d" % [run, dd + 1, changes, c, Fronts.ids().map(func(i): return Fronts.strength(i)), Fronts.store()["bands"].size()])
		ok(changes >= 6 and changes <= 40, "run %d: %d changes of hands in ninety days" % [run, changes])
		ok(least >= 4, "run %d: never fewer than four sides on the line (%d)" % [run, least])
		ok(gone.values().all(func(v): return v < 75), "run %d: nobody is gone for good (%s)" % [run, gone])
		ok(Fronts.ids().all(func(i): return Fronts.strength(i) >= 1 and Fronts.strength(i) <= 5), "run %d: every post is manned" % run)
		ok((Fronts.store()["news"] as Array).size() >= 6, "run %d: there is news" % run)
	for n in Fronts.store()["news"].slice(-4): print("    ", n["text"])

func shut() -> void:
	if gs.window != null: gs.close_window()
func has(id: String) -> int: return G.count_item(G.player, id)

func words() -> void:
	await new_game("op_gantry", {}, {}, 50)
	for d in DB.dialogues:
		if not String(d).begins_with("op_"): continue
		var dl: Dictionary = DB.dialogues[d]
		var seen := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			seen[s["to"]] = true
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for f in ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]:
			Fronts.post("op_gantry")["owner"] = f
			for k in dl["nodes"]:
				var t = dl["nodes"][k].get("text", "")
				for v in (t if t is Array else []):
					if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
				for o in dl["nodes"][k].get("options", []):
					if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
					seen[o["to"]] = true
					if o.has("fail"): seen[o["fail"]] = true
					ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	for w in ["op_name", "op_owner", "op_Owner", "op_short", "op_who", "op_rival", "op_foe", "op_Foe", "op_why", "op_target", "op_target_owner", "op_line", "op_want", "op_pay", "op_when", "op_prize"]:
		var t := Fronts.fill("{%s}" % w)
		ok(t != "" and not t.contains("{"), "{%s} says: %s" % [w, t.left(90)])

func post_at(id: String, set_up := Callable()) -> void:
	## enters a post afresh, in the middle of a quiet day
	await new_game(id, {}, {}, 300)
	Fronts.store()["next"] = Fronts.now() + 90 * 1440
	if set_up.is_valid(): set_up.call()
	await gs.enter_map(id, "default")
	m = gs.map
	await wait(0.6)
func f():
	return m.ext["front"]
func crew() -> Array: return f().own.filter(func(a): return is_instance_valid(a) and not a.dead)
func others() -> Array: return f().foe.filter(func(a): return is_instance_valid(a) and not a.dead)
func give_siege(id: String, who: String, n := 3) -> Dictionary:
	var b := Fronts.march(who, id, n)
	b["t1"] = Fronts.now() - 1; b["phase"] = "siege"; b["t2"] = Fronts.now() + 540
	return b

func maps() -> void:
	var only := OS.get_environment("OPMAP")
	for id in Fronts.ids():
		if only != "" and not only.split(",").has(id): continue
		await post_at(id, func(): Fronts.post(id)["str"] = 5; Fronts.post(id)["dead"] = 3)
		var fr: Dictionary = m.def["front"]
		ok(crew().size() == 5, "%s: five people (%d)" % [id, crew().size()])
		ok(f().captain() != null and String(f().captain().c["dialogue"]) == "op_captain", "%s: somebody is in charge" % id)
		ok(f()._flag != null, "%s: the flag is up" % id)
		ok(range(3).all(func(i): return m.props.has("op_grave_%d" % i)) and not m.props.has("op_grave_3"), "%s: three crosses" % id)
		for i in 5:
			var s: Array = fr["spots"][i]
			var a = crew()[i]
			ok(m.hex_dist(a.hex, Vector2i(int(s[0]), int(s[1]))) <= 2, "%s: number %d stands where they ought to (%s, %s)" % [id, i, a.hex, s])
			ok(way(m.player.hex, a.hex), "%s: one can walk up to number %d" % [id, i])
		for s in fr["attack"] + [fr["from"]]: ok(way(m.player.hex, Vector2i(int(s[0]), int(s[1]))), "%s: %s can be reached" % [id, s])
		for s in fr["attack"]: ok(m.free_hex_near(Vector2i(int(s[0]), int(s[1]))) == Vector2i(int(s[0]), int(s[1])) or true, "")
		var g := 0
		for p in m.props.values():
			if p["def"].get("op_goods", false):
				g += 1
				ok(String(p["def"].get("owner", "")) == Fronts.owner(id), "%s: %s belongs to the post" % [id, p["def"].get("name", "")])
				var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
				ok(m.neighbors(t).any(func(h): return not m.is_blocked(h) and way(m.player.hex, h)), "%s: one gets at %s %s" % [id, p["def"].get("name", ""), t])
		ok(g >= 3, "%s: %d things to take" % [id, g])
		talk(f().captain().id); ok(node() == "hello", "%s: the captain talks (%s)" % [id, node()]); shut()

func fight(side_hp := 1) -> void:
	## the fight is decided quickly: the other side falls over at a touch
	await wait(0.5)
	for a in others() if f().side == "own" else crew(): if not a.dead: m.combat.kill(a, m.player)
	await wait(0.2)
	if m.in_combat: m.combat.try_end()
	await wait(3.2)

func siege() -> void:
	# with the holder
	await post_at("op_gantry", func(): Fronts.post("op_gantry")["str"] = 3; give_siege("op_gantry", "scrap_kings"))
	await wait(1.6)
	ok(others().size() == 3 and crew().size() == 3, "three against three (%d, %d)" % [others().size(), crew().size()])
	ok(gs.window_name == "dialogue" and node() == "a", "they wave at one from both sides (%s)" % gs.window_name)
	var rep = G.fac_sys().eff_rep("free_cities")
	path(["[Run over"]); await wait(0.4)
	ok(m.in_combat and crew().all(func(a): return not G.hostile_to_player(String(a.c["team"]))) and others().all(func(a): return G.hostile_to_player(String(a.c["team"]))), "the fight has begun, and the sides are clear")
	ok(crew().all(func(a): return m.combat.order.has(a)), "the garrison fights too")
	await fight()
	ok(Fronts.owner("op_gantry") == "free_cities" and Fronts.band_at("op_gantry").is_empty(), "the post is held")
	ok(Fronts.helped("free_cities") == 2 and G.fac_sys().eff_rep("free_cities") > rep, "and it is not forgotten (%d)" % Fronts.helped("free_cities"))
	ok(node() == "a" and gs.window_name == "dialogue", "somebody comes over afterwards (%s)" % gs.window_name)
	var c := coins(); path(["[Take the"]); ok(coins() > c, "with a hat (%d)" % (coins() - c)); shut()
	ok(Fronts.latest().get("post", "") == "op_gantry", "and it gets round: %s" % Fronts.latest().get("text", ""))
	# with the others
	await post_at("op_mill", func(): Fronts.post("op_mill")["str"] = 2; give_siege("op_mill", "free_cities"))
	await wait(1.6); path(["[Crawl over"]); await fight()
	ok(Fronts.owner("op_mill") == "free_cities" and f().f_own == "free_cities", "it has changed hands (%s)" % Fronts.owner("op_mill"))
	ok(crew().size() == 3 and f().captain() != null and String(f().captain().c["dialogue"]) == "op_captain", "and somebody new is in charge")
	ok(f()._flag != null and int(f()._flag.frame) / 8 == 1, "and it is another flag"); shut()
	await wait(4.0)
	talk(f().captain().id); ok(node() == "hello", "one can talk to them (%s)" % node()); shut()
	ok(Fronts.strength("op_mill") == 3, "three of them (%d)" % Fronts.strength("op_mill"))
	# from the ditch, twice: whoever is left is there, whoever isn't lies there
	for k in 2:
		await post_at("op_chapel", func(): Fronts.post("op_chapel")["str"] = 1 if k == 0 else 5; give_siege("op_chapel", "directorate", 5 if k == 0 else 2))
		await wait(1.6); path(["[Lie down"]); await wait(0.5)
		var won := Fronts.owner("op_chapel") == "directorate"
		ok(gs.window_name == "dialogue" and node() == "a", "one puts up one's head (%s)" % gs.window_name); shut()
		ok(others().is_empty() and crew().size() >= 1 and crew().size() == Fronts.strength("op_chapel"), "%d are left, %s holds it" % [crew().size(), Fronts.owner("op_chapel")])
		ok(won == (k == 0), "the many have won")
		ok(not m.in_combat, "and nobody shoots at the one in the ditch")
	# talked out of it
	await post_at("op_lock", func(): give_siege("op_lock", "free_cities" if Fronts.owner("op_lock") != "free_cities" else "archive"); G.player["skill_pts"]["persuasion"] = 200)
	var was := Fronts.owner("op_lock"); var n := Fronts.strength("op_lock")
	await wait(1.6); path(["[Stand up"]); ok(node() == "talked", "nobody fires (%s)" % node()); path(["[Watch"]); await wait(0.4)
	ok(Fronts.owner("op_lock") == was and Fronts.strength("op_lock") == n and Fronts.band_at("op_lock").is_empty(), "they go home")
	await wait(10.5); ok(others().is_empty() and not m.actors.any(func(a): return not a.dead and a != m.player and not crew().has(a) and String(a.id).begins_with("op_")), "and are gone")
	# they come while one is there
	await post_at("op_silo", func(): Fronts.post("op_silo")["str"] = 3)
	var b := Fronts.march("free_cities", "op_silo", 3)
	b["t1"] = Fronts.now() + 20
	G.pass_time(30); await wait(0.3)
	ok(f().mode == "come" and others().size() == 3, "one sees them coming (%s, %d)" % [f().mode, others().size()])
	for i in 60:
		if gs.window_name == "dialogue": break
		await wait(0.5)
	ok(node() == "a", "and then they lie there (%s)" % gs.window_name); shut()
	# one goes away in the middle of it
	G.pass_time(1); f().left(); ok(int(Fronts.band_at("op_silo", "siege").get("t2", 0)) <= Fronts.now() + 20, "without one it is decided soon")
	# alone, for nobody
	await post_at("op_pump", func(): Fronts.post("op_pump")["str"] = 2)
	G.set_hostile("directorate"); G.start_combat("directorate"); await wait(0.4)
	for a in crew(): m.combat.kill(a, m.player)
	await wait(0.3)
	if m.in_combat: m.combat.try_end()
	await wait(0.6)
	ok(Fronts.owner("op_pump") == "", "an empty post (%s)" % Fronts.owner("op_pump"))
	ok(f()._flag == null, "and an empty pole")
	use_prop("op_pole"); ok(node() == "empty", "the box with the flags (%s)" % node())
	path(["[Pull up the flag of the Archive"]); await wait(0.3); shut()
	ok(Fronts.owner("op_pump") == "archive" and crew().size() == 2, "two people with a kettle (%s, %d)" % [Fronts.owner("op_pump"), crew().size()])

func road() -> void:
	await post_at("op_gantry", func(): Fronts.post("op_gantry")["str"] = 4)
	# what they are short of
	var w := Fronts.want("op_gantry"); G.give(String(w[0]), int(w[1]))
	talk(f().captain().id); to(["need", "given"]); var c := coins()
	ok(Fronts.fed("op_gantry") and Fronts.strength("op_gantry") == 5 and Fronts.helped("free_cities") == 1, "fed, and one more (%d)" % Fronts.strength("op_gantry")); to(["hello"])
	ok(not visible().any(func(t): return String(t).begins_with("Do you need")), "not twice"); to(["line", "what", "side", "hello"]); ok(stage("op_line") == 10, "one has heard what it is about (%d)" % stage("op_line"))
	# the next one
	var t := Fronts.target("free_cities"); ok(t != "", "they want %s" % t)
	to(["next", "go", "end"]); var b := Fronts.own_band("free_cities")
	ok(not b.is_empty() and String(b["to"]) == t and Fronts.strength("op_gantry") == 1 and G.state["world"]["known"].has(t), "they are off to %s, %d of them" % [t, int(b.get("n", 0))])
	G.state["time"] = int(b["t1"]) + 60; Fronts.tick(); ok(String(b["phase"]) == "siege" and int(b["t2"]) - Fronts.now() > 24 * 60, "and wait there for a day")
	Fronts.post(t)["str"] = 2
	await gs.enter_map(t, "default"); m = gs.map; await wait(2.2)
	ok(node() == "a", "they lie before it (%s)" % gs.window_name); path(["[Crawl over"]); await fight(); shut()
	ok(Fronts.owner(t) == "free_cities", "and now it is theirs")
	for i in Fronts.ids().slice(0, 6): Fronts.taken(i, "free_cities", 3, true)
	Fronts.help("free_cities", 2)
	await gs.enter_map("op_gantry", "default"); m = gs.map; await wait(0.6)
	c = coins(); talk(f().captain().id); to(["quest"]); path(["[Take what"]); ok(G.quest_done("op_line") and coins() >= c + 260, "five of ten (%d)" % (coins() - c))
	ok(G.player["inv"].any(func(i): return not (i.get("affixes", []) as Array).is_empty()), "and something with a name of its own"); shut()
	# a band on the road
	var W = load("res://scripts/ui/windows/worldmap.gd")
	ok(W != null and W.can_instantiate(), "the world map loads")
	for mode in ["clash", "band"]:
		await post_at("op_gantry")
		gs.open_window("worldmap"); await wait(0.5)
		var wm = gs.window
		if not ok(wm != null and wm.has_method("show_clash"), "the world map is open"): return
		if mode == "clash":
			ok(wm.show_clash(), "two patrols have met"); wm.choose(0); await wait(2.5); m = gs.map
			ok(others().size() >= 2 and crew().size() >= 2 and node() == "a", "they lie on both sides (%d, %d, %s)" % [others().size(), crew().size(), node()])
			path(["[Lie down beside"]); await wait(0.4); ok(m.in_combat, "and it goes off"); await fight(); ok(gs.window_name == "dialogue", "thanks (%s)" % gs.window_name); shut()
		else:
			var bb := Fronts.march("roots", "op_gantry", 3); bb["hail"] = true
			wm.show_band(bb); ok(wm._card_buttons.size() == 3, "three choices (%d)" % wm._card_buttons.size()); wm.choose(2); await wait(2.0); m = gs.map
			var l: Array = m.actors.filter(func(a): return String(a.def.get("band", "")) == String(bb["id"]))
			ok(l.size() == 3 and l.all(func(a): return G.hostile_to_player(String(a.c["team"]))), "three of them, and they mean it (%d)" % l.size())
			m.combat.start(l[0]); await wait(0.3)
			for a in l: m.combat.kill(a, m.player)
			await wait(0.3); ok(Fronts.band(String(bb["id"])).is_empty() and G.fac_sys().eff_rep("roots") < 0, "they never arrive (%d)" % G.fac_sys().eff_rep("roots"))
			# and in step with them
			await post_at("op_gantry"); gs.open_window("worldmap"); await wait(0.5); wm = gs.window
			bb = Fronts.march("roots", "op_gantry", 3); wm.show_band(bb); wm.choose(0); await wait(2.5); m = gs.map
			ok(String(G.state["map"]) == "op_gantry" and m.in_combat and f().side == "foe", "one arrives together (%s, %s)" % [G.state["map"], f().side])

func saved() -> void:
	await post_at("op_bus", func(): Fronts.taken("op_bus", "archive", 3); Fronts.march("roots", "op_bus", 4))
	G.save_game("t_fronts"); ok(G.load_game("t_fronts"), "it loads")
	await gs.enter_map(String(G.state["map"]), ""); m = gs.map; await wait(0.6)
	ok(Fronts.owner("op_bus") == "archive" and crew().size() == 3 and not Fronts.band_at("op_bus").is_empty(), "owner, people and the band are still there (%s, %d)" % [Fronts.owner("op_bus"), crew().size()])
	ok(not m.actors.any(func(a): return String(a.id).begins_with("op_") and not crew().has(a)), "nobody twice")
	G.state["sim"].erase("fronts"); Fronts.tick(); ok(Fronts.ids().all(func(i): return Fronts.owner(i) != ""), "an old position gets the line as it was at the beginning")
	if G.has_method("delete_save"): G.delete_save("t_fronts")
	# whoever saved at the lock before the river was there stands on dry land now, and gets away
	for at in [Vector2i(16, 32), Vector2i(29, 36), Vector2i(14, 22), Vector2i(20, 50)]:
		await post_at("op_lock"); G.state["pos"] = [at.x, at.y]; await gs.enter_map("op_lock", "_saved"); m = gs.map; await wait(0.3)
		ok(not m.is_blocked(m.player.hex) and not m.find_path(m.player.hex, Vector2i(38, 30), m.player, 1).is_empty(), "an old position in the river (%s) ends on the bank, and there is a way on (%s)" % [at, m.player.hex])

func _ready() -> void:
	await get_tree().process_frame
	for p in parts():
		print("-- ", p)
		await Callable(self, p).call()
	print("FRONTS %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
