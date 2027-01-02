extends RefCounted
## A home of one's own: what stands there, what lies in the lockers, who lives there, and who comes to take it away again.
## Data: data/homes.json. State: G.state["homes"][id] = {since, up: {build: minute}, broken: {build: true}, store: [items], lodgers: {companion: bed},
## wage_day, unpaid, water_day, crop_at, next (minute of the next raid), raid: {at, who, party: [templates], waiting}, won, lost, log: [[day, text], ...]}.
## The map side (raids one can fight, people at home) is scripts/world/ext/home.gd; the window is scripts/ui/windows/home.gd. Docs: section 49.
const PATH := "res://data/homes.json"
static var _d := {}

static func data() -> Dictionary:
	if _d.is_empty(): _d = DB.read_json(PATH, {})
	return _d
static func def(id: String) -> Dictionary: return data().get(id, {}) if data().get(id) is Dictionary else {}
static func ids() -> Array:
	var out: Array = []
	for k in data():
		if data()[k] is Dictionary and data()[k].has("builds"): out.append(k)
	return out
static func at_map(mid: String) -> String:
	for id in ids():
		if (def(id).get("maps", []) as Array).has(mid): return id
	return ""
static func here() -> String: return at_map(String(G.state.get("map", "")))
static func all() -> Dictionary:
	if not (G.state.get("homes") is Dictionary): G.state["homes"] = {}
	return G.state["homes"]
static func owned(id: String) -> bool: return all().has(id)
static func state(id: String) -> Dictionary: return all().get(id, {})
static func mine() -> Array:
	var out: Array = []
	for id in ids():
		if owned(id): out.append(id)
	return out
static func now() -> int: return int(G.state["time"])

# ---------------------------------------------------------------- owning
static func own(id: String, how := "") -> void:
	if owned(id) or def(id).is_empty(): return
	var r: Dictionary = data()["raids"]
	all()[id] = {"since": now(), "how": how, "up": {}, "broken": {}, "store": [], "lodgers": {}, "wage_day": G.day(), "unpaid": 0, "water_day": 0, "crop_at": 0, "won": 0, "lost": 0, "log": [], "raid": {},
		"next": now() + int(randf_range(float(r["first"][0]), float(r["first"][1])) * 1440.0)}
	note(id, "This is home now.")
	G.set_flag("hm_own_" + id)
	G.say("%s is yours." % def(id)["name"], "good")
	Audio.sfx("quest_done" if Audio.has_method("has") and Audio.has("quest_done") else "ui_open")
	G.changed.emit()

static func has(id: String, b: String) -> bool:
	if not owned(id): return false
	if b == "own": return true
	var s := state(id)
	return s["up"].has(b) and not s["broken"].has(b)

static func note(id: String, text: String) -> void:
	var l: Array = state(id)["log"]
	l.append([G.day(), text])
	while l.size() > 30: l.pop_front()

# ---------------------------------------------------------------- lockers
static func store(id: String) -> Array: return state(id).get("store", [])
static func in_store(id: String, item: String) -> int:
	var n := 0
	for it in store(id):
		if it["id"] == item: n += int(it.get("n", 1))
	return n
static func count(id: String, item: String) -> int: return in_store(id, item) + G.count_item(G.player, item)
static func from_store(id: String, item: String, n: int) -> int:
	## Takes up to n out of the lockers, the cheapest pieces first; returns what is still missing.
	var l := store(id)
	var own_: Array = l.filter(func(x): return x["id"] == item)
	own_.sort_custom(func(a, b): return Rules.item_value(a) < Rules.item_value(b))
	for it in own_:
		if n <= 0: break
		var k := mini(n, int(it.get("n", 1)))
		n -= k
		if k >= int(it.get("n", 1)): l.erase(it)
		else: it["n"] = int(it["n"]) - k
	return n
static func take(id: String, item: String, n: int) -> void:
	var left := from_store(id, item, n)
	if left > 0: G.remove_item(G.player, item, left)
static func put(id: String, item: String, n: int) -> void:
	for it in store(id):
		if it["id"] == item and not it.has("uid"):
			it["n"] = int(it.get("n", 1)) + n
			return
	store(id).append(G.make_item(item, n))

# ---------------------------------------------------------------- building
static func cost(id: String, b: String) -> Array:
	## Repairs cost half, rounded up.
	var c: Array = def(id)["builds"][b].get("cost", [])
	if not state(id).get("broken", {}).has(b): return c
	return c.map(func(e): return [e[0], int(ceil(float(e[1]) / 2.0))])
