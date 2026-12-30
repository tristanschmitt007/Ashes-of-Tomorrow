extends Node
## Weapons, armour, affixes and the combat formulas.  Headless, no map:
##   timeout 120 ~/tools/godot --headless --path . -- --test=t_rules
## Prints FAIL lines for every broken expectation and "RULES OK" only when there is none.
## Problems in item files that do not belong to the arsenal (other authors) are printed as WARN and do not fail the test.
var main

const MY_FILES := ["res://data/items/weapons.json", "res://data/items/armor.json", "res://data/items/ammo.json", "res://data/items/core.json"]
const SPRITES := ["w_pistol", "w_rifle", "w_blade", "w_club", "w_heavy", "w_energy"]
const DTYPES := ["normal", "blunt", "fire", "energy", "electric", "poison", "psychic", "cold", "explosive"]
const WEAPON_SKILLS := ["pistols", "rifles", "heavy", "energy", "melee", "unarmed", "explosives"]
const WEAPON_KEYS := ["skill", "dmg", "ap", "range", "ammo", "mag", "burst", "dtype", "pen", "crit", "acc", "status", "status_chance", "blast",
	"flags", "sfx", "sprite", "str", "vs", "leech", "crit_mult", "mods"]
const WEAPON_FLAGS := ["thrown", "scoped", "close", "blast", "explosive"]
const AFFIX_WEAPON_KEYS := ["dmg_pct", "dmg", "ap", "crit", "pen", "acc", "range", "mag", "mag_pct", "dtype", "status", "status_chance", "flags",
	"burst", "leech", "vs", "crit_mult"]
const AFFIX_KEYS := ["name", "suffix", "for", "only", "not", "group", "desc", "weapon", "mods", "weight_pct"]
const ONLY_WORDS := ["melee", "ranged", "ammo", "burst", "armor", "head"]
const VS_TAGS := ["human", "beast", "animal", "mutant", "machine", "robot", "living"]
const MOD_KEYS := ["skill_points", "max_hp", "max_hp_pct", "ap", "ap_first_round", "ap_move", "ap_aimed", "ac", "taken_pct", "dmg_pct", "melee_dmg",
	"to_hit", "to_hit_melee", "to_hit_ranged", "aim_pct", "crit", "crit_mult", "sneak_dmg_pct", "sequence", "sight", "bright_penalty", "carry",
	"carry_pct", "regen", "rad_resist", "med_pct", "hunger_pct", "thirst_pct", "price_pct", "xp_pct", "wear_pct", "stability", "mut_slots", "leech"]

var fails: Array = []
var warns: Array = []
var checks := 0
var mine := {}

func ok(cond: bool, msg: String, item_id := "") -> void:
	checks += 1
	if cond: return
	if item_id != "" and not mine.has(item_id): warns.append(msg)
	else: fails.append(msg)

func _ready() -> void:
	await get_tree().process_frame
	seed(31700)
	G.reset()
	G.state["player"] = G.new_player({"name": "Tester"})
	for f in MY_FILES:
		var d = DB.read_json(f, {})
		ok(d is Dictionary and not d.is_empty(), "cannot read " + f)
		if d is Dictionary:
			for k in d: mine[k] = true
	ok(not DB.read_json("res://data/affixes.json", {}).is_empty(), "cannot read data/affixes.json")
	_check_weapons()
	_check_armor()
	_check_affixes()
	_check_counts()
	_check_rolling()
	_check_affix_effects()
	_check_formulas()
	_check_thrown()
	for w in warns: print("WARN ", w)
	for f in fails: print("FAIL ", f)
	print("checks=%d fails=%d warns=%d" % [checks, fails.size(), warns.size()])
	if fails.is_empty(): print("RULES OK")
	get_tree().quit()

# ---------------------------------------------------------------- helpers
func _icon_ok(id: String) -> bool:
	return FileAccess.file_exists("res://assets/ui/icons/%s.png" % DB.items[id].get("icon", id))

func _mod_key_ok(k: String) -> bool:
	if MOD_KEYS.has(k): return true
	if k.begins_with("attr_"): return Rules.ATTRS.has(k.substr(5))
	if k.begins_with("skill_"): return k == "skill_all" or DB.skills.has(k.substr(6))
	if k.begins_with("dr_") or k.begins_with("dt_"): return k.substr(3) == "all" or DTYPES.has(k.substr(3))
	if k.begins_with("taken_pct_"): return DTYPES.has(k.substr(10))
	if k.begins_with("dmg_pct_"): return DB.skills.has(k.substr(8))
	if k.begins_with("dmg_vs_"): return Rules.VS_TAGS.has(k.substr(7))
	return false

func _weapon_ids() -> Array:
	var out: Array = []
	for id in DB.items:
		if DB.items[id].has("weapon"): out.append(id)
	out.sort()
	return out

