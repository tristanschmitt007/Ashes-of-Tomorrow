extends Node
## Survival and medical systems (agent A10).
##   timeout 300 ~/tools/godot --headless --path . -- --test=t_survival 2>&1 | grep -v -E "ALSA|alsa|dummy"
## Part 1 tests the rules in scripts/systems/survival.gd without a map, part 2 runs a small map made in memory with
## hazards, a bed and a fire, the rest and medical windows, the HUD strip and interruptions of sleep.
const Survival = preload("res://scripts/systems/survival.gd")
var main
var fails := 0
var checks := 0
var lg: Array = []
var reqs: Array = []
var keep_setting := 1

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL ", what)

func near(a: float, b: float, eps := 0.05) -> bool:
	return absf(a - b) <= eps

func logged(part: String) -> bool:
	for l in lg:
		if String(l).find(part) >= 0: return true
	return false

func req(what: String, arg = null) -> bool:
	for r in reqs:
		if r[0] == what and (arg == null or r[1] == arg): return true
	return false

func _fresh(level := 2) -> Dictionary:
	G.reset()
	G.settings["survival"] = level
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	G.remove_item(G.player, "bedroll", 1)      # everybody sets out with one (data/backgrounds.json); here it is given where it counts
	G.state["time"] = 10 * 60
	lg.clear()
	reqs.clear()
	return G.player

func _hours(n: int) -> void:
	## n hours in steps of one, with the needs held at zero so that only the thing under test runs
	for i in n:
		G.player["hunger"] = 0.0
		G.player["thirst"] = 0.0
		G.player["fatigue"] = 0.0
		G.pass_time(60)

func _inst(id: String) -> Dictionary:
	for it in G.player["inv"]:
		if it["id"] == id: return it
	return {}

func _use(id: String) -> bool:
	if G.count_item(G.player, id) < 1: G.add_item(G.player, G.make_item(id, 1))
	return G.use_item(G.player, _inst(id))

func _ready() -> void:
	await get_tree().process_frame
	keep_setting = int(G.settings.get("survival", 1))
	G.logged.connect(func(t, _k): lg.append(t))
	G.request.connect(func(w, a): reqs.append([w, a]))
	print("-- data"); _data()
	print("-- needs"); _needs()
	print("-- healing and sleep"); _sleep()
	print("-- radiation"); _radiation()
	print("-- disease and treatment"); _disease()
	print("-- chems"); _chems()
	print("-- injuries"); _injuries()
	print("-- hazards"); _hazards()
	print("-- doctor"); _doctor()
	print("-- map, windows, HUD"); await _game()
	G.settings["survival"] = keep_setting
	print("checks=%d fails=%d" % [checks, fails])
	if fails == 0: print("SURVIVAL OK")
	get_tree().quit()

# ---------------------------------------------------------------- part 1
func _data() -> void:
	var n_sv := 0
	for id in DB.statuses:
		var sd: Dictionary = DB.statuses[id]
		var d: Dictionary = Survival.sdef(id)
		if d.is_empty(): continue
		n_sv += 1
		ok(FileAccess.file_exists("res://assets/ui/status/%s.png" % sd.get("icon", id)), "%s has an icon" % id)
		ok(String(sd.get("name", "")) != "" and String(sd.get("desc", "")) != "", "%s has name and desc" % id)
		for k in ["next", "prev"]:
			if d.has(k): ok(DB.statuses.has(d[k]), "%s.%s exists" % [id, k])
		for k in ["cured_with", "eased_with"]:
			for s in d.get(k, []): ok(DB.statuses.has(s), "%s.%s names a status (%s)" % [id, k, s])
		if d.has("eased_with"): ok(d.has("prev"), "%s can be eased, so it needs prev" % id)
		for t in d.get("treat", []):
			ok(String(t.get("label", "")) != "" and t.has("dc") and t.has("time"), "%s treatment has label, dc, time" % id)
			for e in t.get("items", []): ok(DB.items.has(e[0]), "%s treatment item exists (%s)" % [id, e[0]])
			for tl in t.get("tools", []): ok(DB.items.has(tl), "%s treatment tool exists (%s)" % [id, tl])
			if t.has("to"): ok(DB.statuses.has(t["to"]), "%s treatment result exists" % id)
	ok(n_sv >= 35, "statuses with survival data: %d" % n_sv)
	for dz in Survival.DISEASES:
		for i in [1, 2, 3]: ok(DB.statuses.has("%s_%d" % [dz, i]) and Survival.sdef("%s_%d" % [dz, i]).get("disease", "") == dz, "disease %s stage %d" % [dz, i])
	for f in Survival.WD: ok(DB.statuses.has(Survival.WD[f]["st"]), "withdrawal status for " + f)
	for need in Survival.NEED:
		for s in Survival.NEED[need]["st"]: ok(DB.statuses.has(s), "need status " + s)
	for s in Survival.RAD_STATUSES: ok(DB.statuses.has(s), "rad status " + s)
	for id in Survival.CHEM.keys() + Survival.SICK_ITEMS.keys() + ["bedroll", "geiger_counter", "detox_tonic", "antirad"]: ok(DB.items.has(id), "item exists: " + id)
	for fn in ["rest_at", "clinic", "injure", "sicken", "treat_all", "sick", "injured", "need", "rad", "dependent", "sv_tick", "sv_used", "sv_rad"]: ok(G.has_method(fn), "G." + fn)

