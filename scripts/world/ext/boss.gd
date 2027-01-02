extends Node
## Boss encounters (A25). Map extension: reach it with G.mapview.ext["boss"].
##
## A boss is an actor whose template id is a key of data/bosses.json (DB.bosses). The definition gives it
##   phases     [{id, name, hp (percent at or below which the phase begins), say, mods, per_turn, do, declare}]
##   abilities  [{id, name, kind: area|line|nova|blink|summon|heal, ... tell, hit}]   announced one turn ahead
##              anim: the movement it makes when the blow lands (melee, shoot, or sp1 / sp2 of a figure drawn with them)
##   hazards    [{id, name, every, n, radius, dmg, dtype, status, tell, hit}]          the arena itself
##   guard      [{if, pct, except: [dtypes], say}]                                     damage it shrugs off (dmg_hooks)
##   states     [{id, if, say, hp_pct, no: [abilities], mods, max_summons, helpers, skip, end: yield|disable|kill, vanish, xp, do}]
##   warn       {dist, if, say}           once: what one hears before the line behind which it opens fire (aggro)
##   approach   {dist, dialogue, if}     aggro {dist, if, say, sneak, stealth}     dormant: condition     presence: condition
##   fixtures   [prop definitions placed beside the boss when the map does not have a prop with that id]
##   also: loc (location id of its lair, read by the site generators), public (that place is known to everybody, it is not the boss one goes there for), title, intro, music, static (cannot move),
##   lesser true: an ordinary enemy that only borrows the announced specials (no bar, no boss music, no introduction),
##   ext: the map extension that leads it (ext/croc.gd): prepare, turn and soak for the boss; usable, aim, before, after and
##        cut_short for abilities with "ext": the same name,
##   leash "die" (helpers fall with it), skip_first / skip_text (it does not answer the first blow), arrive / leave texts.
## Rule of the house: nothing a boss does beyond its plain attack lands without a warning. An ability is
## announced on the boss's turn (log line, floating text, marked hexes on the ground) and happens at the
## start of its NEXT turn, on the hexes that were marked. Whoever stands elsewhere by then is not hit.
##
## A hand-made map may carry "boss": {"<actor id or template id>": {"summon": [[x, y]..], "hazards": {"<hazard id>": [[x, y]..]}}}.
## Other scripts: danger_hexes() (hexes that are about to be hit), is_boss(actor), signals below.

signal telegraphed(actor, ability, hexes)       # an ability or hazard was announced
signal resolved(actor, ability, victims)        # it happened; victims = actors that were hit
signal phase_changed(actor, index)
signal settled(actor, how)                      # the encounter ended without the boss dying: "yield" | "disable"

const C_WARN := Color("ffd24a")
const C_BAD := Color("ff5a48")

var map: MapView
var cb: Combat
var rng := RandomNumberGenerator.new()
var _pending := {}                  # actor instance id -> [{ab, hexes, round, turn, taken, at, hazard}]
var _marks: Node2D
var _layer: CanvasLayer
var _bar: Control
var _watch_t := 0.0
var _bar_t := 0.0
var _states_due := false
var _guard_said := {}               # "<actor id>/<round>" -> true (one guard line per round)

# ---------------------------------------------------------------- wiring
func attach(m) -> void:
	map = m
	cb = m.combat
	rng.randomize()
	cb.ai_hooks["boss"] = Callable(self, "_brain")
	cb.dmg_hooks.append(Callable(self, "_dmg"))
	cb.started.connect(_on_started)
	cb.turn_started.connect(_on_turn)
	cb.hit.connect(_on_hit)
	cb.killed.connect(_on_killed)
	cb.ended.connect(_on_ended)
	G.changed.connect(_on_changed)
	G.request.connect(_on_request)
	G.time_passed.connect(_on_time)
	_marks = _Marks.new()
	_marks.ext = self
	_marks.z_index = -4
	map.add_child(_marks)
	_layer = CanvasLayer.new()
	_layer.layer = 9
	add_child(_layer)
	_bar = _BossBar.new()
	_layer.add_child(_bar)
	_bar.visible = false
	for a in map.actors: _adopt(a)
	_presence()
	_fixtures()
	_on_changed()                                     # states that became true while the party was elsewhere

func _exit_tree() -> void:
	if G.changed.is_connected(_on_changed): G.changed.disconnect(_on_changed)
	if G.request.is_connected(_on_request): G.request.disconnect(_on_request)
	if G.time_passed.is_connected(_on_time): G.time_passed.disconnect(_on_time)

# ---------------------------------------------------------------- lookups
func is_boss(a) -> bool:
	return a != null and is_instance_valid(a) and DB.bosses.has(String(a.c.get("tpl", "")))

func is_lesser(a) -> bool:
	## An ordinary enemy of the world that has one of the announced specials: no bar, no music of its own.
	return bool(boss_def(a).get("lesser", false))

func boss_def(a) -> Dictionary:
	return DB.bosses.get(String(a.c.get("tpl", "")), {})

func state(a) -> Dictionary:
	## Saved with the actor (JSON only): phase index, turn counter, cooldowns, applied states.
	if not (a.c.get("bs") is Dictionary): a.c["bs"] = {}
	var st: Dictionary = a.c["bs"]
	for k in ["cd", "done", "hz"]:
		if not (st.get(k) is Dictionary): st[k] = {}
	if not (st.get("no") is Array): st["no"] = []
	if not st.has("phase"): st["phase"] = 0
	if not st.has("turn"): st["turn"] = 0
	return st

func phase_of(a) -> Dictionary:
	var ph: Array = boss_def(a).get("phases", [])
	if ph.is_empty(): return {}
	return ph[clampi(int(state(a)["phase"]), 0, ph.size() - 1)]

func bosses(alive_only := true) -> Array:
	var out: Array = []
	for a in map.actors:
		if is_boss(a) and not (alive_only and a.dead): out.append(a)
	return out

func pending(a) -> Array:
	return _pending.get(a.get_instance_id(), [])

