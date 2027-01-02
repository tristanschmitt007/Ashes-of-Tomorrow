extends "res://tests/t_zoo.gd"
## Rounds people walk (scripts/world/ext/patrol.gd, data/map_adds/rounds.json, Sites._rounds), headless:  godot --headless --path . -- --test=t_rounds
## Parts (environment RD=words,town,lamp,wild; ROUNDS=kreuzweg,... for single maps):
## words  the conversations of the watch
## maps   every hand-made round: who is there, every point can be reached from the last one, they walk and keep together
## lamp   after dark: a lamp, the hour, a word for whoever they meet; off duty they sit or sleep
## wild   generated towns have a watch by day and one by night; what guards a crossing under the ground walks it
const Sites := preload("res://scripts/systems/sites.gd")

func parts() -> Array:
	var p := OS.get_environment("RD")
	return Array(p.split(",")) if p != "" else ["words", "maps", "lamp", "wild"]

func pat(): return gs.map.ext.get("patrol")
func day_(): return gs.map.ext.get("daily")
func stride(secs: float) -> void:
	## Everybody walks for this long, at once.
	for i in int(secs / 0.1):
		for a in gs.map.actors:
			if is_instance_valid(a) and a.moving and a != gs.map.player: a._process(0.1)
		pat()._process(0.1)
		if i % 5 == 0: day_()._process(0.5)
func hour_(h: float) -> void:
	G.state["time"] = int(G.state["time"]) / 1440 * 1440 + int(h * 60.0)
	if int(h * 60.0) < 0: G.state["time"] += 1440
func come(id: String, h: float) -> void:
	hour_(h)
	await gs.enter_map(id, "")
	m = gs.map
	await to_frames(3)
	gs.map.weather = "clear"
	while gs.window != null:                                  # (what a place says when one comes for the first time)
		gs.close_window()
		await to_frames(2)
func to_frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func round_(id: String) -> Dictionary:
	for p in pat().list: if String(p["def"]["id"]) == id: return p
	return {}

func words() -> void:
	await new_game("kreuzweg", {}, {}, 50)
	for d in DB.dialogues:
		if not String(d).begins_with("rd_"): continue
		var dl: Dictionary = DB.dialogues[d]
		var seen := {}
		for s in dl["start"]:
			if s.has("if"): ev(s["if"], d + " start")
			seen[s["to"]] = true
		for k in dl["nodes"]:
			var t = dl["nodes"][k].get("text", "")
			if t is Array:
				for v in t:
					if v is Dictionary and v.has("if"): ev(v["if"], "%s/%s text" % [d, k])
			for o in dl["nodes"][k]["options"]:
				if o.has("if"): ev(o["if"], "%s/%s" % [d, k])
				seen[o["to"]] = true
				ok(o["to"] == "end" or dl["nodes"].has(o["to"]), "%s/%s leads to %s" % [d, k, o["to"]])
		for k in dl["nodes"]: ok(seen.has(k), "%s/%s can be reached" % [d, k])

func maps() -> void:
	var only := OS.get_environment("ROUNDS")
	var all: Dictionary = DB.read_json("res://data/map_adds/rounds.json", {})
	await new_game("kreuzweg", {}, {}, 50)
	for id in all:
		if only != "" and not id in only.split(","): continue
		print("  ", id)
		for h in [10.0, 23.5]:
			await come(id, h)
			ok(pat() != null, "%s has rounds" % id)
			for d in all[id]["patrols"]:
				var p := round_(d["id"])
				ok(not p.is_empty(), "%s: %s is known" % [id, d["id"]])
				for w in d["who"]:
					var a = gs.map.actor_by_id(w)
					ok(a != null or bool(DB.map(id)["actors"].any(func(q): return q.get("id") == w and q.has("if"))), "%s: %s is there" % [id, w])
				if not d.has("route") or h > 12.0: continue
				var r: Array = d["route"]
				var lead = gs.map.actor_by_id(d["who"][0])
				for i in r.size():
					var at := Vector2i(int(r[i][0]), int(r[i][1]))
					var nx := Vector2i(int(r[(i + 1) % r.size()][0]), int(r[(i + 1) % r.size()][1]))
					ok(not gs.map.is_blocked(at), "%s %s: %s is free (%s would be; %s)" % [id, d["id"], at, gs.map.free_hex_near(at), gs.map.prop_tile.get(at, {}).get("def", {}).get("prop", "") if gs.map.prop_tile.get(at) is Dictionary else ""])
					var path: Array = gs.map.find_path(at, nx, lead, 1)
					ok(not path.is_empty() or gs.map.hex_dist(at, nx) <= 1, "%s %s: from %s to %s" % [id, d["id"], at, nx])
					ok(path.size() <= gs.map.hex_dist(at, nx) * 2 + 14, "%s %s: no long way round from %s to %s (%d for %d)" % [id, d["id"], at, nx, path.size(), gs.map.hex_dist(at, nx)])
			for p in pat().list:
				if not p["def"].has("route") or not p["def"].get("shift", false): continue
				var on: Array = pat()._gather(p)
				if on.is_empty(): continue
				stand(gs.map.free_hex_near(on[0].hex + Vector2i(18, 4)))
				p["fresh"] = false
				var from: Vector2i = on[0].hex
				var far := 0
				var apart := 0
				for k in 12:
					stride(4.0)
					far = maxi(far, gs.map.hex_dist(from, on[0].hex))
					if k > 3: for a in on: apart = maxi(apart, gs.map.hex_dist(a.hex, on[0].hex))
				if far < 12: print("    way out: ", gs.map.find_path(on[0].hex, Vector2i(int(p["def"]["route"][0][0]), int(p["def"]["route"][0][1])), on[0], 1).size(), " blocked round it: ", MapView.neighbors(on[0].hex).map(func(q): return [q, gs.map.is_blocked(q), gs.map.occ.has(q)]), " rest ", on[0].rest, " ", on[0].c.get("asleep"), " ", on[0].get_meta("post"))
				ok(far >= 12, "%s %s at %s: they walk (%d hexes; %s on the way to %s, waiting %s, %s)" % [id, p["def"]["id"], h, far, on[0].hex, p["i"], p["wait"], on.map(func(q): return q.hex)])
				ok(apart <= 12, "%s %s: they keep together (%d)" % [id, p["def"]["id"], apart])
		await to_frames(1)

