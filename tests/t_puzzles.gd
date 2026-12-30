extends Node
## Environmental puzzles (agent A19): scripts/systems/puzzles.gd, map extension "puzzles", windows "terminal" and "keypad".
##   TEST_TIMEOUT=400 tools/run_tests.sh t_puzzles
## 1 rules of every kind on fixture definitions (no map)   2 the hand-made chain on e2_b1, played with a plain character
## 3 the other ways through the chain   4 saving, loading, coming back   5 decorate() on a fixture level built here (not by
## DunGen): many seeds and themes, then generated levels are entered and every puzzle is solved in the running game
## 6 the windows without an argument. The last line names the result.
const Puzzles := preload("res://scripts/systems/puzzles.gd")
const SLOT := "t_a19_puzzles"
const THEMES := ["bunker", "cave", "mine", "sewer", "metro", "lab", "factory", "crypt"]

var main
var gs: GameScreen
var m: MapView
var fails: Array = []
var notes: Array = []
var checks := 0
var _drop := false

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails.append(what)
		print("  FAIL ", what)
	return cond

# ------------------------------------------------------------------ helpers
func _new_game(mods: Dictionary = {}) -> void:
	G.reset()
	var ch := {"name": "Tester"}
	ch.merge(mods, true)
	G.state["player"] = G.new_player(ch)
	G.state["time"] = 9 * 60
	_drop = true

func _skill(id: String, v: int) -> void:
	G.player["skill_pts"][id] = v - Rules.skill_base(G.player, id) - (20 if (G.player.get("tags", []) as Array).has(id) else 0)

func _heal() -> void:
	G.player["hp"] = Rules.max_hp(G.player)

func _enter(map_id: String, spawn: String) -> void:
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	if _drop and gs.map != null:
		gs.close_window()
		gs.map.queue_free()
		gs.map = null
		m = null
		await get_tree().process_frame
	_drop = false
	await gs.enter_map(map_id, spawn)
	for i in 4: await get_tree().process_frame
	m = gs.map
	_calm()

func _calm() -> void:
	if gs.window != null: gs.close_window()
	if gs.map != null: gs.map.paused = true

func _prop(key: String) -> Variant:
	if m.props.has(key): return m.props[key]
	for pid in m.props:
		if String(m.props[pid]["def"].get("name", "")) == key: return m.props[pid]
	return null

func _reachable(key: String) -> bool:
	## Can the player get next to this prop (or onto it) from where they stand?
	var p = _prop(key)
	if p == null: return false
	var cand: Array = (p["tiles"] as Array).duplicate()
	if cand.is_empty(): cand = [Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))]
	for t in cand:
		if MapView.hex_dist(m.player.hex, t) <= 1: return true
		if not m.find_path(m.player.hex, t, m.player, 1).is_empty(): return true
	return false

func _path_to(t: Vector2i) -> bool:
	return m.player.hex == t or not m.find_path(m.player.hex, t, m.player, 0).is_empty()

func _use(key: String) -> bool:
	var p = _prop(key)
	if not ok(p != null, "%s: prop %s exists" % [m.id, key]): return false
	m.interact(p)
	return true

func _win(name: String) -> bool:
	return gs.window != null and gs.window_name == name

func _opt_ids() -> Array:
	var out: Array = []
	if gs.window != null and "options" in gs.window:
		for o in gs.window.options: out.append(String(o["id"]))
	return out

func _hack_through() -> void:
	## Plays the bus pulse game in the open terminal window with the shortest solution.
	## After a lockout the board is back at its start and the loop simply goes on (every lockout buys a pulse).
	var pid: String = gs.window.pid
	var s := Puzzles.term(pid)
	var guard := 0
	while gs.window != null and gs.window.mode == "hack" and gs.window.pid == pid and guard < 80:
		guard += 1
		var sol := Puzzles.term_solution(s["masks"], int(s["cur"]))
		if sol.is_empty(): break
		gs.window.press_line(int(sol[0]))

func _clock() -> int:
	return int(G.state["time"])

func _fx(id: String, d: Dictionary) -> void:
	DB.puzzles[id] = d

