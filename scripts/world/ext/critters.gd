extends Node
## Map extension "critters": small animals nobody fights. Reach it with G.mapview.ext["critters"].
##
## Birds (pictures assets/critters/<kind>.webp + manifest.json from tools/art_birds.py, 8 directions x 20 pictures):
##  * Flocks are laid out over the whole outdoor map when it is entered (the same ones all day: seed = map + day), by what the
##    place is: carrion crows in the west, hooded crows east of the Elbe, gulls on the coast and in the flooded west, pigeons
##    where people live and in the dead cities. None on glass, none in the Silent District. A map can say "birds": false or
##    "birds": {"kind": share, ..., "density": 1.0}. Only flocks near the picture have nodes.
##  * A flock sits on the ground (looks about, hops, pecks), on branches, lamps and wrecks (data/perches.json, tools/perches.py)
##    or wheels overhead. It goes up when somebody comes too near (a runner from further off than a sneaker), at a shot and at
##    an explosion, and settles somewhere else. Pigeons are used to people. Going up is loud: enemies near by hear it.
##  * Where something lies dead and nobody is about, crows come down after a while.
##  * At dusk the flocks on the ground leave, the ones in the trees stay and sleep. Little flies in heavy rain.
## Nothing of this is saved. Public: flocks, scare(hex, radius), spawn_flock(kind, tile, n, how), birds_near(hex, radius).

const Z := 58.8                        # pixels per metre of height
const TICK := 0.2
const NEAR := 700.0                    # pixels beyond the picture: a flock there gets its birds
const FAR := 1500.0                    # further away it loses them again
const KINDS := {
	"crow": {"shy": 1.0, "speed": 7.5, "flap": 11.0, "gang": [2, 5], "size": 0.86, "shadow": 6.5, "call": ["crow_caw1", "crow_caw2", "crow_croak"], "up": "wings_flock", "alarm": "crow_alarm"},
	"hooded": {"shy": 1.0, "speed": 7.5, "flap": 11.0, "gang": [2, 5], "size": 0.86, "shadow": 6.5, "call": ["crow_caw1", "crow_caw2", "crow_croak"], "up": "wings_flock", "alarm": "crow_alarm"},
	"pigeon": {"shy": 0.42, "speed": 8.5, "flap": 15.0, "gang": [4, 9], "size": 1.0, "shadow": 5.0, "call": ["pigeon_coo"], "up": "wings_pigeon", "alarm": ""},
	"gull": {"shy": 0.8, "speed": 8.0, "flap": 8.5, "gang": [2, 6], "size": 0.88, "shadow": 7.0, "call": ["gull_cry1", "gull_cry2"], "up": "wings_flock", "alarm": "gull_cry1"}}
const EAST := ["berlin_hollows", "iron_basin", "elbe_march", "bohemian_ring", "amber_railway", "ash_plains", "salt_kingdoms"]      # hooded crows
const BIOMES := {"ruins": {"crow": 0.55, "pigeon": 0.45, "density": 1.1}, "coast": {"gull": 0.8, "crow": 0.2, "density": 1.2}, "swamp": {"crow": 0.7, "gull": 0.3, "density": 0.9},
	"plains": {"crow": 1.0, "density": 1.0}, "orchard": {"crow": 0.8, "pigeon": 0.2, "density": 1.1}, "forest": {"crow": 1.0, "density": 0.6}, "heath": {"crow": 1.0, "density": 0.7},
	"wasteland": {"crow": 1.0, "density": 0.9}, "overgrown": {"crow": 0.6, "pigeon": 0.4, "density": 1.0}, "mountains": {"crow": 1.0, "density": 0.5}, "snowfield": {"crow": 1.0, "density": 0.5},
	"deadzone": {"crow": 1.0, "density": 0.35}}
const TILES_PER_FLOCK := 1700.0
const ALARM := {"run": 6.5, "walk": 4.2, "sneak": 1.7}
const LOUD := 13                       # hexes at which an enemy hears a flock go up

static var ambient := true             # false in automated runs (scripts/main.gd)
static var _man: Dictionary = {}
static var _perch: Dictionary = {}
static var _shade: Texture2D

var map
var flocks: Array = []                 # {kind, n, at (tile), how, birds, awake, state, back, ...}
var rng := RandomNumberGenerator.new()
var _seats: Array = []                 # {tile, pid, name, tall}: what can be sat on
var _roofed: PackedByteArray = PackedByteArray()
var _t := 0.0
var _now := 0.0
var _call_at := 0.0
var _dead_at := 6.0
var _dark := false

