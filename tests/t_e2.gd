extends Node
## Dungeon test for Anlage Morgenrot B1 to B3 (maps e2_b1, e2_b2, e2_b3).
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_e2
## 1 static data checks  2 the "no special build" walkthrough (all attributes 5, no tagged skills, no fight, no skill check)
## 3 the alternative routes  4 every condition and effect of the dungeon is executed once.  Prints "E2 OK" only when all passed.
var main
var gs: GameScreen
var m: MapView
var fails: Array = []
var notes: Array = []
var seen: Array = []          # hostile actors that would have noticed the player on the peaceful route
var checks_used: Array = []   # skill or attribute options chosen on the peaceful route (must stay empty)
var scripts: Array = []       # [text, where]
var _drop_map := false
var watching := false           # true during the peaceful walkthrough
const MAPS := ["e2_b1", "e2_b2", "e2_b3"]
const PREFIXES := ["e2_", "hollow_", "secbot_"]

func _fail(t: String) -> void:
	fails.append(t)
	print("  FAIL ", t)

func _ok(cond: bool, what: String) -> bool:
	if not cond: _fail(what)
	return cond

func _mine(id: String) -> bool:
	for p in PREFIXES:
		if id.begins_with(p): return true
	return false

# ---------------------------------------------------------------- 1. static data
func _add_scripts(v, where: String) -> void:
	if v == null: return
	if v is String: scripts.append([v, where])
	elif v is Array:
		for e in v:
			if e is String: scripts.append([e, where])

func _collect_scripts() -> void:
	for mid in MAPS:
		var d: Dictionary = DB.map(mid)
		_add_scripts(d.get("first_enter"), mid + " first_enter")
		_add_scripts(d.get("on_enter"), mid + " on_enter")
		for p in d.get("props", []):
			var w := "%s prop %s" % [mid, p.get("id", "?")]
			for k in ["use", "req", "if"]: _add_scripts(p.get(k), w)
			if p.has("door"): _add_scripts(p["door"].get("req"), w)
		for t in d.get("triggers", []):
			_add_scripts(t.get("do"), "%s trigger %s" % [mid, t.get("id", "?")])
			_add_scripts(t.get("if"), "%s trigger %s" % [mid, t.get("id", "?")])
		for z in d.get("zones", []): _add_scripts(z.get("enter"), mid + " zone")
		for a in d.get("actors", []):
			_add_scripts(a.get("if"), mid + " actor"); _add_scripts(a.get("on_death"), mid + " actor")
		for e in d.get("exits", []): _add_scripts(e.get("if"), mid + " exit")
	for did in DB.dialogues:
		if not _mine(did): continue
		var dl: Dictionary = DB.dialogues[did]
		if dl.get("start") is Array:
			for e in dl["start"]: _add_scripts(e.get("if"), did + " start")
		for nid in dl.get("nodes", {}):
			var n: Dictionary = dl["nodes"][nid]
			var w := "%s/%s" % [did, nid]
			_add_scripts(n.get("do"), w)
			if n.get("text") is Array:
				for e in n["text"]:
					if e is Dictionary: _add_scripts(e.get("if"), w)
			for o in n.get("options", []):
				_add_scripts(o.get("if"), w); _add_scripts(o.get("do"), w); _add_scripts(o.get("fail_do"), w)
	for st in DB.quests.get("main_silence", {}).get("stages", {}):
		_add_scripts(DB.quests["main_silence"]["stages"][st].get("do"), "main_silence " + st)
	for iid in DB.items:
		if not _mine(iid): continue
		_add_scripts(DB.items[iid].get("read_do"), "item " + iid)
		_add_scripts(DB.items[iid].get("use", {}).get("do"), "item " + iid)
	for aid in DB.actors:
		if _mine(aid): _add_scripts(DB.actors[aid].get("on_death"), "actor " + aid)

func _args(text: String, fn: String) -> Array:
	## first string argument of every call of fn in the script text
	var out: Array = []
	var re := RegEx.new()
	re.compile("(?<![a-z_])" + fn + "\\('([^']*)'")
	for r in re.search_all(text): out.append(r.get_string(1))
	return out

