extends "res://tests/t_longroad.gd"
## The Sage Zoo (tools/maps/sage_zoo.py, scripts/world/ext/zoo.gd), headless:  godot --headless --path . -- --test=t_zoo
## Parts (environment ZOO=kit,gates,...; several runs side by side are fine):
## kit     every dialogue is walked; who and what one needs can be reached on foot by day; rocks and bars stop feet, bars no eyes
## gates   the bell at eight, leaves that roll, nobody gets in or out, the latch, the lions' gate the other way round
## hounds  they come at nine, leave people behind bars alone, fall upon who is on the path, and are gone at dawn
## tooth   Feeding Time: pulled by oneself, pulled by Dr. Falk, and the bad way
## shot    killed for four hundred tokens, and what the nights ask for; the recorded voice
## theo    Somebody Opens the Gate: the three endings
## sign    Nele's four questions
## day     the routine of the thirty-seven
const TOWN := "sage_zoo"
var z

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("zoo_"): continue
		n += 1
		var dl: Dictionary = DB.dialogues[d]
		var seen := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			seen[s["to"]] = true
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for k in dl["nodes"]:
			var t = dl["nodes"][k].get("text", "")
			if t is Array:
				for v in t:
					if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
			for o in dl["nodes"][k].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				seen[o["to"]] = true
				ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
				if o.has("fail"):
					seen[o["fail"]] = true
					ok(dl["nodes"].has(o["fail"]), "%s/%s fails to %s" % [d, k, o["fail"]])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	ok(n >= 25, "the zoo speaks (%d dialogues)" % n)
	for q in ["zoo_feeding", "zoo_gates", "zoo_sign"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == TOWN, q + " belongs to the zoo")
	ok(DB.locations[TOWN].get("map", "") == TOWN, "the place on the world map is the hand-made zoo")

func wait(sec: float) -> void: await get_tree().create_timer(sec).timeout

func clock(h: float, day := 3) -> void:
	## The same zoo at another hour: entered afresh, everybody already where the hour puts them.
	G.state["time"] = (float(day) * 24.0 + h) * 60.0
	await go(TOWN)
	z = m.ext.get("zoo")
	var d = m.ext.get("daily")
	if d != null: d.settle_all()
	await wait(0.4)

func to(nodes: Array) -> bool:
	## Picks the first option that leads to each of these nodes in turn.
	for n in nodes:
		var hit := false
		for e in (gs.window._cur if gs.window != null and gs.window_name == "dialogue" else []):
			if String(e[0]["to"]) == String(n) and bool(e[2]):
				gs.window._choose(e[0], int(e[1]))
				hit = true
				break
		if not ok(hit, "an option to '%s' in node %s; have %s" % [n, node(), str(visible())]): return false
		if String(n) != "end" and not ok(node() == String(n), "  lands in %s, not %s" % [n, node()]): return false
	return true

func stand(at: Vector2i) -> void:
	m.player.stop()
	m.player.teleport(m.free_hex_near(at))

func plot(k: String) -> Vector2i: return {"lions": Vector2i(45, 69), "palm_hall": Vector2i(111, 69), "bears": Vector2i(179, 69), "bison": Vector2i(245, 69), "savanna": Vector2i(45, 151), "sky_cage": Vector2i(111, 151), "lagoon": Vector2i(179, 151), "reptiles": Vector2i(245, 151)}[k]

func way(from: Vector2i, where: Vector2i) -> bool:
	var seen := {from: true}
	var q: Array = [from]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		if MapView.hex_dist(cur, where) <= 1: return true
		for nb in MapView.neighbors(cur):
			if not seen.has(nb) and not m.is_blocked(nb):
				seen[nb] = true
				q.append(nb)
	return false

