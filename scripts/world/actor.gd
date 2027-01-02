class_name Actor
extends Node2D
## A character on the map: layered sprite sheet, hex position, movement and animation.

const Hands = preload("res://scripts/systems/hands.gd")
const HELD := preload("res://shaders/held.gdshader")

signal arrived
signal step_done
signal footfall                         # a foot comes down in the walk cycle (frames 0 and 4 of 8): the moment for a step sound

const ANIMS := {"idle": [0, 4, 3.0, true], "walk": [4, 8, 11.0, true], "melee": [12, 4, 10.0, false], "shoot": [16, 3, 9.0, false], "hit": [19, 2, 7.0, false], "death": [21, 5, 8.0, false],
	"graze": [0, 4, 3.0, true],      # animals whose sheet has a "graze" block in the manifest play that, the others stand
	# with the thing in the hand. The first entry may be a list of columns; columns from XCOL on are the extra poses of
	# the sheet <id>_x (tools/art_tripo_chars.py --extra). A figure without them stands still for that time.
	"draw": [[26, 27, 28, 27], 4, 9.0, false], "holster": [[27, 28, 27, 26], 4, 9.0, false],
	"reload": [[29, 30, 31, 30, 29], 5, 7.0, false], "use": [[32, 33, 34, 33, 32], 5, 6.0, false], "throw": [12, 4, 10.0, false]}
const XCOL := 26                        # first column of the extra poses
const XN := 21                          # columns of the sheet <id>_x
# Movements by kind of weapon (hands.json "anims", sheet <id>_y): the frames in the order they are shown, counted from
# the movement's first column, the frames a second, the plain movement a figure without them plays instead, and the
# moment the blow lands or the shot breaks (seconds; combat waits that long before it resolves the attack).
const HIT_T := 0.22
const MOVES := {"shoot1": [[0, 0, 1, 2], 10.0, "shoot", 0.22], "stab": [[0, 1, 1, 2], 10.0, "melee", 0.22], "thrust": [[0, 1, 1, 2], 10.0, "melee", 0.22],
	"swing2": [[0, 0, 1, 2, 2, 3], 9.0, "melee", 0.36], "hip": [[0, 1, 0, 1, 0], 12.0, "shoot", 0.22], "shoulder": [[0, 0, 1, 1, 0], 9.0, "shoot", 0.22]}
# Reloading by kind of weapon (data/hands.json "reload"): the same three poses, in another rhythm.
const RELOADS := {"shells": [[29, 30, 31, 30, 31, 30, 31, 30, 29], 9.0], "quick": [[29, 30, 31, 29], 9.0], "slow": [[29, 30, 30, 31, 31, 30, 31, 31, 30, 29], 6.0]}
const AIM_COL := 16                     # the weapon held up and pointed: the first frame of "shoot"

var c: Dictionary = {}                 # character data
var map                                # MapView
var hex := Vector2i.ZERO
var facing := 2
var id := ""
var def: Dictionary = {}               # map placement definition
var path: Array = []                   # remaining hexes to walk
var moving := false
var dead := false
var hostile_now := false
var aware := false                     # has noticed the player (AI)
var speed := 4.4
var sneaking := false
var pace := 1.0                        # A14: speed factor of the running step (floor, gait), set by ext/pathing.gd
var free_move := false                 # walked directly with the keys (ext/freemove.gd): the position comes from there, not from a path
var free_speed := 0.0                  # metres per second of that walk, for the legs
var free_back := false                 # ... and the figure faces against the way it goes (aiming): the legs step backwards
var aim_pose := false                  # holds the weapon up while it stands (ext/freemove.gd, right mouse button)
var stop_n := 0                        # counts stop(): whoever steers the figure from outside sees that it was halted
var home := Vector2i.ZERO
var wander_t := 0.0
var bark_t := 0.0

var _body: Sprite2D
var _layers: Array[Sprite2D] = []
var _frame := 144
var _anim := "idle"
var _t := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _mt := 0.0
var _lock := false                     # one-shot animation playing
var _bar: Node2D
var _on_done: Callable
var veiled := false                    # not drawn: inside a house that is shown thin from outside (ext/ambient.gd). Logic is untouched.
# what the right hand holds (scripts/systems/hands.gd): a second sprite laid on the hand of the figure, frame by frame
var _hand: Sprite2D
var _hand_id := ""                     # hand model shown now, "" = empty hand
var _hand_inf: Dictionary = {}
var _hand_tile := 0
var _idle2: Array = []                 # hands.json "anims": [first column, frames] of standing with a long gun in both hands
var _walk2: Array = []                 # the same for walking
var _hidle: Array = []                 # those two for what is in the hand now: a spear, hammer or axe across the body
var _hwalk: Array = []                 # ("idle3", "walk3"), a tube on the shoulder ("shoulder", "walk_tube")
var _st := 4                           # numbers a frame in the tracks of the hands (hands.json "st"; 6: with depth and turn)
var _held: ShaderMaterial              # puts the weapon between the fingers and the palm (shaders/held.gdshader), null: no depth sheets
var _lheld: ShaderMaterial             # the same for the flashlight
var _sheet := ""                       # the sheet the body shows, the first column it holds and how many
var _sfirst := 0
var _sn := 26
var _held_key: Array = []
var _anchor := Vector2(72, 112)
var _two := false                      # what is in the hand is carried with both hands (hand model "hold": "gun2" or "melee2")
var _own := 26                          # columns of the figure's own sheet: a creature has its gallop and its looking about there, behind the 26 that all have
var _more: Array = []                  # further sheets of poses (<id>_y, _z, _w): [first column, columns, name, texture or null]
var _mv := ""                          # the movement of MOVES the thing in the hand is used with, "" = the plain one
var _ov: Array = []                    # the frames of that movement while it plays: [columns, frames, frames a second, false]
var _hand_t := 0.0
var _trk: Dictionary = {}              # hand, head and chest of this figure in every frame
var _grip: Array = []                  # the part of _trk the model in the hand follows
var _plan: Array = []                  # during a one-shot animation: [frame, hand model] in order, shown when the frame comes
var _btex: Texture2D                   # the sheet, and the sheet of its extra poses
var _xtex: Texture2D
var _xname := ""                       # that sheet's name; it is loaded when one of its poses is first shown
# what is worn (Hands.worn): a helmet or mask laid on the head, a stiff vest rendered on this very figure
var _helm: Sprite2D
var _helm_inf: Dictionary = {}
var _vest: Sprite2D
var _vest_inf: Dictionary = {}
var _gear := "/"                       # head model "/" vest sheet that the figure shows now
var rest := ""                          # "" = on its feet, "lie", or how it sits: fire, warm, doze (on the ground), seat, lean, talk (on a bench)
var _rest: Node2D                       # the pictures of that (tools/art_sleep.py), instead of body, hand and gear
var _ra: Sprite2D                       # what is seen of it now ...
var _rb: Sprite2D                       # ... and what it changes into
var _rest_at: Array = []                # [facing, where (metres), how high above the ground]
var _rpose := ""
var _rk := 0
var _rq: Array = []                     # what comes next: [pose, number, seconds to change into it, seconds it stays]
var _rf := 1.0                          # how far the change has got ...
var _rfs := 0.3                         # ... and how long it takes
var _rh := 0.0                          # seconds until something moves
var _bed: Sprite2D                      # the bed it left on the ground when it got up; it lies there until its owner is back in it
var _rto := Vector2.ZERO                # where the pictures belong, and the way there from where it stood
var _rway := Vector2.ZERO
var _rs := 1.0
var _rising := false                    # on the way up: "rest" is empty already, the first step waits for it
var _top: Sprite2D                     # the last of body, vest and helmet: what a hand in front of the body is drawn after

func setup(m, chr: Dictionary, h: Vector2i, placement: Dictionary = {}) -> void:
	map = m; c = chr; hex = h; def = placement
	id = placement.get("id", chr.get("id", ""))
	home = h
	facing = int(placement.get("face", randi() % 8))
	position = MapView.hex_pos(h)
	dead = int(c.get("hp", 1)) <= 0
	_build()
	if dead: _set_frame(corpse_col())

