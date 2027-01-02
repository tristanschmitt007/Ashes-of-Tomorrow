extends Node
## Boss encounters (A25), headless:
##   timeout 400 godot --headless --path . -- --test=t_boss [--only=fights,alts,lairs,world] [--boss=<tpl>] [--speed=10]
## One picture of a running fight (xvfb):  ... -- --test=t_boss --only=fights --boss=boss_foreman --shot=/tmp/a25/fight.png
## fights: every boss is fought to its death on a bare arena (the way a generated lair places it: actor + fixtures).
##         Checked for each: bar, every special announced at least one full player turn ahead, marked hexes,
##         stepping out of the marked hexes means not being hit, phases, helpers, death effects.
## alts:   every other resolution (talk, trick, disable, bypass) through the dialogue data and the fixtures.
## lairs:  the hand-made lairs (map, boss, fixtures, route from the entrance) and the fight in the real room.
var main
var gs: GameScreen
var m: MapView
var c: Combat
var p: Actor
var bx                                  # scripts/world/ext/boss.gd of the current map
var lg: Array = []
var fails: Array = []
var checks := 0
var _n := 0
var _tells: Array = []                  # [{a, id, kind, hexes, pturn, round, logs}]
var _resolves: Array = []
var _phases: Array = []
var _settled: Array = []
var _pturns := 0
var _shot := ""
var _played := 0                        # player turns the test really played

const BOSSES := ["boss_foreman", "boss_hollow_king", "boss_mother", "boss_commander", "boss_choir", "boss_glass_walker",
	"boss_war_walker", "boss_surveyor", "e2_warden", "brute_chief",
	"hollow_alderman", "glass_walker", "brute_headsman", "spore_shambler"]      # (the last four are ordinary enemies with one announced special)
const LAIRS := {"kladivo_works": "boss_foreman", "hollow_court": "boss_hollow_king", "mutterschacht": "boss_mother", "fallen_star": "boss_surveyor",
	"kantorei": "boss_choir", "spiegelgrund": "boss_glass_walker", "s_fort_letzte_wacht_L5": "boss_commander"}      # (the last: a hand-made level under generated ones)

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("    FAIL: ", what)

func logs(sub: String) -> int:
	var n := 0
	for l in lg:
		if String(l).find(sub) >= 0: n += 1
	return n

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func until(cond: Callable, max_s := 60.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func my_turn(max_s := 120.0) -> bool:
	return await until(func(): return not c.active or (c.player_turn and not c.busy), max_s)

# ---------------------------------------------------------------- setup
func _arena_def(id: String, actors: Array) -> Dictionary:
	var w := 34
	var h := 24
	var fl: Array = []
	var wl: Array = []
	for y in h:
		var a := ""
		var b := ""
		for x in w:
			var edge := x == 0 or y == 0 or x == w - 1 or y == h - 1
			a += "j"
			b += "K" if edge else "."
		fl.append(a)
		wl.append(b)
	return {"id": id, "name": "Proving Floor", "w": w, "h": h, "outdoor": false, "cutaway": "all", "region": "iron_basin", "weather": ["clear"],
		"ambient": [0.5, 0.5, 0.5], "floor_key": {"j": "concrete"}, "floor": fl, "wall_key": {"K": "bunker"}, "walls": wl,
		"zones": [], "props": [], "actors": actors, "exits": [], "spawns": {"default": [7, 12]}, "triggers": []}

func enter(map_id: String, spawn := "default") -> void:
	if c != null and is_instance_valid(c) and c.active: c.stop()
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	m = gs.map
	c = m.combat
	p = m.player
	bx = m.ext.get("boss")
	m.paused = true
	_tells.clear(); _resolves.clear(); _phases.clear(); _settled.clear()
	_pturns = 0
	_played = 0
	if bx != null:
		bx.telegraphed.connect(_on_tell)
		bx.resolved.connect(_on_resolve)
		bx.phase_changed.connect(func(a, i): _phases.append([a, i]))
		bx.settled.connect(func(a, how): _settled.append([a, how]))
	c.turn_started.connect(func(a):
		if a == p: _pturns += 1)
	await get_tree().process_frame
	await get_tree().process_frame                # deferred state application of the extension

func arena(tpl: String, extra: Array = []) -> Actor:
	_n += 1
	var id := "t_arena_%d" % _n
	var actors: Array = [{"tpl": tpl, "x": 22, "y": 12, "id": "the_boss", "face": 6}]
	actors.append_array(extra)
	G.state["maps"][id] = {"def": _arena_def(id, actors)}
	await enter(id)
	return m.actor_by_id("the_boss")

func fresh_player(dumb := false) -> void:
	G.state["flags"] = {}
	G.state["hostile"] = {}
	G.state["karma"] = 0
	G.state["time"] = 12 * 60
	G.state["companions"].clear()
	var pc: Dictionary = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["energy", "persuasion"]})
	G.state["player"] = pc
	for a in Rules.ATTRS: pc["attrs"][a] = 5
	if dumb: pc["attrs"]["INT"] = 1
	pc["mods"] = {"max_hp": 4000, "skill_energy": 160, "ap": 5}
	pc["eq"]["weapon"] = G.make_item("t_boss_gun", 1)
	pc["hp"] = Rules.max_hp(pc)
	pc["statuses"] = {}

func _on_tell(a, ab, hexes) -> void:
	_tells.append({"a": a, "id": String(ab.get("id", "")), "kind": String(ab.get("kind", "area")), "hexes": hexes.duplicate(), "pturn": _pturns, "round": c.round_no, "logs": lg.size(),
		"danger": bx.danger_hexes().duplicate(), "pending": bx.pending(a).size(), "used": false})
	if _shot != "" and _tells.size() == 2: _snap.call_deferred()
	if _arg("debug", "") != "": print("      [r%d p%d] TELL %s hexes %d, player at %s in hexes %s, player_turn %s" % [c.round_no, _pturns, ab.get("id", ""), hexes.size(), p.hex, hexes.has(p.hex), c.player_turn])

func _on_resolve(a, ab, victims) -> void:
	var id := String(ab.get("id", ""))
	var t = null
	for e in _tells:
		if e["a"] == a and e["id"] == id and not e["used"]:
			t = e
			break
	var v: Array = []
	for o in victims: v.append(o)
	_resolves.append({"a": a, "id": id, "kind": String(ab.get("kind", "area")), "tell": t, "pturn": _pturns, "round": c.round_no, "victims": v, "p_hex": p.hex})
	if t != null: t["used"] = true
	if _arg("debug", "") != "": print("      [r%d p%d] RESOLVE %s victims %d, player at %s in hexes %s" % [c.round_no, _pturns, id, v.size(), p.hex, t != null and (t["hexes"] as Array).has(p.hex)])

