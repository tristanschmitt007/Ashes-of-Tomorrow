extends Node
## Map extension "hunter": the Harrow, one huge mutant that hunts everything that moves. G.mapview.ext["hunter"].
##
## An actor is a Harrow when its template says "apex": true (data/actors/hunter.json: harrow_young, harrow).
##  * It belongs to no side. In a fight everybody is its enemy and it is everybody's (Combat.enemies_of, key "apex"):
##    raiders who were shooting at the party turn on it, and it eats whichever of them is nearest.
##  * Outside a fight it roams, smells prey (deer, wolves, dogs, raiders, people on the road), stalks it, charges, tears
##    it down and feeds. Its victims run if they are weak and hit back if they are armed. Bosses, companions, traders
##    and everybody with something to say (dialogue, a name of their own in a quest) are left alone: see prey_ok().
##  * The player is prey too. It roars when it has noticed them, which is the warning, then comes: the fight starts
##    when it is within three steps. While it feeds it notices only what comes close. Break its line of sight for some
##    seconds and it loses the trail.
##  * In the fight its brain "harrow" (Combat.ai_hooks) roars once (the faint-hearted run) and pounces over a distance.
##  * Places: outdoor maps by biome (HAUNT), twice as often by night, from player level MIN_LEVEL on, never where
##    people live or a boss waits. A map can say "hunter": false or "hunter": 0..1 (the chance). World map encounters are
##    in data/encounters/hunter.json.
## Public: hunters(), mode(actor), spawn(at, tpl), populate(force), prey_ok(hunter, actor).

const TICK := 0.25
const REROLL_MIN := 360
const MIN_LEVEL := 3
const GROWN_LEVEL := 8                 # from here on it may be a full-grown one
const HAUNT := {"forest": 0.07, "wasteland": 0.07, "deadzone": 0.09, "heath": 0.07, "plains": 0.05, "mountains": 0.06, "snowfield": 0.06,
	"swamp": 0.06, "overgrown": 0.07, "orchard": 0.05, "ruins": 0.05, "glassfield": 0.06, "coast": 0.04}      # chance by day, per visit
const HAUNT_ELSE := 0.04
const ROAM := 1.9
const STALK := 2.8
const CHARGE := 7.4
const SPRINT := 10.2                    # for the last steps: faster than a deer (7.2), but not for long
const SPRINT_SECS := 6.0
const SMELL := 20                      # steps at which it finds prey
const STRIKE_EVERY := 1.1

var map
var rng := RandomNumberGenerator.new()
var _t := 0.0
var _now := 0.0
var _n := 0
var _st: Dictionary = {}               # actor -> {mode, until, prey, next, strike, lost, roared}
var oblivious := false                 # takes no notice of the party (tests of its own business)
static var ambient := true             # false in automated runs (scripts/main.gd)

func attach(m) -> void:
	map = m
	map.combat.ai_hooks["harrow"] = Callable(self, "_brain")
	map.combat.ended.connect(_on_combat_ended)
	rng.seed = hash("hunter:%s:%d" % [String(map.id), int(int(G.state.get("time", 0)) / REROLL_MIN)])
	populate()
	_collect()

static func is_apex(a) -> bool:
	return bool(a.c.get("apex", false))

func hunters() -> Array:
	return map.actors.filter(func(a): return is_apex(a) and _alive(a))

func mode(a) -> String:
	return String(_state(a)["mode"])

func _alive(a) -> bool:
	return a != null and is_instance_valid(a) and not a.is_queued_for_deletion() and not a.dead and int(a.c.get("hp", 1)) > 0

func _state(a) -> Dictionary:
	if not _st.has(a): _st[a] = {"mode": "roam", "until": 0.0, "prey": null, "next": 0.0, "strike": 0.0, "lost": 0.0, "cool": 0.0}
	return _st[a]

