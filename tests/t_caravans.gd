extends Node
## Travelling traders (headless):  godot --headless --path . -- --test=t_caravans
##  * Data (data/caravans.json): every trader has a round of real places, a character with goods and the shared
##    dialogue, guards, a handcart picture and stock tables; every region on a round has goods of its own.
##  * The round (scripts/systems/caravans.gd): a trader stays, leaves, is on the road between two places, arrives; over
##    forty days everybody reaches every stop; the cart is turned over at each stop; ammunition stays scarce; the state
##    survives being written out and read back.
##  * Consequences: trust lowers the price, a robbery ends the trade and raises everybody's prices, a trader killed by
##    the party is gone and the others hold it against the player.
##  * On a map (scripts/world/ext/caravans.gd): trader, guards and cart stand in the settlement where the trader stays
##    and are not saved with the map; the trader talks, names the next stop and trades from the caravan's own goods;
##    when the stay ends they leave; another cart comes in; an attack makes that caravan an enemy.
##  * On the world map (scripts/ui/windows/worldmap.gd): a cart on the road hails the party; trading opens a camp map
##    with the same trader; a raid can be beaten off (reward, trust); walking with the cart goes at its pace and is
##    paid on arrival; running from an ambush costs trust and the cart its goods.
const Caravans = preload("res://scripts/systems/caravans.gd")
const Barter = preload("res://scripts/ui/windows/barter.gd")
var main
var gs
var fails := 0
var log: Array = []

func ok(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func logged(part: String) -> bool:
	for l in log:
		if String(l).find(part) >= 0: return true
	return false

func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout

func _fresh() -> void:
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "rifles", "persuasion"]})
	G.state["world"]["x"] = 455.0; G.state["world"]["y"] = 540.0
	log.clear()

func _enter(map_id: String, spawn := "default") -> MapView:
	if gs == null or not is_instance_valid(gs):
		gs = GameScreen.new()
		gs.main = main
		main._swap(gs)
		main.game = gs
	await gs.enter_map(map_id, spawn)
	gs.close_window()
	return gs.map

func _ammo_ok(c: Dictionary, kinds: int) -> bool:
	var n := 0
	for it in c["inv"]:
		if String(DB.item(it["id"]).get("type", "")) == "ammo":
			n += 1
			if int(it["n"]) > int(Caravans.cfg("ammo_cap", 26)): return false
	return n <= kinds

func _goods(c: Dictionary) -> int:
	var n := 0
	for it in c["inv"]:
		if String(it["id"]) != "coin": n += 1
	return n

# ---------------------------------------------------------------- data
func _test_data() -> void:
	print("data")
	var defs: Dictionary = Caravans.defs()
	ok(defs.size() >= 5, "%d named traders" % defs.size())
	var bad: Array = []
	var regions := {}
	for id in defs:
		var d: Dictionary = defs[id]
		var route: Array = d.get("route", [])
		if route.size() < 3: bad.append("%s: route" % id)
		for l in route:
			var L = DB.locations.get(l)
			if not (L is Dictionary) or not L.has("x") or not ["settlement", "town"].has(String(L.get("type", ""))): bad.append("%s: %s" % [id, l])
			else: regions[String(L.get("region", ""))] = true
		var t: Dictionary = DB.actors.get(String(d.get("actor", "")), {})
		if t.is_empty() or not (t.get("barter") is Dictionary) or String(t.get("dialogue", "")) != "caravan_trader": bad.append("%s: actor" % id)
		elif not DB.loot.has(String(t["barter"].get("stock", ""))): bad.append("%s: stock table" % id)
		for g in d.get("guards", []):
			if String(DB.actors.get(String(g), {}).get("ai", "")) != "guard": bad.append("%s: guard %s" % [id, g])
		if (d.get("guards", []) as Array).is_empty(): bad.append("%s: no guards" % id)
		if not DB.manifests["props"].has(String(d.get("cart", ""))) or DB.tex("props/%s.png" % String(d.get("cart", ""))) == null: bad.append("%s: cart" % id)
	ok(bad.is_empty(), "every trader has a round of real settlements, a character with goods, guards and a cart %s" % str(bad))
	bad = []
	var rg: Dictionary = Caravans.data().get("region_goods", {})
	for r in regions:
		if not DB.loot.has(String(rg.get(r, ""))): bad.append(r)
	ok(bad.is_empty(), "every one of the %d regions on a round has goods of its own %s" % [regions.size(), str(bad)])
	ok(DB.dialogues.has("caravan_trader") and DB.loot.has("cv_thanks"), "the shared dialogue and the reward table exist")
	ok(Caravans.stops("marta") == ["eisenheim", "roadhouse", "kreuzweg", "siedehaus", "salzthron", "siedehaus", "kreuzweg", "roadhouse"], "a round is walked there and back again")

