extends RefCounted
## Survival and medical rules (agent A10). Static functions only; load with
##   const Survival = preload("res://scripts/systems/survival.gd")
##
## Who calls what:
##   G.pass_time            -> tick(minutes, resting)         healing, needs, sickness, disease, dependency
##   G.use_item             -> used(c, item_id, use)          dependency, bad water, medicines that act on related conditions
##   G.rads                 -> rad_changed()                  sickness stage and the request "rad_threshold" (level 1..4)
##   ext/survival.gd (map)  -> expose(env, minutes), on_hit(att_c, tgt_c, res)
##   windows rest / medical -> rest_spot, rest_danger, rest_hour, interrupt, treat, doctor_services, doctor_do
##
## G.settings["survival"]: 0 off (no needs, disease, dependency, injuries, exposure; radiation only makes mildly sick),
## 1 light (slower, never lethal, half the risks), 2 full.
##
## Player state lives in player["sv"] (JSON-safe, created on demand): regen / dmg (fractions of health), need_st,
## t {status: minutes in this stage}, chem {family: {tol, dep, last, wd}}, rad_lvl, rad_emit, temp, tox, warn.
##
## Data: data/statuses.json entries may carry "sv": {kind: need|rad|injury|infection|poison|disease|addiction|withdrawal|exposure,
##   part (injuries), disease + stage + prev + next + hours (untreated: next stage after so many hours; light mode doubles it),
##   recover (% chance to shake it off instead, plus Endurance), heal_hours (closes by itself), infect (% per 6 h),
##   drain (health per hour) + lethal, rads (per hour), cured_with / eased_with [status ids] (an item that cures one of these
##   cures this too / pushes it back to "prev"), price (doctor), treat [{label, items [[id, n]], tools [ids], dc, time, pain, to}]}.
## Map hazards (zones or the map key "hazards": [{x, y, w, h, name, rad, heat, cold, toxic, dust}]) are read by the extension.

const NEED := {
	"hunger": {"t": [60.0, 85.0], "st": ["hungry", "starving"], "label": "FOOD",
		"msg": ["Your stomach reminds you that it exists.", "You are starving. Your strength is going.", "You are starving to death."]},
	"thirst": {"t": [60.0, 85.0], "st": ["thirsty", "dehydrated"], "label": "WATER",
		"msg": ["Your mouth is dry. You need water.", "You are badly dehydrated. Your head pounds.", "You are dying of thirst."]},
	"fatigue": {"t": [70.0, 90.0], "st": ["tired", "exhausted"], "label": "REST",
		"msg": ["You are tired. Your aim wanders.", "You are exhausted. You can barely keep your eyes open.", "You cannot go on much longer without sleep."]},
}
const RAD_STATUSES := ["irradiated", "rad_sick2", "rad_sick3", "rad_sick4"]
const RAD_STEPS := [200.0, 400.0, 600.0, 800.0]
const RAD_MAX := 1000.0
const RAD_MSG := ["A metal taste, a slow nausea: radiation sickness.", "You are vomiting. The radiation is poisoning you.",
	"Your gums bleed and nothing heals. The dose is severe.", "Your body is failing. Get the radiation out of you or die."]
## Where the party sleeps: fat = share of the best fatigue recovery (13 points an hour), heal = multiplier on natural healing.
## "camp" is what G.rest() and the world-map camp use (the numbers of the old rules).
const SPOTS := {
	"bed": {"name": "Bed", "fat": 1.0, "heal": 3.5, "q": "good"},
	"tent": {"name": "Tent", "fat": 0.9, "heal": 2.8, "q": "decent"},
	"bedroll": {"name": "Bedroll", "fat": 0.85, "heal": 2.6, "q": "decent"},
	"camp": {"name": "Camp", "fat": 0.92, "heal": 3.0, "q": "decent"},
	"fire": {"name": "By the fire", "fat": 0.7, "heal": 2.2, "q": "rough"},
	"ground": {"name": "Bare ground", "fat": 0.55, "heal": 1.6, "q": "poor"},
}
const FAT_PER_HOUR := 13.0
const BED_PROPS := ["bed", "bunk", "cot", "mattress"]          # prop names that begin with one of these
const FIRE_PROPS := ["campfire", "fire_barrel", "stove", "w_barrel_stove"]
## Chem families (item "use" may name another with "family"). Anything else with "addict" counts as a stimulant.
const CHEM := {"vodka": "alcohol", "schnapps_plum": "alcohol", "radiator_spirit": "alcohol", "beer_dark": "alcohol", "wine_prewar": "alcohol",
	"morphine": "opiate", "painkiller": "opiate", "stim": "stim", "adrenal_shot": "stim", "chem_redmist": "stim", "chem_clearhead": "focus"}
const WD := {
	"alcohol": {"st": "wd_alcohol", "onset": 16, "name": "drink"},
	"opiate": {"st": "wd_opiate", "onset": 10, "name": "painkillers"},
	"stim": {"st": "wd_stim", "onset": 12, "name": "stimulants"},
	"focus": {"st": "wd_focus", "onset": 14, "name": "Clearhead"},
}
## What may make you ill when you swallow it: [disease, % chance]. An item "use" may carry its own "sick": [disease, pct].
const SICK_ITEMS := {"water_dirty": ["cistern", 12], "water_irradiated": ["cistern", 8], "rainwater": ["cistern", 3], "meat_raw": ["cistern", 6], "mushroom_glow": ["glowrot", 5]}
const DISEASES := {"rustlung": "Rust Lung", "cistern": "Cistern Fever", "gnaw": "Gnaw Fever", "glowrot": "Glow Rot"}
const CATCH_MSG := {
	"rustlung": "A dry cough that will not stop. The dust has got into your chest: Rust Lung.",
	"cistern": "Your gut clenches like a fist. That water was bad: Cistern Fever.",
	"gnaw": "The bite is hot and swollen. Something came with the teeth: Gnaw Fever.",
	"glowrot": "Pale patches on your skin, itching. In the dark they shine a little: Glow Rot.",
}
const PARTS := ["head", "eyes", "torso", "arms", "legs"]
const PART_NAMES := {"head": "Head", "eyes": "Eyes", "torso": "Torso", "arms": "Arms", "legs": "Legs"}
const TEMP_RATE := [0.0, 0.5, 1.2, 2.5]               # exposure points per minute at hazard level 0..3 (stage 1 at 40, stage 2 at 100)

static var sleep_kind := ""                           # set by rest_hour around G.pass_time(.., true): which SPOTS entry applies

# ---------------------------------------------------------------- basics
static func lvl() -> int:
	return clampi(int(G.settings.get("survival", 1)), 0, 2)

static func sv(c: Dictionary) -> Dictionary:
	if not (c.get("sv") is Dictionary): c["sv"] = {}
	return c["sv"]

static func sdef(status: String) -> Dictionary:
	var d = DB.statuses.get(status, {}).get("sv")
	return d if d is Dictionary else {}

static func skind(status: String) -> String:
	return String(sdef(status).get("kind", ""))

static func sname(status: String) -> String:
	return String(DB.statuses.get(status, {}).get("name", status.capitalize()))

static func _mine(c: Dictionary) -> bool:
	return not G.player.is_empty() and is_same(c, G.player)

static func _st_set(c: Dictionary, id: String, on: bool) -> void:
	if on:
		if not c["statuses"].has(id): c["statuses"][id] = 99999
	else:
		c["statuses"].erase(id)