func _armor_ids() -> Array:
	var out: Array = []
	for id in DB.items:
		if DB.items[id].has("armor"): out.append(id)
	out.sort()
	return out

func _player(level: int, attr_v: int, pts: int, tags: Array = []) -> Dictionary:
	var p := G.new_player({"name": "Dummy L%d" % level})
	p["level"] = level
	for a in Rules.ATTRS: p["attrs"][a] = attr_v
	for s in WEAPON_SKILLS: p["skill_pts"][s] = pts
	p["tags"] = tags
	p["hp"] = Rules.max_hp(p)
	return p

func _arm(c: Dictionary, id: String) -> Dictionary:
	var it := G.make_item(id, 1)
	it.erase("affixes")                 # rare base items always roll one; the formula checks want the plain weapon
	c["eq"]["weapon"] = it
	return it

func _mean_damage(att: Dictionary, def: Dictionary, n := 300, ctx: Dictionary = {}) -> Dictionary:
	var sum := 0.0
	var mx := 0
	var mn := 1 << 30
	for i in n:
		var r := Rules.roll_damage(att, def, "torso", ctx)
		sum += int(r["dmg"])
		mx = maxi(mx, int(r["dmg"]))
		mn = mini(mn, int(r["dmg"]))
	return {"mean": sum / n, "max": mx, "min": mn}

# ---------------------------------------------------------------- data: weapons
func _check_weapons() -> void:
	for id in _weapon_ids():
		var d: Dictionary = DB.items[id]
		var w: Dictionary = d["weapon"]
		ok(d.get("type", "") == "weapon", "%s: type must be weapon" % id, id)
		ok(String(d.get("name", "")) != "" and String(d.get("desc", "")) != "", "%s: name and desc" % id, id)
		ok(d.has("weight") and d.has("value") and float(d.get("value", 0)) > 0, "%s: weight and value" % id, id)
		ok(_icon_ok(id), "%s: icon '%s' not in assets/ui/icons" % [id, d.get("icon", id)], id)
		for k in w: ok(WEAPON_KEYS.has(k), "%s: unknown weapon key '%s'" % [id, k], id)
		ok(WEAPON_SKILLS.has(w.get("skill", "")) and DB.skills.has(w.get("skill", "")), "%s: skill '%s'" % [id, w.get("skill", "")], id)
		var dm = w.get("dmg", [])
		ok(dm is Array and dm.size() == 2 and int(dm[0]) >= 1 and int(dm[1]) >= int(dm[0]), "%s: dmg range" % id, id)
		ok(int(w.get("ap", 0)) >= 2 and int(w.get("ap", 0)) <= 8, "%s: ap %s outside 2..8" % [id, w.get("ap")], id)
		ok(int(w.get("range", 0)) >= 1 and int(w.get("range", 0)) <= 50, "%s: range" % id, id)
		ok(DTYPES.has(w.get("dtype", "normal")), "%s: dtype" % id, id)
		ok(FileAccess.file_exists("res://assets/audio/sfx/%s.ogg" % w.get("sfx", "swing")), "%s: sfx '%s' missing" % [id, w.get("sfx", "")], id)
		var thrown := Rules.is_thrown(d)
		if w.has("sprite"): ok(SPRITES.has(w["sprite"]), "%s: sprite '%s'" % [id, w["sprite"]], id)
		else: ok(thrown or w.get("skill", "") == "unarmed", "%s: sprite missing" % id, id)
		var ammo := String(w.get("ammo", ""))
		if ammo != "":
			ok(DB.items.has(ammo) and DB.items[ammo].get("type", "") == "ammo", "%s: ammo '%s' is not an ammo item" % [id, ammo], id)
			ok(int(w.get("mag", 0)) >= 1, "%s: mag missing" % id, id)
			if int(w.get("burst", 0)) > 1: ok(int(w["mag"]) >= int(w["burst"]), "%s: mag smaller than burst" % id, id)
		else:
			ok(int(w.get("burst", 0)) <= 1, "%s: burst without ammo" % id, id)
		if w.has("status"): ok(DB.statuses.has(w["status"]), "%s: status '%s'" % [id, w["status"]], id)
		for f in w.get("flags", []): ok(WEAPON_FLAGS.has(f), "%s: unknown flag '%s'" % [id, f], id)
		for t in w.get("vs", {}): ok(VS_TAGS.has(t), "%s: unknown vs tag '%s'" % [id, t], id)
		for k in w.get("mods", {}): ok(_mod_key_ok(k), "%s: unknown wielder mod '%s'" % [id, k], id)
		if d.get("rarity", "") == "unique": ok(d.get("fixed", false), "%s: unique without fixed" % id, id)
		ok(Rules.RARITY.has(d.get("rarity", "common")), "%s: rarity" % id, id)
		# effective stats and tooltip must build without errors
		var inst := G.make_item(id, 1)
		var eff := Rules.weapon_of(inst)
		ok(eff["melee"] == (ammo == "" and int(w.get("range", 1)) <= 2), "%s: melee flag" % id, id)
		if w.has("blast"): ok(eff["flags"].has("blast") and int(eff["radius"]) == int(w["blast"]), "%s: blast not normalised" % id, id)
		ok(UI.item_tooltip(inst).find(d.get("name", "?")) >= 0, "%s: tooltip" % id, id)
	for id in DB.items:
		var d: Dictionary = DB.items[id]
		if d.get("type", "") == "ammo":
			ok(_icon_ok(id), "%s: ammo icon missing" % id, id)
			ok(String(d.get("name", "")) != "" and d.has("weight") and d.has("value"), "%s: ammo fields" % id, id)

