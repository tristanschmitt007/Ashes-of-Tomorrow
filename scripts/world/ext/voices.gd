extends Node
## Map extension "voices": sounds that come from a place. The nearer one stands the louder they are, and they fall silent when what makes them is gone.
##   map "voices": [{"id", "sfx": name or list, "x", "y", "db": loudness beside it (-4), "fall": decibels lost per metre (1.1), "reach": silent from here on (26),
##                   "amb": name = not now and then but all the time, a loop from assets/audio/amb (a weir below, a flame above); "sfx" is left out then
##                   "gap": [s, s] pause between two (2, 6), "if": condition asked every second, "wall": decibels lost where a wall stands between (7)}]
## One player per voice, on the bus SFX: a choir can go on while somebody shoots. See docs/ARCHITECTURE.md, section 35.
var map
var list: Array = []                    # {def, at, node, rest, on, names}
var _ask := 0.0

func attach(m) -> void:
	map = m
	for v in map.def.get("voices", []):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		var names: Array = [v["amb"]] if v.has("amb") else v["sfx"] if v["sfx"] is Array else [v["sfx"]]
		list.append({"def": v, "at": Vector2(float(v["x"]) + 0.5, float(v["y"]) + 0.5), "node": p, "rest": randf_range(0.2, 1.5), "on": true, "names": names, "n": 0})
	_listen()
	set_process(not list.is_empty())

func _listen() -> void:
	for v in list: v["on"] = bool(G.eval(v["def"]["if"])) if v["def"].has("if") else true

func loud(v: Dictionary) -> float:
	## Decibels at the player's ear.
	var d: Dictionary = v["def"]
	var c: Vector2 = MapView.hex_center(map.player.hex)
	var m: float = (v["at"] as Vector2).distance_to(c)
	if m > float(d.get("reach", 26.0)): return -80.0
	var out := float(d.get("db", -4.0)) - float(d.get("fall", 1.1)) * m
	if d.has("wall") and _walled(v["at"], c): out -= float(d["wall"])
	return out

func _walled(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) * 2.0)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if map._wall_mat(int(p.x), int(p.y)) != "": return true
	return false

func _process(dt: float) -> void:
	if map == null or map.player == null: return
	_ask -= dt
	if _ask <= 0.0:
		_ask = 1.0
		_listen()
	for v in list:
		var p: AudioStreamPlayer = v["node"]
		if not v["on"]:
			if p.playing:
				p.volume_db -= dt * 30.0
				if p.volume_db < -50.0: p.stop()
			continue
		var want := loud(v)
		if p.playing:
			p.volume_db = move_toward(p.volume_db, want, dt * 24.0)
			if v["def"].has("amb") and p.volume_db < -62.0: p.stop()
			continue
		v["rest"] -= dt
		if v["rest"] > 0.0 or want <= -60.0: continue
		var g: Array = v["def"].get("gap", [2.0, 6.0])
		v["rest"] = randf_range(float(g[0]), float(g[1]))
		if v["def"].has("amb"):
			v["rest"] = 0.0
			p.stream = Audio.loop(String(v["def"]["amb"]))
			p.volume_db = -50.0
			if p.stream != null: p.play(randf() * p.stream.get_length())
			continue
		p.stream = Audio._stream("res://assets/audio/sfx/%s.ogg" % v["names"][v["n"] % v["names"].size()])
		v["n"] += 1
		p.volume_db = want
		if p.stream != null: p.play()
