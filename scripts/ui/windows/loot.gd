extends Control
## Container / corpse looting. arg: {name, inv (Array, edited in place)}
var _gs
var _arg: Dictionary
var _left: VBoxContainer
var _right: VBoxContainer
var _wt: Label

func open(gs, arg) -> void:
	_gs = gs; _arg = arg
	var w := UI.make_window(String(arg.get("name", "Container")).to_upper(), Vector2(900, 560), gs.close_window)
	add_child(w["root"])
	var h := UI.hbox(18)
	w["body"].add_child(h)
	var lv := UI.vbox(6); lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.add_child(UI.label("CONTENTS", 18, UI.GREEN_DIM, "condb"))
	_left = UI.vbox(2)
	lv.add_child(UI.scroll(_left))
	h.add_child(lv)
	var rv := UI.vbox(6); rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wt = UI.label("", 18, UI.GREEN_DIM, "condb")
	rv.add_child(_wt)
	_right = UI.vbox(2)
	rv.add_child(UI.scroll(_right))
	h.add_child(rv)
	w["header"].add_child(UI.button("TAKE ALL", _take_all, 130))
	w["header"].move_child(w["header"].get_child(w["header"].get_child_count() - 1), 2)
	_refresh()

func _row(it: Dictionary, cb: Callable) -> Control:
	var b := UI.screen_button("", cb, 16)
	var n := int(it.get("n", 1))
	b.text = "%s%s" % [DB.item_name(it), (" x%d" % n) if n > 1 else ""]
	b.add_theme_color_override("font_color", Rules.RARITY_COLOR.get(Rules.item_rarity(it), UI.GREEN).lerp(UI.GREEN, 0.25))
	b.icon = DB.icon(it["id"]); b.expand_icon = true
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_constant_override("icon_max_width", 32)
	b.tooltip_text = UI.item_tooltip(it)
	return b

func _refresh() -> void:
	for c in _left.get_children(): c.queue_free()
	for c in _right.get_children(): c.queue_free()
	var inv: Array = _arg["inv"]
	if inv.is_empty(): _left.add_child(UI.label("(empty)", 16, UI.GREEN_DARK.lightened(0.2)))
	for it in inv: _left.add_child(_row(it, _take.bind(it)))
	for it in G.player["inv"]: _right.add_child(_row(it, _put.bind(it)))
	_wt.text = "YOUR PACK   %.1f / %.0f kg" % [Rules.inv_weight(G.player), Rules.carry_cap(G.player)]

func _take(it: Dictionary) -> void:
	_arg["inv"].erase(it)
	G.add_item(G.player, it)
	Audio.sfx("coins" if it["id"] == "coin" else "pickup")
	_refresh()

func _put(it: Dictionary) -> void:
	if DB.item(it["id"]).get("type", "") == "quest":
		# A38 fix: the row was a button that did nothing at all; now it says why.
		Audio.sfx("ui_error")
		G.say("%s stays with you. It is not something to leave in a box." % String(DB.item(it["id"]).get("name", "That")), "bad")
		return
	G.player["inv"].erase(it)
	_arg["inv"].append(it)
	Audio.sfx("pickup")
	G.changed.emit()
	_refresh()

func _take_all() -> void:
	for it in _arg["inv"].duplicate():
		_arg["inv"].erase(it)
		G.add_item(G.player, it)
	Audio.sfx("pickup")
	_gs.close_window()
