extends Node
## Fire (headless):  godot --headless --path . -- --test=t_fire
##  * Data: the burning props name their flame, the frames exist, wood says what it is for, the dead fire of the Fallen
##    Star stays dead.
##  * A campfire of the player's own (scripts/world/ext/fire.gd): refused without wood, in a fight and where there is no
##    room; three pieces give a fire beside the player with flame, light, warmth and a place to cook; it is fed, burns
##    down with the clock, is lit again, put out and cleared away; it is still there after a visit elsewhere, and cold
##    when its time ran out meanwhile.
##  * Every script behind the options of the fire's dialogue does what the option says.
##  * Ground that burns: a fire bottle sets the hexes round its target alight, for three rounds; who stands there
##    catches fire and carries flames, a machine does not; paths lead round it; water does not burn.
const FireExt = preload("res://scripts/world/ext/fire.gd")
const Survival = preload("res://scripts/systems/survival.gd")
var main
var fails := 0
var gs: GameScreen
var m: MapView
var p: Actor
var fire

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _field(id: String, extra: Array = []) -> Dictionary:
	## Open concrete, 24 x 16, with a pool at the right and a planked corner at the bottom left.
	var rows: Array = []
	for y in 16:
		var r := ""
		for x in 24: r += "w" if x >= 20 else ("p" if x < 5 and y > 10 else "c")
		rows.append(r)
	return {"id": id, "name": "Test " + id, "w": 24, "h": 16, "outdoor": true, "ambient": [0.6, 0.6, 0.6],
		"floor": rows, "floor_key": {"c": "concrete", "w": "water", "p": "wood_planks"}, "walls": [], "wall_key": {}, "props": extra, "actors": [],
		"exits": [], "zones": [], "triggers": [], "spawns": {"default": [10, 8]}}

