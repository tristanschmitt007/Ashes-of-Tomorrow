extends Node
## Map extension "small": small animals on the ground that nobody fights. Reach it with G.mapview.ext["small"].
## (Birds: ext/critters.gd. Deer and wolves, which are people of the map: ext/wildlife.gd.)
##
## Pictures assets/critters/<kind>.webp + manifest.json from tools/art_critters.py: 8 directions x 24 pictures, one set for each of
## hare, fox, cat, dog, hen, and the rat. They are laid out over the outdoor map when it is entered (the same ones all day: seed = map + day):
##  * hares where things grow, away from people: they graze, sit up, hop a little and bolt in zigzag leaps when somebody comes near;
##  * a fox or two, nearly always between dusk and dawn: trots past, stops and looks, and is gone for good once it has run;
##  * where at least six people live: hens that peck about on open ground and go indoors at night, cats that sit, lie and wander,
##    and a farm dog that comes to have a look at you, follows for a bit and barks when something hostile is near;
##  * rats: after dark in towns and ruins, and at any hour below ground where it drips (sewers, caves, mines, the metro). They sit along
##    walls, and one that has run off to a wall is often gone. (The ones as big as a dog are people of the map, as ever.)
##  * cats without a home in dead cities, which are as shy as hares.
## A map can say "small": false, or "small": {"hare": n, "fox": n, "cat": n, "dog": n, "hen": flocks, "at": {"hen": [[x, y], ...]}}.
## A click on a dog, a cat or a hen walks up and strokes it. Nothing of this is saved and nothing of it is worth anything.
## Public: animals, spawn(kind, tile, tame, home), scare(hex, radius), near(hex, radius), click(), hover_info().

const TICK := 0.15
const NEAR := 500.0                    # pixels beyond the picture: an animal there gets a node and lives
const FAR := 1100.0
# walk, run: tiles a second. stride, leap: tiles one round of walking or running pictures covers. shy: how near is too near.
const KINDS := {
	"hare": {"name": "Brown Hare", "shy": 1.0, "walk": 1.1, "run": 8.6, "stride": 0.62, "leap": 2.3, "shadow": 15.0, "size": 1.0},
	"fox": {"name": "Fox", "shy": 1.5, "walk": 1.55, "run": 7.2, "stride": 0.95, "leap": 2.0, "shadow": 23.0, "size": 1.0},
	"cat": {"name": "Cat", "shy": 0.9, "walk": 0.9, "run": 6.0, "stride": 0.62, "leap": 1.35, "shadow": 15.0, "size": 1.0},
	"dog": {"name": "Farm Dog", "shy": 1.0, "walk": 1.35, "run": 5.4, "stride": 0.98, "leap": 1.9, "shadow": 23.0, "size": 1.0},
	"rat": {"name": "Rat", "shy": 0.72, "walk": 0.8, "run": 4.8, "stride": 0.26, "leap": 0.36, "shadow": 6.0, "size": 1.0},
	"hen": {"name": "Hen", "shy": 0.3, "walk": 0.5, "run": 2.9, "stride": 0.36, "leap": 0.62, "shadow": 11.0, "size": 1.0}}
# hares on 3000 tiles, chance of a fox, cats without a home on 9000 tiles
const BIOMES := {"plains": [1.0, 0.5, 0.0], "orchard": [1.0, 0.5, 0.0], "forest": [0.55, 0.75, 0.0], "heath": [0.9, 0.5, 0.0], "overgrown": [0.7, 0.6, 0.3], "wasteland": [0.3, 0.25, 0.0],
	"coast": [0.35, 0.2, 0.0], "swamp": [0.3, 0.3, 0.0], "mountains": [0.3, 0.35, 0.0], "snowfield": [0.25, 0.4, 0.0], "ruins": [0.12, 0.5, 1.0]}
