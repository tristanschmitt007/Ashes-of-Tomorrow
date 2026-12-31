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
var _mut_bar = null      # A08: mutation bar and runtime
var _tip: Label
var _tip_panel: PanelContainer
var _clock: Label
var _btn := {}
var _banner: Label
var _banner_sub: Label
var _level_btn: Button
var quest_tracker: Control      # A28: scripts/systems/quests.gd, class Tracker
var _lines := 0
var _aim: Button
var _ap_lbl: Label

## The console is a centred strip: the world stays visible left and right of it.
const BAR_W := 1296
const BAR_H := 104

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	_bar = Control.new()
	_bar.anchor_left = 0.5; _bar.anchor_right = 0.5; _bar.anchor_top = 1.0; _bar.anchor_bottom = 1.0
	_bar.offset_left = -BAR_W / 2.0; _bar.offset_right = BAR_W / 2.0; _bar.offset_top = -BAR_H; _bar.offset_bottom = 0
	add_child(_bar)
	var bg := TextureRect.new()
	bg.texture = DB.tex("ui/hud_bar2.png")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.add_child(bg)
	# --- vitals screen 8,9,326,86: portrait, name, health, experience, statuses; needs on its right side
	_portrait = UI.icon_rect(null, 70)
	_portrait.position = Vector2(15, 14); _portrait.size = Vector2(70, 70)
	_bar.add_child(_portrait)
	_name = UI.label("", 16, UI.GREEN, "condb"); _name.position = Vector2(95, 11); _name.size = Vector2(130, 20); _name.clip_text = true
	_bar.add_child(_name)
	_hp = UI.label("", 14); _hp.position = Vector2(95, 31)
	_bar.add_child(_hp)
	_hp_bar = UI.bar(Color("c23a2a"), Vector2(128, 10)); _hp_bar.position = Vector2(95, 52); _hp_bar.size = Vector2(128, 10)
	_hp_bar.tooltip_text = "Health"
	_bar.add_child(_hp_bar)
	_xp_bar = UI.bar(Color("8a6ad0"), Vector2(128, 5)); _xp_bar.position = Vector2(95, 65); _xp_bar.size = Vector2(128, 5)
	_xp_bar.tooltip_text = "Experience"
	_bar.add_child(_xp_bar)
	_status = UI.hbox(2); _status.position = Vector2(95, 72); _status.size = Vector2(128, 20)
	_bar.add_child(_status)
	# --- log screen 342,9,362,86
	_log = UI.rich("", 14, false)
	_log.position = Vector2(351, 15); _log.size = Vector2(346, 75)
	_log.add_theme_constant_override("line_separation", 2)
	_log.scroll_following = true
	_log.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.add_child(_log)
	# --- weapon screen 712,9,240,86
	var wb := Button.new()
	wb.flat = true; wb.focus_mode = Control.FOCUS_NONE
	wb.position = Vector2(714, 11); wb.size = Vector2(236, 82)
	wb.tooltip_text = "Click: switch weapon (X)   R: reload"
	wb.pressed.connect(func():
		G.swap_weapons(G.player)
		if map and map.player: map.player.rebuild())
	_bar.add_child(wb)
	_w_icon = UI.icon_rect(null, 64); _w_icon.position = Vector2(720, 20); _w_icon.size = Vector2(64, 64)
	_bar.add_child(_w_icon)
	_w_name = UI.label("", 15, UI.GREEN, "condb"); _w_name.position = Vector2(790, 12); _w_name.size = Vector2(156, 38); _w_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_w_name.add_theme_constant_override("line_spacing", -2); _w_name.clip_text = true
	_bar.add_child(_w_name)
	_w_info = UI.label("", 13, UI.GREEN_DIM); _w_info.position = Vector2(790, 52)
	_bar.add_child(_w_info)
	_w_ammo = UI.label("", 15, UI.AMBER); _w_ammo.position = Vector2(790, 70)
	_bar.add_child(_w_ammo)
	# --- action point strip 960,9,328,26
	for i in 12:
		var t := TextureRect.new()
		t.texture = DB.tex("ui/ap_lamp_off.png")
		t.position = Vector2(965 + i * 22, 11)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(t)
		_lamps.append(t)
	_ap_lbl = UI.label("", 13, UI.GREEN_DIM, "condb"); _ap_lbl.position = Vector2(1234, 13); _ap_lbl.size = Vector2(50, 18)
	_ap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bar.add_child(_ap_lbl)
	# --- keys 960,39,328,56: two rows of six
	var defs := [["INV", "inventory", "Inventory (I)"], ["CHAR", "character", "Character (C)"], ["MUT", "mutations", "Mutations (M)"], ["LOG", "journal", "Journal (J)"], ["MAP", "automap", "Map (Tab)"], ["REST", "rest", "Sleep or wait (T)"],
		["SNEAK", "_sneak", "Sneak (Ctrl)"], ["AIM", "_aim", "FOCUS targeting: pick body parts (V)"], ["TURN", "_end", "End turn (Space)"], ["FLEE", "_flee", "Leave combat"], ["MED", "medical", "Injuries, sickness and treatment (H)"], ["MENU", "pause", "Menu (Esc)"]]
	for i in defs.size():
		var d: Array = defs[i]
		var b := UI.button(d[0], _press.bind(d[1]), 0, d[2])
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_stylebox_override("normal", UI.sb("button_normal", 12, 1))
		b.add_theme_stylebox_override("hover", UI.sb("button_hover", 12, 1))
		b.add_theme_stylebox_override("pressed", UI.sb("button_pressed", 12, 1))
		b.add_theme_stylebox_override("disabled", UI.sb("button_disabled", 12, 1))
		b.position = Vector2(962 + (i % 6) * 54, 41 + (i / 6) * 27)
		b.size = Vector2(52, 25)
		_bar.add_child(b)
		_btn[d[1]] = b
	_aim = _btn["_aim"]
	# --- mutation indicators above the bar
	_muts = UI.hbox(4)
	_muts.anchor_left = 0.5; _muts.anchor_right = 0.5; _muts.anchor_top = 1.0; _muts.anchor_bottom = 1.0
	_muts.offset_left = -BAR_W / 2.0 + 8; _muts.offset_top = -BAR_H - 46; _muts.offset_right = -200; _muts.offset_bottom = -BAR_H - 6
	add_child(_muts)
	_muts.visible = false
	_mut_bar = G.Mut.new()      # A08: stability chip and ability buttons (scripts/systems/mutations.gd, instance part)
	_mut_bar.hud = self
	add_child(_mut_bar)
	# --- top-left clock
	var cp := UI.screen(8)
	var cs: StyleBox = cp.get_theme_stylebox("panel").duplicate()      # the frame of the picture is wide at the sides
	cs.content_margin_left = 16
	cs.content_margin_right = 16
	cp.add_theme_stylebox_override("panel", cs)
	cp.position = Vector2(12, 10)
	_clock = UI.label("", 15)
	_clock.mouse_filter = Control.MOUSE_FILTER_PASS      # its tooltip says what the weather does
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
	quest_tracker = G.quests().Tracker.new()      # A28: tracked quest, objective, counters and time left (top right)
	add_child(quest_tracker)
	_a10_build()      # A10: need indicators above the bar
	G.logged.connect(_on_log)
	G.changed.connect(refresh)

