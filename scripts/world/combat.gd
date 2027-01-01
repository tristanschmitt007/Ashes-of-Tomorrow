class_name Combat
extends Node
## Turn-based tactical combat on the hex grid. Lives under a MapView.

signal changed
signal turn_started(actor)
signal ended
signal started
signal hit(att, tgt, res)            # after a hit was applied (res: the roll result with final dmg)
signal killed(tgt, att)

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
var _turn_id := 0                       # token of the running turn; a stale AI coroutine must not continue
var _turn_t := 0.0                      # seconds the current non-player turn has been running
var _unaware: Array = []                # actors caught unaware when the player opened the fight (first shot = ambush)
var focus_running := false              # a FOCUS queue is being fired
var _no_focus := false                  # the hit being applied builds no Focus charge (it was paid for with it)

var ai_hooks := {}                      # brain name -> Callable(combat, actor, tok): awaited instead of the stock AI turn when it returns true (actor def key "brain")
var dmg_hooks: Array = []               # Callables (att, tgt, dmg, res, weapon) -> int, may change the damage of a hit before it lands
var turn_limit := 20.0                  # watchdog: no AI turn may take longer than this many seconds
var _quiet := 0                         # rounds in a row in which nobody attacked, was hurt, joined or closed in
var _round_progress := false            # something happened in the running round
const QUIET_ROUNDS := 3                 # so many quiet rounds end a fight that cannot be fought (standoff)
const FOCUS_MAX := 100                  # Focus charge needed for one DECISIVE shot
const FOCUS_HIT := 15                   # charge for every hit the player lands
const FOCUS_TAKEN := 10                 # charge for every hit the player takes

func _process(dt: float) -> void:
	## Watchdog: whatever goes wrong inside an AI turn, the fight moves on.
	if current != null and _gone(current): current = null      # removed from the map: nobody may touch it any more
	if not active or player_turn or (current == null and not busy):
		_turn_t = 0.0
		return
	_turn_t += dt
	if _turn_t > turn_limit:
		push_warning("Combat: turn of %s timed out and was skipped." % (current.c.get("name", "?") if is_instance_valid(current) else "?"))
		_turn_t = 0.0
		_turn_id += 1
		busy = false
		if is_instance_valid(current) and not current.dead:
			current.path = []
			current.c["ap"] = 0
		_next()

func _gone(a) -> bool:
	## True for an actor that was removed from the map (freed or about to be).
	return a == null or not is_instance_valid(a) or a.is_queued_for_deletion()

func combatants(team_side := "") -> Array:
	var out: Array = []
	for a in order:
		if _gone(a) or a.dead: continue
		if team_side == "player" and not _is_party(a): continue
		if team_side == "hostile" and not a.hostile_now: continue
		out.append(a)
	return out

func _is_party(a: Actor) -> bool:
	return a.c.get("team", "") == "player"

func enemies_of(a: Actor) -> Array:
	var out: Array = []
	for o in order:
		if _gone(o) or o.dead or o == a or o.c.get("surrendered", false) or o.c.get("unconscious", false): continue
		if a.c.get("apex", false) or o.c.get("apex", false): out.append(o)      # the Harrow hunts everybody (ext/hunter.gd)
		elif _is_party(a):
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
	_unaware = []
	for a in map.actors:
		if a.dead or a.c.get("unconscious", false) or a.c.get("inside", false): continue      # (inside: in a house nobody can enter, ext/daily.gd)
		if by_player and not _is_party(a) and not a.aware: _unaware.append(a)
		a.stop()
		# a runaway that has caught its breath (more than half its health) fights again
		if a.c.get("ai_state", "") == "flee" and float(a.c.get("hp", 0)) > Rules.max_hp(a.c) * 0.5: a.c.erase("ai_state")
		if _is_party(a): order.append(a)
		elif a.hostile_now and (a == initiator or a.aware or MapView.hex_dist(a.hex, map.player.hex) <= 22):
			a.aware = true
			order.append(a)
		elif a.c.get("ai", "") == "guard" and MapView.hex_dist(a.hex, map.player.hex) <= 22:
			order.append(a)
	if not _hostile_left():
		# nobody to fight (or only runaways far off): do not start a fight that would end at once
		order = []
		_unaware = []
		return
	active = true
	_ending = false
	round_no = 0
	_quiet = 0
	_round_progress = false
	if by_player:
		for a in map.actors:
			if a.has_meta("standoff"): a.remove_meta("standoff")      # the player came back for more
	# the side that opens the fight acts first, and the player before the companions
	var seq := func(x: Actor) -> int:
		return Rules.sequence(x.c) + (100 if by_player and _is_party(x) else 0) + (100 if by_player and x == map.player else 0) - (100 if x.c.get("asleep", false) else 0)
	order.sort_custom(func(x, y): return seq.call(x) > seq.call(y))
	for a in order:
		a.c["ap"] = 0
		a.c.erase("asleep")
		a.refresh_bar()
	G.say("Combat begins.", "combat")
	Audio.sfx("combat_start")
	Audio.push_music("boss" if _has_boss() else "combat")
	if map.player.sneaking and not by_player: map.toggle_sneak()
	idx = -1
	G.Mut.combat_start(self)      # A08: Future Twitch reads the first move
	started.emit()
	changed.emit()
	_next()

func _has_boss() -> bool:
	for a in order:
		if a.c.get("boss", false) and a.hostile_now: return true
	return false

func ambush(tgt: Actor) -> bool:
	## The player opens fire outside combat. The fight starts with the player acting first; attacking somebody
	## who was not hostile has the usual consequences (their team turns on the party, reputation, karma).
	if active: return true
	if tgt == null or tgt.dead or _is_party(tgt): return false
	var neutral: bool = not tgt.hostile_now
	start(tgt, true)
	if not active: return false
	if neutral: _provoke(tgt)
	return true

func _hostile_left() -> bool:
	for e in combatants("hostile"):
		if e.c.get("surrendered", false) or e.c.get("unconscious", false): continue
		if (e.c.get("ai_state", "") == "flee" or e.c.get("prey", false)) and MapView.hex_dist(e.hex, map.player.hex) > 14: continue      # game that got away does not hold a fight
		return true
	return false