const ALARM := {"run": 7.5, "walk": 4.8, "sneak": 1.7}
const STROKE := {
	"dog": ["The dog leans its whole weight against your leg. For a moment nothing else is the matter.", "You scratch the dog behind the ears. One hind leg starts to run on its own.", "The dog smells where you have been, all of it, and forgives you.", "The dog brings you a stick, thinks better of it, and keeps the stick."],
	"cat": ["The cat allows it. Three strokes, no more, then it remembers who it is.", "The cat pushes its head into your palm. It has done this to everybody in town and it works every time.", "You hold out a hand. The cat looks at the hand, then at you, then at something much more interesting behind you.", "It purrs. You had forgotten that sound."],
	"hen": ["The hen regards you with one eye, then turns round and checks with the other.", "The hen does not wish to be stroked. The hen wishes to know whether you have corn.", "Warm, light, and annoyed. You put it down again."]}

static var ambient := true             # false in automated runs (scripts/main.gd)
static var _man: Dictionary = {}
static var _shade: Texture2D

var map
var animals: Array = []
var rng := RandomNumberGenerator.new()
var settled := false
var below := false                     # a map under the ground: rats and nothing else
var _roofed: PackedByteArray = PackedByteArray()
var _now := 0.0
var _t := 0.0
var _noise_at := 0.0                   # when the next animal may make itself heard
var hover = null                       # the animal under the mouse

class Animal:
	var kind := ""
	var tame := false
	var home := Vector2.ZERO
	var p := Vector2.ZERO              # tiles
	var face := 0
	var mode := "stand"                # stand, low (nose down), sit, lie, walk, run, gone
	var until := 0.0
	var ph := 0.0                      # where in the round of pictures
	var pose := 0
	var pose_at := 0.0
	var way: Array = []                # points still to go to
	var legs := 0                      # how many more zigzags
	var from := Vector2.ZERO           # what it runs from
	var alert := 0.0                   # has seen somebody and looks, until then
	var met := -100.0                  # when a dog last went to see the player
	var follow := 0.0
	var once := false                  # does not come back once it is out of sight
	var node: Node2D
	var spr: Sprite2D
	var shade: Sprite2D

# ================================================================ set-up
func attach(m) -> void:
	map = m
	if _man.is_empty(): _man = DB.read_json("res://assets/critters/manifest.json", {})
	below = not map.def.get("outdoor", true)
	if not _man.has("hare") or (below and not _rats_below()):
		set_process(false)
		return
	rng.seed = hash("%s:%d:small" % [String(map.id), G.day()])
	_mark_roofs()
	map.combat.started.connect(func(): scare(map.player.hex, 26))
	if ambient: populate()

static func dark() -> bool:
	return G.hour() >= 20 or G.hour() < 5

static func awake_now(kind: String) -> bool:
	## Hens go indoors at night, foxes keep to the dusk, the night and the dawn.
	var h := G.hour()
	if kind == "hen": return h >= 5 and h < 20
	if kind == "fox": return h >= 18 or h < 8
	if kind == "rat": return G.mapview == null or G.mapview.ext.has("small") and G.mapview.ext["small"].below or h >= 20 or h < 6
	return true

func _rats_below() -> bool:
	return String(map.def.get("amb", "")) == "cave_drips" or String(map.def.get("theme", "")) in ["cave", "mine", "crypt", "metro", "sewer"] or map.def.get("small", null) is Dictionary

func _mark_roofs() -> void:
	_roofed.resize(int(map.w) * int(map.h))
	_roofed.fill(0)
	if below: return
	for z in map.zones:
		var zd: Dictionary = z["def"]
		if String(zd.get("roof", "")) == "" and not (zd.get("indoor", false) is bool and zd.get("indoor", false) == true): continue
		var r: Rect2i = z["rect"]
		for y in range(maxi(0, r.position.y), mini(map.h, r.end.y)):
			for x in range(maxi(0, r.position.x), mini(map.w, r.end.x)): _roofed[y * map.w + x] = 1

func _open(t: Vector2i) -> bool:
	## Ground to stand on: under the sky, nothing in the way, no water.
	return map.inside(t) and not map.is_blocked(t) and _roofed[map.ti(t)] == 0 and not map.is_water(t)

func _soil(t: Vector2i) -> bool:
	var px = map.ext.get("pathing")
	return px == null or (bool(px.floor_at(t).get("soil", false)) and not bool(px.floor_at(t).get("road", false)))

func _tile(p: Vector2) -> Vector2i: return Vector2i(floori(p.x), floori(p.y))

