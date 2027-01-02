extends "res://tests/t_zoo.gd"
## A home of one's own (scripts/systems/homes.gd, scripts/world/ext/home.gd, data/homes.json, docs section 49), headless:
##   godot --headless --path . -- --test=t_home
## Parts (environment HOME_T=words,tax,...; several runs side by side are fine):
## words  every conversation is walked, costs and builds name things that exist, both places are on the world map
## tax    the four ways to get rid of the Rail Tax, and the one with the old woman
## build  everything in the house book is built, stands there afterwards, and gives what it promises
## people a companion moves in, has a day and a bed, and moves out again
## raid   they come while the player is at home: talk, pay, frighten, fight; and they come when nobody is there
## bell   Seventeen Past Three, both ends, and the second home
## saved  all of it survives a save
const HomesT := preload("res://scripts/systems/homes.gd")
const YARD := "stellwerk_nord"

func words() -> void:
	var n := 0
	for d in DB.dialogues:
		if not (String(d).begins_with("hm_") or String(d).begins_with("br_")): continue
		n += 1
		var dl: Dictionary = DB.dialogues[d]
		var seen := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			seen[s["to"]] = true
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for k in dl["nodes"]:
			for o in dl["nodes"][k].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				for key in ["to", "fail"]:
					if not o.has(key): continue
					seen[o[key]] = true
					ok(o[key] == "end" or dl["nodes"].has(o[key]), "%s/%s leads to %s" % [d, k, o[key]])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	ok(n >= 12, "the signal box and the shelter speak (%d dialogues)" % n)
	for id in HomesT.ids():
		var h: Dictionary = HomesT.def(id)
		ok(String(DB.locations.get(h["loc"], {}).get("map", "")) != "", "%s is on the world map" % h["loc"])
		for mp in h["maps"]: ok(not DB.map(mp).is_empty(), "map " + mp)
		for b in h["builds"]:
			ok((h["order"] as Array).has(b), "%s/%s stands in the book" % [id, b])
			for e in h["builds"][b].get("cost", []): ok(DB.items.has(e[0]), "%s/%s costs %s" % [id, b, e[0]])
			for q in h["builds"][b].get("needs", []): ok(h["builds"].has(q), "%s needs %s" % [b, q])
		for e in h.get("crop", []): ok(DB.items.has(e[0]), "crop " + e[0])
	for k in HomesT.data()["raids"]["kinds"]: ok(DB.actors.has(k[0]), "raider " + k[0])

func begin(own := true) -> void:
	await new_game(YARD, {}, {}, 500)
	m = gs.map
	if own:
		G.set_flag("hm_ott_done"); G.set_flag("hm_offered"); G.set_flag("hm_met_minna")
		G.home_own("sbn", "given")
		HomesT.state("sbn")["next"] = int(G.state["time"]) + 90000000
		await to_map(YARD, "book")

func to_map(id: String, spawn := "default") -> void:
	gs.close_window()
	await gs.enter_map(id, spawn)
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map

func gone(names: Array, sec := 14.0) -> bool:
	gs.close_window()
	var t := 0.0
	while t < sec:
		await wait(0.5)
		t += 0.5
		if names.all(func(x): return m.actor_by_id(x) == null): return true
	return false

func tax() -> void:
	for how in ["pay", "station", "fight", "evict"]:
		await begin(false)
		print("-- the Rail Tax: ", how)
		for i in 4: ok(m.actor_by_id(["hm_ott", "hm_tax_1", "hm_tax_2", "hm_tax_3"][i]) != null, "tax man %d is there" % i)
		ok(not G.home(), "the house is not the player's yet")
		use_prop("hm_van"); gs.close_window()
		match how:
			"pay":
				talk("hm_ott"); path(["What does she owe?", "Here. And you put a hole", "[Watch them go.]"])
				ok(coins() == 380, "a hundred and twenty tokens (%d left)" % coins())
			"station":
				G.player["attrs"]["INT"] = 9
				talk("hm_ott"); path(["Forty-one stations", "[Let them go.]"])
			"fight":
				G.set_hostile("hm_tax"); G.start_combat("hm_tax")
				await wait(0.5)
				for x in ["hm_ott", "hm_tax_1", "hm_tax_2", "hm_tax_3"]: m.combat.kill(m.actor_by_id(x), m.player)
				await wait(2.0)
			"evict":
				talk("hm_ott"); path(["I only came to look."]); talk("hm_ott"); path(["What if somebody else", "I'll talk to her.", "[Go to the van.]"])
				talk("hm_minna"); ok(node() == "evict", "she knows at once (%s)" % node())
				var k := int(G.state["karma"])
				path(["It's better if you go", "[Say nothing.]"])
				ok(int(G.state["karma"]) <= k - 12, "that costs karma")
				ok(await gone(["hm_minna"]), "Minna has left")
				talk("hm_ott"); path(["She's gone.", "[Go inside.]"])
				ok(G.home() and stage("hm_roof") == 110, "the house is the player's, and that is how (%d)" % stage("hm_roof"))
				ok(not HomesT.someone_watching("sbn"), "and nobody watches the road any more")
		if how != "fight": ok(await gone(["hm_ott", "hm_tax_1", "hm_tax_2", "hm_tax_3"]), "they have gone")
		ok(bool(G.flag("hm_ott_done")), "they are done with")
		if how != "evict":
			ok(stage("hm_roof") == 20, "the quest goes on (%d)" % stage("hm_roof"))
			talk("hm_minna"); path(["Then put me down as the tenth.", "[Take the key.]"])
			ok(G.home() and stage("hm_roof") == 100, "a key as long as a hand (%d)" % stage("hm_roof"))

