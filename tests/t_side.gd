extends Node
## Side quests and the Last Litre (A36), headless.  godot --headless --path . -- --test=t_side
## 1. data: location, both maps, templates, stock, map_adds on eisenheim and kreuzweg, eight quests with several endings
## 2. every rh_ / sq_ dialogue is walked: targets exist, all nodes reachable, every `if` / `do` string evaluates through G.eval
## 3. the maps in the engine: actors, spawns, the 03:17 trigger, the pit and the gallery
## 4. the eight quests are played through the real dialogue window along several paths; end states are checked
## Prints SIDE OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0
const ERR := "__SQ_ERR__"
const QUESTS := ["sq_last_round", "sq_gleaners", "sq_overdue", "sq_room_three", "sq_dead_line", "sq_back_lot", "sq_road_tax", "sq_long_distance"]
const MAPS := ["roadhouse", "roadhouse_under"]

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)
	return cond

func ev(expr, where: String):
	var r = G.eval(expr, ERR)
	ok(not (r is String and r == ERR), "script error in %s: %s" % [where, str(expr)])
	return r

func mine(id) -> bool: return String(id).begins_with("rh_") or String(id).begins_with("sq_")

# ---------------------------------------------------------------- game setup
func new_game(map_id: String, d: Dictionary = {}, pts: Dictionary = {}, coins := 0) -> void:
	if gs != null and gs.map != null:
		gs.close_window()
		gs.map.queue_free()
		gs.map = null
		await get_tree().process_frame
	G.reset()
	var ch := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}
	ch.merge(d, true)
	G.state["player"] = G.new_player(ch)
	for a in d.get("attrs", {}): G.player["attrs"][a] = d["attrs"][a]
	for s in pts: G.player["skill_pts"][s] = int(pts[s])
	G.state["time"] = 10 * 60
	if coins > 0: G.give("coin", coins, true)
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await go(map_id)

func go(map_id: String, spawn := "default") -> void:
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	m = gs.map

func settle(map_id: String) -> bool:
	## after an effect asked for another map: wait until the GameScreen has it
	for i in 30:
		if gs.map != null and gs.map.id == map_id: break
		await get_tree().process_frame
	gs.close_window()
	m = gs.map
	return ok(m != null and m.id == map_id, "now on map " + map_id)

func talk(actor_id: String) -> bool:
	gs.close_window()
	var a = m.actor_by_id(actor_id)
	if not ok(a != null, "actor on map: " + actor_id): return false
	m.talk(a)
	return ok(gs.window != null and gs.window_name == "dialogue", "dialogue opens for " + actor_id)

func use_prop(prop_id: String) -> bool:
	gs.close_window()
	if not ok(m.props.has(prop_id), "prop on map: " + prop_id): return false
	m.interact(m.props[prop_id])
	return true

func node() -> String:
	if gs.window == null or gs.window_name != "dialogue": return ""
	return String(gs.window._node_id)

func visible() -> Array:
	var out: Array = []
	if gs.window == null or gs.window_name != "dialogue": return out
	for e in gs.window._cur: out.append(G.fmt(String(e[0].get("text", ""))))
	return out

func has_opt(prefix: String) -> bool:
	for t in visible():
		if String(t).begins_with(prefix): return true
	return false

func pick(prefix: String) -> bool:
	if gs.window == null or gs.window_name != "dialogue":
		return ok(false, "no dialogue open for option: " + prefix)
	for e in gs.window._cur:
		if G.fmt(String(e[0].get("text", ""))).begins_with(prefix):
			if not ok(bool(e[2]), "option enabled: %s (node %s)" % [prefix, node()]): return false
			gs.window._choose(e[0], int(e[1]))
			return true
	return ok(false, "option visible: '%s' in node %s; have %s" % [prefix, node(), str(visible())])

func path(steps: Array) -> bool:
	for s in steps:
		if not pick(String(s)): return false
	return true

func weaken(s: String, below: int) -> void:
	## test device: a character who is plainly bad at something, whatever the attributes give
	if G.skill(s) >= below: G.player["skill_pts"][s] = int(G.player["skill_pts"].get(s, 0)) - (G.skill(s) - below + 1)
	ok(G.skill(s) < below, "%s is below %d (%d)" % [s, below, G.skill(s)])

func stage(q: String) -> int: return G.quest(q)
func coins() -> int: return G.money()
func step_to(x: int, y: int) -> void:
	gs.close_window()
	m.player.teleport(Vector2i(x, y))
	m._on_player_step()

