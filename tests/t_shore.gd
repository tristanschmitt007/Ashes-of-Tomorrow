extends "res://tests/t_wrackhafen.gd"
## The beaches (scripts/systems/shore.gd, data/shores.json, tools/maps/shore_in.py), headless:  godot --headless --path . -- --test=t_shore
## Parts (environment SH=near,build,...; several runs side by side are fine):
## near      which points of the world map are a shore, and on which side the sea lies
## build     beaches on all four sides: no error, everything reachable, two ships at least, one bottle, the sea comes and goes; always the same
## world     a click on the sea leads down to the beach; the button; only six beaches are remembered
## inside    into a wreck and out again; its name and log; the dice
## bottles   seven letters on seven beaches
## six       After Six: the truth, the lie, the lie that fails; the last bank lies dry only at low water
## ships     Ships Passed Tonight: turned, put out, left as it is; the lamp goes round at night, and not when it is out
## nine      Nine Days: read out, the drawing, the seam, the port; who is there afterwards
## mine      a sea mine: taken apart, and not
const Shore = preload("res://scripts/systems/shore.gd")
const Sites4 = preload("res://scripts/systems/sites.gd")
const TideT = preload("res://scripts/systems/tide.gd")
const MINE := ["sh_", "bp_", "bw_"]
var coast: Dictionary = {}

func ours(id: String) -> bool:
	for p in MINE: if id.begins_with(p): return true
	return false

func town_data() -> void:
	var n := 0
	for d in DB.dialogues:
		if not ours(String(d)): continue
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
	ok(n >= 20, "the coast speaks (%d dialogues)" % n)
	for q in ["bp_bottles", "sh_six", "sh_ships", "bw_nine"]: ok(DB.quests.has(q), q + " is a quest")

func coasts() -> Dictionary:
	## a few points of the coast for every side, far apart
	if not coast.is_empty(): return coast
	for s in Shore.SIDES: coast[s] = []
	for y in range(8, 560, 11):
		for x in range(8, 1700, 11):
			var v := Vector2(x, y)
			var e := Shore.near(v)
			if e.is_empty(): continue
			var far_off := true
			for o in coast[e["side"]]: if (o as Vector2).distance_to(v) < 60.0: far_off = false
			if far_off: coast[e["side"]].append(v)
	return coast

func near_check() -> void:
	var c := coasts()
	for s in Shore.SIDES: ok(c[s].size() >= 4, "the sea lies to the %s at %d places" % [s, c[s].size()])
	for s in Shore.SIDES:
		for v in (c[s] as Array).slice(0, 6):
			var d: Vector2 = {"n": Vector2(0, -12), "s": Vector2(0, 12), "w": Vector2(-12, 0), "e": Vector2(12, 0)}[s]
			var wet := 0
			var dry := 0
			for k in [0.5, 0.8, 1.0]:
				if Travel.zone_at(v + d * k) == "sea": wet += 1
				if Travel.zone_at(v - d * k) == "sea": dry += 1
			ok(wet >= dry, "  %s: the sea is where the beach says" % str(v))
	ok(Shore.near(Vector2(700, 150)).is_empty() or Travel.zone_at(Vector2(700, 150)) != "sea", "no beach in the middle of the country")
	for v in [Vector2(2, 2)]: ok(Travel.zone_at(v) != "sea" or Shore.near(v).is_empty(), "none in the open sea")

const Travel = preload("res://scripts/systems/travel.gd")

