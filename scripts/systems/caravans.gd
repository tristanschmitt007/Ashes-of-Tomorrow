extends RefCounted
## Travelling traders (data/caravans.json). A handful of named traders walk their rounds between settlements with a
## handcart and hired guards, whether the player is watching or not. Use: const Caravans = preload(".../caravans.gd").
##
##  * Every trader has a round (`route`, walked there and back again), stays one or two days at each stop and then walks
##    on at cart speed. Nothing is simulated in the background: tick() catches up from the saved state whenever
##    somebody asks where a trader is (a map opens, time passes, the world map draws).
##  * The trader's character and the guards are persistent (kept here, not in a map's state): the same goods, the same
##    wounds, the same grudge wherever they are met. Maps show them as guests (scripts/world/ext/caravans.gd).
##  * Goods change with the road: at each stop part of the cart is sold, things made in that region are bought, and the
##    trader's own line is topped up (all of it at the home stop). Ammunition stays scarce: few kinds, capped counts.
##  * What the player does has consequences: help in a raid or walk with the cart and the trader's prices fall; rob or
##    attack one and that caravan is lost to the player for good while the others raise their prices for a while.
##
## Saved under G.state["sim"]["caravans"]: {list: {id: {...}}, word: time until which prices are raised, escort: {...}}.
## One trader: {leg, phase ("stay" | "road" | "dead" | "gone"), t0, t1, trip, hail, raid, trust, met, robbed, enemy,
##              hired, c (character), guards [characters]}.

const Travel = preload("res://scripts/systems/travel.gd")
const FILE := "res://data/caravans.json"
const TRUST_MIN := -3              # robbed: no more trade
const TRUST_MAX := 5

static var _data: Dictionary = {}

# ================================================================ data
static func data() -> Dictionary:
	if _data.is_empty():
		var d = DB.read_json(FILE, {})
		_data = d if d is Dictionary else {}
	return _data

static func cfg(key: String, dflt = 0.0):
	return (data().get("settings", {}) as Dictionary).get(key, dflt)

static func defs() -> Dictionary:
	var t = data().get("traders", {})
	return t if t is Dictionary else {}

static func ids() -> Array:
	var out: Array = defs().keys()
	out.sort()
	return out

static func team(id: String) -> String: return "cv_" + id

static func stops(id: String) -> Array:
	## the round as it is walked: there and back again ([a, b, c, d] becomes a, b, c, d, c, b)
	var r: Array = defs().get(id, {}).get("route", [])
	var out: Array = r.duplicate()
	for i in range(r.size() - 2, 0, -1): out.append(r[i])
	return out

static func _loc_pos(loc: String) -> Vector2:
	var l = DB.locations.get(loc)
	return Travel.loc_pos(l) if (l is Dictionary and l.has("x")) else Vector2.ZERO

static func loc_name(loc: String) -> String:
	return String(DB.locations.get(loc, {}).get("name", loc.capitalize()))

static func leg_km(id: String, leg: int) -> float:
	var st := stops(id)
	if st.size() < 2: return 0.0
	return Travel.km(_loc_pos(String(st[leg % st.size()])), _loc_pos(String(st[(leg + 1) % st.size()])))

# ================================================================ state
static func store() -> Dictionary:
	if not (G.state.get("sim") is Dictionary): G.state["sim"] = {}
	var sim: Dictionary = G.state["sim"]
	if not (sim.get("caravans") is Dictionary): sim["caravans"] = {}
	var st: Dictionary = sim["caravans"]
	if not (st.get("list") is Dictionary): st["list"] = {}
	if not st.has("word"): st["word"] = 0
	if not (st.get("escort") is Dictionary): st["escort"] = {}
	for id in defs():
		if not st["list"].has(id): st["list"][id] = _new(id)
	return st

static func state(id: String) -> Dictionary:
	return store()["list"].get(id, {})

static func _now() -> int: return int(G.state["time"])

static func _new(id: String) -> Dictionary:
	var d: Dictionary = defs()[id]
	var start: Array = d.get("start", [0, 24])
	var n := maxi(1, stops(id).size())
	var s := {"leg": int(start[0]) % n, "phase": "stay", "t0": _now(), "t1": _now() + int(float(start[1]) * 60.0), "trip": 0, "hail": -1,
		"raid": false, "trust": 0, "met": false, "robbed": 0, "enemy": false, "hired": 0}
	var c: Dictionary = G.make_char(String(d["actor"]))
	c["team"] = team(id)
	c["caravan"] = id
	s["c"] = c
	s["guards"] = []
	for i in (d.get("guards", []) as Array).size(): _hire_one(id, s)
	_stock_up(id, s, true)
	return s

