extends "res://tests/t_side.gd"
## Paid work far from home (data/quests/longroad.json, scripts/world/ext/longroad.gd), headless:  godot --headless --path . -- --test=t_longroad
## Six quests are taken in Kreuzweg and at the Last Litre and played at the real places through the real dialogue window, each
## along two to four ways. Checked: who waits there stands on ground one can walk to, is put there once and only when it is due,
## guests walk along, are no companions, keep out of a fight and lose the quest when they die; pay, karma and endings are right.
const Sites2 = preload("res://scripts/systems/sites.gd")
const LR = preload("res://scripts/world/ext/longroad.gd")
const Q6 := ["lr_well", "lr_train", "lr_cage", "lr_stag", "lr_paper", "lr_fruit"]

func far(loc: String, deep := false) -> bool:
	## Goes to a place, or to its lowest level, and sends everybody away who would only disturb the test.
	gs.close_window()
	G.discover(loc)
	var mid := String(Sites2.prepare(loc))
	if deep:
		for n in range(1, int(Sites2.levels(loc)) + 1): mid = String(Sites2.ensure_level(loc, n))
	await gs.enter_map(mid, "default")
	for i in 2: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	for a in m.actors.duplicate():
		if a.hostile_now and not a.id.begins_with("lr_"): G.remove_actor(a.id)
	return ok(m.def.get("loc", mid) == loc or Sites2.loc_of(m.id) == loc, "at %s (%s)" % [loc, m.id])

func reach(id: String) -> bool:
	## It is here and the player can walk to it.
	var at := Vector2i(-1, -1)
	var a = m.actor_by_id(id)
	if a != null: at = a.hex
	elif m.props.has(id): at = Vector2i(int(m.props[id]["def"]["x"]), int(m.props[id]["def"]["y"]))
	if not ok(at != Vector2i(-1, -1), "%s is at %s" % [id, m.id]): return false
	var seen := {m.player.hex: true}
	var q: Array = [m.player.hex]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		if MapView.hex_dist(cur, at) <= 2: return ok(true, "")
		for nb in MapView.neighbors(cur):
			if not seen.has(nb) and not m.is_blocked(nb):
				seen[nb] = true
				q.append(nb)
	return ok(false, "one can walk to %s from %s" % [id, str(m.player.hex)])

func kill(id: String) -> void:
	var a = m.actor_by_id(id)
	if ok(a != null, "%s is there to be killed" % id): m.combat.kill(a, m.player)
	for i in 2: await get_tree().process_frame

func new_game(map_id: String, d: Dictionary = {}, pts: Dictionary = {}, coins := 0) -> void:
	await super(map_id, d, pts, 0)
	G.take("coin", G.money())
	if coins > 0: G.give("coin", coins, true)

func talk(actor_id: String) -> bool:
	## Walks up to them first: only who is near takes part in a fight.
	var a = m.actor_by_id(actor_id)
	if a != null: m.player.teleport(m.free_hex_near(a.hex + Vector2i(1, 1)))
	return super(actor_id)

func still() -> void:
	for i in 3: await get_tree().process_frame

# ---------------------------------------------------------------- data
func data_check() -> void:
	for d in DB.dialogues:
		if not String(d).begins_with("lr_"): continue
		var dl: Dictionary = DB.dialogues[d]
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for n in dl["nodes"]:
			for o in dl["nodes"][n].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, n])
				ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, n, o["to"]])
	for q in Q6:
		ok(DB.quests.has(q) and DB.quests[q].has("pay") and String(DB.quests[q].get("desc", "")) != "", q + " says what it is and what it pays")
		var far_off := 0.0
		for s in DB.quests[q]["stages"].values():
			var l = DB.locations.get(String(s.get("loc", "")), {})
			var h = DB.locations.get(String(DB.quests[q]["loc"]), {})
			if not l.is_empty(): far_off = maxf(far_off, Vector2(l["x"], l["y"]).distance_to(Vector2(h["x"], h["y"])))
		ok(far_off > 100.0, "%s leads far away (%d)" % [q, int(far_off)])
	for e in LR.data()["places"]:
		if e.has("prop"): ok(DB.manifests["props"].has(e["prop"]), "picture " + String(e["prop"]))

