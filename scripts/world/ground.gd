extends RefCounted
## The meshes of the ground (MapView._build_floor): where one ground meets another they run into each other in a wide,
## rounded band whose edge the floor shader then breaks up, instead of following the tile grid.
##
## How: every ground that blends has a priority (its place in MapView.FLOOR_ORDER, later lies over earlier). For every
## priority present on the map there is a field over the tiles, "this ground or one above it lies here" (1 or 0),
## smoothed with a kernel of five tiles. A tile takes the lowest ground found within three tiles as its base and gets
## one patch for every higher ground found there, each with nine vertices whose alpha is the smoothed field. The shader
## (shaders/floor.gdshader) puts the edge where alpha crosses one half, pushed about by noise.
##   * Fields are cumulative so that no third ground shows in the seam between two; a patch is only drawn where its own
##     ground really lies nearby, so nothing appears as a fringe around another ground either.
##   * Built ground outdoors (FIRM) weighs a little more in the smoothing, so what grows beside a road stays off it,
##     and a strip one tile wide (a track, a path, a bed in a garden) much more, so that it keeps its place.
##   * Laid floors (MapView.HARD) stay whole tiles with a clean edge; under a wall the ground from outside runs up to
##     the wall and the ground under the wall itself never spreads.
##   * Water (WET) lies over everything else in a mesh of its own (shaders/water.gdshader): the ground nearest to it runs
##     on under it, a smoothed field puts the shore between the last dry and the first wet tile, a wider one is the depth.
##     The middle of a tile of water is always wet and the middle of a dry tile always dry, whatever the noise does.
## build() returns {"base": {floor: [vertices, uvs, colours]}, "over": {...}, "water": {...}, "area": {floor: tiles}}; base
## first, then over, each in FLOOR_ORDER, then water. tones() says how the grounds of a map are tinted towards each other.

const FIRM := ["concrete", "concrete_cracked", "asphalt", "asphalt_overgrown", "cobble"]
const WET := ["water", "toxic", "toxic_deep"]
const SOFT := ["mud", "dirt", "sand", "rock", "gravel", "rubble", "ash", "grass_dry"]      # what still makes a shore in a channel of masonry
const M := 3                                   # tiles around the area that are read
const TW := 48.0
const TH := 24.0
const TONE_K := 0.3                            # how far a ground is drawn towards the map's mean colour (in the logarithm)
const TONE_MIN := 0.86
const TONE_MAX := 1.16