# ---------------------------------------------------------------- data: armour
func _check_armor() -> void:
	for id in _armor_ids():
		var d: Dictionary = DB.items[id]
		var a: Dictionary = d["armor"]
		ok(d.get("type", "") == "armor", "%s: type must be armor" % id, id)
		ok(String(d.get("name", "")) != "" and String(d.get("desc", "")) != "" and d.has("weight") and d.has("value"), "%s: fields" % id, id)
		ok(_icon_ok(id), "%s: icon '%s' not in assets/ui/icons" % [id, d.get("icon", id)], id)
		ok(["armor", "head"].has(a.get("slot", "")), "%s: slot" % id, id)
		ok(not (a.get("mods", {}) as Dictionary).is_empty(), "%s: no mods" % id, id)
		for k in a.get("mods", {}): ok(_mod_key_ok(k), "%s: unknown mod '%s'" % [id, k], id)
		if d.get("rarity", "") == "unique": ok(d.get("fixed", false), "%s: unique without fixed" % id, id)
		var c := _player(1, 5, 0)
		c["eq"][a["slot"]] = G.make_item(id, 1)
		for t in DTYPES:
			ok(Rules.resist(c, t) <= 85.0 and Rules.resist(c, t) >= -100.0, "%s: resist %s out of bounds" % [id, t], id)
		ok(Rules.ac(c) >= 0 and Rules.ac(c) <= 30, "%s: ac out of bounds" % id, id)
		ok(UI.item_tooltip(c["eq"][a["slot"]]).find(d.get("name", "?")) >= 0, "%s: tooltip" % id, id)

# ---------------------------------------------------------------- data: affixes
func _check_affixes() -> void:
	var names := {}
	for id in DB.affixes:
		var ad: Dictionary = DB.affixes[id]
		for k in ad: ok(AFFIX_KEYS.has(k), "affix %s: unknown key '%s'" % [id, k])
		ok(String(ad.get("name", "")) != "" and String(ad.get("desc", "")) != "", "affix %s: name and desc" % id)
		ok(not names.has(ad.get("name", "")), "affix %s: duplicate name '%s'" % [id, ad.get("name", "")])
		names[ad.get("name", "")] = true
		ok(["weapon", "armor"].has(ad.get("for", "")), "affix %s: for" % id)
		ok(ad.get("suffix", false) == String(ad.get("name", "")).begins_with("of "), "affix %s: suffix names start with 'of', prefixes do not" % id)
		var has_effect := false
		for k in ad.get("weapon", {}):
			has_effect = true
			ok(ad.get("for", "") == "weapon", "affix %s: weapon block on an armour affix" % id)
			ok(AFFIX_WEAPON_KEYS.has(k), "affix %s: unknown weapon key '%s'" % [id, k])
		for k in ad.get("mods", {}):
			has_effect = true
			ok(_mod_key_ok(k), "affix %s: unknown mod '%s'" % [id, k])
		if float(ad.get("weight_pct", 0)) != 0.0: has_effect = true
		ok(has_effect, "affix %s: no effect" % id)
		var wm: Dictionary = ad.get("weapon", {})
		if wm.has("status"): ok(DB.statuses.has(wm["status"]), "affix %s: status" % id)
		if wm.has("dtype"): ok(DTYPES.has(wm["dtype"]), "affix %s: dtype" % id)
		for t in wm.get("vs", {}): ok(VS_TAGS.has(t), "affix %s: vs tag" % id)
		for o in (ad.get("only", []) as Array) + (ad.get("not", []) as Array):
			ok(ONLY_WORDS.has(o) or WEAPON_SKILLS.has(o), "affix %s: unknown restriction '%s'" % [id, o])
		# every affix must be able to appear on something
		var fits := 0
		for iid in DB.items:
			var d: Dictionary = DB.items[iid]
			if (d.has("weapon") or d.has("armor")) and not d.get("fixed", false) and not Rules.is_thrown(d) and Rules.affix_fits(ad, d): fits += 1
		ok(fits >= 2, "affix %s: fits only %d items" % [id, fits])

