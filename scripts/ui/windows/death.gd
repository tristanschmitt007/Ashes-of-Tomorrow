extends Control
## Game over.
func open(gs, _arg) -> void:
	var dim := ColorRect.new(); dim.color = Color(0.1, 0, 0, 0.72); dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(dim)
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	var v := UI.vbox(16); c.add_child(v)
	var t := UI.label("YOU ARE DEAD", 72, UI.RED, "stencil"); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	var s := UI.label("The wasteland keeps what it takes.", 22, UI.BRASS, "cond"); s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(s)
	v.add_child(UI.spacer(0, 20))
	var saves := G.list_saves()
	if saves.size() > 0:
		v.add_child(UI.button("LOAD LAST SAVE", func(): gs.main.load_slot(saves[0]["slot"]), 300))
	v.add_child(UI.button("MAIN MENU", func(): gs.main.show_menu(), 300))
	Audio.music("")
