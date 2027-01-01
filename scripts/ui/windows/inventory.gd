extends Control
## Inventory window (key I, INV button). arg: null, a party member id ("mara_voss") or {"c": character dict}.
## The static functions at the top are the item logic (also used by tests/t_inventory.gd and barter.gd);
## the inner classes Row / Slot / ListDrop / PartyBtn carry the drag and drop.

const FILTERS := [["all", "ALL"], ["weapon", "WEAPONS"], ["armor", "ARMOUR"], ["aid", "AID"], ["ammo", "AMMO"], ["misc", "MISC"], ["quest", "QUEST"]]
const SORTS := ["type", "name", "weight", "value", "rarity"]
const SLOTS := [["weapon", "WEAPON 1 (ACTIVE)"], ["weapon2", "WEAPON 2"], ["armor", "ARMOUR"], ["head", "HEAD"], ["back", "BACK"]]
const CAT_ORDER := ["weapon", "armor", "aid", "ammo", "misc", "quest"]
const LOWER_BETTER := ["ap_move", "ap_aimed", "bright_penalty", "hunger_pct", "thirst_pct", "wear_pct", "taken_pct"]
const DTYPES := [["normal", "Physical"], ["blunt", "Blunt"], ["fire", "Fire"], ["energy", "Energy"], ["electric", "Electric"], ["poison", "Poison"],
	["explosive", "Blast"], ["cold", "Cold"], ["psychic", "Psychic"]]
const GOOD := Color("a6ff4a")
const BAD := Color("ff5a48")

# ================================================================ item logic (static)
static func category(inst: Dictionary) -> String:
	var d: Dictionary = DB.item(inst["id"])
	var t := String(d.get("type", "misc"))
	if t == "quest": return "quest"
	if d.has("weapon") or t == "weapon": return "weapon"
	if d.has("armor") or t == "armor": return "armor"
	if t == "ammo": return "ammo"
	if ["med", "food", "drink", "mutagen"].has(t): return "aid"
	return "misc"

static func unit_weight(inst: Dictionary) -> float:
	return float(DB.item(inst["id"]).get("weight", 0.0))

static func is_quest(inst: Dictionary) -> bool:
	return String(DB.item(inst["id"]).get("type", "")) == "quest"

static func is_usable(inst: Dictionary) -> bool:
	return not (DB.item(inst["id"]).get("use", {}) as Dictionary).is_empty()

static func is_readable(inst: Dictionary) -> bool:
	return DB.item(inst["id"]).has("text") and not is_usable(inst)

static func index_of(arr: Array, inst: Dictionary) -> int:
	## Position of this very instance (identity, not equal content).
	for i in arr.size():
		if is_same(arr[i], inst): return i
	return -1

static func equipped_slot(c: Dictionary, inst: Dictionary) -> String:
	var eq: Dictionary = c.get("eq", {})
	for s in eq:
		if eq[s] is Dictionary and is_same(eq[s], inst): return s
	return ""

static func take(inv: Array, inst: Dictionary, n := -1) -> Dictionary:
	## Removes n units (default: the whole stack) of an instance from an inventory array and returns them as an
	## instance ({} when the instance is not in the array).
	var have := int(inst.get("n", 1))
	if n < 0 or n > have: n = have
	var idx := index_of(inv, inst)
	if idx < 0 or n <= 0: return {}
	if n >= have:
		inv.remove_at(idx)
		return inst
	inst["n"] = have - n
	var part: Dictionary = inst.duplicate(true)
	part["n"] = n
	if part.has("uid"): part["uid"] = G.new_uid()
	return part

static func transfer(from_c: Dictionary, to_c: Dictionary, inst: Dictionary, n := -1) -> String:
	## Moves items between two party members. Returns "" on success, otherwise the reason shown to the player.
	if is_quest(inst): return "Quest items stay with their owner."
	var have := int(inst.get("n", 1))
	if n < 0 or n > have: n = have
	if Rules.inv_weight(to_c) + unit_weight(inst) * n > Rules.carry_cap(to_c) + 0.001:
		return "%s cannot carry that much." % String(to_c.get("name", "They"))
	var part := take(from_c["inv"], inst, n)
	if part.is_empty(): return "That item is not in the pack."
	G.add_item(to_c, part)
	return ""

static func can_unload(inst: Dictionary) -> bool:
	return int(inst.get("ammo", 0)) > 0 and DB.items.has(String(DB.item(inst["id"]).get("weapon", {}).get("ammo", "")))

static func unload(c: Dictionary, inst: Dictionary) -> int:
	## Puts the loaded rounds back into the pack. Returns the number of rounds.
	if not can_unload(inst): return 0
	var n := int(inst["ammo"])
	inst["ammo"] = 0
	G.add_item(c, G.make_item(String(DB.item(inst["id"])["weapon"]["ammo"]), n))
	return n

static func _holder(stores: Array, id: String) -> Dictionary:
	for s in stores:
		if G.count_item(s, id) > 0: return s
	return {}

static func repair_gain(worker: Dictionary) -> int:
	## Condition points restored by one repair: 10 + half the engineering skill.
	return clampi(10 + Rules.skill(worker, "engineering") / 2, 10, 80)

