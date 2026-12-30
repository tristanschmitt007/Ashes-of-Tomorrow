class_name Actor
extends Node2D
## A character on the map: layered sprite sheet, hex position, movement and animation.

signal arrived
signal step_done
signal footfall                         # a foot comes down in the walk cycle (frames 0 and 4 of 8): the moment for a step sound

const ANIMS := {"idle": [0, 4, 3.0, true], "walk": [4, 8, 11.0, true], "melee": [12, 4, 10.0, false], "shoot": [16, 3, 9.0, false], "hit": [19, 2, 7.0, false], "death": [21, 5, 8.0, false],
	"graze": [0, 4, 3.0, true]}      # animals whose sheet has a "graze" block in the manifest play that, the others stand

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

func setup(m, chr: Dictionary, h: Vector2i, placement: Dictionary = {}) -> void:
	map = m; c = chr; hex = h; def = placement
	id = placement.get("id", chr.get("id", ""))
	home = h
	facing = int(placement.get("face", randi() % 8))
	position = MapView.hex_pos(h)
	dead = int(c.get("hp", 1)) <= 0
	_build()
	if dead: _set_frame(25)

func _build() -> void:
	for ch in get_children(): ch.queue_free()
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
	_run = man.get("run", [])
	_graze = man.get("graze", [])
	var anchor := Vector2(man["anchor"][0], man["anchor"][1])
	_body = _mk(sprite_id, anchor)
	sh.r = _frame * 0.11 * float(c.get("scale", 1.0))
	if _body == null:
		return
	if c.has("tint"): _body.self_modulate = Color(c["tint"])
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
	_bar = _Bar.new()
	_bar.actor = self
	_bar.position = Vector2(0, -_frame * 0.78)
	add_child(_bar)
	_set_frame(0)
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

func set_veiled(on: bool) -> void:
	## Stops drawing the figure without touching "visible", which hover, quest marks and the bosses read: somebody in a
	## house is covered by its roof, and stays unseen when that roof is shown thin for a person standing behind the house.
	if veiled == on: return
	veiled = on
	for ch in get_children():
		if ch is CanvasItem and not ch.is_queued_for_deletion(): (ch as CanvasItem).visible = not on

func rebuild() -> void:
	var f := _cur_frame
	_build()
	_set_frame(f)

var _cur_frame := 0
var _run: Array = []                    # manifest "run": [first column, frames] of a gallop, used when the actor moves fast
var _graze: Array = []                  # manifest "graze": [first column, frames]
const RUN_FROM := 4.0                   # hexes per second from which an animal with a run cycle gallops
var _walk_fi := -1                      # last frame of the walk cycle that was shown
const WALK_REF := 3.25                  # hexes per second at which the walk cycle plays at its drawn speed
func _set_frame(col: int) -> void:
	_cur_frame = col
	for s in _layers:
		var k: float = s.get_meta("k", 1.0)
		s.region_rect = Rect2(col * _frame * k, facing * _frame * k, _frame * k, _frame * k)

func play(anim: String, on_done := Callable()) -> void:
	if dead and anim != "death": return
	_anim = anim; _t = 0.0
	_lock = not ANIMS[anim][3]
	_on_done = on_done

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
		if moving:
			_mt += dt * speed * pace      # A14
			if _mt >= 1.0:
				position = _to; moving = false; step_done.emit(); _next_step()
			else: position = _from.lerp(_to, _mt)
		return
	var a: Array = ANIMS[_anim]
	if _anim == "walk" and moving and _run.size() == 2 and speed * pace >= RUN_FROM: a = [_run[0], _run[1], 12.0, true]
	elif _anim == "graze" and _graze.size() == 2: a = [_graze[0], _graze[1], 1.5, true]
	if _anim == "walk" and moving:
		# the legs keep time with the ground covered: slower when walking or sneaking, quicker when running
		_t += dt * clampf(speed * pace * (0.55 if sneaking else 1.0) / WALK_REF, 0.6, 1.25)
	else:
		_t += dt
	var fi := int(_t * float(a[2]))
	if a[3]:
		fi = fi % int(a[1])
		if _anim == "walk" and moving and fi != _walk_fi:
			if fi % 4 == 0: footfall.emit()
			_walk_fi = fi
	elif fi >= int(a[1]):
		fi = int(a[1]) - 1
		if _lock:
			_lock = false
			var cb := _on_done
			_on_done = Callable()
			if _anim != "death":
				_anim = "walk" if moving else "idle"; _t = 0.0
			if cb.is_valid(): cb.call()
	_set_frame(int(a[0]) + fi)
	if moving:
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
	path = p
	if not moving: _next_step()

func stop() -> void:
	path = []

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
	map.move_actor(self, h)
	position = MapView.hex_pos(h)
	moving = false
	path = []

func die() -> void:
	if dead: return
	dead = true
	moving = false
	path = []
	_lock = false
	z_index = 0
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
	l.text = text
	l.add_theme_font_override("font", UI.f_cond)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", Color("e8e2c8"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(260, 0)
	l.z_index = 100
	l.position = position + Vector2(-130, -_frame * 0.85 * scale.y - 24)
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)

func flash() -> void:
	var dirv := MapView.w2s(cos(facing * PI / 4.0), sin(facing * PI / 4.0)).normalized()
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 10:
		var ang := i * TAU / 10.0
		pts.append(Vector2(cos(ang), sin(ang)) * (14.0 if i % 2 == 0 else 5.0))
	p.polygon = pts
	p.color = Color(1.0, 0.86, 0.5, 0.95)
	p.position = Vector2(0, -_frame * 0.42) + dirv * 30.0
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
	return Rect2(position.x - w * 0.5, position.y - h, w, h + 8)

func refresh_bar() -> void:
	if _bar: _bar.queue_redraw()

func set_highlight(on: bool, col := Color(1, 1, 1)) -> void:
	if _body:
		modulate = col.lerp(Color.WHITE, 0.55) * 1.25 if on else Color.WHITE

class _Shadow extends Node2D:
	var r := 16.0
	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		for i in 4:
			draw_circle(Vector2.ZERO, r * (1.0 - i * 0.18), Color(0, 0, 0, 0.11))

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
