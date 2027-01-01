extends Control
## Character creation: identity, background, attributes, starting mutations and tag skills on one screen.
## (Starting mutations replaced the old traits; data/traits.json is only kept for saves made before that.)
## main.show_creation() adds this node; BEGIN calls main.begin(char_data()) (intro, then start_game), BACK calls main.show_menu().
## Every button calls one of the public functions below, so tests can drive the screen the same way.

var main

const POINTS := 5          # free attribute points
const ATTR_BASE := 5
const ATTR_MIN := 1
const ATTR_MAX := 10
const MAX_MUTS := 2         # as many as a new character has slots for (Rules.mut_slots)
const TAG_COUNT := 3
const AGE_MIN := 18
const AGE_MAX := 70
const BODY_ORDER := ["slight", "average", "heavy"]
## Body types act through the character's own "mods" (Rules.sources reads them) and the actor's "scale".
const BODIES := {
	"slight": {"name": "Slight", "desc": "Narrow shoulders, light on your feet. Easy to overlook, and not built for hauling.", "mods": {"skill_stealth": 5, "carry": -10}, "scale": 0.95},
	"average": {"name": "Average", "desc": "Nothing a tailor would remember. No advantage, no drawback.", "mods": {}, "scale": 1.0},
	"heavy": {"name": "Heavy", "desc": "A lot of person. You carry more, and the floorboards announce you.", "mods": {"carry": 10, "skill_stealth": -5}, "scale": 1.05},
}
const COMBAT_SKILLS := ["pistols", "rifles", "heavy", "energy", "melee", "unarmed"]
const NAMES_M := ["Jonas", "Emil", "Kaspar", "Lorenz", "Matthis", "Ruben", "Anton", "Henrik", "Tilo", "Volker", "Arne", "Gregor"]
const NAMES_F := ["Greta", "Ilse", "Marta", "Lene", "Johanna", "Rieke", "Thea", "Wilma", "Edda", "Klara", "Frieda", "Selma"]
const SURNAMES := ["Kessler", "Hartung", "Lindner", "Amsel", "Rauch", "Dorn", "Falk", "Winter", "Krahe", "Eisner", "Holt", "Stark"]
const DERIVED := [["hp", "Hit Points"], ["seq", "Sequence"], ["ap", "Action Points"], ["crit", "Crit Chance"], ["carry", "Carry Weight"], ["sp", "Skill Pts/Level"]]
const DERIVED_DESC := {
	"hp": ["HIT POINTS", "How much punishment you can take before you die. 15 + Strength + twice your Endurance, and more with every level."],
	"ap": ["ACTION POINTS", "What you can do in one combat round: every step, shot and reload costs action points. 5 + half your Agility."],
	"carry": ["CARRY WEIGHT", "How much you can haul before you slow down. 25 kg + 10 kg for every point of Strength."],
	"seq": ["SEQUENCE", "Who acts first when a fight starts. Twice your Perception."],
	"crit": ["CRITICAL CHANCE", "Base chance that a hit becomes a critical hit, which does far more damage and ignores part of the armour. Equal to your Luck; weapons and aimed attacks add to it."],
	"sp": ["SKILL POINTS PER LEVEL", "Points you may spread over your skills each time you gain a level. 8 + twice your Intelligence."],
}
const ATTR_NOTES := {
	"STR": "+10 kg carry weight and +1 hit point per point. Above 5, every point adds 1 melee damage.",
	"PER": "+2 sequence and +2 sight range per point. Long shots lose less accuracy.",
	"END": "+2 hit points per point and more every level, faster natural healing, +2% radiation resistance per point.",
	"CHA": "Feeds every talking and trading skill.",
	"INT": "+2 skill points per level for every point.",
	"AGI": "+1 action point for every 2 points. Your armor class starts equal to your Agility.",
	"LCK": "+1% critical chance per point, and a better chance to cripple what you hit.",
	"WIL": "+2 mutation stability per point.",
}
const INT_HINT := "Intelligence 3 or lower: you can barely put a sentence together. Almost every conversation will be very different. People talk down to you, most clever options vanish and a few strange new ones appear."
const MOD_LABEL := {"med_pct": "Healing from supplies %", "wear_pct": "Slower weapon wear %", "price_pct": "Better prices %", "skill_points": "Skill points per level",
	"sight": "Sight range", "carry": "Carry weight", "max_hp": "Max HP", "sequence": "Sequence"}

# ---------------------------------------------------------------- state (what the player chose)
var c_name := ""
var gender := "m"
var age := 30
var body := "average"
var background := "watchman"
var attrs := {}             # the values bought with points
var muts: Array = []         # ids of the starting mutations
var tags: Array = []
var notice := ""            # why the last click was refused
var refused := 0            # how often a click was refused: the notice blinks again each time, also when it says the same
var desc_title := ""        # what the description panel shows right now
var desc_text := ""

# ---------------------------------------------------------------- widgets (public so tests can press them)
var name_edit: LineEdit
var btn_m: Button
var btn_f: Button
var age_slider: HSlider
var preview: TextureRect
var portrait: TextureRect
var bg_btns := {}
var attr_rows := {}
var attr_plus := {}
var attr_minus := {}
var attr_val := {}
var derived_lbl := {}
var mut_btns := {}
var skill_btns := {}
var points_lbl: Label
var status_lbl: RichTextLabel
var summary_lbl: RichTextLabel
var btn_begin: Button
var btn_random: Button
var btn_back: Button