static func _cap(c: Dictionary) -> void:
	## A new condition can lower maximum health; health follows at once instead of at the next time step.
	var mx := Rules.max_hp(c)
	if int(c.get("hp", 0)) > mx: c["hp"] = mx

static func _dict(s: Dictionary, key: String) -> Dictionary:
	if not (s.get(key) is Dictionary): s[key] = {}
	return s[key]

static func _warn(p: Dictionary, key: String, text: String, every := 180) -> void:
	## A warning that repeats at most every `every` game minutes.
	var w := _dict(sv(p), "warn")
	var now := int(G.state["time"])
	if w.has(key) and now - int(w[key]) < every: return
	w[key] = now
	G.say(text, "bad")

static func _die(text: String) -> void:
	G.player["hp"] = 0
	G.say(text, "bad")
	G.request.emit("player_dead", null)

# ---------------------------------------------------------------- the time step
static func tick(minutes: int, resting := false) -> void:
	if minutes <= 0 or G.player.is_empty(): return
	var p: Dictionary = G.player
	var L := lvl()
	var h := minutes / 60.0
	var spot: Dictionary = SPOTS.get(sleep_kind if sleep_kind != "" else "camp", SPOTS["camp"])
	var alive: bool = int(p.get("hp", 0)) > 0
	# 1. natural healing for everybody in the party; fractions are kept, so walking around heals as slowly as it should
	for c in G.party():
		if int(c.get("hp", 0)) <= 0: continue
		var cs := sv(c)
		var rate := (Rules.attr(c, "END") / 3.0 + Rules.mod(c, "regen")) * (float(spot["heal"]) if resting else 0.5)
		if is_same(c, p): rate *= heal_factor(p)
		var acc := float(cs.get("regen", 0.0)) + rate * h
		var mx := Rules.max_hp(c)
		if int(c["hp"]) >= mx:
			c["hp"] = mx
			acc = 0.0
		elif acc >= 1.0:
			var whole := int(floor(acc + 0.0001))
			acc -= whole
			c["hp"] = mini(mx, int(c["hp"]) + whole)
		cs["regen"] = maxf(acc, 0.0)
	if not alive: return
	var s := sv(p)
	# 2. needs
	if L > 0:
		var k := 0.6 if L == 1 else 1.0
		var slow := 0.6 if resting else 1.0
		p["hunger"] = minf(100.0, float(p.get("hunger", 0.0)) + h * 2.2 * k * slow * maxf(0.1, 1.0 + Rules.mod(p, "hunger_pct") / 100.0))
		p["thirst"] = minf(100.0, float(p.get("thirst", 0.0)) + h * 3.2 * k * slow * maxf(0.1, 1.0 + Rules.mod(p, "thirst_pct") / 100.0))
		if resting: p["fatigue"] = maxf(0.0, float(p.get("fatigue", 0.0)) - h * FAT_PER_HOUR * float(spot["fat"]))
		else: p["fatigue"] = minf(100.0, float(p.get("fatigue", 0.0)) + h * 2.6 * k * maxf(0.1, 1.0 + Rules.mod(p, "fatigue_pct") / 100.0))
	else:
		for id in p["statuses"].keys():
			if ["need", "exposure", "withdrawal", "disease", "addiction"].has(skind(id)): p["statuses"].erase(id)
	apply_needs(p)
	# 3. radiation sickness follows the dose
	rad_changed()
	if L == 2 and float(p.get("rad", 0.0)) >= RAD_MAX:
		_die("A thousand rads. Your body gives up the argument.")
		return
	# 4. conditions that run on their own clocks
	if L > 0:
		_progress(p, minutes, resting)
		_chem_tick(p, minutes)
		var bl := int(p["statuses"].get("bleeding", 0))
		if bl > 0 and bl <= minutes and not (G.mapview != null and G.mapview.get("in_combat") == true) and not p["statuses"].has("infected"):
			if randf() < (0.05 if L == 1 else 0.10):
				G.status_add(p, "infected")
				if p["statuses"].has("infected"): G.say("The wound closed dirty. It is hot to the touch: infected.", "bad")
	# 5. whatever is eating you
	var dph := 0.0
	var lethal := false
	var why: Array = []
	if L > 0:
		if float(p["hunger"]) >= 100.0:
			dph += 2.0 if L == 2 else 1.0
			why.append("hunger")
		if float(p["thirst"]) >= 100.0:
			dph += 4.0 if L == 2 else 2.0
			why.append("thirst")
		if not why.is_empty() and L == 2: lethal = true
		for id in p["statuses"]:
			var d := sdef(id)
			var dr := float(d.get("drain", 0.0))
			if dr <= 0.0: continue
			dph += dr * (1.0 if L == 2 else 0.5)
			why.append(sname(id).to_lower())
			if d.get("lethal", false) and L == 2: lethal = true
		var rph := 0.0
		for id in p["statuses"]: rph += float(sdef(id).get("rads", 0.0))
		if rph > 0.0: absorb(p, rph * h)
	if dph > 0.0:
		var dacc := float(s.get("dmg", 0.0)) + dph * h
		var lose := int(floor(dacc + 0.0001))          # sixty steps of a minute must cost what one step of an hour costs
		s["dmg"] = maxf(0.0, dacc - lose)
		var floor_hp := 0 if lethal else maxi(1, Rules.max_hp(p) / 4)
		if lose > 0 and int(p["hp"]) > floor_hp:
			p["hp"] = maxi(floor_hp, int(p["hp"]) - lose)
			_warn(p, "drain", "You are losing health: %s." % ", ".join(why), 120)
			if int(p["hp"]) <= 0:
				_die("It ends quietly: %s." % ", ".join(why))
				return
	else:
		s["dmg"] = 0.0
	if int(p["hp"]) > Rules.max_hp(p): p["hp"] = Rules.max_hp(p)

static func heal_factor(p: Dictionary) -> float:
	## Share of natural healing that still works (starving, dehydrated or wasting: none; radiation poisoning: half).
	var sts: Dictionary = p.get("statuses", {})
	if sts.has("starving") or sts.has("dehydrated"): return 0.0
	for id in sts:
		if float(sdef(id).get("drain", 0.0)) > 0.0: return 0.0
	return 0.5 if sts.has("rad_sick2") else 1.0

# ---------------------------------------------------------------- needs
static func need_stage(c: Dictionary, need: String) -> int:
	## 0 fine, 1 first penalty, 2 severe, 3 at the limit (hunger and thirst then cost health).
	var v := float(c.get(need, 0.0))
	var t: Array = NEED[need]["t"]
	if v >= 100.0: return 3
	if v > float(t[1]): return 2
	if v > float(t[0]): return 1
	return 0

static func apply_needs(p: Dictionary, announce := true) -> void:
	var L := lvl()
	var seen := _dict(sv(p), "need_st")
	for need in NEED:
		var nd: Dictionary = NEED[need]
		var st := need_stage(p, need) if L > 0 else 0
		_st_set(p, nd["st"][0], st == 1)
		_st_set(p, nd["st"][1], st >= 2)
		var key := String(nd["st"][0])          # not the need's own name: saves keep "hunger" / "thirst" / "fatigue" as floats
		if st > int(seen.get(key, 0)) and announce and _mine(p): G.say(nd["msg"][st - 1], "bad")
		seen[key] = st

