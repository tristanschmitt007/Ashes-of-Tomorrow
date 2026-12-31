extends Node
## Keeps wide maps cheap (docs/PERFORMANCE.md). A map of 200 by 200 tiles has thousands of props and walls, the screen
## shows some hundred of them:
##   * every static sprite of MapView (props, walls, roofs, flat things) hangs in a cell of 16 by 16 tiles, and only the
##     cells near the screen are visible. The cells are y-sorted nodes inside MapView._ysort, so depth stays as it was.
##   * the ground of maps larger than WHOLE tiles is made in squares of 24 tiles: those on screen while loading, the
##     rest on worker threads in the seconds after (or at once when the camera gets there first).
## Things that move (people, animals, flames) are not part of this.

const Ground = preload("res://scripts/world/ground.gd")
const CELL := 16
const PATCH := 24
const WHOLE := 6400                          # tiles: smaller maps are made in one piece as they always were
const RIM := 220.0                           # px around the screen that count as near

var map: MapView
var _cells := {}                             # cell -> {tall, flat, rect, props: [prop ids], on}
var _shown: Array = []
var _view := Rect2()
var _ground := {}                            # patch -> Rect2i still to be made
var _jobs := {}                              # patch -> {task, res}
var _wet := {}                               # patch -> water in reach
var _args: Array = []

# ---------------------------------------------------------------- sprites
func cell(x: int, y: int) -> Dictionary:
	var k := Vector2i(x >> 4, y >> 4)
	if _cells.has(k): return _cells[k]
	var o := k * CELL
	var c := {"tall": null, "flat": null, "props": [], "on": true, "rect": Rect2(MapView.w2s(o.x, o.y + CELL).x, MapView.w2s(o.x, o.y).y, CELL * 96.0, CELL * 48.0)}
	_cells[k] = c
	_view = Rect2()
	return c

func put(node: CanvasItem, x: int, y: int, r: Rect2, flat: bool) -> void:
	var c := cell(x, y)
	var k := "flat" if flat else "tall"
	if c[k] == null:
		var n := Node2D.new()
		n.y_sort_enabled = not flat
		n.visible = c["on"]
		(map._decals if flat else map._ysort).add_child(n)
		c[k] = n
	c["rect"] = (c["rect"] as Rect2).merge(r)
	c[k].add_child(node)

func near_props() -> Array:
	## Ids of the props in the cells that are shown.
	refresh()
	var out: Array = []
	for c in _shown: out.append_array(c["props"])
	return out

func view_rect() -> Rect2:
	var vp := map.get_viewport()
	if vp == null: return Rect2()
	return map.get_global_transform_with_canvas().affine_inverse() * Rect2(Vector2.ZERO, vp.get_visible_rect().size)

func refresh(force := false) -> void:
	var v := view_rect()
	if not force and _view.size != Vector2.ZERO and v.position.distance_to(_view.position) < 40.0 and absf(v.size.x - _view.size.x) < 8.0: return
	_view = v
	var near := v.grow(RIM)
	_shown.clear()
	for k in _cells:
		var c: Dictionary = _cells[k]
		var on := near.intersects(c["rect"])
		if on: _shown.append(c)
		if on == c["on"]: continue
		c["on"] = on
		for n in [c["tall"], c["flat"]]:
			if n != null: n.visible = on
	if not _ground.is_empty(): _ground_near(near)

func _process(_dt: float) -> void:
	if map == null: return
	refresh()
	if not _ground.is_empty(): _ground_step()

func _exit_tree() -> void:
	for p in _jobs: WorkerThreadPool.wait_for_task_completion(_jobs[p]["task"])
	_jobs.clear()
	_ground.clear()

# ---------------------------------------------------------------- ground
func start_ground(x0: int, y0: int, x1: int, y1: int, args: Array) -> void:
	## args: order, hard, type_at, wall_at, walled (Ground.build). Both callables only read.
	for p in _jobs: WorkerThreadPool.wait_for_task_completion(_jobs[p]["task"])
	_jobs.clear()
	_ground.clear()
	_args = args
	for y in range(y0, y1, PATCH):
		for x in range(x0, x1, PATCH):
			_ground[Vector2i(x, y)] = Rect2i(x, y, mini(PATCH, x1 - x), mini(PATCH, y1 - y))

func ground_left() -> int: return _ground.size()

func finish_ground() -> void:
	## Makes everything that is missing now (tests, pictures).
	for p in _ground.keys(): _ground_now(p)

func _px(r: Rect2i) -> Rect2:
	return Rect2(MapView.w2s(r.position.x, r.end.y).x, MapView.w2s(r.position.x, r.position.y).y, (r.size.x + r.size.y) * 48.0, (r.size.x + r.size.y) * 24.0)

func _ground_near(near: Rect2) -> void:
	for p in _ground.keys():
		if near.intersects(_px(_ground[p])): _ground_now(p)

func _ground_now(p: Vector2i) -> void:
	if _jobs.has(p):
		WorkerThreadPool.wait_for_task_completion(_jobs[p]["task"])
		map.add_ground(_jobs[p]["res"])
		_jobs.erase(p)
	else: map.add_ground(_make(_ground[p]))
	_ground.erase(p)

func _ground_step() -> void:
	for p in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[p]["task"]):
			_ground_now(p)
			return                                        # one a frame
	if _jobs.size() >= 3: return
	var best = null
	var bd := 1.0e12
	var c := _view.get_center()
	for p in _ground:
		if _jobs.has(p): continue
		var d := _px(_ground[p]).get_center().distance_squared_to(c)
		if d < bd:
			bd = d
			best = p
	if best == null: return
	var job := {"res": {}}
	var r: Rect2i = _ground[best]
	job["task"] = WorkerThreadPool.add_task(func() -> void: job["res"] = _make(r), false, "ground")
	_jobs[best] = job

func _make(r: Rect2i) -> Dictionary:
	var type_at: Callable = _args[2]
	var m := 6                                            # tiles read around it: enough for the seams of dry ground ...
	for y in range(r.position.y - 11, r.end.y + 11):
		for x in range(r.position.x - 11, r.end.x + 11):
			if Ground.WET.has(type_at.call(x, y)):
				m = 11                                    # ... and for the depth of water
				break
		if m > 6: break
	return Ground.build(r.position.x, r.position.y, r.end.x, r.end.y, _args[0], _args[1], type_at, _args[3], _args[4], m)
