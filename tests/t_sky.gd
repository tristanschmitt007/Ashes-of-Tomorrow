extends Node
## Weather (headless):  godot --headless --path . -- --test=t_sky
##  * Data: every kind of data/weather.json is complete, every weather list of a region, biome or map names kinds that
##    exist, every sound is there.
##  * Kinds: rain becomes snow in the mountains and the other way round, no sandstorm where none belongs, none indoors.
##  * The sheets: rain falls, stops, fades from one to the next; nothing falls with the particle setting off, and the haze
##    stays; the open room of a house is left out.
##  * The ground: it gets wet and dries, faster in the sun; snow grows and never goes in the mountains; both are kept
##    from map to map of the same biome and through a save.
##  * Prints in snow and in wet soil, none on dry ground or in a house; new snow fills them.
##  * Lightning: a flash lights the map and fades, thunder follows, a bolt stays away from people; soft without flicker.
##  * Rules: sight, noise, haze and dust in the open, and nothing of it under a roof; the hit chance goes down with the haze.
##  * Sound: rain outside, another loop under the roof, silence in clear weather.
const Mapgen = preload("res://scripts/systems/mapgen.gd")
var main
var fails := 0
var checks := 0
var gs: GameScreen
var m: MapView
var sky

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond: fails += 1
	print("  %s %s" % ["ok  " if cond else "FAIL", what])

func _enter(id: String) -> void:
	await gs.enter_map(id)
	gs.close_window()
	m = gs.map
	m.paused = true
	sky = m.ext["sky"]

func _wild(region: String, sd: int) -> void:
	await _enter(String(Mapgen.prepare(sd, region, {"id": "sky", "kind": "event", "title": "Wilderness", "danger": 1, "actors": []})))

func _ready() -> void:
	_data()
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await _enter("eisenheim")
	G.state["time"] = 12 * 60
	await _kinds_and_sheets()
	await _ground()
	await _mud()
	_rules()
	await _lightning()
	await _snow()
	await _keep()
	G.settings.erase("particles")
	G.settings.erase("lightning")
	print("t_sky: %d checks, %d failed" % [checks, fails])
	if fails == 0: print("SKY OK (%d checks)" % checks)
	get_tree().quit(0 if fails == 0 else 1)

func _data() -> void:
	print("--- data")
	var bad: Array = []
	for k in DB.weathers():
		var e: Dictionary = DB.weather(k)
		for f in ["name", "tint", "wind", "calm"]:
			if not e.has(f): bad.append("%s has no %s" % [k, f])
		for f in ["col", "a", "len", "wide", "speed", "dir", "gap"]:
			if e.has("fall") and not e["fall"].has(f): bad.append("%s falls without %s" % [k, f])
		for f in ["col", "a", "drift"]:
			if e.has("veil") and not e["veil"].has(f): bad.append("%s has a veil without %s" % [k, f])
		if e.has("sound"):
			for i in [0, 2]:
				if not ResourceLoader.exists("res://assets/audio/amb/%s.ogg" % e["sound"][i]): bad.append("%s: no sound %s" % [k, e["sound"][i]])
		if (e.has("sight") or e.has("noise") or e.has("haze")) and String(e.get("note", "")) == "": bad.append("%s says nothing about what it does" % k)
	ok(bad.is_empty(), "%d kinds of weather are complete %s" % [DB.weathers().size(), bad])
	for t in ["thunder_near1", "thunder_near2", "thunder_far1", "thunder_far2", "thunder_far3"]:
		if not ResourceLoader.exists("res://assets/audio/sfx/%s.ogg" % t): bad.append(t)
	ok(bad.is_empty(), "the thunder is there %s" % [bad])
	var used := {}
	var lists := {}
	for r in DB.regions: lists["region " + String(r)] = DB.regions[r].get("weather", [])
	for b in DB.biomes:
		if DB.biomes[b] is Dictionary: lists["biome " + String(b)] = DB.biomes[b].get("weather", [])
	for id in ["eisenheim", "kreuzweg", "roadhouse", "rustpit", "seebad_luna", "bonefield"]: lists["map " + id] = DB.map(id).get("weather", [])
	for l in lists:
		for k in lists[l]:
			used[k] = true
			if DB.weather(String(k)).is_empty(): bad.append("%s: %s" % [l, k])
	ok(bad.is_empty(), "every list names kinds that exist %s" % [bad])
	ok(used.size() == DB.weathers().size(), "every kind comes up somewhere (%d of %d)" % [used.size(), DB.weathers().size()])