func _snap() -> void:
	var path := _shot
	_shot = ""
	Engine.time_scale = 1.0
	await wait(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)
	Engine.time_scale = float(_arg("speed", "10"))

func tune_gun(boss: Actor, part := 26.0) -> void:
	## The proving lance takes about a sixth of the boss per round, so that every fight lasts long enough to show its phases.
	var base := maxf(4.0, float(Rules.max_hp(boss.c)) / part)
	DB.items["t_boss_gun"]["weapon"]["dmg"] = [int(base * 0.8), int(base * 1.2)]

# ---------------------------------------------------------------- the player's side of a fight
func _attackable(t: Actor) -> bool:
	return t != null and is_instance_valid(t) and not t.dead and t.hostile_now and c.can_attack(p, t) == ""

func _pick_target(boss: Actor) -> Actor:
	if _attackable(boss): return boss
	var best: Actor = null
	for e in c.enemies_of(p):
		if not _attackable(e): continue
		if best == null or MapView.hex_dist(p.hex, e.hex) < MapView.hex_dist(p.hex, best.hex): best = e
	return best

func _step_out(boss: Actor) -> bool:
	## Leaves the marked hexes if the action points allow it. Returns false if no safe hex is in reach.
	var danger: Dictionary = bx.danger_hexes()
	if not danger.has(p.hex): return true
	var reach: Dictionary = m.reach_hexes(p, int(p.c["ap"]))
	var best := Vector2i(-1, -1)
	var best_s := 99999.0
	for h in reach:
		if danger.has(h) or m.occ.has(h): continue
		var s := float(reach[h]) * 10.0
		if boss != null and not boss.dead:
			if not m.los(h, boss.hex): s += 15.0
			s += absf(float(MapView.hex_dist(h, boss.hex)) - 7.0)
		if s < best_s:
			best_s = s
			best = h
	if best.x < 0:
		if _arg("debug", "") != "": print("      no safe hex: ap %d, reach %d, danger %d" % [int(p.c["ap"]), reach.size(), danger.size()])
		return false
	if _arg("debug", "") != "": print("      step out %s -> %s (cost %d of %d ap)" % [p.hex, best, int(reach[best]), int(p.c["ap"])])
	c.player_move(best)
	await get_tree().process_frame
	await until(func(): return not c.active or not c.player_turn or (not c.busy and not p.moving), 20.0)
	return not bx.danger_hexes().has(p.hex)

func play_turn(boss: Actor) -> void:
	if not c.active or not c.player_turn: return
	_played += 1
	if _arg("debug", "") != "": print("      [r%d p%d] PLAYER TURN at %s ap %d, in danger %s, statuses %s" % [c.round_no, _pturns, p.hex, int(p.c["ap"]), bx.danger_hexes().has(p.hex), p.c["statuses"].keys()])
	await _step_out(boss)
	for i in 8:
		if not c.active or not c.player_turn or p.dead: return
		var t := _pick_target(boss)
		if t == null:
			# out of reach or out of sight: walk toward the boss, but never into a marked hex
			if boss == null or boss.dead or i > 2: break
			var path: Array = m.find_path(p.hex, boss.hex, p, 6)
			var danger: Dictionary = bx.danger_hexes()
			var dest := p.hex
			for h in path:
				if danger.has(h): break
				dest = h
			if dest == p.hex: break
			c.player_move(dest)
			await get_tree().process_frame
			await until(func(): return not c.active or not c.player_turn or (not c.busy and not p.moving), 20.0)
			continue
		if int(p.c["ap"]) < c.attack_cost(p, false): break
		c.player_attack(t, "torso")
		await get_tree().process_frame
		await until(func(): return not c.active or not c.busy or not c.player_turn, 20.0)   # the turn ends by itself when the points are spent
	if c.active and c.player_turn:
		c.end_turn()
		await get_tree().process_frame

func fight(boss: Actor, max_rounds := 40, on_round: Callable = Callable()) -> void:
	## Plays the fight until the boss is dead, the encounter is settled, or the round limit is hit.
	var r := 0
	while r < max_rounds:
		if not await my_turn(): break
		if not c.active: break
		r += 1
		p.c["hp"] = Rules.max_hp(p.c)             # the test is about the boss, not about the player's bandages
		for s in ["stunned", "knockdown", "blind", "poisoned", "burning", "nauseous", "crippled_leg", "crippled_arm"]: p.c["statuses"].erase(s)
		if on_round.is_valid(): on_round.call(r)
		await play_turn(boss)
		if boss.dead or bx.state(boss).get("off", false):
			# the helpers that are left
			var guard := 0
			while c.active and guard < 30:
				guard += 1
				if not await my_turn(): break
				if not c.active: break
				p.c["hp"] = Rules.max_hp(p.c)
				await play_turn(null)
			break
	await until(func(): return not c.active, 10.0)

func check_fair(name: String) -> void:
	## The rule of the house, on what really happened in the fight.
	var hurt := 0
	for r in _resolves:
		var t = r["tell"]
		ok(t != null, "%s: %s happened without having been announced" % [name, r["id"]])
		if t == null: continue
		ok(int(r["pturn"]) > int(t["pturn"]), "%s: %s landed before the player had a turn after the warning (tell at player turn %d, landed at %d)" % [name, r["id"], t["pturn"], r["pturn"]])
		ok(int(r["round"]) > int(t["round"]), "%s: %s landed in the round it was announced in" % [name, r["id"]])
		for v in r["victims"]:
			if v == p:
				hurt += 1
				if _arg("debug", "") != "": print("      caught by %s at %s, told at player turn %d, landed at %d" % [r["id"], r["p_hex"], t["pturn"], r["pturn"]])
				ok((t["hexes"] as Array).has(r["p_hex"]), "%s: %s hit the player outside the marked hexes" % [name, r["id"]])
		if ["area", "line", "nova", "blink", "hazard"].has(r["kind"]) and not (t["hexes"] as Array).has(r["p_hex"]):
			ok(not (r["victims"] as Array).has(p), "%s: %s hit the player who had left the marked hexes" % [name, r["id"]])
	for t in _tells:
		ok(int(t["pending"]) > 0, "%s: %s announced but nothing pending" % [name, t["id"]])
		if t["kind"] != "heal": ok(not (t["hexes"] as Array).is_empty(), "%s: %s announced without marked hexes" % [name, t["id"]])
		if ["area", "line", "nova", "blink", "hazard"].has(t["kind"]):
			var all := true
			for h in t["hexes"]:
				if not (t["danger"] as Dictionary).has(h): all = false
			ok(all, "%s: %s marked hexes are missing from danger_hexes()" % [name, t["id"]])
	print("    %s: %d announcements, %d resolutions, player caught %d times" % [name, _tells.size(), _resolves.size(), hurt])
	if _arg("debug", "") != "":
		for l in lg:
			if String(l).find("loses the turn") >= 0 or String(l).find("Kessler is") >= 0: print("      LOG ", l)

