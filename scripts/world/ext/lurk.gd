extends Node
## Map extension "lurk": lurkers that live in lakes, ponds, rivers, bogs and in the sea. Reach it with G.mapview.ext["lurk"].
##
## They have no eyes. They lie under water by day; where one lives, a wet trail leads from the bank to what it has eaten.
## In the dark, when somebody comes near that bank, rings run over the water, and then it climbs out, sits and turns its
## head, and listens. Whoever runs or walks within its hearing (HEARS) has a fight; whoever stands still, or sneaks past,
## has not: after PATIENCE seconds it goes back under. A shot, or a hit, starts the fight as always.
##
##  * Where: outdoor maps with water, by biome (CHANCE), never in the cold ones and never close to where people live. The
##    same map always has the same den or none: it follows from the map's id. On the shore, where the water comes and
##    goes, it comes up wherever somebody walks along the edge at night.
##  * A map can say "lurkers": false, or {"tpl": "..", "n": 1..3} (there is one, wherever it is far enough from people), or
##    [{"at": [x, y] on the bank, "n": 1..3, "tpl": ".."}] for dens by hand.
##  * Dens that were cleaned out stay empty for BACK days. State: G.state["maps"][id]["lk"] = {"gone": day}.
## Public: dens, wake(i), mode(i), lurkers().

const CHANCE := {"swamp": 0.7, "coast": 0.55, "overgrown": 0.5, "ruins": 0.5, "deadzone": 0.4, "forest": 0.45, "orchard": 0.35, "plains": 0.3, "heath": 0.3, "wasteland": 0.2}
const KIND := {"swamp": "bog_lurker", "coast": "sh_lurker", "ruins": "canal_lurker", "deadzone": "canal_lurker", "wasteland": "canal_lurker"}
const HEARS := {"run": 9, "walk": 6, "sneak": 1}        # hexes at which it hears somebody who moves
const REACH := 8                        # so near its bank somebody must come before it stirs
const PATIENCE := 12.0
const REST := 70.0                      # seconds under water before it comes up again
const BACK := 6                         # days until another one has moved in
const OWN := ["wrackhafen", "platform_nordstern", "drijfmarkt"]      # have their own, or people who would have noticed

static var ambient := true              # false in automated runs (scripts/main.gd)
var map
var dens: Array = []                    # {at, wet, n, tpl, mode, t, who: [actors], ups}
var _t := 0.0
var _shore := ""                        # template of the sea's own, if it has any here

func attach(m) -> void:
	map = m
	if ambient: settle()

class Ring:
	extends Node2D
	## One ring that runs outwards over the water.
	var t := 0.0
	var size := 1.0
	func _process(dt: float) -> void:
		t += dt
		if t > 2.2: queue_free()
		else: queue_redraw()
	func _draw() -> void:
		for i in 3:
			var k := clampf(t / 2.2 - i * 0.16, 0.0, 1.0)
			if k <= 0.0: continue
			var r := (6.0 + 58.0 * k) * size
			var pts := PackedVector2Array()
			for j in 33: pts.append(Vector2(cos(j * TAU / 32.0) * r, sin(j * TAU / 32.0) * r * 0.5))
			draw_polyline(pts, Color(0.72, 0.80, 0.82, 0.5 * (1.0 - k) * (1.0 - k)), 1.6, true)

