extends RefCounted
## Quest system (A28). Static functions only; load by path: preload("res://scripts/systems/quests.gd").
##
## What it adds on top of G.quest_set / G.state["quests"]:
##   * a tracked quest with a current objective for the HUD (inner class Tracker),
##   * counters (kill, collect, visit, flag), automatic follow-up stages, deadlines in game time and failure,
##   * markers for quest givers and targets on the local map (scripts/world/ext/questmarks.gd) and on the world map,
##   * the job board: generated jobs (bounty, delivery, fetch, clear a place, find a person) from the templates in
##     data/quests/jobs.json, using real locations of the world, paid by danger (window scripts/ui/windows/jobs.gd),
##   * a reward helper, and the world-state flags the epilogues read (wiped out camps, towns, headquarters, dead companions).
##
## Optional keys this module reads in data/quests/*.json (all additive, old quests work without them):
##   quest:  "avail": condition (the giver shows a marker only while it holds), "loc": location id (world map marker),
##           "pay": what was promised, for the journal ("180 tokens and the rifle"; without it the endings are looked through)
##   stage:  "obj": short objective for the HUD (without it the last telling sentence of the log is used)
##           "count": [{"kill": tpl | "tag:x" | "team:x" | "*" | [..], "n": 5, "at"?: location or map id, "text"?: label}
##                     | {"collect": item id, "n": 3} | {"visit": location or map id} | {"flag": number flag, "n": 3}
##                     | {"if": condition, "text": label}]
##           "next": stage set by itself when every counter is complete
##           "hours": game hours allowed for this stage, "late": stage set when they run out (without "late": the quest fails)
##           "mark": [{"actor": id} | {"name": actor name} | {"prop": id} | {"map": id, "x": n, "y": n} | {"to": map id}],
##                   each with optional "as": "target" | "ready" and "on": map id (the marker only shows on that map)
##           "loc": location id for the world map marker of this stage
## State: counters, deadlines and the stage they belong to live in the quest entry itself (G.state["quests"][id]:
## cnt, deadline, late, st_seen); everything else in G.state["questsys"] {tracked, boards, jobs, wiped, done, failed}.

const Travel = preload("res://scripts/systems/travel.gd")
const SITES := "res://scripts/systems/sites.gd"
const PERIOD_DAYS := 3                 # a board gets new notices every three days
const PARCEL := "job_parcel"
const KEEPSAKE := "job_keepsake"
const HINT_WORDS := [" should ", " must ", " need ", " needs ", " have to ", " has to ", " wants ", " want ", " could ", " waiting", " ask ",
	" find ", " bring ", " return ", " go back", " search ", " look for", " talk to", " speak to"]
const NO_TEAM := ["", "player", "neutral"]
const WILD_TEAMS := ["beasts", "hostile", "hollows", "machines"]
const REWARD_COIN := [0, 40, 80, 140, 220, 320]
const REWARD_XP := [0, 60, 120, 200, 300, 450]
const KIND_NAME := {"bounty": "BOUNTY", "delivery": "DELIVERY", "fetch": "WANTED GOODS", "clear": "CLEARANCE", "find": "MISSING PERSON"}
## Boards where nobody posts work. "unless": condition that opens the board again.
const CLOSED_BOARDS := {"eisenheim": {"unless": "flag('eisenheim_woken')", "text": "Nothing new has been pinned up. There is nobody left in Eisenheim to post work, or to pay for it."}}
## Epilogue flags (docs/STORY.md section 12, data/endings.json) set by the wipe-out rule in on_kill():
## a place whose people were all killed. "drop": the friendly outcome that is no longer true then.
const SITE_FLAGS := {
	"rustpit": {"flag": "rustpit_cleared", "drop": "rustpit_allied", "say": "Rustpit is quiet. Nobody is left to take the toll."},
	"bonefield": {"flag": "bonefield_cleared", "drop": "bonefield_peace", "say": "The fires of the Bonefield burn on with nobody beside them."},
	"kreuzweg": {"flag": "kreuzweg_burned", "drop": "", "say": "Kreuzweg is silent. Four roads still meet here. Nothing else does."}}
## A faction whose headquarters was wiped out: "destroyed_<faction>".
const FACTION_FLAGS := ["destroyed_directorate", "destroyed_free_cities", "destroyed_children_of_ash", "destroyed_archive", "destroyed_scrap_kings", "destroyed_roots"]
## A companion who died for good (setting "permadeath_companions"): "<companion id>_dead".
const COMPANION_FLAGS := ["mara_voss_dead", "elias_reed_dead", "pip_dead", "oren_dead", "brass_dead", "ada_flint_dead"]

static var _busy := false
static var _enter_cache := {}          # location id -> bool (can it be entered)
static var _gen_cache := {}            # "board:period" -> offers
static var _defs_jobs = null           # the questsys.jobs dictionary whose job definitions are registered in DB.quests

# ================================================================= state
static func sys() -> Dictionary:
	var s = G.state.get("questsys")
	if not (s is Dictionary):
		s = {}
		G.state["questsys"] = s
	if not (s.get("tracked") is String): s["tracked"] = ""
	for k in ["boards", "jobs", "wiped"]:
		if not (s.get(k) is Dictionary): s[k] = {}
	for k in ["done", "failed"]:
		if not s.has(k): s[k] = 0
	return s

static func entry(id: String) -> Dictionary:
	var q = G.state["quests"].get(id)
	return q if q is Dictionary else {}

static func status(id: String) -> String:
	## "" (not started), "active", "done", "failed"
	var e := entry(id)
	if e.is_empty() or int(e.get("stage", 0)) <= 0: return ""
	if e.get("failed", false): return "failed"
	if e.get("done", false): return "done"
	return "active"

static func is_active(id: String) -> bool:
	return status(id) == "active"

static func quest_def(id: String) -> Dictionary:
	var d = DB.quests.get(id)
	return d if d is Dictionary else {}

static func stage_def(id: String) -> Dictionary:
	var sd = quest_def(id).get("stages", {}).get(str(G.quest(id)))
	return sd if sd is Dictionary else {}

static func quest_name(id: String) -> String:
	return G.fmt(String(quest_def(id).get("name", id.capitalize())))

static func truthy(v) -> bool:
	if v is bool: return v
	if v is int or v is float: return v != 0
	return v != null

static func forget() -> void:
	## Drops everything this module remembers outside the game state (tests, data changed at run time).
	_enter_cache.clear()
	_gen_cache.clear()
	_defs_jobs = null

# ================================================================= objectives
static func brief(text: String, limit := 150) -> String:
	## One sentence of a journal entry that says what to do next: the last one with a telling word in it, else the last.
	text = text.strip_edges()
	if text == "": return ""
	var parts: Array = []
	var cur := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		cur += ch
		if (ch == "." or ch == "?" or ch == "!") and (i + 1 >= n or text[i + 1] == " "):
			var w := cur.strip_edges()
			var lw := w.get_slice(" ", w.get_slice_count(" ") - 1)
			if ch == "." and i + 1 < n and lw.length() <= 3 and lw.left(1) != lw.left(1).to_lower(): continue      # "Dr.", "Lt.", "No."
			if w.length() < 12 and i + 1 < n: continue                                                         # too short to stand alone
			parts.append(w)
			cur = ""
	if cur.strip_edges() != "": parts.append(cur.strip_edges())
	if parts.is_empty(): return ""
	var pick: String = parts[parts.size() - 1]
	for i in range(parts.size() - 1, -1, -1):
		var low := " " + String(parts[i]).to_lower()
		var hit := false
		for hw in HINT_WORDS:
			if low.find(hw) >= 0: hit = true
		if hit:
			pick = parts[i]
			break
	if pick.length() > limit:
		pick = pick.left(limit - 3)
		var sp := pick.rfind(" ")
		if sp > limit / 2: pick = pick.left(sp)
		pick += "..."
	return pick

static func objective(id: String) -> String:
	## The current objective of an active quest, short enough for the HUD.
	if not is_active(id): return ""
	var sd := stage_def(id)
	var t := String(sd.get("obj", ""))
	if t == "":
		var lg: Array = entry(id).get("log", [])
		t = brief(String(lg[lg.size() - 1].get("text", "")) if lg.size() > 0 else String(sd.get("log", "")))
	return G.fmt(t)

