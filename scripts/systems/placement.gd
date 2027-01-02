extends RefCounted
## Placement (A40): the rules of tools/placement.py, applied to a generated place before anybody sees it.
##   const Placement = preload("res://scripts/systems/placement.gd")
##   Placement.tidy(def)                 # a place that was just built: offending wild plants are taken out of the list
##   Placement.tidy(def, true)           # a place stored in a save: they are marked "removed", so every other prop keeps
##                                       # its place in the list (props without an id are known to a save by that place)
##   Placement.tidy(def, false, false)   # plants only, nothing is moved (wilderness: reachability was already checked)
## What it does, in this order:
##   1. No tree or tall bush grows against the wall of a roofed house, right in front of one, on a laid floor or in the
##      middle of a narrow paved path. (Low weeds, grass and flowers may: that is what "overgrown" means.)
##   2. No tree or bush stands in front of a sign so that it cannot be read.
##   3. Lamps and signs do not stand shoulder to shoulder with a wreck or a container: they step aside.
##   4. A bench has its back to something (a wall, a fence, a tower) or stands at something (a fire, a well, a stall,
##      a big tree). One that has neither is carried to the nearest wall or fence.
##   5. Furniture that has only one painted side (jukebox, vending machine, the old fridge) stands at one of the two far
##      walls of its room, where that side faces the room. Everything else with a front is turned by Facing when drawn.
## Nothing here is random: the same place comes out the same way every time. Returns what it did, for tests and tools.

