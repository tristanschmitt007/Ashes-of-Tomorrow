extends Node
## Placement, facing and see-through test (headless):  godot --headless --path . -- --test=t_placement
##  * Facing (scripts/systems/facing.gd, data/facing.json): every listed picture exists, a locker turns its back to
##    whichever wall it stands at and is pushed up to it, and on the hand-made maps no four-sided piece that stands at
##    a wall shows that wall its front.
##  * Placement (scripts/systems/placement.gd): a tree against a house is taken out, one in the open stays, a place in
##    a save keeps its list (the tree is only marked), the same place comes out the same way twice, and generated
##    places carry the "tidy" mark.
##  * See-through (scripts/world/ext/ambient.gd, shaders/see_through.gdshader): a building shell, a roofed house with
##    its walls and a tower go slightly thin and get the window while the player stands behind them, and are solid
##    again when he steps out; in a fight only people he has a line of sight to open a wall.
const Facing = preload("res://scripts/systems/facing.gd")
const Placement = preload("res://scripts/systems/placement.gd")
const Sites = preload("res://scripts/systems/sites.gd")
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

func _strips(node: Node) -> Array:
	var out: Array = []
	for ch in node.get_children():
		if ch is Sprite2D: out.append(ch)
	return out

func _thin(node: Node) -> bool:
	## every strip slightly see-through and carrying the window
	var st := _strips(node)
	if st.is_empty(): return false
	for s in st:
		if s.modulate.a > 0.8 or s.modulate.a < 0.6 or s.material == null: return false
	return true

func _whole(node: Node) -> bool:
	for s in _strips(node):
		if s.modulate.a < 0.999 or s.material != null: return false
	return true

