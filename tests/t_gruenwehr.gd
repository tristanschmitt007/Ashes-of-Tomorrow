extends "res://tests/t_wrackhafen.gd"
## Gruenwehr and its hedge (tools/maps/gruenwehr*.py, scripts/world/ext/wehr.gd, height.gd), headless:  godot --headless --path . -- --test=t_gruenwehr
## Parts (environment GW=kit,hedge,...; several runs side by side are fine):
## kit     every dialogue is walked; who and what one needs can be reached on foot, down, inside and up; the forest below the Crowns
## hedge   three ways, a new one every morning at five; what is shut; nobody is ever locked in for good; a gap that is cut stays one day
## load    What the Forest Asks: the machine, the strip, the boxes, and seven ends
## jar     Sixty-One Jars: Irmgard comes and looks, other oats, the row dug up
## three   Three Went In: every one on the day on which one can get there; the map eaten, sold, burnt
## burner  Nine Days Awake: a good night and a bad one
## day     the routine of the town, and who is asleep
const FLOOR := "gruenwehr"
const CROWNS := "gruenwehr_up"
const FIR := "gruenwehr_fir"
const Wehr = preload("res://scripts/systems/wehr.gd")
const OUT := Vector2i(176, 140)
const IN := Vector2i(86, 90)

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not String(d).begins_with("gw_"): continue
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
	ok(n >= 40, "the town speaks (%d dialogues)" % n)
	for q in ["gw_load", "gw_jar", "gw_three", "gw_burner"]: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == FLOOR, q + " belongs to Gruenwehr")
	ok(DB.locations[FLOOR].get("map", "") == FLOOR, "the place on the world map is the hand-made town")
	for f in [FLOOR, CROWNS, FIR]:
		for a in DB.map(f).get("actors", []):
			var dlg := String(a.get("dialogue", ""))
			if dlg != "": ok(DB.dialogues.has(dlg), "%s speaks (%s)" % [a["id"], dlg])

func day_of(w: int, from := 3) -> int:
	## The first day from this one on on which way w is open at noon.
	for d in range(from, from + 3):
		if Wehr.way((d * 24.0 + 12.0) * 60.0) == w: return d
	return -1

func clk() -> float: return fmod(float(G.state["time"]) / 60.0, 24.0)

func noon(w: int, map_id := FLOOR) -> void: await clock(12.0, day_of(w), map_id)

# ---------------------------------------------------------------- ground and people
func kit_check() -> void:
	await new_game(FLOOR)
	await clock(12.0, 3, FLOOR)
	stand(IN)
	for id in ["gw_maren", "gw_notburga", "gw_kuno", "gw_pirmin", "gw_gard1", "gw_gard2", "gw_gard3", "gw_gard4", "gw_great_fir", "gw_lift_down", "gw_oath", "gw_sign", "gw_nb_dresser", "gw_row", "gw_trade_jars", "gw_guest_bed1"]: reach(id)
	stand(OUT)
	for id in ["gw_blasius", "gw_landolin", "gw_kiln"]: reach(id)
	ok(m.actor_by_id("gw_hedda") == null and not m.props.has("gw_veit_fir"), "nobody is here before her time, and no fir with a cap")
	var sh = m.ext.get("shells")
	ok(sh != null and sh.count() >= 5, "houses with roofs that open (%d)" % (sh.count() if sh != null else 0))
	stand(IN)
	use_prop("gw_great_fir")
	await still()
	m = gs.map
	ok(m.id == FIR, "through the door in the trunk (%s)" % m.id)
	for id in ["gw_irmgard", "gw_gisel", "gw_jars1", "gw_jars4", "gw_station_door", "gw_up"]: reach(id)
	use_prop("gw_up")
	await still()
	m = gs.map
	ok(m.id == CROWNS, "up the stairs into the Crowns (%s)" % m.id)
	for a in m.actors:
		if a != m.player: reach(a.id)
	for id in ["gw_winch", "gw_gel", "gw_board", "gw_dorn_map", "gw_kitchen_offen", "gw_view", "gw_lift_up"]: reach(id)
	# every deck is an island with bridges, and the edge holds
	var free := 0
	var seen := {m.player.hex: true}
	var q: Array = [m.player.hex]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		free += 1
		ok(m.terrain_at(c) != "" if m.has_method("terrain_at") else true, "")
		for nb in MapView.neighbors(c):
			if not seen.has(nb) and not m.is_blocked(nb):
				seen[nb] = true
				q.append(nb)
	ok(free > 900 and not seen.has(Vector2i(2, 2)) and not seen.has(Vector2i(100, 98)), "one can walk about up here (%d tiles), and not off the edge" % free)
	ok(m.ext.has("height"), "there is a forest below")
	use_prop("gw_lift_up")
	await still()
	m = gs.map
	ok(m.id == FLOOR, "down in the basket (%s)" % m.id)
	ok(way(m.player.hex, IN), "  and inside the hedge")

