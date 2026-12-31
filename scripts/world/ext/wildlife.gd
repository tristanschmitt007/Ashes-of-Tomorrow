extends Node
## Map extension "wildlife" (A40): wolves and deer. Reach it with G.mapview.ext["wildlife"].
##
## Which animal an actor is says its template: "wild": "wolf" or "wild": "deer" (data/actors/wildlife.json).
##  * Deer (stag, doe; "prey": true) are never enemies. They graze, amble about as a herd, lift their heads when
##    somebody comes near and bolt when it comes too near: a running player is noticed from further away than a
##    walking one, a sneaking one can get within a few steps. A shot scatters every deer that hears it. A deer that
##    reaches the edge of the map while running is gone. Clicking a deer in range opens a fight against it alone
##    (MapView._click, Combat.ambush): the first shot counts as a surprise if it had not noticed the player, then it
##    runs, and a deer far enough away does not hold the fight (Combat._hostile_left). A stag with somebody at arm's
##    length may use his antlers first (Combat.ai_hooks["stag"]).
##  * Wolves ("beasts", hostile) live in packs. MapView._explore_ai leaves them to this extension (meta "wl_hold"):
##    a pack that has noticed the player does not rush in. It spreads out round the player and circles, the ring
##    closing; at night it closes fast and the pack attacks, by day it keeps its distance for a while and only comes
##    in when the pack is big enough or the player is hurt, otherwise it trots off. Coming within two steps of a
##    wolf, or shooting first, starts the fight at once. In the fight a wolf takes the free side of its target
##    (Combat.ai_hooks["wolf"]). A pack that has not noticed the player hunts deer: it creeps up, sprints, pulls one
##    down and feeds on it.
##  * Places: on outdoor maps the biome decides (DEER, WOLF below; forests most, none in the wastes and dead cities),
##    wolves mostly at night. A map can say "wildlife": false, or "wildlife": {"deer": 0..1, "wolf": 0..1}.
##    No wolves where people live or where other enemies camp. The animals of a visit are saved with the map; after
##    REROLL_MIN minutes of game time away the living ones have moved on and the dice are rolled again.
##    World map encounters with wolves and deer are in data/encounters/core.json.
## Public: deer(), wolves(), packs(), mode(actor), spawn_herd(at, does, stag), spawn_pack(at, n), populate(force).

const TICK := 0.25
const REROLL_MIN := 240
const DEER := {"forest": 0.8, "orchard": 0.55, "plains": 0.5, "mountains": 0.45, "snowfield": 0.25, "swamp": 0.3, "overgrown": 0.3, "coast": 0.2, "heath": 0.2}
const WOLF := {"forest": [0.3, 0.65], "mountains": [0.25, 0.5], "snowfield": [0.3, 0.55], "plains": [0.08, 0.3], "swamp": [0.08, 0.25], "heath": [0.08, 0.25],
	"orchard": [0.05, 0.2], "overgrown": [0.05, 0.2]}                      # chance by day, by night
const GREEN := ["grass", "meadow", "moss", "forest", "leaf", "heather", "orchard", "farmland", "dirt", "snow"]
const ALARM := {"run": 11.0, "walk": 7.0, "sneak": 3.0}                 # hexes at which a deer bolts from the player
const DEER_RUN := 7.2
const WOLF_LOPE := 5.4
const WOLF_SPRINT := 8.8
const WOLF_CREEP := 2.3
const SPRINT_FROM := 4                 # a hunting pack creeps this close before it runs
const SPRINT_SECS := 8.0

var map
var _t := 0.0
var _now := 0.0
var _n := 0
var _st: Dictionary = {}               # actor -> state
var _packs: Array = []                 # {id, members, mode, ...}
var _deer: Array = []
var rng := RandomNumberGenerator.new()
var oblivious := false                 # wolves take no notice of the player (tests of the pack's own business)
static var ambient := true             # false in automated runs (scripts/main.gd): no chance animals on the maps other tests walk over

# ================================================================ set-up
func attach(m) -> void:
	map = m
	var cb: Combat = map.combat
	cb.ai_hooks["wolf"] = Callable(self, "_wolf_brain")
	cb.ai_hooks["stag"] = Callable(self, "_stag_brain")
	cb.started.connect(_on_combat_started)
	cb.ended.connect(_on_combat_ended)
	rng.seed = hash("%s:%d" % [String(map.id), int(int(G.state.get("time", 0)) / 240)])
	populate()
	_collect()

func deer() -> Array:
	return _deer.filter(func(a): return _alive(a))