# ---------------------------------------------------------------- the round
func _test_round() -> void:
	print("the round")
	_fresh()
	var t0 := int(G.state["time"])
	Caravans.tick()
	var s: Dictionary = Caravans.state("marta")
	var c: Dictionary = Caravans.trader("marta")
	ok(Caravans.here("marta") == "eisenheim" and Caravans.at("eisenheim").has("marta"), "at the start Marta Kowalke is in Eisenheim")
	ok(_goods(c) >= 8 and G.count_item(c, "coin") >= 100 and Caravans.guards("marta").size() == 2, "with goods (%d kinds), a purse (%d) and two guards" % [_goods(c), G.count_item(c, "coin")])
	ok(String(c["team"]) == "cv_marta" and String(c["id"]) == "tr_marta" and not G.hostile_to_player("cv_marta"), "the caravan is a side of its own and at peace with the player")
	ok(Barter.restock(c) == false, "the trade window leaves the cart's goods alone")
	# leaves, is on the road, arrives
	var stay := int(s["t1"]) - t0
	G.state["time"] = t0 + stay + 60
	Caravans.tick()
	var a := Caravans._loc_pos("eisenheim")
	var b := Caravans._loc_pos("roadhouse")
	var p: Vector2 = Caravans.pos("marta")
	ok(String(s["phase"]) == "road" and Caravans.here("marta") == "" and Caravans.next_stop("marta") == "roadhouse", "after %d hours she is on the road to the next stop" % int(stay / 60.0))
	ok(p.distance_to(a) > 0.5 and p.distance_to(b) > 0.5 and absf(p.distance_to(a) + p.distance_to(b) - a.distance_to(b)) < 0.01, "an hour out the cart is between the two places (%.1f of %.1f km)" % [Caravans.Travel.km(a, p), Caravans.Travel.km(a, b)])
	ok(Caravans.near(p, 2.0).has("marta") and not Caravans.near(a + Vector2(200, 200), 5.0).has("marta"), "the cart is found near where it is, and nowhere else")
	var before: Array = []
	for it in c["inv"]: before.append("%s:%d" % [it["id"], int(it["n"])])
	G.state["time"] = int(s["t1"]) + 5
	Caravans.tick()
	var after: Array = []
	for it in c["inv"]: after.append("%s:%d" % [it["id"], int(it["n"])])
	ok(Caravans.here("marta") == "roadhouse" and String(s["phase"]) == "stay", "it arrives at The Last Litre and stays")
	ok(before != after and _goods(c) >= 6, "the cart was turned over at the stop (%d kinds of goods now)" % _goods(c))
	# forty days: everybody gets everywhere, ammunition stays scarce, the cart never overflows
	var seen := {}
	var ammo_bad: Array = []
	var full: Array = []
	for i in 40 * 8:
		G.state["time"] = int(G.state["time"]) + 180
		Caravans.tick()
		for id in Caravans.ids():
			var h: String = Caravans.here(id)
			if h != "": seen["%s@%s" % [id, h]] = true
			var tc: Dictionary = Caravans.trader(id)
			if not _ammo_ok(tc, int(Caravans.defs()[id].get("ammo_kinds", Caravans.cfg("ammo_kinds", 3)))) and not ammo_bad.has(id): ammo_bad.append(id)
			if _goods(tc) > int(Caravans.cfg("max_stacks", 26)) and not full.has(id): full.append(id)
	var missed: Array = []
	for id in Caravans.ids():
		for l in Caravans.defs()[id]["route"]:
			if not seen.has("%s@%s" % [id, l]): missed.append("%s@%s" % [id, l])
	ok(missed.is_empty(), "in forty days every trader has been to every stop of the round %s" % str(missed))
	ok(ammo_bad.is_empty(), "no cart ever holds more than a few kinds of ammunition or more than %d rounds of one %s" % [int(Caravans.cfg("ammo_cap", 26)), str(ammo_bad)])
	ok(full.is_empty(), "no cart ever holds more than %d kinds of goods %s" % [int(Caravans.cfg("max_stacks", 26)), str(full)])
	var empty: Array = []
	for id in Caravans.ids():
		if _goods(Caravans.trader(id)) < 5 or Caravans.guards(id).is_empty(): empty.append(id)
	ok(empty.is_empty(), "after forty days every cart still has goods and at least one guard %s" % str(empty))
	# written out and read back
	var where := {}
	for id in Caravans.ids(): where[id] = [Caravans.here(id), Caravans.pos(id), _goods(Caravans.trader(id))]
	G.state["sim"]["caravans"] = JSON.parse_string(JSON.stringify(G.state["sim"]["caravans"]))
	Caravans.tick()
	var same := true
	for id in Caravans.ids():
		if where[id][0] != Caravans.here(id) or (where[id][1] as Vector2).distance_to(Caravans.pos(id)) > 0.01 or where[id][2] != _goods(Caravans.trader(id)): same = false
	ok(same, "the traders are where they were, with what they had, after their state was written out and read back")