func bind(m: MapView) -> void:
	map = m
	_mut_bar.bind(m)      # A08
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
	_w_info.text = "DMG %d-%d AP %d RNG %d" % [w["dmg"][0], w["dmg"][1], w["ap"], w["range"]]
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
	_ap_lbl.text = "AP %d/%d" % [ap, mx] if combat else "AP %d" % mx
	_ap_lbl.add_theme_color_override("font_color", UI.GREEN if combat else UI.GREEN_DIM)
	for ch in _status.get_children(): ch.queue_free()
	for s in p["statuses"]:
		var t := DB.tex("ui/status/%s.png" % DB.statuses.get(s, {}).get("icon", s))
		if t == null or _a10_skip(s): continue      # A10: hunger, thirst and fatigue have their own indicators
		var ic := UI.icon_rect(t, 20)
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		ic.tooltip_text = "%s\n%s" % [DB.statuses.get(s, {}).get("name", s.capitalize()), DB.statuses.get(s, {}).get("desc", "")]
		_status.add_child(ic)
	# A08: the mutation row is drawn by _mut_bar (it refreshes itself on G.changed)
	_level_btn.visible = int(p.get("unspent_skill", 0)) > 0 or int(p.get("unspent_perk", 0)) > 0
	_clock.text = "%s\n%s%s" % [map.def.get("name", "") if map else "", G.time_text(), ("  " + String(DB.weather(map.weather).get("name", map.weather)).to_upper()) if map and map.def.get("outdoor", true) else ""]
	_clock.tooltip_text = String(DB.weather(map.weather).get("note", "")) if map and map.def.get("outdoor", true) else ""
	_a10_refresh()      # A10

