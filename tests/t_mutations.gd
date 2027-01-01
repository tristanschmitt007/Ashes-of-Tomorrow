extends Node
## Mutation system tests (agent A08, headless):
##   timeout 400 godot --headless --path . -- --test=t_mutations [--only=name,name] [--speed=8]
## System scenarios (data, slots, stability, growth, offers, removal, windows, HUD bar) and one scenario per mutation
## that checks its advantage and its drawback in play. Screenshots: --shots=1 --out=/tmp/a08/shot (xvfb, tools/shot.sh).
var main
var gs: GameScreen
var m: MapView
var c: Combat
var p: Actor
var M = null                            # G.Mut (rule module)
var bar = null                          # HUD runtime (ability bar)
var lg: Array = []
var fails: Array = []
var checks := 0
var B := Vector2i.ZERO                  # top-left of the open field (15 x 9)
var _touched: Array = []                # [tile, coverg, blocked, floor] to restore
var _props: Array = []
var _human := "tp_raider"

const IDS := ["ironhide", "hollow_bones", "tendon_coil", "siege_muscles", "nightglass_eyes", "echo_sense", "scent_reader", "future_twitch",
	"gill_lungs", "filter_blood", "sump_gut", "sunskin", "cold_heart", "rapid_knit", "spare_heart", "scar_memory", "bone_bloom", "arc_nerves", "static_veil",
	"living_battery", "magnetic_grip", "choir_link", "borrowed_voice", "shared_pain", "quiet_mind"]
