extends Node
## Factions and reputation (A29).
##
## Static functions are the rules (headless test: tests/t_factions.gd). One instance of this script, the node
## "FactionWatch" under the autoload G (made on first use by `watch()`), follows the running map: it turns attacks on
## peaceful faction people into crimes with witnesses, checks disguises, lets guards call out a fine, and expires heat.
## Data files call the `fac_*` functions of scripts/core/game.gd, which forward to this script.
##
## Saved state: G.state["rep"] {faction: -100..100}, flags `member_<faction>`, and G.state["fac"]:
##   bounty {faction: tokens}, heat {team: minute until which the team stays hostile after a reported crime},
##   crimes [{t, f, kind, text}] (newest last, 24 kept), paid {faction: minute of the last stipend}, issued {faction: rank},
##   suspicion {faction: n}, exposed {faction: minute until which its uniform no longer fools it}, cut {faction: true}, day.
##
## Standing is the level of the *effective* reputation: reputation + the faction's reaction to visible mutations
## (+ what a worn uniform does). Levels: -2 Hunted (attacked on sight), -1 Distrusted, 0 Neutral, 1 Accepted, 2 Trusted,
## 3 Honoured, 4 Exalted. Ranks (titles from data/factions.json `ranks`) above the zero title are for members only.
##
## Faction data keys read here (data/factions.json): allies, enemies, ranks, mut_attitude, uniform [item ids],
## stipend (tokens per rank and week), issue {"<rank>": [[item, n]]}, greet {"-2".."2", "member"}, join, perks [text per rank].
## Item key `faction` marks a uniform as well. Prop key `owner` (faction or team id) on a container makes taking from it
## a theft when one of the owners sees it. Actor key `faction` overrides the team; a team named like a location that
## has a `faction` belongs to that faction (team `kreuzweg` answers to the Free Cities).

const SELF := "res://scripts/systems/factions.gd"
const MAJOR := ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]
const LEVEL_MIN := [-100, -59, -24, 20, 40, 60, 80]              # lowest effective reputation of the levels -2 .. 4
const LEVEL_NAME := {-2: "Hunted", -1: "Distrusted", 0: "Neutral", 1: "Accepted", 2: "Trusted", 3: "Honoured", 4: "Exalted"}
const BUY_MULT := {-2: 1.5, -1: 1.25, 0: 1.0, 1: 0.95, 2: 0.9, 3: 0.85, 4: 0.8}
const SELL_MULT := {-2: 0.6, -1: 0.8, 0: 1.0, 1: 1.05, 2: 1.1, 3: 1.15, 4: 1.2}
const CRIMES := {
	"trespass": {"name": "Trespass", "rep": -5, "bounty": 25},
	"breach": {"name": "Breach of the peace", "rep": -6, "bounty": 30},      # a fight started on their ground, in front of their people
	"theft": {"name": "Theft", "rep": -8, "bounty": 40},
	"false_colours": {"name": "False colours", "rep": -10, "bounty": 60},
	"assault": {"name": "Assault", "rep": -15, "bounty": 80},
	"murder": {"name": "Murder", "rep": -30, "bounty": 250},
	"betrayal": {"name": "Betrayal", "rep": -30, "bounty": 0}}
const HUNT_REP := -60            # effective reputation at or below this: attacked on sight
const HUNT_BOUNTY := 250         # a bounty this high has the same effect
const HEAT_MINUTES := 1440       # how long a team stays up in arms after a reported attack
const SUSPICION_LIMIT := 25      # reputation earned with a rival before a faction finds out about a double member
const BROKER_FEE := 1.25         # a go-between settles a bounty for a quarter more
const MUT_REP := 8               # reputation points per step of mutation attitude while a mutation shows
const STIPEND_WEEK := 10080

static var _frame := -1
static var _explicit := {}       # factions that got their own rep_add in this frame
static var _rippled := {}        # faction -> reputation moved by relations in this frame (an explicit change replaces it)
static var _provoked := {}       # {"team", "frame"}: Combat._provoke declared this team hostile just now
static var _team_cache := {}
static var _joining := false     # the reputation lift of an oath is no secret work for a rival
static var roll_override := -1.0 # tests: fixed result (0..100) of the next disguise inspections

# ================================================================ data
static func fd(f: String) -> Dictionary:
	var d = DB.factions.get(f)
	return d if d is Dictionary else {}

static func fname(f: String, short := false) -> String:
	var d := fd(f)
	if short and String(d.get("short", "")) != "": return String(d["short"])
	return String(d.get("name", f.capitalize()))

static func st() -> Dictionary:
	var s = G.state.get("fac")
	if not (s is Dictionary):
		s = {}
		G.state["fac"] = s
	for k in ["bounty", "heat", "paid", "issued", "suspicion", "exposed", "cut"]:
		if not (s.get(k) is Dictionary): s[k] = {}
	if not (s.get("crimes") is Array): s["crimes"] = []
	if not s.has("day"): s["day"] = int(int(G.state.get("time", 0)) / 1440)
	return s

static func rivals(f: String) -> Array:
	## Factions that are at odds with f: its own `enemies` and everybody who lists f as an enemy.
	var out: Array = []
	for e in fd(f).get("enemies", []):
		if e != f and DB.factions.has(e) and not out.has(e): out.append(e)
	for o in DB.factions:
		if o != f and not out.has(o) and (fd(o).get("enemies", []) as Array).has(f): out.append(o)
	return out

