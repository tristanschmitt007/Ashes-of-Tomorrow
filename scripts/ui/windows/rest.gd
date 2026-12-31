extends Control
## Rest window (agent A10): sleep or wait. Opened with key T, the HUD button REST, a bed or tent on the map, or the
## effect rest_at('bed' | 'tent' | 'bedroll' | 'fire' | 'ground').
## The quality of the spot decides how fast fatigue and wounds mend; in dangerous places every hour carries a chance
## that something finds the sleeper (the window closes and the fight starts). The rules are in scripts/systems/survival.gd.
##
## SLEEP hands the night to the map extension "sleep" (scripts/world/ext/sleep.gd): this window hides, the player is seen
## lying down, and the extension calls start() and step() while the picture is dark. Where it has nothing to show, and for
## WAIT, the hours run here in the window.
##
## Functions tests may call: start(asleep), step() (one hour), run_all() (to the end, no animation), stop(), lie_down().
const Survival = preload("res://scripts/systems/survival.gd")
const STEP_TIME := 0.16                 # seconds of real time per hour of rest

var spot: Dictionary = {}
var hours := 8
var running := false
var asleep := true
var done := 0
var interrupted := false
var _gs = null
var _map = null
var _left := 0
var _t := 0.0
var _clock: Label
var _spot: RichTextLabel
var _safe: RichTextLabel
var _bars := {}                         # key -> [ProgressBar, Label]
var _hours: Label
var _fore: Label
var _msg: Label
var _b_sleep: Button
var _b_wait: Button
var _b_stop: Button
var _ctl: Array = []                    # buttons that are locked while time runs
var night = null                        # the extension that shows this night on the map, null: the hours run in the window
var _panel: Control
var _dark: ColorRect
var _big: Label

func open(gs, arg) -> void:
	_gs = gs
	_map = gs.get("map") if gs != null else null
	var hint := ""
	if arg is String:
		hint = arg
	elif G.ctx.has("rest"):
		hint = String(G.ctx["rest"])
		G.ctx.erase("rest")
	spot = Survival.rest_spot(_map, hint)
	hours = 8 if float(G.player.get("fatigue", 0.0)) < 20.0 else clampi(Survival.hours_until_rested(G.player, spot), 1, 12)
	var clock := int(G.state["time"]) % 1440
	if ["bedroll", "fire", "ground", "camp"].has(String(spot.get("kind", ""))) and (clock >= 19 * 60 or clock < 3 * 60): hours = Survival.hours_until(6)      # an evening by the fire: until sunrise
	_build()
	_refresh()
	var why: String = Survival.can_rest(_map)
	if why != "": _say(why, UI.RED)

func _build() -> void:
	var win := UI.make_window("REST", Vector2(800, 580), func(): _close())
	add_child(win["root"])
	_panel = win["root"]
	var v := UI.vbox(8)
	win["body"].add_child(v)
	_clock = UI.label("", 20, UI.GREEN, "condb")
	v.add_child(_clock)
	_spot = UI.rich("", 16)
	v.add_child(_spot)
	_safe = UI.rich("", 16)
	v.add_child(_safe)
	v.add_child(UI.spacer(0, 2))
	for d in [["hp", "HEALTH", Color("c23a2a")], ["food", "FOOD", UI.GREEN_DIM], ["water", "WATER", UI.GREEN_DIM], ["rest", "REST", UI.GREEN_DIM]]:
		var row := UI.hbox(10)
		var k := UI.label(d[1], 16, UI.GREEN_DIM, "condb")
		k.custom_minimum_size.x = 90
		row.add_child(k)
		var b := UI.bar(d[2], Vector2(300, 14))
		b.max_value = 100
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var val := UI.label("", 15)
		val.custom_minimum_size.x = 230
		row.add_child(val)
		v.add_child(row)
		_bars[d[0]] = [b, val]
	v.add_child(UI.spacer(0, 4))
	var hr := UI.hbox(8)
	var hl := UI.label("HOURS", 16, UI.GREEN_DIM, "condb")
	hl.custom_minimum_size.x = 90
	hr.add_child(hl)
	var minus := UI.button("-", func(): set_hours(hours - 1), 42, "One hour less")
	hr.add_child(minus)
	_hours = UI.label("8", 22, UI.GREEN, "condb")
	_hours.custom_minimum_size.x = 44
	_hours.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hr.add_child(_hours)
	var plus := UI.button("+", func(): set_hours(hours + 1), 42, "One hour more")
	hr.add_child(plus)
	hr.add_child(UI.spacer(8, 0))
	var b_rested := UI.button("UNTIL RESTED", func(): set_hours(Survival.hours_until_rested(G.player, spot)), 0, "As long as it takes to sleep off the fatigue in this spot")
	var b_dawn := UI.button("UNTIL DAWN", func(): set_hours(Survival.hours_until(6)), 0, "Until 06:00")
	var b_dusk := UI.button("UNTIL DUSK", func(): set_hours(Survival.hours_until(20)), 0, "Until 20:00")
	for b in [b_rested, b_dawn, b_dusk]:
		b.add_theme_font_size_override("font_size", 16)
		hr.add_child(b)
	v.add_child(hr)
	_fore = UI.label("", 15, UI.GREEN_DIM)
	_fore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_fore)
	v.add_child(UI.spacer(0, 0, true))
	var br := UI.hbox(12)
	_b_sleep = UI.button("SLEEP", func(): lie_down(), 170, "Sleep for the chosen hours. Cures fatigue and mends wounds; hunger and thirst go on, more slowly.")
	_b_wait = UI.button("WAIT", func(): start(false), 170, "Let the hours pass awake. No rest, but you are harder to surprise.")
	_b_stop = UI.button("GET UP", func(): stop(), 170, "Stop now")
	br.add_child(_b_sleep)
	br.add_child(_b_wait)
	br.add_child(_b_stop)
	v.add_child(br)
	_msg = UI.label("", 16, UI.AMBER)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.y = 44
	v.add_child(_msg)
	_ctl = [minus, plus, b_rested, b_dawn, b_dusk, _b_sleep, _b_wait]