func _check_counts() -> void:
	var w := 0
	var uniq := 0
	var by_skill := {}
	var burst := 0
	var blast := 0
	var dts := {}
	for id in _weapon_ids():
		var d: Dictionary = DB.items[id]
		w += 1
		if d.get("rarity", "") == "unique": uniq += 1
		by_skill[d["weapon"]["skill"]] = int(by_skill.get(d["weapon"]["skill"], 0)) + 1
		if int(d["weapon"].get("burst", 0)) > 1: burst += 1
		if int(d["weapon"].get("blast", 0)) > 0: blast += 1
		dts[d["weapon"].get("dtype", "normal")] = true
	ok(w >= 60, "only %d weapons" % w)
	ok(uniq >= 10, "only %d unique weapons" % uniq)
	ok(DB.items.has("alien_emitter") and DB.items["alien_emitter"].get("fixed", false), "alien_emitter missing")
	for s in WEAPON_SKILLS: ok(int(by_skill.get(s, 0)) >= 3, "skill %s has only %d weapons" % [s, int(by_skill.get(s, 0))])
	ok(burst >= 5 and blast >= 4, "burst %d / blast %d weapons" % [burst, blast])
	for t in ["fire", "energy", "electric", "explosive", "blunt"]: ok(dts.has(t), "no weapon with damage type " + t)
	var arm := 0
	var head := 0
	for id in _armor_ids():
		if DB.items[id]["armor"]["slot"] == "head": head += 1
		else: arm += 1
	ok(arm + head >= 25 and head >= 8, "armour %d + headgear %d" % [arm, head])
	var n := {"weapon": [0, 0], "armor": [0, 0]}
	for id in DB.affixes:
		var ad: Dictionary = DB.affixes[id]
		n[ad["for"]][1 if ad.get("suffix", false) else 0] += 1
	ok(DB.affixes.size() >= 50, "only %d affixes" % DB.affixes.size())
	ok(n["weapon"][0] >= 8 and n["weapon"][1] >= 8 and n["armor"][0] >= 8 and n["armor"][1] >= 8, "affix spread %s" % str(n))
	print("COUNT weapons=%d unique=%d by_skill=%s burst=%d blast=%d armour=%d head=%d affixes=%d %s" % [w, uniq, str(by_skill), burst, blast, arm, head, DB.affixes.size(), str(n)])

# ---------------------------------------------------------------- affix rolling
func _check_rolling() -> void:
	var want := {"rare": 1, "epic": 2, "legendary": 3}
	var samples: Array = []
	var seen := {}
	for id in _weapon_ids() + _armor_ids():
		var d: Dictionary = DB.items[id]
		if d.get("fixed", false):
			for r in ["rare", "epic", "legendary"]:
				var u := G.make_item(id, 1, r)
				ok(not u.has("affixes") and Rules.item_rarity(u) == d.get("rarity", "common"), "%s: a fixed item rolled affixes or changed rarity" % id, id)
				ok(DB.item_name(u) == d["name"], "%s: unique name changed" % id, id)
			continue
		if Rules.is_thrown(d):
			var t := G.make_item(id, 3, "legendary")
			ok(not t.has("affixes") and not t.has("uid") and not t.has("cond") and int(t["n"]) == 3, "%s: thrown weapons must stack and never roll" % id, id)
			continue
		ok(not G.make_item(id, 1).has("affixes") or ["rare", "epic", "legendary"].has(d.get("rarity", "common")), "%s: common item with affixes" % id, id)
		for r in want:
			for i in 12:
				var it := G.make_item(id, 1, r)
				var base_r: String = d.get("rarity", "common")
				var eff_r: String = r if Rules.RARITY.find(r) > Rules.RARITY.find(base_r) else base_r
				var n: int = {"rare": 1, "epic": 2, "legendary": 3}.get(eff_r, 0)
				var af: Array = it.get("affixes", [])
				ok(af.size() == n, "%s %s: %d affixes, wanted %d" % [id, r, af.size(), n], id)
				ok(Rules.item_rarity(it) == eff_r, "%s %s: rarity %s" % [id, r, Rules.item_rarity(it)], id)
				var groups: Array = []
				var pre := 0
				var suf := 0
				for a in af:
					seen[a] = true
					ok(af.count(a) == 1, "%s: affix %s twice" % [id, a], id)
					ok(DB.affixes.has(a) and Rules.affix_fits(DB.affixes[a], d), "%s: affix %s does not fit" % [id, a], id)
					var g = DB.affixes[a].get("group", [])
					for x in (g if g is Array else [g]):
						ok(not groups.has(x), "%s: two affixes of group %s" % [id, x], id)
						groups.append(x)
					if DB.affixes[a].get("suffix", false): suf += 1
					else: pre += 1
				if n == 2: ok(pre == 1 and suf == 1, "%s epic: %d prefixes, %d suffixes" % [id, pre, suf], id)
				if n == 3: ok(pre == 2 and suf == 1, "%s legendary: %d prefixes, %d suffixes" % [id, pre, suf], id)
				# name and tooltip
				var nm := DB.item_name(it)
				ok(nm.find(d["name"]) >= 0 and nm == nm.strip_edges() and nm.find("  ") < 0, "%s: bad name '%s'" % [id, nm], id)
				var tip := UI.item_tooltip(it)
				for a in af:
					ok(nm.find(DB.affixes[a]["name"]) >= 0, "%s: name '%s' lacks affix %s" % [id, nm, a], id)
					ok(tip.find(DB.affixes[a]["desc"]) >= 0, "%s: tooltip lacks the text of %s" % [id, a], id)
				if d.has("weapon"):
					var w := Rules.weapon_of(it)
					ok(int(w["ap"]) >= mini(2, int(d["weapon"]["ap"])) and int(w["dmg"][0]) >= 1 and int(w["dmg"][1]) >= int(w["dmg"][0]) and int(w["range"]) >= 1, "%s: broken stats with %s" % [id, str(af)], id)
					ok(w["melee"] == Rules.weapon_of(G.make_item(id, 1))["melee"], "%s: affix changed melee" % id, id)
				if i == 0 and r == "legendary" and samples.size() < 400: samples.append(nm)
	for a in DB.affixes: ok(seen.has(a), "affix %s never rolled in %d items" % [a, DB.items.size()])
	samples.shuffle()
	for i in mini(10, samples.size()): print("NAME ", samples[i])
	var ex := G.make_item("revolver", 1, "legendary")
	print("TOOLTIP\n", UI.item_tooltip(ex))
	print("TOOLTIP\n", UI.item_tooltip(G.make_item("alien_emitter", 1)))
	print("TOOLTIP\n", UI.item_tooltip(G.make_item("helmet_frame", 1, "epic")))