func _check_data() -> void:
	var props_man: Dictionary = DB.manifests["props"]
	var actor_ids := {}
	var prop_ids := {}
	for mid in MAPS:
		var d: Dictionary = DB.map(mid)
		if not _ok(not d.is_empty(), "map %s missing" % mid): continue
		_ok(d.get("outdoor", true) == false and d.get("cutaway", "") == "all", mid + ": must be outdoor false, cutaway all")
		_ok(d.get("spawns", {}).has("default"), mid + ": no default spawn")
		_ok(int(d["w"]) >= 44 and int(d["w"]) <= 56 and int(d["h"]) >= 40 and int(d["h"]) <= 56, mid + ": size")
		for a in d.get("actors", []):
			actor_ids[a.get("id", "")] = true
			_ok(DB.actors.has(a["tpl"]), "%s: unknown actor template %s" % [mid, a["tpl"]])
			if a.has("dialogue"): _ok(DB.dialogues.has(a["dialogue"]), "%s: unknown dialogue %s" % [mid, a["dialogue"]])
		for p in d.get("props", []):
			prop_ids[p.get("id", "")] = true
			if p.has("prop"): _ok(props_man.has(p["prop"]), "%s: unknown prop %s" % [mid, p["prop"]])
			if p.has("dialogue"): _ok(DB.dialogues.has(p["dialogue"]), "%s: unknown dialogue %s" % [mid, p["dialogue"]])
			if p.get("container") is Dictionary:
				var c: Dictionary = p["container"]
				for e in c.get("items", []): _ok(DB.items.has(e[0]), "%s: container item %s" % [mid, e[0]])
				if c.has("loot"): _ok(DB.loot.has(c["loot"]), "%s: loot table %s" % [mid, c["loot"]])
				if c.has("key"): _ok(DB.items.has(c["key"]), "%s: key item %s" % [mid, c["key"]])
			if p.has("door") and p["door"].has("key"): _ok(DB.items.has(p["door"]["key"]), "%s: door key %s" % [mid, p["door"]["key"]])
			if p.has("to"):
				var parts: PackedStringArray = String(p["to"]).split(":")
				if _ok(parts.size() == 3 and DB.has_map(parts[1]), "%s: bad target %s" % [mid, p["to"]]):
					if not DB.map(parts[1]).get("spawns", {}).has(parts[2]):
						if MAPS.has(parts[1]): _fail("%s: target spawn missing %s" % [mid, p["to"]])
						else: notes.append("spawn '%s' does not exist yet on map %s (the lead adds it); the engine falls back to the default spawn" % [parts[2], parts[1]])
	# actor templates, loot, items, lore, quest
	for aid in DB.actors:
		if not _mine(aid): continue
		var t: Dictionary = DB.actors[aid]
		if not DB.manifests["chars"].has(t.get("sprite", "")): notes.append("sprite sheet %s (actor %s) is not rendered yet" % [t.get("sprite", ""), aid])
		if t.has("loot"): _ok(DB.loot.has(t["loot"]), "actor %s: loot %s" % [aid, t["loot"]])
		for e in t.get("inv", []): _ok(DB.items.has(e[0]), "actor %s: item %s" % [aid, e[0]])
		if t.has("portrait"): _ok(FileAccess.file_exists("res://assets/portraits/%s.png" % t["portrait"]), "actor %s: portrait" % aid)
	for lid in DB.loot:
		if not _mine(lid): continue
		for e in DB.loot[lid].get("items", []) + DB.loot[lid].get("always", []):
			var iid: String = e[0]
			if iid == "": continue
			if iid.begins_with("@"): _ok(DB.loot.has(iid.substr(1)), "loot %s: table %s" % [lid, iid])
			else: _ok(DB.items.has(iid), "loot %s: item %s" % [lid, iid])
	var n_items := 0
	for iid in DB.items:
		if not _mine(iid): continue
		n_items += 1
		var it: Dictionary = DB.items[iid]
		_ok(FileAccess.file_exists("res://assets/ui/icons/%s.png" % it.get("icon", iid)), "item %s: icon %s" % [iid, it.get("icon", iid)])
		if it.has("weapon") and it["weapon"].has("ammo"): _ok(DB.items.has(it["weapon"]["ammo"]), "item %s: ammo" % iid)
	_ok(n_items >= 10, "e2 items missing")
	_ok(DB.items.get("e2_quiet_hour", {}).get("rarity", "") == "unique" and DB.items.get("e2_quiet_hour", {}).get("fixed", false), "unique reward item")
	for lid in DB.lore:
		if _mine(lid): _ok(String(DB.lore[lid].get("title", "")) != "" and String(DB.lore[lid].get("text", "")) != "", "lore %s incomplete" % lid)
	var q: Dictionary = DB.quests.get("main_silence", {})
	for st in ["10", "20", "30", "40", "50", "60", "70", "80", "90"]:
		_ok(String(q.get("stages", {}).get(st, {}).get("log", "")) != "", "main_silence stage %s has no log" % st)
	_ok(q.get("stages", {}).get("90", {}).get("done", false), "main_silence 90 must be done")
	if not DB.quests.has("main_seals"): notes.append("quest main_seals is not defined yet (other owner)")
	# dialogues: structure and reachability
	for did in DB.dialogues:
		if not _mine(did): continue
		var dl: Dictionary = DB.dialogues[did]
		var nodes: Dictionary = dl.get("nodes", {})
		_ok(FileAccess.file_exists("res://assets/portraits/%s.png" % dl.get("portrait", "computer")), did + ": portrait")
		var todo: Array = []
		if dl.get("start") is Array:
			for e in dl["start"]: todo.append(e["to"])
			_ok(not dl["start"][-1].has("if"), did + ": last start entry must be unconditional")
		else: todo.append(dl.get("start", "start"))
		var reach := {}
		while todo.size() > 0:
			var nid: String = todo.pop_back()
			if nid == "end" or nid == "barter" or reach.has(nid): continue
			if not _ok(nodes.has(nid), "%s: missing node %s" % [did, nid]): continue
			reach[nid] = true
			var n: Dictionary = nodes[nid]
			if n.has("goto"): todo.append(n["goto"])
			_ok(n.has("goto") or n.get("options", []).size() > 0, "%s/%s: no options" % [did, nid])
			var has_dumb := false
			var has_any := false
			var plain := false
			for o in n.get("options", []):
				todo.append(o.get("to", "end"))
				if o.has("fail"): todo.append(o["fail"])
				if o.has("skill"): _ok(DB.skills.has(o["skill"][0]), "%s/%s: skill %s" % [did, nid, o["skill"][0]])
				if o.has("attr"): _ok(Rules.ATTRS.has(o["attr"][0]), "%s/%s: attr %s" % [did, nid, o["attr"][0]])
				if o.get("dumb", false): has_dumb = true
				if o.get("any", false) and not o.has("if") and not o.has("skill"): has_any = true
				if not o.get("dumb", false) and not o.has("if") and not (o.has("skill") and not o.has("fail")): plain = true
			if not n.has("goto"):
				_ok(plain, "%s/%s: a normal character may have no usable option" % [did, nid])
				if has_dumb:
					var dumb_free := false
					for o in n.get("options", []):
						if (o.get("dumb", false) or o.get("any", false)) and not o.has("if") and not o.has("skill"): dumb_free = true
					_ok(dumb_free or has_any, "%s/%s: a low-Intelligence character may have no usable option" % [did, nid])
		for nid in nodes: _ok(reach.has(nid), "%s: node %s is unreachable" % [did, nid])
	# script strings: parse, and every id they name exists
	_collect_scripts()
	for s in scripts:
		var text: String = s[0]
		var where: String = s[1]
		var e := Expression.new()
		if not _ok(e.parse(text) == OK, "parse error in %s: %s" % [where, text]): continue
		for id in _args(text, "give") + _args(text, "has_item") + _args(text, "take"): _ok(DB.items.has(id), "%s: unknown item %s" % [where, id])
		for id in _args(text, "lore"): _ok(DB.lore.has(id), "%s: unknown lore %s" % [where, id])
		for id in _args(text, "dialogue"): _ok(DB.dialogues.has(id), "%s: unknown dialogue %s" % [where, id])
		for id in _args(text, "sfx"): _ok(FileAccess.file_exists("res://assets/audio/sfx/%s.ogg" % id), "%s: unknown sfx %s" % [where, id])
		for id in _args(text, "skill") + _args(text, "check") + _args(text, "train"): _ok(DB.skills.has(id), "%s: unknown skill %s" % [where, id])
		for id in _args(text, "attr"): _ok(Rules.ATTRS.has(id), "%s: unknown attribute %s" % [where, id])
		for id in _args(text, "add_status"): _ok(DB.statuses.has(id), "%s: unknown status %s" % [where, id])
		for id in _args(text, "alive") + _args(text, "kill") + _args(text, "remove_actor"): _ok(actor_ids.has(id), "%s: no actor with id %s" % [where, id])
		for id in _args(text, "set_prop") + _args(text, "unlock"): _ok(prop_ids.has(id), "%s: no prop with id %s" % [where, id])
		for id in _args(text, "goto_map"): _ok(DB.has_map(id), "%s: unknown map %s" % [where, id])
		var re := RegEx.new()
		re.compile("quest_set\\('main_silence', (\\d+)\\)")
		for r in re.search_all(text): _ok(q.get("stages", {}).has(r.get_string(1)), "%s: main_silence has no stage %s" % [where, r.get_string(1)])
		re.compile("goto_map\\('([^']+)', '([^']+)'\\)")
		for r in re.search_all(text): _ok(DB.map(r.get_string(1)).get("spawns", {}).has(r.get_string(2)), "%s: spawn %s" % [where, r.get_string(2)])
	print("DATA maps=%d scripts=%d items=%d fails=%d" % [MAPS.size(), scripts.size(), n_items, fails.size()])

