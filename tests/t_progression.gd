extends Node
## Progression test: perk data, level-up flow, character window (skills and perks).
##   timeout 120 ~/tools/godot --headless --path . -- --test=t_progression
## Optional screenshots (needs a display, e.g. xvfb-run with --rendering-driver opengl3): --shots=/tmp/a07/char
## Prints PROGRESSION OK only when every check passed.
var main
var fails := 0
var checks := 0

const WIN := "res://scripts/ui/windows/character.gd"
const CATS := ["combat", "stealth", "survival", "social", "tech", "mutation", "luck"]
const DTYPES := ["normal", "blunt", "fire", "energy", "electric", "poison", "psychic", "cold", "explosive"]
const PLAIN_MODS := ["skill_all", "skill_points", "max_hp", "max_hp_pct", "ap", "ap_first_round", "ap_move", "ap_aimed", "ac", "dr_all", "dt_all",
	"taken_pct", "dmg_pct", "melee_dmg", "to_hit", "to_hit_melee", "to_hit_ranged", "aim_pct", "crit", "crit_mult", "sneak_dmg_pct", "sequence",
	"sight", "bright_penalty", "carry", "carry_pct", "regen", "rad_resist", "med_pct", "hunger_pct", "thirst_pct", "price_pct", "xp_pct", "wear_pct",
	"stability", "mut_slots", "loot_luck"]
const FLAGS := ["ironhide", "rapid_knit", "spare_heart", "scar_memory", "bone_bloom", "shared_pain", "night_vision", "fearless", "mechanical"]
const NAMED := ["Gunslinger", "Silent Predator", "Master Mechanic", "Silver Tongue", "Wasteland Doctor", "Lucky Survivor", "Lone Wanderer", "Scavenger",
	"Mutation Specialist", "Beast Whisperer", "Heavy Weapons Expert", "Radiation Survivor"]

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL  ", what)
	elif _arg("v", "0") == "1":
		print("  ok    ", what)

func _shot(name: String) -> void:
	if _arg("shots") == "": return
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := "%s_%s.png" % [_arg("shots"), name]
	get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)

func mod_known(k: String) -> bool:
	if PLAIN_MODS.has(k): return true
	if k.begins_with("attr_"): return Rules.ATTRS.has(k.substr(5))
	if k.begins_with("dmg_pct_"): return DB.skills.has(k.substr(8))
	if k.begins_with("skill_"): return DB.skills.has(k.substr(6))
	if k.begins_with("taken_pct_"): return DTYPES.has(k.substr(10))
	if k.begins_with("dr_"): return DTYPES.has(k.substr(3))
	if k.begins_with("dt_"): return DTYPES.has(k.substr(3))
	return false

func flag_known(f: String) -> bool:
	if FLAGS.has(f): return true
	return f.begins_with("immune_") and DB.statuses.has(f.substr(7))

