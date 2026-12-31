extends Node
## Walking with W A S D and aiming with the right mouse button (headless):  godot --headless --path . -- --test=t_freemove
##  * Keys: the eight key directions are the eight facings; the old keys W, A and S no longer toggle anything, G toggles
##    the gait, Ctrl sneaking, B attack mode, E uses what is near; help, hint and README say so.
##  * Walking (scripts/world/ext/freemove.gd): soft start and stop, the pace of a click-walk, slower when walking,
##    sneaking and aiming; the hex follows the feet and the table of who stands where stays right; every hex entered
##    counts as a step (triggers); walls stop the figure at a distance and let it slide; doors open, locked ones only
##    with the key; bystanders make way, others do not and are walked around; a trigger halts the walk until the keys
##    are let go; a click-walk, a teleport and a fight take the figure back.
##  * Aiming: only with a weapon; the figure holds it up and faces the cursor, also while walking; backwards the legs
##    step backwards; a tap is still a look; a left click attacks who is under the cursor and opens the fight in turns.
var main
var fails := 0
var gs: GameScreen
var m: MapView
var p: Actor
var px
var fm
const DT := 1.0 / 60.0

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _hall() -> Dictionary:
	## 34 x 22. Solid all round, a solid line at x = 16 with two doorways: (16, 6) a wooden door, (16, 15) a locked one.
	var rows: Array = []
	for y in 22:
		var s := ""
		for x in 34:
			var inside := x >= 1 and x <= 32 and y >= 1 and y <= 20
			if x == 16 and y != 6 and y != 15: inside = false
			s += "c" if inside else " "
		rows.append(s)
	return {"id": "t_fm_hall", "name": "Test hall", "w": 34, "h": 22, "outdoor": false, "dark": 0, "ambient": [0.9, 0.9, 0.9], "cutaway": "all",
		"floor": rows, "floor_key": {"c": "concrete"}, "walls": [], "wall_key": {"#": "concrete"},
		"props": [
			{"id": "d1", "x": 16, "y": 6, "door": {"type": "wood"}},
			{"id": "d2", "x": 16, "y": 15, "door": {"type": "metal", "key": "t_fm_key"}},
			{"id": "c1", "prop": "crate", "x": 5, "y": 18, "name": "Test Crate", "container": {"items": [["coin", 3]]}}],
		"actors": [], "exits": [], "zones": [],
		"triggers": [{"id": "tr1", "x": 24, "y": 3, "w": 1, "h": 6, "once": true, "do": ["set_flag('t_fm_trig')"]}],
		"spawns": {"default": [8, 10]}}

func _defs() -> void:
	var base := {"sprite": "tp_raider", "portrait": "m_raider", "level": 1, "attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1},
		"team": "neutral", "tags": ["human"], "desc": "Test actor.", "hp_max": 60, "xp": 1}
	var defs := {"t_fm_npc": {"name": "Bystander", "ai": "civilian"}, "t_fm_post": {"name": "Post", "ai": "civilian", "immobile": true},
		"t_fm_foe": {"name": "Straw Man", "hp_max": 3000, "ai": "civilian", "morale": 100, "flags": ["fearless"]}}
	for id in defs:
		var d: Dictionary = base.duplicate(true)
		d.merge(defs[id], true)
		DB.actors[id] = d
	DB.items["t_fm_key"] = {"id": "t_fm_key", "name": "Test Key", "type": "quest", "icon": "misc", "weight": 0, "value": 0, "desc": "Opens the test door."}

func spawn(tpl: String, x: int, y: int) -> Actor:
	G.spawn(tpl, x, y, "")
	return m.actors[-1]

func _key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	gs._unhandled_key_input(ev)
	px._unhandled_input(ev)

func _put(hx: Vector2i, face := 0) -> void:
	fm.test_keys = Vector2.ZERO
	p.teleport(hx)
	p.facing = face
	fm.active = false
	fm._v = Vector2.ZERO
	fm._wait_release = false
	fm._stop_n = p.stop_n