# ---------------------------------------------------------------- radiation
static func rad_level(rad: float) -> int:
	var lv := 0
	for i in RAD_STEPS.size():
		if rad >= float(RAD_STEPS[i]): lv = i + 1
	return lv

static func rad_resist(c: Dictionary) -> float:
	return clampf((Rules.attr(c, "END") * 2 + Rules.mod(c, "rad_resist")) / 100.0, 0.0, 0.95)

static func absorb(c: Dictionary, amount: float) -> float:
	## Radiation from a place (quiet: no log line per minute). Returns what got through the character's resistance.
	if amount <= 0.0: return 0.0
	var r := amount * (1.0 - rad_resist(c))
	c["rad"] = clampf(float(c.get("rad", 0.0)) + r, 0.0, RAD_MAX)
	if _mine(c): rad_changed()
	return r

static func rad_changed() -> void:
	## Brings the sickness stage in line with the player's dose; announces a new stage and emits
	## G.request("rad_threshold", level) when 200 / 400 / 600 / 800 rads are crossed upwards (each level at most once a day).
	var p: Dictionary = G.player
	if p.is_empty(): return
	var L := lvl()
	var s := sv(p)
	var rad := clampf(float(p.get("rad", 0.0)), 0.0, RAD_MAX)
	if L < 2: rad = minf(rad, RAD_MAX - 1.0)
	p["rad"] = rad
	var lv := rad_level(rad)
	var old := int(s.get("rad_lvl", 0))
	s["rad_lvl"] = lv
	var shown := mini(lv, 1) if L == 0 else lv
	for i in RAD_STATUSES.size(): _st_set(p, RAD_STATUSES[i], shown == i + 1)
	if lv != old: _cap(p)
	if lv > old:
		if int(p.get("hp", 0)) > 0: G.say(RAD_MSG[lv - 1], "bad")
		var em := _dict(s, "rad_emit")
		var now := int(G.state["time"])
		for l in range(old + 1, lv + 1):
			if em.has(str(l)) and now - int(em[str(l)]) < 1440: continue
			em[str(l)] = now
			G.request.emit("rad_threshold", l)
	elif lv < old:
		G.say("The radiation sickness lifts." if lv == 0 else "The dose is going down. You feel a little less like dying.", "good")

# ---------------------------------------------------------------- conditions on their own clocks
static func _progress(p: Dictionary, minutes: int, resting: bool) -> void:
	var L := lvl()
	var tm := _dict(sv(p), "t")
	var sts: Dictionary = p["statuses"]
	for id in tm.keys():
		if not sts.has(id): tm.erase(id)
	for id in sts.keys():
		var d := sdef(id)
		if d.is_empty(): continue
		if d.has("heal_hours"):
			var speed := 1.0
			if resting: speed = 2.0 if sleep_kind == "bed" else 1.5
			var t := float(tm.get(id, 0.0)) + minutes * speed
			if t >= float(d["heal_hours"]) * 60.0:
				sts.erase(id)
				tm.erase(id)
				G.say("%s: healed." % sname(id), "good")
				continue
			tm[id] = t
			if d.has("infect") and not sts.has("infected") and not sts.has("sepsis"):
				if randf() < float(d["infect"]) / 100.0 * minutes / 360.0 * (0.5 if L == 1 else 1.0):
					G.status_add(p, "infected")
					if sts.has("infected"): G.say("Your %s is hot and swollen. It is infected." % sname(id).to_lower(), "bad")
		elif d.has("hours"):
			var t2 := float(tm.get(id, 0.0)) + minutes
			if t2 < stage_minutes(d):
				tm[id] = t2
				continue
			tm.erase(id)
			var rc := float(d.get("recover", 0.0))
			if rc > 0.0: rc += Rules.attr(p, "END") * 3.0 + (15.0 if (sts.has("rested") or sts.has("well_fed")) else 0.0)
			if randf() * 100.0 < rc:
				sts.erase(id)
				G.say("Your body has fought it off: %s is gone." % String(DISEASES.get(String(d.get("disease", "")), sname(id))), "good")
			else:
				var nx := String(d.get("next", ""))
				if nx != "" and DB.statuses.has(nx):
					sts.erase(id)
					sts[nx] = 99999
					G.say("Untreated, it gets worse: %s." % sname(nx), "bad")

static func stage_minutes(d: Dictionary) -> float:
	## How long a stage lasts before it gets worse (light mode gives twice the time).
	return float(d.get("hours", 0)) * 60.0 * (2.0 if lvl() == 1 else 1.0)

static func time_left(c: Dictionary, status: String) -> float:
	## Minutes until `status` gets worse (stages) or heals by itself (injuries); -1 when neither applies.
	var d := sdef(status)
	var t := float(_dict(sv(c), "t").get(status, 0.0))
	if d.has("heal_hours"): return maxf(0.0, float(d["heal_hours"]) * 60.0 - t)
	if d.has("hours") and String(d.get("next", "")) != "": return maxf(0.0, stage_minutes(d) - t)
	return -1.0

static func disease_of(c: Dictionary, disease := "") -> String:
	## Status id of the stage of `disease` this character has ("" = does not have it). disease "" = any disease.
	for id in c.get("statuses", {}):
		var d := sdef(id)
		if String(d.get("kind", "")) == "disease" and (disease == "" or String(d.get("disease", "")) == disease): return id
	return ""

static func catch_disease(c: Dictionary, disease: String, pct := 100.0) -> bool:
	## pct below 100 is a risk: halved in light mode and lowered by Endurance. 100 = certain (scripts).
	var L := lvl()
	var first := disease + "_1"
	if L == 0 or not DB.statuses.has(first) or disease_of(c, disease) != "": return false
	var ch := pct
	if pct < 100.0: ch = pct * (0.5 if L == 1 else 1.0) * maxf(0.2, 1.0 - Rules.attr(c, "END") * 0.04)
	if randf() * 100.0 >= ch: return false
	G.status_add(c, first, 99999)
	if not c["statuses"].has(first): return false
	_cap(c)
	if _mine(c): G.say(String(CATCH_MSG.get(disease, "You have caught something: %s." % sname(first))), "bad")
	return true

static func injure(c: Dictionary, part := "", dtype := "normal") -> String:
	## Gives an injury to a body part ("" = random). Returns the status id, "" when nothing new happened.
	if Rules.has_tag(c, "machine"): return ""
	if not PARTS.has(part) and part != "hands":
		var r := randf() * 100.0
		part = "torso" if r < 40.0 else ("legs" if r < 60.0 else ("arms" if r < 80.0 else ("head" if r < 94.0 else "eyes")))
	var id := "deep_wound"
	match part:
		"head": id = "concussion"
		"eyes": id = "eye_injury"
		"arms", "hands": id = "crippled_arm"
		"legs": id = "crippled_leg"
		_: id = "cracked_ribs" if ["blunt", "explosive"].has(dtype) else "deep_wound"
	if c["statuses"].has(id): return ""
	G.status_add(c, id, 99999)
	if not c["statuses"].has(id): return ""
	_cap(c)
	if _mine(c): G.say("Injury: %s. It needs treating (MED, key H)." % sname(id).to_lower(), "bad")
	return id

