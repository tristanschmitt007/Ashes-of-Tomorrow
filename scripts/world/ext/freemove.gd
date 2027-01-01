extends Node
## Map extension "freemove" (G.mapview.ext["freemove"]): walking with W A S D and aiming with the right mouse button.
##
## Walking. While one of the four keys is held and no fight is on, the player's figure is moved directly instead of
## along a path: W is up the screen, S down, A left, D right, two keys together go along the tiles, so that all eight
## key directions are the eight ways a figure can face. The speed follows the keys softly (ACCEL, BRAKE), the figure
## turns an eighth at a time (TURN), slides along walls and people who do not make way, and never comes nearer to
## anything solid than RADIUS. Pace by floor and gait is the one of a click-walk (ext/pathing.gd pace()): G switches
## walking and running, Shift held is the other gait, sneaking is slower.
##
## The rules of the game still count hexes. The hex of the figure is the one under its feet; every time that changes
## the same things happen as on a step of a path: friends make way, a door opens, Actor.step_done is emitted (triggers,
## exits, noise). A click-walk, a swap, a teleport or a fight takes the figure back (Actor.free_end). A trigger or a
## script that halts the player (Actor.stop) halts this walk too, and the keys must be let go once.
##
## Aiming. With a weapon in the hand the right mouse button held raises it: the figure faces the cursor, also while it
## walks (slower, AIM_K; against the way it faces the legs step backwards), the camera leans towards the cursor, and a
## reticle shows the chance to hit whoever is under it. A left click then attacks that one, hostile or not, which
## opens the fight in turns as every first shot does; a click on nothing does nothing. A short right click (under TAP
## seconds) still looks at what is under the cursor. Only what shoots or is thrown can be aimed (aims()): with a blade, a
## club or bare hands the right button only looks; attack mode (B) and FOCUS (V) strike somebody who is not hostile.
##
## E (use_near) uses what is nearest in reach, things in front of the figure first: a thing, a body, somebody to talk to.
##
## Public: active, aiming, keys(), world_dir(keys), lead() (camera), aim_press() / aim_release() / fire() (MapView's
## mouse buttons), use_near(), armed(), aims(), pos() (where the feet are, metres), step(dt) (tests drive it by hand),
## test_keys / test_mouse (tests: the keys and the cursor).

const Hands = preload("res://scripts/systems/hands.gd")

const RUN := 4.6               # metres per second at a run on firm ground, as on a click-walk (ext/pathing.gd RUN_SPEED)
const ACCEL := 30.0            # metres per second gained in a second when starting and turning
const BRAKE := 42.0            # ... lost when the keys are let go
const RADIUS := 0.3            # the middle of the figure keeps this far from solid tiles; more than a quarter, so the hex under the feet is never a blocked one
const BODY := 0.72             # ... and this far from the feet of somebody who does not make way: just more than the
                               # far corner of a hex, so the figure goes round a person in a curve and never onto their hex
const SUB := 0.15              # longest way in one collision step, metres
const TURN := 0.05             # seconds an eighth of a turn takes
const AIM_K := 0.6             # pace with the weapon up
const SNEAK_K := 0.55          # pace while sneaking, as in Actor
const TAP := 0.22              # a right click shorter than this still looks at things
const LEAD := 56.0             # camera look-ahead in pixels, as for click-walks
const AIM_LEAD := 0.22         # part of the cursor's distance from the middle of the screen the camera leans while aiming
const AIM_LEAD_MAX := 170.0
const AIM_H := 46.0            # pixels from the feet to the chest

var map
var active := false            # the keys steer the figure now
var aiming := false            # right button held with something in the hand that can be aimed
var test_keys = null           # tests: Vector2(right - left, down - up) instead of the keyboard
var test_mouse = null          # tests: the cursor, in map coordinates (pixels)
var bumps := 0                 # how often a hex could not be entered on this map (tests)
var steps := 0                 # hexes entered on this map (tests)

var _w := Vector2.ZERO         # where the feet are, metres
var _v := Vector2.ZERO         # metres per second
var _turn_t := 0.0
var _stop_n := 0
var _wait_release := false     # halted from outside: the keys must be let go once
var _aim_t := 0.0
var _door_t := 0.0
var _fight := false            # a fight was on in the last frame
var _ov: Node2D

