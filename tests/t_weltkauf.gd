extends "res://tests/t_kaltwasser.gd"
## The Weltkauf (tools/maps/weltkauf*.py, scripts/world/ext/patrol.gd, display.gd, tannoy.gd, halls.gd), headless:  godot --headless --path . -- --test=t_weltkauf
## Parts (environment WK=words,mall,...; several runs side by side are fine):
## words   every dialogue is walked; quests, items, actors; the five maps belong to one place
## mall    who and what one needs can be reached on foot; the way round: outside, level P, strong room, office
## alive   the robbers walk their round, the dummies only when nobody looks, the loudspeaker speaks, every hall has its own light
## flat    One Show Room, two couples: four ends          tins    the cold store: two ways in, three ends
## kids    a birthday, its bear and its borders           small   the dummies' switch, Rosa and Lorenz, the plants
## deck    a ticket, the yellow Komet, the strong room, the van
## ninety  the Bargain Hunters: met, talked away, sent to the peaches, killed
## gates   the last day of the sale: seven ends, and what the place looks like afterwards
const MALL := "weltkauf_mall"
const OUTSIDE := "weltkauf"
const DECK := "weltkauf_deck"
const VAULT := "weltkauf_vault"
const OFFICE := "weltkauf_office"
const WKQ := ["wk_last_day", "wk_flat", "wk_tins", "wk_birthday", "wk_dummies", "wk_advert", "wk_feed", "wk_komet", "wk_reduced"]

func fresh(id := MALL, h := 12.0, skills: Dictionary = {}, attrs: Dictionary = {}, coins := 500) -> void:
	await new_game(OUTSIDE, {"attrs": attrs} if not attrs.is_empty() else {}, skills, coins)
	await there(id, h)

func there(id: String, h := 12.0, day := 3) -> void:
	await clock(h, day, id)
	gs.close_window()
	m = gs.map

func calm() -> void:
	for a in m.actors.duplicate():
		if a.hostile_now and a != m.player: G.remove_actor(a.id)
	await still()

func words() -> void:
	var ours: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/dialogues/weltkauf.json"))
	await new_game(OUTSIDE)
	for d in ours:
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
				for z in [o["to"]] + ([o["fail"]] if o.has("fail") else []):
					seen[z] = true
					ok(z == "end" or dl["nodes"].has(z), "%s/%s leads to %s" % [d, k, z])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])
	ok(ours.size() >= 45, "the place speaks (%d dialogues)" % ours.size())
	for q in WKQ: ok(DB.quests.has(q) and String(DB.quests[q].get("loc", "")) == OUTSIDE, q + " belongs to the Weltkauf")
	for id in [OUTSIDE, MALL, DECK, VAULT, OFFICE]:
		var d: Dictionary = DB.map(id)
		ok(not d.is_empty(), "map " + id)
		for a in d.get("actors", []):
			var tpl: Dictionary = DB.actors.get(String(a["tpl"]), {})
			ok(not tpl.is_empty(), "%s is somebody (%s)" % [a["id"], a["tpl"]])
			var dlg := String(a.get("dialogue", tpl.get("dialogue", "")))
			if dlg != "": ok(DB.dialogues.has(dlg), "%s speaks (%s)" % [a["id"], dlg])
		for p in d.get("props", []):
			if p.has("dialogue"): ok(DB.dialogues.has(p["dialogue"]), "%s/%s speaks" % [id, p["id"]])
			if p.has("if"): ev(p["if"], "%s/%s" % [id, p.get("id", p.get("prop", ""))])
			if p.has("to"): ok(DB.map(String(p["to"]).split(":")[1]) != {}, "%s leads somewhere" % p["id"])
	ok(DB.locations[OUTSIDE].get("map", "") == OUTSIDE, "the place on the world map is the hand-made one")
	for t in ["wk_dummy", "wk_dummy_f", "wk_snapper"]:
		if DB.actors.has(t): ok(String(DB.actors[t]["sprite"]).begins_with("tp_"), "%s has a figure of its own" % t)

func doors() -> void:
	## Every lock has been dealt with.
	for p in m.props:
		if m.props[p]["def"].has("door"): G.unlock(p)