class Bird:
	var node: Node2D
	var spr: Sprite2D
	var shade: Sprite2D
	var p := Vector2.ZERO              # tiles
	var z := 0.0                       # metres above the ground
	var face := 0
	var mode := "stand"                # stand, walk, peck, wait (about to go up), fly, ring, gone
	var t := 0.0
	var until := 0.0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var c := Vector2.ZERO              # the bend of the way through the air
	var za := 0.0
	var zb := 0.0
	var top := 5.0
	var dur := 1.0
	var seat := {}                     # what it sits on, {} = the ground
	var goal_seat := {}
	var ph := 0.0                      # where in the wing beat
	var leave := false                 # not coming down again
	var key := 0.0                     # depth of what it sits on
	var ang := 0.0

# ================================================================ set-up
func attach(m) -> void:
	map = m
	if _man.is_empty(): _man = DB.read_json("res://assets/critters/manifest.json", {})
	if _perch.is_empty(): _perch = DB.read_json("res://data/perches.json", {})
	if not map.def.get("outdoor", true) or _man.is_empty():
		set_process(false)
		return
	rng.seed = hash("%s:%d:birds" % [String(map.id), G.day()])
	_dark = _is_dark()
	_mark_roofs()
	_find_seats()
	map.combat.started.connect(func(): scare(map.player.hex, 34))
	map.combat.hit.connect(func(att, tgt, _res): scare(tgt.hex if tgt != null else att.hex, 30))
	if ambient: populate()

func _is_dark() -> bool:
	return G.hour() >= 20 or G.hour() < 5

func _mark_roofs() -> void:
	_roofed.resize(int(map.w) * int(map.h))
	_roofed.fill(0)
	for z in map.zones:
		var zd: Dictionary = z["def"]
		if String(zd.get("roof", "")) == "" and not (zd.get("indoor", false) is bool and zd.get("indoor", false) == true): continue
		var r: Rect2i = z["rect"]
		for y in range(maxi(0, r.position.y), mini(map.h, r.end.y)):
			for x in range(maxi(0, r.position.x), mini(map.w, r.end.x)): _roofed[y * map.w + x] = 1

func _find_seats() -> void:
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if p["node"] == null or p["def"].has("lift"): continue
		var nm := String(map._prop_sprite_name(p["def"]))
		if not _perch.has(nm): continue
		var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
		if map.inside(t) and _roofed[map.ti(t)] == 1: continue
		_seats.append({"tile": t, "pid": pid, "name": nm, "tree": nm.begins_with("tree_") or nm.begins_with("g_")})

func conf() -> Dictionary:
	## {kind: share, "density": how many} of this map.
	var d = map.def.get("birds", null)
	if d is bool: return {}
	if d is Dictionary: return d
	var region := String(map.def.get("region", ""))
	if region == "silent_district": return {}
	var biome := String(map.def.get("biome", DB.regions.get(region, {}).get("biome", "")))
	var out: Dictionary = (BIOMES.get(biome, {}) as Dictionary).duplicate()
	if out.is_empty(): return out
	var folk := 0
	for a in map.actors:
		if not a.dead and not a.hostile_now and a != map.player and not a.c.get("companion", false) and String(a.c.get("wild", "")) == "": folk += 1
	if folk >= 6: out["pigeon"] = float(out.get("pigeon", 0.0)) + 0.5
	if region in EAST and out.has("crow"):
		out["hooded"] = float(out["crow"]) * 0.8
		out["crow"] = float(out["crow"]) * 0.2
	return out

func populate() -> void:
	var cf := conf()
	if cf.is_empty(): return
	var kinds: Array = []
	var sum := 0.0
	for k in cf:
		if KINDS.has(k) and _man.has(k) and float(cf[k]) > 0.0: kinds.append(k); sum += float(cf[k])
	if kinds.is_empty(): return
	var n := clampi(roundi(float(map.w) * map.h / TILES_PER_FLOCK * float(cf.get("density", 1.0)) + rng.randf() * 0.8), 1, 60)
	var wet: bool = _wet()
	for i in n:
		var r := rng.randf() * sum
		var kind := String(kinds[-1])
		for k in kinds:
			r -= float(cf[k])
			if r <= 0.0: kind = k; break
		var w := rng.randf()
		var how := "ring" if w < 0.13 and not wet and kind != "pigeon" else ("seat" if w < 0.52 else "ground")
		if kind == "pigeon" and how == "seat" and rng.randf() < 0.5: how = "ground"
		if how == "seat" and _seats.is_empty(): how = "ground"
		if _dark:
			if kind != "pigeon" and not _seats.is_empty(): how = "seat"
			else: continue
		var at := _place(how)
		if at.x < 0: continue
		spawn_flock(kind, at, 0, how)

