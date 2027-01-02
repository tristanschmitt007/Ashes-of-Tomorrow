extends "res://tests/t_zoo.gd"
## South Seven, the War Walker's crossroads (tools/maps/sued.py, data/*/sued.json), headless:  godot --headless --path . -- --test=t_sued
## Parts (environment SUED=words,line,...; several runs side by side are fine):
## words  every conversation is walked; both maps can be walked; the way down goes by the drain and by the steel door
## line   it warns once at the white stones and opens fire behind them, unless one has given it the word or wears the armband
## word   the word is the weather: right, wrong, wrong twice; by telephone; in every weather there is
## below  the logbook, the card, the chain and the main switch, and what they do to the fight
## ends   relieved, switched off, sand in the joints, shot: what it leaves, what the people say, what stands there three days later
## jobs   Sunday, the watch and the iron
## home   it goes to Theres, or to the player's own gate
## saved  a relieved War Walker is still relieved after loading
const YARD := "sued_seven"
const POST := "sued_post"
const HomesT := preload("res://scripts/systems/homes.gd")
const WEATHERS := {"clear": "clear", "overcast": "overcast", "fog": "fog", "rain": "rain", "storm": "rain", "snow": "snow", "ash": "dust", "sandstorm": "dust", "radstorm": "dust"}

func begin(at := "default", map := YARD) -> void:
	await new_game(YARD, {}, {}, 100)
	G.state["weather"] = "overcast"
	G.state["time"] = (4 * 24 + 11) * 60
	if map != YARD or at != "default": await to_map(map, at)
	m = gs.map

func to_map(id: String, spawn := "default") -> void:
	gs.close_window()
	await gs.enter_map(id, spawn)
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map

func walker(): return m.actor_by_id("ww_walker")
func has(i: String) -> int: return G.count_item(G.player, i)
func shut() -> void:
	gs.close_window()
	if m.in_combat: m.combat.stop()

func words() -> void:
	var n := 0
	for d in ["boss_war_walker", "ss_walker_calm", "ss_phone", "ss_theres", "ss_korbin", "ss_harke", "ss_scrapper", "ss_cook", "ss_traveller"]:
		var dl: Dictionary = DB.dialogues.get(d, {})
		if not ok(not dl.is_empty(), d + " is there"): continue
		n += 1
		var hit := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			hit[s["to"]] = true
			ok(dl["nodes"].has(s["to"]), "%s starts at %s" % [d, s["to"]])
		for k in dl["nodes"]:
			for o in dl["nodes"][k].get("options", []):
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				for key in ["to", "fail"]:
					if not o.has(key): continue
					hit[o[key]] = true
					ok(o[key] == "end" or dl["nodes"].has(o[key]), "%s/%s leads to %s" % [d, k, o[key]])
		for k in dl["nodes"]: ok(hit.has(k), "%s/%s can be reached" % [d, k])
	ok(String(DB.locations["sued_seven"].get("map", "")) == YARD and String(DB.locations["sued_seven"].get("hidden", "")) == "near", "the place is in the world and not on the map")
	for w in WEATHERS:
		G.state["weather"] = w
		ok(G.sky() == WEATHERS[w], "%s is called %s (%s)" % [w, WEATHERS[w], G.sky()])
	await begin()
	for p in [Vector2i(124, 58), Vector2i(114, 84), Vector2i(98, 58), Vector2i(99, 80), Vector2i(85, 69), Vector2i(57, 53), Vector2i(4, 60), Vector2i(70, 4), Vector2i(70, 120)]: ok(way(Vector2i(132, 59), p), "one gets to %s on foot" % str(p))
	await to_map(POST, "from_drain")
	for p in [Vector2i(6, 6), Vector2i(19, 9), Vector2i(31, 9), Vector2i(8, 19), Vector2i(20, 21), Vector2i(28, 18)]: ok(way(Vector2i(37, 18), p), "below one gets to %s" % str(p))

func line() -> void:
	await begin()
	var w = walker()
	if not ok(w != null, "it walks its round"): return
	G.set_flag("wl_told", true)
	stand(Vector2i(118, 60)); await wait(1.0)
	ok(not G.flag("boss_warned_ww_walker") and not m.in_combat, "from the bench nothing happens (%d steps)" % MapView.hex_dist(w.hex, m.player.hex))
	for x in range(112, 88, -1):
		stand(Vector2i(x, 60)); await wait(0.25)
		if G.flag("boss_warned_ww_walker"): break
	var d := MapView.hex_dist(w.hex, m.player.hex)
	ok(G.flag("boss_warned_ww_walker") and not m.in_combat, "it says halt at %d steps, and does not shoot" % d)
	ok(d > 24, "that is before the line of fire")
	await wait(1.0)
	ok(not m.in_combat, "whoever stands still lives")
	for x in range(m.player.hex.x, 78, -1):
		stand(Vector2i(x, 60)); await wait(0.25)
		if m.in_combat: break
	ok(m.in_combat, "whoever walks on does not (%d steps)" % MapView.hex_dist(w.hex, m.player.hex))
	# with the word, with the armband, when it is relieved or off: nothing
	for how in ["ss_pass", "armband", "ss_relieved", "ss_off"]:
		await begin()
		if how == "armband": G.give("ss_armband")
		else: G.set_flag(how)
		stand(Vector2i(walker().hex.x + 3, walker().hex.y)); await wait(1.5)
		ok(not m.in_combat and not G.flag("boss_warned_ww_walker"), "%s: it lets one come" % how)
		shut()

