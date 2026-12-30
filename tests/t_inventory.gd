extends Node
## Inventory and barter test (headless):  godot --headless --path . -- --test=t_inventory
## Prints "INVENTORY OK" only when every check passed.
var main
var fails := 0
var checks := 0

const Inv := preload("res://scripts/ui/windows/inventory.gd")
const Barter := preload("res://scripts/ui/windows/barter.gd")

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func _click(btn := MOUSE_BUTTON_LEFT, dbl := false, shift := false) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = btn; e.pressed = true; e.double_click = dbl; e.shift_pressed = shift
	return e

func _find(c: Dictionary, id: String) -> Variant:
	for it in c["inv"]:
		if it["id"] == id: return it
	return null

func _row(w, it: Dictionary, tag := "") -> Variant:
	var rows: Array = w._rows if tag == "" else w._rows[tag]
	for r in rows:
		if is_instance_valid(r) and r is Inv.Row and is_same(r.inst, it): return r
	return null

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _save(path: String) -> void:
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _shots(gs: GameScreen, dir: String) -> void:
	## Layout screenshots (needs a display):  ... -- --test=t_inventory --shot=/tmp/a30
	var p: Dictionary = G.player
	G.give("medkit", 2); G.give_random("rifle_hunting", "epic"); G.give("leather_armor"); G.give("tool_kit"); G.give("scrap_metal", 4)
	G.give("book_clockwork"); G.give("death_certificate"); G.give_random("machete", "legendary"); G.give("ammo_rifle", 30)
	G.add_companion("mara_voss")
	p["eq"]["weapon"]["cond"] = 62
	p["hp"] = int(p["hp"]) - 9
	gs.open_window("inventory")
	var w = gs.window
	w._select(_find(p, "rifle_hunting"))
	await _save(dir + "/inv_sel.png")
	w._select(_find(p, "leather_armor"))
	w._context(_find(p, "leather_armor"))
	await _save(dir + "/inv_menu.png")
	w._menu.hide()
	w._drop(_find(p, "ammo_9mm"))
	await _save(dir + "/inv_amount.png")
	gs.close_window()
	DB.loot["t_inv_stock"] = {"rolls": 0, "items": [], "always": [["medkit", 3], ["ammo_9mm", 40], ["machete", 1], ["leather_armor", 1], ["pistol_makeshift", 1], ["antirad", 2], ["canned_food", 6], ["lockpick", 2], ["shotgun_sawn", 1], ["ammo_shells", 20]]}
	var mara = gs.map.actor_by_id("mara_voss")
	mara.c["barter"] = {"stock": "t_inv_stock", "money": [150, 150], "markup": 1.4, "buys": ["weapon", "ammo", "med", "armor"], "restock_days": 2}
	G.barter("mara_voss")
	var bw = gs.window
	bw.move("theirs", _find(mara.c, "medkit"), 2)
	bw.move("theirs", _find(mara.c, "shotgun_sawn"), 1)
	bw.move("mine", _find(p, "rifle_hunting"), 1)
	bw.move("mine", _find(p, "ammo_9mm"), 10)
	await _save(dir + "/barter.png")
	get_tree().quit()

func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed
	e.position = pos; e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	get_viewport().push_input(e, true)