func _wet() -> bool:
	return String(map.weather) in ["rain", "storm", "sandstorm", "radstorm"]

func _place(how: String) -> Vector2i:
	for i in 40:
		var t := Vector2i(rng.randi_range(3, map.w - 4), rng.randi_range(3, map.h - 4))
		if how == "seat": t = _seats[rng.randi_range(0, _seats.size() - 1)]["tile"]
		elif how == "ground" and not _open(t): continue
		if map.player != null and how != "ring" and map.hex_dist(t, map.player.hex) < 7: continue
		var ok := true
		for f in flocks:
			if Vector2(f["at"]).distance_to(Vector2(t)) < 14.0: ok = false; break
		if ok: return t
	return Vector2i(-1, -1)

func _open(t: Vector2i) -> bool:
	## Ground a bird comes down on: under the sky, nothing in the way, no water.
	return map.inside(t) and not map.is_blocked(t) and _roofed[map.ti(t)] == 0 and not map.is_water(t) and not map.occ.has(t)

func spawn_flock(kind: String, at: Vector2i, n := 0, how := "ground") -> Dictionary:
	## how: "ground", "seat" (branches, lamps, wrecks near `at`) or "ring" (wheeling overhead). n 0 = as many as this kind likes.
	var g: Array = KINDS[kind]["gang"]
	if n <= 0: n = rng.randi_range(int(g[0]), int(g[1]))
	if how == "seat": n = mini(n, 4)
	var f := {"kind": kind, "n": n, "at": at, "how": how, "birds": [], "awake": false, "gone": false, "back": 0.0, "r": rng.randf_range(3.5, 7.0), "dir": 1.0 if rng.randf() < 0.5 else -1.0}
	flocks.append(f)
	return f

# ================================================================ birds
func _wake(f: Dictionary) -> void:
	f["awake"] = true
	var seats := _seats_near(f["at"], 7.0) if f["how"] == "seat" else []
	for i in int(f["n"]):
		var b := Bird.new()
		b.face = rng.randi() % 8
		b.ph = rng.randf()
		b.until = _now + rng.randf_range(0.2, 3.0)
		if f["how"] == "ring":
			b.mode = "ring"
			b.ang = TAU * i / float(f["n"]) + rng.randf_range(-0.5, 0.5)
			b.top = rng.randf_range(6.5, 9.5)
			b.za = rng.randf_range(0.75, 1.25)
		elif f["how"] == "seat":
			if seats.is_empty(): break
			_sit(b, seats.pop_at(rng.randi_range(0, seats.size() - 1)))
		else:
			b.p = _scatter(f["at"], 2.4)
		_make(f, b)
		(f["birds"] as Array).append(b)

func _make(f: Dictionary, b: Bird) -> void:
	var me: Dictionary = _man[f["kind"]]
	b.node = Node2D.new()
	b.spr = Sprite2D.new()
	b.spr.texture = DB.tex("critters/%s.png" % f["kind"])
	var k := float(b.spr.texture.get_width()) / float(me["cols"]) / float(me["frame"])      # (half the size with the low texture option)
	b.spr.centered = false
	b.spr.region_enabled = true
	b.spr.scale = Vector2.ONE * float(KINDS[f["kind"]]["size"]) / k
	b.spr.offset = -Vector2(float(me["anchor"][0]), float(me["anchor"][1])) * k
	b.spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.node.add_child(b.spr)
	b.shade = Sprite2D.new()
	b.shade.texture = _shade_tex()
	var q := float(KINDS[f["kind"]]["shadow"])
	b.shade.scale = Vector2(q / 32.0, q / 64.0)
	b.shade.z_index = -6
	map._ysort.add_child(b.node)
	map.add_child(b.shade)
	_show(f, b)

static func _shade_tex() -> Texture2D:
	if _shade == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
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

func _sleep_flock(f: Dictionary) -> void:
	for b in f["birds"]: _drop(b)
	(f["birds"] as Array).clear()
	f["awake"] = false

func _drop(b: Bird) -> void:
	if is_instance_valid(b.node): b.node.queue_free()
	if is_instance_valid(b.shade): b.shade.queue_free()

