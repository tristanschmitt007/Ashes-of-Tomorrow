extends RefCounted
## Environmental puzzles (agent A19): logic only, all static. Views: scripts/world/ext/puzzles.gd (map), windows keypad and terminal.
##   const Puzzles = preload("res://scripts/systems/puzzles.gd")
##
## A puzzle is a dictionary {kind, name, ...} found in data/puzzles.json (hand-made maps, key "map": map id) or in a map
## definition under def["puzzles"][id] (generated dungeons, written by decorate()). Kinds:
##   power     generator + breakers with loads + fuses; solved when the goal circuits are live without overloading the set
##   sequence  valves or switches in the right order (order: [part ids]); the order is written in a note
##   keypad    numeric code (window "keypad"); three wrong entries cost time, Computing shows which digits were right
##   terminal  the bus pulse game (window "terminal"): pulse lines until every relay is open before the watchdog trips
##   plates    pressure plates held down by people or by crates carried onto them; latches when enough are down
##   hazard    a flooded or gassed area (tiles) that a control drains or vents once its checks are met
##   card      a card reader: the way with the keycard as its item solves it (numbered bunkers, scripts/systems/bunkers.gd)
## clues: [{text, note, ..}] = a riddle whose clue is in several pieces; part "clue:<i>" was read, the windows list the notes
## found so far. first_do [effects] runs once, when the player first sees the panel.
## Common keys: needs (puzzle id or list that must be solved first), needs_text, opens [prop ids: doors are unlocked and opened,
## containers unlocked, props with "cache" become containers], solves [puzzle ids solved together with this one], do [effects],
## xp, solved_text, clue_note (journal note when the clue is found), ways [alternative solutions, see way_req()].
## Map props reach a puzzle through effects:  "use": ["puzzle('<id>', '<part>')"]   door: {"lock": n, "req": "puzzle_gate('<id>')"}
## Parts: power "gen", "n:<node>", "fuses"; sequence "<part id>"; plates "p:<plate>", "w:<weight>"; hazard "ctl";
## any kind "panel" (status and the other ways), "clue" (the note was read), "open" (keypad / terminal on a container).
## State: G.state["puzzles"][id] (saved with the game) and the flag "pz_<id>" (true when solved, usable in data conditions).

const MASKS := ["gasmask", "gasmask_sealed"]
const DEF_XP := 25

# ------------------------------------------------------------------ definitions and state
static func _mv():
	var mv = G.mapview
	return mv if (mv != null and is_instance_valid(mv)) else null

static func pdef(pid: String) -> Dictionary:
	var mv = _mv()
	if mv != null and mv.def is Dictionary:
		var loc = mv.def.get("puzzles")
		if loc is Dictionary and loc.get(pid) is Dictionary: return loc[pid]
	var d = DB.puzzles.get(pid)
	if d is Dictionary and d.has("kind"): return d
	var maps = G.state.get("maps", {})
	if maps is Dictionary:
		for mid in maps:
			var md = maps[mid]
			if md is Dictionary and md.get("def") is Dictionary and md["def"].get("puzzles") is Dictionary and md["def"]["puzzles"].get(pid) is Dictionary:
				return md["def"]["puzzles"][pid]
	return {}

static func on_map(map_id: String, mdef: Dictionary) -> Dictionary:
	## Every puzzle that belongs to a map: {id: definition}.
	var out := {}
	for pid in DB.puzzles:
		var d = DB.puzzles[pid]
		if d is Dictionary and d.has("kind") and String(d.get("map", "")) == map_id: out[pid] = d
	var loc = mdef.get("puzzles")
	if loc is Dictionary:
		for pid in loc:
			if loc[pid] is Dictionary and loc[pid].has("kind"): out[pid] = loc[pid]
	return out

static func _all() -> Dictionary:
	if not (G.state.get("puzzles") is Dictionary): G.state["puzzles"] = {}
	return G.state["puzzles"]

static func st(pid: String) -> Dictionary:
	## The saved state of one puzzle, created on first use.
	var all := _all()
	if not (all.get(pid) is Dictionary): all[pid] = _init_state(pdef(pid))
	return all[pid]

static func _init_state(d: Dictionary) -> Dictionary:
	var s := {"solved": false, "known": false, "via": "", "tries": 0}
	match String(d.get("kind", "")):
		"power":
			s["gen"] = bool(d.get("running", false))
			s["on"] = {}; s["fuse"] = {}; s["hand"] = 0; s["primed"] = false
			var nodes: Dictionary = d.get("nodes", {})
			for n in nodes:
				s["on"][n] = bool(nodes[n].get("on", false))
				s["fuse"][n] = bool(nodes[n].get("fuse", true))
		"sequence": s["step"] = 0
		"keypad":
			s["fails"] = 0; s["marks"] = []
		"plates":
			s["w"] = {}; s["jam"] = {}
	return s

static func solved(pid: String) -> bool:
	return bool(G.state["flags"].get("pz_" + pid, false))

static func known(pid: String) -> bool:
	return bool(st(pid).get("known", false))

static func _list(v) -> Array:
	if v == null: return []
	if v is Array: return v
	return [v]

static func needs_ok(d: Dictionary) -> bool:
	for n in _list(d.get("needs")):
		if not solved(String(n)): return false
	return true

static func _refresh(pid: String) -> void:
	var mv = _mv()
	if mv != null and mv.ext.has("puzzles") and is_instance_valid(mv.ext["puzzles"]): mv.ext["puzzles"].refresh(pid)

static func _open(win: String, pid: String, part: String) -> void:
	## Windows are opened through the normal request; they read their argument from G.ctx["pz"].
	var first = pdef(pid).get("first_do")
	if first != null and not st(pid).get("met", false):
		st(pid)["met"] = true
		G.run(first)
	G.ctx["pz"] = {"id": pid, "part": part}
	G.request.emit("window", win)

static func _name(d: Dictionary, fallback := "mechanism") -> String:
	return String(d.get("name", fallback))

static func _f(text: String, vals: Dictionary) -> String:
	## Texts from data use {part}, {n}, {of}, {load}, {cap}, {min}, {label}, {code}, {order}.
	return text.format(vals)

static func _occupied(pid: String) -> Array:
	var mv = _mv()
	if mv != null and mv.ext.has("puzzles") and is_instance_valid(mv.ext["puzzles"]): return mv.ext["puzzles"].occupied(pid)
	return []

# ------------------------------------------------------------------ solving
static func solve(pid: String, via := "main") -> void:
	if solved(pid): return
	var d := pdef(pid)
	var s := st(pid)
	s["solved"] = true
	s["via"] = via
	G.state["flags"]["pz_" + pid] = true
	for oid in _list(d.get("opens")): _open_prop(String(oid))
	var txt := String(d.get("solved_text", ""))
	if txt != "": G.say(txt, "good")
	Audio.sfx(String(d.get("solved_sfx", "lock_open")))
	var xp := int(d.get("xp", DEF_XP))
	if xp > 0: G.add_xp(xp)
	if int(d.get("time", 0)) > 0 and via == "main": G.pass_time(int(d["time"]))
	G.run(d.get("do"))
	for other in _list(d.get("solves")): solve(String(other), "chain")
	_refresh(pid)
	G.changed.emit()

static func _open_prop(id: String) -> void:
	var mv = _mv()
	if mv == null or not mv.props.has(id): return
	var pd: Dictionary = mv.props[id]["def"]
	if pd.has("door"):
		G.set_prop(id, "lock", 0)
		G.set_prop(id, "open", true)
	elif pd.has("container"):
		G.set_prop(id, "lock", 0)
	elif pd.get("cache") is Dictionary:
		G.set_prop(id, "container", (pd["cache"] as Dictionary).duplicate(true))

# ------------------------------------------------------------------ requirements of ways and actions
static func way_req(pid: String, w: Dictionary) -> Dictionary:
	## What an alternative solution asks for: {ok, tag (shown in brackets), why (first unmet requirement)}.
	## Keys of a way: skill [id, min], attr [id, min], item "a|b" (any one, not used up), take {item: n} (used up),
	## if (condition), needs (puzzle ids), if_known (the clue must have been found).
	var tags: Array = []
	var why: Array = []
	if w.get("skill") is Array and w["skill"].size() >= 2:
		var sk := String(w["skill"][0])
		var dc := int(w["skill"][1])
		var sn := String(DB.skills.get(sk, {}).get("name", sk.capitalize()))
		tags.append("%s %d" % [sn, dc])
		if G.skill(sk) < dc: why.append("Needs %s %d (you have %d)." % [sn, dc, G.skill(sk)])
	if w.get("attr") is Array and w["attr"].size() >= 2:
		var at := String(w["attr"][0])
		var mn := int(w["attr"][1])
		var an := String(DB.attrs.get(at, {}).get("name", at))
		tags.append("%s %d" % [an, mn])
		if G.attr(at) < mn: why.append("Needs %s %d (you have %d)." % [an, mn, G.attr(at)])
	if String(w.get("item", "")) != "":
		var alts := String(w["item"]).split("|")
		var have := false
		for it in alts:
			if G.has_item(it) or G.wearing(it): have = true
		var iname := String(DB.item(alts[0]).get("name", alts[0]))
		tags.append(iname)
		if not have: why.append("Needs: %s." % iname)
	if w.get("take") is Dictionary:
		for it in w["take"]:
			var n := int(w["take"][it])
			var tn := String(DB.item(it).get("name", it))
			tags.append("uses %s%s" % [tn, (" x%d" % n) if n > 1 else ""])
			if not G.has_item(it, n): why.append("Needs %d x %s." % [n, tn])
	if w.get("if_known", false):
		tags.append("your notes")
		if not known(pid): why.append(String(w.get("if_fail", "You have found nothing that would tell you how.")))
	if w.has("if") and not G.eval(w["if"]): why.append(String(w.get("if_fail", "Not possible right now.")))
	for n in _list(w.get("needs")):
		if not solved(String(n)): why.append(String(w.get("needs_text", "%s is not ready." % _name(pdef(String(n))))))
	return {"ok": why.is_empty(), "tag": ", ".join(tags), "why": String(why[0]) if why.size() > 0 else ""}