static func _hire_one(id: String, s: Dictionary) -> bool:
	var want: Array = defs()[id].get("guards", [])
	var have: Array = s["guards"]
	if have.size() >= want.size(): return false
	var tpl := String(want[have.size() % want.size()])
	if not DB.actors.has(tpl): return false
	s["hired"] = int(s.get("hired", 0)) + 1
	var g: Dictionary = G.make_char(tpl)
	g["id"] = "%s_g%d" % [String(defs()[id]["actor"]), int(s["hired"])]
	g["team"] = team(id)
	g["caravan"] = id
	g["cv_guard"] = true
	have.append(g)
	return true

static func active(s: Dictionary) -> bool:
	return ["stay", "road"].has(String(s.get("phase", "")))

static func alive(id: String) -> bool:
	var s := state(id)
	return not s.is_empty() and active(s)

static func trader(id: String) -> Dictionary:
	return state(id).get("c", {})

static func guards(id: String) -> Array:
	## the living guards
	var out: Array = []
	for g in state(id).get("guards", []):
		if int(g.get("hp", 0)) > 0: out.append(g)
	return out

static func name_of(id: String) -> String:
	return String(DB.actors.get(String(defs().get(id, {}).get("actor", "")), {}).get("name", id.capitalize()))

static func of(c: Dictionary) -> String:
	## the caravan a character belongs to ("" = none)
	return String(c.get("caravan", "")) if c is Dictionary else ""

# ================================================================ the round
static func tick() -> void:
	## catches every trader up with the clock
	var st := store()
	var now := _now()
	var esc := escort_id()
	for id in st["list"]:
		var s: Dictionary = st["list"][id]
		if not active(s): continue
		var guard := 0
		while now >= int(s["t1"]) and guard < 400:
			guard += 1
			if String(s["phase"]) == "stay": _depart(id, s)
			elif id == esc: break                      # the party walks beside this cart and sets the pace
			else: _arrive(id, s)
		_terms(id, s)

static func _depart(id: String, s: Dictionary) -> void:
	s["phase"] = "road"
	s["t0"] = int(s["t1"])
	var km := leg_km(id, int(s["leg"]))
	s["t1"] = int(s["t0"]) + maxi(30, int(km / maxf(0.5, float(cfg("speed_kmh", 3.2))) * 60.0))
	s["trip"] = int(s.get("trip", 0)) + 1
	var to := next_stop(id, s)
	var danger := int(DB.regions.get(String(DB.locations.get(to, {}).get("region", "")), {}).get("danger", 2))
	s["raid"] = randf() < float(cfg("raid_chance", 0.2)) * (0.6 + 0.2 * danger)

static func _arrive(id: String, s: Dictionary) -> void:
	var n := maxi(1, stops(id).size())
	s["leg"] = (int(s["leg"]) + 1) % n
	s["phase"] = "stay"
	s["t0"] = int(s["t1"])
	var sh: Array = defs()[id].get("stay_h", [24, 48])
	s["t1"] = int(s["t0"]) + randi_range(int(sh[0]), int(sh[1])) * 60
	s["raid"] = false
	# a night under a roof: wounds are seen to, a missing guard is replaced, the cart is turned over
	var c: Dictionary = s["c"]
	c["hp"] = Rules.max_hp(c)
	var live: Array = []
	for g in s["guards"]:
		if int(g.get("hp", 0)) > 0:
			g["hp"] = Rules.max_hp(g)
			live.append(g)
	s["guards"] = live
	_hire_one(id, s)
	_stock_up(id, s, int(s["leg"]) == 0)

static func here(id: String) -> String:
	## the settlement the trader is staying at right now ("" = on the road or gone)
	var s := state(id)
	if s.is_empty() or String(s["phase"]) != "stay": return ""
	var st := stops(id)
	return String(st[int(s["leg"]) % st.size()])

static func next_stop(id: String, s := {}) -> String:
	if s.is_empty(): s = state(id)
	var st := stops(id)
	if s.is_empty() or st.is_empty(): return ""
	return String(st[(int(s["leg"]) + 1) % st.size()])

