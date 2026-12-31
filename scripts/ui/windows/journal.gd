extends Control
## Journal (key J, HUD button LOG): quests, notes, lore, bestiary, factions, statistics.
## arg: optional tab id ("quests", "notes", "lore", "bestiary", "factions", "stats").
## Callable from other code and tests: show_tab(id), select_quest(id), select_lore(id), select_creature(tpl),
## add_note(text), delete_note(note), texts().

const TABS := [["quests", "QUESTS"], ["notes", "NOTES"], ["lore", "LORE"], ["bestiary", "BESTIARY"], ["factions", "FACTIONS"], ["stats", "STATS"]]
const QUEST_CATS := [["main", "MAIN STORY"], ["side", "SIDE WORK"], ["faction", "FACTION WORK"], ["companion", "COMPANIONS"], ["mutation", "MUTATION"]]
const DTYPES := ["normal", "blunt", "fire", "energy", "electric", "poison", "psychic", "cold", "explosive"]
const DTYPE_NAME := {"normal": "Physical", "blunt": "Blunt", "fire": "Fire", "energy": "Energy", "electric": "Electric", "poison": "Poison", "psychic": "Psychic", "cold": "Cold", "explosive": "Blast"}
const STAT_NAME := {"kills": "Enemies killed", "quests": "Quests completed"}
const MUT_ATTITUDE := {-2: "Hunts the changed", -1: "Distrusts mutation", 0: "Indifferent to mutation", 1: "Accepts the changed", 2: "Reveres mutation"}

static var last_tab := "quests"

var tab := "quests"
var sel := {"quests": "", "lore": "", "bestiary": ""}
var _gs
var _content: VBoxContainer
var _tab_btn := {}
var _note_edit: LineEdit
var _frame0 := -1

func open(gs, arg) -> void:
	_gs = gs
	_frame0 = Engine.get_process_frames()
	var w := UI.make_window("JOURNAL", Vector2(1260, 770), gs.close_window)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	var at := 1
	var gap := UI.spacer(18, 0)
	head.add_child(gap); head.move_child(gap, at); at += 1
	for t in TABS:
		var b := UI.button(String(t[1]), show_tab.bind(String(t[0])), 116)
		b.toggle_mode = true
		head.add_child(b); head.move_child(b, at); at += 1
		_tab_btn[t[0]] = b
	_content = UI.vbox(8)
	w["body"].add_child(_content)
	show_tab(String(arg) if (arg is String and _tab_btn.has(arg)) else last_tab)

func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or Engine.get_process_frames() == _frame0: return
	if k.keycode == KEY_J:
		get_viewport().set_input_as_handled()
		_gs.close_window()
	elif k.keycode >= KEY_1 and k.keycode <= KEY_6:
		get_viewport().set_input_as_handled()
		show_tab(String(TABS[k.keycode - KEY_1][0]))

# ---------------------------------------------------------------- public
func show_tab(id: String) -> void:
	if not _tab_btn.has(id): id = "quests"
	tab = id
	last_tab = id
	for k in _tab_btn:
		(_tab_btn[k] as Button).set_pressed_no_signal(k == id)
		(_tab_btn[k] as Button).modulate = Color(1.15, 1.1, 0.95) if k == id else Color(0.72, 0.72, 0.72)
	_clear(_content)
	_note_edit = null
	match id:
		"quests": _tab_quests()
		"notes": _tab_notes()
		"lore": _tab_lore()
		"bestiary": _tab_bestiary()
		"factions": _tab_factions()
		"stats": _tab_stats()

func select_quest(id: String) -> void:
	sel["quests"] = id; show_tab("quests")

func select_lore(id: String) -> void:
	sel["lore"] = id; show_tab("lore")

func select_creature(tpl: String) -> void:
	sel["bestiary"] = tpl; show_tab("bestiary")

func add_note(text: String) -> bool:
	text = text.strip_edges()
	if text == "": return false
	G.state["notes"].append({"t": int(G.state["time"]), "text": text, "own": true})
	G.changed.emit()
	if tab == "notes": show_tab("notes")
	return true

func delete_note(n: Dictionary) -> void:
	G.state["notes"].erase(n)
	G.changed.emit()
	if tab == "notes": show_tab("notes")

