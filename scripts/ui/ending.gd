extends Control
## Ending screen. Created by main.show_ending(id), which sets `main` and `ending_id` before the node enters the tree.
## Shows the narration slides of data/endings.json[ending_id], then the epilogue slides of "_epilogues" whose
## conditions hold, then the statistics page with a button back to the main menu.
## Slide conditions: optional "ending": [ids] (this ending must be one of them) AND optional "if": G expression.
## Per group the first matching slide is used; a matching slide with empty text hides the group.
## Tests drive it with advance() until `finished` is true, then press `menu_button`.

const FADE := 0.9
const TEXT_COLOR := Color("efe9d2")

var main
var ending_id := ""

var slides: Array = []            # [{kind: "title"|"text"|"stats", head, text}]
var index := -1
var finished := false             # true once the statistics page is up
var menu_button: Button = null

var _fading := false
var _tween: Tween = null
var _corner: Label
var _title_box: VBoxContainer
var _box: PanelContainer
var _head: Label
var _text: Label
var _hint: Label
var _count: Label
var _stats: Control = null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	_build()
	slides = build_slides(ending_id)
	Audio.music("ending")
	Audio.amb("")
	advance()

# ---------------------------------------------------------------- data
func build_slides(id: String) -> Array:
	var out: Array = []
	var def: Dictionary = DB.endings.get(id, {})
	if def.is_empty() or id.begins_with("_"):
		out.append({"kind": "title", "head": "", "text": "An Ending"})
		out.append({"kind": "text", "head": "", "text": "The ending '%s' has not been written in this build." % id})
	else:
		G.run(def.get("do", []))
		out.append({"kind": "title", "head": String(def.get("subtitle", "")), "text": String(def.get("title", id))})
		for s in def.get("slides", []):
			out.append({"kind": "text", "head": "", "text": G.fmt(String(s))})
		for g in DB.endings.get("_epilogues", {}).get("groups", []):
			var s = pick(g, id)
			if s != null and String(s.get("text", "")) != "":
				out.append({"kind": "text", "head": G.fmt(String(g.get("title", ""))), "text": G.fmt(String(s["text"]))})
	out.append({"kind": "stats", "head": "", "text": ""})
	return out

func pick(group: Dictionary, id: String):
	## First slide of the group whose conditions hold, or null.
	for s in group.get("slides", []):
		if s.has("ending") and not (s["ending"] as Array).has(id): continue
		if s.has("if") and not G.eval(s["if"], false): continue
		return s
	return null

func slide_count() -> int:
	return slides.size()

# ---------------------------------------------------------------- flow
func advance() -> void:
	## One click: finish a running fade first, otherwise go to the next slide.
	if finished: return
	if _fading:
		_end_fade()
		return
	if index + 1 >= slides.size(): return
	index += 1
	_show(slides[index])

func skip() -> void:
	## Jump straight to the statistics page.
	if finished: return
	_end_fade()
	index = slides.size() - 1
	_show(slides[index])

func _show(s: Dictionary) -> void:
	var kind: String = s["kind"]
	_title_box.visible = kind == "title"
	_box.visible = kind == "text"
	_corner.visible = kind == "text"
	_hint.visible = kind != "stats"
	_count.visible = kind == "text"
	var target: Control = _box
	if kind == "title":
		(_title_box.get_child(0) as Label).text = String(s["text"]).to_upper()
		(_title_box.get_child(2) as Label).text = String(s["head"])
		target = _title_box
	elif kind == "text":
		_head.text = String(s["head"]).to_upper()
		_head.visible = _head.text != ""
		_text.text = s["text"]
		_count.text = "%d / %d" % [index, slides.size() - 2]
	else:
		finished = true
		_show_stats()
		target = _stats
	target.modulate.a = 0.0
	_fading = true
	if _tween != null and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(target, "modulate:a", 1.0, FADE if kind != "title" else FADE * 2.0)
	_tween.tween_callback(func(): _fading = false)

func _end_fade() -> void:
	if _tween != null and _tween.is_valid(): _tween.kill()
	_fading = false
	for c in [_title_box, _box, _stats]:
		if c != null: c.modulate.a = 1.0

func _input(e: InputEvent) -> void:
	if finished: return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE: skip()
		else: advance()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		advance()
		get_viewport().set_input_as_handled()

func _to_menu() -> void:
	if main != null and main.has_method("show_menu"): main.show_menu()