# ---------------------------------------------------------------- 1. data
func test_data() -> void:
	print("-- data")
	var loc: Dictionary = DB.locations.get("roadhouse", {})
	ok(loc.get("map", "") == "roadhouse" and loc.get("spawn", "") == "from_world" and loc.get("known", false) == true, "location roadhouse: map, spawn, known from the start")
	ok(loc.get("region", "") == "iron_basin", "location roadhouse lies in the Iron Basin")
	var eis: Dictionary = DB.locations.get("eisenheim", {})
	var km := Vector2(float(loc.get("x", 0)) - float(eis.get("x", 0)), float(loc.get("y", 0)) - float(eis.get("y", 0))).length() / 1.25
	ok(km > 10.0 and km < 30.0, "the roadhouse is within a day's walk of Eisenheim (%.0f km)" % km)
	for mid in MAPS:
		var def: Dictionary = DB.map(mid)
		if not ok(not def.is_empty(), "map definition loads: " + mid): continue
		ok(def.get("spawns", {}).has("default"), mid + ": spawn default")
		var seen := {}
		for a in def.get("actors", []):
			ok(not seen.has(a.get("id", "")), "unique actor id " + str(a.get("id", "")))
			seen[a.get("id", "")] = true
			var tpl: String = a.get("tpl", "")
			if not ok(DB.actors.has(tpl), "actor template exists: " + tpl): continue
			var t: Dictionary = DB.actors[tpl]
			ok(DB.manifests["chars"].has(t.get("sprite", "")), "sprite exists for %s: %s" % [tpl, t.get("sprite", "")])
			var dlg: String = a.get("dialogue", t.get("dialogue", ""))
			if dlg != "": ok(DB.dialogues.has(dlg), "dialogue exists: " + dlg)
			elif mine(tpl): ok((t.get("barks", []) as Array).size() > 0, "actor without dialogue has barks: " + tpl)
		for p in def.get("props", []):
			if p.has("dialogue"): ok(DB.dialogues.has(p["dialogue"]), "prop dialogue exists: " + str(p["dialogue"]))
			if p.get("container") is Dictionary:
				for e in p["container"].get("items", []): ok(DB.items.has(e[0]), "container item exists: " + str(e[0]))
				if p["container"].has("loot"): ok(DB.loot.has(p["container"]["loot"]), "container loot table exists: " + str(p["container"]["loot"]))
			if p.has("prop"): ok(DB.manifests["props"].has(p["prop"]), "prop sprite in manifest: " + str(p["prop"]))
		for z in def.get("zones", []):
			if z.has("roof"): ok(DB.manifests["roofs"].has("%s_%dx%d" % [z["roof"], int(z["w"]), int(z["h"])]), "roof in manifest: %s %dx%d" % [z["roof"], int(z["w"]), int(z["h"])])
	var rh: Dictionary = DB.map("roadhouse")
	ok(rh.get("biome", "") == "overgrown", "roadhouse biome is overgrown")
	var want := {"w_gas_pump": 2, "sign_gas": 1, "sign_motel": 1, "w_phonebooth": 1, "w_jukebox": 1, "w_fridge": 1, "w_tow_truck": 1, "w_newsbox": 1}
	var have := {}
	for p in rh.get("props", []): have[p.get("prop", "")] = int(have.get(p.get("prop", ""), 0)) + 1
	for k in want: ok(int(have.get(k, 0)) >= int(want[k]), "roadhouse has %d x %s (found %d)" % [want[k], k, int(have.get(k, 0))])
	var zones := {}
	for z in rh.get("zones", []): zones[z["id"]] = true
	for z in ["rh_diner", "rh_shop", "rh_garage", "rh_motel_a", "rh_motel_b", "rh_canopy"]: ok(zones.has(z), "roadhouse zone: " + z)
	var edges := 0
	for e in rh.get("exits", []):
		if String(e.get("to", "")) == "world": edges += 1
	ok(edges >= 2, "roadhouse has world exits at both ends of the motorway")
	# templates, stock, items
	var merchants := 0
	for tpl in DB.actors:
		if not mine(tpl): continue
		var t: Dictionary = DB.actors[tpl]
		ok(DB.manifests["chars"].has(t.get("sprite", "")), "sprite exists for %s" % tpl)
		if t.has("portrait"): ok(ResourceLoader.exists("res://assets/portraits/%s.png" % t["portrait"]), "portrait exists for " + tpl)
		for slot in t.get("eq", {}): ok(DB.items.has(t["eq"][slot]), "equipment item exists: " + str(t["eq"][slot]))
		for e in t.get("inv", []): ok(DB.items.has(e[0]), "inventory item exists: " + str(e[0]))
		if t.has("loot"): ok(DB.loot.has(t["loot"]), "loot table exists: " + str(t["loot"]))
		if t.has("barter"):
			merchants += 1
			var st: String = t["barter"].get("stock", "")
			if ok(DB.loot.has(st), "stock table exists: " + st):
				for e in DB.loot[st].get("items", []) + DB.loot[st].get("always", []):
					if not String(e[0]).begins_with("@"): ok(DB.items.has(e[0]), "stock item exists: %s in %s" % [e[0], st])
				ok(G.roll_loot(st).size() >= 4, "stock table rolls goods: " + st)
	ok(merchants == 4, "four merchants (found %d)" % merchants)
	for id in DB.items:
		if mine(id): ok(ResourceLoader.exists("res://assets/ui/icons/%s.png" % DB.items[id].get("icon", id)), "icon exists for " + str(id))
	# map_adds reach the two old maps
	var ids := {}
	for a in DB.map("eisenheim").get("actors", []): ids[a.get("id", "")] = true
	for p in DB.map("eisenheim").get("props", []): ids[p.get("id", "")] = true
	for t in DB.map("eisenheim").get("triggers", []): ids[t.get("id", "")] = true
	for k in ["sq_dora", "sq_kurt", "sq_gate_table", "sq_road_sign", "sq_t_south", "sq_t_wicket", "sq_t_pump"]: ok(ids.has(k), "map_adds on eisenheim: " + k)
	ids = {}
	for a in DB.map("kreuzweg").get("actors", []): ids[a.get("id", "")] = true
	for k in ["sq_clerk", "sq_provost"]: ok(ids.has(k), "map_adds on kreuzweg: " + k)
	var per_loc := {}
	for q in QUESTS:
		if not ok(DB.quests.has(q), "quest exists: " + q): continue
		ok(DB.quests[q].get("cat", "") == "side", "quest cat side: " + q)
		per_loc[DB.quests[q].get("loc", "")] = int(per_loc.get(DB.quests[q].get("loc", ""), 0)) + 1
		var ends := 0
		for s in DB.quests[q]["stages"]:
			if DB.quests[q]["stages"][s].get("done", false): ends += 1
		ok(ends >= 3, "%s has at least three different endings (%d)" % [q, ends])
	ok(per_loc.get("eisenheim", 0) == 2 and per_loc.get("kreuzweg", 0) == 2 and per_loc.get("roadhouse", 0) == 4, "quests spread over eisenheim, kreuzweg and the roadhouse: " + str(per_loc))

# ---------------------------------------------------------------- 2. dialogues and scripts
func _tpl_for(dlg_id: String) -> String:
	for tpl in DB.actors:
		if mine(tpl) and DB.actors[tpl].get("dialogue", "") == dlg_id: return tpl
	return ""

