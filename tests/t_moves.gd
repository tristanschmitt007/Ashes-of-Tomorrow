extends Node
## Movements by kind of weapon (headless):  godot --headless --path . -- --test=t_moves
##  * Data: every figure with extra poses has the sheet <id>_y with six movements of their own (a pistol fired with
##    one hand, a stab, a spear thrust, a heavy blow with both hands, a shot from the hip, a shot from the shoulder);
##    the two figures the player walks also have <id>_w, walking with the gun held up. The tracks say where the weapon
##    points in those frames, and long melee weapons have a track of their own for being carried with both hands.
##  * In the game (scripts/world/actor.gd strike, reload_move, aim_cols): the weapon in the hand decides which
##    movement an attack plays; a figure without the frames plays the plain one; shells are reloaded one by one;
##    holding a weapon up uses the first frame of its movement, and the player walks with the gun up.
const Hands = preload("res://scripts/systems/hands.gd")
const NAMES := ["shoot1", "stab", "thrust", "swing2", "hip", "shoulder"]
var main
var fails := 0

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _enter(map_id: String) -> MapView:
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map(map_id, "default")
	gs.close_window()
	return gs.map

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _actor(m: MapView, id: String) -> Actor:
	for a in m.actors:
		if a.id == id: return a
	return null

func _hold(m: MapView, id: String) -> void:
	## The player holds this weapon at once, without the drawing movement ("" = bare hands).
	var p: Actor = m.player
	for slot in ["weapon", "weapon2"]:
		while G.player["eq"].get(slot) is Dictionary: G.unequip(G.player, slot)
	if id != "":
		var it := G.make_item(id, 1)
		G.add_item(G.player, it)
		G.equip(G.player, it, "weapon")
	p.rebuild()
	p._sync_hand(true)

func _in(col: int, a: Array) -> bool:
	return a.size() == 2 and col >= int(a[0]) and col < int(a[0]) + int(a[1])

func _seen(p: Actor, sec := 0.7, locked := false) -> Array:
	## The columns a figure shows over the next moments (`locked`: only as long as the movement it has begun lasts).
	var cols := {}
	var t := 0.0
	await get_tree().process_frame           # the frame is set when the figure is next processed, which is after
	await get_tree().process_frame           # this signal: the second one sees it
	while t < sec and (p._lock or not locked):
		cols[p._cur_frame] = true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cols.keys()

func _all_in(cols: Array, a: Array, also: Array = []) -> bool:
	if cols.is_empty(): return false
	var hit := false
	for c in cols:
		if _in(int(c), a): hit = true
		elif not also.has(int(c)): return false
	return hit

