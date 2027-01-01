extends "res://tests/t_longroad.gd"
## The Meridian Quarter (tools/maps/meridian_quarter.py), headless:  godot --headless --path . -- --test=t_meridian
## 1. every dialogue of the quarter is walked: targets exist, conditions evaluate
## 2. Deck Zero opens; everybody one needs can be reached on foot, and the towers stop feet and eyes
## 3. the three quests through the real dialogue window, every ending
## 4. the day of the thirty-six: up at half past seven, gone by eight, lunch on the benches, the queue at five, and home
const TOWN := "meridian_quarter"

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("mn_"): continue
		n += 1
		var dl: Dictionary = DB.dialogues[d]
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for k in dl["nodes"]:
			var t = dl["nodes"][k].get("text", "")
			if t is Array:
				for v in t:
					if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
			for o in dl["nodes"][k].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
				if o.has("fail"): ok(dl["nodes"].has(o["fail"]), "%s/%s fails to %s" % [d, k, o["fail"]])
	ok(n >= 15, "the quarter speaks (%d dialogues)" % n)
	for q in ["mn_six", "mn_payday", "mn_visitor"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == TOWN, q + " belongs to the quarter")
	ok(DB.locations[TOWN].get("map", "") == TOWN, "the place on the world map is the hand-made quarter")

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func clock(h: float, day := 3) -> void:
	## The same quarter at another hour: entered afresh, everybody already where the hour puts them.
	G.state["time"] = (float(day) * 24.0 + h) * 60.0
	await go(TOWN)
	var d = m.ext.get("daily")
	if d != null: d.settle_all()
	await wait(0.4)

func office() -> Array: return m.actors.filter(func(a): return a.c.get("team", "") == "mn_office" and not a.dead)

func kit_check() -> void:
	await new_game(TOWN)
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 9, "houses with roofs that open (%d)" % (sh.count() if sh != null else 0))
	for h in [["mn_orbit", Vector2i(40, 44)], ["mn_h14", Vector2i(113, 116)]]:
		m.player.teleport(m.free_hex_near(h[1]))
		await wait(0.6)
		ok(sh.is_open(h[0]), "%s opens around one (%s)" % [h[0], str(m.player.hex)])
		m.player.teleport(Vector2i(80, 78))
		await wait(0.6)
		ok(not sh.is_open(h[0]), "  and closes again")
	for t in [Vector2i(104, 52), Vector2i(143, 50), Vector2i(183, 50)]: ok(m.is_blocked(t), "a tower is solid at %s" % str(t))
	ok(not m.los(Vector2i(104, 70), Vector2i(104, 30)), "nobody sees through Meridian House")
	m.player.teleport(Vector2i(6, 75))
	for id in ["mn_prill", "mn_dora", "mn_tick", "mn_asch", "mn_ewald", "mn_agathe", "mn_mila", "mn_commissionaire", "mn_van", "mn_typewriter", "mn_cardbox", "mn_keyboard", "mn_stampdesk", "mn_stairs", "mn_clock"]: reach(id)

# ---------------------------------------------------------------- He Said Six
func ask_agathe() -> void:
	talk("mn_agathe")
	path(["Whom are you expecting?", "When did he write this?", "And he doesn't look up.", "What would you have me do?", "I'll see what the office says."])
	ok(stage("mn_six") == 10, "Agathe has asked (%d)" % stage("mn_six"))

func said_six() -> void:
	await new_game(TOWN, {}, {}, 0)
	await clock(12.3)
	ask_agathe()
	talk("mn_ernst")
	ok(stage("mn_six") == 20, "Ernst Lindner is found")
	path(["Agathe is waiting", "[Go on.]", "[Follow the handle", "[Go on.]", "Hedwig has the potatoes", "[Go on.]", "[Let him pass.]"])
	talk("mn_asch")
	path(["Smiling?", "[Go on.]", "The one with the handle", "What kind of paper?", "[Go on.]", "Good day."])
	use_prop("mn_typewriter")
	path(["[\"Retired", "[Take the letter.]"])
	ok(G.has_item("mn_notice"), "a letter with a stamp")
	talk("mn_ernst")
	path(["[Hand him the letter", "[Watch him go.]"])
	ok(stage("mn_six") == 30 and not G.has_item("mn_notice"), "he goes the wrong way across the plaza")
	await clock(13.5)
	var e = m.actor_by_id("mn_ernst")
	ok(e != null and e.rest in ["seat", "lean", "talk"] and Vector2(e.hex).distance_to(Vector2(m.actor_by_id("mn_agathe").hex)) < 6.0, "he sits at the table (%s %s)" % [e.rest if e else "", str(e.hex) if e else ""])
	talk("mn_agathe")
	path(["[Say nothing.]", "[Shut the door"])
	ok(stage("mn_six") == 100 and G.quest_done("mn_six") and coins() == 60, "He Said Six, early (%d, %d)" % [stage("mn_six"), coins()])
	talk("mn_agathe")
	path(["May I sleep here", "[Lie down.]"])
	gs.close_window()
	await clock(17.5)
	ok(office().filter(func(a): return a.hex.y == 75).size() >= 34, "the others still queue")