static func friends(f: String) -> Array:
	var out: Array = []
	for e in fd(f).get("allies", []):
		if e != f and DB.factions.has(e) and not out.has(e): out.append(e)
	for o in DB.factions:
		if o != f and not out.has(o) and (fd(o).get("allies", []) as Array).has(f): out.append(o)
	return out

static func faction_of_team(team: String) -> String:
	if team == "" or team == "player" or team == "neutral": return ""
	if _team_cache.has(team): return _team_cache[team]
	var f := ""
	if DB.factions.has(team): f = team
	else:
		var lf = DB.locations.get(team, {}).get("faction", "")
		if lf is String and lf != "" and DB.factions.has(lf): f = lf
	_team_cache[team] = f
	return f

static func faction_of(c) -> String:
	## The faction a character answers to: own key `faction`, the template's, then the team.
	if not (c is Dictionary) or c.is_empty(): return ""
	for cand in [c.get("faction", ""), DB.actors.get(String(c.get("tpl", "")), {}).get("faction", "")]:
		if cand is String and cand != "" and DB.factions.has(cand): return cand
	return faction_of_team(String(c.get("team", "")))

static func place_faction() -> String:
	## The faction that holds the place the party stands in ("" = nobody's ground).
	var mv = G.mapview
	if mv != null and is_instance_valid(mv):
		var mf = mv.def.get("faction", "")
		if mf is String and mf != "" and DB.factions.has(mf): return mf
	var lf = DB.locations.get(String(G.state.get("map", "")), {}).get("faction", "")
	return lf if (lf is String and lf != "" and DB.factions.has(lf)) else ""

# ================================================================ standing
static func level_of(rep: int) -> int:
	var lv := -2
	for i in LEVEL_MIN.size():
		if rep >= int(LEVEL_MIN[i]): lv = i - 2
	return lv

static func level_name(lv: int) -> String: return String(LEVEL_NAME.get(clampi(lv, -2, 4), "Neutral"))

static func mut_bias(f: String) -> int:
	## Reputation points the visible mutations are worth with faction f: A08 `G.mut_reaction` (-30 .. 30, attitude x how
	## much shows) when it exists, else attitude x MUT_REP. 0 when nothing shows.
	if G.player.is_empty(): return 0
	if G.has_method("mut_reaction"):
		var r = G.call("mut_reaction", f)
		if r is int or r is float: return clampi(int(r), -30, 30)
	return int(clampf(float(fd(f).get("mut_attitude", 0)), -2.0, 2.0) * MUT_REP) if G.visible_mut() else 0

static func uniform_of(item_id: String) -> String:
	## The faction whose colours this piece of armour is ("" = plain clothes).
	if item_id == "": return ""
	var own = DB.item(item_id).get("faction", "")
	if own is String and own != "" and DB.factions.has(own): return own
	for f in DB.factions:
		if (fd(f).get("uniform", []) as Array).has(item_id): return f
	return ""

static func worn_uniform() -> String:
	if G.player.is_empty(): return ""
	var it = G.player.get("eq", {}).get("armor")
	return uniform_of(String(it.get("id", ""))) if it is Dictionary else ""

static func exposed(f: String) -> bool:
	return int(st()["exposed"].get(f, 0)) > int(G.state["time"])

static func disguise() -> String:
	## The faction the player passes for right now: the worn uniform, unless that faction has seen through it.
	var f := worn_uniform()
	return "" if (f == "" or exposed(f)) else f

static func eff_rep(f: String) -> int:
	var r := G.rep(f) + mut_bias(f)
	var d := disguise()
	if d != "":
		if d == f: r = maxi(r, 0)                       # one of ours, as far as anybody can tell
		elif rivals(f).has(d): r = mini(r, -30)         # the enemy's coat
		elif friends(f).has(d): r += 8
	return clampi(r, -100, 100)

static func standing(f: String) -> int: return level_of(eff_rep(f))

static func bounty(f: String) -> int: return int(st()["bounty"].get(f, 0))

static func on_sight(team: String) -> bool:
	## Called by G.hostile_to_player for a team without an explicit entry in G.state["hostile"].
	var f := faction_of_team(team)
	if f == "": return false
	watch()
	if G.player.is_empty(): return false
	if disguise() == f: return false
	return eff_rep(f) <= HUNT_REP or bounty(f) >= HUNT_BOUNTY

static func hunted(f: String) -> bool:
	return G.state["hostile"].get(f, false) == true or (disguise() != f and (eff_rep(f) <= HUNT_REP or bounty(f) >= HUNT_BOUNTY))

static func access(f: String, lvl := 1) -> bool:
	## Doors, stores and services of a faction: standing of at least `lvl`. A fine on the player's name closes them
	## all; its uniform opens the first level to anybody who has not been found out.
	if not DB.factions.has(f): return false
	var d := disguise()
	if bounty(f) > 0 and d != f: return false
	if d == f and lvl <= 1: return true
	return standing(f) >= lvl

# ---------------------------------------------------------------- ranks (members)
static func _ranks(f: String) -> Array:
	var r = fd(f).get("ranks", [])
	return r if r is Array else []

static func rank(f: String) -> int:
	## 0 = no member rank; 1.. = number of titles above zero that the reputation has reached (members only).
	if not G.member(f): return 0
	var n := 0
	for e in _ranks(f):
		if int(e[0]) > 0 and G.rep(f) >= int(e[0]): n += 1
	return n