# ------------------------------------------------------------------ 1. the rules, without a map
func _t_rules() -> bool:
	print("== rules")
	_new_game()
	# --- keypad
	_fx("t_kp", {"kind": "keypad", "name": "Test pad", "code": "4071", "diag": ["computing", 40], "lock_min": 10, "clue_note": "Test pad: 4071.",
		"ways": [{"id": "pick", "label": "Pick it", "skill": ["lockpicking", 50], "item": "lockpick", "text": "Click."},
			{"id": "putty", "label": "Blow it", "take": {"blast_putty": 1}, "text": "Bang."}]})
	ok(Puzzles.keypad_len("t_kp") == 4 and not Puzzles.solved("t_kp"), "keypad: fresh state")
	_skill("computing", 10)
	var t0 := _clock()
	var r := Puzzles.keypad_enter("t_kp", "4000")
	ok(not r["ok"] and not r["locked"] and (r["marks"] as Array).is_empty(), "keypad: wrong code is rejected, no diagnostic without the skill")
	r = Puzzles.keypad_enter("t_kp", "1111")
	r = Puzzles.keypad_enter("t_kp", "2222")
	ok(r["locked"] and _clock() - t0 == 10, "keypad: third wrong code locks for 10 minutes (%d passed)" % (_clock() - t0))
	ok(int(Puzzles.st("t_kp")["fails"]) == 0 and not Puzzles.solved("t_kp"), "keypad: after the lockout the pad takes codes again")
	_skill("computing", 60)
	r = Puzzles.keypad_enter("t_kp", "4999")
	ok(r["marks"] == [true, false, false, false], "keypad: Computing marks the right digit %s" % str(r["marks"]))
	r = Puzzles.keypad_enter("t_kp", "9071")
	ok(r["marks"] == [true, true, true, true], "keypad: marks add up over attempts %s" % str(r["marks"]))
	var w := Puzzles.ways("t_kp", "")
	ok(w.size() == 2, "keypad: two other ways are offered")
	var q := Puzzles.way_req("t_kp", w[0])
	ok(not q["ok"] and String(q["why"]) != "", "keypad: picking needs skill and picks (%s)" % q["why"])
	var tw := Puzzles.take_way("t_kp", "", "pick")
	ok(tw["kind"] == "bad" and not Puzzles.solved("t_kp"), "keypad: a way whose needs are not met changes nothing")
	_skill("lockpicking", 60)
	ok(not Puzzles.way_req("t_kp", w[0])["ok"], "keypad: skill alone is not enough without the picks")
	G.give("blast_putty", 1, true)
	ok(Puzzles.way_req("t_kp", w[1])["ok"], "keypad: putty in the pack makes the second way possible")
	tw = Puzzles.take_way("t_kp", "", "putty")
	ok(Puzzles.solved("t_kp") and G.flag("pz_t_kp") and not G.has_item("blast_putty") and String(Puzzles.st("t_kp")["via"]) == "putty", "keypad: the putty way solves it and uses the putty up")
	ok(Puzzles.ways("t_kp", "").is_empty(), "keypad: nothing more is offered once it is open")
	_fx("t_kp2", {"kind": "keypad", "name": "Second pad", "code": "12"})
	ok(Puzzles.keypad_enter("t_kp2", "12")["ok"] and Puzzles.solved("t_kp2"), "keypad: the right code opens it")
	# --- terminal: every board can be cleared, the budget always leaves room
	var sizes := {}
	for dc in [10, 30, 50, 70, 90, 120]:
		for sd in 40:
			var b := Puzzles.term_make(sd * 7919 + dc, dc)
			var sol := Puzzles.term_solution(b["masks"], int(b["start"]))
			var v := int(b["start"])
			for i in sol: v ^= int(b["masks"][i])
			sizes[int(b["n"])] = true
			if not (int(b["start"]) != 0 and v == 0 and sol.size() == int(b["opt"]) and sol.size() >= 1 and (b["masks"] as Array).size() == int(b["n"])):
				ok(false, "terminal: board dc %d seed %d cannot be cleared or is trivial (%s)" % [dc, sd, str(b)])
	ok(sizes.has(4) and sizes.has(7), "terminal: boards grow with the difficulty %s" % str(sizes.keys()))
	_fx("t_term", {"kind": "terminal", "name": "Test controller", "dc": 50, "seed": 11, "lock_min": 15, "clue_note": "Test controller: the word is ASH."})
	_skill("computing", 0)
	var s := Puzzles.term("t_term")
	var opt := int(s["opt"])
	ok(int(s["left"]) == opt + 1 and not Puzzles.term_visible("t_term", 0) and not Puzzles.term_can_analyse("t_term"), "terminal: without the skill one spare pulse, hidden wiring, no analysis (left %d, shortest %d)" % [int(s["left"]), opt])
	ok(Puzzles.term_mask_text("t_term", 0).find("?") >= 0, "terminal: hidden wiring is shown as question marks")
	t0 = _clock()
	var locked := false
	var guard := 0
	while not locked and guard < 40:          # pulse one line back and forth until the watchdog trips
		guard += 1
		var pr := Puzzles.term_pulse("t_term", 0)
		locked = pr["locked"]
		if pr["solved"]: break
	ok(locked and _clock() - t0 == 15 and int(s["cur"]) == int(s["start"]) and int(s["locks"]) == 1, "terminal: the watchdog drops the session, relatches, costs 15 minutes")
	ok(int(s["left"]) == opt + 2 and Puzzles.term_visible("t_term", 0), "terminal: every lockout buys one more pulse, wiring once seen stays seen")
	ok(not Puzzles.solved("t_term"), "terminal: a lockout never solves or breaks anything")
	for line in Puzzles.term_solution(s["masks"], int(s["cur"])): Puzzles.term_pulse("t_term", int(line))
	ok(Puzzles.solved("t_term") and String(Puzzles.st("t_term")["via"]) == "hack", "terminal: the shortest solution clears the board")
	_fx("t_term2", {"kind": "terminal", "name": "Second controller", "dc": 40, "seed": 3, "clue_note": "Second controller: the word is DUST."})
	_skill("computing", 20)
	ok(Puzzles.term_visible("t_term2", 1) and not Puzzles.term_can_analyse("t_term2"), "terminal: Computing 20 below the level shows the wiring")
	_skill("computing", 40)
	var left0 := int(Puzzles.term("t_term2")["left"])
	var an := Puzzles.term_analyse("t_term2")
	ok(an["kind"] == "good" and int(Puzzles.term("t_term2")["left"]) == left0 - 1 and int(Puzzles.term("t_term2")["hint"]) >= 0, "terminal: ANALYSE costs a pulse and names a line")
	var ids: Array = []
	for x in Puzzles.ways("t_term2", ""): ids.append(x["id"])
	ok(ids.has("_login") and ids.has("_script"), "terminal: password and own routine are offered %s" % str(ids))
	ok(Puzzles.take_way("t_term2", "", "_login")["kind"] == "bad", "terminal: no password, no login")
	ok(Puzzles.take_way("t_term2", "", "_script")["kind"] == "bad", "terminal: the own routine needs Computing 65")
	Puzzles.use("t_term2", "clue")
	ok(Puzzles.known("t_term2") and (G.state["notes"] as Array).size() > 0, "terminal: the clue is noted in the journal")
	Puzzles.take_way("t_term2", "", "_login")
	ok(Puzzles.solved("t_term2"), "terminal: the password from the note opens it")
	_fx("t_term3", {"kind": "terminal", "name": "Third controller", "dc": 30, "seed": 5})
	_skill("computing", 55)
	Puzzles.take_way("t_term3", "", "_script")
	ok(Puzzles.solved("t_term3"), "terminal: Computing 25 over the level opens it without the game")
	# --- sequence
	_fx("t_seq", {"kind": "sequence", "name": "Test line", "parts": {"a": {"name": "ALPHA"}, "b": {"name": "BRAVO"}, "c": {"name": "CHARLIE"}}, "order": ["b", "c", "a"],
		"insight": {"skill": ["engineering", 40]}, "fail_do": ["hurt(2)"], "clue_note": "Test line: BRAVO, CHARLIE, ALPHA."})
	_skill("engineering", 10)
	_heal()
	var hp0 := int(G.player["hp"])
	Puzzles.use("t_seq", "b")
	ok(int(Puzzles.st("t_seq")["step"]) == 1, "sequence: the first right part holds")
	Puzzles.use("t_seq", "a")
	ok(int(Puzzles.st("t_seq")["step"]) == 0 and int(G.player["hp"]) == hp0 - 2, "sequence: a wrong part resets everything and hurts")
	ok(not Puzzles.known("t_seq"), "sequence: no insight without the skill")
	ok(Puzzles.lamp("t_seq", "b") == "red", "sequence: lamp red before")
	Puzzles.use("t_seq", "b")
	ok(Puzzles.lamp("t_seq", "b") == "green" and Puzzles.lamp("t_seq", "c") == "red", "sequence: lamps follow the steps")
	Puzzles.use("t_seq", "b")
	ok(int(Puzzles.st("t_seq")["step"]) == 1, "sequence: a part that is already set changes nothing")
	Puzzles.use("t_seq", "c"); Puzzles.use("t_seq", "a")
	ok(Puzzles.solved("t_seq"), "sequence: the right order solves it")
	_fx("t_seq2", {"kind": "sequence", "name": "Second line", "parts": {"a": "ONE", "b": "TWO"}, "order": ["a", "b"], "insight": {"skill": ["engineering", 40]}})
	_skill("engineering", 45)
	Puzzles.use("t_seq2", "b")
	ok(Puzzles.known("t_seq2") and Puzzles.order_text(Puzzles.pdef("t_seq2")) == "ONE, then TWO", "sequence: Engineering reads the order off the pipes")
	# --- power
	_fx("t_pw", {"kind": "power", "name": "Test set", "cap": 2, "goal": ["g"], "nodes": {"a": {"name": "A", "load": 1, "on": true, "fuse": true},
		"b": {"name": "B", "load": 1, "on": true, "fuse": true}, "g": {"name": "G", "load": 2, "on": false, "fuse": false}},
		"ways": [{"id": "bridge", "at": "fuses", "label": "Bridge", "take": {"wire": 1}, "effect": "fuse", "node": "g", "text": "Bridged."}]})
	var ps := Puzzles.st("t_pw")
	var pd := Puzzles.pdef("t_pw")
	Puzzles.use("t_pw", "gen")
	ok(ps["gen"] and Puzzles.power_load(pd, ps) == 2 and not Puzzles.solved("t_pw"), "power: the set runs with two units")
	Puzzles.use("t_pw", "n:g")
	ok(ps["on"]["g"] and not Puzzles.power_live(pd, ps, "g") and ps["gen"], "power: a circuit without a fuse takes no load")
	ok(Puzzles.lamp("t_pw", "n:g") == "amber" and Puzzles.lamp("t_pw", "n:a") == "green" and Puzzles.lamp("t_pw", "gen") == "green", "power: lamps")
	var pn := Puzzles.panel("t_pw", "fuses")
	var pids: Array = []
	for o in pn["options"]: pids.append(o["id"])
	ok(pids.has("pull:a") and pids.has("pull:b") and not pids.has("seat:g") and pids.has("bridge"), "power: the fuse board offers what is possible %s" % str(pids))
	Puzzles.choose("t_pw", "fuses", "pull:a")
	ok(int(ps["hand"]) == 1 and not ps["fuse"]["a"], "power: a fuse is pulled")
	ok(Puzzles.choose("t_pw", "fuses", "pull:b")["kind"] == "bad", "power: one fuse in the hand at a time")
	Puzzles.choose("t_pw", "fuses", "seat:g")
	ok(not ps["gen"] and not Puzzles.solved("t_pw") and int(ps["hand"]) == 0, "power: three units on a set for two stall it (B and G)")
	Puzzles.use("t_pw", "gen")
	ok(not ps["gen"], "power: it stalls again while the load is too high")
	Puzzles.use("t_pw", "n:b")
	Puzzles.use("t_pw", "gen")
	ok(Puzzles.solved("t_pw") and ps["gen"], "power: with B off the goal circuit is live and the puzzle is solved")
	_fx("t_pw2", pd.duplicate(true))
	G.give("wire", 1, true)
	Puzzles.choose("t_pw2", "fuses", "bridge")
	ok(Puzzles.st("t_pw2")["fuse"]["g"] and not G.has_item("wire") and not Puzzles.solved("t_pw2"), "power: wire bridges the empty holder, the load still has to fit")
	# --- plates
	_fx("t_pl", {"kind": "plates", "name": "Test plates", "plates": ["a", "b"], "need": 2,
		"ways": [{"id": "wedge", "label": "Wedge", "take": {"scrap_metal": 1}, "effect": "jam", "text": "Wedged."}]})
	ok(Puzzles.plates_down("t_pl", []).is_empty(), "plates: all up at first")
	Puzzles.plates_update("t_pl", ["a"])
	ok(not Puzzles.solved("t_pl"), "plates: one of two is not enough")
	Puzzles.use("t_pl", "w:w1")
	ok(Puzzles.carrying("t_pl") == "w1", "plates: a crate is lifted")
	Puzzles.use("t_pl", "w:w2")
	ok(Puzzles.carrying("t_pl") == "w1" and String(Puzzles.st("t_pl")["w"].get("w2", "")) == "", "plates: one crate at a time")
	Puzzles.use("t_pl", "p:b")
	ok(Puzzles.plates_down("t_pl", []) == ["b"] and Puzzles.carrying("t_pl") == "", "plates: the crate holds a plate down")
	G.give("scrap_metal", 1, true)
	Puzzles.take_way("t_pl", "panel", "wedge")
	ok(Puzzles.solved("t_pl") and Puzzles.st("t_pl")["jam"].get("a", false), "plates: the wedge takes the plate that is still up, both down solves it")
	# --- hazard with a feeder
	_fx("t_feed", {"kind": "sequence", "name": "Feeder", "parts": {"a": "A"}, "order": ["a"], "solves": ["t_haz"], "solved_text": ""})
	_fx("t_haz", {"kind": "hazard", "type": "gas", "name": "Test gas", "tiles": [[0, 0, 2, 2]], "checks": [{"needs": "t_feed", "label": "FAN", "ok": "RUNNING", "no": "NO SUPPLY"}],
		"action": "Start", "parts": {"side": {"name": "Side way", "desc": "A side way."}},
		"ways": [{"id": "damper", "label": "Crank", "attr": ["STR", 9], "text": "Open."}, {"id": "kick", "at": "side", "label": "Kick", "text": "Kicked."}]})
	ok(not Puzzles.hazard_ready(Puzzles.pdef("t_haz")) and Puzzles.lamp("t_haz", "ctl") == "red", "hazard: not ready before the feeder")
	pn = Puzzles.panel("t_haz", "ctl")
	pids = []
	for o in pn["options"]: pids.append(o["id"])
	ok(pids == ["go", "damper"] and String(pn["text"]).find("NO SUPPLY") >= 0, "hazard: control shows checks, start and the general way %s" % str(pids))
	ok(Puzzles.choose("t_haz", "ctl", "go")["kind"] == "bad" and not Puzzles.solved("t_haz"), "hazard: start is refused while a check fails")
	pn = Puzzles.panel("t_haz", "side")
	pids = []
	for o in pn["options"]: pids.append(o["id"])
	ok(pids == ["damper", "kick"] and String(pn["title"]) == "SIDE WAY" and String(pn["text"]).find("FAN") < 0, "hazard: a side part has its own text and ways %s" % str(pids))
	Puzzles.use("t_feed", "a")
	ok(Puzzles.solved("t_feed") and Puzzles.solved("t_haz") and String(Puzzles.st("t_haz")["via"]) == "chain", "hazard: the feeder solves it")
	ok(not Puzzles.masked(), "no mask worn")
	# --- a puzzle that is not in the data never blocks anything
	ok(Puzzles.gate("t_nothing_here"), "gate of an unknown puzzle lets the door through")
	Puzzles.use("t_nothing_here", "x")
	for id in ["t_kp", "t_kp2", "t_term", "t_term2", "t_term3", "t_seq", "t_seq2", "t_pw", "t_pw2", "t_pl", "t_feed", "t_haz"]: DB.puzzles.erase(id)
	return true