func _needs() -> void:
	var p := _fresh(2)
	G.pass_time(600)
	ok(near(p["hunger"], 22.0) and near(p["thirst"], 32.0) and near(p["fatigue"], 26.0), "full: 10 h give hunger 22, thirst 32, fatigue 26 (%.1f %.1f %.1f)" % [p["hunger"], p["thirst"], p["fatigue"]])
	ok(Survival.need_stage(p, "hunger") == 0 and not p["statuses"].has("hungry"), "no penalty yet")
	p["hunger"] = 60.5
	G.pass_time(1)
	ok(p["statuses"].has("hungry") and not p["statuses"].has("starving") and logged("stomach"), "above 60: hungry, with a log line")
	var str0 := Rules.attr(p, "STR")
	p["hunger"] = 86.0
	G.pass_time(1)
	ok(p["statuses"].has("starving") and not p["statuses"].has("hungry") and Rules.attr(p, "STR") == str0 - 1, "above 85: starving replaces hungry (STR %d -> %d)" % [str0, Rules.attr(p, "STR")])
	ok(Survival.heal_factor(p) == 0.0, "starving: no natural healing")
	ok(_use("ration_d4"), "eat a ration")
	ok(not p["statuses"].has("starving") and not p["statuses"].has("hungry") and float(p["hunger"]) < 30.0, "eating clears the stage at once")
	p["thirst"] = 90.0
	p["fatigue"] = 95.0
	G.pass_time(1)
	ok(p["statuses"].has("dehydrated") and p["statuses"].has("exhausted") and not p["statuses"].has("tired"), "dehydrated and exhausted")
	ok(G.need("thirst") == 90 and G.rad() == 0, "G.need / G.rad")
	# wasting
	p = _fresh(2)
	p["hunger"] = 100.0
	p["hp"] = 20                      # below the lowered maximum (starving takes Endurance and 10% of health)
	var hp0 := int(p["hp"])
	G.pass_time(60)
	ok(int(p["hp"]) == hp0 - 2, "full: starving costs 2 health an hour (%d -> %d)" % [hp0, int(p["hp"])])
	p["thirst"] = 100.0
	hp0 = int(p["hp"])
	for i in 60: G.pass_time(1)
	ok(int(p["hp"]) == hp0 - 6, "hunger and thirst together: 6 an hour, also minute by minute (%d -> %d)" % [hp0, int(p["hp"])])
	p["hp"] = 3
	G.pass_time(60)
	ok(int(p["hp"]) <= 0 and req("player_dead"), "full: it kills")
	p = _fresh(1)
	G.pass_time(600)
	ok(near(p["hunger"], 13.2) and near(p["thirst"], 19.2), "light: needs build at 60%% (%.1f %.1f)" % [p["hunger"], p["thirst"]])
	p["hunger"] = 100.0
	p["thirst"] = 100.0
	for i in 40: G.pass_time(120)
	ok(int(p["hp"]) == maxi(1, Rules.max_hp(p) / 4) and not req("player_dead"), "light: wasting stops at a quarter of health, never kills (hp %d of %d)" % [int(p["hp"]), Rules.max_hp(p)])
	p = _fresh(0)
	p["hunger"] = 90.0
	p["statuses"]["starving"] = 99999
	G.pass_time(240)
	ok(near(p["hunger"], 90.0) and near(p["fatigue"], 0.0) and not p["statuses"].has("starving"), "off: nothing builds, old penalties are lifted")

func _sleep() -> void:
	var p := _fresh(2)
	var rate := Rules.attr(p, "END") / 3.0 + Rules.mod(p, "regen")
	p["hp"] = 5
	for i in 180: G.pass_time(1)
	ok(int(p["hp"]) == 5 + int(floor(rate * 0.5 * 3.0)), "awake: healing adds up minute by minute (5 -> %d)" % int(p["hp"]))
	var bed: Dictionary = Survival.rest_spot(null, "bed")
	var ground: Dictionary = Survival.rest_spot(null, "ground")
	ok(bed["kind"] == "bed" and ground["kind"] == "ground" and Survival.rest_spot(null, "")["kind"] == "ground", "rest_spot kinds")
	G.add_item(p, G.make_item("bedroll", 1))
	ok(Survival.rest_spot(null, "")["kind"] == "bedroll", "a carried bedroll is used")
	G.remove_item(p, "bedroll", 1)
	p["hp"] = 5
	p["fatigue"] = 100.0
	p["hunger"] = 0.0
	p["thirst"] = 0.0
	Survival.sv(p)["regen"] = 0.0
	var r: Dictionary = Survival.rest_block(null, 2, bed)
	ok(r["hours"] == 2 and int(p["hp"]) == 5 + int(floor(rate * 3.5 * 2.0)), "two hours in a bed heal %d" % (int(p["hp"]) - 5))
	ok(near(p["fatigue"], 74.0) and near(p["hunger"], 2.64), "bed: fatigue -13 an hour, hunger at 60%% (%.1f, %.2f)" % [p["fatigue"], p["hunger"]])
	r = Survival.rest_block(null, 5, bed)
	ok(near(p["fatigue"], 9.0) and not p["statuses"].has("rested"), "five more hours: nearly rested out, but no single stretch was a night (%.1f)" % p["fatigue"])
	p["fatigue"] = 80.0
	r = Survival.rest_block(null, 7, bed)
	ok(p["statuses"].has("rested") and Rules.mod(p, "xp_pct") >= 5.0, "a full night in a bed: well rested")
	p["statuses"].erase("rested")
	p["fatigue"] = 100.0
	r = Survival.rest_block(null, 8, ground)
	ok(near(p["fatigue"], 100.0 - 8 * 13.0 * 0.55, 0.1) and not p["statuses"].has("rested"), "bare ground: %.1f fatigue left after 8 h" % p["fatigue"])
	p["fatigue"] = 65.0
	ok(Survival.hours_until_rested(p, bed) == 5 and Survival.hours_until_rested(p, ground) == 10, "hours until rested")
	G.state["time"] = 22 * 60 + 30
	ok(Survival.hours_until(6) == 8 and Survival.hours_until(20) == 22, "hours until dawn / dusk")
	p["fatigue"] = 50.0
	var t0 := int(G.state["time"])
	G.rest(4.0)
	ok(int(G.state["time"]) == t0 + 240 and near(p["fatigue"], 50.0 - 4 * 13.0 * 0.92, 0.1), "G.rest (world-map camp) keeps the old pace")
	# thirst wakes the sleeper
	p["thirst"] = 93.0
	p["fatigue"] = 100.0
	r = Survival.rest_block(null, 8, bed)
	ok(r["hours"] < 8 and String(r["stop"]).find("Thirst") >= 0, "thirst ends the night early (after %d h)" % r["hours"])
	var fc: Dictionary = Survival.forecast(p, 4, bed, true)
	ok(fc["fatigue"] < float(p["fatigue"]) and fc["thirst"] >= float(p["thirst"]), "forecast")