static func on_hit(att_c: Dictionary, tgt_c: Dictionary, res: Dictionary) -> void:
	## Called by the map extension for every hit in combat: heavy and critical hits on the player may leave an injury,
	## venom may linger, bites may carry Gnaw Fever.
	var L := lvl()
	if L == 0 or not _mine(tgt_c) or int(tgt_c.get("hp", 0)) <= 0: return
	var dmg := int(res.get("dmg", 0))
	var heavy: bool = dmg >= int(Rules.max_hp(tgt_c) * 0.3)
	var crit: bool = res.get("crit", false)
	if crit or heavy:
		var ch := (35.0 if L == 2 else 15.0) + (15.0 if (crit and heavy) else 0.0)
		if randf() * 100.0 < ch: injure(tgt_c, "", String(res.get("dtype", "normal")))
	if String(res.get("status", "")) == "poisoned" and not tgt_c["statuses"].has("toxin") and randf() < (0.3 if L == 2 else 0.15):
		G.status_add(tgt_c, "toxin")
		if tgt_c["statuses"].has("toxin"): G.say("The venom is in your blood. It will linger.", "bad")
	if not att_c.is_empty() and att_c.has("natural") and not Rules.has_tag(att_c, "machine") and not Rules.has_tag(att_c, "human"):
		catch_disease(tgt_c, "gnaw", 5.0)

# ---------------------------------------------------------------- chems, dependency, withdrawal
static func chem_family(id: String, u: Dictionary) -> String:
	if u.has("family"): return String(u["family"])
	if CHEM.has(id): return String(CHEM[id])
	return "stim" if u.has("addict") else ""

static func chem_use(p: Dictionary, id: String, u: Dictionary) -> void:
	var L := lvl()
	var f := chem_family(id, u)
	if L == 0 or not WD.has(f): return
	var ch := _dict(sv(p), "chem")
	var a: Dictionary = ch[f] if ch.get(f) is Dictionary else {"tol": 0.0, "dep": false, "last": 0, "wd": -1.0}
	a["tol"] = float(a.get("tol", 0.0)) + 1.0
	a["last"] = int(G.state["time"])
	ch[f] = a
	if a.get("dep", false):
		if float(a.get("wd", -1.0)) >= 0.0:
			a["wd"] = -1.0
			p["statuses"].erase(WD[f]["st"])
			G.say("The craving lets go of you. For now.", "dim")
		return
	if not u.has("addict"): return
	# the first dose carries the plain risk of the item; every dose within the last days adds half of it again
	var chance := float(u["addict"]) * (0.5 + 0.5 * float(a["tol"])) - Rules.attr(p, "WIL") * 2.0
	if L == 1: chance *= 0.5
	if randf() * 100.0 >= chance: return
	G.status_add(p, "addicted", 99999)
	if not p["statuses"].has("addicted"): return
	a["dep"] = true
	a["wd"] = -1.0
	G.say("You catch yourself counting how many are left. You are dependent on %s." % WD[f]["name"], "bad")

static func dependencies(p: Dictionary) -> Array:
	## Families the player is dependent on: [{family, name, withdrawal: bool, hours (until withdrawal starts, or left of it)}]
	var out: Array = []
	var ch: Dictionary = sv(p).get("chem", {}) if sv(p).get("chem") is Dictionary else {}
	var now := int(G.state["time"])
	for f in ch:
		var a: Dictionary = ch[f]
		if not a.get("dep", false) or not WD.has(f): continue
		var wd := float(a.get("wd", -1.0))
		var hrs := (wd_minutes() - wd) / 60.0 if wd >= 0.0 else (int(WD[f]["onset"]) * 60 - (now - int(a.get("last", now)))) / 60.0
		out.append({"family": f, "name": WD[f]["name"], "withdrawal": wd >= 0.0, "hours": maxf(0.0, hrs)})
	return out

static func wd_minutes() -> float:
	return (36.0 if lvl() == 1 else 72.0) * 60.0

static func _chem_tick(p: Dictionary, minutes: int) -> void:
	var ch := _dict(sv(p), "chem")
	if ch.is_empty(): return
	var now := int(G.state["time"])
	var detox: bool = not p["statuses"].has("addicted")       # the marker was cured (tonic, doctor): every dependency ends
	var left := 0
	var freed := false
	for f in ch.keys():
		var a: Dictionary = ch[f]
		a["tol"] = maxf(0.0, float(a.get("tol", 0.0)) - minutes / 1440.0)
		if not a.get("dep", false) or not WD.has(f):
			if float(a["tol"]) <= 0.0: ch.erase(f)
			continue
		var st: String = WD[f]["st"]
		if detox:
			a["dep"] = false
			a["wd"] = -1.0
			p["statuses"].erase(st)
			freed = true
			continue
		var wd := float(a.get("wd", -1.0))
		if wd < 0.0:
			if now - int(a.get("last", now)) >= int(WD[f]["onset"]) * 60:
				a["wd"] = 0.0
				p["statuses"][st] = 99999
				G.say("Your body wants its %s and is not getting it. Withdrawal: %s." % [WD[f]["name"], sname(st).to_lower()], "bad")
			left += 1
		else:
			wd += minutes
			a["wd"] = wd
			if wd >= wd_minutes():
				a["dep"] = false
				a["wd"] = -1.0
				a["tol"] = 0.0
				p["statuses"].erase(st)
				G.say("The worst is over. You are free of %s." % WD[f]["name"], "good")
			else:
				left += 1
	if freed: G.say("Your blood is your own again.", "good")
	if left == 0 and not detox and int(p["statuses"].get("addicted", 0)) >= 9000: p["statuses"].erase("addicted")

static func used(c: Dictionary, id: String, u: Dictionary) -> void:
	## Called by G.use_item after the plain effects of a consumable were applied.
	var cures: Array = u.get("cure", [])
	if not cures.is_empty():
		for st in c["statuses"].keys():
			var d := sdef(st)
			if _hits(d.get("cured_with", []), cures):
				c["statuses"].erase(st)
				if _mine(c): G.say("%s: cured." % sname(st), "good")
			elif _hits(d.get("eased_with", []), cures):
				c["statuses"].erase(st)
				var pv := String(d.get("prev", ""))
				if pv != "" and DB.statuses.has(pv): c["statuses"][pv] = 99999
				if _mine(c): G.say("The medicine pushes it back%s." % ((": " + sname(pv)) if pv != "" else ""), "good")
	if not _mine(c): return
	if u.has("rad"): rad_changed()
	chem_use(c, id, u)
	var risk = u.get("sick", SICK_ITEMS.get(id))
	if risk is Array and risk.size() >= 2: catch_disease(c, String(risk[0]), float(risk[1]))
	apply_needs(c, false)

static func _hits(a, b: Array) -> bool:
	if not (a is Array): return false
	for x in a:
		if b.has(x): return true
	return false

# ---------------------------------------------------------------- hazards of a place
static func eff_heat(p: Dictionary, level: int) -> int:
	if level <= 0: return 0
	var v := level - int(Rules.resist(p, "fire") / 35.0)
	if G.has_mut("cold_heart") or G.has_mut("gill_lungs"): v += 1
	return clampi(v, 0, 3)

static func eff_cold(p: Dictionary, level: int) -> int:
	if level <= 0 or G.has_mut("cold_heart"): return 0
	return clampi(level - int(Rules.resist(p, "cold") / 35.0), 0, 3)