func _test_data() -> void:
	print("data")
	var n := 0
	var plain: Array = []
	var bad: Array = []
	var off: Array = []
	var swing: Array = []
	for sid in DB.manifests["chars"]:
		if not String(sid).ends_with("_x"): continue
		var id := String(sid).trim_suffix("_x")
		var tr := Hands.track(id)
		var an: Dictionary = tr.get("anims", {})
		var ym: Dictionary = DB.manifests["chars"].get(id + "_y", {})
		var cols := int(tr.get("cols", 0))
		if not an.has("stab"):                       # not rendered yet: it keeps the plain blow and shot
			plain.append(id)
			if an.has("thrust") or an.has("swing2") or DB.manifests["chars"].has(id + "_y"): bad.append(id)
			continue
		n += 1
		var good := not ym.is_empty() and int(ym.get("first", 0)) == Actor.XCOL + Actor.XN
		for nm in NAMES:
			var a: Array = an.get(nm, [])
			if a.size() != 2 or int(a[0]) < int(ym.get("first", 0)) or int(a[0]) + int(a[1]) > int(ym.get("first", 0)) + int(ym.get("n", 0)): good = false
			elif int((Actor.MOVES[nm][0] as Array).max()) >= int(a[1]): good = false
		var yt := DB.tex("chars/%s_y.png" % id)
		var k := int(ym.get("s", 1))
		var fr := int(ym.get("frame", 144))
		if yt == null or yt.get_width() != fr * k * int(ym.get("n", 0)) or yt.get_height() != fr * k * 8: good = false
		for g in ["gun1", "gun2", "melee", "melee2", "fist", "left", "head", "chest"]:
			if (tr.get(g, []) as Array).size() != cols * 8 * (4 if g == "head" or g == "chest" else 6): good = false
		# the sheet of what is carried with both hands
		var zm: Dictionary = DB.manifests["chars"].get(id + "_z", {})
		var zt := DB.tex("chars/%s_z.png" % id)
		if zm.is_empty() or zt == null or zt.get_width() != fr * k * int(zm.get("n", 0)): good = false
		for nm in [["idle3", 4], ["walk3", 8], ["hit2", 2]]:
			var a: Array = an.get(nm[0], [])
			if a.size() != 2 or int(a[1]) != int(nm[1]) or int(a[0]) < int(zm.get("first", 0)) or int(a[0]) + int(a[1]) > int(zm.get("first", 0)) + int(zm.get("n", 0)): good = false
		if not good:
			bad.append(id)
			continue
		# where the weapon points: level (a knife in a closed fist: a little up) and ahead in the one-handed shot, the stab and the hip shot, like the long gun in the aiming frame
		for f in 8:
			var aim := int(tr["gun2"][(f * cols + Actor.AIM_COL) * 6 + 2])
			for pair in [["gun1", "shoot1", 0], ["melee", "stab", 1], ["gun2", "hip", 0], ["gun2", "shoulder", 0], ["melee", "thrust", 1]]:
				var t := int(tr[pair[0]][(f * cols + int(an[pair[1]][0]) + int(pair[2])) * 6 + 2])
				var dy := posmod(t % 24 - aim % 24 + 12, 24) - 12
				if absi(dy) > 2 or (t / 24 != 3 and not (pair[1] == "stab" and t / 24 == 4)): off.append("%s %s %d" % [id, pair[1], f])
			# the heavy blow: from above the shoulder down in front
			var s0 := int(tr["melee"][(f * cols + int(an["swing2"][0])) * 6 + 2]) / 24
			var s2 := int(tr["melee"][(f * cols + int(an["swing2"][0]) + 2) * 6 + 2]) / 24
			if s0 < 5 or s2 > 2: swing.append("%s %d" % [id, f])
	ok(n >= 7 and n + plain.size() >= 14 and bad.is_empty(), "%d figures have the six movements by kind of weapon, and carrying with both hands, in sheets of their own %s (still without: %s)" % [n, str(bad), " ".join(plain)])
	ok(off.is_empty(), "in the one-handed shot, the stab, the thrust, from the hip and from the shoulder the weapon points ahead %s" % str(off.slice(0, 6)))
	ok(swing.is_empty(), "the heavy blow goes from above the shoulder down in front %s" % str(swing.slice(0, 6)))
	for id in ["tp_player", "tp_player_f"]:
		var wm: Dictionary = DB.manifests["chars"].get(id + "_w", {})
		var an: Dictionary = Hands.track(id).get("anims", {})
		var a2: Array = an.get("walk_aim2", [])
		var a1: Array = an.get("walk_aim1", [])
		var at: Array = an.get("walk_tube", [])
		ok(int(wm.get("n", 0)) == 24 and a2.size() == 2 and a1.size() == 2 and at.size() == 2 and int(a2[1]) == 8 and int(a1[1]) == 8 and int(at[1]) == 8 and int(a2[0]) == int(wm.get("first", -1)), "%s can walk with the gun held up, with both hands and with one, and with a launcher on the shoulder" % id)
	# vests: a sheet has every column of its figure
	var short: Array = []
	for vid in DB.manifests.get("wear", {}):
		var ve: Dictionary = DB.manifests["wear"][vid]
		var fig := String(vid).get_slice("__", 1)
		if int(ve.get("cols", 0)) != int(Hands.track(fig).get("cols", 0)): short.append(vid)
	var mine: Array = short.filter(func(v: String) -> bool: return v.ends_with("__tp_player") or v.ends_with("__tp_player_f"))
	ok(mine.is_empty(), "every vest of the two player figures has all columns %s (of other figures %d are still short: there the vest keeps the picture of the plain movement)" % [str(mine.slice(0, 4)), short.size()])
	# which model uses which movement
	ok(Hands.move("pistol") == "shoot1" and Hands.move("revolver") == "shoot1" and Hands.move("shotgun_sawn") == "shoot1", "pistols, revolvers and the sawn-off are fired with one hand")
	ok(Hands.move("knife") == "stab" and Hands.move("knuckles") == "stab" and Hands.move("spear") == "thrust", "a knife stabs, knuckles punch, a spear thrusts")
	ok(Hands.move("hammer") == "swing2" and Hands.move("axe") == "swing2" and Hands.move("mg") == "hip" and Hands.move("launcher") == "shoulder", "sledgehammer and fire axe: a heavy blow; machine gun: from the hip; launcher: from the shoulder")
	ok(Hands.move("machete") == "" and Hands.move("rifle") == "" and Hands.move("grenade") == "" and Hands.move("lamp") == "", "a machete, a rifle and a grenade keep the plain movement")
	ok(String(Hands.info("spear").get("hold", "")) == "melee2" and String(Hands.info("hammer").get("hold", "")) == "melee2" and String(Hands.info("machete").get("hold", "")) == "melee", "spear and sledgehammer are held with both hands, a machete with one")
	ok(Hands.reload_kind("shotgun") == "shells" and Hands.reload_kind("pistol") == "quick" and Hands.reload_kind("mg") == "slow" and Hands.reload_kind("rifle") == "", "shells one by one, a pistol quickly, a belt slowly, a rifle as before")
	for mv in Actor.MOVES:
		var bad_plain := not ["shoot", "melee"].has(String(Actor.MOVES[mv][2]))
		if bad_plain: ok(false, "movement %s names a plain movement" % mv)

