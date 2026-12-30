extends Control
## Pause menu: resume, save, load, settings, help, main menu, quit.

var _gs
var _note: Label
var _btn := {}                      # name -> Button ("resume", "save", "load", "settings", "help", "menu", "quit")
var _armed := ""                    # "menu" or "quit" after the first click (second click confirms)

func open(gs, _arg) -> void:
	_gs = gs
	var w := UI.make_window("PAUSED", Vector2(440, 560), gs.close_window)
	add_child(w["root"])
	var v := UI.vbox(9)
	w["body"].add_child(v)
	_add(v, "resume", "RESUME", gs.close_window)
	_add(v, "save", "SAVE GAME", func(): gs.open_window("saveload", "save"))
	_add(v, "load", "LOAD GAME", func(): gs.open_window("saveload", "load"))
	_add(v, "settings", "SETTINGS", func(): gs.open_window("settings"))
	_add(v, "help", "HELP AND CONTROLS", func(): gs.open_window("help"))
	_add(v, "menu", "MAIN MENU", _leave.bind("menu"))
	_add(v, "quit", "QUIT GAME", _leave.bind("quit"))
	_note = UI.label("", 15, UI.AMBER)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(340, 44)
	v.add_child(_note)
	var why := G.can_save()
	if why != "":
		_btn["save"].disabled = true
		_btn["save"].tooltip_text = why
		_note.text = why

func _add(v: VBoxContainer, id: String, text: String, cb: Callable) -> void:
	var b := UI.button(text, cb)
	b.custom_minimum_size.y = 46
	v.add_child(b)
	_btn[id] = b

func _leave(what: String) -> void:
	## Leaving throws away everything since the last save, so the first click only arms the button.
	if _armed != what:
		_armed = what
		_btn["menu"].text = "MAIN MENU"
		_btn["quit"].text = "QUIT GAME"
		_btn[what].text = "CLICK AGAIN TO LEAVE"
		_note.text = "Everything since your last save will be lost."
		return
	if what == "menu": _gs.main.show_menu()
	else: get_tree().quit()