# ---------------------------------------------------------------- dialogue data walker (the window is another agent's)
func talk(id: String, picks: Array) -> String:
	## Walks a dialogue the way the window does: start rule, option conditions, skill and attribute checks, effects.
	var d: Dictionary = DB.dialogues.get(id, {})
	if d.is_empty(): return "!no dialogue " + id
	var node := ""
	for s in d["start"]:
		if not s.has("if") or G.eval(s["if"]):
			node = String(s["to"])
			break
	if d["nodes"][node].has("do"): G.run(d["nodes"][node]["do"])
	var dumb := G.attr("INT") <= 3
	for pick in picks:
		var found := false
		for o in d["nodes"][node]["options"]:
			if String(o["text"]).find(String(pick)) < 0: continue
			if o.has("if") and not G.eval(o["if"]): continue
			if o.get("dumb", false) != dumb and not o.get("any", false): continue
			found = true
			var passes := true
			if o.has("skill") and G.skill(o["skill"][0]) < int(o["skill"][1]): passes = false
			if o.has("attr") and G.attr(o["attr"][0]) < int(o["attr"][1]): passes = false
			if passes:
				if o.has("do"): G.run(o["do"])
				node = String(o["to"])
			else:
				if o.has("fail_do"): G.run(o["fail_do"])
				node = String(o.get("fail", "end"))
			break
		if not found: return "!no option '%s' at %s" % [pick, node]
		if node == "end": break
		if not d["nodes"].has(node): return "!no node " + node
		if d["nodes"][node].has("do"): G.run(d["nodes"][node]["do"])
	return node

func dialogue_sane(id: String) -> void:
	## Every node can be left by everybody (clever or dumb) and every target exists.
	var d: Dictionary = DB.dialogues.get(id, {})
	ok(not d.is_empty(), "dialogue %s exists" % id)
	for nid in d.get("nodes", {}):
		var n: Dictionary = d["nodes"][nid]
		var out_smart := false
		var out_dumb := false
		for o in n.get("options", []):
			var to := String(o.get("to", ""))
			ok(to == "end" or d["nodes"].has(to), "%s/%s: target '%s' exists" % [id, nid, to])
			if o.has("fail"): ok(d["nodes"].has(String(o["fail"])), "%s/%s: fail target exists" % [id, nid])
			if o.has("if") or o.has("skill") or o.has("attr"): continue
			if o.get("any", false) or not o.get("dumb", false): out_smart = true
			if o.get("any", false) or o.get("dumb", false): out_dumb = true
		ok(out_smart and out_dumb, "%s/%s: has an unconditional way on for clever and for dumb characters" % [id, nid])

func use_fixture(pid: String, expect_req: bool) -> bool:
	## Uses a prop the way a click does: req, then use. Returns whether it was used.
	if not m.props.has(pid): return false
	var pd: Dictionary = m.props[pid]["def"]
	var can: bool = not pd.has("req") or G.eval(pd["req"])
	ok(can == expect_req, "fixture %s: req is %s" % [pid, expect_req])
	if not can: return false
	G.run(pd["use"])
	await get_tree().process_frame
	await get_tree().process_frame
	return true

func settle_frames() -> void:
	for i in 4: await get_tree().process_frame

# ---------------------------------------------------------------- 1. every fight to its end
func t_fights() -> void:
	var only := _arg("boss", "")
	for tpl in BOSSES:
		if only != "" and only != tpl: continue
		var t0 := Time.get_ticks_msec()
		fresh_player()
		var bd: Dictionary = DB.bosses[tpl]
		if tpl == "boss_commander" or tpl == "boss_surveyor": G.state["time"] = (3 if tpl == "boss_surveyor" else 12) * 60 + 5
		var boss: Actor = await arena(tpl)
		ok(boss != null and bx != null and bx.is_boss(boss), "%s: stands on the arena as a boss" % tpl)
		if boss == null: continue
		var name := String(boss.c["name"])
		var xp0 := int(G.player["xp"])
		tune_gun(boss, 45.0 if bx.is_lesser(boss) else 26.0)      # a slow walker needs rounds to reach the player at all
		ok(not bx.bar_visible(), "%s: no bar before the fight" % tpl)
		ok(String(boss.c.get("brain", "")) == "boss", "%s: has the boss brain" % tpl)
		# fixtures of a data-only placement
		for f in bd.get("fixtures", []):
			ok(m.props.has(String(f["id"])), "%s: fixture %s was placed" % [tpl, f["id"]])
		# guards: the first rounds run with the guard up, then the story's way to lower it
		var guard_flag: String = {"boss_choir": "kt_mast_down", "boss_glass_walker": "sg_grid_live"}.get(tpl, "")
		lg.clear()
		m.paused = false
		bx.provoke(boss)
		await until(func(): return c.active, 5.0)
		ok(c.active, "%s: the fight started" % tpl)
		await my_turn()
		if bx.is_lesser(boss):
			ok(not bx.bar_visible() and not boss.c.get("boss", false), "%s: an ordinary enemy has no boss bar" % tpl)
		else:
			ok(bx.bar_visible(), "%s: boss bar is shown" % tpl)
			ok(bx.bar_text().find(name.to_upper()) >= 0, "%s: bar names the boss (%s)" % [tpl, bx.bar_text()])
		if bd.has("intro"): ok(logs(String(bd["intro"]).substr(0, 24)) > 0, "%s: intro line in the log" % tpl)
		# ground markers: a node under the map, drawn below the actors, each marked hex a six-cornered outline centred on that hex
		var poly: PackedVector2Array = bx._marks._poly(p.hex)
		var mid := Vector2.ZERO
		for pt in poly: mid += pt / float(poly.size())
		ok(poly.size() == 6 and mid.distance_to(MapView.hex_pos(p.hex)) < 3.0, "%s: a ground marker is a hexagon centred on its hex (%s vs %s)" % [tpl, mid, MapView.hex_pos(p.hex)])
		ok(bx._marks.get_parent() == m and bx._marks.visible and bx._marks.z_index < 0, "%s: marker layer lies on the map under the actors" % tpl)
		var hp_guard := [0, 0]
		await fight(boss, 45, func(r):
			if bx.is_lesser(boss) and _tells.is_empty() and r < 25: boss.c["hp"] = Rules.max_hp(boss.c)      # a slow walker may fall before it has come near enough for its special: it gets the time
			if guard_flag != "":
				if r == 1: hp_guard[0] = int(boss.c["hp"])
				if r == 3:
					hp_guard[1] = int(boss.c["hp"])
					G.set_flag(guard_flag))
		ok(boss.dead, "%s: was killed (hp %d)" % [tpl, int(boss.c.get("hp", 0))])
		ok(not c.active, "%s: the fight is over" % tpl)
		ok(not bx.bar_visible(), "%s: bar is gone after the fight" % tpl)
		ok(int(G.player["xp"]) > xp0, "%s: experience was paid" % tpl)
		ok(not p.dead, "%s: the player lived" % tpl)
		var round_trip = JSON.parse_string(JSON.stringify(boss.c))
		ok(round_trip is Dictionary and round_trip.get("bs") is Dictionary and int(round_trip["bs"]["phase"]) == int(bx.state(boss)["phase"]), "%s: boss state survives a save (JSON round trip)" % tpl)
		var n_ph: int = bd.get("phases", []).size()
		ok(int(bx.state(boss)["phase"]) == n_ph - 1, "%s: reached the last phase (%d of %d)" % [tpl, int(bx.state(boss)["phase"]) + 1, n_ph])
		if tpl != "e2_warden": ok(_tells.size() >= 1 and (_resolves.size() >= 1 or bx.is_lesser(boss)), "%s: at least one special was announced and happened (%d, %d)" % [tpl, _tells.size(), _resolves.size()])
		for ph in bd.get("phases", []):
			if ph.has("say"): ok(logs(String(ph["say"]).substr(0, 24)) > 0, "%s: phase line '%s' in the log" % [tpl, ph["id"]])
		for t in _tells:
			var src: Array = bd.get("abilities", []) + bd.get("hazards", [])
			for ab in src:
				if String(ab["id"]) == t["id"] and ab.has("tell"):
					var head := String(ab["tell"]).split("{")[0].substr(0, 20)
					if head.length() >= 8: ok(logs(head) > 0, "%s: warning for %s is in the log" % [tpl, t["id"]])
		check_fair(tpl)
		var lost := logs("Kessler loses the turn")       # knocked down or stunned by a plain attack: no turn to play
		ok(_played >= _pturns - 1 - lost, "%s: the test played every player turn it had (%d of %d, %d lost)" % [tpl, _played, _pturns, lost])
		if guard_flag != "":
			ok(hp_guard[0] - hp_guard[1] < int(Rules.max_hp(boss.c) * 0.45), "%s: guard held while %s was not set (lost %d in two rounds)" % [tpl, guard_flag, hp_guard[0] - hp_guard[1]])
			ok(logs(String(bd["guard"][0]["say"]).substr(0, 20)) > 0, "%s: guard line in the log" % tpl)
		var summoned := 0
		for r in _resolves:
			if r["kind"] == "summon": summoned += 1
		var has_summon := false
		for ab in bd.get("abilities", []):
			if String(ab.get("kind", "")) == "summon": has_summon = true
		if has_summon: ok(summoned > 0, "%s: helpers were called" % tpl)
		for e in DB.actors[tpl].get("on_death", []):
			if String(e).begins_with("set_flag('"):
				var fl := String(e).substr(10).split("'")[0]
				ok(G.flag(fl), "%s: death set flag %s" % [tpl, fl])
		for a in m.actors:
			if a != p and not a.dead and a.hostile_now: ok(false, "%s: %s is still hostile after the end" % [tpl, a.c.get("name", "?")])
		print("  fight %-20s rounds %2d  phases %d  %.1fs" % [tpl, c.round_no, _phases.size() + 1, (Time.get_ticks_msec() - t0) / 1000.0])