func wolves() -> Array:
	var out: Array = []
	for pk in _packs:
		for w in pk["members"]:
			if _alive(w): out.append(w)
	return out

func packs() -> Array:
	return _packs

func mode(a) -> String:
	## "graze", "alert" or "flee" for a deer; "roam", "stalk", "hunt", "feed" or "leave" for a wolf (its pack's mode).
	if _is_wolf(a):
		for pk in _packs:
			if (pk["members"] as Array).has(a): return String(pk["mode"])
		return ""
	return String(_state(a)["mode"])

func _alive(a) -> bool:
	return a != null and is_instance_valid(a) and not a.dead and int(a.c.get("hp", 1)) > 0

func _is_wolf(a) -> bool:
	return String(a.c.get("wild", "")) == "wolf"

func _is_deer(a) -> bool:
	return String(a.c.get("wild", "")) == "deer"

func _state(a) -> Dictionary:
	if not _st.has(a): _st[a] = {"mode": "graze", "until": 0.0, "plan": 0.0, "spook_at": -1.0, "spook_from": Vector2i.ZERO}
	return _st[a]

func _collect() -> void:
	## Sorts the animals on the map into the herd list and into packs (c["pack"]; animals without one share pack 0).
	_deer.clear()
	_packs.clear()
	var by: Dictionary = {}
	for a in map.actors:
		if a.dead: continue
		if _is_deer(a): _deer.append(a)
		elif _is_wolf(a):
			var k := int(a.c.get("pack", 0))
			if not by.has(k): by[k] = []
			by[k].append(a)
			a.set_meta("wl_hold", true)
	for k in by:
		var lead = by[k][0]
		_packs.append({"id": k, "members": by[k], "mode": "roam", "t0": 0.0, "r": 9.0, "ang": 0.0, "dir": 1.0 if (k % 2 == 0) else -1.0,
			"cool": 0.0, "next": 0.0, "prey": null, "home": lead.hex, "told": false, "growl": 0.0})

# ================================================================ who lives here
func populate(force := false) -> void:
	## Rolls the animals of this visit. Does nothing indoors, on small maps and where the map or the biome says no.
	if map == null or map.player == null: return
	if not ambient and not force: return
	var def: Dictionary = map.def
	if not def.get("outdoor", true) or int(map.w) * int(map.h) < 1600: return
	var conf = def.get("wildlife", null)
	if conf is bool and not conf: return
	var biome := String(def.get("biome", DB.regions.get(String(def.get("region", "")), {}).get("biome", "")))
	var p_deer := float(DEER.get(biome, 0.0))
	var pw: Array = WOLF.get(biome, [0.0, 0.0])
	var p_wolf := float(pw[1] if G.night() else pw[0])
	if conf is Dictionary:
		p_deer = float(conf.get("deer", p_deer))
		p_wolf = float(conf.get("wolf", p_wolf))
	if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
	var ms: Dictionary = G.state["maps"][map.id]
	var now_min := int(G.state.get("time", 0))
	var have := 0
	var placed := false                                # animals the map itself brought (an encounter)
	for a in map.actors:
		if a.dead or not (_is_deer(a) or _is_wolf(a)): continue
		if a.c.get("amb", false): have += 1
		else: placed = true
	if ms.has("wl_t") and not force:
		if now_min - int(ms["wl_t"]) < REROLL_MIN: return          # the same visit, or back soon: whoever was here still is
		for a in (map.actors as Array).duplicate():                  # hours later: the living have moved on
			if a.c.get("amb", false) and not a.dead: _remove(a)
		have = 0
	elif have > 0 and not force: return
	ms["wl_t"] = now_min
	if placed and not force: return
	# people and enemies on this map
	var folk: Array = []
	var foes := 0
	for a in map.actors:
		if a == map.player or a.dead or a.c.get("companion", false) or _is_deer(a) or _is_wolf(a): continue
		if a.hostile_now: foes += 1 if map.hex_dist(a.hex, map.player.hex) <= 34 else 0      # a camp far away does not keep the wolves off
		else: folk.append(a.hex)
	var settled := folk.size() >= 4
	for i in (4 if int(map.w) * int(map.h) > 20000 else 1):      # wide country has room for several herds
		if rng.randf() < p_deer * (0.5 if settled and i == 0 else 1.0):
			var at := _spot(16, folk, 12)
			if at.x >= 0: spawn_herd(at, rng.randi_range(1, 3), rng.randf() < 0.45)
	if not settled and foes == 0 and rng.randf() < p_wolf:
		var at := _spot(22, folk, 16)
		if at.x >= 0:
			var lvl := int(G.player.get("level", 1))
			var n := clampi(2 + lvl / 3, 2, 5) if G.night() else (2 if lvl < 4 else 3)
			spawn_pack(at, n)

