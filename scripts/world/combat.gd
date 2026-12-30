class_name Combat
extends Node
## Turn-based tactical combat on the hex grid. Lives under a MapView.

signal changed
signal turn_started(actor)
signal ended

var map: MapView
var active := false
var order: Array = []
var idx := -1
var round_no := 0
var current: Actor = null
var player_turn := false
var busy := false
var aim_part := "torso"
var nonlethal := false
var _ending := false

func combatants(team_side := "") -> Array:
	var out: Array = []
	for a in order:
		if a.dead or not is_instance_valid(a): continue
		if team_side == "player" and not _is_party(a): continue
		if team_side == "hostile" and not a.hostile_now: continue
		out.append(a)
	return out

func _is_party(a: Actor) -> bool:
	return a.c.get("team", "") == "player"

func enemies_of(a: Actor) -> Array:
	var out: Array = []
	for o in order:
		if o.dead or o == a or o.c.get("surrendered", false) or o.c.get("unconscious", false): continue
		if _is_party(a):
			if o.hostile_now: out.append(o)
		elif a.hostile_now:
			if _is_party(o) or (not o.hostile_now and o.c.get("ai", "") == "guard"): out.append(o)
		elif o.hostile_now: out.append(o)
	return out

# ---------------------------------------------------------------- flow
func start(initiator: Actor = null, by_player := false) -> void:
	if active: return
	map.refresh_hostility()
	if initiator != null and not _is_party(initiator): initiator.hostile_now = true
	order = []
	for a in map.actors:
		if a.dead or a.c.get("unconscious", false): continue
		a.stop()
		if _is_party(a): order.append(a)
		elif a.hostile_now and (a == initiator or a.aware or MapView.hex_dist(a.hex, map.player.hex) <= 22):
			a.aware = true
			order.append(a)
		elif a.c.get("ai", "") == "guard" and MapView.hex_dist(a.hex, map.player.hex) <= 22:
			order.append(a)
	if combatants("hostile").is_empty():
		order = []
		return
	active = true
	_ending = false
	round_no = 0
	order.sort_custom(func(x, y):
		var sx := Rules.sequence(x.c) + (100 if by_player and _is_party(x) else 0) - (100 if x.c.get("asleep", false) else 0)
		var sy := Rules.sequence(y.c) + (100 if by_player and _is_party(y) else 0) - (100 if y.c.get("asleep", false) else 0)
		return sx > sy)
	for a in order:
		a.c["ap"] = 0
		a.c.erase("asleep")
		a.refresh_bar()
	G.say("Combat begins.", "combat")
	Audio.sfx("combat_start")
	Audio.push_music("boss" if _has_boss() else "combat")
	if map.player.sneaking and not by_player: map.toggle_sneak()
	idx = -1
	changed.emit()
	_next()

func _has_boss() -> bool:
	for a in order:
		if a.c.get("boss", false) and a.hostile_now: return true
	return false

func stop() -> void:
	if not active: return
	active = false
	player_turn = false
	busy = false
	current = null
	for a in order:
		if is_instance_valid(a):
			a.c["ap"] = 0
			a.c["statuses"].erase("defending")
			a.refresh_bar()
	order = []
	Audio.pop_music()
	G.say("Combat ends.", "combat")
	changed.emit()
	ended.emit()

func try_end() -> void:
	## Player asks to leave combat: only possible when no hostile can see the party.
	for e in combatants("hostile"):
		if e.c.get("ai_state", "") == "flee": continue
		for p in combatants("player"):
			if MapView.hex_dist(e.hex, p.hex) <= Rules.sight(e.c) and map.los(e.hex, p.hex):
				G.say("You cannot disengage while the enemy can see you.", "bad")
				return
	stop()

func _check_end() -> bool:
	if not active: return true
	if map.player.dead:
		active = false
		Audio.pop_music()
		return true
	var hostile_left := false
	for e in combatants("hostile"):
		if e.c.get("ai_state", "") == "flee" and MapView.hex_dist(e.hex, map.player.hex) > 14: continue
		hostile_left = true
	if not hostile_left:
		stop()
		return true
	return false

func _next() -> void:
	if not active: return
	if _check_end(): return
	for guard in 200:
		idx += 1
		if idx >= order.size():
			idx = 0
		if idx == 0:
			round_no += 1
			_join_late()
		current = order[idx]
		if is_instance_valid(current) and not current.dead and not current.c.get("unconscious", false) and not current.c.get("surrendered", false):
			break
	_begin_turn(current)