static func build(x0: int, y0: int, x1: int, y1: int, order: Array, hard: Array, type_at: Callable, wall_at: Callable, walled := false, rim := M) -> Dictionary:
	var base := {}
	var over := {}
	var area := {}
	var prio := {}
	for q in order.size(): prio[order[q]] = q
	var gx := x0 - rim                         # rim: tiles read around the area; more than M when the area is one square of a larger map
	var gy := y0 - rim
	var gw := x1 - x0 + 2 * rim
	var gh := y1 - y0 + 2 * rim
	var n := gw * gh
	var types := PackedStringArray()
	types.resize(n)
	var kind := PackedByteArray()              # 0 nothing, 1 blends, 2 laid floor, 3 under a wall, 4 water
	kind.resize(n)
	var lv := PackedInt32Array()               # level of the blending ground of a tile (index into `levels`), -1 = none
	lv.resize(n)
	var cls := {}                              # floor -> priority if it blends, else -1
	var prs := {}
	for j in gh:
		for i in gw:
			var k := j * gw + i
			var ft := String(type_at.call(gx + i, gy + j))
			types[k] = ft
			lv[k] = -1
			if ft == "": continue
			if not cls.has(ft): cls[ft] = int(prio[ft]) if (prio.has(ft) and not hard.has(ft) and not WET.has(ft)) else -1
			if bool(wall_at.call(gx + i, gy + j)):
				kind[k] = 3
			elif int(cls[ft]) >= 0:
				kind[k] = 1
				lv[k] = int(cls[ft])
				prs[lv[k]] = ft
			else:
				kind[k] = 4 if WET.has(ft) else 2
	var under := _under(types, kind, lv, gw, gh) if kind.has(4) else {}
	var levels: Array = prs.keys()
	levels.sort()
	var nl := levels.size()
	var names: Array = []
	var firm: Array = []
	var lvi := {}
	for q in nl:
		lvi[levels[q]] = q
		names.append(String(prs[levels[q]]))
		firm.append(FIRM.has(String(prs[levels[q]])))
	var wt := PackedFloat32Array()
	wt.resize(n)
	var bits := PackedInt32Array()
	bits.resize(n)
	for k in n:
		if lv[k] >= 0:
			lv[k] = int(lvi[lv[k]])
			bits[k] = 1 << lv[k]
	# --- which grounds lie within three tiles of each tile
	var tmp := PackedInt32Array()
	tmp.resize(n)
	for j in gh:
		var r := j * gw
		for i in gw:
			var v := 0
			for d in range(maxi(0, i - M), mini(gw, i + M + 1)): v |= bits[r + d]
			tmp[r + i] = v
	var near := PackedInt32Array()
	near.resize(n)
	var mixed := false
	for j in gh:
		for i in gw:
			var v := 0
			for d in range(maxi(0, j - M), mini(gh, j + M + 1)): v |= tmp[d * gw + i]
			near[j * gw + i] = v
			if v & (v - 1) != 0: mixed = true
	# --- the smoothed fields (only when two grounds meet anywhere)
	var G: Array = []
	G.resize(nl)
	if mixed:
		for j in gh:
			for i in gw:
				var k := j * gw + i
				var L := lv[k]
				if L < 0: continue
				# Weights in the smoothing. Equal weights put the edge where the tiles meet. Built ground weighs a little
				# more, so that what grows beside a road stays off it; a strip one tile wide (a track, a path, a bed in a
				# garden) weighs much more, or the ground on both sides would close over it.
				var f := 1.6 if firm[L] else 1.0
				var a := i >= 1 and lv[k - 1] != L and lv[k - 1] >= 0
				var b := i < gw - 1 and lv[k + 1] != L and lv[k + 1] >= 0
				if a and b:
					f = 2.5
				else:
					a = j >= 1 and lv[k - gw] != L and lv[k - gw] >= 0
					b = j < gh - 1 and lv[k + gw] != L and lv[k + gw] >= 0
					if a and b: f = 2.5
				wt[k] = f
		var den := _blur(wt, gw, gh)
		var src := PackedFloat32Array()
		src.resize(n)
		for L in range(1, nl):
			for k in n: src[k] = wt[k] if lv[k] >= L else 0.0
			var num := _blur(src, gw, gh)
			for k in n: num[k] = num[k] / den[k] if den[k] > 0.0001 else -1.0
			G[L] = num
	# --- the quads
	var cdx := [0, 1, 1, 0]
	var cdy := [0, 0, 1, 1]
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := x - gx
			var j := y - gy
			var k := j * gw + i
			var kd := kind[k]
			if kd == 0: continue
			var ft := types[k]
			var m := near[k]
			if kd == 1: area[ft] = int(area.get(ft, 0)) + 1
			if kd == 4 and lv[k] < 0:
				_plain(base, String(under.get(k, ft)), x, y)      # water in a laid floor, or nothing but water
			elif kd == 1 or kd == 4:
				var lo := 0
				while (m >> lo) & 1 == 0: lo += 1
				_plain(base, names[lo], x, y)
				if m != (1 << lo):
					for q in range(lo + 1, nl):
						if (m >> q) & 1 == 1: _patch(over, names[q], x, y, G[q], gw, gh, i, j)
			else:
				_plain(base, ft, x, y)
				if kd == 3 and m != 0:
					# under a wall: the ground beside the wall runs up to it from its own side, one tile wide
					var p0 := int(prio.get(ft, -1))
					var around := 0
					for dy in [-1, 0, 1]:
						for dx in [-1, 0, 1]:
							var ak: int = (j + dy) * gw + i + dx
							if kind[ak] == 1: around |= 1 << lv[ak]
					for q in nl:
						if (around >> q) & 1 == 0 or int(levels[q]) <= p0: continue
						var aw := [0.0, 0.0, 0.0, 0.0]
						for c in 4:
							var wi: int = i + cdx[c]
							var wj: int = j + cdy[c]
							for o in [[-1, -1], [0, -1], [-1, 0], [0, 0]]:
								var wk: int = (wj + o[1]) * gw + wi + o[0]
								if kind[wk] == 1 and lv[wk] >= q: aw[c] = 1.0
						_quad(over, names[q], x, y, aw)
	_feet(base, types, kind, under, gx, gy, gw, x0, y0, x1, y1, wall_at, walled)
	return {"base": base, "over": over, "water": _water(types, kind, gx, gy, gw, gh, x0, y0, x1, y1, walled) if kind.has(4) else {}, "area": area}

