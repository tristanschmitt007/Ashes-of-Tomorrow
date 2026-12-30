extends Control
## Medical window (agent A10). Key H or the HUD button MED: the chart of the player and the companions (injuries per
## body part, wounds, infection, poison, disease, radiation, dependency) with field treatments that need supplies and
## the Medicine skill of the best medic in the party. The effect clinic(price_mult) opens the same window as a doctor's
## surgery: every treatment works, for tokens. The rules are in scripts/systems/survival.gd.
##
## For tests: select_patient(i), select(status), actions (what the detail panel offers: [{kind: "treat" | "item" | "doctor",
## button, index / inst / service}]), do_treat(index), do_item(inst), do_doctor(service).
const Survival = preload("res://scripts/systems/survival.gd")
const KIND_NAMES := {"injury": "INJURY", "wound": "WOUND", "infection": "INFECTION", "poison": "POISON", "disease": "DISEASE", "rad": "RADIATION",
	"withdrawal": "WITHDRAWAL", "addiction": "DEPENDENCY", "exposure": "EXPOSURE", "need": "NEED"}

var doctor := false
var mult := 1.0
var doc_name := ""
var patient: Dictionary = {}
var sel := ""
var actions: Array = []
var _gs = null
var _left: VBoxContainer
var _mid: VBoxContainer
var _right: VBoxContainer
var _foot: HBoxContainer
var _msg: Label

func open(gs, arg) -> void:
	_gs = gs
	var cd = arg if arg is Dictionary else G.ctx.get("clinic")
	if cd is Dictionary and cd.has("mult"):
		doctor = true
		mult = maxf(0.0, float(cd["mult"]))
		doc_name = String(cd.get("name", ""))
	G.ctx.erase("clinic")
	patient = G.player
	_build()
	var list: Array = Survival.conditions(patient)
	for e in list:
		if not ["need", "exposure"].has(e["kind"]):
			sel = e["id"]
			break
	_refresh()

func _build() -> void:
	var title := "MEDICAL"
	if doctor: title = "SURGERY" + ((": " + doc_name.to_upper()) if doc_name != "" else "")
	var win := UI.make_window(title, Vector2(1160, 690), func(): _gs.close_window())
	add_child(win["root"])
	var v := UI.vbox(8)
	win["body"].add_child(v)
	var h := UI.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	_left = UI.vbox(4)
	_left.custom_minimum_size.x = 270
	h.add_child(_left)
	_mid = UI.vbox(2)
	var ms := UI.scroll(_mid, Vector2(300, 0))
	ms.size_flags_stretch_ratio = 0.75
	h.add_child(ms)
	_right = UI.vbox(6)
	var rs := UI.scroll(_right, Vector2(440, 0))
	rs.size_flags_stretch_ratio = 1.25
	h.add_child(rs)
	_foot = UI.hbox(10)
	v.add_child(_foot)
	_msg = UI.label("", 16, UI.AMBER)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.y = 24
	v.add_child(_msg)

func _clear(n: Node) -> void:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()

func _say(text: String, color := UI.AMBER) -> void:
	_msg.text = text
	_msg.add_theme_color_override("font_color", color)

func _head(text: String) -> Label:
	return UI.label(text, 15, UI.GREEN_DIM, "condb")

func _kv(k: String, val: String, color := UI.GREEN) -> HBoxContainer:
	var row := UI.hbox(8)
	var a := UI.label(k, 15, UI.GREEN_DIM)
	a.custom_minimum_size.x = 96
	row.add_child(a)
	var b := UI.label(val, 15, color)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b)
	return row

func _kind_color(kind: String) -> Color:
	if ["need", "exposure", "addiction"].has(kind): return UI.AMBER
	return UI.RED

# ---------------------------------------------------------------- selection
func select_patient(i: int) -> void:
	var party: Array = G.party()
	if i < 0 or i >= party.size(): return
	patient = party[i]
	sel = ""
	_refresh()

func select(status: String) -> void:
	sel = status
	_refresh()

# ---------------------------------------------------------------- drawing
func _refresh() -> void:
	if patient.is_empty(): return
	if sel != "" and not patient.get("statuses", {}).has(sel): sel = ""
	_draw_left()
	_draw_mid()
	_draw_right()
	_draw_foot()