func _run(keys: Vector2, sec: float) -> void:
	## Hold keys for `sec` seconds of game time, stepping the walk by hand.
	fm.test_keys = keys
	for i in int(round(sec / DT)): fm.step(DT)

func _clear() -> float:
	## Smallest distance from the middle of the figure to a solid tile around it.
	var at: Vector2 = fm.pos()
	var best := 99.0
	for ty in range(int(floor(at.y)) - 1, int(floor(at.y)) + 2):
		for tx in range(int(floor(at.x)) - 1, int(floor(at.x)) + 2):
			if not m.is_blocked(Vector2i(tx, ty)): continue
			best = minf(best, at.distance_to(Vector2(clampf(at.x, tx, tx + 1.0), clampf(at.y, ty, ty + 1.0))))
	return best

func _occ_ok() -> bool:
	if m.occ.get(p.hex) != p: return false
	var n := 0
	for h in m.occ:
		if m.occ[h] == p: n += 1
	return n == 1 and p.hex == MapView.hex_at(fm.pos()) and not m.is_blocked(p.hex)

func _test_keys() -> void:
	print("keys")
	var want := {Vector2(1, 0): 7, Vector2(1, 1): 0, Vector2(0, 1): 1, Vector2(-1, 1): 2, Vector2(-1, 0): 3, Vector2(-1, -1): 4, Vector2(0, -1): 5, Vector2(1, -1): 6}
	var bad: Array = []
	for k in want:
		var d: Vector2 = fm.world_dir(k)
		if fm.face_of(d) != want[k] or absf(d.length() - 1.0) > 0.001: bad.append(k)
		var s := MapView.w2s(d.x, d.y)                    # on the screen it goes where the keys point
		if signf(s.x) != signf(k.x) and absf(s.x) > 0.01: bad.append(k)
		if signf(s.y) != signf(k.y) and absf(s.y) > 0.01: bad.append(k)
	ok(bad.is_empty(), "the eight key directions are the eight facings, and go where the keys point on the screen %s" % str(bad))
	ok(fm.world_dir(Vector2.ZERO) == Vector2.ZERO, "no key, no direction")
	# the old keys
	var sn := p.sneaking
	var wk := bool(G.player.get("walk", false))
	m.attack_mode = false
	_key(KEY_S); _key(KEY_A); _key(KEY_W); _key(KEY_D)
	ok(p.sneaking == sn and bool(G.player.get("walk", false)) == wk and not m.attack_mode, "W, A, S and D toggle nothing any more")
	_key(KEY_CTRL)
	ok(p.sneaking != sn, "Ctrl switches sneaking")
	_key(KEY_CTRL)
	_key(KEY_G)
	ok(bool(G.player.get("walk", false)) != wk, "G switches walking and running")
	_key(KEY_G)
	_key(KEY_B)
	ok(m.attack_mode, "B switches attack mode")
	_key(KEY_B)
	var help := FileAccess.get_file_as_string("res://scripts/ui/windows/help.gd")
	ok(help.find("W A S D") >= 0 and help.find("\"Ctrl\"") >= 0 and help.find("\"G\"") >= 0 and help.find("\"B\"") >= 0 and help.find("\"E\"") >= 0, "the help window lists the new keys")
	ok(help.find("[\"W\", \"Walk or run") < 0 and help.find("Press S to sneak") < 0, "  and none of the old ones")
	var hints: Dictionary = DB.read_json("res://data/hints.json", {})
	ok(String(hints["move"]["text"]).find("W A S D") >= 0 and String(hints["move"]["text"]).length() <= 190, "the first hint names W A S D (%d characters)" % String(hints["move"]["text"]).length())
	ok(FileAccess.get_file_as_string("res://README.md").find("`W` `A` `S` `D`") >= 0, "the README lists them")