static func repair_block(inst: Dictionary, stores: Array) -> String:
	## "" when a repair is possible; otherwise the reason. `stores`: characters whose packs hold tool kit and scrap.
	if not inst.has("cond"): return "This cannot be repaired."
	if float(inst["cond"]) >= 100.0: return "It is in perfect condition."
	if _holder(stores, "tool_kit").is_empty(): return "You need a %s." % DB.item("tool_kit").get("name", "Tool Kit")
	if _holder(stores, "scrap_metal").is_empty(): return "You need %s." % DB.item("scrap_metal").get("name", "Scrap Metal")
	return ""

static func repair(worker: Dictionary, inst: Dictionary, stores: Array = []) -> int:
	## One repair: needs a tool kit (kept) and uses up one scrap metal. Returns the condition points gained (0 = not done).
	if stores.is_empty(): stores = [worker]
	if repair_block(inst, stores) != "": return 0
	G.remove_item(_holder(stores, "scrap_metal"), "scrap_metal", 1)
	var before := float(inst["cond"])
	var now := minf(100.0, before + repair_gain(worker))
	inst["cond"] = int(now) if now == floor(now) else now
	G.changed.emit()
	return int(round(now - before))

static func drop(c: Dictionary, inst: Dictionary, n := -1) -> int:
	## Leaves n units (default: all) in a bag on the map at the character's feet (MapView.drop_items).
	## Returns the amount dropped; 0 when there is no map or no room (nothing is lost then).
	if is_quest(inst): return 0
	var mv = G.mapview
	if mv == null or not is_instance_valid(mv) or not mv.has_method("drop_items") or mv.player == null: return 0
	var a = mv.player
	if not is_same(c, G.player):
		var o = mv.actor_by_id(String(c.get("id", "")))
		if o != null: a = o
	var part := take(c["inv"], inst, n)
	if part.is_empty(): return 0
	if not mv.drop_items(a.hex, [part]):
		G.add_item(c, part)
		return 0
	G.changed.emit()
	return int(part.get("n", 1))

static func destroy(c: Dictionary, inst: Dictionary, n := -1) -> int:
	var part := take(c["inv"], inst, n)
	G.changed.emit()
	return int(part.get("n", 0))

static func armor_mods(inst: Dictionary) -> Dictionary:
	## Modifiers of worn things (armour, backpacks) including their affixes.
	var out := {}
	var d: Dictionary = DB.item(inst["id"])
	var base: Dictionary = d.get("armor", d.get("pack", {})).get("mods", {})
	for k in base: out[k] = float(out.get(k, 0.0)) + float(base[k])
	for a in inst.get("affixes", []):
		var m: Dictionary = DB.affixes.get(a, {}).get("mods", {})
		for k in m: out[k] = float(out.get(k, 0.0)) + float(m[k])
	return out

static func _num(v: float) -> String:
	return ("%d" % int(v)) if v == floor(v) else ("%.1f" % v)

static func _cmp(label: String, mine: float, theirs: float, lower_better := false, shown := "") -> String:
	var d := mine - theirs
	var txt := "%s  %s" % [label, shown if shown != "" else _num(mine)]
	if is_zero_approx(d): return UI.col(txt + "  (same)", UI.GREEN_DIM)
	var good := (d < 0.0) if lower_better else (d > 0.0)
	return "%s  %s" % [txt, UI.col("%s%s %s" % ["+" if d > 0 else "", _num(d), "better" if good else "worse"], GOOD if good else BAD)]

static func compare_lines(c: Dictionary, inst: Dictionary) -> Array:
	## BBCode lines comparing an item with what the character has equipped in the same slot (green = better, red = worse).
	var d: Dictionary = DB.item(inst["id"])
	var slot := G.slot_for(inst)
	if slot == "": return []
	var mine := equipped_slot(c, inst)
	if mine == "weapon" or (mine != "" and mine != "weapon2"): return [UI.col("Equipped.", UI.GREEN_DIM)]
	var other = c.get("eq", {}).get(slot)
	if not (other is Dictionary): return [UI.col("Nothing equipped in that slot.", UI.GREEN_DIM)]
	var out: Array = [UI.col("COMPARED WITH %s" % DB.item_name(other).to_upper(), UI.BRASS)]
	if d.has("weapon"):
		var a := Rules.weapon_of(inst)
		var b := Rules.weapon_of(other)
		var da := (float(a["dmg"][0]) + float(a["dmg"][1])) / 2.0
		var db := (float(b["dmg"][0]) + float(b["dmg"][1])) / 2.0
		out.append(_cmp("Damage", da, db, false, "%d-%d" % [a["dmg"][0], a["dmg"][1]]))
		out.append(_cmp("AP cost", float(a["ap"]), float(b["ap"]), true))
		out.append(_cmp("Range", float(a["range"]), float(b["range"])))
		for k in [["crit", "Crit %"], ["pen", "Armour piercing %"], ["acc", "Accuracy"], ["mag", "Magazine"]]:
			if not is_zero_approx(float(a.get(k[0], 0)) - float(b.get(k[0], 0))): out.append(_cmp(k[1], float(a.get(k[0], 0)), float(b.get(k[0], 0))))
		if String(a["dtype"]) != String(b["dtype"]): out.append("Damage type  %s (was %s)" % [a["dtype"], b["dtype"]])
	else:
		var a := armor_mods(inst)
		var b := armor_mods(other)
		var keys: Array = a.keys()
		for k in b:
			if not keys.has(k): keys.append(k)
		for k in keys:
			var lower := false
			for lb in LOWER_BETTER:
				if String(k).begins_with(lb): lower = true
			out.append(_cmp(UI.mod_name(k), float(a.get(k, 0.0)), float(b.get(k, 0.0)), lower))
	if inst.has("cond") and other.has("cond"): out.append(_cmp("Condition %", floor(float(inst["cond"])), floor(float(other["cond"]))))
	out.append(_cmp("Weight", unit_weight(inst), unit_weight(other), true))
	return out