static func title(f: String) -> String:
	## What the faction calls the player: non-members never get past the zero title, whatever their reputation.
	var rep := G.rep(f) if G.member(f) else mini(G.rep(f), 0)
	var t := ""
	for e in _ranks(f):
		if rep >= int(e[0]): t = String(e[1])
	return t

static func next_rank(f: String) -> Array:
	## [reputation needed, title] of the next step up, [] at the top.
	for e in _ranks(f):
		if int(e[0]) > G.rep(f): return [int(e[0]), String(e[1])]
	return []

static func stipend_due(f: String) -> int:
	var r := rank(f)
	if r <= 0: return 0
	var weeks := mini(4, int((int(G.state["time"]) - int(st()["paid"].get(f, G.state["time"]))) / STIPEND_WEEK))
	return maxi(0, weeks) * r * int(fd(f).get("stipend", 10))

static func claim_stipend(f: String) -> int:
	var n := stipend_due(f)
	if n <= 0:
		G.say("%s owes you nothing yet. Pay is counted by the week." % fname(f), "dim")
		return 0
	st()["paid"][f] = int(G.state["time"])
	G.give("coin", n, true)
	G.say("%s pays you %d tokens for your rank." % [fname(f), n], "loot")
	return n

static func issue_due(f: String) -> Array:
	## [[item, n]] the faction still owes the member for the ranks reached.
	var out: Array = []
	var have := int(st()["issued"].get(f, 0))
	var iss = fd(f).get("issue", {})
	if not (iss is Dictionary): return out
	for r in range(have + 1, rank(f) + 1):
		for e in iss.get(str(r), []):
			if DB.items.has(e[0]): out.append([String(e[0]), int(e[1]) if e.size() > 1 else 1])
	return out

static func claim_issue(f: String) -> int:
	var due := issue_due(f)
	if due.is_empty():
		G.say("Nothing is waiting for you in the stores of %s." % fname(f), "dim")
		return 0
	for e in due: G.give(e[0], e[1])
	st()["issued"][f] = rank(f)
	return due.size()

# ================================================================ reputation
static func _set_rep(f: String, v: int) -> void:
	G.state["rep"][f] = clampi(v, -100, 100)

static func new_batch() -> void:
	## Forget what happened "in this frame" (tests that do several things in one frame).
	_frame = -1
	_explicit = {}
	_rippled = {}

static func rep_add(f: String, n: int, ripple := true) -> void:
	## G.rep_add: the change itself, then what the neighbours make of it. Helping a faction costs a third of the gain
	## with each of its rivals and earns a quarter with its allies; harming it does the reverse at a quarter. A faction
	## that gets its own rep_add in the same frame (a quest stage that lists every consequence) keeps exactly that.
	if n == 0: return
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_explicit = {}
		_rippled = {}
	if n == -25 and String(_provoked.get("team", "")) == f and int(_provoked.get("frame", -1)) == frame:
		return                                           # Combat._provoke: settled as a crime when the fight is over
	if _rippled.has(f):
		_set_rep(f, G.rep(f) - int(_rippled[f]))
		_rippled.erase(f)
	_explicit[f] = true
	var before := G.rep(f)
	var rank0 := rank(f)
	_set_rep(f, before + n)
	G.say("%s reputation %s%d." % [fname(f), "+" if n >= 0 else "", n], "good" if n >= 0 else "bad")
	if ripple and DB.factions.has(f):
		var notes: Array = []
		var moves := {}
		for e in rivals(f): moves[e] = -int(n / 3.0) if n > 0 else int(-n / 4.0)
		for a in friends(f): moves[a] = int(n / 4.0)
		for o in moves:
			var d := int(moves[o])
			if d == 0 or _explicit.has(o): continue
			var ob := G.rep(o)
			_set_rep(o, ob + d)
			_rippled[o] = int(_rippled.get(o, 0)) + (G.rep(o) - ob)
			notes.append("%s %s%d" % [fname(o, true), "+" if d > 0 else "", d])
			_after_change(o, ob, rank(o), 0)
		if not notes.is_empty(): G.say("Word gets around: %s." % ", ".join(notes), "dim")
	_after_change(f, before, rank0, n)
	G.changed.emit()

static func _after_change(f: String, before: int, rank0: int, gained: int) -> void:
	var now := G.rep(f)
	var l0 := level_of(before)
	var l1 := level_of(now)
	if l1 != l0:
		G.say("Your standing with %s is now: %s." % [fname(f), level_name(l1)], "good" if l1 > l0 else "bad")
	if G.member(f):
		if now <= HUNT_REP:
			leave(f, true)
		else:
			var r1 := rank(f)
			if r1 > rank0:
				G.say("%s raises you to %s." % [fname(f), title(f)], "quest")
				Audio.sfx("quest_update")
			elif r1 < rank0:
				G.say("%s reduces you to %s." % [fname(f), title(f)], "bad")
	if gained > 0 and not _joining:
		# a member of a rival hears whom the player has been working for
		for r in rivals(f):
			if not G.member(r): continue
			var s: Dictionary = st()["suspicion"]
			s[r] = int(s.get(r, 0)) + gained
			if int(s[r]) >= SUSPICION_LIMIT:
				s.erase(r)
				G.say("%s has learned whom else you serve." % fname(r), "bad")
				leave(r, true)
	if (before <= HUNT_REP) != (now <= HUNT_REP): refresh_map()