func texts(n: Node = null) -> Array:
	## All text currently shown in the window (labels, rich text, buttons).
	var out: Array = []
	if n == null: n = self
	if n is Label or n is Button or n is RichTextLabel:
		if String(n.text) != "": out.append(String(n.text))
	for c in n.get_children(): out.append_array(texts(c))
	return out

# ---------------------------------------------------------------- helpers
static func time_str(t) -> String:
	var m := int(t)
	return "Day %d, %02d:%02d" % [m / 1440 + 1, (m / 60) % 24, m % 60]

static func standing(rep: int) -> String:
	if rep <= -60: return "Hated"
	if rep <= -20: return "Disliked"
	if rep < 20: return "Neutral"
	if rep < 60: return "Liked"
	return "Honoured"

static func standing_color(rep: int) -> Color:
	if rep <= -60: return UI.RED
	if rep <= -20: return UI.AMBER
	if rep < 20: return UI.GREEN_DIM
	return UI.GREEN

static func karma_title(k: int) -> String:
	if k >= 200: return "Lantern of the Wastes"
	if k >= 100: return "Keeper of Promises"
	if k >= 40: return "Decent Soul"
	if k > -40: return "Drifter"
	if k > -100: return "Hard Case"
	if k > -200: return "Carrion Crow"
	return "The Name They Frighten Children With"

func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _head(text: String, size := 20, color := UI.GREEN_DIM) -> Label:
	var l := UI.label(text, size, color, "condb")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	return l

