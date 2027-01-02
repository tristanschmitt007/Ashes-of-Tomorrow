extends Control
## Companions window (key P, or `window('companions')` from a dialogue). A24.
## Left: who is with you and who is elsewhere. Middle: health, loyalty, orders, fall-back threshold, wait / follow,
## talk, send home, the personal quest and what they think of the factions. Right: what they wear and carry, and the
## exchange between their pack and yours.
## The rules live in scripts/world/ext/companions.gd (static part, reached with G.comp_lib()).
##
## Functions tests may call on the open window: select(id), set_order(order), set_flee(pct), toggle_wait(),
## talk(), dismiss() (twice: the first call arms the button), give(inst), take(inst), wear(inst), take_off(slot),
## open_pack(), buttons() -> Array of every Button that is visible now.

const SLOTS := [["weapon", "WEAPON"], ["weapon2", "SECOND WEAPON"], ["armor", "ARMOUR"], ["head", "HEAD"], ["back", "BACK"]]

var _gs = null
var _lib = null
var _sel := ""                  # id of the companion shown (party or roster)
var _one := false               # exchange moves one piece instead of the whole stack
var _armed := false             # the send-home button was pressed once
var _left: VBoxContainer
var _mid: VBoxContainer
var _right: VBoxContainer
var _msg: Label

# ---------------------------------------------------------------- opening
func open(gs, arg) -> void:
	_gs = gs
	_lib = G.comp_lib()
	var w := UI.make_window("COMPANIONS", Vector2(1500, 800), gs.close_window)
	add_child(w["root"])
	var v := UI.vbox(8)
	w["body"].add_child(v)
	var h := UI.hbox(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	_left = UI.vbox(6)
	_left.custom_minimum_size = Vector2(300, 0)
	h.add_child(UI.scroll(_left, Vector2(310, 0)))
	_mid = UI.vbox(8)
	var ms := UI.scroll(_mid, Vector2(560, 0))
	ms.size_flags_stretch_ratio = 1.25
	h.add_child(ms)
	_right = UI.vbox(8)
	h.add_child(UI.scroll(_right, Vector2(520, 0)))
	_msg = UI.label("", 15, UI.AMBER)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_msg)
	if arg is String and arg != "": _sel = arg
	if _char(_sel).is_empty():
		_sel = ""
		for c in _party():
			_sel = String(c.get("id", "")); break
		if _sel == "":
			for id in _lib.roster():
				_sel = String(id); break
	if not G.changed.is_connected(_on_changed): G.changed.connect(_on_changed)
	_refresh()

func on_close() -> void:
	if G.changed.is_connected(_on_changed): G.changed.disconnect(_on_changed)

func _exit_tree() -> void:
	if G.changed.is_connected(_on_changed): G.changed.disconnect(_on_changed)

var _dirty := false
func _on_changed() -> void:
	if _dirty: return
	_dirty = true
	_later.call_deferred()

func _later() -> void:
	_dirty = false
	if is_inside_tree() and not is_queued_for_deletion(): _refresh()

# ---------------------------------------------------------------- data
func _party() -> Array:
	var out: Array = []
	for c in G.state.get("companions", []):
		if c is Dictionary and String(c.get("id", "")) != "": out.append(c)
	return out

func _in_party(id: String) -> bool:
	return id != "" and not (_lib.find(id) as Dictionary).is_empty()

func _char(id: String) -> Dictionary:
	if id == "": return {}
	return _lib.known(id)

func _roster_entry(id: String) -> Dictionary:
	var r = _lib.roster().get(id)
	return r if r is Dictionary else {}

func _actor(id: String):
	var mv = G.mapview
	if mv == null or not is_instance_valid(mv): return null
	return mv.actor_by_id(id)

func _where(id: String) -> String:
	## One line on where somebody is who is not following right now.
	var c := _char(id)
	if _in_party(id):
		if _lib.is_waiting(c):
			var wm := String(c["wait"].get("map", ""))
			return "waiting here" if wm == String(G.state.get("map", "")) else "waiting at %s" % _lib.map_name(wm)
		return "with you" if int(c.get("hp", 1)) > 0 else "down"
	var r := _roster_entry(id)
	match String(r.get("state", "")):
		"home": return "at %s" % String(_lib.home_of(c).get("name", "home"))
		"dead": return "dead"
		"betrayed": return "gone, with a grudge"
		"left":
			return "stayed in %s" % _lib.map_name(String(r.get("map", ""))) if _lib.stays(r) else "gone for good"
	return ""

