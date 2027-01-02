extends Node
## Companions (A24). Two halves in one file, loaded by path (no class_name):
##
## 1. Static party logic, called by G (scripts/core/game.gd: add_companion, remove_companion, loyalty, comp_*, deed):
##    recruiting with the limit of two, dismissing, leaving for good, orders, waiting, loyalty, and the ROSTER:
##    G.state["roster"] = {id: {"c": character dict, "state": "home" | "left" | "betrayed" | "dead", "map", "hex": [x, y]}}
##    holds everybody who travelled with the player once and does not now. A dismissed companion goes home (the place
##    named in the template, key "comp.home") and can be asked again there: same person, same pack, same loyalty.
##
## 2. The map extension node (G.mapview.ext["companions"]): puts waiting and dismissed companions where they belong,
##    following without blocking, the combat brain (Combat.ai_hooks["companion"]) with orders, abilities, banter,
##    loyalty reactions to what the player does, and quest scenes on maps that only exist at run time.
##
## Companion character dicts carry these extra keys (all saved): companion, loyalty (0..100), brain ("companion"),
## order (see ORDERS), flee (0 | 25 | 50: fall back below that share of health), wait {map, hex} while told to wait,
## home {map, hex}, seen {reaction id: true}, said [recent lines], k0 / rep0 (karma and reputation last looked at),
## fights, no_gear (Brass, Pip: no weapons or armour).
##
## Per companion data lives in the actor template under "comp" (data/actors/companions.json); Mara Voss is defined in
## data/actors/core.json by the lead, so her block is the constant MARA below. Keys of a "comp" block:
##   short, quest, home [map, x, y], home_name, left_home [map, x, y] (where they live after leaving for good),
##   order, flee, loyalty (start value), no_gear, never_leaves,
##   ability ("surgeon" | "steady" | "notice" | "bulwark" | "guard_dog" | "trick"), also ["pockets"], ability_text,
##   karma (loyalty per point of karma), factions {id: loyalty per 10 reputation}, deeds {kind: loyalty} (see deed()),
##   opinions {faction: line}, seals {seal id: line}, enter {map or location id: line}, banter [line | {if, text}],
##   pair {other id: [[line, answer]]}, lines {start, kill, hurt, fall_back, heal, ability, no_shot, after: [..]},
##   react [{id, if, min, max, n, say, do, leave}] (each once, while with the player),
##   endings {ending id: {max, if, flag}} (flag set when that ending is chosen), leave_text, warn_text.

const MAX_PARTY := 2
const IDS := ["mara_voss", "elias_reed", "pip", "oren", "brass", "ada_flint"]
const ORDERS := [
	["aggressive", "AGGRESSIVE", "Goes after the enemy wherever it stands and finishes the wounded first."],
	["defensive", "DEFENSIVE", "Stays within a few steps of you and fights whatever comes near."],
	["ranged", "KEEP DISTANCE", "Fights from range and from cover, backs away from anything that closes in. Without a gun: as DEFENSIVE."],
	["support", "SUPPORT", "Treats the wounded first with the supplies in their own pack, then fights from a distance."],
	["hold", "HOLD POSITION", "Does not take a step. Fights only what can be reached from that spot."]]
const FLEE := [[0, "NEVER"], [25, "BELOW 25%"], [50, "BELOW 50%"]]
const LEASH := 5                        # DEFENSIVE: never further than this from the player
const TEMP_MAPS := ["wild_", "enc_"]    # maps that are thrown away when the party leaves them
const FALLBACK_SPRITE := {"brass": "dog", "pip": "robot_pip"}     # used only while tp_brass / tp_pip are missing from the manifest
const LOYALTY_WORDS := [[15, "about to leave"], [35, "strained"], [65, "steady"], [85, "trusting"], [101, "devoted"]]
## Quest scenes that are put on a map at run time, because the place has no hand-made map (yet).
## `loc`: world location id; the scene appears on any map that belongs to it (see _map_is).
const SCENES := [
	{"loc": "bastion_halden", "id": "comp_ward_sister", "tpl": "comp_ward_sister", "if": "quest('comp_mara') >= 30 and not quest_done('comp_mara')"},
	{"loc": "stack_zero", "id": "comp_door_reader", "tpl": "comp_door_reader", "if": "quest('comp_oren') >= 20 and not quest_done('comp_oren')"},
	{"loc": "kingsyard", "id": "comp_crown_herald", "tpl": "comp_crown_herald", "if": "quest('comp_ada') >= 20 or flag('ada_flint_betrayed')"},
	# A38 fix: the holders of the three Registrar Seals. Before this nobody in the game could hand over a seal, so
	# Three Seals could not be finished (dialogues data/dialogues/a38_main.json, see docs/QA_REPORT.md).
	{"loc": "bastion_halden", "id": "a38_brenner", "tpl": "a38_brenner", "if": "true"},
	{"loc": "stack_zero", "id": "a38_lenz", "tpl": "a38_lenz", "if": "true"},
	{"loc": "aschendom", "id": "a38_kohl", "tpl": "a38_kohl", "if": "true"}]

const MARA := {
	"short": "mara", "quest": "comp_mara", "home": ["eisenheim", 47, 17], "home_name": "the clinic in Eisenheim",
	"order": "support", "flee": 25, "ability": "surgeon",
	"ability_text": "Surgeon: once in every fight she treats someone without using supplies, and after a fight she sees to everybody's wounds.",
	"karma": 0.5,
	"factions": {"directorate": -0.6, "children_of_ash": 0.3, "archive": 0.2, "free_cities": 0.2, "roots": 0.2},
	"deeds": {"mercy": 4, "cruelty": -6, "charity": 3, "heal": 3, "forced_mutation": -30, "slaver": -8, "theft": -1, "mutant_kill": -5, "mutant_help": 3},
	"opinions": {
		"directorate": "Fourteen years. They are very good at keeping people alive. Ask them what for, and they hand you a form.",
		"free_cities": "Merchants. They will sell you the bandage and the knife in one transaction. At least they say the price out loud.",
		"children_of_ash": "They wash the dying and sit with them. I have worked beside worse colleagues. I would still check the water they wash with.",
		"archive": "They write everything down and treat nobody. A diagnosis is not a cure, whatever it costs to copy.",
		"scrap_kings": "Half my emergency cases in the east were theirs. The other half were caused by theirs.",
		"roots": "They would let a wound close by itself to see what it becomes. Sometimes they are right. I do not enjoy that."},
	"seals": {
		"seal_census": "The Census. Every one of my forty was a line in that count before they were a patient. Keep it where I can see it.",
		"seal_record": "What is written. I signed forty things that are written. Do not ask me to be glad you hold this.",
		"seal_passage": "Who may pass. I have stood at enough doors deciding that. It never once felt like medicine."},
	"enter": {
		"kreuzweg": "Dr. Falk's practice is the door with the clean step. If I vanish for ten minutes, I am arguing about dosages.",
		"rustpit": "Count the limps. Nobody here has set a bone properly in years. Do not let that make you feel safe.",
		"bonefield": "Ashborn. Their bones knit thicker than ours and their hearts give out at forty. Nobody has written that down but me.",
		"e2_b1": "Dry air, running pumps, no dust on the handrail. Somebody is keeping this place alive. I would like to know for whom.",
		"bastion_halden": "Do not salute anybody. I did it for fourteen years and my arm still starts by itself. The Lower Ward is below the east block. There is no sign.",
		"stack_zero": "They keep the air at eleven degrees for the paper. I have worked in field hospitals that could not do that for the patients."},
	"banter": [
		"Drink something. Not from that. From your own bottle.",
		"I counted your steps for the last hour. You favour the left leg. Show me tonight.",
		"Two years out of the Directorate and I still wake at five to do rounds.",
		"If you are going to be shot, be shot somewhere flat. I am tired of working on slopes.",
		"People think a surgeon is brave. A surgeon is someone who has learned to stop asking whether it will work.",
		{"if": "night()", "text": "Night air. Good for fevers, bad for sentries."},
		{"if": "player['hp'] < 15", "text": "You are bleeding through your shirt. I can wait until you admit it, but not long."},
		{"if": "player['rad'] > 150", "text": "Your gums. Show me. ...We need to get some of that dose out of you."},
		{"if": "visible_mut()", "text": "It suits you less badly than most. I will still want to look at it every week."},
		{"if": "quest('main_silence') >= 30", "text": "Two hundred people do not walk downstairs in an orderly line because they want to."}],
	"pair": {
		"elias_reed": [["How is the shoulder, Mr. Reed?", "It complains when it rains, doctor. So do I. Neither of us is listened to."],
			["You never ask what I was, in the Directorate.", "You never ask what I shot. It seems a fair arrangement."]],
		"pip": [["Unit, when were you last serviced?", "Service interval exceeded by 45,271 days. This unit feels fine."],
			["It hums. Machines should not hum tunes.", "The tune is a fault. The fault is on file."]],
		"oren": [["Your heart, Oren. I would like to listen to it one day.", "It is large and behind schedule, doctor. Like its owner."]],
		"brass": [["Sit. ...He sits better than any orderly I ever had.", "(Brass sits, and watches her hands.)"]],
		"ada_flint": [["You have picked my pocket twice today.", "Three times. I gave one back, to see if you'd notice."]]},
	"lines": {
		"start": ["Stay behind something solid.", "I will be busy afterwards. Try to make it less."],
		"kill": ["That one I will not be asked to save.", "Done."],
		"hurt": ["It missed the artery. I checked."],
		"fall_back": ["I am no use to anyone dead."],
		"heal": ["Hold still.", "Pressure here. Yours, not mine."],
		"after": ["Sit down, all of you. Let me look."]},
	"react": [
		{"id": "ward_freed", "if": "flag('lower_ward_freed')", "n": 20, "say": "They walked out on their own legs. I had not let myself picture that part."},
		{"id": "purge", "if": "flag('mutants_purged')", "n": -45, "say": "You helped them do it. I have seen what the lists look like afterwards."},
		{"id": "member_dir", "if": "flag('member_directorate') and not flag('lower_ward_freed')", "n": -12, "say": "You took their oath with the Lower Ward still open. Remember that I said so."},
		{"id": "woken", "if": "flag('eisenheim_woken')", "n": 10, "say": "Two hundred patients, all walking. I will allow myself one evening of believing in something."}],
	"endings": {"empire": {"flag": "mara_voss_betrayed"}, "dictatorship": {"if": "not flag('lower_ward_freed')", "flag": "mara_voss_left"}},
	"leave_text": "Mara Voss closes her bag. \"I do not sign things I cannot stand behind. You have become one of them.\" She does not look back.",
	"warn_text": "Mara Voss has started keeping her bag packed."}

