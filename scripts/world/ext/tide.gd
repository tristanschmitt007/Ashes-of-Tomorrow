extends Node
## Map extension "tide": a shore the sea covers and gives back twice a day (scripts/systems/tide.gd has the clock).
## A map with the key "tide" gets it:
##   "tide": {"rows": ["~~~zyx...", ...], "decks": [[x, y, w, h], ...]}   one letter a tile, the height of the bed: a = -1.2 m, each letter
##   0.15 m more, ~ = always dry; decks = jetties: the water goes under them, people walk over it
##  * The water is one sheet over the whole shore (shaders/tide.gdshader); the floors under it are sand and mud.
##  * Tiles deeper than Tide.WADE are blocked, for everybody; they open again as the water falls.
##  * Things in the flats stand in the water up to where it reaches (shaders/tide_hull.gdshader). Big ones know their foot line from
##    the manifest ("foot", tools/kit.py). A prop with "float": metres of draught rides on the water and lies on the mud when there is none.
##  * "still": metres = a lake or a flooded polder that neither rises nor falls (Drijfmarkt): no clock, no bell, and its sheet lies deeper, so that
##    what floats on it can be drawn in layers over it (ext/afloat.gd). Instead of a number: [[condition, metres], .., metres], the first that
##    holds (the lake of Kaltwasser when it has been let down); what lay under the highest of them is mud.
##  * "less": metres (or [[condition, metres], .., metres]) = the water in here stands lower than the sea outside: a flooded hull with a pump going.
##  * "steep": true = it ends at walls and steps, and is not drawn as a slope towards them.
##  * People with "ebb": {"at": [x, y], "home": [x, y], "door"?: [x, y]} go out to the flats at low water and come back in time. At
##    night they go in at their door instead.
##  * Beasts with "under": true lie where they are, under water and out of sight while it is deep there.
##  * Who is still out there when the bank goes under is carried ashore, and pays for it ("ashore": other words for that). The bell on
##    land rings when the water turns ("bell": false = there is none). "warn": other words for the warning before, with %d for the minutes.
## Effects: tide('wait') = sit it out on a wreck until one can walk again; tide('bell') = the bell. Conditions: see G.tide_*.
const Tide = preload("res://scripts/systems/tide.gd")
const Dam = preload("res://scripts/world/ext/dam.gd")
const STEP := 0.15
const LOW := -1.2
const DRY := 9.0
const TICK := 0.5
const RING := 42                        # tiles of sea beyond the edge of the map
const WARN := 45                        # minutes before a bank goes under

var map
var bed := PackedFloat32Array()         # metres, DRY on land
var _deck := PackedByteArray()          # 1: a jetty
var level := 0.0
var top := 0.0
var _order := PackedInt32Array()        # the tiles the sea can reach, the lowest first
var _n := 0                             # how many of them are too deep to walk
var _stay := PackedByteArray()          # tiles that are blocked anyway
var _mat: ShaderMaterial
var _hulls: Array = []                  # {mats, bed, node, home, draught, pid}
var _people: Array = []
var _t := 0.0
var _shown := -99.0
var _was_rising := false
var _warned := false
var _cut := false
var busy := false
var _hour := -1
var _last := -1.0
var _still := false
var _less := 0.0                        # metres by which the water stands lower here than the sea outside

func attach(m) -> void:
	map = m
	var td: Dictionary = map.def.get("tide", {})
	if td.is_empty():
		set_process(false)
		return
	_still = td.has("still")
	top = Tide.MEAN + Tide.WIDE + Tide.MORE
	var rest := 0.0
	if _still:
		rest = Dam.value(td["still"])
		top = rest
		if td["still"] is Array:
			for q in td["still"]: top = maxf(top, float(q[1]) if q is Array else float(q))
		top += 0.10
	bed = heights(td.get("rows", []), map.w, map.h)
	_deck.resize(map.w * map.h)
	for r in td.get("decks", []):
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])): _deck[y * map.w + x] = 1
	_stay.resize(map.w * map.h)
	for i in map.w * map.h: _stay[i] = 1 if map.blocked[i] == 1 or _deck[i] == 1 else 0
	var low: Array = []
	for i in bed.size():
		if bed[i] < top - Tide.WADE and _stay[i] == 0: low.append([bed[i], i])
	low.sort_custom(func(a, b): return a[0] < b[0])
	_order.resize(low.size())
	for i in low.size(): _order[i] = low[i][1]
	_sheet()
	if not _still:                           # (what floats on a still water is painted down to the water line and no further)
		for pid in map.props: _wet(map.props[pid])
	for a in map.actors:
		if (a.def.has("ebb") or _under(a)) and not a.dead: _people.append({"a": a, "out": null, "new": true})
	_was_rising = Tide.rising(now())
	_less = Dam.value(td.get("less", 0))
	set_level(rest if _still else here(now()))
	if map.player != null and deep(map.player.hex): _ashore(true)
	if _still:
		set_process(false)
		if map.ext.has("sky"): map.ext["sky"].no_snow(func(t: Vector2i): return sand(t) and bed[map.ti(t)] < top - 0.16)      # (nor where the water has only just gone)
	_last = now()
	_t = TICK                                # people go where the hour wants them with the first frame

