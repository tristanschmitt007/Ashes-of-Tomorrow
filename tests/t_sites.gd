extends Node
## Sites (scripts/systems/sites.gd): every location of the world map opens a map.
##   TEST_TIMEOUT=400 tools/run_tests.sh t_sites
##   timeout 400 ~/tools/godot --headless --path . -- --test=t_sites 2>&1 | grep -v -E "ALSA|alsa|dummy"
## Part 1 prepares every location, checks each generated definition (spawn reaches exits, doors, entrance, people,
## containers), determinism and persistence, and builds every underground level with its links up and down.
## Part 2 walks in: world map -> village -> night routine, bunker -> level 1 -> back up, after a JSON round trip.
## Prints the counts per location type and SITES OK only when every check passed.
const Sites = preload("res://scripts/systems/sites.gd")
var main
var fails: Array = []
var checks := 0

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails.append(what)
		print("  FAIL ", what)
	return cond

func _props(def: Dictionary, prop_name: String) -> Array:
	var out: Array = []
	for pd in def.get("props", []):
		if String(pd.get("prop", "")) == prop_name: out.append(pd)
	return out

func _to_props(def: Dictionary, to: String) -> Array:
	var out: Array = []
	for pd in def.get("props", []):
		if String(pd.get("to", "")) == to: out.append(pd)
	return out

func _count(def: Dictionary, key: String) -> int:
	## props that carry `key` themselves or get it from the defaults of data/props.json
	var n := 0
	for pd in def.get("props", []):
		if pd.has(key):
			if pd[key] != null: n += 1
		elif DB.props.get(String(pd.get("prop", "")), {}).get(key) != null: n += 1
	return n

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.state["time"] = 10 * 60
	if OS.get_environment("SITES") != "walk": _all_locations()      # SITES=walk: part 2 alone
	await _walk_in()
	print("%d checks, %d failed" % [checks, fails.size()])
	if fails.is_empty(): print("SITES OK")
	else: print("SITES FAILED (%d)" % fails.size())
	get_tree().quit()

