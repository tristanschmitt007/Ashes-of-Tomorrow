class_name Hud
extends Control
## Bottom console (health, log, weapon, action points, buttons, gauges) and floating info.

var gs: GameScreen
var map: MapView
var _bar: Control
var _log: RichTextLabel
var _hp: Label
var _hp_bar: ProgressBar
var _xp_bar: ProgressBar
var _name: Label
var _portrait: TextureRect
var _lamps: Array = []
var _w_icon: TextureRect
var _w_name: Label
var _w_info: Label
var _w_ammo: Label
var _status: HBoxContainer
var _muts: HBoxContainer
var _tip: Label
var _tip_panel: PanelContainer
var _clock: Label
var _needle_hp: TextureRect
var _needle_rad: TextureRect
var _btn := {}
var _banner: Label
var _banner_sub: Label
var _level_btn: Button
var _lines := 0
var _aim: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	_bar = Control.new()
	_bar.anchor_left = 0.5; _bar.anchor_right = 0.5; _bar.anchor_top = 1.0; _bar.anchor_bottom = 1.0
	_bar.offset_left = -800; _bar.offset_right = 800; _bar.offset_top = -150; _bar.offset_bottom = 0
	add_child(_bar)
	var bg := TextureRect.new()
	bg.texture = DB.tex("ui/hud_bar.png")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.add_child(bg)
	# --- health well 16,14,250,122
	_portrait = UI.icon_rect(null, 100)
	_portrait.position = Vector2(24, 24); _portrait.size = Vector2(100, 100)
	_bar.add_child(_portrait)
	_name = UI.label("", 18, UI.GREEN, "condb"); _name.position = Vector2(132, 20); _name.size = Vector2(130, 22); _name.clip_text = true
	_bar.add_child(_name)
	_hp = UI.label("", 15); _hp.position = Vector2(132, 44)
	_bar.add_child(_hp)
	_hp_bar = UI.bar(Color("c23a2a"), Vector2(124, 12)); _hp_bar.position = Vector2(132, 66); _hp_bar.size = Vector2(124, 12)
	_bar.add_child(_hp_bar)
	_xp_bar = UI.bar(Color("8a6ad0"), Vector2(124, 6)); _xp_bar.position = Vector2(132, 82); _xp_bar.size = Vector2(124, 6)
	_xp_bar.tooltip_text = "Experience"
	_bar.add_child(_xp_bar)
	_status = UI.hbox(2); _status.position = Vector2(132, 96); _status.size = Vector2(124, 28)
	_bar.add_child(_status)
	# --- log well 282,14,420,122
	_log = UI.rich("", 15, false)
	_log.position = Vector2(292, 22); _log.size = Vector2(400, 106)
	_log.scroll_following = true
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.add_child(_log)
	# --- weapon well 718,14,300,122
	var wb := Button.new()
	wb.flat = true; wb.focus_mode = Control.FOCUS_NONE
	wb.position = Vector2(722, 18); wb.size = Vector2(292, 114)
	wb.tooltip_text = "Click: switch weapon (X)   R: reload"
	wb.pressed.connect(func():
		G.swap_weapons(G.player)
		if map and map.player: map.player.rebuild())
	_bar.add_child(wb)
	_w_icon = UI.icon_rect(null, 80); _w_icon.position = Vector2(730, 32); _w_icon.size = Vector2(80, 80)
	_bar.add_child(_w_icon)
	_w_name = UI.label("", 18, UI.GREEN, "condb"); _w_name.position = Vector2(818, 24); _w_name.size = Vector2(194, 44); _w_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bar.add_child(_w_name)
	_w_info = UI.label("", 14, UI.GREEN_DIM); _w_info.position = Vector2(818, 72)
	_bar.add_child(_w_info)
	_w_ammo = UI.label("", 16, UI.AMBER); _w_ammo.position = Vector2(818, 98)
	_bar.add_child(_w_ammo)
	# --- AP lamps 1034,14,280,34
	for i in 12:
		var t := TextureRect.new()
		t.texture = DB.tex("ui/ap_lamp_off.png")
		t.position = Vector2(1042 + i * 22.5, 20)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(t)
		_lamps.append(t)
	# --- buttons 1034,56,280,80
	var defs := [["INV", "inventory", "Inventory (I)"], ["CHAR", "character", "Character (C)"], ["MUT", "mutations", "Mutations (M)"], ["LOG", "journal", "Journal (J)"], ["MAP", "automap", "Map (Tab)"],
		["SNEAK", "_sneak", "Sneak (S)"], ["AIM", "_aim", "FOCUS targeting: pick body parts (V)"], ["TURN", "_end", "End turn (Space)"], ["FLEE", "_flee", "Leave combat"], ["MENU", "pause", "Menu (Esc)"]]
	for i in defs.size():
		var d: Array = defs[i]
		var b := UI.button(d[0], _press.bind(d[1]), 0, d[2])
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_stylebox_override("normal", UI.sb("button_normal", 12, 2))
		b.add_theme_stylebox_override("hover", UI.sb("button_hover", 12, 2))
		b.add_theme_stylebox_override("pressed", UI.sb("button_pressed", 12, 2))
		b.add_theme_stylebox_override("disabled", UI.sb("button_disabled", 12, 2))
		b.position = Vector2(1040 + (i % 5) * 54, 60 + (i / 5) * 37)
		b.size = Vector2(52, 34)
		_bar.add_child(b)
		_btn[d[1]] = b
	_aim = _btn["_aim"]
	# --- gauges 1330,14,254,122
	for i in 2:
		var gx := 1338 + i * 124
		var dial := TextureRect.new()
		dial.texture = DB.tex("ui/gauge.png"); dial.position = Vector2(gx, 16); dial.flip_h = i == 1
		dial.mouse_filter = Control.MOUSE_FILTER_STOP
		dial.tooltip_text = "Condition" if i == 0 else "Radiation"
		_bar.add_child(dial)
		var nd := TextureRect.new()
		nd.texture = DB.tex("ui/needle.png"); nd.position = Vector2(gx, 16); nd.pivot_offset = Vector2(55, 55)
		nd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(nd)
		if i == 0: _needle_hp = nd
		else: _needle_rad = nd
		var cap := UI.label("VITA" if i == 0 else "RAD", 12, UI.BRASS, "condb")
		cap.position = Vector2(gx + 40, 120)
		_bar.add_child(cap)
	# --- mutation indicators above the bar
	_muts = UI.hbox(4)
	_muts.anchor_left = 0.5; _muts.anchor_right = 0.5; _muts.anchor_top = 1.0; _muts.anchor_bottom = 1.0
	_muts.offset_left = -790; _muts.offset_top = -196; _muts.offset_right = -400; _muts.offset_bottom = -156
	add_child(_muts)
	# --- top-left clock
	var cp := UI.screen(8)
	cp.position = Vector2(12, 10)
	_clock = UI.label("", 15)
	cp.add_child(_clock)
	add_child(cp)
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# --- hover tip (top centre)
	_tip_panel = PanelContainer.new()
	_tip_panel.add_theme_stylebox_override("panel", UI.flat(Color(0.02, 0.06, 0.03, 0.9), UI.GREEN_DIM, 1, 8))
	_tip_panel.anchor_left = 0.5; _tip_panel.anchor_right = 0.5
	_tip_panel.offset_top = 12
	_tip_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip = UI.label("", 17)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_panel.add_child(_tip)
	add_child(_tip_panel)
	_tip_panel.visible = false
	# --- banner
	_banner = UI.label("", 54, UI.BRASS, "stencil")
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 110; _banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _banner.add_theme_constant_override("outline_size", 8)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)
	_banner_sub = UI.label("", 22, UI.GREEN, "cond")
	_banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner_sub.offset_top = 176; _banner_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _banner_sub.add_theme_constant_override("outline_size", 6)
	_banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner_sub)
	_banner.modulate.a = 0.0; _banner_sub.modulate.a = 0.0
	# --- level up notice
	_level_btn = UI.button("LEVEL UP", func(): gs.open_window("character"), 150)
	_level_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_level_btn.offset_left = -170; _level_btn.offset_top = 12; _level_btn.offset_right = -14; _level_btn.offset_bottom = 52
	_level_btn.visible = false
	add_child(_level_btn)
	G.logged.connect(_on_log)
	G.changed.connect(refresh)

