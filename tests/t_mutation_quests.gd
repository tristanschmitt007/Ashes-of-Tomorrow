extends Node
## Mutation quests (A37), headless.  godot --headless --path . -- --test=t_mutation_quests
## 1. data: six quests, one per mutation category, at least three endings each; templates, items, lore, map additions
## 2. every mq_ dialogue is walked: targets exist, all nodes reachable, every `if` / `do` string evaluates through G.eval
## 3. the five maps in the engine: the people of the quests stand there, are peaceful and can be walked to
## 4. every quest is played through the real dialogue window to EVERY ending; consequences are checked
##    (faction standing, karma, companions, epilogue flags, mutation offers accepted and refused, deadlines)
## Prints MUTATION QUESTS OK only when every check passed.
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0
var played := {}                       # quest id -> {ending stage: true}
const ERR := "__MQ_ERR__"
## quest -> [mutation category, a mutation of that category the story is about, map it starts on, endings that must be played]
const QUESTS := {
	"mq_dead_weight": ["physical", "siege_muscles", "bonefield", [100, 110, 120, 130]],
	"mq_corrective": ["sensory", "nightglass_eyes", "kreuzweg", [100, 105, 110, 120, 130, 140]],
	"mq_fit": ["survival", "gill_lungs", "eisenheim", [100, 110, 120, 130, 140]],
	"mq_saints_marrow": ["regeneration", "rapid_knit", "roadhouse", [100, 110, 120, 125, 130]],
	"mq_night_light": ["bioelectric", "living_battery", "eisenheim", [100, 110, 120, 130]],
	"mq_listening": ["mental", "choir_link", "seebad_luna", [100, 105, 110, 120, 130, 140]]}
const MAPS := ["bonefield", "kreuzweg", "eisenheim", "roadhouse", "seebad_luna"]
const DAY2 := 34.0                     # hours since the start of the game: day 2, 10:00 (the census has reached Eisenheim)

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

func mine(id) -> bool: return String(id).begins_with("mq_")

# ---------------------------------------------------------------- game setup
func new_game(map_id: String, d: Dictionary = {}, pts: Dictionary = {}, coins := 0, hours := 10.0, before := Callable()) -> void:
	if gs != null and gs.map != null:
		gs.close_window()
		if gs.map.in_combat and gs.map.combat.has_method("end"): gs.map.combat.end()
		gs.map.queue_free()
		gs.map = null
		await get_tree().process_frame
	G.reset()
	var ch := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}
	ch.merge(d, true)
	G.state["player"] = G.new_player(ch)
	for a in d.get("attrs", {}): G.player["attrs"][a] = d["attrs"][a]
	for s in pts: G.player["skill_pts"][s] = int(pts[s])
	G.state["time"] = int(hours * 60)
	if coins > 0: G.give("coin", coins, true)
	if before.is_valid(): before.call()
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await go(map_id)

func go(map_id: String, spawn := "default") -> void:
	if gs.map != null:
		gs.close_window()
		if gs.map.in_combat and gs.map.combat.has_method("end"): gs.map.combat.end()
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	m = gs.map

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func until(cond: Callable, max_s := 6.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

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

func opt_enabled(prefix: String) -> bool:
	if gs.window == null or gs.window_name != "dialogue": return false
	for e in gs.window._cur:
		if G.fmt(String(e[0].get("text", ""))).begins_with(prefix): return bool(e[2])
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
func step() -> void:
	## the player takes a step where he stands: the triggers under his feet look at the world again
	gs.close_window()
	m._on_player_step()

func inst_of(id: String):
	for it in G.player["inv"]:
		if it.get("id", "") == id: return it
	return null

func ended(q: String, st: int, what: String) -> bool:
	## a quest reached one of its endings through play
	var good := ok(stage(q) == st and (G.quest_done(q) or G.quest_failed(q)), "%s ends at %d: %s (stage %d, done %s)" % [q, st, what, stage(q), str(G.quest_done(q))])
	if good:
		if not played.has(q): played[q] = {}
		played[q][st] = true
	return good

func stored(map_id: String, actor_id: String) -> bool:
	## the map the player has left keeps this actor in the save (such an actor comes back whatever "gone_<id>" says)
	var sa = G.state["maps"].get(map_id, {}).get("actors", {})
	return sa is Dictionary and sa.has(actor_id) and not sa[actor_id].get("removed", false)

func gone(actor_id: String) -> bool:
	var a = m.actor_by_id(actor_id)
	return a == null or a.dead

func offer(item_id: String, mut_id: String) -> void:
	## A thing that offers one named mutation: refused, it comes back; accepted, the mutation is the player's and the thing is used up.
	gs.close_window()
	if not ok(inst_of(item_id) != null, "the player holds " + item_id): return
	m.paused = false
	G.use_item(G.player, inst_of(item_id))
	var came: bool = await until(func(): return gs.window_name == "mutation_offer")
	if not ok(came, "%s: an offer window opens" % item_id): return
	ok(String(gs.window.mut_id) == mut_id and gs.window.b_accept != null and gs.window.b_refuse != null, "%s offers %s, with ACCEPT and REFUSE (%s)" % [item_id, mut_id, str(gs.window.mut_id)])
	gs.window.refuse()
	await frames()
	ok(not G.knows_mut(mut_id) and G.count_item(G.player, item_id) == 1 and gs.window == null, "%s refused: no mutation, and it is back in the pack" % item_id)
	G.use_item(G.player, inst_of(item_id))
	came = await until(func(): return gs.window_name == "mutation_offer")
	if not ok(came, "%s: the offer can be asked for again" % item_id): return
	gs.window.accept()
	await frames()
	ok(G.has_mut(mut_id) and G.count_item(G.player, item_id) == 0, "%s accepted: %s is awake, the thing is used up" % [item_id, mut_id])
	G.give(item_id, 1, true)
	G.use_item(G.player, inst_of(item_id))
	await frames(4)
	ok(gs.window == null and G.count_item(G.player, item_id) == 1, "%s a second time: nothing to offer, it comes back" % item_id)

# ---------------------------------------------------------------- 1. data
func test_data() -> void:
	print("-- data")
	var cats := {}
	for q in QUESTS:
		var spec: Array = QUESTS[q]
		if not ok(DB.quests.has(q), "quest exists: " + q): continue
		var qd: Dictionary = DB.quests[q]
		ok(qd.get("cat", "") == "mutation", "quest cat mutation: " + q)
		ok(DB.locations.has(qd.get("loc", "")) and String(qd.get("loc", "")) == String(spec[2]), "%s starts at %s" % [q, spec[2]])
		ok(String(DB.mutations.get(spec[1], {}).get("cat", "")) == String(spec[0]), "%s is about %s, a %s mutation" % [q, spec[1], spec[0]])
		cats[spec[0]] = true
		var ends := 0
		var good_ends := 0
		for s in qd["stages"]:
			var sd: Dictionary = qd["stages"][s]
			ok(String(sd.get("log", "")).length() > 40, "%s stage %s has a log text" % [q, s])
			if sd.get("done", false) or sd.get("failed", false): ends += 1
			if sd.get("done", false): good_ends += 1
			if not sd.get("done", false) and not sd.get("failed", false): ok(String(sd.get("obj", "")) != "", "%s stage %s has an objective" % [q, s])
		ok(good_ends >= 3, "%s can be finished in at least three ways (%d)" % [q, good_ends])
		for st in spec[3]: ok(qd["stages"].has(str(st)), "%s has the ending %d" % [q, st])
		ok(ends == (spec[3] as Array).size(), "%s: the test knows every ending (%d of %d)" % [q, (spec[3] as Array).size(), ends])
	ok(cats.size() == 6, "one quest for each of the six mutation categories: " + str(cats.keys()))
	# features of the quest system and the dialogue system that the assignment asks for
	var marks := 0
	var counters := 0
	var deadlines := 0
	for q in QUESTS:
		for s in DB.quests[q]["stages"]:
			var sd: Dictionary = DB.quests[q]["stages"][s]
			marks += (sd.get("mark", []) as Array).size()
			counters += (sd.get("count", []) as Array).size()
			if sd.has("hours"): deadlines += 1
	ok(marks >= 12 and counters >= 5 and deadlines >= 5, "markers, counters and deadlines are used (%d / %d / %d)" % [marks, counters, deadlines])
	for tpl in DB.actors:
		if not mine(tpl): continue
		var t: Dictionary = DB.actors[tpl]
		ok(DB.manifests["chars"].has(t.get("sprite", "")), "sprite exists for %s" % tpl)
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % t.get("portrait", "")), "portrait exists for " + tpl)
		ok(DB.dialogues.has(t.get("dialogue", "")), "dialogue exists for " + tpl)
		ok((t.get("barks", []) as Array).size() > 0 and String(t.get("desc", "")).length() > 30, "barks and a description for " + tpl)
		for slot in t.get("eq", {}): ok(DB.items.has(t["eq"][slot]), "equipment item exists: " + str(t["eq"][slot]))
		for e in t.get("inv", []): ok(DB.items.has(e[0]), "inventory item exists: " + str(e[0]))
	for id in DB.items:
		if mine(id): ok(ResourceLoader.exists("res://assets/ui/icons/%s.png" % DB.items[id].get("icon", id)), "icon exists for " + str(id))
	for id in ["mq_l_draught", "mq_l_form9", "mq_l_muster", "mq_l_marrow", "mq_l_cradle", "mq_l_voices"]: ok(DB.lore.has(id), "lore entry: " + id)
	var want := {
		"bonefield": ["mq_aust", "mq_brakka", "mq_aust_cart"],
		"kreuzweg": ["mq_ilgner", "mq_pruss", "mq_ricarda", "mq_jonte", "mq_case", "mq_post_tent", "mq_oster", "mq_agathe", "mq_mette_o", "mq_mette_c", "mq_t_agathe"],
		"eisenheim": ["mq_brock", "mq_form_shelf", "mq_mette", "mq_nest"],
		"roadhouse": ["mq_quent", "mq_marga", "mq_cart"],
		"seebad_luna": ["mq_severin", "mq_gesa", "mq_hauke", "mq_sev_fire"]}
	for mid in want:
		var def: Dictionary = DB.map(mid)
		var ids := {}
		for kind in ["actors", "props", "triggers"]:
			for e in def.get(kind, []):
				var id := String(e.get("id", ""))
				if mine(id): ok(not ids.has(id), "%s: unique id %s" % [mid, id])
				ids[id] = true
				if not mine(id): continue
				if kind == "actors": ok(DB.actors.has(e.get("tpl", "")), "%s: template of %s" % [mid, id])
				# t_combat, t_mutations and t_companions look for open ground without triggers on Eisenheim: no trigger of this file
				# may lie over a whole map (people who leave while the player is elsewhere use G.actor_leave instead)
				if kind == "triggers": ok(int(e.get("w", 1)) * int(e.get("h", 1)) <= 220, "%s: trigger %s covers a small piece of the map" % [mid, id])
				if kind == "props":
					ok(DB.manifests["props"].has(e.get("prop", "")), "%s: prop sprite %s" % [mid, str(e.get("prop", ""))])
					if e.has("dialogue"): ok(DB.dialogues.has(e["dialogue"]), "%s: prop dialogue %s" % [mid, str(e["dialogue"])])
					if e.has("container"): ok(e["container"] is Dictionary, "%s: the container of %s is a dictionary (other suites rely on it)" % [mid, id])
					if e.get("container") is Dictionary:
						for it in e["container"].get("items", []): ok(DB.items.has(it[0]), "container item exists: " + str(it[0]))
		for k in want[mid]: ok(ids.has(k), "map_adds on %s: %s" % [mid, k])