# ---------------------------------------------------------------- layout
func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = DB.tex("ui/ending_bg.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_corner = UI.label(String(DB.endings.get(ending_id, {}).get("title", "")).to_upper(), 22, UI.BRASS, "stencil")
	_corner.position = Vector2(36, 26)
	_shadow(_corner)
	add_child(_corner)

	# title card, upper middle of the picture
	_title_box = UI.vbox(10)
	_title_box.anchor_left = 0.5; _title_box.anchor_right = 0.5
	_title_box.offset_left = -600; _title_box.offset_right = 600
	_title_box.offset_top = 96
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var big := UI.label("", 84, UI.BRASS, "stencil")
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shadow(big, 4)
	_title_box.add_child(big)
	var rule := ColorRect.new()
	rule.color = Color(UI.BRASS, 0.7)
	rule.custom_minimum_size = Vector2(360, 2)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_title_box.add_child(rule)
	var sub := UI.label("", 30, TEXT_COLOR, "cond")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shadow(sub)
	_title_box.add_child(sub)
	add_child(_title_box)

	# narration box, lower middle
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", UI.flat(Color(0.03, 0.035, 0.03, 0.78), Color(UI.BRASS, 0.45), 1, 30))
	_box.anchor_left = 0.5; _box.anchor_right = 0.5; _box.anchor_top = 1.0; _box.anchor_bottom = 1.0
	_box.offset_left = -580; _box.offset_right = 580
	_box.offset_top = -372; _box.offset_bottom = -78
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN      # an over-long slide grows upward, never off the screen
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.vbox(12)
	_box.add_child(v)
	_head = UI.label("", 24, UI.BRASS, "stencil")
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_head)
	_text = UI.label("", 28, TEXT_COLOR, "cond")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_constant_override("line_spacing", 5)
	v.add_child(_text)
	add_child(_box)

	_hint = UI.label("CLICK OR PRESS ANY KEY TO CONTINUE     ESC: SUMMARY", 17, Color(TEXT_COLOR, 0.75), "cond")
	_hint.anchor_left = 0.5; _hint.anchor_right = 0.5; _hint.anchor_top = 1.0; _hint.anchor_bottom = 1.0
	_hint.offset_left = -580; _hint.offset_right = 300; _hint.offset_top = -62; _hint.offset_bottom = -36
	_shadow(_hint)
	add_child(_hint)
	_count = UI.label("", 17, Color(TEXT_COLOR, 0.75), "cond")
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.anchor_left = 0.5; _count.anchor_right = 0.5; _count.anchor_top = 1.0; _count.anchor_bottom = 1.0
	_count.offset_left = 380; _count.offset_right = 580; _count.offset_top = -62; _count.offset_bottom = -36
	_shadow(_count)
	add_child(_count)

func _shadow(l: Label, d := 2) -> void:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", d)
	l.add_theme_constant_override("shadow_offset_y", d)
	l.add_theme_constant_override("shadow_outline_size", d * 2)

# ---------------------------------------------------------------- statistics
func rank_title(faction: String) -> String:
	var best := ""
	for r in DB.factions.get(faction, {}).get("ranks", []):
		if G.rep(faction) >= int(r[0]): best = String(r[1])
	return best

func karma_title() -> String:
	var k := G.karma()
	if k >= 100: return "Keeper of the Basin"
	if k >= 40: return "Good Neighbour"
	if k > -40: return "Survivor"
	if k > -100: return "Hard Case"
	return "The Reason They Bolt the Gate"

func stat_rows() -> Array:
	var p: Dictionary = G.player
	var st: Dictionary = G.state.get("stats", {})
	var names: Array = []
	for c in G.state.get("companions", []): names.append(String(c.get("name", "?")))
	var muts := 0
	for m in p.get("muts", {}): muts += 1
	return [
		["Name", "%s, level %d" % [p.get("name", "Wanderer"), int(p.get("level", 1))]],
		["Time since 03:17", "%d day%s" % [G.day(), "" if G.day() == 1 else "s"]],
		["Registrar Seals won", "%d of 3" % int(G.num("seals"))],
		["Quests completed", str(int(st.get("quests", 0)))],
		["Enemies killed", str(int(st.get("kills", 0)))],
		["Places found", str(G.state["world"].get("known", {}).size())],
		["Lore entries", "%d of %d" % [G.state.get("lore", {}).size(), DB.lore.size()]],
		["Mutations", str(muts) if muts > 0 else "none"],
		["At your side", ", ".join(names) if names.size() > 0 else "nobody"],
		["Karma", "%d  (%s)" % [G.karma(), karma_title()]],
	]

func _show_stats() -> void:
	if _stats != null: return
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_stats = center
	var fr := UI.frame(24)
	fr.custom_minimum_size = Vector2(980, 0)
	center.add_child(fr)
	var v := UI.vbox(12)
	fr.add_child(v)
	var def: Dictionary = DB.endings.get(ending_id, {})
	var t := UI.title(String(def.get("title", "The End")).to_upper(), 34)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var scr := UI.screen(20)
	v.add_child(scr)
	var cols := UI.hbox(40)
	scr.add_child(cols)
	var left := GridContainer.new()
	left.columns = 2
	left.add_theme_constant_override("h_separation", 22)
	left.add_theme_constant_override("v_separation", 7)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for row in stat_rows():
		left.add_child(UI.label(String(row[0]), 18, UI.GREEN_DIM))
		var val := UI.label(String(row[1]), 18, UI.GREEN)
		val.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		val.custom_minimum_size.x = 250
		left.add_child(val)
	cols.add_child(left)
	var right := GridContainer.new()
	right.columns = 2
	right.add_theme_constant_override("h_separation", 22)
	right.add_theme_constant_override("v_separation", 7)
	for f in DB.factions:
		var fd: Dictionary = DB.factions[f]
		if fd.get("minor", false) or not fd.has("ranks"): continue
		right.add_child(UI.label(String(fd.get("short", fd.get("name", f))), 18, UI.GREEN_DIM))
		var destroyed: bool = G.flag("destroyed_" + f) == true
		right.add_child(UI.label("destroyed" if destroyed else "%s (%d)" % [rank_title(f), G.rep(f)], 18, UI.RED if destroyed else UI.AMBER))
	cols.add_child(right)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	menu_button = UI.button("MAIN MENU", _to_menu, 300)
	menu_button.custom_minimum_size = Vector2(300, 48)
	row.add_child(menu_button)
	v.add_child(row)