func _say(text: String) -> void:
	_msg.text = text

func _clear(box: Control) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()

func _head(text: String) -> Label:
	return UI.label(text, 15, UI.GREEN_DIM, "condb")

func _toggle(text: String, on: bool, cb: Callable, tip := "", min_w := 0) -> Button:
	var b := UI.button(("> " + text) if on else text, cb, min_w, tip)
	b.add_theme_font_size_override("font_size", 15)
	if on:
		b.add_theme_color_override("font_color", UI.AMBER)
		b.add_theme_color_override("font_hover_color", UI.AMBER)
	return b

# ---------------------------------------------------------------- drawing
func _refresh() -> void:
	if _left == null: return
	if _sel != "" and _char(_sel).is_empty(): _sel = ""
	if _sel == "":
		for c in _party():
			_sel = String(c.get("id", "")); break
	_draw_left()
	_draw_mid()
	_draw_right()

func _draw_left() -> void:
	_clear(_left)
	var party := _party()
	_left.add_child(_head("WITH YOU  %d / %d" % [party.filter(func(o): return String(o.get("guest", "")) == "").size(), int(_lib.MAX_PARTY)]))
	if party.is_empty():
		var l := UI.label("Nobody walks with you.", 16, UI.GREEN_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_left.add_child(l)
	for c in party: _left.add_child(_card(c))
	var others: Array = []
	for id in _lib.roster():
		if not _char(String(id)).is_empty(): others.append(String(id))
	if not others.is_empty():
		_left.add_child(UI.spacer(0, 10))
		_left.add_child(_head("ELSEWHERE"))
		for id in others: _left.add_child(_card(_char(id)))
	_left.add_child(UI.spacer(0, 10))
	var hint := UI.label("You can lead two companions. Anyone you send home keeps their pack and can be asked again there.", 14, UI.GREEN_DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left.add_child(hint)

func _card(c: Dictionary) -> Button:
	var id := String(c.get("id", ""))
	var hp := "%d/%d" % [maxi(0, int(c.get("hp", 0))), Rules.max_hp(c)]
	var line2 := _where(id)
	if _in_party(id) and not _lib.is_waiting(c): line2 = "%s   HP %s" % [_order_label(_lib.order_of(c)), hp]
	var b := UI.screen_button("%s%s\n   %s" % ["> " if id == _sel else "  ", String(c.get("name", id)), line2], select.bind(id), 17)
	b.custom_minimum_size = Vector2(290, 52)
	if id == _sel: b.add_theme_color_override("font_color", UI.AMBER)
	elif not _in_party(id): b.add_theme_color_override("font_color", UI.GREEN_DIM)
	return b

func _order_label(o: String) -> String:
	for e in _lib.ORDERS:
		if e[0] == o: return String(e[1])
	return o.to_upper()

func _draw_mid() -> void:
	_clear(_mid)
	var c := _char(_sel)
	if c.is_empty():
		var t := UI.rich(UI.col("No companions.\n\nPeople who might walk with you are out there: a surgeon at an empty clinic, a man who watches a road, a machine that is still on duty, a dog that will not leave a rock fall. Talk to them.", UI.GREEN_DIM), 17)
		_mid.add_child(t)
		return
	var id := _sel
	var m: Dictionary = _lib.meta(id)
	var inp := _in_party(id)
	# --- who
	var top := UI.hbox(12)
	var pf := UI.inset(6)
	var tex = DB.tex("portraits/%s.png" % String(c.get("portrait", "")))
	pf.add_child(UI.icon_rect(tex, 108))
	top.add_child(pf)
	var tv := UI.vbox(3)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(c.get("name", id)), 24, UI.BRASS, "condb"))
	tv.add_child(UI.label("Level %d   %s" % [int(c.get("level", 1)), _where(id)], 15, UI.GREEN_DIM))
	var mh := Rules.max_hp(c)
	var hb := UI.hbox(8)
	hb.add_child(UI.label("HEALTH  %d / %d" % [maxi(0, int(c.get("hp", 0))), mh], 15))
	var hbar := UI.bar(Color("c8402c"), Vector2(170, 10))
	hbar.max_value = mh; hbar.value = clampi(int(c.get("hp", 0)), 0, mh)
	hbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(hbar)
	tv.add_child(hb)
	var guest: String = String(c.get("guest", ""))      # somebody who is only being brought to a place (ext/longroad.gd)
	var loy := int(c.get("loyalty", 50))
	var lb := UI.hbox(8)
	lb.add_child(UI.label("LOYALTY %3d  %s" % [loy, String(_lib.loyalty_word(loy))], 15, UI.RED if loy <= 25 else UI.GREEN))
	var lbar := UI.bar(UI.AMBER if loy > 25 else UI.RED, Vector2(170, 10))
	lbar.max_value = 100; lbar.value = loy
	lbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lb.add_child(lbar)
	if guest == "": tv.add_child(lb)
	else: tv.add_child(UI.label("You are bringing them along.", 15, UI.AMBER))
	top.add_child(tv)
	_mid.add_child(top)
	if String(c.get("desc", DB.actors.get(id, {}).get("desc", ""))) != "":
		_mid.add_child(UI.rich(UI.col(String(c.get("desc", DB.actors.get(id, {}).get("desc", ""))), UI.GREEN_DIM), 15))
	if String(m.get("ability_text", "")) != "":
		_mid.add_child(UI.rich(String(m["ability_text"]), 15))
	if not inp:
		var r := _roster_entry(id)
		var txt := "%s is %s." % [String(c.get("name", id)), _where(id)]
		if String(r.get("state", "")) == "home": txt += " Go there and ask, and they will walk with you again."
		_mid.add_child(UI.rich(UI.col(txt, UI.AMBER), 16))
		_quest_block(m)
		return
	if guest != "":
		_mid.add_child(UI.rich(UI.col("Does not fight, takes no orders and does not count as one of your two. In a fight they run and hide: keep yourself between them and the trouble. If they die, the matter is lost.", UI.GREEN_DIM), 15))
		_mid.add_child(_head("ON THE ROAD"))
		var gr := UI.hbox(6)
		gr.add_child(UI.button("FOLLOW ME" if _lib.is_waiting(c) else "WAIT HERE", toggle_wait, 150, "They stay where they stand until you come back for them."))
		var gt := UI.button("TALK", talk, 110, "Speak with %s." % String(c.get("name", id)))
		gt.disabled = _actor(id) == null
		gr.add_child(gt)
		_mid.add_child(gr)
		_quest_block({"quest": guest, "name_of": "guest"})
		return
	# --- orders
	_mid.add_child(_head("ORDERS IN A FIGHT"))
	var cur: String = _lib.order_of(c)
	var orow := HFlowContainer.new()
	orow.add_theme_constant_override("h_separation", 6)
	orow.add_theme_constant_override("v_separation", 6)
	var desc := ""
	for e in _lib.ORDERS:
		orow.add_child(_toggle(String(e[1]), e[0] == cur, set_order.bind(String(e[0])), String(e[2])))
		if e[0] == cur: desc = String(e[2])
	_mid.add_child(orow)
	var dl := UI.label(desc, 15, UI.GREEN_DIM)
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mid.add_child(dl)
	_mid.add_child(_head("FALLS BACK WHEN HEALTH IS"))
	var frow := UI.hbox(6)
	var fl: int = int(c.get("flee", 0))
	for e in _lib.FLEE:
		frow.add_child(_toggle(String(e[1]), int(e[0]) == fl, set_flee.bind(int(e[0])), "Below this share of health the companion breaks off, treats the wound if there is something to treat it with, and keeps away."))
	_mid.add_child(frow)
	if _lib.flee_of(c) > fl:
		_mid.add_child(UI.label("Loyalty is low: will not risk more than this for you, whatever you order.", 14, UI.RED))
	# --- actions
	_mid.add_child(_head("ON THE ROAD"))
	var arow := UI.hbox(6)
	var waiting: bool = _lib.is_waiting(c)
	arow.add_child(UI.button("FOLLOW ME" if waiting else "WAIT HERE", toggle_wait, 150, "A companion who waits stays where they stand until you come back for them. They still count as one of your two."))
	var tb := UI.button("TALK", talk, 110, "Speak with %s." % String(c.get("name", id)))
	tb.disabled = _actor(id) == null
	arow.add_child(tb)
	var home: Dictionary = _lib.home_of(c)
	var db := UI.button("REALLY SEND HOME?" if _armed else "SEND HOME", dismiss, 190, "%s leaves your group and goes to %s. You can ask again there." % [String(c.get("name", id)), String(home.get("name", "home"))])
	if _armed: db.add_theme_color_override("font_color", UI.RED)
	arow.add_child(db)
	_mid.add_child(arow)
	_house_row(c, id)
	_quest_block(m)
	# --- opinions
	var ops: Dictionary = m.get("opinions", {})
	var seen: Dictionary = c.get("seen", {}) if c.get("seen") is Dictionary else {}
	var lines: Array = []
	for f in ops:
		if seen.has("op_" + String(f)):
			lines.append("%s\n%s" % [UI.col(String(DB.factions.get(f, {}).get("name", f)).to_upper(), UI.GREEN_DIM), String(ops[f])])
	if not lines.is_empty():
		_mid.add_child(_head("HAS SAID ABOUT"))
		_mid.add_child(UI.rich("\n".join(lines), 15))

