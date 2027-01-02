extends Control
## Crafting window. Key K opens it for field crafting (station ""), map props open it at a station with the
## effect `craft_at('workbench')` (also 'chem', 'campfire', or several: 'workbench,chem').
## A prop that still uses the old effect `window('crafting')` counts as a workbench while the player stands next to it.
##
## Functions other scripts and tests may call on the open window:
##   recipes() -> Array of recipe ids            problems(id) -> Array of reasons (empty = can craft)
##   can_craft(id) -> bool                       max_craftable(id) -> int
##   craft(id, times = 1) -> int (how many were made)
##   can_disassemble(id) -> bool                 salvage_yield(id) -> [[item, n]]      disassemble(id) -> bool
## Recipe schema: data/recipes/*.json, see docs/ARCHITECTURE.md section 5.

const STATION_NAMES := {"": "Field", "workbench": "Workbench", "chem": "Chemistry bench", "campfire": "Campfire"}
const STATION_NEED := {"workbench": "Needs a workbench.", "chem": "Needs a chemistry bench (or a Field Chemistry Set).", "campfire": "Needs a campfire or stove."}
const PORTABLE := {"chem": "chem_set"}                 # carrying this tool counts as standing at that station
const SALVAGE_TYPES := ["weapon", "armor", "misc", "tech", "ammo"]   # results that can be taken apart again
const CAT_ORDER := ["Ammunition", "Weapons", "Armour", "Explosives", "Tools", "Components", "Medicine", "Chems", "Cooking", "Salvage"]

var station := ""               # where the window was opened; "" = field
var _gs = null
var _cat := ""
var _search := ""
var _only_ok := false
var _sel := ""
var _rows := {}                 # recipe id -> Button
var _cat_btns := {}             # category -> Button
var _list: VBoxContainer
var _list_scroll: ScrollContainer
var _scroll_wait := 0
var _detail: VBoxContainer
var _msg: Label
var _time_lbl: Label
var _b_craft: Button
var _b_all: Button
var _b_dis: Button
var _noted := false            # the message line shows the result of an action (not the list of missing things)

# ---------------------------------------------------------------- opening
func open(gs, arg) -> void:
	_gs = gs
	station = _resolve_station(arg)
	_build()

func _resolve_station(arg) -> String:
	if arg is String and arg != "": return arg
	if G.ctx.has("station"):                       # set by G.craft_at(); used once so that key K later means field crafting
		var s := String(G.ctx["station"])
		G.ctx.erase("station")
		return s
	var p = G.ctx.get("prop")
	if p is Dictionary and not p.is_empty(): return _prop_station(p)
	return ""

func _prop_station(p: Dictionary) -> String:
	## Legacy props: "use": ["window('crafting')"]. G.ctx keeps the last used prop, so check that it really is a
	## crafting prop and that the player still stands next to it.
	var uses = p.get("use", [])
	if uses is String: uses = [uses]
	var hit := false
	for u in uses:
		if String(u).find("crafting") >= 0: hit = true
	if not hit: return ""
	var kind := String(p.get("prop", ""))
	if _gs != null and "map" in _gs and _gs.map != null and _gs.map.player != null:
		var ph: Vector2i = _gs.map.player.hex
		var size = DB.manifests["props"].get(kind, {}).get("size", [1, 1])
		var x0 := int(p.get("x", ph.x)); var y0 := int(p.get("y", ph.y))
		var dx := maxi(0, maxi(x0 - ph.x, ph.x - (x0 + int(size[0]) - 1)))
		var dy := maxi(0, maxi(y0 - ph.y, ph.y - (y0 + int(size[1]) - 1)))
		if maxi(dx, dy) > 3: return ""
	if kind.find("campfire") >= 0 or kind.find("stove") >= 0: return "campfire"
	if kind.find("chem") >= 0 or kind.find("lab") >= 0: return "chem"
	return "workbench"

func set_station(s: String) -> void:
	station = s
	_refresh()

# ---------------------------------------------------------------- rules
func _in_combat() -> bool:
	return _gs != null and "map" in _gs and _gs.map != null and _gs.map.in_combat

