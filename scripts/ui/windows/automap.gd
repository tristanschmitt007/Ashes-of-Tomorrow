extends Control
## Local map (key Tab, HUD button MAP). Draws the current map from gs.map: floors, walls, doors, exits, building names,
## the party, known people, visible enemies and points of interest, in the game's isometric orientation or as a flat plan.
## Outdoor maps are shown completely; indoor maps (outdoor: false) only where MapView.seen_tiles says the player has looked.
## Callable from other code and tests: marks(kind), zone_names(), exit_labels(), explored_tiles(), zoom_by(f, at),
## pan_by(px), center_on_player(), fit(), set_iso(on), texts().

const TERMINAL_PROPS := ["t_pc", "console", "desk_terminal", "printer_terminal"]
const STAIR_WORDS := ["stairs", "ladder", "hatch", "elevator"]
const ROADS := ["asphalt", "cobble", "concrete", "concrete_cracked", "gravel", "metal_plate", "deck_steel", "metal_grate"]
const COL := {"player": Color("ffffff"), "companion": Color("7dffb0"), "npc": Color("2fa860"), "hostile": Color("ff5a48"), "door_open": Color("56ff8a"),
	"door_closed": Color("56ff8a"), "door_locked": Color("ffb648"), "exit": Color("ffd24a"), "stairs": Color("8fe0ff"), "terminal": Color("b6ff6a"),
	"container": Color("d9c9a3"), "container_empty": Color("7d745e")}
const LEGEND := [["player", "You"], ["companion", "Companion"], ["npc", "Someone you have seen"], ["hostile", "Enemy in sight"], ["door_open", "Door, open"],
	["door_closed", "Door, closed"], ["door_locked", "Door, locked"], ["exit", "Way out"], ["stairs", "Stairs, ladder, hatch"], ["terminal", "Terminal"],
	["container", "Container"], ["container_empty", "Container, emptied"]]
const WALL := Color(0.30, 0.92, 0.50)
const ORDER := ["container_empty", "container", "door_open", "door_closed", "door_locked", "terminal", "stairs", "npc", "hostile", "companion", "player"]

var iso := true
var _gs
var _map
var _w := 0
var _h := 0
var _full := true                  # outdoor map: everything is drawn
var _tex: ImageTexture
var _marks: Array = []             # {kind, pos (tile coords), label}
var _zones: Array = []             # {rect, name}
var _exits: Array = []             # {rect, label}
var _bounds := Rect2()             # drawn part of the map in tile coords
var _explored := 0
var _scale := 10.0                 # pixels per tile edge
var _focus := Vector2.ZERO         # tile coords shown at the centre of the canvas
var _touched := false              # the user moved or zoomed; do not refit on resize
var _canvas: Control
var _status: Label
var _mode_btn: Button
var _blink := 0.0
var _frame0 := -1
var _drag := false