# ---------------------------------------------------------------- the hedge
func hedge() -> void:
	await new_game(FLOOR)
	var cham := {}
	for k in ["pa", "pb", "pc", "pd", "pe", "pf"]: cham[k] = Vector2i(int(m.def["spawns"][k][0]), int(m.def["spawns"][k][1]))
	var lets := {}
	for w in 3:
		await noon(w)
		ok(G.wehr_way() == w, "day %d is way %d" % [int(G.state["time"] / 1440.0), w])
		ok(way(OUT, IN) and way(IN, OUT), "way %d: in and out" % w)
		for k in cham:
			ok(not m.is_blocked(cham[k]), "chamber %s is free ground" % k)
			if way(cham[k], OUT) or way(cham[k], IN): lets[k] = lets.get(k, []) + [w]
		var lit := 0
		for g in m.ext["wehr"].gates: lit += g["lights"].filter(func(L): return float(L[0]["energy"]) > 0.0).size()
		ok(lit >= 3, "  foxfire marks it (%d lights)" % lit)
	for k in cham: ok(lets.has(k), "chamber %s lets one out within three days (%s)" % [k, str(lets.get(k, []))])
	# at five it moves, while one is looking, and never on somebody
	await clock(4.9, day_of(0), FLOOR)
	var W = m.ext["wehr"]
	var w0: int = G.wehr_way()
	var openw: Array = W.gates.filter(func(g): return g["open"]).map(func(g): return String(g["def"]["id"]))
	var g0: Dictionary = W.gates.filter(func(g): return g["open"])[0]
	var r: Array = g0["def"]["rects"][0]
	m.player.stop()
	m.player.teleport(Vector2i(int(r[0]) + 1, int(r[1])))
	G.state["time"] += 20.0
	W.tick()
	ok(G.wehr_way() == (w0 + 1) % 3, "five o'clock: the next way")
	ok(W.is_open(String(g0["def"]["id"])), "it waits for the one who is standing in it (%s)" % g0["def"]["id"])
	stand(IN)
	W.tick()
	ok(openw.any(func(i): return not W.is_open(i)), "  and then it shuts")
	await wait(0.2)
	# cut
	await noon(0)
	ok(not m.ext["wehr"].is_open("of"), "the south-west corner is shut today")
	var rp := int(G.rep("roots"))
	G.give("machete", 1, true)
	stand(Vector2i(43, 133))
	G.wehr("cut", "of")
	ok(m.ext["wehr"].is_open("of") and G.wehr_cut(), "cut with a machete")
	gs.open_dialogue("gw_hedge_of") if gs.has_method("open_dialogue") else null
	gs.close_window()
	G.state["time"] += 1440.0
	m.ext["wehr"].tick()
	ok(not m.ext["wehr"].is_open("of") or G.wehr_way() == 2, "  the next morning it has healed")
	ok(int(G.rep("roots")) <= rp, "")
	# three ways again and again
	for i in 12: ok(Wehr.way((i * 24.0 + 12.0) * 60.0) == (Wehr.way(720.0) + i) % 3, "")