func mall_check() -> void:
	await fresh()
	await calm()
	doors()
	for a in m.actors:
		if a != m.player: reach(a.id)
	needed(["wk_info", "wk_grille", "wk_fuses", "wk_tally_body", "wk_cabin", "wk_bear", "wk_patchdoor", "wk_down"])
	for p in m.props:
		if m.props[p]["def"].has("container"): reach(p)
	# outside
	await there(OUTSIDE)
	await calm()
	needed(["wk_main", "wk_ramp"])
	reach("wk_joost")
	people(["wk_out_ottilie", "wk_out_trude"], false)
	for p in m.props:
		if m.props[p]["def"].has("container"): reach(p)
	# down
	await there(DECK)
	G.set_flag("wk_deck_ok")
	await calm()
	doors()
	needed(["wk_machine", "wk_komet", "wk_van", "wk_vault_shut", "wk_switch", "wk_up"])
	for a in m.actors:
		if a != m.player: reach(a.id)
	# up
	await there(OFFICE)
	doors()
	needed(["wk_desk", "wk_rules", "wk_archive", "wk_haus", "wk_mic"])
	await there(VAULT)
	for p in m.props:
		if m.props[p]["def"].has("container"): reach(p)

func alive_check() -> void:
	await fresh()
	# the robbers really walk
	var P = m.ext.get("patrol")
	ok(P != null and P.list.size() == 2, "two rounds of robbers")
	G.set_hostile("wk_hunters", false)
	stand(Vector2i(60, 79))
	var from := {}
	for id in ["wk_h_a1", "wk_h_a2", "wk_h_b1"]: from[id] = m.actor_by_id(id).hex
	Engine.time_scale = 6.0
	var far := {}
	var apart := 0
	for i in 40:
		await wait(1.0)
		for id in from: far[id] = maxi(int(far.get(id, 0)), MapView.hex_dist(from[id], m.actor_by_id(id).hex))
		apart = maxi(apart, MapView.hex_dist(m.actor_by_id("wk_h_a1").hex, m.actor_by_id("wk_h_a4").hex))
	for id in far: ok(int(far[id]) >= 14, "%s has walked through the mall (%d hexes from where he stood)" % [id, far[id]])
	ok(apart <= 16, "  and they keep together (%d)" % apart)
	Engine.time_scale = 1.0
	# the dummies
	var D = m.ext.get("display")
	ok(D != null and D.list.size() == 6, "six dummies that can walk (%d)" % (D.list.size() if D != null else 0))
	var a = m.actor_by_id("wk_dummy2")
	m.player.stop()
	m.player.teleport(m.free_hex_near(a.hex + Vector2i(6, 1)))
	var dir: Vector2 = MapView.hex_center(a.hex) - MapView.hex_center(m.player.hex)
	m.player.facing = posmod(roundi(dir.angle() / (PI / 4.0)), 8)
	var h: Vector2i = a.hex
	await wait(2.5)
	ok(a.hex == h and not m.in_combat, "it stands as long as one looks")
	var n: int = D.moved
	m.player.facing = posmod(m.player.facing + 4, 8)
	for i in 60:
		await wait(0.1)
		if m.in_combat: break
	ok(D.moved > n or m.in_combat, "it walks as soon as one turns round (%d steps)" % (D.moved - n))
	ok(m.in_combat or MapView.hex_dist(a.hex, m.player.hex) < 6, "  and it comes nearer")
	if m.in_combat: m.combat.stop()
	# the voice and the light
	await there(MALL)
	var T = m.ext.get("tannoy")
	ok(T != null and T.horns.size() >= 15, "loudspeakers everywhere (%d)" % (T.horns.size() if T != null else 0))
	var said := {}
	for i in 30: said[T.pick()] = true
	ok(said.size() >= 8, "  which do not say the same all the time (%d lines)" % said.size())
	for l in said: ok(not String(l).contains("Ottilie"), "  nobody else speaks yet")
	var H = m.ext.get("halls")
	stand(Vector2i(28, 104))
	await wait(0.3)
	var dark: Color = H._want()
	stand(Vector2i(160, 120))
	await wait(0.3)
	var glass: Color = H._want()
	ok(glass.get_luminance() > dark.get_luminance() + 0.15, "the garden is light at noon, the hall of the screens is not (%.2f, %.2f)" % [glass.get_luminance(), dark.get_luminance()])
	await there(MALL, 1.0)
	stand(Vector2i(160, 120))
	await wait(0.3)
	ok(m.ext["halls"]._want().get_luminance() < glass.get_luminance() - 0.15, "  and at night it is dark under the glass as well")

