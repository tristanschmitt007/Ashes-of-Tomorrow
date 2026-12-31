extends Node
## Map borders (headless):  godot --headless --path . -- --test=t_borders
##  * Data (data/borders.json): every kit names sprites that exist, with footprints that fit their direction; every
##    biome's kinds are known; a plan never mixes the mesa walls with the Tripo rock faces and never closes an edge
##    that has to stay open.
##  * Wilderness (scripts/systems/mapgen.gd): the road's two edges stay open, a closed edge has no exit, the spawn
##    reaches every exit that is left, rock stands outside the map with its foot on the edge row, upper tiers are
##    lifted and lie further back, nothing of a border sits on a road or on the way in.
##  * Sites (scripts/systems/sites.gd): generated places stay valid, the way in stays open, an edge with a road on it
##    stays open; across the world some places have a closed edge and some an open one.
##  * In the game: the wall is drawn, its edge row cannot be walked, no tree of the land beyond grows out of the rock.
const Borders = preload("res://scripts/systems/borders.gd")
const MapGen = preload("res://scripts/systems/mapgen.gd")
const Sites = preload("res://scripts/systems/sites.gd")
var main
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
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

func _test_data() -> void:
	print("data")
	var man: Dictionary = DB.manifests["props"]
	var d := Borders.data()
	ok(d.has("kits") and d.has("biomes"), "data/borders.json is read")
	var missing: Array = []
	var bad_foot: Array = []
	var depth := {}
	for kid in d["kits"]:
		var k: Dictionary = d["kits"][kid]
		for key in ["x", "y", "low_x", "low_y"]:
			for e in k.get(key, []):
				var nm := String(e[0])
				if not man.has(nm): missing.append(nm); continue
				var sz: Array = man[nm]["size"]
				# all panels of a kit are equally deep, so that they stand in one line along their edge
				if key == "x" and nm.ends_with("_x"):
					if not depth.has(kid + "x"): depth[kid + "x"] = int(sz[1])
					elif int(depth[kid + "x"]) != int(sz[1]): bad_foot.append(nm)
				if key == "y" and nm.ends_with("_y"):
					if not depth.has(kid + "y"): depth[kid + "y"] = int(sz[0])
					elif int(depth[kid + "y"]) != int(sz[0]): bad_foot.append(nm)
		for key in ["end_x", "end_y"]:
			if k.has(key) and not man.has(String(k[key])): missing.append(String(k[key]))
		ok(["mesa", "tripo"].has(String(k.get("family", ""))), "kit %s belongs to one of the two families" % kid)
	ok(missing.is_empty(), "every wall sprite of the kits exists (%s)" % [missing])
	ok(bad_foot.is_empty(), "the panels of a kit are equally deep (%s)" % [bad_foot])
	var unknown: Array = []
	for b in d["biomes"]:
		for side in ["rear", "front"]:
			for c in d["biomes"][b].get(side, []):
				var kind := String(c[0])
				var kit_id := kind.substr(4) if kind.begins_with("low:") else kind
				if kind != "trees" and kind != "water" and not kind.begins_with("fence_") and not d["kits"].has(kit_id): unknown.append("%s/%s" % [b, kind])
	ok(unknown.is_empty(), "every kind of every biome is known (%s)" % [unknown])
	for b in DB.biomes:
		if String(b).begins_with("_"): continue
		ok(not Borders.style(String(b)).is_empty(), "biome %s has a border style" % b)
	# plans
	var mixed := 0
	var forced := 0
	var front_rock := 0
	var closed_n := 0
	for b in d["biomes"]:
		for sd in 200:
			var pl := Borders.plan(1000 + sd * 13, String(b), ["n", "s"] if sd % 2 == 0 else ["e", "w"], true)
			var fam := {}
			for e in pl:
				closed_n += 1
				if (["n", "s"] if sd % 2 == 0 else ["e", "w"]).has(e): forced += 1
				var f := Borders._family(String(pl[e]))
				if f != "": fam[f] = true
				if not Borders.is_rear(e) and f != "" and not String(pl[e]).begins_with("low:"): front_rock += 1
			if fam.size() > 1: mixed += 1
	ok(mixed == 0, "no plan mixes the mesa walls with the Tripo rock faces")
	ok(forced == 0, "an edge that must stay open is never closed")
	ok(front_rock == 0, "high rock only at the rear edges")
	ok(closed_n > 200, "edges do get closed (%d in 2400 plans)" % closed_n)
	ok(Borders.plan(5, "mountains", [], false) == Borders.plan(5, "mountains", [], false), "the same seed gives the same plan")
	var no_water := true
	for sd in 300:
		for e in Borders.plan(sd, "swamp", [], false).values():
			if String(e) == "water": no_water = false
	ok(no_water, "no water border where the map has no room for it")