func stop() -> void:
	if not active: return
	active = false
	player_turn = false
	busy = false
	focus_running = false
	current = null
	_unaware = []
	_turn_id += 1
	for a in order:
		if is_instance_valid(a):
			a.c["ap"] = 0
			a.c["statuses"].erase("defending")
			if a.has_meta("last_att"): a.remove_meta("last_att")
			if a.c.get("prey", false): a.hostile_now = false      # A40: a deer that got away is game again, not an enemy
			_revive(a)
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
			if MapView.hex_dist(e.hex, p.hex) <= Rules.sight(e.c) * map.weather_sight() and map.los(e.hex, p.hex):
				G.say("You cannot disengage while the enemy can see you.", "bad")
				return
	stop()

func _check_end() -> bool:
	if not active: return true
	if map.player.dead:
		active = false
		player_turn = false
		busy = false
		focus_running = false
		_turn_id += 1
		Audio.pop_music()
		changed.emit()
		return true
	if not _hostile_left():
		stop()
		return true
	return false

func _next() -> void:
	if not active: return
	if _check_end(): return
	var found := false
	for guard in 200:
		idx += 1
		if idx >= order.size():
			idx = 0
		if idx == 0:
			if round_no >= 1 and _standoff(): return
			round_no += 1
			_join_late()
		var cand = order[idx]
		if _gone(cand): continue                    # removed from the map during the fight
		current = cand
		if not current.dead and not current.c.get("unconscious", false) and not current.c.get("surrendered", false):
			found = true
			break
	if not found:
		# nobody left who could act (should not happen while the player lives): end cleanly instead of looping
		stop()
		return
	_begin_turn(current)

func progress() -> void:
	## Call when something happened that keeps a fight alive (an attack, damage, a step towards the enemy).
	_round_progress = true

func _standoff() -> bool:
	## A fight in which for QUIET_ROUNDS rounds nobody attacked, nobody was hurt and no enemy came closer cannot be won
	## by either side (an enemy behind a wall or on a ledge that sees the party but has no way to it). It breaks off;
	## those enemies hold their ground until they find a way or a line of fire, or until the player attacks them.
	if _round_progress:
		_quiet = 0
		_round_progress = false
		return false
	_quiet += 1
	if _quiet < QUIET_ROUNDS: return false
	for e in combatants("hostile"):
		if not _gone(e) and not e.dead: e.set_meta("standoff", 0)
	G.say("Nobody can get at anybody. The fight breaks off.", "combat")
	stop()
	return true

func standoff_over(a: Actor) -> bool:
	## True when an enemy that was left in a standoff can fight again: it can hit somebody of the party from where it
	## stands, or it has found a way to them. A runaway stays out of it until it has recovered.
	if a.c.get("ai_state", "") == "flee" and float(a.c.get("hp", 0)) <= Rules.max_hp(a.c) * 0.5: return false
	for p in map.actors:
		if p.dead or not _is_party(p): continue
		if can_attack(a, p) == "": return true
		if MapView.hex_dist(a.hex, p.hex) <= 30 and not map.find_path(a.hex, p.hex, a, 1).is_empty(): return true
	return false

func _join_late() -> void:
	## Hostiles that were not part of the fight join at the start of a round once they can see the party.
	for a in map.actors:
		if a.dead or order.has(a) or not a.hostile_now or a.c.get("unconscious", false) or a.c.get("inside", false): continue
		for p in combatants("player"):
			if MapView.hex_dist(a.hex, p.hex) <= Rules.sight(a.c) * map.weather_sight() and map.los(a.hex, p.hex):
				a.aware = true
				a.stop()
				a.c["ap"] = 0
				order.append(a)
				a.float_text("!", Color("ff5a48"))
				_round_progress = true
				G.say("%s joins the fight." % a.c.get("name", "Someone"), "bad")
				break

func _begin_turn(a: Actor) -> void:
	var c: Dictionary = a.c
	_turn_id += 1
	_turn_t = 0.0
	var tok := _turn_id
	if not _is_party(a): _unaware.erase(a)          # whoever gets to act is no longer surprised
	c["statuses"].erase("defending")
	# status ticks
	var skip := false
	var skip_name := "Stunned"
	for s in c["statuses"].keys():
		var sd: Dictionary = DB.statuses.get(s, {})
		if sd.has("dot"):
			var d := int(sd["dot"])
			if s == "poisoned": d = maxi(1, int(d * (1.0 - Rules.resist(c, "poison") / 100.0)))
			# whoever wounded the victim last gets the credit when it bleeds out
			_raw_damage(a, d, sd.get("name", s), a.get_meta("last_att") if a.has_meta("last_att") else null)
			if a.dead or c.get("unconscious", false): break
		if sd.get("skip", false):
			skip = true
			skip_name = sd.get("name", "Stunned")
		if int(c["statuses"][s]) < 9000:
			c["statuses"][s] = int(c["statuses"][s]) - 1
			if int(c["statuses"][s]) <= 0: c["statuses"].erase(s)
	if a.dead or c.get("unconscious", false):
		_next.call_deferred()
		return
	c["ap"] = maxi(1, Rules.max_ap(c) + (int(Rules.mod(c, "ap_first_round")) if round_no == 1 else 0))
	G.Mut.turn_start(self, a)      # A08: Rapid Knit, Sunskin, cooldowns, spasms of an unstable body, Static Veil
	a.refresh_bar()
	turn_started.emit(a)
	changed.emit()
	if skip:
		player_turn = false
		c["ap"] = 0
		a.float_text(skip_name, Color("ffd24a"))
		if _is_party(a): G.say("%s loses the turn (%s)." % [c["name"], skip_name.to_lower()], "bad")
		await get_tree().create_timer(0.5).timeout
		if tok == _turn_id and active: _next()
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
		await _ai_turn(a, tok)
		if tok != _turn_id: return          # the watchdog (or the end of the fight) already moved on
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
	var px = map.ext.get("pathing")                 # A14: action points by terrain (data/floors.json)
	if px != null: n = px.afford(p, path)
	if n <= 0:
		G.say("Not enough action points to move.", "bad"); return
	if not active or not player_turn or busy: return
	busy = true
	changed.emit()
	await _ai_move(p, path.slice(0, n), 5.0)      # charges only the hexes really walked, cannot hang
	busy = false
	_overwatch_triggers(p)
	changed.emit()
	_auto_end()