func _draw_left() -> void:
	_clear(_left)
	_left.add_child(_head("PATIENT"))
	var party: Array = G.party()
	for i in party.size():
		var c: Dictionary = party[i]
		var me: bool = is_same(c, patient)
		var b := UI.screen_button(("> " if me else "  ") + String(c.get("name", "?")).to_upper() + ("  (dead)" if int(c.get("hp", 0)) <= 0 else ""), select_patient.bind(i), 17)
		if Survival.needs_care(c) and not me: b.add_theme_color_override("font_color", UI.AMBER)
		_left.add_child(b)
	_left.add_child(UI.spacer(0, 6))
	var mx := Rules.max_hp(patient)
	var hp := int(patient.get("hp", 0))
	_left.add_child(_kv("HEALTH", "%d / %d" % [hp, mx], UI.RED if hp * 2 < mx else UI.GREEN))
	var rad := float(patient.get("rad", 0.0))
	var rl: int = Survival.rad_level(rad)
	_left.add_child(_kv("RADIATION", "%d rads%s" % [int(rad), ["", "  (sick)", "  (poisoned)", "  (severe)", "  (acute)"][rl]], UI.RED if rl > 0 else UI.GREEN))
	if doctor:
		_left.add_child(_kv("TOKENS", str(G.money())))
	else:
		var m: Dictionary = Survival.medic()
		_left.add_child(_kv("MEDIC", "%s, Medicine %d" % [String(m.get("name", "?")), Rules.skill(m, "medicine")]))
	_left.add_child(UI.spacer(0, 8))
	_left.add_child(_head("BODY"))
	for part in Survival.PARTS:
		var st: String = Survival.part_status(patient, part)
		var txt := "%-6s %s" % [String(Survival.PART_NAMES[part]).to_upper(), Survival.sname(st) if st != "" else "sound"]
		var b2 := UI.screen_button(txt, (select.bind(st)) if st != "" else null, 16)
		b2.add_theme_color_override("font_color", UI.RED if st != "" else UI.GREEN_DIM)
		if st == "": b2.disabled = true
		_left.add_child(b2)