func _seats_near(at: Vector2i, r: float) -> Array:
	## Free perches round `at`: [{pid, i, tile, dx, dy, key}], nearest thing first.
	var used := {}
	for f in flocks:
		for b in f["birds"]:
			if not b.seat.is_empty(): used["%s:%d" % [b.seat["pid"], b.seat["i"]]] = true
			if not b.goal_seat.is_empty(): used["%s:%d" % [b.goal_seat["pid"], b.goal_seat["i"]]] = true
	var out: Array = []
	var near: Array = []
	for s in _seats:
		var d := Vector2(s["tile"]).distance_to(Vector2(at))
		if d <= r: near.append([d, s])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for e in near:
		var s: Dictionary = e[1]
		if not map.props.has(s["pid"]): continue
		var i := 0
		for q in _perch[s["name"]]:
			if not used.has("%s:%d" % [s["pid"], i]): out.append({"pid": s["pid"], "i": i, "tile": s["tile"], "dx": float(q[0]), "dy": float(q[1]), "tree": s["tree"]})
			i += 1
		if out.size() > 14: break
	return out

func _sit(b: Bird, s: Dictionary) -> void:
	b.seat = s
	var sp := _seat_pos(s)
	b.p = sp[0]
	b.z = sp[1]
	b.key = sp[2]

func _seat_pos(s: Dictionary) -> Array:
	## [ground point (tiles), height (m), depth]: a point right below the perch, on the thing's own near edge.
	var p: Dictionary = map.props[s["pid"]]
	var sz: Vector2i = p["size"]
	var x := float(p["def"]["x"])
	var y := float(p["def"]["y"])
	var mid := MapView.w2s(x + sz.x * 0.5, y + sz.y * 0.5)
	var at := mid + Vector2(s["dx"], s["dy"])
	var key := mid.y + 0.5
	if sz != Vector2i(1, 1):                           # big things are drawn in strips, each with a depth of its own (MapView._make_sprite)
		var d := at.x / 48.0
		var ex := x + sz.x
		var ey := y + sz.y
		key = 24.0 * ((2.0 * ex - d) if d >= ex - ey else (2.0 * ey + d)) - 2.5
	var z := (mid.y - at.y) / Z
	return [MapView.s2w(Vector2(at.x, at.y + z * Z)), z, key]

func _scatter(at: Vector2i, r: float) -> Vector2:
	for i in 14:
		var q := Vector2(at) + Vector2(0.5, 0.5) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		if _open(Vector2i(floori(q.x), floori(q.y))): return q
	return Vector2(at) + Vector2(0.5, 0.5)

func _show(f: Dictionary, b: Bird) -> void:
	## Puts the picture where the bird is.
	var me: Dictionary = _man[f["kind"]]
	var an: Dictionary = me["anims"]
	var col := 0
	var rot := 0.0
	match b.mode:
		"stand", "wait":
			var c: Array = an["stand"]
			col = int(c[0]) + int(fposmod(b.ph * 8.0 + _now * 0.45, float(c[1])))
		"walk":
			var c: Array = an["walk"]
			col = int(c[0]) + int(b.ph * float(c[1])) % int(c[1])
		"peck":
			var c: Array = an["peck"]
			var s := int(b.ph * 8.0) % 6
			col = int(c[0]) + [0, 1, 2, 1, 2, 1][s]
		_:
			var fl: Array = an["fly"]
			var u := b.t / maxf(b.dur, 0.01)
			if b.mode == "fly" and not b.leave and u > 0.86 and b.z - b.zb < 1.0: col = int(an["land"][0]) + int(b.ph * 2.0) % int(an["land"][1])
			elif b.key < 0.0: col = int(an["glide"][0])      # (in the air key < 0 = wings held still)
			else: col = int(fl[0]) + int(b.ph * float(fl[1])) % int(fl[1])
			rot = b.ang if b.mode == "fly" else b.c.x
	var fr := float(b.spr.texture.get_width()) / float(me["cols"])
	b.spr.region_rect = Rect2(col * fr, b.face * fr, fr, fr)
	var g := MapView.w2s(b.p.x, b.p.y)
	var flying := b.mode in ["fly", "ring"]
	var depth := b.key if not b.seat.is_empty() and not flying else g.y
	b.node.position = Vector2(g.x, depth)
	b.spr.position = Vector2(0, g.y - depth - b.z * Z)
	b.spr.rotation = rot
	b.node.modulate.a = 1.0
	if not b.seat.is_empty() and not flying and map.props.has(b.seat["pid"]):      # a tree that fades in front of the player takes its birds along
		var on = map.props[b.seat["pid"]]["node"]
		if on != null and is_instance_valid(on): b.node.modulate.a = on.modulate.a
	b.node.z_index = 40 if flying and b.z > 2.6 else 0
	b.shade.position = g
	b.shade.visible = b.seat.is_empty() or flying
	b.shade.modulate.a = clampf(1.0 - b.z / 14.0, 0.25, 1.0) * (0.8 if b.z > 0.3 else 1.0)

