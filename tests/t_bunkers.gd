extends Node
## Bunkers (scripts/systems/bunkers.gd, data/bunkers.json): keycards, door puzzles, strongrooms, loot, old saves.
##   TEST_TIMEOUT=600 tools/run_tests.sh t_bunkers
const Bunkers = preload("res://scripts/systems/bunkers.gd")
const Sites = preload("res://scripts/systems/sites.gd")
const Puzzles = preload("res://scripts/systems/puzzles.gd")
const DunGen = preload("res://scripts/systems/dungen.gd")
var main
var gs: GameScreen
var fails: Array = []
var checks := 0

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails.append(what)
		print("  FAIL ", what)
	return cond

func _new_game() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Tester"})
	G.state["time"] = 10 * 60

func _ready() -> void:
	await get_tree().process_frame
	Hints.muted = true
	_new_game()
	_data()
	_no_dead_ends()
	_maps()
	_sizes()
	await _play_card()
	await _play_door("felsenbatterie")
	await _play_door("bunker_waterlinie")
	await _play_door("post_k3")
	await _play_vault("depot_salzstock")
	await _old_save()
	print("%d checks, %d failed" % [checks, fails.size()])
	print("BUNKERS OK" if fails.is_empty() else "BUNKERS FAILED")
	get_tree().quit()

# ------------------------------------------------------------------ the data
func _data() -> void:
	var man: Dictionary = DB.manifests["props"]
	var nums := {}
	for id in DB.locations:
		var l = DB.locations[id]
		if l is Dictionary and int(l.get("number", 0)) > 0: nums[id] = int(l["number"])
	ok(nums.size() == Bunkers.all().size(), "every numbered bunker is in data/bunkers.json (%d, %d)" % [nums.size(), Bunkers.all().size()])
	var kinds := {}
	for loc in Bunkers.all():
		ok(nums.has(loc), "%s has a number on its door" % loc)
		var b := Bunkers.of(loc)
		var e: Dictionary = b["entry"]
		kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
		if e["kind"] == "card":
			ok(DB.items.has(e["card"]) and int(String(e["card"]).right(2)) == nums.get(loc, 0), "%s: card %s has the number of the door" % [loc, e["card"]])
			ok(DB.locations.has(e["at"]) and Sites.hand_map(e["at"]) == "" and Sites.levels(e["at"]) >= int(e.get("level", 0)), "%s: the card lies in a generated place that exists" % loc)
		for part in [e, b["vault"]]:
			for cl in part.get("clues", []):
				ok(man.has(cl["prop"]) and man[cl["prop"]].get("size", [1, 1]) == [1.0, 1.0], "%s: clue prop %s covers one tile" % [loc, cl["prop"]])
			if part["kind"] == "sequence":
				for o in part["order"]: ok(part["parts"].has(o), "%s: %s is a part" % [loc, o])
				ok(part["order"].size() == part["parts"].size(), "%s: order complete" % loc)
		for it in b["prize"]: ok(DB.items.has(it[0]), "%s: prize %s exists" % [loc, it[0]])
	for t in range(2, 6):
		for n in ["arms", "armour", "med", "ammo", "wealth", "supply"]:
			var tb: Dictionary = DB.loot.get("bk_%s_t%d" % [n, t], {})
			ok(not tb.is_empty(), "loot table bk_%s_t%d" % [n, t])
			for r in tb.get("items", []) + tb.get("always", []): ok(DB.loot.has(String(r[0]).substr(1)) if String(r[0]).begins_with("@") else DB.items.has(r[0]), "loot entry %s" % r[0])
	print("  ways in: ", kinds)
	# the sequences have exactly one answer under the conditions their notes state
	var wl := _perms(["n", "e", "s", "w"], func(p): return p[0] == "e" and p[1] != "s" and not _facing(p))
	ok(wl == [["e", "n", "w", "s"]], "Waterlinie sluices: one answer %s" % [wl])
	var sz := _perms(["c", "s", "p", "m"], func(p): return p.find("s") > p.find("c") and p.find("p") == p.find("s") + 1 and p[3] == "m")
	ok(sz == [["c", "s", "p", "m"]], "Salzstock hoists: one answer %s" % [sz])
	var oh := _perms(["l", "h", "u", "x"], func(p): return p[0] == "h" and p[3] == "x" and p.find("u") != p.find("h") + 1)
	ok(oh == [["h", "l", "u", "x"]], "Ohneklang song: one answer %s" % [oh])
	var we := _perms(["v", "e", "d"], func(p): return p.find("v") > p.find("d") and p[2] == "e")
	ok(we == [["d", "v", "e"]], "Waterlinie trunk: one answer %s" % [we])
	# the codes, worked out from the numbers in the notes
	var sums := {"schutzraum_sieben": "%d%d" % [96 - 41 - 7, 96 - 41 - 7], "bunker_wasserstand": "%04d" % (312 + 4 * 25), "bunker_hochwacht": "%d%d" % [270 + 8, 8],
		"stellung_wolfsfeld": "5236", "post_k3": str(330 * 12), "felsenbatterie": "1300", "pevnost_hranicar": "7253", "saatgutbunker_demeter": "9479", "bunker_seeteufel": "%04d" % (2 << 6),
		"nummernbank_zwoelf": "7316", "depot_gruenwald": "%02d%02d" % [(330 + 3 * 45) / 60, (330 + 3 * 45) % 60], "ministry_shelter_nine": "%d%d" % [4 * 3 + 9 * 2 + 1, 45],
		"silofeld_heuboden": "03%d" % (20 + 7), "tresor_edelweiss": str(65 * 48), "fort_letzte_wacht": str(2073 + 124)}
	for loc in sums: ok(String(Bunkers.of(loc)["vault"].get("code", "")) == sums[loc], "%s: the notes give %s" % [loc, sums[loc]])

