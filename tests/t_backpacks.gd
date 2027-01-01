extends Node
## Backpacks (headless):  godot --headless --path . -- --test=t_backpacks
## The slot "back", the packs of data/items/backpacks.json, loot and traders, companions, the pack one starts with and
## saves from before there were packs. Prints "BACKPACKS OK" only when every check passed.
const Inv := preload("res://scripts/ui/windows/inventory.gd")
const Barter := preload("res://scripts/ui/windows/barter.gd")
var main
var fails := 0

func ok(cond: bool, what: String) -> void:
	print("  ok   " if cond else "  FAIL ", what)
	if not cond: fails += 1

func _find(c: Dictionary, id: String) -> Dictionary:
	for it in c["inv"]:
		if it["id"] == id: return it
	return {}

func _packs() -> Array:
	return DB.items.keys().filter(func(i): return DB.items[i].has("pack"))

func _new(sprite := "tp_player") -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": DB.backgrounds.keys()[0], "sprite": sprite})

func _ready() -> void:
	await get_tree().process_frame
	_t_data()
	_t_rules()
	_t_loot()
	await _t_saves()
	await _t_windows()
	print("BACKPACKS OK" if fails == 0 else "%d checks failed" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _t_data() -> void:
	print("data")
	var bonus := {}
	for id in _packs():
		var d: Dictionary = DB.items[id]
		bonus[int(d["pack"]["mods"]["carry"])] = true
		ok(DB.tex("ui/icons/%s.png" % d["icon"]) != null and G.slot_for(G.make_item(id)) == "back" and float(d["weight"]) < float(d["pack"]["mods"]["carry"]) * 0.25,
			"%s: own picture, worn on the back, weighs little against what it adds" % id)
	ok(_packs().size() >= 8 and bonus.size() >= 7, "%d packs in %d sizes" % [_packs().size(), bonus.size()])
	ok(bonus.keys().max() < 60, "no pack beats the powered frames")

func _t_rules() -> void:
	print("wearing")
	_new()
	var p: Dictionary = G.player
	ok(p["eq"]["back"]["id"] == "pack_road", "the man starts with his road pack")
	var base := Rules.carry_cap(p) - 5.0
	G.add_item(p, G.make_item("pack_army"))
	ok(is_equal_approx(Rules.carry_cap(p), base + 5.0), "a pack in the pack adds nothing")
	var w := Rules.inv_weight(p)
	ok(G.equip(p, _find(p, "pack_army")) and p["eq"]["back"]["id"] == "pack_army" and G.count_item(p, "pack_road") == 1, "put on, the old one goes into the pack")
	ok(is_equal_approx(Rules.carry_cap(p), base + 25.0) and is_equal_approx(Rules.inv_weight(p), w), "+25 kg instead of +5, weight unchanged")
	ok(not G.equip(p, _find(p, "pack_road"), "armor") and not G.equip(p, _find(p, "pack_road"), "head"), "it fits no other slot")
	G.add_item(p, G.make_item("utility_vest"))
	G.equip(p, _find(p, "utility_vest"))
	ok(is_equal_approx(Rules.carry_cap(p), base + 40.0), "vest and pack add up")
	G.unequip(p, "back")
	ok(is_equal_approx(Rules.carry_cap(p), base + 15.0) and not p["eq"].has("back"), "taken off, only the vest counts")
	G.add_item(p, G.make_item("pack_day", 2))
	G.equip(p, _find(p, "pack_day"))
	ok(int(p["eq"]["back"]["n"]) == 1 and G.count_item(p, "pack_day") == 1, "one piece of a stack is worn")
	var st := Rules.skill(p, "stealth")
	G.add_item(p, G.make_item("pack_porter"))
	G.equip(p, _find(p, "pack_porter"))
	ok(Rules.skill(p, "stealth") == maxi(0, st - 15), "the porter's frame is loud")
	ok(UI.item_tooltip(G.make_item("pack_army")).contains("Uncommon Backpack") and UI.item_tooltip(G.make_item("pack_army")).contains("Carry +25 kg"), "tooltip says what it is and what it adds")
	ok("\n".join(Inv.compare_lines(p, G.make_item("pack_army"))).contains("worse"), "the list compares it with the one worn")

func _t_loot() -> void:
	print("loot and traders")
	seed(7)
	var found := {}
	var hits := 0
	for i in 600:
		for t in ["locker", "crate", "corpse_civilian", "footlocker_military"]:
			for it in G.roll_loot(t):
				if DB.item(it["id"]).has("pack"): found[it["id"]] = true; hits += 1
	ok(hits > 60 and hits < 360, "%d packs in 2400 containers" % hits)
	for t in ["stock_general", "stock_caravan", "kw_stock_general", "hd_stock_general", "rh_stock_shop", "zoo_stock", "wh_stock", "gw_stock", "dm_stock", "mn_stock"]:
		var n := 0
		for i in 60:
			for it in G.roll_loot(t):
				if DB.item(it["id"]).has("pack"): found[it["id"]] = true; n += 1
		ok(n >= 15, "%s: %d packs in 60 stocks" % [t, n])
	for i in 300:
		for it in G.roll_loot("pool_packs_trade"): found[it["id"]] = true
	var rest := _packs().filter(func(i): return not found.has(i))
	rest.sort()
	ok(rest == ["pack_pouch", "pack_road"], "every pack but the two start ones turns up (missing: %s)" % str(rest))
	ok(Barter.buys({"barter": {"buys": ["weapon", "armor"]}}, G.make_item("pack_day")), "who buys armour buys packs")

func _t_saves() -> void:
	print("saves")
	_new("tp_player_f")
	ok(G.player["eq"]["back"]["id"] == "pack_pouch", "the woman starts with her belt pouch")
	for f in ["2026-12-31_town", "2026-12-31_camp"]:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % f))
		ok(not raw["player"].get("eq", {}).has("back") and not raw["player"].has("pack0"), "%s is from before the packs" % f)
		_put("t_packs_a", raw)
		ok(G.load_game("t_packs_a"), "it loads")
		var want := "pack_pouch" if String(raw["player"].get("sprite", "")).begins_with("tp_player_f") else "pack_road"
		ok(G.player["eq"]["back"]["id"] == want, "the figure has its %s" % want)
		G.unequip(G.player, "back")
		ok(G.save_game("t_packs_b") and G.load_game("t_packs_b") and not G.player["eq"].has("back") and G.count_item(G.player, want) == 1, "taken off it stays off after the next load, and there is only one")
	for s in ["t_packs_a", "t_packs_b"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(G.save_path(s)))
	await get_tree().process_frame