static func counters(id: String) -> Array:
	## Counters of the current stage: [{key, kind, text, have, need, done}]. need 0 = open count (never complete by itself).
	var out: Array = []
	var e := entry(id)
	if e.is_empty(): return out
	var cl = stage_def(id).get("count", [])
	if cl is Dictionary: cl = [cl]
	if not (cl is Array): return out
	if not (e.get("cnt") is Dictionary): e["cnt"] = {}
	var cnt: Dictionary = e["cnt"]
	var i := -1
	for c in cl:
		i += 1
		if not (c is Dictionary): continue
		var key := String(c.get("id", str(i)))
		var need := maxi(0, int(c.get("n", 1)))
		var have := 0
		var kind := ""
		var label := String(c.get("text", ""))
		if c.has("kill"):
			kind = "kill"
			have = int(cnt.get(key, 0))
			if label == "": label = "%s killed" % _kill_label(c["kill"])
		elif c.has("collect"):
			kind = "collect"
			have = G.count_item(G.player, String(c["collect"]))
			if label == "": label = String(DB.item(String(c["collect"])).get("name", c["collect"]))
		elif c.has("visit"):
			kind = "visit"
			need = 1
			if at(String(c["visit"])): cnt[key] = 1
			have = int(cnt.get(key, 0))
			if label == "": label = "Reach %s" % place_name(String(c["visit"]))
		elif c.has("flag"):
			kind = "flag"
			have = int(G.num(String(c["flag"])))
			if label == "": label = String(c["flag"]).replace("_", " ").capitalize()
		elif c.has("if"):
			kind = "if"
			need = 1
			have = 1 if truthy(G.eval(c["if"])) else 0
			if label == "": label = "Condition"
		else:
			continue
		out.append({"key": key, "kind": kind, "text": G.fmt(label), "have": have if need == 0 else mini(have, need), "need": need, "done": need > 0 and have >= need})
	return out

static func _kill_label(spec) -> String:
	if spec is Array: return _kill_label(spec[0]) if spec.size() > 0 else "Enemies"
	var s := String(spec)
	if s == "*": return "Hostiles"
	if s.begins_with("tag:"): return plural(s.substr(4)).capitalize()
	if s.begins_with("team:"): return String(DB.factions.get(s.substr(5), {}).get("name", s.substr(5).capitalize()))
	return plural(String(DB.actors.get(s, {}).get("name", s.replace("_", " ")))).capitalize()

static func plural(name: String) -> String:
	var s := name.strip_edges().to_lower()
	if s == "": return s
	if s.ends_with("s") or s.ends_with("x") or s.ends_with("ch") or s.ends_with("sh"): return s + "es"
	if s.ends_with("y") and s.length() > 1 and not "aeiou".contains(s[s.length() - 2]): return s.left(s.length() - 1) + "ies"
	if s.ends_with("man"): return s.left(s.length() - 3) + "men"
	return s + "s"

static func count_of(id: String, key := "") -> int:
	## Script query G.quest_count(): the count of one counter of the current stage (the first one when key is "").
	for c in counters(id):
		if key == "" or c["key"] == key: return int(c["have"])
	return 0

static func minutes_left(id: String) -> int:
	## Game minutes until the deadline of the current stage; -1 when there is none.
	var e := entry(id)
	if not is_active(id) or not e.has("deadline"): return -1
	return maxi(0, int(e["deadline"]) - int(G.state["time"]))

static func left_text(minutes: int) -> String:
	if minutes < 0: return ""
	if minutes == 0: return "Out of time"
	if minutes >= 2880: return "%d days %d h left" % [minutes / 1440, (minutes % 1440) / 60]
	if minutes >= 120: return "%d h left" % (minutes / 60)
	if minutes >= 60: return "1 h %d min left" % (minutes - 60)
	return "%d min left" % minutes

static func summary(id: String) -> Dictionary:
	## Everything the HUD and the journal show for one quest: {id, name, text, counts: [..], left (minutes or -1), status}.
	return {"id": id, "name": quest_name(id), "text": objective(id), "counts": counters(id) if is_active(id) else [], "left": minutes_left(id), "status": status(id)}

# ================================================================= tracking
static func tracked() -> String:
	var s := sys()
	var id := String(s["tracked"])
	if id != "" and not is_active(id):
		id = ""
		s["tracked"] = ""
	return id

static func track(id: String) -> void:
	## Makes `id` the quest shown on the HUD; "" (or a quest that is not active) shows none.
	var s := sys()
	var want := id if is_active(id) else ""
	if String(s["tracked"]) == want: return
	s["tracked"] = want
	G.changed.emit()

static func latest_active(skip := "") -> String:
	var best := ""
	var bt := -1
	for id in G.state["quests"]:
		if id == skip or not is_active(id): continue
		var lg: Array = entry(id).get("log", [])
		var t := int(lg[lg.size() - 1].get("t", 0)) if lg.size() > 0 else 0
		if t > bt or (t == bt and String(quest_def(id).get("cat", "")) == "main"):
			bt = t
			best = id
	return best

# ================================================================= events
static func on_quest_changed(id: String) -> void:
	## Connected to G.quest_changed (see G._quest_boot).
	sync_defs()
	var e := entry(id)
	if e.is_empty(): return
	var s := sys()
	var fresh := int(e.get("st_seen", 0)) <= 0
	if int(e.get("st_seen", -1)) != int(e.get("stage", 0)): _stage_entered(id, e)
	if status(id) == "active":
		if fresh and (String(s["tracked"]) == "" or not is_active(String(s["tracked"]))): s["tracked"] = id
	else:
		e.erase("deadline")
		if String(s["tracked"]) == id: s["tracked"] = latest_active(id)
		if s["jobs"].has(id): _job_closed(id, s["jobs"][id], status(id))

static func _stage_entered(id: String, e: Dictionary) -> void:
	e["st_seen"] = int(e.get("stage", 0))
	e["cnt"] = {}
	var sd := stage_def(id)
	if sd.has("hours") and status(id) == "active":
		e["deadline"] = int(G.state["time"]) + int(round(float(sd["hours"]) * 60.0))
		e["late"] = int(sd.get("late", 0))
	else:
		e.erase("deadline")
		e.erase("late")

static func tick(_minutes := 0) -> void:
	## Connected to G.time_passed.
	update()

static func update() -> void:
	## Checks deadlines and counters of every active quest and the running jobs. Cheap; called on every time step,
	## after every kill, on entering a map and twice a second by the HUD tracker.
	if _busy or G.state.get("player", {}).is_empty(): return
	_busy = true
	sync_defs()
	var now := int(G.state["time"])
	for id in G.state["quests"].keys():
		var e := entry(id)
		if e.is_empty() or e.get("done", false) or e.get("failed", false) or int(e.get("stage", 0)) <= 0: continue
		if int(e.get("st_seen", -1)) != int(e["stage"]): _stage_entered(id, e)
		if e.has("deadline") and now > int(e["deadline"]):
			var late := int(e.get("late", 0))
			e.erase("deadline")
			if late > int(e["stage"]) and quest_def(id).get("stages", {}).has(str(late)): G.quest_set(id, late)
			else: fail(id, "I ran out of time.")
			continue
		var sd := stage_def(id)
		if sd.has("count") and sd.has("next"):
			var cs := counters(id)
			var all := not cs.is_empty()
			for c in cs:
				if not c["done"]: all = false
			if all: G.quest_set(id, int(sd["next"]))
	_jobs_update()
	_busy = false

static func fail(id: String, text := "") -> void:
	## Script effect G.quest_fail(): ends an active quest as failed without needing a "failed" stage in the data.
	if not is_active(id): return
	var e := entry(id)
	e["failed"] = true
	e.erase("deadline")
	if text != "": e["log"].append({"t": int(G.state["time"]), "text": G.fmt(text)})
	G.say("Quest failed: %s" % quest_name(id), "bad")
	G.quest_changed.emit(id)
	G.changed.emit()

static func set_deadline(id: String, hours: float, late_stage := 0) -> void:
	## Script effect G.quest_deadline(): the current stage of `id` must be left within `hours` game hours
	## (then `late_stage` is set, or the quest fails). hours <= 0 removes the deadline.
	if not is_active(id): return
	var e := entry(id)
	if hours <= 0.0:
		e.erase("deadline")
		e.erase("late")
	else:
		e["deadline"] = int(G.state["time"]) + int(round(hours * 60.0))
		e["late"] = late_stage
	G.changed.emit()

static func on_enter_map(map) -> void:
	## Called by the map extension when a map was built.
	sync_defs()
	if map == null: return
	_jobs_on_enter(map)
	update()