func _test_game() -> void:
	print("in the game")
	var m: MapView = await _enter("roadhouse")
	var p: Actor = m.player
	var an: Dictionary = p._trk.get("anims", {})
	var fm = m.ext.get("freemove")
	if fm != null: fm.set_process(false)      # the keys and the mouse are not read here: the test holds the weapon up itself
	ok(p._more.size() == 3 and p._more[0][3] == null and p._more[1][3] == null and p._more[2][3] == null, "the player's three further sheets are known and not loaded before they are needed")
	# attacks
	var plain_shoot: Array = Actor.ANIMS["shoot"]
	var plain_melee: Array = Actor.ANIMS["melee"]
	for row in [["pistol_9mm", "shoot1"], ["revolver", "shoot1"], ["knife", "stab"], ["spear", "thrust"], ["sledgehammer", "swing2"], ["axe_fire", "swing2"],
			["machinegun", "hip"], ["launcher", "shoulder"], ["knuckles", "stab"], ["", "stab"]]:
		_hold(m, row[0])
		await _wait(0.1)
		p.strike(Rules.weapon(G.player))
		var cols: Array = await _seen(p, 2.0, true)
		ok(_all_in(cols, an[row[1]]), "%s: %s (columns %s)" % [row[0] if row[0] != "" else "bare fists", row[1], str(cols)])
		await _wait(0.2)
	ok(p._more[0][3] != null and p._body.texture == p._btex, "  those frames come from the sheet of their own, and standing is the plain sheet again")
	for row in [["rifle_hunting", plain_shoot], ["shotgun_pump", plain_shoot], ["machete", plain_melee], ["pipe", plain_melee]]:
		_hold(m, row[0])
		await _wait(0.1)
		p.strike(Rules.weapon(G.player))
		var cols: Array = await _seen(p, 2.0, true)
		ok(_all_in(cols, [row[1][0], row[1][1]]), "%s: the plain movement (columns %s)" % [row[0], str(cols)])
		await _wait(0.2)
	_hold(m, "molotov")
	await _wait(0.1)
	p.strike(Rules.weapon(G.player))
	ok(p._anim == "throw" and p._ov.is_empty(), "a fire bottle is still thrown (%s)" % p._anim)
	await _wait(0.9)
	# two hands on a long melee weapon
	_hold(m, "spear")
	await _wait(0.3)
	ok(p._two and _in(p._cur_frame, an["idle3"]) and p._grip == p._trk["melee2"], "a spear is carried across the body with both hands (column %d)" % p._cur_frame)
	_hold(m, "launcher")
	await _wait(0.3)
	ok(p._two and p._cur_frame == int(an["shoulder"][0]), "a launcher lies on the shoulder (column %d)" % p._cur_frame)
	_hold(m, "rifle_hunting")
	await _wait(0.3)
	ok(_in(p._cur_frame, an["idle2"]), "a rifle is carried low, both hands on it (column %d)" % p._cur_frame)
	p.play("hit")
	var hc: Array = await _seen(p, 1.0, true)
	ok(_all_in(hc, an["hit2"]), "  and stays in both hands when the figure is hit (columns %s)" % str(hc))
	_hold(m, "machete")
	await _wait(0.3)
	ok(not p._two and p._cur_frame < 4, "a machete in one (column %d)" % p._cur_frame)
	# reloading
	for row in [["shotgun_pump", 9], ["pistol_9mm", 4], ["machinegun", 10], ["rifle_assault", 0]]:
		_hold(m, row[0])
		await _wait(0.1)
		p.reload_move()
		ok(p._anim == "reload" and (p._ov.size() == 4 and int(p._ov[1]) == int(row[1]) if int(row[1]) > 0 else p._ov.is_empty()), "%s reloads in %s" % [row[0], ("%d frames of its own rhythm" % int(row[1])) if int(row[1]) > 0 else "the plain movement"])
		var cols: Array = await _seen(p, 2.0, true)
		ok(_all_in(cols, [29, 3]), "  with the reloading poses (columns %s)" % str(cols))
		await _wait(0.3)
		ok(p._anim == "idle" and p._ov.is_empty(), "  and stands again afterwards")
	# holding the weapon up (right mouse button)
	for row in [["pistol_9mm", int(an["shoot1"][0])], ["rifle_hunting", Actor.AIM_COL], ["machinegun", int(an["hip"][0])], ["launcher", int(an["shoulder"][0])],
			["knife", int(an["stab"][0])], ["spear", int(an["thrust"][0])], ["machete", int(plain_melee[0])]]:
		_hold(m, row[0])
		p.aim_pose = true
		await _wait(0.15)
		ok(p._cur_frame == int(row[1]), "%s held up: column %d (%d)" % [row[0], int(row[1]), p._cur_frame])
		p.aim_pose = false
	# walking with the gun up
	var w0 := MapView.hex_center(p.hex)
	for row in [["pistol_9mm", "walk_aim1"], ["rifle_hunting", "walk_aim2"], ["launcher", "walk_tube"]]:
		_hold(m, row[0])
		p.aim_pose = true
		p.free_walk(w0, 3.0)
		var cols: Array = await _seen(p, 0.5)
		ok(_all_in(cols, an[row[1]]) and cols.size() >= 3, "walking with the %s up: %s (columns %s)" % [row[0], row[1], str(cols)])
		ok(p._body.texture == p._more[2][3], "  from the sheet for walking with the gun up")
		p.aim_pose = false
		p.free_end()
		await _wait(0.15)
	_hold(m, "machinegun")
	p.aim_pose = true
	p.free_walk(w0, 3.0)
	var cw: Array = await _seen(p, 0.4)
	ok(_all_in(cw, p._walk2), "walking with the machine gun up: the carrying walk (columns %s)" % str(cw))
	p.aim_pose = false
	p.free_end()
	# a vest follows the new frames
	_hold(m, "pistol_9mm")
	var vest := ""
	for id in ["armor_vest", "vest_flak", "flak_vest", "kevlar_vest", "riot_armor"]:
		if DB.items.has(id) and Hands.vest_sheet(id, "tp_player") != "": vest = id
	if vest == "":
		for id in DB.items:
			if Hands.vest_sheet(id, "tp_player") != "": vest = id
	var vit := G.make_item(vest, 1)
	G.add_item(G.player, vit)
	G.equip(G.player, vit, "armor")
	p.rebuild()
	p._sync_hand(true)
	await _wait(0.2)
	p._set_frame(int(an["shoot1"][0]))
	ok(p._vest != null and p._vest.region_rect.size.x > 8.0 and p._vest.region_rect.size.y > 8.0, "a vest (%s) is drawn in the one-handed shot" % vest)
	var r1 := p._vest.region_rect
	p._set_frame(0)
	ok(p._vest.region_rect != r1, "  with a picture of its own for that frame")
	# a figure without the frames
	var sow := _actor(m, "rh_sow")
	if sow != null:
		sow.strike({"melee": true, "skill": "unarmed"})
		ok(sow._anim == "melee" and sow._ov.is_empty(), "an animal plays its plain attack")
		await _wait(0.6)
	var guard := _actor(m, "rh_collector")
	ok(guard != null and guard.cols_of("walk_aim2").is_empty() and not guard.cols_of("shoot1").is_empty(), "a raider has the movements, but not the walk with the gun up, which only the player needs")