func _join_late() -> void:
	for a in map.actors:
		if a.dead or order.has(a) or not a.hostile_now: continue
		for p in combatants("player"):
			if MapView.hex_dist(a.hex, p.hex) <= Rules.sight(a.c) and map.los(a.hex, p.hex):
				a.aware = true
				a.c["ap"] = 0
				order.append(a)
				break

func _begin_turn(a: Actor) -> void:
	var c: Dictionary = a.c
	c["statuses"].erase("defending")
	# status ticks
	var skip := false
	for s in c["statuses"].keys():
		var sd: Dictionary = DB.statuses.get(s, {})
		if sd.has("dot"):
			var d := int(sd["dot"])
			if s == "poisoned": d = maxi(1, int(d * (1.0 - Rules.resist(c, "poison") / 100.0)))
			_raw_damage(a, d, sd.get("name", s), null)
			if a.dead: break
		if sd.get("skip", false): skip = true
		if int(c["statuses"][s]) < 9000:
			c["statuses"][s] = int(c["statuses"][s]) - 1
			if int(c["statuses"][s]) <= 0: c["statuses"].erase(s)
	if a.dead:
		_next.call_deferred()
		return
	if Rules.has_flag(c, "rapid_knit") and int(c["hp"]) < Rules.max_hp(c):
		c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + maxi(1, Rules.max_hp(c) * 5 / 100))
	c["ap"] = maxi(1, Rules.max_ap(c) + (int(Rules.mod(c, "ap_first_round")) if round_no == 1 else 0))
	a.refresh_bar()
	turn_started.emit(a)
	changed.emit()
	if skip:
		a.float_text("Stunned", Color("ffd24a"))
		await get_tree().create_timer(0.5).timeout
		_next()
		return
	if a == map.player:
		player_turn = true
		busy = false
		Audio.sfx("turn_start", 0.0, -6.0)
		map.cam_free = false
		changed.emit()
	else:
		player_turn = false
		busy = true
		changed.emit()
		await _ai_turn(a)
		busy = false
		if active: _next()

func end_turn() -> void:
	if not active or not player_turn or busy: return
	var ap := int(G.player.get("ap", 0))
	if ap > 0:
		G.player["statuses"]["defending"] = 1
	player_turn = false
	changed.emit()
	_next()

func spend(a: Actor, n: int) -> bool:
	if int(a.c.get("ap", 0)) < n:
		if a == map.player:
			G.say("Not enough action points (%d needed)." % n, "bad"); Audio.sfx("ui_error")
		return false
	a.c["ap"] = int(a.c["ap"]) - n
	changed.emit()
	return true

# ---------------------------------------------------------------- player actions
func player_move(hx: Vector2i) -> void:
	var p := map.player
	var path := map.find_path(p.hex, hx, p)
	if path.is_empty(): return
	var cost := Rules.move_cost(p.c)
	var n := mini(path.size(), int(p.c["ap"]) / cost)
	if n <= 0:
		G.say("Not enough action points to move.", "bad"); return
	busy = true
	p.c["ap"] = int(p.c["ap"]) - n * cost
	p.speed = 5.0
	p.walk(path.slice(0, n))
	await p.arrived
	busy = false
	_overwatch_triggers(p)
	changed.emit()
	_auto_end()

func attack_cost(a: Actor, aimed: bool) -> int:
	var w := Rules.weapon(a.c)
	return maxi(1, int(w["ap"]) + (1 if aimed else 0) + (int(Rules.mod(a.c, "ap_aimed")) if aimed else 0))

func player_attack(tgt: Actor, part := "") -> void:
	if not active or not player_turn or busy: return
	if part == "": part = aim_part
	var p := map.player
	var ok: bool = await attack(p, tgt, part)
	if ok: _auto_end()

func player_reload() -> void:
	if active and (not player_turn or busy): return
	var p := map.player
	if reload(p, true) and active: _auto_end()

func player_use_item(inst: Dictionary) -> bool:
	if active:
		if not player_turn or busy: return false
		if not spend(map.player, 2): return false
	var ok := G.use_item(G.player, inst)
	if active: _auto_end()
	return ok

func _auto_end() -> void:
	if active and player_turn and int(G.player.get("ap", 0)) <= 0:
		player_turn = false
		_next()