func test_scripts() -> void:
	print("-- dialogues and scripts (throwaway state, no map)")
	G.reset()
	print("   (self-check of the error detector: the next two engine errors about sq_selfcheck are intended)")
	var bad1 = G.eval("sq_selfcheck_no_such_call()", ERR)
	var bad2 = G.eval("sq_selfcheck(", ERR)
	ok(bad1 is String and bad1 == ERR and bad2 is String and bad2 == ERR, "the error detector catches a failing and an unparsable script string")
	G.state["player"] = G.new_player({"name": "Throwaway", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.give("coin", 5000, true)
	var n_dlg := 0
	var n_nodes := 0
	var n_expr := 0
	var n_dumb := 0
	var rx := RegEx.new()
	rx.compile("(?:give|take|has_item)\\('([^']+)'")
	var rq := RegEx.new()
	rq.compile("quest(?:_set|_done)?\\('([^']+)'(?:, (\\d+))?")
	for did in DB.dialogues:
		if not mine(did): continue
		n_dlg += 1
		var d: Dictionary = DB.dialogues[did]
		var nodes: Dictionary = d.get("nodes", {})
		var tpl := _tpl_for(did)
		G.ctx = {"actor": G.make_char(tpl) if tpl != "" else {}, "prop": {}}
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % d.get("portrait", "computer")), "dialogue portrait exists: " + did)
		var stack: Array = []
		var st = d.get("start", "start")
		if st is Array:
			ok(not (st[st.size() - 1] as Dictionary).has("if"), did + ": start list ends with a default")
			for e in st:
				stack.append(e["to"])
				if e.has("if"): ev(e["if"], did + ".start"); n_expr += 1
		else: stack.append(st)
		var reach := {}
		var dumb_here := false
		while stack.size() > 0:
			var nid: String = stack.pop_back()
			if nid == "end" or nid == "barter" or reach.has(nid): continue
			if not ok(nodes.has(nid), "%s: target node exists: %s" % [did, nid]): continue
			reach[nid] = true
			var nd: Dictionary = nodes[nid]
			var where := "%s.%s" % [did, nid]
			var t = nd.get("text", "")
			if t is Array:
				ok(not (t[t.size() - 1] is Dictionary and (t[t.size() - 1] as Dictionary).has("if")), where + ": text list ends with a default")
				for e in t:
					if e is Dictionary and e.has("if"): ev(e["if"], where); n_expr += 1
			else: ok(String(t) != "", where + ": has text")
			ok((nd.get("options", []) as Array).size() > 0 or nd.has("goto"), where + ": has options")
			var all: Array = nd.get("do", []).duplicate()
			var has_dumb := false
			var dumb_exit := false
			for o in nd.get("options", []):
				ok(o.has("to") and String(o.get("text", "")) != "", where + ": option has text and target")
				stack.append(o.get("to", "end"))
				if o.has("fail"): stack.append(o["fail"])
				if o.has("if"): ev(o["if"], where); n_expr += 1
				if o.has("skill"): ok(DB.skills.has(o["skill"][0]), where + ": skill exists " + str(o["skill"][0]))
				if o.has("attr"): ok(Rules.ATTRS.has(o["attr"][0]), where + ": attribute exists " + str(o["attr"][0]))
				if o.get("to", "") == "barter": ok(tpl != "" and DB.actors[tpl].has("barter"), where + ": barter option belongs to a merchant")
				if o.get("dumb", false): has_dumb = true; dumb_here = true
				if (o.get("dumb", false) or o.get("any", false)) and not o.has("if") and not o.has("skill") and not o.has("attr") and not o.has("cost"): dumb_exit = true
				all.append_array(o.get("do", []))
				all.append_array(o.get("fail_do", []))
			if has_dumb: ok(dumb_exit, where + ": a slow character always has a way out of this node")
			for e in all:
				for mt in rx.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s: item exists: %s" % [where, mt.get_string(1)])
				for mt in rq.search_all(String(e)):
					if ok(DB.quests.has(mt.get_string(1)), "%s: quest exists: %s" % [where, mt.get_string(1)]) and mt.get_string(2) != "":
						ok(DB.quests[mt.get_string(1)]["stages"].has(mt.get_string(2)), "%s: quest stage exists: %s %s" % [where, mt.get_string(1), mt.get_string(2)])
				ev(e, where); n_expr += 1
		for nid in nodes: ok(reach.has(nid), "%s: node reachable: %s" % [did, nid])
		n_nodes += nodes.size()
		if dumb_here: n_dumb += 1
	ok(n_dlg >= 20, "side dialogues found: %d" % n_dlg)
	ok(n_dumb >= 12, "dialogues with a voice for slow characters: %d" % n_dumb)
	for q in QUESTS:
		for s in DB.quests[q]["stages"]:
			var sd: Dictionary = DB.quests[q]["stages"][s]
			ok(String(sd.get("log", "")).length() > 40, "%s stage %s has a log text" % [q, s])
			for e in sd.get("do", []):
				for mt in rx.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s.%s: item exists: %s" % [q, s, mt.get_string(1)])
				ev(e, "%s.%s" % [q, s]); n_expr += 1
	for mid in ["roadhouse", "roadhouse_under", "eisenheim", "kreuzweg"]:
		var def: Dictionary = DB.map(mid)
		var own: bool = MAPS.has(mid)
		if own:
			for e in def.get("first_enter", []) + def.get("on_enter", []): ev(e, mid + ".first_enter"); n_expr += 1
		for p in def.get("props", []):
			if not own and not mine(p.get("id", "")): continue
			if p.has("if"): ev(p["if"], mid + " prop.if"); n_expr += 1
			if p.has("req"): ev(p["req"], mid + " prop.req"); n_expr += 1
			for e in p.get("use", []) if p.get("use") is Array else []: ev(e, mid + " prop.use " + str(p.get("id", ""))); n_expr += 1
		for a in def.get("actors", []):
			if not own and not mine(a.get("id", "")): continue
			if a.has("if"): ev(a["if"], mid + " actor.if"); n_expr += 1
			for e in a.get("on_death", []): ev(e, mid + " actor.on_death"); n_expr += 1
		for z in def.get("zones", []):
			if own:
				for e in z.get("enter", []): ev(e, mid + " zone.enter"); n_expr += 1
		for tr in def.get("triggers", []):
			if not own and not mine(tr.get("id", "")): continue
			if tr.has("if"): ev(tr["if"], mid + " trigger.if"); n_expr += 1
			for e in tr.get("do", []): ev(e, mid + " trigger.do"); n_expr += 1
	for id in DB.items:
		if mine(id):
			for e in DB.items[id].get("read_do", []): ev(e, "item " + str(id)); n_expr += 1
	print("   %d dialogues, %d nodes, %d script strings evaluated" % [n_dlg, n_nodes, n_expr])
	G.ctx = {}

# ---------------------------------------------------------------- 3. the maps in the engine
func test_map() -> void:
	print("-- maps in the engine")
	await new_game("roadhouse")
	ok(m != null and m.id == "roadhouse", "roadhouse loaded through a GameScreen")
	ok(G.state["world"]["known"].has("roadhouse"), "first_enter marks the roadhouse on the world map")
	for a in m.def.get("actors", []):
		if String(a.get("id", "")).begins_with("ola"): continue      # what roams the wide land around
		var act = m.actor_by_id(a["id"])
		if not ok(act != null, "actor spawned: " + str(a["id"])): continue
		ok(not act.hostile_now, "actor is not hostile: " + str(a["id"]))
		if ["rh_thal", "rh_roth"].has(a["id"]): continue                    # behind motel doors
		ok(m.find_path(m.player.hex, act.hex, m.player, 1).size() > 0, "player can walk to " + str(a["id"]))
	for pid in ["rh_phone", "rh_pit", "rh_den", "rh_pump1", "rh_pump2", "rh_jukebox", "rh_shop_safe", "rh_roth_box", "rh_thal_box", "rh_bed", "rh_bus"]: ok(m.props.has(pid), "prop present: " + pid)
	for name in m.def["spawns"]:
		var sp: Array = m.def["spawns"][name]
		ok(not m.is_blocked(Vector2i(int(sp[0]), int(sp[1]))), "spawn is free: " + str(name))
	for door in [Vector2i(10, 17), Vector2i(10, 39), Vector2i(24, 26), Vector2i(45, 25), Vector2i(20, 15)]:
		ok(m.find_path(m.player.hex, door, m.player, 1).size() > 0, "player can walk to the door at %s" % str(door))
	# the motel doors: Room 1 is open to walk in, Room 3 is locked
	ok(m.find_path(m.player.hex, Vector2i(20, 13), m.player, 0).size() > 0, "Room 1 can be entered")
	# 03:17
	step_to(24, 36)
	ok(G.flag("rh_saw_317") != true, "nothing happens on the forecourt at ten in the morning")
	G.state["time"] = 3 * 60 + 17
	step_to(25, 36)
	ok(G.flag("rh_saw_317") == true and gs.window_name == "text", "at 03:17 the lamps go out and the player is told")
	gs.close_window()
	G.state["time"] = 10 * 60
	# stealing has consequences
	G.player["skill_pts"]["lockpicking"] = 150
	m._open_container(m.props["rh_shop_safe"])
	gs.close_window()
	ok(G.flag("rh_robbed_safe") == true and G.karma() < 0, "breaking the station safe is noticed (karma %d)" % G.karma())
	var vend: String = _prop_by_sprite("w_vending")
	ok(vend != "" and m.props[vend]["def"].get("container") is Dictionary, "the drinks machine holds tea")
	# the gallery
	await go("roadhouse_under")
	ok(m.id == "roadhouse_under" and stage("sq_dead_line") == 20, "entering the gallery starts Dead Line at stage 20")
	for pid in ["rh_ladder_up", "rh_fan", "rh_tank3", "rh_relay", "rh_tap"]: ok(m.props.has(pid), "prop present below: " + pid)
	for i in range(1, 5): ok(m.actor_by_id("rh_beetle%d" % i) != null, "beetle %d in the burrow" % i)
	ok(m.find_path(m.player.hex, Vector2i(24, 10), m.player, 0).size() > 0, "gallery walkable to the steel door")
	step_to(20, 10)
	step_to(28, 10)
	ok(stage("sq_dead_line") == 30, "stepping into the vault sets stage 30")
	m.interact(m.props["rh_ladder_up"])
	await settle("roadhouse")
	ok(m.player.hex == Vector2i(40, 24), "the ladder comes up beside the pit")

