extends Node
## What a hit leaves behind (scripts/world/ext/blood.gd), headless:  godot --headless --path . -- --test=t_blood
##  * Everybody in data/actors has a kind of blood that data/blood.json knows, or none; machines have oil.
##  * A hit sprays the way the shot went and leaves a spatter there; more for a shotgun and a critical hit, nothing for fire.
##  * Under the dead a pool grows. The wounded leave drops where they walk, soles leave prints after a pool.
##  * It dries, rain takes it in the open and not under a roof, it is saved with the map and never becomes too much.
##  * Setting: OFF shows and makes nothing, also not the painted stains; STRONG makes more. No rule changes with it.
const Blood = preload("res://scripts/world/ext/blood.gd")
var main
var fails := 0
var gs: GameScreen
var m: MapView
var b

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _field(id: String, props: Array = [], zones: Array = []) -> Dictionary:
	var rows: Array = []
	for y in 26: rows.append("c".repeat(36))
	return {"id": id, "name": "Test " + id, "w": 36, "h": 26, "outdoor": true, "safe": true, "ambient": [0.6, 0.6, 0.6],
		"floor": rows, "floor_key": {"c": "dirt"}, "walls": [], "wall_key": {"#": "concrete"}, "props": props, "actors": [],
		"exits": [], "zones": zones, "triggers": [], "spawns": {"default": [10, 12]}}

func _enter(id: String, def: Dictionary) -> void:
	if not def.is_empty(): G.state["maps"][id] = {"def": def}
	await gs.enter_map(id, "default")
	for i in 2: await get_tree().process_frame
	gs.close_window()
	m = gs.map
	b = m.ext["blood"]
	b.set_process(false)
	m.ext["daily"].set_process(false)
	m.set_weather("clear")

func _run(secs: float) -> void:
	for i in int(secs / 0.05): b._process(0.05)

func _foe(tpl: String, x: int, y: int) -> Actor:
	G.spawn(tpl, x, y)
	var a: Actor = m.actors[-1]
	a.hostile_now = false
	a.c["hp"] = 300
	return a

func _hit(a: Actor, dmg: int, w: Dictionary, crit := false) -> void:
	m.combat._apply_hit(m.player, a, {"dmg": dmg, "crit": crit, "status": ""}, "torso", w)

const GUN := {"name": "Gun", "dtype": "normal", "melee": false, "ammo": "ammo_9mm", "skill": "pistols", "sfx": "shot_pistol"}

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.settings["blood"] = 1
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	_test_data()
	await _test_hits()
	await _test_after()
	await _test_time()
	await _test_setting()
	G.settings.erase("blood")
	if fails == 0: print("BLOOD OK")
	else: print("BLOOD: %d checks FAILED" % fails)
	get_tree().quit()

func _test_data() -> void:
	print("whose it is")
	var kinds: Dictionary = Blood.data()["kinds"]
	var odd: Array = []
	var seen := {}
	for id in DB.actors:
		var a := Actor.new()
		a.c = {"tpl": id, "tags": DB.actors[id].get("tags", []), "sprite": DB.actors[id].get("sprite", ""), "flags": DB.actors[id].get("flags", [])}
		var k := Blood.kind_of(a)
		if k != "none" and not kinds.has(k): odd.append(id)
		if (a.c["tags"] as Array).has("robot") and k != "oil": odd.append(id)
		seen[k] = int(seen.get(k, 0)) + 1
		a.free()
	ok(odd.is_empty(), "everybody bleeds something known (%s) %s" % [seen, odd])
	ok(seen.get("green", 0) >= 5 and seen.get("oil", 0) >= 5 and seen.get("red", 0) >= 60, "mutants green, machines oil, people red")
	var tex := DB.tex("fx/blood.png")
	ok(tex != null and tex.get_width() == tex.get_height() * 2, "the pictures of the stains: 8 x 4 cells")
	ok(Blood.weapon_kind({"dtype": "fire"}) == "fire" and Blood.weapon_kind({"ammo": "ammo_shells"}) == "shotgun" and Blood.weapon_kind({"melee": true, "dtype": "blunt"}) == "blunt" \
		and Blood.weapon_kind({"melee": true, "dtype": "normal"}) == "blade" and Blood.weapon_kind(GUN) == "", "what it was done with")

