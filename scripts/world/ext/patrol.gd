extends Node
## Map extension "patrol": groups that really walk their rounds, be they guards or robbers. They see and hear like everybody else
## (MapView._explore_ai), so a round that comes past is something one has to wait for, hide from or fight.
##   map "patrols": [{"id", "who": [actor ids, the first one leads], "route": [[x, y], ..], "back": true (to and fro instead of round and round),
##                    "pause": [s, s] how long they stand at a point of the route (1, 3), "long": {"<index>": s} where they stand longer,
##                    "speed": metres per second (1.5), "if": condition (otherwise they go home and stay there), "calls": [lines one hears from them],
##                    "heard": [lines of the people they come past],
##                    "shift": true (only those walk whose day in data/daily.json says "round" just now: the others sit, eat and sleep),
##                    "lamp": true (after dark the one who leads carries a burning lamp),
##                    "hours": [lines with {hour} in them, called out when the clock strikes],
##                    "halt": {"say": [lines], "dist": hexes (5), "if": condition}: they stop for a moment for whoever they meet at night}]
##   an actor with "patrol": [[x, y], ..] walks that round alone (the crossings of generated places, scripts/systems/dungen.gd)
## Who leads is whoever of them is still alive. They keep together: nobody walks on while one of them is far behind.
const Flash = preload("res://scripts/world/ext/flashlight.gd")
const BEAM := 7.0                       # metres the lamp of a round reaches
const FAR := 70                         # hexes from the player beyond which nobody is seen walking
const WORDS := ["Twelve", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten", "Eleven"]
const TICK := 0.35
const GAP := 2                          # hexes the others stay behind the leader
const LOST := 9                         # hexes from which the leader waits for the last one
var map
var list: Array = []                    # {def, who: [Actor], i, step, wait, on, call, hour, met, lamp: {who, root, cone, ang, reach}}
var _t := 0.0

func attach(m) -> void:
	map = m
	var defs: Array = (map.def.get("patrols", []) as Array).duplicate()
	for ad in map.def.get("actors", []):
		if ad.get("patrol") is Array and (ad["patrol"] as Array).size() > 1 and ad.has("id"):
			defs.append({"id": "own_" + String(ad["id"]), "who": [ad["id"]], "route": ad["patrol"], "pause": [1.5, 6.0], "speed": 1.3})
	for d in defs:
		list.append({"def": d, "who": [], "i": -1, "step": 1, "wait": randf_range(0.0, 2.0), "on": true, "call": randf_range(4.0, 12.0), "hour": _hour(), "met": -9999.0, "fresh": true})
	set_process(not list.is_empty())

static func _hour() -> int: return int(G.state["time"]) / 60

func _gather(p: Dictionary) -> Array:
	var out: Array = []
	for n in p["def"]["who"]:
		var a = map.actor_by_id(String(n))
		if a != null and is_instance_valid(a) and not a.dead and not a.c.get("defeated", false) and not a.c.get("companion", false) \
			and (not p["def"].get("shift", false) or a.has_meta("round")): out.append(a)
	p["who"] = out
	return out

func _process(dt: float) -> void:
	for p in list:
		if p.has("lamp"): _shine(p, dt)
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

func _somewhere(p: Dictionary, who: Array) -> void:
	## They have been walking for hours when the player comes: they are at some point of their round, out of sight.
	var r: Array = p["def"]["route"]
	var k := randi() % r.size()
	for n in r.size():
		var i := (k + n) % r.size()
		var at := Vector2i(int(r[i][0]), int(r[i][1]))
		var far: int = map.hex_dist(at, map.player.hex)
		if far < 16 or (far < 34 and map.los(at, map.player.hex)): continue
		for a in who:
			if map.hex_dist(a.hex, map.player.hex) < 24 and map.los(a.hex, map.player.hex): return      # seen already
		for a in who: a.teleport(map.free_hex_near(at))
		p["i"] = i
		return

func _walk(p: Dictionary, d: float) -> void:
	var def: Dictionary = p["def"]
	var who := _gather(p)
	_lamp(p, who)
	if who.is_empty(): return
	if map.hex_dist(who[0].hex, map.player.hex) > FAR: return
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
	if not def.has("route"):                               # who walks by their own plan (data/daily.json "guard"): only the lamp and the voice are ours
		_call(p, who[0], d)
		_meet(p, who[0])
		return
	var r: Array = def["route"]
	if p["fresh"]:
		p["fresh"] = false
		if def.get("shift", false) or String(def["id"]).begins_with("own_"): _somewhere(p, who)
	if int(p["i"]) < 0: p["i"] = _near(p, lead.hex)
	var goal := Vector2i(int(r[int(p["i"])][0]), int(r[int(p["i"])][1]))
	var far := 0
	for k in range(1, who.size()):
		var a = who[k]
		var q: int = map.hex_dist(a.hex, lead.hex)
		far = maxi(far, q)
		if q > GAP + k / 2 and not a.moving: _send(a, lead.hex, GAP, def)
	_call(p, lead, d)
	_meet(p, lead)
	p["wait"] = float(p["wait"]) - d
	if lead.moving:
		if far > LOST: lead.stop()
		return
	if far > LOST / 2 and float(p["wait"]) > -12.0: return         # they close up first, but nobody waits for ever
	if map.hex_dist(lead.hex, goal) > 1:
		if float(p["wait"]) > 0.0: return
		if _send(lead, goal, 1, def): p["lost"] = 0
		else:
			_next(p)                                           # something stands in the way: on to the next point
			p["lost"] = int(p.get("lost", 0)) + 1
			if int(p["lost"]) > r.size():                      # no way to any of them: behind their own locked front door, to which they have the key
				p["lost"] = 0
				_somewhere(p, who)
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
	var struck: Array = p["def"].get("hours", [])
	if not struck.is_empty() and _hour() != int(p["hour"]):
		p["hour"] = _hour()
		if map.hex_dist(lead.hex, map.player.hex) <= 26:
			lead.bark(String(struck[randi() % struck.size()]).replace("{hour}", WORDS[_hour() % 12]))
			p["call"] = maxf(float(p["call"]), 8.0)
			return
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

func _meet(p: Dictionary, lead) -> void:
	## Somebody on the street at this hour: they stop, turn the lamp on the face, say their line, and walk on.
	if not p["def"].has("halt") or map.player.sneaking: return
	var h: Dictionary = p["def"]["halt"]
	var now := float(G.state["time"])
	if now - float(p["met"]) < 300.0 or lead.hostile_now or not bool(G.eval(h.get("if", "night()"))): return
	if map.hex_dist(lead.hex, map.player.hex) > int(h.get("dist", 5)) or not map.los(lead.hex, map.player.hex): return
	p["met"] = now
	lead.stop()
	for a in p["who"]: a.face_hex(map.player.hex)
	var say: Array = h["say"]
	lead.bark(String(say[randi() % say.size()]))
	p["wait"] = 3.5
	p["call"] = maxf(float(p["call"]), 9.0)

# ---------------------------------------------------------------- the lamp they carry
func _lamp(p: Dictionary, who: Array) -> void:
	var want = who[0] if p["def"].get("lamp", false) and not who.is_empty() and map.darkness() >= Flash.DARK_FROM else null
	var L: Dictionary = p.get("lamp", {})
	if not L.is_empty() and L["who"] == want: return
	if not L.is_empty():
		if is_instance_valid(L["who"]): L["who"].show_lamp(false)
		L["root"].queue_free()
		p.erase("lamp")
	if want == null: return
	var root := Node2D.new()
	root.scale = Vector2(1.0, 0.5)
	var c := PointLight2D.new()
	c.texture = Flash._texture()
	c.color = Color(1.0, 0.86, 0.6)
	c.blend_mode = Light2D.BLEND_MODE_ADD
	root.add_child(c)
	map.add_child(root)
	want.show_lamp(true)
	p["lamp"] = {"who": want, "root": root, "cone": c, "ang": want.facing * PI / 4.0, "reach": BEAM, "t": 0.0}

func _shine(p: Dictionary, dt: float) -> void:
	var L: Dictionary = p["lamp"]
	var a = L["who"]
	if not is_instance_valid(a) or a.dead: return          # (_lamp takes it away)
	L["ang"] = lerp_angle(float(L["ang"]), a.facing * PI / 4.0, clampf(dt * 6.0, 0.0, 1.0))
	L["t"] = float(L["t"]) - dt
	if float(L["t"]) <= 0.0:
		L["t"] = 0.25
		var from: Vector2 = MapView.hex_center(a.hex)
		var k := 0.5
		while k < BEAM:
			var q: Vector2 = from + Vector2.from_angle(float(L["ang"])) * k
			if map.is_opaque(Vector2i(floori(q.x), floori(q.y))): break
			k += 0.5
		L["reach"] = minf(BEAM, k + 1.0)
	var c: PointLight2D = L["cone"]
	c.energy = 1.25 * clampf((float(map.darkness()) - 3.0) / 9.0, 0.0, 1.0)
	c.rotation = float(L["ang"]) + PI / 4.0
	c.texture_scale = maxf(float(L["reach"]), 1.5) * Flash.PXM / (Flash.TEX / 2.0)
	L["root"].position = a.position + Vector2(0, -20.0)