# ---------------------------------------------------------------- part 1: all locations, no screen
func _all_locations() -> void:
	var t0 := Time.get_ticks_msec()
	var maps: Dictionary = G.state["maps"]
	var man: Dictionary = DB.manifests["props"]
	var per := {}                                  # type -> {n, hand, gen, levels}
	var cannot: Array = []
	var hand_notes: Array = []
	var retried: Array = []
	var bytes := 0
	var level_bytes := 0
	var n_levels := 0
	var depth := {}
	ok(DB.locations.size() >= 150, "the world has its locations (%d)" % DB.locations.size())
	for id in DB.locations:
		var loc = DB.locations[id]
		if not (loc is Dictionary): continue
		var type := String(loc.get("type", "?"))
		if not per.has(type): per[type] = {"n": 0, "hand": 0, "gen": 0, "levels": 0}
		per[type]["n"] += 1
		ok(Sites.can_enter(id), "%s (%s) can be entered" % [id, type])
		var mid := Sites.prepare(id)
		if mid == "":
			cannot.append(id)
			continue
		if DB.has_map(mid):                           # hand-made maps win and nothing is generated for them
			per[type]["hand"] += 1
			ok(not maps.has(Sites.map_id(id)), "%s: a hand-made map exists, no generated one is stored" % id)
			ok(Sites.levels(id) == 0 and Sites.loc_of(mid) == id, "%s: hand-made map %s belongs to the location" % [id, mid])
			var hp := Sites.check(DB.map(mid), true)
			if not hp.is_empty(): hand_notes.append("%s: %s" % [mid, str(hp)])
			continue
		per[type]["gen"] += 1
		ok(mid == Sites.map_id(id) and maps.has(mid) and maps[mid].get("def") is Dictionary, "%s: prepare() stores the definition under %s" % [id, mid])
		if not (maps.get(mid, {}).get("def") is Dictionary): continue
		var def: Dictionary = maps[mid]["def"]
		var js := JSON.stringify(def)
		bytes += js.length()
		var problems := Sites.check(def)
		ok(problems.is_empty(), "%s: spawn reaches every exit, door, entrance, person and container %s" % [id, str(problems.slice(0, 3))])
		ok(String(def.get("id", "")) == mid and String(def.get("loc", "")) == id and Sites.loc_of(mid) == id and Sites.level_of(mid) == 0, "%s: id and location of the definition" % id)
		var to_world := 0
		for e in def.get("exits", []):
			if String(e.get("to", "")) == "world": to_world += 1
		ok(to_world >= 1 and int(def.get("w", 0)) >= 30 and (def.get("floor", []) as Array).size() == int(def.get("h", 0)), "%s: map edges lead back to the world map" % id)
		var bad_ref := ""
		for pd in def.get("props", []):
			if not pd.has("door") and not man.has(String(pd.get("prop", ""))) and not (not pd.has("prop") and (pd.has("light") or pd.has("beacon") or pd.has("to"))): bad_ref = "prop " + String(pd.get("prop", ""))
			if pd.get("container") is Dictionary and String(pd["container"].get("loot", "")) != "" and not DB.loot.has(String(pd["container"]["loot"])): bad_ref = "loot " + String(pd["container"]["loot"])
		for ad in def.get("actors", []):
			if not DB.actors.has(String(ad.get("tpl", ""))): bad_ref = "actor " + String(ad.get("tpl", ""))
			if ad.get("barter") is Dictionary and not DB.loot.has(String(ad["barter"].get("stock", ""))): bad_ref = "stock " + String(ad["barter"].get("stock", ""))
			if String(ad.get("dialogue", "")) != "" and not DB.dialogues.has(String(ad["dialogue"])): bad_ref = "dialogue " + String(ad["dialogue"])
		ok(bad_ref == "", "%s: every prop, actor template, loot table and dialogue exists (%s)" % [id, bad_ref])
		if Sites.last_attempt > 0: retried.append("%s (try %d)" % [id, Sites.last_attempt + 1])
		# the same location always gives the same map; a second prepare() returns the stored one
		ok(JSON.stringify(Sites.build(id)) == js, "%s: generation is deterministic" % id)
		def["_mark"] = 1
		ok(Sites.prepare(id) == mid and maps[mid]["def"].has("_mark"), "%s: the stored map is kept, not rebuilt" % id)
		def.erase("_mark")
		_type_checks(id, type, loc, def)
		# underground
		var lv := Sites.levels(id)
		if type == "dungeon" or type == "bunker" or type == "cave": ok(lv >= 1 and lv <= 5, "%s: has 1 to 5 levels below (%d)" % [id, lv])
		if lv <= 0: continue
		depth[lv] = int(depth.get(lv, 0)) + 1
		per[type]["levels"] += lv
		var way_in := _to_props(def, "map:%s:from_up" % Sites.map_id(id, 1))
		ok(way_in.size() == 1 and (def.get("spawns", {}) as Dictionary).has("entrance"), "%s: one entrance prop leads to level 1 and the way back has its spawn" % id)
		ok(maps.has(Sites.map_id(id, 1)), "%s: level 1 exists as soon as the surface does" % id)
		for n in range(1, lv + 1):
			var lid := Sites.ensure_level(id, n)
			if not ok(lid == Sites.map_id(id, n) and maps.get(lid, {}).get("def") is Dictionary, "%s: level %d is built" % [id, n]): break
			var ld: Dictionary = maps[lid]["def"]
			n_levels += 1
			level_bytes += JSON.stringify(ld).length()
			var lp := Sites.check(ld, true)
			var sp: Dictionary = ld.get("spawns", {})
			ok(lp.is_empty() and sp.has("from_up") and sp.has("from_down") and sp.has("default"), "%s level %d: stairs and spawns can be reached %s" % [id, n, str(lp.slice(0, 3))])
			ok(Sites.level_of(lid) == n and Sites.loc_of(lid) == id and int(ld.get("lvl", 0)) == n and not ld.get("outdoor", true), "%s level %d: id, level number, indoors" % [id, n])
			var up_to := "map:%s:%s" % [Sites.map_id(id, n - 1), "entrance" if n == 1 else "from_down"]
			ok(_to_props(ld, up_to).size() >= 1, "%s level %d: a way up to %s" % [id, n, up_to])
			var down := _to_props(ld, "map:%s:from_up" % Sites.map_id(id, n + 1))
			if n < lv: ok(down.size() >= 1, "%s level %d: a way down to level %d" % [id, n, n + 1])
			else:
				var deeper := 0
				for pd in ld.get("props", []):
					if String(pd.get("to", "")).begins_with("map:%s_L%d" % [Sites.map_id(id), n + 1]): deeper += 1
				ok(deeper == 0, "%s level %d: the last level has no way further down" % [id, n])
				var boss := Sites.boss_of(id)
				if boss != "":
					var found := false
					for ad in ld.get("actors", []):
						if String(ad.get("tpl", "")) == boss: found = true
					ok(found, "%s: the boss %s waits on the last level" % [id, boss])
		ok(Sites.ensure_level(id, lv + 1) == "" and not maps.has(Sites.map_id(id, lv + 1)), "%s: no level below the last one" % id)
		ok(JSON.stringify(Sites.build_level(id, 1)) == JSON.stringify(maps[Sites.map_id(id, 1)]["def"]), "%s: level 1 is deterministic" % id)
	# unknown ids and types
	ok(Sites.prepare("no_such_place") == "" and not Sites.can_enter("no_such_place") and Sites.levels("no_such_place") == 0, "an unknown location cannot be entered")
	DB.locations["t_sites_odd"] = {"name": "Odd", "region": "iron_basin", "type": "no_such_type", "x": 1, "y": 1, "desc": "x"}
	ok(Sites.prepare("t_sites_odd") == "" and not Sites.can_enter("t_sites_odd"), "a location type without a generator cannot be entered")
	DB.locations.erase("t_sites_odd")
	ok(Sites.loc_of("eisenheim") == "eisenheim" and Sites.loc_of("s_glashuette_L2") == "glashuette" and Sites.level_of("s_glashuette_L2") == 2 and Sites.loc_of("wild_12") == "" and Sites.level_of("eisenheim") == 0, "loc_of and level_of read map ids")
	ok(Sites.prepare("eisenheim") == "eisenheim", "Eisenheim keeps its hand-made map")
	# report
	print("-- locations per type: total / hand-made map / generated / levels below")
	var total := 0
	var total_hand := 0
	var total_gen := 0
	var keys: Array = per.keys()
	keys.sort()
	for t in keys:
		print("   %-11s %3d / %2d / %3d / %3d" % [t, per[t]["n"], per[t]["hand"], per[t]["gen"], per[t]["levels"]])
		total += int(per[t]["n"]); total_hand += int(per[t]["hand"]); total_gen += int(per[t]["gen"])
	print("   %-11s %3d / %2d / %3d / %3d" % ["all", total, total_hand, total_gen, n_levels])
	print("-- places by depth (levels: places): ", depth)
	print("-- cannot be entered: ", cannot if not cannot.is_empty() else "none")
	print("-- places whose first layout failed the check and was replaced: ", retried if not retried.is_empty() else "none")
	if not hand_notes.is_empty(): print("-- note, hand-made maps with unreachable spawns or exits (not built here): ", hand_notes)
	print("-- size as JSON: surfaces %d KB (average %.1f KB), levels %d KB (average %.1f KB); %d ms for everything" % [bytes / 1024, float(bytes) / 1024.0 / maxf(1.0, total_gen),
		level_bytes / 1024, float(level_bytes) / 1024.0 / maxf(1.0, n_levels), Time.get_ticks_msec() - t0])
	ok(cannot.is_empty(), "every location can be entered (%s)" % str(cannot))
	ok(total_gen >= 140, "most places are generated (%d)" % total_gen)