# ------------------------------------------------------------------ 2. the chain on e2_b1 with a plain character
const E2 := ["e2pz_power", "e2pz_valves", "e2pz_ctl", "e2pz_flood", "e2pz_paybox", "e2pz_crib"]
const E2_PROPS := ["e2pz_gen", "e2pz_brk_charger", "e2pz_brk_shop", "e2pz_brk_drain", "e2pz_fuses", "e2pz_v_discharge", "e2pz_v_suction", "e2pz_v_priming", "e2pz_console",
	"e2pz_board", "e2pz_jobcard", "e2pz_hatch", "e2pz_crib_box", "e2pz_plate_a", "e2pz_plate_b", "e2pz_w1", "e2pz_w2"]

func _t_chain() -> bool:
	print("== e2_b1 chain, plain character")
	_new_game()
	for sk in ["computing", "engineering", "lockpicking", "science", "explosives"]: ok(G.skill(sk) < 30, "plain character: %s is %d" % [sk, G.skill(sk)])
	await _enter("e2_b1", "from_top")
	var ext = m.ext.get("puzzles")
	if not ok(ext != null and ext.defs.size() == 6, "map extension loaded with the six puzzles of the map"): return false
	for id in E2: ok(ext.defs.has(id) and String(DB.puzzles[id].get("map", "")) == "e2_b1", "puzzle %s belongs to e2_b1" % id)
	for key in E2_PROPS:
		ok(_prop(key) != null and _reachable(key), "prop %s exists and can be reached from the shaft" % key)
	ok(_prop("e2pz_box") != null and not _reachable("e2pz_box"), "the strongbox stands in the water and cannot be reached")
	ok(m.is_blocked(Vector2i(35, 6)) and String(m.floor_type[m.ti(Vector2i(35, 6))]) == "water", "the basin is water")
	ok(not m.props.has("e2pz_puddle1"), "no puddles before the gallery is drained")
	ok(ext.lamps.size() >= 8, "indicator lamps are shown (%d)" % ext.lamps.size())
	var lamp_ok := true
	for l in ext.lamps:
		if l["node"].get_parent() != m._ysort or not l["node"].visible: lamp_ok = false
	var gl: Node2D = ext._lamp_nodes.get("e2pz_power/e2pz_gen")
	ok(lamp_ok and gl != null and gl.position.y > _prop("e2pz_gen")["node"].position.y and gl.position.y < m.walls[Vector2i(19, 15)]["s"].position.y,
		"lamps are sorted into the scene: in front of their prop, behind the wall in front of it")
	ok(gl != null and gl.col == ext.LAMP["red"] and gl.off.y < -60.0, "the lamp of the stopped set is red and sits above it")
	var plate = _prop("e2pz_plate_a")
	ok(plate["node"] is Sprite2D and plate["rect"].size.x > 0.0, "a pressure plate without a sprite gets a drawn one")
	ok(_reachable("Stair 2, down"), "the gallery is still a way to Stair 2")
	# the control desk before anything is done
	_use("e2pz_console")
	if not ok(_win("terminal") and gs.window.mode == "panel", "the control desk opens its panel"): return false
	ok(_opt_ids() == ["open:e2pz_ctl", "go"], "panel offers the interlock and the start %s" % str(_opt_ids()))
	gs.window.press_option("go")
	ok(not Puzzles.solved("e2pz_flood") and gs.window.last_kind == "bad", "start is refused: %s" % gs.window.last)
	gs.window.press_option("open:e2pz_ctl")
	ok(gs.window.mode == "panel" and gs.window.pid == "e2pz_flood" and gs.window.last.find("no supply") >= 0, "the interlock controller is dead without supply: %s" % gs.window.last)
	gs.window.step_back()
	ok(gs.window == null, "step back closes the panel")
	# power: start as found (2 units), overload, then the fuse swap
	_use("e2pz_gen")
	var ps := Puzzles.st("e2pz_power")
	ok(ps["gen"] and not Puzzles.solved("e2pz_power"), "standby set starts")
	ok(ext._lamp_nodes["e2pz_power/e2pz_gen"].col == ext.LAMP["green"] and ext._lamp_nodes["e2pz_power/e2pz_brk_drain"].col == ext.LAMP["red"], "lamps follow the state at once")
	_use("e2pz_brk_drain")
	ok(ps["gen"] and ps["on"]["drain"], "drain breaker on without a fuse does nothing")
	_use("e2pz_fuses")
	if not ok(_win("terminal") and gs.window.mode == "panel" and _opt_ids().has("pull:charger"), "fuse board opens %s" % str(_opt_ids())): return false
	gs.window.press_option("pull:charger")
	ok(_opt_ids().has("seat:drain") and not _opt_ids().has("pull:shop"), "with a fuse in the hand only the empty holders are offered %s" % str(_opt_ids()))
	gs.window.press_option("seat:drain")
	ok(not ps["gen"] and not Puzzles.solved("e2pz_power"), "workshop (1) + drain (2) on a set for 2: the set stalls")
	_calm()
	_use("e2pz_brk_shop")
	ok(not ps["on"]["shop"], "workshop breaker off")
	_use("e2pz_gen")
	ok(Puzzles.solved("e2pz_power") and ps["gen"], "the set carries the drain pump: power solved")
	# valves: trial and error hurts, the job card tells
	_heal()
	var hp0 := int(G.player["hp"])
	_use("e2pz_v_discharge")
	ok(int(G.player["hp"]) == hp0 - 3 and int(Puzzles.st("e2pz_valves")["step"]) == 0, "a wrong valve hammers (3 damage) and resets")
	_use("e2pz_jobcard")
	ok(_win("text") and Puzzles.known("e2pz_valves"), "the job card is read and noted")
	_calm()
	_use("e2pz_v_suction"); _use("e2pz_v_priming")
	ok(not Puzzles.solved("e2pz_valves"), "two of three")
	_use("e2pz_v_discharge")
	ok(Puzzles.solved("e2pz_valves"), "valves solved in the order of the job card")
	# interlock: the bus game through the link on the control desk
	_use("e2pz_console")
	gs.window.press_option("open:e2pz_ctl")
	if not ok(_win("terminal") and gs.window.mode == "hack" and gs.window.pid == "e2pz_ctl", "the link opens the bus game"): return false
	var s := Puzzles.term("e2pz_ctl")
	ok(int(s["n"]) == 4 and int(s["left"]) >= int(s["opt"]) + 1, "four relays, %d pulses for a shortest way of %d" % [int(s["left"]), int(s["opt"])])
	var ev := InputEventKey.new()
	ev.keycode = KEY_A
	ev.pressed = true
	var cur0 := int(s["cur"])
	gs.window._input(ev)
	ok(int(s["cur"]) == cur0 ^ int(s["masks"][0]), "key A pulses line A")
	_hack_through()
	ok(Puzzles.solved("e2pz_ctl"), "interlock released by the game")
	ok(_win("terminal") and gs.window.pid == "e2pz_flood" and gs.window.mode == "panel", "afterwards the control desk is back on screen")
	ok(_opt_ids() == ["go"], "only the start is left %s" % str(_opt_ids()))
	ok(Puzzles.lamp("e2pz_flood", "ctl") == "amber", "desk lamp amber: ready")
	gs.window.press_option("go")
	ok(Puzzles.solved("e2pz_flood") and G.flag("pz_e2pz_flood"), "the gallery is drained")
	_calm()
	ok(not m.is_blocked(Vector2i(35, 6)) and String(m.floor_type[m.ti(Vector2i(35, 6))]) == "concrete_cracked", "the basin floor is dry and open")
	ok(m.is_blocked(Vector2i(35, 5)), "the strongbox still stands where it stood")
	ok(String(m.floor_type[m.ti(Vector2i(41, 12))]) == "toxic", "the sump is not part of the drain")
	ok(_reachable("e2pz_box") and _path_to(Vector2i(30, 16)), "the strongbox and the far basin can be walked to")
	ok(m.props.has("e2pz_puddle1") and m.props.has("e2pz_puddle4"), "puddles are left behind")
	ok(_reachable("Stair 2, down"), "Stair 2 is still reachable")
	# strongbox
	_use("e2pz_box")
	if not ok(_win("keypad") and gs.window.pid == "e2pz_paybox", "the strongbox opens the keypad"): return false
	for d in ["9", "9", "9", "9"]: gs.window.press(d)
	gs.window.enter()
	ok(gs.window.status == "REJECTED" and gs.window.shown == "", "a wrong code is rejected")
	gs.window.press("1"); gs.window.clear()
	ok(gs.window.shown == "", "CLR empties the display")
	gs.window.enter()
	ok(gs.window.status_kind == "bad" and int(Puzzles.st("e2pz_paybox")["fails"]) == 1, "ENT with too few digits is no attempt")
	_use("e2pz_board")
	ok(_win("text") and Puzzles.known("e2pz_paybox") and Puzzles.known("e2pz_ctl"), "the duty board gives both clues")
	_calm()
	_use("e2pz_box")
	ok(_win("keypad") and Puzzles.clue_text("e2pz_paybox").find("gallery, stair") >= 0, "the keypad shows the note")
	var kev := InputEventKey.new()
	kev.pressed = true
	for code in [KEY_1, KEY_2, KEY_KP_6, KEY_3]:
		kev.keycode = code
		gs.window._input(kev)
	ok(gs.window.shown == "1263", "digits can be typed on the keyboard (%s)" % gs.window.shown)
	kev.keycode = KEY_ENTER
	gs.window._input(kev)
	ok(Puzzles.solved("e2pz_paybox"), "1263 opens the strongbox")
	_calm()
	var box = _prop("e2pz_box")
	ok(box["def"].get("container") is Dictionary, "the strongbox is a container now")
	_use("e2pz_box")
	ok(_win("loot") and (box["def"]["container"].get("inv", []) as Array).size() > 0, "and it holds something")
	_calm()
	# crib: one crate, one pair of boots
	ok(not (_prop("e2pz_crib_box")["def"].has("container")), "the crib is shut")
	_use("e2pz_crib_box")
	ok(_win("terminal") and gs.window.mode == "panel" and _opt_ids() == ["wedge", "trip", "pick"], "crib panel with three other ways %s" % str(_opt_ids()))
	gs.window.press_option("trip")
	ok(not Puzzles.solved("e2pz_crib") and gs.window.last.find("Engineering") >= 0, "a plain character cannot trip the linkage: %s" % gs.window.last)
	_calm()
	var crate = _prop("e2pz_w1")
	var home: Vector2i = crate["tiles"][0]
	_use("e2pz_w1")
	ok(Puzzles.carrying("e2pz_crib") == "w1" and not crate["node"].visible and not m.is_blocked(home), "the crate is lifted off the floor")
	_use("e2pz_plate_a")
	ok(crate["tiles"] == [Vector2i(6, 21)] and crate["node"].visible and m.is_blocked(Vector2i(6, 21)) and m.prop_tile.get(Vector2i(6, 21)) == crate, "and set down on treadle A")
	ok(Puzzles.plates_down("e2pz_crib", []) == ["a"] and not Puzzles.solved("e2pz_crib"), "one treadle down")
	_use("e2pz_w1")
	ok(Puzzles.carrying("e2pz_crib") == "w1" and m.prop_tile.get(Vector2i(6, 21)) == _prop("e2pz_plate_a"), "the crate can be taken off again")
	_use("e2pz_plate_a")
	m.player.teleport(Vector2i(9, 22))
	ext._check_plates()
	ok(Puzzles.solved("e2pz_crib"), "crate on A, boots on B: the bar lifts")
	ok(_prop("e2pz_crib_box")["def"].get("container") is Dictionary, "the crib is a container now")
	_use("e2pz_crib_box")
	ok(_win("loot"), "the crib can be looted")
	var has_kit := false
	for it in _prop("e2pz_crib_box")["def"]["container"].get("inv", []):
		if it["id"] == "tool_kit": has_kit = true
	ok(has_kit, "the crib holds a tool kit")
	_calm()
	for id in E2: ok(Puzzles.solved(id), "%s solved at the end of the plain run" % id)
	return true