# ================================================================ tick
func _process(dt: float) -> void:
	if map == null or map.player == null or map.paused: return
	_now += dt
	_t += dt
	if _t >= TICK:
		_t = 0.0
		tick()
	for f in flocks:
		if not f["awake"]: continue
		var i: int = (f["birds"] as Array).size() - 1
		while i >= 0:
			var b: Bird = f["birds"][i]
			_move(f, b, dt)
			if b.mode == "gone":
				_drop(b)
				(f["birds"] as Array).remove_at(i)
			else: _show(f, b)
			i -= 1

func tick() -> void:
	var v: Rect2 = map.stream.view_rect()
	var dark := _is_dark()
	if dark != _dark:
		_dark = dark
		if dark: _dusk()
	for f in flocks:
		var g := MapView.w2s(f["at"].x, f["at"].y)
		if not f["awake"]:
			if f["gone"]:
				if _now < float(f["back"]) or _dark: continue
				f["gone"] = false
			if v.grow(NEAR).has_point(g) and not (_dark and f["how"] != "seat"): _wake(f)
			continue
		if (f["birds"] as Array).is_empty():           # flown out of the picture: others come down here later
			f["awake"] = false
			f["gone"] = true
			f["back"] = _now + rng.randf_range(70.0, 160.0)
			continue
		if not v.grow(FAR).has_point(g):
			_sleep_flock(f)
			continue
		_watch(f)
	_calls(v)
	_carrion()

func _watch(f: Dictionary) -> void:
	## Does somebody come too near?
	var shy := float(KINDS[f["kind"]]["shy"])
	var c := Vector2(f["at"])
	var who: Array = []
	for a in map.actors:
		if a.dead or String(a.c.get("wild", "")) == "deer": continue
		var q: Vector2 = MapView.hex_center(a.hex)
		if q.distance_to(c) > 16.0: continue
		who.append([a, q, _reach(a) * shy])
	if who.is_empty(): return
	for b in f["birds"]:
		if b.mode in ["fly", "ring", "wait", "gone"]: continue
		for w in who:
			var r: float = w[2]
			if b.z > 1.0: r = minf(r, r * 1.6 - b.z * 0.55)            # up there it feels safer
			if r <= 0.3 or b.p.distance_to(w[1]) > r: continue
			_up(f, b, w[1], w[0])
			return

func _reach(a) -> float:
	## How near this one may come, in tiles.
	if a == map.player:
		var px = map.ext.get("pathing")
		var gait := String(px.gait()) if px != null else ("sneak" if map.player.sneaking else "walk")
		return float(ALARM.get(gait, 4.2)) * (1.0 if a.moving else 0.45)
	if a.c.get("companion", false): return 3.0 if a.moving else 1.2
	return (5.0 if a.hostile_now else 2.6) if a.moving else 1.1

func _up(f: Dictionary, first: Bird, from: Vector2, who = null) -> void:
	## One bird goes up; of shy ones the whole flock follows, of pigeons only those close to it.
	var tame: bool = String(f["kind"]) == "pigeon"
	var n := 0
	var away := _next_place(f, from)
	for b in f["birds"]:
		if b.mode in ["fly", "ring", "gone"]: continue
		if tame and b != first and b.p.distance_to(from) > 4.0: continue
		b.mode = "wait"
		b.until = _now + (0.0 if b == first else rng.randf_range(0.05, 0.6))
		b.b = Vector2(away) if away.x >= 0 else Vector2(-999, -999)
		b.a = from
		n += 1
	if away.x >= 0: f["at"] = away
	var d: float = map.hex_dist(Vector2i(floori(first.p.x), floori(first.p.y)), map.player.hex)
	var vol := -4.0 - 0.45 * d
	if vol > -26.0:
		Audio.sfx(String(KINDS[f["kind"]]["up"]) if n > 1 else "wings_one", 0.08, vol)
		if not tame and n > 1 and String(KINDS[f["kind"]]["alarm"]) != "": Audio.sfx(String(KINDS[f["kind"]]["alarm"]), 0.07, vol - 1.0)
	if who != null and who == map.player and n > 1 and not tame: _heard(Vector2i(floori(first.p.x), floori(first.p.y)))

func _heard(at: Vector2i) -> void:
	## Birds going up give a walker away: whoever is hostile near by turns to look (as after a loud step).
	var px = map.ext.get("pathing")
	if px == null or map.in_combat: return
	px._noise_at = at
	px._noise_r = maxf(float(LOUD), float(px._noise_r))
	px._noise_t = px._now