func _spot(from_player: int, folk: Array, from_folk: int) -> Vector2i:
	## A free piece of natural ground far enough from the player and from people, or (-1, -1).
	for i in 80:
		var t := Vector2i(rng.randi_range(3, int(map.w) - 4), rng.randi_range(3, int(map.h) - 4))
		if map.is_blocked(t) or map.occ.has(t): continue
		if map.hex_dist(t, map.player.hex) < from_player: continue
		var ft := String(map.floor_type[map.ti(t)])
		var green := false
		for g in GREEN:
			if ft.contains(g): green = true; break
		if not green: continue
		var near := false
		for f in folk:
			if map.hex_dist(t, f) < from_folk: near = true; break
		if near: continue
		var open := 0                                   # not a pocket between walls
		for nb in MapView.neighbors(t):
			if not map.is_blocked(nb): open += 1
		if open < 5: continue
		if (map.find_path(map.player.hex, t, null, 1) as Array).is_empty(): continue      # somewhere one can walk to
		return t
	return Vector2i(-1, -1)

func _spawn(tpl: String, at: Vector2i, pack: int) -> Actor:
	if not DB.actors.has(tpl): return null
	var c: Dictionary = G.make_char(tpl)
	_n += 1
	c["id"] = "wl_%s_%d_%d" % [tpl, int(G.state.get("time", 0)), _n + rng.randi_range(0, 99999) * 100]
	c["amb"] = true
	c["pack"] = pack
	var hx: Vector2i = map.free_hex_near(at)
	var a: Actor = map._add_actor(c, hx, {"id": c["id"], "dyn": true}, rng.randi() % 8)
	a.home = hx
	return a

func spawn_herd(at: Vector2i, does := 2, stag := false) -> Array:
	var out: Array = []
	var k := rng.randi_range(1, 9999)
	if stag: out.append(_spawn("stag", at, k))
	for i in does:
		out.append(_spawn("doe", at + Vector2i(rng.randi_range(-3, 3), rng.randi_range(-3, 3)), k))
	out = out.filter(func(a): return a != null)
	_collect()
	return out

func spawn_pack(at: Vector2i, n := 3) -> Array:
	var out: Array = []
	var k := rng.randi_range(1, 9999)
	for i in n:
		out.append(_spawn("wolf", at + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2)), k))
	out = out.filter(func(a): return a != null)
	_collect()
	return out

func _remove(a, fade := false) -> void:
	## Takes an animal off the map (it ran away). One the map itself placed is remembered as gone.
	if a == null or not is_instance_valid(a): return
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	_deer.erase(a)
	_st.erase(a)
	for pk in _packs: (pk["members"] as Array).erase(a)
	if not a.def.get("dyn", false):
		var ms: Dictionary = G.state["maps"].get(map.id, {})
		if not (ms.get("actors") is Dictionary): ms["actors"] = {}
		ms["actors"][a.id] = {"removed": true}
		G.state["maps"][map.id] = ms
	a.stop()
	if fade and is_inside_tree():
		var tw := create_tween()
		tw.tween_property(a, "modulate:a", 0.0, 0.35)
		tw.tween_callback(a.queue_free)
	else:
		a.queue_free()

# ================================================================ tick
func _process(dt: float) -> void:
	_now += dt
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.paused or map.combat == null: return
	tick()

func tick() -> void:
	var fighting: bool = map.combat.active
	for a in _deer.duplicate():
		if _alive(a): _deer_tick(a, fighting)
	if fighting: return
	for pk in _packs:
		_pack_tick(pk)

# ================================================================ deer
func _threat(a) -> Variant:
	## The hex of the nearest thing this deer runs from right now, or null.
	var p = map.player
	var best = null
	var bd := 999
	var d: int = map.hex_dist(a.hex, p.hex)
	var px = map.ext.get("pathing")
	var gait := "run"
	if px != null: gait = String(px.gait())
	elif p.sneaking: gait = "sneak"
	var lim := float(ALARM.get(gait, 11.0))
	if not p.moving: lim = minf(lim, 5.0 if gait != "sneak" else 2.0)          # standing still frightens nobody at a distance
	if not map.los(a.hex, p.hex): lim *= 0.6
	if float(d) <= lim:
		best = p.hex; bd = d
	for o in map.actors:
		if o == a or o.dead or o == p: continue
		var od: int = map.hex_dist(a.hex, o.hex)
		if od >= bd: continue
		if o.c.get("companion", false):
			if od <= 5: best = o.hex; bd = od
		elif o.hostile_now:
			var r := 5
			if _is_wolf(o): r = 7 if (o.speed >= WOLF_LOPE and o.moving) else 3      # a creeping wolf gets close, one at a run is seen from far off
			if od <= r: best = o.hex; bd = od
	return best

