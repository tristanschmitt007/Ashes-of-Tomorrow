extends Node
## Map extension "puzzles" (agent A19): everything a puzzle shows or does on the map. Logic and data format: scripts/systems/puzzles.gd.
##   G.mapview.ext["puzzles"]   defs {id: definition}, parts {id: [[part, prop id]..]}
## - indicator lamps over the props that belong to a puzzle (red / amber / green); they are sorted into the scene with the
##   props, so a wall in front of a prop hides its lamp too
## - pressure plates: props without a sprite ("plate": true) get a drawn plate; anybody standing on one holds it down
## - weights: crates that are carried (hidden) or stand on a plate
## - hazards: flooded tiles are shut until drained (water drawn over the floor; a real water floor turns into a dry one),
##   gas hurts the player on every step unless a mask is worn
## - props whose "if" names the flag of a puzzle appear the moment that puzzle is solved (no reload needed)
## Nothing here is saved by itself: everything is rebuilt from G.state["puzzles"] when the map loads.

const Puzzles := preload("res://scripts/systems/puzzles.gd")
const LAMP := {"red": Color(1.0, 0.27, 0.18), "amber": Color(1.0, 0.72, 0.2), "green": Color(0.35, 1.0, 0.5)}

var map
var defs := {}
var parts := {}
var lamps: Array = []          # [{pos: Vector2, col: Color, key: String, node: Node2D}]
var _lamp_nodes := {}          # lamp key -> _Lamp (child of the map's y-sorted layer)
var _lamp_mat: CanvasItemMaterial
var _tiles := {}               # hazard id -> Array of Vector2i
var _mine := {}                # hazard id -> tiles this extension has shut
var _alpha := {}               # hazard id -> 0..1, how much of the water / gas is still there
var _gas := {}                 # tile -> hazard id
var _plate := {}               # puzzle id -> {plate id: Vector2i}
var _plate_prop := {}          # puzzle id -> {plate id: prop id}
var _down := {}                # "pid/plate" -> bool
var _home := {}                # prop id of a weight -> {rect, pos}
var _dry := {}                 # hazard id -> MeshInstance2D
var _fx := {}                  # hazard id -> CPUParticles2D
var _lights := {}              # lamp key -> PointLight2D
var _warned := {}
var _plate_layer: Node2D
var _haz_layer: Node2D
var _t := 0.0
var _poll := 0.0
var _anim := 0.0
var _glow: Texture2D
static var _plate_tex := {}

func attach(m) -> void:
	map = m
	defs = Puzzles.on_map(m.id, m.def)
	if defs.is_empty():
		set_process(false)
		return
	_plate_layer = Node2D.new(); _plate_layer.z_index = -9; map.add_child(_plate_layer)
	var hz := _Haz.new(); hz.ext = self; hz.z_index = -6; map.add_child(hz); _haz_layer = hz
	_lamp_mat = CanvasItemMaterial.new()
	_lamp_mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(0, 0, 0, 1))
	g.add_point(0.4, Color(0.3, 0.3, 0.3, 1))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 96; gt.height = 96
	_glow = gt
	for prid in map.props.keys(): _bind_prop(String(prid))
	for pid in defs: _setup(String(pid))
	_collect_lamps()
	if map.player != null: map.player.step_done.connect(_on_step)

# ------------------------------------------------------------------ which prop belongs to which puzzle
func _bind_prop(prid: String) -> void:
	var p = map.props.get(prid)
	if p == null: return
	var pd: Dictionary = p["def"]
	var texts: Array = []
	var u = pd.get("use")
	if u is String: texts.append(u)
	elif u is Array: texts.append_array(u)
	var re := RegEx.new()
	re.compile("puzzle\\('([^']+)'\\s*,\\s*'([^']*)'\\)")
	for t in texts:
		for mm in re.search_all(String(t)): _bind(mm.get_string(1), mm.get_string(2), prid)
	if pd.get("door") is Dictionary and pd["door"].has("req"):
		var rg := RegEx.new()
		rg.compile("puzzle_gate\\('([^']+)'\\)")
		for mm in rg.search_all(String(pd["door"]["req"])): _bind(mm.get_string(1), "gate", prid)