# ---------------------------------------------------------------- 2. dialogues and scripts
func _tpl_for(dlg_id: String) -> String:
	for tpl in DB.actors:
		if mine(tpl) and DB.actors[tpl].get("dialogue", "") == dlg_id: return tpl
	return ""

func test_scripts() -> void:
	print("-- dialogues and scripts (throwaway state, no map)")
	G.reset()
	print("   (self-check of the error detector: the next two engine errors about mq_selfcheck are intended)")
	var bad1 = G.eval("mq_selfcheck_no_such_call()", ERR)
	var bad2 = G.eval("mq_selfcheck(", ERR)
	ok(bad1 is String and bad1 == ERR and bad2 is String and bad2 == ERR, "the error detector catches a failing and an unparsable script string")
	G.state["player"] = G.new_player({"name": "Throwaway", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.give("coin", 5000, true)
	var n_dlg := 0
	var n_nodes := 0
	var n_expr := 0
	var n_dumb := 0
	var n_checks := 0
	var n_mut := 0
	var rx := RegEx.new()
	rx.compile("(?:give|take|has_item)\\('([^']+)'")
	var rq := RegEx.new()
	rq.compile("quest(?:_set|_done|_advance)?\\('([^']+)'(?:, (\\d+))?")
	var rm := RegEx.new()
	rm.compile("(?:has_mut|mutate|mut_offer|knows_mut)\\('([^']+)'")
	var rf := RegEx.new()
	rf.compile("rep_add\\('([^']+)'")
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
					if e is Dictionary and e.has("if"):
						ev(e["if"], where); n_expr += 1
						if String(e["if"]).find("mut") >= 0: n_mut += 1
			else: ok(String(t) != "", where + ": has text")
			ok((nd.get("options", []) as Array).size() > 0 or nd.has("goto"), where + ": has options")
			if nd.has("goto"): stack.append(nd["goto"])
			if nd.has("portrait"): ok(ResourceLoader.exists("res://assets/portraits/%s.png" % nd["portrait"]), where + ": node portrait exists")
			var all: Array = nd.get("do", []).duplicate()
			var has_dumb := false
			var dumb_exit := false
			var free_exit := false
			for o in nd.get("options", []):
				ok(o.has("to") and String(o.get("text", "")) != "", where + ": option has text and target")
				stack.append(o.get("to", "end"))
				if o.has("fail"): stack.append(o["fail"])
				if o.has("if"):
					ev(o["if"], where); n_expr += 1
					if String(o["if"]).find("mut") >= 0: n_mut += 1
					for mt in rm.search_all(String(o["if"])): ok(DB.mutations.has(mt.get_string(1)), "%s: mutation exists: %s" % [where, mt.get_string(1)])
				if o.has("skill"): ok(DB.skills.has(o["skill"][0]), where + ": skill exists " + str(o["skill"][0])); n_checks += 1
				if o.has("attr"): ok(Rules.ATTRS.has(o["attr"][0]), where + ": attribute exists " + str(o["attr"][0])); n_checks += 1
				if o.get("dumb", false):
					has_dumb = true; dumb_here = true
					ok(String(o["text"]) == String(o["text"]).to_upper(), where + ": the slow voice speaks in capitals")
				if (o.get("dumb", false) or o.get("any", false)) and not o.has("if") and not o.has("skill") and not o.has("attr") and not o.has("cost"): dumb_exit = true
				if not o.has("if") and not o.has("cost") and (o.has("fail") or (not o.has("skill") and not o.has("attr"))): free_exit = true
				all.append_array(o.get("do", []))
				all.append_array(o.get("fail_do", []))
			if has_dumb: ok(dumb_exit, where + ": a slow character always has a way out of this node")
			if not nd.has("goto"): ok(free_exit, where + ": there is always a way out of this node")
			for e in all:
				for mt in rx.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s: item exists: %s" % [where, mt.get_string(1)])
				for mt in rm.search_all(String(e)): ok(DB.mutations.has(mt.get_string(1)), "%s: mutation exists: %s" % [where, mt.get_string(1)])
				for mt in rq.search_all(String(e)):
					if ok(DB.quests.has(mt.get_string(1)), "%s: quest exists: %s" % [where, mt.get_string(1)]) and mt.get_string(2) != "":
						ok(DB.quests[mt.get_string(1)]["stages"].has(mt.get_string(2)), "%s: quest stage exists: %s %s" % [where, mt.get_string(1), mt.get_string(2)])
				ev(e, where); n_expr += 1
		for nid in nodes: ok(reach.has(nid), "%s: node reachable: %s" % [did, nid])
		n_nodes += nodes.size()
		if dumb_here: n_dumb += 1
	ok(n_dlg >= 16, "mutation quest dialogues found: %d" % n_dlg)
	ok(n_dumb >= 12, "dialogues with a voice for slow characters: %d" % n_dumb)
	ok(n_checks >= 30, "skill and attribute checks in the dialogues: %d" % n_checks)
	ok(n_mut >= 15, "lines and options that react to the player's mutations: %d" % n_mut)
	var fac := {}
	var deeds := 0
	for q in QUESTS:
		for s in DB.quests[q]["stages"]:
			var sd: Dictionary = DB.quests[q]["stages"][s]
			for e in sd.get("do", []):
				for mt in rx.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s.%s: item exists: %s" % [q, s, mt.get_string(1)])
				for mt in rf.search_all(String(e)):
					ok(DB.factions.has(mt.get_string(1)), "%s.%s: faction exists: %s" % [q, s, mt.get_string(1)])
					fac[mt.get_string(1)] = true
				if String(e).begins_with("deed("): deeds += 1
				ev(e, "%s.%s" % [q, s]); n_expr += 1
			for c in sd.get("count", []):
				if c.has("if"): ev(c["if"], "%s.%s count" % [q, s]); n_expr += 1
				if c.has("collect"): ok(DB.items.has(c["collect"]), "%s.%s: counted item exists" % [q, s])
	ok(fac.size() >= 4 and deeds >= 12, "endings move faction standing (%s) and tell the companions (%d deeds)" % [str(fac.keys()), deeds])
	for mid in MAPS:
		var def: Dictionary = DB.map(mid)
		for p in def.get("props", []):
			if not mine(p.get("id", "")): continue
			if p.has("if"): ev(p["if"], mid + " prop.if"); n_expr += 1
			for e in p.get("use", []) if p.get("use") is Array else []: ev(e, mid + " prop.use " + str(p.get("id", ""))); n_expr += 1
		for a in def.get("actors", []):
			if not mine(a.get("id", "")): continue
			if a.has("if"): ev(a["if"], mid + " actor.if"); n_expr += 1
			for e in a.get("on_death", []): ev(e, mid + " actor.on_death"); n_expr += 1
		for tr in def.get("triggers", []):
			if not mine(tr.get("id", "")): continue
			if tr.has("if"): ev(tr["if"], mid + " trigger.if"); n_expr += 1
			for e in tr.get("do", []): ev(e, mid + " trigger.do"); n_expr += 1
	for id in DB.items:
		if not mine(id): continue
		for e in DB.items[id].get("read_do", []): ev(e, "item " + str(id)); n_expr += 1
		for e in DB.items[id].get("use", {}).get("do", []):
			for mt in rm.search_all(String(e)): ok(DB.mutations.has(mt.get_string(1)), "item %s: mutation exists: %s" % [id, mt.get_string(1)])
			ev(e, "item " + str(id)); n_expr += 1
	print("   %d dialogues, %d nodes, %d script strings evaluated" % [n_dlg, n_nodes, n_expr])
	G.ctx = {}

# ---------------------------------------------------------------- 3. the maps in the engine
func test_maps() -> void:
	print("-- maps in the engine")
	var folk := {
		"bonefield": ["mq_aust", "mq_brakka"],
		"kreuzweg": ["mq_ilgner", "mq_pruss", "mq_ricarda", "mq_jonte", "mq_oster", "mq_agathe"],
		"eisenheim": ["mq_brock", "mq_mette"],
		"roadhouse": ["mq_quent", "mq_marga"],
		"seebad_luna": ["mq_severin", "mq_gesa", "mq_hauke"]}
	var things := {
		"bonefield": ["mq_aust_cart"],
		"kreuzweg": ["mq_post_tent", "mq_post_banner", "mq_post_notice", "mq_post_bench", "mq_post_tray", "mq_case", "mq_rack", "mq_coal"],
		"eisenheim": ["mq_form_shelf", "mq_well_bucket", "mq_nest"],
		"roadhouse": ["mq_cart", "mq_bottles", "mq_marga_crate"],
		"seebad_luna": ["mq_sev_fire", "mq_sev_banner", "mq_fish_box", "mq_nets"]}
	for mid in MAPS:
		var t0 := Time.get_ticks_msec()
		await new_game(mid, {}, {}, 0, DAY2, func(): G.set_flag("bf_guest"))
		if not ok(m != null and m.id == mid, mid + " loaded through a GameScreen"): continue
		for id in folk[mid]:
			var act = m.actor_by_id(id)
			if not ok(act != null, "%s: %s stands on the map" % [mid, id]): continue
			ok(not act.hostile_now, "%s: %s is peaceful" % [mid, id])
			ok(m.find_path(m.player.hex, act.hex, m.player, 1).size() > 0, "%s: the player can walk to %s at %s" % [mid, id, str(act.hex)])
		for id in things[mid]:
			if not ok(m.props.has(id), "%s: prop present: %s" % [mid, id]): continue
			var pd: Dictionary = m.props[id]["def"]
			if pd.has("container") or pd.has("text") or pd.has("dialogue"):
				ok(m.find_path(m.player.hex, Vector2i(int(pd["x"]), int(pd["y"])), m.player, 1).size() > 0, "%s: the player can walk to %s" % [mid, id])
		for name in m.def["spawns"]:
			var sp: Array = m.def["spawns"][name]
			ok(not m.is_blocked(Vector2i(int(sp[0]), int(sp[1]))), "%s: spawn is still free: %s" % [mid, str(name)])
		print("   %s: %d ms" % [mid, Time.get_ticks_msec() - t0])
	# nobody of these stories is in Eisenheim on the first morning, and the child's later places stay empty
	await new_game("eisenheim")
	ok(m.actor_by_id("mq_brock") == null and m.actor_by_id("mq_mette") == null, "day 1: Eisenheim is empty of soldiers and of the fourth Weaver child")
	if use_prop("mq_nest"):
		ok(node() == "hint", "day 1: the nest under the Weavers' bunk is only a hint")
		pick("[Leave it.]")
	await go("kreuzweg")
	ok(m.actor_by_id("mq_mette_o") == null and m.actor_by_id("mq_mette_c") == null, "Mette is not at Kreuzweg before somebody brings her")

# ---------------------------------------------------------------- 4. the quests, every ending
func loot_all(prop_id: String) -> bool:
	gs.close_window()
	if not ok(m.props.has(prop_id), "prop on map: " + prop_id): return false
	m._open_container(m.props[prop_id])
	if gs.window_name != "loot": return false
	gs.window._take_all()
	gs.close_window()
	return true

func rewind(q: String, st: int) -> void:
	## test device: the quest stands at an earlier stage again, so that another way through the same talk can be tried
	var e: Dictionary = G.state["quests"][q]
	e["stage"] = st
	e["done"] = false
	e["failed"] = false
	for k in ["deadline", "late"]: e.erase(k)

func skill_up(s: String, to: int) -> void:
	if G.skill(s) < to: G.player["skill_pts"][s] = int(G.player["skill_pts"].get(s, 0)) + (to - G.skill(s))
	ok(G.skill(s) >= to, "%s is at least %d (%d)" % [s, to, G.skill(s)])

func with_mara() -> void: G.add_companion("mara_voss")
func awake(ids: Array) -> void:
	## test device: the player carries these mutations, awake, whatever the slots say
	for id in ids: G.player["muts"][id] = {"lvl": 1, "active": true, "spec": "", "xp": 0}

# ---- Q1 physical: Dead Weight (Bonefield)
const Q1 := "mq_dead_weight"
func q1_meet() -> void:
	if talk("mq_aust"):
		ok(node() == "first", "Aust: first meeting")
		path(["[Go on.]", "[Consider it.]"])
	ok(stage(Q1) == 10 and G.state["lore"].has("mq_l_draught") and node() == "hub", "Aust tells it: Dead Weight 10, a lore entry")

func q1_all() -> void:
	print("-- Q1 Dead Weight: 110 by medicine")
	await new_game("bonefield", {"attrs": {"INT": 6}}, {"medicine": 80}, 0, 10.0, func(): G.set_flag("bf_guest"))
	ok(m.actor_by_id("bf_pen1") != null, "the sow Grit stands in Brakka's pen")
	await q1_meet()
	ok(not has_opt("OLD MAN. YOU BREATHE"), "a quick character does not see the slow line")
	ok(not has_opt("The Ash-Mother is right."), "the heart is not known yet")
	path(["Give me your wrist.", "[Let go of his wrist.]", "The Ash-Mother is right.", "[Think.]", "Drink it, then."])
	ok(node() == "drink" and opt_enabled("Not like that."), "with his heart known, Medicine can carry him through it")
	var r0 := G.rep("children_of_ash")
	var t0 := int(G.state["time"])
	path(["Not like that.", "[Help him into the shafts.]"])
	await frames()
	ended(Q1, 110, "the draught, watched")
	ok(G.rep("children_of_ash") > r0 and int(G.state["time"]) - t0 >= 9 * 60 and gone("mq_aust") and G.flag("mq_aust_changed") == true, "110: the Ashborn hear of it, a night passed, Aust pulled his cart home")

	print("-- Q1: 100, he drinks it unwatched")
	await new_game("bonefield")
	weaken("medicine", 40)
	await q1_meet()
	path(["Give me your wrist."])
	ok(node() == "heart_fail", "a poor medic learns nothing from the wrist")
	path(["[Let go of his wrist.]", "Drink it, then."])
	ok(not has_opt("Not like that."), "no way to help him through it without knowing the heart")
	path(["[Sit with him.]", "[Put his coat over him.]"])
	await frames(4)
	ended(Q1, 100, "the draught kills him")
	ok(not G.alive("mq_aust") and G.karma() == -1, "100: Aust is dead, and it weighs (karma %d)" % G.karma())

	print("-- Q1: 120, the tusker bought, the jar taken and tried")
	await new_game("bonefield", {}, {}, 100, 10.0, func(): G.set_flag("bf_guest"))
	await q1_meet()
	path(["The Ashborn keep tuskers.", "I'll ask."])
	ok(stage(Q1) == 20, "a tusker is the other way: stage 20")
	var c1 := coins()
	if talk("mq_brakka"):
		ok(node() == "ask", "Brakka listens")
		path(["Sixty tokens.", "Mash, not the stick."])
	ok(stage(Q1) == 30 and coins() == c1 - 60 and G.flag("mq_sow_ok") == true, "the sow is paid for: stage 30")
	var k0 := G.karma()
	var rr := G.rep("roots")
	if talk("mq_aust"): path(["Brakka will part with a sow.", "[Take the jar.]"])
	await frames()
	ended(Q1, 120, "Grit pulls the plough")
	ok(G.has_item("mq_ash_draught") and G.karma() == k0 + 3 and G.rep("roots") > rr and gone("mq_aust") and m.actor_by_id("bf_pen1") == null, "120: jar in the pack, the sow gone from the pen, karma and the Roots")
	await offer("mq_ash_draught", "siege_muscles")

	print("-- Q1: Brakka's other prices; 120 with the jar poured out")
	await new_game("bonefield", {"attrs": {"INT": 6}}, {"animals": 60, "persuasion": 60}, 0, 10.0, func(): G.set_flag("bf_guest"))
	G.take("coin", coins())
	await q1_meet()
	path(["The Ashborn keep tuskers.", "I'll ask."])
	if talk("mq_brakka"):
		ok(not opt_enabled("Sixty tokens."), "no coin, no sale")
		path(["Walk her for me first.", "I'll tell him."])
	ok(stage(Q1) == 30, "Animals: the hoof seen to, the sow lent")
	rewind(Q1, 20)
	if talk("mq_brakka"): path(["Nothing in your hand today.", "I'll tell him twice."])
	ok(stage(Q1) == 30 and G.flag("mq_turnip_tithe") == true, "Persuasion: a tithe of turnips")
	rewind(Q1, 20)
	if talk("mq_brakka"): ok(not has_opt("Drum went down"), "no respect without the ring of stones")
	G.set_flag("bf_respect")
	if talk("mq_brakka"): path(["Drum went down", "Mash, not the stick."])
	ok(stage(Q1) == 30, "respect of the Bonefield buys a sow")
	rewind(Q1, 20)
	G.set_flag("bf_respect", false)
	weaken("animals", 40)
	weaken("persuasion", 45)
	if talk("mq_brakka"):
		path(["Walk her for me first."])
		ok(node() == "vet_fail", "a poor hand with animals is shown the gate")
		path(["[Get up.]", "Nothing in your hand today."])
		ok(node() == "tithe_fail", "a poor talker gets nothing on credit")
		path(["[Think again.]", "I have to think about it."])
	ok(stage(Q1) == 20, "still no sow")
	rewind(Q1, 30)
	if talk("mq_brakka"): ok(node() == "wait", "Brakka waits for the old man")
	if talk("mq_aust"): path(["Brakka will part with a sow.", "[Pour it out on the road.]"])
	await frames()
	ended(Q1, 120, "the jar poured out")
	ok(not G.has_item("mq_ash_draught") and G.flag("mq_jar_poured") == true, "120: nobody drinks it")

	print("-- Q1: 130 bought, 130 by a lie, 110 with Mara")
	await new_game("bonefield", {}, {}, 60)
	c1 = coins()
	await q1_meet()
	path(["Sell me the jar.", "[Take the jar.]"])
	await frames()
	ended(Q1, 130, "the jar bought")
	ok(coins() == c1 - 60 and G.has_item("mq_ash_draught") and G.flag("mq_aust_paid") == true and gone("mq_aust"), "130: sixty tokens toward an ox")
	await new_game("bonefield")
	G.take("coin", coins())
	weaken("persuasion", 45)
	await q1_meet()
	ok(not opt_enabled("Sell me the jar."), "the jar cannot be bought with empty pockets")
	path(["Let me smell that."])
	ok(node() == "lie_fail", "a poor liar is not believed")
	path(["[Start again.]"])
	skill_up("persuasion", 50)
	var k1 := G.karma()
	path(["Let me smell that.", "[Keep the jar.]"])
	await frames()
	ended(Q1, 130, "the jar talked out of him")
	ok(G.karma() == k1 - 2 and G.flag("mq_aust_lied") == true and G.has_item("mq_ash_draught"), "130 by a lie costs karma")
	await new_game("bonefield", {}, {}, 0, 10.0, with_mara)
	ok(G.comp_here("mara_voss"), "Mara Voss walks with the player")
	var l0 := G.loyalty("mara_voss")
	await q1_meet()
	path(["Drink it, then.", "Mara. Will you watch his heart?", "[Help him into the shafts.]"])
	await frames()
	ended(Q1, 110, "Mara watches his heart")
	ok(G.loyalty("mara_voss") > l0, "Mara thinks better of the player for it (%d -> %d)" % [l0, G.loyalty("mara_voss")])

	print("-- Q1: a slow character")
	await new_game("bonefield", {"attrs": {"INT": 2}}, {}, 0, 10.0, func(): G.set_flag("bf_guest"))
	if talk("mq_aust"): path(["[Go on.]", "[Consider it.]"])
	ok(has_opt("OLD MAN. YOU BREATHE") and not has_opt("Tell me about the farm.") and not has_opt("Give me your wrist."), "INT 2: Aust hears the plain voice only")
	path(["OLD MAN. YOU BREATHE", "[Go on.]"])
	ok(G.flag("mq_aust_heart") == true, "the slow character notices the breathing")
	path(["The Ashborn keep tuskers.", "I'll ask."])
	if talk("mq_brakka"):
		ok(has_opt("OLD MAN SAD.") and not has_opt("Sixty tokens."), "INT 2: Brakka hears the plain voice only")
		path(["OLD MAN SAD.", "GOOD PIG. COME, PIG."])
	ok(stage(Q1) == 30, "plain words buy a sow")
	if talk("mq_aust"): path(["Brakka will part with a sow.", "[Take the jar.]"])
	await frames()
	ended(Q1, 120, "a slow character brings the sow")

# ---- Q2 sensory: Corrective Measures (Kreuzweg, west gate)
const Q2 := "mq_corrective"
func q2_ricarda() -> void:
	if talk("mq_ricarda"):
		ok(node() == "first", "Ricarda Thoma: first meeting")
		path(["[Go on.]", "[Go on.]"])
	ok(stage(Q2) == 10 and G.flag("mq_know_row") == true and node() == "hub", "Ricarda tells it: Corrective Measures 10, Dusk Row named")

func q2_ilgner() -> void:
	if talk("mq_ilgner"):
		ok(node() == "first", "Dr. Ilgner: first meeting")
		path(["[Go on.]"])
	ok(stage(Q2) >= 10 and node() == "hub", "the surgeon explains his post")

func q2_all() -> void:
	print("-- Q2 Corrective Measures: 100 with my blessing")
	await new_game("kreuzweg")
	await q2_ricarda()
	var rd := G.rep("directorate")
	path(["He will eat this winter.", "[Stay until first light.]"])
	ok(node() == "corrected" and stage(Q2) == 100, "the night passes at the bench")
	path(["[Go.]"])
	await frames()
	ended(Q2, 100, "corrected")
	ok(G.rep("directorate") > rd and G.karma() == -1 and G.hour() == 7 and gone("mq_ricarda") and gone("mq_jonte") and G.flag("mq_jonte_corrected") == true, "100: first light, the Thomas gone home with two ration books")
	if talk("mq_ilgner"): ok(node() == "done", "the surgeon has nothing more to discuss")

	print("-- Q2: 110, walked home for coin; a slow character; one who has the eyes")
	await new_game("kreuzweg", {}, {}, 60)
	await q2_ricarda()
	var rc := G.rep("children_of_ash")
	var c2 := coins()
	path(["Here is your short winter."])
	ok(node() == "home", "sixty tokens are a winter")
	path(["[Watch them go.]"])
	await frames()
	ended(Q2, 110, "walked home")
	ok(coins() == c2 - 60 and G.karma() == 2 and G.rep("children_of_ash") > rc and gone("mq_ricarda") and gone("mq_jonte") and G.flag("mq_jonte_kept") == true, "110: the boy keeps his eyes")
	await new_game("kreuzweg", {"attrs": {"INT": 2}})
	if talk("mq_ricarda"): path(["[Go on.]", "[Go on.]"])
	ok(has_opt("BOY SEES IN DARK.") and not has_opt("What does the surgeon take out"), "INT 2: Ricarda hears the plain voice only")
	path(["BOY SEES IN DARK.", "[Watch them go.]"])
	await frames()
	ended(Q2, 110, "a slow character says the plain thing")
	await new_game("kreuzweg", {}, {}, 0, 10.0, func(): awake(["nightglass_eyes"]))
	ok(G.has_mut("nightglass_eyes") and G.visible_mut(), "the player has Nightglass Eyes")
	weaken("persuasion", 50)
	if talk("mq_jonte"):
		path(["[Crouch, and look at him properly.]"])
		ok(node() == "same", "the boy sees eyes like his own")
		path(["[Stand up.]", "Keep your hat on."])
	await q2_ricarda()
	path(["A ration book is a line on a list"])
	ok(node() == "talk_fail", "a poor talker does not move her")
	path(["[Think again.]", "[Let her see your eyes.]", "[Watch them go.]"])
	await frames()
	ended(Q2, 110, "she sees what he could grow into")
	if talk("mq_ilgner"):
		ok(node() == "done" and has_opt("Could you cut something out of me?"), "the surgeon offers his table to a deviant")
		path(["Could you cut something out of me?", "[Lie down on the table.]"])
		await frames()
		ok(gs.window_name == "mutations", "the mutation window opens as a clinic")
	gs.close_window()

	print("-- Q2: 120, the ledger read aloud")
	await new_game("kreuzweg", {}, {}, 40)
	weaken("lockpicking", 30)
	await q2_ilgner()
	path(["Where do the parts go, afterwards?"])
	ok(node() == "waste", "he calls it clinical waste")
	path(["I see.", "Nothing. Carry on."])
	ok(not G.flag("mq_know_ice"), "nothing is known yet")
	m._open_container(m.props["mq_case"])
	ok(gs.window_name != "loot" and G.flag("mq_case_opened") != true, "the iced case is locked")
	c2 = coins()
	if talk("mq_pruss"): path(["What is in the case behind the tent?", "Forty tokens.", "[Take the key off the nail.]"])
	ok(G.has_item("mq_case_key") and coins() == c2 - 40, "the orderly sells a look at the case")
	ok(await loot_all("mq_case") and G.has_item("mq_eye_ledger") and G.flag("mq_case_opened") == true, "the key opens it: a ledger")
	G.use_item(G.player, inst_of("mq_eye_ledger"))
	await frames()
	ok(gs.window_name == "text" and G.flag("mq_know_ice") == true and stage(Q2) == 20 and G.state["lore"].has("mq_l_form9"), "reading the ledger: thirty-one pairs, stage 20")
	gs.close_window()
	if talk("mq_ricarda"):
		path(["[Go on.]", "[Go on.]"])
		ok(has_opt("[Show her the ledger.]"), "the ledger can be shown to the mother")
	rd = G.rep("directorate")
	rc = G.rep("children_of_ash")
	if talk("mq_ilgner"): path(["[Read the ledger aloud", "[Keep the ledger."])
	await frames()
	ended(Q2, 120, "the post struck")
	ok(G.rep("directorate") < rd and G.rep("children_of_ash") > rc and G.flag("mq_post_gone") == true and G.flag("mq_ledger_kept") == true and G.has_item("mq_eye_ledger"), "120: the Directorate remembers, so do the others")
	ok(gone("mq_ilgner") and gone("mq_pruss") and gone("mq_ricarda") and gone("mq_jonte"), "120: nobody is left at the bench")
	await go("kreuzweg")
	ok(not m.props.has("mq_post_tent") and not m.props.has("mq_case") and m.actor_by_id("mq_ilgner") == null, "on the next visit the post is gone from the gate")

	print("-- Q2: 120 by voice alone; the member's key")
	await new_game("kreuzweg", {"attrs": {"PER": 8}}, {}, 0, 10.0, func(): G.set_flag("member_directorate"))
	weaken("persuasion", 45)
	await q2_ilgner()
	path(["I am a member of the Directorate.", "[Take the key.]"])
	ok(G.has_item("mq_case_key"), "a member of the Directorate is handed the key")
	path(["Where do the parts go, afterwards?", "Your orderly ices that case", "[Go on.]"])
	ok(G.flag("mq_know_ice") == true and stage(Q2) == 20, "Perception: the ice gives it away, stage 20")
	path(["[Raise your voice.]"])
	ok(node() == "expose_fail", "a poor speaker is not heard at the bench")
	path(["[Lower your voice.]"])
	skill_up("persuasion", 50)
	path(["[Raise your voice.]", "[Leave him to his packing.]"])
	await frames()
	ended(Q2, 120, "exposed without the ledger")

	print("-- Q2: 130, Dusk Row sold (with Mara in the party)")
	await new_game("kreuzweg", {}, {}, 0, 10.0, with_mara)
	await q2_ricarda()
	path(["I'll come back."])
	await q2_ilgner()
	var l0 := G.loyalty("mara_voss")
	var c0 := coins()
	rd = G.rep("directorate")
	rc = G.rep("children_of_ash")
	path(["There are eleven of them", "[Tell him where the birch cuts are.]", "[Take the money.]"])
	await frames()
	ended(Q2, 130, "the purge")
	ok(G.flag("mutants_purged") == true and coins() == c0 + 88 and G.karma() <= -8 and G.rep("directorate") > rd and G.rep("children_of_ash") < rc, "130: the epilogue flag mutants_purged, 88 tokens, and everybody knows")
	ok(G.loyalty("mara_voss") < l0, "Mara thinks worse of the player for it (%d -> %d)" % [l0, G.loyalty("mara_voss")])
	if talk("mq_ilgner"): ok(node() == "partner", "the surgeon greets a partner")

	print("-- Q2: 140, the surgeon killed; 105, nothing done in time")
	await new_game("kreuzweg")
	await q2_ilgner()
	path(["Nothing. Carry on."])
	G.kill("mq_ilgner")
	await frames(5)
	ended(Q2, 140, "the surgeon dead")
	ok(G.flag("mq_post_gone") == true and G.flag("mq_thoma_gone") == true, "140: no more corrections at this gate")
	step()
	await frames()
	ok(gone("mq_ricarda") and gone("mq_jonte"), "the Thomas walk home")
	await go("kreuzweg")
	ok(m.props.has("mq_case") and not m.props.has("mq_post_tent"), "the iced case is still there for whoever killed him")
	await new_game("kreuzweg")
	await q2_ricarda()
	path(["I'll come back."])
	G.quests().update()
	ok(G.quest_hours_left(Q2) > 20.0, "the bench has a deadline (%.0f h left)" % G.quest_hours_left(Q2))
	G.add_time(31)
	G.quests().update()
	ended(Q2, 105, "corrected while the player was away")
	step()
	await frames()
	ok(gone("mq_ricarda") and gone("mq_jonte") and m.actor_by_id("mq_ilgner") != null, "105: the bench is empty, the post works on")

	print("-- Q2: 105 again, with the player in another town when the day runs out")
	await new_game("kreuzweg")
	await q2_ricarda()
	path(["I'll come back."])
	await go("eisenheim")
	ok(stored("kreuzweg", "mq_ricarda") and stored("kreuzweg", "mq_jonte"), "Kreuzweg keeps the Thomas in the save while the player is away")
	G.add_time(31)
	G.quests().update()
	ended(Q2, 105, "corrected while the player was in Eisenheim")
	ok(not stored("kreuzweg", "mq_ricarda") and not stored("kreuzweg", "mq_jonte") and stored("kreuzweg", "mq_ilgner"), "the stored map lets mother and son go")
	await go("kreuzweg")
	ok(gone("mq_ricarda") and gone("mq_jonte") and m.actor_by_id("mq_ilgner") != null, "105 from afar: the bench is empty on the way back, the post works on")

# ---- Q3 survival: Fit for Service (Eisenheim, the well)
const Q3 := "mq_fit"
func q3_meet(how: String) -> void:
	if talk("mq_brock"):
		ok(node() == "first", "Brock: first meeting")
		path([how, "[Go on.]", "[Consider it.]"])
	ok(stage(Q3) == 10 and node() == "hub" and G.state["lore"].has("mq_l_muster"), "Brock shows his neck: Fit for Service 10")

func q3_all() -> void:
	print("-- Q3 Fit for Service: 100 sewn, clean and botched")
	await new_game("eisenheim", {}, {"medicine": 60}, 0, DAY2)
	if talk("mq_brock"):
		ok(not has_opt("[Say nothing. Wait.]") and not has_opt("WHY SCARF WET?"), "by day, to a quick character, he says nothing")
		path(["Why the scarf?", "[Move along.]"])
	ok(stage(Q3) == 0, "nothing learnt by asking")
	await q3_meet("You are breathing through your collar.")
	var c0 := coins()
	path(["They are not wounds.", "[Go on.]", "Bite on your belt.", "[Clean the needle.]"])
	await frames()
	ended(Q3, 100, "sewn shut")
	ok(coins() == c0 + 30 and G.flag("mq_brock_sewn") == true and G.flag("mq_brock_botched") != true and gone("mq_brock"), "100: six stitches a side, and his pay")
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {}, 0, DAY2)
	weaken("medicine", 30)
	await q3_meet("Your scarf is dripping")
	path(["Bite on your belt.", "[Wash your hands in the bucket.]"])
	await frames()
	ended(Q3, 100, "sewn badly")
	ok(G.flag("mq_brock_botched") == true, "100: a poor medic makes a mess of it")

	print("-- Q3: 110, the certificate (counter, shelf, canteen)")
	await new_game("eisenheim", {}, {"medicine": 60}, 0, DAY2)
	await q3_meet("You are breathing through your collar.")
	ok(not has_opt("[Write the certificate.]"), "no certificate without paper")
	path(["A surgeon's certificate would do it.", "I'll look on the form shelf."])
	ok(stage(Q3) == 20, "stage 20: fetch the paper")
	G.quests().update()
	ok(G.quest_count(Q3) == 0, "the counter stands at 0 of 1")
	ok(await loot_all("mq_form_shelf") and G.has_item("mq_clinic_pad"), "Dr. Hallas's stamped paper lies on the form shelf")
	G.quests().update()
	ok(stage(Q3) == 30, "the counter moves the quest on: stage 30")
	c0 = coins()
	if talk("mq_brock"): path(["[Write the certificate.]", "[Write it as a doctor would.]", "[Take the canteen.]"])
	await frames()
	ended(Q3, 110, "certified")
	ok(not G.has_item("mq_clinic_pad") and G.has_item("mq_grey_canteen") and coins() == c0 + 20 and gone("mq_brock"), "110: paper for a canteen")
	await offer("mq_grey_canteen", "gill_lungs")

	print("-- Q3: 110 by a clerk's hand, by Mara; the slow character's certificate")
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {"persuasion": 60}, 0, DAY2, with_mara)
	weaken("medicine", 30)
	await q3_meet("Your scarf is dripping")
	path(["A surgeon's certificate would do it.", "I'll look on the form shelf."])
	await loot_all("mq_form_shelf")
	G.quests().update()
	if talk("mq_brock"):
		path(["[Write the certificate.]"])
		ok(not opt_enabled("[Write it as a doctor would.]") and opt_enabled("[Write it as a clerk would"), "no medic, but a fair forger")
		path(["Not yet."])
	var l0 := G.loyalty("mara_voss")
	if talk("mq_brock"): path(["[Write the certificate.]", "Mara. You were a surgeon-captain.", "[Take the canteen.]"])
	await frames()
	ended(Q3, 110, "Mara signs")
	ok(G.loyalty("mara_voss") > l0, "Mara is glad to have signed it (%d -> %d)" % [l0, G.loyalty("mara_voss")])
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {"persuasion": 60}, 0, DAY2)
	await q3_meet("Your scarf is dripping")
	path(["A surgeon's certificate would do it.", "I'll look on the form shelf."])
	await loot_all("mq_form_shelf")
	G.quests().update()
	if talk("mq_brock"): path(["[Write the certificate.]", "[Write it as a clerk would", "[Take the canteen.]"])
	await frames()
	ended(Q3, 110, "forged")

	print("-- Q3: 120, Form 9, both ways")
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {}, 0, DAY2)
	ok(m.actor_by_id("fa_dir_raabe") != null, "Sergeant Raabe has his table in Eisenheim")
	await q3_meet("Your scarf is dripping")
	c0 = coins()
	var rd := G.rep("directorate")
	path(["Sergeant Raabe ought to know", "[Walk to the sergeant's table yourself.]"])
	ok(node() == "raabe", "the sergeant fills in a form")
	path(["[Take the scrip.]"])
	await frames()
	ended(Q3, 120, "reported by the player")
	ok(coins() == c0 + 40 and G.karma() == -4 and G.rep("directorate") > rd and G.flag("mq_brock_sold") == true and gone("mq_brock"), "120: forty tokens of scrip, and it weighs (karma %d)" % G.karma())
	await go("eisenheim")
	ok(m.actor_by_id("mq_brock") == null and not m.props.has("mq_well_bucket"), "the well has no picket and no water butt afterwards")
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {}, 0, DAY2)
	await q3_meet("Your scarf is dripping")
	path(["Sergeant Raabe ought to know", "No. Forget it."])
	ok(node() == "hub" and stage(Q3) == 10, "the thought can be taken back")
	path(["Sergeant Raabe ought to know", "Report yourself, then.", "[Stand there.]"])
	await frames()
	ended(Q3, 120, "he reports himself")
	ok(G.karma() == -2 and G.flag("mq_brock_sold") != true, "120: lighter on the conscience, no scrip")

	print("-- Q3: 130, he walks away (talked into it; by one who has the gills; by a slow character; at night)")
	await new_game("eisenheim", {"attrs": {"PER": 7}}, {}, 0, DAY2)
	weaken("persuasion", 50)
	await q3_meet("Your scarf is dripping")
	path(["Take the scarf off for good, Brock."])
	ok(node() == "away_fail", "a poor talker cannot move nine years of service")
	path(["[Leave it.]"])
	skill_up("persuasion", 55)
	var rc := G.rep("children_of_ash")
	path(["Take the scarf off for good, Brock."])
	ok(node() == "away" and has_opt("Fifty paces from here."), "Brother Kilian is fifty paces off")
	path(["Fifty paces from here.", "[Watch him go.]"])
	await frames()
	ended(Q3, 130, "deserted to the Children of Ash")
	ok(G.rep("children_of_ash") > rc and G.flag("mq_brock_ash") == true and G.has_item("mq_grey_canteen") and G.karma() == 2 and gone("mq_brock"), "130: a brother more, a rifle against the well")
	await new_game("eisenheim", {}, {}, 0, DAY2, func(): awake(["gill_lungs"]))
	if talk("mq_brock"):
		ok(node() == "first_kin", "one with gills is recognised at once")
		path(["[Go on.]", "[Consider it.]", "[Pull your own collar down.]", "Anywhere there is a river", "[Watch him go.]"])
	await frames()
	ended(Q3, 130, "shown that it can be lived with")
	await new_game("eisenheim", {"attrs": {"INT": 2}}, {}, 0, DAY2)
	if talk("mq_brock"):
		ok(has_opt("WHY SCARF WET?") and not has_opt("Your scarf is dripping"), "INT 2: the plain question")
		path(["WHY SCARF WET?", "[LOOK.]", "[Consider it.]"])
		ok(has_opt("WHY NOT GO WHERE WATER IS?") and not has_opt("Tell me about the nine years."), "INT 2: Brock hears the plain voice only")
		path(["WHY NOT GO WHERE WATER IS?", "North, to the coast.", "[Watch him go.]"])
	await frames()
	ended(Q3, 130, "a slow character sends him to the sea")
	ok(G.flag("mq_brock_coast") == true, "130: he goes to the coast")
	await new_game("eisenheim", {}, {}, 0, 46.0)
	ok(G.night(), "it is night at the well")
	if talk("mq_brock"):
		ok(has_opt("[Say nothing. Wait.]") and not has_opt("Why the scarf?"), "at night the scarf is off")
		path(["[Say nothing. Wait.]", "[Consider it.]", "Hold your post."])
	ok(stage(Q3) == 10, "found out at night")

	print("-- Q3: 140, the muster comes first")
	G.quests().update()
	ok(G.quest_hours_left(Q3) > 60.0, "the muster is three days off (%.0f h left)" % G.quest_hours_left(Q3))
	G.add_time(73)
	G.quests().update()
	ended(Q3, 140, "too late")
	ok(G.quest_failed(Q3) and G.flag("mq_brock_form9") == true, "140: the quest fails, the form is filled in")
	step()
	await frames()
	ok(gone("mq_brock"), "140: Brock is gone from the well")

	print("-- Q3: 140 again, with the player in Kreuzweg on the day of the muster")
	await new_game("eisenheim", {}, {}, 0, 46.0)
	if talk("mq_brock"): path(["[Say nothing. Wait.]", "[Consider it.]", "Hold your post."])
	ok(stage(Q3) == 10, "found out at night")
	await go("kreuzweg")
	ok(stored("eisenheim", "mq_brock"), "Eisenheim keeps the lance corporal in the save while the player is away")
	G.add_time(73)
	G.quests().update()
	ended(Q3, 140, "too late, and far away")
	await go("eisenheim")
	ok(gone("mq_brock") and not m.props.has("mq_well_bucket"), "140 from afar: no sentry at the well, and nobody fills the butt")

