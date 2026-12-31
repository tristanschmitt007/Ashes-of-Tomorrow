extends Node
## The ground (headless):  godot --headless --path . -- --test=t_ground
##  * The builder (scripts/world/ground.gd) on small made-up maps: one ground alone is one flat sheet; where two meet,
##    the upper one fades over the lower in a band and is drawn nowhere else; the edge sits where the tiles meet; a path
##    one tile wide stays a path; laid floors keep whole tiles; water keeps a shore of one tile; the meshes are sound.
##  * The tones: the grounds of a map are drawn towards each other, never by much; roads, floors and water stay out.
##  * data/floor_tones.json knows every ground texture and every ground of MapView.FLOOR_ORDER.
##  * The generators lay ground in areas, not tile by tile (wilderness and sites).
##  * In the game: the map draws its ground together with the land beyond its edge, the tones reach the materials,
##    and building the ground of a large map stays quick.
const Ground = preload("res://scripts/world/ground.gd")
const MapGen = preload("res://scripts/systems/mapgen.gd")
const Sites = preload("res://scripts/systems/sites.gd")
const ORDER := ["wood_planks", "asphalt", "dirt", "grass_lush", "water"]
const HARD := ["wood_planks"]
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

func _build(rows: Array, walls: Array = []) -> Dictionary:
	## rows: strings of one letter per tile: p planks, a asphalt, d dirt, g grass, w water, space = nothing.
	var key := {"p": "wood_planks", "a": "asphalt", "d": "dirt", "g": "grass_lush", "w": "water"}
	var h := rows.size()
	var w := String(rows[0]).length()
	var type_at := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or x >= w or y >= h: return ""
		return String(key.get(String(rows[y])[x], ""))
	var wall_at := func(x: int, y: int) -> bool:
		return walls.has(Vector2i(x, y))
	return Ground.build(0, 0, w, h, ORDER, HARD, type_at, wall_at)

func _tile_alpha(store: Dictionary, ft: String, x: int, y: int) -> Array:
	## [lowest, highest] alpha of ground `ft` on tile x,y, [] if it is not drawn there.
	if not store.has(ft): return []
	var vs: PackedVector2Array = store[ft][0]
	var cs: PackedColorArray = store[ft][2]
	var c := Vector2((x + 0.5 - (y + 0.5)) * 48.0, (x + 0.5 + y + 0.5) * 24.0)
	var lo := 2.0
	var hi := -1.0
	for i in range(0, vs.size(), 3):
		var m := (vs[i] + vs[i + 1] + vs[i + 2]) / 3.0
		if absf(m.x - c.x) < 30.0 and absf(m.y - c.y) < 15.0:      # a triangle of this tile
			for k in 3:
				lo = minf(lo, cs[i + k].a)
				hi = maxf(hi, cs[i + k].a)
	return [lo, hi] if hi >= 0.0 else []

func _sound(res: Dictionary) -> bool:
	for pass_n in ["base", "over"]:
		for ft in res[pass_n]:
			var a: Array = res[pass_n][ft]
			if a[0].size() == 0 or a[0].size() % 3 != 0 or a[0].size() != a[1].size() or a[0].size() != a[2].size(): return false
	return true