const ACTIVE := ["tendon_coil", "arc_nerves", "magnetic_grip", "echo_sense", "scent_reader", "future_twitch", "living_battery", "borrowed_voice", "choir_link", "gill_lungs", "sump_gut"]
const TESTS := ["data", "slots", "stability", "growth", "offer", "removal", "window", "hud", "reaction",
	"ironhide", "hollow_bones", "tendon_coil", "siege_muscles", "nightglass_eyes", "echo_sense", "scent_reader", "future_twitch",
	"gill_lungs", "filter_blood", "sump_gut", "sunskin", "cold_heart", "rapid_knit", "spare_heart", "scar_memory", "bone_bloom", "arc_nerves",
	"static_veil", "living_battery", "magnetic_grip", "choir_link", "borrowed_voice", "shared_pain", "quiet_mind"]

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

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func until(cond: Callable, max_s := 30.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func my_turn(max_s := 90.0) -> bool:
	return await until(func(): return not c.active or (c.player_turn and not c.busy), max_s)

func pass_turn() -> void:
	c.end_turn()
	await get_tree().process_frame
	await my_turn()

func at(x: int, y: int) -> Vector2i:
	return B + Vector2i(x, y)

func spawn(tpl: String, x: int, y: int, team := "") -> Actor:
	G.spawn(tpl, B.x + x, B.y + y, team)
	return m.actors[-1]

func pm(extra := {}) -> void:
	var d := {"max_hp": 500}
	d.merge(extra, true)
	G.player["mods"] = d

func mut(id: String, lvl := 1, spec := "") -> void:
	G.player["muts"][id] = {"lvl": lvl, "active": true, "spec": spec, "xp": 0}
	M.refresh(G.player)
	G.changed.emit()

func st(id: String) -> Dictionary:
	return G.player["muts"].get(id, {})

func ready_ability(id: String) -> void:
	st(id)["cd"] = 0
	p.c["ap"] = 30

func touch(t: Vector2i) -> void:
	_touched.append([t, m.coverg[m.ti(t)], m.blocked[m.ti(t)], m.floor_type[m.ti(t)]])

func block_tile(t: Vector2i) -> void:
	touch(t)
	m.set_blocked(t, true)

func water_tile(t: Vector2i) -> void:
	touch(t)
	m.floor_type[m.ti(t)] = "water"
	m.set_blocked(t, true)

func add_prop(id: String, x: int, y: int, extra: Dictionary) -> Dictionary:
	var kind := "crate"
	if not DB.manifests["props"].has(kind): kind = String(DB.manifests["props"].keys()[0])
	var pd := {"id": id, "prop": kind, "x": B.x + x, "y": B.y + y, "name": "Test Device"}
	pd.merge(extra, true)
	m._add_prop(pd)
	_props.append(id)
	return m.props[id]

func give(id: String, n := 1) -> void:
	G.add_item(G.player, G.make_item(id, n))

func inst_of(id: String):
	for it in G.player["inv"]:
		if it.get("id", "") == id: return it
	return null

func _defs() -> void:
	if DB.tex("chars/tp_raider.png") == null: _human = "tp_mara"
	var base := {"sprite": _human, "portrait": "m_raider", "level": 1, "attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1}, "team": "hostile", "tags": ["human"], "desc": "Test actor."}
	var defs := {
		"tm_dummy": {"name": "Straw Man", "hp_max": 3000, "ac_base": 0, "skills": {"unarmed": 1, "melee": 1}, "morale": 100, "flags": ["fearless"], "xp": 10},
		"tm_gunner": {"name": "Gunner", "hp_max": 300, "skills": {"pistols": 90, "unarmed": 30}, "eq": {"weapon": "pistol_9mm"}, "inv": [["ammo_9mm", 24]], "flags": ["fearless"], "xp": 30},
		"tm_brawler": {"name": "Knife Man", "hp_max": 300, "skills": {"melee": 200, "unarmed": 30}, "eq": {"weapon": "knife"}, "flags": ["fearless"], "xp": 30},
		"tm_bot": {"name": "Tin Can", "hp_max": 400, "ac_base": 0, "skills": {"unarmed": 1}, "tags": ["robot"], "flags": ["mechanical", "fearless"], "team": "machines", "xp": 20},
		"tm_beast": {"name": "Ash Dog", "hp_max": 300, "ac_base": 0, "skills": {"unarmed": 1}, "tags": ["animal"], "flags": ["fearless"], "team": "beasts", "xp": 20},
		"tm_ganger": {"name": "Ganger", "hp_max": 300, "skills": {"unarmed": 1}, "team": "tm_gang", "flags": ["fearless"], "xp": 5},
	}
	for id in defs:
		var d: Dictionary = base.duplicate(true)
		d.merge(defs[id], true)
		DB.actors[id] = d

func _find_open(wd: int, ht: int) -> Vector2i:
	var rects: Array = []
	for k in ["zones", "triggers", "exits"]:
		for z in m.def.get(k, []):
			rects.append(Rect2i(int(z["x"]) - 1, int(z["y"]) - 1, int(z.get("w", 1)) + 2, int(z.get("h", 1)) + 2))
	for y in range(2, m.h - ht - 2, 2):
		for x in range(2, m.w - wd - 2):
			var area := Rect2i(x, y, wd, ht)
			var good := true
			for r in rects:
				if (r as Rect2i).intersects(area):
					good = false
					break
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

func _reset() -> void:
	if c.active: c.stop()
	gs.close_window()
	m.paused = true
	await wait(1.0)
	if c.active: c.stop()
	c.busy = false
	c.focus_running = false
	c.nonlethal = false
	c.turn_limit = 20.0
	m.paused = true
	bar.cancel_target()
	bar._offers.clear()
	bar._loy.clear()
	M.test_roll = -1.0
	for e in _touched:
		m.coverg[m.ti(e[0])] = e[1]
		m.floor_type[m.ti(e[0])] = e[3]
		m.set_blocked(e[0], e[2] == 1)
	_touched = []
	for id in _props:
		if m.props.has(id): m._on_request("set_prop", {"id": id, "key": "removed", "value": true})
	_props = []
	for pid in m.props.keys():
		if String(pid).begins_with("bag_"): m._on_request("set_prop", {"id": pid, "key": "removed", "value": true})
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	G.state["companions"].clear()
	G.state["hostile"] = {}
	G.state["karma"] = 0
	G.state["rep"] = {}
	G.state["time"] = 12 * 60
	m.set_weather("clear")
	for k in G.state["flags"].keys():
		if String(k).begins_with("mut_") or String(k).begins_with("voice_") or String(k).begins_with("t_") or String(k).ends_with("_used"): G.state["flags"].erase(k)
	var pc: Dictionary = G.player
	for k in ["mods", "flags", "focus", "voices", "voice", "mut_clock", "mut_strain", "mut_pounce", "mut_capacitor", "mut_slots_bonus"]: pc.erase(k)
	for a in Rules.ATTRS: pc["attrs"][a] = 5
	pc["statuses"] = {}
	pc["muts"] = {}
	pc["perks"] = {}
	pc["traits"] = []
	pc["rad"] = 0.0
	pc["hunger"] = 0.0; pc["thirst"] = 0.0; pc["fatigue"] = 0.0
	pc["eq"]["weapon"] = G.make_item("pistol_9mm", 1)
	pc["eq"]["weapon"]["ammo"] = 12
	pm()
	pc["hp"] = Rules.max_hp(pc)
	pc["ap"] = 0
	p.dead = false
	p.aware = false
	if p.sneaking: m.toggle_sneak()
	p.teleport(at(2, 4))
	m._center_cam(true)
	G.changed.emit()
	lg.clear()

func _ready() -> void:
	await get_tree().process_frame
	var shots := _arg("shots", "0") != "0"
	Engine.time_scale = 1.0 if shots else float(_arg("speed", "8"))
	_defs()
	G.reset()
	G.settings["combat"] = 1
	G.settings["survival"] = 1
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	G.logged.connect(func(t, _k): lg.append(t))
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	m = gs.map; c = m.combat; p = m.player
	M = G.Mut
	bar = gs.hud._mut_bar
	m.set_weather("clear")
	m.paused = true
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	B = _find_open(15, 9)
	print("FIELD ", B, " human sprite ", _human)
	if B.x < 0 or M == null or bar == null:
		print("MUTATIONS FAILED: no open field on the map, or the mutation runtime is missing")
		get_tree().quit()
		return
	if shots:
		await _shots()
		get_tree().quit()
		return
	var only := _arg("only", "")
	var n := 0
	for t in TESTS:
		n += 1
		if only != "" and not only.split(",").has(t): continue
		await _reset()
		seed(2000 + n)
		var f0 := fails.size()
		var t0 := Time.get_ticks_msec()
		print("TEST ", t)
		await call("t_" + t)
		print("  %s  (%d ms)" % ["ok" if fails.size() == f0 else "FAILED", Time.get_ticks_msec() - t0])
		if fails.size() != f0:
			for l in lg.slice(maxi(0, lg.size() - 12)): print("      log: ", l)
	await _reset()
	Engine.time_scale = 1.0
	print("CHECKS ", checks, "  FAILS ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "": print("MUTATIONS OK")
	elif fails.is_empty(): print("MUTATIONS PARTIAL (", only, ") passed")
	else: print("MUTATIONS FAILED")
	get_tree().quit()

# ================================================================ system
func t_data() -> void:
	ok(DB.mutations.size() == 25, "25 mutations in the data (%d)" % DB.mutations.size())
	for id in IDS:
		var md: Dictionary = DB.mutations.get(id, {})
		ok(not md.is_empty(), "%s exists" % id)
		if md.is_empty(): continue
		for k in ["name", "desc", "good", "bad", "cat", "grow_text"]:
			ok(String(md.get(k, "")) != "", "%s has %s" % [id, k])
		ok(M.CAT_NAME.has(String(md.get("cat", ""))), "%s: known category" % id)
		ok((md.get("levels", []) as Array).size() == 3, "%s has three stages" % id)
		ok((md.get("specs", []) as Array).size() == 2, "%s has two final specialisations" % id)
		for sp in md.get("specs", []):
			ok(String(sp.get("id", "")) != "" and String(sp.get("name", "")) != "" and String(sp.get("desc", "")) != "", "%s: spec is complete" % id)
		ok(int(md.get("instability", 0)) > 0, "%s costs stability" % id)
		ok(DB.tex("ui/mut/%s.png" % id) != null, "%s has an icon" % id)
		ok(not (md.get("grow", {}) as Dictionary).is_empty(), "%s grows through use" % id)
		for o in md.get("incompatible", []):
			ok(DB.mutations.has(o) and (DB.mutations[o].get("incompatible", []) as Array).has(id), "%s / %s incompatible both ways" % [id, o])
		for sy in md.get("synergy", []):
			ok(DB.mutations.has(String(sy.get("with", ""))), "%s: synergy partner exists" % id)
	for id in ACTIVE:
		var ab: Dictionary = M.ability(id)
		ok(not ab.is_empty() and String(ab.get("name", "")) != "" and String(ab.get("desc", "")) != "", "%s has an ability" % id)
		ok(["self", "hex", "actor", "any"].has(String(ab.get("target", ""))), "%s: ability target kind" % id)
	for s in ["mut_strained", "mut_unstable", "mut_critical", "mut_stabilized", "mut_recovery", "revealed", "pinged", "scent_swamped", "gills_dry", "borrowed_voice", "exhausted_jump"]:
		ok(DB.statuses.has(s), "status %s exists" % s)
	for it in ["mutagen_raw", "mutagen_physical", "mutagen_sensory", "mutagen_survival", "mutagen_regeneration", "mutagen_bioelectric", "mutagen_mental", "mut_stabilizer", "mut_catalyst"]:
		ok(DB.items.has(it), "item %s exists" % it)
	var vis := 0
	for id in IDS:
		if DB.mutations.get(id, {}).get("visible", false): vis += 1
	ok(vis >= 5, "several mutations are visible (%d)" % vis)

func t_slots() -> void:
	var pc: Dictionary = G.player
	ok(Rules.mut_slots(pc) == 2, "two slots at the start")
	G.learn_mutation(pc, "ironhide"); G.learn_mutation(pc, "siege_muscles"); G.learn_mutation(pc, "filter_blood")
	ok(M.has(pc, "ironhide") and M.has(pc, "siege_muscles") and not M.has(pc, "filter_blood"), "third mutation stays dormant")
	ok(G.has_mut("ironhide") and G.knows_mut("filter_blood") and not G.has_mut("filter_blood") and G.mut_count() == 2, "G.has_mut / knows_mut / mut_count")
	ok(is_zero_approx(Rules.resist(pc, "poison") - _base_resist("poison")), "a dormant mutation has no effect")
	ok(String(M.why_not_active(pc, "filter_blood")).find("No free slot") >= 0, "reason: no free slot")
	ok(String(M.set_active(pc, "filter_blood", true)) != "" and not M.has(pc, "filter_blood"), "cannot wake a third one")
	var s2 := Rules.stability(pc)
	ok(String(M.set_active(pc, "siege_muscles", false)) == "" and not M.has(pc, "siege_muscles"), "suppressing works")
	ok(Rules.stability(pc) > s2, "a suppressed mutation costs no stability")
	ok(is_zero_approx(Rules.mod(pc, "carry_pct")), "suppressed: its bonus is gone")
	var t0 := int(G.state["time"])
	ok(String(M.set_active(pc, "filter_blood", true)) == "" and M.has(pc, "filter_blood"), "waking works with a free slot")
	ok(int(G.state["time"]) - t0 == 60, "waking takes an hour (%d min)" % (int(G.state["time"]) - t0))
	# incompatibilities
	G.learn_mutation(pc, "hollow_bones")
	M.set_active(pc, "filter_blood", false)
	ok(String(M.why_not_active(pc, "hollow_bones")).find("Ironhide") >= 0, "Hollow Bones cannot wake beside Ironhide")
	ok(String(M.set_active(pc, "hollow_bones", true)) != "", "incompatible: refused")
	M.set_active(pc, "ironhide", false)
	ok(String(M.set_active(pc, "hollow_bones", true)) == "", "after suppressing Ironhide it wakes")
	ok(String(M.why_not_active(pc, "ironhide")).find("Hollow Bones") >= 0, "and the other way round")
	pc["muts"].erase("ironhide")
	pc["muts"]["hollow_bones"]["active"] = true
	G.learn_mutation(pc, "bone_bloom")
	ok(not M.has(pc, "bone_bloom"), "a new mutation that clashes with an awake one arrives dormant")
	# slots grow to four
	G.mut_slot()
	ok(Rules.mut_slots(pc) == 3, "mut_slot(): three")
	G.mut_slot(); G.mut_slot()
	ok(Rules.mut_slots(pc) == 4, "never more than four (%d)" % Rules.mut_slots(pc))

func _base_resist(dtype: String) -> float:
	var pc: Dictionary = G.player
	var keep: Dictionary = pc["muts"]
	pc["muts"] = {}
	var v := Rules.resist(pc, dtype)
	pc["muts"] = keep
	return v

func t_stability() -> void:
	var pc: Dictionary = G.player
	pc["mut_slots_bonus"] = 2
	ok(Rules.stability(pc) == 100 and int(M.tier(pc)) == 0, "no mutations: stable")
	mut("ironhide")
	ok(Rules.stability(pc) == 96 and int(M.tier(pc)) == 0, "one mutation: 110 - 14 = 96 (%d)" % Rules.stability(pc))
	mut("ironhide", 3); mut("future_twitch", 3)
	ok(Rules.stability(pc) == 61 and int(M.tier(pc)) == 0, "two at stage 3: 61 (%d)" % Rules.stability(pc))
	mut("rapid_knit")
	ok(int(M.tier(pc)) == 1 and pc["statuses"].has("mut_strained") and int(Rules.mod(pc, "to_hit")) == -3, "strained: -3 to hit (stability %d)" % Rules.stability(pc))
	mut("spare_heart", 3)
	var cha := Rules.attr(pc, "CHA")
	ok(int(M.tier(pc)) == 2 and pc["statuses"].has("mut_unstable") and not pc["statuses"].has("mut_strained"), "unstable below 40 (stability %d)" % Rules.stability(pc))
	ok(int(Rules.mod(pc, "to_hit")) == -8 and cha == 4, "unstable: -8 to hit, Charisma -1")
	# spasms in a fight
	spawn("tm_dummy", 12, 4)
	M.test_roll = 0.0
	c.start(null, true)
	await my_turn()
	var want := maxi(1, Rules.max_ap(pc) + int(Rules.mod(pc, "ap_first_round"))) - 2
	ok(int(pc["ap"]) == want and logs("A spasm runs through you") == 1, "unstable: a spasm costs 2 AP (%d, expected %d)" % [int(pc["ap"]), want])
	M.test_roll = 99.9
	await pass_turn()
	ok(logs("A spasm runs through you") == 1, "no spasm when the roll is kind")
	c.stop()
	M.test_roll = -1.0
	# breakdowns
	var hp0 := int(pc["hp"])
	M.episode(pc, 2, 0)
	ok(int(pc["hp"]) < hp0, "breakdown: a wound from inside (%d -> %d)" % [hp0, int(pc["hp"])])
	M.episode(pc, 2, 2)
	ok(pc["statuses"].has("nauseous"), "breakdown: sickness")
	var before := Rules.active_muts(pc)
	M.episode(pc, 2, 1)
	var asleep := ""
	for id in pc["muts"]:
		if not pc["muts"][id].get("active", false): asleep = id
	ok(Rules.active_muts(pc) == before - 1 and asleep != "", "breakdown: one mutation shuts down")
	ok(String(M.why_not_active(pc, asleep)).find("refuses") >= 0, "and cannot be woken for a while")
	pc["muts"][asleep]["active"] = true
	pc["muts"][asleep].erase("lock")
	M.refresh(pc)
	# coming apart
	mut("arc_nerves", 3)
	var mh := Rules.max_hp(pc)
	ok(int(M.tier(pc)) == 3 and pc["statuses"].has("mut_critical") and int(Rules.mod(pc, "to_hit")) == -15, "coming apart below 20 (stability %d)" % Rules.stability(pc))
	pc["statuses"].erase("mut_critical")
	ok(Rules.max_hp(pc) > mh, "coming apart: maximum health is lower (%d < %d)" % [mh, Rules.max_hp(pc)])
	M.refresh(pc)
	# time brings breakdowns by itself
	lg.clear()
	pc["hp"] = Rules.max_hp(pc)
	G.pass_time(200)
	ok(logs("Something inside you tears") + logs("shuts") + logs("wave of sickness") >= 1, "an unstable body breaks down as time passes")
	# the stabiliser
	for id in pc["muts"]: pc["muts"][id]["active"] = true
	M.refresh(pc)
	var s0 := Rules.stability(pc)
	give("mut_stabilizer")
	G.use_item(pc, inst_of("mut_stabilizer"))
	ok(pc["statuses"].has("mut_stabilized") and is_equal_approx(Rules.mod(pc, "stability"), 25.0) and Rules.stability(pc) > s0, "stabiliser: +25 for eight hours (%d -> %d)" % [s0, Rules.stability(pc)])
	ok(G.stability() == Rules.stability(pc) and G.mut_tier() == int(M.tier(pc)), "script API stability() / mut_tier()")

func t_growth() -> void:
	var pc: Dictionary = G.player
	mut("ironhide")
	var r1 := Rules.resist(pc, "normal")
	M.grow(pc, "ironhide", 99)
	ok(int(st("ironhide")["lvl"]) == 1 and int(M.xp_next(pc, "ironhide")) == 100, "99 growth: still stage 1")
	M.grow(pc, "ironhide", 1)
	ok(int(st("ironhide")["lvl"]) == 2 and Rules.resist(pc, "normal") > r1, "100 growth: stage 2, more resistance")
	ok(G.mut_stage("ironhide") == 2, "mut_stage()")
	ok(String(M.choose_spec(pc, "ironhide", "bulwark")) != "", "no final shape before the last stage")
	var slots := Rules.mut_slots(pc)
	M.grow(pc, "ironhide", 200)
	ok(int(st("ironhide")["lvl"]) == 3 and int(M.xp_next(pc, "ironhide")) == 0, "300 growth: stage 3")
	ok(Rules.mut_slots(pc) == slots + 1, "the first mutation at its last stage opens a slot (%d)" % Rules.mut_slots(pc))
	mut("siege_muscles", 2)
	M.grow(pc, "siege_muscles", 400)
	ok(Rules.mut_slots(pc) == slots + 1, "only the first one does")
	ok(String(M.choose_spec(pc, "ironhide", "nonsense")) != "", "unknown shape refused")
	var r3 := Rules.resist(pc, "normal")
	ok(String(M.choose_spec(pc, "ironhide", "bulwark")) == "" and G.mut_spec("ironhide") == "bulwark", "final shape chosen")
	ok(Rules.resist(pc, "normal") != r3 or Rules.threshold(pc, "normal") > 0, "the final shape changes the numbers")
	ok(String(M.choose_spec(pc, "ironhide", "supple_plate")) != "", "the choice is final")
	# dormant mutations do not grow, growth through use
	mut("rapid_knit")
	st("rapid_knit")["active"] = false
	M.grow(pc, "rapid_knit", 50)
	ok(int(st("rapid_knit").get("xp", 0)) == 0, "a dormant mutation does not grow")
	st("rapid_knit")["active"] = true
	M.event(pc, "turn")
	ok(int(st("rapid_knit").get("xp", 0)) > 0, "Rapid Knit grows with every round fought")
	var x0 := int(st("rapid_knit")["xp"])
	G.mut_grow("", 10)
	ok(int(st("rapid_knit")["xp"]) == x0 + 10, "mut_grow('', n) feeds every active mutation")
	give("mut_catalyst")
	G.use_item(pc, inst_of("mut_catalyst"))
	ok(int(st("rapid_knit")["xp"]) == x0 + 50, "the catalyst item adds 40 growth")

func t_offer() -> void:
	var pc: Dictionary = G.player
	m.paused = false
	G.mutate("ironhide")
	ok(await until(func(): return gs.window_name == "mutation_offer", 5.0), "mutate(): the offer window opens")
	if gs.window_name != "mutation_offer": return
	var w = gs.window
	ok(w.mut_id == "ironhide" and w.b_accept != null and w.b_refuse != null, "offer shows the mutation with both buttons")
	var pv: Dictionary = w.preview()
	ok(pv["active"] and int(pv["stability"]) == 96, "offer preview: awake, stability 96")
	ok(not G.knows_mut("ironhide"), "nothing happens before the choice")
	w.b_refuse.pressed.emit()
	await frames()
	ok(not G.knows_mut("ironhide") and gs.window == null and G.flag("mut_refused_ironhide"), "REFUSE: no mutation, window closed")
	G.mutate("ironhide")
	await until(func(): return gs.window_name == "mutation_offer", 5.0)
	gs.window.b_accept.pressed.emit()
	await frames()
	ok(G.has_mut("ironhide") and gs.window == null, "ACCEPT: the mutation is yours and awake")
	G.mutate("ironhide"); G.mutate("no_such_mutation")
	await wait(0.4)
	ok(gs.window == null, "no offer for a mutation you carry or that does not exist")
	# radiation thresholds (A10 emits rad_threshold)
	M.test_roll = 0.0
	G.request.emit("rad_threshold", 2)
	ok(await until(func(): return gs.window_name == "mutation_offer", 5.0), "radiation threshold: an offer")
	if gs.window_name == "mutation_offer":
		ok(float(DB.mutations[gs.window.mut_id].get("rad", 1.0)) > 0.0 and not G.knows_mut(gs.window.mut_id), "radiation offers a new mutation")
		var n0 := (pc["muts"] as Dictionary).size()
		gs.window.refuse()
		await frames()
		ok((pc["muts"] as Dictionary).size() == n0, "a radiation offer can be refused")
	G.request.emit("rad_threshold", 2)
	await wait(0.4)
	ok(gs.window == null, "the same threshold speaks once a day")
	M.test_roll = 99.9
	G.request.emit("rad_threshold", 3)
	await wait(0.4)
	ok(gs.window == null, "not every threshold makes an offer")
	# the real path: a dose that crosses 200 rads (A10 survival emits the request)
	M.test_roll = 0.0
	G.state["flags"].erase("mut_rad_day_1")
	pc["rad"] = 150.0
	G.rads(100)
	ok(float(pc["rad"]) >= 200.0 and await until(func(): return gs.window_name == "mutation_offer", 5.0), "G.rads() across 200 rads: an offer (rad %d)" % int(pc["rad"]))
	if gs.window != null: gs.window.refuse()
	await frames()
	pc["rad"] = 0.0
	G.rads(0)
	M.test_roll = -1.0
	# mutagens
	give("mutagen_physical")
	G.use_item(pc, inst_of("mutagen_physical"))
	ok(G.count_item(pc, "mutagen_physical") == 0, "the mutagen is swallowed")
	ok(await until(func(): return gs.window_name == "mutation_offer", 5.0), "mutagen: an offer")
	if gs.window_name == "mutation_offer":
		ok(String(DB.mutations[gs.window.mut_id].get("cat", "")) == "physical", "a physical mutagen offers a physical mutation")
		gs.window.refuse()
		await frames()
		ok(G.count_item(pc, "mutagen_physical") == 1, "refused: the mutagen comes back")
	G.use_item(pc, inst_of("mutagen_physical"))
	await until(func(): return gs.window_name == "mutation_offer", 5.0)
	if gs.window_name == "mutation_offer":
		var got: String = gs.window.mut_id
		gs.window.accept()
		await frames()
		ok(G.knows_mut(got) and G.count_item(pc, "mutagen_physical") == 0, "accepted: mutation gained, mutagen used up")
	# never in the middle of a fight
	var foe := spawn("tm_dummy", 12, 4)
	c.start(null, true)
	await my_turn()
	G.mutate("sunskin")
	await wait(0.5)
	ok(gs.window == null and c.active, "no offer during a fight")
	m._on_request("remove_actor", foe.id)      # otherwise the straw man picks the fight up again at once
	c.stop()
	var came: bool = await until(func(): return gs.window_name == "mutation_offer", 5.0)
	ok(came, "the offer waits until the fight is over")
	if not came: print("    debug: window '%s' offers %s paused %s combat %s dead %s knows %s" % [gs.window_name, str(bar._offers), str(m.paused), str(m.in_combat), str(p.dead), str(G.knows_mut("sunskin"))])
	if gs.window != null: gs.window.refuse()
	await frames()

func t_removal() -> void:
	var pc: Dictionary = G.player
	mut("ironhide", 2)
	G.remove_item(pc, "coin", 99999)
	G.mut_clinic(1.0)
	await frames()
	ok(gs.window_name == "mutations" and float(gs.window.clinic) > 0.0, "mut_clinic() opens the window in surgery mode")
	if gs.window_name != "mutations": return
	var w = gs.window
	ok(int(M.remove_price(pc, "ironhide", 1.0)) == 350, "price: 150 + 100 per stage")
	ok(w.b_remove != null and w.b_remove.disabled, "REMOVE is disabled without the money")
	ok(not w.remove("ironhide") and G.knows_mut("ironhide"), "no money, no surgery")
	give("coin", 400)
	w._refresh()
	ok(w.b_remove != null and not w.b_remove.disabled, "REMOVE is offered with enough tokens")
	var t0 := int(G.state["time"])
	w.b_remove.pressed.emit()
	ok(not G.knows_mut("ironhide") and G.money() == 50, "the mutation is gone, 350 tokens paid (%d left)" % G.money())
	ok(pc["statuses"].has("mut_recovery") and int(G.state["time"]) - t0 == 120, "two hours on the table and a day of recovery")
	ok(not pc["statuses"].has("mut_strained") and Rules.stability(pc) == 100, "stability is back")
	gs.close_window()
	mut("sunskin")
	gs.open_window("mutations")
	ok(is_zero_approx(float(gs.window.clinic)) and gs.window.b_remove == null and not gs.window.remove("sunskin"), "no surgery without a surgeon")
	gs.close_window()
	ok(G.mut_remove("sunskin") and not G.knows_mut("sunskin"), "script effect mut_remove()")

func t_window() -> void:
	var pc: Dictionary = G.player
	gs.open_window("mutations")
	ok(gs.window_name == "mutations" and (gs.window.ids() as Array).is_empty() and gs.window.b_toggle == null, "empty state without mutations")
	gs.close_window()
	mut("tendon_coil", 3); mut("ironhide")
	pc["muts"]["filter_blood"] = {"lvl": 1, "active": false, "spec": "", "xp": 0}
	G.ctx["mut_select"] = "tendon_coil"
	gs.open_window("mutations")
	var w = gs.window
	var ids: Array = w.ids()
	ok(ids.size() == 3 and ids[2] == "filter_blood", "list: active first, dormant last")
	ok(w._sel == "tendon_coil" and (w.spec_buttons as Dictionary).size() == 2, "stage 3: two final shapes to choose from")
	(w.spec_buttons["pouncer"] as Button).pressed.emit()
	ok(G.mut_spec("tendon_coil") == "pouncer" and (w.spec_buttons as Dictionary).is_empty(), "CHOOSE sets the final shape, once")
	w.select("filter_blood")
	ok(w.b_toggle != null and w.b_toggle.disabled, "AWAKEN is disabled without a free slot")
	w.select("ironhide")
	w.b_toggle.pressed.emit()
	ok(not M.has(pc, "ironhide"), "SUPPRESS button")
	w.select("filter_blood")
	ok(not w.b_toggle.disabled, "AWAKEN is offered now")
	w.b_toggle.pressed.emit()
	ok(M.has(pc, "filter_blood"), "AWAKEN button")
	ok(String(w.toggle("no_such")) != "", "unknown mutation: reason, no crash")
	gs.close_window()
	# key M
	var ev := InputEventKey.new()
	ev.keycode = KEY_M; ev.pressed = true
	gs._unhandled_key_input(ev)
	ok(gs.window_name == "mutations", "key M opens the window")
	gs.close_window()

func t_hud() -> void:
	var pc: Dictionary = G.player
	m.paused = false
	await frames()
	ok((bar.buttons as Dictionary).is_empty(), "no mutation bar without mutations")
	mut("echo_sense"); mut("ironhide")
	await frames()
	ok(bar.buttons.has("_stability") and bar.buttons.has("echo_sense") and bar.buttons.has("ironhide"), "bar: stability chip and one button per active mutation")
	ok(String((bar.buttons["_stability"] as Button).text).find("82") >= 0, "the chip shows the stability")
	(bar.buttons["echo_sense"] as Button).pressed.emit()
	ok(int(st("echo_sense").get("cd", 0)) == 4 and logs("Echo:") == 1, "clicking an ability button uses it and starts the cooldown")
	await frames()
	bar.press("echo_sense")
	ok(logs("Echo:") == 1 and logs("not ready") == 1, "on cooldown: refused with the reason")
	G.pass_time(5)
	ok(int(st("echo_sense").get("cd", 0)) == 0, "cooldown runs down with time outside a fight")
	await frames()
	var ev := InputEventKey.new()
	ev.keycode = KEY_1; ev.pressed = true
	bar._unhandled_key_input(ev)
	ok(logs("Echo:") == 2, "number key 1 uses the first ability")
	bar.press("ironhide")
	ok(gs.window_name == "mutations" and gs.window._sel == "ironhide", "a passive mutation's button opens its page")
	gs.close_window()
	# targeting mode
	st("echo_sense")["active"] = false
	mut("tendon_coil")
	await frames()
	bar.press("tendon_coil")
	ok(bar.targeting() == "tendon_coil", "a targeted ability waits for a click")
	bar.cancel_target()
	ok(bar.targeting() == "", "right click / Esc cancels")
	bar.press("tendon_coil")
	ok(bar.target_click(at(5, 4)) and p.hex == at(5, 4) and bar.targeting() == "", "click on a hex: the leap happens")
	await frames(3)
	ok(not bar.buttons.has("echo_sense"), "a suppressed mutation leaves the bar")
	# real input events while an ability is armed: the bar takes them before the map and the game screen do
	G.pass_time(5)
	await frames()
	bar.press("tendon_coil")
	var rc := InputEventMouseButton.new()
	rc.button_index = MOUSE_BUTTON_RIGHT; rc.pressed = true; rc.position = Vector2(600, 300); rc.global_position = rc.position
	get_viewport().push_input(rc)
	await frames()
	ok(bar.targeting() == "", "right mouse button (real event) cancels the targeting")
	bar.press("tendon_coil")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE; esc.pressed = true
	get_viewport().push_input(esc)
	await frames()
	ok(bar.targeting() == "" and gs.window == null, "Esc (real event) cancels the targeting and does not open the pause menu")
	bar.press("tendon_coil")
	var lc := InputEventMouseButton.new()
	lc.button_index = MOUSE_BUTTON_LEFT; lc.pressed = true; lc.position = Vector2(600, 300); lc.global_position = lc.position
	get_viewport().push_input(lc)
	await frames()
	ok(bar.targeting() == "" and not p.moving and p.path.is_empty(), "left mouse button (real event) goes to the ability, the map does not start a walk")
	var k2 := InputEventKey.new()
	k2.keycode = KEY_1; k2.pressed = true
	st("tendon_coil")["cd"] = 0
	get_viewport().push_input(k2)
	await frames()
	ok(bar.targeting() == "tendon_coil", "number key (real event) arms the ability")
	bar.cancel_target()

func t_reaction() -> void:
	ok(G.mut_reaction("directorate") == 0 and not G.visible_mut(), "nothing shows: no reaction")
	mut("filter_blood")
	ok(G.mut_reaction("directorate") == 0, "a hidden mutation draws no reaction")
	mut("ironhide")
	var hate := int(DB.factions["directorate"].get("mut_attitude", 0))
	var love := int(DB.factions["children_of_ash"].get("mut_attitude", 0))
	ok(G.visible_mut() and G.mut_reaction("directorate") == hate * 5 * int(M.visible_weight(G.player)), "a faction that hunts the changed reacts badly (%d)" % G.mut_reaction("directorate"))
	ok(G.mut_reaction("children_of_ash") == love * 5 * int(M.visible_weight(G.player)) and G.mut_reaction("children_of_ash") > 0, "a faction that reveres them reacts well (%d)" % G.mut_reaction("children_of_ash"))
	ok(G.mut_reaction("nobody_at_all") < 0, "plain folk stare")
	var one := G.mut_reaction("directorate")
	G.player["mut_slots_bonus"] = 2
	mut("siege_muscles"); mut("scar_memory"); mut("bone_bloom")
	ok(G.mut_reaction("directorate") < one and G.mut_reaction("directorate") >= -30, "more visible mutations weigh more, capped at -30 (%d)" % G.mut_reaction("directorate"))
	ok(String(M.look_text(G.player)) != "", "visible mutations have a description")
	M.set_active(G.player, "ironhide", false, true)
	ok(G.mut_reaction("directorate") > -30 or int(M.visible_weight(G.player)) >= 3, "a suppressed mutation does not show")

# ================================================================ the 25 mutations
func t_ironhide() -> void:
	var pc: Dictionary = G.player
	var r0 := Rules.resist(pc, "normal")
	var mc := Rules.move_cost(pc)
	mut("ironhide")
	ok(is_equal_approx(Rules.resist(pc, "normal"), r0 + 25.0), "Ironhide: +25% physical resistance")
	ok(Rules.move_cost(pc) == mc + 1, "Ironhide: moving costs 1 AP more")
	spawn("tm_dummy", 13, 4)
	c.start(null, true)
	await my_turn()
	var ap0 := int(pc["ap"])
	await c.player_move(at(4, 4))
	ok(p.hex == at(4, 4) and int(pc["ap"]) == ap0 - 2 * (mc + 1), "Ironhide: two hexes cost %d AP in a fight (%d spent)" % [2 * (mc + 1), ap0 - int(pc["ap"])])
	c.stop()

func t_hollow_bones() -> void:
	var pc: Dictionary = G.player
	var ap := Rules.max_ap(pc); var ac := Rules.ac(pc); var sq := Rules.sequence(pc)
	mut("hollow_bones")
	ok(Rules.max_ap(pc) == ap + 1 and Rules.ac(pc) > ac, "Hollow Bones: +1 AP and harder to hit")
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_blunt"), 30.0), "Hollow Bones: +30% blunt damage taken")
	mut("hollow_bones", 3)
	# A09 (balance pass): the second action point of stage 3 now counts in the first round only
	ok(Rules.max_ap(pc) == ap + 1 and int(Rules.mod(pc, "ap_first_round")) == 1 and Rules.sequence(pc) > sq, "Hollow Bones stage 3: +1 AP, +1 more in the first round, acts earlier")
	# faster on foot outside a fight: the runtime raises the plain running speed of a walk order once
	p.speed = 4.6
	p.moving = true
	bar._process(0.0)
	var fast: float = p.speed
	bar._process(0.0)
	var again: float = p.speed
	p.moving = false
	p.speed = 4.6
	ok(is_equal_approx(fast, 4.6 * 1.15) and is_equal_approx(again, fast), "Hollow Bones: 15%% faster on foot (%.2f)" % fast)
	st("hollow_bones")["active"] = false
	p.moving = true
	bar._process(0.0)
	var plain: float = p.speed
	p.moving = false
	st("hollow_bones")["active"] = true
	ok(is_equal_approx(plain, 4.6), "suppressed: normal speed")
	# and on a real walk order
	m.paused = false
	if m.ext.has("pathing"): m.ext["pathing"].go_hex(at(9, 4), false)
	else:
		p.speed = 4.6
		p.walk(m.find_path(p.hex, at(9, 4), p))
	await frames(4)
	ok(p.moving and is_equal_approx(p.speed, 4.6 * 1.15), "Hollow Bones: a real walk order runs at %.2f (moving %s)" % [p.speed, str(p.moving)])
	p.stop()
	m.paused = true
	# the drawback inside the damage roll
	var w := Rules._wdefault({"name": "Club", "dmg": [20, 20], "ap": 3, "skill": "melee", "range": 1, "dtype": "blunt", "melee": true, "pen": 0.0, "crit": -100.0})
	var att: Dictionary = G.make_char("tm_dummy")
	var with := 0; var without := 0
	for i in 20: with += int(Rules.roll_damage(att, pc, "torso", {"weapon": w})["dmg"])
	pc["muts"] = {}
	for i in 20: without += int(Rules.roll_damage(att, pc, "torso", {"weapon": w})["dmg"])
	ok(with > without, "Hollow Bones: a club really hurts more (%d > %d over 20 blows)" % [with, without])

func t_tendon_coil() -> void:
	var pc: Dictionary = G.player
	mut("tendon_coil")
	var d := spawn("tm_dummy", 13, 4)
	block_tile(at(4, 4))
	c.start(null, true)
	await my_turn()
	var full := Rules.max_ap(pc)
	var ap0 := int(pc["ap"])
	ok(String(M.ability_why(m, "tendon_coil", at(4, 4))) != "", "Leap: not onto a blocked hex")
	ok(String(M.ability_why(m, "tendon_coil", at(8, 4))) != "", "Leap: not farther than 3 hexes at stage 1")
	ok(bar.use("tendon_coil", at(5, 4)) and p.hex == at(5, 4), "Leap: over an obstacle to a hex 3 away")
	ok(int(pc["ap"]) == ap0 - 3 and int(st("tendon_coil").get("cd", 0)) == 3, "Leap: 3 AP, cooldown 3")
	ok(pc["statuses"].has("exhausted_jump"), "Leap: winded afterwards")
	ok(not bar.use("tendon_coil", at(6, 4)), "Leap: not again while it cools down")
	await pass_turn()
	ok(int(pc["ap"]) == full - 2, "Leap drawback: 2 AP less next turn (%d of %d)" % [int(pc["ap"]), full])
	await pass_turn()
	ok(int(pc["ap"]) == full - 2, "Leap drawback: and the turn after (%d)" % int(pc["ap"]))
	await pass_turn()
	ok(int(pc["ap"]) == full, "then the legs have recovered (%d)" % int(pc["ap"]))
	ok(int(st("tendon_coil").get("cd", 0)) == 0 and int(st("tendon_coil").get("xp", 0)) > 0, "cooldown over, the mutation has grown")
	# Pouncer
	mut("tendon_coil", 3, "pouncer")
	p.teleport(d.hex + Vector2i(-5, 0))
	ready_ability("tendon_coil")
	ok(bar.use("tendon_coil", d.hex + Vector2i(-1, 0)) and pc.get("mut_pounce", false), "Pouncer: landing beside an enemy readies a pounce")
	ok(int(M.on_damage(c, p, d, 20, {"dtype": "normal"}, {"melee": true})) == 30, "Pouncer: +50% on the next melee hit")
	ok(int(M.on_damage(c, p, d, 20, {"dtype": "normal"}, {"melee": true})) == 20, "Pouncer: only on that one")
	c.stop()

func t_siege_muscles() -> void:
	var pc: Dictionary = G.player
	var cap := Rules.carry_cap(pc)
	var cost := c.attack_cost(p, true)
	var plain := c.attack_cost(p, false)
	mut("siege_muscles")
	ok(is_equal_approx(Rules.carry_cap(pc), cap * 1.4), "Siege Muscles: +40% carrying capacity")
	ok(is_equal_approx(Rules.mod(pc, "melee_dmg"), 2.0), "Siege Muscles: +2 melee damage")
	ok(c.attack_cost(p, true) == cost + 1 and c.attack_cost(p, false) == plain, "Siege Muscles: aimed attacks cost 1 AP more, plain ones do not")

func t_nightglass_eyes() -> void:
	var pc: Dictionary = G.player
	var s0 := Rules.sight(pc)
	var w := Rules.weapon(pc)
	var tgt: Dictionary = G.make_char("tm_dummy")
	var dark0 := Rules.hit_chance(pc, tgt, 8, "torso", {"weapon": w, "dark": 20})
	var day0 := Rules.hit_chance(pc, tgt, 8, "torso", {"weapon": w, "bright": true})
	mut("nightglass_eyes")
	ok(Rules.has_flag(pc, "night_vision") and Rules.sight(pc) == s0 + 2, "Nightglass Eyes: night vision, sight +2")
	ok(Rules.hit_chance(pc, tgt, 8, "torso", {"weapon": w, "dark": 20}) > dark0, "Nightglass Eyes: darkness no longer spoils the aim")
	ok(Rules.hit_chance(pc, tgt, 8, "torso", {"weapon": w, "bright": true}) == day0 - 12, "Nightglass Eyes: -12 to hit in bright daylight")
	G.state["time"] = 12 * 60
	var sc: Dictionary = c.shot_ctx(p, p, w)
	ok(sc.get("bright", false), "noon outdoors counts as bright in a real shot")
	G.state["time"] = 1 * 60
	ok(not c.shot_ctx(p, p, w).get("bright", false), "night does not")

func t_echo_sense() -> void:
	var pc: Dictionary = G.player
	mut("echo_sense")
	var g := spawn("tm_dummy", 8, 4)
	var far := spawn("tm_dummy", 14, 8)
	c.start(null, true)
	await my_turn()
	var ap0 := int(pc["ap"])
	var ac0 := Rules.ac(pc)
	ok(bar.use("echo_sense"), "Pulse works")
	ok(int(pc["ap"]) == ap0 - 2 and logs("Echo:") == 1, "Pulse: 2 AP, a report in the log")
	ok(g.c["statuses"].has("pinged") and int(Rules.mod(g.c, "ac")) == -3, "Pulse: enemies in range are easier to hit")
	ok(not far.c["statuses"].has("pinged"), "Pulse: not beyond its radius (%d)" % MapView.hex_dist(p.hex, far.hex))
	ok(pc["statuses"].has("revealed") and Rules.ac(pc) < ac0, "Pulse drawback: you are easier to hit as well")
	c.stop()
	await _reset()
	# outside a fight the pulse gives you away
	mut("echo_sense")
	var e := spawn("tm_dummy", 6, 4)
	e.aware = false
	if not p.sneaking: m.toggle_sneak()
	ok(not c.active, "no fight yet")
	bar.use("echo_sense")
	ok(c.active and not p.sneaking, "Pulse drawback: sneaking ends and the enemy comes for you")
	c.stop()
	await _reset()
	mut("echo_sense", 3, "whisper_pulse")
	var e2 := spawn("tm_dummy", 6, 4)
	e2.aware = false
	bar.use("echo_sense")
	ok(not c.active and e2.c["statuses"].has("pinged") and not e2.aware, "Whisper Pulse: the same picture, nobody hears it")

func t_scent_reader() -> void:
	var pc: Dictionary = G.player
	mut("scent_reader")
	var d := spawn("tm_dummy", 8, 4)
	ok(int(M.on_damage(c, p, d, 100, {"dtype": "normal"}, {})) == 100, "Scent Reader: no bonus against a healthy target")
	d.c["hp"] = int(Rules.max_hp(d.c) * 0.4)
	ok(int(M.on_damage(c, p, d, 100, {"dtype": "normal"}, {})) == 115, "Scent Reader: +15% damage against the wounded")
	ok(bar.use("scent_reader") and logs("Scent:") == 1 and logs("wounded") >= 1, "Read the Air reports the living and the wounded")
	ok(d.c["statuses"].has("pinged"), "Read the Air: a wounded enemy is marked")
	# smoke and ash
	var per := Rules.attr(pc, "PER")
	m.set_weather("ash")
	M.refresh_env(m)
	ok(pc["statuses"].has("scent_swamped") and Rules.attr(pc, "PER") == per - 2, "Scent Reader drawback: ash fall swamps the nose (Perception -2)")
	ok(int(M.on_damage(c, p, d, 100, {"dtype": "normal"}, {})) == 100, "no bonus while the nose is swamped")
	ready_ability("scent_reader")
	ok(not bar.use("scent_reader"), "Read the Air does not work in smoke")
	m.set_weather("clear")
	M.refresh_env(m)
	ok(not pc["statuses"].has("scent_swamped"), "clear air: the nose is back")
	pc["statuses"]["burning"] = 3
	M.refresh_env(m)
	ok(pc["statuses"].has("scent_swamped"), "being on fire swamps it too")

func t_future_twitch() -> void:
	var pc: Dictionary = G.player
	mut("future_twitch")
	var g := spawn("tm_brawler", 3, 4)
	var g2 := spawn("tm_brawler", 9, 4)
	c.start(null, true)
	await my_turn()
	ok(int(pc["ap"]) == Rules.max_ap(pc) - 2, "Future Twitch drawback: 2 AP less in the first round (%d of %d)" % [int(pc["ap"]), Rules.max_ap(pc)])
	ok(logs("Future Twitch:") == 1, "Future Twitch: the first enemy's intention is shown")
	var hp0 := int(pc["hp"])
	g.c["ap"] = 30
	await c.attack(g, p)
	ok(logs("You saw it coming") == 1 and int(pc["hp"]) == hp0, "Future Twitch: the first attack of the fight misses")
	ok(int(M.hit_mod(c, g, p, 80, {}, 0)) == 80, "only one free dodge at stage 1")
	# Foresee
	var ap0 := int(pc["ap"])
	ok(bar.use("future_twitch", g2) and int(pc["ap"]) == ap0 - 2, "Foresee: 2 AP on an enemy")
	ok(logs("Its next attack on you will miss") == 1, "Foresee: tells what the enemy is about to do")
	ok(int(M.hit_mod(c, g, p, 80, {}, 0)) == 80, "Foresee: only against the enemy it was used on")
	ok(int(M.hit_mod(c, g2, p, 80, {}, 0)) == 0 and int(M.hit_mod(c, g2, p, 80, {}, 0)) == 80, "Foresee: that enemy's next attack misses, the one after does not")
	c.stop()
	ok(String(M.ability_why(m, "future_twitch", g2)).find("only works in a fight") >= 0, "Foresee only in a fight")
	# Riposte
	mut("future_twitch", 3, "riposte")
	c.start(null, true)
	await my_turn()
	ok(int(M.hit_mod(c, g, p, 80, {}, 0)) == 0, "stage 3 dodge")
	ok(int(M.hit_mod(c, p, g, 60, {}, 0)) == 85 and int(M.hit_mod(c, p, g, 60, {}, 0)) == 60, "Riposte: +25 on the answer, once")
	c.stop()

func t_gill_lungs() -> void:
	var pc: Dictionary = G.player
	mut("gill_lungs")
	for y in range(2, 7):
		for x in range(4, 8): water_tile(at(x, y))
	p.teleport(at(3, 4))
	var tg: Dictionary = M.dive_targets(m)
	ok(tg.has(at(8, 4)), "Dive: the far shore is in reach (%d targets)" % tg.size())
	ok(String(M.ability_why(m, "gill_lungs", at(12, 4))) != "", "Dive: only to a shore of the same water")
	var t0 := int(G.state["time"])
	ok(bar.use("gill_lungs", at(8, 4)) and p.hex == at(8, 4), "Dive: under the water to the other side")
	ok(int(G.state["time"]) > t0 and int(st("gill_lungs").get("xp", 0)) > 0, "Dive takes a moment and feeds the mutation")
	p.teleport(at(12, 4))
	ready_ability("gill_lungs")
	ok(String(M.ability_why(m, "gill_lungs", at(3, 4))).find("water's edge") >= 0, "Dive: only from the water's edge")
	# dry heat
	G.state["time"] = 12 * 60
	p.teleport(at(8, 4))
	M.refresh_env(m)
	ok(not pc["statuses"].has("gills_dry"), "near water the gills stay wet")
	p.teleport(at(14, 4))
	var ap := Rules.max_ap(pc)
	M.refresh_env(m)
	ok(pc["statuses"].has("gills_dry") and Rules.max_ap(pc) == ap - 1 and Rules.mod(pc, "thirst_pct") > 0.0, "Gill Lungs drawback: dry noon heat costs 1 AP and water")
	G.state["time"] = 23 * 60
	M.refresh_env(m)
	ok(not pc["statuses"].has("gills_dry"), "at night the gills recover")
	G.state["time"] = 12 * 60
	mut("gill_lungs", 3, "moist_skin")
	M.refresh_env(m)
	ok(not pc["statuses"].has("gills_dry"), "Moist Skin: no dry gills while you are not thirsty")
	pc["thirst"] = 80.0
	M.refresh_env(m)
	ok(pc["statuses"].has("gills_dry"), "Moist Skin: thirsty, they dry out after all")

func t_filter_blood() -> void:
	var pc: Dictionary = G.player
	var r0 := Rules.resist(pc, "poison")
	pc["hp"] = 100
	give("medkit", 2)
	G.use_item(pc, inst_of("medkit"))
	var h0 := int(pc["hp"]) - 100
	mut("filter_blood")
	ok(is_equal_approx(Rules.resist(pc, "poison"), minf(95.0, r0 + 70.0)) or Rules.resist(pc, "poison") >= r0 + 60.0, "Filter Blood: +70%% poison resistance (%d)" % int(Rules.resist(pc, "poison")))
	pc["hp"] = 100
	G.use_item(pc, inst_of("medkit"))
	var h1 := int(pc["hp"]) - 100
	ok(h1 < h0 and h1 >= int(h0 * 0.6), "Filter Blood drawback: medicine heals about 30%% less (%d instead of %d)" % [h1, h0])
	G.status_add(pc, "poisoned")
	ok(pc["statuses"].has("poisoned"), "stage 1: poison still takes")
	pc["statuses"].erase("poisoned")
	mut("filter_blood", 3)
	G.status_add(pc, "poisoned")
	ok(not pc["statuses"].has("poisoned"), "Filter Blood stage 3: immune to poisoning")

func t_sump_gut() -> void:
	var pc: Dictionary = G.player
	give("water_dirty", 6); give("water_irradiated", 4); give("water_clean", 4)
	# without it: dirty water carries radiation
	pc["thirst"] = 90.0; pc["rad"] = 0.0
	G.use_item(pc, inst_of("water_dirty"))
	ok(is_equal_approx(float(pc["rad"]), 8.0) and is_equal_approx(float(pc["thirst"]), 55.0), "unchanged: dirty water brings 8 rads")
	for s in pc["statuses"].keys():
		if String(s).begins_with("cistern"): pc["statuses"].erase(s)
	mut("sump_gut")
	pc["thirst"] = 90.0; pc["rad"] = 0.0
	G.use_item(pc, inst_of("water_dirty"))
	ok(float(pc["rad"]) == 0.0 and is_equal_approx(float(pc["thirst"]), 55.0), "Sump Gut: dirty water without the radiation (%.1f rads, thirst %.0f)" % [float(pc["rad"]), float(pc["thirst"])])
	ok(int(st("sump_gut").get("xp", 0)) > 0, "foul water feeds the mutation")
	for id in ["water_dirty", "water_irradiated", "rainwater"]:
		ok(M.drink_use(pc, id, DB.item(id)["use"]).get("sick") == [], "%s cannot make you ill" % id)
	pc["thirst"] = 90.0
	G.use_item(pc, inst_of("water_irradiated"))
	ok(is_equal_approx(float(pc["rad"]), 15.0), "stage 1: glowing water leaves half its radiation (%.1f)" % float(pc["rad"]))
	pc["thirst"] = 90.0
	G.use_item(pc, inst_of("water_clean"))
	ok(is_equal_approx(float(pc["thirst"]), 67.5), "Sump Gut drawback: clean water quenches half (%.1f)" % float(pc["thirst"]))
	ok(float(DB.item("water_clean")["use"]["water"]) == 45.0 and DB.item("water_dirty")["use"].has("rad"), "the item data itself stays as it was")
	var xp := int(st("sump_gut").get("xp", 0))
	pc["thirst"] = 0.0
	G.use_item(pc, inst_of("water_dirty"))
	ok(int(st("sump_gut").get("xp", 0)) == xp, "drinking without thirst teaches it nothing")
	mut("sump_gut", 3, "pond_soup")
	pc["thirst"] = 90.0; pc["rad"] = 0.0; pc["hunger"] = 50.0; pc["hp"] = 100
	G.use_item(pc, inst_of("water_irradiated"))
	ok(float(pc["rad"]) == 0.0 and is_equal_approx(float(pc["thirst"]), 30.0) and int(pc["hp"]) == 105 and is_equal_approx(float(pc["hunger"]), 42.0), "stage 3, Pond Soup: glowing water is harmless, quenches more, heals and feeds")
	mut("sump_gut", 3, "two_taps")
	ok(is_equal_approx(float(M.p(pc, "sump_gut", "clean_less_pct")), 15.0), "Two Taps: clean drinks lose only 15%")
	# straight from the shore
	for y in range(2, 7): water_tile(at(5, y))
	p.teleport(at(12, 4))
	pc["thirst"] = 80.0
	ok(String(M.ability_why(m, "sump_gut")).find("water's edge") >= 0, "Drink: only at the water's edge")
	p.teleport(at(4, 4))
	pc["rad"] = 0.0
	ok(bar.use("sump_gut") and float(pc["thirst"]) < 1.0 and float(pc["rad"]) == 0.0, "Drink: straight from the shore until the thirst is gone (%.1f)" % float(pc["thirst"]))
	ready_ability("sump_gut")
	ok(String(M.ability_why(m, "sump_gut")).find("not thirsty") >= 0, "Drink: not without thirst")

func t_sunskin() -> void:
	var pc: Dictionary = G.player
	mut("sunskin")
	G.state["time"] = 12 * 60
	ok(float(M.sunlight(m, pc)) > 0.9, "noon, clear sky: full sun (%.2f)" % float(M.sunlight(m, pc)))
	pc["hp"] = 100
	M.tick(60)
	ok(int(pc["hp"]) == 105, "Sunskin: 5 health per hour in the sun (%d)" % int(pc["hp"]))
	m.set_weather("overcast")
	pc["hp"] = 100
	M.tick(60)
	ok(int(pc["hp"]) == 103, "Sunskin: less under cloud (%d)" % int(pc["hp"]))
	m.set_weather("clear")
	G.state["time"] = 1 * 60
	pc["hp"] = 100
	M.tick(60)
	ok(is_zero_approx(float(M.sunlight(m, pc))) and int(pc["hp"]) == 100, "Sunskin: nothing at night")
	G.state["time"] = 12 * 60
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_energy"), 30.0), "Sunskin drawback: +30% energy damage taken")
	spawn("tm_dummy", 13, 4)
	pc["hp"] = 100
	c.start(null, true)
	await my_turn()
	ok(int(pc["hp"]) >= 100 + int(Rules.max_hp(pc) * 0.03), "Sunskin: heals 3%% per turn in a fight in the sun (%d)" % int(pc["hp"]))
	c.stop()

func t_cold_heart() -> void:
	var pc: Dictionary = G.player
	var r0 := Rules.resist(pc, "cold")
	mut("cold_heart")
	ok(Rules.resist(pc, "cold") >= minf(95.0, r0 + 85.0) - 0.01, "Cold Heart: cold resistance (%d)" % int(Rules.resist(pc, "cold")))
	ok(int(M.on_damage(c, null, p, 20, {"dtype": "cold"}, {})) == 0, "Cold Heart: cold damage does nothing")
	ok(int(M.on_damage(c, null, p, 20, {"dtype": "normal"}, {})) == 20, "other damage is untouched")
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_fire"), 30.0), "Cold Heart drawback: +30% fire damage taken")
	var sv = load("res://scripts/systems/survival.gd")
	var names: Array = []
	for md in sv.get_script_method_list(): names.append(md["name"])
	if names.has("eff_cold") and names.has("eff_heat"):
		ok(int(sv.eff_cold(pc, 3)) == 0, "Cold Heart: cold zones (A10 survival) do not touch you")
		var with := int(sv.eff_heat(pc, 1))
		pc["muts"] = {}
		ok(with > int(sv.eff_heat(pc, 1)), "Cold Heart drawback: heat zones (A10 survival) are one step worse")
	else:
		print("    note: survival.gd has no eff_cold / eff_heat any more; zone check skipped")

func t_rapid_knit() -> void:
	var pc: Dictionary = G.player
	var mh := Rules.max_hp(pc)
	mut("rapid_knit")
	var mh2 := Rules.max_hp(pc)
	ok(mh2 < mh and absi(mh2 - int(mh * 0.85)) <= 6, "Rapid Knit drawback: 15%% less maximum health (%d -> %d)" % [mh, mh2])
	spawn("tm_dummy", 13, 4)
	pc["hp"] = 200
	c.start(null, true)
	await my_turn()
	var step := maxi(1, int(mh2 * 5 / 100.0))
	ok(int(pc["hp"]) == 200 + step, "Rapid Knit: 5%% of maximum health each turn (%d, +%d)" % [int(pc["hp"]), step])
	await pass_turn()
	ok(int(pc["hp"]) >= 200 + 2 * step - 2, "and again next turn (%d)" % int(pc["hp"]))
	c.stop()
	mut("rapid_knit", 3, "surge")
	pc["hp"] = 10
	M.turn_start(c, p)
	# A09 (balance pass): stage 3 knits 6% a round instead of 8%, so the surge is 12%
	ok(int(pc["hp"]) >= 10 + int(Rules.max_hp(pc) * 0.12) - 1, "Surge: doubled below a quarter of your health (%d)" % int(pc["hp"]))

func t_spare_heart() -> void:
	var pc: Dictionary = G.player
	var sq := Rules.sequence(pc)
	mut("spare_heart")
	ok(Rules.sequence(pc) == sq - 4, "Spare Heart drawback: initiative -4")
	spawn("tm_dummy", 13, 4)
	c.start(null, true)
	await my_turn()
	pc["hp"] = 5
	c._raw_damage(p, 50, "a test", null)
	ok(not p.dead and int(pc["hp"]) == maxi(1, int(Rules.max_hp(pc) * 0.2)), "Spare Heart: a lethal blow leaves you at 20%% (%d)" % int(pc["hp"]))
	ok(logs("The second one takes over") == 1 and G.flag("spare_heart_used"), "it says so, once")
	ok(not M.cheat_death(c, p), "Spare Heart: only once before you rest")
	c.stop()
	M.on_rest()
	ok(int(st("spare_heart").get("used", 0)) == 0 and not G.flag("spare_heart_used"), "rest brings the second heart back")
	mut("spare_heart", 3, "twin_engine")
	ok(M.cheat_death(c, p) and M.cheat_death(c, p) and not M.cheat_death(c, p), "Twin Engine: twice per rest")

func t_scar_memory() -> void:
	var pc: Dictionary = G.player
	mut("scar_memory")
	ok(int(M.on_damage(c, null, p, 100, {"dtype": "fire"}, {})) == 112, "Scar Memory drawback: an unfamiliar kind of damage hurts 12% more")
	ok(int(M.on_damage(c, null, p, 100, {"dtype": "fire"}, {})) == 70, "Scar Memory: the kind that hit you last hurts 30% less")
	ok(int(M.on_damage(c, null, p, 100, {"dtype": "fire"}, {})) == 70, "and keeps doing so")
	ok(int(M.on_damage(c, null, p, 100, {"dtype": "normal"}, {})) == 112, "a different kind: worse again")
	ok(int(M.on_damage(c, null, p, 100, {"dtype": "fire"}, {})) == 112, "and the old lesson is forgotten")
	ok((st("scar_memory").get("scars", []) as Array) == ["fire"], "it remembers one kind at stage 1")
	# in a real hit
	var g := spawn("tm_brawler", 3, 4)
	c.start(null, true)
	await my_turn()
	g.c["ap"] = 60
	for i in 4: await c.attack(g, p)
	ok((st("scar_memory").get("scars", []) as Array).has("normal"), "a real hit teaches it (scars %s)" % str(st("scar_memory").get("scars", [])))
	c.stop()

func t_bone_bloom() -> void:
	var pc: Dictionary = G.player
	var cap := Rules.carry_cap(pc)
	mut("bone_bloom")
	ok(is_equal_approx(Rules.carry_cap(pc), cap * 0.8), "Bone Bloom drawback: 20% less carrying capacity")
	ok(M.block_status(c, p, "crippled_leg") and logs("Bone Bloom knits") == 1, "Bone Bloom: a crippling hit does not take")
	ok(not M.block_status(c, p, "crippled_arm"), "once per rest at stage 1")
	ok(not M.block_status(c, p, "bleeding"), "other conditions are not its business")
	G.status_add(pc, "crippled_leg")
	M.on_rest()
	ok(not pc["statuses"].has("crippled_leg") and int(st("bone_bloom").get("used", 0)) == 0, "rest: the limb is mended and the charge is back")
	mut("bone_bloom", 3, "antler_guard")
	var g := spawn("tm_brawler", 3, 4)
	var hp0 := int(g.c["hp"])
	M.on_damage(c, g, p, 10, {"dtype": "normal"}, {"melee": true})
	ok(int(g.c["hp"]) < hp0, "Antler Guard: whoever strikes you in melee is cut (%d -> %d)" % [hp0, int(g.c["hp"])])

func t_arc_nerves() -> void:
	var pc: Dictionary = G.player
	mut("arc_nerves")
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_electric"), 30.0), "Arc Nerves drawback: +30% electric damage taken")
	var bot := spawn("tm_bot", 5, 4)
	var man := spawn("tm_dummy", 5, 6)
	var far := spawn("tm_bot", 13, 4)
	c.start(null, true)
	await my_turn()
	var ap0 := int(pc["ap"])
	ok(not bar.use("arc_nerves", far), "Arc: not beyond its reach")
	ok(bar.use("arc_nerves", bot), "Arc at a machine")
	ok(int(bot.c["statuses"].get("stunned", 0)) == 2 and int(pc["ap"]) == ap0 - 4, "Arc: the machine is shut down for 2 rounds, 4 AP")
	ok(int(st("arc_nerves").get("cd", 0)) == 4, "Arc: cooldown 4")
	ready_ability("arc_nerves")
	var hp0 := int(man.c["hp"])
	ok(bar.use("arc_nerves", man) and int(man.c["hp"]) <= hp0 - 4, "Arc at a living enemy burns it (%d -> %d)" % [hp0, int(man.c["hp"])])
	c.stop()
	# a device with an "arc" hook
	var pr := add_prop("t_fuse", 4, 3, {"arc": ["set_flag('t_arc_done')"]})
	ready_ability("arc_nerves")
	for a in [bot, man, far]: m._on_request("remove_actor", a.id)
	ok(bar.use("arc_nerves", pr) and G.flag("t_arc_done"), "Arc into a device runs its effect")
	mut("arc_nerves", 3, "overload")
	var bot2 := spawn("tm_bot", 5, 4)
	var h2 := int(bot2.c["hp"])
	ready_ability("arc_nerves")
	bar.use("arc_nerves", bot2)
	ok(int(bot2.c["hp"]) < h2 and bot2.c["statuses"].has("stunned"), "Overload: the machine is damaged as well")
	c.stop()

func t_static_veil() -> void:
	var pc: Dictionary = G.player
	var bot := spawn("tm_bot", 5, 4)
	var man := spawn("tm_dummy", 5, 6)
	var s0 := Rules.sight(bot.c)
	var h0 := Rules.sight(man.c)
	var en := Rules.skill(pc, "energy")
	mut("static_veil")
	ok(Rules.sight(bot.c) == maxi(2, int(s0 * 0.6)), "Static Veil: machines see 40%% less far (%d -> %d)" % [s0, Rules.sight(bot.c)])
	ok(Rules.sight(man.c) == h0, "people see you as before")
	ok(int(M.hit_mod(c, bot, p, 80, {}, 0)) == 70 and int(M.hit_mod(c, man, p, 80, {}, 0)) == 80, "Static Veil: machines aim 10 worse at you")
	ok(Rules.skill(pc, "energy") == en - 15, "Static Veil drawback: energy weapons -15")
	var pal := spawn("tm_bot", 3, 5, "player")
	pal.c["companion"] = true
	ok(int(M.hit_mod(c, pal, man, 80, {}, 0)) == 70, "Static Veil drawback: your own machines aim worse too")
	mut("static_veil", 3, "dead_zone")
	bot.teleport(at(3, 4))
	bot.hostile_now = true
	bot.c["ap"] = 8
	M.turn_start(c, bot)
	ok(int(bot.c["ap"]) == 6, "Dead Zone: a machine next to you loses 2 AP")

func t_living_battery() -> void:
	var pc: Dictionary = G.player
	mut("living_battery")
	ok(is_equal_approx(Rules.mod(pc, "hunger_pct"), 20.0), "Living Battery drawback: hunger grows 20% faster")
	ok(not bar.use("living_battery") and logs("Nothing here needs current") == 1, "nothing to charge: refused, nothing paid")
	pc["eq"]["weapon"] = G.make_item("laser_pistol", 1)
	pc["eq"]["weapon"]["ammo"] = 2
	var mag := int(Rules.weapon(pc)["mag"])
	var hp0 := int(pc["hp"])
	ready_ability("living_battery")
	ok(bar.use("living_battery") and int(pc["eq"]["weapon"]["ammo"]) == mag, "Charge: the energy weapon is full (%d)" % mag)
	var cost := maxi(2, int(ceil((mag - 2) * 0.5)))
	ok(int(pc["hp"]) == hp0 - cost, "Charge drawback: it costs health (%d for %d charges)" % [hp0 - int(pc["hp"]), mag - 2])
	ok(int(st("living_battery").get("cd", 0)) == 2, "Charge: cooldown 2")
	# a spent cell
	give("power_cell_dead")
	var cells := G.count_item(pc, "power_cell")
	ready_ability("living_battery")
	hp0 = int(pc["hp"])
	ok(bar.use("living_battery") and G.count_item(pc, "power_cell") == cells + 1 and G.count_item(pc, "power_cell_dead") == 0, "Charge: a spent power cell is good again")
	ok(int(pc["hp"]) == hp0 - 8, "that costs 8 health")
	# a dead device
	var pr := add_prop("t_console", 3, 3, {"power": ["set_flag('t_power_done')"]})
	p.teleport(at(2, 3))
	ready_ability("living_battery")
	ok(bar.use("living_battery") and G.flag("t_power_done") and String(pr["def"].get("state", "")) == "powered", "Charge: a dead device beside you wakes and runs its effect")
	ready_ability("living_battery")
	pc["hp"] = 3
	give("power_cell_dead")
	ok(not bar.use("living_battery") and int(pc["hp"]) == 3, "Charge never kills you")

func t_magnetic_grip() -> void:
	var pc: Dictionary = G.player
	mut("magnetic_grip")
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_explosive"), 30.0), "Magnetic Grip drawback: +30% explosive damage taken")
	ok(int(M.trap_damage(pc, 20)) == 25, "Magnetic Grip drawback: metal traps hit a quarter harder")
	var hp0 := int(pc["hp"])
	G.hurt(20, "trap")
	ok(int(pc["hp"]) == hp0 - 25, "G.hurt(n, 'trap') applies it (%d)" % (hp0 - int(pc["hp"])))
	var g := spawn("tm_gunner", 6, 4)
	var g2 := spawn("tm_gunner", 6, 6)
	c.start(null, true)
	await my_turn()
	M.test_roll = 99.9
	var ap0 := int(pc["ap"])
	ok(bar.use("magnetic_grip", g2) and Rules.weapon_inst(g2.c) != null and int(pc["ap"]) == ap0 - 3, "Pull can fail: the enemy holds on, the AP are spent")
	M.test_roll = 0.0
	ready_ability("magnetic_grip")
	ok(bar.use("magnetic_grip", g) and Rules.weapon_inst(g.c) == null, "Pull: the pistol is torn out of the enemy's hand")
	var bag = m.props.get("bag_%d_%d" % [p.hex.x, p.hex.y])
	var found := G.count_item(pc, "pistol_9mm") > 0
	for pid in m.props:
		if String(pid).begins_with("bag_"):
			for it in m.props[pid]["def"]["container"].get("inv", []):
				if it.get("id", "") == "pistol_9mm": found = true
	ok(found, "and lies at your feet (bag %s)" % ("yes" if bag != null else "next hex or inventory"))
	M.test_roll = -1.0
	# a body from afar
	c.kill(g2, p)
	ready_ability("magnetic_grip")
	c.stop()
	ok(bar.use("magnetic_grip", g2) and gs.window_name == "loot", "Pull on a body: you search it from where you stand")
	gs.close_window()
	m.paused = true
	# a container across the room
	var pr := add_prop("t_locker", 6, 2, {"container": {"items": [["bandage", 1]]}})
	ready_ability("magnetic_grip")
	m._on_request("remove_actor", g.id)
	ok(bar.use("magnetic_grip", pr) and gs.window_name == "loot", "Pull on a container: opened from %d hexes away" % MapView.hex_dist(p.hex, at(6, 2)))
	gs.close_window()
	m.paused = true
	var pr2 := add_prop("t_locker2", 8, 2, {"container": {"lock": 50, "items": [["bandage", 1]]}})
	ready_ability("magnetic_grip")
	ok(not bar.use("magnetic_grip", pr2), "a locked container stays shut")
	# a machine has no weapon to lose: the pull takes its footing
	var bot := spawn("tm_bot", 6, 4)
	c.start(null, true)
	await my_turn()
	M.test_roll = 0.0
	ready_ability("magnetic_grip")
	ok(bar.use("magnetic_grip", bot) and bot.c["statuses"].has("knockdown"), "Pull on a machine: it is wrenched off its feet")
	var man := spawn("tm_dummy", 6, 6)
	ready_ability("magnetic_grip")
	ok(not bar.use("magnetic_grip", man), "nothing to pull on an unarmed enemy")
	M.test_roll = -1.0
	c.stop()

func t_choir_link() -> void:
	var pc: Dictionary = G.player
	mut("choir_link")
	ok(is_equal_approx(Rules.mod(pc, "taken_pct_psychic"), 40.0), "Choir Link drawback: +40% psychic damage taken")
	var dog := spawn("tm_beast", 6, 4)
	var dog2 := spawn("tm_beast", 6, 6)
	var man := spawn("tm_dummy", 8, 2)
	c.start(null, true)
	await my_turn()
	ok(String(M.ability_why(m, "choir_link", man)) != "", "Address: people do not hear the choir")
	M.test_roll = 99.9
	var ap0 := int(pc["ap"])
	ok(bar.use("choir_link", dog2) and dog2.hostile_now and int(pc["ap"]) == ap0 - 3, "Address can fail: 3 AP gone, the beast still comes")
	M.test_roll = 0.0
	ready_ability("choir_link")
	ok(bar.use("choir_link", dog) and not dog.hostile_now and String(dog.c.get("team", "")) == "calmed", "Address: the beast loses interest in you")
	m.refresh_hostility()
	ok(not dog.hostile_now and dog2.hostile_now, "and stays calm when sides are counted again")
	ok(c.active, "the others fight on")
	# Shepherd
	mut("choir_link", 3, "shepherd")
	ready_ability("choir_link")
	ok(bar.use("choir_link", dog2) and String(dog2.c.get("team", "")) == "player" and dog2.c.get("choir_ally", false), "Shepherd: the beast fights for you")
	c.stop()
	await frames()
	ok(String(dog2.c.get("team", "")) == "calmed" and not dog2.c.has("choir_ally"), "after the fight it goes its own way")
	# Chorus: the word spreads to others of its kind
	for a in [dog, dog2, man]: m._on_request("remove_actor", a.id)
	mut("choir_link", 3, "chorus")
	var d3 := spawn("tm_beast", 6, 4)
	var d4 := spawn("tm_beast", 7, 4)
	c.start(null, true)
	await my_turn()
	M.test_roll = 0.0
	ready_ability("choir_link")
	ok(bar.use("choir_link", d3) and not d3.hostile_now and not d4.hostile_now, "Chorus: a second beast of the same kind next to it calms down too")
	ok(not c.active, "nobody left to fight: the fight is over")
	M.test_roll = -1.0

func t_borrowed_voice() -> void:
	var pc: Dictionary = G.player
	mut("borrowed_voice")
	var owner := spawn("tm_ganger", 6, 4)
	var mate := spawn("tm_ganger", 5, 6)
	G.set_hostile("tm_gang", true)
	ok(owner.hostile_now and mate.hostile_now, "the gang is hostile")
	var key := owner.id
	bar._on_request("dialogue", {"actor": owner})
	ok((pc.get("voices", []) as Array).size() == 1 and String(pc["voices"][0]["id"]) == key, "talking to somebody leaves you their voice")
	ok(String(M.voice_why("somebody_else")) != "", "no voice you never heard")
	m._on_request("remove_actor", owner.id)
	var talk := Rules.skill(pc, "persuasion")
	ok(M.voice_wear(key), "Imitate: the voice is put on")
	ok(not G.hostile_to_player("tm_gang") and not mate.hostile_now, "Borrowed Voice: their people take you for one of their own")
	ok(pc["statuses"].has("borrowed_voice") and G.voice_team("tm_gang") and G.voice_of(key), "status and script conditions voice_team / voice_of")
	ok(Rules.skill(pc, "persuasion") == talk + 15, "a borrowed voice persuades better (+15)")
	M.test_roll = 99.9
	M.voice_tick(5)
	ok(not M.voice_now().is_empty(), "a witness nearby, a kind roll: it holds")
	M.test_roll = 0.0
	M.voice_tick(5)
	ok(M.voice_now().is_empty() and G.hostile_to_player("tm_gang") and mate.hostile_now, "Borrowed Voice drawback: found out, they turn on you")
	ok(G.flag("voice_burned_tm_gang") and G.karma() < 0, "found out: they remember, and it costs you")
	ok(String(M.voice_why(key)).find("heard that trick") >= 0, "the same trick does not work on them twice")
	ok(int(st("borrowed_voice").get("cd", 0)) == 120, "the throat needs two hours")
	M.test_roll = -1.0
	# wearing off quietly, the owner in the room, striking them
	G.state["flags"].erase("voice_burned_tm_gang")
	st("borrowed_voice")["cd"] = 0
	M.voice_wear(key)
	M.test_roll = 99.9
	G.pass_time(31)
	ok(M.voice_now().is_empty() and logs("wears off") >= 1 and G.hostile_to_player("tm_gang") and not G.flag("voice_burned_tm_gang"), "after half an hour it wears off, nothing learned on either side")
	st("borrowed_voice")["cd"] = 0
	var owner2 := spawn("tm_ganger", 7, 4)
	M.voice_record(owner2.c)
	M.voice_wear(owner2.id)
	M.voice_tick(1)
	ok(M.voice_now().is_empty() and logs("hears their own voice") == 1, "Borrowed Voice drawback: the owner hears it and you are found out")
	G.state["flags"].erase("voice_burned_tm_gang")
	st("borrowed_voice")["cd"] = 0
	m._on_request("remove_actor", owner2.id)
	M.voice_wear(key)
	M.on_damage(c, p, mate, 5, {"dtype": "normal"}, {})
	ok(M.voice_now().is_empty() and G.flag("voice_burned_tm_gang"), "striking one of them ends the act for good")
	M.test_roll = -1.0
	# the HUD button opens the list of voices, WEAR and LET IT GO work
	G.state["flags"].erase("voice_burned_tm_gang")
	st("borrowed_voice")["cd"] = 0
	m._on_request("remove_actor", mate.id)
	bar.press("borrowed_voice")
	ok(gs.window_name == "mutations" and gs.window._sel == "borrowed_voice", "Imitate button: opens the voices in the mutations window")
	if gs.window_name == "mutations":
		var w = gs.window
		ok(w.voice_buttons.has(key) and not (w.voice_buttons[key] as Button).disabled, "a WEAR button for every usable voice")
		(w.voice_buttons[key] as Button).pressed.emit()
		ok(String(M.voice_now().get("id", "")) == key and w.voice_buttons.has("_drop"), "WEAR puts the voice on")
		(w.voice_buttons["_drop"] as Button).pressed.emit()
		ok(M.voice_now().is_empty(), "LET IT GO ends it")
	gs.close_window()
	m.paused = true
	mate = spawn("tm_ganger", 5, 6)
	# the voice of somebody who answers to a faction: heavy reputation loss
	G.state["flags"].erase("voice_burned_tm_gang")
	st("borrowed_voice")["cd"] = 0
	var agent := spawn("tm_ganger", 9, 2)
	agent.c["faction"] = "directorate"
	M.voice_record(agent.c)
	var rep0 := G.rep("directorate")
	M.voice_wear(agent.id)
	M.voice_tick(1)
	ok(G.rep("directorate") <= rep0 - 20, "Borrowed Voice drawback: found out by a faction, reputation falls hard (%d -> %d)" % [rep0, G.rep("directorate")])
	m._on_request("remove_actor", agent.id)
	# Ventriloquist
	G.state["flags"].erase("voice_burned_tm_gang")
	mut("borrowed_voice", 3, "ventriloquist")
	c.start(null, true)
	await my_turn()
	ok(String(M.voice_why(key)).find("fight") >= 0, "no imitation in the middle of a fight")
	if c.active:
		ok(bar.use("borrowed_voice", mate) and mate.c["statuses"].has("stunned"), "Ventriloquist: a thrown voice costs an enemy its turn")
	c.stop()

func t_shared_pain() -> void:
	var pc: Dictionary = G.player
	mut("shared_pain")
	var pal := spawn("tm_dummy", 3, 5, "player")
	pal.c["companion"] = true
	var hp0 := int(pc["hp"])
	ok(int(M.on_damage(c, null, pal, 20, {"dtype": "normal"}, {})) == 14, "Shared Pain: a companion takes 30% less")
	ok(int(pc["hp"]) == hp0 - 6, "Shared Pain drawback: you take that part, past your armour (%d)" % (hp0 - int(pc["hp"])))
	ok(logs("Shared Pain") >= 1, "the log names it")
	st("shared_pain")["active"] = false
	ok(int(M.on_damage(c, null, pal, 20, {"dtype": "normal"}, {})) == 20 and int(pc["hp"]) == hp0 - 6, "suppressed: nothing is shared")
	mut("shared_pain", 3, "two_way_street")
	var ph := int(pal.c["hp"])
	ok(int(M.on_damage(c, null, p, 20, {"dtype": "normal"}, {})) == 16 and int(pal.c["hp"]) == ph - 4, "Two-Way Street: a fifth of your own wounds goes to the companion")
	# through a real hit
	var g := spawn("tm_brawler", 4, 5)
	c.start(null, true)
	await my_turn()
	hp0 = int(pc["hp"])
	g.c["ap"] = 60
	for i in 4: await c.attack(g, pal)
	ok(int(pc["hp"]) < hp0, "a real blow against the companion arrives in you (%d -> %d)" % [hp0, int(pc["hp"])])
	c.stop()

func t_quiet_mind() -> void:
	var pc: Dictionary = G.player
	var r0 := Rules.resist(pc, "psychic")
	var wil := Rules.attr(pc, "WIL"); var cha := Rules.attr(pc, "CHA")
	mut("ironhide")
	var s1 := Rules.stability(pc)
	mut("quiet_mind")
	ok(Rules.resist(pc, "psychic") >= r0 + 39.0 and Rules.has_flag(pc, "fearless"), "Quiet Mind: +40% psychic resistance, no fear")
	ok(Rules.attr(pc, "WIL") == wil + 1 and Rules.stability(pc) > s1, "Quiet Mind: Will +1, and it steadies the other mutations (%d > %d)" % [Rules.stability(pc), s1])
	ok(Rules.attr(pc, "CHA") == cha - 1, "Quiet Mind drawback: Charisma -1")
	var pal: Dictionary = G.make_char("tm_dummy")
	pal["id"] = "t_pal"; pal["team"] = "player"; pal["companion"] = true; pal["loyalty"] = 50
	G.state["companions"].append(pal)
	G.changed.emit()
	pal["loyalty"] = 60
	G.changed.emit()
	ok(int(pal["loyalty"]) == 55, "Quiet Mind drawback: loyalty grows at half the pace (%d)" % int(pal["loyalty"]))
	pal["loyalty"] = 40
	G.changed.emit()
	ok(int(pal["loyalty"]) == 40, "losing loyalty is not softened")
	mut("quiet_mind", 3, "warm_silence")
	pal["loyalty"] = 50
	G.changed.emit()
	ok(int(pal["loyalty"]) == 50, "Warm Silence: loyalty grows normally again")
	G.state["companions"].clear()

# ================================================================ screenshots (tools/shot.sh is for maps; these need windows)
func _shots() -> void:
	var out := _arg("out", "/tmp/a08/shot")
	var pc: Dictionary = G.player
	await _reset()
	m.paused = false
	pc["mut_slots_bonus"] = 1
	if _arg("shots", "0") == "2":
		# the targeting mode of a hex ability (Leap): marked hexes and the hint line
		mut("tendon_coil", 3); mut("ironhide", 2); mut("echo_sense")
		block_tile(at(4, 4)); block_tile(at(4, 5))
		await wait(0.6)
		bar.press("tendon_coil")
		await wait(0.4)
		await _snap(out + "_target.png")
		bar.cancel_target()
		return
	mut("tendon_coil", 3); mut("ironhide", 2); mut("arc_nerves")
	pc["muts"]["borrowed_voice"] = {"lvl": 1, "active": false, "spec": "", "xp": 30}
	st("tendon_coil")["cd"] = 2
	st("ironhide")["xp"] = 180
	spawn("tm_bot", 7, 4)
	m.paused = true
	await wait(0.6)
	bar.press("arc_nerves")
	await wait(0.4)
	await _snap(out + "_hud.png")
	bar.cancel_target()
	G.ctx["mut_select"] = "tendon_coil"
	gs.open_window("mutations")
	await wait(0.5)
	await _snap(out + "_window.png")
	gs.close_window()
	gs.open_window("mutation_offer", {"id": "sunskin", "source": "radiation"})
	await wait(0.5)
	await _snap(out + "_offer.png")
	gs.close_window()
	give("coin", 500)
	G.mut_clinic(1.0)
	await wait(0.3)
	gs.window.select("ironhide")
	await wait(0.3)
	await _snap(out + "_clinic.png")
	gs.close_window()

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SHOT ", path)