func reload(a: Actor, verbose := false) -> bool:
	var inst = Rules.weapon_inst(a.c)
	if inst == null: return false
	var w := Rules.weapon_of(inst)
	if String(w["ammo"]) == "" or int(w["mag"]) <= 0: return false
	var need := int(w["mag"]) - int(inst.get("ammo", 0))
	if need <= 0:
		if verbose: G.say("The weapon is fully loaded.")
		return false
	var have := G.count_item(a.c, w["ammo"])
	if have <= 0:
		if verbose:
			G.say("You have no %s." % DB.item(w["ammo"]).get("name", "ammunition"), "bad"); Audio.sfx("dry_fire")
		return false
	if active and not spend(a, 2): return false
	var n := mini(need, have)
	G.remove_item(a.c, w["ammo"], n)
	inst["ammo"] = int(inst.get("ammo", 0)) + n
	Audio.sfx("reload")
	if verbose or a.c.get("team", "") == "player": G.say("%s reloads." % a.c["name"], "combat")
	G.changed.emit()
	return true

# ---------------------------------------------------------------- attack resolution
func can_attack(att: Actor, tgt: Actor) -> String:
	var w := Rules.weapon(att.c)
	var d := MapView.hex_dist(att.hex, tgt.hex)
	if d > int(w["range"]): return "Out of range."
	if not w["melee"] and not map.los(att.hex, tgt.hex): return "No line of fire."
	if w["melee"] and d > 1 and not map.los(att.hex, tgt.hex): return "No line of attack."
	return ""

func attack(att: Actor, tgt: Actor, part := "torso") -> bool:
	if att.dead or tgt.dead: return false
	var c: Dictionary = att.c
	var inst = Rules.weapon_inst(c)
	var w := Rules.weapon(c)
	var is_player := att == map.player
	var why := can_attack(att, tgt)
	if why != "":
		if is_player: G.say(why, "bad")
		return false
	var aimed := part != "torso"
	var cost := attack_cost(att, aimed)
	if int(c.get("ap", 0)) < cost:
		if is_player:
			G.say("Not enough action points (%d needed)." % cost, "bad"); Audio.sfx("ui_error")
		return false
	if inst != null and String(w["ammo"]) != "":
		if int(inst.get("ammo", 0)) <= 0:
			Audio.sfx("dry_fire")
			if is_player: G.say("Click. Empty. Reload with R.", "bad")
			return false
	if inst != null and float(inst.get("cond", 100)) <= 0:
		if is_player: G.say("Your %s is broken." % w["name"], "bad")
		return false
	c["ap"] = int(c["ap"]) - cost
	busy = true
	changed.emit()
	att.face_hex(tgt.hex)
	var d := MapView.hex_dist(att.hex, tgt.hex)
	var shots := 1
	if int(w.get("burst", 0)) > 1 and inst != null:
		shots = mini(int(w["burst"]), int(inst.get("ammo", 1)))
	var sneak: bool = is_player and not tgt.aware
	tgt.aware = true
	if not tgt.hostile_now and _is_party(att) and not _is_party(tgt):
		_provoke(tgt)
	att.play("melee" if w["melee"] else "shoot")
	await get_tree().create_timer(0.22).timeout
	Audio.sfx(w.get("sfx", "swing"), 0.06)
	if not w["melee"]:
		att.flash()
	if inst != null:
		if String(w["ammo"]) != "": inst["ammo"] = int(inst.get("ammo", 0)) - shots
		if inst.has("cond"): inst["cond"] = maxf(0.0, float(inst["cond"]) - randf_range(0.2, 0.7) * shots * (1.0 - Rules.mod(c, "wear_pct") / 100.0))
	for s in shots:
		if tgt.dead: break
		var ctx := {"weapon": w, "cover": map.cover_between(att.hex, tgt.hex), "dark": map.darkness(), "sneak": sneak and s == 0,
			"bright": map.def.get("outdoor", true) and map.daylight() > 0.8}
		var ch := Rules.hit_chance(c, tgt.c, d, part, ctx)
		if s > 0: ch = maxi(5, ch - 10 * s)
		if not w["melee"]: _tracer(att, tgt, w)
		if randi() % 100 < ch:
			var res := Rules.roll_damage(c, tgt.c, part, ctx)
			_apply_hit(att, tgt, res, part, w)
		else:
			tgt.float_text("Miss", Color(0.8, 0.8, 0.8))
			if is_player or _is_party(tgt): G.say("%s misses %s." % [c["name"], tgt.c["name"]], "dim")
			Audio.sfx("miss", 0.1, -6.0)
			if not w["melee"]: _stray(att, tgt, w)
		if shots > 1: await get_tree().create_timer(0.09).timeout
	if w.get("flags", []).has("explosive") or w.get("flags", []).has("blast"):
		_blast(att, tgt.hex, w)
	await get_tree().create_timer(0.38).timeout
	busy = false
	G.changed.emit()
	changed.emit()
	_check_end()
	return true