func word() -> void:
	for w in WEATHERS:
		await begin()
		G.state["weather"] = w
		G.give("ss_armband")
		ok(talk("ww_walker") and node() == "report", "it asks (%s)" % node())
		var k: String = WEATHERS[w]
		G.state["weather"] = w
		ok(to_word(k, "pass"), "%s is the word when it is %s" % [k, w])
		ok(G.flag("ss_pass") and G.flag("ss_word_ok"), "one may pass")
		shut()
	await begin()
	G.give("ss_armband"); talk("ww_walker")
	ok(to_word("rain", "wrong"), "a wrong word"); ok(not m.in_combat, "it asks again")
	gs.close_window(); talk("ww_walker"); ok(node() == "again", "and remembers that it has asked (%s)" % node())
	ok(to_word("rain", "shot"), "a second wrong word"); path(["[Get down!]"]); await wait(0.5)
	ok(m.in_combat and G.hostile_to_player("sued7"), "and then it shoots, armband or no armband")
	shut()
	await begin()
	use_prop("ss_phone"); ok(gs.window_name == "dialogue" and node() == "first", "the telephone rings below (%s)" % node())
	ok(to_word("overcast", "ok"), "and takes the word as well"); ok(G.flag("ss_pass"), "one may pass")
	gs.close_window(); stand(Vector2i(walker().hex.x + 4, walker().hex.y)); await wait(1.5); ok(not m.in_combat, "and it lets one come")
	shut()

func to_word(k: String, node_: String) -> bool:
	## Gives the answer that stands for weather k; it has to lead to node_.
	for e in (gs.window._cur if gs.window != null and gs.window_name == "dialogue" else []):
		if bool(e[2]) and String(e[0]["text"]).to_lower().contains({"clear": "clear", "overcast": "overcast", "fog": "fog", "rain": "rain", "snow": "snow", "dust": "ash and dust"}[k]):
			gs.window._choose(e[0], int(e[1]))
			return node() == node_
	return false

func below() -> void:
	await begin()
	G.give("crowbar"); use_prop("ss_drain"); await wait(1.0); m = gs.map
	ok(m.id == POST, "the crowbar opens the drain (%s)" % m.id)
	for x in ["ss_lurk_1", "ss_lurk_2", "ss_bot"]: kill(x)
	use_prop("ss_log"); gs.close_window()
	ok(G.flag("ss_word_known") and stage("ss_watch") == 20, "the logbook says it (%d)" % stage("ss_watch"))
	G.give("tool_kit"); G.player["skill_pts"]["engineering"] = 200
	use_prop("ss_hoist_low"); ok(bool(G.flag("ss_belt")), "the chain is jammed")
	use_prop("ss_power"); ok(bool(G.flag("ss_power_off")), "the ring is dark")
	G.set_flag("ss_sand")
	await to_map(YARD, "from_post")
	var b = m.ext["boss"]
	var w = walker()
	G.start_combat("sued7"); await wait(0.5)
	ok(m.in_combat, "it fights")
	ok(int(w.c["hp"]) <= int(0.72 * Rules.max_hp(w.c)) + 1, "it begins with less (%d of %d)" % [int(w.c["hp"]), Rules.max_hp(w.c)])
	var no: Array = b.state(w).get("no", [])
	ok(["barrage", "stomp", "charge"].all(func(x): return no.has(x)), "no barrage, no stomp, no charge (%s)" % str(no))
	shut()
	await begin("from_post")
	ok(m.props.has("ss_hoist"), "the upper landing stands in the meadow")
	G.give("tool_kit"); G.give("ss_armband"); use_prop("ss_hoist"); ok(bool(G.flag("ss_belt")), "and can be jammed there too")
	shut()

