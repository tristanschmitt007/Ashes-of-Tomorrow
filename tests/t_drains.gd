extends "res://tests/t_wrackhafen.gd"
## The drains under five towns (tools/maps/drains_*.py, scripts/systems/undertown.gd, scripts/world/ext/voices.gd), headless:
##   godot --headless --path . -- --test=t_drains
## Parts (environment DR=kit,dreistrom,...; several runs side by side are fine):
## kit         every dialogue is walked; the cover lies in every street, in the open and always on the same spot; down and back up
## dreistrom   Fourteen to Thirteen: the gate broken, the bell, the bell and the nine names, sold
## hradek      The Sixth Verse: sung, killed, left singing; the choir is louder close by and stops
## salzthron   Three Hundred and Twelve: out by the grate, article four, handed over; figures that stand elsewhere the next time
## dijkfort    Forty Steps a Minute: the pump, the debts, the sluice with and without a warning
## kingsyard   Ninety-Nine: by hand, burnt, sold to the King, frozen out
const Under = preload("res://scripts/systems/undertown.gd")
const Sites3 = preload("res://scripts/systems/sites.gd")
const WHERE := {"dreistrom": ["du_", "du_votes"], "hradek": ["hr_", "hr_sixth"], "salzthron": ["sa_", "sa_count"], "dijkfort_zeven": ["wc_", "wc_steps"], "kingsyard": ["ap_", "ap_ninety"]}

func town_data() -> void:
	for loc in WHERE:
		var n := 0
		for d in DB.dialogues:
			if not String(d).begins_with(WHERE[loc][0]): continue
			n += 1
			var dl: Dictionary = DB.dialogues[d]
			for s in dl["start"]:
				if s.has("if"): ev(s["if"], d + " start")
			for k in dl["nodes"]:
				var t = dl["nodes"][k].get("text", "")
				if t is Array:
					for v in t:
						if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
				for o in dl["nodes"][k].get("options", []):
					if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
					ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
					if o.has("fail"): ok(dl["nodes"].has(o["fail"]), "%s/%s fails to %s" % [d, k, o["fail"]])
		ok(n >= 5, "%s speaks (%d dialogues)" % [loc, n])
		ok(DB.quests.has(WHERE[loc][1]) and String(DB.quests[WHERE[loc][1]].get("loc", "")) == loc, "%s has a quest of its own" % loc)
		for a in DB.map(Under.conf(loc)["map"]).get("actors", []):
			var dlg := String(a.get("dialogue", DB.actors.get(String(a.get("tpl", "")), {}).get("dialogue", "")))
			if dlg != "": ok(DB.dialogues.has(dlg), "%s speaks (%s)" % [a["id"], dlg])

func settled() -> void:
	## After an effect that leads somewhere: the map that is there then.
	await wait(0.5)
	for i in 4: await get_tree().process_frame
	while gs.map == null or gs.map.player == null: await get_tree().process_frame
	gs.close_window()
	m = gs.map

func doors() -> void:
	for p in m.props:
		if m.props[p]["def"].has("door"): m.set_blocked(at(p), false)

func down(loc: String, h := 12.0) -> void:
	G.state["time"] = (3.0 * 24.0 + h) * 60.0
	await go(String(Under.conf(loc)["map"]), "ladder")

func slay(id: String) -> void:
	var a = m.actor_by_id(id)
	if ok(a != null, id + " is there"): m.combat.kill(a, m.player)

# ---------------------------------------------------------------- down and up again
func kit_check() -> void:
	for loc in WHERE:
		var c: Dictionary = Under.conf(loc)
		await new_game("eisenheim")
		G.discover(loc)
		var mid := String(Sites3.prepare(loc))
		ok(Under.loc_of(c["map"]) == loc, "%s lies under %s" % [c["map"], loc])
		await go(mid)
		if not ok(m.props.has("under_way"), "%s has a cover in the street" % loc): continue
		var t := at("under_way")
		var core: Array = m.def["core"]
		ok(Rect2i(int(core[0]), int(core[1]), int(core[2]), int(core[3])).has_point(t), "  in the middle of the town %s" % str(t))
		ok(not m.is_blocked(t), "  in the open")
		doors()
		reach("under_way")
		var first := t
		await go("eisenheim")
		await go(mid)
		ok(m.props.has("under_way") and at("under_way") == first, "  on the same spot the next time")
		stand(first + Vector2i(1, 1))
		use_prop("under_way")
		await settled()
		ok(m.id == c["map"], "  down: %s" % m.id)
		ok(MapView.hex_dist(m.player.hex, Vector2i(int(m.def["spawns"][c["spawn"]][0]), int(m.def["spawns"][c["spawn"]][1]))) <= 2, "  at the foot of the ladder")
		ok(m.is_sewer(), "  and it is a drain: drops, mist, stone kerbs")
		doors()
		for a in m.actors:
			if a != m.player: reach(a.id)
		for p in m.props:
			var d: Dictionary = m.props[p]["def"]
			if d.has("dialogue") or d.has("container"): reach(p)
		for p in m.props:
			if String(m.props[p]["def"].get("to", "")).ends_with(":under"):
				stand(at(p) + Vector2i(0, 1))
				use_prop(p)
				break
		await settled()
		ok(m.id == mid and MapView.hex_dist(m.player.hex, first) <= 3, "  and up again, beside the cover (%s %s)" % [m.id, str(m.player.hex)])