func validate_perks() -> void:
	print("-- perk data")
	ok(DB.perks.size() >= 45, "at least 45 perks (have %d)" % DB.perks.size())
	var names := {}
	var per_cat := {}
	for id in DB.perks:
		var d: Dictionary = DB.perks[id]
		var tag := "perk %s: " % id
		ok(String(d.get("name", "")) != "" and String(d.get("desc", "")).length() > 20, tag + "name and description")
		ok(not names.has(d.get("name", "")), tag + "unique name")
		names[d.get("name", "")] = true
		ok(CATS.has(d.get("cat", "")), tag + "category '%s'" % d.get("cat", ""))
		per_cat[d.get("cat", "")] = int(per_cat.get(d.get("cat", ""), 0)) + 1
		var ranks = d.get("ranks", 1)
		ok(float(ranks) == floor(float(ranks)) and int(ranks) >= 1 and int(ranks) <= 5, tag + "ranks")
		for k in d:
			ok(["name", "desc", "cat", "ranks", "req", "mods", "flags", "when"].has(k), tag + "known key '%s'" % k)
		ok(["", "solo", "party"].has(d.get("when", "")), tag + "when")
		var req: Dictionary = d.get("req", {})
		for k in req:
			ok(["level", "attrs", "skills", "perks"].has(k), tag + "known requirement '%s'" % k)
		ok(int(req.get("level", 1)) >= 1 and int(req.get("level", 1)) <= 30, tag + "level requirement")
		var ra: Dictionary = req.get("attrs", {})
		for a in ra:
			ok(Rules.ATTRS.has(a) and DB.attrs.has(a) and int(ra[a]) >= 1 and int(ra[a]) <= 10, tag + "attribute requirement %s %s" % [a, str(ra[a])])
		var rs: Dictionary = req.get("skills", {})
		for s in rs:
			ok(DB.skills.has(s) and int(rs[s]) >= 1 and int(rs[s]) <= 200, tag + "skill requirement %s %s" % [s, str(rs[s])])
		for q in req.get("perks", []):
			ok(DB.perks.has(q) and q != id, tag + "perk requirement %s" % q)
		var mods: Dictionary = d.get("mods", {})
		var flags: Array = d.get("flags", [])
		ok(mods.size() + flags.size() > 0, tag + "has an effect")
		for k in mods:
			ok(mod_known(k), tag + "mod key '%s' is understood by the rules" % k)
			ok((mods[k] is float or mods[k] is int) and float(mods[k]) != 0.0, tag + "mod value of %s" % k)
		for f in flags:
			ok(flag_known(f), tag + "flag '%s' is used by the code" % f)
		# the effect really reaches Rules.mod / Rules.has_flag
		var c := {"id": "player", "level": 1, "attrs": {}, "perks": {id: 1}, "skill_pts": {}, "statuses": {}, "muts": {}, "eq": {}, "inv": []}
		var comp_save: Array = G.state["companions"]
		G.state["companions"] = [{"id": "dummy"}] if d.get("when", "") == "party" else []
		for k in mods:
			ok(is_equal_approx(Rules.mod(c, k), float(mods[k])), tag + "Rules.mod(%s)" % k)
		for f in flags:
			ok(Rules.has_flag(c, f), tag + "Rules.has_flag(%s)" % f)
		G.state["companions"] = comp_save
	for cat in CATS:
		ok(int(per_cat.get(cat, 0)) >= 3, "category %s has perks (%d)" % [cat, int(per_cat.get(cat, 0))])
	for n in NAMED:
		ok(names.has(n), "named perk exists: %s" % n)
	# no perk is locked behind a chain that can never be met (requirement cycles)
	for id in DB.perks:
		var seen := {}
		var stack: Array = [id]
		var cyc := false
		while not stack.is_empty():
			var cur = stack.pop_back()
			for q in DB.perks.get(cur, {}).get("req", {}).get("perks", []):
				if q == id: cyc = true
				elif not seen.has(q):
					seen[q] = true; stack.append(q)
		ok(not cyc, "perk %s: no requirement cycle" % id)

func _to_next(p: Dictionary) -> int:
	## XP award that is just enough for the next level (the award is scaled by xp_pct).
	var need := Rules.xp_for_level(int(p["level"]) + 1) - int(p["xp"])
	return int(ceil(need / (1.0 + Rules.mod(p, "xp_pct") / 100.0)))

