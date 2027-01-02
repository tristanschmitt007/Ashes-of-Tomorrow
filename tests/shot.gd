extends Node
## Screenshot harness:  godot --path . -- --test=shot --map=eisenheim --at=31,27 --hour=5.5 [--day=4] [--wild=<region>:<seed>:<kind>:<template>*<n>,..] --zoom=1 --out=/tmp/shot.png [--near=<prop>[:dx,dy]] [--peace=1] [--site=<location id>] [--land=x,y] [--weather=rain] [--win=inventory] [--wait=1.5] [--nohud=1] [--hints=1] [--cam=x,y] [--sleep=<phase>:<0..1>]
var main

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func _lineup(m: MapView, spec: String) -> void:
	## --lineup="sprite:item:facing:column[:hand model];..."  figures standing still in rows of eight around the player,
	## each with an item in the hand, a facing (0-7) and a column of its sheet: to look at weapons in the hand.
	## "-" as item = nothing; "a+b" = several items (weapon, helmet, armour); "lamp" among them = flashlight in the left hand.
	var i := 0
	m.player.visible = false
	for e in spec.split(";"):
		var f := e.split(":")
		if f.size() < 4: continue
		var c: Dictionary = G.player.duplicate(true)
		c["id"] = "lineup%d" % i
		c["sprite"] = f[0]
		c["eq"] = {}
		c.erase("tint")
		var lamp := false
		if f[1] != "-":
			for iid in f[1].split("+"):
				if iid == "lamp":                         # "+lamp": a burning flashlight in the other hand
					lamp = true
					continue
				var it := G.make_item(iid, 1)
				c["eq"][G.slot_for(it)] = it
		var a := Actor.new()
		var row := i / 8
		var k := i % 8 - 4
		a.setup(m, c, m.player.hex + Vector2i(k + row * 3 - 1, -k + row * 3 - 1), {"face": int(f[2])})
		m._ysort.add_child(a)
		a._sync_hand(true)
		if f.size() > 4: a.show_hand(f[4])           # a fifth field puts that hand model into the hand (a bottle while drinking)
		if lamp: a.show_lamp(true)
		a._set_frame(int(f[3]))
		a.set_process(false)
		i += 1

