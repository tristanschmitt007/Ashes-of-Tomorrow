extends Node
## Building shells (A40), headless.  TEST_TIMEOUT=400 tools/run_tests.sh t_buildings
## 1. data: every entry of data/buildings.json has its picture, a plan of the right size, layouts whose furniture exists
##    and stands on floor, and a door, keeper and quiet tile that can be walked to from the tile in front of the door
## 2. Sites: every generated settlement, farm, camp and ruin is built; places with shells pass Sites.check(), carry the
##    "shells()" hook and the table "which shell stands where" is printed; every shell is used somewhere
## 3. the engine: the Last Litre (four shells) and every shell on an empty lot: the extension takes the roof over, the
##    shell stays closed outside and on the open ground of its footprint, opens on the porch, in the door and inside,
##    walls, furniture and people of the interior are hidden while it is closed, the door can be walked to
## Prints BUILDINGS OK only when every check passed.
const Buildings = preload("res://scripts/systems/buildings.gd")
const Sites = preload("res://scripts/systems/sites.gd")
const Lot = preload("res://tests/shot_buildings.gd")
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0
var used := {}                    # shell id -> [place, ..]

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)
	return cond

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.state["time"] = 10 * 60
	test_data()
	test_sites()
	await test_engine()
	print("%d checks, %d failed" % [checks, fails])
	print("BUILDINGS OK" if fails == 0 else "BUILDINGS FAILED (%d)" % fails)
	get_tree().quit()

# ---------------------------------------------------------------- 1. data
func _walkable(st: Dictionary, id: String) -> Dictionary:
	## Tiles of the footprint that can be walked to from the tile in front of the door (4-neighbours, as the plan is drawn).
	var r: Rect2i = st["rect"]
	var hard := {}
	for e in st["walls"]: hard[Vector2i(int(e[0]), int(e[1]))] = true
	var man: Dictionary = DB.manifests["props"]
	for pd in (st["props"] as Array) + (st["furn"] as Array):
		if pd.has("door") or pd.has("zb"): continue
		var nm := String(pd.get("prop", ""))
		if not bool(pd.get("solid", DB.props.get(nm, {}).get("solid", not ["chair"].has(nm)))): continue
		var key := nm + "_r" if int(pd.get("r", 0)) == 1 and man.has(nm + "_r") else nm
		var sz: Array = man.get(key, {}).get("size", [1, 1])
		for dy in int(sz[1]):
			for dx in int(sz[0]): hard[Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)] = true
	var out: Vector2i = st["out"]
	var seen := {out: true}
	var q: Array = [out]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		for n in [cur + Vector2i(1, 0), cur + Vector2i(-1, 0), cur + Vector2i(0, 1), cur + Vector2i(0, -1)]:
			if seen.has(n) or hard.has(n) or not r.has_point(n): continue
			var c := Buildings.tile(id, n.x - r.position.x, n.y - r.position.y)
			var cc := Buildings.tile(id, cur.x - r.position.x, cur.y - r.position.y)
			if c == "." and (cc == "." or cc == ""): continue       # only the building itself, not the ground around it
			seen[n] = true
			q.append(n)
	seen["hard"] = hard
	return seen