static func detail_text(c: Dictionary, inst: Dictionary) -> String:
	## UI.item_tooltip plus loaded rounds, stack totals and the comparison block, as BBCode.
	var d: Dictionary = DB.item(inst["id"])
	var lines := UI.item_tooltip(inst).replace("[", "[lb]").split("\n")
	var out: Array = []
	for i in lines.size():
		var l: String = lines[i]
		if i == 0 or l == "": continue
		if i == 1: l = UI.col(l, Rules.RARITY_COLOR.get(Rules.item_rarity(inst), UI.GREEN))
		elif l.begins_with("* ") or l.begins_with("\u2605"): l = UI.col(l, UI.AMBER)
		elif l.begins_with("Condition "):
			var cd := float(inst.get("cond", 100))
			l = UI.col(l, GOOD if cd >= 60.0 else (UI.AMBER if cd >= 30.0 else BAD))
		out.append(l)
	var wd: Dictionary = d.get("weapon", {})
	if int(wd.get("mag", 0)) > 0 and String(wd.get("ammo", "")) != "":
		out.append("Loaded %d / %d" % [int(inst.get("ammo", 0)), int(Rules.weapon_of(inst)["mag"])])
	var n := int(inst.get("n", 1))
	if n > 1: out.append(UI.col("Stack of %d: weight %.1f, value %d" % [n, unit_weight(inst) * n, Rules.item_value(inst) * n], UI.GREEN_DIM))
	var cmp := compare_lines(c, inst)
	if not cmp.is_empty():
		out.append("")
		out.append_array(cmp)
	return "\n".join(out)

static func sorted_items(c: Dictionary, filter := "all", sort_key := "type") -> Array:
	var out: Array = []
	for it in c.get("inv", []):
		if filter == "all" or category(it) == filter: out.append(it)
	var keyf := func(it: Dictionary) -> Array:
		var nm := DB.item_name(it).to_lower()
		match sort_key:
			"name": return [0, nm]
			"weight": return [-unit_weight(it) * int(it.get("n", 1)), nm]
			"value": return [-Rules.item_value(it), nm]
			"rarity": return [-Rules.RARITY.find(Rules.item_rarity(it)), nm]
		return [CAT_ORDER.find(category(it)), nm]
	var less := func(a: Dictionary, b: Dictionary) -> bool:
		var ka: Array = keyf.call(a)
		var kb: Array = keyf.call(b)
		if ka[0] != kb[0]: return ka[0] < kb[0]
		if ka[1] != kb[1]: return ka[1] < kb[1]
		return int(a.get("uid", 0)) < int(b.get("uid", 0))
	out.sort_custom(less)
	return out

# ================================================================ widgets
class Row extends PanelContainer:
	## One item line: icon, name in rarity colour, count, a right-hand column. Reports clicks and drags to `win`
	## (row_input, optional row_drag / row_can_drop / row_drop).
	var win
	var inst: Dictionary
	var tag := ""
	var selected := false
	var compact := false                # narrow columns (barter): condensed font, smaller number columns
	var _hover := false

	func setup(w, it: Dictionary, count: int, right_text: String, tg := "", tip := false) -> void:
		win = w; inst = it; tag = tg
		custom_minimum_size = Vector2(0, 38)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(h)
		h.add_child(UI.icon_rect(DB.icon(it["id"]), 32))
		var nm := UI.label(DB.item_name(it), 18 if compact else 16, Rules.RARITY_COLOR.get(Rules.item_rarity(it), UI.GREEN).lerp(UI.GREEN, 0.1), "cond" if compact else "mono")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_child(nm)
		var cnt := UI.label(("x%d" % count) if count > 1 else "", 16, UI.GREEN)
		cnt.custom_minimum_size.x = 44 if compact else 56
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(cnt)
		var rt := UI.label(right_text, 15, UI.GREEN_DIM)
		rt.custom_minimum_size.x = 48 if compact else 64
		rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(rt)
		if tip: tooltip_text = UI.item_tooltip(it)
		_style()

	func set_selected(v: bool) -> void:
		selected = v
		_style()

	func _style() -> void:
		var s: StyleBox
		if selected: s = UI.flat(Color(0.1, 0.36, 0.18, 0.85), UI.GREEN, 1, 3)
		elif _hover: s = UI.flat(Color(0.06, 0.22, 0.11, 0.7), UI.GREEN_DIM, 1, 3)
		else: s = UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1, 3)
		add_theme_stylebox_override("panel", s)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_ENTER:
			_hover = true; _style()
		elif what == NOTIFICATION_MOUSE_EXIT:
			_hover = false; _style()

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
			win.row_input(self, ev)

	func _get_drag_data(_p: Vector2):
		return win.row_drag(self) if win.has_method("row_drag") else null

	func _can_drop_data(_p: Vector2, data) -> bool:
		return win.has_method("row_can_drop") and win.row_can_drop(self, data)

	func _drop_data(_p: Vector2, data) -> void:
		if win.has_method("row_drop"): win.row_drop(self, data)