func stock(id: String) -> void:
	for b in HomesT.def(id)["builds"]:
		for e in HomesT.def(id)["builds"][b]["cost"]: HomesT.put(id, e[0], int(e[1]))

func build_part() -> void:
	await begin()
	await get_tree().process_frame
	var order: Array = HomesT.def("sbn")["order"]
	G.home_book()
	ok(gs.window_name == "home", "the house book opens")
	ok(not gs.window.build(), "nothing is built out of nothing")
	stock("sbn")
	var before := HomesT.defence("sbn")
	for b in order:
		gs.close_window()
		G.home_book()
		gs.window.select(b)
		ok(HomesT.problems("sbn", b).is_empty(), "%s can be built (%s)" % [b, str(HomesT.problems("sbn", b))])
		var t := int(G.state["time"])
		ok(gs.window.build(), b + " is built")
		for i in 30: await get_tree().process_frame
		m = gs.map
		ok(HomesT.has("sbn", b) and m.id == YARD, b + " stands")
		if float(HomesT.def("sbn")["builds"][b]["h"]) > 0: ok(int(G.state["time"]) > t + 60, b + " takes time")
	for p in [["hm_bench", true], ["hm_stove", true], ["hm_water", true], ["hm_power", true], ["hm_watch", true], ["hm_garden", true], ["hm_bunk_1", true]]: ok(m.props.has(p[0]), "%s is there to be seen" % p[0])
	ok(m.actor_by_id("hm_guard_1") != null and m.actor_by_id("hm_guard_2") != null, "two guards")
	ok(HomesT.defence("sbn") >= before + 14, "defence %d, and it was %d" % [HomesT.defence("sbn"), before])
	# the yard can still be walked: from the road through the gate to the door, to the van and to the water
	for to_ in [Vector2i(31, 25), Vector2i(38, 37), Vector2i(21, 27), Vector2i(36, 18), Vector2i(26, 18)]:
		ok(way(Vector2i(31, 50), to_), "one gets from the road to %s" % str(to_))
	# what it gives
	var w := G.count_item(G.player, "water_clean")
	G.home_water(); G.home_water()
	ok(G.count_item(G.player, "water_clean") == w + 4, "four bottles, once a day")
	var k := G.count_item(G.player, "kraut")
	G.home_garden(); ok(G.count_item(G.player, "kraut") == k, "nothing is ripe yet")
	G.state["time"] = int(G.state["time"]) + 2881
	G.home_garden(); ok(G.count_item(G.player, "kraut") > k, "and now it is")
	# wages
	HomesT.state("sbn")["wage_day"] = G.day()
	HomesT.take("sbn", "coin", HomesT.in_store("sbn", "coin")); HomesT.put("sbn", "coin", 24)
	G.pass_time(1440); ok(HomesT.in_store("sbn", "coin") == 0 and HomesT.has("sbn", "guard2"), "two wages out of the lockers")
	G.pass_time(1440); ok(not (HomesT.has("sbn", "guard1") and HomesT.has("sbn", "guard2")), "no wages, no guard")
	# lockers and bench
	G.home_store(); ok(gs.window_name == "loot", "the lockers open"); gs.close_window()
	G.home_craft(); ok(gs.window_name == "crafting", "the bench works"); gs.close_window()
	G.set_flag("dead_kw_foreman"); await to_map("stellwerk_up", "from_below")
	ok(m.props.values().any(func(p): return String(p["def"].get("prop", "")) == "hm_tr_foreman_y"), "the hook hangs on the board")
	ok(m.props.has("hm_bed"), "one's own bed stands upstairs")

