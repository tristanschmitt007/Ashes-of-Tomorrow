extends Control
## Window "keypad" (agent A19): ten keys and a display for a "keypad" puzzle (scripts/systems/puzzles.gd).
## Opened with G.request.emit("window", "keypad") after G.ctx["pz"] = {"id": puzzle id, "part": part} was set.
## Three wrong codes cost time (never more than that). With enough Computing the display keeps every digit that was right.
## The right column shows what the player has found out about the code and the other ways to get the thing open.
## Keys: 0..9, Backspace, Enter. Without an argument the pad is dead but every key still answers.
## For tests: press("4"), clear(), enter(), press_way(id), then read `shown`, `status`, `last`.

const Puzzles := preload("res://scripts/systems/puzzles.gd")

var gs
var pid := ""
var part := ""
var shown := ""               # digits typed so far
var status := "ENTER CODE"
var status_kind := "info"
var last := ""                # answer to the last way that was tried
var _len := 4
var _body: PanelContainer
var _display: Label
var _status: Label
var _marks: Label
var _side: VBoxContainer

func open(g, arg) -> void:
	gs = g
	var a = arg
	if a == null and G.ctx.get("pz") is Dictionary:
		a = G.ctx["pz"]
		G.ctx.erase("pz")
	if a is Dictionary:
		pid = String(a.get("id", ""))
		part = String(a.get("part", ""))
	var d := Puzzles.pdef(pid) if pid != "" else {}
	if d.is_empty() or String(d.get("kind", "")) != "keypad": pid = ""
	var w := UI.make_window(String(d.get("name", "Keypad")).to_upper() if pid != "" else "KEYPAD", Vector2(860, 600), gs.close_window)
	add_child(w["root"])
	_body = w["body"]
	if pid != "":
		_len = Puzzles.keypad_len(pid)
		if Puzzles.solved(pid): _set_status("OPEN", "good")
		elif not Puzzles.needs_ok(d): _set_status(String(d.get("needs_text", "NO SUPPLY")), "bad")
	else:
		_set_status("NO SUPPLY", "bad")
	var row := UI.hbox(22)
	_body.add_child(row)
	# left: display and keys
	var left := UI.vbox(8)
	left.custom_minimum_size = Vector2(330, 0)
	row.add_child(left)
	var disp := UI.inset(10)
	var dv := UI.vbox(0)
	disp.add_child(dv)
	_display = UI.label("", 46, UI.GREEN, "crt")
	_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_display)
	_marks = UI.label("", 15, UI.AMBER)
	_marks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(_marks)
	_status = UI.label("", 18, UI.GREEN_DIM, "crt")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_status)
	left.add_child(disp)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "ENT"]:
		var key: String = k
		var b := UI.button(key, func(): _key(key), 100)
		b.custom_minimum_size = Vector2(100, 62)
		b.add_theme_font_size_override("font_size", 24)
		grid.add_child(b)
	var gc := CenterContainer.new()
	gc.add_child(grid)
	left.add_child(gc)
	# right: what is known, and the other ways
	_side = UI.vbox(8)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_side)
	_refresh()

func _set_status(text: String, kind := "info") -> void:
	status = text
	status_kind = kind

func _key(k: String) -> void:
	match k:
		"CLR": clear()
		"ENT": enter()
		_: press(k)

# ------------------------------------------------------------------ actions (buttons, keys and tests come through here)
func press(digit: String) -> void:
	if pid != "" and Puzzles.solved(pid): return
	if shown.length() >= _len: shown = ""
	shown += digit.left(1)
	Audio.sfx("terminal_beep", 0.0, -6.0)
	if status_kind != "info" and pid != "": _set_status("ENTER CODE")
	_refresh()

func clear() -> void:
	shown = ""
	if pid != "" and not Puzzles.solved(pid): _set_status("ENTER CODE")
	_refresh()

func enter() -> void:
	if pid == "":
		_set_status("NO SUPPLY", "bad")
		Audio.sfx("ui_error")
		shown = ""
		_refresh()
		return
	if Puzzles.solved(pid):
		_refresh()
		return
	if shown.length() < _len:
		_set_status("%d DIGITS" % _len, "bad")
		Audio.sfx("ui_error")
		_refresh()
		return
	var r := Puzzles.keypad_enter(pid, shown)
	_set_status(String(r["text"]), "good" if r["ok"] else "bad")
	if not r["ok"]: shown = ""
	_refresh()

func press_way(id: String) -> void:
	if pid == "": return
	var r := Puzzles.take_way(pid, part, id)
	last = String(r["text"])
	if Puzzles.solved(pid): _set_status("OPEN", "good")
	_refresh()

