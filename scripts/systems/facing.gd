extends RefCounted
## Facing (A40): furniture with a front turns it to the room.
##   const Facing = preload("res://scripts/systems/facing.gd")
##   var picture := Facing.pick(prop_id, r, x, y, manifest, func(tx, ty): return is_wall(tx, ty))
## A map only says which piece stands where and whether it is turned a quarter (r). Which picture is drawn is decided
## here, when the map is built: the one whose back is to a wall and whose front looks into the room. So a cabinet at one
## of the two near walls, which are cut away, shows its back to the camera instead of its doors to the wall, and
## hand-made maps, generated places and old saves are all treated alike. The footprint never changes: only pictures of
## the same size are swapped, so nothing that was walkable gets blocked.
## data/facing.json lists what each picture shows: [<id>, <id>_r, <id>_back, <id>_r_back] with "+x" "+y" (front to the
## camera), "-x" "-y" (back to the camera), "x" "y" (open racks: the same from both sides), "cam" (one painted view,
## right at either far wall) or "" (no such picture). A map prop can say "face": "+x" to fix its direction, or
## "face": "keep" to be left as it was placed.
## Chairs ("_seats") do not care for walls first: they look at the table, desk, stove or bed they stand beside ("_tables"), and are pushed up to it.

const SUF := ["", "_r", "_back", "_r_back"]
static var _data := {}
static var _loaded := false

static func data() -> Dictionary:
	if not _loaded:
		_loaded = true
		var d = DB.read_json("res://data/facing.json", {})
		if d is Dictionary: _data = d
	return _data

static func has_front(prop: String) -> bool:
	return data().get(prop) is Array

static func base(prop: String) -> String:
	## The furniture id behind a map prop name: "stove" for "stove" and for "stove_r" (a map may name the turned picture
	## outright instead of saying r 1). "" when the piece has no front.
	if has_front(prop): return prop
	if prop.ends_with("_r") and has_front(prop.trim_suffix("_r")): return prop.trim_suffix("_r")
	return ""

static func _size(man: Dictionary, nm: String) -> Vector2i:
	var s = man.get(nm, {}).get("size", [1, 1])
	return Vector2i(int(s[0]), int(s[1]))

static func _side(x: int, y: int, sz: Vector2i, d: Vector2i, wall: Callable) -> int:
	## How much of the row of tiles next to the footprint on side d is wall: 0 none, 1 part, 2 all.
	var n := 0
	var tot := 0
	if d.x != 0:
		var tx := x + sz.x if d.x > 0 else x - 1
		for j in sz.y:
			tot += 1
			if wall.call(tx, y + j): n += 1
	else:
		var ty := y + sz.y if d.y > 0 else y - 1
		for i in sz.x:
			tot += 1
			if wall.call(x + i, ty): n += 1
	return 2 if n == tot else (1 if n > 0 else 0)

static func score(code: String, x: int, y: int, sz: Vector2i, wall: Callable) -> Array:
	## [score, back] for a picture that faces `code` on these tiles; back: 2 = its whole back is against a wall.
	var sc := 0.0
	var back := 0
	match code:
		"+x", "-x", "+y", "-y":
			var d := Vector2i(1 if code == "+x" else (-1 if code == "-x" else 0), 1 if code == "+y" else (-1 if code == "-y" else 0))
			back = _side(x, y, sz, -d, wall)
			var front := _side(x, y, sz, d, wall)
			sc = [0.0, 2.0, 4.0][back] - [0.0, 2.0, 4.0][front]
			if code.begins_with("+"): sc += 0.5                # all else equal, show the front to the camera
		"x", "y":
			var d2 := Vector2i(1, 0) if code == "x" else Vector2i(0, 1)
			var a := _side(x, y, sz, d2, wall)
			var b := _side(x, y, sz, -d2, wall)
			back = maxi(a, b)
			sc = [0.0, 2.0, 4.0][back] - (4.0 if a == 2 and b == 2 else 0.0) + 0.5
		"cam":
			back = maxi(_side(x, y, sz, Vector2i(-1, 0), wall), _side(x, y, sz, Vector2i(0, -1), wall))
			sc = [0.0, 2.0, 4.0][back] + 0.5
	return [sc, back]