func _deer_tick(a, fighting: bool) -> void:
	if fighting and (map.combat.order as Array).has(a): return         # its turns belong to the fight
	var st := _state(a)
	if float(st["spook_at"]) >= 0.0 and _now >= float(st["spook_at"]):
		st["spook_at"] = -1.0
		if String(st["mode"]) != "flee" or not a.moving: _bolt(a, st, st["spook_from"], false)      # "or not moving": the start of a fight stops everybody, a doe already in flight too
		return
	var th = _threat(a)
	match String(st["mode"]):
		"flee":
			if a.moving:
				if th != null and map.hex_dist(a.hex, th) <= 3 and _now >= float(st["plan"]): _bolt(a, st, th, false)
				return
			if th != null: _bolt(a, st, th, false)
			elif _now < float(st.get("run_until", 0.0)):
				# halted in the middle of its flight (the start of a fight stops everybody on the map): it runs on from the noise
				if _now >= float(st["plan"]): _bolt(a, st, st.get("run_from", st["spook_from"]), false)
			else:
				st["mode"] = "alert"
				st["until"] = _now + randf_range(3.0, 6.0)
				a.face_hex(map.player.hex)
		"alert":
			if th != null: _bolt(a, st, th, true)
			elif _now >= float(st["until"]):
				st["mode"] = "graze"
				st["until"] = 0.0
		_:
			if th != null: _bolt(a, st, th, true)
			elif _wary(a):
				st["mode"] = "alert"
				st["until"] = _now + 2.5
				a.stop()
				a.play("idle")
				a.face_hex(map.player.hex)
			else: _graze(a, st)

func _wary(a) -> bool:
	## The player is not close enough to run from, but close enough to watch.
	var p = map.player
	if not p.moving or p.sneaking: return false
	return float(map.hex_dist(a.hex, p.hex)) <= 15.0 and map.los(a.hex, p.hex)

func _graze(a, st: Dictionary) -> void:
	if a.moving or _now < float(st["until"]): return
	if randf() < 0.6:
		a.play("graze")
		st["until"] = _now + randf_range(4.0, 9.0)
		return
	a.play("idle")
	var c := _herd_centre(a)
	var tgt := c + Vector2i(randi_range(-4, 4), randi_range(-4, 4))
	st["until"] = _now + randf_range(2.0, 4.0)
	if not map.inside(tgt) or map.is_blocked(tgt) or map.occ.has(tgt): return
	var p: Array = map.find_path(a.hex, tgt, a)
	if p.is_empty() or p.size() > 14: return
	a.speed = 1.5
	a.walk(p)

func _herd_centre(a) -> Vector2i:
	var k := int(a.c.get("pack", 0))
	var s := Vector2.ZERO
	var n := 0
	for o in _deer:
		if not _alive(o) or int(o.c.get("pack", 0)) != k: continue
		s += Vector2(o.hex); n += 1
	if n == 0: return a.hex
	return Vector2i(int(round(s.x / n)), int(round(s.y / n)))