# ---------------------------------------------------------------- A10 survival: need indicators above the bar, on the right
## FOOD / WATER / REST are reserves that run down (amber: first penalty, red: severe, "!": costing health), RAD is the
## absorbed dose (with a Geiger counter also the rate of the place). REST (T) and MED (H) open the two survival windows.
var _a10 := {}
func _a10_build() -> void:
	## Lives in the right part of the vitals screen: three small reserve bars and the dose. REST and MED are keys of the console.
	var box := Control.new()
	box.position = Vector2(234, 12); box.size = Vector2(94, 80)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(box)
	_a10["box"] = box
	var row := 0
	for d in [["food", "FOOD", "Food. Eat before hunger starts to cost you strength."], ["water", "WATER", "Water. Runs down faster than food."], ["rest", "REST", "Rest. Sleep fills it (T); a bed does it best."], ["rad", "RAD 0", ""]]:
		var cell := Control.new()
		cell.position = Vector2(0, row * 19); cell.size = Vector2(94, 18)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		row += 1
		var l := UI.label(d[1], 13, UI.GREEN_DIM, "condb")
		l.position = Vector2(0, 0); l.size = Vector2(94 if d[0] == "rad" else 42, 18)
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(l)
		var e := {"cell": cell, "label": l, "name": d[1], "tip": d[2], "stage": -1}
		if d[0] != "rad":
			var b := UI.bar(UI.GREEN_DIM, Vector2(46, 7))
			b.max_value = 100
			b.position = Vector2(44, 6); b.size = Vector2(46, 7)
			b.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cell.add_child(b)
			e["bar"] = b
		box.add_child(cell)
		_a10[d[0]] = e
	_a10["rest_btn"] = _btn["rest"]
	_a10["med_btn"] = _btn["medical"]

func _a10_skip(s: String) -> bool:
	var sd = DB.statuses.get(s, {}).get("sv")
	return _a10.has("box") and sd is Dictionary and String(sd.get("kind", "")) == "need"

func _a10_refresh() -> void:
	if not _a10.has("box") or G.player.is_empty(): return
	var st: Dictionary = G.sv().hud(map.ext.get("survival") if map != null else null)
	for k in ["food", "water", "rest"]:
		var e: Dictionary = _a10[k]
		e["cell"].visible = st["needs"]
		e["bar"].value = float(st[k])
		var stage := int(st["st_" + k])
		e["cell"].tooltip_text = "%s\n%d%% left%s" % [e["tip"], int(st[k]), ["", "  (it is costing you)", "  (severe)", "  (you are losing health)"][stage]]
		if stage == int(e["stage"]): continue
		e["stage"] = stage
		var col: Color = UI.RED if stage >= 2 else (UI.AMBER if stage == 1 else UI.GREEN_DIM)
		e["bar"].add_theme_stylebox_override("fill", UI.flat(col, Color(0, 0, 0, 0), 0, 0))
		e["label"].add_theme_color_override("font_color", col)
		e["label"].text = String(e["name"]) + ("!" if stage >= 3 else "")
	var r: Dictionary = _a10["rad"]
	var dose := float(st["dose"])
	r["cell"].visible = float(st["rad"]) >= 1.0 or dose > 0.0
	r["label"].text = "RAD %d%s" % [int(st["rad"]), ("  +%s/min" % str(snappedf(dose, 0.1))) if dose > 0.0 else ""]
	r["label"].add_theme_color_override("font_color", UI.RED if int(st["rad_lvl"]) > 0 else (UI.AMBER if dose > 0.0 else UI.GREEN_DIM))
	r["cell"].tooltip_text = "Absorbed radiation: %d rads. Sickness begins at 200 and worsens at 400, 600 and 800.%s" % [int(st["rad"]), "" if float(st["dose"]) >= 0.0 else "\nA Geiger counter would show how hot a place is."]
	_a10["med_btn"].text = "MED!" if st["care"] else "MED"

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