# ================================================================ where they live
func settle() -> void:
	## Finds the dens of this map (always the same ones) and lays what shows by day.
	dens.clear()
	if map == null or map.player == null: return
	for a in (map.actors as Array).duplicate():
		if String(a.c.get("id", "")).begins_with("lk_") and not a.dead: _off(a)      # saved while it sat on the bank: it has gone under since
	var def: Dictionary = map.def
	var conf = def.get("lurkers", null)
	if conf is bool and not conf: return
	if conf is Array:
		for e in conf:
			var at := Vector2i(int(e["at"][0]), int(e["at"][1]))
			_den(at, _water_by(at), int(e.get("n", 1)), String(e.get("tpl", "lake_lurker")))
		return
	if conf is Dictionary:
		var rg := RandomNumberGenerator.new()
		rg.seed = hash("lurk:" + String(map.id))
		_choose(banks(), rg, _folk(), int(conf.get("n", 1)), String(conf.get("tpl", "lake_lurker")))
		return
	if not def.get("outdoor", true) or OWN.has(String(map.id)) or int(map.w) * int(map.h) < 1600: return
	var biome := String(def.get("biome", DB.regions.get(String(def.get("region", "")), {}).get("biome", "")))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lurk:" + String(map.id))
	if rng.randf() >= float(CHANCE.get(biome, 0.0)): return
	if def.has("tide"):
		if def.has("shore"): _shore = "sh_lurker"
		return
	var folk: Array = _folk()
	if folk.size() >= 8: return                                              # a town: they keep away from so many feet
	var edge: Array = banks()
	if edge.is_empty(): return
	var danger := int(DB.regions.get(String(def.get("region", "")), {}).get("danger", 1))
	for i in (2 if edge.size() > 260 and danger >= 3 else 1):
		_choose(edge, rng, folk, 1 + (1 if danger >= 2 and rng.randf() < 0.35 else 0) + (1 if danger >= 4 and rng.randf() < 0.3 else 0), String(KIND.get(biome, "lake_lurker")))

func _choose(edge: Array, rng: RandomNumberGenerator, folk: Array, n: int, tpl: String) -> bool:
	## A bank away from people, from the way in and from another den.
	for tries in (80 if not edge.is_empty() else 0):
		var t: Vector2i = edge[rng.randi() % edge.size()]
		if map.hex_dist(t, map.player.hex) < 12 or dens.any(func(d): return map.hex_dist(d["at"], t) < 30): continue
		if folk.any(func(f): return map.hex_dist(f, t) < 16): continue
		_den(t, _water_by(t), n, tpl)
		return true
	return false

func _folk() -> Array:
	var out: Array = []
	for a in map.actors:
		if a != map.player and not a.dead and not a.hostile_now and not a.c.get("companion", false) and not a.c.get("prey", false): out.append(a.hex)
	return out

func banks() -> Array:
	## Every dry tile one can stand on beside water that is big enough to hide somebody.
	var wet: Dictionary = {}
	for t in map.lake_tile: if map.lake_tile[t] == "~": wet[t] = true
	for i in map.floor_type.size(): if map.floor_type[i] == "water": wet[Vector2i(i % map.w, i / map.w)] = true
	if map.def.has("tide"):
		for y in int(map.h):
			for x in int(map.w): if map.ext["tide"].deep(Vector2i(x, y)): wet[Vector2i(x, y)] = true
	var out := {}
	for t in wet:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = t + d
			if out.has(b) or wet.has(b) or not map.inside(b) or map.is_blocked(b): continue
			var n := 0
			for j in range(1, 5): if wet.has(t - d * j): n += 1
			if n == 4: out[b] = true
	return out.keys()

func _water_by(at: Vector2i) -> Vector2i:
	for r in [1, 2, 3]:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if map.is_water(at + Vector2i(dx, dy)): return at + Vector2i(dx, dy)
	return at

func _gone() -> bool:
	var lk: Dictionary = G.state["maps"].get(map.id, {}).get("lk", {})
	return lk.has("gone") and G.day() - int(lk["gone"]) < BACK

func _den(at: Vector2i, wet: Vector2i, n: int, tpl: String, show := true) -> Dictionary:
	var d := {"at": at, "wet": wet, "n": n, "tpl": tpl, "mode": "down", "t": 0.0, "who": [], "ups": 0}
	dens.append(d)
	if show: _trail(d)
	return d