func _walk(a: Actor, path: Array, spd := 5.5) -> void:
	## Walks and waits until the actor has arrived. Never hangs: after a generous time limit (or when the actor
	## dies or is removed on the way) the wait ends and the actor is snapped onto its hex.
	if path.is_empty() or not is_instance_valid(a) or a.dead: return
	if a._body == null:
		# no sprite sheet (missing art): such an actor never animates, so it is moved hex by hex at once
		for hx in path:
			if not map.can_step(a, hx): break
			map.move_actor(a, hx)
		a.position = MapView.hex_pos(a.hex)
		return
	a.speed = spd
	var left := 1.5 + path.size() * 1.0
	a.walk(path.duplicate())                        # the actor consumes the array it is given
	while is_instance_valid(a) and not a.dead and (a.moving or a.path.size() > 0) and left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
	if is_instance_valid(a) and (a.moving or a.path.size() > 0):
		a.path = []
		a.moving = false
		a.position = MapView.hex_pos(a.hex)

func _ai_move(a: Actor, path: Array, spd := 5.5) -> int:
	## Walk along the path and pay action points for the hexes actually covered. Returns that number.
	var from := a.hex
	var px = map.ext.get("pathing")                 # A14: terrain costs; never walk further than the action points pay for
	if px != null and is_instance_valid(a): path = path.slice(0, px.afford(a, path))
	await _walk(a, path, spd)
	if not is_instance_valid(a): return 0
	var walked := 0 if a.hex == from else path.find(a.hex) + 1
	if walked > 0 and not _is_party(a) and a.c.get("ai_state", "") != "flee": _round_progress = true      # an enemy on the move keeps the fight alive
	if px != null and is_instance_valid(px): px.charge(a, path, walked)      # A14
	else: a.c["ap"] = maxi(0, int(a.c.get("ap", 0)) - walked * Rules.move_cost(a.c))
	changed.emit()
	return walked

func attack_cost(a: Actor, aimed: bool) -> int:
	var w := Rules.weapon(a.c)
	return maxi(1, int(w["ap"]) + (1 if aimed else 0) + (int(Rules.mod(a.c, "ap_aimed")) if aimed else 0))

func part_cost(a: Actor, part: String) -> int:
	## AP for one attack at the given body part (an unaimed attack goes for the torso).
	return attack_cost(a, part != "torso")

func player_attack(tgt: Actor, part := "") -> void:
	if not active:
		# attacking somebody outside combat (attack mode, FOCUS): the player's first blow opens the fight
		if busy or tgt == null or tgt.dead or not ambush(tgt): return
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
	if not a.moving: a.reload_move()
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

func shot_ctx(att: Actor, tgt: Actor, w: Dictionary) -> Dictionary:
	## Circumstances of an attack for Rules.hit_chance / Rules.roll_damage (the same for previews and real shots).
	return {"weapon": w, "cover": map.cover_between(att.hex, tgt.hex), "dark": map.dark_for(att, tgt), "haze": map.haze(att.hex, tgt.hex),
		"bright": map.def.get("outdoor", true) and map.daylight() > 0.8}

func chance(att: Actor, tgt: Actor, part := "torso") -> int:
	## Hit chance in percent for the next attack of `att` on `tgt`; 0 when the attack is impossible from here.
	if att == null or tgt == null or att.dead or tgt.dead or can_attack(att, tgt) != "": return 0
	var w := Rules.weapon(att.c)
	return Rules.hit_chance(att.c, tgt.c, MapView.hex_dist(att.hex, tgt.hex), part, shot_ctx(att, tgt, w))

func _roll(att_c: Dictionary, tgt_c: Dictionary, part: String, ctx: Dictionary, force_crit := false) -> Dictionary:
	## Damage roll; a DECISIVE shot is a guaranteed critical. Rules has no switch for that, so the attacker
	## gets an overwhelming critical bonus for the length of this one roll.
	if not force_crit: return Rules.roll_damage(att_c, tgt_c, part, ctx)
	var had: bool = att_c.has("mods")
	var m: Dictionary = att_c.get("mods", {})
	var old = m.get("crit")
	m["crit"] = float(m.get("crit", 0.0)) + 1000.0
	att_c["mods"] = m
	var res := Rules.roll_damage(att_c, tgt_c, part, ctx)
	if old == null: m.erase("crit")
	else: m["crit"] = old
	if not had: att_c.erase("mods")
	if not res.get("crit", false):
		# should the rules ever cap the critical chance: a DECISIVE hit stays a critical
		res["crit"] = true
		res["dmg"] = maxi(1, int(round(float(res["dmg"]) * (1.75 + Rules.mod(att_c, "crit_mult") / 100.0))))
	return res

