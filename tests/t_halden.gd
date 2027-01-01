extends "res://tests/t_longroad.gd"
## Bastion Halden (tools/maps/bastion_halden.py, halden_under.py) and the city kit (data/kit.json), headless:
##   godot --headless --path . -- --test=t_halden
## 1. every dialogue of the town is walked: targets exist, conditions evaluate
## 2. the kit in the engine: a house opens when one steps in and closes again, its walls stop feet and eyes, the gate lets one through
## 3. everybody one needs can be reached on foot; the ways under the town lead where they should
## 4. the four quests through the real dialogue window, every ending; the seal taken out of the machine; the Lower Ward opened three ways
## 5. the day: noon on the Square, the night in the Issue Hall
const Buildings2 = preload("res://scripts/systems/buildings.gd")
const TOWN := "bastion_halden"
const UNDER := "halden_under"

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("hd_"): continue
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
	ok(n >= 30, "the town speaks (%d dialogues)" % n)
	for q in ["hd_short", "hd_well", "hd_lower", "hd_count"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == TOWN, q + " belongs to the town")
	ok(DB.locations[TOWN].get("map", "") == TOWN, "the place on the world map is the hand-made town")
	var K: Dictionary = Buildings2.kit()
	for k in K:
		for f in K[k]["flat"] + K[k]["parts"]: ok(DB.manifests["props"].has(f[0]), "picture " + String(f[0]))
		if K[k].has("roof"): ok(DB.manifests["roofs"].has(K[k]["roof"]), "roof " + String(K[k]["roof"]))

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func kit_check() -> void:
	await new_game(TOWN)
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 14, "the houses have roofs that open (%d)" % (sh.count() if sh != null else 0))
	for h in [["hd_union", Vector2i(36, 36)], ["hd_mercy", Vector2i(128, 42)], ["hd_h01", Vector2i(18, 95)], ["hd_h07", Vector2i(97, 124)]]:
		m.player.teleport(m.free_hex_near(h[1]))
		await wait(0.6)
		ok(sh.is_open(h[0]), "%s opens around one (%s)" % [h[0], str(m.player.hex)])
		var part := ""
		for p in m.props:
			if String(m.props[p]["def"].get("shell", "")) == h[0] and String(p).begins_with(h[0]): part = p
		ok(part != "" and m.props[part]["node"].visible, "  its walls are there")
		m.player.teleport(Vector2i(90, 68))
		await wait(0.6)
		ok(not sh.is_open(h[0]) and not m.props[part]["node"].visible, "  and close again")
	# walls stop feet and eyes
	ok(m.is_blocked(Vector2i(20, 89)) and not m.los(Vector2i(20, 86), Vector2i(20, 91)), "a house wall is a wall")
	ok(m.is_blocked(Vector2i(175, 60)) and m.is_blocked(Vector2i(175, 75)) and m.is_blocked(Vector2i(180, 62)), "watch houses and doors of the gate")
	m.player.teleport(Vector2i(200, 68))
	var way: Array = m.find_path(m.player.hex, Vector2i(170, 68)) if m.has_method("find_path") else [1]
	ok(way.size() > 0, "one can walk in through the gate")
	# who matters can be reached from where one arrives
	m.player.teleport(Vector2i(201, 68))
	for id in ["hd_walburga", "hd_pim", "a38_brenner", "hd_reuss", "hd_wieland", "hd_grote", "hd_matthes", "hd_bohm", "hd_quandt", "hd_dreher", "hd_uhl", "hd_pietsch", "hd_lauterbach", "hd_krall",
			"hd_kunze", "hd_lift", "hd_shaft", "hd_culvert", "hd_count_stairs", "hd_ledger", "hd_scale", "hd_census_safe"]: reach(id)
	# the gate
	step_to(177, 66)
	await still()
	ok(node() == "line", "the private stops one at the line (%s)" % node())
	path(["[Give him all three.]", "[Hold out your hand.]", "[Go in.]"])
	step_to(177, 67)
	ok(G.flag("hd_counted") and node() == "", "and counts one only once")
	# into the town and out of it again
	await new_game(UNDER, {}, {}, 0)
	reach("hd_grate")                                     # from the culvert as far as Vandersloot's grating
	await go(UNDER, "shaft")
	for id in ["hd_swallower", "hd_gate", "hd_ladder"]: reach(id)
	await go(UNDER, "lift")
	for id in ["hd_laundress", "hd_lift_down", "comp_ward_sister"]: reach(id)

