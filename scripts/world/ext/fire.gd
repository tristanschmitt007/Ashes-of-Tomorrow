extends Node
## Map extension "fire": everything that burns (G.mapview.ext["fire"]).
##
##  * Fires that stand. A prop whose kind has "fire" in data/props.json gets a moving flame with sparks and smoke:
##      "fire": {"z": 0.1, "size": 0.9, "smoke": true, "sparks": true, "flame": true}
##      ("dense": 2.5 = thick white smoke)
##    z: height of the flame's foot above the ground in metres; size: 1 = a flame of about 1.2 m; "flame": false gives
##    smoke only (a stove with a pipe). A prop def with "lit": false is cold and gets nothing. The pictures of those
##    props hold no flame of their own (tools/art_env_props_b.py); the frames come from tools/art_fire.py (assets/fx).
##  * A campfire of the player's own. build() lays one on a free hex beside the player for NEED pieces of wood; it
##    burns BURN minutes of game time, feed() adds FEED a piece up to FULL, then it goes cold (kind "campfire_out") and
##    can be lit again with one piece or cleared away. Such a fire is a dynamic prop ("dyn", "camp") that the map saves;
##    its def carries "fuel": the minute of game time at which the wood is gone. Fires that were on the map from the
##    start are somebody's and burn for ever. Script API on G: campfire_build(), campfire_feed(), campfire_douse(),
##    campfire_light(), campfire_clear(), fire_state() (data/dialogues/generic.json "campfire").
##  * Ground that burns. ignite(hex, radius, rounds) sets hexes alight (a fire bottle, Combat._blast): flames stand on
##    them for that many rounds of a fight (a round ends when the player's turn comes round) or ROUND_S seconds each
##    outside one. Whoever stands in them catches fire (status "burning"), machines excepted.
##  * Figures that burn. Every figure with the status "burning" carries flames until it is out or dead.
##  * A jet of fire: jet(from, to), the shot of a flamethrower (Combat._tracer).
## Public besides those: count() (flames standing on the map), is_lit(prop id), burning(hex), burning_ground(), spot() (where build()
## would put a fire, or the reason it cannot), hours_left(prop def).

const FPS := 15.0
const NEED := 3                     # pieces of wood for a new fire
const BURN := 360                   # minutes of game time a new fire burns
const FEED := 120                   # minutes one more piece adds
const FULL := 720                   # a hearth holds no more than this
const BUILD_MIN := 10               # minutes it takes to build and light one
const ROUND_S := 6.0                # seconds a round of burning ground lasts outside a fight
const GROUND_ROUNDS := 3
const LIGHT := {"color": "#ff9a4a", "r": 7, "e": 1.1, "flicker": 0.35, "z": 0.4, "always": true}
const NO_FIRE_FLOOR := ["wood_planks", "carpet_red", "water", "toxic", "toxic_deep"]

var map
var _man := {}
var _by_prop := {}                  # prop id -> flame node
var _ground := {}                   # hex -> {"nodes": flames, "rounds": n, "t": seconds left of the round outside a fight}
var _on_actor := {}                 # actor instance id -> flame node
var _poll := 0.0
var _mat_add: CanvasItemMaterial
var _mat_glow: CanvasItemMaterial
var _mat_smoke: CanvasItemMaterial

class Flame extends Node2D:
	## One or two layers of the flame sheet that step through their frames, each from a start of its own.
	var layers: Array = []          # [sprite, first frame, frames, columns, frame size]
	var t := 0.0
	var light: PointLight2D
	var energy := 0.0
	var seed_f := 0.0
	func _process(dt: float) -> void:
		t += dt
		for e in layers:
			var f := (int(t * 15.0) + int(e[1])) % int(e[2])
			var fs: Vector2 = e[4]
			(e[0] as Sprite2D).region_rect = Rect2(Vector2((f % int(e[3])) * fs.x, (f / int(e[3])) * fs.y), fs)
		if light != null:
			light.energy = energy * (0.82 + 0.18 * sin(t * 9.0 + seed_f) + 0.10 * sin(t * 23.0 + seed_f * 2.0))