static func on_kill(tgt, att, map) -> void:
	## Called by the map extension for Combat.killed(tgt, att).
	if tgt == null or map == null or tgt == map.player: return
	var tc: Dictionary = tgt.c
	var jq := String(tc.get("job", ""))
	if jq != "" and is_active(jq) and G.quest(jq) == 10:       # the missing person of a board job
		fail(jq, "%s is dead. Nobody pays for that news." % String(tc.get("name", "The one I was sent to find")))
	if tc.get("companion", false) or String(tc.get("team", "")) == "player":
		# a companion who dies for good: the epilogue reads "<id>_dead"
		if G.settings.get("permadeath_companions", false):
			var cf := "%s_dead" % String(tc.get("id", tgt.id))
			if COMPANION_FLAGS.has(cf): G.set_flag(cf)
		return
	var by_party: bool = att == null and map.in_combat
	if att != null and is_instance_valid(att):
		by_party = String(att.c.get("team", "")) == "player" or att.c.get("companion", false)
	var mid := String(map.id)
	var loc := loc_of_map(mid)
	if by_party:
		for id in G.state["quests"].keys():
			if not is_active(id): continue
			var cl = stage_def(id).get("count", [])
			if cl is Dictionary: cl = [cl]
			if not (cl is Array): continue
			var e := entry(id)
			if not (e.get("cnt") is Dictionary): e["cnt"] = {}
			var i := -1
			for c in cl:
				i += 1
				if not (c is Dictionary) or not c.has("kill") or not kill_matches(c["kill"], tc): continue
				var where_ok: bool = not c.has("at") or String(c["at"]) == mid or (loc != "" and String(c["at"]) == loc)
				if not where_ok or (c.has("at") and String(c["kill"]) == "*" and roams(String(tc.get("id", "")))): continue
				var key := String(c.get("id", str(i)))
				var need := int(c.get("n", 1))
				var have := int(e["cnt"].get(key, 0))
				if need > 0 and have >= need: continue
				e["cnt"][key] = have + 1
				var label := String(c.get("text", "%s killed" % _kill_label(c["kill"])))
				G.say("%s: %s %s" % [quest_name(id), G.fmt(label), ("%d/%d" % [have + 1, need]) if need > 0 else str(have + 1)], "quest")
		_jobs_on_kill(tc, loc, map)
	_wipe_check(tc, loc, map)
	update()

static func kill_matches(spec, tc: Dictionary) -> bool:
	if spec is Array:
		for s in spec:
			if kill_matches(s, tc): return true
		return false
	var s := String(spec)
	if s == "*": return not NO_TEAM.has(String(tc.get("team", "neutral")))
	if s.begins_with("tag:"): return (tc.get("tags", []) as Array).has(s.substr(4))
	if s.begins_with("team:"): return String(tc.get("team", "")) == s.substr(5)
	return String(tc.get("tpl", "")) == s or String(tc.get("id", "")) == s

static func roams(aid: String) -> bool:
	## Somebody out in the wide land around a place (scripts/systems/outland.gd), who does not belong to the place itself:
	## not counted when a place is to be cleared, nor when the question is whether its people are all dead.
	return aid.begins_with("ola")

static func _wipe_check(tc: Dictionary, loc: String, map) -> void:
	## A place whose people were all killed: remembered in questsys.wiped, and told to the epilogues.
	var team := String(tc.get("team", "neutral"))
	if loc == "" or NO_TEAM.has(team) or WILD_TEAMS.has(team) or roams(String(tc.get("id", ""))): return
	var s := sys()
	if s["wiped"].has(loc): return
	var total := 0
	var others := {}
	for a in map.actors:
		if a == map.player or a.c.get("companion", false) or roams(a.id): continue
		var t := String(a.c.get("team", "neutral"))
		if t != team:
			if not NO_TEAM.has(t) and not WILD_TEAMS.has(t): others[t] = int(others.get(t, 0)) + 1
			continue
		total += 1
		if not a.dead: return
	if total < 4: return
	for t in others:
		if int(others[t]) > total: return          # guests, a patrol, a caravan: not the people the place belongs to
	s["wiped"][loc] = team
	var sf: Dictionary = SITE_FLAGS.get(loc, {})
	if not sf.is_empty():
		G.set_flag(String(sf["flag"]))
		if loc == "bonefield": G.set_flag("mutants_purged")      # A38 fix: the epilogue flag was read but set nowhere; the Ashborn camp is the mutated community of the Basin
		if String(sf.get("drop", "")) != "" and truthy(G.flag(String(sf["drop"]))): G.set_flag(String(sf["drop"]), false)
		G.say(String(sf.get("say", "")), "quest")
	var lf := String(DB.locations.get(loc, {}).get("faction", ""))
	for f in DB.factions:
		var fd = DB.factions[f]
		if not (fd is Dictionary) or String(fd.get("hq", "")) != loc: continue
		if team != String(f) and lf != String(f): continue
		var ff := "destroyed_%s" % String(f)
		if FACTION_FLAGS.has(ff) and not truthy(G.flag(ff)):
			G.set_flag(ff)
			G.say("%s will not recover from this." % String(fd.get("name", f)), "quest")

# ================================================================= rewards
static func reward(tier: int, faction := "", item := "", mult := 1.0) -> Dictionary:
	## Script effect G.reward(tier, faction, item): the standard pay for a finished piece of work of difficulty 1..5
	## (tokens and XP from one table for the whole game), optional standing with a faction and one item.
	tier = clampi(tier, 1, 5)
	var coin := int(round(REWARD_COIN[tier] * mult))
	var xpv := int(round(REWARD_XP[tier] * mult))
	if coin > 0:
		G.give("coin", coin, true)
		G.say("You are paid %d tokens." % coin, "loot")
	if item != "" and DB.items.has(item): G.give(item, 1)
	if xpv > 0: G.add_xp(xpv)
	if faction != "" and DB.factions.has(faction): G.rep_add(faction, 2 + tier)
	return {"coin": coin, "xp": xpv}

static func _coins(does) -> int:
	## Tokens a list of effects hands over ("give('coin', 80)").
	var n := 0
	for fx in (does if does is Array else []):
		var t := String(fx).strip_edges()
		if t.begins_with("give('coin',"): n += int(t.get_slice(",", 1))
	return n

static func pay_text(id: String) -> String:
	## What the journal says about the pay: of a job the sum on the notice, of a finished quest what was handed over, of an
	## open one what was promised. "" when nothing is known: a quest without a price says nothing about it.
	var job := job_of(id)
	var qd := quest_def(id)
	if not job.is_empty(): return "%d tokens, %d XP" % [hand_in_pay(id), int(job.get("xp", 0))]
	var st := status(id)
	if st == "done":
		var sd := stage_def(id)
		var got: Array = []
		var c := _coins(sd.get("do"))
		if c > 0: got.append("%d tokens" % c)
		if int(sd.get("xp", 0)) > 0: got.append("%d XP" % int(sd["xp"]))
		return ", ".join(got)
	if st == "failed": return ""
	if String(qd.get("pay", "")) != "": return G.fmt(String(qd["pay"]))
	var least := 0
	var most := 0
	for sk in qd.get("stages", {}):
		var sd2 = qd["stages"][sk]
		if not (sd2 is Dictionary) or not sd2.get("done", false): continue
		var c2 := _coins(sd2.get("do"))
		if c2 > 0: least = c2 if least == 0 else mini(least, c2)
		most = maxi(most, c2)
	if most == 0: return ""
	return ("%d tokens" % most if least == most else "%d to %d tokens" % [least, most]) + ", depending on how it ends"

static func place_text(loc_id: String) -> String:
	## "Zeche Morgenstern, 118 km to the north-east": from where the party stands on the world map.
	var out := place_name(loc_id)
	var loc = DB.locations.get(loc_id)
	if not (loc is Dictionary) or not loc.has("x"): return out
	if where() == loc_id: return out + ", you are here"
	var from := Vector2(float(G.state["world"].get("x", 0.0)), float(G.state["world"].get("y", 0.0)))
	var here = DB.locations.get(where())
	if here is Dictionary and here.has("x"): from = Travel.loc_pos(here)
	if from == Vector2.ZERO: return out
	var to: Vector2 = Travel.loc_pos(loc)
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return "%s, %d km to the %s" % [out, int(round(Travel.km(from, to))), names[wrapi(int(round((to - from).angle() / (PI / 4.0))), 0, 8)]]

static func can_show(loc_id: String) -> bool:
	## Can the world map be opened at this place: it is on the map and the party knows of it.
	var loc = DB.locations.get(loc_id)
	return loc is Dictionary and loc.has("x") and (loc.get("known", false) or G.state["world"].get("known", {}).get(loc_id, false))