# ---------------------------------------------------------------- runtime helpers
func _new_game(mods: Dictionary = {}) -> void:
	G.reset()
	var ch := {"name": "Tester"}                    # no background, no tagged skills: every attribute is 5
	ch.merge(mods, true)
	G.state["player"] = G.new_player(ch)
	G.state["time"] = 5 * 60
	G.give("death_certificate", 1, true)
	for st in [10, 20, 30]: G.quest_set("main_silence", st)
	_drop_map = true

func _enter(map_id: String, spawn: String) -> void:
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	if _drop_map and gs.map != null:
		# a new game: the old map must not write its state into the fresh save state
		gs.close_window()
		gs.map.queue_free()
		gs.map = null
		m = null
		await get_tree().process_frame
	_drop_map = false
	await gs.enter_map(map_id, spawn)
	await _settle()

func _settle() -> void:
	for i in 4: await get_tree().process_frame
	m = gs.map
	_calm()

func _calm() -> void:
	## closes text windows opened by triggers and keeps the map paused so that nobody wanders during the test
	if gs.window != null and gs.window_name != "dialogue": gs.close_window()
	if gs.map != null: gs.map.paused = true

func _close() -> void:
	gs.close_window()
	if gs.map != null: gs.map.paused = true

func _watch(what: String) -> void:
	if not watching: return
	for a in m.actors:
		if a == m.player or a.dead or not a.hostile_now: continue
		var rng := float(Rules.sight(a.c)) * (0.75 if m.darkness() > 12 and not Rules.has_flag(a.c, "night_vision") else 1.0)
		if MapView.hex_dist(a.hex, m.player.hex) <= int(rng) + int(a.def.get("wander", 0)) and m.los(a.hex, m.player.hex):
			var s := "%s at %s sees the player at %s (%s)" % [a.id, a.hex, m.player.hex, what]
			if not seen.has(a.id): print("  SEEN ", s)
			if not seen.has(a.id): seen.append(a.id)