func _draw_mid() -> void:
	_clear(_mid)
	_mid.add_child(_head("CONDITIONS"))
	var list: Array = Survival.conditions(patient)
	if list.is_empty():
		var l := UI.label("Nothing a medic would write down.", 15, UI.GREEN_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_mid.add_child(l)
		return
	for e in list:
		var id: String = e["id"]
		var b := UI.screen_button("%s%s\n   %s" % ["> " if id == sel else "  ", String(e["name"]), String(KIND_NAMES.get(e["kind"], "")).to_lower()], select.bind(id), 16)
		b.add_theme_color_override("font_color", _kind_color(e["kind"]) if id != sel else Color.WHITE)
		_mid.add_child(b)

func _draw_right() -> void:
	_clear(_right)
	actions = []
	if sel == "":
		var hint := UI.label("Choose a condition on the left to see what can be done about it." if not Survival.conditions(patient).is_empty() else "%s has nothing that needs treating." % String(patient.get("name", "The patient")), 16, UI.GREEN_DIM)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right.add_child(hint)
	else:
		_draw_detail()
	if not doctor: _draw_supplies()

func _draw_detail() -> void:
	var sd: Dictionary = DB.statuses.get(sel, {})
	var d: Dictionary = Survival.sdef(sel)
	var kind := String(d.get("kind", "wound"))
	_right.add_child(UI.label(Survival.sname(sel).to_upper(), 22, UI.GREEN, "condb"))
	var desc := UI.rich(String(sd.get("desc", "")), 16)
	_right.add_child(desc)
	var mods: String = Survival.mods_text(sel)
	if mods != "": _right.add_child(_kv("EFFECT", mods, UI.AMBER))
	_right.add_child(_kv("OUTLOOK", Survival.outlook(patient, sel)))
	_right.add_child(UI.spacer(0, 4))
	_right.add_child(_head("THE DOCTOR" if doctor else "TREATMENT"))
	var any := false
	if doctor:
		for sv_ in Survival.doctor_services(patient, mult):
			if String(sv_["id"]) != "st:" + sel and not (kind == "rad" and String(sv_["id"]) == "rad") and not (kind == "wound" and String(sv_["id"]) == "heal"): continue
			var b := UI.screen_button("%s  -  %d tokens" % [String(sv_["label"]), int(sv_["price"])], do_doctor.bind(String(sv_["id"])), 17)
			b.disabled = G.money() < int(sv_["price"])
			if b.disabled: b.tooltip_text = "You cannot pay that."
			_right.add_child(b)
			actions.append({"kind": "doctor", "button": b, "service": String(sv_["id"])})
			any = true
		if not any:
			var no := UI.label("Nothing a doctor can do about this. " + Survival.outlook(patient, sel), 15, UI.GREEN_DIM)
			no.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_right.add_child(no)
		return
	var m: Dictionary = Survival.medic()
	var treats: Array = d.get("treat", [])
	for i in treats.size():
		var t: Dictionary = treats[i]
		var need: Array = []
		for e in t.get("items", []): need.append("%s x%d" % [DB.item(String(e[0])).get("name", e[0]), int(e[1])])
		for tl in t.get("tools", []): need.append("%s (tool)" % String(DB.item(String(tl)).get("name", tl)))
		var miss: Array = Survival.treat_missing(t)
		var txt := "%s\n   needs %s  |  %d%%  |  %d min" % [String(t.get("label", "Treat")), ", ".join(need) if not need.is_empty() else "nothing", Survival.treat_chance(t, m), int(t.get("time", 30))]
		var b := UI.screen_button(txt, do_treat.bind(i), 16)
		b.disabled = not miss.is_empty()
		b.tooltip_text = ("Missing: " + ", ".join(miss)) if not miss.is_empty() else "Uses up the supplies whether it works or not."
		_right.add_child(b)
		actions.append({"kind": "treat", "button": b, "index": i})
		any = true
	for inst in Survival.cure_items(sel):
		var b2 := UI.screen_button("Use %s  (have %d)" % [DB.item_name(inst), int(inst.get("n", 1))], do_item.bind(inst), 16)
		b2.tooltip_text = UI.item_tooltip(inst)
		_right.add_child(b2)
		actions.append({"kind": "item", "button": b2, "inst": inst})
		any = true
	if not any:
		var txt2 := "Nothing in your pack helps with this."
		if ["need", "exposure", "withdrawal", "addiction"].has(kind): txt2 = "No treatment in the field."
		elif not treats.is_empty() or kind != "wound": txt2 += " A doctor could deal with it."
		var no2 := UI.label(txt2, 15, UI.GREEN_DIM)
		no2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right.add_child(no2)

func _draw_supplies() -> void:
	var meds: Array = []
	for it in G.player.get("inv", []):
		var idef: Dictionary = DB.item(String(it.get("id", "")))
		if String(idef.get("type", "")) == "med" and idef.has("use"): meds.append(it)
	_right.add_child(UI.spacer(0, 8))
	_right.add_child(_head("SUPPLIES IN YOUR PACK"))
	if meds.is_empty():
		_right.add_child(UI.label("No medicine.", 15, UI.GREEN_DIM))
		return
	for it in meds:
		var b := UI.screen_button("%s  x%d" % [DB.item_name(it), int(it.get("n", 1))], do_item.bind(it), 15)
		b.tooltip_text = "Use on %s.\n%s" % [String(patient.get("name", "the patient")), UI.item_tooltip(it)]
		_right.add_child(b)

func _draw_foot() -> void:
	_clear(_foot)
	if not doctor:
		var l := UI.label("The best medic in the party does the work. A failed treatment still uses up the supplies.", 14, UI.GREEN_DIM)
		_foot.add_child(l)
		return
	var list: Array = Survival.doctor_services(patient, mult)
	var total := 0
	for sv_ in list:
		total += int(sv_["price"])
		var id := String(sv_["id"])
		if id != "heal" and id != "rad": continue
		var b := UI.button("%s  %d" % ["TREAT WOUNDS" if id == "heal" else "DECONTAMINATE", int(sv_["price"])], do_doctor.bind(id), 0, String(sv_["label"]) + ": %d tokens" % int(sv_["price"]))
		b.disabled = G.money() < int(sv_["price"])
		_foot.add_child(b)
	_foot.add_child(UI.spacer(0, 0, true))
	if list.is_empty():
		_foot.add_child(UI.label("Nothing here needs a doctor.", 15, UI.GREEN_DIM))
	else:
		var all := UI.button("EVERYTHING  %d" % total, do_doctor.bind("all"), 0, "Every treatment on the chart for %d tokens" % total)
		all.disabled = G.money() < total
		_foot.add_child(all)

# ---------------------------------------------------------------- actions
func do_treat(index: int) -> Dictionary:
	var r: Dictionary = Survival.treat(patient, sel, index)
	_say(String(r["msg"]), UI.GREEN if r["ok"] else UI.RED)
	_refresh()
	return r

func do_item(inst: Dictionary) -> bool:
	if _gs != null and _gs.get("map") != null and _gs.map.in_combat:
		_say("In a fight, use it from the inventory: it costs action points.", UI.RED)
		return false
	var nm := DB.item_name(inst)
	var ok: bool = Survival.use_on(patient, inst)
	_say(("%s used on %s." % [nm, String(patient.get("name", "the patient"))]) if ok else "That does nothing here.", UI.GREEN if ok else UI.RED)
	_refresh()
	return ok

func do_doctor(service: String) -> Dictionary:
	var r: Dictionary = Survival.doctor_do(patient, service, mult)
	_say(String(r["msg"]), UI.GREEN if r["ok"] else UI.RED)
	_refresh()
	return r