func valid(id: String) -> bool:
	## A recipe is offered only when every item it mentions exists (other data files may still be missing).
	var r: Dictionary = DB.recipes.get(id, {})
	if not (r.get("out") is Array) or r["out"].is_empty() or not (r.get("in") is Array): return false
	if not DB.items.has(r["out"][0]): return false
	for e in r["in"]:
		if not DB.items.has(e[0]): return false
	for t in r.get("tools", []):
		if not DB.items.has(t): return false
	return true

func recipes() -> Array:
	var out: Array = []
	for id in DB.recipes:
		if valid(id): out.append(id)
	out.sort_custom(func(a, b):
		var ca := _cat_rank(DB.recipes[a].get("cat", "")); var cb := _cat_rank(DB.recipes[b].get("cat", ""))
		if ca != cb: return ca < cb
		return String(DB.recipes[a].get("name", a)).naturalnocasecmp_to(String(DB.recipes[b].get("name", b))) < 0)
	return out

func _cat_rank(c: String) -> int:
	var i := CAT_ORDER.find(c)
	return i if i >= 0 else CAT_ORDER.size()

func out_id(id: String) -> String: return String(DB.recipes[id]["out"][0])
func out_n(id: String) -> int:
	var o: Array = DB.recipes[id]["out"]
	return int(o[1]) if o.size() > 1 else 1

func has_tool(item: String) -> bool:
	if _count(item) > 0: return true
	for slot in G.player.get("eq", {}):
		var it = G.player["eq"][slot]
		if it is Dictionary and it.get("id", "") == item: return true
	return false

func at_station(need: String) -> bool:
	if need == "": return true
	if Array(station.split(",")).has(need): return true
	return PORTABLE.has(need) and has_tool(PORTABLE[need])

func skill_ok(id: String) -> bool:
	var s = DB.recipes[id].get("skill")
	return not (s is Array) or s.size() < 2 or Rules.skill(G.player, s[0]) >= int(s[1])

func problems(id: String) -> Array:
	## Everything that stops the player from crafting this recipe once, as readable sentences.
	var out: Array = []
	if not valid(id): return ["This recipe is not available in this build."]
	var r: Dictionary = DB.recipes[id]
	if _in_combat(): out.append("You cannot craft during combat.")
	var st := String(r.get("station", ""))
	if not at_station(st): out.append(STATION_NEED.get(st, "Needs a %s." % st))
	if not skill_ok(id):
		var s: Array = r["skill"]
		out.append("Requires %s %d (you have %d)." % [DB.skills.get(s[0], {}).get("name", s[0]), int(s[1]), Rules.skill(G.player, s[0])])
	for t in r.get("tools", []):
		if not has_tool(t): out.append("Missing tool: %s." % DB.item(t).get("name", t))
	for e in r["in"]:
		var lack := int(e[1]) - _count(e[0])
		if lack > 0: out.append("Missing: %d x %s." % [lack, DB.item(e[0]).get("name", e[0])])
	return out

func can_craft(id: String) -> bool:
	return problems(id).is_empty()

func max_craftable(id: String) -> int:
	if not can_craft(id): return 0
	var n := 9999
	for e in DB.recipes[id]["in"]:
		n = mini(n, _count(e[0]) / maxi(1, int(e[1])))
	return n

func xp_for(id: String) -> int:
	var r: Dictionary = DB.recipes[id]
	if r.has("xp"): return int(r["xp"])
	var s = r.get("skill")
	return 2 + (int(s[1]) / 5 if s is Array and s.size() > 1 else 0)

func craft(id: String, times := 1) -> int:
	## Crafts up to `times` batches. Removes the ingredients, adds the result, passes game time and grants XP.
	var n := mini(times, max_craftable(id))
	if n <= 0:
		var why := problems(id)
		_note(String(why[0]) if why.size() > 0 else "You cannot make this.", true)
		return 0
	var r: Dictionary = DB.recipes[id]
	for e in r["in"]: _take_cheapest(e[0], int(e[1]) * n)
	var total := out_n(id) * n
	_give(out_id(id), total)
	var minutes := int(r.get("time", 10)) * n
	var text := "You make %s%s. (%s)" % [DB.item(out_id(id)).get("name", out_id(id)), (" x%d" % total) if total > 1 else "", _dur(minutes)]
	G.say(text, "loot")
	Audio.sfx(_sfx(r))
	G.state["stats"]["crafted"] = int(G.state["stats"].get("crafted", 0)) + n
	G.pass_time(minutes)
	G.add_xp(xp_for(id) * n)
	_note(text, false)
	_refresh()
	return n

