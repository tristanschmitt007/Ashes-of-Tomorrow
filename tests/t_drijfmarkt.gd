extends "res://tests/t_wrackhafen.gd"
## Drijfmarkt, the town that ties up somewhere else every six days (tools/maps/drijfmarkt.py, scripts/systems/drift.gd, scripts/world/ext/afloat.gd),
## headless:  godot --headless --path . -- --test=t_drijfmarkt
## Parts (environment DM=kit,drift,...; several runs side by side are fine):
## kit      every dialogue is walked; who and what one needs can be reached on foot; the decks are dry and the water is not walked on
## drift    six days here, then four in the morning; the place on the world map, the board and the shore go along
## lantern  Two Hundred and One: three people are asked, the grey paint, and five ends
## weight   Fair Weight: forty grams, and three ends
## lady     Nine Years of Bait: the night on the quay, told, lied about, and the axe
## letter   One Day Late: five letters, and the one that comes back
## day      the routine of the town, and who sleeps in which bunk
const FLOAT := "drijfmarkt"
const Dr = preload("res://scripts/systems/drift.gd")
const RING := Vector2i(150, 119)

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("dm_"): continue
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
	ok(n >= 25, "the town speaks (%d dialogues)" % n)
	for q in ["dm_lantern", "dm_weight", "dm_old_lady", "dm_letter"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == FLOAT, q + " belongs to Drijfmarkt")
	ok(DB.locations[FLOAT].get("map", "") == FLOAT, "the place on the world map is the hand-made town")
	for a in DB.map(FLOAT).get("actors", []):
		var dlg := String(DB.actors.get(String(a.get("tpl", "")), {}).get("dialogue", ""))
		ok(DB.dialogues.has(dlg), "%s speaks (%s)" % [a["id"], dlg])

# ---------------------------------------------------------------- ground and people
func kit_check() -> void:
	await new_game(FLOAT)
	await clock(12.0, 2, FLOAT)
	stand(RING)
	var T = m.ext.get("tide")
	ok(T != null and T.depth(RING) == 0.0, "the streets are dry (%s)" % (str(T.depth(RING)) if T != null else "no water"))
	for a in m.actors:
		if a != m.player: reach(a.id)
	for id in ["dm_board", "dm_king", "dm_rod", "dm_brass", "dm_mast", "dm_cut", "dm_paint", "dm_jikke_table", "dm_waag_bunk", "dm_truus_locker", "dm_office_table", "dm_n118_table", "dm_teun_locker", "dm_finch_bunk"]: reach(id)
	ok(not way(RING, Vector2i(160, 90)) or T.depth(Vector2i(160, 90)) > 0.0, "nobody walks on the basin")
	ok(m.is_blocked(Vector2i(135, 90)) or T.depth(Vector2i(135, 90)) > 0.5, "the basin is deep")
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 20, "cabins whose roofs open (%d)" % (sh.count() if sh != null else 0))

# ---------------------------------------------------------------- the town moves
func drift() -> void:
	var L: Dictionary = DB.locations[FLOAT]
	ok(Dr.at(FLOAT, 12.0 * 60.0) == 0 and Dr.at(FLOAT, 6.0 * 1440.0 + 239.0) == 0, "the first six days at the mill")
	ok(Dr.at(FLOAT, 6.0 * 1440.0 + 240.0) == 1 and Dr.at(FLOAT, 12.0 * 1440.0 + 240.0) == 2 and Dr.at(FLOAT, 18.0 * 1440.0 + 240.0) == 0, "ribs, steeple, and the mill again")
	await new_game(FLOAT)
	await clock(3.0, 6, FLOAT)
	stand(Vector2i(150, 15))
	ok(G.drift_at() == 0 and G.drift_days() == 0, "an hour before (%d)" % G.drift_at())
	ok(int(L["x"]) == int(L["moorings"][0][0]), "on the world map at the first mooring")
	ok(m.props["dm_mill"]["node"].visible and not m.props["dm_steeple"]["node"].visible and m.props["dm_board_0"]["node"].visible, "the mill is there")
	G.pass_time(90)
	await wait(0.9)
	ok(G.drift_at() == 1 and int(L["x"]) == int(L["moorings"][1][0]) and int(L["y"]) == int(L["moorings"][1][1]), "half past four: somewhere else")
	ok(not m.props["dm_mill"]["node"].visible and m.props["dm_ribs"]["node"].visible and m.props["dm_board_1"]["node"].visible and not m.props["dm_board_0"]["node"].visible, "another shore, and the peg is at THE RIBS")
	use_prop("dm_board")
	ok(node() == "read", "the board is read")
	gs.close_window()
	await clock(12.0, 3, FLOAT)
	G.pass_time(1)
	ok(int(L["x"]) == int(L["moorings"][0][0]), "an older save puts it back")

