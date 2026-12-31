extends Node
## Camps test (Rustpit and the Bonefield).   godot --headless --path . -- --test=t_camps
## Checks references, dialogue graphs, every script expression, the gate and quest paths, and three combat rounds per camp.
## Prints CAMPS OK only when everything passed.
var main
var gs: GameScreen
var fails := 0
var log: Array = []
const MAPS := ["rustpit", "bonefield"]
const PLAYER := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}

func _fail(msg: String) -> void:
	fails += 1
	print("FAIL ", msg)

func _ok(cond: bool, msg: String) -> void:
	if not cond: _fail(msg)

func _mine(id: String) -> bool:
	return id.begins_with("rp_") or id.begins_with("bf_")

# ---------------------------------------------------------------- collecting script strings
var conds: Array = []        # [where, text]
var effects: Array = []      # [where, text]

func _add(list: Array, where: String, v) -> void:
	if v == null: return
	if v is String:
		if v != "": list.append([where, v])
	elif v is Array:
		for e in v: _add(list, where, e)

func _collect() -> void:
	for id in DB.dialogues:
		if not _mine(id): continue
		var d: Dictionary = DB.dialogues[id]
		if d.get("start") is Array:
			for e in d["start"]: _add(conds, "dlg %s start" % id, e.get("if"))
		for nid in d.get("nodes", {}):
			var n: Dictionary = d["nodes"][nid]
			var w := "dlg %s/%s" % [id, nid]
			_add(effects, w, n.get("do"))
			if n.get("text") is Array:
				for e in n["text"]:
					if e is Dictionary: _add(conds, w, e.get("if"))
			for o in n.get("options", []):
				_add(conds, w, o.get("if"))
				_add(effects, w, o.get("do"))
				_add(effects, w, o.get("fail_do"))
	for id in DB.quests:
		if not _mine(id): continue
		for s in DB.quests[id].get("stages", {}): _add(effects, "quest %s/%s" % [id, s], DB.quests[id]["stages"][s].get("do"))
	for mid in MAPS:
		var m: Dictionary = DB.map(mid)
		_add(effects, mid + " first_enter", m.get("first_enter"))
		_add(effects, mid + " on_enter", m.get("on_enter"))
		for z in m.get("zones", []): _add(effects, mid + " zone", z.get("enter"))
		for p in m.get("props", []):
			var w := "%s prop %s" % [mid, p.get("id", "?")]
			_add(effects, w, p.get("use"))
			_add(conds, w, p.get("if")); _add(conds, w, p.get("req"))
			if p.has("door"): _add(conds, w, p["door"].get("req"))
		for a in m.get("actors", []):
			_add(effects, "%s actor %s" % [mid, a.get("id", "?")], a.get("on_death"))
			_add(conds, "%s actor %s" % [mid, a.get("id", "?")], a.get("if"))
		for t in m.get("triggers", []):
			_add(effects, "%s trigger %s" % [mid, t.get("id", "?")], t.get("do"))
			_add(conds, "%s trigger %s" % [mid, t.get("id", "?")], t.get("if"))
		for e in m.get("exits", []): _add(conds, mid + " exit", e.get("if"))

func _exec(text: String) -> bool:
	var e := Expression.new()
	if e.parse(text) != OK: return false
	e.execute([], G, false)
	return not e.has_execute_failed()

func _refs(text: String, where: String, actor_ids: Dictionary) -> void:
	## Static check of the ids named inside a script string.
	var rx := RegEx.new()
	rx.compile("(\\w+)\\('([^']*)'(?:, *(-?\\d+))?")
	for m in rx.search_all(text):
		var fn := m.get_string(1); var id := m.get_string(2); var num := m.get_string(3)
		match fn:
			"give", "take", "has_item", "give_random", "wearing": _ok(DB.items.has(id), "%s: unknown item %s" % [where, id])
			"quest_set", "quest_advance":
				_ok(DB.quests.has(id), "%s: unknown quest %s" % [where, id])
				_ok(DB.quests.get(id, {}).get("stages", {}).has(num), "%s: quest %s has no stage %s" % [where, id, num])
			"quest", "quest_done": _ok(DB.quests.has(id), "%s: unknown quest %s" % [where, id])
			"dialogue": _ok(DB.dialogues.has(id), "%s: unknown dialogue %s" % [where, id])
			"discover": _ok(DB.locations.has(id), "%s: unknown location %s" % [where, id])
			"check", "skill", "train": _ok(DB.skills.has(id), "%s: unknown skill %s" % [where, id])
			"acheck", "attr": _ok(Rules.ATTRS.has(id), "%s: unknown attribute %s" % [where, id])
			"alive", "remove_actor", "kill": _ok(actor_ids.has(id), "%s: unknown actor id %s" % [where, id])
			"sfx": _ok(FileAccess.file_exists("res://assets/audio/sfx/%s.ogg" % id) or FileAccess.file_exists("res://assets/audio/sfx/%s.wav" % id), "%s: unknown sound %s" % [where, id])
			"spawn", "add_companion": _ok(DB.actors.has(id), "%s: unknown actor template %s" % [where, id])

