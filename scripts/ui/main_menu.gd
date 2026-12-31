extends Control
## Title screen: Eisenheim at night. The menu runs on the screen of the field terminal in the picture.
## The picture (tools/art_menu_scene.py, tools/art_menu_comp.py) and everything placed on it live on `_stage`, a
## 1600x900 sheet that is scaled to cover the window, so the menu always sits exactly on the painted screen.
## The fire is a layer of its own and is added with a flicker. Mouse, or arrow keys (W, S) and Enter.

const STAGE := Vector2(1600, 900)
const SCREEN := Rect2(112, 322, 480, 390)       # SCR in tools/art_menu_scene.py
const FIRE := Vector2(1056, 792)                # foot of the flames
const EYES := [Vector2(812, 522), Vector2(820, 521)]
const PHOS := Color("7dff9c")
const PHOS_DIM := Color("4fb870")
const PHOS_OFF := Color("245c38")
const PHOS_INK := Color("04140a")

var main
var _saves: Control = null
var _stage: Control
var _fire: TextureRect
var _flame: ColorRect
var _eyes: Control
var _rows: Array = []                           # [{b, text, tag, note}]
var _sel := -1
var _count := 0                                  # saves when the menu was built
var _note: Label
var _type: Tween
var _t := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	clip_contents = true
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	_stage = Control.new()
	_stage.size = STAGE
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_picture()
	_terminal()
	var ver := UI.label("Version %s, early build" % ProjectSettings.get_setting("application/config/version", "0.1"), 15, Color(0.62, 0.66, 0.60, 0.75), "cond")
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN; ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ver.offset_right = -18; ver.offset_bottom = -10
	add_child(ver)
	resized.connect(_fit)
	_fit()
	Audio.music("menu")
	Audio.amb("")
	modulate = Color.BLACK
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.7)

func _fit() -> void:
	if size.x < 1 or size.y < 1: return
	# cover the window; on very wide screens never cut so much that the title or the terminal is lost (black sides instead)
	var s := minf(maxf(size.x / STAGE.x, size.y / STAGE.y), size.y / 690.0)
	s = maxf(s, size.y / STAGE.y)
	_stage.scale = Vector2(s, s)
	var over := STAGE * s - size                 # what is cut off (negative: free space)
	_stage.position = Vector2(-over.x * 0.5 if over.x < 0 else -minf(over.x * 0.35, 60 * s), -minf(over.y * 0.5, 26 * s))

# ---------------------------------------------------------------- the picture
func _layer(tex: String) -> TextureRect:
	var r := TextureRect.new()
	r.texture = DB.tex(tex)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = STAGE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(r)
	return r

func _shade(shader: String, r: Rect2) -> ColorRect:
	var c := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	c.material = m
	c.position = r.position; c.size = r.size
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