func said_six_paid() -> void:
	await new_game(TOWN, {}, {"lockpicking": 100}, 0)
	await clock(14.0)
	ask_agathe()
	use_prop("mn_van")
	path(["[Pick the lock.]", "[Take the cash box.]"])
	ok(stage("mn_payday") == 20 and G.has_item("mn_wages"), "the cash box")
	use_prop("mn_van")
	path(["[Put it back inside", "[Get down and open the hatch.]", "[Pay them", "[Close the hatch.]"])
	ok(stage("mn_payday") == 110 and G.flag("mn_paid") and not G.has_item("mn_wages"), "Payday, paid (%d)" % stage("mn_payday"))
	ok(fmod(G.state["time"] / 60.0, 24.0) > 17.9, "it took an hour and ten minutes (%.2f)" % fmod(G.state["time"] / 60.0, 24.0))
	talk("mn_prill")
	path(["They're in the van"])
	gs.close_window()
	await clock(18.3)
	ok(office().filter(func(a): return seen(a)).size() <= 2, "nobody queues any more")
	talk("mn_agathe")
	path(["[Stay for a moment.]", "[Shut the door"])
	ok(stage("mn_six") == 110, "He Said Six, at six (%d)" % stage("mn_six"))
	# paid first, met her afterwards
	await new_game(TOWN, {}, {}, 0)
	G.set_flag("mn_paid")
	await clock(15.0)
	talk("mn_agathe")
	ok(node() == "paid0", "she asks a stranger in (%s)" % node())
	path(["I'll come back at six."])
	await clock(18.4)
	talk("mn_agathe")
	path(["[Stay for a moment.]"])
	ok(stage("mn_six") == 110, "and at six he is there")

func said_six_badly() -> void:
	await new_game(TOWN, {}, {}, 0)
	await clock(12.2)
	ask_agathe()
	talk("mn_agathe")
	path(["He'll be a little late", "No. I made that up.", "He'll be a little late", "He did.", "[Go.]"])
	ok(stage("mn_six") == 130 and G.quest_done("mn_six"), "a kind lie (%d)" % stage("mn_six"))
	await new_game(TOWN, {}, {}, 0)
	await clock(12.2)
	ask_agathe()
	await kill("mn_ernst")
	G.give("mn_handle", 1)
	talk("mn_agathe")
	path(["[Lay the handle", "[Go.]"])
	ok(stage("mn_six") == 120 and not G.has_item("mn_handle"), "the handle comes home (%d)" % stage("mn_six"))

# ---------------------------------------------------------------- Payday, sold
func sold() -> void:
	for more in [true, false]:
		await new_game(TOWN, {}, {"trading": 100 if more else 1}, 0)
		await clock(10.0)
		talk("mn_prill")
		path(["Holding?", "[Go on.]", "Is there work?", "Why has nobody taken it?", "And you want the silver."])
		if more: path(["Three hundred.", "[Go on.]", "[Go on.]", "Nothing."])
		else: path(["It's their money.", "Two hundred and forty.", "[Go on.]", "Nothing."])
		ok(stage("mn_payday") == 10, "taken")
		G.give("mn_van_key", 1)
		use_prop("mn_van")
		path(["[Use the brass key.]", "[Take the cash box.]"])
		talk("mn_prill")
		path(["[Put the cash box", "[Go.]"])
		ok(stage("mn_payday") == 100 and coins() == (300 if more else 240), "Payday, sold for %d" % coins())
	# into the middle of the queue
	await new_game(TOWN, {}, {}, 0)
	G.give("mn_van_key", 1)
	await clock(17.5)
	use_prop("mn_van")
	path(["[Push in and open it.]", "I'm not queuing. I'm paying.", "[Open the box.]", "[Pay them", "[Close the hatch.]"])
	ok(stage("mn_payday") == 110, "paid out of the queue (%d)" % stage("mn_payday"))

# ---------------------------------------------------------------- Visitors Will Be Called
func take_visitor(h: float, pts := {}) -> void:
	await new_game(TOWN, {}, pts, 60)
	await clock(h)
	talk("mn_tick")
	path(["[Tell him.]", "How long ago?", "What is her name?", "I'll get her out of there."])
	talk("mn_mila")
	path(["Your brother sent me.", "[Look at the slip.]", "I'll find a stamp"])
	ok(stage("mn_visitor") == 20, "Mila is found (%d)" % stage("mn_visitor"))