var _age_lbl: Label
var _body_lbl: Label
var _attr_eff := {}
var _muts_lbl: Label
var _tags_lbl: Label
var _desc_title: Label
var _desc_body: RichTextLabel
var _d_kind := "intro"
var _d_id := ""
var _started := false
var _sheets := {}
var _atlas := {}
var _mini_sb := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme
	for a in Rules.ATTRS: attrs[a] = ATTR_BASE
	if not DB.backgrounds.has(background) and not DB.backgrounds.is_empty(): background = DB.backgrounds.keys()[0]
	_build()
	_refresh()
	name_edit.grab_focus()

# ================================================================ rules of the form
func points_left() -> int:
	var spent := 0
	for a in Rules.ATTRS: spent += int(attrs[a]) - ATTR_BASE
	return POINTS - spent

func change_attr(a: String, delta: int) -> bool:
	## The plus and minus buttons. Returns false (and explains why) when the change is not allowed.
	if not attrs.has(a) or delta == 0: return false
	var aname: String = DB.attrs.get(a, {}).get("name", a)
	var v := int(attrs[a]) + delta
	if v > ATTR_MAX: return _refuse("%s is already at the maximum of %d." % [aname, ATTR_MAX])
	if v < ATTR_MIN: return _refuse("%s cannot go below %d." % [aname, ATTR_MIN])
	if delta > points_left(): return _refuse("No attribute points left. Lower another attribute first.")
	attrs[a] = v
	return _accept()

func start_muts() -> Array:
	## The few mutations a new character may begin with (data key "start"). The strong ones have to be found in the world.
	var out: Array = []
	for id in DB.mutations:
		if DB.mutations[id].get("start", false): out.append(id)
	return out

func mut_clash(id: String) -> String:
	## Id of a chosen mutation that can never be awake together with `id` ("" = none).
	for o in muts:
		if o != id and ((DB.mutations[o].get("incompatible", []) as Array).has(id) or (DB.mutations[id].get("incompatible", []) as Array).has(o)): return o
	return ""

func toggle_mut(id: String) -> bool:
	if not start_muts().has(id): return false
	if muts.has(id):
		muts.erase(id)
		return _accept()
	if muts.size() >= MAX_MUTS: return _refuse("You can start with at most %d mutations. Drop one first." % MAX_MUTS)
	var o := mut_clash(id)
	if o != "": return _refuse("%s and %s cannot be awake in the same body." % [DB.mutations[id].get("name", id), DB.mutations[o].get("name", o)])
	muts.append(id)
	return _accept()

func mut_state() -> Dictionary:
	## The chosen mutations as the player carries them: awake, at stage 1 (same layout as G.learn_mutation).
	var out := {}
	for id in muts: out[id] = {"lvl": 1, "active": true, "spec": "", "xp": 0}
	return out

func toggle_tag(id: String) -> bool:
	if not DB.skills.has(id): return false
	if tags.has(id):
		tags.erase(id)
		return _accept()
	if tags.size() >= TAG_COUNT: return _refuse("Only %d skills can be tagged. Untag one first." % TAG_COUNT)
	tags.append(id)
	return _accept()

func set_char_name(t: String) -> void:
	c_name = t
	_accept()

func set_gender(g: String) -> void:
	gender = "f" if g == "f" else "m"
	_accept()

func set_age(v: int) -> void:
	age = clampi(v, AGE_MIN, AGE_MAX)
	_accept()

func set_body(b: String) -> void:
	if BODIES.has(b): body = b
	_accept()

func cycle_body(dir: int) -> void:
	set_body(BODY_ORDER[posmod(BODY_ORDER.find(body) + dir, BODY_ORDER.size())])

func set_background(id: String) -> void:
	if DB.backgrounds.has(id): background = id
	_accept()

func sprite_id() -> String:
	return "tp_player_f" if gender == "f" else "tp_player"

func portrait_id() -> String:
	return "player_f1" if gender == "f" else "player_m1"

func preview_char() -> Dictionary:
	## A level 1 character with the current choices, for Rules (same layout as the player dict).
	var c := {"id": "player", "name": c_name, "level": 1, "attrs": attrs.duplicate(), "skill_pts": {}, "tags": tags.duplicate(), "traits": [],
		"background": background, "perks": {}, "muts": mut_state(), "statuses": {}, "eq": {}, "inv": []}
	var bm: Dictionary = BODIES[body]["mods"]
	if not bm.is_empty(): c["mods"] = bm.duplicate()
	return c

func derived(pc: Dictionary = {}) -> Dictionary:
	if pc.is_empty(): pc = preview_char()
	return {"hp": Rules.max_hp(pc), "ap": Rules.max_ap(pc), "carry": int(Rules.carry_cap(pc)), "seq": Rules.sequence(pc),
		"crit": int(Rules.crit_chance(pc)), "sp": Rules.skill_points_per_level(pc)}

func problems() -> Array:
	## Everything that still keeps BEGIN disabled, as sentences for the player.
	var out: Array = []
	if c_name.strip_edges() == "": out.append("Enter a name.")
	if not DB.backgrounds.has(background): out.append("Choose a background.")
	var left := points_left()
	if left > 0: out.append("Spend all attribute points (%d left)." % left)
	elif left < 0: out.append("Too many attribute points spent (%d over)." % -left)
	for a in Rules.ATTRS:
		if int(attrs[a]) < ATTR_MIN or int(attrs[a]) > ATTR_MAX: out.append("%s is out of range." % a)
	if tags.size() < TAG_COUNT: out.append("Tag %d more skill%s." % [TAG_COUNT - tags.size(), "" if TAG_COUNT - tags.size() == 1 else "s"])
	elif tags.size() > TAG_COUNT: out.append("Too many tagged skills.")
	if muts.size() > MAX_MUTS: out.append("Too many starting mutations.")
	return out

