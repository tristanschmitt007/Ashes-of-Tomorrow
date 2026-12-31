extends Node
## Quest system test (headless):  godot --headless --path . -- --test=t_quests
## Part 1 checks the rules in scripts/systems/quests.gd with quests, a map and actors that exist only in memory
## (objective, counters, follow-up stages, deadlines, failure, tracking, reward helper, world-state flags).
## Part 2 runs the real game in Kreuzweg and Rustpit: markers, HUD tracker, journal button, the job board window
## and one job of every kind from taking the notice to the pay. Prints QUESTS OK when everything passed.
const Quests = preload("res://scripts/systems/quests.gd")
var main
var fails := 0
var log: Array = []

class FakeActor extends RefCounted:
	var c := {}
	var id := ""
	var dead := false
	var hostile_now := true
	var hex := Vector2i.ZERO

class FakeMap extends RefCounted:
	var id := "t_map"
	var player = null
	var in_combat := true
	var actors: Array = []
	var props := {}
	var prop_tile := {}
	var def := {}

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func logged(part: String) -> bool:
	for l in log:
		if String(l).find(part) >= 0: return true
	return false

func fake(tpl: String, team: String, extra := {}) -> FakeActor:
	var a := FakeActor.new()
	a.id = "%s_%d" % [tpl, G.new_uid()]
	a.c = {"id": a.id, "tpl": tpl, "name": tpl.capitalize(), "team": team, "tags": []}
	for k in extra: a.c[k] = extra[k]
	return a

func kill_fake(m: FakeMap, a: FakeActor) -> void:
	a.dead = true
	Quests.on_kill(a, null, m)

func _ready() -> void:
	await get_tree().process_frame
	var old_settings: Dictionary = G.settings.duplicate(true)
	G.settings["survival"] = 0
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.logged.connect(func(t, _k): log.append(t))
	Quests.forget()
	print("UNIT TESTS")
	_units()
	print("GAME TEST")
	await _game()
	G.settings = old_settings
	print("QUESTS OK" if fails == 0 else "QUESTS FAILED (%d)" % fails)
	get_tree().quit()

