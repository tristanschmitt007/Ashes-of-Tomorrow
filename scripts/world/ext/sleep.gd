extends Node
## Map extension "sleep": a night in the open as it looks (G.mapview.ext["sleep"]).
##
## The rest window (scripts/ui/windows/rest.gd) keeps the rules and the hours; this shows them. SLEEP hides the window and
## calls begin(window, spot): the player walks to a free place beside the fire (or where they stand), kneels, rolls out
## the sleeping bag, gets in and lies down; the picture goes dark while the clock runs through the hours; it grows
## light again at whatever hour that is, the player sits up, gets out and packs up.
##  * spot kind "bedroll": with the bag. "fire", "ground", "camp": without one, on the bare ground. "bed", "tent": the
##    player stays where they are (a tent: goes inside), only the dark and the clock are shown.
##  * Any key or a click makes it run faster, Esc wakes the player (the hours slept so far count).
##  * An attack in the night ends it at once: break_off() puts the player back on their feet.
## The pictures come from tools/art_sleep.py (assets/fx/sleep.json); a figure without them gets the dark and the clock.
const Survival = preload("res://scripts/systems/survival.gd")
const HOUR_S := 0.42                    # seconds one hour of the night takes
const T := {"kneel": 0.5, "roll": 1.5, "in": 0.45, "lie": 1.2, "fall": 2.6, "dawn": 2.8, "rise": 1.0, "out": 0.45, "pack": 1.1, "stand": 0.35}
const WALK_MAX := 6.0

var map
var phase := ""                         # "" = nothing is shown
var win                                 # the rest window that owns the hours
var fast := false
var place := {}                         # {hex, face: the kneeling figure, at: middle of the bag (metres), dir: the way the sleeper sits}
var _man := {}
var _id := ""
var _bag := false                       # with the sleeping bag
var _body := true                       # the figure is shown lying down; false: only the dark
var _t := 0.0
var _hours := 0.0
var _root: Node2D
var _s: Dictionary = {}                 # sprites: bag, sleeper, kneel
var _alpha := 1.0
var _zoom := Vector2.ONE
var _hid: Array = []                    # grass that stood where the bag lies
var _breath := 0.0

func attach(m) -> void:
	map = m
	var d = DB.read_json("res://assets/fx/sleep.json", {})
	_man = d if d is Dictionary else {}

func active() -> bool:
	return phase != ""

# ---------------------------------------------------------------- where
func _free(p: Vector2) -> bool:
	var t := MapView.hex_at(p)
	if not map.inside(t) or map.is_blocked(t) or map.prop_tile.has(t): return false
	var o = map.occ.get(t)
	if o != null and o != map.player: return false
	var ft: String = map.floor_type[clampi(int(p.y), 0, map.h - 1) * map.w + clampi(int(p.x), 0, map.w - 1)]
	return ft != "" and ft != "water" and ft != "toxic" and ft != "toxic_deep"