static func standing() -> Dictionary:
	## How the people who post work think of the player: {title, mult, done, failed}.
	var s := sys()
	var score := int(s["done"]) - 2 * int(s["failed"])
	var title := "Unknown"
	var mult := 1.0
	if score < 0:
		title = "Unreliable"; mult = 0.9
	elif score >= 15:
		title = "First call"; mult = 1.15
	elif score >= 8:
		title = "Trusted"; mult = 1.1
	elif score >= 3:
		title = "Reliable"; mult = 1.05
	return {"title": title, "mult": mult, "done": int(s["done"]), "failed": int(s["failed"])}

# ================================================================= places
static func map_def(map_id: String) -> Dictionary:
	if map_id == "": return {}
	var st = G.state["maps"].get(map_id)
	if st is Dictionary and st.get("def") is Dictionary: return st["def"]
	return DB.map(map_id) if DB.has_map(map_id) else {}

static func loc_of_map(map_id: String) -> String:
	## The world location a map belongs to ("" for wilderness and unknown maps).
	if map_id == "": return ""
	if DB.locations.has(map_id): return map_id
	for id in DB.locations:
		var loc = DB.locations[id]
		if loc is Dictionary and String(loc.get("map", "")) == map_id: return id
	var st = G.state["maps"].get(map_id)
	if st is Dictionary and st.get("def") is Dictionary:
		for k in ["loc", "location", "site", "loc_id"]:
			var v = st["def"].get(k)
			if v is String and DB.locations.has(v): return v
	# generated levels of a location: "<location>_<something>" or "<prefix>_<location>_<something>"
	var best := ""
	for id in DB.locations:
		var sid := String(id)
		if sid.length() <= best.length(): continue
		if map_id.begins_with(sid + "_") or map_id.begins_with(sid + ":") or map_id.find("_" + sid + "_") >= 0 or map_id.ends_with("_" + sid): best = sid
	return best

static func where() -> String:
	## The location the party is at now: inside one of its maps, or standing on it on the world map. "" in open country.
	var w: Dictionary = G.state["world"]
	if w.get("away", false):
		var p := Vector2(float(w.get("x", 0.0)), float(w.get("y", 0.0)))
		for id in DB.locations:
			var loc = DB.locations[id]
			if loc is Dictionary and loc.has("x") and p.distance_to(Travel.loc_pos(loc)) <= Travel.ARRIVE_PX: return id
		return ""
	return loc_of_map(String(G.state.get("map", "")))

static func at(target: String) -> bool:
	if target == "": return false
	if not G.state["world"].get("away", false) and String(G.state.get("map", "")) == target: return true
	return where() == target

static func place_name(id: String) -> String:
	var loc = DB.locations.get(id)
	if loc is Dictionary: return String(loc.get("name", id))
	return String(map_def(id).get("name", id.replace("_", " ").capitalize()))

static func place_pos(id: String) -> Vector2:
	var loc = DB.locations.get(id)
	if loc is Dictionary and loc.has("x"): return Travel.loc_pos(loc)
	return Vector2(float(G.state["world"].get("x", 0.0)), float(G.state["world"].get("y", 0.0)))

static func can_enter(loc_id: String) -> bool:
	## Can the player walk into this location today? A hand-made map, a stored generated one, or a map from Sites.prepare().
	if _enter_cache.has(loc_id): return _enter_cache[loc_id]
	var r := _probe_enter(loc_id)
	_enter_cache[loc_id] = r
	return r

static func _probe_enter(loc_id: String) -> bool:
	var loc = DB.locations.get(loc_id)
	if not (loc is Dictionary): return false
	var mid := String(loc.get("map", ""))
	if mid != "" and (DB.has_map(mid) or (G.state["maps"].get(mid) is Dictionary and G.state["maps"][mid].has("def"))): return true
	if DB.has_map(loc_id): return true
	if not ResourceLoader.exists(SITES): return false
	var sites = load(SITES)
	if sites == null: return false
	var names := {}
	for md in sites.get_script_method_list(): names[String(md.get("name", ""))] = true
	for probe in ["can_enter", "can_prepare", "enterable"]:      # a cheap answer, if the site system offers one
		if names.has(probe): return truthy(sites.call(probe, loc_id))
	if not names.has("prepare"): return false
	# prepare() generates the map and stores it; maps that only this question created are dropped again
	# (the generator is deterministic per location, the real visit builds the same map)
	var before := {}
	for k in G.state["maps"]: before[k] = true
	var r = sites.call("prepare", loc_id)
	for k in G.state["maps"].keys():
		if not before.has(k) and not G.state["maps"][k].get("visited", false): G.state["maps"].erase(k)
	return r is String and r != ""

static func site_levels(loc_id: String) -> int:
	## Underground levels of a generated place (0 = the place is one map). Clearance jobs only take one-map places,
	## so "cleared" means what it says.
	var loc = DB.locations.get(loc_id)
	if not (loc is Dictionary): return 0
	var mid := String(loc.get("map", ""))
	if (mid != "" and DB.has_map(mid)) or DB.has_map(loc_id): return 0
	if not ResourceLoader.exists(SITES): return 0
	var sites = load(SITES)
	if sites == null: return 0
	for md in sites.get_script_method_list():
		if String(md.get("name", "")) == "levels": return int(sites.call("levels", loc_id))
	return 0

static func nearby(board: String, types: Array, max_km: float) -> Array:
	## [[location id, km]] of the given types around a board, nearest first. Hidden places and the board itself are left out.
	var bp := place_pos(board)
	var out: Array = []
	for id in DB.locations:
		var loc = DB.locations[id]
		if id == board or not (loc is Dictionary) or not loc.has("x") or loc.get("hidden", false): continue
		if not types.has(String(loc.get("type", ""))): continue
		var km := Travel.km(bp, Travel.loc_pos(loc))
		if km <= max_km and km > 1.0: out.append([id, km])
	out.sort_custom(func(a, b): return a[1] < b[1] if a[1] != b[1] else String(a[0]) < String(b[0]))
	return out

# ================================================================= markers
static func target_loc(id: String) -> String:
	var l := String(stage_def(id).get("loc", ""))
	return l if l != "" else String(quest_def(id).get("loc", ""))

static func world_marks() -> Array:
	## Quest targets for the world map: [{loc, quest, name, text, tracked}], one per location (the tracked quest wins).
	var by := {}
	var tr := tracked()
	for id in G.state["quests"]:
		if not is_active(id): continue
		var l := target_loc(id)
		if l == "" or not (DB.locations.get(l) is Dictionary) or not DB.locations[l].has("x"): continue
		if by.has(l) and not id == tr: continue
		by[l] = {"loc": l, "quest": id, "name": quest_name(id), "text": objective(id), "tracked": id == tr}
	return by.values()

static func world_mark_at(loc: String) -> Dictionary:
	for m in world_marks():
		if m["loc"] == loc: return m
	return {}

static func is_board(pd: Dictionary) -> bool:
	## A map prop that opens the job board.
	var u = pd.get("use", [])
	if u is String: u = [u]
	if u is Array:
		for x in u:
			if String(x).replace(" ", "").replace("\"", "'").find("window('jobs')") >= 0: return true
	return false

static func map_marks(map) -> Array:
	## Markers for the current map: [{kind: "offer" | "target" | "ready", quest, tracked, actor?, prop?, tile?}].
	var out: Array = []
	if map == null or map.player == null: return out
	var tr := tracked()
	var mid := String(map.id)
	for id in DB.quests:
		var qd = DB.quests[id]
		if not (qd is Dictionary) or qd.get("template", false): continue
		var st := status(id)
		if st == "":
			var giver := String(qd.get("giver", ""))
			if giver == "" or qd.get("job", false): continue
			var a = _find_actor(map, giver)
			if a == null or a.hostile_now: continue
			if qd.has("avail") and not truthy(G.eval(qd["avail"])): continue
			out.append({"kind": "offer", "quest": id, "tracked": false, "actor": a})
		elif st == "active":
			var marks = stage_def(id).get("mark", [])
			if marks is Dictionary: marks = [marks]
			if not (marks is Array): continue
			for m in marks:
				if not (m is Dictionary) or (m.has("on") and String(m["on"]) != mid): continue
				var kind := String(m.get("as", "target"))
				var base := {"kind": kind, "quest": id, "tracked": id == tr}
				if m.has("actor") or m.has("name"):
					var a = _find_actor(map, String(m.get("actor", m.get("name", ""))))
					if a != null:
						base["actor"] = a
						out.append(base)
						continue
				if m.has("prop") or m.has("actor"):
					var p = map.props.get(String(m.get("prop", m.get("actor", ""))))
					if p != null:
						base["prop"] = p
						out.append(base)
				elif m.has("map"):
					if String(m["map"]) != mid: continue
					var t := Vector2i(int(m.get("x", 0)), int(m.get("y", 0)))
					var p = map.prop_tile.get(t)
					if p != null: base["prop"] = p
					else: base["tile"] = t
					out.append(base)
				elif m.has("to"):
					for t in _ways_to(map, String(m["to"])):
						var b2 := base.duplicate()
						if t is Dictionary: b2["prop"] = t
						else: b2["tile"] = t
						out.append(b2)
	# notice boards: pay waiting, or notices the player has not read yet
	var board := board_of(map)
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if not is_board(p["def"]): continue
		if board_ready(board): out.append({"kind": "ready", "quest": "", "tracked": false, "prop": p})
		elif board_unread(board): out.append({"kind": "offer", "quest": "", "tracked": false, "prop": p})
	return out