func _next_place(f: Dictionary, from: Vector2) -> Vector2i:
	## Where the flock settles next: away from what scared it, 13 to 26 tiles on (pigeons: a few steps), (-1, -1) = it leaves.
	var tame: bool = String(f["kind"]) == "pigeon"
	var c := Vector2(f["at"])
	var dir := (c - from).angle() if c.distance_to(from) > 0.1 else rng.randf() * TAU
	for i in 24:
		var q := c + Vector2.from_angle(dir + rng.randf_range(-0.9, 0.9) * (1.0 + i * 0.06)) * (rng.randf_range(5.0, 11.0) if tame else rng.randf_range(13.0, 26.0))
		var t := Vector2i(floori(q.x), floori(q.y))
		if not _open(t): continue
		var ok := true
		for a in map.actors:
			if not a.dead and MapView.hex_center(a.hex).distance_to(q) < (3.0 if tame else 8.0): ok = false; break
		if ok: return t
	return Vector2i(-1, -1)

func scare(from: Vector2i, radius := 30) -> void:
	## A shot, an explosion: everything with feathers within the radius goes up and stays away for a while.
	var c := MapView.hex_center(from)
	var told := false
	for f in flocks:
		if Vector2(f["at"]).distance_to(c) > radius: continue
		if not f["awake"]:
			f["gone"] = true
			f["back"] = _now + rng.randf_range(90.0, 200.0)
			continue
		var up := false
		for b in f["birds"]:
			if b.mode == "ring":
				b.mode = "fly"
				_course(f, b, b.p + Vector2.from_angle((b.p - c).angle() + rng.randf_range(-0.4, 0.4)) * 50.0, b.z, 12.0, true)
			elif b.mode == "fly":
				if not b.leave: _course(f, b, b.p + Vector2.from_angle((b.p - c).angle() + rng.randf_range(-0.4, 0.4)) * 50.0, b.z, 11.0, true)
			elif b.mode != "gone":
				b.mode = "wait"
				b.until = _now + rng.randf_range(0.0, 0.35)
				b.b = Vector2(-999, -999)
				b.a = c
				up = true
		if up and not told:
			told = true
			Audio.sfx(String(KINDS[f["kind"]]["up"]), 0.08, -5.0 - 0.3 * c.distance_to(Vector2(f["at"])))
			if String(KINDS[f["kind"]]["alarm"]) != "": Audio.sfx(String(KINDS[f["kind"]]["alarm"]), 0.07, -6.0 - 0.3 * c.distance_to(Vector2(f["at"])))

func _dusk() -> void:
	## The ground empties; what sits in a tree stays there for the night.
	for f in flocks:
		if not f["awake"] or f["how"] == "seat": continue
		for b in f["birds"]:
			if b.mode == "gone" or b.leave: continue
			if b.mode in ["fly", "ring"]: _course(f, b, b.p + Vector2.from_angle(rng.randf_range(-2.6, -2.0)) * 50.0, b.z, 11.0, true)
			else:
				b.mode = "wait"
				b.until = _now + rng.randf_range(0.0, 9.0)
				b.b = Vector2(-999, -999)
				b.a = b.p + Vector2(2, 2)

# ================================================================ one bird
func _move(f: Dictionary, b: Bird, dt: float) -> void:
	match b.mode:
		"stand":
			if _now < b.until: return
			var asleep: bool = _dark
			b.until = _now + (rng.randf_range(4.0, 12.0) if asleep else rng.randf_range(0.8, 4.5))
			var r := rng.randf()
			if asleep: return
			if not b.seat.is_empty():
				if r < 0.45: b.face = posmod(b.face + (1 if rng.randf() < 0.5 else -1), 8)
				return
			if r < 0.38:
				b.mode = "peck"
				b.ph = 0.0
				b.until = _now + rng.randf_range(0.7, 2.6)
			elif r < 0.78:
				var q := b.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.35, 1.3)
				var home := Vector2(f["at"]) + Vector2(0.5, 0.5)
				if q.distance_to(home) > 3.4: q = b.p + (home - b.p).normalized() * rng.randf_range(0.6, 1.4)
				if not _open(Vector2i(floori(q.x), floori(q.y))): return
				b.mode = "walk"
				b.ph = 0.0
				b.a = b.p
				b.b = q
				b.t = 0.0
				b.dur = b.a.distance_to(q) / (1.15 if String(f["kind"]) in ["crow", "hooded"] else 0.75)
				b.face = posmod(roundi((q - b.p).angle() / (PI / 4.0)), 8)
			else: b.face = posmod(b.face + rng.randi_range(-2, 2), 8)
		"peck":
			b.ph += dt * 0.55
			if _now >= b.until:
				b.mode = "stand"
				b.ph = rng.randf()
				b.until = _now + rng.randf_range(0.3, 2.0)
		"walk":
			b.t += dt
			var u := clampf(b.t / maxf(b.dur, 0.01), 0.0, 1.0)
			b.p = b.a.lerp(b.b, u)
			var steps := b.a.distance_to(b.b) / 0.34
			b.ph = fposmod(u * steps, 1.0)
			b.z = absf(sin(PI * b.ph)) * 0.05 if String(f["kind"]) in ["crow", "hooded"] else 0.0
			if u >= 1.0:
				b.z = 0.0
				b.mode = "stand"
				b.ph = rng.randf()
				b.until = _now + rng.randf_range(0.2, 2.5)
		"wait":
			if _now >= b.until: _take_off(f, b)
		"fly": _fly(f, b, dt)
		"ring": _ring(f, b, dt)

