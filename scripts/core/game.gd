extends Node
## Game state, persistence and the script API used by data files (dialogue, quests, triggers).
## Conditions and effects in JSON are Godot Expression strings evaluated against this node,
## e.g.  "skill('science') >= 40 and flag('met_mara')"   /   "give('medkit', 1)".

signal logged(text: String, kind: String)
signal changed
signal quest_changed(id: String)
signal request(what: String, arg)          # ui / world requests: dialogue, barter, loot, map, window, combat, ending...
signal time_passed(minutes: int)

var SAVE_DIR := "user://saves"            # test and screenshot runs use user://saves_test (see _ready), never the player's saves
const VERSION := 1
const START_TIME := 4 * 60 + 40            # 04:40 on day 1

var state: Dictionary = {}
var settings := {"music": 0.7, "sfx": 0.8, "amb": 0.6, "survival": 1, "combat": 1, "permadeath_companions": false, "fullscreen": false, "grade": true, "text_speed": 1, "flora": 2, "hints": true}
var mapview = null                          # current MapView node (set by it)
var ctx := {}                               # script context: {"actor": char dict of the speaker, "prop": prop dict}
var _expr := {}
var _uid := 1

var quiet_window := false                   # --quiet-window: test runs that stay out of the way (scripts/main.gd)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--quiet-window": quiet_window = true
		if a.begins_with("--test="):                 # automated runs must never touch real saves or settings
			SAVE_DIR = "user://saves_test"
			SETTINGS_PATH = "user://settings_test.json"
	randomize()
	load_settings()
	reset()
	_quest_boot()      # A28: quest rules listen to quest_changed and time_passed

func reset() -> void:
	state = {"version": VERSION, "player": {}, "companions": [], "flags": {}, "quests": {}, "rep": {}, "time": START_TIME, "map": "", "spawn": "default",
		"maps": {}, "world": {"x": 0.0, "y": 0.0, "known": {}, "visited": {}, "vehicle": "", "fuel": 0.0}, "karma": 0, "hostile": {}, "stats": {"kills": 0, "quests": 0},
		"notes": [], "bestiary": {}, "lore": {}, "sim": {}, "hints": {}, "uid": 1}

var player: Dictionary:
	get: return state["player"]

# ---------------------------------------------------------------- expressions
func eval(text, default = false):
	if text == null or (text is String and text == ""): return true
	if not (text is String): return text
	var e: Expression = _expr.get(text)
	if e == null:
		e = Expression.new()
		if e.parse(text) != OK:
			push_error("Script parse error: %s  in: %s" % [e.get_error_text(), text])
			e = null
		_expr[text] = e
	if e == null: return default
	var r = e.execute([], self, false)
	if e.has_execute_failed():
		push_error("Script error: %s  in: %s" % [e.get_error_text(), text])
		return default
	return r

func run(effects) -> void:
	if effects == null: return
	if effects is String: effects = [effects]
	for ef in effects: eval(ef, null)

func fmt(text: String) -> String:
	if text.find("{") < 0: return text
	return text.replace("{name}", player.get("name", "Wanderer")).replace("{bg}", DB.backgrounds.get(player.get("background", ""), {}).get("name", "drifter")).replace("{hours}", "%02d%02d" % [(int(state["time"]) / 60) % 24, int(state["time"]) % 60]).replace("{time}", "%d:%02d" % [(int(state["time"]) / 60) % 24, int(state["time"]) % 60])

func say(text: String, kind := "info") -> void:
	logged.emit(UI.plain(fmt(text)), kind)

# ---------------------------------------------------------------- script API: queries
func flag(n: String):
	return state["flags"].get(n, false)
func num(n: String) -> float:
	var v = state["flags"].get(n, 0)
	return float(v) if (v is float or v is int) else (1.0 if v else 0.0)
func attr(a: String) -> int: return Rules.attr(player, a)
func skill(s: String) -> int: return Rules.skill(player, s)
func level() -> int: return int(player.get("level", 1))
func has_item(id: String, n := 1) -> bool: return count_item(player, id) >= n
func money() -> int: return count_item(player, "coin")
func quest(id: String) -> int: return int(state["quests"].get(id, {}).get("stage", 0))
func quest_done(id: String) -> bool: return state["quests"].get(id, {}).get("done", false)
func rep(f: String) -> int: return int(state["rep"].get(f, 0))
func karma() -> int: return int(state["karma"])
func has_mut(id: String) -> bool: return player.get("muts", {}).has(id) and player["muts"][id].get("active", false)
func knows_mut(id: String) -> bool: return player.get("muts", {}).has(id)
func mut_count() -> int: return Rules.active_muts(player)
func visible_mut() -> bool:
	for m in player.get("muts", {}):
		if player["muts"][m].get("active", false) and DB.mutations.get(m, {}).get("visible", false): return true
	return false
func has_perk(id: String) -> bool: return player.get("perks", {}).has(id)
func has_trait(id: String) -> bool: return player.get("traits", []).has(id)
func bg(id: String) -> bool: return player.get("background", "") == id
func gender(g: String) -> bool: return player.get("gender", "") == g
func companion(id: String) -> bool:
	for c in state["companions"]:
		if c.get("id", "") == id: return true
	return false
func companions() -> int: return state["companions"].size()
func hour() -> int: return int(state["time"] / 60) % 24
func day() -> int: return int(state["time"] / 1440) + 1
func sky() -> String:                                        ## the weather in one plain word: clear, overcast, fog, rain, snow, dust
	var w := String(state.get("weather", "clear"))
	return {"storm": "rain", "radstorm": "dust", "sandstorm": "dust", "ash": "dust"}.get(w, w)
func night() -> bool: return hour() >= 21 or hour() < 6
func rand(n: int) -> int: return randi() % maxi(1, n)
func chance(pct: float) -> bool: return randf() * 100.0 < pct
func check(s: String, dc: int) -> bool: return Rules.skill(player, s) >= dc
func acheck(a: String, dc: int) -> bool: return Rules.attr(player, a) >= dc
func wearing(id: String) -> bool:
	for slot in player.get("eq", {}):
		var it = player["eq"][slot]
		if it is Dictionary and it["id"] == id: return true
	return false
func armed() -> bool: return Rules.weapon_inst(player) != null
func member(f: String) -> bool: return flag("member_" + f)
func visited(map_id: String) -> bool: return state["maps"].has(map_id)
func alive(actor_id: String) -> bool:
	if mapview and mapview.has_method("actor_alive"): return mapview.actor_alive(actor_id)
	return not flag("dead_" + actor_id)

# ---------------------------------------------------------------- script API: effects
func set_flag(n: String, v = true) -> void:
	state["flags"][n] = v
	changed.emit()
func add_num(n: String, v: float) -> void:
	state["flags"][n] = num(n) + v
func give(id: String, n := 1, silent := false) -> void:
	if not DB.items.has(id):
		push_error("give: unknown item " + id); return
	add_item(player, make_item(id, n))
	if not silent: say("You receive %s%s." % [DB.items[id].get("name", id), (" x%d" % n) if n > 1 else ""], "loot")
	Audio.sfx("pickup")
func give_random(id: String, min_rarity := "rare") -> void:
	var it := make_item(id, 1, min_rarity)
	add_item(player, it)
	say("You receive %s." % DB.item_name(it), "loot")
func take(id: String, n := 1) -> bool:
	if count_item(player, id) < n: return false
	remove_item(player, id, n)
	say("You lose %s%s." % [DB.item(id).get("name", id), (" x%d" % n) if n > 1 else ""], "loot")
	return true
func pay(n: int) -> bool: return take("coin", n) if n > 0 else true
func xp(n: int) -> void: add_xp(n)
func quest_set(id: String, stage: int) -> void:
	var qd: Dictionary = DB.quests.get(id, {})
	var q: Dictionary = state["quests"].get(id, {"stage": 0, "log": [], "done": false, "failed": false})
	if stage <= int(q["stage"]) or q["done"] or q["failed"]: return
	var first: bool = int(q["stage"]) == 0
	q["stage"] = stage
	var sd: Dictionary = qd.get("stages", {}).get(str(stage), {})
	if sd.has("log"): q["log"].append({"t": state["time"], "text": fmt(sd["log"])})
	state["quests"][id] = q
	if sd.get("done", false):
		q["done"] = true
		state["stats"]["quests"] += 1
		say("Quest completed: %s" % qd.get("name", id), "quest")
		Audio.sfx("quest_update")
	elif sd.get("failed", false):
		q["failed"] = true
		say("Quest failed: %s" % qd.get("name", id), "bad")
	else:
		say(("New quest: %s" if first else "Quest updated: %s") % qd.get("name", id), "quest")
		Audio.sfx("quest_update")
	if sd.has("xp"): add_xp(int(sd["xp"]))
	if sd.has("do"): run(sd["do"])
	quest_changed.emit(id)
	changed.emit()
func rep_add(f: String, n: int) -> void:
	fac_sys().rep_add(f, n)                 # A29: the change, what rivals and allies make of it, ranks (scripts/systems/factions.gd)
func karma_add(n: int) -> void:
	state["karma"] = int(state["karma"]) + n
func heal(n: int) -> void:
	player["hp"] = mini(Rules.max_hp(player), int(player["hp"]) + n)
	changed.emit()
func hurt(n: int, _dtype := "normal") -> void:
	if _dtype == "trap": n = Mut.trap_damage(player, n)      # A08: Magnetic Grip draws metal traps
	player["hp"] = int(player["hp"]) - n
	say("You take %d damage." % n, "bad")
	changed.emit()
	if int(player["hp"]) <= 0: request.emit("player_dead", null)
func rads(n: int) -> void:
	var r := float(n) * (1.0 - clampf((Rules.attr(player, "END") * 2 + Rules.mod(player, "rad_resist")) / 100.0, 0.0, 0.95))
	player["rad"] = maxf(0.0, float(player.get("rad", 0)) + r)
	if n > 0:
		Audio.sfx("geiger")
		if r >= 1: say("You absorb %d rads." % int(r), "bad")
	sv_rad()      # A10: sickness stage, request "rad_threshold"
	changed.emit()
func add_status(id: String, dur := -1) -> void:
	status_add(player, id, dur)
func cure(id: String) -> void:
	player["statuses"].erase(id); changed.emit()
func add_time(hours: float) -> void: pass_time(int(hours * 60))
func quench(n := 100.0) -> void:
	player["thirst"] = maxf(0.0, float(player.get("thirst", 0)) - n); changed.emit()
func feed(n := 100.0) -> void:
	player["hunger"] = maxf(0.0, float(player.get("hunger", 0)) - n); changed.emit()
func rest(hours: float) -> void:
	pass_time(int(hours * 60), true)
	say("You rest for %d hours." % int(hours))
func mutate(id: String) -> void: Mut.offer_request(id, "script")      # A08: queued, always voluntary (scripts/systems/mutations.gd)
func grant_mut(id: String) -> bool: return learn_mutation(player, id)
# A24: the three companion effects live in scripts/world/ext/companions.gd (static part): limit of two, roster of
# dismissed companions (they go home and can be asked again), loyalty with consequences.
func add_companion(id: String) -> void: comp_lib().recruit(id)
func remove_companion(id: String) -> void: comp_lib().dismiss(id)
func loyalty(id: String, n := 0) -> int: return comp_lib().loyalty(id, n)
# Guests (scripts/world/ext/longroad.gd): somebody the party brings from one place to another.
func _road(): return load("res://scripts/world/ext/longroad.gd")
func guest(id: String) -> bool: return _road().guest(id)
func guest_join(id: String, quest_id: String) -> void: _road().guest_join(id, quest_id)
func guest_leave(id: String, stay := true) -> void: _road().guest_leave(id, stay)
func goto_map(map_id: String, spawn := "default") -> void: request.emit("map", {"map": map_id, "spawn": spawn})
func world_map() -> void: request.emit("worldmap", null)
func barter(merchant_id := "") -> void: request.emit("barter", merchant_id)
func dialogue(id: String) -> void: request.emit("dialogue", {"id": id})
func start_combat(team := "") -> void: request.emit("combat", team)
func set_hostile(team: String, v := true) -> void:
	fac_sys().on_set_hostile(team, v)       # A29: an attack on peaceful faction people becomes a crime with witnesses
	state["hostile"][team] = v
	if mapview != null and is_instance_valid(mapview) and mapview.has_method("refresh_hostility"): mapview.refresh_hostility()
