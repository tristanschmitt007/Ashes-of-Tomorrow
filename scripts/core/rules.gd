class_name Rules
## All game maths. Works on character dictionaries (player, companions and NPCs share one layout).

const ATTRS := ["STR", "PER", "END", "CHA", "INT", "AGI", "LCK", "WIL"]
const PARTS := {
	"torso": {"name": "Torso", "pen": 0, "mult": 1.0},
	"head": {"name": "Head", "pen": 35, "mult": 1.5, "crit": 20},
	"eyes": {"name": "Eyes", "pen": 55, "mult": 1.4, "crit": 30, "status": "blind"},
	"arms": {"name": "Arms", "pen": 25, "mult": 0.85, "status": "crippled_arm"},
	"hands": {"name": "Hands", "pen": 35, "mult": 0.7, "status": "disarmed"},
	"legs": {"name": "Legs", "pen": 20, "mult": 0.85, "status": "crippled_leg"},
}
const RARITY := ["common", "uncommon", "rare", "epic", "legendary", "unique"]
const RARITY_COLOR := {"common": Color("9a9a92"), "uncommon": Color("5fbf5a"), "rare": Color("4f8fe0"), "epic": Color("a765d8"), "legendary": Color("f08a2a"), "unique": Color("e6c84a")}

# ---------------------------------------------------------------- modifiers
static func sources(c: Dictionary) -> Array:
	var out: Array = []
	for t in c.get("traits", []):
		if DB.traits.has(t): out.append(DB.traits[t])
	if DB.backgrounds.has(c.get("background", "")):
		out.append(DB.backgrounds[c["background"]])
	var perks: Dictionary = c.get("perks", {})
	for p in perks:
		if DB.perks.has(p):
			for i in int(perks[p]): out.append(DB.perks[p])
	var muts: Dictionary = c.get("muts", {})
	for m in muts:
		var st: Dictionary = muts[m]
		if not st.get("active", false) or not DB.mutations.has(m): continue
		var md: Dictionary = DB.mutations[m]
		var lv: Array = md.get("levels", [])
		if lv.size() > 0:
			out.append(lv[clampi(int(st.get("lvl", 1)) - 1, 0, lv.size() - 1)])
		for sp in md.get("specs", []):
			if sp.get("id", "") == st.get("spec", "-"): out.append(sp)
		for sy in md.get("synergy", []):
			var o: String = sy.get("with", "")
			if muts.has(o) and muts[o].get("active", false): out.append(sy)
	var sts: Dictionary = c.get("statuses", {})
	for s in sts:
		if DB.statuses.has(s): out.append(DB.statuses[s])
	var eq: Dictionary = c.get("eq", {})
	for slot in ["armor", "head"]:
		var it = eq.get(slot)
		if it is Dictionary and DB.items.has(it.get("id", "")):
			var ad: Dictionary = DB.items[it["id"]].get("armor", {})
			if not ad.is_empty(): out.append(ad)
			for a in it.get("affixes", []):
				if DB.affixes.has(a): out.append(DB.affixes[a])
	if c.has("mods") or c.has("flags"): out.append(c)
	return out

static func mod(c: Dictionary, key: String) -> float:
	var v := 0.0
	for s in sources(c):
		var m = s.get("mods")
		if m is Dictionary and m.has(key): v += float(m[key])
	return v

static func has_flag(c: Dictionary, flag: String) -> bool:
	for s in sources(c):
		var f = s.get("flags")
		if f is Array and f.has(flag): return true
	return false

# ---------------------------------------------------------------- attributes and derived values
static func attr(c: Dictionary, a: String) -> int:
	return clampi(int(c.get("attrs", {}).get(a, 5)) + int(mod(c, "attr_" + a)), 1, 12)

static func skill_base(c: Dictionary, s: String) -> int:
	var sd: Dictionary = DB.skills.get(s, {})
	var v := float(sd.get("base", 0))
	var f: Dictionary = sd.get("attrs", {})
	for a in f: v += float(f[a]) * attr(c, a)
	return int(v)

static func skill(c: Dictionary, s: String) -> int:
	var v := 0
	if c.has("skill_pts"):
		v = skill_base(c, s) + int(c["skill_pts"].get(s, 0))
		if c.get("tags", []).has(s): v += 20
	else:
		v = int(c.get("skills", {}).get(s, 25 + 3 * int(c.get("level", 1))))
	return clampi(v + int(mod(c, "skill_" + s)) + int(mod(c, "skill_all")), 0, 200)

static func max_hp(c: Dictionary) -> int:
	if c.has("hp_max"): return maxi(1, int(c["hp_max"] * (1.0 + mod(c, "max_hp_pct") / 100.0)))
	var lvl := int(c.get("level", 1))
	var v := 15 + attr(c, "STR") + 2 * attr(c, "END") + lvl * (2 + attr(c, "END") / 2)
	return maxi(1, int((v + mod(c, "max_hp")) * (1.0 + mod(c, "max_hp_pct") / 100.0)))

