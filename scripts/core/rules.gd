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
		if DB.perks.has(p) and perk_active(c, DB.perks[p]):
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
	var bp = eq.get("back")      # a backpack counts only while it is worn
	if bp is Dictionary: out.append(DB.item(bp.get("id", "")).get("pack", {}))
	# the wielded weapon: "mods" inside its weapon definition and "mods" of its affixes act on the wielder
	var wi = eq.get("weapon")
	if wi is Dictionary and DB.items.has(wi.get("id", "")):
		var wmods = DB.items[wi["id"]].get("weapon", {}).get("mods")
		if wmods is Dictionary: out.append({"mods": wmods})
		for a in wi.get("affixes", []):
			var amods = DB.affixes.get(a, {}).get("mods")
			if amods is Dictionary: out.append({"mods": amods})
		var smods = DB.specials.get(DB.items[wi["id"]].get("special", ""), {}).get("mods")
		if smods is Dictionary: out.append({"mods": smods})
	if c.has("mods") or c.has("flags"): out.append(c)
	return out

static func perk_active(c: Dictionary, pd: Dictionary) -> bool:
	## Conditional perks: "when": "solo" (the player travels without companions) or "party" (with at least one).
	var w: String = pd.get("when", "")
	if w == "" or c.get("id", "") != "player": return true
	var alone: bool = (G.state.get("companions", []) as Array).is_empty()
	return alone if w == "solo" else (not alone if w == "party" else true)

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

static func _armor_mod(c: Dictionary, prefix: String, dtype: String) -> float:
	## Sum of "<prefix><dtype>" + "<prefix>all". Blunt is a kind of physical damage: a source that says nothing
	## about blunt protects against it with its "normal" value; a source that names blunt uses that value instead.
	var v := 0.0
	for s in sources(c):
		var m = s.get("mods")
		if not (m is Dictionary): continue
		if m.has(prefix + dtype): v += float(m[prefix + dtype])
		elif dtype == "blunt" and m.has(prefix + "normal"): v += float(m[prefix + "normal"])
		if m.has(prefix + "all"): v += float(m[prefix + "all"])
	return v

static func resist(c: Dictionary, dtype: String) -> float:
	return clampf(_armor_mod(c, "dr_", dtype), -100.0, 85.0)

static func threshold(c: Dictionary, dtype: String) -> float:
	return maxf(0.0, _armor_mod(c, "dt_", dtype))

const VS_TAGS := ["human", "beast", "mutant", "machine", "living"]   # tags usable in the attacker mod "dmg_vs_<tag>"

static func has_tag(c: Dictionary, tag: String) -> bool:
	## Creature tags for "bonus versus" rules. Pseudo tags: "machine" (= robot or flag mechanical), "living"
	## (everything else), "beast" = "animal". A character without any tags (the player) counts as "human".
	var tags: Array = c.get("tags", [])
	if tags.has(tag): return true
	var mech: bool = tags.has("robot") or tags.has("machine") or has_flag(c, "mechanical")
	match tag:
		"machine", "robot": return mech
		"living": return not mech
		"beast", "animal": return tags.has("beast") or tags.has("animal")
		"human": return tags.is_empty() and not mech
	return false

static func carry_cap(c: Dictionary) -> float:
	return (25.0 + 10.0 * attr(c, "STR") + mod(c, "carry")) * (1.0 + mod(c, "carry_pct") / 100.0)

static func load_pace(c: Dictionary) -> float:
	## Speed factor of the load on foot: 1 up to what one can carry, 0.75 just above it, 0.45 from half as much again.
	var over := inv_weight(c) / maxf(1.0, carry_cap(c)) - 1.0
	return 1.0 if over <= 0.0001 else lerpf(0.75, 0.45, clampf(over / 0.5, 0.0, 1.0))

static func sequence(c: Dictionary) -> int:
	return 2 * attr(c, "PER") + int(mod(c, "sequence"))

static func crit_chance(c: Dictionary) -> float:
	return attr(c, "LCK") + mod(c, "crit")