func _bind(pid: String, part: String, prid: String) -> void:
	if not defs.has(pid): return
	if not parts.has(pid): parts[pid] = []
	for e in parts[pid]:
		if e[0] == part and e[1] == prid: return
	parts[pid].append([part, prid])

func prop_of(pid: String, part: String) -> String:
	for e in parts.get(pid, []):
		if e[0] == part: return String(e[1])
	return ""

# ------------------------------------------------------------------ building
func _setup(pid: String) -> void:
	var d: Dictionary = defs[pid]
	var s := Puzzles.st(pid)
	_sync_opens(pid)
	match String(d.get("kind", "")):
		"plates":
			_plate[pid] = {}
			_plate_prop[pid] = {}
			for e in parts.get(pid, []):
				var part := String(e[0])
				var p = map.props.get(e[1])
				if p == null: continue
				if part.begins_with("p:"):
					var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
					_plate[pid][part.substr(2)] = t
					_plate_prop[pid][part.substr(2)] = String(e[1])
					_make_plate(p, t)
				elif part.begins_with("w:"):
					if String(s["w"].get(part.substr(2), "")) == "hand": s["w"][part.substr(2)] = ""     # nobody carries a crate between maps
			_sync_weights(pid)
			_check_plates()
		"hazard":
			_tiles[pid] = _hazard_tiles(d)
			_mine[pid] = []
			_alpha[pid] = 0.0 if Puzzles.solved(pid) else 1.0
			_apply_hazard(pid, true)

func _sync_opens(pid: String) -> void:
	## After loading: what a solved puzzle has opened stays open even if the map state says otherwise.
	if not Puzzles.solved(pid): return
	for oid in Puzzles._list(defs[pid].get("opens")):
		var p = map.props.get(String(oid))
		if p == null: continue
		var pd: Dictionary = p["def"]
		if pd.has("door"):
			if int(pd["door"].get("lock", 0)) > 0 or not pd["door"].get("unlocked", false):
				pd["door"]["lock"] = 0
				pd["door"]["unlocked"] = true
				map._door_state(p)
		elif pd.has("container"):
			pd["container"]["lock"] = 0
			pd["container"]["unlocked"] = true
		elif pd.get("cache") is Dictionary:
			pd["container"] = (pd["cache"] as Dictionary).duplicate(true)

# ------------------------------------------------------------------ refresh after a change of state
func refresh(pid: String) -> void:
	if not defs.has(pid):
		return
	match String(defs[pid].get("kind", "")):
		"plates":
			_sync_weights(pid)
			_check_plates()
		"hazard":
			_apply_hazard(pid, false)
	if Puzzles.solved(pid): _reveal(pid)
	_collect_lamps()

func _reveal(pid: String) -> void:
	## Map props with "if": "... flag('pz_<id>') ..." were left out when the map was built; they appear now.
	var key := "pz_" + pid
	var i := 0
	for src in map.def.get("props", []):
		i += 1
		if not (src is Dictionary) or not src.has("if") or String(src["if"]).find(key) < 0: continue
		var id := String(src.get("id", "p%d" % i))
		if map.props.has(id) or not G.eval(src["if"]): continue
		var pd: Dictionary = src.duplicate(true)
		pd["id"] = id
		map._add_prop(pd)
		_bind_prop(id)
		var p = map.props.get(id)
		if p != null and p["node"] != null:
			p["node"].modulate.a = 0.0
			var tw: Tween = p["node"].create_tween()
			tw.tween_property(p["node"], "modulate:a", 1.0, 2.0)

