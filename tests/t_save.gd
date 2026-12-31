extends Node
## Save / load round trip, tolerant loading, settings, the slot window, pause and help.
##   timeout 240 ~/tools/godot --headless --path . -- --test=t_save            -> prints SAVE OK when everything passed
## Screenshots of the windows (needs a display, see tools/shot.sh for the xvfb line):
##   ... --rendering-driver opengl3 --resolution 1600x900 -- --test=t_save --shot=save,confirm,load,menuload,pause,settings,help,rules --out=/tmp/a04/w
var main
var fails: Array = []
var log: Array = []
var _n := 0

const SLOT := "t_a04_test"
const OLD := "t_a04_old"
const BAD := "t_a04_bad"
const SET := "user://t_a04_settings.json"
const CHAR := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	_n += 1
	if cond: print("  ok    ", what)
	else:
		fails.append(what)
		print("  FAIL  ", what)

func _frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func _diff(a, b, path: String, out: Array) -> void:
	## Deep comparison; numbers by value, but an int that comes back as a float is reported.
	if out.size() > 12: return
	if a is Dictionary and b is Dictionary:
		for k in a:
			if not b.has(k): out.append("%s/%s lost" % [path, k])
			else: _diff(a[k], b[k], "%s/%s" % [path, k], out)
		for k in b:
			if not a.has(k): out.append("%s/%s appeared" % [path, k])
	elif a is Array and b is Array:
		if a.size() != b.size(): out.append("%s size %d -> %d" % [path, a.size(), b.size()])
		else:
			for i in a.size(): _diff(a[i], b[i], "%s[%d]" % [path, i], out)
	elif (a is int or a is float) and (b is int or b is float):
		if not is_equal_approx(float(a), float(b)): out.append("%s %s -> %s" % [path, a, b])
		elif a is int and b is float and not (path.ends_with("/x") or path.ends_with("/y")): out.append("%s int became float" % path)
	elif typeof(a) != typeof(b) or a != b: out.append("%s %s -> %s" % [path, a, b])

func _not_json(v, path: String, out: Array) -> void:
	if v is Dictionary:
		for k in v:
			if not (k is String): out.append("%s key %s is not a string" % [path, k])
			_not_json(v[k], "%s/%s" % [path, k], out)
	elif v is Array:
		for i in v.size(): _not_json(v[i], "%s[%d]" % [path, i], out)
	elif not (v == null or v is bool or v is int or v is float or v is String): out.append("%s is %s" % [path, type_string(typeof(v))])

func _prop_where(m: MapView, f: Callable) -> Dictionary:
	for pid in m.props:
		if f.call(m.props[pid]["def"]): return m.props[pid]
	return {}

func _tile(p: Dictionary) -> Vector2i: return Vector2i(int(p["def"]["x"]), int(p["def"]["y"]))

func _write(path: String, txt: String) -> void:
	DirAccess.make_dir_recursive_absolute(G.SAVE_DIR)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()

func _backup(slot: String) -> Array:
	var out: Array = []
	for p in [G.save_path(slot), G.meta_path(slot)]:
		out.append([p, FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else null])
	return out

func _restore(b: Array) -> void:
	for e in b:
		if e[1] == null:
			if FileAccess.file_exists(e[0]): DirAccess.remove_absolute(e[0])
		else: _write(e[0], e[1])

