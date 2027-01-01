extends Node
## Map extension "events" (agent A20): traps and dungeon events at run time. Reach it with G.mapview.ext["events"].
##
## Traps. A trap is a prop without sprite: {id, x, y, solid: false, trap: {kind, tier?, ...}} (kinds and numbers:
## data/dungeon_events.json). It is invisible until somebody of the party notices it (Perception, survival, moving
## slowly), then it shows on the floor, paths avoid it and a click on it disarms it with the best fitting skill for
## parts and experience. Whoever of the party steps on an armed trap springs it. State is kept in the prop key
## "state" (armed, found, sprung, disarmed), which the map saves.
##
## Events. scripts/systems/dungeon_events.gd writes them into a generated dungeon (def["de"]["events"]); data reaches
## this script through the script API: dun_event(kind, arg), dun(key), dun_set(key, value).
## Event state of a map lives in G.state["maps"][id]["de"] as {"<event id>.<key>": value}.

const DunEvents = preload("res://scripts/systems/dungeon_events.gd")
const HUNT_SPEED := 3.4

var map
var st: Dictionary = {}                 # saved event state of this map
var traps := {}                         # prop id -> {p: runtime prop, td: parameters, tile: Vector2i, node: Sprite2D or null}
var by_tile := {}                       # Vector2i -> prop id of the trap lying there
var cur := ""                           # event that the running narrator dialogue belongs to
var trail: Array = []                   # the last hexes the player stood on, newest last
var _t := 0.0
static var _marker: Texture2D

# ================================================================ setup
func attach(m) -> void:
	map = m
	if not G.state["maps"].has(map.id): G.state["maps"][map.id] = {}
	var ms: Dictionary = G.state["maps"][map.id]
	if not (ms.get("de") is Dictionary): ms["de"] = {}
	st = ms["de"]
	for pid in map.props:
		var p: Dictionary = map.props[pid]
		if p["def"].get("trap") is Dictionary: _register(p)
	for a in map.actors:
		if a == map.player or a.c.get("companion", false):
			if not a.step_done.is_connected(_on_step): a.step_done.connect(_on_step.bind(a))
	# every crew of rival scavengers decides for itself whether it is at war with the player
	for eid in events():
		if events()[eid].get("kind", "") == "rivals":
			G.state["hostile"]["de_rivals"] = bool(st.get("rivals_hostile", false))
			if map.has_method("refresh_hostility"): map.refresh_hostility()
			break
	if map.player != null:
		trail = [map.player.hex]
		_notice()

func events() -> Dictionary:
	var de = map.def.get("de") if map != null else null
	return de.get("events", {}) if de is Dictionary else {}

func ev(eid: String) -> Dictionary:
	return events().get(eid, {})

func tier() -> int:
	var de = map.def.get("de")
	if de is Dictionary and de.has("tier"): return int(de["tier"])
	return clampi(int(map.def.get("danger", 1)), 1, 5)

# ================================================================ state for conditions and effects in data
func cur_event() -> String:
	var a = G.ctx.get("actor")
	if a is Dictionary and DunEvents.mine(String(a.get("id", ""))): return String(a["id"]).split("_")[0]
	return cur

func _key(key: String) -> String:
	if key.find(".") >= 0 or DunEvents.mine(key): return key
	var e := cur_event()
	return key if e == "" else e + "." + key

func get_v(key: String):
	var k := _key(key)
	if st.has(k): return st[k]
	var parts := k.split(".", true, 1)
	if parts.size() == 2: return ev(parts[0]).get(parts[1], false)
	return false

func set_v(key: String, v = true) -> void:
	st[_key(key)] = v