# ---- Q4 regeneration: Saint's Marrow (the Last Litre)
const Q4 := "mq_saints_marrow"
func q4_meet() -> void:
	if talk("mq_quent"):
		ok(node() == "first", "Brother Balthasar: first meeting")
		path(["[Go on.]"])
	ok(stage(Q4) == 10 and node() == "hub" and G.state["lore"].has("mq_l_marrow"), "the preacher cuts his hand: Saint's Marrow 10")

func q4_all() -> void:
	print("-- Q4 Saint's Marrow: 100, the barrel poured out; the carter sent to a doctor")
	await new_game("roadhouse", {"attrs": {"INT": 6}}, {"science": 60, "persuasion": 60}, 20)
	var fw: Array = m.def["spawns"]["from_world"]
	var q = m.actor_by_id("mq_quent")
	ok(q != null and absi(q.hex.x - int(fw[0])) + absi(q.hex.y - int(fw[1])) <= 8, "the cart stands on the road beside the place where travellers arrive")
	await q4_meet()
	var c4 := coins()
	path(["One bottle.", "[Pocket it.]"])
	ok(G.has_item("mq_marrow_bottle") and coins() == c4 - 12, "a bottle costs twelve tokens")
	var rad0 := float(G.player.get("rad", 0))
	G.use_item(G.player, inst_of("mq_marrow_bottle"))
	ok(float(G.player.get("rad", 0)) > rad0, "the bottle ticks: drinking it is no cure")
	gs.close_window()
	if talk("mq_quent"):
		path(["[Hold a bottle up to the light", "[Put the bottle down.]"])
		ok(G.flag("mq_marrow_known") == true, "Science: ditch water, soot, and a trace of something worse")
		path(["Do it again, Brother.", "[Wait.]"])
	ok(stage(Q4) == 20 and node() == "after" and G.flag("mq_quent_knows") == true, "he cuts himself without the bottle: stage 20")
	path(["Sit with it a while."])
	if talk("mq_marga"):
		ok(node() == "first", "Marga Kiesel: first meeting")
		path(["[Go on.]", "Let me see the leg.", "[Go on.]", "He cut himself without the bottle"])
		ok(node() == "yes" and not has_opt("You have your thirty-six tokens back."), "she will have it cut, but has no money left")
		path(["I can't do it myself."])
	if talk("mq_quent"): path(["Pull the bung.", "[Take the horn.]"])
	await frames()
	ended(Q4, 100, "he stops selling")
	ok(G.has_item("mq_barrel_dregs") and G.karma() == 2 and gone("mq_quent") and G.flag("mq_marga_refund") == true, "100: the horn of the first barrel, and her money back")
	var k0 := G.karma()
	if talk("mq_marga"):
		ok(node() == "yes", "Marga is ready")
		path(["You have your thirty-six tokens back.", "[Watch it go.]"])
	await frames()
	ok(G.flag("mq_marga_sent") == true and G.karma() == k0 + 2 and gone("mq_marga"), "the carter rides to Dr. Falk with her own money")
	await offer("mq_barrel_dregs", "rapid_knit")
	await go("roadhouse")
	ok(not m.props.has("mq_cart") and m.actor_by_id("mq_quent") == null and m.actor_by_id("mq_marga") == null, "on the next visit the cart is gone from the road")

	print("-- Q4: 110, a third of the takings; the leg treated on the spot")
	await new_game("roadhouse", {"attrs": {"INT": 6}}, {"persuasion": 60, "medicine": 60}, 0, 10.0, func(): G.give("geiger_counter", 1, true))
	await q4_meet()
	path(["[Hold your counter against the barrel.]", "[Put the counter away.]"])
	ok(G.flag("mq_marrow_known") == true, "a counter tells the same story as Science")
	var c0 := coins()
	path(["Do it again, Brother.", "[Wait.]", "Keep the awning up.", "[Take the money.]"])
	await frames()
	ended(Q4, 110, "partners")
	ok(coins() == c0 + 45 and G.karma() == -3 and not gone("mq_quent") and G.flag("mq_quent_partner") == true, "110: forty-five tokens, and he sells on")
	if talk("mq_quent"): ok(node() == "partner_again", "the preacher greets a partner")
	if talk("mq_marga"):
		path(["[Go on.]", "That is not grace going in.", "[Open it, wash it out, pack it clean.]", "[Wash your hands.]"])
	ok(G.flag("mq_marga_treated") == true and G.flag("mq_marga_done") == true and not gone("mq_marga"), "Persuasion and Medicine: the leg is saved on the hard shoulder")
	if talk("mq_marga"): ok(node() == "mended", "Marga is mending")

	print("-- Q4: 120 run off; 125 killed; 130 sent to the Cinder by one who closes too")
	await new_game("roadhouse")
	weaken("intimidation", 45)
	weaken("persuasion", 40)
	weaken("science", 40)
	await q4_meet()
	path(["[Hold a bottle up to the light"])
	ok(node() == "known_fail", "without Science it is a black bottle")
	path(["[Put the bottle down.]", "Do it again, Brother."])
	ok(node() == "dare_fail", "a poor talker cannot dare him")
	path(["[Let it go.]", "Pack the cart."])
	ok(node() == "run_fail", "a weak threat turns the carters round")
	path(["[Step back.]"])
	skill_up("intimidation", 50)
	path(["Pack the cart.", "[Say nothing.]"])
	await frames()
	ended(Q4, 120, "run off the road")
	ok(gone("mq_quent") and G.flag("mq_quent_run") == true, "120: he packs in four minutes")
	if talk("mq_marga"):
		path(["[Go on.]"])
		weaken("persuasion", 45)
		path(["That is not grace going in."])
		ok(node() == "no", "Marga does not believe a stranger with no bottle")
	await new_game("roadhouse")
	await q4_meet()
	path(["[Kick the cart over.]"])
	await frames(3)
	var qa = m.actor_by_id("mq_quent")
	ok(qa != null and qa.hostile_now, "the preacher fights for his cart")
	G.kill("mq_quent")
	await frames(5)
	ended(Q4, 125, "killed")
	ok(G.flag("mq_quent_dead") == true and G.karma() <= -3, "125: it weighs")
	await new_game("roadhouse", {}, {}, 0, 10.0, func(): awake(["rapid_knit"]))
	await q4_meet()
	var rc := G.rep("children_of_ash")
	path(["[Take his knife, and cut your own palm.", "[Wait.]", "A man whose flesh closes is a sermon.", "[Watch him go east.]"])
	await frames()
	ended(Q4, 130, "to the Cinder with empty hands")
	ok(G.rep("children_of_ash") > rc and gone("mq_quent") and G.flag("mq_quent_ash") == true and G.flag("mq_marga_refund") == true, "130: the Children gain a preacher who needs no bottle")

	print("-- Q4: a slow character; Mara and the leg")
	await new_game("roadhouse", {"attrs": {"INT": 2}}, {}, 30, 10.0, with_mara)
	if talk("mq_quent"): path(["[Go on.]"])
	ok(has_opt("CUT HAND AGAIN.") and not has_opt("Do it again, Brother.") and not has_opt("Pack the cart."), "INT 2: the preacher hears the plain voice only")
	path(["CUT HAND AGAIN.", "[Wait.]"])
	ok(stage(Q4) == 20, "a slow character counts to seven")
	path(["Pull the bung.", "[Leave him the horn.]"])
	await frames()
	ended(Q4, 100, "a slow character stops him")
	ok(not G.has_item("mq_barrel_dregs"), "100: the horn stays with him")
	if talk("mq_marga"):
		path(["[Go on.]"])
		ok(has_opt("LEG SMELLS BAD.") and not has_opt("That is not grace going in."), "INT 2: Marga hears the plain voice only")
		path(["LEG SMELLS BAD."])
		ok(node() == "yes" and has_opt("Mara. Her leg.") and has_opt("Dr. Falk, at Kreuzweg"), "she will have it seen to")
		path(["Mara. Her leg.", "[Help Mara wash.]"])
	ok(G.flag("mq_marga_treated") == true, "Mara saves the leg")