func click_check() -> void:
	## Every click on the sea leads to a beach, wherever one comes from: where the way ends there is land under one's feet, and the sea is near.
	var img := Travel.zone_image()
	var n := 0
	var wet := 0
	var none := 0
	var rock := 0
	var ends := {}
	for from in [Vector2(1200, 300), Vector2(560, 420), Vector2(1020, 760)]:
		ok(Travel.zone_at(from) != "sea", "  %s is a place to start from" % str(from))
		for y in range(10, img.get_height(), 22):
			for x in range(10, img.get_width(), 22):
				var to := Vector2(x, y)
				if Travel.zone_at(to) != "sea": continue
				var stop := Travel.clip_to_land(img, from, to)
				if stop.distance_to(to) <= 1.0: continue
				n += 1
				ends[stop] = true
				var z := Travel.zone_at(stop)
				if z == "sea": wet += 1
				elif Shore.near(stop).is_empty():
					if z == "mountains" or z == "snowfield": rock += 1
					else: none += 1
	print("SHORE clicks %d, ends %d, in the water %d, without a beach %d, rock and ice %d" % [n, ends.size(), wet, none, rock])
	ok(n > 500 and ends.size() > 60, "clicks on the sea: %d, with %d different ends" % [n, ends.size()])
	ok(wet == 0, "none of them ends in the water (%d)" % wet)
	ok(none == 0, "and every one at a beach (%d do not)" % none)
	for v in [Vector2(440, 50), Vector2(950, 50), Vector2(1280, 50)]:      # three that did not (reported from the PC on 1 January)
		var stop := Travel.clip_to_land(img, Vector2(1200, 300), v)
		ok(Travel.zone_at(stop) != "sea" and not Shore.near(stop).is_empty(), "  a click at %s ends at a beach (%s)" % [str(v), str(stop)])
	for v in [Vector2(1066, 256), Vector2(1091, 191), Vector2(1219, 240)]:      # somebody who has saved the game standing there
		ok(not Shore.near(v).is_empty(), "  and from %s one walks onto it too" % str(v))

func sane(def: Dictionary, what: String) -> void:
	var bad: Array = Sites4.check(def)
	ok(bad.is_empty(), "%s: everything can be reached %s" % [what, str(bad.slice(0, 4))])
	ok((def["ships"] as Array).size() >= (0 if what == "The Blackwater" else 1) and float(def.get("surf", 0)) == 1.0 and def.has("tide"), "  %d ships, a tide, and breakers" % def["ships"].size())
	ok((def["tide"]["rows"] as Array).size() == int(def["h"]) and String(def["tide"]["rows"][0]).length() == int(def["w"]), "  the bed of the sea has the size of the map")
	var ids := {}
	var twice: Array = []
	for p in def["props"] + def["actors"]:
		var i := String(p.get("id", ""))
		if i != "" and ids.has(i): twice.append(i)
		ids[i] = true
	ok(twice.is_empty(), "  no name twice %s" % str(twice.slice(0, 5)))
	for p in def["props"]:
		if p.has("prop") and not DB.manifests["props"].has(String(p["prop"])): ok(false, "  there is no picture of %s" % p["prop"])
		if p.has("dialogue"): ok(DB.dialogues.has(String(p["dialogue"])), "  %s speaks" % p["dialogue"])
	for a in def["actors"]: ok(DB.actors.has(String(a["tpl"])), "  %s is somebody" % a["tpl"])

func build_check() -> void:
	await new_game("eisenheim")
	var c := coasts()
	var corks := 0
	var beaches := 0
	for s in Shore.SIDES:
		for v in (c[s] as Array).slice(0, 3):
			var t := Time.get_ticks_msec()
			var id := Shore.prepare(v)
			if not ok(id != "", "a beach at %s" % str(v)): continue
			var ms := Time.get_ticks_msec() - t
			var def: Dictionary = G.state["maps"][id]["def"]
			ok(ms < 1500, "%s %s, made in %d ms" % [id, def["name"], ms])
			sane(def, id)
			var bottles := 0
			for p in def["props"]: if String(p.get("dialogue", "")) == "bp_bottle": bottles += 1
			ok(bottles <= 1, "  never two letters on one beach")
			corks += bottles
			beaches += 1
			ok(Shore.prepare(v) == id, "  the same coast is the same beach")
	ok(corks * 3 >= beaches, "a letter on %d of %d beaches" % [corks, beaches])
	# the same seed gives the same beach
	var v0: Vector2 = c["n"][1]
	var a := Shore.prepare(v0)
	var one := JSON.stringify(G.state["maps"][a]["def"]["props"]).hash()
	G.state["maps"].erase(a)
	Shore.prepare(v0)
	ok(JSON.stringify(G.state["maps"][a]["def"]["props"]).hash() == one, "built a second time it is the same beach")
	# walk about on two of them, high and low water
	for s in ["n", "s"]:
		var id := Shore.prepare(c[s][0])
		await go(id)
		ok(m.id == id and m.ext["tide"] != null, "on the beach %s" % id)
		flow("low")
		await wait(0.3)
		var low := wet_tiles()
		flow("high")
		await wait(0.3)
		var high := wet_tiles()
		ok(high > low + 300, "  the sea covers %d tiles at high water and %d at low" % [high, low])