# ---------------------------------------------------------------- Dreistrom
func dreistrom() -> void:
	for how in ["break", "bell", "names", "sold"]:
		await new_game("eisenheim", {"STR": 9, "PER": 8}, {"persuasion": 120, "engineering": 120}, 0)
		await down("dreistrom")
		talk("du_odile")
		to(["wiped", "coats", "vote", "fahl", "done10", "end"])
		ok(stage("du_votes") == 10, "the Lower Council has voted (%s)" % how)
		if how == "break":
			use_prop("du_gate")
			to(["cut", "end"])
			ok(stage("du_votes") == 100, "  the gate will never open again")
			talk("du_odile")
			to(["got", "end"])
			ok(G.has_item("du_gully") and G.money() == 60, "  a hook and sixty tokens")
			continue
		talk("du_fahl")
		to(["people", "nine", "threw"])
		if how == "sold":
			to(["sell", "turn", "end"])
			await settled()
			ok(stage("du_votes") == 120 and G.money() == 200 and m.actor_by_id("du_odile") == null and m.actor_by_id("du_kid1") == null, "  two hundred tokens, and nobody there")
			ok(m.props.has("du_shrine_x") and not m.props.has("du_shrine"), "  only what was screwed to the wall")
			talk("du_fahl")
			ok(node() == "sold", "  Fahl had thought that it would be quieter")
			gs.close_window()
			continue
		to(["article", "find", "end"])
		ok(stage("du_votes") == 20, "  article four")
		G.add_item(G.player, G.make_item("du_bell", 1))
		G.quest_set("du_votes", 30)
		if how == "names":
			talk("du_odile")
			to(["nine", "hub", "end"])
		talk("du_fahl")
		to(["desk", "hang"])
		to(["write" if how == "names" else "fine", "end"])
		ok(stage("du_votes") == (105 if how == "names" else 110), "  the signal shall be given")
		await down("dreistrom")
		ok(m.props.has("du_bell_hung"), "  the bell hangs")
		talk("du_odile")
		to(["got", "end"])
		ok(G.has_item("du_gully"), "  the Gully Hook")

# ---------------------------------------------------------------- Hradek
func hradek() -> void:
	for how in ["sung", "killed", "left"]:
		await new_game("eisenheim", {"STR": 9}, {"persuasion": 120}, 0)
		await down("hradek", 21.0)
		ok(m.actor_by_id("hr_bozena") == null and m.actor_by_id("hr_vitek") != null, "at nine in the evening only the night shift is left")
		await down("hradek")
		ok(m.actor_by_id("hr_bozena") != null, "by day the others are there")
		var v = m.ext["voices"].list[0]
		stand(Vector2i(10, 10))
		var far: float = m.ext["voices"].loud(v)
		stand(Vector2i(64, 24))
		ok(m.ext["voices"].loud(v) > far + 8.0 and v["on"], "the singing gets louder towards tun nine (%.0f, %.0f dB)" % [far, m.ext["voices"].loud(v)])
		ok(load("res://assets/audio/sfx/dr_choir.ogg") != null and load("res://assets/audio/sfx/dr_last.ogg") != null, "the choir has a voice")
		talk("hr_radka")
		to(["job", "take", "end"])
		ok(stage("hr_sixth") == 10, "Radka Holub asks (%s)" % how)
		if how == "left":
			talk("hr_bozena")
			to(["nine", "end"])
			talk("hr_radka")
			to(["best", "wall", "keep", "end"])
			ok(stage("hr_sixth") == 120 and G.money() == 120 and not G.flag("hr_quiet"), "  tun nine likes it")
			talk("hr_vitek")
			ok(node() == "happy", "  Vitek sings along")
			gs.close_window()
			continue
		stand(Vector2i(65, 26))
		G.give("crowbar", 1, true)
		use_prop("hr_brick")
		to(["through", "end"])
		await settled()
		ok(G.flag("hr_open") and m.props.has("hr_gap") and not m.props.has("hr_brick"), "  through the fortnight's wall")
		ok(way(m.player.hex, Vector2i(65, 24)), "  and one can go back")
		talk("hr_bride")
		to(["chair", "end"])
		ok(stage("hr_sixth") == 20, "  they know five verses")
		ok(not m.actor_by_id("hr_bride").hostile_now, "  nobody is angry")
		if how == "sung":
			G.add_item(G.player, G.make_item("hr_page", 1))
			G.quest_set("hr_sixth", 30)
			talk("hr_bride")
			to(["sing", "end6", "end"])
			await settled()
			ok(stage("hr_sixth") == 100 and G.flag("hr_quiet") and m.actor_by_id("hr_bride") == null and m.actor_by_id("hr_guest3") == null, "  the sixth verse, and they have sat down")
			await wait(1.2)
			ok(not m.ext["voices"].list[0]["on"], "  it is quiet")
			use_prop("hr_cake")
			ok(not G.state["hostile"].get("hr_wedding", false), "  now one may cut the cake")
			gs.close_window()
		else:
			use_prop("hr_cake")
			gs.close_window()
			ok(G.state["hostile"].get("hr_wedding", false), "  nobody cuts the cake before the song is over")
			for a in m.actors.duplicate():
				if String(a.id) in ["hr_bride", "hr_groom"] or String(a.id).begins_with("hr_guest"): m.combat.kill(a, m.player)
			ok(stage("hr_sixth") == 110 and G.flag("hr_quiet"), "  killed, in the second verse")
		await down("hradek")
		talk("hr_radka")
		to(["paid" if how == "sung" else "paid2", "end"])
		ok(G.money() >= 180, "  a hundred and eighty tokens")

