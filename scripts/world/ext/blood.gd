extends Node
## Map extension "blood": what a hit leaves behind (G.mapview.ext["blood"]). Nothing of it changes a rule.
##
##  * A hit sprays: drops fly the way the shot went and fall, a spatter lies on the ground behind the one who was hit. More of
##    it for heavy hits, critical ones and shotguns, little for a fist, none for fire (data/blood.json, "weapons").
##  * Under the dead a pool grows for a quarter of a minute. Who is badly hurt or bleeds leaves drops where they walk; who
##    walks through a fresh pool leaves the prints of their soles.
##  * What it looks like depends on whose it is: red, dark, green, pale, or oil and sparks for machines ("kinds", "tags",
##    "sprites" of data/blood.json; an actor may name its own with "blood": "<kind>" or "none").
##  * It dries within an hour, fades within days, rain washes it away in the open and new snow covers it. On snow it soaks in.
##  * It stays with the map (G.state["maps"][id]["blood"]) and is loaded with it.
##  * Setting "blood": 0 off (also the painted stains of the maps), 1 normal, 2 strong. Nobody is ever torn apart.
## Stains are quads of MultiMeshes, one for each piece of ground (CHUNK), so that every stain gets the light of the lamps near
## it; all drops in the air are one MultiMesh and all sparks another. A hit makes no new material and no new buffer: what a
## fight needs is made with the map and drawn once, unseen, while it fades in (_warm). Measuring tool: tests/hitch.gd.
## Pictures: tools/art_blood.py, shaders/blood.gdshader, blood_air.gdshader, blood_spark.gdshader.
## Public: level(), kind_of(actor), stains, count(kind), splash(..), pool(..), drop(..), sparks(..), clear_all().
const CHUNK := 12
const MAX := 420                        # stains on one map; the oldest spatters go first
const SAVE_MAX := 170
const FAR := 40                         # tiles from the player beyond which nothing is shown
const G_FALL := 9.8
const CELL := {"spray": [0, 4], "gush": [4, 4], "burst": [8, 4], "drips": [12, 4], "pool": [16, 6], "smear": [22, 1], "sole": [23, 1], "drop": [24, 4], "flung": [28, 4]}
const GROW_S := 15.0                    # seconds until a pool is as big as it gets
const DRY_MIN := 55.0                   # minutes until it is dry
const GONE_MIN := 4320.0                # and until nothing is left of it
const AIR_MAX := 320                    # drops in the air at the same time, and sparks
const SPARE := 4                        # pieces of ground that lie ready
const ROOMY := 64                       # stains a piece of ground has room for before it needs a bigger buffer
const STEP := 0.40                      # metres between two prints

static var _d: Dictionary = {}

var map
var stains: Array = []                  # {cell, at, rot, size, kind, grow, to, rate, born, keep, wait, big} metres, radians, minutes
var _chunks := {}                       # Vector2i(cx, cy) -> {node, mm, list}
var _spare: Array = []                  # the same, not in use
var _names: Array = []
var _cols: Array = []                   # colour of every kind
var _mat: ShaderMaterial
var _root: Node2D
var _air_node: Node2D
var _drops: Dictionary = {}             # {node, mm, buf} of the drops in the air, and ...
var _glows: Dictionary = {}             # ... of the sparks
var _warm_t := 0
var _air: Array = []                    # drops in the air: [pos (x, y, height), velocity, width, colour, life, kind, spark]
var _live: Array = []                   # stains that are still growing or waiting
var _lately: Array = []                 # machines that go on sparking: [at, seconds left, next]
var _t := 0.0
var _walk_t := 0.0
var _grow_t := 0.0
var _clock := 0.0
var _sky_was := -1.0
var _lv := -1
var _soles := {}                        # Actor -> [kind, prints left, side, last place]

static func data() -> Dictionary:
	if _d.is_empty():
		var d = DB.read_json("res://data/blood.json", {})
		_d = d if d is Dictionary else {}
	return _d

static var _lie: Dictionary = {}

static func middle(a) -> Vector2:
	## Where the middle of a body lies (metres on the map).
	if _lie.is_empty():
		var d = DB.read_json("res://assets/fx/bodies.json", {})
		_lie = d if d is Dictionary else {}
	var foot: Vector2 = MapView.s2w(a.position)
	var row = _lie.get(String(a.c.get("sprite", "")), [])
	if not (row is Array) or row.size() < 8: return foot
	var q: Array = row[posmod(a.facing, 8)]
	return foot + Vector2(q[0], q[1]) * a.scale.y

