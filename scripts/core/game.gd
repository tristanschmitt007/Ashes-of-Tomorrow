extends Node
## Game state, persistence and the script API used by data files (dialogue, quests, triggers).
## Conditions and effects in JSON are Godot Expression strings evaluated against this node,
## e.g.  "skill('science') >= 40 and flag('met_mara')"   /   "give('medkit', 1)".

signal logged(text: String, kind: String)
signal changed
signal quest_changed(id: String)
signal request(what: String, arg)          # ui / world requests: dialogue, barter, loot, map, window, combat, ending...
signal time_passed(minutes: int)

const SAVE_DIR := "user://saves"
const VERSION := 1
const START_TIME := 4 * 60 + 40            # 04:40 on day 1

var state: Dictionary = {}
var settings := {"music": 0.7, "sfx": 0.8, "amb": 0.6, "survival": 1, "combat": 1, "permadeath_companions": false, "fullscreen": false, "grade": true, "text_speed": 1}
var mapview = null                          # current MapView node (set by it)
var ctx := {}                               # script context: {"actor": char dict of the speaker, "prop": prop dict}
var _expr := {}
var _uid := 1

func _ready() -> void:
	randomize()
	load_settings()
	reset()

func reset() -> void:
	state = {"version": VERSION, "player": {}, "companions": [], "flags": {}, "quests": {}, "rep": {}, "time": START_TIME, "map": "", "spawn": "default",
		"maps": {}, "world": {"x": 0.0, "y": 0.0, "known": {}, "visited": {}, "vehicle": "", "fuel": 0.0}, "karma": 0, "hostile": {}, "stats": {"kills": 0, "quests": 0},
		"notes": [], "bestiary": {}, "lore": {}, "sim": {}, "uid": 1}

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
	return text.replace("{name}", player.get("name", "Wanderer")).replace("{bg}", DB.backgrounds.get(player.get("background", ""), {}).get("name", "drifter"))

func say(text: String, kind := "info") -> void:
	logged.emit(fmt(text), kind)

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
	state["rep"][f] = clampi(rep(f) + n, -100, 100)
	say("%s reputation %s%d." % [DB.factions.get(f, {}).get("name", f.capitalize()), "+" if n >= 0 else "", n], "good" if n >= 0 else "bad")
	changed.emit()
func karma_add(n: int) -> void:
	state["karma"] = int(state["karma"]) + n
func heal(n: int) -> void:
	player["hp"] = mini(Rules.max_hp(player), int(player["hp"]) + n)
	changed.emit()
func hurt(n: int, _dtype := "normal") -> void:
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
func mutate(id: String) -> void: request.emit("mutation_offer", id)
func grant_mut(id: String) -> bool: return learn_mutation(player, id)
func add_companion(id: String) -> void:
	if companion(id): return
	if state["companions"].size() >= 2:
		say("You cannot lead more than two companions."); return
	var c: Dictionary = make_char(id)
	c["team"] = "player"
	c["companion"] = true
	c["loyalty"] = 50
	state["companions"].append(c)
	say("%s joins you." % c["name"], "good")
	request.emit("companion_joined", id)
	changed.emit()
func remove_companion(id: String) -> void:
	for c in state["companions"]:
		if c.get("id", "") == id:
			state["companions"].erase(c)
			say("%s leaves your group." % c["name"])
			request.emit("companion_left", id)
			break
	changed.emit()
func loyalty(id: String, n := 0) -> int:
	for c in state["companions"]:
		if c.get("id", "") == id:
			c["loyalty"] = clampi(int(c.get("loyalty", 50)) + n, 0, 100)
			return int(c["loyalty"])
	return 0
func goto_map(map_id: String, spawn := "default") -> void: request.emit("map", {"map": map_id, "spawn": spawn})
func world_map() -> void: request.emit("worldmap", null)
func barter(merchant_id := "") -> void: request.emit("barter", merchant_id)
func dialogue(id: String) -> void: request.emit("dialogue", {"id": id})
func start_combat(team := "") -> void: request.emit("combat", team)
func set_hostile(team: String, v := true) -> void:
	state["hostile"][team] = v