func _type_checks(id: String, type: String, loc: Dictionary, def: Dictionary) -> void:
	var actors: Array = def.get("actors", [])
	var doors := _count(def, "door")
	var boxes := _count(def, "container")
	actors = actors.filter(func(q): return not String(q.get("id", "")).begins_with("ola"))      # who lives here, not who roams the land around
	match type:
		"settlement", "town":
			var town := type == "town"
			var traders := 0
			var guards := 0
			var homes := 0
			var talk := 0
			for ad in actors:
				if ad.get("barter") is Dictionary: traders += 1
				if String(ad.get("dialogue", "")) == "generic_guard": guards += 1
				if ad.has("night"): homes += 1
				if String(ad.get("dialogue", "")).begins_with("generic_"): talk += 1
			var board := false
			var well := false
			var banner := false
			for pd in def.get("props", []):
				if str(pd.get("use", "")) == "window('jobs')": board = true
				if String(pd.get("prop", "")).find("well") >= 0 or str(pd.get("use", "")).find("quench") >= 0: well = true
				if String(pd.get("prop", "")).begins_with("banner"): banner = true
			ok(doors >= (9 if town else 6) and (def.get("zones", []) as Array).size() >= (9 if town else 6), "%s: houses that can be entered (%d doors, %d roofs)" % [id, doors, (def.get("zones", []) as Array).size()])
			ok(traders >= (3 if town else 2) and guards >= 2 and talk == actors.size() and actors.size() >= (18 if town else 11), "%s: merchants %d, guards %d, %d people, all with a dialogue" % [id, traders, guards, actors.size()])
			ok(homes >= 4, "%s: residents have a place to sleep (%d)" % [id, homes])
			ok(board and well, "%s: notice board with jobs and a well" % id)
			if String(loc.get("faction", "")) != "": ok(banner, "%s: banners of %s" % [id, loc["faction"]])
			ok(not _props(def, "gate_big_open").is_empty() or not _props(def, "gate_big_open_r").is_empty() or doors > 0, "%s: a gate" % id)
			ok(String(def.get("music", "")) == "settlement", "%s: settlement music" % id)
		"camp":
			ok(actors.size() >= 3 and boxes >= 1, "%s: a crew of %d and their loot" % [id, actors.size()])
		"ruin":
			ok(doors + (def.get("zones", []) as Array).size() >= 3 and boxes >= 4 and actors.size() >= 1, "%s: ruined buildings, loot (%d) and somebody living off them (%d)" % [id, boxes, actors.size()])
			var note := false
			for pd in def.get("props", []):
				if str(pd.get("use", "")).find("read_lore(") >= 0: note = true
			ok(note, "%s: a story note" % id)
		"landmark":
			ok((def.get("props", []) as Array).size() >= 12 and boxes >= 1, "%s: the landmark and a cache" % id)
		"park":
			ok(not _props(def, "t_carousel").is_empty() and (not _props(def, "t_ferris").is_empty() or not _props(def, "t_ferris_r").is_empty()), "%s: carousel and big wheel" % id)
			ok(_props(def, "market_stall").size() + _props(def, "market_stall_b").size() + _props(def, "t_stall").size() + _props(def, "t_stall_r").size() + _props(def, "market_stall_r").size() + _props(def, "market_stall_b_r").size() >= 3, "%s: stalls" % id)
		"facility":
			ok(doors >= 3 and boxes >= 4 and actors.size() >= 1, "%s: buildings (%d doors), loot (%d), guards (%d)" % [id, doors, boxes, actors.size()])
		"dungeon", "bunker", "cave":
			ok(actors.size() >= 1 and (def.get("props", []) as Array).size() >= 20, "%s: a surface worth a look around the entrance" % id)

