extends Control
## Character sheet and level-up.  arg: optional tab name ("status" | "skills" | "perks").
## STATUS: attributes, derived values, resistances, needs, conditions, traits, record.
## SKILLS: all skills; with unspent skill points the +/- buttons place points. Nothing is written to G.player
##         until CONFIRM (closing the window takes unconfirmed points back).
## PERKS:  owned perks and the perk catalogue; with an unspent perk point a perk can be taken after a yes/no question.
## Functions the buttons call (tests/t_progression.gd uses the same ones): show_tab, skill_add, skill_sub,
## skills_reset, skills_confirm, perk_state, perk_select, perk_take, perk_confirm, perk_cancel.

const TABS := ["status", "skills", "perks"]
const CATS := ["combat", "stealth", "survival", "social", "tech", "mutation", "luck"]
const DTYPES := [["normal", "Physical"], ["blunt", "Blunt"], ["fire", "Fire"], ["energy", "Energy"], ["electric", "Electric"],
	["poison", "Poison"], ["psychic", "Psychic"], ["cold", "Cold"], ["explosive", "Blast"]]
const SKILL_CAP := 200
const GREY := Color("5d7a68")
## mod key -> [text, unit]
const MOD_TEXT := {"max_hp": ["Maximum health", ""], "max_hp_pct": ["Maximum health", "%"], "ap": ["Action points", ""],
	"ap_first_round": ["Action points in the first combat round", ""], "ap_move": ["AP cost per step", ""],
	"ap_aimed": ["AP cost of aimed (FOCUS) attacks", ""], "ac": ["Armour class", ""], "taken_pct": ["Damage taken", "%"],
	"dmg_pct": ["Damage dealt", "%"], "melee_dmg": ["Close-combat damage", ""], "to_hit": ["Accuracy", "%"],
	"to_hit_melee": ["Close-combat accuracy", "%"], "to_hit_ranged": ["Ranged accuracy", "%"],
	"aim_pct": ["Body-part accuracy penalty reduced by", "%"], "crit": ["Critical chance", "%"], "crit_mult": ["Critical damage", "%"],
	"sneak_dmg_pct": ["Sneak attack damage", "%"], "sequence": ["Sequence", ""], "sight": ["Sight range", ""],
	"bright_penalty": ["Accuracy penalty in daylight", "%"], "carry": ["Carry weight", " kg"], "carry_pct": ["Carry weight", "%"],
	"regen": ["Healing rate", ""], "rad_resist": ["Radiation resistance", "%"], "med_pct": ["Effect of medical supplies", "%"],
	"hunger_pct": ["Hunger builds", "%"], "thirst_pct": ["Thirst builds", "%"], "price_pct": ["Better prices by", "%"],
	"xp_pct": ["Experience earned", "%"], "wear_pct": ["Weapon wear reduced by", "%"], "stability": ["Mutation stability", ""],
	"mut_slots": ["Active mutation slots", ""], "skill_points": ["Skill points per level", ""], "skill_all": ["All skills", ""],
	"loot_luck": ["Chance of rare-quality finds", "%"], "dr_all": ["All damage resistances", "%"], "dt_all": ["Damage threshold (all types)", ""]}

var _gs
var _tab := "status"
var _body: Control
var _tab_btn := {}
var _pts_label: Label
var _skill_rows := {}             # skill id -> {val: Label, pend: Label}
var _perk_rows: Array = []        # [[button, perk id, text]]
var _perk_scroll: ScrollContainer
var _detail: VBoxContainer

var pending := {}                 # skill id -> points placed but not confirmed
var sel_perk := ""                # perk shown in the detail panel
var confirm_perk := ""            # perk waiting for the yes/no answer
# widgets (also pressed by the test)
var plus_btn := {}
var minus_btn := {}
var perk_btn := {}
var confirm_btn: Button
var reset_btn: Button
var take_btn: Button
var yes_btn: Button
var no_btn: Button

func open(gs, arg = null) -> void:
	_gs = gs
	var w := UI.make_window("CHARACTER", Vector2(1260, 740), gs.close_window)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	var at := 1
	var gap := UI.spacer(20, 0)
	head.add_child(gap); head.move_child(gap, at); at += 1
	for t in TABS:
		var b := UI.button(String(t).to_upper(), show_tab.bind(String(t)), 170)
		head.add_child(b); head.move_child(b, at); at += 1
		_tab_btn[t] = b
	_body = w["body"]
	var p: Dictionary = G.player
	var tab := "status"
	if arg is String and TABS.has(arg): tab = arg
	elif int(p.get("unspent_skill", 0)) > 0: tab = "skills"
	elif int(p.get("unspent_perk", 0)) > 0: tab = "perks"
	show_tab(tab)