func attack(att: Actor, tgt: Actor, part := "torso", decisive := false) -> bool:
	if att.dead or tgt.dead: return false
	_round_progress = true
	if not Rules.PARTS.has(part): part = "torso"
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
	# special properties of rare weapons: a higher rate of fire adds shots, "projectiles" adds hits to every shot
	var planned := shots
	shots += Rules.extra_shots(w, shots)
	if inst != null and String(w["ammo"]) != "": shots = mini(shots, int(inst.get("ammo", 1)))
	var per_shot := 1 + int(w.get("projectiles", 0))
	# surprise: the first blow of a fight the player opened hits a target that did not see it coming
	var sneak: bool = is_player and (not tgt.aware or _unaware.has(tgt))
	if is_player: _unaware = []
	tgt.aware = true
	if not tgt.hostile_now and _is_party(att) and not _is_party(tgt):
		_provoke(tgt)
	if decisive and is_player:
		# the Focus charge is spent on the shot, hit or miss
		c["focus"] = 0
		G.say("DECISIVE shot.", "combat")
	else:
		decisive = false
	var hit_t: float = att.strike(w)      # a heavy blow with both hands lands later than a stab
	await get_tree().create_timer(hit_t).timeout
	if _gone(att) or _gone(tgt):
		# somebody was taken off the map (script effect, map change) while the blow was in the air
		busy = false
		changed.emit()
		return false
	Audio.sfx(w.get("sfx", "swing"), 0.06)
	if not w["melee"] and not (w.get("flags", []) as Array).has("thrown"):
		att.flash()
	if inst != null:
		if String(w["ammo"]) != "": inst["ammo"] = int(inst.get("ammo", 0)) - shots
		if inst.has("cond"):
			inst["cond"] = maxf(0.0, float(inst["cond"]) - randf_range(0.2, 0.7) * shots * maxf(0.0, 1.0 - Rules.mod(c, "wear_pct") / 100.0))
			if float(inst["cond"]) <= 0.0 and is_player: G.say("Your %s breaks." % w["name"], "bad")
	for i in shots * per_shot:
		var s := i / per_shot                       # the shot; i counts projectiles
		if _gone(att) or _gone(tgt) or tgt.dead or tgt.c.get("unconscious", false): break
		var ctx := shot_ctx(att, tgt, w)
		ctx["sneak"] = sneak and i == 0
		if w.has("streak"): ctx["streak"] = _streak(att, tgt)
		var ch := Rules.hit_chance(c, tgt.c, d, part, ctx)
		if s > 0: ch = maxi(5, ch - 10 * mini(s, planned - 1))
		ch = G.Mut.hit_mod(self, att, tgt, ch, w, i)      # A08: Future Twitch (0 = foreseen), Static Veil
		if not w["melee"]: _tracer(att, tgt, w)
		if randi() % 100 < ch:
			var res := _roll(c, tgt.c, part, ctx, decisive and i == 0)
			if i % per_shot > 0:
				for k in ["dmg", "leech"]: res[k] = int(ceil(float(res[k]) * float(w.get("projectile_pct", 100)) / 100.0))
			if w.has("streak"): att.set_meta("streak", [tgt.get_instance_id(), _streak(att, tgt) + 1])
			_no_focus = decisive
			_apply_hit(att, tgt, res, part, w)
			_no_focus = false
		else:
			tgt.float_text("Miss", Color(0.8, 0.8, 0.8))
			if is_player or _is_party(tgt): G.say("%s misses %s." % [c["name"], tgt.c["name"]], "dim")
			Audio.sfx("miss", 0.1, -6.0)
			if not w["melee"]: _stray(att, tgt, w)
		if shots * per_shot > 1: await get_tree().create_timer(0.09).timeout
	if not _gone(att) and not _gone(tgt) and (int(w.get("blast", 0)) > 0 or w.get("flags", []).has("explosive") or w.get("flags", []).has("blast")):
		_blast(att, tgt.hex, w)
	# weapons agent: "thrown" weapons (grenades, fire bottles, throwing knives) are used up; the next one is drawn
	if inst != null and (w.get("flags", []) as Array).has("thrown") and randf() * 100.0 >= float(w.get("keep", 0)): Rules.consume_thrown(c, inst)
	await get_tree().create_timer(0.38).timeout
	busy = false
	G.changed.emit()
	changed.emit()
	_check_end()
	return true

func _streak(att: Actor, tgt: Actor) -> int:
	## Hits in a row by att on this target ("streak" of a rare weapon). A miss does not end the row, another target does.
	var st: Array = att.get_meta("streak", [0, 0])
	return int(st[1]) if int(st[0]) == tgt.get_instance_id() else 0

func _provoke(tgt: Actor) -> void:
	## The party attacked someone who was not hostile: their whole team turns on the player.
	var team: String = tgt.c.get("team", "neutral")
	if tgt.c.get("prey", false): return              # game: hunting a deer turns nobody against the party
	if tgt.c.get("unconscious", false):
		G.karma_add(-5)                              # striking the helpless
		return
	if tgt.c.get("surrendered", false):
		# attacked after giving up: nothing left to lose, they fight again
		tgt.c.erase("surrendered")
		tgt.hostile_now = true
		G.karma_add(-5)
		G.say("%s gave up and you attacked anyway. They fight on." % tgt.c["name"], "bad")
		if not order.has(tgt) and active: order.append(tgt)
		return
	if team == "neutral" or team == "":
		# "neutral" is everybody without a side, all over the world: only the victim and the unaffiliated people
		# who can see it turn on the party (they change to the team "hostile"; civilians among them will run)
		for a in map.actors:
			if a.dead or _is_party(a) or a.c.get("companion", false) or String(a.c.get("team", "neutral")) != "neutral": continue
			if a == tgt or (MapView.hex_dist(a.hex, tgt.hex) <= 14 and map.los(a.hex, tgt.hex)): a.c["team"] = "hostile"
	else:
		G.set_hostile(team, true)
		if DB.factions.has(team): G.rep_add(team, -25)
	G.karma_add(-5)
	map.refresh_hostility()
	tgt.hostile_now = true
	for a in map.actors:
		if not a.dead and a.hostile_now and not order.has(a) and not a.c.get("inside", false) and MapView.hex_dist(a.hex, tgt.hex) <= 22:
			a.aware = true
			a.c["ap"] = 0
			order.append(a)

func _tracer(att: Actor, tgt: Actor, w: Dictionary) -> void:
	var fire = map.ext.get("fire")
	if fire != null and String(w.get("dtype", "")) == "fire" and (w.get("flags", []) as Array).has("close"):
		# a flamethrower shoots no line but a jet of fire (ext/fire.gd)
		fire.jet(att.position + (att.muzzle() * att.scale if att.hand_model() != "" else Vector2(0, -62)), tgt.position + Vector2(0, -50))
		return
	var l := Line2D.new()
	l.width = 2.0
	var energy: bool = w["dtype"] == "energy" or w["dtype"] == "electric"
	l.default_color = Color(0.5, 1.0, 0.6, 0.95) if energy else Color(1.0, 0.9, 0.6, 0.8)
	if energy: l.width = 3.0
	l.add_point(att.position + (att.muzzle() * att.scale if att.hand_model() != "" else Vector2(0, -62)))
	l.add_point(tgt.position + Vector2(randf_range(-8, 8), -55 + randf_range(-12, 12)))
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.16 if not energy else 0.3)
	tw.tween_callback(l.queue_free)