func open(gs, _arg) -> void:
	_gs = gs
	_map = gs.map
	_frame0 = Engine.get_process_frames()
	var d: Dictionary = _map.def if _map != null else {}
	var w := UI.make_window("MAP: %s" % String(d.get("name", "UNKNOWN")).to_upper(), Vector2(1320, 780), gs.close_window)
	add_child(w["root"])
	var head: HBoxContainer = w["header"]
	var region: String = DB.regions.get(d.get("region", ""), {}).get("name", "")
	var sub := UI.label(region.to_upper() if region != "" else ("SURFACE" if d.get("outdoor", true) else "INTERIOR"), 18, UI.BRASS.darkened(0.25), "condb")
	head.add_child(sub); head.move_child(sub, 1)
	var at := 3
	_mode_btn = UI.button("PLAN VIEW", func(): set_iso(not iso), 120, "Switch between the tilted view of the game and a flat plan")
	for b in [_mode_btn, UI.button("-", func(): zoom_by(1.0 / 1.25), 44, "Zoom out (mouse wheel)"), UI.button("+", func(): zoom_by(1.25), 44, "Zoom in (mouse wheel)"),
			UI.button("FIT", fit, 70, "Show the whole map"), UI.button("FIND ME", center_on_player, 110, "Centre the map on yourself")]:
		head.add_child(b); head.move_child(b, at); at += 1
	var h := UI.hbox(14)
	w["body"].add_child(h)
	var left := UI.vbox(6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var cv := _Canvas.new()
	cv.win = self
	_canvas = cv
	_canvas.clip_contents = true
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.resized.connect(func(): if not _touched: fit())
	left.add_child(_canvas)
	_status = UI.label("", 16, UI.GREEN_DIM)
	_status.clip_text = true
	left.add_child(_status)
	var line := ColorRect.new()
	line.color = UI.GREEN_DARK; line.custom_minimum_size = Vector2(2, 0)
	h.add_child(line)
	var leg := UI.vbox(5)
	leg.custom_minimum_size.x = 250
	h.add_child(leg)
	leg.add_child(UI.label("LEGEND", 20, UI.AMBER, "condb"))
	for e in LEGEND:
		var row := UI.hbox(10)
		var ic := _Icon.new()
		ic.win = self; ic.kind = e[0]
		ic.custom_minimum_size = Vector2(26, 24)
		row.add_child(ic)
		row.add_child(UI.label(String(e[1]), 16, UI.GREEN))
		leg.add_child(row)
	var wl := UI.hbox(10)
	var wi := ColorRect.new(); wi.color = WALL; wi.custom_minimum_size = Vector2(26, 6); wi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wl.add_child(wi); wl.add_child(UI.label("Wall", 16, UI.GREEN))
	leg.add_child(wl)
	leg.add_child(UI.spacer(0, 8))
	var info := UI.label("", 15, UI.GREEN_DIM)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 240
	leg.add_child(info)
	leg.add_child(UI.spacer(0, 0, true))
	var help := UI.label("Drag: move the map\nWheel: zoom\nTab or Esc: close", 15, UI.GREEN_DARK.lightened(0.3))
	leg.add_child(help)
	if _map == null or d.is_empty() or _map.player == null:
		_status.text = "No map data."
		info.text = "There is nothing to draw here."
		return
	if _map.has_method("mark_seen"): _map.mark_seen()
	_collect()
	if bool(d.get("grown", false)): info.text = "The lie of the land is drawn. Ground you have walked is brighter; places get their names, people and containers appear once you have seen them. Explored: %d%%." % _walked_percent()
	elif _full: info.text = "You know this place. The whole layout is drawn; people and containers appear once you have seen them."
	else: info.text = "Only what you have seen is drawn. Explored: %d%% of this level." % explored_percent()
	_status.text = _default_status()
	fit()

func _process(dt: float) -> void:
	_blink += dt
	if _canvas != null and int(_blink * 12.0) != int((_blink - dt) * 12.0): _canvas.queue_redraw()

func _unhandled_key_input(ev: InputEvent) -> void:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or Engine.get_process_frames() == _frame0: return
	match k.keycode:
		KEY_TAB:
			get_viewport().set_input_as_handled()
			_gs.close_window()
		KEY_EQUAL, KEY_PLUS, KEY_KP_ADD: zoom_by(1.25)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom_by(1.0 / 1.25)
		KEY_HOME: center_on_player()

# ---------------------------------------------------------------- data
func _seen(x: int, y: int) -> bool:
	if _full: return true
	var s: PackedByteArray = _map.seen_tiles
	var i := y * _w + x
	return i >= 0 and i < s.size() and s[i] == 1

func _seen_raw(t: Vector2i) -> bool:
	## Has the player ever looked at this tile (also tracked on outdoor maps)?
	if not ("seen_tiles" in _map): return true
	var s: PackedByteArray = _map.seen_tiles
	var i := t.y * _w + t.x
	return t.x >= 0 and t.y >= 0 and t.x < _w and t.y < _h and i < s.size() and s[i] == 1

func _any_seen(r: Rect2i, raw := false) -> bool:
	for y in range(maxi(0, r.position.y), mini(_h, r.end.y)):
		for x in range(maxi(0, r.position.x), mini(_w, r.end.x)):
			if (_seen_raw(Vector2i(x, y)) if raw else _seen(x, y)): return true
	return false

func _touches_seen_floor(x: int, y: int) -> bool:
	## Wall corners are never hit by a sight ray; they are drawn when a seen open tile touches them.
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var nx: int = x + dx
			var ny: int = y + dy
			if nx < 0 or ny < 0 or nx >= _w or ny >= _h or not _seen(nx, ny): continue
			if _map.opaque[ny * _w + nx] == 0 and not _map.walls.has(Vector2i(nx, ny)): return true
	return false

func _map_name(id: String) -> String:
	var d: Dictionary = G.state["maps"].get(id, {}).get("def", {})
	if d.is_empty(): d = DB.map(id)
	return String(d.get("name", id.replace("_", " ").capitalize()))

func _target_name(to: String) -> String:
	if to == "" or to == "world": return "the world map"
	var parts := to.split(":")
	return _map_name(parts[1] if parts.size() > 1 else parts[0])

func _collect() -> void:
	var d: Dictionary = _map.def
	_w = _map.w; _h = _map.h
	_full = d.get("outdoor", true) or not ("seen_tiles" in _map)
	_marks.clear(); _zones.clear(); _exits.clear()
	# layout image: one pixel per tile
	var img := Image.create(maxi(1, _w), maxi(1, _h), false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var x0 := _w; var y0 := _h; var x1 := -1; var y1 := -1
	_explored = 0
	var walkable := 0
	var dim: bool = _full and bool(d.get("grown", false))
	var cr: Array = d.get("core", [0, 0, 0, 0])
	var core := Rect2i(int(cr[0]), int(cr[1]), int(cr[2]), int(cr[3]))
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var ft: String = _map.floor_type[i]
			var wall: bool = _map.walls.has(Vector2i(x, y))
			if ft == "" and not wall: continue
			walkable += 1
			if not _seen(x, y) and not (wall and _touches_seen_floor(x, y)): continue
			_explored += 1
			var c: Color
			if wall: c = WALL
			else:
				if ft == "water": c = Color(0.04, 0.17, 0.26)
				elif ft == "toxic" or ft == "toxic_deep": c = Color(0.16, 0.24, 0.03)
				elif MapView.HARD.has(ft): c = Color(0.06, 0.27, 0.15)
				elif ROADS.has(ft): c = Color(0.05, 0.20, 0.11)
				else: c = Color(0.025, 0.115, 0.06)
				if _map.blocked[i] == 1 and ft != "water" and not _map.prop_tile.get(Vector2i(x, y), {}).get("def", {}).has("door"): c = c.lerp(WALL, 0.22)
			if dim and not _seen_raw(Vector2i(x, y)) and not core.has_point(Vector2i(x, y)): c = c.darkened(0.35)      # wide land nobody has walked yet
			img.set_pixel(x, y, c)
			x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
	_tex = ImageTexture.create_from_image(img)
	_bounds = Rect2(x0, y0, x1 - x0 + 1, y1 - y0 + 1) if x1 >= 0 else Rect2(0, 0, _w, _h)
	_walkable = maxi(1, walkable)
	# zones (buildings, rooms)
	for z in _map.zones:
		var zd: Dictionary = z["def"]
		if String(zd.get("name", "")) == "": continue
		if _any_seen(z["rect"]): _zones.append({"rect": Rect2(z["rect"]), "name": String(zd["name"])})
	# what lies out in the land around (scripts/systems/outland.gd): named once somebody has been there
	for q in d.get("places", []):
		var qr := Rect2i(int(q["x"]), int(q["y"]), int(q["w"]), int(q["h"]))
		if _any_seen(qr, true): _zones.append({"rect": Rect2(qr), "name": String(q["name"])})
	# exits
	for e in d.get("exits", []):
		var r := Rect2i(int(e["x"]), int(e["y"]), int(e.get("w", 1)), int(e.get("h", 1)))
		if not _any_seen(r): continue
		var tn := _target_name(String(e.get("to", "world")))
		var label := ("%s (to %s)" % [e["name"], tn]) if String(e.get("name", "")) != "" else ("To %s" % tn)
		_exits.append({"rect": Rect2(r), "label": label})
		_marks.append({"kind": "exit", "pos": Rect2(r).get_center(), "label": label})
	# props: doors, containers, stairs, terminals
	for pid in _map.props:
		var p: Dictionary = _map.props[pid]
		var pd: Dictionary = p["def"]
		var size: Vector2i = p["size"]
		var rect := Rect2i(int(pd["x"]), int(pd["y"]), size.x, size.y)
		var pos := Rect2(rect).get_center()
		var pname := String(pd.get("name", String(pd.get("prop", "door")).replace("_", " ").capitalize()))
		var prop: String = pd.get("prop", "")
		if pd.has("door"):
			if not _any_seen(rect, dim and not core.has_point(rect.position)): continue
			var dd: Dictionary = pd["door"]
			var locked: bool = (int(dd.get("lock", 0)) > 0 or String(dd.get("key", "")) != "") and not dd.get("unlocked", false)
			var kind := "door_open" if dd.get("open", false) else ("door_locked" if locked else "door_closed")
			_marks.append({"kind": kind, "pos": pos, "label": "%s (%s)" % [pname, {"door_open": "open", "door_closed": "closed", "door_locked": "locked"}[kind]]})
		elif pd.has("container"):
			if not _any_seen(rect, true): continue
			var cd: Dictionary = pd["container"]
			var empty: bool = cd.has("inv") and (cd["inv"] as Array).is_empty()
			var note := "emptied" if empty else ("searched" if cd.has("inv") else ("locked" if (int(cd.get("lock", 0)) > 0 and not cd.get("unlocked", false)) else "not searched"))
			_marks.append({"kind": "container_empty" if empty else "container", "pos": pos, "label": "%s (%s)" % [pname, note]})
		else:
			var to := String(pd.get("to", ""))
			for ef in (pd.get("use", []) if pd.get("use", []) is Array else [pd.get("use")]):
				var s := String(ef)
				var k := s.find("goto_map('")
				if k >= 0 and to == "": to = "map:" + s.substr(k + 10, s.find("'", k + 10) - k - 10)
				if s.begins_with("world_map(") and to == "": to = "world"
			var stair := to != ""
			for wd in STAIR_WORDS:
				if prop.begins_with(wd): stair = true
			if stair:
				if not _any_seen(rect): continue
				_marks.append({"kind": "stairs", "pos": pos, "label": ("%s (to %s)" % [pname, _target_name(to)]) if to != "" else pname})
			elif TERMINAL_PROPS.has(prop) or pname.to_lower().find("terminal") >= 0 or pname.to_lower().find("computer") >= 0:
				if not _any_seen(rect): continue
				_marks.append({"kind": "terminal", "pos": pos, "label": pname})
	# people
	var pl = _map.player
	var sight := Rules.sight(G.player)
	for a in _map.actors:
		if a.dead: continue
		var pos: Vector2 = MapView.hex_center(a.hex)
		var nm := String(a.c.get("name", "Someone"))
		if a == pl: _marks.append({"kind": "player", "pos": pos, "label": "You"})
		elif a.c.get("companion", false) or (a.c.get("team", "") == "player"): _marks.append({"kind": "companion", "pos": pos, "label": nm})
		elif a.hostile_now:
			if MapView.hex_dist(pl.hex, a.hex) <= sight and _map.los(pl.hex, a.hex): _marks.append({"kind": "hostile", "pos": pos, "label": "%s (hostile)" % nm})
		elif _seen_raw(a.hex): _marks.append({"kind": "npc", "pos": pos, "label": nm})
	_marks.sort_custom(func(m1, m2): return ORDER.find(m1["kind"]) < ORDER.find(m2["kind"]))

var _walkable := 1

# ---------------------------------------------------------------- public
func marks(kind := "") -> Array:
	## Labels of the map markers, optionally of one kind (see COL for the kinds).
	var out: Array = []
	for m in _marks:
		if kind == "" or m["kind"] == kind: out.append(m["label"])
	return out

func zone_names() -> Array:
	var out: Array = []
	for z in _zones: out.append(z["name"])
	return out

func exit_labels() -> Array:
	var out: Array = []
	for e in _exits: out.append(e["label"])
	return out

func _walked_percent() -> int:
	var n := 0
	for v in (_map.seen_tiles as PackedByteArray): n += v
	return int(round(100.0 * n / float(_walkable)))
func explored_tiles() -> int: return _explored
func explored_percent() -> int: return int(round(100.0 * _explored / float(_walkable)))

func texts(n: Node = null) -> Array:
	var out: Array = []
	if n == null: n = self
	if n is Label or n is Button or n is RichTextLabel:
		if String(n.text) != "": out.append(String(n.text))
	for c in n.get_children(): out.append_array(texts(c))
	return out

func set_iso(on: bool) -> void:
	iso = on
	_mode_btn.text = "PLAN VIEW" if iso else "TILTED VIEW"
	_touched = false
	fit()

func fit() -> void:
	## Show everything that is drawn.
	if _canvas == null: return
	var cs := _canvas.size
	if cs.x < 8 or cs.y < 8: cs = Vector2(960, 620)
	var b := _bounds.grow(1.5)
	var need: Vector2 = Vector2(b.size.x + b.size.y, (b.size.x + b.size.y) * 0.5) if iso else b.size
	_scale = clampf(minf(cs.x / maxf(1.0, need.x), cs.y / maxf(1.0, need.y)) * 0.96, 2.0, 30.0)
	_focus = b.get_center()
	_canvas.queue_redraw()

func center_on_player() -> void:
	if _map == null or _map.player == null: return
	_focus = MapView.hex_center(_map.player.hex)
	_touched = true
	_canvas.queue_redraw()

func zoom_by(f: float, at = null) -> void:
	## Zoom around a canvas point (default: the centre).
	var p: Vector2 = at if at is Vector2 else _canvas.size * 0.5
	var before := xf().affine_inverse() * p
	_scale = clampf(_scale * f, 2.0, 48.0)
	_focus += before - xf().affine_inverse() * p
	_touched = true
	_canvas.queue_redraw()

func pan_by(px: Vector2) -> void:
	## Move the map by a distance in screen pixels.
	_focus -= xf().affine_inverse().basis_xform(px)
	_focus = _focus.clamp(Vector2.ZERO, Vector2(_w, _h))
	_touched = true
	_canvas.queue_redraw()

func xf() -> Transform2D:
	## Tile coordinates -> canvas pixels.
	var s := _scale
	var t := Transform2D(Vector2(s, s * 0.5), Vector2(-s, s * 0.5), Vector2.ZERO) if iso else Transform2D(Vector2(s, 0), Vector2(0, s), Vector2.ZERO)
	var cs := _canvas.size if (_canvas != null and _canvas.size.x >= 8) else Vector2(960, 620)
	t.origin = cs * 0.5 - t.basis_xform(_focus)
	return t

# ---------------------------------------------------------------- input
func _default_status() -> String:
	return "%s   |   %s" % [G.time_text(), "Hover over a marker to read it." if _marks.size() > 0 else "Nothing marked yet."]

func _on_canvas_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed: zoom_by(1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed: zoom_by(1.0 / 1.15, mb.position)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]: _drag = mb.pressed
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _drag and mm.button_mask != 0: pan_by(mm.relative)
		else:
			_drag = false
			_status.text = hover_text(mm.position)

func hover_text(p: Vector2) -> String:
	## What lies under a canvas position: the nearest marker, else the building, else nothing.
	var t := xf()
	var best := ""
	var bd := 14.0
	for m in _marks:
		var dd := (t * (m["pos"] as Vector2)).distance_to(p)
		if dd <= bd:
			bd = dd; best = m["label"]
	if best != "": return best
	var tp := t.affine_inverse() * p
	for e in _exits:
		if (e["rect"] as Rect2).has_point(tp): return e["label"]
	for z in _zones:
		if (z["rect"] as Rect2).has_point(tp): return z["name"]
	return _default_status()

# ---------------------------------------------------------------- drawing
func _quad(t: Transform2D, r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([t * r.position, t * Vector2(r.end.x, r.position.y), t * r.end, t * Vector2(r.position.x, r.end.y)])

func _text(ci: CanvasItem, pos: Vector2, s: String, size: int, col: Color, font: Font) -> void:
	var ts := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var at := pos + Vector2(-ts.x * 0.5, ts.y * 0.3)
	ci.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.0, 0.03, 0.01, 0.92))
	ci.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func draw_symbol(ci: CanvasItem, kind: String, p: Vector2, r: float) -> void:
	var c: Color = COL.get(kind, UI.GREEN)
	match kind:
		"player":
			var pulse := 1.0 + 0.6 * (0.5 + 0.5 * sin(_blink * 5.0))
			ci.draw_arc(p, r * 1.5 * pulse, 0, TAU, 24, Color(1, 1, 1, 0.75), 1.5, true)
			ci.draw_circle(p, r, UI.GREEN)
			ci.draw_circle(p, r * 0.5, c)
		"companion":
			ci.draw_circle(p, r * 0.85, c)
			ci.draw_arc(p, r * 1.3, 0, TAU, 20, c, 1.2, true)
		"npc":
			ci.draw_circle(p, r * 0.7, c)
			ci.draw_arc(p, r * 0.7, 0, TAU, 16, UI.GREEN, 1.0, true)
		"hostile":
			ci.draw_circle(p, r * 0.85, c)
			ci.draw_arc(p, r * 0.85, 0, TAU, 16, Color(1, 0.85, 0.8), 1.0, true)
		"door_open":
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), Color(0, 0.05, 0.02), true)
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), c, false, 1.5)
		"door_closed", "door_locked":
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), c, true)
			ci.draw_rect(Rect2(p - Vector2(r, r) * 0.7, Vector2(r, r) * 1.4), Color(0, 0.05, 0.02), false, 1.0)
			if kind == "door_locked": ci.draw_rect(Rect2(p - Vector2(r, r) * 0.25, Vector2(r, r) * 0.5), Color(0.1, 0.05, 0.0), true)
		"exit":
			for i in 2:
				var o := Vector2((i - 0.5) * r * 1.1, 0)
				ci.draw_polyline(PackedVector2Array([p + o + Vector2(-r * 0.5, -r * 0.8), p + o + Vector2(r * 0.3, 0), p + o + Vector2(-r * 0.5, r * 0.8)]), c, 2.0, true)
		"stairs":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, r * 0.8), p + Vector2(r, r * 0.8), p + Vector2(r, -r * 0.9)]), c)
			ci.draw_polyline(PackedVector2Array([p + Vector2(-r, r * 0.8), p + Vector2(r, r * 0.8), p + Vector2(r, -r * 0.9), p + Vector2(-r, r * 0.8)]), Color(0, 0.05, 0.02), 1.0, true)
		"terminal":
			ci.draw_rect(Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6)), Color(0, 0.05, 0.02), true)
			ci.draw_rect(Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2, r * 1.6)), c, false, 1.5)
			ci.draw_rect(Rect2(p - Vector2(r, r * 0.8) * 0.45, Vector2(r * 2, r * 1.6) * 0.45), c, true)
		"container", "container_empty":
			ci.draw_rect(Rect2(p - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), Color(0, 0.05, 0.02), true)
			ci.draw_rect(Rect2(p - Vector2(r, r * 0.7), Vector2(r * 2, r * 1.4)), c, false, 1.5)
			ci.draw_line(p + Vector2(-r, -r * 0.1), p + Vector2(r, -r * 0.1), c, 1.5)

