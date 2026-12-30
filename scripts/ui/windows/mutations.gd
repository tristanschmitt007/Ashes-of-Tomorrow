extends Control
## Mutations window (key M, agent A08): stability and what it does to you, slots, every mutation you carry with its
## three stages, growth, ability, final specialisation, synergies and incompatibilities; waking and suppressing.
## Opened by a surgeon (script effect `mut_clinic(price_mult)`) it also offers to cut a mutation out for good.
## The rules are in scripts/systems/mutations.gd (G.Mut).
##
## arg: null, "<mutation id>" (selected) or {"clinic": price_mult}. G.ctx["mut_select"] / G.ctx["mut_clinic"] are read once.
## Functions for tests and other scripts on the open window:
##   ids() -> Array (active first)      select(id)       toggle(id) -> "" or the reason it did not work
##   choose_spec(id, spec) -> "" or reason      remove(id) -> bool (clinic)      wear_voice(actor_id) -> bool      drop_voice()

const TIER_COL := [Color("56ff8a"), Color("ffb648"), Color("ff9a48"), Color("ff5a48")]
const SURGERY_MINUTES := 120

var clinic := 0.0                 # > 0: a surgeon is at hand; price multiplier for REMOVE
var _gs = null
var _sel := ""
var _dirty := false
var _note := ""
var _rows := {}                   # mutation id -> Button
var _stab: VBoxContainer
var _list: VBoxContainer
var _detail: VBoxContainer
var _btns: HBoxContainer
var _msg: Label
var b_toggle: Button = null
var b_remove: Button = null
var spec_buttons := {}            # spec id -> Button
var voice_buttons := {}           # actor id -> Button

func open(gs, arg) -> void:
	_gs = gs
	if arg is Dictionary and arg.has("clinic"): clinic = maxf(0.1, float(arg["clinic"]))
	if G.ctx.has("mut_clinic"):
		clinic = maxf(0.1, float(G.ctx["mut_clinic"]))
		G.ctx.erase("mut_clinic")
	if arg is String and DB.mutations.has(arg): _sel = arg
	if G.ctx.has("mut_select"):
		_sel = String(G.ctx["mut_select"])
		G.ctx.erase("mut_select")
	_build()
	G.changed.connect(_on_changed)

func on_close() -> void:
	if G.changed.is_connected(_on_changed): G.changed.disconnect(_on_changed)

func _on_changed() -> void:
	_dirty = true

func _process(_dt: float) -> void:
	if _dirty: _refresh()

# ---------------------------------------------------------------- queries and actions
func ids() -> Array:
	var pc: Dictionary = G.player
	var out: Array = (pc.get("muts", {}) as Dictionary).keys()
	out.sort_custom(func(a, b):
		var aa: bool = pc["muts"][a].get("active", false)
		var ba: bool = pc["muts"][b].get("active", false)
		if aa != ba: return aa
		return String(DB.mutations.get(a, {}).get("name", a)) < String(DB.mutations.get(b, {}).get("name", b)))
	return out

func select(id: String) -> void:
	_sel = id
	_note = ""
	_refresh()

func toggle(id: String) -> String:
	## Wakes a dormant mutation (an hour passes) or suppresses an active one.
	var pc: Dictionary = G.player
	var st: Dictionary = G.Mut.mstate(pc, id)
	if st.is_empty(): return "You do not carry that mutation."
	var why: String = G.Mut.set_active(pc, id, not st.get("active", false))
	_note = why
	if why != "": Audio.sfx("ui_error")
	_refresh()
	return why

func choose_spec(id: String, spec: String) -> String:
	var why: String = G.Mut.choose_spec(G.player, id, spec)
	_note = why
	_refresh()
	return why

func remove_why(id: String) -> String:
	## "" when the surgeon can cut this mutation out now.
	var pc: Dictionary = G.player
	if clinic <= 0.0: return "Only a surgeon can do that."
	if not (pc.get("muts", {}) as Dictionary).has(id): return "You do not carry that mutation."
	if _gs != null and _gs.map != null and _gs.map.in_combat: return "Not in the middle of a fight."
	var price: int = G.Mut.remove_price(pc, id, clinic)
	if G.money() < price: return "The surgeon wants %d tokens. You have %d." % [price, G.money()]
	return ""