static func _find_actor(map, who: String):
	if who == "": return null
	for a in map.actors:
		if a.dead or a == map.player: continue
		if a.id == who or String(a.c.get("name", "")) == who or String(a.c.get("tpl", "")) == who: return a
	return null

static func _ways_to(map, target_map: String) -> Array:
	## Props (runtime prop dictionaries) and exit tiles of this map that lead to `target_map`.
	var out: Array = []
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		var hit := false
		if pd.has("to") and (String(pd["to"]) == "map:" + target_map or String(pd["to"]).begins_with("map:%s:" % target_map)): hit = true
		var u = pd.get("use", [])
		if u is String: u = [u]
		if u is Array:
			for x in u:
				if String(x).find("goto_map('%s'" % target_map) >= 0: hit = true
		if hit: out.append(map.props[pid])
	for e in map.def.get("exits", []):
		var to := String(e.get("to", ""))
		if to == "map:" + target_map or to.begins_with("map:%s:" % target_map):
			out.append(Vector2i(int(e["x"]) + int(e.get("w", 1)) / 2, int(e["y"]) + int(e.get("h", 1)) / 2))
	return out

# ================================================================= job board
static func templates() -> Dictionary:
	## Job templates: quests in data/quests/jobs.json with "template": true and a "job" block, by kind.
	var out := {}
	for id in DB.quests:
		var d = DB.quests[id]
		if d is Dictionary and d.get("template", false) and d.get("job") is Dictionary and d["job"].has("kind"): out[String(d["job"]["kind"])] = id
	return out

static func board_of(map) -> String:
	## The id a notice board on this map posts under: the world location of the map, else the map id.
	if map == null: return ""
	var l := loc_of_map(String(map.id))
	return l if l != "" else String(map.id)

static func board_region(board: String) -> String:
	var loc = DB.locations.get(board)
	if loc is Dictionary and loc.has("region"): return String(loc["region"])
	var r := String(map_def(board).get("region", ""))
	return r if r != "" else Travel.region_at(place_pos(board), DB.regions)

static func board_closed(board: String) -> String:
	## "" when work is posted here, else the text the board shows instead.
	var c: Dictionary = CLOSED_BOARDS.get(board, {})
	if c.is_empty() or (c.has("unless") and truthy(G.eval(c["unless"]))): return ""
	return String(c.get("text", "Nothing has been posted."))

static func period() -> int:
	return int(G.state["time"]) / (1440 * PERIOD_DAYS)

static func _board_state(board: String) -> Dictionary:
	var s := sys()
	var p := period()
	var b = s["boards"].get(board)
	if not (b is Dictionary) or int(b.get("period", -1)) != p:
		b = {"period": p, "taken": [], "read": false}
		s["boards"][board] = b
	return b

static func offers(board: String) -> Array:
	## The notices on a board right now (jobs nobody has taken yet), generated for the current three-day period.
	if board == "" or board_closed(board) != "": return []
	var b := _board_state(board)
	var out: Array = []
	for j in generate(board, int(b["period"])):
		if (b["taken"] as Array).has(j["key"]): continue
		if String(j["kind"]) == "clear" and (sys()["wiped"].has(j["loc"]) or spared(String(j["loc"]))): continue      # the notice was overtaken by events
		out.append(j)
	return out

static func spared(loc: String) -> bool:
	## A place the player has made peace with (the friendly outcome in SITE_FLAGS): nobody posts its clearance any more.
	var drop := String(SITE_FLAGS.get(loc, {}).get("drop", ""))
	return drop != "" and truthy(G.flag(drop))

static func board_unread(board: String) -> bool:
	if board == "" or board_closed(board) != "" or templates().is_empty(): return false
	var b = sys()["boards"].get(board)
	return not (b is Dictionary) or int(b.get("period", -1)) != period() or not b.get("read", false)

static func mark_read(board: String) -> void:
	if board != "": _board_state(board)["read"] = true

static func board_ready(board: String) -> bool:
	## Is there a job whose pay can be collected at this board?
	for qid in sys()["jobs"]:
		if can_hand_in(qid, board): return true
	return false

static func generate(board: String, p: int) -> Array:
	## Deterministic per board and period. Each offer is a complete job dictionary (see make_job) with "key".
	var ck := "%s:%d" % [board, p]
	if _gen_cache.has(ck): return _gen_cache[ck]
	var out: Array = []
	var tpl := templates()
	if not tpl.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(ck)
		var kinds: Array = tpl.keys()
		kinds.sort()
		var total := 0.0
		for k in kinds: total += float(quest_def(tpl[k])["job"].get("weight", 1))
		var want := int({"town": 5, "settlement": 4}.get(String(DB.locations.get(board, {}).get("type", "")), 3))
		var used := {}
		var tries := 0
		while out.size() < want and tries < 60:
			tries += 1
			var r := rng.randf() * total
			var kind: String = kinds[kinds.size() - 1]
			for k in kinds:
				r -= float(quest_def(tpl[k])["job"].get("weight", 1))
				if r <= 0.0:
					kind = k
					break
			var job := make_job(kind, board, rng)
			if job.is_empty(): continue
			var sig := "%s|%s" % [kind, String(job.get("target", ""))]
			if used.has(sig): continue
			used[sig] = true
			job["key"] = "%s:%d" % [ck, out.size()]
			out.append(job)
	_gen_cache[ck] = out
	return out

static func pin_notice(board: String, job: Dictionary) -> String:
	## Pins one more notice (a job dictionary from make_job) on a board for the running period and returns its key.
	## It hangs there until it is taken, the period ends or the game is restarted (generated notices come back, pinned ones do not).
	if board == "" or job.is_empty(): return ""
	var p := int(_board_state(board)["period"])
	var list := generate(board, p)
	job["board"] = board
	job["key"] = "%s:%d:pin%d" % [board, p, G.new_uid()]
	list.append(job)
	return String(job["key"])

static func _pick(list: Array, rng: RandomNumberGenerator):
	return list[rng.randi() % list.size()] if list.size() > 0 else null

static func _pick_near(cands: Array, rng: RandomNumberGenerator) -> Array:
	## Weighted towards the nearer places.
	if cands.is_empty(): return []
	var total := 0.0
	for c in cands: total += 1.0 / (40.0 + float(c[1]))
	var r := rng.randf() * total
	for c in cands:
		r -= 1.0 / (40.0 + float(c[1]))
		if r <= 0.0: return c
	return cands[cands.size() - 1]

static func _fill(text: String, vars: Dictionary) -> String:
	if text.find("{") < 0: return text
	for k in vars:
		var v = vars[k]
		if v is float and v == floor(v): v = int(v)      # numbers come back from a save as floats
		text = text.replace("{%s}" % k, str(v))
	if text.find("/") > 0:                                  # {wants/want}: the verb that goes with who pays, one or several
		var many := _several(String(vars.get("issuer", "")))
		for m in _verb().search_all(text): text = text.replace(m.get_string(0), m.get_string(2 if many else 1))
	return text

static var _verb_re: RegEx = null
static func _verb() -> RegEx:
	if _verb_re == null: _verb_re = RegEx.create_from_string("\\{([a-z]+)/([a-z]+)\\}")
	return _verb_re

static func _several(who: String) -> bool:
	## "the well wardens", "three families from the south row": more than one. "the caravan yard", "a widow in the east row": one.
	var head := who
	for cut in [" of ", " from ", " in ", " with ", " who "]: head = head.get_slice(cut, 0)
	return head.ends_with("s") and not head.ends_with("ss")