# ---- Q5 bioelectric: Night Light (Eisenheim, then Kreuzweg)
const Q5 := "mq_night_light"
func q5_meet() -> void:
	if talk("mq_mette"):
		ok(node() == "first", "Mette: first meeting")
		path(["[Crouch down.]"])
	ok(stage(Q5) == 10 and node() == "hub" and G.state["lore"].has("mq_l_cradle"), "a child under the Weavers' table: Night Light 10")

func q5_take(how: Array) -> void:
	path(how)
	ok(node() == "come_yes", "Mette will come")
	path(["[Go, with Mette holding your coat.]"])
	await frames()
	ok(stage(Q5) == 20 and G.flag("mq_mette_along") == true and gone("mq_mette"), "Mette walks behind the player: stage 20")

func q5_all() -> void:
	print("-- Q5 Night Light: 100, she stays, fed")
	await new_game("eisenheim", {}, {}, 0, DAY2, func(): G.take("bread", G.count_item(G.player, "bread")); G.take("canned_food", G.count_item(G.player, "canned_food")); G.take("cloth", G.count_item(G.player, "cloth")); G.give("bread", 2, true); G.give("canned_food", 1, true); G.give("cloth", 1, true))
	var me = m.actor_by_id("mq_mette")
	ok(me != null and me.c.has("light") and float(me.c.get("scale", 1.0)) < 0.8, "Mette is small, and she shines")
	await q5_meet()
	ok(not has_opt("Stay here, then") and not has_opt("Come with me."), "she neither stays provided for nor trusts a stranger yet")
	path(["Who are you?", "[Go on.]", "Where did your family go?", "[Go on.]", "[Wrap her hands and wrists in cloth", "[Go on.]"])
	ok(G.flag("mq_mette_wrapped") == true and not G.has_item("cloth"), "cloth under the mittens")
	path(["[Give her the black bread.]", "[Go on.]", "[Give her the black bread.]", "[Go on.]"])
	G.quests().update()
	ok(G.quest_count(Q5) == 2 and not has_opt("Stay here, then"), "the counter stands at 2 of 3")
	path(["[Give her a tin.]", "[Go on.]"])
	ok(int(G.num("mq_mette_fed")) == 3 and not G.has_item("bread") and not G.has_item("canned_food"), "three meals handed over")
	path(["Stay here, then", "[Close the door quietly.]"])
	await frames()
	ended(Q5, 100, "she waits where she was told to")
	ok(G.karma() == 1 and not gone("mq_mette") and G.flag("mq_mette_stays") == true, "100: fed, wrapped and dark")
	if talk("mq_mette"): ok(node() == "stayed", "Mette is being dark")

	print("-- Q5: 110, the chandler of Kreuzweg")
	await new_game("eisenheim", {}, {"medicine": 60, "persuasion": 60}, 0, DAY2)
	await q5_meet()
	path(["Why do you shine?", "[Look closer."])
	ok(node() == "known" and G.flag("mq_mette_known") == true, "Medicine: it is current, and it does her no harm")
	path(["[Sit back.]"])
	await q5_take(["They are not coming back before the light, Mette."])
	if use_prop("mq_nest"):
		ok(node() == "home", "back in her own house she asks if they are waiting here")
		path(["No. Only looking."])
	await go("kreuzweg")
	step()
	ok(m.actor_by_id("mq_mette_o") == null, "nobody has taken her in yet")
	if talk("mq_oster"):
		ok(node() == "first", "Alma Oster: first meeting")
		path(["[Go on.]", "A big house, for one.", "[Go on.]", "This is Mette."])
		ok(node() == "ask" and has_opt("A chandler's house is the one house"), "what was learnt about the child can be passed on")
		path(["A chandler's house is the one house"])
		ok(node() == "take", "the chandler takes her")
		path(["I'll leave word at the Weaver house.", "[Go.]"])
	await frames()
	ended(Q5, 110, "fostered")
	ok(G.karma() == 3 and G.flag("mq_mette_oster") == true and G.flag("mq_mette_papers") == true and G.flag("mq_mette_along") != true and G.rep("free_cities") > 0, "110: a niece from the Lowlands")
	await go("kreuzweg")
	ok(m.actor_by_id("mq_mette_o") != null and m.actor_by_id("mq_mette_c") == null, "on the next visit Mette sits by the candle rack")
	if talk("mq_mette_o"): ok(node() == "at_oster", "Mette lights candles")
	if talk("mq_oster"): ok(node() == "after", "the chandler has a niece")
	ok(m.actor_by_id("mq_agathe") != null, "the fire-keeper is at the Cinder while the Children hold their camp")
	await go("eisenheim")
	ok(stored("kreuzweg", "mq_agathe"), "Kreuzweg keeps the fire-keeper in the save while the player is away")
	G.set_flag("kw_vesna_gone")
	await go("kreuzweg")
	await frames()
	ok(gone("mq_agathe") and m.actor_by_id("mq_mette_o") != null, "the Children left while the player was away: the keeper is gone at the gate already, the chandler's niece stays")

	print("-- Q5: 120, the Cinder (with terms, and without)")
	await new_game("eisenheim", {}, {"persuasion": 60}, 0, DAY2, func(): G.give("photo_family", 1, true))
	await q5_meet()
	path(["[Show her the harvest photograph.]", "[Put the photograph away.]"])
	await q5_take(["Come with me."])
	await go("kreuzweg")
	step()
	var rc := G.rep("children_of_ash")
	if talk("mq_agathe"):
		ok(node() == "first", "Sister Agathe: first meeting")
		path(["[Go on.]", "What is the second ring of stones for?", "[Go on.]", "This is Mette.", "A child. She sleeps in a bed"])
		ok(node() == "given" and G.flag("mq_mette_school") == true, "the fire-keeper agrees to terms")
		path(["Everybody will know where to look."])
	await frames()
	ended(Q5, 120, "the light that needs no feeding")
	ok(G.rep("children_of_ash") > rc and G.flag("mq_mette_cinder") == true and G.flag("mq_mette_along") != true, "120: the Children of Ash have their light")
	await go("kreuzweg")
	ok(m.actor_by_id("mq_mette_c") != null, "on the next visit Mette is at the Cinder")
	if talk("mq_mette_c"): ok(node() == "at_cinder", "Mette learns her letters")
	if talk("mq_agathe"): ok(node() == "after", "the fire-keeper keeps two lights")
	G.set_flag("kw_vesna_gone")
	step()
	await frames()
	ok(gone("mq_agathe") and gone("mq_mette_c"), "when the Children leave Kreuzweg, the keeper and the child go with the fire")
	await new_game("eisenheim", {}, {}, 0, DAY2, func(): G.give("soup", 1, true))
	weaken("persuasion", 35)
	await q5_meet()
	path(["They are not coming back before the light, Mette."])
	ok(node() == "come_fail", "a poor talker is only the one who looks the wrong way in the picture")
	path(["[Leave it for now.]", "[Give her the soup.]", "[Go on.]"])
	await q5_take(["Come with me."])
	await go("kreuzweg")
	if talk("mq_agathe"):
		path(["[Go on.]", "This is Mette.", "A child. She sleeps in a bed"])
		ok(node() == "terms_fail", "a poor talker gets no terms")
		path(["Then take her, and love her.", "Everybody will know where to look."])
	await frames()
	ended(Q5, 120, "given without terms")
	ok(G.flag("mq_mette_school") != true, "120: she stands in the ring from dusk")

	print("-- Q5: 130, the Correction Post writes her a number")
	await new_game("eisenheim", {"attrs": {"STR": 7}}, {}, 0, DAY2, func(): G.give("bread", 1, true); with_mara())
	await q5_meet()
	path(["[Give her the black bread.]", "[Go on.]"])
	await q5_take(["Come with me."])
	await go("kreuzweg")
	if talk("mq_ilgner"):
		path(["[Go on.]", "I have an unregistered child here."])
		ok(node() == "mette", "the surgeon puts down his Form 9")
		path(["[Pick her up and walk.]"])
		ok(node() == "mette_back", "a strong arm carries her out again")
		path(["[Go. Quickly.]"])
	ok(stage(Q5) == 20 and G.flag("mq_mette_along") == true and G.flag("mq_ilgner_saw") == true, "the child is still with the player")
	G.player["attrs"]["STR"] = 3
	weaken("intimidation", 40)
	var c0 := coins()
	var l0 := G.loyalty("mara_voss")
	if talk("mq_ilgner"):
		path(["I have an unregistered child here.", "No. Mitten on, Mette."])
		ok(node() == "mette_stuck" and has_opt("[Draw.]"), "a second time the orderly is in the way")
		path(["[Take the sixty.]", "[Count the money.]"])
	await frames()
	ended(Q5, 130, "handed to the Directorate")
	ok(coins() == c0 + 60 and G.karma() <= -7 and G.flag("mq_mette_sold") == true and G.flag("mq_mette_along") != true, "130: sixty tokens (karma %d)" % G.karma())
	ok(G.loyalty("mara_voss") < l0, "Mara thinks worse of the player for it (%d -> %d)" % [l0, G.loyalty("mara_voss")])

	print("-- Q5: 100, taken home again; a slow character; one who has the spark")
	await new_game("eisenheim", {"attrs": {"INT": 2}}, {}, 0, DAY2)
	if talk("mq_mette"): path(["[Crouch down.]"])
	ok(has_opt("I LOOK AFTER YOU.") and not has_opt("They are not coming back"), "INT 2: Mette hears the plain voice only")
	await q5_take(["I LOOK AFTER YOU."])
	if use_prop("mq_nest"): path(["Yes. Here.", "[Close the door quietly.]"])
	await frames()
	ended(Q5, 100, "brought home again")
	ok(G.flag("mq_mette_along") != true and G.flag("mq_mette_left") != true, "100: she waits in her own house")
	await go("eisenheim")
	ok(m.actor_by_id("mq_mette") != null, "on the next visit Mette is under the table again")
	if talk("mq_mette"): ok(node() == "stayed", "Mette is being dark")
	await new_game("eisenheim", {"attrs": {"INT": 2}}, {}, 0, DAY2, func(): awake(["living_battery"]))
	if talk("mq_mette"):
		path(["[Crouch down.]", "[Take off your glove.", "[Go on.]"])
		ok(G.flag("mq_mette_trust") == true, "one spark knows another")
	await q5_take(["Come with me."])
	await go("kreuzweg")
	if talk("mq_oster"):
		path(["[Go on.]", "This is Mette."])
		ok(has_opt("SHE IS YOURS NOW.") and not has_opt("Your niece from the Lowlands."), "INT 2: the chandler hears the plain voice only")
		path(["SHE IS YOURS NOW.", "I'll leave word at the Weaver house.", "[Go.]"])
	await frames()
	ended(Q5, 110, "a slow character finds her a house")
	await new_game("eisenheim", {"attrs": {"INT": 2}}, {}, 0, DAY2)
	if talk("mq_mette"): path(["[Crouch down.]"])
	await q5_take(["I LOOK AFTER YOU."])
	await go("kreuzweg")
	if talk("mq_ilgner"):
		path(["[Go on.]"])
		ok(not has_opt("I have an unregistered child here."), "a slow character does not think of selling her")
	if talk("mq_agathe"):
		path(["[Go on.]", "This is Mette.", "SHE IS LITTLE GIRL.", "Everybody will know where to look."])
	await frames()
	ended(Q5, 120, "a slow character sets the terms")
	ok(G.flag("mq_mette_school") == true, "120: bed, soup, play")