func _collect() -> void:
	for a in map.actors:
		if is_apex(a) and not a.dead:
			a.set_meta("wl_hold", true)      # MapView._explore_ai leaves it to this extension
			_state(a)

# ================================================================ where it turns up
func populate(force := false) -> void:
	if map == null or map.player == null or (not ambient and not force): return
	var def: Dictionary = map.def
	if not def.get("outdoor", true) or int(map.w) * int(map.h) < 1600: return
	var conf = def.get("hunter", null)
	if conf is bool and not conf: return
	var lvl := int(G.player.get("level", 1))
	if lvl < MIN_LEVEL and not force and not (conf is float or conf is int): return
	if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
	var ms: Dictionary = G.state["maps"][map.id]
	var now_min := int(G.state.get("time", 0))
	if not force:
		if ms.has("hu_t") and now_min - int(ms["hu_t"]) < REROLL_MIN: return
		for a in (map.actors as Array).duplicate():
			if is_apex(a) and a.c.get("amb", false) and not a.dead: _remove(a)      # hours later it has moved on
	ms["hu_t"] = now_min
	var folk: Array = []
	for a in map.actors:
		if a == map.player or a.dead or a.c.get("companion", false): continue
		if a.c.get("boss", false) or is_apex(a): return
		if not a.hostile_now and String(a.c.get("wild", "")) == "": folk.append(a.hex)
	if folk.size() >= 4 and not force: return                # people live here: walls, fires, rifles
	var biome := String(def.get("biome", DB.regions.get(String(def.get("region", "")), {}).get("biome", "")))
	var p := float(HAUNT.get(biome, HAUNT_ELSE)) * (2.0 if G.night() else 1.0)
	if conf is float or conf is int: p = float(conf)
	if not force and rng.randf() >= p: return
	var at := _spot(26)
	if at.x < 0: return
	spawn(at, "harrow" if lvl >= GROWN_LEVEL and rng.randf() < 0.6 else "harrow_young")

func _spot(from_player: int) -> Vector2i:
	for i in 60:
		var t := Vector2i(rng.randi_range(4, int(map.w) - 5), rng.randi_range(4, int(map.h) - 5))
		if map.is_blocked(t) or map.occ.has(t) or map.hex_dist(t, map.player.hex) < from_player: continue
		var open := 0
		for nb in MapView.neighbors(t):
			if not map.is_blocked(nb): open += 1
		if open < 6 or not _roomy(t): continue
		if (map.find_path(map.player.hex, t, null, 1) as Array).is_empty(): continue
		return t
	return Vector2i(-1, -1)

func _roomy(t: Vector2i) -> bool:
	## Five metres of animal: at least two steps of open ground in every direction.
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := t + Vector2i(dx, dy)
			if map.hex_dist(t, q) <= 2 and map.is_blocked(q): return false
	return true

func spawn(at: Vector2i, tpl := "harrow_young") -> Actor:
	if not DB.actors.has(tpl): return null
	var c: Dictionary = G.make_char(tpl)
	_n += 1
	c["id"] = "hu_%s_%d_%d" % [tpl, int(G.state.get("time", 0)), _n + rng.randi_range(0, 99999) * 100]
	c["amb"] = true
	var hx: Vector2i = map.free_hex_near(at)
	var a: Actor = map._add_actor(c, hx, {"id": c["id"], "dyn": true}, rng.randi() % 8)
	a.home = hx
	map.refresh_hostility()
	_collect()
	return a

func _remove(a) -> void:
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	_st.erase(a)
	a.stop()
	a.queue_free()