# ---------------------------------------------------------------- One Show Room
func flat_check() -> void:
	for how in [["couple", 100], ["torsten", 110]]:
		await fresh()
		tell("wk_ottilie", ["place", "hub", "flat", "hub", "end"])
		ok(stage("wk_flat") == 10, "one show room is free")
		tell("wk_ottilie", ["flat2", how[0], "key", "keyed", "hub", "end"])
		ok(stage("wk_flat") == how[1] and G.has_item("wk_key_home") and G.num("wk_keys") == 1, "%s (%d)" % [how[0], stage("wk_flat")])
	# a second door
	await fresh()
	tell("wk_ottilie", ["live", "flat", "door", "hub", "end"])
	await there(DECK)
	G.set_flag("wk_deck_ok")
	speak("wk_van", ["cough", "end"])
	ok(not G.has_item("wk_door"), "nobody just takes a door")
	tell("wk_kurbel", ["back", "hub", "door", "hub", "end"])
	speak("wk_van", ["take", "end"])
	ok(G.has_item("wk_door"), "a door to carry")
	await there(MALL)
	tell("wk_ottilie", ["flat2", "second", "second2", "hub", "end"])
	ok(stage("wk_flat") == 130 and not G.has_item("wk_door"), "a second door, and two couples")
	# HELGA
	await fresh()
	tell("wk_ottilie", ["live", "flat", "hub", "end"])
	G.give("wk_tagcoat", 1, true)
	tell("wk_ottilie", ["flat2", "coat", "coat2", "end"])
	ok(stage("wk_flat") == 120 and not G.has_item("wk_tagcoat"), "her daughter's coat")

# ---------------------------------------------------------------- the cold store
func tally() -> void:
	G.give("wk_tally", 1, true)

func tins_check() -> void:
	await fresh(MALL, 12.0, {"engineering": 130, "trading": 130})
	tell("wk_basil", ["tins", "yes", "hub", "end"])
	ok(stage("wk_tins") == 10 and G.has_item("wk_cold_key"), "the key of the cold store")
	people(["wk_lodger", "wk_lodger1", "wk_lodger2"])
	speak("wk_fuses", ["light", "end"])
	await still()
	ok(stage("wk_tins") == 20 and G.flag("wk_lodger_gone"), "forty tubes")
	people(["wk_lodger", "wk_lodger1", "wk_lodger2"], false)
	var box = m.props.get("wk_tally_body")
	ok(box != null, "somebody still sits there")
	tally()
	tell("wk_basil", ["tally", "cheap", "key", "hub", "end"])
	ok(stage("wk_tins") == 120 and G.num("wk_keys") == 1 and not G.has_item("wk_tally"), "cheaper tins")
	await there(MALL)
	var signs := 0
	for p in m.props:
		if String(m.props[p]["def"].get("name", "")) == "Today's prices": signs += 1
	ok(signs == 1, "one list of prices hangs there (%d)" % signs)
	for how in [["tell", 100], ["quiet", 110]]:
		await fresh()
		tell("wk_basil", ["tins", "worth", "yes", "hub", "end"])
		tally()
		tell("wk_basil", ["tally", "still", "end"])
		ok(stage("wk_tins") == 10, "as long as it is still in there it is no use")
		await kill("wk_lodger")
		ok(G.flag("wk_lodger_dead"), "it is dead")
		if m.in_combat: m.combat.stop()
		tell("wk_basil", ["tally", how[0], "key", "hub", "end"])
		ok(stage("wk_tins") == how[1], "%s (%d)" % [how[0], stage("wk_tins")])
	# the lodger dead before anybody asked
	await fresh()
	G.set_flag("wk_lodger_dead")
	tell("wk_basil", ["tins", "yes", "hub", "end"])
	ok(stage("wk_tins") == 20, "done before one was asked")