func flow(what: String) -> void:
	var t := float(G.state["time"])
	G.state["time"] = float(TideT.next_low(t) if what == "low" else TideT.next_high(t))
	m.ext["tide"].tick()

func risk(n: String) -> void:
	## the option that leads there, with a check that may fail
	for e in gs.window._cur:
		if String(e[0]["to"]) == n and bool(e[2]):
			gs.window._choose(e[0], int(e[1]))
			return
	ok(false, "an option to risk: " + n)

func wet_tiles() -> int:
	var t = m.ext["tide"]
	var n := 0
	for y in m.h: for x in m.w: if t.depth(Vector2i(x, y)) > 0.0: n += 1
	return n

func world_check() -> void:
	await new_game("eisenheim")
	var c := coasts()
	var v: Vector2 = c["s"][0]
	var e := Shore.near(v)
	G.state["world_pos"] = [v.x, v.y]
	gs.close_window()
	gs.open_window("worldmap")
	await wait(0.4)
	var w = gs.window
	w._pos = v
	w._refresh()
	for q in [Vector2(440, 50), Vector2(950, 50), Vector2(1280, 50)]:
		w._pos = Vector2(1200, 300)
		ok(w.travel_to(q) and w._to_beach and w._travelling, "a click at %s out on the sea sets off for the beach" % str(q))
		w.stop_travel()
	w._pos = v
	w._refresh()
	ok(w._btn_look.text == "WALK THE BEACH", "by the sea the button says so: %s" % w._btn_look.text)
	ok(w.walk_beach(), "down to the water")
	await settle_map(String(e["id"]))
	ok(m.id == String(e["id"]), "on the beach %s" % m.id)
	# only six are remembered
	var made := 0
	for s in Shore.SIDES:
		for q in (c[s] as Array).slice(0, 3):
			Shore.prepare(q)
			made += 1
	var left := 0
	for k in G.state["maps"]: if String(k).begins_with("shore_") and G.state["maps"][k].has("def"): left += 1
	ok(left <= Shore.KEEP + 1 and made >= 10, "%d beaches made, %d remembered" % [made, left])
	ok(G.state["maps"].has(m.id) and G.state["maps"][m.id].has("def"), "  the one he stands on is among them")

func settle_map(id: String) -> void:
	for i in 200:
		await get_tree().process_frame
		if gs.map != null and gs.map.id == id and gs.map.player != null: break
	await wait(0.2)
	gs.close_window()
	m = gs.map

func inside_check() -> void:
	await new_game("eisenheim")
	var c := coasts()
	var been := {}
	for s in Shore.SIDES:
		for v in c[s]:
			if been.size() >= 3: break
			var id := Shore.prepare(v)
			for i in G.state["maps"][id]["def"]["ships"].size():
				var sh: Dictionary = G.state["maps"][id]["def"]["ships"][i]
				if been.has(sh["k"]) or not DB.has_map("wreck_%s" % sh["k"]): continue
				been[sh["k"]] = true
				await go(id)
				var lad := "sh_ship%d_ladder" % i
				if not ok(m.props.has(lad), "%s (%s) has a way in" % [sh["n"], sh["k"]]): continue
				var t := at(lad)
				stand(t + Vector2i(0, 1) if not m.is_blocked(t + Vector2i(0, 1)) else t + Vector2i(1, 0))
				use_prop(lad)
				var iid := "%s_in%d" % [id, i]
				await settle_map(iid)
				if not ok(m.id == iid, "  climbed in: %s" % m.id): continue
				var txt := JSON.stringify(m.def)
				ok(txt.contains(String(sh["n"])) and not txt.contains("@SHIP") and not txt.contains("@LOG") and not txt.contains("@OUT"), "  her name is in there, and no blank is left open")
				for p in m.props:
					var d: Dictionary = m.props[p]["def"]
					if d.has("container") or d.has("text") or d.has("to"): reach(p)
				var ex: Dictionary = m.def["exits"][0]
				ok(String(ex["to"]) == "map:%s:ship%d" % [id, i], "  the door leads to %s" % ex["to"])
				reach_tile(Vector2i(int(ex["x"]), int(ex["y"])))
				m.player.teleport(Vector2i(int(ex["x"]), int(ex["y"])))
				m._check_triggers()
				await settle_map(id)
				ok(m.id == id and MapView.hex_dist(m.player.hex, t) <= 4, "  and out again beside her (%s %s)" % [str(m.player.hex), str(t)])
	ok(been.size() >= 3, "three kinds of wreck seen from inside: %s" % str(been.keys()))