static func expose(env: Dictionary, minutes: int) -> Dictionary:
	## What the player's tile does to them during `minutes`: env = {rad: rads per minute, heat / cold / toxic: level 0..3,
	## dust: % per hour to catch Rust Lung, fire: a fire burns close by}. Returns {rads: absorbed}.
	var out := {"rads": 0.0}
	var p: Dictionary = G.player
	if p.is_empty() or int(p.get("hp", 0)) <= 0 or minutes <= 0: return out
	var L := lvl()
	var s := sv(p)
	var rate := float(env.get("rad", 0.0))
	if rate > 0.0: out["rads"] = absorb(p, rate * minutes)
	if L == 0:
		s.erase("temp")
		s.erase("tox")
		return out
	var k := 0.6 if L == 1 else 1.0
	# temperature: an exposure meter that fills in the zone and empties outside it (or next to a fire, for cold)
	var heat := eff_heat(p, int(env.get("heat", 0)))
	var cold := 0 if env.get("fire", false) else eff_cold(p, int(env.get("cold", 0)))
	var temp := float(s.get("temp", 0.0))
	var push: float = float(TEMP_RATE[heat]) - float(TEMP_RATE[cold])
	if push != 0.0: temp = clampf(temp + push * k * minutes, -120.0, 120.0)
	else: temp = move_toward(temp, 0.0, 2.0 * minutes)
	s["temp"] = temp
	var stage := 0
	if absf(temp) >= 100.0: stage = 2
	elif absf(temp) >= 40.0: stage = 1
	var signed_stage := stage * (1 if temp > 0.0 else -1)
	var old := int(s.get("temp_st", 0))
	if signed_stage != old:
		s["temp_st"] = signed_stage
		if absi(signed_stage) > absi(old) or (signed_stage != 0 and signi(signed_stage) != signi(old)):
			G.say(["The cold is in your bones now. Hypothermia.", "The cold is getting into you.", "", "The heat is getting into you.", "Your head swims and you have stopped sweating. Heatstroke."][signed_stage + 2], "bad")
		elif signed_stage == 0:
			G.say("Your body finds its balance again.", "good")
	_st_set(p, "overheated", signed_stage == 1)
	_st_set(p, "heatstroke", signed_stage == 2)
	_st_set(p, "chilled", signed_stage == -1)
	_st_set(p, "hypothermia", signed_stage == -2)
	# fumes and leaking drums
	var tox_lv := int(env.get("toxic", 0))
	var tox := float(s.get("tox", 0.0))
	if tox_lv > 0:
		tox += tox_lv * minutes * k * (1.0 - clampf(Rules.resist(p, "poison"), 0.0, 100.0) / 100.0)
		if tox >= 30.0:
			tox = 0.0
			if not p["statuses"].has("toxin"):
				G.status_add(p, "toxin")
				if p["statuses"].has("toxin"): G.say("The fumes are in your blood now.", "bad")
			catch_disease(p, "glowrot", 12.0)
	else:
		tox = maxf(0.0, tox - minutes)
	s["tox"] = tox
	# dust and ash in the air; anything that filters poison filters this
	var dust := float(env.get("dust", 0.0))
	if dust > 0.0 and Rules.resist(p, "poison") < 30.0: catch_disease(p, "rustlung", minf(99.0, dust * minutes / 60.0))
	return out

# ---------------------------------------------------------------- sleeping and waiting
static func _prop_dist(pr: Dictionary, hx: Vector2i) -> int:
	var best := 999
	for t in pr.get("tiles", []): best = mini(best, MapView.hex_dist(t, hx))
	if best == 999:
		var pd: Dictionary = pr.get("def", {})
		best = MapView.hex_dist(Vector2i(int(pd.get("x", 0)), int(pd.get("y", 0))), hx)
	return best

static func prop_kind(prop_name: String) -> String:
	## "bed", "tent", "fire" or "" for a prop sprite name.
	for b in BED_PROPS:
		if prop_name.begins_with(b): return "bed"
	if prop_name.begins_with("tent"): return "tent"
	if FIRE_PROPS.has(prop_name): return "fire"
	return ""

static func rest_spot(map, hint := "") -> Dictionary:
	## Where the player would sleep right now: the best of a bed or tent within two steps, a carried bedroll, a fire
	## within three steps, the bare ground. `hint` (from a prop: rest_at('bed')) wins. Returns a SPOTS entry + {kind, fire}.
	var fire := false
	var near := ""
	if map != null and is_instance_valid(map) and map.player != null:
		var ph: Vector2i = map.player.hex
		for pid in map.props:
			var pr: Dictionary = map.props[pid]
			var pd: Dictionary = pr["def"]
			var k := prop_kind(String(pd.get("prop", "")))
			if String(pd.get("station", "")) == "campfire": k = "fire"
			if k == "": continue
			var d := _prop_dist(pr, ph)
			if k == "fire":
				if d <= 3: fire = true
			elif d <= 2 and (near == "" or k == "bed"):
				near = k
	var kind := hint if SPOTS.has(hint) else near
	if kind == "": kind = "bedroll" if G.count_item(G.player, "bedroll") > 0 else ("fire" if fire else "ground")
	var sp: Dictionary = (SPOTS[kind] as Dictionary).duplicate()
	sp["kind"] = kind
	sp["fire"] = fire
	return sp

static func _hostiles(map) -> Array:
	var out: Array = []
	if map == null or not is_instance_valid(map): return out
	for a in map.actors:
		if a.dead or not a.hostile_now or a.c.get("unconscious", false) or a.c.get("surrendered", false): continue
		out.append(a)
	return out

static func _threats(map) -> Array:
	## Hostiles close enough to find a sleeper: within 40 steps, in a settlement (people keep watch) only within 14.
	var out: Array = []
	if map == null or not is_instance_valid(map) or map.player == null: return out
	var reach := 14 if _settled(map) else 40
	for a in _hostiles(map):
		if MapView.hex_dist(a.hex, map.player.hex) <= reach: out.append(a)
	return out

static func _settled(map) -> bool:
	## A map that belongs to a settlement or town of the world map (people keep watch there).
	var def: Dictionary = map.def
	if def.get("safe", false): return true
	for lid in [String(map.id), String(def.get("loc", "")), String(def.get("location", ""))]:
		if lid == "": continue
		var ld: Dictionary = DB.locations.get(lid, {})
		if ["settlement", "town"].has(String(ld.get("type", ""))): return true
	for lid in DB.locations:
		var ld2: Dictionary = DB.locations[lid]
		if String(ld2.get("map", "")) == String(map.id) and ["settlement", "town"].has(String(ld2.get("type", ""))): return true
	return false

static func rest_danger(map, spot: Dictionary = {}) -> Dictionary:
	## {p: chance per hour that something finds the sleeper, label: SAFE | UNEASY | DANGEROUS, why: text}
	var out := {"p": 0.0, "label": "SAFE", "why": "Nobody will bother you here."}
	if map == null or not is_instance_valid(map) or map.player == null or lvl() == 0: return out
	var ph: Vector2i = map.player.hex
	var foes := _threats(map)
	var p := 0.0
	if not foes.is_empty():
		var near := 999
		for a in foes: near = mini(near, MapView.hex_dist(a.hex, ph))
		p = clampf(0.5 - near * 0.012, 0.08, 0.45)
		out["why"] = "There are hostiles close by. Sooner or later they will find you."
	else:
		if _settled(map): return out
		var def: Dictionary = map.def
		var danger := int(def.get("danger", DB.regions.get(String(def.get("region", "")), {}).get("danger", 2)))
		p = 0.012 * clampi(danger, 1, 5)
		if not def.get("outdoor", true) or map.in_zone_indoor(): p *= 0.5
		if G.night(): p *= 1.3
		if spot.get("fire", false): p *= 0.75
		out["why"] = "Nobody in sight, but this is nobody's safe place."
	p *= 1.0 - clampf(Rules.skill(G.player, "survival"), 0, 150) / 300.0
	if lvl() == 1: p *= 0.5
	out["p"] = p
	out["label"] = "DANGEROUS" if p >= 0.08 else "UNEASY"
	return out