# ---------------------------------------------------------------- What the Forest Asks
func to_strip(how := "key") -> void:
	await new_game(CROWNS, {"attrs": {"INT": 8, "STR": 8}}, {"persuasion": 130})
	await clock(12.0, 3, CROWNS)
	talk("gw_wendelin")
	to(["veit", "lean", "once", "yes", "end"])
	ok(stage("gw_load") == 10, "Wendelin turns his back")
	use_prop("gw_winch")
	to(["plate", "know", "end"])
	ok(stage("gw_load") == 20, "there is iron under the moss")
	await clock(12.0, 3, FIR)
	ok(not way(m.player.hex, at("gw_station")), "Station 1 is locked")
	if how == "key":
		talk("gw_irmgard")
		if node() == "first": to(["sow", "end"])
		talk("gw_irmgard")
		to(["key", "end"])
		ok(G.has_item("gw_station_key"), "a key to everything")
	else: G.give("gw_station_key", 1, true)
	use_prop("gw_station_door")
	await still()
	gs.close_window()
	ok(way(m.player.hex, at("gw_station")), "  and now it is not")
	use_prop("gw_station")
	to(["strip", "older", "end"])
	ok(stage("gw_load") == 30 and G.has_item("gw_strip") and G.flag("gw_alarms"), "a strip of paper")
	await clock(12.0, 3, CROWNS)
	use_prop("gw_gel")
	to(["label", "end"])
	ok(stage("gw_load") == 40, "twelve boxes")

func done_with(s: int, what: String) -> void:
	ok(stage("gw_load") == s and G.quest_done("gw_load") and G.flag("gw_gel_gone"), "%s (%d)" % [what, stage("gw_load")])

func thanks() -> void:
	await clock(12.0, 5, CROWNS)
	talk("gw_wendelin")
	ok(node() == "glad", "his father has got him back (%s)" % node())
	to(["rope", "end"])
	ok(G.has_item("gw_rope"), "  the rope")
	talk("gw_veit")
	to(["go", "end"])
	ok(G.has_item("gw_organ"), "  a mouth organ")
	use_prop("gw_winch")
	ok(node() == "quiet", "  it hums like a cat")
	gs.close_window()

func load_() -> void:
	await to_strip()
	talk("gw_hedda")
	if node() == "first": to(["say", "wrong", "soft", "end"])
	talk("gw_hedda")
	to(["strip", "strip2", "snow", "end"])
	done_with(100, "it was snow")
	await thanks()
	ok(m.actor_by_id("gw_hedda") == null, "she does not stand there any more")
	await clock(10.0, 6, FLOOR)
	stand(IN)
	reach("gw_hedda")
	talk("gw_hedda")
	ok(node() == "farm", "she bakes (%s)" % node())
	to(["roll", "end"])
	await to_strip("")
	talk("gw_hedda")
	to(["say", "wrong", "soft", "end"])
	talk("gw_hedda")
	to(["strip", "strip2", "mercy", "end"])
	done_with(105, "the paper does not go back so far")
	await thanks()
	talk("gw_hedda")
	ok(node() == "after105", "she asks the long table")
	gs.close_window()
	for how in ["down", "price", "tell"]:
		await to_strip("")
		var c := coins()
		talk("gw_ulrich")
		if node() == "first": to(["do", "end"])
		talk("gw_ulrich")
		to(["gel", how, "end"])
		done_with(100 if how == "tell" else 110, "Dorn: " + how)
		if how == "price": ok(coins() == c + 150, "  paid")
	await to_strip("")
	use_prop("gw_gel")
	ok(not has_way("push"), "not by day")
	gs.close_window()
	G.state["time"] = (3.0 * 24.0 + 23.5) * 60.0
	use_prop("gw_gel")
	to(["push", "end"])
	done_with(120, "over the edge, at night")
	await to_strip("")
	talk("gw_hedda")
	to(["say", "soft", "end"])
	talk("gw_hedda")
	to(["let", "plant", "end"])
	done_with(130, "they sang")
	await clock(12.0, 6, CROWNS)
	ok(m.actor_by_id("gw_veit") == null, "  and there is one fewer")
	talk("gw_wendelin")
	ok(node() == "lost", "  his father is not twisting")
	gs.close_window()
	await clock(12.0, 6, FLOOR)
	ok(m.props.has("gw_veit_fir"), "  a fir with a cap")