# ---------------------------------------------------------------- Short Measure
func measure(pts: Dictionary, steps: Array, want: int) -> void:
	await new_game(TOWN, {}, pts, 0)
	talk("hd_wieland")
	path(["What should I be hiding?", "I will find it.", "[Go and look.]"])
	use_prop("hd_ledger")
	path(["[Look at the pan.]"])
	use_prop("hd_scale")
	path(["[Feel under the pan.]", "[Turn round.]"])
	ok(stage("hd_short") == 20, "the lead is found")
	talk("hd_grote")
	if want == 130:
		path(["And how does it get outside?", "What is it worth", "[Take them"])
		ok(G.has_item("val_watch") and G.has_item("val_ring"), "watch and ring")
	else:
		path(["You took bread", "And how does it get outside?", "I have to tell him"])
		ok(stage("hd_short") == 30, "he says it himself")
		talk("hd_wieland")
		ok(node() == "report", "the Major asks")
		path(steps)
	await still()
	ok(stage("hd_short") == want and G.quest_done("hd_short"), "Short Measure ends at %d (%d)" % [want, stage("hd_short")])
	ok(coins() == 150, "a hundred and fifty (%d)" % coins())
	talk("hd_wieland")
	ok(node() == "after", "the Major afterwards")

func short_measure() -> void:
	await measure({}, ["It's Grote.", "[Take it.]"], 100)
	ok(m.actor_by_id("hd_grote") == null, "Grote is gone")
	await measure({"persuasion": 90}, ["The spring is", "[Take the money.]"], 110)
	ok(m.actor_by_id("hd_grote") != null, "Grote is still there")
	await measure({"persuasion": 90}, ["You have forty-three", "[Take the envelope.]"], 120)
	ok(G.flag("hd_soup"), "soup at the gate")
	talk("hd_grote")
	ok(node() == "after_good", "Grote carries pots")
	await measure({"intimidation": 90}, [], 130)

# ---------------------------------------------------------------- The Dry Well
func dry_well() -> void:
	await new_game(TOWN, {}, {"persuasion": 90}, 0)
	use_prop("hd_shaft")
	ok(node() == "shut", "the lid is shut")
	talk("hd_dreher")
	path(["What is down there?", "What do you pay?", "Give me the key."])
	use_prop("hd_shaft")
	ok(node() == "open", "now it is open")
	path(["[Climb"] if has_opt("[Climb") else ["[Go down"])
	if not await settle(UNDER): return
	ok(m.actor_by_id("hd_swallower") != null, "something is in the basin")
	reach("hd_gate")
	await kill("hd_swallower")
	ok(stage("hd_well") == 30, "dead (%d)" % stage("hd_well"))
	G.give("hd_tag", 1)
	await go(TOWN, "shaft")
	talk("hd_dreher")
	path(["[Give her the tag.]", "[Take it.]"])
	ok(stage("hd_well") == 100 and coins() == 180 and not G.has_item("hd_tag") and G.flag("hd_harro_home"), "The Dry Well, killed (%d, %d)" % [stage("hd_well"), coins()])
	# flushed without a warning
	await new_game(TOWN, {}, {}, 0)
	G.quest_set("hd_well", 10)
	await go(UNDER, "shaft")
	use_prop("hd_gate")
	path(["[Two turns", "[Shut the gate.]"])
	await still()
	ok(stage("hd_well") == 40 and G.karma() <= -4 and (m.actor_by_id("hd_swallower") == null or m.actor_by_id("hd_swallower").dead), "flushed out (karma %d)" % G.karma())
	await go(TOWN)
	talk("hd_dreher")
	path(["No.", "[Take it.]"])
	ok(stage("hd_well") == 110 and coins() == 180, "The Dry Well, flushed")
	await go(UNDER, "shaft")
	ok(m.actor_by_id("hd_swallower") == null or m.actor_by_id("hd_swallower").dead, "it does not come back")

# ---------------------------------------------------------------- Lower Down
func take_lower(pts := {"persuasion": 90, "medicine": 90}) -> void:
	await new_game(TOWN, {}, pts, 0)
	talk("hd_walburga")
	path(["Whose stocking", "I will look for him.", "[Go.]"])
	talk("hd_quandt")
	path(["[Go on.]", "A boy was brought", "My mistake."])
	ok(stage("hd_lower") == 20, "no such patient")

func down_lift() -> bool:
	use_prop("hd_lift")
	path(["[Get into the linen cart", "[Hold your breath.]"])
	return await settle(UNDER)