func _test_walk() -> void:
	print("walking")
	_put(Vector2i(8, 10))
	var a0: Vector2 = fm.pos()
	fm.step(DT)
	ok(not fm.active and not p.free_move, "no key: the figure is left alone")
	_run(Vector2(1, 0), 0.05)
	var v1: float = fm._v.length()
	ok(fm.active and p.free_move and v1 > 0.5 and v1 < fm.RUN * 0.5, "a key starts the walk softly (%.1f m/s after 0.05 s)" % v1)
	_run(Vector2(1, 0), 0.45)
	var full: float = fm.RUN * px.pace(p, p.hex)             # the floor counts, as on a click-walk
	ok(absf(fm._v.length() - full) < 0.05 and absf(p.speed * p.pace - full) < 0.01 and p.moving, "then at the pace of a click-walk on this floor (%.2f m/s)" % fm._v.length())
	var d: Vector2 = fm.pos() - a0
	ok(d.x > 0.5 and d.y < -0.5 and absf(d.x + d.y) < 0.05, "D goes to the right of the screen (%.2f, %.2f)" % [d.x, d.y])
	ok(p.facing == 7, "the figure faces that way (%d)" % p.facing)
	ok(_occ_ok(), "the hex is the one under the feet, and the table of who stands where is right")
	ok(fm.steps >= 1 and p.position.distance_to(MapView.w2s(fm.pos().x, fm.pos().y)) < 0.01, "hexes were entered (%d), the figure is drawn where it stands" % fm.steps)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(p._anim == "walk", "the legs walk")
	# stop
	var a1: Vector2 = fm.pos()
	_run(Vector2.ZERO, 0.3)
	var slide: float = fm.pos().distance_to(a1)
	ok(not fm.active and not p.free_move and not p.moving and slide > 0.05 and slide < 0.5, "letting go stops it softly (%.2f m further)" % slide)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(p._anim == "idle", "the figure stands")
	# turning
	_put(Vector2i(8, 10), 7)
	fm.test_keys = Vector2(-1, 0)
	fm.step(DT)
	var f1 := p.facing
	_run(Vector2(-1, 0), 0.4)
	ok((f1 == 6 or f1 == 0) and p.facing == 3, "turning round goes an eighth at a time (first %d, then %d)" % [f1, p.facing])
	# gaits
	_put(Vector2i(8, 10))
	_run(Vector2(0, 1), 0.6)
	var run: float = fm._v.length()
	G.player["walk"] = true
	_run(Vector2(0, 1), 0.4)
	var walk: float = fm._v.length()
	G.player["walk"] = false
	p.sneaking = true
	_run(Vector2(0, 1), 0.4)
	var sneak: float = fm._v.length()
	p.sneaking = false
	ok(absf(walk / run - px.WALK_K) < 0.02 and absf(sneak / run - fm.SNEAK_K) < 0.02, "walking and sneaking are slower (run %.1f, walk %.1f, sneak %.1f m/s)" % [run, walk, sneak])