func sfx(id: String) -> void: Audio.sfx(id)
func music(id: String) -> void: Audio.music(id)
func note(text: String) -> void:
	state["notes"].append({"t": state["time"], "text": fmt(text)})
func lore(id: String) -> void:
	if not state["lore"].has(id):
		state["lore"][id] = true
		var le: Dictionary = DB.lore.get(id, {})
		say("Lore entry added: %s" % le.get("title", le.get("name", id)), "quest")
func discover(loc: String) -> void:
	if not state["world"]["known"].has(loc):
		state["world"]["known"][loc] = true
		say("Marked on your map: %s" % DB.locations.get(loc, {}).get("name", loc), "quest")
func landed(loc: String) -> void:       # somebody has brought one there, and not across the world map: that is where one sets out from when one leaves
	var l: Dictionary = DB.locations.get(loc, {})
	if not l.has("x"): return
	discover(loc)
	var w: Dictionary = state["world"]
	w["x"] = float(l["x"]); w["y"] = float(l["y"])
	if not (w.get("visited") is Dictionary): w["visited"] = {}
	w["visited"][loc] = true
func ending(id: String) -> void:
	comp_lib().on_ending(id)         # A24: companions who turn on the player at this ending (flags for the epilogues)
	request.emit("ending", id)
func window(name: String) -> void: request.emit("window", name)
func show_text(title: String, text: String) -> void: request.emit("text", {"title": title, "text": fmt(text)})
func spawn(tpl: String, x: int, y: int, team := "") -> void: request.emit("spawn", {"tpl": tpl, "x": x, "y": y, "team": team})
func arrive(actor_id: String) -> void: request.emit("arrive", actor_id)      # somebody of the map one is on, whose "if" has just come true: they are there at once, not only on the next visit
func kill(actor_id: String) -> void: request.emit("kill", actor_id)
func remove_actor(actor_id: String) -> void: request.emit("remove_actor", actor_id)
func set_prop(prop_id: String, key: String, value) -> void: request.emit("set_prop", {"id": prop_id, "key": key, "value": value})
func unlock(prop_id: String) -> void: set_prop(prop_id, "lock", 0)
func shake(amount := 6.0) -> void: request.emit("shake", amount)
func weather(kind: String) -> void: request.emit("weather", kind)
func train(s: String, n: int) -> void:
	if not DB.skills.has(s):
		push_error("train: unknown skill " + s); return
	if player.has("skill_pts") and n != 0:
		player["skill_pts"][s] = int(player["skill_pts"].get(s, 0)) + n
		say("%s %s by %d." % [DB.skills[s].get("name", s), "increased" if n > 0 else "reduced", absi(n)], "good" if n > 0 else "bad")
		changed.emit()
func perk(id: String) -> void:
	## Grants one rank of a perk (no requirement check: quests may hand out perks). Ignored when the perk is unknown or at its top rank.
	if not DB.perks.has(id):
		push_error("perk: unknown perk " + id); return
	if not player.has("perks"): player["perks"] = {}
	var have := int(player["perks"].get(id, 0))
	if have >= int(DB.perks[id].get("ranks", 1)): return
	var hp_before := Rules.max_hp(player)
	player["perks"][id] = have + 1
	if int(player["hp"]) > 0: player["hp"] = clampi(int(player["hp"]) + maxi(0, Rules.max_hp(player) - hp_before), 1, Rules.max_hp(player))
	say("You gain the perk %s%s." % [DB.perks[id].get("name", id), (" (rank %d)" % (have + 1)) if have > 0 else ""], "good")
	changed.emit()
func mut_slot() -> void:
	player["mut_slots_bonus"] = mini(2, int(player.get("mut_slots_bonus", 0)) + 1)
	say("Your body can now sustain another active mutation.", "good")

# ---------------------------------------------------------------- characters
func new_uid() -> int:
	state["uid"] = int(state.get("uid", 1)) + 1
	return int(state["uid"])

func make_char(tpl_id: String) -> Dictionary:
	var t: Dictionary = DB.actors.get(tpl_id, {})
	if t.is_empty(): push_error("Unknown actor template: " + tpl_id)
	var c := {"id": tpl_id, "tpl": tpl_id, "name": t.get("name", tpl_id), "level": int(t.get("level", 1)), "attrs": {}, "skills": t.get("skills", {}).duplicate(),
		"inv": [], "eq": {}, "statuses": {}, "muts": {}, "perks": t.get("perks", {}).duplicate(), "traits": [], "team": t.get("team", "neutral"), "rad": 0.0}
	for a in Rules.ATTRS: c["attrs"][a] = int(t.get("attrs", {}).get(a, 5))
	for k in ["hp_max", "ap_max", "ac_base", "natural", "mods", "flags", "sprite", "portrait", "hair", "hair_color", "ai", "xp", "tags", "sfx", "dialogue", "barter", "scale", "pale", "light", "morale", "boss", "tint", "brain", "wild", "prey"]:
		if t.has(k): c[k] = t[k].duplicate(true) if (t[k] is Dictionary or t[k] is Array) else t[k]
	for m in t.get("muts", []): c["muts"][m] = {"lvl": 1, "active": true, "spec": ""}
	var eq: Dictionary = t.get("eq", {})
	for slot in eq:
		var it := make_item(eq[slot], 1)
		if DB.item(eq[slot]).has("weapon") and int(DB.item(eq[slot])["weapon"].get("mag", 0)) > 0: it["ammo"] = int(DB.item(eq[slot])["weapon"]["mag"])
		c["eq"][slot] = it
	for e in t.get("inv", []):
		var n = e[1] if e.size() > 1 else 1
		if n is Array: n = randi_range(int(n[0]), int(n[1]))
		if e.size() > 2 and randf() * 100.0 > float(e[2]): continue
		if int(n) > 0 and DB.items.has(e[0]): add_item(c, make_item(e[0], int(n)))
	if t.has("loot"):
		for it in roll_loot(t["loot"]): add_item(c, it)
	c["hp"] = Rules.max_hp(c)
	return c

func new_player(d: Dictionary) -> Dictionary:
	var c := {"id": "player", "name": "Wanderer", "level": 1, "xp": 0, "attrs": {}, "skill_pts": {}, "tags": [], "traits": [], "perks": {}, "background": "",
		"inv": [], "eq": {}, "statuses": {}, "muts": {}, "team": "player", "rad": 0.0, "hunger": 0.0, "thirst": 0.0, "fatigue": 0.0,
		"unspent_skill": 0, "unspent_perk": 0, "sprite": "tp_player", "portrait": "player_m1", "hair": "", "hair_color": "#3a2a1c", "gender": "m", "age": 30, "body": "average"}
	for a in Rules.ATTRS: c["attrs"][a] = 5
	c.merge(d, true)
	var b: Dictionary = DB.backgrounds.get(c["background"], {})
	for e in b.get("items", []):
		if DB.items.has(e[0]): add_item(c, make_item(e[0], int(e[1]) if e.size() > 1 else 1))
	for slot in b.get("eq", {}):
		if DB.items.has(b["eq"][slot]):
			var it := make_item(b["eq"][slot], 1)
			var wd: Dictionary = DB.item(it["id"]).get("weapon", {})
			if int(wd.get("mag", 0)) > 0: it["ammo"] = int(wd["mag"])
			c["eq"][slot] = it
	if not d.is_empty(): start_pack(c)      # {} = only the defaults for load_game
	c["hp"] = Rules.max_hp(c)
	return c

func start_pack(c: Dictionary) -> void:
	## What the figure of the player wears from the first day: the man a pack on his back, the woman a pouch on her belt.
	## Once in a game ("pack0"); saves from before the backpacks get theirs when they are loaded.
	if c.has("pack0"): return
	c["pack0"] = true
	if c["eq"].get("back") is Dictionary: return
	c["eq"]["back"] = make_item("pack_pouch" if String(c.get("sprite", "")).begins_with("tp_player_f") else "pack_road")

func party() -> Array:
	var p: Array = [player]
	p.append_array(state["companions"])
	return p

func status_add(c: Dictionary, id: String, dur := -1) -> void:
	var sd: Dictionary = DB.statuses.get(id, {})
	if dur < 0: dur = int(sd.get("dur", 3))
	if Rules.has_flag(c, "immune_" + id): return
	c["statuses"][id] = maxi(dur, int(c["statuses"].get(id, 0)))
	changed.emit()

func add_xp(n: int) -> void:
	if n <= 0: return
	n = int(n * (1.0 + Rules.mod(player, "xp_pct") / 100.0))
	player["xp"] = int(player["xp"]) + n
	say("+%d XP" % n, "xp")
	while int(player["xp"]) >= Rules.xp_for_level(int(player["level"]) + 1):
		player["level"] = int(player["level"]) + 1
		var pts := Rules.skill_points_per_level(player)
		player["unspent_skill"] = int(player.get("unspent_skill", 0)) + pts
		var perk_now: bool = int(player["level"]) % 2 == 0
		if perk_now: player["unspent_perk"] = int(player.get("unspent_perk", 0)) + 1
		if int(player["hp"]) > 0: player["hp"] = Rules.max_hp(player)   # a level heals, but never revives
		say("You reach level %d. %d skill points%s to assign (C)." % [int(player["level"]), pts, " and a perk" if perk_now else ""], "good")
		Audio.sfx("level_up")
		for c in state["companions"]:
			var gain: int = 4 + Rules.attr(c, "END") / 2
			c["hp_max"] = int(c.get("hp_max", Rules.max_hp(c))) + gain   # read before the level rises, or the growth counts twice
			c["level"] = int(c["level"]) + 1
			if int(c.get("hp", 0)) > 0: c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + gain)
			for s in c.get("skills", {}): c["skills"][s] = int(c["skills"][s]) + 3
		request.emit("level_up", null)
	changed.emit()

func learn_mutation(c: Dictionary, id: String) -> bool:
	if not DB.mutations.has(id) or c["muts"].has(id): return false
	var md: Dictionary = DB.mutations[id]
	var act := Rules.active_muts(c) < Rules.mut_slots(c)
	for o in md.get("incompatible", []):
		if c["muts"].has(o) and c["muts"][o].get("active", false): act = false
	c["muts"][id] = {"lvl": 1, "active": act, "spec": "", "xp": 0}
	if c == player:
		say("Your body changes. You gain the mutation %s%s." % [md.get("name", id), "" if act else " (dormant)"], "mut")
		Audio.sfx("mutate")
	Mut.learned(c, id)      # A08: stability tier, charges
	c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))
	changed.emit()
	return true

