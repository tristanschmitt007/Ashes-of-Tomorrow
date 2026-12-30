extends Control
## Opening slides between character creation and the first map: why you are in Eisenheim and where you come from.
## main.begin(char_data) creates it and sets `main` and `char_data`; the slides are data/intro.json.
## Click, Space or Enter: show the whole text, then the next slide. Esc or the SKIP key: straight into the game.
## Tests drive it with advance() and skip() and read `index`, `typing` and `done`.

const FADE := 0.9
const CHARS_PER_SEC := 48.0
const TEXT_COLOR := Color("efe9d2")

var main
var char_data := {}

var slides: Array = []
var index := -1
var typing := false
var done := false                 # true once the game is being started
var skip_button: Button

var _pics: Array = []             # two TextureRects that cross-fade
var _cur := 0
var _head: Label
var _text: Label
var _count: Label
var _black: ColorRect
var _tw_text: Tween
var _tw_pic: Tween

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	mouse_filter = Control.MOUSE_FILTER_STOP
	var def: Dictionary = DB.read_json("res://data/intro.json", {})
	slides = def.get("slides", [])
	_build()
	Audio.music(String(def.get("music", "menu")))
	Audio.amb("")
	advance()

func fmt(text: String) -> String:
	var nm := String(char_data.get("name", "You")).strip_edges()
	var bg := String(DB.backgrounds.get(String(char_data.get("background", "")), {}).get("name", "of Eisenheim"))
	return text.replace("{NAME}", nm.to_upper()).replace("{name}", nm).replace("{BACKGROUND}", bg.to_upper()).replace("{background}", bg)

# ---------------------------------------------------------------- flow
func advance() -> void:
	## One click: finish the typing first, otherwise the next slide; after the last one the game starts.
	if done: return
	if typing:
		_end_typing()
		return
	if index + 1 >= slides.size():
		_finish()
		return
	index += 1
	_show(slides[index])

func skip() -> void:
	if done: return
	_end_typing()
	_finish()

func _show(s: Dictionary) -> void:
	var tex := DB.tex(String(s.get("image", "")))
	var nxt: TextureRect = _pics[1 - _cur]
	var old: TextureRect = _pics[_cur]
	_cur = 1 - _cur
	nxt.texture = tex
	nxt.pivot_offset = size * 0.5
	nxt.scale = Vector2.ONE
	move_child(nxt, maxi(nxt.get_index(), old.get_index()))      # the new picture fades in above the old one
	nxt.modulate.a = 0.0
	if _tw_pic != null: _tw_pic.kill()
	_tw_pic = create_tween()
	_tw_pic.tween_property(nxt, "modulate:a", 1.0 if tex != null else 0.0, FADE)
	_tw_pic.parallel().tween_property(nxt, "scale", Vector2.ONE * 1.07, 26.0)      # a slow push in while the text is read
	_tw_pic.parallel().tween_property(old, "modulate:a", 0.0, FADE).set_delay(FADE * 0.5)
	_head.text = fmt(String(s.get("head", "")))
	_text.text = fmt(String(s.get("text", "")))
	_count.text = "%d / %d" % [index + 1, slides.size()]
	_text.visible_ratio = 0.0
	typing = true
	if _tw_text != null: _tw_text.kill()
	_tw_text = create_tween()
	_tw_text.tween_interval(FADE * 0.6)
	_tw_text.tween_property(_text, "visible_ratio", 1.0, maxf(0.4, _text.text.length() / CHARS_PER_SEC))
	_tw_text.tween_callback(func(): typing = false)

func _end_typing() -> void:
	if _tw_text != null: _tw_text.kill()
	_text.visible_ratio = 1.0
	typing = false

func _finish() -> void:
	done = true
	skip_button.disabled = true
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", 1.0, 0.6)
	tw.tween_callback(func():
		if main != null: main.start_game(char_data))

# ---------------------------------------------------------------- input
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo: return
	match ev.keycode:
		KEY_ESCAPE: skip()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER: advance()
		_: return
	get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- layout
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	for i in 2:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.modulate.a = 0.0
		add_child(t)
		_pics.append(t)
	# the lower third darkens so the text reads on any picture
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, 0.92))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); gt.width = 8; gt.height = 128
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_left = 0.0; shade.anchor_right = 1.0; shade.anchor_top = 1.0; shade.anchor_bottom = 1.0
	shade.offset_top = -430; shade.offset_bottom = 0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var box := UI.vbox(10)
	box.anchor_left = 0.5; box.anchor_right = 0.5; box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -560; box.offset_right = 560; box.offset_top = -250; box.offset_bottom = -70
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_head = UI.label("", 40, UI.BRASS, "stencil")
	_head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); _head.add_theme_constant_override("outline_size", 8)
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_head)
	_text = UI.label("", 27, TEXT_COLOR, "cond")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_constant_override("line_spacing", 4)
	_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _text.add_theme_constant_override("outline_size", 5)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_text)
	var hint := UI.label("CLICK OR SPACE: CONTINUE", 16, UI.GREEN_DIM, "condb")
	hint.anchor_left = 0.5; hint.anchor_right = 0.5; hint.anchor_top = 1.0; hint.anchor_bottom = 1.0
	hint.offset_left = -560; hint.offset_right = 0; hint.offset_top = -44; hint.offset_bottom = -20
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	_count = UI.label("", 16, UI.GREEN_DIM, "condb")
	_count.anchor_left = 0.5; _count.anchor_right = 0.5; _count.anchor_top = 1.0; _count.anchor_bottom = 1.0
	_count.offset_left = 360; _count.offset_right = 560; _count.offset_top = -44; _count.offset_bottom = -20
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	skip_button = UI.button("SKIP INTRO", skip, 130, "Esc")
	skip_button.add_theme_font_size_override("font_size", 16)
	skip_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip_button.offset_left = -150; skip_button.offset_right = -18; skip_button.offset_top = 16; skip_button.offset_bottom = 50
	add_child(skip_button)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 0.0
	add_child(_black)