func remove(id: String) -> bool:
	## Clinic: the mutation is cut out for good. Costs tokens, two hours, a fifth of your health and a day of recovery.
	var pc: Dictionary = G.player
	var why := remove_why(id)
	if why != "":
		_note = why
		Audio.sfx("ui_error")
		_refresh()
		return false
	var price: int = G.Mut.remove_price(pc, id, clinic)
	G.remove_item(pc, "coin", price)
	G.Mut.remove(pc, id)
	pc["hp"] = maxi(1, int(pc["hp"]) - int(Rules.max_hp(pc) * 0.2))
	G.status_add(pc, "mut_recovery", 1440)
	G.pass_time(SURGERY_MINUTES)
	G.say("The surgery takes two hours and %d tokens. You will feel it for a day." % price, "mut")
	_note = "It is done."
	_sel = ""
	_refresh()
	return true

func wear_voice(key: String) -> bool:
	var ok: bool = G.Mut.voice_wear(key)
	_note = "" if ok else String(G.Mut.voice_why(key))
	_refresh()
	return ok

func drop_voice() -> void:
	G.Mut.voice_end(false)
	_refresh()

# ---------------------------------------------------------------- building
func _para(text: String, size := 16, color := UI.GREEN) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _head(text: String, color := UI.BRASS) -> Label:
	return UI.label(text, 17, color, "condb")

func _build() -> void:
	var w := UI.make_window("MUTATIONS" if clinic <= 0.0 else "MUTATIONS - SURGERY", Vector2(1280, 800), _gs.close_window)
	add_child(w["root"])
	var h := UI.hbox(16)
	w["body"].add_child(h)
	var left := UI.vbox(8)
	left.custom_minimum_size.x = 420
	_stab = UI.vbox(3)
	left.add_child(_stab)
	var rule := ColorRect.new()
	rule.color = UI.GREEN_DARK; rule.custom_minimum_size.y = 2; rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(rule)
	_list = UI.vbox(1)
	left.add_child(UI.scroll(_list))
	h.add_child(left)
	var sep := ColorRect.new()
	sep.color = UI.GREEN_DARK; sep.custom_minimum_size.x = 2; sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sep)
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail = UI.vbox(4)
	right.add_child(UI.scroll(_detail))
	_msg = UI.label("", 16, UI.AMBER)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.y = 24
	right.add_child(_msg)
	_btns = UI.hbox(10)
	_btns.custom_minimum_size.y = 40
	right.add_child(_btns)
	h.add_child(right)
	_refresh()

func _clear(box: Control) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()

func _refresh() -> void:
	_dirty = false
	if _list == null: return
	var M = G.Mut
	var pc: Dictionary = G.player
	var muts: Dictionary = pc.get("muts", {})
	var all := ids()
	if not muts.has(_sel): _sel = String(all[0]) if not all.is_empty() else ""
	# --- stability
	_clear(_stab)
	var t: int = M.tier(pc)
	var s := Rules.stability(pc)
	var sr := UI.hbox(10)
	sr.add_child(UI.label("STABILITY %d" % s, 24, TIER_COL[t], "condb"))
	sr.add_child(UI.label(String(M.TIER_NAME[t]).to_upper(), 18, TIER_COL[t], "condb"))
	sr.add_child(UI.spacer(0, 0, true))
	sr.add_child(UI.label("SLOTS %d / %d" % [Rules.active_muts(pc), Rules.mut_slots(pc)], 18, UI.BRASS, "condb"))
	_stab.add_child(sr)
	var sb := UI.bar(TIER_COL[t], Vector2(400, 12))
	sb.max_value = 100; sb.value = s
	sb.tooltip_text = "100 + 2 per point of Will, minus what every awake mutation costs (more with each stage).\nBelow 60 strained, below 40 unstable, below 20 coming apart."
	_stab.add_child(sb)
	_stab.add_child(_para(String(M.TIER_TEXT[t]) if not muts.is_empty() else "Nothing in you is arguing with anything else.", 14, TIER_COL[t] if t > 0 else UI.GREEN_DIM))
	if Rules.mut_slots(pc) < 4: _stab.add_child(_para("Awake at once: %d. A body that has carried one mutation to its end learns to hold another; some perks widen it further (4 at most)." % Rules.mut_slots(pc), 13, UI.GREEN_DIM))
	if clinic > 0.0: _stab.add_child(_para("The surgeon will cut one out for a price. You have %d tokens." % G.money(), 14, UI.AMBER))
	# --- list
	_clear(_list)
	_rows.clear()
	for id in all:
		var st: Dictionary = muts[id]
		var md: Dictionary = M.mdef(id)
		var act: bool = st.get("active", false)
		var state := "ACTIVE" if act else "dormant"
		if M.xp_next(pc, id) <= 0 and String(st.get("spec", "")) == "": state += "  [choose]"
		var b := UI.screen_button("%s\n   stage %d   %s" % [String(md.get("name", id)).to_upper(), int(st.get("lvl", 1)), state], select.bind(id), 16)
		b.icon = DB.tex("ui/mut/%s.png" % id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)
		b.custom_minimum_size.y = 50
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		if not act:
			b.add_theme_color_override("font_color", UI.GREEN_DIM)
			b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.45))
		if id == _sel: b.add_theme_stylebox_override("normal", UI.flat(Color(0.08, 0.3, 0.15, 0.7), UI.GREEN_DIM, 1, 5))
		_rows[id] = b
		_list.add_child(b)
	if all.is_empty():
		_list.add_child(_para("No mutations.", 17, UI.GREEN_DIM))
	_show_detail()
	_msg.text = _note