func _take_off(f: Dictionary, b: Bird) -> void:
	var goal := b.b
	var from := b.a
	b.mode = "fly"
	b.goal_seat = {}
	if goal.x < -900.0:
		_course(f, b, b.p + Vector2.from_angle((b.p - from).angle() + rng.randf_range(-0.5, 0.5)) * rng.randf_range(44.0, 56.0), b.z, rng.randf_range(8.0, 12.0), true)
		b.seat = {}
		return
	var tame: bool = String(f["kind"]) == "pigeon"
	var free := _seats_near(Vector2i(floori(goal.x), floori(goal.y)), 5.0)
	if not free.is_empty() and rng.randf() < (0.25 if tame else 0.5):
		b.goal_seat = free[rng.randi_range(0, mini(free.size(), 8) - 1)]
		var sp := _seat_pos(b.goal_seat)
		_course(f, b, sp[0], sp[1], maxf(float(sp[1]) + 1.2, rng.randf_range(4.0, 7.0)), false)
	else:
		_course(f, b, _scatter(Vector2i(floori(goal.x), floori(goal.y)), 2.6), 0.0, rng.randf_range(1.8, 3.2) if tame else rng.randf_range(4.0, 7.0), false)
	b.seat = {}

func _course(f: Dictionary, b: Bird, to: Vector2, zb: float, top: float, leave: bool) -> void:
	## A way through the air: a bend to one side, up, along, down.
	b.a = b.p
	b.b = to
	b.za = b.z
	b.zb = zb
	b.top = top
	b.t = 0.0
	b.leave = leave
	var d := b.a.distance_to(to)
	b.c = (b.a + to) * 0.5 + (to - b.a).orthogonal().normalized() * d * rng.randf_range(-0.28, 0.28)
	b.dur = maxf(0.7, d / (float(KINDS[f["kind"]]["speed"]) * rng.randf_range(0.9, 1.12)) + 0.35)
	b.key = 1.0

func _fly(f: Dictionary, b: Bird, dt: float) -> void:
	b.t += dt
	var u := clampf(b.t / b.dur, 0.0, 1.0)
	var e := u if b.leave else (u * u * 0.55 + u * 0.45 if u < 0.5 else 1.0 - ((1.0 - u) * (1.0 - u) * 0.55 + (1.0 - u) * 0.45) * 1.0)
	var was := b.p
	b.p = b.a * (1.0 - e) * (1.0 - e) + b.c * 2.0 * e * (1.0 - e) + b.b * e * e
	var up := smoothstep(0.0, 0.42, u)
	var down := 0.0 if b.leave else smoothstep(0.55, 1.0, u)
	b.z = lerpf(lerpf(b.za, b.top, up), b.zb, down)
	_heading(b, b.p - was, dt)
	# wings: hard at the start and the end, now and then held still on the way
	var rest := not b.leave and u > 0.45 and u < 0.8 and fposmod(b.t * 0.9 + float(b.face) * 0.3, 1.0) > 0.45
	if b.leave: rest = u > 0.5 and fposmod(b.t * 0.55, 1.0) > 0.6
	b.key = -1.0 if rest else 1.0
	b.ph = fposmod(b.ph + dt * float(KINDS[f["kind"]]["flap"]) / 6.0 * (1.5 if u < 0.25 or u > 0.85 else 1.0), 1.0)
	if u >= 1.0:
		b.ang = 0.0
		if b.leave:
			b.mode = "gone"
			return
		b.mode = "stand"
		b.ph = rng.randf()
		b.until = _now + rng.randf_range(0.6, 2.5)
		b.seat = {}
		if not b.goal_seat.is_empty() and map.props.has(b.goal_seat["pid"]): _sit(b, b.goal_seat)
		else: b.z = 0.0
		b.goal_seat = {}
	elif b.leave and not map.stream.view_rect().grow(160.0).has_point(MapView.w2s(b.p.x, b.p.y) - Vector2(0, b.z * Z)): b.mode = "gone"