# ------------------------------------------------------------------ 4. saving, loading, coming back
func _t_persist() -> bool:
	print("== persistence")
	var fuse_state: Dictionary = (Puzzles.st("e2pz_power")["fuse"] as Dictionary).duplicate()
	G.delete_save(SLOT)
	if not ok(G.save_game(SLOT, "", true), "the game can be saved"): return false
	# leave the map and come back
	await _enter("e2_b2", "from_b1")
	ok(m.ext.has("puzzles") and m.ext["puzzles"].defs.is_empty(), "a map without puzzles has an idle extension")
	G.puzzle("e2pz_valves", "suction")
	await _enter("e2_b1", "from_b2")
	ok(not m.is_blocked(Vector2i(35, 6)) and String(m.floor_type[m.ti(Vector2i(35, 6))]) == "concrete_cracked", "back on the map: the gallery is still dry")
	ok(m.props.has("e2pz_puddle1"), "back on the map: the puddles are built with the map")
	ok(_prop("e2pz_box")["def"].get("container") is Dictionary and _prop("e2pz_crib_box")["def"].get("container") is Dictionary, "back on the map: both boxes are still open")
	ok(_prop("e2pz_w1")["tiles"] == [Vector2i(6, 21)], "back on the map: the crate still sits on its treadle")
	# wipe everything, load
	gs.close_window()
	gs.map.queue_free()
	gs.map = null
	m = null
	await get_tree().process_frame
	G.reset()
	ok(not Puzzles.solved("e2pz_flood"), "a new game knows nothing of the old one")
	if not ok(G.load_game(SLOT), "the save loads"): return false
	for id in E2: ok(Puzzles.solved(id), "after loading: %s is solved" % id)
	ok((Puzzles.st("e2pz_power")["fuse"] as Dictionary) == fuse_state and Puzzles.st("e2pz_power")["gen"], "after loading: fuses and the running set are as they were")
	ok(int(Puzzles.term("e2pz_ctl")["n"]) == 4 and String(Puzzles.st("e2pz_flood")["via"]) == "main", "after loading: the board and how it was solved are kept")
	await gs.enter_map(String(G.state["map"]), "_saved")
	for i in 4: await get_tree().process_frame
	m = gs.map
	_calm()
	ok(m.id == "e2_b1" and not m.is_blocked(Vector2i(35, 6)), "after loading: the gallery is dry")
	ok(_prop("e2pz_box")["def"].get("container") is Dictionary and _reachable("e2pz_box"), "after loading: the strongbox is open and reachable")
	ok(m.ext["puzzles"].lamps.size() >= 8, "after loading: lamps are back")
	_use("e2pz_console")
	ok(_win("terminal") and gs.window.mode == "panel" and _opt_ids().is_empty(), "after loading: the desk has nothing left to offer")
	gs.window.press_option("go")
	_calm()
	_use("e2pz_v_suction"); _use("e2pz_gen"); _use("e2pz_brk_drain")
	ok(Puzzles.st("e2pz_power")["gen"] and Puzzles.st("e2pz_power")["on"]["drain"], "solved parts cannot be undone")
	G.delete_save(SLOT)
	return true