const Facing = preload("res://scripts/systems/facing.gd")
const ZP := 58.79
const PAVED := ["gravel", "cobble", "asphalt", "concrete", "concrete_cracked"]
const LAID := ["tiles_clinic", "tiles_dark", "carpet_red", "wood_planks", "metal_plate", "deck_steel", "metal_grate", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play"]
const TREES := ["tree_", "g_oak", "g_birch", "g_pine", "g_acacia", "g_joshua", "g_dead_", "g_sapling", "bush_desert_tree", "bush_hazel"]
const LAMPS := ["lamp_post", "w_streetlamp", "w_pole_lamp", "w_streetlamp_broken"]
const VEHICLES := ["t_car", "w_tow_truck", "w_camper_bus", "cargo_container"]
const FOCUS := ["campfire", "fire_barrel", "well", "w_well", "table", "table_round", "notice_board", "market_stall", "market_stall_b", "t_stall", "statue_broken",
	"w_barrel_stove", "cooking_pot", "f_table_round", "f_table_trestle", "f_table_drawer", "f_table_diner", "f_table_folding", "w_phonebooth", "w_vending",
	"g_vending", "t_carousel", "t_ferris", "grave_marker", "water_pump", "w_purifier", "sign_stop"]
const BACKS := ["sandbags", "barricade", "shack_wall_junk"]
const OWN := ["name", "desc", "text", "container", "use", "to", "dialogue", "if", "c", "items", "lint", "door"]      # a prop somebody placed on purpose

class Grid:
	var w := 0
	var h := 0
	var fl := PackedStringArray()
	var wl := PackedByteArray()
	var roofed: Array = []
	var shells: Array = []
	var rooms: Array = []
	var doors := {}
	var taken := {}        # tiles of people, spawns and ways out
	var occ := {}          # Vector2i -> Array of entries
	var es: Array = []
	var man: Dictionary = {}
	func floor_at(x: int, y: int) -> String:
		return fl[y * w + x] if x >= 0 and y >= 0 and x < w and y < h else ""
	func wall(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h and wl[y * w + x] != 0
	func zone(x: int, y: int, zs: Array, grow := 0):
		for z in zs:
			if x >= int(z["x"]) - grow and x < int(z["x"]) + int(z["w"]) + grow and y >= int(z["y"]) - grow and y < int(z["y"]) + int(z["h"]) + grow: return z
		return null
	func house_wall(x: int, y: int) -> bool:
		return wall(x, y) and zone(x, y, roofed) != null
	func road(x: int, y: int) -> bool:
		return PAVED.has(floor_at(x, y))
	func _run(x: int, y: int, dx: int, dy: int) -> int:
		var k := 1
		while k < 12 and road(x + dx * k, y + dy * k): k += 1
		var j := 1
		while j < 12 and road(x - dx * j, y - dy * j): j += 1
		return k + j - 1
	func is_path(x: int, y: int) -> bool:
		## A paved strip at most three tiles wide that runs on for a while: somebody walks here.
		if not road(x, y): return false
		var a := _run(x, y, 1, 0)
		var b := _run(x, y, 0, 1)
		if mini(a, b) > 3 or maxi(a, b) < 6: return false
		# narrow all along, not the one narrow spot where a stray patch of concrete touches a yard
		var dx := 1 if a >= b else 0
		var dy := 1 - dx
		var n := 1
		for sgn in [1, -1]:
			var k := 1
			while k < 8 and road(x + dx * k * sgn, y + dy * k * sgn) and _run(x + dx * k * sgn, y + dy * k * sgn, dy, dx) <= 3: k += 1
			n += k - 1
		return n >= 6
	func at(x: int, y: int) -> Array:
		return occ.get(Vector2i(x, y), [])
	func tiles(e: Dictionary) -> Array:
		var out: Array = []
		for j in int(e["h"]):
			for i in int(e["w"]): out.append(Vector2i(int(e["x"]) + i, int(e["y"]) + j))
		return out
	func put(e: Dictionary) -> void:
		for t in tiles(e):
			if not occ.has(t): occ[t] = []
			(occ[t] as Array).append(e)
	func take(e: Dictionary) -> void:
		for t in tiles(e):
			if occ.has(t): (occ[t] as Array).erase(e)
	func open_at(x: int, y: int, fw: int, fh: int, me: Dictionary) -> bool:
		## Nothing stands on the footprint, nobody is posted there and it is not a wall, a door or the rim of the map.
		for j in fh:
			for i in fw:
				var t := Vector2i(x + i, y + j)
				if t.x < 2 or t.y < 2 or t.x >= w - 2 or t.y >= h - 2: return false
				if wall(t.x, t.y) or doors.has(t) or taken.has(t) or floor_at(t.x, t.y) == "": return false
				for q in at(t.x, t.y):
					if q != me and not bool((q["pd"] as Dictionary).get("flat", false)): return false
		return true
	func near_door(x: int, y: int, fw: int, fh: int) -> bool:
		for j in range(-1, fh + 1):
			for i in range(-1, fw + 1):
				if doors.has(Vector2i(x + i, y + j)): return true
		return false

static func is_tree(n: String) -> bool:
	for p in TREES:
		if n.begins_with(p): return true
	return false

static func is_bush(n: String, hgt: float) -> bool:
	return (n.begins_with("bush_") or n.begins_with("g_bush_") or n == "reed_clump" or n == "g_reeds") and not is_tree(n) and hgt >= 1.1

static func is_sign(n: String) -> bool:
	return n.begins_with("sign_") or n == "notice_board" or n == "wall_clock_post"

static func is_vehicle(n: String) -> bool:
	return n.contains("wreck") or VEHICLES.has(n)

static func _own(pd: Dictionary) -> bool:
	for k in OWN:
		if pd.has(k): return true
	var id := String(pd.get("id", ""))
	if id == "": return false
	return not (((id.begins_with("p") or id.begins_with("g")) and id.substr(1).is_valid_int()) or (id.begins_with("ol") and id.substr(2).is_valid_int()))       # "ol12": what Outland scattered

static func _grid(def: Dictionary) -> Grid:
	var g := Grid.new()
	g.w = int(def.get("w", 0))
	g.h = int(def.get("h", 0))
	g.man = DB.manifests["props"]
	g.fl.resize(g.w * g.h)
	g.wl.resize(g.w * g.h)
	g.wl.fill(0)
	var fk: Dictionary = def.get("floor_key", {})
	var wk: Dictionary = def.get("wall_key", {})
	var rows: Array = def.get("floor", [])
	var wrows: Array = def.get("walls", [])
	for y in g.h:
		var row: String = rows[y] if y < rows.size() else ""
		var wrow: String = wrows[y] if y < wrows.size() else ""
		for x in g.w:
			g.fl[y * g.w + x] = String(fk.get(row[x], "")) if x < row.length() else ""
			if x < wrow.length() and String(wk.get(wrow[x], "")) != "": g.wl[y * g.w + x] = 1
	for z in def.get("zones", []):
		if not (z is Dictionary) or not (z.has("x") and z.has("y") and z.has("w") and z.has("h")): continue
		var roof := String(z.get("roof", ""))
		if roof != "" or bool(z.get("indoor", false)): g.roofed.append(z)
		if roof.begins_with("tb_"): g.shells.append(z)
		if (roof != "" and not String(z.get("id", "")).ends_with("_shell")) or bool(z.get("indoor", false)): g.rooms.append(z)
	for a in def.get("actors", []):
		if a is Dictionary and a.has("x"): g.taken[Vector2i(int(a["x"]), int(a["y"]))] = true
	var sp: Dictionary = def.get("spawns", {})
	for k in sp:
		if sp[k] is Array and (sp[k] as Array).size() >= 2: g.taken[Vector2i(int(sp[k][0]), int(sp[k][1]))] = true
	for pd in def.get("props", []):
		if not (pd is Dictionary) or bool(pd.get("removed", false)): continue
		if pd.has("door"): g.doors[Vector2i(int(pd["x"]), int(pd["y"]))] = true
		if not pd.has("prop"): continue
		var raw := String(pd["prop"])
		var pic := raw + "_r" if int(pd.get("r", 0)) == 1 and g.man.has(raw + "_r") else raw
		var n := raw.trim_suffix("_r") if raw.ends_with("_r") and g.man.has(raw.trim_suffix("_r")) else raw
		var me: Dictionary = g.man.get(pic, {})
		var s: Array = me.get("size", [1, 1])
		var an: Array = me.get("anchor", [0, 0])
		var e := {"pd": pd, "n": n, "pic": pic, "x": int(pd["x"]), "y": int(pd["y"]), "w": int(s[0]), "h": int(s[1]), "hgt": float(me.get("height", 1.0)), "ax": float(an[0]), "ay": float(an[1]),
			"solid": bool(pd.get("solid", DB.props.get(n, {}).get("solid", not bool(pd.get("flat", false))))), "dead": false}
		g.es.append(e)
		g.put(e)
	return g

static func _screen(e: Dictionary) -> Vector2:
	## Where the foot of a prop is drawn (logical pixels): the middle of its footprint.
	var cx := float(e["x"]) + float(e["w"]) * 0.5
	var cy := float(e["y"]) + float(e["h"]) * 0.5
	return Vector2((cx - cy) * 48.0, (cx + cy) * 24.0)

static func _hides(plant: Dictionary, sign_e: Dictionary) -> bool:
	## Does this plant cover the part of the sign that carries the writing? Boxes instead of pictures, taken from where
	## each picture has its foot (the manifest anchor: half its width, and its height): the upper half of the sign against
	## the plant from its top down to knee height. Generous on purpose: one tree too many goes rather than one too few.
	var s := _screen(sign_e)
	var p := _screen(plant)
	if p.y <= s.y: return false                                 # behind the sign
	var sh := float(sign_e["ay"]) if float(sign_e["ay"]) > 8.0 else float(sign_e["hgt"]) * ZP
	var s_hw := maxf(20.0, float(sign_e["ax"]) * 0.75)
	var face := Rect2(s.x - s_hw, s.y - sh, s_hw * 2.0, sh * 0.55)
	var tree := is_tree(String(plant["n"]))
	var ph := float(plant["ay"]) if float(plant["ay"]) > 8.0 else float(plant["hgt"]) * ZP
	var p_hw := maxf(30.0, float(plant["ax"]) * 0.8)
	var crown := Rect2(p.x - p_hw, p.y - ph, p_hw * 2.0, ph * (0.85 if tree else 1.0))
	var cut := face.intersection(crown)
	return cut.get_area() >= 0.3 * face.get_area()

static func _spiral(r: int) -> Array:
	## Offsets within r tiles, nearest first (ties: straight before diagonal, then by angle, so the order is fixed).
	var out: Array = []
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx != 0 or dy != 0: out.append(Vector2i(dx, dy))
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := a.x * a.x + a.y * a.y
		var db := b.x * b.x + b.y * b.y
		if da != db: return da < db
		if a.y != b.y: return a.y < b.y
		return a.x < b.x)
	return out

static func _move(g: Grid, e: Dictionary, x: int, y: int) -> void:
	g.take(e)
	e["x"] = x; e["y"] = y
	(e["pd"] as Dictionary)["x"] = x
	(e["pd"] as Dictionary)["y"] = y
	g.put(e)

static func _backing(g: Grid, x: int, y: int, me: Dictionary) -> bool:
	## Something a bench can stand against: a wall, a fence, sandbags, the foot of a tower or a container.
	if g.wall(x, y): return true
	for q in g.at(x, y):
		if q == me or bool(q["dead"]): continue
		var n := String(q["n"])
		if n.begins_with("fence") or BACKS.has(n): return true
		if int(q["w"]) * int(q["h"]) >= 4 and float(q["hgt"]) >= 2.0 and bool(q["solid"]) and not n.contains("wreck"): return true
	return false

static func _bench_ok(g: Grid, e: Dictionary) -> bool:
	for t in g.tiles(e):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if _backing(g, t.x + d.x, t.y + d.y, e): return true
	var t0 := Vector2i(int(e["x"]), int(e["y"]))
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			for q in g.at(t0.x + dx, t0.y + dy):
				if q == e or bool(q["dead"]): continue
				if FOCUS.has(String(q["n"])) or (is_tree(String(q["n"])) and float(q["hgt"]) >= 4.0): return true
	return false

static func tidy(def: Dictionary, stored := false, moves := true, still_ok := Callable()) -> Dictionary:
	## still_ok: called after every single move; when it returns false the move is undone and the next spot is tried
	## (Sites passes its reachability check, so a bench never ends up in the only way to a door).
	var did := {"plants": 0, "signs": 0, "lamps": 0, "benches": 0, "furniture": 0}
	if def.is_empty() or int(def.get("w", 0)) <= 0: return did
	var g := _grid(def)
	var gone := 0
	var ring3 := _spiral(3)
	var ring7 := _spiral(7)
	var ring9 := _spiral(9)
	var outdoor := bool(def.get("outdoor", true))
	var drop := func(e: Dictionary) -> void:
		e["dead"] = true
		g.take(e)
		(e["pd"] as Dictionary)["removed" if stored else "_dead"] = true
	# ---- 1. plants against houses, on laid floors, on paths
	if outdoor:
		for e in g.es:
			var n := String(e["n"])
			if bool(e["dead"]) or not (is_tree(n) or is_bush(n, float(e["hgt"]))) or _own(e["pd"]): continue
			var x := int(e["x"])
			var y := int(e["y"])
			var kill := false
			var room = g.zone(x, y, g.rooms)
			if room != null:
				kill = LAID.has(g.floor_at(x, y)) and not (String(room.get("roof", "")) + String(room.get("id", "")) + String(room.get("kind", ""))).contains("greenhouse")
			elif g.zone(x, y, g.shells) == null:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						if g.house_wall(x + dx, y + dy): kill = true
				if is_tree(n) and (g.house_wall(x - 2, y) or g.house_wall(x, y - 2)): kill = true
				if g.zone(x, y, g.shells, 1) != null: kill = true
			if room == null and LAID.has(g.floor_at(x, y)): kill = true
			elif bool(e["solid"]) and g.is_path(x, y): kill = true
			if kill:
				drop.call(e)
				did["plants"] += 1
		# ---- 2. plants in front of signs
		for s in g.es:
			if bool(s["dead"]) or not is_sign(String(s["n"])): continue
			for e in g.es:
				var n := String(e["n"])
				if bool(e["dead"]) or e == s or not (is_tree(n) or is_bush(n, float(e["hgt"]))) or _own(e["pd"]): continue
				if _hides(e, s):
					drop.call(e)
					did["signs"] += 1
	if moves and outdoor:
		# ---- 3. lamps and signs beside wrecks
		for e in g.es:
			var n := String(e["n"])
			if bool(e["dead"]) or not (LAMPS.has(n) or is_sign(n)): continue
			var crowd := func(x: int, y: int) -> bool:
				for j in range(-1, int(e["h"]) + 1):
					for i in range(-1, int(e["w"]) + 1):
						for q in g.at(x + i, y + j):
							if q != e and not bool(q["dead"]) and is_vehicle(String(q["n"])): return true
				return false
			if not crowd.call(int(e["x"]), int(e["y"])): continue
			var here := g.floor_at(int(e["x"]), int(e["y"]))
			var best := Vector2i(-1, -1)
			for pass_n in 2:                       # first a tile of the same ground, then any
				for o in ring3:
					var t := Vector2i(int(e["x"]) + o.x, int(e["y"]) + o.y)
					if pass_n == 0 and g.floor_at(t.x, t.y) != here: continue
					if not g.open_at(t.x, t.y, int(e["w"]), int(e["h"]), e) or g.near_door(t.x, t.y, int(e["w"]), int(e["h"])): continue
					if g.zone(t.x, t.y, g.rooms) != null or crowd.call(t.x, t.y): continue
					if g.is_path(t.x, t.y) and not g.is_path(int(e["x"]), int(e["y"])): continue
					best = t
					break
				if best.x >= 0: break
			if best.x >= 0:
				var was := Vector2i(int(e["x"]), int(e["y"]))
				_move(g, e, best.x, best.y)
				if still_ok.is_valid() and not bool(still_ok.call()): _move(g, e, was.x, was.y)
				else: did["lamps"] += 1
		# ---- 4. benches with nothing behind them and nothing to sit at
		for e in g.es:
			if bool(e["dead"]) or String(e["n"]) != "bench" or g.zone(int(e["x"]), int(e["y"]), g.rooms) != null or _own(e["pd"]): continue
			if _bench_ok(g, e): continue
			var found := false
			var tries := 0
			for o in ring7:
				var t := Vector2i(int(e["x"]) + o.x, int(e["y"]) + o.y)
				for turn in 2:
					var r := (int((e["pd"] as Dictionary).get("r", 0)) + turn) % 2
					var pic := "bench_r" if r == 1 else "bench"
					if not g.man.has(pic): continue
					var s: Array = g.man[pic].get("size", [1, 1])
					var fw := int(s[0])
					var fh := int(s[1])
					if not g.open_at(t.x, t.y, fw, fh, e) or g.near_door(t.x, t.y, fw, fh) or g.zone(t.x, t.y, g.rooms) != null: continue
					var ok := true
					for j in fh:
						for i in fw:
							# the back is on the far side (up the screen), so the bench stands in front of its wall and is seen
							var bx := t.x + i - (1 if fh > fw else 0)
							var by := t.y + j - (1 if fw >= fh else 0)
							if not _backing(g, bx, by, e) or LAID.has(g.floor_at(t.x + i, t.y + j)) or g.is_path(t.x + i, t.y + j): ok = false
					if not ok: continue
					var was := [int(e["x"]), int(e["y"]), int(e["w"]), int(e["h"]), String(e["pic"]), int((e["pd"] as Dictionary).get("r", 0))]
					g.take(e)
					e["w"] = fw; e["h"] = fh; e["pic"] = pic
					if r == 1: (e["pd"] as Dictionary)["r"] = 1
					else: (e["pd"] as Dictionary).erase("r")
					_move(g, e, t.x, t.y)
					if still_ok.is_valid() and not bool(still_ok.call()):
						g.take(e)
						e["w"] = was[2]; e["h"] = was[3]; e["pic"] = was[4]
						if int(was[5]) == 1: (e["pd"] as Dictionary)["r"] = 1
						else: (e["pd"] as Dictionary).erase("r")
						_move(g, e, int(was[0]), int(was[1]))
						tries += 1
						continue
					found = true
					break
				if found or tries >= 6: break
			if found: did["benches"] += 1
	if moves:
		# ---- 5. one-sided furniture goes to a far wall
		for e in g.es:
			if bool(e["dead"]): continue
			var f = Facing.data().get(String(e["n"]))
			if not (f is Array) or String(f[0]) != "cam": continue
			var room = g.zone(int(e["x"]), int(e["y"]), g.rooms)
			if room == null: continue
			var far := func(x: int, y: int) -> bool:
				var a := true
				var b := true
				for i in int(e["w"]):
					if not g.wall(x + i, y - 1): a = false
				for j in int(e["h"]):
					if not g.wall(x - 1, y + j): b = false
				return a or b
			var near := false
			for i in int(e["w"]):
				if g.wall(int(e["x"]) + i, int(e["y"]) + int(e["h"])): near = true
			for j in int(e["h"]):
				if g.wall(int(e["x"]) + int(e["w"]), int(e["y"]) + j): near = true
			if far.call(int(e["x"]), int(e["y"])) or not near: continue
			var placed := false
			var tries := 0
			for o in ring9:
				var t := Vector2i(int(e["x"]) + o.x, int(e["y"]) + o.y)
				if g.zone(t.x, t.y, [room]) == null or g.zone(t.x + int(e["w"]) - 1, t.y + int(e["h"]) - 1, [room]) == null: continue
				if not g.open_at(t.x, t.y, int(e["w"]), int(e["h"]), e) or g.near_door(t.x, t.y, int(e["w"]), int(e["h"])) or not far.call(t.x, t.y): continue
				var was := Vector2i(int(e["x"]), int(e["y"]))
				_move(g, e, t.x, t.y)
				if still_ok.is_valid() and not bool(still_ok.call()):
					_move(g, e, was.x, was.y)
					tries += 1
					if tries >= 8: break
					continue
				placed = true
				break
			if placed: did["furniture"] += 1
			elif not _own(e["pd"]) and not DB.props.get(String(e["n"]), {}).has("container"):
				# no far wall has room for it: better no jukebox than one that plays to the wall
				drop.call(e)
				did["furniture"] += 1
				gone += 1
	if not stored and did["plants"] + did["signs"] + gone > 0:
		var keep: Array = []
		for pd in def.get("props", []):
			if not (pd is Dictionary and pd.has("_dead")): keep.append(pd)
		def["props"] = keep
	return did