func now() -> float: return float(G.state["time"])
func here(t: float) -> float: return Tide.level(t) - _less      # how high it stands on this map
func sand(t: Vector2i) -> bool: return not _deck.is_empty() and map.inside(t) and _deck[map.ti(t)] == 0      # not land for sure, but no jetty either
func wet(t: Vector2i) -> bool: return sand(t) and bed[map.ti(t)] < level
func deep(t: Vector2i) -> bool: return sand(t) and level - bed[map.ti(t)] > Tide.WADE
func depth(t: Vector2i) -> float: return maxf(0.0, level - bed[map.ti(t)]) if sand(t) else 0.0
func on_boards(t: Vector2i) -> bool: return map.inside(t) and not _deck.is_empty() and _deck[map.ti(t)] == 1      # a jetty, or a street of planks
func on_flats(t: Vector2i) -> bool: return sand(t) and bed[map.ti(t)] < top - Tide.WADE

static func heights(rows: Array, w: int, h: int) -> PackedFloat32Array:
	## The letters become heights.
	var out := PackedFloat32Array()
	out.resize(w * h)
	out.fill(DRY)
	for y in mini(h, rows.size()):
		var r := String(rows[y])
		for x in mini(w, r.length()):
			var c := r.unicode_at(x)
			if c != 126: out[y * w + x] = LOW + STEP * (c - 97)
	return out

static func soft(b: PackedFloat32Array, w: int, h: int, top_: float) -> PackedFloat32Array:
	## A soft average takes the steps out of them: rows, then columns, five tiles wide.
	var s := PackedFloat32Array()
	s.resize(w * h)
	for i in w * h: s[i] = minf(b[i], top_ + 0.9)
	for turn in 2:
		var o := s.duplicate()
		for y in h:
			for x in w:
				var sum := 0.0
				for q in range(-2, 3):
					sum += o[y * w + clampi(x + q, 0, w - 1)] if turn == 0 else o[clampi(y + q, 0, h - 1) * w + x]
				s[y * w + x] = sum * 0.2
	return s