# ---------------------------------------------------------------- items
func make_item(id: String, n := 1, min_rarity := "") -> Dictionary:
	var d: Dictionary = DB.item(id)
	var it := {"id": id, "n": n}
	# thrown weapons (grenades, fire bottles) stack like ammunition: no condition, no uid, no affixes
	if (d.has("weapon") or d.has("armor")) and not Rules.is_thrown(d):
		it["cond"] = 100
		it["uid"] = new_uid()
		var rar: String = d.get("rarity", "common")
		# "fixed" items (uniques, story pieces) keep their own rarity and never roll affixes
		if min_rarity != "" and not d.get("fixed", false) and Rules.RARITY.find(min_rarity) > Rules.RARITY.find(rar): rar = min_rarity
		if rar != d.get("rarity", "common"): it["rarity"] = rar
		var count: int = {"rare": 1, "epic": 2, "legendary": 3}.get(rar, 0)
		if count > 0 and not d.get("fixed", false): it["affixes"] = roll_affixes(d, count)
	return it

func roll_affixes(d: Dictionary, count: int) -> Array:
	## `count` different affixes that fit item definition `d` (Rules.affix_fits). So that names read well:
	## 1 = a prefix or a suffix, 2 = prefix + suffix, 3 = two prefixes + suffix. Affixes that share a "group"
	## (a string or a list of strings) never appear together.
	var pre: Array = []
	var suf: Array = []
	for a in DB.affixes:
		if not Rules.affix_fits(DB.affixes[a], d): continue
		if DB.affixes[a].get("suffix", false): suf.append(a)
		else: pre.append(a)
	pre.shuffle()
	suf.shuffle()
	var plan: Array = [randf() < 0.4]      # true = suffix wanted
	if count == 2: plan = [false, true]
	elif count >= 3:
		plan = [false, false, true]
		for i in count - 3: plan.append(i % 2 == 1)
	var out: Array = []
	var used: Array = []
	for want_suffix in plan:
		var picked := false
		for pool in ([suf, pre] if want_suffix else [pre, suf]):
			for a in pool:
				if out.has(a): continue
				var g = DB.affixes[a].get("group", [])
				var groups: Array = g if g is Array else [g]
				var clash := false
				for x in groups:
					if used.has(x): clash = true
				if clash: continue
				out.append(a)
				used.append_array(groups)
				picked = true
				break
			if picked: break
	return out

func roll_loot(table_id: String) -> Array:
	## loot table: {"rolls": n | [a,b], "items": [[id, weight, [min,max] or n, "min_rarity"?], ...]} ; id "@other" nests a table.
	var t: Dictionary = DB.loot.get(table_id, {})
	var out: Array = []
	if t.is_empty(): return out
	var rolls = t.get("rolls", 1)
	if rolls is Array: rolls = randi_range(int(rolls[0]), int(rolls[1]))
	var total := 0.0
	for e in t.get("items", []): total += float(e[1])
	for i in int(rolls):
		var r := randf() * total
		for e in t.get("items", []):
			r -= float(e[1])
			if r <= 0:
				var id: String = e[0]
				if id == "": break
				if id.begins_with("@"):
					if id.begins_with("@pool_ammo") and randf() < AMMO_MISS: break      # ammunition is rare: many finds hold none
					out.append_array(roll_loot(id.substr(1)))
				elif DB.items.has(id):
					var n = e[2] if e.size() > 2 else 1
					if n is Array: n = randi_range(int(n[0]), int(n[1]))
					n = _scarce(id, int(n))
					var rar: String = e[3] if e.size() > 3 else ""
					if rar == "" and (DB.item(id).has("weapon") or DB.item(id).has("armor")):
						var lr := randf() * 100.0 - Rules.attr(player, "LCK") - Rules.mod(player, "loot_luck") if not player.is_empty() else 50.0
						if lr < 2: rar = "legendary"
						elif lr < 7: rar = "epic"
						elif lr < 18: rar = "rare"
					out.append(make_item(id, int(n), rar))
				break
	for e in t.get("always", []):
		if not DB.items.has(e[0]): continue
		var n = e[1] if e.size() > 1 else 1
		out.append(make_item(e[0], _scarce(e[0], randi_range(int(n[0]), int(n[1])) if n is Array else int(n))))
	return out

## Ammunition and the parts to make it are scarce everywhere (containers, drops, shop stock): every bullet should count.
const AMMO_SCARCITY := 0.45
const AMMO_MISS := 0.35
const AMMO_PARTS := ["casings", "gunpowder", "lead_scrap", "power_cell"]
func _scarce(id: String, n: int) -> int:
	if n <= 1: return n
	if String(DB.item(id).get("type", "")) == "ammo" or AMMO_PARTS.has(id): return maxi(1, int(round(n * AMMO_SCARCITY)))
	return n

func add_item(c: Dictionary, it: Dictionary) -> void:
	if not it.has("uid"):
		for o in c["inv"]:
			if o["id"] == it["id"] and not o.has("uid"):
				o["n"] = int(o["n"]) + int(it["n"])
				changed.emit()
				return
	c["inv"].append(it)
	changed.emit()

func remove_item(c: Dictionary, id: String, n := 1) -> void:
	for o in c["inv"].duplicate():
		if o["id"] == id and n > 0:
			var k := mini(n, int(o["n"]))
			o["n"] = int(o["n"]) - k
			n -= k
			if int(o["n"]) <= 0: c["inv"].erase(o)
	changed.emit()

func remove_inst(c: Dictionary, it: Dictionary, n := 1) -> void:
	it["n"] = int(it.get("n", 1)) - n
	if int(it["n"]) <= 0: c["inv"].erase(it)
	changed.emit()

func count_item(c: Dictionary, id: String) -> int:
	var n := 0
	for o in c.get("inv", []):
		if o["id"] == id: n += int(o["n"])
	return n

func slot_for(it: Dictionary) -> String:
	var d: Dictionary = DB.item(it["id"])
	if d.has("weapon"): return "weapon"
	if d.has("armor"): return d["armor"].get("slot", "armor")
	if d.has("pack"): return "back"
	return ""

func equip(c: Dictionary, it: Dictionary, slot := "") -> bool:
	## slot "" = choose automatically (a second weapon goes to the free weapon2 slot); an explicit slot is honoured
	## but must fit the item (weapons: weapon / weapon2, armour and backpacks: their own slot).
	var want := slot_for(it)
	if want == "": return false
	if c.get("no_gear", false):      # A24: Brass and Pip carry things but cannot use weapons or armour
		say("%s cannot use that." % c.get("name", "Your companion"), "bad")
		return false
	var auto := slot == ""
	if auto: slot = want
	elif slot != want and not (want == "weapon" and slot == "weapon2"): return false
	var d: Dictionary = DB.item(it["id"])
	if d.has("weapon") and Rules.attr(c, "STR") < int(d["weapon"].get("str", 0)) - 2:
		if c == player: say("You are not strong enough to handle the %s." % d.get("name", "weapon"), "bad")
		return false
	if auto and slot == "weapon" and c["eq"].get("weapon") is Dictionary and not (c["eq"].get("weapon2") is Dictionary):
		slot = "weapon2"
	var one := it
	if int(it.get("n", 1)) > 1:
		one = it.duplicate(true); one["n"] = 1
		it["n"] = int(it["n"]) - 1
	else:
		c["inv"].erase(it)
	var old = c["eq"].get(slot)
	c["eq"][slot] = one
	if old is Dictionary: add_item(c, old)
	c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))
	changed.emit()
	return true

func unequip(c: Dictionary, slot: String) -> void:
	var old = c["eq"].get(slot)
	if old is Dictionary:
		c["eq"].erase(slot)
		add_item(c, old)
	if slot == "weapon" and c["eq"].get("weapon2") is Dictionary:
		c["eq"]["weapon"] = c["eq"]["weapon2"]; c["eq"].erase("weapon2")
	c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))      # a weapon or armour may have carried a bonus to health
	changed.emit()

func swap_weapons(c: Dictionary) -> void:
	var a = c["eq"].get("weapon")
	var b = c["eq"].get("weapon2")
	if b is Dictionary: c["eq"]["weapon"] = b
	else: c["eq"].erase("weapon")
	if a is Dictionary: c["eq"]["weapon2"] = a
	else: c["eq"].erase("weapon2")
	c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))
	changed.emit()

func use_item(c: Dictionary, it: Dictionary) -> bool:
	## Consumables: item def "use": {"heal":n, "rad":-n, "food":n, "water":n, "cure":[...], "status":[[id,dur]], "do":[...], "sfx":"", "keep":bool}
	var d: Dictionary = DB.item(it["id"])
	var u: Dictionary = d.get("use", {})
	if u.is_empty():
		if d.has("text"):
			request.emit("text", {"title": d.get("name", ""), "text": fmt(d["text"])})
			if d.has("read_do") and not flag("read_" + it["id"]):
				set_flag("read_" + it["id"]); run(d["read_do"])
			return true
		return false
	u = Mut.drink_use(c, String(it["id"]), u, true)      # Sump Gut: foul water is harmless, clean water quenches less
	var eff := 1.0
	if u.get("medical", false): eff *= (1.0 + Rules.skill(c, "medicine") / 200.0) * (1.0 + Rules.mod(c, "med_pct") / 100.0)
	if u.has("heal"):
		var h := int(float(u["heal"]) * eff)
		c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + h)
		if c == player: say("You recover %d health." % h, "good")
	if u.has("rad"): c["rad"] = maxf(0.0, float(c.get("rad", 0)) + float(u["rad"]) * (eff if float(u["rad"]) < 0 else 1.0))
	if u.has("food"): c["hunger"] = maxf(0.0, float(c.get("hunger", 0)) - float(u["food"]))
	if u.has("water"): c["thirst"] = maxf(0.0, float(c.get("thirst", 0)) - float(u["water"]))
	if u.has("fatigue"): c["fatigue"] = maxf(0.0, float(c.get("fatigue", 0)) - float(u["fatigue"]))
	for s in u.get("cure", []): c["statuses"].erase(s)
	for s in u.get("status", []): status_add(c, s[0], int(s[1]) if s.size() > 1 else -1)
	sv_used(c, it["id"], u)      # A10: dependency per chem family ("addict"), bad water, medicines acting on related conditions
	if c == player and u.has("do"): run(u["do"])
	Audio.sfx(u.get("sfx", "pickup"))
	if mapview != null and mapview.has_method("item_used"): mapview.item_used(c, String(it["id"]))
	if not u.get("keep", false): remove_inst(c, it, 1)      # "keep": the effect takes what it needs itself (wood for a fire)
	return true

# ---------------------------------------------------------------- time, survival
func pass_time(minutes: int, resting := false) -> void:
	if minutes <= 0: return
	state["time"] = int(state["time"]) + minutes
	# A10: natural healing, hunger / thirst / fatigue in stages, radiation sickness, disease, dependency, wasting.
	# The rules are in scripts/systems/survival.gd and respect settings["survival"] (0 off, 1 light, 2 full).
	if Drift.apply(float(state["time"])).has(String(state.get("map", ""))): say("Four o'clock. A whistle, and two hundred people swearing. When it's quiet again, the town lies somewhere else: %s." % ["at the mill", "at the ribs", "at the steeple"][drift_at()], "quest")
	sv_tick(minutes, resting)
	# timed conditions wear off outside of fights as well: one minute counts as one combat round
	if mapview == null or mapview.get("in_combat") != true:
		for c in party():
			for s in c["statuses"].keys():
				var left := int(c["statuses"][s])
				if left >= 9000: continue
				var sd: Dictionary = DB.statuses.get(s, {})
				if sd.has("dot") and int(c["hp"]) > 1:
					c["hp"] = maxi(1, int(c["hp"]) - int(sd["dot"]) * mini(minutes, left))
				if left - minutes <= 0: c["statuses"].erase(s)
				else: c["statuses"][s] = left - minutes
	if resting: Mut.on_rest()      # A08: Spare Heart and Bone Bloom charges come back with rest
	if state.get("homes") is Dictionary and not (state["homes"] as Dictionary).is_empty(): _homes().tick()
	_fronts().tick()
	time_passed.emit(minutes)      # A10: the radiation stages (200 / 400 / 600 / 800 rads) are kept by sv_tick and sv_rad
	changed.emit()