func _trail(d: Dictionary) -> void:
	## By day: a wet, flattened track from the water, and at its end what is left of fish and gulls.
	var v: Vector2i = d["at"] - d["wet"]
	var along := Vector2i(signi(v.x), 0) if absi(v.x) >= absi(v.y) else Vector2i(0, signi(v.y))
	if along == Vector2i.ZERO: return
	var at: Vector2i = d["at"]
	for i in range(0, 9):
		var t: Vector2i = at + along * i
		if not map.inside(t) or map.is_blocked(t) or map.is_water(t): return
	var end: Vector2i = at + along * 5
	map._add_prop({"id": "lk_bones_%d" % dens.size(), "prop": "np_bones_b", "x": end.x - (3 if along.x < 0 else 0), "y": end.y - (2 if along.y < 0 else 0), "flat": true, "solid": false, "name": "Fish bones",
		"text": "Fish, gulls, and something that wore a collar. All of it has been sucked clean and dropped in one place, by something that likes to sit with its back to the water.\n\nFrom here a smear of wet mud leads down to the bank. It's as broad as you are. The edges are still dark."})

# ================================================================ what they do
func lurkers() -> Array:
	var out: Array = []
	for d in dens: for a in d["who"]: if is_instance_valid(a) and not a.dead: out.append(a)
	return out

func mode(i: int) -> String: return String(dens[i]["mode"])

func wake(i := 0) -> void:
	dens[i]["mode"] = "ring"; dens[i]["t"] = 0.0
	dens[i]["told"] = false

func _dark() -> bool: return G.night() or map.darkness() >= 18

func _process(dt: float) -> void:
	if map == null or map.player == null or (dens.is_empty() and _shore == ""): return
	if map.paused: return
	_t += dt
	if _t < 0.2: return
	var step := _t
	_t = 0.0
	tick(step)

func tick(step: float) -> void:
	if map.in_combat:
		for d in dens: if d["mode"] in ["up", "back"]: _loose(d)
		return
	if _shore != "" and dens.is_empty() and _dark() and not _gone() and randf() < step * 0.05: _from_the_sea()
	for d in dens:
		d["t"] = float(d["t"]) + step
		match String(d["mode"]):
			"down":
				if _gone() or not _dark() or d["ups"] >= 3 or (d["ups"] > 0 and float(d["t"]) < REST): continue
				if map.hex_dist(d["at"], map.player.hex) <= REACH and not map.player.dead: d["mode"] = "ring"; d["t"] = 0.0; d["told"] = false
			"ring":
				if not d.get("told", true):
					d["told"] = true
					_ring(d["wet"], 1.0)
					Audio.sfx("water_swirl", 0.08, _loud(d["wet"]))
					G.say("Rings run over the water, close to the bank. There isn't any wind.", "bad")
				if float(d["t"]) > 1.3 and not d.get("two", false): d["two"] = true; _ring(d["wet"], 1.5)
				if float(d["t"]) > 2.8: d["two"] = false; _up(d)
			"up": _listen(d)
			"back":
				var left := 0
				for a in d["who"]:
					if not is_instance_valid(a) or a.dead or a.has_meta("lk_gone"): continue
					if not a.moving or float(d["t"]) > 5.0: _ring(d["wet"], 1.2); Audio.sfx("water_splash", 0.1, _loud(d["wet"]) - 8.0); _off(a)
					else: left += 1
				if left == 0: d["who"] = []; d["mode"] = "down"; d["t"] = 0.0
			"loose":
				var alive := 0
				for a in d["who"]: if is_instance_valid(a) and not a.dead: alive += 1
				if alive == 0:
					if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
					G.state["maps"][map.id]["lk"] = {"gone": G.day()}
					d["who"] = []; d["mode"] = "down"; d["ups"] = 3