func danger_hexes() -> Dictionary:
	## hex -> name of what is about to hit it. Companion and test AI can step out of these.
	var out := {}
	for k in _pending:
		for p in _pending[k]:
			if not _hurts(p): continue
			for h in p["hexes"]: out[h] = String(p["ab"].get("name", "Danger"))
	return out

func _hurts(p: Dictionary) -> bool:
	return ["area", "line", "nova", "blink", "hazard", "ext"].has(String(p["ab"].get("kind", "area")))

func _map_info(a) -> Dictionary:
	var all: Dictionary = map.def.get("boss", {}) if map.def.get("boss") is Dictionary else {}
	if all.get(a.id) is Dictionary: return all[a.id]
	if all.get(String(a.c.get("tpl", ""))) is Dictionary: return all[String(a.c.get("tpl", ""))]
	return {}

func _adopt(a) -> void:
	if not is_boss(a): return
	if String(a.c.get("brain", "")) == "": a.c["brain"] = "boss"

func _fmt(text: String, a, tgt = null) -> String:
	var t := text.replace("{boss}", String(a.c.get("name", "It")))
	var tn := "you"
	if tgt != null and is_instance_valid(tgt) and tgt != map.player: tn = String(tgt.c.get("name", "someone"))
	return t.replace("{target}", tn)

# ---------------------------------------------------------------- combat events
func _on_started() -> void:
	_guard_said.clear()
	for a in map.actors:
		_adopt(a)
		if not is_boss(a) or a.dead or not a.hostile_now: continue
		var bd := boss_def(a)
		var st := state(a)
		if st.get("off", false): continue
		_apply_mods(a)
		if not st.get("intro", false):
			st["intro"] = true
			if bd.has("skip_first"): st["skip"] = int(st.get("skip", 0)) + int(bd["skip_first"])   # it does not answer the first blow
			if bd.has("intro"): G.say(_fmt(String(bd["intro"]), a), "quest")
		if not is_lesser(a): Audio.music(String(bd.get("music", "boss")), 0.6)
	_refresh_bar()

func _on_turn(a) -> void:
	_adopt(a)                                         # summoned and late arrivals get their brain here
	if is_boss(a) and not is_lesser(a) and a.hostile_now and not a.dead and cb.active:
		Audio.music(String(boss_def(a).get("music", "boss")), 0.6)
	_refresh_bar()

func _on_hit(_att, tgt, res) -> void:
	if tgt == null or not is_instance_valid(tgt) or not is_boss(tgt) or tgt.dead: return
	for p in pending(tgt): p["taken"] = int(p.get("taken", 0)) + int(res.get("dmg", 0))
	_check_phase(tgt)
	_refresh_bar()

func _on_killed(tgt, _att) -> void:
	if tgt == null or not is_instance_valid(tgt): return
	if is_boss(tgt):
		_pending.erase(tgt.get_instance_id())
		_marks.queue_redraw()
		var leash := String(boss_def(tgt).get("leash", ""))
		if leash == "die":
			for s in map.actors.duplicate():
				if s.dead or String(s.c.get("summoner", "")) != tgt.id: continue
				s.float_text("Gone", C_WARN)
				cb.kill(s, null)
	_refresh_bar()

func _on_ended() -> void:
	_pending.clear()
	_marks.queue_redraw()
	_refresh_bar()

func _on_changed() -> void:
	## A flag may have been set by a prop or a dialogue: states are looked at once this frame is over.
	if _states_due: return
	_states_due = true
	_late_states.call_deferred()

func _late_states() -> void:
	_states_due = false
	if map == null or not is_instance_valid(map): return
	for a in bosses():
		_apply_states(a)

func _on_request(what: String, arg) -> void:
	if what == "dismiss_team": dismiss_team(String(arg))

func _on_time(_minutes: int) -> void:
	_presence()

# ---------------------------------------------------------------- damage hook
func _dmg(att, tgt, dmg: int, res: Dictionary, weapon: Dictionary) -> int:
	if tgt == null or not is_instance_valid(tgt) or not is_boss(tgt) or dmg <= 0: return dmg
	var st := state(tgt)
	if st.get("off", false): return dmg
	var dt := String(res.get("dtype", weapon.get("dtype", "normal")))
	for g in boss_def(tgt).get("guard", []):
		if g.has("if") and not G.eval(g["if"]): continue
		if (g.get("except", []) as Array).has(dt): continue
		dmg = maxi(int(g.get("min", 0)), int(round(dmg * float(g.get("pct", 50)) / 100.0)))
		var key := "%s/%d" % [tgt.id, cb.round_no]
		if g.has("say") and not _guard_said.has(key) and att != null and att != tgt:
			_guard_said[key] = true
			G.say(_fmt(String(g["say"]), tgt), "quest")
	var lead = _lead(boss_def(tgt))
	if lead != null: dmg = lead.soak(tgt, dmg, dt, att)
	return dmg

func _lead(what: Dictionary):
	## The map extension named in a boss or an ability ("ext"), or null.
	return map.ext.get(String(what["ext"])) if what.has("ext") else null

# ---------------------------------------------------------------- phases, mods, states
func _apply_mods(a) -> void:
	## Template mods + the mods of the current phase + the mods of every applied state.
	var bd := boss_def(a)
	var st := state(a)
	var m: Dictionary = (DB.actors.get(String(a.c.get("tpl", "")), {}).get("mods", {}) as Dictionary).duplicate()
	var add: Array = [phase_of(a).get("mods", {})]
	for s in bd.get("states", []):
		if st["done"].has(String(s.get("id", ""))) and s.has("mods"): add.append(s["mods"])
	for src in add:
		if not (src is Dictionary): continue
		for k in src: m[k] = float(m.get(k, 0)) + float(src[k])
	if m.is_empty(): a.c.erase("mods")
	else: a.c["mods"] = m

func _check_phase(a) -> void:
	var bd := boss_def(a)
	var phases: Array = bd.get("phases", [])
	if phases.size() < 2 or a.dead: return
	var st := state(a)
	var pct := 100.0 * float(a.c.get("hp", 0)) / float(maxi(1, Rules.max_hp(a.c)))
	var idx := int(st["phase"])
	while idx + 1 < phases.size() and pct <= float(phases[idx + 1].get("hp", 0)):
		idx += 1
		_enter_phase(a, idx)