# ================================================================ what it eats
func prey_ok(h, a) -> bool:
	## Anything alive that the story can spare.
	if a == h or not _alive(a) or a == map.player or is_apex(a): return false
	var c: Dictionary = a.c
	if c.get("companion", false) or String(c.get("team", "")) == "player": return false
	if c.get("boss", false) or c.get("inside", false) or c.get("unconscious", false) or c.get("essential", false): return false
	if Rules.has_flag(c, "mechanical"): return false                      # nothing to eat on a robot
	if String(c.get("wild", "")) != "": return true
	if String(c.get("dialogue", "")) != "" or String(a.def.get("dialogue", "")) != "" or c.has("barter") or a.def.has("barter"): return false
	if a.def.get("quest", "") != "" or a.def.get("on_death", "") or a.def.get("name", "") != "": return false
	if DB.actors.get(String(c.get("tpl", "")), {}).has("on_death"): return false
	return a.hostile_now or String(c.get("team", "neutral")) == "neutral"

func _find_prey(h) -> Variant:
	var best = null
	var bd := SMELL + 1
	for a in map.actors:
		if not prey_ok(h, a): continue
		var d: int = map.hex_dist(h.hex, a.hex)
		if d < bd and (d <= 8 or map.los(h.hex, a.hex)):
			if (map.find_path(h.hex, a.hex, h, 1) as Array).is_empty() and d > 1: continue
			best = a; bd = d
	return best

func _notices(h, k := 1.0) -> Variant:
	## The nearest member of the party it is aware of, or null.
	if oblivious: return null
	var best = null
	var bd := 999
	for p in map.actors:
		if p.dead or String(p.c.get("team", "")) != "player": continue
		var d: int = map.hex_dist(h.hex, p.hex)
		if d >= bd: continue
		var sight: float = (18.0 if G.night() else 15.0) * k * map.weather_sight()
		if map.player.sneaking: sight *= clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.2, 1.0)
		var heard := false
		var px = map.ext.get("pathing")
		if px != null and p == map.player and p.moving: heard = float(d) <= float(px.noise_radius(p.hex)) * k
		if heard or (float(d) <= sight and map.los(h.hex, p.hex)): best = p; bd = d
	return best

# ================================================================ tick
func _process(dt: float) -> void:
	_now += dt
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.paused or map.combat == null or map.combat.active: return
	tick()

func tick() -> void:
	for h in hunters():
		if map.combat.active: return
		if h.has_meta("standoff"): continue
		_tick_one(h, _state(h))

func _tick_one(h, st: Dictionary) -> void:
	var m := String(st["mode"])
	if m != "charge" and _now >= float(st["cool"]):
		var p = _notices(h, 0.4 if m == "feed" else 1.0)
		if p != null:
			_roar(h, p)
			return
	match m:
		"roam":
			var prey = _find_prey(h)
			if prey != null:
				st["mode"] = "hunt"; st["prey"] = prey; st.erase("sprint"); st["until"] = _now + 30.0; st["next"] = 0.0
				return
			if h.moving or _now < float(st["next"]): return
			st["next"] = _now + randf_range(2.0, 6.0)
			var t: Vector2i = h.home + Vector2i(randi_range(-14, 14), randi_range(-14, 14))
			if not map.inside(t) or map.is_blocked(t) or map.occ.has(t): return
			var path: Array = map.find_path(h.hex, t, h)
			if path.is_empty() or path.size() > 32: return
			h.speed = ROAM
			h.walk(path)
			h.home = t
		"hunt": _hunt(h, st)
		"feed":
			if _now >= float(st["until"]):
				st["mode"] = "roam"; st["next"] = 0.0
			elif not h.moving and _now >= float(st["next"]):
				st["next"] = _now + randf_range(1.6, 3.2)
				h.play("melee")                              # tears at the carcass
				if map.hex_dist(h.hex, map.player.hex) <= 20: Audio.sfx("creature_growl", 0.2, -14.0)
		"charge": _charge(h, st)

func _roar(h, p) -> void:
	var st := _state(h)
	st["mode"] = "charge"
	st["prey"] = p
	st["next"] = _now + 1.3                                  # the time the roar takes: the moment to run or to aim
	st["lost"] = 0.0
	h.stop()
	h.aware = true
	h.face_hex(p.hex)
	h.play("melee")
	h.float_text("!", Color("ff5a48"))
	Audio.sfx("harrow_roar", 0.04, 0.0)
	G.shake(7.0)
	G.say("A roar you feel in your teeth. The Harrow has found you." , "bad")