static func ways(pid: String, part := "") -> Array:
	## The alternative solutions offered at a part of the puzzle (none once it is solved).
	var out: Array = []
	if solved(pid): return out
	var d := pdef(pid)
	if String(d.get("kind", "")) == "terminal":
		var dc := int(d.get("dc", 40))
		var nt := String(d.get("needs_text", "The screen is dead. No supply."))
		if d.get("password", true):
			out.append({"id": "_login", "label": "Log in with the password from your notes", "if_known": true, "if_fail": "You do not know the password.",
				"needs": d.get("needs"), "needs_text": nt, "text": String(d.get("login_text", "The password is accepted without comment."))})
		out.append({"id": "_script", "label": "Run an unlock routine of your own", "skill": ["computing", dc + 25], "needs": d.get("needs"), "needs_text": nt,
			"text": "You have opened controllers like this one in your sleep. Eight lines, and the watchdog never looks up."})
	for w in d.get("ways", []):
		if not (w is Dictionary): continue
		var at := String(w.get("at", ""))
		if at != "" and at != part and not (at == "plate" and part.begins_with("p:")): continue
		out.append(w)
	return out

static func _find_way(pid: String, part: String, wid: String) -> Dictionary:
	for w in ways(pid, part):
		if String(w.get("id", "")) == wid: return w
	return {}

static func take_way(pid: String, part: String, wid: String) -> Dictionary:
	## Uses an alternative solution. Returns {text, kind ("good" | "bad"), close}.
	var w := _find_way(pid, part, wid)
	if w.is_empty(): return {"text": "That is no longer possible.", "kind": "bad", "close": false}
	var r := way_req(pid, w)
	if not r["ok"]: return {"text": r["why"], "kind": "bad", "close": false}
	if w.get("take") is Dictionary:
		for it in w["take"]: G.remove_item(G.player, it, int(w["take"][it]))
	if int(w.get("time", 0)) > 0: G.pass_time(int(w["time"]))
	var text := String(w.get("text", "It works."))
	G.say(("[%s] %s" % [r["tag"], text]) if String(r["tag"]) != "" else text, "good")
	if w.has("sfx"): Audio.sfx(String(w["sfx"]))
	var s := st(pid)
	var d := pdef(pid)
	match String(w.get("effect", "solve")):
		"known": _learn(pid, d, false)
		"fuse":
			s["fuse"][String(w.get("node", ""))] = true
			_power_check(pid, d, s)
		"jam":
			var plate := part.substr(2) if part.begins_with("p:") else String(w.get("plate", ""))
			if plate == "":
				var down := plates_down(pid, [])
				for pl in d.get("plates", []):
					if plate == "" and not down.has(String(pl)): plate = String(pl)
			if plate != "": s["jam"][plate] = true
			plates_update(pid, _occupied(pid))
		_:
			solve(pid, wid)
	if int(w.get("xp", 0)) > 0: G.add_xp(int(w["xp"]))
	G.run(w.get("do"))
	_refresh(pid)
	return {"text": text, "kind": "good", "close": solved(pid) and w.get("close", true)}

# ------------------------------------------------------------------ world interaction
static func use(pid: String, part := "") -> void:
	## Effect puzzle('<id>', '<part>') of a map prop.
	var d := pdef(pid)
	if d.is_empty():
		G.say("Nothing happens.", "dim")
		return
	if part == "clue":
		_learn(pid, d, true)
		return
	if part.begins_with("clue:"):
		_learn_piece(pid, d, int(part.substr(5)))
		return
	var kind := String(d.get("kind", ""))
	if part == "panel" and solved(pid) and kind != "hazard":
		G.say(String(d.get("done_text", "It is open.")), "dim")
		return
	if part == "panel" or kind == "hazard":
		_open("terminal", pid, part if part != "" else "panel")
		return
	match kind:
		"keypad":
			if solved(pid): G.say(String(d.get("done_text", "It is open.")), "dim")
			else: _open("keypad", pid, part)
		"terminal":
			if solved(pid): G.say(String(d.get("done_text", "The screen reads: ACCESS GRANTED. There is nothing more to ask it.")), "dim")
			elif not needs_ok(d): G.say(String(d.get("needs_text", "The screen is dead. No supply.")), "bad")
			else: _open("terminal", pid, part)
		"power": _use_power(pid, d, part)
		"sequence": _use_sequence(pid, d, part)
		"plates": _use_plates(pid, d, part)
		_: G.say("Nothing happens.", "dim")

static func gate(pid: String) -> bool:
	## Door condition puzzle_gate('<id>'): true once the puzzle is solved; otherwise shows the puzzle and keeps the door shut.
	if solved(pid): return true
	var d := pdef(pid)
	if d.is_empty(): return true                   # a door must never stay shut because its puzzle is missing from the data
	match String(d.get("kind", "")):
		"keypad": _open("keypad", pid, "gate")
		"terminal": _open("terminal", pid, "gate")
		_: _open("terminal", pid, "panel")
	return false

static func _learn(pid: String, d: Dictionary, quiet_if_known: bool) -> void:
	var s := st(pid)
	if s.get("known", false):
		if not quiet_if_known: G.say("You already know that.", "dim")
		return
	s["known"] = true
	var note := String(d.get("clue_note", ""))
	if note != "":
		G.note(note)
		G.say("Noted: %s" % note, "quest")
	_refresh(pid)

static func _learn_piece(pid: String, d: Dictionary, i: int) -> void:
	var clues: Array = d.get("clues", [])
	var s := st(pid)
	if not (s.get("found") is Array): s["found"] = []
	for k in s["found"]:
		if int(k) == i: return                     # numbers come back from a save as floats
	if i < 0 or i >= clues.size(): return
	s["found"].append(i)
	s["known"] = true
	var note := String(clues[i].get("note", ""))
	G.note(note)
	G.say("Noted: %s" % note, "quest")
	_refresh(pid)

static func clue_text(pid: String) -> String:
	## What the player knows from the clue (shown in the keypad and terminal windows), "" when nothing was found yet.
	var clues: Array = pdef(pid).get("clues", [])
	if not clues.is_empty():
		var out: Array = []
		for i in st(pid).get("found", []): out.append("- " + String(clues[int(i)].get("note", "")))
		if out.is_empty(): return ""
		if out.size() < clues.size(): out.append("Something is still missing.")
		return "\n".join(out)
	if not known(pid): return ""
	return String(pdef(pid).get("clue_note", ""))

# ---- sequence
static func _part_name(d: Dictionary, part: String) -> String:
	var p = d.get("parts", {}).get(part)
	if p is Dictionary: return String(p.get("name", part))
	if p is String: return p
	return part

static func order_text(d: Dictionary) -> String:
	var names: Array = []
	for p in d.get("order", []): names.append(_part_name(d, String(p)))
	return ", then ".join(names)

static func _use_sequence(pid: String, d: Dictionary, part: String) -> void:
	var s := st(pid)
	if solved(pid):
		G.say(String(d.get("done_text", "It is set. You leave it alone.")), "dim")
		return
	if not needs_ok(d):
		G.say(String(d.get("needs_text", "Nothing moves. Something else has to happen first.")), "bad")
		return
	var order: Array = d.get("order", [])
	var step := int(s.get("step", 0))
	var ins = d.get("insight")
	if ins is Dictionary and not s.get("known", false) and ins.get("skill") is Array and G.skill(String(ins["skill"][0])) >= int(ins["skill"][1]):
		s["known"] = true
		G.say("[%s %d] %s" % [DB.skills.get(String(ins["skill"][0]), {}).get("name", ins["skill"][0]), int(ins["skill"][1]),
			_f(String(ins.get("text", "You read the run of the lines: {order}.")), {"order": order_text(d)})], "good")
	var nm := _part_name(d, part)
	var at := order.find(part)
	if step < order.size() and String(order[step]) == part:
		s["step"] = step + 1
		Audio.sfx(String(d.get("sfx", "door_metal")))
		if step + 1 >= order.size(): solve(pid)
		else: G.say(_f(String(d.get("ok_text", "{part} goes over and holds. ({n} of {of})")), {"part": nm, "n": step + 1, "of": order.size()}), "good")
	elif at >= 0 and at < step:
		G.say("%s is already set." % nm, "dim")
	else:
		s["step"] = 0
		s["tries"] = int(s.get("tries", 0)) + 1
		Audio.sfx(String(d.get("wrong_sfx", "lock_fail")))
		G.say(_f(String(d.get("wrong_text", "{part} kicks back. Everything you had set lets go again.")), {"part": nm}), "bad")
		G.run(d.get("fail_do", d.get("wrong_do")))
	_refresh(pid)

# ---- power
static func power_load(d: Dictionary, s: Dictionary) -> int:
	var load := 0
	var nodes: Dictionary = d.get("nodes", {})
	for n in nodes:
		if s["on"].get(n, false) and s["fuse"].get(n, false): load += int(nodes[n].get("load", 1))
	return load

static func power_live(d: Dictionary, s: Dictionary, node: String) -> bool:
	return bool(s.get("gen", false)) and bool(s["on"].get(node, false)) and bool(s["fuse"].get(node, false))

static func _power_check(pid: String, d: Dictionary, s: Dictionary) -> bool:
	## Stalls the set when it is overloaded, solves the puzzle when the goal circuits are live. Returns true when it stalled.
	if solved(pid): return false
	var cap := int(d.get("cap", 2))
	if s.get("gen", false) and power_load(d, s) > cap:
		s["gen"] = false
		s["tries"] = int(s.get("tries", 0)) + 1
		Audio.sfx("spark")
		G.say(_f(String(d.get("overload_text", "The set labours, the lamps go brown, and the main breaker drops out with a bang. Too much load: {load} units on a set rated for {cap}.")), {"load": power_load(d, s), "cap": cap}), "bad")
		G.run(d.get("overload_do"))
		return true
	if s.get("gen", false):
		var all := true
		for g in d.get("goal", []):
			if not power_live(d, s, String(g)): all = false
		if all and not (d.get("goal", []) as Array).is_empty(): solve(pid)
	return false