func _prop_by_sprite(sprite: String) -> String:
	for pid in m.props:
		if m.props[pid]["def"].get("prop", "") == sprite: return pid
	return ""

# ---------------------------------------------------------------- 4. quests
func scenario_engineer() -> void:
	## Skill routes: Henk talked round, fan freed, beetles driven off by the test tone, load balanced, fence mended, fuel deal.
	print("-- scenario A (skills): Dead Line balanced / fence / fuel deal / silent phone")
	await new_game("roadhouse", {"attrs": {"INT": 8}}, {"persuasion": 60, "science": 60, "engineering": 60}, 50)
	if talk("rh_wilma"):
		ok(node() == "first", "Wilma: first meeting")
		ok(not has_opt("LIGHTS GO OUT"), "normal player does not see the dumb option")
		path(["[Wipe your boots.]", "How does a roadhouse", "I'll have a word"])
	ok(stage("sq_dead_line") == 10, "Wilma points at Henk: Dead Line 10")
	if use_prop("rh_pit"):
		ok(node() == "locked", "pit is locked")
		path(["[Try the padlock.]"])
		ok(node() == "watched", "no picking the pit by day with Henk at his bench")
	if talk("rh_henk"): path(["[Go on.]", "The lamps go out at night.", "You sleep in a chair", "[Take the keys.]"])
	ok(G.has_item("rh_vault_key") and G.flag("rh_pit_open") == true, "Henk hands over his keys")
	if use_prop("rh_pit"):
		ok(node() == "open", "pit opens with the keys")
		path(["[Climb down.]"])
	if not await settle("roadhouse_under"): return
	ok(stage("sq_dead_line") == 20, "gallery: stage 20")
	if use_prop("rh_fan"): path(["[Free the shaft"])
	ok(G.flag("rh_vented") == true, "extractor freed by Engineering")
	if use_prop("rh_tank3"): path(["[Dip the tank.]", "[Hang the rod up.]", "[Fill the jerrycan"])
	ok(G.flag("rh_fuel_known") == true and G.has_item("fuel_can"), "tank 3 dipped, one can drawn")
	if use_prop("rh_relay"): path(["[Read back along the strip.]", "[Let the paper go.]", "[Sound the line test tone.]", "[Release the key.]"])
	await get_tree().process_frame
	ok(G.flag("rh_nest_gone") == true and m.actor_by_id("rh_beetle1") == null and m.actor_by_id("rh_beetle4") == null, "the test tone empties the burrow")
	if use_prop("rh_relay"): path(["[Trace the load regulator.]", "[Close the cabinet.]"])
	ok(stage("sq_dead_line") == 110 and G.quest_done("sq_dead_line") and G.flag("rh_quiet") == true and G.flag("rh_power_off") != true, "Dead Line ends balanced: quiet, lamps stay on")
	if use_prop("rh_tap"): ok(node() == "bal", "the tap shows the new wiring")
	m.interact(m.props["rh_ladder_up"])
	if not await settle("roadhouse"): return
	var c0 := coins()
	if talk("rh_henk"): path(["Your cable runs", "Every night."])
	ok(coins() == c0 + 60 and G.has_item("repair_kit_weapon"), "Henk pays for the regulator")
	if talk("rh_henk"): path(["The burrow behind", "[Take the money.]"])
	ok(coins() == c0 + 100, "Henk pays for the burrow")
	G.set_flag("rh_saw_317", false)
	G.state["time"] = 3 * 60 + 17
	step_to(24, 36)
	ok(G.flag("rh_saw_317") != true, "no 03:17 on the forecourt once the relay is balanced")
	G.state["time"] = 10 * 60
	# Long Distance when the phone has stopped
	if talk("rh_lotte"): path(["[Go on.]", "You keep looking", "I'll be there."])
	ok(stage("sq_long_distance") == 10, "Lotte asks: Long Distance 10")
	if use_prop("rh_phone"):
		ok(not has_opt("[Wait in the box until it rings.]") and has_opt("[Wait in the box until a quarter"), "phone no longer rings")
	if talk("rh_lotte"): path(["The telephone won't ring again", "[Leave it there.]"])
	ok(stage("sq_long_distance") == 120, "Long Distance ends silenced")
	# The Duchess: the fence
	if talk("rh_wilma"): path(["Is there work here?", "I'll see to it."])
	ok(stage("sq_back_lot") == 10, "The Duchess 10")
	if use_prop("rh_den"): ok(not has_opt("[Close the breach"), "no fence without wire and scrap")
	G.give("wire", 2, true); G.give("scrap_metal", 3, true)
	if use_prop("rh_den"): path(["[Close the breach", "[Go and tell Wilma.]"])
	ok(G.flag("rh_fence_mended") == true and not G.has_item("wire") and m.actor_by_id("rh_sow") != null, "breach closed with own material, sow still there")
	c0 = coins()
	if talk("rh_wilma"): path(["About the sow.", "The fence is shut."])
	ok(stage("sq_back_lot") == 110 and coins() == c0 + 30 and G.has_item("schnapps_plum"), "The Duchess ends with a fence: half pay and Tessen's bottle")
	# Road Tax: the fuel deal
	if talk("rh_collector"): path(["[Go on.]", "What would Rustpit give", "[Take the money.]"])
	ok(stage("sq_road_tax") == 130 and coins() == c0 + 130 and G.rep("scrap_kings") >= 8, "Road Tax ends in the fuel deal")
	ok(m.actor_by_id("rh_collector") != null, "the riders stay as guards")
	if talk("rh_collector"): ok(node() == "partner", "Ruske calls the player partner")
	if talk("rh_tessen"): ok(node() == "chief", "Tessen serves petrol again")
	if use_prop("rh_pump1"): ok(node() == "live", "pump shows the Rustpit account")
	gs.close_window()

