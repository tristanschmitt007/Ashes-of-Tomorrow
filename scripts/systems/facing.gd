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