func char_data() -> Dictionary:
	## The dictionary G.new_player merges into the player.
	var spr := sprite_id()
	# never hand the game a sheet it cannot load (the player would be invisible); fall back to the default sheet
	if DB.tex("chars/%s.png" % spr) == null and DB.tex("chars/tp_player.png") != null: spr = "tp_player"
	var d := {"name": c_name.strip_edges(), "gender": gender, "age": age, "body": body, "background": background,
		"attrs": attrs.duplicate(), "muts": mut_state(), "tags": tags.duplicate(), "sprite": spr, "portrait": portrait_id()}
	var bd: Dictionary = BODIES[body]
	if not (bd["mods"] as Dictionary).is_empty(): d["mods"] = (bd["mods"] as Dictionary).duplicate()
	if float(bd["scale"]) != 1.0: d["scale"] = float(bd["scale"])
	return d

func begin() -> bool:
	if _started: return false
	var pr := problems()
	if not pr.is_empty(): return _refuse(pr[0])
	_started = true
	if main != null:
		if main.has_method("begin"): main.begin(char_data())
		else: main.start_game(char_data())
	return true

func back() -> void:
	if _started: return
	if main != null: main.show_menu()

func randomize_char(rng_seed: int = -1) -> void:
	## RANDOM: a complete, valid and playable character built around the background's trade.
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0: rng.seed = rng_seed
	else: rng.randomize()
	gender = "f" if rng.randi() % 2 == 0 else "m"
	var first: Array = NAMES_F if gender == "f" else NAMES_M
	c_name = "%s %s" % [first[rng.randi() % first.size()], SURNAMES[rng.randi() % SURNAMES.size()]]
	age = rng.randi_range(19, 58)
	body = ["average", "average", "slight", "heavy"][rng.randi() % 4]
	var bgs: Array = DB.backgrounds.keys()
	if not bgs.is_empty(): background = bgs[rng.randi() % bgs.size()]
	# tags: the two skills the background trains most, then one more at random
	var trained: Array = []
	var bm: Dictionary = DB.backgrounds.get(background, {}).get("mods", {})
	for k in bm:
		if String(k).begins_with("skill_") and DB.skills.has(String(k).substr(6)): trained.append([float(bm[k]), String(k).substr(6)])
	trained.sort_custom(func(x, y): return x[0] > y[0])
	tags = []
	for e in trained:
		if tags.size() < 2: tags.append(e[1])
	var fights := false
	for s in tags:
		if COMBAT_SKILLS.has(s): fights = true
	var wskill: String = DB.item(String(DB.backgrounds.get(background, {}).get("eq", {}).get("weapon", ""))).get("weapon", {}).get("skill", "")
	if not fights and DB.skills.has(wskill) and not tags.has(wskill): tags.append(wskill)
	var rest: Array = _shuffled(DB.skills.keys(), rng)
	for s in rest:
		if tags.size() < TAG_COUNT and not tags.has(s): tags.append(s)
	# attributes: favour what the tagged skills are built on, pay for it with one or two weak spots
	var weight := {}
	for a in Rules.ATTRS: weight[a] = 1.0
	for s in tags:
		var f: Dictionary = DB.skills[s].get("attrs", {})
		for a in f: weight[a] = float(weight.get(a, 1.0)) + float(f[a])
	for a in Rules.ATTRS: attrs[a] = ATTR_BASE
	var pool := POINTS
	var weak: Array = []
	for a in Rules.ATTRS:
		if float(weight[a]) <= 1.0 and a != "INT": weak.append(a)
	weak = _shuffled(weak, rng)
	for i in mini(2, weak.size()):
		if rng.randf() < 0.65:
			var cut := rng.randi_range(1, 2)
			attrs[weak[i]] = ATTR_BASE - cut
			pool += cut
			weight[weak[i]] = 0.0
	var total := 0.0
	for a in Rules.ATTRS: total += float(weight[a])
	var guard := 0
	while pool > 0 and guard < 1000:
		guard += 1
		var roll := rng.randf() * total
		for a in Rules.ATTRS:
			roll -= float(weight[a])
			if roll <= 0.0:
				if float(weight[a]) > 0.0 and int(attrs[a]) < 8:
					attrs[a] = int(attrs[a]) + 1
					pool -= 1
				break
	for a in Rules.ATTRS:      # safety net: never leave points unspent
		while pool > 0 and int(attrs[a]) < ATTR_MAX:
			attrs[a] = int(attrs[a]) + 1
			pool -= 1
	# starting mutations: none, one or two that can be awake together
	muts = []
	var want: int = [0, 1, 1, 2, 2][rng.randi() % 5]
	for m in _shuffled(start_muts(), rng):
		if muts.size() >= mini(want, MAX_MUTS): break
		if mut_clash(m) == "": muts.append(m)
	_accept()

func _shuffled(src: Array, rng: RandomNumberGenerator) -> Array:
	var a := src.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]; a[i] = a[j]; a[j] = tmp
	return a

func _accept() -> bool:
	notice = ""
	_refresh()
	return true

