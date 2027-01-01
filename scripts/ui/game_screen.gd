class_name GameScreen
extends Node
## The in-game screen: the current map, the HUD and the window stack.
## Windows are scripts in res://scripts/ui/windows/<name>.gd extending Control with `func open(gs, arg)`.

var map: MapView
var hud: Hud
var main
var _hud_layer: CanvasLayer
var _win_layer: CanvasLayer
var window: Control = null
var window_name := ""
var _fade: ColorRect
var hints: Hints      # one-time tutorial hints, on their own layer above the windows
const AUTOSAVE_SECS := 300.0      # besides the autosave on entering a place: one every five minutes of walking about
var _auto_t := 0.0

func _ready() -> void:
	_hud_layer = CanvasLayer.new(); _hud_layer.layer = 10; add_child(_hud_layer)
	hud = Hud.new(); hud.gs = self
	_hud_layer.add_child(hud)
	_win_layer = CanvasLayer.new(); _win_layer.layer = 20; add_child(_win_layer)
	var hl := CanvasLayer.new(); hl.layer = 25; add_child(hl)
	hints = Hints.new(); hints.gs = self
	hl.add_child(hints)
	var fl := CanvasLayer.new(); fl.layer = 30; add_child(fl)
	_fade = ColorRect.new(); _fade.color = Color(0, 0, 0, 1); _fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(_fade)
	G.request.connect(_on_request)

func _process(dt: float) -> void:
	## Timed autosave. The clock only runs while the player is walking about (no window, no dialogue, no fight), so
	## the save never lands in the middle of something, and it starts again whenever a map is entered or loaded.
	if map == null or map.player == null or window != null or map.in_combat: return
	_auto_t += dt
	if _auto_t < AUTOSAVE_SECS: return
	_auto_t = 0.0
	if G.can_save() == "" and G.save_game("autosave", "", true): G.say("Autosave.", "dim")

func enter_map(map_id: String, spawn := "default") -> void:
	if map_id.contains("_in"): load("res://scripts/systems/shore.gd").ensure_inside(map_id)      # into a wreck on a beach, for the first time
	if map_id.begins_with("s_") and not G.state["maps"].get(map_id, {}).has("def"):      # up out of the drains into a town one has never walked into
		var Sites = load("res://scripts/systems/sites.gd")
		Sites.prepare(Sites.loc_of(map_id))
	_auto_t = 0.0
	close_window()
	if map != null:
		map.store_state()
		map.queue_free()
		map = null
		await get_tree().process_frame
	_fade.modulate.a = 1.0
	map = MapView.new()
	add_child(map)
	move_child(map, 0)
	map.load_map(map_id, spawn)
	hud.bind(map)
	var d: Dictionary = map.def
	if not d.is_empty(): hud.banner(d.get("name", map_id), DB.regions.get(d.get("region", ""), {}).get("name", ""))
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.7)
	if spawn != "_saved": G.autosave_soon(map_id)      # autosave after entering a map (not after loading a save)

func open_window(name: String, arg = null) -> void:
	if window != null:
		var same := window_name == name
		close_window()
		if same and arg == null: return
	var path := "res://scripts/ui/windows/%s.gd" % name
	if not ResourceLoader.exists(path):
		G.say("[%s is not available in this build yet]" % name.capitalize(), "dim")
		return
	var scr: Script = load(path)
	window = Control.new()
	window.set_script(scr)
	window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	window.theme = UI.theme
	window_name = name
	_win_layer.add_child(window)
	if map: map.paused = true
	Audio.sfx("ui_open")
	window.call("open", self, arg)

func close_window() -> void:
	if window != null:
		if window.has_method("on_close"): window.call("on_close")
		window.queue_free()
		window = null
		window_name = ""
		Audio.sfx("ui_close", 0.0, -4.0)
	if map: map.paused = false

func _on_request(what: String, arg) -> void:
	match what:
		"map": enter_map(arg["map"], arg.get("spawn", "default"))
		"dialogue": open_window("dialogue", arg)
		"barter": open_window("barter", arg)
		"loot": open_window("loot", arg)
		"text": open_window("text", arg)
		"window": open_window(String(arg))
		"worldmap":
			if map: map.store_state()
			open_window("worldmap", null)
		"level_up": hud.notify_level()
		"mutation_offer": open_window("mutation_offer", arg)
		"player_dead": _dead()
		"ending": main.show_ending(String(arg))

func _dead() -> void:
	await get_tree().create_timer(1.6).timeout
	open_window("death", null)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo: return
	var k: int = ev.keycode
	if window != null:
		if k == KEY_ESCAPE and not ["death", "dialogue", "mutation_offer"].has(window_name):
			close_window()
			get_viewport().set_input_as_handled()
		return
	if map == null or map.player == null: return
	match k:
		KEY_ESCAPE: open_window("pause")
		KEY_I: open_window("inventory")
		KEY_C: open_window("character")
		KEY_M: open_window("mutations")
		KEY_J: open_window("journal")
		KEY_P: open_window("companions")
		KEY_K: open_window("crafting")
		KEY_TAB: open_window("automap")
		KEY_SPACE, KEY_ENTER:
			if map.in_combat: map.combat.end_turn()
		KEY_R: map.combat.player_reload()
		KEY_B: hud.toggle_attack()
		KEY_CTRL:
			if not map.in_combat: map.toggle_sneak()
		KEY_E:
			if map.ext.has("freemove"): map.ext["freemove"].use_near()
		KEY_L, KEY_F:
			if map.ext.has("flashlight"): map.ext["flashlight"].toggle()
		KEY_X:
			G.swap_weapons(G.player); map.player.rebuild()
		KEY_V, KEY_Q: hud.focus_hover()
		KEY_N:
			map.combat.nonlethal = not map.combat.nonlethal
			G.say("Non-lethal attacks: %s (melee and unarmed only)." % ("ON" if map.combat.nonlethal else "OFF"))
		KEY_HOME: map.cam_free = false
		KEY_F5:
			if not map.in_combat: G.save_game("quicksave")
			else: G.say("You cannot save during combat.", "bad")
		KEY_F9:
			if G.list_saves().size() > 0: main.load_slot("quicksave")
		KEY_F12:
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute("user://screenshots")
			img.save_png("user://screenshots/shot_%d.png" % int(Time.get_unix_time_from_system()))
			G.say("Screenshot saved.")