static func pick(prop: String, r: int, x: int, y: int, man: Dictionary, wall: Callable, face := "") -> String:
	## The picture to draw for `prop` placed at (x, y) with quarter turn r.
	var cur := prop + "_r" if r == 1 and man.has(prop + "_r") else prop
	var f = data().get(prop)
	if not (f is Array) or face == "keep" or not man.has(cur): return cur
	var cs := _size(man, cur)
	var best := cur
	var bs := -99.0
	for i in mini(4, (f as Array).size()):
		var code := String(f[i])
		var nm: String = prop + SUF[i]
		if code == "" or not man.has(nm) or _size(man, nm) != cs: continue
		if face != "" and code == face: return nm
		var sc: float = score(code, x, y, cs, wall)[0]
		if nm == cur: sc += 0.25
		if sc > bs:
			bs = sc
			best = nm
	return best

static func is_seat(prop: String) -> bool: return (data().get("_seats", []) as Array).has(base(prop))
static func is_bench(prop: String) -> bool: return (data().get("_benches", []) as Array).has(prop.trim_suffix("_r"))
static func has_open_front(prop: String) -> bool: return (data().get("_fronts", []) as Array).has(base(prop))
static func needs_chair(prop: String) -> bool: return (data().get("_chairs_at", []) as Array).has(prop) or (data().get("_chairs_at", []) as Array).has(base(prop))
static func is_desk(prop: String) -> bool: return (data().get("_desks", []) as Array).has(base(prop))
static func kind(prop: String) -> int:
	## 2 = something one sits down at (a table, a desk), 1 = something one sits and looks at (a stove, a bed with somebody ill in it), 0 = neither.
	for w in ["_tables", "_focus"]:
		for n in [prop, prop.trim_suffix("_r"), prop.trim_suffix("_x"), prop.trim_suffix("_y")]:
			if (data().get(w, []) as Array).has(n): return 2 if w == "_tables" else 1
	return 0

const DIRS := {"+y": Vector2i(0, 1), "+x": Vector2i(1, 0), "-y": Vector2i(0, -1), "-x": Vector2i(-1, 0)}

static func seat(x: int, y: int, sort: Callable) -> Array:
	## [which way a chair on this tile looks, how far it is pushed that way], ["", 0.0] when there is nothing to sit at.
	## sort(tx, ty) = kind() of what stands there. Beside the middle of a table beats its corner; all else equal it shows its front.
	for q in [[2, 1, 0.16], [2, 2, 0.6], [1, 1, 0.0], [1, 2, 0.0]]:
		var best := ""
		var bs := 0.0
		for c in DIRS:
			var d: Vector2i = DIRS[c] * int(q[1])
			if sort.call(x + d.x, y + d.y) != q[0]: continue
			var o: Vector2i = Vector2i(DIRS[c].y, DIRS[c].x)
			var sc := 1.0 + (0.3 if sort.call(x + d.x + o.x, y + d.y + o.y) == q[0] else 0.0) + (0.3 if sort.call(x + d.x - o.x, y + d.y - o.y) == q[0] else 0.0)
			if String(c).begins_with("+"): sc += 0.05
			if sc > bs:
				bs = sc
				best = c
		if best != "": return [best, float(q[2])]
	return ["", 0.0]

static func bench(x: int, y: int, sz: Vector2i, sort: Callable) -> Array:
	## The same for a bench, which has no front: only its long sides count.
	for q in [[2, 1, 0.1], [2, 2, 0.6], [1, 1, 0.0], [1, 2, 0.0]]:
		for c in DIRS:
			var d: Vector2i = DIRS[c]
			if (sz.x > sz.y) != (d.y != 0): continue
			for k in maxi(sz.x, sz.y):
				var t := Vector2i(x, y) + (Vector2i(k, 0) if sz.x > sz.y else Vector2i(0, k)) + d * int(q[1])
				if sort.call(t.x, t.y) == q[0]: return [c, float(q[2])]
	return ["", 0.0]

