extends Node
## Factions and reputation test (headless):  godot --headless --path . -- --test=t_factions
## 1 rules without a map: standing levels, relations, ranks, membership, bounty, prices, disguise, mutations
## 2 data: uniforms, issue lists, recruiters, their dialogues (every script string is evaluated), quests, map additions
## 3 on a map: hostility on sight, crimes with and without witnesses, theft, disguise checks, heat
## 4 the six entry quest lines played through the real dialogue window
## 5 the factions window
## Prints FACTIONS OK when every check passed.
const Fac = preload("res://scripts/systems/factions.gd")
const MAJOR := ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]
const ERR := "__FA_ERR__"
var main
var gs: GameScreen
var m: MapView
var fails := 0
var checks := 0
var log: Array = []

func ok(cond: bool, what: String) -> bool:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)
	return cond

func logged(part: String) -> bool:
	for l in log:
		if String(l).find(part) >= 0: return true
	return false

func fresh(extra := {}) -> void:
	G.reset()
	var ch := {"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]}
	ch.merge(extra, true)
	G.state["player"] = G.new_player(ch)
	G.state["time"] = 10 * 60
	G.ctx = {}
	Fac.new_batch()
	Fac.roll_override = -1.0
	log.clear()

func tick(minutes: int) -> void:
	## Game time passes without hunger and thirst getting a say.
	G.state["time"] = int(G.state["time"]) + minutes
	G.time_passed.emit(minutes)

func _ready() -> void:
	await get_tree().process_frame
	G.logged.connect(func(t, _k): log.append(t))
	print("-- rules")
	_rules()
	print("-- data")
	_data()
	print("-- on a map")
	await _on_map()
	print("-- the six entry quest lines")
	await _q_directorate()
	await _q_scrap_kings()
	await _q_free_cities()
	await _q_children()
	await _q_archive()
	await _q_roots()
	print("-- the factions window")
	await _window()
	print("FACTIONS OK (%d checks)" % checks if fails == 0 else "FACTIONS FAILED (%d of %d)" % [fails, checks])
	get_tree().quit()

# ---------------------------------------------------------------- 1. rules
func _rules() -> void:
	fresh()
	# levels
	ok(Fac.level_of(-100) == -2 and Fac.level_of(-60) == -2 and Fac.level_of(-59) == -1 and Fac.level_of(-25) == -1, "levels: hunted up to -60, distrusted to -25")
	ok(Fac.level_of(-24) == 0 and Fac.level_of(0) == 0 and Fac.level_of(19) == 0, "levels: neutral from -24 to 19")
	ok(Fac.level_of(20) == 1 and Fac.level_of(40) == 2 and Fac.level_of(60) == 3 and Fac.level_of(80) == 4 and Fac.level_of(100) == 4, "levels: accepted 20, trusted 40, honoured 60, exalted 80")
	ok(G.fac_standing("directorate") == 0 and G.fac_rank("directorate") == 0 and G.fac_bounty("directorate") == 0, "a new game starts neutral, without rank or bounty")
	for f in MAJOR:
		ok(not G.hostile_to_player(f), "%s is not hostile to a stranger" % f)
	ok(G.hostile_to_player("raiders") and not G.hostile_to_player("neutral") and not G.hostile_to_player("kreuzweg"), "default team hostility is unchanged")
	# relations: helping one costs with its rivals, pleases its allies
	ok(Fac.rivals("directorate").has("children_of_ash") and Fac.rivals("directorate").has("scrap_kings") and Fac.rivals("directorate").has("roots"), "rivals of the Directorate")
	ok(Fac.rivals("free_cities") == ["scrap_kings"] and Fac.friends("free_cities").has("archive") and Fac.friends("archive").has("free_cities"), "Free Cities: rival Scrap Kings, friend Archive (both ways)")
	G.rep_add("directorate", 30)
	ok(G.rep("directorate") == 30 and G.rep("children_of_ash") == -10 and G.rep("scrap_kings") == -10 and G.rep("roots") == -10, "+30 Directorate costs 10 with each rival (%d %d %d)" % [G.rep("children_of_ash"), G.rep("scrap_kings"), G.rep("roots")])
	ok(G.rep("free_cities") == 0 and G.rep("archive") == 0, "factions that do not care are untouched")
	ok(logged("Word gets around") and logged("Your standing with The Iron Directorate is now: Accepted"), "the log tells what moved")
	Fac.new_batch()
	G.rep_add("free_cities", 20)
	ok(G.rep("free_cities") == 20 and G.rep("archive") == 5 and G.rep("scrap_kings") == -16, "+20 Free Cities: Archive +5, Scrap Kings -6 more (%d)" % G.rep("scrap_kings"))
	Fac.new_batch()
	G.rep_add("roots", -20)
	ok(G.rep("roots") == -30 and G.rep("directorate") == 35 and G.rep("archive") == 10, "harming the Roots pleases their rivals a little (%d, %d)" % [G.rep("directorate"), G.rep("archive")])
	# an explicit change in the same frame replaces the automatic one, in either order
	fresh()
	G.rep_add("directorate", 30)
	G.rep_add("children_of_ash", -4)
	ok(G.rep("children_of_ash") == -4, "a quest that names the rival's loss itself is not charged twice (%d)" % G.rep("children_of_ash"))
	fresh()
	G.rep_add("children_of_ash", -4)
	G.rep_add("directorate", 30)
	ok(G.rep("children_of_ash") == -4 and G.rep("roots") == -10, "same when the rival is named first (%d)" % G.rep("children_of_ash"))
	fresh()
	G.rep_add("directorate", 500)
	ok(G.rep("directorate") == 100, "reputation is capped at 100")
	G.rep_add("directorate", -500)
	ok(G.rep("directorate") == -100 and G.hostile_to_player("directorate"), "and at -100, where the faction attacks on sight")
	# ranks and membership
	fresh()
	G.rep_add("archive", 45)
	ok(G.fac_standing("archive") == 2 and G.fac_rank("archive") == 0 and Fac.title("archive") == "Stranger", "reputation 45 without membership: trusted, but no title (%s)" % Fac.title("archive"))
	Fac.new_batch()
	G.fac_join("archive")
	ok(G.member("archive") and G.flag("member_archive") == true and G.fac_rank("archive") == 2 and Fac.title("archive") == "Reader", "joining at 45 makes a Reader")
	fresh()
	G.fac_join("directorate")
	ok(G.member("directorate") and G.rep("directorate") == 20 and G.fac_rank("directorate") == 1 and Fac.title("directorate") == "Auxiliary", "joining from nothing gives the first rank (rep %d)" % G.rep("directorate"))
	ok(G.rep("roots") < 0 and G.rep("scrap_kings") < 0, "the rivals hear of the oath")
	ok(logged("raises you to Auxiliary"), "promotion is announced")
	ok(G.fac_issue_due("directorate"), "stores hold an issue for the new rank")
	var coats := G.count_item(G.player, "fa_dir_greatcoat")
	G.fac_issue("directorate")
	ok(G.count_item(G.player, "fa_dir_greatcoat") == coats + 1 and G.has_item("sb_ration_book") and not G.fac_issue_due("directorate"), "the issue is handed out once")
	G.fac_issue("directorate")
	ok(G.count_item(G.player, "fa_dir_greatcoat") == coats + 1, "and not twice")
	ok(G.fac_due("directorate") == 0, "no pay on the first day")
	G.state["time"] = int(G.state["time"]) + 2 * 10080 + 5
	ok(G.fac_due("directorate") == 2 * 12, "two weeks as Auxiliary: 24 tokens (%d)" % G.fac_due("directorate"))
	var c0 := G.money()
	G.fac_stipend("directorate")
	ok(G.money() == c0 + 24 and G.fac_due("directorate") == 0, "the stipend is paid once")
	Fac.new_batch()
	G.rep_add("directorate", 25)
	ok(G.fac_rank("directorate") == 2 and Fac.title("directorate") == "Corporal of the Count" and Fac.next_rank("directorate") == [60, "Adjutant"], "45: Corporal of the Count, next Adjutant at 60")
	# two masters: a rival finds out
	Fac.new_batch()
	G.fac_join("roots")
	ok(G.member("roots") and G.member("directorate"), "member of two rival factions at once")
	Fac.new_batch()
	G.rep_add("roots", 30)
	ok(not G.member("directorate") and G.flag("left_directorate") == true and G.member("roots"), "enough work for the Roots and the Directorate strikes the name (dir rep %d)" % G.rep("directorate"))
	ok(logged("has learned whom else you serve"), "the log says why")
	# leaving, expulsion by reputation
	fresh()
	G.fac_join("scrap_kings")
	var r0 := G.rep("scrap_kings")
	G.fac_leave("scrap_kings")
	ok(not G.member("scrap_kings") and G.rep("scrap_kings") == r0 - 20, "leaving costs 20")
	fresh()
	G.fac_join("free_cities")
	Fac.new_batch()
	G.rep_add("free_cities", -90)
	ok(not G.member("free_cities") and G.hostile_to_player("free_cities"), "a member who falls to hunted is struck from the rolls")
	# bounty: crime, cut, pay, broker, pardon
	fresh()
	G.remove_item(G.player, "coin", 99999)
	G.fac_crime("directorate", "theft")
	ok(G.rep("directorate") == -8 and G.fac_bounty("directorate") == 40 and Fac.st()["crimes"].size() == 1, "theft: -8 and 40 tokens")
	ok(not G.fac_access("directorate", 0), "an open bounty closes every door, even the first")
	ok(G.fac_cost("directorate") == 40 and G.fac_cost("directorate", true) == 50, "paying through a go-between costs a quarter more")
	ok(not G.fac_pay("directorate") and G.fac_bounty("directorate") == 40, "no money, no settlement")
	ok(G.fac_cut("directorate", 50) and G.fac_bounty("directorate") == 20 and not G.fac_cut("directorate", 50), "a bounty can be talked down once")
	G.give("coin", 100, true)
	c0 = G.money()
	ok(G.fac_pay("directorate") and G.fac_bounty("directorate") == 0 and G.money() == c0 - 20, "paid in full")
	Fac.new_batch()
	G.fac_crime("directorate", "murder")
	ok(G.fac_bounty("directorate") == 250 and G.hostile_to_player("directorate"), "a murder bounty means attack on sight")
	ok(Fac.hunted("directorate") and Fac.effects("directorate").has("Attacks you on sight."), "the dossier says so")
	G.give("coin", 400, true)
	c0 = G.money()
	ok(G.fac_pay("directorate", true) and G.money() == c0 - 313 and not G.hostile_to_player("directorate"), "settled through a go-between for 313")
	fresh()
	G.state["rep"]["roots"] = -80
	G.fac_crime("roots", "assault")
	Fac.new_batch()
	var pc := G.fac_pardon_cost("roots")
	ok(pc == 100 + (95 - 40) * 12, "price of a peace: bounty with fee and 12 a point below -40 (%d)" % pc)
	G.give("coin", pc, true)
	ok(G.fac_pardon("roots") and G.rep("roots") == -40 and G.fac_bounty("roots") == 0 and not G.hostile_to_player("roots"), "the bought peace lifts reputation to -40 and clears the bounty")
	# small fines are forgotten, large ones are not
	fresh()
	Fac.watch()
	G.fac_crime("archive", "trespass")
	G.fac_crime("scrap_kings", "murder")
	tick(1440 * 4)
	ok(G.fac_bounty("archive") == 0 and G.fac_bounty("scrap_kings") == 250, "four days: the trespass fine has lapsed, the murder bounty stands (%d, %d)" % [G.fac_bounty("archive"), G.fac_bounty("scrap_kings")])
	# prices
	fresh()
	var knife := G.make_item("medkit", 1)
	var base_buy := Rules.buy_price(G.player, knife, 1.4)
	var base_sell := Rules.sell_price(G.player, knife)
	var trader := {"id": "x", "name": "Quartermaster", "team": "directorate"}
	G.ctx = {"actor": trader}
	ok(Rules.buy_price(G.player, knife, 1.4) == base_buy and Rules.sell_price(G.player, knife) == base_sell, "neutral standing leaves prices alone")
	G.state["rep"]["directorate"] = 45
	var b2 := Rules.buy_price(G.player, knife, 1.4)
	var s2 := Rules.sell_price(G.player, knife)
	ok(b2 < base_buy and s2 >= base_sell and absf(float(b2) / base_buy - 0.9) < 0.02, "trusted: about 10%% cheaper (%d -> %d), sells for %d -> %d" % [base_buy, b2, base_sell, s2])
	G.state["rep"]["directorate"] = -40
	var b3 := Rules.buy_price(G.player, knife, 1.4)
	ok(absf(float(b3) / base_buy - 1.25) < 0.02 and Rules.sell_price(G.player, knife) < base_sell, "distrusted: a quarter dearer (%d), and they pay less" % b3)
	G.state["rep"]["directorate"] = 100
	G.state["flags"]["member_directorate"] = true
	ok(Rules.sell_price(G.player, knife) <= Rules.buy_price(G.player, knife, 1.0), "no money machine at the best standing (sell %d, buy at cost %d)" % [Rules.sell_price(G.player, knife), Rules.buy_price(G.player, knife, 1.0)])
	ok(Rules.buy_price(G.player, knife, 1.4) < int(base_buy * 0.8), "a member of rank 4 pays less than a friend")
	ok(Rules.buy_price(G.player.duplicate(true), knife, 1.4) == base_buy, "prices for somebody else are not touched")
	G.ctx = {"actor": {"id": "y", "team": "neutral"}}
	ok(Rules.buy_price(G.player, knife, 1.4) == base_buy, "a trader of no faction does not care")
	# access and disguise
	fresh()
	ok(not G.fac_access("archive", 1) and G.fac_access("archive", 0), "a stranger has access level 0 only")
	G.state["rep"]["archive"] = 40
	ok(G.fac_access("archive", 2) and not G.fac_access("archive", 3), "trusted opens level 2")
	fresh()
	ok(Fac.uniform_of("fa_dir_greatcoat") == "directorate" and Fac.uniform_of("lab_coat") == "archive" and Fac.uniform_of("robe") == "children_of_ash" and Fac.uniform_of("jacket") == "", "uniforms are known by item key and faction list")
	G.state["rep"]["directorate"] = -80
	ok(G.hostile_to_player("directorate") and not G.fac_disguised(), "hunted and in plain clothes")
	G.player["eq"]["armor"] = G.make_item("fa_dir_greatcoat", 1)
	ok(G.fac_disguised("directorate") and G.fac_disguised() and not G.fac_disguised("roots"), "the greatcoat is a disguise")
	ok(not G.hostile_to_player("directorate") and G.fac_standing("directorate") == 0 and G.fac_access("directorate", 1), "in their coat: not attacked, treated as a stranger, first doors open")
	ok(G.fac_standing("children_of_ash") == -1 and G.fac_standing("free_cities") == 0, "their rivals see the coat and close up; others do not care")
	var sc := Fac.disguise_score()
	ok(sc >= 40 and sc <= 95, "disguise score for a persuasive watchman is sane (%d)" % sc)
	Fac.roll_override = 0.0
	ok(Fac.inspect(null) and G.fac_disguised("directorate"), "a second look that finds nothing")
	Fac.roll_override = 99.9
	ok(not Fac.inspect(null) and not G.fac_disguised("directorate") and Fac.exposed("directorate"), "a second look that finds the stranger")
	ok(G.hostile_to_player("directorate") and Fac.st()["crimes"].back()["kind"] == "false_colours" and G.fac_bounty("directorate") == 60, "seen through: false colours on record, hunted again")
	Fac.watch()
	tick(1440 + 1)
	ok(not Fac.exposed("directorate") and G.fac_disguised("directorate"), "a day later the coat works again")
	# mutations
	fresh()
	G.rep_add("free_cities", 30)
	G.fac_join("archive")
	ok(G.rep("archive") == 20 and G.fac_rank("archive") == 1, "an oath in the same moment as good news from a friend still starts at the first rank (%d)" % G.rep("archive"))
	fresh()
	ok(Fac.mut_bias("directorate") == 0 and Fac.mut_bias("children_of_ash") == 0, "nothing shows: no reaction")
	var saved_muts: Dictionary = DB.mutations
	DB.mutations = saved_muts.duplicate()
	DB.mutations["t29_horn"] = {"name": "Test Horn", "visible": true}
	G.player["muts"]["t29_horn"] = {"lvl": 1, "active": true, "spec": ""}
	ok(G.visible_mut(), "test mutation shows")
	var has_a08: bool = G.has_method("mut_reaction")
	var bd := Fac.mut_bias("directorate")
	var ba := Fac.mut_bias("children_of_ash")
	ok(bd < 0 and ba > 0 and Fac.mut_bias("free_cities") == 0, "a visible mutation: the Directorate recoils (%d), the Children warm (%d), Dreistrom shrugs%s" % [bd, ba, " [through A08 mut_reaction]" if has_a08 else ""])
	G.state["rep"]["directorate"] = -50
	ok(G.fac_standing("directorate") == -2 and G.hostile_to_player("directorate"), "disliked and visibly changed: Form 9 on sight")
	G.state["rep"]["children_of_ash"] = 10
	ok(G.fac_standing("children_of_ash") == 1, "the Children accept the changed sooner")
	G.player["muts"].erase("t29_horn")
	DB.mutations = saved_muts
	ok(G.fac_standing("directorate") == -1, "without the mutation the Directorate only distrusts")
	# greeting lines and dossier
	fresh()
	ok(Fac.greeting("roots") == "Plant something before you ask me for anything.", "neutral greeting of the Roots")
	G.state["rep"]["roots"] = -70
	ok(Fac.greeting("roots").begins_with("Blight"), "hunted greeting of the Roots")
	G.state["rep"]["roots"] = 50
	G.state["flags"]["member_roots"] = true
	ok(Fac.greeting("roots").begins_with("We outlast"), "member greeting of the Roots")
	ok(Fac.known("directorate") and not Fac.known("heron_folk") and not Fac.leader_known("archive"), "dossiers: the six are known, minor powers and leaders are not")
	G.fac_meet("heron_folk")
	G.fac_meet("archive", true)
	ok(Fac.known("heron_folk") and Fac.leader_known("archive"), "meeting a faction opens its dossier")

# ================================================================ helpers for the parts below
const RECRUIT := {
	"directorate": ["fa_dir_raabe", "eisenheim", "fa_dir_entry"],
	"free_cities": ["fa_fc_brahm", "eisenheim", "fa_fc_entry"],
	"children_of_ash": ["fa_ash_kilian", "eisenheim", "fa_ash_entry"],
	"archive": ["fa_arc_halm", "kreuzweg", "fa_arc_entry"],
	"scrap_kings": ["fa_sk_volz", "eisenheim", "fa_sk_entry"],
	"roots": ["fa_roots_soltau", "kreuzweg", "fa_roots_entry"]}
const DAY2 := 1440 + 600          # the second morning: word of the empty town has got about

func ev(expr, where: String):
	## Evaluates a script string of the data on G. Strings that let hours pass, hurt or mutate are only parsed.
	var s := String(expr)
	if s.find("add_time(") >= 0 or s.find("mutagen(") >= 0 or s.find("hurt(") >= 0:
		var e := Expression.new()
		ok(e.parse(s) == OK, "script parses in %s: %s" % [where, s])
		return null
	var r = G.eval(expr, ERR)
	ok(not (r is String and r == ERR), "script error in %s: %s" % [where, s])
	return r

func adds() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/map_adds/factions.json"))
	return d if d is Dictionary else {}

func new_game(map_id: String, extra := {}, pts := {}, coins := 0, time := 600) -> void:
	if gs != null and gs.map != null:          # drop the old map without storing it into the fresh state
		gs.close_window()
		gs.map.queue_free()
		gs.map = null
		await get_tree().process_frame
	var e2: Dictionary = extra.duplicate()
	e2.erase("attrs")
	fresh(e2)
	for a in extra.get("attrs", {}): G.player["attrs"][a] = extra["attrs"][a]
	for s in pts: G.player["skill_pts"][s] = int(pts[s])
	G.state["time"] = time
	Fac.roll_override = 0.0                    # nobody looks twice unless a test says so
	if coins > 0: G.give("coin", coins, true)
	if gs == null:
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await gs.enter_map(map_id, "default")
	_arrived()

func go(map_id: String) -> void:
	await gs.enter_map(map_id, "default")
	_arrived()

func _arrived() -> void:
	gs.close_window()
	m = gs.map
	var w = Fac.watch()
	if w != null: w._bind(m)
	log.clear()

func talk(actor_id: String) -> bool:
	gs.close_window()
	var a = m.actor_by_id(actor_id)
	if not ok(a != null, "actor on the map: " + actor_id): return false
	m.talk(a)
	return ok(gs.window != null and gs.window_name == "dialogue", "dialogue opens for " + actor_id)

func use_prop(prop_id: String) -> bool:
	gs.close_window()
	if not ok(m.props.has(prop_id), "prop on the map: " + prop_id): return false
	m.interact(m.props[prop_id])
	return true

func step_on(tid: String) -> bool:
	## Puts the player on a free tile of the trigger rectangle, as walking there would.
	for tr in m.def.get("triggers", []):
		if String(tr.get("id", "")) != tid: continue
		for dy in int(tr.get("h", 1)):
			for dx in int(tr.get("w", 1)):
				var t := Vector2i(int(tr["x"]) + dx, int(tr["y"]) + dy)
				if m.is_blocked(t) or m.occ.has(t): continue
				m.player.teleport(t)
				m._check_triggers()
				gs.close_window()
				return true
	return ok(false, "trigger with a free tile: " + tid)

func node() -> String:
	if gs.window == null or gs.window_name != "dialogue": return ""
	return String(gs.window._node_id)

func visible() -> Array:
	var out: Array = []
	if gs.window == null or gs.window_name != "dialogue": return out
	for e in gs.window._cur: out.append(G.fmt(String(e[0].get("text", ""))))
	return out

func has_opt(prefix: String) -> bool:
	for t in visible():
		if String(t).begins_with(prefix): return true
	return false

func pick(prefix: String) -> bool:
	## Chooses the visible, enabled option whose text starts with `prefix`, exactly as a click would.
	if gs.window == null or gs.window_name != "dialogue":
		return ok(false, "no dialogue open for option: " + prefix)
	Fac.new_batch()                             # every click is its own frame in the game
	for e in gs.window._cur:
		if G.fmt(String(e[0].get("text", ""))).begins_with(prefix):
			if not ok(bool(e[2]), "option enabled: %s (node %s)" % [prefix, node()]): return false
			gs.window._choose(e[0], int(e[1]))
			return true
	return ok(false, "option visible: '%s' in node %s; have %s" % [prefix, node(), str(visible())])

func path(steps: Array) -> bool:
	for s in steps:
		if not pick(String(s)): return false
	return true

func last_text() -> String:
	## What the speaker said last, as shown (placeholders filled in).
	if gs.window == null or gs.window_name != "dialogue": return ""
	var lg: Array = gs.window._log
	for i in range(lg.size() - 1, -1, -1):
		if String(lg[i].get("k", "")) == "npc": return String(lg[i].get("text", ""))
	return ""

func reset_faction(f: String, q: String) -> void:
	## Back to a stranger with that faction, on the same map (variants of a quest line).
	gs.close_window()
	G.state["flags"]["member_" + f] = false
	G.state["flags"].erase("left_" + f)
	G.state["quests"].erase(q)
	G.state["rep"][f] = 0
	for k in ["issued", "paid", "bounty", "suspicion", "cut"]: Fac.st()[k].erase(f)
	Fac.new_batch()
	log.clear()

func button(n: Node, text: String) -> Button:
	if n is Button and String((n as Button).text) == text: return n
	for c in n.get_children():
		var r := button(c, text)
		if r != null: return r
	return null

func has_prefix(list: Array, prefix: String) -> bool:
	for t in list:
		if String(t).begins_with(prefix): return true
	return false

# ---------------------------------------------------------------- 2. data
func _data() -> void:
	fresh()
	G.give("coin", 5000, true)
	print("   (self-check of the error detector: the next two engine errors about fa_selfcheck are intended)")
	var bad1 = G.eval("fa_selfcheck_no_such_call()", ERR)
	var bad2 = G.eval("fa_selfcheck(", ERR)
	ok(bad1 is String and bad1 == ERR and bad2 is String and bad2 == ERR, "the error detector catches a failing and an unparsable script string")
	ok(G.has_method("add_time") and G.has_method("mutagen") and G.has_method("hurt"), "the effects that are only parsed here exist")
	# uniforms, issue, words
	for f in MAJOR:
		var fd: Dictionary = DB.factions[f]
		ok((fd.get("uniform", []) as Array).size() > 0, f + ": has a uniform")
		for u in fd.get("uniform", []):
			ok(DB.items.has(u) and DB.items[u].get("type", "") == "armor" and Fac.uniform_of(u) == f, "%s: uniform %s is armour that marks its wearer" % [f, u])
		ok((fd.get("issue", {}) as Dictionary).size() == 4 and int(fd.get("stipend", 0)) > 0, f + ": pay, and an issue for each of the four ranks")
		for r in fd.get("issue", {}):
			for e in fd["issue"][r]: ok(DB.items.has(e[0]), "%s: issue item exists: %s" % [f, str(e[0])])
		ok(String(fd.get("join", "")).length() > 30 and (fd.get("greet", {}) as Dictionary).size() >= 5, f + ": text on joining, greetings by standing")
		var pos := 0
		for e in fd.get("ranks", []):
			if int(e[0]) > 0: pos += 1
		ok(pos == 4, f + ": four member ranks")
	for id in DB.items:
		if not String(id).begins_with("fa_"): continue
		var it: Dictionary = DB.items[id]
		ok(ResourceLoader.exists("res://assets/ui/icons/%s.png" % it.get("icon", id)), "icon exists for " + id)
		ok(String(it.get("name", "")) != "" and String(it.get("desc", "")).length() > 20, id + ": name and description")
	# recruiters
	var rx_item := RegEx.new()
	rx_item.compile("(?:give|take|has_item)\\('([^']+)'")
	var tpl_of := {}
	for f in MAJOR:
		var r: Array = RECRUIT[f]
		var tpl: String = r[0]
		if not ok(DB.actors.has(tpl), "recruiter template exists: " + tpl): continue
		var t: Dictionary = DB.actors[tpl]
		tpl_of[String(t.get("dialogue", ""))] = tpl
		ok(DB.manifests["chars"].has(t.get("sprite", "")), "sprite exists for %s: %s" % [tpl, t.get("sprite", "")])
		ok(ResourceLoader.exists("res://assets/portraits/%s.png" % t.get("portrait", "")), "portrait exists for " + tpl)
		for slot in t.get("eq", {}): ok(DB.items.has(t["eq"][slot]), "equipment item exists: " + str(t["eq"][slot]))
		for e in t.get("inv", []): ok(DB.items.has(e[0]), "inventory item exists: " + str(e[0]))
		ok(Fac.faction_of(G.make_char(tpl)) == f and String(t.get("team", "")) == f, tpl + " answers to " + f)
		ok(Fac.uniform_of(String(t.get("eq", {}).get("armor", ""))) == f, tpl + " wears the colours")
		ok(DB.dialogues.has(t.get("dialogue", "")) and t.get("greets", false) == true, tpl + ": has a dialogue and greets by standing")
		ok(String(t.get("desc", "")).length() > 40, tpl + ": has a description")
		if t.has("barter"): ok(DB.loot.has(t["barter"].get("stock", "")), "stock table exists: " + str(t["barter"].get("stock", "")))
		var q: Dictionary = DB.quests.get(r[2], {})
		ok(q.get("cat", "") == "faction" and String(q.get("name", "")) != "" and String(q.get("desc", "")).length() > 40, "entry quest of %s: %s" % [f, r[2]])
		var sts: Dictionary = q.get("stages", {})
		ok(sts.has("10") and sts.has("20") and sts.has("30") and sts.has("100") and sts.has("110"), r[2] + ": three steps, an oath and a way to decline it")
		ok(sts.get("100", {}).get("done", false) and (sts.get("100", {}).get("do", []) as Array).has("fac_join('%s')" % f), r[2] + ": the oath joins " + f)
		ok(sts.get("110", {}).get("done", false) and not str(sts.get("110", {}).get("do", [])).contains("fac_join"), r[2] + ": declining ends the quest without joining")
		ev(q.get("avail", ""), r[2] + ".avail")
		for sid in sts:
			var sd: Dictionary = sts[sid]
			ok(String(sd.get("log", "")).length() > 40, "%s stage %s has a log text" % [r[2], sid])
			if not (sd.get("done", false) or sd.get("failed", false)): ok(String(sd.get("obj", "")).length() > 10, "%s stage %s has an objective" % [r[2], sid])
			for e in sd.get("do", []): ev(e, "%s.%s" % [r[2], sid])
			for c in sd.get("count", []):
				if c.has("if"): ev(c["if"], "%s.%s count" % [r[2], sid])
				if c.has("collect"): ok(DB.items.has(c["collect"]), "%s.%s: counted item exists" % [r[2], sid])
			for mk in sd.get("mark", []):
				var on: String = mk.get("on", mk.get("map", ""))
				var mdef: Dictionary = DB.map(on)
				if not ok(not mdef.is_empty(), "%s.%s: marker map exists: %s" % [r[2], sid, on]): continue
				if mk.has("actor"):
					var hit := false
					for a in mdef.get("actors", []):
						if String(a.get("id", "")) == String(mk["actor"]): hit = true
					ok(hit, "%s.%s: marked actor is on %s: %s" % [r[2], sid, on, mk["actor"]])
				elif mk.has("prop"):
					var hit := false
					for p in mdef.get("props", []):
						if String(p.get("id", "")) == String(mk["prop"]): hit = true
					ok(hit, "%s.%s: marked prop is on %s: %s" % [r[2], sid, on, mk["prop"]])
				else:
					ok(int(mk.get("x", -1)) >= 0 and int(mk["x"]) < int(mdef["w"]) and int(mk.get("y", -1)) >= 0 and int(mk["y"]) < int(mdef["h"]), "%s.%s: marker lies on the map" % [r[2], sid])
	# dialogues: every node reachable, every target there, every script string runs
	var n_dlg := 0
	var n_nodes := 0
	var n_expr := 0
	for did in DB.dialogues:
		if not String(did).begins_with("fa_"): continue
		n_dlg += 1
		var d: Dictionary = DB.dialogues[did]
		var nodes: Dictionary = d.get("nodes", {})
		var tpl := String(tpl_of.get(did, ""))
		ok(tpl != "", did + ": belongs to a recruiter")
		G.ctx = {"actor": G.make_char(tpl) if tpl != "" else {}, "prop": {}}
		var stack: Array = []
		var st = d.get("start", "start")
		if st is Array:
			ok(not (st[st.size() - 1] as Dictionary).has("if"), did + ": start list ends with a default")
			for e in st:
				stack.append(e["to"])
				if e.has("if"): ev(e["if"], did + ".start"); n_expr += 1
		else: stack.append(st)
		var reach := {}
		while stack.size() > 0:
			var nid: String = stack.pop_back()
			if nid == "end" or nid == "barter" or reach.has(nid): continue
			if not ok(nodes.has(nid), "%s: target node exists: %s" % [did, nid]): continue
			reach[nid] = true
			var nd: Dictionary = nodes[nid]
			var where := "%s.%s" % [did, nid]
			var t = nd.get("text", "")
			if t is Array:
				ok(not (t[t.size() - 1] as Dictionary).has("if"), where + ": text list ends with a default")
				for e in t:
					if e is Dictionary and e.has("if"): ev(e["if"], where); n_expr += 1
					ok(String(e.get("text", "")) != "", where + ": text variant is not empty")
			else: ok(String(t) != "", where + ": has text")
			ok((nd.get("options", []) as Array).size() > 0, where + ": has options")
			var plain_way := false
			var dumb_way := false
			var has_dumb := false
			for o in nd.get("options", []):
				if o.get("dumb", false): has_dumb = true
			var all: Array = nd.get("do", []).duplicate()
			for o in nd.get("options", []):
				ok(o.has("to") and String(o.get("text", "")) != "", where + ": option has text and target")
				stack.append(o.get("to", "end"))
				if o.has("fail"): stack.append(o["fail"])
				if o.has("if"): ev(o["if"], where); n_expr += 1
				if o.has("skill"): ok(DB.skills.has(o["skill"][0]), where + ": skill exists " + str(o["skill"][0]))
				if o.has("attr"): ok(Rules.ATTRS.has(o["attr"][0]), where + ": attribute exists " + str(o["attr"][0]))
				if o.get("to", "") == "barter": ok(tpl != "" and DB.actors[tpl].has("barter"), where + ": barter option belongs to a merchant")
				var free: bool = not o.has("if") and not o.has("cost") and not o.has("attr") and (not o.has("skill") or o.has("fail"))
				if free and not o.get("dumb", false): plain_way = true
				if free and (o.get("dumb", false) or o.get("any", false) or not has_dumb): dumb_way = true
				all.append_array(o.get("do", []))
				all.append_array(o.get("fail_do", []))
			# a way on for every voice: an option without a condition or a price, or a pair of options that
			# exclude each other (X / not X); nodes with nothing but slow lines are only ever reached by slow speakers
			var conds := {}
			for o in nd.get("options", []):
				if o.has("if") and not o.has("cost") and not o.has("skill") and not o.has("attr"): conds[String(o["if"])] = true
			var either := false
			for c in conds:
				if conds.has("not " + String(c)): either = true
			var only_dumb := true
			for o in nd.get("options", []):
				if not o.get("dumb", false): only_dumb = false
			ok(either or (dumb_way and (plain_way or only_dumb)), where + ": nobody can get stuck here, clever or slow")
			for e in all:
				for mt in rx_item.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s: item exists: %s" % [where, mt.get_string(1)])
				ev(e, where); n_expr += 1
		for nid in nodes: ok(reach.has(nid), "%s: node reachable: %s" % [did, nid])
		n_nodes += nodes.size()
	ok(n_dlg == 6, "six recruiter dialogues (%d)" % n_dlg)
	# map additions: sprites, tiles nobody else stands on, script strings
	var fa := adds()
	if ok(fa.has("eisenheim") and fa.has("kreuzweg"), "map additions for Eisenheim and Kreuzweg"):
		for mid in fa:
			var def: Dictionary = DB.map(mid)
			var mine: Dictionary = fa[mid]
			var crowd := {}
			var ids := {}
			for a in def.get("actors", []):
				var key := "%d,%d" % [int(a["x"]), int(a["y"])]
				crowd[key] = int(crowd.get(key, 0)) + 1
				ids[String(a.get("id", ""))] = int(ids.get(String(a.get("id", "")), 0)) + 1
			var solid := {}
			for p in def.get("props", []):
				var me: Dictionary = DB.manifests["props"].get(String(p.get("prop", "")), {})
				var flat: bool = p.get("flat", DB.props.get(String(p.get("prop", "")), {}).get("flat", false))
				if not p.get("solid", not flat): continue
				var sz = me.get("size", [1, 1])
				for dy in int(sz[1]):
					for dx in int(sz[0]): solid["%d,%d" % [int(p["x"]) + dx, int(p["y"]) + dy]] = String(p.get("id", p.get("prop", "")))
			for a in mine.get("actors", []):
				var key := "%d,%d" % [int(a["x"]), int(a["y"])]
				ok(DB.actors.has(a.get("tpl", "")), "%s: actor template exists: %s" % [mid, a.get("tpl", "")])
				ok(int(ids.get(String(a["id"]), 0)) == 1, "%s: %s is in the merged map once" % [mid, a["id"]])
				ok(int(crowd.get(key, 0)) == 1, "%s: nobody else is placed on the tile of %s (%s)" % [mid, a["id"], key])
				ok(not solid.has(key), "%s: no solid prop on the tile of %s (%s)" % [mid, a["id"], str(solid.get(key, ""))])
				if a.has("if"): ev(a["if"], "%s actor.if" % mid); n_expr += 1
				for e in a.get("on_death", []): ev(e, "%s actor.on_death" % mid); n_expr += 1
			for p in mine.get("props", []):
				ok(DB.manifests["props"].has(p.get("prop", "")), "%s: prop sprite exists: %s" % [mid, p.get("prop", "")])
				if p.has("state_sprite"): ok(DB.manifests["props"].has(p["state_sprite"]), "%s: state sprite exists: %s" % [mid, p["state_sprite"]])
				ok(String(p.get("name", "")) != "" and (p.has("desc") or p.has("text")), "%s: prop %s has a name and something to read" % [mid, p["id"]])
				if p.has("owner"): ok(DB.factions.has(p["owner"]) and p.get("container") is Dictionary, "%s: owned store %s belongs to a faction" % [mid, p["id"]])
				if p.get("container") is Dictionary:
					for e in p["container"].get("items", []): ok(DB.items.has(e[0]), "%s: container item exists: %s" % [mid, str(e[0])])
				for k in ["if", "req"]:
					if p.has(k): ev(p[k], "%s prop.%s %s" % [mid, k, p["id"]]); n_expr += 1
				for e in p.get("use", []):
					for mt in rx_item.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s prop.use: item exists: %s" % [mid, mt.get_string(1)])
					ev(e, "%s prop.use %s" % [mid, p["id"]]); n_expr += 1
			for tr in mine.get("triggers", []):
				ok(int(tr["x"]) >= 0 and int(tr["y"]) >= 0 and int(tr["x"]) + int(tr.get("w", 1)) <= int(def["w"]) and int(tr["y"]) + int(tr.get("h", 1)) <= int(def["h"]), "%s: trigger %s lies on the map" % [mid, tr["id"]])
				if tr.has("if"): ev(tr["if"], "%s trigger.if %s" % [mid, tr["id"]]); n_expr += 1
				for e in tr.get("do", []):
					for mt in rx_item.search_all(String(e)): ok(DB.items.has(mt.get_string(1)), "%s trigger.do: item exists: %s" % [mid, mt.get_string(1)])
					ev(e, "%s trigger.do %s" % [mid, tr["id"]]); n_expr += 1
	print("   %d dialogues, %d nodes, %d script strings evaluated" % [n_dlg, n_nodes, n_expr])
	G.ctx = {}

# ---------------------------------------------------------------- 3. on a map
func _on_map() -> void:
	var fa := adds()
	# --- day one: nobody has come yet
	await new_game("eisenheim")
	ok(m.actor_by_id("fa_dir_raabe") == null and m.actor_by_id("fa_sk_volz") == null and not m.props.has("fa_dir_table"), "day one: no faction has reached Eisenheim yet")
	ok(m.props.has("fa_plot1") and m.props.has("fa_plot2") and m.props.has("fa_plot3"), "the broken ground is there from the start")
	use_prop("fa_plot1")
	ok(logged("Somebody dug here once") and not m.props["fa_plot1"]["def"].get("used", false), "broken ground without a seedling only describes itself")
	# --- the second morning
	await new_game("eisenheim", {}, {"stealth": 30}, 200, DAY2)
	for a in fa["eisenheim"]["actors"]:
		var act = m.actor_by_id(a["id"])
		if ok(act != null, "day two: %s is in Eisenheim" % a["id"]):
			# (whoever has a day of their own is where the hour wants them: ext/daily.gd, t_daily)
			ok(act.hex == Vector2i(int(a["x"]), int(a["y"])) or not m.ext["daily"].plan_of(act).is_empty(), "%s stands on its own free tile (%s)" % [a["id"], str(act.hex)])
			ok(not act.hostile_now, "%s is at peace with a stranger" % a["id"])
	for p in fa["eisenheim"]["props"]: ok(m.props.has(p["id"]), "day two: prop %s is in Eisenheim" % p["id"])
	var w = Fac.watch()
	# theft: an owned store, with and without eyes on it
	m.player.teleport(Vector2i(50, 44))
	ok(Fac.witnessed("scrap_kings"), "the yard crew can see somebody standing at Volz's tool roll")
	m.toggle_sneak()
	use_prop("fa_sk_tools")
	ok(gs.window_name == "loot" and G.fac_bounty("scrap_kings") == 0 and G.rep("scrap_kings") == 0, "sneaking, and lucky: the tool roll is opened and nobody notices")
	m.toggle_sneak()
	use_prop("fa_sk_tools")
	ok(gs.window_name == "loot" and G.fac_bounty("scrap_kings") == 40 and G.rep("scrap_kings") == -8, "in plain view it is theft (bounty %d, reputation %d)" % [G.fac_bounty("scrap_kings"), G.rep("scrap_kings")])
	ok(logged("knows of it: theft"), "the log says who knows")
	use_prop("fa_sk_tools")
	ok(G.fac_bounty("scrap_kings") == 40, "the same store is one theft a day, however often it is opened")
	gs.close_window()
	ok(not G.fac_access("scrap_kings", 0), "with a bounty open their trade is closed")
	# assault with witnesses: a crime when the fight is over, heat for a day, a fine that shrinks
	Fac.new_batch()
	var brahm = m.actor_by_id("fa_fc_brahm")
	var guard = m.actor_by_id("fa_fc_guard")
	m.player.teleport(Vector2i(35, 23))
	log.clear()
	ok(m.combat.ambush(brahm) and m.combat.active, "attacking the Factor starts a fight")
	ok(G.rep("free_cities") == 2 and w.has_pending("free_cities"), "nothing is charged while the fight lasts (reputation %d)" % G.rep("free_cities"))
	ok(brahm.hostile_now and guard.hostile_now, "her guard takes it personally")
	m.combat.stop()
	ok(G.rep("free_cities") == -13 and G.fac_bounty("free_cities") == 80, "she lives to tell: assault, 15 reputation and 80 tokens (reputation %d, bounty %d)" % [G.rep("free_cities"), G.fac_bounty("free_cities")])
	ok(G.hostile_to_player("free_cities") and logged("knows of it: assault"), "the Free Cities are up in arms")
	var rec: Array = Fac.st()["crimes"]
	ok(rec.size() >= 2 and String(rec[rec.size() - 1].get("text", "")) == "Assault on Factor Leontine Brahm", "the record names the victim")
	w._on_time(0)
	G.state["time"] = int(G.state["time"]) + 1441
	w._on_time(1441)
	ok(not G.hostile_to_player("free_cities") and not guard.hostile_now, "a day later the heat is off")
	ok(G.fac_bounty("free_cities") == 62 and G.fac_bounty("scrap_kings") == 26, "small fines shrink by the day (%d, %d)" % [G.fac_bounty("free_cities"), G.fac_bounty("scrap_kings")])
	log.clear()
	w._tick()
	ok(logged("has a fine on you: 62 tokens"), "her guard calls the fine out on sight")
	if talk("fa_fc_brahm"):
		pick("Valuing what?"); pick("I see.")
		ok(node() == "hub" and not has_opt("Show me your samples.") and not has_opt("How does one become a citizen"), "a debtor is offered neither trade nor a letter")
		path(["Where do I stand in your ledger?", "About what stands against my name."])
		ok(last_text().find("Against your name: 62 tokens (78 through a go-between)") >= 0, "she reads the sum out of the ledger (%s)" % last_text())
		var c0 := G.money()
		pick("[Pay the debt in full.]")
		ok(G.fac_bounty("free_cities") == 0 and G.money() == c0 - 62 and G.fac_access("free_cities", 0), "paid in full: the matter is closed")
		pick("Thank you.")
		ok(has_opt("Show me your samples."), "and the samples are for sale again")
		gs.close_window()
	# hostility on sight, and the coat that hides it
	var raabe = m.actor_by_id("fa_dir_raabe")
	var trooper = m.actor_by_id("fa_dir_trooper")
	G.state["rep"]["directorate"] = -70
	m.refresh_hostility()
	ok(raabe.hostile_now and trooper.hostile_now and not m.actor_by_id("fa_ash_kilian").hostile_now, "hunted by the Directorate: its people attack on sight, nobody else does")
	G.player["eq"]["armor"] = G.make_item("fa_dir_greatcoat", 1)
	m.refresh_hostility()
	ok(not raabe.hostile_now and not trooper.hostile_now and G.fac_disguised("directorate"), "in a census greatcoat they take the player for one of their own")
	ok(G.fac_standing("children_of_ash") == -1, "the Children do not care for that coat")
	m.player.teleport(Vector2i(56, 30))
	for q in [raabe, trooper]:                    # (at this hour the trooper would be in bed)
		if q.rest != "": q.get_up()
		q.c.erase("asleep")
		q.teleport(m.free_hex_near(Vector2i(56, 28)))
	w._inspected = {}
	Fac.roll_override = 0.0
	w._tick()
	ok(G.fac_disguised("directorate") and G.fac_bounty("directorate") == 0 and w._inspected.size() >= 2, "sergeant and trooper look twice and see a census coat")
	w._inspected = {}
	Fac.roll_override = 99.9
	log.clear()
	w._tick()
	ok(not G.fac_disguised("directorate") and Fac.exposed("directorate") and G.fac_bounty("directorate") == 60 and G.rep("directorate") == -80, "seen through: false colours on the record (bounty %d, reputation %d)" % [G.fac_bounty("directorate"), G.rep("directorate")])
	ok(raabe.hostile_now and logged("looks twice"), "and the Directorate opens fire")
	Fac.roll_override = 0.0
	# a killing nobody lives to report
	G.state["rep"]["directorate"] = 0
	Fac.st()["bounty"].erase("directorate")
	Fac.st()["exposed"].erase("directorate")
	G.player["eq"].erase("armor")
	m.refresh_hostility()
	Fac.new_batch()
	var kilian = m.actor_by_id("fa_ash_kilian")
	var ash0 := G.rep("children_of_ash")
	m.player.teleport(Vector2i(55, 20))
	log.clear()
	ok(m.combat.ambush(kilian), "the listener at the fence is attacked")
	m.combat.kill(kilian, m.player)
	m.combat.stop()
	ok(G.flag("fa_kilian_dead") and kilian.dead, "Brother Kilian is dead")
	ok(G.rep("children_of_ash") == ash0 and G.fac_bounty("children_of_ash") == 0 and not G.hostile_to_player("children_of_ash"), "none of his own saw it: the Children never learn of it (reputation %d)" % G.rep("children_of_ash"))
	ok(logged("Nobody is left to say what happened here"), "the log says so")
	# --- a fight on somebody else's ground
	await new_game("kreuzweg")
	for a in fa["kreuzweg"]["actors"]:
		var act = m.actor_by_id(a["id"])
		if ok(act != null, "%s is at Kreuzweg" % a["id"]):
			# (whoever has a day of their own is where the hour wants them: ext/daily.gd, t_daily)
			ok(act.hex == Vector2i(int(a["x"]), int(a["y"])) or not m.ext["daily"].plan_of(act).is_empty(), "%s stands on its own free tile (%s)" % [a["id"], str(act.hex)])
	for p in fa["kreuzweg"]["props"]: ok(m.props.has(p["id"]), "prop %s is at Kreuzweg" % p["id"])
	ok(Fac.place_faction() == "free_cities", "Kreuzweg is Free Cities ground")
	var soltau = m.actor_by_id("fa_roots_soltau")
	m.player.teleport(Vector2i(22, 34))
	ok(Fac.witnessed("free_cities"), "townspeople can see the green")
	ok(m.combat.ambush(soltau), "the Planter is attacked on the green")
	m.combat.stop()
	ok(G.fac_bounty("roots") == 80 and G.rep("roots") == -15 and G.hostile_to_player("roots"), "the Roots charge the assault (bounty %d, reputation %d)" % [G.fac_bounty("roots"), G.rep("roots")])
	ok(G.fac_bounty("free_cities") == 30 and G.rep("free_cities") == -6 and not G.hostile_to_player("kreuzweg"), "the town charges a breach of its peace, and no more (bounty %d, reputation %d)" % [G.fac_bounty("free_cities"), G.rep("free_cities")])
	use_prop("fa_arc_case")
	ok(gs.window_name == "text", "the Reader's instrument case has a label to read")
	gs.close_window()

# ---------------------------------------------------------------- 4. the entry quest lines, through the dialogue window
func _q_directorate() -> void:
	print("   the Directorate: Counted, Fed, Posted")
	await new_game("eisenheim", {}, {"medicine": 60, "survival": 60}, 60, DAY2)
	use_prop("fa_stampbox")
	ok(logged("None of it is yours") and not G.has_item("fa_census_stamp"), "the stamp box is no business of a stranger")
	if not talk("fa_dir_raabe"): return
	ok(node() == "first", "first meeting with Raabe")
	path(["Kessler. Eisenheim.", "Carry on, Sergeant."])
	ok(node() == "hub" and G.flag("fa_met_raabe") and G.flag("fac_met_directorate"), "met: the Directorate has a dossier now")
	ok(has_opt("Show me what the stores will sell.") and not has_opt("Pay and issue"), "a stranger may buy; only members draw pay")
	path(["I want to enlist.", "Give me the notice."])
	ok(G.quest("fa_dir_entry") == 10 and G.has_item("fa_notice"), "step one: a notice to post")
	path(["Four pins.", "That will be all, Sergeant."])
	ok(gs.window == null, "the talk ends")
	step_on("fa_t_notice")
	ok(G.flag("fa_dir_posted") and not G.has_item("fa_notice"), "walking up to the board posts the notice")
	talk("fa_dir_raabe")
	ok(node() == "hub", "later talks start at the hub")
	path(["The notice is on the board.", "Form 14. In his hand.", "That will be all, Sergeant."])
	ok(G.quest("fa_dir_entry") == 20 and G.has_item("fa_form14") and G.rep("directorate") == 4, "step two: Form 14 for the scrapper (reputation %d)" % G.rep("directorate"))
	talk("fa_sk_volz")
	path(["What are the Scrap Kings doing in my town?", "Fair enough.", "I have a paper for you. Form 14.", "It's served."])
	ok(G.flag("fa_dir_served") and not G.has_item("fa_form14") and G.rep("scrap_kings") <= -4, "Form 14 served on Volz: the Scrap Kings take it badly (reputation %d)" % G.rep("scrap_kings"))
	path(["I will.", "Mind your fingers."])
	talk("fa_dir_raabe")
	path(["Form 14 is served.", "Give it here.", "That will be all, Sergeant."])
	ok(G.quest("fa_dir_entry") == 30 and G.has_item("fa_form9"), "step three: Form 9 for the man at the fence")
	talk("fa_ash_kilian")
	path(["Listening to what?", "I hear you.", "I have a paper to serve on you. Form 9.", "[Sign as witness.]"])
	ok(G.flag("fa_kilian_form9") and not G.has_item("fa_form9") and G.rep("children_of_ash") <= -12, "signed: the Children will remember (reputation %d)" % G.rep("children_of_ash"))
	pick("[Leave him.]")
	talk("fa_dir_raabe")
	path(["Form 9 is witnessed and served.", "Then let us finish it."])
	ok(node() == "oath" and G.quest("fa_dir_entry") == 40 and not G.member("directorate"), "the work is done; the oath is still a choice")
	pick("I will be counted.")
	ok(G.member("directorate") and G.quest_done("fa_dir_entry") and G.has_item("fa_posting_order"), "sworn in: member, quest done, posting order")
	ok(G.fac_rank("directorate") == 1 and Fac.title("directorate") == "Auxiliary" and G.rep("directorate") >= 20, "entered as Auxiliary (reputation %d)" % G.rep("directorate"))
	pick("Sergeant.")
	ok(has_opt("Pay and issue, Sergeant.") and has_opt("I am leaving the service.") and not has_opt("I want to enlist."), "the hub of a member")
	ok(absf(G.fac_price(true) - 0.95 * 0.98) < 0.001, "her stores charge an accepted Auxiliary 7 percent less (%.3f)" % G.fac_price(true))
	path(["Pay and issue, Sergeant.", "[Draw what stores are holding for your rank.]"])
	ok(G.has_item("fa_dir_greatcoat") and not has_opt("[Draw what stores") and not has_opt("[Draw your pay.]"), "the issue of the first rank: a greatcoat, once; no pay yet")
	Fac.st()["paid"]["directorate"] = int(Fac.st()["paid"]["directorate"]) - 10080
	var c0 := G.money()
	path(["Understood.", "Pay and issue, Sergeant.", "[Draw your pay.]"])
	ok(G.money() == c0 + 12, "a week later: 12 tokens of pay")
	path(["Understood.", "Where do I stand with the Directorate?"])
	ok(last_text().find("standing Accepted, entered as Auxiliary") >= 0 and last_text().find("Next step: Corporal of the Count at 40") >= 0 and last_text().find("{rumour}") < 0, "she reads the entry aloud, numbers and all (%s)" % last_text())
	path(["Understood.", "I am leaving the service.", "Enter it."])
	ok(not G.member("directorate") and G.flag("left_directorate") and G.fac_rank("directorate") == 0, "resigned: no member, and it costs standing (reputation %d)" % G.rep("directorate"))
	pick("That will be all, Sergeant.")
	talk("fa_dir_raabe")
	path(["I want to re-enlist.", "[Sign.]"])
	ok(G.member("directorate") and not G.flag("left_directorate"), "re-enlisted")
	gs.close_window()
	# variant: the certificate struck by somebody who knows a burn from a deviation; the oath declined, then taken after all
	reset_faction("directorate", "fa_dir_entry")
	G.take("fa_posting_order")
	G.state["flags"]["fa_kilian_form9"] = false
	G.quest_set("fa_dir_entry", 30)
	G.give("fa_form9", 1, true)
	talk("fa_dir_raabe")
	path(["I have looked at the man.", "Then let us finish it.", "I did your work. I will keep my name."])
	ok(G.quest("fa_dir_entry") == 110 and G.quest_done("fa_dir_entry") and not G.member("directorate"), "the oath declined: quest finished, no member")
	ok(G.flag("fa_kilian_spared") and G.flag("fa_kilian_safe") and not G.has_item("fa_form9"), "Form 9 struck by Medicine: Kilian is spared")
	pick("Sergeant.")
	ok(has_opt("I have thought again about the oath.") and not has_opt("I want to enlist."), "the offer stays open")
	path(["I have thought again about the oath.", "I will be counted."])
	ok(G.member("directorate") and G.has_item("fa_posting_order"), "the oath can still be taken later")
	gs.close_window()
	# variant: refusing Form 9 ends it
	reset_faction("directorate", "fa_dir_entry")
	G.quest_set("fa_dir_entry", 30)
	G.give("fa_form9", 1, true)
	talk("fa_dir_raabe")
	path(["I will not put my name to Form 9.", "I refuse. Keep your number."])
	ok(G.quest_failed("fa_dir_entry") and not G.has_item("fa_form9") and G.rep("directorate") == -5 and not G.member("directorate"), "refused: the line is closed, at a small price (reputation %d)" % G.rep("directorate"))
	pick("Good day.")
	ok(node() == "hub" and not has_opt("I want to enlist.") and not has_opt("I am ready for the oath."), "Raabe does not ask twice")
	gs.close_window()
	# variant of the Roots' second step: the stakes argued out of the ground
	G.quest_set("fa_roots_entry", 20)
	ok(m.props.has("fa_stake1") and m.props.has("fa_stake2"), "the survey stakes stand")
	talk("fa_dir_raabe")
	path(["About your survey stakes by the pump house.", "That ground is colliery spoil."])
	ok(node() == "stakes_ok" and G.flag("fa_roots_stakes_ok") and not m.props.has("fa_stake1") and not m.props.has("fa_stake2"), "Survival talks the stakes out of the ground")
	gs.close_window()

func _q_scrap_kings() -> void:
	print("   the Scrap Kings: A Share of the Take")
	await new_game("eisenheim", {}, {"stealth": 30}, 120, DAY2)
	if not talk("fa_sk_volz"): return
	path(["That heap belongs to Eisenheim.", "We'll see.", "How does a person ride with the Scrap Kings?", "I'm in."])
	ok(node() == "wager" and G.quest("fa_sk_entry") == 10, "step one: the wager")
	var t0 := int(G.state["time"])
	pick("[Sort the scrap pile for an hour instead.]")
	ok(G.quest("fa_sk_entry") == 20 and G.flag("fa_sk_worked") and int(G.state["time"]) >= t0 + 60, "no gambler: an hour of sorting scrap does it too")
	path(["And the job?", "It's between owners. I know.", "Mind your fingers."])
	m.player.teleport(Vector2i(56, 30))
	ok(Fac.witnessed("directorate"), "the sergeant can see her stamp box")
	m.toggle_sneak()
	log.clear()
	use_prop("fa_stampbox")
	ok(G.has_item("fa_census_stamp") and G.fac_bounty("directorate") == 0 and logged("Nobody saw it"), "step two: the stamp lifted under her nose")
	use_prop("fa_stampbox")
	ok(logged("The felt bed is empty") and G.count_item(G.player, "fa_census_stamp") == 1, "the box gives up its stamp once")
	m.toggle_sneak()
	talk("fa_sk_volz")
	path(["I have something off the grey sergeant's table.", "And the third?", "Pump or pocket. Let me think."])
	ok(node() == "cut" and G.quest("fa_sk_entry") == 30 and not G.has_item("fa_census_stamp"), "step three: the Queen's cut")
	var c0 := G.money()
	pick("Out of my pocket. The pump stays where it is.")
	ok(G.money() == c0 - 50 and G.flag("fa_pump_safe") and not G.flag("fa_eis_pump_sold") and G.quest("fa_sk_entry") == 40, "paid from the pocket: the pump is safe")
	path(["And now?", "[Hold still.]"])
	ok(G.member("scrap_kings") and G.has_item("fa_yard_tally") and G.quest_done("fa_sk_entry") and Fac.title("scrap_kings") == "Yard Hand", "the crown is painted on: Yard Hand")
	pick("Crown's luck.")
	# the go-between: somebody else's claim, and a bought peace
	Fac.new_batch()
	Fac.crime("free_cities", "theft")
	ok(G.fac_bounty("free_cities") == 40 and not G.fac_access("free_cities", 0), "a claim of the Free Cities stands")
	G.give("coin", 500, true)
	var c1 := G.money()
	pick("I need money carried")
	ok(node() == "broker" and last_text().find("50 tokens") >= 0 and last_text().find("{rumour}") < 0, "Brake names his price: a quarter on top (%s)" % last_text())
	ok(not has_opt("[Settle the claim of the Scrap Kings"), "he does not carry money to himself")
	pick("[Settle the claim of the Free Cities through Brake.]")
	ok(G.fac_bounty("free_cities") == 0 and G.money() == c1 - 50, "the claim is settled through him")
	G.state["rep"]["roots"] = -70
	ok(G.hostile_to_player("roots"), "the Roots would shoot on sight")
	pick("There is more to carry.")
	ok(has_opt("[Buy a letter of peace with the Roots.]") and last_text().find("360 tokens") >= 0, "a letter of peace is quoted (%s)" % last_text())
	pick("[Buy a letter of peace with the Roots.]")
	ok(G.rep("roots") == -40 and not G.hostile_to_player("roots") and G.money() == c1 - 50 - 360, "bought: tolerated again, not liked")
	gs.close_window()

func _q_free_cities() -> void:
	print("   the Free Cities: A Citizen by Letter")
	await new_game("eisenheim", {}, {}, 0, DAY2)
	if not talk("fa_fc_brahm"): return
	path(["Valuing what?", "I see.", "How does one become a citizen of the Free Cities?", "I'll walk it.", "Well, workshop, pump house.", "Good day, Factor."])
	ok(G.quest("fa_fc_entry") == 10 and gs.window == null, "step one: a valuation to walk")
	for t in ["fa_t_val_well", "fa_t_val_shop", "fa_t_val_pump"]: step_on(t)
	ok(int(G.num("fa_fc_valued")) == 3, "well, workshop and pump house looked over (%d)" % int(G.num("fa_fc_valued")))
	step_on("fa_t_val_well")
	ok(int(G.num("fa_fc_valued")) == 3, "each place counts once")
	var c0 := G.money()
	talk("fa_fc_brahm")
	path(["I walked your valuation.", "His signature. Understood.", "Good day, Factor."])
	ok(G.quest("fa_fc_entry") == 20 and G.has_item("fa_invoice") and G.money() == c0 + 15, "step two: an invoice for the Archive, and a walker's fee")
	await go("kreuzweg")
	if not talk("fa_arc_halm"): return
	path(["What is the Archive doing at a toll gate?", "Noted.", "The Ledger House of Dreistrom sends its third notice.", "Write what you like on it, as long as you sign."])
	ok(G.has_item("fa_receipt") and not G.has_item("fa_invoice") and G.flag("fa_fc_signed") and G.flag("fa_fc_unpaid"), "Halm signs, under protest")
	path(["I am sure you have.", "I'll leave you to your seconds."])
	await go("eisenheim")
	if not talk("fa_fc_brahm"): return
	path(["The Archive's Reader has signed.", "The letter, then."])
	ok(node() == "letter" and G.quest("fa_fc_entry") == 30 and not G.has_item("fa_receipt"), "step three: the price of the letter")
	pick("Eisenheim stands surety. Where do I sign?")
	ok(G.member("free_cities") and G.flag("fa_eis_mortgaged") and G.has_item("fa_citizen_letter") and G.quest_done("fa_fc_entry"), "a citizen by letter, with the town as surety")
	pick("Thank you, Factor.")
	ok(absf(G.fac_price(true) - 0.95 * 0.98) < 0.001, "her samples cost a citizen less (%.3f)" % G.fac_price(true))
	pick("Show me your samples.")
	ok(gs.window_name == "barter", "and she shows them")
	gs.close_window()
	# variant: a slow speaker buys the letter with his own lines
	await new_game("eisenheim", {"attrs": {"INT": 3}}, {}, 60, DAY2)
	G.set_flag("fa_met_brahm")
	G.quest_set("fa_fc_entry", 30)
	var c1 := G.money()
	if not talk("fa_fc_brahm"): return
	pick("About the price of the letter.")
	ok(has_opt("ME BUY LETTER. NINETY.") and has_opt("Not today.") and not has_opt("Outright. Ninety."), "a slow speaker gets his own lines")
	path(["ME SIGN PAPER FOR TOWN?", "ME PAY THIRTY."])
	ok(G.member("free_cities") and G.money() == c1 - 30 and not G.flag("fa_eis_mortgaged"), "Brahm will not let him sign the town away: thirty tokens, and a letter")
	gs.close_window()

func _q_children() -> void:
	print("   the Children of Ash: The Unlit Road")
	await new_game("eisenheim", {}, {}, 0, DAY2)
	if not talk("fa_ash_kilian"): return
	path(["What happened to your eyes?", "I hear you.", "How does one of the unlit join the Children?", "I'll walk it.", "I'll be back.", "Keep listening, brother."])
	ok(G.quest("fa_ash_entry") == 10 and gs.window == null, "step one: a pilgrimage to the Cinder")
	await go("kreuzweg")
	step_on("fa_t_cinder")
	ok(G.has_item("fa_cinder_ash"), "ash taken at the Cinder with the player's own hand")
	await go("eisenheim")
	if not talk("fa_ash_kilian"): return
	path(["Ash from the Cinder at Kreuzweg.", "I am ready now."])
	ok(node() == "ordeal" and G.quest("fa_ash_entry") == 20 and not G.has_item("fa_cinder_ash"), "step two: the Ordeal")
	var t0 := int(G.state["time"])
	pick("The night. I have nothing to bring but my hands.")
	ok(G.quest("fa_ash_entry") == 30 and int(G.state["time"]) >= t0 + 480 and not G.flag("fa_ash_cup"), "the night kept with empty hands: eight hours")
	path(["And the kindness?", "I will speak to her."])
	ok(node() == "hub" and has_opt("About the sergeant's paper."), "step three: a kindness, and Raabe holds it")
	pick("Keep listening, brother.")
	if not talk("fa_dir_raabe"): return
	path(["This is my town. Who are you to ask?", "Carry on, Sergeant.", "About Brother Kilian, and the Form 9 with his name on it.", "Enter me as his guarantor."])
	ok(G.flag("fa_kilian_safe") and G.flag("fa_kilian_vouched") and G.rep("directorate") <= -6, "entered as his guarantor: the Directorate notes it (reputation %d)" % G.rep("directorate"))
	path(["Understood.", "That will be all, Sergeant."])
	talk("fa_ash_kilian")
	path(["The sergeant has let her Form 9 go.", "Then ask.", "I will."])
	ok(G.member("children_of_ash") and G.has_item("fa_pilgrim_cord") and G.quest_done("fa_ash_entry") and Fac.title("children_of_ash") == "Pilgrim", "three questions answered: a Pilgrim")
	ok(G.rep("directorate") < -6, "what is done for the Children is counted against the player in grey (reputation %d)" % G.rep("directorate"))
	path(["Breathe easy, brother.", "Keep listening, brother."])
	# variant: the cup, and the cord declined
	reset_faction("children_of_ash", "fa_ash_entry")
	G.quest_set("fa_ash_entry", 20)
	var reqs: Array = []
	var cb := func(what, _arg): reqs.append(what)
	G.request.connect(cb)
	talk("fa_ash_kilian")
	path(["I am ready for the Ordeal.", "The cup. I will take the Ash."])
	G.request.disconnect(cb)
	ok(G.flag("fa_ash_cup") and G.quest("fa_ash_entry") == 30 and reqs.has("mutation_offer_q"), "the cup: the Ash is taken, and asks its question (%s)" % str(reqs))
	path(["And the kindness?", "Then ask.", "I walked your road gladly. I will not wear your cord."])
	ok(G.quest("fa_ash_entry") == 110 and G.quest_done("fa_ash_entry") and not G.member("children_of_ash"), "the cord declined: quest finished, no member")
	pick("Keep listening, brother.")
	ok(has_opt("About the cord you said would keep."), "the cord keeps")
	pick("Keep listening, brother.")
	for i in 6: await get_tree().process_frame
	ok(gs.window_name == "mutation_offer", "when the talk is over the mutation offer opens (window '%s')" % gs.window_name)
	if gs.window_name == "mutation_offer":
		gs.window.refuse()
		ok(gs.window == null, "and can be refused")

func _q_archive() -> void:
	print("   the Archive: Nothing May Be Lost")
	await new_game("kreuzweg")
	if not talk("fa_arc_halm"): return
	path(["I am from Eisenheim. Our clocks all stopped at once. 03:17.", "Glad to be of use.", "How does one join the Archive?", "Two readings. Understood.", "From beneath. Flat. Understood."])
	ok(node() == "hub" and not has_opt("Show me") and not has_opt("Let's trade"), "Halm keeps no shop")
	pick("I'll leave you to your seconds.")
	ok(G.quest("fa_arc_entry") == 10 and G.has_item("fa_archive_paper") and G.flag("fa_arc_told"), "step one: two readings from Eisenheim")
	await go("eisenheim")
	ok(G.day() == 1 and m.actor_by_id("fa_ash_kilian") != null and m.actor_by_id("fa_dir_raabe") != null, "after a visit to Kreuzweg the factions are in Eisenheim, even on day one")
	step_on("fa_t_clock")
	step_on("fa_t_plate")
	ok(G.flag("fa_arc_clock") and G.has_item("fa_rubbing") and not G.has_item("fa_archive_paper"), "the clock read, the plate rubbed")
	await go("kreuzweg")
	if not talk("fa_arc_halm"): return
	path(["Two readings from Eisenheim: the clock, and the plate.", "Kilian's book. Understood.", "I'll leave you to your seconds."])
	ok(G.quest("fa_arc_entry") == 20 and not G.has_item("fa_rubbing") and G.rep("archive") == 6, "step two: the listening book")
	await go("eisenheim")
	if not talk("fa_ash_kilian"): return
	path(["Listening to what?", "I hear you.", "The Archive would like your listening book.", "Let me sit here and copy it out."])
	ok(G.flag("fa_arc_copied") and not G.has_item("fa_listening_book"), "the book stays with its owner; a copy goes")
	path(["Thank you, brother.", "Keep listening, brother."])
	await go("kreuzweg")
	if not talk("fa_arc_halm"): return
	path(["A fair copy of Brother Kilian's listening book.", "And the third holding?", "Now, then.", "Ask your questions. All of them."])
	ok(G.quest("fa_arc_entry") == 40 and G.flag("fa_arc_interview"), "step three: the deposit is the player's own account")
	path(["And the card?", "[Sign beneath it.]"])
	ok(G.member("archive") and G.has_item("fa_reader_slip") and G.quest_done("fa_arc_entry") and Fac.title("archive") == "Supplier", "signed beneath the rule: admitted")
	ok(G.rep("free_cities") > 0, "the Archive's friends in Dreistrom hear of it (reputation %d)" % G.rep("free_cities"))
	pick("Colleague.")
	ok(has_opt("My stipend") and has_opt("Remove me from the register."), "the hub of a member")
	pick("What does my file say?")
	ok(last_text().find("The Archive: reputation +") >= 0 and last_text().find("{rumour}") < 0, "the file, in numbers (%s)" % last_text())
	gs.close_window()

func _q_roots() -> void:
	print("   the Roots: Plant Something First")
	await new_game("kreuzweg", {}, {"stealth": 30})
	if not talk("fa_roots_soltau"): return
	path(["[Take a seedling from the crate and plant it.]", "Then I will.", "How does a person come to the Roots?", "Three alders. I'll plant them.", "Roots down, green up.", "I'll walk quieter."])
	ok(G.quest("fa_roots_entry") == 10 and G.count_item(G.player, "fa_seedling") == 3 and G.flag("fa_roots_first") and G.rep("roots") == 2, "step one: three alders to plant")
	await go("eisenheim")
	for p in ["fa_plot1", "fa_plot2", "fa_plot3"]: use_prop(p)
	ok(int(G.num("fa_roots_planted")) == 3 and not G.has_item("fa_seedling"), "three alders are in the ground (%d)" % int(G.num("fa_roots_planted")))
	log.clear()
	use_prop("fa_plot1")
	ok(logged("It looks as if it means to stay") and int(G.num("fa_roots_planted")) == 3, "a planted plot is planted")
	use_prop("fa_stake1")
	ok(logged("It is no business of yours") and m.props.has("fa_stake1"), "the survey stakes are nobody's business yet")
	await go("kreuzweg")
	if not talk("fa_roots_soltau"): return
	path(["Three alders are in the ground at Eisenheim.", "The stakes by the pump house. I understand.", "I'll walk quieter."])
	ok(G.quest("fa_roots_entry") == 20, "step two: the stakes")
	await go("eisenheim")
	ok(m.props["fa_plot2"]["def"].get("used", false) == true, "the alders are still standing on the way back")
	m.player.teleport(Vector2i(49, 21))
	m.toggle_sneak()
	use_prop("fa_stake1")
	use_prop("fa_stake2")
	m.toggle_sneak()
	ok(int(G.num("fa_roots_stakes")) == 2 and not m.props.has("fa_stake1") and not m.props.has("fa_stake2") and G.fac_bounty("directorate") == 0, "both stakes drawn, unseen")
	await go("kreuzweg")
	if not talk("fa_roots_soltau"): return
	path(["The survey stakes are out of the ground.", "And the underway?", "I am ready now.", "[Hold the cloak and trust it.]"])
	ok(G.quest("fa_roots_entry") == 40, "step three: the underway walked")
	path(["And the leaf?", "I promise."])
	ok(G.member("roots") and G.has_item("fa_leaf") and G.quest_done("fa_roots_entry") and Fac.title("roots") == "Planter", "the leaf taken: a Planter")
	ok(Fac.greeting("roots").begins_with("We outlast"), "and greeted as one of them")
	gs.close_window()

# ---------------------------------------------------------------- 5. the factions window
func _window() -> void:
	await new_game("eisenheim", {}, {}, 0, DAY2)
	G.set_flag("fa_met_raabe")
	G.quest_set("fa_dir_entry", 10)
	Fac.new_batch()
	Fac.crime("scrap_kings", "theft")
	Fac.new_batch()
	G.fac_join("archive")
	G.state["rep"]["roots"] = -70
	G.state["rep"]["ashborn"] = 5
	G.quest_track("")
	gs.open_window("factions")
	if not ok(gs.window != null and gs.window_name == "factions", "the factions window opens"): return
	var w = gs.window
	var ids: Array = w.ids()
	ok(ids.size() >= 7 and ids.slice(0, 6) == MAJOR and ids.has("ashborn") and not ids.has("heron_folk"), "the six, then the smaller powers the player has dealt with (%s)" % str(ids))
	var tx: Array = w.texts()
	ok(tx.has("THE SIX") and tx.has("OTHER POWERS") and tx.has("WHAT IT MEANS") and tx.has("JOINING"), "list and dossier headings")
	ok(w.selected() == "directorate" and tx.has("The Iron Directorate"), "the first dossier is open")
	ok(tx.has("Not known to you yet.") and tx.has("Enumerator-Sergeant Gesine Raabe, at the census table inside the Eisenheim gate") and tx.has("Counted, Fed, Posted (in progress)"), "leader unknown, recruiter met, entry quest running")
	G.fac_meet("directorate", true)
	w.select("directorate")
	ok(w.texts().has("First Director Henrike Reuss"), "the leader is named once known")
	var tb := button(w, "TRACK ENTRY QUEST")
	if ok(tb != null and not tb.disabled, "TRACK ENTRY QUEST is offered for a running entry quest"):
		tb.pressed.emit()
		ok(G.quest_tracked() == "fa_dir_entry" and button(w, "TRACKING") != null and button(w, "TRACK ENTRY QUEST") == null, "the button tracks the quest")
	w.select("scrap_kings")
	tx = w.texts()
	ok(tx.has("AGAINST YOUR NAME: 40 TOKENS") and tx.has("- Pay it to one of their people: 40 tokens.") and tx.has("- Send it through a go-between, for a quarter more: 50 tokens.") and tx.has("ON RECORD") and tx.has("40 T"), "a bounty, the ways to clear it, and the record")
	w.select("roots")
	tx = w.texts()
	ok(tx.has("HOSTILE ON SIGHT") and tx.has("HUNTED") and tx.has("- Attacks you on sight.") and tx.has("A BOUGHT PEACE"), "hunted: said plainly, with the price of peace")
	w.select("archive")
	tx = w.texts()
	ok(tx.has("MEMBER") and tx.has("Supplier (rank 1 of 4)") and tx.has("Head Archivist Dr. Sibylle Kern") and has_prefix(tx, "You are one of them."), "a member's dossier: rank and leader")
	ok(has_prefix(tx, "- Pay: 14 tokens a week") and tx.has("- Stores are holding an issue for your rank."), "pay and issue are listed")
	G.player["eq"]["armor"] = G.make_item("fa_sk_colours", 1)
	w.select("directorate")
	tx = w.texts()
	ok(has_prefix(tx, "Wearing the colours of") and has_prefix(tx, "- You wear the colours of") and has_prefix(tx, "They treat you as -30"), "a rival's coat is shown and counted")
	w.select("ashborn")
	tx = w.texts()
	ok(w.selected() == "ashborn" and tx.has("The Ashborn") and not tx.has("JOINING"), "a smaller power has a dossier without a recruiter")
	var jb := button(w, "JOURNAL")
	if ok(jb != null, "the window has a way back to the journal"):
		jb.pressed.emit()
		ok(gs.window_name == "journal" and String(gs.window.tab) == "factions", "JOURNAL opens the journal on its factions tab")
		var db := button(gs.window, "DOSSIERS") if gs.window != null else null
		if ok(db != null, "the journal's factions tab has the DOSSIERS button"):
			db.pressed.emit()
			ok(gs.window_name == "factions", "DOSSIERS opens the factions window")
	gs.close_window()