func _test_builder() -> void:
	print("the builder")
	var one := _build(["gggggg", "gggggg", "gggggg", "gggggg"])
	ok(one["base"].size() == 1 and one["over"].is_empty() and one["base"]["grass_lush"][0].size() == 24 * 6 and int(one["area"]["grass_lush"]) == 24, "one ground alone is one flat sheet, six vertices a tile")
	# dirt on the left, grass on the right, twelve tiles each way
	var rows: Array = []
	for y in 12: rows.append("dddddddddddd" + "gggggggggggg")
	var two := _build(rows)
	ok(_sound(two), "two grounds: every mesh has whole triangles, with a texture point and a colour for each vertex")
	ok(two["base"].has("dirt") and two["base"].has("grass_lush") and not two["over"].has("dirt"), "the lower ground is only ever a base")
	var far_in := _tile_alpha(two["base"], "grass_lush", 20, 6)
	ok(far_in.size() == 2 and far_in[0] == 1.0 and _tile_alpha(two["over"], "grass_lush", 20, 6).is_empty(), "far inside its own area the upper ground is a plain base")
	ok(_tile_alpha(two["over"], "grass_lush", 4, 6).is_empty() and _tile_alpha(two["base"], "dirt", 4, 6).size() == 2, "far inside the lower ground it is not drawn at all")
	var l1 := _tile_alpha(two["over"], "grass_lush", 11, 6)      # the last dirt tile
	var r1 := _tile_alpha(two["over"], "grass_lush", 12, 6)      # the first grass tile
	ok(l1.size() == 2 and r1.size() == 2 and l1[1] <= 0.55 and r1[0] >= 0.45 and l1[0] < 0.4 and r1[1] > 0.6, "at the seam it fades: below one half on the lower side, above on its own (%s | %s)" % [str(l1), str(r1)])
	ok(_tile_alpha(two["base"], "dirt", 12, 6).size() == 2 and _tile_alpha(two["base"], "dirt", 14, 6).size() == 2, "the lower ground runs on under the band, so nothing shows through")
	var l3 := _tile_alpha(two["over"], "grass_lush", 9, 6)
	ok(l3.is_empty() or l3[1] < 0.08, "three tiles out nothing of it is left")
	# a path one tile wide through grass
	rows = []
	for y in 12: rows.append("gggggdgggggg")
	var path := _build(rows)
	var on_path := _tile_alpha(path["over"], "grass_lush", 5, 6)
	var beside := _tile_alpha(path["over"], "grass_lush", 3, 6)
	ok(on_path.size() == 2 and on_path[0] < 0.45 and (beside.is_empty() or beside[0] > 0.6), "a path one tile wide stays open: the grass on both sides does not close over it (%s)" % str(on_path))
	# a road: what grows beside it stays off it
	rows = []
	for y in 12: rows.append("aaaaaagggggg")
	var road := _build(rows)
	var on_road := _tile_alpha(road["over"], "grass_lush", 5, 6)
	ok(on_road.size() == 2 and on_road[1] < 0.5, "grass does not reach onto the road beside it (%s)" % str(on_road))
	# laid floor and a wall
	rows = []
	for y in 8: rows.append("ppppgggg")
	var room := _build(rows, [Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7)])
	ok(_tile_alpha(room["over"], "grass_lush", 2, 4).is_empty() and _tile_alpha(room["over"], "grass_lush", 1, 4).is_empty(), "a laid floor keeps whole tiles: no grass creeps into the room")
	ok(_tile_alpha(room["over"], "grass_lush", 3, 4).size() == 2, "under the wall the ground from outside runs up to it")
	ok(not room["area"].has("wood_planks"), "laid floor does not count as grown ground")
	# water: a sheet of its own over the ground, the shore where its field crosses one half
	rows = []
	for y in 12: rows.append("ggggwwwwwwww")
	var pond := _build(rows)
	ok(_sound(pond) and _sound(room) and _sound(path), "all those meshes are sound")
	ok(not pond["base"].has("water") and not pond["over"].has("water") and pond["water"].has("water"), "water is no ground: it has a mesh of its own")
	var wa: Array = pond["water"]["water"]
	ok(wa[0].size() > 0 and wa[0].size() % 3 == 0 and wa[0].size() == wa[1].size() and wa[0].size() == wa[2].size(), "and that is sound too")
	var dry := _mid(wa, 2, 6)
	var last := _mid(wa, 3, 6)
	var first := _mid(wa, 4, 6)
	var deep := _mid(wa, 9, 6)
	ok(last.a < 0.5 and first.a > 0.5 and (dry.a < 0.0 or dry.a <= 0.3), "the shore lies between the last dry tile and the first wet one (%.2f | %.2f)" % [last.a, first.a])
	ok(deep.r > first.r + 0.2 and first.r > last.r, "it gets deeper away from the shore (%.2f, %.2f, %.2f)" % [last.r, first.r, deep.r])
	ok(_tile_alpha(pond["base"], "grass_lush", 5, 6).size() == 2, "the ground runs on under it, so the shallows are not empty")
	rows = []
	for y in 9: rows.append("ggggwgggg" if y == 4 else "ggggggggg")
	var puddle := _build(rows)
	ok(_mid(puddle["water"]["water"], 4, 4).a > 0.5 and _mid(puddle["water"]["water"], 5, 4).a < 0.5, "a single tile of water stays a puddle")
	for look in DB.water_data()["biomes"].values() + DB.water_data()["floors"].values():
		if not DB.water_data()["looks"].has(look): ok(false, "water look %s exists" % look)
	var bios: Array = []
	for b in DB.biomes:
		if not String(b).begins_with("_") and not DB.water_data()["biomes"].has(b): bios.append(b)
	ok(bios.is_empty(), "every biome has its water %s" % [bios])

func _mid(arr: Array, x: int, y: int) -> Color:
	## Colour of a water mesh in the middle of tile x,y; alpha -1 where there is none.
	var c := Vector2((x - y) * 48.0, (x + y + 1) * 24.0)
	var vs: PackedVector2Array = arr[0]
	for i in vs.size():
		if vs[i].distance_to(c) < 2.0: return arr[2][i]
	return Color(0, 0, 0, -1)

