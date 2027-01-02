extends Node
## Map extension "front": a post that changes hands, while somebody is looking (rules: scripts/systems/fronts.gd, docs/ARCHITECTURE.md section 51).
##  * The garrison: as many people as the post has strength, people of whoever holds it, each in their place. They are guests: the map does not save them,
##    a dead one becomes an ordinary body. New ones come when the strength grows.
##  * The flag on the pole (piece op_pole), which changes with the holder, and the crosses for those who have died here.
##  * An attack: the others lie before the post, and a conversation asks where the player stands (op_siege). Fight for the one side, for the other, talk both
##    of them out of it, or lie in the ditch and watch who is left.
##  * The same on the road between two posts (map "front_clash": {"own", "foe", "spots", "attack"}), and a band that the party has attacked (map "front_band").
## Map data: "front": {"spots": [[x, y, face], ..] the first one is the captain's, "attack": [[x, y, face], ..] where the others lie, "from": [x, y] where they come from,
##    "pole": prop id, "graves": [[x, y], ..]}
## Public: own, foe, mode, side, act(what, arg), captain().
const Fronts := preload("res://scripts/systems/fronts.gd")
const TEAM_FOE := "op_foe"                       # whoever the player has decided against
const TICK := 0.5
const FLAG := Vector2(168, 168)                  # one cell of assets/props/op_flags.webp, logical px
const ROWS := ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots", "raiders", "brutes"]
var map
var id := ""                                     # the post, "" on the road
var d := {}
var own: Array = []
var foe: Array = []
var f_own := ""
var f_foe := ""
var mode := ""                                   # "" | come | talk | fight
var side := ""                                   # own | foe, while it is being fought
var road := ""                                   # the band on whose account this piece of road is on the map
var _t := 0.0
var _flag: Sprite2D
var _wave := 0.0
var _jacks: Array = []
var _busy := false
var _dead := 0

func attach(m) -> void:
	map = m
	road = String(map.def.get("front_band", ""))
	if Fronts.is_post(String(map.id)) and map.def.get("front") is Dictionary:
		id = String(map.id); d = map.def["front"]
	elif map.def.get("front_clash") is Dictionary: d = map.def["front_clash"]
	for pid in map.props.keys():
		if String(map.props[pid]["def"].get("prop", "")).begins_with("op_jack_"): _pumpjack(map.props[pid])
	set_process(id != "" or not d.is_empty() or not _jacks.is_empty())
	map.combat.killed.connect(_on_killed)
	map.combat.ended.connect(_on_ended)
	if id != "": _post()
	elif not d.is_empty(): _clash.call_deferred()

func _exit_tree() -> void:
	if G.time_passed.is_connected(_on_time): G.time_passed.disconnect(_on_time)
	left()

func left() -> void:
	## The party goes. Whatever has not been decided is decided without them, with the people who are left.
	if map == null or mode == "": return
	mode = ""
	if id == "": return
	var b := Fronts.band_at(id, "siege")
	if b.is_empty(): return
	b["n"] = maxi(1, _alive(foe).size())
	b["t2"] = mini(int(b["t2"]), Fronts.now() + 20)
	_teams_back()

func _teams_back() -> void:
	G.state["hostile"].erase(TEAM_FOE)

# ---------------------------------------------------------------- the post
func _post() -> void:
	G.state["hostile"].erase(TEAM_FOE)
	Fronts.tick()
	f_own = Fronts.owner(id)
	for a in map.actors.duplicate():             # the dead of the last time have been buried
		if a.dead and String(a.id).begins_with("op_") and G.day() > int(a.c.get("op_day", 0)) + 1: map._on_request("remove_actor", a.id)
	var g: Array = d.get("graves", [])
	for i in mini(g.size(), int(Fronts.post(id)["dead"])):
		map._add_prop({"id": "op_grave_%d" % i, "prop": "grave_marker", "x": int(g[i][0]), "y": int(g[i][1]), "guest": true, "name": "Grave", "text": GRAVES[posmod(hash(id) + i * 5, GRAVES.size())]})
	_garrison()
	_hoist(f_own, false)
	_belongings()
	G.time_passed.connect(_on_time)
	if not Fronts.band_at(id, "siege").is_empty(): _besiege(true)