func _clear(a: Vector2, b: Vector2) -> bool:
	## Can one run straight from a to b?
	var n := maxi(1, ceili(a.distance_to(b) / 0.35))
	for i in range(1, n + 1):
		if not _open(_tile(a.lerp(b, float(i) / n))): return false
	return true

func folk() -> Array:
	## Where people are who live here.
	var out: Array = []
	for a in map.actors:
		if a.dead or a.hostile_now or a == map.player or a.c.get("companion", false) or String(a.c.get("wild", "")) != "": continue
		if "animal" in a.c.get("tags", []) or "robot" in a.c.get("tags", []): continue
		out.append(a.hex)
	return out

func plan() -> Dictionary:
	## How many of each kind this map gets: {kind: n}, hens counted in flocks.
	var d = map.def.get("small", null)
	if d is bool: return {}
	var region := String(map.def.get("region", ""))
	if region == "silent_district" and not (d is Dictionary): return {}
	var b: Array = BIOMES.get(String(map.def.get("biome", DB.regions.get(region, {}).get("biome", ""))), [0.0, 0.0, 0.0])
	var area: float = float(map.w) * map.h
	if below:
		var free := 0
		for i in map.blocked.size(): free += 1 if map.blocked[i] == 0 and String(map.floor_type[i]) != "" else 0
		var o := {"rat": clampi(roundi(free / 260.0), 2, 9)}
		if d is Dictionary: for k in KINDS: if d.has(k): o[k] = int(d[k])
		return o
	var n := folk().size()
	settled = n >= 6
	var out := {"hare": clampi(roundi(area / 3000.0 * b[0] * (0.4 if settled else 1.0) + rng.randf() * 0.7), 0, 16), "fox": 0, "cat": 0, "dog": 0, "hen": 0, "rat": 0}
	for i in clampi(ceili(area / 16000.0), 1, 3):
		if rng.randf() < b[1]: out["fox"] = int(out["fox"]) + 1
	if settled or b[2] > 0.0: out["rat"] = clampi(roundi(area / 4500.0), 2, 9)
	if settled:
		out["hen"] = clampi(roundi(n / 14.0 + 0.4), 1, 3)
		out["cat"] = clampi(roundi(n / 9.0), 1, 4)
		out["dog"] = clampi(roundi(n / 20.0 + 0.2), 0, 2)
	elif b[2] > 0.0: out["cat"] = clampi(roundi(area / 9000.0 * b[2]), 1, 4)
	if d is Dictionary:
		for k in KINDS: if d.has(k): out[k] = int(d[k])
	return out

func populate() -> void:
	var pl := plan()
	if pl.is_empty(): return
	var people := folk()
	var close := people.filter(func(f): return people.filter(func(g): return map.hex_dist(f, g) < 20).size() >= 3)      # not the hermit out on the heath
	if close.size() * 2 < people.size(): close = people
	var d = map.def.get("small", null)
	var fixed: Dictionary = d.get("at", {}) if d is Dictionary else {}
	for kind in KINDS:
		if not _man.has(kind): continue
		for i in int(pl.get(kind, 0)):
			var tame: bool = settled and kind in ["cat", "dog", "hen"]
			var at := Vector2i(-1, -1)
			var fx: Array = fixed.get(kind, [])
			if i < fx.size(): at = Vector2i(int(fx[i][0]), int(fx[i][1]))
			elif tame: at = _by_people(close, kind)
			elif kind == "rat": at = _by_a_wall()
			else: at = _in_the_open(people, kind)
			if at.x < 0: continue
			if kind == "hen":
				for j in rng.randi_range(3, 6): spawn("hen", _tile(_about(Vector2(at) + Vector2(0.5, 0.5), 2.6)), tame, Vector2(at) + Vector2(0.5, 0.5))
			else:
				spawn(kind, at, tame)
				if kind == "rat" or (kind == "hare" and rng.randf() < 0.25): spawn(kind, _tile(_about(Vector2(at) + Vector2(0.5, 0.5), 2.5)), false)