func _kinds_and_sheets() -> void:
	print("--- kinds and sheets")
	m.set_weather("snow")
	ok(m.weather == "rain" and G.state["weather"] == "rain", "snow is rain in Eisenheim")
	m.set_weather("sandstorm")
	ok(m.weather == "overcast", "no sandstorm where none belongs")
	m.set_weather("nonsense")
	ok(m.weather == "overcast", "an unknown kind is an overcast sky")
	m.set_weather("clear")
	ok(sky.fall_level() == 0.0 and sky.veil_level() == 0.0, "nothing falls from a clear sky")
	var bright: Color = m._modulate.color
	m.set_weather("storm")
	ok(sky.fall_level() == 1.0 and sky.veil_level() == 1.0, "a storm is there at once when a script calls it")
	ok(m._modulate.color.get_luminance() < bright.get_luminance() * 0.8, "it is darker than a clear day")
	m.set_weather("fog", true)
	ok(sky.fall_level() == 1.0, "weather that changes by itself fades: the rain still falls")
	for i in 40: sky._process(0.25)
	ok(sky.fall_level() == 0.0 and sky.veil_level() == 1.0 and is_same(sky._veil_of, DB.weather("fog")["veil"]), "ten seconds later there is only the fog")
	ok(m._modulate.color.is_equal_approx(m.amb_col) and sky.tint.is_equal_approx(Color(String(DB.weather("fog")["tint"]))), "and its light")
	G.settings["particles"] = 0
	m.set_weather("rain")
	ok(sky.fall_level() == 0.0 and sky.veil_level() == 1.0, "particles off: no rain is drawn, the haze stays")
	G.settings["particles"] = 1
	m.set_weather("rain")
	ok(sky.fall_level() == 1.0 and int(sky._fall.material.get_shader_parameter("layers")) == 1, "few particles: one layer of rain")
	G.settings.erase("particles")
	m.set_weather("rain")
	ok(int(sky._fall.material.get_shader_parameter("layers")) == 3, "full: three")
	# the room of the clinic
	m.player.teleport(m.free_hex_near(Vector2i(41, 15)))
	m._update_cutaway()
	for i in 6: sky._process(0.1)
	var r: Vector4 = sky._fall.material.get_shader_parameter("room")
	ok(m.in_zone_indoor() and r == Vector4(37, 12, 46, 19) and float(sky._fall.material.get_shader_parameter("room_k")) > 0.9, "no rain in the open room %s" % r)
	ok(Audio.weather_now() == "rain_roof", "it drums on the roof (%s)" % Audio.weather_now())
	m.player.teleport(m.free_hex_near(Vector2i(33, 27)))
	m._update_cutaway()
	for i in 6: sky._process(0.1)
	ok(Audio.weather_now() == "rain_light" and float(sky._fall.material.get_shader_parameter("room_k")) < 0.1, "outside it rains again (%s)" % Audio.weather_now())
	m.set_weather("clear")
	ok(Audio.weather_now() == "", "a clear sky is silent")
	await get_tree().process_frame

func _ground() -> void:
	print("--- wet ground")
	sky.wet = 0.0
	m.set_weather("rain")
	sky.pass_minutes(20)
	ok(sky.wet > 0.35 and sky.wet < 0.6, "twenty minutes of rain: %.2f wet" % sky.wet)
	for i in 30: sky._process(0.5)
	ok(sky._wet_node.visible and absf(sky._wet_s - sky.wet) < 0.01, "it shows on the ground")
	sky.pass_minutes(60)
	ok(sky.wet == 1.0, "an hour later everything stands in water")
	m.set_weather("overcast")
	sky.pass_minutes(60)
	var slow: float = 1.0 - sky.wet
	sky.wet = 1.0
	m.set_weather("clear")
	sky.pass_minutes(60)
	ok(slow > 0.2 and 1.0 - sky.wet > slow * 1.5, "it dries, faster in the sun (%.2f and %.2f in an hour)" % [slow, 1.0 - sky.wet])
	sky.pass_minutes(300)
	sky._ground(99.0)
	ok(sky.wet == 0.0 and not sky._wet_node.visible, "and is dry in the evening")
	var inside := Vector2i(41, 15)
	ok(not sky.open_at(inside) and sky.open_at(Vector2i(33, 27)), "the clinic has a roof, the square has none")

