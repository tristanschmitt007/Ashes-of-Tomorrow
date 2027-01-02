extends Control
## The house book of a home of one's own (docs section 49). Window `home`, opened by G.home_book(). Tabs: BUILD, PEOPLE, LOG.
## Functions tests may call on the open window: tab(name), select(build), build() -> bool, send_off(companion id), texts() -> Array.
const Homes = preload("res://scripts/systems/homes.gd")
var id := ""
var _gs = null
var _tab := "build"
var _sel := ""
var _head: RichTextLabel
var _left: VBoxContainer
var _right: VBoxContainer
var _tabs := {}

func open(gs, arg) -> void:
	_gs = gs
	id = String(arg) if arg is String and arg != "" else Homes.here()
	var w := UI.make_window("HOUSE BOOK: %s" % String(Homes.def(id).get("name", "")).to_upper(), Vector2(1240, 780), gs.close_window)
	add_child(w["root"])
	var v := UI.vbox(8)
	w["body"].add_child(v)
	var t := UI.hbox(8)
	for k in ["build", "people", "log"]:
		var b := UI.button(k.to_upper(), tab.bind(k), 130)
		_tabs[k] = b; t.add_child(b)
	v.add_child(t)
	_head = UI.rich("", 17)
	v.add_child(_head)
	var h := UI.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	_left = UI.vbox(3)
	var ls := UI.scroll(_left, Vector2(470, 0)); ls.size_flags_horizontal = Control.SIZE_FILL
	h.add_child(ls)
	_right = UI.vbox(8)
	h.add_child(UI.scroll(_right))
	_sel = String((Homes.def(id).get("order", [""]) as Array)[0])
	for b in Homes.def(id).get("order", []):
		if not Homes.has(id, b): _sel = b; break
	_rebuild()

func tab(k: String) -> void:
	_tab = k
	_rebuild()
func select(b: String) -> void:
	_sel = b
	_rebuild()

func build() -> bool:
	if not Homes.build(id, _sel): Audio.sfx("ui_error"); return false
	# what stands there now shows when the yard is drawn again; the book stays where it was
	var m: String = String(G.state.get("map", ""))
	_gs.close_window()
	G.request.emit("map", {"map": m, "spawn": "book"})
	return true
func send_off(cid: String) -> void:
	Homes.move_out(cid)
	var r = G.state["roster"].get(cid)
	if r is Dictionary and r.get("c") is Dictionary:
		var h: Dictionary = G.comp_lib().home_of(r["c"])
		r["map"] = h["map"]; r["hex"] = h["hex"]
		G.say("%s packs, without hurrying, and goes to %s." % [r["c"].get("name", cid), h["name"]])
		if G.mapview != null and (G.mapview.ext as Dictionary).has("companions"): G.mapview.ext["companions"]._sync_roster()
	_rebuild()

func texts() -> Array:
	var out: Array = []
	for n in find_children("*", "", true, false):
		if n is Label or n is Button: out.append(n.text)
		elif n is RichTextLabel: out.append(n.get_parsed_text())
	return out

# ---------------------------------------------------------------- drawing
func _rebuild() -> void:
	for c in _left.get_children(): _left.remove_child(c); c.queue_free()
	for c in _right.get_children(): _right.remove_child(c); c.queue_free()
	for k in _tabs: _tabs[k].disabled = k == _tab
	if not Homes.owned(id):
		_head.text = "This is not your house. It is not your book either."
		return
	var s := Homes.state(id)
	var d := Homes.defence(id)
	var t := Homes.threat(id)
	if Homes.def(id).has("quiet"): _head.text = "%s\nIn the lockers: %d tokens, %d things." % [UI.col(String(Homes.def(id)["quiet"]), UI.GREEN_DIM), Homes.in_store(id, "coin"), Homes.store(id).size()]
	else: _head.text = "Defence %s   Threat %s   %s\nIn the lockers: %d tokens, %d things.%s" % [UI.col(str(d), UI.GREEN), UI.col(str(t), UI.RED if t > d else UI.AMBER), UI.col(Homes.odds_text(id) + " That goes for when nobody is at home; if you are there, it is up to you.", UI.GREEN_DIM),
		Homes.in_store(id, "coin"), Homes.store(id).size(), _raid_line(s)]
	match _tab:
		"build": _build_tab()
		"people": _people_tab()
		"log": _log_tab()

func _raid_line(s: Dictionary) -> String:
	if not Homes.alarm(id): return ""
	var left := maxi(0, int(s["raid"]["at"]) - int(G.state["time"]))
	return "\n" + UI.col("THE ARM IS UP. %s, %s, in about %d hours." % [Homes._cap(String(s["raid"]["who"])), Homes.count_text((s["raid"]["party"] as Array).size()), maxi(1, int(round(left / 60.0)))], UI.RED)