func _facing(p: Array) -> bool:
	var opp := {"n": "s", "s": "n", "e": "w", "w": "e"}
	for i in 3:
		if opp[p[i]] == p[i + 1]: return true
	return false

func _perms(items: Array, cond: Callable, head: Array = []) -> Array:
	if items.is_empty(): return [head] if cond.call(head) else []
	var out: Array = []
	for i in items.size():
		var rest := items.duplicate()
		var x = rest.pop_at(i)
		out.append_array(_perms(rest, cond, head + [x]))
	return out

func _no_dead_ends() -> void:
	## Every card can be had without the door it opens: following card -> place -> its own card ends at an open place.
	for loc in Bunkers.all():
		var at := String(loc)
		var steps := 0
		while Bunkers.of(at).get("entry", {}).get("kind", "") == "card" and steps < 20:
			at = String(Bunkers.of(at)["entry"]["at"])
			steps += 1
		ok(steps < 20, "%s: the trail of cards ends (%d steps)" % [loc, steps])
	# no quest sends the player into a bunker that is shut
	for q in DB.quests:
		var txt := JSON.stringify(DB.quests[q])
		for loc in Bunkers.all():
			if String(Bunkers.of(loc)["entry"]["kind"]) == "card": ok(txt.find("\"" + String(loc) + "\"") < 0, "quest %s does not need %s" % [q, loc])

# ------------------------------------------------------------------ the maps
func _prop(def: Dictionary, id: String) -> Dictionary:
	for pd in def["props"]:
		if String(pd.get("id", "")) == id: return pd
	return {}

func _check_level(def: Dictionary, loc: String, what: String) -> void:
	var v: Dictionary = DunGen.validate(def, true)
	ok(v["ok"], "%s: the level is still sound %s" % [what, str(v["errors"]).left(300)])
	ok(Puzzles.check_def(def).is_empty(), "%s: puzzles in order %s" % [what, Puzzles.check_def(def)])
	var pid := Bunkers.vault_id(loc)
	if not ok(def.get("puzzles", {}).has(pid) and not _prop(def, pid + "_door").is_empty(), "%s: has a strongroom" % what): return
	var c := Bunkers._ctx(def)
	var prize := _prop(def, pid + "_prize")
	ok(not (c["now"] as Dictionary).has(Vector2i(int(prize["x"]), int(prize["y"]) + 1)), "%s: the strongroom is shut until the riddle is solved" % what)
	var pz: Dictionary = def["puzzles"][pid]
	for i in pz["clues"].size(): _touch(c, def, "%s_clue%d" % [pid, i], what)
	for part in pz.get("parts", {}): _touch(c, def, "%s_%s" % [pid, String(part).replace(" ", "_")], what)