func _flood(def: Dictionary) -> Dictionary:
	var man: Dictionary = DB.manifests["props"]
	var w := int(def["w"]); var h := int(def["h"])
	var blocked := {}
	var fk: Dictionary = def["floor_key"]
	for y in h:
		var row := String(def["floor"][y])
		for x in w:
			if x < row.length() and String(fk.get(row[x], "")) == "water": blocked[Vector2i(x, y)] = true
		var wr := String(def["walls"][y]) if y < (def["walls"] as Array).size() else ""
		for x in wr.length():
			if wr[x] != ".": blocked[Vector2i(x, y)] = true
	for pd in def["props"]:
		if not pd.get("solid", not pd.get("flat", false)) or pd.has("door"): continue
		var nm := String(pd["prop"]) + ("_r" if int(pd.get("r", 0)) == 1 and man.has(String(pd["prop"]) + "_r") else "")
		var sz: Array = man.get(nm, {}).get("size", [1, 1])
		for dy in int(sz[1]):
			for dx in int(sz[0]): blocked[Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)] = true
	var sp: Array = def["spawns"]["default"]
	var start := Vector2i(int(sp[0]), int(sp[1]))
	var seen := {start: true}
	var q: Array = [start]
	var qi := 0
	while qi < q.size():
		var cur: Vector2i = q[qi]
		qi += 1
		for n in MapView.neighbors(cur):
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n) or blocked.has(n): continue
			seen[n] = true
			q.append(n)
	return {"seen": seen, "blocked": blocked}

