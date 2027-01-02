extends Node
## Map extension "patrol": groups that really walk their rounds, be they guards or robbers. They see and hear like everybody else
## (MapView._explore_ai), so a round that comes past is something one has to wait for, hide from or fight.
##   map "patrols": [{"id", "who": [actor ids, the first one leads], "route": [[x, y], ..], "back": true (to and fro instead of round and round),
##                    "pause": [s, s] how long they stand at a point of the route (1, 3), "long": {"<index>": s} where they stand longer,
##                    "speed": metres per second (1.5), "if": condition (otherwise they go home and stay there), "calls": [lines one hears from them],
##                    "heard": [lines of the people they come past]}]
## Who leads is whoever of them is still alive. They keep together: nobody walks on while one of them is far behind.
const TICK := 0.35
const GAP := 2                          # hexes the others stay behind the leader
const LOST := 9                         # hexes from which the leader waits for the last one
var map
var list: Array = []                    # {def, who: [Actor], i, step, wait, on, call}
var _t := 0.0

func attach(m) -> void:
	map = m
	for d in map.def.get("patrols", []):
		list.append({"def": d, "who": [], "i": -1, "step": 1, "wait": 0.0, "on": true, "call": randf_range(4.0, 12.0)})
	set_process(not list.is_empty())

func _gather(p: Dictionary) -> Array:
	var out: Array = []
	for n in p["def"]["who"]:
		var a = map.actor_by_id(String(n))
		if a != null and is_instance_valid(a) and not a.dead and not a.c.get("defeated", false) and not a.c.get("companion", false): out.append(a)
	p["who"] = out
	return out

func _process(dt: float) -> void:
	_t += dt
	if _t < TICK: return
	var d := _t
	_t = 0.0
	if map == null or map.player == null or map.paused or map.in_combat: return
	for p in list: _walk(p, d)

func _near(p: Dictionary, hx: Vector2i) -> int:
	## The point of the route that is nearest to where they are (after a fight, after the map was loaded).
	var best := 0
	var bd := 1 << 20
	var r: Array = p["def"]["route"]
	for i in r.size():
		var q: int = map.hex_dist(hx, Vector2i(int(r[i][0]), int(r[i][1])))
		if q < bd: bd = q; best = i
	return best

func _walk(p: Dictionary, d: float) -> void:
	var def: Dictionary = p["def"]
	var who := _gather(p)
	if who.is_empty(): return
	for a in who:
		if a.has_meta("standoff") or String(a.c.get("ai_state", "")) == "flee": return      # left over from a fight
	var on: bool = bool(G.eval(def["if"])) if def.has("if") else true
	if on != bool(p["on"]):
		p["on"] = on
		p["i"] = -1
	if not on:
		for a in who:
			var h: Vector2i = a.get_meta("post", a.hex)
			if not a.moving and a.hex != h: _send(a, h, 0, def)
		return
	var lead = who[0]
	for a in who:
		if not a.has_meta("post"): a.set_meta("post", a.home)
		a.home = a.hex                                     # whoever asks where it belongs: here, for the moment
	if int(p["i"]) < 0: p["i"] = _near(p, lead.hex)
	var r: Array = def["route"]
	var goal := Vector2i(int(r[int(p["i"])][0]), int(r[int(p["i"])][1]))
	var far := 0
	for k in range(1, who.size()):
		var a = who[k]
		var q: int = map.hex_dist(a.hex, lead.hex)
		far = maxi(far, q)
		if q > GAP + k / 2 and not a.moving: _send(a, lead.hex, GAP, def)
	_call(p, lead, d)
	p["wait"] = float(p["wait"]) - d
	if lead.moving:
		if far > LOST: lead.stop()
		return
	if far > LOST / 2 and float(p["wait"]) > -12.0: return         # they close up first, but nobody waits for ever
	if map.hex_dist(lead.hex, goal) > 1:
		if float(p["wait"]) > 0.0: return
		if not _send(lead, goal, 1, def): _next(p)                 # something stands in the way: on to the next point
		return
	if float(p["wait"]) > 0.0: return
	if not p.get("there", false):
		p["there"] = true
		var ps: Array = def.get("pause", [1.0, 3.0])
		p["wait"] = float((def.get("long", {}) as Dictionary).get(str(int(p["i"])), randf_range(float(ps[0]), float(ps[1]))))
		return
	_next(p)

func _next(p: Dictionary) -> void:
	p["there"] = false
	var n: int = (p["def"]["route"] as Array).size()
	if n < 2: return
	var i := int(p["i"]) + int(p["step"])
	if p["def"].get("back", false):
		if i < 0 or i >= n:
			p["step"] = -int(p["step"])
			i = int(p["i"]) + int(p["step"])
	p["i"] = posmod(i, n)

func _send(a, to: Vector2i, near: int, def: Dictionary) -> bool:
	var path: Array = map.find_path(a.hex, to, a, near)
	if path.is_empty(): return false
	a.speed = float(def.get("speed", 1.5))
	a.walk(path)
	return true

func _call(p: Dictionary, lead, d: float) -> void:
	## One hears them before one sees them.
	var lines: Array = p["def"].get("calls", [])
	if lines.is_empty(): return
	p["call"] = float(p["call"]) - d
	if float(p["call"]) > 0.0: return
	p["call"] = randf_range(14.0, 30.0)
	var hush: Array = p["def"].get("heard", [])
	if not hush.is_empty() and randf() < 0.45:
		for b in map.actors:
			if b.dead or b == map.player or b.hostile_now or b.c.get("companion", false) or p["who"].has(b) or b.rest == "lie" or String(b.c.get("ai", "")) != "civilian": continue
			if map.hex_dist(b.hex, lead.hex) <= 9 and map.hex_dist(b.hex, map.player.hex) <= 16:
				b.bark(String(hush[randi() % hush.size()]))
				return
	var all: Array = p["who"]
	var a = all[randi() % all.size()]
	if map.hex_dist(a.hex, map.player.hex) <= 18: a.bark(String(lines[randi() % lines.size()]))