## A home of the player's (scripts/systems/homes.gd): whoever has a bed there goes there instead of where they came from.
func _house_row(c: Dictionary, id: String) -> void:
	var hl = G._homes()
	if hl.mine().is_empty(): return
	var row := UI.hbox(6)
	var bed: Array = hl.bed_of(id)
	for h in hl.mine():
		if not bed.is_empty() and bed[0] == h: row.add_child(UI.label("Has a bed at %s." % hl.def(h)["name"], 15, UI.GREEN_DIM)); continue
		if not bed.is_empty(): continue
		var b := UI.button("SEND TO %s" % String(hl.def(h)["name"]).to_upper(), lodge.bind(h), 300, "%s leaves your group and lives there from now on: a bed, a fire, and two hands more when somebody comes to the gate." % String(c.get("name", id)))
		if hl.free_bed(h) == "": b.disabled = true; b.tooltip_text = "No free bed there. Build one (house book)."
		row.add_child(b)
	_mid.add_child(row)
func lodge(h: String) -> bool:
	if not _in_party(_sel) or not G._homes().lodge(_sel, h): return false
	var nm := String(_char(_sel).get("name", ""))
	G.remove_companion(_sel)
	_say("%s moves in at %s." % [nm, G._homes().def(h)["name"]])
	_refresh()
	return true

