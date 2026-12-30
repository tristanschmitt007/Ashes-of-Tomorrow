extends Node
## Combat smoke test: player versus the hounds north of Eisenheim.  godot -- --test=combat [--out=/tmp/combat] [--shots=1]
var main
var log: Array = []

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _shot(suffix: String) -> void:
	if _arg("shots", "1") != "1": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_arg("out", "/tmp/combat") + suffix + ".png")
	print("SHOT ", suffix)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 10 * 60
	G.logged.connect(func(t, _k): log.append(t))
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var m: MapView = gs.map
	m.set_weather("clear")
	m.player.teleport(m.free_hex_near(Vector2i(int(_arg("x", "37")), int(_arg("y", "8")))))
	m._update_cutaway(); m._center_cam(true)
	var c: Combat = m.combat
	await get_tree().create_timer(0.5).timeout
	var foes := []
	for a in m.actors:
		if a != m.player and a.hostile_now: foes.append(a)
	print("FOES ", foes.size())
	c.start(null, true)
	var guard := 0
	var shot_done := false
	while c.active and guard < 400:
		guard += 1
		if guard % 20 == 0: print("  .. guard=", guard, " round=", c.round_no, " cur=", (c.current.c.get("name", "?") if c.current else "-"), " pt=", c.player_turn, " busy=", c.busy, " ap=", m.player.c.get("ap"))
		await get_tree().create_timer(0.15).timeout
		if not c.active: break
		if c.player_turn and not c.busy:
			if not shot_done:
				shot_done = true
				gs.hud.toggle_attack()
				await _shot("_turn")
			var tgt: Actor = null
			var best := 999
			for a in c.enemies_of(m.player):
				var d := MapView.hex_dist(a.hex, m.player.hex)
				if d < best: best = d; tgt = a
			if tgt == null:
				c.end_turn(); continue
			var why := c.can_attack(m.player, tgt)
			var ap := int(m.player.c.get("ap", 0))
			if why == "" and ap >= c.attack_cost(m.player, false):
				c.player_attack(tgt, "torso")
			elif why.find("ammo") >= 0 or why.find("reload") >= 0 or why.find("empty") >= 0:
				if ap >= 2: c.player_reload()
				else: c.end_turn()
			else:
				c.end_turn()
	await _shot("_end")
	print("COMBAT active=", c.active, " rounds=", c.round_no, " guard=", guard, " hp=", G.player.get("hp"), " xp=", G.player.get("xp"))
	for l in log: print("  LOG ", l)
	get_tree().quit()