func _provoke(tgt: Actor) -> void:
	## The party attacked someone who was not hostile: their whole team turns on the player.
	var team: String = tgt.c.get("team", "neutral")
	G.set_hostile(team, true)
	if DB.factions.has(team): G.rep_add(team, -25)
	G.karma_add(-5)
	map.refresh_hostility()
	tgt.hostile_now = true
	for a in map.actors:
		if not a.dead and a.hostile_now and not order.has(a) and MapView.hex_dist(a.hex, tgt.hex) <= 22:
			a.aware = true
			a.c["ap"] = 0
			order.append(a)

func _tracer(att: Actor, tgt: Actor, w: Dictionary) -> void:
	var l := Line2D.new()
	l.width = 2.0
	var energy: bool = w["dtype"] == "energy" or w["dtype"] == "electric"
	l.default_color = Color(0.5, 1.0, 0.6, 0.95) if energy else Color(1.0, 0.9, 0.6, 0.8)
	if energy: l.width = 3.0
	l.add_point(att.position + Vector2(0, -62))
	l.add_point(tgt.position + Vector2(randf_range(-8, 8), -55 + randf_range(-12, 12)))
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.16 if not energy else 0.3)
	tw.tween_callback(l.queue_free)

func _stray(att: Actor, tgt: Actor, w: Dictionary) -> void:
	## Missed shots can hit somebody standing close to the target (friendly fire).
	for o in map.actors:
		if o == att or o == tgt or o.dead: continue
		if MapView.hex_dist(o.hex, tgt.hex) <= 1 and randf() < 0.18:
			var res := Rules.roll_damage(att.c, o.c, "torso", {"weapon": w})
			G.say("The stray shot hits %s!" % o.c["name"], "bad")
			_apply_hit(att, o, res, "torso", w)
			if not o.hostile_now and _is_party(att) and not _is_party(o): _provoke(o)
			return

func _blast(att: Actor, center: Vector2i, w: Dictionary) -> void:
	Audio.sfx("explosion")
	map._shake = 9.0
	map.flash_light(MapView.hex_pos(center) + Vector2(0, -30), Color(1.0, 0.7, 0.4), 0.35)
	for o in map.actors:
		if o.dead: continue
		var d := MapView.hex_dist(o.hex, center)
		if d >= 1 and d <= int(w.get("radius", 2)):
			var res := Rules.roll_damage(att.c, o.c, "torso", {"weapon": w})
			res["dmg"] = maxi(1, int(res["dmg"] * (0.7 if d == 1 else 0.4)))
			_apply_hit(att, o, res, "torso", w)