static func max_ap(c: Dictionary) -> int:
	return maxi(2, int(c.get("ap_max", 5 + attr(c, "AGI") / 2)) + int(mod(c, "ap")))

static func ac(c: Dictionary) -> int:
	return int(c.get("ac_base", attr(c, "AGI"))) + int(mod(c, "ac"))

static func resist(c: Dictionary, dtype: String) -> float:
	return clampf(mod(c, "dr_" + dtype) + mod(c, "dr_all"), -100.0, 85.0)

static func threshold(c: Dictionary, dtype: String) -> float:
	return maxf(0.0, mod(c, "dt_" + dtype) + mod(c, "dt_all"))

static func carry_cap(c: Dictionary) -> float:
	return (25.0 + 10.0 * attr(c, "STR") + mod(c, "carry")) * (1.0 + mod(c, "carry_pct") / 100.0)

static func sequence(c: Dictionary) -> int:
	return 2 * attr(c, "PER") + int(mod(c, "sequence"))

static func crit_chance(c: Dictionary) -> float:
	return attr(c, "LCK") + mod(c, "crit")

static func move_cost(c: Dictionary) -> int:
	return maxi(1, 1 + int(mod(c, "ap_move")))

static func sight(c: Dictionary) -> int:
	return 6 + attr(c, "PER") * 2 + int(mod(c, "sight"))

static func xp_for_level(l: int) -> int:
	return l * (l - 1) * 500

static func skill_points_per_level(c: Dictionary) -> int:
	return 8 + 2 * attr(c, "INT") + int(mod(c, "skill_points"))

static func inv_weight(c: Dictionary) -> float:
	var w := 0.0
	for it in c.get("inv", []):
		w += float(DB.item(it["id"]).get("weight", 0.0)) * int(it.get("n", 1))
	for slot in c.get("eq", {}):
		var it = c["eq"][slot]
		if it is Dictionary: w += float(DB.item(it["id"]).get("weight", 0.0))
	return w

static func stability(c: Dictionary) -> int:
	var v := 100.0 + attr(c, "WIL") * 2 + mod(c, "stability")
	var muts: Dictionary = c.get("muts", {})
	for m in muts:
		if muts[m].get("active", false):
			v -= float(DB.mutations.get(m, {}).get("instability", 14)) + 5.0 * (int(muts[m].get("lvl", 1)) - 1)
	return clampi(int(v), 0, 100)

static func mut_slots(c: Dictionary) -> int:
	return clampi(2 + int(c.get("mut_slots_bonus", 0)) + int(mod(c, "mut_slots")), 2, 4)

static func active_muts(c: Dictionary) -> int:
	var n := 0
	for m in c.get("muts", {}):
		if c["muts"][m].get("active", false): n += 1
	return n

# ---------------------------------------------------------------- weapons
static func weapon_inst(c: Dictionary):
	var w = c.get("eq", {}).get("weapon")
	return w if w is Dictionary else null

static func weapon(c: Dictionary) -> Dictionary:
	## Effective weapon stats of the character's active weapon (fists or natural attack when none).
	var inst = weapon_inst(c)
	if inst == null:
		if c.has("natural"): return _wdefault(c["natural"])
		return _wdefault({"name": "Fists", "dmg": [1, 3], "ap": 3, "skill": "unarmed", "range": 1, "dtype": "normal", "sfx": "swing", "melee": true})
	return weapon_of(inst)

static func weapon_of(inst: Dictionary) -> Dictionary:
	var d: Dictionary = DB.item(inst["id"])
	var w: Dictionary = _wdefault(d.get("weapon", {}))
	w["name"] = DB.item_name(inst)
	w["flags"] = (w.get("flags", []) as Array).duplicate()
	for a in inst.get("affixes", []):
		var ad: Dictionary = DB.affixes.get(a, {})
		var wm: Dictionary = ad.get("weapon", {})
		for k in wm:
			match k:
				"dmg_pct":
					w["dmg"] = [int(round(w["dmg"][0] * (1.0 + wm[k] / 100.0))), int(round(w["dmg"][1] * (1.0 + wm[k] / 100.0)))]
				"dmg":
					w["dmg"] = [w["dmg"][0] + int(wm[k]), w["dmg"][1] + int(wm[k])]
				"ap":
					w["ap"] = maxi(1, int(w["ap"]) + int(wm[k]))
				"flags":
					for f in wm[k]: w["flags"].append(f)
				"dtype", "status":
					w[k] = wm[k]
				_:
					w[k] = float(w.get(k, 0)) + float(wm[k])
	return w

static func _wdefault(src: Dictionary) -> Dictionary:
	var w := {"name": "Weapon", "dmg": [1, 3], "ap": 4, "skill": "unarmed", "range": 1, "dtype": "normal", "pen": 0.0, "crit": 0.0,
		"acc": 0.0, "mag": 0, "ammo": "", "burst": 0, "sfx": "swing", "melee": false, "flags": [], "sprite": ""}
	for k in src: w[k] = src[k]
	w["dmg"] = (w["dmg"] as Array).duplicate()
	if int(w["range"]) <= 2 and String(w["ammo"]) == "": w["melee"] = true
	return w