func _walk(a, from: Vector2, to: Vector2) -> void:
	## Puts somebody along a line in steps of a third of a metre, as walking does.
	var n := int(from.distance_to(to) / 0.33)
	for i in n + 1:
		var t := from.lerp(to, float(i) / n)
		a.position = MapView.w2s(t.x, t.y)
		sky._track()

func _mud() -> void:
	print("--- prints in wet soil")
	var spot := Vector2i(-1, -1)
	for y in range(4, m.h - 4):
		for x in range(4, m.w - 9):
			var good := spot.x < 0
			for i in 6:
				if good and (sky._pool[m.ti(Vector2i(x + i, y))] == 0 or not sky.open_at(Vector2i(x + i, y))): good = false
			if good: spot = Vector2i(x, y)
	ok(spot.x > 0, "there is soil in Eisenheim %s" % spot)
	var p := m.player
	var back := p.position
	sky.wet = 0.0
	_walk(p, Vector2(spot) + Vector2(0.5, 0.5), Vector2(spot) + Vector2(5.5, 0.5))
	ok(sky.prints() == 0, "dry soil takes none")
	sky.wet = 0.8
	_walk(p, Vector2(spot) + Vector2(5.5, 0.5), Vector2(spot) + Vector2(0.5, 0.5))
	var n: int = sky.prints()
	ok(n >= 5 and n <= 8, "five metres through the mud: %d prints" % n)
	_walk(p, Vector2(40.0, 15.0), Vector2(43.0, 15.0))
	ok(sky.prints() == n, "none in the clinic")
	m.set_weather("rain")
	sky.pass_minutes(60)
	ok(sky.prints() == 0, "an hour of rain washes them away")
	p.position = back
	await get_tree().process_frame

func _rules() -> void:
	print("--- rules")
	var a := Vector2i(33, 27)
	var far := Vector2i(33, 41)
	m.player.teleport(m.free_hex_near(a))
	m._update_cutaway()
	m.set_weather("clear")
	var clear_sight: float = m.sight_k(m.player)
	var px = m.ext["pathing"]
	var loud: float = px.noise_radius(m.player.hex, "run")
	ok(m.haze(a, far) == 0 and m.weather_sight() == 1.0, "clear: nothing")
	var last := 1.0
	for k in ["rain", "storm", "fog"]:
		m.set_weather(k)
		ok(m.sight_k(m.player) < clear_sight * last + 0.001 and m.weather_sight() == float(DB.weather(k)["sight"]), "%s: people see %d%% as far" % [k, int(round(m.weather_sight() * 100))])
		last = m.weather_sight()
	m.set_weather("storm")
	ok(px.noise_radius(m.player.hex, "run") < loud * 0.5, "the storm swallows steps (%.1f instead of %.1f)" % [px.noise_radius(m.player.hex, "run"), loud])
	ok(m.haze(a, a + Vector2i(3, 0)) == 0 and m.haze(a, far) > 5 and m.haze(a, far) <= int(DB.weather("storm")["haze_max"]), "a long shot loses %d points, a short one none" % m.haze(a, far))
	var gun := {"skill": "rifles", "range": 30, "acc": 0}
	var c: Dictionary = G.player
	c["skills"] = c.get("skills", {})
	var t0 := {"statuses": {}}
	var h0 := Rules.hit_chance(c, t0, 10, "torso", {"weapon": gun, "haze": 0})
	var h1 := Rules.hit_chance(c, t0, 10, "torso", {"weapon": gun, "haze": 10})
	var knife := {"skill": "melee", "melee": true, "acc": 0}
	ok(h0 - h1 == 10 or h1 == 5, "the haze goes off the chance to hit (%d, %d)" % [h0, h1])
	ok(Rules.hit_chance(c, t0, 1, "torso", {"weapon": knife, "haze": 10}) == Rules.hit_chance(c, t0, 1, "torso", {"weapon": knife}), "a blade does not care")
	ok(m.haze(Vector2i(40, 15), Vector2i(44, 15)) == 0, "none between two people in a house")
	m.player.teleport(m.free_hex_near(Vector2i(41, 15)))
	m._update_cutaway()
	ok(m.weather_sight() == 1.0 and px.noise_radius(m.player.hex, "run") > 0.0 and sky.noise_k(m.player.hex) == 1.0, "under a roof the storm changes nothing")
	m.player.teleport(m.free_hex_near(a))
	m._update_cutaway()
	m.set_weather("ash")
	ok(float(m.ext["survival"].exposure(m.player.hex)["dust"]) == 3.0, "ash is dust to breathe")
	m.set_weather("rain")
	ok(float(m.ext["survival"].exposure(m.player.hex)["dust"]) == 0.0, "rain is not")