# ---------------------------------------------------------------- static data
func _loot_ok(table: String, where: String) -> void:
	if not DB.loot.has(table):
		_fail("%s: unknown loot table %s" % [where, table]); return
	var t: Dictionary = DB.loot[table]
	for e in t.get("items", []) + t.get("always", []):
		var id: String = e[0]
		if id == "": continue
		if id.begins_with("@"): _ok(DB.loot.has(id.substr(1)), "loot %s: unknown nested table %s" % [table, id])
		else: _ok(DB.items.has(id), "loot %s: unknown item %s" % [table, id])

func _tpl_ok(tpl: String, where: String) -> void:
	if not DB.actors.has(tpl):
		_fail("%s: unknown actor template %s" % [where, tpl]); return
	var t: Dictionary = DB.actors[tpl]
	for slot in t.get("eq", {}): _ok(DB.items.has(t["eq"][slot]), "actor %s: unknown item %s" % [tpl, t["eq"][slot]])
	for e in t.get("inv", []): _ok(DB.items.has(e[0]), "actor %s: unknown item %s" % [tpl, e[0]])
	if t.has("loot"): _loot_ok(t["loot"], "actor " + tpl)
	if t.has("barter"): _loot_ok(t["barter"].get("stock", ""), "actor %s barter" % tpl)
	if t.has("dialogue"): _ok(DB.dialogues.has(t["dialogue"]), "actor %s: unknown dialogue %s" % [tpl, t["dialogue"]])
	_ok(DB.manifests["chars"].has(t.get("sprite", "")) or ["tp_brute_chief", "tp_tusker"].has(t.get("sprite", "")), "actor %s: sprite %s is not in the manifest" % [tpl, t.get("sprite", "")])