# ---------------------------------------------------------------- part 1
func _units() -> void:
	# objective text
	ok(Quests.brief("Dr. Hahn is dead. I should bring the ledger back to the mill. It rained all day.") == "I should bring the ledger back to the mill.", "brief() picks the sentence that says what to do")
	ok(Quests.brief("The door is open. Nothing moves inside.") == "Nothing moves inside.", "brief() falls back to the last sentence")
	var long_text := "I must " + "walk and walk and ".repeat(20) + "stop."
	ok(Quests.brief(long_text, 80).length() <= 80 and Quests.brief(long_text, 80).ends_with("..."), "brief() cuts long sentences")
	ok(Quests.plural("mutant hound") == "mutant hounds" and Quests.plural("Slag Fly") == "slag flies" and Quests.plural("Watchman") == "watchmen", "plural()")

	# counters, next, deadline, late
	DB.quests["t_hunt"] = {"name": "Test Hunt", "cat": "side", "stages": {
		"10": {"log": "The miller wants three hounds dead and two gears. Then I should come back.", "obj": "Kill hounds and gather gears.",
			"count": [{"kill": "mutant_hound", "n": 3}, {"collect": "gears", "n": 2}], "next": 20},
		"20": {"log": "The hounds are dead. I should go back to the miller before dark.", "hours": 5, "late": 90},
		"30": {"log": "Paid.", "done": true},
		"90": {"log": "The miller found somebody quicker.", "failed": true}}}
	ok(Quests.status("t_hunt") == "" and Quests.tracked() == "", "nothing tracked before the first quest")
	G.quest_set("t_hunt", 10)
	ok(Quests.is_active("t_hunt") and G.quest_active("t_hunt"), "quest_active() after the first stage")
	ok(G.quest_tracked() == "t_hunt", "the first quest is tracked by itself")
	ok(Quests.objective("t_hunt") == "Kill hounds and gather gears.", "objective comes from \"obj\"")
	G.remove_item(G.player, "gears", G.count_item(G.player, "gears"))
	var cs := Quests.counters("t_hunt")
	ok(cs.size() == 2 and cs[0]["kind"] == "kill" and cs[0]["need"] == 3 and cs[0]["have"] == 0 and cs[1]["kind"] == "collect", "two counters, both at zero")
	ok(String(cs[0]["text"]) == "Mutant hounds killed" or String(cs[0]["text"]).to_lower().find("killed") > 0, "kill counter has a label: %s" % cs[0]["text"])
	var fm := FakeMap.new()
	fm.player = fake("player", "player")
	var h1 := fake("mutant_hound", "beasts"); var h2 := fake("mutant_hound", "beasts"); var h3 := fake("mutant_hound", "beasts"); var rat := fake("giant_rat", "beasts")
	fm.actors = [fm.player, h1, h2, h3, rat]
	kill_fake(fm, rat)
	ok(G.quest_count("t_hunt") == 0, "a rat is not a hound")
	kill_fake(fm, h1); kill_fake(fm, h2)
	ok(G.quest_count("t_hunt") == 2 and G.quest("t_hunt") == 10, "two hounds counted")
	ok(logged("Test Hunt:") and logged("2/3"), "the kill is reported in the log")
	kill_fake(fm, h3)
	ok(G.quest_count("t_hunt") == 3 and G.quest("t_hunt") == 10, "three hounds, but the gears are missing")
	G.give("gears", 2, true)
	Quests.update()
	ok(G.quest("t_hunt") == 20, "all counters complete: \"next\" stage set (stage %d)" % G.quest("t_hunt"))
	ok(Quests.minutes_left("t_hunt") == 300 and is_equal_approx(G.quest_hours_left("t_hunt"), 5.0), "stage 20 has five hours")
	ok(Quests.objective("t_hunt") == "I should go back to the miller before dark.", "objective from the log: %s" % Quests.objective("t_hunt"))
	ok(Quests.left_text(300) == "5 h left" and Quests.left_text(45) == "45 min left" and Quests.left_text(3000).begins_with("2 days"), "left_text()")
	G.pass_time(200)
	ok(Quests.minutes_left("t_hunt") == 100 and Quests.is_active("t_hunt"), "time runs")
	G.pass_time(101)
	ok(G.quest("t_hunt") == 90 and G.quest_failed("t_hunt"), "deadline passed: the \"late\" stage is set and the quest has failed")
	ok(Quests.tracked() == "", "a failed quest is not tracked")

	# deadline without a late stage, quest_fail, quest_deadline
	DB.quests["t_dl"] = {"name": "Test Deadline", "stages": {"10": {"log": "Two hours.", "hours": 2}, "20": {"log": "Done.", "done": true}}}
	G.quest_set("t_dl", 10)
	ok(G.quest_tracked() == "t_dl", "the next new quest takes the free HUD slot")
	G.pass_time(121)
	ok(G.quest_failed("t_dl") and not G.quest_done("t_dl") and G.quest("t_dl") == 10, "no late stage: the quest fails where it stands")
	ok(String(Quests.entry("t_dl")["log"][-1]["text"]) == "I ran out of time.", "the failure is written into the journal")
	# what a quest pays
	DB.quests["t_pay"] = {"name": "Pay", "stages": {"10": {"log": "Go."}, "100": {"log": "A.", "done": true, "xp": 50, "do": ["give('coin', 40)"]}, "110": {"log": "B.", "done": true, "do": ["karma_add(1)", "give('coin', 90)"]}}}
	G.quest_set("t_pay", 10)
	ok(Quests.pay_text("t_pay") == "40 to 90 tokens, depending on how it ends", "two endings, two prices: %s" % Quests.pay_text("t_pay"))
	DB.quests["t_pay"]["pay"] = "A dry bed and 40 tokens"
	ok(Quests.pay_text("t_pay") == "A dry bed and 40 tokens", "what was promised comes first")
	G.quest_set("t_pay", 100)
	ok(Quests.pay_text("t_pay") == "40 tokens, 50 XP", "afterwards the journal says what was handed over")
	DB.quests["t_pay"]["stages"]["100"].erase("do")
	DB.quests.erase("t_pay")
	G.state["quests"].erase("t_pay")
	DB.quests["t_free"] = {"name": "Test Free", "stages": {"10": {"log": "Open end."}, "20": {"log": "Later."}, "30": {"log": "Done.", "done": true}}}
	G.quest_set("t_free", 10)
	G.quest_deadline("t_free", 1.0, 20)
	ok(Quests.minutes_left("t_free") == 60, "quest_deadline() from a script")
	G.pass_time(61)
	ok(G.quest("t_free") == 20 and Quests.is_active("t_free") and Quests.minutes_left("t_free") == -1, "script deadline moved the quest to its late stage")
	G.quest_fail("t_free", "I let it go.")
	ok(G.quest_failed("t_free") and logged("Quest failed: Test Free"), "quest_fail()")
	G.quest_set("t_free", 30)
	ok(not G.quest_done("t_free"), "a failed quest stays failed")

	# visit, flag and condition counters
	DB.locations["t_place"] = {"name": "Test Place", "region": "iron_basin", "x": 300, "y": 300, "type": "ruin", "desc": "Only in this test."}
	DB.quests["t_walk"] = {"name": "Test Walk", "loc": "t_place", "stages": {
		"10": {"log": "Go there.", "count": [{"visit": "t_place"}], "next": 20},
		"20": {"log": "Count.", "count": [{"flag": "t_num", "n": 2, "text": "Marks made"}, {"if": "flag('t_cond')", "text": "Door open"}], "next": 30},
		"30": {"log": "Done.", "done": true}}}
	G.quest_set("t_walk", 10)
	Quests.update()
	ok(G.quest("t_walk") == 10 and Quests.counters("t_walk")[0]["text"] == "Reach Test Place", "visit counter waits")
	var wm := Quests.world_marks()
	var found_mark := false
	for x in wm:
		if x["loc"] == "t_place" and x["quest"] == "t_walk": found_mark = true
	ok(found_mark and Quests.target_loc("t_walk") == "t_place", "the quest's location is a world map target")
	var w: Dictionary = G.state["world"]
	var old := [w.get("x", 0.0), w.get("y", 0.0), w.get("away", false)]
	w["x"] = 300.0; w["y"] = 300.0; w["away"] = true
	ok(Quests.where() == "t_place" and Quests.at("t_place"), "where() on the world map")
	Quests.update()
	ok(G.quest("t_walk") == 20, "standing on the place completes the visit")
	w["x"] = old[0]; w["y"] = old[1]; w["away"] = old[2]
	G.add_num("t_num", 2)
	Quests.update()
	ok(G.quest("t_walk") == 20 and Quests.counters("t_walk")[0]["done"] and not Quests.counters("t_walk")[1]["done"], "flag counter done, condition open")
	G.set_flag("t_cond")
	Quests.update()
	ok(G.quest_done("t_walk"), "condition counter completes the quest")

	# tracking by hand
	DB.quests["t_a"] = {"name": "Test A", "stages": {"10": {"log": "A."}, "20": {"log": "Done.", "done": true}}}
	DB.quests["t_b"] = {"name": "Test B", "stages": {"10": {"log": "B."}, "20": {"log": "Done.", "done": true}}}
	G.quest_set("t_a", 10); G.quest_set("t_b", 10)
	ok(G.quest_tracked() == "t_a", "a second new quest does not steal the HUD")
	G.quest_track("t_b")
	ok(G.quest_tracked() == "t_b", "quest_track()")
	G.quest_set("t_b", 20)
	ok(G.quest_tracked() == "t_a", "when the tracked quest ends, the latest active one follows")
	G.quest_track("")
	ok(G.quest_tracked() == "", "tracking can be switched off")
	G.quest_set("t_a", 20)

	# reward helper
	var coin0 := G.money()
	var xp0 := int(G.player.get("xp", 0))
	var r: Dictionary = Quests.reward(2)
	ok(G.money() - coin0 == 80 and r["coin"] == 80 and r["xp"] == 120, "reward(2) pays 80 tokens and 120 XP")
	ok(int(G.player.get("xp", 0)) != xp0 or int(G.player.get("level", 1)) > 1, "reward gives experience")
	var band0 := G.count_item(G.player, "bandage")
	G.reward(5, "", "bandage")
	ok(G.money() - coin0 == 80 + 320 and G.count_item(G.player, "bandage") == band0 + 1, "G.reward(5, '', item) pays 320 tokens and the item")

	# world-state flags for the epilogues
	var rp := FakeMap.new()
	rp.id = "rustpit"
	rp.player = fm.player
	rp.actors = [rp.player]
	for i in 5: rp.actors.append(fake("raider", "rustpit"))
	rp.actors.append(fake("mutant_hound", "beasts"))
	G.set_flag("rustpit_allied")
	for i in range(1, 5): kill_fake(rp, rp.actors[i])
	ok(not G.flag("rustpit_cleared"), "one raider left: Rustpit is not cleared")
	kill_fake(rp, rp.actors[5])
	ok(G.flag("rustpit_cleared") and not G.flag("rustpit_allied"), "everybody dead: rustpit_cleared set, rustpit_allied dropped")
	ok(Quests.sys()["wiped"].has("rustpit"), "the wiped place is remembered")
	var kw := FakeMap.new()
	kw.id = "kreuzweg"; kw.player = fm.player; kw.actors = [kw.player]
	for i in 6: kw.actors.append(fake("townsman", "kreuzweg"))
	for i in 4: kw.actors.append(fake("driver", "t_caravan"))
	for i in range(7, 11): kill_fake(kw, kw.actors[i])
	ok(not G.flag("kreuzweg_burned") and not Quests.sys()["wiped"].has("kreuzweg"), "four dead guests do not make a town burned")
	for i in range(1, 7): kill_fake(kw, kw.actors[i])
	ok(G.flag("kreuzweg_burned"), "kreuzweg_burned")
	var hq := String(DB.factions.get("directorate", {}).get("hq", ""))
	if hq != "" and DB.locations.has(hq):
		var bh := FakeMap.new()
		bh.id = hq; bh.player = fm.player; bh.actors = [bh.player]
		for i in 4: bh.actors.append(fake("soldier", "directorate"))
		for i in range(1, 5): kill_fake(bh, bh.actors[i])
		ok(G.flag("destroyed_directorate") and not G.flag("destroyed_free_cities"), "destroyed_directorate after its headquarters was emptied")
	else:
		ok(false, "the Directorate has a headquarters location")
	var pip := fake("pip", "player", {"companion": true})
	pip.c["id"] = "pip"
	G.settings["permadeath_companions"] = false
	kill_fake(fm, pip)
	ok(not G.flag("pip_dead"), "without permadeath a fallen companion is not dead")
	G.settings["permadeath_companions"] = true
	kill_fake(fm, pip)
	ok(G.flag("pip_dead"), "pip_dead with permadeath")
	G.settings["permadeath_companions"] = false
	var epi_do: Array = DB.quests.get("kw_two_sermons", {}).get("stages", {}).get("100", {}).get("do", [])
	ok(epi_do.has("set_flag('kreuzweg_annexed')"), "kw_two_sermons stage 100 sets kreuzweg_annexed")
	G.quest_set("rp_q_leverage", 10); G.quest_set("rp_q_leverage", 30)
	ok(G.flag("rustpit_allied") == true, "rp_q_leverage stage 30 sets rustpit_allied")
	G.quest_set("bf_q_count", 10); G.quest_set("bf_q_count", 30)
	ok(G.flag("bonefield_peace") == true, "bf_q_count stage 30 sets bonefield_peace")
	for f in ["rustpit_cleared", "rustpit_allied", "kreuzweg_burned", "destroyed_directorate", "pip_dead", "bonefield_peace"]: G.set_flag(f, false)
	Quests.sys()["wiped"].clear()

	# job generation: every board, several periods
	var tpl: Dictionary = Quests.templates()
	ok(tpl.size() == 5, "five job templates: %s" % str(tpl.keys()))
	var kinds := {}
	var bad: Array = []
	var total := 0
	var boards: Array = []
	for id in DB.locations:
		if ["town", "settlement"].has(String(DB.locations[id].get("type", ""))) and id != "eisenheim": boards.append(id)
	boards.sort()
	for b in boards.slice(0, 12) + ["kreuzweg"]:
		for p in 3:
			for j in Quests.generate(b, p):
				total += 1
				kinds[j["kind"]] = int(kinds.get(j["kind"], 0)) + 1
				var why := ""
				if int(j["pay"]) <= 0 or int(j["hours"]) <= 0 or int(j["xp"]) <= 0: why = "no pay, time or xp"
				match String(j["kind"]):
					"bounty":
						if not DB.actors.has(j["target"]) or int(j["n"]) < 1: why = "bounty target"
					"fetch":
						if not DB.items.has(j["target"]) or int(j["n"]) < 1: why = "fetch item"
					"delivery":
						if not DB.locations.has(j["loc"]) or not ["town", "settlement"].has(String(DB.locations[j["loc"]].get("type", ""))) or j["loc"] == b: why = "delivery target"
					"clear", "find":
						if not DB.locations.has(j["loc"]) or not Quests.can_enter(j["loc"]): why = "place cannot be entered"
						elif j["kind"] == "clear" and (Quests.site_levels(j["loc"]) > 0 or String(DB.locations[j["loc"]].get("faction", "")) != ""): why = "clear target has levels or owners"
				var text := Quests.offer_text(j) + Quests.offer_title(j)
				if text.find("{") >= 0 or text.find("}") >= 0: why = "unfilled blank in: " + text
				if Quests.offer_text(j).length() < 40: why = "no notice text"
				var jd: Dictionary = Quests.job_def(j)
				for sk in jd["stages"]:
					if String(jd["stages"][sk].get("log", "")).find("{") >= 0: why = "unfilled blank in stage %s" % sk
				if why != "": bad.append("%s %s: %s" % [b, j["key"], why])
	var says := func(who: String) -> String: return Quests._fill("{issuer} {wants/want} it", {"issuer": who})
	ok(says.call("three families from the south row").ends_with("want it") and says.call("the well wardens").ends_with("want it") and says.call("a widow in the east row").ends_with("wants it") and says.call("the caravan yard").ends_with("wants it"), "several want, one wants")
	ok(total >= 100 and bad.is_empty(), "%d generated notices on 13 boards are all valid %s" % [total, str(bad.slice(0, 3))])
	ok(kinds.size() == 5, "all five kinds appear: %s" % str(kinds))
	var first: Array = Quests.generate("kreuzweg", 0).duplicate(true)
	Quests.forget()
	var again: Array = Quests.generate("kreuzweg", 0)
	ok(first.size() == 5 and str(first) == str(again), "a board shows the same five notices when asked again (town: 5)")
	ok(str(Quests.generate("kreuzweg", 1)) != str(first), "the next period brings other notices")
	ok(Quests.offers("eisenheim").is_empty() and Quests.board_closed("eisenheim") != "", "the board of empty Eisenheim posts nothing")
	G.set_flag("eisenheim_woken")
	ok(Quests.offers("eisenheim").size() >= 3, "after the town wakes, its board posts work")
	G.set_flag("eisenheim_woken", false)
	G.set_flag("bonefield_peace")
	Quests.forget()
	var bf := 0
	for p in range(200, 240):
		for j in Quests.generate("kreuzweg", p):
			if j["kind"] == "clear" and j["loc"] == "bonefield": bf += 1
	ok(Quests.spared("bonefield") and bf == 0, "after a truce nobody posts the clearance of the Bonefield")
	G.set_flag("bonefield_peace", false)
	Quests.forget()
	bf = 0
	for p in range(200, 240):
		for j in Quests.generate("kreuzweg", p):
			if j["kind"] == "clear" and j["loc"] == "bonefield": bf += 1
	ok(bf > 0, "without one, the notice comes up (%d times in 40 periods)" % bf)
	Quests.forget()
	Quests.sys()["boards"].clear()