# ---------------------------------------------------------------- 2. the other ways
func _alt(tpl: String, dumb := false, hour := 12) -> Actor:
	fresh_player(dumb)
	G.state["time"] = hour * 60 + 5
	var boss: Actor = await arena(tpl)
	lg.clear()
	return boss

func _peace(tpl: String, boss: Actor, how: String, what: String) -> void:
	await settle_frames()
	var st: Dictionary = bx.state(boss)
	ok(st.get("off", false) and String(st.get("how", "")) == how, "%s / %s: encounter settled as %s (%s)" % [tpl, what, how, st.get("how", "-")])
	ok(not boss.hostile_now and not c.active, "%s / %s: nobody fights" % [tpl, what])
	ok(not boss.dead, "%s / %s: the boss lives" % [tpl, what])
	m.paused = false
	p.teleport(m.free_hex_near(boss.hex + Vector2i(-2, 0)))
	bx.watch()
	await settle_frames()
	gs.close_window()
	ok(not c.active and not boss.hostile_now, "%s / %s: walking up to it afterwards starts nothing" % [tpl, what])
	m.paused = true

func t_alts() -> void:
	for id in ["boss_foreman", "boss_hollow_king", "boss_mother", "boss_commander", "boss_choir", "boss_glass_walker", "boss_surveyor"]:
		dialogue_sane(id)
	var boss: Actor
	var xp0 := 0
	# ---- Foreman: talk (work order), trick (roster, tape, dumb labourer), disable (breaker, e-stop, Arc Nerves)
	boss = await _alt("boss_foreman")
	ok(not boss.hostile_now, "foreman: not hostile before anything happened")
	p.teleport(Vector2i(14, 12))
	m.paused = false
	bx.watch()
	await settle_frames()
	ok(G.flag("boss_hailed_the_boss"), "foreman: hails the player who comes within reach")
	ok(gs.window_name == "dialogue", "foreman: the hail opens the dialogue (%s)" % gs.window_name)
	gs.close_window()
	m.paused = true
	G.give("bs_work_order", 1, true)
	xp0 = int(G.player["xp"])
	ok(talk("boss_foreman", ["Hand up the stamped work order"]) == "order", "foreman: work order is accepted")
	await _peace("boss_foreman", boss, "yield", "work order")
	ok(int(G.player["xp"]) - xp0 == 2200 and not G.has_item("bs_work_order"), "foreman: order taken, experience paid once (%d)" % (int(G.player["xp"]) - xp0))
	ok(talk("boss_foreman", ["Leave"]) == "end", "foreman: stands still afterwards")
	boss = await _alt("boss_foreman")
	G.give("bs_shift_roster", 1, true)
	ok(talk("boss_foreman", ["Show the amended shift roster", "Carry on"]) == "end" and G.flag("foreman_cleared"), "foreman: forged roster clears the player")
	p.teleport(Vector2i(19, 12))
	m.paused = false
	bx.watch()
	await settle_frames()
	ok(not c.active and not boss.hostile_now, "foreman: a cleared supervisor may cross the pouring floor")
	ok(talk("boss_foreman", ["Shift ends"]) == "stood", "foreman: the cleared supervisor ends the shift")
	await _peace("boss_foreman", boss, "yield", "roster")
	boss = await _alt("boss_foreman")
	G.give("bs_supervisor_tape", 1, true)
	ok(talk("boss_foreman", ["Play the recording", "Lower the player"]) == "stood", "foreman: the supervisor's voice works")
	await _peace("boss_foreman", boss, "yield", "tape")
	boss = await _alt("boss_foreman", true)
	ok(talk("boss_foreman", ["ME WORK HERE", "Take the broom"]) == "end" and G.flag("foreman_cleared"), "foreman: a dumb character is handed a broom and may pass")
	boss = await _alt("boss_foreman")
	ok(talk("boss_foreman", ["Inspection, from Morgenrot"]) == "lie_fail", "foreman: a weak lie fails")
	p.teleport(Vector2i(18, 12))
	m.paused = false
	bx.watch()
	await until(func(): return c.active, 3.0)
	ok(c.active and boss.hostile_now, "foreman: crossing the floor without clearance starts the fight")
	await my_turn()
	ok(not await use_fixture("kw_estop_post", false), "foreman: emergency stop needs the key")
	G.give("bs_estop_key", 1, true)
	ok(await use_fixture("kw_breaker", false) == false, "foreman: breaker needs skill, tools or strength")
	G.give("tool_kit", 1, true)
	ok(await use_fixture("kw_breaker", true), "foreman: breaker thrown")
	await settle_frames()
	ok((bx.state(boss)["no"] as Array).has("crane_slam") and logs("crane rail goes dead") > 0, "foreman: breaker takes the crane away")
	ok(await use_fixture("kw_estop_post", true), "foreman: emergency stop pressed with the key")
	await until(func(): return not c.active, 5.0)
	await _peace("boss_foreman", boss, "disable", "emergency stop")
	boss = await _alt("boss_foreman")
	G.player["muts"]["arc_nerves"] = {"active": true}
	var hp0 := int(boss.c["hp"])
	ok(talk("boss_foreman", ["Arc Nerves"]) == "end", "foreman: Arc Nerves option is offered to a carrier")
	await until(func(): return c.active, 3.0)
	await settle_frames()
	ok(c.active and int(boss.c["hp"]) < hp0 and int(bx.state(boss).get("skip", 0)) >= 1, "foreman: Arc Nerves hurts and stalls it (hp %d -> %d)" % [hp0, int(boss.c["hp"])])
	c.stop()

	# ---- Hollow King: talk (adjourn), trick (agenda), disable (drain), dumb
	boss = await _alt("boss_hollow_king", false, 12)
	G.spawn("boss_court_hollow", 20, 9, "boss_court")
	G.spawn("boss_court_hollow", 20, 15, "boss_court")
	G.player["mods"]["skill_persuasion"] = 80
	ok(talk("boss_hollow_king", ["I move that this House do now adjourn"]) == "adjourn" and G.flag("king_adjourned"), "king: a correct motion adjourns the house")
	await _peace("boss_hollow_king", boss, "yield", "adjourn")
	var left := 0
	for a in m.actors:
		if String(a.c.get("tpl", "")) == "boss_court_hollow": left += 1
	ok(left == 0, "king: the court leaves the chamber (%d left)" % left)
	boss = await _alt("boss_hollow_king")
	ok(talk("boss_hollow_king", ["I move that this House do now adjourn"]) == "out_of_order" and not G.flag("king_adjourned"), "king: a clumsy motion is out of order")
	ok(await use_fixture("hc_clerk_desk", false) == false, "king: the clerk's table needs a blank form")
	G.give("junk_forms", 1, true)
	G.player["attrs"]["INT"] = 8
	ok(await use_fixture("hc_clerk_desk", true) and G.has_item("bs_agenda"), "king: an agenda can be forged at the clerk's table")
	ok(talk("boss_hollow_king", ["Lay the amended order paper", "Wait for it"]) == "adjourn", "king: the forged agenda adjourns the house")
	await _peace("boss_hollow_king", boss, "yield", "agenda")
	boss = await _alt("boss_hollow_king", true)
	ok(talk("boss_hollow_king", ["MEETING DONE"]) == "adjourn", "king: plain speech is a motion too")
	boss = await _alt("boss_hollow_king")
	G.spawn("boss_court_hollow", 20, 9, "boss_court")
	G.player["attrs"]["STR"] = 7
	hp0 = int(boss.c["hp"])
	ok(await use_fixture("hc_pump", true), "king: chamber drained")
	await settle_frames()
	ok(int(boss.c["hp"]) < hp0 and int(bx.state(boss).get("max_sum", 9)) == 1, "king: the drained court is weaker")
	var crippled := false
	for a in m.actors:
		if String(a.c.get("tpl", "")) == "boss_court_hollow" and a.c.get("statuses", {}).has("crippled_leg"): crippled = true
	ok(crippled, "king: the court loses its footing")
	p.teleport(Vector2i(20, 12))
	m.paused = false
	bx.watch()
	await until(func(): return c.active, 3.0)
	ok(c.active, "king: coming up to the Chair unrecognised starts the fight")
	c.stop()

	# ---- Mother: talk (gift + mended line, Choir Link), trick (scent, dumb song), disable (pumps)
	boss = await _alt("boss_mother")
	G.give("gland_adrenal", 1, true); G.give("water_clean", 2, true)
	ok(talk("boss_mother", ["Set down a gland", "Wait", "you will mend it"]) == "end" and G.flag("mb_understood"), "mother: a gift makes her understood")
	ok(await use_fixture("mb_feed_line", false) == false, "mother: mending the line needs scrap and tools")
	G.give("scrap_metal", 2, true); G.give("duct_tape", 1, true)
	ok(await use_fixture("mb_feed_line", true) and G.flag("mb_lines_fixed"), "mother: feed line mended")
	ok(talk("boss_mother", ["the line is whole again"]) == "spared" and G.flag("mother_spared"), "mother: spared once the line is whole")
	ok(G.has_item("bs_cradle_graft", 2), "mother: she pays with grafts")
	await _peace("boss_mother", boss, "yield", "mended line")
	boss = await _alt("boss_mother")
	G.player["muts"]["choir_link"] = {"active": true}
	ok(talk("boss_mother", ["Choir Link"]) == "wants", "mother: Choir Link hears what she wants")
	boss = await _alt("boss_mother")
	G.give("bs_brood_scent", 1, true)
	ok(talk("boss_mother", ["Rub the brood scent", "Walk through"]) == "end" and G.flag("mb_scented"), "mother: brood scent")
	p.teleport(Vector2i(19, 12))
	m.paused = false
	bx.watch()
	await settle_frames()
	gs.close_window()
	ok(not c.active, "mother: scented, the player walks past her")
	boss = await _alt("boss_mother", true)
	ok(talk("boss_mother", ["Sing to it", "Go on humming"]) == "end" and G.flag("mb_scented"), "mother: a dumb character sings his way through")
	boss = await _alt("boss_mother")
	hp0 = int(boss.c["hp"])
	ok(await use_fixture("mb_pump", true), "mother: feed pump stopped")
	await settle_frames()
	ok(int(boss.c["hp"]) < hp0 and (bx.state(boss)["no"] as Array).has("gather") and G.karma() < 0, "mother: starved she is weaker and cannot mend, and it costs karma")

	# ---- Commander: talk (K-1), trick (forged K-1, report, dumb replacement), disable (power, medical), bypass (countersign at 06:00)
	boss = await _alt("boss_commander")
	G.spawn("boss_line_sentry", 20, 9, "boss_line")
	G.give("bs_k1_order", 1, true)
	ok(talk("boss_commander", ["Hand him Form K-1", "Twenty-one ninety-seven"]) == "relieved" and G.flag("commander_relieved"), "commander: relieved by Form K-1")
	ok(G.has_item("bs_countersign"), "commander: hands over the countersign")
	await _peace("boss_commander", boss, "yield", "K-1")
	boss = await _alt("boss_commander")
	ok(await use_fixture("lw_orderly_desk", false) == false, "commander: a K-1 cannot be typed without a form")
	G.give("junk_forms", 1, true)
	G.player["mods"]["skill_persuasion"] = 60
	ok(await use_fixture("lw_orderly_desk", true) and G.has_item("bs_k1_forged"), "commander: a doubtful K-1 can be typed")
	ok(talk("boss_commander", ["Hand him the doubtful K-1", "Late, sir"]) == "relieved", "commander: a steady liar passes the forged K-1")
	await _peace("boss_commander", boss, "yield", "forged K-1")
	boss = await _alt("boss_commander")
	G.give("bs_k1_forged", 1, true)
	ok(talk("boss_commander", ["Hand him the doubtful K-1", "Run"]) == "end", "commander: a poor liar is caught with the forged K-1")
	await until(func(): return c.active, 3.0)
	ok(c.active and boss.hostile_now, "commander: and the garrison turns out")
	c.stop()
	boss = await _alt("boss_commander")
	G.player["mods"]["skill_persuasion"] = 90
	ok(talk("boss_commander", ["The line has held"]) == "accepted" and G.flag("lw_report_accepted") and G.has_item("bs_countersign"), "commander: the false report is believed and earns the countersign")
	p.teleport(Vector2i(20, 12))
	m.paused = false
	bx.watch()
	await settle_frames()
	gs.close_window()
	ok(not c.active, "commander: the line stands easy")
	boss = await _alt("boss_commander", true)
	ok(talk("boss_commander", ["ME SOLDIER", "YES BOSS"]) == "end" and G.flag("lw_report_accepted"), "commander: a dumb character is taken on as the replacement")
	boss = await _alt("boss_commander")
	ok(await use_fixture("lw_signals_desk", false) == false, "commander: the countersign cannot be copied under his eye")
	G.state["time"] = 6 * 60 + 10
	bx._presence()
	await settle_frames()
	ok(m.actor_by_id("the_boss") == null and logs("gone up to inspect the line") > 0, "commander: inspects the line from six to eight")
	ok(await use_fixture("lw_signals_desk", true) and G.has_item("bs_countersign"), "commander: the countersign is copied while he is out")
	G.state["time"] = 8 * 60 + 10
	bx._presence()
	await settle_frames()
	boss = m.actor_by_id("the_boss")
	ok(boss != null and bx.is_boss(boss), "commander: is back at eight")
	G.player["mods"]["skill_engineering"] = 60
	G.player["mods"]["skill_medicine"] = 60
	hp0 = int(boss.c["hp"])
	ok(await use_fixture("lw_power", true) and await use_fixture("lw_medical", true), "commander: power and medical plant can be shut down")
	await settle_frames()
	ok(int(boss.c["hp"]) < hp0 and (bx.state(boss)["no"] as Array).has("fire_mission"), "commander: without power and plant he is weaker and has no fire missions")

	# ---- Choir: talk (radio, Choir Link, Quiet Mind), trick (time signal), disable (mast), bypass (03:17), dumb
	boss = await _alt("boss_choir")
	ok(talk("boss_choir", ["Hello? Can you hear me", "Think again"]) == "tuning", "choir: cannot be spoken to in plain air")
	G.give("junk_radio", 1, true)
	ok(talk("boss_choir", ["Tune the old radio", "I will take it"]) == "heard" and G.flag("choir_heard") and G.has_item("bs_petition"), "choir: heard on the emergency band, gives its petition")
	await _peace("boss_choir", boss, "yield", "petition")
	boss = await _alt("boss_choir")
	G.player["muts"]["quiet_mind"] = {"active": true}
	ok(talk("boss_choir", ["Quiet Mind"]) == "petition", "choir: Quiet Mind can listen")
	boss = await _alt("boss_choir")
	G.player["mods"]["skill_science"] = 50
	ok(await use_fixture("kt_clock", true), "choir: time signal keyed")
	await _peace("boss_choir", boss, "disable", "time signal")
	boss = await _alt("boss_choir", true)
	ok(talk("boss_choir", ["Hum along", "Go through"]) == "end" and G.flag("choir_passed_over"), "choir: has no room in a dumb character")
	boss = await _alt("boss_choir", false, 3)
	G.state["time"] = 3 * 60 + 20
	p.teleport(Vector2i(19, 12))
	m.paused = false
	bx.watch()
	await settle_frames()
	ok(not c.active and not G.flag("boss_hailed_the_boss"), "choir: silent at 03:20, the player crosses")
	G.state["time"] = 3 * 60 + 40
	bx.watch()
	await until(func(): return c.active, 3.0)
	ok(c.active, "choir: awake again at 03:40")
	c.stop()
	boss = await _alt("boss_choir")
	G.give("dynamite", 1, true)
	hp0 = int(boss.c["hp"])
	ok(await use_fixture("kt_mast", true), "choir: mast brought down")
	await settle_frames()
	ok(int(boss.c["hp"]) < hp0 and (bx.state(boss)["no"] as Array).has("crescendo"), "choir: without the mast it is smaller")

	# ---- Glass Walker: talk (call sign, relay core), trick (mirrors), disable (earth), bypass (night)
	boss = await _alt("boss_glass_walker")
	ok(talk("boss_glass_walker", ["Guess at the protocol"]) == "wrong", "walker: a wrong answer-back is not recognised")
	boss = await _alt("boss_glass_walker")
	ok(await use_fixture("sg_logbook", true) and G.flag("sg_call_sign"), "walker: the relay log gives the call")
	ok(await use_fixture("sg_core_rack", true) and G.has_item("bs_relay_core"), "walker: a live relay core is in the rack")
	ok(talk("boss_glass_walker", ["Receiving station MORGENROT LEDGER", "Not yet"]) == "end" and G.flag("walker_follows"), "walker: answers to the receiving station's call")
	await _peace("boss_glass_walker", boss, "yield", "call sign")
	ok(talk("boss_glass_walker", ["Hold out the relay core"]) == "caught" and G.flag("walker_caught") and G.has_item("bs_relay_core_full"), "walker: goes into the relay core")
	await settle_frames()
	await settle_frames()
	ok(m.actor_by_id("the_boss") == null and not G.flag("walker_dispersed"), "walker: is gone from the heath and was not dispersed")
	boss = await _alt("boss_glass_walker")
	G.player["attrs"]["PER"] = 8
	ok(await use_fixture("sg_mirror", true), "walker: mirrors set")
	await _peace("boss_glass_walker", boss, "disable", "mirrors")
	boss = await _alt("boss_glass_walker", false, 23)
	p.teleport(Vector2i(17, 12))
	m.paused = false
	G.set_flag("boss_hailed_the_boss")
	bx.watch()
	await settle_frames()
	ok(not c.active, "walker: does not hunt by night")
	G.state["time"] = 12 * 60
	bx.watch()
	await until(func(): return c.active, 3.0)
	ok(c.active, "walker: hunts by day")
	c.stop()

	# ---- Surveyor: only at the dead hour, answers once, trades for the certificate, does not answer the first blow
	fresh_player()
	G.state["time"] = 2 * 60 + 30
	boss = await arena("boss_surveyor")
	ok(m.actor_by_id("the_boss") == null, "surveyor: not there at 02:30")
	G.wait_until(3)
	await settle_frames()
	boss = m.actor_by_id("the_boss")
	ok(G.hour() == 3 and G.minute() == 0 and boss != null, "surveyor: there at 03:00 (wait_until)")
	if boss != null:
		ok(not boss.hostile_now, "surveyor: not hostile")
		ok(talk("boss_surveyor", ["Look at the small thing in its left hand", "Step back"]) == "end" and G.flag("met_surveyor"), "surveyor: answers once")
		var d: Dictionary = DB.dialogues["boss_surveyor"]
		ok(String(d["nodes"]["first"]["text"]).find("Your absence has been noted.") >= 0, "surveyor: says its one line")
		ok(talk("boss_surveyor", ["Walk away"]) == "end", "surveyor: does not answer a second time")
		G.give("death_certificate", 1, true)
		ok(talk("boss_surveyor", ["Hold out your death certificate"]) == "trade" and G.has_item("alien_emitter") and not G.has_item("death_certificate"), "surveyor: trades its instrument for the death certificate")
		await settle_frames()
		await settle_frames()
		ok(m.actor_by_id("the_boss") == null and G.flag("gone_the_boss"), "surveyor: is gone after the trade")
		G.state["time"] += 1440
		bx._presence()
		ok(m.actor_by_id("the_boss") == null, "surveyor: does not come back")
	fresh_player()
	G.state["time"] = 3 * 60 + 5
	boss = await arena("boss_surveyor")
	m.paused = false
	bx.provoke(boss)
	await my_turn()
	if int(bx.state(boss)["turn"]) == 0:              # the player acted first: strike, then look at what it does with its turn
		await play_turn(boss)
		await my_turn()
	ok(int(bx.state(boss)["turn"]) == 1 and logs("does not resist") > 0 and _tells.is_empty(), "surveyor: does not answer the first blow (turn %d, %d announcements)" % [int(bx.state(boss)["turn"]), _tells.size()])
	await play_turn(boss)
	await my_turn()
	ok(not _tells.is_empty(), "surveyor: answers the second")
	c.stop()
	G.state["time"] = 4 * 60 + 5
	bx._presence()
	await settle_frames()
	ok(m.actor_by_id("the_boss") == null, "surveyor: gone at 04:05")

