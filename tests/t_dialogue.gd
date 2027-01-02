extends Node
## Dialogue system test (A27).   godot --headless --path . -- --test=t_dialogue
## Covers the dialogue window (checks with tag and outcome, a failed check costs nothing, disabled lines, the automatic
## way out, `once` per speaker in shared dialogues, greetings on later visits, the voice for INT <= 3, number keys,
## scrollback), the talk API of scripts/core/game.gd (speaker memory, region, faction standing, mutations, rumours that
## mark locations), barks, and walks every line of the sixteen generic dialogues as a rich and as a poor, slow character.
## Prints DIALOGUE OK only when everything passed.
var main
var gs: GameScreen
var _fails := 0
var _n := 0
var _cover := {}                 # dialogue id -> {node id: true} seen by the walks

const DIALOGUE := "res://scripts/ui/windows/dialogue.gd"
const GENERIC := ["generic_settler", "generic_guard", "generic_merchant", "generic_innkeeper", "generic_doctor", "generic_farmer",
	"generic_scavenger", "generic_elder", "generic_mechanic", "generic_preacher", "generic_soldier", "generic_scrapper",
	"generic_archivist", "generic_warden", "generic_caravaneer", "generic_child"]
const FACTIONS := ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]

class _Log extends Logger:
	var errors: Array = []
	var _m := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == 1: return     # warning
		_m.lock()
		errors.append("%s%s (%s:%d)" % [code, (" | " + rationale) if rationale != "" else "", file, line])
		_m.unlock()

var _log: _Log

func _check(ok: bool, what: String) -> void:
	_n += 1
	if not ok:
		_fails += 1
		print("DIALOGUE FAIL: ", what)

func _errors(where: String) -> void:
	## Script errors and push_error() since the last call count as failures (each is printed once).
	if _log.errors.is_empty(): return
	for e in _log.errors.slice(0, 6): print("DIALOGUE FAIL: error during %s: %s" % [where, e])
	_fails += _log.errors.size()
	_log.errors.clear()

# ---------------------------------------------------------------- helpers
func _speaker(id: String, dlg: String, faction := "") -> Dictionary:
	var c := {"id": id, "name": "Somebody", "dialogue": dlg, "hp": 20, "hp_max": 20}
	if faction != "": c["faction"] = faction
	return c

func _open(id: String, c = null):
	gs.close_window()
	var arg := {"id": id}
	if c != null: arg["actor"] = c
	gs.open_window("dialogue", arg)
	return gs.window if gs.window_name == "dialogue" else null

func _find(w, text: String) -> int:
	for i in w._cur.size():
		var o: Dictionary = w._cur[i][0]
		if String(o.get("text", "")).begins_with(text): return i
	return -1

func _pick(w, text: String) -> bool:
	var i := _find(w, text)
	if i < 0 or not w._cur[i][2]: return false
	w._choose(w._cur[i][0], w._cur[i][1])
	return true

func _said(w) -> String:
	var s := ""
	for e in w._log: s += String(e["text"]) + "\n"
	return s

func _money(n: int) -> void:
	G.remove_item(G.player, "coin", 9999999)
	if n > 0: G.add_item(G.player, G.make_item("coin", n))

func _clock(hour: int) -> void:
	G.state["time"] = int(G.state["time"] / 1440) * 1440 + hour * 60

func _skills(v: int) -> void:
	for s in DB.skills: G.player["skill_pts"][s] = v

