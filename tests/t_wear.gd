extends Node
## Helmets, masks and stiff body armour seen on the figure (headless):  godot --headless --path . -- --test=t_wear
##  * Data (data/wear.json): every helmet and mask in the list is a head item and has its pictures (36 headings x 13
##    pitches); every vest is body armour and has a sheet for both player figures with one cut-out a frame that lies
##    inside the sheet; coats, jackets and suits are not in the list.
##  * In the game (scripts/world/actor.gd, scripts/systems/hands.gd): a helmet put on appears on the head, follows it
##    through facings and frames and is drawn over the body; a vest lies between body and helmet and has a picture in
##    every standing frame; both go when taken off, also when nothing told the figure; the weapon stays in the hand;
##    a hidden figure shows neither; people outside the party show their own outfit only; what a companion wore when
##    joining is not laid over the figure a second time.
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

const PLAIN := 47                    # columns of a vest from before the movements by kind of weapon: Actor._plain_col() fills in; not for the two the player walks
const ARMED := 78                    # columns with every weapon pose, without the sellers' gestures (who wears a vest makes none: Actor.can_gesture())
const FIGURES := ["tp_player", "tp_player_f"]

func _test_data() -> void:
	print("data")
	var doc: Dictionary = DB.read_json("res://data/wear.json", {})
	var head: Dictionary = doc.get("head", {})
	var body: Dictionary = doc.get("body", {})
	ok(head.size() >= 14 and body.size() >= 11, "%d head items and %d pieces of body armour are in the list" % [head.size(), body.size()])
	var bad: Array = []
	var models := {}
	for id in head:
		var d: Dictionary = DB.items.get(id, {})
		if String(d.get("armor", {}).get("slot", "")) != "head": bad.append(id)
		models[String(head[id])] = true
	ok(bad.is_empty(), "every one of them is worn on the head %s" % str(bad))
	bad = []
	for hid in models:
		var e: Dictionary = DB.manifests["hands"].get(hid, {})
		var t := DB.tex("hands/%s.png" % hid)
		var side := int(e.get("tile", 0)) * int(e.get("s", 1))
		if String(e.get("hold", "")) != "head" or t == null or t.get_width() != side * 36 or t.get_height() != side * 13: bad.append(hid)
	ok(bad.is_empty(), "%d head models have their 36 x 13 pictures %s" % [models.size(), str(bad)])
	bad = []
	var vests := {}
	for id in body:
		var d: Dictionary = DB.items.get(id, {})
		if not (d.get("armor") is Dictionary) or String(d["armor"].get("slot", "armor")) != "armor": bad.append(id)
		vests[String(body[id])] = true
	ok(bad.is_empty(), "every piece of body armour in the list is body armour %s" % str(bad))
	var soft: Array = []
	for id in ["jacket", "coat", "parka", "lab_coat", "robe", "rags", "overalls", "hazmat", "stealth_suit"]:
		if body.has(id): soft.append(id)
	ok(soft.is_empty(), "coats, jackets and suits are not laid over a figure %s" % str(soft))
	bad = []
	var missing: Array = []
	for vid in vests:
		for fig in FIGURES:
			if not DB.manifests["wear"].has("%s__%s" % [vid, fig]): missing.append("%s__%s" % [vid, fig])
	ok(missing.is_empty(), "both player figures have a sheet of every one of the %d vests %s" % [vests.size(), str(missing)])
	var n := 0
	var figs := {}
	for sid in DB.manifests["wear"]:
		var e: Dictionary = DB.manifests["wear"][sid]
		var parts := String(sid).split("__")
		var fig := parts[1] if parts.size() == 2 else ""
		figs[fig] = true
		var t := DB.tex("wear/%s.png" % sid)
		var cols := int(Hands.track(fig).get("cols", 0))
		var rc: Array = e.get("rects", [])
		var good := vests.has(parts[0]) and cols > 0 and t != null and (int(e.get("cols", 0)) == cols or [PLAIN, ARMED].has(int(e.get("cols", 0))) and not FIGURES.has(fig)) and rc.size() == 8 * int(e.get("cols", 0)) * 6
		if good:
			var k := float(t.get_width()) / float(e["size"][0])      # 1, or 0.5 with texture detail "low"
			var seen := 0
			for i in range(0, rc.size(), 6):
				if float(rc[i]) + float(rc[i + 2]) > float(e["size"][0]) or float(rc[i + 1]) + float(rc[i + 3]) > float(e["size"][1]): good = false
				if float(rc[i + 2]) > 8.0: seen += 1
			if absf(k - 1.0) > 0.01 and absf(k - 0.5) > 0.01: good = false
			if seen < 8 * 20: good = false               # the vest is seen in most frames (arms and packs may cover it in some)
		if not good: bad.append(sid)
		n += 1
	ok(bad.is_empty(), "%d vest sheets for %d figures: one cut-out a frame, all inside the sheet %s" % [n, figs.size(), str(bad)])