# ---- Q6 mental: The Listening (Lunapark Seebad)
const Q6 := "mq_listening"
func q6_hauke() -> void:
	if talk("mq_hauke"):
		ok(node() == "first", "Hauke Bruns: first meeting")
		path(["[Go on.]"])
	ok(stage(Q6) == 10 and G.flag("mq_hauke_voice") == true and node() == "hub", "a dead wife spoke through a wall: The Listening 10")

func q6_severin() -> void:
	if talk("mq_severin"):
		ok(node() == "first", "Brother Severin: first meeting")
		path(["[Sit down.]"])
	ok(stage(Q6) >= 10 and node() == "hub", "the brother makes room at his fire")

func q6_gesa() -> void:
	if talk("mq_gesa"):
		ok(node() == "first", "Gesa: first meeting")
		path(["[Go on.]"])
	ok(stage(Q6) >= 10 and node() == "hub", "Gesa says what she hears")

func q6_all() -> void:
	print("-- Q6 The Listening: 120, the Quiet Ash (found out by asking everybody)")
	await new_game("seebad_luna", {"attrs": {"PER": 5}}, {"persuasion": 60})
	await q6_hauke()
	path(["Tell me exactly what she said.", "[Go on.]", "I'll find out."])
	ok(G.flag("mq_hauke_name") == true, "she never called him Hauke")
	await q6_severin()
	ok(not has_opt("Maren Bruns never once called"), "half a clue is no clue")
	path(["What do you want with the girl?", "[Go on.]", "What's in the cup?", "[Go on.]", "A minute ago you had a deeper voice."])
	ok(node() == "caught_fail", "ordinary ears hear nothing wrong")
	path(["[Let it go.]", "Keep your fire."])
	await q6_gesa()
	path(["What do you hear?", "[Go on.]", "Your father heard your mother speak.", "[Go on.]", "Mind the tide."])
	ok(G.flag("mq_gesa_doubt") == true, "she has listened four years and never heard her mother")
	G.quests().update()
	ok(G.quest_count(Q6, "") >= 0 and G.quest_hours_left(Q6) > 30.0, "the tide sets a deadline (%.0f h left)" % G.quest_hours_left(Q6))
	if talk("mq_severin"):
		path(["Maren Bruns never once called", "[Say nothing for a while.]"])
	ok(stage(Q6) == 20 and G.flag("mq_voice_known") == true and G.state["lore"].has("mq_l_voices"), "the brother unwinds his scarf: stage 20")
	path(["Why her mother's voice?", "[Go on.]"])
	var rc := G.rep("children_of_ash")
	var c6 := coins()
	path(["You will tell them yourself", "[Watch them pack.]"])
	await frames()
	ended(Q6, 120, "to Sister Wenna, with her father")
	ok(G.karma() == 3 and G.rep("children_of_ash") > rc and coins() == c6 + 25 and G.flag("mq_gesa_quiet") == true and G.flag("lohe_exposed") != true, "120: the Quiet Ash gain a hearer who was asked")
	ok(gone("mq_severin") and gone("mq_gesa") and gone("mq_hauke"), "120: the fish box and the net shed are empty")
	await go("seebad_luna")
	ok(m.actor_by_id("mq_severin") == null and m.actor_by_id("mq_hauke") == null and not m.props.has("mq_sev_banner") and not m.props.has("mq_sev_fire") and m.props.has("mq_sev_ashes"), "on the next visit only the cold fire is left")

	print("-- Q6: 130, the Shepherd's secret")
	await new_game("seebad_luna", {"attrs": {"PER": 7}}, {"persuasion": 40})
	await q6_severin()
	path(["A minute ago you had a deeper voice.", "[Say nothing for a while.]"])
	ok(stage(Q6) == 20, "sharp ears catch the voice changing")
	ok(not has_opt("Nine years of answers."), "nothing is known of any screen")
	weaken("persuasion", 40)
	path(["Where does a man learn to do that?"])
	ok(node() == "screen_fail", "a poor talker is told: on the road")
	path(["[Leave it.]"])
	skill_up("persuasion", 45)
	path(["Where does a man learn to do that?", "[Go on.]"])
	ok(G.flag("mq_lohe_known") == true, "nine years behind the reliquary screen")
	path(["Nine years of answers."])
	ok(node() == "confess_fail", "he is not brave")
	path(["[Leave it.]"])
	skill_up("persuasion", 60)
	rc = G.rep("children_of_ash")
	path(["Nine years of answers.", "[Watch him go up the Cinder Road.]"])
	await frames()
	ended(Q6, 130, "the confession")
	ok(G.flag("lohe_exposed") == true and G.rep("children_of_ash") < rc and G.karma() == 2 and gone("mq_severin") and not gone("mq_gesa") and not gone("mq_hauke"), "130: the epilogue flag lohe_exposed; father and daughter stay")
	if talk("mq_gesa"): ok(node() == "stayed", "Gesa sits by the cold fire")
	if talk("mq_hauke"): ok(node() == "after", "Hauke sits with her at low water")

	print("-- Q6: 110, the father told")
	await new_game("seebad_luna", {"attrs": {"PER": 7}})
	await q6_hauke()
	ok(not has_opt("It was the pilgrim, Hauke."), "nothing to tell him yet")
	path(["I'll find out."])
	await q6_severin()
	path(["A minute ago you had a deeper voice.", "[Say nothing for a while.]", "Keep your fire."])
	if talk("mq_hauke"):
		path(["It was the pilgrim, Hauke.", "Wait. Sit down.", "[Go.]"])
	ok(stage(Q6) == 20 and G.flag("mq_hauke_told") == true, "Hauke can be made to wait")
	rc = G.rep("children_of_ash")
	c6 = coins()
	var f6 := G.count_item(G.player, "canned_fish")
	if talk("mq_hauke"): path(["It was the pilgrim, Hauke.", "Run him off.", "[Take it.]"])
	await frames()
	ended(Q6, 110, "the pilgrim run off")
	ok(G.rep("children_of_ash") < rc and G.karma() == 1 and coins() == c6 + 25 and G.count_item(G.player, "canned_fish") == f6 + 3 and gone("mq_severin") and not gone("mq_gesa"), "110: she stays, with nobody who hears it")
	if talk("mq_gesa"): ok(node() == "stayed", "Gesa by the cold fire")

	print("-- Q6: 100, she goes knowing; the cup")
	await new_game("seebad_luna", {"attrs": {"PER": 7}})
	await q6_gesa()
	ok(not has_opt("It was Brother Severin your father heard"), "nothing to tell her yet")
	path(["Mind the tide."])
	await q6_severin()
	path(["A minute ago you had a deeper voice.", "[Say nothing for a while.]", "Keep your fire."])
	rc = G.rep("children_of_ash")
	if talk("mq_gesa"):
		path(["It was Brother Severin your father heard", "[Go on.]"])
		ok(not has_opt("If it stops the noise"), "told, she is not sent off blind")
		path(["You know what he did now.", "[Watch them go east.]"])
	await frames()
	ended(Q6, 100, "she goes with open eyes")
	ok(G.has_item("mq_listening_cup") and G.rep("children_of_ash") > rc and G.karma() == 1 and G.flag("mq_gesa_blind") != true and gone("mq_gesa") and gone("mq_severin"), "100: the Cup of Listening for the one who told her")
	if talk("mq_hauke"): ok(node() == "gone_told", "Hauke carried her bundle")
	await offer("mq_listening_cup", "choir_link")

	print("-- Q6: 100 blind; 105 too late; 140 the brother killed")
	await new_game("seebad_luna")
	await q6_gesa()
	path(["If it stops the noise, go with him."])
	ok(node() == "goes_blind", "she picks up her bundle")
	path(["[Watch them go east.]"])
	await frames()
	ended(Q6, 100, "she goes deceived")
	ok(G.flag("mq_gesa_blind") == true and G.has_item("mq_listening_cup"), "100: a cup for a friend of the road")
	if talk("mq_hauke"):
		ok(node() == "gone" and not has_opt("It was the pilgrim's voice"), "Hauke listens at the shed wall")
	await new_game("seebad_luna", {"attrs": {"PER": 7}})
	await q6_severin()
	path(["A minute ago you had a deeper voice.", "[Say nothing for a while.]", "Keep your fire."])
	G.quests().update()
	G.add_time(31)
	G.quests().update()
	ended(Q6, 105, "the tide went out")
	step()
	await frames()
	ok(gone("mq_gesa") and gone("mq_severin") and not gone("mq_hauke"), "105: the fire is cold")
	var k0 := G.karma()
	if talk("mq_hauke"):
		ok(node() == "gone", "Hauke mends the same mesh")
		path(["It was the pilgrim's voice, Hauke.", "[Go.]"])
	ok(G.karma() == k0 - 1, "telling him afterwards helps nobody")

	print("-- Q6: 105 again, with the player inland when the tide goes out")
	await new_game("seebad_luna", {"attrs": {"PER": 7}})
	await q6_severin()
	path(["A minute ago you had a deeper voice.", "[Say nothing for a while.]", "Keep your fire."])
	await go("eisenheim")
	ok(stored("seebad_luna", "mq_gesa") and stored("seebad_luna", "mq_severin"), "the shore keeps both in the save while the player is away")
	G.quests().update()
	G.add_time(31)
	G.quests().update()
	ended(Q6, 105, "the tide went out unseen")
	await go("seebad_luna")
	ok(gone("mq_gesa") and gone("mq_severin") and not gone("mq_hauke"), "105 from afar: no pilgrim, no girl; the father is still at his nets")
	ok(not m.props.has("mq_sev_fire") and m.props.has("mq_sev_ashes"), "105 from afar: the fire drum is cold")
	await new_game("seebad_luna")
	await q6_severin()
	path(["[Knock the cup into the fire, and draw.]"])
	await frames(3)
	var sv = m.actor_by_id("mq_severin")
	ok(sv != null and sv.hostile_now, "the brother defends himself")
	G.kill("mq_severin")
	await frames(5)
	ended(Q6, 140, "the brother dead")
	ok(G.flag("mq_severin_dead") == true and G.karma() <= -3 and not gone("mq_gesa"), "140: Gesa saw it")
	if gs.map.in_combat and gs.map.combat.has_method("end"): gs.map.combat.end()
	if talk("mq_hauke"): ok(node() == "after", "Hauke has nothing to say")

	print("-- Q6: a slow character; hearers; a borrowed voice; a pilgrim")
	await new_game("seebad_luna", {"attrs": {"INT": 2}})
	if talk("mq_severin"): path(["[Sit down.]"])
	ok(has_opt("YOU TALK LIKE ME NOW.") and not has_opt("A minute ago you had a deeper voice."), "INT 2: the brother hears the plain voice only")
	path(["YOU TALK LIKE ME NOW.", "[Say nothing for a while.]"])
	ok(stage(Q6) == 20, "the slow character catches him in the first minute")
	path(["WHO TAUGHT YOU THE VOICES?", "[Go on.]"])
	ok(G.flag("mq_lohe_known") == true and not has_opt("Nine years of answers."), "he tells a slow character about the screen")
	if talk("mq_gesa"):
		path(["[Go on.]", "VOICES IN HEAD?", "[Smile.]", "Mind the tide."])
	if talk("mq_severin"): path(["YOU SAY SORRY TO NET MAN.", "[Watch them pack.]"])
	await frames()
	ended(Q6, 120, "a slow character sends her to the kind sister")
	await new_game("seebad_luna", {}, {}, 0, 10.0, func(): awake(["choir_link", "borrowed_voice", "quiet_mind"]); G.set_flag("member_children_of_ash"))
	ok(G.has_mut("choir_link") and G.has_mut("borrowed_voice") and G.has_mut("quiet_mind"), "the player hears, borrows voices, and can shut the door")
	weaken("persuasion", 40)
	if talk("mq_gesa"):
		path(["[Go on.]", "[Hum with it.", "[Go on.]"])
		ok(G.flag("mq_gesa_taught") == true and not has_opt("[Show her the door behind the eyes"), "two hearers on a cold beach")
		path(["Mind the tide."])
	if talk("mq_severin"):
		path(["[Sit down.]", "[Answer him in his own voice.]", "[Say nothing for a while.]"])
		ok(stage(Q6) == 20, "a borrowed voice catches a borrowed voice")
		ok(has_opt("I walk the Cinder Road myself, Brother.") and not has_opt("[Quiet Mind]"), "a pilgrim may ask it as one of theirs")
		G.set_flag("mq_lohe_known")
		path(["Keep your fire."])
	if talk("mq_severin"):
		ok(has_opt("Tell them, and write to Sister Wenna. Or I tell every pilgrim"), "the secret can be used as a threat")
		path(["[Quiet Mind]", "[Watch him go up the Cinder Road.]"])
	await frames()
	ended(Q6, 130, "a quiet mind sends him back to the pit")
	if talk("mq_gesa"): ok(node() == "stayed", "Gesa has decided they are neighbours")

func _ready() -> void:
	await get_tree().process_frame
	test_data()
	test_scripts()
	await test_maps()
	await q1_all()
	await q2_all()
	await q3_all()
	await q4_all()
	await q5_all()
	await q6_all()
	gs.close_window()
	var total := 0
	for q in QUESTS:
		var got: Array = (played.get(q, {}) as Dictionary).keys()
		got.sort()
		for st in QUESTS[q][3]: ok(played.get(q, {}).has(st), "%s: ending %d was played through the dialogue window" % [q, st])
		total += got.size()
		print("   %s: endings played %s" % [q, str(got)])
	print("MUTATION QUESTS checks=%d fails=%d endings=%d" % [checks, fails, total])
	if fails == 0: print("MUTATION QUESTS OK")
	else: print("MUTATION QUESTS FAILED")
	get_tree().quit()
