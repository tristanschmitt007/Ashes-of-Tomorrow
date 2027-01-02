extends RefCounted
## The line between the factions (data/fronts.json, docs/ARCHITECTURE.md section 51). Ten small posts that somebody holds and
## somebody else wants. Every few days one side sends people out; they march over the world map, arrive, and fight for it,
## whether the player is there or not. Use: const Fronts = preload("res://scripts/systems/fronts.gd").
##
##  * Nothing is simulated in the background: tick() catches up from the saved state whenever somebody asks.
##  * A post has an owner and a strength (how many people stand there, 0 to 5). They are shown one by one on its map
##    (scripts/world/ext/front.gd); who dies there is missing here.
##  * A band marches ("march"), stands before the post ("siege", some hours in which the player can come and take a side), and
##    then it is decided: by what happened on the map, or by dice.
##  * What the player does counts for both sides: helped(f), and standing with the faction.
##
## Saved under G.state["sim"]["fronts"]: {posts: {id: {owner, str, day, grow, dead, mine}}, bands: [{id, f, to, n, x, y, t0, t1, t2, phase, asked}],
##   next: minute of the next march, news: [{t, text, post}], helped: {faction: n}, n: counter}.

const PX_PER_KM := 1.25
static var _data := {}
static var talk := {}              # who is meant in the conversation at hand: op_own, op_foe, op_prize, op_won, op_news

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/fronts.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_data = d if d is Dictionary else {"cfg": {}, "forces": {}, "posts": {}}
	return _data
static func cfg(k: String, dflt = 0.0): return data()["cfg"].get(k, dflt)
static func force(f: String) -> Dictionary: return data()["forces"].get(f, {})
static func is_post(id: String) -> bool: return data()["posts"].has(id)
static func ids() -> Array: return data()["posts"].keys()
static func wild(f: String) -> bool: return bool(force(f).get("wild", false))
static func fname(f: String, short := false) -> String: return String(force(f).get("short" if short else "name", "nobody")) if f != "" else "nobody"
static func color(f: String) -> Color: return Color(String(force(f).get("color", "#777166")))
static func mark(f: String) -> Color: return Color(String(force(f).get("mark", "#3a3732")))
static func post_name(id: String) -> String: return String(DB.locations.get(id, {}).get("name", id))
static func pos(id: String) -> Vector2:
	var l: Dictionary = DB.locations.get(id, {})
	return Vector2(float(l.get("x", 0)), float(l.get("y", 0)))
static func now() -> int: return int(G.state["time"])

static func store() -> Dictionary:
	if not (G.state.get("sim") is Dictionary): G.state["sim"] = {}
	var sim: Dictionary = G.state["sim"]
	if not (sim.get("fronts") is Dictionary):
		var s := {"posts": {}, "bands": [], "news": [], "helped": {}, "n": 0, "next": now() + int(1440.0 * randf_range(float(cfg("first")[0]), float(cfg("first")[1])))}
		for id in ids():
			var p: Dictionary = data()["posts"][id]
			s["posts"][id] = {"owner": String(p["owner"]), "str": int(p["str"]), "day": 0, "grow": now(), "dead": 0, "mine": false}
		sim["fronts"] = s
	var st: Dictionary = sim["fronts"]
	for id in ids():                                    # a post that came with a later version of the game
		if not st["posts"].has(id): st["posts"][id] = {"owner": String(data()["posts"][id]["owner"]), "str": int(data()["posts"][id]["str"]), "day": 0, "grow": now(), "dead": 0, "mine": false}
	return st

static func post(id: String) -> Dictionary: return store()["posts"].get(id, {})
static func owner(id: String) -> String: return String(post(id).get("owner", ""))
static func strength(id: String) -> int: return int(post(id).get("str", 0))
static func held_by(f: String) -> Array: return ids().filter(func(i): return owner(i) == f)
static func band_at(id: String, phase := "") -> Dictionary:
	for b in store()["bands"]:
		if String(b["to"]) == id and (phase == "" or String(b["phase"]) == phase): return b
	return {}
static func band(bid: String) -> Dictionary:
	for b in store()["bands"]:
		if String(b["id"]) == bid: return b
	return {}
static func band_pos(b: Dictionary) -> Vector2:
	var t := clampf(float(now() - int(b["t0"])) / maxf(1.0, float(int(b["t1"]) - int(b["t0"]))), 0.0, 1.0)
	return Vector2(float(b["x"]), float(b["y"])).lerp(pos(String(b["to"])), t)