# ---------------------------------------------------------------- 1. the woman at the well
func take_well() -> void:
	await new_game("kreuzweg", {}, {"persuasion": 60}, 200)
	reach("lr_hedwig")
	talk("lr_hedwig")
	path(["Glasdorf is more than a hundred", "What do you pay?", "Get your bag", "[Take the stool.]"])
	ok(stage("lr_well") == 10 and G.guest("lr_hedwig") and coins() == 260, "Hedwig comes along, sixty tokens (%d)" % coins())
	ok(m.actors.filter(func(a): return a.id == "lr_hedwig").size() == 1, "she is there once")
	G.add_companion("mara_voss")

func well() -> void:
	await take_well()
	var lib = load("res://scripts/world/ext/companions.gd")
	ok(G.state["companions"].filter(func(c): return String(c.get("guest", "")) != "").size() == 1, "one guest")
	gs.open_window("companions")
	gs.window._sel = "lr_hedwig"
	gs.window._refresh()
	gs.close_window()
	await far("glasdorf")
	ok(m.actor_by_id("lr_hedwig") != null, "she is in Glasdorf with you")
	for id in ["lr_well", "lr_saw1", "lr_saw2", "lr_saw3"]: reach(id)
	use_prop("lr_well")
	ok(node() == "sawing", "somebody is at the well")
	talk("lr_saw1")
	ok(stage("lr_well") == 20, "stage 20")
	path(["[Look at Hedwig.]", "[Go on.]", "What does the gentleman", "[Let them go.]"])
	await still()
	var was: Vector2 = m.actor_by_id("lr_saw1").position if m.actor_by_id("lr_saw1") != null else Vector2.ZERO
	await get_tree().create_timer(2.0).timeout
	var saw = m.actor_by_id("lr_saw1")
	ok(saw != null and saw.position.distance_to(was) > 60.0, "the three walk away (%s, %.0f)" % [saw, saw.position.distance_to(was) if saw != null else -1.0])
	await get_tree().create_timer(4.5).timeout
	ok(m.actor_by_id("lr_saw1") == null and m.actor_by_id("lr_saw2") == null and m.actor_by_id("lr_saw3") == null, "  and are gone")
	ok(coins() == 180, "eighty tokens paid (%d)" % coins())
	use_prop("lr_well")
	path(["[Let her go", "[Wave too.]", "You waved.", "[Pull her up.]"])
	ok(stage("lr_well") == 40 and G.guest("lr_hedwig"), "she wants to go home")
	await far("glasdorf")
	ok(m.actor_by_id("lr_saw1") == null, "they do not come back")
	ok(m.props.has("lr_well"), "  the woman stands")
	await go("kreuzweg")
	talk("lr_hedwig")
	var before := coins()
	path(["[Take it."])
	ok(G.quest_done("lr_well") and stage("lr_well") == 110 and coins() == before + 260 and not G.guest("lr_hedwig"), "paid and at home (%d)" % (coins() - before))
	await go("roadhouse")
	await go("kreuzweg")
	ok(m.actors.filter(func(a): return a.id == "lr_hedwig").size() == 1, "she sits at the gate")
	talk("lr_hedwig")
	ok(node() == "home_after", "and tells it")

func well_stay() -> void:
	await take_well()
	await far("glasdorf")
	talk("lr_saw1")
	path(["You have heard what happens", "[Breathe out.]"])
	await still()
	use_prop("lr_well")
	var before := coins()
	path(["[Let her go", "[Stand still.]", "Stay as long", "[Cover her."])
	ok(G.quest_done("lr_well") and stage("lr_well") == 100 and coins() == before + 200, "she stays (%d)" % (coins() - before))
	await still()
	ok(m.actor_by_id("lr_hedwig") == null and not G.guest("lr_hedwig"), "and walks no further")
	use_prop("lr_well")
	ok(node() == "after", "there are two of them now")

func well_cut_and_dead() -> void:
	await take_well()
	await far("glasdorf")
	talk("lr_saw1")
	path(["Carry on.", "[Count the money.]"])
	ok(stage("lr_well") == 120 and coins() == 380 and G.karma() < 0, "they saw, 120 tokens (%d, karma %d)" % [coins(), G.karma()])
	await take_well()
	await far("glasdorf")
	talk("lr_saw1")
	path(["Take the wire off her.", "[Draw.]"])
	await still()
	ok(m.combat.active and m.actor_by_id("lr_saw2").hostile_now, "a fight")
	ok(not m.actor_by_id("lr_hedwig").hostile_now, "Hedwig is on our side")
	await kill("lr_hedwig")
	await still()
	ok(stage("lr_well") == 190 and G.state["quests"]["lr_well"]["failed"] and not G.guest("lr_hedwig") and G.companion("mara_voss"), "her death loses the quest, Mara is still there")
	m.combat.end_combat() if m.combat.has_method("end_combat") else null

