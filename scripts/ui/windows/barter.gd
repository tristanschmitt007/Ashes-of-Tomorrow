extends Control
## Trade window. arg: {"actor": Actor node or character dict} (dialogue option `to: "barter"`), a merchant actor id
## (`G.barter('kw_trader')`), or "" / null = the speaker of the running dialogue (G.ctx["actor"]).
## Merchant data: character key `barter` {stock, money, markup, buys, restock_days} (docs/ARCHITECTURE.md section 5).
## The goods live in the merchant's own `inv`, so they persist with the actor. Static functions = trade logic (tested).

const Inv := preload("res://scripts/ui/windows/inventory.gd")
const DEFAULT_MARKUP := 1.4

# ================================================================ trade logic (static)
static func resolve(arg) -> Dictionary:
	## The merchant's character dict for a window argument ({} when nobody can be found).
	if arg is Dictionary:
		var a = arg.get("actor")
		if a is Dictionary: return a
		if a != null and is_instance_valid(a) and a.get("c") is Dictionary: return a.c
		if arg.get("c") is Dictionary: return arg["c"]
	if arg is String and arg != "":
		if G.mapview != null and is_instance_valid(G.mapview):
			var a = G.mapview.actor_by_id(arg)
			if a != null: return a.c
		var cx = G.ctx.get("actor")
		if cx is Dictionary and String(cx.get("id", "")) == arg: return cx
		if DB.actors.has(arg):                 # a trader who is not on this map (road encounter): kept in the saved sim data
			var store: Dictionary = G.state["sim"].get("merchants", {})
			if not store.has(arg): store[arg] = G.make_char(arg)
			G.state["sim"]["merchants"] = store
			return store[arg]
		return {}
	var c = G.ctx.get("actor")
	return c if (c is Dictionary and not c.is_empty()) else {}

static func terms(m: Dictionary) -> Dictionary:
	var b = m.get("barter")
	return b if b is Dictionary else {}

static func markup(m: Dictionary) -> float:
	return float(terms(m).get("markup", DEFAULT_MARKUP))

static func buys(m: Dictionary, inst: Dictionary) -> bool:
	## Does the merchant take this item? Tokens are the currency, quest items are never traded.
	if inst["id"] == "coin" or Inv.is_quest(inst): return false
	var b = terms(m).get("buys", "all")
	if b is Array: return b.has(String(DB.item(inst["id"]).get("type", "misc")))
	return true

static func restock(m: Dictionary) -> bool:
	## Rolls the stock table into the merchant's pack on the first trade and again after `restock_days`
	## (old stock is sold on; quest items stay). Returns true when new stock arrived.
	var b := terms(m)
	if not m.has("inv"): m["inv"] = []
	var now := int(G.state["time"])
	if m.has("stock_t"):
		var days := float(b.get("restock_days", 0))
		if days <= 0.0 or not b.has("stock") or now - int(m["stock_t"]) < int(days * 1440.0): return false
		var inv: Array = m["inv"]
		for i in range(inv.size() - 1, -1, -1):
			if not Inv.is_quest(inv[i]): inv.remove_at(i)
	m["stock_t"] = now
	if b.has("stock"):
		for it in G.roll_loot(String(b["stock"])): G.add_item(m, it)
	var mr = b.get("money")
	var want := 0
	if mr is Array and mr.size() >= 2: want = randi_range(int(mr[0]), int(mr[1]))
	elif mr is int or mr is float: want = int(mr)
	var have := G.count_item(m, "coin")
	if want > have: G.add_item(m, G.make_item("coin", want - have))
	return true

static func buy_price(m: Dictionary, inst: Dictionary) -> int:
	## What the player pays for one unit.
	return Rules.buy_price(G.player, inst, markup(m))

static func sell_price(m: Dictionary, inst: Dictionary) -> int:
	## What the player gets for one unit; never more than the merchant would charge for it.
	return mini(Rules.sell_price(G.player, inst), buy_price(m, inst))

static func offered(list: Array, inst: Dictionary) -> int:
	for e in list:
		if is_same(e["inst"], inst): return int(e["n"])
	return 0

static func offer_add(list: Array, inst: Dictionary, n: int) -> void:
	## Adds n units of an instance to an offer list (negative n takes them back); clamps to the stack size.
	var have := int(inst.get("n", 1))
	for e in list:
		if is_same(e["inst"], inst):
			e["n"] = clampi(int(e["n"]) + n, 0, have)
			if int(e["n"]) <= 0: list.erase(e)
			return
	if n > 0: list.append({"inst": inst, "n": mini(n, have)})