func _lightning() -> void:
	print("--- lightning")
	m.set_weather("clear")
	for i in 40: sky._process(0.5)
	ok(sky.strikes == 0 or sky.flash == 0.0, "no lightning from a clear sky")
	m.set_weather("storm")
	m.paused = false
	var n: int = sky.strikes
	for i in 400: sky._process(0.1)
	m.paused = true
	ok(sky.strikes > n and sky.strikes - n <= 7, "%d flashes in forty seconds of storm" % (sky.strikes - n))
	for i in 100: sky._process(0.1)
	ok(sky.flash == 0.0 and sky._thunder.is_empty() and m._modulate.color.is_equal_approx(m.amb_col), "they go out again and the thunder has rolled")
	var b: int = sky.bolts
	sky.strike(1.0)
	sky._process(0.01)
	ok(sky.flash > 0.8 and m._modulate.color.get_luminance() > m.amb_col.get_luminance() * 1.3, "a near one lights the whole town")
	ok(sky.bolts == b + 1, "and comes down in view")
	ok(String(sky._thunder[0][1]).begins_with("thunder_near") and float(sky._thunder[0][0]) < 0.3, "with the thunder right behind it")
	for i in 60: sky._process(0.1)
	sky.strike(0.1)
	ok(String(sky._thunder[0][1]).begins_with("thunder_far") and float(sky._thunder[0][0]) > 5.0, "a far one takes its time (%.1f s)" % float(sky._thunder[0][0]))
	var near := 99
	for i in 60:
		var t := m.player.hex + Vector2i(randi_range(-16, 16), randi_range(-16, 16))
		if sky._bolt_ok(t):
			for a in m.actors:
				if not a.dead: near = mini(near, MapView.hex_dist(a.hex, t))
	ok(near >= 3, "never nearer than %d steps to anybody" % near)
	for i in 100: sky._process(0.1)
	G.settings["lightning"] = 0
	sky.strike(1.0)
	var top := 0.0
	var ups := 0
	var before := 0.0
	for i in 60:
		sky._process(0.03)
		if sky.flash > before + 0.01: ups += 1
		before = sky.flash
		top = maxf(top, sky.flash)
	ok(top < 0.4 and ups == 1, "soft: it brightens once, to %.2f" % top)
	G.settings.erase("lightning")
	await get_tree().process_frame