# ---------------------------------------------------------------- 2. the train
func train() -> void:
	await new_game("roadhouse", {}, {"persuasion": 70}, 0)
	reach("lr_pless")
	talk("lr_pless")
	path(["What is in the files?", "What do you pay?", "I will bring you the roll."])
	ok(stage("lr_train") == 10, "taken")
	await far("heath_halt")
	reach("lr_telegraph")
	use_prop("lr_telegraph")
	path(["[Tear off"])
	ok(G.has_item("lr_telegram"), "the second telegram")
	await far("heath_halt", true)
	for id in ["lr_kranich", "lr_man1", "lr_man2", "lr_man3", "lr_man4"]: reach(id)
	talk("lr_kranich")
	path(["[Go on.]", "[Hand him the telegram.]", "[Go on.]", "[Take off your hat.]"])
	await still()
	ok(stage("lr_train") == 30 and G.has_item("lr_roll") and not G.has_item("lr_telegram"), "relieved, the roll is yours")
	ok(m.actor_by_id("lr_kranich") == null or m.actor_by_id("lr_kranich").dead, "they lie down")
	await go("roadhouse")
	talk("lr_pless")
	path(["They were never missing.", "[Shake his hand.]"])
	ok(stage("lr_train") == 110 and coins() == 180 and G.rep("directorate") == -4 and not G.has_item("lr_roll"), "on duty (%d, %d)" % [coins(), G.rep("directorate")])

func train_fight() -> void:
	await new_game("roadhouse", {}, {}, 0)
	G.quest_set("lr_train", 10)
	await far("heath_halt", true)
	talk("lr_kranich")
	path(["[Go on.]", "[Take the book"])
	await still()
	ok(m.combat.active, "they stand to")
	var a = m.actor_by_id("lr_kranich")
	ok((a.c["inv"] as Array).any(func(i): return i["id"] == "lr_roll"), "he carries the roll")
	for id in ["lr_man1", "lr_man2", "lr_man3", "lr_man4", "lr_kranich"]: await kill(id)
	G.give("lr_roll")
	await go("roadhouse")
	talk("lr_pless")
	path(["There is your roll.", "[Go.]"])
	ok(stage("lr_train") == 100 and coins() >= 320, "closed (%d)" % coins())

# ---------------------------------------------------------------- 3. the cage
func cage(how: String) -> void:
	await new_game("roadhouse", {}, {"medicine": 60}, 0)
	reach("lr_trude")
	talk("lr_trude")
	path(["When was this?", "And you still send", "What do you want done?", "I will go down."])
	ok(stage("lr_cage") == 10, "taken")
	await far("zeche_morgenstern", true)
	reach("lr_rider")
	reach("lr_nest")
	ok(m.actor_by_id("lr_rider").hostile_now, "it is no friend")
	use_prop("lr_nest")
	ok(node() == "no", "not while it lives")
	gs.close_window()
	await kill("lr_rider")
	ok(stage("lr_cage") == 20, "dead")
	use_prop("lr_nest")
	pick("[Take only the lamp.]" if how == "paid" else "[Take the lamp and")
	ok(stage("lr_cage") == 30 and G.has_item("lr_lamp") and G.has_item("lr_tags") == (how != "paid"), "the lamp")
	await go("roadhouse")
	var before := coins()
	talk("lr_trude")
	if how == "paid": path(["It is dead.", "[Go.]"])
	elif how == "tags": path(["These were with it.", "[Leave her"])
	else: path(["Trude. It came", "[Give her the tags", "[Go with her"])
	ok(stage("lr_cage") == {"paid": 100, "tags": 110, "bell": 120}[how] and coins() - before == {"paid": 240, "tags": 300, "bell": 240}[how], "%s: %d tokens" % [how, coins() - before])
	ok(not G.has_item("lr_lamp"), "she has the lamp")