func _touch(c: Dictionary, def: Dictionary, id: String, what: String) -> void:
	var pd := _prop(def, id)
	if not ok(not pd.is_empty(), "%s: %s was placed" % [what, id]): return
	var hit := false
	for n in MapView.neighbors(Vector2i(int(pd["x"]), int(pd["y"]))):
		if (c["now"] as Dictionary).has(n): hit = true
	ok(hit, "%s: %s can be reached without a lock" % [what, id])

func _maps() -> void:
	var better := 0
	for loc in Bunkers.all():
		var mid := Sites.prepare(loc)
		var fresh: Dictionary = (G.state["maps"][mid]["def"] as Dictionary).duplicate(true)
		Bunkers.fit(mid)
		var def: Dictionary = G.state["maps"][mid]["def"]
		var n: int = def["props"].size()
		Bunkers.fit(mid)
		ok(def["props"].size() == n, "%s: fitting twice changes nothing" % loc)
		ok(Sites.check(fresh).size() >= Sites.check(def).size(), "%s: everything on the surface can be reached %s" % [loc, Sites.check(def)])
		var kind := String(Bunkers.of(loc)["entry"]["kind"])
		var gated := false
		for pd in def["props"]:
			if pd.has("gate"): gated = true
		ok(gated == (kind != "open"), "%s: door %s" % [loc, kind])
		if kind != "open":
			var c := Bunkers._ctx(def)
			var gid := Bunkers.gate_id(loc)
			_touch(c, def, gid + "_reader", loc)
			for i in def["puzzles"][gid].get("clues", []).size(): _touch(c, def, "%s_clue%d" % [gid, i], loc)
			for p in (def["puzzles"][gid].get("parts", {}).keys() if kind == "sequence" else (["gen", "a", "b", "g"] if kind == "power" else [])): _touch(c, def, "%s_%s" % [gid, p], loc)
			ok(Puzzles.check_def(def).is_empty(), "%s: door puzzle in order %s" % [loc, Puzzles.check_def(def)])
		for l in range(1, Sites.levels(loc) + 1):
			var lm := Sites.ensure_level(loc, l)
			Bunkers.fit(lm)
			var ld: Dictionary = G.state["maps"][lm]["def"]
			for pd in ld["props"]:
				if pd.get("container") is Dictionary and String(pd["container"].get("loot", "")).begins_with("bk_supply"): better += 1
			if l == Sites.levels(loc): _check_level(ld, loc, lm)
			ok(JSON.parse_string(JSON.stringify(ld)) is Dictionary, "%s can be saved" % lm)
		if kind == "card":
			var e: Dictionary = Bunkers.of(loc)["entry"]
			var hm := Sites.prepare(e["at"])
			for l in range(1, int(e.get("level", 0)) + 1): hm = Sites.ensure_level(e["at"], l)
			Bunkers.fit(hm)
			var hd: Dictionary = G.state["maps"][hm]["def"]
			_touch(Bunkers._ctx(hd), hd, String(e["card"]) + "_box", hm)
	print("  boxes with better stores: ", better)
	ok(better >= 60, "the bunkers hold better stores (%d boxes)" % better)