func _put(slot: String, d: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(G.save_path(slot).get_base_dir()))
	var fa := FileAccess.open(G.save_path(slot), FileAccess.WRITE)
	fa.store_string(JSON.stringify(d))
	fa.close()

func _t_windows() -> void:
	print("windows")
	_new()
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	G.add_item(G.player, G.make_item("pack_army"))
	gs.open_window("inventory")
	await get_tree().process_frame
	await get_tree().process_frame
	var w = gs.window
	ok(w._slot_boxes["back"].item()["id"] == "pack_road", "the slot shows the pack")
	w.slot_drop("back", w.make_drag(_find(G.player, "pack_army"), ""))
	ok(G.player["eq"]["back"]["id"] == "pack_army", "dropped on the slot it is worn")
	ok(Inv.category(G.make_item("pack_day")) == "armor", "listed under ARMOUR")
	w._select(G.player["eq"]["back"])
	ok(w._action_btns.has("UNEQUIP"), "it can be taken off")
	gs.close_window()
	_t_load(gs.map)
	G.add_companion("mara_voss")
	var m: Dictionary = G.state["companions"][0]
	var cap := Rules.carry_cap(m)
	G.add_item(m, G.make_item("pack_day"))
	gs.open_window("companions")
	await get_tree().process_frame
	gs.window._sel = String(m["id"])
	ok(gs.window.wear(_find(m, "pack_day")) and is_equal_approx(Rules.carry_cap(m), cap + 15.0), "a companion wears one and carries more")
	gs.window.take_off("back")
	ok(is_equal_approx(Rules.carry_cap(m), cap) and G.count_item(m, "pack_day") == 1, "and takes it off")
	gs.close_window()

func _t_load(m: MapView) -> void:
	print("too much load")
	var p: Dictionary = G.player
	var px = m.ext["pathing"]
	var hx: Vector2i = m.player.hex
	var full: float = px.pace(m.player, hx)
	ok(Rules.load_pace(p) == 1.0, "within the limit nothing changes")
	G.add_item(p, G.make_item("scrap_metal", 1))
	var kg := float(DB.item("scrap_metal")["weight"])
	var room := Rules.carry_cap(p) - Rules.inv_weight(p)
	G.add_item(p, G.make_item("scrap_metal", int(ceil(room / kg)) + 1))
	var some: float = px.pace(m.player, hx)
	ok(some < full * 0.78 and some > full * 0.6, "just above it one is slower (%.2f instead of %.2f)" % [some, full])
	m.combat.active = true
	ok(px.pace(m.player, hx) >= some / 0.75 - 0.01, "not in a fight")
	m.combat.active = false
	G.add_item(p, G.make_item("pack_expedition"))
	G.equip(p, _find(p, "pack_expedition"))
	ok(is_equal_approx(px.pace(m.player, hx), full), "a bigger pack helps")
	G.add_item(p, G.make_item("scrap_metal", int(400.0 / kg)))
	ok(is_equal_approx(Rules.load_pace(p), 0.45) and px.pace(m.player, hx) > 0.0, "with far too much one still moves")
	var t0 := Time.get_ticks_usec()
	for i in 200: px.pace(m.player, hx)
	var us := (Time.get_ticks_usec() - t0) / 200.0
	ok(us < 1500.0, "costs %.0f microseconds a frame" % us)
	G.remove_item(p, "scrap_metal", 100000)
	ok(is_equal_approx(px.pace(m.player, hx), full), "put down, one runs again")