const GRAVES := ["Two boards, nailed crosswise. A name, and under it a second one, in another hand: *him too*.", "No name. Somebody has hung a cap on it.", "*He only wanted to see who it was.*", "A cross made of a road sign. It says NO THROUGH ROAD.", "The name is from the one side and the helmet is from the other. They had to be quick.",
	"*Third watch.* Nothing else.", "Somebody has put a tin of plums on it. Nobody has taken it, and everybody is hungry.", "*She was right about the ladder.*", "A number, a date, and a drawing of a dog.", "The ground was frozen. One can see that from how short it is."]

func _belongings() -> void:
	## what stands here belongs to whoever holds the place
	for pid in map.props:
		var pd: Dictionary = map.props[pid]["def"]
		if pd.get("op_goods", false):
			if f_own == "" or Fronts.wild(f_own): pd.erase("owner")
			else: pd["owner"] = f_own

func _make(tpl: String, f: String, i: int, talk: String) -> Dictionary:
	var c: Dictionary = G.make_char(tpl)
	c["id"] = "op_%d" % Fronts.number()
	c["op_side"] = f
	c["op_day"] = G.day()
	if not Fronts.wild(f):
		c["faction"] = f; c["team"] = f; c["ai"] = "guard"; c["dialogue"] = talk
	else: c["ai"] = "guard" if i > 0 else String(c.get("ai", "aggressive"))
	return c
func _place(c: Dictionary, at: Vector2i, face: int) -> Object:
	var a = map._add_actor(c, map.free_hex_near(at), {"id": c["id"], "guest": true}, face)
	a.home = a.hex
	return a
func _garrison() -> void:
	## fills the places that are empty, up to the strength of the post
	if f_own == "": return
	var sp: Array = d.get("spots", [])
	var fo := Fronts.force(f_own)
	var have := _alive(own)
	var n := mini(Fronts.strength(id), sp.size())
	var taken := have.map(func(a): return int(a.get_meta("op_spot", -1)))
	for i in sp.size():
		if have.size() >= n: break
		if taken.has(i): continue
		var boss: bool = i == 0 and (not Fronts.wild(f_own) or n >= 4)
		var a = _place(_make(String(fo["captain"]) if boss else String(fo["men"][(i + hash(id)) % 5]), f_own, i, "op_captain" if boss else "op_man"), Vector2i(int(sp[i][0]), int(sp[i][1])), int(sp[i][2]))
		a.set_meta("op_spot", i)
		own.append(a); have.append(a)
func captain():
	for a in _alive(own): if int(a.get_meta("op_spot", -1)) == 0: return a
	return null
func _alive(l: Array) -> Array: return l.filter(func(a): return is_instance_valid(a) and not a.dead and not a.c.get("surrendered", false) and not a.c.get("unconscious", false))
func _standing(l: Array) -> Array: return _alive(l).filter(func(a): return String(a.c.get("ai_state", "")) != "flee")

# ---------------------------------------------------------------- the flag, and what moves
func _hoist(f: String, slowly := true) -> void:
	if _flag != null and is_instance_valid(_flag):
		var old := _flag.get_parent()
		_flag = null
		if slowly:
			var t := old.create_tween(); t.tween_property(old.get_child(0), "position:y", old.get_child(0).position.y + 330.0, 2.4); t.tween_callback(old.queue_free)
		else: old.queue_free()
	var p = map.props.get(String(d.get("pole", "op_pole")))
	if p == null or f == "" or not ROWS.has(f): return
	var tex: Texture2D = DB.tex("props/op_flags.png")
	if tex == null: return
	var base := Node2D.new()
	base.position = Vector2((int(p["def"]["x"]) - int(p["def"]["y"])) * 48, (int(p["def"]["x"]) + int(p["def"]["y"]) + 1) * 24 + 1)
	_flag = Sprite2D.new()
	_flag.texture = tex; _flag.centered = false; _flag.hframes = 8; _flag.vframes = ROWS.size(); _flag.frame = ROWS.find(f) * 8
	_flag.scale = Vector2.ONE * (FLAG.x * 8.0 / float(tex.get_width()))
	var top := Vector2(-3, -438)
	_flag.position = top if not slowly else top + Vector2(0, 330)
	base.add_child(_flag)
	map._ysort.add_child(base)
	if slowly:
		var t := base.create_tween(); t.tween_interval(2.6); t.tween_property(_flag, "position:y", top.y, 4.0).set_trans(Tween.TRANS_SINE)
		Audio.sfx("cloth" if Audio.has_method("has") and Audio.has("cloth") else "pickup")

