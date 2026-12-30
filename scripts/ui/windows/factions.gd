extends Control
## Factions window (A29): where the player stands with every power of the wasteland, and what follows from it.
## Opened from the journal (tab FACTIONS, button DOSSIERS) or by the script effect window('factions').
## arg: optional faction id to show first.
## The rules behind every line shown here live in scripts/systems/factions.gd.
## Functions tests and other scripts may call on the open window:
##   ids() -> Array of faction ids listed      select(f)      selected() -> String      texts() -> Array of all text shown

const Fac = preload("res://scripts/systems/factions.gd")
const LEVEL_COLOR := {-2: Color("ff5a48"), -1: Color("ffb648"), 0: Color("2fa860"), 1: Color("56ff8a"), 2: Color("56ff8a"), 3: Color("b6ff6a"), 4: Color("ffd24a")}
## Who takes people in, and where: [flag set at the first meeting, who and where, entry quest].
const RECRUITERS := {
	"directorate": ["fa_met_raabe", "Enumerator-Sergeant Gesine Raabe, at the census table inside the Eisenheim gate", "fa_dir_entry"],
	"free_cities": ["fa_met_brahm", "Factor Leontine Brahm, at the second market stall in Eisenheim", "fa_fc_entry"],
	"children_of_ash": ["fa_met_kilian", "Brother Kilian, at the pump house fence in Eisenheim", "fa_ash_entry"],
	"archive": ["fa_met_halm", "Reader Quirin Halm, by the toll clock at Kreuzweg", "fa_arc_entry"],
	"scrap_kings": ["fa_met_volz", "\"Brake\" Henner Volz, behind the workshop in Eisenheim", "fa_sk_entry"],
	"roots": ["fa_met_soltau", "Planter Imke Soltau, at the fence of the green in Kreuzweg", "fa_roots_entry"]}

var _gs = null
var _sel := ""
var _rows := {}                 # faction id -> Button
var _list: VBoxContainer
var _detail: VBoxContainer
var _btns: HBoxContainer
var _coat: Label

# ---------------------------------------------------------------- opening
func open(gs, arg) -> void:
	_gs = gs
	Fac.watch()
	var w := UI.make_window("FACTIONS", Vector2(1240, 780), _close)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	_coat = UI.label("", 17, UI.AMBER, "condb")
	head.add_child(_coat); head.move_child(_coat, 1)
	var h := UI.hbox(16)
	w["body"].add_child(h)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 400
	_list = UI.vbox(2)
	left.add_child(UI.scroll(_list))
	h.add_child(left)
	var sep := ColorRect.new()
	sep.color = UI.GREEN_DARK; sep.custom_minimum_size.x = 2; sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sep)
	var right := UI.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail = UI.vbox(5)
	right.add_child(UI.scroll(_detail))
	_btns = UI.hbox(10)
	right.add_child(_btns)
	h.add_child(right)
	if arg is String and DB.factions.has(arg): _sel = arg
	if not G.changed.is_connected(_on_changed): G.changed.connect(_on_changed)
	_rebuild()

func _close() -> void:
	if _gs != null and _gs.has_method("close_window"): _gs.close_window()
	else: queue_free()

func on_close() -> void:
	if G.changed.is_connected(_on_changed): G.changed.disconnect(_on_changed)

func _on_changed() -> void:
	if is_inside_tree(): _rebuild.call_deferred()

func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo: return
	var order := ids()
	var i := order.find(_sel)
	if ev.keycode == KEY_DOWN and i >= 0 and i < order.size() - 1:
		select(order[i + 1]); get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_UP and i > 0:
		select(order[i - 1]); get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- queries for tests
func ids() -> Array:
	## The six great powers, then the smaller ones the player has had dealings with.
	var out: Array = []
	for f in Fac.MAJOR:
		if DB.factions.has(f): out.append(f)
	var minor: Array = []
	for f in DB.factions:
		if not out.has(f) and Fac.known(f): minor.append(f)
	minor.sort_custom(func(a, b): return Fac.fname(a) < Fac.fname(b))
	return out + minor

func selected() -> String: return _sel

func select(f: String) -> void:
	if not DB.factions.has(f): return
	_sel = f
	_rebuild()

func texts(n: Node = null) -> Array:
	var out: Array = []
	if n == null: n = self
	if n is Label or n is Button or n is RichTextLabel:
		if String(n.text) != "": out.append(String(n.text))
	for c in n.get_children(): out.append_array(texts(c))
	return out

# ---------------------------------------------------------------- helpers
func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func _para(text: String, size := 17, color := UI.GREEN) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 60
	return l