func _test_walls() -> void:
	print("walls, doors, people")
	# straight into the solid line at x = 16
	_put(Vector2i(13, 10))
	var worst := 99.0
	for i in 120:
		fm.test_keys = Vector2(1, 1)                 # keys right and down: along +x on the ground
		fm.step(DT)
		worst = minf(worst, _clear())
	ok(worst >= fm.RADIUS - 0.001 and fm.pos().x < 16.0 - fm.RADIUS + 0.01 and fm.pos().x > 15.5, "a wall stops the figure %.2f m before it (x %.2f)" % [worst, fm.pos().x])
	ok(_occ_ok() and p.hex.x == 15, "it stands on the last free hex")
	ok(fm._v.length() < 0.6 and not p.moving, "pressed against the wall it stands instead of walking on the spot")
	# along it
	_put(Vector2i(13, 10))
	var y0: float = fm.pos().y
	worst = 99.0
	for i in 45:
		fm.test_keys = Vector2(1, 0)                 # right on the screen: +x and -y on the ground
		fm.step(DT)
		worst = minf(worst, _clear())
	ok(worst >= fm.RADIUS - 0.001 and fm.pos().y < y0 - 1.5 and fm.pos().x < 16.0 and fm.pos().x > 15.6, "at an angle it slides along the wall (%.2f m along, %.2f m clear)" % [y0 - fm.pos().y, worst])
	ok(_occ_ok(), "the hex still follows")
	# the corner of the map, sub-steps on a slow frame
	_put(Vector2i(2, 2))
	worst = 99.0
	for i in 12:
		fm.test_keys = Vector2(-1, 0)
		fm.step(0.1)
		worst = minf(worst, _clear())
	ok(worst >= fm.RADIUS - 0.001 and _occ_ok(), "slow frames do not carry it into a wall (%.2f m clear)" % worst)
	# the wooden door
	var d1: Dictionary = m.props["d1"]
	_put(Vector2i(13, 6))
	ok(not d1["def"]["door"].get("open", false), "the wooden door is closed")
	var opened_at := -1.0
	for i in 90:
		fm.test_keys = Vector2(1, 1)
		fm.step(DT)
		if opened_at < 0.0 and d1["def"]["door"].get("open", false): opened_at = fm.pos().x
	ok(opened_at > 0.0 and opened_at < 16.0, "it opens before the figure is in it (at x %.2f)" % opened_at)
	ok(fm.pos().x > 17.0 and _occ_ok(), "and the figure walks through (x %.2f)" % fm.pos().x)
	# the locked one
	var d2: Dictionary = m.props["d2"]
	_put(Vector2i(13, 15))
	_run(Vector2(1, 1), 1.2)
	ok(not d2["def"]["door"].get("open", false) and fm.pos().x < 16.0, "a locked door stays shut without the key")
	G.add_item(G.player, G.make_item("t_fm_key", 1))
	_put(Vector2i(13, 15))
	_run(Vector2(1, 1), 1.4)
	ok(d2["def"]["door"].get("open", false) and fm.pos().x > 17.0, "with the key it opens and lets the figure through")
	# a bystander makes way
	_put(Vector2i(4, 4))
	var npc := spawn("t_fm_npc", 7, 4)
	var sw: int = px.swaps
	_run(Vector2(1, 1), 1.2)
	ok(px.swaps > sw and fm.pos().x > 7.5 and npc.hex != p.hex and m.occ.get(npc.hex) == npc and _occ_ok(), "a bystander makes way (%d swaps)" % (px.swaps - sw))
	m._on_request("remove_actor", npc.id)
	# somebody who does not
	_put(Vector2i(4, 14))
	var post := spawn("t_fm_post", 7, 14)
	post.c["immobile"] = true
	ok(not px.can_swap(p, post), "a post does not make way")
	var same := false
	var near := 99.0
	for i in 100:
		fm.test_keys = Vector2(1, 1)
		fm.step(DT)
		if p.hex == post.hex: same = true
		near = minf(near, fm.pos().distance_to(MapView.s2w(post.position)))
	ok(not same and near >= fm.BODY - 0.001 and m.occ.get(post.hex) == post and _occ_ok(), "the figure never stands on its hex and keeps %.2f m away" % near)
	_put(Vector2i(4, 14))
	_run(Vector2(-1, 1), 0.1)                     # a step to the side first: +y on the ground
	_run(Vector2.ZERO, 0.2)
	var side: float = fm.pos().y - 14.5
	same = false
	for i in 110:
		fm.test_keys = Vector2(1, 1)
		fm.step(DT)
		if p.hex == post.hex: same = true
	ok(side > 0.1 and side < 0.5 and fm.pos().x > 8.0 and not same and _occ_ok(), "%.2f m off the middle it slides round the post (x %.2f)" % [side, fm.pos().x])
	_put(Vector2i(4, 14))
	same = false
	near = 99.0
	for i in 130:
		fm.test_keys = Vector2(1, 1)
		fm.step(DT)
		if p.hex == post.hex: same = true
		near = minf(near, fm.pos().distance_to(MapView.s2w(post.position)))
	ok(fm.pos().x > 8.0 and not same and near >= fm.BODY - 0.001 and _occ_ok(), "straight at the post it goes round as well (x %.2f, %.2f m clear)" % [fm.pos().x, near])
	m._on_request("remove_actor", post.id)