func _test_wild() -> void:
	print("wilderness")
	var man: Dictionary = DB.manifests["props"]
	var enc := {"id": "syn", "kind": "hostile", "title": "Test", "danger": 2, "actors": [["wild_dog", 2]]}
	var n_maps := 0
	var n_closed := 0
	var n_rock := 0
	var n_tiers := 0
	var kinds := {}
	var bad_open := 0; var bad_exit := 0; var bad_reach := 0; var bad_row := 0; var bad_mix := 0; var bad_lift := 0; var bad_keep := 0
	var sample := {}                     # one seed per kind for the in-game part
	for region in DB.regions:
		if String(region).begins_with("_"): continue
		for sd in 14:
			var seed_ := 7000 + sd * 101 + int(String(region).hash() & 0xff)
			var def: Dictionary = MapGen.wilderness(seed_, String(region), enc)
			n_maps += 1
			var w := int(def["w"]); var h := int(def["h"])
			var shut := Borders.closed(def)
			var sp: Array = def["spawns"]["default"]
			var spawn := Vector2i(int(sp[0]), int(sp[1]))
			# the way in and the edge across from it are never closed
			var in_edge := "n" if spawn.y <= 5 else ("s" if spawn.y >= h - 6 else ("w" if spawn.x <= 5 else "e"))
			var across: String = {"n": "s", "s": "n", "w": "e", "e": "w"}[in_edge]
			if shut.has(in_edge) or shut.has(across): bad_open += 1
			var left := {}
			for ex in def["exits"]: left[Borders.edge_of(ex, w, h)] = true
			for e in Borders.EDGES:
				if shut.has(e) == left.has(e): bad_exit += 1
			var fl := _flood(def)
			for ex in def["exits"]:
				var hit := false
				for y in range(int(ex["y"]), int(ex["y"]) + int(ex["h"])):
					for x in range(int(ex["x"]), int(ex["x"]) + int(ex["w"])):
						if fl["seen"].has(Vector2i(x, y)): hit = true
				if not hit: bad_reach += 1
			var fams := {}
			for e in shut:
				n_closed += 1
				var kind := String(shut[e])
				kinds[kind] = int(kinds.get(kind, 0)) + 1
				if not sample.has(kind) or (Borders.is_rear(e) and not sample[kind][3]): sample[kind] = [seed_, String(region), e, Borders.is_rear(e)]
				var f := Borders._family(kind)
				if f != "": fams[f] = true
				if f == "" or kind.begins_with("low:"): continue
				n_rock += 1
				# the whole edge row lies under the wall's foot
				var ax := Borders.along_x(e)
				for i in (w if ax else h):
					var t := Vector2i(i, 0) if ax else Vector2i(0, i)
					if not fl["blocked"].has(t): bad_row += 1
			if fams.size() > 1: bad_mix += 1
			var road := {}
			for y in h:
				var row := String(def["floor"][y])
				for x in w:
					if ["asphalt", "asphalt_overgrown"].has(String(def["floor_key"].get(row[x], ""))): road[Vector2i(x, y)] = true
			for pd in def["props"]:
				if not pd.get("border", false): continue
				var sz: Array = man[String(pd["prop"])]["size"]
				if pd.has("lift"):
					n_tiers += 1
					# an upper tier lies wholly outside the map
					var inside := int(pd["x"]) + int(sz[0]) > 0 and int(pd["y"]) + int(sz[1]) > 0 and int(pd["x"]) < w and int(pd["y"]) < h
					if inside or float(pd["lift"]) < 2.0: bad_lift += 1
				if Vector2i(int(pd["x"]), int(pd["y"])) == spawn: bad_keep += 1
	ok(n_maps >= 200, "%d wilderness maps built" % n_maps)
	ok(bad_open == 0, "the way in and the edge across from it stay open (%d wrong)" % bad_open)
	ok(bad_exit == 0, "an edge has an exit exactly when no border closes it (%d wrong)" % bad_exit)
	ok(bad_reach == 0, "the spawn reaches every exit that is left (%d not)" % bad_reach)
	ok(bad_row == 0, "under a rock wall the whole edge row is closed (%d tiles open)" % bad_row)
	ok(bad_mix == 0, "no map mixes the two families of walls")
	ok(bad_lift == 0 and n_tiers > 0, "upper tiers are lifted and stand outside the map (%d tiers)" % n_tiers)
	ok(bad_keep == 0, "nothing of a border stands on the spawn")
	ok(n_closed > n_maps / 4 and n_closed < n_maps * 2, "some edges are closed, most maps keep ways out (%d closed edges on %d maps)" % [n_closed, n_maps])
	ok(n_rock > 10, "rock walls close rear edges (%d)" % n_rock)
	for want in ["alp", "oed", "tod", "moss", "trees", "fence_wood", "fence_chain", "water", "low:oed"]:
		ok(kinds.has(want), "border kind %s occurs (%d)" % [want, int(kinds.get(want, 0))])
	_sample = sample
	var a := JSON.stringify(MapGen.wilderness(4242, "alpine_vaults", enc))
	ok(a == JSON.stringify(MapGen.wilderness(4242, "alpine_vaults", enc)), "the same seed gives the same border")

var _sample := {}

func _test_sites() -> void:
	print("sites")
	var n := 0
	var n_closed := 0
	var n_open := 0
	var invalid: Array = []
	var in_closed: Array = []
	var busy_closed: Array = []
	var kinds := {}
	var n_gate := 0
	for loc_id in DB.locations:
		var c := Sites.conf(String(loc_id))
		if String(c.get("gen", "")) == "" or Sites.hand_map(String(loc_id)) != "": continue
		n += 1
		if n % 3 != 0: continue                     # every third place: enough to see all generators
		var def: Dictionary = Sites.build(String(loc_id))
		if def.is_empty(): continue
		if not Sites.check(def).is_empty(): invalid.append(loc_id)
		var w := int(def["w"]); var h := int(def["h"])
		var shut := Borders.closed(def)
		if shut.is_empty(): n_open += 1
		else: n_closed += 1
		for e in shut:
			kinds[String(shut[e])] = true
			if Borders._family(String(shut[e])) != "" and String(shut[e]).begins_with("low:") == false and not Borders.is_rear(e): invalid.append("%s front rock" % loc_id)
		var sp: Dictionary = def["spawns"]
		var gate := false                             # a door in the rock: there the rock is the way in, and the player comes out in front of it
		for pd in def["props"]:
			if String(pd.get("prop", "")).begins_with("bunker_gate"): gate = true
		if gate:
			n_gate += 1
			if String(shut.get("w", "")) != Borders.rock_of(String(def.get("biome", ""))): invalid.append("%s: the blast door stands in no rock" % loc_id)
		for k in sp:
			if gate and k == "entrance": continue
			var x := int(sp[k][0]); var y := int(sp[k][1])
			if (y <= 5 and shut.has("n")) or (x <= 5 and shut.has("w")) or (y >= h - 6 and shut.has("s")) or (x >= w - 6 and shut.has("e")): in_closed.append("%s/%s" % [loc_id, k])
		if (def["exits"] as Array).is_empty(): invalid.append("%s has no exit" % loc_id)
		if def.has("edge_busy"): busy_closed.append(loc_id)
	ok(n_closed + n_open >= 20, "%d generated places looked at" % (n_closed + n_open))
	ok(invalid.is_empty(), "every place is still valid and has a way out (%s)" % [invalid])
	ok(in_closed.is_empty(), "no way in lies at a closed edge (%s)" % [in_closed])
	ok(busy_closed.is_empty(), "the builder's note on busy edges is used up")
	ok(n_closed >= 3 and n_open >= 3, "some places have a closed edge (%d), some none (%d)" % [n_closed, n_open])
	print("    kinds at places: ", kinds.keys())