static func _feet(base: Dictionary, types: PackedStringArray, kind: PackedByteArray, under: Dictionary, gx: int, gy: int, gw: int, x0: int, y0: int, x1: int, y1: int, wall_at: Callable, walled := false) -> void:
	## A wall stands in the middle of its tile. Where that tile has no ground of its own (dungeons: nothing lies outside), the
	## floor of the room is drawn on to the foot of the wall, a quarter of the tile for each corner that touches the room.
	for y in range(y0, y1):
		for x in range(x0, x1):
			var k := (y - gy) * gw + x - gx
			if kind[k] != 0 or not bool(wall_at.call(x, y)): continue
			for qy in 2:
				for qx in 2:
					var sx := qx * 2 - 1
					var sy := qy * 2 - 1
					for o: int in [sy * gw, sx, sy * gw + sx]:
						var kn := kind[k + o]
						if kn == 0 or kn == 3: continue
						var ft := String(under.get(k + o, "")) if kn == 4 else types[k + o]
						if ft == "" and walled: ft = "concrete"           # the ledge between a channel and the wall behind it
						if ft != "": _piece(base, ft, x + qx * 0.5, y + qy * 0.5, 0.5)
						break

static func _piece(store: Dictionary, ft: String, fx: float, fy: float, size: float) -> void:
	var arr := _store(store, ft)
	var vs: PackedVector2Array = arr[0]
	var us: PackedVector2Array = arr[1]
	var cs: PackedColorArray = arr[2]
	for c in [0, 1, 2, 0, 2, 3]:
		var px: float = fx + float([0, 1, 1, 0][c]) * size
		var py: float = fy + float([0, 0, 1, 1][c]) * size
		vs.append(Vector2((px - py) * TW, (px + py) * TH))
		us.append(Vector2(px, py) / 8.0)
		cs.append(Color(1, 1, 1, 1))

static func _under(types: PackedStringArray, kind: PackedByteArray, lv: PackedInt32Array, gw: int, gh: int) -> Dictionary:
	## What lies under the water: every tile of water takes the ground of the nearest dry tile. A ground that blends goes
	## into `lv` (it then takes part in everything the ground does), a laid floor is returned: tile -> floor.
	var out := {}
	var todo: Array = []
	for k in kind.size():
		if kind[k] == 1 or kind[k] == 2: todo.append(k)
	var done := {}
	while not todo.is_empty():
		var next: Array = []
		for k in todo:
			for o in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
				var i: int = k % gw + o[0]
				var j: int = k / gw + o[1]
				if i < 0 or j < 0 or i >= gw or j >= gh: continue
				var q := j * gw + i
				if kind[q] != 4 or done.has(q): continue
				done[q] = true
				lv[q] = lv[k]
				if lv[k] < 0: out[q] = out.get(k, types[k])
				next.append(q)
		todo = next
	return out