static func rivals(id: String) -> Array:
	## who wants this post now: whoever wanted it from the start, and whoever held it then
	var out: Array = (data()["posts"][id]["rivals"] as Array).duplicate()
	var first := String(data()["posts"][id]["owner"])
	if not out.has(first): out.append(first)
	out.erase(owner(id))
	return out

# ---------------------------------------------------------------- time
static func tick() -> void:
	if not (G.state.get("world") is Dictionary): return
	var s := store()
	var t := now()
	for guard in 60:
		# the next thing that should have happened by now
		var what := ""
		var at := t + 1
		var who = null
		if int(s["next"]) < at:
			what = "march"; at = int(s["next"])
		for b in s["bands"]:
			var bt := int(b["t1"]) if String(b["phase"]) == "march" else int(b["t2"])
			if bt < at:
				what = "arrive" if String(b["phase"]) == "march" else "decide"; at = bt; who = b
		if what == "": break
		match what:
			"march":
				s["next"] = at + int(1440.0 * randf_range(float(cfg("every")[0]), float(cfg("every")[1])))
				if (s["bands"] as Array).size() < int(cfg("bands", 2)): march("", "", 0, at)
			"arrive":
				who["phase"] = "siege"
				who["t2"] = int(who["t1"]) + int(60.0 * (float(cfg("siege_h", 9)) if not who.get("asked", false) else 30.0))      # whoever has promised to wait, waits
			"decide":
				if watched(String(who["to"])): who["t2"] = t + 30      # it is being fought out under the player's eyes
				else: decide(who)
	# people come back after a fight, slowly
	var g := int(60.0 * float(cfg("grow_h", 36)))
	for id in ids():
		var p: Dictionary = s["posts"][id]
		if String(p["owner"]) == "" or not band_at(id, "siege").is_empty() or watched(id): p["grow"] = maxi(int(p["grow"]), t - g / 2); continue
		while t - int(p["grow"]) >= g:
			p["grow"] = int(p["grow"]) + g
			if int(p["str"]) < (int(cfg("max", 5)) if fed(id) else int(cfg("alone", 4))): p["str"] = int(p["str"]) + 1
			p["dead"] = maxi(0, int(p["dead"]))
static func watched(id: String) -> bool:
	return G.mapview != null and is_instance_valid(G.mapview) and String(G.state.get("map", "")) == id and G.mapview.get("ext") is Dictionary and G.mapview.ext.has("front") and not bool(G.state["world"].get("away", false))

static func besiege(id: String, f: String, n := 3) -> Dictionary:
	## they stand in front of it now (tests, pictures)
	var b := march(f, id, n)
	b["t1"] = now() - 1; b["phase"] = "siege"; b["t2"] = now() + 540
	return b

static func march(f := "", to := "", n := 0, at := -1) -> Dictionary:
	## Somebody sets out. Without names it is whoever wants something most.
	var s := store()
	var t := at if at >= 0 else now()
	if to == "" or f == "":
		var pool: Array = []
		var sum := 0.0
		for id in ids():
			if not band_at(id).is_empty(): continue
			for r in rivals(id):
				if f != "" and r != f: continue
				if to != "" and id != to: continue
				var w := 1.0 + 0.6 * float(5 - strength(id)) + (1.5 if held_by(r).is_empty() else 0.0) + (1.0 if String(data()["posts"][id]["owner"]) == r else 0.0) - (0.6 if wild(r) else 0.0)
				pool.append([maxf(0.2, w), id, r]); sum += maxf(0.2, w)
		if pool.is_empty(): return {}
		var roll := randf() * sum
		for e in pool:
			roll -= float(e[0])
			if roll <= 0.0 or e == pool[-1]:
				to = e[1]; f = e[2]
				break
	var from := _base(f, to)
	s["n"] = int(s["n"]) + 1
	var km := from.distance_to(pos(to)) / PX_PER_KM
	var b := {"id": "band%d" % int(s["n"]), "f": f, "to": to, "n": n if n > 0 else 3 + randi() % 4, "x": from.x, "y": from.y, "t0": t, "t1": t + int(60.0 * maxf(5.0, km / float(cfg("kmh", 2.8)))), "t2": 0, "phase": "march", "asked": false}
	s["bands"].append(b)
	return b