static func _use_power(pid: String, d: Dictionary, part: String) -> void:
	var s := st(pid)
	if part == "fuses":
		_open("terminal", pid, "fuses")
		return
	if solved(pid):
		G.say(String(d.get("done_text", "The set is carrying its load. You leave the board alone.")), "dim")
		return
	if not needs_ok(d):
		G.say(String(d.get("needs_text", "Dead. Something else has to happen first.")), "bad")
		return
	var nodes: Dictionary = d.get("nodes", {})
	var cap := int(d.get("cap", 2))
	if part == "gen":
		if s.get("gen", false):
			s["gen"] = false
			G.say(String(d.get("stop_text", "You shut the set down. The beat runs out and the hall is quiet again.")))
			Audio.sfx("ui_switch")
		else:
			var start = d.get("start")
			if start is Dictionary and not s.get("primed", false):
				var r := way_req(pid, start)
				if not r["ok"]:
					G.say("%s %s" % [String(start.get("fail_text", "The starter turns it over and it does not catch.")), r["why"]], "bad")
					return
				if start.get("take") is Dictionary:
					for it in start["take"]: G.remove_item(G.player, it, int(start["take"][it]))
				s["primed"] = true
				if String(start.get("text", "")) != "": G.say(String(start["text"]), "good")
			s["gen"] = true
			Audio.sfx("robot_servo")
			if not _power_check(pid, d, s) and not solved(pid):
				G.say(_f(String(d.get("start_text", "The engine catches and settles into a steady beat. Load {load} of {cap} units.")), {"load": power_load(d, s), "cap": cap}), "good")
	elif part.begins_with("n:"):
		var n := part.substr(2)
		if not nodes.has(n):
			G.say("Nothing happens.", "dim")
			return
		var nm := String(nodes[n].get("name", n))
		s["on"][n] = not s["on"].get(n, false)
		Audio.sfx("ui_switch")
		if not s["on"][n]:
			G.say("%s: breaker OFF.%s" % [nm, (" Load %d of %d units." % [power_load(d, s), cap]) if s.get("gen", false) else ""])
		elif not s["fuse"].get(n, false):
			G.say("%s: the lever goes over and nothing takes up. The fuse holder for this circuit is empty." % nm, "bad")
		elif not s.get("gen", false):
			G.say("%s: breaker ON. No supply yet." % nm)
		elif not _power_check(pid, d, s) and not solved(pid):
			G.say("%s: breaker ON. Load %d of %d units." % [nm, power_load(d, s), cap], "good")
	else:
		G.say("Nothing happens.", "dim")
	_refresh(pid)

static func _fuse_move(pid: String, d: Dictionary, oid: String) -> Dictionary:
	var s := st(pid)
	var nodes: Dictionary = d.get("nodes", {})
	var n := oid.substr(5)
	if not nodes.has(n): return {"text": "Nothing happens.", "kind": "bad", "close": false}
	var nm := String(nodes[n].get("name", n))
	var text := ""
	if oid.begins_with("pull:") and s["fuse"].get(n, false) and int(s.get("hand", 0)) == 0:
		s["fuse"][n] = false
		s["hand"] = 1
		text = "You pull the fuse out of %s. The holder is still warm." % nm
		if s.get("gen", false) and s["on"].get(n, false): text += " The circuit drops."
	elif oid.begins_with("seat:") and not s["fuse"].get(n, false) and int(s.get("hand", 0)) > 0:
		s["fuse"][n] = true
		s["hand"] = 0
		text = "You press the fuse home in %s." % nm
	else:
		return {"text": "That does not fit.", "kind": "bad", "close": false}
	Audio.sfx("ui_switch")
	G.say(text)
	_power_check(pid, d, s)
	_refresh(pid)
	return {"text": text, "kind": "good", "close": solved(pid)}

# ---- plates
static func plates_down(pid: String, occupied: Array) -> Array:
	## Plates that are held down right now: somebody stands on them (occupied, from the map), a weight lies on them, or they are wedged.
	var d := pdef(pid)
	var s := st(pid)
	var out: Array = []
	for p in d.get("plates", []):
		var id := String(p)
		var down: bool = occupied.has(id) or s["jam"].get(id, false)
		for wid in s["w"]:
			if String(s["w"][wid]) == id: down = true
		if down: out.append(id)
	return out

static func plates_update(pid: String, occupied: Array) -> void:
	if solved(pid): return
	var d := pdef(pid)
	if not needs_ok(d): return
	var need := int(d.get("need", (d.get("plates", []) as Array).size()))
	if need > 0 and plates_down(pid, occupied).size() >= need: solve(pid)

static func carrying(pid: String) -> String:
	var s := st(pid)
	for wid in s.get("w", {}):
		if String(s["w"][wid]) == "hand": return String(wid)
	return ""

static func _use_plates(pid: String, d: Dictionary, part: String) -> void:
	var s := st(pid)
	var mv = _mv()
	if part.begins_with("w:"):
		var wid := part.substr(2)
		if solved(pid):
			G.say(String(d.get("done_text", "The latch has dropped. The weights have done their work.")), "dim")
			return
		if carrying(pid) != "":
			G.say("Your arms are full.", "bad")
			return
		s["w"][wid] = "hand"
		Audio.sfx("footlocker")
		G.say(String(d.get("lift_text", "You get your arms round it and lift. Heavy, but it can be carried. Set it down on a plate.")))
		_refresh(pid)
		plates_update(pid, _occupied(pid))
	elif part.begins_with("p:"):
		var plate := part.substr(2)
		var held := carrying(pid)
		if held != "" and not solved(pid):
			if mv != null and mv.ext.has("puzzles") and not mv.ext["puzzles"].plate_free(pid, plate):
				G.say("Something is standing on it already.", "bad")
				return
			s["w"][held] = plate
			Audio.sfx("hit_metal")
			G.say(String(d.get("put_text", "You set it down on the plate. The plate sinks a finger's width and stays down.")), "good")
			_refresh(pid)
			plates_update(pid, _occupied(pid))
		elif mv != null and mv.ext.has("puzzles"):
			mv.ext["puzzles"].step_on(pid, plate)
	else:
		G.say("Nothing happens.", "dim")

# ---- hazard
static func hazard_ready(d: Dictionary) -> bool:
	for c in d.get("checks", []):
		if c is Dictionary and c.has("needs") and not solved(String(c["needs"])): return false
	return needs_ok(d)

static func masked() -> bool:
	for m in MASKS:
		if G.wearing(m): return true
	return false

# ------------------------------------------------------------------ panel (status and choices, shown by the terminal window)
static func status(pid: String) -> Array:
	var d := pdef(pid)
	var s := st(pid)
	var out: Array = []
	match String(d.get("kind", "")):
		"power":
			var nodes: Dictionary = d.get("nodes", {})
			out.append("SET: %s      LOAD %d / %d UNITS" % ["RUNNING" if s.get("gen", false) else "STOPPED", power_load(d, s), int(d.get("cap", 2))])
			for n in nodes:
				out.append("  %-18s %-3s  %s  %d unit%s" % [String(nodes[n].get("name", n)), "ON" if s["on"].get(n, false) else "OFF",
					"fuse seated" if s["fuse"].get(n, false) else "NO FUSE    ", int(nodes[n].get("load", 1)), "" if int(nodes[n].get("load", 1)) == 1 else "s"])
			if int(s.get("hand", 0)) > 0: out.append("You are holding a fuse.")
		"sequence":
			out.append("%d of %d set." % [int(s.get("step", 0)) if not solved(pid) else (d.get("order", []) as Array).size(), (d.get("order", []) as Array).size()])
			if d.has("clues"):                         # a riddle: the notes, not the answer
				out.append("From your notes:" if clue_text(pid) != "" else "You have found nothing yet that would tell you the order.")
				if clue_text(pid) != "": out.append(clue_text(pid))
			elif s.get("known", false): out.append("From your notes: %s." % order_text(d))
		"plates":
			var occ: Array = _occupied(pid)
			var total := (d.get("plates", []) as Array).size()
			out.append("%d of %d plates down, %d needed at the same time." % [total if solved(pid) else plates_down(pid, occ).size(), total, int(d.get("need", total))])
			if carrying(pid) != "": out.append("You are carrying a weight.")
		"hazard":
			for c in d.get("checks", []):
				if not (c is Dictionary): continue
				var ok: bool = not c.has("needs") or solved(String(c["needs"]))
				out.append("  %-12s %s" % [String(c.get("label", "CHECK")) + ":", String(c.get("ok", "READY")) if ok else String(c.get("no", "NOT READY"))])
	return out

static func panel(pid: String, part: String) -> Dictionary:
	## {title, text, options: [{id, label, tag, ok, why}]} for a part of a puzzle.
	var d := pdef(pid)
	var s := st(pid)
	var kind := String(d.get("kind", ""))
	var title := _name(d)
	var lines: Array = []
	var opts: Array = []
	if part == "fuses" and String(d.get("fuses_name", "")) != "": title = String(d["fuses_name"])
	var desc := String(d.get("desc", ""))
	var side = d.get("parts", {}).get(part) if kind == "hazard" else null       # a second place where the hazard can be dealt with
	if side is Dictionary:
		title = String(side.get("name", title))
		desc = String(side.get("desc", ""))
	if desc != "": lines.append(desc)
	if not needs_ok(d) and not solved(pid): lines.append(String(d.get("needs_text", "Something else has to happen first.")))
	var stl: Array = status(pid) if not (side is Dictionary) else []
	if not stl.is_empty():
		if not lines.is_empty(): lines.append("")
		lines.append_array(stl)
	if solved(pid):
		lines.append("")
		lines.append(String(d.get("done_text", "Done. There is nothing more to do here.")))
		return {"title": title.to_upper(), "text": "\n".join(lines), "options": opts}
	if kind == "power" and part == "fuses":
		var nodes: Dictionary = d.get("nodes", {})
		for n in nodes:
			var nm := String(nodes[n].get("name", n))
			if s["fuse"].get(n, false) and int(s.get("hand", 0)) == 0: opts.append({"id": "pull:" + String(n), "label": "Pull the fuse from %s" % nm, "tag": "", "ok": true, "why": ""})
			elif not s["fuse"].get(n, false) and int(s.get("hand", 0)) > 0: opts.append({"id": "seat:" + String(n), "label": "Seat the fuse in %s" % nm, "tag": "", "ok": true, "why": ""})
	if kind == "hazard" and not (side is Dictionary):
		for l in d.get("links", []):
			if l is Dictionary and not solved(String(l.get("puzzle", ""))):
				var ld := pdef(String(l["puzzle"]))
				var lok := needs_ok(ld)
				opts.append({"id": "open:" + String(l["puzzle"]), "label": String(l.get("label", "Open %s" % _name(ld))), "tag": "", "ok": lok,
					"why": "" if lok else String(ld.get("needs_text", "It is dead."))})
		if d.has("action"):
			var ready := hazard_ready(d)
			opts.append({"id": "go", "label": String(d["action"]), "tag": "", "ok": ready, "why": "" if ready else String(d.get("action_fail", "Not everything is ready."))})
	for w in ways(pid, part):
		var r := way_req(pid, w)
		opts.append({"id": String(w.get("id", "")), "label": String(w.get("label", "Try something else")), "tag": r["tag"], "ok": r["ok"], "why": r["why"]})
	return {"title": title.to_upper(), "text": "\n".join(lines), "options": opts}

