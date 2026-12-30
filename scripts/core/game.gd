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
					out.append_array(roll_loot(id.substr(1)))
				elif DB.items.has(id):
					var n = e[2] if e.size() > 2 else 1
					if n is Array: n = randi_range(int(n[0]), int(n[1]))
					var rar: String = e[3] if e.size() > 3 else ""
					if rar == "" and (DB.item(id).has("weapon") or DB.item(id).has("armor")):
						var lr := randf() * 100.0 - Rules.attr(player, "LCK") - Rules.mod(player, "loot_luck") if not player.is_empty() else 50.0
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
	## slot "" = choose automatically (a second weapon goes to the free weapon2 slot); an explicit slot is honoured
	## but must fit the item (weapons: weapon / weapon2, armour: its own slot).
	var want := slot_for(it)
	if want == "": return false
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
## A save file is the whole `state` as JSON, with `version` and `meta` (what the slot list shows). A small sidecar
## `<slot>.meta` repeats the meta so that listing the slots does not parse every save. Slots: "quicksave" (F5 / F9),
## "autosave" (written after entering a map), "slot01".."slot12" (manual, window `saveload`).
## Files are written under a temporary name and renamed, so a crash while saving cannot destroy an older save.
const SETTINGS_PATH := "user://settings.json"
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
	if not _write_file(save_path(slot), JSON.stringify(state)):
		if not quiet: say("The game could not be saved: the save folder cannot be written.", "bad")
		return false
	_write_file(meta_path(slot), JSON.stringify(state["meta"]))
	if not quiet:
		Audio.sfx("save")
		say("Game saved.", "info")
	return true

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
	if DisplayServer.get_name() != "headless":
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
# === end extensions