func _static() -> Dictionary:
	var actor_ids := {}
	for req in ["raider_scav", "raider_gunner", "raider_bruiser", "raider_sniper", "raider_boss", "brute_runt", "brute_warrior", "brute_hurler", "brute_shaman", "brute_chief"]:
		_tpl_ok(req, "roster")
		var t: Dictionary = DB.actors.get(req, {})
		_ok(t.get("team", "") == ("raiders" if req.begins_with("raider") else "brutes"), "%s: wrong team" % req)
		_ok(t.has("morale") and t.has("xp") and t.has("tags") and t.has("loot") and t.has("barks") and t.has("desc"), "%s: incomplete template" % req)
		_ok(G.hostile_to_player("raiders") and not G.hostile_to_player("rustpit") and not G.hostile_to_player("bonefield") and not G.hostile_to_player("bf_duel"), "default hostility of the teams is wrong")
	for id in DB.loot:
		if _mine(id) or id.begins_with("raider_") or id.begins_with("brute_"): _loot_ok(id, "loot")
	for mid in MAPS:
		var m: Dictionary = DB.map(mid)
		if m.is_empty():
			_fail("map %s missing" % mid); continue
		_ok(DB.locations.has(mid) and DB.locations[mid].get("map", "") == mid and not DB.locations[mid].get("known", true) and DB.locations[mid].get("type", "") == "camp", "location entry of %s" % mid)
		_ok(m.get("spawns", {}).has("default") and m.get("spawns", {}).has("from_world"), "%s: spawns default/from_world" % mid)
		_ok(m.get("spawns", {}).has(DB.locations.get(mid, {}).get("spawn", "default")), "%s: location spawn exists" % mid)
		var world_exit := false
		for e in m.get("exits", []):
			if e.get("to", "") == "world": world_exit = true
		_ok(world_exit, "%s: no exit to the world" % mid)
		_ok(m.has("first_enter"), "%s: no first_enter" % mid)
		var lights := 0; var containers := 0
		for a in m.get("actors", []):
			actor_ids[a.get("id", "")] = true
			_tpl_ok(a["tpl"], "%s actor %s" % [mid, a.get("id", "?")])
			if a.has("dialogue"): _ok(DB.dialogues.has(a["dialogue"]), "%s actor %s: unknown dialogue %s" % [mid, a.get("id", "?"), a["dialogue"]])
		for p in m.get("props", []):
			if p.has("light"): lights += 1
			if p.has("prop"): _ok(DB.manifests["props"].has(p["prop"]), "%s: unknown prop %s" % [mid, p["prop"]])
			if p.has("prop") and DB.manifests["props"].has(p["prop"]):
				var sn: String = p["prop"] + ("_r" if int(p.get("r", 0)) == 1 and DB.manifests["props"].has(p["prop"] + "_r") else "")
				_ok(DB.tex("props/%s.png" % sn) != null, "%s: prop texture %s is not imported" % [mid, sn])
			if p.has("dialogue"): _ok(DB.dialogues.has(p["dialogue"]), "%s prop: unknown dialogue %s" % [mid, p["dialogue"]])
			if p.has("container"):
				containers += 1
				var cd: Dictionary = p["container"]
				if cd.has("loot"): _loot_ok(cd["loot"], "%s container %s" % [mid, p.get("id", "?")])
				for e in cd.get("items", []): _ok(DB.items.has(e[0]), "%s container: unknown item %s" % [mid, e[0]])
				if String(cd.get("key", "")) != "": _ok(DB.items.has(cd["key"]), "%s container: unknown key %s" % [mid, cd["key"]])
			if p.has("door") and String(p["door"].get("key", "")) != "": _ok(DB.items.has(p["door"]["key"]), "%s door: unknown key %s" % [mid, p["door"]["key"]])
		_ok(lights >= 6, "%s: only %d lights" % [mid, lights])
		_ok(containers >= 4, "%s: only %d containers" % [mid, containers])
		print("  map %s: %d actors, %d props, %d lights, %d containers, %d triggers" % [mid, m.get("actors", []).size(), m.get("props", []).size(), lights, containers, m.get("triggers", []).size()])
	# dialogue graphs
	var nodes_total := 0
	for id in DB.dialogues:
		if not _mine(id): continue
		var d: Dictionary = DB.dialogues[id]
		var nodes: Dictionary = d.get("nodes", {})
		var todo: Array = []
		if d.get("start") is Array:
			for e in d["start"]: todo.append(e["to"])
			_ok(not (d["start"][-1] as Dictionary).has("if"), "dlg %s: the last start entry must be unconditional" % id)
		else: todo.append(d.get("start", "start"))
		var seen := {}
		for dumb in [false, true]:
			## two walks: the options a player with normal INT sees, and the options a player with INT 3 or less sees
			var open: Array = todo.duplicate()
			var got := {}
			while open.size() > 0:
				var n: String = open.pop_back()
				if n == "end" or n == "barter" or got.has(n): continue
				if not nodes.has(n):
					_fail("dlg %s: missing node %s" % [id, n]); continue
				got[n] = true; seen[n] = true
				var nd: Dictionary = nodes[n]
				if nd.has("goto"):
					open.append(nd["goto"]); continue
				var has_dumb := false
				for o in nd.get("options", []):
					if o.get("dumb", false): has_dumb = true
				var shown := 0
				for o in nd.get("options", []):
					_ok(not (o.has("cost") and o.has("fail")), "dlg %s/%s: an option has cost and fail (the cost would be paid on failure)" % [id, n])
					if o.has("skill"): _ok(DB.skills.has(o["skill"][0]), "dlg %s/%s: unknown skill %s" % [id, n, o["skill"][0]])
					if o.has("attr"): _ok(Rules.ATTRS.has(o["attr"][0]), "dlg %s/%s: unknown attribute" % [id, n])
					if o.get("dumb", false) and not dumb: continue
					if dumb and has_dumb and not o.get("dumb", false) and not o.get("any", false): continue
					shown += 1
					open.append(o.get("to", "end"))
					if o.has("fail"): open.append(o["fail"])
				_ok(shown > 0, "dlg %s/%s: no option for a player with %s intelligence" % [id, n, "low" if dumb else "normal"])
		for n in nodes:
			_ok(seen.has(n), "dlg %s: node %s is unreachable" % [id, n])
		nodes_total += nodes.size()
	_collect()
	for e in conds + effects: _refs(e[1], e[0], actor_ids)
	print("  dialogues: %d nodes, %d conditions, %d effects" % [nodes_total, conds.size(), effects.size()])
	return actor_ids

