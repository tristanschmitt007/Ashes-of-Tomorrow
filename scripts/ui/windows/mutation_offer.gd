extends Control
## Mutation offer (agent A08). A mutation is never forced on the player: this window names what it gives, what it
## costs, what it does to stability and whether it would wake at once, and then waits for ACCEPT or REFUSE.
## Esc does not close it (GameScreen), so the choice is always made on purpose.
##
## arg: "<mutation id>" or {id, source, refund, do, refuse_do}
##   source     "radiation" | "mutagen" | "script" (only changes the opening line)
##   refund     item id handed back when the offer is refused (a mutagen that was swallowed for it)
##   do         [effects] run after the player accepted;   refuse_do  [effects] run after the player refused
## Flags written: mut_refused_<id> (true after a refusal), mut_offers (how many offers were shown so far).
## Functions for tests and other scripts: accept(), refuse(), preview() -> {active, stability, tier, clash}.

const SOURCE_TEXT := {
	"radiation": "The dose you carry has started something. It can be stopped here, at the cost of nothing but the chance.",
	"mutagen": "The mutagen is in your blood and has found a place to begin. You can still let it pass through you unused.",
	"script": "Something offers to change you. It will not happen unless you let it."}

var mut_id := ""
var _gs = null
var _arg := {}
var _done := false
var b_accept: Button
var b_refuse: Button

func open(gs, arg) -> void:
	_gs = gs
	if arg is Dictionary: _arg = arg
	elif arg != null: _arg = {"id": str(arg)}
	mut_id = String(_arg.get("id", ""))
	if not DB.mutations.has(mut_id) or G.knows_mut(mut_id):
		_done = true
		_close.call_deferred()
		return
	G.state["flags"]["mut_offers"] = int(G.num("mut_offers")) + 1
	_build()

func preview() -> Dictionary:
	## What accepting would do right now: awake or dormant, stability and tier afterwards.
	var M = G.Mut
	var c: Dictionary = G.player.duplicate(true)
	var clash: String = M._clash(c, mut_id)
	var act: bool = Rules.active_muts(c) < Rules.mut_slots(c) and clash == ""
	c["muts"][mut_id] = {"lvl": 1, "active": act, "spec": "", "xp": 0}
	return {"active": act, "stability": Rules.stability(c), "tier": int(M.tier(c)), "clash": clash}

func _head(text: String, color: Color) -> Label:
	return UI.label(text, 19, color, "condb")

