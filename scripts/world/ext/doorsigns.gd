extends Node
## Map extension "doorsigns": the number painted large on a bunker door (G.mapview.ext["doorsigns"]).
##
## A prop that carries "number" (1..99) and whose kind has a "sign" in data/props.json gets its digits painted on:
##   "sign": {"at": [x, y, z], "h": 1.5, "face": "x", "gap": 1.7, "color": "#d8d0b8"}
## at: the middle of the number in metres from the prop's tile (x, y on the ground, z up); h: height of a digit;
## face: which way the painted surface looks ("x" = towards +x, the lower right of the screen; "y" = towards +y, the
## lower left); gap: distance between the middles of two digits (default 0.62 h). The digits come from
## assets/decals/digits.png (tools/art_digits.py) and are sheared into the wall's plane. They are children of the
## prop's picture, each at the depth of the strip under it, so they fade and sort with the door.
## Public: count() (digits painted on this map), number_of(prop id) -> int (0 = none).

const CELL := Vector2(120, 160)

var map
var _n := 0
var _by_prop := {}

func attach(m) -> void:
	map = m
	var tex: Texture2D = DB.tex("decals/digits.png")
	if tex == null: return
	for pid in m.props:
		var p: Dictionary = m.props[pid]
		var pd: Dictionary = p["def"]
		var num := int(pd.get("number", 0))
		var spec = pd.get("sign", DB.props.get(String(pd.get("prop", "")), {}).get("sign"))
		if num <= 0 or not (spec is Dictionary) or p.get("node") == null: continue
		_paint(p, num, spec, tex)
		_by_prop[pid] = num

func count() -> int: return _n
func number_of(pid: String) -> int: return int(_by_prop.get(pid, 0))

func _paint(p: Dictionary, num: int, spec: Dictionary, tex: Texture2D) -> void:
	var pd: Dictionary = p["def"]
	var at: Array = spec.get("at", [0.5, 0.5, 1.5])
	var h := float(spec.get("h", 1.0))
	var face_x := String(spec.get("face", "x")) == "x"
	var gap := float(spec.get("gap", h * 0.62))
	var text := "%02d" % clampi(num, 1, 99)
	var k := h / CELL.y                                    # metres per texture pixel
	# a texture pixel to the right is k metres along the wall: towards -y on a wall that looks to +x, towards +x on one that looks to +y
	var ux := Vector2(48.0, -24.0) * k if face_x else Vector2(48.0, 24.0) * k
	var uy := Vector2(0.0, 58.8 * k)
	var node: Node = p["node"]
	for i in text.length():
		var u := (float(i) - float(text.length() - 1) * 0.5) * gap
		var gx := float(pd["x"]) + float(at[0]) + (0.0 if face_x else u)
		var gy := float(pd["y"]) + float(at[1]) - (u if face_x else 0.0)
		var mid: Vector2 = MapView.w2s(gx, gy) + Vector2(0, -float(at[2]) * 58.8)
		var s := Sprite2D.new()
		s.texture = tex
		s.region_enabled = true
		s.region_rect = Rect2(Vector2(CELL.x * float(int(text[i])), 0), CELL)
		s.centered = true
		s.modulate = Color(String(spec.get("color", "#d8d0b8")))
		s.modulate.a = float(spec.get("alpha", 0.92))
		var holder := Node2D.new()
		if node is Sprite2D:
			# a one-tile prop is a single sprite: paint as its child, in its own (scaled) space
			var sp := node as Sprite2D
			var inv := 1.0 / maxf(sp.scale.x, 0.0001)
			holder.transform = Transform2D(ux * inv, uy * inv, (mid - sp.position) * inv)
			holder.add_child(s)
			sp.add_child(holder)
		else:
			# a big prop is cut into strips with their own depth: the digit goes just in front of the strip under it
			var depth := -1e9
			for ch in node.get_children():
				if ch is Sprite2D and ch.region_enabled and ch.position.x <= mid.x + CELL.x * 0.5 * ux.x and ch.position.x + 24.0 >= mid.x - CELL.x * 0.5 * ux.x:
					depth = maxf(depth, ch.position.y)
			if depth < -1e8: depth = mid.y
			holder.position = Vector2(0, depth + 0.5)
			var inner := Node2D.new()
			inner.transform = Transform2D(ux, uy, mid - holder.position)
			inner.add_child(s)
			holder.add_child(inner)
			node.add_child(holder)
		_n += 1