# ---------------------------------------------------------------- Two Hundred and One
func ask_three() -> void:
	talk("dm_jikke")
	to(["what", "sum", "arch", "windows", "yes", "end"])
	ok(stage("dm_lantern") == 10, "two hundred and one windows")
	use_prop("dm_cut")
	gs.close_window()
	ok(stage("dm_lantern") == 20, "the gap between 116 and 118")
	talk("dm_ada")
	to(["mine", "iron", "end"])
	talk("dm_evert")
	to(["mine", "end"])
	ok(stage("dm_lantern") == 20 and G.num("dm_asked") == 2, "two have answered")
	talk("dm_evert")
	ok(not has_way("mine"), "  he tells about the wind only once")
	gs.close_window()
	talk("dm_hendrik")
	to(["mine", "end"])
	ok(stage("dm_lantern") == 30, "five souls")

func to_wietske() -> void:
	await ask_three()
	use_prop("dm_paint")
	to(["hand", "end"])
	ok(stage("dm_lantern") == 40, "GOEDE HOOP, under the grey")
	talk("dm_wietske")
	ok(node() == "found", "she has felt the hand on the wall (%s)" % node())
	to(["said", "plan", "help", "hub4", "end"])

func lantern() -> void:
	for how in ["stones", "blunt", "cake", "sold", "cut"]:
		await new_game(FLOAT, {}, {"persuasion": 120}, 50)
		await clock(12.0, 2, FLOAT)
		await to_wietske()
		match how:
			"stones":
				talk("dm_cornelis")
				if node() == "first": to(["end"]); talk("dm_cornelis")
				to(["pans", "pans2", "pans3", "end"])
				ok(G.flag("dm_stones"), "ninety-seven and a hundred and three")
				talk("dm_wietske")
				to(["waag", "end"])
				ok(stage("dm_lantern") == 50, "she will say it")
				talk("dm_jikke")
				to(["bell", "stand", "stones", "vote"])
				ok(stage("dm_lantern") == 100 and G.has_item("dm_one_blow"), "told, with the stones")
				to(["end"])
			"blunt":
				talk("dm_wietske")
				to(["waag2", "end"])
				talk("dm_jikke")
				to(["bell", "stand", "nostones", "vote2"])
				ok(stage("dm_lantern") == 105 and G.has_item("dm_lantern67"), "told, without them")
				to(["end"])
			"cake":
				talk("dm_jikke")
				to(["told", "choose", "cake", "cake2"])
				ok(stage("dm_lantern") == 110 and G.has_item("dm_lantern67"), "a very small cake")
				to(["end"])
			"sold":
				talk("dm_alida")
				if node() == "first": to(["end"]); talk("dm_alida")
				var c := coins()
				to(["know", "betray", "betray2"])
				ok(stage("dm_lantern") == 120 and coins() == c + 80, "one blow more, and eighty tokens")
				to(["end"])
			"cut":
				talk("dm_wietske")
				to(["axe", "end"])
				use_prop("dm_king")
				to(["wait", "night", "cut"])
				ok(stage("dm_lantern") == 130, "the town drifts apart")
				to(["end"])
		for i in 20: await get_tree().process_frame
		m = gs.map
		ok(G.quest_done("dm_lantern"), "  done: " + how)
		await clock(13.0, 4, FLOAT)
		var away: bool = how in ["cake", "sold"]
		ok((m.actor_by_id("dm_wietske") == null) == away, "  Wietske is %s" % ("gone" if away else "here"))
		ok(m.props.has("n118_deck") != away and m.zones.any(func(z): return z["def"]["id"] == "n118") != away, "  and so is her boat")
		if away: ok(not way(RING, Vector2i(74, 162)), "  nobody walks where it lay")
		ok(m.props.has("dm_arch_new") == (how in ["stones", "blunt"]), "  what it says on the arch")
		talk("dm_jikke")
		ok(node() == {"stones": "after", "blunt": "after", "cake": "after110", "sold": "after120", "cut": "after130"}[how], "  Jikke: " + node())
		gs.close_window()
		if how == "cut":
			talk("dm_wietske")
			to(["helped", "end"])
			ok(G.has_item("dm_one_blow"), "  she does not want the axe in the house")

