extends Node
## Kreuzweg content test (headless).  godot --headless --path . -- --test=t_kreuzweg
## 1. data: templates, dialogues, stock tables, location, map exits and spawns
## 2. every dialogue is walked: targets exist, all nodes reachable, every `if` / `do` string evaluates through G.eval
## 3. the three quests are played through the real dialogue window along several paths; end states are checked
## Prints KREUZWEG OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0
const ERR := "__KW_ERR__"
const MAP := "kreuzweg"
const QUESTS := ["kw_late_caravan", "kw_missing_minute", "kw_two_sermons"]

## Talsperre Kaltwasser says kw_ as well: only what is in the files of this town counts.
var OURS := {"dialogues": DB.read_json("res://data/dialogues/kreuzweg.json", {}), "items": DB.read_json("res://data/items/kreuzweg.json", {})}

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)
	return cond

func ev(expr, where: String):
	## G.eval returns its default when the string does not parse or fails at run time.
	var r = G.eval(expr, ERR)
	ok(not (r is String and r == ERR), "script error in %s: %s" % [where, str(expr)])
	return r

func run_all(effects, where: String) -> void:
	if effects == null: return
	for e in effects: ev(e, where)

# ---------------------------------------------------------------- game setup
func new_game(d: Dictionary, pts: Dictionary = {}, coins := 0) -> void:
	if gs != null and gs.map != null:          # drop the old map without storing it into the fresh state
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
	await gs.enter_map(MAP, "default")
	gs.close_window()
	m = gs.map

func lamps() -> void:
	## Street lamps: a bright edge and a haze under the shade as long as their light burns (ext/lit.gd, "shine" in the props manifest).
	for h in [[12, 0, 0], [23, 15, 99]]:
		G.state["time"] = (int(G.state["time"]) / 1440 * 24 + h[0]) * 60
		await reenter()
		m.set_weather("clear")
		for i in 5: await get_tree().process_frame
		var n: int = m.ext["lit"].lamps_on()
		ok(n >= h[1] and n <= h[2], "%d o'clock: %d street lamps shine" % [h[0], n])

func reenter() -> void:
	await gs.enter_map(MAP, "default")
	gs.close_window()
	m = gs.map

# ---------------------------------------------------------------- driving the real dialogue window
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
	## Chooses the visible, enabled option whose text starts with `prefix`, exactly as a click would.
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

func stage(q: String) -> int: return G.quest(q)
func coins() -> int: return G.money()