func scenario_talker() -> void:
	## Talk routes: tax in kind, sow kept, the phone answered and a kind lie, the tap pulled.
	print("-- scenario B (talk): tax in stew / sow kept / phone answered, kind lie / tap pulled")
	await new_game("roadhouse", {"attrs": {"INT": 6, "CHA": 8}}, {"persuasion": 70}, 30)
	if talk("rh_wilma"): path(["[Wipe your boots.]", "Those riders", "And if you can't pay?", "I see."])
	ok(stage("sq_road_tax") == 10, "Road Tax 10")
	if talk("rh_collector"):
		path(["[Go on.]"])
		ok(not has_opt("What would Rustpit give"), "no fuel deal without knowing about tank 3")
		ok(has_opt("Eighty tokens. Here."), "paying is offered")
		path(["Take it in kind.", "[Watch them go.]"])
	await get_tree().process_frame
	ok(stage("sq_road_tax") == 110 and G.flag("rh_protected") == true and m.actor_by_id("rh_collector") == null and m.actor_by_id("rh_taxman1") == null, "tax taken in stew, riders gone")
	if talk("rh_wilma"): path(["About Rustpit's collector.", "[Take the key.]"])
	ok(G.has_item("rh_key_2") and G.has_item("rh_stew", 2) and G.flag("rh_tax_thanked") == true, "Wilma pays her debt with a room and stew")
	if talk("rh_wilma"): path(["Is there work here?", "I'll see to it."])
	if talk("rh_wilma"): path(["About the sow.", "Sixty tokens for bacon", "Done."])
	ok(stage("sq_back_lot") == 130 and G.flag("rh_sow_kept") == true and m.actor_by_id("rh_sow") != null, "Wilma keeps the sow")
	if use_prop("rh_den"): ok(node() == "start", "the trough is still in use")
	# the phone
	if talk("rh_lotte"): path(["[Go on.]", "You keep looking", "I'll be there."])
	if use_prop("rh_phone"):
		ok(not has_opt("It is ringing."), "the phone does not ring at ten in the morning")
		path(["[Wait in the box until it rings.]"])
		ok(G.hour() == 3 and node() == "ring", "waited until it rang (hour %d)" % G.hour())
		path(["[Say something into it.]", "[Hang up.]"])
	ok(stage("sq_long_distance") == 20, "picked up: Long Distance 20")
	G.state["time"] = (G.day()) * 1440 + 10 * 60
	if talk("rh_lotte"): path(["I picked up. There was a woman's voice", "[Say nothing.]"])
	ok(stage("sq_long_distance") == 110 and G.flag("sq_lotte_lie") == true and G.has_item("rh_stew", 3), "Long Distance ends with the kind lie")
	# Dead Line by pulling the tap
	if talk("rh_henk"): path(["[Go on.]", "The lamps go out at night.", "Your mother trusts me", "[Take the keys.]"])
	if use_prop("rh_pit"): path(["[Climb down.]"])
	if not await settle("roadhouse_under"): return
	if use_prop("rh_relay"):
		ok(has_opt("[Trace the load regulator.]") and not gs.window._cur[_idx("[Trace the load regulator.]")][2], "balancing is shown but closed without Science")
	if use_prop("rh_tap"): path(["[Pull the cable off the cells.]", "[Coil the cable.]"])
	ok(stage("sq_dead_line") == 100 and G.flag("rh_power_off") == true and G.flag("rh_quiet") == true, "Dead Line ends dark")
	m.interact(m.props["rh_ladder_up"])
	if not await settle("roadhouse"): return
	var lights := 0
	for pid in m.props:
		var pd: Dictionary = m.props[pid]["def"]
		if String(pd.get("if", "")) == "not flag('rh_power_off')": lights += 1
	ok(lights == 0, "the electric lamps of the Last Litre are out (%d left)" % lights)
	if talk("rh_henk"):
		path(["I pulled your cable", "[Leave him.]"])
	ok(G.flag("rh_henk_told") == true, "Henk is told")
	if use_prop("rh_jukebox"): ok(node() == "dark", "the jukebox is dark")
	if talk("rh_wilma"): ok(node() == "hub", "Wilma is still open")
	gs.close_window()

func scenario_errands() -> void:
	## Both Kreuzweg errands by talking: bag fetched, opened, writ burnt, resealed; Thal declared dead.
	print("-- scenario C (Kreuzweg errands, talk): bag one paper lighter / Thal lied free")
	await new_game("kreuzweg", {"attrs": {"INT": 7, "CHA": 7}}, {"persuasion": 70}, 20)
	if talk("sq_clerk"):
		ok(node() == "first", "Vogt: first meeting")
		path(["[Go on.]", "You have been at lunch", "I'll fetch your bag.", "[Take the chit.]"])
	ok(stage("sq_overdue") == 10 and G.has_item("sq_vogt_chit") and G.state["world"]["known"].has("roadhouse"), "The Clerk Is at Lunch 10, chit in hand, roadhouse on the map")
	if talk("sq_provost"):
		path(["Kessler. Eisenheim.", "[Go on.]", "What is a Directorate provost", "I'll look."])
	ok(stage("sq_room_three") == 10, "Room Three 10")
	if talk("sq_provost"): ok(not has_opt("He is in Room 3"), "nothing to report to Zorn yet")
	await go("roadhouse", "east")
	if talk("rh_roth"): path(["[Sit.]", "Anselm Vogt sent me.", "Your name is nine days late", "[Take the bag.]"])
	ok(stage("sq_overdue") == 20 and G.has_item("sq_courier_bag") and G.flag("sq_bag_given") == true, "Roth hands the sealed bag over")
	if talk("rh_wilma"): path(["[Wipe your boots.]", "Who has Room 3?", "The people who are looking", "[Take the key.]"])
	ok(G.has_item("rh_key_3"), "Wilma lends the pass key")
	if talk("rh_thal"): path(["I'm not from Halden.", "[Go on.]", "What do you want to happen?", "Something else.", "What was that number", "[Say nothing.]", "Give me your ration book.", "[Take the ration book.]"])
	ok(stage("sq_room_three") == 20 and G.has_item("sq_thal_book"), "Thal tells his story and gives his ration book")
	# open the bag
	G.use_item(G.player, {"id": "sq_courier_bag"})
	gs.close_window()
	ok(G.flag("sq_bag_opened") == true and G.has_item("sq_writ"), "reading the bag breaks the seal and yields the writ")
	if talk("rh_wilma"): path(["[Show her the writ", "[Put the writ in the stove.]", "[Eat.]"])
	ok(not G.has_item("sq_writ") and G.flag("sq_writ_burnt") == true, "the writ is burnt in Wilma's stove")
	if talk("rh_tessen"): path(["[Go on.]", "Can you close a lead seal?", "No. Just close it.", "Thank you."])
	ok(G.flag("sq_bag_resealed") == true, "Tessen closes the seal")
	await go("kreuzweg", "default")
	var c0 := coins()
	if talk("sq_clerk"):
		ok(not has_opt("[Put the bag on the table, seal broken.]"), "the bag passes for sealed")
		path(["[Put the sealed bag on the table. It is one paper lighter.]", "[Take the money.]"])
	ok(stage("sq_overdue") == 120 and coins() == c0 + 80 and G.flag("sq_writ_lost") == true and G.flag("sq_writ_served") != true and not G.has_item("sq_courier_bag"), "bag delivered without the writ: 80 tokens, writ lost")
	if talk("sq_clerk"): ok(node() == "done", "Vogt has finished lunch")
	if talk("sq_provost"): path(["Thal is dead. Fever, on the road. This is his ration book.", "[Wait.]", "[Watch her go.]"])
	await get_tree().process_frame
	ok(stage("sq_room_three") == 110 and G.flag("sq_thal_free") == true and m.actor_by_id("sq_provost") == null, "Zorn believes it and leaves")
	await go("roadhouse", "east")
	if talk("rh_thal"):
		ok(node() == "free", "Thal hears that he is dead")
		path(["[Take the cards.]"])
	ok(G.has_item("sq_census_cards") and G.flag("sq_cards_given") == true, "Thal gives the cards away")
	if talk("rh_roth"): ok(not has_opt("Your half of Vogt's money."), "no share owed: Roth was persuaded")
	gs.close_window()

