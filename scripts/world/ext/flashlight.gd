extends Node
## Map extension "flashlight" (G.mapview.ext["flashlight"]): the hand lamp, item "flashlight".
##
## L or F switches it on and off (GameScreen calls toggle()); the state is G.state["lamp_on"] and is saved with the
## game. While it burns, a cone of light lies on the ground ahead of the player, turns with the way the figure faces and
## ends at the first wall. The lamp is seen in the left hand (Actor.show_lamp).
##
## What it does besides looking like a light, and only where it is dark (MapView.darkness() >= DARK_FROM: at night and
## under ground):
##   * what stands in the cone is seen as by day: no penalty for darkness on shots at it (Combat.shot_ctx);
##   * whoever carries it is the best lit thing far and wide: enemies see the party from SEEN times as far instead of
##     three quarters, sneaking helps little, shots at the player have no penalty for darkness, and nobody steals
##     unseen under a burning lamp (ext/pathing.gd, MapView._explore_ai, Factions).
## Public: has() (the player owns one), on() (switched on and owned), shines() (on and dark enough to matter),
## toggle() -> bool, lit(hex) (in the cone), reaches(hex) (near enough that the player can turn the lamp on it),
## dark_for(att, tgt) (darkness that counts for an attack), sight_k(a) (factor on how far `a` sees the party),
## reach() (metres to the first wall ahead), cone() (the light node, for tests).

const RANGE := 10.0                    # metres the cone reaches in the open
const HALF := 0.46                     # half its opening angle on the ground, radians (26 degrees)
const DARK_FROM := 8                   # darkness from which the lamp matters
const SEEN := 1.3                      # factor on an enemy's sight while it burns in the dark
const PXM := 67.882                    # screen px a metre of ground, before the ground plane is flattened
const TEX := 160

static var _tex: ImageTexture

var map
var _root: Node2D
var _cone: PointLight2D
var _ang := 0.0
var _reach := RANGE
var _t := 0.0
var _was := false

static func _texture() -> ImageTexture:
	## A wedge that opens towards +x from the middle of the picture: bright at the lamp, fading with distance and to both sides.
	if _tex != null: return _tex
	var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
	var h := TEX / 2.0
	for y in TEX:
		for x in TEX:
			var v := Vector2(x + 0.5 - h, y + 0.5 - h) / h
			var r := v.length()
			var a := absf(v.angle())
			var k := 0.0
			if r < 1.0:
				var side := 1.0 - smoothstep(HALF * 0.45, HALF, a)
				k = side * pow(1.0 - r, 0.85) * (0.55 + 0.45 * smoothstep(0.0, 0.12, r))
				k = maxf(k, 0.5 * (1.0 - smoothstep(0.0, 0.07, r)))          # a little spill around the lamp itself
			img.set_pixel(x, y, Color(k, k, k, 1.0))
	_tex = ImageTexture.create_from_image(img)
	return _tex

func attach(m) -> void:
	map = m
	if map.player == null: return
	_root = Node2D.new()
	_root.scale = Vector2(1.0, 0.5)                    # the ground plane as the camera sees it
	_cone = PointLight2D.new()
	_cone.texture = _texture()
	_cone.color = Color(1.0, 0.94, 0.76)
	_cone.blend_mode = Light2D.BLEND_MODE_ADD
	_cone.texture_scale = RANGE * PXM / (TEX / 2.0)
	_cone.energy = 0.0
	_cone.visible = false
	_root.add_child(_cone)
	map.add_child(_root)
	_ang = _aim()
	_was = on()
	_sync(true)

func has() -> bool:
	return not G.player.is_empty() and G.count_item(G.player, "flashlight") > 0

func on() -> bool:
	return bool(G.state.get("lamp_on", false)) and has() and map != null and map.player != null and not map.player.dead

func shines() -> bool:
	return on() and map.darkness() >= DARK_FROM

func reach() -> float: return _reach
func cone() -> PointLight2D: return _cone