static func _water(types: PackedStringArray, kind: PackedByteArray, gx: int, gy: int, gw: int, gh: int, x0: int, y0: int, x1: int, y1: int, walled := false) -> Dictionary:
	## The meshes of the water: nine vertices a tile, alpha = the field of the shore, red = the depth. `walled`: a channel
	## of masonry (sewers): it is deep up to its sides and ends at them in a straight line; only MUD_BANK still has a shore.
	var out := {}
	var n := gw * gh
	var kinds := {}
	for k in n:
		if kind[k] == 4: kinds[types[k]] = true
	for ft in kinds:
		var wt := PackedFloat32Array()
		wt.resize(n)
		var src := PackedFloat32Array()
		src.resize(n)
		for k in n:
			wt[k] = 0.0 if kind[k] == 0 or kind[k] == 3 or (walled and kind[k] != 4 and not SOFT.has(types[k])) else 1.0      # walls and the void do not count: water runs up to them
			src[k] = 1.0 if kind[k] == 4 and types[k] == ft else 0.0
		var den := _blur(wt, gw, gh)
		var num := _blur(src, gw, gh)
		var f := PackedFloat32Array()
		f.resize(n)
		var wide := src.duplicate()
		var wd := wt.duplicate()
		for r in 3:
			wide = _blur(wide, gw, gh)
			wd = _blur(wd, gw, gh)
			for k in n:
				wide[k] /= 256.0
				wd[k] /= 256.0
		for k in n:
			f[k] = num[k] / den[k] if den[k] > 0.0001 and wt[k] > 0.0 else -1.0
			if src[k] > 0.0: f[k] = maxf(f[k], 0.70)
			elif f[k] >= 0.0: f[k] = minf(f[k], 0.30)
			wide[k] = wide[k] / wd[k] if wd[k] > 0.0001 else 0.0
		for y in range(y0, y1):
			for x in range(x0, x1):
				var i := x - gx
				var j := y - gy
				var k := j * gw + i
				if wt[k] <= 0.0 or (src[k] <= 0.0 and num[k] <= 0.0): continue
				_patch(out, ft, x, y, f, gw, gh, i, j, wide)
	return out

static func tones(area: Dictionary, hard: Array, rgb: Dictionary) -> Dictionary:
	## floor -> Vector3 the ground's colour is multiplied by, so that the grounds of one map lie closer together: every
	## ground is drawn towards the mean colour of the map's grown ground (weighted by area, `rgb` = average colour of each
	## texture) by TONE_K of the way, never by more than about a sixth. Only grown ground takes part: laid floors, roads
	## and yards and water keep their colour and do not count, so a road never greys the grass beside it. A map with a
	## single ground keeps it as it is.
	var sum := Vector3.ZERO
	var total := 0.0
	var logs := {}
	for ft in area:
		if hard.has(ft) or WET.has(ft) or FIRM.has(ft) or not rgb.has(ft): continue
		var c: Array = rgb[ft]
		var l := Vector3(log(maxf(float(c[0]), 0.02)), log(maxf(float(c[1]), 0.02)), log(maxf(float(c[2]), 0.02)))
		logs[ft] = l
		sum += l * float(area[ft])
		total += float(area[ft])
	var out := {}
	if total <= 0.0 or logs.size() < 2: return out
	var mean := sum / total
	for ft in logs:
		var d: Vector3 = (mean - logs[ft]) * TONE_K
		out[ft] = Vector3(clampf(exp(d.x), TONE_MIN, TONE_MAX), clampf(exp(d.y), TONE_MIN, TONE_MAX), clampf(exp(d.z), TONE_MIN, TONE_MAX))
	return out