func _show_detail() -> void:
	_clear(_detail)
	_clear(_btns)
	spec_buttons.clear()
	voice_buttons.clear()
	b_toggle = null
	b_remove = null
	var M = G.Mut
	var pc: Dictionary = G.player
	var muts: Dictionary = pc.get("muts", {})
	if _sel == "" or not muts.has(_sel):
		_detail.add_child(_head("YOUR BODY IS STILL THE ONE YOU WERE BORN WITH"))
		_detail.add_child(_para("Mutations are offered, never forced: by heavy radiation, by mutagens, by a few people and places. Each one gives something and takes something, and each one can be refused.", 17))
		_detail.add_child(_para("You can hold %d awake at once. Every awake mutation costs stability; a body that runs low on it starts to fail in ways you will notice. Dormant mutations cost nothing and do nothing." % Rules.mut_slots(pc), 17))
		_detail.add_child(_para("Nothing on this road requires one. Plenty of people have walked it unchanged.", 17, UI.GREEN_DIM))
		if clinic > 0.0: _detail.add_child(_para("The surgeon looks you over and finds nothing to cut.", 17, UI.AMBER))
		return
	var id := _sel
	var md: Dictionary = M.mdef(id)
	var st: Dictionary = muts[id]
	var lvl := int(st.get("lvl", 1))
	var act: bool = st.get("active", false)
	# --- head
	var top := UI.hbox(14)
	top.add_child(UI.icon_rect(DB.tex("ui/mut/%s.png" % id), 80))
	var tv := UI.vbox(1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(md.get("name", id)).to_upper(), 28, UI.AMBER, "stencil"))
	var vis: bool = md.get("visible", false)
	tv.add_child(UI.label("%s   -   %s   -   stability cost %d" % [M.CAT_NAME.get(String(md.get("cat", "")), "Unknown"), "visible to others" if vis else "hidden", int(md.get("instability", 14)) + 5 * (lvl - 1)], 16, UI.GREEN_DIM, "condb"))
	var lock := int(st.get("lock", 0)) - int(G.state["time"])
	var state_txt := "ACTIVE" if act else ("DORMANT: no effect, no cost" + ((" (will not wake for %d minutes)" % lock) if lock > 0 else ""))
	tv.add_child(UI.label(state_txt, 17, UI.GREEN if act else UI.AMBER, "condb"))
	top.add_child(tv)
	_detail.add_child(top)
	_detail.add_child(_para(String(md.get("desc", "")), 16))
	_detail.add_child(_para("+ " + String(md.get("good", "")), 16, Color("b6ff6a")))
	_detail.add_child(_para("- " + String(md.get("bad", "")), 16, Color("ff8a70")))
	if vis and String(md.get("look", "")) != "": _detail.add_child(_para(String(md["look"]), 15, UI.GREEN_DIM))
	var notes := _notes(id)
	if notes != "": _detail.add_child(_para(notes, 15, UI.BRASS))
	# --- stages and growth
	_detail.add_child(_head("STAGES"))
	var lv: Array = md.get("levels", [])
	for i in lv.size():
		var mt: String = M.mods_text(lv[i])
		var col: Color = UI.GREEN if i + 1 == lvl else (UI.GREEN_DIM if i + 1 < lvl else UI.GREEN_DARK.lightened(0.25))
		_detail.add_child(_para("%s %d  %s%s" % [">" if i + 1 == lvl else " ", i + 1, String(lv[i].get("desc", "")), ("   [" + mt + "]") if mt != "" else ""], 15, col))
	var need: int = M.xp_next(pc, id)
	if need > 0:
		var stages: Array = md.get("stages", M.STAGE_XP)
		var prev := int(stages[lvl - 2]) if lvl >= 2 else 0
		var gr := UI.hbox(10)
		var gb := UI.bar(UI.GREEN, Vector2(260, 10))
		gb.max_value = maxi(1, need - prev); gb.value = clampi(int(st.get("xp", 0)) - prev, 0, need - prev)
		gb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gr.add_child(gb)
		gr.add_child(UI.label("growth %d / %d to stage %d" % [int(st.get("xp", 0)), need, lvl + 1], 15, UI.GREEN_DIM))
		_detail.add_child(gr)
		_detail.add_child(_para(String(md.get("grow_text", "")) + ("" if act else " A dormant mutation does not grow."), 15, UI.GREEN_DIM))
	# --- ability
	var al: String = M.ability_line(pc, id)
	if al != "":
		_detail.add_child(_head("ABILITY"))
		_detail.add_child(_para(al, 15))
		var cd := int(st.get("cd", 0))
		_detail.add_child(_para(("Not ready: %d more (rounds in a fight, minutes outside)." % cd) if cd > 0 else "Ready. Use it from the bar above the console, or with its number key.", 14, UI.AMBER if cd > 0 else UI.GREEN_DIM))
	# --- final specialisation
	var specs: Array = md.get("specs", [])
	if not specs.is_empty():
		_detail.add_child(_head("FINAL SHAPE"))
		var chosen := String(st.get("spec", ""))
		for sp in specs:
			var sid := String(sp.get("id", ""))
			var mt2: String = M.mods_text(sp)
			var line := "%s: %s%s" % [String(sp.get("name", sid)), String(sp.get("desc", "")), ("   [" + mt2 + "]") if mt2 != "" else ""]
			if chosen != "":
				_detail.add_child(_para(("> " if chosen == sid else "  ") + line, 15, UI.GREEN if chosen == sid else UI.GREEN_DARK.lightened(0.25)))
			elif need > 0:
				_detail.add_child(_para("  " + line, 15, UI.GREEN_DIM))
			else:
				var row := UI.hbox(10)
				var b := UI.button("CHOOSE", choose_spec.bind(id, sid), 130, "Final and permanent: the other shape is lost.")
				spec_buttons[sid] = b
				row.add_child(b)
				row.add_child(_para(line, 15))
				_detail.add_child(row)
		if chosen == "" and need > 0: _detail.add_child(_para("Open at stage 3. One of the two, once.", 14, UI.GREEN_DIM))
	# --- synergies, incompatibilities
	var syn: Array = md.get("synergy", [])
	if not syn.is_empty():
		_detail.add_child(_head("WORKS WITH"))
		for sy in syn:
			var o := String(sy.get("with", ""))
			var on: bool = act and M.has(pc, o)
			var mt3: String = M.mods_text(sy)
			_detail.add_child(_para("%s (%s): %s%s   %s" % [String(sy.get("name", "")), DB.mutations.get(o, {}).get("name", o), String(sy.get("desc", "")), ("   [" + mt3 + "]") if mt3 != "" else "", "ACTIVE" if on else "(both must be awake)"], 15, UI.GREEN if on else UI.GREEN_DIM))
	var inc: Array = []
	for o2 in md.get("incompatible", []): inc.append(String(DB.mutations.get(o2, {}).get("name", o2)))
	if not inc.is_empty(): _detail.add_child(_para("Never awake together with: %s." % ", ".join(inc), 15, UI.AMBER))
	if id == "borrowed_voice": _voices()
	# --- buttons
	if act:
		b_toggle = UI.button("SUPPRESS", toggle.bind(id), 200, "Puts it to sleep at once: no effect, no stability cost, no growth.\nWaking it again takes an hour.")
	else:
		var why: String = M.why_not_active(pc, id)
		b_toggle = UI.button("AWAKEN (1 HOUR)", toggle.bind(id), 240, why if why != "" else "Wakes it. Your body needs about an hour to take it back.")
		b_toggle.disabled = why != ""
		if why != "" and _note == "": _note = why
	if _gs != null and _gs.map != null and _gs.map.in_combat:
		b_toggle.disabled = true
		b_toggle.tooltip_text = "Not in the middle of a fight."
	_btns.add_child(b_toggle)
	_btns.add_child(UI.spacer(0, 0, true))
	if clinic > 0.0:
		var price: int = M.remove_price(pc, id, clinic)
		var rw := remove_why(id)
		b_remove = UI.button("CUT IT OUT (%d TOKENS)" % price, remove.bind(id), 320, rw if rw != "" else "For good: stage, growth and final shape are lost.\nTwo hours on the table, a fifth of your health, a day of recovery.")
		b_remove.disabled = rw != ""
		b_remove.add_theme_color_override("font_color", UI.RED)
		_btns.add_child(b_remove)