func ends() -> void:
	# relieved
	await begin()
	G.give("ss_relief_card"); G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.quest_set("ss_watch", 20)
	var xp := int(G.player["xp"]) + 100000 * int(G.player["level"])
	talk("ww_walker"); ok(node() == "hub", "it knows one (%s)" % node())
	to(["relief", "relieved"]); await wait(0.5)
	ok(has("u_right_of_way") == 1, "it hands in its left gun (%d)" % has("u_right_of_way"))
	ok(has("ss_relief_card") == 0 and stage("ss_watch") == 100 and G.quest_done("ss_watch"), "the watch is over (%d)" % stage("ss_watch"))
	ok(int(G.player["xp"]) + 100000 * int(G.player["level"]) > xp, "that was worth something")
	to(["free", "off", "off2", "end"]); await wait(0.5)
	ok(has("u_right_of_way") == 1, "and only one gun")
	ok(m.ext["boss"].pending(walker()).is_empty() and not m.in_combat, "nobody fights")
	shut()
	# every other way to say it
	for how in ["bs_countersign", "commander_relieved", "ss_word_known", "talk"]:
		await begin()
		G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.player["skill_pts"]["persuasion"] = 200
		if how == "bs_countersign": G.give(how)
		elif how != "talk": G.set_flag(how)
		talk("ww_walker"); to(["relief"])
		var opt := {"bs_countersign": "[Hold up General Stahl", "commander_relieved": "General Stahl has been", "ss_word_known": "Sergeant Ammann wrote", "talk": "There is no Southern Line"}
		path([opt[how]])
		if how == "ss_word_known" and node() == "how": to(["relieved"])
		ok(bool(G.flag("ss_relieved")) or node() == "relief_no", "%s: %s" % [how, node()])
		shut()
	# what stands there three days later
	G.set_flag("ss_relieved"); G.set_flag("ss_day", G.day()); G.state["time"] = int(G.state["time"]) + 4 * 1440
	await to_map(YARD)
	ok(m.actor_by_id("ss_cook") != null and walker() != null, "a kitchen stands at the crossroads, and it is still there")
	talk("ss_cook"); path(["What have you got?"]); await wait(0.3); ok(gs.window_name == "barter", "and sells soup (%s)" % gs.window_name); shut()
	# shot
	await begin()
	G.quest_set("ss_watch", 10)
	G.start_combat("sued7"); await wait(0.5); m.combat.kill(walker(), m.player); await wait(2.5)
	ok(bool(G.flag("dead_ww_walker")) and has("u_right_of_way") == 1, "its left gun lies in the grass (%d)" % has("u_right_of_way"))
	ok(stage("ss_watch") == 110, "nobody relieved it (%d)" % stage("ss_watch"))
	shut()
	talk("ss_theres"); ok(node() == "dead", "she has heard it (%s)" % node()); shut()
	G.state["time"] = int(G.state["time"]) + 4 * 1440; await to_map(YARD)
	ok(m.actor_by_id("ss_harke_b") != null and m.actor_by_id("ss_cook") == null and m.actor_by_id("ss_harke") == null, "Harke cuts up what is left")
	# the red ring
	await begin()
	G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.player["skill_pts"]["engineering"] = 300; G.quest_set("ss_watch", 10)
	talk("ww_walker")
	for i in 12:
		to(["hatch"]) if visible().any(func(t): return String(t).contains("red ring")) else null
		if node() != "hub": break
	if node() == "hatch": to(["hatch2", "end"])
	await wait(0.5)
	ok(bool(G.flag("ss_off")) and has("u_right_of_way") == 1 and stage("ss_watch") == 110, "switched off (%s, %d guns, %d)" % [G.flag("ss_off"), has("u_right_of_way"), stage("ss_watch")])
	talk("ww_walker"); ok(node() == "still", "it says nothing any more (%s)" % node()); shut()

func jobs() -> void:
	await begin()
	talk("ss_theres"); to(["oil", "martin", "hub", "serve"]); path(["I won't."]); ok(has("ss_armband") == 1 and has("ss_grease_tin") == 1 and stage("ss_sunday") == 10, "armband and tin (%d)" % stage("ss_sunday"))
	shut(); talk("ss_korbin"); to(["why", "quest", "end"]); ok(stage("ss_watch") == 10 and has("crowbar") == 1, "the book is wanted")
	shut(); talk("ss_harke"); to(["cut", "offer"]); path(["Four hundred. And give me"]); ok(stage("ss_iron") == 10 and has("ss_sand_tin") == 1, "the other tin")
	shut(); stand(Vector2i(walker().hex.x + 3, walker().hex.y)); await wait(1.2); ok(not m.in_combat, "with the armband it lets one come")
	talk("ww_walker"); G.state["weather"] = "overcast"; to_word("overcast", "pass"); to(["hub", "grease", "named", "hub"]); ok(stage("ss_sunday") == 20 and has("ss_grease_tin") == 0, "served (%d)" % stage("ss_sunday"))
	shut(); talk("ss_theres"); ok(node() == "served", "she has watched (%s)" % node()); to(["names", "end"]); ok(G.quest_done("ss_sunday") and has("gw_honey") == 2, "honey")
	G.set_flag("ss_word_known"); G.quest_set("ss_watch", 20)
	shut(); talk("ss_theres"); to(["word", "word2", "word3", "hub", "want"]); ok(stage("ss_watch") == 30, "she knows (%d)" % stage("ss_watch"))
	shut(); talk("ss_korbin"); to(["word2", "word3", "word4", "end"]); ok(bool(G.flag("ss_told_korbin")), "he knows")
	G.set_flag("ss_relieved"); await wait(0.3); var c := coins()
	shut(); talk("ss_harke"); ok(node() == "tanks", "then the tanks (%s)" % node()); to(["end"]); ok(coins() == c + 150 and G.quest_done("ss_iron"), "a hundred and fifty for the tanks")
	shut(); talk("ss_theres"); ok(node() == "rel", "she has seen it stop (%s)" % node()); shut()
	await begin(); G.quest_set("ss_iron", 10); G.set_flag("dead_ww_walker"); c = coins()
	talk("ss_harke"); ok(node() == "pay", "and four hundred for the other thing (%s)" % node()); to(["end"]); ok(coins() == c + 400, "paid")
	shut()