func _build() -> void:
	for ch in get_children():
		if not ch.has_meta("keep"): ch.queue_free()      # what the map hung on the figure (the player's light) stays
	_lamp = null
	_layers.clear()
	var sh := _Shadow.new()
	sh.z_index = -1
	add_child(sh)
	var sprite_id: String = c.get("sprite", "m_villager")
	var eq_armor = c.get("eq", {}).get("armor")
	if c.get("id", "") == "player" or c.get("armor_sprites", false):
		pass
	var man: Dictionary = DB.manifests["chars"].get(sprite_id, {"frame": 144, "anchor": [72, 112]})
	_frame = int(man.get("frame", 144))
	_anims = ANIMS
	_hit_t = float(man.get("hit_t", HIT_T))
	_atlas = {}
	_pages = []
	if man.has("anims"):                                # a figure with movements of its own length (tools/art_tripo_chars.py --atlas)
		_anims = ANIMS.duplicate()
		for k in man["anims"]:                          # the first entry may be a list of columns here too
			var mk: Array = man["anims"][k]
			_anims[k] = [mk[0] if mk[0] is Array else int(mk[0]), int(mk[1]), float(mk[2]), bool(mk[3])]
	_run = man.get("run", [])
	_graze = man.get("graze", [])
	_stride = man.get("stride", [])
	_listen = man.get("listen", []); _ear = randf_range(2.0, 9.0)
	var anchor := Vector2(man["anchor"][0], man["anchor"][1])
	_anchor = anchor
	_body = _mk(sprite_id, anchor)
	sh.r = _frame * 0.11 * float(c.get("scale", 1.0))
	if _body == null:
		return
	if c.has("tint"): _body.self_modulate = Color(c["tint"])
	if float(c.get("pale", 0.0)) > 0.0: _body.material = _pale(float(c["pale"]))
	if man.get("bare_head", false) and String(c.get("hair", "")) != "":
		var h := _mk(c["hair"], anchor)
		if h: h.self_modulate = Color(c.get("hair_color", "#4a3626"))
	if not man.get("tripo", false) and _frame == 144:
		var w := Rules.weapon(c)
		if String(w.get("sprite", "")) != "": _mk(w["sprite"], anchor)
		for m in c.get("muts", {}):
			if c["muts"][m].get("active", false):
				var layer: String = DB.mutations.get(m, {}).get("layer", "")
				if layer != "": _mk(layer, anchor)
	var sc := float(c.get("scale", 1.0))
	scale = Vector2(sc, sc)
	_btex = _body.texture
	_xtex = null
	_xname = ""
	_more = []
	_mv = ""
	_ov = []
	_hand = null
	_helm = null
	_vest = null
	_top = _body
	_trk = Hands.track(sprite_id)
	_st = int(_trk.get("st", 4))
	_held = null
	_lheld = null
	_held_key = []
	_sheet = sprite_id
	_sfirst = 0
	_sn = maxi(1, int(round(_body.texture.get_width() / (_frame * float(_body.get_meta("k", 1.0))))))
	_own = _sn
	if man.has("atlas"):
		_atlas = atlas_of(sprite_id)
		_own = int(_atlas.get("cols", 0))
		_sn = _own
		_pages = [_btex]
		for i in range(1, int(man["atlas"])): _pages.append(DB.tex("chars/%s_p%d.png" % [sprite_id, i]))
		_pq = float(_body.get_meta("k", 1.0)) / float(man.get("s0", man.get("s", 1)))
	# a creature too large for one picture file: the columns from "cut" on are in <id>_b
	if man.has("cut"): _more.append([int(man["cut"]), int(DB.manifests["chars"].get(sprite_id + "_b", {}).get("n", 0)), sprite_id + "_b", null])
	if not _trk.is_empty():
		_xname = (sprite_id + "_x") if DB.manifests["chars"].has(sprite_id + "_x") else ""
		var an2: Dictionary = _trk.get("anims", {})
		_idle2 = an2.get("idle2", []) if _xname != "" else []
		_walk2 = an2.get("walk2", []) if _xname != "" else []
		for suf in ["_y", "_z", "_w", "_s"]:
			var xe = DB.manifests["chars"].get(sprite_id + suf)
			if xe is Dictionary: _more.append([int(xe.get("first", 0)), int(xe.get("n", 0)), sprite_id + suf, null])
		var gear := Hands.worn(c, sprite_id)
		_gear = gear["head"] + "/" + gear["body"]
		if gear["body"] != "":
			_vest_inf = DB.manifests["wear"][gear["body"]]
			_vest = Sprite2D.new()
			_vest.texture = DB.tex("wear/%s.png" % gear["body"])
			_vest.centered = false
			_vest.region_enabled = true
			_vest.modulate = _body.modulate
			var vk := float(_vest_inf.get("s", 1))
			_vest.scale = Vector2(1.0 / vk, 1.0 / vk)
			add_child(_vest)
			_top = _vest
		if gear["head"] != "":
			_helm_inf = Hands.info(gear["head"])
			_helm = Sprite2D.new()
			_helm.texture = DB.tex("hands/%s.png" % gear["head"])
			_helm.region_enabled = true
			_helm.modulate = _body.modulate
			# head models are made for a man of 1.78 m; taller and shorter figures get them a little larger or smaller
			var hk := clampf(float(_trk.get("height", 1.78)) / 1.78, 0.9, 1.3) / float(_helm_inf.get("s", 1))
			_helm.scale = Vector2(hk, hk)
			add_child(_helm)
			_top = _helm
		_hand = Sprite2D.new()
		_hand.region_enabled = true
		_hand.modulate = _body.modulate
		add_child(_hand)
		var keep := _hand_id                          # a rebuild keeps what was in the hand; _sync_hand() then draws the new thing
		_hand_id = "-"
		show_hand(keep)
		if _lamp_on: show_lamp(true)
	_bar = _Bar.new()
	_bar.actor = self
	_bar.position = Vector2(0, -_frame * 0.78)
	add_child(_bar)
	_set_frame(0)
	if _hand != null and not _hand_known:
		_hand_known = true
		_sync_hand.call_deferred(true)                # whoever set this actor up has decided by then whether it is an enemy
	_rising = false
	if rest != "":                                    # rebuilt while it sits: it stays seated
		var r := rest
		rest = ""
		_rest = null
		settle(r, int(_rest_at[0]), _rest_at[1], float(_rest_at[2]), true)
	if veiled:
		veiled = false
		set_veiled(true)

func _mk(sheet: String, anchor: Vector2) -> Sprite2D:
	var t := DB.tex("chars/%s.png" % sheet)
	if t == null: return null
	# "s" in the manifest: the sheet is drawn s times larger than its logical size (2 = high resolution art)
	var k := float(DB.manifests["chars"].get(sheet, {}).get("s", 1))
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.region_enabled = true
	s.offset = -anchor * k
	s.scale = Vector2(1.0 / k, 1.0 / k)
	s.set_meta("k", k)
	s.modulate = Color(1.24, 1.21, 1.16)      # figures are lifted a little against the ground so that they read at a glance
	add_child(s)
	_layers.append(s)
	return s

static var _atlases: Dictionary = {}

static func atlas_of(sprite_id: String) -> Dictionary:
	## Where the pictures of a figure lie whose frames are cut to what is in them and packed into pages (<id>.webp, <id>_p1.webp, ..):
	## "r" has seven numbers for every picture, [page, x, y, w, h, offset x, offset y], in the order facing * cols + column.
	if not _atlases.has(sprite_id):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/chars/%s_a.json" % sprite_id))
		_atlases[sprite_id] = {"cols": int(d["cols"]), "r": PackedInt32Array(d["r"])} if d is Dictionary else {"cols": 1, "r": PackedInt32Array()}
	return _atlases[sprite_id]

func has_anim(nm: String) -> bool:
	return _anims.has(nm)

func anim_time(nm: String) -> float:
	## How many seconds a movement takes from its first picture to its last.
	return float(_anims[nm][1]) / float(_anims[nm][2])