func _test_consequences() -> void:
	print("consequences")
	_fresh()
	Caravans.tick()
	var c: Dictionary = Caravans.trader("marta")
	var base := float(c["barter"]["markup"])
	Caravans.add_trust("marta", 2)
	var friendly := float(c["barter"]["markup"])
	ok(friendly < base - 0.05, "trust lowers her price (markup %.2f to %.2f)" % [base, friendly])
	var other := float(Caravans.trader("jorin")["barter"]["markup"])
	var coins := G.count_item(c, "coin")
	var mine := G.money()
	var kinds := _goods(c)
	var got: Array = Caravans.rob("marta")
	ok(G.money() == mine + coins and got.size() >= 4 and _goods(c) < kinds and G.count_item(c, "coin") == 0, "a robbery takes the purse (%d tokens) and the best of the cart (%d things)" % [coins, got.size() - 1])
	ok(not Caravans.can_trade("marta") and Caravans.trust("marta") == Caravans.TRUST_MIN and not Caravans.can_escort("marta"), "she will not trade with the robber again or let them walk with her")
	ok(Caravans.word_out() and float(Caravans.trader("jorin")["barter"]["markup"]) > other + 0.2, "word gets round: Jorin Vesper's prices go up (markup %.2f to %.2f)" % [other, float(Caravans.trader("jorin")["barter"]["markup"])])
	G.state["time"] = int(G.state["time"]) + int(Caravans.cfg("word_days", 12)) * 1440 + 60
	Caravans.tick()
	ok(not Caravans.word_out() and absf(float(Caravans.trader("jorin")["barter"]["markup"]) - other) < 0.01, "after %d days the road has other things to talk about" % int(Caravans.cfg("word_days", 12)))
	var k0 := G.karma()
	Caravans.on_trader_dead("jorin", true)
	ok(not Caravans.alive("jorin") and Caravans.at(Caravans.last_stop("jorin")).is_empty() and Caravans.trust("odile") == -2 and G.karma() < k0, "a trader killed by the party is gone for good, and the others hold it against the player")
	var n0 := _goods(Caravans.trader("anneke"))
	var g0: int = Caravans.guards("anneke").size()
	Caravans.plunder("anneke")
	ok(_goods(Caravans.trader("anneke")) < n0 and Caravans.guards("anneke").size() == g0 - 1 and Caravans.alive("anneke"), "a cart taken by raiders loses goods and a guard, but the trader walks on")