func _in_the_open(people: Array, kind: String) -> Vector2i:
	for i in 50:
		var t := Vector2i(rng.randi_range(4, map.w - 5), rng.randi_range(4, map.h - 5))
		if not _open(t) or map.occ.has(t) or (kind == "hare" and not _soil(t)): continue
		if map.player != null and map.hex_dist(t, map.player.hex) < 11: continue
		var ok := true
		for f in people:
			if map.hex_dist(t, f) < (16 if kind == "hare" else 9): ok = false; break
		if ok: return t
	return Vector2i(-1, -1)

func _by_a_wall() -> Vector2i:
	## Below ground along any wall, outdoors round the houses.
	var houses: Array = [] if below else map.zones.filter(func(z): return String(z["def"].get("roof", "")) != "").map(func(z): return z["rect"])
	if houses.is_empty() and not below: return Vector2i(-1, -1)
	for i in 60:
		var t := Vector2i(rng.randi_range(2, map.w - 3), rng.randi_range(2, map.h - 3))
		if not below:
			var h: Rect2i = (houses[rng.randi_range(0, houses.size() - 1)] as Rect2i).grow(3)
			t = Vector2i(rng.randi_range(h.position.x, h.end.x), rng.randi_range(h.position.y, h.end.y))
		if _open(t) and _wall_at(t) and String(map.floor_type[map.ti(t)]) != "" and map.hex_dist(t, map.player.hex) >= 9: return t
	return Vector2i(-1, -1)