func _survival_status(id: String, on: bool) -> void:
	if on: player["statuses"][id] = 99999
	else: player["statuses"].erase(id)

func time_text() -> String:
	return "Day %d, %02d:%02d" % [day(), hour(), int(state["time"]) % 60]

# ---------------------------------------------------------------- reactions
func hostile_to_player(team: String) -> bool:
	if team == "player": return false
	if state["hostile"].has(team): return state["hostile"][team]
	if fac_sys().on_sight(team): return true                                # A29: standing, bounty, disguise
	return DB.factions.get(team, {}).get("hostile", false) or ["raiders", "beasts", "hollows", "machines", "hostile"].has(team)

func teams_hostile(a: String, b: String) -> bool:
	if a == b: return false
	if a == "player": return hostile_to_player(b)
	if b == "player": return hostile_to_player(a)
	var ha := hostile_to_player(a)
	var hb := hostile_to_player(b)
	return ha != hb

# ---------------------------------------------------------------- save / load
## A save file is the whole `state` as JSON, with `version` and `meta` (what the slot list shows). A small sidecar
## `<slot>.meta` repeats the meta so that listing the slots does not parse every save. Slots: "quicksave" (F5 / F9),
## "autosave" (written after entering a map), "slot01".."slot12" (manual, window `saveload`).
## Files are written under a temporary name and renamed, so a crash while saving cannot destroy an older save.
var SETTINGS_PATH := "user://settings.json"
const SETTING_RANGE := {"music": [0.0, 1.0], "sfx": [0.0, 1.0], "amb": [0.0, 1.0], "survival": [0, 2], "combat": [0, 2], "text_speed": [0, 2]}
var _play_mark := -1                        # msec tick of the last play time update

func save_path(slot: String) -> String: return "%s/%s.json" % [SAVE_DIR, slot]
func meta_path(slot: String) -> String: return "%s/%s.meta" % [SAVE_DIR, slot]

func can_save() -> String:
	## "" when the game can be saved now, otherwise the reason (shown to the player).
	if player.is_empty(): return "There is no game in progress."
	if int(player.get("hp", 1)) <= 0: return "The dead keep no records."
	if mapview != null and mapview.get("in_combat") == true: return "You cannot save during combat. End the fight or get away first."
	return ""

func play_seconds() -> int:
	## Real time played in this game, in seconds. Counting starts with the first save of a new game (the autosave on
	## entering the first map) and continues from the stored value after loading.
	var now := Time.get_ticks_msec()
	if not state.has("play"): state["play"] = 0.0
	elif _play_mark >= 0: state["play"] = float(state["play"]) + (now - _play_mark) / 1000.0
	_play_mark = now
	return int(state["play"])

func save_game(slot: String, label := "", quiet := false) -> bool:
	## `label`: the name the player gave the save. `quiet`: no sound and no log line (autosave).
	var why := can_save()
	if why != "":
		if not quiet: say(why, "bad")
		return false
	if mapview and mapview.has_method("store_state"): mapview.store_state()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var mid := String(state["map"])
	var mdef: Dictionary = state["maps"].get(mid, {}).get("def", DB.map(mid)) if mid != "" else {}
	state["version"] = VERSION
	state["meta"] = {"name": player.get("name", ""), "level": int(player.get("level", 1)), "time": time_text(), "day": day(), "map": mdef.get("name", mid), "map_id": mid,
		"real": Time.get_datetime_string_from_system(false, true), "unix": int(Time.get_unix_time_from_system()), "label": label, "play": play_seconds(), "version": VERSION}
	if not _write_file(save_path(slot), JSON.stringify(_packed_state())):
		if not quiet: say("The game could not be saved: the save folder cannot be written.", "bad")
		return false
	_write_file(meta_path(slot), JSON.stringify(state["meta"]))
	if not quiet:
		Audio.sfx("save")
		say("Game saved.", "info")
	return true

# ---- the definitions of generated places are large (a map of 200 by 200 tiles, thousands of things): in the file they are
# packed ("defz"), in memory they stay what they are ("def"). Files of older versions with a plain "def" load as before.
var _pack_cache := {}                       # map id -> [hash of the definition, packed text]

func _packed_state() -> Dictionary:
	var out: Dictionary = state.duplicate(false)
	var maps := {}
	var cache := {}
	for mid in state["maps"]:
		var m = state["maps"][mid]
		if not (m is Dictionary) or not (m.get("def") is Dictionary):
			maps[mid] = m
			continue
		var q: Dictionary = (m as Dictionary).duplicate(false)
		var hs: int = (m["def"] as Dictionary).hash()
		var had: Array = _pack_cache.get(mid, [])
		if had.is_empty() or int(had[0]) != hs: had = [hs, pack_def(m["def"])]
		cache[mid] = had
		q.erase("def")
		q["defz"] = had[1]
		maps[mid] = q
	_pack_cache = cache
	out["maps"] = maps
	return out

static func pack_def(def: Dictionary) -> String:
	var raw := var_to_bytes(def)
	return "%d:%s" % [raw.size(), Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_ZSTD))]

static func unpack_def(txt: String) -> Dictionary:
	## {} when the text is broken.
	var at := txt.find(":")
	if at < 1: return {}
	var n := int(txt.substr(0, at))
	if n <= 0 or n > 64 * 1024 * 1024: return {}
	var raw := Marshalls.base64_to_raw(txt.substr(at + 1)).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != n: return {}
	var v = bytes_to_var(raw)
	return v if v is Dictionary else {}

func autosave_soon(map_id := "") -> void:
	## Called by GameScreen after a map was entered (not after loading). Waits a moment so that the scripts started
	## by the map change have run, then writes the slot "autosave" unless a fight has begun.
	if map_id == "": map_id = String(state["map"])
	await get_tree().create_timer(0.35).timeout
	if String(state["map"]) != map_id or mapview == null or can_save() != "": return
	if save_game("autosave", "", true): say("Autosave.", "dim")

func _write_file(path: String, txt: String) -> bool:
	var tmp := "%s.%d.tmp" % [path, OS.get_process_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	f.store_string(txt)
	var ok := f.get_error() == OK
	f.close()
	if ok and DirAccess.rename_absolute(tmp, path) != OK:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
		ok = DirAccess.rename_absolute(tmp, path) == OK
	if not ok and FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	return ok

func _read_file(path: String):
	## Parsed JSON or null; silent when the file is missing or broken.
	if not FileAccess.file_exists(path): return null
	var j := JSON.new()
	return j.data if j.parse(FileAccess.get_file_as_string(path)) == OK else null

func save_info(slot: String) -> Dictionary:
	## Meta of one slot: {name, level, time, day, map, map_id, real, unix, label, play, version}; {} when empty or unreadable.
	var sp := save_path(slot)
	if not FileAccess.file_exists(sp): return {}
	var m = null
	var mp := meta_path(slot)
	if FileAccess.file_exists(mp) and FileAccess.get_modified_time(mp) >= FileAccess.get_modified_time(sp): m = _read_file(mp)
	if not (m is Dictionary):
		var d = _read_file(sp)
		if not (d is Dictionary) or not (d.get("player") is Dictionary): return {}
		m = d["meta"] if d.get("meta") is Dictionary else {}
		var t := int(d.get("time", START_TIME))
		_fill(m, {"name": String(d["player"].get("name", "?")), "level": int(d["player"].get("level", 1)), "map": String(d.get("map", "")),
			"time": "Day %d, %02d:%02d" % [t / 1440 + 1, (t / 60) % 24, t % 60], "real": ""})
	_fix(m)
	return m

func list_saves() -> Array:
	## [{slot, meta, mtime}], newest first.
	var out: Array = []
	if not DirAccess.dir_exists_absolute(SAVE_DIR): return out
	for f in DirAccess.get_files_at(SAVE_DIR):
		if not f.ends_with(".json"): continue
		var slot: String = f.get_basename()
		var m := save_info(slot)
		if m.is_empty(): continue
		out.append({"slot": slot, "meta": m, "mtime": FileAccess.get_modified_time(save_path(slot))})
	out.sort_custom(func(a, b): return a["mtime"] > b["mtime"] if a["mtime"] != b["mtime"] else int(a["meta"].get("unix", 0)) > int(b["meta"].get("unix", 0)))
	return out

func delete_save(slot: String) -> bool:
	if not FileAccess.file_exists(save_path(slot)): return false
	if FileAccess.file_exists(meta_path(slot)): DirAccess.remove_absolute(meta_path(slot))
	return DirAccess.remove_absolute(save_path(slot)) == OK

func load_game(slot: String) -> bool:
	## Tolerant: the save is merged into a fresh reset() state, so keys that did not exist when it was written get
	## their defaults (also inside `world`, `stats`, the player and the companions), and things that no longer exist
	## in the data (items, the map) are dropped instead of crashing later.
	var d = _read_file(save_path(slot))
	if not (d is Dictionary) or not (d.get("player") is Dictionary) or d["player"].is_empty(): return false
	_fix(d)
	var from := int(d.get("version", 0))
	if from > VERSION: push_warning("Save '%s' was written by a newer version (%d > %d); loading it anyway." % [slot, from, VERSION])
	reset()
	_migrate(d, from)
	_fill(d, state)
	_fix_char(d["player"], new_player({}))
	start_pack(d["player"])
	var comps: Array = []
	for c in d["companions"]:
		if not (c is Dictionary) or String(c.get("id", "")) == "": continue
		var cd := {"name": "Companion", "level": 1, "attrs": {}, "skills": {}, "inv": [], "eq": {}, "statuses": {}, "muts": {}, "perks": {}, "traits": [], "team": "player", "rad": 0.0, "companion": true, "loyalty": 50}
		for a in Rules.ATTRS: cd["attrs"][a] = 5
		_fix_char(c, cd)
		comps.append(c)
	d["companions"] = comps
	for mid in d["maps"].keys():
		if not (d["maps"][mid] is Dictionary): d["maps"].erase(mid)
		elif d["maps"][mid].has("defz"):
			var md := unpack_def(String(d["maps"][mid]["defz"]))
			d["maps"][mid].erase("defz")
			if not md.is_empty(): d["maps"][mid]["def"] = md
	var cur := String(d["map"])
	if cur == "" or (not d["maps"].get(cur, {}).has("def") and DB.map(cur).is_empty()):
		d["map"] = String(DB.read_json("res://data/start.json", {}).get("map", "eisenheim"))    # the saved map is gone: wake up at the start
		d.erase("pos")
	d["version"] = VERSION
	state.merge(d, true)
	_play_mark = Time.get_ticks_msec()
	changed.emit()
	return true

func _migrate(_d: Dictionary, _from: int) -> void:
	## Steps for old saves. When VERSION is raised because the meaning of a key changed, add one block here:
	## `if _from < 2: ...` (pure additions need nothing, _fill gives them their defaults).
	pass

func _fill(d: Dictionary, defaults: Dictionary) -> void:
	## Every key of `defaults` that is missing in `d`, or holds another kind of value, gets the default; nested dictionaries too.
	for k in defaults:
		var dv = defaults[k]
		var same: bool = d.has(k) and (typeof(d[k]) == typeof(dv) or ((d[k] is int or d[k] is float) and (dv is int or dv is float)))
		if not same: d[k] = dv.duplicate(true) if (dv is Dictionary or dv is Array) else dv
		elif dv is Dictionary: _fill(d[k], dv)

func _fix_char(c: Dictionary, defaults: Dictionary) -> void:
	var had_hp := c.has("hp")
	_fill(c, defaults)
	var inv: Array = []
	for it in c["inv"]:
		if it is Dictionary and DB.items.has(it.get("id", "")):
			if not it.has("n"): it["n"] = 1
			inv.append(it)
	c["inv"] = inv
	for slot in c["eq"].keys():
		var it = c["eq"][slot]
		if not (it is Dictionary) or not DB.items.has(it.get("id", "")): c["eq"].erase(slot)
	if not had_hp: c["hp"] = Rules.max_hp(c)

func _fix(v):
	## JSON turns ints into floats; keep counters integral where it matters.
	if v is Dictionary:
		for k in v:
			var x = v[k]
			if x is float and x == floor(x) and not ["rad", "hunger", "thirst", "fatigue", "x", "y", "fuel"].has(k): v[k] = int(x)
			elif x is Dictionary or x is Array: _fix(x)
	elif v is Array:
		for i in v.size():
			var x = v[i]
			if x is float and x == floor(x): v[i] = int(x)
			elif x is Dictionary or x is Array: _fix(x)

func save_settings(path := SETTINGS_PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))