func sfx(id: String) -> void: Audio.sfx(id)
func music(id: String) -> void: Audio.music(id)
func note(text: String) -> void:
	state["notes"].append({"t": state["time"], "text": fmt(text)})
func lore(id: String) -> void:
	if not state["lore"].has(id):
		state["lore"][id] = true
		say("Lore entry added: %s" % DB.lore.get(id, {}).get("name", id), "quest")
func discover(loc: String) -> void:
	if not state["world"]["known"].has(loc):
		state["world"]["known"][loc] = true
		say("Marked on your map: %s" % DB.locations.get(loc, {}).get("name", loc), "quest")
func ending(id: String) -> void: request.emit("ending", id)
func window(name: String) -> void: request.emit("window", name)
func show_text(title: String, text: String) -> void: request.emit("text", {"title": title, "text": fmt(text)})
func spawn(tpl: String, x: int, y: int, team := "") -> void: request.emit("spawn", {"tpl": tpl, "x": x, "y": y, "team": team})
func kill(actor_id: String) -> void: request.emit("kill", actor_id)
func remove_actor(actor_id: String) -> void: request.emit("remove_actor", actor_id)
func set_prop(prop_id: String, key: String, value) -> void: request.emit("set_prop", {"id": prop_id, "key": key, "value": value})
func unlock(prop_id: String) -> void: set_prop(prop_id, "lock", 0)
func shake(amount := 6.0) -> void: request.emit("shake", amount)
func weather(kind: String) -> void: request.emit("weather", kind)
func train(s: String, n: int) -> void:
	if player.has("skill_pts"):
		player["skill_pts"][s] = int(player["skill_pts"].get(s, 0)) + n
		say("%s increased by %d." % [DB.skills.get(s, {}).get("name", s), n], "good")
func perk(id: String) -> void:
	player["perks"][id] = int(player["perks"].get(id, 0)) + 1
	say("You gain the perk %s." % DB.perks.get(id, {}).get("name", id), "good")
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
	for k in ["hp_max", "ap_max", "ac_base", "natural", "mods", "flags", "sprite", "portrait", "hair", "hair_color", "ai", "xp", "tags", "sfx", "dialogue", "barter", "scale", "light", "morale", "boss", "tint"]:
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
	c["hp"] = Rules.max_hp(c)
	return c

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
		player["unspent_skill"] = int(player["unspent_skill"]) + Rules.skill_points_per_level(player)
		if int(player["level"]) % 2 == 0: player["unspent_perk"] = int(player["unspent_perk"]) + 1
		player["hp"] = Rules.max_hp(player)
		say("You reach level %d." % int(player["level"]), "good")
		Audio.sfx("level_up")
		for c in state["companions"]:
			c["level"] = int(c["level"]) + 1
			c["hp_max"] = int(c.get("hp_max", Rules.max_hp(c))) + 4 + Rules.attr(c, "END") / 2
			for s in c["skills"]: c["skills"][s] = int(c["skills"][s]) + 3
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
	c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))
	changed.emit()
	return true

# ---------------------------------------------------------------- items
func make_item(id: String, n := 1, min_rarity := "") -> Dictionary:
	var d: Dictionary = DB.item(id)
	var it := {"id": id, "n": n}
	if d.has("weapon") or d.has("armor"):
		it["cond"] = 100
		it["uid"] = new_uid()
		var rar: String = d.get("rarity", "common")
		if min_rarity != "" and Rules.RARITY.find(min_rarity) > Rules.RARITY.find(rar): rar = min_rarity
		if rar != d.get("rarity", "common"): it["rarity"] = rar
		var count: int = {"rare": 1, "epic": 2, "legendary": 3}.get(rar, 0)
		if count > 0 and not d.get("fixed", false): it["affixes"] = roll_affixes(d, count)
	return it