func _give(item: String, n: int) -> void:
	var first := G.make_item(item, 1)
	if first.has("uid"):                           # weapons and armour are single instances with their own condition
		G.add_item(G.player, first)
		for i in n - 1: G.add_item(G.player, G.make_item(item, 1))
	else:                                          # everything else stacks (also thrown weapons)
		first["n"] = n
		G.add_item(G.player, first)

func salvage_yield(id: String) -> Array:
	## Parts returned when one batch of the result is taken apart: about half of the ingredients.
	var out: Array = []
	var carry := 0
	for e in DB.recipes.get(id, {}).get("in", []):
		var n := int(e[1])
		var back := n / 2
		carry += n % 2
		if carry >= 2:
			back += 1; carry -= 2
		if back > 0: out.append([e[0], back])
	return out

func can_salvage_type(id: String) -> bool:
	return valid(id) and SALVAGE_TYPES.has(DB.item(out_id(id)).get("type", "")) and not salvage_yield(id).is_empty()

func salvage_problems(id: String) -> Array:
	var out: Array = []
	if not can_salvage_type(id): return ["This cannot be taken apart."]
	if _in_combat(): out.append("You cannot do this during combat.")
	var lack := out_n(id) - G.count_item(G.player, out_id(id))
	if lack > 0: out.append("You need %d x %s in your pack (not equipped)." % [out_n(id), DB.item(out_id(id)).get("name", out_id(id))])
	return out

func can_disassemble(id: String) -> bool:
	return salvage_problems(id).is_empty()

func disassemble(id: String) -> bool:
	## Takes one batch of the recipe's result apart and returns part of the ingredients. Takes half the crafting time.
	var why := salvage_problems(id)
	if not why.is_empty():
		_note(String(why[0]), true)
		return false
	var item := out_id(id)
	_take_cheapest(item, out_n(id))
	var parts: Array = []
	for e in salvage_yield(id):
		G.add_item(G.player, G.make_item(e[0], int(e[1])))
		parts.append("%d x %s" % [int(e[1]), DB.item(e[0]).get("name", e[0])])
	var minutes := maxi(5, int(DB.recipes[id].get("time", 10)) / 2)
	var text := "You take apart %s%s and recover %s. (%s)" % [DB.item(item).get("name", item), (" x%d" % out_n(id)) if out_n(id) > 1 else "", ", ".join(parts), _dur(minutes)]
	G.say(text, "loot")
	Audio.sfx("footlocker")
	G.pass_time(minutes)
	G.add_xp(maxi(1, xp_for(id) / 4))
	_note(text, false)
	_refresh()
	return true

## At home the bench and the stove reach into the lockers as well (scripts/systems/homes.gd).
func _home() -> String:
	var h: String = G._homes().here()
	return h if h != "" and G.home() else ""
func _count(item: String) -> int: return G.count_item(G.player, item) + (G._homes().in_store(_home(), item) if _home() != "" else 0)

func _take_cheapest(item: String, n: int) -> void:
	## Removes n of an item from the pack. Weapons and armour are single instances: the least valuable ones go first.
	if _home() != "":
		n = G._homes().from_store(_home(), item, n)      # what lies in the lockers goes first
		if n <= 0: return
	var inst: Array = []
	for o in G.player["inv"]:
		if o["id"] == item and o.has("uid"): inst.append(o)
	if inst.is_empty():
		G.remove_item(G.player, item, n)
		return
	inst.sort_custom(func(a, b): return Rules.item_value(a) < Rules.item_value(b))
	for i in mini(n, inst.size()): G.player["inv"].erase(inst[i])
	if inst.size() < n: G.remove_item(G.player, item, n - inst.size())
	G.changed.emit()

func _sfx(r: Dictionary) -> String:
	match String(r.get("cat", "")):
		"Ammunition": return "reload"
		"Cooking": return "water_splash"
		"Medicine", "Chems": return "heal"
	return "footlocker"

func _dur(minutes: int) -> String:
	if minutes < 60: return "%d min" % minutes
	return "%d h %02d min" % [minutes / 60, minutes % 60] if minutes % 60 != 0 else "%d h" % (minutes / 60)