# ================================================================ static: data
static func meta(id: String) -> Dictionary:
	var t: Dictionary = DB.actors.get(id, {})
	if t.get("comp") is Dictionary: return t["comp"]
	if id == "mara_voss": return MARA
	return {}

static func find(id: String) -> Dictionary:
	## The character dict of a companion who is in the party now ({} when not).
	for c in G.state.get("companions", []):
		if c is Dictionary and String(c.get("id", "")) == id: return c
	return {}

static func roster() -> Dictionary:
	if not (G.state.get("roster") is Dictionary): G.state["roster"] = {}
	return G.state["roster"]

static func known(id: String) -> Dictionary:
	## Party member or somebody on the roster ({} when never recruited).
	var c := find(id)
	if not c.is_empty(): return c
	var r = roster().get(id)
	if r is Dictionary and r.get("c") is Dictionary: return r["c"]
	return {}

static func is_temp_map(mid: String) -> bool:
	if mid == "": return true
	for p in TEMP_MAPS:
		if mid.begins_with(p): return true
	return false

static func map_exists(mid: String) -> bool:
	return mid != "" and (DB.has_map(mid) or (G.state["maps"].get(mid, {}) as Dictionary).has("def"))

static func map_name(mid: String) -> String:
	var d: Dictionary = (G.state["maps"].get(mid, {}) as Dictionary).get("def", {})
	if d.is_empty() and DB.has_map(mid): d = DB.map(mid)
	return String(d.get("name", mid.capitalize()))

static func home_of(c: Dictionary) -> Dictionary:
	## Where a dismissed companion goes: {"map", "hex": [x, y], "name"}.
	var hm: Dictionary = G._homes().place_of(String(c.get("id", "")))      # lives in a home of the player's (docs section 49)
	if not hm.is_empty(): return hm
	var m := meta(String(c.get("id", "")))
	var h = m.get("home")
	if h is Array and h.size() >= 3 and DB.has_map(String(h[0])):
		return {"map": String(h[0]), "hex": [int(h[1]), int(h[2])], "name": String(m.get("home_name", map_name(String(h[0]))))}
	var own = c.get("home")
	if own is Dictionary and DB.has_map(String(own.get("map", ""))) and own.get("hex") is Array:
		return {"map": String(own["map"]), "hex": [int(own["hex"][0]), int(own["hex"][1])], "name": map_name(String(own["map"]))}
	var start: Dictionary = DB.read_json("res://data/start.json", {})
	var sm := String(start.get("map", "eisenheim"))
	var sp = DB.map(sm).get("spawns", {}).get("default", [1, 1])
	return {"map": sm, "hex": [int(sp[0]), int(sp[1])], "name": map_name(sm)}

static func order_of(c: Dictionary) -> String:
	var o := String(c.get("order", "defensive"))
	for e in ORDERS:
		if e[0] == o: return o
	return "defensive"

static func flee_of(c: Dictionary) -> int:
	## Share of health (percent) below which the companion falls back. Somebody who is about to walk out
	## does not risk their neck for the player any more.
	var f := int(c.get("flee", 0))
	if int(c.get("loyalty", 50)) < 25 and not meta(String(c.get("id", ""))).get("never_leaves", false): f = maxi(f, 25)
	return f

static func loyalty_word(v: int) -> String:
	for e in LOYALTY_WORDS:
		if v < int(e[0]): return String(e[1])
	return "devoted"

static func stays(r) -> bool:
	## A roster entry of somebody who stands on a map: at home, or gone for good to a place of their own ("left_home").
	if not (r is Dictionary) or not (r.get("c") is Dictionary): return false
	var st := String(r.get("state", ""))
	return st == "home" or (st == "left" and meta(String(r["c"].get("id", ""))).get("left_home") is Array)

static func has_ability(id: String, what: String) -> bool:
	## "ability" is the one the brain uses in a fight; "also" lists passive ones (Ada: trick, also pockets).
	var m := meta(id)
	return String(m.get("ability", "")) == what or (m.get("also", []) as Array).has(what)

static func is_waiting(c: Dictionary) -> bool:
	return c.get("wait") is Dictionary

static func here(id: String) -> bool:
	## True when the companion is in the party, on their feet and on this map with the player.
	var c := find(id)
	if c.is_empty() or int(c.get("hp", 1)) <= 0: return false
	if is_waiting(c) and String(c["wait"].get("map", "")) != String(G.state.get("map", "")): return false
	return true

# ================================================================ static: party
static func enlist(c: Dictionary) -> void:
	## Makes a character dict a member of the party (defaults for everything a companion needs).
	var id := String(c.get("id", ""))
	var m := meta(id)
	c["team"] = "player"
	c["companion"] = true
	c["brain"] = "companion"
	c["ai"] = "guard"
	if not c.has("loyalty"): c["loyalty"] = int(m.get("loyalty", 50))
	if not c.has("order"): c["order"] = String(m.get("order", "defensive"))
	if not c.has("flee"): c["flee"] = int(m.get("flee", 0))
	if m.get("no_gear", false): c["no_gear"] = true
	if not (c.get("seen") is Dictionary): c["seen"] = {}
	if not (c.get("said") is Array): c["said"] = []
	if not (c.get("statuses") is Dictionary): c["statuses"] = {}
	c.erase("wait")
	c.erase("leaving")
	c.erase("ai_state")
	c["k0"] = G.karma()
	var r0 := {}
	for f in m.get("factions", {}): r0[f] = G.rep(f)
	c["rep0"] = r0
	# somebody who joins late has not stood still either: catch up with the player's level
	var guard := 0
	while int(c.get("level", 1)) < G.level() - 1 and guard < 60:
		guard += 1
		var gain: int = 4 + Rules.attr(c, "END") / 2
		c["hp_max"] = int(c.get("hp_max", Rules.max_hp(c))) + gain
		c["level"] = int(c.get("level", 1)) + 1
		if int(c.get("hp", 0)) > 0: c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + gain)
		for s in c.get("skills", {}): c["skills"][s] = int(c["skills"][s]) + 3

static func recruit(id: String) -> bool:
	## G.add_companion. False when the party is full or the person will not come.
	if G.companion(id): return true
	var ros := roster()
	var r: Dictionary = ros.get(id, {}) if ros.get(id) is Dictionary else {}
	var state := String(r.get("state", ""))
	if state != "" and state != "home":
		G.say("%s will not travel with you again." % String(DB.actors.get(id, {}).get("name", id)), "bad")
		return false
	if G.state["companions"].filter(func(o): return String(o.get("guest", "")) == "").size() >= MAX_PARTY:      # guests (ext/longroad.gd) do not count
		G.say("You cannot lead more than two companions.", "bad")
		return false
	var back: bool = r.get("c") is Dictionary and not (r["c"] as Dictionary).is_empty()
	var c: Dictionary = r["c"] if back else G.make_char(id)
	ros.erase(id)
	enlist(c)
	if int(c.get("hp", 1)) <= 0: c["hp"] = 1
	G.state["companions"].append(c)
	# the person who comes back is the one standing there: the actor on the map must carry this very dict
	if back and G.mapview != null and is_instance_valid(G.mapview):
		var a = G.mapview.actor_by_id(id)
		if a != null: a.c = c
	G.say("%s joins you." % c["name"], "good")
	G.request.emit("companion_joined", id)
	G.changed.emit()
	return true