# ------------------------------------------------------------------ 3. the other ways
func _t_ways() -> bool:
	print("== e2_b1, other ways")
	_new_game({"attrs": {"STR": 8, "PER": 5, "END": 5, "CHA": 5, "INT": 5, "AGI": 5, "LCK": 5, "WIL": 5}})
	await _enter("e2_b1", "from_top")
	var ext = m.ext["puzzles"]
	ok(not Puzzles.solved("e2pz_flood") and m.is_blocked(Vector2i(35, 6)), "a new game starts with a flooded gallery")
	# the scour hatch: force
	_use("e2pz_hatch")
	if not ok(_win("terminal") and gs.window.mode == "panel" and _opt_ids() == ["heave", "dogs", "blast"], "the hatch offers three ways and no start button %s" % str(_opt_ids())): return false
	gs.window.press_option("heave")
	ok(not Puzzles.solved("e2pz_flood") and gs.window.last.find("Crowbar") >= 0, "strength alone does not lift it: %s" % gs.window.last)
	gs.window.press_option("blast")
	ok(not Puzzles.solved("e2pz_flood"), "no charge, no bang")
	G.give("e2_crowbar", 1, true)
	var t0 := _clock()
	gs.window.press_option("heave")
	ok(Puzzles.solved("e2pz_flood") and String(Puzzles.st("e2pz_flood")["via"]) == "heave" and _clock() - t0 == 10, "STR 8 and the fitter's crowbar open the hatch (10 minutes)")
	ok(not m.is_blocked(Vector2i(35, 6)) and not Puzzles.solved("e2pz_power") and not Puzzles.solved("e2pz_ctl"), "the gallery drains without the pump, the rest of the chain is untouched")
	_calm()
	# strongbox: force and lock
	_use("e2pz_box")
	ok(_win("keypad"), "keypad opens")
	gs.window.press_way("pick")
	ok(not Puzzles.solved("e2pz_paybox") and gs.window.last != "", "no picking without skill: %s" % gs.window.last)
	gs.window.press_way("pry")
	ok(Puzzles.solved("e2pz_paybox") and String(Puzzles.st("e2pz_paybox")["via"]) == "pry", "STR 8 and a crowbar take the lid off")
	_calm()
	# three wrong codes on a fresh pad: time, nothing worse
	G.state["flags"].erase("pz_e2pz_paybox")
	G.state["puzzles"].erase("e2pz_paybox")
	t0 = _clock()
	for i in 3: Puzzles.keypad_enter("e2pz_paybox", "0000")
	ok(_clock() - t0 == 10 and Puzzles.keypad_enter("e2pz_paybox", "1263")["ok"], "three wrong codes cost ten minutes, then the right one still works")
	# interlock: dead without supply, then password; and the jumper
	_use("e2pz_board")
	_calm()
	ok(Puzzles.take_way("e2pz_ctl", "", "_login")["kind"] == "bad" and not Puzzles.solved("e2pz_ctl"), "the password is no use on a dead controller")
	_skill("engineering", 45)
	G.give("tool_kit", 1, true)
	G.give("wire", 1, true)
	_use("e2pz_fuses")
	ok(_opt_ids().has("bridge") and _opt_ids().has("cell"), "fuse board offers wire and cell %s" % str(_opt_ids()))
	gs.window.press_option("cell")
	ok(not Puzzles.solved("e2pz_power"), "no cell in the pack")
	gs.window.press_option("bridge")
	ok(Puzzles.st("e2pz_power")["fuse"]["drain"] and not G.has_item("wire"), "wire bridges the drain holder")
	_calm()
	_use("e2pz_brk_charger"); _use("e2pz_brk_shop"); _use("e2pz_brk_drain"); _use("e2pz_gen")
	ok(Puzzles.solved("e2pz_power"), "charger and workshop off, drain on: power solved with all fuses where they were")
	_use("e2pz_console")
	ok(_opt_ids() == [], "the desk of a drained gallery offers nothing %s" % str(_opt_ids()))
	_calm()
	G.puzzle("e2pz_ctl", "")
	ok(_win("terminal") and gs.window.mode == "hack", "the controller has supply now")
	ok(_opt_ids() == ["_login", "_script", "jumper"], "three ways besides the game %s" % str(_opt_ids()))
	gs.window.press_option("_script")
	ok(not Puzzles.solved("e2pz_ctl"), "no routine without Computing 55")
	gs.window.press_option("_login")
	ok(Puzzles.solved("e2pz_ctl") and String(Puzzles.st("e2pz_ctl")["via"]) == "_login", "DRYFEET is accepted")
	_calm()
	G.state["flags"].erase("pz_e2pz_ctl")
	G.state["puzzles"].erase("e2pz_ctl")
	Puzzles.take_way("e2pz_ctl", "", "jumper")
	ok(Puzzles.solved("e2pz_ctl") and G.has_item("tool_kit"), "Engineering 45 and a tool kit jumper the interlock; the kit is kept")
	# valves: insight
	_use("e2pz_v_priming")
	ok(Puzzles.known("e2pz_valves"), "Engineering 45 reads the order off the line")
	# crib: wedge + boots, and a rat counts as weight too
	G.give("scrap_metal", 1, true)
	_use("e2pz_crib_box")
	gs.window.press_option("wedge")
	ok(Puzzles.st("e2pz_crib")["jam"].get("a", false) and not Puzzles.solved("e2pz_crib") and not G.has_item("scrap_metal"), "scrap wedges treadle A")
	_calm()
	var rat = null
	for a in m.actors:
		if a != m.player and not a.dead and String(a.id).begins_with("e2_rat_w"): rat = a
	if ok(rat != null, "a workshop rat is there"):
		rat.teleport(Vector2i(9, 22))
		ok(ext.occupied("e2pz_crib") == ["b"], "whoever stands on a treadle holds it down")
		ext._check_plates()
		ok(Puzzles.solved("e2pz_crib"), "wedge on A, a rat on B: the bar lifts")
	return true

# ------------------------------------------------------------------ 5. generated levels
func _fixture(id: String) -> Dictionary:
	## A small level in the format of the contract: entrance, corridor, hall with the way down, four dead ends with a door
	## and one without. Built here so that this test does not depend on the dungeon generator.
	var w := 34
	var h := 24
	var fl: Array = []
	var wl: Array = []
	for y in h:
		var a: Array = []
		var b: Array = []
		for x in w:
			a.append(" ")
			b.append(".")
		fl.append(a)
		wl.append(b)
	var rooms := [[2, 2, 6, 5, "entrance"], [24, 12, 8, 8, "hall"], [10, 2, 6, 5, "store"], [18, 2, 6, 5, "store"], [2, 12, 7, 7, "barracks"], [12, 12, 6, 6, "alcove"], [26, 2, 6, 5, "office"]]
	var carve := rooms.duplicate()
	carve.append([2, 8, 30, 3, "corridor"])
	for r in carve:
		for y in range(r[1], r[1] + r[3]):
			for x in range(r[0], r[0] + r[2]): fl[y][x] = "j"
	var doors := [[4, 7], [27, 11], [12, 7], [20, 7], [5, 11], [28, 7]]
	for d in doors: fl[d[1]][d[0]] = "k"
	for x in [14, 15]: fl[11][x] = "k"                # the alcove has no door
	for y in h:
		for x in w:
			if fl[y][x] != " ": continue
			var near := false
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h and fl[ny][nx] != " ": near = true
			if near: wl[y][x] = "C"
	var frows: Array = []
	var wrows: Array = []
	for y in h:
		frows.append("".join(fl[y]))
		wrows.append("".join(wl[y]))
	var props: Array = []
	for i in doors.size():
		props.append({"id": "door%d" % i, "x": doors[i][0], "y": doors[i][1], "door": {"type": "metal", "open": false}, "name": "Door"})
	props.append({"id": "stairs", "prop": "stairs_down", "x": 30, "y": 18, "flat": true, "solid": false, "to": "map:e2_b1:from_top", "name": "Stairs down"})
	props.append({"id": "lamp1", "prop": "lamp_bunker", "x": 16, "y": 8, "light": {"color": "#ffd9a0", "r": 6, "e": 1.0}})
	props.append({"id": "crate1", "prop": "crate", "x": 15, "y": 2, "container": {"loot": "crate"}, "name": "Crate"})
	var grooms: Array = []
	for r in rooms: grooms.append({"x": r[0], "y": r[1], "w": r[2], "h": r[3], "kind": r[4]})
	return {"id": id, "name": "Fixture level", "w": w, "h": h, "outdoor": false, "cutaway": "all", "ambient": [0.5, 0.5, 0.5], "dark": 6, "weather": ["clear"],
		"floor_key": {"j": "concrete", "k": "concrete_cracked"}, "floor": frows, "wall_key": {"C": "concrete"}, "walls": wrows,
		"zones": [], "props": props, "actors": [], "exits": [], "triggers": [], "spawns": {"default": [3, 3], "from_up": [3, 3], "from_down": [29, 17]},
		"gen": {"rooms": grooms, "main_path": [0, 1], "dead_ends": [2, 3, 4, 5, 6], "doors": doors}}

func _grid(def: Dictionary, shut: Dictionary) -> Dictionary:
	## Tiles that can be walked to from "from_up" (hex steps as in the game). Doors in `shut` and solid props block.
	var w := int(def["w"])
	var h := int(def["h"])
	var block := {}
	for y in h:
		for x in w:
			var ft := String(def["floor_key"].get(String(def["floor"][y])[x], ""))
			if ft == "" or ft == "water" or String(def["wall_key"].get(String(def["walls"][y])[x], "")) != "": block[Vector2i(x, y)] = true
	for pd in def["props"]:
		var t := Vector2i(int(pd["x"]), int(pd["y"]))
		if pd.has("door"):
			if shut.has(t): block[t] = true
		elif Puzzles._pd_solid(pd): block[t] = true
	var start := Vector2i(int(def["spawns"]["from_up"][0]), int(def["spawns"]["from_up"][1]))
	var seen := {start: true}
	var q: Array = [start]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for n in MapView.neighbors(c):
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h or seen.has(n) or block.has(n): continue
			seen[n] = true
			q.append(n)
	return seen

func _touch(pd: Dictionary, seen: Dictionary) -> bool:
	var t := Vector2i(int(pd["x"]), int(pd["y"]))
	if seen.has(t): return true
	for n in MapView.neighbors(t):
		if seen.has(n): return true
	return false