static func _days_text(hours: int) -> String:
	if hours >= 48: return "%d days" % int(round(hours / 24.0))
	return "%d hours" % hours

static func _travel_hours(km: float) -> float:
	return km / 3.2         # on foot, with rests

static func bounty_targets(region: String) -> Array:
	## Creatures and gangs a bounty can name: the first actor of every hostile encounter of the region. [[tpl, danger, weight]]
	var out: Array = []
	var seen := {}
	var rd := int(DB.regions.get(region, {}).get("danger", 2))
	var keys: Array = DB.encounters.keys()
	keys.sort()
	for id in keys:
		var e = DB.encounters[id]
		if not (e is Dictionary) or String(e.get("kind", "")) != "hostile" or not Travel.encounter_fits(e, region): continue
		if int(e.get("danger", 1)) > rd + 2: continue
		for a in e.get("actors", []):
			if not (a is Array) or a.is_empty() or not DB.actors.has(a[0]) or seen.has(a[0]): continue
			seen[a[0]] = true
			out.append([String(a[0]), clampi(int(e.get("danger", 1)), 1, 5), float(e.get("weight", 1))])
			break
	return out

static func make_job(kind: String, board: String, rng: RandomNumberGenerator) -> Dictionary:
	## Builds one job of a kind for a board, or {} when the world offers no fitting target (the caller tries another kind).
	## Bounty, delivery and fetch need no map; "clear" and "find" only pick places that can be entered (can_enter).
	var tid := String(templates().get(kind, ""))
	if tid == "": return {}
	var jd: Dictionary = quest_def(tid)["job"]
	var skip: Array = jd.get("skip", [])
	var job := {"tpl": tid, "kind": kind, "board": board, "issuer": String(_pick(jd.get("issuers", ["The watch"]), rng)), "pitch": rng.randi() % 100,
		"target": "", "loc": "", "n": 1, "danger": 0, "pay": 0, "xp": 0, "hours": int(jd.get("hours", 168)), "km": 0.0, "vars": {}}
	var v: Dictionary = job["vars"]
	v["board"] = place_name(board)
	v["issuer"] = job["issuer"]
	v["Issuer"] = String(job["issuer"]).left(1).to_upper() + String(job["issuer"]).substr(1)
	var region := board_region(board)
	match kind:
		"bounty":
			var cands: Array = []
			for x in bounty_targets(region):
				if not skip.has(x[0]): cands.append(x)
			if cands.is_empty(): return {}
			var total := 0.0
			for x in cands: total += float(x[2])
			var r := rng.randf() * total
			var c: Array = cands[cands.size() - 1]
			for x in cands:
				r -= float(x[2])
				if r <= 0.0:
					c = x
					break
			var d := int(c[1])
			var rngs = jd.get("count", {}).get(str(d), [3, 4])
			job["target"] = c[0]
			job["n"] = rng.randi_range(int(rngs[0]), int(rngs[1]))
			job["danger"] = d
			var per: Array = jd.get("per_head", [0, 12, 22, 38, 60, 90])
			job["pay"] = int(jd.get("base", 15)) + int(job["n"]) * int(per[clampi(d, 0, per.size() - 1)])
			job["xp"] = 30 + 25 * d
			var nm := String(DB.actors[c[0]].get("name", c[0]))
			v["target"] = nm.to_lower()
			v["target_pl"] = String(jd.get("plural", {}).get(c[0], plural(nm)))
		"fetch":
			var items: Array = []
			for it in jd.get("items", []):
				if it is Array and it.size() >= 3 and DB.items.has(it[0]): items.append(it)
			if items.is_empty(): return {}
			var e: Array = _pick(items, rng)
			job["target"] = String(e[0])
			job["n"] = rng.randi_range(int(e[1]), int(e[2]))
			var val := float(DB.items[e[0]].get("value", 1))
			job["pay"] = int(round(val * int(job["n"]) * float(jd.get("markup", 1.5)))) + int(jd.get("base", 20))
			job["xp"] = 30
			v["item"] = String(DB.items[e[0]].get("name", e[0]))
		"delivery":
			var cands: Array = []
			for x in nearby(board, jd.get("types", ["settlement", "town"]), float(jd.get("max_km", 320))):
				if not skip.has(x[0]): cands.append(x)
			var c := _pick_near(cands, rng)
			if c.is_empty(): return {}
			job["target"] = String(c[0])
			job["loc"] = String(c[0])
			job["km"] = float(c[1])
			var d := maxi(1, int(DB.regions.get(String(DB.locations[c[0]].get("region", "")), {}).get("danger", 1)))
			job["danger"] = d
			job["pay"] = int(round(float(jd.get("base", 30)) + float(c[1]) * float(jd.get("per_km", 0.9)) + 15.0 * d))
			job["xp"] = 40 + int(float(c[1]) * 0.4)
			job["hours"] = int(ceil((_travel_hours(float(c[1])) * 2.5 + 36.0) / 12.0)) * 12
			v["cargo"] = String(_pick(jd.get("cargo", ["a sealed parcel"]), rng))
		"clear", "find":
			var cands: Array = []
			for x in nearby(board, jd.get("types", ["ruin"]), float(jd.get("max_km", 260))):
				var xl: Dictionary = DB.locations[x[0]]
				if skip.has(x[0]) or String(xl.get("boss", "")) != "": continue
				if kind == "clear" and (String(xl.get("faction", "")) != "" or sys()["wiped"].has(x[0]) or spared(String(x[0])) or site_levels(String(x[0])) > 0): continue
				if cands.size() >= 6: break
				if can_enter(String(x[0])): cands.append(x)
			var c := _pick_near(cands, rng)
			if c.is_empty(): return {}
			var loc: Dictionary = DB.locations[c[0]]
			var d := clampi(int(loc.get("danger", loc.get("tier", 2))), 1, 5)
			job["target"] = String(c[0])
			job["loc"] = String(c[0])
			job["km"] = float(c[1])
			job["danger"] = d
			if kind == "clear":
				job["pay"] = int(jd.get("base", 60)) + int(jd.get("per_danger", 55)) * d
				job["xp"] = 80 + 60 * d
				job["hours"] = int(ceil((_travel_hours(float(c[1])) * 2.0 + 120.0) / 12.0)) * 12
			else:
				job["pay"] = int(round(float(jd.get("base", 50)) + float(jd.get("per_danger", 30)) * d + float(c[1]) * 0.5))
				job["xp"] = 60 + 40 * d
				job["hours"] = int(ceil((_travel_hours(float(c[1])) * 2.0 + 96.0) / 12.0)) * 12
				var female := rng.randf() < 0.5
				job["person"] = "%s %s" % [String(_pick(jd.get("first_f" if female else "first_m", ["Toni"]), rng)), String(_pick(jd.get("last", ["Brandt"]), rng))]
				job["female"] = female
				job["alive"] = rng.randf() < float(jd.get("alive", 0.65))
				v["person"] = job["person"]
				v["they"] = "she" if female else "he"
				v["They"] = "She" if female else "He"
				v["their"] = "her" if female else "his"
				v["them"] = "her" if female else "him"
		_:
			return {}
	if String(job["loc"]) != "":
		v["place"] = place_name(String(job["loc"]))
		v["km"] = int(round(float(job["km"])))
	v["n"] = int(job["n"])
	v["pay"] = int(job["pay"])
	v["days"] = _days_text(int(job["hours"]))
	return job

static func offer_text(job: Dictionary) -> String:
	## The notice as it hangs on the board.
	var jd: Dictionary = quest_def(String(job.get("tpl", ""))).get("job", {})
	var pitches: Array = jd.get("pitch", [])
	if pitches.is_empty(): return ""
	return _fill(String(pitches[int(job.get("pitch", 0)) % pitches.size()]), job.get("vars", {}))

static func offer_title(job: Dictionary) -> String:
	return _fill(String(quest_def(String(job.get("tpl", ""))).get("name", "Job")), job.get("vars", {}))