func _wall_at(t: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if map.inside(t + d) and map.is_blocked(t + d) and not map.is_water(t + d): return true
	return false

func _by_people(people: Array, kind: String) -> Vector2i:
	## A place near somebody's door, with room round it. Hens want earth under their feet.
	var r := 13 if kind == "hen" else 9
	for i in 200:
		var f: Vector2i = people[rng.randi_range(0, people.size() - 1)]
		var t := f + Vector2i(rng.randi_range(-r, r), rng.randi_range(-r, r))
		if not _open(t) or map.occ.has(t): continue
		if kind == "hen":
			if not _soil(t): continue
			var free := 0
			for y in range(-2, 3):
				for x in range(-2, 3): free += 1 if _open(t + Vector2i(x, y)) and _soil(t + Vector2i(x, y)) else 0
			if free < 15: continue
		var near := false
		for a in animals:
			if a.kind in ["hen", kind] and a.p.distance_to(Vector2(t)) < 14.0: near = true; break
		if not near: return t
	return Vector2i(-1, -1)

func _about(c: Vector2, r: float, line := false) -> Vector2:
	## A free place within r of c (line: that one can reach straight from c).
	for i in 16:
		var q := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		if _open(_tile(q)) and not map.occ.has(_tile(q)) and (not line or _clear(c, q)): return q
	return c

func spawn(kind: String, at: Vector2i, tame := false, home := Vector2(-1, -1)) -> Animal:
	var a := Animal.new()
	a.kind = kind
	a.tame = tame
	a.p = Vector2(at) + Vector2(rng.randf_range(0.3, 0.7), rng.randf_range(0.3, 0.7))
	a.home = home if home.x >= 0.0 else a.p
	a.face = rng.randi() % 8
	a.ph = rng.randf()
	a.once = kind == "fox"
	a.mode = "sit" if kind == "cat" else ("lie" if kind == "dog" else "stand")
	a.until = _now + rng.randf_range(0.5, 6.0)
	animals.append(a)
	return a

# ================================================================ pictures
func _make(a: Animal) -> void:
	var me: Dictionary = _man[a.kind]
	a.node = Node2D.new()
	a.spr = Sprite2D.new()
	a.spr.texture = DB.tex("critters/%s.png" % a.kind)
	var k := float(a.spr.texture.get_width()) / float(me["cols"]) / float(me["frame"])      # (half the size with the low texture option)
	a.spr.centered = false
	a.spr.region_enabled = true
	a.spr.scale = Vector2.ONE * float(KINDS[a.kind]["size"]) / k
	a.spr.offset = -Vector2(float(me["anchor"][0]), float(me["anchor"][1])) * k
	a.spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	a.node.add_child(a.spr)
	a.shade = Sprite2D.new()
	a.shade.texture = _shade_tex()
	a.shade.z_index = -6
	var q := float(KINDS[a.kind]["shadow"])
	a.shade.scale = Vector2(q / 32.0, q / 64.0)
	map._ysort.add_child(a.node)
	map.add_child(a.shade)
	_show(a)

static func _shade_tex() -> Texture2D:
	if _shade == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_shade = t
	return _shade

func _unmake(a: Animal) -> void:
	if a.node != null and is_instance_valid(a.node): a.node.queue_free()
	if a.shade != null and is_instance_valid(a.shade): a.shade.queue_free()
	a.node = null
	a.spr = null
	a.shade = null
	if hover == a: hover = null

func column(a: Animal) -> int:
	var an: Dictionary = _man[a.kind]["anims"]
	var c: Array = an[a.mode if an.has(a.mode) else "stand"]
	match a.mode:
		"walk", "run": return int(c[0]) + int(a.ph * float(c[1])) % int(c[1])
		"low":
			if a.kind == "hen":                            # a peck or three, then the head comes up
				var u := fposmod(a.ph, 1.0)
				if u > 0.62: return int(an["stand"][0]) + a.pose % int(an["stand"][1])
				return int(c[0]) + [2, 0, 1, 0, 1, 2][int(u / 0.62 * 5.99)]
			return int(c[0]) + int(a.ph * 6.0) % int(c[1])
		"lie": return int(c[0])
	return int(c[0]) + a.pose % int(c[1])

func _show(a: Animal) -> void:
	var fr := float(a.spr.texture.get_width()) / float(_man[a.kind]["cols"])
	a.spr.region_rect = Rect2(column(a) * fr, a.face * fr, fr, fr)
	var g: Vector2 = map.w2s(a.p.x, a.p.y)
	a.node.position = g
	a.shade.position = g

# ================================================================ tick
func _process(dt: float) -> void:
	if map == null or map.player == null or map.paused: return
	_now += dt
	_t += dt
	if _t >= TICK:
		_t = 0.0
		tick()
	for a in animals:
		if a.node == null: continue
		_move(a, dt)
		_show(a)

func tick() -> void:
	var v: Rect2 = map.stream.view_rect()
	var i := animals.size() - 1
	while i >= 0:
		var a: Animal = animals[i]
		var g: Vector2 = map.w2s(a.p.x, a.p.y)
		if a.node == null:
			if v.grow(NEAR).has_point(g) and awake_now(a.kind): _make(a)
		elif a.mode == "gone" or (a.once and a.from != Vector2.ZERO and not v.grow(120.0).has_point(g)):
			_unmake(a)
			animals.remove_at(i)
		elif not v.grow(FAR).has_point(g) or (not awake_now(a.kind) and not v.grow(80.0).has_point(g)): _unmake(a)
		else: _watch(a)
		i -= 1
	_hover()

func _reach(o, a: Animal) -> float:
	## How near this one may come, in tiles.
	if o == map.player:
		var px = map.ext.get("pathing")
		var gait := String(px.gait()) if px != null else ("sneak" if o.sneaking else "walk")
		if a.tame: return (1.9 if gait == "run" else 1.15) if o.moving else 0.0
		return float(ALARM.get(gait, 4.8)) * (1.0 if o.moving else 0.42)
	if a.tame: return 3.5 if o.hostile_now else (0.95 if o.moving else 0.0)
	return (6.5 if o.hostile_now else 4.0) if o.moving else 2.0

func _watch(a: Animal) -> void:
	if a.mode == "run": return
	var shy := float(KINDS[a.kind]["shy"]) if not a.tame else 1.0
	for o in map.actors:
		if o.dead or not o.visible and o != map.player: continue
		var q: Vector2 = map.hex_center(o.hex)
		var d := q.distance_to(a.p)
		if d > 14.0: continue
		var r := _reach(o, a) * shy
		if a.tame and a.kind == "dog" and not o.hostile_now: continue                    # a dog lets people pass and only makes way (see _move)
		if r <= 0.0 or d > r * (1.5 if not a.tame else 1.0): continue
		if d > r and a.kind == "rat": continue
		if d > r:                                                            # it has noticed: it stops and looks
			if a.alert < _now and a.mode != "sit":
				a.way.clear()
				a.mode = "sit" if a.kind == "hare" and rng.randf() < 0.4 else "stand"
				a.pose = 0
				_look_at(a, q)
				a.alert = _now + rng.randf_range(1.2, 3.0)
				a.until = a.alert
			continue
		bolt(a, q, 1 if a.tame else (3 if a.kind != "hare" else rng.randi_range(3, 5)))
		return
	if a.kind == "dog" and a.tame: _dog(a)

func _look_at(a: Animal, q: Vector2) -> void:
	if q.distance_to(a.p) > 0.05: a.face = posmod(roundi((q - a.p).angle() / (PI / 4.0)), 8)

func bolt(a: Animal, from: Vector2, legs := 3) -> void:
	## Runs off, away from `from`, in as many straight pieces as `legs`.
	if a.mode != "run" and a.kind == "hen": _say("hen_alarm", a, -9.0)
	a.from = from
	a.legs = legs
	a.follow = 0.0
	a.way.clear()
	_next_leg(a)

func _next_leg(a: Animal) -> void:
	a.legs -= 1
	var away := (a.p - a.from).angle() if a.p.distance_to(a.from) > 0.05 else rng.randf() * TAU
	var far: float = {"hen": 2.6, "cat": 5.5 if a.tame else 8.0, "dog": 6.0, "rat": 3.4}.get(a.kind, 7.5)
	var turn := (0.55 if a.legs % 2 == 0 else -0.55) if a.kind == "hare" else rng.randf_range(-0.3, 0.3)
	for i in 22:
		var q := a.p + Vector2.from_angle(away + turn + rng.randf_range(-0.12, 0.12) * (1.0 + i)) * far * rng.randf_range(0.75, 1.2) * (1.0 - i * 0.03)
		if map.occ.has(_tile(q)) or not _clear(a.p, q): continue
		a.way = [q]
		a.mode = "run"
		return
	a.mode = "stand"                                       # cornered
	a.legs = 0
	a.until = _now + 1.0

func scare(from: Vector2i, radius := 26) -> void:
	## A shot, an explosion, the start of a fight.
	var c: Vector2 = map.hex_center(from)
	for a in animals:
		if a.node == null or a.p.distance_to(c) > radius: continue
		bolt(a, c, 4)

func near(hx: Vector2i, r: float) -> Array:
	var c: Vector2 = map.hex_center(hx)
	return animals.filter(func(a): return a.p.distance_to(c) <= r)

# ================================================================ one animal
func _move(a: Animal, dt: float) -> void:
	if _now >= a.pose_at and a.mode in ["stand", "sit"] and _now > a.alert:
		a.pose = rng.randi() % 4 if rng.randf() < 0.7 else 0
		a.pose_at = _now + rng.randf_range(0.9, 3.6)
	match a.mode:
		"walk", "run":
			if a.way.is_empty(): _arrive(a); return
			var k: Dictionary = KINDS[a.kind]
			var run := a.mode == "run"
			var sp := float(k["run" if run else "walk"]) * (0.9 if not run or a.legs > 0 or a.p.distance_to(a.way[0]) > 1.2 else 0.6)
			var to: Vector2 = a.way[0]
			var left := a.p.distance_to(to)
			var go := minf(left, sp * dt)
			var nx := a.p + (to - a.p).normalized() * go
			var t := _tile(nx)
			if t != _tile(a.p) and (not _open(t) or (map.occ.has(t) and not run)):      # somebody has stepped in the way
				a.way.clear()
				_arrive(a)
				return
			_turn(a, to - a.p, dt)
			a.p = nx
			a.ph = fposmod(a.ph + go / float(k["leap" if run else "stride"]), 1.0)
			if left - go < 0.02:
				a.way.pop_front()
				if a.way.is_empty(): _arrive(a)
		"low":
			a.ph = fposmod(a.ph + dt * (0.55 if a.kind == "hen" else 0.3), 1.0)
			if _now >= a.until: _choose(a)
		"gone": pass
		_:
			if a.kind in ["dog", "cat"] and a.tame and a.mode == "stand" and map.occ.has(_tile(a.p)) and a.alert < _now: _wander(a, 2.0, a.p)
			elif _now >= a.until: _choose(a)

func _turn(a: Animal, v: Vector2, _dt: float) -> void:
	if v.length() < 0.001: return
	if absf(angle_difference(float(a.face) * PI / 4.0, v.angle())) > PI / 8.0 + 0.06: a.face = posmod(roundi(v.angle() / (PI / 4.0)), 8)

func _arrive(a: Animal) -> void:
	var ran := a.mode == "run"
	if ran and a.legs > 0:
		_next_leg(a)
		if a.mode == "run": return
	a.mode = "stand"
	a.ph = rng.randf()
	a.pose = 0
	a.until = _now + rng.randf_range(0.6, 2.5)
	if ran and a.kind == "rat" and _wall_at(_tile(a.p)) and rng.randf() < 0.6:      # a hole nobody had seen
		a.mode = "gone"
		return
	if ran:
		if not a.tame: a.home = a.p
		if a.kind == "hare" and rng.randf() < 0.6: a.mode = "sit"
		if a.kind != "hen":
			_look_at(a, a.from)
			a.until = _now + rng.randf_range(2.0, 5.0)
			a.alert = _now + 1.5

func _wander(a: Animal, r: float, c: Vector2) -> bool:
	for i in 10:
		var q := c + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.35, 1.0)
		if q.distance_to(a.p) < 0.4 or map.occ.has(_tile(q)) or not _clear(a.p, q): continue
		a.way = [q]
		a.mode = "walk"
		return true
	return false