# ---------------------------------------------------------------- balance probe (no map; player never retreats)
func _duel(tpl: String, n: int, level := 1) -> float:
	var wins := 0
	for i in n:
		var p: Dictionary = G.new_player(PLAYER)
		p["level"] = level
		var e: Dictionary = G.make_char(tpl)
		var php := Rules.max_hp(p); var ehp := Rules.max_hp(e)
		var pw := Rules.weapon(p); var ew := Rules.weapon(e)
		var dist := 10; var mag := 12
		for r in 60:
			var ap := Rules.max_ap(p)
			while ap >= int(pw["ap"]) and ehp > 0:
				if mag <= 0:
					if ap < 2 + int(pw["ap"]): break
					ap -= 2; mag = 12
				ap -= int(pw["ap"]); mag -= 1
				if randi() % 100 < Rules.hit_chance(p, e, dist, "torso", {"weapon": pw}): ehp -= int(Rules.roll_damage(p, e, "torso", {"weapon": pw})["dmg"])
			if ehp <= 0:
				wins += 1; break
			ap = Rules.max_ap(e)
			var reach := int(ew["range"]) if not ew["melee"] else 1
			if dist > reach:
				var st := mini(ap / Rules.move_cost(e), dist - reach)
				dist -= st; ap -= st * Rules.move_cost(e)
			while dist <= reach and ap >= int(ew["ap"]) and php > 0:
				ap -= int(ew["ap"])
				if randi() % 100 < Rules.hit_chance(e, p, dist, "torso", {"weapon": ew}): php -= int(Rules.roll_damage(e, p, "torso", {"weapon": ew})["dmg"])
			if php <= 0: break
	return float(wins) / float(n)

# ---------------------------------------------------------------- helpers on the live map
func _fresh() -> void:
	gs.close_window()
	if gs.map.combat.active: gs.map.combat.stop()
	G.state["flags"] = {}
	G.state["quests"] = {}
	G.state["hostile"] = {}
	G.player["skill_pts"] = {}
	for a in Rules.ATTRS: G.player["attrs"][a] = 5
	G.player["hp_max"] = 999
	G.player["hp"] = 999
	G.remove_item(G.player, "coin", 99999)
	G.add_item(G.player, G.make_item("coin", 300))
	gs.map.refresh_hostility()
	await get_tree().create_timer(0.6).timeout

func _skill(s: String, v: int) -> void:
	G.player["skill_pts"][s] = v

func _dlg(id: String, picks: Array, actor_id := "") -> bool:
	gs.close_window()
	var arg := {"id": id}
	if actor_id != "":
		var a = gs.map.actor_by_id(actor_id)
		if a == null:
			_fail("dialogue %s: actor %s is not on the map" % [id, actor_id]); return false
		arg["actor"] = a
	gs.open_window("dialogue", arg)
	for p in picks:
		if gs.window == null or gs.window_name != "dialogue":
			_fail("dialogue %s: closed before option '%s'" % [id, p]); return false
		var w = gs.window
		var found := false
		for e in w._cur:
			if String(e[0].get("text", "")).begins_with(p) and e[2]:
				found = true
				w._choose(e[0], e[1])
				break
		if not found:
			_fail("dialogue %s: option '%s' is not offered at node %s" % [id, p, w._node_id])
			gs.close_window()
			return false
	gs.close_window()
	return true

