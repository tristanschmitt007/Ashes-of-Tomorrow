extends Control
## Window "terminal" (agent A19): the screen of a controller that belongs to a puzzle (scripts/systems/puzzles.gd).
## Opened with G.request.emit("window", "terminal") after G.ctx["pz"] = {"id": puzzle id, "part": part} was set.
## Two faces:
##   hack   the bus pulse game of a "terminal" puzzle: every relay must be OPEN before the watchdog runs out of patience.
##          A bus line flips a fixed set of relays. Computing shows the wiring early, buys pulses and unlocks ANALYSE.
##   panel  status text and choices of any other puzzle (fuse board, drain control, the box beside a locked door).
## Without an argument (hotkey, test harness) it shows an idle screen. Keys in hack mode: A..G pulse a line.
## For tests: press_line(i), press_analyse(), press_option(id), then read `mode`, `last`, `last_kind`.

const Puzzles := preload("res://scripts/systems/puzzles.gd")

var gs
var pid := ""
var part := ""
var mode := "idle"            # idle | hack | panel
var last := ""                # the line at the bottom of the screen
var last_kind := "info"
var options: Array = []       # what the screen offers right now: [{id, label, tag, ok, why}]
var _from: Array = []         # the screens a link was followed from: [[puzzle id, part]]
var _body: PanelContainer
var _title: Label
var _relays: _Relays

func open(g, arg) -> void:
	gs = g
	var a = arg
	if a == null and G.ctx.get("pz") is Dictionary:
		a = G.ctx["pz"]
		G.ctx.erase("pz")
	if a is Dictionary:
		pid = String(a.get("id", ""))
		part = String(a.get("part", ""))
	var w := UI.make_window("TERMINAL", Vector2(900, 620), gs.close_window)
	add_child(w["root"])
	_body = w["body"]
	_title = w["header"].get_child(0)
	_pick_mode()
	_build()

func _pick_mode() -> void:
	var d := Puzzles.pdef(pid) if pid != "" else {}
	if d.is_empty():
		mode = "idle"
	elif String(d.get("kind", "")) == "terminal" and part != "panel" and not Puzzles.solved(pid):
		mode = "hack"
	else:
		mode = "panel"

func _say(text: String, kind := "info") -> void:
	last = text
	last_kind = kind

func _col(kind: String) -> Color:
	match kind:
		"good": return UI.GREEN
		"bad": return UI.RED
		"warn": return UI.AMBER
	return UI.GREEN_DIM

# ------------------------------------------------------------------ building the screen
func _build() -> void:
	for ch in _body.get_children():
		_body.remove_child(ch)
		ch.queue_free()
	_relays = null
	options = []
	var v := UI.vbox(8)
	_body.add_child(v)
	match mode:
		"hack": _build_hack(v)
		"panel": _build_panel(v)
		_: _build_idle(v)
	v.add_child(UI.spacer(0, 0, true))
	var foot := UI.label(("> " + last) if last != "" else "> _", 17, _col(last_kind), "crt")
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size = Vector2(0, 46)
	v.add_child(foot)

func _build_idle(v: VBoxContainer) -> void:
	_title.text = "TERMINAL"
	v.add_child(UI.label("NO CARRIER", 30, UI.GREEN, "crt"))
	var r := UI.rich("The cursor blinks in an empty field. Whatever this screen once talked to has stopped answering, and it is too polite to say so.", 17)
	v.add_child(r)
	v.add_child(UI.spacer(0, 10))
	v.add_child(UI.screen_button("> Log off", func(): gs.close_window()))

func _build_panel(v: VBoxContainer) -> void:
	var p := Puzzles.panel(pid, part)
	_title.text = String(p["title"])
	var text := UI.rich("", 17)
	text.add_theme_font_override("normal_font", UI.f_mono)
	text.text = String(p["text"]).replace("[", "[lb]")
	v.add_child(UI.scroll(text, Vector2(0, 150)))
	options = p["options"]
	if not options.is_empty():
		v.add_child(_rule())
		for o in options:
			v.add_child(_option_button(o))
	v.add_child(UI.screen_button("> Step back", step_back))

func _rule() -> Control:
	var c := ColorRect.new()
	c.color = UI.GREEN_DARK
	c.custom_minimum_size = Vector2(0, 2)
	return c

func _option_button(o: Dictionary) -> Button:
	var label := "> " + String(o["label"])
	if String(o.get("tag", "")) != "": label += "   [%s]" % String(o["tag"])
	var id := String(o["id"])
	var b := UI.screen_button(label, func(): press_option(id))
	if not o.get("ok", true):
		b.add_theme_color_override("font_color", UI.GREEN_DARK.lightened(0.3))
		b.tooltip_text = String(o.get("why", ""))
	return b