func _rest(a: Animal, mode: String, lo: float, hi: float) -> void:
	a.mode = mode
	a.pose = 0
	a.until = _now + rng.randf_range(lo, hi)

func _choose(a: Animal) -> void:
	## What next?
	var r := rng.randf()
	match a.kind:
		"hare":
			if r < 0.5: _rest(a, "low", 2.5, 8.0)
			elif r < 0.68: _rest(a, "sit", 2.0, 7.0)
			elif r < 0.76: _rest(a, "lie", 6.0, 20.0)
			elif r < 0.92:
				if not _wander(a, 2.4, a.p if a.p.distance_to(a.home) < 6.0 else a.home): _rest(a, "low", 1.0, 3.0)
			else: _rest(a, "stand", 1.5, 4.0)
		"fox":
			if r < 0.62:
				if not _wander(a, 11.0, a.p): _wander(a, 4.0, a.p)
				if a.mode != "walk": _rest(a, "stand", 1.0, 2.0)
			elif r < 0.84: _rest(a, "low", 1.5, 4.5)
			elif r < 0.9:
				_rest(a, "sit", 4.0, 9.0)
				if dark() and rng.randf() < 0.4: _say("fox_bark", a, -10.0)
			else: _rest(a, "stand", 1.2, 3.5)
		"rat":
			if r < 0.45: _rest(a, "low", 1.0, 5.0)
			elif r < 0.85:
				if not _wander(a, 2.6, a.p if a.p.distance_to(a.home) < 5.0 else a.home): _rest(a, "low", 1.0, 2.0)
			else: _rest(a, "stand", 0.6, 2.0)
			if r > 0.93: _say("rat_squeak", a, -15.0)
		"cat":
			if r < 0.34: _rest(a, "sit", 9.0, 34.0)
			elif r < 0.58: _rest(a, "lie", 15.0, 60.0)
			elif r < 0.9:
				if not _wander(a, 8.0, a.home if a.p.distance_to(a.home) > 7.0 else a.p): _rest(a, "sit", 4.0, 9.0)
			elif r < 0.94: _rest(a, "low", 1.5, 3.0)
			else: _rest(a, "stand", 1.0, 3.0)
		"dog":
			if r < (0.6 if dark() else 0.34): _rest(a, "lie", 14.0, 50.0)
			elif r < 0.66: _rest(a, "sit", 7.0, 20.0)
			elif r < 0.86:
				if not _wander(a, 7.0, a.home if a.p.distance_to(a.home) > 6.0 else a.p): _rest(a, "sit", 3.0, 6.0)
			elif r < 0.96: _rest(a, "low", 2.0, 5.0)
			else: _rest(a, "stand", 1.0, 3.0)
		"hen":
			if dark() or (r > 0.97 and a.tame): _rest(a, "sit" if not dark() else "lie", 12.0, 40.0)
			elif r < 0.6: _rest(a, "low", 1.4, 5.5)
			elif r < 0.9:
				if not _wander(a, 1.5, a.p if a.p.distance_to(a.home) < 3.2 else a.home): _rest(a, "low", 1.0, 3.0)
			else: _rest(a, "stand", 0.8, 2.6)
			if r > 0.78 and not dark(): _say("hen_cluck1" if rng.randf() < 0.5 else "hen_cluck2", a, -13.0)