static func level() -> int:
	return clampi(int(G.settings.get("blood", 1)), 0, 2)

func attach(m) -> void:
	map = m
	_names = data().get("kinds", {}).keys()
	for n in _names: _cols.append(Color(String(data()["kinds"][n]["color"])))
	_root = Node2D.new()
	_root.z_index = -9                                    # on the ground, its snow and what lies flat on it; under everything that stands
	map.add_child(_root)
	_air_node = Node2D.new()
	map.fx.add_child(_air_node)
	_drops = _flying("res://shaders/blood_air.gdshader")
	_glows = _flying("res://shaders/blood_spark.gdshader")
	_make_mat()
	for i in SPARE: _spare.append(_chunk())
	_clock = float(G.state["time"])
	for e in G.state["maps"].get(map.id, {}).get("blood", []): _load(e)
	map.combat.hit.connect(_on_hit)
	map.combat.killed.connect(_on_killed)
	_show()
	if level() > 0: _warm()

func _flying(shader: String) -> Dictionary:
	var node := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = _quad()
	mm.instance_count = AIR_MAX
	mm.visible_instance_count = 0
	var mt := ShaderMaterial.new()
	mt.shader = load(shader)
	node.multimesh = mm
	node.material = mt
	node.visible = false
	_air_node.add_child(node)
	var buf := PackedFloat32Array()
	buf.resize(AIR_MAX * 12)
	return {"node": node, "mm": mm, "buf": buf, "n": 0}

func _warm() -> void:
	## The graphics driver builds a shader when it draws with it for the first time (a quarter of a second on a fast PC). So everything is
	## drawn once while the map still fades in, in the light of a lamp and without one, too faint to be seen.
	if map.player == null or DisplayServer.get_name() == "headless": return
	_warm_t = 6
	var at: Vector2 = map.player.position
	var box := Node2D.new()
	box.name = "warm"
	box.position = at
	map.add_child(box)
	var lamp := PointLight2D.new()
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	im.fill(Color.WHITE)
	lamp.texture = ImageTexture.create_from_image(im)
	lamp.energy = 0.01
	lamp.range_item_cull_mask = 1
	box.add_child(lamp)
	for lit in [true, false]:
		for src in [_spare[0]["node"], _drops["node"], _glows["node"]]:
			var nd := MultiMeshInstance2D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_2D
			mm.use_colors = true
			mm.use_custom_data = src.multimesh.use_custom_data
			mm.mesh = _quad()
			mm.instance_count = 1
			mm.set_instance_transform_2d(0, Transform2D(Vector2(4, 0), Vector2(0, 4), Vector2.ZERO))
			mm.set_instance_color(0, Color(0.3, 0.3, 0.3, 0.004))
			if mm.use_custom_data: mm.set_instance_custom_data(0, Color(0, 1, 1, 0))
			nd.multimesh = mm
			nd.material = src.material
			nd.texture = src.texture
			nd.light_mask = 1 if lit else 0
			box.add_child(nd)

func store(st: Dictionary) -> void:
	## MapView.store_state(): what lies here is kept with the map.
	var out: Array = []
	for s in stains.slice(maxi(0, stains.size() - SAVE_MAX)):
		out.append([s["cell"], snappedf(s["at"].x, 0.01), snappedf(s["at"].y, 0.01), snappedf(s["rot"], 0.01), snappedf(s["size"].x, 0.01), snappedf(s["size"].y, 0.01),
			_names[s["kind"]], snappedf(s["to"], 0.01), int(s["born"]), snappedf(s["keep"], 0.01)])
	if out.is_empty(): st.erase("blood")
	else: st["blood"] = out

func _load(e) -> void:
	if not (e is Array) or e.size() < 10 or not _names.has(String(e[6])): return
	_put({"cell": int(e[0]), "at": Vector2(e[1], e[2]), "rot": float(e[3]), "size": Vector2(e[4], e[5]), "kind": _names.find(String(e[6])), "grow": float(e[7]), "to": float(e[7]),
		"rate": 0.0, "born": float(e[8]), "keep": float(e[9]), "wait": 0.0, "big": int(e[0]) >= 16 and int(e[0]) < 22})