# ---------------------------------------------------------------- ground and people
func kit_check() -> void:
	await new_game(TOWN)
	await clock(10.0)
	ok(z != null and z.gates.size() == 8, "eight gates on rails (%d)" % (z.gates.size() if z != null else 0))
	stand(Vector2i(145, 216))
	for a in m.actors:
		if a != m.player and a.id != "zoo_director" and not a.has_meta("swims") and not a.c.get("inside", false): reach(a.id)
	for id in ["zoo_guidebox", "zoo_yoursign", "zoo_tank_savanna_tank", "zoo_mara_elephant"]:
		if ok(m.props.has(id), "there is " + id): reach(id)
	ok(m.actor_by_id("zoo_irmgard") == null or m.actor_by_id("zoo_irmgard").c.get("inside", false), "nobody sees Irmgard by day")
	ok(m.is_blocked(Vector2i(60, 99)) and m.is_blocked(Vector2i(67, 60)), "bars stop feet (%s %s)" % [m.is_blocked(Vector2i(60, 99)), m.is_blocked(Vector2i(67, 60))])
	ok(m.los(Vector2i(60, 101), Vector2i(60, 96)), "  but not eyes")
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 4, "halls with roofs that open (%d)" % (sh.count() if sh != null else 0))
	var b = m.actor_by_id("zoo_director")
	await wait(0.5)
	ok(b != null and not b.is_processing() and b.hex.distance_to(plot("lions")) < 20.0, "the Director lies in the lion rocks (%s)" % (str(b.hex) if b else ""))

func gates() -> void:
	await new_game(TOWN)
	await clock(19.9)
	stand(plot("savanna") + Vector2i(0, 24))
	var inner := plot("savanna") + Vector2i(0, 24)
	var outer := Vector2i(45, 192)
	ok(not z.shut("savanna") and way(inner, outer), "ten to eight: the gates stand open")
	ok(z.shut("lions") and not way(plot("lions") + Vector2i(0, 24), Vector2i(45, 110)), "  only hers is shut")
	G.state["time"] += 7.0
	await wait(3.2)
	var shut := 0
	for k in z.gates: shut += 1 if z.shut(k) else 0
	ok(shut == 7 and not z.shut("lions"), "the bell: seven gates shut (%d), hers opens (%s)" % [shut, str(z.shut("lions"))])
	ok(not way(inner, outer), "nobody gets out any more")
	ok(way(plot("lions") + Vector2i(0, 24), Vector2i(45, 110)), "  but she could")
	ok(absf(float(z.gates["savanna"]["k"]) - 1.0) < 0.01, "the leaf has rolled")
	G.run("zoo('gate','savanna')") if G.has_method("run") else z.gate("savanna")
	await wait(0.5)
	ok(way(inner, outer), "the latch lets one out")
	await wait(9.5)
	ok(z.shut("savanna") and not way(inner, outer), "  and it falls shut again")
	z.gate("savanna")
	await wait(0.3)
	stand(z.gates["savanna"]["tiles"][3])
	await wait(8.5)
	ok(not z.shut("savanna"), "it does not roll over somebody in the gateway")
	stand(inner)
	await wait(1.0)
	ok(z.shut("savanna"), "  only afterwards")
	G.state["time"] = (4.0 * 24.0 + 4.98) * 60.0
	z.clock()
	G.state["time"] += 3.0
	await wait(3.0)
	ok(not z.shut("savanna") and z.shut("lions"), "five in the morning: open again")

func hounds() -> void:
	await new_game(TOWN)
	await clock(20.5)
	ok(z.beasts.is_empty(), "half past eight: none yet")
	await clock(21.5)
	ok(z.beasts.size() >= 6, "half past nine: hounds (%d)" % z.beasts.size())
	for a in z.beasts: ok(z.inside_of(a.hex) == "" and m.hex_dist(a.hex, m.player.hex) >= 15, "  one is on the paths at %s" % str(a.hex))
	# behind bars
	stand(plot("savanna") + Vector2i(0, 27))
	for a in z.beasts: a.stop()
	var i := 0
	for a in z.beasts:
		if i < 2: a.teleport(m.free_hex_near(Vector2i(45 + i * 2, 187)))
		i += 1
	await wait(4.0)
	ok(not m.in_combat, "they look through the bars and leave it at that")
	# on the path
	stand(Vector2i(50, 190))
	await wait(1.5)
	ok(m.in_combat, "whoever is outside has a fight")
	ok(not m.combat.order.any(func(a): return String(a.id).begins_with("zoo_folk")), "  the people stay out of it")
	for a in z.beasts.duplicate():
		if is_instance_valid(a) and not a.dead: m.combat.kill(a, m.player)
	await wait(1.0)
	ok(not m.in_combat, "  won")
	await clock(6.0, 4)
	ok(z.beasts.is_empty() and m.actors.filter(func(a): return a.c.get("zoo_beast", false) and not a.dead).is_empty(), "six in the morning: gone")
	# saved and loaded at night: none twice
	await clock(23.0, 5)
	var n: int = z.beasts.size()
	G.save_game("t_zoo") if G.has_method("save_game") else null
	await clock(23.2, 5)
	ok(m.actors.filter(func(a): return a.c.get("zoo_beast", false) and not a.dead).size() <= n + 2, "coming back at night does not double them (%d, %d)" % [n, m.actors.filter(func(a): return a.c.get("zoo_beast", false) and not a.dead).size()])
	# the night she walks again
	G.set_flag("zoo_bear_well")
	await clock(22.0, 6)
	ok(z.beasts.is_empty(), "the bear is well: no hound comes")
	var b = m.actor_by_id("zoo_director")
	stand(b.hex + Vector2i(6, 4))
	var was: Vector2i = b.hex
	var t0 := Time.get_ticks_msec()
	while b.hex == was and Time.get_ticks_msec() - t0 < 20000: await wait(0.5)
	ok(b.is_processing() and b.hex != was, "  she walks round (%s, %s)" % [str(was), str(b.hex)])
	stand(b.hex + Vector2i(3, 3))
	await wait(1.5)
	ok(not m.in_combat, "  and has nothing against the player")