func _key(gs: GameScreen, code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	gs._unhandled_key_input(ev)

func _new_game() -> GameScreen:
	G.reset()
	G.state["player"] = G.new_player(CHAR)
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	return gs

func _ready() -> void:
	await get_tree().process_frame
	G.logged.connect(func(t, _k): log.append(t))
	if _arg("shot") != "":
		await _shots()
		get_tree().quit()
		return
	var keep: Dictionary = G.settings.duplicate(true)
	for s in [SLOT, OLD, BAD]: G.delete_save(s)
	# a script error aborts a part silently, so every part has to report that it reached its end
	ok(await _t_roundtrip() == true, "part 1 (round trip) ran to its end")
	ok(await _t_old_saves() == true, "part 2 (old saves) ran to its end")
	ok(await _t_kept_saves() == true, "part 2b (saves of earlier versions) ran to its end")
	ok(await _t_windows() == true, "part 3 (windows) ran to its end")
	ok(_t_settings(keep) == true, "part 4 (settings) ran to its end")
	ok(await _t_settings_window(keep) == true, "part 5 (settings window) ran to its end")
	G.settings = keep
	G.apply_settings()
	for s in [SLOT, OLD, BAD]: G.delete_save(s)
	if FileAccess.file_exists(SET): DirAccess.remove_absolute(SET)
	var left: Array = []
	for f in DirAccess.get_files_at(G.SAVE_DIR):
		if f.begins_with("t_a04"): left.append(f)
	ok(left.is_empty() and not FileAccess.file_exists(SET), "test files cleaned up %s" % str(left))
	print("%d checks, %d failed" % [_n, fails.size()])
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty(): print("SAVE OK")
	get_tree().quit()

# ---------------------------------------------------------------- 1. round trip
func _t_roundtrip():
	print("== round trip")
	var t0 := int(Time.get_unix_time_from_system())
	var gs: GameScreen = await _new_game()
	var gid := gs.get_instance_id()
	var m: MapView = gs.map
	await get_tree().create_timer(0.7).timeout
	var am := G.save_info("autosave")
	ok(log.has("Autosave.") and int(am.get("unix", 0)) >= t0 and am.get("map_id", "") == "eisenheim", "autosave written after entering the map")
	ok(G.state.has("play") and G.play_seconds() >= 0, "play time is counted")
	# --- timed autosave: only while walking about
	gs.close_window()
	var n0: int = log.count("Autosave.")
	gs._auto_t = GameScreen.AUTOSAVE_SECS - 0.05
	await get_tree().create_timer(0.4).timeout
	ok(log.count("Autosave.") == n0 + 1 and gs._auto_t < 5.0, "a timed autosave is written after %d s of walking about" % int(GameScreen.AUTOSAVE_SECS))
	gs.open_window("inventory")
	gs._auto_t = GameScreen.AUTOSAVE_SECS - 0.05
	await get_tree().create_timer(0.4).timeout
	ok(log.count("Autosave.") == n0 + 1, "the autosave clock stands still while a window is open")
	gs.close_window()
	gs._auto_t = 0.0
	# --- change the world
	m.set_weather("rain")
	m.player.teleport(m.free_hex_near(Vector2i(22, 27)))
	var foot := _prop_where(m, func(pd): return pd.has("container") and pd.get("name", "") == "Your footlocker")
	if foot.is_empty(): foot = _prop_where(m, func(pd): return pd.has("container") and int(pd["container"].get("lock", 0)) == 0)
	m._open_container(foot)
	ok(gs.window_name == "loot", "container opens the loot window")
	var cinv: Array = foot["def"]["container"]["inv"]
	var stacks := cinv.size()
	gs.window.call("_take_all")
	ok(stacks > 0 and cinv.is_empty() and gs.window == null, "container emptied into the pack (%d stacks)" % stacks)
	var shut := _prop_where(m, func(pd): return pd.has("door") and not pd["door"].get("open", false))
	G.unlock(shut["id"])
	m._use_door(shut)
	ok(shut["def"]["door"].get("open", false) and not m.is_blocked(_tile(shut)), "locked door %s unlocked and opened" % shut["id"])
	var opened := _prop_where(m, func(pd): return pd.has("door") and pd["door"].get("open", false) and pd["id"] != shut["id"])
	m._use_door(opened)
	ok(not opened["def"]["door"].get("open", false), "open door %s closed" % opened["id"])
	G.quest_set("main_silence", 20)
	G.set_flag("t_flag"); G.set_flag("t_text", "03:17"); G.add_num("t_num", 3); G.set_flag("t_frac", 2.5)
	G.rep_add("directorate", 7); G.karma_add(-3); G.note("Test note"); G.discover("kreuzweg")
	G.state["world"]["x"] = 470.5
	G.give("medkit", 2)
	G.pass_time(135)
	G.hurt(7)
	G.kill("hound1")
	G.remove_actor("hound2")
	G.add_companion("mara_voss")
	m.toggle_sneak()
	await _frames(2)
	# --- save
	ok(G.can_save() == "", "saving is allowed outside combat")
	ok(G.save_game(SLOT, "Round trip"), "save_game writes the slot")
	var before: Dictionary = G.state.duplicate(true)
	var hex0: Vector2i = m.player.hex
	var bad: Array = []
	_not_json(before, "state", bad)
	ok(bad.is_empty(), "state holds only JSON values %s" % str(bad.slice(0, 6)))
	var info := G.save_info(SLOT)
	ok(info.get("name") == "Kessler" and info.get("map") == "Eisenheim" and info.get("label") == "Round trip" and info.get("time") == G.time_text()
		and int(info.get("level", 0)) == 1 and int(info.get("version", -1)) == G.VERSION and info.has("play") and String(info.get("real", "")).length() >= 16, "slot info: %s" % str(info))
	var listed := false
	for s in G.list_saves():
		if s["slot"] == SLOT and s["meta"].get("label") == "Round trip": listed = true
	ok(listed, "list_saves shows the slot")
	ok(int(JSON.parse_string(FileAccess.get_file_as_string(G.save_path(SLOT))).get("version", -1)) == G.VERSION, "save file carries the version")
	print("     save file: %d bytes" % FileAccess.get_file_as_string(G.save_path(SLOT)).length())
	# --- no saving during combat
	m.combat.active = true
	var said := log.size()
	ok(G.can_save() != "" and not G.save_game(SLOT, "in combat") and G.save_info(SLOT).get("label") == "Round trip" and log.size() == said + 1 and String(log.back()).find("combat") >= 0,
		"saving during combat is refused with the reason: %s" % str(log.back()))
	m.combat.active = false
	# --- pure state round trip
	G.reset()
	ok(G.player.is_empty() and G.state["flags"].is_empty(), "reset clears the state")
	ok(G.load_game(SLOT), "load_game reads the slot")
	var d: Array = []
	_diff(before, G.state, "state", d)
	ok(d.is_empty(), "state identical after load %s" % str(d))
	ok(G.player["hp"] is int and G.state["time"] is int and G.player["attrs"]["STR"] is int and G.player["inv"][0]["n"] is int, "counters come back as integers")
	# --- the way the game does it
	G.reset()
	var res = await main.load_slot(SLOT)
	await _frames(3)
	var gs2: GameScreen = main.game
	var m2: MapView = gs2.map
	ok(res == true and gs2.get_instance_id() != gid and m2 != null and G.mapview == m2 and m2.id == "eisenheim", "main.load_slot builds a new game screen on the saved map")
	ok(m2.player.hex == hex0, "player position %s (saved %s)" % [m2.player.hex, hex0])
	ok(G.player["name"] == "Kessler" and int(G.player["hp"]) == int(before["player"]["hp"]) and int(G.player["hp"]) < Rules.max_hp(G.player), "player health %d" % int(G.player["hp"]))
	ok(int(G.state["time"]) == int(before["time"]) and G.time_text() == info["time"], "game time %s" % G.time_text())
	ok(G.quest("main_silence") == 20 and G.state["quests"]["main_silence"]["log"].size() == before["quests"]["main_silence"]["log"].size(), "quest stage and log")
	ok(G.flag("t_flag") == true and G.flag("t_text") == "03:17" and G.num("t_num") == 3.0 and G.num("t_frac") == 2.5 and G.flag("gone_hound2") == true, "flags")
	ok(G.rep("directorate") == 7 and G.karma() == -3 and G.state["notes"].size() == 1 and G.state["world"]["known"].has("kreuzweg") and is_equal_approx(G.state["world"]["x"], 470.5), "reputation, karma, notes, world map")
	ok(G.count_item(G.player, "medkit") >= 2 and G.count_item(G.player, "coin") == G.count_item(before["player"], "coin") and int(G.state["uid"]) == int(before["uid"]), "inventory and item id counter")
	var foot2: Dictionary = m2.props[foot["id"]]
	ok(foot2["def"]["container"].get("inv") is Array and foot2["def"]["container"]["inv"].is_empty(), "emptied container is still empty")
	m2._open_container(foot2)
	ok(gs2.window_name == "loot" and foot2["def"]["container"]["inv"].is_empty(), "opening it again does not refill it")
	gs2.close_window()
	var shut2: Dictionary = m2.props[shut["id"]]
	ok(shut2["def"]["door"].get("open", false) and not m2.is_blocked(_tile(shut2)) and not m2.is_opaque(_tile(shut2)), "opened door is still open and passable")
	var opened2: Dictionary = m2.props[opened["id"]]
	ok(not opened2["def"]["door"].get("open", false) and m2.is_opaque(_tile(opened2)), "closed door is still closed")
	var h1 = m2.actor_by_id("hound1")
	ok(h1 != null and h1.dead and m2.actor_by_id("hound2") == null and m2.actor_by_id("hound3") != null and not m2.actor_by_id("hound3").dead, "killed actor stays dead, removed actor stays away, the third lives")
	var comp = null
	var dupes := 0
	for a in m2.actors:
		if a.c.get("companion", false): comp = a
		elif a.c.get("tpl", "") == "mara_voss": dupes += 1
	var cd: Array = []
	_diff(before["companions"], G.state["companions"], "companions", cd)
	ok(G.companion("mara_voss") and G.companions() == 1 and cd.is_empty(), "companion is in the party with the same data %s" % str(cd))
	ok(comp != null and dupes == 0 and is_same(comp.c, G.state["companions"][0]) and MapView.hex_dist(comp.hex, m2.player.hex) <= 3, "companion stands next to the player, no second copy on the map")
	ok(m2.weather == "rain", "weather")
	ok(m2.player.sneaking and G.player["statuses"].has("sneaking"), "sneaking")
	ok(log.has("Game loaded."), "log says: Game loaded.")
	# --- F5 / F9
	var qb := _backup("quicksave")
	var hp := int(G.player["hp"])
	var tm := int(G.state["time"])
	_key(gs2, KEY_F5)
	ok(G.save_info("quicksave").get("time", "") == G.time_text() and int(G.save_info("quicksave").get("unix", 0)) >= t0, "F5 writes the quicksave")
	G.hurt(3)
	G.pass_time(600)
	m2.player.teleport(m2.free_hex_near(Vector2i(30, 30)))
	gid = gs2.get_instance_id()
	_key(gs2, KEY_F9)
	await _frames(3)
	var gs3: GameScreen = main.game
	ok(gs3.get_instance_id() != gid and int(G.player["hp"]) == hp and int(G.state["time"]) == tm and gs3.map.player.hex == hex0, "F9 loads the quicksave")
	m2 = gs3.map
	m2.combat.active = true
	said = log.size()
	_key(gs3, KEY_F5)
	ok(log.size() == said + 1 and String(log.back()).find("combat") >= 0, "F5 in combat: %s" % str(log.back()))
	m2.combat.active = false
	_restore(qb)
	return true

# ---------------------------------------------------------------- 2. old, incomplete and broken saves
func _t_old_saves():
	print("== old saves")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(G.save_path(SLOT)))
	for k in ["version", "meta", "stats", "lore", "bestiary", "hostile", "sim", "notes", "karma", "uid", "play", "weather", "spawn", "rep"]: raw.erase(k)
	for k in ["fuel", "visited", "vehicle"]: raw["world"].erase(k)
	for k in ["fatigue", "hunger", "statuses", "unspent_perk", "perks", "muts", "traits", "rad", "hair", "skill_pts"]: raw["player"].erase(k)
	raw["player"]["attrs"].erase("WIL")
	raw["player"]["inv"].append({"id": "t_a04_no_such_item", "n": 2})
	raw["player"]["eq"]["head"] = {"id": "t_a04_no_such_hat", "n": 1}
	for k in ["statuses", "loyalty", "perks", "skills", "inv"]: raw["companions"][0].erase(k)
	raw["companions"].append("not a companion")
	raw["flags"] = "wrong kind"
	raw["future_key"] = {"a": 1}
	_write(G.save_path(OLD), JSON.stringify(raw))
	var info := G.save_info(OLD)
	ok(info.get("name") == "Kessler" and String(info.get("time", "")).begins_with("Day ") and info.get("map") == "eisenheim", "slot info of a save without meta: %s" % str(info))
	G.reset()
	var res = await main.load_slot(OLD)
	await get_tree().create_timer(0.5).timeout
	ok(res == true and main.game.map != null and main.game.map.player != null, "a save with missing keys loads and enters the map")
	ok(G.state["stats"].get("kills", -1) == 0 and G.state["stats"].has("quests") and G.state["notes"] is Array and G.state["rep"] is Dictionary and int(G.state["karma"]) == 0, "missing top-level keys get defaults")
	ok(G.state["world"].has("fuel") and G.state["world"]["visited"] is Dictionary and G.state["world"]["known"].has("kreuzweg"), "missing keys inside `world` get defaults, the rest is kept")
	ok(G.state["flags"] is Dictionary and G.state["flags"].is_empty(), "a value of the wrong kind is replaced by the default")
	ok(G.player.has("fatigue") and G.player["statuses"] is Dictionary and G.player["perks"] is Dictionary and int(G.player["attrs"]["WIL"]) == 5 and G.player["skill_pts"] is Dictionary, "missing player keys get defaults")
	ok(G.count_item(G.player, "t_a04_no_such_item") == 0 and not G.player["eq"].has("head") and G.count_item(G.player, "medkit") >= 2, "items that no longer exist are dropped, the others kept")
	ok(G.companions() == 1 and G.state["companions"][0]["statuses"] is Dictionary and G.state["companions"][0].has("loyalty") and G.state["companions"][0]["inv"] is Array, "companion defaults, junk entry dropped")
	ok(G.state.has("future_key") and int(G.state["version"]) == G.VERSION, "unknown keys are kept, version is stamped")
	G.pass_time(90); G.add_xp(5); G.karma_add(1); G.note("x"); G.lore("t_a04_lore"); G.set_hostile("t_a04_team"); G.rads(5); G.rep_add("archive", 1)
	G.state["stats"]["kills"] += 1; G.state["stats"]["quests"] += 1
	G.add_status("hungry")
	await _frames(3)
	ok(G.save_game(OLD, "resaved") and G.save_info(OLD).get("label") == "resaved", "the old game can be played on and saved again")
	# the map of the save no longer exists
	raw["map"] = "t_a04_gone_map"
	raw["maps"]["t_a04_gone_map"] = {"visited": true}
	_write(G.save_path(BAD), JSON.stringify(raw))
	G.reset()
	ok(G.load_game(BAD) and G.state["map"] == "eisenheim" and not G.state.has("pos"), "a save on a map that no longer exists falls back to the start map")
	# broken file
	_write(G.save_path(BAD), "{ \"player\": {\"name\": \"Kess")
	if FileAccess.file_exists(G.meta_path(BAD)): DirAccess.remove_absolute(G.meta_path(BAD))
	G.reset()
	G.state["player"] = {"name": "Untouched"}
	var r = main.load_slot(BAD)
	var in_list := false
	for s in G.list_saves():
		if s["slot"] == BAD: in_list = true
	ok(not G.load_game(BAD) and r is bool and r == false and G.save_info(BAD).is_empty() and not in_list and G.player.get("name") == "Untouched", "a damaged file is refused and leaves the running state alone")
	G.reset()
	await main.load_slot(SLOT)
	await _frames(3)
	return true