func _test_facing() -> void:
	print("facing")
	var man: Dictionary = DB.manifests["props"]
	var f: Dictionary = Facing.data()
	var missing: Array = []
	var n := 0
	for id in f:
		if String(id).begins_with("_"): continue
		for i in 4:
			if String(f[id][i]) == "": continue
			n += 1
			var nm: String = String(id) + Facing.SUF[i]
			if not man.has(nm) or not ResourceLoader.exists("res://assets/props/%s.png" % nm): missing.append(nm)
	ok(n >= 100 and missing.is_empty(), "all %d listed pictures exist %s" % [n, str(missing)])
	var at := Vector2i(5, 5)
	var cases := {Vector2i(-1, 0): "locker_r", Vector2i(0, -1): "locker", Vector2i(1, 0): "locker_r_back", Vector2i(0, 1): "locker_back"}
	for d in cases:
		var wt: Vector2i = at + d
		var wall := func(tx: int, ty: int) -> bool: return Vector2i(tx, ty) == wt
		var got := Facing.pick("locker", 0, at.x, at.y, man, wall)
		ok(got == cases[d] and Facing.back_of("locker", got, at.x, at.y, man, wall) == 2, "a locker with the wall at %s shows %s (got %s)" % [str(d), cases[d], got])
		var push := Facing.push("locker", got, at.x, at.y, man, wall)
		ok(push.normalized().is_equal_approx(Vector2(d)) and push.length() > 0.3 and push.length() <= 0.62, "  and is pushed %.2f of a tile towards it" % push.length())
	ok(Facing.pick("locker", 0, 5, 5, man, func(_x: int, _y: int) -> bool: return false) == "locker", "in the open it stays as placed")
	ok(Facing.pick("locker", 0, 5, 5, man, func(tx: int, _y: int) -> bool: return tx == 6, "keep") == "locker", "\"face\": \"keep\" is respected")
	ok(Facing.base("stove_r") == "stove" and Facing.base("stove") == "stove" and Facing.base("barrel") == "", "base() knows turned names")
	# the hand-made maps: nothing four-sided shows its front to the wall it stands at
	var bad: Array = []
	var seen := 0
	for fn in DirAccess.get_files_at("res://data/maps"):
		if not fn.ends_with(".json"): continue
		var d: Dictionary = DB.read_json("res://data/maps/" + fn, {})
		var wk: Dictionary = d.get("wall_key", {})
		var rows: Array = d.get("walls", [])
		var wall := func(tx: int, ty: int) -> bool:
			return ty >= 0 and ty < rows.size() and tx >= 0 and tx < String(rows[ty]).length() and String(wk.get(String(rows[ty])[tx], "")) != ""
		for pd in d.get("props", []):
			var b := Facing.base(String(pd.get("prop", "")))
			if b == "" or pd.get("face", "") == "keep" or (Facing.is_seat(b) and pd.has("face")) or Facing.is_seat(b): continue      # (a chair looks at its table, not at the room: below)
			var codes: Array = f[b]
			if codes.has("") or codes.has("cam"): continue
			var r := 1 if b != String(pd["prop"]) else int(pd.get("r", 0))
			var x := int(pd["x"])
			var y := int(pd["y"])
			var cur: String = b + "_r" if r == 1 and man.has(b + "_r") else b
			var sz: Vector2i = Facing._size(man, cur)
			var at_wall := false                              # a long side against a wall (a generator may stand end-on to one)
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if (sz.y if dd.x != 0 else sz.x) == maxi(sz.x, sz.y) and Facing._side(x, y, sz, dd, wall) == 2: at_wall = true
			if not at_wall: continue
			seen += 1
			var pic := Facing.pick(b, r, x, y, man, wall, String(pd.get("face", "")))
			if Facing.back_of(b, pic, x, y, man, wall) != 2: bad.append("%s %s@%d,%d %s" % [fn, pd["prop"], x, y, pic])
	ok(seen > 40 and bad.is_empty(), "%d pieces at walls on the hand-made maps all face the room %s" % [seen, str(bad.slice(0, 6))])
	# chairs look at their table, a desk at its chair (scripts/systems/facing.gd)
	var tb := {Vector2i(5, 5): 2, Vector2i(6, 5): 2}
	var sort := func(tx: int, ty: int) -> int: return int(tb.get(Vector2i(tx, ty), 0))
	for c in [[5, 4, "+y", 0.16], [6, 6, "-y", 0.16], [4, 5, "+x", 0.16], [7, 5, "-x", 0.16], [5, 7, "-y", 0.6], [9, 9, "", 0.0]]:
		ok(Facing.seat(c[0], c[1], sort) == [c[2], c[3]], "a chair at %d,%d looks %s at its table" % [c[0], c[1], c[2]])
	ok(Facing.seat(5, 4, func(tx: int, ty: int) -> int: return 2 if Vector2i(tx, ty) == Vector2i(5, 2) else (1 if Vector2i(tx, ty) == Vector2i(5, 5) else 0)) == ["-y", 0.6], "a table two steps off comes before a stove beside it")
	for code in ["+y", "+x", "-y", "-x"]: ok(Facing.code_of(Facing.picture("chair", code, man)) == code and man.has(Facing.picture("rg_chair", code, man)), "there is a picture of a chair that looks %s" % code)
	ok(Facing.bench(5, 4, Vector2i(2, 1), sort) == ["+y", 0.1] and Facing.bench(3, 5, Vector2i(1, 2), sort)[0] == "+x" and Facing.bench(5, 9, Vector2i(2, 1), sort)[0] == "", "a bench moves up to the table at its long side")
	ok(Facing.desk(5, 5, Vector2i(2, 1), func(tx: int, ty: int) -> bool: return Vector2i(tx, ty) == Vector2i(6, 4)) == "-y", "a desk knows on which side its chair stands")
	_furnish()