static func move_cost(c: Dictionary) -> int:
	return maxi(1, 1 + int(mod(c, "ap_move")))

static func sight(c: Dictionary) -> int:
	var v := 6 + attr(c, "PER") * 2 + int(mod(c, "sight"))
	if c.has("tags") and has_tag(c, "machine") and G.has_mut("static_veil"):      # A08: Static Veil blinds lenses
		v = maxi(2, int(v * (1.0 - G.Mut.p(G.player, "static_veil", "machine_sight_pct") / 100.0)))
	return v

static func xp_for_level(l: int) -> int:
	return l * (l - 1) * 500

static func skill_points_per_level(c: Dictionary) -> int:
	return 8 + 2 * attr(c, "INT") + int(mod(c, "skill_points"))

static func item_weight(inst: Dictionary) -> float:
	## Weight of one piece of this instance; affixes may carry "weight_pct" (for example -40 = 40% lighter).
	var w := float(DB.item(inst.get("id", "")).get("weight", 0.0))
	for a in inst.get("affixes", []):
		w *= 1.0 + float(DB.affixes.get(a, {}).get("weight_pct", 0)) / 100.0
	return maxf(0.0, w)

static func inv_weight(c: Dictionary) -> float:
	var w := 0.0
	for it in c.get("inv", []):
		w += item_weight(it) * int(it.get("n", 1))
	for slot in c.get("eq", {}):
		var it = c["eq"][slot]
		if it is Dictionary: w += item_weight(it)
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
	var base_ap := int(w["ap"])
	var extras: Array = []                      # what changes the plain weapon: its special property, then its affixes
	if d.has("special"): extras.append(DB.specials.get(d["special"], {}))
	for a in inst.get("affixes", []): extras.append(DB.affixes.get(a, {}))
	for ad in extras:
		var wm: Dictionary = ad.get("weapon", {})
		for k in wm:
			match k:
				"dmg_pct":
					w["dmg"] = [int(round(w["dmg"][0] * (1.0 + wm[k] / 100.0))), int(round(w["dmg"][1] * (1.0 + wm[k] / 100.0)))]
				"dmg":
					w["dmg"] = [w["dmg"][0] + int(wm[k]), w["dmg"][1] + int(wm[k])]
				"ap":
					w["ap"] = int(w["ap"]) + int(wm[k])
				"flags":
					for f in wm[k]:
						if not w["flags"].has(f): w["flags"].append(f)
				"dtype":
					w[k] = wm[k]
				"status":
					# every status source keeps its own chance; the first one that triggers is applied
					w["on_hit"].append([String(wm[k]), float(wm.get("status_chance", 25))])
					if not w.has("status"): w["status"] = wm[k]
				"status_chance":
					pass
				"vs":
					for t in wm[k]: w["vs"][t] = float(w["vs"].get(t, 0)) + float(wm[k][t])
				"mag_pct":
					if int(w["mag"]) > 0: w["mag"] = maxi(1, int(round(int(w["mag"]) * (1.0 + float(wm[k]) / 100.0))))
				"mag":
					if int(w["mag"]) > 0: w["mag"] = maxi(1, int(w["mag"]) + int(wm[k]))
				"burst":
					if int(w["burst"]) > 1: w["burst"] = int(w["burst"]) + int(wm[k])
				"range":
					w["range"] = int(w["range"]) + int(wm[k])
				_:
					w[k] = float(w.get(k, 0)) + float(wm[k])
	if int(w.get("blast", 0)) > 0: w["radius"] = int(w["blast"])
	# an affix never brings an attack below 2 AP (or below the base cost of weapons that are faster anyway)
	w["ap"] = maxi(mini(2, base_ap), int(w["ap"]))
	w["range"] = maxi(1, int(w["range"]))
	w["dmg"][0] = maxi(1, int(w["dmg"][0]))
	w["dmg"][1] = maxi(int(w["dmg"][0]), int(w["dmg"][1]))
	return w