func _real_drag(from: Vector2, to: Vector2) -> void:
	## A real mouse drag through the viewport (press, move, release), so Godot's own drag and drop runs.
	var vp := get_viewport()
	var mm := InputEventMouseMotion.new()
	mm.position = from; mm.global_position = from
	vp.push_input(mm, true)
	_mouse_button(from, true)
	var last := from
	for i in range(1, 9):
		var pos := from.lerp(to, i / 8.0)
		mm = InputEventMouseMotion.new()
		mm.position = pos; mm.global_position = pos; mm.relative = pos - last
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mm, true)
		last = pos
		await get_tree().process_frame
	_mouse_button(to, false)
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	if _arg("shot") != "":
		await _shots(gs, _arg("shot"))
		return
	var p: Dictionary = G.player
	var m: MapView = gs.map

	# ------------------------------------------------------------ give, equip, unequip (G functions)
	print("-- equip")
	G.give("medkit", 2)
	G.give_random("rifle_hunting", "epic")
	G.give("leather_armor")
	var rifle = _find(p, "rifle_hunting")
	var leather = _find(p, "leather_armor")
	var pistol = p["eq"].get("weapon")
	ok(rifle != null and leather != null and pistol is Dictionary, "items given, pistol equipped at start")
	ok(Rules.item_rarity(rifle) == "epic" and (rifle.get("affixes", []) as Array).size() == 2, "epic rifle has two affixes")
	var w0 := Rules.inv_weight(p)
	ok(G.equip(p, rifle, "weapon"), "equip rifle into explicit slot weapon")
	ok(is_same(p["eq"].get("weapon"), rifle), "rifle is in slot weapon")
	ok(Rules.weapon(p)["name"] == DB.item_name(rifle) and Rules.weapon(p)["skill"] == "rifles", "Rules.weapon is the rifle")
	ok(Inv.index_of(p["inv"], pistol) >= 0 and Inv.index_of(p["inv"], rifle) < 0, "old pistol went back to the pack")
	ok(G.equip(p, pistol), "equip pistol (auto slot)")
	ok(is_same(p["eq"].get("weapon2"), pistol) and is_same(p["eq"].get("weapon"), rifle), "second weapon goes to weapon2")
	G.swap_weapons(p)
	ok(is_same(p["eq"].get("weapon"), pistol) and Rules.weapon(p)["skill"] == "pistols", "swap makes the pistol active")
	var jacket = p["eq"].get("armor")
	var dr0 := Rules.resist(p, "normal")
	ok(not G.equip(p, leather, "weapon"), "armour is refused by a weapon slot")
	ok(G.equip(p, leather), "equip leather armour")
	ok(p["eq"]["armor"]["id"] == "leather_armor" and Inv.index_of(p["inv"], jacket) >= 0, "armour slot holds leather, jacket in pack")
	ok(Rules.resist(p, "normal") != dr0 or Rules.ac(p) != 0, "armour values come from the new armour")
	ok(is_equal_approx(Rules.inv_weight(p), w0), "weight unchanged by equipping (%.2f vs %.2f)" % [Rules.inv_weight(p), w0])
	G.unequip(p, "armor")
	ok(not p["eq"].has("armor") and Inv.index_of(p["inv"], leather) >= 0, "unequip armour")
	G.unequip(p, "weapon")
	ok(is_same(p["eq"].get("weapon"), rifle) and not p["eq"].has("weapon2"), "unequip weapon: weapon2 moves up")
	G.unequip(p, "weapon")
	ok(Rules.weapon(p)["name"] == "Fists", "no weapon left: fists")
	G.equip(p, pistol); G.equip(p, jacket)

	# ------------------------------------------------------------ use, unload, repair
	print("-- use / unload / repair")
	p["hp"] = Rules.max_hp(p) - 25
	var hp0 := int(p["hp"])
	ok(G.use_item(p, _find(p, "medkit")), "use medkit")
	ok(int(p["hp"]) > hp0 and G.count_item(p, "medkit") == 1, "medkit heals and is used up (hp %d -> %d)" % [hp0, int(p["hp"])])
	var loaded := int(pistol.get("ammo", 0))
	var a0 := G.count_item(p, "ammo_9mm")
	ok(loaded > 0 and Inv.can_unload(pistol), "pistol is loaded")
	ok(Inv.unload(p, pistol) == loaded and int(pistol["ammo"]) == 0 and G.count_item(p, "ammo_9mm") == a0 + loaded, "unload returns the rounds to the pack")
	pistol["ammo"] = loaded; G.remove_item(p, "ammo_9mm", loaded)
	pistol["cond"] = 40
	ok(Inv.repair_block(pistol, [p]) != "" and Inv.repair(p, pistol) == 0 and int(pistol["cond"]) == 40, "no repair without tool kit and scrap")
	G.give("tool_kit"); G.give("scrap_metal", 3)
	var gain := Inv.repair_gain(p)
	ok(gain == clampi(10 + Rules.skill(p, "engineering") / 2, 10, 80) and gain >= 10, "repair gain follows engineering (%d)" % gain)
	ok(Inv.repair(p, pistol) == gain and int(pistol["cond"]) == 40 + gain, "repair raises condition to %d" % (40 + gain))
	ok(G.count_item(p, "scrap_metal") == 2 and G.count_item(p, "tool_kit") == 1, "repair uses one scrap, keeps the tool kit")
	pistol["cond"] = 97
	ok(Inv.repair(p, pistol) == 3 and int(pistol["cond"]) == 100, "repair stops at 100")
	ok(Inv.repair(p, pistol) == 0 and G.count_item(p, "scrap_metal") == 1, "perfect items are not repaired")

	# ------------------------------------------------------------ drop into a bag on the map
	print("-- drop")
	ok(m.has_method("drop_items"), "MapView.drop_items exists")
	var b0 := G.count_item(p, "bandage")
	ok(Inv.drop(p, _find(p, "bandage"), 1) == 1 and G.count_item(p, "bandage") == b0 - 1, "drop one bandage of the stack")
	var knife = _find(p, "knife")
	ok(Inv.drop(p, knife) == 1 and Inv.index_of(p["inv"], knife) < 0, "drop the knife")
	var bag = null
	for pid in m.props:
		if String(pid).begins_with("bag_"): bag = m.props[pid]
	ok(bag != null, "a bag prop lies on the map")
	if bag != null:
		var binv: Array = bag["def"]["container"]["inv"]
		ok(binv.size() == 2 and binv[0]["id"] == "bandage" and int(binv[0]["n"]) == 1 and is_same(binv[1], knife), "bag holds the bandage and the knife")
		ok(MapView.hex_dist(Vector2i(int(bag["def"]["x"]), int(bag["def"]["y"])), m.player.hex) <= 1, "bag is at the player's feet")
		ok(not m.is_blocked(m.player.hex), "bag does not block the hex")
	G.give("death_certificate", 1, true)
	ok(Inv.drop(p, _find(p, "death_certificate")) == 0 and G.count_item(p, "death_certificate") == 1, "quest items cannot be dropped")

	# ------------------------------------------------------------ inventory window
	print("-- inventory window")
	gs.open_window("inventory")
	var w = gs.window
	ok(gs.window_name == "inventory" and w != null, "inventory window opens")
	ok(w._rows.size() == (p["inv"] as Array).size(), "one row per pack entry (%d / %d)" % [w._rows.size(), (p["inv"] as Array).size()])
	w.row_input(_row(w, leather), _click())
	ok(w._sel != null and is_same(w._sel, leather), "click selects the row")
	ok(String(w._detail.text).find("COMPARED WITH") >= 0 and String(w._detail.text).find("better") >= 0, "detail compares leather with the worn jacket")
	ok(w._action_btns.has("EQUIP") and w._action_btns.has("REPAIR") and w._action_btns.has("DROP"), "action buttons for armour")
	w._action_btns["EQUIP"].pressed.emit()
	ok(is_same(p["eq"].get("armor"), leather), "EQUIP button wears the armour")
	ok(w._action_btns.has("UNEQUIP"), "equipped selection offers UNEQUIP")
	# drag and drop: rifle from the list onto slot weapon, then back from the slot into the list
	var data = _row(w, rifle)._get_drag_data(Vector2.ZERO)
	ok(data is Dictionary and is_same(data["inst"], rifle), "row gives drag data")
	ok(w._slot_boxes["weapon"]._can_drop_data(Vector2.ZERO, data) and w._slot_boxes["weapon2"]._can_drop_data(Vector2.ZERO, data), "weapon slots accept the rifle")
	ok(not w._slot_boxes["armor"]._can_drop_data(Vector2.ZERO, data) and not w._slot_boxes["head"]._can_drop_data(Vector2.ZERO, data), "armour slots refuse the rifle")
	w._slot_boxes["weapon"]._drop_data(Vector2.ZERO, data)
	ok(is_same(p["eq"].get("weapon"), rifle) and Inv.index_of(p["inv"], pistol) >= 0, "drop on slot weapon equips the rifle")
	data = w._slot_boxes["weapon"]._get_drag_data(Vector2.ZERO)
	var list_drop = w._list.get_parent()
	ok(data is Dictionary and list_drop._can_drop_data(Vector2.ZERO, data), "list accepts an equipped item")
	list_drop._drop_data(Vector2.ZERO, data)
	ok(not p["eq"].has("weapon") and Inv.index_of(p["inv"], rifle) >= 0, "drop on the list unequips")
	# the same with real mouse events: drag the rifle row onto slot weapon 2, then drag it from the slot back into the list
	await get_tree().process_frame
	await get_tree().process_frame
	await _real_drag(_row(w, rifle).get_global_rect().get_center(), w._slot_boxes["weapon2"].get_global_rect().get_center())
	ok(is_same(p["eq"].get("weapon2"), rifle), "real mouse drag from the list onto slot weapon 2 equips the rifle")
	await get_tree().process_frame
	await _real_drag(w._slot_boxes["weapon2"].get_global_rect().get_center(), list_drop.get_global_rect().get_center())
	ok(not p["eq"].has("weapon2") and Inv.index_of(p["inv"], rifle) >= 0, "real mouse drag from the slot into the list unequips")
	await get_tree().process_frame
	w.row_input(_row(w, pistol), _click(MOUSE_BUTTON_LEFT, true))
	ok(is_same(p["eq"].get("weapon"), pistol), "double click equips")
	w.slot_input(w._slot_boxes["weapon"], _click(MOUSE_BUTTON_LEFT, true))
	ok(not p["eq"].has("weapon"), "double click on a slot unequips")
	w.row_input(_row(w, pistol), _click(MOUSE_BUTTON_LEFT, true))
	# double click uses a consumable
	p["hp"] = Rules.max_hp(p) - 20
	hp0 = int(p["hp"])
	w.row_input(_row(w, _find(p, "medkit")), _click(MOUSE_BUTTON_LEFT, true))
	ok(int(p["hp"]) > hp0 and G.count_item(p, "medkit") == 0, "double click uses the medkit")
	# filter and sort
	w._set_filter("aid")
	var all_aid: bool = w._rows.size() > 0
	for r in w._rows:
		if not (r is Inv.Row) or Inv.category(r.inst) != "aid": all_aid = false
	ok(all_aid, "filter AID shows only aid items")
	w._set_filter("all")
	w._cycle_sort()
	var sorted: bool = w._sort == "name"
	for i in range(1, w._rows.size()):
		if DB.item_name(w._rows[i - 1].inst).to_lower() > DB.item_name(w._rows[i].inst).to_lower(): sorted = false
	ok(sorted, "sort by name orders the list")
	# drop a part of a stack through the amount dialog
	var ammo = _find(p, "ammo_9mm")
	var an := int(ammo["n"])
	w.row_input(_row(w, ammo), _click())
	w._action_btns["DROP"].pressed.emit()
	ok(w._amount != null and int(w._amount.max_value) == an, "DROP on a stack asks for the amount")
	w._amount.value = 5
	w._overlay_ok.pressed.emit()
	ok(G.count_item(p, "ammo_9mm") == an - 5 and w._overlay == null, "5 rounds dropped (%d -> %d)" % [an, G.count_item(p, "ammo_9mm")])
	# right click menu
	w.row_input(_row(w, rifle), _click(MOUSE_BUTTON_RIGHT))
	ok(w._menu != null and w._menu.item_count >= 3, "right click builds the action menu")
	w._menu.hide()
	# unload and repair buttons
	w.row_input(_row(w, rifle), _click())
	rifle["ammo"] = 3; rifle["cond"] = 50
	w._select(rifle)
	var r0 := G.count_item(p, "ammo_rifle")
	w._action_btns["UNLOAD"].pressed.emit()
	ok(G.count_item(p, "ammo_rifle") == r0 + 3 and int(rifle["ammo"]) == 0, "UNLOAD button")
	w._action_btns["REPAIR"].pressed.emit()
	ok(int(rifle["cond"]) == mini(100, 50 + gain), "REPAIR button (%d%%)" % int(rifle["cond"]))
	# using an item in combat goes through combat.player_use_item and costs action points
	G.give("bandage", 1, true)
	var comb: Combat = m.combat
	comb.active = true; comb.player_turn = true; comb.busy = false
	p["ap"] = 6
	p["hp"] = Rules.max_hp(p) - 10
	var bn := G.count_item(p, "bandage")
	w._use(_find(p, "bandage"))
	var ap_after := int(p["ap"])
	comb.active = false; comb.player_turn = false
	ok(ap_after == 4 and G.count_item(p, "bandage") == bn - 1, "use in combat costs 2 AP (ap %d)" % ap_after)
	# reading closes the inventory and opens the text window
	G.give("book_clockwork", 1, true)
	gs.open_window("inventory", "player")
	w = gs.window
	w.row_input(_row(w, _find(p, "book_clockwork")), _click())
	ok(w._action_btns.has("READ"), "books offer READ")
	w._action_btns["READ"].pressed.emit()
	ok(gs.window_name == "text", "READ opens the text window")
	gs.close_window()

	# ------------------------------------------------------------ companions
	print("-- companions")
	G.add_companion("mara_voss")
	ok(G.party().size() == 2, "Mara joined")
	var mara: Dictionary = G.party()[1]
	gs.open_window("inventory", "mara_voss")
	w = gs.window
	ok(is_same(w._c, mara) and w._party_btns.size() == 2, "window opens on the companion's pack")
	w.show_member(p)
	ok(is_same(w._c, p), "party selector switches back to the player")
	var mb := G.count_item(mara, "canned_food")
	var can = _find(p, "canned_food")
	var cn := int(can["n"])
	ok(w.party_accepts(mara, w.make_drag(can, "")) and not w.party_accepts(p, w.make_drag(can, "")), "companion button accepts a dragged item")
	w.party_drop(mara, w.make_drag(can, ""))
	ok(w._amount != null, "handing over a stack asks for the amount")
	w._amount.value = 1
	w._overlay_ok.pressed.emit()
	ok(G.count_item(mara, "canned_food") == mb + 1 and G.count_item(p, "canned_food") == cn - 1, "one can handed to Mara")
	ok(Inv.transfer(p, mara, _find(p, "death_certificate")) != "", "quest items are not handed over")
	w.show_member(mara)
	w.row_input(_row(w, _find(mara, "canned_food")), _click())
	ok(w._action_btns.has("GIVE TO KESSLER"), "companion pack offers GIVE TO KESSLER")
	w._action_btns["GIVE TO KESSLER"].pressed.emit()
	ok(G.count_item(p, "canned_food") == cn and G.count_item(mara, "canned_food") == mb, "can handed back to the player")
	ok(Inv.transfer(p, mara, rifle) == "" and Inv.index_of(mara["inv"], rifle) >= 0, "rifle handed to Mara")
	ok(G.equip(mara, rifle, "weapon2") and is_same(mara["eq"].get("weapon2"), rifle), "Mara equips the rifle as second weapon")
	gs.close_window()

	# ------------------------------------------------------------ barter
	print("-- barter")
	DB.loot["t_inv_stock"] = {"rolls": 0, "items": [], "always": [["medkit", 3], ["scrap_metal", 40], ["machete", 1]]}
	var mer := {"id": "t_merchant", "name": "Test Trader", "level": 3, "attrs": {}, "skills": {}, "inv": [], "eq": {}, "statuses": {}, "muts": {}, "perks": {}, "traits": [],
		"team": "neutral", "rad": 0.0, "hp": 30, "portrait": "m_merchant",
		"barter": {"stock": "t_inv_stock", "money": [200, 200], "markup": 1.5, "buys": ["weapon", "ammo", "med"], "restock_days": 2}}
	for a in Rules.ATTRS: mer["attrs"][a] = 5
	ok(Barter.restock(mer), "first trade rolls the stock")
	ok(G.count_item(mer, "medkit") == 3 and G.count_item(mer, "scrap_metal") == 40 and G.count_item(mer, "machete") == 1 and G.count_item(mer, "coin") == 200, "stock and money are in the merchant's pack")
	ok(not Barter.restock(mer), "no restock on the same day")
	# buy two medkits (static functions)
	var coins0 := G.money()
	var mk = _find(mer, "medkit")
	var price := Rules.buy_price(p, mk, 1.5)
	ok(Barter.buy_price(mer, mk) == price and price > Rules.item_value(mk), "buy price uses the merchant's markup (%d)" % price)
	G.remove_item(p, "coin", G.money())
	var res: Dictionary = Barter.execute(mer, [], [{"inst": mk, "n": 2}])
	ok(not res["ok"] and G.count_item(mer, "medkit") == 3, "no deal without tokens: %s" % res["reason"])
	G.give("coin", 500, true)
	res = Barter.execute(mer, [], [{"inst": mk, "n": 2}])
	ok(res["ok"] and int(res["diff"]) == price * 2, "buying two medkits costs %d" % (price * 2))
	ok(G.count_item(p, "medkit") == 2 and G.count_item(mer, "medkit") == 1, "medkits changed hands")
	ok(G.money() == 500 - price * 2 and G.count_item(mer, "coin") == 200 + price * 2, "tokens changed hands (player %d, merchant %d)" % [G.money(), G.count_item(mer, "coin")])
	# sell the pistol
	G.unequip(p, "weapon")
	var sp := Barter.sell_price(mer, pistol)
	ok(sp > 0 and sp == mini(Rules.sell_price(p, pistol), Rules.buy_price(p, pistol, 1.5)), "sell price from Rules.sell_price (%d)" % sp)
	var pc := G.money()
	var mc := G.count_item(mer, "coin")
	res = Barter.execute(mer, [{"inst": pistol, "n": 1}], [])
	ok(res["ok"] and int(res["diff"]) == -sp, "selling the pistol pays %d" % sp)
	ok(Inv.index_of(mer["inv"], pistol) >= 0 and Inv.index_of(p["inv"], pistol) < 0, "pistol is now in the merchant's pack")
	ok(G.money() == pc + sp and G.count_item(mer, "coin") == mc - sp, "tokens paid for the pistol")
	# things the merchant refuses or cannot pay
	res = Barter.evaluate(mer, [{"inst": _find(p, "canned_food"), "n": 1}], [])
	ok(not res["ok"], "food is not in `buys`: %s" % res["reason"])
	ok(not Barter.buys(mer, _find(p, "death_certificate")) and not Barter.buys(mer, _find(p, "coin")), "quest items and tokens are not goods")
	G.remove_item(mer, "coin", G.count_item(mer, "coin") - 1)
	res = Barter.evaluate(mer, [{"inst": _find(p, "medkit"), "n": 1}], [])
	ok(not res["ok"], "merchant without tokens cannot buy: %s" % res["reason"])
	G.add_item(mer, G.make_item("coin", 300))
	# the window: through G.barter-style argument, click rows, press OFFER
	gs.open_window("barter", {"actor": mer})
	var bw = gs.window
	ok(gs.window_name == "barter" and is_same(bw._m, mer), "barter window opens on the merchant")
	ok(bw._offer_btn.disabled, "OFFER is disabled with an empty table")
	var mach = _find(mer, "machete")
	bw.row_input(_row(bw, mach, "theirs"), _click())
	ok(Barter.offered(bw._take, mach) == 1 and _row(bw, mach, "take") != null and _row(bw, mach, "theirs") == null, "click moves the machete to their offer")
	var pm = _find(p, "medkit")
	bw.row_input(_row(bw, pm, "mine"), _click(MOUSE_BUTTON_RIGHT))
	ok(Barter.offered(bw._give, pm) == 2, "right click offers the whole stack")
	bw.row_input(_row(bw, pm, "give"), _click())
	ok(Barter.offered(bw._give, pm) == 1, "click on the offer takes one back")
	var ev: Dictionary = Barter.evaluate(mer, bw._give, bw._take)
	ok(int(ev["take"]) == Barter.buy_price(mer, mach) and int(ev["give"]) == Barter.sell_price(mer, pm), "totals: take %d, give %d" % [int(ev["take"]), int(ev["give"])])
	ok(not bw._offer_btn.disabled, "OFFER is enabled for an affordable trade")
	pc = G.money(); mc = G.count_item(mer, "coin")
	bw._offer_btn.pressed.emit()
	ok(Inv.index_of(p["inv"], mach) >= 0 and G.count_item(p, "medkit") == 1 and G.count_item(mer, "medkit") == 2, "window trade moved the goods")
	ok(G.money() == pc - int(ev["diff"]) and G.count_item(mer, "coin") == mc + int(ev["diff"]), "window trade settled %d tokens" % int(ev["diff"]))
	ok(bw._give.is_empty() and bw._take.is_empty(), "table is cleared after the deal")
	bw.move("mine", _find(p, "canned_food"), 1)
	ok(bw._give.is_empty(), "the merchant refuses goods outside `buys`")
	gs.close_window()
	# restock after restock_days: old stock replaced, money topped up
	G.state["time"] = int(G.state["time"]) + 3 * 1440
	ok(Barter.restock(mer), "restock after three days")
	ok(G.count_item(mer, "medkit") == 3 and G.count_item(mer, "machete") == 1 and Inv.index_of(mer["inv"], pistol) < 0, "fresh stock replaced the old goods")
	# barter through the dialogue context and through an actor id
	G.ctx = {"actor": mer}
	ok(is_same(Barter.resolve(""), mer) and is_same(Barter.resolve(null), mer), "empty arg = speaker of the dialogue")
	var mara_actor = m.actor_by_id("mara_voss")
	ok(mara_actor != null, "map actor 'mara_voss' exists")
	if mara_actor != null:
		ok(is_same(Barter.resolve("mara_voss"), mara_actor.c) and is_same(Barter.resolve({"actor": mara_actor}), mara_actor.c), "actor id and actor node resolve to the character")
		G.barter("mara_voss")
		ok(gs.window_name == "barter" and is_same(gs.window._m, mara_actor.c), "G.barter(id) opens the window")
		gs.close_window()
		# the dialogue option `to: "barter"` hands the Actor node over
		G.request.emit("dialogue", {"id": "mara", "actor": mara_actor})
		ok(gs.window_name == "dialogue", "dialogue with Mara opens")
		if gs.window_name == "dialogue":
			gs.window._goto("barter")
			ok(gs.window_name == "barter" and is_same(gs.window._m, mara_actor.c), "dialogue option 'barter' opens the trade with the speaker")
			G.add_item(mara_actor.c, G.make_item("pump_key", 1))
			gs.window._refresh()
			ok(_row(gs.window, _find(mara_actor.c, "pump_key"), "theirs") == null and _row(gs.window, _find(mara_actor.c, "medkit"), "theirs") != null, "quest items are not on the merchant's counter")
			G.remove_item(mara_actor.c, "pump_key", 1)
			gs.close_window()
	gs.open_window("barter", "nobody_here")
	ok(gs.window_name == "barter" and gs.window._m.is_empty(), "unknown merchant shows the empty window")
	gs.close_window()
	DB.loot.erase("t_inv_stock")

	# ------------------------------------------------------------ the bag survives leaving and re-entering the map
	print("-- bag persistence")
	var bag_id := ""
	for pid in m.props:
		if String(pid).begins_with("bag_"): bag_id = pid
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	m = gs.map
	ok(bag_id != "" and m.props.has(bag_id), "bag is restored with the map")
	if m.props.has(bag_id):
		var inv2: Array = m.props[bag_id]["def"]["container"]["inv"]
		ok(inv2.size() == 3 and inv2[2]["id"] == "ammo_9mm" and int(inv2[2]["n"]) == 5, "bag still holds bandage, knife and 5 rounds")
		m.interact(m.props[bag_id])
		ok(gs.window_name == "loot", "the bag opens as a container")
		gs.close_window()

	print("checks: %d, failed: %d" % [checks, fails])
	if fails == 0: print("INVENTORY OK")
	else: print("INVENTORY FAILED")
	get_tree().quit()