func _town() -> Dictionary:
	var floor: Array = []
	var walls: Array = []
	for y in 16:
		var fr := ""
		var wr := ""
		for x in 16:
			var inside := x >= 4 and x <= 9 and y >= 4 and y <= 8
			var edge := inside and (x == 4 or x == 9 or y == 4 or y == 8)
			fr += "w" if inside else "g"
			wr += "B" if edge else "."
		floor.append(fr)
		walls.append(wr)
	return {"id": "t", "w": 16, "h": 16, "outdoor": true, "floor_key": {"g": "grass", "w": "wood_planks"}, "floor": floor, "wall_key": {"B": "brick"}, "walls": walls,
		"zones": [{"id": "house", "x": 4, "y": 4, "w": 6, "h": 5, "roof": "gable_tile"}],
		"props": [{"prop": "tree_beech", "x": 3, "y": 6}, {"prop": "tree_beech", "x": 13, "y": 13}, {"prop": "barrel", "x": 12, "y": 2}, {"prop": "tree_apple", "x": 10, "y": 6, "name": "The hanging tree"}],
		"actors": [], "spawns": {"default": [1, 1]}}

func _test_placement() -> void:
	print("placement")
	var a := _town()
	var did: Dictionary = Placement.tidy(a)
	var left: Array = []
	for pd in a["props"]: left.append("%s@%d,%d" % [pd["prop"], int(pd["x"]), int(pd["y"])])
	ok(int(did["plants"]) == 1 and not left.has("tree_beech@3,6"), "the tree against the house wall is gone (%s)" % str(did))
	ok(left.has("tree_beech@13,13") and left.has("barrel@12,2"), "the tree in the open and the barrel stay")
	ok(left.has("tree_apple@10,6"), "a tree somebody named stays where it was put")
	var b := _town()
	Placement.tidy(b, true)
	ok((b["props"] as Array).size() == 4 and bool(b["props"][0].get("removed", false)) and not b["props"][1].has("removed"), "in a stored place the list keeps its order: the tree is only marked removed")
	var c := _town()
	Placement.tidy(c)
	ok(JSON.stringify(a["props"]) == JSON.stringify(c["props"]), "the same place comes out the same way twice")
	var e := _town()
	Placement.tidy(e, false, false)
	ok((e["props"] as Array).size() == 3, "plants-only mode removes the same tree")
	var mid := ""
	for lid in DB.locations:
		if Sites.hand_map(String(lid)) == "" and Sites.can_enter(String(lid)):
			mid = Sites.prepare(String(lid))
			if mid != "": break
	var st = G.state.get("maps", {}).get(mid, {}).get("def", {})
	ok(mid != "" and st is Dictionary and bool(st.get("tidy", false)), "a generated place (%s) carries the tidy mark" % mid)