func _reach(to: Vector2i, near: int) -> Array:
	## [reachable, path]
	if MapView.hex_dist(m.player.hex, to) <= near and near > 0: return [true, []]
	if m.player.hex == to: return [true, []]
	var p := m.find_path(m.player.hex, to, m.player, near)
	return [not p.is_empty(), p]

func _walk(to: Vector2i, near: int, what: String) -> bool:
	## walks hex by hex like the player would: opens doors, fires triggers; stops when a dialogue opens
	var r := _reach(to, near)
	if not _ok(r[0], "%s: no path from %s to %s (%s)" % [m.id, m.player.hex, to, what]): return false
	for hx in r[1]:
		m.player.teleport(hx)
		_watch(what)
		m._check_triggers()
		_calm()
		if gs.window_name == "dialogue" or m.in_combat: return true
	return true

func _prop(key: String) -> Variant:
	if m.props.has(key): return m.props[key]
	for pid in m.props:
		if String(m.props[pid]["def"].get("name", "")) == key: return m.props[pid]
	return null

func _go_prop(key: String) -> Dictionary:
	var p = _prop(key)
	if not _ok(p != null, "%s: prop %s not found" % [m.id, key]): return {}
	var best: Array = []
	var ok := false
	for t in p["tiles"]:
		var r := _reach(t, 1)
		if r[0] and (not ok or r[1].size() < best.size()):
			ok = true; best = r[1]
	if not _ok(ok, "%s: cannot reach prop %s from %s" % [m.id, key, m.player.hex]): return {}
	for hx in best:
		m.player.teleport(hx)
		_watch(key)
		m._check_triggers()
		_calm()
		if gs.window_name == "dialogue" or m.in_combat: return {}
	return p