# ---------------------------------------------------------------- whose it is
static func kind_of(a) -> String:
	var d := data()
	var own = a.def.get("blood", a.c.get("blood", DB.actors.get(String(a.c.get("tpl", "")), {}).get("blood", "")))
	if String(own) != "": return String(own)
	if Rules.has_flag(a.c, "mechanical"): return "oil"
	var sp := String(a.c.get("sprite", ""))
	if d.get("sprites", {}).has(sp): return String(d["sprites"][sp])
	var tags: Array = a.c.get("tags", [])
	for t in d.get("tags", []):
		if tags.has(t[0]): return String(t[1])
	return "red"

static func weapon_kind(w: Dictionary) -> String:
	var fl: Array = w.get("flags", [])
	var dt := String(w.get("dtype", ""))
	if dt == "fire": return "fire"
	if dt == "energy" or dt == "electric": return "energy"
	if dt == "explosive" or int(w.get("blast", 0)) > 0 or fl.has("explosive"): return "explosive"
	if String(w.get("ammo", "")) == "ammo_shells" or String(w.get("sfx", "")) == "shot_shotgun": return "shotgun"
	if w.get("melee", false): return "blunt" if dt == "blunt" or String(w.get("skill", "")) == "unarmed" else "blade"
	return ""

static func body_size(a) -> float:
	## How big a body is, a grown man being 1.
	return clampf(float(a._frame) * a.scale.y / 144.0, 0.45, 1.9)

# ---------------------------------------------------------------- what happens
func _on_hit(att, tgt, res: Dictionary) -> void:
	var lv := level()
	if lv == 0 or tgt == null or not is_instance_valid(tgt) or int(res.get("dmg", 0)) <= 0 or not _near(tgt): return
	var kd := kind_of(tgt)
	if not _names.has(kd): return
	var w: Dictionary = res.get("w", {})
	var how: Dictionary = data().get("weapons", {}).get(weapon_kind(w), {"spread": 1.0, "amount": 1.0})
	var amount := clampf(float(res["dmg"]) / maxf(6.0, Rules.max_hp(tgt.c) * 0.28), 0.3, 1.5) * float(how["amount"])
	if res.get("crit", false): amount *= 1.6
	if lv == 2: amount *= 1.6
	var foot: Vector2 = MapView.s2w(tgt.position)
	var dir := Vector2.ZERO
	if att != null and is_instance_valid(att) and att != tgt: dir = foot - MapView.s2w(att.position)
	var around: bool = how.get("around", false) or dir.length() < 0.05
	dir = Vector2.from_angle(randf() * TAU) if dir.length() < 0.05 else dir.normalized()
	var high: float = {"head": 1.55, "torso": 1.12, "arms": 1.1, "legs": 0.5, "eyes": 1.6, "groin": 0.85}.get(String(res.get("part", "torso")), 1.1) * body_size(tgt)
	if data()["kinds"][kd].get("sparks", false): sparks(Vector3(foot.x, foot.y, high), dir, int(8 + 14 * minf(1.0, amount)))
	if amount > 0.02: splash(foot, dir, kd, amount, high, float(how["spread"]), around)

func splash(foot: Vector2, dir: Vector2, kd: String, amount: float, high := 1.1, spread := 1.0, around := false) -> void:
	## Drops in the air, and what lies on the ground behind the one who was hit. `dir`: the way the shot went.
	var k := _names.find(kd)
	if k < 0 or level() == 0: return
	var col := _colour(k).lightened(0.10)
	for i in int(clampf(16.0 + 42.0 * amount, 10.0, 110.0)):
		var out := Vector2.from_angle(randf() * TAU) if around else dir.rotated(randfn(0.0, 0.32 * spread))
		var sp := randf_range(0.6, 4.6) * (0.65 if around else 1.0) * lerpf(0.8, 1.25, minf(1.0, amount))
		_air.append([Vector3(foot.x, foot.y, high + randf_range(-0.10, 0.10)) + Vector3(out.x, out.y, 0) * 0.08, Vector3(out.x * sp, out.y * sp, randf_range(-0.6, 2.3)),
			randf_range(1.1, 2.2) + (randf() * 2.2 if randf() < 0.22 else 0.0), Color(col, randf_range(0.75, 1.0)), 2.0, k, false])
	var heavy := amount > 0.75
	var sz := clampf(0.75 + 1.05 * amount, 0.7, 2.6)
	if around:
		add("burst", foot, randf() * TAU, Vector2.ONE * sz * 0.85, kd, {"wait": 0.22, "rate": 7.0})
	else:
		var room := _room(foot, dir, sz)
		if room > 0.45:
			sz = minf(sz, room * 1.1)
			add("gush" if heavy else "spray", foot + dir * (sz * 0.44 - 0.10), dir.angle(), Vector2(sz, clampf(sz * 0.72 * spread, 0.5, 2.6)), kd, {"wait": 0.20, "rate": 7.0})
	if amount > 0.45 and randf() < 0.7: add("drips", foot + Vector2(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2)), randf() * TAU, Vector2.ONE * randf_range(0.6, 0.9), kd, {"wait": 0.35, "rate": 9.0})
	if level() == 2 and heavy: add("pool", foot + dir * 0.25, randf() * TAU, Vector2.ONE * randf_range(0.35, 0.6), kd, {"wait": 0.3, "rate": 0.5})