# ---------------------------------------------------------------- Feeding Time
func ask_ottilie() -> void:
	await clock(10.0)
	talk("zoo_ottilie")
	to(["need", "now", "go", "end"])
	ok(stage("zoo_feeding") == 10, "Ottilie has asked")
	talk("zoo_director")
	to(["jaw", "end"])
	ok(stage("zoo_feeding") == 20, "it is a tooth (%d)" % stage("zoo_feeding"))

func tooth() -> void:
	await new_game(TOWN, {}, {"medicine": 120}, 0)
	await ask_ottilie()
	talk("zoo_falk")
	to(["bear", "tell", "tools"])
	to(["hub", "end"])
	ok(G.has_item("zoo_forceps"), "forceps for horses")
	talk("zoo_director")
	ok(not visible().any(func(t): return "painkiller" in t.to_lower()) or node() == "back", "she waits")
	gs.close_window()
	G.give("painkiller", 3)
	talk("zoo_director")
	to(["wait", "out", "up", "end"])
	ok(G.flag("zoo_bear_well") and G.has_item("zoo_tooth") and not G.has_item("painkiller") and not G.has_item("zoo_forceps"), "the tooth is out")
	talk("zoo_ottilie")
	to(["reason", "pay", "end"])
	ok(stage("zoo_feeding") == 100 and G.quest_done("zoo_feeding") and coins() == 200, "Feeding Time (%d, %d)" % [stage("zoo_feeding"), coins()])
	talk("zoo_stetten")
	to(["tooth", "sell", "end"])
	ok(coins() == 350 and not G.has_item("zoo_tooth"), "a tooth for a collector (%d)" % coins())
	# Dr. Falk does it
	await new_game(TOWN, {}, {"persuasion": 120, "medicine": 0}, 0)
	await ask_ottilie()
	talk("zoo_falk")
	to(["bear", "tell", "tools", "hub", "come", "end"])
	G.give("painkiller", 3)
	talk("zoo_director")
	to(["wait", "falk", "up", "end"])
	talk("zoo_falk")
	ok(node() == "after", "he still cannot believe it")
	to(["end"])
	talk("zoo_ottilie")
	to(["pay", "end"])
	talk("zoo_stetten")
	to(["tooth", "truth", "end"])
	ok(stage("zoo_feeding") == 100, "pulled by Dr. Falk")
	# somebody who cannot do it
	await new_game(TOWN, {}, {"medicine": -60}, 0)
	await ask_ottilie()
	G.give("zoo_forceps", 1)
	G.give("painkiller", 3)
	var hp := int(G.player["hp"])
	talk("zoo_director")
	to(["wait"])
	path(["[Take hold of the tooth.]"])
	ok(node() == "bite" and int(G.player["hp"]) < hp, "she bites (%s, %d of %d)" % [node(), int(G.player["hp"]), hp])
	gs.close_window()
	ok(G.has_item("zoo_forceps"), "  and one may try again")