func _head(text: String) -> Label:
	return UI.label(text, 19, UI.AMBER, "condb")

func _line() -> ColorRect:
	var c := ColorRect.new()
	c.color = UI.GREEN_DARK; c.custom_minimum_size.y = 2; c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _kv(k: String, v: String, color := UI.GREEN) -> HBoxContainer:
	var h := UI.hbox(10)
	var kl := UI.label(k, 17, UI.GREEN_DIM)
	kl.custom_minimum_size.x = 150
	kl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(kl)
	var vl := _para(v, 17, color)
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(vl)
	return h

static func level_color(lv: int) -> Color: return LEVEL_COLOR.get(clampi(lv, -2, 4), UI.GREEN)

static func time_str(t) -> String:
	var m := int(t)
	return "Day %d, %02d:%02d" % [m / 1440 + 1, (m / 60) % 24, m % 60]

static func names(list: Array) -> String:
	var out: Array = []
	for f in list: out.append(Fac.fname(f))
	return ", ".join(out)

static func status_word(f: String) -> String:
	## The one word on the list row: what a member of that faction would do on meeting the player.
	if Fac.hunted(f): return "HUNTED"
	return Fac.level_name(Fac.standing(f)).to_upper()

# ---------------------------------------------------------------- list
func _rebuild() -> void:
	if _list == null: return
	_clear(_list)
	_rows.clear()
	var order := ids()
	if not order.has(_sel): _sel = order[0] if not order.is_empty() else ""
	var coat := Fac.worn_uniform()
	if coat == "": _coat.text = "Plain clothes"
	elif Fac.disguise() == coat: _coat.text = "Wearing the colours of %s" % Fac.fname(coat)
	else: _coat.text = "Wearing the colours of %s (seen through)" % Fac.fname(coat)
	var minor_head := false
	_list.add_child(UI.label("THE SIX", 15, UI.GREEN_DIM, "condb"))
	for f in order:
		if not Fac.MAJOR.has(f) and not minor_head:
			minor_head = true
			_list.add_child(UI.spacer(0, 8))
			_list.add_child(UI.label("OTHER POWERS", 15, UI.GREEN_DIM, "condb"))
		var row := UI.hbox(6)
		var b := UI.screen_button(Fac.fname(f), select.bind(f), 18)
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 36
		if f == _sel:
			b.add_theme_stylebox_override("normal", UI.flat(Color(0.08, 0.3, 0.15, 0.7), UI.GREEN_DIM, 1, 5))
			b.add_theme_color_override("font_color", Color.WHITE)
		_rows[f] = b
		row.add_child(b)
		if G.member(f): row.add_child(UI.label("MEMBER", 14, UI.BRASS, "condb"))
		if Fac.bounty(f) > 0: row.add_child(UI.label("%d T" % Fac.bounty(f), 14, UI.RED, "condb"))
		var lv := Fac.standing(f)
		var sl := UI.label(status_word(f), 16, UI.RED if Fac.hunted(f) else level_color(lv), "condb")
		sl.custom_minimum_size.x = 104
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(sl)
		_list.add_child(row)
	if not minor_head:
		_list.add_child(UI.spacer(0, 8))
		_list.add_child(_para("Smaller powers are listed here once you have had dealings with them.", 15, UI.GREEN_DARK.lightened(0.25)))
	_show()