# ================================================================ script entry: dun_event(kind, arg)
func fire(kind: String, arg := "") -> void:
	match kind:
		"disarm": disarm(arg)
		"spring": spring(arg, map.player)
		"find": found(arg)
		"reveal_traps": reveal_all()
		"ambush": _ambush(arg)
		"alarm": _alarm(arg)
		"alarm_off": _alarm_off(arg)
		"stalk": _stalk_start(arg)
		"stalk_feed": _stalk_end("fed", 60)
		"stalk_stand_down": _stalk_end("stood_down", 80)
		"stalk_turn": _stalk_turn()
		"stalk_call": _stalk_strike(cur_event())
		"leave": _leave(G.ctx.get("actor", {}).get("id", "") if G.ctx.get("actor") is Dictionary else "")
		"surv_gift": _surv_gift()
		"surv_rob": _surv_rob()
		"rivals_deal": _rivals_deal()
		"rivals_leave": _rivals_leave()
		"rivals_fight": _rivals_fight()
		_: push_warning("dun_event: unknown kind '%s'" % kind)

# ================================================================ traps
func _register(p: Dictionary) -> void:
	var pd: Dictionary = p["def"]
	var td := DunEvents.trap_def(pd["trap"], tier())
	if td.get("name", "") == "": return                       # unknown kind: inert
	var tile := Vector2i(int(pd["x"]), int(pd["y"]))
	if not pd.has("state"): pd["state"] = "armed"
	var tr := {"p": p, "td": td, "tile": tile, "node": null, "id": String(pd["id"])}
	traps[tr["id"]] = tr
	by_tile[tile] = tr["id"]
	if pd["state"] != "armed": _show(tr)

func trap_state(pid: String) -> String:
	return String(traps[pid]["p"]["def"].get("state", "armed")) if traps.has(pid) else ""

func _set_state(tr: Dictionary, s: String) -> void:
	tr["p"]["def"]["state"] = s