class Slot extends PanelContainer:
	## Equipment slot box. Click selects, double click unequips, drag out to unequip, drop an item on it to equip.
	var win
	var slot := ""
	var _box: PanelContainer
	var _icon: TextureRect
	var _name: Label
	var _info: Label

	func setup(w, s: String, title: String, wide := 168) -> void:
		win = w; slot = s
		custom_minimum_size = Vector2(wide, 150)
		add_theme_stylebox_override("panel", UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var t := UI.label(title, 14, UI.GREEN_DIM, "condb")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		_box = PanelContainer.new()
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_icon = UI.icon_rect(null, 68)
		_box.add_child(_icon)
		v.add_child(_box)
		_name = UI.label("", 14 if wide >= 150 else 16, UI.GREEN, "mono" if wide >= 150 else "cond")
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name.clip_text = true
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(_name)
		_info = UI.label("", 13, UI.GREEN_DIM)
		_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(_info)

	func item():
		var it = win._c.get("eq", {}).get(slot)
		return it if it is Dictionary else null

	func update() -> void:
		var it = item()
		var sel: bool = it != null and win._sel != null and is_same(it, win._sel)
		_box.add_theme_stylebox_override("panel", UI.sb("slot_selected" if sel else "slot", 12, 8))
		if it == null:
			_icon.texture = null
			_name.text = "(empty)"
			_name.add_theme_color_override("font_color", UI.GREEN_DARK.lightened(0.2))
			_info.text = ""
			tooltip_text = ""
			return
		_icon.texture = DB.icon(it["id"])
		_name.text = DB.item_name(it)
		_name.add_theme_color_override("font_color", Rules.RARITY_COLOR.get(Rules.item_rarity(it), UI.GREEN).lerp(UI.GREEN, 0.1))
		var bits: Array = []
		var wd: Dictionary = DB.item(it["id"]).get("weapon", {})
		if int(wd.get("mag", 0)) > 0 and String(wd.get("ammo", "")) != "": bits.append("%d/%d" % [int(it.get("ammo", 0)), int(Rules.weapon_of(it)["mag"])])
		if it.has("cond"): bits.append("%d%%" % int(it["cond"]))
		_info.text = "  ".join(bits)
		tooltip_text = DB.item_name(it)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
			win.slot_input(self, ev)

	func _get_drag_data(_p: Vector2):
		var it = item()
		return win.make_drag(it, slot) if it != null else null

	func _can_drop_data(_p: Vector2, data) -> bool:
		return win.slot_accepts(slot, data)

	func _drop_data(_p: Vector2, data) -> void:
		win.slot_drop(slot, data)

class ListDrop extends ScrollContainer:
	## The item list; dropping an equipped item here unequips it.
	var win
	func _can_drop_data(_p: Vector2, data) -> bool: return win.list_accepts(data)
	func _drop_data(_p: Vector2, data) -> void: win.list_drop(data)

class PartyBtn extends Button:
	## Party selector button; dropping an item on another member's button hands it over.
	var win
	var who: Dictionary
	func _can_drop_data(_p: Vector2, data) -> bool: return win.party_accepts(who, data)
	func _drop_data(_p: Vector2, data) -> void: win.party_drop(who, data)

# ================================================================ window
var _gs
var _c: Dictionary = {}                 # the party member whose pack is shown
var _sel = null                         # selected item instance or null
var _filter := "all"
var _sort := "type"
var _rows: Array = []
var _list: VBoxContainer
var _slot_boxes := {}
var _party_box: HBoxContainer
var _party_btns: Array = []
var _portrait: TextureRect
var _name: Label
var _hp_lbl: Label
var _hp_bar: ProgressBar
var _wt_lbl: Label
var _wt_bar: ProgressBar
var _stats: RichTextLabel
var _filter_btns := {}
var _sort_btn: Button
var _count_lbl: Label
var _detail_icon: TextureRect
var _detail_name: Label
var _detail: RichTextLabel
var _actions_box: GridContainer
var _action_btns := {}                  # label -> Button (current selection)
var _overlay: Control = null            # modal amount / confirm panel
var _overlay_ok: Button = null
var _amount: HSlider = null
var _menu: PopupMenu = null
var _menu_actions: Array = []

func open(gs, arg) -> void:
	_gs = gs
	_c = G.player
	if arg is String and arg != "":
		for p in G.party():
			if String(p.get("id", "")) == arg: _c = p
	elif arg is Dictionary and arg.get("c") is Dictionary:
		_c = arg["c"]
	var w := UI.make_window("INVENTORY", Vector2(1500, 800), gs.close_window)
	add_child(w["root"])
	var h := UI.hbox(16)
	w["body"].add_child(h)
	h.add_child(_build_left())
	h.add_child(_build_mid())
	h.add_child(_build_right())
	_refresh()

func _build_left() -> Control:
	var v := UI.vbox(8)
	v.custom_minimum_size = Vector2(352, 0)
	_party_box = UI.hbox(6)
	v.add_child(_party_box)
	var top := UI.hbox(12)
	var pf := UI.inset(6)
	_portrait = UI.icon_rect(null, 108)
	pf.add_child(_portrait)
	top.add_child(pf)
	var tv := UI.vbox(3)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = UI.label("", 24, UI.BRASS, "condb")
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tv.add_child(_name)
	_hp_lbl = UI.label("", 15)
	tv.add_child(_hp_lbl)
	_hp_bar = UI.bar(Color("c8402c"), Vector2(150, 10))
	tv.add_child(_hp_bar)
	_wt_lbl = UI.label("", 15)
	tv.add_child(_wt_lbl)
	_wt_bar = UI.bar(UI.GREEN_DIM, Vector2(150, 10))
	tv.add_child(_wt_bar)
	top.add_child(tv)
	v.add_child(top)
	_stats = UI.rich("", 15, true)
	v.add_child(_stats)
	var hands := UI.hbox(12)             # the two weapons side by side, below them what is worn
	var worn := UI.hbox(8)
	for s in SLOTS:
		var box := Slot.new()
		var held: bool = String(s[0]).begins_with("weapon")
		box.setup(self, s[0], s[1], 168 if held else 112)
		(hands if held else worn).add_child(box)
		_slot_boxes[s[0]] = box
	v.add_child(hands)
	v.add_child(worn)
	v.add_child(UI.spacer(0, 0, true))
	v.add_child(UI.button("SWAP WEAPONS", _swap, 0, "Make weapon 2 the active weapon (key X on the map)."))
	return v

func _build_mid() -> Control:
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tabs := UI.hbox(2)
	for f in FILTERS:
		var b := UI.screen_button(f[1], _set_filter.bind(f[0]), 16)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		tabs.add_child(b)
		_filter_btns[f[0]] = b
	v.add_child(tabs)
	var sr := UI.hbox(8)
	_sort_btn = UI.screen_button("", _cycle_sort, 15)
	_sort_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	_sort_btn.tooltip_text = "Change the order of the list."
	sr.add_child(_sort_btn)
	var sp := UI.spacer(0, 0, false)
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(sp)
	_count_lbl = UI.label("", 15, UI.GREEN_DIM)
	sr.add_child(_count_lbl)
	var kg := UI.label("KG", 15, UI.GREEN_DIM)
	kg.custom_minimum_size.x = 64
	kg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sr.add_child(kg)
	sr.add_child(UI.spacer(14, 0))
	v.add_child(sr)
	v.add_child(HSeparator.new())
	_list = UI.vbox(1)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ListDrop.new()
	sc.win = self
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	v.add_child(sc)
	return v

func _build_right() -> Control:
	var v := UI.vbox(8)
	v.custom_minimum_size = Vector2(420, 0)
	var top := UI.hbox(12)
	var f := UI.inset(6)
	_detail_icon = UI.icon_rect(null, 72)
	f.add_child(_detail_icon)
	top.add_child(f)
	_detail_name = UI.label("", 21, UI.GREEN, "condb")
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_detail_name)
	v.add_child(top)
	_detail = UI.rich("", 15, true)
	v.add_child(UI.scroll(_detail))
	_actions_box = GridContainer.new()
	_actions_box.columns = 2
	_actions_box.add_theme_constant_override("h_separation", 8)
	_actions_box.add_theme_constant_override("v_separation", 6)
	v.add_child(_actions_box)
	return v