static func choose(pid: String, part: String, oid: String) -> Dictionary:
	## An option of panel() was picked. Returns {text, kind, close} and for links {open: puzzle id}.
	var d := pdef(pid)
	if solved(pid): return {"text": String(d.get("done_text", "Done.")), "kind": "info", "close": false}
	if oid.begins_with("pull:") or oid.begins_with("seat:"): return _fuse_move(pid, d, oid)
	if oid.begins_with("open:"):
		var ld := pdef(oid.substr(5))
		if ld.is_empty() or not needs_ok(ld): return {"text": String(ld.get("needs_text", "It is dead.")), "kind": "bad", "close": false}
		if solved(oid.substr(5)): return {"text": String(ld.get("done_text", "Done.")), "kind": "info", "close": false}
		return {"text": "", "kind": "info", "close": false, "open": oid.substr(5)}
	if oid == "go" and String(d.get("kind", "")) == "hazard":
		if not hazard_ready(d): return {"text": String(d.get("action_fail", "Not everything is ready.")), "kind": "bad", "close": false}
		solve(pid, "main")
		return {"text": String(d.get("solved_text", "Done.")), "kind": "good", "close": true}
	return take_way(pid, part, oid)

# ------------------------------------------------------------------ indicator lamps (drawn by the map extension)
static func lamp(pid: String, part: String) -> String:
	## "" (no lamp), "red", "amber" or "green" for the prop that carries a part.
	var d := pdef(pid)
	if d.is_empty(): return ""
	var s := st(pid)
	var done := solved(pid)
	if part.begins_with("clue"): return ""
	match String(d.get("kind", "")):
		"power":
			if part == "gen": return "green" if s.get("gen", false) else "red"
			if part == "fuses": return "amber" if int(s.get("hand", 0)) > 0 else ""
			if part.begins_with("n:"):
				var n := part.substr(2)
				if power_live(d, s, n): return "green"
				return "amber" if s["on"].get(n, false) else "red"
			return "green" if done else "red"
		"sequence":
			if part == "panel" or part == "gate": return "green" if done else "red"
			var at := (d.get("order", []) as Array).find(part)
			return "green" if (done or (at >= 0 and at < int(s.get("step", 0)))) else "red"
		"plates":
			if part.begins_with("w:") or part.begins_with("p:"): return ""
			return "green" if done else "red"
		"hazard":
			if d.get("parts", {}).get(part) is Dictionary: return ""
			return "green" if done else ("amber" if hazard_ready(d) else "red")
	return "green" if done else "red"

# ------------------------------------------------------------------ keypad
static func keypad_len(pid: String) -> int:
	return maxi(1, String(pdef(pid).get("code", "0000")).length())

static func keypad_enter(pid: String, code: String) -> Dictionary:
	## {ok, text, locked (a lockout happened), marks: [bool per digit] when the diagnostic skill is high enough}.
	var d := pdef(pid)
	var s := st(pid)
	if solved(pid): return {"ok": true, "text": "OPEN", "locked": false, "marks": []}
	if not needs_ok(d): return {"ok": false, "text": String(d.get("needs_text", "NO SUPPLY")), "locked": false, "marks": []}
	var want := String(d.get("code", ""))
	if code == want and want != "":
		solve(pid, "code")
		return {"ok": true, "text": String(d.get("ok_text", "ACCEPTED")), "locked": false, "marks": []}
	s["fails"] = int(s.get("fails", 0)) + 1
	s["tries"] = int(s.get("tries", 0)) + 1
	var marks: Array = []
	var diag = d.get("diag", ["computing", 35])
	if diag is Array and diag.size() >= 2 and G.skill(String(diag[0])) >= int(diag[1]):
		var old: Array = s.get("marks", [])
		for i in want.length():
			var hit: bool = (i < code.length() and code[i] == want[i]) or (i < old.size() and bool(old[i]))
			marks.append(hit)
		s["marks"] = marks
	var text := String(d.get("wrong_text", "REJECTED"))
	var locked := false
	if int(s["fails"]) >= int(d.get("max_fails", 3)):
		locked = true
		s["fails"] = 0
		var mins := int(d.get("lock_min", 10))
		text = "LOCKOUT %d MIN" % mins
		G.say(_f(String(d.get("lock_text", "The keypad goes dark and counts off a lockout. You wait it out. ({min} minutes)")), {"min": mins}), "bad")
		G.pass_time(mins)
		G.run(d.get("fail_do"))
	Audio.sfx("lock_fail")
	return {"ok": false, "text": text, "locked": locked, "marks": marks}