# ------------------------------------------------------------------ lamps
func _collect_lamps() -> void:
	lamps.clear()
	var seen := {}
	for pid in parts:
		for e in parts[pid]:
			var col := Puzzles.lamp(String(pid), String(e[0]))
			if col == "" or not LAMP.has(col): continue
			var p = map.props.get(e[1])
			if p == null or (p["tiles"] as Array).is_empty(): continue
			var size: Vector2i = p["size"]
			var t: Vector2i = p["tiles"][0]
			var pos: Vector2 = MapView.w2s(t.x + size.x * 0.5, t.y + size.y * 0.5) + Vector2(0, -float(p["height"]) * 58.8 - 10.0)
			var key := "%s/%s" % [pid, e[1]]
			# the lamp is sorted at the front corner of its prop: just in front of the prop, behind whatever stands in front of that
			var base: Vector2 = MapView.w2s(t.x + size.x, t.y + size.y) + Vector2(0, -1.0)
			var ln: _Lamp = _lamp_nodes.get(key)
			if ln == null:
				ln = _Lamp.new()
				ln.material = _lamp_mat
				map._ysort.add_child(ln)
				_lamp_nodes[key] = ln
			ln.position = base
			ln.off = pos - base
			ln.col = LAMP[col]
			ln.queue_redraw()
			lamps.append({"pos": pos, "col": LAMP[col], "key": key, "node": ln})
			seen[key] = true
			var l: PointLight2D = _lights.get(key)
			if l == null:
				l = PointLight2D.new()
				l.texture = _glow
				l.texture_scale = 1.5
				l.scale = Vector2(1, 0.62)
				l.energy = 0.55
				l.blend_mode = Light2D.BLEND_MODE_ADD
				map.add_child(l)
				_lights[key] = l
			l.position = pos + Vector2(0, 14)
			l.color = LAMP[col]
	for key in _lights.keys():
		if not seen.has(key):
			_lights[key].queue_free()
			_lights.erase(key)
	for key in _lamp_nodes.keys():
		if not seen.has(key):
			_lamp_nodes[key].queue_free()
			_lamp_nodes.erase(key)

# ------------------------------------------------------------------ plates and weights
func _plate_texture(down: bool) -> Texture2D:
	if _plate_tex.has(down): return _plate_tex[down]
	var w := 192
	var h := 96
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in w:
			var u := absf(x + 0.5 - w * 0.5) / (w * 0.5) + absf(y + 0.5 - h * 0.5) / (h * 0.5)
			if u > 0.84: continue
			var col: Color
			if u > 0.78: col = Color(0.1, 0.1, 0.11)                                   # the gap around the plate
			elif u > 0.64: col = Color(0.78, 0.62, 0.12) if (int(x + y * 2.0) / 16) % 2 == 0 else Color(0.12, 0.12, 0.12)    # warning stripes
			else:
				var tread: bool = (int(x / 12.0 + y / 6.0) + int(x / 12.0 - y / 6.0 + 40.0)) % 2 == 0
				col = Color(0.36, 0.38, 0.4) if tread else Color(0.3, 0.32, 0.34)
				col = col.lightened(0.12 * (1.0 - float(y) / h))
			if down: col = col.darkened(0.3)
			img.set_pixel(x, y, col)
	var lamp := Color(0.3, 1.0, 0.45) if down else Color(0.5, 0.1, 0.08)
	for y in range(h / 2 - 5, h / 2 + 6):
		for x in range(w / 2 - 10, w / 2 + 11):
			var dx := (x - w * 0.5) / 10.0
			var dy := (y - h * 0.5) / 5.0
			if dx * dx + dy * dy <= 1.0: img.set_pixel(x, y, lamp)
	img.generate_mipmaps()
	_plate_tex[down] = ImageTexture.create_from_image(img)
	return _plate_tex[down]

func _make_plate(p: Dictionary, t: Vector2i) -> void:
	if p["node"] != null: return
	var s := Sprite2D.new()
	s.texture = _plate_texture(false)
	s.scale = Vector2(0.5, 0.5)
	s.position = MapView.w2s(t.x + 0.5, t.y + 0.5)
	_plate_layer.add_child(s)
	p["node"] = s
	p["tex"] = s.texture
	p["k"] = 2.0
	p["rect"] = Rect2(s.position - Vector2(48, 24), Vector2(96, 48))