func _dot(d: int, c: Color) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([c, Color(c, c.a * 0.55), Color(c, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g; t.width = d; t.height = d
	t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	return t

func _picture() -> void:
	_layer("ui/menu_base.webp")
	_eyes = Control.new()                        # the hound watches from the dark; now and then it blinks
	_eyes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in EYES:
		var e := TextureRect.new()
		e.texture = _dot(9, Color(0.50, 1.0, 0.35))
		e.position = p - Vector2(4.5, 4.5)
		e.material = _add_mat()
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_eyes.add_child(e)
	_stage.add_child(_eyes)
	_stage.add_child(_shade("menu_mist", Rect2(680, 400, 920, 210)))
	_fire = _layer("ui/menu_fire.webp")
	_fire.material = _add_mat()
	_flame = _shade("menu_flame", Rect2(FIRE.x - 90, FIRE.y - 222, 180, 235))
	_stage.add_child(_flame)
	# sparks from the fire
	var sp := CPUParticles2D.new()
	sp.position = FIRE - Vector2(0, 60)
	sp.amount = 26; sp.lifetime = 3.6; sp.preprocess = 4.0; sp.randomness = 0.6
	sp.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE; sp.emission_sphere_radius = 24
	sp.direction = Vector2(0.12, -1); sp.spread = 16; sp.gravity = Vector2(6, -14)
	sp.initial_velocity_min = 30; sp.initial_velocity_max = 95
	sp.tangential_accel_min = -14; sp.tangential_accel_max = 14
	sp.texture = _dot(8, Color.WHITE); sp.scale_amount_min = 0.25; sp.scale_amount_max = 0.7
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.75, 0.35), Color(1.0, 0.36, 0.08, 0.9), Color(0.6, 0.1, 0.02, 0.0)])
	sp.color_ramp = g
	sp.material = _add_mat()
	_stage.add_child(sp)
	# ash comes down over the town
	var ash := CPUParticles2D.new()
	ash.position = Vector2(860, -20)
	ash.amount = 90; ash.lifetime = 24.0; ash.preprocess = 24.0; ash.randomness = 0.3
	ash.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE; ash.emission_rect_extents = Vector2(900, 10)
	ash.direction = Vector2(-0.25, 1); ash.spread = 14; ash.gravity = Vector2.ZERO
	ash.initial_velocity_min = 22; ash.initial_velocity_max = 58
	ash.tangential_accel_min = -1.2; ash.tangential_accel_max = 1.2
	ash.texture = _dot(8, Color.WHITE); ash.scale_amount_min = 0.25; ash.scale_amount_max = 0.8
	ash.color = Color(0.66, 0.72, 0.68, 0.42)
	_stage.add_child(ash)
	_stage.move_child(ash, _fire.get_index())
	var logo := TextureRect.new()
	logo.texture = DB.tex("ui/menu_logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.position = Vector2(62, 44); logo.size = Vector2(740, 190)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(logo)

func _process(delta: float) -> void:
	_t += delta
	var k := 0.90 + 0.06 * sin(_t * 7.3) + 0.05 * sin(_t * 12.7 + 1.3) + 0.05 * sin(_t * 3.1 + 0.4)
	_fire.modulate = Color(k, k, k)
	_eyes.visible = fmod(_t, 6.7) > 0.16 and absf(fmod(_t, 17.0) - 9.0) > 0.09

# ---------------------------------------------------------------- the terminal
func _terminal() -> void:
	var scr := Control.new()
	scr.position = SCREEN.position; scr.size = SCREEN.size
	scr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(scr)
	var back := TextureRect.new()
	back.texture = _dot(256, Color(0.10, 0.42, 0.20, 0.50))
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.size = SCREEN.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(back)
	var v := UI.vbox(3)
	v.position = Vector2(30, 22); v.size = SCREEN.size - Vector2(60, 44)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(v)
	var head := UI.hbox(0)
	head.add_child(_text("EISENHEIM, CENTRAL EUROPE", 23, PHOS_DIM))
	head.add_child(UI.spacer(0, 0, true))
	head.add_child(_text("2197  03:17", 23, PHOS_DIM))
	v.add_child(head)
	v.add_child(_rule())
	v.add_child(UI.spacer(0, 4))
	var saves := G.list_saves()
	_count = saves.size()
	if saves.size() > 0:
		var m: Dictionary = saves[0]["meta"]
		_row(v, "CONTINUE", str(m.get("time", "")), "%s, level %d, %s" % [str(m.get("name", "?")), int(m.get("level", 1)), str(m.get("map", "?"))], func(): main.load_slot(G.list_saves()[0]["slot"]))
	_row(v, "NEW GAME", "", "Every clock stopped at 03:17. Find out why.", func(): main.show_creation())
	var lb := _row(v, "LOAD GAME", "" if saves.size() > 0 else "NO SAVES", "%d saved %s on file." % [saves.size(), "game" if saves.size() == 1 else "games"], _show_saves)
	lb.disabled = saves.is_empty()
	_row(v, "SETTINGS", "", "Sound, picture, difficulty.", _show_settings)
	_row(v, "QUIT", "", "Leave the fire. It will still be here.", func(): get_tree().quit())
	v.add_child(UI.spacer(0, 0, true))
	v.add_child(_rule())
	_note = _text("", 22, PHOS_DIM)
	_note.clip_text = true
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_note)
	var crt := _shade("menu_crt", Rect2(Vector2.ZERO, SCREEN.size))
	(crt.material as ShaderMaterial).set_shader_parameter("size", crt.size)
	scr.add_child(crt)
	_select(0)