# ---------------------------------------------------------------- 2b. saves as earlier versions wrote them
func _t_kept_saves():
	## tests/saves/<day>_<what>.json: real files of versions that people have played. They are never rewritten: a change that
	## makes one of them fail breaks somebody's game. "camp" stands beside a trader's cart in the wilderness, "town" in Eisenheim
	## on the tile where the manhole came later.
	print("== saves of earlier versions")
	var dir := "res://tests/saves/"
	var files: Array = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"): files.append(f)
	ok(files.size() >= 2, "there are saves of earlier versions to try (%d)" % files.size())
	for f in files:
		var txt := FileAccess.get_file_as_string(dir + f)
		var raw: Dictionary = JSON.parse_string(txt)
		_write(G.save_path(OLD), txt)
		G.reset()
		var res = await main.load_slot(OLD)
		await get_tree().create_timer(0.4).timeout
		var m: MapView = main.game.map if main.game != null else null
		ok(res == true and m != null and m.player != null and m.id == String(raw["map"]), "%s: loads and stands on its map" % f)
		if m == null or m.player == null: continue
		var want := Vector2i(int(raw["pos"][0]), int(raw["pos"][1]))
		ok(maxi(absi(m.player.hex.x - want.x), absi(m.player.hex.y - want.y)) <= 1 and m.blocked[m.ti(m.player.hex)] == 0, "%s: at the saved place, on free ground (%s, saved %s)" % [f, m.player.hex, want])
		var ways := 0
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if m.inside(m.player.hex + o) and m.blocked[m.ti(m.player.hex + o)] == 0: ways += 1
		ok(ways > 0, "%s: and can walk away" % f)
		ok(m.w >= 250 and m.h >= 250 and (m.def.get("exits", []) as Array).size() > 0, "%s: the place has its wide land now (%d x %d)" % [f, m.w, m.h])
		var way_out := false
		for e in m.def["exits"]:
			var mid := Vector2i(int(e["x"]) + int(e.get("w", 1)) / 2, int(e["y"]) + int(e.get("h", 1)) / 2)
			if not m.find_path(m.player.hex, m.free_hex_near(mid)).is_empty(): way_out = true
		ok(way_out, "%s: and a way out" % f)
		var rm: Dictionary = raw["maps"].get(raw["map"], {})
		if rm.has("seen"):
			var cr: Array = m.def["core"]
			var old := Marshalls.base64_to_raw(String(rm["seen"])).decompress(int(cr[2]) * int(cr[3]), FileAccess.COMPRESSION_DEFLATE)
			var gone := 0
			for i in old.size():
				if old[i] == 1 and m.seen_tiles[(i / int(cr[2])) * m.w + i % int(cr[2])] == 0: gone += 1
			ok(old.count(1) > 0 and gone == 0, "%s: what was seen stays seen (%d tiles, %d lost)" % [f, old.count(1), gone])
		var lost: Array = []
		for it in raw["player"]["inv"]:
			if G.count_item(G.player, String(it["id"])) < int(it.get("n", 1)): lost.append(it["id"])
		ok(lost.is_empty() and G.player["name"] == raw["player"]["name"] and int(G.state["time"]) >= int(raw["time"]) and G.flag("met_mara") == raw["flags"].get("met_mara", false), "%s: name, time, flags and things are kept %s" % [f, str(lost)])
		var doubles := {}
		for a in m.actors: doubles[a.id] = int(doubles.get(a.id, 0)) + 1
		ok(doubles.values().max() == 1, "%s: nobody is there twice" % f)
		G.pass_time(30)
		await _frames(3)
		ok(G.save_game(OLD, "resaved"), "%s: can be played on and saved" % f)
	G.reset()
	await main.load_slot(SLOT)
	await _frames(3)
	return true