static func _wdefault(src: Dictionary) -> Dictionary:
	## Weapon keys beyond the basic ones: "blast": radius (area damage around the target), "vs": {tag: % damage},
	## "leech": % of damage healed, "crit_mult": extra % on critical hits, "str": minimum Strength, "mods": {} for the
	## wielder, "status" + "status_chance", flags "thrown" (used up by the attack), "scoped" (half range penalty),
	## "close" (no point-blank penalty).
	var w := {"name": "Weapon", "dmg": [1, 3], "ap": 4, "skill": "unarmed", "range": 1, "dtype": "normal", "pen": 0.0, "crit": 0.0,
		"acc": 0.0, "mag": 0, "ammo": "", "burst": 0, "sfx": "swing", "melee": false, "flags": [], "sprite": "",
		"vs": {}, "leech": 0.0, "crit_mult": 0.0}
	for k in src: w[k] = src[k]
	w["dmg"] = (w["dmg"] as Array).duplicate()
	w["flags"] = (w["flags"] as Array).duplicate()
	w["vs"] = (w["vs"] as Dictionary).duplicate()
	w["on_hit"] = []
	if src.has("status"): w["on_hit"].append([String(src["status"]), float(src.get("status_chance", 25))])
	if int(w["range"]) <= 2 and String(w["ammo"]) == "": w["melee"] = true
	if int(w.get("blast", 0)) > 0:
		# combat.gd reads the flag "blast" and "radius"
		w["radius"] = int(w["blast"])
		if not w["flags"].has("blast"): w["flags"].append("blast")
	return w

static func is_thrown(d: Dictionary) -> bool:
	## Item definition of a thrown weapon (grenades, fire bottles, throwing knives): stacks, has no condition, is used up.
	var f = d.get("weapon", {}).get("flags")
	return f is Array and f.has("thrown")

static func consume_thrown(c: Dictionary, inst: Dictionary) -> void:
	## Called by combat after an attack with a "thrown" weapon: the piece in the hand is gone, the next one of the
	## same kind is drawn from the inventory.
	var eq: Dictionary = c.get("eq", {})
	if not is_same(eq.get("weapon"), inst): return
	if int(inst.get("n", 1)) > 1:
		# a whole stack is in the hand (some code equips stacks as they are)
		inst["n"] = int(inst["n"]) - 1
		return
	eq.erase("weapon")
	for o in c.get("inv", []):
		if o.get("id", "") == inst.get("id", "") and int(o.get("n", 1)) > 0:
			o["n"] = int(o.get("n", 1)) - 1
			if int(o["n"]) <= 0: c["inv"].erase(o)
			eq["weapon"] = {"id": inst["id"], "n": 1}
			return

static func affix_fits(ad: Dictionary, d: Dictionary) -> bool:
	## May affix definition `ad` roll on item definition `d`?  "only" / "not" entries: "melee", "ranged", "ammo"
	## (uses ammunition), "burst", a weapon skill id, or an armour slot ("armor", "head").
	var kind := "weapon" if d.has("weapon") else "armor"
	if ad.get("for", "weapon") != kind: return false
	var traits: Array = []
	if kind == "weapon":
		var wd: Dictionary = d["weapon"]
		var melee: bool = String(wd.get("ammo", "")) == "" and int(wd.get("range", 1)) <= 2
		traits.append("melee" if melee else "ranged")
		if String(wd.get("ammo", "")) != "": traits.append("ammo")
		if int(wd.get("burst", 0)) > 1: traits.append("burst")
		traits.append(String(wd.get("skill", "unarmed")))
		var am: Dictionary = ad.get("weapon", {})
		# a new damage type only makes sense on plain physical weapons; faster attacks only on weapons of 3+ AP
		if am.has("dtype") and not ["normal", "blunt"].has(String(wd.get("dtype", "normal"))): return false
		if int(am.get("ap", 0)) < 0 and int(wd.get("ap", 4)) < 3: return false
		if (am.has("mag") or am.has("mag_pct")) and int(wd.get("mag", 0)) < 2: return false
	else:
		traits.append(String(d.get("armor", {}).get("slot", "armor")))
	if ad.has("only"):
		var ok := false
		for o in ad["only"]:
			if traits.has(o): ok = true
		if not ok: return false
	for o in ad.get("not", []):
		if traits.has(o): return false
	return true

