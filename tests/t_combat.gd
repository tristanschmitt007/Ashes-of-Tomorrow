extends Node
## Combat feature tests (headless):
##   timeout 300 godot --headless --path . -- --test=t_combat [--only=name,name] [--speed=8]
## Screenshots (xvfb):  ... -- --test=t_combat --shots=1 --out=/tmp/a21/shot
## Scenarios are built on an open field of the Eisenheim map with test-only actor and item templates.
var main
var gs: GameScreen
var m: MapView
var c: Combat
var p: Actor
var lg: Array = []
var fails: Array = []
var checks := 0
var B := Vector2i.ZERO                  # top-left of the open field (15 x 9)
var _touched: Array = []                # [tile, coverg, blocked] to restore
var _human := "tp_raider"

const TESTS := ["move", "aimed", "reload", "burst", "cover", "stray", "morale", "nonlethal", "statuses", "companions", "late",
	"rewards", "wear", "focus_queue", "focus_limits", "focus_charge", "focus_ambush", "focus_melee", "health",
	"provoke", "ai_melee", "ai_ranged", "ai_weapons", "ai_cornered", "ai_unreachable", "standoff", "blast", "hang"]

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

func log_at(sub: String) -> int:
	for i in lg.size():
		if String(lg[i]).find(sub) >= 0: return i
	return -1

func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func until(cond: Callable, max_s := 60.0) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func my_turn(max_s := 90.0) -> bool:
	## Waits until the player can act (or the fight is over).
	return await until(func(): return not c.active or (c.player_turn and not c.busy), max_s)

func pass_turn() -> void:
	c.end_turn()
	await get_tree().process_frame
	await my_turn()

func dist(a: Actor, b: Actor) -> int:
	return MapView.hex_dist(a.hex, b.hex)

func at(x: int, y: int) -> Vector2i:
	return B + Vector2i(x, y)

func spawn(tpl: String, x: int, y: int, team := "") -> Actor:
	G.spawn(tpl, B.x + x, B.y + y, team)
	return m.actors[-1]

func pm(extra := {}) -> void:
	## Player test modifiers; always with a big health reserve so that no scenario kills the player by accident.
	var d := {"max_hp": 500}
	d.merge(extra, true)
	G.player["mods"] = d

func gun() -> Dictionary:
	return G.player["eq"]["weapon"]

func refill() -> void:
	var inst = Rules.weapon_inst(G.player)
	if inst != null:
		var mag := int(Rules.weapon_of(inst).get("mag", 0))
		if mag > 0: inst["ammo"] = mag
		inst["cond"] = 100

func shoot(tgt: Actor, part := "torso", keep := false) -> bool:
	## One attack outside the turn structure: enough AP, full magazine.
	p.c["ap"] = 30
	if not keep: refill()
	return await c.attack(p, tgt, part)

func shot_lines(target_name: String) -> int:
	return logs("Kessler hits %s" % target_name) + logs("Kessler misses %s" % target_name)

func cover_tile(t: Vector2i, v := 40) -> void:
	_touched.append([t, m.coverg[m.ti(t)], m.blocked[m.ti(t)]])
	m.coverg[m.ti(t)] = v
	m.set_blocked(t, true)

func block_tile(t: Vector2i) -> void:
	_touched.append([t, m.coverg[m.ti(t)], m.blocked[m.ti(t)]])
	m.set_blocked(t, true)

func _defs() -> void:
	if DB.tex("chars/tp_raider.png") == null: _human = "tp_mara"
	var base := {"sprite": _human, "portrait": "m_raider", "level": 1, "attrs": {"STR": 5, "PER": 5, "END": 5, "AGI": 5, "LCK": 1}, "team": "hostile", "tags": ["human"], "desc": "Test actor."}
	var defs := {
		"t_dummy": {"name": "Straw Man", "hp_max": 3000, "ac_base": 0, "skills": {"unarmed": 1, "melee": 1}, "morale": 100, "flags": ["fearless"], "xp": 10},
		"t_gunner": {"name": "Gunner", "hp_max": 300, "skills": {"pistols": 90, "unarmed": 30}, "eq": {"weapon": "pistol_9mm"}, "inv": [["ammo_9mm", 24]], "flags": ["fearless"], "xp": 30},
		"t_brawler": {"name": "Knife Man", "hp_max": 300, "skills": {"melee": 90, "unarmed": 30}, "eq": {"weapon": "knife"}, "flags": ["fearless"], "xp": 30},
		"t_coward": {"name": "Coward", "hp_max": 40, "skills": {"melee": 60}, "eq": {"weapon": "knife"}, "morale": 0, "xp": 40},
		"t_villager": {"name": "Bystander", "hp_max": 60, "team": "t_village", "ai": "civilian", "xp": 5},
		"t_bot": {"name": "Tin Can", "hp_max": 6, "ac_base": 0, "tags": ["robot"], "flags": ["mechanical", "fearless"], "xp": 20},
	}
	for id in defs:
		var d: Dictionary = base.duplicate(true)
		d.merge(defs[id], true)
		DB.actors[id] = d
	DB.items["t_smg"] = {"name": "Test SMG", "type": "weapon", "icon": "pistol_9mm", "weight": 3, "value": 10, "desc": "Test burst weapon.",
		"weapon": {"skill": "pistols", "dmg": [2, 4], "ap": 5, "range": 14, "ammo": "ammo_9mm", "mag": 30, "burst": 3, "sfx": "shot_pistol", "sprite": "w_pistol"}}
	DB.items["t_launcher"] = {"name": "Test Launcher", "type": "weapon", "icon": "pistol_9mm", "weight": 6, "value": 10, "desc": "Test blast weapon.",
		"weapon": {"skill": "pistols", "dmg": [10, 14], "ap": 5, "range": 14, "ammo": "ammo_9mm", "mag": 4, "blast": 2, "dtype": "explosive", "sfx": "shot_shotgun", "sprite": "w_rifle"}}

func _find_open(wd: int, ht: int) -> Vector2i:
	var rects: Array = []
	for k in ["zones", "triggers", "exits"]:
		for z in m.def.get(k, []):
			rects.append(Rect2i(int(z["x"]) - 1, int(z["y"]) - 1, int(z.get("w", 1)) + 2, int(z.get("h", 1)) + 2))
	for y in range(2, m.h - ht - 2, 2):                 # even rows only: keeps the hex offsets of the scenarios stable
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

func _far_hex(min_d: int) -> Vector2i:
	for y in range(m.h - 3, 2, -1):
		for x in range(m.w - 3, 2, -1):
			var t := Vector2i(x, y)
			if not m.is_blocked(t) and not m.occ.has(t) and MapView.hex_dist(t, p.hex) >= min_d: return t
	return Vector2i(-1, -1)

func _reset() -> void:
	if c.active: c.stop()
	gs.close_window()
	m.paused = true                       # close_window unpauses; exploration AI must not start fights here
	await wait(1.2)                       # let coroutines of the previous scenario run out
	if c.active: c.stop()
	c.busy = false
	c.focus_running = false
	c.nonlethal = false
	c.aim_part = "torso"
	c.turn_limit = 20.0
	m.paused = true                       # no exploration AI: fights start only when a scenario starts them
	for e in _touched:
		m.coverg[m.ti(e[0])] = e[1]
		m.set_blocked(e[0], e[2] == 1)
	_touched = []
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	G.state["companions"].clear()
	G.state["hostile"] = {}
	G.state["karma"] = 0
	var pc: Dictionary = G.player
	for k in ["mods", "flags", "focus"]: pc.erase(k)
	for a in Rules.ATTRS: pc["attrs"][a] = 5
	pc["statuses"] = {}
	pc["eq"]["weapon"] = G.make_item("pistol_9mm", 1)
	pc["eq"]["weapon"]["ammo"] = 12
	pc["eq"].erase("weapon2")
	G.remove_item(pc, "ammo_9mm", 9999)
	G.add_item(pc, G.make_item("ammo_9mm", 60))
	pm()
	pc["hp"] = Rules.max_hp(pc)
	pc["ap"] = 0
	p.dead = false
	p.aware = false
	p.teleport(at(2, 4))
	p.rebuild()
	m._center_cam(true)
	lg.clear()