static func marker() -> Texture2D:
	## One floor tile of light, drawn once: the mark under a trap that has been noticed.
	if _marker == null:
		var img := Image.create(96, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 96:
				var d := absf(x - 47.5) / 48.0 + absf(y - 23.5) / 24.0
				var a := 0.0
				if d <= 0.72: a = 0.26
				elif d <= 0.8: a = 0.8
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_marker = ImageTexture.create_from_image(img)
	return _marker

func _show(tr: Dictionary) -> void:
	## Builds or refreshes what the player sees of a trap, and makes a noticed one clickable through the map's own
	## prop handling (hover, name, examine, walk next to it and use it).
	var p: Dictionary = tr["p"]
	var pd: Dictionary = p["def"]
	var s := String(pd.get("state", "armed"))
	var pos: Vector2 = MapView.hex_pos(tr["tile"])
	if tr["node"] == null:
		var spr := Sprite2D.new()
		spr.texture = marker()
		spr.position = pos
		spr.z_index = -6
		var gl := _Glyph.new()
		gl.name = "glyph"
		gl.kind = String(tr["td"].get("kind", ""))
		spr.add_child(gl)
		map.add_child(spr)
		tr["node"] = spr
	var node: Sprite2D = tr["node"]
	var glyph = node.get_node("glyph")
	glyph.state = s
	glyph.queue_redraw()
	node.self_modulate = Color(1.0, 0.32, 0.22, 0.75) if s == "found" else Color(1, 1, 1, 0.0)
	if s == "found":
		var sk: Array = DunEvents.disarm_skill(G.player, tr["td"])
		pd["name"] = String(tr["td"].get("name", "Trap"))
		pd["desc"] = "%s %s [%s %d to disarm it safely]" % [pd["name"] + ".", tr["td"].get("desc", ""), DB.skills.get(sk[0], {}).get("name", sk[0]), int(tr["td"].get("disarm", 30))]
		pd["use"] = ["dun_event('disarm', '%s')" % tr["id"]]
		p["node"] = node
		p["tex"] = marker()
		p["k"] = 1.0
		p["rect"] = Rect2(pos - Vector2(48, 24), Vector2(96, 48))
		map.prop_tile[tr["tile"]] = p
		_weight(tr["tile"], 14.0)
	else:
		pd.erase("use")
		pd["desc"] = "What is left of a %s. It is no danger to anybody now." % String(tr["td"].get("name", "trap")).to_lower()
		if map.prop_tile.get(tr["tile"]) == p: map.prop_tile.erase(tr["tile"])
		_weight(tr["tile"], 1.0)

func _weight(tile: Vector2i, wgt: float) -> void:
	## Paths go around a trap the party knows about, unless there is no other way.
	var astar = map.get("_astar")
	if astar != null and astar.has_point(map.ti(tile)): astar.set_point_weight_scale(map.ti(tile), wgt)

func _notice() -> void:
	var pl = map.player
	if pl == null or traps.is_empty(): return
	var score := 0
	for c in G.party():
		if int(c.get("hp", 1)) > 0: score = maxi(score, DunEvents.notice_score(c, pl.sneaking))
	var reach := 2 + (1 if Rules.attr(G.player, "PER") >= 7 else 0) + (1 if pl.sneaking else 0)
	for pid in traps:
		var tr: Dictionary = traps[pid]
		if trap_state(pid) != "armed": continue
		if MapView.hex_dist(pl.hex, tr["tile"]) > reach or not map.los(pl.hex, tr["tile"]): continue
		if score + int(tr["td"].get("luck", 0)) >= int(tr["td"].get("notice", 40)): found(pid)

func found(pid: String) -> void:
	if not traps.has(pid) or trap_state(pid) != "armed": return
	var tr: Dictionary = traps[pid]
	_set_state(tr, "found")
	_show(tr)
	G.say(String(tr["td"].get("found", "You notice a trap.")), "quest")
	Audio.sfx("ui_switch")
	G.add_xp(4 + int(tr["td"].get("tier", 1)) * 2)
	var pl = map.player
	if pl != null and pl.path.has(tr["tile"]): pl.stop()

func reveal_all() -> void:
	## Somebody told the player where the floor bites (a scavenger's sketch): every armed trap on the map shows.
	var n := 0
	for pid in traps:
		if trap_state(pid) == "armed":
			_set_state(traps[pid], "found")
			_show(traps[pid])
			n += 1
	if n > 0: G.say("%d marked on the sketch. You know where not to put your feet." % n, "good")

func _on_step(a) -> void:
	if map == null or a == null or not is_instance_valid(a) or a.dead: return
	if a == map.player:
		trail.append(a.hex)
		if trail.size() > 24: trail.pop_front()
		_notice()
		_stalk_step()
	var pid: String = by_tile.get(a.hex, "")
	if pid != "": _step_on(pid, a)
	if a == map.player and not a.dead and a.path.size() > 0:
		var nxt: String = by_tile.get(a.path[0], "")
		if nxt != "" and trap_state(nxt) == "found" and not traps[nxt].get("warned", false):
			traps[nxt]["warned"] = true
			a.stop()
			G.say("You stop short of the %s. Disarm it, find another way, or walk on if you must." % String(traps[nxt]["td"].get("name", "trap")).to_lower(), "dim")

func _step_on(pid: String, a) -> void:
	var s := trap_state(pid)
	if s != "armed" and s != "found": return
	var tr: Dictionary = traps[pid]
	if s == "found" and tr["td"].get("careful", false) and a.sneaking:
		if not tr.get("crept", false):
			tr["crept"] = true
			G.say("You pass under it one slow step at a time. Dust sifts down. Nothing else does.", "dim")
		return
	spring(pid, a)

func spring(pid: String, victim = null) -> void:
	if not traps.has(pid): return
	var s := trap_state(pid)
	if s != "armed" and s != "found": return
	var tr: Dictionary = traps[pid]
	var td: Dictionary = tr["td"]
	var tile: Vector2i = tr["tile"]
	_set_state(tr, "sprung")
	_show(tr)
	if victim != null and is_instance_valid(victim): victim.stop()
	if victim == null or victim == map.player or victim.c.get("companion", false): G.say(String(td.get("spring", "A trap goes off.")), "bad")
	if String(td.get("sfx", "")) != "": Audio.sfx(String(td["sfx"]))
	if float(td.get("shake", 0)) > 0.0: G.shake(float(td["shake"]))
	if td.get("alarm", false):
		_alarm(String(td.get("ev", "")))
		return
	if String(td.get("dtype", "")) == "explosive" and map.has_method("flash_light"): map.flash_light(MapView.hex_pos(tile) + Vector2(0, -20), Color(1.0, 0.7, 0.4), 0.35)
	var lo := int(td.get("dmg", [0, 0])[0])
	var hi := int(td.get("dmg", [0, 0])[1])
	var radius := int(td.get("radius", 0))
	var dtype := String(td.get("dtype", "normal"))
	for a in map.actors.duplicate():
		if a.dead: continue
		var d: int = MapView.hex_dist(a.hex, tile)
		if d > radius: continue
		var res := clampf(Rules.resist(a.c, dtype), 0.0, 95.0)
		var dmg := randi_range(lo, hi)
		if d > 0: dmg = int(dmg * 0.6)
		# canon: Magnetic Grip makes metal traps hit harder
		if td.get("metal", false) and a.c.get("muts", {}).has("magnetic_grip") and a.c["muts"]["magnetic_grip"].get("active", false): dmg = int(dmg * 1.25)
		dmg = int(dmg * (1.0 - res / 100.0)) - int(Rules.threshold(a.c, dtype))
		if hi > 0: _hurt(a, maxi(1, dmg), String(td.get("name", "a trap")))
		if a.dead: continue
		for sk in [["status", "status_chance"], ["status2", "status2_chance"]]:
			var sid := String(td.get(sk[0], ""))
			if sid == "" or not DB.statuses.has(sid): continue
			var ch := float(td.get(sk[1], 100)) * (1.0 - res / 100.0 if dtype == "poison" else 1.0)
			if randf() * 100.0 < ch and not (sid == "stunned" and Rules.has_flag(a.c, "mechanical") and dtype != "electric"):
				G.status_add(a.c, sid)
				a.float_text(DB.statuses[sid].get("name", sid), Color("ffd24a"))
	if td.get("rubble") is Array: _fall(td["rubble"])
	if int(td.get("noise", 0)) > 0: _noise(tile, int(td["noise"]))
	if int(td.get("minutes", 0)) > 0 and victim == map.player and not map.in_combat and not map.player.dead: G.pass_time(int(td["minutes"]))

func _hurt(a, dmg: int, source: String) -> void:
	if map.combat != null and map.combat.has_method("_raw_damage"):
		map.combat._raw_damage(a, dmg, source, null)
		if a == map.player: G.changed.emit()
		return
	a.c["hp"] = int(a.c["hp"]) - dmg
	a.float_text("%d" % dmg, Color(0.8, 1.0, 0.4))
	if a == map.player:
		G.say("You take %d damage from %s." % [dmg, source], "bad")
		G.changed.emit()
		if int(a.c["hp"]) <= 0: G.request.emit("player_dead", null)

func _fall(ids: Array) -> void:
	## The roof comes down: the rubble props of the definition (kept back by their "if") appear and block their tiles.
	for pid in ids:
		if st.get(pid, false) or map.props.has(pid): continue
		for src in map.def.get("props", []):
			if String(src.get("id", "")) != String(pid): continue
			var t := Vector2i(int(src["x"]), int(src["y"]))
			if map.occ.has(t) or map.is_blocked(t): break
			st[pid] = true
			var pd: Dictionary = src.duplicate(true)
			pd.erase("if")
			map._add_prop(pd)
			if pd.get("solid", true): map.set_blocked(t, true)
			break

func _noise(tile: Vector2i, reach: int) -> void:
	## Everything hostile within earshot knows where the party is and comes to look.
	if map.ext.has("critters"): map.ext["critters"].scare(tile, reach)
	if map.ext.has("small"): map.ext["small"].scare(tile, reach)
	for a in map.actors:
		if a.dead or not a.hostile_now or a.c.get("asleep", false): continue
		if MapView.hex_dist(a.hex, tile) <= reach:
			a.aware = true
			a.c["de_hunt"] = true

func disarm(pid: String) -> bool:
	if not traps.has(pid) or trap_state(pid) != "found": return false
	var tr: Dictionary = traps[pid]
	var td: Dictionary = tr["td"]
	var pl = map.player
	if pl != null and MapView.hex_dist(pl.hex, tr["tile"]) > 1:
		G.say("You have to stand next to it.", "dim")
		return false
	var sk: Array = DunEvents.disarm_skill(G.player, td)
	var need := int(td.get("disarm", 30))
	var chance := DunEvents.disarm_chance(G.player, td)
	var sname: String = DB.skills.get(sk[0], {}).get("name", sk[0])
	var arc: bool = td.get("arc", false) and G.has_mut("arc_nerves")
	if arc: chance = 100
	if chance <= 0:
		G.say("The %s is beyond your skill. [%s %d required]" % [String(td.get("name", "trap")).to_lower(), sname, need - 30], "bad")
		Audio.sfx("lock_fail")
		return false
	if not map.in_combat: G.pass_time(2)
	if randi() % 100 < chance:
		_set_state(tr, "disarmed")
		_show(tr)
		if arc: G.say("You lay your palm on the feeder and it forgets what it was for.", "mut")
		else: G.say("%s [%s %d]" % [String(td.get("disarmed", "You disarm it.")), sname, need], "good")
		Audio.sfx("lock_open")
		G.add_xp(10 + need / 2)
		for e in td.get("parts", []):
			if randf() * 100.0 >= float(e[2] if e.size() > 2 else 100) or not DB.items.has(e[0]): continue
			var n = e[1]
			if n is Array: n = randi_range(int(n[0]), int(n[1]))
			G.give(String(e[0]), int(n))
		if td.get("rubble") is Array: _fall(td["rubble"])
		return true
	if randi() % 100 < 30 + (need - int(sk[1])) * 2:
		G.say("Your hand slips.", "bad")
		spring(pid, pl)
	else:
		G.say("You do not manage it. The %s is still armed. [%s %d, %d%%]" % [String(td.get("name", "trap")).to_lower(), sname, need, chance], "bad")
		Audio.sfx("lock_fail")
	return false

# ================================================================ spawning and hunting
func _spawn(tpl: String, hx: Vector2i, hunt := false):
	if not DB.actors.has(tpl): return null
	var before: int = map.actors.size()
	G.spawn(tpl, hx.x, hx.y)
	if map.actors.size() <= before: return null
	var a = map.actors[map.actors.size() - 1]
	if not G.hostile_to_player(String(a.c.get("team", "neutral"))): a.c["team"] = "hostile"
	a.hostile_now = true
	a.aware = true
	if hunt: a.c["de_hunt"] = true
	return a

func hunters() -> Array:
	var out: Array = []
	for a in map.actors:
		if not a.dead and a.c.get("de_hunt", false): out.append(a)
	return out

func _process(dt: float) -> void:
	if map == null or map.player == null or map.paused or map.in_combat: return
	_t += dt
	if _t < 0.5: return
	_t = 0.0
	for a in map.actors:
		if a.dead or a.moving or not a.c.get("de_hunt", false) or not a.hostile_now: continue
		var path: Array = map.find_path(a.hex, map.player.hex, a, 1)
		if path.is_empty(): continue
		a.speed = HUNT_SPEED
		a.walk(path.slice(0, 6))

# ================================================================ events
func _text(eid_kind: String, key: String) -> String:
	var v = DunEvents.data().get("events", {}).get(eid_kind, {}).get(key, "")
	if v is Array: return String(v[randi() % v.size()]) if v.size() > 0 else ""
	return String(v)

func _ambush(eid: String) -> void:
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".fired", false): return
	st[eid + ".fired"] = true
	var warned: bool = DunEvents.notice_score(G.player, map.player.sneaking) >= int(e.get("warn", 55)) or G.has_mut("echo_sense")
	var first = null
	var pts: Array = e.get("pts", [])
	var tpls: Array = e.get("tpls", [])
	for i in mini(pts.size(), tpls.size()):
		var a = _spawn(String(tpls[i]), Vector2i(int(pts[i][0]), int(pts[i][1])))
		if a != null and first == null: first = a
	if first == null: return
	G.say(_text("ambush", "warned" if warned else "sprung"), "good" if warned else "bad")
	if warned: map.combat.start(null, true)
	else: map.combat.start(first)