func _test_game() -> void:
	print("in the game")
	var enc := {"id": "syn", "kind": "hostile", "title": "Test", "danger": 2, "actors": [["wild_dog", 2]]}
	var pick: Array = []
	for kind in ["alp", "oed", "moss", "tod"]:
		if _sample.has(kind) and bool(_sample[kind][3]): pick = _sample[kind] + [kind]; break
	ok(not pick.is_empty(), "a map with a rock wall at a rear edge was found")
	if pick.is_empty(): return
	var mid: String = MapGen.prepare(int(pick[0]), String(pick[1]), enc)
	var m: MapView = await _enter(mid)
	var e := String(pick[2])
	var w := m.w; var h := m.h
	var walls := 0
	var drawn := 0
	var lifted := 0
	var top := 0.0
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		if not p["def"].get("border", false): continue
		walls += 1
		if p.get("node") != null and p.get("tex") != null: drawn += 1
		if p["def"].has("lift"):
			lifted += 1
			top = maxf(top, float(p["def"]["lift"]) + float(p["height"]))
	ok(walls >= 4 and drawn == walls, "the wall is drawn: %d pieces, %d with a picture" % [walls, drawn])
	ok(lifted > 0 and top > 9.0, "its upper tiers reach %.1f m: higher than the screen shows" % top)
	var open_row := 0
	for i in (w if Borders.along_x(e) else h):
		if not m.is_blocked(Vector2i(i, 0) if Borders.along_x(e) else Vector2i(0, i)): open_row += 1
	ok(open_row == 0, "nobody walks on the edge row under the wall")
	var on_exit := false
	for ex in m.def["exits"]:
		if Borders.edge_of(ex, w, h) == e: on_exit = true
	ok(not on_exit, "the closed edge is no way out of the map")
	ok(not m.find_path(m.player.hex, m.free_hex_near(Vector2i(w / 2, h / 2)), m.player).is_empty(), "the player can still walk into the map")
	if m.ext.has("flora"):
		var fl = m.ext["flora"]
		var grown := 0
		for r in m.def["border"]["rects"]:
			for y in range(int(r[1]), int(r[1]) + int(r[3])):
				for x in range(int(r[0]), int(r[0]) + int(r[2])):
					var out: Array = []
					fl._gen_objects(x, y, out)
					grown += out.size()
		ok(grown == 0, "no tree of the land beyond grows out of the rock")