func _from_the_sea() -> void:
	## On the shore: it comes up where somebody walks along the edge of the water.
	var td = map.ext.get("tide")
	if td == null: return
	var p: Vector2i = map.player.hex
	for i in 40:
		var t := p + Vector2i(randi_range(-7, 7), randi_range(-7, 7))
		if not map.inside(t) or map.hex_dist(t, p) < 4 or map.is_blocked(t) or map.occ.has(t) or td.deep(t): continue
		for dd in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			if map.inside(t + dd) and td.deep(t + dd) and not _folk().any(func(f): return map.hex_dist(f, t) < 16):
				var d := _den(t, t + dd, 1 + (1 if randf() < 0.3 and int(G.player.get("level", 1)) >= 4 else 0), _shore, false)
				d["mode"] = "ring"; d["told"] = false
				return

func _up(d: Dictionary) -> void:
	d["mode"] = "up"; d["t"] = 0.0; d["ups"] = int(d["ups"]) + 1; d["who"] = []
	for i in int(d["n"]):
		var c: Dictionary = G.make_char(String(d["tpl"]))
		c["id"] = "lk_%d_%d" % [int(G.state.get("time", 0)), randi() % 100000]
		c["amb"] = true
		var a: Actor = map._add_actor(c, map.free_hex_near(d["at"]), {"id": c["id"], "dyn": true}, 0)
		a.home = a.hex
		a.face_hex(a.hex * 2 - Vector2i(d["wet"]))                          # away from the water
		a.set_meta("wl_hold", true)                                       # it does not see: MapView._explore_ai leaves it to this extension
		a._ear = 0.001                                                    # the first thing it does is listen
		(d["who"] as Array).append(a)
	Audio.sfx("water_splash", 0.1, _loud(d["wet"]) - 4.0)
	_ring(d["wet"], 1.4)
	if not G.flag("lurk_told"):
		G.set_flag("lurk_told")
		G.say("It comes up out of the water as if somebody had pulled it, and sits down on the bank. It has no eyes. It turns its head to one side, and then to the other. It can't see you. It listens. Stand still, or crouch and go.", "bad")

func heard(a) -> bool:
	## Did the player just make a step that this one hears?
	var p = map.player
	var d: int = map.hex_dist(a.hex, p.hex)
	if not p.moving: return false
	var k: float = map.ext["sky"].noise_k(p.hex) if map.ext.has("sky") else 1.0      # rain and storm swallow steps
	return d <= maxi(1, roundi(float(HEARS[map.ext["pathing"].gait() if map.ext.has("pathing") else "run"]) * k))

func _listen(d: Dictionary) -> void:
	var any := false
	for a in d["who"]:
		if not is_instance_valid(a) or a.dead: continue
		any = true
		if heard(a) or map.hex_dist(a.hex, map.player.hex) <= 1:
			_loose(d)
			Audio.sfx("creature_growl", 0.1, -2.0)
			G.say("It has heard you.", "bad")
			a.face_hex(map.player.hex)
			a.aware = true
			map.combat.start(a)
			return
	if not any: d["mode"] = "loose"; return
	if float(d["t"]) > PATIENCE or not _dark():
		d["mode"] = "back"; d["t"] = 0.0
		for a in d["who"]:
			if is_instance_valid(a) and not a.dead:
				a.speed = a.stroll()
				a.walk(map.find_path(a.hex, map.free_hex_near(d["at"]), a))
				if not a.moving: a.face_hex(d["wet"])

func _loose(d: Dictionary) -> void:
	d["mode"] = "loose"
	for a in d["who"]: if is_instance_valid(a): a.remove_meta("wl_hold")

func _off(a) -> void:
	a.set_meta("lk_gone", true)
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	a.queue_free()

func _ring(t: Vector2i, size: float) -> void:
	var r := Ring.new()
	r.position = map.w2s(t.x + 0.5, t.y + 0.5)
	r.size = size
	r.z_index = -9
	map.add_child(r)

func _loud(t: Vector2i) -> float: return -1.0 - 0.9 * Vector2(t - map.player.hex).length()