func scenario_brute() -> void:
	## Sneak and fight: cards stolen, bag stolen and sold to Rustpit, pit picked at night, line cut, sow and collectors killed.
	print("-- scenario D (sneak, fight): cards stolen / bag sold / line cut / sow shot / collectors dead")
	await new_game("kreuzweg", {"attrs": {"INT": 5, "STR": 8}}, {"lockpicking": 150, "intimidation": 30}, 10)
	if talk("sq_provost"): path(["Kessler. Eisenheim.", "[Go on.]", "What is a Directorate provost", "I'll look."])
	await go("roadhouse", "east")
	m._open_container(m.props["rh_thal_box"])
	gs.close_window()
	ok(G.flag("sq_cards_stolen") == true, "opening Thal's footlocker is theft")
	G.give("sq_census_cards", 1, true)
	m._open_container(m.props["rh_roth_box"])
	gs.close_window()
	ok(G.flag("sq_bag_stolen") == true, "opening the courier's footlocker is theft")
	G.give("sq_courier_bag", 1, true)
	if talk("rh_roth"): ok(not has_opt("Anselm Vogt sent me."), "Roth does not discuss a bag that is gone")
	var c0 := coins()
	if talk("rh_collector"): path(["[Go on.]", "Would Rustpit care to read", "[Sell the bag.]"])
	ok(stage("sq_overdue") == 140 and G.quest_done("sq_overdue") and coins() == c0 + 120 and not G.has_item("sq_courier_bag"), "the post is sold to Rustpit")
	# the pit at night
	G.state["time"] = 23 * 60
	if use_prop("rh_pit"): path(["[Pick the padlock.]", "[Lift the grate.]", "[Climb down.]"])
	if not await settle("roadhouse_under"): return
	if use_prop("rh_relay"): path(["[Throw the main breakers", "[Do it.]", "[Put the cutters back"])
	ok(stage("sq_dead_line") == 120 and G.flag("sq_line_cut") == true and G.flag("rh_quiet") == true, "Dead Line ends with the line cut")
	if use_prop("rh_relay"): ok(node() == "dead", "the relay is dead")
	for i in range(1, 5): G.kill("rh_beetle%d" % i)
	await get_tree().process_frame
	step_to(5, 10)
	ok(G.num("rh_beetles_dead") >= 4 and G.flag("rh_nest_clear") == true, "four dead beetles clear the burrow")
	m.interact(m.props["rh_ladder_up"])
	if not await settle("roadhouse"): return
	G.state["time"] = 10 * 60 + 1440
	# the sow
	if talk("rh_wilma"): path(["[Wipe your boots.]", "Is there work here?", "I'll see to it."])
	G.kill("rh_sow")
	await get_tree().process_frame
	step_to(24, 36)
	ok(G.flag("rh_sow_dead") == true and stage("sq_back_lot") == 100, "the sow is dead: The Duchess 100")
	c0 = coins()
	if talk("rh_wilma"): path(["About the sow.", "She's dead. Sixty tokens.", "[Take the money.]"])
	ok(coins() == c0 + 60 and G.flag("rh_sow_paid") == true, "Wilma pays for the sow")
	if talk("rh_wilma"): ok(not has_opt("About the sow."), "the sow is settled")
	if use_prop("rh_den"): ok(node() == "dead", "the trough is empty")
	# the collectors
	weaken("intimidation", 40)
	var r0 := G.rep("scrap_kings")
	if talk("rh_collector"):
		path(["This stretch costs more"])
		ok(node() == "threat_fail", "a weak threat fails")
		path(["[Don't sit down.]", "[Fight.]"])
	await get_tree().process_frame
	var ruske = m.actor_by_id("rh_collector")
	ok(ruske != null and ruske.hostile_now and m.in_combat, "Ruske and his riders fight")
	for id in ["rh_collector", "rh_taxman1", "rh_taxman2"]: G.kill(id)
	for i in 5: await get_tree().process_frame
	m._check_triggers()
	ok(G.flag("rh_collector_dead") == true and stage("sq_road_tax") == 120 and G.rep("scrap_kings") == r0 - 8, "collectors dead: Road Tax 120, Rustpit will remember (stage %d, rep %d)" % [stage("sq_road_tax"), G.rep("scrap_kings")])
	# the cards go to Zorn
	await new_game_keep("kreuzweg")
	c0 = coins()
	if talk("sq_provost"): path(["Here are the cards.", "[Take the scrip.]"])
	await get_tree().process_frame
	ok(stage("sq_room_three") == 120 and coins() == c0 + 60 and not G.has_item("sq_census_cards") and m.actor_by_id("sq_provost") == null, "Zorn takes the cards and goes home")

func new_game_keep(map_id: String) -> void:
	## change map without the old map storing a fight in progress
	if gs.map != null:
		gs.close_window()
		if gs.map.in_combat and gs.map.combat.has_method("end"): gs.map.combat.end()
	await go(map_id)

func scenario_fool() -> void:
	## INT 2: the gate book, the gleaners hired by plain honesty, the pig walked home, Henk's keys, the big button.
	print("-- scenario E (slow character): last round / gleaners keep the gate / pig walked out / the big button")
	await new_game("eisenheim", {"attrs": {"INT": 2, "STR": 6}}, {}, 5)
	ok(m.props.has("sq_gate_table") and m.props.has("sq_road_sign"), "gate table and road sign stand in Eisenheim")
	ok(m.actor_by_id("sq_dora") == null, "no gleaners on the first morning")
	ok(m.find_path(m.player.hex, Vector2i(56, 25), m.player, 0).size() > 0, "gate table can be reached")
	if use_prop("sq_gate_table"):
		ok(node() == "start" and has_opt("[WRITE NAME.]") and not has_opt("[Walk the round.]"), "slow character sees the dumb line at the gate book")
		path(["[WRITE NAME.]", "[GO LOOK AT GATES.]"])
	ok(stage("sq_last_round") == 10, "The Last Round 10")
	if use_prop("sq_gate_table"): ok(node() == "todo", "book waits for the round")
	step_to(31, 50)
	ok(G.flag("sq_round_s") == true and gs.window_name == "text", "south gate seen")
	step_to(31, 8)
	ok(gs.window_name == "dialogue" and node() == "start", "the wicket opens its dialogue")
	path(["[Leave it open.", "[Go on with the round.]"])
	ok(G.flag("sq_round_n") == true and G.flag("sq_wicket_open") == true, "wicket left open")
	step_to(52, 17)
	ok(G.flag("sq_round_p") == true, "pump house seen")
	if use_prop("sq_gate_table"):
		ok(node() == "sign", "book can be signed")
		path(["[Write what you saw. Leave the gate open", "[Leave the book open.]"])
	ok(stage("sq_last_round") == 110 and G.has_item("sq_watch_log") and G.flag("sq_gate_open") == true, "The Last Round ends with the truth and an open gate")
	await go("eisenheim")
	if talk("sq_dora"):
		ok(node() == "first", "Dora: first meeting")
		path(["[Go on.]"])
		ok(has_opt("EVERYBODY GONE") and not has_opt("Cistern fever"), "slow character sees only the plain lines")
		path(["EVERYBODY GONE", "YOU CAN WAIT TOO", "GOOD."])
	ok(stage("sq_gleaners") == 140 and G.flag("sq_gate_watched") == true and m.actor_by_id("sq_dora") != null, "the gleaners keep the gate")
	if talk("sq_dora"): ok(node() == "watch" and has_opt("What have you found?"), "Dora trades from the gate")
	if use_prop("sq_gate_table"): ok(node() == "after", "Kurt writes in the gate book")
	if use_prop("sq_road_sign"): pass
	gs.close_window()
	ok(G.state["world"]["known"].has("roadhouse"), "road sign marks the Last Litre")
	# the Last Litre
	await go("roadhouse")
	if talk("rh_tessen"): path(["[Go on.]", "FILL IT UP.", "THANK YOU."])
	if talk("rh_wilma"):
		path(["[Wipe your boots.]"])
		ok(has_opt("WORK?") and has_opt("Something to eat.") and not has_opt("Is there work here?"), "Wilma: dumb and shared options only")
		path(["WORK?", "I GO SEE PIG."])
	if use_prop("rh_den"): path(["HERE PIG. NICE PIG.", "[BYE PIG.]"])
	await get_tree().process_frame
	ok(G.flag("rh_sow_led") == true and m.actor_by_id("rh_sow") == null and m.actor_by_id("rh_piglet1") == null, "the sow follows a slow character out")
	var c0 := coins()
	if talk("rh_wilma"): path(["About the sow.", "PIG GONE. PIG HAPPY."])
	ok(stage("sq_back_lot") == 120 and coins() == c0 + 60, "The Duchess ends with the sow walked out, full pay")
	if talk("rh_henk"): path(["[Go on.]", "LIGHT GO OUT. YOU KNOW WHY.", "I MAKE IT STOP."])
	ok(G.has_item("rh_vault_key"), "Henk trusts a slow character with the keys")
	if talk("rh_lotte"): path(["[Go on.]", "PHONE BOX RINGS. WHO IS IT.", "I PICK UP PHONE."])
	G.state["time"] = 3 * 60 + 5 + 1440
	if use_prop("rh_phone"): path(["It is ringing.", "[Hang up.]"])
	G.state["time"] = 10 * 60 + 1440
	if talk("rh_lotte"): path(["NO PERSON IN PHONE.", "[Take the map.]"])
	ok(stage("sq_long_distance") == 100 and G.has_item("rh_atlas_page"), "Long Distance ends with the truth, plainly told")
	if use_prop("rh_pit"): path(["[Climb down.]"])
	if not await settle("roadhouse_under"): return
	if use_prop("rh_relay"): path(["[PUSH BIG BUTTON.]", "[YOU ARE WELCOME, BOX.]"])
	await get_tree().process_frame
	ok(G.flag("rh_nest_gone") == true and m.actor_by_id("rh_beetle2") == null, "the big button empties the burrow")
	if use_prop("rh_tap"): path(["[Pull the cable off the cells.]", "[Coil the cable.]"])
	ok(stage("sq_dead_line") == 100, "Dead Line ends: the rope thing is pulled")
	gs.close_window()