func _use(key: String) -> bool:
	var p := _go_prop(key)
	if p.is_empty(): return false
	m.interact(p)
	_calm()
	return true

func _loot(key: String, want: String) -> bool:
	var p := _go_prop(key)
	if p.is_empty(): return false
	m.interact(p)
	var cd: Dictionary = p["def"]["container"]
	_close()
	if not _ok(cd.has("inv"), "%s: container %s did not open" % [m.id, key]): return false
	for it in cd["inv"]:
		if it["id"] == want:
			cd["inv"].erase(it)
			G.add_item(G.player, it)
			return true
	_fail("%s: %s not in %s" % [m.id, want, key])
	return false

func _pick(prefix: String, peaceful := true) -> bool:
	if not _ok(gs.window != null and gs.window_name == "dialogue", "no dialogue open for option '%s'" % prefix): return false
	for e in gs.window._cur:
		var o: Dictionary = e[0]
		if String(o.get("text", "")).begins_with(prefix):
			if not _ok(e[2], "option '%s' is not available to this character" % prefix): return false
			if peaceful and (o.has("skill") or o.has("attr")): checks_used.append(prefix)
			gs.window._choose(o, e[1])
			if gs.map != null: gs.map.paused = true
			return true
	var have: Array = []
	for e in gs.window._cur: have.append(e[0].get("text", ""))
	_fail("option '%s' not offered; offered: %s" % [prefix, have])
	return false

func _talk(key: String) -> bool:
	var p := _go_prop(key)
	if p.is_empty(): return false
	m.interact(p)
	return _ok(gs.window_name == "dialogue", "%s: %s did not open a dialogue" % [m.id, key])

func _travel(key: String, expect_map: String) -> void:
	var p := _go_prop(key)
	if p.is_empty(): return
	m.interact(p)
	for i in 6: await get_tree().process_frame
	await _settle()
	_ok(m != null and m.id == expect_map, "%s should lead to %s (now on %s)" % [key, expect_map, m.id if m else "-"])

func _door(key: String) -> Dictionary:
	var p = _prop(key)
	return p["def"]["door"] if p != null else {}