static func problems(id: String, b: String) -> Array:
	var out: Array = []
	if not owned(id): return ["It is not yours."]
	var bd: Dictionary = def(id)["builds"].get(b, {})
	if bd.is_empty(): return ["Nobody knows how to build that."]
	if has(id, b): return ["It stands already."]
	for n in bd.get("needs", []):
		if not has(id, n): out.append("First: %s." % String(def(id)["builds"][n]["name"]).to_lower())
	for e in cost(id, b):
		var lack := int(e[1]) - count(id, e[0])
		if lack > 0: out.append("Missing: %d x %s." % [lack, DB.item(e[0]).get("name", e[0])])
	if G.mapview != null and is_instance_valid(G.mapview) and G.mapview.in_combat: out.append("Not during a fight.")
	return out
static func hours(id: String, b: String) -> float:
	## Everybody who lives here lends a hand.
	var h := float(def(id)["builds"][b].get("h", 0))
	if state(id)["broken"].has(b): h *= 0.5
	return h * pow(0.8, mini(3, state(id)["lodgers"].size() + G.companions()))
static func build(id: String, b: String) -> bool:
	if not problems(id, b).is_empty(): return false
	var again: bool = state(id)["broken"].has(b)
	for e in cost(id, b): take(id, e[0], int(e[1]))
	var h := hours(id, b)
	state(id)["broken"].erase(b)
	state(id)["up"][b] = now()
	if b == "garden" or b == "grow": state(id)["crop_at"] = now() + 2880
	if b.begins_with("guard"): note(id, "A guard has been hired.")
	else: note(id, "%s: %s." % [def(id)["builds"][b]["name"], "mended" if again else "built"])
	if h > 0.0: G.add_time(h)
	if not b.begins_with("guard"): G.add_xp(20 if again else 60)
	G.say("%s: done." % def(id)["builds"][b]["name"], "good")
	return true

static func complete(id: String) -> void:
	## Everything in the book stands (pictures and tests; the game itself never calls this).
	own(id, "test")
	for b in def(id)["order"]: state(id)["up"][b] = now()
	state(id)["next"] = now() + 90000000

# ---------------------------------------------------------------- who lives here
static func bed_of(cid: String) -> Array:
	for id in mine():
		if state(id)["lodgers"].has(cid): return [id, String(state(id)["lodgers"][cid])]
	return []
static func free_bed(id: String) -> String:
	for b in def(id)["beds"]:
		if has(id, b) and not state(id)["lodgers"].values().has(b): return b
	return ""
static func lodge(cid: String, id: String) -> bool:
	if not bed_of(cid).is_empty(): return true
	var b := free_bed(id)
	if b == "": return false
	state(id)["lodgers"][cid] = b
	return true
static func move_out(cid: String) -> void:
	for id in mine(): state(id)["lodgers"].erase(cid)
static func place_of(cid: String) -> Dictionary:
	## {"map", "hex", "name"} for companions.gd home_of(): where somebody who lives in one of the player's homes is to be found.
	var b := bed_of(cid)
	if b.is_empty(): return {}
	return {"map": String(def(b[0])["map"]), "hex": def(b[0])["beds"][b[1]], "name": String(def(b[0])["name"])}
static func residents(id: String) -> Array:
	var out: Array = []
	var ros: Dictionary = G.state.get("roster", {}) if G.state.get("roster") is Dictionary else {}
	for cid in state(id).get("lodgers", {}):
		var r = ros.get(cid)
		if r is Dictionary and String(r.get("state", "")) == "home" and r.get("c") is Dictionary and int(r["c"].get("hp", 1)) > 0: out.append(r["c"])
	return out

# ---------------------------------------------------------------- defence and threat
static func defence(id: String) -> int:
	var n := int(def(id).get("base", 0))
	for b in state(id).get("up", {}):
		if has(id, b): n += int(def(id)["builds"].get(b, {}).get("def", 0))
	for c in residents(id): n += 2 + int(c.get("level", 1)) / 2
	for a in def(id).get("allies", []):                        # who stands at the gate for reasons of their own: [condition, how much, ...]
		if G.eval(String(a[0])): n += int(a[1])
	return n
static func threat_of(party: Array) -> int:
	var n := 0
	for t in party: n += 1 + int(DB.actors.get(String(t), {}).get("level", 1))
	return n