static func dismiss(id: String) -> void:
	## G.remove_companion: the companion leaves the party, goes home and can be asked again there.
	var c := find(id)
	if c.is_empty(): return
	G.state["companions"].erase(c)
	for k in ["companion", "wait", "leaving", "ai_state"]: c.erase(k)
	c["team"] = String(DB.actors.get(String(c.get("tpl", id)), {}).get("team", "neutral"))
	if int(c.get("hp", 1)) <= 0: c["hp"] = 1
	var h := home_of(c)
	roster()[id] = {"c": c, "state": "home", "map": h["map"], "hex": h["hex"]}
	G.say("%s leaves your group. You will find %s at %s." % [c.get("name", id), _them(c), h["name"]])
	G.request.emit("companion_left", id)
	G.changed.emit()

static func leave(id: String, how := "left") -> void:
	## For good: how = "left" | "betrayed" | "dead". Sets the flag <id>_<how> that the epilogues read.
	if not ["left", "betrayed", "dead"].has(how): how = "left"
	var c := find(id)
	var ros := roster()
	var was_party := not c.is_empty()
	if c.is_empty() and ros.get(id) is Dictionary and ros[id].get("c") is Dictionary: c = ros[id]["c"]
	if was_party:
		G.state["companions"].erase(c)
		for k in ["companion", "wait", "leaving"]: c.erase(k)
		c["team"] = String(DB.actors.get(String(c.get("tpl", id)), {}).get("team", "neutral"))
		if how != "dead":
			# nobody walks off with the player's supplies: what is in the pack is handed back, what they wear they keep
			var n := 0
			for it in (c.get("inv", []) as Array).duplicate():
				if it is Dictionary and DB.items.has(String(it.get("id", ""))):
					G.add_item(G.player, it)
					n += 1
			c["inv"] = []
			if n > 0: G.say("%s leaves what was in the pack with you." % c.get("name", id), "loot")
	ros[id] = {"c": c, "state": how, "map": String(G.state.get("map", "")), "hex": [0, 0]}
	var lh = meta(id).get("left_home")
	if how == "left" and lh is Array and lh.size() >= 3:
		ros[id]["map"] = String(lh[0])
		ros[id]["hex"] = [int(lh[1]), int(lh[2])]
	G.set_flag("%s_%s" % [id, how])
	if was_party:
		G.request.emit("companion_left", id)
	elif G.mapview != null and is_instance_valid(G.mapview) and (G.mapview.ext as Dictionary).has("companions"):
		G.mapview.ext["companions"]._sync_roster()
	G.changed.emit()

static func loyalty(id: String, n := 0, why := "") -> int:
	## Reads (n = 0) or changes the loyalty of a companion. Somebody on the roster keeps their value.
	var c := find(id)
	if c.is_empty():
		var r = roster().get(id)
		if r is Dictionary and r.get("c") is Dictionary: return int(r["c"].get("loyalty", 0))
		return 0
	var before := int(c.get("loyalty", 50))
	if n == 0 or String(c.get("guest", "")) != "": return before
	var v := clampi(before + n, 0, 100)
	c["loyalty"] = v
	if v == before: return v
	var m := meta(id)
	var nm := String(c.get("name", id))
	var txt := "%s %s" % [nm, ("approves" if n > 0 else "disapproves") if absi(n) < 8 else ("will remember this" if n > 0 else "is appalled")]
	if why != "": txt += " (%s)" % why
	G.say("%s. Loyalty %s%d." % [txt, "+" if n > 0 else "", v - before], "good" if n > 0 else "bad")
	if not m.get("never_leaves", false):
		if v <= 10: c["leaving"] = "left"
		elif v <= 25 and before > 25: G.say(String(m.get("warn_text", "%s is close to walking away." % nm)), "bad")
	if v >= 85 and before < 85: G.say("%s would follow you anywhere now." % nm, "good")
	G.changed.emit()
	return v

static func set_order(id: String, order: String) -> void:
	var c := find(id)
	if c.is_empty(): return
	for e in ORDERS:
		if e[0] == order:
			c["order"] = order
			G.changed.emit()
			return

static func set_flee(id: String, pct: int) -> void:
	var c := find(id)
	if c.is_empty(): return
	c["flee"] = clampi(pct, 0, 90)
	G.changed.emit()

static func set_wait(id: String, on := true) -> bool:
	## "Wait here" / "follow me". A waiting companion stays in the party (and counts for the limit of two).
	var c := find(id)
	if c.is_empty(): return false
	var nm := String(c.get("name", id))
	if not on:
		if not is_waiting(c): return true
		if String(c["wait"].get("map", "")) != String(G.state.get("map", "")):
			G.say("%s is waiting at %s. Go there to collect %s." % [nm, map_name(String(c["wait"].get("map", ""))), _them(c)], "bad")
			return false
		c.erase("wait")
		G.say("%s falls in behind you." % nm)
		G.changed.emit()
		return true
	var mid := String(G.state.get("map", ""))
	if is_temp_map(mid):
		G.say("This is no place to leave anyone behind.", "bad")
		return false
	var hx := [0, 0]
	var mv = G.mapview
	if mv != null and is_instance_valid(mv):
		var a = mv.actor_by_id(id)
		if a == null:
			G.say("%s is not here." % nm, "bad")
			return false
		a.stop()
		hx = [a.hex.x, a.hex.y]
	c["wait"] = {"map": mid, "hex": hx}
	G.say("%s waits here." % nm)
	G.changed.emit()
	return true

static func deed(kind: String, weight := 1.0) -> void:
	## Something the player did, told by a quest or dialogue: deed('mercy'), deed('cruelty'), deed('theft'), deed('charity'),
	## deed('slaver'), deed('mutant_kill'), deed('mutant_help'), deed('greed'), deed('honour'), deed('lie'), deed('desecrate'),
	## deed('knowledge'), deed('destroy_knowledge'), deed('machine_kind'), deed('animal_cruelty'), deed('heal').
	## Every companion who is with the player reacts as their template says ("comp.deeds").
	for c in (G.state.get("companions", []) as Array).duplicate():
		if not (c is Dictionary) or not here(String(c.get("id", ""))): continue
		var n := int(round(float(meta(String(c["id"])).get("deeds", {}).get(kind, 0)) * weight))
		if n != 0: loyalty(String(c["id"]), n)

static func on_ending(ending_id: String) -> void:
	## Called by G.ending before the ending screen opens: betrayals that depend on the ending that was chosen.
	for c in G.state.get("companions", []):
		if not (c is Dictionary): continue
		var e = meta(String(c.get("id", ""))).get("endings", {}).get(ending_id)
		if not (e is Dictionary): continue
		if e.has("max") and int(c.get("loyalty", 50)) > int(e["max"]): continue
		if e.has("if") and not G.eval(e["if"]): continue
		G.state["flags"][String(e.get("flag", "%s_betrayed" % c["id"]))] = true

static func _them(c: Dictionary) -> String:
	var tags: Array = c.get("tags", [])
	if tags.has("robot"): return "it"
	if tags.has("animal"): return "him"
	return "them"

# ================================================================ node: the map side
var map: MapView
var _fights := {}                       # companion id -> per fight notes {ability, moved, down, fled, dry, held, attacks, hit}
var _fought := false                    # blows were exchanged in the running fight
var _banter_t := 40.0
var _tick_t := 0.0
var _growl_t := 0.0
var _growled := {}                      # instance id of a hostile Brass has already pointed out
var _stuck := {}                        # companion id -> follow ticks without a way to the player
var _peace_kills := 0                   # peaceful mutants killed by the party in the running fight

func attach(m) -> void:
	map = m
	_place_party()
	_sync_roster()
	_fix_sprites()
	_scenes()
	var cb: Combat = map.combat
	cb.ai_hooks["companion"] = Callable(self, "_brain")
	cb.dmg_hooks.append(Callable(self, "_dmg"))
	cb.started.connect(_on_combat_started)
	cb.ended.connect(_on_combat_ended)
	cb.killed.connect(_on_killed)
	cb.hit.connect(_on_hit)
	if not G.request.is_connected(_on_request): G.request.connect(_on_request)
	if not G.quest_changed.is_connected(_on_quest): G.quest_changed.connect(_on_quest)
	_banter_t = randf_range(30.0, 60.0)
	_mark_peaceful.call_deferred()
	_enter_lines.call_deferred()

func _exit_tree() -> void:
	if G.request.is_connected(_on_request): G.request.disconnect(_on_request)
	if G.quest_changed.is_connected(_on_quest): G.quest_changed.disconnect(_on_quest)