func attach(m) -> void:
	map = m
	if map.player != null: _stop_n = map.player.stop_n
	_ov = _Ov.new()
	_ov.fm = self
	_ov.z_index = 3000
	map.add_child(_ov)

# ---------------------------------------------------------------- input
func keys() -> Vector2:
	if test_keys != null: return test_keys
	return Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))

static func world_dir(k: Vector2) -> Vector2:
	## Direction on the ground for keys (right - left, down - up): screen right is +x -y there, screen down +x +y.
	var d := Vector2(k.x + k.y, k.y - k.x)
	return d.normalized() if d != Vector2.ZERO else d

static func face_of(d: Vector2) -> int:
	return posmod(int(round(atan2(d.y, d.x) / (PI / 4.0))), 8)

func mouse() -> Vector2:
	return test_mouse if test_mouse != null else map.mouse_world()

func armed() -> bool:
	return Rules.weapon_inst(G.player) != null

func aims() -> bool:
	## Can what is in the hand be aimed? Guns, bows and everything that is thrown; not knives, clubs, spears and fists.
	if not armed(): return false
	var w: Dictionary = Rules.weapon(G.player)
	return not bool(w.get("melee", false)) or (w.get("flags", []) as Array).has("thrown")

func pos() -> Vector2:
	return _w if active else MapView.s2w(map.player.position)

func lead() -> Vector2:
	## What the camera adds to the player's position: a little ahead of the walk, and towards the cursor while aiming.
	var out := Vector2.ZERO
	if active and _v.length() > 0.3:
		out = MapView.w2s(_v.x, _v.y).normalized() * LEAD * clampf(_v.length() / RUN, 0.0, 1.0)
	if aiming and is_inside_tree() and test_mouse == null:
		var vp := get_viewport()
		var off: Vector2 = ((vp.get_mouse_position() - vp.get_visible_rect().size * 0.5) / map.cam.zoom).rotated(-map.lean)
		out += (off * AIM_LEAD).limit_length(AIM_LEAD_MAX)
	return out

# ---------------------------------------------------------------- aiming
func aim_press() -> bool:
	## Right button down. True: the weapon goes up, and the caller does not look at things yet.
	if map == null or map.player == null or map.in_combat or map.paused or map.player.dead or not aims(): return false
	aiming = true
	_aim_t = 0.0
	return true

func aim_release() -> bool:
	## Right button up. True: it was only a tap, the caller looks at what is under the cursor.
	if not aiming: return false
	aiming = false
	if map.player != null: map.player.aim_pose = false
	return _aim_t < TAP

func fire() -> bool:
	## Left click with the weapon up: attack whoever is under the cursor. That opens the fight (in turns).
	var m = map
	var a = m.hover_actor
	if a == null or a.dead or a.c.get("team", "") == "player": return true      # nothing to shoot at: no walk either
	var why: String = m.combat.can_attack(m.player, a)
	if why != "":
		G.say(why, "bad")
		return true
	_halt()
	m.attack_mode = true
	m._click()
	m.attack_mode = false
	return true

# ---------------------------------------------------------------- E: use what is near
func use_near() -> bool:
	var m = map
	if m == null or m.player == null or m.in_combat or m.paused or m.player.dead: return false
	var p = m.player
	var px = m.ext.get("pathing")
	var at: Vector2 = pos()
	var fw := Vector2(cos(p.facing * PI / 4.0), sin(p.facing * PI / 4.0))
	var best = null
	var kind := ""
	var bd := 1e9
	for pid in m.props:
		var pr: Dictionary = m.props[pid]
		if pr["node"] == null or not m._interactive(pr["def"]): continue
		if not (px.touches(p.hex, pr) if px != null else m._prop_dist(pr) <= 1): continue
		var c := Vector2(float(pr["def"]["x"]) + 0.5, float(pr["def"]["y"]) + 0.5)
		for t in pr["tiles"]:
			var tc := Vector2(t.x + 0.5, t.y + 0.5)
			if tc.distance_to(at) < c.distance_to(at): c = tc
		var d := c.distance_to(at) + (1.0 if (c - at).dot(fw) < -0.1 else 0.0)
		if d < bd:
			bd = d; best = pr; kind = "prop"
	for a in m.actors:
		if a == p or not a.visible: continue
		var hd: int = MapView.hex_dist(p.hex, a.hex)
		if a.dead:
			if hd > 1 or (a.c.get("inv", []).is_empty() and a.c.get("eq", {}).is_empty()): continue
		elif a.hostile_now or a.c.get("asleep", false) or hd > 2 or (hd > 1 and not m.los(p.hex, a.hex)): continue
		var c2: Vector2 = MapView.s2w(a.position)
		var d2 := c2.distance_to(at) + (1.0 if (c2 - at).dot(fw) < -0.1 else 0.0) + (0.0 if a.dead else 0.4)
		if d2 < bd:
			bd = d2; best = a; kind = "body" if a.dead else "talk"
	if best == null:
		G.say("Nothing in reach to use.", "dim")
		return false
	_halt()
	if kind == "prop":
		var tiles: Array = best["tiles"]
		if tiles.size() > 0 and tiles[0] != p.hex: p.face_hex(tiles[0])
		m.interact(best)
	elif kind == "body":
		p.face_hex(best.hex)
		m._loot_actor(best)
	else:
		m.talk(best)
	return true

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	step(dt)