func _enter_phase(a, idx: int) -> void:
	var bd := boss_def(a)
	var st := state(a)
	var ph: Dictionary = bd["phases"][idx]
	st["phase"] = idx
	_apply_mods(a)
	if ph.has("say"): G.say(_fmt(String(ph["say"]), a), "quest")
	a.float_text(String(ph.get("name", "Phase %d" % (idx + 1))), C_WARN)
	Audio.sfx(String(ph.get("sfx", "alarm")), 0.0, -4.0)
	map._shake = maxf(map._shake, 5.0)
	if ph.has("do"): G.run(ph["do"])
	if ph.has("declare") and cb.active and not a.dead:
		for ab in bd.get("abilities", []):
			if String(ab.get("id", "")) == String(ph["declare"]): _declare(a, ab, true)
	phase_changed.emit(a, idx)
	_refresh_bar()

func _apply_states(a, quiet := false) -> void:
	## States are consequences of what the player did elsewhere (a breaker, a pump, a paper, a conversation).
	if a.dead: return
	var bd := boss_def(a)
	var st := state(a)
	for s in bd.get("states", []):
		var sid := String(s.get("id", ""))
		if sid == "" or st["done"].has(sid): continue
		if not G.eval(s.get("if", "false")): continue
		st["done"][sid] = true
		if s.has("say") and not quiet: G.say(_fmt(String(s["say"]), a), "quest")
		for n in s.get("no", []):
			if not st["no"].has(n): st["no"].append(n)
		if s.has("max_summons"): st["max_sum"] = int(s["max_summons"])
		if s.has("skip"): st["skip"] = int(st.get("skip", 0)) + int(s["skip"])
		_apply_mods(a)
		if s.has("hp_pct"):
			var mx := Rules.max_hp(a.c)
			a.c["hp"] = clampi(int(a.c["hp"]) + int(round(mx * float(s["hp_pct"]) / 100.0)), 1, mx)
			if not quiet: a.float_text("%+d%%" % int(s["hp_pct"]), C_WARN)
			a.refresh_bar()
		if s.get("helpers") is Dictionary:
			var hd: Dictionary = s["helpers"]
			for o in map.actors.duplicate():
				if o == a or o.dead or String(o.c.get("team", "")) != String(a.c.get("team", "")): continue
				if hd.has("status"): G.status_add(o.c, String(hd["status"]), int(hd.get("dur", -1)))
				if hd.get("kill", false): cb.kill(o, null)
		# cancel what it was preparing when the state takes the ability away
		var keep: Array = []
		for p in pending(a):
			if not st["no"].has(String(p["ab"].get("id", ""))): keep.append(p)
		_pending[a.get_instance_id()] = keep
		_marks.queue_redraw()
		if s.has("do") and not quiet: G.run(s["do"])
		if s.has("xp") and not a.c.get("defeated", false):
			a.c["defeated"] = true                     # paid once: killing it afterwards earns nothing more
			if not quiet:
				G.add_xp(int(s["xp"]))
				G.state["bestiary"][String(a.c.get("tpl", ""))] = int(G.state["bestiary"].get(String(a.c.get("tpl", "")), 0)) + 1
		var how := String(s.get("end", ""))
		if how == "kill":
			if not a.dead: cb.kill(a, map.player)
			return
		if how == "yield" or how == "disable":
			_settle(a, how)
			if s.get("vanish", false): map._on_request.call_deferred("remove_actor", a.id)   # it is not there any more
			return
	_check_phase(a)
	_refresh_bar()

func _settle(a, how: String) -> void:
	## The boss stops fighting for good (talked down, tricked, switched off). Its team stands down with it.
	var st := state(a)
	st["off"] = true
	st["how"] = how
	_pending.erase(a.get_instance_id())
	_marks.queue_redraw()
	a.c.erase("ai_state")
	var team := String(a.c.get("team", ""))
	if _own_team(team): G.set_hostile(team, false)
	a.hostile_now = false
	if String(boss_def(a).get("leash", "")) == "die":
		for s in map.actors.duplicate():
			if not s.dead and String(s.c.get("summoner", "")) == a.id: cb.kill(s, null)
	map.refresh_hostility()
	settled.emit(a, how)
	_refresh_bar()
	if cb.active: cb._check_end.call_deferred()

func _own_team(team: String) -> bool:
	## A team that belongs to one encounter (not a faction and not one of the world's standing enemies).
	return team != "" and not ["player", "neutral", "raiders", "beasts", "hollows", "machines", "hostile"].has(team) and not DB.factions.has(team)

func dismiss_team(team: String) -> void:
	## Script effect dismiss_team('<team>'): everybody of that team who is not a boss leaves the map for good.
	if not _own_team(team): return
	for o in map.actors.duplicate():
		if o == map.player or o.dead or is_boss(o) or String(o.c.get("team", "")) != team: continue
		map._on_request("remove_actor", o.id)

# ---------------------------------------------------------------- the boss's turn
func _brain(c: Combat, a: Actor, tok: int) -> bool:
	var bd := boss_def(a)
	if bd.is_empty(): return false
	var st := state(a)
	_apply_states(a)
	if c._stale(a, tok): return true
	if st.get("off", false) or not a.hostile_now:
		a.c["ap"] = 0
		return true
	st["turn"] = int(st["turn"]) + 1
	# 1. what was announced on the last turn happens now
	var due: Array = []
	var later: Array = []
	for p in pending(a):
		if p.get("hold", false):
			p["hold"] = false                           # announced outside its own turn: the party gets a full turn first
			later.append(p)
		else: due.append(p)
	_pending[a.get_instance_id()] = later
	for p in due:
		await _resolve(a, p)
		if c._stale(a, tok) or map.player.dead:
			_marks.queue_redraw()
			return true
	_marks.queue_redraw()
	_check_phase(a)
	if int(st.get("skip", 0)) > 0:
		st["skip"] = int(st["skip"]) - 1
		a.float_text(String(bd.get("skip_text", "Stalled")), C_WARN)
		a.c["ap"] = 0
		_refresh_bar()
		return true
	# 2. the arena
	_declare_hazards(a)
	var lead = _lead(bd)
	if lead != null:
		await lead.prepare(c, a, tok)
		if c._stale(a, tok): return true
	# 3. announce what comes next
	var rooted := false
	var told := 0
	for i in int(phase_of(a).get("per_turn", 1)):
		var ab := _choose(a)
		if ab.is_empty(): break
		if _declare(a, ab):
			told += 1
			if ab.get("root", false): rooted = true
	_refresh_bar()
	if told > 0:
		await get_tree().create_timer(0.35).timeout
		if c._stale(a, tok): return true
	if rooted:
		a.c["ap"] = 0
		return true
	if bd.get("static", false):
		await _static_turn(c, a, tok)
		return true
	if lead != null: return await lead.turn(c, a, tok)
	return false                                      # the stock AI spends the rest of the action points (move, attack)