func test_data() -> void:
	print("-- data")
	var db: Dictionary = Buildings.db()
	ok(db.size() == 16, "sixteen buildings in data/buildings.json (%d)" % db.size())
	ok(Buildings.ids().size() == db.size(), "every building has its picture in assets/roofs (%d of %d)" % [Buildings.ids().size(), db.size()])
	var man: Dictionary = DB.manifests["props"]
	for id in db:
		var d: Dictionary = db[id]
		var w := int(d["size"][0])
		var h := int(d["size"][1])
		ok(String(d.get("roof", "")) == "%s_%dx%d" % [id, w, h] and DB.manifests["roofs"].has(String(d.get("roof", ""))), "%s: roof key %s in the manifest" % [id, d.get("roof", "")])
		var plan_ok := (d["plan"] as Array).size() == h
		for row in d["plan"]:
			if String(row).length() != w: plan_ok = false
		ok(plan_ok, "%s: plan is %d x %d" % [id, w, h])
		ok((d.get("base", []) as Array).size() > 4, "%s: outline profile for depth sorting" % id)
		ok((d.get("layouts", []) as Array).size() >= 1, "%s: at least one layout" % id)
		for lay in d.get("layouts", []):
			var st: Dictionary = Buildings.stamp(id, 10, 10, {"layout": String(lay["id"])})
			var where := "%s/%s" % [id, lay["id"]]
			var r: Rect2i = st["rect"]
			ok(r.has_point(st["door"]) and st["out"] != st["door"], "%s: the door lies inside the footprint" % where)
			ok((st["zones"] as Array).size() == 2 and String(st["zones"][0].get("roof", "")) == id and not st["zones"][1].has("roof"), "%s: a zone with the shell and one for the rooms" % where)
			var bad := ""
			for pd in st["furn"]:
				if not man.has(String(pd.get("prop", ""))): bad = String(pd.get("prop", ""))
				var c := Buildings.tile(id, int(pd["x"]) - 10, int(pd["y"]) - 10)
				if not "_,:".contains(c) or c == "": bad = "%s on '%s'" % [pd.get("prop", ""), c]
				if pd.get("container") is Dictionary and pd["container"].has("loot") and not DB.loot.has(String(pd["container"]["loot"])): bad = "loot " + String(pd["container"]["loot"])
			ok(bad == "", "%s: furniture exists and stands on floor (%s)" % [where, bad])
			if String(d.get("kind", "")) == "gate": continue
			var seen := _walkable(st, id)
			var lost := 0
			for e in st["floors"]:
				var t := Vector2i(int(e[0]), int(e[1]))
				var c := Buildings.tile(id, t.x - 10, t.y - 10)
				if "_DdGg".contains(c) and not seen.has(t) and not (seen["hard"] as Dictionary).has(t): lost += 1
			ok(lost == 0, "%s: the rooms can be walked through from the door (%d tiles cut off)" % [where, lost])
			var kp: Vector2i = st["keeper"]
			ok(seen.has(kp) or Buildings.tile(id, kp.x - 10, kp.y - 10) == ".", "%s: the keeper's place can be reached" % where)
			ok(seen.has(st["free"]), "%s: the quiet tile can be reached" % where)
	ok(not Buildings.for_role("house", "e", 12, 12).is_empty() and Buildings.for_role("house", "e", 3, 3).is_empty(), "for_role() respects role, side and lot size")
	ok(Buildings.stamp("no_such_building", 0, 0).is_empty(), "an unknown building stamps nothing")

# ---------------------------------------------------------------- 2. generated places
## Furniture that shows the room its side or its back: data/props.json "front" says which way a picture faces
## ("x": plain faces +x, r faces +y; "y": plain faces +y, r is the back view). Tables have no back.
func backs(def: Dictionary) -> Array:
	var out: Array = []
	var walls: Array = def.get("walls", [])
	var is_wall := func(x: int, y: int) -> bool:
		if y < 0 or y >= walls.size() or x < 0 or x >= String(walls[y]).length(): return false
		var c := String(walls[y])[x]
		return c != "." and c != " "
	for pd in def.get("props", []):
		var nm := String(pd.get("prop", ""))
		var front := String(DB.props.get(nm, {}).get("front", ""))
		if front == "" or nm.begins_with("f_table"): continue
		if pd.has("face"):                    # Furnish has turned it: then the picture that looks that way must have a wall behind it
			var F = preload("res://scripts/systems/facing.gd")
			var w := func(tx: int, ty: int) -> bool: return is_wall.call(tx, ty)
			var pic: String = F.pick(F.base(nm), int(pd.get("r", 0)), int(pd["x"]), int(pd["y"]), DB.manifests["props"], w, String(pd["face"]))
			if F.code_of(pic) != String(pd["face"]) or F.back_of(F.base(nm), pic, int(pd["x"]), int(pd["y"]), DB.manifests["props"], w) != 2: out.append("%s at %d,%d faces %s" % [nm, pd["x"], pd["y"], pd["face"]])
			continue
		var r := int(pd.get("r", 0))
		var man: Dictionary = DB.manifests["props"]
		var key := nm + "_r" if r == 1 and man.has(nm + "_r") else nm
		var sz: Array = man.get(key, {}).get("size", [1, 1])
		var x := int(pd["x"])
		var y := int(pd["y"])
		var west := true                      # the whole side stands at the wall
		var north := true
		var west_any := false                 # a part of it does (a long piece beside a door)
		var north_any := false
		for j in int(sz[1]):
			if is_wall.call(x - 1, y + j): west_any = true
			else: west = false
		for i in int(sz[0]):
			if is_wall.call(x + i, y - 1): north_any = true
			else: north = false
		var faces := ("x" if r == 0 else "y") if front == "x" else ("y" if r == 0 else "back")
		if faces == "back" or (faces == "x" and north and not west_any) or (faces == "y" and west and not north_any):
			out.append("%s at %d,%d r %d" % [nm, x, y, r])
	return out