static func desk(x: int, y: int, sz: Vector2i, chair: Callable) -> String:
	## On which side of a desk its chair stands, "" without one.
	for far in [1, 2]:
		for c in DIRS:
			var d: Vector2i = DIRS[c]
			for k in (sz.x if d.y != 0 else sz.y):
				var t := Vector2i(x, y) + (Vector2i(k, 0) if d.y != 0 else Vector2i(0, k))
				t += Vector2i(d.x * far if d.x < 0 else d.x * (sz.x - 1 + far), d.y * far if d.y < 0 else d.y * (sz.y - 1 + far))
				if chair.call(t.x, t.y): return c
	return ""

static func picture(prop: String, code: String, man: Dictionary) -> String:
	var f = data().get(base(prop))
	if f is Array:
		for i in mini(4, (f as Array).size()):
			if String(f[i]) == code and man.has(base(prop) + SUF[i]): return base(prop) + SUF[i]
	return prop

static func code_of(pic: String) -> String:
	## Which way a picture looks: "rg_chair_r_back" -> "-x". "" when it has no front.
	for i in [3, 2, 1, 0]:
		if pic.ends_with(SUF[i]) and has_front(pic.trim_suffix(SUF[i])): return String(data()[pic.trim_suffix(SUF[i])][i])
	return ""

static func back_of(prop: String, picture: String, x: int, y: int, man: Dictionary, wall: Callable) -> int:
	## 2 when the piece, drawn with `picture`, has its whole back against a wall (tests and tools).
	var f = data().get(prop)
	if not (f is Array): return 2
	var i := SUF.find(picture.substr(prop.length()))
	if i < 0 or i >= (f as Array).size(): return 0
	return int(score(String(f[i]), x, y, _size(man, picture), wall)[1])

static func push(prop: String, picture: String, x: int, y: int, man: Dictionary, wall: Callable) -> Vector2:
	## How far (in tiles) the picture is moved towards the wall behind the piece. Walls are drawn 0.3 of a tile thick in
	## the middle of their tile, and furniture in the middle of its own: a locker 0.45 m deep would stand 0.6 m clear of
	## the wall it is supposed to stand against. data/facing.json "_back" says how far each piece reaches behind the
	## middle of its tile (measured from the models), so each one ends a finger's width in front of the wall.
	var f = data().get(prop)
	if not (f is Array): return Vector2.ZERO
	var bk = data().get("_back", {})
	var D := clampf(0.83 - float(bk.get(prop, 0.5) if bk is Dictionary else 0.5), 0.0, 0.62)
	var i := SUF.find(picture.substr(prop.length()))
	if i < 0 or i >= (f as Array).size(): return Vector2.ZERO
	var sz := _size(man, picture)
	match String(f[i]):
		"+x":
			if _side(x, y, sz, Vector2i(-1, 0), wall) == 2: return Vector2(-D, 0)
		"-x":
			if _side(x, y, sz, Vector2i(1, 0), wall) == 2: return Vector2(D, 0)
		"+y":
			if _side(x, y, sz, Vector2i(0, -1), wall) == 2: return Vector2(0, -D)
		"-y":
			if _side(x, y, sz, Vector2i(0, 1), wall) == 2: return Vector2(0, D)
		"x":
			if _side(x, y, sz, Vector2i(-1, 0), wall) == 2: return Vector2(-D, 0)
			if _side(x, y, sz, Vector2i(1, 0), wall) == 2: return Vector2(D, 0)
		"y":
			if _side(x, y, sz, Vector2i(0, -1), wall) == 2: return Vector2(0, -D)
			if _side(x, y, sz, Vector2i(0, 1), wall) == 2: return Vector2(0, D)
		"cam":
			if _side(x, y, sz, Vector2i(0, -1), wall) == 2: return Vector2(0, -D)
			if _side(x, y, sz, Vector2i(-1, 0), wall) == 2: return Vector2(-D, 0)
	return Vector2.ZERO