static func can_rest(map) -> String:
	## "" when the player may sleep or wait here now, otherwise the reason.
	if G.player.is_empty() or int(G.player.get("hp", 0)) <= 0: return "The dead do not need rest."
	if map == null or not is_instance_valid(map) or map.player == null: return ""
	if map.in_combat: return "Not in the middle of a fight."
	var ph: Vector2i = map.player.hex
	for a in _hostiles(map):
		if a.aware or (MapView.hex_dist(a.hex, ph) <= 10 and map.los(a.hex, ph)): return "Enemies are too close to close your eyes."
	return ""

static func hours_until_rested(p: Dictionary, spot: Dictionary) -> int:
	return clampi(int(ceil(float(p.get("fatigue", 0.0)) / (FAT_PER_HOUR * float(spot.get("fat", 0.55))))), 1, 14)

static func hours_until(hour_of_day: int) -> int:
	## Whole hours from now until the next time the clock shows `hour_of_day`:00 (1..24).
	var now := int(G.state["time"]) % 1440
	var d := hour_of_day * 60 - now
	if d <= 0: d += 1440
	return clampi(int(ceil(d / 60.0)), 1, 24)

static func forecast(p: Dictionary, hours: int, spot: Dictionary, asleep: bool) -> Dictionary:
	## Rough needs after resting: {hunger, thirst, fatigue, hp}. Only for the display; the real step is tick().
	var L := lvl()
	var k := 0.0 if L == 0 else (0.6 if L == 1 else 1.0)
	var slow := 0.6 if asleep else 1.0
	var out := {"hunger": float(p.get("hunger", 0.0)), "thirst": float(p.get("thirst", 0.0)), "fatigue": float(p.get("fatigue", 0.0)), "hp": int(p.get("hp", 0))}
	out["hunger"] = minf(100.0, out["hunger"] + hours * 2.2 * k * slow * maxf(0.1, 1.0 + Rules.mod(p, "hunger_pct") / 100.0))
	out["thirst"] = minf(100.0, out["thirst"] + hours * 3.2 * k * slow * maxf(0.1, 1.0 + Rules.mod(p, "thirst_pct") / 100.0))
	if L > 0:
		if asleep: out["fatigue"] = maxf(0.0, out["fatigue"] - hours * FAT_PER_HOUR * float(spot.get("fat", 0.55)))
		else: out["fatigue"] = minf(100.0, out["fatigue"] + hours * 2.6 * k * maxf(0.1, 1.0 + Rules.mod(p, "fatigue_pct") / 100.0))
	var rate := (Rules.attr(p, "END") / 3.0 + Rules.mod(p, "regen")) * (float(spot.get("heal", 1.6)) if asleep else 0.5) * heal_factor(p)
	out["hp"] = mini(Rules.max_hp(p), int(out["hp"]) + int(maxf(0.0, rate) * hours))
	return out

static func rest_hour(map, spot: Dictionary, asleep := true) -> Dictionary:
	## One hour of sleep (or of waiting awake). Returns {stop: bool, why: text for the player, attack: bool}.
	var p: Dictionary = G.player
	var thirst0 := float(p.get("thirst", 0.0))
	var hunger0 := float(p.get("hunger", 0.0))
	sleep_kind = String(spot.get("kind", "ground")) if asleep else ""
	G.pass_time(60, asleep)
	sleep_kind = ""
	if int(p.get("hp", 0)) <= 0: return {"stop": true, "why": "", "attack": false}
	if map != null and is_instance_valid(map) and map.in_combat: return {"stop": true, "why": "", "attack": false}
	var dg := rest_danger(map, spot)
	if randf() < float(dg["p"]) * (1.0 if asleep else 0.6): return {"stop": true, "why": "", "attack": true}
	if asleep and lvl() > 0:
		if thirst0 < 95.0 and float(p["thirst"]) >= 95.0: return {"stop": true, "why": "Thirst wakes you. Your tongue is a strip of leather.", "attack": false}
		if hunger0 < 95.0 and float(p["hunger"]) >= 95.0: return {"stop": true, "why": "Hunger wakes you. There is nothing left in you to burn.", "attack": false}
	return {"stop": false, "why": "", "attack": false}

static func finish_sleep(hours: int, spot: Dictionary) -> void:
	## A long night in a bed (six hours) or under cover (eight) leaves the player well rested.
	if hours <= 0 or lvl() == 0: return
	var kind := String(spot.get("kind", "ground"))
	if (kind == "bed" and hours >= 6) or (["tent", "bedroll", "camp"].has(kind) and hours >= 8):
		if float(G.player.get("fatigue", 0.0)) <= 15.0:
			G.status_add(G.player, "rested")
			G.say("You wake rested, which is rarer than it should be.", "good")

static func rest_block(map, hours: int, spot: Dictionary, asleep := true) -> Dictionary:
	## Several hours in one go (tests, scripts). Returns {hours: done, stop: why, attack: bool}.
	var done := 0
	var r := {"stop": false, "why": "", "attack": false}
	while done < hours:
		r = rest_hour(map, spot, asleep)
		done += 1
		if r["stop"]: break
	if asleep: finish_sleep(done, spot)
	return {"hours": done, "stop": String(r["why"]), "attack": bool(r["attack"])}

static func _ring_hex(map, center: Vector2i, rmin: int, rmax: int) -> Vector2i:
	## A free tile at rmin..rmax steps from `center` from which `center` can be walked to; (-1, -1) when none was found.
	for i in 40:
		var hx := center + Vector2i(randi_range(-rmax, rmax), randi_range(-rmax, rmax))
		if not map.inside(hx) or map.is_blocked(hx) or map.occ.has(hx): continue
		var d := MapView.hex_dist(hx, center)
		if d < rmin or d > rmax: continue
		if (map.find_path(hx, center, null, 1) as Array).is_empty(): continue
		return hx
	return Vector2i(-1, -1)

static func _raid(map) -> Array:
	## Nobody hostile lives here: something from the region's encounter tables wanders in. Returns the new actors.
	var def: Dictionary = map.def
	var rid := String(def.get("region", ""))
	var danger := int(def.get("danger", DB.regions.get(rid, {}).get("danger", 2)))
	var ids: Array = []
	var total := 0.0
	for id in DB.encounters:
		var e = DB.encounters[id]
		if not (e is Dictionary) or String(e.get("kind", "")) != "hostile" or int(e.get("danger", 1)) > danger + 1: continue
		var rg = e.get("region", "any")
		if rg is Array:
			if not rg.has(rid) and not rg.has("any"): continue
		elif String(rg) != "any" and String(rg) != rid: continue
		if e.has("if") and String(e["if"]) != "" and not G.eval(e["if"]): continue
		ids.append(id)
		total += maxf(0.0, float(e.get("weight", 1.0)))
	if ids.is_empty() or total <= 0.0: return []
	var roll := randf() * total
	var pick: String = ids[ids.size() - 1]
	for id in ids:
		roll -= maxf(0.0, float(DB.encounters[id].get("weight", 1.0)))
		if roll < 0.0:
			pick = id
			break
	var cap := 3 if lvl() == 1 else 4
	var before: int = map.actors.size()
	var ph: Vector2i = map.player.hex
	for a in DB.encounters[pick].get("actors", []):
		if not (a is Array) or a.is_empty() or not DB.actors.has(String(a[0])): continue
		var n = a[1] if a.size() > 1 else 1
		if n is Array: n = randi_range(int(n[0]), int(n[n.size() - 1]))
		for i in int(n):
			if map.actors.size() - before >= cap: break
			var hx := _ring_hex(map, ph, 7, 10)
			if hx.x < 0: continue
			G.spawn(String(a[0]), hx.x, hx.y, String(a[2]) if a.size() > 2 else "")
	var out: Array = []
	for i in range(before, map.actors.size()):
		var na = map.actors[i]
		na.hostile_now = true
		out.append(na)
	return out