func _on_killed(tgt, att) -> void:
	var lv := level()
	if lv == 0 or tgt == null or not is_instance_valid(tgt) or not _near(tgt): return
	var kd := kind_of(tgt)
	if not _names.has(kd): return
	var foot: Vector2 = MapView.s2w(tgt.position)
	var sz := body_size(tgt)
	var how := weapon_kind(Rules.weapon(att.c)) if att != null and is_instance_valid(att) and att != tgt else ""
	var burnt := how == "fire" or how == "energy"
	if data()["kinds"][kd].get("sparks", false): _lately.append([Vector3(foot.x, foot.y, 0.35 * sz), 7.0, 0.4])
	pool(middle(tgt) + Vector2(randf_range(-0.10, 0.10), randf_range(-0.10, 0.10)), kd, sz * (2.0 if lv == 2 else 1.5) * (0.55 if burnt else 1.0) * randf_range(0.9, 1.1), 0.9)

func pool(at: Vector2, kd: String, size := 1.5, wait := 0.0) -> void:
	add("pool", at, randf() * TAU, Vector2.ONE * size, kd, {"wait": wait, "rate": 1.0 / GROW_S})

func drop(at: Vector2, kd: String, dir := Vector2.ZERO, size := 0.0) -> void:
	if size <= 0.0: size = randf_range(0.10, 0.20)
	if dir.length() > 0.1: add("flung", at, dir.angle(), Vector2(size * 1.5, size), kd)
	else: add("drop", at, randf() * TAU, Vector2.ONE * size, kd)

func sparks(at: Vector3, dir: Vector2, n: int) -> void:
	for i in n:
		var out := dir.rotated(randfn(0.0, 0.8)) if randf() < 0.7 else Vector2.from_angle(randf() * TAU)
		var sp := randf_range(1.0, 5.0)
		_air.append([at, Vector3(out.x * sp, out.y * sp, randf_range(0.4, 3.6)), randf_range(1.0, 2.0), Color(1.0, randf_range(0.65, 0.92), randf_range(0.25, 0.6)), randf_range(0.25, 0.75), -1, true])
	if n > 10: map.flash_light(MapView.w2s(at.x, at.y) - Vector2(0, at.z * 58.8), Color(1.0, 0.8, 0.5), 0.12)

func clear_all() -> void:
	stains = []
	_live = []
	_air = []
	_draw_air()
	for k in _chunks: _put_away(_chunks[k])
	_chunks = {}

func count(kd := "", what := "") -> int:
	var n := 0
	for s in stains:
		if kd != "" and _names[s["kind"]] != kd: continue
		if what != "" and (int(s["cell"]) < CELL[what][0] or int(s["cell"]) >= CELL[what][0] + CELL[what][1]): continue
		n += 1
	return n

