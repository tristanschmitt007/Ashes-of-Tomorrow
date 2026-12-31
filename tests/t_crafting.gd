extends Node
## Supplies, loot tables, recipes and the crafting window.
##   timeout 120 ~/tools/godot --headless --path . -- --test=t_crafting 2>&1 | grep -v -E "ALSA|alsa|dummy"
## Prints CRAFTING OK only when every check passed.
var main
var fails: Array = []
var checks := 0

const ITEM_TYPES := ["weapon", "armor", "ammo", "med", "food", "drink", "misc", "material", "book", "quest", "tech", "mutagen"]
const NEED_TABLES := ["locker", "desk", "medicine_cabinet", "toolbox", "crate", "kitchen", "safe", "corpse_civilian", "footlocker_military", "lab",
	"drop_beast", "drop_insect", "drop_robot", "drop_brute", "drop_raider",
	"stock_general", "stock_weapons", "stock_medic", "stock_food", "stock_tech", "stock_scrap", "stock_caravan"]
const OTHER_FILES := ["weapons.json", "armor.json", "ammo.json"]      # written by another agent while this test was made

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails.append(what)
		print("  FAIL ", what)
	return cond

func n_of(id: String) -> int: return G.count_item(G.player, id)

func _inst(id: String) -> Dictionary:
	for it in G.player["inv"]:
		if it["id"] == id: return it
	return {"id": id, "n": 0}

func _thrown(id: String) -> bool:
	## grenades and fire bottles stack like ammunition (weapons agent), so they carry no uid
	return (DB.item(id).get("weapon", {}).get("flags", []) as Array).has("thrown")

func _parses(src: String) -> bool:
	var e := Expression.new()
	return e.parse(src) == OK

func _fresh_player() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 10 * 60