func test_sites() -> void:
	print("-- generated places")
	var n := {"village": 0, "town": 0, "farm": 0, "camp": 0, "ruin": 0}
	var with := {"village": 0, "town": 0, "farm": 0, "camp": 0, "ruin": 0}
	var ids: Array = DB.locations.keys()
	ids.sort()
	for id in ids:
		if Sites.hand_map(id) != "": continue
		var gen := String(Sites.conf(id).get("gen", ""))
		if not n.has(gen): continue
		var def: Dictionary = Sites.build(id)
		if not ok(not def.is_empty(), "%s: is built" % id): continue
		n[gen] += 1
		var here := {}
		for z in def.get("zones", []):
			var roof := String(z.get("roof", ""))
			if roof.begins_with("tb_"):
				here[roof] = true
				ok(DB.manifests["roofs"].has("%s_%dx%d" % [roof, int(z["w"]), int(z["h"])]), "%s: zone of %s has the size of its picture" % [id, roof])
		var turned := backs(def)
		ok(turned.is_empty(), "%s: furniture stands with its back to its wall %s" % [id, str(turned.slice(0, 3))])
		if here.is_empty(): continue
		with[gen] += 1
		for roof in here:
			if not used.has(roof): used[roof] = []
			used[roof].append(id)
		var problems: Array = Sites.check(def)
		ok(problems.is_empty(), "%s: spawn reaches every door, person and container %s" % [id, str(problems.slice(0, 3))])
		ok((def.get("on_enter", []) as Array).has("shells()"), "%s: the map starts the shells extension" % id)
		if gen == "farm": ok(here.size() >= 6, "%s: a farmstead of at least six different shells (%d)" % [id, here.size()])
	for gen in n: print("   %-8s %2d places, %2d with 3D shells" % [gen, n[gen], with[gen]])
	ok(n["farm"] >= 3 and with["farm"] == n["farm"], "farms are built from shells (%d)" % n["farm"])
	ok(with["village"] >= 5 and with["town"] >= 5, "settlements and towns mix shells with the old roofs (%d villages, %d towns)" % [with["village"], with["town"]])
	ok(with["ruin"] >= 5, "ruins have their big ruin (%d)" % with["ruin"])
	ok(with["camp"] >= 2, "camps with a caravan or a shack (%d)" % with["camp"])
	for mid in ["roadhouse", "eisenheim", "kreuzweg"]:
		var turned := backs(DB.map(mid))
		ok(turned.is_empty(), "%s: furniture stands with its back to its wall %s" % [mid, str(turned.slice(0, 3))])
	for z in DB.map("roadhouse").get("zones", []):
		var roof := String(z.get("roof", ""))
		if roof.begins_with("tb_"):
			if not used.has(roof): used[roof] = []
			used[roof].append("roadhouse (hand-made)")
	var keys: Array = Buildings.db().keys()
	keys.sort()
	print("-- which shell stands where")
	for id in keys:
		var places: Array = used.get(id, [])
		print("   %-16s %2d: %s" % [id, places.size(), ", ".join(PackedStringArray(places.slice(0, 9))) + (" .." if places.size() > 9 else "")])
		ok(not places.is_empty(), "%s is used in at least one place" % id)

# ---------------------------------------------------------------- 3. the engine
func go(map_id: String) -> void:
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await gs.enter_map(map_id, "default")
	gs.close_window()
	m = gs.map

func stand(t: Vector2i) -> void:
	## Puts the player on a tile and lets the fade run to its end.
	m.player.teleport(t)
	m._on_player_step()
	for i in 40: await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	for i in 3: await get_tree().process_frame