func _text(t: String, sz: int, c: Color) -> Label:
	var l := UI.label(t, sz, c, "crt")
	l.add_theme_color_override("font_shadow_color", Color(0.2, 1.0, 0.45, 0.13))      # soft bleed of the phosphor
	l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_constant_override("shadow_outline_size", 9)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = PHOS_OFF
	r.custom_minimum_size = Vector2(0, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _row(v: Control, text: String, tag: String, note: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 45)
	b.add_theme_font_override("font", UI.f_crt)
	b.add_theme_font_size_override("font_size", 38)
	var t := _text(tag, 24, PHOS_OFF if tag == "NO SAVES" else PHOS_DIM)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_right = -12
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(t)
	var i := _rows.size()
	_rows.append({"b": b, "tag": t, "note": note})
	b.mouse_entered.connect(func():
		if b.disabled: return
		if _sel != i: Audio.sfx("ui_hover", 0.0, -8.0)
		_select(i))
	b.pressed.connect(func(): Audio.sfx("ui_click"))
	b.pressed.connect(cb)
	v.add_child(b)
	_style(i, false)
	return b

func _style(i: int, on: bool) -> void:
	var b: Button = _rows[i]["b"]
	var clear := UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0)
	var bar := UI.flat(PHOS, Color(0, 0, 0, 0), 0, 0)
	clear.content_margin_left = 12; bar.content_margin_left = 12
	bar.shadow_color = Color(0.2, 1.0, 0.45, 0.16); bar.shadow_size = 10
	for s in ["normal", "hover"]: b.add_theme_stylebox_override(s, bar if on else clear)
	var press := bar.duplicate(); press.bg_color = Color("d8ffe0")
	b.add_theme_stylebox_override("pressed", press)
	b.add_theme_stylebox_override("disabled", clear)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]: b.add_theme_color_override(c, PHOS_INK if on or c != "font_color" else PHOS)
	b.add_theme_color_override("font_disabled_color", PHOS_OFF)
	if not b.disabled: _rows[i]["tag"].add_theme_color_override("font_color", PHOS_INK if on else PHOS_DIM)

func _select(i: int) -> void:
	if i == _sel: return
	if _sel >= 0: _style(_sel, false)
	_sel = i
	_style(i, true)
	_note.text = _rows[i]["note"]
	if _type != null: _type.kill()
	_note.visible_ratio = 0.0
	_type = create_tween()
	_type.tween_property(_note, "visible_ratio", 1.0, 0.012 * _note.text.length())

func _unhandled_key_input(e: InputEvent) -> void:
	if _saves != null or not e.is_pressed(): return
	var k: int = e.physical_keycode
	var step := 0
	if k == KEY_DOWN or k == KEY_S: step = 1
	elif k == KEY_UP or k == KEY_W: step = -1
	elif (k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_SPACE) and not e.is_echo():
		get_viewport().set_input_as_handled()
		_rows[_sel]["b"].pressed.emit()
		return
	if step == 0: return
	get_viewport().set_input_as_handled()
	var i := _sel
	for _n in _rows.size():
		i = posmod(i + step, _rows.size())
		if not _rows[i]["b"].disabled: break
	Audio.sfx("ui_hover", 0.0, -8.0)
	_select(i)

# ---------------------------------------------------------------- save list and settings
func _show_saves() -> void:
	_open_sub("saveload", "load")

func _show_settings() -> void:
	_open_sub("settings", null)

func _open_sub(name: String, arg) -> void:
	if _saves != null: _saves.queue_free()
	var path := "res://scripts/ui/windows/%s.gd" % name
	if not ResourceLoader.exists(path): return
	_saves = Control.new()
	_saves.set_script(load(path))
	_saves.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_saves.theme = UI.theme
	add_child(_saves)
	_saves.call("open", self, arg)

# window host interface used by saveload/settings
func close_window() -> void:
	if _saves != null:
		_saves.queue_free()
		_saves = null
		if G.list_saves().size() != _count: main.show_menu.call_deferred()      # saves were deleted: CONTINUE may be gone