func corpse_col() -> int:
	## The column in which it lies dead on the ground.
	return int(_anims["death"][0]) + int(_anims["death"][1]) - 1

func _cell(col: int) -> void:
	## Shows one picture of an atlas.
	var r: PackedInt32Array = _atlas["r"]
	var i := (facing * int(_atlas["cols"]) + clampi(col, 0, int(_atlas["cols"]) - 1)) * 7
	if i + 7 > r.size(): return
	var pg = _pages[clampi(r[i], 0, _pages.size() - 1)]
	if pg != null and _body.texture != pg: _body.texture = pg
	_body.region_rect = Rect2(r[i + 1] * _pq, r[i + 2] * _pq, r[i + 3] * _pq, r[i + 4] * _pq)
	_body.offset = -_anchor * float(_body.get_meta("k", 1.0)) + Vector2(r[i + 5], r[i + 6]) * _pq

static var _pales: Dictionary = {}

static func _pale(k: float) -> ShaderMaterial:
	## A white coat (0..1) for a sheet that is brown.
	if not _pales.has(k):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/pale.gdshader")
		sm.set_shader_parameter("pale", k)
		_pales[k] = sm
	return _pales[k]

func set_veiled(on: bool) -> void:
	## Stops drawing the figure without touching "visible", which hover, quest marks and the bosses read: somebody in a
	## house is covered by its roof, and stays unseen when that roof is shown thin for a person standing behind the house.
	if veiled == on: return
	veiled = on
	for ch in get_children():
		if ch is CanvasItem and not ch.is_queued_for_deletion(): (ch as CanvasItem).visible = not on
	if not on and (rest != "" or _rising): _rest_show(true)

# ---------------------------------------------------------------- sitting and lying (ext/daily.gd says who, when and where)
const RS := preload("res://scripts/world/restsheet.gd")
const ON_GROUND := ["cross", "fire", "warm", "back", "doze"]        # ways to sit on the ground ...
const ON_SEAT := ["seat", "lean", "talk"]                            # ... and on a bench or chair

func can_rest() -> bool:
	return RS.has("rest_" + String(c.get("sprite", "")), "cross")

func settle(kind: String, face: int, at := Vector2.INF, lift := 0.0, quick := false, ahead := 3.0) -> bool:
	## Sits (ON_GROUND, ON_SEAT) or lies down ("lie") at `at` (metres; INF: where it is), `lift` metres above the ground (a
	## bed, the upper bunk), facing `face` (-1: as before). The hex it stands on does not change. quick: is there at once,
	## without going down to it. False: this figure has no such pictures and goes on standing.
	if dead or not can_rest(): return false
	if _rising: _rise_end()
	var sheet := "rest_" + String(c.get("sprite", ""))
	var pose := kind
	if kind == "lie": pose = ("bunk" if lift > 1.0 else "bed") if lift > 0.0 else ("lie" if posmod(hash(c.get("id", "")), 3) == 0 else "side")
	if not RS.has(sheet, pose): return false
	if face < 0: face = int(_rest_at[0]) if rest != "" else facing
	if at == Vector2.INF: at = _rest_at[1] if rest != "" else MapView.hex_center(hex)
	var fresh := rest == ""
	var stood := position
	if free_move: free_end()
	path = []
	moving = false
	if _rest == null or not is_instance_valid(_rest):
		_ra = RS.make(sheet)
		_rb = RS.make(sheet)
		if _ra == null: return false
		_rest = Node2D.new()
		_rest.modulate = Color(1.24, 1.21, 1.16)
		for sp in [_ra, _rb]:
			if _body != null: sp.self_modulate = _body.self_modulate
			_rest.add_child(sp)
		_rb.visible = false
		add_child(_rest)
	rest = kind
	_rest_at = [posmod(face, 8), at, lift]
	facing = posmod(face, 8)
	# drawn after the bench or bed it is on (map_view.gd sorts those by their far edge): the figure sorts a little in front of its place, `ahead` px
	var up := lift * 58.8
	if ON_SEAT.has(kind): up += 0.45 * 58.8 * maxf(0.0, 1.0 - scale.y)      # a child's feet do not reach the ground
	position = MapView.w2s(at.x, at.y) + Vector2(0, ahead)
	_rto = Vector2(0, -(ahead + up) / maxf(0.1, scale.y))
	_rway = Vector2.ZERO
	_rs = 1.0
	_rq = []
	_rest_show(true)
	if not fresh and not quick:
		if pose != _rpose: _rq = [[pose, 0, 0.6, randf_range(0.4, 2.0)]]
	elif quick or not is_inside_tree():
		_rest_put(pose, 0)
		_rh = randf_range(0.0, 3.0)
	else:
		var way := [["drop", 0, 0.0, 0.16], ["drop", 1, 0.14, 0.08]] if ON_SEAT.has(kind) else [["down", 0, 0.0, 0.16], ["down", 1, 0.16, 0.12]]
		if kind == "lie": way = way + [["up", 0, 0.35, 0.5]] if lift <= 0.0 else []
		_rq = way + [[pose, 0, 0.45 if kind == "lie" else 0.26, randf_range(0.4, 2.0)]]
		_rest_way(stood - (position + _rto * scale))
		var first: Array = _rq.pop_front()
		_rest_put(String(first[0]), int(first[1]))
		_rh = float(first[3]) if first[0] != pose else 1.0
	_rest.position = _rto + _rway
	if kind == "lie":
		_bed_away(quick)
		if is_inside_tree():                                                  # and nobody lies down on the bed of another
			for b in get_tree().get_nodes_in_group("left_beds"):
				if b.get_parent() == get_parent() and b.position.distance_to(MapView.w2s(at.x, at.y)) < 70.0: b.queue_free()
	return true

func _bed_left() -> void:
	## Whoever slept on the ground leaves the bed there, empty: under everybody's feet, where the pictures showed it.
	_bed_away(true)
	var sheet := "rest_" + String(c.get("sprite", ""))
	if float(_rest_at[2]) > 0.0 or not RS.has(sheet, "left") or get_parent() == null: return
	_bed = RS.make(sheet)
	RS.show(_bed, "left", int(_rest_at[0]), 0)
	_bed.position = MapView.w2s(_rest_at[1].x, _rest_at[1].y)
	_bed.scale *= scale
	_bed.z_as_relative = false
	_bed.z_index = -8                                                     # over blood and prints, under people and things
	_bed.modulate = Color(1.24, 1.21, 1.16)
	if _body != null: _bed.self_modulate = _body.self_modulate
	_bed.add_to_group("left_beds")
	get_parent().add_child(_bed)
	var hour := fmod(float(G.state.get("time", 0.0)) / 60.0, 24.0)
	if hour > 5.5 and hour < 19.0:                                        # in the morning it is rolled up after a while
		var tw := _bed.create_tween()
		tw.tween_interval(randf_range(14.0, 30.0))
		tw.tween_property(_bed, "modulate:a", 0.0, 0.5)
		tw.tween_callback(_bed.queue_free)

func _bed_away(quick := true) -> void:
	## Back in it (the pictures of the sleeper bring it along), or it is rolled up.
	if _bed == null: return
	var b := _bed
	_bed = null
	if not is_instance_valid(b): return
	if quick or not is_inside_tree():
		b.queue_free()
		return
	var tw := b.create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(b, "modulate:a", 0.0, 0.25)
	tw.tween_callback(b.queue_free)

func pack_up() -> void:
	## Takes the bed along: the camp is struck.
	_bed_away(false)

func _rest_way(from: Vector2) -> void:
	## The pictures start that far from where they belong and slide there.
	_rway = from / scale
	_rs = 0.0

func _rest_put(pose: String, k: int) -> void:
	## That picture, at once.
	_rpose = pose
	_rk = k
	_rf = 1.0
	RS.show(_ra, pose, int(_rest_at[0]), k)
	_ra.modulate.a = 1.0
	_rb.visible = false