func _stray(att: Actor, tgt: Actor, w: Dictionary) -> void:
	## Missed shots can hit somebody standing close to the target (friendly fire).
	for o in map.actors:
		if o == att or o == tgt or o.dead or o.c.get("inside", false): continue
		if MapView.hex_dist(o.hex, tgt.hex) <= 1 and randf() < 0.18:
			var res := Rules.roll_damage(att.c, o.c, "torso", {"weapon": w})
			G.say("The stray shot hits %s!" % o.c["name"], "bad")
			# decide before the hit: a victim that surrenders or drops from it was still a bystander
			var bystander: bool = not o.hostile_now and _is_party(att) and not _is_party(o) and not o.c.get("surrendered", false)
			_apply_hit(att, o, res, "torso", w)
			if bystander: _provoke(o)
			return

func _blast(att: Actor, center: Vector2i, w: Dictionary) -> void:
	Audio.sfx("explosion")
	map._shake = 9.0
	map.flash_light(MapView.hex_pos(center) + Vector2(0, -30), Color(1.0, 0.7, 0.4), 0.35)
	if String(w.get("dtype", "")) == "fire" and map.ext.get("fire") != null:
		map.ext["fire"].ignite(center, 1 if int(w.get("blast", 1)) >= 1 else 0)      # a fire bottle: the ground goes on burning
	for o in map.actors:
		if o.dead or o.c.get("inside", false): continue
		var d := MapView.hex_dist(o.hex, center)
		var radius := int(w.get("blast", w.get("radius", 2)))        # item schema: "blast" = radius in hexes
		if d >= 1 and d <= maxi(1, radius):
			var res := Rules.roll_damage(att.c, o.c, "torso", {"weapon": w})
			res["dmg"] = maxi(1, int(res["dmg"] * (0.7 if d == 1 else 0.4)))
			var was_neutral: bool = not o.hostile_now and not _is_party(o)
			_apply_hit(att, o, res, "torso", w)
			if was_neutral and _is_party(att): _provoke(o)

func _apply_hit(att, tgt: Actor, res: Dictionary, part: String, w: Dictionary) -> void:
	var dmg: int = G.difficulty_damage(int(res["dmg"]), tgt.c)    # settings: combat difficulty
	for dh in dmg_hooks:
		if dh.is_valid(): dmg = int(dh.call(att, tgt, dmg, res, w))
	var tc: Dictionary = tgt.c
	dmg = G.Mut.on_damage(self, att, tgt, dmg, res, w)      # A08: mutation hooks (Shared Pain, Scar Memory, Scent Reader ...)
	res["dmg"] = dmg
	tc["hp"] = int(tc["hp"]) - dmg
	# weapons agent: lifesteal ("leech" on weapons and affixes); Rules.roll_damage computes the amount
	if att != null and att != tgt and int(res.get("leech", 0)) > 0 and not att.dead:
		att.c["hp"] = mini(Rules.max_hp(att.c), int(att.c["hp"]) + int(res["leech"]))
		att.refresh_bar()
	if att != null: tgt.set_meta("last_att", att)
	# Focus charge: builds with every hit the player lands and every hit the player takes
	if not _no_focus and not map.player.dead:
		if att == map.player and tgt != map.player: focus_gain(FOCUS_HIT)
		elif tgt == map.player: focus_gain(FOCUS_TAKEN)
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
	var st: String = res.get("status", "")
	if st != "" and int(tc["hp"]) > 0:
		if st == "disarmed":
			var wi = Rules.weapon_inst(tc)
			if wi != null and not tc.has("natural"):
				tc["eq"].erase("weapon"); tc["inv"].append(wi)
				tgt.float_text("Disarmed", Color("ffd24a"))
				tgt.rebuild()
		elif G.Mut.block_status(self, tgt, st):      # A08: Bone Bloom refuses a crippling injury
			pass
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
	res["w"] = w                                  # (ext/blood.gd: what it was done with, and where)
	res["part"] = part
	hit.emit(att, tgt, res)

func _raw_damage(tgt: Actor, dmg: int, source: String, att) -> void:
	if att != null: _round_progress = true
	tgt.c["hp"] = int(tgt.c["hp"]) - dmg
	tgt.float_text("%d" % dmg, Color(0.8, 1.0, 0.4))
	if _is_party(tgt): G.say("%s suffers %d damage from %s." % [tgt.c["name"], dmg, source], "bad")
	if int(tgt.c["hp"]) <= 0: _down(tgt, att, {})
	tgt.refresh_bar()

func _down(tgt: Actor, att, w: Dictionary) -> void:
	var tc: Dictionary = tgt.c
	if G.Mut.cheat_death(self, tgt): return      # A08: Spare Heart
	var back := int(w.get("refund", 0))          # rare weapons: action points back for a downed enemy
	if back > 0 and active and att != null and att != tgt and is_instance_valid(att) and not tc.get("unconscious", false):
		att.c["ap"] = mini(Rules.max_ap(att.c), int(att.c.get("ap", 0)) + back)
		att.float_text("+%d AP" % back, Color("ffd24a"))
	var soft: bool = nonlethal and att == map.player and (w.get("melee", false)) and not Rules.has_flag(tc, "mechanical")
	if soft and not _is_party(tgt):
		tc["hp"] = 1
		if tc.get("unconscious", false): return        # already out cold: a careful blow does nothing more
		tc["unconscious"] = true
		tc["surrendered"] = true
		tc["statuses"].erase("bleeding")               # knocked out, not left to bleed to death
		tc.erase("ai_state")
		tgt.hostile_now = false
		tgt.stop()
		tgt.play("death")
		tgt.float_text("Knocked out", Color("ffd24a"))
		G.say("%s is knocked out." % tc["name"], "combat")
		_reward(tgt, att, 0.8, true)
		return
	kill(tgt, att)