func _process(dt: float) -> void:
	_wave += dt * (7.0 if ["rain", "sandstorm", "ash", "storm"].has(String(map.weather)) else 4.5)
	if _flag != null and is_instance_valid(_flag): _flag.frame = (_flag.frame / 8) * 8 + int(_wave) % 8
	for j in _jacks:                                 # the pumpjack: one stroke in eight seconds
		var was := int(j["k"])
		j["k"] = fmod(float(j["k"]) + dt, 8.0)
		if int(j["k"]) != was: _stroke(j["all"], int(j["k"]))
	_t += dt
	if _t < TICK: return
	_t = 0.0
	if map == null or map.player == null or map.player.dead or map.paused or map.in_combat or _busy: return
	if mode == "come":
		var w := _alive(foe)
		if w.is_empty(): _won("own"); return
		if not w.any(func(a): return a.moving) or w.any(func(a): return map.hex_dist(a.hex, map.player.hex) <= 7): _talk()
func _pumpjack(p: Dictionary) -> void:
	## all eight positions stand on top of each other, and one of them is seen
	var pd: Dictionary = p["def"]
	var all: Array = []
	for k in 8:
		if String(pd["prop"]) == "op_jack_%d" % k: all.append(p["node"]); continue
		var n := "%s_%d" % [pd["id"], k]
		map._add_prop({"id": n, "prop": "op_jack_%d" % k, "x": int(pd["x"]), "y": int(pd["y"]), "solid": false, "guest": true})
		all.append(map.props[n]["node"])
	var j := {"all": all, "k": randf() * 8.0}
	_jacks.append(j)
	_stroke(all, int(j["k"]))
func _stroke(all: Array, k: int) -> void:
	for i in 8:
		if is_instance_valid(all[i]): all[i].modulate = Color(1, 1, 1, 1.0 if i == k else 0.0)

func _on_time(_m := 0) -> void:
	if id == "" or map.in_combat or _busy or not Fronts.watched(id): return
	Fronts.tick()
	if Fronts.owner(id) != f_own and mode == "": _handed_over()
	elif mode == "" and f_own != "": _garrison()
	if mode == "" and not Fronts.band_at(id, "siege").is_empty(): _besiege(false)
func _handed_over() -> void:
	for a in _alive(own): _off(a)
	own = []
	f_own = Fronts.owner(id)
	_garrison(); _hoist(f_own); _belongings()

# ---------------------------------------------------------------- somebody wants it
func _besiege(lying: bool) -> void:
	var b := Fronts.band_at(id, "siege")
	f_foe = String(b["f"])
	_enter(int(b["n"]), lying)
	if b.get("with", false):                            # the party has walked here beside them
		mode = "talk"
		get_tree().create_timer(0.8).timeout.connect(func(): if is_inside_tree() and mode == "talk": _talked("foe"))
	elif lying: mode = "talk"; get_tree().create_timer(1.3).timeout.connect(_talk)
	else:
		mode = "come"
		G.say("There are people on the road. %d of them, under the flag of %s, and they aren't bringing anything." % [int(b["n"]), Fronts.fname(f_foe)] if not Fronts.wild(f_foe) else "There are people on the road. %d of them, and no flag." % int(b["n"]), "bad")