# ---------------------------------------------------------------- 3. windows
func _t_windows():
	print("== windows")
	var gs: GameScreen = main.game
	var hex0: Vector2i = gs.map.player.hex
	# pause menu
	gs.open_window("pause")
	var p = gs.window
	var names: Array = ["resume", "save", "load", "settings", "help", "menu", "quit"]
	var all := true
	for n in names:
		if not p._btn.has(n): all = false
	ok(all and not p._btn["save"].disabled, "pause menu has RESUME, SAVE, LOAD, SETTINGS, HELP, MAIN MENU, QUIT")
	for pair in [["help", "help"], ["settings", "settings"], ["save", "saveload"], ["load", "saveload"]]:
		gs.close_window()
		gs.open_window("pause")
		gs.window._btn[pair[0]].pressed.emit()
		ok(gs.window_name == pair[1] and gs.window != null and gs.window.has_method("open") and gs.map.paused, "pause -> %s opens %s" % [pair[0], pair[1]])
		if pair[0] == "save": ok(gs.window._mode == "save", "pause -> save opens the save list")
		if pair[0] == "load": ok(gs.window._mode == "load", "pause -> load opens the load list")
		if pair[0] == "help":
			var t1: String = gs.window._text.get_parsed_text()
			gs.window._tabs["rules"].pressed.emit()
			var t2: String = gs.window._text.get_parsed_text()
			ok(t1.find("F5") >= 0 and t1.find("Left click") >= 0 and t2.find("action points") >= 0 and t2.find("FOCUS") >= 0 and t2.find("SNEAKING") >= 0 and t2.find("SAVING") >= 0, "help shows the controls and the rules primer")
	gs.close_window()
	gs.open_window("pause")
	gs.window._btn["resume"].pressed.emit()
	ok(gs.window == null and not gs.map.paused, "pause -> resume closes the menu")
	gs.map.combat.active = true
	gs.open_window("pause")
	ok(gs.window._btn["save"].disabled and gs.window._note.text.find("combat") >= 0, "pause menu in combat: save is disabled and says why")
	gs.open_window("saveload", "save")
	var w = gs.window
	ok(w._mode == "save" and w._blocked.find("combat") >= 0 and w._name == null and not w._btn.has("save:slot01") and not w._btn.has("save:quicksave"), "save window in combat offers no saving and says why")
	gs.close_window()
	gs.map.combat.active = false
	# save window
	gs.open_window("saveload", "save")
	w = gs.window
	var rows: int = w._rows.get_child_count()
	var man := 0
	for i in 12:
		if w._btn.has("save:slot%02d" % (i + 1)): man += 1
	ok(rows >= 15 and man == 12 and w._btn.has("save:quicksave") and not w._btn.has("save:autosave"), "save window: quicksave, autosave (not writable by hand), 12 manual slots, %d rows" % rows)
	ok(w._btn.has("save:" + SLOT) and w._btn["save:" + SLOT].text == "OVERWRITE" and w._btn.has("delete:" + SLOT), "a used slot offers OVERWRITE and DELETE")
	w._name.text = "Named by the test"
	w._btn["save:" + SLOT].pressed.emit()
	ok(w._ask != null and G.save_info(SLOT).get("label") == "Round trip", "overwriting asks first")
	w._no.pressed.emit()
	ok(w._ask == null and G.save_info(SLOT).get("label") == "Round trip", "CANCEL keeps the old save")
	w._btn["save:" + SLOT].pressed.emit()
	w._yes.pressed.emit()
	ok(w._ask == null and G.save_info(SLOT).get("label") == "Named by the test", "confirmed overwrite saves under the typed name")
	var free := ""
	for i in range(12, 0, -1):
		if G.save_info("slot%02d" % i).is_empty():
			free = "slot%02d" % i
			break
	if free == "": print("     (all manual slots are in use here: saving into an empty slot was not tested)")
	else:
		w._name.text = ""
		w._btn["save:" + free].pressed.emit()
		var fi := G.save_info(free)
		ok(w._ask == null and fi.get("label", "") == "Eisenheim, " + G.time_text() and w._btn["save:" + free].text == "OVERWRITE", "empty %s is written without a question, default name '%s'" % [free, fi.get("label", "")])
		w._btn["delete:" + free].pressed.emit()
		ok(w._ask != null and not G.save_info(free).is_empty(), "deleting asks first")
		w._yes.pressed.emit()
		ok(G.save_info(free).is_empty() and not FileAccess.file_exists(G.meta_path(free)) and not w._btn.has("delete:" + free), "confirmed delete removes the save")
	# load window inside the game
	gs.open_window("saveload", "load")
	w = gs.window
	ok(w._mode == "load" and w._btn.has("load:" + SLOT) and not w._btn.has("save:" + SLOT) and (free == "" or not w._btn.has("load:" + free)), "load window lists only used slots as loadable")
	var hp := int(G.player["hp"])
	G.player["hp"] = hp - 1
	w._btn["load:" + SLOT].pressed.emit()
	ok(w._ask != null and main.game == gs and int(G.player["hp"]) == hp - 1, "loading while a game runs asks first")
	var gid := gs.get_instance_id()
	w._yes.pressed.emit()
	await _frames(3)
	ok(main.game.get_instance_id() != gid and main.game.map != null and int(G.player["hp"]) == hp and main.game.map.player.hex == hex0, "confirmed load replaces the running game")
	# main menu
	main.show_menu()
	await _frames(3)
	var menu = main.screen
	menu._show_saves()
	var mw = menu._saves
	ok(main.game == null and mw != null and mw._mode == "load" and not mw._in_game and mw._btn.has("load:" + SLOT), "main menu opens the load list")
	menu._open_sub("saveload", "save")
	mw = menu._saves
	ok(mw._mode == "load", "the save list cannot be opened without a running game")
	mw._btn["load:" + SLOT].pressed.emit()
	ok(mw._ask == null, "loading from the main menu does not ask")
	await _frames(3)
	ok(main.game != null and main.game.map != null and main.game.map.player.hex == hex0 and G.player["name"] == "Kessler", "loading from the main menu starts the game")
	main.show_menu()
	await _frames(3)
	menu = main.screen
	menu._show_settings()
	ok(menu._saves != null and menu._saves._sliders.has("music"), "main menu opens the settings")
	menu._saves.settings_path = SET
	menu.close_window()
	await _frames(2)
	return true