# ------------------------------------------------------------------ terminal: the bus pulse game
## A controller holds n relays (bits; 1 = latched). Each bus line toggles a fixed set of relays when it is pulsed.
## The player must bring every relay to OPEN (0) before the watchdog budget of pulses runs out. Computing decides how many
## pulses there are, whether the wiring of the lines is shown before they are tried, and whether ANALYSE is available.
static func term_make(rseed: int, dc: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rseed
	var n := clampi(4 + (dc - 20) / 20, 4, 7)
	var masks: Array = []
	var start := 0
	var opt := 0
	var want := clampi(2 + dc / 30, 2, n - 1)
	for attempt in 400:
		var mk: Array = []
		for i in n:
			var m := 0
			var k := 2 + int(rng.randi() % (2 if n < 6 else 3))
			while _bits(m) < k: m |= 1 << rng.randi_range(0, n - 1)
			mk.append(m)
		var order: Array = range(n)
		for i in range(n - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = order[i]; order[i] = order[j]; order[j] = tmp
		var st0 := 0
		for i in want: st0 ^= int(mk[order[i]])
		if st0 == 0: continue
		var distinct := true
		for i in n:
			for j in i:
				if mk[i] == mk[j]: distinct = false
		var o := term_solution(mk, st0).size()
		if o > opt or masks.is_empty():                # keep the hardest board seen so far
			masks = mk; start = st0; opt = o
		if distinct and o >= mini(want, 3): break
	if masks.is_empty():                               # cannot happen in practice; a trivial but valid board
		masks = [3, 6, 12, 9]; start = 5; opt = 2; n = 4
	return {"n": n, "masks": masks, "start": start, "cur": start, "opt": opt}

static func _bits(m: int) -> int:
	var c := 0
	while m > 0:
		c += m & 1
		m >>= 1
	return c

static func term_solution(masks: Array, cur: int) -> Array:
	## Shortest list of line indices whose pulses clear `cur` ([] when it is clear already or cannot be cleared).
	var best: Array = []
	var found := cur == 0
	var m := masks.size()
	for sub in range(1, 1 << m):
		var v := cur
		for i in m:
			if sub & (1 << i): v ^= int(masks[i])
		if v == 0 and (not found or _bits(sub) < best.size()):
			found = true
			best = []
			for i in m:
				if sub & (1 << i): best.append(i)
	return best

static func term(pid: String) -> Dictionary:
	## The board of a terminal puzzle (created on first use, kept in the saved state): n, masks, start, cur, opt, left, seen, locks, hint.
	var s := st(pid)
	if not (s.get("masks") is Array) or (s["masks"] as Array).is_empty():
		var d := pdef(pid)
		s.merge(term_make(hash(pid) + int(d.get("seed", 0)), int(d.get("dc", 40))), true)
		s["locks"] = 0
		s["hint"] = -1
		var seen: Array = []
		for i in int(s["n"]): seen.append(false)
		s["seen"] = seen
		s["left"] = term_budget(pid)
	return s

static func term_budget(pid: String) -> int:
	var s := st(pid)
	var dc := int(pdef(pid).get("dc", 40))
	var slack := 1 + clampi((G.skill("computing") - dc + 30) / 15, 0, 4) + mini(int(s.get("locks", 0)), 4)
	return int(s.get("opt", 2)) + slack

static func term_visible(pid: String, line: int) -> bool:
	## Is the wiring of a line shown? Always once it was pulsed; from the start with enough Computing.
	var s := term(pid)
	var seen: Array = s.get("seen", [])
	return G.skill("computing") >= int(pdef(pid).get("dc", 40)) - 20 or (line < seen.size() and bool(seen[line]))

static func term_can_analyse(pid: String) -> bool:
	return G.skill("computing") >= int(pdef(pid).get("dc", 40))

static func term_pulse(pid: String, line: int) -> Dictionary:
	## {text, kind, solved, locked}
	var d := pdef(pid)
	var s := term(pid)
	if solved(pid): return {"text": "ACCESS GRANTED", "kind": "good", "solved": true, "locked": false}
	if not needs_ok(d): return {"text": String(d.get("needs_text", "NO SUPPLY")), "kind": "bad", "solved": false, "locked": false}
	if line < 0 or line >= int(s["n"]): return {"text": "NO SUCH LINE", "kind": "bad", "solved": false, "locked": false}
	s["cur"] = int(s["cur"]) ^ int(s["masks"][line])
	s["seen"][line] = true
	s["left"] = int(s["left"]) - 1
	if int(s.get("hint", -1)) == line: s["hint"] = -1
	Audio.sfx("terminal_beep")
	if int(s["cur"]) == 0:
		solve(pid, "hack")
		return {"text": String(d.get("ok_text", "ALL RELAYS OPEN. WATCHDOG SATISFIED.")), "kind": "good", "solved": true, "locked": false}
	if int(s["left"]) <= 0:
		s["locks"] = int(s.get("locks", 0)) + 1
		s["tries"] = int(s.get("tries", 0)) + 1
		s["cur"] = int(s["start"])
		s["hint"] = -1
		s["left"] = term_budget(pid)
		var mins := int(d.get("lock_min", 15))
		G.say(_f(String(d.get("lock_text", "The watchdog notices. The controller drops the session, relatches everything and makes you wait. ({min} minutes)")), {"min": mins}), "bad")
		G.pass_time(mins)
		G.run(d.get("fail_do"))
		Audio.sfx("ui_error")
		return {"text": "WATCHDOG TRIPPED. SESSION DROPPED. RELAYS RELATCHED.", "kind": "bad", "solved": false, "locked": true}
	return {"text": "LINE %s PULSED." % char(65 + line), "kind": "info", "solved": false, "locked": false}

static func term_analyse(pid: String) -> Dictionary:
	## Costs one pulse of the budget and marks a line that belongs to the shortest solution.
	var s := term(pid)
	if solved(pid): return {"text": "ACCESS GRANTED", "kind": "good"}
	if not term_can_analyse(pid): return {"text": "ANALYSE NEEDS COMPUTING %d." % int(pdef(pid).get("dc", 40)), "kind": "bad"}
	if int(s["left"]) <= 1: return {"text": "NO MARGIN LEFT FOR AN ANALYSIS.", "kind": "bad"}
	var sol := term_solution(s["masks"], int(s["cur"]))
	if sol.is_empty(): return {"text": "NOTHING TO ANALYSE.", "kind": "bad"}
	s["left"] = int(s["left"]) - 1
	s["hint"] = int(sol[0])
	return {"text": "ANALYSIS: LINE %s IS PART OF THE SHORTEST WAY (%d PULSES)." % [char(65 + int(sol[0])), sol.size()], "kind": "good"}

static func term_mask_text(pid: String, line: int) -> String:
	var s := term(pid)
	var n := int(s["n"])
	if not term_visible(pid, line): return "? ".repeat(n).strip_edges()
	var out := ""
	for b in n: out += ("%d " % (b + 1)) if (int(s["masks"][line]) & (1 << b)) else ". "
	return out.strip_edges()

# ------------------------------------------------------------------ generated dungeons
## decorate(def, rng, spec) is called by DunGen.build() on its finished map definition. It closes side rooms with puzzles
## (dead ends first, then rooms on loops that nothing else hangs on; never the main path, never a room that holds a key, a
## switch, stairs or the boss) and puts a reward behind them. A room with a free door gets the door hooked; a room without one
## is flooded or gassed, or gets a strongbox that the puzzle opens. Every part and every clue stands where it can be reached
## without passing a puzzle or a lock that is not on the main way, and every tile that could be reached before can still be
## reached afterwards (checked; a puzzle that would break this is taken back). If no room can be used, a strongbox with a
## keypad is put far from the entrance. Result: def["puzzles"], new props, door hooks (door.req = puzzle_gate, door.puzzle = id).
static func decorate(def: Dictionary, rng: RandomNumberGenerator, spec: Dictionary) -> void:
	var gen = def.get("gen")
	if not (gen is Dictionary) or not (gen.get("rooms") is Array) or (gen["rooms"] as Array).is_empty(): return
	if not (def.get("props") is Array): def["props"] = []
	var c := _gen_ctx(def)
	if c.is_empty(): return
	var cfg: Dictionary = DB.puzzles.get("_gen", {})
	var theme := String(spec.get("theme", "bunker"))
	var danger := clampi(int(spec.get("danger", 1)), 1, 5)
	var rooms: Array = gen["rooms"]
	var kinds: Array = cfg.get("themes", {}).get(theme, ["keypad", "sequence", "terminal", "power", "plates", "gas"])
	var want := clampi(1 + int(rooms.size() >= 7) + int(danger >= 4), 1, 3)
	var cand: Array = []
	for i in gen.get("dead_ends", []):
		if not cand.has(int(i)): cand.append(int(i))
	_shuffle(cand, rng)
	var rest: Array = []
	for i in rooms.size():
		if not cand.has(i) and not (c["taboo"] as Dictionary).has(i): rest.append(i)
	_shuffle(rest, rng)
	cand.append_array(rest)
	var made := 0
	var bag: Array = kinds.duplicate()
	for ri in cand:
		if made >= want: break
		if int(ri) < 0 or int(ri) >= rooms.size(): continue
		if bag.is_empty(): bag = kinds.duplicate()
		var kind := String(bag[rng.randi_range(0, bag.size() - 1)])
		var pid := "%s_pz%d" % [String(def.get("id", "map")), made + 1]
		if _gen_room(c, rng, cfg, pid, int(ri), kind, theme, danger, made + 1):
			bag.erase(kind)
			made += 1
	if made == 0:
		_gen_cache(c, rng, cfg, "%s_pz1" % String(def.get("id", "map")), theme, danger, [], "terminal" if (kinds.has("terminal") and rng.randf() < 0.4) else "keypad")
	if def.get("puzzles") is Dictionary and (def["puzzles"] as Dictionary).is_empty(): def.erase("puzzles")

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]; a[i] = a[j]; a[j] = tmp

static func _gen_ctx(def: Dictionary) -> Dictionary:
	var w := int(def.get("w", 0))
	var h := int(def.get("h", 0))
	if w <= 0 or h <= 0: return {}
	var walk := PackedByteArray(); walk.resize(w * h); walk.fill(0)
	var solid := PackedByteArray(); solid.resize(w * h); solid.fill(0)
	var keep := PackedByteArray(); keep.resize(w * h); keep.fill(0)       # tiles that must stay free (doors, spawns, exits and what touches them)
	var wallish := PackedByteArray(); wallish.resize(w * h); wallish.fill(0)
	var fk: Dictionary = def.get("floor_key", {})
	var wk: Dictionary = def.get("wall_key", {})
	var fr: Array = def.get("floor", [])
	var wr: Array = def.get("walls", [])
	for y in h:
		var frow: String = fr[y] if y < fr.size() else ""
		var wrow: String = wr[y] if y < wr.size() else ""
		for x in w:
			var ft := String(fk.get(frow[x] if x < frow.length() else " ", ""))
			var wm := String(wk.get(wrow[x] if x < wrow.length() else " ", ""))
			if wm != "" or ft == "": wallish[y * w + x] = 1
			if ft != "" and ft != "water" and ft != "toxic_deep" and wm == "": walk[y * w + x] = 1
	var c := {"def": def, "w": w, "h": h, "walk": walk, "solid": solid, "keep": keep, "wallish": wallish, "doors": {}, "man": DB.manifests.get("props", {})}
	var props: Array = def["props"]
	for i in props.size():
		var pd = props[i]
		if not (pd is Dictionary) or not pd.has("x"): continue
		var t := Vector2i(int(pd["x"]), int(pd["y"]))
		if pd.has("door"):
			if _in(c, t):
				c["doors"][t] = i
				walk[t.y * w + t.x] = 1
				_keep_around(c, t)
			continue
		for q in _prop_tiles(c, pd):
			if not _in(c, q): continue
			if _pd_solid(pd): solid[q.y * w + q.x] = 1
			else: keep[q.y * w + q.x] = 1
			if pd.has("to"): _keep_around(c, q)
	for a in def.get("actors", []):
		if a is Dictionary and a.has("x"):
			var t := Vector2i(int(a["x"]), int(a["y"]))
			if _in(c, t): keep[t.y * w + t.x] = 1
	var spawns: Dictionary = def.get("spawns", {})
	for sn in spawns:
		_keep_around(c, Vector2i(int(spawns[sn][0]), int(spawns[sn][1])))
	for e in def.get("exits", []) + def.get("triggers", []):
		if not (e is Dictionary) or not e.has("x"): continue
		for yy in range(int(e["y"]), int(e["y"]) + int(e.get("h", 1))):
			for xx in range(int(e["x"]), int(e["x"]) + int(e.get("w", 1))):
				if _in(c, Vector2i(xx, yy)): keep[yy * w + xx] = 1
	var gen: Dictionary = def.get("gen", {}) if def.get("gen") is Dictionary else {}
	for i in gen.get("keep", []):
		if int(i) >= 0 and int(i) < w * h: keep[int(i)] = 1
	c["keep"] = keep
	c["solid"] = solid
	c["walk"] = walk
	var sp = spawns.get("from_up", spawns.get("default", null))
	if sp == null and not spawns.is_empty(): sp = spawns[spawns.keys()[0]]
	if sp == null: return {}
	c["start"] = Vector2i(int(sp[0]), int(sp[1]))
	c["base"] = _reach(c, {})
	if (c["base"] as Dictionary).is_empty(): return {}
	# Doors that are not sure to open: everything locked that is not a lock of the main way (those have a key or a switch).
	# Nothing a puzzle needs may stand behind one of them.
	var main_locks := {}
	for L in gen.get("locks", []):
		if L is Dictionary and bool(L.get("main", false)): main_locks[Vector2i(int(L.get("x", -1)), int(L.get("y", -1)))] = true
	var shut := {}
	for t in c["doors"]:
		var dd: Dictionary = props[int(c["doors"][t])]["door"]
		if (int(dd.get("lock", 0)) > 0 or String(dd.get("key", "")) != "" or dd.has("req")) and not main_locks.has(t): shut[t] = true
	c["shut"] = shut
	c["now"] = _reach(c, shut)
	# rooms that must stay as they are: the way in, the way down, the boss, and wherever a key or a switch of the level lies
	var taboo := {}
	for k in ["entry", "exit"]:
		if gen.has(k): taboo[int(gen[k])] = true
	if gen.get("boss") is Dictionary and gen["boss"].has("room"): taboo[int(gen["boss"]["room"])] = true
	for L in gen.get("locks", []):
		if L is Dictionary and L.has("room"): taboo[int(L["room"])] = true
	for i in gen.get("main_path", []): taboo[int(i)] = true
	for i in gen.get("secret", []): taboo[int(i)] = true
	c["taboo"] = taboo
	c["parts"] = {}            # tiles of everything this decorator has placed: no later puzzle may close them in
	return c

static func _pd_solid(pd: Dictionary) -> bool:
	## What MapView._add_prop decides for a prop (defaults of data/props.json included).
	if pd.has("door"): return false
	if pd.has("solid"): return bool(pd["solid"])
	if not pd.has("prop"): return false
	var dflt: Dictionary = DB.props.get(String(pd["prop"]), {})
	if dflt.has("solid"): return bool(dflt["solid"])
	return not bool(pd.get("flat", false))

static func _in(c: Dictionary, t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < int(c["w"]) and t.y < int(c["h"])

static func _keep_around(c: Dictionary, t: Vector2i) -> void:
	var keep: PackedByteArray = c["keep"]
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var q := Vector2i(t.x + dx, t.y + dy)
			if _in(c, q): keep[q.y * int(c["w"]) + q.x] = 1
	c["keep"] = keep

static func _prop_tiles(c: Dictionary, pd: Dictionary) -> Array:
	var n := String(pd.get("prop", ""))
	var man: Dictionary = c["man"]
	if int(pd.get("r", 0)) == 1 and man.has(n + "_r"): n += "_r"
	var size = man.get(n, {}).get("size", [1, 1])
	var out: Array = []
	for dy in int(size[1]):
		for dx in int(size[0]): out.append(Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy))
	return out

static func _open_tile(c: Dictionary, t: Vector2i) -> bool:
	if not _in(c, t): return false
	var i := t.y * int(c["w"]) + t.x
	return (c["walk"] as PackedByteArray)[i] == 1 and (c["solid"] as PackedByteArray)[i] == 0

static func _reach(c: Dictionary, blocked: Dictionary) -> Dictionary:
	## Tiles that can be walked to from the entrance (hex neighbours, as in the game): {tile: steps}. `blocked` tiles are shut.
	var out := {}
	var start: Vector2i = c["start"]
	if not _open_tile(c, start) or blocked.has(start):
		var found := false
		for n in MapView.neighbors(start):
			if _open_tile(c, n) and not blocked.has(n):
				start = n; found = true
				break
		if not found: return out
	out[start] = 0
	var q: Array = [start]
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		for n in MapView.neighbors(cur):
			if out.has(n) or blocked.has(n) or not _open_tile(c, n): continue
			out[n] = int(out[cur]) + 1
			q.append(n)
	return out

static func _room_tiles(c: Dictionary, r: Dictionary) -> Array:
	var out: Array = []
	for y in range(int(r["y"]), int(r["y"]) + int(r["h"])):
		for x in range(int(r["x"]), int(r["x"]) + int(r["w"])):
			var t := Vector2i(x, y)
			if _in(c, t) and (c["walk"] as PackedByteArray)[y * int(c["w"]) + x] == 1 and not (c["doors"] as Dictionary).has(t): out.append(t)
	return out

static func _free(c: Dictionary, t: Vector2i) -> bool:
	## A tile a new object may stand on.
	if not _open_tile(c, t): return false
	return (c["keep"] as PackedByteArray)[t.y * int(c["w"]) + t.x] == 0 and not (c["doors"] as Dictionary).has(t)

static func _by_wall(c: Dictionary, t: Vector2i) -> bool:
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var q: Vector2i = t + o
		if not _in(c, q) or (c["wallish"] as PackedByteArray)[q.y * int(c["w"]) + q.x] == 1: return true
	return false

static func _safe(c: Dictionary, t: Vector2i) -> bool:
	## Blocking this tile cannot cut a way: its open neighbours (ring of eight) form one run.
	var ring := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]
	var changes := 0
	var open_n := 0
	var prev := _open_tile(c, t + ring[7])
	for o in ring:
		var cur := _open_tile(c, t + o)
		if cur: open_n += 1
		if cur != prev: changes += 1
		prev = cur
	return open_n >= 3 and changes <= 2