func _clash() -> void:
	f_own = String(d["own"]); f_foe = String(d["foe"])
	G.state["hostile"].erase(TEAM_FOE)
	if not d.has("spots"):
		# on a piece of road the generator has made: one side left of the way, the other right of it, and the way is towards the middle of the map
		var P := Vector2(map.player.hex)
		var to := (Vector2(map.w, map.h) * 0.5 - P).normalized()
		var side_ := Vector2(-to.y, to.x)
		var n := int(d.get("n", 3))
		var at := func(s: float) -> Array: return range(n).map(func(i): var q: Vector2 = P + to * (8.0 + 2.0 * i) + side_ * s * 6.5; return [clampi(int(q.x), 3, map.w - 4), clampi(int(q.y), 3, map.h - 4), 1])
		d["spots"] = at.call(-1.0); d["attack"] = at.call(1.0)
	var sp: Array = d["spots"]
	for i in sp.size():
		var a = _place(_make(String(Fronts.force(f_own)["men"][i % 5]), f_own, i, "op_man"), Vector2i(int(sp[i][0]), int(sp[i][1])), 1)
		a.set_meta("wl_hold", true); own.append(a)
	_enter((d["attack"] as Array).size(), true)
	mode = "talk"
	get_tree().create_timer(1.3).timeout.connect(_talk)
func _enter(n: int, lying: bool) -> void:
	var at: Array = d["attack"]
	var fo := Fronts.force(f_foe)
	for i in n:
		var s: Array = at[i % at.size()]
		var c := _make(String(fo["captain"]) if i == 0 and (n >= 4 or not Fronts.wild(f_foe)) else String(fo["men"][(i + hash(f_foe)) % 5]), f_foe, i, "op_man")
		c["op_wild_team"] = c["team"]
		if Fronts.wild(f_foe): c["team"] = "neutral"      # until somebody fires, nobody has fired
		var from: Array = s if lying else d.get("from", s)
		var a = _place(c, Vector2i(int(from[0]), int(from[1])), int(s[2]) if s.size() > 2 else 5)
		a.set_meta("wl_hold", true)
		a.set_meta("op_at", s)
		foe.append(a)
		if not lying:
			a.speed = a.stroll()
			a.walk(map.find_path(a.hex, map.free_hex_near(Vector2i(int(s[0]), int(s[1]))), a, 1))
func _talk() -> void:
	if not is_inside_tree() or map.in_combat or map.player == null or map.player.dead or (mode != "come" and mode != "talk"): return
	mode = "talk"
	Fronts.talk["op_own"] = f_own; Fronts.talk["op_foe"] = f_foe
	G.request.emit("dialogue", {"id": "op_siege" if id != "" else "op_clash"})

func act(what: String, arg := "") -> void:
	## Called by the conversations (G.op_do).
	Fronts.talk["op_own"] = f_own; Fronts.talk["op_foe"] = f_foe
	match what:
		"own", "foe": _talked(what)
		"out": _watch()
		"parley": _parley()
		"raise": _raise(arg)
func _talked(how: String) -> void:
	mode = "fight"
	side = how
	var with: Array = own if how == "own" else foe
	var against: Array = foe if how == "own" else own
	for a in with: if is_instance_valid(a) and not a.dead: a.remove_meta("wl_hold"); a.c["team"] = "neutral"; a.c["ai"] = "guard"; a.aware = true
	for a in against: if is_instance_valid(a) and not a.dead: a.remove_meta("wl_hold"); a.c["team"] = TEAM_FOE; a.c["ai"] = "aggressive"; a.aware = true
	G.state["hostile"][TEAM_FOE] = true
	map.refresh_hostility()
	var l := _alive(against)
	if l.is_empty(): _won(how); return
	if not _alive(with).is_empty() and not with.any(func(a): return is_instance_valid(a) and not a.dead and map.hex_dist(a.hex, map.player.hex) <= 5):
		_join(_alive(with)[0].hex)                       # bent double, along the ditch: one fights where one's own side lies
	l.sort_custom(func(a, b): return map.hex_dist(a.hex, map.player.hex) < map.hex_dist(b.hex, map.player.hex))
	map.combat.start(l[0])
	if not map.combat.active: _won(how)

func _join(h: Vector2i) -> void:
	map.player.teleport(map.free_hex_near(h, 1))
	map.player.home = map.player.hex
	for a in map.actors:
		if is_instance_valid(a) and not a.dead and a != map.player and String(a.c.get("team", "")) == "player": a.teleport(map.free_hex_near(map.player.hex, 1))

