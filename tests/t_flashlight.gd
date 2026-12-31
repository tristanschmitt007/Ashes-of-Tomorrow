extends Node
## The flashlight (headless):  godot --headless --path . -- --test=t_flashlight
##  * Data: the item, its status with an icon, its hint, its line in the help window, the lamp for the hand; a flashlight
##    lies in the player's footlocker in Eisenheim.
##  * The lamp (scripts/world/ext/flashlight.gd): nothing without one; L and F switch it; the cone lies ahead of the
##    figure in all eight facings, not behind or beside it, and ends at a wall; the lamp is seen in the left hand and
##    survives a rebuild of the figure (as does the player's own light); it stays on from map to map and goes out when
##    the lamp leaves the pack.
##  * The rules: by day it changes nothing. In the dark a target in reach is hit as by day, one beyond reach is not; the
##    carrier is hit as by day; enemies see the party from further away than by day instead of three quarters as far, a
##    sneaking player is found sooner, and nobody steals unseen under a burning lamp.
const Factions = preload("res://scripts/systems/factions.gd")
var main
var fails := 0
var gs: GameScreen
var m: MapView
var p: Actor
var fl

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _room(id: String, outdoor: bool) -> Dictionary:
	## A hall of 40 x 16 with a wall across at x = 6.
	var rows: Array = []
	var walls: Array = []
	for y in 16:
		rows.append("c".repeat(40))
		walls.append("      #" + " ".repeat(33))
	return {"id": id, "name": "Test " + id, "w": 40, "h": 16, "outdoor": outdoor, "dark": 14, "ambient": [0.25, 0.26, 0.28], "cutaway": "all",
		"floor": rows, "floor_key": {"c": "concrete"}, "walls": walls if not outdoor else [], "wall_key": {"#": "concrete"}, "props": [], "actors": [],
		"exits": [], "zones": [], "triggers": [], "spawns": {"default": [20, 8]}}

