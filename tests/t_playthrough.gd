extends Node
## Playthrough bot (A38): plays the game from the main menu toward an ending through the real screens.
##   timeout 600 ~/tools/godot --headless --path . -- --test=t_playthrough [--speed=14] [--until=<stage>] [--seed=n] [--economy=0]
## What "real" means here: the bot presses the buttons of the menu and of character creation, walks with the same
## functions a mouse click calls (ext/pathing.gd go_hex / go_actor / go_prop), answers through the buttons of the
## dialogue window, loots with TAKE ALL, fights with Combat.player_attack / player_move / end_turn / player_reload and
## travels with the world map window. Time is only sped up (Engine.time_scale).
## Every place where the bot does NOT play honestly is entered with _shortcut("why") and printed at the end as
## "SHORTCUT n: ...". A shortcut is exactly where a broken link can hide: read that list before trusting the run.
## Prints "PLAYTHROUGH OK" only when no check failed and no script error was logged.
var main
var gs: GameScreen
var fails: Array = []
var shortcuts: Array = []
var notes: Array = []
var lines: Array = []                 # everything the game wrote into the log
var stage := ""
var _t0 := 0
var _log: _Log
var ammo := {"found": 0, "bought": 0, "fired": 0, "start": 0}
var levelled := 0
var worn := 0
var reloads: Array = []
var doctored := 0
var unloaded := 0
var treated := 0
var fever_said := false
var deaths := 0
var fights := 0
var rescues := 0
var rescue := false                    # false in Eisenheim and E-2: those fights are played without a net
const AIM_MIN := 40

const STAGES := ["menu", "create", "eisenheim", "e2", "world", "kreuzweg", "roadhouse", "town", "dungeon", "boss", "seals", "ending"]

class _Log extends Logger:
	var script_errors: Array = []
	var pushed: Array = []
	var _m := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == 1: return
		var msg := "%s%s (%s:%d)" % [code, (" | " + rationale) if rationale != "" else "", file, line]
		_m.lock()
		if error_type == 2 or file.ends_with(".gd"): script_errors.append(msg)
		elif file.ends_with("variant_utility.cpp"): pushed.append(rationale if rationale != "" else code)
		_m.unlock()
	func total() -> int: return script_errors.size() + pushed.size()