func kill(tgt: Actor, att) -> void:
	var tc: Dictionary = tgt.c
	tc["hp"] = 0
	tgt.die()
	killed.emit(tgt, att)
	if map.occ.get(tgt.hex) == tgt: map.occ.erase(tgt.hex)
	var ds: String = tc.get("sfx", {}).get("die", "")
	if ds != "": Audio.sfx(ds, 0.08)
	G.say("%s dies." % tc["name"], "combat")
	G.set_flag("dead_" + tgt.id)
	if tgt == map.player:
		G.request.emit("player_dead", null)
		return
	if tc.get("companion", false):
		if G.settings.get("permadeath_companions", false) or String(tc.get("guest", "")) != "":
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

func _reward(tgt: Actor, att, mult: float, mercy := false) -> void:
	## mercy: the opponent was spared (knocked out, surrender accepted); that never costs karma.
	if att != null and is_instance_valid(att) and _is_party(att):
		# killing somebody who had given up (or was no enemy at all) weighs on the conscience every time
		if not mercy and not tgt.hostile_now and (tgt.c.get("defeated", false) or DB.factions.has(tgt.c.get("team", ""))): G.karma_add(-10)
		# experience only once per opponent: no second payment for killing the surrendered or the unconscious
		if tgt.c.get("defeated", false): return
		tgt.c["defeated"] = true
		var xpv := int(float(tgt.c.get("xp", int(tgt.c.get("level", 1)) * 25)) * mult)
		G.add_xp(xpv)
		G.state["stats"]["kills"] += 1
		var tpl: String = tgt.c.get("tpl", "")
		G.state["bestiary"][tpl] = int(G.state["bestiary"].get(tpl, 0)) + 1

func _revive(a: Actor) -> void:
	## Companions that went down get back up when the fight is over (unless permadeath is on).
	var c: Dictionary = a.c
	if not a.dead or not c.get("companion", false) or c.get("perma_dead", false) or not G.state["companions"].has(c): return
	if map.player.dead: return
	c["hp"] = maxi(1, Rules.max_hp(c) / 4)
	for s in ["bleeding", "poisoned", "burning", "stunned", "knockdown"]: c["statuses"].erase(s)
	a.dead = false
	if map.occ.has(a.hex) and map.occ[a.hex] != a:
		var h := map.free_hex_near(a.hex, 1)
		a.hex = h
		a.position = MapView.hex_pos(h)
	map.occ[a.hex] = a
	a.play("idle")
	G.set_flag("dead_" + a.id, false)
	G.say("%s gets back up, badly hurt." % c["name"], "good")

# ---------------------------------------------------------------- FOCUS (aimed fire)
func focus_charge() -> int:
	return clampi(int(G.player.get("focus", 0)), 0, FOCUS_MAX)

func focus_full() -> bool:
	return focus_charge() >= FOCUS_MAX

func focus_gain(n: int) -> void:
	var before := focus_charge()
	G.player["focus"] = clampi(before + n, 0, FOCUS_MAX)
	if before < FOCUS_MAX and focus_full():
		G.say("Focus charge is full: one DECISIVE shot is ready (V).", "good")
		Audio.sfx("level_up", 0.0, -10.0)

func focus_budget(tgt: Actor) -> int:
	## Action points the player can plan with: what is left of the turn, or a full first turn when the
	## queue is going to open the fight. 0 while somebody else is acting.
	if active: return int(G.player.get("ap", 0)) if (player_turn and not busy) else 0
	return maxi(1, Rules.max_ap(G.player) + int(Rules.mod(G.player, "ap_first_round")))

func focus_check(tgt: Actor, queue: Array) -> String:
	## "" when the whole queue can be fired now, otherwise the reason it cannot.
	if tgt == null or not is_instance_valid(tgt) or tgt.dead: return "The target is gone."
	if queue.is_empty(): return "Queue at least one shot."
	if active and (not player_turn or busy): return "Wait for your turn."
	var why := can_attack(map.player, tgt)
	if why != "": return why
	var inst = Rules.weapon_inst(G.player)
	var w := Rules.weapon(G.player)
	if inst != null and float(inst.get("cond", 100)) <= 0: return "Your %s is broken." % w["name"]
	var ap := 0
	var rounds := int(inst.get("ammo", 0)) if (inst != null and String(w["ammo"]) != "") else -1
	var decisive := 0
	for q in queue:
		ap += part_cost(map.player, q.get("part", "torso"))
		if rounds >= 0:
			if rounds <= 0: return "Not enough rounds loaded."
			rounds -= mini(maxi(1, int(w.get("burst", 0))), rounds)
		if q.get("decisive", false): decisive += 1
	if ap > focus_budget(tgt): return "Not enough action points."
	if decisive > 1: return "Only one shot can be DECISIVE."
	if decisive == 1 and not focus_full(): return "The Focus charge is not full."
	return ""

func focus_execute(tgt: Actor, queue: Array) -> int:
	## Fires the queued shots [{part, decisive}] in order. Stops when the target is dead, out cold or has given
	## up, or when a shot becomes impossible. Outside combat the first shot opens the fight as an ambush.
	## Returns the number of shots fired.
	if focus_running or queue.is_empty() or tgt == null or not is_instance_valid(tgt) or tgt.dead: return 0
	if not active and not ambush(tgt):
		G.say("FOCUS: you cannot attack that.", "bad")
		return 0
	if not active or not player_turn or busy:
		G.say("FOCUS: wait for your turn.", "bad")
		return 0
	focus_running = true
	var fired := 0
	var why := ""
	for q in queue:
		if not active or not player_turn or map.player.dead: break
		if not is_instance_valid(tgt) or tgt.dead:
			why = "target down"; break
		if tgt.c.get("unconscious", false) or tgt.c.get("surrendered", false):
			why = "target out of the fight"; break
		var ok: bool = await attack(map.player, tgt, q.get("part", "torso"), q.get("decisive", false) and focus_full())
		if not ok:
			why = "shot impossible"; break
		fired += 1
	focus_running = false
	if fired < queue.size() and why != "" and fired > 0 and why != "target down":
		G.say("FOCUS stopped after %d of %d (%s)." % [fired, queue.size(), why], "dim")
	changed.emit()
	_auto_end()
	return fired