func _ready() -> void:
	await get_tree().process_frame
	var shots := _arg("shots", "0") == "1"
	Engine.time_scale = 1.0 if shots else float(_arg("speed", "8"))
	_defs()
	G.reset()
	G.settings["combat"] = 1
	G.settings["permadeath_companions"] = false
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
	m.set_weather("clear")
	m.paused = true
	for a in m.actors.duplicate():
		if a != p: m._on_request("remove_actor", a.id)
	B = _find_open(15, 9)
	print("FIELD ", B, " human sprite ", _human)
	if B.x < 0:
		print("COMBAT FAILED: no open field found on the map")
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
		seed(1000 + n)
		var f0 := fails.size()
		var t0 := Time.get_ticks_msec()
		print("TEST ", t)
		await call("t_" + t)
		print("  %s  (%d ms)" % ["ok" if fails.size() == f0 else "FAILED", Time.get_ticks_msec() - t0])
		if fails.size() != f0:
			for l in lg.slice(maxi(0, lg.size() - 14)): print("      log: ", l)
	await _reset()
	Engine.time_scale = 1.0
	print("CHECKS ", checks, "  FAILS ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "": print("COMBAT OK")
	elif fails.is_empty(): print("COMBAT PARTIAL OK (", only, ")")
	else: print("COMBAT FAILED")
	get_tree().quit()

# ================================================================ scenarios
func t_move() -> void:
	var d := spawn("t_dummy", 13, 4)
	c.start(null, true)
	var ap0 := int(p.c["ap"])
	ok(ap0 == Rules.max_ap(G.player), "full AP at the start of the turn (%d)" % ap0)
	await c.player_move(at(5, 4))
	ok(p.hex == at(5, 4) and int(p.c["ap"]) == ap0 - 3 and not c.busy, "walking 3 hexes costs 3 AP (left %d)" % int(p.c["ap"]))
	G.status_add(G.player, "crippled_leg")
	await c.player_move(at(6, 4))
	ok(p.hex == at(6, 4) and int(p.c["ap"]) == ap0 - 5, "a crippled leg makes every hex cost 2 AP (left %d)" % int(p.c["ap"]))
	G.player["statuses"].erase("crippled_leg")
	var rn := c.round_no
	await c.player_move(at(12, 5))
	ok(MapView.hex_dist(p.hex, at(6, 4)) == ap0 - 5, "a move longer than the AP allow goes as far as they last")
	ok(not c.player_turn or c.round_no > rn, "spending the last AP ends the turn")
	await my_turn()
	ok(c.active and d.hex != at(13, 4), "the enemy used its turn to approach")
	c.stop()

func t_aimed() -> void:
	var d := spawn("t_dummy", 6, 4)
	ok(c.attack_cost(p, true) == c.attack_cost(p, false) + 1, "aimed attack costs 1 AP more")
	ok(c.part_cost(p, "torso") == c.attack_cost(p, false) and c.part_cost(p, "eyes") == c.attack_cost(p, true), "part_cost: torso is unaimed, eyes aimed")
	pm({"to_hit": 10})
	var ct := c.chance(p, d, "torso"); var ch := c.chance(p, d, "head"); var ce := c.chance(p, d, "eyes"); var cl := c.chance(p, d, "legs")
	print("    chances torso/legs/head/eyes: ", ct, " ", cl, " ", ch, " ", ce)
	ok(ct > cl and cl > ch and ch >= ce, "hit chance: torso > legs > head >= eyes")
	ok(ct >= 95 or ch <= 5 or ct - ch == 35, "head is 35 points harder than the torso")
	pm({"to_hit": 300, "crit": 300})
	for part_status in [["legs", "crippled_leg"], ["eyes", "blind"], ["arms", "crippled_arm"]]:
		for i in 16:
			await shoot(d, part_status[0])
			if d.c["statuses"].has(part_status[1]): break
		ok(d.c["statuses"].has(part_status[1]), "aimed hits at the %s cause %s" % part_status)
		ok(logs("Kessler hits Straw Man in the %s" % part_status[0]) > 0, "log names the body part (%s)" % part_status[0])
	ok(Rules.move_cost(d.c) == 2, "crippled leg: movement costs 1 AP more (is %d)" % Rules.move_cost(d.c))
	ok(Rules.mod(d.c, "to_hit") <= -60, "blind + crippled arm reduce accuracy (mod %d)" % int(Rules.mod(d.c, "to_hit")))
	ok(logs("(critical)") > 0, "criticals are logged")
	var g := spawn("t_gunner", 6, 6)
	ok(Rules.weapon_inst(g.c) != null, "gunner starts armed")
	for i in 16:
		await shoot(g, "hands")
		if Rules.weapon_inst(g.c) == null: break
	ok(Rules.weapon_inst(g.c) == null, "aimed hits at the hands disarm")
	var has_gun := false
	for it in g.c["inv"]:
		if it["id"] == "pistol_9mm": has_gun = true
	ok(has_gun, "the disarmed weapon is in the victim's pack")
	# head hit that stuns (injury applied through the hit pipeline)
	c._apply_hit(p, g, {"dmg": 2, "crit": true, "status": "stunned", "absorbed": 0, "dtype": "normal"}, "head", Rules.weapon(G.player))
	ok(g.c["statuses"].has("stunned"), "a stunning head hit sets the status")
	ok(logs("Kessler hits Gunner in the head for 2 (critical).") == 1, "exact log line of an aimed critical")

func t_reload() -> void:
	var d := spawn("t_dummy", 10, 4)
	c.start(null, true)
	ok(c.active and c.player_turn and c.current == p, "fight opened by the player: player acts first")
	var inst := gun()
	inst["ammo"] = 0
	var ap0 := int(p.c["ap"])
	var r: bool = await c.attack(p, d, "torso")
	ok(not r and logs("Click. Empty.") == 1 and int(p.c["ap"]) == ap0, "empty weapon: no shot, no AP spent, message")
	var pack0 := G.count_item(G.player, "ammo_9mm")
	c.player_reload()
	ok(int(inst["ammo"]) == 12, "reload fills the magazine (is %d)" % int(inst["ammo"]))
	ok(G.count_item(G.player, "ammo_9mm") == pack0 - 12, "reload takes rounds from the pack")
	ok(int(p.c["ap"]) == ap0 - 2, "reload costs 2 AP in combat")
	ok(logs("Kessler reloads.") == 1, "reload is logged")
	c.player_reload()
	ok(logs("fully loaded") == 1 and int(p.c["ap"]) == ap0 - 2, "reloading a full weapon costs nothing")
	# partial reload and no ammunition
	inst["ammo"] = 0
	G.remove_item(G.player, "ammo_9mm", 9999)
	G.add_item(G.player, G.make_item("ammo_9mm", 5))
	c.player_reload()
	ok(int(inst["ammo"]) == 5 and G.count_item(G.player, "ammo_9mm") == 0, "partial reload with the last rounds")
	inst["ammo"] = 0
	p.c["ap"] = 5
	c.player_reload()
	ok(logs("You have no") == 1 and int(inst["ammo"]) == 0 and int(p.c["ap"]) == 5, "no ammunition: message, nothing spent")
	# not enough AP
	G.add_item(G.player, G.make_item("ammo_9mm", 12))
	p.c["ap"] = 1
	c.player_reload()
	ok(int(inst["ammo"]) == 0 and logs("Not enough action points") == 1, "reload refused with 1 AP")
	c.stop()

func t_burst() -> void:
	var d := spawn("t_dummy", 6, 4)
	G.player["eq"]["weapon"] = G.make_item("t_smg", 1)
	var inst := gun()
	inst["ammo"] = 30
	p.c["ap"] = 20
	var r: bool = await c.attack(p, d, "torso")
	ok(r and int(inst["ammo"]) == 27, "burst uses 3 rounds (left %d)" % int(inst["ammo"]))
	ok(shot_lines("Straw Man") == 3, "burst resolves 3 shots (lines %d)" % shot_lines("Straw Man"))
	ok(int(p.c["ap"]) == 15, "burst costs the weapon's AP once")
	inst["ammo"] = 2
	lg.clear()
	await c.attack(p, d, "torso")
	ok(int(inst["ammo"]) == 0 and shot_lines("Straw Man") == 2, "short burst with the last 2 rounds")
	ok(float(inst["cond"]) < 100.0, "burst wears the weapon")

func t_cover() -> void:
	var d := spawn("t_dummy", 8, 4)
	var base := 0
	for th in [0, 20, -20, 40, -40]:
		pm({"to_hit": th})
		base = c.chance(p, d, "torso")
		if base >= 50 and base <= 90: break
	ok(m.cover_between(p.hex, d.hex) == 0, "open field: no cover")
	cover_tile(at(7, 4), 40)
	ok(m.cover_between(p.hex, d.hex) == 40, "prop next to the target on the line of fire gives cover")
	var with := c.chance(p, d, "torso")
	print("    chance without / with cover: ", base, " / ", with)
	ok(with == maxi(5, base - 40), "cover lowers the hit chance by its value")
	ok(c.can_attack(p, d) == "", "low cover does not block the line of fire")
	# a real shot from behind cover is possible and resolves
	var r: bool = await shoot(d, "torso")
	ok(r and shot_lines("Straw Man") == 1, "shot at a target in cover resolves")
	# opaque obstacle: no line of fire
	m.opaque[m.ti(at(5, 4))] = 1
	ok(c.can_attack(p, d) == "No line of fire." and c.chance(p, d, "torso") == 0, "opaque obstacle blocks ranged attacks")
	m.opaque[m.ti(at(5, 4))] = 0

func t_stray() -> void:
	var d := spawn("t_dummy", 8, 4)
	var v := spawn("t_villager", 9, 4)
	ok(not v.hostile_now and dist(v, d) == 1, "bystander is neutral and next to the target")
	pm({"to_hit": -300})
	ok(c.chance(p, d, "torso") == 5, "hit chance floor is 5%")
	var hp0 := int(v.c["hp"])
	for i in 80:
		await shoot(d, "torso")
		if logs("The stray shot hits Bystander!") > 0: break
	ok(logs("The stray shot hits Bystander!") > 0, "missed shots can hit somebody next to the target")
	ok(int(v.c["hp"]) < hp0 or v.dead, "the stray shot does damage")
	ok(G.state["hostile"].get("t_village", false) == true, "hitting a bystander turns their team hostile")
	ok(int(G.state["karma"]) < 0, "hitting a bystander costs karma")
	# friendly fire on a companion: no hostility
	m._on_request("remove_actor", v.id)
	G.add_companion("mara_voss")
	var mara: Actor = m._add_actor(G.state["companions"][0], at(9, 4), {"id": "mara_voss"}, 2)
	var karma0 := int(G.state["karma"])
	var mhp := int(mara.c["hp"])
	mara.c["hp_max"] = 400; mara.c["hp"] = 400; mhp = 400
	for i in 80:
		await shoot(d, "torso")
		if logs("The stray shot hits Mara Voss!") > 0: break
	ok(logs("The stray shot hits Mara Voss!") > 0, "friendly fire: a stray shot can hit a companion")
	ok(int(mara.c["hp"]) < mhp, "friendly fire hurts")
	ok(not mara.hostile_now and mara.c["team"] == "player" and int(G.state["karma"]) == karma0, "friendly fire does not turn the companion hostile")

func t_morale() -> void:
	# --- flee: a coward with allies runs when badly hurt
	var cw := spawn("t_coward", 6, 4)
	spawn("t_dummy", 9, 2); spawn("t_dummy", 9, 6)
	c.start(null, true)
	var w := Rules.weapon(G.player)
	c._apply_hit(p, cw, {"dmg": 31, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w)
	for i in 30:
		if cw.c.get("ai_state", "") == "flee": break
		c._apply_hit(p, cw, {"dmg": 0, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w)
	ok(cw.c.get("ai_state", "") == "flee" and not cw.c.get("surrendered", false), "badly hurt coward with allies flees")
	ok(logs("Coward turns and runs.") == 1, "fleeing is logged once")
	var d0 := dist(p, cw)
	await pass_turn()
	ok(dist(p, cw) > d0 + 2, "fleeing enemy runs away (distance %d -> %d)" % [d0, dist(p, cw)])
	ok(logs("Coward hits Kessler") + logs("Coward misses Kessler") == 0, "fleeing enemy does not attack")
	c.stop()
	# --- a fight against runaways only ends by itself
	await _reset()
	cw = spawn("t_coward", 6, 4)
	cw.c["ai_state"] = "flee"
	cw.c["hp"] = 5
	c.start(null, true)
	ok(c.active, "fight with a runaway nearby starts")
	for i in 6:
		if not c.active: break
		await pass_turn()
	ok(not c.active and not cw.dead and dist(p, cw) > 14, "fight ends when the last enemy has run off (distance %d)" % dist(p, cw))
	ok(logs("Combat ends.") == 1, "end of the fight is logged")
	c.start(cw, false)
	ok(not c.active, "a runaway far off does not restart the fight")
	# --- and with the map alive it does not come back to pick one: the player walks about undisturbed
	var begun := [0]
	var count := func(): begun[0] += 1
	c.started.connect(count)
	p.teleport(m.free_hex_near(cw.hex + Vector2i(-4, 0)))
	var d1 := dist(p, cw)
	ok(d1 <= 7 and cw.hostile_now and m.los(cw.hex, p.hex), "(the player walks up to the wounded runaway: %d steps, in plain sight)" % d1)
	m.paused = false
	await wait(2.5)
	m.paused = true
	c.started.disconnect(count)
	ok(begun[0] == 0 and not c.active, "a wounded runaway that sees the player starts no fight (%d begun)" % begun[0])
	ok(not cw.dead and dist(p, cw) > d1, "it keeps away instead (distance %d -> %d)" % [d1, dist(p, cw)])
	p.teleport(m.free_hex_near(cw.hex + Vector2i(-4, 0)))      # on wide land it has got far away by now
	c.start(null, true)
	ok(c.active, "attacking it starts a fight as always")
	c.stop()
	# --- surrender: alone, human, intimidated
	await _reset()
	cw = spawn("t_coward", 6, 4)
	pm({"skill_intimidation": 300})
	var xp0 := int(G.player["xp"])
	c.start(null, true)
	c._apply_hit(p, cw, {"dmg": 31, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w)
	for i in 30:
		if cw.c.get("surrendered", false): break
		c._apply_hit(p, cw, {"dmg": 0, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w)
	ok(cw.c.get("surrendered", false) and not cw.hostile_now, "lone badly hurt human surrenders to an intimidating player")
	ok(Rules.weapon_inst(cw.c) == null and cw.c["inv"].size() > 0, "surrendering drops the weapon into the pack")
	ok(logs("Coward throws down their weapon and surrenders.") == 1, "surrender is logged")
	ok(int(G.player["xp"]) == xp0 + 40, "surrender gives the full experience (got %d)" % (int(G.player["xp"]) - xp0))
	ok(int(G.state["karma"]) == 0, "accepting a surrender costs no karma")
	c._check_end()
	ok(not c.active, "fight ends when the last enemy surrendered")
	# killing the surrendered: no second reward, karma loss, and they fight back first
	pm({"to_hit": 300, "dmg_pct": 900})
	for i in 6:
		await shoot(cw, "torso")
		if cw.dead: break
	ok(cw.dead, "a surrendered enemy can still be killed")
	ok(int(G.player["xp"]) == xp0 + 40, "no second experience reward for killing the surrendered")
	ok(int(G.state["karma"]) < 0, "attacking the surrendered costs karma")
	if c.active: c.stop()

func t_nonlethal() -> void:
	c.nonlethal = true
	G.player["eq"].erase("weapon")
	pm({"to_hit": 300, "melee_dmg": 80})
	var t := spawn("t_dummy", 3, 4)
	t.c["hp_max"] = 10; t.c["hp"] = 10
	var xp0 := int(G.player["xp"])
	var kills0 := int(G.state["stats"]["kills"])
	for i in 8:
		await shoot(t, "torso")
		if t.c.get("unconscious", false): break
	ok(t.c.get("unconscious", false) and not t.dead and int(t.c["hp"]) == 1, "non-lethal unarmed blow knocks out instead of killing")
	ok(logs("Straw Man is knocked out.") == 1, "knock-out is logged")
	ok(int(G.player["xp"]) == xp0 + 8, "knock-out gives 80%% experience (got %d)" % (int(G.player["xp"]) - xp0))
	ok(not t.hostile_now and c.enemies_of(p).is_empty(), "the unconscious are out of the fight")
	ok(int(G.state["karma"]) == 0, "sparing an enemy costs no karma")
	await shoot(t, "torso"); await shoot(t, "torso")
	ok(not t.dead and int(G.player["xp"]) == xp0 + 8 and int(G.state["stats"]["kills"]) == kills0 + 1, "hitting the unconscious again gives nothing more")
	# machines cannot be knocked out
	var bot := spawn("t_bot", 2, 5)
	ok(dist(p, bot) == 1, "robot stands next to the player")
	for i in 8:
		await shoot(bot, "torso")
		if bot.dead: break
	ok(bot.dead and not bot.c.get("unconscious", false), "machines are destroyed, not knocked out")
	# firearms always kill
	G.player["eq"]["weapon"] = G.make_item("pistol_9mm", 1)
	var t2 := spawn("t_dummy", 6, 4)
	t2.c["hp_max"] = 3; t2.c["hp"] = 3
	for i in 8:
		await shoot(t2, "torso")
		if t2.dead: break
	ok(t2.dead, "non-lethal mode does not apply to firearms")

func t_statuses() -> void:
	var d := spawn("t_dummy", 6, 4)
	c.start(null, true)
	G.status_add(d.c, "bleeding", 3)
	G.status_add(d.c, "stunned", 1)
	G.status_add(G.player, "bleeding", 2)
	var hp0 := int(d.c["hp"])
	var php := int(G.player["hp"])
	var hex0 := d.hex
	await pass_turn()
	ok(int(d.c["hp"]) == hp0 - 2, "bleeding costs 2 health at the start of the victim's turn")
	ok(int(d.c["statuses"].get("bleeding", 0)) == 2 and not d.c["statuses"].has("stunned"), "status durations count down, stun ends")
	ok(d.hex == hex0 and logs("Straw Man hits") + logs("Straw Man misses") == 0, "a stunned enemy loses its turn")
	ok(int(G.player["hp"]) == php - 2 and logs("Kessler suffers 2 damage from Bleeding.") == 1, "the player bleeds too, with a log line")
	ok(int(G.player["statuses"].get("bleeding", 0)) == 1, "player status counts down")
	var base := c.chance(p, d, "torso")
	G.status_add(d.c, "knockdown", 1)
	ok(c.chance(p, d, "torso") == mini(95, base + 20), "knocked down targets are easier to hit")
	d.c["statuses"].erase("knockdown")
	# stunned player loses the turn
	G.status_add(G.player, "stunned", 1)
	var rn := c.round_no
	c.end_turn()
	await until(func(): return not c.active or (c.round_no >= rn + 2 and c.player_turn and not c.busy), 90.0)
	ok(logs("Kessler loses the turn") == 1, "a stunned player loses the turn")
	ok(c.active and c.player_turn and not G.player["statuses"].has("stunned"), "the fight goes on after the lost turn")
	# bleeding to death: the fight ends, credit to whoever wounded the victim
	d.c["hp"] = 1
	G.status_add(d.c, "bleeding", 3)
	d.set_meta("last_att", p)
	var xp0 := int(G.player["xp"])
	c.end_turn()
	await until(func(): return not c.active, 30.0)
	ok(d.dead and not c.active, "an enemy that bleeds out dies and the fight ends")
	ok(int(G.player["xp"]) == xp0 + 10, "experience for an enemy that bled out from the player's wounds")

func t_companions() -> void:
	G.add_companion("mara_voss")
	ok(G.state["companions"].size() == 1, "Mara joins")
	var mara: Actor = m._add_actor(G.state["companions"][0], at(2, 5), {"id": "mara_voss"}, 2)
	var h1 := spawn("mutant_hound", 10, 3)
	var h2 := spawn("mutant_hound", 10, 5)
	var xp0 := int(G.player["xp"])
	c.start(null, false)
	ok(c.active and c.order.has(mara) and c.order.has(h1) and c.order.has(h2), "companion and both hounds are in the turn order")
	await fight(30)
	ok(not c.active, "the fight with a companion comes to an end (round %d)" % c.round_no)
	var dead := 0
	for h in [h1, h2]:
		if h.dead: dead += 1
		ok(h.dead or (h.c.get("ai_state", "") == "flee" and dist(p, h) > 14), "hound is dead or has run off")
	# (a hound that turned and ran may still have been brought down while it ran)
	var ran := logs("Ash Hound turns and runs.")
	ok(ran >= 2 - dead and ran <= 2, "a hound that loses heart is announced (%d got away, %d announced)" % [2 - dead, ran])
	ok(logs("Mara Voss hits Ash Hound") + logs("Mara Voss misses Ash Hound") > 0, "the companion attacks the enemies")
	ok(not mara.hostile_now and logs("Mara Voss misses Kessler") == 0 and logs("Mara Voss hits Kessler") == logs("The stray shot hits Kessler!"),
		"the companion never aims at the player (only a stray shot can hit: %d)" % logs("The stray shot hits Kessler!"))
	ok(int(G.player["xp"]) == xp0 + 55 * dead, "kills of the whole party give experience (got %d for %d kills)" % [int(G.player["xp"]) - xp0, dead])
	# a companion that goes down gets back up after the fight
	var d := spawn("t_dummy", 10, 4)
	c.start(null, true)
	c.kill(mara, d)
	ok(mara.dead and logs("Mara Voss is down and will recover after the fight.") == 1, "a downed companion is announced as recoverable")
	ok(G.state["companions"].size() == 1, "a downed companion stays in the party")
	c.stop()
	ok(not mara.dead and int(mara.c["hp"]) > 0 and m.occ.get(mara.hex) == mara, "the companion gets back up when the fight is over")
	ok(logs("Mara Voss gets back up") == 1 and G.alive("mara_voss"), "recovery is logged and the companion counts as alive")

func fight(max_rounds := 25) -> void:
	## Plays the player's turns: shoot the nearest enemy, reload when empty, otherwise end the turn.
	var guard := 0
	while c.active and c.round_no <= max_rounds and guard < 20000:
		guard += 1
		await get_tree().process_frame
		if not c.active: break
		if not (c.player_turn and not c.busy): continue
		var tgt: Actor = null
		for e in c.enemies_of(p):
			if tgt == null or dist(p, e) < dist(p, tgt): tgt = e
		if tgt == null:
			c.end_turn()
			continue
		var inst = Rules.weapon_inst(G.player)
		if inst != null and int(inst.get("ammo", 0)) <= 0 and int(p.c["ap"]) >= 2 and G.count_item(G.player, "ammo_9mm") > 0:
			c.player_reload()
			continue
		if c.can_attack(p, tgt) == "" and int(p.c["ap"]) >= c.attack_cost(p, false) and (inst == null or int(inst.get("ammo", 0)) > 0):
			await c.player_attack(tgt, "torso")
		else:
			c.end_turn()

func t_late() -> void:
	var d := spawn("t_dummy", 8, 4)
	var fh := _far_hex(32)
	G.spawn("mutant_hound", fh.x, fh.y, "")
	var far: Actor = m.actors[-1]
	ok(dist(p, far) > 22, "second pack starts far away (%d hexes)" % dist(p, far))
	c.start(null, true)
	ok(c.active and c.order.has(d) and not c.order.has(far), "a hostile far away is not part of the fight at first")
	far.teleport(at(13, 4))
	var rn := c.round_no
	for i in 3:
		if c.order.has(far): break
		await pass_turn()
	ok(c.order.has(far) and far.aware, "a hostile that comes into sight joins at the start of the next round")
	ok(logs("Ash Hound joins the fight.") == 1, "late joiners are announced")
	ok(c.round_no > rn, "joining happened at a round change")
	var hp0 := int(G.player["hp"])
	var d0 := dist(p, far)
	await pass_turn()
	ok(dist(p, far) < d0 or int(G.player["hp"]) < hp0 or logs("Ash Hound misses Kessler") > 0, "the late joiner takes its turn (moves or attacks)")
	c.stop()

func t_rewards() -> void:
	var h := spawn("mutant_hound", 5, 4)
	pm({"to_hit": 300, "dmg_pct": 900})
	var xp0 := int(G.player["xp"])
	var kills0 := int(G.state["stats"]["kills"])
	var best0 := int(G.state["bestiary"].get("mutant_hound", 0))
	var ended := [false]
	c.ended.connect(func(): ended[0] = true, CONNECT_ONE_SHOT)
	c.start(null, true)
	ok(logs("Combat begins.") == 1, "start of the fight is logged")
	for i in 10:
		if not c.active: break
		await my_turn()
		if not c.active: break
		refill()
		await c.player_attack(h, "torso")
	ok(h.dead, "the hound is dead")
	ok(not c.active and ended[0], "killing the last enemy ends the fight (signal `ended`)")
	ok(logs("Ash Hound dies.") == 1 and logs("Combat ends.") == 1, "death and end of the fight are logged")
	ok(log_at("Ash Hound dies.") < log_at("Combat ends."), "log order: death, then end")
	ok(int(G.player["xp"]) == xp0 + 55 and logs("+55 XP") == 1, "experience for the kill (got %d)" % (int(G.player["xp"]) - xp0))
	ok(int(G.state["stats"]["kills"]) == kills0 + 1, "kill counter")
	ok(int(G.state["bestiary"].get("mutant_hound", 0)) == best0 + 1, "bestiary entry")
	ok(G.flag("dead_" + h.id) == true, "death flag for scripts")
	ok(m.occ.get(h.hex) != h, "the corpse does not block its hex")
	ok(int(G.player["ap"]) == 0 and not c.player_turn and not c.busy and c.order.is_empty(), "combat state is cleaned up")
	ok(not m.in_combat, "map is back in exploration mode")

func t_wear() -> void:
	var d := spawn("t_dummy", 6, 4)
	var inst := gun()
	for i in 4: await shoot(d, "torso", true)
	var c1 := float(inst["cond"])
	print("    condition after 4 shots: ", c1)
	ok(c1 < 100.0 and c1 >= 100.0 - 4 * 0.7 - 0.001, "every shot wears the weapon a little")
	ok(int(inst["ammo"]) == 8, "4 shots used 4 rounds")
	pm({"wear_pct": 100})
	await shoot(d, "torso", true)
	ok(is_equal_approx(float(inst["cond"]), c1), "wear_pct 100 stops wear")
	pm()
	inst["cond"] = 0.05
	await shoot(d, "torso", true)
	ok(float(inst["cond"]) == 0.0 and logs("breaks.") == 1, "a worn-out weapon breaks, with a message")
	p.c["ap"] = 30
	var a0 := int(inst["ammo"])
	var r: bool = await c.attack(p, d, "torso")
	ok(not r and logs("is broken.") == 1 and int(inst["ammo"]) == a0 and int(p.c["ap"]) == 30, "a broken weapon cannot fire and costs nothing")

func focus_win() -> Control:
	return gs.window if gs.window_name == "focus" else null

func t_focus_queue() -> void:
	var d := spawn("t_dummy", 6, 4)
	G.player["attrs"]["AGI"] = 10
	c.start(null, true)
	ok(int(p.c["ap"]) == 10, "AGI 10 gives 10 AP (is %d)" % int(p.c["ap"]))
	m.hover_actor = null
	gs.hud.focus_hover(true)
	var w := focus_win()
	ok(w != null, "V / AIM opens the FOCUS window on the nearest visible hostile")
	if w == null: return
	ok(w._tgt == d and w._part_btn.size() == 6, "window shows the target and six body parts")
	for part in ["head", "eyes", "torso", "arms", "hands", "legs"]:
		ok(w._part_lbl[part]["ch"].text == "%d%%" % c.chance(p, d, part), "row %s shows the hit chance from the rules" % part)
		ok(w._part_lbl[part]["ap"].text == str(c.part_cost(p, part)), "row %s shows the AP cost" % part)
		ok(String(w._part_lbl[part]["fx"].text) != "", "row %s describes the effect" % part)
	ok(String(w._part_lbl["eyes"]["fx"].text).find("blind") >= 0 and String(w._part_lbl["hands"]["fx"].text).find("disarm") >= 0, "effects come from Rules.PARTS")
	w._part_btn["head"].pressed.emit()
	ok(w.queue.size() == 1 and w.total_ap() == 5, "clicking a part queues a shot (AP total %d)" % w.total_ap())
	ok(w.add_part("legs") and w.total_ap() == 10, "second aimed shot: running AP total 10")
	ok(not w.add_part("torso") and w.queue.size() == 2, "no shot beyond the available AP")
	ok(String(w._note.text).find("action points") >= 0, "the window says why")
	w.remove_at(0)
	ok(w.queue.size() == 1 and w.queue[0]["part"] == "legs" and w.total_ap() == 5, "clicking a queue entry removes it")
	ok(w._rows.get_child_count() >= 1, "queue list is shown")
	var ev := InputEventKey.new()
	ev.keycode = KEY_3; ev.pressed = true
	w._unhandled_key_input(ev)
	ok(w.queue.size() == 2 and w.queue[1]["part"] == "torso" and w.total_ap() == 9, "key 3 queues a torso shot (4 AP)")
	ev.keycode = KEY_BACKSPACE
	w._unhandled_key_input(ev)
	ok(w.queue.size() == 1, "Backspace removes the last queued shot")
	ok(not w._exec.disabled, "EXECUTE is available with a valid queue")
	# cancel costs nothing
	var ammo0 := int(gun()["ammo"])
	gs.close_window()
	await get_tree().process_frame
	ok(int(p.c["ap"]) == 10 and int(gun()["ammo"]) == ammo0 and c.player_turn, "CANCEL costs nothing")
	ok(shot_lines("Straw Man") == 0, "CANCEL fires nothing")
	# execute: head, then legs
	pm({"to_hit": 300})
	gs.open_window("focus", d)
	w = focus_win()
	w.add_part("head"); w.add_part("legs")
	w._exec.pressed.emit()
	ok(gs.window == null, "EXECUTE closes the window")
	ok(c.focus_running, "the queue is being fired")
	await until(func(): return not c.focus_running, 30.0)
	ok(int(gun()["ammo"]) == ammo0 - 2, "two queued shots used two rounds")
	ok(shot_lines("Straw Man") == 2, "two queued shots resolved (lines %d)" % shot_lines("Straw Man"))
	var hi := log_at("Kessler hits Straw Man in the head"); var li := log_at("Kessler hits Straw Man in the legs")
	ok(hi < 0 or li < 0 or hi < li, "shots are fired in queue order")
	ok(hi >= 0 or li >= 0, "at least one of two 95% shots hit")
	ok(int(p.c["ap"]) == 0, "the queue spent its AP total")
	c.stop()

func t_focus_limits() -> void:
	G.player["attrs"]["AGI"] = 10
	var d := spawn("t_dummy", 6, 4)
	c.start(null, true)
	# only one round loaded
	gun()["ammo"] = 1
	gs.open_window("focus", d)
	var w := focus_win()
	ok(w.add_part("torso"), "one round: one shot can be queued")
	ok(not w.add_part("torso") and String(w._note.text).find("rounds") >= 0, "no second shot without a second round")
	gs.close_window()
	# the queue stops when the target dies
	var d2 := spawn("t_dummy", 6, 6)
	d2.c["hp_max"] = 1; d2.c["hp"] = 1
	pm({"to_hit": 300})
	refill()
	lg.clear()
	gs.open_window("focus", d2)
	w = focus_win()
	ok(w.add_part("torso") and w.add_part("torso"), "two torso shots fit into 10 AP")
	ok(w.total_ap() == 8, "torso shots cost the unaimed price (total %d)" % w.total_ap())
	w._exec.pressed.emit()
	await until(func(): return not c.focus_running, 30.0)
	ok(d2.dead, "the weak target is dead")
	var die := log_at("Straw Man dies.")
	var after := 0
	for i in range(die + 1, lg.size()):
		if String(lg[i]).begins_with("Kessler hits") or String(lg[i]).begins_with("Kessler misses"): after += 1
	ok(die >= 0 and after == 0, "no shot is fired after the target died")
	ok(int(gun()["ammo"]) == 12 - shot_lines("Straw Man"), "rounds used = shots fired (%d)" % shot_lines("Straw Man"))
	ok(c.active and (c.player_turn or int(p.c["ap"]) == 0), "the fight goes on against the other enemy")
	# out of AP after queueing: a shot that became impossible stops the queue
	await my_turn()
	p.c["ap"] = 10
	refill()
	lg.clear()
	var fired: int = await c.focus_execute(d, [{"part": "torso"}, {"part": "head"}, {"part": "legs"}])
	ok(fired == 2 and shot_lines("Straw Man") == 2, "queue stops when the next shot is not affordable (fired %d)" % fired)
	ok(logs("FOCUS stopped after 2 of 3") == 1, "the interruption is logged")
	# not the player's turn: nothing happens
	await until(func(): return c.active and not c.player_turn, 10.0)
	var f2: int = await c.focus_execute(d, [{"part": "torso"}])
	ok(f2 == 0, "FOCUS cannot fire during an enemy turn")
	c.stop()

func t_focus_charge() -> void:
	G.player["attrs"]["AGI"] = 10
	var d := spawn("t_dummy", 6, 4)
	var w0 := Rules.weapon(G.player)
	ok(c.focus_charge() == 0 and not c.focus_full(), "Focus charge starts empty")
	c._apply_hit(p, d, {"dmg": 1, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w0)
	ok(c.focus_charge() == Combat.FOCUS_HIT, "a hit landed builds charge (%d)" % c.focus_charge())
	c._apply_hit(d, p, {"dmg": 1, "crit": false, "status": "", "absorbed": 0, "dtype": "normal"}, "torso", w0)
	ok(c.focus_charge() == Combat.FOCUS_HIT + Combat.FOCUS_TAKEN, "a hit taken builds charge (%d)" % c.focus_charge())
	ok(int(G.player.get("focus", -1)) == c.focus_charge(), "the charge lives in the player dictionary (saved with the game)")
	c.start(null, true)
	gs.open_window("focus", d)
	var w := focus_win()
	w.add_part("torso")
	w.set_decisive(0)
	ok(not w.queue[0]["decisive"], "no DECISIVE mark without a full charge")
	ok(is_equal_approx(w._charge_bar.value, float(c.focus_charge())), "the window shows the charge as a bar")
	gs.close_window()
	for i in 10: c.focus_gain(Combat.FOCUS_HIT)
	ok(c.focus_full() and c.focus_charge() == Combat.FOCUS_MAX and logs("Focus charge is full") == 1, "the charge caps at full and announces it once")
	pm({"to_hit": 300})
	var crits := 0
	var hits := 0
	for round_i in 5:
		await my_turn()
		p.c["ap"] = 10
		refill()
		G.player["focus"] = Combat.FOCUS_MAX
		lg.clear()
		gs.open_window("focus", d)
		w = focus_win()
		w.add_part("torso"); w.add_part("torso")
		w.set_decisive(1)
		ok(w.queue[1]["decisive"] and not w.queue[0]["decisive"], "one queued shot is marked DECISIVE")
		w.set_decisive(0)
		ok(w.queue[0]["decisive"] and not w.queue[1]["decisive"], "the mark moves, only one shot can be DECISIVE")
		w._exec.pressed.emit()
		await until(func(): return not c.focus_running, 30.0)
		ok(logs("DECISIVE shot.") == 1, "the decisive shot is announced")
		var first := ""
		for l in lg:
			if String(l).begins_with("Kessler hits Straw Man") or String(l).begins_with("Kessler misses Straw Man"):
				first = l
				break
		if first.begins_with("Kessler hits"):
			hits += 1
			if first.find("(critical)") >= 0: crits += 1
			# the decisive hit itself builds no charge; the normal second shot may (if it hit)
			ok(c.focus_charge() == Combat.FOCUS_HIT * (logs("Kessler hits Straw Man") - 1), "the charge is spent by the decisive shot (now %d)" % c.focus_charge())
		else:
			ok(c.focus_charge() <= Combat.FOCUS_HIT, "the charge is spent even when the decisive shot misses")
		if hits >= 3: break
	ok(hits >= 1 and crits == hits, "a DECISIVE shot that hits is always critical (%d of %d)" % [crits, hits])
	c.stop()

func t_focus_ambush() -> void:
	# --- a neutral target outside combat
	var v := spawn("t_villager", 6, 4)
	var v2 := spawn("t_villager", 9, 6)
	ok(not c.active and not v.hostile_now, "bystander is not hostile, no fight running")
	gs.open_window("focus", v)
	var w := focus_win()
	ok(w != null and w.budget() == Rules.max_ap(G.player), "outside combat the queue plans with a full turn of AP")
	ok(String(w._note.text).find("not hostile") >= 0, "the window warns before attacking a neutral")
	ok(w.add_part("torso") and not w._exec.disabled, "a shot can be queued outside combat")
	var ammo0 := int(gun()["ammo"])
	w._exec.pressed.emit()
	ok(c.active, "EXECUTE on a neutral starts combat")
	ok(c.current == p and c.order[0] == p, "the player acts first (ambush)")
	ok(G.state["hostile"].get("t_village", false) == true and v.hostile_now and v2.hostile_now, "the victim's whole team turns hostile")
	ok(int(G.state["karma"]) == -5, "attacking a neutral costs karma (is %d)" % int(G.state["karma"]))
	ok(c.order.has(v2), "the victim's friends join the fight")
	await until(func(): return not c.focus_running, 30.0)
	ok(int(gun()["ammo"]) == ammo0 - 1 and shot_lines("Bystander") == 1, "the queued shot was fired")
	ok(log_at("Combat begins.") >= 0 and log_at("Combat begins.") < maxi(log_at("Kessler hits Bystander"), log_at("Kessler misses Bystander")), "log: combat begins, then the shot")
	c.stop()
	# --- never at the own party
	await _reset()
	G.add_companion("mara_voss")
	var mara: Actor = m._add_actor(G.state["companions"][0], at(2, 5), {"id": "mara_voss"}, 2)
	gs.open_window("focus", mara)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(gs.window == null and logs("your own people") == 1, "FOCUS refuses to target a companion")
	m.paused = true
	# --- an unaware hostile: the first shot is a surprise attack
	await _reset()
	var d := spawn("t_dummy", 8, 4)
	ok(not d.aware, "hostile has not noticed the player")
	ok(c.ambush(d) and c.active and c.player_turn, "ambush opens the fight with the player's turn")
	ok(c._unaware.has(d), "the target is caught unaware")
	pm({"to_hit": 300})
	await c.player_attack(d, "torso")
	ok(c._unaware.is_empty(), "surprise lasts for the first attack only")
	c.stop()
	# --- attack mode click on a neutral (map calls start(null) + player_attack): now opens the fight too
	await _reset()
	v = spawn("t_villager", 6, 4)
	c.start(null, true)
	ok(not c.active, "start() without hostiles does nothing")
	await c.player_attack(v, "torso")
	ok(c.active and shot_lines("Bystander") == 1, "player_attack on a neutral outside combat opens the fight and fires")
	c.stop()

func t_focus_melee() -> void:
	G.player["attrs"]["AGI"] = 10
	G.player["eq"].erase("weapon")
	pm({"to_hit": 300})
	var far := spawn("t_dummy", 7, 4)
	var d := spawn("t_dummy", 3, 4)
	c.start(null, true)
	gs.open_window("focus", far)
	var w := focus_win()
	ok(not w.add_part("head") and String(w._note.text).find("Out of range") >= 0 and w._exec.disabled, "fists cannot be queued at a target out of reach")
	ok(w._part_lbl["head"]["ch"].text == "--", "no hit chance is shown for an impossible attack")
	gs.close_window()
	gs.open_window("focus", d)
	w = focus_win()
	ok(w.rounds_loaded() == -1 and String(w._ammo_lbl.text) == "MELEE", "unarmed: no ammunition needed")
	ok(w.add_part("head") and w.add_part("torso") and w.add_part("torso"), "three unarmed strikes queued")
	ok(w.total_ap() == 4 + 3 + 3, "aimed strike 4 AP, plain strikes 3 AP (total %d)" % w.total_ap())
	w._exec.pressed.emit()
	await until(func(): return not c.focus_running, 30.0)
	ok(shot_lines("Straw Man") == 3, "three aimed/plain strikes resolved (%d)" % shot_lines("Straw Man"))
	ok(logs("Kessler hits Straw Man in the head") + logs("Kessler misses Straw Man") >= 1, "the aimed strike went for the head")
	c.stop()
	# knife
	await _reset()
	G.player["attrs"]["AGI"] = 10
	G.player["eq"]["weapon"] = G.make_item("knife", 1)
	pm({"to_hit": 300})
	d = spawn("t_dummy", 3, 4)
	c.start(null, true)
	gs.open_window("focus", d)
	w = focus_win()
	ok(w.add_part("eyes") and w.add_part("legs"), "melee weapon: aimed strikes queue")
	w._exec.pressed.emit()
	await until(func(): return not c.focus_running, 30.0)
	ok(shot_lines("Straw Man") == 2 and int(p.c["ap"]) == 2, "two aimed knife strikes: 8 of 10 AP spent (left %d)" % int(p.c["ap"]))
	c.stop()

func t_health() -> void:
	var d := spawn("t_dummy", 6, 4)
	d.c["hp_max"] = 200; d.c["hp"] = 87
	G.player["attrs"]["PER"] = 2
	var e: Dictionary = c.health_estimate(d)
	print("    PER 2: ", e["text"])
	ok(e["text"] == "Wounded", "low Perception: only a vague word")
	G.player["attrs"]["PER"] = 5
	e = c.health_estimate(d)
	print("    PER 5: ", e["text"])
	ok(String(e["text"]).find("roughly 50%") >= 0 and not e["exact"], "average Perception: quarter steps")
	G.player["attrs"]["PER"] = 7
	e = c.health_estimate(d)
	print("    PER 7: ", e["text"])
	ok(String(e["text"]).find("40-50%") >= 0, "good Perception: ten percent band")
	G.player["attrs"]["PER"] = 10
	e = c.health_estimate(d)
	print("    PER 10: ", e["text"])
	ok(String(e["text"]).find("87 / 200") >= 0 and e["exact"], "excellent Perception: exact numbers")
	gs.open_window("focus", d)
	var w := focus_win()
	ok(w != null and String(w._hp_lbl.text) == String(e["text"]), "the window shows the estimate")
	gs.close_window()

func t_provoke() -> void:
	# unaffiliated people (team "neutral"): only the victim and the witnesses turn hostile, not every neutral in the world
	var v := spawn("t_villager", 6, 4, "neutral")
	var wit := spawn("t_villager", 8, 4, "neutral")
	var fh := _far_hex(32)
	G.spawn("t_villager", fh.x, fh.y, "neutral")
	var away: Actor = m.actors[-1]
	ok(not v.hostile_now and not wit.hostile_now and not away.hostile_now, "three peaceful neutrals")
	pm({"to_hit": 300})
	await c.player_attack(v, "torso")
	ok(c.active, "attacking a neutral opens the fight")
	ok(not G.state["hostile"].has("neutral"), "the team `neutral` as a whole is not declared hostile")
	ok(v.hostile_now and wit.hostile_now and c.order.has(wit), "the victim and the witness turn on the party")
	ok(not away.hostile_now and away.c["team"] == "neutral", "a neutral far away knows nothing about it")
	ok(int(G.state["karma"]) == -5, "karma loss for attacking a neutral")
	c.stop()
	m.refresh_hostility()
	ok(v.dead or v.hostile_now, "the victim stays hostile after the fight")

func t_ai_unreachable() -> void:
	G.add_companion("mara_voss")
	var mara: Actor = m._add_actor(G.state["companions"][0], at(2, 8), {"id": "mara_voss"}, 2)
	mara.c["hp_max"] = 400; mara.c["hp"] = 400
	var b := spawn("t_brawler", 9, 4)
	for nb in MapView.neighbors(p.hex): block_tile(nb)
	ok(m.find_path(b.hex, p.hex, b, 1).is_empty(), "the player cannot be reached on foot")
	c.start(null, true)
	var d0 := dist(b, mara)
	await pass_turn()
	ok(dist(b, mara) < d0 - 2, "an enemy that cannot reach its first target goes for another one (%d -> %d)" % [d0, dist(b, mara)])
	await pass_turn()
	ok(logs("Knife Man hits Mara Voss") + logs("Knife Man misses Mara Voss") >= 1, "and attacks it")
	c.stop()

func t_standoff() -> void:
	# an enemy that sees the player but has no way to him and no reach: the fight must not stay open for ever
	var b := spawn("t_brawler", 9, 4)
	var ring: Array = MapView.neighbors(p.hex)
	for nb in ring: block_tile(nb)
	ok(m.find_path(b.hex, p.hex, b, 1).is_empty(), "the player cannot be reached on foot")
	c.start(b)
	ok(c.active, "the fight starts")
	for i in 3:
		if not c.active: break
		ok(i < 3, "round %d is quiet" % (i + 1))
		await pass_turn()
	await until(func(): return not c.active, 20.0)
	ok(not c.active, "after three rounds in which nobody could do anything the fight breaks off")
	ok(logs("The fight breaks off") == 1, "and says so")
	ok(b.has_meta("standoff") and not b.dead, "the enemy is left in a standoff")
	m.paused = false
	await wait(2.5)
	ok(not c.active, "the exploration AI does not start the same hopeless fight again")
	ok(not c.standoff_over(b), "the enemy still has no way and no reach")
	# open the ring: now there is a way, and the enemy comes
	for nb in ring: m.set_blocked(nb, false)
	m._build_astar()
	ok(c.standoff_over(b), "with the ring open the standoff is over")
	await until(func(): return c.active, 12.0)
	ok(c.active and not b.has_meta("standoff"), "and the enemy attacks again")
	c.stop()

func t_ai_melee() -> void:
	var b := spawn("t_brawler", 9, 4)
	c.start(null, true)
	var d0 := dist(p, b)
	await pass_turn()
	ok(dist(p, b) == 1, "melee enemy closes in (distance %d -> %d)" % [d0, dist(p, b)])
	ok(int(b.c["ap"]) == 7 - (d0 - 1), "walking costs the enemy 1 AP per hex (AP left %d)" % int(b.c["ap"]))
	lg.clear()
	await pass_turn()
	var n := logs("Knife Man hits Kessler") + logs("Knife Man misses Kessler")
	ok(n == 2, "adjacent melee enemy uses its AP for attacks (7 AP, knife 3 AP: %d attacks)" % n)
	ok(dist(p, b) == 1, "and stays in contact")
	c.stop()

func t_ai_ranged() -> void:
	# shoots from where it stands, then takes cover with what is left
	var g := spawn("t_gunner", 10, 4)
	cover_tile(at(10, 2), 40)
	c.start(null, true)
	var d0 := dist(p, g)
	await pass_turn()
	var n := logs("Gunner hits Kessler") + logs("Gunner misses Kessler")
	ok(n >= 1, "ranged enemy with a line of fire shoots (%d shots)" % n)
	ok(dist(p, g) >= 5, "ranged enemy keeps its distance (%d -> %d)" % [d0, dist(p, g)])
	ok(m.cover_between(p.hex, g.hex) > 0, "ranged enemy ends its turn behind cover when cover is in reach (at %s)" % str(g.hex - B))
	ok(c.can_attack(g, p) == "", "and keeps a line of fire from there")
	lg.clear()
	var hex1 := g.hex
	await pass_turn()
	ok(logs("Gunner hits Kessler") + logs("Gunner misses Kessler") >= 1 and g.hex == hex1, "from cover it keeps shooting and stays put")
	c.stop()
	# a shooter with an enemy in its face backs off
	await _reset()
	g = spawn("t_gunner", 3, 4)
	c.start(null, true)
	await pass_turn()
	n = logs("Gunner hits Kessler") + logs("Gunner misses Kessler")
	ok(n >= 1, "cornered at point blank it still shoots (%d)" % n)
	ok(dist(p, g) >= 2, "ranged enemy steps away from a melee threat (distance %d)" % dist(p, g))
	c.stop()
	# approach: no line of fire at first, it walks to a firing position and shoots in the same turn
	await _reset()
	g = spawn("t_gunner", 12, 4)
	for y in range(1, 8): m.opaque[m.ti(at(9, y))] = 1 if y != 7 else 0
	var hex0 := g.hex
	c.start(null, true)
	ok(c.can_attack(g, p) != "", "wall between shooter and player")
	await pass_turn()
	if c.can_attack(g, p) != "": await pass_turn()
	for y in range(1, 8): m.opaque[m.ti(at(9, y))] = 0
	ok(g.hex != hex0, "shooter without a line of fire moves")
	ok(logs("Gunner hits Kessler") + logs("Gunner misses Kessler") >= 1, "and fires once it has one (within two turns)")
	c.stop()

func t_ai_weapons() -> void:
	# empty magazine, ammunition in the pack: reload and shoot
	var g := spawn("t_gunner", 8, 4)
	Rules.weapon_inst(g.c)["ammo"] = 0
	c.start(null, true)
	await pass_turn()
	ok(Rules.weapon_inst(g.c) != null and int(Rules.weapon_inst(g.c)["ammo"]) > 0, "enemy reloads an empty weapon")
	ok(logs("Gunner hits Kessler") + logs("Gunner misses Kessler") >= 1, "and shoots in the same turn")
	c.stop()
	# last round fired with too few AP left to reload: the weapon is kept
	await _reset()
	g = spawn("t_gunner", 8, 4)
	g.c["ap_max"] = 5
	Rules.weapon_inst(g.c)["ammo"] = 1
	c.start(null, true)
	await pass_turn()
	ok(Rules.weapon_inst(g.c) != null, "enemy keeps its gun when it cannot afford the reload this turn")
	await pass_turn()
	ok(Rules.weapon_inst(g.c) != null and int(Rules.weapon_inst(g.c)["ammo"]) == 12, "and reloads next turn (5 AP: 2 for the reload, not enough left to fire)")
	await pass_turn()
	ok(logs("Gunner hits Kessler") + logs("Gunner misses Kessler") >= 2, "and fires again the turn after")
	c.stop()
	# no ammunition at all: fists, and it comes closer
	await _reset()
	g = spawn("t_gunner", 8, 4)
	Rules.weapon_inst(g.c)["ammo"] = 0
	G.remove_item(g.c, "ammo_9mm", 9999)
	c.start(null, true)
	var d0 := dist(p, g)
	await pass_turn()
	ok(Rules.weapon_inst(g.c) == null and dist(p, g) < d0, "out of ammunition: weapon put away, enemy charges (%d -> %d)" % [d0, dist(p, g)])
	c.stop()
	# broken weapon: the same
	await _reset()
	g = spawn("t_gunner", 4, 4)
	Rules.weapon_inst(g.c)["cond"] = 0
	c.start(null, true)
	await pass_turn()
	ok(Rules.weapon_inst(g.c) == null, "broken weapon is put away")
	ok(logs("Gunner hits Kessler") + logs("Gunner misses Kessler") >= 1, "and the enemy fights on with fists instead of idling")
	c.stop()
	# disarmed: picks the weapon up again
	await _reset()
	g = spawn("t_gunner", 8, 4)
	c._apply_hit(p, g, {"dmg": 1, "crit": false, "status": "disarmed", "absorbed": 0, "dtype": "normal"}, "hands", Rules.weapon(G.player))
	ok(Rules.weapon_inst(g.c) == null, "disarmed")
	c.start(null, true)
	await pass_turn()
	ok(Rules.weapon_inst(g.c) != null, "a disarmed enemy takes its weapon back (2 AP)")
	c.stop()

func t_ai_cornered() -> void:
	var cw := spawn("t_coward", 3, 4)
	cw.c["ai_state"] = "flee"
	cw.c["hp"] = 30
	for nb in MapView.neighbors(cw.hex):
		if nb != p.hex: block_tile(nb)
	c.start(null, true)
	var hex0 := cw.hex
	await pass_turn()
	ok(cw.hex == hex0, "cornered runaway cannot move")
	ok(logs("Coward hits Kessler") + logs("Coward misses Kessler") >= 1, "a cornered runaway fights instead of wasting the turn")
	c.stop()
	# a civilian runs and never attacks
	await _reset()
	var v := spawn("t_villager", 5, 4, "hostile")
	c.start(null, true)
	var d0 := dist(p, v)
	await pass_turn()
	ok(dist(p, v) > d0 and logs("Bystander hits") + logs("Bystander misses") == 0, "civilians run (distance %d -> %d)" % [d0, dist(p, v)])
	c.stop()

func t_blast() -> void:
	var d := spawn("t_dummy", 8, 4)
	var n1 := spawn("t_dummy", 9, 4)
	var n3 := spawn("t_dummy", 12, 4)
	G.player["eq"]["weapon"] = G.make_item("t_launcher", 1)
	gun()["ammo"] = 4
	pm({"to_hit": 300})
	var h1 := int(n1.c["hp"]); var h3 := int(n3.c["hp"])
	await shoot(d, "torso", true)
	ok(int(n1.c["hp"]) < h1, "blast weapon (item key `blast`) damages those next to the target")
	ok(int(n3.c["hp"]) == h3, "but nobody outside the radius")

func t_hang() -> void:
	# a walk that can never finish (the actor does not animate) must not block
	var d := spawn("t_dummy", 8, 4)
	d.set_process(false)
	var t0 := Time.get_ticks_msec()
	await c._walk(d, [at(7, 4), at(6, 4)])
	ok(not d.moving and d.path.is_empty(), "_walk gives up on an actor that never arrives (%d ms real)" % (Time.get_ticks_msec() - t0))
	ok(m.occ.get(d.hex) == d and d.position == MapView.hex_pos(d.hex), "and leaves it standing properly on a hex")
	m._on_request("remove_actor", d.id)
	# watchdog: an enemy turn that does not end is cut off
	var b := spawn("t_brawler", 10, 4)
	c.start(null, true)
	c.turn_limit = 3.0
	b.set_process(false)
	var rn := c.round_no
	c.end_turn()
	var got: bool = await until(func(): return c.active and c.player_turn and not c.busy and c.round_no > rn, 12.0)
	ok(got, "the watchdog ends a stuck enemy turn and the player gets the next turn")
	b.set_process(true)
	await wait(9.0)                       # the cut-off coroutine wakes up later and must stay harmless
	ok(c.active and c.player_turn and not c.busy and c.current == p, "the stale AI coroutine does not disturb the player's turn")
	c.turn_limit = 20.0
	await pass_turn()
	ok(c.active and c.player_turn and dist(p, b) < 8, "afterwards the fight runs normally (distance %d)" % dist(p, b))
	# an actor removed from the map in the middle of the fight
	m._on_request("remove_actor", b.id)
	var d2 := spawn("t_dummy", 9, 6)
	await pass_turn()
	ok(not c.active or c.player_turn, "removing an actor mid-fight does not hang the turn order")
	if c.active: c.stop()
	# the target vanishes while the shot is in the air (script effect `remove_actor`)
	await _reset()
	var d3 := spawn("t_dummy", 6, 4)
	p.c["ap"] = 30
	c.attack(p, d3, "torso")
	ok(c.busy, "attack in progress")
	m._on_request("remove_actor", d3.id)
	await wait(1.5)
	ok(not c.busy, "an attack on an actor that was removed meanwhile ends cleanly")

# ================================================================ screenshots
func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _arg("out", "/tmp/a21/shot") + "_" + name + ".png"
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _shots() -> void:
	await _reset()
	G.player["attrs"]["AGI"] = 10
	G.add_companion("mara_voss")
	m._add_actor(G.state["companions"][0], at(1, 5), {"id": "mara_voss"}, 2)
	var h1 := spawn("mutant_hound", 6, 3)
	spawn("mutant_hound", 7, 6)
	var g := spawn("t_gunner", 9, 4)
	g.c["name"] = "Raider"
	m.paused = false
	c.start(null, true)
	h1.c["hp"] = 9
	G.player["focus"] = 100
	await wait(0.6)
	gs.hud.toggle_attack()
	await wait(0.4)
	await _snap("fight")
	gs.open_window("focus", g)
	var w := focus_win()
	if w != null:
		w.add_part("head"); w.add_part("legs")
		w.set_decisive(0)
		w._fig.hot = "legs"
	await wait(0.6)
	await _snap("focus")
	gs.close_window()
	c.stop()