func _sheet() -> void:
	var w: int = map.w
	var h: int = map.h
	var s := soft(bed, w, h, top)
	if map.def["tide"].get("steep", false):                      # masonry, not a beach: the average would let the lake run over the wall
		for i in w * h:
			if bed[i] >= DRY: s[i] = top + 0.9
	var img: Image
	var ln: Array = map.def["tide"].get("line", [])
	if ln.is_empty():
		img = Image.create_from_data(w, h, false, Image.FORMAT_RF, s.to_byte_array())
		img.convert(Image.FORMAT_RH)
	else:                                # an open beach: how far it is to the land, for the breakers (shore.gd)
		var two := PackedFloat32Array()
		two.resize(w * h * 2)
		var side := String(map.def.get("shore", "s"))
		for y in h:
			for x in w:
				two[(y * w + x) * 2] = s[y * w + x]
				two[(y * w + x) * 2 + 1] = {"n": h - 1 - y, "s": y, "w": w - 1 - x, "e": x}[side] - float(ln[x if side == "n" or side == "s" else y])
		img = Image.create_from_data(w, h, false, Image.FORMAT_RGF, two.to_byte_array())
		img.convert(Image.FORMAT_RGH)
	_mat = DB.water_mat("", "tide", "tide")
	_mat.set_shader_parameter("bed_tex", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("size", Vector2(w, h))
	_mat.set_shader_parameter("top", top)
	var p := Polygon2D.new()
	p.polygon = PackedVector2Array([map.w2s(-RING, -RING), map.w2s(w + RING, -RING), map.w2s(w + RING, h + RING), map.w2s(-RING, h + RING)])
	p.material = _mat
	p.z_index = -13 if _still else -11   # over the ground and the lakes, under what lies flat on it (decks of jetties; what lies in the flats is drowned by _wet)
	map.add_child(p)

func _wet(p: Dictionary) -> void:
	## A prop that stands where the sea comes.
	if p["node"] == null or not is_instance_valid(p["node"]): return
	var pd: Dictionary = p["def"]
	var x := int(pd["x"])
	var y := int(pd["y"])
	var sz: Vector2i = p["size"]
	var mid := Vector2i(clampi(x + sz.x / 2, 0, map.w - 1), clampi(y + sz.y / 2, 0, map.h - 1))
	var b := float(pd["bed"]) if pd.has("bed") else bed[map.ti(mid)]
	if b >= top or pd.get("dry", false): return
	var node = p["node"]
	var me: Dictionary = DB.manifests["props"].get(map._prop_sprite_name(pd), {})
	var rc: Rect2 = p["rect"]
	var n := maxi(1, int(ceil(rc.size.x / 24.0)))
	var ft := PackedFloat32Array()
	ft.resize(n)
	var fr: Array = me.get("foot", [])
	var ex := x + float(me["edge"][0]) if me.has("edge") else float(x + sz.x)
	var ey := y + float(me["edge"][1]) if me.has("edge") else float(y + sz.y)
	var single: bool = node is Sprite2D
	for i in n:
		var d := (rc.position.x + i * 24 + 12.0) / 48.0
		ft[i] = rc.position.y + float(fr[i]) if i < fr.size() else (map.w2s(x + sz.x * 0.5, y + sz.y * 0.5).y + 7.0 if single else 24.0 * ((2.0 * ex - d) if d >= ex - ey else (2.0 * ey + d)))
	var f0 := ft[0]
	for v in ft: f0 = minf(f0, v)
	for i in n: ft[i] -= f0
	var img := Image.create_from_data(n, 1, false, Image.FORMAT_RF, ft.to_byte_array())
	img.convert(Image.FORMAT_RH)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/tide_hull.gdshader")
	m.set_shader_parameter("noise_tex", DB.floor_noise())
	var e: Dictionary = DB.water_data().get("looks", {}).get("tide", {})
	for k in e: m.set_shader_parameter(k, Color(String(e[k])) if e[k] is String else float(e[k]))
	m.set_shader_parameter("foot", ImageTexture.create_from_image(img))
	m.set_shader_parameter("foot0", f0)
	m.set_shader_parameter("span", Vector2(rc.position.x, n * 24.0))
	m.set_shader_parameter("lies", 1.0 if pd.get("flat", false) else 0.0)
	if single: node.material = m
	for ch in node.get_children():
		if ch is Sprite2D: ch.material = m
	_hulls.append({"mat": m, "bed": b, "node": node, "home": node.position, "foot0": f0, "draught": float(pd.get("float", -1.0)), "p": p, "rect": rc})

func set_level(v: float) -> void:
	## The sea stands at v metres from now on.
	level = v
	if absf(v - _shown) > 0.002:
		_shown = v
		_mat.set_shader_parameter("level", v)
		for h in _hulls:
			if not is_instance_valid(h["node"]): continue
			var deep_m: float = v - float(h["bed"])
			if float(h["draught"]) >= 0.0:           # a boat: on the mud, or as high as the water
				var up: float = maxf(deep_m, float(h["draught"])) - float(h["draught"])
				h["node"].position = (h["home"] as Vector2) - Vector2(0, up * 58.8)
				h["mat"].set_shader_parameter("foot0", float(h["foot0"]) - up * 58.8)
				h["mat"].set_shader_parameter("line", minf(deep_m, float(h["draught"])) * 58.8)
			else: h["mat"].set_shader_parameter("line", deep_m * 58.8)
	while _n < _order.size() and v - bed[_order[_n]] > Tide.WADE:
		_shut(_order[_n], true)
		_n += 1
	while _n > 0 and v - bed[_order[_n - 1]] <= Tide.WADE:
		_n -= 1
		_shut(_order[_n], false)

func _shut(i: int, v: bool) -> void:
	if _stay[i] == 1: return
	map.set_blocked(Vector2i(i % map.w, i / map.w), v)

# ---------------------------------------------------------------- the clock
func _process(dt: float) -> void:
	_t += dt
	if _t < TICK: return
	_t = 0.0
	tick()

func tick() -> void:
	if map.def.has("surf"):                 # an open beach has breakers, and the wind decides how many
		_mat.set_shader_parameter("surf", float(map.def["surf"]) * float({"storm": 1.7, "rain": 1.15, "fog": 0.7}.get(String(G.state.get("weather", "")), 1.0)))
	## Twice a second, and at once after hours that were slept or waited away.
	if busy or _still or not map.def.has("tide"): return      # (somebody who waits for low water on the deck is not on a shore)
	if map.def["tide"].has("less"): _less = move_toward(_less, Dam.value(map.def["tide"]["less"]), 0.02)      # a pump takes its time
	set_level(here(now() + (map._clock if not map.in_combat else 0.0)))
	var up := Tide.rising(now())
	if up != _was_rising:
		_was_rising = up
		_warned = false
		if up: bell()
	_walk_people()
	_mind_player()
	_horn()

func _horn() -> void:
	## The ferry that has been about to leave for forty years (quest wh_ferry): since her last passenger is aboard she says so, at nine.
	var h := int(now() / 60.0) % 24
	if h == 21 and _hour == 20 and G.flag("wh_horn"): Audio.sfx("ship_horn", 0.0, -6.0)
	_hour = h

func bell() -> void:
	## From the land: the water has turned and is coming back.
	if map.player == null or not (map.def.get("tide", {}) as Dictionary).get("bell", true): return
	Audio.sfx("tide_bell", 0.02, -7.0 if not on_flats(map.player.hex) else -11.0)
	if on_flats(map.player.hex): G.say("A bell on land, slow, one stroke at a time. The water has turned.", "warn")

func _mind_player() -> void:
	var pl = map.player
	if pl == null or pl.dead: return
	if deep(pl.hex):
		if not pl.moving: _ashore()
		return
	if not on_flats(pl.hex) or not Tide.rising(now()):
		_warned = false
		_cut = false
		return
	var left := minutes_dry(pl.hex)
	if not _warned and left >= 0 and left <= WARN:
		_warned = true
		G.say(String(map.def["tide"].get("warn", "The sand is going soft underfoot, and the ripples are filling. This bank will be under in about %d minutes.")) % maxi(5, int(round(left / 5.0)) * 5), "bad")

func minutes_dry(t: Vector2i) -> int:
	## How long one can still stand here; -1: as long as one likes.
	if not on_flats(t): return -1
	if deep(t): return 0
	return Tide.until(now(), bed[map.ti(t)] + Tide.WADE + _less, false)

func dry_hex(from: Vector2i) -> Vector2i:
	## The nearest place on land.
	var best := Vector2i(-1, -1)
	var bd := 1.0e9
	for r in range(1, 130):
		if bd < r - 1: break
		for y in range(from.y - r, from.y + r + 1):
			for x in ([from.x - r, from.x + r] if absi(y - from.y) < r else range(from.x - r, from.x + r + 1)):
				var t := Vector2i(x, y)
				if not map.inside(t) or map.is_blocked(t) or bed[map.ti(t)] < top or map.occ.has(t): continue
				var d := Vector2(t - from).length()
				if d < bd:
					bd = d
					best = t
	return best

func _ashore(quiet := false) -> void:
	## The sea takes whoever is standing in it, and brings them in with everything else it does not want.
	if map.in_combat: return
	var to := dry_hex(map.player.hex)
	if to.x < 0: return
	busy = true
	map.player.teleport(to)
	for a in map.ext["companions"].party_actors(true) if map.ext.has("companions") else []: a.teleport(map.free_hex_near(to))
	if not quiet:
		var hp := int(G.player["hp"])
		G.player["hp"] = maxi(1, hp - maxi(4, int(Rules.max_hp(G.player) * 0.22)))
		G.say(String(map.def["tide"].get("ashore", "The sea has you. For a while there is no up and no down; then there is gravel, under your cheek. You have lost blood, warmth and the better part of an hour.")), "bad")
		Audio.sfx("water_big", 0.0, -4.0)
		G.pass_time(50)
	busy = false
	if not _still: set_level(here(now()))

# ---------------------------------------------------------------- the cocklers
func _walk_people() -> void:
	var jump: bool = absf(now() - _last) > 40.0                                      # hours slept or waited away: everybody already is where they should be
	_last = now()
	for q in _people:
		var a = q["a"]
		if a == null or not is_instance_valid(a) or a.dead: continue
		if _under(a):                 # it does not mind the water: while it is deep there, nobody sees it and it sees nobody
			var gone: bool = deep(a.hex)
			if (gone != bool(a.c.get("inside", false)) or gone == a.visible) and not map.in_combat:
				a.visible = not gone
				if gone: a.c["inside"] = true
				else: a.c.erase("inside")
			continue
		var e: Dictionary = a.def["ebb"]
		var at := Vector2i(int(e["at"][0]), int(e["at"][1]))
		var home := Vector2i(int(e["home"][0]), int(e["home"][1]))
		var b: float = bed[map.ti(at)]
		var left := Tide.until(now(), b + 0.05 + _less, false)
		var h: float = fposmod(now(), 1440.0) / 60.0
		var bed_time: bool = e.has("door") and (h >= 21.0 or h < 5.2)
		var out: bool = level < b - 0.05 and (not Tide.rising(now()) or left > 70) and not bed_time
		if bed_time: home = Vector2i(int(e["door"][0]), int(e["door"][1]))
		if q["out"] == out and a.hex != (at if out else home) and not a.moving and not map.in_combat: q["out"] = null
		if q["out"] == out and q.get("bed", false) == bed_time:
			_door(a, home, bed_time)
			continue
		q["bed"] = bed_time
		var first: bool = q["new"] or jump
		q["new"] = false
		q["out"] = out
		var to: Vector2i = at if out else home
		if deep(a.hex) or first or map.hex_dist(a.hex, map.player.hex) > 46 and map.hex_dist(to, map.player.hex) > 46: a.teleport(map.free_hex_near(to))
		else:
			var path: Array = map.find_path(a.hex, to, a)
			if path.is_empty(): a.teleport(map.free_hex_near(to))
			else: a.walk(path)
		_door(a, home, bed_time)

func _under(a) -> bool: return bool(DB.actors.get(String(a.c.get("tpl", "")), {}).get("under", false))

func _door(a, home: Vector2i, bed_time: bool) -> void:
	var shut: bool = bed_time and map.hex_dist(a.hex, home) < 2 and not a.moving      # behind the door, or out of it again
	if shut != bool(a.c.get("inside", false)) or shut == a.visible:
		a.visible = not shut
		if shut: a.c["inside"] = true
		else: a.c.erase("inside")

# ---------------------------------------------------------------- on a wreck
func wait() -> void:
	## Up the ladder, and there until the way back is dry (tide('wait') on the ladder of a wreck).
	var pl = map.player
	if map.in_combat:
		G.say("Not now.", "warn")
		return
	if not Tide.rising(now()) and level < bed[map.ti(pl.hex)]:
		G.say("You climb up and look round. Sand, as far as the gulls. The way back is dry; no reason to stay.", "info")
		return
	var t := now()
	var back := _way_height(pl.hex)
	var m := Tide.until(t, back + 0.20 + _less, true)
	if m < 0: m = 60
	busy = true
	G.pass_time(m)
	busy = false
	set_level(here(now()))
	G.say("You climb up. The sea comes in underneath you, lifts what will float, knocks a while at the plates and goes away again. Then you climb down. It is %s." % Tide.clock(now()), "info")
	tick()

func sail(prefix: String) -> void:
	## A wreck that floats after all: she goes astern off the sand and is not seen again. Her props carry "if", so the map is built without her.
	for pid in map.props.keys():
		if not String(pid).begins_with(prefix): continue
		var nd = map.props[pid]["node"]
		if not String(pid).ends_with("_hull") or nd == null:
			map._on_request("set_prop", {"id": pid, "key": "removed", "value": true})
			continue
		var tw := create_tween().set_parallel()
		tw.tween_property(nd, "position", (nd.position as Vector2) + Vector2(48, 24) * 26.0, 11.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(nd, "modulate:a", 0.0, 3.0).set_delay(8.0)
		tw.chain().tween_callback(func(): map._on_request("set_prop", {"id": pid, "key": "removed", "value": true}))
	Audio.sfx("ship_horn", 0.0, -5.0)

func _way_height(from: Vector2i) -> float:
	## The lowest sand on the straight way to the shore: when that is dry, one can go.
	var to := dry_hex(from)
	if to.x < 0: return 0.0
	var low: float = bed[map.ti(from)]
	var n := maxi(1, int(Vector2(to - from).length()))
	for i in n:
		var t := Vector2i(Vector2(from).lerp(Vector2(to), float(i) / n))
		if map.inside(t) and _stay[map.ti(t)] == 0: low = minf(low, bed[map.ti(t)])
	return low