func _build_hack(v: VBoxContainer) -> void:
	var d := Puzzles.pdef(pid)
	var s := Puzzles.term(pid)
	var n := int(s["n"])
	_title.text = String(d.get("name", "Controller")).to_upper()
	var head := UI.rich(String(d.get("desc", "A service port. Behind it a row of interlock relays, every one of them latched, and a watchdog that counts what you do.")), 16)
	v.add_child(head)
	var row := UI.hbox(18)
	_relays = _Relays.new()
	_relays.n = n
	_relays.cur = int(s["cur"])
	_relays.custom_minimum_size = Vector2(n * 62 + 8, 74)
	row.add_child(_relays)
	var info := UI.vbox(2)
	var left := int(s["left"])
	var budget := maxi(left, Puzzles.term_budget(pid))
	info.add_child(UI.label("WATCHDOG  %s%s" % ["#".repeat(left), "-".repeat(maxi(0, budget - left))], 18, UI.AMBER if left <= 2 else UI.GREEN, "crt"))
	info.add_child(UI.label("%d PULSE%s LEFT BEFORE IT TRIPS" % [left, "" if left == 1 else "S"], 15, UI.AMBER if left <= 2 else UI.GREEN_DIM))
	info.add_child(UI.label("AMBER = LATCHED     DARK = OPEN     GOAL: ALL OPEN", 14, UI.GREEN_DIM))
	row.add_child(info)
	v.add_child(row)
	v.add_child(_rule())
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 0)
	for i in n:
		var line := i
		var b := UI.screen_button("> PULSE LINE %s" % char(65 + i), func(): press_line(line), 17)
		b.custom_minimum_size = Vector2(190, 0)
		var visible_now := Puzzles.term_visible(pid, i)
		var mask := int(s["masks"][i]) if visible_now else 0
		b.mouse_entered.connect(func():
			if _relays != null:
				_relays.hover = mask
				_relays.queue_redraw())
		b.mouse_exited.connect(func():
			if _relays != null:
				_relays.hover = 0
				_relays.queue_redraw())
		grid.add_child(b)
		grid.add_child(UI.label("FLIPS  " + Puzzles.term_mask_text(pid, i), 17, UI.GREEN if visible_now else UI.GREEN_DARK.lightened(0.3)))
		grid.add_child(UI.label("<< ANALYSIS" if int(s.get("hint", -1)) == i else "", 15, UI.AMBER))
	v.add_child(grid)
	v.add_child(_rule())
	var dc := int(d.get("dc", 40))
	if Puzzles.term_can_analyse(pid):
		v.add_child(UI.screen_button("> ANALYSE the bus   [Computing %d, costs one pulse]" % dc, press_analyse, 17))
	else:
		var hint := "Wiring of a line shows once it was pulsed." if G.skill("computing") < dc - 20 else "You can read the wiring off the board."
		v.add_child(UI.label("  %s ANALYSE needs Computing %d (you have %d)." % [hint, dc, G.skill("computing")], 14, UI.GREEN_DARK.lightened(0.3)))
	options = []
	for w in Puzzles.ways(pid, part):
		var r := Puzzles.way_req(pid, w)
		options.append({"id": String(w.get("id", "")), "label": String(w.get("label", "Try something else")), "tag": r["tag"], "ok": r["ok"], "why": r["why"]})
	for o in options: v.add_child(_option_button(o))
	v.add_child(UI.screen_button("> Log off", step_back, 17))

# ------------------------------------------------------------------ actions (buttons, keys and tests come through here)
func press_line(i: int) -> void:
	if mode != "hack": return
	var r := Puzzles.term_pulse(pid, i)
	_say(String(r["text"]), String(r["kind"]))
	_after()

func _after() -> void:
	## After anything that may have solved the puzzle on screen: back to the screen the link came from, or the closing status.
	if pid != "" and Puzzles.solved(pid):
		if not _from.is_empty():
			var b: Array = _from.pop_back()
			pid = String(b[0])
			part = String(b[1])
		_pick_mode()
	_build()

func press_analyse() -> void:
	if mode != "hack": return
	var r := Puzzles.term_analyse(pid)
	_say(String(r["text"]), String(r["kind"]))
	_build()

func press_option(id: String) -> void:
	if mode == "idle": return
	var r := Puzzles.choose(pid, part, id)
	if r.has("open"):
		var other := String(r["open"])
		var od := Puzzles.pdef(other)
		if String(od.get("kind", "")) == "keypad":
			G.ctx["pz"] = {"id": other, "part": "panel_link"}
			G.request.emit("window", "keypad")
			return
		_from.append([pid, part])
		pid = other
		part = "link"
		last = ""
		_pick_mode()
		_build()
		return
	_say(String(r.get("text", "")), String(r.get("kind", "info")))
	_after()

func step_back() -> void:
	## "Step back" / "Log off": to the screen a link came from, else the window closes.
	if _from.is_empty():
		gs.close_window()
		return
	var b: Array = _from.pop_back()
	pid = String(b[0])
	part = String(b[1])
	last = ""
	_pick_mode()
	_build()

func _input(ev: InputEvent) -> void:
	if mode != "hack" or not (ev is InputEventKey) or not ev.pressed or ev.echo: return
	if gs == null or gs.window != self: return
	var k: int = ev.keycode
	if k >= KEY_A and k <= KEY_G:
		var i := k - KEY_A
		if i < int(Puzzles.term(pid)["n"]):
			get_viewport().set_input_as_handled()
			press_line(i)

class _Relays extends Control:
	var n := 4
	var cur := 0
	var hover := 0
	func _draw() -> void:
		var f: Font = UI.f_crt
		for i in n:
			var r := Rect2(4 + i * 62, 4, 54, 54)
			var on := (cur & (1 << i)) != 0
			draw_rect(r, Color(0.02, 0.07, 0.04))
			if on:
				draw_rect(r.grow(-3), UI.AMBER)
				draw_rect(r.grow(-3), Color(1, 1, 1, 0.25), false, 2.0)
			else:
				draw_rect(r.grow(-3), UI.GREEN_DARK, false, 2.0)
			var txt := str(i + 1)
			var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
			draw_string(f, r.position + Vector2((r.size.x - ts.x) * 0.5, 36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, UI.INK if on else UI.GREEN_DIM)
			if hover & (1 << i):
				draw_rect(Rect2(r.position.x + 6, r.end.y + 4, r.size.x - 12, 5), UI.GREEN)
