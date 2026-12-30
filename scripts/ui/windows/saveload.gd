extends Control
## Save and load slots. arg: "save" | "load".
## Host `gs` is the GameScreen or, for loading from the title screen, the main menu (it only offers
## close_window() and `main`). Slots: quicksave (F5 / F9), autosave, slot01..slot12, plus any other
## save file found in the save folder.

const MANUAL := 12

var _gs
var _mode := "load"
var _in_game := false
var _blocked := ""                  # why saving is impossible right now ("" = possible)
var _rows: VBoxContainer
var _name: LineEdit = null          # save name (save mode only)
var _info: Label
var _ask: Control = null            # open confirmation box
var _yes: Button = null             # its buttons
var _no: Button = null
var _btn := {}                      # "<action>:<slot>" -> Button of the current list ("save", "load", "delete")

func open(gs, arg) -> void:
	_gs = gs
	_in_game = gs.get("map") != null
	_mode = "save" if (str(arg) == "save" and _in_game) else "load"
	var w := UI.make_window("SAVE GAME" if _mode == "save" else "LOAD GAME", Vector2(1180, 760), gs.close_window)
	add_child(w["root"])
	w["header"].add_child(UI.spacer(6, 0))
	w["header"].move_child(w["header"].get_child(w["header"].get_child_count() - 1), 0)
	if _in_game and gs.has_method("open_window"):
		var other := "load" if _mode == "save" else "save"
		w["header"].add_child(UI.button("GO TO LOAD" if _mode == "save" else "GO TO SAVE", func(): gs.open_window("saveload", other), 170))
		w["header"].move_child(w["header"].get_child(w["header"].get_child_count() - 1), 3)
	var v := UI.vbox(8)
	w["body"].add_child(v)
	if _mode == "save":
		_blocked = G.can_save()
		if _blocked != "":
			var no := UI.label(_blocked, 19, UI.RED)
			no.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(no)
		else:
			var h := UI.hbox(12)
			h.add_child(UI.label("NAME OF THE SAVE", 19, UI.GREEN_DIM, "condb"))
			_name = LineEdit.new()
			_name.max_length = 40
			_name.placeholder_text = _default_name()
			_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_name.context_menu_enabled = false
			h.add_child(_name)
			v.add_child(h)
	_info = UI.label("", 16, UI.GREEN_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	if _blocked != "": _info.visible = false
	elif _mode == "save": _say("Pick a slot. F5 writes the quicksave at any time outside combat; the autosave is written whenever you enter a place.")
	else: _say("F9 loads the quicksave. The autosave is written whenever you enter a place.")
	_rows = UI.vbox(6)
	v.add_child(UI.scroll(_rows))
	_refresh()

# ---------------------------------------------------------------- list
func _refresh() -> void:
	for c in _rows.get_children(): c.queue_free()
	_btn.clear()
	var found := {}
	for s in G.list_saves(): found[s["slot"]] = s["meta"]
	var slots: Array = ["quicksave", "autosave"]
	for i in MANUAL: slots.append("slot%02d" % (i + 1))
	for s in found:
		if not slots.has(s): slots.append(s)
	for s in slots: _rows.add_child(_row(s, found.get(s, {})))

func _row(slot: String, m: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.flat(Color(0.0, 0.08, 0.035, 0.6), UI.GREEN_DARK, 1, 8))
	var h := UI.hbox(14)
	p.add_child(h)
	var tag := UI.label(_slot_title(slot), 20, UI.BRASS, "condb")
	tag.custom_minimum_size.x = 112
	tag.clip_text = true
	h.add_child(tag)
	var mid := UI.vbox(1)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var used := not m.is_empty()
	if used:
		var l1 := UI.label(_label_of(slot, m), 19, UI.GREEN)
		l1.clip_text = true
		l1.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(l1)
		var parts: Array = ["%s, level %d" % [str(m.get("name", "?")), int(m.get("level", 1))], str(m.get("map", "?")), str(m.get("time", ""))]
		if m.has("play"): parts.append("played " + _dur(int(m["play"])))
		var l2 := UI.label("  |  ".join(parts), 15, UI.GREEN_DIM)
		l2.clip_text = true
		l2.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(l2)
		var when := UI.label(str(m.get("real", "")).substr(0, 16), 15, UI.GREEN_DIM)
		when.custom_minimum_size.x = 150
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		when.tooltip_text = "Saved on (real date and time)"
		when.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(when)
	else:
		var e := UI.label("- empty -" if slot != "autosave" else "- empty -   (written automatically)", 17, UI.GREEN_DARK.lightened(0.3))
		e.custom_minimum_size.y = 44
		e.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mid.add_child(e)
	var acts := UI.hbox(8)
	acts.custom_minimum_size.x = 232
	acts.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(acts)
	if _mode == "save":
		if _blocked == "" and slot != "autosave":
			_btn["save:" + slot] = UI.button("OVERWRITE" if used else "SAVE", _ask_save.bind(slot), 112)
			acts.add_child(_btn["save:" + slot])
	elif used:
		_btn["load:" + slot] = UI.button("LOAD", _ask_load.bind(slot), 112)
		acts.add_child(_btn["load:" + slot])
	if used:
		_btn["delete:" + slot] = UI.button("DELETE", _ask_delete.bind(slot), 112)
		acts.add_child(_btn["delete:" + slot])
	return p

func _slot_title(slot: String) -> String:
	if slot == "quicksave": return "QUICKSAVE"
	if slot == "autosave": return "AUTOSAVE"
	if slot.begins_with("slot") and slot.substr(4).is_valid_int(): return "SLOT %02d" % int(slot.substr(4))
	return slot.to_upper()

func _label_of(slot: String, m: Dictionary) -> String:
	var l := str(m.get("label", "")).strip_edges()
	if l != "": return l
	return {"quicksave": "Quicksave", "autosave": "Autosave"}.get(slot, "Unnamed save")

func _default_name() -> String:
	var mid := String(G.state.get("map", ""))
	var md: Dictionary = G.state["maps"].get(mid, {}).get("def", DB.map(mid)) if mid != "" else {}
	return "%s, %s" % [md.get("name", mid), G.time_text()]

func _dur(sec: int) -> String:
	if sec >= 3600: return "%d h %02d min" % [sec / 3600, (sec % 3600) / 60]
	return "%d min" % (sec / 60)

func _describe(slot: String, m: Dictionary) -> String:
	return "%s: \"%s\"\n%s, level %d, %s, %s" % [_slot_title(slot), _esc(_label_of(slot, m)), _esc(str(m.get("name", "?"))), int(m.get("level", 1)), _esc(str(m.get("map", "?"))), str(m.get("time", ""))]

func _esc(t: String) -> String: return t.replace("[", "[lb]")

func _say(text: String, color := UI.GREEN_DIM) -> void:
	_info.text = text
	_info.visible = true
	_info.add_theme_color_override("font_color", color)

# ---------------------------------------------------------------- actions
func _ask_save(slot: String) -> void:
	var m := G.save_info(slot)
	if m.is_empty(): _do_save(slot)
	else: _confirm("Overwrite this save?\n\n%s" % UI.col(_describe(slot, m), UI.AMBER), "OVERWRITE", _do_save.bind(slot))

func _do_save(slot: String) -> void:
	var label := _name.text.strip_edges() if _name != null else ""
	if label == "": label = "Quicksave" if slot == "quicksave" else _default_name()
	if G.save_game(slot, label):
		_say("Saved to %s: \"%s\"." % [_slot_title(slot), label], UI.GREEN)
	else:
		var why := G.can_save()
		_say(why if why != "" else "The game could not be saved: the save folder cannot be written.", UI.RED)
		Audio.sfx("ui_error")
	_refresh()

func _ask_load(slot: String) -> void:
	var m := G.save_info(slot)
	if m.is_empty():
		_say("%s cannot be read." % _slot_title(slot), UI.RED)
		Audio.sfx("ui_error")
		_refresh()
		return
	if _in_game: _confirm("Load this save?\n\n%s\n\nEverything since your last save will be lost." % UI.col(_describe(slot, m), UI.AMBER), "LOAD", _do_load.bind(slot))
	else: _do_load(slot)

func _do_load(slot: String) -> void:
	# main.load_slot() replaces the whole screen (and with it this window) when it succeeds.
	var r = _gs.main.load_slot(slot)
	if r is bool and r == false:
		_say("%s cannot be read. The file is damaged or from an incompatible build." % _slot_title(slot), UI.RED)
		Audio.sfx("ui_error")

func _ask_delete(slot: String) -> void:
	var m := G.save_info(slot)
	_confirm("Delete this save? This cannot be undone.\n\n%s" % UI.col(_describe(slot, m), UI.AMBER), "DELETE", _do_delete.bind(slot))

func _do_delete(slot: String) -> void:
	if G.delete_save(slot): _say("%s deleted." % _slot_title(slot))
	else: _say("%s could not be deleted." % _slot_title(slot), UI.RED)
	_refresh()

# ---------------------------------------------------------------- confirmation box
func _confirm(text: String, yes: String, cb: Callable) -> void:
	_close_ask()
	_ask = Control.new()
	_ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ask.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ask.add_child(cc)
	var fr := UI.frame(22)
	cc.add_child(fr)
	var v := UI.vbox(14)
	fr.add_child(v)
	var sc := UI.screen(18)
	var r := UI.rich(text, 18, true)
	r.custom_minimum_size.x = 560
	sc.add_child(r)
	v.add_child(sc)
	var hb := UI.hbox(14)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	_yes = UI.button(yes, _on_yes.bind(cb), 200)
	_no = UI.button("CANCEL", _close_ask, 200)
	hb.add_child(_yes)
	hb.add_child(_no)
	v.add_child(hb)
	add_child(_ask)

func _on_yes(cb: Callable) -> void:
	_close_ask()
	cb.call()

func _close_ask() -> void:
	if _ask != null:
		_ask.queue_free()
		_ask = null
		_yes = null
		_no = null
