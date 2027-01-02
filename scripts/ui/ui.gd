extends Node
## Theme and small widget helpers. Retro-industrial frames with green phosphor screens.

const GREEN := Color("56ff8a")
const GREEN_DIM := Color("2fa860")
const GREEN_DARK := Color("123f25")
const AMBER := Color("ffb648")
const RED := Color("ff5a48")
const BRASS := Color("d9c9a3")
const INK := Color("16130f")
const KIND_COLOR := {"info": Color("56ff8a"), "good": Color("b6ff6a"), "bad": Color("ff6a55"), "loot": Color("8fe0ff"), "quest": Color("ffd24a"), "xp": Color("c9a6ff"),
	"combat": Color("ffb648"), "mut": Color("7dffb0"), "talk": Color("e8e2c8"), "dim": Color("2fa860")}

var f_mono: FontFile
var f_cond: FontFile
var f_condb: FontFile
var f_stencil: FontFile
var f_crt: FontFile
var theme: Theme

func _ready() -> void:
	f_mono = load("res://assets/fonts/ShareTechMono-Regular.ttf")
	f_cond = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
	f_condb = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	f_stencil = load("res://assets/fonts/SairaStencilOne-Regular.ttf")
	f_crt = load("res://assets/fonts/VT323-Regular.ttf")
	# the star of the rare weapons is in none of these fonts
	var star: FontFile = load("res://assets/fonts/AshesStar.ttf")
	if star != null:
		for f in [f_mono, f_cond, f_condb, f_stencil, f_crt]: f.fallbacks = [star]
	theme = _build()

func sb(name: String, margin: int, content := -1, modulate := Color.WHITE) -> StyleBox:
	var t := DB.tex("ui/%s.png" % name)
	if t == null:
		var f := StyleBoxFlat.new(); f.bg_color = Color(0.08, 0.08, 0.07, 0.95); f.border_color = GREEN_DIM; f.set_border_width_all(1)
		f.set_content_margin_all(content if content >= 0 else 8)
		return f
	var s := StyleBoxTexture.new()
	s.texture = t
	s.set_texture_margin_all(margin)
	s.set_content_margin_all(content if content >= 0 else margin)
	s.modulate_color = modulate
	return s

func flat(bg: Color, border := Color(0, 0, 0, 0), bw := 0, content := 6, radius := 0) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg; f.border_color = border; f.set_border_width_all(bw); f.set_content_margin_all(content); f.set_corner_radius_all(radius)
	return f

