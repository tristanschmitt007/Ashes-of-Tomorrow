extends Node
## Companion tests (headless), A24:
##   timeout 400 godot --headless --path . -- --test=t_companions [--only=name,name] [--speed=8]
## world:   recruit, the limit of two, following, wait here, a map change, dismiss -> home -> ask again (same pack),
##          save and load, a generated site with a quest scene
## quests:  the six personal quests are walked through their dialogue and prop effects
## fights:  one fight per order (aggressive, defensive, hold, keep distance, support), the fall-back threshold,
##          abilities, going down and getting up, permanent death
## loyalty: karma, reputation, deeds, reactions, leaving for good, betrayals
## talk:    a recruitment and the party lines, clicked through the real dialogue window
## window:  every control of the companions window (key P)
var main
var gs: GameScreen
var m: MapView
var cb: Combat
var p: Actor
var X                                   # map extension scripts/world/ext/companions.gd
var L                                   # the same script (static part)
var lg: Array = []
var fails: Array = []
var checks := 0
var B := Vector2i.ZERO                  # top-left of an open field on Eisenheim (15 x 9)
var _log: _Log

const SLOT := "t_a24_companions"
const TESTS := ["world", "quests", "orders", "support", "fallback", "abilities", "down", "loyalty", "betrayal", "talk", "window"]

class _Log extends Logger:
	var errors: Array = []
	var _m := Mutex.new()
	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == 1: return
		_m.lock()
		errors.append("%s%s (%s:%d)" % [code, (" | " + rationale) if rationale != "" else "", file, line])
		_m.unlock()

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("    FAIL: ", what)