# ---------------------------------------------------------------- part 2
func make(kind: String, board: String, want_loc := "") -> Dictionary:
	## A job of one kind for a board (optionally at a certain place), pinned on the board.
	var rng := RandomNumberGenerator.new()
	var job := {}
	for i in 400:
		rng.seed = 1000 + i
		job = Quests.make_job(kind, board, rng)
		if not job.is_empty() and (want_loc == "" or String(job["loc"]) == want_loc): break
	return job

func _mark_names(qm, quest: String) -> Array:
	var out: Array = []
	for x in qm.marks:
		if x["quest"] == quest and x.has("prop"): out.append(String(x["prop"]["def"].get("name", "")))
	return out

func slay(m: MapView, a: Actor) -> void:
	m.combat.kill(a, m.player)

func _game() -> void:
	G.state["time"] = 10 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	# the main quest in Eisenheim: objective and markers stage by stage
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var m: MapView = gs.map
	var qm = m.ext.get("questmarks")
	ok(qm != null, "map extension questmarks is loaded")
	if qm == null: return
	var tr = gs.hud.quest_tracker
	ok(tr != null, "the HUD has a quest tracker")
	G.quest_set("main_silence", 10)
	qm.refresh()
	ok(_mark_names(qm, "main_silence") == ["Clinic computer"], "03:17 stage 10 points at the clinic computer: %s" % str(_mark_names(qm, "main_silence")))
	tr.refresh()
	ok(tr.visible and tr.lines() == ["03:17", "Search Eisenheim. The clinic lamp is still on."], "the tracker shows the first objective: %s" % str(tr.lines()))
	G.quest_set("main_silence", 30)
	qm.refresh()
	ok(_mark_names(qm, "main_silence") == ["Maintenance hatch E-2"], "stage 30 points at the hatch: %s" % str(_mark_names(qm, "main_silence")))
	G.quest_set("main_silence", 60)
	qm.refresh()
	ok(_mark_names(qm, "main_silence") == ["Maintenance hatch E-2"], "stage 60, seen from the town: the way down is the hatch")
	tr.refresh()
	ok(tr.lines().size() == 2 and tr.lines()[1] == "Take Stair 3 down to the antechamber.", "the tracker follows the stage")
	gs.open_window("jobs")
	ok(gs.window != null and gs.window.board == "eisenheim" and gs.window.offer_keys().is_empty() and str(gs.window.texts()).find("nobody left in Eisenheim") >= 0 and str(gs.window.texts()).find("TAKE THE JOB") < 0, "the board of empty Eisenheim opens and posts nothing")
	ok(gs.window._sel == "notes" and str(gs.window.texts()).find("STANDING NOTICES") >= 0, "it still shows the town's old notices")
	gs.close_window()

	await gs.enter_map("kreuzweg", "default")
	gs.close_window()
	m = gs.map
	qm = m.ext.get("questmarks")
	ok(qm != null, "questmarks is loaded on every map")
	if qm == null: return
	ok(Quests.board_of(m) == "kreuzweg", "Kreuzweg's board posts under the location kreuzweg")
	var bl: Array = qm.boards()
	ok(bl.size() >= 1, "the notice board of Kreuzweg opens the job board (%d)" % bl.size())
	if bl.is_empty(): return
	ok(String(bl[0]["def"].get("board_text", "")).length() > 20 and not bl[0]["def"].has("text"), "its old text is kept as standing notices")
	qm.refresh()
	var giver = Quests._find_actor(m, "Bruno Haas")
	ok(giver != null and qm.mark_for_actor(giver.id).get("kind", "") == "offer", "a quest giver carries an offer marker")
	var board_mark := ""
	for x in qm.marks:
		if x.has("prop") and x["prop"] == bl[0]: board_mark = x["kind"]
	ok(board_mark == "offer", "the unread board carries an offer marker")
	ok(qm.mark_pos(qm.mark_for_actor(giver.id)) != null if giver != null else false, "markers have a position on the map")
	G.quest_set("kw_late_caravan", 10)
	qm.refresh()
	ok(giver != null and qm.mark_for_actor(giver.id).get("quest", "") != "kw_late_caravan", "the offer marker is gone once the quest runs")
	G.quest_track("kw_late_caravan")
	tr.refresh()
	ok(tr.visible and tr.lines().size() >= 2 and String(tr.lines()[0]) == Quests.quest_name("kw_late_caravan").to_upper() and String(tr.lines()[1]).length() > 10, "tracker shows the quest and an objective: %s" % str(tr.lines()))

	# the board window
	var kw_period := Quests.period()
	var pinned := {}
	for kind in ["fetch", "bounty", "delivery"]:
		var j := make(kind, "kreuzweg")
		ok(not j.is_empty(), "a %s job can be made for Kreuzweg" % kind)
		if not j.is_empty(): pinned[kind] = Quests.pin_notice("kreuzweg", j)
	var j_clear := make("clear", "kreuzweg", "rustpit")
	ok(j_clear.get("loc", "") == "rustpit", "a clearance job for Rustpit can be made (%s)" % j_clear.get("loc", "none"))
	if j_clear.get("loc", "") == "rustpit": pinned["clear"] = Quests.pin_notice("kreuzweg", j_clear)
	var j_find := make("find", "kreuzweg", "rustpit")
	if not j_find.is_empty():
		j_find["alive"] = true
		pinned["find"] = Quests.pin_notice("kreuzweg", j_find)
	var j_find2 := make("find", "kreuzweg", "rustpit")
	if not j_find2.is_empty():
		j_find2["alive"] = false
		j_find2["person"] = "Test Body"
		pinned["find2"] = Quests.pin_notice("kreuzweg", j_find2)
	ok(pinned.has("find") and pinned.has("find2"), "missing-person jobs for Rustpit can be made")
	m.interact(bl[0])
	await get_tree().process_frame
	ok(gs.window_name == "jobs" and gs.window != null, "using the board opens the window `jobs`")
	if gs.window == null or gs.window_name != "jobs": return
	var win = gs.window
	await get_tree().process_frame
	var keys: Array = win.offer_keys()
	ok(win.board == "kreuzweg" and keys.size() >= 5 + pinned.size(), "the window lists the notices (%d)" % keys.size())
	var tx: Array = win.texts()
	ok(str(tx).find("POSTED WORK") >= 0 and str(tx).find("TAKE THE JOB") >= 0 and str(tx).find("STANDING NOTICES") >= 0, "list, detail and standing notices are shown")
	win.select("notes")
	ok(win.texts().has(G.fmt(String(bl[0]["def"]["board_text"]))), "the standing notices show the board's own text")
	for k in keys:
		win.select("offer:" + String(k))
	ok(str(win.texts()).find("Time allowed") >= 0, "every notice can be opened")
	qm.refresh()
	board_mark = ""
	for x in qm.marks:
		if x.has("prop") and x["prop"] == bl[0]: board_mark = x["kind"]
	ok(board_mark == "", "a read board has no marker")

	# fetch
	var coin0 := G.money()
	var q_fetch: String = win.take(pinned.get("fetch", ""))
	ok(q_fetch != "" and G.quest(q_fetch) == 10 and DB.quests.has(q_fetch), "fetch: taking the notice starts a quest (%s)" % q_fetch)
	var jf: Dictionary = Quests.job_of(q_fetch)
	ok(not win.offer_keys().has(pinned.get("fetch", "")), "a taken notice leaves the board")
	ok(not Quests.can_hand_in(q_fetch, "kreuzweg"), "fetch: nothing to hand in yet")
	ok(str(win.texts()).find("GIVE UP") >= 0 and str(win.texts()).find("COLLECT PAY") < 0, "fetch: the job page offers GIVE UP, not COLLECT")
	G.give(String(jf["target"]), int(jf["n"]) + 1, true)
	ok(Quests.can_hand_in(q_fetch, "kreuzweg") and not Quests.can_hand_in(q_fetch, "dreistrom"), "fetch: goods in the pack, pay waits at the posting board only")
	win.select("job:" + q_fetch)
	ok(str(win.texts()).find("COLLECT PAY") >= 0, "fetch: COLLECT PAY appears")
	ok(win.collect(q_fetch) and G.quest_done(q_fetch), "fetch: collected")
	ok(G.money() - coin0 == int(jf["pay"]) and G.count_item(G.player, String(jf["target"])) == 1, "fetch: paid %d tokens, goods taken" % int(jf["pay"]))
	ok(Quests.standing()["done"] == 1, "a finished job counts for the player's name")

	# bounty
	var q_b: String = win.take(pinned.get("bounty", ""))
	var jb: Dictionary = Quests.job_of(q_b)
	ok(q_b != "" and Quests.counters(q_b).size() == 1 and Quests.counters(q_b)[0]["need"] == int(jb["n"]), "bounty: counter for %d x %s" % [int(jb.get("n", 0)), jb.get("target", "?")])
	ok(Quests.minutes_left(q_b) == int(jb["hours"]) * 60, "bounty: deadline of %d hours" % int(jb.get("hours", 0)))
	gs.close_window()
	G.quest_track(q_b)
	for i in int(jb["n"]):
		var c: Dictionary = G.make_char(String(jb["target"]))
		var a: Actor = m._add_actor(c, m.free_hex_near(m.player.hex, 2), {"id": "t_bounty_%d" % i, "dyn": true})
		slay(m, a)
		if i == 0:
			tr.refresh()
			ok(str(tr.lines()).find("1/%d" % int(jb["n"])) >= 0, "bounty: the tracker counts: %s" % str(tr.lines()))
	ok(G.quest(q_b) == 20, "bounty: all heads counted, back to the board (stage %d)" % G.quest(q_b))
	qm.refresh()
	board_mark = ""
	for x in qm.marks:
		if x.has("prop") and x["prop"] == bl[0]: board_mark = x["kind"]
	ok(board_mark == "ready", "the board shows that pay is waiting")
	m.interact(bl[0])
	await get_tree().process_frame
	win = gs.window
	coin0 = G.money()
	ok(win != null and win._sel == "job:" + q_b, "the window opens on the job that can be paid")
	ok(win.collect(q_b) and G.quest_done(q_b) and G.money() - coin0 == int(jb["pay"]), "bounty: paid %d tokens" % int(jb.get("pay", 0)))

	# delivery
	var q_d: String = win.take(pinned.get("delivery", ""))
	var jdv: Dictionary = Quests.job_of(q_d)
	ok(q_d != "" and G.has_item(Quests.PARCEL), "delivery: the parcel is handed over")
	ok(G.state["world"]["known"].has(jdv["loc"]), "delivery: the destination is marked on the map")
	G.quest_track(q_d)
	gs.close_window()
	G.world_map()
	await get_tree().process_frame
	ok(gs.window_name == "worldmap", "world map opens")
	if gs.window_name == "worldmap":
		var wmw = gs.window
		wmw.encounters_enabled = false
		var hit := false
		for x in wmw.quest_marks():
			if x["loc"] == jdv["loc"] and x["quest"] == q_d and x["tracked"]: hit = true
		ok(hit, "world map: the delivery target carries the tracked quest flag")
		wmw._sel = String(jdv["loc"])
		ok(wmw._info_text().find(Quests.quest_name(q_d)) >= 0, "world map: the place info names the quest")
		await get_tree().process_frame
		await get_tree().process_frame
		gs.close_window()
	coin0 = G.money()
	var w: Dictionary = G.state["world"]
	var old := [w["x"], w["y"], w.get("away", false)]
	var dp: Vector2 = Quests.place_pos(String(jdv["loc"]))
	w["x"] = dp.x; w["y"] = dp.y; w["away"] = true
	Quests.update()
	ok(G.quest_done(q_d) and not G.has_item(Quests.PARCEL) and G.money() - coin0 == int(jdv["pay"]), "delivery: arriving with the parcel pays %d tokens" % int(jdv.get("pay", 0)))
	w["x"] = old[0]; w["y"] = old[1]; w["away"] = old[2]

	# abandon
	var j_ab := make("fetch", "kreuzweg")
	var q_ab := Quests.accept("kreuzweg", Quests.pin_notice("kreuzweg", j_ab))
	gs.open_window("jobs")
	win = gs.window
	win.select("job:" + q_ab)
	win._ask_give_up(q_ab)
	ok(str(win.texts()).find("REALLY GIVE UP?") >= 0, "GIVE UP asks once")
	ok(win.give_up(q_ab) and G.quest_failed(q_ab) and Quests.standing()["failed"] == 1, "a job can be given up, and it counts as failed")

	# clearance and missing persons in Rustpit
	var q_c: String = win.take(pinned.get("clear", "")) if pinned.has("clear") else ""
	var q_f: String = win.take(pinned.get("find", "")) if pinned.has("find") else ""
	var q_f2: String = win.take(pinned.get("find2", "")) if pinned.has("find2") else ""
	ok(q_c != "" and q_f != "" and q_f2 != "", "clearance and two searches taken")
	gs.close_window()
	# journal: track button
	gs.open_window("journal", "quests")
	var jw = gs.window
	if jw != null and q_c != "":
		jw.select_quest(q_c)
		ok(str(jw.texts()).find("TRACK ON HUD") >= 0 and str(jw.texts()).find(Quests.quest_name(q_c)) >= 0, "journal: the job is listed with a TRACK button")
		jw.track_quest(q_c)
		ok(G.quest_tracked() == q_c and str(jw.texts()).find("STOP TRACKING") >= 0, "journal: TRACK ON HUD works")
		var said := str(jw.texts())
		ok(said.find("%d tokens" % int(Quests.job_of(q_c)["pay"])) >= 0 and said.find("Pay") >= 0, "journal: the pay is written down (%s)" % Quests.pay_text(q_c))
		var goal := Quests.target_loc(q_c)
		ok(said.find(Quests.place_name(goal)) >= 0 and said.find("SHOW ON MAP") >= 0, "journal: the place and the way to the map (%s)" % Quests.place_text(goal))
		var at := Vector2(float(G.state["world"]["x"]), float(G.state["world"]["y"]))
		jw.show_place(goal)
		var wm = gs.window
		for i in 3: await get_tree().process_frame
		ok(gs.window_name == "worldmap" and wm._sel == goal and wm._info_text().find(Quests.quest_name(q_c)) >= 0, "the map opens at the place and names the quest")
		ok(wm._mapc.size.x < 10.0 or Rect2(Vector2.ZERO, wm._mapc.size).has_point(wm._w2s(Quests.Travel.loc_pos(DB.locations[goal]))), "the place is in the picture")
		ok(not wm.travel_to(Vector2(600, 600)) and not wm.is_travelling() and not wm._btn_rest.is_visible_in_tree() and wm._btn_return.visible, "it is only to look at")
		wm.return_to_map()
		for i in 2: await get_tree().process_frame
		ok(gs.window_name == "journal" and at.distance_to(Vector2(float(G.state["world"]["x"]), float(G.state["world"]["y"]))) < 0.01 and gs.map != null, "and its button leads back to the journal, the party has not moved")
	gs.close_window()
	if q_c == "" or q_f == "" or q_f2 == "": return
	# saving and loading: job quests come back with their text
	var name_c := Quests.quest_name(q_c)
	var copy: Dictionary = JSON.parse_string(JSON.stringify(G.state))      # what a save file gives back: every number a float
	Quests.forget()
	for id in DB.quests.keys():
		if String(id).begins_with("job_") and not DB.quests[id].get("template", false): DB.quests.erase(id)
	ok(not DB.quests.has(q_c), "(job definitions dropped, as after a restart)")
	var keep_player = G.state
	G.state = copy
	Quests.update()
	ok(DB.quests.has(q_c) and Quests.quest_name(q_c) == name_c and Quests.is_active(q_c), "after loading, accepted jobs are quests again")
	var texts_ok := true
	for qid in [q_c, q_f, q_f2]:
		for sk in DB.quests[qid]["stages"]:
			var sd: Dictionary = DB.quests[qid]["stages"][sk]
			if (String(sd.get("log", "")) + String(sd.get("obj", ""))).find(".0") >= 0 or String(sd.get("log", "")).find("{") >= 0: texts_ok = false
	ok(texts_ok and Quests.objective(q_c) != "" and Quests.minutes_left(q_c) > 0 and Quests.tracked() == q_c, "their texts, deadline and tracking survive the save file")
	ok(Quests.offers("kreuzweg").size() >= 5 and Quests.hand_in_pay(q_c) == int(Quests.job_of(q_c)["pay"]), "the board and the promised pay survive too")
	G.state = keep_player
	Quests.forget()
	Quests.update()

	await gs.enter_map("rustpit", "from_world")
	gs.close_window()
	m = gs.map
	qm = m.ext.get("questmarks")
	ok(Quests.where() == "rustpit", "in Rustpit")
	var jc: Dictionary = Quests.job_of(q_c)
	var need := int(jc.get("need", 0))
	ok(need >= 4 and Quests.counters(q_c)[0]["need"] == need, "clearance: %d to put down, counted on entering" % need)
	var person = m.actor_by_id(Quests.person_id(Quests.job_of(q_f)))
	ok(person != null and String(person.c.get("name", "")) == String(Quests.job_of(q_f)["person"]), "search: the missing person waits in the place")
	var remains = m.props.get(Quests.person_id(Quests.job_of(q_f2)))
	ok(remains != null and remains["def"].has("container"), "search: the other one left remains")
	qm.refresh()
	ok(person != null and qm.mark_for_actor(person.id).get("kind", "") == "target", "search: the person carries a target marker")
	ok(DB.dialogues.has("job_missing") and person != null and String(person.c.get("dialogue", "")) == "job_missing", "search: the person has something to say")
	if person != null:
		G.ctx = {"actor": person.c}
		ok(G.job_stage() == 10, "job_stage() knows the speaker's job")
		G.run(["job_event('found')"])
		ok(G.quest(q_f) == 20, "search: talking to the person sends the player home with word")
	if remains != null:
		var inv: Array = remains["def"]["container"]["inv"]
		ok(inv.size() == 1 and String(inv[0].get("id", "")) == Quests.KEEPSAKE, "search: the keepsake lies with the remains")
		G.give(Quests.KEEPSAKE, 1, true)
		inv.clear()
		Quests.update()
		ok(G.quest(q_f2) == 30, "search: taking the keepsake sends the player home with it")
	var victims: Array = []
	for a in m.actors:
		if a != m.player and not a.dead and not Quests.roams(a.id) and not a.c.get("companion", false) and not Quests.NO_TEAM.has(String(a.c.get("team", "neutral"))): victims.append(a)
	ok(victims.size() == need, "clearance: %d people and beasts in the camp" % victims.size())
	G.set_flag("rustpit_allied")
	for i in victims.size():
		slay(m, victims[i])
		if i == 0: ok(Quests.count_of(q_c) == 1 and G.quest(q_c) == 10, "clearance: the first one is counted")
	ok(G.quest(q_c) == 20, "clearance: everybody is dead, back to the board (stage %d)" % G.quest(q_c))
	ok(G.flag("rustpit_cleared") == true and not G.flag("rustpit_allied"), "the real Rustpit, emptied: rustpit_cleared")
	ok(person != null and not person.dead, "the missing person is no part of the clearance")
	await gs.enter_map("kreuzweg", "default")
	gs.close_window()
	m = gs.map
	gs.open_window("jobs")
	win = gs.window
	coin0 = G.money()
	var pay_c := Quests.hand_in_pay(q_c); var pay_f := Quests.hand_in_pay(q_f); var pay_f2 := Quests.hand_in_pay(q_f2)
	ok(pay_f2 == int(round(int(Quests.job_of(q_f2)["pay"]) * 0.6)), "search: bad news pays less (%d of %d)" % [pay_f2, int(Quests.job_of(q_f2)["pay"])])
	ok(win.collect(q_c) and win.collect(q_f) and win.collect(q_f2), "clearance and both searches are paid at the board")
	ok(G.money() - coin0 == pay_c + pay_f + pay_f2 and not G.has_item(Quests.KEEPSAKE), "pay received: %d tokens" % (G.money() - coin0))
	ok(Quests.active_jobs().is_empty() and Quests.standing()["done"] == 6, "six jobs done, none open")
	ok(not Quests.generate("kreuzweg", kw_period + 40).is_empty(), "the board keeps posting in later periods")
	var has_rustpit := false
	for p in range(kw_period + 40, kw_period + 60):
		for j in Quests.generate("kreuzweg", p):
			if j["kind"] == "clear" and j["loc"] == "rustpit": has_rustpit = true
	ok(not has_rustpit, "a place that was wiped out is not posted for clearance again")
	gs.close_window()
	# a late delivery: the parcel is worth nothing
	var j_late := make("delivery", "kreuzweg")
	var k_late: String = Quests.pin_notice("kreuzweg", j_late)
	var q_late := Quests.accept("kreuzweg", k_late)
	ok(q_late != "" and G.has_item(Quests.PARCEL), "second delivery taken")
	G.pass_time(int(j_late["hours"]) * 60 + 5)
	ok(G.quest_failed(q_late) and G.quest(q_late) == 190 and not G.has_item(Quests.PARCEL), "late delivery: failed, parcel gone")
	ok(Quests.standing()["failed"] == 2, "a job that ran out of time counts against the player's name")