func _bolt(a, st: Dictionary, from: Vector2i, lead: bool) -> void:
	## Runs from a hex. The first one to bolt takes the herd with it a moment later.
	st["mode"] = "flee"
	st["plan"] = _now + 0.8
	st["until"] = 0.0
	if map.hex_dist(from, map.player.hex) <= 1: a.aware = true
	var here := MapView.hex_center(a.hex)
	var away := here - MapView.hex_center(from)
	if away.length() < 0.01: away = Vector2.RIGHT.rotated(randf() * TAU)
	away = away.normalized()
	var hounded := false                               # with wolves at its heels it cannot slip away over the edge: it has to turn
	for o in map.actors:
		if not o.dead and _is_wolf(o) and map.hex_dist(o.hex, a.hex) <= 6: hounded = true; break
	var best: Array = []
	for reach: float in [14.0, 8.0, 5.0]:
		for ang: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.5, -1.5]:
			var want: Vector2 = here + away.rotated(ang) * reach
			var t := MapView.hex_at(want)
			if not map.inside(t):
				if _at_edge(a.hex) and absf(ang) < 0.5 and not hounded and _way_out(a.hex, t):
					_remove(a, true)                       # over the edge of the map and away
					return
				t = Vector2i(clampi(t.x, 1, int(map.w) - 2), clampi(t.y, 1, int(map.h) - 2))
			if map.is_blocked(t) or map.occ.has(t):
				var f: Vector2i = map.free_hex_near(t)
				if map.hex_dist(f, t) > 3: continue
				t = f
			var p: Array = map.find_path(a.hex, t, a)
			if p.size() < 3 or p.size() > int(reach * 2.5): continue
			if map.hex_dist(p[mini(2, p.size() - 1)], from) < map.hex_dist(a.hex, from): continue      # that way leads past the danger
			best = p
			break
		if not best.is_empty(): break
	if best.is_empty(): best = _flood_away(a, from)    # out of a pocket whose only opening faces the danger
	if best.is_empty():
		# no clear run in any direction (thicket, the edge of the map): step by step, every step away from the danger
		var cur: Vector2i = a.hex
		var cd := MapView.hex_center(cur).distance_to(MapView.hex_center(from))
		for i in 10:
			var nxt := cur
			var nd := cd
			for nb in MapView.neighbors(cur):
				if map.is_blocked(nb) or map.occ.has(nb) or best.has(nb): continue
				var dd := MapView.hex_center(nb).distance_to(MapView.hex_center(from))
				if dd > nd + 0.01: nd = dd; nxt = nb
			if nxt == cur: break
			best.append(nxt); cur = nxt; cd = nd
	if best.is_empty():
		a.face_hex(from)                               # cornered: stands and stares
		return
	a.speed = DEER_RUN + randf_range(-0.2, 0.3)
	a.walk(best)
	if lead:
		var k := int(a.c.get("pack", 0))
		for o in _deer:
			if o == a or not _alive(o) or int(o.c.get("pack", 0)) != k or map.hex_dist(o.hex, a.hex) > 9: continue
			var so := _state(o)
			if String(so["mode"]) == "flee" or float(so["spook_at"]) >= 0.0: continue
			so["spook_at"] = _now + randf_range(0.1, 0.5)
			so["spook_from"] = from

func _flood_away(a, from: Vector2i) -> Array:
	## The way to the walkable hex furthest from the danger within 16 steps that never comes closer than two hexes to
	## it: a deer in a thicket that opens only towards the hunter breaks out sideways instead of standing still.
	var start: Vector2i = a.hex
	var prev := {start: start}
	var depth := {start: 0}
	var q: Array = [start]
	var far: Vector2i = start
	var far_d: int = map.hex_dist(start, from)
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		if int(depth[cur]) >= 16: continue
		for nb in MapView.neighbors(cur):
			if prev.has(nb) or not map.inside(nb) or map.is_blocked(nb) or map.occ.has(nb): continue
			var dn: int = map.hex_dist(nb, from)
			if dn < 2: continue
			prev[nb] = cur
			depth[nb] = int(depth[cur]) + 1
			q.append(nb)
			if dn > far_d: far_d = dn; far = nb
	if far == start or far_d < map.hex_dist(start, from) + 3: return []
	var path: Array = []
	var c: Vector2i = far
	while c != start:
		path.push_front(c)
		c = prev[c]
	return path

func _at_edge(h: Vector2i) -> bool:
	return h.x <= 2 or h.y <= 2 or h.x >= int(map.w) - 3 or h.y >= int(map.h) - 3

func _way_out(h: Vector2i, beyond: Vector2i) -> bool:
	## Can an animal at h leave the map towards `beyond`? Not through rock, a fence or water that closes that edge
	## (scripts/systems/borders.gd): there it has to turn and run along the border.
	var shut: Dictionary = (map.def.get("border", {}) as Dictionary).get("closed", {})
	if shut.is_empty(): return true
	if beyond.y < 0 and h.y <= 2 and shut.has("n"): return false
	if beyond.x < 0 and h.x <= 2 and shut.has("w"): return false
	if beyond.y >= int(map.h) and h.y >= int(map.h) - 3 and shut.has("s"): return false
	if beyond.x >= int(map.w) and h.x >= int(map.w) - 3 and shut.has("e"): return false
	return true