static func _base(f: String, to: String) -> Vector2:
	## where they come from: the nearest place of theirs, or the woods
	var best := Vector2.ZERO
	var bd := 1e9
	var P := pos(to)
	for id in held_by(f) + (force(f).get("home", []) as Array):
		if id == to or not DB.locations.has(id): continue
		var d := pos(id).distance_to(P)
		if d < bd: bd = d; best = pos(id)
	if bd > 160.0:                                     # too far to walk in two days: the last stretch of the way is what one can see of it
		var dir := (best - P).normalized() if bd < 1e8 else Vector2.RIGHT.rotated(float(hash(to + f) % 628) / 100.0)
		best = P + dir * (70.0 if wild(f) else 140.0)
	return best.clamp(Vector2(20, 20), Vector2(1480, 1230))

# ---------------------------------------------------------------- who wins
static func decide(b: Dictionary, edge := 0.0) -> bool:
	## Dice. edge: what the player has added to the attackers (negative: to the defenders).
	var id := String(b["to"])
	var a := float(b["n"]) * randf_range(0.7, 1.3) + edge
	var d := (float(strength(id)) * 1.1 + 0.5) * randf_range(0.7, 1.3)
	if a > d: taken(id, String(b["f"]), maxi(2, int(b["n"]) - randi() % 3))
	else: beaten(b, randi() % 3)
	return a > d
static func taken(id: String, f: String, n: int, quiet := false) -> void:
	var p := post(id)
	var was := String(p["owner"])
	for b in store()["bands"].duplicate():
		if String(b["to"]) == id: store()["bands"].erase(b)
	p["dead"] = mini(9, int(p["dead"]) + (int(p["str"]) if was != "" else 0))
	p["owner"] = f
	p["str"] = clampi(n, 0, int(cfg("max", 5)))
	p["day"] = G.day()
	p["grow"] = now()
	p["mine"] = false
	if quiet: return
	if f == "": news(id, "Nobody holds %s any more. The door bangs." % post_name(id))
	elif was == "": news(id, "%s has people again: %s." % [post_name(id), fname(f)])
	else: news(id, ["%s has changed hands. %s had it, and %s has it now.", "They fought for %s. %s went out at the back, and %s came in at the front.", "There's a new flag over %s. It was %s, and now it's %s."][randi() % 3] % [post_name(id), _cap(fname(was)), fname(f)])
static func beaten(b: Dictionary, loss := 0) -> void:
	var id := String(b["to"])
	var p := post(id)
	store()["bands"].erase(b)
	p["str"] = maxi(1, int(p["str"]) - loss) if String(p["owner"]) != "" else 0
	p["dead"] = mini(9, int(p["dead"]) + loss)
	p["grow"] = now()
	news(id, ["%s came for %s and went away again, those that could. %s still has it.", "%s tried it at %s. They've put up crosses. %s still sits there."][randi() % 2] % [_cap(fname(String(b["f"]))), post_name(id), _cap(fname(String(p["owner"])))])
static func _clock(t: int) -> String: return "%02d:%02d on day %d" % [t % 1440 / 60, t % 60, t / 1440]
static func _cap(t: String) -> String: return t.left(1).to_upper() + t.substr(1)
static func news(id: String, text: String) -> void:
	var s := store()
	s["news"].append({"t": now(), "text": text, "post": id, "told": false})
	while (s["news"] as Array).size() > int(cfg("news", 14)): s["news"].pop_front()
static func latest() -> Dictionary:
	## what one has not been told yet, newest first, not older than twelve days
	var L: Array = store()["news"]
	for i in range(L.size() - 1, -1, -1):
		if not bool(L[i]["told"]) and now() - int(L[i]["t"]) < 12 * 1440: return L[i]
	return {}
static func tell() -> String:
	## for conversations: one piece of news, and it puts the post on the map
	var n := latest()
	if n.is_empty(): return ""
	n["told"] = true
	if DB.locations.has(String(n["post"])) and not G.state["world"]["known"].has(String(n["post"])): G.discover(String(n["post"]))
	return String(n["text"])

static func help(f: String, n := 1) -> void:
	if f == "" or wild(f): return
	var h: Dictionary = store()["helped"]
	h[f] = int(h.get(f, 0)) + n
static func helped(f: String) -> int: return int(store()["helped"].get(f, 0))

static func lost(id: String, n := 1) -> void:
	## somebody of the garrison has died
	var p := post(id)
	p["str"] = maxi(0, int(p["str"]) - n)
	p["dead"] = mini(9, int(p["dead"]) + n)
	p["grow"] = now()
static func number() -> int:
	## a number nobody has had yet: the people of a post are new ones every time
	store()["n"] = int(store()["n"]) + 1
	return int(store()["n"])