# ---------------------------------------------------------------- 4. the stag
func stag(good: bool) -> void:
	await new_game("kreuzweg", {}, {}, 0)
	reach("lr_zerbst")
	talk("lr_zerbst")
	path(["What did you have", "Four hundred."])
	ok(stage("lr_stag") == 10, "taken")
	await far("hexenstein")
	reach("lr_warden")
	reach("lr_whitestag")
	ok(m.actor_by_id("lr_wolf1") == null, "no pack yet")
	if good:
		talk("lr_warden")
		path(["[Lift your heel.]", "A man in Kreuzweg pays", "I had not thought", "I will see to the wolves."])
		await still()
		ok(stage("lr_stag") == 20, "stage 20")
		for i in 4: reach("lr_wolf%d" % (i + 1))
		for i in 4: await kill("lr_wolf%d" % (i + 1))
		ok(stage("lr_stag") == 25, "four wolves (stage %d)" % stage("lr_stag"))
		talk("lr_warden")
		path(["[Plant it."])
		ok(stage("lr_stag") == 30 and G.has_item("lr_antlers_shed") and G.rep("roots") == 8, "shed antlers")
	else:
		await kill("lr_whitestag")
		ok(stage("lr_stag") == 30 and G.has_item("lr_antlers") and G.rep("roots") == -12, "the stag is dead")
		talk("lr_warden")
		ok(node() == "dead", "the warden counts alone")
		gs.close_window()
	await go("kreuzweg")
	talk("lr_zerbst")
	if good: path(["It did put them down.", "Said what?"])
	else: path(["[Say nothing.", "[Go.]"])
	ok(stage("lr_stag") == (110 if good else 100) and coins() == (460 if good else 400), "%s: %d tokens, stage %d" % ["shed" if good else "shot", coins(), stage("lr_stag")])
	ok(not G.has_item("lr_antlers") and not G.has_item("lr_antlers_shed"), "Zerbst has them")

# ---------------------------------------------------------------- 5. the paper
func paper(how: String) -> void:
	await new_game("kreuzweg", {}, {"persuasion": 70}, 0)
	reach("lr_klotz")
	talk("lr_klotz")
	path(["Go on.", "One copy"])
	ok(stage("lr_paper") == 10, "taken")
	await far("druckhaus_merkur", true)
	reach("lr_bundle")
	use_prop("lr_bundle")
	path(["[Take a clean copy.]"])
	ok(stage("lr_paper") == 20 and G.has_item("lr_edition"), "a copy")
	if how != "sold":
		for e in DB.items["lr_edition"]["read_do"]: ev(e, "read_do")
		ok(G.flag("lr_paper_read"), "read")
	await go("kreuzweg")
	if how == "box":
		reach("lr_box")
		use_prop("lr_box")
		path(["[Put the edition in the window, page seven", "[Leave it to them.]"])
		ok(stage("lr_paper") == 110 and coins() == 0 and G.rep("archive") == 3, "delivered")
		talk("lr_klotz")
		ok(node() == "after_box", "Klotz sits on the step")
		return
	talk("lr_klotz")
	if how == "sold": path(["No. Two hundred.", "[Go.]"])
	elif how == "dear": path(["Page seven.", "Three hundred and fifty", "[Go.]"])
	else: path(["Page seven.", "Then print that.", "[Hold the ladder.]"])
	ok(stage("lr_paper") == {"sold": 100, "dear": 100, "rehm": 105}[how] and coins() == {"sold": 200, "dear": 350, "rehm": 200}[how], "%s: %d" % [how, coins()])
	talk("lr_klotz")
	ok(node() == "after", "and after")