func _alarm(eid: String) -> void:
	var e := ev(eid)
	if e.is_empty():
		G.say("The noise dies away. Nothing comes.", "dim")
		return
	if st.get(eid + ".off", false):
		G.say("The line parts. Nothing answers: the relay is dead.", "dim")
		return
	if st.get(eid + ".fired", false): return
	st[eid + ".fired"] = true
	G.say(_text("alarm", String(e.get("mode", "rattle"))), "bad")
	Audio.sfx("alarm")
	var sp: Array = e.get("spawn", [map.player.hex.x, map.player.hex.y])
	var at := Vector2i(int(sp[0]), int(sp[1]))
	if MapView.hex_dist(at, map.player.hex) < 6 and trail.size() > 0: at = trail[0]
	for tpl in e.get("tpls", []): _spawn(String(tpl), at, true)

func _alarm_off(eid: String) -> void:
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".off", false) or st.get(eid + ".fired", false):
		G.say("The relay is dead.", "dim")
		return
	var have := maxi(G.skill("engineering"), G.skill("computing"))
	var need := int(e.get("dc", 40))
	if have < need:
		G.say("%s [Engineering or Computing %d required]" % [_text("alarm", "panel_fail"), need], "bad")
		Audio.sfx("lock_fail")
		return
	st[eid + ".off"] = true
	G.say("%s [Engineering or Computing %d]" % [_text("alarm", "panel_off"), need], "good")
	Audio.sfx("lock_open")
	G.add_xp(10 + need / 2)
	for pid in traps:
		var tr: Dictionary = traps[pid]
		if String(tr["td"].get("ev", "")) == eid and ["armed", "found"].has(trap_state(pid)):
			_set_state(tr, "disarmed")
			_show(tr)