func _build_tab() -> void:
	for b in Homes.def(id)["order"]:
		var bd: Dictionary = Homes.def(id)["builds"][b]
		var broken: bool = Homes.state(id)["broken"].has(b)
		var mark := "[x]" if Homes.has(id, b) else ("[!]" if broken else "[ ]")
		var btn := UI.screen_button("%s %s" % [mark, bd["name"]], select.bind(b), 17)
		btn.add_theme_color_override("font_color", UI.GREEN_DIM if Homes.has(id, b) else (UI.RED if broken else UI.GREEN))
		if b == _sel: btn.text = "> " + btn.text
		_left.add_child(btn)
	if _sel == "": return
	var bd: Dictionary = Homes.def(id)["builds"][_sel]
	_right.add_child(UI.title(bd["name"], 24))
	_right.add_child(UI.rich(bd["desc"], 17))
	if int(bd.get("def", 0)) > 0: _right.add_child(UI.label("Defence +%d" % int(bd["def"]), 17, UI.BRASS))
	if Homes.has(id, _sel):
		_right.add_child(UI.label("At the gate." if _sel.begins_with("guard") else "It stands.", 17, UI.GREEN_DIM))
		return
	if Homes.state(id)["broken"].has(_sel): _right.add_child(UI.label("In pieces. Mending costs half.", 17, UI.RED))
	_right.add_child(UI.label("NEEDS", 16, UI.GREEN_DIM, "condb"))
	for e in Homes.cost(id, _sel):
		var have := Homes.count(id, e[0])
		var row := UI.hbox(8)
		row.add_child(UI.icon_rect(DB.icon(e[0]), 30))
		row.add_child(UI.label("%s   %d of %d" % [DB.item(e[0]).get("name", e[0]), have, int(e[1])], 17, UI.GREEN if have >= int(e[1]) else UI.RED))
		_right.add_child(row)
	var h := Homes.hours(id, _sel)
	if h > 0.0: _right.add_child(UI.label("About %d hours of work. Whoever lives here or came with you lends a hand." % int(ceil(h)), 16, UI.GREEN_DIM))
	var why := Homes.problems(id, _sel)
	var go := UI.button("HIRE" if _sel.begins_with("guard") else ("MEND IT" if Homes.state(id)["broken"].has(_sel) else "BUILD IT"), build, 200)
	go.disabled = not why.is_empty()
	_right.add_child(go)
	for p in why:
		if not String(p).begins_with("Missing"): _right.add_child(UI.label(p, 16, UI.AMBER))

func _people_tab() -> void:
	var s := Homes.state(id)
	_left.add_child(UI.label("WHO SLEEPS HERE", 17, UI.GREEN_DIM, "condb"))
	if G.eval(Homes.def(id).get("keeper_if", "false")): _left.add_child(UI.rich("%s\n%s" % [Homes.def(id)["keeper"], UI.col("Was here before you. Watches the line.", UI.GREEN_DIM)], 17))
	for b in Homes.def(id)["beds"]:
		if not Homes.has(id, b): continue
		var who := ""
		for cid in s["lodgers"]:
			if s["lodgers"][cid] == b: who = cid
		if who == "": _left.add_child(UI.rich("An empty bed\n%s" % UI.col("Send a companion here: companions window, SEND TO %s." % String(Homes.def(id)["name"]).to_upper(), UI.GREEN_DIM), 17)); continue
		var r = (G.state.get("roster", {}) as Dictionary).get(who)
		var c: Dictionary = r["c"] if r is Dictionary and r.get("c") is Dictionary else {}
		var hp := "%d of %d" % [int(c.get("hp", 0)), Rules.max_hp(c)] if not c.is_empty() else "on the road with you"
		_left.add_child(UI.rich("%s\n%s" % [c.get("name", who.capitalize()), UI.col("Level %d, health %s" % [int(c.get("level", 1)), hp], UI.GREEN_DIM)], 17))
		_left.add_child(UI.button("SEND AWAY", send_off.bind(who), 160, "Goes back to where they came from. The bed is free again."))
	_right.add_child(UI.label("WHAT HOLDS THE PLACE", 17, UI.GREEN_DIM, "condb"))
	_right.add_child(UI.rich("The walls themselves: %d" % int(Homes.def(id).get("base", 0)), 17))
	for b in Homes.def(id)["order"]:
		var n := int(Homes.def(id)["builds"][b].get("def", 0))
		if n > 0 and Homes.has(id, b): _right.add_child(UI.rich("%s: %d" % [Homes.def(id)["builds"][b]["name"].replace("Hire a", "A"), n], 17))
	for c in Homes.residents(id): _right.add_child(UI.rich("%s: %d" % [c.get("name", "?"), 2 + int(c.get("level", 1)) / 2], 17))
	var wage := 0
	for b in ["guard1", "guard2"]:
		if s["up"].has(b): wage += int(Homes.def(id)["builds"][b]["wage"])
	if wage > 0: _right.add_child(UI.rich("\nWages: %d tokens a day. The lockers hold out for %d days." % [wage, Homes.in_store(id, "coin") / wage], 17))

func _log_tab() -> void:
	var l: Array = Homes.state(id)["log"]
	_left.add_child(UI.label("RAIDS", 17, UI.GREEN_DIM, "condb"))
	_left.add_child(UI.rich("Driven off: %d\nNot driven off: %d" % [int(Homes.state(id)["won"]), int(Homes.state(id)["lost"])], 17))
	_right.add_child(UI.label("THE HOUSE BOOK", 17, UI.GREEN_DIM, "condb"))
	for i in range(l.size() - 1, -1, -1): _right.add_child(UI.rich("%s  %s" % [UI.col("Day %d" % int(l[i][0]), UI.BRASS), l[i][1]], 17))
