extends Node
## Music with crossfade, looping ambience and one-shot effects.

var _music: Array[AudioStreamPlayer] = []
var _amb: AudioStreamPlayer
var _cur := ""
var _cur_amb := ""
var _active := 0
var _pool: Array[AudioStreamPlayer] = []
var _cache := {}
var _saved_music := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX", "Amb"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, b)
		AudioServer.set_bus_send(i, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"; p.volume_db = -60
		add_child(p); _music.append(p)
	_amb = AudioStreamPlayer.new(); _amb.bus = "Amb"; add_child(_amb)
	for i in 10:
		var p := AudioStreamPlayer.new(); p.bus = "SFX"; add_child(p); _pool.append(p)
	apply_volumes()

func apply_volumes() -> void:
	for b in [["Music", "music"], ["SFX", "sfx"], ["Amb", "amb"]]:
		var v := float(G.settings.get(b[1], 0.7))
		var i := AudioServer.get_bus_index(b[0])
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))

func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]

func music(id: String, fade := 2.0) -> void:
	if id == _cur: return
	_cur = id
	var old := _music[_active]
	_active = 1 - _active
	var nw := _music[_active]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(old, "volume_db", -60.0, fade)
	tw.chain().tween_callback(old.stop)
	var s := _stream("res://assets/audio/music/%s.ogg" % id) if id != "" else null
	if s:
		nw.stream = s; nw.volume_db = -40.0; nw.play()
		create_tween().tween_property(nw, "volume_db", 0.0, fade)

func push_music(id: String) -> void:
	if _saved_music == "": _saved_music = _cur
	music(id, 0.6)

func pop_music() -> void:
	if _saved_music != "":
		var m := _saved_music
		_saved_music = ""
		music(m, 2.5)

func loop(id: String) -> AudioStream: return _stream("res://assets/audio/amb/%s.ogg" % id)      # for a source of its own (world/ext/voices.gd)

func amb(id: String) -> void:
	if id == _cur_amb: return
	_cur_amb = id
	var s := _stream("res://assets/audio/amb/%s.ogg" % id) if id != "" else null
	_amb.stop()
	if s:
		_amb.stream = s; _amb.play()

## The weather has a loop of its own beside the ambience, blended over from one to the next.
var _wx: Array[AudioStreamPlayer] = []
var _wx_cur := ""
var _wx_on := 0
var _wx_tw: Tween

func weather(id: String, vol := -8.0, fade := 2.5) -> void:
	if _wx.is_empty():
		for i in 2:
			var p := AudioStreamPlayer.new()
			p.bus = "Amb"; p.volume_db = -60.0
			add_child(p); _wx.append(p)
	if id == _wx_cur and id == "": return
	if _wx_tw != null: _wx_tw.kill()
	_wx_tw = create_tween().set_parallel(true)
	if id == _wx_cur:
		_wx_tw.tween_property(_wx[_wx_on], "volume_db", vol, fade * 0.5)      # the same rain, louder or softer
		return
	_wx_cur = id
	var old := _wx[_wx_on]
	_wx_on = 1 - _wx_on
	var nw := _wx[_wx_on]
	_wx_tw.tween_property(old, "volume_db", -60.0, fade)
	var s := _stream("res://assets/audio/amb/%s.ogg" % id) if id != "" else null
	nw.stop()
	if s:
		nw.stream = s; nw.volume_db = -34.0; nw.play()
		_wx_tw.tween_property(nw, "volume_db", vol, fade)
	_wx_tw.chain().tween_callback(old.stop)

func weather_now() -> String: return _wx_cur

func sfx(id: String, pitch_var := 0.05, vol := 0.0) -> void:
	if id == "": return
	var s := _stream("res://assets/audio/sfx/%s.ogg" % id)
	if s == null: return
	for p in _pool:
		if not p.playing:
			p.stream = s
			p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
			p.volume_db = vol
			p.play()
			return

## Footsteps are recordings (tools/audio_steps.py): several per surface, never the same one twice in a row, with a
## little change of pitch and loudness each time. gait: 0 sneaking, 1 walking, 2 running.
const STEP_DB := -13.0
const STEP_GAIT_DB := [-9.0, 0.0, 2.5]
var _step_n := {}
var _step_last := {}

func step_count(surface: String) -> int:
	if not _step_n.has(surface):
		var n := 0
		while n < 9 and ResourceLoader.exists("res://assets/audio/sfx/step_%s%d.ogg" % [surface, n + 1]): n += 1
		_step_n[surface] = n
	return int(_step_n[surface])

func step(surface: String, gait := 1) -> void:
	var n := step_count(surface)
	if n == 0:
		surface = "dirt"
		n = step_count(surface)
		if n == 0: return
	var i := 1 + randi() % n
	if n > 1 and i == int(_step_last.get(surface, 0)): i = 1 + i % n
	_step_last[surface] = i
	sfx("step_%s%d" % [surface, i], 0.07, STEP_DB + float(STEP_GAIT_DB[clampi(gait, 0, 2)]) + randf_range(-1.5, 1.0))