func _para(text: String, size := 17, color := UI.GREEN) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _build() -> void:
	var M = G.Mut
	var pc: Dictionary = G.player
	var md: Dictionary = DB.mutations[mut_id]
	var w := UI.make_window("A CHANGE IS OFFERED", Vector2(1060, 760), refuse)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	head.get_child(head.get_child_count() - 1).visible = false      # the only ways out are the two buttons below
	var v := UI.vbox(10)
	w["body"].add_child(v)
	# --- who it is
	var top := UI.hbox(16)
	var ic := UI.icon_rect(DB.tex("ui/mut/%s.png" % mut_id), 96)
	top.add_child(ic)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(md.get("name", mut_id)).to_upper(), 30, UI.AMBER, "stencil"))
	var vis: bool = md.get("visible", false)
	tv.add_child(UI.label("%s mutation   -   %s" % [M.CAT_NAME.get(String(md.get("cat", "")), "Unknown"), "VISIBLE: people will see it" if vis else "hidden: nobody can tell"], 17, UI.RED if vis else UI.GREEN_DIM, "condb"))
	tv.add_child(_para(String(SOURCE_TEXT.get(String(_arg.get("source", "script")), SOURCE_TEXT["script"])), 16, UI.BRASS))
	top.add_child(tv)
	v.add_child(top)
	v.add_child(_para(String(md.get("desc", ""))))
	# --- gain and price side by side
	var cols := UI.hbox(18)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lv: Array = md.get("levels", [])
	var first: Dictionary = lv[0] if lv.size() > 0 else {}
	var gain := UI.vbox(5)
	gain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gain.add_child(_head("WHAT YOU GAIN", UI.GREEN))
	gain.add_child(_para("+ " + String(md.get("good", "")), 17, Color("b6ff6a")))
	if String(first.get("desc", "")) != "": gain.add_child(_para("Stage 1: " + String(first.get("desc", "")), 16, UI.GREEN_DIM))
	var ab: Dictionary = md.get("ability", {})
	if not ab.is_empty():
		var bits: Array = []
		var ap := int(M._lv(ab.get("ap", 0), 1))
		var cd := int(M._lv(ab.get("cd", 0), 1))
		if ap > 0: bits.append("%d AP" % ap)
		if cd > 0: bits.append("cooldown %d" % cd)
		gain.add_child(_para("Ability %s%s: %s" % [String(ab.get("name", "")).to_upper(), (" (%s)" % ", ".join(bits)) if not bits.is_empty() else "", String(ab.get("desc", ""))], 16))
	gain.add_child(_para("It grows through use in three stages. %s" % String(md.get("grow_text", "")), 16, UI.GREEN_DIM))
	var specs: Array = md.get("specs", [])
	if specs.size() >= 2:
		gain.add_child(_para("At the last stage you choose how it finishes: %s or %s." % [specs[0].get("name", "?"), specs[1].get("name", "?")], 16, UI.GREEN_DIM))
	for sy in md.get("synergy", []):
		if pc.get("muts", {}).has(String(sy.get("with", ""))):
			gain.add_child(_para("Works with your %s: %s" % [DB.mutations.get(sy["with"], {}).get("name", sy["with"]), String(sy.get("desc", sy.get("name", "")))], 16, UI.GREEN))
	cols.add_child(gain)
	var sep := ColorRect.new()
	sep.color = UI.GREEN_DARK; sep.custom_minimum_size.x = 2; sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(sep)
	var cost := UI.vbox(5)
	cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cost.add_child(_head("WHAT IT COSTS", UI.RED))
	cost.add_child(_para("- " + String(md.get("bad", "")), 17, Color("ff8a70")))
	var pv := preview()
	var now := Rules.stability(pc)
	var tn: Array = M.TIER_NAME
	if pv["active"]:
		cost.add_child(_para("Stability %d -> %d (%s)." % [now, int(pv["stability"]), String(tn[int(pv["tier"])]).to_lower()], 17, [UI.GREEN, UI.AMBER, Color("ff9a48"), UI.RED][int(pv["tier"])]))
		if int(pv["tier"]) > 0: cost.add_child(_para(String(M.TIER_TEXT[int(pv["tier"])]), 15, UI.AMBER))
		cost.add_child(_para("It would wake at once: slot %d of %d." % [Rules.active_muts(pc) + 1, Rules.mut_slots(pc)], 16, UI.GREEN_DIM))
	elif String(pv["clash"]) != "":
		cost.add_child(_para("It cannot be awake together with your %s, so it would stay dormant: no effect and no cost until you suppress the other (M)." % DB.mutations.get(pv["clash"], {}).get("name", pv["clash"]), 16, UI.AMBER))
	else:
		cost.add_child(_para("All %d of your slots are in use, so it would stay dormant: no effect and no cost until you suppress another mutation (M)." % Rules.mut_slots(pc), 16, UI.AMBER))
	var inc: Array = []
	for o in md.get("incompatible", []): inc.append(String(DB.mutations.get(o, {}).get("name", o)))
	if not inc.is_empty(): cost.add_child(_para("Never awake together with: %s." % ", ".join(inc), 16, UI.GREEN_DIM))
	if vis:
		cost.add_child(_para(String(md.get("look", "It shows.")) + " Some people will hold it against you, a few will honour it.", 16, UI.AMBER))
	cost.add_child(_para("Once accepted it can be suppressed at any time, but only a surgeon can take it out again.", 16, UI.GREEN_DIM))
	cols.add_child(cost)
	v.add_child(cols)
	# --- the choice
	var br := UI.hbox(14)
	br.add_child(UI.spacer(0, 0, true))
	b_accept = UI.button("ACCEPT THE CHANGE", accept, 300, "Take the mutation. It starts at stage 1.")
	b_accept.add_theme_color_override("font_color", UI.AMBER)
	b_refuse = UI.button("REFUSE", refuse, 220, "Nothing happens. You stay as you are." + ("\nThe mutagen is not used up." if String(_arg.get("refund", "")) != "" else ""))
	br.add_child(b_accept)
	br.add_child(b_refuse)
	br.add_child(UI.spacer(0, 0, true))
	v.add_child(br)

func accept() -> void:
	if _done: return
	_done = true
	G.learn_mutation(G.player, mut_id)
	_close()
	if _arg.get("do") != null: G.run(_arg["do"])

func refuse() -> void:
	if _done: return
	_done = true
	var back := String(_arg.get("refund", ""))
	if back != "" and DB.items.has(back): G.add_item(G.player, G.make_item(back, 1))
	G.state["flags"]["mut_refused_" + mut_id] = true
	G.say("You refuse. Whatever it was settles and goes quiet. You stay as you are.", "mut")
	_close()
	if _arg.get("refuse_do") != null: G.run(_arg["refuse_do"])

func _close() -> void:
	if _gs != null and _gs.window == self: _gs.close_window()
	elif _gs == null: queue_free()