func reach_tile(t: Vector2i) -> void: ok(way(m.player.hex, t), "  one can walk to the way out")

func bottle() -> String:
	for p in m.props: if String(m.props[p]["def"].get("dialogue", "")) == "bp_bottle": return String(p)
	return ""

func bottles_check() -> void:
	await new_game("eisenheim")
	var c := coasts()
	var n := 0
	var all: Array = []
	for i in 12: for s in Shore.SIDES: if c[s].size() > i: all.append(c[s][i])
	var empty := 0
	for v in all:
		if n == 7: break
		var bid := Shore.prepare(v)
		if not JSON.stringify(G.state["maps"][bid]["def"]["props"]).contains("bp_bottle"):
			empty += 1
			continue
		await go(bid)
		var b := bottle()
		if not ok(b != "", "a bottle on %s" % m.id): continue
		ok(reach(b), "  within reach")
		use_prop(b)
		n += 1
		ok(node() == "l%d" % n, "  letter %d" % n)
		to(["end"])
		await get_tree().process_frame
		ok(int(G.num("bp_n")) == n and (not m.props.has(b) or bottle() == ""), "  put with the others (%d)" % int(G.num("bp_n")))
		ok(stage("bp_bottles") == (100 if n == 7 else 10), "  quest at %d" % stage("bp_bottles"))
	ok(n == 7, "seven letters on %d beaches" % (n + empty))
	for v in all.slice(20):
		var bid := Shore.prepare(v)
		if not JSON.stringify(G.state["maps"][bid]["def"]["props"]).contains("bp_bottle"): continue
		await go(bid)
		ok(bottle() == "", "no eighth one")
		break
	ok(G.state["known"].has("platform_nordstern") if G.state.has("known") else true, "the platform is on the map")

func place(loc: String, h := 12.0) -> void:
	G.discover(loc)
	G.state["time"] = (3.0 * 24.0 + h) * 60.0
	await go(String(Sites4.prepare(loc)))

func six_check() -> void:
	for how in ["truth", "lie", "seen"]:
		await new_game("eisenheim", {"PER": 8}, {"persuasion": 200 if how == "lie" else 0})
		await place("strand_seven")
		sane(m.def, "Strand Seven")
		talk("sh_detlef")
		to(["who", "year", "look", "go", "end"])
		ok(stage("sh_six") == 10, "he has been waiting since ten to six (%s)" % how)
		var t := at("sh_bather")
		var T2 = m.ext["tide"]
		flow("high")
		await wait(0.3)
		ok(T2.depth(t) > 0.4, "  at high water the last bank lies %.1f m deep" % T2.depth(t))
		flow("low")
		await wait(0.3)
		ok(T2.depth(t) < 0.42, "  and at low water one can get there (%.1f m)" % T2.depth(t))
		ok(way(at("sh_shoes") + Vector2i(1, 1), t), "  on foot")
		use_prop("sh_bather")
		to(["cover", "end"])
		ok(G.has_item("sh_cap") and stage("sh_six") == 20, "  the blue cap")
		use_prop("sh_shoes")
		to(["read", "end"])
		talk("sh_detlef")
		ok(has_way("ring"), "  the ring in the shoe")
		if how == "truth": to(["cap", "truth", "close", "bye", "end"])
		elif how == "lie": to(["cap", "lie", "close", "bye", "end"])
		else:
			to(["cap"])
			risk("lie")
			ok(node() in ["seen", "lie"], "  a bad liar is seen through (%s)" % node())
			if node() == "seen": to(["truth", "close", "bye", "end"])
			else: to(["close", "bye", "end"])
		await wait(0.3)
		ok(stage("sh_six") in ([100] if how == "truth" else [105] if how == "lie" else [100, 105]) and G.has_item("sh_glasses") and not G.has_item("sh_cap"), "  closed: %d" % stage("sh_six"))
		ok(m.actor_by_id("sh_detlef") == null, "  and he has gone over the dune")
		await go("eisenheim")
		await place("strand_seven")
		ok(m.actor_by_id("sh_detlef") == null, "  for good")