# ---------------------------------------------------------------- in a settlement
func _test_settlement() -> void:
	print("in a settlement")
	_fresh()
	G.state["time"] = 10 * 60                  # (at 03:17 they sleep round their fire: ext/daily.gd, t_daily)
	var m: MapView = await _enter("eisenheim", "from_world")
	var ext = m.ext.get("caravans")
	ok(ext != null and ext.loc == "eisenheim" and ext.here.has("marta"), "Eisenheim knows it is Eisenheim and that Marta's cart is in town")
	if ext == null or not ext.here.has("marta"): return
	var folk: Array = ext.people("marta")
	var tr: Actor = folk[0]
	var cart = ext.cart("marta")
	ok(folk.size() == 3 and tr.id == "tr_marta" and is_same(tr.c, Caravans.trader("marta")), "the trader and both guards stand on the map, and she is the caravan's own character")
	ok(cart != null and cart["tiles"].size() == 2 and m.is_blocked(cart["tiles"][0]) and m.is_blocked(cart["tiles"][1]), "the handcart stands beside them and is in the way like any cart")
	var spread := 0
	var indoors := 0
	for a in folk:
		spread = maxi(spread, m.hex_dist(a.hex, tr.hex))
		for z in m.zones:
			if (z["rect"] as Rect2i).has_point(a.hex): indoors += 1
	var sp: Array = m.def["spawns"]["from_world"]
	ok(spread <= 6 and indoors == 0 and m.hex_dist(tr.hex, Vector2i(int(sp[0]), int(sp[1]))) <= 16 and m.hex_dist(Vector2i(cart["tiles"][0]), tr.hex) <= 3,
		"they stand together under the open sky near the way in (%d steps from it)" % m.hex_dist(tr.hex, Vector2i(int(sp[0]), int(sp[1]))))
	ok(not tr.hostile_now and not folk[1].hostile_now and String(folk[1].c.get("ai", "")) == "guard", "nobody is hostile; the guards are guards")
	m.store_state()
	var saved: Dictionary = G.state["maps"]["eisenheim"].get("actors", {})
	ok(not saved.has("tr_marta") and not saved.has(folk[1].id) and not G.state["maps"]["eisenheim"].get("props", {}).has("cv_cart_marta"), "the map does not keep them: they belong to the caravan")
	# talking and trading
	m.talk(tr)
	var w = gs.window
	ok(gs.window_name == "dialogue" and w != null, "she can be talked to")
	if gs.window_name == "dialogue":
		var said := ""
		for e in w._log: said += String(e["text"]) + "\n"
		ok(said.find("Marta Kowalke") >= 0 and said.find("{") < 0, "she introduces herself")
		var i := -1
		for k in w._cur.size():
			if String(w._cur[k][0].get("text", "")).begins_with("Where are you headed"): i = k
		ok(i >= 0, "she can be asked where she is headed")
		if i >= 0: w._choose(w._cur[i][0], w._cur[i][1])
		said = ""
		for e in w._log: said += String(e["text"]) + "\n"
		ok(said.find("The Last Litre next") >= 0 and said.find("Salzthron") >= 0 and said.find("{") < 0, "she names the next stop and the whole round")
		var threat := 0
		var escort := false
		var trade := -1
		for k in w._cur.size():
			var o: Dictionary = w._cur[k][0]
			if String(o.get("tag", "")) == "THREAT": threat += 1
			if String(o.get("text", "")).begins_with("I could walk"): escort = true
			if String(o.get("to", "")) == "barter": trade = k
		ok(threat == 1 and escort and trade >= 0, "trade, walking with the cart and one threat (for two guards) are offered")
		if trade >= 0:
			w._choose(w._cur[trade][0], w._cur[trade][1])
			await get_tree().process_frame
			ok(gs.window_name == "barter" and is_same(Barter.resolve({"actor": tr}), Caravans.trader("marta")), "the trade window opens on the caravan's own goods")
	gs.close_window()
	# the stay ends
	Caravans.state("marta")["t1"] = int(G.state["time"]) + 20
	var tiles: Array = cart["tiles"].duplicate()
	G.pass_time(40)
	await get_tree().process_frame
	await get_tree().process_frame
	var still := 0
	for a in m.actors:
		if Caravans.of(a.c) == "marta" and not a.is_queued_for_deletion(): still += 1
	ok(not ext.here.has("marta") and still == 0 and not m.props.has("cv_cart_marta") and not m.is_blocked(tiles[0]) and not m.is_blocked(tiles[1]) and logged("rolls out through the gate"),
		"when her stay is over she leaves with cart and guards, and the ground is free again")
	# another cart comes in
	Caravans.debug_place("jorin", 1, "stay", 600)
	G.pass_time(5)
	await get_tree().process_frame
	ok(ext.here.has("jorin") and ext.people("jorin").size() == 4 and logged("A handcart comes in from the road: Jorin Vesper"), "Jorin Vesper's cart comes in while the party is in town, with three guards")
	# drawing on them
	G.set_hostile(Caravans.team("jorin"), true)
	await _wait(0.8)
	ok(Caravans.state("jorin").get("enemy", false) and Caravans.word_out() and not Caravans.can_trade("jorin") and ext.people("jorin")[1].hostile_now, "an attack makes that caravan an enemy and the road hears of it")
	ext.party_left()
	ok(String(Caravans.state("jorin")["phase"]) == "gone" and Caravans.at("eisenheim").is_empty(), "once the party has walked away, that cart takes other roads for good")