# ---------------------------------------------------------------- stains
func add(what: String, at: Vector2, rot: float, size: Vector2, kd: String, more: Dictionary = {}) -> void:
	var k := _names.find(kd)
	var t := Vector2i(floori(at.x), floori(at.y))
	if k < 0 or not map.inside(t): return
	var ft: String = map.floor_type[map.ti(t)]
	if ft == "" or ft == "water" or ft.begins_with("toxic") or (ft.begins_with("sewage") and ft != "sewage_dry"): return      # gone in the water
	var c: Array = CELL[what]
	var s := {"cell": int(c[0]) + randi() % int(c[1]), "at": at, "rot": rot, "size": size, "kind": k, "grow": 0.0 if more.has("rate") else 1.0, "to": 1.0, "rate": float(more.get("rate", 0.0)),
		"born": float(G.state["time"]), "keep": float(more.get("keep", 1.0)), "wait": float(more.get("wait", 0.0)), "big": what == "pool"}
	if stains.size() >= MAX: _drop_oldest()
	_put(s)
	if s["grow"] < s["to"]: _live.append(s)

func _put(s: Dictionary) -> void:
	stains.append(s)
	var key := Vector2i(floori(s["at"].x / CHUNK), floori(s["at"].y / CHUNK))
	if not _chunks.has(key): _chunks[key] = _take(key)
	var ch: Dictionary = _chunks[key]
	var mm: MultiMesh = ch["mm"]
	ch["list"].append(s)
	s["key"] = key
	s["i"] = ch["list"].size() - 1
	if ch["list"].size() > mm.instance_count:            # a bigger buffer: everything is written again
		mm.instance_count = ch["list"].size() * 2
		_fill(ch)
		return
	mm.visible_instance_count = ch["list"].size()
	_shape(mm, s)
	_paint(mm, s)

func _drop_oldest() -> void:
	for s in stains:
		if not s["big"]:
			_remove(s)
			return
	_remove(stains[0])

func _remove(s: Dictionary) -> void:
	for i in stains.size():
		if is_same(stains[i], s):
			stains.remove_at(i)
			break
	for i in _live.size():
		if is_same(_live[i], s):
			_live.remove_at(i)
			break
	var ch: Dictionary = _chunks.get(s["key"], {})
	if ch.is_empty(): return
	for i in ch["list"].size():
		if is_same(ch["list"][i], s):
			ch["list"].remove_at(i)
			break
	if ch["list"].is_empty():
		_put_away(ch)
		_chunks.erase(s["key"])
	else: _fill(ch)

static var _mesh: ArrayMesh