func _check_generated(def: Dictionary, base: Dictionary, tag: String, kinds: Dictionary) -> void:
	var pz: Dictionary = def.get("puzzles", {})
	var problems := Puzzles.check_def(def)
	ok(problems.is_empty(), "%s: check_def %s" % [tag, str(problems)])
	if not ok(not pz.is_empty(), "%s: at least one puzzle was placed" % tag): return
	var man: Dictionary = DB.manifests["props"]
	var ids := {}
	var shut := {}           # doors held by a puzzle
	var solid_at := {}
	var floor_free := _grid({"w": def["w"], "h": def["h"], "floor_key": def["floor_key"], "floor": def["floor"], "wall_key": def["wall_key"], "walls": def["walls"], "props": [], "spawns": def["spawns"]}, {})
	for pd in def["props"]:
		var id := String(pd.get("id", ""))
		var at := Vector2i(int(pd["x"]), int(pd["y"]))
		ok(floor_free.has(at), "%s: prop %s stands on floor" % [tag, id])
		if Puzzles._pd_solid(pd):
			ok(not solid_at.has(at), "%s: %s and %s stand on the same tile %s" % [tag, id, String(solid_at.get(at, "")), str(at)])
			solid_at[at] = id
		ok(id != "" and not ids.has(id), "%s: prop id '%s' is unique" % [tag, id])
		ids[id] = true
		if pd.has("prop"): ok(man.has(String(pd["prop"])), "%s: prop %s is in the manifest" % [tag, String(pd["prop"])])
		if pd.has("door") and pd["door"].has("puzzle"):
			shut[Vector2i(int(pd["x"]), int(pd["y"]))] = true
			ok(pz.has(String(pd["door"]["puzzle"])) and int(pd["door"].get("lock", 0)) > 0 and int(pd["door"]["lock"]) < 999 and String(pd["door"].get("req", "")).begins_with("puzzle_gate("), "%s: door %s is hooked to its puzzle" % [tag, id])
		for u in Puzzles._list(pd.get("use")):
			var e := Expression.new()
			ok(e.parse(String(u)) == OK and G.has_method(String(u).get_slice("(", 0)), "%s: effect parses: %s" % [tag, u])
		if pd.get("container") is Dictionary and pd["container"].has("loot"): ok(DB.loot.has(String(pd["container"]["loot"])), "%s: loot table %s" % [tag, pd["container"]["loot"]])
		if pd.get("cache") is Dictionary and pd["cache"].has("loot"): ok(DB.loot.has(String(pd["cache"]["loot"])), "%s: loot table %s" % [tag, pd["cache"]["loot"]])
	# nothing that could be reached is cut off (doors open), and every part can be used with the puzzle doors shut
	var open_now := _grid(def, {})
	var lost := 0
	for t in base:
		if not open_now.has(t):
			var covered := false
			for pd in def["props"]:
				if Vector2i(int(pd["x"]), int(pd["y"])) == t and Puzzles._pd_solid(pd): covered = true
			if not covered: lost += 1
	ok(lost == 0, "%s: %d tiles were cut off" % [tag, lost])
	var hazard_tiles := {}
	for pid in pz:
		var d: Dictionary = pz[pid]
		kinds[String(d["kind"]) + ("_" + String(d.get("type", "")) if d["kind"] == "hazard" else "")] = true
		if d["kind"] == "hazard":
			for r in d["tiles"]:
				for y in range(int(r[1]), int(r[1]) + int(r[3])):
					for x in range(int(r[0]), int(r[0]) + int(r[2])): hazard_tiles[Vector2i(x, y)] = true
		ok(String(d.get("name", "")) != "" and (d.has("solves") or String(d.get("solved_text", "")) != ""), "%s: %s has a name and says when it is solved" % [tag, pid])
		var n_ways := (d.get("ways", []) as Array).size()
		match String(d["kind"]):
			"keypad": ok(String(d.get("code", "")).length() == 4 and n_ways >= 1 and String(d.get("clue_note", "")).find(String(d["code"])) >= 0, "%s: %s has a code, a note with the code and another way" % [tag, pid])
			"terminal": ok(n_ways >= 1 and String(d.get("clue_note", "")) != "", "%s: %s has a password note and another way" % [tag, pid])
			"sequence": ok((d["order"] as Array).size() >= 3 and (n_ways >= 1 or d.has("solves")) and d.has("insight"), "%s: %s has an order, an insight and another way" % [tag, pid])
			"power": ok(n_ways >= 1 or d.has("solves"), "%s: %s has another way" % [tag, pid])
			"plates": ok(n_ways >= 2, "%s: %s has two other ways" % [tag, pid])
			"hazard": ok(n_ways >= 2 and (d["checks"] as Array).size() == 1 and pz.has(String(d["checks"][0]["needs"])), "%s: %s has a feeder and two other ways" % [tag, pid])
		for w in d.get("ways", []):
			if w.get("skill") is Array: ok(DB.skills.has(String(w["skill"][0])) and w["skill"].size() == 2 and int(w["skill"][1]) <= 100, "%s: %s way %s skill" % [tag, pid, w["id"]])
			if w.get("attr") is Array: ok(Rules.ATTRS.has(String(w["attr"][0])) and int(w["attr"][1]) <= 10, "%s: %s way %s attribute" % [tag, pid, w["id"]])
			for it in String(w.get("item", "")).split("|", false): ok(DB.items.has(it), "%s: %s way item %s" % [tag, pid, it])
			for it in w.get("take", {}): ok(DB.items.has(it), "%s: %s way uses %s" % [tag, pid, it])
	var block := shut.duplicate()
	var outside := _grid(def, block)
	var re := RegEx.new()
	re.compile("puzzle\\('([^']+)'")
	for pd in def["props"]:
		if not pd.has("use") or pd.has("door"): continue
		var mm := re.search(String(Puzzles._list(pd["use"])[0]))
		if mm == null or not pz.has(mm.get_string(1)): continue
		var t := Vector2i(int(pd["x"]), int(pd["y"]))
		if String(pd["id"]).ends_with("_cache"): continue
		var usable := false
		if outside.has(t) and not hazard_tiles.has(t): usable = true
		for n in MapView.neighbors(t):
			if outside.has(n) and not hazard_tiles.has(n): usable = true
		ok(usable, "%s: part %s at %s can be used without passing a puzzle" % [tag, pd["id"], str(t)])
	for t in [Vector2i(3, 3), Vector2i(29, 17), Vector2i(30, 19)]: ok(outside.has(t) and not hazard_tiles.has(t), "%s: the main way stays free at %s" % [tag, str(t)])

func _t_decorate() -> bool:
	print("== decorate on the fixture level")
	var base_def := _fixture("t_fix")
	var base := _grid(base_def, {})
	ok(base.size() > 250 and base.has(Vector2i(29, 17)) and base.has(Vector2i(13, 4)) and base.has(Vector2i(14, 14)), "fixture: every room is reachable (%d tiles)" % base.size())
	var kinds := {}
	var count := 0
	var total := 0
	var same := ""
	for theme in THEMES:
		for sd in 14:
			var def := _fixture("t_fix")
			var rng := RandomNumberGenerator.new()
			rng.seed = 1000 + sd * 37 + hash(theme) % 1000
			var danger := 1 + (sd % 5)
			var spec := {"id": "t_fix", "seed": int(rng.seed), "theme": theme, "w": 34, "h": 24, "danger": danger, "level": 1, "levels": 1, "name": "Fixture", "region": "", "enemies": [], "boss": ""}
			Puzzles.decorate(def, rng, spec)
			count += 1
			total += (def.get("puzzles", {}) as Dictionary).size()
			_check_generated(def, base, "%s/%d/d%d" % [theme, sd, danger], kinds)
			if theme == "bunker" and sd == 3:
				var def2 := _fixture("t_fix")
				var rng2 := RandomNumberGenerator.new()
				rng2.seed = rng.seed
				rng2.seed = 1000 + sd * 37 + hash(theme) % 1000
				Puzzles.decorate(def2, rng2, spec)
				same = "same" if JSON.stringify(def) == JSON.stringify(def2) else "different"
	ok(same == "same", "the same seed gives the same puzzles (%s)" % same)
	for k in ["keypad", "terminal", "sequence", "power", "plates", "hazard_gas", "hazard_flood"]: ok(kinds.has(k), "decorate produces kind %s" % k)
	print("  decorated %d levels, %d puzzles, kinds %s" % [count, total, str(kinds.keys())])
	# a level without gen data, without rooms, with a blocked start: nothing happens, nothing breaks
	var bare := _fixture("t_bare")
	bare.erase("gen")
	var n0: int = (bare["props"] as Array).size()
	Puzzles.decorate(bare, RandomNumberGenerator.new(), {"theme": "bunker", "danger": 3})
	ok((bare["props"] as Array).size() == n0 and not bare.has("puzzles"), "decorate leaves a level without gen data alone")
	# a level whose dead ends are all taboo (keys lie there): only a strongbox in the open, never a hooked door
	var tab := _fixture("t_tab")
	tab["gen"]["locks"] = [{"door": "door2", "x": 12, "y": 7, "kind": "key", "main": false, "room": 2}, {"door": "x", "x": 0, "y": 0, "kind": "key", "main": true, "room": 3},
		{"door": "x", "x": 0, "y": 0, "kind": "switch", "main": true, "room": 4}, {"door": "x", "x": 0, "y": 0, "kind": "key", "main": true, "room": 5}, {"door": "x", "x": 0, "y": 0, "kind": "key", "main": true, "room": 6}]
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = 5
	Puzzles.decorate(tab, rng3, {"id": "t_tab", "theme": "bunker", "danger": 2})
	var hooked := 0
	for pd in tab["props"]:
		if pd.has("door") and pd["door"].has("puzzle"): hooked += 1
	ok(hooked == 0 and (tab.get("puzzles", {}) as Dictionary).size() == 1 and String(tab["puzzles"].values()[0]["kind"]) == "keypad", "rooms that hold keys are never closed; the fallback is a strongbox (%s)" % str(tab.get("puzzles", {}).keys()))
	return true