static func scattered(bid: String, by_player := true) -> void:
	## a band that never arrives: somebody has met it on the road
	var b := band(bid)
	if b.is_empty(): return
	store()["bands"].erase(b)
	news(String(b["to"]), "%s set out for %s and haven't got there. Somebody was on the road before them." % [_cap(fname(String(b["f"]))), post_name(String(b["to"]))])
	if by_player: standing(String(b["f"]), -12)
static func standing(f: String, n: int) -> void:
	if f != "" and not wild(f) and DB.factions.has(f): G.rep_add(f, n)
static func hates(f: String) -> bool: return wild(f) or f == "" or G.hostile_to_player(f)

# ---------------------------------------------------------------- work for the post
const WANTS := [["ammo_rifle", 20, "twenty rifle rounds"], ["canned_food", 5, "five tins of anything"], ["bandage", 5, "five bandages"], ["water_clean", 6, "six bottles of clean water"], ["scrap_metal", 12, "twelve pieces of scrap for the barricade"], ["ammo_9mm", 30, "thirty rounds of nine-millimetre"]]
static func want(id: String) -> Array:
	return WANTS[posmod(hash(id) + int(G.day() / 4), WANTS.size())]
static func fed(id: String) -> bool: return G.day() - int(post(id).get("fed", -99)) < 4
static func supply(id: String) -> void:
	var w := want(id)
	if G.count_item(G.player, String(w[0])) < int(w[1]): return
	G.take(String(w[0]), int(w[1]))
	var p := post(id)
	p["fed"] = G.day()
	p["grow"] = now()
	p["str"] = mini(int(cfg("max", 5)), int(p["str"]) + 1)
	G.give("coin", supply_pay(id))
	standing(owner(id), 4)
	help(owner(id), 1)
	G.add_xp(40 + 5 * G.level())
static func supply_pay(id: String) -> int:
	var w := want(id)
	return int(ceil(float(DB.item(String(w[0])).get("value", 4)) * float(w[1]) * 0.9)) + 8
static func attack(id: String) -> String:
	## the people of this post set out for the next one and wait for the player in front of it
	var f := owner(id)
	var to := target(f)
	if to == "" or busy(f) or strength(id) < 3: return ""
	var b := march(f, to, strength(id))
	if b.is_empty(): return ""
	b["x"] = pos(id).x; b["y"] = pos(id).y; b["asked"] = true; b["from"] = id
	b["t1"] = now() + int(60.0 * maxf(5.0, pos(id).distance_to(pos(to)) / PX_PER_KM / float(cfg("kmh", 2.8))))
	post(id)["str"] = 1                                 # they have gone; one stays and looks after the stove
	post(id)["grow"] = int(b["t1"])
	G.discover(to)
	return to