func step(dt: float) -> void:
	var m = map
	if m == null or m.player == null: return
	var p = m.player
	if p.dead or m.in_combat:
		if active: _settle()
		elif not _fight and not p.dead: _center(p)      # stood off the middle when the fight began
		if aiming: aim_release()
		_fight = true
		return
	_fight = false
	if active and not p.free_move:           # a click-walk, a swap or a teleport took the figure
		active = false
		_v = Vector2.ZERO
	if m.paused:
		if active and _v != Vector2.ZERO:
			_v = Vector2.ZERO
			p.free_walk(_w, 0.0)
		return
	var k := keys()
	if p.stop_n != _stop_n:                  # halted by a trigger, a script or an arrival
		_stop_n = p.stop_n
		if active:
			_v = Vector2.ZERO
			_wait_release = k != Vector2.ZERO
	if _wait_release:
		if k == Vector2.ZERO: _wait_release = false
		k = Vector2.ZERO
	if aiming:
		_aim_t += dt
		if not aims() or (test_mouse == null and test_keys == null and _aim_t > 0.1 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
			aim_release()                      # the release went to a window, or the weapon was put away
	var px = m.ext.get("pathing")
	if not active:
		if k == Vector2.ZERO:
			_stand(p, dt)
			return
		_begin(p, px)
		if not is_instance_valid(p) or m.player != p or not p.free_move or m.paused or m.in_combat or p.stop_n != _stop_n: return
	if px != null and test_keys == null: px._flip = Input.is_key_pressed(KEY_SHIFT)
	var d := world_dir(k)
	var pace: float = px.pace(p, p.hex) if px != null else 1.0
	p.speed = RUN
	p.pace = pace
	var top := RUN * pace * (SNEAK_K if p.sneaking else 1.0) * (AIM_K if aiming else 1.0)
	_v = _v.move_toward(d * top, (ACCEL if d != Vector2.ZERO else BRAKE) * dt)
	if _v.length() > 0.01:
		if not _move(p, px, dt): return        # the map changed, or the figure was halted
	if d != Vector2.ZERO:
		_door_t -= dt
		if _door_t <= 0.0:
			_door_t = 0.1
			_door_ahead(p, px, d)
	var want: int = p.facing
	var mv: Vector2 = mouse() if aiming else Vector2.ZERO
	if aiming:
		var dd := _aim_dir(p, mv)
		if dd.length() > 0.3: want = face_of(dd)
	elif d != Vector2.ZERO: want = face_of(d)
	_turn(p, want, dt)
	var sp := _v.length()
	var back := false
	if aiming and sp > 0.3:
		back = _v.normalized().dot(Vector2(cos(p.facing * PI / 4.0), sin(p.facing * PI / 4.0))) < -0.3
	p.aim_pose = aiming
	p.free_walk(_w, sp, back)
	if d == Vector2.ZERO and sp <= 0.01:
		active = false
		p.free_end()

func _stand(p, dt: float) -> void:
	## Not walking with the keys: the weapon still goes up and follows the cursor while the figure stands.
	if not aiming:
		if p.aim_pose: p.aim_pose = false
		return
	p.aim_pose = not p.moving
	if p.moving or p._lock: return
	var dd := _aim_dir(p, mouse())
	if dd.length() > 0.3: _turn(p, face_of(dd), dt)

func _aim_dir(p, cursor: Vector2) -> Vector2:
	## Where the cursor is from the figure, on the ground. The cursor points at things at the height of a chest (whoever
	## is aimed at is clicked on the body, not at the feet), so the line starts at the figure's own chest.
	return MapView.s2w(cursor - p.position - Vector2(0.0, -AIM_H))

func _begin(p, px) -> void:
	active = true
	_w = MapView.s2w(p.position)
	_v = Vector2.ZERO
	if p.moving and not p.free_move:           # out of a click-walk: keep going at the speed the step had
		var dv: Vector2 = MapView.s2w(p._to) - MapView.s2w(p._from)
		if dv.length() > 0.01: _v = dv.normalized() * RUN * p.pace * (SNEAK_K if p.sneaking else 1.0)
	_stop_n = p.stop_n
	_turn_t = 0.0
	_door_t = 0.0
	map.cam_free = false
	map._pending = Callable()
	if px != null:
		px.goal = {}
		px._hold = false
	var mid: bool = p.moving and not p.free_move
	var h := MapView.hex_at(_w)                # mid-step the figure is still over the hex it left
	if h != p.hex and map.can_step(p, h): map.move_actor(p, h)
	p.path = []
	p.moving = false
	p.free_walk(_w, 0.0)
	if mid and h == p.hex: p.step_done.emit()  # ... or already over the one it was going to: that step counts

func _halt() -> void:
	## Stand still where the figure is (something is being used).
	_v = Vector2.ZERO
	if active and map.player != null and map.player.free_move: map.player.free_walk(_w, 0.0)

func _settle() -> void:
	## A fight begins (it counts hexes), or the player died: give the figure back and let it glide the last bit onto
	## the middle of its hex.
	var p = map.player
	active = false
	_v = Vector2.ZERO
	if aiming: aim_release()
	if p == null: return
	p.free_end()
	_center(p)

func _center(p) -> void:
	if p.moving or p.path.size() > 0: return   # on a path: it ends on a middle anyway
	var to: Vector2 = MapView.hex_pos(p.hex)
	if p.position.distance_to(to) <= 1.0: return
	if p.is_inside_tree() and not p.dead: p.create_tween().tween_property(p, "position", to, 0.12)
	else: p.position = to

func _turn(p, want: int, dt: float) -> void:
	if want == p.facing:
		_turn_t = 0.0
		return
	_turn_t -= dt
	if _turn_t > 0.0: return
	_turn_t = TURN
	var diff := posmod(want - p.facing + 4, 8) - 4
	p.turn_to(p.facing + (1 if diff > 0 or diff == -4 else -1))

# ---------------------------------------------------------------- moving and bumping
func _solid(t: Vector2i) -> bool:
	return map.is_blocked(t)

func _others(p, px) -> Array:
	## Feet of everybody near who does not make way, metres.
	var out: Array = []
	for a in map.actors:
		if a == p or a.dead or not is_instance_valid(a): continue
		var aw: Vector2 = MapView.s2w(a.position)
		if absf(aw.x - _w.x) > 2.0 or absf(aw.y - _w.y) > 2.0: continue
		if px != null and px.can_swap(p, a): continue
		out.append(aw)
	return out

func _resolve(at: Vector2, from: Vector2, others: Array) -> Vector2:
	## Push the middle of the figure out of everything solid it overlaps. Walking straight at somebody, it is pushed a
	## little to one side as well, so that it goes round instead of stopping nose to nose.
	var way := (at - from).normalized()
	for it in 3:
		var hit := false
		for ty in range(int(floor(at.y - RADIUS)), int(floor(at.y + RADIUS)) + 1):
			for tx in range(int(floor(at.x - RADIUS)), int(floor(at.x + RADIUS)) + 1):
				if not _solid(Vector2i(tx, ty)): continue
				var c := Vector2(clampf(at.x, tx, tx + 1.0), clampf(at.y, ty, ty + 1.0))
				var dv := at - c
				var dl := dv.length()
				if dl >= RADIUS: continue
				hit = true
				at = c + dv / dl * RADIUS if dl > 0.0001 else from
		for aw in others:
			var dv2: Vector2 = at - aw
			var dl2 := dv2.length()
			if dl2 >= BODY: continue
			hit = true
			if dl2 <= 0.0001:
				at = from
				continue
			if way != Vector2.ZERO and absf(dv2.cross(way)) < 0.1 and dv2.dot(way) < 0.0:
				dv2 += way.orthogonal() * 0.03
				dl2 = dv2.length()
			at = aw + dv2 / dl2 * BODY
		if not hit: break
	if _solid(Vector2i(int(floor(at.x)), int(floor(at.y)))): return from
	return at

func _enter(p, px, h: Vector2i) -> bool:
	## The feet come onto another hex: what a step of a path does. False: somebody or something holds it.
	if px != null: px.before_step(p, h)        # friends make way, a door the player has the key for opens
	if not map.can_step(p, h):
		bumps += 1
		return false
	map.move_actor(p, h)
	steps += 1
	if px != null: p.pace = px.pace(p, h)
	return true

func _move(p, px, dt: float) -> bool:
	var n := maxi(1, int(ceil(_v.length() * dt / SUB)))
	var h := dt / n
	var others := _others(p, px)
	for i in n:
		var from := _w
		var to := _resolve(from + _v * h, from, others)
		var hx := MapView.hex_at(to)
		var entered := false
		if hx != p.hex:
			entered = _enter(p, px, hx)
			if not entered:
				# held by somebody: try each of the two ways alone, so that the figure slides past
				var want := to
				to = from
				for alt in [Vector2(want.x, from.y), Vector2(from.x, want.y)]:
					var a2 := _resolve(alt, from, others)
					var h2 := MapView.hex_at(a2)
					if h2 != p.hex and not _enter(p, px, h2): continue
					entered = h2 != p.hex
					to = a2
					break
		_w = to
		_v = (to - from) / h                   # what was really covered: along a wall only the part along it is left
		if entered:
			var stamp: int = p.stop_n
			p.position = MapView.w2s(_w.x, _w.y)
			p.step_done.emit()                 # triggers, exits, noise
			if not is_instance_valid(map) or not is_instance_valid(p) or map.player != p or not p.free_move: return false
			if p.stop_n != stamp or map.paused or map.in_combat: return true      # step() sees the halt on the next frame
	return true

func _door_ahead(p, px, d: Vector2) -> void:
	## A closed door the figure walks up to opens before its nose instead of under its feet.
	var t := Vector2i(int(floor(_w.x + d.x * 0.85)), int(floor(_w.y + d.y * 0.85)))
	var pr = map.prop_tile.get(t)
	if pr == null or not pr["def"].has("door") or pr["def"]["door"].get("open", false): return
	if map.is_blocked(t):
		if px != null: px.before_step(p, t)      # locked: only with the key
		return
	pr["def"]["door"]["open"] = true
	map._door_state(pr)
	map._update_cutaway()
	Audio.sfx("door_" + ("metal" if pr["def"]["door"].get("type", "wood") != "wood" else "wood"))

# ---------------------------------------------------------------- the reticle
class _Ov extends Node2D:
	var fm

	func _process(_dt: float) -> void:
		if fm != null and (fm.aiming or _shown):
			_shown = fm.aiming
			queue_redraw()
	var _shown := false

	func _draw() -> void:
		if fm == null or not fm.aiming or fm.map == null or fm.map.player == null: return
		var m = fm.map
		var p = m.player
		var at: Vector2 = fm.mouse()
		var col := UI.GREEN
		var a = m.hover_actor
		var label := ""
		if a != null and not a.dead and a.c.get("team", "") != "player":
			var why: String = m.combat.can_attack(p, a)
			if why != "":
				col = UI.AMBER
				label = why.trim_suffix(".")
			else:
				label = "%d%%" % int(m.combat.chance(p, a, m.combat.aim_part))
		var from: Vector2 = p.position + p.muzzle()
		if from.distance_to(at) > 40.0:
			draw_line(from + (at - from).normalized() * 14.0, at - (at - from).normalized() * 16.0, Color(col.r, col.g, col.b, 0.22), 1.5, true)
		draw_arc(at, 11.0, 0.0, TAU, 28, Color(0, 0, 0, 0.55), 4.0, true)
		draw_arc(at, 11.0, 0.0, TAU, 28, col, 1.6, true)
		for v in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(at + v * 6.0, at + v * 17.0, Color(0, 0, 0, 0.55), 4.0)
			draw_line(at + v * 6.0, at + v * 17.0, col, 1.6)
		draw_circle(at, 1.6, col)
		if label != "":
			var f: Font = UI.f_condb
			if f != null:
				var wd := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				var tp := at + Vector2(-wd * 0.5, -24.0)
				draw_string_outline(f, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 5, Color(0, 0, 0, 0.85))
				draw_string(f, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