func _refuse(why: String) -> bool:
	notice = why
	refused += 1
	Audio.sfx("ui_error")
	_refresh()
	# the same refusal twice in a row must not look like a dead button: the status line blinks every time
	if status_lbl != null and is_instance_valid(status_lbl) and status_lbl.is_inside_tree():
		status_lbl.modulate = Color(1.9, 1.5, 1.4)
		create_tween().tween_property(status_lbl, "modulate", Color.WHITE, 0.45)
	return false

# ================================================================ sprite preview
func sprite_sheet(id: String) -> Texture2D:
	if _sheets.has(id): return _sheets[id]
	var t: Texture2D = DB.tex("chars/%s.png" % id)
	if t == null:
		# the sheet is on disk but not imported yet: read the PNG directly so the preview still shows it
		var p := ProjectSettings.globalize_path("res://assets/chars/%s.png" % id)
		if FileAccess.file_exists(p):
			var img := Image.load_from_file(p)
			if img != null and not img.is_empty(): t = ImageTexture.create_from_image(img)
	_sheets[id] = t
	return t

func sprite_texture(id: String) -> AtlasTexture:
	## Idle frame (column 0) of the row facing the camera (row 1), trimmed to the figure.
	if _atlas.has(id): return _atlas[id]
	var sheet := sprite_sheet(id)
	var at: AtlasTexture = null
	if sheet != null:
		var fr := int(DB.manifests["chars"].get(id, {}).get("frame", 144)) * int(DB.manifests["chars"].get(id, {}).get("s", 1))
		at = AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(0 * fr + int(fr * 0.18), 1 * fr, int(fr * 0.64), int(fr * 0.9))
	_atlas[id] = at
	return at