func attach(m) -> void:
	map = m
	var d = DB.read_json("res://assets/fx/manifest.json", {})
	_man = d if d is Dictionary else {}
	_mat_glow = CanvasItemMaterial.new()
	_mat_glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mat_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA      # the frames are stored that way
	_mat_add = CanvasItemMaterial.new()
	_mat_add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_mat_smoke = CanvasItemMaterial.new()
	_mat_smoke.particles_animation = true
	_mat_smoke.particles_anim_h_frames = 4
	_mat_smoke.particles_anim_v_frames = 1
	_mat_smoke.particles_anim_loop = false
	for pid in m.props.keys():
		var p: Dictionary = m.props[pid]
		var pd: Dictionary = p["def"]
		if pd.get("camp", false) and pd.get("lit", true) and int(G.state["time"]) >= int(pd.get("fuel", 0)):
			_go_cold(p, false)                               # burnt down while the party was away
		_dress(p)
	if m.combat != null and not m.combat.turn_started.is_connected(_on_turn): m.combat.turn_started.connect(_on_turn)

# ---------------------------------------------------------------- flames
func count() -> int:
	return _by_prop.size() + _ground.size() + _on_actor.size()

func is_lit(pid: String) -> bool:
	return _by_prop.has(pid) and is_instance_valid(_by_prop[pid])

func burning(hx: Vector2i) -> bool:
	return _ground.has(hx)

func burning_ground() -> Array:
	return _ground.keys()

func _spec(pd: Dictionary):
	var s = pd.get("fire", DB.props.get(String(pd.get("prop", "")), {}).get("fire"))
	return s if s is Dictionary else null

func _dress(p: Dictionary) -> void:
	## Gives a prop its flame, or takes it away, by what its def says now.
	var pid := String(p["id"])
	var pd: Dictionary = p["def"]
	var spec = _spec(pd)
	var want: bool = spec != null and pd.get("lit", true) and p.get("node") != null
	if _by_prop.has(pid):
		if is_instance_valid(_by_prop[pid]): _by_prop[pid].queue_free()
		_by_prop.erase(pid)
	if not want: return
	var sz: Vector2i = p["size"]
	var fl := _make(String(spec.get("kind", "flame")), float(spec.get("size", 1.0)), float(spec.get("z", 0.1)),
		spec.get("flame", true), spec.get("sparks", true), spec.get("smoke", true), false)
	fl.position = MapView.w2s(float(pd["x"]) + sz.x * 0.5 + float(spec.get("x", 0.0)), float(pd["y"]) + sz.y * 0.5 + float(spec.get("y", 0.0))) + Vector2(0, 1.0 + float(pd.get("zb", 0.0)))
	var dense := float(spec.get("dense", 1.0))             # a charcoal clamp smokes more than a stove, and whiter
	if dense != 1.0:
		for c in fl.get_children():
			if c is CPUParticles2D:
				c.amount = int(c.amount * dense)
				c.lifetime *= 1.6
				c.preprocess *= 1.6
				c.scale_amount_min *= 1.5
				c.scale_amount_max *= 1.7
				var g: Gradient = c.color_ramp
				for i in g.get_point_count():
					var q := g.get_color(i)
					g.set_color(i, Color(minf(1.0, q.r * 1.7), minf(1.0, q.g * 1.75), minf(1.0, q.b * 1.85), minf(1.0, q.a * 3.0)))
	map._ysort.add_child(fl)
	_by_prop[pid] = fl