func _quest_block(m: Dictionary) -> void:
	var qid := String(m.get("quest", ""))
	if qid == "" or G.quest(qid) <= 0: return
	var q: Dictionary = G.state["quests"].get(qid, {})
	var qd: Dictionary = DB.quests.get(qid, {})
	_mid.add_child(_head("PERSONAL MATTER" if not m.has("name_of") else "THE MATTER"))
	var st := "done" if q.get("done", false) else ("failed" if q.get("failed", false) else "open")
	var txt := "%s  %s" % [UI.col(String(qd.get("name", qid)), UI.BRASS), UI.col("(%s)" % st, UI.GREEN_DIM)]
	var lg: Array = q.get("log", [])
	if not lg.is_empty(): txt += "\n" + String((lg[-1] as Dictionary).get("text", ""))
	_mid.add_child(UI.rich(txt, 15))

func _draw_right() -> void:
	_clear(_right)
	var c := _char(_sel)
	if c.is_empty() or not _in_party(_sel):
		if not c.is_empty():
			var l := UI.label("Their pack is with them.", 15, UI.GREEN_DIM)
			_right.add_child(l)
		return
	var here: bool = _lib.here(_sel) and (not _lib.is_waiting(c) or String(c["wait"].get("map", "")) == String(G.state.get("map", "")))
	_right.add_child(_head("WEARS AND CARRIES"))
	if c.get("no_gear", false):
		var nat: Dictionary = c.get("natural", DB.actors.get(String(c.get("tpl", _sel)), {}).get("natural", {}))
		var nl := UI.label("Uses no weapons or armour.%s" % ((" Attack: %s, %d to %d damage." % [String(nat.get("name", "natural")), int(nat.get("dmg", [1, 2])[0]), int(nat.get("dmg", [1, 2])[1])]) if not nat.is_empty() else ""), 15)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right.add_child(nl)
	else:
		for s in SLOTS:
			var it = (c.get("eq", {}) as Dictionary).get(s[0])
			if s[0] == "weapon2" and not (it is Dictionary): continue
			var row := UI.hbox(6)
			var sl := UI.label(String(s[1]), 14, UI.GREEN_DIM)
			sl.custom_minimum_size = Vector2(130, 0)
			row.add_child(sl)
			if it is Dictionary:
				var nm := UI.label(_item_text(it), 15)
				nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				nm.clip_text = true
				nm.tooltip_text = UI.item_tooltip(it)
				nm.mouse_filter = Control.MOUSE_FILTER_STOP
				row.add_child(nm)
				var ub := UI.button("TAKE OFF", take_off.bind(String(s[0])), 100, "Back into %s's pack." % String(c.get("name", "")))
				ub.add_theme_font_size_override("font_size", 13)
				ub.disabled = not here
				row.add_child(ub)
			else:
				row.add_child(UI.label("nothing", 15, UI.GREEN_DARK.lightened(0.2)))
			_right.add_child(row)
	var orow := UI.hbox(6)
	orow.add_child(_toggle("ONE PIECE" if _one else "WHOLE STACK", false, _flip_one, "How much one press of GIVE or TAKE moves.", 150))
	orow.add_child(UI.button("FULL INVENTORY", open_pack, 170, "Open the inventory window on %s." % String(c.get("name", ""))))
	_right.add_child(orow)
	if not here:
		var wl := UI.label("%s is not at your side. Nothing can change hands." % String(c.get("name", "")), 15, UI.AMBER)
		wl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right.add_child(wl)
	_right.add_child(_head("%s CARRIES   %.1f / %.0f kg" % [String(c.get("name", "")).to_upper(), Rules.inv_weight(c), Rules.carry_cap(c)]))
	var theirs: Array = c.get("inv", [])
	if theirs.is_empty(): _right.add_child(UI.label("An empty pack.", 15, UI.GREEN_DIM))
	for it in theirs:
		if it is Dictionary: _right.add_child(_item_row(it, true, here, c))
	_right.add_child(UI.spacer(0, 6))
	_right.add_child(_head("YOU CARRY   %.1f / %.0f kg" % [Rules.inv_weight(G.player), Rules.carry_cap(G.player)]))
	var mine: Array = G.player.get("inv", [])
	if mine.is_empty(): _right.add_child(UI.label("An empty pack.", 15, UI.GREEN_DIM))
	for it in mine:
		if it is Dictionary: _right.add_child(_item_row(it, false, here, c))

