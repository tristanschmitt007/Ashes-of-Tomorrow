extends Node
## Intro and tutorial hints test: the opening slides between character creation and the first map, and the
## one-time hints of scripts/systems/hints.gd.
##   timeout 120 ~/tools/godot --headless --path . -- --test=t_intro
## Optional pictures (needs a display): --shots=/tmp/intro
## Prints INTRO OK only when every check passed.
var main
var fails := 0
var checks := 0

const CH := {"name": "Rieke Amsel", "background": "hunter", "tags": ["rifles", "survival", "medicine"]}

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL  ", what)
	elif _arg("v", "0") == "1":
		print("  ok    ", what)

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _wait(cond: Callable, secs := 8.0) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return cond.call()

func _shot(name: String) -> void:
	if _arg("shots") == "": return
	await _frames(2)
	await RenderingServer.frame_post_draw
	var path := "%s_%s.png" % [_arg("shots"), name]
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _ready() -> void:
	await get_tree().process_frame
	var keep_hints = G.settings.get("hints", true)
	G.settings["hints"] = true
	_data()
	await _intro()
	await _hints()
	G.settings["hints"] = keep_hints
	if fails == 0: print("INTRO OK (%d checks)" % checks)
	else: print("INTRO FAILED: %d of %d checks" % [fails, checks])
	get_tree().quit(1 if fails > 0 else 0)

# ---------------------------------------------------------------- data
func _data() -> void:
	print("-- data")
	var def: Dictionary = DB.read_json("res://data/intro.json", {})
	var slides: Array = def.get("slides", [])
	ok(slides.size() >= 5, "the intro has at least five slides (%d)" % slides.size())
	for i in slides.size():
		var s: Dictionary = slides[i]
		ok(String(s.get("head", "")) != "" and String(s.get("text", "")).length() > 30, "slide %d has a heading and a text" % (i + 1))
		ok(DB.tex(String(s.get("image", ""))) != null, "slide %d has its picture %s" % [i + 1, s.get("image", "")])
	var hints: Dictionary = DB.read_json("res://data/hints.json", {})
	for id in Hints.ORDER:
		ok(hints.has(id), "hint %s is written" % id)
	for id in hints:
		ok(Hints.ORDER.has(id), "hint %s has a trigger" % id)
		ok(String(hints[id].get("title", "")) != "" and String(hints[id].get("text", "")).length() > 40 and String(hints[id]["text"]).length() <= 190, "hint %s has a title and a short text" % id)
	for w in Hints.IN_WINDOW.values():
		ok(ResourceLoader.exists("res://scripts/ui/windows/%s.gd" % w), "window %s of a window hint exists" % w)

# ---------------------------------------------------------------- intro
func _intro() -> void:
	print("-- intro")
	ok(main.skip_intro and Hints.muted, "test runs skip the intro and mute the hints")
	main.skip_intro = false
	main.begin(CH.duplicate(true))
	await _frames(3)
	var it = main.screen
	ok(it != null and it.has_method("advance") and main.game == null, "a new game opens the intro, not the map")
	if it == null or not it.has_method("advance"): return
	ok(it.slides.size() >= 5 and it.index == 0 and it.typing, "the first slide is being typed")
	await _shot("slide1")
	it.advance()
	ok(it.index == 0 and not it.typing and is_equal_approx(it._text.visible_ratio, 1.0), "the first click shows the whole text")
	it.advance()
	ok(it.index == 1 and it.typing, "the next click turns to slide two")
	var ev := InputEventKey.new()
	ev.keycode = KEY_SPACE; ev.pressed = true
	it._unhandled_key_input(ev)
	it._unhandled_key_input(ev)
	ok(it.index == 2, "Space works like a click")
	it.advance(); it.advance()
	ok(it.index == 3 and it._head.text.find("RIEKE AMSEL") >= 0 and it._head.text.find("BASIN HUNTER") >= 0, "the fourth slide names the character and the trade: %s" % it._head.text)
	await _frames(40)
	await _shot("slide4")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = true
	it._gui_input(mb)
	it._gui_input(mb)
	ok(it.index == 4, "a left click on the picture advances")
	ok(not it.done and not it.skip_button.disabled, "SKIP INTRO is offered until the end")
	it.skip_button.pressed.emit()
	ok(it.done, "SKIP INTRO ends the slides")
	var started := await _wait(func(): return main.game != null and main.game.map != null and main.game.map.player != null, 20.0)
	ok(started, "after the intro the game starts on the first map")
	if started:
		ok(String(G.player.get("name", "")) == "Rieke Amsel" and String(G.state["map"]) == "eisenheim", "with the character that was made, in Eisenheim")
	# the whole intro by clicks alone also ends in the game
	main.begin(CH.duplicate(true))
	await _frames(3)
	it = main.screen
	var n := 0
	while it != null and is_instance_valid(it) and it.has_method("advance") and not it.done and n < 40:
		it.advance(); n += 1
	ok(it.done and n == it.slides.size() * 2, "clicking through all slides ends the intro (%d clicks)" % n)
	started = await _wait(func(): return main.game != null and main.game.map != null and main.game.map.player != null, 20.0)
	ok(started, "and starts the game")
	main.skip_intro = true