func find_place(near_fire := true) -> Dictionary:
	## The best place to lie down within a few steps: free ground two metres long, beside a fire if there is one. {} = none.
	var pl = map.player
	var fire := Vector2.INF
	if near_fire:
		var best := 99.0
		for pid in map.props:
			var pr: Dictionary = map.props[pid]
			var pd: Dictionary = pr["def"]
			if not (Survival.prop_kind(String(pd.get("prop", ""))) == "fire" or String(pd.get("station", "")) == "campfire"): continue
			var sz: Vector2i = pr.get("size", Vector2i.ONE)
			var c := Vector2(float(pd["x"]) + sz.x * 0.5, float(pd["y"]) + sz.y * 0.5)
			var d := c.distance_to(MapView.hex_center(pl.hex))
			if d < best and d <= 4.5: best = d; fire = c
	var top := -99.0
	var out := {}
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			var hx: Vector2i = pl.hex + Vector2i(dx, dy)
			if MapView.hex_dist(hx, pl.hex) > 3 or not _free(MapView.hex_center(hx)): continue
			if hx != pl.hex and (not map.los(pl.hex, hx) or map.find_path(pl.hex, hx, pl).is_empty()): continue
			var k := MapView.hex_center(hx)
			for g in [0, 2, 4, 6]:
				var side := Vector2.from_angle(g * PI / 4.0)
				var at := k + side * 0.92
				for f in [(g + 2) % 8, (g + 6) % 8]:
					var dir := Vector2.from_angle(f * PI / 4.0)
					var good := true
					for u in [-0.95, -0.5, 0.0, 0.5, 0.95]:
						for v in [-0.33, 0.33]:
							if good and not _free(at + dir * u + side * v): good = false
					if not good: continue
					var score := -0.35 * MapView.hex_dist(hx, pl.hex) + (0.3 if f == 0 or f == 2 else 0.0)      # rather with the face to the camera
					if fire != Vector2.INF:
						var off := at - fire
						if off.length() < 1.05: continue
						score -= 1.6 * absf(off.length() - 1.35) + 0.8 * absf(dir.dot(off.normalized()))      # beside it, not with the feet in it
						if (k - fire).length() < 0.8: score -= 1.0
						# on the picture neither lies in front of the other: the flames would hide the sleeper, or the bag the fire
						var sx := absf(off.x - off.y)
						if sx < 1.5: score -= (1.1 if off.x + off.y < 0.0 else 0.6) * (1.0 - sx / 1.5)
					if score > top: top = score; out = {"hex": hx, "face": g, "at": at, "dir": f}
	return out

# ---------------------------------------------------------------- the course of it
func begin(w, spot: Dictionary) -> bool:
	## Starts to show the night whose hours the window `w` holds. False: nothing to show here.
	if active() or map == null or map.player == null or map.player.dead or map.in_combat: return false
	var kind := String(spot.get("kind", "ground"))
	_id = String(map.player.c.get("sprite", ""))
	_bag = kind == "bedroll"
	_body = kind != "bed" and kind != "tent" and _man.has("sleep_" + _id) and _man.has("kneel_" + _id)
	place = {}
	if _body:
		place = find_place(spot.get("fire", false))
		if place.is_empty(): _body = false
	win = w
	fast = false
	_alpha = map.player.modulate.a
	_zoom = map.cam.zoom
	map.player.stop()
	if map.player.free_move: map.player.free_end()
	if _body:
		_root = Node2D.new()
		_root.y_sort_enabled = true
		map._ysort.add_child(_root)
		if map.player.hex != place["hex"]:
			map.player.speed = 4.4
			map.player.walk(map.find_path(map.player.hex, place["hex"], map.player))
		_go("walk")
	else:
		_go("fall")
	return true

func _go(p: String) -> void:
	phase = p
	_t = 0.0
	match p:
		"kneel":
			var pl = map.player
			if pl.hex != place["hex"] or pl.moving: pl.teleport(place["hex"])
			pl.stop()
			pl.turn_to(int(place["face"]))
			pl.modulate.a = 0.0
			_sprite("kneel", "kneel_" + _id, pl.position)
			_frame("kneel", int(place["face"]), 0)
			_clear_grass()
			if map.ext.has("daily"): map.ext["daily"].party_rest(place["at"], int(place["dir"]))
		"roll":
			if not _bag: _go("in"); return
			_sprite("bag", "bedroll", _mid())
			_frame("bag", int(place["dir"]) / 2, 0)
			Audio.sfx("cloth" if Audio.has_method("has_sfx") and Audio.has_sfx("cloth") else "pickup")
		"in":
			_sprite("sleeper", ("sleep_" if _bag else "bare_") + _id, _mid())
			_frame("sleeper", int(place["dir"]) / 2, 0)
			_s["sleeper"].modulate.a = 0.0
		"night":
			_hours = 0.0
			if map.ext.has("daily"): map.ext["daily"].party_settle()
			if win == null or not is_instance_valid(win) or not win.start(true): _go("dawn"); return
		"dawn":
			if win != null and is_instance_valid(win): win.night_dark(1.0, G.time_text())
		"out":
			if _s.has("kneel"): _s["kneel"].visible = true
			if map.ext.has("daily"): map.ext["daily"].party_up()
		"stand":
			if _s.has("bag"): _s["bag"].visible = false
		"end":
			var w = win
			break_off()
			if w != null and is_instance_valid(w): w.night_over()

