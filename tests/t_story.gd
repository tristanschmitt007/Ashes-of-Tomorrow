extends Node
## Story data and ending screen test.   godot --headless --path . -- --test=t_story
## Screenshot variant (xvfb):           godot --path . -- --test=t_story --shot=/tmp/a26/ending --ending=restoration --step=3
var main
var fails := 0

const MAJOR := ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]
const ENDINGS := ["restoration", "dictatorship", "mutant_dawn", "scientific_rule", "free_settlements", "green_return", "empire", "collapse", "echo"]
const SEALS := ["census", "record", "passage"]
const LORE_CATS := ["history", "factions", "places", "creatures", "technology", "people", "rumours"]

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)

func fresh() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})

func expr_ok(text: String) -> bool:
	## Parses and executes like G.eval, but reports failure instead of hiding it.
	var e := Expression.new()
	if e.parse(text) != OK:
		print("  parse error: ", e.get_error_text(), " in: ", text)
		return false
	e.execute([], G, false)
	if e.has_execute_failed():
		print("  execute error: ", e.get_error_text(), " in: ", text)
		return false
	return true

func _ready() -> void:
	await get_tree().process_frame
	if _arg("shot") != "":
		await _shot()
		get_tree().quit()
		return
	_test_json()
	_test_factions()
	_test_lore_and_books()
	_test_seals()
	_test_ending_conditions()
	await _test_ending_screen()
	if fails == 0: print("STORY OK")
	else: print("STORY FAILED: ", fails)
	get_tree().quit()

# ---------------------------------------------------------------- 1. files
func _test_json() -> void:
	for p in ["res://data/factions.json", "res://data/quests/story.json", "res://data/lore/world.json", "res://data/items/books.json", "res://data/endings.json"]:
		var d = DB.read_json(p)
		ok(d is Dictionary and not (d as Dictionary).is_empty(), "loads as a non-empty dictionary: " + p)
	print("json: 5 files load")

func _test_factions() -> void:
	var minor := 0
	for f in MAJOR:
		var d: Dictionary = DB.factions.get(f, {})
		for k in ["name", "desc", "hq", "leader", "mut_attitude", "ranks", "colors", "allies", "enemies"]:
			ok(d.has(k), "faction %s has %s" % [f, k])
		ok(int(d.get("mut_attitude", 9)) >= -2 and int(d.get("mut_attitude", 9)) <= 2, "faction %s mut_attitude in range" % f)
		var last := -1000
		for r in d.get("ranks", []):
			ok(int(r[0]) > last, "faction %s ranks ascend" % f)
			last = int(r[0])
		for o in d.get("allies", []) + d.get("enemies", []):
			ok(MAJOR.has(o), "faction %s relation %s is a major faction" % [f, o])
	for f in DB.factions:
		if DB.factions[f].get("minor", false): minor += 1
	ok(minor >= 6 and minor <= 8, "6 to 8 minor factions (found %d)" % minor)
	print("factions: 6 major, %d minor" % minor)

func _test_lore_and_books() -> void:
	var lore: Dictionary = DB.read_json("res://data/lore/world.json", {})
	ok(lore.size() >= 45, "at least 45 lore entries (found %d)" % lore.size())
	for id in lore:
		var e: Dictionary = lore[id]
		ok(String(e.get("title", "")) != "" and String(e.get("text", "")) != "", "lore %s has title and text" % id)
		ok(LORE_CATS.has(e.get("cat", "")), "lore %s has a known cat" % id)
		ok(DB.lore.has(id), "lore %s is in DB.lore" % id)
	var books: Dictionary = DB.read_json("res://data/items/books.json", {})
	var n := 0
	var used := {}
	var trains := 0
	fresh()
	var rx := RegEx.new()
	rx.compile("lore\\('([^']+)'\\)")
	for id in books:
		var b: Dictionary = books[id]
		ok(DB.items.has(id), "item %s is in DB.items" % id)
		if b.get("type", "") != "book": continue
		n += 1
		ok(["book", "document", "holotape", "certificate"].has(b.get("icon", "")), "book %s has a paper icon" % id)
		ok(DB.tex("ui/icons/%s.png" % b.get("icon", "")) != null, "book %s icon exists" % id)
		ok(String(b.get("text", "")) != "", "book %s is readable" % id)
		var has_lore := false
		for ef in b.get("read_do", []):
			ok(expr_ok(ef), "book %s effect runs: %s" % [id, ef])
			if String(ef).begins_with("train("): trains += 1
			for m in rx.search_all(ef):
				has_lore = true
				used[m.get_string(1)] = true
				ok(DB.lore.has(m.get_string(1)), "book %s unlocks an existing lore id: %s" % [id, m.get_string(1)])
		ok(has_lore, "book %s unlocks lore" % id)
	ok(n >= 15, "at least 15 readable books (found %d)" % n)
	ok(trains >= 3, "some books train a skill (found %d)" % trains)
	for s in SEALS: ok(DB.items.has("seal_" + s), "seal item seal_%s exists" % s)
	# reading through the real item path unlocks the entry once
	fresh()
	G.give("sb_staff_handbook", 1, true)
	var before: int = G.skill("science")
	G.use_item(G.player, G.player["inv"][G.player["inv"].size() - 1])
	ok(G.state["lore"].has("lw_registration"), "reading the handbook unlocks lw_registration")
	ok(G.skill("science") > before, "reading the handbook trains science")
	print("lore: %d entries; books: %d readable, %d lore ids referenced, %d train a skill" % [lore.size(), n, used.size(), trains])

