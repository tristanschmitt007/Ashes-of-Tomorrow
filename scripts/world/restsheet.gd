extends RefCounted
## The pictures of people who sit, lie and sleep: one atlas assets/fx/rest_<figure>.webp each, and where everything is on it in
## assets/fx/rest.json (tools/art_sleep.py writes both). A pose has several pictures to move between; the rows are the ways it
## can face: eight, four (0, 2, 4, 6) or two (0, 6: in a bed). Used by actor.gd (settle) and ext/sleep.gd (the player's night).

static var _man: Dictionary = {}

static func man() -> Dictionary:
	if _man.is_empty():
		var d = DB.read_json("res://assets/fx/rest.json", {})
		_man = d if d is Dictionary else {}
	return _man

static func has(sheet: String, pose := "") -> bool:
	return man().has(sheet) and (pose == "" or (man()[sheet]["poses"] as Dictionary).has(pose))

static func count(sheet: String, pose: String) -> int:
	## How many pictures that pose moves between; 0 = there is none.
	return int(man()[sheet]["poses"][pose][1]) if has(sheet, pose) else 0

static func cell(sheet: String, pose: String, face: int, k: int) -> Array:
	## [x, y, width, height, left, top] in points of the file; left and top from the ground point of the figure. [] = none.
	if not has(sheet, pose): return []
	var e: Array = man()[sheet]["poses"][pose]
	var n := int(e[1])
	var row := posmod(face, 8)
	if int(e[2]) == 4: row = row / 2
	elif int(e[2]) == 2: row = 0 if row < 3 else 1
	return man()[sheet]["cells"][int(e[0]) + row * n + clampi(k, 0, n - 1)]

static func make(sheet: String) -> Sprite2D:
	## A sprite for the pictures of that sheet, or null.
	if not man().has(sheet): return null
	var t := DB.tex("fx/%s.png" % sheet)
	if t == null: return null
	var s := Sprite2D.new()
	s.texture = t
	s.centered = false
	s.region_enabled = true
	s.scale = Vector2.ONE / float(man()[sheet].get("s", 1))
	s.set_meta("sheet", sheet)
	return s

static func show(s: Sprite2D, pose: String, face: int, k: int) -> bool:
	var c := cell(String(s.get_meta("sheet", "")), pose, face, k)
	if c.is_empty(): return false
	s.region_rect = Rect2(c[0], c[1], c[2], c[3])
	s.offset = Vector2(c[4], c[5])
	return true