func roll_affixes(d: Dictionary, count: int) -> Array:
	var kind := "weapon" if d.has("weapon") else "armor"
	var pool: Array = []
	for a in DB.affixes:
		var ad: Dictionary = DB.affixes[a]
		if ad.get("for", "weapon") != kind: continue
		if ad.has("only"):
			var wd: Dictionary = d.get("weapon", {})
			var ok := false
			for o in ad["only"]:
				if o == "melee" and (String(wd.get("ammo", "")) == "" and int(wd.get("range", 1)) <= 2): ok = true
				if o == "ranged" and String(wd.get("ammo", "")) != "": ok = true
				if o == wd.get("skill", ""): ok = true
			if not ok: continue
		pool.append(a)
	pool.shuffle()
	var out: Array = []
	var pre := false
	var suf := false
	for a in pool:
		var is_suf: bool = DB.affixes[a].get("suffix", false)
		if is_suf and suf and out.size() < 2: continue
		if not is_suf and pre and out.size() < 2: continue
		out.append(a)
		if is_suf: suf = true
		else: pre = true
		if out.size() >= count: break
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
					out.append_array(roll_loot(id.substr(1)))
				elif DB.items.has(id):
					var n = e[2] if e.size() > 2 else 1
					if n is Array: n = randi_range(int(n[0]), int(n[1]))
					var rar: String = e[3] if e.size() > 3 else ""
					if rar == "" and (DB.item(id).has("weapon") or DB.item(id).has("armor")):
						var lr := randf() * 100.0 - Rules.attr(player, "LCK") if not player.is_empty() else 50.0
						if lr < 2: rar = "legendary"
						elif lr < 7: rar = "epic"
						elif lr < 18: rar = "rare"
					out.append(make_item(id, int(n), rar))
				break
	for e in t.get("always", []):
		if DB.items.has(e[0]): out.append(make_item(e[0], int(e[1]) if e.size() > 1 else 1))
	return out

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
	return ""

func equip(c: Dictionary, it: Dictionary, slot := "") -> bool:
	if slot == "": slot = slot_for(it)
	if slot == "": return false
	var d: Dictionary = DB.item(it["id"])
	if d.has("weapon") and Rules.attr(c, "STR") < int(d["weapon"].get("str", 0)) - 2:
		if c == player: say("You are not strong enough to handle the %s." % d.get("name", "weapon"), "bad")
		return false
	if slot == "weapon" and c["eq"].get("weapon") is Dictionary and not (c["eq"].get("weapon2") is Dictionary):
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
	changed.emit()

func swap_weapons(c: Dictionary) -> void:
	var a = c["eq"].get("weapon")
	var b = c["eq"].get("weapon2")
	if b is Dictionary: c["eq"]["weapon"] = b
	else: c["eq"].erase("weapon")
	if a is Dictionary: c["eq"]["weapon2"] = a
	else: c["eq"].erase("weapon2")
	changed.emit()

func use_item(c: Dictionary, it: Dictionary) -> bool:
	## Consumables: item def "use": {"heal":n, "rad":-n, "food":n, "water":n, "cure":[...], "status":[[id,dur]], "do":[...], "sfx":""}
	var d: Dictionary = DB.item(it["id"])
	var u: Dictionary = d.get("use", {})
	if u.is_empty():
		if d.has("text"):
			request.emit("text", {"title": d.get("name", ""), "text": fmt(d["text"])})
			if d.has("read_do") and not flag("read_" + it["id"]):
				set_flag("read_" + it["id"]); run(d["read_do"])
			return true
		return false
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
	if u.has("addict") and c == player and randf() * 100.0 < float(u["addict"]) - Rules.attr(c, "WIL") * 2:
		status_add(c, "addicted", 2000); say("You crave more. You have become addicted.", "bad")
	if c == player and u.has("do"): run(u["do"])
	Audio.sfx(u.get("sfx", "pickup"))
	remove_inst(c, it, 1)
	return true