func on_close() -> void:
	if pending_total() > 0: G.say("Unconfirmed skill points were taken back.", "dim")

func show_tab(tab: String) -> void:
	if not TABS.has(tab): return
	if tab != _tab: confirm_perk = ""
	_tab = tab
	refresh()

func refresh() -> void:
	var keep := -1
	if _tab == "perks" and _perk_scroll != null and is_instance_valid(_perk_scroll): keep = _perk_scroll.scroll_vertical
	for c in _body.get_children():
		_body.remove_child(c); c.queue_free()
	plus_btn = {}; minus_btn = {}; perk_btn = {}; _skill_rows = {}; _perk_rows = []
	confirm_btn = null; reset_btn = null; take_btn = null; yes_btn = null; no_btn = null
	_perk_scroll = null; _detail = null; _pts_label = null
	match _tab:
		"skills":
			_body.add_child(_build_skills())
			_update_skills()
		"perks":
			_body.add_child(_build_perks())
			_mark_rows(); _fill_detail()
			if keep > 0: _restore_scroll(keep)
		_:
			_body.add_child(_build_status())
	_update_tabs()

func _restore_scroll(v: int) -> void:
	await get_tree().process_frame
	if _perk_scroll != null and is_instance_valid(_perk_scroll): _perk_scroll.scroll_vertical = v