func _charge(h, st: Dictionary) -> void:
	var p = st["prey"]
	if not _alive(p):
		st["mode"] = "roam"; st["prey"] = null
		return
	var d: int = map.hex_dist(h.hex, p.hex)
	if d <= 3 and map.los(h.hex, p.hex):
		st["mode"] = "roam"; st["cool"] = _now + 4.0
		h.aware = true
		map.combat.start(h)
		return
	if _now < float(st["next"]): return
	st["next"] = _now + 0.5
	st["lost"] = 0.0 if map.los(h.hex, p.hex) and d <= 26 else float(st["lost"]) + 0.5
	if float(st["lost"]) >= 7.0:
		st["mode"] = "roam"; st["prey"] = null; st["cool"] = _now + 15.0; h.home = h.hex
		G.say("Behind you the heavy steps slow down and stop. It has lost you.", "info")
		return
	var path: Array = map.find_path(h.hex, p.hex, h, 1)
	if path.is_empty():
		st["lost"] = float(st["lost"]) + 1.0
		return
	h.speed = CHARGE
	h.walk(path)

func _hunt(h, st: Dictionary) -> void:
	var prey = st["prey"]
	if not _alive(prey) or not (map.actors as Array).has(prey) or _now >= float(st["until"]):
		st["mode"] = "roam"; st["prey"] = null; st["next"] = _now + 1.0
		return
	var d: int = map.hex_dist(h.hex, prey.hex)
	if d <= 1 or (d == 2 and prey.moving and map.los(h.hex, prey.hex)):      # long arms: it hooks what runs in front of it
		if _now >= float(st["strike"]):
			st["strike"] = _now + STRIKE_EVERY
			_maul(h, prey, st)
		return
	if _now < float(st["next"]): return
	st["next"] = _now + (0.25 if st.has("sprint") else 0.5)
	var path: Array = map.find_path(h.hex, prey.hex, h, 1)
	if path.is_empty():
		st["mode"] = "roam"; st["prey"] = null
		return
	if (d <= 6 or prey.moving) and not st.has("sprint"): st["sprint"] = _now + SPRINT_SECS
	if st.has("sprint") and _now >= float(st["sprint"]) and d > 4:            # out of breath: this one got away
		st["mode"] = "roam"; st["prey"] = null; st["next"] = _now + 4.0; h.home = h.hex
		h.stop()
		return
	h.speed = SPRINT if st.has("sprint") else STALK
	h.walk(path)
	if d <= 7 and String(prey.c.get("wild", "")) != "deer" and not prey.moving and not _fights(prey): map._run_from(prey, h.hex)

func _fights(a) -> bool:
	## Does this victim hit back, or does it run?
	return String(a.c.get("ai", "")) != "civilian" and String(a.c.get("wild", "")) != "deer"

func _maul(h, prey, st: Dictionary) -> void:
	## One blow outside a fight. Big prey takes several, and what has teeth or a gun uses it.
	h.stop()
	h.face_hex(prey.hex)
	h.play("melee")
	var w: Dictionary = Rules.weapon(h.c)
	var dm: Array = h.c.get("natural", {}).get("dmg", [16, 28])
	var dmg := randi_range(int(dm[0]), int(dm[1]))
	prey.c["hp"] = int(prey.c.get("hp", 1)) - dmg
	var near: bool = map.hex_dist(map.player.hex, prey.hex) <= 20
	if near: Audio.sfx("hit_flesh", 0.1, -5.0)
	prey.float_text("%d" % dmg, Color(1.0, 0.35, 0.25))
	map.combat.hit.emit(h, prey, {"dmg": dmg, "crit": false, "w": w, "part": "torso"})      # blood on the ground (ext/blood.gd)
	if int(prey.c["hp"]) <= 0:
		_bring_down(h, prey, st)
		return
	prey.play("hit")
	prey.refresh_bar()
	if _fights(prey):
		prey.face_hex(h.hex)
		var back := randi_range(1, 3 + int(prey.c.get("level", 1)))
		h.c["hp"] = maxi(int(Rules.max_hp(h.c) * 0.35), int(h.c["hp"]) - back)      # wounded by its meal, never killed by it
		h.refresh_bar()
	elif not prey.moving: map._run_from(prey, h.hex)

