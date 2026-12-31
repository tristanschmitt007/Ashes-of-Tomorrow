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
##     the wall and the ground under the wall itself never spreads. Water keeps a shore one tile wide.
## build() returns {"base": {floor: [vertices, uvs, colours]}, "over": {...}, "area": {floor: tiles}}; base first, then
## over, each in FLOOR_ORDER. tones() says how the grounds of a map are tinted towards each other.

const FIRM := ["concrete", "concrete_cracked", "asphalt", "asphalt_overgrown", "cobble"]
const WET := ["water", "toxic", "toxic_deep"]
const M := 3                                   # tiles around the area that are read
const TW := 48.0
const TH := 24.0
const TONE_K := 0.3                            # how far a ground is drawn towards the map's mean colour (in the logarithm)
const TONE_MIN := 0.86
const TONE_MAX := 1.16

static func build(x0: int, y0: int, x1: int, y1: int, order: Array, hard: Array, type_at: Callable, wall_at: Callable) -> Dictionary:
	var base := {}
	var over := {}
	var area := {}
	var prio := {}
	for q in order.size(): prio[order[q]] = q
	var gx := x0 - M
	var gy := y0 - M
	var gw := x1 - x0 + 2 * M
	var gh := y1 - y0 + 2 * M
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
			if kd == 1:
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
			if kd == 2: continue
			# water lies over its shore one tile wide, as it always did
			var seen := {}
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if dx == 0 and dy == 0: continue
					var nk: int = (j + dy) * gw + i + dx
					if kind[nk] != 4: continue
					var nt := types[nk]
					if nt == ft or seen.has(nt) or int(prio.get(nt, 0)) <= int(prio.get(ft, 0)): continue
					seen[nt] = true
					var al := [0.0, 0.0, 0.0, 0.0]
					for c in 4:
						var ci: int = i + cdx[c]
						var cj: int = j + cdy[c]
						for o in [[-1, -1], [0, -1], [-1, 0], [0, 0]]:
							var tk: int = (cj + o[1]) * gw + ci + o[0]
							if kind[tk] == 4 and types[tk] == nt: al[c] = 1.0
					_quad(over, nt, x, y, al)
	return {"base": base, "over": over, "area": area}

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

static func _patch(store: Dictionary, ft: String, x: int, y: int, g: PackedFloat32Array, gw: int, gh: int, i: int, j: int) -> void:
	## One tile of a ground that lies over another: nine vertices, the smoothed field as alpha.
	var v := PackedFloat32Array()
	v.resize(9)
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
			for jj in range(j0, j1 + 1):
				for ii in range(i0, i1 + 1):
					var f := g[jj * gw + ii]
					if f >= 0.0:
						s += f
						c += 1
			var val := s / c if c > 0 else 0.0
			v[b * 3 + a] = val
			mn = minf(mn, val)
			mx = maxf(mx, val)
	if mx < 0.012: return
	if mn > 0.995:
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
				cs.append(Color(1, 1, 1, v[ub * 3 + ua]))