func _static_turn(c: Combat, a: Actor, tok: int) -> void:
	## A boss that cannot move: plain attacks at whoever is in reach, then the turn is over.
	for i in 6:
		if c._stale(a, tok): return
		var cost := c.attack_cost(a, false)
		if int(a.c.get("ap", 0)) < cost: break
		var tgt: Actor = null
		for f in c.enemies_of(a):
			if c.can_attack(a, f) != "": continue
			if tgt == null or MapView.hex_dist(a.hex, f.hex) < MapView.hex_dist(a.hex, tgt.hex): tgt = f
		if tgt == null: break
		var ok: bool = await c.attack(a, tgt, "torso")
		if c._stale(a, tok): return
		c.busy = true
		if not ok: break
	if is_instance_valid(a): a.c["ap"] = 0

# ---------------------------------------------------------------- choosing and announcing
func _usable(a, ab: Dictionary) -> bool:
	var st := state(a)
	var id := String(ab.get("id", ""))
	if st["no"].has(id): return false
	if int(st["cd"].get(id, 0)) > int(st["turn"]): return false
	var phs: Array = ab.get("phases", [])
	if not phs.is_empty() and not phs.has(String(phase_of(a).get("id", ""))): return false
	if ab.has("if") and not G.eval(ab["if"]): return false
	for p in pending(a):
		if String(p["ab"].get("id", "")) == id: return false
	var lead = _lead(ab)
	if lead != null and not lead.usable(a, ab): return false
	var kind := String(ab.get("kind", "area"))
	if lead != null and kind == "ext": return true
	match kind:
		"summon":
			return _summons(a) < _summon_cap(a, ab)
		"heal":
			var pct := 100.0 * float(a.c["hp"]) / float(maxi(1, Rules.max_hp(a.c)))
			if pct > float(ab.get("below", 70)): return false
			if String(ab.get("when", "")) == "unseen": return _target(a, {"range": 99}) == null
			return true
		"nova":
			var r := int(ab.get("radius", 2)) + int(ab.get("reach", 1))
			for f in cb.enemies_of(a):
				if MapView.hex_dist(a.hex, f.hex) <= r: return true
			return false
		_:
			var t := _target(a, ab)
			if t == null: return false
			return MapView.hex_dist(a.hex, t.hex) >= int(ab.get("min_range", 0))

func _choose(a) -> Dictionary:
	var pool: Array = []
	var total := 0.0
	for ab in boss_def(a).get("abilities", []):
		if not _usable(a, ab): continue
		pool.append(ab)
		total += float(ab.get("w", 1.0))
	if pool.is_empty(): return {}
	var r := rng.randf() * total
	for ab in pool:
		r -= float(ab.get("w", 1.0))
		if r <= 0.0: return ab
	return pool[-1]

func _target(a, ab: Dictionary) -> Actor:
	## Nearest enemy the ability can be aimed at ("indirect" abilities need no line of sight).
	var best: Actor = null
	var bd := 9999
	for f in cb.enemies_of(a):
		var d := MapView.hex_dist(a.hex, f.hex)
		if d > int(ab.get("range", 14)): continue
		if not ab.get("indirect", false) and not map.los(a.hex, f.hex): continue
		if d < bd or (d == bd and f == map.player):
			bd = d
			best = f
	return best

func _summons(a) -> int:
	var n := 0
	for s in map.actors:
		if not s.dead and String(s.c.get("summoner", "")) == a.id: n += 1
	return n

func _summon_cap(a, ab: Dictionary) -> int:
	var cap := int(ab.get("max", 4))
	var st := state(a)
	if st.has("max_sum"): cap = mini(cap, int(st["max_sum"]))
	return cap

func _declare(a, ab: Dictionary, free := false) -> bool:
	var st := state(a)
	var kind := String(ab.get("kind", "area"))
	var tgt: Actor = null
	var hexes: Array = []
	var at: Vector2i = a.hex
	match kind:
		"area":
			tgt = _target(a, ab)
			if tgt == null: return false
			at = tgt.hex
			hexes = _disc(at, int(ab.get("radius", 1)), 0)
		"line", "blink":
			tgt = _target(a, ab)
			if tgt == null: return false
			hexes = _line(a.hex, tgt.hex, int(ab.get("len", 8)))
			if kind == "blink":
				# it arrives beside the target and everything around the arrival point is hit
				at = _free_near(tgt.hex, 1, 2)
				hexes = _disc(at, int(ab.get("radius", 1)), 0)
		"nova":
			hexes = _disc(a.hex, int(ab.get("radius", 2)), int(ab.get("min", 1)))
		"summon":
			var n := mini(int(ab.get("n", 2)), _summon_cap(a, ab) - _summons(a))
			hexes = _summon_hexes(a, n)
			if hexes.is_empty(): return false
		"heal":
			hexes = []
		"ext":
			var aimed: Dictionary = _lead(ab).aim(a, ab)
			tgt = aimed.get("tgt")
			at = aimed.get("at", at)
			hexes = aimed.get("hexes", [])
	if hexes.is_empty() and kind != "heal": return false
	if not free: a.c["ap"] = maxi(0, int(a.c.get("ap", 0)) - int(ab.get("ap", 2)))
	st["cd"][String(ab.get("id", ""))] = int(st["turn"]) + int(ab.get("cd", 2))
	if not _pending.has(a.get_instance_id()): _pending[a.get_instance_id()] = []
	_pending[a.get_instance_id()].append({"ab": ab, "hexes": hexes, "round": cb.round_no, "turn": int(st["turn"]), "taken": 0, "at": at, "hold": free and cb.current != a})
	var tell := String(ab.get("tell", "{boss} prepares: %s." % String(ab.get("name", "something"))))
	G.say(_fmt(tell, a, tgt), "quest")
	a.float_text(String(ab.get("name", "...")) + "...", C_WARN)
	Audio.sfx(String(ab.get("tell_sfx", "robot_servo" if Rules.has_flag(a.c, "mechanical") else "creature_growl")), 0.05, -3.0)
	if tgt != null: a.face_hex(tgt.hex)
	_marks.queue_redraw()
	telegraphed.emit(a, ab, hexes)
	return true