func party_actors(following_only := false) -> Array:
	## Companion actors that are on this map and on their feet.
	var out: Array = []
	if map == null: return out
	for a in map.actors:
		if a == map.player or a.dead or not a.c.get("companion", false): continue
		if following_only and is_waiting(a.c): continue
		out.append(a)
	return out

func _remove_actor(a: Actor) -> void:
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	a.queue_free()

func _place_party() -> void:
	## MapView spawns every companion beside the player. Whoever was told to wait stands where they were left,
	## on that map only.
	for c in (G.state.get("companions", []) as Array).duplicate():
		if not (c is Dictionary) or String(c.get("id", "")) == "": continue
		if c.get("companion", false) and not c.has("brain"): c["brain"] = "companion"
		var a = map.actor_by_id(String(c["id"]))
		if not is_waiting(c): continue
		var wm := String(c["wait"].get("map", ""))
		if wm == map.id:
			var hx := Vector2i(int(c["wait"]["hex"][0]), int(c["wait"]["hex"][1]))
			if a != null and a.hex != hx and not a.dead:
				if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
				a.teleport(map.free_hex_near(hx))
		elif map_exists(wm) and not is_temp_map(wm):
			if a != null: _remove_actor(a)
		else:
			c.erase("wait")                      # the place is gone: they did not stay behind in nothing
			G.say("%s has caught up with you." % c.get("name", "Your companion"))

func _sync_roster() -> void:
	## People on the roster stand at their home (with the pack they had); anywhere else, and for those who are
	## gone for good, the placement of the map definition is taken away.
	var ros := roster()
	for id in ros.keys():
		var r = ros[id]
		if not (r is Dictionary): continue
		var a = map.actor_by_id(String(id))
		var at_home: bool = stays(r) and String(r.get("map", "")) == map.id
		if at_home:
			var c: Dictionary = r["c"]
			if a != null and is_same(a.c, c): continue
			var face := 2
			var place := {"id": String(id)}
			if a != null:
				face = a.facing
				_remove_actor(a)
			for ad in map.def.get("actors", []):
				if String(ad.get("id", "")) == String(id): place = (ad as Dictionary).duplicate(true)
			place.erase("wander")
			var hx := map.free_hex_near(Vector2i(int(r["hex"][0]), int(r["hex"][1])))
			var na: Actor = map._add_actor(c, hx, place, face)
			na.hostile_now = false
		elif a != null and not a.c.get("companion", false) and not a.dead:
			_remove_actor(a)

func _fix_sprites() -> void:
	for a in map.actors: _fix_sprite(a)

func _fix_sprite(a: Actor) -> void:
	## Brass and Pip use an older sheet while their own is not in the manifest yet (and switch back once it is).
	var tpl := String(a.c.get("tpl", ""))
	if not FALLBACK_SPRITE.has(tpl): return
	var want := String(DB.actors.get(tpl, {}).get("sprite", ""))
	var use: String = want if DB.manifests["chars"].has(want) else String(FALLBACK_SPRITE[tpl])
	if String(a.c.get("sprite", "")) != use:
		a.c["sprite"] = use
		a.rebuild()

func _map_is(loc: String) -> bool:
	if map.id == loc: return true
	var d: Dictionary = map.def
	for k in ["loc", "location", "site", "loc_id"]:
		if String(d.get(k, "")) == loc: return true
	return map.id == "s_" + loc or map.id.ends_with(":" + loc)

func _scenes() -> void:
	## Quest people for places without a hand-made map. Only on the surface map of the place (the one that leads
	## back to the world map), a few steps from where the player comes in.
	if map.player == null: return
	for s in SCENES:
		if not _map_is(String(s["loc"])) or map.actor_by_id(String(s["id"])) != null: continue
		if String(DB.locations.get(s["loc"], {}).get("map", "")) == String(map.def.get("id", "")): continue      # a hand-made map has its own place for them
		if not DB.actors.has(String(s["tpl"])) or not G.eval(s.get("if", "")): continue
		var c: Dictionary = G.make_char(String(s["tpl"]))
		c["id"] = String(s["id"])
		var hx := map.free_hex_near(map.player.hex + Vector2i(3, -2), 1)
		if MapView.hex_dist(hx, map.player.hex) > 9: hx = map.free_hex_near(map.player.hex, 2)
		var a: Actor = map._add_actor(c, hx, {"id": c["id"], "dyn": true}, 2)
		a.face_hex(map.player.hex)

# ---------------------------------------------------------------- requests
func _on_request(what: String, arg) -> void:
	match what:
		"companion_joined": _joined(String(arg))
		"companion_left": _left(String(arg))

func _joined(id: String) -> void:
	var c := find(id)
	if c.is_empty() or map == null or map.player == null: return
	var a = map.actor_by_id(id)
	if a == null:
		# recruited by a script while not standing on this map: they walk in beside the player. One frame later,
		# so that a script that places them itself comes first.
		await get_tree().process_frame
		if map == null or not is_inside_tree() or map.player == null: return
		c = find(id)
		if c.is_empty(): return
		a = map.actor_by_id(id)
		if a == null: a = map._add_actor(c, map.free_hex_near(map.player.hex, 1), {"id": id}, 2)
	if not is_same(a.c, c):
		# the person who joins is the one standing here: keep their pack, wounds and gear
		for k in ["inv", "eq", "hp", "statuses", "name", "portrait", "sprite"]:
			if a.c.has(k): c[k] = a.c[k]
		c.merge(a.c, false)
		a.c = c
	a.hostile_now = false
	a.aware = false
	a.def.erase("wander")
	if not (c.get("home") is Dictionary) and not is_temp_map(map.id): c["home"] = {"map": map.id, "hex": [a.home.x, a.home.y]}
	_fix_sprite(a)
	a.refresh_bar()

func _left(id: String) -> void:
	var a = map.actor_by_id(id)
	if a == null: return
	a.c.erase("companion")
	a.hostile_now = false
	var r = roster().get(id)
	if stays(r) and String(r.get("map", "")) == map.id and not a.dead:
		var hx := Vector2i(int(r["hex"][0]), int(r["hex"][1]))
		a.speed = 3.4
		var path: Array = map.find_path(a.hex, hx, a)
		if path.is_empty() and a.hex != hx: path = map.find_path(a.hex, hx, a, 2)
		if not map.in_combat: a.walk(path)
		return
	if r is Dictionary and String(r.get("state", "")) == "dead": return      # the body stays where it fell
	_send_off(a)

func _send_off(a: Actor) -> void:
	## The actor is gone from the map at once (nothing can target or block on it); the sprite fades.
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	a.stop()
	if map.in_combat or not is_inside_tree():
		a.queue_free()
		return
	var tw := a.create_tween()
	tw.tween_property(a, "modulate:a", 0.0, 0.9)
	tw.tween_callback(a.queue_free)

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if map == null or map.player == null or map.paused: return
	if map.in_combat: return
	_tick_t += dt
	if _tick_t >= 1.5:
		_tick_t = 0.0
		deeds_tick()
	_growl_t += dt
	if _growl_t >= 1.2:
		_growl_t = 0.0
		_growl()
	_banter_t -= dt
	if _banter_t <= 0.0:
		_banter_t = randf_range(75.0, 150.0)
		banter()

# ---------------------------------------------------------------- following
func follow(a: Actor) -> void:
	## Called by MapView._explore_ai for every companion actor, about three times a second (never in combat).
	if a.dead or map == null or map.player == null or map.player.dead: return
	var c: Dictionary = a.c
	var p: Actor = map.player
	if map.ext.has("daily") and map.ext["daily"].resting(a): return      # sits by the fire or lies in the bedroll
	if _in_way(a):
		_step_aside(a)
		return
	if is_waiting(c): return
	var slot := 0
	for o in map.actors:
		if o == a: break
		if o != p and not o.dead and o.c.get("companion", false) and not is_waiting(o.c): slot += 1
	var keep := 2 + slot
	if p.sneaking: keep += 2                 # somebody who is creeping wants room
	var d := MapView.hex_dist(a.hex, p.hex)
	var id := String(c.get("id", ""))
	if d <= keep or (p.moving and d <= keep + 1):
		_stuck.erase(id)
		if not a.moving and not p.moving and _bad_spot(a.hex): _leave_spot(a)
		return
	if a.moving and a.path.size() > 0 and MapView.hex_dist(a.path[a.path.size() - 1], p.hex) <= keep + 2: return
	a.speed = 6.6 if d > 7 else maxf(4.9, p.speed + 0.4)
	var path: Array = map.find_path(a.hex, _follow_hex(a, keep), a)
	if path.is_empty(): path = map.find_path(a.hex, p.hex, a, keep)
	if path.is_empty():
		# no way through (a door that closed, a crowd): after a few seconds they are simply there again
		_stuck[id] = int(_stuck.get(id, 0)) + 1
		if int(_stuck[id]) >= 12 and d > keep + 2 and not a.moving:
			_stuck.erase(id)
			if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
			a.teleport(map.free_hex_near(p.hex, 1))
		return
	_stuck.erase(id)
	a.walk(path)