func _make(kind: String, size: float, z: float, flame: bool, sparks: bool, smoke: bool, with_light: bool) -> Flame:
	var fl := Flame.new()
	fl.seed_f = randf() * 50.0
	fl.t = randf() * 3.0
	var me: Dictionary = _man.get(kind, {})
	var tex: Texture2D = DB.tex("fx/%s.png" % kind)
	var up := Vector2(0, -z * 58.8)
	if flame and tex != null and me.has("frame"):
		var fs := Vector2(float(me["frame"][0]), float(me["frame"][1]))
		var foot := Vector2(float(me["foot"][0]), float(me["foot"][1]))
		var k := float(me.get("s", 1))
		var n := int(me.get("frames", 1))
		for i in 2:
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.region_enabled = true
			s.region_rect = Rect2(Vector2.ZERO, fs)
			s.offset = -foot
			var sc := size * (1.0 if i == 0 else 0.62) / k
			s.scale = Vector2(sc * (1.0 if i == 0 else -1.0), sc)      # the small one in front is mirrored
			s.position = up + (Vector2.ZERO if i == 0 else Vector2(3.0 * size, 2.0))
			s.material = _mat_glow
			fl.add_child(s)
			fl.layers.append([s, randi() % n if i == 0 else (randi() % n + n / 2) % n, n, int(me.get("cols", 1)), fs])
	if sparks: fl.add_child(_sparks(up + Vector2(0, -10.0 * size), size))
	if smoke: fl.add_child(_smoke(up + Vector2(0, -52.0 * size), size))
	if with_light:
		var l := PointLight2D.new()
		l.texture = map._light_tex
		l.color = Color("#ff9a4a")
		l.texture_scale = 3.2 * size
		l.scale = Vector2(1, 0.62)
		l.position = up + Vector2(0, -20)
		l.blend_mode = Light2D.BLEND_MODE_ADD
		fl.add_child(l)
		fl.light = l
		fl.energy = 0.85
	return fl

func _sparks(at: Vector2, size: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = DB.tex("fx/ember.png")
	p.material = _mat_add
	p.position = at
	p.amount = 9
	p.lifetime = 1.5
	p.preprocess = 1.5
	p.randomness = 0.6
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 7.0 * size
	p.direction = Vector2(0, -1)
	p.spread = 24.0
	p.gravity = Vector2(4, -26)
	p.initial_velocity_min = 16.0
	p.initial_velocity_max = 46.0
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.3
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.86, 0.5, 1.0))
	g.add_point(0.55, Color(1.0, 0.45, 0.12, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.1, 0.02, 0.0))
	p.color_ramp = g
	return p

func _smoke(at: Vector2, size: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = DB.tex("fx/smoke.png")
	p.material = _mat_smoke
	p.position = at
	p.amount = 7
	p.lifetime = 4.2
	p.preprocess = 4.2
	p.randomness = 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5.0 * size
	p.direction = Vector2(0.18, -1)
	p.spread = 12.0
	p.gravity = Vector2(5, -5)
	p.initial_velocity_min = 13.0
	p.initial_velocity_max = 22.0
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -14.0
	p.angular_velocity_max = 14.0
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.scale_amount_min = 0.5 * size
	p.scale_amount_max = 0.8 * size
	var c := Curve.new()
	c.add_point(Vector2(0, 0.45))
	c.add_point(Vector2(1, 1.9))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(0.5, 0.48, 0.45, 0.0))
	g.add_point(0.18, Color(0.5, 0.48, 0.45, 0.34))
	g.add_point(0.6, Color(0.55, 0.54, 0.52, 0.2))
	g.set_color(g.get_point_count() - 1, Color(0.6, 0.6, 0.6, 0.0))
	p.color_ramp = g
	return p