# ---------------------------------------------------------------- Sixty-One Jars
func jar() -> void:
	for how in ["look", "other", "dig"]:
		await new_game(FIR, {}, {"persuasion": 120}, 50)
		talk("gw_irmgard")
		to(["many", "whose", "yes", "end"])
		ok(stage("gw_jar") == 10, "sixty")
		if how == "other":
			await clock(12.0, 3, FLOOR)
			use_prop("gw_nb_dresser")
			gs.close_window()
			ok(G.flag("gw_jar_seen") and stage("gw_jar") == 20, "an empty jar in the dresser")
		else:
			await clock(12.0, 3, CROWNS)
			talk("gw_kuni")
			to(["secret", "where", "end"] if node() != "secret" else ["where", "end"])
			ok(stage("gw_jar") == 20, "the children know everything")
			await clock(12.0, 3, FLOOR)
		talk("gw_notburga")
		to(["why", "up"])
		ok(stage("gw_jar") == 30 and G.has_item("gw_jar_empty"), "eleven green hairs")
		if how == "look":
			to(["talk", "end"])
			await clock(12.0, 3, FIR)
			talk("gw_irmgard")
			to(["look", "ten", "end"])
			ok(stage("gw_jar") == 100 and G.has_item("gw_oats"), "eleven out of eleven")
		elif how == "other":
			to(["swap", "end"])
			talk("gw_maren")
			if node() == "first": to(["mean", "end"])
			talk("gw_maren")
			var c := coins()
			to(["oats", "end"])
			ok(G.has_item("gw_jar_oats") and coins() == c - 5, "spring oats")
			await clock(12.0, 3, FIR)
			talk("gw_irmgard")
			to(["lie", "end"])
			ok(stage("gw_jar") == 110 and not G.has_item("gw_jar_oats"), "sixty-one, she says")
		else:
			to(["dig", "dug", "end"])
			await clock(12.0, 3, FIR)
			talk("gw_irmgard")
			to(["dug", "end"])
			ok(stage("gw_jar") == 120, "they had sprouted")
		ok(G.quest_done("gw_jar"), "  done: " + how)
		await clock(12.0, 4, FLOOR)
		talk("gw_notburga")
		ok(node() == {"look": "pony", "other": "evening", "dig": "empty"}[how], "  Notburga: " + node())
		gs.close_window()
		use_prop("gw_row")
		ok((node() == "gone") == (how == "dig"), "  the row: " + node())
		gs.close_window()

# ---------------------------------------------------------------- Three Went In
func three() -> void:
	for how in ["give", "burn", "sell"]:
		await new_game(FLOOR, {}, {}, 10)
		await noon(0)
		talk("gw_blasius")
		to(["in", "self", "three", "yes", "end"])
		ok(stage("gw_three") == 10, "on a Thursday")
		ok(way(OUT, at("gw_survey1")) and not way(OUT, at("gw_survey3")), "way 0: the chief, in the north-east")
		use_prop("gw_survey1")
		gs.close_window()
		G.give("gw_map_a", 1, true)
		await noon(2)
		ok(way(OUT, at("gw_survey3")), "way 2: the north-west")
		use_prop("gw_survey3")
		gs.close_window()
		G.give("gw_map_c", 1, true)
		ok(stage("gw_three") == 10, "two of three")
		var j = m.actor_by_id("gw_jonas")
		ok(j != null and not way(IN, j.hex), "the third sits behind a shut hedge")
		if how == "give":
			talk("gw_jonas")
			to(["moves", "end"])
			ok(stage("gw_three") == 20, "three of three")
			talk("gw_jonas")
			ok(not has_way("out"), "  and cannot go today")
			to(["sit"])
			ok(G.wehr_way() == 0, "  one waits with him until five (%d)" % G.wehr_way())
			gs.close_window()
		await noon(1)
		ok(way(IN, m.actor_by_id("gw_jonas").hex), "way 1: from the town to him")
		talk("gw_jonas")
		if node() == "first": to(["moves", "out"])
		else: to(["out"])
		if how == "sell":
			var c := coins()
			to(["sell", "end"])
			ok(stage("gw_three") == 110 and coins() == c + 220, "sold")
		else:
			to(["give", "end"])
			ok(G.has_item("gw_map_b") and m.actor_by_id("gw_jonas") == null, "he runs")
			talk("gw_blasius")
			to(["map", how, "end"])
			ok(stage("gw_three") == (100 if how == "give" else 120) and not G.has_item("gw_map_a"), "the map: " + how)
		ok(G.quest_done("gw_three"), "  done: " + how)
		await noon(1)
		ok(m.actor_by_id("gw_jonas") == null, "  he is not here any more")

