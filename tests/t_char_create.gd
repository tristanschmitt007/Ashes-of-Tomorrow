extends Node
## Character creation test.
##   timeout 120 ~/tools/godot --headless --path . -- --test=t_char_create
## Layout screenshots (needs a display, run under xvfb like tools/shot.sh):  ... -- --test=t_char_create --shots=/tmp/a06/cc
## Prints CHAR_CREATE OK only when every check passed.
var main
var fails: Array = []
var checks := 0

const KNOWN_KEYS := ["skill_all", "skill_points", "max_hp", "max_hp_pct", "ap", "ap_first_round", "ap_move", "ap_aimed", "ac", "dr_all", "dt_all", "taken_pct", "dmg_pct",
	"melee_dmg", "to_hit", "to_hit_melee", "to_hit_ranged", "aim_pct", "crit", "crit_mult", "sneak_dmg_pct", "sequence", "sight", "bright_penalty", "carry", "carry_pct",
	"regen", "rad_resist", "med_pct", "hunger_pct", "thirst_pct", "price_pct", "xp_pct", "wear_pct", "stability", "mut_slots"]
const KNOWN_PREFIX := ["attr_", "skill_", "dr_", "dt_", "taken_pct_", "dmg_pct_"]
const KNOWN_FLAGS := ["ironhide", "rapid_knit", "spare_heart", "scar_memory", "bone_bloom", "shared_pain", "night_vision", "fearless", "mechanical"]
const BAD_WHEN_POSITIVE := ["taken_pct", "hunger_pct", "thirst_pct", "ap_move", "ap_aimed", "bright_penalty"]   # for these keys more is worse

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("FAIL: ", what)

func _shot(suffix: String) -> void:
	if _arg("shots") == "": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_arg("shots") + suffix + ".png")
	print("SHOT ", suffix, " ", img.get_size())

func _known(k: String) -> bool:
	if KNOWN_KEYS.has(k): return true
	for p in KNOWN_PREFIX:
		if k.begins_with(p): return true
	return false

func _check_data() -> void:
	var core: Dictionary = DB.read_json("res://data/items/core.json", {})
	ok(DB.backgrounds.size() >= 7, "at least 7 backgrounds (have %d)" % DB.backgrounds.size())
	ok(DB.backgrounds.has("watchman") and DB.backgrounds["watchman"].get("eq", {}).get("weapon", "") == "pistol_9mm", "background watchman is kept")
	var seen := {}
	for id in DB.backgrounds:
		var b: Dictionary = DB.backgrounds[id]
		ok(String(b.get("name", "")) != "" and String(b.get("desc", "")) != "", "background %s has name and desc" % id)
		var skill_mods := 0
		for k in b.get("mods", {}):
			ok(_known(k), "background %s uses known mod key %s" % [id, k])
			if String(k).begins_with("skill_"):
				ok(DB.skills.has(String(k).substr(6)) or k == "skill_all" or k == "skill_points", "background %s: skill %s exists" % [id, k])
				skill_mods += 1
		ok(skill_mods >= 1, "background %s has a skill bonus" % id)
		var sig := JSON.stringify(b.get("mods", {}))
		ok(not seen.has(sig), "background %s has its own set of bonuses" % id)
		seen[sig] = true
		ok(not (b.get("eq", {}) as Dictionary).is_empty() and not (b.get("items", []) as Array).is_empty(), "background %s has starting gear" % id)
		for slot in b.get("eq", {}):
			ok(core.has(b["eq"][slot]), "background %s: item %s is in core.json" % [id, b["eq"][slot]])
		for e in b.get("items", []):
			ok(core.has(e[0]) or e[0] == "bedroll", "background %s: item %s is in core.json" % [id, e[0]])      # (the bedroll everybody carries: supplies.json)
			ok(DB.items.has(e[0]), "background %s: item %s exists" % [id, e[0]])
	ok(DB.traits.size() >= 14, "at least 14 traits (have %d)" % DB.traits.size())
	for id in DB.traits:
		var t: Dictionary = DB.traits[id]
		for k in ["name", "desc", "good", "bad"]:
			ok(String(t.get(k, "")) != "", "trait %s has %s" % [id, k])
		var good := 0
		var bad := 0
		for k in t.get("mods", {}):
			ok(_known(k), "trait %s uses known mod key %s" % [id, k])
			var v := float(t["mods"][k])
			var inverted := false
			for p in BAD_WHEN_POSITIVE:
				if String(k).begins_with(p): inverted = true
			if (v > 0) != inverted: good += 1
			else: bad += 1
		for f in t.get("flags", []):
			ok(KNOWN_FLAGS.has(f) or String(f).begins_with("immune_"), "trait %s uses known flag %s" % [id, f])
			good += 1
		ok(good >= 1 and bad >= 1, "trait %s has an advantage and a drawback (%d / %d)" % [id, good, bad])
		# the trait really changes what Rules computes
		var plain := {"level": 1, "attrs": {}, "skill_pts": {}, "tags": [], "traits": [], "background": ""}
		var tc := plain.duplicate(true)
		tc["traits"] = [id]
		var changed := false
		for k in t.get("mods", {}):
			if Rules.mod(tc, k) != Rules.mod(plain, k): changed = true
		ok(changed, "trait %s is read by Rules.mod" % id)