# ---------------------------------------------------------------- a campfire of the player's own
func spot():
	## The hex a new fire would stand on (Vector2i), or a String that says why there can be none here.
	if map.in_combat: return "Not in a fight."
	var pl = map.player
	if pl == null: return "Nobody is here to build one."
	var cand: Array = []
	var ahead := Vector2(cos(pl.facing * PI / 4.0), sin(pl.facing * PI / 4.0))
	for t in MapView.neighbors(pl.hex):
		cand.append([-(Vector2(t - pl.hex).normalized().dot(ahead)), t])
	cand.sort_custom(func(a, b): return a[0] < b[0])          # what lies ahead first
	var why := "There is no room for a fire here."
	for e in cand:
		var t: Vector2i = e[1]
		if not map.inside(t) or map.is_blocked(t) or map.prop_tile.has(t) or map.occ.has(t): continue
		var ft: String = map.floor_type[t.y * map.w + t.x]
		if NO_FIRE_FLOOR.has(ft):
			why = "Not on this floor."
			continue
		return t
	return why

func build() -> String:
	## Lays and lights a fire beside the player. Returns the prop id, or "" (the log says why not).
	var at = spot()
	if at is String:
		G.say(at, "bad")
		return ""
	if G.count_item(G.player, "wood") < NEED:
		G.say("A fire takes %d pieces of wood. You have %d." % [NEED, G.count_item(G.player, "wood")], "bad")
		return ""
	G.remove_item(G.player, "wood", NEED)
	var t: Vector2i = at
	var pid := "camp_%d_%d" % [t.x, t.y]
	map._add_prop({"id": pid, "prop": "campfire", "x": t.x, "y": t.y, "dyn": true, "camp": true, "lit": true, "name": "Your campfire",
		"fuel": int(G.state["time"]) + BUILD_MIN + BURN, "light": LIGHT.duplicate()})
	_dress(map.props[pid])
	map.player.face_hex(t)
	Audio.sfx("pickup")
	G.pass_time(BUILD_MIN)
	G.say("You stack the wood, coax a flame out of it and sit back. It will burn for about %d hours." % int(BURN / 60.0), "good")
	G.changed.emit()
	return pid

func hours_left(pd: Dictionary) -> float:
	if not pd.get("camp", false): return 9999.0
	if not pd.get("lit", true): return 0.0
	return maxf(0.0, float(int(pd.get("fuel", 0)) - int(G.state["time"])) / 60.0)

func state_of(pd: Dictionary) -> String:
	## "world": a fire that is not the player's; "lit" / "low" (under an hour left) / "cold": the player's own.
	if not pd.get("camp", false): return "world"
	if not pd.get("lit", true): return "cold"
	return "low" if hours_left(pd) < 1.0 else "lit"

func _prop_of(pd: Dictionary) -> Dictionary:
	## The placed prop that belongs to this map entry, {} when there is none.
	for pid in map.props:
		if is_same(map.props[pid]["def"], pd) or String(pid) == String(pd.get("id", "")): return map.props[pid]
	return {}

func feed(pd: Dictionary) -> bool:
	if not pd.get("camp", false) or not pd.get("lit", true): return false
	if G.count_item(G.player, "wood") < 1:
		G.say("You have no wood.", "bad")
		return false
	var now := int(G.state["time"])
	if int(pd.get("fuel", 0)) - now >= FULL - FEED / 2:
		G.say("The hearth holds no more wood.", "dim")
		return false
	G.remove_item(G.player, "wood", 1)
	pd["fuel"] = mini(now + FULL, maxi(int(pd.get("fuel", 0)), now) + FEED)
	G.say("You lay another piece on. About %d hours of fire now." % int(round(hours_left(pd))), "good")
	G.changed.emit()
	return true

func douse(pd: Dictionary) -> bool:
	var p := _prop_of(pd)
	if p.is_empty() or not pd.get("camp", false) or not pd.get("lit", true): return false
	_go_cold(p, true)
	G.say("You kick earth over the fire until nothing glows.", "dim")
	return true