func load_settings(path := SETTINGS_PATH) -> void:
	## Unknown keys and values of the wrong kind are ignored, numbers are clamped to their range.
	var d = _read_file(path)
	if not (d is Dictionary): return
	for k in d:
		if not settings.has(k): continue
		var cur = settings[k]
		var v = d[k]
		if cur is bool:
			if v is bool: settings[k] = v
		elif (cur is int or cur is float) and (v is int or v is float):
			var r: Array = SETTING_RANGE.get(k, [])
			if r.size() == 2: v = clampf(float(v), float(r[0]), float(r[1]))
			settings[k] = int(round(v)) if cur is int else float(v)
		elif typeof(cur) == typeof(v): settings[k] = v

func apply_settings() -> void:
	## Makes the current settings take effect at once: audio buses, window mode, colour grade of the open map.
	Audio.apply_volumes()
	if DisplayServer.get_name() != "headless" and not quiet_window:
		var win := get_window()
		var full := bool(settings.get("fullscreen", false))
		var is_full: bool = win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
		if full != is_full: win.mode = Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
	if mapview != null and mapview.get("_grade") != null: mapview.get("_grade").visible = bool(settings.get("grade", true))

func difficulty_damage(dmg: int, target: Dictionary) -> int:
	## Combat difficulty (settings "combat"): easy = the party takes 30% less and deals 15% more damage,
	## hard = the party takes 30% more and deals 10% less. Called by Combat for every hit.
	var lv := int(settings.get("combat", 1))
	if lv == 1 or dmg <= 0: return dmg
	var ours: bool = target.get("team", "") == "player" or target.get("companion", false) or target.get("id", "") == "player"
	var k := (0.7 if ours else 1.15) if lv == 0 else (1.3 if ours else 0.9)
	return maxi(1, int(round(dmg * k)))

func text_cps() -> float:
	## Text speed (settings "text_speed") as characters per second for typed-out text; 0 = show at once.
	return [45.0, 240.0, 0.0][clampi(int(settings.get("text_speed", 1)), 0, 2)]

func type_out(label: RichTextLabel) -> void:
	## Text speed: call right after setting or extending `label.text`; the newly added characters are typed out.
	var old = label.get_meta("type_tw") if label.has_meta("type_tw") else null
	if old is Tween and old.is_valid(): old.kill()
	var total := label.get_total_character_count()
	var from := mini(int(label.get_meta("typed", 0)), total)
	label.set_meta("typed", total)
	var cps := text_cps()
	label.visible_characters = -1
	if cps <= 0.0 or total - from < 2: return
	label.visible_characters = from
	var tw := label.create_tween()
	tw.tween_property(label, "visible_characters", total, minf(8.0 if cps < 100.0 else 1.2, (total - from) / cps))    # FAST never takes longer than 1.2 s
	tw.tween_callback(func(): label.visible_characters = -1)
	label.set_meta("type_tw", tw)

# === extensions (append new script API functions above the end marker; one small block per author)
# --- A03 crafting and supplies: craft_at(station), risk(pct, status, dur), repair(slot, pct, refund)
func craft_at(station := "") -> void:
	## Opens the crafting window at a station: "workbench", "chem", "campfire" (several: "workbench,chem"); "" = field crafting.
	ctx["station"] = station
	request.emit("window", "crafting")
func risk(pct: float, status: String, dur := -1) -> void:
	## Consumable side effect: pct % chance that the player gains a status (spoiled food, rough spirits).
	if not chance(pct): return
	add_status(status, dur)
	say("That did not agree with you: %s." % DB.statuses.get(status, {}).get("name", status), "bad")
func repair(slot: String, pct: int, refund := "") -> void:
	## Repair kit effect: restores `pct` condition to the item equipped in `slot` ("weapon" | "armor" | "head").
	## When there is nothing to repair, the consumed kit `refund` (item id) is handed back.
	var it = player.get("eq", {}).get(slot)
	if not (it is Dictionary) or not it.has("cond") or float(it["cond"]) >= 100.0:
		say("Nothing to repair: %s." % ("nothing is equipped there" if not (it is Dictionary) else "it is in perfect condition"), "dim")
		if refund != "" and DB.items.has(refund): add_item(player, make_item(refund, 1))
		return
	it["cond"] = minf(100.0, float(it["cond"]) + pct)
	say("You repair %s to %d%%." % [DB.item_name(it), int(it["cond"])], "good")
	changed.emit()
# --- A23 camps: quest_advance(id, stage)
func quest_advance(id: String, stage: int) -> void:
	## Like quest_set, but only for a quest the player has already started (on_death hooks must not open a quest as "failed").
	if quest(id) > 0: quest_set(id, stage)
# --- A27 dialogue. Queries: talks(), days_since_talk(), voice(n), here_region(), in_region(id), npc_faction(), npc_rep(),
#     npc_standing(), npc_member(), mut_view(), npc_flag(key), npc_num(key), can_trade(), eq_cond(slot), hp_pct(), has_rumour(scope).
#     Effects: npc_set(key, v), npc_rep_add(n), rumour(scope). "npc" is the speaker of the running dialogue (ctx["actor"]).
var _talk_data = null
func talk_data() -> Dictionary:
	## data/rumours.json: rumours per region, how locals describe their region ({about}, {hazard}) and their rulers ({rule}).
	if _talk_data == null:
		var d = DB.read_json("res://data/rumours.json", {})
		_talk_data = d if d is Dictionary else {}
	return _talk_data
func npc() -> Dictionary:
	var a = ctx.get("actor")
	return a if a is Dictionary else {}
func npc_mem() -> Dictionary:
	## What one speaker remembers of the player. Lives in the actor's character dict, so it is saved with the map;
	## talk without a speaker (terminals, triggers) shares one bucket per dialogue id.
	var a := npc()
	if not a.is_empty():
		if not (a.get("mem") is Dictionary): a["mem"] = {}
		return a["mem"]
	if not (state["sim"].get("talk_mem") is Dictionary): state["sim"]["talk_mem"] = {}
	var k := String(ctx.get("dlg", "_"))
	if not state["sim"]["talk_mem"].has(k): state["sim"]["talk_mem"][k] = {}
	return state["sim"]["talk_mem"][k]
func talks() -> int: return int(ctx.get("talks", 0))                    ## earlier conversations with this speaker (0 = first meeting)
func days_since_talk() -> int: return int(ctx.get("since", 0))          ## whole days since the last one (0 on the first meeting)
func voice(n: int) -> int:
	## 0..n-1, always the same for one speaker: people who share a dialogue open and answer differently.
	var a := npc()
	return int(("%s|%s|%s" % [state.get("map", ""), a.get("id", ""), a.get("name", "")]).hash() % maxi(1, n))
func here_region() -> String:
	## Region id of the place the party is in: the map's region, else the location with the map's id, else the nearest centre.
	if mapview != null and is_instance_valid(mapview) and String(mapview.def.get("region", "")) != "": return String(mapview.def["region"])
	var loc: Dictionary = DB.locations.get(String(state.get("map", "")), {})
	if String(loc.get("region", "")) != "": return String(loc["region"])
	var best := ""
	var bd := INF
	var p := Vector2(float(state["world"].get("x", 0.0)), float(state["world"].get("y", 0.0)))
	for id in DB.regions:
		var c = DB.regions[id].get("center")
		if c is Array and c.size() >= 2 and p.distance_to(Vector2(c[0], c[1])) < bd:
			bd = p.distance_to(Vector2(c[0], c[1])); best = id
	return best
func in_region(id: String) -> bool: return here_region() == id
func npc_faction() -> String:
	## The faction the speaker answers to: own key, template, team, the map, the location of the map; "" = nobody.
	var a := npc()
	var cands: Array = [a.get("faction", ""), DB.actors.get(String(a.get("tpl", "")), {}).get("faction", ""), a.get("team", "")]
	if mapview != null and is_instance_valid(mapview):
		cands.append(mapview.def.get("faction", ""))
		cands.append(DB.locations.get(String(mapview.def.get("loc", mapview.def.get("location", ""))), {}).get("faction", ""))
	cands.append(DB.locations.get(String(state.get("map", "")), {}).get("faction", ""))
	for f in cands:
		if f is String and f != "" and DB.factions.has(f): return f
	return ""
func npc_rep() -> int:
	var f := npc_faction()
	return rep(f) if f != "" else 0
func npc_member() -> bool:
	var f := npc_faction()
	return f != "" and member(f)
func npc_standing() -> int:
	## A29 standing of the player with the speaker's faction: -2 Hunted, -1 Distrusted, 0 Neutral .. 4 Exalted (0 for plain folk).
	var f := npc_faction()
	return fac_standing(f) if f != "" else 0
func mut_view() -> int:
	## How the speaker takes the player's visible mutations: -2 revulsion .. 2 reverence; 0 when nothing shows.
	## Built on A08 `mut_reaction(faction)` (attitude of the faction x how much shows; plain folk distrust it).
	var r := mut_reaction(npc_faction())
	if r == 0: return 0
	return clampi(roundi(r / 10.0), -2, 2) if absi(r) >= 10 else signi(r)
func npc_flag(key: String) -> bool:
	var v = npc_mem().get(key, false)
	return v if v is bool else v != null and float(v) != 0.0
func npc_num(key: String) -> float:
	var v = npc_mem().get(key, 0)
	return float(v) if (v is float or v is int or v is bool) else 0.0
func npc_set(key: String, v = true) -> void: npc_mem()[key] = v
func npc_rep_add(n: int) -> void:
	var f := npc_faction()
	if f != "": rep_add(f, n)
func can_trade() -> bool: return npc().get("barter") is Dictionary       ## the speaker has merchant stock (`to: "barter"` makes sense)
func eq_cond(slot: String) -> int:
	## Condition 0..100 of the player's equipped item ("weapon" | "armor" | "head"); 100 when nothing there can wear out.
	var it = player.get("eq", {}).get(slot)
	return int(it["cond"]) if (it is Dictionary and it.has("cond")) else 100