static func threat(id: String) -> int:
	var s := state(id)
	if s["raid"].has("party"): return threat_of(s["raid"]["party"])
	return int(round(budget(id)))
static func budget(id: String) -> float: return 5.0 + 1.1 * float(G.level()) + 1.0 * float(mini(8, int(state(id)["won"]))) - 1.5 * float(mini(2, int(state(id)["lost"])))
static func odds(id: String, party: Array) -> float: return clampf(0.5 + 0.07 * float(defence(id) - threat_of(party)), 0.05, 0.97)
static func odds_text(id: String) -> String:
	var d := defence(id) - threat(id)
	if d >= 5: return "They would think twice."
	if d >= 1: return "It would hold, most likely."
	if d >= -3: return "It could go either way."
	return "It would be taken apart."
static func someone_watching(id: String) -> bool:
	return G.eval(def(id).get("keeper_if", "false")) or has(id, "watch") or has(id, "guard1") or not residents(id).is_empty()

static func make_party(id: String) -> Array:
	var left := budget(id)
	var out: Array = []
	var kinds: Array = data()["raids"]["kinds"]
	while left >= 2.0 and out.size() < 9:
		var can: Array = kinds.filter(func(k): return float(k[1]) + 1.0 <= left and (int(k[1]) < 6 or (G.level() >= 5 and not out.has(k[0]))) and int(k[1]) <= G.level() + 2)
		if can.is_empty(): break
		var k: Array = can[randi() % can.size()]
		out.append(k[0])
		left -= float(k[1]) + 1.0
	if out.is_empty(): out = ["raider_scav", "raider_scav"]
	return out

# ---------------------------------------------------------------- time
static func tick() -> void:
	for id in mine(): _tick(id)
static func _tick(id: String) -> void:
	var s := state(id)
	# wages, once a day
	while int(s["wage_day"]) < G.day():
		s["wage_day"] = int(s["wage_day"]) + 1
		for b in ["guard2", "guard1"]:
			if not s["up"].has(b): continue
			var w := int(def(id)["builds"][b].get("wage", 0))
			if in_store(id, "coin") >= w:
				from_store(id, "coin", w)
				continue
			s["unpaid"] = int(s["unpaid"]) + 1
			if int(s["unpaid"]) >= 2:
				s["unpaid"] = 0
				s["up"].erase(b)
				note(id, "A guard left. There were no tokens in the lockers.")
				G.say("%s: a guard has left. Nobody had put tokens into the lockers." % def(id)["name"], "bad")
			else: G.say("%s: there are no tokens in the lockers for the guards. They will give it one more day." % def(id)["name"], "bad")
	# raids (nobody comes to a place nobody knows of: def "quiet")
	if def(id).has("quiet"): return
	var r: Dictionary = s["raid"]
	var rd: Dictionary = data()["raids"]
	if r.is_empty():
		var ahead := int(rd["warn_watch_h"] if has(id, "watch") else rd["warn_h"]) * 60
		if now() >= int(s["next"]) - ahead:
			var at := maxi(int(s["next"]), now() + mini(ahead, 360))
			s["raid"] = {"at": at, "who": rd["names"][randi() % rd["names"].size()] if int(s["won"]) + int(s["lost"]) > 0 else rd["names"][0], "party": make_party(id), "told": someone_watching(id)}
			if s["raid"]["told"]: _warn(id)
	elif r.get("on", false):
		if here() != id: resolve(id, r.get("left", []))          # the player has left in the middle of it
	elif now() >= int(r["at"]):
		if here() == id: r["waiting"] = true          # the map side takes it from here (scripts/world/ext/home.gd)
		else: resolve(id)
static func _warn(id: String) -> void:
	var r: Dictionary = state(id)["raid"]
	var hrs := maxi(1, int(round(float(int(r["at"]) - now()) / 60.0)))
	G.say("News from %s: the arm is up. %s will be at the gate in about %d hours." % [def(id)["name"], String(r["who"]).substr(0, 1).to_upper() + String(r["who"]).substr(1), hrs], "bad")
	note(id, "The arm is up: %s, %s." % [r["who"], count_text(r["party"].size())])
	Audio.sfx("ui_error")
	G.changed.emit()
static func count_text(n: int) -> String: return "two of them" if n == 2 else ("%d of them" % n if n > 1 else "one of them")
static func alarm(id: String) -> bool: return owned(id) and state(id)["raid"].has("at") and state(id)["raid"].get("told", false)

