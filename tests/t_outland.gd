extends Node
## The wide land around every outdoor place (scripts/systems/outland.gd): size, content, ways, determinism, older saves.
##   ~/tools/godot --headless --path . -- --test=t_outland [--png=/tmp/dir] [--only=loc_or_map_id]
const Sites = preload("res://scripts/systems/sites.gd")
const MapGen = preload("res://scripts/systems/mapgen.gd")
const Outland = preload("res://scripts/systems/outland.gd")
var main
var bad := 0
var n_ok := 0

func ok(c: bool, what: String) -> void:
	if c: n_ok += 1
	else:
		bad += 1
		print("  FAIL ", what)

func _arg(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return def

func _png(def: Dictionary, nm: String) -> void:
	var dir := _arg("png", "")
	if dir == "": return
	DirAccess.make_dir_recursive_absolute(dir)
	var k := 4
	var im := Image.create(int(def["w"]) * k, int(def["h"]) * k, false, Image.FORMAT_RGB8)
	for y in int(def["h"]):
		for x in int(def["w"]):
			var ft := String(def["floor_key"].get(String(def["floor"][y])[x], ""))
			var c := Color.from_hsv(fmod(absf(float(ft.hash() % 997)) / 997.0, 1.0), 0.25, 0.4)
			if Outland.ROADS.has(ft): c = Color(0.75, 0.75, 0.75)
			if ft == "water": c = Color(0.2, 0.4, 0.8)
			if def["wall_key"].get(String(def["walls"][y]).rpad(int(def["w"]), ".")[x], "") != "": c = Color(1, 1, 1)
			im.fill_rect(Rect2i(x * k, y * k, k, k), c)
	for p in def["props"]:
		var nm2 := String(p.get("prop", ""))
		var c := Color(0.85, 0.5, 0.2)
		if DB.props.get(nm2, {}).get("kind", "") == "tree" or nm2.begins_with("tree") or nm2.begins_with("tr_"): c = Color(0.1, 0.45, 0.15)
		if p.get("border", false): c = Color(0.2, 0.15, 0.1)
		if p.has("container"): c = Color(1, 1, 0)
		im.fill_rect(Rect2i(int(p["x"]) * k, int(p["y"]) * k, k, k), c)
	for a in def["actors"]: im.fill_rect(Rect2i(int(a["x"]) * k, int(a["y"]) * k, k, k), Color(1, 0, 0))
	var sp: Array = def["spawns"]["default"]
	im.fill_rect(Rect2i(int(sp[0]) * k - 4, int(sp[1]) * k - 4, 12, 12), Color(1, 0, 1))
	var T: Dictionary = Outland.S().Lakes.tiles(def)
	for t in T: if T[t] != ",": im.fill_rect(Rect2i(t.x * k, t.y * k, k, k), Color(0.2, 0.4, 0.9))
	im.save_png("%s/%s.png" % [dir, nm])

func _look(def: Dictionary, nm: String, ms: int, want_places := 12, known: Array = []) -> void:
	var w := int(def["w"])
	var h := int(def["h"])
	print("  %-24s %dx%d  %4d ms  props %d actors %d places %d lakes %d exits %d core %s" % [nm, w, h, ms, (def["props"] as Array).size(), (def["actors"] as Array).size(), (def.get("places", []) as Array).size(), (def.get("lakes", []) as Array).size(), (def["exits"] as Array).size(), def.get("core", [])])
	ok(bool(def.get("grown", false)), nm + ": has no land around it")
	ok(w >= 190 and h >= 190 or def.has("surf") and w >= 220 and h >= 170, nm + ": is small")      # (a beach is long)
	var found: int = (def.get("places", []) as Array).size()
	if def.get("core", []) == [0, 0, w, h] or def.has("surf"): found = (def["props"] as Array).filter(func(p): return p.has("container")).size()      # made by hand to the last tile: nothing has grown, so what can be searched counts
	ok(found >= want_places, nm + ": too little to find (%d)" % found)
	ok(not (def["exits"] as Array).is_empty(), nm + ": no way out")
	var ids := {}
	var twice := 0
	for l in ["props", "actors", "triggers"]:
		for e in def.get(l, []):
			if e.has("id"):
				if ids.has(l + String(e["id"])): twice += 1
				ids[l + String(e["id"])] = true
	ok(twice == 0, nm + ": %d ids twice" % twice)
	var msg: Array = Sites.check(def).filter(func(q): return not known.has(q))
	ok(msg.is_empty(), nm + ": check " + str(msg.slice(0, 4)))
	_png(def, nm)

func _seams() -> void:
	## Ground made in squares (scripts/world/stream.gd) is the same ground as made in one piece.
	print("ground in squares")
	var Ground = load("res://scripts/world/ground.gd")
	var d := DB.map("kreuzweg")
	var fk: Dictionary = d["floor_key"]
	var rows: Array = d["floor"]
	var type_at := func(x: int, y: int) -> String: return String(fk.get(String(rows[y])[x], ""))
	var no := func(_x: int, _y: int) -> bool: return false
	var whole: Dictionary = Ground.build(70, 70, 118, 118, MapView.FLOOR_ORDER, MapView.HARD, type_at, no, false, 12)
	var a := {}
	var b := {}
	_alphas(whole, a)
	for y in [70, 94]:
		for x in [70, 94]: _alphas(Ground.build(x, y, x + 24, y + 24, MapView.FLOOR_ORDER, MapView.HARD, type_at, no, false, 6), b)
	var off := 0
	for k in a:
		if not b.has(k) or absf(float(a[k]) - float(b[k])) > 0.004: off += 1
	ok(a.size() > 1000 and a.size() == b.size() and off == 0, "squares: %d of %d corners differ" % [off, a.size()])

func _alphas(res: Dictionary, into: Dictionary) -> void:
	for pass_n in ["base", "over"]:
		for ft in res[pass_n]:
			var vs: PackedVector2Array = res[pass_n][ft][0]
			var cs: PackedColorArray = res[pass_n][ft][2]
			for i in vs.size(): into["%s %s %d %d" % [pass_n, ft, roundi(vs[i].x), roundi(vs[i].y)]] = cs[i].a

func _ready() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var only := _arg("only", "")
	print("hand-made maps")
	for id in DB.read_json(Outland.CONF, {}):
		if String(id).begins_with("_") or (only != "" and only != id): continue
		var raw: Dictionary = DB.read_json("res://data/maps/%s.json" % id, {})
		var t0 := Time.get_ticks_msec()
		var adds: Dictionary = DB.map_adds.get(id, {})
		for k in adds:
			if adds[k] is Array: raw[k] = (raw.get(k, []) as Array) + (adds[k] as Array)
		var d := DB.map(id)
		_look(d, id, Time.get_ticks_msec() - t0, 8, Sites.check(raw))
		var same := true
		for i in (raw["floor"] as Array).size():
			for x in String(raw["floor"][i]).length():
				if String(raw["floor_key"].get(String(raw["floor"][i])[x], "")) != String(d["floor_key"].get(String(d["floor"][i])[x], "")): same = false
		ok(same, "%s: its own ground changed" % id)
		for k in raw["spawns"]: ok(int(raw["spawns"][k][0]) == int(d["spawns"][k][0]) and int(raw["spawns"][k][1]) == int(d["spawns"][k][1]), "%s: spawn %s moved" % [id, k])
		ok((d["exits"] as Array).size() >= (raw["exits"] as Array).size(), "%s: lost a way out" % id)
	print("places of the world map")
	var ids: Array = DB.locations.keys()
	ids.sort()
	var full := _arg("all", "") != ""
	var kinds := {}
	for loc_id in ids:
		if Sites.hand_map(loc_id) != "" or not Sites.can_enter(loc_id): continue
		if only != "" and only != loc_id: continue
		var gen := String(Sites.conf(loc_id).get("gen", ""))
		if not full and only == "" and int(kinds.get(gen, 0)) >= 1: continue
		var t0 := Time.get_ticks_msec()
		var d := Sites.build(loc_id)
		if d.is_empty(): continue
		kinds[gen] = int(kinds.get(gen, 0)) + 1
		_look(d, String(loc_id), Time.get_ticks_msec() - t0)
	print("open country")
	var i := 0
	for r in DB.regions:
		if only != "" and only != r: continue
		var enc := {"kind": "hostile", "title": "t", "actors": [], "danger": 2}
		var t0 := Time.get_ticks_msec()
		var d := MapGen.country(4000 + i, r, enc)
		_look(d, "wild_" + String(r), Time.get_ticks_msec() - t0)
		if i == 0: ok(JSON.stringify(d) == JSON.stringify(MapGen.country(4000 + i, r, enc)), "same seed, other land")
		i += 1
	if only == "":
		print("a small place of an older save")
		var small: Dictionary = Sites.build(String(ids.filter(func(q): return Sites.hand_map(q) == "" and Sites.can_enter(q))[0]), false)
		var prop0: Dictionary = (small["props"][0] as Dictionary).duplicate(true)
		Outland.for_saved(small)
		_look(small, "saved", 0)
		ok(int(small["props"][0]["x"]) == int(prop0["x"]) and String(small["props"][0].get("prop", "")) == String(prop0.get("prop", "")), "saved: its things moved")
	if only == "": _seams()
	print("OUTLAND %s: %d ok, %d failed" % ["OK" if bad == 0 else "FAILED", n_ok, bad])
	get_tree().quit(0 if bad == 0 else 1)