# ---------------------------------------------------------------- something that follows the player
func _stalk_start(eid: String) -> void:
	var e := ev(eid)
	if e.is_empty() or int(st.get(eid + ".stage", 0)) > 0: return
	st[eid + ".stage"] = 1
	st[eid + ".steps"] = 0
	G.say(_text("stalker", "start"), "bad")

func _stalk_step() -> void:
	if map.in_combat: return
	var evs := events()
	for eid in evs:
		if evs[eid].get("kind", "") != "stalker": continue
		var stage := int(st.get(eid + ".stage", 0))
		if stage < 1 or stage > 4: continue
		st[eid + ".steps"] = int(st.get(eid + ".steps", 0)) + 1
		if int(st[eid + ".steps"]) < int(evs[eid].get("gap", 18)): continue
		st[eid + ".steps"] = 0
		stage += 1
		st[eid + ".stage"] = stage
		match stage:
			2, 4:
				G.say(_text("stalker", "cues"), "bad")
				Audio.sfx("step_concrete%d" % (1 + randi() % 3), 0.0, -8.0)
			3:
				cur = eid
				map.player.stop()
				if DB.dialogues.has("de_follow"): G.dialogue("de_follow")
				else: G.say(_text("stalker", "cues"), "bad")
			5: _stalk_strike(eid)

