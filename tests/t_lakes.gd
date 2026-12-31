extends Node
## Ponds and lakes (headless):  godot --headless --path . -- --test=t_lakes [--list [--seeds=60]]
##  * Data: every lake of data/biomes.json exists with its three pictures, its ground plan has water in the middle and dry
##    ground around, its slices lie inside their picture, its look exists in data/water.json.
##  * Wilderness (scripts/systems/mapgen.gd): lakes come up about as often as the biome says, never on a trail, at the
##    spawn or on a prop; every open edge stays in reach.
##  * In the game: water and rock cannot be walked, the bank can; the pictures are drawn; no grass in the water; high
##    rocks block the view; the water rains when it rains.
const Lakes = preload("res://scripts/systems/lakes.gd")
const MapGen = preload("res://scripts/systems/mapgen.gd")
var main
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _test_data() -> void:
	print("data")
	var man: Dictionary = DB.manifests["lakes"]
	ok(man.size() >= 8, "assets/lakes has its lakes (%d)" % man.size())
	var missing: Array = []
	for b in DB.biomes:
		if String(b).begins_with("_"): continue
		for e in DB.biomes[b].get("lakes", {}).get("list", []):
			if not man.has(String(e[0])): missing.append("%s/%s" % [b, e[0]])
	ok(missing.is_empty(), "every lake the biomes name exists %s" % [missing])
	var bad: Array = []
	for id in man:
		var e: Dictionary = man[id]
		var bank := DB.tex("lakes/%s.png" % id)
		var mask := DB.tex("lakes/%s_w.png" % id)
		var stand := DB.tex("lakes/%s_t.png" % id)
		if bank == null or mask == null or stand == null: bad.append("%s: picture missing" % id); continue
		if bank.get_size() != mask.get_size(): bad.append("%s: bank and water differ in size" % id)
		var rows: Array = e["grid"]
		if rows.size() != int(e["size"][1]) or String(rows[0]).length() != int(e["size"][0]): bad.append("%s: grid" % id)
		var wet := 0
		for r in rows: wet += String(r).count("~")
		if wet < 3: bad.append("%s: hardly any water (%d tiles)" % [id, wet])
		for t: Vector2i in Lakes.plan(id, 0, 0):
			if Lakes.plan(id, 0, 0)[t] == "~" and (absi(t.x) >= int(e["size"][0]) / 2 or absi(t.y) >= int(e["size"][1]) / 2): bad.append("%s: water at the rim" % id)
		for s in e["slices"]:
			if int(s[0]) + int(s[2]) > stand.get_width() or int(s[1]) + int(s[3]) > stand.get_height(): bad.append("%s: slice outside" % id)
	ok(bad.is_empty(), "their pictures and ground plans fit together %s" % [bad])

func _test_wild() -> Dictionary:
	print("wilderness")
	var found := {}
	var on_trail: Array = []; var on_prop: Array = []; var cut: Array = []
	var reeds := 0
	var banks := {}
	for bid in DB.biomes:
		if DB.biomes[bid] is Dictionary:
			for e in (DB.biomes[bid] as Dictionary).get("banks", []): banks[String(e[0])] = true
	var maps := 0; var with := 0; var want := 0.0
	var seeds := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="): seeds = int(a.substr(8))
	for rid in DB.regions:
		var conf: Dictionary = MapGen.biome_data(rid).get("lakes", {})
		var n := 0
		for s in range(1, seeds + 1):
			var d: Dictionary = MapGen.wilderness(s, rid, {"kind": "event"})
			maps += 1
			want += float(conf.get("chance", 0.0))
			if d.get("lakes", []).is_empty(): continue
			with += 1; n += 1
			for l in d["lakes"]:
				if not found.has(l["id"]): found[l["id"]] = [rid, s, int(l["x"]), int(l["y"])]
			var lt := Lakes.tiles(d)
			var blocked := PackedByteArray(); blocked.resize(MapGen.W * MapGen.H)
			for t: Vector2i in lt:
				if lt[t] != ",": blocked[t.y * MapGen.W + t.x] = 1
			var sp := Vector2i(int(d["spawns"]["default"][0]), int(d["spawns"]["default"][1]))
			if lt.has(sp) or lt.has(Vector2i(int(d["focus"][0]), int(d["focus"][1]))): on_trail.append("%s:%d" % [rid, s])
			for p in d["props"]:
				var sz: Vector2i = MapGen.prop_size(String(p["prop"]), int(p.get("r", 0)))
				for dy in sz.y:
					for dx in sz.x:
						if banks.has(String(p["prop"])) and not bool(p.get("solid", true)) and String(lt.get(Vector2i(int(p["x"]), int(p["y"])), "")) == ",":      # cattails at the water's edge ("banks" in data/biomes.json)
							reeds += 1
							continue
						if lt.has(Vector2i(int(p["x"]) + dx, int(p["y"]) + dy)): on_prop.append("%s:%d %s" % [rid, s, p["prop"]])
			var reach := MapGen.flood(blocked, sp)
			for e in d["exits"]:
				var hit := false
				for i in maxi(int(e["w"]), int(e["h"])):
					if reach.has(Vector2i(int(e["x"]) + (i if int(e["w"]) > 1 else 0), int(e["y"]) + (i if int(e["h"]) > 1 else 0))): hit = true; break
				if not hit: cut.append("%s:%d %s" % [rid, s, e["name"]])
		if OS.get_cmdline_user_args().has("--list"): print("    %s: %d of %d" % [rid, n, seeds])
	if OS.get_cmdline_user_args().has("--list"):
		for id in found: print("    --wild=%s:%d --at=%d,%d   %s" % [found[id][0], found[id][1], found[id][2], found[id][3], id])
	ok(with >= int(want * 0.55), "lakes come up (%d of %d wild maps, %.0f wanted)" % [with, maps, want])
	ok(found.size() >= mini(8, DB.manifests["lakes"].size()), "and different ones (%d)" % found.size())
	ok(on_trail.is_empty(), "never on the spawn or the meeting point %s" % [on_trail])
	ok(reeds >= 5, "cattails grow at the banks where the biome has them (%d)" % reeds)
	ok(on_prop.is_empty(), "nothing stands in them %s" % [on_prop.slice(0, 5)])
	ok(cut.is_empty(), "no way out is cut off %s" % [cut])
	return found