# ---------------------------------------------------------------- 1. data
func test_data() -> void:
	print("-- data")
	var def: Dictionary = DB.map(MAP)
	if not ok(not def.is_empty(), "map definition loads"): return
	ok(int(def["w"]) >= 60 and int(def["h"]) >= 56, "map size about 70x64")
	ok(def.get("spawns", {}).has("default") and def["spawns"].has("from_world"), "spawns default and from_world")
	ok(def.has("first_enter") and (def["first_enter"] as Array).size() > 0, "first_enter text")
	var edges := {}
	for e in def.get("exits", []):
		if String(e.get("to", "")) != "world": continue
		if int(e["x"]) == 0: edges["w"] = true
		if int(e["x"]) + int(e["w"]) >= int(def["w"]): edges["e"] = true
		if int(e["y"]) == 0: edges["n"] = true
		if int(e["y"]) + int(e["h"]) >= int(def["h"]): edges["s"] = true
	ok(edges.size() >= 2, "world exits on at least two edges (%s)" % str(edges.keys()))
	var loc: Dictionary = DB.locations.get("kreuzweg", {})
	ok(loc.get("map", "") == MAP and loc.get("spawn", "") == "from_world" and loc.get("known", false) == true, "location kreuzweg: map, spawn, known")
	ok(int(loc.get("x", 0)) == 512 and int(loc.get("y", 0)) == 528 and loc.get("region", "") == "iron_basin", "location kreuzweg: 512,528 iron_basin")
	var named := {}
	var merchants := 0
	var seen_ids := {}
	for a in def.get("actors", []):
		var tpl: String = a.get("tpl", "")
		if String(a.get("id", "")).begins_with("ola"): continue      # what roams the land around (scripts/systems/outland.gd)
		ok(not seen_ids.has(a.get("id", "")), "unique actor id " + str(a.get("id", "")))
		seen_ids[a.get("id", "")] = true
		if not ok(DB.actors.has(tpl), "actor template exists: " + tpl): continue
		var t: Dictionary = DB.actors[tpl]
		ok(DB.manifests["chars"].has(t.get("sprite", "")), "sprite exists for %s: %s" % [tpl, t.get("sprite", "")])
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % t.get("portrait", "")), "portrait exists for " + tpl)
		var dlg: String = a.get("dialogue", t.get("dialogue", ""))
		if dlg != "":
			ok(DB.dialogues.has(dlg), "dialogue exists: " + dlg)
			named[tpl] = true
		else:
			ok((t.get("barks", []) as Array).size() > 0, "actor without dialogue has barks: " + tpl)
		for slot in t.get("eq", {}): ok(DB.items.has(t["eq"][slot]), "equipment item exists: " + str(t["eq"][slot]))
		for e in t.get("inv", []): ok(DB.items.has(e[0]), "inventory item exists: " + str(e[0]))
		if t.has("barter") and not named.has("_m_" + tpl):
			named["_m_" + tpl] = true
			merchants += 1
			var b: Dictionary = t["barter"]
			if ok(DB.loot.has(b.get("stock", "")), "stock table exists: " + str(b.get("stock", ""))):
				for e in DB.loot[b["stock"]].get("items", []) + DB.loot[b["stock"]].get("always", []):
					ok(DB.items.has(e[0]) or DB.loot.has(String(e[0]).trim_prefix("@")), "stock item exists: %s in %s" % [e[0], b["stock"]])
				ok(G.roll_loot(b["stock"]).size() >= 4, "stock table rolls goods: " + b["stock"])
	var n_named := 0
	for k in named:
		if not String(k).begins_with("_m_") and k != "kw_guard": n_named += 1
	ok(n_named >= 14 and n_named <= 40, "14 to 40 named NPCs with dialogue, later content adds people through map_adds (found %d)" % n_named)
	ok(merchants >= 4, "at least 4 merchants (found %d)" % merchants)
	for p in def.get("props", []):
		if p.has("dialogue"): ok(DB.dialogues.has(p["dialogue"]), "prop dialogue exists: " + str(p["dialogue"]))
		if p.get("container") is Dictionary:
			for e in p["container"].get("items", []): ok(DB.items.has(e[0]), "container item exists: " + str(e[0]))
			if p["container"].has("loot"): ok(DB.loot.has(p["container"]["loot"]), "container loot table exists")
		if p.has("prop"): ok(DB.manifests["props"].has(p["prop"]), "prop sprite in manifest: " + str(p["prop"]))
	for z in def.get("zones", []):
		if z.has("roof"): ok(DB.manifests["roofs"].has("%s_%dx%d" % [z["roof"], int(z["w"]), int(z["h"])]), "roof in manifest: %s %dx%d" % [z["roof"], int(z["w"]), int(z["h"])])
	for q in QUESTS:
		if ok(DB.quests.has(q), "quest exists: " + q):
			ok(DB.quests[q].get("cat", "") == "side", "quest cat side: " + q)
			var ends := 0
			for s in DB.quests[q]["stages"]:
				if DB.quests[q]["stages"][s].get("done", false): ends += 1
			ok(ends >= 2, "%s has at least two different endings (%d)" % [q, ends])

# ---------------------------------------------------------------- 2. every dialogue, every script string
func _tpl_for(dlg_id: String) -> String:
	for tpl in DB.actors:
		if String(tpl).begins_with("kw_") and DB.actors[tpl].get("dialogue", "") == dlg_id: return tpl
	return ""