func _item_text(it: Dictionary) -> String:
	var n := int(it.get("n", 1))
	return "%s%s" % [DB.item_name(it), (" x%d" % n) if n > 1 else ""]

func _item_row(it: Dictionary, theirs: bool, here: bool, c: Dictionary) -> Control:
	var row := UI.hbox(6)
	var nm := UI.label(_item_text(it), 15)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	nm.tooltip_text = UI.item_tooltip(it)
	nm.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(nm)
	if theirs:
		if G.slot_for(it) != "" and not c.get("no_gear", false):
			var eb := UI.button("WEAR", wear.bind(it), 70, "%s puts it on or takes it in hand." % String(c.get("name", "")))
			eb.add_theme_font_size_override("font_size", 13)
			eb.disabled = not here
			row.add_child(eb)
		var tb := UI.button("TAKE", take.bind(it), 70)
		tb.add_theme_font_size_override("font_size", 13)
		tb.disabled = not here or _is_quest(it)
		row.add_child(tb)
	else:
		var gb := UI.button("GIVE", give.bind(it), 70)
		gb.add_theme_font_size_override("font_size", 13)
		gb.disabled = not here or _is_quest(it)
		row.add_child(gb)
	return row

func _is_quest(it: Dictionary) -> bool:
	return String(DB.item(String(it.get("id", ""))).get("type", "")) == "quest"

# ---------------------------------------------------------------- actions
func select(id: String) -> void:
	if _char(id).is_empty(): return
	_sel = id
	_armed = false
	_say("")
	_refresh()

func set_order(order: String) -> void:
	if not _in_party(_sel): return
	_armed = false
	_lib.set_order(_sel, order)
	_say("%s: %s." % [String(_char(_sel).get("name", "")), _order_label(order).to_lower()])
	_refresh()