func hp_pct() -> int: return int(100.0 * float(player.get("hp", 0)) / maxf(1.0, float(Rules.max_hp(player))))   ## health in percent
func _rumour_pool(scope: String) -> Array:
	var d := talk_data()
	var regs: Dictionary = d.get("regions", {}) if d.get("regions") is Dictionary else {}
	var here := here_region()
	var src: Array = []
	if scope == "far":                                                   # news from down the road: the four nearest other regions
		var hc = DB.regions.get(here, {}).get("center", [0, 0])
		var others: Array = regs.keys().filter(func(r): return r != here and DB.regions.has(r))
		others.sort_custom(func(a, b): return Vector2(hc[0], hc[1]).distance_to(Vector2(DB.regions[a]["center"][0], DB.regions[a]["center"][1])) < Vector2(hc[0], hc[1]).distance_to(Vector2(DB.regions[b]["center"][0], DB.regions[b]["center"][1])))
		for r in others.slice(0, 4): src.append_array(regs[r].get("rumours", []))
	else:
		src.append_array(regs.get(scope if scope != "" else here, {}).get("rumours", []))
		src.append_array(d.get("any", []))
	var out: Array = []
	for r in src:
		if not (r is Dictionary) or flag("rum_" + String(r.get("id", ""))): continue
		if r.has("if") and not eval(r["if"]): continue
		out.append(r)
	return out
func has_rumour(scope := "") -> bool: return not _rumour_pool(scope).is_empty()
func rumour(scope := "") -> String:
	## Tells one rumour the player has not heard: "" = of this region, "far" = of the neighbouring regions, or a region id.
	## Marks its location on the world map (`discover`; a hidden one only becomes easier to find), runs its `do`, files it under notes; the text goes into {rumour}.
	var pool := _rumour_pool(scope)
	var text := ""
	if scope == "" and randf() < 0.3: text = _fronts().tell()            # what has happened between the sides lately
	if text != "": pass
	elif pool.is_empty():
		var none = talk_data().get("none", [])
		text = String(none[randi() % none.size()]) if (none is Array and not none.is_empty()) else "Nothing you have not heard already."
	else:
		var fresh: Array = pool.filter(func(r): return r.has("loc") and not state["world"]["known"].has(r["loc"]))
		var r: Dictionary = (fresh if not fresh.is_empty() else pool).pick_random()
		state["flags"]["rum_" + String(r.get("id", ""))] = true
		text = String(r.get("text", ""))
		var loc := String(r.get("loc", ""))
		if loc != "" and DB.locations.has(loc):
			if not DB.locations[loc].get("hidden", false): discover(loc)
			elif not state["world"]["known"].has(loc):                # the lair of a boss gets no mark: one has to go and look, but one sees it from further off
				if not (state["world"].get("heard") is Dictionary): state["world"]["heard"] = {}
				state["world"]["heard"][loc] = true
		run(r.get("do"))
		state["notes"].append({"t": state["time"], "text": "Heard in %s: %s" % [DB.regions.get(here_region(), {}).get("name", "the wastes"), fmt(text)]})
		state["stats"]["rumours"] = int(state["stats"].get("rumours", 0)) + 1
	ctx["rumour"] = text
	return text
# --- A25 bosses: minute(), wait_until(hour), dismiss_team(team). The boss framework itself is scripts/world/ext/boss.gd.
func minute() -> int: return int(state["time"]) % 60
func wait_until(h: int) -> void:
	## Lets time pass until the next full hour `h` (0..23): a vigil beside something that only comes at one hour.
	var now := int(state["time"]) % 1440
	var mins := posmod(h * 60 - now, 1440)
	if mins == 0: mins = 1440
	pass_time(mins, false)
	say("You wait. %s." % time_text(), "dim")
func dismiss_team(team: String) -> void:
	## Everybody of an encounter's own team who is not a boss walks off the current map for good (a court that adjourns).
	request.emit("dismiss_team", team)
# --- A29 factions and reputation. The rules live in scripts/systems/factions.gd (`fac_sys()`); rep_add, set_hostile and
#     hostile_to_player above call into it. Standing levels: -2 Hunted, -1 Distrusted, 0 Neutral, 1 Accepted, 2 Trusted,
#     3 Honoured, 4 Exalted (reputation + reaction to visible mutations + what a worn uniform does).
#     Queries: fac_standing(f), fac_rank(f), fac_bounty(f), fac_cost(f, broker), fac_pardon_cost(f), fac_access(f, lvl),
#     fac_disguised(f), fac_seen(f), fac_due(f), fac_issue_due(f), fac_price(buying), fac_cut_ok(f).
#     Effects: fac_join(f), fac_leave(f), fac_crime(f, kind, seen_only), fac_steal(f, item, n), fac_pay(f, broker), fac_cut(f, pct),
#     fac_pardon(f), fac_clear(f), fac_stipend(f), fac_issue(f), fac_meet(f, leader), fac_tell(f) and fac_quote(skip)
#     (both leave their numbers as `{rumour}` for the text of the dialogue node that calls them).
#     Data keys: item `faction` (a uniform), prop `owner` (faction or team: taking from that container in view is theft),
#     actor `faction`, `greets`; factions.json `uniform`, `stipend`, `issue`, `greet`, `join`.
var _fac_script = null
func fac_sys():
	if _fac_script == null: _fac_script = load("res://scripts/systems/factions.gd")
	return _fac_script
func fac_standing(f: String) -> int: return fac_sys().standing(f)              ## -2 .. 4, see above
func fac_rank(f: String) -> int: return fac_sys().rank(f)                      ## member rank 0 .. 4 (0 = no member, or no rank yet)
func fac_bounty(f: String) -> int: return fac_sys().bounty(f)                  ## tokens the faction has set against the player
func fac_cost(f: String, broker := false) -> int: return fac_sys().bounty_cost(f, broker)     ## what settling it costs (a go-between takes a quarter more)
func fac_pardon_cost(f: String) -> int: return fac_sys().pardon_cost(f)        ## price of a bought peace (bounty and reputation back to -40)
func fac_access(f: String, lvl := 1) -> bool: return fac_sys().access(f, lvl)  ## stores, doors, services: standing >= lvl and no open bounty
func fac_disguised(f := "") -> bool:
	## The player wears the colours of faction f (of any faction when f is "") and has not been found out.
	var d: String = fac_sys().disguise()
	return d != "" and (f == "" or d == f)
func fac_seen(f: String) -> bool: return fac_sys().witnessed(f)                ## can one of that faction see the player right now?
func fac_due(f: String) -> int: return fac_sys().stipend_due(f)                ## pay that is waiting for a member
func fac_issue_due(f: String) -> bool: return not fac_sys().issue_due(f).is_empty()
func fac_price(buying := true) -> float: return fac_sys().price_mult(buying)   ## price factor of the trader the player deals with (Rules)
func fac_join(f: String) -> void: fac_sys().join(f)                            ## sets member_<f>, first rank, tells the rivals
func fac_leave(f: String) -> void: fac_sys().leave(f, false)
func fac_crime(f: String, kind: String, seen_only := false) -> void:
	## kind: trespass | theft | false_colours | assault | murder | betrayal. seen_only: it only counts if one of that faction
	## notices (in sight; a sneaking player may get away with it).
	if seen_only: fac_sys().deed(f, kind)
	else: fac_sys().crime(f, kind)
func fac_tell(f: String) -> void: fac_sys().tell(f)                            ## log: reputation, standing, title, bounty, pay waiting
func fac_steal(f: String, item: String, n := 1) -> void: fac_sys().steal(f, item, n)          ## gives the item; a theft if one of them sees it
func fac_pay(f: String, broker := false) -> bool: return fac_sys().pay_bounty(f, broker)
func fac_cut(f: String, pct := 50) -> bool: return fac_sys().cut_bounty(f, pct)               ## talk a bounty down, once
func fac_cut_ok(f: String) -> bool: return fac_sys().can_cut(f)                ## there is a bounty and it has not been talked down yet
func fac_quote(skip := "") -> void: fac_sys().quote(skip)                      ## a go-between's prices for every faction but `skip`, as {rumour}
func fac_pardon(f: String) -> bool: return fac_sys().pardon(f)
func fac_clear(f: String) -> void: fac_sys().clear_bounty(f)                   ## the faction drops the matter (worked off, forgiven)
func fac_stipend(f: String) -> void: fac_sys().claim_stipend(f)
func fac_issue(f: String) -> void: fac_sys().claim_issue(f)
func fac_meet(f: String, leader := false) -> void:
	## The player has dealt with the faction (it gets a dossier in the factions window); leader: and knows who leads it.
	state["flags"]["fac_met_" + f] = true
	if leader: state["flags"]["fac_leader_" + f] = true
# --- A28 quests. The rules live in scripts/systems/quests.gd (`quests()`): tracked quest, counters, deadlines, markers,
# job board, reward table. Queries: quest_tracked(), quest_active(id), quest_failed(id), quest_count(id, key = ''),
# quest_hours_left(id), job_stage(). Effects: quest_track(id), quest_fail(id, text = ''), quest_deadline(id, hours, late_stage = 0),
# reward(tier, faction = '', item = ''), job_event(what). Stage keys in quest data (obj, count, next, hours, late, mark, loc): see quests.gd.
var _quest_script = null
func quests():
	if _quest_script == null: _quest_script = load("res://scripts/systems/quests.gd")
	return _quest_script
func _quest_boot() -> void:
	## Called once from _ready(): stage changes and passing time reach the quest rules without touching quest_set or pass_time.
	quest_changed.connect(func(id): quests().on_quest_changed(id))
	time_passed.connect(func(m): quests().tick(m))
func quest_tracked() -> String: return quests().tracked()                       ## id of the quest shown on the HUD ("" = none)
func quest_active(id: String) -> bool: return quests().is_active(id)            ## started, not done, not failed
func quest_failed(id: String) -> bool: return state["quests"].get(id, {}).get("failed", false)
func quest_count(id: String, key := "") -> int: return quests().count_of(id, key)     ## a counter of the current stage (the first when key is '')
func quest_hours_left(id: String) -> float:
	## Game hours until the deadline of the current stage; -1 when the stage has none.
	var m: int = quests().minutes_left(id)
	return -1.0 if m < 0 else m / 60.0
func quest_track(id: String) -> void: quests().track(id)                        ## '' stops tracking
func quest_fail(id: String, text := "") -> void: quests().fail(id, text)        ## ends an active quest as failed (no "failed" stage needed)
func quest_deadline(id: String, hours: float, late_stage := 0) -> void: quests().set_deadline(id, hours, late_stage)
func reward(tier: int, faction := "", item := "") -> void: quests().reward(tier, faction, item)      ## standard pay for work of difficulty 1..5
func job_event(what: String) -> void: quests().job_event(what)                  ## 'found': the speaker is the missing person of a board job
func job_stage() -> int: return quests().job_stage()                            ## stage of the board job the speaker belongs to
# --- A10 survival and medicine. The rules live in scripts/systems/survival.gd (`sv()`). Effects: rest_at(kind), clinic(price_mult),
# injure(part), sicken(disease, pct), treat_all(). Queries: sick(disease), injured(), need(name), rad(), dependent().
var _sv_scr = null
func sv():
	if _sv_scr == null: _sv_scr = load("res://scripts/systems/survival.gd")
	return _sv_scr
func sv_tick(minutes: int, resting := false) -> void: sv().tick(minutes, resting)          ## called by pass_time
func sv_used(c: Dictionary, id: String, u: Dictionary) -> void: sv().used(c, id, u)         ## called by use_item
func sv_rad() -> void: sv().rad_changed()                                                   ## called by rads
func rest_at(kind := "") -> void:
	## Opens the rest window (sleep or wait). kind: "bed", "tent", "bedroll", "fire", "ground"; "" = the best spot at hand.
	ctx["rest"] = kind
	request.emit("window", "rest")
func clinic(price_mult := 1.0) -> void:
	## Opens the medical window as a doctor's surgery: every treatment for tokens (price_mult 0.5 = half price, 0 = free).
	var who = ctx.get("actor")
	ctx["clinic"] = {"mult": price_mult, "name": String(who.get("name", "")) if who is Dictionary else ""}
	request.emit("window", "medical")