# ---------------------------------------------------------------- how a raid ends
static func over(id: String, won: bool, fought := true) -> void:
	var s := state(id)
	var who := String(s["raid"].get("who", "they"))
	s["raid"] = {}
	s["won" if won else "lost"] = int(s["won" if won else "lost"]) + 1
	var e: Array = data()["raids"]["every"]
	s["next"] = now() + int(randf_range(float(e[0]), float(e[1])) * 1440.0)
	if won and fought:
		note(id, "%s came. You were at home." % _cap(who))
		G.say("It is quiet again at %s." % def(id)["name"], "good")
		G.add_xp(90 + 15 * G.level())
	G.changed.emit()
static func _cap(t: String) -> String: return t.substr(0, 1).to_upper() + t.substr(1)
static func resolve(id: String, party := []) -> bool:
	## Nobody is at home: the walls and the people there do it alone. party = who is still standing when the player has run from the fight.
	var s := state(id)
	var p: Array = party if not party.is_empty() else s["raid"].get("party", [])
	var won := randf() < odds(id, p)
	var who := _cap(String(s["raid"].get("who", "they")))
	over(id, won, false)
	if won:
		var got := 0
		for t in p:
			if randf() < 0.5: put(id, ["scrap_metal", "ammo_9mm", "cloth", "coin", "bandage"][randi() % 5], 1 + randi() % 4); got += 1
		note(id, "%s came, and went away again.%s" % [who, " What they dropped is in the lockers." if got > 0 else ""])
		G.say("News from %s: %s came, and went away again. Everything is still standing." % [def(id)["name"], String(who).substr(0, 1).to_lower() + String(who).substr(1)], "good")
		return true
	var lost: Array = plunder(id)
	note(id, "%s came while nobody was at home. %s" % [who, " ".join(lost)])
	G.say("News from %s: they have been there. %s" % [def(id)["name"], " ".join(lost)], "bad")
	return false
static func plunder(id: String) -> Array:
	## What is gone afterwards: a good part of the tokens, a few things, one or two builds in pieces. Never a companion, never a quest item.
	var s := state(id)
	var out: Array = []
	var coins := int(in_store(id, "coin") * randf_range(0.3, 0.5))
	if coins > 0: from_store(id, "coin", coins); out.append("%d tokens are gone." % coins)
	var l: Array = store(id).filter(func(x): return x["id"] != "coin" and DB.item(x["id"]).get("type", "") != "quest")
	l.shuffle()
	var n := mini(l.size(), 1 + l.size() / 6)
	var names: Array = []
	for i in mini(n, 6):
		store(id).erase(l[i]); names.append(DB.item_name(l[i]))
	if not names.is_empty(): out.append("They took: %s." % ", ".join(names))
	var up: Array = s["up"].keys().filter(func(b): return has(id, b) and not String(b).begins_with("bunk") and not String(b).begins_with("guard"))
	up.shuffle()
	for i in mini(up.size(), 1 + int(up.size() > 5)):
		s["broken"][up[i]] = true; out.append("%s: in pieces." % def(id)["builds"][up[i]]["name"])
	for c in residents(id): c["hp"] = maxi(1, int(c["hp"]) / 2)
	if out.is_empty(): out.append("There was nothing worth carrying.")
	return out

# ---------------------------------------------------------------- what stands there and gives something
static func water(id: String) -> void:
	if not has(id, "water"):
		G.say("It is full, and it tastes of iron and a hundred years. It wants a filter." if id == "brs" else "Nothing comes out of it.", "dim"); return
	G.quench()
	if int(state(id)["water_day"]) == G.day():
		G.say("You drink. The bottles for today are filled already.", "dim"); return
	state(id)["water_day"] = G.day()
	G.give("water_clean", 4)
	Audio.sfx("water_splash")
static func garden(id: String) -> void:
	if not has(id, "garden") and not has(id, "grow"): return
	var left := int(state(id)["crop_at"]) - now()
	if left > 0:
		G.say("Not yet. In %s there is something to pick." % ("a day or two" if left > 1440 else "a few hours"), "dim"); return
	state(id)["crop_at"] = now() + 2880
	for e in def(id)["crop"]: G.give(e[0], e[1])
	Audio.sfx("pickup")
static func trophy(id: String, k: String) -> bool:
	for f in def(id).get("trophies", {}).get(k, []):
		if G.flag(f): return true
	return false