func _solve_generated(pid: String, tag: String) -> void:
	## Solves one generated puzzle in the running game the way a player without any skill would: clue, parts, windows.
	var d := Puzzles.pdef(pid)
	var kind := String(d["kind"])
	if m.props.has(pid + "_clue"):
		ok(_reachable(pid + "_clue"), "%s: the clue of %s can be reached" % [tag, pid])
		_use(pid + "_clue")
		ok(_win("text") and Puzzles.known(pid), "%s: reading the clue of %s notes it" % [tag, pid])
		_calm()
	match kind:
		"keypad", "terminal":
			var opener := ""
			for oid in Puzzles._list(d.get("opens")): opener = String(oid)
			if not ok(opener != "" and _reachable(opener), "%s: %s has a door or box that can be reached" % [tag, pid]): return
			_use(opener)
			if not ok(_win(kind) or _win("terminal"), "%s: %s opens its window (%s)" % [tag, pid, gs.window_name]): return
			if kind == "keypad":
				ok(Puzzles.clue_text(pid).find(String(d["code"])) >= 0, "%s: the keypad shows the note with the code" % tag)
				for ch in String(d["code"]): gs.window.press(ch)
				gs.window.enter()
			else:
				ok(gs.window.mode == "hack", "%s: bus game on screen" % tag)
				var before: int = gs.window.options.size()
				ok(before >= 3, "%s: the terminal offers the password and other ways (%d)" % [tag, before])
				_hack_through()
			_calm()
		"sequence":
			for part in d["order"]:
				ok(_reachable("%s_%s" % [pid, part]), "%s: part %s of %s can be reached" % [tag, part, pid])
				_use("%s_%s" % [pid, part])
		"power":
			for part in ["gen", "a", "b", "g"]: ok(_reachable("%s_%s" % [pid, part]), "%s: %s of %s can be reached" % [tag, part, pid])
			if not Puzzles.st(pid)["fuse"]["g"]:
				if ok(m.props.has(pid + "_fuses") and _reachable(pid + "_fuses"), "%s: %s has a fuse board for the empty holder" % [tag, pid]):
					_use(pid + "_fuses")
					gs.window.press_option("pull:a")
					gs.window.press_option("seat:g")
					_calm()
			_use(pid + "_b")
			if Puzzles.st(pid)["fuse"]["a"]: _use(pid + "_a")
			_use(pid + "_g")
			_use(pid + "_gen")
		"plates":
			for i in 2:
				ok(_reachable("%s_w%d" % [pid, i]) and _reachable("%s_p%d" % [pid, i]), "%s: crate and plate %d of %s can be reached" % [tag, i, pid])
				_use("%s_w%d" % [pid, i])
				_use("%s_p%d" % [pid, i])
		"hazard":
			var feeder := String(d["checks"][0]["needs"])
			ok(_reachable(pid + "_ctl"), "%s: the control of %s can be reached" % [tag, pid])
			_use(pid + "_ctl")
			ok(_win("terminal") and gs.window.mode == "panel" and gs.window.options.size() >= 2, "%s: the control shows its panel with other ways" % tag)
			_calm()
			_solve_generated(feeder, tag)
	ok(Puzzles.solved(pid), "%s: %s (%s) is solved by a character without any skill" % [tag, pid, kind])

func _t_play_generated() -> bool:
	print("== generated levels in the running game")
	var want := {"keypad": true, "terminal": true, "sequence": true, "power": true, "plates": true, "hazard_gas": true, "hazard_flood": true}
	var played := 0
	for i in 96:
		if want.is_empty() or played >= 9: break
		var theme: String = THEMES[(i * 3) % THEMES.size()]
		var danger: int = 1 + (i * 2) % 5
		var id := "t_gen%d" % i
		var def := _fixture(id)
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + i * 131
		Puzzles.decorate(def, rng, {"id": id, "seed": int(rng.seed), "theme": theme, "danger": danger, "level": 1, "levels": 1})
		var pz: Dictionary = def.get("puzzles", {})
		var fresh := false
		for pid in pz:
			var k := String(pz[pid]["kind"]) + ("_" + String(pz[pid].get("type", "")) if pz[pid]["kind"] == "hazard" else "")
			if want.has(k): fresh = true
		if not fresh: continue
		played += 1
		var tag := "%s d%d" % [theme, danger]
		_new_game()
		G.state["maps"][id] = {"def": JSON.parse_string(JSON.stringify(def))}        # as it comes back from a save: numbers are floats
		await _enter(id, "from_up")
		if not ok(m != null and m.id == id and m.ext.has("puzzles") and m.ext["puzzles"].defs.size() == pz.size(), "%s: level loads with its %d puzzles" % [tag, pz.size()]): continue
		var ext = m.ext["puzzles"]
		ok(_reachable("stairs"), "%s: the way down is open from the start" % tag)
		# before: closed rooms are closed, hazards are what they say
		for pid in pz:
			var d: Dictionary = pz[pid]
			if d.has("solves"): continue
			for oid in Puzzles._list(d.get("opens")):
				var op = _prop(String(oid))
				if op != null and op["def"].has("door"):
					var dt := Vector2i(int(op["def"]["x"]), int(op["def"]["y"]))
					ok(m.is_blocked(dt), "%s: the door of %s is shut" % [tag, pid])
					_use(String(oid))
					ok(gs.window != null and not op["def"]["door"].get("open", false), "%s: using the door of %s shows the puzzle and leaves it shut" % [tag, pid])
					_calm()
			if d["kind"] == "hazard":
				var r: Array = d["tiles"][0]
				var inside := Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2)
				if String(d["type"]) == "flood":
					ok(not _path_to(inside) or m.prop_tile.has(inside), "%s: the flooded room cannot be entered" % tag)
				else:
					ok(ext._gas.has(inside) or m.prop_tile.has(inside), "%s: the room is full of gas" % tag)
					var spot := m.free_hex_near(inside)
					if ext._gas.has(spot):
						_heal()
						var hp0 := int(G.player["hp"])
						var back: Vector2i = m.player.hex
						m.player.teleport(spot)
						ext._on_step()
						ok(int(G.player["hp"]) == hp0 - int(d.get("dmg", 3)), "%s: a step in the gas costs %d" % [tag, int(d.get("dmg", 3))])
						G.player["eq"]["head"] = G.make_item("gasmask", 1)
						ok(Puzzles.masked(), "a gas mask on the head counts")
						hp0 = int(G.player["hp"])
						ext._on_step()
						ok(int(G.player["hp"]) == hp0, "%s: with a mask the gas costs nothing" % tag)
						G.player["eq"].erase("head")
						m.player.teleport(back)
						_calm()
		for pid in pz:
			var d: Dictionary = pz[pid]
			if d.has("solves"): continue                     # feeders are solved through their hazard
			var k := String(d["kind"]) + ("_" + String(d.get("type", "")) if d["kind"] == "hazard" else "")
			_solve_generated(pid, tag)
			want.erase(k)
			# after: the room is open, the reward can be reached
			for oid in Puzzles._list(d.get("opens")):
				var op = _prop(String(oid))
				if op == null: continue
				if op["def"].has("door"): ok(op["def"]["door"].get("open", false) and not m.is_blocked(Vector2i(int(op["def"]["x"]), int(op["def"]["y"]))), "%s: the door of %s stands open" % [tag, pid])
				else: ok(op["def"].get("container") is Dictionary, "%s: the box of %s can be opened" % [tag, pid])
			if d["kind"] == "hazard":
				var r: Array = d["tiles"][0]
				var inside := m.free_hex_near(Vector2i(int(r[0]) + int(r[2]) / 2, int(r[1]) + int(r[3]) / 2))
				ok(_path_to(inside) and not ext._gas.has(inside), "%s: the room of %s can be walked and is clean" % [tag, pid])
			if m.props.has(pid + "_cache"): ok(_reachable(pid + "_cache"), "%s: the reward of %s can be reached" % [tag, pid])
		ok(_reachable("stairs"), "%s: the way down is still open" % tag)
		# leave and come back: doors stay open
		m.store_state()
		_drop = true
		await _enter(id, "from_up")
		for pid in pz:
			for oid in Puzzles._list(pz[pid].get("opens")):
				var op = _prop(String(oid))
				if op != null and op["def"].has("door"): ok(not m.is_blocked(Vector2i(int(op["def"]["x"]), int(op["def"]["y"]))), "%s: after coming back the door of %s is not locked" % [tag, pid])
	ok(want.is_empty(), "every kind was played in a generated level (missing: %s)" % str(want.keys()))
	print("  played %d generated levels" % played)
	return true