func relight(pd: Dictionary) -> bool:
	var p := _prop_of(pd)
	if p.is_empty() or not pd.get("camp", false) or pd.get("lit", true): return false
	if G.count_item(G.player, "wood") < 1:
		G.say("A cold hearth needs at least one piece of wood.", "bad")
		return false
	G.remove_item(G.player, "wood", 1)
	pd["prop"] = "campfire"
	pd["lit"] = true
	pd["station"] = "campfire"
	pd["fuel"] = int(G.state["time"]) + FEED
	pd["light"] = LIGHT.duplicate()
	pd["name"] = "Your campfire"
	map._refresh_prop(p)
	var sz: Vector2i = p["size"]
	map._add_light(MapView.w2s(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5) + Vector2(0, -float(LIGHT["z"]) * 58.8), Color(String(LIGHT["color"])),
		float(LIGHT["r"]), float(LIGHT["e"]), float(LIGHT["flicker"]), true, p)
	_dress(p)
	G.pass_time(3)
	G.say("The ashes are still dry. The fire takes again; one piece will not last long.", "good")
	G.changed.emit()
	return true

func clear(pd: Dictionary) -> bool:
	var p := _prop_of(pd)
	if p.is_empty() or not pd.get("camp", false) or pd.get("lit", true): return false
	G.request.emit("set_prop", {"id": String(p["id"]), "key": "removed", "value": true})
	G.say("You scatter the ashes and the stones.", "dim")
	return true

func _go_cold(p: Dictionary, tell: bool) -> void:
	var pd: Dictionary = p["def"]
	pd["prop"] = "campfire_out"
	pd["lit"] = false
	pd["name"] = "Cold campfire"
	pd.erase("station")
	pd.erase("light")
	pd.erase("use")
	if p.get("node") != null: map._refresh_prop(p)
	for i in range(map.lights.size() - 1, -1, -1):
		var L: Dictionary = map.lights[i]
		if L.get("prop") is Dictionary and is_same(L["prop"], p):
			if is_instance_valid(L["node"]): L["node"].queue_free()
			map.lights.remove_at(i)
	_dress(p)
	if tell: G.changed.emit()

# ---------------------------------------------------------------- ground and figures
func ignite(center: Vector2i, radius := 1, rounds := GROUND_ROUNDS) -> int:
	## Sets the hexes around `center` alight. Returns how many burn now.
	var n := 0
	var cells: Array = [center]
	if radius >= 1:
		for t in MapView.neighbors(center): cells.append(t)
	for t in cells:
		if not map.inside(t): continue
		var ft: String = map.floor_type[t.y * map.w + t.x]
		if ft == "" or ft == "water" or ft == "toxic" or ft == "toxic_deep": continue
		if map._wall_mat(t.x, t.y) != "": continue
		if _ground.has(t):
			_ground[t]["rounds"] = maxi(int(_ground[t]["rounds"]), rounds)
			n += 1
			continue
		var fl := _make("flame_low", 0.85 if t == center else 0.7, 0.0, true, t == center, t == center, t == center)
		if fl.light != null:      # one light for the whole patch: it reaches well past the flames
			fl.light.texture_scale = 6.0
			fl.energy = 1.5
		fl.position = MapView.hex_pos(t) + Vector2(0, 1.0)
		map._ysort.add_child(fl)
		var nodes: Array = [fl]
		# smaller tongues all over the hex, in front of who stands there and behind
		for i in 5:
			var a := TAU * (i + randf() * 0.7) / 5.0
			var by := _make("flame_low", randf_range(0.5, 1.0), 0.0, true, false, false, false)
			by.position = MapView.hex_pos(t) + Vector2(cos(a) * randf_range(20.0, 40.0), sin(a) * randf_range(9.0, 19.0))
			map._ysort.add_child(by)
			nodes.append(by)
		var burnt := Sprite2D.new()                       # the ground under it goes black, and stays so for this visit
		burnt.texture = map._soft_tex
		burnt.modulate = Color(0.03, 0.02, 0.015, 0.8)
		burnt.scale = Vector2(150.0, 78.0) / map._soft_tex.get_size()
		burnt.position = MapView.hex_pos(t)
		map._decals.add_child(burnt)
		_ground[t] = {"nodes": nodes, "rounds": rounds, "t": ROUND_S}
		n += 1
	return n