# ---------------------------------------------------------------- what a post is good for
const VOICES := ["*...eleven, twelve, thirteen. Thirteen, and a dog. Write down the dog...*", "*...if anybody can hear this: it's stopped raining here. Over. If anybody can hear this...*", "*...no, the OTHER left...*", "A song, very far down. Somebody is humming along who doesn't know that the line is open.", "*...and I said to him, a wall is a wall, Jost, but a door is an OPINION...*", "Static. Under the static something that isn't static. Then static."]
const PAGES := ["A novel about a family that has too many rooms. You catch yourself counting them.", "A book of knots. The last one is called 'granny', and there is a warning.", "A travel guide. 'In spring one shouldn't miss the cherry trees.' You look up. There are only spruces.", "Poems. Somebody has written next to one of them: *yes*. Next to the next one: *no*.", "A cookery book. You read the chapter on cakes as others read about the sea.", "How to repair a bicycle. Very calm, very exact, with drawings. You feel better afterwards than for weeks."]
static func use(what: String) -> void:
	## the thing everybody wants the place for: once a day, and not from people one is at war with
	var id := here()
	if id == "": return
	var p := post(id)
	var o := owner(id)
	if what == "bell":
		G.sfx("hm_bell")
		G.say("It is louder than one would think, and it goes on for longer. Then it is quiet, and then everybody looks at you.", "quest")
		G.pass_time(5)
		if o != "" and not wild(o) and int(p.get("rung", -99)) != G.day(): standing(o, -3)
		p["rung"] = G.day()
		if band_at(id).is_empty() and randf() < 0.5: march("raiders", id)        # one hears it in three valleys
		return
	if o != "" and hates(o): G.say("Not while they're sitting here.", "warn"); return
	if int(p.get("used", -99)) == G.day() and what != "mast": G.say({"pump": "The can underneath is empty. Tomorrow there'll be eleven litres again.", "silo": "You've had yours for today.", "read": "You have read until the lines swam. Tomorrow."}.get(what, "Not again today."), "info"); return
	match what:
		"mast":
			G.pass_time(30)
			var n := latest()
			var on: Array = store()["bands"].filter(func(b): return String(b["phase"]) == "march" and not bool(b.get("heard", false)))
			if not on.is_empty():
				var b: Dictionary = on[0]
				b["heard"] = true
				G.discover(String(b["to"]))
				G.show_text("Long Ear", "You turn the dial slowly, as one turns a handle when somebody is asleep behind the door.\n\n*...%d of us. Say %s. They'll be looking the other way...*\n\nSomebody of %s is on the road. They should be there at about %s." % [int(b["n"]), post_name(String(b["to"])), fname(String(b["f"])), _clock(int(b["t1"]))])
			elif not n.is_empty(): G.show_text("Long Ear", "Half an hour of snow and wind. Then a voice, quite close, and tired:\n\n*%s*" % tell())
			else: G.show_text("Long Ear", VOICES.pick_random())
			if int(p.get("used", -99)) != G.day(): G.add_xp(20)
		"pump":
			if int(p.get("oil", -99)) > G.day() - 4: G.say("The can underneath is a quarter full. It takes four days until it's worth carrying.", "info"); return
			p["oil"] = G.day()
			if o != "":
				if G.money() < 15: G.say("\"Fifteen tokens the can,\" somebody calls across. \"It's been fifteen under all of us.\"", "info"); p["oil"] = -99; return
				G.pay(15); G.say("Fifteen tokens in the tin on the post. It has been fifteen under all of them.", "info")
			G.give("fuel_can", 1)
		"silo":
			G.say("You hold your hat under the spout. It is warm, and it runs like water, and somebody swaps it for two loaves without being asked." if o != "" else "You hold your hat under the spout. Nobody is here to mind. You bake it on a shovel.", "info")
			G.give("bread", 2)
		"read":
			G.pass_time(90)
			G.show_text("Reading Room 47", PAGES.pick_random() + "\n\nWhen you look up an hour and a half have gone by, and nobody has shot at you.")
			G.add_xp(25 + 3 * G.level())
	p["used"] = G.day()
const GIFTS := {"directorate": "rifle_assault", "free_cities": "revolver_long", "children_of_ash": "flamer", "archive": "laser_rifle", "scrap_kings": "rivet_gun", "roots": "crossbow"}
static func reward(f: String) -> void:
	## five of the ten, and the player has had a hand in it
	G.quest_set("op_line", 100)
	G.give("coin", 260 + 15 * G.level())
	G.give_random(String(GIFTS.get(f, "rifle_hunting")), "rare")
	standing(f, 15)
static func busy(f: String) -> bool:
	for b in store()["bands"]: if String(b["f"]) == f: return true
	return false
static func own_band(f: String) -> Dictionary:
	for b in store()["bands"]: if String(b["f"]) == f: return b
	return {}

static func ask(what: String, id := "") :
	## the questions of the conversations (G.op)
	if what == "hates": return hates(id)                # op('hates', '<faction>')
	if id == "": id = here()
	var f := owner(id) if id != "" else ""
	match what:
		"helped": return helped(f)
		"prize": return int(talk.get("op_prize", 0))
		"won": return bool(talk.get("op_won", false))
		"owner": return f
		"str": return strength(id) if id != "" else 0
		"wild": return wild(f)
		"siege": return String(band_at(id, "siege").get("f", "")) if id != "" else ""
		"foe_wild": return wild(String(talk.get("op_foe", "")))
		"foe_hates": return hates(String(talk.get("op_foe", "")))
		"own_hates": return hates(String(talk.get("op_own", f)))
		"fed": return fed(id)
		"has": return G.count_item(G.player, String(want(id)[0])) >= int(want(id)[1])
		"target": return target(f)
		"busy": return busy(f)
		"news": return not latest().is_empty()
		"told": return String(talk.get("op_news", "")) != ""
		"held": return held_by(f).size()
		"known": return not hates(f)
	return null