func injure(part := "") -> void: sv().injure(player, part)                                  ## "head", "eyes", "torso", "arms", "legs"; "" = random
func sicken(disease: String, pct := 100.0) -> void: sv().catch_disease(player, disease, pct) ## "rustlung", "cistern", "gnaw", "glowrot"
func treat_all() -> void: sv().heal_all(player)                                             ## a healer mends everything, free
func sick(disease := "") -> bool: return sv().disease_of(player, disease) != ""             ## has this disease ("" = any)
func injured() -> bool: return sv().needs_care(player)                                      ## anything a medic should see
func need(n: String) -> int: return int(player.get(n, 0))                                   ## "hunger", "thirst", "fatigue": 0..100
func rad() -> int: return int(player.get("rad", 0))
func dependent() -> bool: return not sv().dependencies(player).is_empty()
# --- A20 dungeon events, traps and rewards (scripts/world/ext/events.gd, scripts/systems/dungeon_events.gd).
# Query: dun(key). Effects: dun_set(key, v), dun_event(kind, arg), dun_reward(tier, theme, into_container).
func _dun_ext():
	if mapview == null or not is_instance_valid(mapview) or not (mapview.get("ext") is Dictionary): return null
	return mapview.ext.get("events")
func dun(key: String):
	## Event state of the current map: 'de3.fired' (absolute), or a short key inside the dialogue of an event actor.
	var e = _dun_ext()
	if e != null: return e.get_v(key)
	return state["maps"].get(String(state["map"]), {}).get("de", {}).get(key, false)
func dun_set(key: String, v = true) -> void:
	var e = _dun_ext()
	if e != null: e.set_v(key, v)
func dun_event(kind: String, arg := "") -> void:
	## Trap and event actions on the current map: 'disarm' / 'spring' / 'find' (trap prop id), 'reveal_traps',
	## 'ambush' / 'alarm' / 'alarm_off' / 'stalk' (event id), and the outcomes used by the de_* dialogues.
	var e = _dun_ext()
	if e != null: e.fire(kind, arg)
func dun_reward(tier: int, theme := "", into_container := false) -> void:
	## A dungeon reward of tier 1..5 (table, theme pool, a weapon with random perks, sometimes a named unique). With
	## into_container it joins the contents of the container being opened, otherwise the player receives it.
	load("res://scripts/systems/dungeon_events.gd").grant(tier, theme, into_container)
# --- A24 companions. The rules live in scripts/world/ext/companions.gd (`comp_lib()`, static part). Queries: comp_here(id)
# (in the party, on their feet, on this map), comp_known(id) (travelled with the player at some time), comp_waiting(id)
# (told to wait somewhere), loyalty(id).
# Effects: comp_wait(id, on), comp_order(id, order), comp_leave(id, how = 'left' | 'betrayed' | 'dead') (for good, sets
# the flag <id>_<how>), deed(kind, weight): something the player did that the companions present have an opinion on.
# --- travelling traders (scripts/systems/caravans.gd). The car_* functions speak for the caravan of the running
# dialogue's speaker (a trader or one of the guards); with nobody of a caravan speaking they answer 0 / false.
var _car_lib = null
func car_lib():
	if _car_lib == null: _car_lib = load("res://scripts/systems/caravans.gd")
	return _car_lib
func car_id() -> String: return String(npc().get("caravan", ""))
func car_is(id: String) -> bool: return car_id() == id
func car_trust() -> int: return car_lib().trust(car_id()) if car_id() != "" else 0                 ## -3 robbed .. 5
func car_trust_near() -> int: return car_trust()
func car_can_trade() -> bool: return car_id() != "" and car_lib().can_trade(car_id())
func car_robbed() -> bool: return car_id() != "" and int(car_lib().state(car_id()).get("robbed", 0)) > 0
func car_guards() -> int: return car_lib().guards(car_id()).size() if car_id() != "" else 0         ## living guards of the speaker's caravan
func car_on_road() -> bool: return car_id() != "" and String(car_lib().state(car_id()).get("phase", "")) == "road"
func car_can_escort() -> bool: return car_id() != "" and car_lib().can_escort(car_id())
func car_word_out() -> bool: return car_lib().word_out()                                            ## traders pass on that the player robs carts
func car_escort_start() -> void:
	## the party walks with the speaker's cart to its next stop: the world map opens and the journey begins
	if car_id() != "" and car_lib().escort_start(car_id()): call_deferred("world_map")      # after the conversation has closed
func car_rob() -> void:
	if car_id() != "": car_lib().rob(car_id())
func car_fight() -> void:
	## the speaker's caravan goes for its guns
	if car_id() == "": return
	car_lib().on_attacked(car_id())
	start_combat(car_lib().team(car_id()))

var _comp_lib = null
func comp_lib():
	if _comp_lib == null: _comp_lib = load("res://scripts/world/ext/companions.gd")
	return _comp_lib
func comp_here(id: String) -> bool: return comp_lib().here(id)
func comp_known(id: String) -> bool: return not comp_lib().known(id).is_empty()
func comp_waiting(id: String) -> bool: return comp_lib().is_waiting(comp_lib().find(id))
func comp_wait(id: String, on := true) -> void: comp_lib().set_wait(id, on)
func comp_order(id: String, order: String) -> void: comp_lib().set_order(id, order)
func comp_leave(id: String, how := "left") -> void: comp_lib().leave(id, how)
func deed(kind: String, weight := 1.0) -> void: comp_lib().deed(kind, weight)
# --- A16 sites: enter_site(loc_id, level = 0), site_level(), site_loc(), read_lore(id)
func enter_site(loc_id: String, level := 0) -> void:
	## Walks into a world location (hand-made map or generated site, scripts/systems/sites.gd); level > 0 = that underground level.
	if not load("res://scripts/systems/sites.gd").enter(loc_id, level):
		say("%s: there is no way in." % DB.locations.get(loc_id, {}).get("name", loc_id), "dim")
func site_level() -> int:
	## Underground level of the generated site the player is in: 0 on the surface (and on every other map).
	return load("res://scripts/systems/sites.gd").level_of(String(state.get("map", "")))
func site_loc() -> String:
	## World location id of the current map ("" when the map belongs to no location).
	return load("res://scripts/systems/sites.gd").loc_of(String(state.get("map", "")))
func read_lore(id: String) -> void:
	## A story note found in the world: shows the text of a lore entry and files it in the journal.
	var le: Dictionary = DB.lore.get(id, {})
	if le.is_empty(): return
	show_text(String(le.get("title", le.get("name", "Note"))), String(le.get("text", "")))
	lore(id)
# --- A19 puzzles (scripts/systems/puzzles.gd). Effect puzzle(id, part): a map prop that is part of a puzzle was used.
# Conditions: puzzle_gate(id) on a locked door (door.req; shows the puzzle while it is unsolved), puzzle_solved(id).
func puzzle(id: String, part := "") -> void: load("res://scripts/systems/puzzles.gd").use(id, part)
func puzzle_gate(id: String) -> bool: return load("res://scripts/systems/puzzles.gd").gate(id)
func puzzle_solved(id: String) -> bool: return load("res://scripts/systems/puzzles.gd").solved(id)
# --- bunkers (scripts/systems/bunkers.gd). Condition bunker_gate(loc): the numbered door of a bunker lets the player in
# (otherwise it shows what it wants). Effect bunker_prize(loc): a rare weapon joins the case that is being opened.
func bunker_gate(loc: String) -> bool: return load("res://scripts/systems/bunkers.gd").gate(loc)
func bunker_prize(loc: String) -> void: load("res://scripts/systems/bunkers.gd").prize(loc)
# --- A08 mutations (scripts/systems/mutations.gd: data schema, mods, flags, params and hooks are listed at its top).
# `Mut` is the rule module (static functions): G.Mut.has(c, id), G.Mut.p(c, id, key), G.Mut.reaction(faction) ...
# Conditions: mut_stage(id) (1..3, 0 = not active), mut_spec(id), stability() (0..100), mut_tier() (0 stable .. 3),
# mut_reaction(faction) (-30..30: what the people of a faction make of the visible mutations; 0 = nothing shows),
# voice_team(team) / voice_of(actor_id) (Borrowed Voice worn right now). Effects: mutate(id) (offer, can be refused),
# mutagen(cat) (offer a random one, '' = any category), mut_grow(id, n) ('' = every active one), mut_remove(id),
# mut_clinic(price_mult) (opens the mutations window with the surgeon's REMOVE button).
var _mut_scr = null
var Mut:
	get:
		if _mut_scr == null: _mut_scr = load("res://scripts/systems/mutations.gd")
		return _mut_scr
func mut_reaction(faction := "") -> int: return Mut.reaction(faction)
func mut_stage(id: String) -> int: return Mut.stage(player, id)
func mut_spec(id: String) -> String: return String(Mut.mstate(player, id).get("spec", ""))
func stability() -> int: return Rules.stability(player)
func mut_tier() -> int: return Mut.tier(player)
func mutagen(cat := "", refund := "") -> void: Mut.mutagen(cat, refund)
func mut_grow(id := "", n := 25) -> void: Mut.grow_by(id, n)
func mut_remove(id: String) -> bool: return Mut.remove(player, id)
func mut_clinic(mult := 1.0) -> void:
	ctx["mut_clinic"] = mult
	window("mutations")
func voice_team(team: String) -> bool: return String(Mut.voice_now().get("team", "-")) == team
func voice_of(actor_id: String) -> bool: return String(Mut.voice_now().get("id", "-")) == actor_id
# --- A37 mutation quests: mut_offer(id, refund) = the offer of ONE named mutation out of a thing the player holds (a jar,
#     a canteen, a horn cup). Always voluntary; `refund` is the item that comes back when the offer is refused or cannot be made.
func mut_offer(id: String, refund := "") -> void:
	if Mut.offer_request(id, "mutagen" if refund != "" else "script", {"refund": refund}): return
	say("It goes down, and nothing in you answers. You have heard that question before.", "dim")
	if refund != "" and DB.items.has(refund): add_item(player, make_item(refund, 1))
# --- A37: actor_leave(map_id, actor_id) = a hand-placed actor leaves its map for good, wherever the player is at that
#     moment (a deadline may run out three maps away). On the open map this is remove_actor(); an actor a map has already
#     stored is marked removed there, because "gone_<id>" is only read for actors the map has never stored.
func actor_leave(map_id: String, actor_id: String) -> void:
	remove_actor(actor_id)
	var ms = state.get("maps", {}).get(map_id)
	if ms is Dictionary and ms.get("actors") is Dictionary and ms["actors"].has(actor_id): ms["actors"][actor_id] = {"removed": true}
# --- fire (scripts/world/ext/fire.gd): a campfire of the player's own. Effects: campfire_build() (item "wood", USE),
# campfire_feed(), campfire_douse(), campfire_light(), campfire_clear() act on the fire the player is talking to
# (ctx.prop). Query: fire_state() -> "world" (somebody else's fire), "lit", "low" (under an hour left), "cold".
func _fire_ext():
	return mapview.ext.get("fire") if mapview != null and mapview.get("ext") is Dictionary else null
func _fire_prop() -> Dictionary:
	var pd = ctx.get("prop")
	return pd if pd is Dictionary else {}
func campfire_build() -> void:
	var f = _fire_ext()
	if f == null: say("There is nowhere to build a fire here.", "bad")
	else: f.build()
func campfire_feed() -> void:
	var f = _fire_ext()
	if f != null: f.feed(_fire_prop())
func campfire_douse() -> void:
	var f = _fire_ext()
	if f != null: f.douse(_fire_prop())
func campfire_light() -> void:
	var f = _fire_ext()
	if f != null: f.relight(_fire_prop())
func campfire_clear() -> void:
	var f = _fire_ext()
	if f != null: f.clear(_fire_prop())
