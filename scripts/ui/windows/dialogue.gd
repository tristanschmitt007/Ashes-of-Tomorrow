extends Control
## Branching dialogue. arg: {id, actor (Actor, optional), prop (Dictionary, optional)}
## Format: docs/ARCHITECTURE.md, section Dialogue.

var _gs
var _dlg: Dictionary
var _id := ""
var _actor = null
var _text: RichTextLabel
var _opts: VBoxContainer
var _portrait: TextureRect
var _name: Label
var _cur: Array = []
var _node_id := ""
var _history := ""

func open(gs, arg) -> void:
	_gs = gs
	_id = arg["id"]
	_dlg = DB.dialogues.get(_id, {})
	_actor = arg.get("actor")
	G.ctx = {"actor": _actor.c if _actor != null else {}, "prop": arg.get("prop", {})}
	var dim := ColorRect.new(); dim.color = Color(0, 0, 0, 0.35); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var fr := UI.frame(22)
	fr.anchor_left = 0.5; fr.anchor_right = 0.5; fr.anchor_top = 1.0; fr.anchor_bottom = 1.0
	fr.offset_left = -620; fr.offset_right = 620; fr.offset_top = -560; fr.offset_bottom = -20
	add_child(fr)
	var h := UI.hbox(16)
	fr.add_child(h)
	var left := UI.vbox(8)
	left.custom_minimum_size = Vector2(216, 0)
	var ps := UI.screen(10)
	_portrait = UI.icon_rect(null, 192)
	ps.add_child(_portrait)
	left.add_child(ps)
	_name = UI.label("", 22, UI.BRASS, "condb")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_name)
	h.add_child(left)
	var right := UI.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ts := UI.screen(16)
	ts.custom_minimum_size = Vector2(0, 230)
	ts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text = UI.rich("", 19, false)
	_text.scroll_following = true
	ts.add_child(_text)
	right.add_child(ts)
	var os := UI.screen(10)
	os.custom_minimum_size = Vector2(0, 220)
	_opts = UI.vbox(1)
	os.add_child(UI.scroll(_opts))
	right.add_child(os)
	h.add_child(right)
	var who: String = _dlg.get("name", _actor.c.get("name", "") if _actor != null else arg.get("prop", {}).get("name", ""))
	_name.text = who
	var por: String = _dlg.get("portrait", _actor.c.get("portrait", "") if _actor != null else "computer")
	_portrait.texture = DB.tex("portraits/%s.png" % por)
	var start := "start"
	var st = _dlg.get("start", "start")
	if st is Array:
		for e in st:
			if G.eval(e.get("if", "")):
				start = e["to"]; break
	elif st is String: start = st
	_goto(start)

func _node_text(n: Dictionary) -> String:
	var t = n.get("text", "")
	if t is Array:
		for e in t:
			if e is String: return e
			if G.eval(e.get("if", "")): return e.get("text", "")
		return ""
	return String(t)

func _goto(node_id: String) -> void:
	if node_id == "end" or node_id == "":
		_gs.close_window(); return
	if node_id == "barter":
		var a = _actor
		_gs.close_window()
		_gs.open_window("barter", {"actor": a})
		return
	var nodes: Dictionary = _dlg.get("nodes", {})
	if not nodes.has(node_id):
		push_error("Dialogue %s: missing node %s" % [_id, node_id])
		_gs.close_window(); return
	_node_id = node_id
	var n: Dictionary = nodes[node_id]
	G.run(n.get("do"))
	if _gs.window != self: return           # an effect replaced this window
	var txt := G.fmt(_node_text(n))
	if n.has("portrait"): _portrait.texture = DB.tex("portraits/%s.png" % n["portrait"])
	var sp: String = n.get("speaker", _name.text)
	_history += ("\n\n" if _history != "" else "") + ((UI.col(sp.to_upper() + ":", UI.BRASS) + " ") if sp != "" else "") + txt
	_text.text = _history
	G.type_out(_text)                        # settings: text speed (types the new lines out)
	if n.has("goto"):
		_goto(n["goto"]); return
	for c in _opts.get_children(): c.queue_free()
	_cur = []
	var dumb: bool = G.attr("INT") <= 3
	var has_dumb := false
	for o in n.get("options", []):
		if o.get("dumb", false): has_dumb = true
	var i := 0
	var idx := -1
	for o in n.get("options", []):
		idx += 1
		if o.get("dumb", false) and not dumb: continue
		if dumb and has_dumb and not o.get("dumb", false) and not o.get("any", false): continue
		if o.has("if") and not G.eval(o["if"]): continue
		if o.get("once", false) and G.flag("dlg_%s_%s_%d" % [_id, node_id, idx]): continue
		var ok := true
		var tag := ""
		if o.has("skill"):
			var need := int(o["skill"][1])
			tag = "[%s %d] " % [DB.skills.get(o["skill"][0], {}).get("name", o["skill"][0]), need]
			ok = G.skill(o["skill"][0]) >= need or o.has("fail")
		if o.has("attr"):
			tag = "[%s %d] " % [DB.attrs.get(o["attr"][0], {}).get("name", o["attr"][0]), int(o["attr"][1])]
			ok = G.attr(o["attr"][0]) >= int(o["attr"][1]) or o.has("fail")
		if o.has("cost"):
			tag += "[%d tokens] " % int(o["cost"])
			ok = ok and G.money() >= int(o["cost"])
		if o.has("tag"): tag = "[%s] " % o["tag"] + tag
		i += 1
		var b := UI.screen_button("%d. %s%s" % [i, tag, G.fmt(o.get("text", "..."))], _choose.bind(o, idx), 17)
		b.disabled = not ok
		if tag != "" and ok: b.add_theme_color_override("font_color", Color("ffd24a"))
		_opts.add_child(b)
		_cur.append([o, idx, ok])
	if _cur.is_empty():
		var b := UI.screen_button("1. [End]", func(): _gs.close_window(), 17)
		_opts.add_child(b)
		_cur.append([{"to": "end"}, -1, true])

func _choose(o: Dictionary, idx: int) -> void:
	_history += "\n\n" + UI.col("> " + G.fmt(o.get("text", "")), UI.GREEN_DIM)
	if o.get("once", false): G.state["flags"]["dlg_%s_%s_%d" % [_id, _node_id, idx]] = true
	var passed := true
	if o.has("skill"): passed = G.skill(o["skill"][0]) >= int(o["skill"][1])
	if o.has("attr"): passed = passed and G.attr(o["attr"][0]) >= int(o["attr"][1])
	if o.has("cost"): G.pay(int(o["cost"]))
	if not passed:
		G.run(o.get("fail_do"))
		_goto(o.get("fail", "end"))
		return
	if o.has("skill") or o.has("attr"):
		var key := "chk_%s_%s_%d" % [_id, _node_id, idx]
		if not G.flag(key):
			G.state["flags"][key] = true
			G.add_xp(int(o["skill"][1]) / 2 if o.has("skill") else 15)
	G.run(o.get("do"))
	if _gs.window != self: return
	_goto(o.get("to", "end"))

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo: return
	var k: int = ev.keycode - KEY_1
	if k >= 0 and k < _cur.size() and _cur[k][2]:
		get_viewport().set_input_as_handled()
		Audio.sfx("ui_click")
		_choose(_cur[k][0], _cur[k][1])
