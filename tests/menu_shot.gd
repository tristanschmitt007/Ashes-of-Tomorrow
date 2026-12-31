extends Node
## Pictures of the title screen without and with a save game.  godot -- --test=menu_shot --out=/tmp/menu
var main

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _shot(suffix: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_arg("out", "/tmp/menu") + suffix + ".png")
	print("SHOT ", suffix)

func _ready() -> void:
	await get_tree().process_frame
	for s in G.list_saves(): G.delete_save(s["slot"])
	main.show_menu()
	await get_tree().create_timer(2.0).timeout
	await _shot("_new")
	await main.start_game({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	await get_tree().create_timer(1.0).timeout
	if main.game.window != null: main.game.close_window()
	print("SAVED ", G.save_game("quicksave"))
	main.show_menu()
	await get_tree().create_timer(2.0).timeout
	await _shot("_save")
	for s in G.list_saves(): G.delete_save(s["slot"])
	print("MENU SHOT OK")
	get_tree().quit()