static func armor_notes(d: Dictionary) -> Array:
	## Tooltip lines for the flags of an armour item definition.
	var out: Array = []
	var names := {"night_vision": "Night vision", "immune_blind": "Protects the eyes (cannot be blinded)"}
	for f in d.get("armor", {}).get("flags", []):
		out.append(names.get(f, String(f).replace("_", " ").capitalize()))
	return out

static func weapon_notes(w: Dictionary) -> Array:
	## Short text lines for tooltips: everything special about an effective weapon (from weapon_of / weapon).
	var out: Array = []
	var bits: Array = []
	if int(w.get("burst", 0)) > 1: bits.append("Burst %d" % int(w["burst"]))
	if float(w.get("pen", 0)) != 0.0: bits.append("Armor piercing %d%%" % int(w["pen"]))
	if float(w.get("crit", 0)) != 0.0: bits.append("Crit %+d%%" % int(w["crit"]))
	if float(w.get("acc", 0)) != 0.0: bits.append("Accuracy %+d" % int(w["acc"]))
	if int(w.get("str", 0)) > 0: bits.append("Min STR %d" % int(w["str"]))
	if not bits.is_empty(): out.append("   ".join(bits))
	bits = []
	if int(w.get("blast", 0)) > 0: bits.append("Blast radius %d" % int(w["blast"]))
	for e in w.get("on_hit", []):
		bits.append("%d%% chance: %s" % [int(e[1]), String(DB.statuses.get(e[0], {}).get("name", e[0])).to_lower()])
	var vs = w.get("vs", {})
	if vs is Dictionary:
		for t in vs: bits.append("%+d%% vs %s" % [int(vs[t]), {"machine": "machines", "living": "the living", "beast": "beasts", "human": "humans", "mutant": "mutants"}.get(t, t)])
	if float(w.get("leech", 0)) > 0.0: bits.append("Heals %d%% of damage dealt" % int(w["leech"]))
	if float(w.get("crit_mult", 0)) != 0.0: bits.append("Critical damage %+d%%" % int(w["crit_mult"]))
	var fl: Array = w.get("flags", [])
	if fl.has("thrown"): bits.append("Thrown (used up)")
	if fl.has("scoped"): bits.append("Scoped")
	if String(w.get("ammo", "")) == "" and not w.get("melee", false) and not fl.has("thrown"): bits.append("Needs no ammunition")
	if not bits.is_empty(): out.append(", ".join(bits))
	var wm = w.get("mods")
	if wm is Dictionary and not wm.is_empty():
		bits = []
		var nice := {"sneak_dmg_pct": "Sneak attack damage %", "aim_pct": "Aimed attack penalty reduced %", "wear_pct": "Wear reduced %", "ap_first_round": "First round AP"}
		for k in wm: bits.append("%s %+d" % [nice.get(k, UI.mod_name(k)), int(wm[k])])
		out.append("Wielder: " + ", ".join(bits))
	return out

static func range_penalty(att: Dictionary, w: Dictionary, dist: int) -> float:
	## To-hit loss by distance. Free distance = Perception + 2 + a quarter of the weapon's range; beyond that every hex
	## costs 48 / range points (between 1.5 and 4): a pistol loses 3 per hex, a rifle under 2. "scoped" halves it.
	var rng := maxf(1.0, float(w.get("range", 1)))
	var free := float(attr(att, "PER")) + 2.0 + rng / 4.0
	var p := maxf(0.0, float(dist) - free) * clampf(48.0 / rng, 1.5, 4.0)
	if (w.get("flags", []) as Array).has("scoped"): p *= 0.5
	return p