# ---------------------------------------------------------------- 2. the walkthrough without a special build
func _route_plain() -> void:
	_new_game()
	for s in ["lockpicking", "science", "engineering", "computing", "persuasion", "stealth", "intimidation"]:
		_ok(G.skill(s) <= 30, "plain character has %s %d" % [s, G.skill(s)])
	_ok(G.attr("STR") == 5 and G.attr("PER") == 5 and G.attr("INT") == 5, "plain character attributes")
	watching = true
	# --- B1
	await _enter("e2_b1", "from_top")
	_ok(m.def.get("id", "") == "e2_b1" and m.player != null, "e2_b1 did not load")
	_ok(G.quest("main_silence") == 40, "stage 40 on entering B1 (is %d)" % G.quest("main_silence"))
	var stairs1: Vector2i = _prop("Stair 2, down")["tiles"][0]
	_ok(_reach(stairs1, 1)[0], "B1: the flooded gallery must be an open way to Stair 2 without the key")
	_use("Works terminal")
	_pick("Read the entries"); _pick("Step away")
	_loot("Foreman's desk", "e2_key_stair2")
	_ok(G.has_item("e2_child_shoe") and G.state["lore"].has("e2_orderly_line"), "B1: the shoe in the corridor was not found on the way")
	var sd = _prop("e2_stair_door")
	_walk(Vector2i(34, 25), 0, "stair door")
	_ok(G.has_item("e2_watch_brandt"), "B1: Brandt's watch lies on the way to the stair door")
	m.interact(sd)
	_ok(_door("e2_stair_door").get("open", false), "B1: the override key must open the stair door")
	await _travel("Stair 2, down", "e2_b2")
	# --- B2
	_ok(G.quest("main_silence") == 50, "stage 50 on entering B2")
	_ok(not _reach(_prop("Stair 3, down")["tiles"][0], 1)[0], "B2: the lower lock must be closed at first")
	_talk("Ticket dispenser"); _pick("Take the number"); _pick("Pocket the slip")
	_ok(G.has_item("e2_ticket"), "B2: no queue ticket")
	_talk("Records terminal")
	_pick("Where are the people"); _pick("Something else"); _pick("Then register me"); _pick("Something else"); _pick("Step away")
	_ok(G.state["lore"].has("e2_on_file") and G.flag("e2_on_file"), "B2: records terminal")
	_walk(Vector2i(35, 4), 0, "hall, north side")             # keep away from the queue at the counters
	_walk(Vector2i(31, 15), 0, "hall, east side")
	_loot("Supervisor's desk", "e2_staff_badge")
	_loot("Supervisor's desk", "e2_doc_engineer")
	_walk(Vector2i(28, 43), 0, "checkpoint")
	_ok(gs.window_name == "dialogue", "B2: the patrol unit must challenge at the line")
	_pick("[Show the staff badge.]"); _pick("[Walk on.]")
	_ok(G.flag("e2_bot_clear"), "B2: badge must clear the checkpoint")
	_walk(Vector2i(28, 44), 0, "checkpoint")
	_ok(not m.in_combat and not G.flag("e2_bot_hostile"), "B2: cleared visitor must not be attacked")
	_use("e2_gen"); _ok(not G.flag("e2_gen_on"), "B2: generator must not start dry")
	_use("e2_v1"); _ok(not G.flag("e2_v1_open"), "B2: FEED before RETURN must fail")
	_use("e2_v2"); _use("e2_v1"); _use("e2_gen")
	_ok(G.flag("e2_gen_on"), "B2: generator did not start after RETURN, FEED")
	_talk("Breaker panel"); _pick("Close breaker 2"); _pick("Step away")
	_ok(_door("e2_lock_door").get("open", false) and G.flag("e2_power_doors"), "B2: power must open the lower access door")
	_walk(Vector2i(15, 43), 0, "lower lock")
	_ok(G.quest("main_silence") == 60, "stage 60 in the lower lock")
	await _travel("Stair 3, down", "e2_b3")
	# --- B3
	_ok(G.quest("main_silence") == 70, "stage 70 on entering B3")
	_talk("e2_intercom"); _pick("Say nothing"); _pick("[The green lamp")
	_ok(G.flag("e2_echo_heard"), "B3: the Echo")
	_talk("e2_intercom"); _pick("Step away")
	_talk("Intercom post")
	_pick("Who is behind"); _pick("About my business"); _pick("[Show queue ticket 213.]"); _pick("[Take the key.]")
	_ok(G.flag("e2_pass") and G.flag("e2_number_called") and G.has_item("e2_key_213"), "B3: the called number must give leave to pass")
	_walk(Vector2i(22, 12), 0, "across the line")
	_ok(not m.in_combat and not G.flag("e2_warden_hostile"), "B3: the Warden must stand down for a called number")
	_walk(Vector2i(22, 8), 0, "the door")
	_ok(G.quest("main_silence") == 80, "stage 80 before the door")
	_loot("e2_locker_213", "e2_quiet_hour")
	_use("e2_first_door")
	_ok(G.state["lore"].has("e2_first_door") and G.flag("e2_read_plate"), "B3: plate")
	_talk("e2_door_console"); _pick("Where are the seals"); _pick("And if I bring"); _pick("[Turn back")
	_ok(G.quest_done("main_silence") and G.quest("main_silence") == 90, "ending: main_silence must be completed")
	_ok(G.quest("main_seals") >= 10, "ending: main_seals must be at stage 10 (is %d)" % G.quest("main_seals"))
	_talk("e2_door_console"); _pick("Step away")
	# the sealed sample locker stays shut
	_use("e2_sample_locker")
	_ok(G.flag("e2_saw_sample_locker") and not _prop("e2_sample_locker")["def"].has("container"), "B3: the sample locker must stay sealed")
	# --- shortcut
	await _travel("e2_lift_b3", "e2_b1")
	_ok(G.flag("e2_lift_on"), "lift flag")
	var ladder = _prop("Ladder to hatch E-2")
	_ok(ladder != null and _reach(ladder["tiles"][0], 1)[0], "B1: no way from the lift to the ladder")
	_ok(String(ladder["def"].get("to", "")) == "map:eisenheim:from_hatch", "B1: ladder target")
	await _travel("e2_lift_b1", "e2_b3")
	_ok(seen.is_empty(), "the peaceful route passes hostile creatures: %s" % [seen])
	_ok(checks_used.is_empty(), "the plain route used skill checks: %s" % [checks_used])
	_ok(int(G.state["stats"].get("kills", 0)) == 0, "the plain route killed something")
	watching = false
	print("ROUTE plain: quest=%d done=%s seals=%d seen=%d checks=%d level=%d fails=%d" % [G.quest("main_silence"), G.quest_done("main_silence"), G.quest("main_seals"), seen.size(), checks_used.size(), G.level(), fails.size()])