func _test_hits() -> void:
	print("hits")
	await _enter("t_blood_a", _field("t_blood_a"))
	var a := _foe("raider_scav", 14, 12)
	var foot: Vector2 = MapView.s2w(a.position)
	_hit(a, 8, GUN)
	ok(b._air.size() >= 10, "drops fly (%d)" % b._air.size())
	var dir := (foot - MapView.s2w(m.player.position)).normalized()
	var way := Vector2.ZERO
	for q in b._air: way += Vector2(q[1].x, q[1].y)
	ok(way.normalized().dot(dir) > 0.85, "  the way the shot went (%.2f)" % way.normalized().dot(dir))
	_run(2.5)
	ok(b._air.is_empty(), "  and have fallen after two seconds")
	var sp: Array = b.stains.filter(func(s): return s["cell"] < 8)
	ok(sp.size() == 1 and (sp[0]["at"] - foot).dot(dir) > 0.2 and absf(angle_difference(sp[0]["rot"], dir.angle())) < 0.05, "the spatter lies behind the one who was hit")
	ok(sp[0]["grow"] == 1.0 and b.count("red") == b.stains.size(), "  red, and all of it there")
	b.clear_all()
	_hit(a, 30, {"dtype": "normal", "melee": false, "ammo": "ammo_shells"}, true)
	var many: int = b._air.size()
	_run(2.5)
	ok(b.count("", "gush") == 1 and many > 40, "a shotgun and a critical hit: far more (%d drops)" % many)
	b.clear_all()
	_hit(a, 9, {"dtype": "fire", "melee": false})
	_run(1.0)
	ok(b.stains.is_empty(), "fire: nothing")
	_hit(a, 6, {"dtype": "blunt", "melee": true, "skill": "unarmed"})
	_run(2.0)
	ok(b.count("", "burst") == 1 and b.count("", "spray") == 0, "a fist: a little to all sides")
	b.clear_all()
	var r := _foe("secbot_patrol", 12, 15)
	_hit(r, 14, GUN)
	ok(b._air.any(func(q): return q[6]) and b._air.any(func(q): return not q[6]), "a machine throws sparks and oil")
	_run(2.5)
	ok(b.count("oil") == b.stains.size() and b.count("oil") >= 1, "  oil on the ground")
	r.queue_free()
	m.actors.erase(r)
	for i in 700: b.drop(Vector2(5.0 + (i % 40) * 0.4, 5.0 + (i / 40) * 0.4), "red")
	ok(b.stains.size() == Blood.MAX and _tidy(), "never more than %d stains, each in one place" % Blood.MAX)
	ok(b._chunks.size() > 4 and b._chunks.keys().any(func(k): return k.z > 0), "  a second layer where the first is full (%d pieces)" % b._chunks.size())
	for i in 90: b._remove(b.stains[randi() % b.stains.size()])
	ok(b.stains.size() == Blood.MAX - 90 and _tidy(), "  and nothing stays behind when some go")
	b.clear_all()
	ok(b._chunks.is_empty() and b._spare.all(func(c): return _drawn(c) == 0), "  or all")
	b.splash(foot, dir, "red", 1.0)
	_run(0.1)
	var up: int = b._air.size()
	_run(0.4)
	var buf: PackedFloat32Array = b._drops["buf"]
	var full := 0
	for i in Blood.AIR_MAX: if buf[i * 12] != 0.0 or buf[i * 12 + 4] != 0.0: full += 1
	ok(up > b._air.size() and full == b._air.size() and b._drops["mm"].visible_instance_count == -1, "drops that have landed are gone from the buffer (%d of %d left), and its size never changes" % [full, up])
	_run(2.0)
	b.clear_all()

func _drawn(c: Dictionary) -> int:
	if DisplayServer.get_name() == "headless": return c["used"]      # (without a window a MultiMesh remembers nothing; tools/shot.sh out.png --test=t_blood looks at the real thing)
	var mm: MultiMesh = c["mm"]
	var n := 0
	for i in mm.instance_count: if mm.get_instance_transform_2d(i).x.length() > 0.0: n += 1
	return n

func _tidy() -> bool:
	## As many quads as stains, each stain at its own; always the same number of instances (the driver builds a shader for every new one).
	for c in b._chunks.values():
		var mm: MultiMesh = c["mm"]
		if c["list"].size() > Blood.ROOMY or _drawn(c) != c["list"].size() or mm.instance_count != Blood.ROOMY or mm.visible_instance_count != -1: return false
		for i in c["list"].size():
			var at: Vector2 = c["list"][i]["at"]
			if int(c["list"][i]["i"]) != i: return false
			if DisplayServer.get_name() != "headless" and mm.get_instance_transform_2d(i).origin.distance_to(MapView.w2s(at.x, at.y)) > 0.5: return false
	return true