static func last_stop(id: String) -> String:
	var s := state(id)
	var st := stops(id)
	if s.is_empty() or st.is_empty(): return ""
	return String(st[int(s["leg"]) % st.size()])

static func pos(id: String) -> Vector2:
	## where the cart is on the world map
	var s := state(id)
	if s.is_empty(): return Vector2.ZERO
	var a := _loc_pos(last_stop(id))
	if String(s["phase"]) != "road": return a
	if id == escort_id(): return Vector2(float(G.state["world"].get("x", a.x)), float(G.state["world"].get("y", a.y)))
	var f := clampf(float(_now() - int(s["t0"])) / maxf(1.0, float(int(s["t1"]) - int(s["t0"]))), 0.0, 1.0)
	return a.lerp(_loc_pos(next_stop(id, s)), f)

static func at(loc: String) -> Array:
	## traders staying at a settlement who still deal with the player
	var out: Array = []
	if loc == "": return out
	for id in ids():
		var s := state(id)
		if active(s) and not s.get("enemy", false) and here(id) == loc: out.append(id)
	return out

static func near(p: Vector2, km: float) -> Array:
	## traders on the road within `km` of a point on the world map
	var out: Array = []
	for id in ids():
		var s := state(id)
		if active(s) and String(s["phase"]) == "road" and not s.get("enemy", false) and Travel.km(p, pos(id)) <= km: out.append(id)
	return out

static func minutes_left(id: String) -> int:
	## until the stay or the road ends
	var s := state(id)
	return maxi(0, int(s.get("t1", 0)) - _now()) if not s.is_empty() else 0

static func when_text(minutes: int) -> String:
	if minutes < 90: return "within the hour"
	if minutes < 20 * 60: return "in about %d hours" % int(round(minutes / 60.0))
	if minutes < 36 * 60: return "tomorrow"
	return "in about %d days" % int(round(minutes / 1440.0))

# ================================================================ goods
static func _stock_up(id: String, s: Dictionary, home := false) -> void:
	## the cart is turned over at a stop: part is sold, things of the region are bought, the trader's own line is topped up
	var c: Dictionary = s["c"]
	if not (c.get("inv") is Array): c["inv"] = []
	var inv: Array = c["inv"]
	var st := stops(id)
	var loc := String(st[int(s["leg"]) % st.size()]) if not st.is_empty() else ""
	var first: bool = not c.has("stock_t")
	if not first:
		var share := float(cfg("sell_share", 0.4))
		for i in range(inv.size() - 1, -1, -1):
			var it: Dictionary = inv[i]
			if String(it["id"]) == "coin" or String(DB.item(it["id"]).get("type", "")) == "quest": continue
			if randf() >= share: continue
			if int(it.get("n", 1)) > 2 and not it.has("uid"): it["n"] = int(ceil(int(it["n"]) * 0.5))
			else: inv.remove_at(i)
	var region := String(DB.locations.get(loc, {}).get("region", ""))
	var tbl := String((data().get("region_goods", {}) as Dictionary).get(region, ""))
	if tbl != "" and DB.loot.has(tbl):
		for it in G.roll_loot(tbl): G.add_item(c, it)
	var own: Array = G.roll_loot(String((c.get("barter", {}) as Dictionary).get("stock", "")))
	if not (home or first):
		own.shuffle()
		own.resize(int(ceil(own.size() / 3.0)))
	for it in own: G.add_item(c, it)
	_trim(id, c)
	var mr = (c.get("barter", {}) as Dictionary).get("money", [80, 200])
	var want := randi_range(int(mr[0]), int(mr[1])) if (mr is Array and mr.size() >= 2) else int(mr)
	var have := G.count_item(c, "coin")
	if have < want: G.add_item(c, G.make_item("coin", want - have))
	elif have > want * 2: G.remove_item(c, "coin", have - want * 2)      # the rest is left with a factor in town
	c["stock_t"] = _now()                  # Barter.restock() leaves this stock alone