func bind(m: MapView) -> void:
	map = m
	if not m.combat.changed.is_connected(refresh): m.combat.changed.connect(refresh)
	refresh()

func _press(what: String) -> void:
	if map == null: return
	match what:
		"_sneak":
			if not map.in_combat: map.toggle_sneak()
		"_aim": focus_hover(true)
		"_end":
			if map.in_combat: map.combat.end_turn()
		"_flee":
			if map.in_combat: map.combat.try_end()
		_: gs.open_window(what)

func toggle_attack() -> void:
	if map == null: return
	map.attack_mode = not map.attack_mode
	G.say("Attack mode: click any character to attack." if map.attack_mode else "Attack mode off.")

func focus_hover(from_button := false) -> void:
	if map == null: return
	var t: Actor = map.hover_actor
	if t == null or t.dead:
		# nearest visible hostile
		var bd := 999
		for a in map.actors:
			if a.dead or not a.hostile_now: continue
			var d := MapView.hex_dist(a.hex, map.player.hex)
			if d < bd and map.los(map.player.hex, a.hex): bd = d; t = a
	if t == null or t.dead or t == map.player:
		if from_button: G.say("FOCUS needs a target in sight.", "dim")
		return
	gs.open_window("focus", t)

func banner(text: String, sub := "") -> void:
	_banner.text = text.to_upper()
	_banner_sub.text = sub
	_banner.modulate.a = 0.0; _banner_sub.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_banner, "modulate:a", 1.0, 0.8)
	tw.parallel().tween_property(_banner_sub, "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.4)
	tw.tween_property(_banner, "modulate:a", 0.0, 1.5)
	tw.parallel().tween_property(_banner_sub, "modulate:a", 0.0, 1.5)

func notify_level() -> void:
	refresh()

func _on_log(text: String, kind: String) -> void:
	var c: Color = UI.KIND_COLOR.get(kind, UI.GREEN)
	_lines += 1
	if _lines > 160:
		_log.remove_paragraph(0)
	_log.append_text(("\n" if _log.get_parsed_text() != "" else "") + UI.col(text.replace("[", "[lb]"), c))

func log_text() -> String:
	return _log.get_parsed_text()

func refresh() -> void:
	var p: Dictionary = G.player
	if p.is_empty(): return
	var mhp := Rules.max_hp(p)
	_name.text = String(p.get("name", "")).to_upper()
	_hp.text = "HP %d/%d  L%d" % [int(p["hp"]), mhp, int(p["level"])]
	_hp_bar.max_value = mhp; _hp_bar.value = int(p["hp"])
	var lv := int(p["level"])
	var x0 := Rules.xp_for_level(lv)
	var x1 := Rules.xp_for_level(lv + 1)
	_xp_bar.max_value = x1 - x0; _xp_bar.value = int(p["xp"]) - x0
	_portrait.texture = DB.tex("portraits/%s.png" % p.get("portrait", "player_m1"))
	var w := Rules.weapon(p)
	var inst = Rules.weapon_inst(p)
	_w_name.text = String(w["name"]).to_upper()
	_w_icon.texture = DB.icon(inst["id"]) if inst != null else DB.tex("ui/icons/knuckles.png")
	_w_info.text = "DMG %d-%d  AP %d  RNG %d" % [w["dmg"][0], w["dmg"][1], w["ap"], w["range"]]
	if inst != null and String(w["ammo"]) != "":
		_w_ammo.text = "%d / %d   %s x%d" % [int(inst.get("ammo", 0)), int(w["mag"]), DB.item(w["ammo"]).get("short", DB.item(w["ammo"]).get("name", "")), G.count_item(p, w["ammo"])]
	else:
		_w_ammo.text = ""
	var combat: bool = map != null and map.in_combat
	var ap := int(p.get("ap", 0)) if combat else Rules.max_ap(p)
	var mx := Rules.max_ap(p)
	for i in _lamps.size():
		_lamps[i].visible = i < mx
		_lamps[i].texture = DB.tex("ui/ap_lamp_on.png" if i < ap else "ui/ap_lamp_off.png")
		_lamps[i].modulate = Color(1, 1, 1, 1) if combat else Color(0.6, 0.6, 0.6, 0.8)
	_btn["_end"].disabled = not (combat and map.combat.player_turn and not map.combat.busy)
	_btn["_flee"].disabled = not combat
	_btn["_sneak"].disabled = combat
	_needle_hp.rotation = deg_to_rad(lerpf(-120.0, 120.0, clampf(float(p["hp"]) / mhp, 0.0, 1.0)))
	_needle_rad.rotation = deg_to_rad(lerpf(-120.0, 120.0, clampf(float(p.get("rad", 0)) / 600.0, 0.0, 1.0)))
	for ch in _status.get_children(): ch.queue_free()
	for s in p["statuses"]:
		var t := DB.tex("ui/status/%s.png" % DB.statuses.get(s, {}).get("icon", s))
		if t == null: continue
		var ic := UI.icon_rect(t, 26)
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		ic.tooltip_text = "%s\n%s" % [DB.statuses.get(s, {}).get("name", s.capitalize()), DB.statuses.get(s, {}).get("desc", "")]
		_status.add_child(ic)
	for ch in _muts.get_children(): ch.queue_free()
	for m in p.get("muts", {}):
		if not p["muts"][m].get("active", false): continue
		var ic := UI.icon_rect(DB.tex("ui/mut/%s.png" % m), 40)
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		ic.tooltip_text = DB.mutations.get(m, {}).get("name", m)
		_muts.add_child(ic)
	_level_btn.visible = int(p.get("unspent_skill", 0)) > 0 or int(p.get("unspent_perk", 0)) > 0
	_clock.text = "%s\n%s%s" % [map.def.get("name", "") if map else "", G.time_text(), ("  " + map.weather.to_upper()) if map and map.def.get("outdoor", true) else ""]

func _process(_dt: float) -> void:
	if map == null or map.player == null: return
	var info := map.hover_info()
	if info.is_empty() or map.paused:
		_tip_panel.visible = false
	else:
		var t: String = info["name"]
		if info.get("dead", false): t += "  (dead)"
		if info.has("chance"):
			t += "   %s   HIT %d%%   HP %s" % [Rules.PARTS[map.combat.aim_part]["name"].to_upper(), int(info["chance"]), info["hp"]]
		_tip.text = t
		_tip.add_theme_color_override("font_color", UI.RED if info.get("hostile", false) else UI.GREEN)
		_tip_panel.visible = true
		_tip_panel.reset_size()