func break_off() -> void:
	## Everything back as it was: the player stands, the bag is packed. Also when an attack or Esc ends the night.
	if phase == "": return
	phase = ""
	win = null
	if is_instance_valid(_root): _root.queue_free()
	_root = null
	_s = {}
	for n in _hid:
		if is_instance_valid(n): n.visible = true
	_hid = []
	if map != null and is_instance_valid(map):
		if map.ext.has("daily"): map.ext["daily"].party_up()
		if map.player != null and is_instance_valid(map.player): map.player.modulate.a = _alpha
		map.cam.zoom = _zoom

func wake() -> void:
	## Esc: the night is over now, whatever the clock says.
	match phase:
		"night":
			if win != null and is_instance_valid(win) and win.running: win.stop()
			_go("dawn")
		"fall": _go("dawn")
		"walk", "kneel", "roll", "in", "lie": _go("end")
		_: fast = true

func _process(dt: float) -> void:
	if phase == "": return
	if win == null or not is_instance_valid(win) or map.in_combat or map.player == null or map.player.dead:
		break_off()
		return
	if fast: dt *= 5.0
	_t += dt
	var u := clampf(_t / float(T.get(phase, 1.0)), 0.0, 1.0)
	var e := u * u * (3.0 - 2.0 * u)
	var sit := int(_man.get("sit", 1))
	var row := int(place.get("dir", 0)) / 2
	match phase:
		"walk":
			var pl = map.player
			if (pl.hex == place["hex"] and not pl.moving) or _t > WALK_MAX: _go("kneel")
		"kneel":
			_frame("kneel", int(place["face"]), mini(1, int(u * 2.0)))
			if u >= 1.0: _go("roll")
		"roll":
			_frame("bag", row, mini(_cols("bedroll") - 1, int(u * _cols("bedroll"))))
			_frame("kneel", int(place["face"]), 1 + mini(2, int(absf(sin(u * PI * 2.0)) * 2.99)))      # the hands go to and fro
			if u >= 1.0: _go("in")
		"in":
			_s["sleeper"].modulate.a = minf(1.0, u * 1.8)
			_s["kneel"].modulate.a = 1.0 - maxf(0.0, u * 1.8 - 0.8)
			if u >= 1.0:
				_s["kneel"].visible = false
				if _s.has("bag"): _s["bag"].visible = false
				_go("lie")
		"lie":
			_frame("sleeper", row, mini(sit - 1, int(u * sit)))
			_look(e)
			if u >= 1.0: _go("fall")
		"fall":
			_breathe(dt, row, sit)
			if String(win.spot.get("kind", "")) == "tent": map.player.modulate.a = _alpha * (1.0 - minf(1.0, u * 3.0))
			win.night_dark(clampf((u - 0.25) / 0.75, 0.0, 1.0), G.time_text())
			if u >= 1.0: _go("night")
		"night":
			_hours += dt / HOUR_S
			var clock: int = int(G.state["time"]) % 1440 + int(fmod(_hours, 1.0) * 60.0)
			win.night_dark(1.0, "%02d:%02d" % [(clock / 60) % 24, (clock % 60) / 5 * 5])
			while _hours >= 1.0:
				_hours -= 1.0
				win.step()                                   # an attack closes the window, which calls break_off()
				if phase != "night": return
				if win == null or not is_instance_valid(win): return
				if not win.running: _go("dawn"); return
		"dawn":
			_breathe(dt, row, sit)
			win.night_dark(1.0 - e, G.time_text())
			if String(win.spot.get("kind", "")) == "tent": map.player.modulate.a = _alpha * maxf(0.0, u * 3.0 - 2.0)
			if u >= 1.0: _go("rise" if _body else "end")
		"rise":
			_frame("sleeper", row, maxi(0, sit - 1 - int(u * sit)))
			_look(1.0 - e)
			if u >= 1.0: _go("out")
		"out":
			_s["kneel"].modulate.a = minf(1.0, u * 1.8)
			if _s.has("bag"): _s["bag"].visible = true
			_s["sleeper"].modulate.a = 1.0 - maxf(0.0, u * 1.8 - 0.8)
			if u >= 1.0:
				_s["sleeper"].visible = false
				_go("pack" if _bag else "stand")
		"pack":
			_frame("bag", row, maxi(0, _cols("bedroll") - 1 - int(u * _cols("bedroll"))))
			_frame("kneel", int(place["face"]), 1 + mini(2, int(absf(sin(u * PI * 2.0)) * 2.99)))
			if u >= 1.0: _go("stand")
		"stand":
			_frame("kneel", int(place["face"]), 1 - mini(1, int(u * 2.0)))
			if u >= 1.0: _go("end")

