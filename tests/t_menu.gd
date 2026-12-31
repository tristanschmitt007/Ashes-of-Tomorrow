extends Node
## Title screen: rows without and with a save game, keys, mouse position of the rows, CONTINUE goes away with the last save.
var main
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c: bad += 1; print("FAIL ", what)

func _labels() -> Array:
	return main.screen._rows.map(func(r): return r["b"].text)

func _key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e)
	for i in 3: await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	for s in G.list_saves(): G.delete_save(s["slot"])
	main.show_menu()
	await get_tree().create_timer(0.2).timeout
	var m = main.screen
	ok(_labels() == ["NEW GAME", "LOAD GAME", "SETTINGS", "QUIT"], "rows without a save: %s" % str(_labels()))
	ok(m._rows[1]["b"].disabled, "LOAD GAME is dead without a save")
	ok(m._sel == 0, "NEW GAME is chosen first")
	await _key(KEY_DOWN)
	ok(m._sel == 2, "the down key steps over LOAD GAME (got %d)" % m._sel)
	await _key(KEY_ENTER)
	ok(m._saves != null, "Enter opens the settings")
	await _key(KEY_DOWN)
	ok(m._sel == 2, "keys do nothing in the menu while a window is open")
	m.close_window()
	await get_tree().process_frame
	ok(main.screen == m, "closing the settings keeps the menu")
	for sz in [Vector2(1600, 900), Vector2(2100, 900), Vector2(1440, 900), Vector2(1200, 900), Vector2(3200, 900)]:
		m.set_anchors_preset(Control.PRESET_TOP_LEFT)
		m.size = sz
		m._fit()
		for r in m._rows:
			var g: Rect2 = r["b"].get_global_rect()
			ok(Rect2(Vector2.ZERO, sz).encloses(g), "%s is outside of a %s window: %s" % [r["b"].text, sz, g])
	await main.start_game({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	if main.game.window != null: main.game.close_window()
	ok(G.save_game("quicksave"), "the game can be saved")
	main.show_menu()
	await get_tree().create_timer(0.2).timeout
	ok(_labels()[0] == "CONTINUE" and main.screen._sel == 0, "CONTINUE comes first with a save")
	ok(not main.screen._rows[2]["b"].disabled, "LOAD GAME works with a save")
	main.screen._show_saves()
	for s in G.list_saves(): G.delete_save(s["slot"])
	main.screen.close_window()
	for i in 4: await get_tree().process_frame
	ok(not _labels().has("CONTINUE"), "CONTINUE is gone after the last save was deleted")
	print("MENU OK" if bad == 0 else "MENU BROKEN %d" % bad)
	get_tree().quit()