func _key(w, code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	w._input(ev)

func _opening(id: String, node: String) -> Array:
	## Every wording the opening node `node` of a dialogue may use, as the window prints it.
	var out: Array = []
	var t = DB.dialogues[id]["nodes"][node].get("text", "")
	var scr = load(DIALOGUE)
	if t is Array:
		for e in t: out.append(scr.fmt(String(e if e is String else e.get("text", ""))))
	else: out.append(scr.fmt(String(t)))
	return out

func _first_line(w) -> String:
	for e in w._log:
		if String(e["k"]) == "npc": return String(e["text"])
	return ""

func _inject() -> void:
	DB.dialogues["t27"] = {"shared": true,
		"barks": ["plain bark", {"if": "flag('t27_bark')", "text": "special bark in {region}"}],
		"start": [{"if": "talks() == 0", "to": "first"}, {"if": "days_since_talk() >= 3", "to": "long"}, {"to": "again"}],
		"nodes": {
			"first": {"text": "First meeting in {region}, {name}. {Faction} rules: {rule}", "goto": "hub"},
			"again": {"text": "You again.", "goto": "hub"},
			"long": {"text": "It has been days.", "goto": "hub"},
			"hub": {"text": "", "options": [
				{"text": "Pay and persuade", "dumb_text": "ME PAY", "tag": "BRIBE", "cost": 30, "skill": ["persuasion", 90], "fail": "failed", "fail_do": ["set_flag('t27_failed')"], "to": "paid"},
				{"text": "Hard line", "skill": ["science", 95], "to": "paid"},
				{"text": "Costly", "cost": 99999, "to": "paid"},
				{"text": "Once only", "once": true, "to": "hub"},
				{"text": "Rumour", "to": "rum"},
				{"text": "Strong", "attr": ["STR", 1], "to": "paid"},
				{"text": "Bye", "to": "end"}]},
			"failed": {"text": "No.", "options": [{"text": "Back", "to": "hub"}]},
			"paid": {"text": "Yes.", "options": [{"text": "Back", "to": "hub"}]},
			"rum": {"text": "They say: {rumour}", "do": ["rumour()"], "options": [{"text": "Back", "to": "hub"}]}}}
	DB.dialogues["t27_locked"] = {"start": "locked", "nodes": {
		"locked": {"text": "Locked.", "options": [{"text": "Only the rich", "cost": 99999, "to": "end"}]}}}
	DB.dialogues["t27_plain"] = {"start": "a", "nodes": {
		"a": {"text": "Plain.", "options": [{"text": "Once", "once": true, "to": "a"}, {"text": "Bye", "to": "end"}]}}}

# ---------------------------------------------------------------- 1. the window
func _test_window() -> void:
	var a := _speaker("t27_a", "t27", "directorate")
	var b := _speaker("t27_b", "t27", "directorate")
	_skills(0)
	G.player["tags"] = []
	_money(100)
	_clock(10)
	var w = _open("t27", a)
	_check(w != null, "the dialogue window opens for a speaker given as a character dict")
	if w == null: return
	_check(w._node_id == "hub", "an opening with goto lands in the hub (is %s)" % w._node_id)
	var first := _first_line(w)
	_check(first.begins_with("First meeting in "), "first visit takes the first greeting (%s)" % first)
	_check(first.find("{") < 0, "placeholders are filled in: %s" % first)
	_check(first.find(String(G.player.get("name", "?"))) >= 0, "{name} still works")
	_check(first.find("The Directorate") >= 0 or first.find(String(DB.factions["directorate"].get("name", "?"))) >= 0, "{Faction} names the speaker's faction: %s" % first)
	_check(int(a["mem"].get("talks", 0)) == 1, "the speaker remembers the talk")
	_check(w._log.size() == 1, "a node with empty text adds nothing to the conversation")
	# --- a failed check costs nothing (the old bug: the price was taken first)
	var i := _find(w, "Pay and persuade")
	_check(i == 0 and w._cur[i][2] and not w._cur[i][3], "a check that will fail is offered when it has `fail`, and marked as failing")
	_check(w._btns[0].text.find("[BRIBE]") >= 0 and w._btns[0].text.find("[Persuasion 90]") >= 0 and w._btns[0].text.find("[30 tokens]") >= 0, "tag, check and price are shown: %s" % w._btns[0].text)
	_check(w._btns[0].text.begins_with("1. "), "lines are numbered")
	_check(w._btns[0].tooltip_text.find("you have") >= 0, "the tooltip tells the character's own value")
	_pick(w, "Pay and persuade")
	_check(w._node_id == "failed", "a failed check goes to `fail` (is %s)" % w._node_id)
	_check(G.money() == 100, "a failed check takes no money (has %d of 100)" % G.money())
	_check(not w.last_check.is_empty() and w.last_check["passed"] == false and int(w.last_check["need"]) == 90, "last_check reports the failure")
	_check(_said(w).find("[Persuasion 90: failed]") >= 0, "the outcome is written into the conversation")
	_check(G.flag("t27_failed") == true, "fail_do runs")
	_pick(w, "Back")
	# --- disabled lines
	var hard := _find(w, "Hard line")
	var costly := _find(w, "Costly")
	_check(hard >= 0 and not w._cur[hard][2] and w._btns[hard].disabled, "a check without `fail` that cannot be passed is disabled")
	_check(costly >= 0 and not w._cur[costly][2] and w._btns[costly].disabled, "a line the character cannot pay for is disabled")
	_check(not w._pick_line(hard) and w._node_id == "hub", "a disabled line cannot be taken with its number key")
	# --- success: the price is taken, the outcome is shown
	G.player["skill_pts"]["persuasion"] = 150
	_pick(w, "Strong")
	_check(w._node_id == "paid" and w.last_check.get("passed", false) == true and String(w.last_check.get("what", "")) == "STR", "an attribute check passes")
	_check(_said(w).find("Strength 1: success") >= 0 or _said(w).find(": success]") >= 0, "the success is written into the conversation")
	_pick(w, "Back")
	var lvl_xp := int(G.player.get("xp", 0))
	_pick(w, "Pay and persuade")
	_check(w._node_id == "paid", "the passed check goes to `to` (is %s)" % w._node_id)
	_check(G.money() == 70, "the price is taken on success (has %d, wanted 70)" % G.money())
	_check(_said(w).find("[30 tokens paid]") >= 0 and _said(w).find("[Persuasion 90: success]") >= 0, "payment and success are noted")
	_check(int(G.player.get("xp", 0)) > lvl_xp or int(G.player.get("level", 1)) > 1, "a passed skill check gives experience")
	_pick(w, "Back")
	# --- scrollback: everything said so far is still there, older lines dimmed
	_check(w._log.size() >= 9, "the conversation is kept (%d entries)" % w._log.size())
	_check(w._history.find("First meeting") >= 0 and w._history.find("> Pay and persuade") >= 0, "the scrollback holds both sides")
	_check(w._fresh > 0, "older entries are marked as read")
	# --- once, per speaker in a shared dialogue
	_check(_pick(w, "Once only"), "the one-time line is offered")
	_check(_find(w, "Once only") < 0, "a `once` line is gone after it was said")
	# --- number keys: 7 options were listed, one is gone; "Bye" is now number 6
	var bye := _find(w, "Bye")
	_check(bye == 5, "Bye is the sixth line (index %d)" % bye)
	_key(w, KEY_6)
	_check(gs.window == null, "the number key 6 takes the sixth line and ends the talk")
	await get_tree().process_frame
	w = _open("t27", b)
	_check(_find(w, "Once only") >= 0, "another speaker of the same shared dialogue offers the `once` line again")
	_check(_first_line(w).begins_with("First meeting"), "another speaker meets the player for the first time")
	w = _open("t27", a)
	_check(_first_line(w) == "You again.", "second visit: another greeting (%s)" % _first_line(w))
	_check(_find(w, "Once only") < 0, "the first speaker remembers the `once` line")
	_check(G.talks() == 1 and G.days_since_talk() == 0, "talks() and days_since_talk() on the second visit")
	G.state["time"] += 4 * 1440
	w = _open("t27", a)
	_check(_first_line(w) == "It has been days.", "after four days: the greeting for a long absence (%s)" % _first_line(w))
	_check(G.days_since_talk() == 4, "days_since_talk() is 4 (is %d)" % G.days_since_talk())
	# --- keys: Down marks the first usable line, Enter takes it; Esc takes a plain goodbye
	_money(100)
	G.player["skill_pts"]["persuasion"] = 0
	w = _open("t27", b)
	w._skip_typing()
	_key(w, KEY_DOWN)
	_check(w._sel == 0, "Down marks the first usable line (%d)" % w._sel)
	_key(w, KEY_DOWN)
	_check(w._sel == _find(w, "Once only") or w._sel == _find(w, "Rumour"), "Down skips disabled lines (%d)" % w._sel)
	_key(w, KEY_ESCAPE)
	_check(gs.window == null, "Esc takes the plain goodbye")
	await get_tree().process_frame
	# --- the voice for INT <= 3
	G.player["attrs"]["INT"] = 2
	_money(100)
	w = _open("t27", _speaker("t27_c", "t27"))
	_check(w._btns[0].text.find("ME PAY") >= 0, "INT <= 3 reads `dumb_text` (%s)" % w._btns[0].text)
	_pick(w, "Pay and persuade")
	_check(w._history.find("> ME PAY") >= 0 and w._history.find("> Pay and persuade") < 0, "the slow wording is what gets said")
	G.player["attrs"]["INT"] = 5
	# --- nobody is locked in
	_money(0)
	w = _open("t27_locked")
	_check(w._cur.size() == 2 and int(w._cur[1][1]) == -1 and w._cur[1][2], "a node whose lines are all disabled gets an automatic way out")
	_check(w._btns.size() == 2 and w._btns[1].text.find("[Leave]") >= 0, "the way out is a visible button (%s)" % (w._btns[1].text if w._btns.size() > 1 else "-"))
	w._choose(w._cur[1][0], w._cur[1][1])
	_check(gs.window == null, "the automatic line ends the talk")
	await get_tree().process_frame
	# --- a dialogue that is not shared keeps `once` in a flag, as before
	w = _open("t27_plain")
	_pick(w, "Once")
	_check(G.flag("dlg_t27_plain_a_0") == true, "`once` of a plain dialogue is stored as the flag dlg_<id>_<node>_<index>")
	gs.close_window()
	_money(300)
	_errors("window tests")

# ---------------------------------------------------------------- 2. talk API
func _test_api() -> void:
	var scr = load(DIALOGUE)
	var here: String = G.here_region()
	_check(DB.regions.has(here), "here_region() names a region (%s)" % here)
	_check(G.in_region(here) and not G.in_region("no_such_region"), "in_region()")
	var c := _speaker("t27_api", "t27", "directorate")
	G.ctx = {"actor": c, "prop": {}, "dlg": "t27"}
	_check(G.npc_faction() == "directorate", "npc_faction() reads the speaker's faction (%s)" % G.npc_faction())
	G.state["rep"]["directorate"] = 0
	_check(G.npc_rep() == 0 and G.npc_standing() == 0 and not G.npc_member(), "neutral standing")
	G.state["rep"]["directorate"] = -50
	_check(G.npc_rep() == -50 and G.npc_standing() < 0, "a bad name is a standing below zero (%d)" % G.npc_standing())
	G.npc_rep_add(60)
	_check(G.rep("directorate") > -50, "npc_rep_add() changes the reputation with the speaker's faction (%d)" % G.rep("directorate"))
	G.state["rep"]["directorate"] = 0
	G.state["flags"]["member_directorate"] = true
	_check(G.npc_member(), "npc_member()")
	G.state["flags"].erase("member_directorate")
	G.npc_set("angry", 7)
	_check(G.npc_num("angry") == 7.0 and G.npc_flag("angry") and not G.npc_flag("nothing"), "npc_set / npc_num / npc_flag")
	_check((c["mem"] as Dictionary).get("angry") == 7, "speaker memory lives in the character dict (saved with the map)")
	_check(G.voice(5) == G.voice(5) and G.voice(5) >= 0 and G.voice(5) < 5, "voice(n) is stable for one speaker")
	_check(G.mut_view() == 0, "no visible mutation: no reaction")
	_check(not G.can_trade(), "a speaker without stock cannot trade")
	c["barter"] = {"stock": []}
	_check(G.can_trade(), "a speaker with a barter block can")
	_check(G.eq_cond("weapon") >= 0 and G.eq_cond("weapon") <= 100 and G.hp_pct() > 0, "eq_cond() and hp_pct()")
	# --- placeholders
	var t: String = scr.fmt("{region}|{Region}|{place}|{faction}|{about}|{hazard}|{rule}|{daytime}")
	_check(t.find("{") < 0 and t.split("|").size() == 8, "every placeholder is replaced: %s" % t)
	for part in t.split("|"): _check(part.strip_edges() != "", "no placeholder is empty: %s" % t)
	# --- mutations: the Directorate loathes what shows, the Children of Ash honour it
	var mid := ""
	for id in DB.mutations:
		if DB.mutations[id] is Dictionary and DB.mutations[id].get("visible", false) and int(DB.mutations[id].get("vis", 1)) <= 2:
			mid = id; break
	_check(mid != "", "there is a visible mutation in the data")
	if mid != "":
		G.learn_mutation(G.player, mid)
		G.player["muts"][mid]["active"] = true
		_check(G.visible_mut(), "the mutation shows")
		_check(G.mut_view() < 0, "the Directorate recoils (%d)" % G.mut_view())
		G.ctx = {"actor": _speaker("t27_ash", "t27", "children_of_ash"), "prop": {}}
		_check(G.mut_view() > 0, "the Children of Ash revere it (%d)" % G.mut_view())
		_clock(10)
		var w = _open("generic_soldier", _speaker("t27_s1", "generic_soldier", "directorate"))
		_check(_opening("generic_soldier", "mut_bad").has(_first_line(w)), "generic soldier (Directorate) opens on the mutation: %s" % _first_line(w).left(70))
		_check(w._sub.text.find("mutation") >= 0, "the standing line under the name mentions it (%s)" % w._sub.text)
		w = _open("generic_preacher", _speaker("t27_p1", "generic_preacher", "children_of_ash"))
		_check(_opening("generic_preacher", "mut_good").has(_first_line(w)), "generic preacher (Children of Ash) opens on the blessing: %s" % _first_line(w).left(70))
		gs.close_window()
		G.player["muts"].erase(mid)
		G.Mut.refresh(G.player)
	_check(not G.visible_mut(), "the mutation is gone again")
	_errors("api tests")

# ---------------------------------------------------------------- 3. rumours
func _test_rumours() -> void:
	var td: Dictionary = G.talk_data()
	_check(td.get("regions") is Dictionary and (td["regions"] as Dictionary).size() == DB.regions.size(), "rumours.json covers every region")
	for r in DB.regions:
		var reg: Dictionary = td["regions"].get(r, {})
		_check((reg.get("rumours", []) as Array).size() >= 3 and (reg.get("about", []) as Array).size() >= 1 and (reg.get("hazard", []) as Array).size() >= 1, "region %s has rumours, {about} and {hazard}" % r)
		for ru in reg.get("rumours", []):
			if ru.has("loc"): _check(DB.locations.has(String(ru["loc"])) and str(DB.locations[String(ru["loc"])].get("hidden", false)) != "true", "rumour %s points at a real, open location (%s)" % [ru.get("id"), ru.get("loc")])
			if ru.has("if"): _check(G.eval(ru["if"]) is bool, "rumour %s: condition evaluates" % ru.get("id"))
	var here: String = G.here_region()
	for k in G.state["flags"].keys():
		if String(k).begins_with("rum_"): G.state["flags"].erase(k)
	G.state["stats"].erase("rumours")
	var pool: Array = G._rumour_pool("")
	var n := pool.size()
	_check(n >= 3 and G.has_rumour(), "there are rumours to hear in %s (%d)" % [here, n])
	var with_loc: Array = []
	for ru in td["regions"][here]["rumours"]:
		if ru.has("loc"): with_loc.append(String(ru["loc"]))
	var unknown := 0
	for l in with_loc:
		if not G.state["world"]["known"].has(l): unknown += 1
	_check(unknown > 0, "some places of the region are not on the map yet")
	var known0: int = G.state["world"]["known"].size()
	var notes0: int = G.state["notes"].size()
	G.player["attrs"]["INT"] = 5
	var w = _open("t27", _speaker("t27_r", "t27"))
	_pick(w, "Rumour")
	_check(w._node_id == "rum", "the rumour node is reached")
	var told := String(G.ctx.get("rumour", ""))
	_check(told != "" and _said(w).find("They say: " + G.fmt(told)) >= 0 and _said(w).find("{rumour}") < 0, "the rumour is told in the conversation")
	_check(int(G.state["stats"].get("rumours", 0)) == 1, "the rumour is counted")
	_check(G.state["world"]["known"].size() == known0 + 1, "a rumour that names a place marks it on the world map (known %d -> %d)" % [known0, G.state["world"]["known"].size()])
	_check(G.state["notes"].size() == notes0 + 1 and String(G.state["notes"][-1]["text"]).begins_with("Heard in "), "the rumour is filed under notes")
	gs.close_window()
	var count := 1
	var seen := {told: true}
	while G.has_rumour() and count < 500:
		var t: String = G.rumour()
		_check(not seen.has(t), "no rumour is told twice")
		seen[t] = true
		count += 1
	_check(count == n, "every rumour of the pool is told once (%d of %d)" % [count, n])
	for l in with_loc: _check(G.state["world"]["known"].has(l), "location %s is known after its rumour" % l)
	var stats1 := int(G.state["stats"].get("rumours", 0))
	var none: String = G.rumour()
	_check((td.get("none", []) as Array).has(none), "when nothing is left a shrug is told (%s)" % none)
	_check(int(G.state["stats"].get("rumours", 0)) == stats1, "a shrug is not counted")
	_check(G.has_rumour("far"), "there is still news from down the road")
	var far: String = G.rumour("far")
	_check(far != "" and not seen.has(far) and int(G.state["stats"].get("rumours", 0)) == stats1 + 1, "rumour('far') tells one of a neighbouring region")
	_errors("rumour tests")

# ---------------------------------------------------------------- 4. barks
func _test_barks() -> void:
	var scr = load(DIALOGUE)
	var c := _speaker("t27_bark", "t27")
	G.state["flags"].erase("t27_bark")
	var ok := true
	for i in 20:
		if scr.bark_line(c) != "plain bark": ok = false
	_check(ok, "a bark whose condition fails is never said")
	G.state["flags"]["t27_bark"] = true
	var special := 0
	for i in 60:
		var l: String = scr.bark_line(c)
		if l.begins_with("special bark in "):
			special += 1
			if l.find("{") >= 0: ok = false
	_check(special > 0 and ok, "a bark whose condition holds is said, with its placeholder filled (%d of 60)" % special)
	_check(scr.bark_line({"dialogue": "no_such", "tpl": "no_such"}) == "", "no barks: an empty line")
	for id in GENERIC:
		var who := _speaker("t27_" + id, id, "free_cities")
		for i in 12:
			var l: String = scr.bark_line(who)
			_check(l != "" and l.find("{") < 0, "%s barks (%s)" % [id, l])
	# --- above heads in the world: somebody near the player speaks up
	var m = gs.map
	var mara = m.actor_by_id("mara_voss")
	_check(mara != null, "Mara is on the map")
	if mara != null:
		var had = DB.dialogues["mara"].get("barks")
		DB.dialogues["mara"]["barks"] = ["Wash your hands."]
		m.player.teleport(m.free_hex_near(mara.hex, 1))
		_check(m.hex_dist(mara.hex, m.player.hex) <= 6, "the player stands near Mara")
		var spoke := false
		for i in 40:
			for a in m.actors: a.bark_t = 0.0
			m._bark_cd = 0.0
			m._ambient_bark()
			_check(m._bark_cd >= 8.0, "the next bark waits a while (%.1f)" % m._bark_cd)
			if mara.bark_t > 0.0:
				spoke = true; break
		_check(spoke, "somebody near the player says a bark above the head")
		if had == null: DB.dialogues["mara"].erase("barks")
		else: DB.dialogues["mara"]["barks"] = had
	await get_tree().process_frame
	_errors("bark tests")

# ---------------------------------------------------------------- 5. the generic dialogues
func _reach(d: Dictionary) -> Dictionary:
	var seen := {}
	var todo: Array = []
	var st = d.get("start", "start")
	if st is Array:
		for e in st: todo.append(String(e["to"]))
	else: todo.append(String(st))
	while not todo.is_empty():
		var nid: String = todo.pop_back()
		if seen.has(nid) or not d["nodes"].has(nid): continue
		seen[nid] = true
		var n: Dictionary = d["nodes"][nid]
		if n.has("goto"): todo.append(String(n["goto"]))
		for o in n.get("options", []):
			todo.append(String(o.get("to", "end")))
			if o.has("fail"): todo.append(String(o["fail"]))
	return seen

func _parse(text: String) -> bool:
	var e := Expression.new()
	return e.parse(text) == OK

func _test_generic_data() -> void:
	for id in GENERIC:
		_check(DB.dialogues.has(id), "contract: %s exists" % id)
		if not DB.dialogues.has(id): continue
		var d: Dictionary = DB.dialogues[id]
		_check(d.get("shared", false) == true, "%s is shared" % id)
		_check(not d.has("name") and not d.has("portrait"), "%s works for any speaker (no fixed name or portrait)" % id)
		_check(d.get("start") is Array and (d["start"] as Array).size() >= 4, "%s has at least four openings" % id)
		_check((d.get("barks", []) as Array).size() >= 3, "%s has barks" % id)
		var hub: Dictionary = d["nodes"].get("hub", {})
		_check((hub.get("options", []) as Array).size() >= 7, "%s offers at least six topics and a goodbye (%d lines)" % [id, (hub.get("options", []) as Array).size()])
		var reach := _reach(d)
		for nid in d["nodes"]: _check(reach.has(nid), "%s/%s can be reached" % [id, nid])
		var all := JSON.stringify(d)
		_check(all.find("rumour(") >= 0 and all.find("{rumour}") >= 0, "%s offers rumours" % id)
		_check(all.find("night()") >= 0, "%s reacts to the time of day" % id)
		_check(all.find("mut_view()") >= 0 or all.find("visible_mut()") >= 0, "%s reacts to visible mutations" % id)
		_check(all.find("npc_rep()") >= 0 or all.find("npc_standing()") >= 0 or all.find("npc_member()") >= 0, "%s reacts to faction standing" % id)
		_check(all.find("in_region(") >= 0 or all.find("{about}") >= 0 or all.find("{hazard}") >= 0, "%s reacts to the region" % id)
		_check(all.find("{npc}") < 0, "%s does not use {npc}" % id)
		# every condition evaluates to a bool for a speaker; every effect parses
		G.ctx = {"actor": _speaker("t27_d_" + id, id, "archive"), "prop": {}, "dlg": id}
		var conds: Array = []
		var effects: Array = []
		for e in d["start"]:
			if e.has("if"): conds.append(e["if"])
		for b in d.get("barks", []):
			if b is Dictionary and b.has("if"): conds.append(b["if"])
		for nid in d["nodes"]:
			var n: Dictionary = d["nodes"][nid]
			if n.get("text") is Array:
				for e in n["text"]:
					if e is Dictionary and e.has("if"): conds.append(e["if"])
			else: _check(n.get("text") is String, "%s/%s has a text" % [id, nid])
			for ef in n.get("do", []): effects.append(ef)
			for o in n.get("options", []):
				if o.has("if"): conds.append(o["if"])
				for ef in o.get("do", []): effects.append(ef)
				for ef in o.get("fail_do", []): effects.append(ef)
				_check(o.has("dumb_text") or o.get("dumb", false), "%s/%s: line '%s' has a wording for INT <= 3" % [id, nid, String(o.get("text", "")).left(30)])
				if o.has("skill"): _check(DB.skills.has(o["skill"][0]), "%s/%s: skill %s exists" % [id, nid, o["skill"][0]])
				if o.has("attr"): _check(DB.attrs.has(o["attr"][0]), "%s/%s: attribute %s exists" % [id, nid, o["attr"][0]])
		for cnd in conds:
			var v = G.eval(cnd, null)
			_check(v is bool, "%s: condition gives a bool: %s (%s)" % [id, cnd, str(v)])
		for ef in effects: _check(_parse(ef), "%s: effect parses: %s" % [id, ef])
	_errors("generic data")

func _prepare(rich: bool) -> void:
	_money(5000 if rich else 0)
	_skills(150 if rich else 0)
	for a in Rules.ATTRS: G.player["attrs"][a] = 9 if rich else 2
	G.player["hp_max"] = 999
	G.player["hp"] = 400
	G.player["rad"] = 80.0
	G.player["thirst"] = 50.0
	for it in ["junk_toy", "bread", "junk_forms", "junk_cigarettes", "scrap_metal", "electronics", "chem_fertilizer", "junk_cards"]:
		G.remove_item(G.player, it, 99)
	G.player["statuses"].erase("poisoned")
	G.state["quests"].erase("main_silence")
	for slot in ["weapon", "armor"]:
		var it = G.player.get("eq", {}).get(slot)
		if it is Dictionary: it["cond"] = 55 if rich else 100
	if rich:
		for it in [["junk_toy", 2], ["bread", 1], ["junk_forms", 1], ["junk_cigarettes", 1], ["scrap_metal", 5], ["electronics", 2], ["chem_fertilizer", 1], ["junk_cards", 1]]:
			if DB.items.has(it[0]): G.add_item(G.player, G.make_item(it[0], it[1]))
		G.player["statuses"]["poisoned"] = 600
		G.state["quests"]["main_silence"] = {"stage": 30}

const MODES_RICH := ["first", "trader", "friend", "again", "long", "night", "member", "enemy", "mut_bad", "mut_good", "angry", "dog"]
const MODES_POOR := ["first", "enemy", "angry"]
var _tried := {}                 # "<dialogue>|<rich or poor>" -> {"node#index": true}: lines already taken
var _mut_id := ""

func _situation(mode: String, c: Dictionary, f: String) -> void:
	## Arranges the world so that a talk with the fresh speaker `c` starts the way `mode` says.
	_clock(10)
	G.state["rep"][f] = 0
	G.state["flags"].erase("member_" + f)
	G.state["companions"] = []
	if _mut_id != "": G.player["muts"].erase(_mut_id)
	match mode:
		"trader": c["barter"] = {"money": [20, 40], "markup": 1.5, "buys": "all"}
		"friend": G.state["rep"][f] = 35
		"again": c["mem"] = {"talks": 1, "day": G.day()}
		"long": c["mem"] = {"talks": 2, "day": G.day() - 6}
		"night": _clock(23)
		"member":
			G.state["flags"]["member_" + f] = true
			G.state["rep"][f] = 25
		"enemy": G.state["rep"][f] = -50
		"mut_bad", "mut_good":
			c["faction"] = "directorate" if mode == "mut_bad" else "children_of_ash"
			G.state["rep"][c["faction"]] = 0
			if _mut_id != "": G.player["muts"][_mut_id] = {"lvl": 1, "active": true, "spec": "", "xp": 0}
		"angry": c["mem"] = {"talks": 1, "day": G.day(), "angry": G.day() + 2}
		"dog": G.state["companions"] = [{"id": "brass", "name": "Brass", "hp": 20, "hp_max": 20}]

func _untried(id: String, key: String, node: String) -> bool:
	var n = DB.dialogues[id]["nodes"].get(node)
	if not (n is Dictionary): return false
	for i in (n.get("options", []) as Array).size():
		if not _tried[key].has("%s#%d" % [node, i]): return true
	return false

func _talk(id: String, f: String, rich: bool, mode: String, serial: int) -> int:
	## One whole talk with a fresh speaker. Prefers lines nobody has taken yet, then lines that lead to nodes with such
	## lines, then the last line (a goodbye). Returns how many new lines it took.
	var key := "%s|%s" % [id, "rich" if rich else "poor"]
	if not _tried.has(key): _tried[key] = {}
	_prepare(rich)
	var c := _speaker("t27_w_%s_%s_%s_%d" % [id, "r" if rich else "p", mode, serial], id, f)
	_situation(mode, c, f)
	var w = _open(id, c)
	if w == null:
		_check(false, "%s does not open" % id); return 0
	if mode == "dog":                                    # a stand-in dog: only the opening is looked at, no time passes
		G.state["companions"] = []
	var fresh := 0
	var step := 0
	var been := {}
	while gs.window == w and step < 40:
		var where := "%s/%s (%s, %s)" % [id, w._node_id, "rich" if rich else "poor", mode]
		_check(w._text.text.find("{") < 0, "%s: no unfilled placeholder" % where)
		var usable: Array = []
		for i in w._cur.size():
			if w._cur[i][2]: usable.append(i)
		_check(not usable.is_empty() and w._btns.size() == w._cur.size(), "%s: there is always a line to take" % where)
		if usable.is_empty(): break
		been[w._node_id] = true
		var pick := -1
		for i in usable:
			if int(w._cur[i][1]) >= 0 and not _tried[key].has("%s#%d" % [w._node_id, int(w._cur[i][1])]):
				pick = i; break
		if pick < 0:
			for i in usable:
				var to := String(w._cur[i][0].get("to", "end"))
				if not been.has(to) and _untried(id, key, to):
					pick = i; break
		if pick < 0: pick = usable[-1]
		var idx := int(w._cur[pick][1])
		if idx < 0:
			gs.close_window(); break
		var k := "%s#%d" % [w._node_id, idx]
		if not _tried[key].has(k):
			_tried[key][k] = true
			fresh += 1
		w._choose(w._cur[pick][0], idx)
		step += 1
	_check(step < 40, "%s (%s, %s): the talk ends" % [id, "rich" if rich else "poor", mode])
	if not _cover.has(id): _cover[id] = {}
	if is_instance_valid(w):
		for nid in w.trail: _cover[id][nid] = true
	gs.close_window()
	return fresh

func _test_generic_walk() -> void:
	var total := 0
	var talks := 0
	for id in DB.mutations:
		if DB.mutations[id] is Dictionary and DB.mutations[id].get("visible", false) and int(DB.mutations[id].get("vis", 1)) <= 2:
			_mut_id = id; break
	for gi in GENERIC.size():
		var id: String = GENERIC[gi]
		var f: String = FACTIONS[gi % FACTIONS.size()]
		for rich in [true, false]:
			for mode in (MODES_RICH if rich else MODES_POOR):
				var idle := 0
				var serial := 0
				while idle < 2 and serial < 40:
					for k in G.state["flags"].keys():        # rumours can be heard again
						if String(k).begins_with("rum_"): G.state["flags"].erase(k)
					var got := _talk(id, f, rich, mode, serial)
					total += got
					talks += 1
					serial += 1
					idle = idle + 1 if got == 0 else 0
				_errors("walk of %s as %s character, %s" % [id, "a rich" if rich else "a poor", mode])
			await get_tree().process_frame
		G.state["rep"][f] = 0
		G.state["flags"].erase("member_" + f)
	_situation("first", {}, "directorate")
	var seen_n := 0
	var all_n := 0
	var opt_n := 0
	var opt_seen := 0
	var missed: Array = []
	for id in GENERIC:
		for nid in DB.dialogues[id]["nodes"]:
			all_n += 1
			if _cover.get(id, {}).has(nid): seen_n += 1
			else: missed.append("%s/%s" % [id.trim_prefix("generic_"), nid])
			for i in (DB.dialogues[id]["nodes"][nid].get("options", []) as Array).size():
				opt_n += 1
				if _tried["%s|rich" % id].has("%s#%d" % [nid, i]) or _tried["%s|poor" % id].has("%s#%d" % [nid, i]): opt_seen += 1
	print("DIALOGUE walk: %d talks, %d of %d nodes visited, %d of %d lines taken" % [talks, seen_n, all_n, opt_seen, opt_n])
	if not missed.is_empty(): print("DIALOGUE walk: not visited: ", ", ".join(missed))
	_check(seen_n * 100 >= all_n * 97, "the walks visit at least 97 %% of all nodes (%d of %d)" % [seen_n, all_n])
	_check(opt_seen * 100 >= opt_n * 90, "the walks take at least 90 %% of all lines (%d of %d)" % [opt_seen, opt_n])
	# --- openings by situation (soldier of the Directorate)
	_prepare(true)
	G.player["attrs"]["INT"] = 5
	G.state["rep"]["directorate"] = 0
	_clock(10)
	var s := _speaker("t27_o1", "generic_soldier", "directorate")
	var w = _open("generic_soldier", s)
	_check(_opening("generic_soldier", "first").has(_first_line(w)), "soldier, first meeting by day: the first greeting (%s)" % _first_line(w).left(60))
	w = _open("generic_soldier", s)
	_check(_opening("generic_soldier", "again").has(_first_line(w)), "soldier, second visit: another greeting (%s)" % _first_line(w).left(60))
	G.state["time"] += 5 * 1440
	w = _open("generic_soldier", s)
	_check(_opening("generic_soldier", "long").has(_first_line(w)), "soldier, after five days: the long-absence greeting (%s)" % _first_line(w).left(60))
	_clock(23)
	w = _open("generic_soldier", _speaker("t27_o2", "generic_soldier", "directorate"))
	_check(_opening("generic_soldier", "night").has(_first_line(w)), "soldier at night: the night greeting (%s)" % _first_line(w).left(60))
	_clock(10)
	G.state["flags"]["member_directorate"] = true
	w = _open("generic_soldier", _speaker("t27_o3", "generic_soldier", "directorate"))
	_check(_opening("generic_soldier", "member").has(_first_line(w)), "soldier and a member of the faction: the comrade greeting (%s)" % _first_line(w).left(60))
	G.state["flags"].erase("member_directorate")
	G.state["rep"]["directorate"] = -50
	w = _open("generic_soldier", _speaker("t27_o4", "generic_soldier", "directorate"))
	_check(w._node_id == "enemy", "soldier and a bad name with the faction: the hostile opening (%s)" % w._node_id)
	_check(w._sub.text.find("DIRECTORATE") >= 0 and w._sub.text.find("Distrusted") >= 0, "faction and standing are shown under the name (%s)" % w._sub.text)
	var bribe := -1
	for i in w._cur.size():
		if String(w._cur[i][0].get("tag", "")) == "BRIBE": bribe = i
	_check(bribe >= 0 and w._btns[bribe].text.find("[BRIBE]") >= 0, "the hostile opening offers a bribe")
	var before := G.money()
	w._choose(w._cur[bribe][0], w._cur[bribe][1])
	_check(G.money() == before - int(DB.dialogues["generic_soldier"]["nodes"]["enemy"]["options"][1]["cost"]) and w._node_id == "hub", "the bribe is paid and the talk goes on")
	gs.close_window()
	G.state["rep"]["directorate"] = 0
	# --- a threat that fails makes that one speaker angry for days; another speaker is not
	_skills(0)
	G.player["tags"] = []
	G.player["attrs"]["INT"] = 5
	var sc := _speaker("t27_sc", "generic_scrapper", "scrap_kings")
	G.state["rep"]["scrap_kings"] = 0
	w = _open("generic_scrapper", sc)
	var th := -1
	for i in w._cur.size():
		if String(w._cur[i][0].get("tag", "")) == "THREAT": th = i
	_check(th >= 0 and w._cur[th][2] and not w._cur[th][3], "a threat is offered and marked as likely to fail")
	if th >= 0:
		w._choose(w._cur[th][0], w._cur[th][1])
		_check(w._node_id == "threat_no", "the failed threat is answered (%s)" % w._node_id)
		w = _open("generic_scrapper", sc)
		_check(w._node_id == "angry", "the threatened speaker is angry on the next visit (%s)" % w._node_id)
		w = _open("generic_scrapper", _speaker("t27_sc2", "generic_scrapper", "scrap_kings"))
		_check(w._node_id == "hub", "another scrapper bears no grudge (%s)" % w._node_id)
		G.state["time"] += 4 * 1440
		w = _open("generic_scrapper", sc)
		_check(w._node_id == "hub", "the anger passes after some days (%s)" % w._node_id)
	gs.close_window()
	_errors("openings")

# ---------------------------------------------------------------- run
func _ready() -> void:
	await get_tree().process_frame
	_log = _Log.new()
	OS.add_logger(_log)
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	await get_tree().process_frame
	_errors("start")
	_inject()
	await _test_window()
	_test_api()
	_test_rumours()
	await _test_barks()
	_test_generic_data()
	await _test_generic_walk()
	gs.close_window()
	await get_tree().process_frame
	_errors("end")
	OS.remove_logger(_log)
	for k in ["t27", "t27_locked", "t27_plain"]: DB.dialogues.erase(k)
	print("DIALOGUE: %d checks, %d failed" % [_n, _fails])
	if _fails == 0: print("DIALOGUE OK")
	get_tree().quit()