func _on_killed(tgt, att) -> void:
	if not is_instance_valid(tgt): return
	if tgt.c.has("op_side"):
		tgt.def.erase("guest"); tgt.def["dyn"] = true      # a body is the map's business
		tgt.c["op_day"] = G.day()
		_forget.call_deferred(String(tgt.id))
		if id != "" and own.has(tgt): Fronts.lost(id)
		elif road != "":
			var b := Fronts.band(road)
			if not b.is_empty():
				b["n"] = int(b["n"]) - 1
				if int(b["n"]) <= 0: Fronts.scattered(road)
	elif road != "" and String(tgt.def.get("band", "")) != "":
		var b := Fronts.band(road)
		if b.is_empty(): return
		b["n"] = int(b["n"]) - 1
		if int(b["n"]) <= 0: Fronts.scattered(road)
	if id != "" and not map.in_combat and mode == "": _on_ended.call_deferred()      # shot from so far away that there was no fight
func _forget(aid: String) -> void: G.state["flags"].erase("dead_" + aid)

func _on_ended() -> void:
	if map.player == null or map.player.dead: return
	if mode == "fight":
		var against: Array = foe if side == "own" else own
		if _standing(against).is_empty(): _won.call_deferred(side)
	elif mode == "talk" or mode == "come":               # somebody has started shooting before anybody could ask
		if _standing(own).is_empty(): _won.call_deferred("foe")
		elif _standing(foe).is_empty(): _won.call_deferred("own")
		else: get_tree().create_timer(1.5).timeout.connect(_talk)
	elif id != "" and mode == "" and f_own != "" and _standing(own).is_empty():
		# the party has done it alone, for nobody
		for a in _alive(own): _off(a)
		own = []
		Fronts.taken(id, "", 0)
		f_own = ""
		_hoist(""); _belongings()
		G.say("Nobody holds %s any more." % Fronts.post_name(id), "info")

func _won(who: String) -> void:
	## It is over, and the player stood on the right side of it.
	if mode == "": return
	mode = ""
	_teams_back()
	var winners := _alive(own if who == "own" else foe)
	var losers: Array = foe if who == "own" else own
	var f_won := f_own if who == "own" else f_foe
	var f_lost := f_foe if who == "own" else f_own
	for a in _alive(losers): _off(a)
	Fronts.talk["op_own"] = f_won; Fronts.talk["op_foe"] = f_lost
	Fronts.talk["op_prize"] = 20 + 12 * losers.size()
	if who == "own": foe = []
	else: own = foe; foe = []
	for a in winners: a.c["team"] = f_won; a.c.erase("ai_state")
	map.refresh_hostility()
	Fronts.standing(f_won, 8 if who == "own" else 10)
	Fronts.standing(f_lost, -6 if who == "own" else -10)
	Fronts.help(f_won, 2)
	G.add_xp(50 + 10 * G.level())
	if id != "":
		if who == "own":
			Fronts.beaten(Fronts.band_at(id), 0)
			Fronts.post(id)["str"] = maxi(1, winners.size())
			_garrison_from(winners)
		else:
			Fronts.taken(id, f_foe, maxi(1, winners.size()))
			f_own = f_foe
			_garrison_from(winners)
			_hoist(f_own); _belongings()
		f_foe = ""
	side = ""
	for a in winners: a.bark(["That's that.", "Count them. And then count us.", "Is anybody hurt? *Apart* from those.", "Water. Has anybody got water?"].pick_random()); break
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_inside_tree() and not map.in_combat and not map.player.dead and not winners.is_empty() and is_instance_valid(winners[0]) and not winners[0].dead: Fronts.talk["op_own"] = f_won; Fronts.talk["op_foe"] = f_lost; G.request.emit("dialogue", {"id": "op_after", "actor": winners[0]}))

func _garrison_from(l: Array) -> void:
	## whoever is left goes to the places of the post; the first one is in charge from now on
	var sp: Array = d.get("spots", [])
	own = l.duplicate()
	for i in l.size():
		var a = l[i]
		a.set_meta("op_spot", i if i < sp.size() else -1)
		a.remove_meta("wl_hold")
		a.c["ai"] = "guard"
		if i == 0 and not Fronts.wild(f_own): a.c["dialogue"] = "op_captain"
		if i >= sp.size(): _off(a); continue
		var h: Vector2i = map.free_hex_near(Vector2i(int(sp[i][0]), int(sp[i][1])))
		a.home = h
		a.speed = a.stroll()
		if a.hex != h: a.walk(map.find_path(a.hex, h, a))