# ================================================================ description panel
func describe(kind: String, id: String = "") -> void:
	## Fills the description panel. Hovering any row calls this.
	_d_kind = kind; _d_id = id
	var pc := preview_char()
	var title := ""
	var body_t := ""
	match kind:
		"attr":
			var ad: Dictionary = DB.attrs.get(id, {})
			var eff := Rules.attr(pc, id)
			title = "%s (%s)" % [String(ad.get("name", id)).to_upper(), id]
			body_t = String(ad.get("desc", ""))
			body_t += "\n\nValue: %d" % int(attrs.get(id, ATTR_BASE))
			if eff != int(attrs.get(id, ATTR_BASE)): body_t += UI.col("   %d with your mutations" % eff, UI.AMBER)
			body_t += "\n" + UI.col(String(ATTR_NOTES.get(id, "")), UI.GREEN_DIM)
			var feeds: Array = []
			for s in DB.skills:
				var f: Dictionary = DB.skills[s].get("attrs", {})
				if f.has(id): feeds.append("%s x%s" % [DB.skills[s].get("name", s), _num(f[id])])
			if not feeds.is_empty(): body_t += "\n\n" + UI.col("Skills built on it: ", UI.GREEN_DIM) + ", ".join(feeds)
			if id == "INT":
				if eff <= 3: body_t += "\n\n" + UI.col(INT_HINT, UI.AMBER)
				else: body_t += "\n\n" + UI.col("At Intelligence 3 or lower almost every conversation will be very different.", UI.GREEN_DIM)
		"skill":
			var sd: Dictionary = DB.skills.get(id, {})
			title = String(sd.get("name", id)).to_upper()
			body_t = String(sd.get("desc", ""))
			var with_tag := pc.duplicate(true)
			var no_tag := pc.duplicate(true)
			(no_tag["tags"] as Array).erase(id)
			if not (with_tag["tags"] as Array).has(id): (with_tag["tags"] as Array).append(id)
			var tag_bonus := Rules.skill(with_tag, id) - Rules.skill(no_tag, id)
			var total := Rules.skill(pc, id)
			var base := Rules.skill_base(pc, id)
			var parts: Array = []
			if int(sd.get("base", 0)) != 0: parts.append(str(int(sd["base"])))
			var f2: Dictionary = sd.get("attrs", {})
			for a in f2: parts.append("%s x %s" % [_num(f2[a]), a])
			body_t += "\n\nStarting value: %d" % total
			body_t += "\n" + UI.col("  %s = %d" % [" + ".join(parts), base], UI.GREEN_DIM)
			var other := total - base - (tag_bonus if tags.has(id) else 0)
			if tags.has(id): body_t += "\n" + UI.col("  Tagged: +%d" % tag_bonus, UI.GREEN)
			if other != 0: body_t += "\n" + UI.col("  Background, mutations, body: %+d" % other, UI.GREEN_DIM)
			if tags.has(id): body_t += "\n\nThis is one of your tagged skills. Click to untag it."
			elif tags.size() < TAG_COUNT: body_t += "\n\nTag it and it starts %d points higher." % tag_bonus
			else: body_t += "\n\n" + UI.col("You have tagged %d skills already. Untag one to change your mind." % TAG_COUNT, UI.GREEN_DIM)
		"mut":
			var md: Dictionary = DB.mutations.get(id, {})
			title = String(md.get("name", id)).to_upper()
			body_t = UI.col("%s mutation, %s" % [G.Mut.CAT_NAME.get(String(md.get("cat", "")), "Unknown"), "visible: people will see it" if md.get("visible", false) else "hidden: nobody can tell"], UI.AMBER if md.get("visible", false) else UI.GREEN_DIM)
			body_t += "\n\n" + String(md.get("desc", ""))
			body_t += "\n\n" + UI.col("+ " + String(md.get("good", "")), UI.GREEN)
			body_t += "\n" + UI.col("- " + String(md.get("bad", "")), UI.RED)
			var ab: Dictionary = md.get("ability", {})
			if not ab.is_empty(): body_t += "\n\n" + UI.col("Ability %s: " % String(ab.get("name", "")), UI.GREEN_DIM) + String(ab.get("desc", ""))
			body_t += "\n\n" + UI.col("Starts at stage 1 of 3. " + String(md.get("grow_text", "")), UI.GREEN_DIM)
			var inc: Array = []
			for o in DB.mutations:
				if o != id and ((md.get("incompatible", []) as Array).has(o) or (DB.mutations[o].get("incompatible", []) as Array).has(id)): inc.append(String(DB.mutations[o].get("name", o)))
			if not inc.is_empty(): body_t += "\n" + UI.col("Not together with: %s." % ", ".join(inc), UI.GREEN_DIM)
			body_t += "\n\n" + UI.col("You start with this one. Click to drop it." if muts.has(id) else "Optional. Take none, one or two; the strong ones are out in the wasteland.", UI.GREEN_DIM)
		"background":
			var bd: Dictionary = DB.backgrounds.get(id, {})
			title = String(bd.get("name", id)).to_upper()
			body_t = String(bd.get("desc", ""))
			var bonus := _mods_text(bd.get("mods", {}))
			if bonus != "": body_t += "\n\n" + UI.col("Training: ", UI.GREEN_DIM) + bonus
			body_t += "\n\n" + UI.col("You start with: ", UI.GREEN_DIM) + ", ".join(gear_names(id))
		"body":
			title = "BODY TYPE"
			body_t = "How the wasteland built you."
			for b in BODY_ORDER:
				var m := _mods_text(BODIES[b]["mods"])
				body_t += "\n\n%s%s: %s" % [">> " if b == body else "", BODIES[b]["name"], BODIES[b]["desc"]]
				if m != "": body_t += "\n" + UI.col("  " + m, UI.GREEN_DIM)
		"gender":
			title = "SEX"
			body_t = "Male or female. It changes how you look and how some people in the wasteland talk to you. It does not change any number."
		"age":
			title = "AGE"
			body_t = "Between %d and %d. It goes on your papers and nowhere else: age has no effect on the rules in this build." % [AGE_MIN, AGE_MAX]
		"name":
			title = "NAME"
			body_t = "What the town ledger calls you, and what people will say when they talk to you. Up to 24 characters."
		"sprite":
			title = "APPEARANCE"
			body_t = "This is you as the wasteland sees you, after another night on the wall."
		"derived":
			var dd: Array = DERIVED_DESC.get(id, ["", ""])
			title = dd[0]
			body_t = dd[1]
			body_t += "\n\nNow: %s" % _derived_text(id, derived(pc))
		"random":
			title = "RANDOM"
			body_t = "Let the ledger decide. Rolls a complete, playable character: a name, a trade, attributes that suit it, three tagged skills and up to two starting mutations. Everything you have chosen so far is replaced."
		"begin":
			title = "BEGIN"
			body_t = "Close the record and step onto the wall. Attributes and tagged skills cannot be changed afterwards. Mutations can: press M in the game to see them, suppress them or watch them grow."
			for p in problems(): body_t += "\n" + UI.col("- " + String(p), UI.AMBER)
		"back":
			title = "BACK"
			body_t = "Return to the main menu. This record is thrown away."
		_:
			title = "WHO ARE YOU?"
			body_t = "Point at anything on this form to read about it here.\n\n" + UI.col("1.", UI.GREEN_DIM) + " Give yourself a name and a trade.\n" + UI.col("2.", UI.GREEN_DIM) + (" Spend %d attribute points. Every attribute starts at %d and may go from %d to %d.\n" % [POINTS, ATTR_BASE, ATTR_MIN, ATTR_MAX]) \
				+ UI.col("3.", UI.GREEN_DIM) + (" Take up to %d starting mutations. Each one gives and takes.\n" % MAX_MUTS) + UI.col("4.", UI.GREEN_DIM) + (" Tag exactly %d skills. Tagged skills start much higher.\n\n" % TAG_COUNT) \
				+ "Or press RANDOM and let the ledger decide."
	desc_title = title
	desc_text = body_t
	if _desc_title != null:
		_desc_title.text = title
		_desc_body.text = body_t

func gear_names(bg_id: String) -> Array:
	var out: Array = []
	var b: Dictionary = DB.backgrounds.get(bg_id, {})
	var eq: Dictionary = b.get("eq", {})
	for slot in eq: out.append(String(DB.item(eq[slot]).get("name", eq[slot])))
	for e in b.get("items", []):
		var n := int(e[1]) if e.size() > 1 else 1
		var nm := String(DB.item(e[0]).get("name", e[0]))
		out.append(nm if n == 1 else "%s x%d" % [nm, n])
	return out

func _num(v) -> String:
	return str(int(v)) if float(v) == float(int(v)) else str(v)

func _mods_text(m: Dictionary) -> String:
	var parts: Array = []
	for k in m:
		parts.append("%s %s%s" % [MOD_LABEL.get(k, UI.mod_name(k)), "+" if float(m[k]) >= 0 else "", _num(m[k])])
	return ", ".join(parts)

func _derived_text(id: String, d: Dictionary) -> String:
	match id:
		"carry": return "%d kg" % int(d[id])
		"crit": return "%d%%" % int(d[id])
	return str(int(d[id]))