# ---------------------------------------------------------------- what the world map and the talk say
static func town_text(id: String) -> String:
	if not is_post(id): return ""
	var o := owner(id)
	var t := "Held by %s" % fname(o) if o != "" else "Nobody holds it"
	if o != "": t += ["", ", two or three people", ", two or three people", ", half a dozen people", ", well manned", ", well manned"][clampi(strength(id), 0, 5)]
	t += "."
	if int(post(id)["day"]) > 0 and o != "": t += " Since day %d." % int(post(id)["day"])
	var b := band_at(id, "siege")
	if not b.is_empty(): t += " [color=#ff6a55]Under attack by %s.[/color]" % fname(String(b["f"]))
	return t
static func here() -> String: return String(G.state.get("map", "")) if is_post(String(G.state.get("map", ""))) else ""
static func line_text() -> String:
	## how the line stands, as somebody says it who is part of it
	var by := {}
	for id in ids(): by[owner(id)] = by.get(owner(id), []) + [post_name(id)]
	var me := owner(here()) if here() != "" else ""
	var out: Array = []
	var order: Array = by.keys()
	order.sort_custom(func(a, b): return (by[a] as Array).size() + (100 if a == me else 0) > (by[b] as Array).size() + (100 if b == me else 0))
	for f in order:
		var l: Array = by[f]
		var names := String(l[0]) if l.size() == 1 else ", ".join(PackedStringArray(l.slice(0, -1))) + " and " + String(l[-1])
		if f == "": out.append("Nobody sits in %s." % names)
		elif f == me: out.append("We have %s." % names)
		else: out.append("%s %s %s." % [_cap(fname(f)), "have" if f != "directorate" and f != "archive" else "has", names])
	return " ".join(PackedStringArray(out))
static func fill(text: String) -> String:
	## {op_name} {op_owner} {op_short} {op_who} {op_rival} {op_foe} {op_why} {op_target} {op_target_owner} {op_line} {op_news} {op_want} {op_pay} {op_when} {op_prize}
	if text.find("{op_") < 0: return text
	var id := here()
	var o := String(talk.get("op_own", owner(id) if id != "" else ""))
	var r: Array = rivals(id) if id != "" else []
	var tg := target(o) if o != "" else ""
	var b := own_band(o)
	if not b.is_empty() and b.get("asked", false): tg = String(b["to"])
	var t := text.replace("{op_name}", post_name(id) if id != "" else "the road").replace("{op_owner}", fname(o)).replace("{op_Owner}", _cap(fname(o))).replace("{op_short}", fname(o, true)).replace("{op_who}", String(force(o).get("who", "people"))) \
		.replace("{op_rival}", fname(String(r[0])) if not r.is_empty() else "nobody").replace("{op_foe}", fname(String(talk.get("op_foe", "")))).replace("{op_Foe}", _cap(fname(String(talk.get("op_foe", ""))))).replace("{op_why}", String(data()["posts"].get(id, {}).get("why", ""))) \
		.replace("{op_target}", post_name(tg) if tg != "" else "nothing").replace("{op_target_owner}", fname(owner(tg)) if tg != "" else "nobody").replace("{op_prize}", str(int(talk.get("op_prize", 0))))
	if t.find("{op_line}") >= 0: t = t.replace("{op_line}", line_text())
	if t.find("{op_news}") >= 0: t = t.replace("{op_news}", String(talk.get("op_news", "Nothing new.")))
	if t.find("{op_want}") >= 0: t = t.replace("{op_want}", String(want(id)[2]) if id != "" else "")
	if t.find("{op_pay}") >= 0: t = t.replace("{op_pay}", str(supply_pay(id)) if id != "" else "0")
	if t.find("{op_when}") >= 0: t = t.replace("{op_when}", _clock(int(b.get("t1", now()))) if not b.is_empty() else "tomorrow")
	return t
static func target(f: String) -> String:
	## the nearest post this side wants and does not have
	var best := ""
	var bd := 1e9
	var P := pos(here()) if here() != "" else Vector2(600, 600)
	for id in ids():
		if owner(id) == f or not band_at(id).is_empty() or not (rivals(id).has(f)): continue
		var d := pos(id).distance_to(P)
		if d < bd: bd = d; best = id
	if best != "": return best
	for id in ids():                                    # nothing of what they have always wanted: then whatever is near and belongs to somebody they have no treaty with
		var o := owner(id)
		if o == f or not band_at(id).is_empty() or (not wild(o) and o != "" and (DB.factions.get(f, {}).get("allies", []) as Array).has(o)): continue
		var d := pos(id).distance_to(P)
		if d < bd: bd = d; best = id
	return best