func draw_map(ci: Control) -> void:
	if _tex == null: return
	var t := xf()
	ci.draw_set_transform_matrix(t)
	ci.draw_texture_rect(_tex, Rect2(0, 0, _w, _h), false)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	var cond: Font = UI.f_condb
	# building outlines
	for z in _zones:
		var q := _quad(t, z["rect"])
		q.append(q[0])
		ci.draw_polyline(q, Color(0.34, 1.0, 0.54, 0.28), 1.0, true)
	# exits
	for e in _exits:
		var q := _quad(t, e["rect"])
		ci.draw_colored_polygon(q, Color(1.0, 0.82, 0.29, 0.28 + 0.12 * sin(_blink * 3.0)))
		q.append(q[0])
		ci.draw_polyline(q, COL["exit"], 1.5, true)
	# building names (under the markers, so that nothing in a small room is hidden by its name)
	if _scale >= 4.5:
		for z in _zones:
			_text(ci, t * (z["rect"] as Rect2).get_center(), String(z["name"]).to_upper(), 15 if _scale < 9.0 else 17, Color(0.75, 1.0, 0.82), cond)
	# markers
	var r := clampf(_scale * 0.42, 4.5, 9.0)
	for m in _marks:
		if m["kind"] == "exit": continue
		draw_symbol(ci, m["kind"], t * (m["pos"] as Vector2), r * (1.25 if m["kind"] == "player" else 1.0))
	for e in _exits:
		var c := t * (e["rect"] as Rect2).get_center()
		c = c.clamp(Vector2(90, 16), ci.size - Vector2(90, 16))
		_text(ci, c + Vector2(0, -r - 12), String(e["label"]).to_upper(), 15, COL["exit"], cond)

class _Canvas extends Control:
	var win
	func _draw() -> void:
		win.draw_map(self)

class _Icon extends Control:
	var win
	var kind := ""
	func _draw() -> void:
		win.draw_symbol(self, kind, size * 0.5, 7.0)