# ---------------------------------------------------------------- refresh
func _refresh() -> void:
	if _sel != null and index_of(_c["inv"], _sel) < 0 and equipped_slot(_c, _sel) == "": _sel = null
	_refresh_party()
	_refresh_char()
	_refresh_list()
	_refresh_detail()

func _refresh_party() -> void:
	for b in _party_btns:
		if is_instance_valid(b): b.queue_free()
	_party_btns.clear()
	var party := G.party()
	_party_box.visible = party.size() > 1
	for p in party:
		var b := PartyBtn.new()
		b.win = self; b.who = p
		b.text = String(p.get("name", "?")).split(" ")[0].to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = is_same(p, _c)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "Open the pack of %s. Drag an item here to hand it over." % String(p.get("name", "?"))
		b.pressed.connect(show_member.bind(p))
		_party_box.add_child(b)
		_party_btns.append(b)

func _refresh_char() -> void:
	_portrait.texture = DB.tex("portraits/%s.png" % String(_c.get("portrait", "")))
	_name.text = String(_c.get("name", "?"))
	var hp := int(_c.get("hp", 0))
	var mhp := Rules.max_hp(_c)
	_hp_lbl.text = "HEALTH %d / %d" % [hp, mhp]
	_hp_bar.max_value = mhp; _hp_bar.value = hp
	var wt := Rules.inv_weight(_c)
	var cap := Rules.carry_cap(_c)
	_wt_lbl.text = "LOAD %.1f / %.0f kg" % [wt, cap]
	_wt_lbl.add_theme_color_override("font_color", UI.RED if wt > cap else UI.GREEN)
	_wt_bar.max_value = cap; _wt_bar.value = minf(wt, cap)
	var lines: Array = []
	lines.append("Level %d    Tokens %d" % [int(_c.get("level", 1)), G.count_item(_c, "coin")])
	lines.append("Armour class %d    Action points %d" % [Rules.ac(_c), Rules.max_ap(_c)])
	for dt in DTYPES:
		var dr := Rules.resist(_c, dt[0])
		var th := Rules.threshold(_c, dt[0])
		if dt[0] == "normal" or not is_zero_approx(dr) or not is_zero_approx(th):
			lines.append("%s  resist %d%%  threshold %d" % [dt[1], int(dr), int(th)])
	_stats.text = UI.col("\n".join(lines), UI.GREEN_DIM)
	for s in _slot_boxes: _slot_boxes[s].update()

