extends Node
## Weapons in the hand (headless):  godot --headless --path . -- --test=t_hands
##  * Data: every weapon of the game has a hand model or is worn on the fist; every hand model has its pictures in all
##    168 directions; the hand tracks of every figure are complete and lie inside the figure's frame; figures with
##    extra poses have the sheet for them.
##  * In the game (scripts/world/actor.gd, scripts/systems/hands.gd): the player's weapon appears with the drawing
##    movement when it is equipped, follows the hand through facings and frames, goes behind the body where the body
##    covers it, is put away when unequipped; reloading and using an item play their own poses, a thrown weapon leaves
##    the hand, a shot starts at the muzzle; guards carry openly, everybody else, enemies too, only in a fight; the dead and
##    figures without hands (animals, old sheets) show nothing and still finish every animation.
##  * Both hands: a long gun (hand model "hold": "gun2") is carried with both hands while standing and walking, in
##    frames of their own in which the other hand lies on the gun; pistols, blades, clubs and grenades in one hand.
const Hands = preload("res://scripts/systems/hands.gd")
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

func _test_data() -> void:
	print("data")
	var none: Array = []
	var n := 0
	for id in DB.items:
		var d: Dictionary = DB.items[id]
		if not (d.get("weapon") is Dictionary): continue
		n += 1
		if Hands.model(id) == "" and String(d["weapon"].get("skill", "")) != "unarmed": none.append(id)
	ok(n > 100, "%d weapons looked at" % n)
	ok(none.is_empty(), "every weapon that is not a fist weapon has a hand model %s" % str(none))
	ok(Hands.model("knuckles") == "knuckles" and Hands.model("claw_glove") == "" and Hands.model("power_fist") == "power_fist", "brass knuckles sit on the fist, a glove shows nothing, the piston fist is worn")
	var man: Dictionary = DB.manifests["hands"]
	ok(man.size() >= 34, "%d models for the hand and the head" % man.size())
	var bad: Array = []
	for hid in man:
		var e: Dictionary = man[hid]
		var t := DB.tex("hands/%s.png" % hid)
		var side := int(e["tile"]) * int(e.get("s", 1))
		var head := String(e.get("hold", "")) == "head"      # helmets and masks (tests/t_wear.gd) turn in finer steps
		var ny := 36 if head else 24
		var np := 13 if head else 7
		if t == null or t.get_width() != side * ny or t.get_height() != side * np or int(e.get("yaws", 0)) != ny or int(e.get("pitches", 0)) != np: bad.append(hid)
		elif not ["gun1", "gun2", "melee", "melee2", "fist", "palm", "head"].has(String(e.get("hold", ""))): bad.append(hid)
	ok(bad.is_empty(), "every hand model has its 24 x 7 pictures (worn on the head: 36 x 13) and a way of holding it %s" % str(bad))
	var used := {}
	var doc: Dictionary = DB.read_json("res://data/hands.json", {})
	for k in ["items", "class", "use", "use_items"]:
		for id in doc.get(k, {}): used[String(doc[k][id])] = true
	var unknown: Array = []
	for hid in used:
		if not man.has(hid): unknown.append(hid)
	ok(unknown.is_empty(), "data/hands.json names only models that exist %s" % str(unknown))
	var stale: Array = []
	for id in doc.get("items", {}):
		if not DB.items.has(id): stale.append(id)
	ok(stale.is_empty(), "and only items that exist %s" % str(stale))
	# tracks
	var tracks: Dictionary = DB.read_json("res://assets/chars/hands.json", {})
	ok(tracks.size() >= 17, "%d figures can hold something" % tracks.size())
	var wrong: Array = []
	var nox: Array = []
	for sid in tracks:
		var tr: Dictionary = tracks[sid]
		var cm: Dictionary = DB.manifests["chars"].get(sid, {})
		var cols := int(tr.get("cols", 0))
		var fr := float(cm.get("frame", 0))
		var good := not cm.is_empty() and cols >= 26
		var ay := float(cm.get("anchor", [0, 0])[1])
		for g in ["gun1", "gun2", "melee", "fist", "left", "head", "chest"]:
			var arr: Array = tr.get(g, [])
			var st := 4 if g == "head" or g == "chest" else int(tr.get("st", 4))
			if arr.size() != 8 * cols * st:
				good = false
				break
			for i in range(0, arr.size(), st):
				# a hand may reach a little past the edge of the frame (a blow overhead, a body lying towards the camera)
				if absf(float(arr[i])) > fr * 5.0 + 80.0 or float(arr[i + 1]) > (fr - ay) * 10.0 + 80.0 or float(arr[i + 1]) < -ay * 10.0 - 200.0 or int(arr[i + 2]) < 0:
					good = false
					break
				# hands: [x, y, picture 0-167, before the body]; head and chest: [x, y, heading 0-35, pitch 0-12]
				if (g == "head" or g == "chest") and (int(arr[i + 2]) >= 36 or int(arr[i + 3]) < 0 or int(arr[i + 3]) > 12): good = false
				elif g != "head" and g != "chest" and int(arr[i + 2]) >= 168: good = false
				# and how near the hand is (mm, an arm and a body's depth: more for Oren, who is larger) and how far the picture is turned (degrees, less than two steps of the pictures)
				elif st == 6 and (absf(float(arr[i + 4])) > fr * 9.0 or absf(float(arr[i + 5])) > 28.0): good = false
				if not good: break
			if not good: break
		if not good: wrong.append(sid)
		if cols > 26:
			var xt := DB.tex("chars/%s_x.png" % sid)
			var k := int(cm.get("s", 1))
			if not DB.manifests["chars"].has(sid + "_x") or xt == null or xt.get_width() != int(fr) * k * Actor.XN or xt.get_height() != int(fr) * k * 8: nox.append(sid)
	ok(wrong.is_empty(), "every track is complete and stays at its figure's frame %s" % str(wrong))
	ok(nox.is_empty(), "every figure with extra poses has the sheet for them %s" % str(nox))
	# depth: what lets fingers lie before a grip and the grip before the palm (shaders/held.gdshader)
	var nod: Array = []
	var deep := 0
	for sid in tracks:
		if int(tracks[sid].get("st", 4)) != 6: continue
		deep += 1
		for suf in ["", "_x", "_y", "_z", "_w", "_s"]:
			if not DB.manifests["chars"].has(sid + suf): continue
			var ct := DB.tex("chars/%s%s.png" % [sid, suf])
			var dt := DB.tex("chars/%s%s_d.png" % [sid, suf])
			if ct == null or dt == null or dt.get_width() * ct.get_height() != ct.get_width() * dt.get_height(): nod.append(sid + suf)
	ok(deep >= 7 and nod.is_empty(), "%d figures have a depth sheet for each of their sheets %s" % [deep, str(nod)])
	var nohd: Array = []
	for hid in man:
		var e: Dictionary = man[hid]
		if ["head", "fist"].has(String(e.get("hold", ""))): continue
		var ct := DB.tex("hands/%s.png" % hid)
		var dt := DB.tex("hands/%s_d.png" % hid)
		if dt == null or ct == null or dt.get_width() * ct.get_height() != ct.get_width() * dt.get_height() or float(e.get("dz", 0.0)) <= 0.0: nohd.append(hid)
	ok(nohd.is_empty(), "and so has everything that is held in a closed hand %s" % str(nohd))