func _close() -> void:
	if running: stop()
	if _gs != null and _gs.has_method("close_window"): _gs.close_window()

func on_close() -> void:
	if running: stop()                  # Esc while asleep: the hours already slept count
	if night != null:
		var n = night
		night = null
		n.break_off()

# ---------------------------------------------------------------- the night on the map (ext/sleep.gd)
func lie_down() -> void:
	## SLEEP: the player is seen going to sleep where there is something to see, otherwise the hours run at once.
	if running or night != null: return
	var ext = _map.ext.get("sleep") if _map != null and is_instance_valid(_map) else null
	if ext == null or Survival.can_rest(_map) != "":
		start(true)
		return
	night = ext
	if not ext.begin(self, spot):
		night = null
		start(true)
		return
	_panel.visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dark = ColorRect.new()
	_dark.color = Color(0.004, 0.006, 0.01)
	_dark.modulate.a = 0.0
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dark)
	_big = UI.label("", 54, UI.GREEN, "condb")
	_big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_big.modulate.a = 0.0
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_big)

func night_dark(k: float, clock: String) -> void:
	## How dark the picture is (0 to 1), and the hour that stands in the dark.
	if _dark == null: return
	_dark.modulate.a = k
	_big.text = clock
	_big.modulate.a = clampf(k * 4.0 - 3.0, 0.0, 0.85)

func night_over() -> void:
	## The player is on their feet again: the window has nothing more to say (the log has it).
	night = null
	if _gs != null and _gs.has_method("close_window"): _gs.close_window()

func _input(ev: InputEvent) -> void:
	if night == null or not ev.is_pressed() or ev.is_echo(): return
	if not (ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton): return
	get_viewport().set_input_as_handled()
	if ev is InputEventKey and ev.keycode == KEY_ESCAPE: night.wake()
	else: night.fast = true

func _say(text: String, color := UI.AMBER) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)

func set_hours(h: int) -> void:
	if running: return
	hours = clampi(h, 1, 24)
	_refresh()

func _stage_word(need: String) -> String:
	var st: int = Survival.need_stage(G.player, need)
	if st == 0 or Survival.lvl() == 0: return ""
	return String(DB.statuses.get(Survival.NEED[need]["st"][mini(st, 2) - 1], {}).get("name", "")).to_lower() + (" (critical)" if st == 3 else "")

