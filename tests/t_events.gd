extends Node
## Dungeon events, traps and rewards, and the amusement park Lunapark Seebad (agent A20).
##   timeout 400 ~/tools/godot --headless --path . -- --test=t_events 2>&1 | grep -v -E "ALSA|alsa|dummy"
## 1. data: traps, tiers, themes, reward tables and the named rewards refer only to things that exist
## 2. decorate() on a small fixture level (no dungeon generator needed): many seeds, themes and tiers; nothing cut off
## 3. run time on a real MapView: noticing, disarming and springing traps, state survives leaving the map
## 4. the events: ambush, alarm and its relay, the follower, the survivor, the rival crew, the locked cache
## 5. rewards: perk weapons, named rewards only once
## 6. the park: map, residents, dialogues walked, the quest played along its three ways out
## Prints EVENTS OK only when every check passed.
const DunEvents = preload("res://scripts/systems/dungeon_events.gd")
const THEMES := ["bunker", "cave", "mine", "sewer", "metro", "lab", "factory", "crypt"]
const KINDS := ["cache", "ambush", "alarm", "collapse", "survivor", "rivals", "stalker"]
const ERR := "__DE_ERR__"
var main
var gs: GameScreen
var m: MapView
var ext
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)
	return cond

func n_of(id: String) -> int: return G.count_item(G.player, id)

# ---------------------------------------------------------------- the fixture: eight rooms, one-tile corridors, doors
const ROOMS := [[2, 2, 6, 6, "entry"], [12, 2, 8, 7, "hall"], [24, 2, 8, 7, "store"], [24, 14, 9, 8, "exit"], [12, 14, 8, 7, "store"],
	[2, 13, 7, 7, "quarters"], [34, 2, 5, 6, "store"], [2, 23, 7, 5, "store"]]
# corridor tiles [x0, y0, x1, y1] and the door on the first tile
const WAYS := [[8, 4, 11, 4], [20, 5, 23, 5], [28, 9, 28, 13], [23, 17, 20, 17], [4, 8, 4, 12], [32, 4, 33, 4], [9, 16, 11, 16], [5, 20, 5, 22]]

func fixture(id: String) -> Dictionary:
	var w := 42
	var h := 30
	var fl: Array = []
	for y in h:
		var row: Array = []
		row.resize(w)
		row.fill(" ")
		fl.append(row)
	var rooms: Array = []
	for r in ROOMS:
		for y in range(r[1], r[1] + r[3]):
			for x in range(r[0], r[0] + r[2]): fl[y][x] = "j"
		rooms.append({"x": r[0], "y": r[1], "w": r[2], "h": r[3], "kind": r[4], "name": String(r[4]).capitalize(), "lit": true})
	var props: Array = []
	var doors: Array = []
	var n := 0
	for c in WAYS:
		var x := int(c[0])
		var y := int(c[1])
		while true:
			fl[y][x] = "j"
			if x == int(c[2]) and y == int(c[3]): break
			x += signi(int(c[2]) - x)
			y += signi(int(c[3]) - y)
		n += 1
		props.append({"id": "fx_door%d" % n, "x": c[0], "y": c[1], "name": "Door", "door": {"type": "metal", "open": false}})
		doors.append([c[0], c[1]])
	var rows: Array = []
	var wrows: Array = []
	for y in h:
		var s := ""
		var ws := ""
		for x in w:
			s += fl[y][x]
			var wall := false
			if fl[y][x] == " ":
				for dy in [-1, 0, 1]:
					for dx in [-1, 0, 1]:
						var xx: int = x + dx
						var yy: int = y + dy
						if xx >= 0 and yy >= 0 and xx < w and yy < h and fl[yy][xx] != " ": wall = true
			ws += "K" if wall else "."
		rows.append(s)
		wrows.append(ws)
	props.append({"id": "fx_lamp", "prop": "lamp_floor", "x": 2, "y": 2, "light": {"color": "#ffd9a0", "r": 9, "e": 1.0}})
	return {"id": id, "name": "Fixture", "w": w, "h": h, "outdoor": false, "cutaway": "all", "ambient": [0.5, 0.5, 0.55], "danger": 2,
		"floor_key": {"j": "concrete"}, "floor": rows, "wall_key": {"K": "bunker"}, "walls": wrows, "zones": [], "props": props, "actors": [],
		"exits": [], "spawns": {"default": [4, 4], "from_up": [4, 4], "from_down": [30, 19]}, "triggers": [],
		"gen": {"rooms": rooms, "main_path": [0, 1, 2, 3], "dead_ends": [6, 7], "doors": doors, "entry": 0, "exit": 3, "secret": [], "keep": [],
			"theme": "bunker", "danger": 2, "level": 1}}