func set_flee(pct: int) -> void:
	if not _in_party(_sel): return
	_armed = false
	_lib.set_flee(_sel, pct)
	_refresh()

func toggle_wait() -> void:
	if not _in_party(_sel): return
	_armed = false
	var c := _char(_sel)
	var was: bool = _lib.is_waiting(c)
	var ok: bool = _lib.set_wait(_sel, not was)
	if not ok: _say("That is not possible here." if not was else "%s is waiting somewhere else. Go there." % String(c.get("name", "")))
	else: _say("%s %s." % [String(c.get("name", "")), "follows you again" if was else "waits here"])
	_refresh()

func talk() -> void:
	var a = _actor(_sel)
	if a == null:
		_say("%s is not here." % String(_char(_sel).get("name", "They")))
		return
	var dlg := String(a.c.get("dialogue", ""))
	if dlg == "" or not DB.dialogues.has(dlg):
		_say("%s has nothing to say." % String(a.c.get("name", "")))
		return
	_gs.close_window()
	G.request.emit("dialogue", {"id": dlg, "actor": a})

func dismiss() -> void:
	if not _in_party(_sel): return
	if not _armed:
		_armed = true
		_refresh()
		return
	_armed = false
	var nm := String(_char(_sel).get("name", ""))
	G.remove_companion(_sel)
	_say("%s has gone home." % nm)
	_refresh()

func open_pack() -> void:
	if not _in_party(_sel): return
	_gs.open_window("inventory", _sel)

func _flip_one() -> void:
	_one = not _one
	_refresh()

func _move(from_c: Dictionary, to_c: Dictionary, it: Dictionary) -> bool:
	## Hands an item (the whole stack, or one piece) from one pack to the other. False with a message when it cannot be.
	var inv: Array = from_c.get("inv", [])
	if not inv.has(it): return false
	if _is_quest(it):
		_say("That stays with its owner.")
		return false
	var have := int(it.get("n", 1))
	var n := 1 if _one else have
	var unit := float(DB.item(String(it.get("id", ""))).get("weight", 0.0))
	var room := Rules.carry_cap(to_c) - Rules.inv_weight(to_c)
	if unit > 0.0 and unit * n > room + 0.001:
		n = int(floor((room + 0.001) / unit))
		if n <= 0:
			_say("%s cannot carry more." % ("You" if to_c == G.player else String(to_c.get("name", "They"))))
			return false
	var part := it
	if n < have:
		part = it.duplicate(true)
		part["n"] = n
		it["n"] = have - n
	else:
		inv.erase(it)
	G.add_item(to_c, part)
	Audio.sfx("pickup")
	G.changed.emit()
	return true

func give(it: Dictionary) -> bool:
	var c := _char(_sel)
	if not _in_party(_sel) or not _lib.here(_sel): return false
	_armed = false
	var ok := _move(G.player, c, it)
	if ok: _say("%s takes the %s." % [String(c.get("name", "")), DB.item_name(it)])
	_refresh()
	return ok

func take(it: Dictionary) -> bool:
	var c := _char(_sel)
	if not _in_party(_sel) or not _lib.here(_sel): return false
	_armed = false
	var ok := _move(c, G.player, it)
	if ok: _say("You take the %s." % DB.item_name(it))
	_refresh()
	return ok

func wear(it: Dictionary) -> bool:
	var c := _char(_sel)
	if not _in_party(_sel) or not (c.get("inv", []) as Array).has(it): return false
	_armed = false
	var nm := DB.item_name(it)
	var ok: bool = G.equip(c, it)
	_say(("%s now uses the %s." if ok else "%s cannot use the %s.") % [String(c.get("name", "")), nm])
	var a = _actor(_sel)
	if ok and a != null and a.has_method("rebuild"): a.rebuild()
	_refresh()
	return ok

func take_off(slot: String) -> void:
	var c := _char(_sel)
	if not _in_party(_sel) or not ((c.get("eq", {}) as Dictionary).get(slot) is Dictionary): return
	_armed = false
	G.unequip(c, slot)
	var a = _actor(_sel)
	if a != null and a.has_method("rebuild"): a.rebuild()
	_refresh()

func buttons() -> Array:
	var out: Array = []
	var todo: Array = [self]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is Button and (n as Button).is_visible_in_tree(): out.append(n)
		for ch in n.get_children(): todo.append(ch)
	return out