# ---------------------------------------------------------------- on the world map
func _step(w, max_steps := 6000) -> int:
	var n := 0
	while w.is_travelling() and not w.card_open() and n < max_steps:
		w._process(0.1)
		n += 1
	return n

func _wm():
	G.world_map()
	await get_tree().process_frame
	return gs.window if gs.window_name == "worldmap" else null

func _test_road() -> void:
	print("on the road")
	_fresh()
	DB.encounters = {}                              # only the carts stop the party in this test
	var m: MapView = await _enter("eisenheim", "from_world")
	Caravans.debug_place("marta", 7, "road")        # half way from The Last Litre back to Eisenheim, coming towards the party
	var w = await _wm()
	ok(w != null, "the world map opens")
	if w == null: return
	w.travel_to(Caravans._loc_pos("roadhouse"), "roadhouse")
	_step(w)
	var labels: Array = []
	for b in w._card_buttons: labels.append(String(b.text))
	ok(w.card_open() and String(w._enc.get("kind", "")) == "caravan" and String(w._enc.get("cv", "")) == "marta" and labels.size() == 3 and String(labels[0]).begins_with("APPROACH") and String(labels[1]).begins_with("WALK WITH THE CART TO EISENHEIM") and labels[2] == "MOVE ON",
		"on the way to The Last Litre her cart comes the other way and hails the party: trade, walk with it or move on %s" % str(labels))
	ok(Caravans.state("marta").get("met", false) and w._who().find("Marta Kowalke") >= 0 and w._who().find("Caravan Guard") >= 0, "the card names who is there (%s)" % w._who())
	# trade: a camp by the road with the same people
	w.choose(0)
	await _wait(0.6)
	m = gs.map
	var ext = m.ext.get("caravans") if m != null else null
	ok(m != null and String(m.id).begins_with("wild_") and gs.window_name != "worldmap" and ext != null and ext.here.has("marta"), "APPROACH AND TRADE opens a camp by the road")
	if ext == null or not ext.here.has("marta"): return
	var folk: Array = ext.people("marta")
	ok(folk.size() == 3 and is_same(folk[0].c, Caravans.trader("marta")) and ext.cart("marta") != null and String(m.def.get("kind", "")) == "merchant", "trader, guards and cart are there; it is the same Marta with the same goods")
	var doubles := 0
	for a in m.actors:
		if String(a.c.get("tpl", "")) == "tr_marta" and a != folk[0]: doubles += 1
	ok(doubles == 0, "and there is only one of her")
	# back on the road: the same cart does not hail twice on one leg
	w = await _wm()
	w.travel_to(Caravans._loc_pos("roadhouse"), "roadhouse")
	_step(w)
	ok(not w.card_open() and w.at_location() == "roadhouse", "she does not hail a second time on the same leg; the party reaches The Last Litre")
	# a raid
	var trust0: int = Caravans.trust("marta")
	var coins0 := G.money()
	w.show_caravan("marta", "raid")
	labels = []
	for b in w._card_buttons: labels.append(String(b.text))
	ok(w.card_open() and labels == ["HELP THEM", "KEEP YOUR DISTANCE"] and w._who().find("Raider") >= 0, "a cart under attack: help or keep away (%s)" % w._who())
	w.choose(0)
	await _wait(0.6)
	m = gs.map
	ext = m.ext.get("caravans") if m != null else null
	var raiders: Array = []
	if m != null:
		for a in m.actors:
			if a.hostile_now and Caravans.of(a.c) == "": raiders.append(a)
	ok(ext != null and ext.here.has("marta") and raiders.size() >= 2 and ext.unfinished(), "HELP THEM opens the fight: %d raiders at the cart" % raiders.size())
	if ext == null: return
	await _wait(1.6)
	ok(m.combat.active, "the shooting has already begun when the party arrives")
	var sided := false
	for a in m.combat.order:
		if Caravans.of(a.c) == "marta" and a.c.get("cv_guard", false) and not m.combat.enemies_of(a).is_empty() and not m.combat.enemies_of(a).has(m.player): sided = true
	ok(sided, "the guards fight the raiders, not the party")
	for a in raiders:
		if not a.dead: m.combat.kill(a, m.player)
	await _wait(3.6)
	ok(not ext.unfinished() and Caravans.trust("marta") == trust0 + 2 and G.money() > coins0 and logged("presses a pouch into your hand"), "with the raiders down and the trader alive she thanks the party: trust %d to %d, %d tokens" % [trust0, Caravans.trust("marta"), G.money() - coins0])
	# walking with the cart
	Caravans.debug_place("marta", 1, "stay", 600)       # at The Last Litre, next stop Kreuzweg
	w = await _wm()
	w.encounters_enabled = false
	var pay: int = Caravans.pay_for("marta")
	var km: float = Caravans.leg_km("marta", 1)
	coins0 = G.money()
	trust0 = Caravans.trust("marta")
	var t0 := int(G.state["time"])
	ok(Caravans.escort_start("marta"), "she takes the party on as an extra gun to Kreuzweg (%d km, %d tokens)" % [int(km), pay])
	w._escort_go()
	ok(w.is_travelling() and w.escorting() == "marta" and String(Caravans.state("marta")["phase"]) == "road", "the cart leaves at once and the party walks beside it")
	w._process(0.1)
	ok(Caravans.pos("marta").distance_to(w.party_pos()) < 0.01, "the cart is where the party is")
	_step(w)
	var hours := (int(G.state["time"]) - t0) / 60.0
	ok(w.at_location() == "kreuzweg" and Caravans.here("marta") == "kreuzweg" and w.escorting() == "" and Caravans.escort_id() == "", "both arrive in Kreuzweg and the trader stays there")
	ok(G.money() == coins0 + pay and Caravans.trust("marta") == trust0 + 1, "she pays the %d tokens at the gate and thinks better of the party" % pay)
	ok(hours >= km / float(Caravans.cfg("speed_kmh", 3.2)) - 0.6, "the walk took %.1f hours: the cart set the pace (%.1f km)" % [hours, km])
	# leaving the cart half way
	Caravans.debug_place("marta", 2, "stay", 600)       # Kreuzweg, next stop Siedehaus
	Caravans.escort_start("marta")
	w._escort_go()
	for i in 40: w._process(0.1)
	coins0 = G.money()
	trust0 = Caravans.trust("marta")
	w.stop_travel()
	var at_stop: Vector2 = Caravans.pos("marta")
	ok(w.escorting() == "" and Caravans.escort_id() == "" and G.money() == coins0 and Caravans.trust("marta") == trust0 and at_stop.distance_to(w.party_pos()) < 0.5 and String(Caravans.state("marta")["phase"]) == "road",
		"stopping lets the cart roll on alone from where it is: no pay, no grudge")
	# running from an ambush
	Caravans.debug_place("marta", 2, "stay", 600)
	G.state["world"]["x"] = Caravans._loc_pos("kreuzweg").x; G.state["world"]["y"] = Caravans._loc_pos("kreuzweg").y
	gs.close_window()
	w = await _wm()
	Caravans.escort_start("marta")
	Caravans.escort()["ambush_km"] = 3.0
	w._escort_go()
	_step(w)
	labels = []
	for b in w._card_buttons: labels.append(String(b.text))
	ok(w.card_open() and String(w._enc.get("cv_mode", "")) == "ambush" and labels == ["STAND WITH THE CARAVAN", "RUN AND LEAVE THEM TO IT"], "three kilometres out raiders are waiting for the cart %s" % str(labels))
	trust0 = Caravans.trust("marta")
	var n0 := _goods(Caravans.trader("marta"))
	w.choose(1)
	ok(not w.card_open() and Caravans.trust("marta") == trust0 - 2 and Caravans.escort_id() == "" and w.escorting() == "" and _goods(Caravans.trader("marta")) < n0 and Caravans.alive("marta"),
		"running leaves the cart to them: goods lost, trust %d to %d, no pay" % [trust0, Caravans.trust("marta")])
	gs.close_window()

func _ready() -> void:
	await get_tree().process_frame
	G.logged.connect(func(t, _k): log.append(t))
	_fresh()
	_test_data()
	_test_round()
	_test_consequences()
	await _test_settlement()
	await _test_road()
	if fails == 0: print("CARAVANS OK")
	else: print("CARAVANS FAILED: ", fails)
	get_tree().quit()