func _dog(a: Animal) -> void:
	## The farm dog: barks at what is hostile, goes to see who is coming, trots along for a while.
	if _now < a.alert: return
	var foe = null
	for o in map.actors:
		if o.dead or not o.hostile_now: continue
		var d: float = map.hex_center(o.hex).distance_to(a.p)
		if d < 15.0 and (foe == null or d < map.hex_center(foe.hex).distance_to(a.p)): foe = o
	if foe != null:
		a.way.clear()
		_rest(a, "stand", 1.5, 3.0)
		_look_at(a, map.hex_center(foe.hex))
		a.alert = a.until
		_say("dog_bark", a, -7.0, true)
		return
	var me: Vector2 = map.hex_center(map.player.hex)
	var d := me.distance_to(a.p)
	if a.follow > _now:
		if d > 2.6 and a.way.is_empty(): _trot_to(a, me)
		elif d <= 2.0 and a.mode == "walk": a.way.clear(); _rest(a, "sit", 3.0, 6.0); _look_at(a, me)
		return
	if d < 7.5 and _now - a.met > 90.0 and not map.in_combat and _clear(a.p, me):
		a.met = _now
		a.follow = _now + rng.randf_range(9.0, 20.0)
		_say("dog_woof", a, -11.0)
		_trot_to(a, me)