func health_estimate(tgt: Actor) -> Dictionary:
	## What the player can tell about a target's health; sharper eyes (Perception) read it more exactly.
	## Returns {text, frac (0..1 as shown), exact: bool}.
	var hp := maxi(0, int(tgt.c.get("hp", 0)))
	var mx := maxi(1, Rules.max_hp(tgt.c))
	var f := clampf(float(hp) / float(mx), 0.0, 1.0)
	var word := "Dead" if tgt.dead else ("Unhurt" if f > 0.95 else ("Lightly wounded" if f > 0.7 else ("Wounded" if f > 0.4 else ("Badly wounded" if f > 0.15 else "Almost dead"))))
	var per := Rules.attr(G.player, "PER")
	if tgt.dead: return {"text": word, "frac": 0.0, "exact": true}
	if per >= 9: return {"text": "%s  %d / %d HP" % [word, hp, mx], "frac": f, "exact": true}
	if per >= 7:
		var lo := int(floor(f * 10.0)) * 10
		return {"text": "%s  about %d-%d%%  (%d-%d HP)" % [word, lo, mini(100, lo + 10), int(mx * lo / 100.0), int(ceil(mx * mini(100, lo + 10) / 100.0))], "frac": (lo + 5) / 100.0, "exact": false}
	if per >= 4:
		var q := clampi(int(round(f * 4.0)), 0, 4)
		if q == 0 and hp > 0: q = 1
		return {"text": "%s  roughly %d%%" % [word, q * 25], "frac": q / 4.0, "exact": false}
	return {"text": word, "frac": [1.0, 0.8, 0.55, 0.3, 0.1][["Unhurt", "Lightly wounded", "Wounded", "Badly wounded", "Almost dead"].find(word)], "exact": false}

func _morale(tgt: Actor, att) -> void:
	var tc: Dictionary = tgt.c
	if tc.get("surrendered", false) or tc.get("unconscious", false): return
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
			tc.erase("ai_state")
			tgt.stop()
			_reward(tgt, att, 1.0, true)
		else:
			if tc.get("ai_state", "") != "flee": G.say("%s turns and runs." % tc["name"], "combat")
			tc["ai_state"] = "flee"
			tgt.float_text("Flees", Color("ffd24a"))

func _overwatch_triggers(_a: Actor) -> void:
	map._check_triggers()

# ---------------------------------------------------------------- artificial intelligence
func _ai_turn(a: Actor, tok := -1) -> void:
	var c: Dictionary = a.c
	await get_tree().create_timer(0.15).timeout
	if _stale(a, tok): return
	if c.get("ai_state", "") == "flee":
		await _ai_flee(a, tok)
		return
	var brain := String(c.get("brain", a.def.get("brain", "")))
	if brain != "" and ai_hooks.has(brain) and (ai_hooks[brain] as Callable).is_valid():
		if await ai_hooks[brain].call(self, a, tok):
			_round_progress = true      # a boss or a special enemy did its own thing
			return
		if _stale(a, tok): return
	var foes := enemies_of(a)
	if foes.is_empty(): return
	if c.get("ai", "") == "civilian" or (not a.hostile_now and not _is_party(a) and c.get("ai", "") != "guard"):
		await _ai_flee(a, tok)
		return
	# heal when badly hurt
	if float(c["hp"]) / float(Rules.max_hp(c)) < 0.35 and int(c["ap"]) >= 2:
		for it in c["inv"]:
			var u: Dictionary = DB.item(it["id"]).get("use", {})
			if u.has("heal") and randf() < 0.7:
				c["ap"] = int(c["ap"]) - 2
				G.use_item(c, it)
				a.float_text("Heals", Color("7dffb0"))
				a.refresh_bar()
				await get_tree().create_timer(0.4).timeout
				break
	_ai_rearm(a)
	var unreachable: Array = []
	var stepped_back := false
	for step in 12:
		if _stale(a, tok) or int(c["ap"]) <= 0: return
		foes = enemies_of(a)
		for u in unreachable: foes.erase(u)
		if foes.is_empty(): return
		var w := Rules.weapon(c)
		var inst = Rules.weapon_inst(c)
		if inst != null:
			var broken: bool = float(inst.get("cond", 100)) <= 0.0
			var empty: bool = String(w["ammo"]) != "" and int(inst.get("ammo", 0)) <= 0
			if broken or (empty and G.count_item(c, w["ammo"]) <= 0):
				# weapon useless (broken or no ammunition left): put it away, fight with fists / natural weapon
				c["eq"].erase("weapon"); c["inv"].append(inst)
				a.rebuild()
				continue
			if empty:
				if not reload(a): return        # ammunition is there, the 2 AP are not: reload next turn
				await get_tree().create_timer(0.35).timeout
				continue
		var tgt: Actor = _pick_target(a, foes, w)
		var d := MapView.hex_dist(a.hex, tgt.hex)
		var cost := attack_cost(a, false)
		var mc := Rules.move_cost(c)
		var in_reach: bool = can_attack(a, tgt) == ""
		if in_reach and int(c["ap"]) >= cost:
			# ranged attackers step back from a melee threat first when they can afford it
			if not w["melee"] and d <= 1 and not stepped_back and int(c["ap"]) >= cost + mc * 2 and randf() < 0.6:
				stepped_back = true
				await _ai_step_away(a, tgt, 2)
				continue
			var part := "torso"
			if not w["melee"] and int(c["ap"]) >= cost + 1 and Rules.skill(c, w["skill"]) > 70 and randf() < 0.25:
				part = ["legs", "arms", "head"][randi() % 3]
			var ok: bool = await attack(a, tgt, part)
			if _stale(a, tok): return
			busy = true
			if not ok: return
			continue
		if in_reach:
			# not enough AP for another attack: spend the rest on cover or on distance
			if not w["melee"]: await _ai_reposition(a, tgt)
			return
		# approach
		var path := map.find_path(a.hex, tgt.hex, a, 1)
		if path.is_empty():
			unreachable.append(tgt)             # walled in: look for somebody else before giving up
			continue
		var steps := mini(int(c["ap"]) / mc, path.size())
		if steps <= 0: return
		if not w["melee"]:
			# stop at the first firing position; go a little further only for cover that still leaves AP for the shot
			var first := -1
			var covered := -1
			for n in range(1, steps + 1):
				var hx: Vector2i = path[n - 1]
				if MapView.hex_dist(hx, tgt.hex) > int(w["range"]) or not map.los(hx, tgt.hex): continue
				if first < 0: first = n
				if n > first + 2: break
				if map.cover_between(tgt.hex, hx) > 0 and int(c["ap"]) - n * mc >= cost:
					covered = n
					break
			if covered > 0: steps = covered
			elif first > 0: steps = first
		var walked: int = await _ai_move(a, path.slice(0, steps), 5.5)
		if walked <= 0: unreachable.append(tgt)   # blocked on the first step: do not try the same way again