func _follow_hex(a: Actor, keep: int) -> Vector2i:
	## A free hex `keep` steps from the player, behind them if possible and never on the way they are walking.
	var p: Actor = map.player
	var back := -MapView.w2s(cos(p.facing * PI / 4.0), sin(p.facing * PI / 4.0)).normalized()
	var pp := MapView.hex_pos(p.hex)
	var best := p.hex
	var bs := -1e9
	var ring: Array = [p.hex]
	var seen := {p.hex: true}
	for i in keep:
		var nxt: Array = []
		for r in ring:
			for n in MapView.neighbors(r):
				if seen.has(n): continue
				seen[n] = true
				if map.is_blocked(n): continue
				nxt.append(n)
				if i < keep - 1: continue
				var o = map.occ.get(n)
				if (o != null and o != a) or p.path.has(n) or _bad_spot(n): continue
				var s := back.dot((MapView.hex_pos(n) - pp).normalized()) * 3.0 - MapView.hex_dist(n, a.hex) * 0.35
				if s > bs:
					bs = s
					best = n
		ring = nxt
	return best

func _in_way(a: Actor) -> bool:
	## True when the companion stands on one of the next steps of the player.
	if a.moving: return false
	var path: Array = map.player.path
	for i in mini(4, path.size()):
		if path[i] == a.hex: return true
	return false

func _bad_spot(hx: Vector2i) -> bool:
	## Doorways and one-tile passages are no place to stand around in.
	var p = map.prop_tile.get(hx)
	if p != null and (p["def"] as Dictionary).has("door"): return true
	var open := 0
	for n in MapView.neighbors(hx):
		if not map.is_blocked(n): open += 1
	return open <= 2

func _step_aside(a: Actor) -> void:
	var p: Actor = map.player
	var best := a.hex
	var bs := -1e9
	for n in MapView.neighbors(a.hex):
		if map.is_blocked(n) or map.occ.has(n) or p.path.has(n): continue
		var s := (0.0 if _bad_spot(n) else 2.0) + MapView.hex_dist(n, p.hex) * 0.2
		if s > bs:
			bs = s
			best = n
	if best == a.hex: return
	a.speed = 6.6
	a.walk([best])

func _leave_spot(a: Actor) -> void:
	## Standing in a doorway or a narrow passage: move on to the nearest proper spot near the player.
	var seen := {a.hex: true}
	var q: Array = [a.hex]
	var from := {}
	var p: Actor = map.player
	while q.size() > 0 and seen.size() < 60:
		var cur: Vector2i = q.pop_front()
		for n in MapView.neighbors(cur):
			if seen.has(n) or map.is_blocked(n) or map.occ.has(n): continue
			seen[n] = true
			from[n] = cur
			if not _bad_spot(n) and MapView.hex_dist(n, p.hex) <= 4:
				var path: Array = [n]
				var k: Vector2i = n
				while from.has(k) and from[k] != a.hex:
					k = from[k]
					path.push_front(k)
				a.speed = 4.9
				a.walk(path)
				return
			q.append(n)

func make_way(target: Vector2i) -> bool:
	## For movement code: asks companions standing between the player and `target` in a narrow place to go ahead.
	## True when somebody moved.
	var moved := false
	for a in party_actors():
		if a.moving or MapView.hex_dist(a.hex, map.player.hex) > 2 or not _bad_spot(a.hex): continue
		if MapView.hex_dist(a.hex, target) >= MapView.hex_dist(map.player.hex, target): continue
		var path: Array = map.find_path(a.hex, target, a, 1)
		if path.is_empty(): continue
		a.speed = 6.6
		a.walk(path)
		moved = true
	return moved

# ---------------------------------------------------------------- Brass: the nose
func _growl() -> void:
	## Guard dog: Brass points out hostiles the party has not met yet, through walls and in the dark.
	for a in party_actors():
		if String(meta(String(a.c.get("id", ""))).get("ability", "")) != "guard_dog": continue
		for o in map.actors:
			if o.dead or not o.hostile_now or o.aware or _growled.has(o.get_instance_id()): continue
			var d := MapView.hex_dist(a.hex, o.hex)
			if d > 18: continue
			_growled[o.get_instance_id()] = true
			a.face_hex(o.hex)
			var dir := compass(MapView.hex_pos(o.hex) - MapView.hex_pos(a.hex))
			a.bark("(growls, facing %s)" % dir)
			Audio.sfx("creature_growl", 0.0, -8.0)
			G.say("%s growls and stares %s: something is out there, about %d paces off." % [a.c.get("name", "The dog"), dir, d], "bad")
			return

static func compass(v: Vector2) -> String:
	if v.length() < 0.01: return "ahead"
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return names[posmod(int(round(atan2(v.y, v.x) / (PI / 4.0))), 8)]

# ---------------------------------------------------------------- talk
func say_line(a: Actor, text: String) -> void:
	## A companion says something: above the head and in the log.
	if a == null or not is_instance_valid(a) or text == "": return
	var t := G.fmt(text)
	a.bark_t = 0.0
	a.bark(t)
	if t.begins_with("("): G.say(t.trim_prefix("(").trim_suffix(")"), "dim")
	else: G.say("%s: \"%s\"" % [a.c.get("name", ""), t], "dim")

func _line(c: Dictionary, pool: Array) -> String:
	## One line of the pool whose condition holds and that was not said lately.
	var ok: Array = []
	for e in pool:
		var t := ""
		if e is String: t = e
		elif e is Dictionary:
			if e.has("map") and String(e["map"]) != map.id: continue
			if e.has("if") and not G.eval(e["if"]): continue
			t = String(e.get("text", ""))
		if t != "": ok.append(t)
	if ok.is_empty(): return ""
	if not (c.get("said") is Array): c["said"] = []
	var said: Array = c["said"]
	var fresh: Array = []
	for o in ok:
		if not said.has(String(o).hash()): fresh.append(o)
	if fresh.is_empty():
		for o in ok: said.erase(String(o).hash())
		fresh = ok
	var pick: String = fresh[randi() % fresh.size()]
	said.append(pick.hash())
	while said.size() > 40: said.pop_front()
	return pick

func speak(a: Actor, key: String, chance := 0.5) -> void:
	## Short remark in a fight ("comp.lines"): only above the head.
	if randf() > chance or a == null or not is_instance_valid(a) or a.dead: return
	var pool = meta(String(a.c.get("id", ""))).get("lines", {}).get(key, [])
	if not (pool is Array) or pool.is_empty(): return
	a.bark(G.fmt(String(pool[randi() % pool.size()])))

func banter() -> bool:
	## One remark, or an exchange between two companions. True when something was said.
	var who := party_actors(true)
	if who.is_empty(): return false
	who.shuffle()
	if who.size() >= 2 and randf() < 0.5 and _pair(who[0], who[1]): return true
	for a in who:
		var t := _line(a.c, meta(String(a.c.get("id", ""))).get("banter", []))
		if t != "":
			say_line(a, t)
			return true
	return false

func _pair(a: Actor, b: Actor) -> bool:
	for pr in [[a, b], [b, a]]:
		var x: Actor = pr[0]
		var y: Actor = pr[1]
		var pool = meta(String(x.c.get("id", ""))).get("pair", {}).get(String(y.c.get("id", "")), [])
		if not (pool is Array) or pool.is_empty(): continue
		var fresh: Array = []
		for e in pool:
			if not (x.c.get("said", []) as Array).has(String(e[0]).hash()): fresh.append(e)
		if fresh.is_empty(): continue
		var ex: Array = fresh[randi() % fresh.size()]
		if not (x.c.get("said") is Array): x.c["said"] = []
		x.c["said"].append(String(ex[0]).hash())
		say_line(x, String(ex[0]))
		_reply(y, String(ex[1]))
		return true
	return false

func _reply(a: Actor, text: String) -> void:
	await get_tree().create_timer(3.4).timeout
	if is_instance_valid(a) and not a.dead and map != null and not map.in_combat: say_line(a, text)

func _enter_lines() -> void:
	## What a companion has to say about a place, once, a moment after arriving.
	await get_tree().create_timer(2.5).timeout
	if map == null or not is_inside_tree(): return
	for a in party_actors(true):
		var c: Dictionary = a.c
		var lines: Dictionary = meta(String(c.get("id", ""))).get("enter", {})
		var txt = lines.get(map.id, lines.get(map.id.trim_prefix("s_")))      # hand-made map, or the generated site of a world location
		if not (txt is String) or not (c.get("seen") is Dictionary) or c["seen"].has("enter_" + map.id): continue
		c["seen"]["enter_" + map.id] = true
		say_line(a, txt)
		return