func toggle() -> bool:
	## Switches the lamp. False when the player has none.
	if map == null or map.player == null or map.player.dead: return false
	if not has():
		G.say("You have no flashlight.", "bad")
		Audio.sfx("ui_error")
		return false
	var now := not bool(G.state.get("lamp_on", false))
	G.state["lamp_on"] = now
	Audio.sfx("ui_switch")
	if now: G.say("You wind the flashlight and switch it on. It shows you the way, and shows everyone where you are." if map.darkness() >= DARK_FROM else "You switch the flashlight on. In this light it makes no difference.")
	else: G.say("You switch the flashlight off.")
	_was = now
	_sync(true)
	G.changed.emit()
	return true

func _aim() -> float:
	## The way the player faces, as an angle on the ground (world x to world y).
	return float(map.player.facing) * PI / 4.0

func _dir() -> Vector2:
	return Vector2(cos(_ang), sin(_ang))

func lit(hx: Vector2i) -> bool:
	## Does this hex lie in the cone right now?
	if not on() or map.player == null: return false
	var v: Vector2 = MapView.hex_center(hx) - MapView.hex_center(map.player.hex)
	var d := v.length()
	if d < 1.6: return true
	if d > _reach + 0.5: return false
	return absf(angle_difference(v.angle(), _ang)) <= HALF + 0.08 and map.los(map.player.hex, hx)

func reaches(hx: Vector2i) -> bool:
	## Near enough, and in plain sight, that the player lights it by turning towards it (to aim at it).
	if not on() or map.player == null: return false
	return MapView.hex_center(hx).distance_to(MapView.hex_center(map.player.hex)) <= RANGE + 0.5 and map.los(map.player.hex, hx)

func dark_for(att, tgt) -> int:
	## The darkness that counts for an attack of att on tgt (Rules.hit_chance takes it off the chance to hit).
	var d: int = map.darkness()
	if tgt == null or not shines(): return d
	if tgt == map.player: return 0                                        # whoever carries the light is seen
	if att == map.player: return 0 if reaches(tgt.hex) else d             # the player turns the lamp on what they aim at
	return 0 if lit(tgt.hex) else d                                       # everybody else sees what the cone shows right now

func sight_k(a) -> float:
	## Factor on how far `a` sees the party: three quarters in the dark, further than by day when a lamp burns in it.
	if shines(): return SEEN
	return 0.75 if map.darkness() > 12 and not Rules.has_flag(a.c, "night_vision") else 1.0

func _measure() -> void:
	## The cone ends at the first thing ahead that blocks the view; a metre of it lies on that wall.
	var from: Vector2 = MapView.hex_center(map.player.hex)
	var d := _dir()
	var far := RANGE
	var k := 0.5
	while k <= RANGE:
		var pt := from + d * k
		if map.is_opaque(Vector2i(int(floor(pt.x)), int(floor(pt.y)))):
			far = minf(RANGE, k + 1.0)
			break
		k += 0.25
	_reach = far

func _sync(at_once := false) -> void:
	var lamp := on()
	var p = map.player
	if lamp: G.player["statuses"]["lamp"] = 99999
	else: G.player["statuses"].erase("lamp")
	if p.has_method("show_lamp"): p.show_lamp(lamp)
	if _cone == null: return
	var dark := clampf((float(map.darkness()) - 3.0) / 9.0, 0.0, 1.0)
	_cone.visible = lamp and dark > 0.02
	_cone.energy = 1.5 * dark
	if at_once:
		_ang = _aim()
		_measure()
	_root.position = p.position + Vector2(0, -20.0)
	_cone.rotation = _ang + PI / 4.0                   # world x runs to the lower right of the screen
	_cone.texture_scale = maxf(_reach, 1.5) * PXM / (TEX / 2.0)

func _process(dt: float) -> void:
	if map == null or map.player == null or _cone == null: return
	var lamp := on()
	if _was and not lamp:
		# sold, dropped, handed over or dead with the lamp burning
		_was = false
		if not has() and bool(G.state.get("lamp_on", false)):
			G.state["lamp_on"] = false
			G.say("Your light is gone.", "info")
		_sync(true)
		return
	if lamp and not _was: _was = true
	if not lamp:
		if _cone.visible: _sync(true)
		return
	_ang = lerp_angle(_ang, _aim(), clampf(dt * 9.0, 0.0, 1.0))
	_t -= dt
	if _t <= 0.0:
		_t = 0.12
		_measure()
	_sync()