func people() -> void:
	await begin()
	stock("sbn")
	for b in ["bunk1", "bunk2"]: HomesT.build("sbn", b)
	G.add_companion("mara_voss")
	await wait(0.3)
	var who := String(G.state["companions"][0]["id"]) if not G.state["companions"].is_empty() else ""
	if not ok(who != "", "somebody came along"): return
	gs.open_window("companions", who)
	await get_tree().process_frame
	ok(gs.window.lodge("sbn"), "%s moves in" % who)
	gs.close_window()
	ok(HomesT.bed_of(who) == ["sbn", "bunk1"], "a bed of their own")
	await to_map(YARD, "book")
	var a = m.actor_by_id(who)
	ok(a != null, "%s is at home" % who)
	ok(HomesT.defence("sbn") > int(HomesT.def("sbn")["base"]), "two hands more")
	var day = m.ext["daily"]
	await wait(1.0)
	ok(a != null and not day.plan_of(a).is_empty(), "%s has a day" % who)
	gs.open_window("home"); gs.window.tab("people"); gs.window.send_off(who); gs.close_window()
	ok(HomesT.bed_of(who).is_empty() and String(G.state["roster"][who]["map"]) != YARD, "and moves out again")

func come(party: Array) -> void:
	var s: Dictionary = HomesT.state("sbn")
	s["raid"] = {"at": int(G.state["time"]) + 1, "who": "the Nine Hooks", "party": party, "told": true}
	gs.close_window()
	G.pass_time(2)

func raid() -> void:
	for how in ["pay", "scare", "fight"]:
		await begin()
		print("-- a raid: ", how)
		G.player["skill_pts"]["intimidation"] = 200
		m.player.teleport(Vector2i(31, 41))
		await come(["raider_scav", "raider_gunner", "raider_scav"])
		ok(G.home_alarm(), "the arm is up")
		var t := 0.0
		while t < 40.0 and gs.window_name != "dialogue":
			await wait(0.5); t += 0.5
		ok(m.ext["home"].raiders().size() == 3, "three of them on the road (%d)" % m.ext["home"].raiders().size())
		if not ok(gs.window_name == "dialogue" and node() == "a", "they open their mouths first (%s, after %.0f s)" % [gs.window_name, t]): continue
		ok(not m.in_combat, "and nobody has shot yet")
		match how:
			"pay":
				var c := coins()
				var p := G.home_price()
				path(["How much to turn that cart round?", "Take it and go."])
				await wait(1.0)
				ok(coins() == c - p and p >= 45, "%d tokens" % p)
				ok(int(HomesT.state("sbn")["lost"]) == 1 and HomesT.state("sbn")["raid"].is_empty(), "they are satisfied")
			"scare":
				path(["Count the windows.", "[Watch until they are gone.]"])
				await wait(1.0)
				ok(int(HomesT.state("sbn")["won"]) == 1, "they have thought better of it")
			"fight":
				var mate := HomesT.residents("sbn").size()
				path(["Get off my land."])
				await wait(1.0)
				ok(m.in_combat, "it comes to blows")
				ok(m.combat.order.size() >= 4, "%d in the fight, %d live here" % [m.combat.order.size(), mate])
				for a in m.ext["home"].raiders(): m.combat.kill(a, m.player)
				var q := 0.0
				while m.in_combat and q < 15.0: m.combat.try_end(); await wait(0.5); q += 0.5
				await wait(1.0)
				print("    after %.1f s: fight %s, won %s, raid %s" % [q, m.in_combat, HomesT.state("sbn")["won"], str(HomesT.state("sbn")["raid"])])
				ok(not m.in_combat and int(HomesT.state("sbn")["won"]) == 1 and HomesT.state("sbn")["raid"].is_empty(), "it is quiet again")
				ok(not G.state["hostile"].has("hm_raid"), "and the next ones may talk again")
		if how != "fight":
			await wait(10.0)
			ok(m.ext["home"].raiders().is_empty(), "the road is empty")
	# nobody at home
	await begin()
	print("-- a raid while nobody is there")
	stock("sbn"); HomesT.put("sbn", "coin", 200)
	for b in ["bunk1", "bed", "bench"]: HomesT.build("sbn", b)
	await to_map("kreuzweg")
	var won := 0
	for i in 30:
		await come(["raider_bruiser", "raider_gunner", "raider_gunner"] if i % 2 == 0 else ["raider_scav"])
		if HomesT.state("sbn")["raid"].is_empty(): won += 1
	ok(won == 30, "all thirty are over without the player")
	ok(int(HomesT.state("sbn")["lost"]) > 5 and int(HomesT.state("sbn")["won"]) >= 1, "%d won, %d lost with nothing but walls" % [HomesT.state("sbn")["won"], HomesT.state("sbn")["lost"]])
	ok(not HomesT.state("sbn")["broken"].is_empty(), "and something is in pieces")
	var b0 := String(HomesT.state("sbn")["broken"].keys()[0])
	ok(HomesT.cost("sbn", b0)[0][1] < int(HomesT.def("sbn")["builds"][b0]["cost"][0][1]), "mending is cheaper than building")
	# a raid is announced, and comes, by itself
	HomesT.state("sbn")["next"] = int(G.state["time"]) + 2000
	G.pass_time(900); ok(HomesT.alarm("sbn"), "Minna pulls the arm in time")
	G.pass_time(1300); ok(HomesT.state("sbn")["raid"].is_empty(), "and then they come")