func lamp() -> void:
	await new_game("kreuzweg", {}, {}, 50)
	await come("kreuzweg", 22.95)
	var p := round_("kw_night")
	var k = gs.map.actor_by_id("kw_krug")
	ok(k.has_meta("round") and k.rest == "", "Krug is on his round at eleven")
	ok(not gs.map.actor_by_id("kw_round1").has_meta("round"), "the day watch is not")
	stand(gs.map.free_hex_near(k.hex + Vector2i(14, 2)))
	stride(1.0)
	ok(p.has("lamp") and p["lamp"]["who"] == k and k._lamp != null, "he carries a lamp")
	ok(p.has("lamp") and p["lamp"]["cone"].energy > 0.8, "  and it burns (%s)" % (p["lamp"]["cone"].energy if p.has("lamp") else 0))
	k.bark_t = 0.0
	hour_(23.02)
	stride(0.6)
	ok(k.bark_t > 0.0, "the clock strikes and he says so")
	k.bark_t = 0.0
	stand(gs.map.free_hex_near(k.hex + Vector2i(3, 0)))
	p["met"] = -9999.0
	stride(0.5)
	ok(k.bark_t > 0.0 and not k.moving, "he stops for the one he meets (%s away, in sight %s, night %s, met %s)" % [m.hex_dist(k.hex, m.player.hex), m.los(k.hex, m.player.hex), G.night(), p["met"]])
	ok(float(p["met"]) > 0.0, "  once")
	hour_(7.2)
	G.pass_time(1)
	day_()._clock = -1.0
	await come("kreuzweg", 7.2)
	p = round_("kw_night")
	k = gs.map.actor_by_id("kw_krug")
	stride(2.0)
	ok(k.rest == "lie", "in the morning he sleeps (%s at %s)" % [k.rest, k.hex])
	ok(not p.has("lamp"), "  and the lamp is out")
	var a = gs.map.actor_by_id("kw_round1")
	ok(a.has_meta("round"), "the barrier watch walks by day")
	await come("kreuzweg", 23.6)
	stride(1.0)
	ok(gs.map.actor_by_id("kw_round1").rest == "lie", "and sleeps by the fire at night (%s)" % gs.map.actor_by_id("kw_round1").rest)
	await come("drijfmarkt", 23.2)
	var w = gs.map.actor_by_id("dm_watch2")
	stand(gs.map.free_hex_near(w.hex + Vector2i(12, 0)))
	stride(2.0)
	ok(round_("dm_late2").has("lamp"), "who already walked a round by themselves carries a lamp as well")
	var at: Vector2i = w.hex
	stride(12.0)
	ok(w.hex != at, "  and still walks it (%s to %s)" % [at, w.hex])

func wild() -> void:
	await new_game("kreuzweg", {}, {}, 50)
	var n := {"town": 0, "village": 0}
	var under := 0
	for id in DB.locations:
		var L: Dictionary = DB.locations[id]
		var kind := String(L.get("type", ""))
		if not kind in ["town", "settlement"] or Sites.hand_map(id) != "": continue
		var k := "town" if kind == "town" else "village"
		if n[k] >= 2: continue
		var mid := Sites.prepare(id)
		var def: Dictionary = G.state["maps"].get(mid, {}).get("def", {})
		if def.is_empty(): continue
		ok(def.has("patrols"), "%s (%s) has a watch" % [id, kind])
		if not def.has("patrols"): continue
		n[k] += 1
		for h in [11.0, 23.0]:
			await come(mid, h)
			if pat() == null: ok(false, "%s has no rounds" % id); continue
			var some := false
			for p in pat().list:
				var on: Array = pat()._gather(p)
				if on.is_empty(): continue
				some = true
				stand(gs.map.free_hex_near(on[0].hex + Vector2i(9, 3)))
				p["fresh"] = false
				var from: Vector2i = on[0].hex
				var far := 0
				for q in 10:
					stride(4.0)
					far = maxi(far, gs.map.hex_dist(from, on[0].hex))
				ok(far >= 8, "%s %s at %s: they walk (%d hexes)" % [id, p["def"]["id"], h, far])
				ok(h < 12.0 or p.has("lamp"), "%s: with a lamp at night" % id)
			ok(some or (h < 12.0 and k == "village"), "%s (%s): somebody walks at %s" % [id, k, h])
	ok(n["town"] >= 1 and n["village"] >= 1, "generated places looked at: %s" % n)

func _ready() -> void:
	await get_tree().process_frame
	for p in parts():
		print("-- ", p)
		await call(p)
	print("ROUNDS %s: %d checks, %d failed" % ["OK" if fails == 0 else "FAILED", checks, fails])
	get_tree().quit(0 if fails == 0 else 1)