# ---------------------------------------------------------------- affix effects
func _with(id: String, affixes: Array) -> Dictionary:
	var it := G.make_item(id, 1)
	it["affixes"] = affixes
	return it

func _check_affix_effects() -> void:
	var base := Rules.weapon_of(G.make_item("revolver", 1))
	var w := Rules.weapon_of(_with("revolver", ["vicious"]))
	ok(w["dmg"][0] == int(round(base["dmg"][0] * 1.2)) and w["dmg"][1] == int(round(base["dmg"][1] * 1.2)), "vicious: damage")
	ok(int(Rules.weapon_of(_with("revolver", ["quick"]))["ap"]) == int(base["ap"]) - 1, "quick: ap")
	ok(int(Rules.weapon_of(_with("shiv", ["quick"]))["ap"]) == 2, "quick never below 2 AP")
	ok(not Rules.affix_fits(DB.affixes["quick"], DB.items["shiv"]), "quick must not roll on 2 AP weapons")
	ok(int(Rules.weapon_of(_with("revolver", ["high_capacity"]))["mag"]) == 9, "high_capacity: mag 6 -> 9")
	ok(int(Rules.weapon_of(_with("smg_9mm", ["rapid"]))["burst"]) == 4, "rapid: burst")
	ok(int(Rules.weapon_of(_with("rifle_hunting", ["of_the_stalker"]))["range"]) == 34, "of_the_stalker: range")
	ok(Rules.weapon_of(_with("revolver", ["incendiary"]))["dtype"] == "fire", "incendiary: dtype")
	ok(not Rules.affix_fits(DB.affixes["incendiary"], DB.items["laser_rifle"]), "element affixes stay off energy weapons")
	ok(not Rules.affix_fits(DB.affixes["steady"], DB.items["knife"]) and Rules.affix_fits(DB.affixes["balanced"], DB.items["knife"]), "melee / ranged restriction")
	ok(not Rules.affix_fits(DB.affixes["far_sighted"], DB.items["jacket"]) and Rules.affix_fits(DB.affixes["far_sighted"], DB.items["helmet"]), "head restriction")
	ok(absf(Rules.item_weight(_with("sledgehammer", ["skeletonized"])) - 6.5 * 0.6) < 0.01, "skeletonized: weight")
	var two := Rules.weapon_of(_with("machete", ["concussive", "of_venom"]))
	ok(two["on_hit"].size() == 3, "statuses of weapon and affixes must stack, got %s" % str(two["on_hit"]))
	# wielder mods and armour affixes
	var c := _player(5, 5, 20)
	var ac0 := Rules.ac(c)
	c["eq"]["weapon"] = _with("revolver", ["of_the_sentinel"])
	ok(Rules.ac(c) == ac0 + 3, "of_the_sentinel: +3 AC while wielded")
	c["eq"]["weapon2"] = c["eq"]["weapon"]; c["eq"].erase("weapon")
	ok(Rules.ac(c) == ac0, "weapon mods must not act from the second slot")
	c["eq"].erase("weapon2")
	c["eq"]["armor"] = _with("jacket", ["nimble", "of_the_bear"])
	ok(Rules.ac(c) == ac0 + 3 + 3 and Rules.attr(c, "STR") == 6, "armour affixes: nimble + of_the_bear")
	c["eq"]["armor"] = G.make_item("jacket", 1)
	ok(is_equal_approx(Rules.resist(c, "blunt"), Rules.resist(c, "normal")) and Rules.resist(c, "normal") == 10.0, "blunt uses the physical value of armour without a blunt entry")
	c["eq"]["armor"] = G.make_item("tire_armor", 1)
	ok(Rules.resist(c, "blunt") == 35.0 and Rules.resist(c, "normal") == 18.0 and Rules.threshold(c, "blunt") == 4.0, "armour with its own blunt value")
	c["eq"]["armor"] = _with("jacket", ["padded"])
	ok(Rules.resist(c, "blunt") == 25.0 and Rules.resist(c, "normal") == 10.0, "padded adds to blunt only")
	# lifesteal, bonus versus tags, stun
	var hound := G.make_char("mutant_hound")
	var bot := {"name": "Test Bot", "level": 5, "attrs": {}, "skills": {}, "hp_max": 60, "hp": 60, "statuses": {}, "eq": {}, "inv": [], "tags": ["robot"], "flags": ["mechanical"]}
	var att := _player(10, 6, 60)
	att["eq"]["weapon"] = _with("machete", ["thirsting"])
	var r := Rules.roll_damage(att, hound, "torso")
	ok(int(r["leech"]) >= 1 and int(r["leech"]) <= int(r["dmg"]), "thirsting: leech %s of %s" % [r["leech"], r["dmg"]])
	ok(int(Rules.roll_damage(att, bot, "torso")["leech"]) == 0, "no lifesteal from machines")
	att["eq"]["weapon"] = G.make_item("machete", 1)
	ok(int(Rules.roll_damage(att, hound, "torso")["leech"]) == 0, "no leech without the affix")
	att["eq"]["weapon"] = _with("pipe", ["concussive"])
	var stuns := 0
	for i in 2000:
		if Rules.roll_damage(att, hound, "torso")["status"] == "stunned": stuns += 1
	ok(stuns > 2000 * 0.07 and stuns < 2000 * 0.18, "concussive: %d stuns in 2000 hits (expected about 12%%)" % stuns)
	att["eq"]["weapon"] = G.make_item("machete", 1)
	var bleeds := 0
	for i in 500:
		if Rules.roll_damage(att, bot, "torso")["status"] == "bleeding": bleeds += 1
	ok(bleeds == 0, "machines cannot bleed (%d)" % bleeds)
	att["eq"]["weapon"] = G.make_item("pistol_9mm", 1)
	var plain: float = _mean_damage(att, hound, 600)["mean"]
	att["eq"]["weapon"] = _with("pistol_9mm", ["culling"])
	var cull: float = _mean_damage(att, hound, 600)["mean"]
	ok(cull > plain * 1.15 and cull < plain * 1.5, "culling: %.1f against %.1f on a beast" % [cull, plain])
	att["eq"]["weapon"] = _with("pistol_9mm", ["wrecking"])
	var wr: float = _mean_damage(att, hound, 600)["mean"]
	ok(absf(wr - plain) < plain * 0.12, "wrecking must not help against beasts (%.1f / %.1f)" % [wr, plain])
	att["eq"]["weapon"] = G.make_item("grenade_emp", 1)
	var emp_bot: float = _mean_damage(att, bot, 300)["mean"]
	var emp_dog: float = _mean_damage(att, hound, 300)["mean"]
	ok(emp_bot > 40.0 and emp_dog < 8.0, "static charge: %.1f on machines, %.1f on the living" % [emp_bot, emp_dog])
	att["eq"].erase("weapon")
	att["eq"]["armor"] = _with("jacket", ["of_the_gamekeeper"])
	ok(Rules.mod(att, "dmg_vs_beast") == 12.0, "of_the_gamekeeper mod")