static func job_def(job: Dictionary) -> Dictionary:
	## The quest definition of an accepted job: the template with its blanks filled in, plus counters, deadline and markers.
	var t := quest_def(String(job.get("tpl", "")))
	var v: Dictionary = job.get("vars", {})
	var kind := String(job.get("kind", ""))
	var board := String(job.get("board", ""))
	var d := {"name": offer_title(job), "cat": "side", "desc": offer_text(job), "giver": "%s, by the notice board in %s" % [String(v.get("Issuer", job.get("issuer", ""))), place_name(board)],
		"loc": String(job.get("loc", "")) if String(job.get("loc", "")) != "" else board, "job": true, "stages": {}}
	for sk in t.get("stages", {}):
		var src = t["stages"][sk]
		if not (src is Dictionary): continue
		var sd := {}
		for k in src: sd[k] = _fill(src[k], v) if src[k] is String else src[k]
		if int(sk) > 10 and not sd.get("done", false) and not sd.get("failed", false): sd["loc"] = board
		d["stages"][sk] = sd
	if not d["stages"].has("10"): d["stages"]["10"] = {"log": offer_text(job)}
	var s10: Dictionary = d["stages"]["10"]
	s10["hours"] = int(job.get("hours", 168))
	s10["late"] = 190
	match kind:
		"bounty":
			s10["count"] = [{"kill": String(job["target"]), "n": int(job["n"]), "text": "%s killed" % String(v.get("target_pl", "targets")).capitalize()}]
			s10["next"] = 20
		"fetch":
			s10["count"] = [{"collect": String(job["target"]), "n": int(job["n"])}]
			s10["loc"] = board
		"delivery":
			s10["count"] = [{"visit": String(job["loc"]), "text": "Reach %s with the parcel" % place_name(String(job["loc"]))}]
			s10["loc"] = String(job["loc"])
		"clear":
			s10["count"] = [{"kill": "*", "at": String(job["loc"]), "n": int(job.get("need", 0)), "text": "Hostiles put down"}]
			s10["loc"] = String(job["loc"])
		"find":
			s10["loc"] = String(job["loc"])
			s10["mark"] = [{"actor": person_id(job)}]
	return d

static func person_id(job: Dictionary) -> String:
	return "%s_person" % String(job.get("id", "job"))

static func sync_defs() -> void:
	## Accepted jobs are quests whose definition exists only in the save: put them (back) into DB.quests.
	## The save that is loaded now decides: definitions left over from another game are dropped.
	var s = G.state.get("questsys")
	var jobs = s.get("jobs") if s is Dictionary else null
	if jobs is Dictionary and is_same(jobs, _defs_jobs): return
	if not (jobs is Dictionary) and _defs_jobs == null: return
	for id in DB.quests.keys():
		var d = DB.quests[id]
		if d is Dictionary and d.get("job", false) and not d.get("template", false): DB.quests.erase(id)
	_defs_jobs = jobs if jobs is Dictionary else null
	if jobs is Dictionary:
		for qid in jobs:
			if jobs[qid] is Dictionary: DB.quests[qid] = job_def(jobs[qid])

static func accept(board: String, key: String) -> String:
	## Takes a notice off the board. Returns the quest id of the new job ("" when the notice is gone).
	var job := {}
	for j in offers(board):
		if j["key"] == key: job = j.duplicate(true)
	if job.is_empty(): return ""
	var s := sys()
	var qid := "job_%d" % G.new_uid()
	job["id"] = qid
	job["t"] = int(G.state["time"])
	job["pay"] = int(round(float(job["pay"]) * float(standing()["mult"])))
	job["vars"]["pay"] = int(job["pay"])
	(_board_state(board)["taken"] as Array).append(key)
	s["jobs"][qid] = job
	DB.quests[qid] = job_def(job)
	if String(job["loc"]) != "": G.discover(String(job["loc"]))
	if String(job["kind"]) == "delivery": G.give(PARCEL, 1)
	G.quest_set(qid, 10)
	return qid

static func job_of(qid: String) -> Dictionary:
	var j = sys()["jobs"].get(qid)
	return j if j is Dictionary else {}

static func active_jobs() -> Array:
	var out: Array = []
	for qid in sys()["jobs"]:
		if is_active(qid): out.append(qid)
	return out

static func can_hand_in(qid: String, board: String) -> bool:
	var job := job_of(qid)
	if job.is_empty() or not is_active(qid) or String(job.get("board", "")) != board: return false
	var st := G.quest(qid)
	match String(job.get("kind", "")):
		"fetch": return st == 10 and G.has_item(String(job["target"]), int(job["n"]))
		"delivery": return false
		"find": return st == 20 or (st == 30 and G.has_item(KEEPSAKE))
	return st == 20

static func hand_in_pay(qid: String) -> int:
	var job := job_of(qid)
	var pay := int(job.get("pay", 0))
	if String(job.get("kind", "")) == "find" and G.quest(qid) == 30: pay = int(round(pay * 0.6))
	return pay

static func hand_in(qid: String, board: String) -> bool:
	## Collects the pay for a finished job at the board that posted it.
	if not can_hand_in(qid, board): return false
	var job := job_of(qid)
	var pay := hand_in_pay(qid)
	match String(job.get("kind", "")):
		"fetch": G.remove_item(G.player, String(job["target"]), int(job["n"]))
		"find":
			if G.quest(qid) == 30: G.remove_item(G.player, KEEPSAKE, 1)
	_pay(job, pay)
	G.quest_set(qid, 100)
	return true

static func _pay(job: Dictionary, pay: int) -> void:
	if pay > 0:
		G.give("coin", pay, true)
		G.say("You are paid %d tokens." % pay, "loot")
	if int(job.get("xp", 0)) > 0: G.add_xp(int(job["xp"]))
	Audio.sfx("coins")

static func abandon(qid: String) -> bool:
	## Gives a job back. It counts as failed with the people who post work.
	if job_of(qid).is_empty() or not is_active(qid): return false
	G.quest_set(qid, 191)
	if is_active(qid): fail(qid, "I gave the job up.")
	return true

static func _job_closed(qid: String, job: Dictionary, st: String) -> void:
	if job.get("closed", false): return
	job["closed"] = true
	var s := sys()
	if st == "done":
		s["done"] = int(s["done"]) + 1
	else:
		s["failed"] = int(s["failed"]) + 1
		if String(job.get("kind", "")) == "delivery" and G.has_item(PARCEL):
			G.remove_item(G.player, PARCEL, 1)
			G.say("The parcel is worth nothing to anybody now. You leave it behind.", "dim")

static func _jobs_update() -> void:
	var s = G.state.get("questsys")
	if not (s is Dictionary) or not (s.get("jobs") is Dictionary) or s["jobs"].is_empty(): return
	var here := ""
	var here_known := false
	for qid in s["jobs"].keys():
		var job = s["jobs"][qid]
		if not (job is Dictionary) or job.get("closed", false) or not is_active(qid): continue
		var st := G.quest(qid)
		match String(job.get("kind", "")):
			"delivery":
				if st != 10: continue
				if not here_known:
					here = where()
					here_known = true
				if here != "" and here == String(job["loc"]) and G.has_item(PARCEL):
					G.remove_item(G.player, PARCEL, 1)
					G.say("%s: the parcel is signed for." % place_name(here), "quest")
					_pay(job, int(job.get("pay", 0)))
					G.quest_set(qid, 100)
			"find":
				if st == 10 and not job.get("alive", true) and job.has("spawned") and G.has_item(KEEPSAKE): G.quest_set(qid, 30)

static func _census(map) -> int:
	## Living people and creatures on a map that a clearance job counts: everybody who belongs to some side.
	var n := 0
	for a in map.actors:
		if a == map.player or a.dead or a.c.get("companion", false) or roams(a.id): continue
		if a.c.get("surrendered", false) or a.c.get("unconscious", false): continue      # A38 fix: who gave up is put down; the job used to wait for his death
		if not NO_TEAM.has(String(a.c.get("team", "neutral"))): n += 1
	return n

static func on_combat_end(map) -> void:
	## A38 fix: called by the quest map extension when a fight is over. The last one of a place may throw down the
	## weapon instead of dying; no kill followed, so nothing looked at the clearance job again and it stayed open
	## until the player killed somebody who had surrendered.
	if map == null or sys()["jobs"].is_empty(): return
	_jobs_on_kill({}, loc_of_map(String(map.id)), map)

static func _leads_on(map) -> bool:
	## Does this map lead to another map (not just back to the world)?
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if String(pd.get("to", "")).begins_with("map:"): return true
		var u = pd.get("use", [])
		if u is String: u = [u]
		if u is Array:
			for x in u:
				if String(x).find("goto_map(") >= 0 or String(x).find("enter_site(") >= 0 or String(x).find("site_level(") >= 0: return true
	for e in map.def.get("exits", []):
		if String(e.get("to", "")).begins_with("map:"): return true
	return false