func _declare_hazards(a) -> void:
	var bd := boss_def(a)
	var st := state(a)
	for hz in bd.get("hazards", []):
		var id := String(hz.get("id", ""))
		var phs: Array = hz.get("phases", [])
		if not phs.is_empty() and not phs.has(String(phase_of(a).get("id", ""))): continue
		if hz.has("if") and not G.eval(hz["if"]): continue
		if st["no"].has(id): continue
		if not st["hz"].has(id): st["hz"][id] = int(st["turn"]) + int(hz.get("first", 1))
		if int(st["hz"][id]) > int(st["turn"]): continue
		st["hz"][id] = int(st["turn"]) + int(hz.get("every", 3))
		var hexes: Array = []
		for spot in _hazard_spots(a, hz):
			for h in _disc(spot, int(hz.get("radius", 1)), 0):
				if not hexes.has(h): hexes.append(h)
		if hexes.is_empty(): continue
		var ab: Dictionary = hz.duplicate()
		ab["kind"] = "hazard"
		if not _pending.has(a.get_instance_id()): _pending[a.get_instance_id()] = []
		_pending[a.get_instance_id()].append({"ab": ab, "hexes": hexes, "round": cb.round_no, "turn": int(st["turn"]), "taken": 0, "at": a.hex})
		G.say(_fmt(String(hz.get("tell", "The room itself is about to turn on you.")), a), "quest")
		Audio.sfx(String(hz.get("tell_sfx", "alarm")), 0.05, -6.0)
		_marks.queue_redraw()
		telegraphed.emit(a, ab, hexes)

func _hazard_spots(a, hz: Dictionary) -> Array:
	## Fixed spots from the map (vents, drains) when it names them, otherwise free hexes around the boss and its enemies.
	var n := int(hz.get("n", 3))
	var fixed = _map_info(a).get("hazards", {}).get(String(hz.get("id", "")))
	var cand: Array = []
	if fixed is Array and not fixed.is_empty():
		for e in fixed: cand.append(Vector2i(int(e[0]), int(e[1])))
	else:
		var reach := int(hz.get("range", 7))
		for h in _disc(a.home, reach, 2):
			if not map.occ.has(h) or map.occ[h] != a: cand.append(h)
	# spots near somebody are more interesting than spots in an empty corner
	var foes: Array = cb.enemies_of(a)
	var scored: Array = []
	for h in cand:
		var d := 99
		for f in foes: d = mini(d, MapView.hex_dist(h, f.hex))
		scored.append([d + rng.randi_range(0, 4), h])
	scored.sort_custom(func(x, y): return x[0] < y[0])
	var out: Array = []
	for e in scored:
		if out.size() >= n: break
		out.append(e[1])
	return out

# ---------------------------------------------------------------- what was announced happens
func _resolve(a, p: Dictionary) -> void:
	var ab: Dictionary = p["ab"]
	var kind := String(ab.get("kind", "area"))
	var victims: Array = []
	if a.dead or not is_instance_valid(a): return
	var lead = _lead(ab)
	if lead != null:
		if lead.cut_short(a, p):
			G.say(_fmt(String(ab.get("fail", "{boss} is hurt too badly to finish what it began.")), a), "good")
			await lead.after(a, p, [])
			return
		await lead.before(a, p)
	var blow := _gesture(a, ab)
	if blow > 0.0: await get_tree().create_timer(blow).timeout
	if not is_instance_valid(a) or a.dead: return
	match kind:
		"summon":
			var made := 0
			for h in p["hexes"]:
				if _summons(a) >= _summon_cap(a, ab): break
				if _spawn(a, ab, h) != null: made += 1
			if made > 0:
				G.say(_fmt(String(ab.get("hit", "Help arrives for {boss}.")), a), "bad")
				Audio.sfx(String(ab.get("sfx", "alarm")), 0.05, -4.0)
		"heal":
			var need := float(ab.get("interrupt", 0)) / 100.0 * Rules.max_hp(a.c)
			if need > 0.0 and float(p.get("taken", 0)) >= need:
				G.say(_fmt(String(ab.get("fail", "{boss} is hurt too badly to finish what it began.")), a), "good")
				a.float_text("Interrupted", C_WARN)
			else:
				var amount := int(round(Rules.max_hp(a.c) * float(ab.get("heal", 8)) / 100.0))
				a.c["hp"] = mini(Rules.max_hp(a.c), int(a.c["hp"]) + amount)
				a.float_text("+%d" % amount, Color("7dffb0"))
				a.refresh_bar()
				G.say(_fmt(String(ab.get("hit", "{boss} mends.")), a), "bad")
		_:
			if kind == "blink" or ab.get("move", false):
				var dest: Vector2i = p["at"]
				if kind != "blink":
					for h in p["hexes"]:
						if not map.is_blocked(h) and not map.occ.has(h): dest = h
				if dest != a.hex and not map.is_blocked(dest) and not map.occ.has(dest):
					a.teleport(dest)
					a.home = dest
			G.say(_fmt(String(ab.get("hit", "%s lands." % String(ab.get("name", "It")))), a), "bad")
			Audio.sfx(String(ab.get("sfx", "explosion")), 0.05, -2.0)
			map._shake = maxf(map._shake, float(ab.get("shake", 6.0)))
			var fc := Color(String(ab.get("color", "#ff9a5a")))
			map.flash_light(MapView.hex_pos(p["at"]) + Vector2(0, -30), fc, 0.35)
			var w := Rules._wdefault({"name": String(ab.get("name", "Attack")), "dmg": ab.get("dmg", [8, 14]), "skill": "unarmed", "range": 9,
				"dtype": String(ab.get("dtype", "normal")), "pen": float(ab.get("pen", 0)), "sfx": "swing"})
			w["melee"] = false
			if ab.has("status"): w["on_hit"] = [[String(ab["status"]), float(ab.get("status_chance", 100))]]
			for o in map.actors.duplicate():
				if o.dead or o == a or not (p["hexes"] as Array).has(o.hex): continue
				if o.c.get("unconscious", false): continue
				if kind != "hazard" and not ab.get("ff", false) and not _foes(a, o): continue
				var res := Rules.roll_damage(a.c, o.c, "torso", {"weapon": w})
				victims.append(o)
				cb._apply_hit(a, o, res, "torso", w)
			if victims.is_empty():
				G.say(String(ab.get("miss", "It hits nothing but the floor.")), "dim")
	resolved.emit(a, ab, victims)
	_refresh_bar()
	if lead != null: await lead.after(a, p, victims)
	await get_tree().create_timer(0.3).timeout