static func evaluate(m: Dictionary, give: Array, take: Array) -> Dictionary:
	## give: what the player hands over, take: what the player wants; entries {inst, n}.
	## Returns {give, take, diff (> 0: the player pays, < 0: the merchant pays), ok, reason}.
	var gv := 0
	var tv := 0
	var r := {"give": 0, "take": 0, "diff": 0, "ok": true, "reason": ""}
	for e in give:
		if not buys(m, e["inst"]):
			r["ok"] = false
			r["reason"] = "%s does not buy %s." % [String(m.get("name", "The trader")), DB.item_name(e["inst"])]
		gv += sell_price(m, e["inst"]) * int(e["n"])
	for e in take: tv += buy_price(m, e["inst"]) * int(e["n"])
	var diff := tv - gv
	r["give"] = gv; r["take"] = tv; r["diff"] = diff
	if not r["ok"]: return r
	if give.is_empty() and take.is_empty():
		r["ok"] = false; r["reason"] = "Nothing is on the table."
	elif diff > 0 and G.count_item(G.player, "coin") < diff:
		r["ok"] = false; r["reason"] = "You are %d tokens short." % (diff - G.count_item(G.player, "coin"))
	elif diff < 0 and G.count_item(m, "coin") < -diff:
		r["ok"] = false; r["reason"] = "%s cannot pay %d tokens. Ask for goods instead." % [String(m.get("name", "The trader")), -diff]
	return r

static func execute(m: Dictionary, give: Array, take: Array) -> Dictionary:
	## Carries the trade out when evaluate() says ok: goods change hands, the difference is paid in tokens.
	var r := evaluate(m, give, take)
	if not r["ok"]: return r
	for e in give:
		var part := Inv.take(G.player["inv"], e["inst"], int(e["n"]))
		if not part.is_empty(): G.add_item(m, part)
	for e in take:
		var part := Inv.take(m["inv"], e["inst"], int(e["n"]))
		if not part.is_empty(): G.add_item(G.player, part)
	var diff := int(r["diff"])
	if diff > 0:
		G.remove_item(G.player, "coin", diff)
		G.add_item(m, G.make_item("coin", diff))
	elif diff < 0:
		G.remove_item(m, "coin", -diff)
		G.add_item(G.player, G.make_item("coin", -diff))
	G.changed.emit()
	return r

# ================================================================ window
var _gs
var _m: Dictionary = {}
var _give: Array = []                   # player's offer: [{inst, n}]
var _take: Array = []                   # merchant's offer
var _cols := {}                         # tag -> VBoxContainer
var _rows := {}                         # tag -> [Row]
var _heads := {}                        # tag -> Label
var _you: Label
var _them: Label
var _status: RichTextLabel
var _offer_btn: Button

func open(gs, arg) -> void:
	_gs = gs
	_m = resolve(arg)
	var who := String(_m.get("name", "")).to_upper()
	var w := UI.make_window("TRADE" + ((": " + who) if who != "" else ""), Vector2(1500, 800), gs.close_window)
	add_child(w["root"])
	if _m.is_empty() or is_same(_m, G.player):
		_m = {}
		w["body"].add_child(UI.label("There is nobody here to trade with.", 20, UI.GREEN_DIM))
		return
	if restock(_m): G.say("%s lays out the goods." % String(_m.get("name", "The trader")), "dim")
	var v := UI.vbox(8)
	w["body"].add_child(v)
	var top := UI.hbox(12)
	_you = UI.label("", 17, UI.GREEN)
	top.add_child(_you)
	var sp := UI.spacer(0, 0, false)
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	_them = UI.label("", 17, UI.GREEN)
	top.add_child(_them)
	v.add_child(top)
	v.add_child(HSeparator.new())
	var h := UI.hbox(10)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	for t in ["mine", "give", "take", "theirs"]:
		var cv := UI.vbox(4)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.custom_minimum_size = Vector2(330, 0)
		var hd := UI.label("", 17, UI.BRASS, "condb")
		cv.add_child(hd)
		_heads[t] = hd
		var box: Control
		if t == "give" or t == "take": box = UI.inset(6)
		else: box = UI.vbox(0)
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var list := UI.vbox(1)
		box.add_child(UI.scroll(list))
		cv.add_child(box)
		_cols[t] = list
		_rows[t] = []
		h.add_child(cv)
	v.add_child(HSeparator.new())
	var bot := UI.hbox(12)
	_status = UI.rich("", 17, true)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.custom_minimum_size = Vector2(0, 50)
	bot.add_child(_status)
	bot.add_child(UI.button("CLEAR", _clear, 120, "Take everything off the table."))
	_offer_btn = UI.button("OFFER", _offer, 170, "Propose the trade. The difference is paid in ration tokens.")
	bot.add_child(_offer_btn)
	v.add_child(bot)
	v.add_child(UI.label("Left click: move one.   Shift + click: move ten.   Right click: move the whole stack.", 14, UI.GREEN_DIM))
	_refresh()