static func interrupt(map, asleep := true) -> bool:
	## Something finds the resting player. Hostiles of the map close in (up to three are moved to within eight steps if
	## they can walk to the player); on a map without hostiles a group from the region's encounter tables arrives.
	## Starts the fight and returns true; false when nothing could reach the player (a noise, no more).
	if map == null or not is_instance_valid(map) or map.player == null or map.in_combat: return false
	var ph: Vector2i = map.player.hex
	var foes := _threats(map)
	if foes.is_empty(): foes = _raid(map)
	if foes.is_empty(): return false
	foes.sort_custom(func(a, b): return MapView.hex_dist(a.hex, ph) < MapView.hex_dist(b.hex, ph))
	var come: Array = []
	for a in foes:
		if come.size() >= 3: break
		var d := MapView.hex_dist(a.hex, ph)
		if d > 10:
			if a.c.get("boss", false) or int(a.c.get("ap_max", 1)) <= 0: continue      # these keep their ground
			var hx := _ring_hex(map, ph, 6, 8)
			if hx.x < 0: continue
			a.teleport(hx)
		elif (map.find_path(a.hex, ph, a, 1) as Array).is_empty() and d > 1:
			continue
		a.aware = true
		come.append(a)
	if come.is_empty(): return false
	if asleep: G.status_add(G.player, "groggy", 2)
	G.say("You wake to movement close by. They have found you." if asleep else "You are no longer alone here.", "bad")
	map.combat.start(come[0], false)
	return true

# ---------------------------------------------------------------- treatment
static func medic() -> Dictionary:
	## Whoever in the party is best at Medicine and on their feet does the treating.
	var best: Dictionary = G.player
	for c in G.party():
		if int(c.get("hp", 0)) > 0 and Rules.skill(c, "medicine") > Rules.skill(best, "medicine"): best = c
	return best

static func treat_chance(t: Dictionary, medic_c: Dictionary = {}) -> int:
	var m: Dictionary = medic_c if not medic_c.is_empty() else medic()
	return clampi(50 + Rules.skill(m, "medicine") - int(t.get("dc", 30)) + int(Rules.mod(m, "med_pct") / 2.0), 5, 98)

static func treat_missing(t: Dictionary) -> Array:
	## Names of what the player's pack lacks for a treatment.
	var out: Array = []
	for e in t.get("items", []):
		if G.count_item(G.player, String(e[0])) < int(e[1]): out.append("%s x%d" % [DB.item(String(e[0])).get("name", e[0]), int(e[1])])
	for tl in t.get("tools", []):
		if G.count_item(G.player, String(tl)) < 1: out.append(String(DB.item(String(tl)).get("name", tl)))
	return out

static func treat(c: Dictionary, status: String, index: int, roll := -1.0) -> Dictionary:
	## Field treatment from the medical window: uses up the supplies, takes time, works with treat_chance().
	## Returns {ok, msg}. `roll` (0..100) fixes the dice for tests.
	var res := {"ok": false, "msg": ""}
	var list: Array = sdef(status).get("treat", [])
	if not c.get("statuses", {}).has(status) or index < 0 or index >= list.size():
		res["msg"] = "There is nothing to treat."
		return res
	if G.mapview != null and G.mapview.get("in_combat") == true:
		res["msg"] = "Not while somebody is trying to kill you."
		return res
	var t: Dictionary = list[index]
	var miss := treat_missing(t)
	if not miss.is_empty():
		res["msg"] = "Missing: " + ", ".join(miss)
		return res
	for e in t.get("items", []): G.remove_item(G.player, String(e[0]), int(e[1]))
	var m := medic()
	var ch := treat_chance(t, m)
	var r := roll if roll >= 0.0 else randf() * 100.0
	G.pass_time(int(t.get("time", 30)))
	Audio.sfx("heal")
	var pain := int(t.get("pain", 0))
	if r < ch:
		c["statuses"].erase(status)
		var to := String(t.get("to", ""))
		if to != "" and DB.statuses.has(to): c["statuses"][to] = 99999
		if pain > 0: c["hp"] = maxi(1, int(c["hp"]) - pain)
		res["ok"] = true
		res["msg"] = "%s: done. %s" % [String(t.get("label", "Treatment")), ("It is down to %s." % sname(to).to_lower()) if to != "" else ("%s is dealt with." % sname(status))]
		G.say(res["msg"], "good")
		if is_same(m, G.player): G.add_xp(maxi(5, int(t.get("dc", 30)) / 2))
	else:
		c["hp"] = maxi(1, int(c["hp"]) - pain - 1)
		res["msg"] = "%s: it did not take. The supplies are spent." % String(t.get("label", "Treatment"))
		G.say(res["msg"], "bad")
	G.changed.emit()
	return res

static func cure_items(status: String) -> Array:
	## Item instances in the player's pack that deal with `status` when used: a direct cure, a cure of a related
	## condition (cured_with / eased_with), anti-radiation medicine for the radiation stages.
	var out: Array = []
	var d := sdef(status)
	var rel: Array = [status]
	for k in ["cured_with", "eased_with"]:
		if d.get(k) is Array: rel.append_array(d[k])
	for it in G.player.get("inv", []):
		var u: Dictionary = DB.item(String(it.get("id", ""))).get("use", {})
		if u.is_empty(): continue
		if _hits(u.get("cure", []), rel) or (String(d.get("kind", "")) == "rad" and float(u.get("rad", 0.0)) < 0.0): out.append(it)
	return out

static func use_on(c: Dictionary, inst: Dictionary) -> bool:
	## Uses one piece of an item from the player's pack on a party member.
	var ok: bool = G.use_item(c, inst)
	if int(inst.get("n", 1)) <= 0: G.player["inv"].erase(inst)
	G.changed.emit()
	return ok

static func price_factor(mult := 1.0) -> float:
	var p: Dictionary = G.player
	return mult * (1.25 - Rules.skill(p, "trading") / 250.0) * (1.0 - Rules.mod(p, "price_pct") / 100.0)