static func _quad() -> ArrayMesh:
	if _mesh == null:
		_mesh = ArrayMesh.new()
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
		arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arr[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return _mesh

func _make_mat() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/blood.gdshader")
	var dry := PackedVector4Array()
	var snow := PackedVector4Array()
	var glow := PackedVector4Array()
	for i in 8:
		var e: Dictionary = data()["kinds"][_names[mini(i, _names.size() - 1)]]
		var d := Color(String(e.get("dry", "#3a1a10")))
		var w := Color(String(e.get("snow", e["color"])))
		dry.append(Vector4(d.r, d.g, d.b, float(e.get("thick", 0.36))))
		snow.append(Vector4(w.r, w.g, w.b, float(e.get("shine", 0.55))))
		glow.append(Vector4(float(e.get("glow", 0.0)), 0, 0, 0))
	_mat.set_shader_parameter("kind_dry", dry)
	_mat.set_shader_parameter("kind_snow", snow)
	_mat.set_shader_parameter("kind_glow", glow)

func _chunk() -> Dictionary:
	var node := MultiMeshInstance2D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _quad()
	mm.instance_count = ROOMY
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.texture = DB.tex("fx/blood.png")
	node.material = _mat
	node.visible = false
	_root.add_child(node)
	return {"node": node, "mm": mm, "list": []}

func _take(key: Vector2i) -> Dictionary:
	## A piece of ground gets stains: one of those that lie ready.
	var ch: Dictionary = _chunk() if _spare.is_empty() else _spare.pop_back()
	var a := Vector2(key * CHUNK)
	var w := Rect2(MapView.w2s(a.x, a.y), Vector2.ZERO)
	for q in [Vector2(CHUNK, 0), Vector2(0, CHUNK), Vector2(CHUNK, CHUNK)]: w = w.expand(MapView.w2s(a.x + q.x, a.y + q.y))
	w = w.grow(110.0)
	ch["mm"].custom_aabb = AABB(Vector3(w.position.x, w.position.y, -1), Vector3(w.size.x, w.size.y, 2))      # (the stains of a piece of ground never leave it)
	ch["node"].visible = true
	ch["node"].queue_redraw()
	return ch

func _put_away(ch: Dictionary) -> void:
	ch["list"] = []
	ch["mm"].visible_instance_count = 0
	ch["node"].visible = false
	_spare.append(ch)

func _fill(ch: Dictionary) -> void:
	## The list of a piece of ground was changed: write it into its MultiMesh.
	var mm: MultiMesh = ch["mm"]
	var n: int = ch["list"].size()
	if mm.instance_count < n: mm.instance_count = n * 2
	mm.visible_instance_count = n
	for i in n:
		var s: Dictionary = ch["list"][i]
		s["i"] = i
		_shape(mm, s)
		_paint(mm, s)

func _shape(mm: MultiMesh, s: Dictionary) -> void:
	var x := Vector2.from_angle(s["rot"])
	var y := x.orthogonal() * float(s["size"].y)
	x *= float(s["size"].x)
	y = -y                                                 # (orthogonal() turns the other way)
	mm.set_instance_transform_2d(int(s["i"]), Transform2D(MapView.w2s(x.x, x.y), MapView.w2s(y.x, y.y), MapView.w2s(s["at"].x, s["at"].y)))

func _paint(mm: MultiMesh, s: Dictionary) -> void:
	var c := _colour(int(s["kind"]))
	var age := float(G.state["time"]) - float(s["born"])
	var hx := MapView.hex_at(s["at"])
	var sky = map.ext.get("sky")
	var out: bool = sky != null and sky.open_at(hx)
	var wet := 1.0 - smoothstep(DRY_MIN * 0.2, DRY_MIN, age)
	if out: wet = maxf(wet, sky.wet * 0.8)
	mm.set_instance_color(int(s["i"]), Color(c.r, c.g, c.b, clampf(float(s["keep"]) * 1.25, 0.0, 1.0) * (0.0 if s["wait"] > 0.0 else 1.0)))
	mm.set_instance_custom_data(int(s["i"]), Color(float(s["cell"]) + 32.0 * int(s["kind"]), float(s["grow"]), wet, smoothstep(0.2, 0.55, sky.snow) if out else 0.0))
	s["seen"] = Vector2(wet, float(s["keep"]))

func _colour(k: int) -> Color:
	return _cols[k]

func _near(a) -> bool:
	return map.player != null and absi(a.hex.x - map.player.hex.x) + absi(a.hex.y - map.player.hex.y) <= FAR

func _room(from: Vector2, dir: Vector2, want: float) -> float:
	## How far it can fly before a wall stops it.
	var d := 0.2
	while d < want:
		var t := Vector2i((from + dir * d).floor())
		if not map.inside(t) or map.opaque[map.ti(t)] == 1: return d
		d += 0.2
	return want

# ---------------------------------------------------------------- as time goes by
func _process(dt: float) -> void:
	if map == null: return
	if _warm_t > 0:
		_warm_t -= 1
		if _warm_t == 0 and map.has_node("warm"): map.get_node("warm").queue_free()
	if not _air.is_empty(): _fly(dt)
	if not _live.is_empty(): _grow(dt)
	for q in _lately.duplicate():
		q[1] -= dt
		q[2] -= dt
		if q[2] <= 0.0:
			q[2] = randf_range(0.3, 1.6)
			sparks(q[0], Vector2.from_angle(randf() * TAU), randi_range(4, 12))
		if q[1] <= 0.0: _lately.erase(q)
	_walk_t += dt
	if _walk_t >= 0.1:
		_walk_t = 0.0
		if level() > 0: _walkers()
	_t += dt
	if _t < 0.5: return
	_age(_t)
	_t = 0.0

func _fly(dt: float) -> void:
	var left: Array = []
	var landed := 0
	for q in _air:
		q[4] -= dt
		var v: Vector3 = q[1]
		v.z -= G_FALL * dt
		var p: Vector3 = q[0] + v * dt
		if p.z <= 0.0:
			if q[6]:                                          # a spark jumps once more
				p.z = 0.01
				v = Vector3(v.x * 0.5, v.y * 0.5, -v.z * 0.35)
			else:
				if q[2] > 2.4 and landed < 4 and randf() < 0.45:
					landed += 1
					drop(Vector2(p.x, p.y), _names[int(q[5])], Vector2(v.x, v.y), 0.035 * float(q[2]))
				continue
		if q[4] <= 0.0: continue
		if q[6]: q[3] = Color(q[3].r, q[3].g * (1.0 - dt * 1.2), q[3].b * (1.0 - dt * 3.0), minf(1.0, float(q[4]) * 4.0))
		q[0] = p
		q[1] = v
		left.append(q)
	_air = left
	_draw_air()

func _draw_air() -> void:
	_write(_drops, false)
	_write(_glows, true)

func _write(f: Dictionary, spark: bool) -> void:
	## All drops (or sparks) into their one buffer: a quad from where it is to where it just was.
	var buf: PackedFloat32Array = f["buf"]
	f["buf"] = PackedFloat32Array()                       # (so that `buf` is the only one and is not copied)
	var n := 0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var back := 0.034 if spark else 0.030
	for q in _air:
		if q[6] != spark: continue
		if n >= AIR_MAX: break
		var p: Vector3 = q[0]
		var v: Vector3 = q[1]
		var a := Vector2((p.x - p.y) * 48.0, (p.x + p.y) * 24.0 - p.z * 58.8)
		var d := Vector2((v.x - v.y) * 48.0, (v.x + v.y) * 24.0 - v.z * 58.8) * back
		var l := d.length()
		var least := 5.0 if spark else 2.0
		if l < least:
			d = Vector2(0, least) if l < 0.5 else d * (least / l)
			l = least
		var u := d / l
		var wd: float = float(q[2]) * (1.0 if spark else 0.72) + 0.6
		d += u * wd * 0.5
		var c: Color = q[3]
		var i := n * 12
		buf[i] = d.x
		buf[i + 1] = -u.y * wd
		buf[i + 3] = a.x - d.x * 0.5 + u.x * wd * 0.25
		buf[i + 4] = d.y
		buf[i + 5] = u.x * wd
		buf[i + 7] = a.y - d.y * 0.5 + u.y * wd * 0.25
		buf[i + 8] = c.r
		buf[i + 9] = c.g
		buf[i + 10] = c.b
		buf[i + 11] = c.a
		lo = lo.min(a)
		hi = hi.max(a)
		n += 1
	f["buf"] = buf
	if n == 0 and f["n"] == 0: return
	f["n"] = n
	var mm: MultiMesh = f["mm"]
	f["node"].visible = n > 0
	if n > 0:
		mm.buffer = buf
		mm.custom_aabb = AABB(Vector3(lo.x - 20, lo.y - 20, -1), Vector3(hi.x - lo.x + 40, hi.y - lo.y + 40, 2))
		f["node"].queue_redraw()                          # (else it keeps the place where it was first drawn)
	mm.visible_instance_count = n

func _grow(dt_one: float) -> void:
	var dt := dt_one
	_grow_t += dt
	var slow := _grow_t >= 0.1                            # pools grow for a quarter of a minute: ten times a second is enough
	var dt_big := _grow_t
	if slow: _grow_t = 0.0
	for s in _live.duplicate():
		if s["big"] and s["rate"] < 0.2:
			if not slow: continue
			dt = dt_big
		else: dt = dt_one
		if s["wait"] > 0.0:
			s["wait"] = float(s["wait"]) - dt
			if s["wait"] > 0.0: continue
		var u := float(s["grow"]) / float(s["to"])
		s["grow"] = minf(float(s["to"]), float(s["grow"]) + dt * float(s["rate"]) * (1.7 - 1.4 * u if s["big"] else 1.0))      # fast at first
		if s["grow"] >= s["to"]:
			for i in _live.size():
				if is_same(_live[i], s):
					_live.remove_at(i)
					break
		if _chunks.has(s["key"]): _paint(_chunks[s["key"]]["mm"], s)

func _age(dt: float) -> void:
	## Twice a second: it dries, rain and snow take it, and the setting may have changed.
	if level() != _lv: _show()
	var now := float(G.state["time"])
	var mins := maxf(0.0, now - _clock)
	_clock = now
	if stains.is_empty(): return
	var sky = map.ext.get("sky")
	var fall := 0.0
	if sky != null: fall = 1.0 if float(sky.w.get("wet", 0.0)) > 0.0 else (0.8 if float(sky.w.get("snow", 0.0)) > 0.0 else 0.0)
	var gone: Array = []
	for s in stains:
		var lose := mins / GONE_MIN
		if fall > 0.0 and sky.open_at(MapView.hex_at(s["at"])):
			lose += fall * (dt / (150.0 if s["big"] else 70.0) + mins / (110.0 if s["big"] else 45.0))
			if fall >= 1.0: s["size"] = s["size"] * (1.0 + dt * 0.0015)      # it runs
		s["keep"] = float(s["keep"]) - lose
		if s["keep"] <= 0.02: gone.append(s)
	for s in gone: _remove(s)
	_mat.set_shader_parameter("dark", map.amb_col.get_luminance())
	var changes: bool = fall > 0.0 or mins > 1.0 or (sky != null and not is_equal_approx(sky.wet + sky.snow, _sky_was))
	if sky != null: _sky_was = sky.wet + sky.snow
	for key in _chunks:                                   # one piece of ground each time would do; what does not change is not written
		var ch: Dictionary = _chunks[key]
		for s in ch["list"]:
			if fall >= 1.0: _shape(ch["mm"], s)
			if changes or absf(s["seen"].y - float(s["keep"])) > 0.01 or now - float(s["born"]) < DRY_MIN * 1.1: _paint(ch["mm"], s)

func _show() -> void:
	_lv = level()
	_root.visible = _lv > 0
	_air_node.visible = _lv > 0
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if String(p["def"].get("prop", "")).begins_with("blood_stain") and p.get("node") != null and is_instance_valid(p["node"]): p["node"].visible = _lv > 0

# ---------------------------------------------------------------- those who walk
func _hurt(a) -> bool:
	return a.c.get("statuses", {}).has("bleeding") or float(a.c.get("hp", 1)) < Rules.max_hp(a.c) * 0.34

func _walkers() -> void:
	for a in map.actors:
		if not is_instance_valid(a) or a.dead or not _near(a): continue
		var here: Vector2 = MapView.s2w(a.position)
		var last: Vector2 = a.get_meta("bl_at", here)
		var way := here - last
		if not a.has_meta("bl_at"): a.set_meta("bl_at", here)
		if way.length() > 6.0:                               # was put somewhere else
			a.set_meta("bl_at", here)
			_soles.erase(a)
			continue
		if _hurt(a):
			var bad: bool = a.c.get("statuses", {}).has("bleeding")
			if way.length() > (0.7 if bad else 1.5) * randf_range(0.8, 1.3):
				a.set_meta("bl_at", here)
				var kd := kind_of(a)
				if _names.has(kd): drop(here + Vector2(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12)), kd, way.normalized() if randf() < 0.4 else Vector2.ZERO, randf_range(0.09, 0.22 if bad else 0.16))
			elif bad and way.length() < 0.1 and randf() < 0.035 and int(a.get_meta("bl_n", 0)) < 14:      # stands and bleeds
				a.set_meta("bl_n", int(a.get_meta("bl_n", 0)) + 1)
				if _names.has(kind_of(a)): drop(here + Vector2(randfn(0.0, 0.13), randfn(0.0, 0.13)), kind_of(a))
		elif way.length() > 1.0: a.set_meta("bl_at", here)
		if way.length() > 0.5: a.set_meta("bl_n", 0)
		_step_in(a, here)