# ---------------------------------------------------------------- 3. the hand-made lairs
func t_lairs() -> void:
	var only := _arg("boss", "")
	for map_id in LAIRS:
		var tpl: String = LAIRS[map_id]
		if only != "" and only != tpl: continue
		if String(map_id).begins_with("s_"):
			fresh_player()
			var S = load("res://scripts/systems/sites.gd")
			S.prepare(S.loc_of(map_id))
			for n in S.levels(S.loc_of(map_id)): S.ensure_level(S.loc_of(map_id), n + 1)
			ok(String(G.state["maps"][map_id]["def"].get("hand", "")) != "", "%s: this level is made by hand" % map_id)
		elif not DB.has_map(map_id):
			ok(false, "lair map %s exists" % map_id)
			continue
		var t0 := Time.get_ticks_msec()
		fresh_player()
		if tpl == "boss_surveyor": G.state["time"] = 3 * 60 + 5
		var under := String(map_id).begins_with("s_")
		await enter(map_id, "from_up" if under else "from_world")
		ok(bx != null, "%s: boss extension attached" % map_id)
		var boss: Actor = null
		for a in bx.bosses():
			if String(a.c.get("tpl", "")) == tpl: boss = a
		ok(boss != null, "%s: %s stands in its lair" % [map_id, tpl])
		if under:
			ok(m.props.has("dg_up") and String(m.props["dg_up"]["def"].get("to", "")).begins_with("map:%s_L" % String(map_id).rsplit("_L", true, 1)[0]), "%s: the stair leads to the level above" % map_id)
			ok(m.props.has(load("res://scripts/systems/bunkers.gd").vault_id("fort_letzte_wacht") + "_prize"), "%s: the strongroom is there" % map_id)
		else: ok(m.def.get("spawns", {}).has("from_world") and m.def.get("spawns", {}).has("default"), "%s: has the spawns default and from_world" % map_id)
		var to_world := false
		for e in m.def.get("exits", []):
			if String(e.get("to", "")) == "world": to_world = true
		if not under: ok(to_world, "%s: has an exit to the world map" % map_id)
		if not under: ok(DB.locations.has(map_id) and String(DB.bosses[tpl].get("loc", "")) == map_id, "%s: is a location and the lair named by the boss definition" % map_id)
		if boss == null: continue
		var path: Array = m.find_path(p.hex, boss.hex, p, 2)
		ok(not path.is_empty(), "%s: the boss can be reached on foot from the entrance (%d steps)" % [map_id, path.size()])
		for f in DB.bosses[tpl].get("fixtures", []):
			ok(m.props.has(String(f["id"])), "%s: fixture %s is on the map" % [map_id, f["id"]])
			if m.props.has(String(f["id"])):
				var ft: Vector2i = m.props[String(f["id"])]["tiles"][0]
				ok(not m.find_path(p.hex, ft, p, 1).is_empty(), "%s: fixture %s can be reached" % [map_id, f["id"]])
		var info: Dictionary = bx._map_info(boss)
		for e in info.get("summon", []):
			ok(not m.is_blocked(Vector2i(int(e[0]), int(e[1]))), "%s: summon point %s is free floor" % [map_id, e])
		for hz in info.get("hazards", {}):
			for e in info["hazards"][hz]:
				ok(not m.is_blocked(Vector2i(int(e[0]), int(e[1]))), "%s: hazard spot %s is free floor" % [map_id, e])
		# the fight where it really happens
		var spot := Vector2i(-1, -1)
		for h in bx._disc(boss.hex, 8, 5):
			if not m.occ.has(h) and m.los(h, boss.hex) and not m.find_path(h, boss.hex, p, 1).is_empty():
				spot = h
				break
		ok(spot.x >= 0, "%s: there is room to fight in front of the boss" % map_id)
		if spot.x < 0: continue
		p.teleport(spot)
		tune_gun(boss, 15.0)                       # the long version of each fight is in t_fights
		lg.clear()
		m.paused = false
		bx.provoke(boss)
		await until(func(): return c.active, 5.0)
		await my_turn()
		if boss.c.get("boss", false): ok(bx.bar_visible(), "%s: bar shown in the lair fight" % map_id)      # (the Hollow King is an ordinary enemy with a court, he has none)
		await fight(boss, 45)
		ok(boss.dead and not c.active, "%s: %s was killed in its lair (hp %d)" % [map_id, tpl, int(boss.c.get("hp", 0))])
		check_fair(map_id)
		print("  lair  %-20s rounds %2d  %.1fs" % [map_id, c.round_no, (Time.get_ticks_msec() - t0) / 1000.0])