func _test_see_through() -> void:
	print("see-through")
	var m: MapView = await _enter("roadhouse")
	var amb = m.ext["ambient"]
	var sh = m.ext["shells"]
	var shop: Dictionary = sh.info("rh_shop_shell")
	ok(not shop.is_empty() and is_instance_valid(shop["node"]), "the station shop is a building shell")
	m.player.teleport(Vector2i(30, 30))
	await _wait(0.8)
	ok(_whole(shop["node"]), "in front of the shop it is solid, without the window")
	m.player.teleport(Vector2i(23, 18))
	await _wait(1.0)
	ok(_thin(shop["node"]), "behind the shop every strip of it is slightly see-through and carries the window (alpha %.2f)" % (_strips(shop["node"])[0].modulate.a if not _strips(shop["node"]).is_empty() else -1.0))
	ok(is_equal_approx(shop["node"].modulate.a, 1.0) and not sh.is_open("rh_shop"), "the shell itself stays closed: the room inside is not shown")
	var holes: int = amb._hole_mat.get_shader_parameter("holes")
	var hp: PackedVector2Array = amb._hole_mat.get_shader_parameter("hole")
	ok(holes == 1 and hp[0].distance_to(m.player.position + Vector2(0, -50)) < 2.0, "one window, on the player")
	# a fight: only those he can see may open a wall
	var ppl: Array = amb.people(true)
	ok(amb.people(false).size() == 1, "outside a fight things open for the player only")
	var wrong := 0
	var hidden := 0
	for q in ppl:
		if q["actor"] == m.player: continue
		if bool(q["seen"]) != m.los(m.player.hex, q["actor"].hex): wrong += 1
		if not bool(q["seen"]): hidden += 1
	ok(ppl.size() > 1 and ppl[0]["actor"] == m.player and wrong == 0, "in a fight %d people nearby are looked at, %d of them out of sight and not given away" % [ppl.size() - 1, hidden])
	m.player.teleport(Vector2i(30, 30))
	await _wait(1.0)
	ok(_whole(shop["node"]), "back in front: solid again, window taken off")
	# a roofed house with wall tiles, and a tower
	m = await _enter("eisenheim")
	amb = m.ext["ambient"]
	var clinic = null
	for z in m.zones:
		if String(z["def"].get("id", "")) == "clinic": clinic = z
	ok(clinic != null and clinic["roof"] != null, "the clinic has a roof")
	if clinic == null: return
	m.player.teleport(Vector2i(36, 11))
	await _wait(1.0)
	var rect: Rect2i = clinic["rect"]
	var wn := 0
	var wthin := 0
	for t in m.walls:
		if rect.has_point(t):
			wn += 1
			var s: CanvasItem = m.walls[t]["s"]
			if s.modulate.a < 0.8 and s.material != null: wthin += 1
	ok(_thin(clinic["roof"]), "behind the clinic its roof is slightly see-through with the window")
	ok(wn > 10 and wthin == wn, "and so are its %d wall pieces (%d)" % [wn, wthin])
	ok(is_equal_approx(clinic["roof"].modulate.a, 1.0), "the roof is not taken off: he is not inside")
	# the window is not a look into the rooms: furniture and people inside are not drawn meanwhile
	var furn := 0
	var shown := 0
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		if p.get("node") == null or p["def"].has("door") or bool(p["def"].get("flat", false)) or (p["tiles"] as Array).is_empty() or not rect.has_point(p["tiles"][0]): continue
		furn += 1
		if p["node"].visible: shown += 1
	ok(furn >= 6 and shown == 0, "none of the %d pieces of furniture inside is drawn (%d are)" % [furn, shown])
	var guest: Actor = null
	for a in m.actors:
		if a != m.player and not a.dead and not rect.has_point(a.hex) and guest == null: guest = a
	var was: Vector2i = guest.hex if guest != null else Vector2i.ZERO
	if guest != null:
		guest.teleport(Vector2i(41, 14))
		await _wait(0.4)
		ok(guest.veiled and guest.visible and not guest._body.visible, "somebody inside is not drawn either, and stays what the game calls visible")
		ok(amb.people(true).size() >= 1 and not amb._hole_at.has(guest), "no window opens on him")
		guest.teleport(was)
		await _wait(0.4)
		ok(not guest.veiled and guest._body.visible, "out of the house he is drawn again")
	m.player.teleport(Vector2i(31, 27))
	var back := 0
	for i in 12:                                      # (a busy computer draws few frames a second)
		await _wait(0.5)
		back = 0
		for t in m.walls:
			if rect.has_point(t) and is_equal_approx(m.walls[t]["s"].modulate.a, 1.0) and m.walls[t]["s"].material == null: back += 1
		if back == wn and _whole(clinic["roof"]): break
	ok(_whole(clinic["roof"]) and back == wn, "away from it roof and walls are solid again (%d of %d walls, roof %s, player at %s, thin tiles %s)" % [back, wn, _whole(clinic["roof"]), m.player.hex, amb._wall_t.keys().slice(0, 6)])
	shown = 0
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		if p.get("node") != null and not p["def"].has("door") and not (p["tiles"] as Array).is_empty() and rect.has_point(p["tiles"][0]) and p["node"].visible: shown += 1
	ok(shown >= furn and amb._in_hidden.is_empty(), "and the furniture is back (%d)" % shown)
	m.player.teleport(Vector2i(36, 11))
	await _wait(0.6)
	m.player.teleport(Vector2i(41, 15))
	await _wait(0.5)
	ok(amb._in_hidden.is_empty(), "stepping inside from behind shows the room at once")
	m.player.teleport(Vector2i(28, 22))
	await _wait(1.0)
	var thin_solid := 0
	var thin_plant := 0
	for e in amb._tall:
		if float(e["a"]) < 0.99:
			if bool(e["solid"]): thin_solid += 1
			else: thin_plant += 1
	ok(thin_solid >= 1, "behind the clock tower a tall structure goes thin (%d, plants %d)" % [thin_solid, thin_plant])
	for e in amb._tall:
		if bool(e["solid"]) and float(e["a"]) < 0.99:
			ok(float(e["a"]) > 0.6, "  only slightly: alpha %.2f" % float(e["a"]))
			break

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_facing()
	_test_placement()
	await _test_see_through()
	if fails == 0: print("PLACEMENT OK")
	else: print("PLACEMENT FAILED: ", fails)
	get_tree().quit()