func test_scripts() -> void:
	print("-- dialogues and scripts (throwaway state, no map)")
	G.reset()
	print("   (self-check of the error detector: the next two engine errors about kw_selfcheck are intended)")
	var bad1 = G.eval("kw_selfcheck_no_such_call()", ERR)
	var bad2 = G.eval("kw_selfcheck(", ERR)
	ok(bad1 is String and bad1 == ERR and bad2 is String and bad2 == ERR, "the error detector catches a failing and an unparsable script string")
	G.state["player"] = G.new_player({"name": "Throwaway", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.give("coin", 5000, true)
	var n_dlg := 0
	var n_nodes := 0
	var n_expr := 0
	var rx := RegEx.new()
	rx.compile("(?:give|take|has_item)\\('([^']+)'")
	for did in DB.dialogues:
		if not OURS["dialogues"].has(did): continue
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
		while stack.size() > 0:
			var nid: String = stack.pop_back()
			if nid == "end" or nid == "barter" or reach.has(nid): continue
			if not ok(nodes.has(nid), "%s: target node exists: %s" % [did, nid]): continue
			reach[nid] = true
			var nd: Dictionary = nodes[nid]
			var where := "%s.%s" % [did, nid]
			var t = nd.get("text", "")
			if t is Array:
				ok(not (t[t.size() - 1] as Dictionary).has("if"), where + ": text list ends with a default")
				for e in t:
					if e is Dictionary and e.has("if"): ev(e["if"], where); n_expr += 1
			else: ok(String(t) != "", where + ": has text")
			if nd.has("goto"): stack.append(nd["goto"])
			ok((nd.get("options", []) as Array).size() > 0 or nd.has("goto"), where + ": has options")
			var all: Array = nd.get("do", []).duplicate()
			for o in nd.get("options", []):
				ok(o.has("to") and String(o.get("text", "")) != "", where + ": option has text and target")
				stack.append(o.get("to", "end"))
				if o.has("fail"): stack.append(o["fail"])
				if o.has("if"): ev(o["if"], where); n_expr += 1
				if o.has("skill"): ok(DB.skills.has(o["skill"][0]), where + ": skill exists " + str(o["skill"][0]))
				if o.has("attr"): ok(Rules.ATTRS.has(o["attr"][0]), where + ": attribute exists " + str(o["attr"][0]))
				if o.get("to", "") == "barter": ok(tpl != "" and DB.actors[tpl].has("barter"), where + ": barter option belongs to a merchant")
				all.append_array(o.get("do", []))
				all.append_array(o.get("fail_do", []))
			for e in all:
				for mt in rx.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s: item exists: %s" % [where, mt.get_string(1)])
				ev(e, where); n_expr += 1
		for nid in nodes: ok(reach.has(nid), "%s: node reachable: %s" % [did, nid])
		n_nodes += nodes.size()
	ok(n_dlg >= 16, "Kreuzweg dialogues found: %d" % n_dlg)
	for q in QUESTS:
		for s in DB.quests[q]["stages"]:
			var sd: Dictionary = DB.quests[q]["stages"][s]
			ok(String(sd.get("log", "")).length() > 40, "%s stage %s has a log text" % [q, s])
			for e in sd.get("do", []): ev(e, "%s.%s" % [q, s]); n_expr += 1
	var def: Dictionary = DB.map(MAP)
	for e in def.get("first_enter", []) + def.get("on_enter", []): ev(e, "map.first_enter"); n_expr += 1
	for p in def.get("props", []):
		if p.has("if"): ev(p["if"], "prop.if"); n_expr += 1
		for e in (p["use"] if p.get("use") is Array else ([p["use"]] if p.has("use") else [])): ev(e, "prop.use " + str(p.get("id", ""))); n_expr += 1
		if p.has("door") and p["door"].has("req"): ev(p["door"]["req"], "door.req"); n_expr += 1
	for a in def.get("actors", []):
		if a.has("if"): ev(a["if"], "actor.if"); n_expr += 1
		for e in a.get("on_death", []): ev(e, "actor.on_death"); n_expr += 1
	for z in def.get("zones", []):
		for e in z.get("enter", []): ev(e, "zone.enter"); n_expr += 1
	for tr in def.get("triggers", []):
		if tr.has("if"): ev(tr["if"], "trigger.if"); n_expr += 1
		for e in tr.get("do", []): ev(e, "trigger.do"); n_expr += 1
	for id in DB.items:
		if OURS["items"].has(id):
			ok(DB.items[id].get("type", "") == "quest", "Kreuzweg item is a quest item: " + id)
			ok(ResourceLoader.exists("res://assets/ui/icons/%s.png" % DB.items[id].get("icon", id)), "icon exists for " + id)
	print("   %d dialogues, %d nodes, %d script strings evaluated" % [n_dlg, n_nodes, n_expr])
	G.ctx = {}

# ---------------------------------------------------------------- 3. the map in the engine
func test_map() -> void:
	print("-- map in the engine")
	await new_game({})
	ok(m != null and m.id == MAP, "map loaded through a GameScreen")
	ok(G.state["world"]["known"].has("kreuzweg"), "first_enter marks Kreuzweg on the world map")
	var def: Dictionary = m.def
	for a in def.get("actors", []):
		if a.has("if") or String(a.get("id", "")).begins_with("ola"): continue
		var act = m.actor_by_id(a["id"])
		if not ok(act != null, "actor spawned: " + str(a["id"])): continue
		ok(not act.hostile_now, "actor is not hostile: " + str(a["id"]))
		ok(m.find_path(m.player.hex, act.hex, m.player, 1).size() > 0, "player can walk to " + str(a["id"]))
	ok(m.actor_by_id("kw_jette") == null, "Jette is not in town before she is freed")
	for pid in ["kw_toll_clock", "kw_toll_safe", "kw_nadel_safe", "kw_recruit_table", "kw_cinder"]: ok(m.props.has(pid), "prop present: " + pid)
	ok(not m.props.has("kw_banner_dir") and not m.props.has("kw_banner_ash"), "no faction banner over the town at the start")
	for name in def["spawns"]:
		var sp: Array = def["spawns"][name]
		ok(not m.is_blocked(Vector2i(int(sp[0]), int(sp[1]))), "spawn is free: " + str(name))
	# a game saved where the bridge lies now, or in what it cuts off behind it, goes on in the town
	for at in [Vector2i(33, 5), Vector2i(34, 4), Vector2i(38, 4), Vector2i(36, 12)]:
		m.player.hex = at
		await gs.enter_map(MAP, "_saved")
		m = gs.map
		var d: Array = def["spawns"]["default"]
		ok(not m.find_path(m.player.hex, Vector2i(int(d[0]), int(d[1])), m.player, 1).is_empty(), "a game saved at %s goes on at %s and is not shut in" % [str(at), str(m.player.hex)])
	# the gate trigger hails a stranger coming up the west road
	m.player.teleport(Vector2i(4, 32))
	m._check_triggers()
	ok(gs.window_name == "dialogue" and node() == "first", "gate trigger opens Sergeant Dietz's first dialogue")
	gs.close_window()
	# stealing has consequences: opening an owned box runs its script
	G.player["skill_pts"]["lockpicking"] = 150
	m._open_container(m.props["kw_toll_safe"])
	gs.close_window()
	ok(G.flag("kw_robbed_toll") == true, "breaking the toll strongbox sets kw_robbed_toll")
	if talk("kw_weiss"): ok(node() == "robbed", "Weiss confronts the thief (node %s)" % node())
	path(["Prove it."])
	ok(G.flag("kw_weiss_hostile") == true and G.rep("free_cities") <= -10, "refusing costs Free Cities reputation and closes the toll office")
	gs.close_window()
	if talk("kw_weiss"): ok(node() == "hostile", "Weiss refuses all business afterwards")
	gs.close_window()

# ---------------------------------------------------------------- 4. quests
func scenario_talker() -> void:
	## Smart, honest: the clock told truthfully, the ransom paid by the toll office, the plain truth at the inn.
	print("-- scenario A: truth / toll office pays / plain truth")
	await new_game({"attrs": {"INT": 7, "CHA": 7}}, {"persuasion": 60, "science": 50}, 100)
	G.give("death_certificate", 1, true)
	var c0 := coins()
	if talk("kw_dietz"):
		ok(node() == "first", "Dietz: first meeting")
		ok(not has_opt("ME "), "normal player does not see the dumb option")
		path(["Kessler. From Eisenheim.", "Eisenheim is empty", "About the toll.", "Pay the toll.", "[Go in.]"])
	ok(G.flag("kw_told_dietz") == true and G.flag("kw_toll_paid") == true and coins() == c0 - 5, "Dietz told, toll of 5 paid")
	# --- Sixty-One Seconds, by the truth
	if talk("kw_tilda"): path(["You were Brandt's apprentice", "[Show her the certificate.]", "I'll open it."])
	ok(stage("kw_missing_minute") == 10 and G.has_item("kw_clock_key") and G.has_item("kw_brandt_letter"), "Tilda gives key and letter, quest at 10")
	gs.close_window()
	if use_prop("kw_toll_clock"): path(["Use the small brass key.", "Study it before", "Take the unit out.", "[Pocket"])
	ok(stage("kw_missing_minute") == 20 and G.has_item("kw_sync_unit"), "synchroniser taken from the toll clock, quest at 20")
	if use_prop("kw_toll_clock"): ok(node() == "empty", "toll clock is empty afterwards")
	if talk("kw_tilda"): path(["I opened the plate.", "Will you say that to Weiss?", "I'll remember."])
	ok(G.flag("kw_tilda_backs") == true, "Tilda will back the explanation")
	c0 = coins()
	if talk("kw_weiss"): path(["What is this about the clock?", "And if it wasn't her fault?", "I'll look inside the clock.", "This was behind a plate", "Send for Tilda Marek.", "Good day, Tollmaster."])
	ok(G.quest_done("kw_missing_minute") and stage("kw_missing_minute") == 100, "Sixty-One Seconds done by the truth (stage %d)" % stage("kw_missing_minute"))
	ok(coins() == c0 + 120 and G.flag("kw_tilda_cleared") == true and G.rep("free_cities") >= 6, "Weiss pays 120, Tilda cleared, Free Cities reputation up")
	ok(m.actor_by_id("kw_tilda") != null and G.has_item("kw_sync_unit"), "Tilda stays in town and the player keeps the synchroniser")
	if talk("kw_kranz"):
		ok(node() == "thanks", "Kranz thanks the player (node %s)" % node())
		ok(is_equal_approx(float(m.actor_by_id("kw_kranz").c["barter"]["markup"]), 1.1), "Kranz sells near cost: markup 1.1")
		ok(G.has_item("ammo_9mm", 24), "Kranz's gift of ammunition")
	# --- Six Wagons West, paid by the toll office because the clock was settled honestly
	if talk("kw_bruno"): path(["No wagons, and no tracks", "I'll talk to her."])
	ok(stage("kw_late_caravan") == 10, "Six Wagons West started")
	if talk("kw_rika"): path(["I'm from Eisenheim.", "[Sit.]", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	ok(stage("kw_late_caravan") == 20 and G.flag("kw_rika_trust") == true and G.state["world"]["known"].has("rustpit"), "Rika talked: stage 20, trust, Rustpit on the map")
	if talk("kw_bruno"):
		c0 = coins()
		path(["Rustpit took the wagons", "I'll get her back."])
		ok(coins() == c0 + 90, "Bruno hands over his 90 tokens")
	if talk("kw_nadel"): path(["Rustpit took the Haas wagons.", "I'll be back."])
	ok(stage("kw_late_caravan") == 30, "Nadel named the price: stage 30")
	if talk("kw_vesna"):
		path(["Glad?", "I'll think about it.", "Rustpit holds three Haas drivers"])
		ok(not has_opt("Pay it."), "the Children do not pay while the town has not knelt")
	if talk("kw_weiss"):
		path(["Rustpit holds Jette Haas"])
		ok(has_opt("Thank you, Tollmaster."), "Weiss offers to pay because the clock was settled by the truth")
		path(["Thank you, Tollmaster.", "I'll tell him."])
	ok(G.quest_done("kw_late_caravan") and stage("kw_late_caravan") == 110, "Six Wagons West done: toll office paid (stage %d)" % stage("kw_late_caravan"))
	ok(G.flag("kw_jette_free") == true and int(G.num("kw_jette_day")) == G.day() + 2, "Jette is due in two days")
	if talk("kw_bruno"):
		ok(node() == "reward", "Bruno rewards the player")
		c0 = coins()
		path(["Thank you, Bruno."])
		ok(coins() == c0 + 160 and G.has_item("kw_caravan_token"), "160 tokens and the Haas passage token")
	if talk("kw_marta"): ok(node() == "thanks", "Marta thanks the player and feeds them for nothing")
	gs.close_window()
	ok(m.actor_by_id("kw_jette") == null, "Jette is not yet home")
	# --- What Happened to Eisenheim: the news was told to Vesna above, so the quest is running
	ok(stage("kw_two_sermons") == 10, "telling Vesna started What Happened to Eisenheim")
	if talk("kw_ramm"):
		path(["What have you got?"])
		ok(has_opt("A bunk for the night."), "a bunk costs tokens before the quest")
		path(["[Stand on a chair.]"])
		ok(has_opt("Rika. Stand up."), "Rika will stand up because the player earned her trust")
		path(["Rika. Stand up.", "[Get down.]", "[Later.]"])
	ok(G.quest_done("kw_two_sermons") and stage("kw_two_sermons") == 120, "What Happened to Eisenheim done: plain truth (stage %d)" % stage("kw_two_sermons"))
	ok(G.flag("kw_town_truth") == true and G.flag("kw_free_bed") == true and G.rep("directorate") < 0, "truth: free bed, Directorate displeased")
	ok(m.actor_by_id("kw_stahl") == null and G.flag("gone_kw_stahl") == true, "Lieutenant Stahl has left town")
	ok(m.actor_by_id("kw_vesna") != null, "Sister Vesna stays")
	var t0 := int(G.state["time"])
	c0 = coins()
	if talk("kw_ramm"): path(["My bunk, Otto.", "[Morning.]"])
	ok(int(G.state["time"]) - t0 == 480 and coins() == c0, "the free bunk: 8 hours of rest, no charge")
	# --- two days later Jette is home, the recruiting table is gone
	G.add_time(48)
	await reenter()
	ok(m.actor_by_id("kw_jette") != null, "two days later Jette Haas stands in the caravan yard")
	ok(not m.props.has("kw_recruit_table"), "Stahl's recruiting table is gone from the square")
	ok(m.actor_by_id("kw_stahl") == null, "Stahl is still gone after re-entering")
	if talk("kw_jette"): path(["Rika says you had the glass"])
	ok(G.flag("kw_jette_told") == true, "Jette tells what she saw in the square")
	gs.close_window()

func scenario_soldier() -> void:
	## The muster, the Directorate raid, and Tilda blamed.
	print("-- scenario B: Directorate muster / patrol raid / Tilda blamed")
	await new_game({}, {"intimidation": 60}, 50)
	if talk("kw_stahl"): path(["Watchman.", "I'll think about it."])
	ok(stage("kw_two_sermons") == 10 and G.flag("kw_news_out") == true, "telling Stahl starts the quest")
	if talk("kw_bruno"): path(["I was on night patrol", "I'll talk to her."])
	if talk("kw_rika"): path(["Bruno sent me.", "Three people are in a hole", "[Go.]"])
	ok(stage("kw_late_caravan") == 20 and G.flag("kw_rika_scared") == true and not G.flag("kw_rika_trust"), "Rika bullied: stage 20, no trust")
	if talk("kw_nadel"): path(["Rustpit took the Haas wagons.", "I'll be back."])
	if talk("kw_stahl"):
		path(["Rustpit holds three Haas drivers"])
		ok(not has_opt("The old weigh station"), "no patrol while Kreuzweg is not a Directorate town")
	var c0 := coins()
	if talk("kw_stahl"): path(["I'll stand on your table.", "Do it.", "[Step down.]"])
	ok(G.quest_done("kw_two_sermons") and stage("kw_two_sermons") == 100, "What Happened to Eisenheim done: muster (stage %d)" % stage("kw_two_sermons"))
	ok(coins() == c0 + 150 and G.rep("directorate") == 10 and G.rep("children_of_ash") < 0 and G.flag("kw_town_directorate") == true, "150 tokens, Directorate +10, Children down")
	ok(m.actor_by_id("kw_vesna") == null and m.actor_by_id("kw_convert1") == null, "Sister Vesna and her pilgrims have left")
	if talk("kw_ramm"):
		path(["What have you got?"])
		ok(not has_opt("[Stand on a chair.]"), "no speech at the inn after the muster")
	if talk("kw_rika"): ok(node() == "after_scared", "Rika will not talk to the player again")
	if talk("kw_stahl"):
		ok(node() == "won", "Stahl greets a friend of the Directorate")
		path(["Rustpit holds three Haas drivers", "The old weigh station", "[Leave.]"])
	ok(G.quest_done("kw_late_caravan") and stage("kw_late_caravan") == 140, "Six Wagons West done: patrol raid (stage %d)" % stage("kw_late_caravan"))
	ok(G.flag("kw_till_dead") == true and G.flag("kw_jette_free") == true, "Jette free, Till Brenninger dead")
	ok(m.actor_by_id("kw_nadel") == null and G.flag("kw_nadel_gone") == true, "Nadel vanished from his alley")
	if talk("kw_marta"): ok(node() == "grief", "Marta's kitchen is shut")
	if talk("kw_bruno"):
		ok(node() == "reward", "Bruno pays what he owes")
		path(["..."])
		ok(not G.has_item("kw_caravan_token"), "no passage token after the raid")
	# Tilda blamed
	if talk("kw_weiss"): path(["What is this about the clock?", "And if it wasn't her fault?", "We'll see."])
	c0 = coins()
	var k0 := G.karma()
	if talk("kw_weiss"): path(["I looked. It was neglect.", "I'll sign.", "[Leave.]"])
	ok(G.quest_done("kw_missing_minute") and stage("kw_missing_minute") == 120, "Sixty-One Seconds done: Tilda blamed (stage %d)" % stage("kw_missing_minute"))
	ok(coins() == c0 + 150 and G.karma() < k0 and G.flag("kw_tilda_gone") == true, "150 tokens, karma down")
	ok(m.actor_by_id("kw_tilda") == null, "Tilda Marek has left Kreuzweg")
	if talk("kw_kranz"):
		ok(node() == "closed", "Kranz closes his shop to the player (node %s)" % node())
		ok(not has_opt("Show me"), "no trade with Kranz")
	gs.close_window()
	await reenter()
	ok(m.props.has("kw_banner_dir"), "the Directorate banner hangs over the west gate")
	ok(not m.props.has("kw_cinder") and m.props.has("kw_cold_hearth"), "the Cinder is gone, a cold hearth remains")
	ok(m.actor_by_id("kw_tilda") == null and m.actor_by_id("kw_vesna") == null and m.actor_by_id("kw_nadel") == null, "the departed stay away after re-entering")
	gs.close_window()

func scenario_fool() -> void:
	## INT 2: dumb voices, the clock opened by a fool, the vigil at the Cinder, and the fixer killed.
	print("-- scenario C: low Intelligence / vigil / fixer killed")
	await new_game({"attrs": {"INT": 2, "STR": 8}}, {}, 400)
	if talk("kw_dietz"):
		var only_dumb := true
		for e in gs.window._cur:
			if not e[0].get("dumb", false) and not e[0].get("any", false): only_dumb = false
		ok(only_dumb and has_opt("ME Kessler."), "INT 2 sees only the dumb voice at the gate: " + str(visible()))
		path(["ME Kessler.", "FIVE.", "[Go in.]"])
	if talk("kw_tilda"): path(["TICK TOCK?", "ME OPEN LITTLE DOOR."])
	ok(G.has_item("kw_clock_key") and stage("kw_missing_minute") == 10, "Tilda trusts the fool with the key")
	if use_prop("kw_toll_clock"):
		ok(has_opt("HIT CLOCK.") and has_opt("Use the small brass key."), "the clock offers the key and a fist")
		path(["Use the small brass key.", "Take the unit out.", "[Pocket"])
	if talk("kw_weiss"): path(["CLOCK BROKE?", "TOKENS GOOD."])
	if talk("kw_weiss"): path(["This was behind a plate", "CLOCK HAS EAR INSIDE.", "TOKENS NOW?", "Good day, Tollmaster."])
	ok(G.quest_done("kw_missing_minute") and stage("kw_missing_minute") == 100, "Sixty-One Seconds done by a fool's report (stage %d)" % stage("kw_missing_minute"))
	# the vigil
	if talk("kw_vesna"): path(["FIRE GREEN.", "HOME. HOME EMPTY NOW.", "ME THINK ABOUT IT.", "I'll kneel at your fire", "Kneel.", "[Rise.]"])
	ok(G.quest_done("kw_two_sermons") and stage("kw_two_sermons") == 110, "What Happened to Eisenheim done: vigil (stage %d)" % stage("kw_two_sermons"))
	ok(G.flag("kw_town_ash") == true and G.rep("children_of_ash") == 10 and m.actor_by_id("kw_stahl") == null, "ash on the square, Stahl gone")
	# the caravan: the fool hears Rika out, then the fixer dies
	if talk("kw_bruno"): path(["NO WAGONS."])
	if talk("kw_rika"): path(["YOU SAD.", "OKAY.", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	if talk("kw_nadel"): path(["YOU BAD MAN?", "OKAY MIDDLING MAN.", "Rustpit took the Haas wagons.", "Let's talk about that price."])
	ok(stage("kw_late_caravan") == 30 and has_opt("ME GIVE 300 SHINY.") and has_opt("ME HIT YOU"), "the fool can pay or fight")
	gs.close_window()
	if talk("kw_vesna"):
		ok(node() == "won", "Vesna after the vigil")
		path(["Rustpit holds three Haas drivers"])
		ok(has_opt("Pay it."), "the Children would pay now that the town kneels")
	gs.close_window()
	G.kill("kw_nadel")
	ok(G.flag("dead_kw_nadel") == true and G.flag("kw_nadel_dead") == true, "Nadel is dead (on_death ran)")
	m._check_triggers()
	var q: Dictionary = G.state["quests"].get("kw_late_caravan", {})
	ok(q.get("failed", false) == true and stage("kw_late_caravan") == 190, "Six Wagons West fails when the fixer dies (stage %d)" % stage("kw_late_caravan"))
	ok(m.actor_by_id("kw_bruno") == null and G.flag("kw_bruno_gone") == true, "Bruno Haas has gone west alone")
	gs.close_window()
	await reenter()
	ok(m.props.has("kw_banner_ash") and not m.props.has("kw_recruit_table"), "ash banner on the square, recruiting table gone")
	gs.close_window()

func scenario_fixer() -> void:
	## Theft and the alley: forged ledger, the tally book handed to the Sergeant, the Tollmaster's hush money.
	print("-- scenario D: forged page / fixer arrested / hush money")
	await new_game({}, {"lockpicking": 150, "trading": 60}, 200)
	if talk("kw_kranz"): path(["'Kranz and Niece'?", "I'll look into it."])
	ok(stage("kw_missing_minute") == 10, "Kranz can start Sixty-One Seconds")
	var c0 := coins()
	if talk("kw_nadel"): path(["What sort of things", "Let's talk business.", "Could a page of the toll day book", "Do it.", "[Leave.]"])
	ok(G.quest_done("kw_missing_minute") and stage("kw_missing_minute") == 110 and coins() == c0 - 80, "Sixty-One Seconds done: forged for 80 tokens (stage %d)" % stage("kw_missing_minute"))
	ok(G.flag("kw_ledger_forged") == true and G.rep("scrap_kings") == 6 and m.actor_by_id("kw_tilda") != null, "ledger forged, Scrap Kings pleased, Tilda keeps her post")
	if talk("kw_bruno"): path(["No wagons, and no tracks", "I'll talk to her."])
	if talk("kw_rika"): path(["I'm from Eisenheim.", "[Sit.]", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	if talk("kw_nadel"):
		path(["Rustpit took the Haas wagons.", "Let's talk about that price."])
		ok(has_opt("There's a page of Weiss's day book"), "the forgery buys a partner's price for the ransom")
	gs.close_window()
	m._open_container(m.props["kw_nadel_safe"])
	var inv: Array = m.props["kw_nadel_safe"]["def"]["container"].get("inv", [])
	var found := false
	for it in inv:
		if it["id"] == "kw_ransom_note": found = true
	ok(found and G.flag("kw_nadel_box") == true, "the fixer's strongbox holds his tally book; opening it is noticed")
	gs.close_window()
	G.give("kw_ransom_note", 1, true)          # the loot window would move it; the test takes it directly
	if talk("kw_dietz"): path(["A scavenger.", "About the toll.", "Pay the toll.", "[Go in.]"])     # persuasion 30 passes: the lie is entered in the gate book
	c0 = coins()
	if talk("kw_dietz"): path(["I have proof that Nadel", "Do it.", "Good work, Sergeant."])
	ok(G.quest_done("kw_late_caravan") and stage("kw_late_caravan") == 130, "Six Wagons West done: fixer arrested (stage %d)" % stage("kw_late_caravan"))
	ok(m.actor_by_id("kw_nadel") == null and not G.has_item("kw_ransom_note") and coins() == c0 + 60, "Nadel in irons, tally book handed over, 60 tokens from the watch")
	ok(G.rep("scrap_kings") == -4 and G.rep("free_cities") >= 8, "Scrap Kings angry, Free Cities grateful")
	# hush money
	if talk("kw_weiss"): path(["Eisenheim wants nothing.", "I'll think about it."])
	ok(stage("kw_two_sermons") == 10, "telling Weiss starts the quest")
	c0 = coins()
	if talk("kw_weiss"): path(["What is it worth to you", "My town is worth more", "[Leave.]"])
	ok(G.quest_done("kw_two_sermons") and stage("kw_two_sermons") == 130 and coins() == c0 + 180, "What Happened to Eisenheim done: silence for 180 tokens (stage %d)" % stage("kw_two_sermons"))
	ok(G.flag("kw_town_hush") == true and m.actor_by_id("kw_stahl") != null and m.actor_by_id("kw_vesna") != null, "both preachers stay, with nothing to preach on")
	if talk("kw_stahl"):
		path(["My trade's my own.", "We'll see."])
		ok(not has_opt("I'll stand on your table."), "no muster after the hush")
	gs.close_window()

func scenario_payer() -> void:
	## Remaining endings of Six Wagons West: plain payment, and blackmail with the tally book.
	print("-- scenario E: ransom paid / blackmail")
	await new_game({}, {}, 400)
	if talk("kw_rika"): path(["I'm from Eisenheim.", "[Sit.]", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	ok(stage("kw_late_caravan") == 20, "the quest can start with Rika, without Bruno")
	var c0 := coins()
	if talk("kw_nadel"): path(["Rustpit took the Haas wagons.", "Let's talk about that price.", "Pay the three hundred.", "Two days, Nadel."])
	ok(G.quest_done("kw_late_caravan") and stage("kw_late_caravan") == 100 and coins() == c0 - 300, "Six Wagons West done: ransom paid (stage %d)" % stage("kw_late_caravan"))
	if talk("kw_bruno"): ok(node() == "reward", "Bruno rewards a stranger he never hired")
	gs.close_window()
	await new_game({}, {}, 20)
	G.give("kw_ransom_note", 1, true)
	c0 = coins()
	if talk("kw_rika"): path(["I'm from Eisenheim.", "[Sit.]", "Go on.", "And then?", "Thank you, Rika.", "I'll remember that."])
	if talk("kw_nadel"): path(["Rustpit took the Haas wagons.", "Let's talk about that price.", "[Lay his tally book", "All three home, free, at the west gate", "Two days, Nadel."])
	ok(G.quest_done("kw_late_caravan") and stage("kw_late_caravan") == 120 and coins() == c0, "Six Wagons West done: blackmail, nobody paid (stage %d)" % stage("kw_late_caravan"))
	if talk("kw_nadel"):
		ok(node() == "leashed", "Nadel on a leash")
		path(["Show me what you're selling."])
		var nd = m.actor_by_id("kw_nadel")
		ok(nd != null and is_equal_approx(float(nd.c["barter"]["markup"]), 1.25), "Nadel gives a friend's price: markup 1.25")
	gs.close_window()

func _ready() -> void:
	await get_tree().process_frame
	test_data()
	test_scripts()
	await test_map()
	await lamps()
	await scenario_talker()
	await scenario_soldier()
	await scenario_fool()
	await scenario_fixer()
	await scenario_payer()
	print("KREUZWEG checks=%d fails=%d" % [checks, fails])
	if fails == 0: print("KREUZWEG OK")
	else: print("KREUZWEG FAILED")
	get_tree().quit()