func _ring(f: Dictionary, b: Bird, dt: float) -> void:
	var r := float(f["r"]) * b.za
	b.ang += dt * float(f["dir"]) * float(KINDS[f["kind"]]["speed"]) * 0.62 / r
	var was := b.p
	b.p = Vector2(f["at"]) + Vector2.from_angle(b.ang) * r
	b.z = b.top + sin(_now * 0.35 + b.za * 9.0) * 0.9
	b.t += dt
	b.key = 1.0 if fposmod(b.t * 0.16 + b.za * 3.0, 1.0) < 0.3 else -1.0
	b.ph = fposmod(b.ph + dt * float(KINDS[f["kind"]]["flap"]) / 6.0 * 0.8, 1.0)
	if was != Vector2.ZERO: _heading(b, b.p - was, dt)

func _heading(b: Bird, v: Vector2, dt: float) -> void:
	## The picture has eight directions; what is left over the picture itself is turned by, so that it does not jump round.
	if v.length() < 0.0001: return
	var a := v.angle()
	var diff := angle_difference(float(b.face) * PI / 4.0, a)
	if absf(diff) > PI / 8.0 + 0.09: b.face = posmod(roundi(a / (PI / 4.0)), 8)
	var nose := Vector2.from_angle(float(b.face) * PI / 4.0)
	var want := clampf(angle_difference(MapView.w2s(nose.x, nose.y).angle(), MapView.w2s(v.x, v.y).angle()) * 0.7, -0.42, 0.42)
	if b.mode == "fly": b.ang = lerp_angle(b.ang, want, minf(1.0, dt * 9.0))
	else: b.c.x = lerp_angle(b.c.x, want, minf(1.0, dt * 9.0))

# ================================================================ voices, carrion
func _calls(v: Rect2) -> void:
	if _now < _call_at: return
	_call_at = _now + rng.randf_range(5.0, 16.0)
	if _dark or map.in_combat: return
	var near: Array = []
	for f in flocks:
		if f["awake"] and not (f["birds"] as Array).is_empty() and v.grow(300.0).has_point(MapView.w2s(f["at"].x, f["at"].y)): near.append(f)
	if near.is_empty(): return
	var f: Dictionary = near[rng.randi_range(0, near.size() - 1)]
	var c: Array = KINDS[f["kind"]]["call"]
	Audio.sfx(String(c[rng.randi_range(0, c.size() - 1)]), 0.07, -8.0 - 0.35 * map.hex_dist(Vector2i(f["at"]), map.player.hex) - (4.0 if map.in_zone_indoor() else 0.0))

func _carrion() -> void:
	## Something lies dead and nobody is near it: a few crows fly in.
	if _now < _dead_at: return
	_dead_at = _now + 7.0
	if _dark or map.in_combat or not ambient: return
	var kind := "hooded" if String(map.def.get("region", "")) in EAST else "crow"
	if conf().is_empty() or not _man.has(kind): return
	for a in map.actors:
		if not a.dead or a.has_meta("crows") or not (String(a.c.get("blood", "red")) in ["red", ""]): continue
		if not _open(a.hex + Vector2i(1, 0)) and not _open(a.hex + Vector2i(0, 1)): continue
		var ok: bool = map.hex_dist(a.hex, map.player.hex) >= 9
		if ok:
			for o in map.actors:
				if not o.dead and o != a and map.hex_dist(a.hex, o.hex) < 7: ok = false; break
		if not ok: continue
		a.set_meta("crows", true)
		fly_in(kind, a.hex, rng.randi_range(2, 4))
		return

func fly_in(kind: String, at: Vector2i, n: int) -> Dictionary:
	## A flock that comes down at `at` out of the sky.
	var f := spawn_flock(kind, at, n, "ground")
	f["awake"] = true
	var side := Vector2.from_angle(rng.randf() * TAU)
	for i in n:
		var b := Bird.new()
		b.ph = rng.randf()
		b.p = Vector2(at) + side * 30.0 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
		b.z = rng.randf_range(8.0, 11.0)
		b.mode = "fly"
		_course(f, b, _scatter(at, 1.7), 0.0, b.z, false)
		b.dur *= 1.15
		_make(f, b)
		(f["birds"] as Array).append(b)
	return f

func birds_near(hx: Vector2i, r: float) -> int:
	var n := 0
	for f in flocks:
		for b in f["birds"]:
			if b.p.distance_to(Vector2(hx)) <= r: n += 1
	return n

func _exit_tree() -> void:
	for f in flocks:
		for b in f["birds"]: _drop(b)
	flocks.clear()