static func _trim(id: String, c: Dictionary) -> void:
	## ammunition stays scarce and the cart is not bottomless
	var inv: Array = c["inv"]
	var kinds_max := int(defs().get(id, {}).get("ammo_kinds", cfg("ammo_kinds", 3)))
	var cap := int(cfg("ammo_cap", 26))
	var ammo: Array = []
	for it in inv:
		if String(DB.item(it["id"]).get("type", "")) == "ammo": ammo.append(it)
	ammo.shuffle()
	while ammo.size() > kinds_max: inv.erase(ammo.pop_back())
	for it in ammo: it["n"] = mini(int(it["n"]), cap)
	var goods: Array = []
	for it in inv:
		if String(it["id"]) != "coin" and String(DB.item(it["id"]).get("type", "")) != "quest": goods.append(it)
	goods.shuffle()
	var most := int(cfg("max_stacks", 26))
	while goods.size() > most: inv.erase(goods.pop_back())

static func _terms(id: String, s: Dictionary) -> void:
	## prices follow what the trader thinks of the player and what the road says about them
	var c: Dictionary = s.get("c", {})
	if not (c.get("barter") is Dictionary): return
	var base := float(DB.actors.get(String(defs()[id]["actor"]), {}).get("barter", {}).get("markup", 1.5))
	var m := base * (1.0 - float(cfg("trust_discount", 0.05)) * clampi(int(s.get("trust", 0)), 0, 4))
	if word_out(): m *= float(cfg("word_markup", 1.3))
	c["barter"]["markup"] = snappedf(m, 0.01)

static func word_out() -> bool:
	## true while the traders pass on that the player robs carts
	return _now() < int(store().get("word", 0))

static func _spread_word(f := 1.0) -> void:
	var st := store()
	st["word"] = maxi(int(st.get("word", 0)), _now() + int(float(cfg("word_days", 12)) * 1440.0 * f))
	for id in st["list"]: _terms(id, st["list"][id])

static func trust(id: String) -> int: return int(state(id).get("trust", 0))

static func add_trust(id: String, n: int) -> void:
	var s := state(id)
	if s.is_empty(): return
	s["trust"] = clampi(int(s.get("trust", 0)) + n, TRUST_MIN, TRUST_MAX)
	_terms(id, s)

static func can_trade(id: String) -> bool:
	var s := state(id)
	return active(s) and not s.get("enemy", false) and int(s.get("trust", 0)) > TRUST_MIN

static func meet(id: String) -> void:
	var s := state(id)
	if not s.is_empty(): s["met"] = true

# ================================================================ consequences
static func on_attacked(id: String) -> void:
	## the party drew on this caravan: it will never deal with them again and the road hears of it
	var s := state(id)
	if s.is_empty() or s.get("enemy", false): return
	s["enemy"] = true
	s["trust"] = TRUST_MIN
	s["met"] = true
	_spread_word(1.0)
	if escort_id() == id: store()["escort"] = {}
	G.say("You have made an enemy of %s. Word of it travels with the carts." % name_of(id), "bad")

static func on_guard_dead(id: String, g: Dictionary) -> void:
	var s := state(id)
	if not s.is_empty(): (s["guards"] as Array).erase(g)

static func on_trader_dead(id: String, by_party: bool) -> void:
	var s := state(id)
	if s.is_empty() or String(s["phase"]) == "dead": return
	s["phase"] = "dead"
	s["dead_t"] = _now()
	s["by_party"] = by_party
	s["met"] = true
	if escort_id() == id: store()["escort"] = {}
	if by_party:
		_spread_word(1.5)
		for o in ids():
			if o != id and active(state(o)): add_trust(o, -2)
		G.karma_add(-6)
		G.say("%s is dead by your hand. No cart will come down that road again, and every other trader will hear why." % name_of(id), "bad")
	else:
		G.say("%s is dead. Nobody will pull that cart again." % name_of(id), "bad")

static func on_left(id: String) -> void:
	## the party walked away from a map where this caravan stood
	var s := state(id)
	if not s.is_empty() and active(s) and s.get("enemy", false):
		s["phase"] = "gone"                    # what is left of it takes other roads from now on

static func rob(id: String) -> Array:
	## the trader hands over the purse and the best of the cart; returns the item instances taken
	var s := state(id)
	var out: Array = []
	if s.is_empty(): return out
	var c: Dictionary = s["c"]
	var inv: Array = c["inv"]
	var coins := G.count_item(c, "coin")
	if coins > 0:
		G.remove_item(c, "coin", coins)
		out.append(G.make_item("coin", coins))
	var goods: Array = []
	for it in inv:
		if String(DB.item(it["id"]).get("type", "")) != "quest": goods.append(it)
	goods.sort_custom(func(a, b): return Rules.item_value(a) * int(a.get("n", 1)) > Rules.item_value(b) * int(b.get("n", 1)))
	for i in mini(5, goods.size()):
		inv.erase(goods[i])
		out.append(goods[i])
	for it in out: G.add_item(G.player, it)
	s["robbed"] = int(s.get("robbed", 0)) + 1
	s["trust"] = TRUST_MIN
	s["met"] = true
	_terms(id, s)
	_spread_word(1.0)
	G.karma_add(-8)
	if escort_id() == id: store()["escort"] = {}
	G.say("You take %d tokens and the pick of the cart. %s will not trade with you again, and the others will hear of it." % [coins, name_of(id)], "bad")
	return out