# ---------------------------------------------------------------- dossier
func _show() -> void:
	_clear(_detail)
	_clear(_btns)
	if _sel == "":
		_detail.add_child(_para("Nobody out here has made you choose a side yet.", 18, UI.GREEN_DIM))
		_btns.add_child(UI.spacer(0, 0, true))
		_btns.add_child(UI.button("JOURNAL", _to_journal, 150))
		return
	var f := _sel
	var d: Dictionary = Fac.fd(f)
	var rep := G.rep(f)
	var eff := Fac.eff_rep(f)
	var lv := Fac.standing(f)
	var major: bool = Fac.MAJOR.has(f)
	# --- name, colours, motto
	var top := UI.hbox(12)
	for key in ["main", "accent"]:
		var sw := ColorRect.new()
		sw.color = Color(String((d.get("colors", {}) as Dictionary).get(key, "#2fa860")))
		sw.custom_minimum_size = Vector2(10, 34)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(sw)
	top.add_child(UI.label(String(d.get("name", f.capitalize())), 30, UI.BRASS, "condb"))
	if G.member(f): top.add_child(UI.label("MEMBER", 17, UI.GREEN, "condb"))
	if Fac.hunted(f): top.add_child(UI.label("HOSTILE ON SIGHT", 17, UI.RED, "condb"))
	_detail.add_child(top)
	if String(d.get("motto", "")) != "": _detail.add_child(_para("\"%s\"" % String(d["motto"]), 17, UI.GREEN_DIM))
	if String(d.get("desc", "")) != "": _detail.add_child(_para(String(d["desc"]), 17))
	_detail.add_child(_line())
	# --- standing
	var sh := UI.hbox(12)
	var word := UI.label(Fac.level_name(lv).to_upper(), 24, level_color(lv), "condb")
	word.custom_minimum_size.x = 150
	sh.add_child(word)
	var bar := UI.bar(level_color(lv), Vector2(330, 16))
	bar.min_value = -100; bar.max_value = 100; bar.value = rep
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.tooltip_text = "Reputation from -100 to +100. Hunted at -60, Distrusted at -25, Accepted at +20, Trusted +40, Honoured +60, Exalted +80."
	sh.add_child(bar)
	sh.add_child(UI.label("Reputation %s%d" % ["+" if rep > 0 else "", rep], 17, UI.GREEN))
	_detail.add_child(sh)
	if eff != rep:
		var why: Array = []
		var mb := Fac.mut_bias(f)
		if mb != 0: why.append("what shows on your skin %s%d" % ["+" if mb > 0 else "", mb])
		var coat := Fac.disguise()
		if coat == f: why.append("you wear their colours")
		elif coat != "" and Fac.rivals(f).has(coat): why.append("you wear the colours of %s" % Fac.fname(coat))
		elif coat != "" and Fac.friends(f).has(coat): why.append("you wear the colours of their friends")
		_detail.add_child(_para("They treat you as %s%d: %s." % ["+" if eff > 0 else "", eff, ", ".join(why) if not why.is_empty() else "other things weigh in"], 16, UI.AMBER))
	# --- rank
	var title := Fac.title(f)
	if G.member(f):
		var ranks := 0
		for e in d.get("ranks", []):
			if int(e[0]) > 0: ranks += 1
		_detail.add_child(_kv("Rank", "%s (rank %d of %d)" % [title, Fac.rank(f), ranks] if title != "" else "Member"))
		var nx := Fac.next_rank(f)
		if not nx.is_empty(): _detail.add_child(_kv("Next step", "%s, at reputation +%d" % [nx[1], nx[0]], UI.GREEN_DIM))
	elif title != "":
		_detail.add_child(_kv("They call you", title))
		if major and rep >= 20: _detail.add_child(_kv("", "Their ranks are for members. Your name stands well, and no higher than that.", UI.GREEN_DIM))
	# --- leader, seat
	if Fac.leader_known(f) and String(d.get("leader", "")) != "": _detail.add_child(_kv("Leader", String(d["leader"])))
	else: _detail.add_child(_kv("Leader", "Not known to you yet.", UI.GREEN_DARK.lightened(0.25)))
	var hq := String(d.get("hq", ""))
	if hq != "":
		var known_hq: bool = G.state["world"]["known"].has(hq) or Fac.leader_known(f)
		_detail.add_child(_kv("Seat", String(DB.locations.get(hq, {}).get("name", hq.capitalize())) if known_hq else "Not known to you yet.", UI.GREEN if known_hq else UI.GREEN_DARK.lightened(0.25)))
	# --- relations, mutations, the door
	var riv := Fac.rivals(f)
	var fri := Fac.friends(f)
	if not riv.is_empty(): _detail.add_child(_kv("Rivals", "%s. What you do for them is counted against you here." % names(riv), UI.AMBER))
	if not fri.is_empty(): _detail.add_child(_kv("Friends", "%s. A good name with one carries a little way with the other." % names(fri)))
	var att := clampi(int(d.get("mut_attitude", 0)), -2, 2)
	_detail.add_child(_kv("Mutation", Fac.mut_text(f), UI.RED if att < 0 else (UI.GREEN if att > 0 else UI.GREEN_DIM)))
	if String(d.get("door", "")) != "" and (G.flag("fac_met_" + f) or G.member(f) or rep != 0):
		_detail.add_child(_kv("The Second Door", String(d["door"]), UI.GREEN_DIM))
	# --- consequences
	_detail.add_child(_line())
	_detail.add_child(_head("WHAT IT MEANS"))
	var eff_lines: Array = Fac.effects(f)
	if eff_lines.is_empty(): _detail.add_child(_para("Nothing, so far. They have not made up their minds about you.", 17, UI.GREEN_DIM))
	for t in eff_lines:
		var s := String(t)
		var bad := s.begins_with("Attacks") or s.begins_with("Up in arms") or s.begins_with("Bounty") or s.begins_with("No work") or s.begins_with("They have seen") or s.find("charge you +") >= 0 or s.find("pay you -") >= 0
		_detail.add_child(_para("- " + s, 17, UI.RED if bad else UI.GREEN))
	# --- bounty
	var b := Fac.bounty(f)
	if b > 0:
		_detail.add_child(_line())
		_detail.add_child(_head("AGAINST YOUR NAME: %d TOKENS" % b))
		_detail.add_child(_para("- Pay it to one of their people: %d tokens." % Fac.bounty_cost(f), 17))
		if Fac.can_cut(f): _detail.add_child(_para("- Talk it down. They will listen to that once.", 17))
		if major: _detail.add_child(_para("- Send it through a go-between, for a quarter more: %d tokens." % Fac.bounty_cost(f, true), 17))
		if b <= 150: _detail.add_child(_para("- Wait. A small sum is forgotten a little more each day.", 17))
		else: _detail.add_child(_para("- A sum this size is not forgotten.", 17, UI.AMBER))
		if Fac.hunted(f): _detail.add_child(_para("- They shoot before they talk. Their own colours would get you close enough to pay.", 17, UI.AMBER))
	elif major and rep < -40:
		_detail.add_child(_line())
		_detail.add_child(_head("A BOUGHT PEACE"))
		_detail.add_child(_para("A go-between can buy you a letter of peace: %d tokens. It makes them tolerate you. It does not make them like you." % Fac.pardon_cost(f), 17))
	# --- record
	var rec: Array = []
	for c in Fac.st()["crimes"]:
		if String(c.get("f", "")) == f: rec.append(c)
	if not rec.is_empty():
		_detail.add_child(_line())
		_detail.add_child(_head("ON RECORD"))
		for i in range(rec.size() - 1, maxi(-1, rec.size() - 7), -1):
			var c: Dictionary = rec[i]
			_detail.add_child(_para("%s   %s%s" % [time_str(c.get("t", 0)), String(c.get("text", "")), (" (%d)" % int(c["n"])) if int(c.get("n", 1)) > 1 else ""], 16, UI.AMBER))
	# --- joining
	var quest_id := ""
	if major:
		_detail.add_child(_line())
		_detail.add_child(_head("JOINING"))
		var r: Array = RECRUITERS.get(f, [])
		if G.member(f): _detail.add_child(_para("You are one of them. Membership is no secret for long: their rivals know.", 17))
		elif G.flag("left_" + f): _detail.add_child(_para("You were one of them, and left. They remember.", 17, UI.AMBER))
		elif String(d.get("join", "")) != "": _detail.add_child(_para(String(d["join"]), 17))
		if r.size() >= 3:
			quest_id = String(r[2])
			if G.flag(String(r[0])): _detail.add_child(_kv("Recruiter", String(r[1])))
			elif not G.member(f): _detail.add_child(_kv("Recruiter", "Nobody of theirs has offered you a place yet.", UI.GREEN_DARK.lightened(0.25)))
			if DB.quests.has(quest_id) and G.quest(quest_id) > 0:
				var qn := String(DB.quests[quest_id].get("name", quest_id))
				var e: Dictionary = G.state["quests"].get(quest_id, {})
				var st_text := "failed" if e.get("failed", false) else ("finished" if e.get("done", false) else "in progress")
				_detail.add_child(_kv("Entry", "%s (%s)" % [qn, st_text], UI.RED if e.get("failed", false) else UI.GREEN))
		var others: Array = []
		for o in Fac.MAJOR:
			if o != f and G.member(o) and riv.has(o): others.append(o)
		if G.member(f) and not others.is_empty():
			_detail.add_child(_para("You also belong to %s. Two masters who hate each other: one of them will find out." % names(others), 17, UI.AMBER))
	# --- buttons
	if quest_id != "" and G.has_method("quest_active") and G.has_method("quest_track") and G.call("quest_active", quest_id):
		var tracked: bool = G.has_method("quest_tracked") and String(G.call("quest_tracked")) == quest_id
		var tb := UI.button("TRACKING" if tracked else "TRACK ENTRY QUEST", _track.bind(quest_id), 240, "Show this faction's entry quest on the HUD.")
		tb.disabled = tracked
		_btns.add_child(tb)
	_btns.add_child(UI.spacer(0, 0, true))
	_btns.add_child(UI.button("JOURNAL", _to_journal, 150, "Back to the journal."))

func _track(quest_id: String) -> void:
	G.call("quest_track", quest_id)
	G.say("Tracking: %s" % String(DB.quests.get(quest_id, {}).get("name", quest_id)), "quest")
	_rebuild()

func _to_journal() -> void:
	if _gs != null and _gs.has_method("open_window"): _gs.open_window("journal", "factions")
	else: _close()