func _watch() -> void:
	## From the ditch. Half an hour, and then one knows who is left.
	_busy = true
	side = ""
	var b := Fronts.band_at(id, "siege") if id != "" else {"n": foe.size(), "f": f_foe}
	var n_own := _alive(own).size()
	var n_foe := _alive(foe).size()
	var won: bool
	if id != "":
		b["n"] = n_foe
		won = Fronts.decide(b)
	else: won = float(n_foe) * randf_range(.7, 1.3) > float(n_own) * randf_range(.7, 1.3)
	mode = ""
	var w: Array = _alive(foe if won else own)
	var l: Array = _alive(own if won else foe)
	var keep := mini(w.size(), Fronts.strength(id)) if id != "" else maxi(1, w.size() - 1 - randi() % 2)
	for a in l: _fell(a)
	for i in range(w.size() - 1, maxi(0, keep) - 1, -1): _fell(w[i])
	w = _alive(w)
	for a in w:
		a.c["hp"] = maxi(1, int(Rules.max_hp(a.c) * randf_range(.3, .9)))
		if a.has_method("refresh_bar"): a.refresh_bar()
		if won: a.c["team"] = f_foe if not Fronts.wild(f_foe) else String(a.c.get("op_wild_team", "raiders"))
	G.pass_time(35)
	if id != "":
		if won:
			f_own = f_foe
			_garrison_from(w); _hoist(f_own); _belongings()
		else: _garrison_from(w)
	else: own = w
	foe = []
	f_foe = ""
	map.refresh_hostility()
	_busy = false
	Fronts.talk["op_won"] = won
	G.request.emit("dialogue", {"id": "op_watched"})
func _fell(a) -> void:
	## dead, without anybody having killed them in front of the player
	a.c["hp"] = 0
	a.def.erase("guest"); a.def["dyn"] = true
	a.c["op_day"] = G.day(); a.c["defeated"] = true
	a.die()
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
func _parley() -> void:
	mode = ""
	for a in _alive(foe): _walk_off(a)
	Fronts.standing(f_own, 5)
	Fronts.standing(f_foe, 3)
	G.add_xp(70 + 12 * G.level())
	G.karma_add(4)
	if id != "":
		var b := Fronts.band_at(id)
		Fronts.store()["bands"].erase(b)
		Fronts.help(f_own, 1)
		Fronts.news(id, "They stood before %s with their guns up, and then somebody walked out between them and *talked*. Nobody died. People keep asking what was said." % Fronts.post_name(id))
	else: for a in _alive(own): _walk_off(a)
	foe = []
	f_foe = ""
func _walk_off(a) -> void:
	a.set_meta("wl_hold", true)
	a.speed = a.stroll()
	var to: Array = d.get("from", [1, 1])
	a.walk(map.find_path(a.hex, map.free_hex_near(Vector2i(int(to[0]), int(to[1]))), a, 2))
	get_tree().create_timer(10.0).timeout.connect(func(): if is_instance_valid(a) and not a.dead: _off(a))
func _raise(f: String) -> void:
	## an empty post, a pole and a rope: the player has decided who shall have it
	if f_own != "" or not Fronts.force(f).has("captain") or Fronts.wild(f): return
	G.pass_time(240)
	Fronts.taken(id, f, 2)
	Fronts.standing(f, 12)
	for r in Fronts.rivals(id): if r != f: Fronts.standing(r, -3)
	Fronts.help(f, 2)
	f_own = f
	_hoist(f); _belongings()
	var from: Array = d.get("from", [1, 1])
	_garrison()
	for a in own:
		var h: Vector2i = a.hex
		a.teleport(map.free_hex_near(Vector2i(int(from[0]), int(from[1]))))
		a.speed = a.stroll()
		a.walk(map.find_path(a.hex, h, a))
func _off(a) -> void:
	if not is_instance_valid(a): return
	if map.occ.get(a.hex) == a: map.occ.erase(a.hex)
	map.actors.erase(a)
	if map.hover_actor == a: map.hover_actor = null
	a.queue_free()