func _rest_tick(dt: float) -> void:
	## Breathing, a turn of the head, the hands to the fire: one picture melts into the next.
	if _rs < 1.0:
		_rs = minf(1.0, _rs + dt / 0.5)
		_rest.position = _rto + _rway * (1.0 - smoothstep(0.0, 1.0, _rs))
	if _rf < 1.0:
		_rf = minf(1.0, _rf + dt / maxf(0.01, _rfs))
		var e := smoothstep(0.0, 1.0, _rf)
		_rb.modulate.a = minf(1.0, e * 2.0)
		_ra.modulate.a = minf(1.0, 2.0 - e * 2.0)
		if _rf >= 1.0:
			var q := _ra
			_ra = _rb
			_rb = q
			_rb.visible = false
			_rest.move_child(_ra, 0)
			_ra.modulate.a = 1.0
		return
	_rh -= dt
	if _rh > 0.0: return
	var nx: Array = []
	if not _rq.is_empty(): nx = _rq.pop_front()
	elif _rising:
		_rise_end()
		return
	else:
		var n: int = RS.count("rest_" + String(c.get("sprite", "")), _rpose)
		if n < 2:
			_rh = 5.0
			return
		var k := (_rk + 1 + randi() % (n - 1)) % n
		if rest == "lie" or rest == "doze": nx = [_rpose, k, randf_range(1.3, 1.7), randf_range(0.1, 0.5)]
		else: nx = [_rpose, k, randf_range(0.6, 1.0), {"talk": randf_range(0.4, 1.8), "warm": randf_range(0.8, 3.0)}.get(rest, randf_range(1.5, 5.5))]
	_rpose = String(nx[0])
	_rk = int(nx[1])
	_rfs = float(nx[2])
	_rh = float(nx[3])
	_rf = 0.0
	RS.show(_rb, _rpose, int(_rest_at[0]), _rk)
	_rb.modulate.a = 0.0
	_rb.visible = true

func get_up(soft := false) -> void:
	## Back on its feet, where its hex is. soft: the way it sat down, in half a second; until then it does not walk.
	if rest == "": return
	var was := rest
	var sat := position + _rest.position * scale if _rest != null and is_instance_valid(_rest) else position
	if was == "lie": _bed_left()
	rest = ""
	if not moving: position = MapView.hex_pos(hex)
	_anim = "idle"
	_t = 0.0
	if soft and not dead and is_inside_tree() and _rest != null and is_instance_valid(_rest) and not (map != null and map.in_combat):
		_rising = true
		_rq = [["drop", 1, 0.14, 0.04], ["drop", 0, 0.14, 0.08]] if ON_SEAT.has(was) else [["down", 1, 0.18, 0.06], ["down", 0, 0.14, 0.08]]
		if was == "lie": _rq = [["up", 0, 0.4, 0.3]] + _rq if float(_rest_at[2]) <= 0.0 else []
		_rh = 0.0
		if _rf < 1.0:                                                   # in the middle of a breath
			_rest_put(_rpose, _rk)
		_rto = Vector2.ZERO
		_rest_way(sat - position)
		_rest.position = _rway
		return
	_rise_end()

func _rise_end() -> void:
	_rising = false
	if _rest != null and is_instance_valid(_rest): _rest.queue_free()
	_rest = null
	_ra = null
	_rb = null
	_rq = []
	_rest_show(false)
	_set_frame(_cur_frame if moving else 0)

func _rest_show(on: bool) -> void:
	for ch in get_children():
		if not (ch is CanvasItem) or ch.is_queued_for_deletion() or ch.has_meta("keep") or ch == _bar: continue
		if ch == _rest: ch.visible = on and not veiled
		elif ch is _Shadow or ch is Sprite2D: ch.visible = not on and not veiled      # (the pictures bring the shadow where they touch the ground)

func rebuild() -> void:
	var f := _cur_frame
	_build()
	_set_frame(f)
	_hand_t = 0.0

# ---------------------------------------------------------------- the thing in the hand
var _hand_known := false
var _lamp: Sprite2D                     # a burning flashlight in the other hand (ext/flashlight.gd)
var _lamp_inf: Dictionary = {}
var _lamp_on := false

func carried() -> String:
	## Hand model of what the figure has in its hand: the player, companions and guards at their post carry their weapon openly.
	## Everybody else, raiders and other enemies too, takes it out only when they attack or are attacked, that is
	## when they join a fight, and puts it away when the fight is over.
	if dead or _trk.is_empty() or c.get("unconscious", false): return ""
	if _ges_hand != "" and not _ges.is_empty(): return _ges_hand
	var hid := Hands.of(c)
	if hid == "": return ""
	if c.get("team", "") == "player" or (String(c.get("ai", "")) == "guard" and not hostile_now and not has_meta("round")): return hid
	if map != null and map.get("combat") != null and map.combat.active and map.combat.order.has(self): return hid
	return ""

func hand_model() -> String:
	return _hand_id

func show_hand(hid: String) -> void:
	## Puts a hand model into the hand at once ("" empties it).
	if _hand == null or hid == _hand_id: return
	_hand_id = hid
	_hand_inf = Hands.info(hid) if hid != "" else {}
	_grip = Hands.grip(_trk, hid) if hid != "" else []
	_two = false
	_mv = ""
	if _hand_inf.is_empty() or _grip.is_empty():
		_hand_id = ""
		_hand.texture = null
		return
	# a rifle, a shotgun, a launcher: both hands, standing and walking too; a pistol, a knife, a club: one hand
	_two = ["gun2", "melee2"].has(String(_hand_inf.get("hold", ""))) and _idle2.size() == 2 and _walk2.size() == 2
	_mv = Hands.move(hid)
	if _mv != "" and cols_of(_mv).is_empty(): _mv = ""
	_hidle = _idle2
	_hwalk = _walk2
	if _two and String(_hand_inf.get("hold", "")) == "melee2" and not cols_of("walk3").is_empty():
		_hidle = cols_of("idle3")
		_hwalk = cols_of("walk3")
	elif _two and _mv == "shoulder" and not cols_of("walk_tube").is_empty():
		_hidle = [int(cols_of("shoulder")[0]), 1]
		_hwalk = cols_of("walk_tube")
	_hand.texture = DB.tex("hands/%s.png" % hid)
	var k := float(_hand_inf.get("s", 1))
	_hand.scale = Vector2(1.0 / k, 1.0 / k)
	_held = _held_for(hid, _hand_inf)
	_hand.material = _held
	_held_key = []
	_place_hand(_cur_frame)

func _held_for(hid: String, inf: Dictionary) -> ShaderMaterial:
	## The material that hides what the hand and the body cover of a thing in the hand, or null: a figure or a thing
	## without a depth sheet is laid over the figure or behind it as a whole.
	if _st < 6 or not inf.has("dz"): return null
	var t := DB.tex("hands/%s_d.png" % hid)
	if t == null: return null
	var m := ShaderMaterial.new()
	m.shader = HELD
	m.set_shader_parameter("held_d", t)
	m.set_shader_parameter("dz", float(inf["dz"]))
	m.set_shader_parameter("k", 1.0 / float(inf.get("s", 1)))
	m.set_shader_parameter("fr", Vector3(_anchor.x, _anchor.y, _frame))
	return m

func _held_set(m: ShaderMaterial, col: int, tr: Array, i: int, turn: float) -> void:
	## Tells that material which frame the body shows and where in it the thing is.
	m.set_shader_parameter("body_d", DB.tex("chars/%s_d.png" % _sheet))
	m.set_shader_parameter("cell", Vector4(col - _sfirst, facing, _sn, 8))
	m.set_shader_parameter("at", Vector2(float(tr[i]), float(tr[i + 1])) * 0.1)
	m.set_shader_parameter("wz", float(tr[i + 4]) * 0.001)
	m.set_shader_parameter("turn", turn)