func _equip(m: MapView, id: String, slot := "weapon") -> void:
	var it := G.make_item(id, 1)
	G.add_item(G.player, it)
	if G.player["eq"].get(slot) is Dictionary: G.unequip(G.player, slot)
	G.equip(G.player, it, slot)
	m.player.rebuild()

func _test_player() -> void:
	print("the player")
	var m: MapView = await _enter("roadhouse")
	var p: Actor = m.player
	for slot in ["weapon", "weapon2"]:
		while G.player["eq"].get(slot) is Dictionary: G.unequip(G.player, slot)
	p.rebuild()
	await _wait(0.5)
	ok(p._hand != null and p.hand_model() == "", "empty hands: nothing is shown")
	ok(p._xname != "" and p._xtex == null, "the player's sheet of extra poses is known and not loaded before it is needed")
	_equip(m, "pistol_9mm")
	await _wait(0.12)
	ok(p._anim == "draw" and p._lock, "equipping a pistol plays the drawing movement (%s)" % p._anim)
	ok(p._body.texture == p._xtex, "  in the extra poses of the figure")
	await _wait(0.9)
	ok(p._anim == "idle" and p.hand_model() == "pistol", "then the pistol is in the hand (%s)" % p.hand_model())
	ok(p._body.texture == p._btex, "  and the figure is back on its own sheet")
	ok(p._hand.texture != null and p._hand.region_rect.size.x > 0, "  its picture is set")
	var tr: Dictionary = Hands.track("tp_player" if String(G.player.get("sprite", "")) == "" else String(G.player["sprite"]))
	ok(not tr.is_empty(), "the player's figure has tracks (%s)" % String(G.player.get("sprite", "")))
	# facing: a different picture for each direction, in front of or behind the body as the track says
	var tiles := {}
	var order_ok := true
	var on_track := true
	for f in 8:
		p.facing = f
		p._set_frame(0)
		tiles[p._hand_tile] = true
		var i := (f * int(tr["cols"]) + 0) * int(tr.get("st", 4))
		var g: Array = tr["gun1"]
		if p._hand.position.distance_to(Vector2(float(g[i]), float(g[i + 1])) * 0.1) > 0.01: on_track = false
		var over: bool = p._hand.get_index() > p._body.get_index()
		if int(tr.get("st", 4)) == 6:                 # with a depth sheet the thing is always drawn after the body, and the sheet says what is hidden
			if not over or p._hand.material == null: order_ok = false
		elif (int(g[i + 3]) == 1) != over: order_ok = false
	ok(tiles.size() >= 6, "eight facings use %d different pictures" % tiles.size())
	ok(on_track, "the pistol sits on the hand in every facing")
	ok(order_ok, "and what the body covers of it is hidden")
	var behind := 0
	for i in range(0, (tr["gun1"] as Array).size(), 4):
		if int(tr["gun1"][i + 3]) == 0: behind += 1
	ok(behind > 20 and behind < (tr["gun1"] as Array).size() / 4 - 20, "the hand is covered in some frames and free in others (%d covered)" % behind)
	# the walk: the weapon moves with the hand
	p.facing = 1
	var spots := {}
	for col in range(4, 12):
		p._set_frame(col)
		spots[p._hand.position.round()] = true
	ok(spots.size() >= 5, "while walking the pistol swings with the hand (%d places in 8 frames)" % spots.size())
	# aiming: the muzzle lies ahead of the hand, in the direction of the shot
	p.facing = 0
	p._set_frame(17)
	var ahead: Vector2 = MapView.w2s(1.0, 0.0).normalized()
	ok((p.muzzle() - p._hand.position).dot(ahead) > 4.0, "when aiming, the muzzle is ahead of the hand (%.1f px)" % (p.muzzle() - p._hand.position).dot(ahead))
	ok(p._hand.position.y < -40.0 and p._hand.position.y > -110.0, "  and the hand is at chest height (%.0f px above the feet)" % -p._hand.position.y)
	p._set_frame(0)
	# a long gun lies towards the other hand
	_equip(m, "rifle_hunting")
	await _wait(1.0)
	ok(p.hand_model() == "hunting", "a hunting rifle replaces the pistol (%s)" % p.hand_model())
	ok(p._grip == tr["gun2"], "  and follows the two-handed track")
	p.facing = 0
	p._set_frame(17)
	var mz := (p.muzzle() - p._hand.position).length()
	ok(mz > 30.0, "  its muzzle is %.0f px from the grip" % mz)
	p._set_frame(0)
	# reload
	var inst: Dictionary = G.player["eq"]["weapon"]
	inst["ammo"] = 0
	var w := Rules.weapon_of(inst)
	G.add_item(G.player, G.make_item(String(w["ammo"]), 10))
	ok(m.combat.reload(p, true), "reloading works")
	await _wait(0.15)
	ok(p._anim == "reload" and p._body.texture == p._xtex, "  and plays the reloading pose (%s)" % p._anim)
	ok(p.hand_model() == "hunting", "  with the rifle still in the hand")
	await _wait(1.0)
	ok(p._anim == "idle", "  then the figure stands again")
	# using something
	var drink := ""
	for id in DB.items:
		var d: Dictionary = DB.items[id]
		if String(d.get("type", "")) == "drink" and not d.get("use", {}).is_empty():
			drink = id
			break
	ok(drink != "" and Hands.use_model(drink) == "bottle", "a drink is shown as a bottle (%s)" % drink)
	var it := G.make_item(drink, 1)
	G.add_item(G.player, it)
	ok(G.use_item(G.player, it), "drinking works")
	await _wait(0.2)
	ok(p._anim == "use" and p.hand_model() == "bottle", "  the figure raises a bottle (%s, %s)" % [p._anim, p.hand_model()])
	await _wait(1.1)
	ok(p._anim == "idle" and p.hand_model() == "hunting", "  and has the rifle back afterwards (%s)" % p.hand_model())
	# thrown weapons leave the hand
	_equip(m, "grenade_frag")
	await _wait(1.0)
	ok(p.hand_model() == "grenade", "a grenade is held in the hand (%s)" % p.hand_model())
	p.strike(Rules.weapon(G.player))
	await _wait(0.1)
	ok(p._anim == "throw" and p.hand_model() == "grenade", "throwing starts with the grenade in the hand")
	await _wait(0.2)
	ok(p.hand_model() == "", "  halfway it has left the hand")
	await _wait(0.5)
	ok(p._anim == "idle" and p.hand_model() == "grenade", "  the next one is taken up afterwards")
	# a movement that is cut short still ends right
	_equip(m, "machete")
	await _wait(0.12)
	p.play("hit")
	ok(p.hand_model() == "machete", "a drawing movement cut short by a hit still leaves the weapon in the hand (%s)" % p.hand_model())
	ok(p._grip == tr["melee"], "  a blade stands up out of the fist")
	await _wait(0.6)
	# putting away
	G.unequip(G.player, "weapon")
	while G.player["eq"].get("weapon") is Dictionary: G.unequip(G.player, "weapon")
	p.rebuild()
	await _wait(0.15)
	ok(p._anim == "holster" and p.hand_model() == "machete", "unequipping plays the putting-away movement (%s)" % p._anim)
	await _wait(0.8)
	ok(p._anim == "idle" and p.hand_model() == "", "then the hand is empty")
	# knuckles
	_equip(m, "knuckles")
	await _wait(0.9)
	ok(p.hand_model() == "knuckles" and p._grip == tr["fist"] and p._anim == "idle", "brass knuckles sit on the fist (%s, %s)" % [p.hand_model(), p._anim])
	_equip(m, "claw_glove")
	await _wait(0.9)
	ok(p.hand_model() == "" and p._anim == "idle", "a glove shows nothing and plays nothing")
	G.unequip(G.player, "weapon")
	# walking is never interrupted by taking a weapon out
	_equip(m, "pistol_9mm")
	p.moving = true
	p._sync_hand()
	ok(p.hand_model() == "pistol" and not p._lock, "on the move the weapon appears without stopping the walk")
	p.moving = false