func _trot_to(a: Animal, me: Vector2) -> void:
	var stop := me + (a.p - me).normalized() * 1.5
	if not _open(_tile(stop)) or map.occ.has(_tile(stop)) or not _clear(a.p, stop): return
	a.way = [stop]
	a.mode = "walk"

func _say(id: String, a: Animal, vol: float, now := false) -> void:
	if _now < _noise_at and not now: return
	var d: float = map.hex_center(map.player.hex).distance_to(a.p)
	if d > 30.0: return
	_noise_at = _now + rng.randf_range(2.5, 7.0)
	Audio.sfx(id, 0.07, vol - 0.5 * d - (5.0 if map.in_zone_indoor() else 0.0))

# ================================================================ the hand
func _hover() -> void:
	hover = null
	if map.in_combat or map.hover_actor != null: return
	var mp: Vector2 = map.mouse_world()
	var best := -1e9
	for a in animals:
		if a.node == null or not a.tame or a.mode == "run": continue
		var r := float(KINDS[a.kind]["shadow"])
		if Rect2(a.node.position - Vector2(r, r * 1.7), Vector2(r * 2.0, r * 2.0)).has_point(mp) and a.node.position.y > best:
			best = a.node.position.y
			hover = a

func hover_info() -> Dictionary:
	return {"name": KINDS[hover.kind]["name"], "kind": "prop"} if hover != null else {}

func click() -> bool:
	## Called by MapView._click() when no person and no thing is under the mouse.
	if hover == null or map.in_combat: return false
	var a: Animal = hover
	if a.kind in ["cat", "dog"]:                           # it waits for the hand
		a.way.clear()
		if a.mode != "lie": _rest(a, "sit", 6.0, 9.0)
		a.until = maxf(a.until, _now + 7.0)
	map._go(_tile(a.p), 1, func(): stroke(a))
	return true

func stroke(a: Animal) -> String:
	if not a in animals or map.hex_center(map.player.hex).distance_to(a.p) > 2.6: return ""
	map.player.face_hex(_tile(a.p))
	_look_at(a, map.hex_center(map.player.hex))
	a.until = _now + 4.0
	a.alert = _now + 2.0
	var l: Array = STROKE[a.kind]
	var s := String(l[rng.randi_range(0, l.size() - 1)])
	G.say(s)
	_say({"cat": "cat_purr", "dog": "dog_woof", "hen": "hen_cluck1"}[a.kind], a, -9.0, true)
	if a.kind == "dog": a.follow = _now + 20.0; a.met = _now
	return s