func _ready() -> void:
	await get_tree().process_frame
	_fresh_player()
	var unknown := {}                       # id -> where it is referenced
	# ------------------------------------------------------------ 1. supplies
	var sup: Dictionary = DB.read_json("res://data/items/supplies.json", {})
	ok(sup.size() >= 70, "supplies.json has at least 70 items (has %d)" % sup.size())
	var seen := {}
	for f in DirAccess.get_files_at("res://data/items"):
		if not f.ends_with(".json"): continue
		var d = DB.read_json("res://data/items/" + f, {})
		ok(d is Dictionary and not d.is_empty(), "data/items/%s is valid JSON" % f)
		if not (d is Dictionary): continue
		for id in d:
			if seen.has(id) and (f == "supplies.json" or seen[id] == "supplies.json"): ok(false, "item id '%s' defined in both %s and %s" % [id, seen[id], f])
			seen[id] = f
	var types := {}
	for id in sup:
		var d: Dictionary = sup[id]
		ok(DB.items.has(id), "supply item loaded: " + id)
		ok(String(d.get("name", "")) != "" and String(d.get("desc", "")) != "", "%s has name and desc" % id)
		ok(ITEM_TYPES.has(d.get("type", "")), "%s has a valid type" % id)
		ok(not ["weapon", "armor", "ammo"].has(d.get("type", "")) and not d.has("weapon") and not d.has("armor"), "%s is not a weapon, armour or ammunition" % id)
		ok(d.has("weight") and d.has("value"), "%s has weight and value" % id)
		ok(FileAccess.file_exists("res://assets/ui/icons/%s.png" % d.get("icon", id)), "%s icon exists (%s)" % [id, d.get("icon", id)])
		types[d.get("type", "")] = int(types.get(d.get("type", ""), 0)) + 1
		var u: Dictionary = d.get("use", {})
		for s in u.get("cure", []): ok(DB.statuses.has(s), "%s cures a known status (%s)" % [id, s])
		for s in u.get("status", []): ok(DB.statuses.has(s[0]), "%s applies a known status (%s)" % [id, s[0]])
		for ef in u.get("do", []) + d.get("read_do", []): ok(_parses(ef), "%s effect parses: %s" % [id, ef])
		if d.get("type", "") == "book": ok(String(d.get("text", "")) != "" and d.get("read_do", []).size() > 0, "%s is readable and has read_do" % id)
	print("SUPPLIES ", sup.size(), " by type ", types)
	# every consumable and book can really be used without a script error
	var used := 0
	for id in sup:
		var d: Dictionary = sup[id]
		if not d.has("use") and not d.has("text"): continue
		G.player["hp"] = 9999
		G.add_item(G.player, G.make_item(id, 1))
		var before := n_of(id)
		ok(G.use_item(G.player, _inst(id)), "use_item works for " + id)
		if d.has("use") and bool(d["use"].get("keep", false)): continue      # takes what it needs itself (wood: campfire_build(), tests/t_fire.gd)
		if d.has("use") and not String(d["use"].get("do", [""])[0]).begins_with("repair("): ok(n_of(id) == before - 1, "%s is consumed when used" % id)
		used += 1
	ok(G.flag("read_book_surgery") and int(G.player["skill_pts"].get("medicine", 0)) >= 4, "reading a skill book trains the skill once")
	print("USED ", used, " consumables and books")
	# repair kits (extension G.repair): refunded when nothing to repair, otherwise raise condition
	_fresh_player()
	G.player["eq"]["weapon"] = G.make_item("pistol_9mm", 1)
	G.player["eq"]["weapon"]["cond"] = 100
	G.add_item(G.player, G.make_item("repair_kit_weapon", 1))
	G.use_item(G.player, _inst("repair_kit_weapon"))
	ok(n_of("repair_kit_weapon") == 1, "repair kit is handed back when the weapon is in perfect condition")
	G.player["eq"]["weapon"]["cond"] = 50.0
	G.use_item(G.player, _inst("repair_kit_weapon"))
	ok(n_of("repair_kit_weapon") == 0 and int(G.player["eq"]["weapon"]["cond"]) == 90, "repair kit restores 40 condition (now %s)" % str(G.player["eq"]["weapon"]["cond"]))
	# ------------------------------------------------------------ 2. loot tables
	var loot: Dictionary = DB.read_json("res://data/loot/common.json", {})
	ok(loot.size() >= NEED_TABLES.size(), "common.json loaded (%d tables)" % loot.size())
	for t in NEED_TABLES: ok(loot.has(t) and DB.loot.has(t), "loot table exists: " + t)
	for t in loot:
		var td: Dictionary = loot[t]
		ok(td.has("rolls") and td.get("items") is Array and td["items"].size() > 0, "loot table %s has rolls and items" % t)
		for e in td.get("items", []) + td.get("always", []):
			var id := String(e[0])
			if id == "": continue
			if id.begins_with("@"): ok(DB.loot.has(id.substr(1)), "%s nests an existing table %s" % [t, id])
			elif not DB.items.has(id): unknown[id] = "loot " + t
	_fresh_player()
	var rolled := 0
	for t in loot:
		var got := 0
		var bad := ""
		for i in 200:
			for it in G.roll_loot(t):
				got += 1
				if not (it is Dictionary) or not DB.items.has(it.get("id", "")) or int(it.get("n", 0)) < 1: bad = str(it)
				elif (DB.item(it["id"]).has("weapon") or DB.item(it["id"]).has("armor")) and not it.has("uid") and not _thrown(it["id"]): bad = "no uid: " + str(it)
		rolled += got
		ok(bad == "", "loot table %s rolls only valid items %s" % [t, bad])
		ok(got > 0, "loot table %s yields something in 200 rolls" % t)
	print("LOOT ", loot.size(), " tables, ", rolled, " items rolled in ", loot.size() * 200, " rolls")
	# ------------------------------------------------------------ 3. recipes
	var rec: Dictionary = DB.read_json("res://data/recipes/core.json", {})
	ok(rec.size() >= 50, "core.json has at least 50 recipes (has %d)" % rec.size())
	var by_skill := {}
	for id in rec:
		var r: Dictionary = rec[id]
		ok(DB.recipes.has(id), "recipe loaded: " + id)
		ok(String(r.get("name", "")) != "" and String(r.get("cat", "")) != "" and String(r.get("desc", "")) != "" and int(r.get("time", 0)) > 0, "%s has name, cat, desc, time" % id)
		ok(r.get("out") is Array and r["out"].size() == 2 and int(r["out"][1]) >= 1, "%s has out [item, n]" % id)
		ok(r.get("in") is Array and r["in"].size() > 0, "%s has ingredients" % id)
		ok(["", "workbench", "chem", "campfire"].has(r.get("station", "")), "%s has a valid station" % id)
		if r.has("skill"):
			ok(DB.skills.has(r["skill"][0]), "%s uses a known skill" % id)
			by_skill[r["skill"][0]] = int(by_skill.get(r["skill"][0], 0)) + 1
		var refs: Array = [r["out"][0]] + r.get("tools", [])
		for e in r["in"]: refs.append(e[0])
		for x in refs:
			if not DB.items.has(x): unknown[x] = "recipe " + id
	for s in ["engineering", "science", "medicine", "survival", "explosives"]: ok(int(by_skill.get(s, 0)) >= 3, "recipes need the skill %s (%d)" % [s, int(by_skill.get(s, 0))])
	print("RECIPES ", rec.size(), " by skill ", by_skill)
	# unknown ids: tolerated only while the weapon / armour / ammunition files of the other agent are not all there
	var missing_files: Array = []
	for f in OTHER_FILES:
		if not FileAccess.file_exists("res://data/items/" + f): missing_files.append(f)
	if unknown.is_empty(): print("UNKNOWN IDS none")
	else:
		print("UNKNOWN IDS ", unknown)
		if missing_files.is_empty(): ok(false, "unknown item ids although weapons.json, armor.json and ammo.json exist: %s" % str(unknown.keys()))
		else: print("  tolerated: not yet written files of the weapons agent: ", missing_files)
	# ------------------------------------------------------------ 4. crafting through the window
	_fresh_player()
	var p: Dictionary = G.player
	for s in ["engineering", "science", "medicine", "survival", "explosives"]: p["skill_pts"][s] = 30      # enough for the basic recipes used below
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	G.ctx = {}
	gs.open_window("crafting")
	var win = gs.window
	if not ok(win != null and gs.window_name == "crafting", "crafting window opens"):
		_finish(); return
	ok(win.station == "", "key K / plain open = field crafting (station '%s')" % win.station)
	ok(win.recipes().size() >= 50, "window lists at least 50 valid recipes (%d)" % win.recipes().size())
	ok(win._rows.size() == win.recipes().size(), "every valid recipe has a row in the list")
	# (a) field recipe with the CRAFT button: bandage = 3 cloth -> 2 bandages, 10 min, 4 XP
	G.give("cloth", 7, true)
	var t0 := int(G.state["time"]); var x0 := int(p["xp"]); var b0 := n_of("bandage"); var c0 := n_of("cloth")
	win._select("r_bandage")
	ok(not win._b_craft.disabled, "CRAFT button enabled for bandage")
	win._b_craft.pressed.emit()
	ok(n_of("bandage") == b0 + 2 and n_of("cloth") == c0 - 3, "bandage: +2 bandages, -3 cloth (bandage %d, cloth %d)" % [n_of("bandage"), n_of("cloth")])
	ok(int(G.state["time"]) == t0 + 10, "bandage: 10 minutes pass (%d)" % (int(G.state["time"]) - t0))
	ok(int(p["xp"]) > x0 and int(p["xp"]) - x0 == int(4 * (1.0 + Rules.mod(p, "xp_pct") / 100.0)), "bandage: grants 4 XP (%d)" % (int(p["xp"]) - x0))
	# (b) refused: missing ingredient
	t0 = int(G.state["time"]); x0 = int(p["xp"])
	G.remove_item(p, "wood", 99)
	ok(win.craft("r_splint") == 0 and n_of("splint") == 0, "splint without wood is refused")
	ok(" ".join(win.problems("r_splint")).find("Missing: 2 x Wood") >= 0, "reason names the missing ingredient: %s" % str(win.problems("r_splint")))
	win._select("r_splint")
	ok(win._b_craft.disabled and win._b_all.disabled, "CRAFT buttons disabled without ingredients")
	# (c) refused: wrong place (workbench recipe in the field), missing tool, missing skill
	G.give("scrap_metal", 12, true)
	var k0 := n_of("knife")
	ok(win.craft("r_knife") == 0 and n_of("knife") == k0, "knife (workbench) is refused in the field")
	ok(" ".join(win.problems("r_knife")).find("workbench") >= 0, "reason names the station: %s" % str(win.problems("r_knife")))
	G.give("wire", 6, true)
	G.remove_item(p, "tool_kit", 99)
	ok(win.craft("r_lockpick") == 0 and " ".join(win.problems("r_lockpick")).find("Missing tool") >= 0, "lockpicks without a tool kit are refused")
	G.give("gunpowder", 2, true)
	p["skill_pts"]["explosives"] = -50
	ok(win.craft("r_fuse_cord") == 0 and " ".join(win.problems("r_fuse_cord")).find("Requires Explosives") >= 0, "fuse cord without the skill is refused: %s" % str(win.problems("r_fuse_cord")))
	p["skill_pts"]["explosives"] = 30
	ok(int(G.state["time"]) == t0 and int(p["xp"]) == x0, "refused crafting costs no time and gives no XP")
	# (d) at a workbench through G.craft_at: knife = 2 scrap + 1 cloth, 40 min
	gs.close_window()
	G.craft_at("workbench")
	win = gs.window
	ok(win != null and win.station == "workbench", "craft_at('workbench') opens the window at a workbench")
	ok(not G.ctx.has("station"), "the station is used once")
	t0 = int(G.state["time"]); x0 = int(p["xp"]); var s0 := n_of("scrap_metal")
	ok(win.craft("r_knife") == 1 and n_of("knife") == k0 + 1 and n_of("scrap_metal") == s0 - 2, "knife crafted at the workbench")
	ok(int(G.state["time"]) == t0 + 40 and int(p["xp"]) > x0, "knife: 40 minutes pass and XP is granted")
	var knife = null
	for it in p["inv"]:
		if it["id"] == "knife": knife = it
	ok(knife != null and knife.has("uid") and int(knife.get("cond", 0)) == 100, "crafted weapon is a proper instance (uid, condition)")
	# (e) disassemble the knife again: returns 1 scrap metal, 20 min
	win._select("r_knife")
	ok(win._b_dis.visible and not win._b_dis.disabled, "DISASSEMBLE offered for the knife")
	t0 = int(G.state["time"]); s0 = n_of("scrap_metal")
	win._b_dis.pressed.emit()
	ok(n_of("knife") == k0 and n_of("scrap_metal") == s0 + 1 and int(G.state["time"]) == t0 + 20, "disassemble: knife gone, 1 scrap metal back, 20 minutes")
	ok(not win.can_salvage_type("r_boil_water") and not win.disassemble("r_boil_water"), "food and drink cannot be disassembled")
	ok(win.craft("r_cook_meat") == 0, "campfire recipe is refused at a workbench")
	# (f) campfire, CRAFT ALL: 3 raw meat -> 3 roast meat, 60 min
	gs.close_window()
	G.craft_at("campfire")
	win = gs.window
	ok(win != null and win.station == "campfire", "craft_at('campfire') opens the window at a campfire")
	G.give("meat_raw", 3, true)
	t0 = int(G.state["time"]); x0 = int(p["xp"]); var m0 := n_of("meat_cooked")
	win._select("r_cook_meat")
	ok(win.max_craftable("r_cook_meat") == 3 and win._b_all.text == "CRAFT ALL (x3)", "CRAFT ALL shows the batch count (%s)" % win._b_all.text)
	win._b_all.pressed.emit()
	ok(n_of("meat_cooked") == m0 + 3 and n_of("meat_raw") == 0, "CRAFT ALL: 3 roast meat, no raw meat left")
	ok(int(G.state["time"]) == t0 + 60 and int(p["xp"]) - x0 == int(9 * (1.0 + Rules.mod(p, "xp_pct") / 100.0)), "CRAFT ALL: 60 minutes, 3 x 3 XP (%d min, %d xp)" % [int(G.state["time"]) - t0, int(p["xp"]) - x0])
	# (g) a later plain open is field crafting again; chemistry needs a bench or the portable set
	gs.close_window()
	gs.open_window("crafting")
	win = gs.window
	ok(win.station == "", "opening with K after craft_at is field crafting again")
	G.give("vodka", 1, true)
	G.remove_item(p, "chem_set", 99)
	ok(win.craft("r_solvent") == 0, "chemistry is refused in the field")
	G.give("chem_set", 1, true)
	ok(win.craft("r_solvent") == 1 and n_of("chem_solvent") == 1 and n_of("chem_set") == 1, "the Field Chemistry Set works as a chemistry bench and is not used up")
	# (g2) a weapon used as ingredient: the worst piece goes, the good one stays; thrown weapons come out as a stack
	gs.close_window()
	G.craft_at("workbench")
	win = gs.window
	if DB.recipes.has("r_knuckles_spiked") and win.valid("r_knuckles_spiked") and win.valid("r_molotov"):
		G.remove_item(p, "knuckles", 99)
		var good := G.make_item("knuckles", 1, "rare")
		var worn := G.make_item("knuckles", 1)
		worn["cond"] = 20
		G.add_item(p, good); G.add_item(p, worn)
		p["skill_pts"]["engineering"] = 60
		G.give("tool_kit", 1, true)
		ok(win.craft("r_knuckles_spiked") == 1 and n_of("knuckles") == 1 and p["inv"].has(good) and not p["inv"].has(worn), "weapon ingredient: the worn piece is used, the rare one is kept")
		G.give("bottle_empty", 2, true); G.give("chem_solvent", 2, true)
		var mo := n_of("molotov")
		ok(win.craft("r_molotov", 2) == 2 and n_of("molotov") == mo + 2, "fire bottles: 2 crafted (%d)" % (n_of("molotov") - mo))
	else:
		print("  NOTE weapon-ingredient checks skipped: knuckles / molotov recipes not available")
	gs.close_window()
	gs.open_window("crafting")
	win = gs.window
	# (h) search and category filter
	win._search = "bandage"; win._rebuild_list()
	ok(win._rows.has("r_bandage") and win._rows.has("r_medkit") and not win._rows.has("r_knife"), "search finds recipes by name and by ingredient")
	win._search = ""; win._set_cat("Cooking")
	var only_cooking := true
	for id in win._rows:
		if DB.recipes[id].get("cat", "") != "Cooking": only_cooking = false
	ok(only_cooking and win._rows.size() >= 5, "category filter shows only that category (%d rows)" % win._rows.size())
	# (i) old props: window('crafting') used from a prop next to the player = workbench; stale or other props = field
	gs.close_window()
	var ph: Vector2i = gs.map.player.hex
	G.ctx = {"prop": {"prop": "workbench", "x": ph.x + 1, "y": ph.y, "use": ["window('crafting')"]}}
	G.window("crafting")
	ok(gs.window != null and gs.window.station == "workbench", "window('crafting') from a workbench prop = workbench")
	gs.close_window()
	G.ctx = {"prop": {"prop": "workbench", "x": ph.x + 30, "y": ph.y, "use": ["window('crafting')"]}}
	gs.open_window("crafting")
	ok(gs.window.station == "", "a workbench used earlier, now far away = field crafting")
	gs.close_window()
	G.ctx = {"prop": {"prop": "locker", "x": ph.x, "y": ph.y, "container": {}}}
	gs.open_window("crafting")
	ok(gs.window.station == "", "another prop in the context = field crafting")
	gs.close_window()
	# (j) the real Eisenheim workbench, used the way the map does it
	var bench = null
	for pid in gs.map.props:
		if gs.map.props[pid]["def"].get("prop", "") == "workbench" and gs.map.props[pid]["def"].has("use"): bench = gs.map.props[pid]
	if ok(bench != null, "Eisenheim has a usable workbench prop"):
		gs.map.player.teleport(gs.map.free_hex_near(Vector2i(int(bench["def"]["x"]), int(bench["def"]["y"]) + 1)))
		gs.map.interact(bench)
		ok(gs.window != null and gs.window_name == "crafting" and gs.window.station == "workbench", "using the Eisenheim workbench opens crafting at a workbench (use = %s)" % str(bench["def"]["use"]))
		gs.close_window()
		gs.map.player.teleport(gs.map.free_hex_near(Vector2i(int(bench["def"]["x"]) - 12, int(bench["def"]["y"]) + 8)))
		gs.open_window("crafting")
		ok(gs.window != null and gs.window.station == "", "walking away and pressing K is field crafting again")
		gs.close_window()
	_finish()

func _finish() -> void:
	print("CHECKS ", checks, "  FAILED ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty(): print("CRAFTING OK")
	else: print("CRAFTING FAILED")
	get_tree().quit()