func _test_creatures() -> void:
	## A creature's gallop and its looking about lie behind the 26 columns that every figure has: each column must show a picture of its own.
	var n := 0
	for sp in DB.manifests["chars"]:
		var man: Dictionary = DB.manifests["chars"][sp]
		if not (man.has("run") or man.has("listen") or man.has("graze")): continue
		var a := Actor.new()
		add_child(a)
		a.c = {"id": "x", "sprite": sp}
		a.rebuild()
		var seen := {}
		var bad := 0
		var cs: Array = range(26)
		for k in ["run", "listen", "graze"]:
			for i in (int(man[k][1]) if man.has(k) else 0): cs.append(int(man[k][0]) + i)
		for col in cs:
			a._set_frame(col)
			var r: Rect2 = a._body.region_rect
			var key := "%s %s" % [a._sheet, r]
			if seen.has(key) or r.end.x > a._body.texture.get_width() + 1.0 or r.end.y > a._body.texture.get_height() + 1.0: bad += 1
			seen[key] = true
		ok(bad == 0, "%s: all %d pictures of its movements are shown (%d not)" % [sp, cs.size(), bad])
		n += 1
		a.queue_free()
		await get_tree().process_frame
	ok(n >= 11, "creatures looked at: %d" % n)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_data()
	await _test_creatures()
	await _test_game()
	if fails == 0: print("MOVES OK")
	else: print("MOVES FAILED: ", fails)
	get_tree().quit()