func _test_tones() -> void:
	print("the tones")
	var rgb: Dictionary = DB.floor_rgb()
	var miss: Array = []
	for ft in MapView.FLOOR_ORDER:
		if not rgb.has(ft): miss.append(ft)
	ok(miss.is_empty(), "every ground of MapView.FLOOR_ORDER has its average colour %s" % str(miss))
	miss = []
	for f in DirAccess.get_files_at("res://assets/floors"):
		if (f.ends_with(".webp") or f.ends_with(".png")) and not rgb.has(f.get_basename()): miss.append(f)
	ok(miss.is_empty() and rgb.size() >= 30, "data/floor_tones.json knows every ground texture (%d) %s" % [rgb.size(), str(miss)])
	var t := Ground.tones({"snow": 300, "alpine_rock": 600, "grass_dry": 100}, MapView.HARD, rgb)
	ok(t.size() == 3, "three grounds, three tones")
	var lum := func(v: Vector3) -> float: return (v.x + v.y + v.z) / 3.0
	ok(lum.call(t["snow"]) < 1.0 and lum.call(t["grass_dry"]) > 1.0, "the bright ground gets darker, the dark one brighter (snow %.2f, dry grass %.2f)" % [lum.call(t["snow"]), lum.call(t["grass_dry"])])
	var within := true
	for ft in t:
		for k in 3:
			if t[ft][k] < Ground.TONE_MIN - 0.001 or t[ft][k] > Ground.TONE_MAX + 0.001: within = false
	ok(within and absf(lum.call(t["alpine_rock"]) - 1.0) < 0.06, "never by more than about a sixth, and what covers most of the map hardly changes (%.2f)" % lum.call(t["alpine_rock"]))
	ok(Ground.tones({"grass_lush": 500}, MapView.HARD, rgb).is_empty(), "a map with one ground keeps it as it is")
	var t2 := Ground.tones({"grass_lush": 500, "asphalt": 4000, "wood_planks": 900, "water": 300, "moss": 200}, MapView.HARD, rgb)
	ok(t2.has("grass_lush") and t2.has("moss") and not t2.has("asphalt") and not t2.has("wood_planks") and not t2.has("water"), "roads, laid floors and water stay out of it")
	var t3 := Ground.tones({"grass_lush": 500, "moss": 200}, MapView.HARD, rgb)
	ok(t2["grass_lush"].is_equal_approx(t3["grass_lush"]), "so a road never greys the grass beside it")

func _lonely(rows: Array) -> float:
	## Share of tiles that have no neighbour of their own ground (of four).
	var h := rows.size()
	var w := String(rows[0]).length()
	var n := 0
	for y in range(1, h - 1):
		var r: String = rows[y]
		for x in range(1, w - 1):
			var c := r[x]
			if r[x - 1] != c and r[x + 1] != c and String(rows[y - 1])[x] != c and String(rows[y + 1])[x] != c: n += 1
	return float(n) / float((w - 2) * (h - 2))

func _test_generators() -> void:
	print("the generators")
	var worst := 0.0
	var kinds := 0
	for c in [["black_forest", 3], ["alpine_vaults", 7], ["drowned_coast", 5], ["ash_plains", 2], ["elbe_march", 6], ["berlin_hollows", 4]]:
		var def: Dictionary = MapGen.wilderness(int(c[1]), String(c[0]), {"kind": "neutral", "id": "t_ground"})
		var rows: Array = def["floor"]
		worst = maxf(worst, _lonely(rows))
		var seen := {}
		for r in rows:
			for ch in String(r): seen[ch] = true
		kinds = maxi(kinds, seen.size())
	ok(worst < 0.04, "wilderness: ground lies in areas, hardly a tile stands alone (worst map %.1f %%)" % (worst * 100.0))
	ok(kinds >= 3, "and a map still shows several grounds (up to %d)" % kinds)
	worst = 0.0
	var n := 0
	for id in DB.locations:
		if n >= 5: break
		if DB.locations[id].get("map", "") != "": continue        # a map made by hand
		var mid := String(Sites.prepare(String(id)))
		if mid == "" or not G.state["maps"].has(mid) or not (G.state["maps"][mid] as Dictionary).has("def"): continue
		var d: Dictionary = G.state["maps"][mid]["def"]
		if not d.has("floor"): continue
		worst = maxf(worst, _lonely(d["floor"]))
		n += 1
	ok(n >= 3 and worst < 0.05, "sites: the same (%d checked, worst %.1f %%)" % [n, worst * 100.0])

