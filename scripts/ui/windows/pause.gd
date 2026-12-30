extends Control
## Pause menu.
func open(gs, _arg) -> void:
	var w := UI.make_window("PAUSED", Vector2(420, 420), gs.close_window)
	add_child(w["root"])
	var v := UI.vbox(10)
	w["body"].add_child(v)
	v.add_child(UI.button("RESUME", gs.close_window))
	var sv := UI.button("SAVE GAME", func(): gs.open_window("saveload", "save"))
	sv.disabled = gs.map != null and gs.map.in_combat
	v.add_child(sv)
	v.add_child(UI.button("LOAD GAME", func(): gs.open_window("saveload", "load")))
	v.add_child(UI.button("SETTINGS", func(): gs.open_window("settings")))
	v.add_child(UI.button("HELP AND CONTROLS", func(): gs.open_window("help")))
	v.add_child(UI.button("QUIT TO MAIN MENU", func(): gs.main.show_menu()))