static func hit_chance(att: Dictionary, def: Dictionary, dist: int, part: String, ctx: Dictionary = {}) -> int:
	var w: Dictionary = ctx.get("weapon", weapon(att))
	var ch := float(skill(att, String(w.get("skill", "unarmed")))) + float(w.get("acc", 0)) + mod(att, "to_hit")
	if w.get("melee", false):
		ch += 15.0 + mod(att, "to_hit_melee")
	else:
		ch -= range_penalty(att, w, dist)
		ch += mod(att, "to_hit_ranged")
		ch -= float(ctx.get("cover", 0))
		ch -= float(ctx.get("haze", 0))      # fog, rain or sand between the two (MapView.haze)
		# long guns are clumsy at arm's length; pistols, short weapons and "close" weapons are not
		if dist <= 1 and int(w.get("range", 1)) > 12 and String(w.get("skill", "")) != "pistols" and not (w.get("flags", []) as Array).has("close"):
			ch -= 10.0
	# a weapon that is too heavy for the wielder: -6 per missing point of Strength
	ch -= 6.0 * maxf(0.0, float(w.get("str", 0)) - attr(att, "STR"))
	ch -= ac(def)
	ch -= float(PARTS.get(part, PARTS["torso"])["pen"]) * (1.0 - mod(att, "aim_pct") / 100.0)
	ch -= float(ctx.get("dark", 0)) * (0.0 if has_flag(att, "night_vision") else 1.0)
	if ctx.get("bright", false): ch -= mod(att, "bright_penalty")
	if def.get("statuses", {}).has("knockdown") or def.get("statuses", {}).has("stunned"): ch += 20.0
	if def.get("statuses", {}).has("defending"): ch -= 15.0
	return clampi(int(ch), 5, 95)

static func special_damage(att: Dictionary, def: Dictionary, w: Dictionary, ctx: Dictionary) -> float:
	## Extra damage in % from the special properties of rare weapons (data/specials.json).
	var v := 0.0
	var hp := float(def.get("hp", 0))
	var top := float(max_hp(def)) if w.has("vs_unhurt") or w.has("vs_wounded") else 0.0
	if w.has("vs_unhurt") and hp >= top: v += float(w["vs_unhurt"])
	if w.has("vs_wounded") and hp < top * 0.5: v += float(w["vs_wounded"])
	if w.has("desperate"): v += float(w["desperate"]) * clampf(1.0 - float(att.get("hp", 0)) / max_hp(att), 0.0, 1.0)
	if w.has("streak"): v += float(w["streak"]) * mini(5, int(ctx.get("streak", 0)))      # hits in a row, counted by combat
	return v

static func extra_shots(w: Dictionary, shots: int) -> int:
	## "rate": % chance for each shot of an attack to be followed by one more.
	var n := 0
	for i in shots:
		if randf() * 100.0 < float(w.get("rate", 0)): n += 1
	return n