func _apply_hit(att, tgt: Actor, res: Dictionary, part: String, w: Dictionary) -> void:
	var dmg := int(res["dmg"])
	var tc: Dictionary = tgt.c
	# mutation hooks
	if tgt.c.get("companion", false) and Rules.has_flag(G.player, "shared_pain") and not map.player.dead:
		var take := int(dmg * 0.4)
		if take > 0:
			dmg -= take
			_raw_damage(map.player, take, "Shared Pain", att)
	tc["hp"] = int(tc["hp"]) - dmg
	var col := Color(1.0, 0.35, 0.25) if not res["crit"] else Color(1.0, 0.85, 0.2)
	tgt.float_text(("%d!" if res["crit"] else "%d") % dmg, col)
	Audio.sfx("hit_metal" if Rules.has_flag(tc, "mechanical") else "hit_flesh", 0.1)
	if res["crit"]: Audio.sfx("crit", 0.0, -4.0)
	var pname: String = Rules.PARTS[part]["name"].to_lower()
	var an: String = att.c["name"] if att != null else "Something"
	var msg := "%s hits %s%s for %d%s." % [an, tc["name"], (" in the " + pname) if part != "torso" else "", dmg, " (critical)" if res["crit"] else ""]
	G.say(msg, "combat" if (att != null and _is_party(att)) else "bad" if _is_party(tgt) else "dim")
	if int(res.get("absorbed", 0)) > 2 and tgt == map.player and Rules.has_flag(tc, "ironhide"):
		G.say("Ironhide absorbs %d damage." % int(res["absorbed"]), "mut")
	if Rules.has_flag(tc, "scar_memory"): tc["scar_type"] = res.get("dtype", "normal")
	var st: String = res.get("status", "")
	if st != "" and int(tc["hp"]) > 0:
		if st == "disarmed":
			var wi = Rules.weapon_inst(tc)
			if wi != null and not tc.has("natural"):
				tc["eq"].erase("weapon"); tc["inv"].append(wi)
				tgt.float_text("Disarmed", Color("ffd24a"))
				tgt.rebuild()
		elif st == "crippled_leg" and tgt == map.player and Rules.has_flag(tc, "bone_bloom") and not G.flag("bone_bloom_used"):
			G.set_flag("bone_bloom_used"); G.say("Bone Bloom knits the limb back together.", "mut")
		else:
			G.status_add(tc, st)
			tgt.float_text(DB.statuses.get(st, {}).get("name", st.capitalize()), Color("ffd24a"))
	if int(tc["hp"]) <= 0:
		_down(tgt, att, w)
	else:
		tgt.play("hit")
		var hs: String = tc.get("sfx", {}).get("hurt", "")
		if hs != "" and randf() < 0.5: Audio.sfx(hs, 0.1, -4.0)
		_morale(tgt, att)
	tgt.refresh_bar()

func _raw_damage(tgt: Actor, dmg: int, source: String, att) -> void:
	tgt.c["hp"] = int(tgt.c["hp"]) - dmg
	tgt.float_text("%d" % dmg, Color(0.8, 1.0, 0.4))
	if _is_party(tgt): G.say("%s suffers %d damage from %s." % [tgt.c["name"], dmg, source], "bad")
	if int(tgt.c["hp"]) <= 0: _down(tgt, att, {})
	tgt.refresh_bar()

func _down(tgt: Actor, att, w: Dictionary) -> void:
	var tc: Dictionary = tgt.c
	if tgt == map.player and Rules.has_flag(tc, "spare_heart") and not G.flag("spare_heart_used"):
		G.set_flag("spare_heart_used")
		tc["hp"] = maxi(1, Rules.max_hp(tc) / 5)
		G.say("Your first heart stops. The second one takes over.", "mut")
		tgt.float_text("Spare Heart", Color("7dffb0"))
		return
	var soft: bool = nonlethal and att == map.player and (w.get("melee", false)) and not Rules.has_flag(tc, "mechanical")
	if soft and not _is_party(tgt):
		tc["hp"] = 1
		tc["unconscious"] = true
		tc["surrendered"] = true
		tgt.hostile_now = false
		tgt.play("death")
		tgt.float_text("Knocked out", Color("ffd24a"))
		G.say("%s is knocked out." % tc["name"], "combat")
		_reward(tgt, att, 0.8)
		return
	kill(tgt, att)

func kill(tgt: Actor, att) -> void:
	var tc: Dictionary = tgt.c
	tc["hp"] = 0
	tgt.die()
	if map.occ.get(tgt.hex) == tgt: map.occ.erase(tgt.hex)
	var ds: String = tc.get("sfx", {}).get("die", "")
	if ds != "": Audio.sfx(ds, 0.08)
	G.say("%s dies." % tc["name"], "combat")
	G.set_flag("dead_" + tgt.id)
	if tgt == map.player:
		G.request.emit("player_dead", null)
		return
	if tc.get("companion", false):
		if G.settings.get("permadeath_companions", false):
			tc["perma_dead"] = true
			G.state["companions"].erase(tc)
			G.say("%s is gone for good." % tc["name"], "bad")
		else:
			G.say("%s is down and will recover after the fight." % tc["name"], "bad")
		return
	_reward(tgt, att, 1.0)
	if tgt.def.has("on_death"): G.run(tgt.def["on_death"])
	var td: Dictionary = DB.actors.get(tc.get("tpl", ""), {})
	if td.has("on_death"): G.run(td["on_death"])

