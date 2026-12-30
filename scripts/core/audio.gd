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

func amb(id: String) -> void:
	if id == _cur_amb: return
	_cur_amb = id
	var s := _stream("res://assets/audio/amb/%s.ogg" % id) if id != "" else null
	_amb.stop()
	if s:
		_amb.stream = s; _amb.play()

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

func step(surface: String) -> void:
	sfx("step_%s%d" % [surface, 1 + randi() % 3], 0.08, -6.0)