func t_old_save() -> void:
	## Places that were generated before they got a map of their own: whoever was killed there stays dead, whoever was not stands there.
	var S = load("res://scripts/systems/sites.gd")
	for map_id in ["kantorei", "spiegelgrund"]:
		for dead in [false, true]:
			fresh_player()
			await enter("hollow_court", "from_world")       # (leaving a map writes it into the save)
			G.state["maps"].erase(map_id)
			var old := "s_%s" % map_id
			G.state["maps"][old] = {"visited": true, "actors": {old + "_boss": {"c": {"tpl": LAIRS[map_id], "hp": 0 if dead else 300}, "hex": [5, 5], "face": 1}}}
			ok(S.prepare(map_id) == map_id, "%s: an old save comes into the new map" % map_id)
			await enter(map_id, "from_world")
			ok(bx.bosses().any(func(a): return String(a.c.get("tpl", "")) == LAIRS[map_id]) != dead, "%s: the boss %s" % [map_id, "killed before is not back" if dead else "left alive stands there"])
			G.state["maps"].erase(old)

# ---------------------------------------------------------------- 4. the data as the world generators see it
func t_world() -> void:
	for loc in ["hollow_court", "kladivo_works", "mutterschacht", "fort_letzte_wacht", "kantorei", "spiegelgrund", "fallen_star"]:
		var found := ""
		for tpl in DB.bosses:
			if tpl is String and DB.bosses[tpl] is Dictionary and String(DB.bosses[tpl].get("loc", "")) == loc: found = tpl
		ok(found != "" and DB.actors.has(found), "location %s has a boss definition with an actor template (%s)" % [loc, found])
		ok(DB.locations.has(loc), "location %s exists" % loc)
	for tpl in DB.bosses:
		if String(tpl).begins_with("_"): continue
		var bd: Dictionary = DB.bosses[tpl]
		ok(DB.actors.has(tpl), "%s: actor template exists" % tpl)
		ok(bool(DB.actors.get(tpl, {}).get("boss", false)) != bool(bd.get("lesser", false)), "%s: template is marked boss, or the fight as an ordinary one" % tpl)
		var last := 101.0
		for ph in bd.get("phases", []):
			ok(float(ph.get("hp", 0)) < last, "%s: phase thresholds fall" % tpl)
			last = float(ph.get("hp", 0))
		var ids := {}
		for ab in bd.get("abilities", []):
			ids[String(ab["id"])] = true
			ok(["area", "line", "nova", "blink", "summon", "heal", "ext"].has(String(ab.get("kind", ""))), "%s/%s: known kind" % [tpl, ab["id"]])
			ok(ab.has("tell"), "%s/%s: has a warning text" % [tpl, ab["id"]])
			if String(ab.get("kind", "")) == "summon": ok(DB.actors.has(String(ab.get("tpl", ""))), "%s/%s: helper template exists" % [tpl, ab["id"]])
			if ab.has("status"): ok(DB.statuses.has(String(ab["status"])), "%s/%s: status exists" % [tpl, ab["id"]])
		for hz in bd.get("hazards", []):
			ids[String(hz["id"])] = true
			ok(hz.has("tell"), "%s/%s: hazard has a warning text" % [tpl, hz["id"]])
		for ph in bd.get("phases", []):
			if ph.has("declare"): ok(ids.has(String(ph["declare"])), "%s: phase %s declares a known ability" % [tpl, ph["id"]])
		for s in bd.get("states", []):
			for n in s.get("no", []): ok(ids.has(String(n)), "%s: state %s removes a known ability (%s)" % [tpl, s["id"], n])
		for f in bd.get("fixtures", []):
			ok(DB.manifests["props"].has(String(f.get("prop", ""))) or DB.props.has(String(f.get("prop", ""))), "%s: fixture %s uses a known prop (%s)" % [tpl, f["id"], f.get("prop", "")])
	ok(DB.items.has("alien_emitter") and DB.locations.has("fallen_star") and DB.locations["fallen_star"].get("hidden", false), "the hidden crash site and its weapon exist")
	ok(G.has_method("minute") and G.has_method("wait_until") and G.has_method("dismiss_team"), "script API of the boss framework exists")

func _ready() -> void:
	await get_tree().process_frame
	_shot = _arg("shot", "")
	Engine.time_scale = float(_arg("speed", "10"))
	DB.items["t_boss_gun"] = {"id": "t_boss_gun", "name": "Proving Lance", "type": "weapon", "icon": "pistol_9mm", "weight": 3, "value": 10, "desc": "Test weapon.",
		"weapon": {"skill": "energy", "dmg": [34, 50], "ap": 3, "range": 22, "dtype": "cold", "sfx": "shot_energy", "sprite": "w_rifle"}}
	G.reset()
	G.settings["combat"] = 1
	fresh_player()
	G.logged.connect(func(t, _k): lg.append(t))
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var only := _arg("only", "")
	var t0 := Time.get_ticks_msec()
	for t in ["world", "fights", "alts", "lairs", "old_save"]:
		if only != "" and not only.split(",").has(t): continue
		print("== ", t)
		await call("t_" + t)
	if c != null and is_instance_valid(c) and c.active: c.stop()
	print("checks: %d, failed: %d, %.0f s" % [checks, fails.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "" and _arg("boss", "") == "": print("BOSS OK")
	elif fails.is_empty(): print("BOSS PARTIAL RUN PASSED")
	get_tree().quit()