func _radiation() -> void:
	var p := _fresh(2)
	var res: float = 1.0 - Survival.rad_resist(p)
	G.rads(100)
	ok(near(p["rad"], 100.0 * res) and not p["statuses"].has("irradiated") and not req("rad_threshold"), "100 rads: nothing yet (%.0f)" % p["rad"])
	G.rads(150)
	ok(p["statuses"].has("irradiated") and req("rad_threshold", 1) and not req("rad_threshold", 2), "200 crossed: sick, request rad_threshold 1")
	G.rads(500)
	ok(p["statuses"].has("rad_sick3") and not p["statuses"].has("irradiated") and req("rad_threshold", 2) and req("rad_threshold", 3) and not req("rad_threshold", 4), "600 crossed: stage 3, requests 2 and 3 (%.0f)" % p["rad"])
	ok(Survival.heal_factor(p) == 0.0, "stage 3: nothing heals by itself")
	ok(_use("antirad"), "anti-rad tablets")
	ok(Survival.rad_level(p["rad"]) < 3 and p["statuses"].has(Survival.RAD_STATUSES[Survival.rad_level(p["rad"]) - 1]) and not p["statuses"].has("rad_sick3"), "medicine lowers the stage at once (%.0f rads)" % p["rad"])
	p["rad"] = 190.0
	Survival.rad_changed()
	ok(not p["statuses"].has("irradiated") and logged("lifts"), "below 200: the sickness lifts")
	reqs.clear()
	G.rads(40)
	ok(p["statuses"].has("irradiated") and not req("rad_threshold"), "crossing the same line again within a day: no second request")
	p["rad"] = 190.0
	Survival.rad_changed()
	G.state["time"] = int(G.state["time"]) + 1500
	G.rads(40)
	ok(req("rad_threshold", 1), "a day later it is offered again")
	var before := float(p["rad"])
	var res_now: float = 1.0 - Survival.rad_resist(p)      # the sickness costs Endurance, and with it resistance
	var got: float = Survival.absorb(p, 50.0)
	ok(res_now >= res and near(got, 50.0 * res_now) and near(p["rad"], before + got), "absorb applies resistance")
	p["rad"] = 850.0
	Survival.rad_changed()
	ok(p["statuses"].has("rad_sick4"), "800: acute")
	var hp0 := int(p["hp"])
	_hours(2)
	ok(int(p["hp"]) == mini(hp0, Rules.max_hp(p)) - 6, "acute: 3 health an hour (%d -> %d)" % [mini(hp0, Rules.max_hp(p)), int(p["hp"])])
	G.rads(400)
	G.pass_time(1)
	ok(float(p["rad"]) == 1000.0 and int(p["hp"]) <= 0 and req("player_dead"), "full: 1000 rads kill")
	p = _fresh(1)
	p["rad"] = 950.0
	G.rads(400)
	for i in 30: G.pass_time(120)
	ok(float(p["rad"]) < 1000.0 and int(p["hp"]) >= maxi(1, Rules.max_hp(p) / 4) and not req("player_dead") and p["statuses"].has("rad_sick4"), "light: capped below 1000, never lethal (hp %d)" % int(p["hp"]))
	p = _fresh(0)
	G.rads(1000)
	G.pass_time(600)
	ok(p["statuses"].has("irradiated") and not p["statuses"].has("rad_sick4") and req("rad_threshold", 4) and int(p["hp"]) > 0, "off: only the mild sickness, but the thresholds are still announced")