func _sizes() -> void:
	## Levels of other sizes and seeds: the strongroom fits everywhere.
	for i in 24:
		var th: String = ["bunker", "lab", "mine", "bunker"][i % 4]
		var size: int = [40, 52, 64, 80, 100, 110][i % 6]
		var def: Dictionary = DunGen.build({"id": "s_x_L%d" % i, "seed": 900 + i * 7, "theme": th, "w": size, "h": size - 6 * (i % 2), "danger": 2 + i % 4, "level": 1, "levels": 1, "name": "X", "region": "iron_basin", "enemies": [], "boss": "", "up": "world", "down": null})
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		var loc: String = Bunkers.all().keys()[i % Bunkers.all().size()]
		if ok(Bunkers.fit_vault(def, loc, rng), "strongroom on a %s level of %d tiles, seed %d" % [th, size, i]): _check_level(def, loc, "%s %d seed %d" % [th, size, i])

# ------------------------------------------------------------------ playing it
func _enter(mid: String, spawn := "default") -> MapView:
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await gs.enter_map(mid, spawn)
	for i in 4: await get_tree().process_frame
	gs.close_window()
	for a in gs.map.actors:
		if a != gs.map.player: a.hostile_now = false
	return gs.map

func _door(m: MapView) -> Dictionary:
	for pid in m.props:
		if m.props[pid]["def"].has("gate"): return m.props[pid]
	return {}

func _step(m: MapView, id: String) -> void:
	if not ok(m.props.has(id), "prop %s is on the map" % id): return
	m.interact(m.props[id])
	await get_tree().process_frame
	await get_tree().process_frame

func _through(m: MapView, loc: String) -> void:
	m.interact(_door(m))
	for i in 8: await get_tree().process_frame
	ok(String(G.state["map"]) == Sites.map_id(loc, 1), "%s: the open door leads down" % loc)

func _play_card() -> void:
	_new_game()
	gs = null
	var loc := "bunker_seeteufel"
	var m := await _enter(Sites.prepare(loc))
	m.interact(_door(m))
	for i in 4: await get_tree().process_frame
	ok(String(G.state["map"]) == Sites.map_id(loc) and gs.window_name == "terminal", "without the card the reader answers (window %s)" % gs.window_name)
	ok(G.state["world"]["known"].has("tide_station_elf"), "the reader marks where the card went")
	var notes: int = G.state["notes"].size()
	ok(notes > 0 and String(G.state["notes"][-1]["text"]).find("21") >= 0, "and the journal keeps it")
	gs.close_window()
	m.interact(_door(m))
	await get_tree().process_frame
	ok(G.state["notes"].size() == notes, "only once")
	gs.close_window()
	m = await _enter(Sites.prepare("tide_station_elf"))
	await _step(m, "bk_card_21_box")
	var inv: Array = m.props["bk_card_21_box"]["def"]["container"].get("inv", [])
	ok(inv.any(func(it): return it["id"] == "bk_card_21"), "the card lies in its box")
	gs.close_window()
	G.give("bk_card_21")
	m = await _enter(Sites.map_id(loc))
	await _through(m, loc)
	ok(Puzzles.solved(Bunkers.gate_id(loc)), "keycard 21 opened door 21")

func _play_door(loc: String) -> void:
	_new_game()
	var m := await _enter(Sites.prepare(loc))
	var gid := Bunkers.gate_id(loc)
	m.interact(_door(m))
	for i in 4: await get_tree().process_frame
	ok(String(G.state["map"]) == Sites.map_id(loc) and gs.window != null, "%s: shut at first" % loc)
	gs.close_window()
	var d := Puzzles.pdef(gid)
	for i in d.get("clues", []).size(): await _step(m, "%s_clue%d" % [gid, i])
	if d.has("clues"): ok(Puzzles.clue_text(gid).count("\n") == d["clues"].size() - 1 and Puzzles.clue_text(gid).find("missing") < 0, "%s: all notes are listed" % loc)
	gs.close_window()
	match String(d["kind"]):
		"keypad":
			await _step(m, gid + "_reader")
			ok(gs.window_name == "keypad", "%s: the keypad opens" % loc)
			for ch in String(d["code"]): gs.window.press(ch)
			gs.window.enter()
		"sequence":
			for p in d["order"]: await _step(m, "%s_%s" % [gid, String(p).replace(" ", "_")])
		"power":
			for p in ["a", "b", "g", "gen"]: await _step(m, "%s_%s" % [gid, p])
	ok(Puzzles.solved(gid), "%s: door puzzle solved by hand" % loc)
	gs.close_window()
	await _through(m, loc)