static func plunder(id: String) -> void:
	## raiders got to the cart: half the goods and the purse are gone, a guard is dead
	var s := state(id)
	if s.is_empty(): return
	var c: Dictionary = s["c"]
	var inv: Array = c["inv"]
	for i in range(inv.size() - 1, -1, -1):
		if String(DB.item(inv[i]["id"]).get("type", "")) != "quest" and (String(inv[i]["id"]) == "coin" or randf() < 0.55): inv.remove_at(i)
	var live := guards(id)
	if not live.is_empty():
		live[0]["hp"] = 0
		(s["guards"] as Array).erase(live[0])
	s["raid"] = false

static func rescued(id: String, escorting := false) -> void:
	## the party drove off the raiders with the trader still alive
	var s := state(id)
	if s.is_empty() or not active(s): return
	s["raid"] = false
	s["met"] = true
	add_trust(id, 2)
	G.karma_add(3)
	var region := String(DB.locations.get(next_stop(id), {}).get("region", ""))
	var danger := int(DB.regions.get(region, {}).get("danger", 2))
	var tokens := 30 + 12 * danger
	G.say("%s presses a pouch into your hand. \"That cart is all I have. You may count on a better price from me.\"" % name_of(id), "good")
	G.give("coin", tokens)
	for it in G.roll_loot("cv_thanks"):
		G.add_item(G.player, it)
		G.say("You receive %s%s." % [DB.item(it["id"]).get("name", it["id"]), (" x%d" % int(it["n"])) if int(it["n"]) > 1 else ""], "loot")
	if escorting:
		var e: Dictionary = store()["escort"]
		if String(e.get("id", "")) == id: e["fought"] = true

static func abandoned(id: String, escorting := false) -> void:
	## the party left the caravan to the raiders
	var s := state(id)
	if s.is_empty() or not active(s): return
	plunder(id)
	if escorting:
		add_trust(id, -2)
		if escort_id() == id: store()["escort"] = {}
		G.say("You leave %s to the raiders. If the cart reaches the next town, your name will not be welcome beside it." % name_of(id), "bad")

# ================================================================ walking with the cart
static func escort_id() -> String:
	var sim = G.state.get("sim")
	if not (sim is Dictionary) or not (sim.get("caravans") is Dictionary): return ""
	return String((sim["caravans"].get("escort", {}) as Dictionary).get("id", ""))

static func can_escort(id: String) -> bool:
	var s := state(id)
	return active(s) and not s.get("enemy", false) and int(s.get("trust", 0)) >= 0 and escort_id() == "" and leg_km(id, int(s["leg"])) > 1.0

static func pay_for(id: String) -> int:
	var s := state(id)
	if s.is_empty(): return 0
	return int(round(float(cfg("pay_base", 25)) + float(cfg("pay_km", 1.1)) * leg_km(id, int(s["leg"]))))

static func escort_start(id: String) -> bool:
	## the party falls in beside the cart; a trader who is still in town leaves now
	if not can_escort(id): return false
	var s := state(id)
	if String(s["phase"]) == "stay":
		s["t1"] = _now()
		_depart(id, s)
	var km := Travel.km(pos(id), _loc_pos(next_stop(id, s)))
	var ambush := -1.0
	var danger := int(DB.regions.get(String(DB.locations.get(next_stop(id, s), {}).get("region", "")), {}).get("danger", 2))
	if km > 8.0 and (s.get("raid", false) or randf() < float(cfg("ambush_chance", 0.4)) * (0.7 + 0.15 * danger)): ambush = randf_range(0.3, 0.75) * km
	s["raid"] = false
	s["met"] = true
	s["hail"] = int(s["trip"])
	store()["escort"] = {"id": id, "to": next_stop(id, s), "km": km, "ambush_km": ambush, "pay": pay_for(id), "fought": false}
	return true