func scare(from: Vector2i, radius := 30) -> void:
	## A loud noise (a shot): every deer within the radius runs from it.
	for a in _deer:
		if not _alive(a) or map.hex_dist(a.hex, from) > radius: continue
		if map.combat.active and (map.combat.order as Array).has(a): continue
		var st := _state(a)
		st["run_from"] = from                          # a shot is not forgotten after the first leap: a doe that the start of
		st["run_until"] = _now + 4.0                   # a fight halts in mid-flight runs on (_deer_tick, "flee")
		if String(st["mode"]) == "flee" and a.moving: continue
		st["spook_at"] = _now + randf_range(0.0, 0.35)
		st["spook_from"] = from

# ================================================================ wolves outside a fight
func _notices(w, k := 1.0) -> bool:
	if oblivious: return false
	var p = map.player
	var d: int = map.hex_dist(w.hex, p.hex)
	var sight: float = (14.0 if G.night() else 12.0) * k * map.weather_sight()
	if p.sneaking: sight *= clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.15, 1.0)
	if float(d) <= sight and map.los(w.hex, p.hex): return true
	var px = map.ext.get("pathing")
	if px != null and p.moving and float(d) <= float(px.noise_radius(p.hex)) * k: return true
	return false

func _pack_tick(pk: Dictionary) -> void:
	var ws: Array = (pk["members"] as Array).filter(func(w): return _alive(w) and not w.c.get("asleep", false))
	if ws.is_empty(): return
	for w in ws:
		if w.has_meta("standoff"): return               # left over from a fight nobody could reach: MapView waits it out
	var p = map.player
	var near := 999
	for w in ws: near = mini(near, int(map.hex_dist(w.hex, p.hex)))
	match String(pk["mode"]):
		"roam", "feed":
			var feeding := String(pk["mode"]) == "feed"
			if _now >= float(pk["cool"]):
				for w in ws:
					if _notices(w, 0.6 if feeding else 1.0):
						_begin_stalk(pk, ws)
						return
			if feeding:
				if _now >= float(pk["t0"]): pk["mode"] = "roam"
				return
			var prey = _find_prey(ws[0])
			if prey != null and _now >= float(pk["cool"]):
				pk["mode"] = "hunt"; pk["prey"] = prey; pk["t0"] = -1.0
				return
			_roam(pk, ws)
		"stalk":
			if near <= 2:
				_attack(pk, ws)
				return
			var night := G.night()
			var el := _now - float(pk["t0"])
			var r := float(pk["r"])
			if night: r = maxf(2.0, 9.0 - el * 0.55)
			else:
				r = maxf(6.0, 10.0 - el * 0.3)
				if el > 20.0:
					var hurt := float(G.player.get("hp", 1)) < float(Rules.max_hp(G.player)) * 0.5
					if ws.size() >= 3 or hurt: r = maxf(2.0, 6.0 - (el - 20.0) * 0.6)
					else:
						_leave(pk, ws)
						return
			pk["r"] = r
			if r <= 2.6:
				_attack(pk, ws)
				return
			if near > 26:                                  # the player walked away from it
				pk["mode"] = "roam"; pk["cool"] = _now + 20.0
				return
			pk["ang"] = float(pk["ang"]) + 0.3 * TICK * float(pk["dir"])
			if _now >= float(pk["next"]):
				pk["next"] = _now + 0.75
				var here := MapView.hex_center(p.hex)
				for i in ws.size():
					var w = ws[i]
					# each wolf has its place on the ring and goes there along the ring, never across the middle
					var wc := MapView.hex_center(w.hex) - here
					var cur := atan2(wc.y, wc.x)
					var want := float(pk["ang"]) + TAU * float(i) / float(ws.size())
					var ang := cur + clampf(angle_difference(cur, want), -0.7, 0.7)
					var t := MapView.hex_at(here + Vector2(cos(ang), sin(ang)) * r)
					t = Vector2i(clampi(t.x, 1, int(map.w) - 2), clampi(t.y, 1, int(map.h) - 2))
					if map.is_blocked(t) or (map.occ.has(t) and map.occ[t] != w): t = map.free_hex_near(t)
					if t == w.hex:
						w.face_hex(p.hex)
						continue
					var path: Array = map.find_path(w.hex, t, w)
					if path.is_empty() or path.size() > 40: continue
					w.speed = WOLF_LOPE
					w.walk(path)
			if _now >= float(pk["growl"]):
				pk["growl"] = _now + randf_range(4.0, 8.0)
				Audio.sfx("wolf_growl", 0.1, -8.0)
		"hunt":
			_hunt(pk, ws)
		"leave":
			if _now >= float(pk["t0"]): pk["mode"] = "roam"