func _on_gun(g2: Array, lf: Array, i: int) -> bool:
	## Does the left hand lie on the long gun in this frame: no further from the line between grip and muzzle than a hand is wide?
	var grip := Vector2(float(g2[i]), float(g2[i + 1])) * 0.1
	var hand := Vector2(float(lf[i]), float(lf[i + 1])) * 0.1
	var tip := Hands.tip("rifle", int(g2[i + 2]))
	var near := Geometry2D.get_closest_point_to_segment(hand, grip - tip * 0.25, grip + tip)
	return hand.distance_to(near) <= 10.0

func _test_two_hands() -> void:
	print("both hands")
	# data: every figure with extra poses can carry a long gun with both hands, standing and walking, and in those
	# frames the other hand lies on the gun, along its barrel
	var tracks: Dictionary = DB.read_json("res://assets/chars/hands.json", {})
	var without: Array = []
	var off: Array = []
	var plain_on := 0
	var plain_n := 0
	var n := 0
	for sid in tracks:
		var tr: Dictionary = tracks[sid]
		var an: Dictionary = tr.get("anims", {})
		if not an.has("draw"): continue
		n += 1
		var cols := int(tr["cols"])
		if not (an.get("idle2") is Array and an.get("walk2") is Array and int(an["idle2"][1]) == 4 and int(an["walk2"][1]) == 8
				and int(an["idle2"][0]) + 4 == int(an["walk2"][0]) and int(an["walk2"][0]) + 8 <= cols):
			without.append(sid)
			continue
		var g2: Array = tr["gun2"]
		var lf: Array = tr["left"]
		var st := int(tr.get("st", 4))
		var bad := 0
		var seen := 0
		for f in 8:
			for c in range(0, 4):                          # the plain standing frames, for comparison
				plain_n += 1
				if _on_gun(g2, lf, (f * cols + c) * st): plain_on += 1
			for c in range(int(an["idle2"][0]), int(an["walk2"][0]) + 8):
				seen += 1
				if not _on_gun(g2, lf, (f * cols + c) * st): bad += 1
		if seen != 96 or bad * 10 > seen: off.append("%s %d of %d" % [sid, bad, seen])
	ok(n >= 14 and without.is_empty(), "%d figures have the poses for carrying a long gun with both hands %s" % [n, str(without)])
	ok(off.is_empty(), "in them the left hand lies on the gun %s" % str(off))
	ok(plain_n > 100 and plain_on * 2 < plain_n, "which it does not in most plain standing frames (%d of %d)" % [plain_on, plain_n])
	var two: Array = []
	var one: Array = []
	for hid in DB.manifests["hands"]:
		var hold := String(DB.manifests["hands"][hid].get("hold", ""))
		if hold == "gun2": two.append(hid)
		elif hold != "head": one.append(hid)
	ok(two.has("sniper") and two.has("hunting") and two.has("rifle") and two.has("shotgun") and two.has("lmg") and two.has("launcher") and two.has("smg"), "rifles, shotguns, machine guns and launchers are two-handed")
	ok(one.has("pistol") and one.has("revolver") and one.has("knife") and one.has("club") and one.has("grenade"), "pistols, knives, clubs and grenades are one-handed")
	# in the game
	var m: MapView = main.game.map
	var p: Actor = m.player
	p.stop()
	_equip(m, "rifle_sniper")
	await _wait(1.2)
	var i2: Array = p._idle2
	var w2: Array = p._walk2
	ok(p.hand_model() == "sniper" and p._two, "a sniper rifle is carried with both hands")
	ok(p._anim == "idle" and p._cur_frame >= int(i2[0]) and p._cur_frame < int(i2[0]) + 4 and p._body.texture == p._xtex, "standing: the two-handed frames (column %d)" % p._cur_frame)
	var cols_seen := {}
	var to: Vector2i = m.free_hex_near(p.hex + Vector2i(5, 1))
	p.walk(m.find_path(p.hex, to, p))
	var all_two := true
	for i in 30:
		await _wait(0.05)
		if not p.moving: break
		cols_seen[p._cur_frame] = true
		if p._cur_frame < int(w2[0]) or p._cur_frame >= int(w2[0]) + 8: all_two = false
	ok(cols_seen.size() >= 4 and all_two, "walking: the two-handed walk, %d of its frames seen" % cols_seen.size())
	p.stop()
	await _wait(0.5)
	ok(p._anim == "idle" and p._cur_frame >= int(i2[0]) and p._cur_frame < int(i2[0]) + 4, "standing again: both hands stay on the rifle (column %d)" % p._cur_frame)
	var on_gun := 0
	for f in 8:
		p.facing = f
		p._set_frame(int(i2[0]))
		var tr: Dictionary = Hands.track(String(p.c.get("sprite", "")))
		var k := (f * int(tr["cols"]) + int(i2[0])) * int(tr.get("st", 4))
		if p._hand.position.is_equal_approx(Vector2(float(tr["gun2"][k]), float(tr["gun2"][k + 1])) * 0.1): on_gun += 1
	ok(on_gun == 8, "the rifle follows the hand in the two-handed frames of all eight facings")
	p.play("shoot")
	await _wait(0.12)
	ok(p._cur_frame >= 16 and p._cur_frame <= 18, "a shot still uses the aiming frames (column %d)" % p._cur_frame)
	await _wait(0.6)
	for wid in ["rifle_hunting", "shotgun_pump", "machinegun", "smg_9mm", "crossbow", "launcher", "flamer"]:
		_equip(m, wid)
		p.show_hand(Hands.of(G.player))
		if not p._two: all_two = false; print("      one hand: ", wid)
	ok(all_two, "hunting rifle, shotgun, machine gun, submachine gun, crossbow, launcher and flamer: both hands")
	var all_one := true
	for wid in ["pistol_9mm", "revolver", "knife", "club_wood", "grenade_frag"]:
		if not DB.items.has(wid): continue
		_equip(m, wid)
		p.show_hand(Hands.of(G.player))
		if p._two: all_one = false; print("      two hands: ", wid)
	ok(all_one, "pistol, revolver, knife, club and grenade: one hand")
	_equip(m, "pistol_9mm")
	await _wait(1.2)
	ok(not p._two and p._anim == "idle" and p._cur_frame < 4 and p._body.texture == p._btex, "standing with a pistol: the plain frames (column %d)" % p._cur_frame)
	to = m.free_hex_near(p.hex + Vector2i(-4, 0))
	p.walk(m.find_path(p.hex, to, p))
	await _wait(0.3)
	ok(p.moving and p._cur_frame >= 4 and p._cur_frame < 12, "walking with a pistol: the plain walk (column %d)" % p._cur_frame)
	p.stop()
	await _wait(0.4)
	# a vest is shown in the two-handed frames too
	var vest := G.make_item("flak_vest", 1) if DB.items.has("flak_vest") else {}
	if not vest.is_empty():
		G.add_item(G.player, vest)
		G.equip(G.player, vest, "armor")
	_equip(m, "rifle_hunting")
	await _wait(1.2)
	if p._vest != null:
		ok(p._two and p._vest.region_rect.size.x > 8.0 and p._vest.region_rect.size.y > 8.0, "a vest is shown while the rifle is carried with both hands")
		var vc := int(p._vest_inf.get("cols", 0))
		ok(vc >= int(w2[0]) + 8, "its sheet has the two-handed frames (%d columns)" % vc)
	else: ok(vest.is_empty(), "the flak vest shows on the player")
	# a figure without those poses carries as before and still animates
	var c: Dictionary = G.player.duplicate(true)
	c["id"] = "two_test"
	c["sprite"] = "tp_commander"
	var a := Actor.new()
	a.setup(m, c, m.free_hex_near(p.hex + Vector2i(2, 2)), {"face": 2})
	m._ysort.add_child(a)
	a._sync_hand(true)
	await _wait(0.3)
	ok(a.hand_model() == "hunting" and not a._two and a._cur_frame < 4, "a figure without the two-handed poses carries the rifle as before")
	a.queue_free()

