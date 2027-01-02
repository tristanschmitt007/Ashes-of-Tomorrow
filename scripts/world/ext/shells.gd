extends Node
## Map extension "shells" (A40): building shells (assets/roofs/tb_*, data/buildings.json) on a map.
## Started by the map itself: "on_enter": ["shells()"] (G.shells() adds this node to the MapView as ext["shells"]).
## A shell is the picture of a whole building over the wall tiles and furniture of its interior. The engine draws it as
## the roof of a zone that covers the footprint; this extension takes the roof over from the engine and
##  * fades it only when the player stands on a tile of the building itself (inside, in a door, on the porch, under the
##    canopy), not on the open ground inside the footprint;
##  * keeps walls, doors, furniture and people of the interior hidden while the shell is closed, because the picture
##    is rounder and often smaller than the wall tiles under it;
##  * sorts every 24 px strip of the picture by the lowest opaque pixel of that strip ("base" in data/buildings.json),
##    so that somebody in front of a wall that stands back from the footprint edge is drawn in front of it.
## Public: count() (shells on this map), is_open(zone_id) (true while that shell is faded), shell_at(tile) -> zone id or "",
## Buildings of the city kit (data/kit.json, tools/kit.py) work the same way; their walls are single props with "shell": <zone id>.
## info(zone_id) -> the shell's record (for the see-through rule in ext/ambient.gd).

const Buildings = preload("res://scripts/systems/buildings.gd")
const FADE := 0.3                  # seconds
const TICK := 0.15                 # how often people are checked

var map
var _sh: Array = []                # {id, zid, node, pos, tiles {Vector2i: letter}, walls [Sprite2D], pids [prop ids], open, a}
var _tile := {}                    # Vector2i -> index into _sh, for every footprint tile that is not open ground
var _hidden := {}                  # instance id -> actor this extension has hidden
var _t := 0.0

func attach(m) -> void:
	map = m
	var man: Dictionary = DB.manifests["roofs"]
	for z in m.zones:
		var zd: Dictionary = z["def"]
		var id := String(zd.get("roof", ""))
		var d: Dictionary = Buildings.shell(id)
		if z["roof"] == null or d.is_empty(): continue
		var s := {"id": id, "zid": String(zd.get("id", "")), "node": z["roof"], "pos": Vector2i(int(zd["x"]), int(zd["y"])), "tiles": {}, "walls": [], "pids": [], "open": false, "a": 1.0, "peek": zd.get("peek", [])}
		z["roof"] = null                                  # from here on the engine no longer fades it
		var plan: Array = d["plan"]
		for y in plan.size():
			var row := String(plan[y])
			for x in row.length():
				var t: Vector2i = s["pos"] + Vector2i(x, y)
				s["tiles"][t] = row[x]
				if row[x] == ".": continue
				_tile[t] = _sh.size()
				if m.walls.has(t): s["walls"].append(m.walls[t]["s"])
		_rekey(s["node"], d, man.get(String(d.get("roof", "")), {}))
		_sh.append(s)
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		var t := Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))
		if p["def"].has("shell"):                          # a wall, a pillar, a bed of the city kit: says itself which house it belongs to ("" = always seen)
			for s in _sh:
				if s["zid"] == String(p["def"]["shell"]): s["pids"].append(pid)
			continue
		if _tile.has(t) and String(_sh[_tile[t]]["tiles"][t]) != ":": _sh[_tile[t]]["pids"].append(pid)
	if _sh.is_empty():
		set_process(false)
		return
	for s in _sh:
		s["open"] = _wants_open(s)
		s["a"] = 0.0 if s["open"] else 1.0
		_show(s, s["open"])
		_alpha(s)
	_people()

func count() -> int:
	return _sh.size()

func is_open(zone_id: String) -> bool:
	for s in _sh:
		if s["zid"] == zone_id or s["zid"] == zone_id + "_shell": return float(s["a"]) < 0.5
	return false

func info(zone_id: String) -> Dictionary:
	## The shell of this zone ({node, open, a, ...}) or {}. The ambient extension asks: it makes a closed shell slightly
	## see-through while somebody stands behind the building (the strips carry that alpha, the node's own is ours).
	for s in _sh:
		if s["zid"] == zone_id: return s
	return {}

func shell_at(t: Vector2i) -> String:
	return String(_sh[_tile[t]]["zid"]) if _tile.has(t) else ""

func _rekey(node: CanvasItem, d: Dictionary, me: Dictionary) -> void:
	## Depth key of every strip = screen y of the lowest opaque pixel in its columns.
	var base: Array = d.get("base", [])
	var step := float(d.get("step", 12))
	if base.is_empty() or me.is_empty(): return
	for ch in node.get_children():
		if not (ch is Sprite2D) or not ch.region_enabled: continue
		var s: Sprite2D = ch
		var k := 1.0 / maxf(s.scale.x, 0.001)
		var px0 := s.region_rect.position.x / k
		var px1 := px0 + s.region_rect.size.x / k
		var top := s.position.y + s.offset.y / k        # world y of the picture's first row
		var low := -1.0
		for n in range(int(px0 / step), mini(base.size(), int(ceil(px1 / step)))):
			low = maxf(low, float(base[n]))
		if low < 0.0: continue
		var key := top + low
		s.offset.y = (top - key) * k
		s.position.y = key

func _wants_open(s: Dictionary) -> bool:
	if map.player == null: return false
	var c := String(s["tiles"].get(map.player.hex, "."))
	if c != ".": return true
	var k: Array = s["peek"]                          # "peek": [x, y, w, h] of the zone: the yard before a counter, from where one looks in
	return k.size() == 4 and Rect2i(int(k[0]), int(k[1]), int(k[2]), int(k[3])).has_point(map.player.hex)

func _show(s: Dictionary, on: bool) -> void:
	for w in s["walls"]:
		if is_instance_valid(w): w.visible = on
	for pid in s["pids"]:
		if not map.props.has(pid): continue
		var n = map.props[pid].get("node")
		if n != null and is_instance_valid(n): n.visible = on

func _alpha(s: Dictionary) -> void:
	var n: CanvasItem = s["node"]
	if not is_instance_valid(n): return
	n.modulate.a = float(s["a"])
	n.visible = float(s["a"]) > 0.01

func _people() -> void:
	for a in map.actors:
		if not is_instance_valid(a) or a == map.player: continue
		var hide := false
		if _tile.has(a.hex) and not a.c.get("companion", false) and String(a.c.get("team", "")) != "player":
			var s: Dictionary = _sh[_tile[a.hex]]
			hide = float(s["a"]) > 0.6 and not ":,".contains(String(s["tiles"][a.hex]))
		var iid: int = a.get_instance_id()
		if hide and a.visible:
			a.visible = false
			_hidden[iid] = a
		elif not hide and _hidden.has(iid):
			a.visible = true
			_hidden.erase(iid)

func _process(dt: float) -> void:
	if map == null: return
	for s in _sh:
		var want := _wants_open(s)
		if want != s["open"]:
			s["open"] = want
			if want: _show(s, true)                     # the interior is there before the shell is gone
		var target := 0.0 if want else 1.0
		var a := float(s["a"])
		if not is_equal_approx(a, target) or (is_instance_valid(s["node"]) and not is_equal_approx(s["node"].modulate.a, target)):
			a = move_toward(a, target, dt / FADE)
			s["a"] = a
			_alpha(s)
			if a >= 1.0: _show(s, false)                # closed again: the interior goes
	_t += dt
	if _t >= TICK:
		_t = 0.0
		_people()