func station_text() -> String:
	if station == "": return "FIELD CRAFTING (NO STATION)"
	var names: Array = []
	for s in station.split(","): names.append(String(STATION_NAMES.get(s, s.capitalize())).to_upper())
	return "AT: " + " + ".join(names)

# ---------------------------------------------------------------- interface
func _build() -> void:
	var w := UI.make_window("CRAFTING", Vector2(1240, 790), _gs.close_window)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	var sl := UI.label(station_text(), 20, UI.AMBER, "condb")
	head.add_child(sl); head.move_child(sl, 1)
	_time_lbl = UI.label(G.time_text(), 18, UI.BRASS, "condb")
	head.add_child(_time_lbl); head.move_child(_time_lbl, head.get_child_count() - 2)
	var h := UI.hbox(16)
	w["body"].add_child(h)
	# left: search, categories, recipe list
	var left := UI.vbox(8)
	left.custom_minimum_size.x = 430
	var sr := UI.hbox(8)
	var se := LineEdit.new()
	se.placeholder_text = "search recipe or part"
	se.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	se.text_changed.connect(func(t: String):
		_search = t.strip_edges().to_lower()
		_noted = false
		_rebuild_list())
	sr.add_child(se)
	var chk := CheckBox.new()
	chk.text = "can make"
	chk.focus_mode = Control.FOCUS_NONE
	chk.tooltip_text = "Show only recipes you can craft right now."
	chk.toggled.connect(func(on: bool):
		_only_ok = on
		_noted = false
		_rebuild_list())
	sr.add_child(chk)
	left.add_child(sr)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 2); flow.add_theme_constant_override("v_separation", 0)
	var cats: Array = [""]
	for id in recipes():
		var c := String(DB.recipes[id].get("cat", ""))
		if not cats.has(c): cats.append(c)
	for c in cats:
		var b := UI.screen_button("ALL" if c == "" else String(c).to_upper(), _set_cat.bind(c), 14)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		_cat_btns[c] = b
		flow.add_child(b)
	left.add_child(flow)
	_list = UI.vbox(1)
	_list_scroll = UI.scroll(_list)
	left.add_child(_list_scroll)
	h.add_child(left)
	var sep := ColorRect.new()
	sep.color = UI.GREEN_DARK; sep.custom_minimum_size.x = 2; sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sep)
	# right: details, message, buttons
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail = UI.vbox(3)
	right.add_child(UI.scroll(_detail))
	_msg = UI.label("", 16, UI.AMBER)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size.y = 42
	right.add_child(_msg)
	var br := UI.hbox(10)
	_b_craft = UI.button("CRAFT", _on_craft, 150)
	_b_all = UI.button("CRAFT ALL", _on_craft_all, 200)
	_b_dis = UI.button("DISASSEMBLE", _on_disassemble, 190)
	br.add_child(_b_craft); br.add_child(_b_all); br.add_child(UI.spacer(0, 0, true)); br.add_child(_b_dis)
	right.add_child(br)
	h.add_child(right)
	_rebuild_list()

func _set_cat(c: String) -> void:
	_cat = c
	_noted = false
	_rebuild_list()

func _matches(id: String) -> bool:
	var r: Dictionary = DB.recipes[id]
	var hay := "%s %s %s" % [r.get("name", ""), r.get("cat", ""), DB.item(out_id(id)).get("name", "")]
	for e in r["in"]: hay += " " + String(DB.item(e[0]).get("name", e[0]))
	for t in r.get("tools", []): hay += " " + String(DB.item(t).get("name", t))
	return hay.to_lower().find(_search) >= 0

func _rebuild_list() -> void:
	if _list == null: return
	for c in _list.get_children():
		_list.remove_child(c); c.queue_free()
	_rows.clear()
	for c in _cat_btns:
		_cat_btns[c].add_theme_color_override("font_color", UI.AMBER if c == _cat else UI.GREEN_DIM)
	var last := "-"
	var first := ""
	var first_ok := ""
	for id in recipes():
		var r: Dictionary = DB.recipes[id]
		var cat := String(r.get("cat", ""))
		if _cat != "" and cat != _cat: continue
		if _search != "" and not _matches(id): continue
		if _only_ok and not can_craft(id): continue
		if cat != last:
			last = cat
			var hl := UI.label(cat.to_upper(), 15, UI.GREEN_DIM, "condb")
			_list.add_child(hl)
		var b := UI.screen_button("", _select.bind(id), 16)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.clip_text = true
		b.icon = DB.icon(out_id(id)); b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 26)
		b.custom_minimum_size = Vector2(0, 34)
		_rows[id] = b
		_list.add_child(b)
		if first == "": first = id
		if first_ok == "" and can_craft(id): first_ok = id
	if _rows.is_empty():
		_list.add_child(UI.label("(no recipe matches)", 16, UI.GREEN_DARK.lightened(0.25)))
	if not _rows.has(_sel): _sel = first_ok if first_ok != "" else first      # start on something that can be made
	_refresh()
	_show_selected_row()