func occupied(pid: String) -> Array:
	## Plates of a puzzle on which somebody alive is standing.
	var out: Array = []
	if map == null: return out
	for plate in _plate.get(pid, {}):
		var a = map.occ.get(_plate[pid][plate])
		if a != null and is_instance_valid(a) and not a.dead: out.append(plate)
	return out

func plate_free(pid: String, plate: String) -> bool:
	if not _plate.has(pid) or not _plate[pid].has(plate): return true
	var t: Vector2i = _plate[pid][plate]
	return not map.occ.has(t) and not map.is_blocked(t)

func step_on(pid: String, plate: String) -> void:
	if not _plate.has(pid) or not _plate[pid].has(plate) or map.player == null: return
	var t: Vector2i = _plate[pid][plate]
	if map.player.hex == t:
		G.say("The plate is down under your boots. It will come up again the moment you step off.")
		return
	if map.is_blocked(t):
		G.say("Something heavy is sitting on it already.")
		return
	if map.in_combat:
		map.combat.player_move(t)
	else:
		map.player.speed = 4.6
		map.player.walk(map.find_path(map.player.hex, t, map.player))

func _check_plates() -> void:
	for pid in _plate:
		var solved := Puzzles.solved(pid)
		var down: Array = Puzzles.plates_down(pid, occupied(pid))
		for plate in _plate[pid]:
			var key := "%s/%s" % [pid, plate]
			var now: bool = solved or down.has(plate)
			if bool(_down.get(key, false)) != now:
				_down[key] = now
				var p = map.props.get(_plate_prop[pid].get(plate, ""))
				if p != null and p["node"] is Sprite2D:
					p["node"].texture = _plate_texture(now)
					p["tex"] = p["node"].texture
				if not solved: Audio.sfx("ui_switch")
		if not solved: Puzzles.plates_update(pid, occupied(pid))

func _sync_weights(pid: String) -> void:
	## Puts every crate where the state says it is: at home, on a plate, or nowhere (carried).
	var s := Puzzles.st(pid)
	for e in parts.get(pid, []):
		var part := String(e[0])
		if not part.begins_with("w:"): continue
		var p = map.props.get(e[1])
		if p == null: continue
		var where := String(s["w"].get(part.substr(2), ""))
		var home := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
		var target = null
		if where == "": target = home
		elif where != "hand" and _plate.get(pid, {}).has(where): target = _plate[pid][where]
		elif where != "hand": target = home
		_move_prop(p, target)
	for plate in _plate.get(pid, {}):                       # a plate that lost its crate can be clicked again
		var t: Vector2i = _plate[pid][plate]
		var pp = map.props.get(_plate_prop[pid].get(plate, ""))
		if pp != null and not map.prop_tile.has(t): map.prop_tile[t] = pp

func _move_prop(p: Dictionary, target) -> void:
	var id := String(p["id"])
	var home := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
	if not _home.has(id): _home[id] = {"rect": p["rect"], "pos": p["node"].position if p["node"] != null else Vector2.ZERO}
	var cur = p["tiles"][0] if not (p["tiles"] as Array).is_empty() else null
	if cur == target: return
	if cur != null:
		if map.prop_tile.get(cur) == p: map.prop_tile.erase(cur)
		map.set_blocked(cur, false)
		map.coverg[map.ti(cur)] = 0
	p["tiles"] = []
	if target == null:
		if p["node"] != null: p["node"].visible = false
		p["rect"] = Rect2()
		return
	var t: Vector2i = target
	var delta: Vector2 = MapView.w2s(t.x + 0.5, t.y + 0.5) - MapView.w2s(home.x + 0.5, home.y + 0.5)
	if p["node"] != null:
		p["node"].visible = true
		p["node"].position = _home[id]["pos"] + delta
	var r: Rect2 = _home[id]["rect"]
	p["rect"] = Rect2(r.position + delta, r.size)
	p["tiles"] = [t]
	map.prop_tile[t] = p
	map.set_blocked(t, true)
	map.coverg[map.ti(t)] = 25