# ---------------------------------------------------------------- Fair Weight
func weight() -> void:
	for how in ["tell", "lead", "sell"]:
		await new_game(FLOAT, {}, {"persuasion": 90, "engineering": 120}, 60)
		await clock(12.5, 2, FLOAT)
		talk("dm_geertje")
		to(["toomuch", "yes", "end"])
		ok(stage("dm_weight") == 10, "she is paid too much")
		use_prop("dm_brass")
		ok(node() == "look", "the brass alone says nothing")
		gs.close_window()
		talk("dm_truus")
		to(["litre", "end"])
		ok(G.has_item("dm_litre"), "glass from before the war")
		use_prop("dm_brass")
		to(["end"])
		ok(stage("dm_weight") == 20, "forty grams")
		if how == "sell":
			talk("dm_prins")
			var c := coins()
			to(["sell", "sold", "end"])
			ok(stage("dm_weight") == 120 and coins() == c + 90, "ninety tokens")
			talk("dm_sanne")
			ok(node() == "cross", "  WHAT WE OWE")
			gs.close_window()
		else:
			talk("dm_cornelis")
			if node() == "first": to(["end"]); talk("dm_cornelis")
			to(["light", "gold", "what_now", how, "end"])
			ok(stage("dm_weight") == {"tell": 100, "lead": 110}[how], "  he has polished it away: " + how)
		ok(G.quest_done("dm_weight"), "  done: " + how)

# ---------------------------------------------------------------- Nine Years of Bait
func lady() -> void:
	for how in ["truth", "lie", "axe"]:
		await new_game(FLOAT, {}, {"survival": 120, "melee": 120}, 0)
		await clock(13.0, 2, FLOAT)
		talk("dm_bartel")
		to(["what", "how", "yes", "end"])
		ok(stage("dm_old_lady") == 10, "a whole goose")
		use_prop("dm_rod")
		to(["dusk", "start"])
		ok(G.hour() >= 21, "  it is dark (%d)" % G.hour())
		if how == "lie": to(["eel", "n2", "n3", "n4b", "up", "cut", "end"])
		elif how == "truth": to(["n2", "n3", "n4", "up", "hooks", "end"])
		else:
			to(["n2", "wake", "n3b", "n4b", "up", "axe", "end"])
			ok(stage("dm_old_lady") == 120 and G.flag("dm_lady_dead") and G.has_item("dm_catfish"), "one blow")
			talk("dm_teun")
			ok("Mud" in str(DB.dialogues["dm_teun"]["nodes"]["hub"]["text"][0]["text"]), "  only mud")
			gs.close_window()
			await clock(12.0, 5, FLOAT)
			ok(m.ext["afloat"].lady() == null, "  no shadow under the streets any more")
			continue
		ok(stage("dm_old_lady") == 20, "nine hooks")
		ok(m.ext["afloat"].lady() != null, "  she swims under the streets")
		talk("dm_bartel")
		if how == "truth": to(["truth", "truth2", "end"])
		else: to(["lie", "end"])
		ok(stage("dm_old_lady") == {"truth": 100, "lie": 110}[how] and coins() == {"truth": 70, "lie": 55}[how], "  Bartel hears: " + how)
	await new_game(FLOAT, {}, {"survival": 5, "melee": 5}, 0)
	await clock(22.0, 2, FLOAT)
	G.quest_set("dm_old_lady", 10)
	use_prop("dm_rod")
	ok(node() == "start", "late enough at once")
	gs.close_window()