# ================================================================ building the screen
func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = DB.tex("ui/menu_bg.png")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + s, 10)
	add_child(margin)
	var fr := UI.frame(22)
	margin.add_child(fr)
	var root := UI.vbox(8)
	fr.add_child(root)
	var head := UI.hbox(18)
	head.add_child(UI.title("PERSONAL RECORD", 28))
	var sub := UI.label("Eisenheim town ledger, 2197.   Fill in every section, then press BEGIN.", 19, UI.BRASS, "cond")
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	root.add_child(head)
	var cols := UI.hbox(10)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	cols.add_child(_col_identity())
	cols.add_child(_col_attributes())
	cols.add_child(_col_skills())
	cols.add_child(_col_summary())

func _section(title: String, right: Control = null) -> Dictionary:
	var p := UI.screen(14)
	var v := UI.vbox(4)
	p.add_child(v)
	var h := UI.hbox(8)
	h.add_child(UI.label(title, 19, UI.GREEN_DIM, "condb"))
	h.add_child(UI.spacer(0, 0, true))
	if right != null: h.add_child(right)
	v.add_child(h)
	return {"panel": p, "v": v, "head": h}

func _hover(ctrl: Control, kind: String, id: String = "") -> void:
	ctrl.mouse_entered.connect(describe.bind(kind, id))

func _mini(text: String, cb: Callable, w := 30, h := 28, fs := 18) -> Button:
	## Small metal button (plus, minus, arrows, switches).
	var b := UI.button(text, cb)
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_override("font", UI.font_of("mono"))
	b.add_theme_font_size_override("font_size", fs)
	if _mini_sb.is_empty():
		_mini_sb["normal"] = UI.flat(Color(0.03, 0.13, 0.07), UI.GREEN_DIM, 1, 2)
		_mini_sb["hover"] = UI.flat(Color(0.08, 0.3, 0.15), UI.GREEN, 1, 2)
		_mini_sb["pressed"] = UI.flat(Color(0.14, 0.5, 0.26), UI.GREEN, 1, 2)
		_mini_sb["hover_pressed"] = _mini_sb["pressed"]
		_mini_sb["disabled"] = UI.flat(Color(0.01, 0.04, 0.02), UI.GREEN_DARK, 1, 2)
	for st in _mini_sb: b.add_theme_stylebox_override(st, _mini_sb[st])
	b.add_theme_color_override("font_color", UI.GREEN)
	b.add_theme_color_override("font_focus_color", UI.GREEN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", UI.GREEN_DARK.lightened(0.12))
	return b

func _row_button(cb: Callable, fs := 16) -> Button:
	var b := UI.screen_button("", cb, fs)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	b.clip_text = true
	b.add_theme_stylebox_override("normal", UI.flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4))
	b.add_theme_stylebox_override("hover", UI.flat(Color(0.08, 0.3, 0.15, 0.7), UI.GREEN_DIM, 1, 4))
	b.add_theme_stylebox_override("pressed", UI.flat(Color(0.12, 0.45, 0.22, 0.8), UI.GREEN, 1, 4))
	return b