func show_lamp(on: bool) -> void:
	## A burning flashlight in the left hand. With a long gun in both hands it lies under the barrel, where that hand is.
	_lamp_on = on
	if not on or _hand == null or _trk.is_empty() or dead:
		if _lamp != null:
			_lamp.queue_free()
			_lamp = null
		return
	if _lamp != null: return
	_lamp_inf = Hands.info("lamp")
	var lf = _trk.get("left")
	if _lamp_inf.is_empty() or not (lf is Array) or (lf as Array).is_empty(): return
	_lamp = Sprite2D.new()
	_lamp.region_enabled = true
	_lamp.texture = DB.tex("hands/lamp.png")
	_lamp.modulate = _body.modulate
	var k := float(_lamp_inf.get("s", 1))
	_lamp.scale = Vector2(1.0 / k, 1.0 / k)
	_lheld = _held_for("lamp", _lamp_inf)
	_lamp.material = _lheld
	add_child(_lamp)
	_place_lamp(_cur_frame)

func has_lamp() -> bool:
	return _lamp != null

func _place_lamp(col: int) -> void:
	## Where the left hand is, pointing where a long gun would point from this stance: ahead and a little down.
	var cols := int(_trk.get("cols", XCOL))
	var i := (facing * cols + (col if col < cols else 0)) * _st
	var lf: Array = _trk["left"]
	var g2: Array = lf if _st >= 6 else _trk.get("gun2", [])
	if i + 3 >= lf.size() or i + 3 >= g2.size(): return
	_lamp.position = Vector2(float(lf[i]), float(lf[i + 1])) * 0.1
	var tile := int(g2[i + 2])
	var t := float(_lamp_inf["tile"]) * float(_lamp_inf.get("s", 1))
	_lamp.region_rect = Rect2((tile % Hands.YAWS) * t, (tile / Hands.YAWS) * t, t, t)
	var turn := deg_to_rad(float(lf[i + 5])) if _st >= 6 else 0.0
	_lamp.rotation = turn
	if _lheld != null: _held_set(_lheld, col, lf, i, turn)
	var front := int(lf[i + 3]) == 1
	var li := _lamp.get_index()
	if front and li < _top.get_index(): move_child(_lamp, _top.get_index())
	elif not front and _lheld != null and li < _body.get_index(): move_child(_lamp, _body.get_index())
	elif not front and _lheld != null and li > _body.get_index() + 1: move_child(_lamp, _body.get_index() + 1)
	elif not front and _lheld == null and li > _body.get_index(): move_child(_lamp, _body.get_index())

func _place_hand(col: int) -> void:
	var cols := int(_trk.get("cols", XCOL))
	var i := (facing * cols + (col if col < cols else 0)) * _st
	if i + _st - 1 >= _grip.size(): return
	_hand.position = Vector2(float(_grip[i]), float(_grip[i + 1])) * 0.1
	_hand_tile = int(_grip[i + 2])
	var t := float(_hand_inf["tile"]) * float(_hand_inf.get("s", 1))
	_hand.region_rect = Rect2((_hand_tile % Hands.YAWS) * t, (_hand_tile / Hands.YAWS) * t, t, t)
	# the pictures point in steps of 15 and 30 degrees; the rest is made up by turning the picture
	var turn := deg_to_rad(float(_grip[i + 5])) if _st >= 6 else 0.0
	_hand.rotation = turn
	var front := int(_grip[i + 3]) == 1
	var hi := _hand.get_index()
	if _held != null:
		var key := [col, facing, _sheet]
		if key != _held_key:
			_held_key = key
			_held_set(_held, col, _grip, i, turn)
			var gun: bool = String(_hand_inf.get("hold", "")) == "gun2" and _mv != "shoulder"
			_held.set_shader_parameter("butt", -Hands.tip(_hand_id, _hand_tile).normalized().rotated(turn) if gun else Vector2.ZERO)
		# always over the body, whose depth sheet says what of the thing it covers; behind it all the same means under the vest and the helmet
		if front and hi < _top.get_index(): move_child(_hand, _top.get_index())
		elif not front and hi < _body.get_index(): move_child(_hand, _body.get_index())
		elif not front and hi > _body.get_index() + 1: move_child(_hand, _body.get_index() + 1)
		return
	# before or behind the body: by the order of the children, so that the figure stays one thing for the map's sorting
	if front and hi < _top.get_index(): move_child(_hand, _top.get_index())
	elif not front and hi > _body.get_index(): move_child(_hand, _body.get_index())

func _plain_col(col: int) -> int:
	## The frame of the main sheet that comes closest to one of the further poses.
	var an: Dictionary = _trk.get("anims", {})
	for nm in ["walk2", "walk3", "walk_aim2", "walk_aim1", "walk_tube", "idle2", "idle3"]:
		var e: Array = an.get(nm, [])
		if e.size() == 2 and col >= int(e[0]) and col < int(e[0]) + int(e[1]):
			return int(ANIMS["walk" if String(nm).begins_with("walk") else "idle"][0]) + col - int(e[0])
	return 0

func _place_gear(col: int) -> void:
	## The helmet goes where the head is and turns with it; the vest is a sheet of its own with one picture a frame.
	var cols := int(_trk.get("cols", XCOL))
	var tc := col if col < cols else 0
	if _helm != null:
		var hd: Array = _trk.get("head", [])
		var i := (facing * cols + tc) * 4
		if i + 3 < hd.size():
			_helm.position = Vector2(float(hd[i]), float(hd[i + 1])) * 0.1
			var t := float(_helm_inf["tile"]) * float(_helm_inf.get("s", 1))
			_helm.region_rect = Rect2(int(hd[i + 2]) * t, int(hd[i + 3]) * t, t, t)
	if _vest != null:
		# "rects": for every frame the piece of the sheet that holds the vest and where it lies in the frame
		# (x, y, w, h, dx, dy in the sheet's own pixels; nothing to see = the empty corner of the sheet)
		var vc := int(_vest_inf.get("cols", XCOL))
		var rc: Array = _vest_inf.get("rects", [])
		var wc := col
		if wc >= vc: wc = _plain_col(wc)                # a vest sheet that lacks the further poses
		var j := (facing * vc + wc) * 6
		var q := float(_vest_inf.get("s", 1)) / float(_vest_inf.get("s0", _vest_inf.get("s", 1)))      # texture detail "low": half the pixels
		if j + 5 < rc.size():
			_vest.region_rect = Rect2(float(rc[j]) * q, float(rc[j + 1]) * q, float(rc[j + 2]) * q, float(rc[j + 3]) * q)
			var an: Array = _vest_inf.get("anchor", [72, 112])
			_vest.offset = Vector2(float(rc[j + 4]), float(rc[j + 5])) * q - Vector2(float(an[0]), float(an[1])) * float(_vest_inf.get("s", 1))

func _sync_hand(at_once := false) -> void:
	## Brings the hand in line with what the figure carries: taken out or put away with a movement when it changes.
	if _hand == null: return
	var want := carried()
	if want == _hand_id: return
	if at_once or _lock or moving or veiled or not visible or dead:
		show_hand(want)
	elif want == "":
		play("holster", Callable(), [[2, ""]])
	else:
		play("draw", Callable(), [[0, ""], [1, want]])

func strike(w: Dictionary) -> float:
	## The movement of an attack with weapon "w": a blow, a shot, or a throw whose missile leaves the hand halfway.
	## Returns after how many seconds the blow lands or the shot breaks.
	if (w.get("flags", []) as Array).has("thrown"):
		play("throw", Callable(), [[2, ""]])
		return HIT_T
	var plain := "melee" if w.get("melee", false) else "shoot"
	var mv := _mv
	if _hand_id == "" and plain == "melee" and String(w.get("skill", "")) == "unarmed" and not cols_of("stab").is_empty(): mv = "stab"      # a bare fist or a glove: a straight punch
	play(plain)
	if mv == "" or String(MOVES[mv][2]) != plain:
		var open := Hands.cycle(_hand_id) if plain == "shoot" else ""
		if open != "":                                         # a lever-action rifle: down with the lever, a case flies, up again
			_play_cols(ANIMS["shoot"], [0, 1, 2, 2, 2, 0, 0], float(ANIMS["shoot"][2]))
			_plan = [[3, open], [5, _hand_id]]
		return _hit_t
	_play_cols(cols_of(mv), MOVES[mv][0], float(MOVES[mv][1]))
	return float(MOVES[mv][3])

