extends Node
## World travel test (headless):  godot --headless --path . -- --test=t_travel
## Part 1 unit-tests the static rules in scripts/systems/travel.gd; part 2 drives the world-map window in a running
## game with fake regions, locations and encounters that exist only in memory. Prints TRAVEL OK when all passed.
const Travel = preload("res://scripts/systems/travel.gd")
const MAPGEN := "res://scripts/systems/mapgen.gd"
var main
var fails := 0
var log: Array = []

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func near(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps

func logged(part: String) -> bool:
	for l in log:
		if String(l).find(part) >= 0: return true
	return false

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.logged.connect(func(t, _k): log.append(t))
	print("UNIT TESTS")
	_units()
	print("GAME TEST")
	await _game()
	print("TRAVEL OK" if fails == 0 else "TRAVEL FAILED (%d)" % fails)
	get_tree().quit()

# ---------------------------------------------------------------- part 1
func _units() -> void:
	var c: Dictionary = G.player
	# distance, time, speed
	ok(near(Travel.km(Vector2(0, 0), Vector2(125, 0)), 100.0), "125 px are 100 km")
	ok(near(Travel.travel_minutes(40.0, 4.0), 600.0), "40 km at 4 km/h take 600 minutes")
	ok(near(Travel.walk_kmh({}, "plain"), 4.0), "walking speed is 4 km/h on open ground")
	ok(Travel.walk_kmh({}, "mountain") < 2.5 and Travel.walk_kmh({}, "swamp") < 3.0, "mountains and swamp are slower")
	ok(Travel.walk_kmh(c, "plain") >= 4.0 and Travel.walk_kmh(c, "plain") <= 4.6, "survival gives a small walking bonus (%.2f km/h)" % Travel.walk_kmh(c, "plain"))
	ok(Travel.terrain_of("alpine_vaults", {}) == "mountain", "alpine region is mountain terrain")
	ok(Travel.terrain_of("x", {"biome": "Reed swamp"}) == "swamp", "biome text decides the terrain")
	ok(Travel.terrain_of("iron_basin", {}) == "plain", "unknown biome is open country")
	var regs := {"a": {"center": [100, 100]}, "b": {"center": [900, 900]}, "c": {"name": "no centre"}}
	ok(Travel.region_at(Vector2(200, 150), regs) == "a" and Travel.region_at(Vector2(800, 700), regs) == "b", "nearest region centre wins")
	ok(Travel.region_at(Vector2(5, 5), {}) == "", "no regions: empty region id")
	ok(Travel.clamp_to_map(Vector2(-50, 5000)) == Vector2(Travel.MAP_MARGIN, Travel.MAP_SIZE.y - Travel.MAP_MARGIN), "targets are clamped to the map")
	# discovery along a route
	var locs := {
		"near": {"name": "Near", "x": 200, "y": 110},
		"far": {"name": "Far", "x": 200, "y": 140},
		"known": {"name": "Known", "x": 150, "y": 100},
		"hidden": {"name": "Hidden", "x": 220, "y": 100, "hidden": true},
		"beyond": {"name": "Beyond", "x": 320, "y": 100},
		"broken": {"name": "No coordinates"}}
	var found := Travel.discover_along(Vector2(100, 100), Vector2(300, 100), locs, {"known": true}, 10.0)
	ok(found == ["near"], "a 10 km sight range finds only the place 8 km off the route: %s" % str(found))
	found = Travel.discover_along(Vector2(100, 100), Vector2(300, 100), locs, {"known": true}, 35.0)
	ok(found == ["beyond", "far", "near"], "a 35 km range also finds the far ones, never known or hidden ones: %s" % str(found))
	ok(Travel.discover_along(Vector2(0, 0), Vector2(10, 0), {}, {}, 50.0).is_empty(), "no locations: nothing found")
	# the lairs of the bosses are on no map
	var lair := {"lair": {"name": "Lair", "x": 200, "y": 112, "hidden": "near", "sign": "Smoke to the {way}."}}
	ok(Travel.discover_along(Vector2(100, 100), Vector2(300, 100), lair, {}, 10.0).is_empty(), "a lair 10 km off the route stays unseen with a sight of 10 km")
	ok(Travel.discover_along(Vector2(100, 100), Vector2(300, 100), lair, {}, 10.0, {"lair": true}) == ["lair"], "whoever has heard of it sees it")
	ok(Travel.discover_along(Vector2(100, 110), Vector2(300, 110), lair, {}, 10.0) == ["lair"], "and so does whoever walks past its door")
	var sg := Travel.signs_along(Vector2(200, 60), Vector2(200, 70), lair, {})
	ok(sg == [["lair", "south"]], "a sign tells from afar which way it lies: %s" % str(sg))
	ok(Travel.signs_along(Vector2(200, 60), Vector2(200, 70), lair, {"lair": true}).is_empty() and Travel.signs_along(Vector2(200, -100), Vector2(200, -90), lair, {}).is_empty(), "no sign of a known one, none from very far away")
	for bid in DB.bosses:
		var bl := String(DB.bosses[bid].get("loc", "")) if DB.bosses[bid] is Dictionary and bid != "_doc" else ""
		if bl == "" or not DB.locations.has(bl): continue
		var ld: Dictionary = DB.locations[bl]
		if DB.bosses[bid].get("public", false):      # it lives in a place people visit: the world map must not give away that it is there
			ok(not String(ld.get("desc", "")).to_lower().contains(String(DB.actors[bid]["name"]).to_lower()), "the world map does not speak of %s" % bid)
			continue
		ok(ld.get("hidden", false) and not ld.get("known", false), "the lair of %s is hidden" % bid)
		ok(ld.get("hidden") is bool or String(ld.get("sign", "")).contains("{way}"), "and there is a sign of %s" % bl)
	var was: Dictionary = G.state["world"].get("known", {}).duplicate()
	var heard := 0
	for i in 400:
		if not G.has_rumour("glass_heath"): break
		G.rumour("glass_heath")
	if G.state["world"].get("heard", {}).has("spiegelgrund"): heard += 1
	ok(heard == 1 and not G.state["world"]["known"].has("spiegelgrund"), "a rumour about the Mirror Field puts no mark on the map, but is remembered")
	G.state["world"]["known"] = was
	var sharp: Dictionary = c.duplicate(true)
	sharp["attrs"]["PER"] = 10
	sharp["skill_pts"]["survival"] = 80
	ok(Travel.sight_km(sharp) > Travel.sight_km(c) + 5.0, "sight grows with Perception and survival (%.1f km against %.1f km)" % [Travel.sight_km(sharp), Travel.sight_km(c)])
	ok(Travel.sight_km(c, true) < Travel.sight_km(c), "sight is shorter at night")
	ok(Travel.location_at(Vector2(151, 101), locs, {"known": true}) == "known" and Travel.location_at(Vector2(200, 110), locs, {"known": true}) == "", "location_at only sees known places")
	# encounter probability
	var lo := 1.0
	var hi := 0.0
	for d in range(-1, 8):
		for h in 24:
			for s in [0, 50, 100, 200, 999]:
				for st in [0.0, 5.0, 500.0]:
					var p := Travel.encounter_chance(d, h, s, st)
					lo = minf(lo, p); hi = maxf(hi, p)
	ok(lo >= 0.0 and hi <= 0.6, "encounter chance stays within 0 and 0.6 (%.3f to %.3f)" % [lo, hi])
	ok(Travel.encounter_chance(5, 12, 30) > Travel.encounter_chance(1, 12, 30), "dangerous regions have more encounters")
	ok(Travel.encounter_chance(2, 23, 30) > Travel.encounter_chance(2, 12, 30), "nights have more encounters")
	ok(Travel.encounter_chance(2, 12, 120) < Travel.encounter_chance(2, 12, 10), "survival lowers the chance")
	ok(Travel.encounter_chance(3, 12, 30, 5.0, 0.0) == 0.0, "multiplier 0 means no encounters")
	var encs := {
		"a": {"region": ["r1"], "weight": 1}, "b": {"region": "any", "weight": 3}, "c": {"region": ["r2"], "weight": 5},
		"d": {"region": ["r1"], "weight": 50, "if": "never"}, "e": {"region": ["r1"], "weight": 50, "danger": 5}}
	var cond := func(t): return t != "never"
	ok(Travel.pick_encounter(encs, "r1", 0.0, cond, 3) == "a" and Travel.pick_encounter(encs, "r1", 0.99, cond, 3) == "b", "weighted pick by region, condition and danger")
	var seen := {}
	for i in 200: seen[Travel.pick_encounter(encs, "r1", randf(), cond, 3)] = true
	ok(seen.size() == 2 and seen.has("a") and seen.has("b"), "random picks never leave the allowed set: %s" % str(seen.keys()))
	ok(Travel.pick_encounter({}, "r1", 0.5) == "", "no encounters: empty id")
	var grp := Travel.roll_group({"actors": [["x", [2, 4]], ["y", 1, "team_y"], ["z", 0]]})
	ok(grp.size() == 2 and int(grp[0][1]) >= 2 and int(grp[0][1]) <= 4 and grp[1] == ["y", 1, "team_y"], "group numbers are rolled once: %s" % str(grp))
	for f in [Travel.spot_first_chance(c), Travel.sneak_chance(c, 3), Travel.flee_chance(c, 5), Travel.flee_chance(sharp, 0, 0.9)]:
		ok(f >= 0.05 and f <= 0.95, "check chance is a sane probability (%.2f)" % f)
	# vehicles and fuel
	var vs := {"bike": {"name": "Bike", "speed": 40, "fuel_per_100km": 5.0, "cargo": 20, "terrain": {"mountain": 0.0, "forest": 0.5}},
		"rail": {"name": "Rail", "speed": 30, "fuel_per_100km": 2.0, "regions": ["east"]}}
	var world := {"vehicle": "bike", "fuel": 10.0}
	ok(near(Travel.fuel_used(vs["bike"], 100.0), 5.0), "100 km on the bike burn 5 litres")
	ok(near(Travel.speed_kmh({}, "plain", world, vs), 40.0) and near(Travel.speed_kmh({}, "forest", world, vs), 20.0), "vehicle speed with terrain factor")
	ok(near(Travel.speed_kmh({}, "mountain", world, vs), Travel.walk_kmh({}, "mountain")), "terrain limit: no driving in the mountains")
	var r := Travel.advance(world, {}, "plain", 100.0, vs)
	ok(near(r["fuel"], 5.0) and near(world["fuel"], 5.0) and near(r["minutes"], 150.0) and r["mode"] == "vehicle" and not r["dry"], "100 km ride: 150 minutes, 5 litres left")
	r = Travel.advance(world, {}, "plain", 200.0, vs)
	ok(near(world["fuel"], 0.0) and r["dry"] and r["mode"] == "mixed" and near(r["minutes"], 150.0 + 1500.0, 0.5), "tank runs dry after 100 km, the other 100 km are walked (%.0f min)" % r["minutes"])
	ok(near(Travel.speed_kmh({}, "plain", world, vs), 4.0), "an empty tank means walking")
	r = Travel.advance(world, {}, "plain", 8.0, vs)
	ok(r["mode"] == "walk" and near(r["minutes"], 120.0) and near(r["fuel"], 0.0), "walking 8 km takes 120 minutes and no fuel")
	world = {"vehicle": "bike", "fuel": 10.0}
	r = Travel.advance(world, {}, "mountain", 10.0, vs)
	ok(near(world["fuel"], 10.0) and r["mode"] == "walk", "no fuel is burnt where the vehicle cannot go")
	world = {"vehicle": "rail", "fuel": 10.0}
	ok(near(Travel.speed_kmh({}, "plain", world, vs, "east"), 30.0) and near(Travel.speed_kmh({}, "plain", world, vs, "west"), 4.0), "a rail cart only runs in its regions")
	ok(Travel.vehicle_of({"vehicle": "nope", "fuel": 3.0}, vs).is_empty() and near(Travel.speed_kmh({}, "plain", {}, {}), 4.0), "unknown or no vehicle is walking")
	for id in ["motorcycle", "car", "armoured_truck", "rail_cart", "boat"]:
		var v: Dictionary = DB.vehicles.get(id, {})
		ok(float(v.get("speed", 0)) > 4.0 and v.has("fuel_per_100km") and v.has("cargo") and v.get("terrain") is Dictionary and String(v.get("name", "")) != "", "data/vehicles.json defines %s" % id)
	# sea test on a made-up picture of zones: left half sea (0), right half land
	var img := Image.create(60, 40, false, Image.FORMAT_RGB8)
	img.fill(Color8(16, 16, 16))
	img.fill_rect(Rect2i(0, 0, 30, 40), Color8(0, 0, 0))
	img.fill_rect(Rect2i(44, 0, 2, 40), Color8(0, 0, 0))        # a thin inlet
	ok(Travel.is_water(img, Vector2(10, 20)) and not Travel.is_water(img, Vector2(52, 20)) and not Travel.is_water(img, Vector2(45, 20)), "sea is water, land and thin inlets are not")
	var stop := Travel.clip_to_land(img, Vector2(55, 20), Vector2(5, 20))
	ok(stop.x > 28.0 and stop.x < 42.0, "a route into the sea ends at the shore (x=%.1f)" % stop.x)
	ok(Travel.clip_to_land(null, Vector2(55, 20), Vector2(5, 20)) == Vector2(5, 20), "without a picture nothing is clipped")
	ok(Travel.fmt_hours(45) == "45 min" and Travel.fmt_hours(150) == "2 h 30 min", "duration text")

# ---------------------------------------------------------------- part 2
func _shot(name: String) -> void:
	## optional screenshots when run with a renderer:  --shots=/tmp/a12/t
	var pre := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): pre = a.substr(8)
	if pre == "": return
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, name])
	print("  shot ", name)