static func doctor_services(c: Dictionary, mult := 1.0) -> Array:
	## Everything a doctor can do for this patient now: [{id: "heal" | "rad" | "st:<status>", label, price}]
	var out: Array = []
	var f := price_factor(mult)
	var miss := Rules.max_hp(c) - int(c.get("hp", 0))
	var open := false
	for st in ["bleeding", "poisoned", "burning"]:
		if c.get("statuses", {}).has(st): open = true
	if int(c.get("hp", 0)) > 0 and (miss > 0 or open):
		out.append({"id": "heal", "label": "Clean, stitch and dress the wounds (%d health)" % miss, "price": maxi(3, int(ceil(miss * 1.2 * f)))})
	for st in c.get("statuses", {}):
		var d := sdef(st)
		if not d.has("price"): continue
		out.append({"id": "st:" + st, "label": "Treat: %s" % sname(st), "price": maxi(1, int(round(float(d["price"]) * f)))})
	var rad := float(c.get("rad", 0.0))
	if rad >= 1.0: out.append({"id": "rad", "label": "Decontamination (%d rads)" % int(rad), "price": maxi(5, int(ceil(ceil(rad / 100.0) * 30.0 * f)))})
	if f <= 0.0:
		for e in out: e["price"] = 0          # clinic(0): a healer who asks nothing
	return out

static func doctor_do(c: Dictionary, service: String, mult := 1.0) -> Dictionary:
	## Buys one service ("all" = everything on the list). Returns {ok, msg, paid}.
	var res := {"ok": false, "msg": "", "paid": 0}
	var todo: Array = []
	for sv_ in doctor_services(c, mult):
		if service == "all" or String(sv_["id"]) == service: todo.append(sv_)
	if todo.is_empty():
		res["msg"] = "There is nothing to treat."
		return res
	var total := 0
	for sv_ in todo: total += int(sv_["price"])
	if G.money() < total:
		res["msg"] = "That costs %d tokens. You have %d." % [total, G.money()]
		return res
	G.remove_item(G.player, "coin", total)
	var healed := false
	for sv_ in todo:
		var id := String(sv_["id"])
		if id == "heal":
			healed = true
			for st in ["bleeding", "poisoned", "burning"]: c["statuses"].erase(st)
		elif id == "rad":
			c["rad"] = 0.0
		elif id.begins_with("st:"):
			c["statuses"].erase(id.substr(3))
	if _mine(c):
		rad_changed()
		_chem_tick(c, 0)
	G.pass_time(20 * todo.size())
	c["hp"] = Rules.max_hp(c) if healed else mini(int(c["hp"]), Rules.max_hp(c))      # after the maluses are gone
	Audio.sfx("heal")
	res["ok"] = true
	res["paid"] = total
	res["msg"] = "Paid %d tokens. %s" % [total, "Everything that can be mended is mended." if todo.size() > 1 else String(todo[0]["label"]) + ": done."]
	G.say(res["msg"], "good")
	G.changed.emit()
	return res

static func heal_all(c: Dictionary) -> void:
	## Script effect treat_all(): a healer sees to everything, free of charge.
	c["hp"] = Rules.max_hp(c)
	for st in c["statuses"].keys():
		if ["bleeding", "poisoned", "burning"].has(st) or sdef(st).has("price"): c["statuses"].erase(st)
	c["rad"] = 0.0
	if _mine(c):
		rad_changed()
		_chem_tick(c, 0)
	c["hp"] = Rules.max_hp(c)
	G.changed.emit()

# ---------------------------------------------------------------- what the windows and the HUD show
static func conditions(c: Dictionary) -> Array:
	## Statuses that belong on a medical chart, worst kinds first: [{id, kind, name}]. kind "wound" = bleeding, poison, burns.
	var order := ["injury", "wound", "infection", "poison", "disease", "rad", "withdrawal", "addiction", "exposure", "need"]
	var out: Array = []
	for id in c.get("statuses", {}):
		var k := skind(id)
		if k == "" and ["bleeding", "poisoned", "burning"].has(id): k = "wound"
		if k == "": continue
		out.append({"id": id, "kind": k, "name": sname(id)})
	out.sort_custom(func(a, b):
		var ia := order.find(a["kind"])
		var ib := order.find(b["kind"])
		return ia < ib if ia != ib else String(a["name"]) < String(b["name"]))
	return out

static func needs_care(c: Dictionary) -> bool:
	## Something a medic should look at (not plain hunger, thirst or tiredness).
	for e in conditions(c):
		if not ["need", "exposure"].has(e["kind"]): return true
	return false

static func part_status(c: Dictionary, part: String) -> String:
	## The injury status on a body part, "" when it is sound.
	for id in c.get("statuses", {}):
		var d := sdef(id)
		if String(d.get("kind", "")) == "injury" and String(d.get("part", "")) == part: return id
	return ""

static func mods_text(status: String) -> String:
	var m = DB.statuses.get(status, {}).get("mods")
	if not (m is Dictionary) or m.is_empty(): return ""
	var bits: Array = []
	for k in m:
		var v := float(m[k])
		bits.append("%s %s%s" % [UI.mod_name(k), "+" if v >= 0 else "", str(snappedf(v, 0.1)).trim_suffix(".0")])
	return ", ".join(bits)

static func outlook(c: Dictionary, status: String) -> String:
	## One line on where a condition is heading.
	var d := sdef(status)
	var left := int(c.get("statuses", {}).get(status, 0))
	var tl := time_left(c, status)
	var kind := String(d.get("kind", ""))
	if kind == "rad": return "Dose: %d rads. Anti-radiation medicine or a doctor takes it down; nothing else does." % int(c.get("rad", 0.0))
	if kind == "need": return "Eat, drink, sleep."
	if kind == "exposure": return "Get out of the heat or the cold. It passes when you do."
	if kind == "addiction":
		var bits: Array = []
		for e in dependencies(c):
			bits.append("%s: %s" % [e["name"], ("withdrawal, about %d h more" % int(ceil(e["hours"]))) if e["withdrawal"] else ("supplied, withdrawal in about %d h" % int(ceil(e["hours"])))])
		return "Dependent on " + "; ".join(bits) + "." if not bits.is_empty() else "It will pass."
	if kind == "withdrawal": return "Another dose ends it at once and starts the clock again. Otherwise it burns out in a few days."
	if d.has("heal_hours"): return "Closes by itself in about %d h, faster while you sleep.%s" % [int(ceil(tl / 60.0)), " Open flesh can become infected." if d.has("infect") else ""]
	if tl >= 0.0: return "Untreated it becomes %s in about %d h%s." % [sname(String(d.get("next", ""))).to_lower(), int(ceil(tl / 60.0)), (", unless your body shakes it off" if float(d.get("recover", 0.0)) > 0.0 else "")]
	if float(d.get("drain", 0.0)) > 0.0: return "It is costing you health every hour%s." % (" and it will kill you" if (d.get("lethal", false) and lvl() == 2) else "")
	if left > 0 and left < 9000: return "Wears off in about %d min." % left
	return "It stays until it is treated."

static func hud(ext = null) -> Dictionary:
	## What the HUD strip shows: {needs: bool, food / water / rest: 0..100 left, st_food / st_water / st_rest: stage 0..3,
	## rad, rad_lvl, dose (rads per minute here, -1 without a Geiger counter), care: bool}
	var p: Dictionary = G.player
	var out := {"needs": lvl() > 0, "food": 100.0 - float(p.get("hunger", 0.0)), "water": 100.0 - float(p.get("thirst", 0.0)), "rest": 100.0 - float(p.get("fatigue", 0.0)),
		"st_food": need_stage(p, "hunger"), "st_water": need_stage(p, "thirst"), "st_rest": need_stage(p, "fatigue"),
		"rad": float(p.get("rad", 0.0)), "rad_lvl": rad_level(float(p.get("rad", 0.0))), "dose": -1.0, "care": needs_care(p)}
	if ext != null and is_instance_valid(ext) and G.count_item(p, "geiger_counter") > 0: out["dose"] = float(ext.get("dose"))
	return out