func path_to_end(but: String) -> void:
	## Takes the option that ends the talk and is not the one that begins with `but`.
	for e in gs.window._cur:
		if String(e[0]["to"]) == "end" and not String(e[0]["text"]).contains(but): gs.window._choose(e[0], int(e[1])); return
	ok(false, "no way out but " + but)

func home_part() -> void:
	await begin()
	G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.set_flag("ss_relieved"); await wait(0.3)
	talk("ww_walker"); ok(node() == "free", "it is at a loss (%s)" % node())
	ok(not visible().any(func(t): return String(t).contains("Signal Box North")), "nobody is sent to a house one does not have")
	to(["theres", "end"]); await wait(1.5); m = gs.map
	ok(bool(G.flag("ss_theres_home")) and walker() == null, "it has gone over to her")
	ok(m.actors.any(func(a): return String(a.c.get("tpl", a.c.get("template", ""))) == "ss_walker_calm" or String(a.c.get("sprite", "")) == "tp_warwalker"), "and stands beside the bench")
	talk("ss_theres"); ok(node() == "home", "she is content (%s)" % node()); shut()
	await begin()
	G.set_flag("hm_ott_done"); G.home_own("sbn", "given"); HomesT.state("sbn")["next"] = int(G.state["time"]) + 90000000
	var d := HomesT.defence("sbn")
	G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.set_flag("ss_relieved"); await wait(0.3)
	talk("ww_walker"); to(["gate", "end"]); await wait(1.5); m = gs.map
	ok(bool(G.flag("ss_home")) and walker() == null, "it has gone north")
	ok(HomesT.defence("sbn") == d + 9, "the gate is worth nine more (%d, was %d)" % [HomesT.defence("sbn"), d])
	await to_map("stellwerk_nord")
	var a = m.actor_by_id("ss_seven_home")
	if ok(a != null, "it stands at the gate"):
		talk("ss_seven_home"); ok(gs.window_name == "dialogue" and node() == "a", "and says good morning"); shut()
		ok(way(Vector2i(31, 50), Vector2i(31, 42)), "and is not in the way")
		HomesT.state("sbn")["raid"] = {"at": int(G.state["time"]) + 1, "who": "the Nine Hooks", "party": ["raider_scav", "raider_gunner"], "told": true}
		G.pass_time(2); G.home_alarm(); await wait(0.5)
		G.set_hostile("hm_raid"); G.start_combat("hm_raid"); await wait(0.8)
		ok(m.in_combat and m.combat.order.has(a), "it fights at one's side"); shut()

func saved_part() -> void:
	await begin()
	G.set_flag("ss_word_ok"); G.set_flag("ss_pass"); G.set_flag("ss_relieved"); await wait(0.5)
	ok(has("u_right_of_way") == 1, "one gun")
	G.save_game("t_sued"); ok(G.load_game("t_sued"), "it loads")
	await gs.enter_map(String(G.state["map"]), "")
	for i in 5: await get_tree().process_frame
	m = gs.map; stand(Vector2i(walker().hex.x + 3, walker().hex.y)); await wait(1.5)
	ok(not m.in_combat and has("u_right_of_way") == 1, "still relieved, still one gun (%d)" % has("u_right_of_way"))
	talk("ww_walker"); ok(node() == "free", "and still at a loss (%s)" % node()); shut()
	if G.has_method("delete_save"): G.delete_save("t_sued")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("SUED")
	for p in [["words", words], ["line", line], ["word", word], ["below", below], ["ends", ends], ["jobs", jobs], ["home", home_part], ["saved", saved_part]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("SUED %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