func _gesture(a, ab: Dictionary) -> float:
	## The movement that goes with a special ("anim" of the ability: one of the figure's own, such as sp1 and sp2 of the big ones, or melee
	## and shoot, which everybody has). Returns after how many seconds the blow lands.
	var nm := String(ab.get("anim", ""))
	if nm == "" or a.c.get("unconscious", false): return 0.0
	if not a.has_anim(nm): nm = "melee"
	a.play(nm)
	return a.anim_time(nm) * 0.56

func _foes(a, o) -> bool:
	## Is `o` on the other side from boss `a`?
	if cb._is_party(o): return true
	return o.hostile_now != a.hostile_now

func _spawn(a, ab: Dictionary, near: Vector2i) -> Actor:
	var tpl := String(ab.get("tpl", ""))
	if not DB.actors.has(tpl): return null
	var h := near
	if map.is_blocked(h) or map.occ.has(h): h = map.free_hex_near(near)
	if map.is_blocked(h) or map.occ.has(h): return null
	var c: Dictionary = G.make_char(tpl)
	c["id"] = "bs_%s_%d" % [tpl, G.new_uid()]
	c["team"] = String(a.c.get("team", "hostile"))
	c["summoner"] = a.id
	if ab.has("xp"): c["xp"] = int(ab["xp"])
	var s: Actor = map._add_actor(c, h, {"id": c["id"], "dyn": true}, rng.randi_range(0, 7))
	s.hostile_now = a.hostile_now
	s.aware = true
	c["ap"] = 0
	if cb.active and not cb.order.has(s): cb.order.append(s)
	s.float_text("!", C_BAD)
	s.face_hex(map.player.hex)
	return s

# ---------------------------------------------------------------- geometry
func _disc(center: Vector2i, radius: int, min_d: int) -> Array:
	## Standable hexes with min_d <= distance <= radius from center.
	var out: Array = []
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius - 1, center.x + radius + 2):
			var h := Vector2i(x, y)
			var d := MapView.hex_dist(center, h)
			if d < min_d or d > radius or map.is_blocked(h): continue
			out.append(h)
	return out

func _line(from: Vector2i, to: Vector2i, length: int) -> Array:
	## Hexes on the straight line from `from` through `to`, `length` hexes long; walls stop it.
	var a := MapView.hex_center(from)
	var dir := MapView.hex_center(to) - a
	var out: Array = []
	if dir.length() < 0.01: return out
	dir = dir.normalized()
	var t := 0.4
	while out.size() < length and t < float(length) * 1.3 + 2.0:
		var h := MapView.hex_at(a + dir * t)
		t += 0.3
		if h == from or out.has(h): continue
		if not map.inside(h) or map.is_opaque(h): break
		if map.is_blocked(h): continue                # low obstacles: the line passes over them
		out.append(h)
	return out

func _free_near(center: Vector2i, lo: int, hi: int) -> Vector2i:
	var best := center
	var cand: Array = _disc(center, hi, lo)
	cand.shuffle()
	for h in cand:
		if not map.occ.has(h): return h
	return map.free_hex_near(best, 1)

func _summon_hexes(a, n: int) -> Array:
	var out: Array = []
	if n <= 0: return out
	var pts = _map_info(a).get("summon")
	var cand: Array = []
	if pts is Array and not pts.is_empty():
		for e in pts: cand.append(Vector2i(int(e[0]), int(e[1])))
		cand.shuffle()
	else:
		cand = _disc(a.hex, 4, 2)
		cand.shuffle()
	for h in cand:
		if out.size() >= n: break
		if map.is_blocked(h) or map.occ.has(h) or out.has(h): continue
		out.append(h)
	if out.size() < n:
		for h in _disc(a.hex, 5, 1):
			if out.size() >= n: break
			if not map.occ.has(h) and not out.has(h): out.append(h)
	return out

# ---------------------------------------------------------------- outside of combat: hail, aggro, presence, fixtures
func _process(dt: float) -> void:
	if map == null or map.player == null: return
	_bar_t += dt
	if _bar_t >= 0.15:
		_bar_t = 0.0
		_refresh_bar()
	if not _pending.is_empty(): _marks.queue_redraw()
	if map.paused or map.in_combat: return
	_watch_t += dt
	if _watch_t < 0.3: return
	_watch_t = 0.0
	watch()