func fire_state() -> String:
	var f = _fire_ext()
	return String(f.state_of(_fire_prop())) if f != null else "world"

# === end extensions
# === A39 performance (docs/PERFORMANCE.md): quality settings.
# tex_quality 0 half | 1 full (DB.apply_quality, takes effect with the next map), lights 0 simple | 1 full (MapView),
# particles 0 off | 1 few | 2 full (weather in ext/sky.gd, ambience in ext/ambient.gd), lightning 0 soft | 1 full. perf_level(key) is the clamped value.
# The keys are in `settings` while _ready() reads the settings file and while the settings window is open; one that is at
# its default is taken out again, so `settings` holds only what tests/t_save.gd lists plus what the player turned down.
const PERF_SETTINGS := {"tex_quality": [1, 0, 1], "lights": [1, 0, 1], "particles": [2, 0, 2], "lightning": [1, 0, 1]}      # key -> [default, min, max]
func _init() -> void:
	perf_keys(true)
	ready.connect(perf_keys.bind(false), CONNECT_ONE_SHOT)      # after _ready(): the file has been read
func perf_keys(all: bool) -> void:
	## true: every performance key exists (so load_settings() and the settings window accept it). false: defaults are removed.
	for k in PERF_SETTINGS:
		if all:
			if not settings.has(k): settings[k] = int(PERF_SETTINGS[k][0])
		elif settings.has(k) and perf_level(k) == int(PERF_SETTINGS[k][0]): settings.erase(k)
func perf_level(key: String) -> int:
	var r: Array = PERF_SETTINGS.get(key, [0, 0, 0])
	return clampi(int(settings.get(key, r[0])), int(r[1]), int(r[2]))
# --- A40 building shells (scripts/world/ext/shells.gd, scripts/systems/buildings.gd, data/buildings.json).
# Effect: shells(): put it into a map's "on_enter" list when the map uses the shells of assets/roofs/tb_*. It starts the
# map extension that fades a shell when the player steps into the building and hides the interior while it is closed.
func shells() -> void:
	if mapview == null or mapview.ext.has("shells"): return
	var scr = load("res://scripts/world/ext/shells.gd")
	if scr == null: return
	var n: Node = scr.new()
	n.name = "shells"
	mapview.add_child(n)
	mapview.ext["shells"] = n
	n.attach(mapview)

# Effect: zoo(): starts the hours of the Sage Zoo (scripts/world/ext/zoo.gd); in the map's "on_enter". zoo('gate', 'bison') lifts a latch.
func zoo(what := "", arg := "") -> void:
	if mapview == null: return
	if not mapview.ext.has("zoo"):
		var n: Node = load("res://scripts/world/ext/zoo.gd").new()
		n.name = "zoo"
		mapview.add_child(n)
		mapview.ext["zoo"] = n
		n.attach(mapview)
	if what == "gate": mapview.ext["zoo"].gate(arg)

# Drijfmarkt, the town that moves (scripts/systems/drift.gd). Queries: drift_at() = at which of its moorings it lies (0 the mill, 1 the ribs, 2 the
# steeple), drift_next() = where it goes from there, drift_days() = full days until it casts off, drift_count() = how often it has moved.
const Drift := preload("res://scripts/systems/drift.gd")
func drift_at() -> int: return Drift.at("drijfmarkt", float(state["time"]))
func drift_next() -> int: return (drift_at() + 1) % 3
func drift_days() -> int: return int(Drift.left("drijfmarkt", float(state["time"])) / 1440.0)
func drift_count() -> int: return Drift.count("drijfmarkt", float(state["time"]))

# The hedge round Gruenwehr (scripts/systems/wehr.gd; map key "wehr": scripts/world/ext/wehr.gd). Queries: wehr_way() = which of its three ways is
# open (0..2, a new one every morning at five), wehr_left() = hours until it moves, wehr_cut() = somebody has cut a hole into it today.
# Effect: wehr('cut', '<gate>') cuts one open until the morning.
const Wehr := preload("res://scripts/systems/wehr.gd")
func wehr_way() -> int: return Wehr.way(float(state["time"]))
func wehr_left() -> float: return Wehr.left(float(state["time"])) / 60.0
func wehr_cut() -> bool: return int(num("gw_cut")) == Wehr.count(float(state["time"])) + 1
func wehr(what: String, arg := "") -> void:
	if what == "cut":
		var c := float(Wehr.count(float(state["time"])) + 1)
		set_flag("gw_cut_" + arg, c)
		set_flag("gw_cut", c)
	if mapview != null and mapview.ext.has("wehr"): mapview.ext["wehr"].tick()

# The tide (scripts/systems/tide.gd; maps with the key "tide": scripts/world/ext/tide.gd). Queries: sea() = how high it stands in metres,
# ebb() = one can go out to the flats, flood() = it is coming in, tide_at('high') = when it is next high (or 'low') as a clock time.
# Effects: tide('wait') = sit it out on a wreck, tide('high') = let time pass until it is nearly up, tide('bell') = the bell,
# tide('sail') = the Marlin floats (quest wh_salvage), tide('table') = the printed table.
const Tides := preload("res://scripts/systems/tide.gd")
func shore(what := "") -> void:
	## Beaches (scripts/systems/shore.gd), about the thing one has just used: shore('gone') = it is not there any more, shore('boom') = a sea mine.
	var pd = ctx.get("prop")
	if pd is Dictionary and pd.has("id"): set_prop(String(pd["id"]), "removed", true)
	if what != "boom": return
	sfx("explosion")
	shake(16.0)
	set_flag("sh_boomed")
	var n := randi_range(14, 26)
	if int(player.get("hp", 1)) <= n: n = maxi(0, int(player.get("hp", 1)) - 1)      # it leaves one alive, if only just
	hurt(n)
	say("The mine goes up. When you can hear again you are lying four metres further up the beach, and it is raining sand.", "bad")
func sea() -> float: return Tides.level(float(state["time"]))
func ebb() -> bool: return sea() < 0.45
func flood() -> bool: return Tides.rising(float(state["time"]))
func tide_at(which := "high") -> String: return Tides.clock(float(Tides.next_high(float(state["time"])) if which == "high" else Tides.next_low(float(state["time"]))))
func tide(what := "") -> void:
	if what == "table":
		var out := "High and low water, this day and the three after it.\n\n"
		for e in Tides.table(day(), 4): out += "Day %d.  High %s.  Low %s.  Highest %.1f m.\n" % [e["day"], " and ".join(e["high"]), " and ".join(e["low"]), e["top"]]
		show_text("Tide Tables", out)
		return
	if what == "high":
		var n := Tides.until(float(state["time"]), 1.32, false)
		if sea() < 1.3 and n > 0: pass_time(n, false)
		if mapview != null and mapview.ext.has("tide"): mapview.ext["tide"].tick()
		return
	if what == "low":                       # until the sand is dry, wherever one sits
		var m := Tides.until(float(state["time"]), 0.30, true)
		if sea() > 0.32 and m > 0: pass_time(m, false)
		if mapview != null and mapview.ext.has("tide"): mapview.ext["tide"].tick()
		return
	if mapview == null or not mapview.ext.has("tide"): return
	if what == "sail": mapview.ext["tide"].sail("wh_marlin0_")
	elif what == "wait": mapview.ext["tide"].wait()
	elif what == "bell": mapview.ext["tide"].bell()

# --- A38 (gameplay QA). Query: jobs_done(): how many notice board jobs the player has finished, for people who judge
# a stranger by the boards (Colonel Brenner, data/dialogues/a38_main.json).
func jobs_done() -> int:
	var qs = state.get("questsys")
	return int(qs.get("done", 0)) if qs is Dictionary else 0

func only(cond: bool, effect: String, otherwise := "") -> void:
	## An effect with a condition of its own: only(quest('a') < 20, "quest_set('a', 20)"). (An Expression knows no "if ... else".)
	var what := effect if cond else otherwise
	if what != "": run(what)

# ---------------------------------------------------------------- a home of one's own (scripts/systems/homes.gd, docs section 49)
## All of these mean the home whose map one is on; `id` names another one (data/homes.json).
# --- the posts between the factions (scripts/systems/fronts.gd, scripts/world/ext/front.gd)
func _fronts(): return load("res://scripts/systems/fronts.gd")
func op(what := "owner", id := ""): return _fronts().ask(what, id)                   ## "owner" | "str" | "siege" | "fed" | "has" | "target" | "busy" | "news" | "held" ...: of the post one stands in
func op_news() -> void: _fronts().talk["op_news"] = _fronts().tell()                            ## tells one piece of news, into {op_news}
func op_supply() -> void: _fronts().supply(_fronts().here())
func op_attack() -> void: _fronts().attack(_fronts().here())
func op_use(what: String) -> void: _fronts().use(what)
func op_reward() -> void: _fronts().reward(_fronts().owner(_fronts().here()))
func op_thanks() -> void: _fronts().standing(String(_fronts().talk.get("op_own", "")), 4)
func op_do(what: String, arg := "") -> void:                                         ## what the conversation has decided: own | foe | out | parley | raise
	if mapview != null and (mapview.ext as Dictionary).has("front"): mapview.ext["front"].act.call_deferred(what, arg)
func _homes(): return load("res://scripts/systems/homes.gd")
func home(what := "own", id := "") -> bool: return _homes().has(id if id != "" else _homes().here(), what)      ## does it stand ("own" = is the place the player's)
func home_own(id: String, how := "") -> void: _homes().own(id, how)
func home_raid(how: String) -> void:                       ## the conversation at the gate is over: fight | paid | scared (scripts/world/ext/home.gd)
	if mapview != null and (mapview.ext as Dictionary).has("home"): mapview.ext["home"].decide.call_deferred(how)
func hm_off() -> void:                                      ## Signal Box North: the Rail Tax leaves
	set_flag("hm_ott_done")
	if mapview != null and (mapview.ext as Dictionary).has("home"): mapview.ext["home"].tax_leaves.call_deferred()
func hm_minna_off() -> void:
	if mapview != null and (mapview.ext as Dictionary).has("home"): mapview.ext["home"].minna_leaves.call_deferred()
func home_price() -> int:                                   ## what a raid wants for going away again
	var h: String = _homes().here()
	return 0 if h == "" or not home() else 15 * maxi(2, (_homes().state(h)["raid"].get("party", []) as Array).size()) + 5 * level()
func home_force() -> int: return _homes().defence(_homes().here()) if home() else 0
func home_alarm() -> bool: return _homes().alarm(_homes().here())
func home_trophy(k: String) -> bool: return _homes().trophy(_homes().here(), k)
func home_store() -> void:
	var h: String = _homes().here()
	if not home(): say("Empty, except for a uniform button. They are not yours to fill." if h == "sbn" else "Four hooks, two coats. It is not yours to fill.", "dim")
	else: request.emit("loot", {"name": "Lockers", "inv": _homes().store(h)})
func home_book() -> void:
	if home(): window("home")
	elif _homes().here() == "sbn" and flag("hm_ott_done") and (flag("dead_hm_minna") or flag("hm_minna_gone")):
		home_own("sbn", "taken")
		quest_set("hm_roof", 110)
	else: say("It is not your house. Not yet.", "dim")
func home_craft() -> void:
	if home("bench"): craft_at("workbench")
	else: _home_not()
func home_cook() -> void:
	if home("stove"): craft_at("cooking")
	else: _home_not()
func _home_not() -> void: say("It wants some work first. The house book knows what." if home() else "It is not your house. Not yet.", "dim")
func home_water() -> void: _homes().water(_homes().here())
func home_garden() -> void: _homes().garden(_homes().here())
func home_sleep() -> void:
	if home("bed"): rest_at("bed")