func _step_in(a, here: Vector2) -> void:
	if a.moving or a.free_move:
		for s in stains:
			if not s["big"] or float(s["grow"]) < 0.25 or float(s["keep"]) < 0.4 or absf(here.x - s["at"].x) > 1.2 or absf(here.y - s["at"].y) > 1.2: continue
			if float(G.state["time"]) - float(s["born"]) > DRY_MIN * 0.6: continue
			if here.distance_to(s["at"]) < s["size"].x * 0.36 * float(s["grow"]): _soles[a] = [s["kind"], 11, 1.0, here]
	if not _soles.has(a): return
	var q: Array = _soles[a]
	var way := here - (q[3] as Vector2)
	if way.length() < STEP: return
	var d := way.normalized()
	q[3] = here
	q[1] = int(q[1]) - 1
	q[2] = -float(q[2])
	if int(q[1]) <= 0:
		_soles.erase(a)
		return
	var keep := 0.15 + 0.75 * int(q[1]) / 11.0
	var side := Vector2(-d.y, d.x) * 0.11 * float(q[2])
	if (a.c.get("tags", []) as Array).has("animal"): add("drop", here + side, 0.0, Vector2.ONE * 0.11, _names[int(q[0])], {"keep": keep})
	else: add("sole", here + side, d.angle(), Vector2(0.36, 0.36 * float(q[2])), _names[int(q[0])], {"keep": keep})