func _enter(map_id: String) -> MapView:
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map(map_id, "default")
	gs.close_window()
	return gs.map

func _test_game(found: Dictionary) -> void:
	print("in the game")
	if found.is_empty(): return
	var best := ""
	for id in found:                    # one with high rocks if there is one
		if best == "" or ("".join(DB.manifests["lakes"][id]["grid"]) as String).contains("H"): best = id
	var f: Array = found[best]
	var mid: String = MapGen.prepare(int(f[1]), String(f[0]), {"kind": "event"})
	var m: MapView = await _enter(mid)
	m.stream.refresh(true)
	if not (m.def.get("lakes", []) as Array).is_empty(): best = String(m.def["lakes"][0]["id"])      # the lakes of a wide map lie in the land around
	print("    ", best, " in ", f[0])
	var wrong: Array = []; var free := 0; var seen_bad := 0
	for t: Vector2i in m.lake_tile:
		var k: String = m.lake_tile[t]
		if k == "," and not m.is_blocked(t): free += 1
		if k != "," and not m.is_blocked(t): wrong.append(t)
		if k == "H" and m.opaque[m.ti(t)] == 0: seen_bad += 1
		if m.is_water(t) != (k == "~"): wrong.append(t)
	ok(m.lake_tile.size() > 10 and wrong.is_empty(), "water and rock cannot be walked (%d tiles)" % m.lake_tile.size())
	ok(free > 3, "the bank can (%d tiles)" % free)
	ok(seen_bad == 0, "nobody looks through high rock")
	var ext = m.ext["lakes"]
	ok(ext != null, "the extension is there")
	var mats := 0; var slices := 0
	for c in m.find_children("*", "Sprite2D", true, false):
		var s := c as Sprite2D
		if s.material == DB.water_mat("", m.water_look(), "lake"): mats += 1
		if s.region_enabled and s.texture == DB.tex("lakes/%s_t.png" % best): slices += 1
	ok(mats == m.def["lakes"].size(), "every lake has its moving water (%d)" % mats)
	var same := 0
	for l in m.def["lakes"]: same += 1 if String(l["id"]) == best else 0
	ok(slices == same * DB.manifests["lakes"][best]["slices"].size(), "and what stands on its bank (%d slices)" % slices)
	var fl = m.ext["flora"]
	var grass := 0
	for t in m.lake_tile:
		if m.lake_tile[t] != "," and fl.allowed(t.x, t.y): grass += 1
	ok(grass == 0, "no grass grows in the water or on the rock")
	m.set_weather("rain")
	var rings := float(DB.water_mat("", m.water_look(), "lake").get_shader_parameter("rain"))
	ok(rings > 0.5 if m.weather == "rain" else rings == 0.0, "rings of rain on it, none where it falls as snow (%s: %.1f)" % [m.weather, rings])
	m.set_weather("clear")
	ok(float(DB.water_mat("", m.water_look(), "lake").get_shader_parameter("rain")) < 0.5, "and none when it is dry")

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	_test_data()
	var found := _test_wild()
	if not OS.get_cmdline_user_args().has("--list"): await _test_game(found)
	print("%d checks" % checks)
	if fails == 0: print("LAKES OK")
	else: print("LAKES FAILED: ", fails)
	get_tree().quit()