func _refresh_list() -> void:
	for r in _rows:
		if is_instance_valid(r): r.queue_free()
	_rows.clear()
	var items := sorted_items(_c, _filter, _sort)
	for it in items:
		var r := Row.new()
		var n := int(it.get("n", 1))
		r.selected = _sel != null and is_same(it, _sel)
		r.setup(self, it, n, "%.1f" % (unit_weight(it) * n), "inv")
		_list.add_child(r)
		_rows.append(r)
	if items.is_empty():
		var e := UI.label("(nothing here)", 16, UI.GREEN_DARK.lightened(0.2))
		_list.add_child(e)
		_rows.append(e)
	for f in _filter_btns:
		var on: bool = f == _filter
		_filter_btns[f].add_theme_color_override("font_color", UI.AMBER if on else UI.GREEN_DIM)
		_filter_btns[f].add_theme_stylebox_override("normal", UI.flat(Color(0.08, 0.3, 0.15, 0.6), UI.GREEN_DIM, 1, 5) if on else UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 1, 5))
	_sort_btn.text = "SORT: %s" % _sort.to_upper()
	_count_lbl.text = "%d of %d entries" % [items.size(), (_c["inv"] as Array).size()]

func _refresh_detail() -> void:
	for ch in _actions_box.get_children(): ch.queue_free()
	_action_btns.clear()
	if _sel == null:
		_detail_icon.texture = null
		_detail_name.text = ""
		_detail.text = UI.col("Select an item.\n\nDouble click: use or equip it.\nRight click: all actions.\nDrag: onto a slot to equip, back into the list to take it off, onto a companion's name to hand it over.", UI.GREEN_DIM)
		return
	_detail_icon.texture = DB.icon(_sel["id"])
	_detail_name.text = DB.item_name(_sel)
	_detail_name.add_theme_color_override("font_color", Rules.RARITY_COLOR.get(Rules.item_rarity(_sel), UI.GREEN).lerp(UI.GREEN, 0.1))
	_detail.text = detail_text(_c, _sel)
	for a in actions(_sel):
		var b := UI.button(a[0], a[1], 204, a[3])
		b.disabled = not a[2]
		_actions_box.add_child(b)
		_action_btns[a[0]] = b

# ---------------------------------------------------------------- actions
func _map():
	return _gs.get("map") if _gs != null else null

func _stores() -> Array:
	var s: Array = [G.player]
	if not is_same(_c, G.player): s.append(_c)
	return s

func actions(it: Dictionary) -> Array:
	## [label, callable, enabled, tooltip] for every action that fits the item.
	var out: Array = []
	var slot := equipped_slot(_c, it)
	if is_usable(it): out.append(["USE", _use.bind(it), true, "Use it now. In combat this costs 2 action points."])
	elif is_readable(it): out.append(["READ", _use.bind(it), true, "Read it."])
	if slot != "": out.append(["UNEQUIP", _unequip.bind(slot), true, "Put it back into the pack."])
	elif G.slot_for(it) != "": out.append(["EQUIP", _equip.bind(it, ""), true, "Wear or wield it."])
	if can_unload(it): out.append(["UNLOAD", _unload.bind(it), true, "Take the loaded rounds out of the weapon."])
	if it.has("cond"):
		var why := repair_block(it, _stores())
		out.append(["REPAIR", _repair.bind(it), why == "", why if why != "" else "Uses 1 %s and your %s. Restores %d%% (Engineering %d)." % [
			DB.item("scrap_metal").get("name", "Scrap Metal"), DB.item("tool_kit").get("name", "Tool Kit"), repair_gain(G.player), Rules.skill(G.player, "engineering")]])
	if slot == "":
		for p in G.party():
			if is_same(p, _c): continue
			out.append(["GIVE TO %s" % String(p.get("name", "?")).split(" ")[0].to_upper(), _give.bind(it, p), not is_quest(it), "Quest items stay with their owner." if is_quest(it) else "Hand it over."])
		out.append(["DROP", _drop.bind(it), not is_quest(it), "Quest items cannot be dropped." if is_quest(it) else "Leave it in a bag on the ground."])
	return out

