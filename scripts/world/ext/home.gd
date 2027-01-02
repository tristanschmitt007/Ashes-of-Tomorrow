extends Node
## Map extension "home": a home of the player's while one is there (rules: scripts/systems/homes.gd, docs/ARCHITECTURE.md section 49).
##  * Companions who live here have a day: work in the yard, an hour on the bench, the fire, their bed (ext/daily.gd does the walking).
##  * A raid that is due while the player is at home really comes: down the road, to the gate, and its leader opens his mouth first
##    (dialogue hm_raid: pay, frighten them, fight). Whoever lives here and every hired guard fights on the player's side.
##  * From the lever room one only sees them coming. Whoever does not go down in time has the walls do it alone.
## State: raid = {at, who, party, waiting, on, left: [templates still standing], paid}. Raiders are actors "hm_raid_<n>" of the team hm_raid.
## Public: raiders(), raid_on(), decide(how).
const Homes := preload("res://scripts/systems/homes.gd")
const Daily := preload("res://scripts/world/ext/daily.gd")
const TEAM := "hm_raid"
const TICK := 0.5
const LATE := 90                        # minutes they shout at the gate before they come in by themselves
var map
var id := ""
var outside := false                    # this is the map with the gate
var _t := 0.0
var _mode := ""                         # "" | come | talk | fight
var _seen := false
var _given: Array = []                  # whose day was written into the daily plan

func attach(m) -> void:
	map = m
	id = Homes.at_map(map.id)
	if id == "" : set_process(false); return
	outside = map.id == String(Homes.def(id)["map"])
	if not outside: return
	map.combat.ended.connect(_over)
	map.combat.killed.connect(func(_a, _b): _count())
	_days()
	if not Homes.owned(id): return
	var r: Dictionary = Homes.state(id)["raid"]
	if r.get("on", false):
		if raiders().is_empty(): _enter(r.get("left", r["party"]), true)       # an old position without them: they stand where they stood, at the gate
		_mode = "fight" if G.state["hostile"].get(TEAM, false) else "come"
		if _mode == "come": _to_gate.call_deferred(raiders())

func _exit_tree() -> void:
	for c in _given: if Daily.data().get(map.id) is Dictionary: Daily.data()[map.id].erase(c)

func _days() -> void:
	## Three beds, three ways to spend a day; written into the plan of ext/daily.gd for as long as this map stands.
	if not Homes.owned(id): return
	var d := Homes.def(id)
	if not (Daily.data().get(map.id) is Dictionary): Daily.data()[map.id] = {}
	for cid in Homes.state(id)["lodgers"]:
		var b := String(Homes.state(id)["lodgers"][cid])
		if not d.get("days", {}).has(b) or Daily.data()[map.id].has(cid): continue
		Daily.data()[map.id][cid] = d["days"][b]
		_given.append(cid)
	if _given.is_empty() or not (map.ext as Dictionary).has("daily"): return
	var day = map.ext["daily"]                            # it looked round before this was written: once more, for these
	for cid in _given:
		var a = map.actor_by_id(cid)
		if a != null: day._st.erase(a)
	day._take_new()
	for cid in _given:
		var a = map.actor_by_id(cid)
		if a != null and day._st.has(a): day._place(a)

# ---------------------------------------------------------------- before it is the player's
const TAX := ["hm_ott", "hm_tax_1", "hm_tax_2", "hm_tax_3"]
func _tenants() -> void:
	## Signal Box North: the Rail Tax at the wall. When none of them stands there any more, however that came about, the quest goes on.
	if G.flag("hm_ott_done") or not TAX.all(func(n): var a = map.actor_by_id(n); return a == null or a.dead or a.c.get("surrendered", false)): return
	G.set_flag("hm_ott_done")
	G.quest_set("hm_roof", 20)
func tax_leaves() -> void:
	## G.hm_off: they go off down the road, and are gone.
	G.quest_set("hm_roof", 20) if not Homes.owned(id) else null
	_walk_off(TAX)