func _stale(a, tok: int) -> bool:
	## True when this AI coroutine must stop: fight over, actor gone, or the watchdog already ended its turn.
	return not active or _gone(a) or a.dead or (tok >= 0 and tok != _turn_id)

func _ai_rearm(a: Actor) -> void:
	## An armed character that lost its weapon (disarmed) takes a usable one from the pack: costs 2 AP.
	var c: Dictionary = a.c
	if Rules.weapon_inst(c) != null or c.has("natural") or int(c.get("ap", 0)) < 2: return
	for it in c["inv"]:
		var d: Dictionary = DB.item(it["id"])
		if not d.has("weapon") or float(it.get("cond", 100)) <= 0.0: continue
		var wd: Dictionary = d["weapon"]
		if String(wd.get("ammo", "")) != "" and int(it.get("ammo", 0)) <= 0 and G.count_item(c, wd["ammo"]) <= 0: continue
		c["inv"].erase(it)
		c["eq"]["weapon"] = it
		c["ap"] = int(c["ap"]) - 2
		a.rebuild()
		a.float_text("Rearms", Color("ffd24a"))
		return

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
		if a.c.get("apex", false): s -= float(d) * 5.0                            # it eats what is nearest
		elif f.c.get("apex", false): s += 14.0                                  # and nobody has a worse enemy
		elif f == map.player: s += 4.0
		if s > bs: bs = s; best = f
	return best

func _ai_step_away(a: Actor, from: Actor, n: int) -> int:
	## Up to n steps that each increase the distance to `from`. Returns the hexes walked (0 = cornered).
	var bd := MapView.hex_dist(a.hex, from.hex)
	var cur := a.hex
	var path: Array = []
	n = mini(n, int(a.c["ap"]) / Rules.move_cost(a.c))
	for i in n:
		var cand := cur
		for nb in MapView.neighbors(cur):
			if map.is_blocked(nb) or map.occ.has(nb): continue
			var d := MapView.hex_dist(nb, from.hex)
			if d > bd:
				bd = d; cand = nb
		if cand == cur: break
		path.append(cand); cur = cand
	if path.is_empty(): return 0
	return await _ai_move(a, path, 5.5)

func _ai_reposition(a: Actor, tgt: Actor) -> void:
	## Leftover AP of a shooter: get behind cover, or failing that keep the enemy at a distance.
	if int(a.c["ap"]) < Rules.move_cost(a.c): return
	if await _ai_cover(a, tgt): return
	var near: Actor = null
	for f in enemies_of(a):
		if near == null or MapView.hex_dist(a.hex, f.hex) < MapView.hex_dist(a.hex, near.hex): near = f
	if near != null and MapView.hex_dist(a.hex, near.hex) <= 3:
		await _ai_step_away(a, near, 2)

func _ai_cover(a: Actor, tgt: Actor) -> bool:
	## Moves to the nearest reachable hex that has cover against the target and still a line of fire. True when in cover.
	var mc := Rules.move_cost(a.c)
	if map.cover_between(tgt.hex, a.hex) > 0: return true
	if int(a.c["ap"]) < mc: return false
	var w := Rules.weapon(a.c)
	var reach: Dictionary = map.reach_hexes(a, int(a.c["ap"]))
	var best := a.hex
	var bc := 9999
	for hx in reach:
		if hx == a.hex or int(reach[hx]) >= bc: continue
		if map.cover_between(tgt.hex, hx) <= 0: continue
		if MapView.hex_dist(hx, tgt.hex) > int(w["range"]) or MapView.hex_dist(hx, tgt.hex) <= 1 or not map.los(hx, tgt.hex): continue
		bc = int(reach[hx]); best = hx
	if best == a.hex: return false
	var path := map.find_path(a.hex, best, a)
	if path.is_empty() or path.size() * mc > int(a.c["ap"]): return false
	await _ai_move(a, path, 5.5)
	return a.hex == best

func _ai_flee(a: Actor, tok := -1) -> void:
	var foes := enemies_of(a)
	if foes.is_empty(): return
	var mc := Rules.move_cost(a.c)
	var steps := int(a.c["ap"]) / mc
	var cur := a.hex
	var path: Array = []
	var base := 0.0
	for f in foes: base += MapView.hex_dist(cur, f.hex)
	for i in steps:
		var cand := cur
		var bd := base                                   # every step has to lead away from the enemies
		for nb in MapView.neighbors(cur):
			if map.is_blocked(nb) or map.occ.has(nb) or path.has(nb): continue
			var dsum := 0.0
			for f in foes: dsum += MapView.hex_dist(nb, f.hex)
			if dsum > bd:
				bd = dsum; cand = nb
		if cand == cur: break
		path.append(cand); cur = cand
		base = bd
	if path.size() > 0:
		await _ai_move(a, path, 6.0)
		if is_instance_valid(a): a.c["ap"] = 0
		return
	# cornered: nowhere to run. A cornered animal (or man) fights.
	if a.c.get("ai", "") == "civilian" or (not a.hostile_now and not _is_party(a)):
		a.c["ap"] = 0
		return
	for step in 4:
		if _stale(a, tok): return
		var tgt: Actor = null
		for f in enemies_of(a):
			if can_attack(a, f) == "" and (tgt == null or MapView.hex_dist(a.hex, f.hex) < MapView.hex_dist(a.hex, tgt.hex)): tgt = f
		if tgt == null or int(a.c["ap"]) < attack_cost(a, false): break
		var ok: bool = await attack(a, tgt, "torso")
		if _stale(a, tok): return
		busy = true
		if not ok: break
	a.c["ap"] = 0