func _bring_down(h, prey, st: Dictionary) -> void:
	prey.c["hp"] = 0
	prey.c["defeated"] = true                                # no experience for somebody else's kill
	prey.stop()
	prey.die()
	if map.occ.get(prey.hex) == prey: map.occ.erase(prey.hex)
	G.set_flag("dead_" + prey.id)
	h.c["hp"] = mini(Rules.max_hp(h.c), int(h.c["hp"]) + int(Rules.max_hp(h.c) * 0.1))
	h.refresh_bar()
	st["mode"] = "feed"; st["prey"] = null; st["until"] = _now + randf_range(18.0, 32.0); st["next"] = _now + 1.5
	h.home = prey.hex
	var ds: String = prey.c.get("sfx", {}).get("die", "")
	var d: int = map.hex_dist(map.player.hex, prey.hex)
	if d <= 24 and ds != "": Audio.sfx(ds, 0.08, -6.0)
	if d <= 24 and map.los(map.player.hex, prey.hex): G.say("The Harrow tears the %s apart." % String(prey.c.get("name", "animal")).to_lower(), "bad")
	elif d <= 40: G.say("Somewhere not far off something screams, and stops.", "info")

# ================================================================ in a fight
func _on_combat_ended() -> void:
	for h in hunters():
		var st := _state(h)
		st["mode"] = "roam"; st["prey"] = null; st["cool"] = _now + 3.0; st["next"] = _now + 1.0
		h.home = h.hex

func _brain(cb, a, tok) -> bool:
	## Combat.ai_hooks["harrow"]: a roar in its first turn, and a pounce when its prey is some steps away. The claws
	## and everything else are the ordinary turn.
	if not a.has_meta("hu_roar"):
		a.set_meta("hu_roar", true)
		Audio.sfx("harrow_roar", 0.06, -2.0)
		G.shake(6.0)
		for o in cb.enemies_of(a):
			if String(o.c.get("team", "")) == "player" or map.hex_dist(a.hex, o.hex) > 12: continue
			if o.c.get("boss", false) or Rules.has_flag(o.c, "mechanical") or Rules.has_flag(o.c, "fearless"): continue
			if randf() * 100.0 > float(o.c.get("morale", 50)) + 15.0:
				o.c["ai_state"] = "flee"
				o.float_text("Flees", Color("ffd24a"))
	var tgt = null
	var bd := 99
	for f in cb.enemies_of(a):
		var d: int = map.hex_dist(a.hex, f.hex)
		if d < bd: bd = d; tgt = f
	if tgt == null or bd < 3 or bd > 7 or not map.los(a.hex, tgt.hex): return false
	var cost := 4
	if int(a.c.get("ap", 0)) < cost + cb.attack_cost(a, false): return false
	var path: Array = map.find_path(a.hex, tgt.hex, a, 1)
	if path.is_empty() or path.size() > bd + 1: return false      # no clear run: it walks round like anybody else
	a.c["ap"] = int(a.c["ap"]) - cost
	G.say("The Harrow pounces.", "bad" if String(tgt.c.get("team", "")) == "player" else "dim")
	await cb._walk(a, path, 12.0)
	if cb._stale(a, tok): return true
	cb.busy = true
	G.shake(4.0)
	return false