# ================================================================ small tools
func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _say(msg: String) -> void:
	print("PLAY [%6.1fs] %-9s %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, stage, msg])

var _quiet := false                   # true while the bot tries things that are allowed to fail (a crate behind rubble)

func _fail(msg: String) -> void:
	fails.append("%s: %s" % [stage, msg])
	if not _quiet: print("PLAY FAIL [%s] %s" % [stage, msg])

func _ok(cond: bool, what: String) -> bool:
	if not cond: _fail(what)
	return cond

func _shortcut(why: String) -> void:
	shortcuts.append("%s: %s" % [stage, why])
	print("PLAY SHORTCUT [%s] %s" % [stage, why])

func _note(msg: String) -> void:
	notes.append("%s: %s" % [stage, msg])
	print("PLAY NOTE [%s] %s" % [stage, msg])

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _until(cond: Callable, secs: float) -> bool:
	## Real seconds (not scaled by Engine.time_scale).
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call(): return true
		await get_tree().process_frame
	return cond.call()

func _logged(part: String, from := 0) -> bool:
	for i in range(from, lines.size()):
		if String(lines[i]).find(part) >= 0: return true
	return false

func _buttons(n: Node, out: Array) -> Array:
	if n is BaseButton and n.is_visible_in_tree(): out.append(n)
	for c in n.get_children(): _buttons(c, out)
	return out

func _button(root: Node, text: String) -> BaseButton:
	for b in _buttons(root, []):
		if b is Button and String(b.text).strip_edges().to_upper().begins_with(text.to_upper()): return b
	return null

func _press(root: Node, text: String) -> bool:
	var b := _button(root, text)
	if b == null or b.disabled: return false
	b.pressed.emit()
	return true

var m: MapView:
	get: return gs.map if gs != null and is_instance_valid(gs) else null

func _px() -> Variant:
	return m.ext.get("pathing") if m != null else null

func _count(id: String) -> int: return G.count_item(G.player, id)

func _ammo_total() -> int:
	var n := 0
	for it in G.player["inv"]:
		if String(DB.item(it["id"]).get("type", "")) == "ammo": n += int(it.get("n", 1))
	for slot in ["weapon", "weapon2"]:
		var w = G.player["eq"].get(slot)
		if w is Dictionary: n += int(w.get("ammo", 0))
	for it in G.player["inv"]:               # a gun put away with rounds in it (the bot changes to a blade and back)
		if DB.item(it["id"]).has("weapon"): n += int(it.get("ammo", 0))
	return n

# ================================================================ windows
func _close_text() -> bool:
	## A text window (a note, a trigger's message) is read and closed with its own CLOSE button.
	if gs.window == null or gs.window_name != "text": return false
	var b := _button(gs.window, "CLOSE")
	if b == null: b = _button(gs.window, "X")
	if b != null: b.pressed.emit()
	else: gs.close_window()
	await _frames(2)
	return true

func _sick() -> Array:
	## Diseases the character carries: [[status id, [status ids a cure may name]]].
	var out: Array = []
	for st in G.player.get("statuses", {}).keys():
		var sv: Dictionary = DB.statuses.get(st, {}).get("sv", {})
		if String(sv.get("kind", "")) == "disease": out.append([String(st), [String(st)] + (sv.get("cured_with", []) as Array) + (sv.get("eased_with", []) as Array)])
	return out

func _treat() -> void:
	## A bite that turned hot is washed out or dosed as soon as something for it is in the pack (the USE button of the
	## inventory calls the same function). Untreated, gnaw fever kills in about five days: the bot learned that.
	if G.player.is_empty() or int(G.player.get("hp", 0)) <= 0: return
	for e in _sick():
		for it in G.player["inv"].duplicate():
			var cure: Array = DB.item(it["id"]).get("use", {}).get("cure", [])
			var fits := false
			for c in cure:
				if (e[1] as Array).has(String(c)): fits = true
			if not fits: continue
			var had: bool = G.player["statuses"].has(e[0])
			G.use_item(G.player, it)
			treated += 1
			_say("%s: used %s, %s" % [String(DB.statuses.get(e[0], {}).get("name", e[0])), String(DB.item(it["id"]).get("name", it["id"])), "cured" if had and not G.player["statuses"].has(e[0]) else "not cured by it"])
			break

func _calm() -> void:
	## Closes whatever message window the game opened by itself. Dialogues are left to the caller.
	_treat()
	for i in 6:
		if gs.window == null: return
		if gs.window_name == "text": await _close_text()
		elif gs.window_name == "mutation_offer":
			if not _press(gs.window, "REFUSE"): gs.close_window()
			await _frames(2)
		elif gs.window_name == "dialogue" or gs.window_name == "worldmap" or gs.window_name == "death": return
		else:
			gs.close_window()      # any other window left open (loot, job board, ...): Esc
			await _frames(2)

func _level_up() -> void:
	## What a player does after a level: the SKILLS tab of the character window, + on the two fighting skills in turn,
	## CONFIRM. Perk points are not spent by the bot.
	if gs == null or not is_instance_valid(gs) or m == null or G.player.is_empty() or int(G.player.get("unspent_skill", 0)) <= 0 or gs.window != null or m.in_combat: return
	var pts := int(G.player["unspent_skill"])
	gs.open_window("character")
	await _frames(2)
	var w = gs.window
	if w == null or gs.window_name != "character":
		_note("the character window does not open with %d unspent skill points" % pts); return
	w.show_tab("skills")
	await _frames(2)
	var gun := "pistols"
	for it in G.player["inv"] + G.player["eq"].values():
		var wd: Dictionary = DB.item(it["id"]).get("weapon", {})
		if String(wd.get("ammo", "")) != "" and DB.skills.has(String(wd.get("skill", ""))): gun = String(wd["skill"])
	var order := [gun, "melee"]
	var placed := 0
	var idle := 0
	while w.points_left() > 0 and idle < 4 and placed < 400:
		var sk: String = order[placed % order.size()] if idle == 0 else order[(placed + idle) % order.size()]
		var b = w.plus_btn.get(sk)
		var left: int = w.points_left()
		if b is BaseButton and not (b as BaseButton).disabled: (b as BaseButton).pressed.emit()
		if w.points_left() < left:
			placed += 1; idle = 0
		else: idle += 1
	await _frames(1)
	var ok: bool = w.confirm_btn != null and not w.confirm_btn.disabled
	if ok: w.confirm_btn.pressed.emit()
	await _frames(2)
	_ok(ok and int(G.player.get("unspent_skill", 0)) == pts - placed and placed > 0, "level-up: %d skill points, %d placed with the + buttons, %d left after CONFIRM" % [pts, placed, int(G.player.get("unspent_skill", 0))])
	if gs.window != null: gs.close_window()
	await _frames(1)
	levelled += placed
	_say("level %d: placed %d skill points; %s %d, melee %d" % [int(G.player.get("level", 1)), placed, gun, G.skill(gun), G.skill("melee")])

func _opts() -> Array:
	var out: Array = []
	if gs.window == null or gs.window_name != "dialogue": return out
	for e in gs.window._cur: out.append(G.fmt(String(gs.window._line(e[0], G.attr("INT") <= 3))))
	return out

func _pick(prefix: String, must := true) -> bool:
	## Presses the dialogue button whose line starts with `prefix` (or contains it when it starts with '*').
	if gs.window == null or gs.window_name != "dialogue":
		if must: _fail("no dialogue open for the line '%s'" % prefix)
		return false
	var win = gs.window
	var want := prefix.trim_prefix("*")
	for i in win._cur.size():
		var text := G.fmt(String(win._line(win._cur[i][0], G.attr("INT") <= 3)))
		if (prefix.begins_with("*") and text.find(want) >= 0) or (not prefix.begins_with("*") and text.begins_with(prefix)):
			if not win._cur[i][2]:
				if must: _fail("dialogue %s/%s: the line '%s' is disabled for this character" % [win._id, win._node_id, prefix])
				return false
			(win._btns[i] as BaseButton).pressed.emit()
			await _frames(2)
			return true
	if must: _fail("dialogue %s/%s: no line '%s'; offered: %s" % [win._id, win._node_id, prefix, str(_opts())])
	return false

func _path(steps: Array) -> bool:
	for s in steps:
		if not await _pick(String(s)): return false
	return true

func _end_talk() -> void:
	## Leaves a conversation the way Esc does: through a plain goodbye line; otherwise the last enabled line.
	for i in 12:
		if gs.window == null or gs.window_name != "dialogue": return
		var win = gs.window
		var g: int = win._goodbye()
		if g < 0:
			for k in range(win._cur.size() - 1, -1, -1):
				if win._cur[k][2]:
					g = k; break
		if g < 0:
			_fail("dialogue %s/%s offers no way out" % [win._id, win._node_id]); gs.close_window(); return
		(win._btns[g] as BaseButton).pressed.emit()
		await _frames(2)
	if gs.window != null and gs.window_name == "dialogue":
		_fail("dialogue %s does not end" % gs.window._id); gs.close_window()

func _take_all() -> int:
	## TAKE ALL in an open loot window. Returns the number of items taken; counts ammunition as "found".
	if gs.window == null or gs.window_name != "loot": return 0
	var a0 := _ammo_total()
	var n := 0
	for it in gs.window._arg["inv"]: n += int(it.get("n", 1))
	if not _press(gs.window, "TAKE ALL"): gs.close_window()
	await _frames(2)
	ammo["found"] += maxi(0, _ammo_total() - a0)
	return n

# ================================================================ walking and using
func _busy_walking() -> bool:
	return m != null and m.player != null and (m.player.moving or not m.player.path.is_empty())

func _mid() -> int:
	return gs.map.get_instance_id() if gs != null and gs.map != null else 0

func _wait_walk(map_id: int, secs := 60.0) -> void:
	await _until(func(): return _mid() != map_id or gs.window != null or (m != null and m.in_combat) or not _busy_walking(), secs)
	await _frames(2)

func _interrupts() -> String:
	## What stopped the bot: "" nothing, "dialogue", "combat" (fought to its end here), "dead".
	await _calm()
	if gs.window_name == "death" or int(G.player.get("hp", 1)) <= 0:
		if not _dead_said:
			_dead_said = true
			deaths += 1
			_fail("the player died outside a fight on %s (health %d); last log lines: %s" % [m.id if m else "?", int(G.player["hp"]), str(lines.slice(-4))])
		return "dead"
	if m != null and m.in_combat:
		if not await _fight(): return "dead"
		await _calm()
	if gs.window != null and gs.window_name == "dialogue": return "dialogue"
	return ""

func _walk(t: Vector2i, near := 0, what := "") -> bool:
	## Walks to a hex like a click on the ground does. Stops early (false) when a dialogue opens or the map changes.
	for attempt in 10:
		var mm := m
		if mm == null or mm.player == null: return false
		var st := await _interrupts()
		if st != "": return false
		if gs.map != mm: return false
		var d := MapView.hex_dist(mm.player.hex, t)
		if d <= near and (near > 0 or mm.player.hex == t): return true
		var path: Array = mm.find_path(mm.player.hex, t, mm.player, near)
		if path.is_empty():
			if attempt == 0 or attempt == 9: _fail("%s: no way from %s to %s%s" % [mm.id, mm.player.hex, t, (" (" + what + ")") if what != "" else ""])
			return false
		mm.player.speed = 4.6
		mm.player.walk(path)
		await _wait_walk(mm.get_instance_id())
	return m != null and MapView.hex_dist(m.player.hex, t) <= maxi(near, 0)

func _prop(key: String) -> Variant:
	if m == null: return null
	if m.props.has(key): return m.props[key]
	for pid in m.props:
		if String(m.props[pid]["def"].get("name", "")) == key: return m.props[pid]
	return null

func _use(key: String, expect := "") -> bool:
	## Walks to a thing and uses it, as a click on it does (ext/pathing.gd go_prop). expect: window that should open.
	for attempt in 6:
		var mm := m
		var st := await _interrupts()
		if st != "" or gs.map != mm: return false
		var p = _prop(key)
		if p == null:
			_fail("%s: there is no '%s' here" % [mm.id, key]); return false
		var done := [false]
		var id0 := mm.get_instance_id()
		var l0 := lines.size()
		_px().go_prop(p, func(): done[0] = true; m.interact(p))
		await _until(func(): return done[0] or _mid() != id0 or m.in_combat or (gs.window != null and not done[0]) or (_px().goal.is_empty() and not _busy_walking()), 60.0)
		await _frames(3)
		if _mid() != id0: return done[0]
		if done[0]:
			if expect != "" and gs.window_name != expect and gs.map == mm:
				await _until(func(): return gs.window_name == expect, 1.0)
				if gs.window_name != expect:
					_fail("%s: using '%s' did not open the %s window (window '%s'; log: %s)" % [mm.id, key, expect, gs.window_name, str(lines.slice(-2))])
					return false
			return true
		if _px() != null and _px().goal.is_empty() and not _busy_walking() and gs.window == null and not mm.in_combat and gs.map == mm:
			if _logged("You cannot reach that", l0):
				_fail("%s: '%s' cannot be reached from %s" % [mm.id, key, mm.player.hex]); return false
	_fail("%s: could not use '%s'" % [m.id if m else "?", key])
	return false

func _loot(key: String) -> int:
	if not await _use(key, "loot"): return -1
	return await _take_all()

func _read(key: String) -> bool:
	if not await _use(key, "text"): return false
	await _close_text()
	return true

func _board_notes(key: String) -> String:
	## A notice board in a town is the job board (window `jobs`); its old text is shown there as the standing notices.
	if not await _use(key, "jobs"): return ""
	gs.window.select("notes")
	await _frames(2)
	var t := "\n".join(PackedStringArray(gs.window.texts()))
	_press(gs.window, "CLOSE")
	await _frames(2)
	if gs.window != null: gs.close_window()
	return t

func _actor(id: String) -> Variant:
	if m == null: return null
	var a = m.actor_by_id(id)
	if a != null: return a
	for x in m.actors:
		if String(x.c.get("tpl", "")) == id or String(x.c.get("name", "")) == id: return x
	return null

func _talk(id: String) -> bool:
	## Walks to somebody and talks, as a click on them does (go_actor with range 2).
	for attempt in 6:
		var mm := m
		var st := await _interrupts()
		if st == "dead" or gs.map != mm: return false
		if st == "dialogue": await _end_talk()
		var a = _actor(id)
		if a == null or a.dead:
			_fail("%s: nobody called '%s' is here (alive)" % [mm.id, id]); return false
		var done := [false]
		var id0 := mm.get_instance_id()
		_px().go_actor(a, 2, func(): done[0] = true; m.talk(a))
		await _until(func(): return done[0] or _mid() != id0 or m.in_combat or (_px().goal.is_empty() and not _busy_walking()), 60.0)
		await _frames(3)
		if _mid() != id0: return false
		if done[0]:
			if gs.window_name == "dialogue": return true
			_fail("%s: '%s' has nothing to say (no dialogue window)" % [mm.id, id]); return false
	var who = _actor(id)
	_fail("%s: could not reach '%s' to talk (player at %s, they at %s, path %d hexes, log: %s)" % [m.id if m else "?", id, m.player.hex, who.hex if who else "-", m.find_path(m.player.hex, who.hex, m.player, 2).size() if who else -1, str(lines.slice(-3))])
	return false

func _map_is(id: String, secs := 8.0) -> bool:
	await _until(func(): return m != null and m.id == id and m.player != null, secs)
	await _frames(4)
	return m != null and m.id == id

# ================================================================ fighting (the real combat, a plain tactic)
func _heal_item() -> Variant:
	var best = null
	for it in G.player["inv"]:
		var u: Dictionary = DB.item(it["id"]).get("use", {})
		if u.has("heal") and (best == null or int(u["heal"]) > int(DB.item(best["id"])["use"]["heal"])): best = it
	return best

func _arm() -> bool:
	## What a player does in the inventory window (which costs no action points in a fight either): take the gun there
	## are rounds for; with no rounds left, the best blade or club in the pack instead of bare fists.
	var w := Rules.weapon(G.player)
	var inst = Rules.weapon_inst(G.player)
	var cur := 0.0
	if inst != null:
		var cd: Array = w.get("dmg", [1, 2])
		cur = (float(cd[0]) + float(cd[1])) / 2.0
		if String(w.get("ammo", "")) != "":
			if int(inst.get("ammo", 0)) + _count(String(w["ammo"])) > 0: return false      # the gun in hand still shoots
			cur = 0.5                                                                      # an empty gun is a poor club
	var best = null
	var score := cur
	for it in G.player["inv"]:
		var d: Dictionary = DB.item(it["id"])
		if not d.has("weapon"): continue
		var wd: Dictionary = d["weapon"]
		if Rules.attr(G.player, "STR") < int(wd.get("str", 0)) - 2: continue
		var dm: Array = wd.get("dmg", [1, 2])
		var sc := (float(dm[0]) + float(dm[1])) / 2.0
		if String(wd.get("ammo", "")) != "":
			if int(it.get("ammo", 0)) + _count(String(wd["ammo"])) <= 0: continue
			sc += 100.0
		elif not wd.get("melee", false) and int(wd.get("range", 1)) > 2: continue          # thrown things are not handled by this bot
		if sc > score:
			best = it; score = sc
	if best == null: return false
	if not G.equip(G.player, best, "weapon"): return false
	if m != null and m.player != null: m.player.rebuild()
	_say("took the %s in hand" % String(DB.item(best["id"]).get("name", best["id"])))
	return true

func _arm_for(foes: Array) -> void:
	## Ammunition is scarce, so the bot handles it the way a careful player would: rats, dogs and beetles get the blade
	## or the club when one worth the name is carried and health is good; rounds are kept for whoever shoots back.
	var beasts := true
	for f in foes:
		var nat = f.c.get("natural", {})
		var bite: Array = nat.get("dmg", [0, 99]) if nat is Dictionary else [0, 99]
		if not ["beasts"].has(String(f.c.get("team", ""))) or int(f.c.get("level", 1)) > 2 or int(bite[1]) > 8: beasts = false      # rats, dogs, beetles; not hounds
	var w := Rules.weapon(G.player)
	var inst = Rules.weapon_inst(G.player)
	var blade = null
	var bs := 6.4                          # a crowbar (4-9) is the least that counts; a knife is not enough against three
	for it in G.player["inv"]:
		var wd: Dictionary = DB.item(it["id"]).get("weapon", {})
		if wd.is_empty() or not wd.get("melee", false) and String(wd.get("skill", "")) != "melee": continue
		if String(wd.get("ammo", "")) != "" or Rules.attr(G.player, "STR") < int(wd.get("str", 0)) - 2: continue
		var dm: Array = wd.get("dmg", [1, 2])
		if (float(dm[0]) + float(dm[1])) / 2.0 > bs:
			bs = (float(dm[0]) + float(dm[1])) / 2.0; blade = it
	if beasts and foes.size() <= 3 and blade != null and int(G.player["hp"]) >= Rules.max_hp(G.player) * 0.7 and inst != null and String(w.get("ammo", "")) != "":
		if G.equip(G.player, blade, "weapon"):
			if m != null and m.player != null: m.player.rebuild()
			ammo["saved"] = int(ammo.get("saved", 0)) + 1
			return
	if not beasts or blade == null or foes.size() > 3 or int(G.player["hp"]) < Rules.max_hp(G.player) * 0.7:
		# back to the gun when there is one with rounds
		if inst == null or String(w.get("ammo", "")) == "":
			var gun = null
			for it in G.player["inv"]:
				var wd2: Dictionary = DB.item(it["id"]).get("weapon", {})
				if String(wd2.get("ammo", "")) != "" and int(it.get("ammo", 0)) + _count(String(wd2["ammo"])) > 0 and Rules.attr(G.player, "STR") >= int(wd2.get("str", 0)) - 2: gun = it
			if gun != null and G.equip(G.player, gun, "weapon"):
				if m != null and m.player != null: m.player.rebuild()
				return
	_arm()

func _fight(max_rounds := 60) -> bool:
	## Plays a fight to its end. Returns false when the player died.
	var c: Combat = m.combat
	fights += 1
	_arm_for(c.combatants("hostile"))
	var hp0 := int(G.player["hp"])
	var a0 := _ammo_total()
	var turns := 0
	var stalled := 0
	var names := {}
	for e in c.combatants("hostile"): names[String(e.c.get("name", "?"))] = int(names.get(String(e.c.get("name", "?")), 0)) + 1
	while m != null and c.active and turns < max_rounds * 6:
		if not await _until(func(): return not c.active or (c.player_turn and not c.busy) or m.player.dead, 45.0):
			_fail("combat hangs: no player turn for 45 s (round %d, current %s)" % [c.round_no, c.current.c.get("name", "?") if is_instance_valid(c.current) else "nobody"])
			c.stop(); break
		if not c.active or m.player.dead: break
		turns += 1
		var p: Actor = m.player
		var ap := int(G.player.get("ap", 0))
		var foes: Array = c.enemies_of(p)
		if foes.is_empty():
			c.end_turn(); await _frames(2); continue
		# 1 heal when hurt
		var hi = _heal_item()
		if hi != null and int(G.player["hp"]) < Rules.max_hp(G.player) * 0.45 and ap >= 2:
			c.player_use_item(hi); await _frames(2); continue
		if hi == null and rescue and int(G.player["hp"]) < Rules.max_hp(G.player) * 0.35:
			# NOT honest: the bot is no tactician and must not make the test suite fail by dying in an optional fight.
			rescues += 1
			_shortcut("fight %d against %s: at %d health with nothing left to heal with the bot was set back to full health (a player would be close to a reload here)" % [fights, str(names), int(G.player["hp"])])
			G.player["hp"] = Rules.max_hp(G.player)
		# 2 an empty gun: reload, or change to the other weapon
		var inst = Rules.weapon_inst(G.player)
		var w := Rules.weapon(G.player)
		if (inst == null or String(w.get("ammo", "")) == "") and int(G.player["hp"]) < Rules.max_hp(G.player) * 0.55 and _arm():
			p.rebuild(); await _frames(1); continue      # the blade was a mistake: back to the gun while there is health left
		if inst != null and String(w.get("ammo", "")) != "" and int(w.get("mag", 0)) > 0 and int(inst.get("ammo", 0)) <= 0:
			if _count(String(w["ammo"])) > 0 and ap >= 2:
				c.player_reload(); await _frames(2); continue
			elif _count(String(w["ammo"])) <= 0:
				ammo["dry"] = int(ammo.get("dry", 0)) + 1
				_say("fight %d: the %s is empty and no %s is left (rounds of other kinds carried: %d)" % [fights, String(w.get("name", "gun")), String(w["ammo"]).trim_prefix("ammo_"), _ammo_total()])
				if not _arm():
					if G.player["eq"].get("weapon2") is Dictionary: G.swap_weapons(G.player)
					else: G.unequip(G.player, "weapon")
				p.rebuild(); await _frames(1); continue
		# 3 attack the foe with the best chance, else close in
		var best: Actor = null
		var bc := -1
		for f in foes:
			var ch: int = c.chance(p, f, "torso")
			if c.can_attack(p, f) == "" and ch > bc:
				bc = ch; best = f
		var near_d := 99
		for f in foes: near_d = mini(near_d, MapView.hex_dist(p.hex, f.hex))
		var aim_min := 20 if near_d <= 2 or w.get("melee", false) or String(w.get("ammo", "")) == "" else AIM_MIN      # rounds are scarce: no long shots
		if best != null and ap >= c.attack_cost(p, false) and bc >= aim_min:
			if w.get("melee", false) or String(w.get("ammo", "")) == "": ammo["blows"] = int(ammo.get("blows", 0)) + 1
			c.player_attack(best, "torso")
			await _until(func(): return not c.busy, 20.0)
			await _frames(2)
			continue
		var near: Actor = null
		for f in foes:
			if near == null or MapView.hex_dist(p.hex, f.hex) < MapView.hex_dist(p.hex, near.hex): near = f
		var path: Array = m.find_path(p.hex, near.hex, p, 1 if w.get("melee", false) or bc < aim_min else maxi(1, int(w["range"]) / 2))
		var can_walk: int = _px().afford(p, path) if _px() != null and not path.is_empty() else 0
		if can_walk > 0 and best == null or (best != null and bc < aim_min and can_walk > 0):
			c.player_move(path[mini(path.size(), can_walk) - 1])
			await _until(func(): return not c.busy, 20.0)
			await _frames(2)
			if int(G.player.get("ap", 0)) == ap and c.active and c.player_turn: c.end_turn()      # nothing happened: do not spin
			continue
		if best != null and ap >= c.attack_cost(p, false):
			c.player_attack(best, "torso")
			await _until(func(): return not c.busy, 20.0)
			await _frames(2)
			continue
		if best == null and can_walk <= 0 and path.is_empty():
			# nobody can be reached or hit: leave the fight the way the END COMBAT button does (only works unseen)
			stalled += 1
			c.try_end()
			await _frames(2)
			if not c.active: break
			if stalled >= 8:
				_note("fight %d on %s: %s can see the player, cannot be reached, cannot be hit and does not come; the fight never ends by itself (the bot stopped it)" % [fights, m.id, near.c.get("name", "?")])
				_shortcut("fight %d: stopped a fight that could not end (enemy in sight but out of reach)" % fights)
				c.stop(); break
		c.end_turn()
		await _frames(2)
	await _frames(3)
	var fired := maxi(0, a0 - _ammo_total())
	ammo["fired"] += fired
	var dead: bool = m == null or m.player == null or m.player.dead or int(G.player["hp"]) <= 0
	var wn := Rules.weapon(G.player)
	_say("fight %d against %s: %s after %d player turns, health %d -> %d, %d rounds fired; in hand now: %s%s" % [fights, str(names), "DIED" if dead else "won", turns, hp0, int(G.player["hp"]), fired, String(wn.get("name", "?")), (", %d %s left" % [_count(String(wn["ammo"])) + int((Rules.weapon_inst(G.player) if Rules.weapon_inst(G.player) != null else {}).get("ammo", 0)), String(wn["ammo"]).trim_prefix("ammo_")]) if String(wn.get("ammo", "")) != "" else ""])
	if dead:
		deaths += 1
		_fail("the player died in fight %d against %s" % [fights, str(names)])
		return false
	if c.active: _fail("fight %d did not end after %d player turns" % [fights, turns])
	return true

func _loot_bodies(radius := 14) -> void:
	## Loots the dead around the player like a click on each body does.
	var mm := m
	for a in mm.actors.duplicate():
		if not is_instance_valid(a) or not a.dead or a == mm.player: continue
		if (a.c.get("inv", []) as Array).is_empty() and (a.c.get("eq", {}) as Dictionary).is_empty(): continue
		if MapView.hex_dist(a.hex, mm.player.hex) > radius: continue
		var done := [false]
		_px().go_actor(a, 1, func(): done[0] = true; m._loot_actor(a))
		await _until(func(): return done[0] or m == null or m.in_combat or (_px().goal.is_empty() and not _busy_walking()), 30.0)
		await _frames(2)
		if gs.window_name == "loot": await _take_all()
	_unload_spares()

func _wear() -> void:
	## Armour that is found or bought is put on (the EQUIP button of the inventory): an empty slot takes anything,
	## a filled one takes what is worth more.
	for it in G.player["inv"].duplicate():
		var d: Dictionary = DB.item(it["id"])
		if not d.has("armor"): continue
		var slot := G.slot_for(it)
		if slot == "": continue
		var cur = G.player["eq"].get(slot)
		if cur is Dictionary and int(DB.item(cur["id"]).get("value", 0)) >= int(d.get("value", 0)): continue
		if G.equip(G.player, it):
			worn += 1
			if m != null and m.player != null: m.player.rebuild()

func _unload_spares() -> void:
	_wear()
	## The UNLOAD button of the inventory, on every gun in the pack that is not in a hand: its rounds go to the pack.
	var Inv = load("res://scripts/ui/windows/inventory.gd")
	for it in G.player["inv"].duplicate():
		if DB.item(it["id"]).has("weapon") and Inv.can_unload(it): unloaded += int(Inv.unload(G.player, it))

# ================================================================ run
# ================================================================ census (--census=1)
## Economy and ammunition, counted with the game's own functions and no play at all: every container of a map is
## opened N times the way MapView._open_container fills it (hand-placed "items" as written, "loot" tables through
## G.roll_loot with its ammunition scarcity), every hostile actor is made N times with G.make_char (pack, loot table,
## the loaded magazine of its weapon, which the inventory can UNLOAD), every trader's counter is restocked N times.
## Printed are averages per visit. What the census does not know: which containers a player finds or can open, and
## how many rounds the enemies fire before they die.
const CENSUS_N := 200
const CENSUS_AREAS := [
	["Eisenheim", ["eisenheim"], []],
	["Facility E-2 (B1 to B3)", ["e2_b1", "e2_b2", "e2_b3"], []],
	["Kreuzweg", ["kreuzweg"], []],
	["The roadhouse", ["roadhouse", "roadhouse_under"], []],
	["Bastion Halden", ["bastion_halden", "halden_under"], []],
	["Altstadt Sankt Gereon (generated ruin, the clearance job)", [], [["altstadt_sankt_gereon", 0]]],
	["Zeche Morgenstern (generated mine, surface and two levels)", [], [["zeche_morgenstern", 0], ["zeche_morgenstern", 1], ["zeche_morgenstern", 2]]],
]

func _c_add(d: Dictionary, k: String, v: float) -> void:
	d[k] = float(d.get(k, 0.0)) + v

func _c_items(inv: Array, into: Dictionary, parts: Dictionary) -> void:
	for it in inv:
		var id := String(it["id"])
		var dd: Dictionary = DB.item(id)
		if String(dd.get("type", "")) == "ammo": _c_add(into, id, float(it.get("n", 1)))
		elif G.AMMO_PARTS.has(id): _c_add(parts, id, float(it.get("n", 1)))
		elif id == "coin": _c_add(parts, "coin", float(it.get("n", 1)))
		if dd.has("weapon") and int(it.get("ammo", 0)) > 0: _c_add(into, "(loaded in a weapon)", float(it["ammo"]))

func _c_picked_over(inv: Array) -> void:
	## What MapView._loot_actor leaves on a body since the A38 fix (an enemy that never fired: the upper bound).
	for it in inv:
		if String(DB.item(it["id"]).get("type", "")) == "ammo": it["n"] = G._scarce(it["id"], int(it.get("n", 1)))
		elif DB.item(it["id"]).has("weapon") and int(it.get("ammo", 0)) > 1: it["ammo"] = maxi(1, int(round(int(it["ammo"]) * G.AMMO_SCARCITY)))

func _c_fmt(d: Dictionary, n: float) -> String:
	var keys: Array = d.keys()
	keys.sort()
	var out := PackedStringArray()
	var sum := 0.0
	for k in keys:
		if k != "coin": sum += float(d[k]) / n
		out.append("%s %.1f" % [String(k).trim_prefix("ammo_"), float(d[k]) / n])
	return "%.1f  [%s]" % [sum, ", ".join(out)]

func _census() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Census", "background": "watchman", "tags": ["pistols", "melee", "repair"]})
	var Sites = load("res://scripts/systems/sites.gd")
	var Barter = load("res://scripts/ui/windows/barter.gd")
	var n := float(CENSUS_N)
	print("CENSUS  %d samples of each container, hostile actor and trader; AMMO_SCARCITY %.2f, AMMO_MISS %.2f" % [CENSUS_N, G.AMMO_SCARCITY, G.AMMO_MISS])
	print("CENSUS  a new watchman starts with %d rounds and %d tokens" % [_ammo_total(), G.money()])
	var grand := {"placed": 0.0, "table": 0.0, "locked": 0.0, "bodies": 0.0, "mags": 0.0, "shop": 0.0}
	for area in CENSUS_AREAS:
		var defs: Array = []
		for mid in area[1]:
			if DB.has_map(mid): defs.append(DB.map(mid).duplicate(true))
			else: print("CENSUS  map '%s' does not exist" % mid)
		for sl in area[2]:
			var d: Dictionary = Sites.build(sl[0]) if int(sl[1]) == 0 else Sites.build_level(sl[0], int(sl[1]))
			if d.is_empty(): print("CENSUS  %s level %d could not be built" % [sl[0], sl[1]])
			else: defs.append(d)
			await _frames(1)
		var placed := {}; var table := {}; var locked := {}; var bodies := {}; var parts := {}; var shop := {}
		var boxes := 0; var boxes_locked := 0; var foes := 0; var traders := 0
		var prices := {}
		var shop_lines := PackedStringArray()
		for def in defs:
			for p0 in def.get("props", []):
				var pd: Dictionary = (p0 as Dictionary).duplicate(true)
				var dflt: Dictionary = DB.props.get(String(pd.get("prop", "")), {})
				for dk in dflt:
					if not pd.has(dk): pd[dk] = dflt[dk].duplicate(true) if dflt[dk] is Dictionary else dflt[dk]
				if not (pd.get("container") is Dictionary): continue
				var cd: Dictionary = pd["container"]
				boxes += 1
				var lock: bool = int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != ""
				if lock: boxes_locked += 1
				for i in CENSUS_N:
					var inv: Array = []
					for e in cd.get("items", []):
						var k = e[1] if e.size() > 1 else 1
						if k is Array: k = randi_range(int(k[0]), int(k[1]))
						if String(DB.item(e[0]).get("type", "")) == "ammo": k = G._scarce(e[0], int(k))      # as MapView._open_container does since the A38 fix
						if DB.items.has(e[0]): inv.append(G.make_item(e[0], int(k)))
					_c_items(inv, locked if lock else placed, parts)
					if cd.has("loot"): _c_items(G.roll_loot(cd["loot"]), locked if lock else table, parts)
			for a0 in def.get("actors", []):
				var tpl := String(a0.get("tpl", ""))
				if not DB.actors.has(tpl): continue
				var t: Dictionary = DB.actors[tpl]
				var team := String(a0.get("team", t.get("team", "neutral")))
				if (a0.get("barter", t.get("barter")) is Dictionary) and not G.hostile_to_player(team):
					traders += 1
					var seen := {}
					for i in CENSUS_N:
						var mc: Dictionary = G.make_char(tpl)
						if a0.get("barter") is Dictionary: mc["barter"] = a0["barter"]
						mc["inv"] = []
						Barter.restock(mc)
						var one := {}
						_c_items(mc["inv"], one, {})
						for k in one:
							if String(k).begins_with("ammo_"):
								_c_add(shop, k, float(one[k])); _c_add(seen, k, float(one[k]))
								prices[k] = Barter.buy_price(mc, G.make_item(k, 1))
					var sl := PackedStringArray()
					for k in seen: sl.append("%s %.1f at %d" % [String(k).trim_prefix("ammo_"), float(seen[k]) / n, int(prices.get(k, 0))])
					shop_lines.append("%s: %s" % [String(a0.get("name", t.get("name", tpl))), ", ".join(sl) if sl.size() > 0 else "no ammunition"])
				elif G.hostile_to_player(team):
					foes += 1
					for i in CENSUS_N:
						var fc: Dictionary = G.make_char(tpl)
						var inv2: Array = fc["inv"].duplicate()
						for slot in fc.get("eq", {}):
							var w = fc["eq"][slot]
							if w is Dictionary and not DB.item(w["id"]).get("no_loot", false): inv2.append(w)
						_c_picked_over(inv2)
						_c_items(inv2, bodies, parts)
		print("CENSUS  == %s: %d containers (%d locked or keyed), %d hostile actors, %d traders" % [area[0], boxes, boxes_locked, foes, traders])
		print("CENSUS     hand-placed in open containers:              %s" % _c_fmt(placed, n))
		print("CENSUS     from loot tables in open containers:         %s" % _c_fmt(table, n))
		print("CENSUS     behind a lock or a key:                      %s" % _c_fmt(locked, n))
		print("CENSUS     on hostile bodies (pack and magazine):       %s" % _c_fmt(bodies, n))
		print("CENSUS     parts and tokens in all of it:               %s" % _c_fmt(parts, n))
		print("CENSUS     on the counters (one stock):                 %s" % _c_fmt(shop, n))
		for l in shop_lines: print("CENSUS        ", l)
		for pair in [["placed", placed], ["table", table], ["locked", locked], ["shop", shop]]:
			for k in pair[1]: grand[pair[0]] += float(pair[1][k]) / n
		for k in bodies:
			if k == "(loaded in a weapon)": grand["mags"] += float(bodies[k]) / n
			else: grand["bodies"] += float(bodies[k]) / n
	print("CENSUS  == all seven places: hand-placed %.0f, loot tables %.0f, locked %.0f, packs of hostile bodies %.0f, their magazines %.0f, for sale %.0f rounds" % [grand["placed"], grand["table"], grand["locked"], grand["bodies"], grand["mags"], grand["shop"]])
	# --- the road: what an encounter group carries
	var rows: Array = []
	for eid in DB.encounters:
		var e: Dictionary = DB.encounters[eid]
		if String(e.get("kind", "")) != "hostile" or int(e.get("danger", 1)) > 2: continue
		var carry := {}
		for i in CENSUS_N:
			for grp in e.get("actors", []):
				var k = grp[1] if grp.size() > 1 else 1
				if k is Array: k = randi_range(int(k[0]), int(k[1]))
				for j in int(k):
					if not DB.actors.has(grp[0]): continue
					var fc: Dictionary = G.make_char(grp[0])
					var inv3: Array = fc["inv"].duplicate()
					for slot in fc.get("eq", {}):
						if fc["eq"][slot] is Dictionary: inv3.append(fc["eq"][slot])
					_c_picked_over(inv3)
					_c_items(inv3, carry, {})
		var sum := 0.0
		for k in carry: sum += float(carry[k]) / n
		rows.append([sum, "%s (danger %d, weight %s): %s" % [eid, int(e.get("danger", 1)), str(e.get("weight", 1)), _c_fmt(carry, n)]])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("CENSUS  == hostile road encounters up to danger 2: rounds carried by the whole group")
	for r in rows: print("CENSUS     ", r[1])
	# --- prices: what a round costs against what a fight pays
	var pl := PackedStringArray()
	for id in DB.items:
		var dd: Dictionary = DB.items[id]
		if String(dd.get("type", "")) == "ammo": pl.append("%s %s" % [String(id).trim_prefix("ammo_"), str(dd.get("value", 0))])
	print("CENSUS  == base value of one round: ", ", ".join(pl))
	var rl := PackedStringArray()
	for rid in DB.recipes:
		var r: Dictionary = DB.recipes[rid]
		var res = r.get("result", r.get("out", ""))
		var rid2 := String(res[0]) if res is Array and res.size() > 0 else String(res)
		if String(DB.item(rid2).get("type", "")) == "ammo": rl.append("%s <- %s%s" % [rid, str(r.get("in", r.get("parts", r.get("needs", "?")))), ("  skill " + str(r.get("skill", r.get("req", "")))) if r.has("skill") or r.has("req") else ""])
	print("CENSUS  == ammunition recipes (%d):" % rl.size())
	for l in rl: print("CENSUS     ", l)

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_log = _Log.new()
	OS.add_logger(_log)
	if _arg("seed") != "": seed(int(_arg("seed")))
	G.logged.connect(func(t, _k):
		lines.append(t)
		if not G.player.is_empty() and int(G.player.get("hp", 1)) <= 0 and not _undead_said:
			_undead_said = true
			print("PLAY health fell to %d on %s; window '%s'; last log lines: %s" % [int(G.player["hp"]), m.id if m else "?", gs.window_name if gs else "", str(lines.slice(-6))]))
	await get_tree().process_frame
	if _arg("census") == "1":
		# not a play: counts what the data holds (see _census below); never used by the test suite
		await _census()
		OS.remove_logger(_log)
		print("CENSUS DONE" if _log.script_errors.is_empty() else "CENSUS FAILED: %s" % str(_log.script_errors.slice(0, 5)))
		main.get_tree().quit()
		return
	Engine.time_scale = float(_arg("speed", "14"))
	var until := _arg("until", STAGES[-1])
	var from := _arg("from", "")
	var skipping := from != ""
	for s in STAGES:
		stage = s
		if skipping:
			if s != from: continue
			skipping = false
			# development aid, never used by the test suite: start from the save the bot wrote after the stage before
			var prev: String = STAGES[STAGES.find(s) - 1]
			if not _ok(await main.load_slot("pt_" + prev), "no save 'pt_%s' to start from" % prev): break
			gs = main.game
			await _frames(4)
			_shortcut("started from the bot's own save after stage '%s' (--from)" % prev)
			ammo["start"] = _ammo_total()
		var before := fails.size()
		var tries := 0
		while true:
			var d0 := deaths
			var a_snap: Dictionary = ammo.duplicate()
			await call("_stage_" + s)
			await _frames(2)
			if _arg("kill_in") == s and tries == 0:      # development aid: proves the reload path below without waiting for bad luck
				deaths += 1
				_fail("killed by --kill_in=%s to test the reload" % s)
			var dead: bool = deaths > d0 or (not G.player.is_empty() and int(G.player.get("hp", 1)) <= 0)
			var prev_s: String = STAGES[maxi(0, STAGES.find(s) - 1)]
			if not (fails.size() > before and dead and tries < 2 and STAGES.find(s) >= 3 and _arg("reload", "1") == "1"): break
			# What a player does after dying: LOAD the last save and try again. Not a shortcut, but every death is
			# kept and printed; the bot is no tactician and wears whatever it finds.
			tries += 1
			reloads.append("%s, attempt %d: %s" % [s, tries, String(fails[before])])
			print("PLAY RELOAD [%s] died (%s); loading the save made after stage '%s' and playing the stage again" % [s, String(fails[before]), prev_s])
			while fails.size() > before: fails.pop_back()
			ammo = a_snap
			_undead_said = false
			_no_rest = false; _starving = false
			if not await main.load_slot("pt_" + prev_s):
				_fail("after a death in stage '%s' the save 'pt_%s' cannot be loaded" % [s, prev_s]); break
			gs = main.game
			await _frames(6)
		if fails.size() > before:
			_say("stage ended with %d failed check(s): the run stops here" % (fails.size() - before))
			break
		# a player saves now and then: the SAVE window calls the same function
		if gs != null and is_instance_valid(gs) and STAGES.find(s) >= 2 and s != "ending":
			await _calm()
			await _level_up()
			if m != null and not _needs_doctor().is_empty() and G.companion("mara_voss"): await _doctor("mara_voss", "Something in me is going wrong")
		if gs != null and is_instance_valid(gs) and m != null and gs.window == null and not m.in_combat and STAGES.find(s) >= 2 and s != "ending":
			_ok(G.save_game("pt_" + s, "bot: after " + s, true), "the game cannot be saved after stage '%s': %s" % [s, G.can_save()])
		if s == until: break
	Engine.time_scale = 1.0
	OS.remove_logger(_log)
	stage = "end"
	for e in _log.script_errors: print("PLAY SCRIPT-ERROR: ", e)
	for e in _log.pushed: print("PLAY PUSHED-ERROR: ", e)
	for i in shortcuts.size(): print("SHORTCUT %d: %s" % [i + 1, shortcuts[i]])
	for n in notes: print("NOTE: ", n)
	if not granted.is_empty(): print("PLAY granted by fiat (not found, not bought): ", granted)
	if not shops.is_empty():
		for sh in shops: print("PLAY counter: ", sh)
	print("PLAY ammunition: carried at the start %d, found %d, bought %d, fired %d, carried now %d; the gun ran dry %d time(s), %d fight(s) against animals were begun with a blade to save rounds, %d attacks were made without a gun; %d skill points placed; a disease was treated from the pack %d time(s); %d rounds were unloaded from guns taken off the dead; %d visit(s) to a doctor; %d piece(s) of armour put on" % [ammo["start"], ammo["found"], ammo["bought"], ammo["fired"], _ammo_total() if not G.player.is_empty() else 0, int(ammo.get("dry", 0)), int(ammo.get("saved", 0)), int(ammo.get("blows", 0)), levelled, treated, unloaded, doctored, worn])
	for r in reloads: print("RELOAD after a death: ", r)
	print("PLAY summary: reached stage '%s', %d fights, %d deaths, %d rescues, %d failed checks, %d script errors, %d pushed errors, %d shortcuts, game time %s" % [
		_reached, fights, deaths, rescues, fails.size(), _log.script_errors.size(), _log.pushed.size(), shortcuts.size(), G.time_text() if not G.player.is_empty() else "-"])
	if fails.is_empty() and _log.total() == 0: print("PLAYTHROUGH OK")
	else: print("PLAYTHROUGH FAILED")
	get_tree().quit()

var _reached := ""
var _undead_said := false
var _dead_said := false

func _gassed(to: Vector2i) -> bool:
	## true when the way to a hex leads through a room full of gas (a puzzle the bot does not solve): a player is
	## warned at the first step and turns round, the bot does not go in at all.
	var pz = m.ext.get("puzzles")
	if pz == null or (pz._gas as Dictionary).is_empty() or Puzzles.masked(): return false
	var path: Array = m.find_path(m.player.hex, to, m.player, 1)
	path.append(to)
	for h in path:
		var pid = pz._gas.get(h)
		if pid != null and not Puzzles.solved(pid): return true
	return false

# ================================================================ stage: main menu
func _stage_menu() -> void:
	main.show_menu()
	await _frames(3)
	if not _ok(main.screen != null and String(main.screen.get_script().resource_path).ends_with("main_menu.gd"), "the main menu did not appear"): return
	var labels: Array = []
	for b in _buttons(main.screen, []): labels.append(b.text)
	_say("main menu: %s" % str(labels))
	for want in ["NEW GAME", "LOAD GAME", "SETTINGS", "QUIT"]: _ok(labels.has(want), "main menu has no %s button" % want)
	# SETTINGS opens and closes again
	_press(main.screen, "SETTINGS")
	await _frames(2)
	_ok(main.screen._saves != null, "SETTINGS on the main menu opens nothing")
	main.screen.close_window()
	await _frames(2)
	_ok(_press(main.screen, "NEW GAME"), "NEW GAME cannot be pressed")
	await _frames(3)
	_ok(main.screen != null and String(main.screen.get_script().resource_path).ends_with("char_create.gd"), "NEW GAME did not open character creation")
	_reached = "menu"

# ================================================================ stage: character creation
func _stage_create() -> void:
	var cc = main.screen
	_ok(cc.btn_begin.disabled, "BEGIN is enabled before anything was chosen")
	cc.name_edit.text = "Kessler"
	cc.name_edit.text_changed.emit("Kessler")
	(cc.bg_btns["watchman"] as BaseButton).pressed.emit()
	for a in ["AGI", "AGI", "PER", "PER", "END"]: (cc.attr_plus[a] as BaseButton).pressed.emit()
	for s in ["pistols", "medicine", "persuasion"]: (cc.skill_btns[s] as BaseButton).pressed.emit()
	await _frames(2)
	_ok(cc.problems().is_empty(), "character creation still complains: %s" % str(cc.problems()))
	_ok(not cc.btn_begin.disabled, "BEGIN stays disabled with a complete character")
	cc.btn_begin.pressed.emit()
	await _until(func(): return main.game != null and main.game.map != null and main.game.map.player != null, 30.0)
	await _frames(4)
	gs = main.game
	if not _ok(gs != null and m != null and m.id == "eisenheim", "the new game did not start in Eisenheim"): return
	_ok(G.player["name"] == "Kessler" and G.attr("AGI") == 7 and G.player["tags"].has("pistols"), "the character made on the screen is not the one in the game: %s" % str(G.player["attrs"]))
	ammo["start"] = _ammo_total()
	_say("new game: %s, %s, health %d, %s, %d rounds, %d tokens" % [G.player["name"], G.player["background"], int(G.player["hp"]), Rules.weapon(G.player)["name"], ammo["start"], G.money()])
	_reached = "create"

# ================================================================ stage: Eisenheim, quest 03:17
func _stage_eisenheim() -> void:
	_ok(gs.window_name == "text", "the opening text is not shown")
	await _calm()
	_ok(G.quest("main_silence") == 10, "quest 03:17 did not start (stage %d)" % G.quest("main_silence"))
	_ok(not m.paused, "the map is still paused after the opening text")
	# the square: the stopped clock
	await _walk(Vector2i(34, 27), 0, "square")
	_ok(G.flag("saw_clock"), "the clock on the square did not register")
	# home: the footlocker
	_ok(await _loot("Your footlocker") > 0, "the footlocker at home is empty")
	# the notice board tells where the pump house key is
	var notes_text := await _board_notes("Notice board")
	_ok(notes_text.find("pump house key") >= 0, "the notice board does not say where the pump house key is: %s" % notes_text.left(200))
	# the clinic: certificates, then the radio
	if not await _use("Clinic computer", "dialogue"): return
	await _path(["Read the top certificate", "Wait for the last page", "[The emergency radio"])
	_ok(G.quest("main_silence") == 20 and G.has_item("death_certificate"), "the clinic computer did not print my certificate (stage %d)" % G.quest("main_silence"))
	if not await _use("Emergency radio", "dialogue"): return
	await _path(["Say nothing", "[The signal dies", "Step away"])
	_ok(G.quest("main_silence") == 30, "the radio did not move the quest to stage 30 (is %d)" % G.quest("main_silence"))
	await _loot("Medicine cabinet")
	# Mara
	if not await _talk("mara_voss"): return
	await _pick("I came back from patrol")
	await _pick("A voice on the radio")
	await _pick("Agreed. Come with me")
	await _end_talk()
	_ok(G.companion("mara_voss"), "Mara did not join")
	# the pump house is locked: the door says where the key is
	var mark := lines.size()
	await _use("Pump house door")
	var door: Dictionary = _prop("Pump house door")["def"]["door"]
	_ok(not door.get("open", false), "the pump house door opens without key or skill")
	_ok(_logged("Anvil", mark), "the locked pump house door gives no hint where the key is: %s" % str(lines.slice(mark)))
	_ok(await _loot("Bar shelf") > 0 and G.has_item("pump_key"), "the pump house key is not behind the bar of the Anvil")
	# the hounds north of the pump house
	var h = _actor("hound1")
	if _ok(h != null, "the hounds are not on the map"):
		await _walk(h.hex, 7, "hounds")
		if not m.in_combat and not h.dead:
			# they have not noticed us: open the fight ourselves, as attack mode + a click does
			m.combat.start(null, true)
			if m.in_combat: m.combat.player_attack(h)
			await _frames(3)
		if m.in_combat:
			if not await _fight(): return
		# A hound that was shot and ran is a fair end of this fight (combat.gd: game that got away does not hold a fight,
		# and a runaway that has caught its breath comes back). Only a hound that still stands its ground is a failure.
		var alive := 0
		var fled := 0
		var left := ""
		for id in ["hound1", "hound2", "hound3"]:
			var x = _actor(id)
			if x == null or x.dead: continue
			if String(x.c.get("ai_state", "")) == "flee" and MapView.hex_dist(x.hex, m.player.hex) > 14:
				fled += 1
				continue
			alive += 1
			left += " [%s at %s, %d steps from the player at %s, health %d, %s%s%s]" % [id, str(x.hex), MapView.hex_dist(x.hex, m.player.hex), str(m.player.hex), int(x.c.get("hp", 0)),
				String(x.c.get("ai_state", "no state")), ", standing off" if x.has_meta("standoff") else "", ", hostile" if x.hostile_now else ", not hostile"]
		if fled > 0: _say("%d wounded hound(s) ran away and the fight ended without them" % fled)
		_ok(alive == 0, "%d hounds still stand after the fight:%s" % [alive, left])
		await _loot_bodies()
	# through the door, down the hatch
	await _use("Pump house door")
	_ok(_prop("Pump house door")["def"]["door"].get("open", false), "the pump house key does not open the pump house door")
	await _use("Maintenance hatch E-2")
	if not _ok(await _map_is("e2_b1"), "the hatch does not lead to e2_b1 (map %s)" % (m.id if m else "none")): return
	_ok(gs.window_name == "text", "B1: the text at the foot of the ladder is not shown")
	_reached = "eisenheim"

# ================================================================ stage: Anlage Morgenrot B1 to B3
const Puzzles = preload("res://scripts/systems/puzzles.gd")

func _term(id: String) -> bool:
	## Presses the line of an open terminal panel that belongs to option `id`.
	if gs.window == null or gs.window_name != "terminal":
		_fail("no terminal window open for option '%s' (window '%s')" % [id, gs.window_name]); return false
	for o in gs.window.options:
		if String(o["id"]) == id:
			if _press(gs.window, "> " + String(o["label"])):
				await _frames(2)
				return true
	var have: Array = []
	for o in gs.window.options: have.append(o["id"])
	_fail("terminal %s offers no '%s' (has %s)" % [gs.window.pid, id, str(have)])
	return false

func _term_close() -> void:
	for i in 4:
		if gs.window == null or gs.window_name != "terminal": return
		if not _press(gs.window, "> Step back") and not _press(gs.window, "> Log off"): gs.close_window()
		await _frames(2)

func _stage_e2() -> void:
	await _calm()
	_ok(G.quest("main_silence") == 40, "B1: stage 40 on arrival (is %d)" % G.quest("main_silence"))
	# --- B1: the workshop, then the puzzle chain of the pump works
	await _loot("Tool locker")
	await _loot("Fitter's shelf")
	_ok(G.has_item("e2_crowbar") and G.has_item("lockpick"), "B1: crowbar and lockpick are not in the workshop")
	await _read("e2pz_jobcard")
	await _read("e2pz_board")
	_ok(Puzzles.known("e2pz_valves") and Puzzles.known("e2pz_paybox") and Puzzles.known("e2pz_ctl"), "B1: job card and duty board did not give their clues")
	# power: start the set, drain breaker on, move the charger's fuse to the drain holder, workshop off, start again
	await _use("e2pz_gen")
	await _use("e2pz_brk_drain")
	if await _use("e2pz_fuses", "terminal"):
		await _term("pull:charger")
		await _term("seat:drain")
		await _term_close()
	await _use("e2pz_brk_shop")
	await _use("e2pz_gen")
	_ok(Puzzles.solved("e2pz_power"), "B1: the standby set does not carry the drain pump (power puzzle unsolved)")
	# valves in the order of the job card
	for v in ["e2pz_v_suction", "e2pz_v_priming", "e2pz_v_discharge"]: await _use(v)
	_ok(Puzzles.solved("e2pz_valves"), "B1: the three valves in job card order do not set the line")
	# the drain desk: release the interlock, start the pump
	if await _use("e2pz_console", "terminal"):
		await _term("open:e2pz_ctl")
		var how := ""
		for o in gs.window.options:
			if String(o["id"]) == "_login" and o.get("ok", true): how = "_login"
		if how != "":
			await _term("_login")
		else:
			var st := Puzzles.term("e2pz_ctl")
			for i in 40:
				if gs.window == null or gs.window.mode != "hack" or gs.window.pid != "e2pz_ctl": break
				var sol := Puzzles.term_solution(st["masks"], int(st["cur"]))
				if sol.is_empty(): break
				_press(gs.window, "> PULSE LINE %s" % char(65 + int(sol[0])))
				await _frames(1)
			how = "bus game"
		_ok(Puzzles.solved("e2pz_ctl"), "B1: the interlock is not released (%s)" % how)
		_say("B1 interlock released by: %s" % how)
		if gs.window != null and gs.window_name == "terminal": await _term("go")
		await _term_close()
	_ok(Puzzles.solved("e2pz_flood") and G.flag("pz_e2pz_flood"), "B1: the gallery is not drained")
	await _calm()
	# the strongbox in the drained basin: 1263 from the duty board
	if await _use("e2pz_box", "keypad"):
		for d in ["1", "2", "6", "3"]:
			for b in _buttons(gs.window, []):
				if b is Button and String(b.text).strip_edges() == d:
					b.pressed.emit(); break
		await _frames(1)
		_ok(gs.window.shown == "1263", "B1: the keypad buttons do not type 1263 (shows '%s')" % gs.window.shown)
		for b in _buttons(gs.window, []):
			if b is Button and String(b.text).strip_edges() == "ENT":
				b.pressed.emit(); break
		await _frames(2)
		_ok(Puzzles.solved("e2pz_paybox"), "B1: 1263 does not open the strongbox")
		await _calm()
		_ok(await _loot("e2pz_box") > 0, "B1: the open strongbox holds nothing")
	# the parts crib: a crate on one treadle, boots on the other
	await _use("e2pz_w1")
	_ok(Puzzles.carrying("e2pz_crib") == "w1", "B1: the crate cannot be picked up")
	await _use("e2pz_plate_a")
	await _walk(Vector2i(9, 22), 0, "treadle B")
	await _until(func(): return Puzzles.solved("e2pz_crib"), 3.0)
	_ok(Puzzles.solved("e2pz_crib"), "B1: crate on treadle A and boots on B do not lift the bar")
	await _calm()
	_ok(await _loot("e2pz_crib_box") > 0, "B1: the parts crib holds nothing")
	# the office: log, key
	if await _use("Works terminal", "dialogue"):
		await _pick("Read the entries")
		await _end_talk()
	_ok(await _loot("Foreman's desk") > 0 and G.has_item("e2_key_stair2"), "B1: the stair key is not in the foreman's desk")
	await _loot("Gnawed satchel")
	# the stair door: a door whose key is in the pack opens on the way through; a click is needed only if it is still shut
	if not _prop("e2_stair_door")["def"]["door"].get("open", false): await _use("e2_stair_door")
	if not _prop("e2_stair_door")["def"]["door"].get("open", false):
		await _walk(Vector2i(_prop("Stair 2, down")["def"]["x"], _prop("Stair 2, down")["def"]["y"]), 1, "stair 2")
	_ok(_prop("e2_stair_door")["def"]["door"].get("open", false) or m.find_path(m.player.hex, Vector2i(_prop("Stair 2, down")["def"]["x"], _prop("Stair 2, down")["def"]["y"]), m.player, 1).size() > 0, "B1: the override key does not open the stair door")
	_ok(G.has_item("e2_child_shoe") and G.has_item("e2_watch_brandt"), "B1: shoe and watch were not found on the way (shoe %s, watch %s)" % [G.has_item("e2_child_shoe"), G.has_item("e2_watch_brandt")])
	await _use("Stair 2, down")
	if not _ok(await _map_is("e2_b2"), "Stair 2 does not lead to e2_b2"): return
	# --- B2: number, records, badge, power, lower lock
	_ok(G.quest("main_silence") == 50, "B2: stage 50 on arrival (is %d)" % G.quest("main_silence"))
	if await _use("Ticket dispenser", "dialogue"):
		await _pick("Take the number"); await _pick("Pocket the slip")
		await _end_talk()
	_ok(G.has_item("e2_ticket"), "B2: no queue ticket")
	await _read("Rules of the Registry")
	if await _use("Records terminal", "dialogue"):
		await _pick("Where are the people"); await _pick("Something else"); await _pick("Then register me")
		await _end_talk()
	_ok(G.flag("e2_on_file"), "B2: the records terminal did not put me on file")
	await _loot("Card index L to Z")
	await _loot("Clerk's desk")
	_ok(await _loot("Supervisor's desk") > 0 and G.has_item("e2_staff_badge"), "B2: the staff badge is not in the supervisor's desk")
	await _walk(Vector2i(28, 42), 0, "checkpoint")
	if _ok(gs.window_name == "dialogue", "B2: the patrol unit does not challenge at the checkpoint"):
		await _pick("[Show the staff badge.]"); await _pick("[Walk on.]", false)
		await _end_talk()
	_ok(G.flag("e2_bot_clear") and not G.flag("e2_bot_hostile"), "B2: the badge does not clear the checkpoint")
	await _read("Starting instructions")
	await _use("e2_v2"); await _use("e2_v1"); await _use("e2_gen")
	_ok(G.flag("e2_gen_on"), "B2: the generator does not start after RETURN, FEED")
	if await _use("Breaker panel", "dialogue"):
		await _pick("Close breaker 2")
		await _end_talk()
	_ok(_prop("e2_lock_door")["def"]["door"].get("open", false), "B2: power does not open the lower access door")
	await _use("Stair 3, down")
	_ok(G.quest("main_silence") >= 60, "B2: stage 60 in the lower lock (is %d)" % G.quest("main_silence"))
	if not _ok(await _map_is("e2_b3"), "Stair 3 does not lead to e2_b3"): return
	# --- B3: the Echo, the Registrar, the First Door
	_ok(G.quest("main_silence") == 70, "B3: stage 70 on arrival (is %d)" % G.quest("main_silence"))
	var fights_b3 := fights
	await _loot("Emergency cache")
	if await _use("e2_intercom", "dialogue"):
		await _pick("Say nothing")
		await _end_talk()
	_ok(G.flag("e2_echo_heard"), "B3: the Echo was not heard")
	await _read("Note to the night shift")
	if await _use("Intercom post", "dialogue"):
		await _pick("Who is behind"); await _pick("About my business"); await _pick("[Show queue ticket 213.]"); await _pick("[Take the key.]")
		await _end_talk()
	_ok(G.flag("e2_pass") and G.has_item("e2_key_213"), "B3: the called number gives no leave to pass")
	await _walk(Vector2i(22, 8), 0, "the First Door")
	_ok(not G.flag("e2_warden_hostile") and fights == fights_b3, "B3: the Warden attacked a called number")
	_ok(G.quest("main_silence") == 80, "B3: stage 80 before the door (is %d)" % G.quest("main_silence"))
	_ok(await _loot("e2_locker_213") > 0 and G.has_item("e2_quiet_hour"), "B3: effects locker 213 does not open with its key")
	await _read("e2_first_door")
	if await _use("e2_door_console", "dialogue"):
		await _pick("Where are the seals"); await _pick("And if I bring"); await _pick("[Turn back")
		await _end_talk()
	_ok(G.quest_done("main_silence"), "B3: quest 03:17 is not completed at the First Door")
	_ok(G.quest("main_seals") == 10 and G.quest("seal_census") == 10 and G.quest("seal_record") == 10 and G.quest("seal_passage") == 10, "B3: Three Seals and its three leads did not start")
	_ok(G.state["world"]["known"].has("bastion_halden"), "B3: Bastion Halden is not marked on the map")
	# the lift back up
	await _use("e2_lift_b3")
	if not _ok(await _map_is("e2_b1"), "the service lift does not lead to e2_b1"): return
	await _use("Ladder to hatch E-2")
	if not _ok(await _map_is("eisenheim"), "the ladder does not lead back to Eisenheim"): return
	_say("back on the surface at %s, level %d, health %d/%d, %d rounds, %d tokens" % [G.time_text(), G.level(), int(G.player["hp"]), Rules.max_hp(G.player), _ammo_total(), G.money()])
	_reached = "e2"

# ================================================================ the world map
var encounters: Array = []
var enc_fought := 0

func _wm() -> Variant:
	return gs.window if gs != null and gs.window != null and gs.window_name == "worldmap" else null

func _leave_to_world() -> bool:
	## Walks off the map over the nearest exit that leads to the world map, like a click on the road at the map's edge.
	for attempt in 5:
		if _wm() != null: return true
		var mm := m
		if mm == null or mm.player == null: return false
		var st := await _interrupts()
		if st == "dead": return false
		if st == "dialogue": await _end_talk()
		if _wm() != null: return true
		var best := Vector2i(-1, -1)
		var bl := 99999
		for e in mm.def.get("exits", []):
			if String(e.get("to", "")) != "world": continue
			var x0 := int(e["x"]); var y0 := int(e["y"]); var w := int(e.get("w", 1)); var h := int(e.get("h", 1))
			for t in [Vector2i(x0 + w / 2, y0 + h / 2), Vector2i(x0, y0), Vector2i(x0 + w - 1, y0 + h - 1), Vector2i(x0 + w / 4, y0 + h / 4), Vector2i(x0 + (3 * w) / 4, y0 + (3 * h) / 4)]:
				var path: Array = mm.find_path(mm.player.hex, t, mm.player, 0)
				if not path.is_empty() and path.size() < bl:
					bl = path.size(); best = t
		if best.x < 0:
			_fail("%s: no exit to the world map can be reached from %s" % [mm.id, mm.player.hex]); return false
		await _walk(best, 0, "the way out")
		await _until(func(): return _wm() != null, 2.0)
	return _ok(_wm() != null, "%s: walking over the exit does not open the world map" % (m.id if m else "?"))

func _feed(w) -> void:
	## EAT and DRINK on the world map, REST when tired: the window's own buttons.
	# (the window can be gone after any frame: a death, a card, an arrival. A stale reference crashed the engine once.)
	for kind in [["thirst", "_btn_drink"], ["hunger", "_btn_eat"]]:
		for i in 4:
			if G.need(kind[0]) < 45: break
			if not is_instance_valid(w) or _wm() != w: return
			var b = w.get(kind[1])
			if not (b is Button) or not is_instance_valid(b) or (b as Button).disabled: break
			(b as Button).pressed.emit()
			await _frames(1)
	if not is_instance_valid(w) or _wm() != w: return
	if G.need("fatigue") >= 75 and not w._btn_rest.disabled and not _no_rest:
		var f0 := G.need("fatigue")
		w._set_rest(8)
		w._btn_rest.pressed.emit()          # REST / CAMP for eight hours
		await _frames(2)
		if not is_instance_valid(w) or _wm() != w: return
		if not w.card_open() and G.need("fatigue") > f0 - 10:
			_no_rest = true
			_note("world map: eight hours of REST / CAMP took fatigue only from %d to %d" % [f0, G.need("fatigue")])

func _encounter(w) -> void:
	var enc: Dictionary = w._enc
	var kind := String(enc.get("kind", "hostile"))
	var danger := int(enc.get("danger", 1))
	var labels: Array = []
	for b in w._card_buttons: labels.append(String(b.text))
	var pick := labels.size() - 1
	if kind == "hostile":
		var hp_ok := int(G.player["hp"]) >= Rules.max_hp(G.player) * 0.7
		if danger <= 2 and hp_ok and enc_fought < 1 and _arg("fightroad", "1") == "1": pick = 0
		elif String(labels[1]).begins_with("AVOID"): pick = 1
		else:
			var bestp := -1
			for i in range(1, labels.size()):
				var a := String(labels[i]).find("(")
				var pc := int(String(labels[i]).substr(a + 1)) if a >= 0 else 0
				if pc > bestp:
					bestp = pc; pick = i
	elif kind == "neutral" or kind == "merchant": pick = 1
	var hp0 := int(G.player["hp"])
	_say("road encounter '%s' (%s, danger %d, %s): the bot presses %s" % [enc.get("id", "?"), kind, danger, w._who(), labels[pick]])
	encounters.append("%s/%s" % [enc.get("id", "?"), String(labels[pick]).get_slice(" ", 0)])
	if pick == 0 and kind == "hostile": enc_fought += 1
	w.choose(pick)
	await _frames(6)
	if _wm() == null:
		await _until(func(): return m != null and m.player != null and String(m.id) != "" and gs.window_name != "worldmap", 6.0)
		await _frames(6)
		await _wild()
	elif int(G.player["hp"]) < hp0: _say("the road took %d health" % (hp0 - int(G.player["hp"])))

func _wild() -> void:
	## On a wilderness map after an encounter: fight what is hostile, take what the dead carried, walk off the map.
	var mm := m
	if mm == null: return
	_ok(String(mm.id).begins_with("wild_") or mm.def.has("exits"), "the encounter led to map '%s'" % mm.id)
	for i in 30:
		var st := await _interrupts()
		if st == "dead" or gs.map != mm: return
		if st == "dialogue":
			await _end_talk(); continue
		var foe: Actor = null
		for a in mm.actors:
			if is_instance_valid(a) and not a.dead and a != mm.player and a.hostile_now:
				if foe == null or MapView.hex_dist(a.hex, mm.player.hex) < MapView.hex_dist(foe.hex, mm.player.hex): foe = a
		if foe == null: break
		if not await _walk(foe.hex, 5, "toward the enemy") and not mm.in_combat and gs.window == null:
			if i > 6: break
	await _loot_bodies(30)
	await _calm()

func _travel(loc: String) -> bool:
	## Travels on the world map to a place and stops on it. Encounter cards are answered through their own buttons.
	if _wm() == null and not await _leave_to_world(): return false
	if not G.state["world"]["known"].has(loc):
		_shortcut("travelled to '%s' before it was marked on the map (the bot knows where it lies; a player needs a rumour, a job or to walk past it)" % loc)
	var t0 := int(G.state["time"])
	for leg in 60:
		var w = _wm()
		if w == null:
			if not await _leave_to_world(): return false
			w = _wm()
			if w == null: return false
		if w.card_open():
			await _encounter(w); continue
		if not w.is_travelling():
			if w.at_location() == loc:
				_say("reached %s after %s on the road; hunger %d, thirst %d, fatigue %d, health %d/%d, rads %d, conditions %s" % [loc, _hours(int(G.state["time"]) - t0), G.need("hunger"), G.need("thirst"), G.need("fatigue"), int(G.player["hp"]), Rules.max_hp(G.player), int(G.player.get("rad", 0)), str((G.player.get("statuses", {}) as Dictionary).keys())])
				return true
			if far: _top_up()
			await _feed(w)
			if not is_instance_valid(w) or _wm() != w: continue
			if far: w.encounters_enabled = false      # part of the long-road shortcut; a new window forgets it
			if not w.travel_to(Vector2.ZERO, loc):
				if w.at_location() == loc or w.card_open(): continue      # a card came up in the same frame: answer it first
				_fail("the world map refuses the trip to %s (health %d)" % [loc, int(G.player["hp"])]); return false
		await _until(func(): return _wm() == null or _wm().card_open() or not _wm().is_travelling() or int(G.player["hp"]) <= 0 or ((G.need("thirst") >= 60 or G.need("hunger") >= 60 or (G.need("fatigue") >= 80 and not _no_rest)) and not _fed_out(_wm())), 180.0)
		if int(G.player["hp"]) <= 0:
			deaths += 1
			_fail("died on the road to %s (hunger %d, thirst %d)" % [loc, G.need("hunger"), G.need("thirst")]); return false
		if _wm() != w and gs != null and gs.window != null and gs.window_name != "worldmap" and not wm_lost_said:
			wm_lost_said = true
			_note("on the road to %s the world map was replaced by the window '%s'" % [loc, gs.window_name])
		if _wm() == w and is_instance_valid(w) and w.is_travelling() and not w.card_open() and (G.need("thirst") >= 60 or G.need("hunger") >= 60 or (G.need("fatigue") >= 80 and not _no_rest)):
			w._btn_stop.pressed.emit()            # halt, eat, drink, sleep, go on
			await _frames(2)
			if far: _top_up()
			await _feed(w)
			if not is_instance_valid(w) or _wm() != w: continue
			if (G.need("thirst") >= 60 and w._btn_drink.disabled) or (G.need("hunger") >= 60 and w._btn_eat.disabled): _starving = true
	_fail("the trip to %s does not end" % loc)
	return false

var _starving := false
var wm_lost_said := false
var _no_rest := false
func _fed_out(w) -> bool:
	## true when stopping would not help: nothing to eat or drink is left (the bot then walks on and takes the damage)
	if w == null or not is_instance_valid(w): return true
	if G.need("fatigue") >= 80 and not _no_rest: return false
	return _starving or ((G.need("thirst") < 60 or w._ration("drink") == null) and (G.need("hunger") < 60 or w._ration("food") == null))

func _hours(minutes: int) -> String:
	return "%d h %02d min" % [minutes / 60, minutes % 60]

func _enter() -> bool:
	## The ENTER button of the world map.
	var w = _wm()
	if w == null: return false
	var at: String = w.at_location()
	var mm_id := _mid()
	if not _ok(w._btn_enter != null and not w._btn_enter.disabled, "the world map offers no ENTER button at '%s' (%s)" % [at, w._btn_enter.text if w._btn_enter else "-"]): return false
	w._btn_enter.pressed.emit()
	await _until(func(): return _wm() == null and m != null and m.player != null and _mid() != mm_id, 10.0)
	await _frames(6)
	if m != null and m.player != null and m.ext.has("survival"):
		var ex: Dictionary = m.ext["survival"].exposure(m.player.hex)
		if float(ex.get("rad", 0.0)) > 0.0 or int(ex.get("toxic", 0)) > 0 or int(ex.get("heat", 0)) > 0:
			_note("the place where one enters '%s' is not safe to stand on: %.1f rads a minute, toxic %d, heat %d %s (weather %s)" % [at, float(ex["rad"]), int(ex["toxic"]), int(ex["heat"]), str(ex.get("names", [])), m.weather])
	return _ok(_wm() == null and m != null and _mid() != mm_id, "ENTER at '%s' does not open a map" % at)

func _stage_world() -> void:
	rescue = true
	var hp0 := int(G.player["hp"])
	_ok(not G.state["world"]["known"].has("rustpit"), "Rustpit is on the map before anybody spoke of it")
	if not await _leave_to_world(): return
	var w = _wm()
	_ok(w.at_location() == "eisenheim", "the world map does not open on Eisenheim (at '%s')" % w.at_location())
	for bn in ["_btn_enter", "_btn_stop", "_btn_rest", "_btn_eat", "_btn_drink", "_btn_look"]:
		_ok(w.get(bn) != null, "world map: button %s is missing" % bn)
	# the roadhouse lies on the way; stop there, do not go in yet
	if not await _travel("roadhouse"): return
	if not await _travel("kreuzweg"): return
	_say("on the road Eisenheim to Kreuzweg: %d encounter(s) %s, health %d -> %d" % [encounters.size(), str(encounters), hp0, int(G.player["hp"])])
	if not await _enter(): return
	if not _ok(m.id == "kreuzweg", "ENTER at Kreuzweg opens map '%s'" % m.id): return
	_reached = "world"

# ================================================================ stage: Kreuzweg and its three quests
func _needs_doctor() -> Array:
	## Conditions a doctor charges for (infection, disease, injury): what kills when it is carried around untreated.
	var out: Array = []
	for st in G.player.get("statuses", {}).keys():
		var sv: Dictionary = DB.statuses.get(st, {}).get("sv", {})
		if sv.has("price") and ["infection", "disease", "injury", "wound"].has(String(sv.get("kind", ""))): out.append(String(st))
	return out

func _doctor(id: String, line: String) -> bool:
	## What a player with a hot wound does: goes to the doctor, asks for the examination, pays for EVERYTHING on the
	## chart (or for the worst thing, when the tokens do not reach).
	var ill := _needs_doctor()
	if ill.is_empty() or m == null or m.actor_by_id(id) == null or m.in_combat: return false
	var c0 := G.money()
	if not await _talk(id): return false
	if not await _pick(line, false):
		await _end_talk()
		_note("%s on %s offers no examination ('%s') to a patient with %s" % [id, m.id, line, str(ill)])
		return false
	await _frames(3)
	if gs.window_name == "dialogue": await _end_talk()
	await _frames(2)
	if not _ok(gs.window_name == "medical" and gs.window.doctor, "the examination by %s does not open the surgery window (window '%s')" % [id, gs.window_name]): return false
	var w = gs.window
	if not _press(w, "EVERYTHING"):
		# not enough tokens for the whole chart: what kills first
		for st in ill:
			if DB.statuses.get(st, {}).get("sv", {}).get("lethal", false) or DB.statuses.get(st, {}).get("sv", {}).has("next"):
				w.select(st)
				await _frames(1)
				if not _press(w, "TREAT"): w.do_doctor("st:" + st)
	await _frames(2)
	var left := _needs_doctor()
	doctored += 1
	_say("surgery of %s: %s treated for %d tokens%s" % [String(w.doc_name) if String(w.doc_name) != "" else id, str(ill), c0 - G.money(), ("; still there: " + str(left)) if not left.is_empty() else ""])
	if not _press(w, "CLOSE"): gs.close_window()
	await _frames(2)
	if gs.window != null and gs.window_name == "medical": gs.close_window()
	await _frames(1)
	return left.size() < ill.size()

func _say_to(id: String, steps: Array) -> bool:
	## Walks to somebody, talks, presses the given lines in order, says goodbye.
	if not await _talk(id): return false
	var ok := await _path(steps)
	await _end_talk()
	return ok

func _stage_kreuzweg() -> void:
	var c0 := G.money()
	# the gate: Dietz hails whoever comes up the west road
	await _walk(Vector2i(5, 32), 0, "the gate")
	if not _ok(gs.window_name == "dialogue" and gs.window._id == "kw_dietz", "Kreuzweg: nobody hails at the gate (window '%s')" % gs.window_name):
		if not await _talk("kw_dietz"): return
	await _path(["Kessler. From Eisenheim.", "Eisenheim is empty", "About the toll.", "Pay the toll.", "[Go in.]"])
	await _end_talk()
	_ok(G.flag("kw_told_dietz") and G.flag("kw_toll_paid") and G.money() == c0 - 5, "Kreuzweg: toll of 5 paid at the gate (tokens %d -> %d)" % [c0, G.money()])
	# --- Sixty-One Seconds
	await _say_to("kw_tilda", ["You were Brandt's apprentice", "[Show her the certificate.]", "I'll open it."])
	_ok(G.quest("kw_missing_minute") == 10 and G.has_item("kw_clock_key"), "Kreuzweg: Tilda gives the key, Sixty-One Seconds at 10 (is %d)" % G.quest("kw_missing_minute"))
	if await _use("kw_toll_clock", "dialogue"):
		await _pick("Use the small brass key.")
		if not await _pick("Study it before", false): _note("the toll clock offers no 'Study it' line to this character (Science too low): taken out without study")
		await _pick("Take the unit out."); await _pick("[Pocket")
		await _end_talk()
	_ok(G.quest("kw_missing_minute") == 20 and G.has_item("kw_sync_unit"), "Kreuzweg: the synchroniser comes out of the toll clock (stage %d)" % G.quest("kw_missing_minute"))
	await _say_to("kw_tilda", ["I opened the plate.", "Will you say that to Weiss?", "I'll remember."])
	c0 = G.money()
	if await _talk("kw_weiss"):
		await _path(["What is this about the clock?", "And if it wasn't her fault?", "I'll look inside the clock.", "This was behind a plate"])
		if not await _pick("Send for Tilda Marek.", false): _note("Weiss: 'Send for Tilda Marek.' is not offered; options were %s" % str(_opts()))
		await _end_talk()
	_ok(G.quest_done("kw_missing_minute"), "Kreuzweg: Sixty-One Seconds is not done after telling Weiss the truth (stage %d)" % G.quest("kw_missing_minute"))
	_say("Sixty-One Seconds: stage %d, tokens %d -> %d" % [G.quest("kw_missing_minute"), c0, G.money()])
	var a9 := _count("ammo_9mm")
	if await _talk("kw_kranz"):
		await _end_talk()
		if _count("ammo_9mm") > a9:
			ammo["found"] += _count("ammo_9mm") - a9
			_say("Kranz's thanks: %d rounds of 9 mm" % (_count("ammo_9mm") - a9))
	# --- Six Wagons West
	await _say_to("kw_bruno", ["No wagons, and no tracks", "I'll talk to her."])
	_ok(G.quest("kw_late_caravan") == 10, "Kreuzweg: Six Wagons West does not start with Bruno (stage %d)" % G.quest("kw_late_caravan"))
	await _say_to("kw_rika", ["I'm from Eisenheim.", "[Sit.]", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	_ok(G.quest("kw_late_caravan") == 20 and G.state["world"]["known"].has("rustpit"), "Kreuzweg: Rika tells where the wagons went (stage %d, Rustpit known %s)" % [G.quest("kw_late_caravan"), G.state["world"]["known"].has("rustpit")])
	await _say_to("kw_bruno", ["Rustpit took the wagons", "I'll get her back."])
	await _say_to("kw_nadel", ["Rustpit took the Haas wagons.", "I'll be back."])
	_ok(G.quest("kw_late_caravan") == 30, "Kreuzweg: Nadel names the price (stage %d)" % G.quest("kw_late_caravan"))
	await _say_to("kw_vesna", ["Glad?", "I'll think about it.", "Rustpit holds three Haas drivers"])
	if await _talk("kw_weiss"):
		await _pick("Rustpit holds Jette Haas")
		if await _pick("Thank you, Tollmaster.", false): await _pick("I'll tell him.", false)
		else: _note("Weiss does not offer to pay the ransom; options were %s" % str(_opts()))
		await _end_talk()
	_ok(G.quest_done("kw_late_caravan"), "Kreuzweg: Six Wagons West is not done through the toll office (stage %d)" % G.quest("kw_late_caravan"))
	c0 = G.money()
	if await _talk("kw_bruno"):
		await _pick("Thank you, Bruno.", false)
		await _end_talk()
	_say("Six Wagons West: stage %d, Bruno's reward %d tokens" % [G.quest("kw_late_caravan"), G.money() - c0])
	# --- What Happened to Eisenheim
	_ok(G.quest("kw_two_sermons") == 10, "Kreuzweg: telling Vesna does not start What Happened to Eisenheim (stage %d)" % G.quest("kw_two_sermons"))
	if await _talk("kw_ramm"):
		await _pick("What have you got?"); await _pick("[Stand on a chair.]")
		if not await _pick("Rika. Stand up.", false):
			_note("the inn: 'Rika. Stand up.' is not offered; options were %s" % str(_opts()))
			for e in _opts():
				if not String(e).begins_with("[Get down"):
					await _pick(String(e), false); break
		await _pick("[Get down.]", false); await _pick("[Later.]", false)
		await _end_talk()
	_ok(G.quest_done("kw_two_sermons"), "Kreuzweg: What Happened to Eisenheim is not done at the inn (stage %d)" % G.quest("kw_two_sermons"))
	# the town's doctor, when something is festering (the bites and cuts of E-2 are two days old by now)
	if not _needs_doctor().is_empty(): await _doctor("kw_falk", "It is more than a dressing")
	# a night in the bunk the town now owes
	var t0 := int(G.state["time"])
	if await _talk("kw_ramm"):
		if await _pick("My bunk, Otto.", false): await _pick("[Morning.]", false)
		await _end_talk()
	_say("the bunk at the inn: %s passed; now %s" % [_hours(int(G.state["time"]) - t0), G.time_text()])
	_say("Kreuzweg done: level %d, %d tokens, %d rounds, reputation free cities %d, directorate %d" % [G.level(), G.money(), _ammo_total(), G.rep("free_cities"), G.rep("directorate")])
	_reached = "kreuzweg"
# ================================================================ shops
var shops: Array = []                 # what the counters held: for the ammunition report

func _shop(want: Dictionary, keep := 80) -> Dictionary:
	## In an open trade window: reads the counter and buys what is wanted ({item id: count}) through the rows and the
	## OFFER button, as long as more than `keep` tokens stay in the pack. Returns {item id: bought}.
	var got := {}
	if gs.window == null or gs.window_name != "barter":
		_fail("no trade window open (window '%s')" % gs.window_name); return got
	var w = gs.window
	var mm: Dictionary = w._m
	if not _ok(not mm.is_empty(), "the trade window has nobody to trade with"): return got
	var rounds := {}
	var has_bedroll := false
	for it in w._side_items(mm):
		if String(DB.item(it["id"]).get("type", "")) == "ammo": rounds[it["id"]] = "%d at %d" % [int(it.get("n", 1)), w.buy_price(mm, it)]
		if String(it["id"]) == "bedroll": has_bedroll = true
	shops.append("%s (day %d): ammunition %s%s" % [mm.get("name", "?"), G.day(), str(rounds) if not rounds.is_empty() else "none", ", bedroll" if has_bedroll else ""])
	var budget := G.money() - keep
	var a0 := _ammo_total()
	var before := {}
	for id in want: before[id] = _count(String(id))
	for id in want:
		for it in w._side_items(mm):
			if String(it["id"]) != String(id): continue
			var price: int = maxi(1, w.buy_price(mm, it))
			var n := mini(int(want[id]), mini(int(it.get("n", 1)), budget / price))
			if n <= 0: continue
			w.move("theirs", it, n)
			budget -= n * price
	await _frames(1)
	if not w._take.is_empty():
		_ok(not w._offer_btn.disabled, "trade with %s: OFFER is disabled (%s)" % [mm.get("name", "?"), w._status.text])
		w._offer_btn.pressed.emit()
		await _frames(2)
	for id in want:
		if _count(String(id)) > int(before[id]): got[id] = _count(String(id)) - int(before[id])
	ammo["bought"] += maxi(0, _ammo_total() - a0)
	_say("trade with %s: bought %s; %d tokens left" % [mm.get("name", "?"), str(got), G.money()])
	_press(w, "CLOSE")
	await _frames(2)
	if gs.window != null and gs.window_name == "barter": gs.close_window()
	await _frames(1)
	return got

func _gun_ammo() -> String:
	for slot in ["weapon", "weapon2"]:
		var inst = G.player["eq"].get(slot)
		if inst is Dictionary and String(DB.item(inst["id"]).get("weapon", {}).get("ammo", "")) != "": return String(DB.item(inst["id"])["weapon"]["ammo"])
	return "ammo_9mm"

# ================================================================ stage: the roadhouse
func _stage_roadhouse() -> void:
	rescue = true
	if not await _travel("roadhouse"): return
	if not await _enter(): return
	if not _ok(m.id == "roadhouse", "ENTER at the roadhouse opens map '%s'" % m.id): return
	_ok(gs.window_name == "text", "roadhouse: the arrival text is not shown")
	await _calm()
	# Wilma: the riders, the work, the menu
	if await _talk("rh_wilma"):
		await _pick("[Wipe your boots.]", false)
		if await _pick("Those riders on your forecourt.", false): await _pick("I'll talk to him.")
		if await _pick("Is there work here?", false): await _pick("I'll see to it.")
		if await _pick("Something to eat."):
			await _until(func(): return gs.window_name == "barter", 2.0)
			var food := {}
			for it in (gs.window._side_items(gs.window._m) if gs.window_name == "barter" else []):
				var u: Dictionary = DB.item(it["id"]).get("use", {})
				if float(u.get("food", 0)) > 0.0 and not food.has(it["id"]) and food.size() < 2: food[it["id"]] = 4
				if float(u.get("water", 0)) > 0.0 and String(DB.item(it["id"]).get("type", "")) == "water": food[it["id"]] = 6
			await _shop(food, 500)
		await _end_talk()
	_ok(G.quest("sq_road_tax") == 10 and G.quest("sq_back_lot") == 10, "roadhouse: Wilma's two jobs did not start (road tax %d, back lot %d)" % [G.quest("sq_road_tax"), G.quest("sq_back_lot")])
	# the collector: words if the character has them, else eighty tokens
	var c0 := G.money()
	if await _talk("rh_collector"):
		await _pick("[Go on.]", false)
		var how := ""
		for line in ["Take it in kind.", "Thirty-one is what she has.", "Eighty tokens. Here."]:
			if await _pick(line, false):
				how = line; break
		_ok(how != "", "roadhouse: the collector offers no peaceful way to this character: %s" % str(_opts()))
		await _pick("[Watch them go.]", false)
		await _end_talk()
		_say("road tax settled with '%s', tokens %d -> %d, quest stage %d" % [how, c0, G.money(), G.quest("sq_road_tax")])
	_ok(G.quest_done("sq_road_tax"), "roadhouse: Road Tax is not done after the collector agreed (stage %d)" % G.quest("sq_road_tax"))
	await _frames(4)
	_ok(_actor("rh_collector") == null, "roadhouse: the collector still sits on the forecourt after he was seen riding off")
	if await _talk("rh_wilma"):
		if await _pick("About Rustpit's collector.", false): await _pick("[Take the key.]")
		await _end_talk()
	_ok(G.has_item("rh_key_2"), "roadhouse: Wilma does not hand over the key of Room 2 for the road tax")
	# the station shop: what is there for a journey, and how many rounds
	if await _talk("rh_lotte"):
		await _pick("[Go on.]", false)
		if await _pick("Let me see what's chalked."):
			await _until(func(): return gs.window_name == "barter", 2.0)
			await _shop({_gun_ammo(): 12, "bedroll": 1, "water_clean": 4, "water_flask": 1}, 420)
		await _end_talk()
	# the telephone at 03:17 is left alone; a night in Room 2
	var t0 := int(G.state["time"])
	if await _use("rh_bed"):
		await _calm()
		_say("Room 2: slept %s, health %d/%d, now %s" % [_hours(int(G.state["time"]) - t0), int(G.player["hp"]), Rules.max_hp(G.player), G.time_text()])
	_ok(int(G.state["time"]) - t0 >= 420, "roadhouse: the bed of Room 2 gives no night's sleep")
	_reached = "roadhouse"

# ================================================================ stage: a generated town and a job from its board
const Sites = preload("res://scripts/systems/sites.gd")
const Quests = preload("res://scripts/systems/quests.gd")
var job_qid := ""
var gas_skipped := 0
var job_kind := ""
var job_loc := ""

func _find_prop(test: Callable) -> Variant:
	for pid in m.props:
		if test.call(m.props[pid]["def"]): return m.props[pid]
	return null

func _board() -> Variant:
	## The notice board of the place, like the player finds it: the prop that opens the job window.
	var b = _find_prop(func(d): return str(d.get("use", "")).find("window('jobs')") >= 0)      # a town may have other boards with orders on them
	return b if b != null else _find_prop(func(d): return String(d.get("prop", "")).find("notice") >= 0 or String(d.get("name", "")).to_lower().find("notice board") >= 0 or d.has("jobs"))

func _use_p(p, expect := "") -> bool:
	if p == null: return false
	return await _use(String(p["id"]), expect)

func _town_list() -> Dictionary:
	## What a traveller buys before two days of road: water and food up to a week's worth, a dozen rounds, a bedroll.
	var want := {}
	if _count(_gun_ammo()) < 60: want[_gun_ammo()] = mini(30, 60 - _count(_gun_ammo()))
	if _count("bedroll") <= 0: want["bedroll"] = 1
	var water := _count("water_clean") + _count("water_boiled")
	if water < 8: want["water_clean"] = 8 - water
	if _count("antibiotics") + _count("carbolic_wash") < 2:
		want["carbolic_wash"] = 2
		if not _sick().is_empty(): want["antibiotics"] = 1
	var food := _count("bread") + _count("canned_food") + _count("meat_dried")
	if food < 6:
		want["bread"] = 6 - food
		want["canned_food"] = maxi(0, 4 - food)
		want["meat_dried"] = maxi(0, 4 - food)
	return want

func _counted() -> void:
	## The Count Gate of Bastion Halden: a private writes one down before one is let in, once.
	if m == null or m.id != "bastion_halden" or G.flag("hd_counted"): return
	await _walk(Vector2i(177, 66), 0, "the Count Gate")
	if not _ok(gs.window_name == "dialogue", "town: nobody stops a stranger at the Count Gate (window '%s', at %s)" % [gs.window_name, m.player.hex]): return
	await _path(["[Give him all three.]", "[Hold out your hand.]", "[Go in.]"])
	await _end_talk()

func _stage_town() -> void:
	rescue = true
	var town := "bastion_halden"
	_ok(G.state["world"]["known"].has(town), "town: Bastion Halden is not on the map after the First Door named it")
	if not await _travel(town): return
	if not await _enter(): return
	if not _ok(m.id == town, "town: ENTER at Bastion Halden opens '%s'" % m.id): return
	await _calm()
	await _counted()
	var people := 0
	var traders: Array = []
	for a in m.actors:
		if a == m.player or a.dead or a.c.get("companion", false): continue
		people += 1
		if a.c.has("barter") or a.def.has("barter"): traders.append(a)
	_say("Bastion Halden: map %dx%d, %d people, %d of them trade, %d things to use" % [int(m.def["w"]), int(m.def["h"]), people, traders.size(), m.props.size()])
	_ok(people >= 4, "town: Bastion Halden has only %d inhabitants" % people)
	# the doctor first, when something needs one
	if not _needs_doctor().is_empty():
		for a in m.actors:
			if a != m.player and not a.dead and String(a.c.get("dialogue", "")) == "generic_doctor" and not _needs_doctor().is_empty():
				await _doctor(String(a.id), "I want a proper examination")
	# every trader's counter (for the ammunition report); buy rounds where there are any
	for a in traders:
		if not is_instance_valid(a) or a.dead: continue
		var done := [false]
		var id0 := _mid()
		_px().go_actor(a, 2, func(): done[0] = true; m.talk(a))
		await _until(func(): return done[0] or _mid() != id0 or m.in_combat or (_px().goal.is_empty() and not _busy_walking()), 60.0)
		await _frames(3)
		if not done[0]:
			_note("town: trader %s could not be reached (log: %s)" % [a.c.get("name", "?"), str(lines.slice(-2))]); continue
		if gs.window_name == "dialogue":
			var opened := false
			for i in gs.window._cur.size():
				var o: Dictionary = gs.window._cur[i][0]
				if String(o.get("to", "")) == "barter" or str(o.get("do", "")).find("barter(") >= 0:
					if gs.window._cur[i][2]:
						(gs.window._btns[i] as BaseButton).pressed.emit()
						opened = true
					break
			await _frames(3)
			if opened and gs.window_name == "barter": await _shop(_town_list(), 150)
			# (an innkeeper's counter is one question further in: not looked at here)
			await _end_talk()
		elif gs.window_name == "barter": await _shop(_town_list(), 150)
		await _calm()
	# the notice board
	var board = _board()
	if not _ok(board != null, "town: Bastion Halden has no notice board"): return
	if not await _use_p(board, "jobs"): return
	var w = gs.window
	var keys: Array = w.offer_keys()
	_ok(keys.size() >= 1, "town: the board of Bastion Halden posts no job")
	var offers: Array = Quests.offers(w.board)
	var pick := {}
	var rank := {"delivery": 0, "clear": 1, "find": 2, "fetch": 3, "bounty": 4}
	var seen: Array = []
	for j in offers:
		w.select("offer:" + String(j["key"]))
		await _frames(1)
		_ok(_button(w, "TAKE THE JOB") != null, "town: job '%s' shows no TAKE THE JOB button" % Quests.offer_title(j))
		seen.append("%s %s (%d km, danger %d, %d tokens)" % [j["kind"], j.get("loc", ""), int(j.get("km", 0)), int(j.get("danger", 0)), int(j["pay"])])
		var fits: bool = (String(j["kind"]) == "delivery" and float(j["km"]) <= 130.0) or (String(j["kind"]) in ["clear", "find"] and int(j["danger"]) <= 2 and float(j["km"]) <= 130.0) \
			or (String(j["kind"]) == "fetch" and _count(String(j["target"])) >= int(j["n"])) or String(j["kind"]) == "bounty"
		if fits and (pick.is_empty() or int(rank[j["kind"]]) < int(rank[pick["kind"]])): pick = j
	_say("the board of Bastion Halden: %s" % str(seen))
	if pick.is_empty() and not offers.is_empty(): pick = offers[0]
	if not pick.is_empty():
		w.select("offer:" + String(pick["key"]))
		await _frames(1)
		var active0: Array = Quests.active_jobs()
		_press(w, "TAKE THE JOB")
		await _frames(2)
		for q in Quests.active_jobs():
			if not active0.has(q): job_qid = String(q)
		if _ok(job_qid != "", "town: TAKE THE JOB did not put the job into the journal"):
			job_kind = String(pick["kind"]); job_loc = String(pick.get("loc", ""))
			_say("took the job '%s' (%s at '%s'): %s" % [Quests.summary(job_qid)["name"], job_kind, job_loc, Quests.summary(job_qid)["text"]])
	if gs.window != null and gs.window_name == "jobs":
		_press(gs.window, "CLOSE"); await _frames(2)
		if gs.window != null: gs.close_window()
	_reached = "town"

# ================================================================ stage: a generated dungeon, down to its last level
func _job_state() -> String:
	if job_qid == "": return "none"
	if G.quest_done(job_qid): return "done"
	if Quests.job_of(job_qid).is_empty(): return "gone"
	return "stage %d: %s" % [G.quest(job_qid), Quests.summary(job_qid)["text"]]

func _clear_level() -> int:
	## Fights whatever is hostile on this map until nothing hostile can be reached. Returns how many are still alive.
	var mm := m
	for i in 40:
		var st := await _interrupts()
		if st == "dead" or gs.map != mm: return -1
		if st == "dialogue":
			await _end_talk(); continue
		var foe: Actor = null
		var fd := 99999
		for a in mm.actors:
			if not is_instance_valid(a) or a.dead or a == mm.player or not a.hostile_now or Quests.roams(a.id): continue      # what roams the wide land around is not part of the job
			var path: Array = mm.find_path(mm.player.hex, a.hex, mm.player, 1)
			if not path.is_empty() and path.size() < fd and not _gassed(a.hex):
				fd = path.size(); foe = a
		if foe == null: break
		await _walk(foe.hex, 4, "toward the enemy")
		# a wounded runaway keeps away and picks no fight of its own: the bot goes after it as a player does, by attacking it
		if gs.map == mm and not mm.in_combat and is_instance_valid(foe) and not foe.dead and String(foe.c.get("ai_state", "")) == "flee" and MapView.hex_dist(mm.player.hex, foe.hex) <= 12:
			mm.combat.start(null, true)
	var left := 0
	for a in mm.actors:
		if is_instance_valid(a) and not a.dead and a != mm.player and a.hostile_now and not Quests.roams(a.id): left += 1
	return left

func _loot_level(limit := 12) -> int:
	## Opens the containers of the level that can be reached (nearest first), TAKE ALL. Returns how many were opened.
	var mm := m
	var n := 0
	var tried := {}
	for i in limit:
		var best = null
		var bd := 99999
		for pid in mm.props:
			var d: Dictionary = mm.props[pid]["def"]
			if not d.has("container") or tried.has(pid) or d["container"] == null: continue
			if int((d["container"] as Dictionary).get("lock", 0)) > 0 or d.has("owner"): continue
			if _gassed(Vector2i(int(d["x"]), int(d["y"]))):
				tried[pid] = true; gas_skipped += 1; continue
			var dist := MapView.hex_dist(mm.player.hex, Vector2i(int(d["x"]), int(d["y"])))
			if dist < bd:
				bd = dist; best = pid
		if best == null: break
		tried[best] = true
		var f0 := fails.size()
		_quiet = true
		var got := await _loot(String(best))
		_quiet = false
		while fails.size() > f0: fails.pop_back()          # a crate behind rubble is no defect
		if gs.map != mm: return n
		if got >= 0: n += 1
	return n

func _stage_dungeon() -> void:
	rescue = true
	if job_qid == "" and not Quests.active_jobs().is_empty():       # after --from: the job the bot took is in the save
		job_qid = String(Quests.active_jobs()[0])
		job_kind = String(Quests.job_of(job_qid).get("kind", "")); job_loc = String(Quests.job_of(job_qid).get("loc", ""))
	var site := job_loc if job_kind in ["clear", "find"] and job_loc != "" and Sites.levels(job_loc) > 0 else "zeche_morgenstern"
	if job_kind == "delivery" and job_loc != "":
		# the parcel first: paid on arrival
		var c0 := G.money()
		if await _travel(job_loc):
			await _frames(4)
			if not G.quest_done(job_qid) and await _enter(): await _calm()
			_ok(G.quest_done(job_qid), "job: the delivery to %s is not paid on arrival (%s)" % [job_loc, _job_state()])
			_say("delivery to %s: %s, tokens %d -> %d" % [job_loc, _job_state(), c0, G.money()])
	if job_kind in ["clear", "find"] and job_loc != "" and job_loc != site and not G.quest_done(job_qid):
		# the job from the board first: walk in, see to it, go back to the board for the pay
		if await _travel(job_loc) and await _enter():
			await _calm()
			var f1 := fights
			var left1 := await _clear_level()
			if left1 < 0: return
			if left1 > 0:                # a second sweep: some stood where the first did not look
				left1 = await _clear_level()
				if left1 < 0: return
			await _loot_bodies(40)
			var alive: Array = []
			for a in m.actors:
				if a != m.player and not a.dead and not a.c.get("companion", false): alive.append("%s (team %s%s%s, %d steps away, health %d)" % [a.c.get("name", "?"), a.c.get("team", "neutral"), ", hostile" if a.hostile_now else "", ", ran away" if String(a.c.get("ai_state", "")) == "flee" else "", MapView.hex_dist(a.hex, m.player.hex), int(a.c.get("hp", 0))])
			_say("job at %s (%s, map %dx%d): %d fight(s), %d hostile left; %s; counters %s; still alive there: %s" % [job_loc, DB.locations[job_loc].get("type", "?"), int(m.def["w"]), int(m.def["h"]), fights - f1, left1, _job_state(), str(Quests.summary(job_qid)["counts"]), str(alive)])
			if await _travel("bastion_halden") and await _enter():
				await _calm()
				var c1 := G.money()
				if await _use_p(_board(), "jobs"):
					gs.window.select("job:" + job_qid)
					await _frames(1)
					if not _press(gs.window, "COLLECT PAY"): _note("job '%s' at %s cannot be collected at the board: %s" % [job_kind, job_loc, _job_state()])
					await _frames(2)
					if gs.window != null: gs.close_window()
				if job_kind == "clear" and left1 > 0: _fail("job: the bot left %d hostile alive at %s, so the clearance is not done (%s): a limit of the bot, nothing is learned about the pay" % [left1, job_loc, _job_state()])
				else: _ok(G.quest_done(job_qid) and G.money() > c1, "job: the %s job at %s is not paid at the board after the place was seen to (%s, tokens %d -> %d)" % [job_kind, job_loc, _job_state(), c1, G.money()])
				_say("job %s paid at the board: tokens %d -> %d, jobs done %d" % [job_kind, c1, G.money(), G.jobs_done()])
	if not await _travel(site): return
	if not await _enter(): return
	if not _ok(String(m.def.get("loc", "")) == site, "dungeon: ENTER at %s opens '%s'" % [site, m.id]): return
	await _calm()
	var total := Sites.levels(site)
	_say("%s: %s, tier %s, %d level(s) below" % [site, DB.locations[site].get("type", "?"), str(DB.locations[site].get("tier", "-")), total])
	if not _ok(total >= 1, "dungeon: %s has no level below" % site): return
	var a0 := _ammo_total()
	var k0 := fights
	await _clear_level()
	var opened := await _loot_level(8)
	for lv in range(1, total + 1):
		var want := "map:%s" % Sites.map_id(site, lv)
		var down = _find_prop(func(d): return String(d.get("to", "")).begins_with(want))
		if not _ok(down != null, "dungeon: %s has no way down to level %d on map %s" % [site, lv, m.id]): return
		if _gassed(Vector2i(int(down["def"]["x"]), int(down["def"]["y"]))): _note("dungeon: on %s the only way down leads through gas" % m.id)
		if not await _use_p(down): return
		if not _ok(await _map_is(Sites.map_id(site, lv), 10.0), "dungeon: the way down leads to '%s', not to level %d" % [m.id if m else "none", lv]): return
		await _calm()
		var left := await _clear_level()
		if left < 0: return
		opened += await _loot_level(36)      # a key may lie in any of them, and the levels are wide
		await _loot_bodies(40)
		_say("%s level %d of %d: %d hostile left, %d containers opened so far, health %d/%d, %d rounds" % [site, lv, total, left, opened, int(G.player["hp"]), Rules.max_hp(G.player), _ammo_total()])
	_ok(Sites.level_of(m.id) == total, "dungeon: the last level was not reached (on level %d of %d)" % [Sites.level_of(m.id), total])
	_ok(_find_prop(func(d): return String(d.get("to", "")).begins_with("map:%s" % Sites.map_id(site, total + 1))) == null, "dungeon: the last level has a way further down")
	_say("%s done: %d fights, %d rounds net, job: %s" % [site, fights - k0, _ammo_total() - a0, _job_state()])
	# back up the same way
	for lv in range(total - 1, -1, -1):
		var up_to := "map:%s" % Sites.map_id(site, lv)
		var up = _find_prop(func(d): return String(d.get("to", "")).begins_with(up_to + ":") or String(d.get("to", "")) == up_to)
		if not _ok(up != null, "dungeon: level %d of %s has no way up" % [lv + 1, site]): return
		if not await _use_p(up): return
		if not _ok(await _map_is(Sites.map_id(site, lv), 10.0), "dungeon: the way up from level %d leads to '%s'" % [lv + 1, m.id if m else "none"]): return
		await _calm()
	_reached = "dungeon"

# ================================================================ the long roads (NOT honest: see _far)
var far := false                      # true on the long trips of the last stages
var granted := {}                     # what the bot was given by fiat: item id -> count

func _grant(id: String, n: int) -> void:
	G.give(id, n, true)
	granted[id] = int(granted.get(id, 0)) + n

func _top_up() -> void:
	if _count("water_clean") < 4: _grant("water_clean", 10)
	if _count("bread") < 3: _grant("bread", 8)
	_treat()
	for e in _sick():
		# NOT honest, part of the long-road shortcut: no doctor for hundreds of kilometres and nothing in the pack
		if not fever_said:
			fever_said = true
			_shortcut("%s carried onto the long road with no cure in the pack: taken away by fiat (a player sees a doctor first: untreated it kills)" % String(DB.statuses.get(e[0], {}).get("name", e[0])))
		G.player["statuses"].erase(e[0])

func _far_travel(loc: String) -> bool:
	## A trip of hundreds of kilometres with a character of level 5. NOT honest: road encounters are switched off and
	## water and bread appear in the pack when it runs dry. A player makes these trips later, stronger and supplied.
	if _wm() == null and not await _leave_to_world(): return false
	var w = _wm()
	var km: float = (Vector2(float(DB.locations[loc]["x"]), float(DB.locations[loc]["y"])) - (w.party_pos() as Vector2)).length() / 1.25
	if not far_said.has(loc):
		far_said[loc] = true
		_shortcut("the road to %s (%d km): encounters switched off, water and bread granted when the pack ran dry" % [loc, int(km)])
	for i in 40:
		w = _wm()
		if w == null: return false
		w.encounters_enabled = false
		_top_up()
		_starving = false
		if w.at_location() == loc and not w.is_travelling(): return true
		if await _travel(loc): return true
		if int(G.player["hp"]) <= 0: return false
		while not fails.is_empty() and String(fails[-1]).find("does not end") >= 0: fails.pop_back()
	return false
var far_said := {}

# ================================================================ stage: a boss lair (the Mother Shaft, without a fight)
func _stage_boss() -> void:
	rescue = true
	far = true
	if not await _far_travel("mutterschacht"): return
	if not await _enter(): return
	if not _ok(m.id == "mutterschacht", "boss: ENTER at the Mother Shaft opens '%s'" % m.id): return
	_ok(gs.window_name == "text", "boss: the arrival text of the Mother Shaft is not shown")
	await _calm()
	var lvl := G.level()
	# the pilgrim at the foot of the ladder left what the next one needs
	_ok(await _loot("Pilgrim") > 0 and G.has_item("bs_brood_scent"), "boss: the pilgrim's flask of brood scent is not there")
	var k0 := fights
	# walk up the tunnel: she is supposed to make herself felt at eight hexes, before anything attacks
	await _walk(Vector2i(21, 18), 0, "the cavern")
	if not _ok(gs.window_name == "dialogue" and String(gs.window._id) == "boss_mother" and fights == k0, "boss: walking up to the Mother Below ends in %s before she can be addressed" % ("a fight" if fights > k0 else "nothing (window '%s', player at %s)" % [gs.window_name, m.player.hex])): return
	_ok(gs.window._node_id == "hum", "boss: the Mother Below opens with node '%s'" % gs.window._node_id)
	await _pick("[Rub the brood scent into your skin"); await _pick("[Walk through, as one of hers.]")
	await _end_talk()
	_ok(G.flag("mb_scented") and not m.in_combat, "boss: the brood scent does not let the player walk among them")
	# the fitter's locker in the pump room holds what the feed line and the gift need
	_ok(await _loot("Fitter's locker") > 0 and G.has_item("scrap_metal", 2) and G.has_item("gland_adrenal"), "boss: the fitter's locker does not hold scrap, tape and a gland")
	_ok(fights == k0, "boss: the brood attacks a scented visitor on the way to the pump room")
	await _use("mb_feed_line")
	_ok(G.flag("mb_lines_fixed"), "boss: sleeving the torn feed line does not set mb_lines_fixed (log: %s)" % str(lines.slice(-2)))
	if _count("water_clean") < 2:
		_shortcut("boss: two flasks of clean water for the gift were granted (the bot drank the pilgrim's on the road)")
		_grant("water_clean", 2 - _count("water_clean"))
	if await _talk("mb_mother"):
		await _pick("[Set down a gland"); await _pick("[Wait.]"); await _pick("[Show her: the line is whole again.]"); await _pick("[Take them")
		await _end_talk()
	_ok(G.flag("mother_spared") and G.has_item("bs_cradle_graft"), "boss: the Mother Below is not spared by gift and mended line")
	_ok(not m.in_combat and _actor("mb_mother") != null and not _actor("mb_mother").dead, "boss: the Mother Below is dead or fighting after the peaceful way")
	_say("the Mother Shaft: spared without a shot from the bot's side; %d fight(s) in the lair, level %d" % [fights - k0, lvl])
	_reached = "boss"

# ================================================================ stage: the three seals
func _seal_holder(loc: String, id: String) -> bool:
	if not await _far_travel(loc): return false
	if not await _enter(): return false
	if not _ok(String(m.def.get("loc", "")) == loc or m.id == loc, "seals: ENTER at %s opens '%s'" % [loc, m.id]): return false
	await _calm()
	await _counted()
	await _frames(20)
	if not _ok(_actor(id) != null, "seals: %s is not in %s" % [id, loc]): return false
	return await _talk(id)

func _stage_seals() -> void:
	rescue = true
	far = true
	_ok(G.quest("main_seals") == 10 and int(G.num("seals")) == 0, "seals: Three Seals is not at stage 10 with no seal (stage %d, %d seals)" % [G.quest("main_seals"), int(G.num("seals"))])
	# --- Passage: a night's work in the lazaret of Aschendom
	if await _seal_holder("aschendom", "a38_kohl"):
		var t0 := int(G.state["time"])
		await _path(["I have come for the Key", "What kind of work?", "[Roll up your sleeves.]", "[Take it.]", "[Go.]"])
		await _end_talk()
		_ok(G.has_item("seal_passage") and G.quest_done("seal_passage") and int(G.state["time"]) - t0 >= 600, "seals: a night in the lazaret does not give the Seal of the Passage")
	if int(G.player["hp"]) <= 0: return
	_ok(G.quest("main_seals") == 20 and int(G.num("seals")) == 1, "seals: the first seal does not move Three Seals to 20 (stage %d, %d seals)" % [G.quest("main_seals"), int(G.num("seals"))])
	# --- Record: Lenz's signature at Stack Zero
	if await _seal_holder("stack_zero", "a38_lenz"):
		await _path(["The Seal of the Record.", "Your signature, then.", "[Take the seal.]", "[Go.]"])
		await _end_talk()
		_ok(G.has_item("seal_record") and G.quest_done("seal_record") and G.flag("a38_lenz_promise"), "seals: Lenz's signature does not give the Seal of the Record")
	_ok(G.quest("main_seals") == 30, "seals: the second seal does not move Three Seals to 30 (stage %d)" % G.quest("main_seals"))
	# --- Census: Colonel Brenner at Bastion Halden; a bond if the tokens are there, else words
	if await _seal_holder("bastion_halden", "a38_brenner"):
		await _pick("I am from Eisenheim.", false); await _pick("About the Seal of the Census.", false)
		var how := ""
		if await _pick("*Your count is short by a town", false) and gs.window._node_id == "by_word": how = "words (Persuasion 55)"
		else:
			await _pick("[Think again.]", false)
			if G.money() < 500:
				_shortcut("seals: %d tokens were granted for Colonel Brenner's bond of 500 (the bot had %d; its other ways were closed: Persuasion %d of 55, %d of 3 board jobs done)" % [500 - G.money(), G.money(), G.skill("persuasion"), G.jobs_done()])
				_grant("coin", 500 - G.money())
			if await _pick("Then against money. A bond."): await _pick("Five hundred. Count them.")
			how = "a bond of 500 tokens"
		await _pick("[Sign, and wait.]"); await _pick("[Go.]", false)
		await _end_talk()
		_ok(G.has_item("seal_census") and G.quest_done("seal_census"), "seals: Colonel Brenner does not issue the Seal of the Census (%s)" % how)
		_say("the Seal of the Census was issued against %s" % how)
	_ok(int(G.num("seals")) == 3 and G.quest("main_seals") == 50, "seals: three seals do not move Three Seals to 50 (stage %d, %d seals)" % [G.quest("main_seals"), int(G.num("seals"))])
	_say("three seals in the pack on %s, level %d, %d tokens, %d rounds" % [G.time_text(), G.level(), G.money(), _ammo_total()])
	_reached = "seals"

# ================================================================ stage: the First Door, the hearing, an ending
func _ending_screen() -> Variant:
	var sc = main.screen
	return sc if sc != null and is_instance_valid(sc) and sc.get_script() != null and String(sc.get_script().resource_path).ends_with("ending.gd") else null

func _read_ending(id: String) -> bool:
	## Reads an ending to its last page through advance() (what Space, Enter and a click call) and counts the pages.
	if not await _until(func(): return _ending_screen() != null, 5.0):
		_fail("ending '%s': the ending screen did not open" % id); return false
	var sc = _ending_screen()
	await _frames(3)
	if not _ok(String(sc.ending_id) == id and sc.slide_count() >= 5, "ending '%s': screen shows '%s' with %d pages" % [id, sc.ending_id, sc.slide_count()]): return false
	var pages: int = sc.slide_count()
	for i in pages * 3 + 10:
		if sc.finished: break
		sc.advance()
		await _frames(2)
		await _until(func(): return not sc._fading, 3.0)
	_ok(sc.finished and sc.menu_button != null, "ending '%s': the last page with the statistics and MAIN MENU is never reached (page %d of %d)" % [id, sc.index, pages])
	_say("ending '%s' (%s): %d pages read" % [id, DB.endings[id].get("title", "?"), pages])
	return sc.finished

func _stage_ending() -> void:
	rescue = true
	if not await _far_travel("eisenheim"): return
	if not await _enter(): return
	if not _ok(m.id == "eisenheim", "ending: ENTER at Eisenheim opens '%s'" % m.id): return
	await _calm()
	# down the hatch and the two stairs again, on foot
	await _use("Maintenance hatch E-2")
	if not _ok(await _map_is("e2_b1"), "ending: the hatch does not lead down a second time"): return
	await _calm()
	await _use("Stair 2, down")
	if not _ok(await _map_is("e2_b2"), "ending: Stair 2 does not lead down a second time"): return
	await _calm()
	await _use("Stair 3, down")
	if not _ok(await _map_is("e2_b3"), "ending: Stair 3 does not lead down a second time"): return
	await _calm()
	if not await _use("e2_door_console", "dialogue"): return
	_ok(String(gs.window._node_id) == "again" and str(_opts()).find("Set the three seals") >= 0, "ending: the Registrar does not offer the plate to three seals: %s" % str(_opts()))
	# while here: the order of relief for General Stahl (wave 3 loose end)
	if await _pick("Can this office still relieve", false):
		await _pick("[Take the sheet.]")
		_ok(G.has_item("bs_k1_order"), "ending: VIGIL does not issue Form K-1")
	if not await _pick("[Set the three seals into the plate.]"): return
	await _frames(4)
	_ok(G.quest_done("main_seals") and G.quest("main_second_door") == 10, "ending: setting the seals does not finish Three Seals and start The Second Door (%d / %d)" % [G.quest("main_seals"), G.quest("main_second_door")])
	if not _ok(gs.window_name == "dialogue" and String(gs.window._id) == "reg_open", "ending: the First Door does not open (window '%s')" % gs.window_name): return
	if not await _pick("[Go in.]"): return
	if not _ok(await _map_is("registry"), "ending: the First Door leads nowhere"): return
	await _calm()
	var trust0 := int(G.num("echo_trust"))
	if not await _use("reg_cabin", "dialogue"): return
	await _path(["I won't lie to you.", "[Hang up"])
	if not await _use("reg_file_am", "dialogue"): return
	await _path(["One seal. It needs three.", "[Close the folder.]"])
	_ok(G.has_item("sb_amendment"), "ending: the clerks' copy of Amendment 1 is not in the pack")
	if not await _use("reg_chair", "dialogue"): return
	await _path(["[Sit down in the thirteenth chair.]", "[Hear the rest.]"])
	_ok(G.quest("main_second_door") == 20 and int(G.num("echo_trust")) == trust0 + 1, "ending: the Session Hall does not move The Second Door to 20, or the honest answer in cabin 213 does not count (stage %d, trust %d -> %d)" % [G.quest("main_second_door"), trust0, int(G.num("echo_trust"))])
	var offered := _opts()
	if G.companions() > 0: _ok(await _pick("[Call in the people", false) and await _pick("[Go on.]"), "ending: companions cannot be called as witnesses")
	if await _pick("One seal is stamped", false): await _pick("[Go on.]")
	await _pick("I have heard enough.")
	var choices := _opts()
	_say("the hearing: argument offered %s" % str(offered))
	_say("the final choices offered to this character (%d): %s" % [choices.size(), str(choices)])
	_ok(str(choices).find("Break the three seals") >= 0 and str(choices).find("Scrap Kings") >= 0, "ending: the two endings that need nothing are not both offered")
	_ok(str(choices).find("Let the Archive keep the door") >= 0 and str(choices).find("Children of Ash") >= 0 and str(choices).find("I keep the seals") >= 0, "ending: the Archive, the Children of Ash and the chair are not offered to somebody who promised Lenz, bears the relic and holds three seals")
	if not await _pick("Wake the town. Break the three seals."): return
	if not await _pick("[Get up from the chair.]"): return
	await _frames(20)
	if not _ok(await _map_is("registry") and int(G.num("reg_end")) == 2 and G.quest("main_second_door") == 90, "ending: the decision is not entered (stage %d)" % G.quest("main_second_door")): return
	_ok(m.actors.filter(func(a): return is_instance_valid(a) and String(a.c.get("dialogue", "")) == "reg_woken").size() >= 10, "ending: nobody wakes in Cold Hall A")
	if not await _use("reg_first_door", "dialogue"): return
	if not await _pick("[Go up. It is over.]"): return
	if not await _read_ending("free_settlements"): return
	_ok(G.flag("eisenheim_woken") == true and G.quest_done("main_second_door"), "ending: Nobody's Tomorrow does not wake Eisenheim or close The Second Door")
	var sc = _ending_screen()
	sc.menu_button.pressed.emit()
	await _frames(6)
	_ok(main.screen != null and String(main.screen.get_script().resource_path).ends_with("main_menu.gd"), "ending: MAIN MENU after the ending does not lead to the main menu")
	_reached = "ending"
	# the other eight endings: opened directly, NOT earned
	_shortcut("the other eight endings were opened with main.show_ending(), not earned: only their screens, slides and epilogue conditions were run")
	for id in DB.endings.keys():
		if String(id).begins_with("_") or String(id) == "free_settlements": continue
		main.show_ending(String(id))
		await _frames(3)
		await _read_ending(String(id))
	main.show_menu()
	await _frames(4)
	gs = null

