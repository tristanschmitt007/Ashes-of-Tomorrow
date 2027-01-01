extends Node
## Root: switches between the main menu, character creation, the game and the ending screen.

var screen: Node = null
var game: GameScreen = null
var skip_intro := false      # test runs go straight into the game; tests/t_intro.gd turns the slides back on

func _ready() -> void:
	if G.quiet_window:
		_quiet_window()
	else:
		get_window().min_size = Vector2i(1280, 720)
		if G.settings.get("fullscreen", false): get_window().mode = Window.MODE_FULLSCREEN
	var cur := DB.tex("ui/cursor_default.png")
	if cur: Input.set_custom_mouse_cursor(cur, Input.CURSOR_ARROW, Vector2(2, 2))
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--test="):
			skip_intro = true
			Hints.muted = true
			if ResourceLoader.exists("res://scripts/world/ext/wildlife.gd"): load("res://scripts/world/ext/wildlife.gd").ambient = false      # A40: no chance wolves in other tests
			if ResourceLoader.exists("res://scripts/world/ext/critters.gd"): load("res://scripts/world/ext/critters.gd").ambient = false
			if ResourceLoader.exists("res://scripts/world/ext/hunter.gd"): load("res://scripts/world/ext/hunter.gd").ambient = false
			if ResourceLoader.exists("res://scripts/world/ext/small.gd"): load("res://scripts/world/ext/small.gd").ambient = false
			if ResourceLoader.exists("res://scripts/world/ext/tiny.gd"): load("res://scripts/world/ext/tiny.gd").ambient = false
			var ts = load("res://tests/%s.gd" % a.substr(7))
			if ts == null or not ts.can_instantiate():
				printerr("TEST SCRIPT FAILED TO LOAD: %s" % a.substr(7)); get_tree().quit(1); return
			var t: Node = ts.new()
			t.set("main", self)
			add_child(t)
			return
	show_menu()

func _quiet_window() -> void:
	## --quiet-window (docs/TESTING.md): a window beyond the edge of the desktop that never takes the keyboard, for test runs on a computer somebody is using.
	if DisplayServer.get_name() == "headless": return
	var w := get_window()
	w.set_flag(Window.FLAG_NO_FOCUS, true)
	if w.mode != Window.MODE_WINDOWED: w.mode = Window.MODE_WINDOWED
	var far := Vector2i.ZERO
	for i in DisplayServer.get_screen_count(): far = far.max(DisplayServer.screen_get_position(i) + DisplayServer.screen_get_size(i))
	w.position = far + Vector2i(200, 200)
	# Windows keeps a third of a new window on the desktop whatever its position says, so tools/quiet.cfg opens it 16 pixels small and it grows out here.
	var sz := Vector2i(1280, 720)
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--size="): sz = Vector2i(int(q.substr(7).get_slice("x", 0)), int(q.substr(7).get_slice("x", 1)))      # --size=2560x1440
	if w.size.x < 200: w.size = sz
	w.position = far + Vector2i(200, 200)

func _swap(n: Node) -> void:
	if screen != null: screen.queue_free()
	game = null
	screen = n
	add_child(n)

func show_menu() -> void:
	var m := Control.new()
	m.set_script(load("res://scripts/ui/main_menu.gd"))
	m.set("main", self)
	_swap(m)

func show_creation() -> void:
	if not ResourceLoader.exists("res://scripts/ui/char_create.gd"):
		start_game({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
		return
	var m := Control.new()
	m.set_script(load("res://scripts/ui/char_create.gd"))
	m.set("main", self)
	_swap(m)

func begin(char_data: Dictionary) -> void:
	## A new game from the creation screen: the opening slides first (scripts/ui/intro.gd), then the first map.
	if skip_intro or not ResourceLoader.exists("res://scripts/ui/intro.gd"):
		start_game(char_data)
		return
	var m := Control.new()
	m.set_script(load("res://scripts/ui/intro.gd"))
	m.set("main", self)
	m.set("char_data", char_data)
	_swap(m)

func start_game(char_data: Dictionary) -> void:
	G.reset()
	G.state["player"] = G.new_player(char_data)
	var start: Dictionary = DB.read_json("res://data/start.json", {})
	for f in start.get("rep", {}): G.state["rep"][f] = int(start["rep"][f])
	G.state["world"]["x"] = float(start.get("world", [600, 500])[0]); G.state["world"]["y"] = float(start.get("world", [600, 500])[1])
	for loc in start.get("known", []): G.state["world"]["known"][loc] = true
	var gs := GameScreen.new()
	gs.main = self
	_swap(gs)
	game = gs
	await gs.enter_map(start.get("map", "eisenheim"), start.get("spawn", "default"))
	G.run(start.get("do", []))

func load_slot(slot: String) -> bool:
	if not G.load_game(slot): return false
	var gs := GameScreen.new()
	gs.main = self
	_swap(gs)
	game = gs
	await gs.enter_map(G.state["map"], "_saved")
	G.say("Game loaded.")
	return true

func show_ending(id: String) -> void:
	var m := Control.new()
	m.set_script(load("res://scripts/ui/ending.gd"))
	m.set("main", self)
	m.set("ending_id", id)
	_swap(m)