# ---------------------------------------------------------------- the Under-Fourteens
func kids_check() -> void:
	await fresh(MALL, 12.0, {"persuasion": 130}, {"CHA": 9})
	m.player.stop()
	m.player.teleport(m.free_hex_near(Vector2i(92, 112)))
	gs.close_window()
	m.player.teleport(m.free_hex_near(Vector2i(89, 112)))
	m._check_triggers()
	await still()
	ok(node() == "first", "the border: %s" % node())
	gs.close_window()
	talk("wk_bruno")
	risk("lie")
	ok(node() == "lie" and G.flag("wk_border") and stage("wk_birthday") == 10, "twelve, more or less (%s)" % node())
	gs.close_window()
	tell("wk_fritzi", ["place", "fourteen", "age", "age2", "afraid", "bear", "hub", "end"])
	ok(stage("wk_birthday") == 20, "she will be fourteen tomorrow")
	tell("wk_vogel", ["what", "hub", "candles", "hub", "end"])
	ok(G.has_item("wk_candles") and stage("wk_birthday") == 20, "candles")
	tell("wk_isolde", ["ice", "hub", "cake", "caked", "end"])
	ok(G.has_item("wk_cake") and stage("wk_birthday") == 30, "a cake")
	tell("wk_fritzi", ["party", "blow", "end"])
	ok(stage("wk_birthday") == 100 and G.has_item("wk_key_toys") and not G.has_item("wk_cake"), "fourteen")
	await there(MALL)
	people(["wk_fritzi2"])
	people(["wk_fritzi"], false)
	# the bear
	await fresh(MALL, 23.0, {"persuasion": 130}, {"CHA": 9})
	G.set_flag("wk_border")
	G.set_flag("wk_met_fritzi")
	G.quest_set("wk_birthday", 20)
	use_prop("wk_bear")
	ok(node() == "behind", "behind the bear (%s)" % node())
	risk("said")
	gs.close_window()
	ok(G.flag("wk_bear_said"), "the Judge has spoken")
	tell("wk_fritzi", ["party0", "bearsaid", "end"])
	ok(stage("wk_birthday") == 110 and G.has_item("wk_key_toys"), "she may stay")
	# the sixth
	await fresh()
	G.set_flag("wk_met_fritzi")
	G.set_flag("wk_border")
	G.give("wk_cake", 1, true)
	G.give("wk_candles", 1, true)
	G.quest_set("wk_birthday", 30)
	tell("wk_fritzi", ["party", "sixth", "end"])
	ok(stage("wk_birthday") == 120, "the sixth for as long as she likes")
	# the key for nothing
	await fresh(MALL, 12.0, {}, {"CHA": 10})
	G.set_flag("wk_met_fritzi")
	G.quest_set("wk_last_day", 10)
	talk("wk_fritzi")
	to(["key"])
	risk("keychar")
	gs.close_window()
	ok(G.has_item("wk_key_toys"), "the key for a smile")

# ---------------------------------------------------------------- dummies, screens, plants
func small_check() -> void:
	await fresh(MALL, 12.0, {"computing": 130, "persuasion": 130, "survival": 130})
	tell("wk_vogel", ["what", "how", "hub", "end"])
	ok(stage("wk_dummies") == 10, "they walk, she says")
	use_prop("wk_cabin")
	risk("off")
	ok(G.flag("wk_dummies_off"), "EVENING OFF")
	to(["end"])
	await settle_map(MALL)
	people(["wk_dummy0", "wk_dummy5"], false)
	tell("wk_vogel", ["offed", "end"])
	ok(stage("wk_dummies") == 110 and G.has_item("wk_coat_names"), "a coat with names in it")
	# by force
	await fresh()
	G.quest_set("wk_dummies", 10)
	G.set_flag("wk_met_vogel")
	for i in 6:
		await kill("wk_dummy%d" % i)
		if m.in_combat: m.combat.stop()
	ok(G.num("wk_dummies_down") == 6, "six of them (%d)" % G.num("wk_dummies_down"))
	tell("wk_vogel", ["downed", "end"])
	ok(stage("wk_dummies") == 100, "  the other way")
	# Rosa and Lorenz
	await fresh(MALL, 12.0, {"persuasion": 130})
	tell("wk_rosa", ["who", "end"])
	ok(stage("wk_advert") == 10, "a voice in the wall")
	people(["wk_lorenz"])
	people(["wk_lorenz2"], false)
	tell("wk_lorenz", ["ads", "hub", "rosa", "hub", "end"])
	ok(stage("wk_advert") == 20, "he watches one seat")
	G.give("wk_tape_sorry", 1, true)
	tell("wk_lorenz", ["tape", "plug", "end"])
	await still()
	ok(stage("wk_advert") == 100 and G.flag("wk_grille"), "one word")
	people(["wk_lorenz"], false)
	people(["wk_lorenz2"])
	for how in [["sorry", 100], ["lie", 110]]:
		await fresh()
		tell("wk_rosa", ["who", "end"])
		tell("wk_lorenz", ["voice", "building", "hub", "rosa", "hub", "end"])
		tell("wk_rosa", ["wall", "tell", how[0], "end"])
		ok(stage("wk_advert") == how[1], "%s (%d)" % [how[0], stage("wk_advert")])
	# plants
	await fresh(MALL, 12.0, {"survival": 130})
	tell("wk_florian", ["eat", "hub", "end"])
	ok(stage("wk_feed") == 10 and G.hostile_to_player("wk_plants"), "they bite")
	G.give("meat_raw", 5, true)
	tell("wk_florian", ["meat", "end"])
	ok(stage("wk_feed") == 100 and not G.hostile_to_player("wk_plants") and not G.has_item("meat_raw"), "they have eaten")
	await fresh()
	G.quest_set("wk_feed", 10)
	G.set_flag("wk_met_florian")
	for i in 6:
		await kill("wk_snapper%d" % i)
		if m.in_combat: m.combat.stop()
	tell("wk_florian", ["dead", "end"])
	ok(stage("wk_feed") == 110, "or they never eat again")