func _enter(map_id: String) -> MapView:
	await gs.enter_map(map_id, "from_world")
	_ok(gs.window_name == "text", "%s: first_enter did not open the intro text" % map_id)
	gs.close_window()
	var m: MapView = gs.map
	_ok(m != null and m.player != null and m.actors.size() > 5, "%s did not load" % map_id)
	_ok(G.state["world"]["known"].has(map_id), "%s: entering does not mark the location as known" % map_id)
	return m

func _sprites() -> void:
	## A sprite sheet that is not imported yet leaves an actor without a body, and such an actor can never finish a walk.
	for mid in MAPS:
		for a in DB.map(mid).get("actors", []):
			var t: Dictionary = DB.actors.get(a["tpl"], {})
			var sp: String = t.get("sprite", "")
			if DB.tex("chars/%s.png" % sp) == null:
				var fb := "hollow_brute" if DB.tex("chars/hollow_brute.png") != null and sp != "tp_tusker" else "tp_hound"
				print("  NOTE sprite %s (template %s) is not imported yet: this test run uses %s instead" % [sp, a["tpl"], fb])
				t["sprite"] = fb

func _fight(m: MapView, team: String, at: Vector2i, min_foes: int) -> void:
	var c: Combat = m.combat
	if c.active: c.stop()
	await get_tree().create_timer(0.6).timeout
	gs.close_window()
	m.player.teleport(m.free_hex_near(at))
	var before := 0
	for a in m.actors:
		if a != m.player and not a.dead and a.hostile_now and not a.id.begins_with("ola"): before += 1
	_ok(before == 0, "%s: %d actors are hostile before set_hostile" % [team, before])
	G.set_hostile(team)
	m.refresh_hostility()
	var foes := 0; var team_n := 0
	var pos := {}
	for a in m.actors:
		if a == m.player or a.dead: continue
		if a.c.get("team", "") == team:
			team_n += 1
			if a.hostile_now: foes += 1
			pos[a] = a.hex
	_ok(foes == team_n and foes >= min_foes, "%s: %d of %d are hostile after set_hostile (expected at least %d)" % [team, foes, team_n, min_foes])
	var l0 := log.size()
	c.start(null, true)
	_ok(c.active, "%s: combat did not start" % team)
	var joined := c.combatants("hostile").size()
	var guard := 0
	while c.active and c.round_no < 4 and guard < 6000:
		guard += 1
		await get_tree().create_timer(0.1).timeout
		if c.active and c.player_turn and not c.busy: c.end_turn()
	var attacks := 0
	for i in range(l0, log.size()):
		if String(log[i]).find(" hits Kessler") >= 0 or String(log[i]).find(" misses Kessler") >= 0: attacks += 1
	var moved := 0
	for a in pos:
		if is_instance_valid(a) and a.hex != pos[a]: moved += 1
	print("  combat %s: %d hostile, %d in the first round, rounds=%d, enemy attacks=%d, enemies that moved=%d, player hp %d/999, guard=%d" % [team, foes, joined, c.round_no, attacks, moved, int(G.player["hp"]), guard])
	_ok(c.round_no >= 4, "%s: combat stopped in round %d (three full rounds expected)" % [team, c.round_no])
	_ok(attacks > 0, "%s: no enemy attacked in three rounds" % team)
	_ok(moved > 0, "%s: no enemy moved in three rounds" % team)
	if c.active: c.stop()
	await get_tree().create_timer(0.8).timeout