func watch() -> void:
	## A boss that talks hails whoever comes near; a boss that guards a line opens fire when it is crossed.
	if map.in_combat or map.player == null or map.player.dead: return
	for a in bosses():
		var bd := boss_def(a)
		var st := state(a)
		if st.get("off", false) or a.hostile_now or not a.visible: continue
		if bd.has("dormant") and G.eval(bd["dormant"]): continue
		var d := MapView.hex_dist(a.hex, map.player.hex)
		var seen: bool = map.los(a.hex, map.player.hex)
		if bd.get("warn") is Dictionary:                     # once, before the line is reached behind which it opens fire
			var wn: Dictionary = bd["warn"]
			var wkey: String = "boss_warned_" + String(a.id)
			if d <= int(wn.get("dist", 30)) and seen and not G.flag(wkey) and G.eval(wn.get("if", "true")):
				G.set_flag(wkey)
				G.say(_fmt(String(wn["say"]), a), "warn")
				if map.player.moving: map.player.stop()
				a.face_hex(map.player.hex)
		if bd.get("aggro") is Dictionary:
			var ag: Dictionary = bd["aggro"]
			if d <= int(ag.get("dist", 4)) and seen and G.eval(ag.get("if", "true")) and not (map.player.sneaking and ag.get("sneak", false) and G.skill("stealth") >= int(ag.get("stealth", 60))):
				if ag.has("say"): G.say(_fmt(String(ag["say"]), a), "bad")
				provoke(a)
				return
		if bd.get("approach") is Dictionary:
			var ap: Dictionary = bd["approach"]
			var key: String = "boss_hailed_" + String(a.id)
			if d <= int(ap.get("dist", 6)) and seen and not G.flag(key) and G.eval(ap.get("if", "true")):
				var dlg := String(ap.get("dialogue", a.c.get("dialogue", "")))
				if dlg != "" and DB.dialogues.has(dlg):
					G.set_flag(key)
					map.player.stop()
					a.face_hex(map.player.hex)
					G.request.emit("dialogue", {"id": dlg, "actor": a})
					return

func provoke(a) -> void:
	## Turns the boss and its team on the party and opens the fight.
	var team := String(a.c.get("team", ""))
	if _own_team(team): G.set_hostile(team, true)
	map.refresh_hostility()
	a.hostile_now = true
	a.aware = true
	if not cb.active: cb.start(a)

func _presence() -> void:
	## "presence": a condition. The boss stands on the map only while it holds (the dead hour, an inspection round).
	if map == null or map.in_combat: return
	for ad in map.def.get("actors", []):
		var bd: Dictionary = DB.bosses.get(String(ad.get("tpl", "")), {})
		if not bd.has("presence"): continue
		var aid := String(ad.get("id", ""))
		if aid == "": continue
		var here: bool = G.eval(bd["presence"])
		var a = map.actor_by_id(aid)
		if a != null and a.dead: continue
		var saved = G.state["maps"].get(map.id, {}).get("away", {}).get(aid)
		if a != null and saved is Dictionary and not a.c.get("bs_live", false):
			_take_off(a)                                # a fresh copy from the map file: the one that was met returns instead
			a = null
		if here and a == null and not G.flag("gone_" + aid) and not G.flag("dead_" + aid):
			var c: Dictionary = G.make_char(String(ad["tpl"]))
			c["id"] = aid
			if saved is Dictionary: c = saved
			c["bs_live"] = true
			var na: Actor = map._add_actor(c, map.free_hex_near(Vector2i(int(ad["x"]), int(ad["y"]))), ad.duplicate(true), int(ad.get("face", 2)))
			_adopt(na)
			if bd.has("arrive"): G.say(String(bd["arrive"]), "quest")
		elif not here and a != null:
			if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
			var away: Dictionary = G.state["maps"][map.id].get("away", {})
			if a.c.get("bs_live", false) or not away.has(aid):
				a.c["bs_live"] = true                   # a fresh copy from the map file must not replace the one that was met
				away[aid] = a.c
			G.state["maps"][map.id]["away"] = away
			_take_off(a)
			if bd.has("leave"): G.say(String(bd["leave"]), "quest")

func _take_off(a) -> void:
	## Removes an actor from the map without marking it as gone for good.
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	a.queue_free()

func _fixtures() -> void:
	## Things the story needs beside a boss (a breaker, a mast, a signals desk). A hand-made lair places them
	## itself under the same prop id; on any other map they are put on open floor near the boss.
	for a in bosses(false):
		var bd := boss_def(a)
		var fx: Array = bd.get("fixtures", [])
		if fx.is_empty(): continue
		if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
		var where: Dictionary = G.state["maps"][map.id].get("boss_fix", {})
		var home := Vector2i(int(a.def.get("x", a.hex.x)), int(a.def.get("y", a.hex.y)))
		for f in fx:
			var pid := String(f.get("id", ""))
			if pid == "" or map.props.has(pid): continue
			var saved: Dictionary = G.state["maps"][map.id].get("props", {}).get(pid, {})
			if saved.get("removed", false): continue
			var t := Vector2i(-1, -1)
			if where.has(pid): t = Vector2i(int(where[pid][0]), int(where[pid][1]))
			else: t = _open_tile(home, int(f.get("near", 3)), int(f.get("far", 8)))
			if t.x < 0: continue
			where[pid] = [t.x, t.y]
			var pd: Dictionary = f.duplicate(true)
			pd.erase("near"); pd.erase("far")
			pd["x"] = t.x; pd["y"] = t.y
			for k in saved:
				if k != "door" and k != "container": pd[k] = saved[k]
			map._add_prop(pd)
			if map.props.has(pid):
				for pt in map.props[pid]["tiles"]:
					if map.blocked[map.ti(pt)] == 1: map.set_blocked(pt, true)
		G.state["maps"][map.id]["boss_fix"] = where

func _open_tile(home: Vector2i, lo: int, hi: int) -> Vector2i:
	## A free tile with nothing but free floor around it (so the new object can never cut a passage), reachable from the boss.
	var seen := {home: 0}
	var q: Array = [home]
	var best := Vector2i(-1, -1)
	var best_d := 999
	while q.size() > 0:
		var cur: Vector2i = q.pop_front()
		var d: int = seen[cur]
		if d >= hi: continue
		for n in MapView.neighbors(cur):
			if seen.has(n) or map.is_blocked(n): continue
			seen[n] = d + 1
			q.append(n)
			if d + 1 < lo or map.occ.has(n) or map.prop_tile.has(n): continue
			var open := true
			for y in range(n.y - 1, n.y + 2):
				for x in range(n.x - 1, n.x + 2):
					var t := Vector2i(x, y)
					if map.is_blocked(t) or map.prop_tile.has(t): open = false
			for e in map.def.get("exits", []):
				if Rect2i(int(e["x"]), int(e["y"]), int(e.get("w", 1)), int(e.get("h", 1))).has_point(n): open = false
			if open and d + 1 < best_d:
				best_d = d + 1
				best = n
		if best.x >= 0 and d > best_d: break
	return best