# ---------------------------------------------------------------- level P
func deck_check() -> void:
	await fresh(DECK)
	speak("wk_machine", ["out", "end"])
	ok(G.flag("wk_ticket"), "a ticket for one Mark")
	talk("wk_v6")
	gs.close_window()
	G.run("dialogue('wk_barrier')")
	await still()
	to(["ticket", "end"])
	ok(G.flag("wk_deck_ok"), "one may pass")
	tell("wk_kurbel", ["back", "komet", "lady", "hub", "end"])
	ok(stage("wk_komet") == 10, "the yellow one")
	await there(MALL)
	speak("wk_info", ["book", "hub", "box", "hub", "end"])
	ok(stage("wk_komet") == 20 and G.has_item("wk_ticket44"), "half a ticket")
	await there(DECK)
	tell("wk_kurbel", ["ticket", "fetch", "sat", "end"])
	ok(stage("wk_komet") == 100 and G.has_item("wk_vault_card") and G.has_item("wk_annegret"), "she has come to fetch it")
	await there(DECK)
	speak("wk_vault_shut", ["card"])
	ok(G.flag("wk_vault_open"), "the strong room")
	await there(DECK)
	ok(m.props.has("wk_vault"), "  which stays open")
	use_prop("wk_vault")
	await settle_map(VAULT)
	await there(MALL)
	speak("wk_info", ["photo", "end"])
	ok(G.flag("wk_anne_home"), "her mother has come")
	# the main switch
	await fresh(DECK)
	G.set_flag("wk_deck_ok")
	G.quest_set("wk_last_day", 30)
	use_prop("wk_switch")
	to(["sure", "off"])
	ok(G.flag("wk_dark") and G.flag("wk_open") and stage("wk_last_day") == 140, "the lever")
	gs.close_window()
	await after("dark")
	# nobody is let in: a fight
	await fresh(DECK, 12.0, {"lockpicking": 130})
	G.run("dialogue('wk_barrier')")
	await still()
	to(["fight", "end"])
	await wait(0.3)
	ok(m.in_combat and G.hostile_to_player("wk_valets"), "or one fights the Valets")