func _step(w, max_steps := 4000) -> int:
	var n := 0
	while w.is_travelling() and not w.card_open() and n < max_steps:
		w._process(0.1)
		n += 1
	return n

func _game() -> void:
	# fake world, in memory only
	DB.regions = {"t_reg": {"name": "Test Basin", "n": 1, "desc": "A region that exists only in this test.", "biome": "plain", "danger": 2, "center": [455, 540]}}
	_places = DB.locations
	DB.locations = {
		"t_home": {"name": "Testheim", "region": "t_reg", "x": 455, "y": 540, "type": "settlement", "desc": "Home.", "map": "eisenheim"},
		"t_near": {"name": "Nearby Ruin", "region": "t_reg", "x": 500, "y": 546, "type": "ruin", "desc": "Close to the road."},
		"t_far": {"name": "Faraway Cave", "region": "t_reg", "x": 500, "y": 700, "type": "cave", "desc": "Far from the road."},
		"t_town": {"name": "Test Town", "region": "t_reg", "x": 540, "y": 540, "type": "town", "desc": "A town.", "map": "eisenheim", "spawn": "from_world", "known": true, "faction": "free_cities", "danger": 1},
		"t_nomap": {"name": "Unbuilt Bunker", "region": "t_reg", "x": 560, "y": 540, "type": "unknown_type", "desc": "Nothing here yet.", "known": true}}
	var row := ["settlement", "town", "camp", "ruin", "dungeon", "bunker", "park", "landmark", "facility", "cave", "unknown_type"]
	for i in row.size():                          # one known place of every type, away from the test route (for the screenshots)
		DB.locations["t_icon_%d" % i] = {"name": "%s icon" % String(row[i]).capitalize(), "region": "t_reg", "x": 400 + i * 22, "y": 610 + (i % 3) * 24, "type": row[i], "desc": "Icon sample.", "known": true}
	DB.encounters = {"t_enc": {"region": "any", "weight": 1, "danger": 1, "kind": "hostile", "title": "Test Pack", "text": "Shapes in the dust.", "actors": [["mutant_hound", [2, 3]]], "do": ["set_flag('t_enc_done')"]}}
	G.state["time"] = 10 * 60
	G.state["world"]["x"] = 455.0; G.state["world"]["y"] = 540.0
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var world: Dictionary = G.state["world"]

	# open from inside a location
	G.world_map()
	ok(gs.window_name == "worldmap" and gs.window != null, "G.world_map() opens the world map window")
	if gs.window == null: return
	var w = gs.window
	w.encounters_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	ok(w.party_pos().distance_to(Vector2(455, 540)) < 0.1 and w.at_location() == "t_home", "the marker stands on the location of the current map")
	ok(world["known"].has("t_home") and world["known"].has("t_town") and not world["known"].has("t_near"), "known places are marked, unknown ones stay hidden")
	ok(w._can_return and w._btn_return.visible and w._btn_return.text == "RETURN TO " + String(gs.map.def.get("name", "")).to_upper(), "RETURN button names the local map: %s" % w._btn_return.text)
	ok(w._mapc.size.x > 600.0 and w._mapc.size.y > 500.0, "the map view has a size (%s)" % str(w._mapc.size))

	_round_the_bay(w)
	# a trip that the engine animates by itself, then interrupted with Esc
	var t0 := int(G.state["time"])
	ok(w.travel_to(Vector2(700, 520)), "a trip to a free point starts")
	await get_tree().create_timer(0.35).timeout
	var p1: Vector2 = w.party_pos()
	ok(w.is_travelling() and p1.x > 455.5, "the party moves while frames pass (x=%.1f)" % p1.x)
	await _shot("moving")
	ok(not G.time_passed.is_connected(gs.map._on_time), "the map left behind no longer reacts to passing time")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(not w.is_travelling() and gs.window == w, "Esc interrupts the trip and keeps the map open")
	ok(int(G.state["time"]) > t0, "game time passed on the interrupted trip (%d min)" % (int(G.state["time"]) - t0))
	ok(not w._can_return and world.get("away", false) and not w._btn_return.visible, "away from the location: no RETURN button any more")
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(gs.window == w, "Esc in the open does not drop the player back onto the old map")

	# walk to the town with simulated frames
	t0 = int(G.state["time"])
	var from: Vector2 = w.party_pos()
	var thirst0 := float(G.player["thirst"])
	ok(w.travel_to(Vector2(541, 541)), "a click next to a known place travels to it")
	var steps := _step(w)
	var dist_km := Travel.km(from, Vector2(540, 540))
	var took := int(G.state["time"]) - t0
	var expect := Travel.travel_minutes(dist_km, Travel.walk_kmh(G.player, w._terrain()))      # the zone picture says what ground this is
	ok(not w.is_travelling() and w.party_pos().distance_to(Vector2(540, 540)) < 0.1, "arrived at the town after %d simulated frames" % steps)
	ok(near(float(world["x"]), 540.0, 0.1) and near(float(world["y"]), 540.0, 0.1), "G.state world position follows the party")
	ok(absf(took - expect) <= maxf(3.0, expect * 0.03), "%.0f km took %d game minutes (rules say %.0f)" % [dist_km, took, expect])
	if int(G.settings["survival"]) > 0: ok(float(G.player["thirst"]) > thirst0, "thirst advanced on the road")
	ok(world["known"].has("t_near") and not world["known"].has("t_far"), "the place near the route was discovered, the far one was not")
	ok(logged("Marked on your map: Nearby Ruin"), "discovery wrote a log line")
	ok(w.at_location() == "t_town" and not w._btn_enter.disabled and w._btn_enter.text == "ENTER TEST TOWN", "ENTER button is ready: %s" % w._btn_enter.text)
	await _shot("town")
	ok(w._info.text.find("TEST TOWN") >= 0 and w._info.text.find("Test Basin") >= 0, "the side panel describes the selected place")

	# a place without a map
	ok(w.travel_to(Vector2.ZERO, "t_nomap"), "trip to the place without a map")
	_step(w)
	w.enter_location()
	ok(gs.window == w and world["visited"].has("t_nomap") and logged("you find no way in"), "a place without a map says so and counts as visited")

	# resting
	t0 = int(G.state["time"])
	w._set_rest(2)
	w.rest_now()
	ok(int(G.state["time"]) - t0 == 120, "REST / CAMP for 2 hours passes 120 minutes")

	# encounter card
	var enc_pos: Vector2 = w.party_pos()
	w.show_encounter("t_enc", false)
	ok(w.card_open() and w._card_buttons.size() == 3, "encounter card with FIGHT, SNEAK PAST and FLEE (%d choices)" % w._card_buttons.size())
	await _shot("card")
	t0 = int(G.state["time"])
	w.choose(2)
	ok(not w.card_open() and int(G.state["time"]) - t0 >= 60 and int(G.player["hp"]) >= 1, "FLEE closes the card and costs time (%d min)" % (int(G.state["time"]) - t0))
	w.show_encounter("t_enc", true)
	ok(w.card_open() and w._card_buttons[1].text.begins_with("AVOID"), "spotted first: AVOID is offered")
	w.choose(1)
	ok(not w.card_open(), "AVOID closes the card")
	w.show_encounter("t_enc", false)
	var xp0 := int(G.player["xp"])
	w.choose(0)
	if ResourceLoader.exists(MAPGEN):
		await get_tree().create_timer(0.5).timeout
		var wild: bool = gs.map != null and String(gs.map.id).begins_with("wild_")
		ok(wild and gs.window_name != "worldmap", "FIGHT builds a wilderness map and enters it (%s)" % (String(gs.map.id) if gs.map else "no map"))
		ok(G.flag("t_enc_done") == true, "the encounter's effects ran on entering its map")
		if wild:
			ok(not gs.map.def.get("exits", []).is_empty() and gs.map.player != null, "the wilderness map has exits and the player")
			gs.close_window()
			G.world_map()
			await get_tree().process_frame
			w = gs.window
			ok(w != null and gs.window_name == "worldmap" and w.party_pos().distance_to(enc_pos) < 0.1, "leaving it returns to the world map where the encounter happened")
			if w == null: return
			w.encounters_enabled = false
			ok(w._can_return, "the wilderness map can be returned to")
			w.travel_to(Vector2.ZERO, "t_nomap")
			_step(w)
	else:
		ok(gs.window == w and not w.card_open() and logged("Resolved as a text event") and int(G.player["xp"]) > xp0 and int(G.player["hp"]) >= 1 and G.flag("t_enc_done") == true, "FIGHT without a map generator is resolved as a text event")
		print("  note: scripts/systems/mapgen.gd is missing, the wilderness map path was not tested")

	# another window interrupts while the party is in the open: the world map must come back
	var before: Vector2 = w.party_pos()
	if not world.get("away", false):
		w.travel_to(before + Vector2(0, 30))
		_step(w)
		before = w.party_pos()
	ok(world.get("away", false) and before.distance_to(Vector2(560, 570)) < 0.1, "the party stands in the open (%s)" % str(before))
	G.show_text("Test", "A text window takes over.")
	ok(gs.window_name == "text", "a text window replaced the world map")
	gs.close_window()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	ok(gs.window_name == "worldmap" and gs.window != null and gs.window.party_pos().distance_to(before) < 0.1, "after it closes the world map is back at the same position")
	if gs.window == null or gs.window_name != "worldmap": return
	w = gs.window
	w.encounters_enabled = false

	# enter a location: the map loads
	ok(w.travel_to(Vector2.ZERO, "t_town"), "trip back to the town")
	_step(w)
	ok(w.at_location() == "t_town", "standing on the town")
	w.enter_location()
	await get_tree().create_timer(0.6).timeout
	ok(gs.window_name != "worldmap", "the world map closed on entering")
	ok(gs.map != null and gs.map.id == "eisenheim" and G.state["map"] == "eisenheim" and gs.map.player != null, "ENTER LOCATION loaded the map eisenheim")
	if gs.map != null and gs.map.player != null:
		var sp: Array = gs.map.def.get("spawns", {}).get("from_world", [0, 0])
		var hx: Vector2i = gs.map.player.hex
		ok(absi(hx.x - int(sp[0])) <= 3 and absi(hx.y - int(sp[1])) <= 3, "the player stands at the spawn from_world (%s)" % str(hx))
	ok(world["visited"].has("t_town") and not world.has("away"), "the town counts as visited and the party is no longer away")
	gs.close_window()

	# open again from inside and go straight back
	G.world_map()
	await get_tree().process_frame
	w = gs.window
	ok(w != null and gs.window_name == "worldmap" and w.party_pos().distance_to(Vector2(540, 540)) < 0.1, "reopened from inside: the marker is on the entered location")
	if w != null:
		w.return_to_map()
		await get_tree().process_frame
		ok(gs.window == null and gs.map != null and gs.map.id == "eisenheim" and not gs.map.paused, "RETURN puts the player back on the local map")
	ok(not log.any(func(l): return String(l).find("SCRIPT ERROR") >= 0), "no script error text in the log")