func _is_creation(n) -> bool:
	return n != null and n.get_script() != null and String(n.get_script().resource_path).ends_with("scripts/ui/char_create.gd")

func _mouse_to(ctrl: Control, rel := Vector2(0.5, 0.5)) -> void:
	## A real mouse move over a control, so the hover wiring (mouse filters) is tested too.
	var r := ctrl.get_global_rect()
	var ev := InputEventMouseMotion.new()
	ev.position = r.position + r.size * rel
	ev.global_position = ev.position
	get_viewport().push_input(ev, true)
	await get_tree().process_frame

func _press(b: Button) -> void:
	## Like a click: a disabled button does nothing.
	if b != null and not b.disabled: b.pressed.emit()

func _ready() -> void:
	await get_tree().process_frame
	_check_data()

	# ------------------------------------------------ first screen: BACK and RANDOM
	main.show_creation()
	await get_tree().process_frame
	await get_tree().process_frame
	var cc = main.screen
	ok(_is_creation(cc), "NEW GAME shows the creation screen")
	if not _is_creation(cc):
		print("CHAR_CREATE FAILED (no creation screen)")
		get_tree().quit()
		return
	await _shot("_1_empty")
	ok(cc.points_left() == 5, "5 free points at the start")
	for a in Rules.ATTRS: ok(int(cc.attrs[a]) == 5, "%s starts at 5" % a)
	ok(cc.btn_begin.disabled, "BEGIN is disabled on an empty form")
	ok(cc.status_lbl.text.find("BEGIN is locked") >= 0 and cc.status_lbl.text.find("name") >= 0, "the reason is visible on an empty form")
	ok(cc.mut_btns.keys() == cc.start_muts() and cc.mut_btns.size() == 8 and cc.skill_btns.size() == 19 and cc.bg_btns.size() == DB.backgrounds.size(), "the 8 starting mutations, 19 skills and all backgrounds are listed")
	ok(cc.attr_plus.size() == 8 and cc.attr_minus.size() == 8, "plus and minus buttons for 8 attributes")
	for seed_n in 25:
		cc.randomize_char(seed_n)
		var sum := 0
		var in_range := true
		for a in Rules.ATTRS:
			sum += int(cc.attrs[a])
			if int(cc.attrs[a]) < 1 or int(cc.attrs[a]) > 10: in_range = false
		var tags_ok: bool = cc.tags.size() == 3
		for s in cc.tags:
			if not DB.skills.has(s) or cc.tags.count(s) != 1: tags_ok = false
		var muts_ok: bool = cc.muts.size() <= 2
		for m in cc.muts:
			if not cc.start_muts().has(m) or cc.muts.count(m) != 1 or cc.mut_clash(m) != "": muts_ok = false
		ok(cc.problems().is_empty() and sum == 45 and in_range and tags_ok and muts_ok and DB.backgrounds.has(cc.background) and int(cc.attrs["INT"]) >= 4
			and cc.c_name.strip_edges() != "" and cc.age >= 18 and cc.age <= 70 and not cc.btn_begin.disabled,
			"RANDOM seed %d gives a valid character (%s)" % [seed_n, str(cc.char_data())])
	cc.btn_random.pressed.emit()
	ok(cc.problems().is_empty() and not cc.btn_begin.disabled, "the RANDOM button gives a valid character")
	cc.mut_btns["bone_bloom"].mouse_entered.emit()
	await _shot("_2_random")
	cc.btn_back.pressed.emit()
	await get_tree().process_frame
	ok(not _is_creation(main.screen) and main.screen != null and main.game == null, "BACK returns to the main menu")

	# ------------------------------------------------ second screen: fill the form the way the buttons do
	main.show_creation()
	await get_tree().process_frame
	await get_tree().process_frame
	cc = main.screen
	ok(_is_creation(cc) and cc.points_left() == 5 and cc.tags.is_empty() and cc.muts.is_empty() and cc.c_name == "", "a new screen starts empty")

	# the description panel follows the real mouse
	ok(cc.desc_title == "WHO ARE YOU?", "the description panel starts with instructions")
	await _mouse_to(cc.attr_rows["LCK"], Vector2(0.3, 0.5))
	ok(cc.desc_title == "LUCK (LCK)", "mouse over an attribute row describes it (%s)" % cc.desc_title)
	await _mouse_to(cc.attr_plus["AGI"])
	ok(cc.desc_title == "AGILITY (AGI)", "mouse over a plus button describes the attribute (%s)" % cc.desc_title)
	await _mouse_to(cc.skill_btns["science"])
	ok(cc.desc_title == "SCIENCE" and cc.desc_text.find("Starting value") >= 0, "mouse over a skill describes it (%s)" % cc.desc_title)
	await _mouse_to(cc.mut_btns["scent_reader"])
	ok(cc.desc_title == "SCENT READER", "mouse over a mutation describes it (%s)" % cc.desc_title)
	await _mouse_to(cc.bg_btns["clerk"])
	ok(cc.desc_title == "TOWN CLERK", "mouse over a background describes it (%s)" % cc.desc_title)
	await _mouse_to(cc.derived_lbl["carry"].get_parent(), Vector2(0.2, 0.5))
	ok(cc.desc_title == "CARRY WEIGHT", "mouse over a derived value describes it (%s)" % cc.desc_title)
	await _mouse_to(cc.btn_begin)
	ok(cc.desc_title == "BEGIN" and cc.desc_text.find("Enter a name.") >= 0, "mouse over the locked BEGIN lists what is missing (%s)" % cc.desc_title)
	for b in [cc.name_edit, cc.preview, cc.portrait, cc.btn_begin, cc.btn_random, cc.btn_back, cc.status_lbl, cc.summary_lbl, cc.skill_btns["animals"], cc.mut_btns[cc.start_muts()[-1]], cc.bg_btns[DB.backgrounds.keys()[-1]]]:
		var r: Rect2 = b.get_global_rect()
		ok(r.size.x > 0 and r.size.y > 0 and r.position.x >= 0 and r.position.y >= 0 and r.end.x <= 1600.5 and r.end.y <= 900.5, "widget lies inside 1600x900: %s %s" % [b.get_class(), str(r)])

	# attributes: cannot exceed points, maximum 10, minimum 1
	for i in 5: _press(cc.attr_plus["STR"])
	ok(int(cc.attrs["STR"]) == 10 and cc.points_left() == 0, "5 points raise STR to 10")
	ok(cc.attr_plus["STR"].disabled and cc.attr_plus["PER"].disabled, "plus buttons are disabled without points")
	ok(not cc.change_attr("PER", 1) and int(cc.attrs["PER"]) == 5 and cc.points_left() == 0, "cannot spend more points than there are")
	ok(cc.status_lbl.text.find("No attribute points left") >= 0, "refusal is explained")
	_press(cc.attr_minus["END"])
	ok(int(cc.attrs["END"]) == 4 and cc.points_left() == 1, "minus gives a point back")
	ok(not cc.change_attr("STR", 1) and int(cc.attrs["STR"]) == 10, "an attribute cannot exceed 10")
	for i in 6: _press(cc.attr_minus["END"])
	ok(int(cc.attrs["END"]) == 1 and cc.attr_minus["END"].disabled, "an attribute stops at 1")
	ok(not cc.change_attr("END", -1) and int(cc.attrs["END"]) == 1, "an attribute cannot go below 1")
	var d0: Dictionary = cc.derived()
	ok(cc.derived_lbl["hp"].text == str(Rules.max_hp(cc.preview_char())) and int(d0["hp"]) == 15 + 10 + 2 + (2 + 0), "max HP is live (STR 10, END 1 -> %s)" % cc.derived_lbl["hp"].text)
	ok(cc.derived_lbl["carry"].text == "125 kg", "carry weight is live (STR 10 -> %s)" % cc.derived_lbl["carry"].text)
	# final build: STR 4 PER 7 END 5 CHA 5 INT 3 AGI 8 LCK 6 WIL 7
	var build := {"STR": 4, "PER": 7, "END": 5, "CHA": 5, "INT": 3, "AGI": 8, "LCK": 6, "WIL": 7}
	for a in Rules.ATTRS:      # first everything down, then up, exactly like clicking
		while int(cc.attrs[a]) > mini(int(build[a]), 5): _press(cc.attr_minus[a])
	for a in Rules.ATTRS:
		var guard := 0
		while int(cc.attrs[a]) != int(build[a]) and guard < 20:
			guard += 1
			_press(cc.attr_plus[a] if int(cc.attrs[a]) < int(build[a]) else cc.attr_minus[a])
	var same := true
	for a in Rules.ATTRS:
		if int(cc.attrs[a]) != int(build[a]): same = false
	ok(same and cc.points_left() == 0, "the build is set with the buttons: %s" % str(cc.attrs))
	ok(cc.derived_lbl["ap"].text == "9" and cc.derived_lbl["seq"].text == "14" and cc.derived_lbl["crit"].text == "6%" and cc.derived_lbl["sp"].text == "14" and cc.derived_lbl["carry"].text == "65 kg",
		"derived values follow the attributes (ap %s seq %s crit %s sp %s carry %s)" % [cc.derived_lbl["ap"].text, cc.derived_lbl["seq"].text, cc.derived_lbl["crit"].text, cc.derived_lbl["sp"].text, cc.derived_lbl["carry"].text])
	# INT 3: hint in the description panel (hover) and in the status line
	cc.attr_rows["INT"].mouse_entered.emit()
	ok(cc.desc_title.find("INTELLIGENCE") >= 0 and cc.desc_text.find("very different") >= 0 and cc.desc_text.find("3 or lower") >= 0, "hovering INT at 3 warns about dialogue")
	ok(cc.status_lbl.text.find("Intelligence 3 or lower") >= 0, "INT 3 hint stays visible in the summary")

	# starting mutations: a few weaker ones, two at most
	for id in ["rapid_knit", "spare_heart", "future_twitch", "ironhide", "hollow_bones", "siege_muscles", "sump_gut"]:
		ok(not cc.mut_btns.has(id) and not cc.toggle_mut(id) and cc.muts.is_empty(), "%s has to be found in the world" % id)
	var carry_before := int(cc.derived()["carry"])
	_press(cc.mut_btns["bone_bloom"])
	ok(cc.muts == ["bone_bloom"] and int(cc.derived()["carry"]) < carry_before, "Bone Bloom: less carry weight, live on the form")
	_press(cc.mut_btns["nightglass_eyes"])
	ok(cc.muts.size() == 2, "a second mutation is accepted")
	_press(cc.mut_btns["cold_heart"])
	ok(cc.muts.size() == 2 and not cc.muts.has("cold_heart") and cc.status_lbl.text.find("at most 2") >= 0, "a third mutation is refused, with the reason")
	_press(cc.mut_btns["bone_bloom"])
	ok(cc.muts == ["nightglass_eyes"], "a mutation can be dropped again")
	_press(cc.mut_btns["cold_heart"])
	ok(cc.muts == ["nightglass_eyes", "cold_heart"], "another one can take its place")
	cc.mut_btns["nightglass_eyes"].mouse_entered.emit()
	ok(cc.desc_title == "NIGHTGLASS EYES" and cc.desc_text.find("+ ") >= 0 and cc.desc_text.find("- ") >= 0 and cc.desc_text.find("visible") >= 0 and cc.desc_text.find("Sunskin") >= 0, "hovering a mutation explains advantage, drawback, visibility and what it excludes")

	# background
	var rifles_before := Rules.skill(cc.preview_char(), "rifles")
	_press(cc.bg_btns["hunter"])
	ok(cc.background == "hunter" and Rules.skill(cc.preview_char(), "rifles") == rifles_before + 10, "background Basin Hunter gives rifles +10")
	cc.bg_btns["hunter"].mouse_entered.emit()
	ok(cc.desc_title == "BASIN HUNTER" and cc.desc_text.find("Hunting Rifle") >= 0, "hovering a background lists its gear")

	# tag skills: exactly three
	var before_tag := Rules.skill(cc.preview_char(), "rifles")
	_press(cc.skill_btns["rifles"])
	ok(cc.tags == ["rifles"] and Rules.skill(cc.preview_char(), "rifles") == before_tag + 20, "tagging rifles gives +20")
	ok(cc.skill_btns["rifles"].text.find(str(before_tag + 20)) >= 0, "the skill row shows the new value live (%s)" % cc.skill_btns["rifles"].text.strip_edges())
	_press(cc.skill_btns["stealth"])
	_press(cc.skill_btns["survival"])
	ok(cc.tags.size() == 3, "three skills tagged")
	_press(cc.skill_btns["science"])
	ok(cc.tags.size() == 3 and not cc.tags.has("science"), "a fourth tag is refused")
	ok(not cc.toggle_tag("medicine") and cc.tags.size() == 3, "toggle_tag refuses a fourth tag")
	_press(cc.skill_btns["survival"])
	ok(cc.tags.size() == 2, "a tag can be removed")
	_press(cc.skill_btns["lockpicking"])
	ok(cc.tags == ["rifles", "stealth", "lockpicking"], "tags are rifles, stealth, lockpicking")
	cc.skill_btns["lockpicking"].mouse_entered.emit()
	ok(cc.desc_title == "LOCKPICKING" and cc.desc_text.find("Tagged: +20") >= 0, "hovering a skill explains its value")

	# identity
	_press(cc.btn_f)
	ok(cc.gender == "f" and cc.sprite_id() == "tp_player_f" and cc.portrait_id() == "player_f1", "FEMALE switches sprite and portrait ids")
	ok(cc.portrait.texture == DB.tex("portraits/player_f1.png") and cc.portrait.texture != null, "the portrait picture changed")
	var at = cc.preview.texture
	var fr := int(DB.manifests["chars"].get("tp_player_f", {}).get("frame", 144)) * int(DB.manifests["chars"].get("tp_player_f", {}).get("s", 1))      # sheet pixels: high resolution sheets have 2 per logical pixel
	ok(at is AtlasTexture and at.atlas != null, "the sprite preview is an AtlasTexture")
	if at is AtlasTexture:
		ok(at.region.position.y == fr and at.region.position.x >= 0 and at.region.end.x <= fr and at.region.end.y <= 2 * fr, "preview frame is row 1, column 0 (%s)" % str(at.region))
		ok(cc.preview.custom_minimum_size == at.region.size * 2.0 / float(DB.manifests["chars"].get("tp_player_f", {}).get("s", 1)), "preview is drawn at 2x (%s)" % str(cc.preview.custom_minimum_size))
		ok(at.atlas != cc.sprite_sheet("tp_player"), "female preview uses its own sheet")
	_press(cc.btn_m)
	ok(cc.gender == "m" and cc.preview.texture is AtlasTexture and cc.preview.texture.atlas == DB.tex("chars/tp_player.png"), "MALE preview is cut from DB.tex")
	_press(cc.btn_f)
	cc.age_slider.value = 41
	ok(cc.age == 41, "the age slider sets the age")
	cc.set_age(5); ok(cc.age == 18, "age is at least 18")
	cc.set_age(500); ok(cc.age == 70, "age is at most 70")
	cc.age_slider.value = 41
	cc.cycle_body(1)
	ok(cc.body == "heavy" and int(cc.derived()["carry"]) == 75, "body type Heavy: +10 kg carry")

	# BEGIN stays locked until everything is valid
	ok(cc.btn_begin.disabled and cc.problems().size() == 1 and String(cc.problems()[0]).find("name") >= 0, "only the name is missing now: %s" % str(cc.problems()))
	cc.btn_begin.pressed.emit()      # even a forced press must not start the game
	await get_tree().process_frame
	ok(main.screen == cc and main.game == null, "BEGIN does nothing while the form is invalid")
	cc.name_edit.text = "Rieke Amsel"
	cc.name_edit.text_changed.emit("Rieke Amsel")
	ok(cc.c_name == "Rieke Amsel" and cc.problems().is_empty() and not cc.btn_begin.disabled, "with a name BEGIN is enabled")
	_press(cc.skill_btns["lockpicking"])
	ok(cc.btn_begin.disabled and cc.status_lbl.text.find("Tag 1 more skill.") >= 0, "two tags lock BEGIN again, with the reason")
	_press(cc.skill_btns["lockpicking"])
	_press(cc.attr_minus["WIL"])
	ok(cc.btn_begin.disabled and cc.status_lbl.text.find("Spend all attribute points (1 left).") >= 0, "an unspent point locks BEGIN, with the reason")
	_press(cc.attr_plus["WIL"])
	ok(not cc.btn_begin.disabled and cc.status_lbl.text.find("Record complete") >= 0, "the form is complete")
	cc.mut_btns["nightglass_eyes"].mouse_entered.emit()
	await _shot("_3_filled")

	# ------------------------------------------------ BEGIN
	var want: Dictionary = cc.char_data()
	var pre: Dictionary = cc.derived()
	var pre_skills := {}
	for s in DB.skills: pre_skills[s] = Rules.skill(cc.preview_char(), s)
	var female_sheet_ok := DB.tex("chars/tp_player_f.png") != null
	if not female_sheet_ok: print("NOTE: assets/chars/tp_player_f.png is not imported; the game falls back to sprite tp_player")
	_press(cc.btn_begin)
	var waited := 0.0
	while waited < 20.0 and (main.game == null or main.game.map == null or main.game.map.player == null):
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	await get_tree().create_timer(0.3).timeout
	ok(main.game != null and main.game is GameScreen and main.screen == main.game, "the game screen started")
	ok(main.game != null and main.game.map != null and main.game.map.player != null, "the map is loaded and the player actor exists")
	var p: Dictionary = G.player
	ok(p.get("name", "") == "Rieke Amsel" and p.get("gender", "") == "f" and int(p.get("age", 0)) == 41 and p.get("body", "") == "heavy", "identity reached G.player (%s, %s, %s, %s)" % [p.get("name"), p.get("gender"), p.get("age"), p.get("body")])
	ok(p.get("portrait", "") == "player_f1" and p.get("sprite", "") == ("tp_player_f" if female_sheet_ok else "tp_player"), "portrait and sprite reached G.player (%s, %s)" % [p.get("portrait"), p.get("sprite")])
	var attrs_ok := true
	for a in Rules.ATTRS:
		if int(p["attrs"].get(a, -1)) != int(build[a]): attrs_ok = false
	ok(attrs_ok, "G.player has the chosen attributes: %s" % str(p["attrs"]))
	ok(p.get("tags", []) == ["rifles", "stealth", "lockpicking"], "G.player has the chosen tags: %s" % str(p.get("tags")))
	ok((p.get("muts", {}) as Dictionary).keys() == ["nightglass_eyes", "cold_heart"] and p.get("traits", []) == [], "G.player has the chosen mutations and no traits: %s" % str(p.get("muts")))
	ok(G.Mut.has(p, "nightglass_eyes") and G.Mut.has(p, "cold_heart") and Rules.active_muts(p) == 2 and G.Mut.tier(p) == 0 and G.visible_mut(), "both are awake, the body is stable and the eyes show")
	ok(p.get("background", "") == "hunter" and G.bg("hunter") and G.knows_mut("cold_heart") and G.gender("f"), "script queries bg(), knows_mut(), gender() see the choices")
	var bgd: Dictionary = DB.backgrounds["hunter"]
	var w = p.get("eq", {}).get("weapon")
	var ar = p.get("eq", {}).get("armor")
	ok(w is Dictionary and w.get("id", "") == "rifle_hunting" and int(w.get("ammo", 0)) == 5, "the hunting rifle is equipped and loaded")
	ok(ar is Dictionary and ar.get("id", "") == "jacket", "the jacket is worn")
	for e in bgd["items"]:
		ok(G.count_item(p, e[0]) >= int(e[1]), "background gear in the pack: %s x%d (have %d)" % [e[0], int(e[1]), G.count_item(p, e[0])])
	var post: Dictionary = cc.derived(p) if is_instance_valid(cc) else {}
	if post.is_empty():
		post = {"hp": Rules.max_hp(p), "ap": Rules.max_ap(p), "carry": int(Rules.carry_cap(p)), "seq": Rules.sequence(p), "crit": int(Rules.crit_chance(p)), "sp": Rules.skill_points_per_level(p)}
	post["carry"] = int(post["carry"]) - 5      # the form shows the body alone; the pack on the back (G.start_pack) adds 5 kg
	ok(post == pre, "derived values shown on the form are the real ones (form %s, game %s)" % [str(pre), str(post)])
	ok(int(p.get("hp", 0)) == Rules.max_hp(p), "the player starts at full health")
	var skills_ok := true
	for s in DB.skills:
		if Rules.skill(p, s) != int(pre_skills[s]):
			skills_ok = false
			print("  skill differs: ", s, " form ", pre_skills[s], " game ", Rules.skill(p, s))
	ok(skills_ok, "all 19 skill values shown on the form are the real ones")
	ok(want.get("mods", {}) == {"carry": 10, "skill_stealth": -5} and p.get("mods", {}) == want.get("mods", {}), "body type mods reached G.player")
	await _shot("_4_game")

	if fails.is_empty(): print("CHAR_CREATE OK (%d checks)" % checks)
	else: print("CHAR_CREATE FAILED: %d of %d checks" % [fails.size(), checks])
	get_tree().quit()