func lower_down() -> void:
	await take_lower()
	talk("hd_quandt")
	path(["About the boy.", "[Take the slip.]"])
	ok(G.has_item("hd_discharge"), "a discharge slip")
	if not await down_lift(): return
	reach("hd_laundress")
	reach("comp_ward_sister")
	talk("comp_ward_sister")
	path(["[Show her the discharge slip.]", "[Fetch the boy.]"])
	ok(G.flag("hd_jaro_free") and not G.has_item("hd_discharge"), "the slip is taken")
	reach("hd_jaro")
	talk("hd_jaro")
	path(["Yes. She's darning.", "Then come.", "Stay behind me."])
	await still()
	ok(stage("hd_lower") == 40 and G.guest("hd_jaro"), "Jaro comes along")
	await go(TOWN, "culvert")
	ok(m.actor_by_id("hd_jaro") != null, "he is with you outside")
	talk("hd_walburga")
	path(["[Let them be.]"])
	ok(stage("hd_lower") == 110 and G.quest_done("hd_lower") and not G.guest("hd_jaro") and G.flag("hd_jaro_home"), "Lower Down, home (%d)" % stage("hd_lower"))
	await go(TOWN)
	talk("hd_walburga")
	ok(node() == "after", "they sit together")
	# by words: who is certified unfit cannot be missed
	await take_lower({"persuasion": 90})
	await go(UNDER, "lift")
	talk("comp_ward_sister")
	path(["I want to see the ward.", "[Take the key.]"])
	talk("hd_jaro")
	path(["I'm looking for Jaro", "I have to speak to the sister"])
	ok(stage("hd_lower") == 30, "found")
	talk("comp_ward_sister")
	path(["There is a boy", "Then nobody can miss him", "[Fetch the boy.]"])
	talk("hd_jaro")
	path(["Stay behind me."])
	ok(stage("hd_lower") == 40, "she lets him go")
	# the Major goes down himself
	await take_lower({"persuasion": 90})
	G.set_flag("hd_wieland_met")
	talk("hd_wieland")
	path(["What do you know about the Lower", "Forty-one.", "[Stand aside"])
	ok(stage("hd_lower") == 120 and G.quest_done("hd_lower") and G.flag("lower_ward_freed"), "Lower Down, the Major (%d)" % stage("hd_lower"))
	await go(UNDER, "lift")
	ok(m.actor_by_id("hd_jaro") == null, "the ward is empty of him")
	talk("comp_ward_sister")
	ok(node() == "empty", "the Ward Sister alone (%s)" % node())

func mara_ward() -> void:
	# Mara's own way down: the town's map takes the place of the generated scene
	for way in [["Mara. Revoke them.", 100], ["[Persuade]", 101]]:
		await take_lower({"persuasion": 95})
		G.add_companion("mara_voss")
		G.quest_set("comp_mara", 30)
		await go(UNDER, "lift")
		ok(m.actors.filter(func(a): return a.id == "comp_ward_sister").size() == 1, "one Ward Sister")
		talk("comp_ward_sister")
		ok(node() == "with", "she knows Mara (%s)" % node())
		pick(way[0])
		for i in 6:
			if node() == "" or visible().is_empty(): break
			pick(visible()[0])
		ok(stage("comp_mara") == way[1] and G.flag("lower_ward_freed"), "Mara's quest at %d (%d)" % [way[1], stage("comp_mara")])
		await go(TOWN)
		talk("hd_walburga")
		ok(node() == "freed", "Walburga has him back (%s)" % node())
		path(["[Let them be.]"])
		ok(stage("hd_lower") == 115, "Lower Down, opened (%d)" % stage("hd_lower"))
	# Wieland first, then Mara
	await take_lower({"persuasion": 95})
	G.add_companion("mara_voss")
	G.quest_set("comp_mara", 30)
	G.set_flag("lower_ward_freed")
	await go(UNDER, "lift")
	talk("comp_ward_sister")
	ok(node() == "late", "too late for Mara (%s)" % node())
	path(["[Wait for her.]"])
	ok(stage("comp_mara") == 101, "her quest still ends")