func reload_move() -> void:
	## The movement of reloading what is in the hand: shells go in one by one, a pistol's magazine is quick, a belt is slow.
	play("reload")
	var k := Hands.reload_kind(_hand_id)
	if RELOADS.has(k) and _xname != "": _play_cols([0, 1], RELOADS[k][0], float(RELOADS[k][1]))

func cols_of(mv: String) -> Array:
	## [first column, frames] of a movement by kind of weapon, [] when this figure's sheets do not hold it.
	var a: Array = _trk.get("anims", {}).get(mv, [])
	if a.size() != 2: return []
	for e in _more:
		if int(a[0]) >= int(e[0]) and int(a[0]) + int(a[1]) <= int(e[0]) + int(e[1]): return a
	return []

func _play_cols(at: Array, order: Array, fps: float) -> void:
	## Replaces the frames of the movement that has just been started: `order` counted from the column at[0].
	if at.is_empty(): return
	var cs: Array = []
	for i in order: cs.append(int(at[0]) + int(i))
	_ov = [cs, cs.size(), fps, false]

func aim_cols() -> Array:
	## [column, frames] of holding up what is in the hand: one-handed for a pistol, at the hip or on the shoulder for
	## heavy guns, drawn back for a blade; walking: with the gun up, where the figure has those frames.
	if _anim == "walk":
		if _mv == "shoulder": return cols_of("walk_tube")
		return cols_of("walk_aim1" if _mv == "shoot1" else "walk_aim2") if (_mv == "shoot1" or (_mv == "" and String(_hand_inf.get("hold", "")) == "gun2")) else []
	if _mv != "": return [int(cols_of(_mv)[0]), 1]
	if ["melee", "melee2", "fist", "palm"].has(String(_hand_inf.get("hold", ""))): return [int(ANIMS["melee"][0]), 1]
	return [AIM_COL, 1]

func use_item(item_id: String) -> void:
	## Shows the figure using something: a bottle, a tin or a dressing comes up in its hands, then the weapon is back.
	if dead or moving or _body == null: return
	play("use", Callable(), [[0, Hands.use_model(item_id)]] if _hand != null else [])

# ---------------------------------------------------------------- with the hands while standing (sheet <id>_s, tools/art_tripo_chars.py --stall)
# name: [frames in their order, frames per second, over and over]. What is laid on a counter lies .96 m high (TOP in the tool).
const GESTURES := {
	"lean": [[2, 2, 2, 2, 2, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0, 1, 2, 2, 2, 2, 2, 3, 4, 4, 4, 4, 4, 4, 3], 4.0, true],
	"sort": [[0, 0, 0, 1, 2, 3, 4, 4, 4, 4, 3, 2, 1], 5.0, true],
	"wipe": [[0, 1, 2, 3, 4, 5], 6.0, true],
	"wave": [[0, 2, 3, 2, 1, 2, 3, 2, 1, 2, 0], 7.0, false],
	"give": [[0, 0, 1, 2, 2, 2, 2, 2, 2, 2, 1, 0], 6.0, false],
	"talk": [[0, 1, 1, 1, 1, 0, 2, 3, 3, 3, 2, 4, 5, 5, 5, 4, 2, 2, 1, 1, 0, 0], 4.0, true],
	"cross": [[0, 0, 0, 0, 1, 1, 1], 2.0, true],
	"look": [[1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 2, 2, 2, 2, 2], 4.0, true],
	"take": [[1, 3, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 4, 4, 3, 1], 4.0, false],
}
const ON_TOP := ["lean", "sort", "wipe", "give", "take"]      # the hands are over the board of the counter
const OVER := preload("res://shaders/over.gdshader")
var gesture_id := ""
var _ges: Array = []
var _ges_hand := ""
var _ges_edge := 0.0
var _ges_front := 0.0
var _over: Node2D                       # what of the figure reaches over the counter in front of it: drawn a second time, over the counter
var _over_s: Sprite2D

func can_gesture() -> bool:
	## Not in a stiff vest whose sheet lacks these poses: it would stand still while the figure leans out of it.
	var c0 := cols_of("lean")
	return not c0.is_empty() and (_vest == null or int(_vest_inf.get("cols", 0)) > int(c0[0]))

func gesture(id: String, edge := 0.0, front := 0.0, held := "") -> bool:
	## Something a figure does with its hands while it stands, until the next one ("" ends it). edge, front: how far ahead of it, in
	## metres, the board of a counter begins and ends (0: no counter). held: the hand model of what it holds meanwhile.
	var had := gesture_id
	gesture_id = ""
	_ges = []
	_ges_edge = 0.0
	if _over != null: _over.visible = false
	if id == "" or dead or rest != "" or not GESTURES.has(id):
		_ges_hand = ""
		if had != "" and _anim == "idle": _t = 0.0
		return false
	var g: Array = GESTURES[id]
	var at := cols_of("look" if id == "take" else id)
	if at.is_empty(): return false
	var cs: Array = []
	for i in g[0]: cs.append(int(at[0]) + int(i))
	_ges = [cs, cs.size(), float(g[1]), bool(g[2])]
	gesture_id = id
	_ges_hand = held
	_ges_edge = edge
	_ges_front = front
	if _anim == "idle": _t = randf() * 2.0 if bool(g[2]) else 0.0
	if _hand != null and not _lock and _hand_id != carried(): show_hand(carried())
	return true

func _over_show() -> void:
	## Arms on a counter: the figure stands behind it and is drawn before it, so its hands would vanish under the board. They are
	## drawn once more on top, and the shader keeps only what lies beyond the edge of the board.
	var on: bool = _ges_edge > 0.0 and _cur_frame >= XCOL and _body != null and _sheet.ends_with("_s") and visible
	if not on:
		if _over != null: _over.visible = false
		return
	if _over == null or not is_instance_valid(_over):
		if get_parent() == null: return
		_over = Node2D.new()
		_over_s = Sprite2D.new()
		_over_s.centered = false
		_over_s.region_enabled = true
		var m := ShaderMaterial.new()
		m.shader = OVER
		_over_s.material = m
		_over.add_child(_over_s)
		get_parent().add_child.call_deferred(_over)
	var k: float = _body.get_meta("k", 1.0)
	var down := 24.0 * (2.0 * _ges_front - 0.2) + 2.0
	_over.visible = true
	_over.position = position + Vector2(0, down)
	_over.scale = scale
	_over_s.texture = _body.texture
	_over_s.region_rect = _body.region_rect
	_over_s.scale = _body.scale
	_over_s.offset = _body.offset - Vector2(0, down / maxf(0.1, scale.y)) * k
	_over_s.modulate = _body.modulate
	_over_s.self_modulate = _body.self_modulate
	var sm: ShaderMaterial = _over_s.material
	sm.set_shader_parameter("body_d", DB.tex("chars/%s_d.png" % _sheet))
	sm.set_shader_parameter("cell", Vector4(_cur_frame - _sfirst, facing, _sn, 8))
	sm.set_shader_parameter("fr", Vector3(_anchor.x, _anchor.y, _frame))
	sm.set_shader_parameter("dir", Vector2.from_angle(facing * PI / 4.0))
	sm.set_shader_parameter("edge", _ges_edge)

func _exit_tree() -> void:
	if _over != null and is_instance_valid(_over): _over.queue_free()
	_over = null

func muzzle() -> Vector2:
	## Where a shot leaves, in the actor's own coordinates: the tip of the weapon in the hand, else chest height.
	if _hand != null and _hand_id != "": return _hand.position + Hands.tip(_hand_id, _hand_tile).rotated(_hand.rotation)
	var dirv := MapView.w2s(cos(facing * PI / 4.0), sin(facing * PI / 4.0)).normalized()
	return Vector2(0, -_frame * 0.42) + dirv * 30.0

