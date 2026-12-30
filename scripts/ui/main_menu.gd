extends Control
## Title screen.

var main
var _saves: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	var bg := TextureRect.new()
	bg.texture = DB.tex("ui/menu_bg.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.28)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var v := UI.vbox(12)
	v.position = Vector2(90, 110)
	add_child(v)
	var logo := TextureRect.new()
	logo.texture = DB.tex("ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	logo.custom_minimum_size = Vector2(620, 152)
	v.add_child(logo)
	v.add_child(UI.label("Central Europe, 2197.  Every clock stopped at 03:17.", 18, UI.BRASS, "cond"))
	v.add_child(UI.spacer(0, 26))
	var has_saves := G.list_saves().size() > 0
	if has_saves:
		v.add_child(_b("CONTINUE", func(): main.load_slot(G.list_saves()[0]["slot"])))
	v.add_child(_b("NEW GAME", func(): main.show_creation()))
	var lb := _b("LOAD GAME", _show_saves)
	lb.disabled = not has_saves
	v.add_child(lb)
	v.add_child(_b("SETTINGS", _show_settings))
	v.add_child(_b("QUIT", func(): get_tree().quit()))
	var ver := UI.label("Version %s  -  early build" % ProjectSettings.get_setting("application/config/version", "0.1"), 14, Color(0.7, 0.66, 0.56), "cond")
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.offset_left = 16; ver.offset_top = -30
	add_child(ver)
	Audio.music("menu")
	Audio.amb("")

func _b(text: String, cb: Callable) -> Button:
	var b := UI.button(text, cb, 300)
	b.custom_minimum_size = Vector2(300, 48)
	b.add_theme_font_size_override("font_size", 24)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b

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