func _show_selected_row() -> void:
	## Scrolls the list to the selected recipe once the new rows have been laid out (two frames later).
	_scroll_wait = 2

func _process(_dt: float) -> void:
	if _scroll_wait <= 0: return
	_scroll_wait -= 1
	if _scroll_wait > 0: return
	var b = _rows.get(_sel)
	if b != null and is_instance_valid(b) and _list_scroll != null: _list_scroll.ensure_control_visible(b)

func _select(id: String) -> void:
	_sel = id
	_noted = false
	_refresh()

func _refresh() -> void:
	if _list == null: return
	_time_lbl.text = G.time_text()
	for id in _rows:
		var b: Button = _rows[id]
		var n := max_craftable(id)
		var q := out_n(id)
		b.text = "%s%s%s%s" % ["> " if id == _sel else "", DB.recipes[id].get("name", id), (" x%d" % q) if q > 1 else "", ("   [%d]" % n) if n > 0 else ""]
		var col := UI.GREEN if n > 0 else (UI.GREEN_DIM if at_station(String(DB.recipes[id].get("station", ""))) else UI.GREEN_DARK.lightened(0.22))
		if id == _sel: col = Color.WHITE if n > 0 else UI.BRASS
		b.add_theme_color_override("font_color", col)
		b.tooltip_text = "Can make %d." % n if n > 0 else "\n".join(problems(id))
	_show_detail()

func _req_row(tex: Texture2D, name: String, value: String, ok: bool, tip := "") -> Control:
	var row := UI.hbox(10)
	row.custom_minimum_size.y = 28
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	if tex != null: row.add_child(UI.icon_rect(tex, 28))
	else: row.add_child(UI.spacer(28, 28))
	var nl := UI.label(name, 17, UI.GREEN if ok else UI.GREEN_DIM)
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nl.clip_text = true
	row.add_child(nl)
	row.add_child(UI.label(value, 17, UI.GREEN if ok else UI.RED))
	row.add_child(UI.spacer(12, 0))
	return row

func _section(text: String) -> Control:
	var v := UI.vbox(2)
	v.add_child(UI.spacer(0, 4))
	v.add_child(UI.label(text, 15, UI.GREEN_DIM, "condb"))
	var line := ColorRect.new()
	line.color = UI.GREEN_DARK; line.custom_minimum_size.y = 1; line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(line)
	return v