# ---------------------------------------------------------------- 3. the other ways
func _alternatives() -> void:
	# B1: stairs reachable from every spawn; the lift is dead until it was used from below
	_new_game()
	await _enter("e2_b1", "from_b2")
	_ok(_reach(Vector2i(6, 6), 0)[0], "B1: from Stair 2 back to the ladder")
	_use("e2_lift_b1")
	_ok(m.id == "e2_b1" and not G.flag("e2_lift_on"), "B1: the lift must not work before it was used from B3")
	# B2: crawl way with the crowbar
	_new_game()
	await _enter("e2_b2", "from_b1")
	var st3: Vector2i = _prop("Stair 3, down")["tiles"][0]
	_use("e2_vent")
	_ok(m.props.has("e2_vent"), "B2: the grille must hold without tool or strength")
	G.give("e2_crowbar", 1, true)
	_use("e2_vent")
	_ok(not m.props.has("e2_vent") and G.flag("e2_vent_open"), "B2: crowbar must remove the grille")
	var r := _reach(st3, 1)
	_ok(r[0], "B2: no crawl way to Stair 3")
	for hx in r[1]: _ok(not Rect2i(23, 41, 11, 4).has_point(hx), "B2: the crawl way must not cross the checkpoint")
	_walk(st3, 1, "crawl way")
	_ok(G.quest("main_silence") == 60 and not m.in_combat, "B2: crawl way reaches the lower lock unseen")
	# B2: trespassing without a badge starts the fight; lock picking and the release wheel open the door
	_new_game({"attrs": {"STR": 7, "PER": 5, "END": 5, "CHA": 5, "INT": 5, "AGI": 5, "LCK": 5, "WIL": 5}})
	await _enter("e2_b2", "from_b1")
	_walk(Vector2i(28, 43), 0, "checkpoint")
	_ok(gs.window_name == "dialogue", "B2: challenge")
	_pick("[Step back", false)
	_ok(not m.in_combat and not G.flag("e2_bot_hostile"), "B2: stepping back must be safe")
	G.set_flag("e2_bot_clear")
	_use("e2_release")
	_ok(_door("e2_lock_door").get("open", false), "B2: strength 7 must crank the release wheel")
	_new_game()
	G.player["skill_pts"]["lockpicking"] = 30
	await _enter("e2_b2", "from_b1")
	G.set_flag("e2_bot_clear")
	_use("e2_release")
	_ok(not _door("e2_lock_door").get("open", false), "B2: the wheel must resist strength 5")
	_use("e2_lock_door")
	_ok(_door("e2_lock_door").get("open", false), "B2: lockpicking 50 must open the lower access door")
	_ok(_reach(_prop("Stair 3, down")["tiles"][0], 1)[0], "B2: stairs behind the door")
	# B2: computing recalls the patrol unit; engineering starves it; persuasion talks past it
	_new_game()
	G.player["skill_pts"]["computing"] = 15; G.player["skill_pts"]["engineering"] = 20; G.player["skill_pts"]["persuasion"] = 20
	await _enter("e2_b2", "from_b1")
	_walk(Vector2i(28, 43), 0, "checkpoint"); _pick("I am the relief engineer", false); _pick("[Walk on.]", false)
	_ok(G.flag("e2_bot_clear"), "B2: persuasion 40 at the patrol unit")
	_talk("Breaker panel"); _pick("Trace the cradle conduit", false); _pick("Step away", false)
	var bot = m.actor_by_id("e2_secbot")
	_ok(bot != null and bot.dead and G.flag("e2_bot_off"), "B2: engineering must cut the patrol unit's power")
	_new_game()
	G.player["skill_pts"]["computing"] = 15
	await _enter("e2_b2", "from_b1")
	_talk("Records terminal"); _pick("Recall the patrol unit", false); _pick("Step away", false)
	_ok(m.actor_by_id("e2_secbot") == null and G.flag("e2_bot_clear"), "B2: computing must recall the patrol unit")
	_walk(Vector2i(28, 44), 0, "checkpoint")
	_ok(gs.window_name != "dialogue" and not m.in_combat, "B2: empty checkpoint")
	# B3: science, persuasion, the confused Registrar, and the fight
	for way in [["Your ledger does not balance", "science", "e2_vigil_reasoned", 5], ["I am not a disturbance", "persuasion", "e2_vigil_persuaded", 5], ["ME ALREADY DEAD", "", "e2_vigil_confused", 3]]:
		_new_game({"attrs": {"STR": 5, "PER": 5, "END": 5, "CHA": 5, "INT": int(way[3]), "AGI": 5, "LCK": 5, "WIL": 5}})
		if way[1] != "": G.player["skill_pts"][way[1]] = 45
		await _enter("e2_b3", "from_b2")
		_talk("Intercom post"); _pick(way[0], false)
		_ok(G.flag("e2_pass") and G.flag(way[2]) and G.has_item("e2_key_213"), "B3: way '%s' must stand the Warden down" % way[0])
		_close()
		_walk(Vector2i(22, 8), 0, "door")
		_ok(not m.in_combat and G.quest("main_silence") == 80, "B3: free passage after '%s'" % way[0])
	_new_game()
	await _enter("e2_b3", "from_b2")
	_talk("Intercom post")
	_pick("Your ledger does not balance", false)             # science 20: the check fails
	_ok(not G.flag("e2_pass"), "B3: a failed check must not open the way")
	_close()
	_ok(_reach(_prop("e2_lift_b3")["tiles"][0], 1)[0], "B3: lift reachable from the stairs")
	_walk(Vector2i(22, 19), 0, "over the line")
	var wd = m.actor_by_id("e2_warden")
	_ok(m.in_combat and wd != null and wd.hostile_now and G.flag("e2_warden_hostile"), "B3: crossing the line without leave must start the fight")
	if m.in_combat:
		m.combat.kill(wd, m.player)
		_ok(G.flag("e2_warden_destroyed") and G.flag("e2_pass"), "B3: destroying the Warden must clear the way")
		var has_key := false
		for it in wd.c.get("inv", []):
			if it["id"] == "e2_key_213": has_key = true
		_ok(has_key, "B3: the Warden must carry the effects key")
		for i in 30:
			if not m.in_combat: break
			await get_tree().create_timer(0.2).timeout
		_ok(not m.in_combat, "B3: the fight must end when the Warden is destroyed")
	_calm()
	_talk("Intercom post"); _pick("[Step away.]", false)
	_talk("e2_door_console"); _pick("Open it", false); _pick("Where are the seals", false); _pick("And if I bring", false); _pick("[Turn back", false)
	_ok(G.quest_done("main_silence"), "ending after the fight")
	print("ALTERNATIVES fails=%d" % fails.size())

# ---------------------------------------------------------------- 4. every condition and effect runs
func _run_all_scripts() -> void:
	_new_game()
	await _enter("e2_b2", "from_b1")
	if G.request.is_connected(gs._on_request): G.request.disconnect(gs._on_request)
	if G.request.is_connected(m._on_request): G.request.disconnect(m._on_request)
	var n := 0
	for s in scripts:
		var e := Expression.new()
		if e.parse(s[0]) != OK: continue
		G.player["hp"] = Rules.max_hp(G.player)
		e.execute([], G, false)
		n += 1
		_ok(not e.has_execute_failed(), "script fails in %s: %s (%s)" % [s[1], s[0], e.get_error_text()])
	print("SCRIPTS executed=%d fails=%d" % [n, fails.size()])

func _ready() -> void:
	await get_tree().process_frame
	_check_data()
	await _route_plain()
	await _alternatives()
	await _run_all_scripts()
	for n in notes: print("NOTE ", n)
	if fails.is_empty(): print("E2 OK")
	else: print("E2 FAILED: %d problems" % fails.size())
	get_tree().quit()