# ------------------------------------------------------------------ hazards
func _hazard_tiles(d: Dictionary) -> Array:
	var out: Array = []
	var want := String(d.get("match", ""))
	for r in d.get("tiles", []):
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])):
				var t := Vector2i(x, y)
				if not map.inside(t) or map.walls.has(t): continue
				var ft := String(map.floor_type[map.ti(t)])
				if ft == "" or (want != "" and ft != want): continue
				var p = map.prop_tile.get(t)
				if p != null and p["def"].has("door"): continue
				out.append(t)
	return out

func _solid_here(t: Vector2i) -> bool:
	var p = map.prop_tile.get(t)
	if p == null: return false
	var pd: Dictionary = p["def"]
	return not pd.has("door") and pd.get("solid", not pd.get("flat", false))

func _apply_hazard(pid: String, at_load: bool) -> void:
	var d: Dictionary = defs[pid]
	var done := Puzzles.solved(pid)
	var gas := String(d.get("type", "flood")) == "gas"
	var base := String(d.get("match", "")) != ""           # the tiles are real water floor
	if gas:
		for t in _tiles[pid]:
			if done: _gas.erase(t)
			else: _gas[t] = pid
		if not done and not _fx.has(pid): _make_gas(pid)
		elif done and _fx.has(pid):
			_fx[pid].emitting = false
	elif base:
		if done and not _dry.has(pid):
			var dry := String(d.get("dry_floor", "concrete_cracked"))
			for t in _tiles[pid]:
				map.floor_type[map.ti(t)] = dry
				if not _solid_here(t): map.set_blocked(t, false)
			_dry[pid] = _make_dry(_tiles[pid], dry, at_load)
	else:
		if not done and (_mine[pid] as Array).is_empty():
			for t in _tiles[pid]:
				if not map.is_blocked(t) and not map.occ.has(t):
					map.set_blocked(t, true)
					_mine[pid].append(t)
		elif done:
			for t in _mine[pid]:
				if not _solid_here(t): map.set_blocked(t, false)
			_mine[pid] = []
	if done and at_load: _alpha[pid] = 0.0
	if _haz_layer != null: _haz_layer.queue_redraw()

func _quad_mesh(tiles: Array) -> ArrayMesh:
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	for t in tiles:
		var cs := [Vector2(t.x, t.y), Vector2(t.x + 1, t.y), Vector2(t.x + 1, t.y + 1), Vector2(t.x, t.y + 1)]
		for i in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = cs[i]
			verts.append(MapView.w2s(p.x, p.y))
			uvs.append(p / 8.0)
			cols.append(Color(1, 1, 1, 1))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m

func _make_dry(tiles: Array, floor_id: String, at_load: bool) -> MeshInstance2D:
	## The floor that was under the water: the same textured quads the map uses for its floors, laid over the water.
	var mi := MeshInstance2D.new()
	mi.mesh = _quad_mesh(tiles)
	mi.texture = DB.tex("floors/%s.png" % floor_id)
	mi.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mi.z_index = -19
	mi.modulate = Color(0.6, 0.66, 0.7, 1.0 if at_load else 0.0)        # wet concrete
	map.add_child(mi)
	if not at_load:
		var tw := mi.create_tween()
		tw.tween_property(mi, "modulate:a", 1.0, 3.0)
	return mi

func _make_gas(pid: String) -> void:
	var tiles: Array = _tiles[pid]
	if tiles.is_empty(): return
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.9)); g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); gt.width = 96; gt.height = 96
	var pts := PackedVector2Array()
	for t in tiles: pts.append(MapView.w2s(t.x + 0.5, t.y + 0.5) + Vector2(0, -20))
	var p := CPUParticles2D.new()
	p.texture = gt
	p.amount = clampi(tiles.size() / 2, 8, 70)
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
	p.emission_points = pts
	p.direction = Vector2(0.3, -1)
	p.spread = 60.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.9
	p.color = Color(0.66, 0.82, 0.2, 0.24)
	p.z_index = 45
	map.add_child(p)
	_fx[pid] = p