func _para(text: String, size := 17, color := UI.GREEN) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func _line() -> ColorRect:
	var c := ColorRect.new()
	c.color = UI.GREEN_DARK
	c.custom_minimum_size = Vector2(2, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _row(text: String, on: bool, cb: Callable, color := UI.GREEN) -> Button:
	var b := UI.screen_button(("> " if on else "  ") + text, cb, 17)
	b.add_theme_color_override("font_color", Color.WHITE if on else color)
	if on: b.add_theme_stylebox_override("normal", UI.flat(Color(0.08, 0.3, 0.15, 0.55), UI.GREEN_DIM, 1, 5))
	return b

func _split(left_w: float) -> Array:
	## Master/detail layout: returns [list box, detail box], both scrolling.
	var h := UI.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(h)
	var lv := UI.vbox(2)
	var ls := UI.scroll(lv, Vector2(left_w, 0))
	ls.size_flags_horizontal = Control.SIZE_FILL
	h.add_child(ls)
	h.add_child(_line())
	var rv := UI.vbox(8)
	h.add_child(UI.scroll(rv))
	return [lv, rv]

func _empty(box: Control, title: String, text: String) -> void:
	box.add_child(UI.spacer(0, 30))
	var t := _head(title, 26, UI.GREEN_DIM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var p := _para(text, 17, UI.GREEN_DIM)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(p)

func _kv(box: Control, key: String, value: String, vcol := UI.GREEN, key_w := 270) -> void:
	var h := UI.hbox(10)
	var k := UI.label(key, 17, UI.GREEN_DIM)
	k.custom_minimum_size.x = key_w
	k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(k)
	h.add_child(_para(value, 17, vcol))
	box.add_child(h)

# ---------------------------------------------------------------- quests
func quest_status(id: String) -> String:
	var q: Dictionary = G.state["quests"].get(id, {})
	if q.get("failed", false): return "failed"
	if q.get("done", false): return "done"
	return "active"

func _quest_last(id: String) -> int:
	var lg: Array = G.state["quests"][id].get("log", [])
	return int(lg[lg.size() - 1].get("t", 0)) if lg.size() > 0 else 0

func _quest_ids(status: String, cat: String) -> Array:
	var known := []
	for c in QUEST_CATS: known.append(c[0])
	var out: Array = []
	for id in G.state["quests"]:
		if quest_status(id) != status: continue
		var qc: String = DB.quests.get(id, {}).get("cat", "side")
		if not known.has(qc): qc = "side"
		if qc == cat: out.append(id)
	out.sort_custom(func(a, b): return _quest_last(a) > _quest_last(b))
	return out

func _tab_quests() -> void:
	var quests: Dictionary = G.state["quests"]
	if quests.is_empty():
		_empty(_content, "NO ENTRIES", "Nothing has been asked of you yet, and you have promised nothing.\nWhat you take on will be written down here.")
		return
	var parts := _split(390)
	var lv: VBoxContainer = parts[0]
	var rv: VBoxContainer = parts[1]
	var first := ""
	var rows: Array = []
	for st in [["active", "ACTIVE", UI.AMBER], ["done", "COMPLETED", UI.GREEN], ["failed", "FAILED", UI.RED]]:
		var total := 0
		var block: Array = []
		for c in QUEST_CATS:
			var ids := _quest_ids(st[0], c[0])
			if ids.is_empty(): continue
			total += ids.size()
			block.append([c[1], ids])
		if total == 0: continue
		rows.append(["status", "%s (%d)" % [st[1], total], st[2]])
		for b in block:
			rows.append(["cat", b[0], UI.GREEN_DIM])
			for id in b[1]:
				if first == "": first = id
				rows.append(["quest", id, st[2]])
	if not quests.has(sel["quests"]): sel["quests"] = first
	for r in rows:
		match r[0]:
			"status":
				if lv.get_child_count() > 0: lv.add_child(UI.spacer(0, 10))
				lv.add_child(_head(r[1], 22, r[2]))
				lv.add_child(_line())
			"cat": lv.add_child(_head("  " + String(r[1]), 16, UI.GREEN_DIM))
			"quest":
				var id: String = r[1]
				var col: Color = UI.GREEN if quest_status(id) == "active" else (UI.GREEN_DIM if quest_status(id) == "done" else UI.RED.darkened(0.15))
				lv.add_child(_row(G.fmt(String(DB.quests.get(id, {}).get("name", id.capitalize()))), id == sel["quests"], select_quest.bind(id), col))
	_quest_detail(rv, sel["quests"])

func _quest_detail(box: VBoxContainer, id: String) -> void:
	var qd: Dictionary = DB.quests.get(id, {})
	var q: Dictionary = G.state["quests"].get(id, {})
	if q.is_empty(): return
	box.add_child(_head(G.fmt(String(qd.get("name", id.capitalize()))), 32, UI.BRASS))
	var st := quest_status(id)
	var cat_name := "SIDE WORK"
	for c in QUEST_CATS:
		if c[0] == qd.get("cat", "side"): cat_name = c[1]
	var h := UI.hbox(14)
	h.add_child(UI.label(cat_name, 16, UI.GREEN_DIM, "condb"))
	h.add_child(UI.label({"active": "ACTIVE", "done": "COMPLETED", "failed": "FAILED"}[st], 16, {"active": UI.AMBER, "done": UI.GREEN, "failed": UI.RED}[st], "condb"))
	box.add_child(h)
	if String(qd.get("giver", "")) != "":
		var g: String = qd["giver"]
		_kv(box, "Given by", String(DB.actors.get(g, {}).get("name", g)), UI.GREEN, 120)
	var l: String = G.quests().target_loc(id) if st == "active" else String(qd.get("loc", ""))
	if l != "": _kv(box, "Place", G.quests().place_text(l) if st == "active" else G.quests().place_name(l), UI.GREEN, 120)
	var pay: String = G.quests().pay_text(id)
	if pay != "": _kv(box, "Pay" if st == "active" else "Received", pay, UI.BRASS, 120)
	if String(qd.get("desc", "")) != "": box.add_child(_para(G.fmt(String(qd["desc"])), 18))
	if st == "active": _a28_tracking(box, id)      # A28: objective, counters, time left, TRACK button
	box.add_child(UI.spacer(0, 6))
	box.add_child(_head("LOG", 20, UI.GREEN_DIM))
	box.add_child(_line())
	var lg: Array = q.get("log", [])
	if lg.is_empty():
		box.add_child(_para("No entries written yet.", 16, UI.GREEN_DIM))
	for i in range(lg.size() - 1, -1, -1):
		var e: Dictionary = lg[i]
		box.add_child(UI.label(time_str(e.get("t", 0)), 15, UI.AMBER if i == lg.size() - 1 else UI.GREEN_DIM))
		box.add_child(_para(String(e.get("text", "")), 17, UI.GREEN if i == lg.size() - 1 else UI.GREEN.darkened(0.25)))
		box.add_child(UI.spacer(0, 4))

# --- A28: what the quest wants now (scripts/systems/quests.gd) and the button that puts it on the HUD.
func _a28_tracking(box: VBoxContainer, id: String) -> void:
	var s: Dictionary = G.quests().summary(id)
	if String(s["text"]) != "": _kv(box, "Objective", String(s["text"]), UI.GREEN, 120)
	for c in s["counts"]:
		var val := ("%d of %d" % [int(c["have"]), int(c["need"])]) if int(c["need"]) > 1 else (("done" if c["done"] else "open") if int(c["need"]) == 1 else str(int(c["have"])))
		_kv(box, String(c["text"]), val, UI.GREEN if c["done"] else UI.AMBER, 270)
	if int(s["left"]) >= 0: _kv(box, "Time", G.quests().left_text(int(s["left"])), UI.RED if int(s["left"]) < 360 else UI.AMBER, 120)
	var on: bool = G.quest_tracked() == id
	var h := UI.hbox(12)
	h.add_child(UI.button("STOP TRACKING" if on else "TRACK ON HUD", track_quest.bind("" if on else id), 190, "Show this quest, its objective and its counters on the HUD."))
	var l: String = G.quests().target_loc(id)
	if l != "" and DB.locations.get(l) is Dictionary:
		var mb := UI.button("SHOW ON MAP", show_place.bind(l), 170, "Open the world map at %s." % G.quests().place_name(l))
		if not G.quests().can_show(l):
			mb.disabled = true
			mb.tooltip_text = "You do not know yet where that is."
		h.add_child(mb)
	if on: h.add_child(UI.label("Shown on the HUD.", 15, UI.GREEN_DIM))
	box.add_child(h)

func show_place(loc_id: String) -> void:
	## The world map, only to look at: no walking from here, and its button leads back to this page.
	_gs.open_window("worldmap", {"show": loc_id, "back": ["journal", "quests"]})

func track_quest(id: String) -> void:
	G.quest_track(id)
	show_tab(tab)

# ---------------------------------------------------------------- notes
func _tab_notes() -> void:
	var notes: Array = G.state["notes"]
	_content.add_child(_head("NOTES (%d)" % notes.size(), 22, UI.AMBER))
	_content.add_child(_line())
	var lv := UI.vbox(4)
	_content.add_child(UI.scroll(lv))
	if notes.is_empty():
		_empty(lv, "THE PAGE IS BLANK", "Things worth remembering are written here: what people tell you, and what you write yourself below.")
	for i in range(notes.size() - 1, -1, -1):
		var n: Dictionary = notes[i]
		var h := UI.hbox(12)
		var t := UI.label(time_str(n.get("t", 0)), 15, UI.GREEN_DIM)
		t.custom_minimum_size.x = 150
		t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(t)
		h.add_child(_para(String(n.get("text", "")), 17, UI.BRASS if n.get("own", false) else UI.GREEN))
		if n.get("own", false):
			var x := UI.screen_button("[erase]", delete_note.bind(n), 14)
			x.tooltip_text = "Erase this personal note"
			x.autowrap_mode = TextServer.AUTOWRAP_OFF
			x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(x)
		lv.add_child(h)
	var row := UI.hbox(10)
	_note_edit = LineEdit.new()
	_note_edit.placeholder_text = "Write a personal note and press Enter"
	_note_edit.max_length = 300
	_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_edit.add_theme_font_size_override("font_size", 17)
	_note_edit.add_theme_color_override("font_placeholder_color", UI.GREEN_DIM.darkened(0.3))
	_note_edit.text_submitted.connect(func(_t): _submit_note())
	row.add_child(_note_edit)
	row.add_child(UI.button("ADD NOTE", _submit_note, 130))
	_content.add_child(row)

func _submit_note() -> void:
	if _note_edit == null: return
	if not add_note(_note_edit.text): return
	if _note_edit != null: _note_edit.grab_focus()

# ---------------------------------------------------------------- lore
static func lore_title(id: String) -> String:
	var d: Dictionary = DB.lore.get(id, {})
	return String(d.get("title", d.get("name", id.capitalize())))

func _tab_lore() -> void:
	var known: Dictionary = G.state["lore"]
	var total := DB.lore.size()
	var cats := {}                 # cat -> [ids found]
	var hidden := {}               # cat -> undiscovered count
	var hidden_total := 0
	for id in DB.lore:
		var c: String = DB.lore[id].get("cat", "General")
		if known.has(id):
			if not cats.has(c): cats[c] = []
			cats[c].append(id)
		else:
			hidden[c] = int(hidden.get(c, 0)) + 1
			hidden_total += 1
	for id in known:
		if not DB.lore.has(id):
			if not cats.has("Unsorted"): cats["Unsorted"] = []
			cats["Unsorted"].append(id)
	_content.add_child(_head("ARCHIVE: %d of %d records found, %d still undiscovered" % [total - hidden_total, total, hidden_total], 22, UI.AMBER))
	_content.add_child(_line())
	if cats.is_empty():
		_empty(_content, "NO RECORDS", "You have found no records of the old world yet.\nRead what you find: terminals, letters, files. %s" % ("%d records are waiting somewhere out there." % hidden_total if hidden_total > 0 else ""))
		return
	var parts := _split(390)
	var lv: VBoxContainer = parts[0]
	var rv: VBoxContainer = parts[1]
	var names: Array = cats.keys()
	names.sort()
	var first := ""
	for c in names:
		var ids: Array = cats[c]
		ids.sort_custom(func(a, b): return lore_title(a) < lore_title(b))
		if first == "": first = ids[0]
	if not known.has(sel["lore"]): sel["lore"] = first
	var other_hidden := hidden_total
	for c in names:
		if lv.get_child_count() > 0: lv.add_child(UI.spacer(0, 8))
		lv.add_child(_head(String(c).to_upper(), 19, UI.GREEN_DIM))
		lv.add_child(_line())
		for id in cats[c]:
			lv.add_child(_row(lore_title(id), id == sel["lore"], select_lore.bind(id)))
		var hn := int(hidden.get(c, 0))
		if hn > 0:
			other_hidden -= hn
			lv.add_child(UI.label("  ??? (%d undiscovered)" % hn, 15, UI.GREEN_DARK.lightened(0.25)))
	if other_hidden > 0:
		lv.add_child(UI.spacer(0, 8))
		lv.add_child(_para("%d more in subjects you know nothing about yet." % other_hidden, 15, UI.GREEN_DARK.lightened(0.25)))
	var id: String = sel["lore"]
	var d: Dictionary = DB.lore.get(id, {})
	rv.add_child(_head(lore_title(id), 30, UI.BRASS))
	rv.add_child(UI.label(String(d.get("cat", "Unsorted")).to_upper(), 16, UI.GREEN_DIM, "condb"))
	rv.add_child(_line())
	rv.add_child(_para(G.fmt(String(d.get("text", "The record itself is missing. Only the reference remains."))), 18))

# ---------------------------------------------------------------- bestiary
static func stat_char(tpl: String) -> Dictionary:
	## Light character dict of an actor template, enough for the Rules formulas (no items are rolled).
	var t: Dictionary = DB.actors.get(tpl, {})
	var c := {"level": int(t.get("level", 1)), "attrs": {}, "eq": {}, "statuses": {}, "muts": {}, "perks": t.get("perks", {}), "traits": []}
	for a in Rules.ATTRS: c["attrs"][a] = int(t.get("attrs", {}).get(a, 5))
	for k in ["hp_max", "ap_max", "ac_base", "natural", "mods", "flags"]:
		if t.has(k): c[k] = t[k]
	var eq: Dictionary = t.get("eq", {})
	for slot in eq:
		if DB.items.has(eq[slot]): c["eq"][slot] = {"id": eq[slot], "n": 1}
	return c

static func loot_names(table: String, depth := 0) -> Array:
	var out: Array = []
	var t: Dictionary = DB.loot.get(table, {})
	for e in t.get("items", []) + t.get("always", []):
		var id: String = e[0]
		if id.begins_with("@"):
			if depth < 2:
				for n in loot_names(id.substr(1), depth + 1):
					if not out.has(n): out.append(n)
		elif DB.items.has(id):
			var n: String = DB.items[id].get("name", id)
			if not out.has(n): out.append(n)
	return out

func _tab_bestiary() -> void:
	var best: Dictionary = G.state["bestiary"]
	var ids: Array = []
	var kills := 0
	for tpl in best:
		if int(best[tpl]) > 0 and String(tpl) != "":
			ids.append(tpl)
			kills += int(best[tpl])
	if ids.is_empty():
		_empty(_content, "NO FIELD NOTES", "You have not killed anything yet.\nWhat you put down is recorded here, and the more of a kind you kill, the more you learn about it.")
		return
	ids.sort_custom(func(a, b): return String(DB.actors.get(a, {}).get("name", a)) < String(DB.actors.get(b, {}).get("name", b)))
	if not ids.has(sel["bestiary"]): sel["bestiary"] = ids[0]
	var parts := _split(390)
	var lv: VBoxContainer = parts[0]
	var rv: VBoxContainer = parts[1]
	lv.add_child(_head("FIELD NOTES: %d %s, %d %s" % [ids.size(), "kind" if ids.size() == 1 else "kinds", kills, "kill" if kills == 1 else "kills"], 19, UI.AMBER))
	lv.add_child(_line())
	for tpl in ids:
		lv.add_child(_row("%s   x%d" % [DB.actors.get(tpl, {}).get("name", String(tpl).capitalize()), int(best[tpl])], tpl == sel["bestiary"], select_creature.bind(tpl)))
	_creature_detail(rv, sel["bestiary"], int(best[sel["bestiary"]]))

func _creature_detail(box: VBoxContainer, tpl: String, n: int) -> void:
	var t: Dictionary = DB.actors.get(tpl, {})
	var top := UI.hbox(18)
	box.add_child(top)
	var tex: Texture2D = null
	if String(t.get("portrait", "")) != "": tex = DB.tex("portraits/%s.png" % t["portrait"])
	var pf := UI.inset(6)
	pf.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if tex != null: pf.add_child(UI.icon_rect(tex, 150))
	else:
		var no := UI.label("NO\nIMAGE", 16, UI.GREEN_DARK.lightened(0.2))
		no.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; no.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		no.custom_minimum_size = Vector2(150, 150)
		pf.add_child(no)
	top.add_child(pf)
	var tv := UI.vbox(6)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	tv.add_child(_head(String(t.get("name", tpl.capitalize())), 32, UI.BRASS))
	var tags: Array = []
	for g in t.get("tags", []): tags.append(String(g).capitalize())
	if tags.size() > 0: tv.add_child(UI.label(", ".join(tags).to_upper(), 16, UI.GREEN_DIM, "condb"))
	tv.add_child(_para(String(t.get("desc", "Nothing is written about this one.")) if not t.is_empty() else "Whatever this was, nobody kept a record of its kind.", 18))
	tv.add_child(UI.label("Killed: %d" % n, 18, UI.AMBER))
	box.add_child(_line())
	if t.is_empty(): return
	var c := stat_char(tpl)
	# tier 1: level and hit points
	box.add_child(_head("VITALS", 19, UI.GREEN_DIM))
	if n >= 1:
		_kv(box, "Level", str(int(t.get("level", 1))), UI.GREEN, 220)
		_kv(box, "Hit points", str(Rules.max_hp(c)), UI.GREEN, 220)
	# tier 2: resistances and attack
	box.add_child(_head("DEFENCES AND ATTACK", 19, UI.GREEN_DIM))
	if n >= 3:
		var res: Array = []
		for dt in DTYPES:
			var r := int(Rules.resist(c, dt))
			var th := int(Rules.threshold(c, dt))
			if r != 0 or th != 0:
				res.append("%s %s%d%%%s" % [DTYPE_NAME[dt], "+" if r > 0 else "", r, (" (ignores %d)" % th) if th > 0 else ""])
		_kv(box, "Armour class", str(Rules.ac(c)), UI.GREEN, 220)
		_kv(box, "Resistances", ", ".join(res) if res.size() > 0 else "None worth noting", UI.GREEN, 220)
		var special: Array = []
		for f in t.get("flags", []): special.append(String(f).replace("immune_", "immune to ").replace("_", " "))
		if special.size() > 0: _kv(box, "Traits", ", ".join(special).capitalize(), UI.GREEN, 220)
		var w := Rules.weapon(c)
		var atk := "%s: %d-%d %s damage, %d AP, reach %d" % [w["name"], int(w["dmg"][0]), int(w["dmg"][1]), String(DTYPE_NAME.get(w["dtype"], w["dtype"])).to_lower(), int(w["ap"]), int(w["range"])]
		if String(w.get("status", "")) != "": atk += ", can cause %s" % String(DB.statuses.get(w["status"], {}).get("name", w["status"])).to_lower()
		_kv(box, "Natural attack" if (t.has("natural") and Rules.weapon_inst(c) == null) else "Usual weapon", atk, UI.GREEN, 220)
	else:
		box.add_child(_para("Kill %d more to learn its resistances and how it attacks." % (3 - n), 16, UI.GREEN_DARK.lightened(0.25)))
	# tier 3: loot
	box.add_child(_head("REMAINS", 19, UI.GREEN_DIM))
	if n >= 6:
		var loot: Array = loot_names(String(t.get("loot", "")))
		for e in t.get("inv", []):
			var nm: String = DB.items.get(e[0], {}).get("name", "")
			if nm != "" and not loot.has(nm): loot.append(nm)
		_kv(box, "Often carries", ", ".join(loot) if loot.size() > 0 else "Nothing worth taking", UI.GREEN, 220)
		if t.has("xp"): _kv(box, "Experience", "%d XP" % int(t["xp"]), UI.GREEN, 220)
	else:
		box.add_child(_para("Kill %d more to learn what its remains are good for." % (6 - n), 16, UI.GREEN_DARK.lightened(0.25)))

# ---------------------------------------------------------------- factions
static func faction_rank(f: Dictionary, rep: int) -> String:
	var best := ""
	var best_v := -99999
	for r in f.get("ranks", []):
		if r is Array and r.size() >= 2 and rep >= int(r[0]) and int(r[0]) > best_v:
			best_v = int(r[0]); best = String(r[1])
	return best

func _tab_factions() -> void:
	var ids: Array = DB.factions.keys()
	ids.sort_custom(func(a, b): return String(DB.factions[a].get("name", a)) < String(DB.factions[b].get("name", b)))
	var others: Array = []
	for r in G.state["rep"]:
		if not DB.factions.has(r): others.append(r)
	if ids.is_empty() and others.is_empty():
		_empty(_content, "NO STANDING", "Nobody out here has made you choose a side yet.\nThe powers of the wasteland, and what they think of you, will be listed here.")
		return
	var fhead := UI.hbox(12)                    # A29: the heading, and the way into the factions window (windows/factions.gd)
	var ftitle := _head("POWERS OF THE WASTELAND", 22, UI.AMBER)
	ftitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fhead.add_child(ftitle)
	fhead.add_child(UI.button("DOSSIERS", func(): _gs.open_window("factions"), 170, "Standing, rank, bounty and consequences, faction by faction."))
	_content.add_child(fhead)
	_content.add_child(_line())
	var lv := UI.vbox(8)
	_content.add_child(UI.scroll(lv))
	for id in ids:
		var f: Dictionary = DB.factions[id]
		var rep := G.rep(id)
		var card := UI.vbox(4)
		var h := UI.hbox(14)
		h.add_child(UI.label(String(f.get("name", String(id).capitalize())), 28, UI.BRASS, "condb"))
		if G.member(id): h.add_child(UI.label("MEMBER", 16, UI.GREEN, "condb"))
		else: h.add_child(UI.label("NOT A MEMBER", 16, UI.GREEN_DARK.lightened(0.25), "condb"))
		if G.hostile_to_player(id): h.add_child(UI.label("HOSTILE ON SIGHT", 16, UI.RED, "condb"))
		card.add_child(h)
		if String(f.get("desc", "")) != "": card.add_child(_para(String(f["desc"]), 17))
		var rh := UI.hbox(12)
		var rl := UI.label("Reputation %s%d" % ["+" if rep > 0 else "", rep], 17, UI.GREEN)
		rl.custom_minimum_size.x = 190
		rh.add_child(rl)
		var bar := UI.bar(standing_color(rep), Vector2(360, 16))
		bar.min_value = -100; bar.max_value = 100; bar.value = rep
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.tooltip_text = "From -100 (hated) to +100 (honoured)"
		rh.add_child(bar)
		rh.add_child(UI.label(standing(rep).to_upper(), 18, standing_color(rep), "condb"))
		var rk := faction_rank(f, rep)
		if rk != "": rh.add_child(UI.label("Rank: %s" % rk, 17, UI.GREEN))
		card.add_child(rh)
		var meta: Array = []
		var hq: String = f.get("hq", "")
		if hq != "": meta.append("Seat: %s" % DB.locations.get(hq, {}).get("name", hq.capitalize()))
		var leader: String = f.get("leader", "")
		if leader != "": meta.append("Leader: %s" % DB.actors.get(leader, {}).get("name", leader))
		if meta.size() > 0: card.add_child(_para("   ".join(meta), 16, UI.GREEN_DIM))
		var att := clampi(int(f.get("mut_attitude", 0)), -2, 2)
		card.add_child(_para("Mutation: %s" % MUT_ATTITUDE[att], 16, UI.RED if att < 0 else (UI.GREEN if att > 0 else UI.GREEN_DIM)))
		lv.add_child(card)
		lv.add_child(_line())
	if others.size() > 0:
		lv.add_child(_head("OTHER GROUPS", 19, UI.GREEN_DIM))
		for r in others:
			var v := G.rep(r)
			_kv(lv, String(r).capitalize(), "%s%d  %s" % ["+" if v > 0 else "", v, standing(v)], standing_color(v), 260)

# ---------------------------------------------------------------- statistics
func _tab_stats() -> void:
	var p: Dictionary = G.player
	var parts := UI.hbox(30)
	parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(parts)
	var a := UI.vbox(5)
	parts.add_child(UI.scroll(a))
	parts.add_child(_line())
	var b := UI.vbox(5)
	parts.add_child(UI.scroll(b))
	# left: the wanderer
	a.add_child(_head(String(p.get("name", "Wanderer")).to_upper(), 30, UI.BRASS))
	a.add_child(_line())
	var bgn: String = DB.backgrounds.get(p.get("background", ""), {}).get("name", "")
	if bgn != "": _kv(a, "Background", bgn)
	_kv(a, "Level", "%d  (%d XP)" % [int(p.get("level", 1)), int(p.get("xp", 0))])
	_kv(a, "Date", G.time_text())
	var days := maxi(0, (int(G.state["time"]) - G.START_TIME) / 1440)
	_kv(a, "Days survived", str(days), UI.AMBER)
	_kv(a, "Hours since that night", str(maxi(0, (int(G.state["time"]) - G.START_TIME) / 60)))
	var karma := G.karma()
	a.add_child(UI.spacer(0, 8))
	a.add_child(_head("KARMA", 20, UI.GREEN_DIM))
	a.add_child(_line())
	_kv(a, "Karma", "%s%d" % ["+" if karma > 0 else "", karma], UI.GREEN if karma >= 40 else (UI.RED if karma <= -40 else UI.GREEN_DIM))
	_kv(a, "They call you", karma_title(karma), UI.BRASS)
	a.add_child(UI.spacer(0, 8))
	a.add_child(_head("COMPANY", 20, UI.GREEN_DIM))
	a.add_child(_line())
	var comp: Array = []
	for c in G.state["companions"]: comp.append(String(c.get("name", "?")))
	_kv(a, "Travelling with", ", ".join(comp) if comp.size() > 0 else "Nobody. You walk alone.")
	var muts := 0
	for m in p.get("muts", {}): muts += 1
	_kv(a, "Mutations", str(muts) if muts > 0 else "None. Still entirely yourself.")
	_kv(a, "Ration tokens", str(G.money()))
	# right: the record
	b.add_child(_head("THE RECORD", 30, UI.BRASS))
	b.add_child(_line())
	var stats: Dictionary = G.state["stats"]
	for k in stats:
		var v = stats[k]
		if v is float or v is int:
			_kv(b, String(STAT_NAME.get(k, String(k).replace("_", " ").capitalize())), str(int(v)) if float(v) == floor(float(v)) else "%.1f" % float(v))
	var act := 0; var fail := 0
	for id in G.state["quests"]:
		var s := quest_status(id)
		if s == "active": act += 1
		elif s == "failed": fail += 1
	_kv(b, "Quests in progress", str(act))
	_kv(b, "Quests failed", str(fail))
	var kinds := 0
	for t in G.state["bestiary"]:
		if int(G.state["bestiary"][t]) > 0: kinds += 1
	_kv(b, "Kinds of creature killed", str(kinds))
	var found := 0
	for id in G.state["lore"]:
		if DB.lore.has(id): found += 1
	_kv(b, "Records found", "%d of %d" % [found, DB.lore.size()])
	_kv(b, "Notes kept", str(G.state["notes"].size()))
	var world: Dictionary = G.state["world"]
	_kv(b, "Places marked on the map", str(world.get("known", {}).size()))
	_kv(b, "Places visited", str(world.get("visited", {}).size()))
	_kv(b, "Local maps explored", str(G.state["maps"].size()))
