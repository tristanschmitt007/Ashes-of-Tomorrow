extends Node
## Map extension "questmarks" (A28), reached with G.mapview.ext["questmarks"].
##   * floating markers over quest givers ("!"), quest targets (arrow) and people or boards where something can be
##     handed in ("?"), drawn on their own canvas layer so that night and coloured light do not dim them,
##   * turns the notice boards of towns and settlements into job boards (window `jobs`),
##   * reports kills and the map that was entered to scripts/systems/quests.gd (counters, clearance jobs, missing persons).
## `marks`: [{kind: "offer" | "target" | "ready", quest, tracked, actor? | prop? | tile?}], rebuilt a few times a second.

const Quests = preload("res://scripts/systems/quests.gd")
const AMBER := Color("ffb648")
const GREEN := Color("56ff8a")
const DARK := Color(0.02, 0.05, 0.03, 0.92)

var map
var marks: Array = []
var _layer: CanvasLayer
var _canvas: Node2D
var _dirty := true
var _clock := 0.0
var _slow := 0.0

func attach(m) -> void:
	map = m
	_upgrade_boards()
	if map.combat != null and not map.combat.killed.is_connected(_on_killed): map.combat.killed.connect(_on_killed)
	if map.combat != null and not map.combat.ended.is_connected(_on_fight_over): map.combat.ended.connect(_on_fight_over)      # A38 fix
	G.changed.connect(_mark_dirty)
	G.quest_changed.connect(_on_quest_changed)
	_layer = CanvasLayer.new()
	_layer.layer = 1
	_layer.follow_viewport_enabled = true
	add_child(_layer)
	_canvas = _Marks.new()
	_canvas.ext = self
	_layer.add_child(_canvas)
	Quests.on_enter_map(map)
	refresh()

func _mark_dirty() -> void:
	_dirty = true

func _on_quest_changed(_id) -> void:
	_dirty = true

func _on_killed(tgt, att) -> void:
	Quests.on_kill(tgt, att, map)
	_dirty = true

func _on_fight_over() -> void:
	# A38 fix: a clearance job is looked at again when the last one surrendered instead of dying
	Quests.on_combat_end(map)
	_dirty = true

func _upgrade_boards() -> void:
	## A plain notice board (a prop that only shows a text) in a town or settlement opens the job board instead;
	## its text is kept and shown there as the standing notices of the place.
	var loc: Dictionary = DB.locations.get(Quests.board_of(map), {})
	if not ["town", "settlement"].has(String(loc.get("type", ""))): return
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if not String(pd.get("prop", "")).begins_with("notice_board"): continue
		if pd.has("use") or pd.has("container") or pd.has("dialogue") or pd.has("door") or pd.has("to"): continue
		pd["board_text"] = String(pd.get("text", ""))
		pd.erase("text")
		pd["use"] = ["window('jobs')"]
		if not pd.has("desc"): pd["desc"] = "Notices, warnings, and work for anybody who can read."

func boards() -> Array:
	## Runtime props of this map that open the job board.
	var out: Array = []
	for pid in map.props:
		if Quests.is_board(map.props[pid]["def"]): out.append(map.props[pid])
	return out

func refresh() -> void:
	_dirty = false
	_clock = 0.0
	marks = Quests.map_marks(map) if map != null and is_instance_valid(map) else []

func kinds() -> Array:
	var out: Array = []
	for m in marks: out.append(m["kind"])
	return out

func mark_for_actor(aid: String) -> Dictionary:
	for m in marks:
		if m.has("actor") and is_instance_valid(m["actor"]) and m["actor"].id == aid: return m
	return {}

func _process(dt: float) -> void:
	_clock += dt
	_slow += dt
	if (_dirty and _clock >= 0.25) or _slow >= 1.0:
		_slow = 0.0
		refresh()

func mark_pos(m: Dictionary):
	## Where a marker floats (map coordinates), or null when its owner is gone or hidden.
	if m.has("actor"):
		var a = m["actor"]
		if not is_instance_valid(a) or a.dead or not a.visible: return null
		return a.position + Vector2(0, -(float(a.get("_frame")) * 0.78 * a.scale.y + 24.0))
	if m.has("prop"):
		var p: Dictionary = m["prop"]
		if not map.props.has(p["id"]): return null
		var r: Rect2 = p["rect"]
		if p["node"] != null and r.size.y > 0.0: return Vector2(r.position.x + r.size.x * 0.5, r.position.y - 14.0)
		var pd: Dictionary = p["def"]
		return MapView.w2s(float(pd["x"]) + p["size"].x * 0.5, float(pd["y"]) + p["size"].y * 0.5) + Vector2(0, -46)
	if m.has("tile"):
		var t: Vector2i = m["tile"]
		return MapView.w2s(t.x + 0.5, t.y + 0.5) + Vector2(0, -46)
	return null

class _Marks extends Node2D:
	var ext

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if ext == null or ext.map == null or ext.map.player == null: return
		var t := Time.get_ticks_msec() / 1000.0
		for m in ext.marks:
			var p = ext.mark_pos(m)
			if p == null: continue
			var k := 1.25 if m.get("tracked", false) else 1.0
			var bob := sin(t * 3.2 + float(p.x) * 0.013) * 3.0
			match String(m["kind"]):
				"offer": _sign(p + Vector2(0, bob), "!", AMBER, false, k)
				"ready": _sign(p + Vector2(0, bob), "?", AMBER, true, k)
				_: _arrow(p + Vector2(0, bob), GREEN, k, t if m.get("tracked", false) else -1.0)

	func _sign(p: Vector2, ch: String, col: Color, filled: bool, k: float) -> void:
		var r := 13.0 * k
		var pts := PackedVector2Array([p + Vector2(0, -r * 2.0), p + Vector2(r, -r), p, p + Vector2(-r, -r)])
		draw_colored_polygon(pts, col if filled else ext.DARK)
		pts.append(pts[0])
		draw_polyline(pts, ext.DARK if filled else col, 2.0, true)
		if filled: draw_polyline(pts, Color(1, 1, 1, 0.35), 1.0, true)
		var f: Font = UI.f_condb
		var fs := int(19 * k)
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, p + Vector2(-w * 0.5, -r + fs * 0.36), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ext.DARK if filled else col)

	func _arrow(p: Vector2, col: Color, k: float, pulse: float) -> void:
		var r := 10.0 * k
		var pts := PackedVector2Array([p, p + Vector2(-r, -r * 1.3), p + Vector2(-r * 0.4, -r * 1.3), p + Vector2(-r * 0.4, -r * 2.4),
			p + Vector2(r * 0.4, -r * 2.4), p + Vector2(r * 0.4, -r * 1.3), p + Vector2(r, -r * 1.3)])
		draw_colored_polygon(pts, col)
		pts.append(pts[0])
		draw_polyline(pts, ext.DARK, 2.0, true)
		if pulse >= 0.0:
			var a := 0.5 + 0.5 * sin(pulse * 4.0)
			draw_arc(p + Vector2(0, 6), 9.0 + 5.0 * a, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.75 - 0.5 * a), 2.0, true)