func _reward(tgt: Actor, att, mult: float) -> void:
	if att != null and _is_party(att):
		var xpv := int(float(tgt.c.get("xp", int(tgt.c.get("level", 1)) * 25)) * mult)
		G.add_xp(xpv)
		G.state["stats"]["kills"] += 1
		var tpl: String = tgt.c.get("tpl", "")
		G.state["bestiary"][tpl] = int(G.state["bestiary"].get(tpl, 0)) + 1
		if not tgt.hostile_now and DB.factions.has(tgt.c.get("team", "")): G.karma_add(-10)

func _morale(tgt: Actor, att) -> void:
	var tc: Dictionary = tgt.c
	if _is_party(tgt) or tc.get("boss", false) or Rules.has_flag(tc, "mechanical") or Rules.has_flag(tc, "fearless"): return
	var hpf := float(tc["hp"]) / float(Rules.max_hp(tc))
	var mor := float(tc.get("morale", 50))
	if hpf < 0.3 and randf() * 100.0 > mor + hpf * 100.0:
		var human: bool = (tc.get("tags", []) as Array).has("human")
		var allies := 0
		for o in combatants("hostile"):
			if o != tgt: allies += 1
		if human and allies <= 1 and randf() < 0.3 + G.skill("intimidation") / 200.0:
			tc["surrendered"] = true
			tgt.hostile_now = false
			tgt.float_text("I yield!", Color("ffd24a"))
			G.say("%s throws down their weapon and surrenders." % tc["name"], "good")
			var wi = Rules.weapon_inst(tc)
			if wi != null:
				tc["eq"].erase("weapon"); tc["inv"].append(wi)
				tgt.rebuild()
			_reward(tgt, att, 1.0)
		else:
			tc["ai_state"] = "flee"
			tgt.float_text("Flees", Color("ffd24a"))

func _overwatch_triggers(_a: Actor) -> void:
	map._check_triggers()

# ---------------------------------------------------------------- artificial intelligence
func _ai_turn(a: Actor) -> void:
	var c: Dictionary = a.c
	await get_tree().create_timer(0.15).timeout
	if c.get("ai_state", "") == "flee":
		await _ai_flee(a)
		return
	var foes := enemies_of(a)
	if foes.is_empty(): return
	if c.get("ai", "") == "civilian" or (not a.hostile_now and not _is_party(a) and c.get("ai", "") != "guard"):
		await _ai_flee(a)
		return
	# heal when badly hurt
	if float(c["hp"]) / float(Rules.max_hp(c)) < 0.35 and int(c["ap"]) >= 2:
		for it in c["inv"]:
			var u: Dictionary = DB.item(it["id"]).get("use", {})
			if u.has("heal") and randf() < 0.7:
				c["ap"] = int(c["ap"]) - 2
				G.use_item(c, it)
				a.float_text("Heals", Color("7dffb0"))
				await get_tree().create_timer(0.4).timeout
				break
	for step in 8:
		if a.dead or not active or int(c["ap"]) <= 0: return
		foes = enemies_of(a)
		if foes.is_empty(): return
		var w := Rules.weapon(c)
		var inst = Rules.weapon_inst(c)
		if inst != null and String(w["ammo"]) != "" and int(inst.get("ammo", 0)) <= 0:
			if not reload(a):
				# out of ammunition: fall back to fists / natural weapon
				c["eq"].erase("weapon"); c["inv"].append(inst)
				a.rebuild()
				w = Rules.weapon(c)
			else:
				await get_tree().create_timer(0.35).timeout
				continue
		var tgt: Actor = _pick_target(a, foes, w)
		var d := MapView.hex_dist(a.hex, tgt.hex)
		var cost := attack_cost(a, false)
		var in_reach: bool = d <= int(w["range"]) and (w["melee"] and d <= 1 or map.los(a.hex, tgt.hex))
		if in_reach and int(c["ap"]) >= cost:
			# ranged attackers step back from a melee threat first when they can afford it
			if not w["melee"] and d <= 1 and int(c["ap"]) >= cost + Rules.move_cost(c) * 2 and randf() < 0.6:
				await _ai_step_away(a, tgt, 2)
				continue
			var part := "torso"
			if not w["melee"] and int(c["ap"]) >= cost + 1 and Rules.skill(c, w["skill"]) > 70 and randf() < 0.25:
				part = ["legs", "arms", "head"][randi() % 3]
			var ok: bool = await attack(a, tgt, part)
			busy = true
			if not ok: return
			continue
		if in_reach:
			# not enough AP to attack: find cover with what is left
			if not w["melee"]: await _ai_cover(a, tgt)
			return
		# approach
		var near := 1 if w["melee"] else maxi(1, int(float(w["range"]) * 0.7))
		var path := map.find_path(a.hex, tgt.hex, a, 1)
		if path.is_empty():
			return
		var mc := Rules.move_cost(c)
		var steps := int(c["ap"]) / mc
		if not w["melee"]:
			# stop as soon as there is a firing position, keep AP for the shot
			var keep := cost / mc if int(c["ap"]) >= cost + mc else 0
			var n := 0
			var stop_at := -1
			for hx in path:
				n += 1
				if n > steps: break
				if MapView.hex_dist(hx, tgt.hex) <= int(w["range"]) and map.los(hx, tgt.hex):
					stop_at = n
					if map.cover_between(tgt.hex, hx) > 0 or MapView.hex_dist(hx, tgt.hex) <= near: break
			if stop_at > 0: steps = mini(steps, stop_at)
			elif keep > 0: steps = mini(steps, maxi(1, steps))
		else:
			# flank: prefer an adjacent hex not next to other attackers
			steps = mini(steps, path.size())
		steps = mini(steps, path.size())
		if steps <= 0: return
		c["ap"] = int(c["ap"]) - steps * mc
		a.speed = 5.5
		a.walk(path.slice(0, steps))
		await a.arrived
		changed.emit()
		if steps < path.size() and int(c["ap"]) < mc: return