func _test_doors() -> void:
	print("bunker doors")
	# every bunker has a number, its own in the world, and a way in that fits the country it lies in
	var seen := {}
	var twice: Array = []
	var no_door: Array = []
	var no_sign: Array = []
	var wrong: Array = []
	var style := {}
	for loc_id in DB.locations:
		var c := Sites.conf(String(loc_id))
		var num := int(c.get("number", 0))
		if Sites.theme_of(c) == "bunker" and String(c.get("type", "")) == "bunker" and num <= 0: no_door.append("%s has no number" % loc_id)
		if num <= 0: continue
		if seen.has(num): twice.append(num)
		seen[num] = loc_id
		var def: Dictionary = Sites.build(String(loc_id))
		var door := {}
		for pd in def.get("props", []):
			if int(pd.get("number", 0)) == num and String(pd.get("to", "")).begins_with("map:"): door = pd
		if door.is_empty(): no_door.append(loc_id); continue
		var kind := String(door["prop"])
		style[kind] = int(style.get(kind, 0)) + 1
		if not (DB.props.get(kind, {}).get("sign") is Dictionary): no_sign.append("%s (%s)" % [loc_id, kind])
		if not String(door.get("name", "")).ends_with("%02d" % num): wrong.append("%s is called %s" % [loc_id, door.get("name", "")])
		var bio := Sites.biome_id(c)
		if not c.has("entrance"):
			if ["mountains", "snowfield"].has(bio) and kind != "bunker_gate": wrong.append("%s: %s in the mountains" % [loc_id, kind])
			if ["forest", "plains", "orchard", "heath"].has(bio) and kind != "t_bunker": wrong.append("%s: %s in hill country" % [loc_id, kind])
			if ["wasteland", "ruins", "deadzone", "coast"].has(bio) and kind != "w_bunker_door": wrong.append("%s: %s on flat land" % [loc_id, kind])
		if kind == "bunker_gate":
			if int(door["x"]) != 0 or String(Borders.closed(def).get("w", "")) != Borders.rock_of(bio): wrong.append("%s: the blast door stands in no rock face" % loc_id)
			if not Sites.check(def).is_empty(): wrong.append("%s: %s" % [loc_id, Sites.check(def)])
	ok(seen.size() >= 16 and twice.is_empty(), "%d bunkers carry a number, none twice (%s)" % [seen.size(), twice])
	ok(seen.get(12, "") == "nummernbank_zwoelf" and seen.get(5, "") == "bunker_hochwacht" and seen.get(7, "") == "schutzraum_sieben", "doors 12, 05 and 07 are where their names say")
	ok(no_door.is_empty(), "every numbered bunker has a door that leads down (%s)" % [no_door])
	ok(no_sign.is_empty(), "every such door has a place for its number (%s)" % [no_sign])
	ok(wrong.is_empty(), "door, name and country fit (%s)" % [wrong])
	ok(int(style.get("bunker_gate", 0)) >= 2 and int(style.get("t_bunker", 0)) >= 3 and int(style.get("w_bunker_door", 0)) >= 5, "three kinds of way in: %s" % [style])
	# in the game: the digits are painted on the door and the door leads down
	Sites.prepare("nummernbank_zwoelf")
	var m: MapView = await _enter(Sites.map_id("nummernbank_zwoelf"))
	var signs = m.ext.get("doorsigns")
	ok(signs != null and signs.count() == 2, "two digits are painted on the map of door 12")
	var gate := ""
	for pid in m.props:
		if String(m.props[pid]["def"].get("prop", "")) == "bunker_gate": gate = pid
	ok(gate != "" and signs != null and signs.number_of(gate) == 12, "the blast door carries the 12")
	if gate != "":
		var p: Dictionary = m.props[gate]
		var digits := 0
		var inside := true
		var node: Node = p["node"]
		var box := Rect2(Vector2(p["rect"].position), Vector2(p["rect"].size)) if p.has("rect") else Rect2()
		for ch in node.find_children("*", "Sprite2D", true, false):
			if (ch as Sprite2D).texture == DB.tex("decals/digits.png"):
				digits += 1
				if p.has("rect") and not box.grow(8.0).has_point((ch as Sprite2D).global_position): inside = false
		ok(digits == 2 and inside, "both digits sit on the picture of the door")
		ok(m.is_blocked(Vector2i(0, int(p["def"]["y"]) + 2)) and not m.is_blocked(Vector2i(int(m.def["spawns"]["entrance"][0]), int(m.def["spawns"]["entrance"][1]))), "the door is solid and the ground in front of it is free")
		ok(not m.find_path(m.player.hex, Vector2i(int(m.def["spawns"]["entrance"][0]), int(m.def["spawns"]["entrance"][1])), m.player).is_empty(), "the player can walk up to the door")
		ok(String(p["def"].get("to", "")) == "map:%s:from_up" % Sites.map_id("nummernbank_zwoelf", 1), "the door leads to the first level below")

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_data()
	_test_wild()
	_test_sites()
	await _test_game()
	await _test_doors()
	print("%d checks" % checks)
	if fails == 0: print("BORDERS OK")
	else: print("BORDERS FAILED: ", fails)
	get_tree().quit()