# ---------------------------------------------------------------- 4. settings
func _t_settings(keep: Dictionary):
	print("== settings")
	var want := {"music": 0.25, "sfx": 0.5, "amb": 0.0, "survival": 2, "combat": 0, "permadeath_companions": true, "fullscreen": not keep["fullscreen"], "grade": false, "text_speed": 2, "flora": 1, "hints": false}
	G.settings = want.duplicate()
	G.save_settings(SET)
	G.settings = keep.duplicate(true)
	G.load_settings(SET)
	var d: Array = []
	_diff(want, G.settings, "settings", d)
	ok(d.is_empty() and G.settings["survival"] is int and G.settings["music"] is float and G.settings["grade"] is bool, "settings round trip %s" % str(d))
	Audio.apply_volumes()
	var mi := AudioServer.get_bus_index("Music")
	var ai := AudioServer.get_bus_index("Amb")
	ok(is_equal_approx(AudioServer.get_bus_volume_db(mi), linear_to_db(0.25)) and AudioServer.is_bus_mute(ai) and not AudioServer.is_bus_mute(mi), "volumes reach the audio buses")
	_write(SET, "{\"music\": 7, \"sfx\": -3, \"survival\": \"x\", \"combat\": 9, \"grade\": \"yes\", \"bogus\": 1, \"text_speed\": 1.0}")
	G.settings = keep.duplicate(true)
	G.load_settings(SET)
	ok(G.settings["music"] == 1.0 and G.settings["sfx"] == 0.0 and G.settings["survival"] == keep["survival"] and G.settings["combat"] == 2 and G.settings["grade"] == keep["grade"]
		and not G.settings.has("bogus") and G.settings["text_speed"] is int, "a damaged settings file is clamped and filtered")
	_write(SET, "not json at all")
	G.settings = keep.duplicate(true)
	G.load_settings(SET)
	ok(G.settings == keep, "an unreadable settings file changes nothing")
	G.settings["combat"] = 0
	var e := [G.difficulty_damage(10, {"team": "player"}), G.difficulty_damage(10, {"team": "raiders"})]
	G.settings["combat"] = 1
	var n := [G.difficulty_damage(10, {"team": "player"}), G.difficulty_damage(10, {"team": "raiders"})]
	G.settings["combat"] = 2
	var h := [G.difficulty_damage(10, {"id": "mara_voss", "companion": true}), G.difficulty_damage(10, {"team": "raiders"}), G.difficulty_damage(0, {"team": "raiders"})]
	ok(e == [7, 12] and n == [10, 10] and h == [13, 9, 0], "combat difficulty scales damage: easy %s, normal %s, hard %s" % [e, n, h])
	G.settings = keep.duplicate(true)
	return true