func _begin_stalk(pk: Dictionary, ws: Array) -> void:
	var p = map.player
	pk["mode"] = "stalk"
	pk["t0"] = _now
	pk["r"] = 9.0
	pk["next"] = 0.0
	pk["growl"] = _now + randf_range(2.0, 5.0)
	var c := MapView.hex_center(ws[0].hex) - MapView.hex_center(p.hex)
	pk["ang"] = atan2(c.y, c.x)
	for w in ws: w.aware = true
	Audio.sfx("wolf_howl", 0.04, -4.0)
	if not pk["told"]:
		pk["told"] = true
		G.say("Wolves. They have seen you, and they are spreading out." if ws.size() > 1 else "A wolf. It has seen you, and it is in no hurry.", "bad")

func _attack(pk: Dictionary, ws: Array) -> void:
	pk["mode"] = "roam"
	pk["cool"] = _now + 6.0
	for w in ws: w.aware = true
	map.combat.start(ws[0])

func _leave(pk: Dictionary, ws: Array) -> void:
	## Not worth it by daylight: the pack trots off and looks for something easier.
	var p = map.player
	pk["mode"] = "leave"
	pk["t0"] = _now + 14.0
	pk["cool"] = _now + 70.0
	var lead = ws[0]
	var away := (MapView.hex_center(lead.hex) - MapView.hex_center(p.hex)).normalized()
	var t := MapView.hex_at(MapView.hex_center(lead.hex) + away * 18.0)
	t = Vector2i(clampi(t.x, 2, int(map.w) - 3), clampi(t.y, 2, int(map.h) - 3))
	t = map.free_hex_near(t)
	pk["home"] = t
	for w in ws:
		var path: Array = map.find_path(w.hex, t, w, 2)
		if path.is_empty(): continue
		w.speed = WOLF_LOPE
		w.walk(path)
	if map.hex_dist(lead.hex, p.hex) <= 16: G.say("The wolves lose interest and trot off.", "info")

func _roam(pk: Dictionary, ws: Array) -> void:
	if _now < float(pk["next"]): return
	pk["next"] = _now + randf_range(5.0, 10.0)
	var home: Vector2i = pk["home"]
	var t := home + Vector2i(randi_range(-6, 6), randi_range(-6, 6))
	if not map.inside(t) or map.is_blocked(t): return
	for w in ws:
		if w.moving: continue
		var tw := t + Vector2i(randi_range(-2, 2), randi_range(-2, 2))
		if not map.inside(tw) or map.is_blocked(tw) or map.occ.has(tw): continue
		var path: Array = map.find_path(w.hex, tw, w)
		if path.is_empty() or path.size() > 20: continue
		w.speed = WOLF_CREEP + 0.3
		w.walk(path)

func _find_prey(lead) -> Variant:
	var best = null
	var bd := 14
	for d in _deer:
		if not _alive(d): continue
		var dd: int = map.hex_dist(lead.hex, d.hex)
		if dd < bd and map.los(lead.hex, d.hex):
			best = d; bd = dd
	return best

func _hunt(pk: Dictionary, ws: Array) -> void:
	var prey = pk["prey"]
	if not _alive(prey) or not (map.actors as Array).has(prey):
		pk["mode"] = "roam"; pk["cool"] = _now + 15.0; pk["prey"] = null
		return
	for w in ws:
		if _notices(w, 0.5):                               # the player is the better meal
			_begin_stalk(pk, ws)
			return
	var d := 999
	for w in ws: d = mini(d, int(map.hex_dist(w.hex, prey.hex)))
	if d <= 1:
		var killer = ws[0]
		for w in ws:
			if map.hex_dist(w.hex, prey.hex) <= 1: killer = w
		_bring_down(prey, killer)
		pk["mode"] = "feed"; pk["t0"] = _now + randf_range(35.0, 60.0); pk["home"] = prey.hex; pk["cool"] = _now + 4.0; pk["prey"] = null
		for w in ws:
			if w == killer: continue
			var path: Array = map.find_path(w.hex, prey.hex, w, 1)
			if not path.is_empty():
				w.speed = WOLF_LOPE
				w.walk(path)
		return
	var sprint := float(pk["t0"]) >= 0.0
	if not sprint and (d <= SPRINT_FROM or String(_state(prey)["mode"]) == "flee"):
		pk["t0"] = _now                                    # close enough, or it has seen them: go
		sprint = true
	if sprint and _now - float(pk["t0"]) > SPRINT_SECS:
		pk["mode"] = "roam"; pk["cool"] = _now + 40.0; pk["prey"] = null     # winded: it got away
		pk["home"] = ws[0].hex
		return
	if _now < float(pk["next"]): return
	pk["next"] = _now + 0.5
	for w in ws:
		var path: Array = map.find_path(w.hex, prey.hex, w, 1)
		if path.is_empty(): continue
		w.speed = WOLF_SPRINT if sprint else WOLF_CREEP
		w.walk(path)