func _on_step() -> void:
	_check_plates()
	if map.player == null: return
	var pid = _gas.get(map.player.hex)
	if pid == null or Puzzles.solved(pid): return
	var d: Dictionary = defs[pid]
	if Puzzles.masked():
		if not _warned.has(pid):
			_warned[pid] = true
			G.say("The air in here is yellow. The filter of your mask rattles with every breath, and holds.", "good")
		return
	if not _warned.has(pid):
		_warned[pid] = true
		map.player.stop()
		G.say(String(d.get("warn_text", "Your eyes run and your throat closes. Gas. Every step in here will cost you; a filter mask would not.")), "bad")
	var dmg := int(d.get("dmg", 3))
	if G.attr("END") >= 8: dmg = maxi(1, dmg / 2)
	G.hurt(dmg)

func _process(dt: float) -> void:
	if map == null or defs.is_empty(): return
	_t += dt
	_poll += dt
	if _poll >= 0.25:
		_poll = 0.0
		if not _plate.is_empty(): _check_plates()
	var moving := false
	for pid in _alpha:
		var want := 0.0 if Puzzles.solved(pid) else 1.0
		if _alpha[pid] != want:
			_alpha[pid] = move_toward(_alpha[pid], want, dt / 2.5)
			moving = true
		elif want > 0.0 and String(defs[pid].get("match", "")) == "": moving = true
	_anim += dt
	if moving and _anim >= 0.12:
		_anim = 0.0
		_haz_layer.queue_redraw()

class _Haz extends Node2D:
	var ext
	func _draw() -> void:
		if ext == null: return
		for pid in ext._tiles:
			var d: Dictionary = ext.defs[pid]
			var gas := String(d.get("type", "flood")) == "gas"
			var base := String(d.get("match", "")) != ""
			var a: float = ext._alpha.get(pid, 0.0)
			if base and not gas:
				if a >= 0.99: continue
				# what the water left behind on the dry floor: a few dark pools
				for t in ext._tiles[pid]:
					if (t.x * 7 + t.y * 13) % 6 != 0: continue
					var c: Vector2 = MapView.w2s(t.x + 0.5, t.y + 0.5)
					var pts := PackedVector2Array()
					for i in 14:
						var an := TAU * i / 14.0
						pts.append(c + Vector2(cos(an) * (20.0 + 6.0 * sin(an * 3.0 + t.x)), sin(an) * (9.0 + 2.0 * cos(an * 2.0 + t.y))))
					draw_colored_polygon(pts, Color(0.05, 0.12, 0.15, 0.5 * (1.0 - a)))
				continue
			if a <= 0.01: continue
			var col := Color(0.52, 0.72, 0.14, 0.27 * a) if gas else Color(0.06, 0.22, 0.26, 0.8 * a)
			for t in ext._tiles[pid]:
				var poly := PackedVector2Array([MapView.w2s(t.x, t.y), MapView.w2s(t.x + 1, t.y), MapView.w2s(t.x + 1, t.y + 1), MapView.w2s(t.x, t.y + 1)])
				draw_colored_polygon(poly, col)
				if gas: continue
				var k: float = 0.5 + 0.5 * sin(ext._t * 1.3 + float((t.x * 7 + t.y * 13) % 10))
				var c2: Vector2 = MapView.w2s(t.x + 0.5, t.y + 0.5)
				draw_line(c2 + Vector2(-16.0 + 8.0 * k, 3.0), c2 + Vector2(8.0 + 8.0 * k, 3.0), Color(0.62, 0.86, 0.9, 0.2 * a * k), 1.5)

class _Lamp extends Node2D:
	var col := Color.RED
	var off := Vector2.ZERO
	func _draw() -> void:
		draw_circle(off, 7.0, Color(col.r, col.g, col.b, 0.22))
		draw_circle(off, 3.8, col)
		draw_circle(off + Vector2(-1.2, -1.2), 1.3, Color(1, 1, 1, 0.85))