func _t_settings_window(keep: Dictionary):
	G.reset()
	await main.load_slot(SLOT)
	await _frames(3)
	var gs: GameScreen = main.game
	gs.open_window("settings")
	var w = gs.window
	w.settings_path = SET
	_write(SET, "{}")
	var all := true
	for k in ["music", "sfx", "amb"]:
		if not w._sliders.has(k): all = false
	for k in ["fullscreen", "grade", "permadeath_companions"]:
		if not w._checks.has(k): all = false
	for k in ["survival", "combat", "text_speed"]:
		if not w._choices.has(k) or w._choices[k].size() != 3: all = false
	ok(all, "settings window has every control")
	w._sliders["music"].value = 0.3
	ok(is_equal_approx(G.settings["music"], 0.3) and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.3)), "music slider acts at once")
	w._sliders["amb"].value = 0.0
	ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Amb")), "ambience slider at zero mutes the bus")
	w._sliders["sfx"].value = 0.45
	w._sliders["sfx"].drag_ended.emit(true)
	var g0: bool = keep["grade"]
	w._checks["grade"].button_pressed = not g0
	ok(G.settings["grade"] == (not g0) and gs.map._grade.visible == (not g0), "colour grading switches on the open map at once")
	w._checks["permadeath_companions"].button_pressed = not keep["permadeath_companions"]
	w._choices["survival"][0].pressed.emit()
	w._choices["combat"][2].pressed.emit()
	w._choices["text_speed"][2].pressed.emit()
	ok(G.settings["survival"] == 0 and G.settings["combat"] == 2 and G.settings["text_speed"] == 2 and w._choices["combat"][2].button_pressed and not w._choices["combat"][1].button_pressed, "choice buttons set survival, combat and text speed")
	var hunger := float(G.player["hunger"])
	G.pass_time(120)
	ok(float(G.player["hunger"]) == hunger, "survival OFF: no hunger builds up")
	gs.close_window()
	await _frames(2)
	var stored = JSON.parse_string(FileAccess.get_file_as_string(SET))
	ok(stored is Dictionary and is_equal_approx(stored.get("music", -1.0), 0.3) and is_equal_approx(stored.get("sfx", -1.0), 0.45) and stored.get("grade") == (not g0) and int(stored.get("survival", -1)) == 0
		and int(stored.get("combat", -1)) == 2 and int(stored.get("text_speed", -1)) == 2 and stored.get("permadeath_companions") == (not keep["permadeath_companions"]), "the window stores the settings: %s" % str(stored))
	# text speed in a conversation
	G.settings["text_speed"] = 0
	var mara_dlg := "mara" if DB.dialogues.has("mara") else ""
	if mara_dlg != "":
		gs.open_window("dialogue", {"id": mara_dlg})
		var dl = gs.window
		if dl != null and dl.get("_text") != null:
			var vis0: int = dl._text.visible_characters
			await get_tree().create_timer(0.3).timeout
			ok(vis0 >= 0 and vis0 < dl._text.get_total_character_count(), "text speed SLOW types dialogue text out (%d of %d characters at first)" % [vis0, dl._text.get_total_character_count()])
		gs.close_window()
		G.settings["text_speed"] = 2
		gs.open_window("dialogue", {"id": mara_dlg})
		dl = gs.window
		if dl != null and dl.get("_text") != null: ok(dl._text.visible_characters == -1, "text speed INSTANT shows dialogue text at once")
		gs.close_window()
	else: print("     (no dialogue 'mara' in the data: text speed in conversations was not tested)")
	G.settings = keep.duplicate(true)
	G.apply_settings()
	ok(gs.map._grade.visible == bool(keep["grade"]), "settings restored")
	return true