func _behind() -> Vector2i:
	## A tile on the way the player came, far enough back to be out of reach for a moment.
	var pl = map.player
	for t in trail:
		if MapView.hex_dist(t, pl.hex) >= 5 and not map.is_blocked(t): return map.free_hex_near(t)
	return map.free_hex_near(trail[0] if trail.size() > 0 else pl.hex, 1)

func _stalk_strike(eid: String):
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".out", false): return null
	st[eid + ".out"] = true
	st[eid + ".stage"] = 9
	G.say(_text("stalker", "strike"), "bad")
	Audio.sfx("creature_growl")
	return _spawn(String(e.get("tpl", "de_stalker")), _behind(), true)

func _stalk_end(text_key: String, xp: int) -> void:
	var eid := cur_event()
	if ev(eid).is_empty(): return
	st[eid + ".stage"] = 9
	G.say(_text("stalker", text_key), "good")
	G.add_xp(xp)

func _stalk_turn() -> void:
	## The player lies in wait: the follower walks into view without knowing it is watched, and the first blow is free.
	var eid := cur_event()
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".out", false): return
	st[eid + ".out"] = true
	st[eid + ".stage"] = 9
	G.say(_text("stalker", "turned"), "good")
	var pl = map.player
	var at: Vector2i = map.free_hex_near(trail[maxi(0, trail.size() - 4)] if trail.size() > 0 else pl.hex, 1)
	var a = _spawn(String(e.get("tpl", "de_stalker")), at)
	if a == null: return
	a.aware = false
	map.combat.start(null, true)