static func roll_damage(att: Dictionary, def: Dictionary, part: String, ctx: Dictionary = {}) -> Dictionary:
	## Returns {dmg, crit, status, absorbed, dtype, leech (health the attacker gains, applied by combat)}
	var w: Dictionary = ctx.get("weapon", weapon(att))
	var base := float(randi_range(int(w["dmg"][0]), int(w["dmg"][1])))
	if w.get("melee", false): base += maxf(0.0, attr(att, "STR") - 5) + mod(att, "melee_dmg")
	var mult := 1.0 + (mod(att, "dmg_pct") + mod(att, "dmg_pct_" + String(w.get("skill", "unarmed")))) / 100.0
	# bonus (or malus) versus creature tags: from the weapon ("vs": {tag: pct}) and from the attacker ("dmg_vs_<tag>")
	var vs = w.get("vs", {})
	if vs is Dictionary:
		for t in vs:
			if has_tag(def, t): mult += float(vs[t]) / 100.0
	for t in VS_TAGS:
		if has_tag(def, t): mult += mod(att, "dmg_vs_" + t) / 100.0
	mult += special_damage(att, def, w, ctx) / 100.0
	if ctx.get("sneak", false): mult += 0.5 + mod(att, "sneak_dmg_pct") / 100.0
	mult = maxf(0.05, mult)
	var pd: Dictionary = PARTS.get(part, PARTS["torso"])
	mult *= float(pd["mult"])
	var cc := crit_chance(att) + float(w.get("crit", 0)) + float(pd.get("crit", 0)) + (25.0 if ctx.get("sneak", false) else 0.0)
	var crit: bool = ctx.get("force_crit", false) or randf() * 100.0 < cc
	if crit: mult *= maxf(1.0, 1.75 + (mod(att, "crit_mult") + float(w.get("crit_mult", 0))) / 100.0)
	var dtype: String = w.get("dtype", "normal")
	var dmg := base * mult
	# penetration may be negative (hollow-point rounds): armour then counts for more, up to 90% resistance
	var pen := clampf(float(w.get("pen", 0)) / 100.0 + (0.3 if crit else 0.0), -0.5, 1.0)
	if ctx.get("bypass_armor", false): pen = 1.0
	var dt := threshold(def, dtype) * (1.0 - pen)
	var dr := resist(def, dtype)
	if dr > 0: dr = minf(dr * (1.0 - pen), 90.0)
	var after := maxf(dmg - dt, dmg * 0.2) * (1.0 - dr / 100.0)
	after *= 1.0 + mod(def, "taken_pct_" + dtype) / 100.0 + mod(def, "taken_pct") / 100.0
	var out := {"dmg": maxi(1, int(round(after))), "crit": crit, "status": "", "absorbed": int(round(dmg - after)), "dtype": dtype, "leech": 0}
	var mech := has_tag(def, "machine")
	# lifesteal: weapon "leech" plus attacker mod "leech", in % of the damage dealt; machines have nothing to give
	var leech := float(w.get("leech", 0)) + mod(att, "leech")
	if leech > 0.0 and not mech: out["leech"] = maxi(1, int(round(out["dmg"] * leech / 100.0)))
	var st := ""
	var st_ch := 12.0 + (40.0 if crit else 0.0) + float(attr(att, "LCK"))
	if pd.has("status") and randf() * 100.0 < st_ch: st = pd["status"]
	if st == "":
		# weapon statuses: [[id, chance %]] built by _wdefault / weapon_of; plain dictionaries fall back to "status"
		var oh: Array = w.get("on_hit", [])
		if oh.is_empty() and w.has("status"): oh = [[w["status"], w.get("status_chance", 25)]]
		for e in oh:
			if mech and ["bleeding", "poisoned"].has(String(e[0])): continue
			if randf() * 100.0 < float(e[1]):
				st = String(e[0])
				break
	if st == "" and crit and part == "torso" and randf() < 0.35: st = "knockdown"
	if st == "" and crit and part == "head" and randf() < 0.5: st = "stunned"
	if mech and ["bleeding", "poisoned"].has(st): st = ""
	out["status"] = st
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
	return maxi(1, int(round(item_value(inst) * merchant_markup * (1.25 - t / 250.0) * (1.0 - mod(c, "price_pct") / 100.0) * standing_price(c, true))))

static func sell_price(c: Dictionary, inst: Dictionary) -> int:
	var t := float(skill(c, "trading"))
	# never above what the cheapest merchant would charge for the same thing, or trade becomes a money machine
	var cap := item_value(inst) * (1.25 - t / 250.0) * (1.0 - mod(c, "price_pct") / 100.0) * 0.9 * standing_price(c, true)
	return int(floor(minf(cap, item_value(inst) * clampf(0.35 + t / 300.0, 0.2, 0.9) * (1.0 + mod(c, "price_pct") / 100.0) * standing_price(c, false))))

static func standing_price(c: Dictionary, buying: bool) -> float:
	## A29: what the trader's faction thinks of the player moves the price (G.fac_price, scripts/systems/factions.gd).
	return float(G.fac_price(buying)) if is_same(c, G.player) else 1.0