func _snow() -> void:
	print("--- snow in the mountains")
	await _wild("alpine_vaults", 3)
	m.set_weather("rain")
	ok(m.weather == "snow", "rain is snow up here")
	m.set_weather("storm")
	ok(m.weather == "snow", "a storm as well")
	ok(sky.cold and sky.snow >= sky.OLD_SNOW and sky._snow_node != null and sky._snow_node.visible, "old snow lies (%.2f)" % sky.snow)
	sky.pass_minutes(60)
	ok(sky.snow > 0.95, "an hour of snowfall covers everything")
	sky._ground(99.0)
	var white := 0
	for k in sky._caps:
		if float(sky._caps[k].get_shader_parameter("snow")) > 0.9: white += 1
	ok(white == sky._caps.size() and white >= 2, "it lies on things and on trees (%d materials)" % white)
	var plain := 0
	var bare := {}
	for pid in m.props:
		var pn = m.props[pid].get("node")
		var pat := Vector2i(int(m.props[pid]["def"]["x"]), int(m.props[pid]["def"]["y"]))
		if m.inside(pat) and not sky.open_at(pat): continue      # furniture under a roof: the wide land has houses
		if pn is Sprite2D and pn.material == null and not bool(m.props[pid]["def"].get("flat", false)) and not (String(m.props[pid]["def"]["prop"]) in sky.WARM):
			plain += 1
			bare[String(m.props[pid]["def"]["prop"])] = true
	ok(plain == 0, "on every one of them but the fires (%d without: %s)" % [plain, bare.keys()])
	var p := m.player
	var from := Vector2(p.hex) + Vector2(0.5, 0.5)
	var lane := Vector2.ZERO
	for y in range(6, m.h - 6):
		for x in range(6, m.w - 12):
			var good := lane == Vector2.ZERO
			for i in 6:
				var t := Vector2i(x + i, y)
				if good and (m.is_water(t) or m.lake_tile.has(t) or m.is_blocked(t)): good = false
			if good: lane = Vector2(x + 0.5, y + 0.5)
	_walk(p, from, from)
	_walk(p, lane, lane + Vector2(5, 0))
	_walk(p, lane + Vector2(5, 0), lane)
	var n: int = sky.prints()
	ok(n >= 9, "footprints there and back: %d" % n)
	sky.pass_minutes(90)
	ok(sky.prints() == 0, "new snow fills them")
	m.set_weather("clear")
	sky.pass_minutes(3000)
	ok(sky.snow == sky.OLD_SNOW, "two days of sun leave the old snow")
	# whole houses: the picture holds the walls too, and snow lies on the roof only
	var tops := 0
	for f in DirAccess.get_files_at("res://assets/roofs"):
		var nm := String(f).trim_suffix(".import")
		if not nm.ends_with(".png") or String(f).ends_with(".import") or nm.ends_with("_top.png") or not (nm.begins_with("t_") or nm.begins_with("tb_")): continue
		if not ResourceLoader.exists("res://assets/roofs/" + nm.trim_suffix(".png") + "_top.png"): tops -= 1000
		tops += 1
	ok(tops >= 21, "every whole house knows where its roof is (%d)" % tops)
	var hs := Sprite2D.new()
	sky.cap(hs, 2.0, "roof", 7.0, "t_house_6x7", null, DB.tex("roofs/t_house_6x7_top.png"))
	ok(hs.material != null and hs.material.get_shader_parameter("top_k") == 1.0 and hs.material.get_shader_parameter("top_tex") != null, "  and its snow is told")
	hs.free()
	# a thing in front of the player opens its window and gets its snow back
	var amb = m.ext["ambient"]
	var some: Sprite2D = null
	for pid in m.props:
		var pn = m.props[pid].get("node")
		if some == null and pn is Sprite2D and pn.material != null: some = pn
	var was: Material = some.material
	amb._window(some, true)
	var hole: bool = amb._hole_snow.values().has(some.material) and float((some.material as ShaderMaterial).get_shader_parameter("snow")) > 0.3
	amb._window(some, false)
	ok(hole and some.material == was, "the window in things that hide the player keeps the snow on them")

func _keep() -> void:
	print("--- kept")
	m.set_weather("snow")
	sky.snow = 0.9
	sky._store()
	await _wild("alpine_vaults", 5)
	ok(absf(sky.snow - 0.9) < 0.05, "the next valley is as white (%.2f)" % sky.snow)
	var st = JSON.parse_string(JSON.stringify(G.state["sky"]))
	ok(st is Dictionary and String(st["biome"]) == "mountains" and absf(float(st["snow"]) - sky.snow) < 0.01, "it goes into the save %s" % [st])
	await _wild("black_forest", 5)
	ok(m.weather == "rain" and not sky.cold and sky.snow == 0.0 and sky._snow_node == null, "down in the forest the same clouds bring rain")
	ok(sky.wet > 0.3, "and it has rained for a while (%.2f)" % sky.wet)
	m.set_weather("clear")
	G.state.erase("sky")
	await _wild("black_forest", 6)
	ok(sky.wet == 0.0, "a save from before the weather had a memory starts dry")
	await _wild("glass_heath", 4)
	m.set_weather("sandstorm")
	ok(m.weather == "sandstorm" and m.weather_sight() < 0.5 and float(m.ext["survival"].exposure(m.player.hex)["dust"]) >= 5.0, "a sandstorm on the heath: hardly any sight, dust to breathe")
	if DB.has_map("e2_b1"):
		await _enter("e2_b1")
		m.set_weather("storm")
		ok(m.weather == "clear" and sky.fall_level() == 0.0 and Audio.weather_now() == "" and m.weather_sight() == 1.0, "no weather in a bunker")