func minna_leaves() -> void: _walk_off(["hm_minna"])
func _walk_off(names: Array) -> void:
	var to := Vector2i(int(Homes.def(id)["raid_at"][0]), int(Homes.def(id)["raid_at"][1]))
	var who: Array = names.map(func(n): return map.actor_by_id(n)).filter(func(a): return a != null and not a.dead)
	for a in who:
		a.set_meta("wl_hold", true)
		a.speed = a.stroll()
		a.walk(map.find_path(a.hex, map.free_hex_near(to), a, 2))
	if who.is_empty(): return
	get_tree().create_timer(11.0).timeout.connect(func():
		for a in who: if is_instance_valid(a) and not a.dead: map._on_request("remove_actor", a.id))

# ---------------------------------------------------------------- the raid
func raiders() -> Array:
	return map.actors.filter(func(a): return is_instance_valid(a) and String(a.id).begins_with("hm_raid_") and not a.dead and not a.c.get("defeated", false) and not a.c.get("surrendered", false))
func raid_on() -> bool: return Homes.owned(id) and Homes.state(id)["raid"].get("on", false)

func _process(dt: float) -> void:
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.player.dead or map.paused or map.in_combat: return
	if outside and id == "sbn": _tenants()
	if not Homes.owned(id): return
	var r: Dictionary = Homes.state(id)["raid"]
	if r.is_empty() or not (r.get("waiting", false) or r.get("on", false)): return
	if not outside:
		if not _seen:
			_seen = true
			G.say("Through the glass you see them on the road: %s, %s. They are not in a hurry." % [r["who"], Homes.count_text((r["party"] as Array).size())], "bad")
			Audio.sfx("ui_error")
		if not r.get("on", false) and Homes.now() > int(r["at"]) + LATE: Homes.resolve(id)
		return
	if not r.get("on", false): _enter(r["party"]); return
	if _mode == "fight": return
	var who := raiders()
	if who.is_empty(): _done(true); return
	var lead = who[0]
	var far: int = map.hex_dist(lead.hex, map.player.hex)
	var close: bool = far <= 9 and map.los(lead.hex, map.player.hex) or far <= 15 and not lead.moving      # (from the gate he shouts over the fence)
	if _mode == "come" and (close or not lead.moving):
		if close:
			_mode = "talk"
			for a in who: a.stop(); a.face_hex(map.player.hex)
			G.request.emit("dialogue", {"id": "hm_raid", "actor": lead})
		elif Homes.now() > int(r["at"]) + LATE: decide("fight")

func _enter(party: Array, at_gate := false) -> void:
	var r: Dictionary = Homes.state(id)["raid"]
	r["on"] = true
	r["left"] = party.duplicate()
	G.state["hostile"].erase(TEAM)
	var d := Homes.def(id)
	var gate := Vector2i(int(d["gate"][0]), int(d["gate"][1]) + 3)
	var from := gate if at_gate else Vector2i(int(d["raid_at"][0]), int(d["raid_at"][1]))
	var order := party.duplicate()
	order.sort_custom(func(a, b): return int(DB.actors[a].get("level", 1)) > int(DB.actors[b].get("level", 1)))
	for i in order.size():
		var c: Dictionary = G.make_char(String(order[i]))
		c["id"] = "hm_raid_%d" % i
		c["team"] = TEAM
		c["ai"] = "guard" if i == 0 else String(c.get("ai", "aggressive"))
		c["dialogue"] = "hm_raid"
		c["raid_tpl"] = order[i]
		var old = map.actor_by_id(c["id"])
		if old != null: map.actors.erase(old); map.occ.erase(old.hex); old.queue_free()
		var a = map._add_actor(c, map.free_hex_near(from + Vector2i((i % 5) * 2 - 4, i / 5 * 2)), {"id": c["id"], "dyn": true}, 6)
		a.home = a.hex
		a.set_meta("wl_hold", true)                       # MapView._explore_ai leaves them to this extension until it comes to blows
	if not at_gate: _to_gate(raiders())
	_mode = "come"
	if not at_gate:
		G.say("They are here. %s, %s, on the road to the gate." % [Homes._cap(String(r["who"])), Homes.count_text(party.size())], "bad")
		Audio.sfx("bell_far" if Audio.has_method("has") and Audio.has("bell_far") else "ui_error")