static func _put(c: Dictionary, pd: Dictionary, added: Array) -> void:
	(c["def"]["props"] as Array).append(pd)
	added.append(pd)
	var t := Vector2i(int(pd["x"]), int(pd["y"]))
	(c["parts"] as Dictionary)[t] = true
	if pd.get("solid", not pd.get("flat", false)):
		var solid: PackedByteArray = c["solid"]
		solid[t.y * int(c["w"]) + t.x] = 1
		c["solid"] = solid
	else:
		var keep: PackedByteArray = c["keep"]
		keep[t.y * int(c["w"]) + t.x] = 1
		c["keep"] = keep

static func _undo(c: Dictionary, added: Array, doors: Array, pid: String) -> void:
	var props: Array = c["def"]["props"]
	for pd in added:
		props.erase(pd)
		var t := Vector2i(int(pd["x"]), int(pd["y"]))
		(c["parts"] as Dictionary).erase(t)
		var solid: PackedByteArray = c["solid"]
		solid[t.y * int(c["w"]) + t.x] = 0
		c["solid"] = solid
	for dd in doors:
		var d: Dictionary = dd[0]
		d.clear()
		d.merge(dd[1])
	if c["def"].get("puzzles") is Dictionary: (c["def"]["puzzles"] as Dictionary).erase(pid)

static func _pick(c: Dictionary, rng: RandomNumberGenerator, pool: Array, n: int, need_wall: bool, taken: Array) -> Array:
	## n tiles from the pool (nearest first with a little shuffle) that are free, safe to block and not side by side.
	var out: Array = []
	var i := 0
	while i < pool.size() and out.size() < n:
		var j := mini(pool.size() - 1, i + rng.randi_range(0, 2))
		var t: Vector2i = pool[j]
		pool[j] = pool[i]
		pool[i] = t
		i += 1
		if not _free(c, t) or (need_wall and not _by_wall(c, t)) or not _safe(c, t): continue
		var clash := false
		for o in out + taken:
			if absi(o.x - t.x) <= 1 and absi(o.y - t.y) <= 1: clash = true
		if clash: continue
		out.append(t)
	return out if out.size() == n else []

static func _tpl(cfg: Dictionary, key: String, rng: RandomNumberGenerator, fallback: String) -> String:
	var arr = cfg.get("texts", {}).get(key)
	if arr is Array and not arr.is_empty(): return String(arr[rng.randi_range(0, arr.size() - 1)])
	return fallback

static func _loot_table(cfg: Dictionary, theme: String, danger: int) -> String:
	## Reward table for a place of this theme and danger: the list in the data runs from poor to rich.
	var tables: Array = cfg.get("loot", {}).get(theme, cfg.get("loot", {}).get("default", ["crate"]))
	var want := String(tables[clampi((danger - 1) * tables.size() / 5, 0, tables.size() - 1)]) if not tables.is_empty() else ""
	for t in [want, "safe", "crate"]:
		if t != "" and DB.loot.has(t): return t
	return ""

static func _gen_ways(cfg: Dictionary, kind: String, danger: int, rng: RandomNumberGenerator) -> Array:
	## Two or three alternative solutions for a generated puzzle, scaled with the danger of the place.
	var pool: Array = (cfg.get("ways", {}).get(kind, cfg.get("ways", {}).get("door", [])) as Array).duplicate(true)
	var out: Array = []
	while not pool.is_empty() and out.size() < 3:
		var w: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		for k in ["skill", "attr"]:
			if w.get(k) is Array and w[k].size() >= 3: w[k] = [w[k][0], int(round(float(w[k][1]) + float(w[k][2]) * (danger - 1)))]
		var clash := false
		for o in out:
			if String(o.get("group", o.get("id", ""))) == String(w.get("group", w.get("id", ""))): clash = true
		if not clash: out.append(w)
	return out

static var trace = null            # a test may set this to [] to learn why rooms were passed over

static func _no(why: String) -> bool:
	if trace is Array: trace.append(why)
	return false