func scenario_watchman() -> void:
	## Eisenheim, the other ends: hounds whistled off, gate chained, gleaners sent away; plague lie; fair gleaning; a dead gleaner.
	print("-- scenario F (Eisenheim): gate chained, gleaners scared off / plague lie / fair share / killed")
	await new_game("eisenheim", {"attrs": {"INT": 6}}, {"animals": 40, "persuasion": 40}, 5)
	if use_prop("sq_gate_table"):
		ok(not has_opt("[WRITE NAME.]"), "normal player does not see the dumb line")
		path(["[Sign yourself in and have done.]", "[Walk the round, then.]"])
	if use_prop("sq_gate_table"): ok(node() == "todo", "the book cannot be signed before the round")
	step_to(31, 50); step_to(52, 18); step_to(32, 9)
	ok(node() == "start" and has_opt("[Whistle the hounds"), "hounds at the graves")
	path(["[Whistle the hounds", "[Go on with the round.]"])
	await get_tree().process_frame
	ok(m.actor_by_id("hound1") == null and m.actor_by_id("hound3") == null and G.flag("sq_hounds_gone") == true, "Animals whistles the hounds off")
	if use_prop("sq_gate_table"): path(["[Write what you saw. Then put out the lantern", "[Pocket the key.]"])
	ok(stage("sq_last_round") == 120 and G.flag("sq_gate_shut") == true and G.has_item("sq_watch_log"), "The Last Round ends with the gate chained")
	await go("eisenheim")
	ok(not m.props.has("sq_gate_light"), "the gate lantern is out")
	if talk("sq_dora"):
		path(["[Go on.]", "I chained that gate", "[Watch them go.]"])
	await get_tree().process_frame
	ok(stage("sq_gleaners") == 110 and G.flag("sq_eis_kept") == true and m.actor_by_id("sq_dora") == null and m.actor_by_id("sq_kurt") == null, "gleaners leave: Gleaners 110")
	await go("eisenheim")
	ok(m.actor_by_id("sq_dora") == null and not m.props.has("sq_cart"), "camp is gone for good")
	# plague lie
	await new_game("eisenheim", {"attrs": {"INT": 6}}, {"persuasion": 40}, 5)
	G.state["time"] = 1440 * 2 + 600
	await go("eisenheim")
	if talk("sq_dora"): path(["[Go on.]", "I don't know.", "[Consider it.]", "Cistern fever.", "[Watch them go.]"])
	ok(stage("sq_gleaners") == 100 and G.flag("sq_eis_plague") == true, "plague lie: Gleaners 100")
	# fair share, then hired by coin in a third game
	await new_game("eisenheim", {"attrs": {"INT": 6}}, {}, 5)
	G.state["time"] = 1440 * 2 + 600
	await go("eisenheim")
	var c0 := coins()
	weaken("persuasion", 30)
	if talk("sq_dora"):
		path(["[Go on.]"])
		ok(has_opt("Don't glean it.") and not gs.window._cur[_idx("Don't glean it.")][2], "hiring costs 60 tokens the player does not have")
		ok(not has_opt("[Show her the carbon"), "no carbon to show")
		path(["Cistern fever."])
		ok(node() == "plague_fail", "a poor liar is not believed")
		path(["[Think again.]", "The market stalls", "[Take it.]"])
	ok(stage("sq_gleaners") == 120 and coins() == c0 + 25 and G.has_item("lockpick", 2), "fair gleaning: Gleaners 120 with a finder's share")
	# killed
	await new_game("eisenheim", {"attrs": {"INT": 6}}, {}, 5)
	G.state["time"] = 1440 * 2 + 600
	await go("eisenheim")
	if talk("sq_dora"): path(["[Go on.]", "Goodbye."])
	G.kill("sq_dora")
	for i in 3: await get_tree().process_frame
	ok(stage("sq_gleaners") == 150 and G.quest_done("sq_gleaners") and G.karma() <= -4, "a dead gleaner ends the quest badly")
	# looters' partner
	await new_game("eisenheim", {"attrs": {"INT": 6}}, {}, 5)
	G.state["time"] = 1440 * 2 + 600
	await go("eisenheim")
	c0 = coins()
	if talk("sq_dora"): path(["[Go on.]", "I know which doors", "[Take your third.]"])
	ok(stage("sq_gleaners") == 130 and coins() == c0 + 90 and G.flag("sq_eis_looted") == true and G.karma() <= -5, "looting Eisenheim: Gleaners 130")

func _idx(prefix: String) -> int:
	for i in gs.window._cur.size():
		if G.fmt(String(gs.window._cur[i][0].get("text", ""))).begins_with(prefix): return i
	return 0