# ---------------------------------------------------------------- pictures
func _mid() -> Vector2:
	var c: Vector2 = place["at"]
	return MapView.w2s(c.x, c.y)

func _cols(sheet: String) -> int:
	return int(_man.get(sheet, {}).get("cols", 1))

func _sprite(key: String, sheet: String, at: Vector2) -> void:
	var s := Sprite2D.new()
	var k := float((_man[sheet] as Dictionary).get("s", _man.get("s", 1)))
	s.set_meta("k", k)
	var fs := Vector2(_man["frame"][0], _man["frame"][1])
	s.texture = DB.tex("fx/%s.png" % sheet)
	s.centered = false
	s.region_enabled = true
	s.region_rect = Rect2(Vector2.ZERO, fs * k)
	s.offset = -Vector2(_man["foot"][0], _man["foot"][1]) * k
	s.scale = Vector2.ONE / k
	s.position = at
	s.modulate = Color(1.24, 1.21, 1.16) if key != "bag" else Color(1.1, 1.08, 1.04)      # figures are lifted a little against the ground (Actor._mk)
	_root.add_child(s)
	_s[key] = s

func _frame(key: String, row: int, col: int) -> void:
	if not _s.has(key): return
	var fs := Vector2(_man["frame"][0], _man["frame"][1]) * float(_s[key].get_meta("k", 1.0))
	(_s[key] as Sprite2D).region_rect = Rect2(Vector2(col * fs.x, row * fs.y), fs)

func _breathe(dt: float, row: int, sit: int) -> void:
	if not _s.has("sleeper"): return
	_breath += minf(dt, 0.1)
	_frame("sleeper", row, sit + int(_breath * 1.3) % maxi(1, int(_man.get("breath", 1))))

func _look(e: float) -> void:
	map.cam.zoom = _zoom * (1.0 + 0.16 * e)             # the camera comes a little nearer

func _clear_grass() -> void:
	## Tall grass that would grow through the bag stands aside for the night.
	var fl = map.ext.get("flora")
	if fl == null: return
	var c: Vector2 = place["at"]
	var dir := Vector2.from_angle(int(place["dir"]) * PI / 4.0)
	for ch in fl._chunks:
		var tall = ch["tall"]
		if tall == null or not is_instance_valid(tall): continue
		for n in tall.get_children():
			var q := MapView.s2w(n.position) - c
			if absf(q.dot(dir)) < 1.35 and absf(q.dot(dir.orthogonal())) < 1.5 and n.visible:
				n.visible = false
				_hid.append(n)