func _test_game() -> void:
	print("in the game")
	var m: MapView = await _enter("eisenheim")
	var fl = m.ext.get("flora")
	ok(fl != null and int(fl.ring()) == int(fl.BORDER), "outdoors the land beyond the edge is part of the ground (%d tiles)" % int(fl.BORDER))
	m.stream.finish_ground()                       # a wide map makes its ground in squares, the far ones later
	var meshes := 0
	var beyond := false
	for ch in m._floor_root.get_children():
		if ch is MeshInstance2D and not ch.is_queued_for_deletion():
			meshes += 1
			var bb: AABB = ch.mesh.get_aabb()
			if bb.position.y < -200.0: beyond = true
			if ch.material == null or ch.texture == null: meshes = -1000
	ok(meshes >= 4 and beyond, "the map draws its ground in %d meshes, each with texture and material, and they reach beyond its edge" % meshes)
	ok(m.floor_tones.size() >= 2, "Eisenheim tints %d grounds towards each other" % m.floor_tones.size())
	var set_ok := true
	for ft in m.floor_tones:
		var v = DB.floor_mat(ft).get_shader_parameter("tone")
		if not (v is Vector3) or not (v as Vector3).is_equal_approx(m.floor_tones[ft]): set_ok = false
	var cob = DB.floor_mat("cobble").get_shader_parameter("tone")
	ok(set_ok and (cob == null or (cob as Vector3).is_equal_approx(Vector3.ONE)), "the tones reach the materials; the cobbles keep their colour")
	# how long the ground of a large map takes
	var t0 := Time.get_ticks_msec()
	m._build_floor()
	var ms := Time.get_ticks_msec() - t0
	print("    ground of Eisenheim (%d x %d and %d tiles around): %d ms" % [m.w, m.h, int(fl.ring()), ms])
	ok(ms < 2500, "building it again takes %d ms" % ms)
	await get_tree().process_frame
	var inside: MapView = await _enter("roadhouse_under")
	var fi = inside.ext.get("flora")
	ok(fi == null or int(fi.ring()) == 0, "underground there is no land beyond the edge")
	ok(inside._floor_root.get_child_count() >= 1, "and the floor is drawn all the same")

func _test_feet() -> void:
	## A room of 4 x 3 tiles with a wall around it and nothing outside; its left half is a channel.
	print("wall feet and channels")
	var rows := ["......", ".~~cc.", ".~~cc.", ".~~cc.", "......"]
	var type_at := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or x > 5 or y > 4: return ""
		return {"~": "water", "c": "concrete_cracked"}.get(rows[y][x], "")
	var wall_at := func(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < 6 and y < 5 and rows[y][x] == "."
	var area := func(b: Dictionary, ft: String) -> Array:
		## [square metres, how far it reaches: least and greatest x and y in tiles]
		if not b["base"].has(ft): return [0.0, Rect2()]
		var us: PackedVector2Array = b["base"][ft][1]
		var r := Rect2(us[0] * 8.0, Vector2.ZERO)
		var a := 0.0
		for i in range(0, us.size(), 3):
			a += absf((us[i + 1] - us[i]).cross(us[i + 2] - us[i])) * 32.0
			for q in 3: r = r.expand(us[i + q] * 8.0)
		return [a, r]
	var plain: Dictionary = Ground.build(0, 0, 6, 5, [], [], type_at, wall_at)
	var c: Array = area.call(plain, "concrete_cracked")
	ok(c[1].is_equal_approx(Rect2(1, 0.5, 4.5, 4)) or c[1].is_equal_approx(Rect2(3, 0.5, 2.5, 4)) or c[1].is_equal_approx(Rect2(0.5, 0.5, 5, 4)), "the floor of a room without ground outside is drawn half a tile on, to the foot of the wall, and no further %s" % c[1])
	var low := func(x: int, y: int) -> String: return "mud" if type_at.call(x, y) == "concrete_cracked" else type_at.call(x, y)      # the water has fallen: mud beside it
	var bare: Dictionary = Ground.build(0, 0, 6, 5, ["mud"], [], low, wall_at)
	var ch: Dictionary = Ground.build(0, 0, 6, 5, ["mud"], [], low, wall_at, true)
	var l: Array = area.call(ch, "concrete")
	ok(not bare["base"].has("concrete") and l[0] > 0.9 and l[1].position.x >= 0.49 and l[1].end.x <= 3.01, "in a sewer a ledge of concrete closes the gap between channel and wall (%.2f m2, %s)" % [l[0], l[1]])
	ok(not ch["water"].is_empty() and not plain["water"].is_empty(), "both have their water")

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "T", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_builder()
	_test_feet()
	_test_tones()
	_test_generators()
	await _test_game()
	if fails == 0:
		print("GROUND OK (%d checks)" % checks)
	else:
		print("GROUND FAILED: %d of %d" % [fails, checks])
	get_tree().quit()