func _pick_target(a: Actor, foes: Array, w: Dictionary) -> Actor:
	var best: Actor = foes[0]
	var bs := -1e9
	for f in foes:
		var d := MapView.hex_dist(a.hex, f.hex)
		var s := -float(d) * 3.0
		if d <= int(w["range"]) and (w["melee"] or map.los(a.hex, f.hex)): s += 25.0
		s += (1.0 - float(f.c["hp"]) / float(Rules.max_hp(f.c))) * 20.0       # finish the wounded
		s -= float(Rules.ac(f.c)) * 0.3                                          # exploit weak defence
		if f.c["statuses"].has("knockdown") or f.c["statuses"].has("stunned"): s += 10.0
		if f == map.player: s += 4.0
		if s > bs: bs = s; best = f
	return best

func _ai_step_away(a: Actor, from: Actor, n: int) -> void:
	var best := a.hex
	var bd := MapView.hex_dist(a.hex, from.hex)
	var cur := a.hex
	var path: Array = []
	for i in n:
		var cand := cur
		for nb in MapView.neighbors(cur):
			if map.is_blocked(nb) or map.occ.has(nb): continue
			var d := MapView.hex_dist(nb, from.hex)
			if d > bd:
				bd = d; cand = nb
		if cand == cur: break
		path.append(cand); cur = cand
	if path.is_empty():
		a.c["ap"] = maxi(0, int(a.c["ap"]) - 1)
		return
	a.c["ap"] = int(a.c["ap"]) - path.size() * Rules.move_cost(a.c)
	a.walk(path)
	await a.arrived

func _ai_cover(a: Actor, tgt: Actor) -> void:
	var mc := Rules.move_cost(a.c)
	if int(a.c["ap"]) < mc or map.cover_between(tgt.hex, a.hex) > 0: return
	for nb in MapView.neighbors(a.hex):
		if map.is_blocked(nb) or map.occ.has(nb): continue
		if map.cover_between(tgt.hex, nb) > 0:
			a.c["ap"] = int(a.c["ap"]) - mc
			a.walk([nb])
			await a.arrived
			return

func _ai_flee(a: Actor) -> void:
	var foes := enemies_of(a)
	if foes.is_empty(): return
	var mc := Rules.move_cost(a.c)
	var steps := int(a.c["ap"]) / mc
	var cur := a.hex
	var path: Array = []
	for i in steps:
		var cand := cur
		var bd := -1.0
		for nb in MapView.neighbors(cur):
			if map.is_blocked(nb) or map.occ.has(nb) or path.has(nb): continue
			var dsum := 0.0
			for f in foes: dsum += MapView.hex_dist(nb, f.hex)
			if dsum > bd:
				bd = dsum; cand = nb
		if cand == cur: break
		path.append(cand); cur = cand
	a.c["ap"] = 0
	if path.size() > 0:
		a.speed = 6.0
		a.walk(path)
		await a.arrived