# ---------------------------------------------------------------- part 2: walking in
func _frames(n := 4) -> void:
	for i in n: await get_tree().process_frame

func _walk_in() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.state["time"] = 10 * 60
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	ok(G.site_level() == 0 and G.site_loc() == "eisenheim", "G.site_loc() knows a hand-made map")
	# --- a village through the world map
	var village := "glashuette"
	var vloc: Dictionary = DB.locations[village]
	G.state["world"]["x"] = float(vloc["x"]); G.state["world"]["y"] = float(vloc["y"]); G.state["world"]["away"] = true
	if not (G.state["world"].get("known") is Dictionary): G.state["world"]["known"] = {}
	G.state["world"]["known"][village] = true
	G.world_map()
	await _frames(2)
	var w = gs.window
	if not ok(w != null and gs.window_name == "worldmap", "the world map opens"): return
	w.encounters_enabled = false
	ok(w.at_location() == village, "the party stands at %s (%s)" % [village, w.at_location()])
	ok(not w._btn_enter.disabled and w._info_text().find("no way into") < 0 and w._info_text().find("cannot be entered") < 0, "the world map offers to enter a place without a hand-made map")
	w.enter_location()
	await _frames(4)
	var vmid := Sites.map_id(village)
	if not ok(String(G.state["map"]) == vmid and gs.map != null and String(gs.map.def.get("loc", "")) == village, "ENTER walks into the generated village (%s)" % G.state["map"]): return
	ok(G.site_loc() == village and G.site_level() == 0 and G.state["world"]["visited"].has(village), "G.site_loc() and G.site_level() on the surface; the place counts as visited")
	var m: MapView = gs.map
	var sp: Array = m.def["spawns"].get("from_world", m.def["spawns"]["default"])
	ok(m.player != null and m.hex_dist(m.player.hex, Vector2i(int(sp[0]), int(sp[1]))) <= 2 and not m.is_blocked(m.player.hex), "the player arrives at the gate road")
	ok(m.actors.size() >= 10 and m.props.size() >= 100, "the village is populated (%d people, %d things)" % [m.actors.size(), m.props.size()])
	var life = m.ext.get("sitelife")
	if ok(life != null and life.loc == village and life.level == 0 and life.residents().size() >= 4, "sitelife runs on the generated map"):
		ok(not life.is_night(), "10:00 is day")
		var far := 0
		for a in life.residents():
			if m.hex_dist(a.hex, Vector2i(int(a.def["x"]), int(a.def["y"]))) > 4: far += 1
		ok(far == 0, "by day residents are where the map put them")
		G.state["time"] = 22 * 60
		var going := 0
		for turn in 12:                                   # who is in the middle of a stroll is called at the next turn
			life._t = 99.0
			life._process(0.1)
			going = 0
			for a in life.residents():
				if a.home == Vector2i(int(a.def["night"][0]), int(a.def["night"][1])) and (a.moving or not a.path.is_empty() or m.hex_dist(a.hex, a.home) <= 3) or a.rest == "lie": going += 1
			if going >= life.residents().size() - 1: break
			await _frames(20)
		ok(life.is_night() and going >= life.residents().size() - 1, "at 22:00 residents head for their beds (%d of %d)" % [going, life.residents().size()])
	# leave by the map edge, come back at night: same map, people indoors
	m.store_state()
	G.state["maps"][vmid]["def"]["_mark"] = 1
	G.world_map()
	await _frames(2)
	w = gs.window
	if ok(w != null and gs.window_name == "worldmap" and w.at_location() == village, "leaving puts the party on the world map at the village"):
		w.encounters_enabled = false
		# the save file stores the map as JSON: go through it once
		var before := JSON.stringify(G.state["maps"][vmid]["def"])
		G.state["maps"][vmid]["def"] = JSON.parse_string(before)
		w.enter_location()
		await _frames(4)
		m = gs.map
		ok(String(G.state["map"]) == vmid and m != null and m.def.has("_mark"), "coming back opens the stored map, not a new one")
		life = m.ext.get("sitelife") if m != null else null
		if life != null:
			var indoors := 0
			for a in life.residents():
				if m.hex_dist(a.hex, Vector2i(int(a.def["night"][0]), int(a.def["night"][1]))) <= 3 or a.rest == "lie": indoors += 1
			ok(indoors >= life.residents().size() - 1, "arriving at night, residents are at home (%d of %d)" % [indoors, life.residents().size()])
	# --- a bunker: surface, down the entrance, the next level appears, back up
	G.state["time"] = 11 * 60
	var bunker := "schutzraum_sieben"
	var deep := ""
	for id in DB.locations:                         # a place with at least three levels shows that level 3 is built on reaching level 2
		if Sites.hand_map(id) == "" and Sites.levels(id) >= 3:
			deep = id
			break
	if deep != "": bunker = deep
	var total := Sites.levels(bunker)
	G.enter_site(bunker)
	await _frames(4)
	var bmid := Sites.map_id(bunker)
	if not ok(String(G.state["map"]) == bmid and gs.map != null, "G.enter_site('%s') walks in" % bunker): return
	m = gs.map
	ok(G.site_loc() == bunker and G.site_level() == 0 and G.state["maps"].has(Sites.map_id(bunker, 1)) and not G.state["maps"].has(Sites.map_id(bunker, 2)), "on the surface level 1 exists and level 2 does not yet")
	var door_pd := {}
	for pid in m.props:
		if String(m.props[pid]["def"].get("to", "")) == "map:%s:from_up" % Sites.map_id(bunker, 1): door_pd = m.props[pid]["def"]
	ok(not door_pd.is_empty() and m.def["spawns"].has("entrance"), "the entrance prop stands on the surface map")
	G.state["maps"][Sites.map_id(bunker, 1)]["def"] = JSON.parse_string(JSON.stringify(G.state["maps"][Sites.map_id(bunker, 1)]["def"]))
	if not door_pd.is_empty(): G.goto_map(Sites.map_id(bunker, 1), "from_up")
	await _frames(4)
	m = gs.map
	if not ok(String(G.state["map"]) == Sites.map_id(bunker, 1) and m != null and G.site_level() == 1 and G.site_loc() == bunker, "the entrance leads to level 1"): return
	var fu: Array = m.def["spawns"]["from_up"]
	ok(m.hex_dist(m.player.hex, Vector2i(int(fu[0]), int(fu[1]))) <= 2 and not m.def.get("outdoor", true), "the player stands at the stairs of level 1, indoors")
	if total >= 2:
		ok(G.state["maps"].has(Sites.map_id(bunker, 2)), "level 2 is generated when level 1 is entered")
		if total >= 3: ok(not G.state["maps"].has(Sites.map_id(bunker, 3)), "level 3 is not generated before level 2 is entered")
		G.goto_map(Sites.map_id(bunker, 2), "from_up")
		await _frames(4)
		m = gs.map
		ok(G.site_level() == 2 and m != null and String(m.def.get("loc", "")) == bunker, "the stairs lead to level 2")
		if total >= 3: ok(G.state["maps"].has(Sites.map_id(bunker, 3)), "level 3 is generated when level 2 is entered")
		G.goto_map(Sites.map_id(bunker, 1), "from_down")
		await _frames(4)
		m = gs.map
		var fd: Array = m.def["spawns"]["from_down"]
		ok(G.site_level() == 1 and m.hex_dist(m.player.hex, Vector2i(int(fd[0]), int(fd[1]))) <= 2, "the stairs up arrive beside the stairs down of level 1")
	G.goto_map(bmid, "entrance")
	await _frames(4)
	m = gs.map
	var en: Array = m.def["spawns"]["entrance"]
	ok(String(G.state["map"]) == bmid and G.site_level() == 0 and m.hex_dist(m.player.hex, Vector2i(int(en[0]), int(en[1]))) <= 2, "the way up arrives in front of the entrance")
	G.world_map()
	await _frames(2)
	w = gs.window
	ok(w != null and gs.window_name == "worldmap" and w.at_location() == bunker, "the world map opens at %s after climbing out" % bunker)
	# G.enter_site with a level, and a place that does not exist
	if w != null: gs.close_window()
	await _frames(2)
	G.enter_site(bunker, 1)
	await _frames(4)
	ok(String(G.state["map"]) == Sites.map_id(bunker, 1) and G.site_level() == 1, "G.enter_site(id, 1) goes straight to level 1")
	var cur := String(G.state["map"])
	G.enter_site("no_such_place")
	await _frames(3)
	ok(String(G.state["map"]) == cur, "G.enter_site() of an unknown place changes nothing")