var _cur_frame := 0
var _anims: Dictionary = ANIMS          # the movements of this figure: its own where the manifest has "anims"
var _hit_t := HIT_T                     # when its blow lands (manifest "hit_t")
var _atlas: Dictionary = {}             # see atlas_of(); empty for a figure on an even grid
var _pages: Array = []
var _pq := 1.0                          # half with the low texture option
var _run: Array = []                    # manifest "run": [first column, frames] of a gallop, used when the actor moves fast
var _graze: Array = []                  # manifest "graze": [first column, frames]
var _listen: Array = []                 # manifest "listen": [first column, frames]: now and then it raises its head and looks about
var _ear := 0.0                         # seconds until it does so again; below 0 it is at it
const EAR_FPS := 1.8
func stroll() -> float:
	## how fast it goes about when nothing is the matter, metres per second: about three steps in two seconds, if the sheet says how long they are
	return 2.2 if _stride.is_empty() else clampf(float(_stride[0]) * 1.5, 0.7, 2.2)
const RUN_FROM := 4.0                   # hexes per second from which an animal with a run cycle gallops
var _walk_fi := -1                      # last frame of the walk cycle that was shown
var _stride: Array = []                 # metres covered in one round of the legs, walking and running, if the sheet says so: then no foot slides
const WALK_REF := 3.25                  # hexes per second at which the walk cycle plays at its drawn speed
func _set_frame(col: int) -> void:
	_cur_frame = col
	var x := col >= _own
	var bc := 0 if x else col              # layers and figures without extra poses stand still meanwhile
	for s in _layers:
		if s == _body and not _atlas.is_empty(): _cell(col); continue
		var k: float = s.get_meta("k", 1.0)
		s.region_rect = Rect2(bc * _frame * k, facing * _frame * k, _frame * k, _frame * k)
	if _body != null:
		# the sheet that holds this column: the figure's own, <id>_x or one of the further ones; each is loaded when first shown
		var want: Texture2D = _btex
		var first := -1
		_sheet = String(c.get("sprite", "m_villager"))
		_sfirst = 0
		if x and _xname != "" and col < XCOL + XN:
			if _xtex == null and _xname != "": _xtex = DB.tex("chars/%s.png" % _xname)
			if _xtex != null:
				want = _xtex
				first = XCOL
				_sheet = _xname
				_sfirst = first
		elif x:
			for e in _more:
				if col >= int(e[0]) and col < int(e[0]) + int(e[1]):
					if e[3] == null: e[3] = DB.tex("chars/%s.png" % String(e[2]))
					if e[3] != null:
						want = e[3]
						first = int(e[0])
						_sheet = String(e[2])
						_sfirst = first
		if want != null and _atlas.is_empty() and _body.texture != want:
			_body.texture = want
			_sn = maxi(1, int(round(want.get_width() / (_frame * float(_body.get_meta("k", 1.0))))))
		if first >= 0:
			var k: float = _body.get_meta("k", 1.0)
			_body.region_rect = Rect2((col - first) * _frame * k, facing * _frame * k, _frame * k, _frame * k)
	if _helm != null or _vest != null: _place_gear(col)
	if _over != null or _ges_edge > 0.0: _over_show()
	if _hand != null and _hand_id != "": _place_hand(col)
	if _lamp != null: _place_lamp(col)

func play(anim: String, on_done := Callable(), plan: Array = []) -> void:
	if dead and anim != "death": return
	if rest != "": get_up()
	elif _rising: _rise_end()
	if _plan.size() > 0: show_hand(String(_plan[-1][1]))      # a movement that is cut short still ends with the right thing in the hand
	_anim = anim; _t = 0.0
	_ov = []
	_lock = not _anims[anim][3]
	_on_done = on_done
	_plan = plan
	if anim == "death": show_hand("")

func face_to(target_world: Vector2) -> void:
	var d := target_world - MapView.hex_center(hex)
	if d.length() < 0.01: return
	facing = posmod(int(round(atan2(d.y, d.x) / (PI / 4.0))), 8)
	_set_frame(_cur_frame)

func face_hex(h: Vector2i) -> void:
	face_to(MapView.hex_center(h))

func _process(dt: float) -> void:
	if _body == null:
		# no sprite sheet (missing art): still move and finish animations, otherwise everything waiting on this actor hangs
		if _lock:
			_lock = false
			var cb0 := _on_done
			_on_done = Callable()
			if cb0.is_valid(): cb0.call()
		if moving and not free_move:
			_mt += dt * speed * pace      # A14
			if _mt >= 1.0:
				position = _to; moving = false; step_done.emit(); _next_step()
			else: position = _from.lerp(_to, _mt)
		return
	if rest != "" and (moving or dead): get_up()
	if rest != "" or _rising:
		_rest_tick(dt)
		if bark_t > 0: bark_t -= dt
		return
	var a: Array = _anims[_anim]
	var aw: Array = aim_cols() if (aim_pose and _hand_id != "" and (_anim == "idle" or _anim == "walk")) else []
	if not _ges.is_empty() and _anim == "idle" and not moving and not aim_pose: a = _ges
	elif not _ov.is_empty() and _lock: a = _ov
	elif aw.size() == 2: a = [aw[0], aw[1], a[2], true]
	elif _two and _anim == "idle": a = [_hidle[0], _hidle[1], a[2], true]
	elif _two and _anim == "walk": a = [_hwalk[0], _hwalk[1], a[2], true]
	elif _two and _anim == "hit" and String(_hand_inf.get("hold", "")) == "gun2" and not cols_of("hit2").is_empty(): a = [cols_of("hit2")[0], a[1], a[2], false]
	if _anim == "walk" and moving and _run.size() >= 2 and speed * pace >= RUN_FROM: a = [int(_run[0]), int(_run[1]), float(_run[2]) if _run.size() > 2 else 12.0, true]
	elif _anim == "graze" and _graze.size() == 2: a = [_graze[0], _graze[1], 1.5, true]
	elif _listen.size() >= 2 and not (map != null and map.in_combat):
		if _anim != "idle": _ear = maxf(_ear, 3.0)
		else:
			var was := _ear
			_ear -= dt
			if _ear <= 0.0:
				if was > 0.0: _t = 0.0
				var ef := float(_listen[2]) if _listen.size() > 2 else EAR_FPS
				if _ear < -float(_listen[1]) / ef: _ear = randf_range(5.0, 13.0); _t = 0.0
				else: a = [int(_listen[0]), int(_listen[1]), ef, true]
	if _anim == "walk" and moving:
		# the legs keep time with the ground covered: slower when walking or sneaking, quicker when running
		if _stride.size() == 2:
			var gallop := a[0] is int and not _run.is_empty() and int(a[0]) == int(_run[0])
			_t += dt * clampf(speed * pace / maxf(0.2, float(_stride[1 if gallop else 0])) * float(a[1]) / float(a[2]), 0.35, 2.0)
		elif free_move: _t += dt * clampf(free_speed / WALK_REF, 0.45, 1.25) * (-1.0 if free_back else 1.0)
		else: _t += dt * clampf(speed * pace * (0.55 if sneaking else 1.0) / WALK_REF, 0.6, 1.25)
	else:
		_t += dt
	var fi := int(floor(_t * float(a[2])))
	if a[3]:
		fi = posmod(fi, int(a[1]))
		if _anim == "walk" and moving and fi != _walk_fi:
			if fi % maxi(1, int(a[1]) / 2) == 0: footfall.emit()
			_walk_fi = fi
	elif fi >= int(a[1]):
		fi = int(a[1]) - 1
		if not _ges.is_empty() and not _lock:
			gesture("")
			return
		if _lock:
			_lock = false
			_ov = []
			var cb := _on_done
			_on_done = Callable()
			_plan = []
			if _anim != "death":
				_anim = "walk" if moving else "idle"; _t = 0.0
				_sync_hand(true)
			if cb.is_valid(): cb.call()
	while _plan.size() > 0 and fi >= int(_plan[0][0]):
		show_hand(String(_plan[0][1]))
		_plan.pop_front()
	_set_frame(int(a[0][fi]) if a[0] is Array else int(a[0]) + fi)
	if _hand != null and not _lock and not dead:
		_hand_t -= dt
		if _hand_t <= 0.0:
			_hand_t = 0.2
			_sync_hand()
			if c.get("team", "") == "player" or c.get("show_gear", false):      # a helmet or vest put on or taken off by anything
				var g := Hands.worn(c, String(c.get("sprite", "")))
				if String(g["head"]) + "/" + String(g["body"]) != _gear: rebuild()
	if moving and not free_move:
		_mt += dt * speed * pace * (0.55 if sneaking else 1.0)      # A14: pace
		if _mt >= 1.0:
			position = _to
			moving = false
			step_done.emit()
			_next_step()
		else:
			position = _from.lerp(_to, _mt)
	if bark_t > 0:
		bark_t -= dt