# ---------------------------------------------------------------- people
func _remove(aid: String) -> void:
	## Takes an actor off this map for good without the global "gone_<id>" flag (event ids repeat in every dungeon).
	if aid == "": return
	var a = map.actor_by_id(aid)
	if a != null:
		if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
		map.actors.erase(a)
		a.queue_free()
	var ms: Dictionary = G.state["maps"][map.id]
	if not (ms.get("actors") is Dictionary): ms["actors"] = {}
	ms["actors"][aid] = {"removed": true}

func _leave(aid: String) -> void:
	_remove(aid)

func _surv_gift() -> void:
	var eid := cur_event()
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".gift", false): return
	st[eid + ".gift"] = true
	for it in G.roll_loot("de_survivor_gift"):
		G.add_item(G.player, it)
		G.say("You receive %s%s." % [DB.item_name(it), (" x%d" % int(it["n"])) if int(it.get("n", 1)) > 1 else ""], "loot")
	if e.get("key", false) and not st.get(eid + ".key_given", false):
		st[eid + ".key_given"] = true
		G.give("de_cache_key")
	G.karma_add(3)
	G.add_num("de_rescued", 1)
	G.add_xp(40 + tier() * 15)

func _surv_rob() -> void:
	var eid := cur_event()
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".robbed", false): return
	st[eid + ".robbed"] = true
	for it in G.roll_loot("de_survivor_pack"):
		G.add_item(G.player, it)
		G.say("You take %s%s." % [DB.item_name(it), (" x%d" % int(it["n"])) if int(it.get("n", 1)) > 1 else ""], "loot")
	if e.get("key", false) and not st.get(eid + ".key_given", false):
		st[eid + ".key_given"] = true
		G.give("de_cache_key")
	G.karma_add(-8)

func _crew(eid: String) -> Array:
	var out: Array = []
	for a in map.actors:
		if String(a.id).begins_with(eid + "_riv"): out.append(a)
	return out

func _rivals_deal() -> void:
	var eid := cur_event()
	var e := ev(eid)
	if e.is_empty() or st.get(eid + ".deal", false): return
	st[eid + ".deal"] = true
	if e.get("key", false) and not st.get(eid + ".key_given", false):
		st[eid + ".key_given"] = true
		G.give("de_cache_key")
	G.give("de_scav_map")
	reveal_all()
	G.add_xp(30 + tier() * 10)

func _rivals_leave() -> void:
	var eid := cur_event()
	var e := ev(eid)
	if e.is_empty(): return
	st[eid + ".gone"] = true
	if e.get("key", false) and not st.get(eid + ".key_given", false):
		st[eid + ".key_given"] = true
		G.say("The boss tosses a key at your feet on the way out. 'Yours, then. Choke on it.'", "loot")
		G.give("de_cache_key")
	for a in _crew(eid): _remove(String(a.id))
	if map.props.has(eid + "_lamp"): G.set_prop(eid + "_lamp", "removed", true)