func _find_label(n: Node, text: String) -> bool:
	if n is Label and (n as Label).text.find(text) >= 0: return true
	if n is RichTextLabel and (n as RichTextLabel).text.find(text) >= 0: return true
	for ch in n.get_children():
		if _find_label(ch, text): return true
	return false

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 10 * 60
	var log: Array = []
	var requests: Array = []
	G.logged.connect(func(t, _k): log.append(t))
	G.request.connect(func(what, _a): requests.append(what))
	validate_perks()
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var p: Dictionary = G.player

	print("-- level-up flow")
	var per_level := Rules.skill_points_per_level(p)
	ok(per_level == 8 + 2 * Rules.attr(p, "INT"), "skill points per level = 8 + 2 x INT (%d)" % per_level)
	ok(int(p["level"]) == 1 and int(p["unspent_skill"]) == 0 and int(p["unspent_perk"]) == 0, "fresh character has nothing to spend")
	ok(not gs.hud._level_btn.visible, "HUD LEVEL UP button hidden at start")
	G.add_xp(Rules.xp_for_level(2) - 1)
	ok(int(p["level"]) == 1, "one XP short of level 2 stays level 1")
	p["hp"] = 3
	G.add_xp(1)
	ok(int(p["level"]) == 2, "level 2 at %d XP" % Rules.xp_for_level(2))
	ok(int(p["unspent_skill"]) == per_level, "level 2 grants %d skill points (have %d)" % [per_level, int(p["unspent_skill"])])
	ok(int(p["unspent_perk"]) == 1, "level 2 grants a perk point")
	ok(int(p["hp"]) == Rules.max_hp(p), "level-up restores health")
	ok(requests.has("level_up"), "level_up request emitted")
	ok(gs.hud._level_btn.visible, "HUD LEVEL UP button visible")
	G.add_xp(Rules.xp_for_level(4) - int(p["xp"]))
	ok(int(p["level"]) == 4, "several levels in one award: level 4 (is %d)" % int(p["level"]))
	ok(int(p["unspent_skill"]) == 3 * per_level, "three levels of skill points (%d)" % int(p["unspent_skill"]))
	ok(int(p["unspent_perk"]) == 2, "perk points at levels 2 and 4 only (%d)" % int(p["unspent_perk"]))
	G.add_xp(0); G.add_xp(-50)
	ok(int(p["xp"]) == Rules.xp_for_level(4), "zero or negative XP is ignored")

	print("-- opening the window")
	var ev := InputEventKey.new()
	ev.keycode = KEY_C; ev.pressed = true
	gs._unhandled_key_input(ev)
	ok(gs.window_name == "character", "key C opens the character window")
	gs.close_window()
	gs.hud._btn["character"].pressed.emit()
	ok(gs.window_name == "character", "HUD CHAR button opens the character window")
	gs.close_window()
	gs.hud._level_btn.pressed.emit()
	ok(gs.window_name == "character" and gs.window != null, "HUD LEVEL UP button opens the character window")
	var win = gs.window
	ok(win.get_script() == load(WIN), "window runs character.gd")
	ok(win._tab == "skills", "with unspent skill points it opens on SKILLS")
	ok(win.plus_btn.size() == DB.skills.size() and win.minus_btn.size() == DB.skills.size(), "plus and minus buttons for all %d skills" % DB.skills.size())
	ok(DB.skills.size() == 19, "19 skills")

	print("-- skills: nothing is committed before CONFIRM")
	var total := int(p["unspent_skill"])
	var pistols0 := Rules.skill(p, "pistols")
	var science0 := Rules.skill(p, "science")
	for i in 5: win.plus_btn["pistols"].pressed.emit()
	for i in 10: win.plus_btn["science"].pressed.emit()
	for i in 2: win.minus_btn["science"].pressed.emit()
	ok(win.pending_total() == 13 and win.points_left() == total - 13, "13 points placed, %d left" % win.points_left())
	ok(win.projected("pistols") == pistols0 + 10, "tagged skill gains 2 per point (preview %d)" % win.projected("pistols"))
	ok(win.projected("science") == science0 + 8, "untagged skill gains 1 per point (preview %d)" % win.projected("science"))
	ok(int(p["unspent_skill"]) == total and (p["skill_pts"] as Dictionary).is_empty(), "G.player untouched before CONFIRM")
	ok(Rules.skill(p, "pistols") == pistols0, "Rules.skill unchanged before CONFIRM")
	ok(not win.skill_sub("stealth") and win.minus_btn["stealth"].disabled, "minus does nothing on a skill without placed points")
	ok(not win.confirm_btn.disabled, "CONFIRM enabled while points are placed")
	await _shot("skills")
	gs.close_window()
	ok(int(p["unspent_skill"]) == total and (p["skill_pts"] as Dictionary).is_empty(), "closing without CONFIRM keeps the points unspent")
	gs.open_window("character")
	win = gs.window
	ok(win.pending_total() == 0, "reopened window has no placed points")
	ok(win.confirm_btn.disabled, "CONFIRM disabled with nothing placed")
	for i in 3: win.plus_btn["melee"].pressed.emit()
	win.reset_btn.pressed.emit()
	ok(win.pending_total() == 0 and win.points_left() == total, "RESET takes placed points back")

	print("-- skills: CONFIRM")
	for i in 5: win.plus_btn["pistols"].pressed.emit()
	for i in 8: win.plus_btn["science"].pressed.emit()
	win.confirm_btn.pressed.emit()
	ok(int(p["skill_pts"].get("pistols", 0)) == 10 and int(p["skill_pts"].get("science", 0)) == 8, "skill_pts written: pistols %s, science %s" % [str(p["skill_pts"].get("pistols")), str(p["skill_pts"].get("science"))])
	ok(int(p["unspent_skill"]) == total - 13, "13 points paid (%d left)" % int(p["unspent_skill"]))
	ok(Rules.skill(p, "pistols") == pistols0 + 10 and Rules.skill(p, "science") == science0 + 8, "Rules.skill reflects the points: pistols %d, science %d" % [Rules.skill(p, "pistols"), Rules.skill(p, "science")])
	ok(G.skill("pistols") == pistols0 + 10, "script query skill('pistols') agrees")
	win = gs.window
	ok(win != null and win.pending_total() == 0, "window still open and clean after CONFIRM")
	var medicine0 := Rules.skill(p, "medicine")
	var rest := int(p["unspent_skill"])
	var placed := 0
	for i in 500:
		if win.plus_btn["medicine"].disabled: break
		win.plus_btn["medicine"].pressed.emit()
		placed += 1
	ok(placed == rest and win.points_left() == 0, "cannot place more points than are available (%d of %d)" % [placed, rest])
	ok(not win.skill_add("stealth"), "skill_add refuses when no points are left")
	win.confirm_btn.pressed.emit()
	ok(int(p["unspent_skill"]) == 0, "all skill points spent")
	ok(Rules.skill(p, "medicine") == mini(200, medicine0 + 2 * rest), "medicine %d -> %d" % [medicine0, Rules.skill(p, "medicine")])
	win = gs.window
	ok(win.plus_btn.is_empty() and win.confirm_btn == null, "no plus/minus/CONFIRM without unspent points")
	# skill cap
	p["unspent_skill"] = 400
	win.refresh()
	for i in 500:
		if not win.skill_add("medicine"): break
	ok(win.projected("medicine") == 200 and win.plus_btn["medicine"].disabled, "skills stop at 200")
	win.skills_reset()
	p["unspent_skill"] = 0
	win.refresh()

	print("-- perks")
	win._tab_btn["perks"].pressed.emit()
	ok(win._tab == "perks", "PERKS tab button switches tab")
	ok(win.perk_btn.size() == DB.perks.size(), "every perk is listed (%d rows)" % win.perk_btn.size())
	var st: Dictionary = win.perk_state("gunslinger")
	ok(not st["ok"] and (st["missing"] as Array).has("Agility 6"), "Gunslinger unavailable, missing: %s" % str(st["missing"]))
	ok(win.perk_btn["gunslinger"].text.find("needs") >= 0 and win.perk_btn["gunslinger"].text.find("Agility 6") >= 0, "greyed row names the missing requirement: '%s'" % win.perk_btn["gunslinger"].text.strip_edges())
	win.perk_btn["gunslinger"].pressed.emit()
	ok(win.sel_perk == "gunslinger" and win.take_btn == null and not win.perk_take(), "an unavailable perk cannot be taken")
	st = win.perk_state("snap_focus")
	ok((st["missing"] as Array).has("Level 10") and (st["missing"] as Array).has("Perk: Dead Aim"), "level and perk requirements reported: %s" % str(st["missing"]))
	ok(win.perk_state("quick_study")["ok"], "Quick Study is available")
	win.perk_btn["quick_study"].pressed.emit()
	ok(win.take_btn != null, "TAKE button shown for an available perk")
	win.take_btn.pressed.emit()
	ok(win.confirm_perk == "quick_study" and win.yes_btn != null and win.no_btn != null, "taking asks for confirmation")
	ok((p["perks"] as Dictionary).is_empty() and int(p["unspent_perk"]) == 2, "nothing taken before the answer")
	await _shot("perks")
	win.no_btn.pressed.emit()
	ok((p["perks"] as Dictionary).is_empty() and int(p["unspent_perk"]) == 2 and win.confirm_perk == "", "NO takes nothing")
	win.take_btn.pressed.emit()
	win.yes_btn.pressed.emit()
	ok(int(p["perks"].get("quick_study", 0)) == 1 and int(p["unspent_perk"]) == 1, "YES grants the perk and pays one point")
	ok(is_equal_approx(Rules.mod(p, "xp_pct"), 5.0), "Rules.mod(xp_pct) = %s" % str(Rules.mod(p, "xp_pct")))
	ok(G.has_perk("quick_study"), "script query has_perk agrees")
	var xp0 := int(p["xp"])
	G.add_xp(100)
	ok(int(p["xp"]) == xp0 + 105, "Quick Study: 100 XP became %d" % (int(p["xp"]) - xp0))
	win.perk_btn["lone_wanderer"].pressed.emit()
	win.take_btn.pressed.emit()
	win.yes_btn.pressed.emit()
	ok(int(p["perks"].get("lone_wanderer", 0)) == 1 and int(p["unspent_perk"]) == 0, "second perk taken, no points left")
	ok(is_equal_approx(Rules.mod(p, "dmg_pct"), 10.0) and is_equal_approx(Rules.resist(p, "fire"), 6.0), "Lone Wanderer active when alone (dmg_pct %s)" % str(Rules.mod(p, "dmg_pct")))
	G.state["companions"].append({"id": "dummy"})
	ok(is_equal_approx(Rules.mod(p, "dmg_pct"), 0.0), "Lone Wanderer inactive with a companion")
	G.state["companions"].clear()
	win.perk_btn["hard_to_kill"].pressed.emit()
	ok(win.take_btn == null and not win.perk_take() and not win.perk_confirm(), "no perk without a perk point")
	ok((p["perks"] as Dictionary).size() == 2, "still two perks")
	await _shot("perks_owned")

	print("-- G.perk / G.train")
	for i in 6: G.perk("quick_study")
	ok(int(p["perks"]["quick_study"]) == 3, "G.perk stops at the top rank (rank %d)" % int(p["perks"]["quick_study"]))
	ok(is_equal_approx(Rules.mod(p, "xp_pct"), 15.0), "ranks stack: xp_pct %s" % str(Rules.mod(p, "xp_pct")))
	p["hp"] = Rules.max_hp(p) - 5
	var mh := Rules.max_hp(p)
	var hp := int(p["hp"])
	G.perk("iron_constitution")
	ok(Rules.max_hp(p) == mh + 8 and int(p["hp"]) == hp + 8, "Iron Constitution: max health %d -> %d, health %d -> %d" % [mh, Rules.max_hp(p), hp, int(p["hp"])])
	var sc := Rules.skill(p, "science")
	G.train("science", 5)
	ok(Rules.skill(p, "science") == sc + 5, "G.train raises the skill")
	G.perk("scavenger")
	ok(is_equal_approx(Rules.mod(p, "loot_luck"), 5.0), "Scavenger: loot_luck 5")
	DB.loot["_t07_probe"] = {"rolls": 1, "items": [["pistol_9mm", 1, 1]]}
	p["mods"] = {"loot_luck": 300}
	var all_leg := true
	for i in 30:
		var drop: Array = G.roll_loot("_t07_probe")
		if drop.size() != 1 or Rules.item_rarity(drop[0]) != "legendary": all_leg = false
	p.erase("mods")
	DB.loot.erase("_t07_probe")
	ok(all_leg, "loot_luck acts in G.roll_loot (rarity roll)")

	print("-- status tab")
	p["statuses"]["hungry"] = 99999
	win = gs.window
	win._tab_btn["status"].pressed.emit()
	ok(win._tab == "status", "STATUS tab")
	for t in ["ATTRIBUTES", "BODY AND COMBAT", "RESISTANCES", "NEEDS", "CONDITIONS", "BACKGROUND", "RECORD", "Hungry", "Night Watchman", "Karma", "Kills", "EXPERIENCE", "Strength", "Willpower", "Psychic", "Radiation", "Fatigue", "Carry weight", "Sequence", "Critical chance", "Armour class"]:
		ok(_find_label(win, t), "status tab shows '%s'" % t)
	await _shot("status")
	p["statuses"].erase("hungry")
	# a character from before the starting mutations keeps the traits and sees them; a new one has no such section
	ok(not _find_label(win, "TRAITS"), "no traits section for a new character")
	p["traits"] = ["bookish"]
	win.show_tab("skills"); win.show_tab("status")
	ok(_find_label(win, "TRAITS") and _find_label(win, "Bookish"), "an old character's traits are shown")
	p["traits"] = []
	win.show_tab("skills")
	for s in DB.skills:
		ok(_find_label(win, DB.skills[s]["name"]) and _find_label(win, DB.skills[s]["desc"]), "skills tab shows %s with description" % s)
	ok(_find_label(win, "TAG"), "tagged skills are marked")
	gs.close_window()
	ok(gs.window == null, "window closes")

	print("-- companions and death")
	var comp: Dictionary = G.make_char("mara_voss")
	comp["companion"] = true
	G.state["companions"].append(comp)
	var cm := Rules.max_hp(comp)
	var cl := int(comp["level"])
	var gain := 4 + Rules.attr(comp, "END") / 2
	var lv := int(p["level"])
	G.add_xp(_to_next(p))
	ok(int(p["level"]) == lv + 1, "next level reached")
	ok(int(comp["level"]) == cl + 1 and Rules.max_hp(comp) == cm + gain, "companion levels with you: health %d -> %d (+%d)" % [cm, Rules.max_hp(comp), gain])
	G.state["companions"].clear()
	p["hp"] = 0
	lv = int(p["level"])
	G.add_xp(_to_next(p))
	ok(int(p["level"]) == lv + 1 and int(p["hp"]) == 0, "a level-up does not revive a dead character (hp %d)" % int(p["hp"]))
	p["hp"] = Rules.max_hp(p)

	var errs := 0
	for l in log:
		if String(l).find("not available in this build") >= 0: errs += 1
	ok(errs == 0, "no 'not available' message for the character window")
	print("checks=%d fails=%d  level=%d xp=%d perks=%s" % [checks, fails, int(p["level"]), int(p["xp"]), str(p["perks"])])
	if fails == 0: print("PROGRESSION OK")
	else: print("PROGRESSION FAILED (%d)" % fails)
	get_tree().quit()