# ---------------------------------------------------------------- 2. seals in any order
func _hand_over(seal: String) -> void:
	G.run(["give('seal_%s')" % seal, "quest_set('seal_%s', 100)" % seal])

func _test_seals() -> void:
	for q in ["main_seals", "seal_census", "seal_record", "seal_passage", "main_second_door"]:
		ok(DB.quests.has(q), "quest %s exists" % q)
		for st in DB.quests.get(q, {}).get("stages", {}):
			ok(String(DB.quests[q]["stages"][st].get("log", "")) != "", "quest %s stage %s has a log" % [q, st])
	var orders := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]
	for o in orders:
		var label := "%s-%s-%s" % [SEALS[o[0]], SEALS[o[1]], SEALS[o[2]]]
		fresh()
		G.run(["quest_set('main_seals', 10)"])
		ok(G.quest("main_seals") == 10, label + ": stage 10 after the dungeon")
		for s in SEALS: ok(G.quest("seal_" + s) == 10, label + ": lead seal_%s opened by stage 10" % s)
		_hand_over(SEALS[o[0]])
		ok(G.quest("main_seals") == 20, label + ": stage 20 after the first seal, is %d" % G.quest("main_seals"))
		_hand_over(SEALS[o[0]])      # a second route for the same seal must not count twice
		ok(G.quest("main_seals") == 20 and int(G.num("seals")) == 1, label + ": same seal twice counts once")
		_hand_over(SEALS[o[1]])
		ok(G.quest("main_seals") == 30, label + ": stage 30 after the second seal, is %d" % G.quest("main_seals"))
		ok(not G.eval("has_item('seal_census') and has_item('seal_record') and has_item('seal_passage')"), label + ": door condition false with two seals")
		_hand_over(SEALS[o[2]])
		ok(G.quest("main_seals") == 50, label + ": stage 50 (return to the First Door) after the third seal, is %d" % G.quest("main_seals"))
		ok(int(G.num("seals")) == 3, label + ": counter is 3")
		for s in SEALS: ok(G.quest_done("seal_" + s), label + ": lead seal_%s closed" % s)
		ok(G.eval("has_item('seal_census') and has_item('seal_record') and has_item('seal_passage')") == true, label + ": door condition true")
		ok(not G.quest_done("main_seals"), label + ": not done before the door")
		G.run(["quest_set('main_seals', 100)"])
		ok(G.quest_done("main_seals"), label + ": done at the First Door")
		ok(G.quest("main_second_door") == 10, label + ": main_second_door started")
		ok(G.state["quests"]["main_seals"]["log"].size() == 6, label + ": six log entries, is %d" % G.state["quests"]["main_seals"]["log"].size())
	# seals won before the player has seen the First Door
	fresh()
	_hand_over("passage")
	_hand_over("census")
	ok(G.quest("main_seals") == 0, "early seals do not start main_seals")
	G.run(["quest_set('main_seals', 10)"])
	ok(G.quest("main_seals") == 30, "main_seals catches up to stage 30 when stage 10 is set, is %d" % G.quest("main_seals"))
	ok(G.quest("seal_record") == 10 and G.quest_done("seal_census"), "catch-up leaves leads correct")
	_hand_over("record")
	ok(G.quest("main_seals") == 50, "third seal after catch-up gives stage 50")
	print("seals: 6 orders and the early-seal case pass")