# ------------------------------------------------------------------ drawing
func _refresh() -> void:
	var done := pid != "" and Puzzles.solved(pid)
	var txt := ""
	for i in _len:
		txt += (shown[i] if i < shown.length() else "_") + (" " if i < _len - 1 else "")
	_display.text = txt if not done else " ".join(String(Puzzles.pdef(pid).get("code", "")).split(""))
	_display.add_theme_color_override("font_color", UI.GREEN if not done else Color("b6ff6a"))
	_status.text = status
	_status.add_theme_color_override("font_color", UI.RED if status_kind == "bad" else (Color("b6ff6a") if status_kind == "good" else UI.GREEN_DIM))
	var marks: Array = Puzzles.st(pid).get("marks", []) if pid != "" else []
	var mt := ""
	var any := false
	if not done and pid != "":
		var code := String(Puzzles.pdef(pid).get("code", ""))
		for i in mini(marks.size(), code.length()):
			if marks[i]: any = true
			mt += (code[i] if marks[i] else ".") + " "
	_marks.text = ("DIAG  " + mt.strip_edges()) if any else ""
	for ch in _side.get_children():
		_side.remove_child(ch)
		ch.queue_free()
	if pid == "":
		_side.add_child(UI.label("DEAD PAD", 22, UI.GREEN, "crt"))
		var idle := UI.rich("The keys give under the thumb and come back. Nothing behind them is listening.", 17)
		_side.add_child(idle)
		_side.add_child(UI.spacer(0, 0, true))
		_side.add_child(UI.screen_button("> Step back", func(): gs.close_window()))
		return
	var d := Puzzles.pdef(pid)
	var s := Puzzles.st(pid)
	if String(d.get("desc", "")) != "":
		_side.add_child(UI.rich(String(d["desc"]), 16))
	var clue := Puzzles.clue_text(pid)
	_side.add_child(UI.label("FROM YOUR NOTES", 15, UI.GREEN_DIM, "crt"))
	var note := UI.rich(clue if clue != "" else "Nothing yet. Somebody will have written it down somewhere; people always did.", 16)
	note.add_theme_color_override("default_color", UI.BRASS if clue != "" else UI.GREEN_DARK.lightened(0.3))
	_side.add_child(note)
	if not done:
		var fails := int(s.get("fails", 0))
		var maxf := int(d.get("max_fails", 3))
		_side.add_child(UI.label("ATTEMPTS BEFORE LOCKOUT: %d" % maxi(0, maxf - fails), 15, UI.AMBER if maxf - fails <= 1 else UI.GREEN_DIM))
		var diag = d.get("diag", ["computing", 35])
		if diag is Array and diag.size() >= 2:
			var have := G.skill(String(diag[0])) >= int(diag[1])
			_side.add_child(UI.label("DIAGNOSTIC TAP: %s" % ("LIVE, right digits stay on the display" if have else "needs %s %d" % [String(DB.skills.get(String(diag[0]), {}).get("name", diag[0])), int(diag[1])]),
				14, UI.GREEN_DIM if have else UI.GREEN_DARK.lightened(0.3)))
		var ways := Puzzles.ways(pid, part)
		if not ways.is_empty():
			var rule := ColorRect.new()
			rule.color = UI.GREEN_DARK
			rule.custom_minimum_size = Vector2(0, 2)
			_side.add_child(rule)
			for w in ways:
				var r := Puzzles.way_req(pid, w)
				var label := "> " + String(w.get("label", "Try something else"))
				if String(r["tag"]) != "": label += "   [%s]" % String(r["tag"])
				var id := String(w.get("id", ""))
				var b := UI.screen_button(label, func(): press_way(id), 16)
				if not r["ok"]:
					b.add_theme_color_override("font_color", UI.GREEN_DARK.lightened(0.3))
					b.tooltip_text = String(r["why"])
				_side.add_child(b)
	else:
		_side.add_child(UI.label(String(d.get("done_text", "It is open.")), 16, Color("b6ff6a")))
	_side.add_child(UI.spacer(0, 0, true))
	if last != "":
		var ll := UI.label("> " + last, 15, UI.GREEN_DIM)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side.add_child(ll)
	_side.add_child(UI.screen_button("> Step back", func(): gs.close_window(), 16))

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo: return
	if gs == null or gs.window != self: return
	var k: int = ev.keycode
	var handled := true
	if k >= KEY_0 and k <= KEY_9: press(str(k - KEY_0))
	elif k >= KEY_KP_0 and k <= KEY_KP_9: press(str(k - KEY_KP_0))
	elif k == KEY_BACKSPACE or k == KEY_DELETE: clear()
	elif k == KEY_ENTER or k == KEY_KP_ENTER: enter()
	else: handled = false
	if handled: get_viewport().set_input_as_handled()