static func escort() -> Dictionary:
	return store().get("escort", {})

static func escort_ambush_due(km_left: float) -> bool:
	## true once: the party and the cart have reached the place where raiders wait
	var e := escort()
	if e.is_empty() or float(e.get("ambush_km", -1.0)) < 0.0: return false
	if float(e["km"]) - km_left < float(e["ambush_km"]): return false
	e["ambush_km"] = -1.0
	return true

static func escort_leave() -> void:
	## the party lets the cart go on alone: no pay, no grudge; the trader walks the rest at the usual pace
	var e := escort()
	var id := String(e.get("id", ""))
	if id == "": return
	var s := state(id)
	var p := pos(id)
	store()["escort"] = {}
	if s.is_empty() or String(s["phase"]) != "road": return
	var total := maxf(1.0, leg_km(id, int(s["leg"])))
	var left := Travel.km(p, _loc_pos(next_stop(id, s)))
	var kmh := maxf(0.5, float(cfg("speed_kmh", 3.2)))
	s["t1"] = _now() + int(left / kmh * 60.0)
	s["t0"] = int(s["t1"]) - int(total / kmh * 60.0)

static func escort_done() -> int:
	## the cart has reached the next stop with the party beside it; returns the tokens paid
	var e := escort()
	var id := String(e.get("id", ""))
	if id == "": return 0
	var s := state(id)
	var pay := int(e.get("pay", 0))
	var fought: bool = e.get("fought", false)
	store()["escort"] = {}
	if s.is_empty() or not active(s): return 0
	if String(s["phase"]) == "road":
		s["t1"] = _now()
		_arrive(id, s)
	if fought: pay = int(pay * 1.5)
	add_trust(id, 2 if fought else 1)
	G.say("%s counts %d tokens into your hand at the gate of %s. \"Same road, same pay, any time.\"" % [name_of(id), pay, loc_name(here(id))], "good")
	G.give("coin", pay)
	G.add_xp(20 + int(pay / 4.0))
	return pay

# ================================================================ words
static func fill(text: String, c: Dictionary) -> String:
	## the {cv_...} placeholders of the traders' dialogue, for the caravan of the speaker `c`
	var id := of(c)
	if id == "" or text.find("{cv_") < 0: return text
	var s := state(id)
	var nxt := next_stop(id, s)
	var t := text.replace("{cv_name}", name_of(id)).replace("{cv_next}", loc_name(nxt)).replace("{cv_home}", loc_name(String(stops(id)[0])))
	t = t.replace("{cv_wares}", String(defs()[id].get("wares", "goods"))).replace("{cv_pay}", str(pay_for(id)))
	t = t.replace("{cv_km}", str(int(round(leg_km(id, int(s.get("leg", 0)))))))
	t = t.replace("{cv_when}", when_text(minutes_left(id)) if String(s.get("phase", "")) == "stay" else "now")
	var route: Array = []
	for l in defs()[id].get("route", []): route.append(loc_name(String(l)))
	return t.replace("{cv_route}", ", ".join(route))

static func town_text(loc: String) -> String:
	## for the world map: who is in town and who is expected (only traders the player has met are named ahead of time)
	var lines: Array = []
	for id in ids():
		var s := state(id)
		if not active(s) or s.get("enemy", false): continue
		if here(id) == loc:
			lines.append("%s's cart is here (%s; leaves %s)." % [name_of(id), String(defs()[id].get("wares", "goods")), when_text(minutes_left(id))])
		elif s.get("met", false) and String(s["phase"]) == "road" and next_stop(id, s) == loc:
			lines.append("%s is on the road here, expected %s." % [name_of(id), when_text(minutes_left(id))])
	return "\n".join(lines)

static func debug_place(id: String, leg: int, phase: String, minutes := 600) -> void:
	## puts a trader somewhere on the round (tests and screenshots)
	var s := state(id)
	if s.is_empty(): return
	s["leg"] = posmod(leg, maxi(1, stops(id).size()))
	s["phase"] = "stay"
	s["t0"] = _now()
	s["t1"] = _now() + minutes
	if phase == "road":
		s["t1"] = _now()
		_depart(id, s)
		var half := int((int(s["t1"]) - int(s["t0"])) / 2.0)
		s["t0"] = int(s["t0"]) - half
		s["t1"] = int(s["t1"]) - half
		s["raid"] = false