# ---------------------------------------------------------------- hints
func _hints() -> void:
	print("-- hints")
	if main.game == null or main.game.map == null: ok(false, "no game to test hints in"); return
	var gs: GameScreen = main.game
	var h: Hints = gs.hints
	ok(h != null and not h.panel.visible and h.current == "", "muted: no hint on screen")
	await _frames(90)
	ok(h.current == "" and G.state["hints"].is_empty(), "muted hints stay away and nothing is marked as seen")
	Hints.muted = false
	gs.close_window()
	var got := await _wait(func(): return h.current == "move", 10.0)
	ok(got and h.panel.visible and h._text.text.find("Left click") >= 0 and h._text.text.find("W A S D") >= 0, "the first hint explains walking")
	ok(h.seen("move") and bool(G.state["hints"].get("move", false)), "a shown hint is remembered in the save state")
	await _frames(30)
	var pr: Rect2 = h.panel.get_global_rect()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	ok(pr.position.y > vs.y * 0.5 and pr.end.y <= vs.y - Hud.BAR_H and pr.position.x >= 0 and pr.end.x <= vs.x, "it sits above the console, inside the screen: %s" % str(pr))
	await _shot("hint_move")
	h.ok_button.pressed.emit()
	ok(h.current == "" and not h.panel.visible, "GOT IT closes the hint")
	got = await _wait(func(): return h.current == "interact", Hints.GAP + 6.0)
	ok(got, "after a pause the next hint follows: talking and using things")
	ok(not h.show_hint("move"), "a hint is never shown twice")
	h.dismiss()
	# triggers
	var p: Dictionary = G.player
	var w: Dictionary = h.wanted()
	ok(w.has("move") and not w.has("hurt") and not w.has("level") and not w.has("combat"), "nothing else is due at the start: %s" % str(w.keys()))
	var hp0 = p["hp"]
	p["hp"] = maxi(1, int(Rules.max_hp(p) * 0.4))
	ok(h.wanted().has("hurt"), "badly hurt: the wounds hint is due")
	p["hp"] = hp0
	p["unspent_skill"] = int(p.get("unspent_skill", 0)) + 3
	ok(h.wanted().has("level"), "points to spend: the level hint is due")
	p["unspent_skill"] = int(p["unspent_skill"]) - 3
	G.give("bandage", 1, true)
	ok(h.wanted().has("inventory"), "a new thing in the pack: the inventory hint is due")
	gs.open_window("worldmap")
	await _frames(3)
	ok(h.wanted().has("worldmap") and h.wanted().size() == 1, "on the world map only its own hint is due")
	h._gap = 0.0; h._poll = 0.0
	got = await _wait(func(): return h.current == "worldmap", 6.0)
	await _frames(20)
	pr = h.panel.get_global_rect()
	ok(got and pr.position.y < 20, "the world map hint sits in the strip above the window: %s" % str(pr))
	await _shot("hint_worldmap")
	gs.close_window()
	await _frames(5)
	ok(h.current == "", "a window hint leaves with its window")
	# the setting
	G.settings["hints"] = false
	h._gap = 0.0; h._poll = 0.0
	await _frames(60)
	ok(h.current == "" and not h.show_hint("combat") and not h.seen("combat"), "with the setting off no hint appears and none is used up")
	G.settings["hints"] = true
	ok(h.show_hint("combat") and h.current == "combat" and h._title.text.find("A FIGHT") >= 0, "with the setting on again the fight hint can show")
	h.dismiss()
	# save and load keep what was seen
	var seen_before: Array = G.state["hints"].keys()
	seen_before.sort()
	ok(G.save_game("t_intro", "hints", true), "the game saves with hint marks")
	G.state["hints"] = {}
	ok(G.load_game("t_intro"), "and loads again")
	var seen_after: Array = G.state.get("hints", {}).keys()
	seen_after.sort()
	ok(seen_after == seen_before and seen_after.size() == 4 and bool(G.state["hints"].get("move", false)), "the seen hints come back from the save: %s" % str(seen_after))
	Hints.muted = true