func test_engine() -> void:
	print("-- the Last Litre")
	await go("roadhouse")
	if not ok(m != null and m.ext.has("shells"), "the roadhouse starts the shells extension"): return
	var e = m.ext["shells"]
	var own := 0                               # its own four; more stand in the land around
	for z in m.zones:
		if m.def["core"][2] > z["rect"].position.x and m.def["core"][3] > z["rect"].position.y and not e.info(String(z["def"].get("id", ""))).is_empty(): own += 1
	ok(own == 4 and e.count() >= 4, "four shells on the roadhouse (%d, %d with the land around)" % [own, e.count()])
	await stand(Vector2i(13, 17))
	var wilma = m.actor_by_id("rh_wilma")
	var wall: Sprite2D = m.walls[Vector2i(4, 12)]["s"]
	ok(not e.is_open("rh_diner") and not wall.visible and wilma != null and not wilma.visible, "outside the diner: shell closed, wall and landlady hidden")
	ok(m.props.has("rh_jukebox") and not m.props["rh_jukebox"]["node"].visible, "outside the diner: the jukebox is hidden")
	ok(m.actor_by_id("rh_tessen").visible, "the attendant under the canopy can be seen from outside")
	await stand(Vector2i(30, 22))                  # (the yard in front of her counter: the shop opens from there, zone key "peek")
	ok(m.actor_by_id("rh_lotte").visible and e.is_open("rh_shop_shell"), "the girl behind the shop counter can be seen from the yard in front of it")
	await stand(Vector2i(13, 17))
	ok(not e.is_open("rh_shop_shell"), "and the shop is shut again from the diner")
	await stand(Vector2i(11, 17))
	ok(e.is_open("rh_diner") and wall.visible and wilma.visible and m.props["rh_jukebox"]["node"].visible, "on the diner steps: shell open, interior and landlady shown")
	ok(not e.is_open("rh_station") and not e.is_open("rh_garage"), "the other shells stay closed")
	await stand(Vector2i(8, 15))
	ok(e.is_open("rh_diner") and m.find_path(m.player.hex, wilma.hex, m.player, 1).size() > 0, "inside the diner: open, and the landlady can be walked to")
	await stand(Vector2i(12, 36))
	ok(e.is_open("rh_station") and not e.is_open("rh_diner"), "under the canopy the station opens and the diner closes again")
	await stand(Vector2i(16, 40))
	ok(not e.is_open("rh_station"), "on the open ground of the station's footprint the shell stays closed")
	ok(e.shell_at(Vector2i(7, 37)) != "" and e.shell_at(Vector2i(30, 36)) == "", "shell_at() knows building tiles")
	await stand(Vector2i(41, 25))
	ok(e.is_open("rh_garage") and m.props["rh_pit"]["node"].visible, "in the garage the grease pit is shown")

	print("-- every shell on an empty lot")
	for id in Buildings.ids():
		var d: Dictionary = Buildings.db()[id]
		var def: Dictionary = Lot.lot(id, "")
		def["id"] = "tb_lot_" + id
		G.state["maps"][def["id"]] = {"def": def}
		await go(def["id"])
		if not ok(m != null and m.id == def["id"] and m.ext.has("shells"), "%s: lot loads with the extension" % id): continue
		e = m.ext["shells"]
		var st: Dictionary = Buildings.stamp(id, 14, 14, {"furnish": false})
		var out: Vector2i = st["out"]
		var door: Vector2i = st["door"]
		ok(e.count() == 1, "%s: one shell" % id)
		var r: Rect2i = st["rect"]
		await stand(Vector2i(r.end.x + 1, out.y) if st["side"] == "e" else Vector2i(out.x, r.end.y + 1))
		var zid := "b_14_14"
		var hidden := true
		for t in m.walls:
			if e.shell_at(t) != "" and m.walls[t]["s"].visible: hidden = false
		ok(not e.is_open(zid) and hidden, "%s: closed from outside, no wall of the interior shows" % id)
		ok(m.find_path(m.player.hex, door, m.player, 0).size() > 0, "%s: the player can walk to the door tile" % id)
		await stand(door)
		ok(e.is_open(zid), "%s: open in the door" % id)
		if String(d.get("kind", "")) != "gate":
			var inside: Vector2i = door + (st["inward"] as Vector2i)
			await stand(inside)
			var shown := true
			for t in m.walls:
				if e.shell_at(t) != "" and not m.walls[t]["s"].visible: shown = false
			ok(e.is_open(zid) and shown and not m.is_blocked(inside), "%s: open inside, walls shown" % id)
			ok(m._zone_in != null and String(m._zone_in["def"].get("id", "")) == zid, "%s: inside counts as the zone of the rooms" % id)
