extends Control
## FOCUS: aimed fire. arg: the target Actor.
## Pick body parts (rows, figure or keys 1-6) to queue shots while action points and loaded rounds last, then
## EXECUTE fires them in order. CANCEL costs nothing. A full Focus charge lets one queued shot be DECISIVE.
## Outside combat EXECUTE opens the fight with the first shot as an ambush.

const PART_ORDER := ["head", "eyes", "torso", "arms", "hands", "legs"]

var queue: Array = []                 # [{part: String, decisive: bool}]
var _gs
var _tgt                              # Actor
var _cb                               # Combat
var _map
var _part_btn := {}                   # part -> Button (whole row)
var _part_lbl := {}                   # part -> {ch: Label, ap: Label, fx: Label, name: Label}
var _rows: VBoxContainer
var _hp_lbl: Label
var _hp_bar: ProgressBar
var _info: Label
var _ap_lbl: Label
var _ammo_lbl: Label
var _charge_bar: ProgressBar
var _charge_lbl: Label
var _note: Label
var _exec: Button
var _clear: Button
var _fig: _Figure
var _flash := ""                      # one-off message (why a shot could not be queued)

func open(gs, arg) -> void:
	_gs = gs
	_map = gs.map
	_tgt = arg
	if _map == null or not (arg is Actor) or not is_instance_valid(arg) or arg.dead or arg == _map.player:
		G.say("FOCUS needs a living target.", "dim")
		gs.close_window.call_deferred()
		return
	if String(arg.c.get("team", "")) == "player":
		G.say("You will not take aim at your own people.", "dim")
		gs.close_window.call_deferred()
		return
	_cb = _map.combat
	var w := UI.make_window("FOCUS", Vector2(1300, 620), gs.close_window)
	add_child(w["root"])
	var h := UI.hbox(18)
	w["body"].add_child(h)
	# ---- left: portrait and figure
	var left := UI.vbox(8)
	left.custom_minimum_size = Vector2(210, 0)
	var pt := DB.tex("portraits/%s.png" % String(_tgt.c.get("portrait", "")))
	if pt != null:
		var pr := UI.icon_rect(pt, 96)
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		left.add_child(pr)
	_fig = _Figure.new()
	_fig.win = self
	_fig.custom_minimum_size = Vector2(210, 330)
	left.add_child(_fig)
	var hint := UI.label("Click a body part or press 1-6", 14, UI.GREEN_DIM, "cond")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(hint)
	h.add_child(left)
	# ---- middle: target and the six parts
	var mid := UI.vbox(6)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm := UI.label(String(_tgt.c.get("name", "Target")).to_upper(), 28, UI.RED if _tgt.hostile_now else UI.AMBER, "condb")
	mid.add_child(nm)
	var hh := UI.hbox(10)
	_hp_bar = UI.bar(Color("c23a2a"), Vector2(180, 14))
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.max_value = 100
	hh.add_child(_hp_bar)
	_hp_lbl = UI.label("", 17)
	hh.add_child(_hp_lbl)
	mid.add_child(hh)
	_info = UI.label("", 15, UI.GREEN_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(_info)
	mid.add_child(HSeparator.new())
	var head := UI.hbox(8)
	for d in [["   BODY PART", 150], ["HIT", 60], ["AP", 44], ["A HIT THERE", 0]]:
		var l := UI.label(d[0], 14, UI.GREEN_DIM, "condb")
		if int(d[1]) > 0: l.custom_minimum_size.x = int(d[1])
		else: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(l)
	mid.add_child(head)
	var n := 0
	for part in PART_ORDER:
		n += 1
		mid.add_child(_part_row(part, n))
	h.add_child(mid)
	# ---- right: queue, totals, charge, buttons
	var right := UI.vbox(6)
	right.custom_minimum_size = Vector2(340, 0)
	right.add_child(UI.label("SHOT QUEUE", 18, UI.GREEN_DIM, "condb"))
	_rows = UI.vbox(2)
	right.add_child(UI.scroll(_rows, Vector2(0, 150)))
	var tot := UI.hbox(16)
	_ap_lbl = UI.label("", 18, UI.GREEN, "condb")
	_ammo_lbl = UI.label("", 18, UI.AMBER, "condb")
	tot.add_child(_ap_lbl); tot.add_child(_ammo_lbl)
	right.add_child(tot)
	right.add_child(HSeparator.new())
	_charge_lbl = UI.label("", 16, UI.BRASS, "condb")
	right.add_child(_charge_lbl)
	_charge_bar = UI.bar(Color("e0a030"), Vector2(200, 16))
	_charge_bar.max_value = Combat.FOCUS_MAX
	_charge_bar.tooltip_text = "Focus builds with every hit you land and every hit you take.\nWhen it is full, one queued shot can be marked DECISIVE:\na guaranteed critical if it hits. The charge is spent on the shot."
	right.add_child(_charge_bar)
	_note = UI.label("", 15, UI.AMBER, "cond")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(0, 62)
	right.add_child(_note)
	var bb := UI.hbox(8)
	_exec = UI.button("EXECUTE", _execute, 150, "Fire the queue in order (Enter)")
	_clear = UI.button("CLEAR", _clear_queue, 90, "Empty the queue")
	bb.add_child(_exec); bb.add_child(_clear)
	bb.add_child(UI.button("CANCEL", gs.close_window, 90, "Close without spending anything (Esc)"))
	right.add_child(bb)
	h.add_child(right)
	if not _cb.changed.is_connected(_refresh): _cb.changed.connect(_refresh)
	_refresh()

func on_close() -> void:
	if _cb != null and _cb.changed.is_connected(_refresh): _cb.changed.disconnect(_refresh)

func _part_row(part: String, n: int) -> Button:
	var b := UI.screen_button("", add_part.bind(part), 16)
	b.custom_minimum_size = Vector2(0, 46)
	b.mouse_entered.connect(func(): _hover(part))
	b.mouse_exited.connect(func(): _hover(""))
	var hb := UI.hbox(8)
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8; hb.offset_right = -6
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name_l := UI.label("%d  %s" % [n, String(Rules.PARTS[part]["name"]).to_upper()], 19, UI.GREEN, "condb")
	name_l.custom_minimum_size.x = 142
	var ch := UI.label("", 19, UI.GREEN)
	ch.custom_minimum_size.x = 60
	var ap := UI.label("", 17, UI.AMBER)
	ap.custom_minimum_size.x = 44
	var fx := UI.label(_effect(part), 15, UI.GREEN_DIM, "cond")
	fx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fx.add_theme_constant_override("line_spacing", -2)
	fx.tooltip_text = _effect(part)
	for l in [name_l, ch, ap, fx]:
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hb.add_child(l)
	b.add_child(hb)
	_part_btn[part] = b
	_part_lbl[part] = {"ch": ch, "ap": ap, "fx": fx, "name": name_l}
	return b

func _effect(part: String) -> String:
	## What a hit on this part does, read from Rules.PARTS.
	var pd: Dictionary = Rules.PARTS[part]
	var bits: Array = []
	var mult := float(pd.get("mult", 1.0))
	if absf(mult - 1.0) > 0.001: bits.append("%+d%% damage" % int(round((mult - 1.0) * 100.0)))
	if pd.has("crit"): bits.append("+%d%% critical" % int(pd["crit"]))
	match String(pd.get("status", "")):
		"blind": bits.append("can blind (aim -40)")
		"crippled_arm": bits.append("can cripple the arm (aim -20)")
		"crippled_leg": bits.append("can cripple the leg (slower)")
		"disarmed":
			var armed: bool = _tgt != null and Rules.weapon_inst(_tgt.c) != null and not _tgt.c.has("natural")
			bits.append("can disarm" if armed else "can disarm (target holds no weapon)")
		"": pass
		var st: bits.append("can cause %s" % String(DB.statuses.get(st, {}).get("name", st)).to_lower())
	if part == "head": bits.append("critical can stun")
	if part == "torso": bits.append("easiest, critical can knock down")
	return ", ".join(bits)

# ---------------------------------------------------------------- queue
func budget() -> int:
	return _cb.focus_budget(_tgt)

func total_ap() -> int:
	var t := 0
	for q in queue: t += _cb.part_cost(_map.player, q["part"])
	return t

func rounds_loaded() -> int:
	## Rounds in the magazine, or -1 for weapons that need none.
	var inst = Rules.weapon_inst(G.player)
	var w := Rules.weapon(G.player)
	if inst == null or String(w["ammo"]) == "": return -1
	return int(inst.get("ammo", 0))

func rounds_needed(extra := 0) -> int:
	## Rounds the queue (plus `extra` more shots) will use; a burst weapon empties `burst` rounds per shot.
	var have := rounds_loaded()
	if have < 0: return 0
	var per := maxi(1, int(Rules.weapon(G.player).get("burst", 0)))
	var used := 0
	for i in queue.size() + extra: used += mini(per, maxi(1, have - used))
	return used

func add_part(part: String) -> bool:
	_flash = ""
	if not Rules.PARTS.has(part) or _tgt == null or not is_instance_valid(_tgt) or _tgt.dead: return false
	var why: String = _cb.can_attack(_map.player, _tgt)
	if why == "" and _cb.active and (not _cb.player_turn or _cb.busy): why = "Wait for your turn."
	if why == "" and total_ap() + _cb.part_cost(_map.player, part) > budget(): why = "Not enough action points for another shot."
	if why == "" and rounds_loaded() >= 0 and rounds_needed() >= rounds_loaded(): why = "No more rounds loaded. Reload first (R)."
	if why != "":
		_flash = why
		Audio.sfx("ui_error")
		_refresh()
		return false
	queue.append({"part": part, "decisive": false})
	_refresh()
	return true

func remove_at(i: int) -> void:
	if i >= 0 and i < queue.size():
		queue.remove_at(i)
		_flash = ""
		_refresh()

func set_decisive(i: int) -> void:
	## Marks queue entry i as the DECISIVE shot (or clears the mark when it already is). Needs a full charge.
	if i < 0 or i >= queue.size(): return
	if not _cb.focus_full():
		_flash = "The Focus charge is not full yet."
		_refresh()
		return
	var was: bool = queue[i]["decisive"]
	for q in queue: q["decisive"] = false
	queue[i]["decisive"] = not was
	_flash = ""
	_refresh()

func _clear_queue() -> void:
	queue.clear()
	_flash = ""
	_refresh()

func _execute() -> void:
	var why: String = _cb.focus_check(_tgt, queue)
	if why != "":
		_flash = why
		Audio.sfx("ui_error")
		_refresh()
		return
	var q := queue.duplicate(true)
	var t = _tgt
	var cb = _cb
	_gs.close_window()
	cb.focus_execute(t, q)

func _hover(part: String) -> void:
	if _fig != null:
		_fig.hot = part
		_fig.queue_redraw()

# ---------------------------------------------------------------- display
func _refresh() -> void:
	if _cb == null or _exec == null or not is_inside_tree(): return
	var alive: bool = _tgt != null and is_instance_valid(_tgt) and not _tgt.dead
	var p = _map.player
	var w := Rules.weapon(G.player)
	var why: String = "The target is gone." if not alive else String(_cb.can_attack(p, _tgt))
	# target
	if alive:
		var he: Dictionary = _cb.health_estimate(_tgt)
		_hp_lbl.text = he["text"]
		_hp_bar.value = float(he["frac"]) * 100.0
		var d := MapView.hex_dist(p.hex, _tgt.hex)
		var cover: int = _map.cover_between(p.hex, _tgt.hex)
		var bits: Array = ["%s" % w["name"], "distance %d / range %d" % [d, int(w["range"])]]
		if cover > 0 and not w["melee"]: bits.append("target in cover (-%d)" % cover)
		for s in _tgt.c.get("statuses", {}):
			if DB.statuses.has(s) and s != "defending": bits.append(String(DB.statuses[s].get("name", s)).to_lower())
		if _tgt.c.get("surrendered", false): bits.append("has surrendered")
		_info.text = "   ".join(bits)
	else:
		_hp_lbl.text = "Dead"
		_hp_bar.value = 0
		_info.text = ""
	# parts
	var bud := budget()
	var used := total_ap()
	for part in PART_ORDER:
		var L: Dictionary = _part_lbl[part]
		var cost: int = _cb.part_cost(p, part)
		var ch: int = _cb.chance(p, _tgt, part) if alive else 0
		L["ch"].text = ("%d%%" % ch) if why == "" else "--"
		L["ap"].text = "%d" % cost
		var can: bool = why == "" and used + cost <= bud
		L["ch"].add_theme_color_override("font_color", (UI.GREEN if ch >= 50 else (UI.AMBER if ch >= 25 else UI.RED)) if why == "" else UI.GREEN_DARK.lightened(0.2))
		L["name"].add_theme_color_override("font_color", UI.GREEN if can else UI.GREEN_DIM.darkened(0.25))
		L["ap"].add_theme_color_override("font_color", UI.AMBER if can else UI.AMBER.darkened(0.5))
	# queue
	for ch in _rows.get_children(): ch.queue_free()
	if queue.is_empty():
		_rows.add_child(UI.label("(empty: pick a body part)", 15, UI.GREEN_DARK.lightened(0.25)))
	var full: bool = _cb.focus_full()
	var i := 0
	for q in queue:
		var row := UI.hbox(4)
		var txt := "%d. %-6s %3d%%  %d AP" % [i + 1, String(Rules.PARTS[q["part"]]["name"]).to_upper(), (_cb.chance(p, _tgt, q["part"]) if alive else 0), _cb.part_cost(p, q["part"])]
		var rb := UI.screen_button(txt, remove_at.bind(i), 16)
		rb.autowrap_mode = TextServer.AUTOWRAP_OFF
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.tooltip_text = "Click to remove this shot"
		if q["decisive"]: rb.add_theme_color_override("font_color", Color("ffd24a"))
		row.add_child(rb)
		if full or q["decisive"]:
			var db := UI.screen_button("DECISIVE" if q["decisive"] else "decisive?", set_decisive.bind(i), 14)
			db.autowrap_mode = TextServer.AUTOWRAP_OFF
			db.custom_minimum_size.x = 96
			db.tooltip_text = "Spend the full Focus charge on this shot: a guaranteed critical if it hits."
			db.add_theme_color_override("font_color", Color("ffd24a") if q["decisive"] else UI.GREEN_DIM)
			row.add_child(db)
		_rows.add_child(row)
		i += 1
	_ap_lbl.text = "AP  %d / %d" % [used, bud]
	_ap_lbl.add_theme_color_override("font_color", UI.RED if used > bud else UI.GREEN)
	var have := rounds_loaded()
	_ammo_lbl.text = ("ROUNDS  %d / %d loaded" % [rounds_needed(), have]) if have >= 0 else ("MELEE" if w["melee"] else "")
	# charge
	var chg: int = _cb.focus_charge()
	_charge_bar.value = chg
	_charge_lbl.text = "FOCUS CHARGE  %d / %d%s" % [chg, Combat.FOCUS_MAX, "   READY" if full else ""]
	_charge_lbl.add_theme_color_override("font_color", Color("ffd24a") if full else UI.BRASS)
	# note and buttons
	var check: String = _cb.focus_check(_tgt, queue)
	var note := ""
	var bad := false
	if _flash != "":
		note = _flash; bad = true
	elif why != "":
		note = why; bad = true
	elif _cb.active and (not _cb.player_turn or _cb.busy):
		note = "Wait for your turn."
	elif not _cb.active and alive:
		if _tgt.hostile_now: note = "Not in combat: EXECUTE opens the fight. You act first and the first shot strikes by surprise."
		else: note = "%s is not hostile. EXECUTE starts a fight, and their people will remember it." % _tgt.c.get("name", "The target")
	elif full and not queue.is_empty():
		note = "Focus is full: mark one queued shot DECISIVE for a guaranteed critical."
	elif check != "" and not queue.is_empty():
		note = check; bad = true
	_note.text = note
	_note.add_theme_color_override("font_color", UI.RED if bad else UI.AMBER)
	_exec.disabled = check != ""
	_clear.disabled = queue.is_empty()
	if _fig != null: _fig.queue_redraw()

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo or _cb == null: return
	var k: int = ev.keycode
	var used := true
	if k >= KEY_1 and k <= KEY_6: add_part(PART_ORDER[k - KEY_1])
	elif k >= KEY_KP_1 and k <= KEY_KP_6: add_part(PART_ORDER[k - KEY_KP_1])
	elif k == KEY_BACKSPACE or k == KEY_DELETE: remove_at(queue.size() - 1)
	elif k == KEY_D: set_decisive(queue.size() - 1)
	elif k == KEY_ENTER or k == KEY_KP_ENTER: _execute()
	elif k == KEY_V or k == KEY_Q: _gs.close_window()
	else: used = false
	if used: get_viewport().set_input_as_handled()

class _Figure extends Control:
	## A schematic body: every part is a clickable zone. Queued shots are numbered on it.
	var win
	var hot := ""
	const ZONES := {
		"eyes": [Rect2(87, 30, 36, 14)],
		"head": [Rect2(77, 8, 56, 58)],
		"hands": [Rect2(30, 170, 26, 26), Rect2(154, 170, 26, 26)],
		"arms": [Rect2(34, 76, 26, 92), Rect2(150, 76, 26, 92)],
		"torso": [Rect2(66, 72, 78, 108)],
		"legs": [Rect2(68, 186, 34, 136), Rect2(108, 186, 34, 136)],
	}
	func part_at(p: Vector2) -> String:
		for part in ["eyes", "head", "hands", "arms", "torso", "legs"]:
			for r in ZONES[part]:
				if (r as Rect2).has_point(p): return part
		return ""
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_exited.connect(func(): hot = ""; queue_redraw())
	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseMotion:
			var h := part_at(ev.position)
			if h != hot:
				hot = h
				queue_redraw()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var part := part_at(ev.position)
			if part != "" and win != null:
				Audio.sfx("ui_click")
				win.add_part(part)
	func _draw() -> void:
		var counts := {}
		var marks := {}
		var decisive := ""
		if win != null:
			var i := 0
			for q in win.queue:
				i += 1
				counts[q["part"]] = int(counts.get(q["part"], 0)) + 1
				marks[q["part"]] = (String(marks[q["part"]]) + " " if marks.has(q["part"]) else "") + str(i)
				if q["decisive"]: decisive = q["part"]
		for part in ["legs", "torso", "arms", "hands", "head", "eyes"]:
			var queued: bool = counts.has(part)
			var fill := Color(0.1, 0.35, 0.18, 0.35)
			if queued: fill = Color(0.95, 0.6, 0.15, 0.45)
			if part == decisive: fill = Color(1.0, 0.82, 0.2, 0.7)
			if part == hot: fill = fill.lightened(0.25)
			var line: Color = UI.GREEN if (part == hot or queued) else UI.GREEN_DIM
			for r in ZONES[part]:
				var rr: Rect2 = r
				if part == "head":
					draw_circle(rr.get_center(), rr.size.x * 0.5, fill)
					draw_arc(rr.get_center(), rr.size.x * 0.5, 0, TAU, 32, line, 2.0, true)
				elif part == "eyes":
					draw_rect(rr, fill)
					draw_rect(rr, line, false, 1.5)
					draw_circle(rr.position + Vector2(9, 7), 3.0, line)
					draw_circle(rr.position + Vector2(27, 7), 3.0, line)
				else:
					draw_rect(rr, fill)
					draw_rect(rr, line, false, 2.0)
			if queued:
				var first: Rect2 = ZONES[part][0]
				var at := first.get_center() + Vector2(-5.0 * String(marks[part]).length() * 0.5, 6)
				if part == "head": at = Vector2(first.end.x + 6, first.position.y + 14)        # beside the head, clear of the eyes
				elif part == "eyes": at = Vector2(first.end.x + 22, first.get_center().y + 8)
				draw_string(UI.f_condb, at, String(marks[part]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff2c0"))
		if hot != "":
			draw_string(UI.f_condb, Vector2(4, 16), String(Rules.PARTS[hot]["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.GREEN)