func _put_on(id: String) -> void:
	var it := G.make_item(id, 1)
	G.add_item(G.player, it)
	G.equip(G.player, it)

func _at_head(a: Actor) -> bool:
	var tr: Dictionary = Hands.track(String(a.c["sprite"]))
	var cols := int(tr["cols"])
	var col: int = a._cur_frame if a._cur_frame < cols else 0
	var i := (a.facing * cols + col) * 4
	var hd: Array = tr["head"]
	var inf: Dictionary = Hands.info(a._gear.split("/")[0])
	var t := float(inf["tile"]) * float(inf.get("s", 1))
	return a._helm.position.distance_to(Vector2(float(hd[i]), float(hd[i + 1])) * 0.1) < 0.01 and a._helm.region_rect.is_equal_approx(Rect2(int(hd[i + 2]) * t, int(hd[i + 3]) * t, t, t))

func _test_player() -> void:
	print("the player")
	var m := await _enter("roadhouse")
	var p: Actor = m.player
	m.paused = false
	p.teleport(m.free_hex_near(Vector2i(40, 36)))
	await _wait(0.4)
	ok(p._helm == null and p._vest == null and p._gear == "/", "without armour the figure wears nothing extra")
	_put_on("helmet")
	await _wait(0.5)
	ok(p._helm != null and is_instance_valid(p._helm) and p._helm.texture != null, "a helmet put on is seen without anybody telling the figure")
	if p._helm == null: return
	ok(p._gear == "helm_pot/", "it is the steel pot (%s)" % p._gear)
	ok(_at_head(p), "it sits where the head is and shows the picture of the head's direction")
	ok(p._helm.get_index() > p._body.get_index(), "it is drawn over the body")
	var atlas := p._helm.texture.get_size()
	ok(p._helm.region_rect.end.x <= atlas.x + 0.5 and p._helm.region_rect.end.y <= atlas.y + 0.5, "its picture lies inside the set")
	var seen := {}
	var all := true
	for f in 8:
		p.facing = f
		p._set_frame(0)
		seen[int(p._helm.region_rect.position.x)] = true
		if not _at_head(p): all = false
	ok(all and seen.size() >= 7, "turning the figure turns the helmet (%d different pictures in eight facings)" % seen.size())
	# through every frame of the sheet and the extra poses
	all = true
	var cols := int(Hands.track("tp_player")["cols"])
	for f in 8:
		p.facing = f
		for col in cols:
			p._set_frame(col)
			if not _at_head(p): all = false
	ok(all, "it follows the head through all %d frames of all facings" % cols)
	p.facing = 1
	p._set_frame(25)
	var lying := p._helm.position.y
	p._set_frame(0)
	ok(lying > p._helm.position.y + 30.0, "lying dead, the helmet lies on the ground with the head")
	# the vest
	_put_on("flak_vest")
	await _wait(0.5)
	ok(p._vest != null and is_instance_valid(p._vest) and p._vest.texture != null, "a flak vest put on is seen")
	if p._vest == null: return
	ok(p._gear == "helm_pot/vest_flak__tp_player", "helmet and vest together (%s)" % p._gear)
	ok(p._vest.get_index() > p._body.get_index() and p._helm.get_index() > p._vest.get_index(), "the vest lies over the body and under the helmet")
	var shown := 0
	var inside := true
	var vsz := p._vest.texture.get_size()
	for f in 8:
		p.facing = f
		for col in [0, 1, 2, 3, 4, 8, 17, 26, 30, 33]:
			p._set_frame(col)
			var r := p._vest.region_rect
			if r.size.x > 8.0 and r.size.y > 8.0: shown += 1
			if r.end.x > vsz.x + 0.5 or r.end.y > vsz.y + 0.5: inside = false
	ok(shown >= 70 and inside, "it has a picture in the standing, walking, aiming and handling frames of all facings (%d of 80)" % shown)
	p.facing = 1
	p._set_frame(0)
	# the picture of the vest lies on the chest: between the head and the hips of the frame
	var top := p._vest.offset.y / float(p._vest_inf.get("s", 1))
	ok(top > -105.0 and top < -40.0, "its picture starts at chest height (%.0f px above the feet)" % -top)
	# the weapon stays where it was
	var it := G.make_item("rifle_hunting", 1)
	G.add_item(G.player, it)
	if G.player["eq"].get("weapon") is Dictionary: G.unequip(G.player, "weapon")
	G.equip(G.player, it, "weapon")
	p.rebuild()
	await _wait(1.2)
	ok(p.hand_model() == Hands.model("rifle_hunting") and p.hand_model() != "" and p._hand.texture != null, "the rifle is in the hand of the armoured figure (%s)" % p.hand_model())
	p.facing = 1
	p._set_frame(17)
	ok(p._hand.get_index() > p._helm.get_index() or p._hand.get_index() < p._body.get_index(), "the weapon is drawn before or behind the whole dressed figure, never in between")
	p._set_frame(0)
	# hidden figures
	p.set_veiled(true)
	ok(not p._helm.visible and not p._vest.visible, "a figure hidden in a house shows neither helmet nor vest")
	p.set_veiled(false)
	ok(p._helm.visible and p._vest.visible, "and both again outside")
	# with the game running: the standing figure breathes through its frames and keeps its gear
	p.set_process(true)
	var live := true
	for i in 6:
		await _wait(0.15)
		if p._helm == null or not _at_head(p): live = false
	ok(live, "with the game running the helmet stays on the head")
	# another helmet replaces the first
	_put_on("gasmask")
	await _wait(0.5)
	ok(p._gear.begins_with("gasmask/"), "a gas mask put on replaces the helmet (%s)" % p._gear)
	G.unequip(G.player, "head")
	G.unequip(G.player, "armor")
	await _wait(0.5)
	ok(p._helm == null and p._vest == null and p._gear == "/", "taken off, both are gone")
	# an item without pictures shows nothing and breaks nothing
	_put_on("scarf")
	_put_on("coat")
	await _wait(0.5)
	ok(p._helm == null and p._vest == null, "a scarf and a coat are not laid over the figure")
	G.unequip(G.player, "head")
	G.unequip(G.player, "armor")
	# the woman's figure has its own sheets
	G.player["sprite"] = "tp_player_f"
	_put_on("combat_armor")
	_put_on("helmet_riot")
	p.rebuild()
	await _wait(0.3)
	ok(p._gear == "helm_riot/vest_plate__tp_player_f" and p._vest != null and p._helm != null and _at_head(p), "the woman's figure wears riot helmet and plate vest from her own sheets (%s)" % p._gear)
	G.player["sprite"] = "tp_player"
	G.unequip(G.player, "head")
	G.unequip(G.player, "armor")
	p.rebuild()