static func refresh_map() -> void:
	var mv = G.mapview
	if mv != null and is_instance_valid(mv) and mv.has_method("refresh_hostility") and mv.get("player") != null: mv.refresh_hostility()

# ---------------------------------------------------------------- membership
static func join(f: String) -> bool:
	if not DB.factions.has(f) or G.member(f): return false
	G.set_flag("member_" + f)
	G.state["flags"].erase("left_" + f)
	st()["paid"][f] = int(G.state["time"])
	st()["suspicion"].erase(f)
	var first := 0
	for e in _ranks(f):
		if int(e[0]) > 0:
			first = int(e[0])
			break
	G.say("You are now of %s." % fname(f), "quest")
	_joining = true
	if G.rep(f) < first:
		rep_add(f, first - G.rep(f))
		if G.rep(f) < first: _set_rep(f, first)      # word that got around in the same moment does not cost the first rank
	else: G.say("%s enters you as %s." % [fname(f), title(f)], "quest")
	_joining = false
	for r in rivals(f):
		if G.member(r):
			var s: Dictionary = st()["suspicion"]
			s[r] = int(s.get(r, 0)) + 10
	G.changed.emit()
	return true

static func leave(f: String, expelled := false) -> void:
	if not G.member(f): return
	G.state["flags"]["member_" + f] = false
	G.state["flags"]["left_" + f] = true
	st()["issued"].erase(f)
	st()["paid"].erase(f)
	if expelled:
		G.say("%s strikes your name from its rolls." % fname(f), "bad")
		if G.rep(f) > HUNT_REP: rep_add(f, -30, false)
	else:
		G.say("You are no longer of %s." % fname(f), "bad")
		rep_add(f, -20, false)
	G.changed.emit()

# ================================================================ crimes
static func crime(f: String, kind: String, count := 1, what := "") -> void:
	## A crime that the faction knows of: reputation, a bounty, an entry in the record. `count`: how many times
	## (several killings in one fight count 30, then 10 each, to at most -60).
	if not DB.factions.has(f) or not CRIMES.has(kind): return
	var cd: Dictionary = CRIMES[kind]
	var rep_loss := int(cd["rep"])
	if count > 1: rep_loss = maxi(-60, int(cd["rep"]) + int(cd["rep"] / 3.0) * (count - 1))
	var b := int(cd["bounty"]) * maxi(1, count)
	var s := st()
	(s["crimes"] as Array).append({"t": int(G.state["time"]), "f": f, "kind": kind, "text": what if what != "" else String(cd["name"]), "n": count})
	while (s["crimes"] as Array).size() > 24: (s["crimes"] as Array).pop_front()
	G.say("%s knows of it: %s%s." % [fname(f), String(cd["name"]).to_lower(), (" (%d)" % count) if count > 1 else ""], "bad")
	if b > 0:
		s["bounty"][f] = bounty(f) + b
		s["cut"].erase(f)
		G.say("%s sets %d tokens against your name (%d in all)." % [fname(f, true), b, bounty(f)], "bad")
	rep_add(f, rep_loss)
	refresh_map()

static func bounty_add(f: String, n: int) -> void:
	if not DB.factions.has(f): return
	st()["bounty"][f] = maxi(0, bounty(f) + n)
	if bounty(f) <= 0: clear_bounty(f, true)
	G.changed.emit()

static func bounty_cost(f: String, broker := false) -> int:
	return int(ceil(bounty(f) * (BROKER_FEE if broker else 1.0)))

static func clear_bounty(f: String, quiet := false) -> void:
	## The matter is closed: no bounty, and the teams of that faction stop hunting for it.
	var s := st()
	s["bounty"].erase(f)
	s["cut"].erase(f)
	for team in (s["heat"] as Dictionary).keys():
		if faction_of_team(team) == f:
			s["heat"].erase(team)
			G.state["hostile"].erase(team)
	if not quiet: G.say("%s closes the matter. Nothing stands against your name there." % fname(f), "good")
	refresh_map()
	G.changed.emit()

static func pay_bounty(f: String, broker := false) -> bool:
	var cost := bounty_cost(f, broker)
	if cost <= 0: return true
	if G.money() < cost:
		G.say("You need %d tokens to settle what %s holds against you." % [cost, fname(f)], "bad")
		return false
	G.remove_item(G.player, "coin", cost)
	G.say("You pay %d tokens%s." % [cost, " through a go-between" if broker else ""], "loot")
	clear_bounty(f)
	return true

static func cut_bounty(f: String, pct := 50) -> bool:
	## Talked down once: the bounty shrinks by pct. False when there is nothing to cut or it was cut already.
	if bounty(f) <= 0 or st()["cut"].get(f, false): return false
	st()["bounty"][f] = maxi(1, int(bounty(f) * (100 - clampi(pct, 0, 100)) / 100.0))
	st()["cut"][f] = true
	G.say("The bounty of %s on you is now %d tokens." % [fname(f, true), bounty(f)], "good")
	G.changed.emit()
	return true

static func pardon_cost(f: String) -> int:
	## A bought peace: the bounty through a go-between, and 12 tokens for every point of reputation below -40.
	return bounty_cost(f, true) + maxi(0, -40 - G.rep(f)) * 12