func _test_people() -> void:
	print("other people")
	var m: MapView = main.game.map
	G.state["time"] = (int(G.state["time"]) / 1440 + 1) * 1440 + 10 * 60      # by day: at night the guard sleeps (ext/daily.gd)
	m.ext["daily"].settle_all()
	var guard := _actor(m, "rh_tessen")
	var civ := _actor(m, "rh_henk")
	var bandit := _actor(m, "rh_collector")
	ok(guard != null and civ != null and bandit != null, "the roadhouse people are there")
	if guard == null or civ == null or bandit == null: return
	await _wait(0.4)
	ok(guard.hand_model() == "shotgun", "the guard carries his coach gun openly (%s)" % guard.hand_model())
	ok(guard._two and guard._cur_frame >= int(guard._idle2[0]), "  with both hands (column %d)" % guard._cur_frame)
	ok(civ.hand_model() == "", "the mechanic keeps his wrench put away")
	ok(civ._hand != null and Hands.of(civ.c) == "wrench", "  although he has one")
	# he stands in his workshop: from outside he is not seen, so the wrench is simply there, without a movement
	civ.stop()
	await _wait(0.6)
	var unseen := civ.veiled or not civ.visible
	civ.hostile_now = true
	civ._hand_t = 0.0
	await _wait(0.3)
	ok(civ.hand_model() == "" and not m.in_combat, "an enemy now, but nobody attacks: the wrench stays put away")
	m.combat.start(civ, true)                # the player attacks him: it is the player's turn, nobody else moves
	civ._hand_t = 0.0
	await _wait(0.12)
	ok(m.in_combat and m.combat.order.has(civ) and (civ.hand_model() == "wrench" if unseen else civ._anim == "draw"), "attacked, he takes it out (%s, %s)" % [civ._anim, "unseen" if unseen else "seen"])
	await _wait(0.8)
	ok(civ.hand_model() == "wrench", "  and holds it")
	ok(not m.combat.order.has(bandit) and bandit.hand_model() == "", "  the tax collector has no part in it and keeps his gun away")
	m.combat.stop()
	civ.hostile_now = false
	civ._hand_t = 0.0
	await _wait(1.0)
	ok(not m.in_combat and civ.hand_model() == "", "the fight over, he puts it away again")
	# the same out in the yard, where he is seen: with the movements. (Made a guard here and not an enemy: an enemy
	# beside the player starts a fight, and a blow in progress would decide what his hand shows.)
	civ.teleport(m.free_hex_near(m.player.hex + Vector2i(2, -2)))
	civ.wander_t = 30.0
	await _wait(0.5)
	ok(civ.visible and not civ.veiled and not civ.moving and not m.in_combat, "out in the yard he is seen")
	var was_ai = civ.c.get("ai", "")
	civ.c["ai"] = "guard"
	civ._sync_hand()
	ok(civ._anim == "draw", "on guard, he takes the wrench out with the drawing movement (%s)" % civ._anim)
	await _wait(0.8)
	ok(civ.hand_model() == "wrench" and civ._grip == Hands.track("tp_villager_m")["melee"], "  and holds it upright in the fist")
	civ.c["ai"] = was_ai
	civ._sync_hand()
	ok(civ._anim == "holster" and civ.hand_model() == "wrench", "off guard, he puts it away with a movement (%s)" % civ._anim)
	await _wait(0.9)
	ok(civ.hand_model() == "" and civ._anim != "holster", "  and his hand is empty")
	# raiders and other enemies: armed, but the gun comes out only when they attack or are attacked
	ok(Hands.of(bandit.c) == "shotgun_sawn" and bandit.hand_model() == "", "the tax collector, a raider with a sawn-off, has it put away while nobody fights")
	bandit.hostile_now = true
	bandit._hand_t = 0.0
	await _wait(0.4)
	ok(bandit.hand_model() == "" or m.in_combat, "  also as an enemy who has not noticed anybody yet")
	if not m.in_combat: m.combat.start(bandit, true)
	bandit._hand_t = 0.0
	await _wait(1.4)
	ok(m.in_combat and m.combat.order.has(bandit) and bandit.hand_model() == "shotgun_sawn", "  attacked, he takes it out (%s)" % bandit.hand_model())
	for i in 30:                                  # (it may be his turn: a shot takes a moment)
		if bandit._anim == "idle": break
		await _wait(0.2)
	ok(not bandit._two and bandit._anim == "idle" and bandit._cur_frame < int(Actor.ANIMS["idle"][1]), "  and holds it in one hand, a sawn-off is short (column %d)" % bandit._cur_frame)
	m.combat.stop()
	bandit.hostile_now = false
	bandit._hand_t = 0.0
	await _wait(1.2)
	ok(bandit.hand_model() == "", "  the fight over, it is put away again")
	# veiled figures are not shown through a wall: the hand must not be drawn either
	guard.set_veiled(true)
	ok(not guard._hand.visible, "somebody hidden inside a house shows no weapon")
	guard.set_veiled(false)
	ok(guard._hand.visible, "  and shows it again when seen")
	# the dead drop it
	guard.die()
	ok(guard.hand_model() == "", "a dead man holds nothing")
	await _wait(0.9)
	ok(guard.hand_model() == "", "  and it stays that way")
	# figures without hands still finish every animation
	var sow := _actor(m, "rh_sow")
	ok(sow != null and sow._hand == null, "the sow has no hand")
	if sow != null:
		var done := [0]
		for an in ["reload", "use", "draw", "holster", "throw"]:
			sow.play(an, func(): done[0] += 1)
			await _wait(1.0)
		ok(done[0] == 5, "  and finishes all five hand movements without one (%d)" % done[0])
		sow.use_item("bandage")
		await _wait(1.0)
		ok(sow._anim == "idle" or sow._anim == "graze" or sow._anim == "walk", "  using an item leaves it standing (%s)" % sow._anim)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_data()
	await _test_player()
	await _test_two_hands()
	await _test_people()
	if fails == 0: print("HANDS OK")
	else: print("HANDS FAILED: ", fails)
	get_tree().quit()