func _test_takeover() -> void:
	print("triggers and taking the figure back")
	G.set_flag("t_fm_trig", false)
	_put(Vector2i(20, 5))
	_run(Vector2(1, 1), 2.0)
	var at: float = fm.pos().x
	ok(G.flag("t_fm_trig") and at > 24.0 and at < 25.6, "a trigger fires when its hex is entered and halts the walk (x %.2f)" % at)
	_run(Vector2(1, 1), 0.5)
	ok(absf(fm.pos().x - at) < 0.01, "the keys must be let go once")
	_run(Vector2.ZERO, 0.1)
	_run(Vector2(1, 1), 0.5)
	ok(fm.pos().x > at + 0.8, "then the walk goes on")
	# a click-walk takes over
	_put(Vector2i(20, 12))
	_run(Vector2(1, 0), 0.4)
	fm.test_keys = Vector2.ZERO
	var off := p.position.distance_to(MapView.hex_pos(p.hex))
	px.go_hex(Vector2i(26, 12))
	fm.step(DT)
	ok(not p.free_move and not fm.active and p.moving and p.path.size() > 0, "a click walks the path from where the figure stands (%.0f px off the middle of its hex)" % off)
	# the keys take a click-walk over
	_run(Vector2(-1, 0), 0.2)
	ok(fm.active and p.free_move and p.path.is_empty() and _occ_ok(), "the keys take a click-walk over")
	# a halt from a script
	_run(Vector2(-1, 0), 0.3)
	p.stop()
	fm.step(DT)
	ok(fm._v == Vector2.ZERO and fm._wait_release, "a script that stops the player stops the walk")
	# a window
	_put(Vector2i(20, 12))
	_run(Vector2(-1, 0), 0.3)
	m.paused = true
	var w0: Vector2 = fm.pos()
	_run(Vector2(-1, 0), 0.3)
	ok(fm.pos() == w0 and not p.moving, "nothing moves while a window is open")
	m.paused = false
	# E
	_put(Vector2i(5, 17), 1)
	var opened := [false]
	var cb := func(what, _arg): if String(what) == "loot": opened[0] = true
	G.request.connect(cb)
	ok(fm.use_near() and opened[0], "E opens the crate the figure stands at")
	G.request.disconnect(cb)
	gs.close_window()
	m.paused = false
	_put(Vector2i(8, 10))
	ok(not fm.use_near(), "with nothing in reach it does nothing")