static func pardon(f: String) -> bool:
	var cost := pardon_cost(f)
	if cost <= 0: return true
	if G.money() < cost:
		G.say("A peace with %s costs %d tokens." % [fname(f), cost], "bad")
		return false
	G.remove_item(G.player, "coin", cost)
	G.say("You pay %d tokens for a letter of peace." % cost, "loot")
	if G.rep(f) < -40:
		var before := G.rep(f)
		_set_rep(f, -40)
		_after_change(f, before, 0, 0)
	st()["exposed"].erase(f)
	G.state["hostile"].erase(f)
	clear_bounty(f)
	return true

static func witnesses(f: String, team := "") -> Array:
	## Actors on the map who would tell faction f what the player is doing right now: its own people (and the
	## people of `team`), awake, who can see the player. Sneaking and darkness shorten how far they see (a burning
	## flashlight takes the darkness away).
	var out: Array = []
	var mv = G.mapview
	if mv == null or not is_instance_valid(mv) or mv.get("player") == null: return out
	var pl = mv.player
	var dark := 0.75 if mv.darkness() > 12 and not mv.lamp_shines() else 1.0      # nobody is hidden by the dark under their own lamp
	var sneak := clampf(1.0 - Rules.skill(G.player, "stealth") / 130.0, 0.15, 1.0) if pl.sneaking else 1.0
	for a in mv.actors:
		if a == pl or a.dead or not is_instance_valid(a): continue
		var c: Dictionary = a.c
		if c.get("team", "") == "player" or c.get("companion", false) or c.get("unconscious", false) or c.get("asleep", false): continue
		if not ((f != "" and faction_of(c) == f) or (team != "" and String(c.get("team", "")) == team)): continue
		var rng := int(float(Rules.sight(c)) * sneak * (1.0 if Rules.has_flag(c, "night_vision") else dark) * (mv.weather_sight() if mv.has_method("weather_sight") else 1.0))
		if mv.hex_dist(a.hex, pl.hex) <= rng and mv.los(a.hex, pl.hex): out.append(a)
	return out

static func witnessed(f: String) -> bool: return not witnesses(f).is_empty()

static func caught_by(f: String):
	## Somebody of faction f who notices what the player's hands are doing, or null. In plain view everybody who can
	## see the player notices; a sneaking player slips past each watcher with a chance that grows with Stealth.
	var ws := witnesses(f)
	if ws.is_empty(): return null
	var mv = G.mapview
	if mv.player.sneaking:
		var miss := clampf(Rules.skill(G.player, "stealth") * 0.7 + (20.0 if mv.darkness() > 12 and not mv.lamp_shines() else 0.0), 0.0, 90.0)
		for a in ws:
			var roll := roll_override if roll_override >= 0.0 else randf() * 100.0
			if roll >= miss: return a
		return null
	return ws[0]

static func deed(f: String, kind: String, what := "") -> bool:
	## Something done against faction f that is only a crime if one of them notices. True = it is on record.
	var a = caught_by(f)
	if a == null:
		G.say("Nobody saw it.", "dim")
		return false
	a.bark("Thief!" if kind == "theft" else "You there. Stop.")
	crime(f, kind, 1, what)
	return true

static func steal(f: String, item: String, n := 1) -> bool:
	## The player takes something that belongs to faction f. Returns true when somebody saw it (a theft on record).
	if DB.items.has(item) and n > 0: G.give(item, n)
	return deed(f, "theft", "Theft: %s" % String(DB.item(item).get("name", "goods")))

static func tell(f: String) -> void:
	## Where the player stands with faction f, in numbers: to the log, and as `{rumour}` for the text of the dialogue
	## node whose `do` calls this (dialogue texts cannot hold numbers themselves).
	var parts: Array = ["%s: reputation %s%d, standing %s" % [fname(f), "+" if G.rep(f) > 0 else "", G.rep(f), level_name(standing(f))]]
	if title(f) != "": parts[0] += ", entered as %s" % title(f)
	var nx := next_rank(f)
	if G.member(f) and not nx.is_empty(): parts.append("Next step: %s at %d" % [nx[1], nx[0]])
	if bounty(f) > 0: parts.append("Against your name: %d tokens (%d through a go-between)" % [bounty(f), bounty_cost(f, true)])
	var due := stipend_due(f)
	if due > 0: parts.append("Pay waiting: %d tokens" % due)
	var mb := mut_bias(f)
	if mb != 0: parts.append("What shows on you counts %s%d" % ["+" if mb > 0 else "", mb])
	var text := ". ".join(parts) + "."
	G.ctx["rumour"] = "[%s]" % text
	G.say(text, "bad" if bounty(f) > 0 else "info")

static func can_cut(f: String) -> bool:
	## A bounty can be talked down once.
	return bounty(f) > 0 and not st()["cut"].get(f, false)

static func quote(skip := "") -> String:
	## What a go-between would charge to settle the player's troubles with every faction but `skip` (the go-between's
	## own). Also left as `{rumour}` for the dialogue node that asks.
	var parts: Array = []
	for f in MAJOR:
		if f == skip: continue
		if G.rep(f) < -40: parts.append("a letter of peace with %s, %d tokens" % [fname(f), pardon_cost(f)])
		elif bounty(f) > 0: parts.append("the claim of %s, %d tokens" % [fname(f), bounty_cost(f, true)])
	var text := "Nothing stands against your name that a go-between could settle." if parts.is_empty() else "Through a go-between: %s." % "; ".join(parts)
	G.ctx["rumour"] = "[%s]" % text
	return text