# ---------------------------------------------------------------- formulas
func _check_formulas() -> void:
	var weak := _player(1, 5, 0)                       # level 1, all attributes 5, nothing tagged
	var tagged := _player(1, 5, 0, WEAPON_SKILLS)     # level 1 with the weapon skill tagged
	var strong := _player(20, 9, 110, WEAPON_SKILLS)  # late game specialist
	var soft := _player(1, 5, 0)                       # target without armour
	var tank := _player(20, 8, 0)                      # target in the best armour
	tank["eq"]["armor"] = G.make_item("power_frame_assault", 1)
	tank["eq"]["head"] = G.make_item("helmet_frame", 1)
	tank["hp"] = Rules.max_hp(tank)
	ok(Rules.max_hp(weak) >= 25 and Rules.max_hp(weak) <= 45 and Rules.max_hp(strong) >= 120 and Rules.max_hp(strong) <= 220, "hp bounds %d / %d" % [Rules.max_hp(weak), Rules.max_hp(strong)])
	ok(Rules.max_ap(weak) == 7 and Rules.max_ap(strong) <= 10, "ap bounds")
	ok(Rules.resist(tank, "normal") <= 85.0 and Rules.resist(tank, "normal") >= 60.0, "best armour physical DR %.0f" % Rules.resist(tank, "normal"))
	print("TANK ac=%d dr=%.0f dt=%.0f  dr_energy=%.0f  hp=%d" % [Rules.ac(tank), Rules.resist(tank, "normal"), Rules.threshold(tank, "normal"), Rules.resist(tank, "energy"), Rules.max_hp(tank)])
	var rows: Array = []
	for id in _weapon_ids():
		var d: Dictionary = DB.items[id]
		var wd: Dictionary = d["weapon"]
		var rng := int(wd["range"])
		var near := 1 if rng <= 2 else mini(rng, 5)
		var res := {}
		for pair in [["weak", weak], ["tagged", tagged], ["strong", strong]]:
			var a: Dictionary = pair[1]
			_arm(a, id)
			var w := Rules.weapon(a)
			var h_near := Rules.hit_chance(a, soft, near, "torso")
			var h_far := Rules.hit_chance(a, soft, rng, "torso")
			var h_eyes := Rules.hit_chance(a, soft, near, "eyes")
			var h_tank := Rules.hit_chance(a, tank, near, "torso")
			for h in [h_near, h_far, h_eyes, h_tank]: ok(h >= 5 and h <= 95, "%s %s: hit chance %d outside 5..95" % [id, pair[0], h], id)
			ok(h_far <= h_near and h_eyes <= h_near and h_tank <= h_near, "%s %s: hit chance order near %d far %d eyes %d tank %d" % [id, pair[0], h_near, h_far, h_eyes, h_tank], id)
			var prev := 100
			for dist in range(1, rng + 1):
				if w["melee"]: break
				var h := Rules.hit_chance(a, soft, dist, "torso")
				if dist > 2: ok(h <= prev, "%s: hit chance rises with distance at %d" % [id, dist], id)
				prev = h
			var m := _mean_damage(a, soft, 120)
			var mt := _mean_damage(a, tank, 120)
			ok(m["min"] >= 1 and mt["min"] >= 1, "%s: damage below 1" % id, id)
			ok(mt["mean"] <= m["mean"] * 1.05 + 0.3, "%s %s: armour increased damage (%.1f > %.1f)" % [id, pair[0], mt["mean"], m["mean"]], id)
			ok(m["max"] <= 400, "%s %s: single hit of %d" % [id, pair[0], m["max"]], id)
			res[pair[0]] = [h_near, h_far, m["mean"], mt["mean"]]
			a["eq"].erase("weapon")
		# raw damage per action point (all rounds of a burst hit): the balance target of docs/BALANCE.md
		var dpa: float = (int(wd["dmg"][0]) + int(wd["dmg"][1])) * 0.5 * maxi(1, int(wd.get("burst", 0))) / float(wd["ap"])
		ok(dpa >= 1.2 and dpa <= 12.0, "%s: %.2f damage per AP outside 1.2..12" % [id, dpa], id)
		ok(res["strong"][0] >= 85, "%s: specialist only hits %d%% at close range" % [id, res["strong"][0]], id)
		ok(res["weak"][0] <= 75, "%s: untrained level 1 hits %d%%" % [id, res["weak"][0]], id)
		ok(res["strong"][2] >= res["weak"][2] * 0.8, "%s: strong character deals less than weak" % id, id)
		rows.append("%-22s dpa %5.2f | hit weak %2d/%2d tagged %2d strong %2d/%2d | dmg soft %5.1f tank %5.1f" % [id, dpa, res["weak"][0], res["weak"][1], res["tagged"][0], res["strong"][0], res["strong"][1], res["strong"][2], res["strong"][3]])
	if OS.get_cmdline_user_args().has("--table"):
		for r in rows: print("ROW ", r)
	# anchors: the starting situation must stay playable
	_arm(tagged, "pistol_9mm")
	var h0 := Rules.hit_chance(tagged, soft, 5, "torso")
	ok(h0 >= 30 and h0 <= 70, "tagged level 1 with the 9mm at 5 hexes: %d%%" % h0)
	var hound := G.make_char("mutant_hound")
	var kills := 0.0
	for i in 200:
		var hp := Rules.max_hp(hound)
		var shots := 0
		while hp > 0 and shots < 50:
			shots += 1
			if randi() % 100 < Rules.hit_chance(tagged, hound, 4, "torso"): hp -= int(Rules.roll_damage(tagged, hound, "torso")["dmg"])
		kills += shots
	ok(kills / 200.0 >= 3.0 and kills / 200.0 <= 10.0, "9mm shots to kill an ash hound: %.1f" % (kills / 200.0))
	print("ANCHOR tagged 9mm at 5 hexes %d%%, shots per ash hound %.1f" % [h0, kills / 200.0])
	tagged["eq"].erase("weapon")
	# the hound against the player: jacket versus best armour
	soft["eq"]["armor"] = G.make_item("jacket", 1)
	var bite_soft: float = _mean_damage(hound, soft, 400)["mean"]
	var bite_tank: float = _mean_damage(hound, tank, 400)["mean"]
	ok(bite_soft >= 3.0 and bite_soft <= 9.0 and bite_tank <= 2.5, "hound bite: %.1f through a jacket, %.1f through an assault frame" % [bite_soft, bite_tank])
	soft["eq"].erase("armor")
	# critical hits and the forced critical used by combat
	_arm(strong, "rifle_sniper")
	var crits := 0
	for i in 1000:
		if Rules.roll_damage(strong, soft, "torso")["crit"]: crits += 1
	ok(crits > 120 and crits < 280, "sniper crit rate %d / 1000 (LCK 9 + 10)" % crits)
	ok(Rules.roll_damage(strong, soft, "torso", {"force_crit": true})["crit"], "force_crit")
	strong["mods"] = {"crit": 1000.0}
	ok(Rules.roll_damage(strong, soft, "torso")["crit"], "a +1000 crit bonus must always crit (combat's decisive shot)")
	strong.erase("mods")
	# strength requirement and scopes
	var puny := _player(1, 5, 60)
	puny["attrs"]["STR"] = 5
	_arm(puny, "minigun")
	var h_puny := Rules.hit_chance(puny, soft, 5, "torso")
	puny["attrs"]["STR"] = 8
	ok(Rules.hit_chance(puny, soft, 5, "torso") - h_puny >= 16, "missing Strength must cost accuracy")
	_arm(puny, "rifle_hunting")
	var plain_far := Rules.hit_chance(puny, soft, 28, "torso")
	puny["eq"]["weapon"]["affixes"] = ["scoped"]
	ok(Rules.hit_chance(puny, soft, 28, "torso") > plain_far, "scoped must help at long range")
	# point blank: long guns lose 10, pistols and close weapons do not
	_arm(puny, "rifle_hunting")
	var long_pb := Rules.hit_chance(puny, soft, 2, "torso") - Rules.hit_chance(puny, soft, 1, "torso")
	_arm(puny, "pistol_9mm")
	var pistol_pb := Rules.hit_chance(puny, soft, 2, "torso") - Rules.hit_chance(puny, soft, 1, "torso")
	ok(long_pb == 10 and pistol_pb == 0, "point blank penalty: rifle %d, pistol %d" % [long_pb, pistol_pb])
	# prices and weight stay sane with affixes
	var leg := G.make_item("laser_rifle", 1, "legendary")
	ok(Rules.item_value(leg) > Rules.item_value(G.make_item("laser_rifle", 1)), "affixes must raise the value")
	puny["inv"] = [G.make_item("sledgehammer", 1), G.make_item("ammo_9mm", 100)]
	puny["eq"] = {}
	ok(absf(Rules.inv_weight(puny) - (6.5 + 1.0)) < 0.01, "inventory weight %.2f" % Rules.inv_weight(puny))