static func _gen_room(c: Dictionary, rng: RandomNumberGenerator, cfg: Dictionary, pid: String, ri: int, kind: String, theme: String, danger: int, num: int) -> bool:
	var def: Dictionary = c["def"]
	var room: Dictionary = def["gen"]["rooms"][ri]
	if (c["taboo"] as Dictionary).has(ri) or bool(room.get("main", false)): return _no("room %d is on the main way or holds a key" % ri)
	if ["boss", "start", "entrance", "exit", "stairs"].has(String(room.get("kind", ""))): return _no("room %d is a %s" % [ri, String(room.get("kind", ""))])
	var inner := _room_tiles(c, room)
	var free_in: Array = []
	for t in inner:
		if (c["parts"] as Dictionary).has(t): return _no("room %d holds a part of another puzzle" % ri)
		if (c["now"] as Dictionary).has(t) and _free(c, t): free_in.append(t)
		if (c["keep"] as PackedByteArray)[t.y * int(c["w"]) + t.x] == 1 and (c["solid"] as PackedByteArray)[t.y * int(c["w"]) + t.x] == 0:
			for sn in def.get("spawns", {}):
				if Vector2i(int(def["spawns"][sn][0]), int(def["spawns"][sn][1])) == t: return _no("room %d is an arrival room" % ri)
	if free_in.size() < 3: return _no("room %d has no free floor that can be reached (%d of %d tiles)" % [ri, free_in.size(), inner.size()])
	for pd in def["props"]:
		if pd is Dictionary and pd.has("to") and inner.has(Vector2i(int(pd.get("x", -9)), int(pd.get("y", -9)))): return _no("room %d has stairs" % ri)
	# the doors of this room
	var gates: Array = []
	for t in c["doors"]:
		if t.x >= int(room["x"]) - 1 and t.x <= int(room["x"]) + int(room["w"]) and t.y >= int(room["y"]) - 1 and t.y <= int(room["y"]) + int(room["h"]): gates.append(t)
	for t in gates:
		var gd: Dictionary = def["props"][int(c["doors"][t])]["door"]
		if int(gd.get("lock", 0)) > 0 or String(gd.get("key", "")) != "" or gd.has("req") or gd.has("puzzle"): return _no("room %d is locked already" % ri)
	var shut: Dictionary = c["shut"]
	var blocked: Dictionary = shut.duplicate()
	for t in gates: blocked[t] = true
	var hazard := kind == "gas" or kind == "flood"
	var closed := false
	if not gates.is_empty() and gates.size() <= 2:
		var out0 := _reach(c, blocked)
		closed = true
		for t in inner:
			if out0.has(t): closed = false
	var boxed := false                 # no door to hook and no hazard: the puzzle opens a strongbox in the room
	if not closed:
		if kind == "keypad" or kind == "terminal": return _gen_cache(c, rng, cfg, pid, theme, danger, free_in, kind)
		gates = []
		blocked = shut.duplicate()
		if not hazard and rng.randf() < 0.5: boxed = true
		else:
			if not hazard: kind = "gas" if ["bunker", "lab", "factory", "mine", "crypt"].has(theme) else "flood"
			hazard = true
			for t in inner: blocked[t] = true
	var outside := _reach(c, blocked)
	for t in c["now"]:
		if not outside.has(t) and not inner.has(t) and not gates.has(t): return _no("room %d is not a dead end: closing it cuts %s off" % [ri, str(t)])
	# tiles for the parts: near the way in, along a wall, outside the room
	var entry: Array = []
	for t in (gates if not gates.is_empty() else inner):
		for n in MapView.neighbors(t):
			if outside.has(n): entry.append(n)
	if entry.is_empty(): return _no("room %d has no way in" % ri)
	var dist := {}
	var q: Array = []
	for t in entry:
		dist[t] = 0
		q.append(t)
	var head := 0
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		for n in MapView.neighbors(cur):
			if dist.has(n) or not outside.has(n): continue
			dist[n] = int(dist[cur]) + 1
			q.append(n)
	var near: Array = dist.keys()
	near.sort_custom(func(a, b): return int(dist[a]) < int(dist[b]) if int(dist[a]) != int(dist[b]) else (a.y * 1000 + a.x) < (b.y * 1000 + b.x))
	var far: Array = near.duplicate()
	far.reverse()
	var far_pool: Array = far.slice(0, maxi(12, far.size() / 2))
	for i in range(far_pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = far_pool[i]; far_pool[i] = far_pool[j]; far_pool[j] = tmp
	var added: Array = []
	var door_backup: Array = []
	if not (def.get("puzzles") is Dictionary): def["puzzles"] = {}
	var label := "%s %d" % [_tpl(cfg, "label_" + theme, rng, _tpl(cfg, "label", rng, "LOCK")), num]
	var pz := {"kind": kind, "name": label, "gen": true, "xp": 20 + 10 * danger}
	var feeder := ""                 # a second puzzle that drives a hazard
	var ok := true
	var cache_tile: Array = _pick(c, rng, free_in.duplicate(), 1, false, [])
	if boxed:
		# the strongbox goes down first, so that no part of the puzzle is put on its tile
		var table0 := _loot_table(cfg, theme, danger)
		if cache_tile.is_empty() or table0 == "": return _no("room %d: no place for a strongbox" % ri)
		_put(c, {"id": pid + "_box", "prop": "safe", "x": cache_tile[0].x, "y": cache_tile[0].y, "name": "%s: %s" % [label, _tpl(cfg, "cache_name", rng, "Strongbox").to_lower()],
			"desc": _tpl(cfg, "box_" + kind, rng, "A steel box bolted to the floor. Whatever holds the lid is not in the box."),
			"cache": {"loot": table0}, "use": ["puzzle('%s', 'panel')" % pid]}, added)
		cache_tile = []
	match kind:
		"keypad":
			var code := ""
			for i in 4: code += str(rng.randi_range(0, 9))
			pz["code"] = code
			pz["diag"] = ["computing", 25 + 5 * danger]
			pz["clue_note"] = _f(_tpl(cfg, "note_keypad", rng, "{label}: the code is {code}."), {"label": label, "code": code})
			pz["ways"] = _gen_ways(cfg, "door", danger, rng)
			ok = _gen_clue(c, rng, cfg, pid, pz, far_pool, theme, added, _f(_tpl(cfg, "clue_keypad", rng, "A scrap of card: {label}, code {code}."), {"label": label, "code": "-".join(code.split(""))}))
		"terminal":
			pz["dc"] = 25 + 10 * danger
			pz["seed"] = rng.randi_range(1, 99999)
			pz["clue_note"] = _f(_tpl(cfg, "note_terminal", rng, "{label}: a password for the door controller."), {"label": label})
			pz["ways"] = _gen_ways(cfg, "door", danger, rng)
			ok = _gen_clue(c, rng, cfg, pid, pz, far_pool, theme, added, _f(_tpl(cfg, "clue_terminal", rng, "A service password for {label}, written where the next shift would find it."), {"label": label}))
		"sequence", "flood":
			var seq_id := pid if kind == "sequence" else pid + "s"
			var names: Array = (cfg.get("seq_names", {}).get(theme, cfg.get("seq_names", {}).get("default", ["A", "B", "C", "D"])) as Array).duplicate()
			var count := 3 + int(danger >= 3)
			var tiles := _pick(c, rng, near.duplicate(), count, true, [])
			if tiles.is_empty(): ok = false
			else:
				var sq := {"kind": "sequence", "name": label + " lines", "gen": true, "parts": {}, "order": [], "xp": 15 + 5 * danger,
					"insight": {"skill": [String(cfg.get("seq_skill", {}).get(theme, "engineering")), 30 + 10 * danger]},
					"wrong_text": _tpl(cfg, "seq_wrong", rng, "{part} kicks back. Everything you had set lets go again."), "fail_do": ["hurt(%d)" % (1 + danger)]}
				var ids: Array = []
				for i in count:
					var part := "s%d" % i
					ids.append(part)
					sq["parts"][part] = {"name": String(names[i % names.size()])}
					_put(c, {"id": "%s_%s" % [seq_id, part], "prop": String(cfg.get("seq_prop", {}).get(theme, "valve_wheel")), "x": tiles[i].x, "y": tiles[i].y,
						"name": "%s: %s" % [label, String(names[i % names.size()])], "desc": "Stiff, but it turns. A stamped tag hangs from it: %s." % String(names[i % names.size()]),
						"use": ["puzzle('%s', '%s')" % [seq_id, part]]}, added)
				for i in range(ids.size() - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var tmp = ids[i]; ids[i] = ids[j]; ids[j] = tmp
				sq["order"] = ids
				sq["clue_note"] = "%s: %s." % [label, order_text(sq)]
				if kind == "sequence":
					sq["ways"] = _gen_ways(cfg, "cache" if boxed else "door", danger, rng)
					pz = sq
					pz["name"] = label
				else:
					feeder = seq_id
					sq["solves"] = [pid]
					sq["solved_text"] = ""
					def["puzzles"][seq_id] = sq
				ok = _gen_clue(c, rng, cfg, seq_id, sq, far_pool, theme, added, _f(_tpl(cfg, "clue_sequence", rng, "Somebody wrote the order down: {order}."), {"label": label, "order": order_text(sq)}))
		"power", "gas":
			var pw_id := pid if kind == "power" else pid + "p"
			var tiles := _pick(c, rng, near.duplicate(), 4, true, [])
			if tiles.is_empty(): ok = false
			else:
				var loads: Array = cfg.get("power_nodes", {}).get(theme, cfg.get("power_nodes", {}).get("default", ["LIGHTING", "SOCKETS"]))
				var goal_name := "DOOR MAGNETS" if kind == "power" else "EXTRACTOR FAN"
				var pw := {"kind": "power", "name": label + " supply", "gen": true, "cap": 2, "goal": ["g"], "xp": 15 + 5 * danger,
					"nodes": {"a": {"name": String(loads[0]), "load": 1, "on": true, "fuse": true}, "b": {"name": String(loads[1 % loads.size()]), "load": 1, "on": true, "fuse": true},
						"g": {"name": goal_name, "load": 2, "on": false, "fuse": danger < 3}},
					"fuses_name": label + " fuse board"}
				_put(c, {"id": pw_id + "_gen", "prop": "w_generator" if (c["man"] as Dictionary).has("w_generator") else "transformer", "x": tiles[0].x, "y": tiles[0].y, "name": label + " standby set",
					"desc": "A standby set on a skid. The plate says it carries two units and not one more.", "use": ["puzzle('%s', 'gen')" % pw_id]}, added)
				var k := 1
				for n in ["a", "b", "g"]:
					_put(c, {"id": "%s_%s" % [pw_id, n], "prop": "lever_panel", "x": tiles[k].x, "y": tiles[k].y, "name": "Breaker: %s" % String(pw["nodes"][n]["name"]),
						"desc": "%s. %d unit%s." % [String(pw["nodes"][n]["name"]), int(pw["nodes"][n]["load"]), "" if int(pw["nodes"][n]["load"]) == 1 else "s"], "use": ["puzzle('%s', 'n:%s')" % [pw_id, n]]}, added)
					k += 1
				if danger >= 3:
					var ft := _pick(c, rng, near.duplicate(), 1, true, tiles)
					if ft.is_empty(): pw["nodes"]["g"]["fuse"] = true
					else: _put(c, {"id": pw_id + "_fuses", "prop": "fuse_box", "x": ft[0].x, "y": ft[0].y, "name": label + " fuse board",
						"desc": "Three holders. One of them is empty.", "use": ["puzzle('%s', 'fuses')" % pw_id]}, added)
				if kind == "power":
					pw["ways"] = _gen_ways(cfg, "cache" if boxed else "door", danger, rng)
					pz = pw
					pz["name"] = label
				else:
					feeder = pw_id
					pw["solves"] = [pid]
					pw["solved_text"] = ""
					def["puzzles"][pw_id] = pw
		"plates":
			var plates := _pick(c, rng, near.duplicate(), 2, false, [])
			var crates := _pick(c, rng, near.duplicate(), 2, true, plates)
			if plates.is_empty() or crates.is_empty(): ok = false
			else:
				pz["plates"] = ["a", "b"]
				pz["need"] = 2
				pz["ways"] = _gen_ways(cfg, "plates", danger, rng)
				for i in 2:
					_put(c, {"id": "%s_p%d" % [pid, i], "x": plates[i].x, "y": plates[i].y, "flat": true, "solid": false, "plate": true, "name": "Pressure plate",
						"desc": "A steel plate set into the floor on springs. It gives under a boot and comes up again when the boot is gone.", "use": ["puzzle('%s', 'p:%s')" % [pid, ["a", "b"][i]]]}, added)
					_put(c, {"id": "%s_w%d" % [pid, i], "prop": "crate", "x": crates[i].x, "y": crates[i].y, "name": "Heavy crate",
						"desc": "Full of something that has rusted into one lump. Heavy enough to matter.", "use": ["puzzle('%s', 'w:w%d')" % [pid, i]]}, added)
		_:
			ok = false
	if ok and hazard:
		var haz := {"kind": "hazard", "type": kind, "name": label, "gen": true, "tiles": [[int(room["x"]), int(room["y"]), int(room["w"]), int(room["h"])]], "xp": 20 + 10 * danger,
			"checks": [{"needs": feeder, "label": "LINE" if kind == "flood" else "FAN", "ok": "CLEAR" if kind == "flood" else "RUNNING", "no": "SHUT" if kind == "flood" else "NO SUPPLY"}],
			"solved_text": _tpl(cfg, "solved_" + kind, rng, "The way is clear."), "ways": _gen_ways(cfg, kind, danger, rng), "dmg": 2 + danger}
		pz = haz
		var ct := _pick(c, rng, near.duplicate(), 1, true, [])
		if ct.is_empty(): ok = false
		else: _put(c, {"id": pid + "_ctl", "prop": "vent" if kind == "gas" else "fuse_box", "x": ct[0].x, "y": ct[0].y, "name": "%s: %s" % [label, "extractor housing" if kind == "gas" else "drain board"],
			"desc": "A status board for the room beyond.", "use": ["puzzle('%s', 'ctl')" % pid]}, added)
	if ok and boxed:
		pz["opens"] = [pid + "_box"]
		pz["desc"] = _tpl(cfg, "box_" + String(pz["kind"]), rng, "A steel box bolted to the floor. Whatever holds the lid is not in the box.")
		pz["solved_text"] = _tpl(cfg, "solved_box", rng, "Somewhere inside the strongbox a bolt draws back. The lid comes up a finger's width.")
	if ok and not hazard:
		for t in gates:
			var dp: Dictionary = def["props"][int(c["doors"][t])]
			var dd: Dictionary = dp["door"]
			door_backup.append([dd, dd.duplicate(true)])
			dd["open"] = false
			dd["lock"] = maxi(int(dd.get("lock", 0)), 60 + 8 * danger)
			dd["req"] = "puzzle_gate('%s')" % pid
			dd["req_fail"] = _tpl(cfg, "gate_" + String(pz["kind"]), rng, "It does not move.")
			dd["puzzle"] = pid
			if not dp.has("id"): dp["id"] = "%s_door%d" % [pid, door_backup.size()]
			pz["opens"] = _list(pz.get("opens")) + [dp["id"]]
			dp["name"] = "%s door" % label
	if ok:
		pz["solved_text"] = String(pz.get("solved_text", "")) if String(pz.get("solved_text", "")) != "" else _tpl(cfg, "solved_" + String(pz["kind"]), rng, "Bolts draw back inside the frame.")
		def["puzzles"][pid] = pz
		if not cache_tile.is_empty():
			var table := _loot_table(cfg, theme, danger)
			if table != "":
				_put(c, {"id": pid + "_cache", "prop": String(cfg.get("cache_prop", {}).get(theme, "footlocker")), "x": cache_tile[0].x, "y": cache_tile[0].y,
					"name": _tpl(cfg, "cache_name", rng, "Sealed cache"), "container": {"loot": table}}, added)
		# every part must be usable from outside, and nothing that could be reached may be cut off
		var now := _reach(c, {})
		for t in c["base"]:
			if not now.has(t) and (c["solid"] as PackedByteArray)[t.y * int(c["w"]) + t.x] == 0: ok = false
		var out2 := _reach(c, blocked)
		for pd in added:
			if String(pd.get("id", "")) == pid + "_cache": continue
			var usable := false
			for n in MapView.neighbors(Vector2i(int(pd["x"]), int(pd["y"]))):
				if out2.has(n): usable = true
			if not usable and not out2.has(Vector2i(int(pd["x"]), int(pd["y"]))): ok = false
	if not ok:
		_undo(c, added, door_backup, pid)
		if feeder != "" and def.get("puzzles") is Dictionary: (def["puzzles"] as Dictionary).erase(feeder)
		return _no("room %d: no room for a %s puzzle" % [ri, kind])
	for t in (inner if hazard else gates): shut[t] = true              # later puzzles keep their parts out of this room
	c["shut"] = shut
	c["now"] = _reach(c, shut)
	return true

static func _gen_clue(c: Dictionary, rng: RandomNumberGenerator, cfg: Dictionary, pid: String, pz: Dictionary, pool: Array, theme: String, added: Array, text: String) -> bool:
	## A readable object with the clue, somewhere else on the level.
	var t := _pick(c, rng, pool.duplicate(), 1, true, [])
	if t.is_empty(): t = _pick(c, rng, pool.duplicate(), 1, false, [])
	if t.is_empty(): return false
	var props: Array = cfg.get("clue_props", {}).get(theme, cfg.get("clue_props", {}).get("default", [["w_toolbox", "Abandoned toolbox"]]))
	var pick: Array = props[rng.randi_range(0, props.size() - 1)]
	var prop := String(pick[0])
	if not (c["man"] as Dictionary).has(prop) or DB.props.get(prop, {}).has("container"): prop = "crate"        # a note, not a box of loot
	var pd := {"id": pid + "_clue", "prop": prop, "x": t[0].x, "y": t[0].y, "name": String(pick[1]), "desc": String(pick[2]) if pick.size() > 2 else "Something has been left here on purpose.",
		"text": text, "use": ["puzzle('%s', 'clue')" % pid]}
	_put(c, pd, added)
	return true

static func _gen_cache(c: Dictionary, rng: RandomNumberGenerator, cfg: Dictionary, pid: String, theme: String, danger: int, spots: Array = [], kind := "keypad") -> bool:
	## A strongbox with a keypad or a small controller on its lid; the code or password is in a note elsewhere. Used for rooms
	## without a door and as the fallback when no dead end can be closed.
	var def: Dictionary = c["def"]
	var now: Dictionary = c["now"]
	var tiles: Array = now.keys()
	tiles.sort_custom(func(a, b): return int(now[a]) > int(now[b]) if int(now[a]) != int(now[b]) else (a.y * 1000 + a.x) < (b.y * 1000 + b.x))
	var spot := _pick(c, rng, spots.duplicate() if not spots.is_empty() else tiles.slice(0, maxi(10, tiles.size() / 3)), 1, true, [])
	if spot.is_empty() and not spots.is_empty(): spot = _pick(c, rng, spots.duplicate(), 1, false, [])
	if spot.is_empty(): return false
	var table := _loot_table(cfg, theme, danger)
	if table == "": return false
	var label := _tpl(cfg, "cache_name", rng, "Strongbox")
	var pz := {"kind": kind, "name": label, "gen": true, "xp": 15 + 10 * danger, "opens": [pid + "_box"],
		"ways": _gen_ways(cfg, "cache", danger, rng), "solved_text": "The bolts draw back. The lid comes up a finger's width."}
	var clue := ""
	if kind == "terminal":
		pz["dc"] = 25 + 10 * danger
		pz["seed"] = rng.randi_range(1, 99999)
		pz["clue_note"] = _f(_tpl(cfg, "note_terminal", rng, "{label}: a password for the controller."), {"label": label})
		clue = _f(_tpl(cfg, "clue_terminal", rng, "A service password for {label}, written where the next shift would find it."), {"label": label})
	else:
		var code := ""
		for i in 4: code += str(rng.randi_range(0, 9))
		pz["code"] = code
		pz["diag"] = ["computing", 25 + 5 * danger]
		pz["clue_note"] = _f(_tpl(cfg, "note_keypad", rng, "{label}: the code is {code}."), {"label": label, "code": code})
		clue = _f(_tpl(cfg, "clue_keypad", rng, "A scrap of card: {label}, code {code}."), {"label": label, "code": "-".join(code.split(""))})
	var added: Array = []
	_put(c, {"id": pid + "_box", "prop": "safe", "x": spot[0].x, "y": spot[0].y, "name": label,
		"desc": "A steel box bolted to the floor. Ten worn keys on its lid." if kind == "keypad" else "A steel box bolted to the floor. A service socket and a strip of relay lamps on its lid.",
		"cache": {"loot": table}, "use": ["puzzle('%s', 'open')" % pid]}, added)
	var pool: Array = []
	for t in tiles:
		if absi(t.x - spot[0].x) + absi(t.y - spot[0].y) >= 6: pool.append(t)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = pool[i]; pool[i] = pool[j]; pool[j] = tmp
	if not (def.get("puzzles") is Dictionary): def["puzzles"] = {}
	def["puzzles"][pid] = pz
	var ok := _gen_clue(c, rng, cfg, pid, pz, pool, theme, added, clue)
	var after := _reach(c, {})
	for t in c["base"]:
		if not after.has(t) and (c["solid"] as PackedByteArray)[t.y * int(c["w"]) + t.x] == 0: ok = false
	if not ok: _undo(c, added, [], pid)
	return ok

static func check_def(def: Dictionary) -> Array:
	## Problems of the puzzles in a map definition (used by tests and by DunGen if it wants): [] when everything is in order.
	var out: Array = []
	var pz = def.get("puzzles", {})
	if not (pz is Dictionary): return out
	var ids := {}
	for pd in def.get("props", []):
		if pd is Dictionary and pd.has("id"): ids[String(pd["id"])] = true
	var re := RegEx.new()
	re.compile("puzzle(?:_gate)?\\('([^']+)'")
	for pd in def.get("props", []):
		if not (pd is Dictionary): continue
		var texts: Array = _list(pd.get("use"))
		if pd.get("door") is Dictionary and pd["door"].has("req"): texts.append(pd["door"]["req"])
		for t in texts:
			for m in re.search_all(String(t)):
				if not pz.has(m.get_string(1)) and not DB.puzzles.has(m.get_string(1)): out.append("prop %s uses unknown puzzle %s" % [String(pd.get("id", "?")), m.get_string(1)])
	for pid in pz:
		var d: Dictionary = pz[pid]
		for o in _list(d.get("opens")):
			if not ids.has(String(o)): out.append("%s opens missing prop %s" % [pid, String(o)])
		for o in _list(d.get("solves")) + _list(d.get("needs")):
			if not pz.has(String(o)): out.append("%s refers to missing puzzle %s" % [pid, String(o)])
		for ch in d.get("checks", []):
			if ch is Dictionary and ch.has("needs") and not pz.has(String(ch["needs"])): out.append("%s checks missing puzzle %s" % [pid, String(ch["needs"])])
		if (d.get("ways", []) as Array).size() < 1 and not d.has("solves") and String(d.get("kind", "")) != "hazard": out.append("%s has no second solution" % pid)
	return out