var _places := {}
func _round_the_bay(w) -> void:
	## One click is enough, even if a bay lies between: from Wrackhafen to the rig, and from any town to any other.
	var img := Travel.zone_image()
	var mine: Dictionary = DB.locations
	DB.locations = _places
	var t := Time.get_ticks_msec()
	var wh := Travel.loc_pos(DB.locations["wrackhafen"])
	var rig := Travel.loc_pos(DB.locations["platform_nordstern"])
	var way := Travel.route(img, wh, rig)
	ok(way.size() > 1 and way[-1] == rig, "round the bay to the rig (%d corners, %d km, straight %d km, %d ms)" % [way.size(), int(Travel.length(wh, way)), int(Travel.km(wh, rig)), Time.get_ticks_msec() - t])
	var towns: Array = []
	for id in DB.locations:
		if String(DB.locations[id].get("type", "")) in ["town", "city", "settlement", "camp", "dungeon"]: towns.append(id)
	var round := 0
	var none := 0
	var worst := 0
	for i in towns.size():
		var a := Travel.loc_pos(DB.locations[towns[i]])
		for j in range(i + 1, towns.size(), 3):
			var b := Travel.loc_pos(DB.locations[towns[j]])
			t = Time.get_ticks_msec()
			var r := Travel.route(img, a, b)
			worst = maxi(worst, Time.get_ticks_msec() - t)
			if r.is_empty():
				none += 1
				continue
			if r.size() > 1: round += 1
			var at := a
			var dry := true
			for q in r:
				if Travel.clip_to_land(img, at, q).distance_to(q) > 1.0: dry = false
				at = q
			if not dry or Travel.length(a, r) < Travel.km(a, b) - 0.5: ok(false, "%s to %s is dry all the way" % [towns[i], towns[j]])
	print("  ways between %d places: %d go round water, %d have none, the slowest took %d ms" % [towns.size(), round, none, worst])
	ok(round > 0 and worst < 120, "ways round water, found at once (%d ms)" % worst)
	# on the window itself: one click, all the way
	var was: Vector2 = w._pos
	var hp: Dictionary = G.player.duplicate(true)
	var minute = G.state["time"]
	var here := [_world_xy(w), String(w._world.get("at", ""))]
	w._pos = wh
	ok(w.travel_to(rig, "platform_nordstern") and w._target_loc == "platform_nordstern" and not w._way.is_empty(), "one click sets off for the rig")
	ok(absf(w._to_go() - Travel.length(wh, way)) < 1.0, "the way left is the real one (%d km)" % int(w._to_go()))
	var left: int = w._way.size()
	w._pos = w._way[0] + Vector2(0.2, 0.0)         # just before the first corner
	w._advance(0.05)
	ok(w._way.size() == left - 1 and w.is_travelling(), "it goes round the corner and on")
	w._travelling = false
	w._way = []
	w._pos = was
	w._world["x"] = here[0].x
	w._world["y"] = here[0].y
	w._world["away"] = false
	w._can_return = true
	w._trail.clear()
	w._min_acc = 0.0
	G.state["player"].merge(hp, true)
	G.state["time"] = minute
	DB.locations = mine

func _world_xy(w) -> Vector2: return Vector2(float(w._world["x"]), float(w._world["y"]))