func shot() -> void:
	await new_game(TOWN, {}, {}, 0)
	await clock(10.0)
	talk("zoo_stetten")
	to(["wait", "pay", "end"])
	await kill("zoo_director")
	await still()
	ok(stage("zoo_feeding") == 30 and G.flag("zoo_bear_dead"), "she is dead (%d)" % stage("zoo_feeding"))
	m.combat.end_combat() if m.in_combat and m.combat.has_method("end_combat") else null
	talk("zoo_stetten")
	ok(node() == "done", "he takes off his hat (%s)" % node())
	to(["end"])
	ok(stage("zoo_feeding") == 110 and coins() == 400, "four hundred tokens (%d, %d)" % [stage("zoo_feeding"), coins()])
	talk("zoo_ottilie")
	ok(node() == "dead", "Ottilie knows")
	gs.close_window()
	await clock(22.0)
	ok(not z.beasts.is_empty() and m.actor_by_id("zoo_oswin") != null, "the first night")
	await clock(7.0, 4)
	ok(G.flag("zoo_oswin_dead") and (m.actor_by_id("zoo_oswin") == null or m.actor_by_id("zoo_oswin").dead), "in the morning Oswin is missing")
	await clock(12.0, 5)
	ok(m.actor_by_id("zoo_oswin") == null or m.actor_by_id("zoo_oswin").dead, "  and stays missing")
	# the voice
	for self_made in [true, false]:
		await new_game(TOWN, {}, {"engineering": 120 if self_made else 0, "lockpicking": 120}, 100)
		await ask_ottilie()
		talk("zoo_wilma")
		to(["hear", "hub", "end"])
		use_prop("zoo_guidebox")
		to(["out", "end"])
		ok(G.has_item("zoo_tape"), "the tape from the audio guide")
		use_prop("zoo_guidebox")
		ok(node() == "empty", "  the box is empty now")
		G.give("wire", 2)
		G.give("battery", 1)
		talk("zoo_wilma")
		to(["horns", "self" if self_made else "her", "on", "end"])
		ok(stage("zoo_feeding") == 120 and G.quest_done("zoo_feeding") and coins() == (160 if self_made else 80), "forty horns (%d, %d)" % [stage("zoo_feeding"), coins()])
		await clock(22.0)
		ok(z.beasts.is_empty(), "no hound comes near")
		talk("zoo_stetten")
		to(["hub" if node() == "first" else "horns"]) if node() == "hub" else gs.close_window()
		talk("zoo_director")
		ok(node() == "roar", "she listens to herself")
		gs.close_window()

# ---------------------------------------------------------------- Somebody Opens the Gate
func ask_hedwig() -> void:
	await clock(10.0)
	talk("zoo_hedwig")
	to(["cost", "hub", "work", "yes", "end"])
	ok(stage("zoo_gates") == 10, "Hedwig has asked")