func _rivals_fight() -> void:
	st["rivals_hostile"] = true
	G.set_hostile("de_rivals", true)
	G.karma_add(-3)
	map.combat.start(null, false)

# ================================================================ what a trap looks like once it has been seen
class _Glyph extends Node2D:
	var kind := ""
	var state := "found"
	func _draw() -> void:
		var live := state == "found"
		var c := Color(0.92, 0.9, 0.82, 0.95) if live else Color(0.5, 0.5, 0.48, 0.55)
		var hot := Color(1.0, 0.35, 0.2, 0.95) if live else Color(0.4, 0.38, 0.36, 0.5)
		if state == "sprung" and ["tripwire", "mine", "ceiling"].has(kind):
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 30.0, Color(0.05, 0.04, 0.03, 0.55))
			draw_circle(Vector2(4, -3), 17.0, Color(0.02, 0.02, 0.02, 0.5))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		match kind:
			"tripwire", "alarm":
				var a := Vector2(-30, -8)
				var b := Vector2(30, 8)
				draw_line(a, a + Vector2(0, -12), c, 2.0)
				draw_line(b, b + Vector2(0, -12), c, 2.0)
				if state == "found": draw_line(a + Vector2(0, -9), b + Vector2(0, -9), c, 1.2, true)
				else:
					draw_line(a + Vector2(0, -9), Vector2(-8, 2), c, 1.2, true)
					draw_line(b + Vector2(0, -9), Vector2(12, 6), c, 1.2, true)
				if kind == "alarm": draw_circle(b + Vector2(0, -15), 4.0, hot)
				else: draw_rect(Rect2(a + Vector2(-5, -8), Vector2(7, 9)), hot)
			"mine":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
				draw_circle(Vector2.ZERO, 15.0, Color(0.2, 0.2, 0.19, 0.9))
				draw_arc(Vector2.ZERO, 15.0, 0, TAU, 24, c, 1.5)
				draw_circle(Vector2.ZERO, 4.5, hot)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			"gas":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
				draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, c, 1.5)
				for i in range(-2, 3): draw_line(Vector2(i * 6, -13), Vector2(i * 6, 13), c, 1.2)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				draw_rect(Rect2(Vector2(20, -16), Vector2(8, 16)), hot)
			"shock":
				for p in [Vector2(-16, 0), Vector2(16, 0), Vector2(0, -8), Vector2(0, 8)]:
					draw_polyline(PackedVector2Array([p + Vector2(-13, 0), p + Vector2(0, -6.5), p + Vector2(13, 0), p + Vector2(0, 6.5), p + Vector2(-13, 0)]), c, 1.2, true)
				draw_polyline(PackedVector2Array([Vector2(-6, -10), Vector2(2, -3), Vector2(-3, 0), Vector2(6, 9)]), Color(0.5, 0.8, 1.0, 0.95) if live else hot, 2.0, true)
			"snare":
				draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
				draw_arc(Vector2.ZERO, 13.0, 0, TAU, 20, c, 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				draw_line(Vector2(13, 0), Vector2(30, -18), c, 1.5, true)
				draw_circle(Vector2(30, -18), 3.0, hot)
			"ceiling":
				draw_polyline(PackedVector2Array([Vector2(-26, -4), Vector2(-10, 2), Vector2(-4, -6), Vector2(8, 3), Vector2(24, -2)]), c, 1.5, true)
				draw_polyline(PackedVector2Array([Vector2(-4, -6), Vector2(-8, -12)]), c, 1.2, true)
				draw_line(Vector2(14, 6), Vector2(14, -34), hot, 3.0)
				for i in 5: draw_circle(Vector2(-18 + i * 8, 8 - (i % 2) * 5), 1.6, c)
			_:
				draw_circle(Vector2.ZERO, 5.0, hot)