# ---------------------------------------------------------------- 6. the fruit
func fruit(how: String) -> void:
	await new_game("kreuzweg", {}, {"persuasion": 70, "medicine": 60}, 300)
	reach("lr_anton")
	talk("lr_anton")
	path(["Where is your sister?", "What do you want me", "I will get her."])
	ok(stage("lr_fruit") == 10, "taken")
	await far("kelterhof")
	for id in ["lr_adelheid", "lr_luise", "lr_table", "lr_gm1", "lr_gm2", "lr_gm3"]: reach(id)
	talk("lr_luise")
	ok(node() == "table", "she smiles")
	gs.close_window()
	talk("lr_adelheid")
	pick("I am here for Luise")
	if how == "eat": path(["If I eat one", "[Get up."])
	elif how == "sold": path(["What would it cost?", "Luise. Get your things."])
	else: path(["Then she can come", "Luise. Get your things."])
	ok(stage("lr_fruit") == 20 and G.guest("lr_luise") and G.has_item("lr_red_fruit"), "Luise comes along")
	ok(m.actors.filter(func(a): return a.id == "lr_luise").size() == 1, "once")
	talk("lr_luise")
	ok(node() == "road", "on the road (%s)" % node())
	path(["How are you?", "You walk like a duck.", "[Go on.]", "Tell me about your brother.", "[Go on.]", "Let's go on."])
	ok(G.flag("lr_sixty") and G.num("lr_rude") == 1, "she told it")
	G.add_time(121 * 60)
	await still()
	ok(stage("lr_fruit") == 25, "the fifth day (stage %d)" % stage("lr_fruit"))
	if how == "late":
		G.add_time(25 * 60)
		await still()
		ok(stage("lr_fruit") == 130 and not G.guest("lr_luise") and G.state["quests"]["lr_fruit"]["failed"], "gone in the morning")
		return
	talk("lr_luise")
	ok(node() == "fifth", "the fifth night (%s)" % node())
	if how == "gone":
		path(["Then go.", "[Watch her go.]"])
		await still()
		ok(stage("lr_fruit") == 120 and not G.guest("lr_luise") and m.actor_by_id("lr_luise") == null, "she went")
		return
	if how == "eat": path(["You walk like a duck, your", "[Pack up"])
	elif how == "sold": path(["[Give her one", "[Pack up"])
	else: path(["[Boil water.", "[Pack up"])
	ok(stage("lr_fruit") == 28, "through")
	await go("kreuzweg")
	ok(m.actor_by_id("lr_luise") != null, "in Kreuzweg")
	var before := coins()
	talk("lr_anton")
	if how == "sold": path(["[Take the money.]", "[Go.]"])
	else: path(["She told me", "[Take a hundred"])
	ok(stage("lr_fruit") == (100 if how == "sold" else 110) and coins() - before == (230 if how == "sold" else 150), "%s: %d" % [how, coins() - before])
	await still()
	ok(not G.guest("lr_luise") and m.actor_by_id("lr_luise") != null, "she stays here")
	talk("lr_luise")
	ok(node() == ("quiet" if how == "sold" else "free"), "and says so")

func saved() -> void:
	## Half way with a guest: saved and loaded.
	await take_well()
	await far("glasdorf")
	var at: Vector2i = m.actor_by_id("lr_saw1").hex
	ok(G.save_game("t_longroad"), "saved")
	G.reset()
	ok(G.load_game("t_longroad"), "loaded")
	await gs.enter_map(String(G.state["map"]), "")
	for i in 2: await get_tree().process_frame
	m = gs.map
	ok(G.guest("lr_hedwig") and stage("lr_well") == 10, "the guest is still a guest")
	ok(m.actors.filter(func(a): return a.id == "lr_saw1").size() == 1 and m.actor_by_id("lr_saw1").hex == at, "everybody stands where they stood")
	ok(m.actors.filter(func(a): return a.id == "lr_hedwig").size() == 1, "Hedwig once")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("LR_ONLY")
	await new_game("kreuzweg")
	data_check()
	var all := {"well": [well, []], "well2": [well_stay, []], "well3": [well_cut_and_dead, []], "train": [train, []], "train2": [train_fight, []], "cage": [cage, ["bell"]], "cage2": [cage, ["tags"]], "cage3": [cage, ["paid"]],
		"stag": [stag, [true]], "stag2": [stag, [false]], "paper": [paper, ["rehm"]], "paper2": [paper, ["box"]], "paper3": [paper, ["dear"]], "paper4": [paper, ["sold"]],
		"fruit": [fruit, ["eat"]], "fruit2": [fruit, ["sold"]], "fruit3": [fruit, ["sat"]], "fruit4": [fruit, ["late"]], "fruit5": [fruit, ["gone"]], "saved": [saved, []]}
	for k in all:
		if only != "" and not only.split(",").has(k): continue
		var f := fails
		var t := Time.get_ticks_msec()
		await (all[k][0] as Callable).callv(all[k][1])
		print("  %s %s (%.1f s)" % ["ok  " if fails == f else "FAIL", k, (Time.get_ticks_msec() - t) / 1000.0])
	print("%d checks, %d failed" % [checks, fails])
	print("LONGROAD OK" if fails == 0 else "LONGROAD FAILED")
	get_tree().quit(0 if fails == 0 else 1)