# ---------------------------------------------------------------- 3. ending conditions
func _test_ending_conditions() -> void:
	fresh()
	var n := 0
	for id in ENDINGS:
		var d: Dictionary = DB.endings.get(id, {})
		ok(String(d.get("title", "")) != "", "ending %s has a title" % id)
		ok(d.get("slides", []).size() >= 3, "ending %s has narration slides" % id)
	var groups: Array = DB.endings.get("_epilogues", {}).get("groups", [])
	ok(groups.size() >= 12, "epilogue groups exist (found %d)" % groups.size())
	for g in groups:
		for s in g.get("slides", []):
			for e in s.get("ending", []): ok(ENDINGS.has(e), "epilogue %s names a real ending: %s" % [g.get("id", "?"), e])
			if s.has("if"):
				n += 1
				ok(expr_ok(s["if"]), "condition evaluates on a fresh state: %s" % s["if"])
				ok(G.eval(s["if"]) is bool, "condition is boolean: %s" % s["if"])
	print("endings: %d conditions evaluate on a fresh state" % n)

# ---------------------------------------------------------------- 4. ending screen
func _step_through(id: String) -> int:
	main.show_ending(id)
	await get_tree().process_frame
	var scr = main.screen
	ok(scr != null and scr.has_method("advance"), "%s: ending screen created" % id)
	if scr == null or not scr.has_method("advance"): return 0
	var total: int = scr.slide_count()
	var guard := 0
	while not scr.finished and guard < 400:
		scr.advance()
		guard += 1
		if guard % 7 == 0: await get_tree().process_frame
	ok(scr.finished, "%s: reached the statistics page" % id)
	ok(scr.index == total - 1, "%s: every slide was shown (%d of %d)" % [id, scr.index + 1, total])
	ok(scr.menu_button != null, "%s: main menu button exists" % id)
	return total

func _test_ending_screen() -> void:
	var counts: Array = []
	for id in ENDINGS:
		fresh()
		var n: int = await _step_through(id)
		ok(n >= 12, "%s: has title, narration, epilogues and statistics (%d slides)" % [id, n])
		counts.append("%s %d" % [id, n])
	print("ending screen, fresh state: ", ", ".join(counts))
	# a played-through state: every flag set, companions recruited, quests done
	fresh()
	for f in ["eisenheim_woken", "kreuzweg_annexed", "rustpit_allied", "bonefield_peace", "lower_ward_freed", "lohe_exposed", "archive_has_copy", "choir_filed", "walker_home", "met_surveyor", "commander_relieved"]:
		G.set_flag(f)
	for c in ["mara", "elias", "pip", "oren", "brass", "ada"]:
		G.state["quests"]["comp_" + c] = {"stage": 100, "log": [], "done": true, "failed": false}
	G.state["karma"] = 80
	G.state["rep"]["scrap_kings"] = 60
	var rich: int = await _step_through("restoration")
	ok(rich >= 24, "played-through state shows more epilogues (%d slides)" % rich)
	# the opposite: everything lost
	fresh()
	for f in ["eisenheim_lost", "kreuzweg_burned", "rustpit_cleared", "bonefield_cleared", "mutants_purged", "walker_dispersed", "mara_voss_dead", "elias_reed_betrayed", "pip_betrayed", "oren_left", "brass_dead", "ada_flint_betrayed"]:
		G.set_flag(f)
	for f in MAJOR: G.set_flag("destroyed_" + f)
	G.state["karma"] = -90
	var dark: int = await _step_through("collapse")
	ok(dark >= 20, "ruined state shows its epilogues (%d slides)" % dark)
	# unknown id must not crash and must say so
	fresh()
	var unk: int = await _step_through("no_such_ending")
	ok(unk == 3, "unknown ending shows an honest placeholder (%d slides)" % unk)
	# skip() jumps to the statistics, the button returns to the menu
	fresh()
	main.show_ending("echo")
	await get_tree().process_frame
	main.screen.skip()
	ok(main.screen.finished and main.screen.menu_button != null, "skip() reaches the statistics page")
	main.screen.menu_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var sc = main.screen.get_script()
	ok(sc != null and String(sc.resource_path).ends_with("main_menu.gd"), "MAIN MENU button returns to the main menu")
	print("ending screen: rich %d, ruined %d, unknown %d slides; skip and menu button work" % [rich, dark, unk])

# ---------------------------------------------------------------- screenshot variant
func _shot() -> void:
	fresh()
	for f in _arg("flags", "").split(",", false): G.set_flag(f)
	main.show_ending(_arg("ending", "restoration"))
	await get_tree().process_frame
	var scr = main.screen
	var step := int(_arg("step", "0"))
	if step < 0:
		scr.skip()
	else:
		while scr.index < step and not scr.finished:
			scr.advance()
	await get_tree().create_timer(2.4).timeout
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("shot") + ".png")
	print("SHOT ", _arg("shot"), ".png ", img.get_size(), " slide ", scr.index, " of ", scr.slide_count())