func _refresh() -> void:
	var p: Dictionary = G.player
	if p.is_empty(): return
	var def: Dictionary = _map.def if _map != null and is_instance_valid(_map) else {}
	_clock.text = "%s    %s" % [G.time_text(), String(def.get("name", ""))]
	var dg: Dictionary = Survival.rest_danger(_map, spot)
	_spot.text = "%s  %s  %s%s" % [UI.col("SPOT", UI.GREEN_DIM), String(spot.get("name", "")).to_upper(), UI.col("(%s rest)" % String(spot.get("q", "")), UI.GREEN_DIM),
		UI.col("   a fire burns close by", UI.AMBER) if spot.get("fire", false) else ""]
	var col: Color = UI.GREEN if dg["label"] == "SAFE" else (UI.AMBER if dg["label"] == "UNEASY" else UI.RED)
	var odds := ""
	if float(dg["p"]) > 0.0: odds = "  About %d%% an hour asleep that you are found." % maxi(1, int(round(float(dg["p"]) * 100.0)))
	_safe.text = "%s  %s  %s%s" % [UI.col("SAFETY", UI.GREEN_DIM), UI.col(String(dg["label"]), col), String(dg["why"]), odds]
	var mx := Rules.max_hp(p)
	_bars["hp"][0].max_value = mx
	_bars["hp"][0].value = int(p["hp"])
	_bars["hp"][1].text = "%d / %d" % [int(p["hp"]), mx]
	var on: bool = Survival.lvl() > 0
	for d in [["food", "hunger"], ["water", "thirst"], ["rest", "fatigue"]]:
		var left := 100.0 - float(p.get(d[1], 0.0))
		var st: int = Survival.need_stage(p, d[1]) if on else 0
		var bar: ProgressBar = _bars[d[0]][0]
		bar.value = left if on else 100.0
		bar.add_theme_stylebox_override("fill", UI.flat(UI.RED if st >= 2 else (UI.AMBER if st == 1 else UI.GREEN_DIM), Color(0, 0, 0, 0), 0, 0))
		var lab: Label = _bars[d[0]][1]
		lab.text = ("%d%%  %s" % [int(left), _stage_word(d[1])]) if on else "not needed (survival off)"
		lab.add_theme_color_override("font_color", UI.RED if st >= 2 else (UI.AMBER if st == 1 else UI.GREEN))
	_hours.text = str(_left if running else hours)
	if running:
		_fore.text = "%s... %d h done, %d h to go." % ["Sleeping" if asleep else "Waiting", done, _left]
	else:
		var a: Dictionary = Survival.forecast(p, hours, spot, true)
		_fore.text = "After %d h of sleep here: health %d, food %d%%, water %d%%, rest %d%%." % [hours, int(a["hp"]), int(100.0 - a["hunger"]), int(100.0 - a["thirst"]), int(100.0 - a["fatigue"])]
	for b in _ctl: b.disabled = running
	_b_stop.disabled = not running

func start(sleep := true) -> bool:
	## Begins to sleep (or to wait) for `hours`. False when it is not possible here and now.
	if running: return false
	var why: String = Survival.can_rest(_map)
	if why != "":
		_say(why, UI.RED)
		Audio.sfx("ui_error")
		return false
	asleep = sleep
	running = true
	interrupted = false
	done = 0
	_left = hours
	_t = 0.0
	_say("You lie down and let go." if asleep else "You find a place to sit and watch the light change.", UI.GREEN)
	_refresh()
	return true

func stop() -> void:
	if not running: return
	_end("You get up after %d h." % done if done > 0 else "You get up again.")

func _end(text: String) -> void:
	running = false
	if asleep: Survival.finish_sleep(done, spot)
	if done > 0: G.say(("You slept for %d h (%s)." % [done, String(spot.get("name", "")).to_lower()]) if asleep else ("You waited for %d h." % done), "info")
	_say(text, UI.GREEN)
	_refresh()

func step() -> void:
	## One hour passes.
	if not running: return
	var r: Dictionary = Survival.rest_hour(_map, spot, asleep)
	done += 1
	_left -= 1
	if int(G.player.get("hp", 0)) <= 0:
		running = false
		return
	if r["attack"]:
		running = false
		interrupted = true
		var gs = _gs
		var map = _map
		var was_asleep := asleep
		if done > 0: G.say(("You slept for %d h." % done) if asleep else ("You waited for %d h." % done), "info")
		if gs != null and gs.has_method("close_window"): gs.close_window()
		if not Survival.interrupt(map, was_asleep): G.say("Something moved out there and woke you. It did not come closer.", "dim")
		return
	if r["stop"]:
		_end(String(r["why"]) if String(r["why"]) != "" else "You are awake.")
	elif _left <= 0:
		var rested: bool = float(G.player.get("fatigue", 0.0)) <= 5.0
		_end(("You wake after %d h%s." % [done, ", rested" if rested else ""]) if asleep else ("%d h later." % done))
	else:
		_refresh()

func run_all() -> void:
	## The rest of the hours at once (tests).
	var guard := 0
	while running and guard < 100:
		guard += 1
		step()

func _process(dt: float) -> void:
	if not running or night != null: return
	_t += dt
	if _t >= STEP_TIME:
		_t = 0.0
		step()