func freed(want: int) -> void:
	await still()
	ok(stage("mn_visitor") == want and G.quest_done("mn_visitor") and G.has_item("mn_minutes"), "Visitors Will Be Called ends at %d (%d)" % [want, stage("mn_visitor")])
	await clock(15.0)
	var a = m.actor_by_id("mn_mila")
	ok(a != null and a.hex.x < 80, "Mila is back on Deck Zero (%s)" % (str(a.hex) if a else "gone"))
	talk("mn_tick")
	ok(node() == "after", "two on one crate")

func visitor() -> void:
	await take_visitor(10.0)
	G.give("mn_stamp", 1)
	talk("mn_mila")
	path(["[Stamp her slip", "[Take the slip.]"])
	talk("mn_commissionaire")
	path(["[Show him the stamped slip.]", "[Touch your own cap.]"])
	await freed(100)
	await take_visitor(17.3)
	G.give("mn_badge", 1)
	talk("mn_commissionaire")
	path(["The young lady is staff.", "Good night."])
	await freed(105)

func visitor2() -> void:
	await take_visitor(11.0)
	talk("mn_prill")
	path(["Holding?", "[Go on.]", "The big one in front", "Fifty tokens.", "[Take the whistle.]"])
	ok(G.has_item("mn_whistle") and coins() == 10, "fifty tokens for a whistle")
	talk("mn_commissionaire")
	path(["She has been waiting", "[Go on.]", "[Whistle for a taxi.]", "[Let him wait.]"])
	await freed(110)
	talk("mn_commissionaire")
	ok(node() == "taxi", "he is still waiting for one")
	await take_visitor(21.0)
	talk("mn_commissionaire")
	path(["[Go for him.]", "[Fight.]"])
	await still()
	ok(m.combat.active, "he takes off his gloves")
	ok(not office().any(func(a): return m.combat.order.has(a)), "the others stay out of it")
	await kill("mn_commissionaire")
	await freed(120)
	await take_visitor(11.0)
	await kill("mn_mila")
	await still()
	ok(stage("mn_visitor") == 130, "Mila is dead (%d)" % stage("mn_visitor"))
	talk("mn_tick")
	ok(node() == "dead", "Tick has seen it")

func cards() -> void:
	await new_game(TOWN, {}, {}, 0)
	await clock(10.0)
	G.give("mn_cards", 1)
	talk("mn_asch")
	path(["[Give her the card index.]", "[Leave her to it.]"])
	ok(G.flag("mn_cards_given") and coins() == 80, "names")
	# a pocket in the lunch hour
	await new_game(TOWN, {}, {"pickpocket": 110}, 0)
	await clock(12.3)
	talk("mn_h3")
	path(["[See what's in the breast pocket.]", "[Take it.]", "[Go.]"])
	ok(G.has_item("mn_badge"), "a staff badge")

# ---------------------------------------------------------------- the day
func seen(a) -> bool: return a.visible and not bool(a.c.get("inside", false))

func their_day() -> void:
	await new_game(TOWN)
	await clock(10.0)
	ok(office().filter(func(a): return seen(a)).is_empty(), "ten o'clock: all thirty-six are in the offices (%d outside)" % office().filter(func(a): return seen(a)).size())
	ok(office().size() == 36, "thirty-six of them (%d)" % office().size())
	await clock(12.4)
	var sit := office().filter(func(a): return seen(a) and a.rest in ["seat", "lean", "talk"])
	ok(sit.size() >= 34, "lunch: %d on the benches" % sit.size())
	await clock(17.6)
	var q := office().filter(func(a): return seen(a) and a.hex.y == 75)
	ok(q.size() >= 34, "the queue: %d" % q.size())
	var xs := {}
	for a in q: xs[a.hex.x] = true
	ok(xs.size() == q.size(), "  one pace apart")
	await clock(23.0)
	ok(office().filter(func(a): return seen(a)).is_empty(), "at night they are all downstairs")
	# watched: into the towers at eight, out of them at twelve
	await clock(7.9)
	ok(office().filter(func(a): return seen(a)).size() >= 24, "ten to eight: on the plaza (%d)" % office().filter(func(a): return seen(a)).size())

func _ready() -> void:
	await get_tree().process_frame
	town_data()
	var only := OS.get_environment("MERIDIAN")
	for p in [["kit", kit_check], ["six", said_six], ["six2", said_six_paid], ["six3", said_six_badly], ["sold", sold], ["visitor", visitor], ["visitor2", visitor2], ["cards", cards], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("MERIDIAN %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