func _enter(id: String, def: Dictionary = {}) -> void:
	if not def.is_empty(): G.state["maps"][id] = {"def": def}
	await gs.enter_map(id, "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	p = m.player
	fire = m.ext.get("fire")
	m.paused = true
	m.set_weather("clear")

func _wood(n: int) -> void:
	G.remove_item(G.player, "wood", G.count_item(G.player, "wood"))
	if n > 0: G.add_item(G.player, G.make_item("wood", n))

func _camp() -> String:
	for pid in m.props:
		if m.props[pid]["def"].get("camp", false) and not m.props[pid]["def"].get("removed", false): return pid
	return ""

func _lights_of(pid: String) -> int:
	var n := 0
	for L in m.lights:
		if L.get("prop") is Dictionary and is_same(L["prop"], m.props.get(pid)): n += 1
	return n

func _poll() -> void:
	fire._poll = 0.0
	await get_tree().process_frame
	await get_tree().process_frame

func _test_data() -> void:
	print("data")
	for k in ["campfire", "fire_barrel"]:
		ok(DB.props.get(k, {}).get("fire") is Dictionary, "%s has a flame" % k)
	ok(DB.props.has("campfire_out") and not DB.props["campfire_out"].has("fire"), "a burnt out campfire has none")
	var man: Dictionary = DB.read_json("res://assets/fx/manifest.json", {})
	for k in ["flame", "flame_low"]:
		var t := DB.tex("fx/%s.png" % k)
		var e: Dictionary = man.get(k, {})
		ok(t != null and e.has("frame") and int(e.get("frames", 0)) >= 16 and t.get_width() == int(e["frame"][0]) * int(e["cols"]) and t.get_height() >= int(ceil(float(e["frames"]) / float(e["cols"]))) * int(e["frame"][1]),
			"the frames of %s fill their sheet (%s)" % [k, str(e)])
	ok(DB.tex("fx/ember.png") != null and DB.tex("fx/smoke.png") != null, "sparks and smoke have their pictures")
	var u: Dictionary = DB.items["wood"].get("use", {})
	ok((u.get("do", []) as Array).has("campfire_build()") and u.get("keep", false), "wood can be used to build a fire")
	var cold := ""
	for pr in DB.read_json("res://data/maps/fallen_star.json", {}).get("props", []):
		if String(pr.get("id", "")) == "fs_vigil": cold = String(pr["prop"])
	ok(cold == "campfire_out", "the cold fire ring of the Fallen Star is cold (%s)" % cold)

func _test_camp() -> void:
	print("a campfire of the player's own")
	await _enter("t_fire_a", _field("t_fire_a", [{"prop": "campfire", "id": "theirs", "x": 4, "y": 3}, {"prop": "fire_barrel", "id": "barrel", "x": 7, "y": 3}, {"prop": "campfire", "id": "unlit", "x": 12, "y": 2, "lit": false}]))
	ok(fire != null and fire.is_lit("theirs") and fire.is_lit("barrel") and not fire.is_lit("unlit"), "fires on the map burn, one marked as unlit does not")
	_wood(2)
	ok(fire.build() == "" and _camp() == "" and G.count_item(G.player, "wood") == 2, "two pieces of wood are not enough, and are kept")
	_wood(9)
	m.combat.active = true
	ok(fire.build() == "" and G.count_item(G.player, "wood") == 9, "no fire is built in a fight")
	m.combat.active = false
	p.teleport(Vector2i(2, 13))
	ok(fire.spot() is String and fire.build() == "", "nor on a wooden floor")
	p.teleport(Vector2i(10, 8))
	p.facing = 0
	var warm0: bool = Survival.rest_spot(m)["fire"]
	var t0 := int(G.state["time"])
	var it = null
	for e in G.player["inv"]:
		if String(e["id"]) == "wood": it = e
	G.use_item(G.player, it)
	for i in 2: await get_tree().process_frame
	var pid := _camp()
	ok(pid != "" and G.count_item(G.player, "wood") == 9 - FireExt.NEED, "USE on the wood builds a fire for %d pieces" % FireExt.NEED)
	if pid == "": return
	var pd: Dictionary = m.props[pid]["def"]
	ok(MapView.hex_dist(Vector2i(int(pd["x"]), int(pd["y"])), p.hex) == 1 and int(G.state["time"]) == t0 + FireExt.BUILD_MIN, "  beside the player, in %d minutes" % FireExt.BUILD_MIN)
	ok(fire.is_lit(pid) and _lights_of(pid) == 1, "  it burns and gives light")
	ok(is_equal_approx(fire.hours_left(pd), FireExt.BURN / 60.0) and fire.state_of(pd) == "lit", "  for %.1f hours" % fire.hours_left(pd))
	ok(String(pd.get("dialogue", DB.props["campfire"].get("dialogue", ""))) == "campfire", "  and can be spoken to")
	ok(m.is_blocked(Vector2i(int(pd["x"]), int(pd["y"]))), "  nobody walks through it")
	ok(not warm0 and Survival.rest_spot(m)["fire"], "  its warmth counts for a rest")
	# the options of the dialogue, by their scripts
	G.ctx["prop"] = pd
	ok(G.fire_state() == "lit", "the dialogue knows it is lit")
	G.campfire_feed()
	ok(G.count_item(G.player, "wood") == 9 - FireExt.NEED - 1 and is_equal_approx(fire.hours_left(pd), (FireExt.BURN + FireExt.FEED) / 60.0), "one more piece adds %d hours" % (FireExt.FEED / 60))
	for i in 5: G.campfire_feed()
	ok(fire.hours_left(pd) <= FireExt.FULL / 60.0 and G.count_item(G.player, "wood") > 0, "a full hearth takes no more (%.1f hours, %d wood left)" % [fire.hours_left(pd), G.count_item(G.player, "wood")])
	G.state["time"] = int(pd["fuel"]) - 30
	ok(G.fire_state() == "low", "half an hour before the end it is low")
	await _enter("t_fire_b", _field("t_fire_b"))
	ok(_camp() == "", "another map has no fire")
	await _enter("t_fire_a")
	ok(_camp() == pid and fire.is_lit(pid) and _lights_of(pid) == 1, "back again it still burns")
	pd = m.props[pid]["def"]
	G.ctx["prop"] = pd
	G.state["time"] = int(pd["fuel"]) + 1
	await _poll()
	ok(not fire.is_lit(pid) and _lights_of(pid) == 0 and G.fire_state() == "cold" and String(pd["prop"]) == "campfire_out", "when the wood is gone it is cold and dark")
	_wood(0)
	G.campfire_light()
	ok(G.fire_state() == "cold", "without wood it stays cold")
	_wood(3)
	G.campfire_light()
	ok(G.fire_state() != "cold" and fire.is_lit(pid) and _lights_of(pid) == 1 and G.count_item(G.player, "wood") == 2, "one piece lights it again")
	await _enter("t_fire_b")
	G.state["time"] = int(pd["fuel"]) + 60
	await _enter("t_fire_a")
	pd = m.props[pid]["def"]
	G.ctx["prop"] = pd
	ok(not fire.is_lit(pid) and G.fire_state() == "cold" and _lights_of(pid) == 0, "it burnt down while the party was away")
	G.campfire_light()
	G.campfire_douse()
	ok(G.fire_state() == "cold" and not fire.is_lit(pid), "it can be put out")
	G.campfire_clear()
	for i in 2: await get_tree().process_frame
	ok(_camp() == "" and not m.is_blocked(Vector2i(int(pd["x"]), int(pd["y"]))), "and cleared away")
	await _enter("t_fire_b")
	await _enter("t_fire_a")
	ok(_camp() == "", "  for good")
	ok(fire.is_lit("theirs"), "the fire of others burns on")
	G.ctx["prop"] = m.props["theirs"]["def"]
	ok(G.fire_state() == "world", "  and is not the player's to feed or douse")

func _test_dialogue() -> void:
	print("the dialogue")
	var d: Dictionary = DB.read_json("res://data/dialogues/generic.json", {}).get("campfire", {})
	ok(d.get("nodes", {}).size() == 4, "four states of a fire")
	var bad: Array = []
	for n in d.get("nodes", {}):
		for o in d["nodes"][n].get("options", []):
			for e in o.get("do", []):
				var fn := String(e).get_slice("(", 0)
				if not G.has_method(fn): bad.append(fn)
	ok(bad.is_empty(), "every option has its script %s" % [bad])
	m.interact(m.props["theirs"])
	for i in 2: await get_tree().process_frame
	ok(gs.window_name == "dialogue", "a click on a fire opens it (%s)" % gs.window_name)
	gs.close_window()

func _test_ground() -> void:
	print("burning ground")
	await _enter("t_fire_c", _field("t_fire_c"))
	G.spawn("raider_bruiser", 14, 8)
	var man: Actor = m.actors[-1]
	man.teleport(Vector2i(14, 8))
	G.spawn("boss_line_sentry", 14, 11)
	var bot: Actor = m.actors[-1]
	bot.teleport(Vector2i(15, 8))
	for a in [man, bot]:
		a.c["hp"] = 5000
		a.c["statuses"].erase("burning")
	var w: Dictionary = Rules.weapon_of({"id": "molotov"})
	w["dmg"] = [1, 1]
	w["on_hit"] = []
	w.erase("status")	# (without it the hit itself sets fire to nobody: what burns here burns because of the ground)
	m.combat._blast(p, Vector2i(14, 8), w)
	ok(fire.burning(Vector2i(14, 8)) and fire._ground.size() == 7, "a fire bottle leaves seven burning hexes (%d)" % fire._ground.size())
	await _poll()
	ok(man.c["statuses"].has("burning"), "who stands in it burns")
	ok(fire._on_actor.has(man.get_instance_id()), "  and is seen burning")
	ok(Rules.has_flag(bot.c, "mechanical") and fire.burning(bot.hex) and not bot.c["statuses"].has("burning"), "a machine does not catch fire (%s %s %s)" % [bot.c.get("name", ""), bot.c.get("flags", []), fire.burning(bot.hex)])
	var way: Array = m.find_path(Vector2i(10, 8), Vector2i(17, 8), p)
	var through := 0
	for t in way: through += 1 if fire.burning(t) else 0
	ok(way.size() > 0 and through == 0, "a way across the fire leads round it (%d hexes)" % way.size())
	for i in FireExt.GROUND_ROUNDS - 1: fire._on_turn(p)
	ok(fire.burning(Vector2i(14, 8)), "it burns on for a while")
	fire._on_turn(p)
	ok(fire._ground.is_empty(), "after %d rounds it is out" % FireExt.GROUND_ROUNDS)
	fire.ignite(Vector2i(20, 8), 1)
	var wet := false
	for t in fire._ground: wet = wet or m.floor_type[t.y * m.w + t.x] == "water"
	ok(not wet and fire._ground.size() > 0, "water does not burn (%d hexes at the shore do)" % fire._ground.size())
	m.paused = false
	for t in fire._ground: fire._ground[t]["t"] = 0.0
	for i in 2: await get_tree().process_frame
	ok(int(fire._ground.values()[0]["rounds"]) == FireExt.GROUND_ROUNDS - 1 if not fire._ground.is_empty() else false, "outside a fight the seconds count as rounds")
	m.paused = true
	man.c["statuses"].erase("burning")
	for t in fire._ground.keys(): fire._put_out(t)
	await _poll()
	ok(not fire._on_actor.has(man.get_instance_id()), "when the fire on a figure is out, so are its flames")
	var n0 := m.fx.get_child_count()
	fire.jet(p.position, man.position)
	ok(m.fx.get_child_count() > n0, "a flamethrower shoots a jet of fire")

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	_test_data()
	await _test_camp()
	await _test_dialogue()
	await _test_ground()
	if fails == 0: print("FIRE OK")
	else: print("FIRE FAILED: ", fails)
	get_tree().quit()