# ---------------------------------------------------------------- thrown weapons
func _check_thrown() -> void:
	var c := _player(3, 5, 20)
	G.add_item(c, G.make_item("grenade_frag", 2))
	G.add_item(c, G.make_item("grenade_frag", 1))
	ok(c["inv"].size() == 1 and int(c["inv"][0]["n"]) == 3, "grenades must stack")
	ok(G.equip(c, c["inv"][0]), "equip a grenade")
	var w := Rules.weapon(c)
	ok(not w["melee"] and w["flags"].has("thrown") and w["flags"].has("blast") and String(w["ammo"]) == "", "grenade weapon stats")
	ok(G.count_item(c, "grenade_frag") == 2, "two grenades left in the pack after equipping one")
	Rules.consume_thrown(c, Rules.weapon_inst(c))
	ok(Rules.weapon_inst(c) != null and G.count_item(c, "grenade_frag") == 1, "after the first throw the next grenade is in the hand")
	Rules.consume_thrown(c, Rules.weapon_inst(c))
	Rules.consume_thrown(c, Rules.weapon_inst(c))
	ok(Rules.weapon_inst(c) == null and G.count_item(c, "grenade_frag") == 0 and Rules.weapon(c)["name"] == "Fists", "after the last throw the hand is empty")
	# a whole stack in the hand (the way some AI code equips) loses one piece per throw
	c["eq"]["weapon"] = G.make_item("molotov", 2)
	Rules.consume_thrown(c, Rules.weapon_inst(c))
	ok(Rules.weapon_inst(c) != null and int(Rules.weapon_inst(c)["n"]) == 1, "stack in hand")