# ---------------------------------------------------------------- One Day Late
func letter() -> void:
	for how in ["found", "back"]:
		await new_game(FLOAT, {}, {"persuasion": 120}, 0)
		await clock(12.0, 2, FLOAT)
		talk("dm_lambert")
		to(["water", "take", "end"])
		ok(stage("dm_letter") == 10 and G.has_item("dm_let5"), "five letters")
		for id in ["dm_alida", "dm_truus", "dm_hendrik", "dm_ruud"]:
			talk(id)
			to(["letter"])
			gs.close_window()
		ok(stage("dm_letter") == 20 and not G.has_item("dm_let1") and not G.has_item("dm_let4"), "four are delivered (%d)" % stage("dm_letter"))
		var c := coins()
		if how == "found":
			await to_wietske()
			talk("dm_wietske")
			to(["letter", "letter2", "end"])
			ok(stage("dm_letter") == 30 and not G.has_item("dm_let5"), "eight years on its way")
			talk("dm_lambert")
			to(["done", "end"])
			ok(stage("dm_letter") == 100 and coins() == c + 90 and G.has_item("dm_cap"), "all five")
			talk("dm_lambert")
			to(["boards", "end"])
		else:
			talk("dm_lambert")
			to(["brandsma", "back", "end"])
			ok(stage("dm_letter") == 110 and coins() == c + 48 and not G.has_item("dm_let5"), "addressee unknown")
		ok(G.quest_done("dm_letter"), "  done: " + how)

# ---------------------------------------------------------------- the day
func their_day() -> void:
	await new_game(FLOAT)
	var folk := func(): return m.actors.filter(func(a): return String(a.id).begins_with("dm_") and not a.dead)
	var abed := func(): return folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"])
	await clock(10.8, 2, FLOAT)
	ok(folk.call().size() == 36, "the people of the town (%d)" % folk.call().size())
	ok(abed.call().size() <= 3, "ten to eleven: up, but for the night watch and Bartel (%s)" % str(abed.call().map(func(a): return a.id)))
	for a in folk.call(): ok(not m.is_blocked(a.hex) or m.occ.has(a.hex), "  %s stands on boards (%s)" % [a.id, str(a.hex)])
	await clock(20.9, 2, FLOAT)
	ok(m.ext["lit"].count() >= 20, "nine in the evening: lit windows (%d)" % m.ext["lit"].count())
	await clock(0.9, 3, FLOAT)
	ok(abed.call().size() >= 25, "one in the morning: asleep (%d), awake: %s" % [abed.call().size(), str(folk.call().filter(func(a): return not a.rest in ["lie", "sleep", "bed"]).map(func(a): return a.id))])
	var high := 0
	for a in abed.call():
		if float(a._rest_at[2]) > 0.7: high += 1
	ok(high >= 20, "  in the bunks of the boats (%d)" % high)
	ok(m.actor_by_id("dm_wietske").hex.distance_to(Vector2i(149, 74)) < 3.0, "  and somebody stands by the big knot (%s)" % str(m.actor_by_id("dm_wietske").hex))

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("DM")
	if only == "" or only.split(",").has("kit"): town_data()
	for p in [["kit", kit_check], ["drift", drift], ["lantern", lantern], ["weight", weight], ["lady", lady], ["letter", letter], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("DRIJFMARKT %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