# ---------------------------------------------------------------- Salzthron
func salzthron() -> void:
	for how in ["out", "law", "told"]:
		await new_game("eisenheim", {"PER": 8}, {"persuasion": 120}, 0)
		await down("salzthron")
		var a1: Array = m.props.keys().filter(func(p): return String(m.props[p]["def"].get("prop", "")).begins_with("dr_man_")).map(func(p): return at(p))
		await down("salzthron")
		var a2: Array = m.props.keys().filter(func(p): return String(m.props[p]["def"].get("prop", "")).begins_with("dr_man_")).map(func(p): return at(p))
		ok(a1.size() >= 24 and a1 != a2, "%d figures, and not all of them where they were" % a1.size())
		ok(m.actor_by_id("sa_tilla") != null and m.actor_by_id("sa_tilla")._body.material != null, "one of them is white, but not of salt")
		talk("sa_wendelin")
		to(["what", "now", "yes", "end"])
		ok(stage("sa_count") == 10 and G.has_item("sa_sandwich"), "three hundred and twelve (%s)" % how)
		talk("sa_tilla")
		to(["cheese", "who", "stay", "go", "end"])
		ok(stage("sa_count") == 20 and not G.has_item("sa_sandwich"), "  one too many, and she likes cheese")
		if how == "out":
			talk("sa_tilla")
			ok(not has_way("run"), "  not while the grate is shut")
			gs.close_window()
			G.add_item(G.player, G.make_item("sa_key", 1))
			talk("sa_tilla")
			to(["run", "end"])
			await settled()
			ok(stage("sa_count") == 100 and m.actor_by_id("sa_tilla") == null, "  she has run")
			talk("sa_wendelin")
			to(["ok", "end"])
			ok(G.count_item(G.player, "sa_sandwich") == 5 and G.money() == 90, "  mice, and a week of sandwiches")
		elif how == "law":
			talk("sa_wendelin")
			to(["law", "days", "end"])
			ok(G.has_item("sa_sum"), "  a sum")
			talk("sa_kern")
			to(["page", "page2", "ninety", "end"])
			await settled()
			ok(stage("sa_count") == 105 and G.has_item("sa_petition") and m.props.has("sa_father") == false, "  settled out of court: nobody stands there any more")
		else:
			talk("sa_wendelin")
			to(["tell", "end"])
			await settled()
			ok(stage("sa_count") == 110 and G.money() == 150 and m.props.has("sa_312") and m.actor_by_id("sa_tilla") == null, "  it is all quite correct")