func _disease() -> void:
	var p := _fresh(2)
	ok(Survival.catch_disease(p, "rustlung") and p["statuses"].has("rustlung_1") and G.sick("rustlung") and G.sick() and not G.sick("gnaw"), "catch Rust Lung")
	ok(not Survival.catch_disease(p, "rustlung"), "not twice")
	G.sicken("cistern")
	ok(G.sick("cistern"), "G.sicken")
	p["statuses"].erase("cistern_1")
	p["statuses"].erase("rustlung_1")
	p["statuses"]["rustlung_2"] = 99999
	_hours(71)
	ok(p["statuses"].has("rustlung_2"), "stage 2 holds for 71 h")
	ok(near(Survival.time_left(p, "rustlung_2"), 60.0), "time_left: one hour")
	_hours(2)
	ok(p["statuses"].has("rustlung_3") and not p["statuses"].has("rustlung_2") and logged("gets worse"), "untreated it becomes stage 3")
	var hp0 := int(p["hp"])
	_hours(4)
	ok(int(p["hp"]) == mini(hp0, Rules.max_hp(p)) - 2, "stage 3 costs health (0.5 an hour)")
	p = _fresh(1)
	p["statuses"]["rustlung_2"] = 99999
	_hours(100)
	ok(p["statuses"].has("rustlung_2"), "light: twice the time (still stage 2 after 100 h)")
	_hours(45)
	ok(p["statuses"].has("rustlung_3"), "light: stage 3 after 144 h")
	var gone := 0
	var worse := 0
	for i in 40:
		p = _fresh(2)
		p["statuses"]["cistern_1"] = 99999
		_hours(37)
		if p["statuses"].has("cistern_2"): worse += 1
		elif not G.sick("cistern"): gone += 1
	ok(gone + worse == 40 and gone > 3 and worse > 3, "stage 1 either passes by itself or gets worse (%d / %d)" % [gone, worse])
	# field treatment
	p = _fresh(2)
	p["statuses"]["rustlung_1"] = 99999
	var t: Dictionary = Survival.sdef("rustlung_1")["treat"][0]
	ok(Survival.treat_chance(t, p) == clampi(50 + Rules.skill(p, "medicine") - int(t["dc"]), 5, 98), "treat chance = 50 + Medicine - dc")
	var r: Dictionary = Survival.treat(p, "rustlung_1", 0, 0.0)
	ok(not r["ok"] and String(r["msg"]).begins_with("Missing") and p["statuses"].has("rustlung_1"), "no supplies, no treatment: " + String(r["msg"]))
	G.give("herb_ashbloom", 2, true)
	G.give("water_clean", 2, true)
	var w0 := G.count_item(p, "water_clean")
	var t0 := int(G.state["time"])
	r = Survival.treat(p, "rustlung_1", 0, 99.9)
	ok(not r["ok"] and p["statuses"].has("rustlung_1") and G.count_item(p, "herb_ashbloom") == 1 and int(G.state["time"]) == t0 + 30, "a failed treatment uses up supplies and time")
	r = Survival.treat(p, "rustlung_1", 0, 0.0)
	ok(r["ok"] and not G.sick("rustlung") and G.count_item(p, "herb_ashbloom") == 0 and G.count_item(p, "water_clean") == w0 - 2, "a treatment that works cures it")
	p["statuses"]["rustlung_3"] = 99999
	G.give("antibiotics", 2, true)
	r = Survival.treat(p, "rustlung_3", 0, 0.0)
	ok(r["ok"] and p["statuses"].has("rustlung_1") and not p["statuses"].has("rustlung_3"), "stage 3 can only be pushed back to stage 1")
	p["statuses"].erase("rustlung_1")
	# medicines that act on relatives
	p["statuses"]["gnaw_2"] = 99999
	ok(Survival.cure_items("gnaw_2").is_empty(), "no medicine for it in the pack")
	G.give("antibiotics", 2, true)
	ok(Survival.cure_items("gnaw_2").size() == 1, "antibiotics are offered against Gnaw Fever")
	_use("antibiotics")
	ok(p["statuses"].has("gnaw_1") and not p["statuses"].has("gnaw_2"), "antibiotics push stage 2 back")
	_use("antibiotics")
	ok(not G.sick("gnaw"), "and cure stage 1")
	p["statuses"]["toxin"] = 720
	_use("antidote")
	ok(not p["statuses"].has("toxin"), "an antidote clears toxic blood")
	p["statuses"]["sepsis"] = 99999
	_use("antibiotics")
	ok(p["statuses"].has("infected") and not p["statuses"].has("sepsis"), "antibiotics turn blood poisoning back into an infection")
	_use("antibiotics")
	ok(not p["statuses"].has("infected"), "and then end it")
	# infection left alone
	p["statuses"]["infected"] = 99999
	_hours(49)
	ok(p["statuses"].has("sepsis") and not p["statuses"].has("infected"), "an infection reaches the blood after two days")
	p["hp"] = Rules.max_hp(p)
	hp0 = int(p["hp"])
	_hours(3)
	ok(int(p["hp"]) == hp0 - 6, "blood poisoning: 2 health an hour")
	p["hp"] = 2
	_hours(1)
	ok(int(p["hp"]) <= 0 and req("player_dead"), "full: it kills")
	# bad water
	p = _fresh(2)
	var tries := 0
	while not G.sick("cistern") and tries < 400:
		tries += 1
		p["thirst"] = 50.0
		_use("water_dirty")
	ok(G.sick("cistern"), "dirty water gives Cistern Fever sooner or later (after %d bottles)" % tries)
	var caught := 0
	for i in 200:
		p["statuses"].erase("cistern_1")
		p["thirst"] = 50.0
		p["rad"] = 0.0
		_use("water_dirty")
		if G.sick("cistern"): caught += 1
	ok(caught >= 4 and caught <= 50, "about one bottle in ten does it (%d of 200)" % caught)
	p = _fresh(0)
	for i in 60: _use("water_dirty")
	ok(not G.sick(), "off: no disease")
	ok(not Survival.catch_disease(p, "rustlung"), "off: not even on purpose")

func _addict(item: String) -> int:
	var n := 0
	while not G.dependent() and n < 300:
		n += 1
		_use(item)
	return n

func _chems() -> void:
	var p := _fresh(2)
	ok(Survival.chem_family("vodka", {}) == "alcohol" and Survival.chem_family("painkiller", {}) == "opiate" and Survival.chem_family("x", {"addict": 5}) == "stim" and Survival.chem_family("bread", {}) == "", "chem families")
	p["attrs"]["WIL"] = 1
	var n := _addict("morphine")
	ok(G.dependent() and p["statuses"].has("addicted") and logged("dependent on painkillers"), "morphine makes dependent (after %d doses)" % n)
	var deps: Array = Survival.dependencies(p)
	ok(deps.size() == 1 and deps[0]["family"] == "opiate" and not deps[0]["withdrawal"], "dependencies()")
	_hours(9)
	ok(not p["statuses"].has("wd_opiate"), "supplied for 9 h: no withdrawal")
	_hours(2)
	ok(p["statuses"].has("wd_opiate") and logged("Withdrawal"), "withdrawal after 10 h without")
	_use("painkiller")
	ok(not p["statuses"].has("wd_opiate") and G.dependent(), "any opiate ends the withdrawal and keeps the dependency")
	_hours(11)
	ok(p["statuses"].has("wd_opiate"), "and it comes back")
	_hours(73)
	ok(not p["statuses"].has("wd_opiate") and not p["statuses"].has("addicted") and not G.dependent() and logged("free of painkillers"), "three days of it and the dependency is over")
	n = _addict("chem_redmist")
	ok(G.dependent() and Survival.dependencies(p)[0]["family"] == "stim", "red mist: stimulant dependency")
	_hours(13)
	ok(p["statuses"].has("wd_stim") and Rules.mod(p, "fatigue_pct") >= 60.0, "stim crash")
	var f0 := float(p["fatigue"])
	G.pass_time(60)
	ok(near(float(p["fatigue"]) - f0, 2.6 * 1.6), "fatigue_pct acts: +%.2f an hour" % (float(p["fatigue"]) - f0))
	_use("detox_tonic")
	G.pass_time(1)
	ok(not p["statuses"].has("wd_stim") and not p["statuses"].has("addicted") and not G.dependent(), "the tonic ends dependency and withdrawal")
	p = _fresh(1)
	p["attrs"]["WIL"] = 1
	n = _addict("morphine")
	_hours(11)
	ok(p["statuses"].has("wd_opiate"), "light: withdrawal exists")
	_hours(37)
	ok(not G.dependent(), "light: over in a day and a half")
	p = _fresh(0)
	p["attrs"]["WIL"] = 1
	for i in 40: _use("morphine")
	ok(not G.dependent() and not p["statuses"].has("addicted"), "off: no dependency")