func _notes(id: String) -> String:
	var M = G.Mut
	var pc: Dictionary = G.player
	var st: Dictionary = pc["muts"][id]
	if not st.get("active", false): return ""
	match id:
		"scar_memory":
			var sc: Array = st.get("scars", [])
			if sc.is_empty(): return "No wound remembered yet."
			var names: Array = []
			for d in sc: names.append({"normal": "bullets and blades", "blunt": "blunt force"}.get(String(d), String(d)))
			return "Remembers: %s." % ", ".join(names)
		"spare_heart":
			var n := maxi(1, int(M.p(pc, id, "charges", 1.0)))
			return "Beats in reserve: %d of %d. They come back with rest." % [maxi(0, n - int(st.get("used", 0))), n]
		"bone_bloom":
			var n2 := maxi(1, int(M.p(pc, id, "charges", 1.0)))
			return "Limbs it will still save before you rest: %d of %d." % [maxi(0, n2 - int(st.get("used", 0))), n2]
		"sunskin":
			var map = _gs.map if _gs != null else null
			return "Sunlight on your skin right now: %d%%." % int(round(float(M.sunlight(map, pc)) * 100.0))
	return ""

func _voices() -> void:
	var M = G.Mut
	var pc: Dictionary = G.player
	_detail.add_child(_head("VOICES YOU HAVE HEARD"))
	var now: Dictionary = M.voice_now()
	if not now.is_empty():
		var r := UI.hbox(10)
		r.add_child(_para("You are speaking as %s. %d minutes left." % [String(now.get("name", "somebody")), int(pc["statuses"].get("borrowed_voice", 0))], 15, UI.AMBER))
		var b := UI.button("LET IT GO", drop_voice, 160, "Your own voice again. Your throat needs two hours before the next one.")
		voice_buttons["_drop"] = b
		r.add_child(b)
		_detail.add_child(r)
	var voices: Array = pc.get("voices", [])
	if voices.is_empty():
		_detail.add_child(_para("Nobody yet. Talk to people: you keep the last %d voices you heard." % int(M.VOICE_MAX), 15, UI.GREEN_DIM))
		return
	for v in voices:
		if not (v is Dictionary): continue
		var key := String(v.get("id", ""))
		var team := String(v.get("team", ""))
		var why: String = M.voice_why(key)
		var row := UI.hbox(10)
		var wb := UI.button("WEAR", wear_voice.bind(key), 110, why if why != "" else "Speak with this voice. Their people take you for one of their own until somebody looks closely, or until the real owner hears you.")
		wb.disabled = why != ""
		voice_buttons[key] = wb
		row.add_child(wb)
		row.add_child(_para("%s   (%s)" % [String(v.get("name", "Somebody")), String(DB.factions.get(team, {}).get("name", team.capitalize() if team != "" else "nobody's"))], 15, UI.GREEN if why == "" else UI.GREEN_DIM))
		_detail.add_child(row)