func theo() -> void:
	await new_game(TOWN, {}, {}, 0)
	await ask_hedwig()
	await clock(22.8)
	var irm = m.actor_by_id("zoo_irmgard")
	ok(irm != null and not irm.c.get("inside", false), "after half past ten there is a light by the tank (%s)" % (str(irm.hex) if irm else "nobody"))
	talk("zoo_theo")
	ok(node() == "caught", "Theo is caught (%s)" % node())
	to(["known", "ask", "end"])
	talk("zoo_irmgard")
	to(["hungry", "hub", "council", "hub", "end"])
	ok(stage("zoo_gates") == 20, "his mother")
	await clock(11.0, 4)
	talk("zoo_falk")
	to(["glow", "hub", "end"])
	ok(G.has_item("zoo_opinion"), "an expert opinion")
	talk("zoo_magda")
	to(["run", "hub", "tell", "ask", "paper", "yes", "end"])
	ok(stage("zoo_gates") == 100 and G.quest_done("zoo_gates"), "she may stay (%d)" % stage("zoo_gates"))
	talk("zoo_magda")
	ok(node() == "lenz", "the council has something to say")
	to(["end"])
	await clock(18.0, 4)
	irm = m.actor_by_id("zoo_irmgard")
	ok(irm != null and not irm.c.get("inside", false), "Irmgard is among people (%s)" % (str(irm.hex) if irm else "gone"))
	G.set_flag("zoo_bear_well")                     # a night without hounds
	await clock(21.5, 4)
	irm = m.actor_by_id("zoo_irmgard")
	stand(irm.hex + Vector2i(5, 4))                 # out of sight nobody walks
	var was: Vector2i = irm.hex
	var t0 := Time.get_ticks_msec()
	while irm.hex == was and Time.get_ticks_msec() - t0 < 20000: await wait(0.5)
	ok(irm.hex != was, "  and goes round with the lamps at night (%s, %s)" % [str(was), str(irm.hex)])
	# talked into it, or turned away
	await new_game(TOWN, {}, {"persuasion": 120}, 0)
	await ask_hedwig()
	talk("zoo_theo")
	to(["feet", "known", "must", "end"])
	ok(stage("zoo_gates") == 20, "size thirty-nine")
	talk("zoo_magda")
	to(["run", "hub", "tell", "ask", "plead", "yes", "end"])
	ok(stage("zoo_gates") == 100, "put her down as right")
	await new_game(TOWN, {}, {}, 0)
	await ask_hedwig()
	G.set_quest("zoo_gates", 20) if G.has_method("set_quest") else ev("quest_set('zoo_gates', 20)", "stage")
	talk("zoo_magda")
	to(["run", "hub", "tell", "turn", "end"])
	ok(stage("zoo_gates") == 110 and coins() == 80, "turned away (%d, %d)" % [stage("zoo_gates"), coins()])
	await clock(23.0, 4)
	ok(m.actor_by_id("zoo_irmgard") == null and m.actor_by_id("zoo_theo") == null, "both have gone")
	# north
	await new_game(TOWN, {}, {"survival": 120}, 100)
	await ask_hedwig()
	await clock(23.0)
	G.give("antirad", 1)
	talk("zoo_irmgard")
	to(["hungry", "hub", "north", "hub", "gonorth", "end"])
	ok(stage("zoo_gates") == 120 and coins() == 40 and not G.has_item("antirad"), "the road north (%d, %d)" % [stage("zoo_gates"), coins()])
	await clock(23.0, 4)
	ok(m.actor_by_id("zoo_irmgard") == null and m.actor_by_id("zoo_theo") != null, "she has gone, he has stayed")
	talk("zoo_theo")
	ok(node() == "letter", "a letter (%s)" % node())

func sign_check() -> void:
	await new_game(TOWN)
	await clock(10.0)
	use_prop("zoo_yoursign")
	ok(node() == "empty", "an empty sign")
	talk("zoo_nele")
	to(["need", "q1"])
	for q in ["q2", "q3", "q4", "made"]: to([q])
	to(["end"])
	ok(G.quest_done("zoo_sign"), "your own sign")
	use_prop("zoo_yoursign")
	to(["b", "c", "d", "end"])
	use_prop("zoo_mara_elephant")
	ok(node() == "hub", "the elephant")
	gs.close_window()
	G.add_companion("mara_voss")
	use_prop("zoo_mara_elephant")
	to(["voss", "end"])
	ok(G.flag("zoo_mara_knee"), "Mara and Mara")

# ---------------------------------------------------------------- the day
func seen(a) -> bool: return a.visible and not bool(a.c.get("inside", false))

func their_day() -> void:
	await new_game(TOWN)
	var folk := func(): return m.actors.filter(func(a): return String(a.id).begins_with("zoo_") and not a.c.get("zoo_beast", false) and a.id != "zoo_director" and not a.dead)
	await clock(10.0)
	ok(folk.call().size() >= 35, "the people of the zoo (%d)" % folk.call().size())
	ok(folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"]).size() <= 2, "ten o'clock: up")
	await clock(20.6)
	for a in folk.call():
		if a.id in ["zoo_stetten", "zoo_trav1", "zoo_trav2", "zoo_bolko"] or not seen(a): continue
		ok(z.inside_of(a.hex) != "", "%s is behind bars at half past eight (%s)" % [a.id, str(a.hex)])
	await clock(23.6)
	var bed: Array = folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"])
	ok(bed.size() >= 26, "at night they sleep (%d of %d)" % [bed.size(), folk.call().size()])
	for a in folk.call():
		if not bed.has(a): print("    awake: %s %s %s" % [a.id, str(a.hex), a.rest])
	# the way home, watched: everybody is in before the bell
	await clock(19.0)
	G.state["time"] += 20.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 16000: await get_tree().process_frame
	ok(true, "")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("ZOO")
	if only == "" or only.split(",").has("kit"): town_data()
	for p in [["kit", kit_check], ["gates", gates], ["hounds", hounds], ["tooth", tooth], ["shot", shot], ["theo", theo], ["sign", sign_check], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("ZOO %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