static func hit_chance(att: Dictionary, def: Dictionary, dist: int, part: String, ctx: Dictionary = {}) -> int:
	var w: Dictionary = ctx.get("weapon", weapon(att))
	var ch := float(skill(att, w["skill"])) + float(w.get("acc", 0)) + mod(att, "to_hit")
	if w["melee"]:
		ch += 15.0 + mod(att, "to_hit_melee")
	else:
		ch -= maxf(0.0, dist - attr(att, "PER") - 2) * 4.0
		ch += mod(att, "to_hit_ranged")
		ch -= float(ctx.get("cover", 0))
		if dist <= 1: ch -= 10.0
	ch -= ac(def)
	ch -= float(PARTS.get(part, PARTS["torso"])["pen"]) * (1.0 - mod(att, "aim_pct") / 100.0)
	ch -= float(ctx.get("dark", 0)) * (0.0 if has_flag(att, "night_vision") else 1.0)
	if ctx.get("bright", false): ch -= mod(att, "bright_penalty")
	if def.get("statuses", {}).has("knockdown") or def.get("statuses", {}).has("stunned"): ch += 20.0
	if def.get("statuses", {}).has("defending"): ch -= 15.0
	return clampi(int(ch), 5, 95)

static func roll_damage(att: Dictionary, def: Dictionary, part: String, ctx: Dictionary = {}) -> Dictionary:
	## Returns {dmg, crit, status, absorbed}
	var w: Dictionary = ctx.get("weapon", weapon(att))
	var base := float(randi_range(int(w["dmg"][0]), int(w["dmg"][1])))
	if w["melee"]: base += maxf(0.0, attr(att, "STR") - 5) + mod(att, "melee_dmg")
	var mult := 1.0 + (mod(att, "dmg_pct") + mod(att, "dmg_pct_" + String(w["skill"]))) / 100.0
	if ctx.get("sneak", false): mult += 0.5 + mod(att, "sneak_dmg_pct") / 100.0
	var pd: Dictionary = PARTS.get(part, PARTS["torso"])
	mult *= float(pd["mult"])
	var cc := crit_chance(att) + float(w.get("crit", 0)) + float(pd.get("crit", 0)) + (25.0 if ctx.get("sneak", false) else 0.0)
	var crit := randf() * 100.0 < cc
	if crit: mult *= 1.75 + mod(att, "crit_mult") / 100.0
	var dtype: String = w["dtype"]
	var dmg := base * mult
	var pen := clampf(float(w.get("pen", 0)) / 100.0 + (0.3 if crit else 0.0), 0.0, 1.0)
	if ctx.get("bypass_armor", false): pen = 1.0
	var dt := threshold(def, dtype) * (1.0 - pen)
	var dr := resist(def, dtype)
	if dr > 0: dr *= (1.0 - pen)
	var after := maxf(dmg - dt, dmg * 0.2) * (1.0 - dr / 100.0)
	after *= 1.0 + mod(def, "taken_pct_" + dtype) / 100.0 + mod(def, "taken_pct") / 100.0
	var out := {"dmg": maxi(1, int(round(after))), "crit": crit, "status": "", "absorbed": int(round(dmg - after)), "dtype": dtype}
	var st_ch := 12.0 + (40.0 if crit else 0.0) + float(attr(att, "LCK"))
	if pd.has("status") and randf() * 100.0 < st_ch: out["status"] = pd["status"]
	elif w.has("status") and randf() * 100.0 < float(w.get("status_chance", 25)): out["status"] = w["status"]
	elif crit and part == "torso" and randf() < 0.35: out["status"] = "knockdown"
	elif crit and part == "head" and randf() < 0.5: out["status"] = "stunned"
	return out

# ---------------------------------------------------------------- items
static func item_value(inst: Dictionary) -> int:
	var d: Dictionary = DB.item(inst["id"])
	var v := float(d.get("value", 0))
	v *= 1.0 + 0.6 * (inst.get("affixes", []) as Array).size()
	if inst.has("cond"): v *= 0.4 + 0.6 * float(inst["cond"]) / 100.0
	return maxi(0, int(round(v)))

static func item_rarity(inst: Dictionary) -> String:
	return inst.get("rarity", DB.item(inst["id"]).get("rarity", "common"))

static func buy_price(c: Dictionary, inst: Dictionary, merchant_markup := 1.4) -> int:
	var t := float(skill(c, "trading"))
	return maxi(1, int(round(item_value(inst) * merchant_markup * (1.25 - t / 250.0) * (1.0 - mod(c, "price_pct") / 100.0))))

static func sell_price(c: Dictionary, inst: Dictionary) -> int:
	var t := float(skill(c, "trading"))
	return int(floor(item_value(inst) * clampf(0.35 + t / 300.0, 0.2, 0.9) * (1.0 + mod(c, "price_pct") / 100.0)))