func lamp() -> Dictionary: return m.ext["beacon"]._all[0]

func ships_check() -> void:
	for how in ["turn", "out", "keep"]:
		await new_game("eisenheim", {"INT": 8}, {"engineering": 100}, 0)
		await place("red_sand_light", 22.0)
		sane(m.def, "Red Sand Light")
		ok(m.ext.has("beacon") and m.ext["beacon"]._all.size() == 1, "the lamp is there (%s)" % how)
		await wait(0.8)
		ok(float(lamp()["want"]) == 1.0 and not lamp()["red"], "  at ten in the evening it burns, white all round")
		var a0 := float(lamp()["ang"])
		await wait(0.4)
		ok(float(lamp()["ang"]) != a0, "  and turns")
		await go("red_light_in")
		ok(m.actor_by_id("sh_lt3") != null, "  LT-3 keeps it")
		use_prop("sh_note")
		gs.close_window()
		talk("sh_lt3")
		to(["count", "chart", "tell"])
		ok(stage("sh_ships") == 30, "  six ships, and the sandbank has moved")
		if how == "turn": to(["turn", "turned", "end"])
		elif how == "out": to(["out", "outed", "end"])
		else: to(["keep", "end"])
		ok(stage("sh_ships") == {"turn": 100, "out": 110, "keep": 120}[how], "  decided: %d" % stage("sh_ships"))
		if how == "turn": ok(G.has_item("sh_prism"), "  a prism")
		if how == "out": ok(G.money() == 140, "  the oil money")
		G.state["time"] = (5.0 * 24.0 + 22.0) * 60.0
		await go(String(Sites4.prepare("red_sand_light")), "from_light")
		await wait(0.8)
		ok(float(lamp()["want"]) == (0.0 if how == "out" else 1.0) and bool(lamp()["red"]) == (how == "turn"), "  at night it is %s" % {"turn": "red over the bank", "out": "dark", "keep": "as it was"}[how])
		G.state["time"] = (6.0 * 24.0 + 12.0) * 60.0
		await wait(0.7)
		ok(float(lamp()["want"]) == 0.0, "  and off at noon")

func nine_start() -> void:
	await new_game("eisenheim", {"STR": 9, "PER": 8}, {"persuasion": 200, "engineering": 150}, 0)
	await place("blackwater")
	use_prop("bw_ladder")
	to(["hold", "end"])
	await settle_map("blackwater_in")
	ok(m.id == "blackwater_in", "pulled in through the hatch")
	talk("bw_juno")
	to(["grass", "think", "who", "done10", "end"])
	ok(stage("bw_nine") == 10, "  the tenth day")

func nine_edda() -> void:
	talk("bw_edda")
	to(["walked", "sand", "juno", "tenth", "hub"])
	ok(stage("bw_nine") == 20, "  her great-grandfather")