func _update_tabs() -> void:
	var p: Dictionary = G.player
	var n := {"status": 0, "skills": int(p.get("unspent_skill", 0)), "perks": int(p.get("unspent_perk", 0))}
	for t in _tab_btn:
		var b: Button = _tab_btn[t]
		b.text = String(t).to_upper() + ((" (%d)" % n[t]) if int(n[t]) > 0 else "")
		var sbx := UI.sb("tab_on" if t == _tab else "tab_off", 12, 6)
		for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, sbx)
		# the unselected tab plate is dark: light lettering there, ink on the lit one
		var fc: Color = UI.INK if t == _tab else (UI.AMBER if int(n[t]) > 0 else UI.BRASS.darkened(0.15))
		for cn in ["font_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(cn, fc)
		for cn in ["font_hover_color", "font_hover_pressed_color"]: b.add_theme_color_override(cn, UI.INK if t == _tab else Color.WHITE)

# ---------------------------------------------------------------- small helpers
func _section(text: String) -> Label:
	return UI.label(text, 18, UI.BRASS, "condb")

func _wrap(text: String, size := 15, color := UI.GREEN_DIM) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 120
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _kv(key: String, value: String, tip := "", color := UI.GREEN) -> HBoxContainer:
	var h := UI.hbox(8)
	var k := UI.label(key, 16, UI.GREEN_DIM)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(k)
	h.add_child(UI.label(value, 16, color))
	if tip != "":
		h.tooltip_text = tip
		h.mouse_filter = Control.MOUSE_FILTER_STOP
	return h

func _small_button(text: String, cb: Callable, tip := "") -> Button:
	## Square screen-style button for + and -.
	var b := UI.button(text, cb, 0, tip)
	b.add_theme_font_override("font", UI.f_mono)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", UI.flat(Color(0.03, 0.14, 0.07), UI.GREEN_DIM, 1, 0))
	b.add_theme_stylebox_override("hover", UI.flat(Color(0.08, 0.3, 0.15), UI.GREEN, 1, 0))
	b.add_theme_stylebox_override("pressed", UI.flat(Color(0.12, 0.45, 0.22), UI.GREEN, 1, 0))
	b.add_theme_stylebox_override("disabled", UI.flat(Color(0, 0.03, 0.015), UI.GREEN_DARK, 1, 0))
	b.add_theme_color_override("font_color", UI.GREEN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", UI.GREEN_DARK)
	b.custom_minimum_size = Vector2(30, 24)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

func _vsep() -> ColorRect:
	var c := ColorRect.new()
	c.color = UI.GREEN_DARK
	c.custom_minimum_size = Vector2(2, 0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func num(v) -> String:
	var f := float(v)
	return str(int(f)) if f == floor(f) else ("%.1f" % f)

static func signed(v) -> String:
	return ("+" if float(v) >= 0 else "") + num(v)

static func mod_line(key: String, v) -> String:
	## One readable line for a modifier, e.g. "Pistols +8" or "Pistols damage +10%".
	if MOD_TEXT.has(key): return "%s %s%s" % [MOD_TEXT[key][0], signed(v), MOD_TEXT[key][1]]
	if key.begins_with("attr_"): return "%s %s" % [DB.attrs.get(key.substr(5), {}).get("name", key.substr(5)), signed(v)]
	if key.begins_with("skill_"): return "%s %s" % [DB.skills.get(key.substr(6), {}).get("name", key.substr(6).capitalize()), signed(v)]
	if key.begins_with("dmg_pct_"): return "%s damage %s%%" % [DB.skills.get(key.substr(8), {}).get("name", key.substr(8).capitalize()), signed(v)]
	if key.begins_with("taken_pct_"): return "%s damage taken %s%%" % [dtype_name(key.substr(10)), signed(v)]
	if key.begins_with("dr_"): return "%s resistance %s%%" % [dtype_name(key.substr(3)), signed(v)]
	if key.begins_with("dt_"): return "%s damage threshold %s" % [dtype_name(key.substr(3)), signed(v)]
	return "%s %s" % [UI.mod_name(key), signed(v)]

static func dtype_name(t: String) -> String:
	for d in DTYPES:
		if d[0] == t: return d[1]
	return t.capitalize()

static func effect_lines(d: Dictionary) -> Array:
	## Readable effect list of any definition with "mods" / "flags" (perk, trait, background).
	var out: Array = []
	var m: Dictionary = d.get("mods", {})
	for k in m: out.append(mod_line(String(k), m[k]))
	for f in d.get("flags", []):
		var fs := String(f)
		if fs.begins_with("immune_"): out.append("Immune to: %s" % DB.statuses.get(fs.substr(7), {}).get("name", fs.substr(7).capitalize()))
		else: out.append(fs.replace("_", " ").capitalize())
	return out

static func karma_title(k: int) -> String:
	if k >= 60: return "Beacon"
	if k >= 20: return "Decent"
	if k > -20: return "Unremarkable"
	if k > -60: return "Feared"
	return "Reviled"

# ---------------------------------------------------------------- STATUS
func _build_status() -> Control:
	var p: Dictionary = G.player
	var lvl := int(p.get("level", 1))
	var h := UI.hbox(18)
	# --- identity and attributes
	var c1 := UI.vbox(5)
	c1.custom_minimum_size.x = 340
	var idr := UI.hbox(12)
	idr.add_child(UI.icon_rect(DB.tex("portraits/%s.png" % p.get("portrait", "player_m1")), 108))
	var idv := UI.vbox(2)
	var nm := UI.label(String(p.get("name", "")).to_upper(), 26, UI.BRASS, "condb")
	nm.clip_text = true; nm.custom_minimum_size.x = 210
	idv.add_child(nm)
	idv.add_child(UI.label("LEVEL %d" % lvl, 20, UI.GREEN, "condb"))
	var bgd: Dictionary = DB.backgrounds.get(p.get("background", ""), {})
	idv.add_child(UI.label(bgd.get("name", "No background"), 15, UI.GREEN_DIM))
	idv.add_child(UI.label("%s, age %d" % ["Woman" if p.get("gender", "m") == "f" else "Man", int(p.get("age", 30))], 15, UI.GREEN_DIM))
	idr.add_child(idv)
	c1.add_child(idr)
	var x0 := Rules.xp_for_level(lvl)
	var x1 := Rules.xp_for_level(lvl + 1)
	var xp := int(p.get("xp", 0))
	c1.add_child(UI.label("EXPERIENCE  %d / %d" % [xp, x1], 15, UI.GREEN))
	var xb := UI.bar(Color("8a6ad0"), Vector2(320, 14))
	xb.max_value = maxi(1, x1 - x0); xb.value = xp - x0
	xb.tooltip_text = "%d XP to level %d" % [maxi(0, x1 - xp), lvl + 1]
	c1.add_child(xb)
	c1.add_child(UI.spacer(0, 4))
	c1.add_child(_section("ATTRIBUTES"))
	for a in Rules.ATTRS:
		var base := int(p.get("attrs", {}).get(a, 5))
		var eff := Rules.attr(p, a)
		var row := UI.hbox(8)
		var ab := UI.label(String(a), 18, UI.BRASS, "condb"); ab.custom_minimum_size.x = 44
		row.add_child(ab)
		var an := UI.label(DB.attrs.get(a, {}).get("name", a), 17); an.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(an)
		if eff != base:
			row.add_child(UI.label("(%d %s)" % [base, signed(eff - base)], 14, UI.GREEN_DIM))
		var col: Color = UI.GREEN if eff == base else (UI.KIND_COLOR["good"] if eff > base else UI.RED)
		var av := UI.label("%d" % eff, 20, col, "condb"); av.custom_minimum_size.x = 30; av.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(av)
		row.tooltip_text = DB.attrs.get(a, {}).get("desc", "")
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		c1.add_child(row)
	h.add_child(c1)
	h.add_child(_vsep())
	# --- derived values
	var c2 := UI.vbox(3)
	c2.custom_minimum_size.x = 380
	c2.add_child(_section("BODY AND COMBAT"))
	var mhp := Rules.max_hp(p)
	c2.add_child(_kv("Health", "%d / %d" % [int(p.get("hp", 0)), mhp], "Hit points. Grows with Endurance, Strength and level.", UI.RED if int(p.get("hp", 0)) * 3 < mhp else UI.GREEN))
	c2.add_child(_kv("Action points", "%d" % Rules.max_ap(p), "What you can do in one combat round. From Agility."))
	c2.add_child(_kv("Armour class", "%d" % Rules.ac(p), "Makes you harder to hit. Agility plus armour."))
	c2.add_child(_kv("Sequence", "%d" % Rules.sequence(p), "Who acts first in a combat round. From Perception."))
	c2.add_child(_kv("Critical chance", "%s%%" % num(Rules.crit_chance(p)), "Base chance of a critical hit, before weapon and body-part bonuses. From Luck."))
	var cw := Rules.inv_weight(p)
	var cc := Rules.carry_cap(p)
	c2.add_child(_kv("Carry weight", "%.1f / %.0f kg" % [cw, cc], "What you carry and what you can carry. From Strength and what you wear on your back. Above it you are slow, on foot and on the world map.", UI.RED if cw > cc else UI.GREEN))
	c2.add_child(_kv("Sight range", "%d" % Rules.sight(p), "How far you notice things, in steps."))
	c2.add_child(_kv("Skill points per level", "%d" % Rules.skill_points_per_level(p), "8 plus twice your Intelligence."))
	c2.add_child(_kv("Mutation stability", "%d   slots %d / %d" % [Rules.stability(p), Rules.active_muts(p), Rules.mut_slots(p)], "How well your body holds its active mutations together."))
	c2.add_child(UI.spacer(0, 4))
	var rs := _section("RESISTANCES")
	rs.tooltip_text = "Resistance: share of the damage that is ignored.  Threshold: points removed from every hit first."
	rs.mouse_filter = Control.MOUSE_FILTER_STOP
	c2.add_child(rs)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12); grid.add_theme_constant_override("v_separation", 1)
	for hd in ["", "RESIST", "THRESHOLD"]:
		var hl := UI.label(hd, 13, UI.GREEN_DIM, "condb"); hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(hl)
	for d in DTYPES:
		var dr := Rules.resist(p, d[0])
		var dt := Rules.threshold(p, d[0])
		var taken := Rules.mod(p, "taken_pct_" + String(d[0])) + Rules.mod(p, "taken_pct")
		var nl := UI.label(d[1] + ((" (%s%% taken)" % signed(taken)) if taken != 0 else ""), 15, UI.GREEN_DIM)
		nl.custom_minimum_size.x = 200
		grid.add_child(nl)
		var rl := UI.label("%s%%" % num(dr), 15, UI.RED if dr < 0 else (UI.GREEN if dr > 0 else GREY)); rl.custom_minimum_size.x = 70; rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(rl)
		var tl := UI.label(num(dt), 15, UI.GREEN if dt > 0 else GREY); tl.custom_minimum_size.x = 80; tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(tl)
	c2.add_child(grid)
	c2.add_child(UI.spacer(0, 4))
	c2.add_child(_section("NEEDS"))
	var rad := float(p.get("rad", 0))
	var rres := clampf(Rules.attr(p, "END") * 2 + Rules.mod(p, "rad_resist"), 0.0, 95.0)
	c2.add_child(_kv("Radiation", "%d rads   (resist %d%%)" % [int(rad), int(rres)], "Absorbed radiation. Above 150 rads you fall sick.", UI.RED if rad > 150 else UI.GREEN))
	for nd in [["Hunger", "hunger", 60.0], ["Thirst", "thirst", 60.0], ["Fatigue", "fatigue", 70.0]]:
		var val := float(p.get(nd[1], 0))
		var row := UI.hbox(8)
		var k := UI.label(nd[0], 16, UI.GREEN_DIM); k.custom_minimum_size.x = 110
		row.add_child(k)
		var b := UI.bar(UI.RED if val > float(nd[2]) else UI.GREEN_DIM, Vector2(170, 12))
		b.max_value = 100; b.value = val
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		var vl := UI.label("%d%%" % int(val), 15, UI.RED if val > float(nd[2]) else UI.GREEN); vl.custom_minimum_size.x = 50; vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(vl)
		c2.add_child(row)
	h.add_child(c2)
	h.add_child(_vsep())
	# --- conditions, traits, record
	var c3 := UI.vbox(3)
	c3.add_child(_section("CONDITIONS"))
	var sts: Dictionary = p.get("statuses", {})
	if sts.is_empty(): c3.add_child(UI.label("None. You are in working order.", 15, GREY))
	for s in sts:
		var sd: Dictionary = DB.statuses.get(s, {})
		c3.add_child(UI.label(sd.get("name", String(s).capitalize()), 16, UI.AMBER))
		var fx := effect_lines(sd)
		c3.add_child(_wrap(String(sd.get("desc", "")) + ((" (" + ", ".join(fx) + ")") if not fx.is_empty() else "")))
	c3.add_child(UI.spacer(0, 4))
	var trs: Array = p.get("traits", [])      # only characters from before the starting mutations have traits
	if not trs.is_empty(): c3.add_child(_section("TRAITS"))
	for t in trs:
		var td: Dictionary = DB.traits.get(t, {})
		c3.add_child(UI.label(td.get("name", String(t).capitalize()), 16, UI.GREEN))
		if td.has("desc"): c3.add_child(_wrap(td["desc"]))
	if not trs.is_empty(): c3.add_child(UI.spacer(0, 4))
	c3.add_child(_section("BACKGROUND"))
	if bgd.is_empty():
		c3.add_child(UI.label("None.", 15, GREY))
	else:
		c3.add_child(UI.label(bgd.get("name", ""), 16, UI.GREEN))
		c3.add_child(_wrap(G.fmt(bgd.get("desc", ""))))
		var bfx := effect_lines(bgd)
		if not bfx.is_empty(): c3.add_child(_wrap(", ".join(bfx), 14, UI.GREEN))
	c3.add_child(UI.spacer(0, 4))
	c3.add_child(_section("RECORD"))
	var karma := int(G.state.get("karma", 0))
	c3.add_child(_kv("Karma", "%s  (%s)" % [signed(karma) if karma != 0 else "0", karma_title(karma)], "What the wasteland makes of your deeds."))
	c3.add_child(_kv("Kills", "%d" % int(G.state.get("stats", {}).get("kills", 0))))
	c3.add_child(_kv("Quests completed", "%d" % int(G.state.get("stats", {}).get("quests", 0))))
	c3.add_child(_kv("Perks", "%d" % (p.get("perks", {}) as Dictionary).size()))
	c3.add_child(_kv("Time", G.time_text()))
	var sc := UI.scroll(c3)
	h.add_child(sc)
	return h

# ---------------------------------------------------------------- SKILLS
func pending_total() -> int:
	var n := 0
	for s in pending: n += int(pending[s])
	return n

func points_left() -> int:
	return int(G.player.get("unspent_skill", 0)) - pending_total()

func gain_per_point(s: String) -> int:
	return 2 if (G.player.get("tags", []) as Array).has(s) else 1

func projected(s: String) -> int:
	## Skill value as it will be after CONFIRM.
	var p: Dictionary = G.player
	if int(pending.get(s, 0)) == 0: return Rules.skill(p, s)
	var tmp: Dictionary = p.duplicate()
	tmp["skill_pts"] = (p.get("skill_pts", {}) as Dictionary).duplicate()
	tmp["skill_pts"][s] = int(tmp["skill_pts"].get(s, 0)) + int(pending[s]) * gain_per_point(s)
	return Rules.skill(tmp, s)

func skill_add(s: String) -> bool:
	if not DB.skills.has(s) or points_left() <= 0 or projected(s) >= SKILL_CAP: return false
	pending[s] = int(pending.get(s, 0)) + 1
	_update_skills()
	return true

func skill_sub(s: String) -> bool:
	if int(pending.get(s, 0)) <= 0: return false
	pending[s] = int(pending[s]) - 1
	if int(pending[s]) <= 0: pending.erase(s)
	_update_skills()
	return true

func skills_reset() -> void:
	pending.clear()
	_update_skills()

func skills_confirm() -> bool:
	var p: Dictionary = G.player
	var total := pending_total()
	if total <= 0 or total > int(p.get("unspent_skill", 0)) or not p.has("skill_pts"): return false
	var parts: Array = []
	for s in pending:
		var g := int(pending[s]) * gain_per_point(s)
		p["skill_pts"][s] = int(p["skill_pts"].get(s, 0)) + g
		parts.append("%s +%d" % [DB.skills.get(s, {}).get("name", s), g])
	p["unspent_skill"] = int(p["unspent_skill"]) - total
	pending.clear()
	G.say("Skills improved: %s." % ", ".join(parts), "good")
	G.changed.emit()
	refresh()
	return true

func _step(s: String, dir: int) -> void:
	## Button handler: one point, or five with Shift held.
	for i in (5 if Input.is_key_pressed(KEY_SHIFT) else 1):
		if not (skill_add(s) if dir > 0 else skill_sub(s)): break

func _build_skills() -> Control:
	var p: Dictionary = G.player
	var editable: bool = int(p.get("unspent_skill", 0)) > 0 or pending_total() > 0
	var v := UI.vbox(6)
	var top := UI.hbox(12)
	_pts_label = UI.label("", 20, UI.AMBER, "condb")
	top.add_child(_pts_label)
	top.add_child(UI.spacer(0, 0, true))
	if editable:
		top.add_child(UI.label("Tagged skills gain 2 per point.  Shift-click: 5 points.", 14, UI.GREEN_DIM))
		reset_btn = UI.button("RESET", skills_reset, 120, "Take back every point placed since the last confirmation")
		top.add_child(reset_btn)
		confirm_btn = UI.button("CONFIRM", skills_confirm, 160, "Make the placed points permanent")
		top.add_child(confirm_btn)
	else:
		top.add_child(UI.label("You receive skill points with every new level.", 14, UI.GREEN_DIM))
	v.add_child(top)
	var list := UI.vbox(1)
	var tags: Array = p.get("tags", [])
	for s in DB.skills:
		var sd: Dictionary = DB.skills[s]
		var tagged: bool = tags.has(s)
		var row := UI.hbox(8)
		row.custom_minimum_size.y = 27
		var tg := UI.label("TAG" if tagged else "", 14, UI.AMBER, "condb"); tg.custom_minimum_size.x = 32
		row.add_child(tg)
		var nm := UI.label(sd.get("name", s), 17, UI.AMBER if tagged else UI.GREEN); nm.custom_minimum_size.x = 200
		row.add_child(nm)
		var val := UI.label("", 19, UI.GREEN, "condb"); val.custom_minimum_size.x = 56; val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		var pend: Label = null
		if editable:
			var mb := _small_button("-", _step.bind(String(s), -1), "Take a placed point back")
			row.add_child(mb); minus_btn[s] = mb
			pend = UI.label("", 16, UI.AMBER, "condb"); pend.custom_minimum_size.x = 40; pend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(pend)
			var pb := _small_button("+", _step.bind(String(s), 1), "Place a point (+%d)" % gain_per_point(String(s)))
			row.add_child(pb); plus_btn[s] = pb
		var ds := UI.label(sd.get("desc", ""), 14, UI.GREEN_DIM)
		ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ds.clip_text = true; ds.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(ds)
		var f: Dictionary = sd.get("attrs", {})
		var parts: Array = []
		if int(sd.get("base", 0)) != 0: parts.append(str(int(sd.get("base", 0))))
		for a in f: parts.append("%s x %s" % [num(f[a]), a])
		row.tooltip_text = "%s\n%s\nStarting value: %s%s" % [sd.get("name", s), sd.get("desc", ""), " + ".join(parts), "\nTagged: +20 and double gain per point" if tagged else ""]
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		list.add_child(row)
		_skill_rows[s] = {"val": val, "pend": pend}
	v.add_child(UI.scroll(list))
	return v

func _update_skills() -> void:
	if _tab != "skills" or _pts_label == null: return
	var p: Dictionary = G.player
	var left := points_left()
	var placed := pending_total()
	_pts_label.text = "SKILL POINTS TO ASSIGN: %d%s" % [left, ("   (placed: %d, not confirmed)" % placed) if placed > 0 else ""]
	_pts_label.add_theme_color_override("font_color", UI.AMBER if left > 0 or placed > 0 else UI.GREEN_DIM)
	for s in _skill_rows:
		var n := int(pending.get(s, 0))
		var pv := projected(s)
		var val: Label = _skill_rows[s]["val"]
		val.text = "%d%%" % pv
		val.add_theme_color_override("font_color", UI.AMBER if n > 0 else UI.GREEN)
		var pend = _skill_rows[s]["pend"]
		if pend != null: pend.text = ("+%d" % (pv - Rules.skill(p, s))) if n > 0 else ""
		if minus_btn.has(s): minus_btn[s].disabled = n <= 0
		if plus_btn.has(s): plus_btn[s].disabled = left <= 0 or pv >= SKILL_CAP
	if confirm_btn != null: confirm_btn.disabled = placed <= 0
	if reset_btn != null: reset_btn.disabled = placed <= 0

# ---------------------------------------------------------------- PERKS
func perk_reqs(id: String) -> Array:
	## Every requirement of a perk: [{text, ok}]
	var p: Dictionary = G.player
	var req: Dictionary = DB.perks.get(id, {}).get("req", {})
	var out: Array = []
	if req.has("level"):
		out.append({"text": "Level %d" % int(req["level"]), "ok": int(p.get("level", 1)) >= int(req["level"])})
	var ra: Dictionary = req.get("attrs", {})
	for a in ra:
		out.append({"text": "%s %d" % [DB.attrs.get(a, {}).get("name", a), int(ra[a])], "ok": Rules.attr(p, a) >= int(ra[a]), "have": Rules.attr(p, a)})
	var rk: Dictionary = req.get("skills", {})
	for s in rk:
		out.append({"text": "%s %d%%" % [DB.skills.get(s, {}).get("name", s), int(rk[s])], "ok": Rules.skill(p, s) >= int(rk[s]), "have": Rules.skill(p, s)})
	for q in req.get("perks", []):
		out.append({"text": "Perk: %s" % DB.perks.get(q, {}).get("name", q), "ok": (p.get("perks", {}) as Dictionary).has(q)})
	return out

func perk_state(id: String) -> Dictionary:
	## {rank, max, maxed, missing: [texts], ok: all requirements met and a rank is left}
	var rank := int((G.player.get("perks", {}) as Dictionary).get(id, 0))
	var mx := int(DB.perks.get(id, {}).get("ranks", 1))
	var missing: Array = []
	for r in perk_reqs(id):
		if not r["ok"]: missing.append(r["text"])
	return {"rank": rank, "max": mx, "maxed": rank >= mx, "missing": missing, "ok": DB.perks.has(id) and rank < mx and missing.is_empty()}

func can_take(id: String) -> bool:
	return int(G.player.get("unspent_perk", 0)) > 0 and bool(perk_state(id)["ok"])

func perk_select(id: String) -> void:
	sel_perk = id
	confirm_perk = ""
	_mark_rows(); _fill_detail()

func perk_take() -> bool:
	## First step: asks for confirmation.
	if not can_take(sel_perk): return false
	confirm_perk = sel_perk
	_fill_detail()
	return true

func perk_cancel() -> void:
	confirm_perk = ""
	_fill_detail()

func perk_confirm() -> bool:
	var id := confirm_perk
	confirm_perk = ""
	if id == "" or not can_take(id):
		_fill_detail()
		return false
	var p: Dictionary = G.player
	p["unspent_perk"] = int(p["unspent_perk"]) - 1
	G.perk(id)
	Audio.sfx("level_up")
	refresh()
	return true

func _build_perks() -> Control:
	var p: Dictionary = G.player
	var owned: Dictionary = p.get("perks", {})
	var h := UI.hbox(16)
	var list := UI.vbox(0)
	list.add_child(_section("YOUR PERKS (%d)" % owned.size()))
	if owned.is_empty(): list.add_child(UI.label("  None yet. You earn a perk point at every even level.", 15, GREY))
	for id in owned: _perk_row(list, String(id), true)
	var cats: Array = CATS.duplicate()
	for id in DB.perks:
		var c: String = DB.perks[id].get("cat", "other")
		if not cats.has(c): cats.append(c)
	for cat in cats:
		var first := true
		for id in DB.perks:
			if DB.perks[id].get("cat", "other") != cat or perk_state(String(id))["maxed"]: continue
			if first:
				list.add_child(UI.spacer(0, 6))
				list.add_child(_section(String(cat).to_upper()))
				first = false
			_perk_row(list, String(id), false)
	_perk_scroll = UI.scroll(list)
	h.add_child(_perk_scroll)
	h.add_child(_vsep())
	_detail = UI.vbox(6)
	_detail.custom_minimum_size.x = 440
	h.add_child(_detail)
	if not DB.perks.has(sel_perk):
		sel_perk = ""
		for id in DB.perks:
			if can_take(String(id)):
				sel_perk = String(id); break
		if sel_perk == "" and not owned.is_empty(): sel_perk = String(owned.keys()[0])
		if sel_perk == "" and not _perk_rows.is_empty(): sel_perk = _perk_rows[0][1]
	return h

func _perk_row(list: VBoxContainer, id: String, owned_row: bool) -> void:
	var d: Dictionary = DB.perks.get(id, {})
	var st := perk_state(id)
	var info := ""
	var col: Color = UI.GREEN
	if owned_row:
		info = ("rank %d of %d" % [st["rank"], st["max"]]) if int(st["max"]) > 1 else "owned"
		col = UI.BRASS
	elif not (st["missing"] as Array).is_empty():
		info = "needs " + ", ".join(st["missing"])
		col = GREY
	else:
		if int(st["max"]) > 1: info = "rank %d of %d" % [int(st["rank"]) + 1, st["max"]]
		col = UI.GREEN if int(G.player.get("unspent_perk", 0)) > 0 else UI.GREEN_DIM
	var text := "%-22s %s" % [d.get("name", id), info]
	var b := UI.screen_button(text, perk_select.bind(id), 15)
	b.add_theme_color_override("font_color", col)
	b.add_theme_stylebox_override("normal", UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 3))
	b.add_theme_stylebox_override("hover", UI.flat(Color(0.08, 0.3, 0.15, 0.7), UI.GREEN_DIM, 0, 3))
	b.add_theme_stylebox_override("pressed", UI.flat(Color(0.12, 0.45, 0.22, 0.8), UI.GREEN, 0, 3))
	list.add_child(b)
	_perk_rows.append([b, id, text])
	if not owned_row or not perk_btn.has(id): perk_btn[id] = b

func _mark_rows() -> void:
	for r in _perk_rows:
		var b: Button = r[0]
		if is_instance_valid(b): b.text = ("> " if r[1] == sel_perk else "  ") + String(r[2])

func _fill_detail() -> void:
	if _detail == null or not is_instance_valid(_detail): return
	for c in _detail.get_children():
		_detail.remove_child(c); c.queue_free()
	take_btn = null; yes_btn = null; no_btn = null
	var p: Dictionary = G.player
	var pts := int(p.get("unspent_perk", 0))
	_detail.add_child(UI.label("PERK POINTS TO SPEND: %d" % pts, 20, UI.AMBER if pts > 0 else UI.GREEN_DIM, "condb"))
	if not DB.perks.has(sel_perk):
		_detail.add_child(_wrap("Select a perk in the list.", 16))
		return
	var d: Dictionary = DB.perks[sel_perk]
	var st := perk_state(sel_perk)
	var nm := UI.label(String(d.get("name", sel_perk)).to_upper(), 26, UI.BRASS, "condb")
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(nm)
	var line := "%s perk" % String(d.get("cat", "other")).capitalize()
	if int(st["max"]) > 1 or int(st["rank"]) > 0: line += "   -   rank %d of %d" % [st["rank"], st["max"]]
	_detail.add_child(UI.label(line, 15, UI.GREEN_DIM))
	var t := String(d.get("desc", ""))
	var fx := effect_lines(d)
	if not fx.is_empty():
		t += "\n\n" + UI.col("EFFECT PER RANK" if int(st["max"]) > 1 else "EFFECT", UI.BRASS)
		for l in fx: t += "\n  " + String(l)
	var w: String = d.get("when", "")
	if w == "solo" or w == "party":
		var on: bool = Rules.perk_active(p, d)
		t += "\n  " + UI.col(("Only while you travel without companions" if w == "solo" else "Only while a companion travels with you") + (" (now: %s)" % ("active" if on else "inactive")), UI.AMBER)
	var reqs := perk_reqs(sel_perk)
	if not reqs.is_empty():
		t += "\n\n" + UI.col("REQUIRES", UI.BRASS)
		for r in reqs:
			var have := (" (you: %d)" % int(r["have"])) if r.has("have") and not r["ok"] else ""
			t += "\n  " + UI.col(String(r["text"]) + have, UI.GREEN if r["ok"] else UI.RED)
	_detail.add_child(UI.scroll(UI.rich(t, 16, true)))
	# --- action area
	if confirm_perk == sel_perk and can_take(sel_perk):
		_detail.add_child(_wrap("Take %s%s? A perk cannot be given back." % [d.get("name", sel_perk), (" (rank %d)" % (int(st["rank"]) + 1)) if int(st["max"]) > 1 else ""], 17, UI.AMBER))
		var row := UI.hbox(10)
		yes_btn = UI.button("YES, TAKE IT", perk_confirm, 200)
		no_btn = UI.button("NO", perk_cancel, 120)
		row.add_child(yes_btn); row.add_child(no_btn)
		_detail.add_child(row)
	elif st["maxed"]:
		_detail.add_child(_wrap("You have every rank of this perk.", 16, UI.GREEN))
	elif pts <= 0:
		_detail.add_child(_wrap("No perk point to spend. You earn one at every even level.", 16))
	elif not st["ok"]:
		_detail.add_child(_wrap("You do not meet the requirements: %s." % ", ".join(st["missing"]), 16, UI.RED))
	else:
		take_btn = UI.button("TAKE THIS PERK", perk_take, 240)
		take_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_detail.add_child(take_btn)