func _test_after() -> void:
	print("the dead and the wounded")
	var a := _foe("raider_scav", 16, 8)
	var foot: Vector2 = MapView.s2w(a.position)
	m.combat.kill(a, m.player)
	_run(0.5)
	ok(b.count("red", "pool") == 1 and b.stains[-1]["grow"] == 0.0, "at first there is no pool yet")
	_run(5.0)
	var p: Dictionary = b.stains.filter(func(s): return s["big"])[0]
	var half: float = p["grow"]
	_run(16.0)
	ok(half > 0.2 and half < 0.95 and p["grow"] == 1.0, "it grows (%.2f after five seconds, then the whole)" % half)
	ok(p["at"].distance_to(foot) < 1.3 and p["at"].distance_to(Blood.middle(a)) < 0.3, "  under the body (%.2f m from its feet)" % p["at"].distance_to(foot))
	# --- soles
	var w: Actor = m.player
	w.position = MapView.w2s(p["at"].x, p["at"].y)
	w.moving = true
	b._walkers()
	for i in 40:
		w.position += MapView.w2s(0.12, 0.0)
		b._walkers()
	w.moving = false
	var prints: Array = b.stains.filter(func(s): return s["cell"] == 23)
	ok(prints.size() >= 8 and prints.size() <= 11 and prints[-1]["keep"] < prints[0]["keep"], "whoever walks through leaves prints that fade (%d)" % prints.size())
	w.teleport(Vector2i(10, 12))
	b.clear_all()
	# --- drops
	var c := _foe("traveller_m", 6, 18)
	c.c["hp"] = Rules.max_hp(c.c)
	for i in 80:
		c.position += MapView.w2s(0.12, 0.0)
		b._walkers()
	ok(b.stains.is_empty(), "somebody unhurt leaves nothing")
	G.status_add(c.c, "bleeding")
	for i in 80:
		c.position -= MapView.w2s(0.12, 0.0)
		b._walkers()
	ok(b.count("red") >= 6 and b.count("red") <= 20, "somebody who bleeds leaves a trail (%d drops on ten metres)" % b.count("red"))
	b.clear_all()

func _test_time() -> void:
	print("time, rain, saving")
	await _enter("t_blood_b", _field("t_blood_b", [], [{"id": "h", "x": 20, "y": 8, "w": 8, "h": 7, "name": "Hut", "roof": "t_house"}]))
	var sky = m.ext["sky"]
	b.pool(Vector2(10.5, 10.5), "red")
	b.drop(Vector2(12.5, 10.5), "red")
	b.pool(Vector2(23.5, 11.5), "green")
	_run(20.0)
	ok(b.stains.size() == 3 and sky.open_at(Vector2i(10, 10)) and not sky.open_at(Vector2i(23, 11)), "two stains outside, one under a roof")
	m.store_state()
	var kept: Array = G.state["maps"]["t_blood_b"].get("blood", [])
	ok(kept.size() == 3 and JSON.parse_string(JSON.stringify(kept)) is Array, "the map keeps them")
	await _enter("t_blood_b", {})
	ok(b.stains.size() == 3 and b.count("green", "pool") == 1 and b.stains[0]["grow"] == 1.0, "  and shows them again")
	G.state["time"] = float(G.state["time"]) + 600
	b._age(0.5)
	ok(b.stains.size() == 3 and b.stains[0]["keep"] > 0.7, "ten dry hours: dried, still there")
	m.set_weather("rain")
	G.state["time"] = float(G.state["time"]) + 120
	b._age(0.5)
	ok(b.stains.size() == 1 and b.count("green") == 1, "two hours of rain wash away what lies in the open, not what lies under the roof")
	m.set_weather("clear")
	b._age(0.5)
	G.state["time"] = float(G.state["time"]) + 5 * 1440
	b._age(0.5)
	ok(b.stains.is_empty(), "after days nothing is left")
	m.store_state()
	ok(not G.state["maps"]["t_blood_b"].has("blood"), "  and nothing is stored")

func _test_setting() -> void:
	print("the setting")
	await _enter("t_blood_c", _field("t_blood_c", [{"id": "old", "prop": "blood_stain", "x": 6, "y": 6, "flat": true}]))
	var a := _foe("raider_scav", 14, 12)
	var hp := int(a.c["hp"])
	_hit(a, 9, GUN)
	_run(1.0)
	var n: int = b.stains.size()
	ok(n >= 1 and b._root.visible and m.props["old"]["node"].visible, "NORMAL: shown")
	var lost := hp - int(a.c["hp"])
	G.settings["blood"] = 0
	b._age(0.5)
	ok(not b._root.visible and not m.props["old"]["node"].visible, "OFF: hidden, the painted stain as well")
	hp = int(a.c["hp"])
	_hit(a, 9, GUN)
	m.combat.kill(a, m.player)
	_run(1.0)
	ok(b.stains.size() == n and b._air.is_empty(), "  and nothing new")
	ok(hp - 9 <= hp and lost >= 1, "  the hit counts the same")
	G.settings["blood"] = 2
	b._age(0.5)
	ok(b._root.visible and m.props["old"]["node"].visible, "STRONG: shown again")
	b.clear_all()
	var c := _foe("raider_scav", 14, 12)
	seed(5)
	_hit(c, 9, GUN)
	var strong: int = b._air.size()
	b.clear_all()
	G.settings["blood"] = 1
	_hit(c, 9, GUN)
	ok(strong > b._air.size() * 1.15, "  more than NORMAL (%d and %d drops)" % [strong, b._air.size()])
