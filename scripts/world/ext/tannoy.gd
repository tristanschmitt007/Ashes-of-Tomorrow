extends Node
## Map extension "tannoy": a voice from loudspeakers. Every prop of the map with "tannoy": true is one of them; the words stand over the nearest.
##   map "tannoy": {"every": [s, s] real seconds between two calls (70, 130), "sfx": what sounds before it, "db": its loudness (-8), "name": whose voice it is,
##                  "if": condition (otherwise it is silent), "lines": [text or {"if", "text", "once": true}],
##                  "at": [[hour, {"if", "text"} or text], ..] what it says at a certain hour}
var map
var horns: Array = []                   # Vector2i
var _rest := 12.0
var _last := -1.0
var _bag: Array = []
var said: Array = []                    # the last lines, for tests

func attach(m) -> void:
	map = m
	if not map.def.has("tannoy"):
		set_process(false)
		return
	for p in map.def.get("props", []):
		if p.get("tannoy", false): horns.append(Vector2i(int(p["x"]), int(p["y"])))

func cfg() -> Dictionary: return map.def["tannoy"]
func on() -> bool: return bool(G.eval(cfg()["if"])) if cfg().has("if") else true

func _process(dt: float) -> void:
	if map.player == null or map.paused: return
	var now := fposmod(float(G.state["time"]), 1440.0) / 60.0
	if _last >= 0.0 and now > _last and now - _last < 1.0 and on():
		for e in cfg().get("at", []):
			if _last < float(e[0]) and now >= float(e[0]) and _ok(e[1]): speak(_text(e[1]))
	_last = now
	if map.in_combat: return
	_rest -= dt
	if _rest > 0.0: return
	var ev: Array = cfg().get("every", [70.0, 130.0])
	_rest = randf_range(float(ev[0]), float(ev[1]))
	if on(): speak(pick())

func _ok(l) -> bool: return not (l is Dictionary and l.has("if")) or bool(G.eval(l["if"]))
func _text(l) -> String: return String(l["text"]) if l is Dictionary else String(l)

func pick() -> String:
	## Every line comes once before one of them comes again.
	for k in 2:
		if _bag.is_empty():
			_bag = (cfg().get("lines", []) as Array).duplicate()
			_bag.shuffle()
		while not _bag.is_empty():
			var l = _bag.pop_back()
			if _ok(l): return _text(l)
	return ""

func speak(text: String) -> void:
	if text == "": return
	said.append(text)
	if said.size() > 20: said.pop_front()
	var best := Vector2i(-1, -1)
	var bd := 1 << 20
	for h in horns:
		var d: int = map.hex_dist(h, map.player.hex)
		if d < bd: bd = d; best = h
	if best.x < 0 or bd > 48: return
	Audio.sfx(String(cfg().get("sfx", "mall_chime")), 0.0, float(cfg().get("db", -8.0)) - bd * 0.25)
	G.say("%s: %s" % [String(cfg().get("name", "Loudspeaker")), text], "dim")
	if bd > 22 or map.fx == null: return
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UI.f_cond)
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", Color("ffcf8a"))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	l.z_index = 100
	l.position = MapView.hex_pos(best) + Vector2(-150, -250)
	map.fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)