func _test_people() -> void:
	print("other people")
	var m: MapView = main.game.map
	var g := _actor(m, "rh_tessen")
	ok(g != null, "the roadhouse guard is there")
	if g == null: return
	g.c["eq"]["head"] = G.make_item("helmet", 1)
	g.rebuild()
	ok(g._helm == null, "somebody outside the party shows the outfit of the figure, not a helmet in the equipment")
	g.c["show_gear"] = true
	g.rebuild()
	ok((g._helm != null) == (not Hands.track(String(g.c.get("sprite", ""))).is_empty()), "unless the character is marked to show it")
	g.c.erase("show_gear")
	g.c["eq"].erase("head")
	g.rebuild()
	# companions: their own outfit is part of the figure
	var o: Dictionary = DB.actors["oren"].duplicate(true)
	o["team"] = "player"
	o["sprite"] = "tp_player"                     # a figure that has vest sheets, to test the rule itself
	o["eq"] = {"armor": G.make_item(String(DB.actors["oren"]["eq"]["armor"]), 1)}
	ok(Hands.vest_sheet(String(o["eq"]["armor"]["id"]), "tp_player") != "", "(the hides Oren wears have a vest picture)")
	ok(Hands.worn(o, "tp_player")["body"] == "", "what a companion wore when joining is not laid over the figure again")
	o["eq"]["armor"] = G.make_item("flak_vest", 1)
	ok(Hands.worn(o, "tp_player")["body"] == "vest_flak__tp_player", "other armour given to the companion is")
	o["eq"]["head"] = G.make_item("helmet", 1)
	ok(Hands.worn(o, "tp_oren")["head"] == "helm_pot", "a helmet fits every figure with a head track")
	ok(Hands.worn(o, "tp_oren")["body"] == Hands.vest_sheet("flak_vest", "tp_oren"), "a vest only where it was rendered for the figure")
	# an animal in the party
	var dog := {"team": "player", "sprite": "tp_hound", "eq": {"head": G.make_item("helmet", 1)}}
	var a := Actor.new()
	a.setup(m, dog, m.free_hex_near(m.player.hex + Vector2i(2, 2)), {"face": 1})
	m._ysort.add_child(a)
	ok(a._helm == null and a._vest == null, "a figure without head track wears nothing")
	a.queue_free()

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.unequip(G.player, "head")
	G.unequip(G.player, "armor")
	_test_data()
	await _test_player()
	_test_people()
	if fails == 0: print("WEAR OK")
	else: print("WEAR FAILED: ", fails)
	get_tree().quit()