func nine_check() -> void:
	for how in ["say", "draw", "weld", "break"]:
		await nine_start()
		if how == "say":
			sane(G.state["maps"]["s_blackwater"]["def"], "The Blackwater")
			for a in m.actors: if a != m.player: reach(a.id)
			for p in m.props:
				var d: Dictionary = m.props[p]["def"]
				if d.has("container") or d.has("dialogue") or d.has("text"): reach(p)
			ok(JSON.stringify(G.state["maps"]["s_blackwater"]["def"]).contains("bw_gate"), "  outside is a port, for later")
		if how == "draw":
			talk("bw_hale")
			to(["draw", "ask", "end"])
			talk("bw_wren")
			to(["pic", "end"])
			ok(G.has_item("bw_drawing"), "  Wren's picture of land")
		await nine_edda()
		if how == "say": to(["arrive", "yes", "land", "out", "end"])
		elif how == "draw": to(["draw", "yes", "land", "out", "end"])
		elif how == "weld":
			to(["secret", "end"])
			G.give("scrap_metal", 3)
			use_prop("bw_crack")
			if has_way("weld"): to(["weld"])
			to(["end"])
			ok(stage("bw_nine") == 110 and not G.has_item("scrap_metal"), "  welded, and they sail on")
			talk("bw_edda")
			ok(node() == "kept" and G.money() == 220, "  she pays (%d)" % G.money())
			gs.close_window()
			continue
		else:
			to(["end"])
			talk("bw_juno")
			to(["door", "hub", "end"])
			use_prop("bw_port")
			to(["sure", "done", "end"])
		await settled()
		ok(stage("bw_nine") == (120 if how == "break" else 100), "  %s: %d" % [how, stage("bw_nine")])
		await place("blackwater")
		ok(m.props.has("bw_gate"), "  the port lies open in the sand")
		var outside := 0
		for a in m.actors: if String(a.id).begins_with("bw_out"): outside += 1
		ok(outside == (0 if how == "break" else 4), "  %d of them are out on the sand" % outside)
		reach("bw_gate")
		await go("blackwater_in", "port")
		talk("bw_juno")
		if how == "break": ok(node() == "broke", "  Juno doesn't forgive that")
		else:
			to(["got", "end"])
			ok(G.has_item("bw_spike") and G.money() >= 80, "  the marlinspike")
			talk("bw_juno")
			ok(not has_way("got"), "  only once")
		gs.close_window()

func settled() -> void:
	await wait(0.4)
	for i in 4: await get_tree().process_frame
	gs.close_window()
	m = gs.map

func mine_check() -> void:
	for how in ["open", "boom"]:
		await new_game("eisenheim", {"PER": 8}, {"explosives": 200 if how == "open" else 0})
		var id := ""
		for s in Shore.SIDES:
			for v in coasts()[s]:
				if id != "": break
				var b := Shore.prepare(v)
				for p in G.state["maps"][b]["def"]["props"]: if String(p.get("dialogue", "")) == "sh_mine": id = b
		if not ok(id != "", "a mined beach"): return
		await go(id)
		var pid := ""
		for p in m.props: if String(m.props[p]["def"].get("dialogue", "")) == "sh_mine": pid = p
		use_prop(pid)
		var hp := int(G.player["hp"])
		if how == "open":
			to(["open", "end"])
			ok(G.has_item("dynamite", 2), "taken apart")
		else:
			for i in 12:
				if node() == "first": risk("open")
				if node() == "tick": break
			if node() == "tick":
				to(["end"])
				ok(int(G.player["hp"]) < hp and int(G.player["hp"]) >= 1, "it goes up, and one is alive (%d of %d)" % [G.player["hp"], hp])
			else: ok(node() == "open", "luck")
		await wait(0.3)
		ok(not m.props.has(pid) or m.props[pid]["def"].get("removed", false), "  and it is not there any more")
		gs.close_window()

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("SH")
	if only == "" or only.split(",").has("near"): town_data()
	for p in [["near", near_check], ["click", click_check], ["build", build_check], ["world", world_check], ["inside", inside_check], ["bottles", bottles_check], ["six", six_check], ["ships", ships_check], ["nine", nine_check], ["mine", mine_check]]:
		if only != "" and not only.split(",").has(p[0]): continue
		print("-- ", p[0])
		await p[1].call()
	print("SHORE %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