# ---------------------------------------------------------------- health bar
func _refresh_bar() -> void:
	if _bar == null or not is_instance_valid(_bar): return
	var who: Actor = null
	if cb != null and cb.active:
		for a in cb.order:
			if cb._gone(a) or a.dead or not a.hostile_now or not a.c.get("boss", false): continue
			if who == null or Rules.max_hp(a.c) > Rules.max_hp(who.c): who = a
	if who == null:
		_bar.visible = false
		return
	var bd := boss_def(who)
	var ticks: Array = []
	for ph in bd.get("phases", []):
		if float(ph.get("hp", 100)) < 100.0: ticks.append(float(ph["hp"]) / 100.0)
	var prep: Array = []
	for p in pending(who): prep.append(String(p["ab"].get("name", "?")))
	_bar.show_boss(String(who.c.get("name", "?")), String(bd.get("title", "")), String(phase_of(who).get("name", "")),
		clampf(float(who.c.get("hp", 0)) / float(maxi(1, Rules.max_hp(who.c))), 0.0, 1.0), ticks, prep)

func bar_visible() -> bool:
	return _bar != null and _bar.visible

func bar_text() -> String:
	return _bar.text() if _bar != null else ""

class _BossBar extends Control:
	## Name, phase and health of the boss at the top of the screen, with a notch at every phase threshold.
	const W := 560.0
	var _name: Label
	var _phase: Label
	var _prep: Label
	var _frac := 1.0
	var _shown := 1.0
	var _ticks: Array = []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		anchor_left = 0.5; anchor_right = 0.5
		offset_left = -W * 0.5; offset_right = W * 0.5; offset_top = 46; offset_bottom = 130
		_name = UI.label("", 24, UI.BRASS, "stencil")
		_name.position = Vector2(0, -2); _name.size = Vector2(W, 30)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_phase = UI.label("", 15, UI.GREEN, "cond")
		_phase.position = Vector2(0, 58); _phase.size = Vector2(W * 0.4, 20)
		_prep = UI.label("", 15, UI.AMBER, "condb")
		_prep.position = Vector2(W * 0.4, 58); _prep.size = Vector2(W * 0.6, 20)
		_prep.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for l in [_name, _phase, _prep]:
			l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			l.add_theme_constant_override("outline_size", 5)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.clip_text = true
			add_child(l)
	func show_boss(nm: String, title: String, phase: String, frac: float, ticks: Array, prep: Array) -> void:
		if _name == null: return
		if not visible: _shown = frac
		visible = true
		_name.text = nm.to_upper()
		_phase.text = (phase.to_upper() if phase != "" else title.to_upper())
		_prep.text = ("PREPARING: " + ", ".join(prep).to_upper()) if not prep.is_empty() else ""
		_frac = frac
		_ticks = ticks
		queue_redraw()
	func text() -> String:
		return "%s | %s | %s" % [_name.text, _phase.text, _prep.text] if _name != null else ""
	func _process(dt: float) -> void:
		if not visible: return
		if absf(_shown - _frac) > 0.001:
			_shown = move_toward(_shown, _frac, dt * 0.6)
			queue_redraw()
	func _draw() -> void:
		var r := Rect2(0, 36, W, 16)
		draw_rect(r.grow(3), Color(0.02, 0.05, 0.03, 0.88))
		draw_rect(r.grow(3), UI.GREEN_DIM, false, 1.5)
		draw_rect(Rect2(r.position, Vector2(W * maxf(_shown, _frac), r.size.y)), Color(0.95, 0.75, 0.3, 0.85))     # what was just lost
		draw_rect(Rect2(r.position, Vector2(W * _frac, r.size.y)), Color("c23a2a"))
		for t in _ticks:
			var x := W * float(t)
			draw_line(Vector2(x, r.position.y - 3), Vector2(x, r.end.y + 3), Color(0, 0, 0, 0.95), 3.0)
			draw_line(Vector2(x, r.position.y - 3), Vector2(x, r.end.y + 3), UI.BRASS, 1.0)

# ---------------------------------------------------------------- ground markers
class _Marks extends Node2D:
	## Hexes that are about to be hit pulse red, arrival points of helpers violet, a mending boss green.
	var ext
	func _poly(hx: Vector2i, shrink := 0.9) -> PackedVector2Array:
		var c := MapView.hex_center(hx)
		var pts := PackedVector2Array()
		for o in [Vector2(0, -0.6667), Vector2(0.5, -0.3333), Vector2(0.5, 0.3333), Vector2(0, 0.6667), Vector2(-0.5, 0.3333), Vector2(-0.5, -0.3333)]:
			pts.append(MapView.w2s(c.x + o.x * shrink, c.y + o.y * shrink))
		return pts
	func _draw() -> void:
		if ext == null or ext._pending.is_empty(): return
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0)
		for k in ext._pending:
			for p in ext._pending[k]:
				var kind := String(p["ab"].get("kind", "area"))
				var col := Color(1.0, 0.22, 0.12)
				if kind == "summon": col = Color(0.75, 0.4, 1.0)
				elif kind == "hazard": col = Color(1.0, 0.62, 0.1)
				for h in p["hexes"]:
					var poly := _poly(h)
					draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.16 + 0.16 * pulse))
					poly.append(poly[0])
					draw_polyline(poly, Color(col.r, col.g, col.b, 0.6 + 0.35 * pulse), 2.2, true)
				if kind == "heal" and ext.map != null:
					for a in ext.map.actors:
						if a.get_instance_id() == k and not a.dead:
							var poly := _poly(a.hex, 1.25)
							poly.append(poly[0])
							draw_polyline(poly, Color(0.45, 1.0, 0.6, 0.6 + 0.35 * pulse), 3.0, true)