static func _jobs_on_enter(map) -> void:
	var s := sys()
	if s["jobs"].is_empty(): return
	var mid := String(map.id)
	var loc := loc_of_map(mid)
	if loc == "": return
	for qid in s["jobs"].keys():
		var job = s["jobs"][qid]
		if not (job is Dictionary) or not is_active(qid) or String(job.get("loc", "")) != loc or G.quest(qid) != 10: continue
		match String(job.get("kind", "")):
			"clear":
				var seen: Array = job.get("maps", [])
				if not seen.has(mid): seen.append(mid)
				job["maps"] = seen
				var n := _census(map)
				if int(job.get("need", 0)) == 0 and n > 0:
					job["need"] = n
					DB.quests[qid] = job_def(job)
					G.say("%s: %d to put down." % [quest_name(qid), n], "quest")
				elif int(job.get("need", 0)) == 0 and (not _leads_on(map) or seen.size() >= 2):
					job["quiet"] = true
					G.say("%s: nothing is left alive here. Somebody was quicker, or hungrier." % place_name(loc), "quest")
					G.quest_set(qid, 20)
			"find":
				if not job.has("spawned"): _spawn_person(qid, job, map)

static func _jobs_on_kill(_tc: Dictionary, loc: String, map) -> void:
	if loc == "": return
	var s := sys()
	for qid in s["jobs"].keys():
		var job = s["jobs"][qid]
		if not (job is Dictionary) or String(job.get("kind", "")) != "clear" or String(job.get("loc", "")) != loc: continue
		if not is_active(qid) or G.quest(qid) != 10: continue
		var have := count_of(qid)
		var need := int(job.get("need", 0))
		if (need > 0 and have >= need) or (have >= 1 and _census(map) == 0): G.quest_set(qid, 20)

static func far_hex(map, rng: RandomNumberGenerator) -> Vector2i:
	## A free hex the player can walk to, as far from the player as the map allows. (-1, -1) when there is none.
	var start: Vector2i = map.player.hex
	var dist := {start: 0}
	var area := Rect2i(0, 0, map.w, map.h)          # the place itself, not the wide land around it
	var cr: Array = map.def.get("core", [])
	if cr.size() == 4: area = Rect2i(int(cr[0]), int(cr[1]), int(cr[2]), int(cr[3])).grow(12)
	var q: Array = [start]
	var order: Array = []
	var qi := 0
	while qi < q.size():
		var cur: Vector2i = q[qi]
		qi += 1
		for nb in MapView.neighbors(cur):
			if dist.has(nb) or map.is_blocked(nb) or not (area.has_point(nb) or not area.has_point(start)): continue
			dist[nb] = int(dist[cur]) + 1
			q.append(nb)
			order.append(nb)
	var exits: Array = []
	for e in map.def.get("exits", []): exits.append(Rect2i(int(e["x"]) - 1, int(e["y"]) - 1, int(e.get("w", 1)) + 2, int(e.get("h", 1)) + 2))
	var cands: Array = []
	var far := 0
	for hx in order:
		if map.occ.has(hx) or map.prop_tile.has(hx): continue
		var bad := false
		for r in exits:
			if r.has_point(hx): bad = true
		if bad: continue
		cands.append(hx)
		far = maxi(far, int(dist[hx]))
	if cands.is_empty(): return Vector2i(-1, -1)
	var lim := int(far * 0.65)
	var pool: Array = []
	for hx in cands:
		if int(dist[hx]) >= lim: pool.append(hx)
	return pool[rng.randi() % pool.size()]

static func _spawn_person(qid: String, job: Dictionary, map) -> void:
	## The missing person of a "find" job waits somewhere far inside the place: alive (talk to them) or not (a bundle with a keepsake).
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(qid + String(map.id))
	var hx := far_hex(map, rng)
	if hx == Vector2i(-1, -1): hx = map.free_hex_near(map.player.hex, 2)
	var pid := person_id(job)
	var tpl := "job_missing_f" if job.get("female", false) else "job_missing_m"
	if job.get("alive", true) and DB.actors.has(tpl):
		var c: Dictionary = G.make_char(tpl)
		c["id"] = pid
		c["name"] = String(job.get("person", "Stranger"))
		c["job"] = qid
		c["team"] = "neutral"
		map._add_actor(c, hx, {"id": pid, "dyn": true}, rng.randi() % 8)
	else:
		job["alive"] = false
		var inv: Array = []
		if DB.items.has(KEEPSAKE): inv.append(G.make_item(KEEPSAKE, 1))
		map._add_prop({"id": pid, "prop": "corpse_bag" if DB.manifests["props"].has("corpse_bag") else "sack_pile", "x": hx.x, "y": hx.y, "solid": false, "dyn": true, "job": qid,
			"name": "Remains of %s" % String(job.get("person", "a traveller")), "desc": "Somebody laid a coat over the face. It was not done recently.", "container": {"inv": inv}})
	job["spawned"] = String(map.id)
	job["hex"] = [hx.x, hx.y]

static func job_event(what: String) -> void:
	## Script effect G.job_event(): "found" = the speaker of the running dialogue is the missing person of a job.
	var qid := _ctx_job()
	if qid == "" or not is_active(qid): return
	if what == "found" and G.quest(qid) == 10: G.quest_set(qid, 20)

static func job_stage() -> int:
	## Script query G.job_stage(): the stage of the job the speaker of the running dialogue belongs to (0 = none).
	var qid := _ctx_job()
	return G.quest(qid) if qid != "" else 0

static func _ctx_job() -> String:
	for k in ["actor", "prop"]:
		var a = G.ctx.get(k)
		if a is Dictionary and String(a.get("job", "")) != "": return String(a["job"])
	return ""

# ================================================================= HUD tracker
class Tracker extends PanelContainer:
	## The tracked quest on the HUD (top right): name, current objective, counters, time left. Hidden when nothing is tracked.
	## It also drives Quests.update() twice a second, so that deadlines and counters are noticed wherever the player is.
	var Q = null
	var shown := ""                    # quest id on display ("" = hidden)
	var _name: Label
	var _obj: Label
	var _rows: VBoxContainer
	var _t := 0.0
	var _sig := ""

	func _ready() -> void:
		Q = load("res://scripts/systems/quests.gd")
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", UI.flat(Color(0.02, 0.06, 0.03, 0.8), UI.GREEN_DARK.lightened(0.15), 1, 9))
		set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
		offset_left = -346; offset_right = -14; offset_top = 60; offset_bottom = 60
		custom_minimum_size = Vector2(332, 0)
		var v := UI.vbox(2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		_name = UI.label("", 18, UI.BRASS, "condb")
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.custom_minimum_size.x = 310
		v.add_child(_name)
		_obj = UI.label("", 15, UI.GREEN)
		_obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_obj.custom_minimum_size.x = 310
		v.add_child(_obj)
		_rows = UI.vbox(0)
		_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(_rows)
		visible = false
		G.changed.connect(refresh)
		G.quest_changed.connect(func(_id): refresh())
		refresh()

	func _process(dt: float) -> void:
		_t += dt
		if _t < 0.5: return
		_t = 0.0
		Q.update()
		refresh()

	func lines() -> Array:
		## What the tracker shows, line by line (for tests).
		var out: Array = []
		if not visible: return out
		out.append(_name.text)
		out.append(_obj.text)
		for r in _rows.get_children():
			if r is Label and not r.is_queued_for_deletion(): out.append(r.text)
		return out

	func refresh() -> void:
		if G.state.get("player", {}).is_empty(): return
		var id: String = Q.tracked()
		shown = id
		if id == "":
			visible = false
			_sig = ""
			return
		var s: Dictionary = Q.summary(id)
		var sig := str(s)
		visible = true
		if sig == _sig: return
		_sig = sig
		_name.text = String(s["name"]).to_upper()
		_obj.text = String(s["text"])
		_obj.visible = _obj.text != ""
		for ch in _rows.get_children():
			_rows.remove_child(ch)
			ch.queue_free()
		for c in s["counts"]:
			var txt := ("%s  %d/%d" % [c["text"], int(c["have"]), int(c["need"])]) if int(c["need"]) > 1 else (("%s  %s" % [c["text"], "done" if c["done"] else "open"]) if int(c["need"]) == 1 else "%s  %d" % [c["text"], int(c["have"])])
			var l := UI.label(txt, 15, UI.GREEN_DIM if c["done"] else UI.AMBER)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 310
			_rows.add_child(l)
		if int(s["left"]) >= 0:
			var m := int(s["left"])
			_rows.add_child(UI.label(Q.left_text(m), 15, UI.RED if m < 360 else UI.AMBER))
		reset_size()