# ---------------------------------------------------------------- Dijkfort Zeven
func dijkfort() -> void:
	for how in ["pump", "buy", "warned", "blind"]:
		await new_game("eisenheim", {}, {"engineering": 120}, 400 if how == "buy" else 0)
		await down("dijkfort_zeven")
		ok(m.ext["voices"].list.size() == 2 and m.ext["voices"].list[0]["on"] and not m.ext["voices"].list[1]["on"], "the wheels are turning, the pump is not (%s)" % how)
		talk("wc_hille")
		to(["what", "howlong", "could", "go", "end"])
		ok(stage("wc_steps") == 10, "  forty steps a minute")
		if how == "pump":
			G.add_item(G.player, G.make_item("wc_valve", 1))
			stand(Vector2i(58, 11))
			use_prop("wc_engine")
			to(["fit", "end"])
			await settled()
			ok(stage("wc_steps") == 30 and G.flag("wc_pump") and not G.has_item("wc_valve"), "  twenty-three strokes")
			talk("wc_ruurd")
			to(["free", "end"])
			await settled()
			ok(stage("wc_steps") == 100 and m.actor_by_id("wc_hille") == null and m.actor_by_id("wc_tr0") == null, "  the wheels are empty")
			talk("wc_ruurd")
			to(["got", "end"])
			ok(G.has_item("wc_boots") and G.money() == 110, "  he has slept")
		elif how == "buy":
			talk("wc_ruurd")
			to(["people", "buy", "paid", "tread", "end"])
			await settled()
			ok(stage("wc_steps") == 105 and G.money() == 70, "  three hundred and thirty tokens")
			talk("wc_ruurd")
			ok(node() == "bought", "  eleven new folders")
			gs.close_window()
		else:
			if how == "warned":
				talk("wc_hille")
				to(["ready", "hub", "end"])
			use_prop("wc_sluice")
			ok(has_way("open") == (how == "warned") and has_way("blind") == (how == "blind"), "  one knows what one is doing")
			to(["open" if how == "warned" else "blind", "end"])
			await settled()
			ok(stage("wc_steps") == (110 if how == "warned" else 115), "  the sea comes in")
			ok(m.floor_type[18 * m.w + 7] != "water" and m.floor_type[13 * m.w + 30] == "water", "  the casemates are under water")
			ok(way(m.player.hex, Vector2i(69, 44)), "  the stairs to the dyke are dry")
			await down("dijkfort_zeven")
			ok(m.actor_by_id("wc_ruurd") == null and not way(m.player.hex, Vector2i(34, 12)), "  below nobody gets any further")

# ---------------------------------------------------------------- Kingsyard
func kingsyard() -> void:
	for how in ["hand", "burn", "king", "cold"]:
		await new_game("eisenheim", {"PER": 8}, {"engineering": 120, "persuasion": 120}, 0)
		await down("kingsyard")
		talk("ap_grete")
		to(["living", "slate", "take", "end"])
		ok(stage("ap_ninety") == 10, "number ninety-nine (%s)" % how)
		ok(m.ext["fire"].count() >= 3, "  the clinker glows (%d)" % m.ext["fire"].count())
		if how == "hand":
			slay("ap_brood")
			ok(stage("ap_ninety") == 105, "  by hand")
		elif how == "burn":
			use_prop("ap_edge")
			ok(node() == "look", "  a finger deep does not burn")
			gs.close_window()
			use_prop("ap_sep")
			to(["close", "end"])
			ok(G.flag("ap_shut"), "  the separator is shut for a night")
			use_prop("ap_edge")
			to(["burn", "end"])
			await settled()
			ok(stage("ap_ninety") == 100 and m.actor_by_id("ap_brood") == null and m.ext["fire"].count() >= 8, "  it burns, blue on top (%d flames)" % m.ext["fire"].count())
		elif how == "king":
			talk("ap_lohe")
			to(["ash", "bath", "hub", "oil", "hub", "end"])
			use_prop("ap_sep")
			to(["sell", "end"])
			await settled()
			ok(stage("ap_ninety") == 110 and G.money() == 250 and m.actor_by_id("ap_grete") == null and m.actor_by_id("ap_kingman") != null, "  the King's oil")
			continue
		else:
			use_prop("ap_box")
			gs.close_window()
			ok(G.flag("ap_warm"), "  they like it warm")
			talk("ap_lohe")
			to(["ash", "hatch", "scale", "end"])
			await settled()
			ok(stage("ap_ninety") == 120 and m.actor_by_id("ap_brood") == null and m.ext["fire"].count() == 0, "  a cold night, and they have moved out")
		await down("kingsyard")
		talk("ap_grete")
		to(["got", "end"])
		ok(G.has_item("ap_plate") and G.money() == 60, "  the number plate")

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("DR")
	if only == "" or only.split(",").has("kit"): town_data()
	for p in [["kit", kit_check], ["dreistrom", dreistrom], ["hradek", hradek], ["salzthron", salzthron], ["dijkfort", dijkfort], ["kingsyard", kingsyard]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("DRAINS %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