func _side_items(c: Dictionary) -> Array:
	## Tradeable pack entries: no tokens (they are the currency); a merchant never puts quest items on the counter.
	var out: Array = []
	for it in Inv.sorted_items(c, "all", "type"):
		if it["id"] == "coin" or (Inv.is_quest(it) and not is_same(c, G.player)): continue
		out.append(it)
	return out

func _fill(tag: String, entries: Array) -> void:
	## entries: [inst, count, right text, dimmed]
	for r in _rows[tag]:
		if is_instance_valid(r): r.queue_free()
	_rows[tag] = []
	for e in entries:
		var r := Inv.Row.new()
		r.compact = true
		r.setup(self, e[0], int(e[1]), String(e[2]), tag, true)
		if e[3]: r.modulate = Color(1, 1, 1, 0.45)
		_cols[tag].add_child(r)
		_rows[tag].append(r)
	if entries.is_empty():
		var l := UI.label("(nothing)", 15, UI.GREEN_DARK.lightened(0.2))
		_cols[tag].add_child(l)
		_rows[tag].append(l)

func _refresh() -> void:
	if _m.is_empty(): return
	var mine: Array = []
	for it in _side_items(G.player):
		var left := int(it.get("n", 1)) - offered(_give, it)
		if left > 0:
			var ok := buys(_m, it)
			mine.append([it, left, str(sell_price(_m, it)) if ok else "--", not ok])
	_fill("mine", mine)
	var gv: Array = []
	for e in _give: gv.append([e["inst"], e["n"], str(sell_price(_m, e["inst"]) * int(e["n"])), false])
	_fill("give", gv)
	var tk: Array = []
	for e in _take: tk.append([e["inst"], e["n"], str(buy_price(_m, e["inst"]) * int(e["n"])), false])
	_fill("take", tk)
	var theirs: Array = []
	for it in _side_items(_m):
		var left := int(it.get("n", 1)) - offered(_take, it)
		if left > 0: theirs.append([it, left, str(buy_price(_m, it)), false])
	_fill("theirs", theirs)
	var r := evaluate(_m, _give, _take)
	var nm := String(_m.get("name", "Trader"))
	_heads["mine"].text = "YOUR PACK  (they pay, each)"
	_heads["give"].text = "YOU OFFER  = %d" % int(r["give"])
	_heads["take"].text = "%s OFFERS  = %d" % [nm.split(" ")[0].to_upper(), int(r["take"])]
	_heads["theirs"].text = "THEIR GOODS  (price, each)"
	_you.text = "YOU: %d tokens     Trading %d     Load %.1f / %.0f kg" % [G.count_item(G.player, "coin"), Rules.skill(G.player, "trading"), Rules.inv_weight(G.player), Rules.carry_cap(G.player)]
	_them.text = "%s: %d tokens" % [nm.to_upper(), G.count_item(_m, "coin")]
	var diff := int(r["diff"])
	var line := "An even trade."
	if diff > 0: line = "You pay %s tokens." % UI.col(str(diff), UI.AMBER)
	elif diff < 0: line = "You receive %s tokens." % UI.col(str(-diff), Inv.GOOD)
	if _give.is_empty() and _take.is_empty(): line = UI.col("Put goods on the table: click an item in your pack or in their goods.", UI.GREEN_DIM)
	elif not r["ok"]: line += "\n" + UI.col(String(r["reason"]), UI.RED)
	_status.text = line
	_offer_btn.disabled = not r["ok"]

func row_input(row, ev: InputEventMouseButton) -> void:
	var n := 1
	if ev.button_index == MOUSE_BUTTON_RIGHT: n = 99999
	elif ev.shift_pressed: n = 10
	move(String(row.tag), row.inst, n)

func move(tag: String, inst: Dictionary, n := 1) -> void:
	## Moves n units of the clicked row across: "mine" -> offer, "give" -> back, "theirs" -> their offer, "take" -> back.
	match tag:
		"mine":
			if not buys(_m, inst):
				G.say("%s is not interested in that." % String(_m.get("name", "The trader")), "dim"); Audio.sfx("ui_error")
				return
			offer_add(_give, inst, n)
		"give": offer_add(_give, inst, -n)
		"theirs": offer_add(_take, inst, n)
		"take": offer_add(_take, inst, -n)
	_refresh()

func _clear() -> void:
	_give.clear()
	_take.clear()
	_refresh()

func _offer() -> void:
	var r := execute(_m, _give, _take)
	if not r["ok"]:
		G.say(String(r["reason"]), "bad"); Audio.sfx("ui_error")
		_refresh()
		return
	var diff := int(r["diff"])
	if diff > 0: G.say("Deal. You pay %d tokens." % diff, "loot")
	elif diff < 0: G.say("Deal. You receive %d tokens." % -diff, "loot")
	else: G.say("Deal.", "loot")
	Audio.sfx("coins")
	_give.clear()
	_take.clear()
	_refresh()