func decorated(id: String, seed_n: int, theme: String, tier: int, extra := {}) -> Dictionary:
	var def := fixture(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var spec := {"id": id, "seed": seed_n, "theme": theme, "danger": tier, "enemies": ["giant_rat"], "boss": ""}
	spec.merge(extra, true)
	def["gen"]["theme"] = theme
	def["danger"] = tier
	DunEvents.decorate(def, rng, spec)
	return def

func event_of(def: Dictionary, kind: String) -> String:
	for eid in def.get("de", {}).get("events", {}):
		if def["de"]["events"][eid]["kind"] == kind: return eid
	return ""

func trap_ids(def: Dictionary, kind := "") -> Array:
	var out: Array = []
	for pd in def["props"]:
		if pd.has("trap") and (kind == "" or pd["trap"]["kind"] == kind): out.append(pd["id"])
	return out

# ---------------------------------------------------------------- game setup
func new_game(attrs := {}, skills := {}) -> void:
	if gs != null and gs.map != null:
		gs.close_window()
		gs.map.queue_free()
		gs.map = null
		await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	for a in attrs: G.player["attrs"][a] = attrs[a]
	for s in skills: G.player["skill_pts"][s] = int(skills[s])
	G.player["hp"] = Rules.max_hp(G.player)
	G.state["time"] = 10 * 60
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs

func enter(def_or_id, spawn := "default") -> void:
	var id: String = def_or_id["id"] if def_or_id is Dictionary else String(def_or_id)
	if def_or_id is Dictionary: G.state["maps"][id] = {"def": def_or_id}
	await gs.enter_map(id, spawn)
	gs.close_window()
	m = gs.map
	ext = m.ext.get("events")

func stand(t: Vector2i) -> void:
	m.player.teleport(t)

func beside(t: Vector2i) -> Vector2i:
	for n in DunEvents.nb(t):
		if not m.is_blocked(n) and m.actor_at(n) == null and not ext.by_tile.has(n): return n
	return t

func quiet() -> void:
	## ends a fight the test started and clears the field of whatever it spawned
	if m.in_combat: m.combat.stop()
	for a in m.actors.duplicate():
		if a != m.player and a.hostile_now and not a.dead:
			if m.occ.get(a.hex) == a: m.occ.erase(a.hex)
			m.actors.erase(a)
			a.queue_free()
	gs.close_window()

func ev(expr, where: String):
	var r = G.eval(expr, ERR)
	ok(not (r is String and r == ERR), "script error in %s: %s" % [where, str(expr)])
	return r

func parses(src: String) -> bool:
	var e := Expression.new()
	return e.parse(src) == OK

# ================================================================ the run
func _ready() -> void:
	await get_tree().process_frame
	await new_game()
	_data()
	_decorate()
	await _traps()
	await _events()
	_rewards()
	_lint()
	await _park()
	print("checks: %d, failed: %d" % [checks, fails])
	if fails == 0: print("EVENTS OK")
	get_tree().quit(0 if fails == 0 else 1)

# ---------------------------------------------------------------- 1. data
func _data() -> void:
	var D: Dictionary = DunEvents.data()
	ok(not D.is_empty(), "data/dungeon_events.json loads")
	var man: Dictionary = DB.manifests["props"]
	for k in ["tripwire", "mine", "gas", "shock", "snare", "ceiling", "alarm"]:
		if not ok(D["traps"].has(k), "trap kind " + k): continue
		var td: Dictionary = D["traps"][k]
		for key in ["name", "desc", "found", "spring", "disarmed", "notice", "disarm", "skills", "dmg", "parts"]: ok(td.has(key), "trap %s has %s" % [k, key])
		for s in td.get("skills", []): ok(DB.skills.has(s), "trap %s: skill %s" % [k, s])
		for p in td.get("parts", []): ok(DB.items.has(p[0]), "trap %s: part %s" % [k, p[0]])
		for sk in ["status", "status2"]:
			if td.has(sk): ok(DB.statuses.has(td[sk]), "trap %s: status %s" % [k, td[sk]])
	for t in 5:
		var tier := str(t + 1)
		if not ok(D["tiers"].has(tier), "tier " + tier): continue
		ok(DB.loot.has("de_cache_t" + tier), "loot table de_cache_t" + tier)
		for id in D["rare_pool"].get(tier, []):
			ok(DB.items.has(id) and ["weapon", "armor"].has(DB.item(id).get("type", "")), "rare pool %s: %s is a weapon or armour" % [tier, id])
		ok(D["rare_pool"].get(tier, []).size() >= 6, "rare pool of tier %s has a choice" % tier)
	for th in THEMES:
		if not ok(D["themes"].has(th), "theme " + th): continue
		var T: Dictionary = D["themes"][th]
		ok(DB.loot.has("de_theme_" + th), "loot table de_theme_" + th)
		ok(DB.actors.has(T.get("stalker", "")), "theme %s: follower %s" % [th, T.get("stalker", "")])
		for s in T.get("survivor", []): ok(DB.actors.has(s), "theme %s: survivor %s" % [th, s])
		for s in T.get("enemies", []): ok(DB.actors.has(s), "theme %s: enemy %s" % [th, s])
		for s in T.get("cache", []) + T.get("rubble", []): ok(man.has(s), "theme %s: prop %s" % [th, s])
		for e in T.get("traps", []): ok(D["traps"].has(e[0]), "theme %s: trap %s" % [th, e[0]])
	for t in ["de_survivor_gift", "de_survivor_pack", "de_rivals_pack", "de_rivals_stock", "de_stalker_drop", "de_rubble"]: ok(DB.loot.has(t), "loot table " + t)
	for a in ["de_rival_boss", "de_rival", "de_stalker", "de_stalker_unit"]: ok(DB.actors.has(a), "actor " + a)
	for d in ["de_survivor", "de_rivals", "de_follow"]: ok(DB.dialogues.has(d), "dialogue " + d)
	for i in ["de_cache_key", "de_scav_map"]: ok(DB.items.has(i), "item " + i)
	# every loot table of mine only names items and tables that exist, and rolls
	for tid in DB.loot:
		if not (String(tid).begins_with("de_") or String(tid).begins_with("luna_")): continue
		for e in DB.loot[tid].get("items", []):
			var id := String(e[0])
			if id == "": continue
			ok(DB.loot.has(id.substr(1)) if id.begins_with("@") else DB.items.has(id), "loot %s: %s exists" % [tid, id])
		for e in DB.loot[tid].get("always", []): ok(DB.items.has(e[0]), "loot %s: %s exists" % [tid, e[0]])
		G.roll_loot(tid)
	# the named rewards
	var uq: Dictionary = D["uniques"]
	ok(uq.size() >= 20, "about twenty named rewards (%d)" % uq.size())
	var names := {}
	for id in uq:
		if not ok(DB.items.has(id), "named reward %s exists" % id): continue
		var it: Dictionary = DB.item(id)
		ok(it.get("fixed", false) and it.get("rarity", "") == "unique", "%s is fixed and unique" % id)
		ok(["weapon", "armor"].has(it.get("type", "")), "%s is a weapon or armour" % id)
		ok(String(it.get("desc", "")).length() > 40, "%s has a description" % id)
		ok(not names.has(it["name"]), "name '%s' is used once" % it["name"])
		names[it["name"]] = true
		ok(int(uq[id].get("tier", 0)) >= 1 and int(uq[id].get("tier", 0)) <= 5, "%s has a tier" % id)
		for th in uq[id].get("themes", []): ok(THEMES.has(th), "%s: theme %s" % [id, th])
		var inst: Dictionary = G.make_item(id, 1)
		ok((inst.get("affixes", []) as Array).is_empty(), "%s never rolls perks" % id)
	for th in THEMES:
		var n := 0
		for id in uq:
			if (uq[id].get("themes", []) as Array).has(th): n += 1
		ok(n >= 2, "theme %s has named rewards (%d)" % [th, n])

# ---------------------------------------------------------------- 2. decorate
func _decorate() -> void:
	var base := fixture("fx0")
	ok(DunEvents.check(base).is_empty(), "the bare fixture is sound: %s" % str(DunEvents.check(base)))
	var dungen = load("res://scripts/systems/dungen.gd") if ResourceLoader.exists("res://scripts/systems/dungen.gd") else null
	var seen_ev := {}
	var seen_trap := {}
	var runs := 0
	var a17_bad := 0
	for th in THEMES:
		for tier in range(1, 6):
			for s in 3:
				var seed_n: int = 1000 + runs * 37
				var def := decorated("fx", seed_n, th, tier)
				runs += 1
				var probs := DunEvents.check(def)
				ok(probs.is_empty(), "decorate %s tier %d seed %d: %s" % [th, tier, seed_n, str(probs)])
				ok(def.has("de") and int(def["de"]["tier"]) == tier, "decorate leaves def.de (%s %d)" % [th, tier])
				for eid in def.get("de", {}).get("events", {}): seen_ev[def["de"]["events"][eid]["kind"]] = true
				for pd in def["props"]:
					if pd.has("trap"): seen_trap[pd["trap"]["kind"]] = true
					if not String(pd["id"]).begins_with("fx_"): ok(DunEvents.mine(pd["id"]), "prop id %s is in my namespace" % pd["id"])
				for ad in def["actors"]: ok(DunEvents.mine(ad["id"]), "actor id %s is in my namespace" % ad["id"])
				if s == 0:
					var again := decorated("fx", seed_n, th, tier)
					ok(JSON.stringify(again) == JSON.stringify(def), "same seed, same result (%s %d)" % [th, tier])
				if dungen != null and dungen.has_method("validate"):
					var res: Dictionary = dungen.validate(def, false)
					if not res.get("ok", false):
						a17_bad += 1
						if a17_bad <= 3: print("  dungeon generator's validate: ", res.get("errors", []).slice(0, 3))
	ok(a17_bad == 0, "the dungeon generator's own validate accepts every decorated fixture (%d of %d refused)" % [a17_bad, runs])
	for k in KINDS: ok(seen_ev.has(k), "event kind '%s' turns up in %d runs" % [k, runs])
	for k in ["tripwire", "mine", "gas", "shock", "snare", "ceiling", "alarm"]: ok(seen_trap.has(k), "trap kind '%s' turns up" % k)
	# an author can ask for exact events
	var all := decorated("fx", 5, "bunker", 3, {"de_events": KINDS, "de_traps": 6})
	for k in KINDS: ok(event_of(all, k) != "", "asked-for event '%s' is placed" % k)
	ok(DunEvents.check(all).is_empty(), "the level with all seven events is sound: %s" % str(DunEvents.check(all)))
	ok(trap_ids(all).size() >= 6, "asked-for traps are placed (%d)" % trap_ids(all).size())
	var none := decorated("fx", 5, "cave", 1, {"de_events": [], "de_traps": 0})
	ok(none["de"]["events"].is_empty() and trap_ids(none).is_empty(), "an author can ask for nothing at all")
	# tiles the generator wants kept free stay free of solid things
	var kd := fixture("fxk")
	for y in range(2, 9):
		for x in range(12, 20): kd["gen"]["keep"].append(y * 42 + x)
	var rngk := RandomNumberGenerator.new()
	rngk.seed = 5
	DunEvents.decorate(kd, rngk, {"seed": 5, "theme": "bunker", "danger": 3, "enemies": ["giant_rat"], "de_events": KINDS, "de_traps": 6})
	var bad := 0
	for pd in kd["props"]:
		if pd.has("prop") and pd.get("solid", true) and DunEvents.mine(pd["id"]) and Rect2i(12, 2, 8, 7).has_point(Vector2i(pd["x"], pd["y"])): bad += 1
	for ad in kd["actors"]:
		if Rect2i(12, 2, 8, 7).has_point(Vector2i(ad["x"], ad["y"])): bad += 1
	ok(bad == 0, "nothing solid is put on tiles the generator keeps free (%d)" % bad)
	# the real generator, when it is there: my decorator must not be dropped
	if dungen != null and dungen.has_method("build"):
		var dropped := 0
		var built := 0
		for i in 4:
			var d: Dictionary = dungen.build({"id": "t_ev_%d" % i, "seed": 300 + i * 11, "theme": THEMES[i * 2], "w": 48, "h": 44, "danger": 1 + i, "level": 1, "levels": 1,
				"name": "Test", "region": "iron_basin", "enemies": [], "boss": "", "up": "world", "down": null})
			if d.is_empty(): continue
			built += 1
			if (d.get("gen", {}).get("dropped", []) as Array).has("dungeon_events"): dropped += 1
			elif d.has("de"): ok(DunEvents.check(d).is_empty(), "generated level %d is sound after decorate: %s" % [i, str(DunEvents.check(d))])
		print("  generated levels: %d built, decorator dropped in %d" % [built, dropped])
		ok(dropped == 0, "the generator keeps my decoration (%d of %d dropped)" % [dropped, built])
	else:
		print("  (dungeon generator not present: skipped the check against it)")

# ---------------------------------------------------------------- 3. traps at run time
func _traps() -> void:
	# one of each kind, placed by hand in the hall, as a hand-made map would
	var def := fixture("fx_traps")
	var kinds := ["tripwire", "mine", "gas", "shock", "snare", "ceiling"]
	var spots := [[13, 3], [18, 3], [13, 7], [18, 7], [26, 4], [30, 7]]
	for i in kinds.size():
		var pd := {"id": "det%d" % (i + 1), "x": spots[i][0], "y": spots[i][1], "solid": false, "name": "Trap", "trap": {"kind": kinds[i], "tier": 2, "luck": 0}}
		if kinds[i] == "ceiling":
			pd["trap"]["rubble"] = ["det6_r0"]
			def["props"].append({"id": "det6_r0", "prop": "rubble_pile", "x": 30, "y": 6, "solid": true, "if": "dun('det6_r0')", "name": "Roof fall"})
		def["props"].append(pd)
	def["de"] = {"tier": 2, "theme": "bunker", "events": {}, "traps": 6}
	ok(DunEvents.check(def).is_empty(), "hand-made trap level is sound: %s" % str(DunEvents.check(def)))
	await new_game({"PER": 1})
	await enter(def)
	if not ok(ext != null, "the events extension is attached to the map"): return
	ok(ext.traps.size() == 6, "six traps registered (%d)" % ext.traps.size())
	ok(not m.props.has("det6_r0"), "the rubble of the ceiling is not there before it falls")
	# a careless eye sees nothing
	stand(beside(Vector2i(13, 3)))
	ext._notice()
	ok(ext.trap_state("det1") == "armed", "Perception 1 walks past a tripwire (score %d, needs %d)" % [DunEvents.notice_score(G.player), int(ext.traps["det1"]["td"]["notice"])])
	ok(not m.props["det1"]["def"].has("use"), "an unseen trap cannot be clicked")
	# a sharp one does
	G.player["attrs"]["PER"] = 10
	var xp0 := int(G.player["xp"])
	ext._notice()
	ok(ext.trap_state("det1") == "found", "Perception 10 notices it")
	ok(int(G.player["xp"]) > xp0, "noticing a trap gives experience")
	ok(m.prop_tile.get(Vector2i(13, 3)) == m.props["det1"], "a noticed trap can be clicked as a prop")
	ok(m.props["det1"]["def"].get("use", []).size() == 1, "its use is to disarm it")
	ok(ext.traps["det1"]["node"] != null and ext.traps["det1"]["node"].is_inside_tree(), "it is drawn on the floor")
	# too clumsy to try
	G.player["skill_pts"]["explosives"] = 0
	G.player["skill_pts"]["engineering"] = 0
	var tdm: Dictionary = ext.traps["det2"]["td"]
	ok(DunEvents.disarm_chance(G.player, tdm) == 0 or Rules.skill(G.player, "explosives") >= int(tdm["disarm"]) - 30, "a mine is beyond an untrained hand")
	# skilled: disarm for parts and experience
	G.player["skill_pts"]["explosives"] = 140
	ok(DunEvents.disarm_chance(G.player, ext.traps["det1"]["td"]) == 100, "a skilled hand cannot fail (%d%%)" % DunEvents.disarm_chance(G.player, ext.traps["det1"]["td"]))
	var wire := n_of("wire")
	xp0 = int(G.player["xp"])
	m.interact(m.props["det1"])
	ok(ext.trap_state("det1") == "disarmed", "the tripwire is disarmed through the map's own interaction")
	ok(n_of("wire") == wire + 1, "disarming yields its parts (wire %d -> %d)" % [wire, n_of("wire")])
	ok(int(G.player["xp"]) > xp0, "disarming gives experience")
	ok(not m.props["det1"]["def"].has("use") and m.prop_tile.get(Vector2i(13, 3)) != m.props["det1"], "a disarmed trap is no longer a target")
	stand(Vector2i(13, 3))
	var hp0 := int(G.player["hp"])
	ext._on_step(m.player)
	ok(int(G.player["hp"]) == hp0, "walking over a disarmed trap does nothing")
	# from too far away
	stand(Vector2i(15, 5))
	ext.found("det2")
	ok(not ext.disarm("det2") and ext.trap_state("det2") == "found", "a trap cannot be disarmed from across the room")
	# stepping on one
	G.player["attrs"]["PER"] = 1
	G.player["hp"] = Rules.max_hp(G.player)
	hp0 = int(G.player["hp"])
	stand(Vector2i(18, 7))
	ext._on_step(m.player)
	ok(ext.trap_state("det4") == "sprung", "stepping on the shock plate springs it")
	ok(int(G.player["hp"]) < hp0, "it hurts (%d -> %d)" % [hp0, int(G.player["hp"])])
	hp0 = int(G.player["hp"])
	ext._on_step(m.player)
	ok(int(G.player["hp"]) == hp0, "a sprung trap is spent")
	# gas reaches two hexes and poisons
	G.player["hp"] = Rules.max_hp(G.player)
	G.player["statuses"] = {}
	stand(Vector2i(14, 7))
	ext.spring("det3", null)
	ok(ext.trap_state("det3") == "sprung", "the gas vent can be set off from outside (script)")
	var poisoned := false
	var sts = G.player.get("statuses")
	if sts is Dictionary: poisoned = sts.has("poisoned")
	elif sts is Array:
		for e in sts:
			if (e is Dictionary and e.get("id", "") == "poisoned") or (e is String and e == "poisoned"): poisoned = true
	ok(poisoned or int(G.player["hp"]) < Rules.max_hp(G.player), "gas one hex away reaches the player")
	# walking for real: the path crosses the unseen snare
	G.player["hp"] = Rules.max_hp(G.player)
	stand(Vector2i(25, 4))
	var path: Array = [Vector2i(26, 4), Vector2i(27, 4), Vector2i(28, 4)]
	m.player.walk(path)
	var t := 0
	while ext.trap_state("det5") == "armed" and t < 240:
		await get_tree().process_frame
		t += 1
	ok(ext.trap_state("det5") == "sprung", "a real walk over the snare springs it (after %d frames)" % t)
	ok(m.player.hex == Vector2i(26, 4), "the snare stops the walk where it lies (at %s)" % str(m.player.hex))
	await get_tree().process_frame
	# the ceiling: sneaking under a noticed one is safe, disarming (propping) it is safe, walking brings it down
	G.player["attrs"]["PER"] = 10
	stand(Vector2i(29, 7))
	ext._notice()
	ok(ext.trap_state("det6") == "found", "the unsound ceiling is noticed")
	m.player.sneaking = true
	stand(Vector2i(30, 7))
	hp0 = int(G.player["hp"])
	ext._on_step(m.player)
	ok(ext.trap_state("det6") == "found" and int(G.player["hp"]) == hp0, "creeping under a noticed ceiling is safe")
	m.player.sneaking = false
	stand(Vector2i(31, 8))
	ext.spring("det6", null)
	ok(ext.trap_state("det6") == "sprung", "the ceiling comes down")
	ok(m.props.has("det6_r0") and m.is_blocked(Vector2i(30, 6)), "its rubble now lies in the room and blocks its tile")
	ok(G.dun("det6_r0") == true, "the fallen rubble is remembered")
	# leave and come back: everything is as it was left
	m.store_state()
	await enter("fx_traps")
	ok(ext.traps.size() == 6, "the traps are back after re-entering")
	ok(ext.trap_state("det1") == "disarmed", "disarmed stays disarmed")
	ok(ext.trap_state("det2") == "found", "found stays found")
	ok(m.prop_tile.get(Vector2i(18, 3)) == m.props["det2"], "and can still be clicked")
	ok(ext.trap_state("det4") == "sprung" and ext.trap_state("det5") == "sprung", "sprung stays sprung")
	ok(m.props.has("det6_r0"), "the rubble still lies there")
	# Arc Nerves: a current-carrying trap is no trap (an extra way, never a needed one)
	var d2 := fixture("fx_arc")
	d2["props"].append({"id": "det1", "x": 13, "y": 3, "solid": false, "name": "Trap", "trap": {"kind": "shock", "tier": 5}})
	await new_game({"PER": 10})
	await enter(d2)
	stand(Vector2i(14, 3))
	ext.found("det1")
	ok(DunEvents.disarm_chance(G.player, ext.traps["det1"]["td"]) == 0, "tier 5 shock plate is beyond a beginner")
	ok(not ext.disarm("det1"), "and cannot be tried")
	G.player["muts"]["arc_nerves"] = {"lvl": 1, "active": true, "spec": ""}
	ok(ext.disarm("det1") and ext.trap_state("det1") == "disarmed", "with Arc Nerves the plate is simply switched off")

# ---------------------------------------------------------------- 4. events
func _events() -> void:
	var def := decorated("fx_ev", 5, "bunker", 2, {"de_events": KINDS, "de_traps": 2})
	for k in KINDS:
		if not ok(event_of(def, k) != "", "event '%s' is in the level" % k): return
	await new_game({"PER": 6})
	await enter(def)
	var E: Dictionary = def["de"]["events"]
	# ---- ambush
	var amb := event_of(def, "ambush")
	var before := m.actors.size()
	G.run(["dun_event('ambush', '%s')" % amb])
	ok(m.actors.size() == before + (E[amb]["pts"] as Array).size(), "the ambush puts %d enemies into the room" % (E[amb]["pts"] as Array).size())
	ok(m.in_combat, "and a fight starts")
	quiet()
	before = m.actors.size()
	G.run(["dun_event('ambush', '%s')" % amb])
	ok(m.actors.size() == before and not m.in_combat, "an ambush happens once")
	# ---- alarm: the line calls reinforcements that come for the player
	var al := event_of(def, "alarm")
	var line := ""
	for pid in ext.traps:
		if String(ext.traps[pid]["td"].get("ev", "")) == al: line = pid
	if ok(line != "", "the alarm line is a trap of its own"):
		ok(E[al]["mode"] == "siren" and E[al]["panel"] != "", "a bunker alarm has a relay (%s)" % str(E[al]["panel"]))
		before = m.actors.size()
		ext.spring(line, m.player)
		ok(m.actors.size() == before + (E[al]["tpls"] as Array).size(), "the alarm brings %d more" % (E[al]["tpls"] as Array).size())
		ok(ext.hunters().size() == (E[al]["tpls"] as Array).size(), "and they hunt")
		var h = ext.hunters()[0] if ext.hunters().size() > 0 else null
		if h != null:
			var d0: int = MapView.hex_dist(h.hex, m.player.hex)
			for i in 150: await get_tree().process_frame
			ok(m.in_combat or MapView.hex_dist(h.hex, m.player.hex) < d0 or d0 <= 2, "a hunter comes closer (%d -> %d)" % [d0, MapView.hex_dist(h.hex, m.player.hex)])
		quiet()
	# ---- the same alarm, switched off at the relay first (other map instance)
	var def2 := decorated("fx_ev2", 5, "bunker", 2, {"de_events": KINDS, "de_traps": 2})
	await new_game({"PER": 6}, {"engineering": 5})
	await enter(def2)
	al = event_of(def2, "alarm")
	E = def2["de"]["events"]
	var relay := String(E[al]["panel"])
	if ok(m.props.has(relay), "the relay stands in the level"):
		G.player["skill_pts"]["engineering"] = 0
		G.player["skill_pts"]["computing"] = 0
		if maxi(G.skill("engineering"), G.skill("computing")) < int(E[al]["dc"]):
			m.interact(m.props[relay])
			ok(not G.dun(al + ".off"), "without the skill the relay stays live")
		G.player["skill_pts"]["engineering"] = 150
		m.interact(m.props[relay])
		ok(G.dun(al + ".off") == true, "with the skill the relay is cut")
		line = ""
		for pid in ext.traps:
			if String(ext.traps[pid]["td"].get("ev", "")) == al: line = pid
		ok(line != "" and ext.trap_state(line) == "disarmed", "and its line is dead")
		before = m.actors.size()
		G.run(["dun_event('alarm', '%s')" % al])
		ok(m.actors.size() == before, "a dead alarm calls nobody")
	# ---- the follower
	var stk := event_of(def2, "stalker")
	G.run(["dun_event('stalk', '%s')" % stk])
	ok(int(G.dun(stk + ".stage")) == 1, "the follower takes up the trail")
	var gap := int(E[stk]["gap"])
	stand(Vector2i(4, 5))
	for i in gap * 2:
		stand(Vector2i(4 + (i % 2), 5))
		ext._on_step(m.player)
	ok(int(G.dun(stk + ".stage")) == 3, "after a while the player is sure of it (stage %s)" % str(G.dun(stk + ".stage")))
	ok(gs.window != null and gs.window_name == "dialogue", "and has to decide what to do about it")
	ok(ext.cur_event() == stk, "the choice belongs to this follower")
	gs.close_window()
	before = m.actors.size()
	G.run(["dun_event('stalk_turn')"])
	ok(m.actors.size() == before + 1 and m.in_combat, "lying in wait brings it out, and the fight is the player's to open")
	var lurk = m.actors[m.actors.size() - 1]
	ok(lurk.c.get("tpl", "") == E[stk]["tpl"] or lurk.c.get("name", "") != "", "it is the follower of this place (%s)" % str(lurk.c.get("name", "")))
	quiet()
	for i in gap * 3:
		stand(Vector2i(4 + (i % 2), 5))
		ext._on_step(m.player)
	ok(int(G.dun(stk + ".stage")) == 9 and m.actors.size() == before, "once dealt with, nothing follows any more")
	# the other ways out of it, each on a fresh level
	for way in ["stalk_feed", "stalk_stand_down", "stalk_call", ""]:
		var d3 := decorated("fx_ev3", 9, "cave" if way != "stalk_stand_down" else "lab", 2, {"de_events": ["stalker"], "de_traps": 0})
		await new_game()
		await enter(d3)
		var s3 := event_of(d3, "stalker")
		if not ok(s3 != "", "follower level for '%s'" % way): continue
		G.run(["dun_event('stalk', '%s')" % s3])
		var g3 := int(d3["de"]["events"][s3]["gap"])
		for i in g3 * 2:
			stand(Vector2i(4 + (i % 2), 5))
			ext._on_step(m.player)
		gs.close_window()
		before = m.actors.size()
		if way == "":
			for i in g3 * 2 + 2:
				stand(Vector2i(4 + (i % 2), 5))
				ext._on_step(m.player)
			ok(m.actors.size() == before + 1 and ext.hunters().size() == 1, "ignored, it attacks from behind in the end")
		else:
			var xp0 := int(G.player["xp"])
			G.run(["dun_event('%s')" % way])
			if way == "stalk_call": ok(m.actors.size() == before + 1, "called out, it comes")
			else: ok(m.actors.size() == before and int(G.dun(s3 + ".stage")) == 9 and int(G.player["xp"]) > xp0, "'%s' ends it without a fight, for experience" % way)
		quiet()
	# ---- the survivor
	await new_game({"PER": 6}, {"medicine": 120})
	var def4 := decorated("fx_ev4", 5, "bunker", 2, {"de_events": KINDS, "de_traps": 0})
	await enter(def4)
	E = def4["de"]["events"]
	var sv := event_of(def4, "survivor")
	var sa = m.actor_by_id(sv + "_surv")
	if ok(sa != null, "the survivor is in the level"):
		ok(not sa.hostile_now, "and is no enemy")
		m.talk(sa)
		ok(gs.window != null and gs.window_name == "dialogue", "the survivor can be talked to")
		ok(ext.cur_event() == sv, "the talk knows which event it belongs to")
		ok(G.dun(String(E[sv]["state"])) == true, "the survivor's trouble is known to the dialogue (%s)" % E[sv]["state"])
		var karma0 := G.karma()
		var key0 := n_of("de_cache_key")
		G.run(["dun_set('saved')", "dun_event('surv_gift')"])
		ok(G.dun(sv + ".saved") == true and G.dun(sv + ".gift") == true, "helping is remembered")
		ok(G.karma() > karma0, "helping is good for the soul")
		ok(n_of("de_cache_key") == key0 + (1 if E[sv].get("key", false) else 0), "the survivor hands over the cache key if they hold it")
		var inv0: int = G.player["inv"].size()
		G.run(["dun_event('surv_gift')"])
		ok(G.player["inv"].size() == inv0, "thanks come once")
		G.run(["dun_event('leave')"])
		gs.close_window()
		ok(m.actor_by_id(sv + "_surv") == null, "the rescued survivor leaves")
		ok(not G.flag("gone_" + sv + "_surv"), "without a global flag (ids repeat in every dungeon)")
	# ---- the rival crew
	var rv := event_of(def4, "rivals")
	var boss = m.actor_by_id(rv + "_riv0")
	if ok(boss != null, "the rival boss is in the level"):
		ok(not boss.hostile_now, "the crew does not shoot first")
		m.talk(boss)
		ok(gs.window != null and gs.window_name == "dialogue", "the boss can be talked to")
		var maps0 := n_of("de_scav_map")
		G.run(["dun_event('rivals_deal')"])
		gs.close_window()
		ok(n_of("de_scav_map") == maps0 + 1, "a deal buys their sketch of the place")
		var armed := 0
		for pid in ext.traps:
			if ext.trap_state(pid) == "armed": armed += 1
		ok(armed == 0, "and every trap on it is marked")
		m.talk(boss)
		G.run(["dun_event('rivals_fight')"])
		gs.close_window()
		ok(G.hostile_to_player("de_rivals") and m.in_combat, "picking a fight with them gets one")
		quiet()
	# ---- the cache
	var ca := event_of(def4, "cache")
	var cp: Dictionary = m.props.get(ca + "_cache", {})
	if ok(not cp.is_empty(), "the cache stands in the level"):
		var cd: Dictionary = cp["def"]["container"]
		ok(int(cd.get("lock", 0)) > 0 and cd.get("key", "") == "de_cache_key", "it is locked and has a key")
		ok(E[ca].get("key", "") != "" and E[ca]["key"] != "lock", "the key is somewhere in the level (%s)" % str(E[ca].get("key", "")))
		if n_of("de_cache_key") == 0: G.give("de_cache_key", 1, true)
		stand(beside(Vector2i(cp["def"]["x"], cp["def"]["y"])))
		m.interact(cp)
		ok(gs.window != null and gs.window_name == "loot", "the key opens it (window: %s)" % gs.window_name)
		var inv: Array = cd.get("inv", [])
		ok(inv.size() >= 3, "it holds a reward (%d stacks)" % inv.size())
		ok(n_of("de_cache_key") == 0, "the key stays in the lock")
		gs.close_window()
	# the rivals packing up, on a fresh level
	await new_game()
	var def5 := decorated("fx_ev5", 5, "mine", 2, {"de_events": ["rivals", "cache"], "de_traps": 0})
	await enter(def5)
	rv = event_of(def5, "rivals")
	boss = m.actor_by_id(rv + "_riv0")
	if ok(boss != null, "second crew"):
		ok(not G.hostile_to_player("de_rivals"), "a new crew starts neutral, whatever happened elsewhere")
		m.talk(boss)
		var key0 := n_of("de_cache_key")
		G.run(["dun_event('rivals_leave')"])
		gs.close_window()
		ok(m.actor_by_id(rv + "_riv0") == null and m.actor_by_id(rv + "_riv1") == null, "talked out of the place, the crew goes")
		ok(n_of("de_cache_key") == key0 + (1 if def5["de"]["events"][rv].get("key", false) else 0), "and leaves the key behind if it had it")
		m.store_state()
		await enter("fx_ev5")
		ok(m.actor_by_id(rv + "_riv0") == null, "they are still gone after re-entering")

# ---------------------------------------------------------------- 5. rewards
func _rewards() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var perk := 0
	var named := {}
	var value := [0, 0, 0, 0, 0]
	for tier in range(1, 6):
		for i in 40:
			var items: Array = DunEvents.reward(tier, THEMES[i % THEMES.size()], false)
			ok(items.size() >= 2, "a tier %d reward is more than one thing (%d)" % [tier, items.size()])
			for it in items:
				value[tier - 1] += int(Rules.item_value(it)) * int(it.get("n", 1))
				if (it.get("affixes", []) as Array).size() > 0: perk += 1
				if Rules.item_rarity(it) == "unique":
					ok(not named.has(it["id"]), "named reward %s is found once per game" % it["id"])
					named[it["id"]] = true
	ok(perk >= 40, "rewards contain weapons and armour with random perks (%d in 200)" % perk)
	ok(named.size() >= 3, "named rewards turn up (%d in 200)" % named.size())
	ok(value[4] > value[0] * 2, "deeper places pay better (tier 1: %d, tier 5: %d)" % [value[0], value[4]])
	var n0: int = G.player["inv"].size()
	G.run(["dun_reward(3, 'crypt')"])
	ok(G.player["inv"].size() > n0, "dun_reward gives straight to the player outside a container")
	# a boss reward is one tier better and much more likely to carry a name
	var boss_named := 0
	for f in G.state["flags"].keys():
		if String(f).begins_with("de_u_"): G.state["flags"].erase(f)
	for i in 12:
		for it in DunEvents.reward(4, "", true):
			if Rules.item_rarity(it) == "unique": boss_named += 1
	ok(boss_named >= 4, "boss rewards carry names far more often (%d of 12)" % boss_named)

# ---------------------------------------------------------------- 6. the park
func node() -> String:
	if gs.window == null or gs.window_name != "dialogue": return ""
	return String(gs.window._node_id)

func pick(prefix: String) -> bool:
	## Chooses the visible, enabled option whose text starts with `prefix`, exactly as a click would.
	if gs.window == null or gs.window_name != "dialogue": return ok(false, "no dialogue open for option: " + prefix)
	var have: Array = []
	for e in gs.window._cur:
		var t := G.fmt(String(e[0].get("text", "")))
		have.append(t.left(28))
		if t.begins_with(prefix):
			if not ok(bool(e[2]), "option enabled: %s (node %s)" % [prefix, node()]): return false
			gs.window._choose(e[0], int(e[1]))
			return true
	return ok(false, "option visible: '%s' in node %s; have %s" % [prefix, node(), str(have)])

func path(steps: Array) -> bool:
	for s in steps:
		if not pick(String(s)): return false
	return true

func talk(aid: String) -> bool:
	gs.close_window()
	var a = m.actor_by_id(aid)
	if not ok(a != null, "actor on map: " + aid): return false
	m.talk(a)
	return ok(gs.window != null and gs.window_name == "dialogue", "dialogue opens for " + aid)

func use(pid: String) -> bool:
	gs.close_window()
	if not ok(m.props.has(pid), "prop on map: " + pid): return false
	m.interact(m.props[pid])
	return true

func by_tpl(tpl: String):
	for a in m.actors:
		if String(a.c.get("tpl", "")) == tpl and not a.dead: return a
	return null

func _calls(src: String) -> Array:
	var out: Array = []
	var re := RegEx.new()
	re.compile("([A-Za-z_][A-Za-z0-9_]*)\\s*\\(")
	for r in re.search_all(src): out.append(r.get_string(1))
	return out

func _lint() -> void:
	## Every dialogue of mine: targets exist, every node can be reached and left, conditions evaluate, effects parse
	## and only call functions that the script API has. A player with INT 3 or less is never left without a line.
	for id in DB.dialogues:
		if not (String(id).begins_with("de_") or String(id).begins_with("luna_")): continue
		var d: Dictionary = DB.dialogues[id]
		var nodes: Dictionary = d.get("nodes", {})
		var reach := {}
		var todo: Array = []
		var st = d.get("start", "start")
		if st is Array:
			ok(not (st[st.size() - 1] as Dictionary).has("if"), "%s: the last start entry is unconditional" % id)
			for e in st:
				todo.append(e["to"])
				if e.has("if"): ev(e["if"], "%s start" % id)
		else: todo.append(st)
		while not todo.is_empty():
			var n: String = todo.pop_back()
			if n == "end" or n == "barter" or reach.has(n): continue
			if not ok(nodes.has(n), "%s: node '%s' exists" % [id, n]): continue
			reach[n] = true
			var nd: Dictionary = nodes[n]
			if nd.get("text") is Array:
				ok(not (nd["text"][nd["text"].size() - 1] as Dictionary).has("if"), "%s.%s: the last text is unconditional" % [id, n])
				for t in nd["text"]:
					if t.has("if"): ev(t["if"], "%s.%s text" % [id, n])
			else: ok(String(nd.get("text", "")).length() > 20, "%s.%s has text" % [id, n])
			var effects: Array = (nd.get("do", []) as Array).duplicate()
			var free_exit := 0
			var dumb_any := 0
			var has_dumb := false
			for o in nd.get("options", []):
				ok(o.has("text") and o.has("to"), "%s.%s: option has text and target" % [id, n])
				ok(not o.has("once"), "%s.%s: no 'once' (its flag would be shared by every dungeon)" % [id, n])
				todo.append(String(o.get("to", "end")))
				if o.has("fail"): todo.append(String(o["fail"]))
				if o.has("if"): ev(o["if"], "%s.%s option" % [id, n])
				if o.has("skill"): ok(DB.skills.has(o["skill"][0]), "%s.%s: skill %s" % [id, n, o["skill"][0]])
				if o.has("attr"): ok(DB.attrs.has(o["attr"][0]), "%s.%s: attribute %s" % [id, n, o["attr"][0]])
				effects.append_array(o.get("do", []))
				effects.append_array(o.get("fail_do", []))
				var open_line: bool = not (o.has("if") or o.has("skill") or o.has("attr") or o.has("cost"))
				if o.get("dumb", false): has_dumb = true
				if open_line and not o.get("dumb", false): free_exit += 1
				if open_line and (o.get("dumb", false) or o.get("any", false)): dumb_any += 1
			ok(free_exit >= 1, "%s.%s can always be left" % [id, n])
			if has_dumb: ok(dumb_any >= 1, "%s.%s leaves a slow mind a line to say" % [id, n])
			for e in effects:
				ok(parses(String(e)), "%s.%s: effect parses: %s" % [id, n, e])
				for fn in _calls(String(e)): ok(G.has_method(fn), "%s.%s: script API has %s()" % [id, n, fn])
				var re := RegEx.new()
				re.compile("(?:give|take|give_random|has_item)\\('([a-z0-9_]+)'")
				for r in re.search_all(String(e)): ok(DB.items.has(r.get_string(1)), "%s.%s: item %s exists" % [id, n, r.get_string(1)])
		for n in nodes: ok(reach.has(n), "%s: node '%s' can be reached" % [id, n])
	for q in ["luna_ride"]:
		ok(DB.quests.has(q), "quest %s" % q)
		var done := 0
		for sid in DB.quests.get(q, {}).get("stages", {}):
			if DB.quests[q]["stages"][sid].get("done", false): done += 1
		ok(done >= 3, "the quest has several endings (%d)" % done)

func _accept() -> void:
	## Pays at the gate and takes the job from Wanda.
	G.give("coin", 30, true)
	if talk("luna_wanda"):
		ok(node() == "first" or node() == "hub", "Wanda sells a ticket, at the first meeting or later (node %s)" % node())
		path(["[5 tokens]", "Why?", "I'll go in", "I'll be back."])
	gs.close_window()

func _park() -> void:
	var def: Dictionary = DB.map("seebad_luna")
	if not ok(not def.is_empty(), "the park map loads from data/maps"): return
	ok(def["spawns"].has("default") and def["spawns"].has("from_world"), "spawns default and from_world")
	ok(DB.locations.has("seebad_luna") and DB.locations["seebad_luna"].get("type", "") == "park", "the location is a park")
	ok(def.get("region", "") == DB.locations["seebad_luna"].get("region", ""), "the map lies in the location's region")
	var to_world := 0
	for e in def["exits"]:
		if e["to"] == "world": to_world += 1
	ok(to_world >= 1, "an exit leads to the world map")
	if ResourceLoader.exists("res://scripts/systems/sites.gd"):
		var sites = load("res://scripts/systems/sites.gd")
		var has_hand := false
		if sites != null:
			for md in sites.get_script_method_list():
				if md["name"] == "hand_map": has_hand = true
		if has_hand:
			ok(sites.hand_map("seebad_luna") == "seebad_luna", "the world map finds the hand-made park")
			ok(sites.can_enter("seebad_luna"), "and lets the party in")
			print("  park: entry from the world map checked through Sites.hand_map")
	var count := {}
	for pd in def["props"]:
		if pd.has("prop"):
			count[pd["prop"]] = int(count.get(pd["prop"], 0)) + 1
			ok(DB.manifests["props"].has(pd["prop"]), "prop sprite exists: %s" % pd["prop"])
		if pd.has("container"):
			var cd: Dictionary = pd["container"]
			if cd.has("loot"): ok(DB.loot.has(cd["loot"]), "loot table exists: %s" % cd["loot"])
			for it in cd.get("items", []): ok(DB.items.has(it[0]), "item exists: %s" % it[0])
		if pd.has("dialogue"): ok(DB.dialogues.has(pd["dialogue"]), "dialogue exists: %s" % pd["dialogue"])
		for e in (pd["use"] if pd.get("use") is Array else ([pd["use"]] if pd.has("use") else [])): ok(parses(e), "prop effect parses: %s" % e)
	ok(int(count.get("t_carousel", 0)) == 1, "one carousel")
	ok(int(count.get("t_ferris", 0)) + int(count.get("t_ferris_r", 0)) == 1, "one big wheel")
	ok(int(count.get("t_stall", 0)) + int(count.get("t_stall_r", 0)) >= 8, "a midway of stalls (%d)" % (int(count.get("t_stall", 0)) + int(count.get("t_stall_r", 0))))
	var roofed := 0
	for z in def["zones"]:
		if z.has("roof"):
			roofed += 1
			ok(DB.manifests["roofs"].has("%s_%dx%d" % [z["roof"], int(z["w"]), int(z["h"])]), "roof sprite exists for %s" % z["id"])
	ok(roofed >= 5, "enterable roofed buildings: ghost train, cafe, staff house, two booths (%d)" % roofed)
	var ids := {}
	for ad in def["actors"]:
		ok(DB.actors.has(ad["tpl"]), "actor template exists: %s" % ad["tpl"])
		ok(not ids.has(ad["id"]), "actor id is unique: %s" % ad["id"])
		ids[ad["id"]] = true
	for tr in def["triggers"]:
		for e in tr["do"]: ok(parses(e), "trigger effect parses: %s" % e)
		if tr.has("if"): ev(tr["if"], "trigger " + tr["id"])
	for tid in ["luna_ride"]:
		for sid in DB.quests[tid]["stages"]:
			for e in DB.quests[tid]["stages"][sid].get("do", []): ok(parses(e), "quest effect parses: %s" % e)

	# ---- way A: ride in on a token, find Henrik, stop the drive properly, bring the news
	await new_game({"PER": 6}, {"engineering": 120})
	await enter("seebad_luna")
	if not ok(m != null and ext != null and m.id == "seebad_luna", "the park opens"): return
	ok(m.player.hex == Vector2i(36, 62), "the party arrives on the coast road (%s)" % str(m.player.hex))
	ok(ext.traps.size() == 3, "the three old frights of the ghost train are traps (%d)" % ext.traps.size())
	ok(String(ext.traps.get("luna_trap_wire", {}).get("td", {}).get("name", "")) == "Drop wire", "a hand-placed trap can carry its own name and texts")
	var riders := 0
	var angry := 0
	for a in m.actors:
		if String(a.c.get("team", "")) == "luna_riders":
			riders += 1
			if a.hostile_now: angry += 1
	ok(riders == 9 and angry == 0, "nine drowned passengers, none of them hostile (%d, %d hostile)" % [riders, angry])
	var lamps0 := 0
	for pid in m.props:
		if String(m.props[pid]["def"].get("if", "")).find("luna_dark") >= 0: lamps0 += 1
	ok(lamps0 >= 12, "the midway lamps hang on the tide drive (%d)" % lamps0)
	# the gate: Wanda hails whoever comes through it
	stand(Vector2i(36, 50))
	m._check_triggers()
	ok(gs.window != null and gs.window_name == "dialogue" and node() == "first", "Wanda hails a visitor at the gate")
	gs.close_window()
	# no token, no ride
	stand(Vector2i(29, 10))
	use("luna_turnstile")
	ok(not m.props["luna_turnstile"]["def"]["door"].get("open", false), "the turnstile stays shut without a token")
	_accept()
	ok(G.quest("luna_ride") == 10 and n_of("luna_ride_token") == 1 and n_of("luna_ticket") == 1 and G.flag("luna_paid"), "ticket bought, job taken, one token in hand")
	stand(Vector2i(29, 10))
	use("luna_turnstile")
	ok(m.props["luna_turnstile"]["def"]["door"].get("open", false) and n_of("luna_ride_token") == 0, "the token opens the turnstile and stays in it")
	# the frights: seen by a careful eye, taken apart by a skilled hand
	stand(Vector2i(33, 3))
	m.player.sneaking = true
	G.player["attrs"]["PER"] = 9
	ext._notice()
	ok(ext.trap_state("luna_trap_wire") == "found", "creeping, a sharp eye finds the drop wire")
	m.player.sneaking = false
	stand(Vector2i(36, 6))
	if talk("luna_henrik"):
		ok(node() == "first" and G.quest("luna_ride") == 20, "finding Henrik moves the quest on")
		path(["How do I get you out", "Sit tight."])
	ext.found("luna_trap_rail")
	stand(Vector2i(36, 6))
	G.run(["dun_event('disarm', 'luna_trap_rail')"])
	ok(ext.trap_state("luna_trap_rail") == "disarmed", "the live rail is made safe by an engineer")
	stand(Vector2i(41, 3))
	if use("luna_drive"):
		ok(node() == "look", "the tide drive offers its choice")
		pick("[Engineering]")
		ok(node() == "stopped" and G.quest("luna_ride") == 100 and n_of("luna_handle") == 1, "stopped properly: stage 100 and the handle in hand")
		pick("[Keep")
	ok(not G.hostile_to_player("luna_riders") and not m.in_combat, "a clean stop angers nobody")
	if talk("luna_henrik"):
		ok(node() == "bars_up", "the bars are up")
		pick("Up.")
	ok(G.flag("luna_henrik_free") and m.actor_by_id("luna_henrik") == null, "Henrik leaves car four")
	var hk = by_tpl("luna_henrik")
	if ok(hk != null and MapView.hex_dist(hk.hex, Vector2i(33, 51)) <= 4, "and is at the gate with his sister"):
		gs.close_window()
		m.talk(hk)
		ok(node() == "home", "he can be talked to there (node %s)" % node())
		pick("I'll keep")
		ok(n_of("luna_tally") == 1 and n_of("val_watch") >= 1, "he hands over his tally")
	if talk("luna_wanda"):
		ok(node() == "report", "Wanda wants to hear it")
		pick("I pulled the handle.")
		ok(node() == "r_stopped" and G.quest("luna_ride") == 200 and G.quest_done("luna_ride"), "ending 1: the ride is stopped (stage %d)" % G.quest("luna_ride"))
		var perk := false
		for it in G.player["inv"]:
			if it["id"] == "shotgun_double" and (it.get("affixes", []) as Array).size() >= 1: perk = true
		ok(perk, "her reward is a gun with a random perk (give_random)")
		pick("Look after him.")
	if talk("luna_jannis"): pick("I'll let you work.")
	var kits := n_of("tool_kit")
	if talk("luna_jannis"):
		ok(node() == "after", "Jannis has something to say afterwards (node %s)" % node())
		ok(n_of("tool_kit") == kits + 1, "and gives his father's tools")
	gs.close_window()

	# ---- way B: the governor, through the service door; then the gallery
	await new_game()
	await enter("seebad_luna")
	_accept()
	if talk("luna_jannis"):
		path(["Tell me about the ghost train.", "Give it here.", "I won't."])
	ok(n_of("luna_governor") == 1 and n_of("luna_staff_key") == 1, "Jannis hands over his governor and the service key")
	stand(Vector2i(42, 10))
	use("luna_service")
	ok(m.props["luna_service"]["def"]["door"].get("open", false), "the staff key opens the service door")
	stand(Vector2i(42, 8))
	use("luna_chest")
	ok(gs.window != null and gs.window_name == "loot", "the staff key opens the takings chest")
	ok((m.props["luna_chest"]["def"]["container"].get("inv", []) as Array).size() >= 3, "it holds a dungeon reward")
	if use("luna_drive"):
		pick("Bolt Jannis")
		ok(node() == "governed" and G.quest("luna_ride") == 110 and n_of("luna_governor") == 0, "governor fitted: stage 110")
		pick("[Wipe")
	if talk("luna_henrik"):
		ok(node() == "bars_up", "the bars lift at the end of the lap")
		pick("Up.")
	if talk("luna_wanda"):
		pick("Jannis's governor")
		ok(node() == "r_governed" and G.quest("luna_ride") == 210 and G.quest_done("luna_ride"), "ending 2: one lap a tide (stage %d)" % G.quest("luna_ride"))
		ok(n_of("luna_ride_token") == 4, "she pays in tokens too (%d)" % n_of("luna_ride_token"))
		pick("I might.")
	if use("luna_gallery"):
		ok(node() == "look", "the shooting gallery")
		path(["[1 ghost train token]", "Just shoot."])
		ok(node() == "miss" and n_of("luna_ride_token") == 3 and n_of("u_ten_ducks") == 0, "a careless shot wins nothing and costs the token")
		G.player["skill_pts"]["rifles"] = 120
		path(["[1 ghost train token] Again.", "[Rifles]"])
		ok(node() == "win" and n_of("u_ten_ducks") == 1 and G.flag("luna_gallery_won"), "ten ducks down: the gallery rifle is won")
		pick("[Take")
	if use("luna_gallery"): ok(node() == "won", "the gallery can be cleared once")
	gs.close_window()

	# ---- way C: the copper
	await new_game({}, {"lockpicking": 110})
	await enter("seebad_luna")
	_accept()
	stand(Vector2i(42, 10))
	use("luna_service")
	ok(m.props["luna_service"]["def"]["door"].get("open", false), "a lockpick opens the service door as well")
	if use("luna_drive"):
		pick("Unbolt the copper coil")
		ok(node() == "coil" and G.quest("luna_ride") == 120 and n_of("luna_coil") == 1 and G.flag("luna_dark"), "the coil is out: stage 120, the lamps are dead")
		pick("[Shoulder")
	m.store_state()
	await enter("seebad_luna")
	var lamps1 := 0
	for pid in m.props:
		if String(m.props[pid]["def"].get("if", "")).find("luna_dark") >= 0: lamps1 += 1
	ok(lamps1 == 0, "the midway is dark afterwards (%d lamps left)" % lamps1)
	if talk("luna_wanda"):
		ok(node() == "report", "Wanda has noticed")
		pick("The coil is copper.")
		ok(node() == "r_coil" and G.quest("luna_ride") == 220 and G.flag("luna_wanda_shut"), "ending 3: the booth closes (stage %d)" % G.quest("luna_ride"))
		pick("[Go.]")
	if talk("luna_wanda"): ok(node() == "shut", "and stays closed")
	if talk("luna_jannis"): pick("I'll let you work.")
	if talk("luna_jannis"): ok(node() == "dark", "Jannis knows what was taken")
	gs.close_window()
	# ... or a change of heart
	await new_game()
	await enter("seebad_luna")
	_accept()
	if use("luna_drive"): path(["Unbolt the copper coil", "[Shoulder"])
	if talk("luna_wanda"):
		pick("I took the coil. Here.")
		ok(node() == "r_returned" and G.quest("luna_ride") == 230 and n_of("luna_coil") == 0 and not G.flag("luna_dark"), "ending 4: the coil goes back (stage %d)" % G.quest("luna_ride"))
	gs.close_window()

	# ---- the loud ways
	await new_game()
	await enter("seebad_luna")
	_accept()
	stand(Vector2i(41, 3))
	if use("luna_drive"):
		pick("Tear the coat hanger off")
		ok(node() == "stopped_loud" and G.quest("luna_ride") == 100, "the handle torn down: stopped, loudly")
		pick("[Turn round.]")
		ok(G.hostile_to_player("luna_riders") and m.in_combat, "and everything that was sitting down stands up")
	quiet()
	await new_game({"STR": 8})
	await enter("seebad_luna")
	_accept()
	stand(Vector2i(36, 6))
	if talk("luna_henrik"):
		path(["How do I get you out", "[Strength]"])
		ok(node() == "forced" and G.flag("luna_henrik_free") and m.actor_by_id("luna_henrik") == null, "the bar forced: Henrik runs")
		ok(by_tpl("luna_henrik") != null, "and reaches the gate")
		pick("[Turn and face them.]")
		ok(G.hostile_to_player("luna_riders") and m.in_combat, "the passengers turn on whoever is standing")
		var fighters := 0
		for a in m.combat.order:
			if String(a.c.get("team", "")) == "luna_riders": fighters += 1
		ok(fighters >= 5, "the whole train joins the fight (%d)" % fighters)
		print("  park: four endings played, %d passengers in the fight after the forced bar" % fighters)
		ok(G.quest("luna_ride") == 20, "the drive is still to be dealt with")
	quiet()