func walk(p: Array) -> void:
	if free_move: free_end()
	if rest != "" and not p.is_empty(): get_up(true)
	path = p
	if not moving: _next_step()

func stop() -> void:
	path = []
	stop_n += 1

func turn_to(f: int) -> void:
	## Face one of the eight ways at once.
	f = posmod(f, 8)
	if f == facing: return
	facing = f
	_set_frame(_cur_frame)

func free_walk(world: Vector2, sp: float, back := false) -> void:
	## ext/freemove.gd walks the figure directly: `world` is where the feet are now (metres), `sp` how fast it goes
	## (metres per second, 0 = it stands), `back` = it goes against the way it faces. The hex is the caller's business.
	if rest != "": get_up()
	elif _rising: _rise_end()
	free_move = true
	path = []
	position = MapView.w2s(world.x, world.y)
	free_speed = sp
	free_back = back
	moving = sp > 0.3
	if _lock or dead: return
	var want := "walk" if moving else "idle"
	if _anim != want and (_anim == "walk" or _anim == "idle"):
		_anim = want
		_t = 0.0

func free_end() -> void:
	## The keys let go of the figure: it stands where it is, and paths, swaps and teleports work as ever.
	if not free_move: return
	free_move = false
	free_speed = 0.0
	free_back = false
	moving = false
	if _anim == "walk" and not _lock:
		_anim = "idle"
		_t = 0.0

func _next_step() -> void:
	if dead: return
	while path.size() > 0:
		var n: Vector2i = path[0]
		var px = map.ext.get("pathing")                 # A14: friends make way (swap places), keyed doors open on the way
		if px != null: px.before_step(self, n)
		if map.actor_at(n) != null and map.actor_at(n) != self:
			path = []
			break
		if not map.can_step(self, n):
			path = []
			break
		path.pop_front()
		map.move_actor(self, n)
		pace = px.pace(self, n) if px != null else 1.0     # A14: floor and gait
		_from = position
		_to = MapView.hex_pos(n)
		_mt = 0.0
		moving = true
		face_to(MapView.hex_center(n) * 2.0 - MapView.hex_center(hex))
		var d := MapView.hex_center(n) - MapView.s2w(_from)
		if d.length() > 0.01:
			facing = posmod(int(round(atan2(d.y, d.x) / (PI / 4.0))), 8)
		if _anim != "walk" and not _lock:
			_anim = "walk"; _t = 0.0
		return
	if not moving:
		if _anim == "walk" and not _lock:
			_anim = "idle"; _t = 0.0
		call_deferred("emit_signal", "arrived")

func shift_to(h: Vector2i) -> void:
	## A14: one visible step onto a hex the map has already given to this actor (somebody swapped places with it).
	if free_move: free_end()
	path = []
	_from = position
	_to = MapView.hex_pos(h)
	_mt = 0.0
	pace = 1.0
	if speed < 3.0: speed = 4.4
	moving = true
	var d := MapView.hex_center(h) - MapView.s2w(_from)
	if d.length() > 0.01:
		facing = posmod(int(round(atan2(d.y, d.x) / (PI / 4.0))), 8)
	if _anim != "walk" and not _lock:
		_anim = "walk"; _t = 0.0

func teleport(h: Vector2i) -> void:
	if free_move: free_end()
	if rest != "": get_up()
	elif _rising: _rise_end()
	map.move_actor(self, h)
	position = MapView.hex_pos(h)
	moving = false
	path = []

func die() -> void:
	if dead: return
	if rest != "": get_up()
	elif _rising: _rise_end()
	dead = true
	moving = false
	path = []
	_lock = false
	z_index = 0
	var df: Dictionary = DB.manifests["chars"].get(String(c.get("sprite", "")), {}).get("die_face", {})      # seen from some sides a beast on its flank looks as if it stood: it falls the other way
	if df.has(str(facing)): facing = int(df[str(facing)])
	play("death")
	if _bar: _bar.queue_redraw()

func float_text(text: String, color := Color.WHITE) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UI.f_condb)
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.z_index = 100
	l.position = position + Vector2(-20 + randf_range(-10, 10), -_frame * 0.8 * scale.y)
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 46, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.tween_callback(l.queue_free)

func bark(text: String) -> void:
	if bark_t > 0: return
	bark_t = 4.0
	var l := Label.new()
	l.text = text.replace("*", "")             # *stress* is for books and dialogues, a label would show the stars
	l.add_theme_font_override("font", UI.f_cond)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("e8e2c8"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(260, 0)
	l.z_index = 100
	l.position = position + Vector2(-130, -_frame * (0.85 if rest == "" else (0.4 if rest == "lie" else (0.56 if ON_GROUND.has(rest) else 0.68))) * scale.y - 24)
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func flash() -> void:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 10:
		var ang := i * TAU / 10.0
		pts.append(Vector2(cos(ang), sin(ang)) * (14.0 if i % 2 == 0 else 5.0))
	p.polygon = pts
	p.color = Color(1.0, 0.86, 0.5, 0.95)
	p.position = muzzle()
	var mat := CanvasItemMaterial.new(); mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = mat
	add_child(p)
	var tw := p.create_tween()
	tw.tween_property(p, "scale", Vector2(1.6, 1.6), 0.07)
	tw.tween_callback(p.queue_free)
	map.flash_light(position + Vector2(0, -50), Color(1.0, 0.8, 0.5), 0.12)

func head_pos() -> Vector2:
	return position + Vector2(0, -_frame * 0.62 * scale.y)

func screen_rect() -> Rect2:
	var w := _frame * 0.3 * scale.x
	var h := _frame * 0.72 * scale.y
	if dead: return Rect2(position.x - w, position.y - h * 0.3, w * 2, h * 0.45)
	if rest == "lie": return Rect2(position.x - w * 1.3, position.y - h * 0.42 - float(_rest_at[2]) * 58.8, w * 2.6, h * 0.62)
	if rest != "": return Rect2(position.x - w * 0.6, position.y - h * 0.72, w * 1.2, h * 0.86)
	return Rect2(position.x - w * 0.5, position.y - h, w, h + 8)

func refresh_bar() -> void:
	if _bar: _bar.queue_redraw()

func set_highlight(on: bool, col := Color(1, 1, 1)) -> void:
	if _body:
		modulate = col.lerp(Color.WHITE, 0.55) * 1.25 if on else Color.WHITE

class _Shadow extends Node2D:
	var r := 16.0
	static var _soft: GradientTexture2D
	func _draw() -> void:
		if _soft == null:                                                 # one soft spot for everybody: rings show on snow
			var g := Gradient.new()
			g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
			g.colors = PackedColorArray([Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.32), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.0)])
			_soft = GradientTexture2D.new()
			_soft.gradient = g
			_soft.fill = GradientTexture2D.FILL_RADIAL
			_soft.fill_from = Vector2(0.5, 0.5)
			_soft.fill_to = Vector2(1.0, 0.5)
			_soft.width = 64
			_soft.height = 64
		var q := r * 1.18
		draw_texture_rect(_soft, Rect2(-q, -q * 0.5, q * 2.0, q), false)

class _Bar extends Node2D:
	var actor
	func _draw() -> void:
		if actor == null or actor.dead or actor.map == null: return
		if not actor.map.in_combat and not actor.map.hover_actor == actor: return
		var mx := float(Rules.max_hp(actor.c))
		var f := clampf(float(actor.c.get("hp", 0)) / mx, 0.0, 1.0)
		var col := Color("d8402e") if actor.hostile_now else (Color("4dc46a") if actor.c.get("team", "") == "player" else Color("d9c14a"))
		draw_rect(Rect2(-19, -3, 38, 5), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(-18, -2, 36.0 * f, 3), col)