static func _blur(a: PackedFloat32Array, gw: int, gh: int) -> PackedFloat32Array:
	## 1 4 6 4 1 along both axes; nothing beyond the edge.
	var t := PackedFloat32Array()
	t.resize(a.size())
	var o := PackedFloat32Array()
	o.resize(a.size())
	for j in gh:
		var r := j * gw
		for i in gw:
			var v := 6.0 * a[r + i]
			if i >= 1: v += 4.0 * a[r + i - 1]
			if i >= 2: v += a[r + i - 2]
			if i < gw - 1: v += 4.0 * a[r + i + 1]
			if i < gw - 2: v += a[r + i + 2]
			t[r + i] = v
	for j in gh:
		for i in gw:
			var k := j * gw + i
			var v := 6.0 * t[k]
			if j >= 1: v += 4.0 * t[k - gw]
			if j >= 2: v += t[k - 2 * gw]
			if j < gh - 1: v += 4.0 * t[k + gw]
			if j < gh - 2: v += t[k + 2 * gw]
			o[k] = v
	return o

static func _store(store: Dictionary, ft: String) -> Array:
	if not store.has(ft): store[ft] = [PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
	return store[ft]

static func _plain(store: Dictionary, ft: String, x: int, y: int) -> void:
	_quad(store, ft, x, y, [1.0, 1.0, 1.0, 1.0])

static func _quad(store: Dictionary, ft: String, x: int, y: int, a: Array) -> void:
	var arr := _store(store, ft)
	var vs: PackedVector2Array = arr[0]
	var us: PackedVector2Array = arr[1]
	var cs: PackedColorArray = arr[2]
	for c in [0, 1, 2, 0, 2, 3]:
		var px := float(x + [0, 1, 1, 0][c])
		var py := float(y + [0, 0, 1, 1][c])
		vs.append(Vector2((px - py) * TW, (px + py) * TH))
		us.append(Vector2(px, py) / 8.0)
		cs.append(Color(1, 1, 1, a[c]))

static func _patch(store: Dictionary, ft: String, x: int, y: int, g: PackedFloat32Array, gw: int, gh: int, i: int, j: int, wide := PackedFloat32Array()) -> void:
	## One tile of a ground that lies over another: nine vertices, the smoothed field as alpha. `wide`: a second field
	## that goes into red (the depth of water).
	var v := PackedFloat32Array()
	v.resize(9)
	var r := PackedFloat32Array()
	r.resize(9)
	r.fill(1.0)
	var mn := 1.0
	var mx := 0.0
	for b in 3:
		var j0 := j - 1 if b == 0 else j
		var j1 := j + 1 if b == 2 else j
		for a in 3:
			var i0 := i - 1 if a == 0 else i
			var i1 := i + 1 if a == 2 else i
			var s := 0.0
			var c := 0
			var z := 0.0
			for jj in range(j0, j1 + 1):
				for ii in range(i0, i1 + 1):
					var f := g[jj * gw + ii]
					if f >= 0.0:
						s += f
						if not wide.is_empty(): z += wide[jj * gw + ii]
						c += 1
			if not wide.is_empty(): r[b * 3 + a] = z / c if c > 0 else 0.0
			var val := s / c if c > 0 else 0.0
			v[b * 3 + a] = val
			mn = minf(mn, val)
			mx = maxf(mx, val)
	if mx < 0.012: return
	if mn > 0.995 and wide.is_empty():
		_plain(store, ft, x, y)
		return
	var arr := _store(store, ft)
	var vs: PackedVector2Array = arr[0]
	var us: PackedVector2Array = arr[1]
	var cs: PackedColorArray = arr[2]
	for b in 2:
		for a in 2:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var ua: int = a + c[0]
				var ub: int = b + c[1]
				var px := x + ua * 0.5
				var py := y + ub * 0.5
				vs.append(Vector2((px - py) * TW, (px + py) * TH))
				us.append(Vector2(px, py) / 8.0)
				cs.append(Color(r[ub * 3 + ua], 1, 1, v[ub * 3 + ua]))