func show_member(p: Dictionary) -> void:
	_c = p
	_sel = null
	_refresh()

func _select(it) -> void:
	_sel = it
	for r in _rows:
		if is_instance_valid(r) and r is Row: r.set_selected(it != null and is_same(r.inst, it))
	for s in _slot_boxes: _slot_boxes[s].update()
	_refresh_detail()

func _activate(it: Dictionary) -> void:
	_sel = it
	var slot := equipped_slot(_c, it)
	if slot != "": _unequip(slot)
	elif G.slot_for(it) != "": _equip(it, "")
	elif is_usable(it) or is_readable(it): _use(it)
	else: _select(it)

func _set_filter(f: String) -> void:
	_filter = f
	_refresh_list()

func _cycle_sort() -> void:
	_sort = SORTS[(SORTS.find(_sort) + 1) % SORTS.size()]
	_refresh_list()

func _rebuild_actor() -> void:
	var m = _map()
	if m == null: return
	for a in m.actors:                          # the actor that carries this very character dict
		if is_instance_valid(a) and is_same(a.c, _c):
			a.rebuild()
			return

func _use(it: Dictionary) -> void:
	var m = _map()
	var comb = m.combat if m != null else null
	var ok := false
	if comb != null and comb.active:
		if not is_same(_c, G.player):
			G.say("In combat you can only use what is in your own pack.", "bad"); Audio.sfx("ui_error")
			return
		ok = comb.player_use_item(it)
		if _gs.window != self: return
		if not ok and not comb.player_turn: G.say("Wait for your turn.", "bad")
		if comb.active and not comb.player_turn:
			_gs.close_window()
			return
	else:
		ok = G.use_item(_c, it)
		if _gs.window != self: return           # reading opened the text window
		if not ok:
			G.say("You cannot use that.", "bad"); Audio.sfx("ui_error")
	_refresh()

func _equip(it: Dictionary, slot := "") -> void:
	if G.equip(_c, it, slot):
		Audio.sfx("pickup")
		_rebuild_actor()
	else:
		Audio.sfx("ui_error")
		if not is_same(_c, G.player): G.say("%s cannot use that." % String(_c.get("name", "They")), "bad")
	_refresh()

func _unequip(slot: String) -> void:
	G.unequip(_c, slot)
	Audio.sfx("pickup")
	_rebuild_actor()
	_refresh()

func _swap() -> void:
	G.swap_weapons(_c)
	Audio.sfx("ui_switch")
	_rebuild_actor()
	_refresh()

func _unload(it: Dictionary) -> void:
	var n := unload(_c, it)
	if n > 0:
		G.say("You unload %d rounds." % n)
		Audio.sfx("reload")
	_refresh()

func _repair(it: Dictionary) -> void:
	var why := repair_block(it, _stores())
	if why != "":
		G.say(why, "bad"); Audio.sfx("ui_error")
	else:
		var g := repair(G.player, it, _stores())
		G.say("You repair the %s: condition +%d%% (now %d%%)." % [DB.item_name(it), g, int(it["cond"])], "good")
		Audio.sfx("lock_open")
	_refresh()

func _give(it: Dictionary, to_c: Dictionary) -> void:
	var n := int(it.get("n", 1))
	var cb := func(k: int): _do_give(it, to_c, k)
	if n > 1: _ask_amount("GIVE %s" % DB.item_name(it).to_upper(), n, cb)
	else: _do_give(it, to_c, 1)

func _do_give(it: Dictionary, to_c: Dictionary, n: int) -> void:
	var why := transfer(_c, to_c, it, n)
	if why != "":
		G.say(why, "bad"); Audio.sfx("ui_error")
	else:
		Audio.sfx("pickup")
	_refresh()

func _drop(it: Dictionary) -> void:
	if is_quest(it):
		G.say("You should hold on to that.", "bad")
		return
	var n := int(it.get("n", 1))
	var cb := func(k: int): _do_drop(it, k)
	if n > 1: _ask_amount("DROP %s" % DB.item_name(it).to_upper(), n, cb)
	else: _do_drop(it, 1)

func _do_drop(it: Dictionary, n: int) -> void:
	var nm := DB.item_name(it)
	var k := drop(_c, it, n)
	if k > 0:
		G.say("You put down %s%s." % [nm, (" x%d" % k) if k > 1 else ""])
		Audio.sfx("pickup")
		_refresh()
		return
	var gone := func():
		destroy(_c, it, n)
		G.say("%s is gone for good." % nm, "bad")
		_refresh()
	_confirm("There is no room to put anything down here.\nDestroy %s%s for good?" % [nm, (" x%d" % n) if n > 1 else ""], gone)