func _injuries() -> void:
	var p := _fresh(2)
	ok(Survival.injure(p, "legs") == "crippled_leg" and Rules.move_cost(p) == 2, "leg injury")
	ok(Survival.injure(p, "legs") == "", "not the same twice")
	ok(Survival.injure(p, "torso", "blunt") == "cracked_ribs" and Survival.injure(p, "torso", "normal") == "deep_wound", "torso: ribs or a deep wound")
	ok(Survival.injure(p, "head") == "concussion" and Survival.injure(p, "eyes") == "eye_injury" and Survival.injure(p, "arms") == "crippled_arm", "head, eyes, arms")
	for part in Survival.PARTS: ok(Survival.part_status(p, part) != "", "part_status " + part)
	ok(G.injured() and Survival.conditions(p).size() == 6 and Survival.conditions(p)[0]["kind"] == "injury", "conditions()")
	ok(Survival.outlook(p, "concussion").find("48 h") >= 0 and Survival.mods_text("cracked_ribs") != "", "outlook and effect texts")
	p["statuses"].erase("deep_wound")
	_hours(49)
	ok(not p["statuses"].has("concussion") and p["statuses"].has("cracked_ribs") and p["statuses"].has("crippled_leg"), "a concussion passes in two days, ribs take longer, a crippled leg stays")
	G.give("splint", 1, true)
	ok(Survival.treat(p, "crippled_leg", 0, 0.0)["ok"] and not p["statuses"].has("crippled_leg"), "a splint sets the leg")
	_use("medkit")
	ok(not p["statuses"].has("crippled_arm"), "a medkit still cures a crippled arm directly")
	p = _fresh(2)
	Survival.injure(p, "head")
	var bed: Dictionary = Survival.rest_spot(null, "bed")
	for i in 3:
		p["hunger"] = 0.0
		p["thirst"] = 0.0
		Survival.rest_block(null, 8, bed)
	ok(not p["statuses"].has("concussion"), "in a bed it heals in half the time")
	G.injure("eyes")
	G.treat_all()
	ok(not G.injured() and int(p["hp"]) == Rules.max_hp(p), "G.injure / G.treat_all")
	var hurt := 0
	for i in 300:
		p["statuses"].clear()
		Survival.on_hit({}, p, {"dmg": 30, "crit": true, "dtype": "normal", "status": ""})
		if G.injured(): hurt += 1
	ok(hurt > 90 and hurt < 220, "full: heavy critical hits injure about half the time (%d of 300)" % hurt)
	hurt = 0
	for i in 300:
		p["statuses"].clear()
		Survival.on_hit({}, p, {"dmg": 1, "crit": false, "dtype": "normal", "status": ""})
		if G.injured(): hurt += 1
	ok(hurt == 0, "scratches never injure")
	var rat: Dictionary = G.make_char("giant_rat")
	var bitten := 0
	for i in 600:
		p["statuses"].clear()
		Survival.on_hit(rat, p, {"dmg": 1, "crit": false, "dtype": "normal", "status": ""})
		if G.sick("gnaw"): bitten += 1
	ok(bitten > 3 and bitten < 80, "bites carry Gnaw Fever now and then (%d of 600)" % bitten)
	p = _fresh(0)
	hurt = 0
	for i in 100:
		Survival.on_hit(rat, p, {"dmg": 30, "crit": true, "dtype": "normal", "status": "poisoned"})
		if not Survival.conditions(p).is_empty(): hurt += 1
	ok(hurt == 0, "off: no injuries, no venom, no disease from hits")

func _hazards() -> void:
	var p := _fresh(2)
	var res: float = 1.0 - Survival.rad_resist(p)
	var out: Dictionary = Survival.expose({"rad": 4.0}, 10)
	ok(near(out["rads"], 40.0 * res) and near(p["rad"], 40.0 * res) and not logged("absorb"), "a rad zone: 4 a minute, quietly (%.1f)" % p["rad"])
	for i in 40: Survival.expose({"heat": 2}, 1)
	ok(p["statuses"].has("overheated") and Rules.mod(p, "thirst_pct") >= 100.0 and logged("heat is getting"), "heat level 2: overheated after 40 min")
	var th0 := float(p["thirst"])
	G.pass_time(60)
	ok(near(float(p["thirst"]) - th0, 6.4), "overheated: thirst twice as fast")
	Survival.expose({"heat": 2}, 60)
	ok(p["statuses"].has("heatstroke") and not p["statuses"].has("overheated"), "and heatstroke if you stay")
	Survival.expose({}, 20)
	ok(p["statuses"].has("overheated") and not p["statuses"].has("heatstroke"), "it eases outside")
	Survival.expose({}, 40)
	ok(not p["statuses"].has("overheated") and logged("balance"), "and passes")
	Survival.expose({"cold": 2, "fire": true}, 200)
	ok(not p["statuses"].has("chilled") and not p["statuses"].has("hypothermia"), "a fire keeps the cold off")
	Survival.expose({"cold": 2}, 40)
	ok(p["statuses"].has("chilled"), "without one: chilled")
	Survival.expose({"cold": 3}, 60)
	ok(p["statuses"].has("hypothermia"), "hypothermia")
	p["mods"] = {"dr_cold": 70}
	ok(Survival.eff_cold(p, 2) == 0 and Survival.eff_cold(p, 3) == 1, "cold resistance takes levels off")
	p.erase("mods")
	Survival.expose({}, 100)
	Survival.expose({"toxic": 2}, 20)
	ok(p["statuses"].has("toxin"), "fumes: toxic blood after a while")
	var tries := 0
	while not G.sick("rustlung") and tries < 200:
		tries += 1
		Survival.expose({"dust": 50.0}, 60)
	ok(G.sick("rustlung"), "dust gives Rust Lung (after %d h)" % tries)
	p = _fresh(2)
	p["mods"] = {"dr_poison": 50}
	for i in 100: Survival.expose({"dust": 50.0}, 60)
	ok(not G.sick("rustlung"), "a filter keeps the dust out")
	p = _fresh(0)
	out = Survival.expose({"rad": 2.0, "heat": 3, "toxic": 3, "dust": 90.0}, 200)
	ok(float(p["rad"]) > 100.0 and not p["statuses"].has("heatstroke") and not p["statuses"].has("toxin") and not G.sick(), "off: only the radiation counts")