func scenario_rest() -> void:
	## Remaining ends: tax paid, tax haggled, collector's partner, bag sealed, bag opened, bag lost, Thal handed over, Thal dead.
	print("-- scenario G (remaining ends): tax paid, half, partner / bag sealed, opened, lost / Thal handed over, killed")
	await new_game("roadhouse", {"attrs": {"INT": 6, "STR": 8}}, {"trading": 50, "intimidation": 60, "medicine": 40}, 200)
	var c0 := coins()
	if talk("rh_collector"): path(["[Go on.]", "What is road tax?", "Something else.", "Eighty tokens. Here.", "[Watch them go.]"])
	await get_tree().process_frame
	ok(stage("sq_road_tax") == 100 and coins() == c0 - 80 and m.actor_by_id("rh_collector") == null, "tax paid in full")
	await go("roadhouse")
	ok(m.actor_by_id("rh_collector") == null and not m.props.has("rh_bike1"), "riders and their machines stay gone")
	# Roth by medicine and a promised half; sealed delivery; share paid
	if talk("rh_roth"): path(["[Sit.]", "Let me look at that splint.", "Something else."])
	ok(G.flag("sq_roth_leg") == true, "Roth's leg is seen to")
	if talk("rh_roth"): ok(not has_opt("Anselm Vogt sent me."), "no bag talk before Vogt has asked")
	await go("kreuzweg")
	if talk("sq_clerk"): path(["[Go on.]", "You have been at lunch", "I'll fetch your bag.", "[Take the chit.]"])
	await go("roadhouse", "east")
	if talk("rh_roth"): path(["Anselm Vogt sent me.", "Half of what Vogt pays", "[Take the bag.]"])
	ok(G.flag("sq_roth_deal") == true and G.has_item("sq_courier_bag"), "bag against a promised half")
	await go("kreuzweg")
	c0 = coins()
	if talk("sq_clerk"): path(["[Put the sealed bag on the table.]", "[Take the money.]"])
	ok(stage("sq_overdue") == 100 and coins() == c0 + 80 and G.flag("sq_writ_served") == true, "sealed bag delivered: the writ is served")
	await go("roadhouse", "east")
	c0 = coins()
	if talk("rh_roth"): path(["Your half of Vogt's money.", "I will."])
	ok(coins() == c0 - 40 and G.flag("sq_roth_paid") == true, "Roth gets her half")
	# half tax
	await new_game("roadhouse", {"attrs": {"INT": 6, "STR": 8}}, {"trading": 50, "intimidation": 60}, 200)
	c0 = coins()
	if talk("rh_collector"): path(["[Go on.]", "Thirty-one is what she has.", "[Watch them go.]"])
	ok(stage("sq_road_tax") == 105 and coins() == c0 - 40, "tax haggled to half")
	# run off
	await new_game("roadhouse", {"attrs": {"INT": 6, "STR": 8}}, {"intimidation": 60}, 0)
	if talk("rh_collector"): path(["[Go on.]", "This stretch costs more", "[Watch them go.]"])
	ok(stage("sq_road_tax") == 125 and G.flag("rh_tax_scared") == true, "collector run off")
	if talk("rh_wilma"): path(["[Wipe your boots.]", "About Rustpit's collector.", "[Take the key.]"])
	ok(G.has_item("rh_key_2"), "Wilma thanks in her way")
	# Room 3 by a forced key and a hand-over
	if talk("rh_thal"): path(["I'm not from Halden.", "[Go on.]"])
	ok(stage("sq_room_three") == 20, "Room Three can start at the Last Litre")
	await go("kreuzweg")
	weaken("persuasion", 40)
	if talk("sq_provost"):
		path(["Kessler. Eisenheim.", "[Go on.]"])
		ok(has_opt("He is in Room 3"), "Zorn can be told at once")
		path(["Thal is dead. Fever. I buried him"])
		ok(node() == "dead_fail", "Zorn does not believe a poor liar")
		path(["[Say nothing.]", "He is in Room 3", "[Take the scrip.]"])
	await get_tree().process_frame
	ok(stage("sq_room_three") == 100 and G.flag("sq_thal_gone") == true and m.actor_by_id("sq_provost") == null, "Thal handed over: Zorn walks west")
	await go("roadhouse", "east")
	ok(m.actor_by_id("rh_thal") == null, "Room 3 is empty")
	# partner of the collector; bag opened; Thal killed
	await new_game("roadhouse", {"attrs": {"INT": 6}}, {}, 0)
	if talk("rh_collector"): path(["[Go on.]", "Thirty-one isn't eighty.", "[Go in first.]"])
	await get_tree().process_frame
	ok(stage("sq_road_tax") == 140 and G.flag("rh_stripped") == true and G.karma() <= -5, "collector's partner")
	if talk("rh_wilma"): ok(node() == "stripped", "Wilma knows")
	if use_prop("rh_jukebox"): ok(node() == "dark", "the jukebox has lost its coin box")
	G.quest_set("sq_overdue", 10)
	G.give("sq_courier_bag", 1, true)
	G.use_item(G.player, {"id": "sq_courier_bag"})
	gs.close_window()
	G.give("sq_census_cards", 1, true)
	G.quest_set("sq_room_three", 10)
	G.kill("rh_thal")
	await get_tree().process_frame
	ok(G.flag("sq_thal_dead") == true, "Thal's death is recorded")
	await go("kreuzweg")
	if talk("sq_clerk"):
		path(["[Go on.]"])
		ok(not has_opt("[Put the sealed bag on the table.]"), "an opened bag is not sealed")
		path(["[Put the bag on the table, seal broken.]", "[Let him go.]"])
	ok(stage("sq_overdue") == 110 and G.flag("sq_writ_served") == true and G.rep("free_cities") < 0 and not G.has_item("sq_writ"), "opened bag: no pay, writ still served")
	if talk("sq_clerk"): ok(node() == "done", "Vogt writes his report")
	var c1 := coins()
	if talk("sq_provost"):
		path(["Kessler. Eisenheim.", "[Go on.]"])
		ok(has_opt("Thal is dead. Here are the cards.") and not has_opt("Here are the cards. The man has gone west"), "Zorn hears that Thal is dead")
		path(["Thal is dead. Here are the cards.", "[Take the scrip.]"])
	ok(stage("sq_room_three") == 130 and coins() == c1 + 60 and G.karma() <= -10, "Thal dead: 'resisted'")
	# bag lost
	await new_game("kreuzweg", {"attrs": {"INT": 6}}, {}, 0)
	if talk("sq_clerk"): path(["[Go on.]", "You have been at lunch", "I'll fetch your bag.", "[Take the chit.]"])
	if talk("sq_clerk"): path(["The bag is gone.", "[Leave him to it.]"])
	ok(stage("sq_overdue") == 130 and G.flag("sq_vogt_ruined") == true, "bag reported lost")
	if talk("sq_clerk"): ok(node() == "ruined", "Vogt stays at lunch")
	gs.close_window()

func _ready() -> void:
	await get_tree().process_frame
	test_data()
	test_scripts()
	await test_map()
	await scenario_engineer()
	await scenario_talker()
	await scenario_errands()
	await scenario_brute()
	await scenario_fool()
	await scenario_watchman()
	await scenario_rest()
	print("SIDE checks=%d fails=%d" % [checks, fails])
	if fails == 0: print("SIDE OK")
	else: print("SIDE FAILED")
	get_tree().quit()
