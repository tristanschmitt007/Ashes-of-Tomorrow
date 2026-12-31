extends Control
## Settings. Values live in G.settings, take effect at once (G.apply_settings) and are stored with
## G.save_settings(). Host `gs` is the GameScreen or the main menu (only close_window() is used).

var settings_path: String = G.SETTINGS_PATH     # tests point this at a scratch file
var _sliders := {}                              # key -> HSlider
var _checks := {}                               # key -> CheckBox
var _choices := {}                              # key -> [Button]
var _dirty := false

func open(gs, _arg) -> void:
	var w := UI.make_window("SETTINGS", Vector2(920, 750), gs.close_window)
	add_child(w["root"])
	var v := UI.vbox(3)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 6)
	pad.add_theme_constant_override("margin_right", 18)
	pad.add_child(v)
	w["body"].add_child(UI.scroll(pad))
	_head(v, "SOUND")
	_slider(v, "music", "Music")
	_slider(v, "sfx", "Effects")
	_slider(v, "amb", "Ambience")
	_head(v, "DISPLAY")
	var dh := UI.hbox(40)
	v.add_child(dh)
	_check(dh, "fullscreen", "Fullscreen", "")
	_check(dh, "grade", "Colour grading", "")
	v.add_child(_note("Colour grading is the gritty film look over the map. Turn it off for a plain, brighter picture."))
	_choice(v, "flora", "Vegetation", ["OFF", "LOW", "FULL"], "Grass, weeds and other ground cover that moves in the wind. Low or off helps a slow machine.")      # A02: scripts/world/ext/flora.gd
	# A39 (docs/PERFORMANCE.md): the three things that cost a weak graphics card most
	G.perf_keys(true)      # their keys exist while this window can change them (a default is not kept in G.settings otherwise)
	_choice(v, "lights", "Lights", ["SIMPLE", "FULL"], "Simple: lamps that hardly show in daylight stay dark and only the eight lights nearest to you shine. The biggest gain on a weak graphics card.")
	_choice(v, "particles", "Weather and dust", ["OFF", "FEW", "FULL"], "Falling rain, ash and snow, drifting mist, fireflies. Only what you see changes: the weather itself stays.")
	_choice(v, "lightning", "Lightning", ["SOFT", "FULL"], "Soft: a thunderstorm brightens the sky slowly and only a little, without flashes. For eyes that do not like flicker.")
	_choice(v, "tex_quality", "Texture detail", ["HALF", "FULL"], "Half: people, buildings and objects are loaded at half resolution and need less than half of the video memory. Applies from the next map you enter.")
	_head(v, "GAME")
	_choice(v, "survival", "Survival needs", ["OFF", "NORMAL", "HARD"], "Hunger, thirst and fatigue. Off: you never need food, water or sleep. Hard: they build up much faster.")
	_choice(v, "blood", "Blood", ["OFF", "NORMAL", "STRONG"], "What a hit leaves behind: spray, pools and trails. Off: none of it, and no old stains either.")
	_choice(v, "combat", "Combat difficulty", ["EASY", "NORMAL", "HARD"], "Easy: your group takes 30% less damage and deals 15% more. Hard: it takes 30% more and deals 10% less.")
	_check(v, "permadeath_companions", "Companions can die for good", "Off: a companion who falls in a fight gets up again afterwards. On: death is final.")
	_check(v, "hints", "Tutorial hints", "Short one-time explanations when something first matters: walking, the first fight, FOCUS, saving, the world map.")
	_choice(v, "text_speed", "Text speed", ["SLOW", "FAST", "INSTANT"], "How fast spoken lines are typed out in conversations. Changes on this page apply at once and are remembered.")

# ---------------------------------------------------------------- rows
func _head(v: VBoxContainer, text: String) -> void:
	if v.get_child_count() > 0: v.add_child(UI.spacer(0, 8))
	v.add_child(UI.label(text, 22, UI.BRASS, "stencil"))
	v.add_child(HSeparator.new())

func _note(text: String) -> Label:
	var l := UI.label(text, 14, UI.GREEN_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _name_label(text: String) -> Label:
	var l := UI.label(text, 19, UI.GREEN)
	l.custom_minimum_size.x = 300
	return l

func _slider(v: VBoxContainer, key: String, text: String) -> void:
	var h := UI.hbox(14)
	h.add_child(_name_label(text))
	var s := HSlider.new()
	s.min_value = 0.0; s.max_value = 1.0; s.step = 0.05
	s.value = float(G.settings.get(key, 0.7))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(260, 26)
	s.focus_mode = Control.FOCUS_NONE
	var pct := UI.label("", 18, UI.GREEN)
	pct.custom_minimum_size.x = 70
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.text = _pct(s.value)
	s.value_changed.connect(func(x: float):
		pct.text = _pct(x)
		_put(key, x, false))
	s.drag_ended.connect(func(_changed: bool):
		_commit()
		if key == "sfx": Audio.sfx("ui_switch"))
	h.add_child(s)
	h.add_child(pct)
	v.add_child(h)
	_sliders[key] = s

func _pct(x: float) -> String:
	return "off" if x <= 0.001 else "%d%%" % int(round(x * 100.0))

func _check(v: BoxContainer, key: String, text: String, desc: String) -> void:
	var c := CheckBox.new()
	c.text = "  " + text
	c.focus_mode = Control.FOCUS_NONE
	c.add_theme_font_size_override("font_size", 19)
	c.button_pressed = bool(G.settings.get(key, false))
	c.toggled.connect(func(on: bool):
		Audio.sfx("ui_switch")
		_put(key, on))
	v.add_child(c)
	if desc != "": v.add_child(_note(desc))
	_checks[key] = c

func _choice(v: VBoxContainer, key: String, text: String, names: Array, desc: String) -> void:
	var h := UI.hbox(10)
	h.add_child(_name_label(text))
	var list: Array = []
	for i in names.size():
		var b := UI.button(names[i], _pick.bind(key, i), 150)
		b.toggle_mode = true
		b.custom_minimum_size.y = 38
		h.add_child(b)
		list.append(b)
	v.add_child(h)
	if desc != "": v.add_child(_note(desc))
	_choices[key] = list
	_mark(key)

func _pick(key: String, i: int) -> void:
	_put(key, i)
	_mark(key)

func _mark(key: String) -> void:
	var cur := int(G.settings.get(key, 1))
	var list: Array = _choices[key]
	for i in list.size():
		var b: Button = list[i]
		b.set_pressed_no_signal(i == cur)
		b.modulate = Color(1.15, 1.15, 1.0) if i == cur else Color(0.46, 0.46, 0.44)

# ---------------------------------------------------------------- storing
func _put(key: String, value, store := true) -> void:
	G.settings[key] = value
	G.apply_settings()
	_dirty = true
	if store: _commit()

func _commit() -> void:
	G.save_settings(settings_path)
	_dirty = false

func _exit_tree() -> void:
	if _dirty: _commit()