func _show_detail() -> void:
	for c in _detail.get_children():
		_detail.remove_child(c); c.queue_free()
	if _sel == "" or not DB.recipes.has(_sel):
		_detail.add_child(UI.label("Select a recipe on the left.", 17, UI.GREEN_DIM))
		for b in [_b_craft, _b_all, _b_dis]: b.disabled = true
		if not _noted: _msg.text = ""
		_b_all.text = "CRAFT ALL"
		_b_dis.visible = false
		return
	var r: Dictionary = DB.recipes[_sel]
	var item := out_id(_sel)
	var d: Dictionary = DB.item(item)
	var tip := UI.item_tooltip({"id": item, "n": 1})
	var top := UI.hbox(14)
	var box := UI.inset(6)
	box.tooltip_text = tip
	box.add_child(UI.icon_rect(DB.icon(item), 72))
	top.add_child(box)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(String(r.get("name", _sel)).to_upper(), 26, UI.BRASS, "condb"))
	var res := UI.label("Makes %d x %s      in pack: %d" % [out_n(_sel), d.get("name", item), G.count_item(G.player, item)], 16, UI.GREEN)
	res.tooltip_text = tip
	res.mouse_filter = Control.MOUSE_FILTER_STOP
	tv.add_child(res)
	tv.add_child(UI.label("%s   -   %s %s" % [String(r.get("cat", "")), Rules.item_rarity({"id": item}).capitalize(), String(d.get("type", "item"))], 15, UI.GREEN_DIM))
	top.add_child(tv)
	_detail.add_child(top)
	if String(r.get("desc", "")) != "":
		var dl := UI.label(String(r["desc"]), 16, UI.GREEN_DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(dl)
	_detail.add_child(_section("INGREDIENTS (HAVE / NEED)"))
	for e in r["in"]:
		var have := _count(e[0])
		_detail.add_child(_req_row(DB.icon(e[0]), DB.item(e[0]).get("name", e[0]), "%d / %d" % [have, int(e[1])], have >= int(e[1]), UI.item_tooltip({"id": e[0], "n": 1})))
	if not r.get("tools", []).is_empty():
		_detail.add_child(_section("TOOLS (NOT USED UP)"))
		for t in r["tools"]:
			var ok := has_tool(t)
			_detail.add_child(_req_row(DB.icon(t), DB.item(t).get("name", t), "ready" if ok else "missing", ok, UI.item_tooltip({"id": t, "n": 1})))
	_detail.add_child(_section("REQUIREMENTS"))
	var s = r.get("skill")
	if s is Array and s.size() > 1:
		var mine := Rules.skill(G.player, s[0])
		_detail.add_child(_req_row(null, "Skill: %s %d" % [DB.skills.get(s[0], {}).get("name", s[0]), int(s[1])], "yours: %d" % mine, mine >= int(s[1]), DB.skills.get(s[0], {}).get("desc", "")))
	else:
		_detail.add_child(_req_row(null, "Skill: none", "ok", true))
	var st := String(r.get("station", ""))
	if st == "":
		_detail.add_child(_req_row(null, "Station: none, can be made anywhere", "ok", true))
	else:
		var here := at_station(st)
		var via := " (using %s)" % DB.item(PORTABLE[st]).get("name", "") if here and not Array(station.split(",")).has(st) else ""
		_detail.add_child(_req_row(null, "Station: %s%s" % [STATION_NAMES.get(st, st.capitalize()), via], "here" if here else "not here", here, STATION_NEED.get(st, "")))
	_detail.add_child(_req_row(null, "Time: %s" % _dur(int(r.get("time", 10))), "+%d XP" % xp_for(_sel), true))
	# buttons
	var why := problems(_sel)
	var n := max_craftable(_sel)
	_b_craft.disabled = not why.is_empty()
	_b_craft.tooltip_text = "\n".join(why) if not why.is_empty() else "Make %d x %s. Takes %s." % [out_n(_sel), d.get("name", item), _dur(int(r.get("time", 10)))]
	_b_all.disabled = n < 1
	_b_all.text = "CRAFT ALL (x%d)" % n if n > 0 else "CRAFT ALL"
	_b_all.tooltip_text = "\n".join(why) if n < 1 else "Make %d batches (%d x %s). Takes %s." % [n, n * out_n(_sel), d.get("name", item), _dur(n * int(r.get("time", 10)))]
	_b_dis.visible = can_salvage_type(_sel)
	if _b_dis.visible:
		var sw := salvage_problems(_sel)
		var parts: Array = []
		for e in salvage_yield(_sel): parts.append("%d x %s" % [int(e[1]), DB.item(e[0]).get("name", e[0])])
		_b_dis.disabled = not sw.is_empty()
		_b_dis.tooltip_text = ("\n".join(sw) + "\n" if not sw.is_empty() else "") + "Take apart %d x %s. Returns: %s." % [out_n(_sel), d.get("name", item), ", ".join(parts)]
	if not _noted:
		_msg.add_theme_color_override("font_color", UI.GREEN_DIM)
		_msg.text = "" if why.is_empty() else String(why[0]) + ("  (and %d more, see the red entries above)" % (why.size() - 1) if why.size() > 1 else "")

func _note(text: String, bad: bool) -> void:
	if bad: Audio.sfx("ui_error")
	if _msg == null: return
	_noted = true
	_msg.add_theme_color_override("font_color", UI.RED if bad else UI.AMBER)
	_msg.text = text

func _on_craft() -> void:
	if _sel != "": craft(_sel, 1)

func _on_craft_all() -> void:
	if _sel != "": craft(_sel, maxi(1, max_craftable(_sel)))

func _on_disassemble() -> void:
	if _sel != "": disassemble(_sel)