func _build() -> Theme:
	var t := Theme.new()
	t.default_font = f_mono
	t.default_font_size = 17
	# buttons
	t.set_stylebox("normal", "Button", sb("button_normal", 12, 8))
	t.set_stylebox("hover", "Button", sb("button_hover", 12, 8))
	t.set_stylebox("pressed", "Button", sb("button_pressed", 12, 8))
	t.set_stylebox("disabled", "Button", sb("button_disabled", 12, 8))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_font("font", "Button", f_condb)
	t.set_font_size("font_size", "Button", 20)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_hover_color", "Button", Color("3a1a08"))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.36))
	# panels
	t.set_stylebox("panel", "PanelContainer", sb("panel", 32, 26))
	t.set_stylebox("panel", "Panel", sb("panel", 32, 26))
	t.set_stylebox("panel", "TooltipPanel", flat(Color(0.02, 0.06, 0.03, 0.97), GREEN_DIM, 1, 10))
	t.set_color("font_color", "TooltipLabel", GREEN)
	t.set_font_size("font_size", "TooltipLabel", 16)
	t.set_color("font_color", "Label", GREEN)
	t.set_color("default_color", "RichTextLabel", GREEN)
	t.set_font("normal_font", "RichTextLabel", f_mono)
	t.set_font("bold_font", "RichTextLabel", f_mono)
	t.set_font("italics_font", "RichTextLabel", f_mono)
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	t.set_font_size("bold_font_size", "RichTextLabel", 17)
	t.set_constant("line_separation", "RichTextLabel", 3)
	# line edit
	t.set_stylebox("normal", "LineEdit", flat(Color(0.01, 0.05, 0.025), GREEN_DIM, 1, 8))
	t.set_stylebox("focus", "LineEdit", flat(Color(0.02, 0.08, 0.04), GREEN, 1, 8))
	t.set_color("font_color", "LineEdit", GREEN)
	t.set_color("caret_color", "LineEdit", GREEN)
	t.set_color("font_placeholder_color", "LineEdit", GREEN_DARK)
	# scrollbars
	for sbn in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sbn, flat(Color(0, 0.04, 0.02, 0.6), Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("grabber", sbn, flat(GREEN_DIM, Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("grabber_highlight", sbn, flat(GREEN, Color(0, 0, 0, 0), 0, 4))
		t.set_stylebox("grabber_pressed", sbn, flat(GREEN, Color(0, 0, 0, 0), 0, 4))
	# progress
	t.set_stylebox("background", "ProgressBar", flat(Color(0.01, 0.04, 0.02), GREEN_DARK, 1, 0))
	t.set_stylebox("fill", "ProgressBar", flat(GREEN_DIM, Color(0, 0, 0, 0), 0, 0))
	t.set_color("font_color", "ProgressBar", Color.WHITE)
	t.set_font_size("font_size", "ProgressBar", 14)
	# sliders, checkboxes, option buttons
	t.set_stylebox("slider", "HSlider", flat(Color(0.01, 0.05, 0.02), GREEN_DARK, 1, 3))
	t.set_stylebox("grabber_area", "HSlider", flat(GREEN_DIM, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(GREEN, Color(0, 0, 0, 0), 0, 3))
	var gr := DB.tex("ui/slider_grabber.png")
	if gr:
		t.set_icon("grabber", "HSlider", gr); t.set_icon("grabber_highlight", "HSlider", gr)
	var con := DB.tex("ui/checkbox_on.png"); var coff := DB.tex("ui/checkbox_off.png")
	if con and coff:
		t.set_icon("checked", "CheckBox", con); t.set_icon("unchecked", "CheckBox", coff)
	t.set_color("font_color", "CheckBox", GREEN); t.set_color("font_hover_color", "CheckBox", Color.WHITE); t.set_color("font_pressed_color", "CheckBox", GREEN)
	t.set_stylebox("normal", "CheckBox", StyleBoxEmpty.new()); t.set_stylebox("hover", "CheckBox", StyleBoxEmpty.new()); t.set_stylebox("pressed", "CheckBox", StyleBoxEmpty.new()); t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PopupMenu", flat(Color(0.02, 0.06, 0.03, 0.98), GREEN_DIM, 1, 6))
	t.set_stylebox("hover", "PopupMenu", flat(GREEN_DARK))
	t.set_color("font_color", "PopupMenu", GREEN); t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	# item list / tree
	t.set_stylebox("panel", "ItemList", flat(Color(0, 0.03, 0.015, 0.5), GREEN_DARK, 1, 4))
	t.set_stylebox("selected", "ItemList", flat(GREEN_DARK)); t.set_stylebox("selected_focus", "ItemList", flat(GREEN_DARK)); t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", GREEN_DIM); t.set_color("font_selected_color", "ItemList", GREEN); t.set_color("font_hovered_color", "ItemList", GREEN)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_constant("separation", "VBoxContainer", 6); t.set_constant("separation", "HBoxContainer", 8)
	t.set_stylebox("separator", "HSeparator", flat(GREEN_DARK, Color(0, 0, 0, 0), 0, 1))
	return t

# ---------------------------------------------------------------- widgets
func label(text: String, size := 17, color := GREEN, font := "mono") -> Label:
	var l := Label.new()
	l.text = plain(text)
	l.add_theme_font_override("font", font_of(font))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func font_of(n: String) -> Font:
	match n:
		"cond": return f_cond
		"condb": return f_condb
		"stencil": return f_stencil
		"crt": return f_crt
	return f_mono

func button(text: String, cb = null, min_w := 0, tip := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0: b.custom_minimum_size.x = min_w
	b.tooltip_text = tip
	b.mouse_entered.connect(func(): if not b.disabled: Audio.sfx("ui_hover", 0.0, -8.0))
	b.pressed.connect(func(): Audio.sfx("ui_click"))
	if cb != null: b.pressed.connect(cb)
	return b

func screen_button(text: String, cb = null, size := 18) -> Button:
	## Text-only button for use on a CRT screen (dialogue options, list rows).
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", f_mono)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 5))
	b.add_theme_stylebox_override("hover", flat(Color(0.08, 0.3, 0.15, 0.7), GREEN_DIM, 1, 5))
	b.add_theme_stylebox_override("pressed", flat(Color(0.12, 0.45, 0.22, 0.8), GREEN, 1, 5))
	b.add_theme_stylebox_override("disabled", flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 5))
	b.add_theme_color_override("font_color", GREEN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", GREEN_DARK.lightened(0.15))
	b.mouse_entered.connect(func(): if not b.disabled: Audio.sfx("ui_hover", 0.0, -8.0))
	b.pressed.connect(func(): Audio.sfx("ui_click"))
	if cb != null: b.pressed.connect(cb)
	return b

func frame(content_margin := 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb("panel", 32, content_margin))
	return p

func screen(content_margin := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb("screen", 20, content_margin))
	return p

func inset(content_margin := 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb("panel_inset", 16, content_margin))
	return p

func vbox(sep := 6) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", sep); return v

func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", sep); return h

var _star: RegEx
func _stars() -> RegEx:
	if _star == null:
		_star = RegEx.new()
		_star.compile("\\*(\\S|\\S[^*\\n]*?\\S)\\*")
	return _star

func stress(text: String, c := Color("d8ffe2")) -> String:
	## Writers put a *stressed* word between stars: in rich text it stands out, the stars are not shown.
	return text if text.find("*") < 0 else _stars().sub(text, "[color=%s]$1[/color]" % hexc(c), true)

func plain(text: String) -> String:
	## The same for labels and buttons: only the stars go.
	return text if text.find("*") < 0 else _stars().sub(text, "$1", true)

func rich(text := "", size := 17, fit := true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = fit
	r.scroll_active = not fit
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.text = stress(text)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

func scroll(child: Control, min_size := Vector2.ZERO) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size = min_size
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

func spacer(w := 0, h := 0, expand := false) -> Control:
	var c := Control.new(); c.custom_minimum_size = Vector2(w, h)
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func bar(color: Color, min_size := Vector2(160, 16)) -> ProgressBar:
	var p := ProgressBar.new()
	p.custom_minimum_size = min_size
	p.show_percentage = false
	p.add_theme_stylebox_override("fill", flat(color, Color(0, 0, 0, 0), 0, 0))
	return p

func icon_rect(tex: Texture2D, size := 64) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func title(text: String, size := 30) -> Label:
	return label(text, size, BRASS, "stencil")

func hexc(c: Color) -> String:
	return "#" + c.to_html(false)

func col(text: String, c: Color) -> String:
	return "[color=%s]%s[/color]" % [hexc(c), text]

## What the slimmer window chrome saves against the sizes the windows were laid out for (frame, header, screen bezel).
const WINDOW_TRIM := Vector2(28, 40)

func make_window(title_text: String, size: Vector2, on_close = null) -> Dictionary:
	## Full-screen dimmer + centred framed window. Returns {root, body, header}.
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = theme
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var fr := frame(14)
	fr.custom_minimum_size = size - WINDOW_TRIM
	center.add_child(fr)
	var v := vbox(6)
	fr.add_child(v)
	var head := hbox(10)
	var edge := StyleBoxEmpty.new()
	edge.content_margin_left = 10                          # (the title does not stick to the frame)
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", edge)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(head)
	var ttl := title(title_text, 22)
	ttl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(ttl)      # the title stays the first child of the header: windows look it up there
	head.add_child(spacer(0, 0, true))
	var closer := func():
		if on_close != null: on_close.call()
		else: root.queue_free()
	var x := button("CLOSE", closer, 84)
	x.add_theme_font_size_override("font_size", 16)
	for sn in ["normal", "hover", "pressed", "disabled"]: x.add_theme_stylebox_override(sn, sb("button_" + sn, 12, 3))
	x.custom_minimum_size = Vector2(84, 30)
	head.add_child(x)
	v.add_child(strip)
	var body := screen(12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	return {"root": root, "body": body, "header": head, "vbox": v, "frame": fr}

func item_tooltip(inst: Dictionary) -> String:
	var d: Dictionary = DB.item(inst["id"])
	var lines: Array = [DB.item_name(inst)]
	var rar := Rules.item_rarity(inst)
	lines.append("%s %s" % [rar.capitalize(), "Backpack" if d.has("pack") else String(d.get("type", "item")).capitalize()])
	if d.has("weapon"):
		var w := Rules.weapon_of(inst)
		lines.append("Damage %d-%d %s   AP %d   Range %d" % [w["dmg"][0], w["dmg"][1], w["dtype"], w["ap"], w["range"]])
		lines.append("Skill: %s%s" % [DB.skills.get(w["skill"], {}).get("name", w["skill"]), ("   Ammo: %s (%d)" % [DB.item(w["ammo"]).get("name", w["ammo"]), w["mag"]]) if String(w["ammo"]) != "" else ""])
		lines.append_array(Rules.weapon_notes(w))      # weapons agent: burst, piercing, blast, statuses, bonus versus ...
		if d.has("special"):
			var sp: Dictionary = DB.specials.get(d["special"], {})
			lines.append("\u2605 %s: %s" % [sp.get("name", ""), sp.get("desc", "")])
		if d.has("base"): lines.append("Rare variant of: %s" % DB.item(String(d["base"])).get("name", ""))
	if d.has("armor"):
		lines.append(_mods_line(d["armor"].get("mods", {})))
		lines.append_array(Rules.armor_notes(d))       # weapons agent: armour flags (night vision, eye protection)
	if d.has("pack"): lines.append(_mods_line(d["pack"].get("mods", {})))
	for af in inst.get("affixes", []):
		lines.append("* %s: %s" % [DB.affixes.get(af, {}).get("name", af), DB.affixes.get(af, {}).get("desc", "")])
	if inst.has("cond"): lines.append("Condition %d%%" % int(inst["cond"]))
	if d.has("desc"): lines.append(d["desc"])
	lines.append("Weight %.1f   Value %d" % [Rules.item_weight(inst), Rules.item_value(inst)])
	return "\n".join(lines)

func _mods_line(mods: Dictionary) -> String:
	var parts: Array = []
	for k in mods: parts.append("%s %s%s%s" % [mod_name(k), "+" if float(mods[k]) >= 0 else "", str(snappedf(float(mods[k]), 0.1)).trim_suffix(".0"), " kg" if k == "carry" else ""])
	return ", ".join(parts)

func mod_name(k: String) -> String:
	var names := {"ac": "Armor Class", "dr_normal": "Physical DR%", "dr_fire": "Fire DR%", "dr_energy": "Energy DR%", "dr_electric": "Electric DR%", "dr_poison": "Poison DR%", "dr_explosive": "Blast DR%",
		"dt_normal": "Physical DT", "dt_all": "DT", "dr_all": "All DR%", "rad_resist": "Rad Resist", "ap": "Action Points", "ap_move": "Move AP cost", "max_hp_pct": "Max HP %", "carry_pct": "Carry %", "sequence": "Initiative",
		"crit": "Crit %", "to_hit": "Accuracy", "sight": "Sight", "dmg_pct": "Damage %", "regen": "Regeneration", "stability": "Stability", "max_hp": "Max HP", "carry": "Carry", "skill_all": "All skills"}
	if names.has(k): return names[k]
	if k.begins_with("skill_"): return DB.skills.get(k.substr(6), {}).get("name", k.substr(6).capitalize())
	if k.begins_with("attr_"): return k.substr(5)
	if k.begins_with("taken_pct_"): return k.substr(10).capitalize() + " damage taken %"
	return k.replace("_", " ").capitalize()