func _col_identity() -> Control:
	var col := UI.vbox(8)
	col.custom_minimum_size.x = 388
	var s := _section("IDENTITY")
	col.add_child(s["panel"])
	var v: VBoxContainer = s["v"]
	var nrow := UI.hbox(8)
	nrow.add_child(UI.label("NAME", 16, UI.GREEN_DIM))
	name_edit = LineEdit.new()
	name_edit.max_length = 24
	name_edit.placeholder_text = "type a name"
	name_edit.add_theme_color_override("font_placeholder_color", UI.GREEN_DIM.darkened(0.35))
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.text_changed.connect(set_char_name)
	name_edit.text_submitted.connect(func(_t): name_edit.release_focus())
	_hover(name_edit, "name")
	nrow.add_child(name_edit)
	v.add_child(nrow)
	var row := UI.hbox(10)
	v.add_child(row)
	var pbox := PanelContainer.new()
	pbox.add_theme_stylebox_override("panel", UI.flat(Color(0, 0.035, 0.018, 0.75), UI.GREEN_DARK, 1, 2))
	pbox.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_SCALE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	preview.custom_minimum_size = Vector2(184, 258)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pbox.add_child(preview)
	_hover(pbox, "sprite")
	row.add_child(pbox)
	var side := UI.vbox(6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	portrait = UI.icon_rect(null, 108)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	side.add_child(portrait)
	var grow := UI.hbox(4)
	btn_m = _mini("MALE", set_gender.bind("m"), 74, 30, 16)
	btn_f = _mini("FEMALE", set_gender.bind("f"), 74, 30, 16)
	for b in [btn_m, btn_f]:
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hover(b, "gender")
		grow.add_child(b)
	side.add_child(grow)
	_age_lbl = UI.label("AGE 30", 16)
	_age_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	_hover(_age_lbl, "age")
	side.add_child(_age_lbl)
	age_slider = HSlider.new()
	age_slider.min_value = AGE_MIN
	age_slider.max_value = AGE_MAX
	age_slider.step = 1
	age_slider.value = age
	age_slider.focus_mode = Control.FOCUS_NONE
	age_slider.custom_minimum_size = Vector2(0, 22)
	age_slider.value_changed.connect(func(val): set_age(int(val)))
	_hover(age_slider, "age")
	side.add_child(age_slider)
	var blab := UI.label("BODY", 16, UI.GREEN_DIM)
	blab.mouse_filter = Control.MOUSE_FILTER_PASS
	_hover(blab, "body")
	side.add_child(blab)
	var brow := UI.hbox(4)
	var bl := _mini("<", cycle_body.bind(-1), 28, 28)
	_body_lbl = UI.label("Average", 16)
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var br := _mini(">", cycle_body.bind(1), 28, 28)
	_hover(bl, "body"); _hover(br, "body"); _hover(brow, "body")
	brow.add_child(bl); brow.add_child(_body_lbl); brow.add_child(br)
	side.add_child(brow)
	# backgrounds
	var b2 := _section("BACKGROUND")
	(b2["panel"] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(b2["panel"])
	var list := UI.vbox(0)
	for id in DB.backgrounds:
		var btn := _row_button(set_background.bind(id), 17)
		_hover(btn, "background", id)
		bg_btns[id] = btn
		list.add_child(btn)
	(b2["v"] as VBoxContainer).add_child(UI.scroll(list))
	return col

func _col_attributes() -> Control:
	var col := UI.vbox(8)
	col.custom_minimum_size.x = 420
	points_lbl = UI.label("", 22, UI.AMBER, "crt")
	var s := _section("ATTRIBUTES", points_lbl)
	col.add_child(s["panel"])
	var v: VBoxContainer = s["v"]
	for a in Rules.ATTRS:
		var row := UI.hbox(6)
		row.custom_minimum_size.y = 30
		var ab := UI.label(a, 15, UI.GREEN_DIM)
		ab.custom_minimum_size.x = 34
		row.add_child(ab)
		var nm := UI.label(String(DB.attrs.get(a, {}).get("name", a)), 17)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var eff := UI.label("", 15, UI.AMBER)
		eff.custom_minimum_size.x = 52
		eff.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(eff)
		var minus := _mini("-", change_attr.bind(a, -1))
		row.add_child(minus)
		var val := UI.label("5", 30, UI.GREEN, "crt")
		val.custom_minimum_size.x = 36
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(val)
		var plus := _mini("+", change_attr.bind(a, 1))
		row.add_child(plus)
		_hover(row, "attr", a); _hover(minus, "attr", a); _hover(plus, "attr", a)
		attr_rows[a] = row; attr_minus[a] = minus; attr_plus[a] = plus; attr_val[a] = val; _attr_eff[a] = eff
		v.add_child(row)
	# derived values
	var d := _section("DERIVED VALUES")
	col.add_child(d["panel"])
	var dcols := UI.hbox(30)
	var dleft := UI.vbox(3)
	var dright := UI.vbox(3)
	for dc in [dleft, dright]:
		dc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dcols.add_child(dc)
	for i in DERIVED.size():
		var e: Array = DERIVED[i]
		var drow := UI.hbox(6)
		var l := UI.label(e[1], 16, UI.GREEN_DIM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drow.add_child(l)
		var val2 := UI.label("", 17)
		val2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		drow.add_child(val2)
		_hover(drow, "derived", e[0])
		derived_lbl[e[0]] = val2
		(dleft if i % 2 == 0 else dright).add_child(drow)
	(d["v"] as VBoxContainer).add_child(dcols)
	# starting mutations
	_muts_lbl = UI.label("", 22, UI.GREEN, "crt")
	var t := _section("STARTING MUTATIONS", _muts_lbl)
	(t["panel"] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(t["panel"])
	var tg := GridContainer.new()
	tg.columns = 1
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tg.add_theme_constant_override("h_separation", 4)
	tg.add_theme_constant_override("v_separation", 0)
	for id in start_muts():
		var btn := _row_button(toggle_mut.bind(id), 16)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.icon = DB.tex("ui/mut/%s.png" % id)
		btn.add_theme_constant_override("icon_max_width", 22)
		btn.add_theme_constant_override("h_separation", 8)
		btn.custom_minimum_size.y = 29
		_hover(btn, "mut", id)
		mut_btns[id] = btn
		tg.add_child(btn)
	(t["v"] as VBoxContainer).add_child(UI.scroll(tg))
	return col

func _col_skills() -> Control:
	var col := UI.vbox(8)
	col.custom_minimum_size.x = 300
	_tags_lbl = UI.label("", 22, UI.AMBER, "crt")
	var s := _section("TAG SKILLS", _tags_lbl)
	(s["panel"] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(s["panel"])
	var list := UI.vbox(0)
	for id in DB.skills:
		var btn := _row_button(toggle_tag.bind(id), 17)
		_hover(btn, "skill", id)
		skill_btns[id] = btn
		list.add_child(btn)
	(s["v"] as VBoxContainer).add_child(UI.scroll(list))
	return col

func _col_summary() -> Control:
	var col := UI.vbox(8)
	col.custom_minimum_size.x = 360
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var d := _section("DESCRIPTION")
	(d["panel"] as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(d["panel"])
	_desc_title = UI.label("", 24, UI.GREEN, "condb")
	_desc_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(d["v"] as VBoxContainer).add_child(_desc_title)
	_desc_body = UI.rich("", 16, false)
	_desc_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(d["v"] as VBoxContainer).add_child(_desc_body)
	var s := _section("SUMMARY")
	col.add_child(s["panel"])
	summary_lbl = UI.rich("", 15, true)
	(s["v"] as VBoxContainer).add_child(summary_lbl)
	(s["v"] as VBoxContainer).add_child(HSeparator.new())
	status_lbl = UI.rich("", 15, true)
	status_lbl.custom_minimum_size.y = 44
	(s["v"] as VBoxContainer).add_child(status_lbl)
	var brow := UI.hbox(8)
	btn_back = UI.button("BACK", back, 96)
	btn_random = UI.button("RANDOM", func(): randomize_char(), 120)
	btn_begin = UI.button("BEGIN", begin, 130)
	btn_begin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in [btn_back, btn_random, btn_begin]:
		b.custom_minimum_size.y = 46
		b.add_theme_font_size_override("font_size", 22)
		brow.add_child(b)
	_hover(btn_back, "back"); _hover(btn_random, "random"); _hover(btn_begin, "begin")
	col.add_child(brow)
	return col

# ================================================================ refresh
func _mark(b: Button, on: bool, dim := false) -> void:
	var c: Color = Color.WHITE if on else (UI.GREEN_DIM.darkened(0.1) if dim else UI.GREEN)
	b.add_theme_color_override("font_color", c)

func _refresh() -> void:
	if name_edit == null: return
	var pc := preview_char()
	# identity
	if name_edit.text != c_name: name_edit.text = c_name
	btn_m.set_pressed_no_signal(gender == "m")
	btn_f.set_pressed_no_signal(gender == "f")
	_age_lbl.text = "AGE  %d" % age
	age_slider.set_value_no_signal(age)
	_body_lbl.text = BODIES[body]["name"]
	var at := sprite_texture(sprite_id())
	preview.texture = at
	if at != null: preview.custom_minimum_size = at.region.size * 2.0 / float(DB.manifests["chars"].get(sprite_id(), {}).get("s", 1))      # shown at twice the logical size whatever the sheet resolution
	portrait.texture = DB.tex("portraits/%s.png" % portrait_id())
	for id in bg_btns:
		var bb: Button = bg_btns[id]
		bb.text = "%s %s" % [">" if id == background else " ", DB.backgrounds[id].get("name", id)]
		_mark(bb, id == background)
	# attributes
	var left := points_left()
	points_lbl.text = "POINTS LEFT %d" % left
	points_lbl.add_theme_color_override("font_color", UI.AMBER if left != 0 else UI.GREEN_DIM)
	for a in Rules.ATTRS:
		var base := int(attrs[a])
		var eff := Rules.attr(pc, a)
		(attr_val[a] as Label).text = str(base)
		(attr_val[a] as Label).add_theme_color_override("font_color", UI.AMBER if (a == "INT" and eff <= 3) else UI.GREEN)
		(_attr_eff[a] as Label).text = ("(%d)" % eff) if eff != base else ""
		(attr_minus[a] as Button).disabled = base <= ATTR_MIN
		(attr_plus[a] as Button).disabled = base >= ATTR_MAX or left <= 0
	var dv := derived(pc)
	for k in derived_lbl: (derived_lbl[k] as Label).text = _derived_text(k, dv)
	# starting mutations
	_muts_lbl.text = "%d / %d" % [muts.size(), MAX_MUTS]
	for id in mut_btns:
		var tb: Button = mut_btns[id]
		tb.text = "%s %s" % ["[x]" if muts.has(id) else "[ ]", DB.mutations[id].get("name", id)]
		_mark(tb, muts.has(id), muts.size() >= MAX_MUTS or mut_clash(id) != "")
	# skills
	var tl := TAG_COUNT - tags.size()
	_tags_lbl.text = "TAGS LEFT %d" % tl
	_tags_lbl.add_theme_color_override("font_color", UI.AMBER if tl != 0 else UI.GREEN_DIM)
	for id in skill_btns:
		var sb2: Button = skill_btns[id]
		sb2.text = "%s %-16s%4d" % ["[x]" if tags.has(id) else "[ ]", DB.skills[id].get("name", id), Rules.skill(pc, id)]
		_mark(sb2, tags.has(id), tl <= 0)
	# summary and BEGIN
	var dim := UI.GREEN_DIM
	var tag_names: Array = []
	for s in tags: tag_names.append(String(DB.skills[s].get("name", s)))
	var mut_names: Array = []
	for m in muts: mut_names.append(String(DB.mutations[m].get("name", m)))
	var lines: Array = [
		UI.col("NAME    ", dim) + (c_name.strip_edges() if c_name.strip_edges() != "" else UI.col("(not entered)", UI.AMBER)),
		UI.col("RECORD  ", dim) + "%s, %d years, %s build" % ["female" if gender == "f" else "male", age, String(BODIES[body]["name"]).to_lower()],
		UI.col("TRADE   ", dim) + String(DB.backgrounds.get(background, {}).get("name", "(none)")),
		UI.col("TAGGED  ", dim) + (", ".join(tag_names) if not tag_names.is_empty() else UI.col("(none)", UI.AMBER)),
		UI.col("MUTANT  ", dim) + (", ".join(mut_names) if not mut_names.is_empty() else "no, unchanged"),
		UI.col("GEAR    ", dim) + ", ".join(gear_names(background)),
	]
	summary_lbl.text = "\n".join(lines)
	var pr := problems()
	var st: Array = []
	if notice != "": st.append(UI.col(notice, UI.RED))
	if pr.is_empty(): st.append(UI.col("Record complete. Press BEGIN.", UI.GREEN))
	else:
		var why: Array = []
		for p in pr: why.append(String(p))
		st.append(UI.col("BEGIN is locked: " + " ".join(why), UI.AMBER))
	if Rules.attr(pc, "INT") <= 3: st.append(UI.col("Intelligence 3 or lower: dialogue will be very different.", UI.AMBER))
	status_lbl.text = "\n".join(st)
	btn_begin.disabled = not pr.is_empty()
	btn_begin.tooltip_text = "" if pr.is_empty() else "\n".join(pr)
	describe(_d_kind, _d_id)