const Furnish = preload("res://scripts/systems/furnish.gd")
func _furnish() -> void:
	## A room of 8 x 6 inside walls: a crate before the cupboard, a chair in the middle of nowhere, a desk nobody can sit at.
	var fl: Array = []
	var wl: Array = []
	for y in 12:
		fl.append("t".repeat(14))
		wl.append("".join(range(14).map(func(x: int) -> String: return "#" if (x in [2, 11] and y >= 2 and y <= 9) or (y in [2, 9] and x >= 2 and x <= 11) else ".")))
	var def := {"id": "t_furnish", "w": 14, "h": 12, "outdoor": false, "floor": fl, "floor_key": {"t": "tiles_clinic"}, "walls": wl, "wall_key": {"#": "concrete"}, "actors": [], "spawns": {"default": [7, 7]}, "zones": [],
		"props": [{"id": "p1", "prop": "locker", "x": 5, "y": 3}, {"id": "p2", "prop": "crate_large", "x": 5, "y": 4}, {"id": "p3", "prop": "chair", "x": 7, "y": 6, "solid": false}, {"id": "p4", "prop": "table", "x": 4, "y": 7}, {"id": "p5", "prop": "desk", "x": 8, "y": 3}]}
	var twin: Dictionary = def.duplicate(true)
	var did: Dictionary = Furnish.tidy(def, func() -> bool: return true)
	var by := {}
	for p in def["props"]: by[p["id"]] = p
	ok(Vector2i(by["p2"]["x"], by["p2"]["y"]) != Vector2i(5, 4) and did["fronts"] == 1, "the crate steps away from the locker %s" % str(by["p2"]))
	ok(absi(int(by["p3"]["x"]) - 4) + absi(int(by["p3"]["y"]) - 7) <= 2 or absi(int(by["p3"]["y"]) - 3) == 1, "the lost chair goes to a table %s" % str(by["p3"]))
	ok((def["props"] as Array).filter(func(p): return p["prop"] == "chair").size() >= 1 and did["added"] + did["chairs"] >= 1, "the desk has a chair %s" % str(did))
	var again: Dictionary = Furnish.tidy(twin, func() -> bool: return true)
	ok(str(twin["props"]) == str(def["props"]) and str(again) == str(did), "the same place comes out the same way")
	var shut: Dictionary = def.duplicate(true)
	shut["props"] = [{"id": "p1", "prop": "locker", "x": 5, "y": 3}, {"id": "p2", "prop": "crate_large", "x": 5, "y": 4}]
	Furnish.tidy(shut, func() -> bool: return int(shut["props"][1]["x"]) == 5 and int(shut["props"][1]["y"]) == 4)
	ok(int(shut["props"][1]["x"]) == 5 and int(shut["props"][1]["y"]) == 4, "a move that would close a way is taken back")