# ---------------------------------------------------------------- disguise
static func disguise_needed(f: String) -> bool:
	## Is the uniform hiding anything? A welcome guest in the right coat has nothing to fear from a second look.
	if G.member(f) and bounty(f) <= 0 and G.rep(f) > -25: return false
	return true

static func disguise_score() -> int:
	## Chance in percent that one of the faction looks at the player and sees one of their own.
	var f := worn_uniform()
	var p: Dictionary = G.player
	var s := 35.0 + Rules.skill(p, "stealth") * 0.2 + Rules.skill(p, "persuasion") * 0.25 + Rules.attr(p, "CHA") * 2.0
	if p.get("eq", {}).get("head") is Dictionary: s += 8.0
	if G.visible_mut():
		var att := int(fd(f).get("mut_attitude", 0))
		s += 12.0 if att > 0 else (-35.0 if att < 0 else -10.0)
	return clampi(int(s), 5, 95)

static func inspect(a) -> bool:
	## One of the faction takes a second look. False = seen through: false colours, and the coat is useless for a day.
	var f := worn_uniform()
	if f == "": return true
	var roll := roll_override if roll_override >= 0.0 else randf() * 100.0
	if roll < float(disguise_score()): return true
	st()["exposed"][f] = int(G.state["time"]) + 1440
	var who := "Somebody"
	if a != null and is_instance_valid(a):
		who = String(a.c.get("name", who))
		a.bark("That is not your coat.")
	G.say("%s looks twice. The uniform fits; the face in it does not." % who, "bad")
	crime(f, "false_colours")
	refresh_map()
	return false

# ---------------------------------------------------------------- prices, words
static func trade_faction() -> String:
	## Whose standing sets the prices: the merchant of the open trade window, else the speaker of the dialogue,
	## else the faction that holds the place.
	var m = null
	var mv = G.mapview
	if mv != null and is_instance_valid(mv):
		var gs = mv.get_parent()
		if gs != null and gs.get("window_name") == "barter" and gs.get("window") != null and is_instance_valid(gs.window):
			m = gs.window.get("_m")
	if not (m is Dictionary) or m.is_empty(): m = G.ctx.get("actor")
	var f := faction_of(m)
	return f if f != "" else place_faction()

static func price_mult(buying: bool, f := "") -> float:
	## Rules.buy_price / sell_price multiply by this. Standing moves prices from +50% (hunted, in disguise at best)
	## to -20%; a member saves 2% more per rank; an open bounty costs 10%.
	if G.player.is_empty(): return 1.0
	if f == "": f = trade_faction()
	if f == "": return 1.0
	var lv := standing(f)
	var k := float((BUY_MULT if buying else SELL_MULT).get(lv, 1.0))
	if buying:
		k *= 1.0 - 0.02 * rank(f)
		if bounty(f) > 0 and disguise() != f: k *= 1.1
	return k

static func greeting(f: String) -> String:
	## A line a member of the faction says on seeing the player, chosen by standing (data key `greet`).
	var g = fd(f).get("greet", {})
	if not (g is Dictionary): g = {}
	var lv := clampi(standing(f), -2, 2)
	if G.member(f) and lv >= 1 and g.has("member"): return G.fmt(String(g["member"]))
	if g.has(str(lv)): return G.fmt(String(g[str(lv)]))
	return ["You have a nerve.", "Keep your distance.", "Traveller.", "Good to see you.", "Welcome back, friend."][lv + 2]

static func mut_text(f: String) -> String:
	var att := clampi(int(fd(f).get("mut_attitude", 0)), -2, 2)
	return String({-2: "Hunts the changed", -1: "Distrusts mutation", 0: "Indifferent to mutation", 1: "Accepts the changed", 2: "Reveres mutation"}[att])

static func effects(f: String) -> Array:
	## What the present standing means in practice, as lines for the factions window.
	var out: Array = []
	var lv := standing(f)
	var d := disguise()
	if G.state["hostile"].get(f, false) == true: out.append("Up in arms against you after what you did.")
	elif d != f and (eff_rep(f) <= HUNT_REP or bounty(f) >= HUNT_BOUNTY): out.append("Attacks you on sight.")
	var buy := price_mult(true, f)
	var sell := price_mult(false, f)
	if absf(buy - 1.0) > 0.001: out.append("Their traders charge you %s%d%%." % ["+" if buy > 1.0 else "-", int(round(absf(buy - 1.0) * 100.0))])
	if absf(sell - 1.0) > 0.001: out.append("They pay you %s%d%% for goods." % ["+" if sell > 1.0 else "-", int(round(absf(sell - 1.0) * 100.0))])
	if bounty(f) > 0: out.append("Bounty on your name: %d tokens. No stores, no services, no work until it is settled." % bounty(f))
	elif lv <= -1: out.append("No work and no favours. Their doors stay shut to you.")
	elif lv == 0: out.append("Strangers' terms: they talk, they trade, they promise nothing.")
	if access(f, 1) and bounty(f) <= 0: out.append("Their stores and quartermasters deal with you.")
	if access(f, 2) and bounty(f) <= 0: out.append("Their closed doors open to you.")
	var mb := mut_bias(f)
	if mb != 0: out.append("What shows on your skin counts %s%d with them." % ["+" if mb > 0 else "", mb])
	if d == f: out.append("You wear their colours: they take you for one of their own until somebody looks twice (%d%% each time)." % disguise_score() if disguise_needed(f) else "You wear their colours.")
	elif d != "" and rivals(f).has(d): out.append("You wear the colours of %s. They will not forget whose coat that is." % fname(d))
	if exposed(f): out.append("They have seen through your disguise. Their uniform will fool nobody for a day.")
	var r := rank(f)
	if r > 0:
		var perks = fd(f).get("perks", [])
		if perks is Array:
			for i in mini(r, perks.size()): out.append(String(perks[i]))
		var due := stipend_due(f)
		out.append("Pay: %d tokens a week%s." % [r * int(fd(f).get("stipend", 10)), (" (%d waiting)" % due) if due > 0 else ""])
		if not issue_due(f).is_empty(): out.append("Stores are holding an issue for your rank.")
	var fl := int(st()["suspicion"].get(f, 0))
	if G.member(f) and fl > 0: out.append("They have begun to ask whom else you work for.")
	return out