func _on_quest(qid: String) -> void:
	## Every companion speaks when a Registrar Seal comes into the player's hands.
	if not ["seal_census", "seal_record", "seal_passage"].has(qid) or G.quest(qid) < 100 or map == null: return
	var delay := 1.5
	for a in party_actors(true):
		var c: Dictionary = a.c
		var txt = meta(String(c.get("id", ""))).get("seals", {}).get(qid)
		if not (txt is String) or not (c.get("seen") is Dictionary) or c["seen"].has(qid): continue
		c["seen"][qid] = true
		_say_later(a, txt, delay)
		delay += 4.0

func _say_later(a: Actor, text: String, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(a) and not a.dead: say_line(a, text)

# ---------------------------------------------------------------- loyalty: what the player does
func deeds_tick() -> void:
	## Looks at what changed since the last look: karma, standing with the factions, flags and quests named in
	## "comp.react". Runs every second and a half outside fights and windows.
	if map != null and (map.paused or map.in_combat): return
	if map != null: _mark_peaceful()
	for c in (G.state.get("companions", []) as Array).duplicate():
		if not (c is Dictionary) or not c.get("companion", false): continue
		var id := String(c.get("id", ""))
		var m := meta(id)
		if m.is_empty(): continue
		if not (c.get("seen") is Dictionary): c["seen"] = {}
		var k := G.karma()
		var k0 := int(c.get("k0", k))
		c["k0"] = k
		if k != k0 and here(id):
			var n := clampi(int(round(float(k - k0) * float(m.get("karma", 0.0)))), -8, 8)
			if n != 0: loyalty(id, n, "what you did")
		if not (c.get("rep0") is Dictionary): c["rep0"] = {}
		var fac: Dictionary = m.get("factions", {})
		for f in fac:
			var r := G.rep(f)
			var r0 := int(c["rep0"].get(f, r))
			c["rep0"][f] = r
			if r == r0: continue
			var n := clampi(int(round(float(r - r0) * float(fac[f]) / 10.0)), -6, 6)
			if n != 0: loyalty(id, n, "your dealings with %s" % String(DB.factions.get(f, {}).get("name", f)))
			var op = m.get("opinions", {}).get(f)
			if op is String and not c["seen"].has("op_" + f):
				c["seen"]["op_" + f] = true
				_say_c(c, op)
		for e in m.get("react", []):
			var rid := String(e.get("id", ""))
			if rid == "" or c["seen"].has(rid): continue
			var l := int(c.get("loyalty", 50))
			if e.has("min") and l < int(e["min"]): continue
			if e.has("max") and l > int(e["max"]): continue
			if e.has("if") and not G.eval(e["if"]): continue
			c["seen"][rid] = true
			if e.has("say"): _say_c(c, String(e["say"]))
			if e.has("n"): loyalty(id, int(e["n"]))
			if e.has("do"): G.run(e["do"])
			if e.has("leave"): c["leaving"] = String(e["leave"])
		if c.has("leaving"): _go_for_good(c)

func _say_c(c: Dictionary, text: String) -> void:
	var a = map.actor_by_id(String(c.get("id", ""))) if map != null else null
	if a != null and not a.dead: say_line(a, text)
	else: G.say("%s: \"%s\"" % [c.get("name", ""), G.fmt(text)], "dim")

func _go_for_good(c: Dictionary) -> void:
	var id := String(c.get("id", ""))
	var m := meta(id)
	var how := String(c.get("leaving", "left"))
	c.erase("leaving")
	if m.get("never_leaves", false): return
	G.say(String(m.get("leave_text", "%s has had enough, and goes." % c.get("name", id))), "bad")
	leave(id, how)

# ---------------------------------------------------------------- combat: events
func _fstate(c: Dictionary) -> Dictionary:
	var id := String(c.get("id", ""))
	if not _fights.has(id): _fights[id] = {}
	return _fights[id]

func _on_combat_started() -> void:
	_fights.clear()
	_fought = false
	_peace_kills = 0
	var who := party_actors()
	if not who.is_empty(): speak(who[randi() % who.size()], "start", 0.6)

func _on_hit(att, tgt, res) -> void:
	_fought = true
	if att != null and is_instance_valid(att) and att.c.get("companion", false): _fstate(att.c)["hit"] = true
	if tgt != null and is_instance_valid(tgt) and not tgt.dead and tgt.c.get("companion", false) and res is Dictionary:
		if int(res.get("dmg", 0)) * 4 >= Rules.max_hp(tgt.c): speak(tgt, "hurt", 0.6)      # a blow that took a quarter of their health

func _on_killed(tgt, att) -> void:
	if tgt == null or not is_instance_valid(tgt): return
	if tgt.c.get("companion", false):
		_fstate(tgt.c)["down"] = true
		_after_down.call_deferred(tgt)
		return
	var by_party: bool = att == null or (is_instance_valid(att) and String(att.c.get("team", "")) == "player")
	if by_party and tgt.has_meta("a24_peace") and (tgt.c.get("tags", []) as Array).has("mutant"):
		# somebody changed who meant no harm until this fight: the first death weighs most
		_peace_kills += 1
		deed("mutant_kill", 1.0 if _peace_kills == 1 else 0.2)
	if att != null and is_instance_valid(att) and att.c.get("companion", false):
		speak(att, "kill", 0.35)

func _mark_peaceful() -> void:
	## Remembers who was not an enemy outside a fight (see _on_killed).
	for a in map.actors:
		if a != map.player and not a.dead and not a.hostile_now and not a.c.get("companion", false): a.set_meta("a24_peace", true)

func _after_down(a) -> void:
	## Runs after Combat.kill has finished: with permanent death on, the companion is gone for good.
	if not is_instance_valid(a): return
	var c: Dictionary = a.c
	if not c.get("perma_dead", false) or String(c.get("guest", "")) != "": return
	var id := String(c.get("id", ""))
	c.erase("companion")
	c.erase("wait")
	roster()[id] = {"c": {"name": c.get("name", id), "loyalty": int(c.get("loyalty", 50))}, "state": "dead", "map": map.id, "hex": [a.hex.x, a.hex.y]}
	G.set_flag(id + "_dead")
	# the body stays on this map with everything it carried
	a.id = "body_" + id
	a.def = {"id": a.id, "dyn": true}
	for o in party_actors(): loyalty(String(o.c.get("id", "")), -4, "%s died following you" % c.get("name", id))

func _on_combat_ended() -> void:
	if map == null or map.player == null or map.player.dead: return
	var who := party_actors()
	var gain := 0
	for a in who:
		var c: Dictionary = a.c
		var id := String(c.get("id", ""))
		var st := _fstate(c)
		if _fought and int(c.get("fights", 0)) < 6:
			c["fights"] = int(c.get("fights", 0)) + 1
			loyalty(id, 1, "you fought side by side")
		if st.get("down", false): loyalty(id, -2, "went down in the fight")
		if not _fought or st.get("down", false): continue
		if has_ability(id, "surgeon"):
			var h := maxi(3, Rules.skill(c, "medicine") / 8)
			var any := false
			for pc in G.party():
				if int(pc.get("hp", 0)) <= 0 or Rules.has_flag(pc, "mechanical") or int(pc["hp"]) >= Rules.max_hp(pc): continue
				if pc != G.player and is_waiting(pc) and String(pc["wait"].get("map", "")) != map.id: continue
				pc["hp"] = mini(Rules.max_hp(pc), int(pc["hp"]) + h)
				any = true
			if any:
				G.say("%s sees to the wounds: +%d health for everyone who needs it." % [c.get("name", ""), h], "good")
				speak(a, "after", 1.0)
		if has_ability(id, "pockets"):
			for o in map.actors:
				if o.dead and not o.c.get("comp_picked", false) and (o.c.get("tags", []) as Array).has("human") and o.c.get("team", "") != "player":
					o.c["comp_picked"] = true
					gain += randi_range(1, 3 + int(o.c.get("level", 1)))
			if gain > 0:
				G.add_item(G.player, G.make_item("coin", gain))
				G.say("%s has been through the pockets already: %d tokens, your half." % [c.get("name", ""), gain], "loot")
				gain = 0
	for a in map.actors: a.refresh_bar()
	_fights.clear()
	deeds_tick.call_deferred()
	G.changed.emit()

func _dmg(att, tgt, dmg: int, _res, _w) -> int:
	## Combat.dmg_hooks: loyalty shows in how hard a companion hits; Oren stands in the way of blows.
	if dmg <= 0 or tgt == null or not is_instance_valid(tgt): return dmg
	if att != null and is_instance_valid(att) and att.c.get("companion", false):
		var l := int(att.c.get("loyalty", 50))
		if l >= 75: dmg = int(round(dmg * 1.1))
		elif l < 25: dmg = maxi(1, int(round(dmg * 0.9)))
		if String(att.c.get("id", "")) == "pip" and G.flag("pip_repaired"): dmg = int(round(dmg * 1.2))      # efficient now
	if tgt.c.get("team", "") == "player":
		for o in party_actors(true):
			if o == tgt or String(meta(String(o.c.get("id", ""))).get("ability", "")) != "bulwark": continue
			if MapView.hex_dist(o.hex, tgt.hex) > 1 or float(o.c.get("hp", 0)) < Rules.max_hp(o.c) * 0.35: continue
			var take := int(dmg * 0.35)
			if take <= 0: continue
			dmg -= take
			o.float_text("Shields", Color("ffd24a"))
			map.combat._raw_damage(o, take, "the blow meant for %s" % tgt.c.get("name", "you"), att)
			break
	return dmg

# ---------------------------------------------------------------- combat: the brain
func _hpf(c: Dictionary) -> float:
	return float(c.get("hp", 0)) / float(maxi(1, Rules.max_hp(c)))

func _brain(cb: Combat, a: Actor, tok: int) -> bool:
	## Combat.ai_hooks["companion"]: one turn of a companion. Returns true when the turn was handled.
	var c: Dictionary = a.c
	if a == map.player or not c.get("companion", false): return false
	if cb.enemies_of(a).is_empty(): return true
	var id := String(c.get("id", ""))
	var order := order_of(c)
	var st := _fstate(c)
	st["moved"] = false
	var hpf := _hpf(c)
	var fl := flee_of(c)
	if String(c.get("guest", "")) != "":              # somebody who is only being brought along keeps out of it
		await cb._ai_flee(a, tok)
		return true
	if fl > 0 and hpf * 100.0 < float(fl):
		await _self_heal(cb, a)
		if cb._stale(a, tok): return true
		if _hpf(c) * 100.0 < float(fl):
			if not st.get("fled", false):
				st["fled"] = true
				speak(a, "fall_back", 1.0)
				G.say("%s falls back." % c.get("name", ""), "combat")
			await cb._ai_flee(a, tok)
			return true
	elif hpf < 0.35:
		await _self_heal(cb, a)
		if cb._stale(a, tok): return true
	var abil := String(meta(id).get("ability", ""))
	if order == "support" or abil == "surgeon":
		await _treat(cb, a, tok, 0.6 if order == "support" else 0.3)
		if cb._stale(a, tok): return true
	await _ability(cb, a, tok)
	if cb._stale(a, tok): return true
	cb._ai_rearm(a)
	if order == "ranged" or order == "support": _prefer_ranged(a)
	await _engage(cb, a, tok, order)
	if cb._stale(a, tok): return true
	if int(c.get("ap", 0)) > 0 and order != "aggressive": c["statuses"]["defending"] = 1
	return true

func _best_heal(c: Dictionary, missing: int):
	## The supply in the pack that fits the wound best (no medkit for a scratch). null when there is none.
	var best = null
	var bs := -1e9
	for it in c.get("inv", []):
		var u: Dictionary = DB.item(String(it.get("id", ""))).get("use", {})
		if not u.get("medical", false) or int(u.get("heal", 0)) < 6 or u.has("addict"): continue
		var h := float(u["heal"]) * (1.0 + Rules.skill(c, "medicine") / 200.0)
		var s := -absf(h - float(missing)) - (6.0 if h > float(missing) * 1.6 else 0.0)
		if s > bs:
			bs = s
			best = it
	return best

func _self_heal(cb: Combat, a: Actor) -> bool:
	var c: Dictionary = a.c
	if int(c.get("ap", 0)) < 2 or Rules.has_flag(c, "mechanical"): return false
	var it = _best_heal(c, Rules.max_hp(c) - int(c["hp"]))
	if it == null: return false
	c["ap"] = int(c["ap"]) - 2
	var before := int(c["hp"])
	G.use_item(c, it)
	a.float_text("+%d" % (int(c["hp"]) - before), Color("7dffb0"))
	G.say("%s uses %s." % [c.get("name", ""), DB.item_name(it)], "combat")
	a.refresh_bar()
	cb.changed.emit()
	await get_tree().create_timer(0.4).timeout
	return true

func _treat(cb: Combat, a: Actor, tok: int, below: float) -> void:
	## Treats the party member who needs it most (health share under `below`): walks there, uses a supply from the
	## own pack with the own medicine skill. A surgeon can do it once per fight with bare hands.
	var c: Dictionary = a.c
	var st := _fstate(c)
	for round_i in 2:
		if cb._stale(a, tok) or int(c.get("ap", 0)) < 2: return
		var pat: Actor = null
		for o in map.actors:
			if o.dead or o.c.get("team", "") != "player" or Rules.has_flag(o.c, "mechanical") or _hpf(o.c) >= below: continue
			if pat == null or _hpf(o.c) < _hpf(pat.c): pat = o
		if pat == null: return
		var it = _best_heal(c, Rules.max_hp(pat.c) - int(pat.c["hp"]))
		var bare: bool = String(meta(String(c.get("id", ""))).get("ability", "")) == "surgeon" and not st.get("ability", false)
		if it == null and not bare: return
		if pat != a and MapView.hex_dist(a.hex, pat.hex) > 1:
			var path: Array = map.find_path(a.hex, pat.hex, a, 1)
			if path.is_empty(): return
			var mc := Rules.move_cost(c)
			var steps := mini(path.size(), int(c["ap"]) / mc)
			if steps <= 0: return
			st["moved"] = true
			await cb._ai_move(a, path.slice(0, steps), 5.5)
			if cb._stale(a, tok): return
			if MapView.hex_dist(a.hex, pat.hex) > 1 or pat.dead: return
		if int(c.get("ap", 0)) < 2: return
		c["ap"] = int(c["ap"]) - 2
		var amount := 0
		var what := "bare hands and a field dressing"
		if it != null:
			var u: Dictionary = DB.item(String(it["id"])).get("use", {})
			amount = int(float(u.get("heal", 0)) * (1.0 + Rules.skill(c, "medicine") / 200.0) * (1.0 + Rules.mod(c, "med_pct") / 100.0))
			for s in u.get("cure", []): pat.c["statuses"].erase(s)
			what = String(DB.item(String(it["id"])).get("name", "supplies")).to_lower()
			G.remove_inst(c, it, 1)
		else:
			st["ability"] = true
			amount = 10 + Rules.skill(c, "medicine") / 6
			pat.c["statuses"].erase("bleeding")
		var before := int(pat.c["hp"])
		pat.c["hp"] = mini(Rules.max_hp(pat.c), before + amount)
		a.face_hex(pat.hex)
		pat.float_text("+%d" % (int(pat.c["hp"]) - before), Color("7dffb0"))
		pat.refresh_bar()
		Audio.sfx("heal")
		G.say("%s treats %s with %s: +%d health." % [c.get("name", ""), "the own wounds" if pat == a else pat.c.get("name", ""), what, int(pat.c["hp"]) - before], "good")
		speak(a, "heal", 0.5)
		cb.changed.emit()
		G.changed.emit()
		await get_tree().create_timer(0.45).timeout

func _threat(f: Actor) -> float:
	var w := Rules.weapon(f.c)
	return float(int(f.c.get("level", 1)) * 6 + int(w["dmg"][1])) + (20.0 if f.c.get("boss", false) else 0.0)

func _ability(cb: Combat, a: Actor, tok: int) -> void:
	## Once per fight. "notice" (Pip): an official notice at up to six hexes: a machine waits two turns for
	## confirmation from an office that no longer answers, anybody else gets the lamp in the face (blinded).
	## "trick" (Ada): grit in the eyes of somebody within two hexes.
	var c: Dictionary = a.c
	var st := _fstate(c)
	if st.get("ability", false): return
	var abil := String(meta(String(c.get("id", ""))).get("ability", ""))
	if abil != "notice" and abil != "trick": return
	var cost := 3 if abil == "notice" else 2
	if int(c.get("ap", 0)) < cost: return
	var reach := 6 if abil == "notice" else 2
	var best: Actor = null
	for f in cb.enemies_of(a):
		if MapView.hex_dist(a.hex, f.hex) > reach or not map.los(a.hex, f.hex): continue
		if f.c["statuses"].has("stunned") or f.c["statuses"].has("blind") or f.c["statuses"].has("knockdown"): continue
		if abil == "trick" and Rules.has_flag(f.c, "mechanical"): continue
		if best == null or _threat(f) > _threat(best): best = f
	if best == null: return
	st["ability"] = true
	c["ap"] = int(c["ap"]) - cost
	a.face_hex(best.hex)
	var nm := String(c.get("name", ""))
	var tn := String(best.c.get("name", "the enemy"))
	if abil == "notice":
		Audio.sfx("printer", 0.0, -4.0)
		if Rules.has_flag(best.c, "mechanical"):
			G.status_add(best.c, "stunned", 1 if best.c.get("boss", false) else 2)
			best.float_text("Awaiting confirmation", Color("ffd24a"))
			G.say("%s serves an official notice on %s. It stops, and waits for an office that no longer answers." % [nm, tn], "combat")
		else:
			G.status_add(best.c, "blind", 3)
			best.float_text("Blinded", Color("ffd24a"))
			map.flash_light(best.position + Vector2(0, -50), Color(1.0, 0.95, 0.8), 0.25)
			G.say("%s reads %s a notice of contravention with the inspection lamp at full power. %s cannot see." % [nm, tn, tn], "combat")
	else:
		Audio.sfx("swing")
		G.status_add(best.c, "blind", 3)
		best.float_text("Blinded", Color("ffd24a"))
		G.say("%s throws a handful of grit into the eyes of %s." % [nm, tn], "combat")
	speak(a, "ability", 0.8)
	best.refresh_bar()
	cb.changed.emit()
	await get_tree().create_timer(0.5).timeout

func _usable(c: Dictionary, it) -> bool:
	if not (it is Dictionary) or float(it.get("cond", 100)) <= 0.0: return false
	var d: Dictionary = DB.item(String(it.get("id", "")))
	if not d.has("weapon"): return false
	var am := String(d["weapon"].get("ammo", ""))
	return am == "" or int(it.get("ammo", 0)) > 0 or G.count_item(c, am) > 0

func _prefer_ranged(a: Actor) -> void:
	## KEEP DISTANCE and SUPPORT: the gun in the second slot is drawn when the first is a blade.
	var c: Dictionary = a.c
	if c.get("no_gear", false) or not Rules.weapon(c)["melee"]: return
	var w2 = c.get("eq", {}).get("weapon2")
	if _usable(c, w2) and not Rules.weapon_of(w2)["melee"]:
		G.swap_weapons(c)
		a.rebuild()

func _target(cb: Combat, a: Actor, foes: Array, w: Dictionary, mode: String) -> Actor:
	if foes.is_empty(): return null
	var p: Actor = map.player
	var threat = p.get_meta("last_att") if p.has_meta("last_att") else null
	var guard_dog: bool = String(meta(String(a.c.get("id", ""))).get("ability", "")) == "guard_dog"
	var weak: Actor = null                         # the party member who is worst off
	if guard_dog:
		for o in map.actors:
			if o.dead or o == a or o.c.get("team", "") != "player" or _hpf(o.c) > 0.5: continue
			if weak == null or _hpf(o.c) < _hpf(weak.c): weak = o
	var best: Actor = null
	var bs := -1e9
	for f in foes:
		var d := MapView.hex_dist(a.hex, f.hex)
		var reach: bool = cb.can_attack(a, f) == ""
		var dp := MapView.hex_dist(f.hex, p.hex)
		if mode == "hold" and not reach: continue
		if mode == "defensive" and not reach and dp > LEASH + 2 and d > 3: continue
		var s := -float(d) * 3.0
		if reach: s += 25.0
		s += (1.0 - _hpf(f.c)) * 20.0
		s -= float(Rules.ac(f.c)) * 0.3
		if f.c["statuses"].has("knockdown") or f.c["statuses"].has("stunned"): s += 10.0
		if mode == "defensive" or mode == "support":
			s -= float(dp) * 2.0
			if threat != null and is_instance_valid(threat) and threat == f: s += 18.0
		if mode == "ranged" and reach: s += float(cb.chance(a, f, "torso")) * 0.25
		if weak != null and weak.has_meta("last_att") and weak.get_meta("last_att") == f: s += 30.0
		if s > bs:
			bs = s
			best = f
	return best

func _engage(cb: Combat, a: Actor, tok: int, order: String) -> void:
	var c: Dictionary = a.c
	var abil := String(meta(String(c.get("id", ""))).get("ability", ""))
	var st := _fstate(c)
	var p: Actor = map.player
	var mc := Rules.move_cost(c)
	var skip: Array = []
	var backed := false
	for step in 14:
		if cb._stale(a, tok) or int(c.get("ap", 0)) <= 0: return
		var w := Rules.weapon(c)
		var inst = Rules.weapon_inst(c)
		if inst != null:
			var broken: bool = float(inst.get("cond", 100)) <= 0.0
			var empty: bool = String(w["ammo"]) != "" and int(inst.get("ammo", 0)) <= 0
			if broken or (empty and G.count_item(c, w["ammo"]) <= 0):
				# useless (broken, or the last round is gone): put it away and take what else there is
				c["eq"].erase("weapon")
				c["inv"].append(inst)
				if not st.get("dry", false):
					st["dry"] = true
					G.say("%s: %s." % [c.get("name", ""), "the %s is broken" % w["name"] if broken else "out of ammunition for the %s" % w["name"]], "bad")
				if _usable(c, c["eq"].get("weapon2")):
					c["eq"]["weapon"] = c["eq"]["weapon2"]
					c["eq"].erase("weapon2")
				else:
					cb._ai_rearm(a)
				a.rebuild()
				continue
			if empty:
				if not cb.reload(a): return
				await get_tree().create_timer(0.35).timeout
				continue
		var ranged: bool = not w["melee"]
		var mode := order
		if (mode == "ranged" or mode == "support") and not ranged: mode = "defensive"
		var foes: Array = cb.enemies_of(a)
		for u in skip: foes.erase(u)
		var tgt: Actor = _target(cb, a, foes, w, mode)
		if tgt == null:
			if mode == "defensive" and not p.dead and MapView.hex_dist(a.hex, p.hex) > 3:
				var back: Array = map.find_path(a.hex, p.hex, a, 2)
				var n := mini(back.size(), int(c["ap"]) / mc)
				if n > 0:
					st["moved"] = true
					await cb._ai_move(a, back.slice(0, n), 5.5)
			elif ranged and mode != "hold" and not foes.is_empty() and int(c["ap"]) >= mc:
				await cb._ai_reposition(a, foes[0])
			return
		var d := MapView.hex_dist(a.hex, tgt.hex)
		var cost := cb.attack_cost(a, false)
		var reach: bool = cb.can_attack(a, tgt) == ""
		if reach and int(c["ap"]) >= cost:
			if ranged and d <= 1 and not backed and mode != "hold" and int(c["ap"]) >= cost + mc * 2:
				backed = true
				st["moved"] = true
				await cb._ai_step_away(a, tgt, 2)
				continue
			var part := "torso"
			var steady: bool = abil == "steady" and ranged
			if steady:
				# Elias does not fire at what he cannot see clearly (unless it is on top of him)
				if d > 3 and cb.chance(a, tgt, "torso") < 35:
					if not st.get("held", false):
						st["held"] = true
						speak(a, "no_shot", 1.0)
						G.say("%s holds his fire: no clear shot at %s." % [c.get("name", ""), tgt.c.get("name", "")], "dim")
					skip.append(tgt)
					continue
				if not st.get("moved", false) and int(c["ap"]) >= cb.attack_cost(a, true): part = "head" if cb.chance(a, tgt, "head") >= 45 else "torso"
			elif ranged and int(c["ap"]) >= cost + 1 and Rules.skill(c, w["skill"]) > 70 and randf() < 0.25:
				part = ["legs", "arms", "head"][randi() % 3]
			var ok := false
			if steady and not st.get("moved", false):
				# braced: a marksman who has not taken a step this turn shoots better
				var had: bool = c.has("mods")
				var md: Dictionary = c.get("mods", {})
				var old = md.get("to_hit")
				md["to_hit"] = float(md.get("to_hit", 0.0)) + 15.0
				c["mods"] = md
				ok = await cb.attack(a, tgt, part)
				if old == null: md.erase("to_hit")
				else: md["to_hit"] = old
				if not had and md.is_empty(): c.erase("mods")
			else:
				ok = await cb.attack(a, tgt, part)
			if ok: st["attacks"] = int(st.get("attacks", 0)) + 1
			if cb._stale(a, tok): return
			cb.busy = true
			if not ok: return
			continue
		if reach:
			if ranged and mode != "hold": await cb._ai_reposition(a, tgt)
			return
		if mode == "hold":
			skip.append(tgt)
			continue
		var path: Array = map.find_path(a.hex, tgt.hex, a, 1)
		if path.is_empty():
			skip.append(tgt)
			continue
		var steps := mini(int(c["ap"]) / mc, path.size())
		if mode == "defensive":
			var keep := 0
			for n in range(1, steps + 1):
				if MapView.hex_dist(path[n - 1], p.hex) > LEASH: break
				keep = n
			steps = keep
		if ranged and steps > 0:
			# stop at the first firing position; a little further only for cover that still leaves a shot
			var first := -1
			var covered := -1
			for n in range(1, steps + 1):
				var hx: Vector2i = path[n - 1]
				if MapView.hex_dist(hx, tgt.hex) > int(w["range"]) or not map.los(hx, tgt.hex): continue
				if first < 0: first = n
				if n > first + 2: break
				if map.cover_between(tgt.hex, hx) > 0 and int(c["ap"]) - n * mc >= cost:
					covered = n
					break
			if covered > 0: steps = covered
			elif first > 0: steps = first
		if steps <= 0:
			skip.append(tgt)
			continue
		st["moved"] = true
		var walked: int = await cb._ai_move(a, path.slice(0, steps), 5.5)
		if walked <= 0: skip.append(tgt)
