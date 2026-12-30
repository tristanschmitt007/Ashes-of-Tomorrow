extends Node
## Boot test: main menu screenshot, then NEW GAME, then a second screenshot.  godot -- --test=menu --out=/tmp/menu
var main

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _shot(suffix: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("out", "/tmp/menu") + suffix + ".png")
	print("SHOT ", suffix, " ", img.get_size())

func _ready() -> void:
	await get_tree().process_frame
	main.show_menu()
	await get_tree().create_timer(1.0).timeout
	_shot("_menu")
	main.show_creation()
	await get_tree().create_timer(2.5).timeout
	_shot("_game")
	print("MENU TEST OK game=", main.game != null)
	get_tree().quit()