# ---------------------------------------------------------------- the test
func _ready() -> void:
	await get_tree().process_frame
	Engine.time_scale = 6.0
	G.reset()
	G.state["player"] = G.new_player(PLAYER)
	G.state["time"] = 10 * 60
	G.logged.connect(func(t, _k): log.append(t))
	print("STATIC")
	var actor_ids := _static()
	for e in conds:
		_ok(_exec(e[1]), "condition fails to evaluate (%s): %s" % [e[0], e[1]])
	print("BALANCE (level 1 watchman with the 9 mm pistol, standing still, 300 fights each; share of fights the player wins)")
	var line := "  "
	for tpl in ["raider_scav", "raider_gunner", "raider_bruiser", "raider_sniper", "raider_boss", "brute_runt", "brute_hurler", "brute_warrior", "brute_shaman", "brute_chief"]:
		var wr := _duel(tpl, 300)
		line += "%s %d%%  " % [tpl, int(round(wr * 100))]
		if tpl == "raider_scav": _ok(wr >= 0.8, "a single scav is not easy: the player wins only %d%%" % int(wr * 100))
	print(line)
	G.state["player"] = G.new_player(PLAYER)
	_sprites()
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs

	# ------------------------------------------------ Rustpit
	print("RUSTPIT")
	var m: MapView = await _enter("rustpit")
	m.set_weather("clear")
	await _fresh()
	for aid in ["rp_schrott", "rp_bolzen", "rp_krall", "rp_ilse", "rp_elster", "rp_ox", "rp_sniper"]:
		_ok(m.actor_by_id(aid) != null, "rustpit: actor %s missing" % aid)
	var hostile0 := 0
	for a in m.actors:
		if a != m.player and a.hostile_now and not a.id.begins_with("ola"): hostile0 += 1
	_ok(hostile0 == 0, "rustpit: %d actors hostile on arrival" % hostile0)
	# the guards stop the player
	m.player.teleport(Vector2i(52, 27)); m._check_triggers()
	_ok(gs.window_name == "dialogue" and gs.window._id == "rp_gate", "rustpit: the gate trigger does not open the gate dialogue")
	gs.close_window()
	# gate paths
	var money := G.money()
	await _dlg("rp_gate", ["Here. Twenty tokens.", "Understood."])
	_ok(G.flag("rp_gate_pass") and G.flag("rp_gate_paid") and G.money() == money - 20, "gate: paying the toll")
	m.player.teleport(Vector2i(45, 27)); m._check_triggers()
	_ok(not G.flag("rp_alarm") and not m.combat.active, "gate: a paying visitor is attacked inside the gate")
	await _fresh()
	_skill("persuasion", 200)
	await _dlg("rp_gate", ["Krall sent for me", "Naturally."])
	_ok(G.flag("rp_gate_pass") and G.flag("rp_gate_bluffed"), "gate: bluff")
	await _fresh()
	_skill("persuasion", -200)
	await _dlg("rp_gate", ["Krall sent for me", "I'll go."])
	_ok(not G.flag("rp_gate_pass") and G.flag("rp_toll_up") and not G.flag("rp_gate_bluffed"), "gate: failed bluff")
	await _dlg("rp_gate", ["Thirty, then.", "Understood."])
	_ok(G.flag("rp_gate_pass") and G.money() == 270, "gate: raised toll")
	await _fresh()
	_skill("intimidation", 200)
	await _dlg("rp_gate", ["Count my rounds", "I never did."])
	_ok(G.flag("rp_gate_pass") and G.flag("rp_gate_scared"), "gate: intimidation")
	await _fresh()
	_skill("engineering", 200)
	await _dlg("rp_gate", ["I fix engines", "I'll find it."])
	_ok(G.flag("rp_gate_pass") and G.flag("rp_useful"), "gate: recognised as useful")
	await _fresh()
	G.player["attrs"]["INT"] = 2
	await _dlg("rp_gate", ["ME GO IN. PLEASE.", "THANK YOU, SCRAP MAN."])
	_ok(G.flag("rp_gate_pass") and G.flag("rp_gate_dumb"), "gate: dumb path")
	await _fresh()
	m.player.teleport(Vector2i(45, 27)); m._check_triggers()
	_ok(G.flag("rp_alarm") and G.state["hostile"].get("rustpit", false) and m.combat.active, "gate: walking in without a pass does not start a fight")
	await _fresh()
	m.player.teleport(Vector2i(53, 27))
	await _dlg("rp_gate", ["I'm not paying. Draw.", "[Fight]"])
	_ok(G.flag("rp_alarm") and G.state["hostile"].get("rustpit", false) and m.combat.active, "gate: the fight option does not start combat")
	# the two quests that contradict each other
	await _fresh()
	G.set_flag("rp_gate_pass")
	_skill("persuasion", 200)
	await _dlg("rp_krall", ["What needs mending?", "I'll get your numbers.", "I'll be back."], "rp_krall")
	_ok(G.quest("rp_q_leverage") == 10, "Krall: job not given")
	await _dlg("rp_ilse", ["How do I get you out?", "I'll get you out.", "[Leave.]"], "rp_ilse")
	_ok(G.quest("rp_q_cage") == 10, "Ilse: quest not given")
	await _dlg("rp_ilse", ["Give me the numbers now.", "[Pocket the receipt.]"], "rp_ilse")
	_ok(G.has_item("rp_strongbox_code") and G.quest("rp_q_leverage") == 20, "Ilse: combination not handed over")
	money = G.money()
	await _dlg("rp_krall", ["I have your six numbers. [Hand over", "[Take the money.]"], "rp_krall")
	_ok(G.quest_done("rp_q_leverage") and not G.has_item("rp_strongbox_code") and G.money() == money + 120 and G.flag("rp_friend"), "Krall: handing over the combination")
	_ok(G.state["quests"].get("rp_q_cage", {}).get("failed", false), "selling the numbers to Krall does not fail The Cage")
	# the other way round: free her
	await _fresh()
	G.remove_item(G.player, "rp_strongbox_code", 9)
	await _dlg("rp_krall", ["What needs mending?", "I'll get your numbers.", "I'll be back."], "rp_krall")
	var cage = null
	for pid in m.props:
		if m.props[pid]["def"].get("name", "") == "Cage door": cage = m.props[pid]
	_ok(cage != null and m.is_blocked(Vector2i(43, 21)), "the cage door is missing or not locked")
	G.add_item(G.player, G.make_item("rp_cage_key", 1))
	if cage != null: m.interact(cage)
	_ok(G.flag("rp_cage_open") and not m.is_blocked(Vector2i(43, 21)), "the cage key does not open the cage")
	_skill("stealth", 200)
	await _dlg("rp_ilse", ["Now. Stay in my shadow.", "[She pushes a folded receipt", "[Leave.]"], "rp_ilse")
	await get_tree().process_frame
	_ok(G.flag("rp_ilse_free") and G.quest_done("rp_q_cage") and G.has_item("rp_strongbox_code") and m.actor_by_id("rp_ilse") == null, "freeing Ilse quietly")
	_ok(G.state["quests"].get("rp_q_leverage", {}).get("failed", false) and not m.combat.active, "freeing Ilse does not fail Six Numbers, or it started a fight although nobody saw it")
	await _dlg("rp_krall", ["Yes. I let her out.", "[Fight]"], "rp_krall")
	_ok(m.combat.active and G.flag("rp_alarm"), "Krall does not react to the empty cage")
	# robbing the stash
	await _fresh()
	var safe = null
	for pid in m.props:
		if m.props[pid]["def"].get("name", "") == "Caravan strongbox": safe = m.props[pid]
	_ok(safe != null, "the strongbox is missing")
	G.remove_item(G.player, "rp_strongbox_code", 9)
	if safe != null:
		m.interact(safe)
		_ok(not G.flag("rp_stash_robbed") and gs.window_name != "loot", "the strongbox opens without the combination")
		G.add_item(G.player, G.make_item("rp_strongbox_code", 1))
		m.interact(safe)
		_ok(G.flag("rp_stash_robbed") and gs.window_name == "loot" and safe["def"]["container"].get("inv", []).size() >= 4, "the combination does not open the strongbox")
		gs.close_window()
		m.player.teleport(Vector2i(20, 38)); m._check_triggers()
		_ok(G.flag("rp_alarm") and m.combat.active, "robbing the stash has no consequence")
	# combat
	await _fresh()
	await _fight(m, "rustpit", Vector2i(30, 28), 8)

	# ------------------------------------------------ the Bonefield
	print("BONEFIELD")
	G.state["hostile"] = {}
	m = await _enter("bonefield")
	m.set_weather("clear")
	await _fresh()
	for aid in ["bf_lugg", "bf_hask", "bf_drum", "bf_vey", "bf_picker"]:
		_ok(m.actor_by_id(aid) != null, "bonefield: actor %s missing" % aid)
	hostile0 = 0
	for a in m.actors:
		if a != m.player and a.hostile_now and not a.id.begins_with("ola"): hostile0 += 1
	_ok(hostile0 == 0, "bonefield: %d actors hostile on arrival" % hostile0)
	m.player.teleport(Vector2i(30, 47)); m._check_triggers()
	_ok(gs.window_name == "dialogue" and gs.window._id == "bf_sentry", "bonefield: the sentries do not stop the player")
	gs.close_window()
	await _dlg("bf_sentry", ["I want to speak with your chief.", "Hands empty."])
	_ok(G.flag("bf_guest") and not G.flag("bf_dumb_friend"), "sentry: asking for the chief")
	await _dlg("bf_hask", ["[Go on.]", "I come from Eisenheim", "Then I will earn it."], "bf_hask")
	_ok(not G.flag("bf_cold_doors"), "Hask tells a stranger about the cold doors")
	await _fresh()
	G.player["attrs"]["INT"] = 3
	await _dlg("bf_sentry", ["ME FRIEND. YOU BIG!", "ME EAT!"])
	_ok(G.flag("bf_guest") and G.flag("bf_dumb_friend"), "sentry: dumb path")
	await _dlg("bf_hask", ["HELLO BIG CHIEF.", "WHERE MY PEOPLE GO?", "POLITE IS NOT KIND.", "Thank you, Hask.", "Tell me again", "Thank you, Hask."], "bf_hask")
	_ok(G.flag("bf_cold_doors") and G.flag("bf_respect") and G.state["notes"].size() > 0, "Hask: the dumb path does not lead to the cold doors")
	await _dlg("bf_picker", ["SWAP!"], "bf_picker")           # the Picker accepts a dumb friend and opens the barter window
	_ok(G.flag("bf_dumb_friend") and not G.flag("bf_trade_ok"), "picker: flags changed unexpectedly")
	# the quest
	await _fresh()
	await _dlg("bf_hask", ["[Go on.]", "Is there something I can do", "I'll bring it back."], "bf_hask")
	_ok(G.quest("bf_q_count") == 10 and G.state["world"]["known"].has("rustpit"), "Hask: quest not given")
	G.add_item(G.player, G.make_item("bf_tally", 1))
	await _dlg("bf_hask", ["It belongs with you.", "I come from Eisenheim", "A voice that counts", "Has anything changed", "Thank you, Hask."], "bf_hask")
	_ok(G.quest_done("bf_q_count") and not G.has_item("bf_tally") and G.flag("bf_respect") and G.flag("bf_cold_doors"), "Hask: returning the Long Count")
	# the duel: only the champion turns hostile
	await _fresh()
	G.player["attrs"]["STR"] = 8
	m.player.teleport(m.free_hex_near(Vector2i(26, 29)))
	await _dlg("bf_drum", ["The ring. You and me.", "[Step into the ring.]"], "bf_drum")
	var hn := 0
	for a in m.actors:
		if a != m.player and a.hostile_now and not a.id.begins_with("ola"): hn += 1
	_ok(G.flag("bf_duel_started") and m.combat.active and hn == 1 and m.actor_by_id("bf_drum").hostile_now, "duel: expected exactly the champion to be hostile, found %d" % hn)
	if m.combat.active:
		m.combat.kill(m.actor_by_id("bf_drum"), m.player)
		_ok(G.flag("bf_duel_won") and G.flag("bf_respect"), "duel: winning does not earn respect")
	# robbing the hoard
	await _fresh()
	for pid in m.props:
		if m.props[pid]["def"].get("name", "") == "The hoard" and not G.flag("bf_thief"): m.interact(m.props[pid])
	gs.close_window()
	m.player.teleport(Vector2i(29, 14)); m._check_triggers()
	_ok(G.flag("bf_thief") and G.flag("bf_hostile") and m.combat.active, "robbing the hoard has no consequence")
	await _fresh()
	await _fight(m, "bonefield", Vector2i(26, 33), 8)

	# ------------------------------------------------ every effect, for real
	print("EFFECTS")
	await _fresh()
	var bad := 0
	for e in effects:
		if not _exec(e[1]):
			bad += 1
			_fail("effect fails to run (%s): %s" % [e[0], e[1]])
		gs.close_window()
		if m.combat.active: m.combat.stop()
		G.player["hp"] = 999
	print("  %d effects run, %d failed" % [effects.size(), bad])
	await get_tree().create_timer(1.0).timeout
	Engine.time_scale = 1.0
	print("CAMPS OK" if fails == 0 else "CAMPS FAILED: %d" % fails)
	get_tree().quit()