func _film(m: MapView, f: PackedStringArray) -> void:
	## Writes one numbered picture a frame next to --out. The steps are: when, which of the actors with that sprite (p = the player), what.
	m.paused = false
	var who: Array = m.actors.filter(func(a): return f[2].split(",").has(String(a.c.get("sprite", ""))))      # one sprite or several, with commas
	who.sort_custom(func(a, b): return Vector2(a.hex - m.player.hex).length() < Vector2(b.hex - m.player.hex).length())      # the nearest is number 0
	var steps: Array = []
	for e in _arg("steps").split(";", false): steps.append(e.strip_edges().split(" ", false))
	var fps := int(f[1])
	if _arg("cam") != "":
		m.set_process(false)
		m.cam.position = m.w2s(float(_arg("cam").split(",")[0]), float(_arg("cam").split(",")[1]))
		m.cam.reset_smoothing()
	for i in int(float(f[0]) * fps):
		while not steps.is_empty() and i >= int(float(steps[0][0]) * fps):
			var q: PackedStringArray = steps.pop_front()
			var a: Actor = m.player if q[1] == "p" else who[int(q[1])]
			match q[2]:
				"listen": a._ear = 0.001
				"play": a.play(q[3])
				"strike": a.strike(DB.item(q[3]))      # the shot itself, with what the hands do after it
				"face": a.facing = int(q[3])
				"at": a.face_hex(m.player.hex if q[3] == "p" else who[int(q[3])].hex)
				"die": a.die()
				"walk":
					if q.size() > 4: a.speed = float(q[4])
					a.walk(m.find_path(a.hex, Vector2i(int(q[3].split(",")[0]), int(q[3].split(",")[1])), a))
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%04d.jpg" % [_arg("out"), i], 0.92)
	print("FILM ", int(float(f[0]) * fps), " pictures")

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _ready() -> void:
	await get_tree().process_frame
	Hints.muted = _arg("hints", "0") != "1"      # --hints=1: let the tutorial hints appear in the picture
	var ch := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}
	G.reset()
	G.state["player"] = G.new_player(ch)
	var hour := float(_arg("hour", "-1"))
	if hour >= 0: G.state["time"] = int(hour * 60) + 1440 * int(_arg("day", "0"))
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	var map_id := _arg("map", "eisenheim")
	if _arg("site") != "":                         # --site=<location id>[:<level below>]: a generated place
		var st := _arg("site").split(":")
		var Sites = load("res://scripts/systems/sites.gd")
		map_id = String(Sites.prepare(st[0])) if st.size() < 2 else String(Sites.ensure_level(st[0], int(st[1])))
	if _arg("level") != "":                        # --level=<n>: with --site, that underground level of the place; last = the deepest
		var lv = load("res://scripts/systems/sites.gd")
		for n in (lv.levels(_arg("site")) if _arg("level") == "last" else int(_arg("level"))): map_id = String(load("res://scripts/systems/sites.gd").ensure_level(_arg("site"), n + 1))
	if _arg("wild") != "":                         # --wild=<region>:<seed>[:<encounter kind>]: a wilderness map as the world map makes it
		var wf := _arg("wild").split(":")
		var wenc := {"id": "shot", "kind": wf[2] if wf.size() > 2 else "event", "title": "Wilderness", "danger": 1, "actors": []}
		if wf.size() > 3:                             # ...:<template>*<number>,..: who is there
			for q in wf[3].split(","): wenc["actors"].append([q.split("*")[0], int(q.split("*")[1]) if q.contains("*") else 1])
		map_id = String(load("res://scripts/systems/mapgen.gd").prepare(int(wf[1]) if wf.size() > 1 else 1, wf[0], wenc))
	if _arg("land") != "":                         # --land=<x>,<y>[:<seed>]: open country at a point of the world map, in the biome the map shows there
		var lf := _arg("land").split(":")
		var lp := Vector2(float(lf[0].split(",")[0]), float(lf[0].split(",")[1]))
		var Tr = load("res://scripts/systems/travel.gd")
		var lr: String = Tr.region_at(lp, DB.regions)
		var lenc := {"id": "shot", "kind": "event", "title": "Wilderness", "danger": 1, "actors": []}
		if Tr.own_biome(lp, DB.regions[lr]) != "": lenc["biome"] = Tr.own_biome(lp, DB.regions[lr])
		map_id = String(load("res://scripts/systems/mapgen.gd").prepare(int(lf[1]) if lf.size() > 1 else 1, lr, lenc))
	if _arg("shore") != "":                        # --shore=<x>,<y>: the beach at a point of the world map
		map_id = String(load("res://scripts/systems/shore.gd").prepare(Vector2(float(_arg("shore").split(",")[0]), float(_arg("shore").split(",")[1]))))
	if _arg("low") != "": G.settings["tex_quality"] = 0      # --low=1: with the texture detail of a weaker card (not saved)
	if _arg("pre") != "": G.run(_arg("pre").split(";"))      # --pre="set_flag('x');..": what has happened before the map is entered
	await gs.enter_map(map_id, _arg("spawn", "default"))
	var m: MapView = gs.map
	m.paused = _arg("live", "0") == "0"
	if _arg("peace", "0") == "1" and m.ext.has("boss"): m.ext["boss"].set_process(false)      # no boss walks up, speaks or attacks either
	if _arg("list") != "":                                # --list=t_,w_rock: prints where lakes and props with such names are
		print("LIST lakes ", (m.def.get("lakes", []) as Array).map(func(l): return [l["id"], int(l["x"]), int(l["y"])]))
		var found := {}
		for pid in m.props:
			var nm := String(m.props[pid]["def"].get("prop", ""))
			for pre in _arg("list").split(","):
				if nm.begins_with(pre): found.get_or_add(nm, []).append([int(m.props[pid]["def"]["x"]), int(m.props[pid]["def"]["y"])])
		for nm in found: print("LIST ", nm, " ", (found[nm] as Array).slice(0, 8))
	if _arg("at") != "":
		var p := _arg("at").split(",")
		m.player.teleport(m.free_hex_near(Vector2i(int(p[0]), int(p[1]))))
		m._update_cutaway()
		m._center_cam(true)
	if _arg("peace", "0") == "1":                         # --peace=1: nobody starts a fight while the picture is taken
		for a in m.actors:
			a.hostile_now = false
			a.aware = false
	if _arg("near") != "":                                 # --near=<prop>[:dx,dy]: the player stands beside the first object of that kind
		var nf := _arg("near").split(":")
		for pid in m.props:
			var nd: Dictionary = m.props[pid]["def"]
			if String(nd.get("prop", "")) != nf[0]: continue
			var off := Vector2i(int(nf[1].split(",")[0]), int(nf[1].split(",")[1])) if nf.size() > 1 else Vector2i(1, 1)
			m.player.teleport(m.free_hex_near(Vector2i(int(nd["x"]), int(nd["y"])) + off))
			for c in m.actors:
				if c.c.get("companion", false): c.teleport(m.free_hex_near(m.player.hex))
			m._update_cutaway()
			m._center_cam(true)
			break
	if _arg("who") != "":                                  # --who=<actor id>[:dx,dy]: the player stands beside that person or animal
		var wq := _arg("who").split(":")
		for a in m.actors:
			if String(a.c.get("id", "")) != wq[0] and String(a.c.get("tpl", "")) != wq[0]: continue
			m.player.teleport(m.free_hex_near(a.hex + (Vector2i(int(wq[1].split(",")[0]), int(wq[1].split(",")[1])) if wq.size() > 1 else Vector2i(1, 2))))
			m._update_cutaway()
			m._center_cam(true)
			break
	if _arg("by") != "" and m.props.has(_arg("by")):      # --by=<prop id>: the player stands beside that object
		var bd: Dictionary = m.props[_arg("by")]["def"]
		m.player.teleport(m.free_hex_near(Vector2i(int(bd["x"]) + 1, int(bd["y"]) + 1)))
		m._update_cutaway()
		m._center_cam(true)
	if _arg("lurk") != "":                                 # --lurk=<steps>[:<den>][:up]: the player stands so far from the den of a lurker; "up": it has climbed out already
		var lq := _arg("lurk").split(":")
		var le = m.ext["lurk"]
		le.settle()
		if le._shore != "" and le.dens.is_empty(): for i in 80: if le.dens.is_empty(): le._from_the_sea()
		if le.dens.is_empty():                         # no den on this map: put one there
			var lr := RandomNumberGenerator.new()
			lr.seed = int(_arg("lurkseed", "3"))
			le._choose(le.banks(), lr, le._folk(), int(_arg("lurkn", "2")), String(le.KIND.get(String(m.def.get("biome", "")), "lake_lurker")))
		print("DENS ", le.dens.map(func(d): return [d["at"], d["tpl"], d["n"]]), " banks ", le.banks().size())
		if not le.dens.is_empty():
			var ld: Dictionary = le.dens[clampi(int(lq[1]) if lq.size() > 1 else 0, 0, le.dens.size() - 1)]
			var inland: Vector2 = Vector2(ld["at"] - ld["wet"]).normalized() * float(lq[0])
			m.player.teleport(m.free_hex_near(ld["at"] + Vector2i(inland.round())))
			m.player.face_to(ld["at"])
			m._center_cam(true)
			if lq.has("up"):
				le.set_process(false)
				for i in 24: le.tick(0.2)
	if _arg("alone", "0") == "1":                         # --alone=1: nobody else is there (no fight starts over a window)
		for a in m.actors.duplicate():
			if a != m.player and not a.c.get("companion", false): G.remove_actor(a.id)
	for pid in _arg("use").split(",", false):             # --use=<prop id>[,<prop id>...]: these are used, one after the other
		gs.close_window()
		if m.props.has(pid): m.interact(m.props[pid])
	if _arg("weather") != "":
		m.set_weather(_arg("weather"))
		if _arg("fresh", "0") == "0": m.ext["sky"].settle()      # after hours of it; --fresh=1: it has only just begun
	if _arg("bolt") != "":                           # --bolt=x,y: a bolt that stands there
		var bp := _arg("bolt").split(",")
		m.ext["sky"].hold_bolt(MapView.w2s(float(bp[0]), float(bp[1])) - Vector2(0, float(bp[2]) if bp.size() > 2 else 0.0))
	if _arg("flash") != "": m.ext["sky"].show_flash = float(_arg("flash"))      # --flash=0..1: held in the light of a flash of lightning
	if _arg("bright") != "":                         # --bright=0..1: a dark place lit evenly, to look at how it is built
		m.def["ambient"] = [float(_arg("bright")), float(_arg("bright")), float(_arg("bright"))]
		m._update_ambient(true)
	if _arg("zoom") != "": m.cam.zoom = Vector2.ONE * float(_arg("zoom"))
	if _arg("roofs") == "0":                         # --roofs=0: every house open, to look at a whole town with its rooms
		for z in m.zones:
			if z["roof"]: z["roof"].visible = false
		if m.ext.has("shells"):
			var sh = m.ext["shells"]
			sh.set_process(false)
			for s in sh._sh:
				sh._show(s, true)
				s["a"] = 0.0
				sh._alpha(s)
	if _arg("keep", "0") == "0": gs.close_window()
	if _arg("do") != "": G.run(_arg("do").split(";"))
	if _arg("turn") != "":                           # --turn=<sprite>:<face>;...  everybody with that figure looks that way
		for tw in _arg("turn").split(";"):
			for a in m.actors:
				if String(a.c.get("sprite", "")) == tw.split(":")[0]: a.facing = int(tw.split(":")[1])
	if _arg("hand") != "":                           # --hand=<item id>[,<item id>...]: the player equips these (weapon, helmet, armour)
		G.player["attrs"]["STR"] = 10                   # strong enough for anything that is shown
		for id in _arg("hand").split(","):
			var it := G.make_item(id, 1)
			G.add_item(G.player, it)
			var sl := G.slot_for(it)
			if G.player["eq"].get(sl) is Dictionary: G.unequip(G.player, sl)
			G.equip(G.player, it, sl)
		m.player.rebuild()
		m.player._sync_hand(true)
		if _arg("face") != "": m.player.facing = int(_arg("face"))
		m.player._set_frame(int(_arg("col", "0")))
		if _arg("col") != "": m.player.set_process(false)
	if _arg("ges") != "":                            # --ges=<actor id>:<what>[:<which of its pictures>[:<hand model>]];..  somebody does something with the hands (Actor.GESTURES)
		m.ext["trade"].set_process(false)
		for gw in _arg("ges").split(";"):
			var gg := gw.split(":")
			var ga = m.actor_by_id(gg[0])
			if ga == null: print("SHOT nobody called ", gg[0]); continue
			var gc: Dictionary = m.ext["trade"].counter_of(ga)
			ga.gesture(gg[1], float(gc.get("edge", 0.0)) if Actor.ON_TOP.has(gg[1]) else 0.0, float(gc.get("front", 0.0)), gg[3] if gg.size() > 3 else "")
			ga._t = (float(gg[2]) if gg.size() > 2 else 0.0) / float(ga._ges[2]) + 0.01
			ga._process(0.0)
			ga.set_process(false)
	if _arg("lamp", "0") == "1":                     # --lamp=1: the player carries a burning flashlight (--face=0..7 turns the figure)
		if G.count_item(G.player, "flashlight") == 0: G.add_item(G.player, G.make_item("flashlight", 1))
		G.state["lamp_on"] = true
		if _arg("face") != "": m.player.facing = int(_arg("face"))
		m.ext["flashlight"]._sync(true)
	if _arg("wake") != "":                           # --wake=x,y,dx,dy: what swims in a sewer is seen there, on its way in that direction
		var wk := _arg("wake").split(",")
		m.ext["sewer"].set_process(false)
		m.ext["sewer"].show_at(Vector2(float(wk[0]), float(wk[1])), Vector2(float(wk[2]), float(wk[3])))
	if _arg("lineup") != "": _lineup(m, _arg("lineup"))
	if _arg("birds") != "" and m.ext.has("critters"):      # --birds=1 (as in the game) or --birds=crow:x:y:n:ground|seat|ring[:seconds];...  [--birdsecs=3] how long they have been about; [--birdup=x:y] what scares them, 1 second before the picture
		var cr = m.ext["critters"]
		cr.ambient = true
		if _arg("birds") == "1": cr.populate()
		else:
			for e in _arg("birds").split(";"):
				var q := e.split(":")
				var at := Vector2i(int(q[1]), int(q[2]))      # with a + or - in front: counted from the player
				if q[1][0] in "+-": at.x += m.player.hex.x
				if q[2][0] in "+-": at.y += m.player.hex.y
				var fl: Dictionary = cr.spawn_flock(q[0], at, int(q[3]), q[4])
				cr._wake(fl)
		for f in cr.flocks: print("BIRDS ", f["kind"], " ", f["at"], " ", f["n"], " ", f["how"])
		m._center_cam(true)
		m.cam.reset_smoothing()
		for i in 3: await get_tree().process_frame
		m.stream.refresh(true)
		var was: bool = m.paused
		m.paused = false
		for i in int(float(_arg("birdsecs", "3")) * 20.0): cr._process(0.05)
		if _arg("birdup") != "":
			cr.scare(Vector2i(int(_arg("birdup").split(":")[0]), int(_arg("birdup").split(":")[1])), 30)
			for i in int(float(_arg("upsecs", "1.0")) * 20.0): cr._process(0.05)
		print("BIRDS cam ", m.cam.get_screen_center_position(), " view ", m.stream.view_rect())
		for f in cr.flocks: if f["awake"]: print("BIRDS ", f["kind"], " ", f["at"], " ", (f["birds"] as Array).map(func(b): return "%s %.1f,%.1f,%.1f" % [b.mode, b.p.x, b.p.y, b.z]))
		m.paused = was
		cr.set_process(_arg("film") != "")      # the birds hold still until the picture is taken; in a film they live
	if _arg("small") != "" and m.ext.has("small"):      # --small=1 (as in the game) or --small="hare:+3:-1:low:2[:phase];..." kind:x:y:what it does:facing; [--smallsecs=3]
		var sm = m.ext["small"]
		m._center_cam(true)
		m.cam.reset_smoothing()
		for i in 3: await get_tree().process_frame
		m.stream.refresh(true)
		if _arg("small") == "1": sm.populate()
		else:
			for e in _arg("small").split(";"):
				var q := e.split(":")
				var at := Vector2(float(q[1]), float(q[2]))      # with a + or - in front: counted from the player
				if q[1][0] in "+-": at.x += m.player.hex.x
				if q[2][0] in "+-": at.y += m.player.hex.y
				var an = sm.spawn(q[0], Vector2i(at), true)
				an.p = at + Vector2(0.5, 0.5)
				an.mode = q[3]
				an.face = int(q[4])
				an.ph = float(q[5]) if q.size() > 5 else 0.0
				an.pose = int(an.ph * 4.0) if q.size() > 5 else 0
				sm._make(an)
			if _arg("smallsecs") == "": sm.set_process(false)      # they hold still until the picture is taken
		var was2: bool = m.paused
		m.paused = false
		if _arg("small") == "1" or _arg("smallsecs") != "": for i in int(float(_arg("smallsecs", "3")) * 20.0): sm._process(0.05)
		m.paused = was2
		for an in sm.animals: print("SMALL ", an.kind, " ", an.p.snappedf(0.1), " ", an.mode, " ", "seen" if an.node != null else "far")
		sm.set_process(false)
	if _arg("tiny") != "" and m.ext.has("tiny"):        # --tiny=1: moths, bats and fish as in the game; --tiny=bat: and a bat in the picture
		var tn = m.ext["tiny"]
		tn.start()
		m._center_cam(true)
		m.cam.reset_smoothing()
		for i in 3: await get_tree().process_frame
		tn.tick()
		if _arg("tiny") == "bat": for i in 3: tn.send_bat()
		tn.set_process(false)
		var was3: bool = m.paused
		m.paused = false
		for i in int(float(_arg("tinysecs", "2")) * 30.0): tn._process(1.0 / 30.0)
		m.paused = was3
		tn._air.visible = true
		tn._air.queue_redraw()
		print("TINY lamps ", tn.moths.size(), " bats ", tn.bats.size(), " shoals ", tn.shoals.size(), " at ", tn.shoals.slice(0, 6).map(func(q): return q["c"]))
	var fm = m.ext.get("freemove")
	if fm != null and _arg("aim") != "":            # --aim=x,y: the right button is held with the cursor on that hex
		var ah := _arg("aim").split(",")
		var ahx := Vector2i(int(ah[0]), int(ah[1]))
		var tgt = m.actor_at(ahx)
		fm.test_mouse = (tgt.position + Vector2(0, -52)) if tgt != null else MapView.hex_pos(ahx)
		m.hover_actor = tgt
		fm.aim_press()
	if fm != null and _arg("keys") != "":           # --keys=x,y: W A S D are held (right - left, down - up) until the picture is taken
		var kk := _arg("keys").split(",")
		fm.test_keys = Vector2(float(kk[0]), float(kk[1]))
	if _arg("caravan") != "":      # --caravan=<trader id>:<meet|raid|ambush|camp|fight|road>: a travelling trader's card, roadside camp or fight; road = put the cart on the road (--leg=n)
		var cv := _arg("caravan").split(":")
		var car = load("res://scripts/systems/caravans.gd")
		var mode := String(cv[1]) if cv.size() > 1 else "meet"
		if mode == "road":
			car.debug_place(cv[0], int(_arg("leg", "0")), "road")
		else:
			DB.encounters = {}
			gs.open_window("worldmap")
			gs.window.show_caravan(cv[0], "raid" if mode == "fight" else ("meet" if mode == "camp" else mode))
			if mode == "camp" or mode == "fight":
				gs.window.choose(0)
				await get_tree().create_timer(0.8).timeout
				m = gs.map
				var folk: Array = m.ext["caravans"].people(cv[0])
				if _arg("near", "1") == "1" and not folk.is_empty(): m.player.teleport(m.free_hex_near(folk[0].hex + Vector2i(2, 3)))
				m._update_cutaway()
				m._center_cam(true)
				if _arg("zoom") != "": m.cam.zoom = Vector2.ONE * float(_arg("zoom"))
				m.paused = _arg("live", "0") == "0" and mode == "camp"
	if _arg("win") != "": gs.open_window(_arg("win"))
	if _arg("look") != "": gs.open_window("worldmap", {"show": _arg("look"), "back": ["journal", "quests"]})      # --look=<location id>: the map as the journal opens it
	if _arg("mapview") != "" and gs.window_name == "worldmap":      # --win=worldmap --mapview=<x>,<y>,<zoom>: look at a part of the world map, the pointer in the middle
		await get_tree().process_frame
		var mv := _arg("mapview").split(",")
		var wm = gs.window
		wm._follow = false
		wm._zoom = maxf(float(mv[2]), wm._min_zoom())
		wm._off = wm._mapc.size * 0.5 - Vector2(float(mv[0]), float(mv[1])) * wm._zoom
		wm._clamp_off()
		if mv.size() > 3: wm._mouse = wm._w2s(Vector2(float(mv[0]), float(mv[1])))
	if _arg("sleep") != "":            # --sleep=<phase>:<0..1>: a night in the open (ext/sleep.gd), stopped there
		var sp := _arg("sleep").split(":")
		var sl = m.ext["sleep"]
		gs.open_window("rest")
		gs.window.lie_down()
		sl.set_process(false)
		for i in 4000:
			if sl.phase == sp[0] and sl._t >= float(sl.T.get(sp[0], 1.0)) * float(sp[1]): break
			if sl.phase == "walk": m.player._process(0.03)
			for c in m.actors:
				if c.c.get("companion", false): c._process(0.03)
			if i % 13 == 0 and m.ext.has("daily"): m.ext["daily"]._process(0.4)
			sl._process(0.03)
		for i in 3: m._process(0.1)
		m._center_cam(true)
		if _arg("nohud", "0") == "1" and gs.window != null and gs.window.has_method("night_dark"): gs.window.night_dark(0.0, "")      # the camp itself, without the dark over it
		if m.ext.has("daily"):
			for c in m.ext["daily"]._party: print("PARTY ", c.id, " ", c.hex, " ", c.rest, " ", c.moving, " ", m.ext["daily"]._party[c]["spot"]["hex"])
	if _arg("hurt") != "":             # --hurt=<template>:<hits>:<damage>[:dead][:<seconds>];..: people the player has just hit (ext/blood.gd)
		RenderingServer.render_loop_enabled = false      # nobody sees these frames; drawn again for the last half second (particles and shader TIME need that)
		var hi := 0
		for hq in _arg("hurt").split(";"):
			var hf := hq.split(":")
			var spot: Vector2i = m.free_hex_near(m.player.hex + [Vector2i(3, 1), Vector2i(1, 3), Vector2i(4, -2), Vector2i(-2, 4), Vector2i(4, 4), Vector2i(-3, 0)][hi % 6])
			hi += 1
			G.spawn(hf[0], spot.x, spot.y)
			await get_tree().process_frame
			var v: Actor = m.actors[-1]
			v.hostile_now = false
			v.c["hp"] = 400
			var hw := Rules.weapon(m.player.c)
			for i in int(hf[1]):
				m.combat._apply_hit(m.player, v, {"dmg": int(hf[2]), "crit": i % 3 == 2, "status": ""}, ["torso", "head", "legs"][i % 3], hw)
				await _wait(0.12)
			if hf.has("dead"): m.combat.kill(v, m.player)
		if _arg("air") != "":                          # --air=<seconds>: stop the drops of the last hit so long after it
			var bl = m.ext["blood"]
			bl.set_process(false)
			for k in int(float(_arg("air")) / 0.02): bl._process(0.02)
		var hold := float(_arg("hold", "2"))       # --hold=<seconds>: how long ago the last hit was
		await _wait(maxf(0.0, hold - 0.5))
		RenderingServer.render_loop_enabled = true
		await _wait(minf(0.5, hold))
	if _arg("nohud", "0") == "1":      # a clean picture of the world (intro slides, key art): no console, no quest markers
		gs.hud.visible = false
		var qm = m.ext.get("questmarks")
		if qm != null and qm.get("_layer") != null: qm._layer.visible = false
	if _arg("film") != "":             # --film=<seconds>:<frames a second>:<sprite>  --steps="0.5 0 listen;2 0 walk 84,12 2.4;5 1 play melee;6 0 face 3;7 0 die": a film (tools/film.sh)
		await _film(m, _arg("film").split(":"))
		get_tree().quit()
		return
	# No GPU on the build machine: draw nothing while waiting, then a few real frames for the picture.
	# The wait is a real-time timer, so no --fixed-fps is needed; remove this switch if the game ever gets GPU particles.
	RenderingServer.render_loop_enabled = false
	await get_tree().create_timer(float(_arg("wait", "1.6"))).timeout
	if _arg("nohud", "0") == "1":      # nobody is talking in a clean picture either
		for l in m.fx.get_children(): if l is Label: l.visible = false
	if _arg("cam") != "":              # --cam=x,y: look at this place, wherever the player stands; --cam=@<actor id or template>[:metres up]: at that one
		m.set_process(false)
		if _arg("cam").begins_with("@"):
			var cw := _arg("cam").substr(1).split(":")
			for a in m.actors:
				if cw[0] in [String(a.c.get("id", "")), String(a.c.get("tpl", ""))]: m.cam.position = a.position - Vector2(0, 58.8 * (float(cw[1]) if cw.size() > 1 else 1.0))
		else: m.cam.position = m.w2s(float(_arg("cam").split(",")[0]), float(_arg("cam").split(",")[1]))
		m.cam.reset_smoothing()
	RenderingServer.render_loop_enabled = true
	for i in 4: await RenderingServer.frame_post_draw
	if _arg("dbg", "0") == "1": print("AMB ", m._modulate.color, " dl=", m.daylight(), " lights=", m.lights.size(), " vis=", m._modulate.visible, " intree=", m._modulate.is_inside_tree())
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("out", "/tmp/shot.png"))
	print("SHOT ", _arg("out", "/tmp/shot.png"), " ", img.get_size())
	get_tree().quit()