# ---------------------------------------------------------------- screenshots
func _shot(name: String) -> void:
	await get_tree().create_timer(float(_arg("wait", "1.2"))).timeout
	await RenderingServer.frame_post_draw
	var path := "%s_%s.png" % [_arg("out", "/tmp/a04/w"), name]
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func _shots() -> void:
	var keep: Dictionary = G.settings.duplicate(true)
	var gs: GameScreen = await _new_game()
	gs.map.set_weather("clear")
	await get_tree().create_timer(0.6).timeout
	var made: Array = []
	var labels := ["Before the pump house", "", "Clinic, after the radio spoke to me in my own voice"]
	for i in 3:
		var s := "slot%02d" % (i + 1)
		if G.save_info(s).is_empty():
			G.pass_time(47 + i * 300)
			G.save_game(s, labels[i] if labels[i] != "" else "Eisenheim, " + G.time_text())
			made.append(s)
	for what in _arg("shot").split(","):
		match what:
			"save", "load":
				gs.open_window("saveload", what)
				await _shot(what)
			"confirm":
				gs.open_window("saveload", "save")
				gs.window._name.text = "A new name"
				gs.window._btn["save:slot01"].pressed.emit()
				await _shot(what)
			"combat":
				gs.map.combat.active = true
				gs.open_window("saveload", "save")
				await _shot(what)
				gs.close_window()
				gs.map.combat.active = false
			"pause", "settings", "help":
				gs.open_window(what)
				if what == "settings": gs.window.settings_path = SET
				await _shot(what)
			"rules":
				gs.open_window("help", "rules")
				await _shot(what)
			"menuload", "menusettings":
				main.show_menu()
				await _frames(3)
				if what == "menuload": main.screen._show_saves()
				else:
					main.screen._show_settings()
					main.screen._saves.settings_path = SET
				await _shot(what)
				main.screen.close_window()
				gs = await _new_game()
		if main.game != null: main.game.close_window()
	for s in made: G.delete_save(s)
	if FileAccess.file_exists(SET): DirAccess.remove_absolute(SET)
	G.settings = keep