func _test_aim() -> void:
	print("aiming")
	_put(Vector2i(8, 10), 0)
	for sl in G.player["eq"].keys():
		if G.player["eq"][sl] is Dictionary and DB.item(G.player["eq"][sl]["id"]).has("weapon"): G.unequip(G.player, sl)
	p.rebuild()
	ok(not fm.armed() and not fm.aim_press() and not fm.aiming, "without a weapon the right button does not aim")
	var gun := G.make_item("rifle_hunting", 1)
	gun["ammo"] = 4
	G.add_item(G.player, gun)
	G.equip(G.player, gun, G.slot_for(gun))
	p.rebuild()
	p._sync_hand(true)
	await get_tree().process_frame
	ok(fm.armed() and p.carried() != "", "a rifle in the hand")
	fm.test_keys = Vector2.ZERO
	fm.test_mouse = MapView.hex_pos(Vector2i(8, 4))        # straight "up" the ground: -y
	ok(fm.aim_press() and fm.aiming, "with one it does")
	for i in 30: fm.step(DT)
	ok(p.facing == 6 and p.aim_pose, "the figure turns to the cursor and has the weapon up (facing %d)" % p.facing)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(p._cur_frame == Actor.AIM_COL, "it shows the aiming frame (column %d)" % p._cur_frame)
	# walking while aiming
	_run(Vector2(1, 1), 0.6)                               # +x on the ground, the cursor is towards -y
	ok(fm.active and p.facing != 0 and absf(fm._v.length() - fm.RUN * fm.AIM_K * px.pace(p, p.hex)) < 0.05, "walking, it keeps facing the cursor and goes slower (%.1f m/s, facing %d)" % [fm._v.length(), p.facing])
	fm.test_mouse = MapView.w2s(fm.pos().x - 6.0, fm.pos().y)
	_run(Vector2(1, 1), 0.5)
	ok(p.facing == 4 and p.free_back, "against the way it faces the legs step backwards")
	_run(Vector2.ZERO, 0.3)
	ok(not fm.aim_release() and not fm.aiming and not p.aim_pose, "letting the button go lowers the weapon; after a long hold that is no look")
	ok(fm.aim_press(), "pressed again")
	fm.step(DT)
	ok(fm.aim_release(), "a short tap is still a look")
	# only what shoots or flies is aimed: with a blade or a club in the hand the right button looks, as without a weapon
	for it: Array in [["knife", false], ["machete", false], ["spear", false], ["knuckles", false], ["sledgehammer", false], ["knife_throwing", true], ["molotov", true], ["pistol_9mm", true]]:
		var w := G.make_item(it[0], 1)
		G.add_item(G.player, w)
		G.equip(G.player, w, "weapon")
		p._sync_hand(true)
		var up: bool = fm.aim_press()
		for i in 12: fm.step(DT)
		ok(up == it[1] and fm.aiming == it[1] and p.aim_pose == it[1], "%s: the right button %s" % [it[0], "aims" if it[1] else "does not raise it"])
		fm.aim_release()
	fm.test_mouse = MapView.hex_pos(Vector2i(8, 4))
	ok(fm.aim_press(), "aiming with the pistol")
	G.equip(G.player, G.player["inv"].filter(func(x): return x["id"] == "machete")[0], "weapon")
	fm.step(DT)
	ok(not fm.aiming and not p.aim_pose, "drawing the machete instead ends it")
	G.equip(G.player, gun, "weapon")
	p._sync_hand(true)
	fm.step(DT)
	# the shot opens the fight
	_put(Vector2i(8, 10), 0)
	var foe := spawn("t_fm_foe", 12, 10)
	fm.test_mouse = foe.position
	fm.aim_press()
	_run(Vector2(0, 1), 0.3)
	m.hover_actor = foe
	var ammo0 := int(G.player["eq"]["weapon"].get("ammo", 0))
	ok(not m.in_combat and ammo0 > 0, "no fight yet, the rifle is loaded (%d)" % ammo0)
	fm.fire()
	ok(m.in_combat and m.combat.order.has(p) and m.combat.order.has(foe), "a left click on somebody opens the fight")
	fm.step(DT)
	ok(not fm.active and not fm.aiming and not p.free_move, "the fight takes the figure back")
	await get_tree().create_timer(1.2).timeout
	ok(int(G.player["eq"]["weapon"].get("ammo", 0)) == ammo0 - 1, "the first shot is fired")
	ok(p.position.distance_to(MapView.hex_pos(p.hex)) < 1.5, "in the fight the figure stands on the middle of its hex")
	_run(Vector2(1, 0), 0.3)
	ok(not fm.active and p.position.distance_to(MapView.hex_pos(p.hex)) < 1.5, "the keys do not walk during a fight")
	ok(not fm.aim_press(), "nor does the right button aim")
	m.combat.stop()
	fm.test_mouse = null
	fm.test_keys = null

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	_defs()
	G.state["maps"]["t_fm_hall"] = {"def": _hall()}
	await gs.enter_map("t_fm_hall", "default")
	for i in 3: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	p = m.player
	px = m.ext.get("pathing")
	fm = m.ext.get("freemove")
	ok(fm != null, "the map has the extension")
	if fm != null:
		fm.set_process(false)                      # the test steps the walk by hand
		m.set_process(false)                       # no clock, no AI
		m.paused = false
		_test_keys()
		await _test_walk()
		_test_walls()
		_test_takeover()
		await _test_aim()
	if fails == 0: print("FREEMOVE OK")
	else: print("FREEMOVE FAILED: ", fails)
	get_tree().quit()