func _to_gate(who: Array) -> void:
	var d := Homes.def(id)
	for i in who.size():
		var a = who[i]
		if not is_instance_valid(a) or a.dead: continue
		a.set_meta("wl_hold", true)
		a.speed = a.stroll()
		a.walk(map.find_path(a.hex, map.free_hex_near(Vector2i(int(d["gate"][0]) + [0, -2, 2, -4, 4][i % 5], int(d["gate"][1]) + 3 + i / 5)), a, 1))

func decide(how: String) -> void:
	## Called by the conversation at the gate (G.home_raid).
	if not raid_on(): return
	var who := raiders()
	match how:
		"fight":
			_mode = "fight"
			for a in who: a.remove_meta("wl_hold"); a.aware = true
			_rally(true)
			G.state["hostile"][TEAM] = true
			map.refresh_hostility()
			if not who.is_empty(): map.combat.start(who[0])
		"paid", "scared":
			_go_away(who)
			if how == "scared": Homes.note(id, "%s came, talked, and went away again." % Homes._cap(String(Homes.state(id)["raid"].get("who", "they")))); Homes.over(id, true, false); G.add_xp(60 + 10 * G.level())
			else: Homes.note(id, "Paid at the gate. They counted it twice."); Homes.over(id, false, false)
			_mode = ""

func _go_away(who: Array) -> void:
	var d := Homes.def(id)
	for a in who:
		a.set_meta("hm_off", true)
		a.walk(map.find_path(a.hex, map.free_hex_near(Vector2i(int(d["raid_at"][0]), int(d["raid_at"][1]))), a, 1))
	get_tree().create_timer(9.0).timeout.connect(func():
		for a in who: if is_instance_valid(a) and not a.dead and a.has_meta("hm_off"): _off(a))

func _off(a) -> void:
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	a.queue_free()

func _rally(on: bool) -> void:
	## Everybody who lives here stands up for it. (A guard of the neutral team joins a fight by himself: Combat.start.)
	for c in Homes.residents(id):
		var a = map.actor_by_id(String(c.get("id", "")))
		if a == null or a.dead: continue
		if on:
			if not c.has("hm_was"): c["hm_was"] = [c.get("ai", ""), c.get("team", "")]
			c["ai"] = "guard"; c["team"] = "neutral"
			c.erase("asleep")
		elif c.has("hm_was"):
			c["ai"] = c["hm_was"][0]; c["team"] = c["hm_was"][1]
			c.erase("hm_was")
			if int(c.get("hp", 1)) <= 0: c["hp"] = 1

func _count() -> void:
	if raid_on(): Homes.state(id)["raid"]["left"] = raiders().filter(func(a): return String(a.c.get("ai_state", "")) != "flee").map(func(a): return a.c.get("raid_tpl", "raider_scav"))

func _over() -> void:
	if not raid_on() or map.player == null or map.player.dead: return
	_count()
	if (Homes.state(id)["raid"]["left"] as Array).is_empty(): _done(true)
	else:
		# the fight broke off, and some of them still stand there: they begin again when somebody shows himself
		_mode = "fight"
func _done(won: bool) -> void:
	_mode = ""
	for a in map.actors.duplicate():
		if is_instance_valid(a) and String(a.id).begins_with("hm_raid_") and not a.dead and String(a.c.get("ai_state", "")) == "flee": _go_away([a])
	_rally(false)
	G.state["hostile"].erase(TEAM)
	Homes.over(id, won)