static func known(f: String) -> bool:
	## Does the player know enough of the faction to have a dossier on it?
	return MAJOR.has(f) or G.rep(f) != 0 or G.member(f) or G.flag("fac_met_" + f) or bounty(f) > 0

static func leader_known(f: String) -> bool:
	return G.flag("fac_leader_" + f) or G.member(f) or G.rep(f) >= 20 or G.state["world"]["known"].has(String(fd(f).get("hq", "")))

# ================================================================ the watcher (one node under G)
static func watch():
	if not G.is_inside_tree(): return null
	var n = G.get_node_or_null("FactionWatch")
	if n == null:
		n = (load(SELF) as GDScript).new()
		n.name = "FactionWatch"
		G.add_child(n)
	return n

static func on_set_hostile(team: String, v: bool) -> void:
	## G.set_hostile calls this before it changes anything.
	if not v:
		st()["heat"].erase(team)
		return
	var w = watch()
	if w != null: w.note_provocation(team)

var _map = null
var _pending := {}         # team -> {f, name, ids {instance id: true}, seen {instance id: true}, actors [Actor], kills}
var _inspected := {}       # actor instance id -> true (one second look per actor and visit)
var _called := {}          # faction -> true: a guard has called out the fine on this visit
var _greeted := {}
var _acc := 0.0

func _ready() -> void:
	G.request.connect(_on_request)
	G.time_passed.connect(_on_time)

func _process(dt: float) -> void:
	var m = G.mapview
	if m != _map: _bind(m)
	if _map == null: return
	_acc += dt
	if _acc < 0.4: return
	_acc = 0.0
	if _map.get("player") == null or _map.paused or _map.in_combat or G.player.is_empty(): return
	_tick()

func _bind(m) -> void:
	# the old map is gone: what was still open there is settled on what was known last
	for team in _pending.keys(): _settle(team, false)
	_pending = {}
	_inspected = {}
	_called = {}
	_greeted = {}
	_map = m if (m != null and is_instance_valid(m)) else null
	if _map == null: return
	var cb = _map.get("combat")
	if cb != null:
		if not cb.killed.is_connected(_on_killed): cb.killed.connect(_on_killed)
		if not cb.ended.is_connected(_on_ended): cb.ended.connect(_on_ended)

func has_pending(team: String) -> bool: return _pending.has(team)

func note_provocation(team: String) -> void:
	## The party has just attacked somebody of `team` who was at peace with it (Combat._provoke). Nothing is charged
	## yet: who lives to tell decides that when the fight is over.
	var m = G.mapview
	if m == null or not is_instance_valid(m) or m.get("combat") == null or not m.combat.active or m.get("player") == null: return
	var f := faction_of_team(team)
	if f == "": return
	if m != _map: _bind(m)
	_provoked = {"team": team, "frame": Engine.get_process_frames()}
	if _pending.has(team): return
	var inn: Array = []
	for a in m.actors:
		if a == m.player or a.dead or a.c.get("companion", false) or String(a.c.get("team", "")) != team: continue
		inn.append(a)
	if inn.is_empty():
		_provoked = {}
		return
	# the one who was struck: Combat.start has just marked them hostile, the rest of the team is still at peace
	var victim = null
	for a in inn:
		if a.hostile_now and (victim == null or m.hex_dist(a.hex, m.player.hex) < m.hex_dist(victim.hex, m.player.hex)): victim = a
	if victim == null and m.hover_actor != null and inn.has(m.hover_actor): victim = m.hover_actor
	if victim == null:
		for a in inn:
			if victim == null or m.hex_dist(a.hex, m.player.hex) < m.hex_dist(victim.hex, m.player.hex): victim = a
	var p := {"f": f, "name": String(victim.c.get("name", "somebody")), "ids": {}, "seen": {}, "actors": inn, "kills": 0}
	for a in inn:
		p["ids"][a.get_instance_id()] = true
		var sees: bool = a == victim or ((m.hex_dist(a.hex, m.player.hex) <= Rules.sight(a.c) and m.los(a.hex, m.player.hex)) or (m.hex_dist(a.hex, victim.hex) <= Rules.sight(a.c) and m.los(a.hex, victim.hex)))
		if sees and not a.c.get("asleep", false): p["seen"][a.get_instance_id()] = true
	# whoever holds the ground does not care whose guest was attacked, only that it happened in front of them
	var pf := place_faction()
	if pf != "" and pf != f:
		var keepers := witnesses(pf)
		if not keepers.is_empty():
			p["peace"] = pf
			p["keepers"] = keepers
	_pending[team] = p