func _bring_down(prey, wolf) -> void:
	wolf.stop()
	wolf.face_hex(prey.hex)
	wolf.play("melee")
	prey.c["hp"] = 0
	prey.stop()
	prey.die()
	if map.occ.get(prey.hex) == prey: map.occ.erase(prey.hex)
	_deer.erase(prey)
	var inv: Array = prey.c.get("inv", [])                  # the pack eats first
	for it in inv:
		if String(it.get("id", "")) == "venison":
			inv.erase(it)
			break
	var p = map.player
	if map.hex_dist(p.hex, prey.hex) <= 18:
		Audio.sfx("deer_bleat", 0.08, -6.0)
		if map.los(p.hex, prey.hex): G.say("The wolves pull the %s down." % String(prey.c.get("name", "deer")).to_lower(), "info")

# ================================================================ in a fight
func _on_combat_started() -> void:
	var cb: Combat = map.combat
	for pk in _packs:
		if String(pk["mode"]) != "feed": pk["mode"] = "roam"
		pk["prey"] = null
	scare(map.player.hex)

func _on_combat_ended() -> void:
	for pk in _packs:
		pk["cool"] = _now + 8.0
		for w in pk["members"]:
			if _alive(w): pk["home"] = w.hex
	for a in _deer:
		if not _alive(a): continue
		var st := _state(a)
		st["mode"] = "alert"
		st["until"] = _now + randf_range(4.0, 7.0)

func _wolf_brain(cb, a, tok) -> bool:
	## Combat.ai_hooks["wolf"]: a wolf that is not yet at its target takes the free hex beside it that is furthest
	## from the rest of the pack, so the pack comes from every side. The biting is the ordinary beast's turn.
	var foes: Array = cb.enemies_of(a)
	if foes.is_empty(): return false
	var tgt = null
	var bs := -1e9
	for f in foes:
		var s := -float(map.hex_dist(a.hex, f.hex))
		for o in cb.order:
			if o != a and is_instance_valid(o) and not o.dead and _is_wolf(o) and map.hex_dist(o.hex, f.hex) <= 1: s += 2.0      # pile on
		s += (1.0 - float(f.c.get("hp", 1)) / float(maxi(1, Rules.max_hp(f.c)))) * 3.0                                             # and on the weak
		if s > bs: bs = s; tgt = f
	if tgt == null or map.hex_dist(a.hex, tgt.hex) <= 1: return false
	var best = null
	bs = -1e9
	for nb in MapView.neighbors(tgt.hex):
		if map.is_blocked(nb) or (map.occ.has(nb) and map.occ[nb] != a): continue
		var s := -float(map.hex_dist(a.hex, nb)) * 0.6
		for o in cb.order:
			if o == a or not is_instance_valid(o) or o.dead or not _is_wolf(o): continue
			s += minf(float(map.hex_dist(nb, o.hex)), 4.0)
		if s > bs: bs = s; best = nb
	if best == null: return false
	var path: Array = map.find_path(a.hex, best, a)
	if path.is_empty(): return false
	await cb._ai_move(a, path, 6.5)
	return false

func _stag_brain(cb, a, tok) -> bool:
	## Combat.ai_hooks["stag"]: he runs like any deer, but with somebody at arm's length he may hook with his antlers
	## first, and he always does when there is nowhere left to run.
	var near = null
	for f in cb.enemies_of(a):
		if map.hex_dist(a.hex, f.hex) <= 1: near = f; break
	if near != null and int(a.c.get("ap", 0)) >= cb.attack_cost(a, false):
		var cornered := true
		for nb in MapView.neighbors(a.hex):
			if not map.is_blocked(nb) and not map.occ.has(nb) and map.hex_dist(nb, near.hex) > 1: cornered = false; break
		if cornered or randf() < 0.4:
			await cb.attack(a, near, "torso")
			if cb._stale(a, tok): return true
			cb.busy = true
	await cb._ai_flee(a, tok)
	return true