# ---------------------------------------------------------------- the Bargain Hunters
func ninety_check() -> void:
	await fresh(MALL, 12.0, {"persuasion": 130, "trading": 130})
	ok(G.hostile_to_player("wk_hunters"), "they rob on sight")
	tell("wk_ottilie", ["place", "hub", "hunters", "hub", "end"])
	ok(stage("wk_reduced") == 10, "somebody ought to do something")
	talk("wk_ninety")
	risk("peaches")
	to(["end"]) if node() == "peaches" else null
	await settle_map(MALL)
	ok(G.flag("wk_hunters_gone") and G.flag("wk_hunters_eaten") and stage("wk_reduced") == 20, "eight thousand tins")
	people(["wk_ninety", "wk_h_a1", "wk_h_b1"], false)
	tell("wk_ottilie", ["hunted", "hub", "end"])
	ok(stage("wk_reduced") == 100, "nobody came")
	await there(OUTSIDE)
	people(["wk_o1"], false)
	# he goes of his own accord
	await fresh(MALL, 12.0, {"persuasion": 130})
	G.set_flag("wk_lodger_gone")
	talk("wk_ninety")
	risk("leave")
	ok(node() == "leave" and G.flag("wk_hunters_gone"), "a harbour full of sheds (%s)" % node())
	gs.close_window()
	# ninety per cent
	await fresh(MALL, 12.0, {}, {}, 300)
	talk("wk_ninety")
	to(["paid", "end"])
	ok(G.money() == 30 and not G.hostile_to_player("wk_hunters") and G.flag("wk_pass"), "ninety per cent (%d left)" % G.money())
	# dead
	await fresh()
	await kill("wk_ninety")
	if m.in_combat: m.combat.stop()
	ok(stage("wk_reduced") == 20, "or dead (%d)" % stage("wk_reduced"))

# ---------------------------------------------------------------- the last day of the sale
func after(what: String) -> void:
	await there(MALL)
	var open := bool(G.flag("wk_open"))
	people(["wk_ottilie", "wk_gatekeeper", "wk_teacher"], not open)
	people(["wk_basil", "wk_vogel"])
	if what == "dark":
		ok(not m.ext["tannoy"].on(), "nobody speaks any more")
	else:
		var T = m.ext["tannoy"]
		var l := {}
		for i in 20: l[T.pick()] = true
		ok(l.size() >= 1 and not l.has("Dear customers. Today is the last day of the sale. Everything must go."), "the voice says something else (%s)" % str(l.keys()[0]))
	await there(OUTSIDE)
	people(["wk_out_ottilie", "wk_out_emmerich", "wk_out_trude"], open)
	var way_in := 0
	for p in ["wk_main", "wk_main_stay", "wk_main_open", "wk_main_dark"]:
		if m.props.has(p): way_in += 1
	ok(way_in == 1, "one gate, in one state (%d)" % way_in)

func to_office() -> void:
	## In by the gap, two keys, up, through the front office, the director's papers.
	await fresh(MALL, 12.0, {"computing": 130, "science": 130})
	G.run(["quest_set('wk_last_day', 10)", "add_num('wk_keys', 2)"])
	use_prop("wk_grille")
	to(["open"])
	ok(G.flag("wk_grille"), "two keys at once")
	to(["end"])
	await settle_map(OFFICE)
	talk("wk_secretary")
	to(["past", "end"])
	use_prop("wk_haus")
	to(["who", "hub", "gates", "told", "hub"])
	ok(stage("wk_last_day") == 20 and not has_way("decide"), "HAUSMEISTER")
	gs.close_window()
	speak("wk_desk", ["book", "book2", "hub", "letter", "hub", "rules", "hub", "end"])
	ok(stage("wk_last_day") == 30 and G.flag("wk_read_rules"), "three thousand one hundred and eight")

func gates_check() -> void:
	var ends := [["buy", 100], ["rules11", 110], ["strike", 110], ["stay", 120], ["mic1", 130], ["mic2", 131], ["mic3", 132]]
	for e in ends:
		print("   ", e[0])
		await to_office()
		use_prop("wk_haus")
		to(["night", "night2", "decide"])
		match e[0]:
			"buy":
				var c: int = G.money()
				to(["buy", "finale"])
				ok(G.money() == c - 231 and G.has_item("wk_receipt"), "one Mark each")
			"strike":
				risk("strike")
				ok(node() == "strike", "struck off (%s)" % node())
				to(["finale"])
			"rules11": to(["rules11", "finale"])
			"stay": to(["stay_sure", "extend"])
			_: to(["mic", e[0]])
		ok(stage("wk_last_day") == e[1] and G.quest_done("wk_last_day"), "%s (%d)" % [e[0], stage("wk_last_day")])
		gs.close_window()
		await after(e[0])

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("WK")
	for p in [["words", words], ["mall", mall_check], ["alive", alive_check], ["flat", flat_check], ["tins", tins_check], ["kids", kids_check], ["small", small_check], ["deck", deck_check], ["ninety", ninety_check], ["gates", gates_check]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("WELTKAUF %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