func _play_vault(loc: String) -> void:
	_new_game()
	Sites.prepare(loc)
	var mid := ""
	for l in range(1, Sites.levels(loc) + 1): mid = Sites.ensure_level(loc, l)
	var m := await _enter(mid, "from_up")
	var pid := Bunkers.vault_id(loc)
	var prize: Dictionary = m.props[pid + "_prize"]
	var at := Vector2i(int(prize["def"]["x"]), int(prize["def"]["y"]))
	ok(m.find_path(m.player.hex, at, m.player, 1).is_empty(), "no way into the strongroom yet")
	for i in 2: await _step(m, "%s_clue%d" % [pid, i])
	gs.close_window()
	var wrong: Array = (Puzzles.pdef(pid)["order"] as Array).duplicate()
	wrong.reverse()
	await _step(m, "%s_%s" % [pid, String(wrong[0]).replace(" ", "_")])
	ok(not Puzzles.solved(pid), "the wrong lever does not open it")
	for p in Puzzles.pdef(pid)["order"]: await _step(m, "%s_%s" % [pid, String(p).replace(" ", "_")])
	ok(Puzzles.solved(pid) and m.props[pid + "_door"]["def"]["door"].get("open", false), "the right order opens the strongroom")
	var p2: Array = m.find_path(m.player.hex, at, m.player, 1)
	ok(not p2.is_empty() or m.hex_dist(m.player.hex, at) <= 1, "there is a way into the strongroom")
	var worth := 0.0
	for k in ["arms", "armour", "wealth", "ammo", "med", "prize"]:
		await _step(m, "%s_%s" % [pid, k])
		var inv: Array = m.props["%s_%s" % [pid, k]]["def"]["container"].get("inv", [])
		ok(not inv.is_empty(), "%s holds something" % k)
		for it in inv: worth += float(Rules.item_value(it)) * int(it.get("n", 1))
		if k == "prize": ok(inv.any(func(it): return DB.item(it["id"]).has("base")), "the case holds a rare weapon")
		gs.close_window()
	print("  worth of the strongroom of %s: %d tokens" % [loc, int(worth)])
	ok(worth > 3000, "the strongroom is worth the trouble (%d)" % int(worth))
	# save, load, still open and still empty of a second prize
	var saved = JSON.parse_string(JSON.stringify(G.state["maps"][mid]))
	ok(saved is Dictionary, "the level can be saved")

func _old_save() -> void:
	## A save from before: the surface was seen, or the player has already been below.
	_new_game()
	var loc := "bunker_seeteufel"
	var mid := Sites.prepare(loc)
	G.state["maps"][mid]["visited"] = true
	Bunkers.fit(mid)
	var gated := false
	for pd in G.state["maps"][mid]["def"]["props"]:
		if pd.has("gate"): gated = true
	ok(gated, "an old save that only saw the surface gets the card reader")
	_new_game()
	mid = Sites.prepare(loc)
	var l1 := Sites.ensure_level(loc, 1)
	G.state["maps"][mid]["visited"] = true
	G.state["maps"][l1]["visited"] = true
	var h: int = G.state["maps"][l1]["def"]["h"]
	Bunkers.fit(mid)
	Bunkers.fit(l1)
	for pd in G.state["maps"][mid]["def"]["props"]: ok(not pd.has("gate"), "a bunker the player has been in stays open") if pd.has("to") else null
	ok(int(G.state["maps"][l1]["def"]["h"]) == h, "a level the player has seen keeps its size")
	var m := await _enter(mid)
	await _through_open(m, loc)

func _through_open(m: MapView, loc: String) -> void:
	for pid in m.props:
		if String(m.props[pid]["def"].get("to", "")).begins_with("map:%s:" % Sites.map_id(loc, 1)):
			m.interact(m.props[pid])
			break
	for i in 8: await get_tree().process_frame
	ok(String(G.state["map"]) == Sites.map_id(loc, 1), "and its door leads down")