func _enter(id: String, def: Dictionary) -> void:
	G.state["maps"][id] = {"def": def}
	await gs.enter_map(id, "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	p = m.player
	fl = m.ext.get("flashlight")
	m.paused = true
	m.set_weather("clear")

func _key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	gs._unhandled_key_input(ev)

func _face(f: int) -> void:
	p.facing = f
	fl._sync(true)

func _ahead(f: int, d: float) -> Vector2i:
	return MapView.hex_at(MapView.hex_center(p.hex) + Vector2(cos(f * PI / 4.0), sin(f * PI / 4.0)) * d)

func _test_data() -> void:
	print("data")
	ok(DB.items.has("flashlight") and String(DB.items["flashlight"]["desc"]).find("L or F") >= 0, "the item says how it is switched")
	ok(DB.statuses.has("lamp") and DB.tex("ui/status/lamp.png") != null, "the status has its icon")
	var hints: Dictionary = DB.read_json("res://data/hints.json", {})
	ok(hints.has("lamp") and String(hints["lamp"]["text"]).find("L or F") >= 0, "there is a hint for it")
	ok(FileAccess.get_file_as_string("res://scripts/ui/windows/help.gd").find("\"L or F\"") >= 0, "the help window lists the keys")
	ok(DB.manifests["hands"].has("lamp") and DB.tex("hands/lamp.png") != null, "there is a lamp for the hand")
	var eis: Dictionary = DB.read_json("res://data/maps/eisenheim.json", {})
	var has := false
	for pr in eis.get("props", []):
		if String(pr.get("name", "")) != "Your footlocker": continue
		for it in pr.get("container", {}).get("items", []):
			if String(it[0]) == "flashlight": has = true
	ok(has, "one lies in the player's footlocker in Eisenheim")

func _test_lamp() -> void:
	print("the lamp")
	await _enter("t_fl_hall", _room("t_fl_hall", false))
	ok(fl != null and m.darkness() == 14, "a dark hall (darkness %d)" % m.darkness())
	# without one
	ok(not fl.has() and not fl.toggle() and not fl.on() and not bool(G.state.get("lamp_on", false)), "without a flashlight nothing is switched on")
	_key(KEY_L)
	ok(not fl.on() and not fl.cone().visible, "  nor with the key")
	# with one
	G.add_item(G.player, G.make_item("flashlight", 1))
	ok(fl.has() and not fl.on(), "with one in the pack it is still off")
	_key(KEY_L)
	ok(fl.on() and fl.shines() and bool(G.state["lamp_on"]), "L switches it on")
	ok(G.player["statuses"].has("lamp"), "  the status shows it")
	ok(fl.cone().visible and fl.cone().energy > 0.8, "  a cone of light is there (energy %.2f)" % fl.cone().energy)
	ok(p.has_lamp(), "  the lamp is seen in the left hand")
	_key(KEY_F)
	await get_tree().process_frame
	ok(not fl.on() and not fl.cone().visible and not G.player["statuses"].has("lamp") and not p.has_lamp(), "F switches it off again")
	ok(fl.toggle() and fl.on(), "and on")
	# where the light falls
	var wrong: Array = []
	for f in 8:
		_face(f)
		var a := _ahead(f, 5.0)
		var b := _ahead((f + 4) % 8, 5.0)
		var s := _ahead((f + 2) % 8, 5.0)
		if not fl.lit(a) or fl.lit(b) or fl.lit(s): wrong.append(f)
		if absf(angle_difference(fl.cone().rotation, f * PI / 4.0 + PI / 4.0)) > 0.01: wrong.append("turn %d" % f)
	ok(wrong.is_empty(), "in all eight facings the light falls ahead, not behind and not to the side %s" % str(wrong))
	ok(fl._root.position.distance_to(p.position) < 40.0, "the cone starts at the figure")
	_face(0)
	ok(fl.lit(Vector2i(25, 9)) and not fl.lit(Vector2i(23, 12)), "a little off the middle is lit, far off it is not")
	ok(fl.lit(MapView.neighbors(p.hex)[3]), "what stands right beside the lamp is lit")
	ok(absf(fl.reach() - fl.RANGE) < 0.01 and not fl.lit(Vector2i(34, 8)), "in the open the light reaches %d m and no further" % int(fl.RANGE))
	# a wall ends it
	p.teleport(Vector2i(10, 8))
	_face(4)
	ok(fl.reach() <= 4.75 and fl.reach() >= 3.25, "towards the wall, 3.25 m away, it ends on the wall (%.1f m)" % fl.reach())
	ok(not fl.lit(Vector2i(3, 8)) and not fl.reaches(Vector2i(3, 8)), "  and nothing behind the wall is lit")
	ok(fl.cone().texture_scale < 0.5 * fl.RANGE * fl.PXM / (fl.TEX / 2.0), "  the cone on the screen is that short too")
	_face(0)
	ok(absf(fl.reach() - fl.RANGE) < 0.01, "turned away from the wall it is long again")
	# the figure is rebuilt (other weapon, other coat): light and lamp stay
	var pl = m._player_light
	p.rebuild()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(is_instance_valid(pl) and pl.get_parent() == p, "a rebuilt figure keeps the player's own light")
	ok(p.has_lamp() and is_instance_valid(p._lamp) and p._lamp.get_parent() == p, "  and the lamp in the hand")
	# from map to map
	await _enter("t_fl_hall2", _room("t_fl_hall2", false))
	ok(fl.on() and fl.cone().visible and p.has_lamp(), "in the next place it is still on")
	# the lamp leaves the pack
	G.remove_item(G.player, "flashlight", 1)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(not fl.on() and not bool(G.state["lamp_on"]) and not fl.cone().visible and not p.has_lamp() and not G.player["statuses"].has("lamp"), "without the lamp the light is gone")
	G.add_item(G.player, G.make_item("flashlight", 1))
	# the hint
	G.state["hints"] = {"move": true, "interact": true}
	ok(gs.hints.wanted().has("lamp"), "in the dark, with a lamp that is off, the hint is due")
	fl.toggle()
	ok(not gs.hints.wanted().has("lamp"), "  and no longer once it burns")
	fl.toggle()

func _test_rules() -> void:
	print("the rules")
	DB.actors["t_fl_foe"] = {"name": "Straw Man", "sprite": "tp_raider", "portrait": "m_raider", "level": 1, "hp_max": 3000, "ac_base": 0,
		"attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1}, "skills": {"unarmed": 1, "melee": 1}, "team": "hostile", "tags": ["human"],
		"morale": 100, "flags": ["fearless"], "xp": 1, "desc": "Test actor."}
	var px = m.ext["pathing"]
	p.teleport(Vector2i(10, 8))
	_face(0)
	G.spawn("t_fl_foe", 16, 8)
	var near: Actor = m.actors[-1]
	near.teleport(Vector2i(16, 8))
	G.spawn("t_fl_foe", 25, 8)
	var far: Actor = m.actors[-1]
	far.teleport(Vector2i(25, 8))
	far.facing = 4
	near.facing = 4
	near.aware = false
	far.aware = false
	var w := Rules.weapon(G.player)
	ok(not bool(w.get("melee", false)) and int(w.get("range", 0)) >= 6, "the player has a gun (%s)" % String(w.get("name", "?")))
	# lamp off
	ok(not fl.on(), "lamp off")
	var d := m.darkness()
	ok(m.dark_for(p, near) == d and m.dark_for(near, p) == d and not m.lamp_shines(), "  darkness counts for every shot (%d)" % d)
	var c_off := Rules.hit_chance(G.player, near.c, 6, "torso", m.combat.shot_ctx(p, near, w))
	ok(is_equal_approx(m.sight_k(far), 0.75), "  enemies see three quarters as far")
	var sight := Rules.sight(far.c)
	var dist := MapView.hex_dist(p.hex, far.hex)
	ok(dist > int(sight * 0.75) and dist <= int(sight * fl.SEEN) and m.los(far.hex, p.hex), "  an enemy %d hexes away, sight %d" % [dist, sight])
	near.c["asleep"] = true                  # only the far one looks
	var found := false
	for i in 6:
		if px.detect(far, [p.hex]): found = true
	ok(not found and not m.in_combat, "  he does not see the party in the dark")
	ok(Factions.witnesses("", "hostile").is_empty(), "  and is no witness to what the player's hands do")
	# sneaking in front of the near one
	near.c.erase("asleep")
	far.c["asleep"] = true
	m.toggle_sneak()
	px._det.clear()
	for i in 3: px.detect(near, [p.hex])
	var m_off: float = px.meter(near)
	# lamp on
	px._det.clear()
	fl.toggle()
	ok(fl.shines() and m.lamp_shines(), "lamp on")
	for i in 3:
		if not m.in_combat: px.detect(near, [p.hex])
	var m_on: float = 1.0 if m.in_combat else float(px.meter(near))
	ok(m_on > m_off * 1.5 and m_off > 0.0, "  a sneaking player is noticed much sooner (%.2f against %.2f)" % [m_on, m_off])
	if m.in_combat: m.combat.stop()
	if p.sneaking: m.toggle_sneak()
	near.aware = false
	near.c["asleep"] = true
	far.c.erase("asleep")
	px._det.clear()
	ok(m.dark_for(p, near) == 0, "  a target in reach is hit as by day")
	var c_on := Rules.hit_chance(G.player, near.c, 6, "torso", m.combat.shot_ctx(p, near, w))
	ok(c_on > c_off, "    the chance to hit it rises (%d%% against %d%%)" % [c_on, c_off])
	ok(m.dark_for(p, far) == d, "  one beyond reach stays in the dark")
	ok(m.dark_for(near, p) == 0 and m.dark_for(far, p) == 0, "  whoever carries the lamp is hit as by day")
	_face(4)
	ok(m.dark_for(p, near) == 0 and not fl.lit(near.hex), "  the player turns the lamp on what they aim at")
	ok(m.dark_for(far, near) == d, "  for everybody else only what the cone shows right now counts")
	_face(0)
	ok(m.dark_for(far, near) == 0, "    which it does when the lamp points there")
	ok(is_equal_approx(m.sight_k(far), fl.SEEN), "  enemies see the light from further away than by day")
	ok(Factions.witnesses("", "hostile").has(far), "  under the lamp the far one is a witness")
	found = false
	for i in 6:
		if not found and px.detect(far, [p.hex]): found = true
	ok(found and m.in_combat and far.aware, "  and he comes for the light")
	m.combat.stop()
	for a in [near, far]: m._on_request("remove_actor", a.id)
	await get_tree().process_frame
	# outdoors: day and night
	await _enter("t_fl_yard", _room("t_fl_yard", true))
	G.state["time"] = 12 * 60
	await get_tree().process_frame
	await get_tree().process_frame
	ok(fl.on() and not fl.shines() and not fl.cone().visible, "by day the lamp burns and changes nothing (darkness %d)" % m.darkness())
	G.spawn("t_fl_foe", 26, 8)
	var day: Actor = m.actors[-1]
	day.teleport(Vector2i(26, 8))
	ok(m.dark_for(p, day) == m.darkness() and is_equal_approx(m.sight_k(day), 1.0), "  no rule is touched")
	G.state["time"] = 23 * 60
	await get_tree().process_frame
	await get_tree().process_frame
	ok(m.darkness() > 20 and fl.shines() and fl.cone().visible and fl.cone().energy > 1.0, "at night it shines (darkness %d)" % m.darkness())
	ok(m.dark_for(p, day) == 0 and is_equal_approx(m.sight_k(day), fl.SEEN), "  and counts")
	fl.toggle()
	ok(m.dark_for(p, day) == m.darkness() and is_equal_approx(m.sight_k(day), 0.75), "switched off, the night is the night again")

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
	await _test_lamp()
	await _test_rules()
	if fails == 0: print("FLASHLIGHT OK")
	else: print("FLASHLIGHT FAILED: ", fails)
	get_tree().quit()