func _on_killed(tgt, att) -> void:
	if tgt == null or not is_instance_valid(tgt): return
	var by_party: bool = att != null and is_instance_valid(att) and att.c.get("team", "") == "player"
	for team in _pending:
		var p: Dictionary = _pending[team]
		if p["ids"].has(tgt.get_instance_id()):
			p["seen"].erase(tgt.get_instance_id())
			if by_party: p["kills"] = int(p["kills"]) + 1

func _on_ended() -> void:
	for team in _pending.keys(): _settle(team, true)
	_pending = {}

func _settle(team: String, live: bool) -> void:
	## The fight is over (live) or the map is gone. Somebody of the team who saw it, or fought in it, and lives: the
	## faction hears of it. Nobody left: nothing happened that anybody can prove.
	var p: Dictionary = _pending[team]
	var f := String(p["f"])
	var told := false
	if live:
		for a in p["actors"]:
			if a == null or not is_instance_valid(a) or a.dead: continue
			if p["seen"].has(a.get_instance_id()) or a.aware: told = true
	else:
		told = not (p["seen"] as Dictionary).is_empty()
	if told:
		st()["heat"][team] = int(G.state["time"]) + HEAT_MINUTES
		if int(p["kills"]) > 0: crime(f, "murder", int(p["kills"]), "Killing of %s" % p["name"] if int(p["kills"]) == 1 else "Killing of %s and %d more" % [p["name"], int(p["kills"]) - 1])
		else: crime(f, "assault", 1, "Assault on %s" % p["name"])
	else:
		G.state["hostile"].erase(team)
		G.say("Nobody is left to say what happened here. %s will never know." % fname(f), "dim")
		refresh_map()
	if p.has("peace"):
		var left := not live
		for a in p.get("keepers", []):
			if a != null and is_instance_valid(a) and not a.dead: left = true
		if left: crime(String(p["peace"]), "breach", 1, "Breach of the peace: %s attacked" % p["name"])

func _on_request(what: String, arg) -> void:
	if what != "loot" or not (arg is Dictionary): return
	var pd = G.ctx.get("prop")
	if not (pd is Dictionary) or String(pd.get("owner", "")) == "": return
	var cd = pd.get("container")
	if not (cd is Dictionary) or not is_same(cd.get("inv"), arg.get("inv")): return
	var owner_id := String(pd["owner"])
	var f := owner_id if DB.factions.has(owner_id) else faction_of_team(owner_id)
	if f == "" or access(f, 2): return
	var day := int(int(G.state["time"]) / 1440)
	if int(pd.get("theft_day", -1)) == day: return
	var ws := witnesses(f, owner_id)
	if ws.is_empty() or (caught_by(f) == null and _map != null and _map.player.sneaking): return
	pd["theft_day"] = day
	ws[0].bark("Hands off. That is not yours.")
	crime(f, "theft", 1, "Theft from %s" % String(pd.get("name", "a store")).to_lower())

func _on_time(_minutes: int) -> void:
	var s := st()
	var now := int(G.state["time"])
	var cooled := false
	for team in (s["heat"] as Dictionary).keys():
		if now >= int(s["heat"][team]):
			s["heat"].erase(team)
			G.state["hostile"].erase(team)
			cooled = true
	for f in (s["exposed"] as Dictionary).keys():
		if now >= int(s["exposed"][f]):
			s["exposed"].erase(f)
			cooled = true
	var day := int(now / 1440)
	if int(s.get("day", day)) < day:
		# small fines are forgotten in time, large ones never
		for i in day - int(s.get("day", day)):
			for f in (s["bounty"] as Dictionary).keys():
				var b := int(s["bounty"][f])
				if b <= 150: s["bounty"][f] = maxi(0, b - 10 - int(b / 10.0))
				if int(s["bounty"][f]) <= 0:
					s["bounty"].erase(f)
					G.say("%s has stopped asking after you." % fname(f), "dim")
					cooled = true
	s["day"] = day
	if cooled: refresh_map()

func _tick() -> void:
	var m = _map
	var pl = m.player
	var d := disguise()
	for a in m.actors:
		if a == pl or a.dead or a.hostile_now or a.moving: continue
		var c: Dictionary = a.c
		if c.get("companion", false) or c.get("team", "") == "player" or c.get("unconscious", false) or c.get("asleep", false): continue
		var f := faction_of(c)
		if f == "": continue
		var dist: int = m.hex_dist(a.hex, pl.hex)
		if dist > 5 or not m.los(a.hex, pl.hex): continue
		var iid: int = a.get_instance_id()
		if d == f and dist <= 3 and not _inspected.has(iid) and disguise_needed(f) and (c.get("tags", []) as Array).has("human"):
			_inspected[iid] = true
			if not inspect(a): return
			continue
		if bounty(f) > 0 and d != f and not _called.has(f) and c.get("ai", "") == "guard":
			_called[f] = true
			a.face_hex(pl.hex)
			a.bark("You. %d tokens stand against your name." % bounty(f))
			G.say("%s has a fine on you: %d tokens. Pay somebody who speaks for them, or stay out of sight." % [fname(f), bounty(f)], "bad")
			continue
		if dist <= 3 and not _greeted.has(iid) and DB.actors.get(String(c.get("tpl", "")), {}).get("greets", false):
			_greeted[iid] = true
			a.face_hex(pl.hex)
			a.bark(greeting(f))