func jet(from: Vector2, to: Vector2) -> void:
	## A flamethrower's shot: fire that travels from the nozzle to the target and is gone in a moment.
	var d := to - from
	var dist := maxf(d.length(), 24.0)
	var p := CPUParticles2D.new()
	p.texture = DB.tex("fx/ember.png")
	p.material = _mat_add
	p.position = from
	p.one_shot = true
	p.amount = 46
	p.lifetime = 0.42
	p.explosiveness = 0.35
	p.direction = d.normalized()
	p.spread = 7.0
	p.gravity = Vector2(0, -30)
	p.initial_velocity_min = dist / 0.42 * 0.8
	p.initial_velocity_max = dist / 0.42 * 1.08
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.7
	var c := Curve.new()
	c.add_point(Vector2(0, 0.35))
	c.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.92, 0.6, 0.95))
	g.add_point(0.4, Color(1.0, 0.5, 0.12, 0.8))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.08, 0.02, 0.0))
	p.color_ramp = g
	map.fx.add_child(p)
	p.emitting = true
	map.flash_light(to, Color(1.0, 0.6, 0.25), 0.5)
	get_tree().create_timer(1.2).timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _on_turn(a) -> void:
	## A round of a fight is over when the player's turn comes round: burning ground burns down by one.
	if a != map.player: return
	_burn_down()

func _burn_down() -> void:
	for t in _ground.keys():
		var e: Dictionary = _ground[t]
		e["rounds"] = int(e["rounds"]) - 1
		e["t"] = ROUND_S
		if int(e["rounds"]) <= 0: _put_out(t)

func _put_out(t: Vector2i) -> void:
	var e: Dictionary = _ground[t]
	for n in e["nodes"]:
		if is_instance_valid(n): n.queue_free()
	_ground.erase(t)

var _camps: Array = []
var _camp_n := -1
func _process(dt: float) -> void:
	if map == null: return
	if not map.in_combat and not map.paused and not _ground.is_empty():
		var over := false
		for t in _ground:
			_ground[t]["t"] = float(_ground[t]["t"]) - dt
			if float(_ground[t]["t"]) <= 0.0: over = true
		if over: _burn_down()
	_poll -= dt
	if _poll > 0.0: return
	_poll = 0.25
	# wood that is gone
	var now := int(G.state["time"])
	if map.props.size() != _camp_n:                      # only fires somebody built burn down: remember which those are
		_camp_n = map.props.size()
		_camps.clear()
		for pid in map.props:
			if map.props[pid]["def"].get("camp", false): _camps.append(pid)
	for pid in _camps:
		if not map.props.has(pid): continue
		var pd: Dictionary = map.props[pid]["def"]
		if pd.get("camp", false) and pd.get("lit", true) and now >= int(pd.get("fuel", 0)):
			_go_cold(map.props[pid], true)
			G.say("Your fire has burnt down.", "dim")
	# who stands in the flames, and who is on fire
	var seen := {}
	for a in map.actors:
		if not is_instance_valid(a) or a.dead: continue
		var c: Dictionary = a.c
		if _ground.has(a.hex) and not c["statuses"].has("burning") and not Rules.has_flag(c, "mechanical"):
			G.status_add(c, "burning", int(DB.statuses.get("burning", {}).get("dur", 3)))
			a.float_text("Burning", Color(1.0, 0.6, 0.2))
			if a == map.player: G.say("You are standing in the fire.", "bad")
		if c["statuses"].has("burning"):
			var k: int = a.get_instance_id()
			seen[k] = true
			if not _on_actor.has(k) or not is_instance_valid(_on_actor[k]):
				var fl := _make("flame", 0.7, 0.35, true, true, false, true)
				a.add_child(fl)
				_on_actor[k] = fl
	for k in _on_actor.keys():
		if not seen.has(k):
			if is_instance_valid(_on_actor[k]): _on_actor[k].queue_free()
			_on_actor.erase(k)