# ---------------------------------------------------------------- time, survival
func pass_time(minutes: int, resting := false) -> void:
	if minutes <= 0: return
	state["time"] = int(state["time"]) + minutes
	var h := minutes / 60.0
	var lvl := int(settings["survival"])
	for c in party():
		if int(c["hp"]) <= 0: continue
		var regen := h * (Rules.attr(c, "END") / 3.0 + Rules.mod(c, "regen")) * (3.0 if resting else 0.5)
		c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + int(regen))
	if lvl > 0:
		var k := 0.6 if lvl == 1 else 1.0
		player["hunger"] = minf(100.0, float(player["hunger"]) + h * 2.2 * k * (1.0 + Rules.mod(player, "hunger_pct") / 100.0))
		player["thirst"] = minf(100.0, float(player["thirst"]) + h * 3.2 * k * (1.0 + Rules.mod(player, "thirst_pct") / 100.0))
		player["fatigue"] = maxf(0.0, minf(100.0, float(player["fatigue"]) + h * (-12.0 if resting else 2.6 * k)))
		_survival_status("hungry", float(player["hunger"]) > 60)
		_survival_status("thirsty", float(player["thirst"]) > 60)
		_survival_status("tired", float(player["fatigue"]) > 70)
		if float(player["hunger"]) >= 100 or float(player["thirst"]) >= 100:
			player["hp"] = int(player["hp"]) - maxi(1, int(h * 2))
			if int(player["hp"]) <= 0: request.emit("player_dead", null)
	if resting and Rules.has_flag(player, "spare_heart"): state["flags"]["spare_heart_used"] = false
	if resting: state["flags"]["bone_bloom_used"] = false
	var r := float(player.get("rad", 0))
	_survival_status("irradiated", r > 150)
	time_passed.emit(minutes)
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
	return DB.factions.get(team, {}).get("hostile", false) or ["raiders", "beasts", "hollows", "machines", "hostile"].has(team)

func teams_hostile(a: String, b: String) -> bool:
	if a == b: return false
	if a == "player": return hostile_to_player(b)
	if b == "player": return hostile_to_player(a)
	var ha := hostile_to_player(a)
	var hb := hostile_to_player(b)
	return ha != hb

# ---------------------------------------------------------------- save / load
func save_path(slot: String) -> String: return "%s/%s.json" % [SAVE_DIR, slot]

func save_game(slot: String) -> bool:
	if mapview and mapview.has_method("store_state"): mapview.store_state()
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	state["version"] = VERSION
	state["meta"] = {"name": player.get("name", ""), "level": player.get("level", 1), "time": time_text(), "map": DB.map(state["map"]).get("name", state["map"]), "real": Time.get_datetime_string_from_system(false, true)}
	var f := FileAccess.open(save_path(slot), FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(state))
	f.close()
	Audio.sfx("save")
	say("Game saved.", "info")
	return true

func list_saves() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(SAVE_DIR): return out
	for f in DirAccess.get_files_at(SAVE_DIR):
		if not f.ends_with(".json"): continue
		var d = DB.read_json(SAVE_DIR + "/" + f)
		if d is Dictionary and d.has("meta"):
			out.append({"slot": f.get_basename(), "meta": d["meta"], "mtime": FileAccess.get_modified_time(SAVE_DIR + "/" + f)})
	out.sort_custom(func(a, b): return a["mtime"] > b["mtime"])
	return out

func load_game(slot: String) -> bool:
	var d = DB.read_json(save_path(slot))
	if not (d is Dictionary) or not d.has("player"): return false
	reset()
	_fix(d)
	state.merge(d, true)
	changed.emit()
	return true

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

func save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))

func load_settings() -> void:
	var d = DB.read_json("user://settings.json")
	if d is Dictionary:
		for k in d:
			if settings.has(k): settings[k] = d[k]