func _doctor() -> void:
	var p := _fresh(2)
	p["hp"] = 10
	p["rad"] = 250.0
	Survival.rad_changed()
	Survival.injure(p, "legs")
	G.give("coin", 600, true)
	var list: Array = Survival.doctor_services(p, 1.0)
	var ids: Array = []
	var total := 0
	for e in list:
		ids.append(e["id"])
		total += int(e["price"])
	ok(ids.has("heal") and ids.has("rad") and ids.has("st:crippled_leg") and ids.size() == 3, "services: %s" % str(ids))
	var f: float = Survival.price_factor(1.0)
	ok(int(list[ids.find("st:crippled_leg")]["price"]) == maxi(1, int(round(45 * f))) and int(list[ids.find("rad")]["price"]) == int(ceil(3 * 30.0 * f)), "prices follow the Trading skill (factor %.2f)" % f)
	var half: Array = Survival.doctor_services(p, 0.5)
	ok(int(half[0]["price"]) < int(list[0]["price"]) and int(Survival.doctor_services(p, 0.0)[0]["price"]) == 0, "price_mult")
	var m0 := G.money()
	var r: Dictionary = Survival.doctor_do(p, "st:crippled_leg", 1.0)
	ok(r["ok"] and not p["statuses"].has("crippled_leg") and G.money() == m0 - int(r["paid"]) and int(r["paid"]) > 0, "the doctor sets the leg for %d tokens" % int(r["paid"]))
	m0 = G.money()
	r = Survival.doctor_do(p, "all", 1.0)
	ok(r["ok"] and int(p["hp"]) == Rules.max_hp(p) and float(p["rad"]) == 0.0 and not p["statuses"].has("irradiated") and G.money() < m0, "everything: healed and clean")
	ok(not Survival.doctor_do(p, "all", 1.0)["ok"], "nothing left to treat")
	G.remove_item(p, "coin", G.money())
	Survival.injure(p, "arms")
	r = Survival.doctor_do(p, "st:crippled_arm", 1.0)
	ok(not r["ok"] and p["statuses"].has("crippled_arm"), "no tokens, no treatment: " + String(r["msg"]))
	# dependency at the doctor's
	p["attrs"]["WIL"] = 1
	_addict("morphine")
	_hours(11)
	G.give("coin", 500, true)
	r = Survival.doctor_do(p, "st:addicted", 1.0)
	ok(r["ok"] and not G.dependent() and not p["statuses"].has("wd_opiate"), "a doctor ends a dependency")

# ---------------------------------------------------------------- part 2
func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame

func _game() -> void:
	var p := _fresh(2)
	var rows: Array = []
	for y in 20: rows.append("d".repeat(20))
	var def := {"id": "t_a10", "name": "Test Yard", "w": 20, "h": 20, "outdoor": true, "region": "iron_basin", "weather": ["clear"], "safe": true,
		"floor": rows, "floor_key": {"d": "dirt"}, "spawns": {"default": [10, 10]},
		"props": [{"id": "bed1", "prop": "bed", "x": 3, "y": 14}, {"id": "fire1", "prop": "campfire", "x": 13, "y": 14}, {"id": "rock1", "prop": "w_rock_uranium", "x": 16, "y": 3}],
		"hazards": [{"x": 2, "y": 2, "w": 4, "h": 4, "name": "Hot corner", "rad": 3}, {"x": 8, "y": 2, "w": 3, "h": 3, "name": "Boiler", "heat": 2}],
		"zones": [{"id": "cold", "x": 12, "y": 12, "w": 8, "h": 5, "cold": 2, "indoor": false}], "actors": []}
	G.state["maps"]["t_a10"] = {"def": def}
	G.state["weather"] = "clear"
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("t_a10", "default")
	gs.close_window()
	var m: MapView = gs.map
	m.paused = true
	var ext = m.ext.get("survival")
	ok(ext != null and ext.hazards.size() == 3 and ext.auras.size() == 1, "extension loaded: %d hazards, %d leaking props" % [ext.hazards.size() if ext else -1, ext.auras.size() if ext else -1])
	ok(String(m.props["bed1"]["def"].get("use", "")) == "rest_at('bed')" and m._interactive(m.props["bed1"]["def"]), "a plain bed can be slept in")
	# radiation zone, HUD
	var res: float = 1.0 - Survival.rad_resist(p)
	G.pass_time(5)
	ok(float(p["rad"]) == 0.0 and ext.dose == 0.0, "no radiation on open ground")
	ok(gs.hud._a10["food"]["cell"].visible and not gs.hud._a10["rad"]["cell"].visible, "HUD: need cells shown, RAD hidden while clean")
	m.player.teleport(Vector2i(3, 3))
	G.pass_time(5)
	ok(near(p["rad"], 15.0 * res) and ext.dose == 3.0 and logged("taste of metal"), "5 minutes in the hot corner: %.1f rads" % p["rad"])
	ok(gs.hud._a10["rad"]["cell"].visible and gs.hud._a10["rad"]["label"].text.begins_with("RAD 13") and gs.hud._a10["rad"]["label"].text.find("/min") < 0, "HUD shows the dose: " + gs.hud._a10["rad"]["label"].text)
	G.give("geiger_counter", 1, true)
	G.pass_time(1)
	ok(gs.hud._a10["rad"]["label"].text.find("+3.0/min") >= 0, "with a Geiger counter also the rate: " + gs.hud._a10["rad"]["label"].text)
	m.player.teleport(Vector2i(10, 10))
	G.pass_time(1)
	ok(ext.dose == 0.0 and logged("falls silent"), "leaving the zone")
	var at := {}
	for y in range(0, 12):
		for x in range(10, 20):
			var dd: int = Survival._prop_dist(m.props["rock1"], Vector2i(x, y))
			if dd >= 1 and dd <= 4 and not at.has(dd) and not m.is_blocked(Vector2i(x, y)): at[dd] = Vector2i(x, y)
	ok(at.has(1) and at.has(3) and at.has(4), "tiles at 1, 3 and 4 steps from the rock: " + str(at))
	for e in [[1, 0.8], [3, 0.4], [4, 0.0]]:
		m.player.teleport(at.get(e[0], Vector2i(10, 10)))
		G.pass_time(1)
		ok(near(ext.dose, e[1]), "uranium rock at %d steps: %.2f a minute" % [e[0], ext.dose])
	m.player.teleport(Vector2i(9, 3))
	for i in 5: G.pass_time(10)
	ok(p["statuses"].has("overheated") and logged("oven") and near(Survival.sv(p)["temp"], 60.0), "heat zone on the map: overheated after 50 minutes (%.0f)" % Survival.sv(p)["temp"])
	for i in 4: G.pass_time(10)
	ok(p["statuses"].has("heatstroke") and not p["statuses"].has("overheated"), "and heatstroke for those who stay")
	m.player.teleport(Vector2i(13, 13))
	for i in 12: G.pass_time(10)
	ok(ext.env["fire"] and int(ext.env["cold"]) == 2 and not p["statuses"].has("chilled") and not p["statuses"].has("overheated"), "cold zone, but next to the campfire")
	m.player.teleport(Vector2i(18, 14))
	for i in 5: G.pass_time(10)
	ok(not ext.env["fire"] and p["statuses"].has("chilled") and logged("Find a fire"), "cold zone away from the fire: chilled (%.0f)" % Survival.sv(p)["temp"])
	m.player.teleport(Vector2i(10, 10))
	for i in 6: G.pass_time(10)
	p["hunger"] = 70.0
	G.pass_time(1)
	ok(gs.hud._a10["food"]["stage"] == 1 and near(gs.hud._a10["food"]["bar"].value, 30.0, 0.5), "HUD food cell follows hunger")
	var icons := 0
	for ch in gs.hud._status.get_children():
		if not ch.is_queued_for_deletion(): icons += 1
	ok(p["statuses"].has("hungry") and icons == p["statuses"].size() - 1, "the status row leaves hunger to the need cell (%d icons, %d statuses)" % [icons, p["statuses"].size()])
	G.settings["survival"] = 0
	G.pass_time(1)
	ok(not gs.hud._a10["food"]["cell"].visible, "off: need cells hidden")
	G.settings["survival"] = 2
	p["hunger"] = 0.0
	p["thirst"] = 0.0
	# rest window at the bed
	m.player.teleport(Vector2i(4, 15))
	p["fatigue"] = 60.0
	gs.hud._a10["rest_btn"].pressed.emit()
	await get_tree().process_frame
	var w = gs.window
	ok(gs.window_name == "rest" and w.spot["kind"] == "bed" and w.hours == 5, "REST button: window opens at the bed, %d h proposed" % (w.hours if w else -1))
	var dg: Dictionary = Survival.rest_danger(m, w.spot)
	ok(dg["label"] == "SAFE" and dg["p"] == 0.0, "a safe map")
	w.set_hours(3)
	var t0 := int(G.state["time"])
	w.start(true)      # the hours in the window; the SLEEP button first shows the player going to bed (tests/t_sleep.gd)
	ok(w.running and w.asleep and w._b_sleep.disabled and not w._b_stop.disabled, "SLEEP starts")
	w.run_all()
	ok(not w.running and w.done == 3 and int(G.state["time"]) == t0 + 180 and near(p["fatigue"], 21.0), "3 h slept: fatigue %.1f" % p["fatigue"])
	w._b_wait.pressed.emit()
	w.step()
	ok(w.running and not w.asleep and w.done == 1 and float(p["fatigue"]) > 21.0, "WAIT: time passes awake")
	w._b_stop.pressed.emit()
	ok(not w.running, "GET UP stops")
	w.set_hours(2)
	w.start(true)
	for i in 30: w._process(0.1)
	ok(not w.running and w.done == 2, "the hours tick by themselves in _process")
	gs.close_window()
	await get_tree().process_frame
	m.interact(m.props["bed1"])
	await get_tree().process_frame
	ok(gs.window_name == "rest" and gs.window.spot["kind"] == "bed", "using the bed opens the rest window")
	gs.close_window()
	await get_tree().process_frame
	m.paused = false
	await _key(KEY_T)
	ok(gs.window_name == "rest", "key T opens the rest window")
	await _key(KEY_T)
	ok(gs.window == null, "and closes it")
	await _key(KEY_H)
	ok(gs.window_name == "medical" and not gs.window.doctor, "key H opens the medical window")
	gs.close_window()
	await get_tree().process_frame
	m.paused = true
	m.player.teleport(Vector2i(10, 10))
	ok(Survival.rest_spot(m, "")["kind"] == "ground" and not Survival.rest_spot(m, "")["fire"], "away from the bed: bare ground")
	m.player.teleport(Vector2i(12, 15))
	ok(Survival.rest_spot(m, "")["kind"] == "fire", "by the campfire")
	# danger
	m.def["safe"] = false
	m.player.teleport(Vector2i(3, 16))
	dg = Survival.rest_danger(m, Survival.rest_spot(m, ""))
	ok(dg["label"] == "UNEASY" and dg["p"] > 0.0 and dg["p"] < 0.03, "not a settlement: a small risk (%.3f an hour)" % dg["p"])
	G.settings["survival"] = 0
	ok(Survival.rest_danger(m, {})["p"] == 0.0, "off: nothing comes")
	G.settings["survival"] = 2
	G.spawn("raider_scav", 17, 3)
	var foe = m.actors[m.actors.size() - 1]
	dg = Survival.rest_danger(m, {})
	ok(foe.hostile_now and dg["label"] == "DANGEROUS" and dg["p"] >= 0.08, "a raider on the map: dangerous (%.2f an hour)" % dg["p"])
	ok(Survival.can_rest(m) == "", "but far enough away to lie down")
	m.def["safe"] = true
	ok(Survival.rest_danger(m, {})["label"] == "SAFE", "in a settlement a hostile %d steps away does not count" % MapView.hex_dist(foe.hex, m.player.hex))
	m.def["safe"] = false
	gs.open_window("rest")
	await get_tree().process_frame
	w = gs.window
	w.set_hours(24)
	w.start(true)
	w.run_all()
	var broken: bool = w.interrupted
	var slept: int = w.done
	await get_tree().process_frame
	ok(broken and gs.window == null and m.in_combat and MapView.hex_dist(foe.hex, m.player.hex) <= 10, "sleep is broken off: the raider is %d steps away and the fight is on (after %d h)" % [MapView.hex_dist(foe.hex, m.player.hex), slept])
	ok(Survival.can_rest(m) != "", "no rest during a fight")
	m.combat.stop()
	m._on_request("remove_actor", foe.id)
	p["statuses"].erase("groggy")
	p["hp"] = Rules.max_hp(p)
	var n0: int = m.actors.size()
	ok(Survival.interrupt(m, true) and m.actors.size() > n0 and m.in_combat and p["statuses"].has("groggy"), "an empty dangerous map: %d wanderers arrive" % (m.actors.size() - n0))
	m.combat.stop()
	for a in m.actors.duplicate():
		if a != m.player: m._on_request("remove_actor", a.id)
	p["statuses"].clear()
	p["hp"] = Rules.max_hp(p)
	# injuries through the combat signal
	var tries := 0
	while not G.injured() and tries < 60:
		tries += 1
		m.combat.hit.emit(null, m.player, {"dmg": 30, "crit": true, "dtype": "blunt", "status": ""})
	ok(G.injured(), "a heavy hit in combat leaves an injury (hit %d)" % tries)
	# medical window
	p["statuses"].clear()
	Survival.injure(p, "legs")
	p["statuses"]["hungry"] = 99999
	gs.hud.refresh()
	ok(gs.hud._a10["med_btn"].text == "MED!", "HUD: MED! when something needs care")
	gs.hud._a10["med_btn"].pressed.emit()
	await get_tree().process_frame
	w = gs.window
	ok(gs.window_name == "medical" and not w.doctor and w.sel == "crippled_leg", "MED button: window opens on the injury")
	ok(w.actions.size() == 2 and w.actions[0]["kind"] == "treat" and w.actions[0]["button"].disabled, "two treatments, none possible without supplies")
	G.give("splint", 30, true)
	w._refresh()
	ok(not w.actions[0]["button"].disabled and w.actions[1]["button"].disabled, "with a splint the first one is offered")
	tries = 0
	while p["statuses"].has("crippled_leg") and tries < 30:
		tries += 1
		w.actions[0]["button"].pressed.emit()
	ok(not p["statuses"].has("crippled_leg") and G.count_item(p, "splint") == 30 - tries and w.sel == "", "pressing the treatment sets the leg (%d tries)" % tries)
	w.select("hungry")
	ok(w.actions.is_empty(), "hunger has no treatment")
	p["statuses"]["bleeding"] = 6
	G.give("bandage", 1, true)
	var b0 := G.count_item(p, "bandage")
	w.select("bleeding")
	ok(w.actions.size() == 1 and w.actions[0]["kind"] == "item", "a bandage is offered against bleeding")
	w.actions[0]["button"].pressed.emit()
	ok(not p["statuses"].has("bleeding") and G.count_item(p, "bandage") == b0 - 1, "and used")
	G.add_companion("mara_voss")
	if G.companions() == 1:
		var mara: Dictionary = G.state["companions"][0]
		mara["statuses"]["crippled_arm"] = 9999
		mara["hp"] = 5
		w.select_patient(1)
		ok(is_same(w.patient, mara) and Survival.part_status(mara, "arms") == "crippled_arm", "a companion as patient")
		ok(is_same(Survival.medic(), mara) or Rules.skill(mara, "medicine") <= Rules.skill(p, "medicine"), "the best medic treats")
		G.give("medkit", 1, true)
		w.select("crippled_arm")
		var used := false
		for a in w.actions:
			if a["kind"] == "item" and a["inst"]["id"] == "medkit":
				a["button"].pressed.emit()
				used = true
				break
		ok(used and not mara["statuses"].has("crippled_arm") and int(mara["hp"]) > 5 and G.count_item(p, "medkit") == 0, "a medkit from the player's pack treats the companion")
	else:
		ok(false, "mara_voss could not be added as a companion")
	gs.close_window()
	await get_tree().process_frame
	# the doctor
	p["hp"] = 8
	Survival.injure(p, "head")
	G.remove_item(p, "coin", G.money())
	G.give("coin", 400, true)
	G.ctx = {"actor": {"name": "Dr. Test"}}
	G.clinic(1.0)
	await get_tree().process_frame
	w = gs.window
	ok(gs.window_name == "medical" and w.doctor and w.doc_name == "Dr. Test" and w.sel == "concussion", "G.clinic opens the surgery")
	ok(w.actions.size() == 1 and w.actions[0]["kind"] == "doctor", "the doctor offers to treat the concussion")
	var m0 := G.money()
	w.actions[0]["button"].pressed.emit()
	ok(not p["statuses"].has("concussion") and G.money() < m0, "paid and treated")
	w.do_doctor("all")
	ok(int(p["hp"]) == Rules.max_hp(p), "EVERYTHING heals the wounds")
	gs.close_window()
	await get_tree().process_frame
	gs.open_window("medical")
	await get_tree().process_frame
	ok(gs.window_name == "medical" and not gs.window.doctor, "the next plain opening is not a surgery")
	gs.close_window()
	await get_tree().process_frame