# ---------------------------------------------------------------- Nine Days Awake
func burner() -> void:
	for good in [true, false]:
		await new_game(FLOOR, {"attrs": {"END": 9}}, {"survival": 10}, 0)
		await clock(15.0, 3, FLOOR)
		talk("gw_landolin")
		to(["nine", "take", "end"])
		ok(stage("gw_burner") == 10, "he is asleep before he has lain down")
		await clock(15.1, 3, FLOOR)
		ok(m.actor_by_id("gw_landolin").rest in ["lie", "sleep", "bed"], "  and now he lies (%s)" % m.actor_by_id("gw_landolin").rest)
		use_prop("gw_kiln")
		ok(node() == "day", "not by day")
		to(["dusk", "start"])
		ok(absf(clk() - 22.5) < 0.6, "the watch begins at eight (%.1f)" % clk())
		to(["n2", "n3", "n4", "n5", "dawn", "end"] if good else ["n2b", "bite", "boom", "dawn", "end"])
		ok(stage("gw_burner") == 20 and clk() > 4.0 and clk() < 10.0, "it is light (%.1f)" % clk())
		await clock(9.0, 4, FLOOR)
		talk("gw_landolin")
		ok(node() == "morning", "he goes round it")
		to(["pay", "end"])
		ok(stage("gw_burner") == (100 if good else 110) and coins() == (110 if good else 40) and G.quest_done("gw_burner"), "%d tokens, stage %d" % [coins(), stage("gw_burner")])

# ---------------------------------------------------------------- the day
func their_day() -> void:
	for f in [CROWNS, FLOOR]:
		await new_game(f)
		var folk := func(): return m.actors.filter(func(a): return String(a.id).begins_with("gw_") and not String(a.id).begins_with("gw_wolf") and a.id != "gw_jonas" and not a.dead)
		await clock(10.5, 3, f)
		ok(folk.call().size() >= (20 if f == CROWNS else 12), "%s: people (%d)" % [f, folk.call().size()])
		ok(folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"]).size() <= 2, "  half past ten: up (%s)" % str(folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"]).map(func(a): return a.id)))
		for a in folk.call(): ok(not m.is_blocked(a.hex) or m.occ.has(a.hex), "  %s stands on ground (%s)" % [a.id, str(a.hex)])
		await clock(21.0, 3, f)
		ok(m.ext["lit"].count() >= (6 if f == CROWNS else 3), "  nine in the evening: lit windows (%d)" % m.ext["lit"].count())
		await clock(0.5, 4, f)
		var gone: Array = folk.call().filter(func(a): return a.rest in ["lie", "sleep", "bed"] or a.c.get("inside", false))
		ok(gone.size() >= (14 if f == CROWNS else 5), "  at night they sleep (%d of %d)" % [gone.size(), folk.call().size()])

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("GW")
	if only == "" or only.split(",").has("kit"): town_data()
	for p in [["kit", kit_check], ["hedge", hedge], ["load", load_], ["jar", jar], ["three", three], ["burner", burner], ["day", their_day]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("GRUENWEHR %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