func _t_dungen() -> void:
	## Not part of the verdict: how the real generator and this decorator get on today.
	## Only with  -- --test=t_puzzles --probe=dungen  (the test itself must not depend on the generator).
	if not OS.get_cmdline_user_args().has("--probe=dungen"): return
	if not ResourceLoader.exists("res://scripts/systems/dungen.gd"):
		notes.append("dungen.gd is not there yet; decorate was only run on the fixture level")
		return
	var dg = load("res://scripts/systems/dungen.gd")
	if dg == null:
		notes.append("dungen.gd does not load")
		return
	var made := 0
	var with_pz := 0
	var dropped := 0
	var kinds := {}
	var why := {}
	for i in 24:
		var theme: String = THEMES[i % THEMES.size()]
		Puzzles.trace = []
		var def: Dictionary = dg.build({"id": "t_dg%d" % i, "seed": 300 + i * 17, "theme": theme, "w": 52, "h": 48, "danger": 1 + i % 5, "level": 1, "levels": 2, "name": "Probe", "region": "", "enemies": [], "boss": "", "up": "world", "down": null})
		var trace: Array = Puzzles.trace
		Puzzles.trace = null
		if def.is_empty(): continue
		made += 1
		if (def.get("gen", {}).get("dropped", []) as Array).has("puzzles"): dropped += 1
		var pz: Dictionary = def.get("puzzles", {}) if def.get("puzzles") is Dictionary else {}
		if not pz.is_empty(): with_pz += 1
		var here: Array = []
		for pid in pz:
			var k := String(pz[pid]["kind"]) + ("/" + String(pz[pid].get("type", "")) if pz[pid]["kind"] == "hazard" else "") + ("(box)" if String(pid + "_box") in _ids(def) else "")
			kinds[k] = int(kinds.get(k, 0)) + 1
			here.append(k)
		for t in trace:
			var key := String(t)
			var cut := key.find(":")
			var words := key.split(" ")
			key = " ".join(words.slice(2)) if words.size() > 2 else key
			if cut >= 0: key = String(t).substr(cut + 2)
			why[key.left(34)] = int(why.get(key.left(34), 0)) + 1
		var problems := Puzzles.check_def(def)
		if not problems.is_empty(): notes.append("dungen level %d (%s): %s" % [i, theme, str(problems)])
		var res: Dictionary = dg.validate(def, true)
		print("  dungen %-8s d%d rooms %2d dead ends %2d doors %2d locks %d -> %s%s" % [theme, 1 + i % 5, (def["gen"]["rooms"] as Array).size(), (def["gen"]["dead_ends"] as Array).size(),
			(def["gen"]["doors"] as Array).size(), (def["gen"].get("locks", []) as Array).size(), str(here), "" if res["ok"] else "   STRICT VALIDATION: " + str(res["errors"][0])])
		if i < 6 and not pz.is_empty():
			# enter it and solve what is there, as in part 5b
			_new_game()
			G.state["maps"][String(def["id"])] = {"def": def}
			await _enter(String(def["id"]), "from_up")
			var before := fails.size()
			for pid in pz:
				if pz[pid].has("solves"): continue
				_free_way(def, pid)
				_solve_generated(pid, "dungen %s" % theme)
			notes.append("dungen %s level entered, %d puzzles solved in the running game, %d problems" % [theme, pz.size(), fails.size() - before])
	notes.append("dungen: %d levels built, %d with puzzles, puzzle decorator dropped by its validation %d times, kinds %s" % [made, with_pz, dropped, str(kinds)])
	notes.append("dungen: rooms passed over because: %s" % str(why))

func _ids(def: Dictionary) -> Array:
	var out: Array = []
	for pd in def.get("props", []): out.append(String(pd.get("id", "")))
	return out

func _free_way(_def: Dictionary, _pid: String) -> void:
	## The probe is about the puzzles, not about the keys of the level: every door that belongs to no puzzle is opened.
	for id in m.props:
		var pd: Dictionary = m.props[id]["def"]
		if pd.has("door") and not pd["door"].has("puzzle") and (int(pd["door"].get("lock", 0)) > 0 or String(pd["door"].get("key", "")) != ""):
			G.set_prop(String(id), "lock", 0)
			pd["door"]["key"] = ""
			m._door_state(m.props[id])

# ------------------------------------------------------------------ 6. windows without an argument
func _t_windows() -> bool:
	print("== windows")
	_new_game()
	await _enter("e2_b1", "from_top")
	G.ctx.erase("pz")
	gs.open_window("terminal")
	ok(_win("terminal") and gs.window.mode == "idle", "terminal without an argument shows the idle screen")
	gs.window.press_line(0); gs.window.press_analyse(); gs.window.press_option("go")
	gs.window.step_back()
	ok(gs.window == null, "its button closes it")
	gs.open_window("keypad")
	ok(_win("keypad") and gs.window.pid == "", "keypad without an argument is a dead pad")
	for k in ["1", "2", "3", "4", "CLR", "5", "ENT"]: gs.window._key(k)
	ok(gs.window.status == "NO SUPPLY" and gs.window.shown == "", "a dead pad answers every key and opens nothing")
	gs.window.press_way("pick")
	gs.close_window()
	ok(gs.window == null, "keypad closes")
	# both windows in front of a real puzzle: every button on screen can be pressed
	G.puzzle("e2pz_paybox", "open")
	ok(_win("keypad"), "keypad opens through the effect")
	var n := 0
	for b in gs.window.find_children("", "Button", true, false):
		if b.text == "CLOSE": continue
		b.pressed.emit()
		n += 1
		if gs.window == null: break
	ok(n >= 13, "keypad: %d buttons pressed without an error" % n)
	_calm()
	Puzzles.solve("e2pz_power", "test")
	G.puzzle("e2pz_ctl", "")
	ok(_win("terminal") and gs.window.mode == "hack", "terminal opens through the effect")
	n = 0
	for round in 3:
		if gs.window == null: break
		for b in gs.window.find_children("", "Button", true, false):
			if not is_instance_valid(b) or b.is_queued_for_deletion() or b.text == "CLOSE" or b.text.find("Log off") >= 0 or b.text.find("Step back") >= 0: continue
			b.pressed.emit()
			n += 1
			break
	ok(n == 3 and gs.window != null, "terminal: buttons pressed, the window rebuilt itself each time")
	_calm()
	return true

# ------------------------------------------------------------------ pictures (not part of the test run)
func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _snap(path: String, at: Vector2i, zoom: float) -> void:
	if at.x >= 0:
		m.player.teleport(m.free_hex_near(at))
		m._update_cutaway()
		m._center_cam(true)
	m.cam.zoom = Vector2.ONE * zoom
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(1.2).timeout
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _shots(dir: String) -> void:
	## xvfb-run -a -s "-screen 0 1600x900x24" ~/tools/godot --path . --rendering-driver opengl3 --resolution 1600x900 -- --test=t_puzzles --shot=/tmp/a19
	_new_game()
	G.state["time"] = 12 * 60
	await _enter("e2_b1", "from_top")
	await _snap(dir + "/1_hall.png", Vector2i(23, 10), 1.0)
	await _snap(dir + "/2_gallery_flooded.png", Vector2i(33, 9), 0.8)
	Puzzles.solve("e2pz_power", "shot")
	G.puzzle("e2pz_ctl", "")
	gs.window.press_line(1)
	await _snap(dir + "/3_terminal.png", Vector2i(-1, -1), 0.8)
	_calm()
	Puzzles.solve("e2pz_valves", "shot"); Puzzles.solve("e2pz_ctl", "shot"); Puzzles.solve("e2pz_flood", "shot")
	await get_tree().create_timer(3.2).timeout
	await _snap(dir + "/4_gallery_drained.png", Vector2i(33, 9), 0.8)
	_use("e2pz_board"); _calm()
	_use("e2pz_box")
	for d in ["1", "2", "6"]: gs.window.press(d)
	await _snap(dir + "/5_keypad.png", Vector2i(-1, -1), 0.8)
	_calm()
	# a generated level with plates, gas and a flooded room, seen from above
	for i in 400:
		var def := _fixture("t_shot")
		var rng := RandomNumberGenerator.new()
		rng.seed = 5000 + i
		Puzzles.decorate(def, rng, {"id": "t_shot", "theme": ["mine", "sewer", "crypt", "factory"][i % 4], "danger": 5})
		var kinds := {}
		for pid in def.get("puzzles", {}): kinds[String(def["puzzles"][pid]["kind"]) + String(def["puzzles"][pid].get("type", ""))] = true
		if kinds.has("plates") and (kinds.has("hazardgas") or kinds.has("hazardflood")) and kinds.size() >= 4:
			print("SHOT level seed ", rng.seed, " ", kinds.keys())
			_new_game()
			G.state["time"] = 12 * 60
			G.state["maps"]["t_shot"] = {"def": def}
			await _enter("t_shot", "from_up")
			await _snap(dir + "/6_generated.png", Vector2i(16, 9), 0.62)
			break

func _ready() -> void:
	await get_tree().process_frame
	if _arg("shot") != "":
		await _shots(_arg("shot"))
		get_tree().quit()
		return
	G.delete_save(SLOT)
	# a script error ends a part silently, so every part reports that it reached its end
	ok(_t_rules() == true, "part 1 (rules) ran to its end")
	ok(await _t_chain() == true, "part 2 (chain) ran to its end")
	ok(await _t_persist() == true, "part 4 (persistence) ran to its end")
	ok(await _t_ways() == true, "part 3 (other ways) ran to its end")
	ok(_t_decorate() == true, "part 5a (decorate) ran to its end")
	ok(await _t_play_generated() == true, "part 5b (generated levels played) ran to its end")
	ok(await _t_windows() == true, "part 6 (windows) ran to its end")
	await _t_dungen()
	G.delete_save(SLOT)
	for id in DB.puzzles.keys():
		if String(id).begins_with("t_"): DB.puzzles.erase(id)
	for n in notes: print("NOTE ", n)
	print("%d checks, %d failed" % [checks, fails.size()])
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty(): print("PUZZLES OK")
	get_tree().quit()