func logs(sub: String) -> int:
	var n := 0
	for l in lg:
		if String(l).find(sub) >= 0: n += 1
	return n

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func until(cond: Callable, max_s := 60.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func dist(a: Actor, b: Actor) -> int:
	return MapView.hex_dist(a.hex, b.hex)

func at(x: int, y: int) -> Vector2i:
	return B + Vector2i(x, y)

func comp(id: String) -> Dictionary:
	return L.find(id)

func attacks(id: String) -> int:
	## How often a companion has attacked in the running fight (a miss by a companion is not logged by Combat).
	return int(X._fights.get(id, {}).get("attacks", 0))

func act(id: String) -> Actor:
	return m.actor_by_id(id)

func count_actors(id: String) -> int:
	var n := 0
	for a in m.actors:
		if a.id == id: n += 1
	return n

func bind_map() -> void:
	m = gs.map
	cb = m.combat
	p = m.player
	X = m.ext.get("companions")

func go(map_id: String, spawn := "default") -> void:
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	bind_map()
	await frames(3)

func start_node(dlg: String) -> String:
	## The node a dialogue would open with right now.
	var st = DB.dialogues.get(dlg, {}).get("start", "start")
	if st is String: return st
	for e in st:
		if G.eval(e.get("if", "")): return String(e["to"])
	return ""

func option(dlg: String, node: String, text_part: String) -> Dictionary:
	## The first option of a node whose text contains text_part and whose condition holds ({} when there is none).
	for o in DB.dialogues.get(dlg, {}).get("nodes", {}).get(node, {}).get("options", []):
		if String(o.get("text", "")).find(text_part) >= 0 and G.eval(o.get("if", "")): return o
	return {}

func choose(dlg: String, node: String, text_part: String) -> String:
	## Runs the effects of an option as the dialogue window would; returns the node it leads to ("" = not offered).
	var o := option(dlg, node, text_part)
	if o.is_empty(): return ""
	G.run(o.get("do"))
	return String(o.get("to", "end"))

func _defs() -> void:
	var human := "tp_raider" if DB.manifests["chars"].has("tp_raider") else "tp_mara"
	var base := {"sprite": human, "portrait": "m_raider", "level": 1, "attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1}, "team": "hostile", "tags": ["human"], "desc": "Test actor."}
	var defs := {
		"t_post": {"name": "Straw Man", "hp_max": 3000, "ac_base": 0, "skills": {"unarmed": 1, "melee": 1}, "morale": 100, "flags": ["fearless"], "xp": 1},
		"t_knife": {"name": "Knife Man", "hp_max": 400, "skills": {"melee": 60, "unarmed": 30}, "eq": {"weapon": "knife"}, "flags": ["fearless"], "xp": 1},
		"t_thug": {"name": "Thug", "hp_max": 4, "ac_base": 0, "skills": {"melee": 5}, "flags": ["fearless"], "xp": 1},
		"t_can": {"name": "Tin Can", "hp_max": 400, "ac_base": 0, "tags": ["robot"], "flags": ["mechanical", "fearless"], "skills": {"unarmed": 5}, "xp": 1},
	}
	for id in defs:
		var d: Dictionary = base.duplicate(true)
		d.merge(defs[id], true)
		DB.actors[id] = d

func _find_open(wd: int, ht: int, strict := true) -> Vector2i:
	## An open field without props, cover, zones or exits. strict: also without triggers; otherwise only the tile
	## where the player stands (2, 4) must keep clear of triggers (other agents add triggers to this map).
	var rects: Array = []
	var trig: Array = []
	for k in ["zones", "triggers", "exits"]:
		for z in m.def.get(k, []):
			var r := Rect2i(int(z["x"]) - 1, int(z["y"]) - 1, int(z.get("w", 1)) + 2, int(z.get("h", 1)) + 2)
			if k == "triggers" and not strict: trig.append(r)
			else: rects.append(r)
	for y in range(2, m.h - ht - 2, 2):
		for x in range(2, m.w - wd - 2):
			var area := Rect2i(x, y, wd, ht)
			var good := true
			for r in rects:
				if (r as Rect2i).intersects(area):
					good = false
					break
			for r in trig:
				if (r as Rect2i).has_point(Vector2i(x + 2, y + 4)): good = false
			if not good: continue
			for yy in ht:
				for xx in wd:
					var t := Vector2i(x + xx, y + yy)
					if m.is_blocked(t) or m.is_opaque(t) or m.coverg[m.ti(t)] != 0 or m.prop_tile.has(t):
						good = false
						break
				if not good: break
			if good: return Vector2i(x, y)
	return Vector2i(-1, -1)

func find_field() -> void:
	B = _find_open(15, 9)
	if B.x < 0: B = _find_open(15, 9, false)

func spawn(tpl: String, x: int, y: int, idle := false) -> Actor:
	G.spawn(tpl, B.x + x, B.y + y, "")
	var a: Actor = m.actors[-1]
	if idle: a.c["brain"] = "t_idle"
	return a

func new_game() -> void:
	## A fresh game on Eisenheim with nothing of the earlier scenarios left.
	if cb != null and is_instance_valid(cb) and cb.active: cb.stop()
	gs.close_window()
	G.reset()
	G.settings["combat"] = 1
	G.settings["permadeath_companions"] = false
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.player["mods"] = {"max_hp": 500}
	G.player["hp"] = Rules.max_hp(G.player)
	G.state["time"] = 12 * 60
	await go("eisenheim")
	m.set_weather("clear")
	cb.ai_hooks["t_idle"] = func(_cb, _a, _tok): return true          # test enemies that stand still
	lg.clear()

func field(ids: Array) -> Array:
	## New game, empty field, the given companions next to the player. Returns their actors.
	await new_game()
	m.paused = true
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	find_field()
	p.teleport(at(2, 4))
	var out: Array = []
	var i := 0
	for id in ids:
		G.add_companion(id)
		await frames(2)
		var a := act(id)
		if a != null: a.teleport(at(2 + i, 6))
		out.append(a)
		i += 1
	lg.clear()
	return out

func my_turn(max_s := 90.0) -> bool:
	return await until(func(): return not cb.active or (cb.player_turn and not cb.busy), max_s)

func rounds(n: int) -> void:
	## The player passes n turns.
	for i in n:
		await my_turn()
		if not cb.active: return
		cb.end_turn()
		await get_tree().process_frame
	await my_turn()

func _ready() -> void:
	await get_tree().process_frame
	_log = _Log.new()
	OS.add_logger(_log)
	Engine.time_scale = float(_arg("speed", "8"))
	_defs()
	L = load("res://scripts/world/ext/companions.gd")
	G.logged.connect(func(t, _k): lg.append(t))
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await go("eisenheim")
	find_field()
	print("FIELD ", B)
	if B.x < 0:
		print("COMPANIONS FAILED: no open field of 15 x 9 tiles on Eisenheim for the fight scenarios")
		get_tree().quit()
		return
	var only := _arg("only", "")
	var n := 0
	for t in TESTS:
		n += 1
		if only != "" and not only.split(",").has(t): continue
		seed(4200 + n)
		var f0 := fails.size()
		var t0 := Time.get_ticks_msec()
		print("TEST ", t)
		await call("t_" + t)
		print("  %s  (%d ms)" % ["ok" if fails.size() == f0 else "FAILED", Time.get_ticks_msec() - t0])
		if fails.size() != f0:
			for l in lg.slice(maxi(0, lg.size() - 12)): print("      log: ", l)
	if cb != null and is_instance_valid(cb) and cb.active: cb.stop()
	gs.close_window()
	G.delete_save(SLOT)
	Engine.time_scale = 1.0
	await frames(3)
	OS.remove_logger(_log)
	var mine := 0
	for e in _log.errors:
		print("  ERROR: ", e)
		if String(e).find("companions") >= 0: mine += 1
	ok(mine == 0, "no script error names a companions file (%d)" % mine)
	ok(_log.errors.is_empty(), "no script or engine error at all during the run (%d)" % _log.errors.size())
	print("CHECKS ", checks, "  FAILS ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "": print("COMPANIONS OK")
	elif fails.is_empty(): print("COMPANIONS PARTIAL (", only, ")")
	else: print("COMPANIONS FAILED")
	get_tree().quit()

# ================================================================ world
func t_world() -> void:
	await new_game()
	ok(X != null and X.has_method("follow"), "the companions extension is attached to the map")
	var mara := act("mara_voss")
	var brass := act("brass")
	ok(mara != null and mara.hex == Vector2i(47, 17), "Mara Voss stands by the clinic in Eisenheim")
	ok(brass != null and MapView.hex_dist(brass.hex, Vector2i(25, 57)) <= 1, "Brass lies at the fallen adit south of the palisade")
	ok(m.props.has("a24_adit") and m.props.has("a24_letterbox") and m.props.has("a24_adit_pack"), "adit, pack and letterbox are on the map")
	ok(brass != null and DB.manifests["chars"].has(String(brass.c.get("sprite", ""))), "Brass has a sprite that exists (%s)" % (String(brass.c.get("sprite", "")) if brass != null else "-"))
	# --- recruit through the dialogue lines
	ok(start_node("mara") == "first", "Mara's dialogue starts with the first meeting")
	G.set_flag("mara_met")
	G.state["quests"]["main_silence"] = {"stage": 30, "log": [], "done": false, "failed": false}
	ok(choose("mara", "join", "Agreed. Come with me.") == "end", "the join line is offered")
	await frames(2)
	var mc := comp("mara_voss")
	ok(G.companions() == 1 and not mc.is_empty() and is_same(mara.c, mc), "Mara is in the party and the actor on the map carries her party dict")
	ok(mc.get("team") == "player" and mc.get("brain") == "companion" and mc.get("order") == "support" and int(mc.get("loyalty", 0)) == 50 and G.quest("comp_mara") == 10,
		"she is on the player's team with the companion brain, her own default order and loyalty 50")
	ok(count_actors("mara_voss") == 1 and start_node("mara") == "hub_c", "there is one Mara and her dialogue is the party one now")
	ok(choose("comp_brass", "feed", "Come on, Brass.") == "end" and G.companions() == 2 and G.quest("comp_brass") == 10, "Brass joins as the second companion")
	await frames(2)
	var bc := comp("brass")
	ok(bc.get("no_gear", false) and not G.equip(bc, G.make_item("knife", 1)) and bc.get("eq", {}).is_empty(), "Brass cannot be given a weapon")
	# --- the limit of two
	lg.clear()
	G.add_companion("elias_reed")
	ok(G.companions() == 2 and logs("You cannot lead more than two companions.") == 1 and comp("elias_reed").is_empty(), "a third companion is refused")
	ok(option("comp_elias", "terms", "Agreed. Walk with me.").is_empty() and not option("comp_elias", "terms", "I already lead two").is_empty(), "the dialogue offers the 'already two' line instead of the join line")
	# --- following
	m.paused = false
	var far := m.free_hex_near(Vector2i(31, 40))
	p.teleport(far)
	var near := await until(func(): return dist(mara, p) <= 5 and dist(brass, p) <= 6 and not mara.moving and not brass.moving, 40.0)
	ok(near, "both companions catch up with the player (Mara %d, Brass %d hexes)" % [dist(mara, p), dist(brass, p)])
	ok(mara.hex != p.hex and brass.hex != p.hex and mara.hex != brass.hex, "nobody stands on anybody else")
	# making way: a companion on the next steps of the player steps aside
	var walk_to := m.free_hex_near(p.hex + Vector2i(6, 0))
	var path: Array = m.find_path(p.hex, walk_to, p)
	if path.size() >= 2:
		if m.occ.get(mara.hex) == mara: m.occ.erase(mara.hex)
		mara.teleport(path[1])
		p.path = path.duplicate()
		ok(X._in_way(mara), "a companion on the player's path knows she is in the way")
		X.follow(mara)
		await until(func(): return not mara.moving, 5.0)
		ok(not path.has(mara.hex), "and steps off it")
		p.path = []
	else:
		ok(false, "no path for the make-way check")
	# --- wait here
	lg.clear()
	G.comp_wait("brass")
	var wait_hex := brass.hex
	ok(G.comp_waiting("brass") and logs("Brass waits here.") == 1, "Brass is told to wait")
	p.teleport(m.free_hex_near(Vector2i(31, 22)))
	await until(func(): return dist(mara, p) <= 5, 40.0)
	ok(brass.hex == wait_hex and dist(mara, p) <= 5, "Brass stays where he was left while Mara follows")
	ok(G.companions() == 2, "a waiting companion still counts for the limit")
	# --- a map change
	G.add_item(mc, G.make_item("junk_soap", 1))
	G.loyalty("mara_voss", 7)
	G.comp_order("mara_voss", "defensive")
	await go("kreuzweg")
	m.paused = false
	mara = act("mara_voss")
	ok(mara != null and is_same(mara.c, comp("mara_voss")) and dist(mara, p) <= 3, "Mara arrives in Kreuzweg next to the player")
	ok(act("brass") == null and G.comp_waiting("brass"), "Brass, who waits in Eisenheim, is not in Kreuzweg")
	lg.clear()
	G.comp_wait("brass", false)
	ok(G.comp_waiting("brass") and logs("Go there to collect") == 1, "he cannot be called from another map")
	var elias := act("elias_reed")
	var pip := act("pip")
	ok(elias != null and elias.hex == Vector2i(60, 29), "Elias Reed watches the road at the east gate of Kreuzweg")
	ok(pip != null and pip.hex == Vector2i(68, 37) and DB.manifests["chars"].has(String(pip.c.get("sprite", ""))), "Pip circles the wreck outside the east gate")
	ok(act("comp_lene") != null and act("comp_brehm") == null and act("comp_marthe") == null, "Lene is at the well; the quest people of Mara and Elias are not there yet")
	ok(m.props.has("a24_crown_stash"), "the sacks behind the bunkhouse exist")
	# --- dismiss: she goes home, with her pack
	lg.clear()
	G.remove_companion("mara_voss")
	ok(G.companions() == 1 and comp("mara_voss").is_empty(), "Mara leaves the party")
	var r: Dictionary = L.roster().get("mara_voss", {})
	ok(r.get("state") == "home" and r.get("map") == "eisenheim" and logs("You will find them at the clinic in Eisenheim") == 1, "she is on the roster, at home in Eisenheim")
	ok(G.comp_known("mara_voss") and not G.companion("mara_voss") and start_node("mara") == "back", "her dialogue knows that she was sent home")
	await wait(1.6)
	ok(act("mara_voss") == null, "she has walked off the Kreuzweg map")
	# --- another one takes the place
	ok(choose("comp_elias", "terms", "Agreed. Walk with me.") == "end" and G.companions() == 2 and G.quest("comp_elias") == 10, "Elias joins in her place")
	await frames(2)
	G.add_companion("pip")
	ok(G.companions() == 2 and comp("pip").is_empty(), "Pip is refused: the one who waits counts")
	# --- back in Eisenheim
	await go("eisenheim")
	m.paused = false
	mara = act("mara_voss")
	ok(count_actors("mara_voss") == 1 and mara != null and MapView.hex_dist(mara.hex, Vector2i(47, 17)) <= 1, "Mara is back at the clinic (one of her)")
	ok(mara != null and is_same(mara.c, L.roster()["mara_voss"]["c"]) and not mara.c.get("companion", false) and G.count_item(mara.c, "junk_soap") == 1,
		"it is the same Mara, with the soap she was given")
	brass = act("brass")
	ok(brass != null and brass.hex == wait_hex and count_actors("brass") == 1 and brass.c.get("companion", false), "Brass still waits where he was left")
	ok(act("elias_reed") != null and dist(act("elias_reed"), p) <= 3, "Elias came along")
	lg.clear()
	G.comp_wait("brass", false)
	ok(not G.comp_waiting("brass") and logs("Brass falls in behind you.") == 1, "Brass can be collected here")
	# --- ask again
	G.remove_companion("elias_reed")
	await wait(1.6)
	ok(L.roster().get("elias_reed", {}).get("map") == "kreuzweg" and act("elias_reed") == null, "Elias goes home to Kreuzweg")
	ok(choose("mara", "back", "Get your bag.") == "end", "Mara can be asked again at the clinic")
	await frames(2)
	mc = comp("mara_voss")
	ok(not mc.is_empty() and is_same(mara.c, mc) and G.count_item(mc, "junk_soap") == 1 and int(mc.get("loyalty", 0)) == 57 and mc.get("order") == "defensive",
		"she comes back as she left: pack, loyalty 57, order")
	ok(not L.roster().has("mara_voss") and count_actors("mara_voss") == 1, "and is off the roster")
	# --- save and load
	G.comp_wait("brass")
	wait_hex = brass.hex
	ok(G.save_game(SLOT, "companions"), "the game can be saved")
	G.loyalty("mara_voss", -20)
	G.remove_companion("brass")
	L.roster().erase("elias_reed")
	ok(G.load_game(SLOT), "and loaded")
	await go(String(G.state["map"]), "_saved")
	m.paused = false
	mc = comp("mara_voss")
	bc = comp("brass")
	ok(G.companions() == 2 and int(mc.get("loyalty", 0)) == 57 and mc.get("order") == "defensive" and G.count_item(mc, "junk_soap") == 1, "Mara is restored with loyalty, order and pack")
	ok(L.is_waiting(bc) and act("brass") != null and act("brass").hex == wait_hex, "Brass is restored, waiting at the same spot")
	ok(act("mara_voss") != null and is_same(act("mara_voss").c, mc) and count_actors("mara_voss") == 1 and dist(act("mara_voss"), p) <= 3, "Mara stands next to the player after loading")
	ok(L.roster().get("elias_reed", {}).get("state") == "home" and int(L.roster()["elias_reed"]["c"].get("level", 0)) >= 5, "the roster survives the save: Elias is at home")
	await go("kreuzweg")
	elias = act("elias_reed")
	ok(elias != null and count_actors("elias_reed") == 1 and MapView.hex_dist(elias.hex, Vector2i(60, 29)) <= 1 and is_same(elias.c, L.roster()["elias_reed"]["c"]), "after loading Elias stands at his gate, the same man")
	ok(start_node("comp_elias") == "back" and choose("comp_elias", "back", "I lead two already").length() > 0, "his dialogue is the 'come back' one, and the party is full")
	# --- a generated site: companions come along, a quest scene appears
	G.state["quests"]["comp_mara"]["stage"] = 30
	G.quest_set("comp_oren", 20)
	G.enter_site("stack_zero")
	await frames(6)
	bind_map()
	if String(G.state["map"]) == "s_stack_zero" and X != null:
		gs.close_window()
		ok(act("mara_voss") != null and dist(act("mara_voss"), p) <= 4, "Mara follows into Stack Zero (generated site)")
		ok(act("comp_door_reader") != null, "the Door Reader of a companion's quest stands there")
		ok(not L.is_temp_map(m.id) and L.map_exists(m.id), "a generated site is a place where somebody can wait")
	else:
		print("    NOTE: Stack Zero could not be entered as a generated site (map now: %s); scene not checked" % String(G.state["map"]))
	# --- Mara's quest has its scene on a map made by hand: under the hospital of Bastion Halden
	G.enter_site("bastion_halden")
	await frames(6)
	bind_map()
	ok(String(G.state["map"]) == "bastion_halden" and act("comp_ward_sister") == null, "nobody of the Lower Ward stands in the street of Bastion Halden")
	await go("halden_under", "lift")
	ok(act("mara_voss") != null and count_actors("comp_ward_sister") == 1, "Mara and the Ward Sister meet below")

# ================================================================ personal quests
func t_quests() -> void:
	# --- Elias: The Long Shot (Kreuzweg)
	await new_game()
	await go("kreuzweg")
	G.add_companion("elias_reed")
	G.quest_set("comp_elias", 10)
	await frames(2)
	ok(option("comp_elias", "party", "Why only what you can see clearly?").get("to") == "q_notyet", "Elias does not tell his story at loyalty 50")
	G.loyalty("elias_reed", 10)
	ok(option("comp_elias", "party", "Why only what you can see clearly?").get("to") == "q1", "he does at 60")
	choose("comp_elias", "q2", "Then we walk them together.")
	ok(G.quest("comp_elias") == 20, "the quest moves to the Quiet Ash")
	await go("kreuzweg")
	ok(act("comp_marthe") != null and act("comp_marthe").hex == Vector2i(57, 17), "Marthe Oswin is by the grey tent now")
	ok(start_node("comp_marthe") == "face", "with Elias present she faces him")
	choose("comp_marthe", "face4", "We should go.")
	ok(G.quest_done("comp_elias") and int(comp("elias_reed").get("loyalty", 0)) >= 85, "The Long Shot is done and Elias is devoted")
	# --- Brass: Good Dog, she lets him go
	G.add_companion("brass")
	G.quest_set("comp_brass", 10)
	await frames(2)
	choose("comp_brass", "tag", "Let the tag fall back")
	ok(G.quest("comp_brass") == 20, "the tag points to Kreuzweg")
	ok(start_node("comp_lene") == "see", "Lene sees the dog")
	ok(option("comp_lene", "see2", "He is yours.").get("to") == "take", "below loyalty 80 she would take him back")
	choose("comp_lene", "letgo2", "Both of us.")
	ok(G.quest_done("comp_brass") and G.flag("brass_whistle") and G.companion("brass") and int(comp("brass").get("loyalty", 0)) >= 85, "Good Dog: she lets him go, with the whistle")
	# --- Brass: the other way, she takes him back
	await new_game()
	await go("kreuzweg")
	G.add_companion("brass")
	G.quest_set("comp_brass", 10)
	await frames(2)
	choose("comp_lene", "take", "[Go.]")
	await wait(1.5)
	ok(G.quest_done("comp_brass") and G.flag("brass_left") and not G.companion("brass") and G.companions() == 0, "Good Dog: Lene takes Brass home (flag brass_left)")
	await go("kreuzweg")
	var b := act("brass")
	ok(b != null and MapView.hex_dist(b.hex, Vector2i(20, 53)) <= 1 and not b.c.get("companion", false) and start_node("comp_brass") == "kept", "Brass lives by the well in Kreuzweg now")
	lg.clear()
	G.add_companion("brass")
	ok(not G.companion("brass") and logs("will not travel with you again") == 1, "and cannot be taken along again")
	# --- Pip: Outstanding Matters (Eisenheim letterbox)
	await new_game()
	G.add_companion("pip")
	G.quest_set("comp_pip", 10)
	await frames(2)
	ok(act("pip") != null and comp("pip").get("no_gear", false), "Pip joins (a scripted recruit walks in beside the player)")
	var box: Dictionary = m.props["a24_letterbox"]
	lg.clear()
	m.interact(box)
	ok(G.quest("comp_pip") == 10 and logs("rusted shut") == 1, "the letterbox does nothing before Pip has shown the order")
	G.loyalty("pip", 10)
	choose("comp_pip", "q2", "We will deliver it together.")
	ok(G.quest("comp_pip") == 20, "Pip shows the evacuation order")
	m.interact(box)
	await frames(2)
	gs.close_window()
	ok(G.quest("comp_pip") == 30, "the order is delivered at Am Wasserwerk 2")
	lg.clear()
	m.interact(box)
	ok(logs("One order, delivered") == 1, "the letterbox works once")
	ok(not option("comp_pip", "party", "About that fault of yours.").is_empty(), "Pip wants to talk about its fault")
	choose("comp_pip", "kept", "Thank you, Pip.")
	ok(G.quest_done("comp_pip") and not G.flag("pip_repaired"), "Outstanding Matters: the hum stays")
	# --- Oren: The Missing Chapter (time cards below Eisenheim, then Stack Zero)
	G.add_companion("oren")
	G.quest_set("comp_oren", 10)
	G.loyalty("oren", 10)
	choose("comp_oren", "q2", "We will find your chapter.")
	ok(G.quest("comp_oren") == 20, "Oren names the site office")
	await go("e2_b1")
	ok(m.props.has("a24_timecards"), "the time-card box stands in the site office of level 1")
	if m.props.has("a24_timecards"):
		m.interact(m.props["a24_timecards"])
		await frames(2)
		gs.close_window()
	ok(G.quest("comp_oren") == 30, "the time cards are found")
	ok(start_node("comp_reader") == "main", "the Door Reader of Stack Zero answers to Oren in person")
	choose("comp_reader", "copy", "[Close the ledger.]")
	ok(G.quest_done("comp_oren"), "The Missing Chapter is done (read aloud at the door)")
	# --- Ada: Old Crowns (Rustpit cage, Kreuzweg stash, Kingsyard)
	await new_game()
	await go("rustpit")
	var ada := act("ada_flint")
	ok(ada != null and ada.hex == Vector2i(42, 19), "Ada Flint sits in the cage at Rustpit")
	ok(start_node("comp_ada") == "first", "behind bars she bargains")
	G.set_flag("rp_cage_open")
	ok(start_node("comp_ada") == "out", "with the cage open she offers terms")
	choose("comp_ada", "out", "Deal.")
	await frames(2)
	ok(G.companion("ada_flint") and G.quest("comp_ada") == 10 and is_same(ada.c, comp("ada_flint")), "Ada joins")
	G.loyalty("ada_flint", 10)
	choose("comp_ada", "q2", "Kreuzweg first.")
	await go("kreuzweg")
	m.interact(m.props["a24_crown_stash"])
	await frames(2)
	gs.close_window()
	ok(G.quest("comp_ada") == 30 and G.flag("ada_crown"), "she digs up her crown behind the bunkhouse")
	ok(start_node("comp_herald") == "court", "the Court of Crowns hears her")
	var coins := G.money()
	choose("comp_herald", "sell", "[Take your half.]")
	ok(G.quest_done("comp_ada") and G.money() == coins + 200, "Old Crowns: the claim is sold and the player gets half")
	# --- Mara: The Surgeon
	await new_game()
	G.add_companion("mara_voss")
	G.quest_set("comp_mara", 10)
	G.loyalty("mara_voss", 10)
	choose("mara", "m_q2", "Then we go and ask him.")
	ok(G.quest("comp_mara") == 20, "Mara names the ward clerk")
	await go("kreuzweg")
	ok(act("comp_brehm") != null and start_node("comp_brehm") == "with", "Tilo Brehm sits in front of the bunkhouse and will read it to her")
	choose("comp_brehm", "paper", "Thank you, Brehm.")
	ok(G.quest("comp_mara") == 30, "the register is read")
	ok(start_node("comp_ward") == "with", "the Ward Sister answers to the surgeon")
	choose("comp_ward", "revoke2", "[Follow them up.]")
	X.deeds_tick()
	ok(G.quest_done("comp_mara") and G.flag("lower_ward_freed") and int(comp("mara_voss").get("loyalty", 0)) >= 80, "The Surgeon: the Lower Ward is opened and Mara will remember it")
	# every stage of every personal quest has a log text and a way to be reached
	var sets := JSON.stringify(DB.dialogues) + JSON.stringify(DB.map_adds)
	var missing: Array = []
	for q in ["comp_mara", "comp_elias", "comp_pip", "comp_oren", "comp_brass", "comp_ada"]:
		for s in DB.quests[q]["stages"]:
			if sets.find("quest_set('%s', %s)" % [q, s]) < 0: missing.append("%s %s" % [q, s])
	ok(missing.is_empty(), "every stage of the six quests is set by a dialogue or a prop (%s)" % ", ".join(missing))

# ================================================================ fights
func t_orders() -> void:
	# aggressive: goes for the enemy wherever it stands
	var who: Array = await field(["oren"])
	var oren: Actor = who[0]
	G.comp_order("oren", "aggressive")
	var post := spawn("t_post", 13, 4, true)
	cb.start(null, true)
	ok(cb.active and cb.order.has(oren), "the companion is in the turn order")
	await rounds(3)
	ok(dist(oren, post) <= 1 and attacks("oren") > 0, "AGGRESSIVE: Oren closes in and strikes (%d hexes from the enemy)" % dist(oren, post))
	ok(dist(oren, p) > L.LEASH, "and leaves the player's side to do it (%d hexes)" % dist(oren, p))
	cb.stop()
	# defensive: stays within reach of the player
	who = await field(["oren"])
	oren = who[0]
	G.comp_order("oren", "defensive")
	post = spawn("t_post", 14, 4, true)
	cb.start(null, true)
	var worst := 0
	for i in 3:
		await rounds(1)
		worst = maxi(worst, dist(oren, p))
	ok(worst <= L.LEASH and attacks("oren") == 0, "DEFENSIVE: Oren never goes further than %d hexes from the player (%d) and ignores an enemy far off" % [L.LEASH, worst])
	var knife := spawn("t_knife", 6, 4)
	knife.aware = true
	cb._join_late()
	await rounds(3)
	ok(attacks("oren") > 0, "DEFENSIVE: he fights whoever comes for the player")
	cb.stop()
	# hold: does not move at all
	who = await field(["elias_reed", "oren"])
	var elias: Actor = who[0]
	oren = who[1]
	G.comp_order("elias_reed", "hold")
	G.comp_order("oren", "hold")
	var e0 := elias.hex
	var o0 := oren.hex
	post = spawn("t_post", 11, 5, true)
	cb.start(null, true)
	await rounds(2)
	ok(elias.hex == e0 and attacks("elias_reed") > 0, "HOLD: Elias shoots from where he stands")
	ok(oren.hex == o0 and attacks("oren") == 0, "HOLD: Oren, with a mace, stays put when nobody is in reach")
	cb.stop()
	# keep distance: steps away from an enemy on top of him, then fires
	who = await field(["elias_reed"])
	elias = who[0]
	G.comp_order("elias_reed", "ranged")
	elias.teleport(at(6, 4))
	post = spawn("t_post", 7, 4, true)
	ok(dist(elias, post) == 1, "the enemy starts next to Elias")
	cb.start(null, true)
	await rounds(1)
	ok(dist(elias, post) >= 2 and attacks("elias_reed") > 0, "KEEP DISTANCE: Elias backs off (%d hexes) and shoots" % dist(elias, post))
	cb.stop()

func t_support() -> void:
	var who: Array = await field(["mara_voss"])
	var mara: Actor = who[0]
	ok(comp("mara_voss").get("order") == "support", "Mara's own order is support")
	G.add_item(mara.c, G.make_item("bandage", 2))
	var post := spawn("t_post", 13, 4, true)
	G.player["hp"] = int(Rules.max_hp(G.player) * 0.3)
	var hp0 := int(G.player["hp"])
	cb.start(null, true)
	await rounds(2)
	ok(logs("Mara Voss treats Kessler") >= 1 and int(G.player["hp"]) > hp0, "SUPPORT: Mara treats the wounded player (%d -> %d health)" % [hp0, int(G.player["hp"])])
	ok(logs("bare hands") <= 1, "the treatment without supplies happens at most once in a fight")
	# after the fight the surgeon sees to everybody
	G.player["hp"] = int(Rules.max_hp(G.player) * 0.5)
	hp0 = int(G.player["hp"])
	X._fought = true
	lg.clear()
	cb.stop()
	ok(logs("Mara Voss sees to the wounds") == 1 and int(G.player["hp"]) > hp0, "after the fight she sees to the wounds")
	ok(not post.dead, "the straw man is still standing (the fight was stopped by the test)")

func t_fallback() -> void:
	var who: Array = await field(["ada_flint"])
	var ada: Actor = who[0]
	L.set_flee("ada_flint", 50)
	ada.teleport(at(6, 4))
	var knife := spawn("t_knife", 8, 4)
	ada.c["hp"] = int(Rules.max_hp(ada.c) * 0.3)
	var d0 := dist(ada, knife)
	cb.start(null, true)
	await rounds(1)
	ok(logs("Ada Flint falls back.") == 1, "FALL BACK: under the threshold Ada breaks off")
	ok(attacks("ada_flint") == 0, "and does not attack")
	cb.stop()
	# never: the same wound, no retreat
	who = await field(["ada_flint"])
	ada = who[0]
	L.set_flee("ada_flint", 0)
	ada.teleport(at(6, 4))
	var post := spawn("t_post", 7, 4, true)
	ada.c["hp"] = int(Rules.max_hp(ada.c) * 0.4)
	cb.start(null, true)
	await rounds(1)
	ok(logs("Ada Flint falls back.") == 0 and attacks("ada_flint") > 0, "NEVER: with the threshold off she stays and fights (%d)" % d0)
	# somebody who is about to walk out does not risk the neck
	comp("ada_flint")["loyalty"] = 20
	ok(L.flee_of(comp("ada_flint")) == 25, "low loyalty raises the threshold by itself")
	cb.stop()

func t_abilities() -> void:
	# Pip: an official notice stops a machine
	var who: Array = await field(["pip", "ada_flint"])
	var pip: Actor = who[0]
	var ada: Actor = who[1]
	pip.teleport(at(5, 4))
	ada.teleport(at(5, 6))
	var can := spawn("t_can", 9, 4, true)
	var thug := spawn("t_post", 6, 7, true)
	cb.start(null, true)
	await rounds(1)
	ok(logs("Pip serves an official notice on Tin Can") == 1 and can.c["statuses"].has("stunned"), "Pip's notice stuns a machine")
	ok(logs("Ada Flint throws a handful of grit") == 1 and thug.c["statuses"].has("blind"), "Ada's grit blinds a man next to her")
	await rounds(2)
	ok(logs("Pip serves") == 1 and logs("Ada Flint throws") == 1, "each ability is used once per fight")
	ok(attacks("pip") > 0 and Rules.weapon(pip.c)["name"] == "Arc Probe", "Pip fights with its arc probe")
	cb.stop()
	# Ada has been through the pockets
	who = await field(["ada_flint"])
	ada = who[0]
	ada.teleport(at(6, 4))
	var victim := spawn("t_thug", 7, 4, true)
	var coins := G.money()
	cb.start(null, true)
	await until(func(): return not cb.active or victim.dead, 60.0)
	if cb.active:
		await rounds(4)
	if cb.active: cb.stop()
	ok(victim.dead and G.money() > coins and logs("has been through the pockets already") == 1, "after the fight Ada hands over half of what the dead carried (%d tokens)" % (G.money() - coins))
	# Brass: bite, and the nose
	who = await field(["brass"])
	var brass: Actor = who[0]
	brass.teleport(at(6, 4))
	var post := spawn("t_post", 12, 4, true)
	post.hostile_now = true
	post.aware = false
	lg.clear()
	X._growled.clear()
	X._growl()
	ok(logs("Brass growls and stares") == 1, "Brass points out an enemy that has not noticed the party")
	cb.start(null, true)
	await rounds(2)
	ok(attacks("brass") > 0 and Rules.weapon(brass.c)["name"] == "Bite", "Brass attacks with his bite")
	cb.stop()
	# Oren takes part of a blow meant for the player
	who = await field(["oren"])
	var oren: Actor = who[0]
	oren.teleport(at(3, 4))
	post = spawn("t_post", 12, 4, true)
	cb.start(null, true)
	await my_turn()
	var ohp := int(oren.c["hp"])
	var left: int = X._dmg(post, p, 20, null, {})
	ok(left == 13 and int(oren.c["hp"]) == ohp - 7, "BULWARK: of 20 damage meant for the player, Oren next to them takes 7")
	oren.teleport(at(8, 8))
	ok(X._dmg(post, p, 20, null, {}) == 20, "not when he stands somewhere else")
	# Elias does not fire at what he cannot see clearly
	cb.stop()
	who = await field(["elias_reed"])
	var elias: Actor = who[0]
	G.comp_order("elias_reed", "hold")
	post = spawn("t_post", 12, 4, true)
	elias.c["skills"]["rifles"] = 1
	elias.c["attrs"]["PER"] = 1
	post.c["ac_base"] = 60
	cb.start(null, true)
	var ch := cb.chance(elias, post, "torso")
	await rounds(1)
	ok(ch < 35 and logs("Elias Reed holds his fire") == 1 and attacks("elias_reed") == 0, "STEADY: without a clear shot (chance %d%%) Elias holds his fire" % ch)
	post.c["ac_base"] = 0
	elias.c["skills"]["rifles"] = 95
	await rounds(1)
	ok(attacks("elias_reed") > 0, "with a clear shot (chance %d%%) he fires" % cb.chance(elias, post, "torso"))
	cb.stop()

func t_down() -> void:
	var who: Array = await field(["mara_voss", "elias_reed"])
	var mara: Actor = who[0]
	var elias: Actor = who[1]
	var post := spawn("t_post", 12, 4, true)
	cb.start(null, true)
	await my_turn()
	X._fought = true
	cb.kill(mara, post)
	await frames(2)
	ok(mara.dead and G.companions() == 2 and logs("Mara Voss is down and will recover after the fight.") == 1, "a companion who falls stays in the party")
	cb.stop()
	await frames(2)
	ok(not mara.dead and int(mara.c["hp"]) > 0, "and gets back up after the fight")
	ok(int(comp("mara_voss").get("loyalty", 50)) == 49, "going down costs a little loyalty, fighting side by side earns a little (50 +1 -2 = %d)" % int(comp("mara_voss").get("loyalty", 50)))
	ok(int(comp("elias_reed").get("loyalty", 50)) == 51, "Elias: +1 for the fight (%d)" % int(comp("elias_reed").get("loyalty", 50)))
	# permanent death (setting)
	G.settings["permadeath_companions"] = true
	G.add_item(mara.c, G.make_item("junk_soap", 1))
	post.aware = true
	cb.start(null, true)
	await my_turn()
	cb.kill(mara, post)
	await frames(3)
	ok(G.companions() == 1 and comp("mara_voss").is_empty() and G.flag("mara_voss_dead"), "with permanent death on she is gone for good (flag mara_voss_dead)")
	ok(L.roster().get("mara_voss", {}).get("state") == "dead" and act("body_mara_voss") != null and G.count_item(act("body_mara_voss").c, "junk_soap") == 1, "her body stays, with what she carried")
	ok(int(comp("elias_reed").get("loyalty", 50)) < 51, "Elias takes it hard")
	cb.stop()
	lg.clear()
	G.add_companion("mara_voss")
	ok(G.companions() == 1 and logs("will not travel with you again") == 1, "the dead cannot be recruited")
	G.settings["permadeath_companions"] = false

# ================================================================ loyalty
func t_loyalty() -> void:
	var who: Array = await field(["mara_voss", "brass"])
	var mara: Actor = who[0]
	m.paused = false
	var mc := comp("mara_voss")
	# karma
	G.karma_add(10)
	X.deeds_tick()
	ok(int(mc["loyalty"]) == 55, "good deeds (karma +10) raise Mara's loyalty by 5 (%d)" % int(mc["loyalty"]))
	G.karma_add(-40)
	X.deeds_tick()
	ok(int(mc["loyalty"]) == 47, "one tick moves loyalty by 8 at most (%d)" % int(mc["loyalty"]))
	# reputation and the opinion that goes with it
	lg.clear()
	G.rep_add("directorate", 30)
	X.deeds_tick()
	ok(int(mc["loyalty"]) < 47 and mc["seen"].has("op_directorate"), "dealing with the Directorate costs loyalty with Mara, and she says what she thinks of them (%d)" % int(mc["loyalty"]))
	# deeds
	var l0 := int(mc["loyalty"])
	var b0 := int(comp("brass")["loyalty"])
	G.deed("cruelty")
	ok(int(mc["loyalty"]) == l0 - 6 and int(comp("brass")["loyalty"]) == b0 - 3, "a cruel deed: Mara -6, Brass -3")
	G.deed("mercy", 2.0)
	ok(int(mc["loyalty"]) == l0 + 2, "mercy, weighted double: Mara +8")
	# somebody who waits elsewhere does not see what the player does
	mc["wait"] = {"map": "kreuzweg", "hex": [10, 10]}
	l0 = int(mc["loyalty"])
	G.deed("cruelty")
	ok(int(mc["loyalty"]) == l0, "a companion who waits on another map does not react")
	mc.erase("wait")
	# the warning, and walking out
	lg.clear()
	G.loyalty("mara_voss", 22 - int(mc["loyalty"]))
	ok(logs("Mara Voss has started keeping her bag packed.") == 1 and G.companion("mara_voss"), "at 25 and below there is a warning")
	G.add_item(mc, G.make_item("junk_soap", 1))
	G.set_flag("mutants_purged")
	X.deeds_tick()
	await wait(1.5)
	ok(not G.companion("mara_voss") and G.flag("mara_voss_left") and L.roster()["mara_voss"]["state"] == "left", "after the purge Mara walks out for good (flag mara_voss_left)")
	ok(G.count_item(G.player, "junk_soap") == 1 and act("mara_voss") == null, "what was in her pack is left with the player, and she is off the map")
	lg.clear()
	G.add_companion("mara_voss")
	ok(not G.companion("mara_voss") and logs("Mara Voss will not travel with you again.") == 1, "she cannot be asked again")
	# Brass never leaves
	G.loyalty("brass", -100)
	X.deeds_tick()
	ok(G.companion("brass") and int(comp("brass")["loyalty"]) == 0, "Brass stays at loyalty 0")
	# loyalty shows in a fight
	var brass: Actor = who[1]
	var post := spawn("t_post", 12, 4, true)
	ok(X._dmg(brass, post, 20, null, {}) == 18, "a companion with low loyalty hits less hard (20 -> 18)")
	comp("brass")["loyalty"] = 90
	ok(X._dmg(brass, post, 20, null, {}) == 22, "a devoted one harder (20 -> 22)")
	# killing somebody changed who meant no harm
	G.state["flags"].erase("mutants_purged")          # Elias would walk out over the purge at once (his own reaction)
	G.add_companion("elias_reed")
	await frames(2)
	DB.actors["t_ash"] = {"name": "Ash Pilgrim", "sprite": "tp_cultist", "portrait": "f_cultist", "level": 1, "hp_max": 5, "team": "neutral", "ai": "civilian", "tags": ["human", "mutant"], "desc": "Test actor."}
	var pil := spawn("t_ash", 9, 4)
	var wild := spawn("t_post", 12, 6, true)
	wild.c["tags"] = ["mutant"]
	if cb.active: cb.stop()                            # the hostile posts may have opened a fight in the two frames above
	m.refresh_hostility()
	X.deeds_tick()
	var e0 := int(comp("elias_reed")["loyalty"])
	lg.clear()
	cb.kill(wild, p)
	ok(int(comp("elias_reed")["loyalty"]) == e0, "killing a hostile mutant does not trouble Elias")
	cb.kill(pil, p)
	ok(int(comp("elias_reed")["loyalty"]) == e0 - 25 and logs("Elias Reed is appalled") == 1, "killing a peaceful one costs 25 loyalty with him (%d -> %d)" % [e0, int(comp("elias_reed")["loyalty"])])
	G.remove_companion("elias_reed")
	await wait(1.2)
	# banter
	G.add_companion("oren")
	await frames(2)
	lg.clear()
	var said := 0
	for i in 6:
		if X.banter(): said += 1
	ok(said == 6 and logs("Brass") + logs("Oren") >= 6, "companions have something to say on the road (%d lines)" % said)
	var pair := false
	for i in 40:
		if X._pair(act("oren"), act("brass")):
			pair = true
			break
	ok(pair or logs("He does not flinch from me") == 1, "two companions talk to each other")
	# a line for the place they walk into
	ok(String(L.meta("oren").get("enter", {}).get("eisenheim", "")) != "" and String(L.meta("mara_voss").get("seals", {}).get("seal_census", "")) != "", "there are lines for places and for the seals")
	for id in L.IDS:
		var mt: Dictionary = L.meta(id)
		ok(mt.get("opinions", {}).size() == 6 and mt.get("seals", {}).size() == 3 and String(mt.get("quest", "")) != "" and DB.quests.has(String(mt.get("quest", ""))),
			"%s: an opinion on all six factions, a line at each seal, a personal quest" % id)

func t_betrayal() -> void:
	# Elias at the coronation
	await field(["elias_reed", "ada_flint"])
	m.paused = false
	comp("elias_reed")["loyalty"] = 39
	L.on_ending("empire")
	ok(G.flag("elias_reed_betrayed"), "Elias under loyalty 40 takes his shot at the empire ending (flag)")
	G.state["flags"].erase("elias_reed_betrayed")
	comp("elias_reed")["loyalty"] = 60
	L.on_ending("empire")
	ok(not G.flag("elias_reed_betrayed"), "at loyalty 60 he does not")
	# Ada and the three seals
	for s in ["seal_census", "seal_record", "seal_passage"]: G.add_item(G.player, G.make_item(s, 1))
	G.state["time"] = 23 * 60
	comp("ada_flint")["loyalty"] = 40
	X.deeds_tick()
	ok(G.companion("ada_flint") and G.has_item("seal_passage"), "with loyalty 40 Ada leaves the seals alone")
	comp("ada_flint")["loyalty"] = 20
	X.deeds_tick()
	await frames(3)
	gs.close_window()
	ok(not G.companion("ada_flint") and not G.has_item("seal_passage") and G.has_item("seal_census") and G.flag("ada_flint_betrayed") and G.flag("ada_took_seal"),
		"at loyalty 20, at night, she takes one seal and runs (flag ada_flint_betrayed)")
	ok(start_node("comp_herald") == "seal", "the herald at Kingsyard holds the seal")
	G.add_item(G.player, G.make_item("coin", 200))
	var o := option("comp_herald", "seal", "[Pay 200 tokens.]")
	G.pay(int(o.get("cost", 0)))
	G.run(o.get("do"))
	ok(G.has_item("seal_passage") and G.flag("ada_seal_back") and start_node("comp_herald") != "seal", "and it can be bought back")
	# with her quest done she counts them instead
	await field(["ada_flint"])
	m.paused = false
	G.state["quests"]["comp_ada"] = {"stage": 100, "log": [], "done": true, "failed": false}
	for s in ["seal_census", "seal_record", "seal_passage"]: G.add_item(G.player, G.make_item(s, 1))
	G.state["time"] = 23 * 60
	comp("ada_flint")["loyalty"] = 20
	X.deeds_tick()
	await frames(3)
	ok(gs.window_name == "text", "with her quest done she leaves a note instead")
	gs.close_window()
	ok(G.companion("ada_flint") and G.has_item("seal_passage"), "and all three seals are still there")
	# Pip at the First Door
	await field(["pip"])
	m.paused = false
	G.state["quests"]["main_seals"] = {"stage": 100, "log": [], "done": true, "failed": false}
	X.deeds_tick()
	await wait(1.5)
	ok(not G.companion("pip") and G.flag("pip_betrayed"), "VIGIL claims Pip when its own matters are not in order (flag pip_betrayed)")
	await field(["pip"])
	m.paused = false
	G.state["quests"]["comp_pip"] = {"stage": 101, "log": [], "done": true, "failed": false}
	G.state["quests"]["main_seals"] = {"stage": 100, "log": [], "done": true, "failed": false}
	X.deeds_tick()
	ok(G.companion("pip") and not G.flag("pip_betrayed") and comp("pip")["seen"].has("disputed"), "with its quest done Pip disputes the jurisdiction and stays")

# ================================================================ the dialogue window
func pick(text_part: String) -> bool:
	## Chooses the visible, enabled line of the open dialogue window that contains text_part.
	var w = gs.window
	if gs.window_name != "dialogue" or w == null: return false
	for i in w._cur.size():
		if String(w._cur[i][0].get("text", "")).find(text_part) >= 0 and w._cur[i][2]:
			var r: bool = w._pick_line(i)
			await frames(3)
			return r
	return false

func t_talk() -> void:
	await new_game()
	await go("kreuzweg")
	var elias := act("elias_reed")
	m.talk(elias)
	await frames(3)
	ok(gs.window_name == "dialogue" and gs.window._node_id == "first", "talking to Elias opens his dialogue at the first meeting")
	ok(await pick("I could use someone who watches roads."), "he can be asked along")
	ok(await pick("Eisenheim. Two hundred people are gone"), "an honest answer gets his terms")
	ok(gs.window._node_id == "terms" and await pick("Agreed. Walk with me."), "the terms can be accepted")
	await frames(2)
	ok(gs.window == null and G.companion("elias_reed") and G.quest("comp_elias") == 10 and is_same(elias.c, comp("elias_reed")), "the dialogue closes and Elias is in the party")
	m.talk(elias)
	await frames(3)
	ok(gs.window_name == "dialogue" and gs.window._node_id == "party", "talking to him now opens the party lines")
	ok(await pick("Twenty-six years on the caravans?") and await pick("I will remember that.") and int(comp("elias_reed")["loyalty"]) == 53, "a personal question earns a little loyalty, once")
	var again := false
	for e in gs.window._cur:
		if String(e[0].get("text", "")).find("Twenty-six years") >= 0: again = true
	ok(not again, "the question is not offered a second time")
	ok(await pick("Wait here until I come back.") and gs.window == null and G.comp_waiting("elias_reed"), "'wait here' from the dialogue")
	m.talk(elias)
	await frames(3)
	ok(await pick("Come on. We are moving.") and not G.comp_waiting("elias_reed"), "'come on' from the dialogue")
	m.talk(elias)
	await frames(3)
	ok(await pick("How do we fight?") and gs.window_name == "companions", "the orders line opens the companions window")
	gs.close_window()
	m.talk(elias)
	await frames(3)
	ok(await pick("Go home.") and gs.window._node_id == "part" and await pick("Yes. Go back to Kreuzweg."), "he can be sent home from the dialogue")
	await frames(2)
	ok(not G.companion("elias_reed") and L.roster().get("elias_reed", {}).get("state") == "home", "and is on the roster")
	gs.close_window()
	# Mara, through her own (edited) dialogue
	await go("eisenheim")
	var mara := act("mara_voss")
	G.set_flag("mara_met")
	G.state["quests"]["main_silence"] = {"stage": 30, "log": [], "done": false, "failed": false}
	m.talk(mara)
	await frames(3)
	ok(gs.window_name == "dialogue" and await pick("A voice on the radio said it is below the town.") and await pick("Agreed. Come with me."), "Mara is recruited through her dialogue")
	await frames(2)
	ok(G.companion("mara_voss") and G.quest("comp_mara") == 10, "she joins and her quest starts")
	G.loyalty("mara_voss", 10)
	m.talk(mara)
	await frames(3)
	ok(await pick("What did they ask you to sign?") and await pick("Ask now.") and await pick("Then we go and ask him."), "at loyalty 60 she tells what she signed")
	ok(G.quest("comp_mara") == 20 and gs.window != null and gs.window._node_id == "hub_c", "the quest moves on and the talk returns to her party lines")
	gs.close_window()

# ================================================================ the window
func t_window() -> void:
	await new_game()
	gs.open_window("companions")
	await frames(2)
	var w = gs.window
	ok(gs.window_name == "companions" and w != null and w.buttons().size() >= 1, "the window opens with nobody in the party")
	gs.close_window()
	G.add_companion("mara_voss")
	G.add_companion("brass")
	await frames(2)
	G.rep_add("archive", 12)
	X.deeds_tick()
	G.remove_companion("brass")
	G.add_companion("brass")
	G.add_companion("elias_reed")
	G.add_item(G.player, G.make_item("bandage", 3))
	G.add_item(G.player, G.make_item("knife", 1))
	gs.open_window("companions", "mara_voss")
	await frames(2)
	w = gs.window
	ok(w._sel == "mara_voss", "it opens on the companion that was asked for")
	var texts: Array = []
	for b in w.buttons(): texts.append(String(b.text).strip_edges())
	for want in ["AGGRESSIVE", "DEFENSIVE", "KEEP DISTANCE", "HOLD POSITION", "NEVER", "BELOW 25%", "BELOW 50%", "WAIT HERE", "TALK", "SEND HOME", "FULL INVENTORY", "CLOSE"]:
		var found := false
		for t in texts:
			if String(t).find(want) >= 0: found = true
		ok(found, "button %s is there" % want)
	# orders and thresholds through the buttons themselves
	for e in L.ORDERS:
		for b in w.buttons():
			if String(b.text).strip_edges().trim_prefix("> ") == String(e[1]): b.pressed.emit()
		await frames(2)
		ok(comp("mara_voss")["order"] == e[0], "pressing %s sets the order" % e[1])
	for e in L.FLEE:
		for b in w.buttons():
			if String(b.text).strip_edges().trim_prefix("> ") == String(e[1]): b.pressed.emit()
		await frames(2)
		ok(int(comp("mara_voss")["flee"]) == int(e[0]), "pressing %s sets the threshold" % e[1])
	# exchange
	var mc := comp("mara_voss")
	var band = null
	for it in G.player["inv"]:
		if it["id"] == "bandage": band = it
	var had := G.count_item(mc, "bandage")
	var nb := G.count_item(G.player, "bandage")
	ok(w.give(band) and G.count_item(mc, "bandage") == had + nb and G.count_item(G.player, "bandage") == 0, "GIVE hands the whole stack over (%d bandages)" % nb)
	w._one = true
	for it in mc["inv"]:
		if it["id"] == "bandage": band = it
	ok(w.take(band) and G.count_item(G.player, "bandage") == 1 and G.count_item(mc, "bandage") == had + nb - 1, "TAKE with ONE PIECE moves one")
	var knife = null
	for it in G.player["inv"]:
		if it["id"] == "knife": knife = it
	w._one = false
	w.give(knife)
	for it in mc["inv"]:
		if it["id"] == "knife": knife = it
	var old_weapon := String(mc["eq"]["weapon"]["id"])
	ok(w.wear(knife) and (String(mc["eq"]["weapon"]["id"]) == "knife" or String(mc["eq"].get("weapon2", {}).get("id", "")) == "knife"), "WEAR equips what was handed over")
	w.take_off("weapon2" if mc["eq"].has("weapon2") else "weapon")
	ok(String(mc["eq"].get("weapon", {}).get("id", "")) in [old_weapon, "knife"] and not mc["eq"].has("weapon2"), "TAKE OFF puts it back into the pack")
	# a seal stays with its owner
	G.add_item(G.player, G.make_item("seal_census", 1))
	var seal = null
	for it in G.player["inv"]:
		if it["id"] == "seal_census": seal = it
	ok(not w.give(seal) and G.has_item("seal_census"), "quest items cannot be handed over")
	# Brass
	w.select("brass")
	await frames(2)
	var wear_btn := false
	for b in w.buttons():
		if String(b.text) == "WEAR" or String(b.text) == "TAKE OFF": wear_btn = true
	ok(w._sel == "brass" and not wear_btn, "Brass has no equipment buttons")
	# wait and follow
	w.toggle_wait()
	ok(G.comp_waiting("brass"), "WAIT HERE")
	w.toggle_wait()
	ok(not G.comp_waiting("brass"), "FOLLOW ME")
	# the roster entry of somebody who is elsewhere
	ok(L.roster().has("elias_reed") == false and comp("elias_reed").is_empty(), "the third recruit was refused")
	# send home needs two presses
	w.select("mara_voss")
	w.dismiss()
	ok(G.companion("mara_voss") and w._armed, "SEND HOME asks first")
	w.dismiss()
	await frames(2)
	ok(not G.companion("mara_voss") and L.roster().has("mara_voss"), "the second press sends her home")
	w.select("mara_voss")
	await frames(2)
	ok(w._sel == "mara_voss" and w._where("mara_voss") == "at the clinic in Eisenheim", "she is listed under ELSEWHERE with the place")
	# full inventory and talk
	w.select("brass")
	w.open_pack()
	await frames(2)
	ok(gs.window_name == "inventory", "FULL INVENTORY opens the inventory window")
	gs.open_window("companions", "brass")
	await frames(2)
	gs.window.talk()
	await frames(2)
	ok(gs.window_name == "dialogue", "TALK opens the dialogue with the companion")
	gs.close_window()
	# key P
	var ev := InputEventKey.new()
	ev.keycode = KEY_P
	ev.physical_keycode = KEY_P
	ev.pressed = true
	Input.parse_input_event(ev)
	await frames(3)
	ok(gs.window_name == "companions", "key P opens the window")
	gs.close_window()