func bell() -> void:
	await begin()
	talk("hm_minna"); path(["What about the bell", "I'll listen to it.", "[Go on.]"])
	ok(stage("hm_317") == 10, "the bell (%d)" % stage("hm_317"))
	await to_map("stellwerk_up", "from_below")
	use_prop("hm_levers"); path(["[Wait for seventeen", "[Stay awake.]"])
	ok(G.hour() == 3 and G.minute() == 17, "seventeen minutes past three (%d:%02d)" % [G.hour(), G.minute()])
	path(["[Keep your hand away"]); ok(stage("hm_317") == 20, "it has rung")
	await to_map(YARD)
	talk("hm_minna"); path(["I've heard it.", "I'll go and see"])
	ok(bool(G.state["world"]["known"].get("brenner_shelter", false)), "the spoil heap is on the map")
	for how in ["answer", "stop"]:
		await to_map("brenner_shelter", "from_world")
		ok(way(Vector2i(23, 34), Vector2i(23, 16)), "one gets to the lid")
		await to_map("brenner_in", "from_up")
		for p in ["br_clock", "br_table", "br_kids", "br_bed", "br_book", "br_store", "br_tank", "br_calend", "br_crate"]: ok(reach(p), p + " can be reached")
		if how == "answer":
			use_prop("br_kids"); path(["[Turn to the last bear.]", "[Close the book.]"])
			use_prop("br_clock"); path(["[Read the letter.]", "[Put it back", "[Let it run.]"])
			ok(stage("hm_317") == 30, "now one knows (%d)" % stage("hm_317"))
			var snap = G.state.duplicate(true)
			await to_map("stellwerk_up", "from_below")
			use_prop("hm_levers"); path(["[Ring the fifth line", "3:17. All well."])
			await to_map(YARD); talk("hm_minna"); path(["Yes. Seven", "[Sit with her"])
			ok(stage("hm_317") == 100, "answered (%d)" % stage("hm_317"))
			await to_map("brenner_in", "from_up")
			use_prop("br_book"); path(["[Write your name", "[Blot it.]"])
			ok(G.home() and HomesT.here() == "brs", "the shelter is a second home")
			stock("brs")
			for b in HomesT.def("brs")["order"]: ok(HomesT.build("brs", b), "%s is built (%s)" % [b, str(HomesT.problems("brs", b))])
			await to_map("brenner_in", "book")
			for p in ["br_grow", "br_mine", "br_bunk_1", "br_bunk_2"]: ok(m.props.has(p) and reach(p), p)
			G.pass_time(1440 * 30); ok(HomesT.state("brs")["raid"].is_empty(), "nobody comes to a place nobody knows of")
			G.state = snap
		else:
			use_prop("br_clock"); path(["[Stop the pendulum.]", "[Take your hand away.]"])
			ok(bool(G.flag("hm_clock_off")), "it is quiet")
			await to_map(YARD); talk("hm_minna"); path(["No. I stopped the clock.", "[Go.]"])
			ok(stage("hm_317") == 110, "stopped (%d)" % stage("hm_317"))

func saved_part() -> void:
	await begin()
	stock("sbn"); HomesT.build("sbn", "bed"); HomesT.build("sbn", "fence"); HomesT.put("sbn", "coin", 77)
	m.player.teleport(Vector2i(31, 41))
	await come(["raider_scav", "raider_scav"])
	await wait(3.0)
	ok(m.ext["home"].raiders().size() == 2, "two on the road")
	gs.close_window()
	G.save_game("t_home")
	G.state["homes"] = {}
	ok(G.load_game("t_home"), "it loads")
	await gs.enter_map(G.state["map"], "")
	for i in 5: await get_tree().process_frame
	m = gs.map
	ok(G.home() and HomesT.has("sbn", "fence") and HomesT.in_store("sbn", "coin") >= 77, "the house, the fence and the tokens are there")
	ok(m.ext["home"].raiders().size() == 2, "and so are the two on the road (%d)" % m.ext["home"].raiders().size())
	var t := 0.0
	while t < 30.0 and gs.window_name != "dialogue": await wait(0.5); t += 0.5
	ok(gs.window_name == "dialogue", "who still have something to say")
	gs.close_window()
	G.delete_save("t_home") if G.has_method("delete_save") else null

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("HOME_T")
	for p in [["words", words], ["tax", tax], ["build", build_part], ["people", people], ["raid", raid], ["bell", bell], ["saved", saved_part]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("HOME %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