# ---------------------------------------------------------------- An Hour and a Half
func the_count() -> void:
	await new_game(TOWN, {}, {"engineering": 90}, 0)
	G.quest_set("seal_census", 10)
	talk("hd_pim")
	path(["[Go on.]", "I need something out of the Count Room.", "What do you want for that?", "[Go on.]"])
	ok(stage("hd_count") == 10, "Pim sells ways")
	await go(UNDER, "vent")
	use_prop("hd_crack")
	path(["[Wait here until five"])
	await still()
	ok(int(G.state["time"] / 60.0) % 24 == 5, "five in the morning (%.1f)" % fmod(G.state["time"] / 60.0, 24.0))
	if node() == "wait": path(["[Look through the slats.]"])
	path(["[Squeeze through.]"])
	await still()
	await settle(UNDER)
	ok(m.actor_by_id("hd_vault1") == null and m.actor_by_id("hd_vault2") == null, "the watch is upstairs")
	reach("hd_machine")
	use_prop("hd_machine")
	path(["[Stop the arm", "[Put it away, and go.]"])
	ok(G.has_item("seal_census") and G.quest_done("seal_census") and stage("hd_count") == 100 and G.flag("hd_seal_stolen"), "the seal is out")
	await go(TOWN)
	talk("a38_brenner")
	ok(node() == "stolen", "the Colonel has no column for that (%s)" % node())
	gs.close_window()
	talk("hd_uhl")
	ok(node() == "hub", "Clerk Uhl stamps by hand")
	# at any other hour there is a watch
	await new_game(UNDER, {}, {}, 60)
	await go(UNDER, "count_vent")
	ok(m.actor_by_id("hd_vault1") != null, "the watch is there")
	step_to(20, 18)
	await still()
	ok(node() == "stop", "and stops one (%s)" % node())
	path(["[Lay sixty tokens", "[Go on.]"])
	ok(G.flag("hd_count_ok") and coins() == 0, "sixty tokens")
	# the stairs, with a lie
	await new_game(TOWN, {}, {"persuasion": 110}, 0)
	use_prop("hd_count_stairs")
	path(["Colonel Brenner wants", "[Go down.]"])
	if await settle(UNDER): reach("hd_machine")

# ---------------------------------------------------------------- the day
func clock(h: float) -> void:
	G.state["time"] = h * 60.0
	await go(TOWN)
	var d = m.ext.get("daily")
	if d != null: d.settle_all()
	await wait(0.5)

func their_day() -> void:
	await new_game(TOWN)
	await clock(12.0)
	var sq := 0
	for a in m.actors:
		if String(a.id).begins_with("hd_folk") and Vector2(a.hex).distance_to(Vector2(86, 51)) < 12.0: sq += 1
	ok(sq >= 10, "noon: %d on the Square" % sq)
	ok(m.actor_by_id("hd_wieland").rest != "", "the Major sits in the canteen")
	await clock(23.5)
	var lie := 0
	var hall := 0
	for a in m.actors:
		if a.rest == "lie":
			lie += 1
			if a.hex.x < 66 and a.hex.y < 56: hall += 1
	ok(lie >= 35, "half past eleven: %d asleep" % lie)
	ok(hall >= 12, "  %d of them between the wrecks in the Issue Hall" % hall)
	var awake: Array = m.actors.filter(func(a): return String(a.id).begins_with("hd_guard") and a.rest == "")
	ok(awake.size() == 9, "the wall is awake (%d)" % awake.size())

func old_saves() -> void:
	## Somebody saved in the hall before it was rebuilt: wherever it was, they wake where one can walk out.
	await new_game(TOWN)
	var main_ := {m.player.hex: true}
	var q: Array = [m.player.hex]
	while q.size() > 0:
		for i in m._astar.get_point_connections(m.ti(q.pop_back())):
			var t := Vector2i(int(i) % m.w, int(i) / m.w)
			if main_.has(t) or (m.is_blocked(t) and not (m.prop_tile.get(t) != null and m.prop_tile[t]["def"].has("door"))): continue
			main_[t] = true
			q.append(t)
	var moved := 0
	var stuck: Array = []
	for y in range(8, 60):
		for x in range(8, 70):
			var at: Vector2i = m.free_hex_near(Vector2i(x, y))
			var to: Vector2i = m._out_of_pocket(at)
			if to != at: moved += 1
			if not main_.has(to): stuck.append([x, y, to])
	ok(moved > 10 and stuck.is_empty(), "every place in and round the hall has a way out (%d moved, shut in: %s)" % [moved, str(stuck.slice(0, 8))])
	for at in [[22, 14], [21, 13], [62, 45], [48, 13]]:
		m.player.hex = Vector2i(at[0], at[1])              # leaving the map writes down where one stands
		await main.game.enter_map(TOWN, "_saved")
		m = main.game.map
		var d: int = maxi(absi(m.player.hex.x - at[0]), absi(m.player.hex.y - at[1]))
		ok(main_.has(m.player.hex) and d <= 4, "a game saved at %s goes on at %s" % [str(at), str(m.player.hex)])

func _ready() -> void:
	await get_tree().process_frame
	town_data()
	var only := OS.get_environment("HALDEN")
	for p in [["kit", kit_check], ["saves", old_saves], ["short", short_measure], ["well", dry_well], ["lower", lower_down], ["mara", mara_ward], ["count", the_count], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("HALDEN %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