# ---------------------------------------------------------------- drag and drop, mouse
func row_input(row, ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.double_click: _activate(row.inst)
		else: _select(row.inst)
	else:
		_select(row.inst)
		_context(row.inst)

func slot_input(box, ev: InputEventMouseButton) -> void:
	var it = box.item()
	if it == null: return
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.double_click: _unequip(box.slot)
		else: _select(it)
	else:
		_select(it)
		_context(it)

func make_drag(it: Dictionary, slot: String) -> Dictionary:
	if get_viewport().gui_is_dragging():
		var holder := Control.new()
		var pv := UI.icon_rect(DB.icon(it["id"]), 56)
		pv.position = Vector2(-28, -28)
		pv.size = Vector2(56, 56)
		holder.add_child(pv)
		set_drag_preview(holder)
	return {"aot_item": true, "inst": it, "slot": slot, "c": _c}

func row_drag(row):
	return make_drag(row.inst, "")

func _is_drag(data) -> bool:
	return data is Dictionary and data.get("aot_item", false) and data.get("c") is Dictionary and is_same(data["c"], _c)

func slot_accepts(slot: String, data) -> bool:
	if not _is_drag(data): return false
	var from := String(data["slot"])
	if from != "": return from != slot and ["weapon", "weapon2"].has(slot) and ["weapon", "weapon2"].has(from)
	var want := G.slot_for(data["inst"])
	return want == slot or (want == "weapon" and slot == "weapon2")

func slot_drop(slot: String, data) -> void:
	if not slot_accepts(slot, data): return
	if String(data["slot"]) != "": _swap()
	else: _equip(data["inst"], slot)

func list_accepts(data) -> bool:
	return _is_drag(data) and String(data["slot"]) != ""

func list_drop(data) -> void:
	if list_accepts(data): _unequip(String(data["slot"]))

func row_can_drop(_row, data) -> bool:
	return list_accepts(data)

func row_drop(_row, data) -> void:
	list_drop(data)

func party_accepts(to_c: Dictionary, data) -> bool:
	return _is_drag(data) and not is_same(to_c, _c) and not is_quest(data["inst"])

func party_drop(to_c: Dictionary, data) -> void:
	if not party_accepts(to_c, data): return
	var it: Dictionary = data["inst"]
	if String(data["slot"]) != "":
		G.unequip(_c, String(data["slot"]))
		_rebuild_actor()
	_give(it, to_c)

func _context(it: Dictionary) -> void:
	if _menu == null:
		_menu = PopupMenu.new()
		add_child(_menu)
		_menu.id_pressed.connect(_menu_pick)
	_menu.clear()
	_menu_actions = actions(it)
	for i in _menu_actions.size():
		_menu.add_item(String(_menu_actions[i][0]), i)
		_menu.set_item_disabled(i, not _menu_actions[i][2])
	if _menu_actions.is_empty(): return
	var mp := get_viewport().get_mouse_position()
	_menu.reset_size()
	_menu.popup(Rect2i(int(mp.x), int(mp.y), 0, 0))

func _menu_pick(i: int) -> void:
	if i >= 0 and i < _menu_actions.size() and _menu_actions[i][2]:
		Audio.sfx("ui_click")
		(_menu_actions[i][1] as Callable).call()

# ---------------------------------------------------------------- modal helpers
func _close_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay): _overlay.queue_free()
	_overlay = null
	_overlay_ok = null
	_amount = null

func _make_overlay() -> VBoxContainer:
	_close_overlay()
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(cc)
	var fr := UI.frame(22)
	cc.add_child(fr)
	var v := UI.vbox(12)
	v.custom_minimum_size = Vector2(380, 0)
	fr.add_child(v)
	add_child(_overlay)
	return v

func _ask_amount(title_text: String, maxn: int, cb: Callable) -> void:
	var v := _make_overlay()
	var t := UI.label(title_text, 20, UI.BRASS, "condb")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var val := UI.label("%d / %d" % [maxn, maxn], 24, UI.GREEN)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(val)
	_amount = HSlider.new()
	_amount.min_value = 1; _amount.max_value = maxn; _amount.step = 1; _amount.value = maxn
	_amount.custom_minimum_size = Vector2(360, 28)
	_amount.value_changed.connect(func(x: float): val.text = "%d / %d" % [int(x), maxn])
	v.add_child(_amount)
	var hb := UI.hbox(8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	var sl := _amount
	var ok_cb := func():
		var k := int(sl.value)
		_close_overlay()
		cb.call(k)
	var one_cb := func():
		_close_overlay()
		cb.call(1)
	_overlay_ok = UI.button("OK", ok_cb, 110)
	hb.add_child(_overlay_ok)
	hb.add_child(UI.button("ONE", one_cb, 110))
	hb.add_child(UI.button("CANCEL", _close_overlay, 110))
	v.add_child(hb)

func _confirm(text: String, cb: Callable) -> void:
	var v := _make_overlay()
	var t := UI.label(text, 18, UI.GREEN)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var hb := UI.hbox(8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	var yes_cb := func():
		_close_overlay()
		cb.call()
	_overlay_ok = UI.button("DESTROY", yes_cb, 130)
	hb.add_child(_overlay_ok)
	hb.add_child(UI.button("KEEP IT", _close_overlay, 130))
	v.add_child(hb)
