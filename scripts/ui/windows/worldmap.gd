extends Control
## Strategic world map: free travel in a straight line, discovery of places near the route, random encounters,
## camping. Rules live in scripts/systems/travel.gd. Opened by G.world_map() (map exits with to: "world").
##
## Functions meant for scripts and tests: travel_to(world_pos, loc_id), stop_travel(), is_travelling(), at_location(),
## enter_location(), rest_now(), show_encounter(enc_id, spotted), choose(index), look_around(); `encounters_enabled`.
## State it adds to G.state["world"]: "away" (true while the party is out in the open, away from the map it left).

const Travel = preload("res://scripts/systems/travel.gd")
const MAPGEN := "res://scripts/systems/mapgen.gd"
const Sites = preload("res://scripts/systems/sites.gd")      # A16: every location opens a map
const Shore = preload("res://scripts/systems/shore.gd")      # a click on the sea leads to the beach
const LOOK_TEXT := "LOOK AROUND HERE"
const Fronts = preload("res://scripts/systems/fronts.gd")      # the ten posts between the factions, and whoever marches to one
const Caravans = preload("res://scripts/systems/caravans.gd")      # travelling traders: carts on the map, meetings on the road, walking with a cart
const TIME_RATE := 180.0          # game minutes per real second while travelling
const TIME_CHUNK := 30            # minutes handed to G.pass_time in one go
const GRACE_KM := 12.0            # no new encounter this soon after the last one
const INK := Color(0.50, 0.96, 0.46)          # phosphor green on the dark relief
const PAPER := Color(0.03, 0.045, 0.03)
const ROUTE := Color(1.0, 0.42, 0.14)
const GRID_KM := 20.0             # squares of the survey grid, every fifth line is a strong one
const TYPE_COL := {"settlement": Color(0.50, 0.96, 0.46), "town": Color(0.50, 0.96, 0.46), "camp": Color(1.0, 0.48, 0.30),
	"ruin": Color(0.80, 0.78, 0.70), "dungeon": Color(1.0, 0.42, 0.50), "bunker": Color(0.50, 0.86, 0.96), "park": Color(0.95, 0.60, 0.95),
	"landmark": Color(1.0, 0.84, 0.36), "facility": Color(0.50, 0.86, 0.96), "cave": Color(0.88, 0.70, 0.50)}
const KIND_HEAD := {"hostile": "HOSTILE ENCOUNTER", "neutral": "ENCOUNTER ON THE ROAD", "merchant": "TRADERS ON THE ROAD", "event": "ON THE ROAD", "caravan": "CARAVAN ON THE ROAD"}

var encounters_enabled := true
var _gs
var _world: Dictionary
var _tex: Texture2D
var _img: Image
var _mapc: Control
var _zoom := 1.5
var _off := Vector2.ZERO
var _follow := true
var _placed := false
var _pos := Vector2.ZERO
var _target := Vector2.ZERO
var _target_loc := ""
var _way: Array = []                    # the corners still to come before _target, when the sea lies between (Travel.route)
var _travelling := false
var _to_beach := false                # the click was on the sea: on arrival one walks straight down to the water
var _sel := ""
var _hover := ""
var _origin_name := ""
var _can_return := false
var _leaving := false
var _min_acc := 0.0
var _stretch := 0.0
var _grace := GRACE_KM
var _trip_km := 0.0
var _trip_min := 0.0
var _dry_said := false
var _t := 0.0
var _rest_hours := 4
var _down := false
var _dragging := false
var _pan := false
var _press := Vector2.ZERO
var _mouse := Vector2(-1, -1)      # over the map, (-1, -1) when it is not
var _trail := PackedVector2Array()
var _card: Control = null
var _card_buttons: Array = []
var _enc: Dictionary = {}
var _look := ""                   # opened from the journal to look at this place: nobody walks, camps or eats
var _back: Array = []             # window and argument its button leads back to
var _escort := ""                 # id of the trader whose cart the party is walking beside
var _log: Array = []
var _time_lbl: Label
var _where_lbl: Label
var _state_lbl: Label
var _info: RichTextLabel
var _log_rt: RichTextLabel
var _btn_enter: Button
var _btn_stop: Button
var _btn_rest: Button
var _rest_lbl: Label
var _btn_eat: Button
var _btn_drink: Button
var _btn_look: Button
var _btn_return: Button

# ---------------------------------------------------------------- opening
func open(gs, arg) -> void:
	_gs = gs
	if arg is Dictionary and String(arg.get("show", "")) != "":
		_look = String(arg["show"])
		_back = arg.get("back", [])
	_world = G.state["world"]
	for kv in [["known", {}], ["visited", {}], ["vehicle", ""], ["fuel", 0.0], ["x", 0.0], ["y", 0.0]]:
		if not _world.has(kv[0]): _world[kv[0]] = kv[1]
	_tex = DB.tex("ui/worldmap.webp")
	_img = Travel.zone_image()
	G.Drift.apply(float(G.state["time"]))        # a town that swims may have left since this was open
	for id in DB.locations:                      # places everybody knows
		if DB.locations[id] is Dictionary and DB.locations[id].get("known", false): _world["known"][id] = true
	var cur := String(G.state.get("map", ""))
	for id in G.state["maps"].keys():            # wilderness maps of earlier encounters are not kept
		if (String(id).begins_with("wild_") or String(id).begins_with("enc_")) and id != cur: G.state["maps"].erase(id)
	var m = gs.get("map") if gs != null else null
	var away: bool = _world.get("away", false)
	if not away and cur != "":                   # opened from inside a location: stand on it
		var here := ""
		var hd := INF
		var wp := Vector2(float(_world["x"]), float(_world["y"]))
		for id in DB.locations:
			var loc = DB.locations[id]
			if loc is Dictionary and String(loc.get("map", "")) == cur and loc.has("x"):
				var d := wp.distance_to(Travel.loc_pos(loc))
				if d < hd:
					hd = d; here = id
		if here == "": here = Sites.loc_of(cur)      # A16: a generated place (surface or a level below it)
		if here != "" and not DB.locations[here].has("x"): here = ""
		if here != "":
			_world["x"] = float(DB.locations[here]["x"]); _world["y"] = float(DB.locations[here]["y"])
			_world["known"][here] = true; _world["visited"][here] = true
			_sel = here
	if float(_world["x"]) == 0.0 and float(_world["y"]) == 0.0:       # never placed (test harness, old save): the start of the game
		var st = DB.read_json("res://data/start.json", {})
		var sw = st.get("world", [455, 540]) if st is Dictionary else [455, 540]
		_world["x"] = float(sw[0]); _world["y"] = float(sw[1])
	_pos = Travel.clamp_to_map(Vector2(float(_world["x"]), float(_world["y"])))
	_can_return = not away and m != null and m.get("player") != null
	if m != null: _origin_name = String(m.def.get("name", cur))
	if _look != "": _sel = _look
	_build()
	Audio.music("worldmap")
	G.logged.connect(_on_log)
	G.changed.connect(_refresh)
	Caravans.tick()
	Fronts.tick()
	_refresh()
	if _look == "" and Caravans.escort_id() != "":
		var cvx = m.ext.get("caravans") if (m != null and m.get("ext") is Dictionary) else null
		if cvx == null or not cvx.unfinished(): call_deferred("_escort_go")      # an ambush still being fought: go back in, or walk away and leave them

func on_close() -> void:
	if _look != "":
		if _gs != null and is_instance_valid(_gs) and _gs.get("map") != null: Audio.music(String(_gs.map.def.get("music", "wasteland")))
		return
	_flush_time()
	_world["x"] = _pos.x; _world["y"] = _pos.y
	if _can_return and not _leaving and _gs != null and is_instance_valid(_gs) and _gs.get("map") != null:
		Audio.music(String(_gs.map.def.get("music", "wasteland")))       # back on the local map
	if _leaving or _can_return:
		_world.erase("away")
	elif _world.get("away", false) and _gs != null and is_instance_valid(_gs) and _gs.get("map") != null:
		# another window (a text, a dialogue) took over while the party is out in the open:
		# come back to the world map when it closes instead of dropping the player onto the map left behind
		Travel.reopen_later(_gs)

func _build() -> void:
	theme = UI.theme
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var fr := UI.frame(20)
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	add_child(fr)
	var h := UI.hbox(14)
	fr.add_child(h)
	var mp := UI.inset(6)
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(mp)
	_mapc = Control.new()
	_mapc.clip_contents = true
	_mapc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mapc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mapc.mouse_filter = Control.MOUSE_FILTER_STOP
	_mapc.draw.connect(_draw_map)
	_mapc.gui_input.connect(_map_input)
	_mapc.resized.connect(_on_resized)
	_mapc.mouse_exited.connect(func():
		_hover = ""
		_mouse = Vector2(-1, -1))
	mp.add_child(_mapc)
	var side := UI.screen(14)
	side.custom_minimum_size = Vector2(400, 0)
	h.add_child(side)
	var v := UI.vbox(5)
	side.add_child(v)
	v.add_child(UI.title("WORLD MAP", 26))
	_time_lbl = UI.label("", 26, UI.GREEN, "crt")
	v.add_child(_time_lbl)
	_where_lbl = _wrap(UI.label("", 17, UI.GREEN, "cond"))
	v.add_child(_where_lbl)
	_state_lbl = _wrap(UI.label("", 14, UI.GREEN_DIM))
	v.add_child(_state_lbl)
	v.add_child(HSeparator.new())
	_info = UI.rich("", 16, true)
	v.add_child(UI.scroll(_info))
	v.add_child(HSeparator.new())
	_btn_enter = UI.button("ENTER LOCATION", enter_location)
	v.add_child(_btn_enter)
	_btn_stop = UI.button("STOP  (ESC)", stop_travel)
	v.add_child(_btn_stop)
	var rr := UI.hbox(6)
	rr.add_child(UI.button("-", func(): _set_rest(_rest_hours - 1), 38, "Fewer hours"))
	_rest_lbl = UI.label("4 H", 19, UI.GREEN, "condb")
	_rest_lbl.custom_minimum_size.x = 44
	_rest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rr.add_child(_rest_lbl)
	rr.add_child(UI.button("+", func(): _set_rest(_rest_hours + 1), 38, "More hours"))
	_btn_rest = UI.button("REST / CAMP", rest_now, 0, "Rest for the chosen number of hours. Sleep heals and cures fatigue, but hunger and thirst go on, and a camp in the open can be found.")
	_btn_rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.add_child(_btn_rest)
	v.add_child(rr)
	var er := UI.hbox(6)
	_btn_eat = UI.button("EAT", func(): _use_ration("food"))
	_btn_eat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	er.add_child(_btn_eat)
	_btn_drink = UI.button("DRINK", func(): _use_ration("drink"))
	_btn_drink.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	er.add_child(_btn_drink)
	v.add_child(er)
	_btn_look = UI.button(LOOK_TEXT, look_around, 0, "Leave the road and walk the country around you (you can rest, sort your pack and save there).")
	v.add_child(_btn_look)
	_btn_return = UI.button("RETURN", return_to_map)
	v.add_child(_btn_return)
	v.add_child(HSeparator.new())
	_log_rt = UI.rich("", 14, false)
	_log_rt.custom_minimum_size = Vector2(0, 118)
	_log_rt.scroll_following = true
	v.add_child(_log_rt)

func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 100
	return l

# ---------------------------------------------------------------- queries
func is_travelling() -> bool: return _travelling
func party_pos() -> Vector2: return _pos
func card_open() -> bool: return _card != null

func at_location() -> String:
	return Travel.location_at(_pos, DB.locations, _world["known"])

func _region_id() -> String:
	return Travel.region_at(_pos, DB.regions)

func _terrain() -> String:
	if Travel.is_water(_img, _pos): return "water"
	var rid := _region_id()
	var reg: Dictionary = DB.regions.get(rid, {})
	var own := Travel.own_biome(_pos, reg)
	return Travel.terrain_of(rid, reg) if own == "" else Travel.terrain_of("", {"biome": own})

func _has_mapgen() -> bool:
	return ResourceLoader.exists(MAPGEN)

func _truthy(v) -> bool:
	if v is bool: return v
	if v is int or v is float: return v != 0
	return v != null

func _w2s(p: Vector2) -> Vector2: return _off + p * _zoom
func _s2w(p: Vector2) -> Vector2: return (p - _off) / _zoom

func _say(text: String, kind := "info") -> void:
	G.say(text, kind)

func _on_log(text: String, kind: String) -> void:
	_log.append([text, kind])
	if _log.size() > 40: _log.pop_front()
	if _log_rt == null: return
	var s := ""
	for e in _log:
		s += UI.col(String(e[0]).replace("[", "("), UI.KIND_COLOR.get(e[1], UI.GREEN)) + "\n"
	_log_rt.text = s.strip_edges()

# ---------------------------------------------------------------- side panel
func _refresh() -> void:
	if _time_lbl == null or not is_inside_tree(): return
	var c: Dictionary = G.player
	_time_lbl.text = _clock_text()
	var rid := _region_id()
	var terrain := _terrain()
	var kmh := Travel.speed_kmh(c, terrain, _world, DB.vehicles, rid)
	var rname := String(DB.regions.get(rid, {}).get("name", "Unmapped country"))
	_where_lbl.text = "%s, %s" % [rname, Travel.TERRAIN_NAME.get(terrain, terrain)]
	var veh := Travel.vehicle_of(_world, DB.vehicles)
	var mode := "On foot"
	if not veh.is_empty():
		mode = "%s, fuel %.1f l" % [veh.get("name", "Vehicle"), float(_world.get("fuel", 0.0))]
		if kmh <= Travel.walk_kmh(c, terrain, float(veh.get("cargo", 0.0))) + 0.01: mode += " (on foot here)"
	_state_lbl.text = "%s, %.1f km/h. Sight %d km.\nHealth %d/%d  Hunger %d%%  Thirst %d%%  Fatigue %d%%" % [mode, kmh, int(Travel.sight_km(c, G.night())),
		int(c.get("hp", 0)), Rules.max_hp(c), int(c.get("hunger", 0)), int(c.get("thirst", 0)), int(c.get("fatigue", 0))]
	_info.text = _info_text()
	var at := at_location()
	_btn_stop.visible = _travelling
	_btn_enter.visible = not _travelling
	_btn_enter.disabled = at == ""
	_btn_enter.text = ("ENTER %s" % String(DB.locations[at].get("name", at)).to_upper()) if at != "" else "ENTER LOCATION"
	_btn_enter.tooltip_text = "" if at != "" else "Walk to a place on the map first."
	_btn_rest.disabled = _travelling
	_rest_lbl.text = "%d H" % _rest_hours
	_ration_button(_btn_eat, "food", "EAT")
	_ration_button(_btn_drink, "drink", "DRINK")
	_btn_look.visible = _has_mapgen() and not _can_return
	_btn_look.text = LOOK_TEXT if _travelling or Shore.near(_pos).is_empty() else "WALK THE BEACH"
	_btn_look.disabled = _travelling or (at != "" and (String(DB.locations[at].get("map", "")) != "" or Sites.can_enter(at)))
	_btn_return.visible = _can_return
	_btn_return.text = "RETURN TO %s" % _origin_name.to_upper()
	if _look != "":
		for b in [_btn_enter, _btn_stop, _btn_rest.get_parent(), _btn_eat.get_parent(), _btn_look]: b.visible = false
		_btn_return.visible = true
		_btn_return.text = "BACK TO THE JOURNAL" if not _back.is_empty() else "BACK"

func _clock_text() -> String:
	var t := int(G.state["time"]) + int(_min_acc)
	return "Day %d, %02d:%02d" % [t / 1440 + 1, (t / 60) % 24, t % 60]

func _pips(n: int) -> String:
	n = clampi(n, 0, 5)
	return "[%s%s] %d/5" % ["#".repeat(n), "-".repeat(5 - n), n]

func _info_text() -> String:
	var at := at_location()
	var id := _sel if _sel != "" else at
	var s := ""
	if id != "" and DB.locations.has(id) and _world["known"].has(id):
		var loc: Dictionary = DB.locations[id]
		s += "[font_size=23]%s[/font_size]\n" % UI.col(String(loc.get("name", id)).to_upper(), UI.AMBER)
		var rname := String(DB.regions.get(loc.get("region", ""), {}).get("name", ""))
		s += UI.col(String(loc.get("type", "place")).capitalize() + ((", " + rname) if rname != "" else ""), UI.GREEN_DIM) + "\n"
		var dg := int(loc.get("danger", loc.get("tier", 0)))
		if dg > 0: s += "Danger   %s\n" % UI.col(_pips(dg), UI.RED if dg >= 4 else (UI.AMBER if dg >= 2 else UI.GREEN))
		var fac := String(loc.get("faction", ""))
		if fac != "": s += "Faction  %s\n" % String(DB.factions.get(fac, {}).get("name", fac.capitalize().replace("_", " ")))
		if id == at:
			s += UI.col("You are here.", UI.GREEN) + "\n"
		else:
			var d := Travel.km(_pos, Travel.loc_pos(loc))
			var rid := _region_id()
			var kmh := Travel.speed_kmh(G.player, _terrain(), _world, DB.vehicles, rid)
			s += "Distance %d km, about %s\n" % [int(round(d)), Travel.fmt_hours(Travel.travel_minutes(d, kmh))]
		if not _world["visited"].has(id): s += UI.col("Not visited yet.", UI.GREEN_DIM) + "\n"
		s += _a28_info(id)      # A28: the quest that wants something here
		var cvt: String = Caravans.town_text(id)
		if cvt != "": s += UI.col(cvt, UI.GREEN) + "\n"
		if Fronts.is_post(id): s += UI.col(Fronts.town_text(id), UI.AMBER) + "\n"
		s += "\n" + G.fmt(String(loc.get("desc", "")))
		if String(loc.get("map", "")) == "" and not Sites.can_enter(id):
			s += "\n\n" + UI.col("There is no way into this place.", UI.AMBER)
	else:
		var rid := _region_id()
		var reg: Dictionary = DB.regions.get(rid, {})
		if not reg.is_empty():
			s += "[font_size=23]%s[/font_size]\n" % UI.col(String(reg.get("name", rid)).to_upper(), UI.AMBER)
			if int(reg.get("danger", 0)) > 0: s += "Danger   %s\n" % _pips(int(reg.get("danger", 0)))
			if String(reg.get("desc", "")) != "": s += "\n" + G.fmt(String(reg["desc"])) + "\n"
		else:
			s += UI.col("Open country.", UI.GREEN_DIM) + "\n"
		if _travelling:
			var left := _to_go()
			s += "\n" + UI.col("On the move. %d km to go." % int(round(left)), UI.GREEN)
	return s.strip_edges()

func _set_rest(h: int) -> void:
	_rest_hours = clampi(h, 1, 12)
	_rest_lbl.text = "%d H" % _rest_hours

# ---------------------------------------------------------------- rations
func _ration(kind: String):
	var key := "food" if kind == "food" else "water"
	var best = null
	var best_s := -INF
	for it in G.player.get("inv", []):
		var d: Dictionary = DB.item(it["id"])
		if d.get("type", "") != kind: continue
		var u: Dictionary = d.get("use", {})
		if kind == "drink": u = G.Mut.drink_use(G.player, String(it["id"]), u)      # Sump Gut prefers the dirty bottle
		if float(u.get(key, 0)) <= 0.0: continue
		var sc := float(u.get(key, 0)) - float(u.get("rad", 0)) * 2.0 - (40.0 if u.has("status") else 0.0)
		if sc > best_s:
			best_s = sc; best = it
	return best

func _ration_button(b: Button, kind: String, word: String) -> void:
	var n := 0
	var key := "food" if kind == "food" else "water"
	for it in G.player.get("inv", []):
		var d: Dictionary = DB.item(it["id"])
		if d.get("type", "") == kind and float(d.get("use", {}).get(key, 0)) > 0.0: n += int(it.get("n", 1))
	var it = _ration(kind)
	b.text = "%s (%d)" % [word, n]
	b.disabled = it == null or _travelling
	b.tooltip_text = ("Use: %s" % DB.item_name(it)) if it != null else "Nothing suitable in your pack."

func _use_ration(kind: String) -> void:
	if _look != "": return
	var it = _ration(kind)
	if it == null or _card != null: return
	var nm := DB.item_name(it)
	if G.use_item(G.player, it): _say("You %s: %s." % ["eat" if kind == "food" else "drink", nm])

# ---------------------------------------------------------------- travelling
func travel_to(wp: Vector2, loc_id := "") -> bool:
	if _look != "": return false
	if _card != null or int(G.player.get("hp", 1)) <= 0: return false
	if _escort != "": _escort_drop()
	var dest := Travel.clamp_to_map(wp)
	if loc_id == "":
		loc_id = Travel.location_at(dest, DB.locations, _world["known"], 7.0)
	if loc_id != "" and DB.locations.has(loc_id):
		dest = Travel.loc_pos(DB.locations[loc_id])
		_sel = loc_id
	else:
		loc_id = ""
		_sel = ""
	_to_beach = false
	var way: Array = []
	if not Travel.vehicle_of(_world, DB.vehicles).get("water", false):
		var wet := Travel.zone_at(dest) == "sea"
		var clipped := Travel.clip_to_land(_img, _pos, dest)
		if clipped.distance_to(dest) > 1.0 and not wet: way = Travel.route(_img, _pos, dest)
		if way.size() > 1:
			way.pop_back()
			_say("The sea lies in the way. You go round it, %d km in all." % int(round(Travel.length(_pos, way + [dest]))), "dim")
		elif clipped.distance_to(dest) > 1.0:
			dest = clipped; loc_id = ""
			_to_beach = wet and not Shore.near(dest).is_empty()
			_say("You make for the sea." if _to_beach else "The sea lies in the way. You can go no further than the shore.", "dim")
			if _to_beach and dest.distance_to(_pos) < 0.5:      # one is standing there already
				walk_beach()
				return true
	if dest.distance_to(_pos) < 0.5:
		_refresh()
		return false
	_target = dest
	_target_loc = loc_id
	_way = way
	_travelling = true
	_follow = true
	_trip_km = 0.0
	_trip_min = 0.0
	_refresh()
	return true

func _to_go() -> float: return Travel.length(_pos, _way + [_target])

func stop_travel() -> void:
	if not _travelling: return
	if _escort != "": _escort_drop()
	_travelling = false
	_flush_time()
	_world["x"] = _pos.x; _world["y"] = _pos.y
	if _trip_km > 0.5: _say("You halt after %d km (%s)." % [int(round(_trip_km)), Travel.fmt_hours(_trip_min)], "dim")
	_refresh()

func _flush_time() -> void:
	var whole := int(_min_acc)
	if whole > 0:
		_min_acc -= whole
		G.pass_time(whole)
		Caravans.tick()
		Fronts.tick()

func _process(dt: float) -> void:
	_t += dt
	if _travelling and _card == null: _advance(dt)
	if _follow and _mapc != null and _placed:
		var want := _mapc.size * 0.5 - _pos * _zoom
		_off = _off.lerp(want, clampf(dt * 5.0, 0.0, 1.0)) if _travelling else _off
		_clamp_off()
	if _mapc != null: _mapc.queue_redraw()

func _advance(dt: float) -> void:
	var c: Dictionary = G.player
	if int(c.get("hp", 1)) <= 0:
		_travelling = false
		return
	var rid := _region_id()
	var terrain := _terrain()
	var kmh := Travel.speed_kmh(c, terrain, _world, DB.vehicles, rid)
	if _escort != "": kmh = minf(kmh, float(Caravans.cfg("speed_kmh", 3.2)))      # the cart sets the pace
	var dist := kmh * dt * TIME_RATE / 60.0
	var goal: Vector2 = _target if _way.is_empty() else _way[0]
	var to := goal - _pos
	var left := to.length() / Travel.PX_PER_KM
	var arrive := dist >= left
	if arrive: dist = left
	var res := Travel.advance(_world, c, terrain, dist, DB.vehicles, rid)
	if _escort != "": res["minutes"] = maxf(float(res["minutes"]), Travel.travel_minutes(dist, float(Caravans.cfg("speed_kmh", 3.2))))      # the hours are the cart's hours
	if res["dry"] and not _dry_said:
		_dry_said = true
		_say("The tank is dry. You go on on foot.", "bad")
	var np: Vector2 = goal if arrive else _pos + to.normalized() * dist * Travel.PX_PER_KM
	var found := Travel.discover_along(_pos, np, DB.locations, _world["known"], Travel.sight_km(c, G.night()), _world.get("heard", {}))
	for q in Travel.signs_along(_pos, np, DB.locations, _world["known"]):      # a hidden place gives itself away once, from afar
		if found.has(q[0]) or G.flag("sign_" + String(q[0])): continue
		G.set_flag("sign_" + String(q[0]))
		_say(String(DB.locations[q[0]]["sign"]).replace("{way}", String(q[1])), "quest")
	_pos = np
	_world["x"] = _pos.x; _world["y"] = _pos.y
	if _can_return or not _world.get("away", false):
		_can_return = false
		_world["away"] = true
		_abandon_map()
	if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_pos) > 3.0:
		_trail.append(_pos)
		if _trail.size() > 600: _trail.remove_at(0)
	_min_acc += float(res["minutes"])
	_trip_km += dist
	_trip_min += float(res["minutes"])
	_stretch += dist
	_grace = maxf(0.0, _grace - dist)
	for id in found: G.discover(id)
	if _min_acc >= TIME_CHUNK: _flush_time()
	else: _time_lbl.text = _clock_text()
	if int(c.get("hp", 1)) <= 0:
		_travelling = false
		return
	if arrive and not _way.is_empty():
		_way.pop_front()                           # round this corner, on to the next
		arrive = false
	if arrive:
		_arrive()
		return
	if _escort != "":
		_stretch = 0.0                             # raiders think twice about a guarded cart; what comes is the one ambush, if any
		if encounters_enabled and Caravans.escort_ambush_due(_to_go()): show_caravan(_escort, "ambush")
		return
	if _stretch >= Travel.STEP_KM:
		_stretch -= Travel.STEP_KM
		_roll_encounter()
	if _card == null and encounters_enabled: _hail_caravans()
	if _card == null and encounters_enabled: _hail_bands()

func _abandon_map() -> void:
	## The map the party walked away from stays loaded under this window until another one is entered, but it is
	## no longer where they are: its weather (rain sounds, radiation storms) must not act on the journey.
	var m = _gs.get("map") if _gs != null and is_instance_valid(_gs) else null
	if m != null and is_instance_valid(m) and m.has_method("_on_time") and G.time_passed.is_connected(m._on_time):
		G.time_passed.disconnect(m._on_time)
	if m != null and is_instance_valid(m) and m.get("ext") is Dictionary and m.ext.has("caravans"): m.ext["caravans"].party_left()

func _arrive() -> void:
	_travelling = false
	_flush_time()
	var at := at_location()
	if _escort != "":
		var cv := _escort
		_escort = ""
		if at != "" and at == String(Caravans.escort().get("to", "")):
			_sel = at
			_say("The cart rolls into %s after %d km (%s)." % [DB.locations[at].get("name", at), int(round(_trip_km)), Travel.fmt_hours(_trip_min)], "good")
			Caravans.escort_done()
			_refresh()
			return
		Caravans.escort_leave()
		_say("The road ends for you here. %s's cart goes on alone." % Caravans.name_of(cv), "dim")
	if at != "":
		_sel = at
		_say("You reach %s after %d km (%s)." % [DB.locations[at].get("name", at), int(round(_trip_km)), Travel.fmt_hours(_trip_min)], "good")
	elif _target_loc != "" and DB.locations.get(_target_loc, {}).has("moorings"):      # it has cast off while you were on your way
		_sel = _target_loc
		_say("You reach the place after %d km (%s). A ring of flattened reed, mooring posts with the bark rubbed off them, and water. %s has moved on." % [int(round(_trip_km)), Travel.fmt_hours(_trip_min), DB.locations[_target_loc].get("name", "")], "dim")
	else:
		_say("You stop after %d km (%s)." % [int(round(_trip_km)), Travel.fmt_hours(_trip_min)], "dim")
		if _to_beach and walk_beach(): return
	_refresh()

# ---------------------------------------------------------------- travelling traders
func escorting() -> String: return _escort

func _escort_go() -> void:
	## the party falls in beside a cart (or goes on with it after a fight): on to the trader's next stop
	var e: Dictionary = Caravans.escort()
	var id := String(e.get("id", ""))
	var to := String(e.get("to", ""))
	if id == "" or _card != null: return
	if not Caravans.alive(id) or not DB.locations.has(to) or not DB.locations[to].has("x"):
		Caravans.escort_leave()
		return
	G.discover(to)
	_escort = ""
	var left := Travel.km(_pos, Travel.loc_pos(DB.locations[to]))
	_say("You fall in beside %s's cart. %s lies %d km down the road, and the cart sets the pace. Stop, and it rolls on without you." % [Caravans.name_of(id), DB.locations[to].get("name", to), int(round(left))], "info")
	if travel_to(Travel.loc_pos(DB.locations[to]), to):
		_escort = id
	elif at_location() == to:
		_escort = id
		_arrive()
	else:
		Caravans.escort_leave()
	_refresh()

func _escort_drop() -> void:
	## the party stops or turns away: the cart goes on alone, nobody owes anybody anything
	var id := _escort
	_escort = ""
	Caravans.escort_leave()
	_say("You let %s's cart roll on without you." % Caravans.name_of(id), "dim")

func _hail_caravans() -> void:
	## a trader on the road within hailing distance: a card, once on each leg of the round
	for id in Caravans.near(_pos, float(Caravans.cfg("meet_km", 5.0))):
		var s: Dictionary = Caravans.state(id)
		if int(s.get("hail", -1)) == int(s.get("trip", 0)): continue
		s["hail"] = int(s.get("trip", 0))
		show_caravan(id, "raid" if s.get("raid", false) else "meet")
		return

func show_caravan(id: String, mode := "meet") -> void:
	## the card for a meeting with a travelling trader. mode: "meet" | "raid" (found under attack) | "ambush" (while walking with the cart)
	var s: Dictionary = Caravans.state(id)
	if s.is_empty() or not Caravans.active(s): return
	_flush_time()
	Caravans.meet(id)
	var nm: String = Caravans.name_of(id)
	var nxt: String = Caravans.loc_name(Caravans.next_stop(id))
	var rid := _region_id()
	var danger := clampi(int(DB.regions.get(rid, {}).get("danger", 2)), 1, 5)
	var actors: Array = [[String(Caravans.defs()[id]["actor"]), 1]]
	var per := {}
	for g in Caravans.guards(id): per[String(g.get("tpl", ""))] = int(per.get(String(g.get("tpl", "")), 0)) + 1
	for tpl in per: actors.append([tpl, int(per[tpl])])
	var raiders: Array = []
	if mode != "meet":
		raiders = Travel.roll_group({"actors": Caravans.cfg("raiders_hard" if danger >= 3 else "raiders", [])})
		actors.append_array(raiders)
	var text := ""
	match mode:
		"raid": text = "Shots ahead, flat and close together. Round the bend a handcart stands slewed across the road with its guards down behind the wheels, and raiders working along the ditch towards it. %s is somewhere under the cart, reloading." % nm
		"ambush": text = "Figures rise out of the ditch on both sides of the road. %s drops the shafts and goes for a weapon; the guards are already shouting. Whoever they are, they were waiting for this cart." % nm
		_: text = "A handcart with iron tyres comes down the road, its guards walking wide of it and watching you from a long way off. %s: %s. Bound for %s." % [nm, String(Caravans.defs()[id].get("wares", "goods")), nxt]
	_enc = {"id": "cv_" + id, "kind": "caravan", "cv": id, "cv_mode": mode, "title": ("%s's caravan" % nm) if mode == "meet" else ("Ambush" if mode == "ambush" else "%s's caravan under attack" % nm),
		"text": text, "danger": danger if mode != "meet" else 1, "actors": actors, "raiders": raiders, "spotted": false,
		"head": "CARAVAN ON THE ROAD" if mode == "meet" else ("AMBUSH" if mode == "ambush" else "CARAVAN UNDER ATTACK"), "alarm": mode != "meet"}
	_grace = GRACE_KM
	Audio.sfx("ui_open")
	_build_card()

func _caravan_opts() -> Array:
	var id := String(_enc.get("cv", ""))
	var opts: Array = []
	match String(_enc.get("cv_mode", "meet")):
		"raid":
			opts.append(["HELP THEM", _cv_enter.bind("raid"), "Join the guards against the raiders. A trader does not forget who came when it counted."])
			opts.append(["KEEP YOUR DISTANCE", _cv_pass_raid, "Not your cart, not your fight. Whatever happens to it happens without you."])
		"ambush":
			opts.append(["STAND WITH THE CARAVAN", _cv_enter.bind("ambush"), "Fight beside the guards. The trader pays more for a road that came to shooting."])
			opts.append(["RUN AND LEAVE THEM TO IT", _cv_run, "You get away. The cart does not, and the trader will remember who was paid to walk beside it."])
		_:
			if Caravans.can_trade(id): opts.append(["APPROACH AND TRADE", _cv_enter.bind("trade"), "They make camp by the road and unroll the goods."])
			if Caravans.can_escort(id):
				opts.append(["WALK WITH THE CART TO %s  (%d tokens)" % [Caravans.loc_name(Caravans.next_stop(id)).to_upper(), Caravans.pay_for(id)], _cv_escort,
					"%d km at the cart's pace. Paid on arrival, half as much again if it comes to shooting." % int(round(Travel.km(_pos, Travel.loc_pos(DB.locations.get(Caravans.next_stop(id), {})))))])
			opts.append(["MOVE ON", _enc_pass, ""])
	return opts

func _cv_enter(mode: String) -> void:
	## a wilderness map with the caravan on it: the generator makes room for its people, the caravan's own characters take the places
	var id := String(_enc.get("cv", ""))
	var tm: String = Caravans.team(id)
	var actors: Array = []
	for a in _enc.get("actors", []):
		if (_enc.get("raiders", []) as Array).has(a): actors.append(a)
		else: actors.append([a[0], a[1], tm])
	var enc := {"id": "cv_" + id, "kind": "merchant" if mode == "trade" else "hostile", "title": "%s's caravan" % Caravans.name_of(id), "text": "", "region": [_region_id()], "weight": 1,
		"danger": int(_enc.get("danger", 1)), "actors": actors}
	var mid := _wild_map(enc)
	if mid == "":
		if mode == "trade": _resolve("They would gladly trade, but bartering on the road needs the encounter map. (Wilderness maps are not available in this build.)", "dim", 10)
		else: _cv_pass_raid()
		return
	var def: Dictionary = G.state["maps"][mid]["def"]
	var spots: Array = []
	var keep: Array = []
	for ad in def.get("actors", []):
		if String(ad.get("team", "")) == tm: spots.append([int(ad["x"]), int(ad["y"])])
		else: keep.append(ad)
	def["actors"] = keep
	def["caravan"] = {"id": id, "mode": mode, "spots": spots}
	_goto_wild(mid)

func _cv_escort() -> void:
	var id := String(_enc.get("cv", ""))
	_close_card()
	if Caravans.escort_start(id): _escort_go()
	else: _refresh()

func _cv_pass_raid() -> void:
	var id := String(_enc.get("cv", ""))
	Caravans.abandoned(id, false)
	_resolve("You circle wide. Behind you the shooting stops, one way or the other.", "dim", 25)

func _cv_run() -> void:
	var id := String(_enc.get("cv", ""))
	_escort = ""
	_travelling = false
	Caravans.abandoned(id, true)
	_resolve("", "bad", 40)

func _draw_caravans(c: Control, view: Rect2) -> void:
	## carts the party knows of: traders they have met, and any cart within sight
	var fl: Font = UI.f_condb
	var sight := Travel.sight_km(G.player, G.night())
	for id in Caravans.ids():
		var s: Dictionary = Caravans.state(id)
		if not Caravans.active(s) or s.get("enemy", false): continue
		var wp: Vector2 = Caravans.pos(id)
		var seen: bool = Travel.km(_pos, wp) <= sight
		if not (s.get("met", false) or seen): continue
		var staying: bool = String(s["phase"]) == "stay"
		var p := _w2s(wp) + (Vector2(-13, -12) if staying else Vector2.ZERO)
		if not view.has_point(p): continue
		var col := Color(1.0, 0.78, 0.36) if id != _escort else ROUTE
		c.draw_rect(Rect2(p + Vector2(-6, -5), Vector2(11, 6)), Color(PAPER.r, PAPER.g, PAPER.b, 0.9))
		c.draw_rect(Rect2(p + Vector2(-6, -5), Vector2(11, 6)), col, false, 1.5)
		c.draw_line(p + Vector2(5, -1), p + Vector2(10, -3), col, 1.5)
		c.draw_circle(p + Vector2(-1, 3), 3.2, col)
		c.draw_circle(p + Vector2(-1, 3), 1.3, PAPER)
		if staying or (_zoom < 2.2 and id != _escort): continue      # zoomed out, names of carts would sit on the names of the places they travel between
		var nm: String = Caravans.name_of(id) if s.get("met", false) else "Caravan"
		var lp := p + Vector2(13, 5)
		c.draw_string_outline(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(PAPER.r, PAPER.g, PAPER.b, 0.9))
		c.draw_string(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)

# ---------------------------------------------------------------- the line between the factions (scripts/systems/fronts.gd)
func _hail_bands() -> void:
	## people of one side on their way to a post of another: a card, once for each band
	for b in Fronts.store()["bands"]:
		if String(b["phase"]) != "march" or b.get("hail", false) or Travel.km(_pos, Fronts.band_pos(b)) > float(Fronts.cfg("meet_km", 5.0)): continue
		b["hail"] = true
		show_band(b)
		return

func show_band(b: Dictionary) -> void:
	_flush_time()
	var f := String(b["f"])
	var foe := Fronts.hates(f)
	var to := Fronts.post_name(String(b["to"]))
	var fo := Fronts.force(f)
	var actors: Array = []
	var n := int(b["n"])
	if not Fronts.wild(f) or n >= 4: actors.append([String(fo["captain"]), 1]); n -= 1
	var per := {}
	for i in n: per[String(fo["men"][i % 5])] = int(per.get(String(fo["men"][i % 5]), 0)) + 1
	for t in per: actors.append([t, per[t]])
	var text := ""
	if b.get("asked", false): text = "They see you, and somebody at the front lifts a hand and doesn't wave it. It is your people on the way to %s. They have wrapped their rifles in rags, and two of them are arguing in whispers about whether one should have eaten first." % to
	elif foe: text = "You smell them first, and then you see them: %s, %d of them, strung out along the road. They aren't here on your account. They are on their way to %s. But a road is a road, and you are on it." % [Fronts.fname(f), int(b["n"]), to]
	else: text = "%d people come along the road, one behind the other, in step without noticing it. They are %s. They don't say where they are going, and then the third one says it: %s. %s sits there at the moment. \"They don't know it yet,\" says the first one." % [int(b["n"]), Fronts.fname(f), to, Fronts.fname(Fronts.owner(String(b["to"]))).left(1).to_upper() + Fronts.fname(Fronts.owner(String(b["to"]))).substr(1)]
	_enc = {"id": "fr_" + String(b["id"]), "kind": "front", "band": b["id"], "title": "On the way to %s" % to, "text": text, "danger": 3 if foe else 1, "actors": actors, "spotted": false,
		"head": "PEOPLE WITH GUNS" if foe else "A COLUMN ON THE ROAD", "alarm": foe}
	_grace = GRACE_KM
	Audio.sfx("ui_open")
	_build_card()

func _front_opts() -> Array:
	var opts: Array = []
	if _enc.has("clash"):
		opts.append(["GO CLOSER", _fr_clash, "See who it is, and whose side you are on."])
		opts.append(["GO ROUND", _enc_pass, "It is not your road."])
		return opts
	var b := Fronts.band(String(_enc["band"]))
	var to := Fronts.post_name(String(b["to"]))
	if Fronts.hates(String(b["f"])):
		opts.append(["STOP THEM HERE", _fr_attack, "Whoever does not arrive cannot take %s." % to])
		opts.append(["LIE DOWN IN THE DITCH  (%d%%)" % int(Travel.sneak_chance(G.player, 3) * 100.0), _fr_ditch, "A stealth check. If it fails they are on you."])
		return opts
	opts.append(["WALK WITH THEM TO %s" % to.to_upper(), _fr_with, "%s on foot, with their bread and their water. You arrive together, and you fight on their side." % Travel.fmt_hours(float(maxi(1, int(b["t1"]) - Fronts.now())))])
	opts.append(["LET THEM GO ON", _enc_pass, ""])
	opts.append(["STOP THEM HERE", _fr_attack, "They have done nothing to you. It will be remembered."])
	return opts

func _fr_with() -> void:
	## the rest of the way in step with them, and then straight into it
	var b := Fronts.band(String(_enc["band"]))
	_close_card()
	if b.is_empty(): _refresh(); return
	var id := String(b["to"])
	_travelling = false
	_way = []
	b["with"] = true
	_world["known"][id] = true
	# they have bread and water with them, and they sleep in turns; so does whoever walks with them
	while Fronts.now() <= int(b["t1"]):
		var part := mini(240, int(b["t1"]) - Fronts.now() + 1)
		G.pass_time(part, posmod(Fronts.now() / 240, 6) == 0)
		G.player["thirst"] = minf(float(G.player.get("thirst", 0.0)), 35.0)
		G.player["hunger"] = minf(float(G.player.get("hunger", 0.0)), 35.0)
		G.player["fatigue"] = minf(float(G.player.get("fatigue", 0.0)), 45.0)
	_say("They share what is in their tins, and nobody asks how long you have been on their side.", "dim")
	_pos = Fronts.pos(id)
	_world["x"] = _pos.x; _world["y"] = _pos.y
	Fronts.tick()
	enter_location()

func _fr_ditch() -> void:
	if randf() < Travel.sneak_chance(G.player, 3): _resolve("They go by so close that you could read what is written on their boots.", "good", 20)
	else:
		_say("Somebody stops, and then all of them stop.", "bad")
		_fr_attack()

func _fr_attack() -> void:
	var b := Fronts.band(String(_enc["band"]))
	if b.is_empty(): _close_card(); _refresh(); return
	if not Fronts.hates(String(b["f"])): Fronts.standing(String(b["f"]), -8)
	var actors: Array = []
	for a in _enc["actors"]: actors.append([a[0], a[1], "op_foe"])
	var mid := _wild_map({"id": _enc["id"], "kind": "hostile", "title": _enc["title"], "text": "", "region": [_region_id()], "weight": 1, "danger": 3, "actors": actors})
	if mid == "": _resolve("They are gone before you have made up your mind.", "dim", 10); return
	G.state["hostile"]["op_foe"] = true
	var def: Dictionary = G.state["maps"][mid]["def"]
	def["front_band"] = String(b["id"])
	for ad in def.get("actors", []):
		if String(ad.get("team", "")) == "op_foe": ad["band"] = String(b["id"])
	_goto_wild(mid)

func show_clash() -> bool:
	## two patrols that have run into each other, somewhere near a post they both want
	var near: Array = Fronts.ids().filter(func(i): return Travel.km(_pos, Fronts.pos(i)) < float(Fronts.cfg("clash_km", 110.0)) and Fronts.owner(i) != "" and not Fronts.wild(Fronts.owner(i)))
	if near.is_empty(): return false
	var id: String = near.pick_random()
	var foes: Array = Fronts.rivals(id).filter(func(f): return not Fronts.wild(f))
	if foes.is_empty(): return false
	_flush_time()
	_enc = {"id": "fr_clash", "kind": "front", "clash": [Fronts.owner(id), foes.pick_random()], "title": "Shots, and then none", "danger": 3, "actors": [], "spotted": false, "head": "ON THE ROAD", "alarm": true,
		"text": "A shot, and the echo of it. Then a second one from the other side. Then for a long time nothing, and that is worse.\n\nRound the bend people are lying on both sides of the road, and they aren't picking flowers. It is the old thing about %s." % Fronts.post_name(id)}
	_grace = GRACE_KM
	Audio.sfx("ui_open")
	_build_card()
	return true

func _fr_clash() -> void:
	var mid := _wild_map({"id": "fr_clash", "kind": "neutral", "title": "A bend in the road", "text": "", "region": [_region_id()], "weight": 1, "danger": 2, "actors": []})
	if mid == "": _resolve("When you get there, there is only trodden grass.", "dim", 10); return
	G.state["maps"][mid]["def"]["front_clash"] = {"own": _enc["clash"][0], "foe": _enc["clash"][1], "n": 2 + randi() % 2}
	_goto_wild(mid)

func _draw_fronts(c: Control, view: Rect2) -> void:
	## a pennant over every post one knows, in the colours of whoever holds it, and one over every band in sight
	var sight := Travel.sight_km(G.player, G.night())
	for id in Fronts.ids():
		if not _world["known"].has(id): continue
		var p := _w2s(Fronts.pos(id))
		if not view.has_point(p): continue
		var b: Dictionary = Fronts.band_at(id, "siege")
		if not b.is_empty():
			c.draw_arc(p, 14.0, 0.0, TAU, 28, Color(1.0, 0.35, 0.25, 0.95), 2.0, true)
			_pennant(c, p + Vector2(-9, -6), String(b["f"]), true)
		_pennant(c, p + Vector2(0, -9), Fronts.owner(id), false)
	for b in Fronts.store()["bands"]:
		if String(b["phase"]) != "march": continue
		var wp: Vector2 = Fronts.band_pos(b)
		if Travel.km(_pos, wp) > sight and not b.get("asked", false) and not b.get("heard", false): continue
		var p := _w2s(wp)
		if not view.has_point(p): continue
		c.draw_circle(p, 3.0, PAPER)
		c.draw_circle(p, 2.0, Fronts.color(String(b["f"])))
		_pennant(c, p, String(b["f"]), false)
		if _zoom < 2.2: continue
		var fl: Font = UI.f_condb
		var lp := p + Vector2(15, 2)
		var nm := "%s, %d" % [Fronts.fname(String(b["f"]), true), int(b["n"])]
		c.draw_string_outline(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(PAPER.r, PAPER.g, PAPER.b, 0.9))
		c.draw_string(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
func _pennant(c: Control, foot: Vector2, f: String, left: bool) -> void:
	var top := foot + Vector2(0, -19)
	c.draw_line(foot, top, PAPER, 3.6)
	c.draw_line(foot, top, Color(0.85, 0.83, 0.72), 1.6)
	if f == "": return
	var k := -1.0 if left else 1.0
	var pts := PackedVector2Array([top, top + Vector2(18 * k, 2), top + Vector2(14 * k, 6), top + Vector2(18 * k, 10), top + Vector2(0, 11)])
	c.draw_colored_polygon(pts, Fronts.color(f).lightened(0.12))
	c.draw_line(top + Vector2(3 * k, 5.6), top + Vector2(11 * k, 6), Fronts.mark(f), 3.0)
	pts.append(top)
	c.draw_polyline(pts, PAPER, 1.2, true)

# ---------------------------------------------------------------- locations
func enter_location() -> void:
	if _look != "": return
	var at := at_location()
	if at == "" or _travelling or _card != null: return
	var loc: Dictionary = DB.locations[at]
	_world["visited"][at] = true
	var map_id := String(loc.get("map", ""))
	var runtime: bool = G.state["maps"].get(map_id, {}).has("def")
	if map_id == "" or not (DB.has_map(map_id) or runtime): map_id = Sites.prepare(at)      # A16: hand-made map of the place or a generated one
	if map_id == "":
		_say("%s: you find no way in." % loc.get("name", at), "dim")
		_refresh()
		return
	_leaving = true
	_world["x"] = _pos.x; _world["y"] = _pos.y
	var gs = _gs
	gs.close_window()
	G.goto_map(map_id, String(loc.get("spawn", "from_world")))

func return_to_map() -> void:
	if _look != "":
		var gs = _gs
		if _back.is_empty(): gs.close_window()
		else: gs.open_window(String(_back[0]), _back[1] if _back.size() > 1 else null)
		return
	if not _can_return: return
	_gs.close_window()

func _wild_map(enc: Dictionary) -> String:
	## asks the map generator for a wilderness map and stores it in the game state; "" when it is missing or fails
	if not _has_mapgen(): return ""
	var mg = load(MAPGEN)
	if mg == null: return ""
	var names := {}
	for md in mg.get_script_method_list(): names[md.get("name", "")] = true
	var rng_seed := int(randi() % 2000000000)
	if not enc.has("biome"):                      # the land shown on the map here, where it is not the region's usual one
		var own := Travel.own_biome(_pos, DB.regions.get(_region_id(), {}))
		if own != "": enc["biome"] = own
	var id := ""
	if names.has("prepare"):
		var r = mg.call("prepare", rng_seed, _region_id(), enc)
		if r is String: id = r
	elif names.has("wilderness"):
		var def = mg.call("wilderness", rng_seed, _region_id(), enc)
		if def is Dictionary and def.has("w") and def.has("h"):
			id = "wild_%d" % G.new_uid()
			G.state["maps"][id] = {"def": def}
	if id == "" or not G.state["maps"].get(id, {}).has("def"): return ""
	return id

func _goto_wild(id: String, todo = null) -> void:
	## leaves the world map for a generated map; the encounter's effects run when the map is first entered
	if todo != null:
		var def: Dictionary = G.state["maps"][id]["def"]
		var fe: Array = []
		var old = def.get("first_enter")
		if old is Array: fe.append_array(old)
		elif old is String: fe.append(old)
		if todo is Array: fe.append_array(todo)
		elif todo is String: fe.append(todo)
		def["first_enter"] = fe
	_travelling = false
	_leaving = true
	_world["x"] = _pos.x; _world["y"] = _pos.y
	_close_card()
	var gs = _gs
	gs.close_window()
	G.goto_map(id, "default")

func walk_beach() -> bool:
	## down to the water: the beach of this stretch of coast (scripts/systems/shore.gd); false where there is none
	_to_beach = false
	if _look != "" or _travelling or _card != null: return false
	var id := Shore.prepare(_pos)
	if id == "": return false
	_goto_wild(id)
	return true

func look_around() -> void:
	if _look != "": return
	if _travelling or _card != null: return
	if walk_beach(): return
	var rid := _region_id()
	var id := _wild_map({"id": "", "kind": "event", "title": "Open country", "text": "", "region": [rid], "weight": 1, "danger": 1, "actors": []})
	if id == "":
		_say("There is nothing to walk into here in this build (no wilderness maps).", "dim")
		return
	_goto_wild(id)

# ---------------------------------------------------------------- resting
func rest_now() -> void:
	if _look != "": return
	if _travelling or _card != null: return
	_flush_time()
	var at := at_location()
	G.rest(float(_rest_hours))
	if at == "" and encounters_enabled and not DB.encounters.is_empty():
		var rid := _region_id()
		var danger := int(DB.regions.get(rid, {}).get("danger", 2))
		var ch := minf(0.5, Travel.encounter_chance(danger, G.hour(), G.skill("survival")) * _rest_hours * 0.35)
		if randf() < ch:
			var id := Travel.pick_encounter(DB.encounters, rid, randf(), func(cond): return _truthy(G.eval(cond)), danger + 1)
			if id != "":
				_say("Something finds your camp.", "bad")
				show_encounter(id, false)
	_refresh()

# ---------------------------------------------------------------- encounters
func _roll_encounter() -> void:
	if not encounters_enabled or _grace > 0.0 or DB.encounters.is_empty(): return
	var rid := _region_id()
	var danger := int(DB.regions.get(rid, {}).get("danger", 2))
	var veh := Travel.vehicle_of(_world, DB.vehicles)
	var mult := 1.0
	if not veh.is_empty() and Travel.speed_kmh(G.player, _terrain(), _world, DB.vehicles, rid) > Travel.walk_kmh(G.player, _terrain()) + 0.5:
		mult = float(veh.get("encounter_mult", 1.0))
	if randf() >= Travel.encounter_chance(danger, G.hour(), G.skill("survival"), Travel.STEP_KM, mult): return
	if randf() < float(Fronts.cfg("clash", 0.12)) and show_clash(): return
	var id := Travel.pick_encounter(DB.encounters, rid, randf(), func(cond): return _truthy(G.eval(cond)), danger + 1)
	if id == "": return
	show_encounter(id, randf() < Travel.spot_first_chance(G.player))

func show_encounter(enc_id: String, spotted := false) -> void:
	var src = DB.encounters.get(enc_id)
	if not (src is Dictionary): return
	_flush_time()
	_enc = src.duplicate(true)
	_enc["id"] = enc_id
	_enc["actors"] = Travel.roll_group(src)
	_enc["spotted"] = spotted
	_grace = GRACE_KM
	Audio.sfx("ui_open")
	_build_card()

func _who() -> String:
	var parts: Array = []
	var human := false
	for a in _enc.get("actors", []):
		var t: Dictionary = DB.actors.get(a[0], {})
		if t.get("tags", []).has("human"): human = true
		var nm := String(t.get("name", String(a[0]).capitalize().replace("_", " ")))
		parts.append(("%d x %s" % [int(a[1]), nm]) if int(a[1]) > 1 else nm)
	_enc["human"] = human
	return ", ".join(parts)

func _build_card() -> void:
	_close_card()
	var kind := String(_enc.get("kind", "hostile"))
	var danger := int(_enc.get("danger", 1))
	var spotted: bool = _enc.get("spotted", false)
	_card = Control.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_card.add_child(cc)
	var fr := UI.frame(22)
	fr.custom_minimum_size = Vector2(660, 0)
	cc.add_child(fr)
	var v := UI.vbox(8)
	fr.add_child(v)
	var head := String(_enc.get("head", KIND_HEAD.get(kind, "ON THE ROAD")))
	v.add_child(UI.label("%s   danger %d/5" % [head, clampi(danger, 1, 5)], 17, UI.RED if (kind == "hostile" or _enc.get("alarm", false)) else UI.AMBER, "condb"))
	v.add_child(UI.title(String(_enc.get("title", "Encounter")).to_upper(), 27))
	var scr := UI.screen(14)
	v.add_child(scr)
	var sv := UI.vbox(8)
	scr.add_child(sv)
	var txt := UI.rich(G.fmt(String(_enc.get("text", ""))), 17, true)
	txt.custom_minimum_size.x = 590
	sv.add_child(txt)
	var who := _who()
	if who != "": sv.add_child(_wrap(UI.label("You see: %s" % who, 16, UI.AMBER)))
	if spotted: sv.add_child(_wrap(UI.label("You noticed them first. They have not seen you yet.", 16, UI.GREEN)))
	if not _has_mapgen() and kind != "event":
		sv.add_child(_wrap(UI.label("(Wilderness maps are not part of this build: meeting them is resolved as a text event.)", 14, UI.GREEN_DIM)))
	var opts: Array = []
	var has_actors: bool = not _enc.get("actors", []).is_empty()
	match kind:
		"hostile":
			opts.append(["FIGHT", _enc_enter.bind("fight"), "Meet them head on."])
			if spotted: opts.append(["AVOID THEM", _enc_avoid, "They have not seen you. Go around."])
			else: opts.append(["SNEAK PAST  (%d%%)" % int(Travel.sneak_chance(G.player, danger) * 100.0), _enc_sneak, "A stealth check. If it fails they are on you."])
			if _enc.get("human", false):
				opts.append(["TALK THEM DOWN  (%d%%)" % int(_talk_chance(danger) * 100.0), _enc_talk_down, "Persuasion or intimidation, whichever is better. If it fails they attack."])
			opts.append(["FLEE  (%d%%)" % int(_flee_chance(danger) * 100.0), _enc_flee, "Run for it. Getting away costs time; failing costs blood as well."])
		"neutral", "merchant":
			opts.append(["APPROACH AND TRADE" if kind == "merchant" else "APPROACH AND TALK", _enc_enter.bind("approach"), ""])
			opts.append(["MOVE ON", _enc_pass, ""])
		"caravan":
			opts = _caravan_opts()
		"front":
			opts = _front_opts()
		_:
			if has_actors: opts.append(["APPROACH", _enc_enter.bind("approach"), ""])
			opts.append(["CONTINUE", _enc_event, ""])
	_card_buttons = []
	for o in opts:
		var b := UI.button(o[0], o[1], 0, o[2])
		v.add_child(b)
		_card_buttons.append(b)
	add_child(_card)
	_refresh()

func choose(index: int) -> void:
	## presses the n-th choice of the open encounter card (for tests)
	if _card != null and index >= 0 and index < _card_buttons.size(): _card_buttons[index].pressed.emit()

func _close_card() -> void:
	if _card != null:
		_card.queue_free()
		_card = null
		_card_buttons = []

func _flee_chance(danger: int) -> float:
	var veh := Travel.vehicle_of(_world, DB.vehicles)
	return Travel.flee_chance(G.player, danger, float(veh.get("flee_bonus", 0.0)) if float(_world.get("fuel", 0.0)) > 0.0 else 0.0)

func _talk_chance(danger: int) -> float:
	return clampf(maxi(G.skill("persuasion"), G.skill("intimidation")) / 150.0 + G.attr("CHA") * 0.02 - danger * 0.06, 0.02, 0.9)

func _resolve(text: String, kind: String, minutes: int) -> void:
	## ends the encounter without leaving the world map; the journey goes on
	_close_card()
	if text != "": _say(text, kind)
	if minutes > 0: G.pass_time(minutes)
	_grace = GRACE_KM
	_refresh()

func _enc_avoid() -> void:
	_resolve("You give them a wide berth and move on unseen.", "good", 20)

func _enc_pass() -> void:
	_resolve("You raise a hand and keep walking.", "info", 0)

func _enc_sneak() -> void:
	if randf() < Travel.sneak_chance(G.player, int(_enc.get("danger", 1))):
		_resolve("You slip past them unnoticed.", "good", 30)
	else:
		_say("They spot you.", "bad")
		_enc_enter("caught")

func _enc_talk_down() -> void:
	if randf() < _talk_chance(int(_enc.get("danger", 1))):
		_resolve("Words do what bullets would have. They let you pass.", "good", 15)
	else:
		_say("They are not interested in talking.", "bad")
		_enc_enter("caught")

func _enc_flee() -> void:
	var danger := int(_enc.get("danger", 1))
	if randf() < _flee_chance(danger):
		_resolve("You get away. The detour costs you an hour.", "info", 60)
	else:
		var dmg := clampi(randi_range(2, 3 + danger * 3), 0, int(G.player.get("hp", 1)) - 1)
		_close_card()
		_say("They run you down before you shake them off.", "bad")
		if dmg > 0: G.hurt(dmg)
		_resolve("", "bad", 90)

func _enc_event() -> void:
	var todo = _enc.get("do")
	_resolve("", "info", 0)
	G.run(todo)

func _enc_enter(mode: String) -> void:
	var enc := _enc.duplicate(true)
	for k in ["spotted", "human"]: enc.erase(k)
	var id := _wild_map(enc)
	if id != "":
		_goto_wild(id, _enc.get("do"))
		return
	_text_resolve(mode)

func _text_resolve(_mode: String) -> void:
	## no map generator in this build: the meeting is settled in words
	var kind := String(_enc.get("kind", "hostile"))
	var danger := int(_enc.get("danger", 1))
	var todo = _enc.get("do")
	var note := " (Resolved as a text event: wilderness maps are not available in this build.)"
	match kind:
		"hostile":
			var best := 0
			for s in ["pistols", "rifles", "heavy", "energy", "melee", "unarmed"]: best = maxi(best, G.skill(s))
			var dmg := int(randi_range(2, 4 + danger * 4) * clampf(1.2 - best / 150.0, 0.3, 1.2) / (1.0 + 0.4 * G.companions()))
			dmg = clampi(dmg, 0, int(G.player.get("hp", 1)) - 1)
			_close_card()
			_say("You fight your way clear." + note, "combat")
			if dmg > 0: G.hurt(dmg)
			G.add_xp(10 * danger)
			_resolve("", "combat", 30)
		"merchant":
			_resolve("They would gladly trade, but bartering on the road needs the encounter map." + note, "dim", 10)
		"neutral":
			_close_card()
			_say("You share the road for a while and trade news." + note, "info")
			var near: Array = []
			for id in DB.locations:
				var loc = DB.locations[id]
				if loc is Dictionary and loc.has("x") and not _world["known"].has(id) and not loc.get("hidden", false) and Travel.km(_pos, Travel.loc_pos(loc)) < 120.0:
					near.append(id)
			if not near.is_empty() and randf() < 0.5:
				near.sort()
				G.discover(near[randi() % near.size()])
			_resolve("", "info", 20)
		_:
			_resolve("", "info", 0)
	G.run(todo)                                   # the meeting took place: its effects apply

# ---------------------------------------------------------------- input
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		if _look != "":
			return_to_map()
		elif _card != null:
			pass                                  # an encounter wants an answer
		elif _travelling:
			stop_travel()
		elif _can_return:
			return                                # the game screen closes the window: back on the local map
		else:
			_say("You are out in the open. Walk to a place and enter it%s." % (", or look around here" if _has_mapgen() else ""), "dim")
		get_viewport().set_input_as_handled()

func _map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed: _zoom_at(ev.position, 1.15)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed: _zoom_at(ev.position, 1.0 / 1.15)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = true; _dragging = false; _press = ev.position
			else:
				if _down and not _dragging: _click(ev.position)
				_down = false; _dragging = false
		elif ev.button_index == MOUSE_BUTTON_RIGHT or ev.button_index == MOUSE_BUTTON_MIDDLE:
			_pan = ev.pressed
	elif ev is InputEventMouseMotion:
		_mouse = ev.position
		if _down and (_dragging or ev.position.distance_to(_press) > 6.0):
			_dragging = true
			_follow = false
			_off += ev.relative
			_clamp_off()
		elif _pan:
			_follow = false
			_off += ev.relative
			_clamp_off()
		else:
			_hover = _loc_at_screen(ev.position)

func _loc_at_screen(sp: Vector2) -> String:
	var best := ""
	var bd := 14.0
	for id in _world["known"]:
		var loc = DB.locations.get(id)
		if not (loc is Dictionary) or not loc.has("x"): continue
		var d := sp.distance_to(_w2s(Travel.loc_pos(loc)))
		if d < bd:
			bd = d; best = id
	return best

func _click(sp: Vector2) -> void:
	if _card != null: return
	if _travelling:
		stop_travel()
		return
	var id := _loc_at_screen(sp)
	if _look != "":
		_sel = id if id != "" else _look
		_refresh()
		return
	if id != "":
		_sel = id
		if at_location() != id: travel_to(Travel.loc_pos(DB.locations[id]), id)
		else: _refresh()
	else:
		_sel = ""
		travel_to(_s2w(sp))

func _zoom_at(sp: Vector2, f: float) -> void:
	var wp := _s2w(sp)
	_zoom = clampf(_zoom * f, _min_zoom(), 4.0)
	_off = sp - wp * _zoom
	_follow = false
	_clamp_off()

func _min_zoom() -> float:
	if _mapc == null or _mapc.size.x < 10.0: return 0.5
	return minf(_mapc.size.x / Travel.MAP_SIZE.x, _mapc.size.y / Travel.MAP_SIZE.y)

func _clamp_off() -> void:
	if _mapc == null: return
	var ms := Travel.MAP_SIZE * _zoom
	var vs := _mapc.size
	_off.x = (vs.x - ms.x) * 0.5 if ms.x <= vs.x else clampf(_off.x, vs.x - ms.x, 0.0)
	_off.y = (vs.y - ms.y) * 0.5 if ms.y <= vs.y else clampf(_off.y, vs.y - ms.y, 0.0)

func _on_resized() -> void:
	if _mapc.size.x < 10.0: return
	_zoom = maxf(_zoom, _min_zoom())
	if not _placed or _follow:
		_placed = true
		_off = _mapc.size * 0.5 - (Travel.loc_pos(DB.locations[_look]) if _look != "" else _pos) * _zoom
	_clamp_off()

# ---------------------------------------------------------------- drawing
func _draw_map() -> void:
	var c := _mapc
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.045, 0.04, 0.03))
	var mr := Rect2(_off, Travel.MAP_SIZE * _zoom)
	if _tex != null: c.draw_texture_rect(_tex, mr, false)
	else: c.draw_rect(mr, Color(0.2, 0.18, 0.14))
	_draw_grid(c, mr)
	# region names, large and faint
	var fs: Font = UI.f_stencil
	var rsize := int(clampf(17.0 * _zoom, 13.0, 46.0))
	for id in DB.regions:
		var r = DB.regions[id]
		if not (r is Dictionary) or not (r.get("center") is Array): continue
		var nm := String(r.get("name", id)).to_upper()
		var p := _w2s(Vector2(float(r["center"][0]), float(r["center"][1]) - 20.0))
		var w := fs.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x
		if p.x + w * 0.5 < 0.0 or p.x - w * 0.5 > c.size.x or p.y < -20.0 or p.y > c.size.y + 40.0: continue
		c.draw_string_outline(fs, p - Vector2(w * 0.5, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize, 5, Color(0, 0, 0, 0.45))
		c.draw_string(fs, p - Vector2(w * 0.5, 0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize, Color(0.95, 0.90, 0.76, 0.55))
	# the way walked so far
	if _trail.size() >= 2:
		var pts := PackedVector2Array()
		for q in _trail: pts.append(_w2s(q))
		c.draw_polyline(pts, Color(ROUTE.r, ROUTE.g, ROUTE.b, 0.45), 1.5, true)
	# known places
	var fl: Font = UI.f_condb
	var view := Rect2(Vector2(-80, -30), c.size + Vector2(160, 60))
	var taken: Array = []                         # names must not lie on each other: each takes the first free side of its icon
	for id in _world["known"]:
		var l0 = DB.locations.get(id)
		if l0 is Dictionary and l0.has("x"): taken.append(Rect2(_w2s(Travel.loc_pos(l0)) - Vector2(9, 9), Vector2(18, 18)))
	for id in _world["known"]:
		var loc = DB.locations.get(id)
		if not (loc is Dictionary) or not loc.has("x"): continue
		var p := _w2s(Travel.loc_pos(loc))
		if not view.has_point(p): continue
		var visited: bool = _world["visited"].has(id)
		if id == _sel: c.draw_arc(p, 14.0, 0.0, TAU, 32, ROUTE, 2.0, true)
		elif id == _hover: c.draw_arc(p, 13.0, 0.0, TAU, 32, INK, 1.5, true)
		_draw_icon(c, p, String(loc.get("type", "")), visited)
		var nm := String(loc.get("name", id))
		var tw := fl.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var lp := p + Vector2(12, 5)
		for o in [Vector2(12, 5), Vector2(-tw - 12, 5), Vector2(-tw * 0.5, 25), Vector2(-tw * 0.5, -14), Vector2(10, 21), Vector2(10, -10)]:
			var box := Rect2(p + o - Vector2(1, 13), Vector2(tw + 2, 16))
			if taken.any(func(r): return r.intersects(box)): continue
			lp = p + o
			break
		taken.append(Rect2(lp - Vector2(1, 13), Vector2(tw + 2, 16)))
		c.draw_string_outline(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Color(PAPER.r, PAPER.g, PAPER.b, 0.9))
		c.draw_string(fl, lp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	_draw_caravans(c, view)
	_draw_fronts(c, view)
	_a28_draw_marks(c, view)      # A28: quest targets
	# route, sight and the party
	var pp := _w2s(_pos)
	var sight := Travel.sight_km(G.player, G.night()) * Travel.PX_PER_KM * _zoom
	c.draw_arc(pp, sight, 0.0, TAU, 64, Color(0.6, 1.0, 0.6, 0.35), 1.0, true)
	if _travelling:
		var tp := _w2s(_target)
		var from := pp
		for q in _way:
			c.draw_dashed_line(from, _w2s(q), ROUTE, 2.0, 9.0)
			from = _w2s(q)
		c.draw_dashed_line(from, tp, ROUTE, 2.0, 9.0)
		c.draw_line(tp + Vector2(-6, -6), tp + Vector2(6, 6), ROUTE, 2.5)
		c.draw_line(tp + Vector2(-6, 6), tp + Vector2(6, -6), ROUTE, 2.5)
	var pulse := 10.0 + 3.0 * sin(_t * 4.0)
	c.draw_arc(pp, pulse, 0.0, TAU, 32, Color(1.0, 0.35, 0.2, 0.8), 1.5, true)
	c.draw_circle(pp, 5.5, Color(0.8, 0.12, 0.06))
	c.draw_arc(pp, 5.5, 0.0, TAU, 24, Color(1.0, 0.96, 0.86), 1.5, true)
	_draw_cursor_info(c, fl)
	# scale bar
	var bar := 50.0 * Travel.PX_PER_KM * _zoom
	var b0 := Vector2(16, c.size.y - 16)
	c.draw_rect(Rect2(b0 + Vector2(-8, -24), Vector2(bar + 16, 32)), Color(PAPER.r, PAPER.g, PAPER.b, 0.7))
	c.draw_line(b0, b0 + Vector2(bar, 0), INK, 2.0)
	c.draw_line(b0, b0 + Vector2(0, -6), INK, 2.0)
	c.draw_line(b0 + Vector2(bar, 0), b0 + Vector2(bar, -6), INK, 2.0)
	c.draw_string(fl, b0 + Vector2(6, -7), "50 km", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	var hint := ("Click a place to read about it  |  drag to move the map  |  wheel to zoom  |  Esc: back" if _look != "" else "Click the map to walk there  |  click again or Esc to stop  |  drag to move the map  |  wheel to zoom")
	if _travelling: hint = "On the move: %d km to go  |  click or Esc to stop" % int(round(_to_go()))
	var hw := fl.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var h0 := Vector2(c.size.x - hw - 24.0, c.size.y - 16.0)
	if h0.x > bar + 40.0:
		c.draw_rect(Rect2(h0 + Vector2(-8, -24), Vector2(hw + 16, 32)), Color(PAPER.r, PAPER.g, PAPER.b, 0.7))
		c.draw_string(fl, h0 + Vector2(0, -3), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)

func _draw_grid(c: Control, mr: Rect2) -> void:
	var step := GRID_KM * Travel.PX_PER_KM * _zoom
	for ax in 2:
		var n0 := maxi(0, int(ceil(-mr.position[ax] / step)))
		var n1 := int(floor((minf(c.size[ax], mr.end[ax]) - mr.position[ax]) / step))
		for i in range(n0, n1 + 1):
			var strong := i % 5 == 0
			if not strong and step < 12.0: continue
			var v := roundf(mr.position[ax] + i * step) + 0.5
			var a := Vector2(v, maxf(0.0, mr.position.y)) if ax == 0 else Vector2(maxf(0.0, mr.position.x), v)
			var b := Vector2(v, minf(c.size.y, mr.end.y)) if ax == 0 else Vector2(minf(c.size.x, mr.end.x), v)
			c.draw_line(a, b, Color(0.0, 0.0, 0.0, 0.34 if strong else 0.17), 1.0)
			c.draw_line(a + Vector2.ONE, b + Vector2.ONE, Color(0.75, 0.85, 0.8, 0.09 if strong else 0.04), 1.0)

func land_name(wp: Vector2) -> String:
	## what the map shows at a point: "Snowfield, The Alpine Vaults"
	var z := Travel.zone_at(wp)
	if z == "": return ""
	if z == "sea": return "Open sea"
	return "%s, %s" % [String(DB.biomes.get(z, {}).get("name", z.capitalize())), String(DB.regions.get(Travel.region_at(wp, DB.regions), {}).get("name", "unmapped country"))]

func _draw_cursor_info(c: Control, fl: Font) -> void:
	## the country under the mouse and how far it is
	if _hover != "" or _card != null or _dragging or _pan or _mouse.x < 0.0: return
	var wp := _s2w(_mouse)
	var txt := land_name(wp)
	if txt == "": return
	txt += "  |  %d km" % int(round(Travel.km(_pos, wp)))
	var w := fl.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	var p := _mouse + Vector2(18, 30)
	if p.x + w + 10.0 > c.size.x: p.x = _mouse.x - w - 18.0
	if p.y + 8.0 > c.size.y: p.y = _mouse.y - 14.0
	c.draw_rect(Rect2(p + Vector2(-7, -18), Vector2(w + 14, 25)), Color(PAPER.r, PAPER.g, PAPER.b, 0.82))
	c.draw_string(fl, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

func _poly(c: Control, p: Vector2, pts: Array, col: Color) -> void:
	var a := PackedVector2Array()
	for q in pts: a.append(p + q)
	c.draw_colored_polygon(a, col)

func _line(c: Control, p: Vector2, pts: Array, col: Color, w := 1.5) -> void:
	var a := PackedVector2Array()
	for q in pts: a.append(p + q)
	c.draw_polyline(a, col, w, true)

func _draw_icon(c: Control, p: Vector2, type: String, visited: bool) -> void:
	var ink: Color = TYPE_COL.get(type, INK)
	var fill := PAPER if visited else Color(0.12, 0.12, 0.10)
	if not visited: ink = ink.lerp(Color(0.5, 0.5, 0.46), 0.45)
	c.draw_circle(p, 9.5, Color(fill.r, fill.g, fill.b, 0.85))
	c.draw_arc(p, 9.5, 0.0, TAU, 24, ink, 1.2, true)
	match type:
		"settlement":
			_poly(c, p, [Vector2(-4, -1), Vector2(4, -1), Vector2(4, 5), Vector2(-4, 5)], ink)
			_poly(c, p, [Vector2(-6, -1), Vector2(0, -7), Vector2(6, -1)], ink)
		"town":
			_poly(c, p, [Vector2(-6, -1), Vector2(6, -1), Vector2(6, 5), Vector2(-6, 5)], ink)
			_poly(c, p, [Vector2(-6, -6), Vector2(-2, -6), Vector2(-2, -1), Vector2(-6, -1)], ink)
			_poly(c, p, [Vector2(2, -6), Vector2(6, -6), Vector2(6, -1), Vector2(2, -1)], ink)
			_poly(c, p, [Vector2(-1, 1), Vector2(1, 1), Vector2(1, 5), Vector2(-1, 5)], fill)
		"camp":
			_poly(c, p, [Vector2(-6, 5), Vector2(0, -6), Vector2(6, 5)], ink)
			_poly(c, p, [Vector2(-1.5, 5), Vector2(0, 0), Vector2(1.5, 5)], fill)
		"ruin":
			_poly(c, p, [Vector2(-6, 5), Vector2(-6, -4), Vector2(-3, -2), Vector2(-3, 5)], ink)
			_poly(c, p, [Vector2(-1.5, 5), Vector2(-1.5, 0), Vector2(1.5, -2), Vector2(1.5, 5)], ink)
			_poly(c, p, [Vector2(3, 5), Vector2(3, -6), Vector2(6, -3), Vector2(6, 5)], ink)
		"dungeon":
			_poly(c, p, [Vector2(0, -7), Vector2(7, 0), Vector2(0, 7), Vector2(-7, 0)], ink)
			_line(c, p, [Vector2(-2.5, -2.5), Vector2(2.5, 2.5)], fill)
			_line(c, p, [Vector2(-2.5, 2.5), Vector2(2.5, -2.5)], fill)
		"bunker":
			var arc: Array = []
			for i in 9: arc.append(Vector2(-6.5 * cos(PI * i / 8.0), 3.0 - 7.5 * sin(PI * i / 8.0)))
			_poly(c, p, arc, ink)
			_poly(c, p, [Vector2(-1.5, 3), Vector2(-1.5, -1), Vector2(1.5, -1), Vector2(1.5, 3)], fill)
			_line(c, p, [Vector2(-7.5, 3.5), Vector2(7.5, 3.5)], ink, 2.0)
		"park":
			c.draw_arc(p + Vector2(0, -1), 5.5, 0.0, TAU, 20, ink, 1.6, true)
			for i in 4:
				var d := Vector2(cos(PI * i / 4.0), sin(PI * i / 4.0)) * 5.5
				c.draw_line(p + Vector2(0, -1) - d, p + Vector2(0, -1) + d, ink, 1.0, true)
			_line(c, p, [Vector2(-4, 6.5), Vector2(0, -1), Vector2(4, 6.5)], ink)
		"landmark":
			_poly(c, p, [Vector2(0, -7.5), Vector2(2, -2), Vector2(7.5, 0), Vector2(2, 2), Vector2(0, 7.5), Vector2(-2, 2), Vector2(-7.5, 0), Vector2(-2, -2)], ink)
		"facility":
			_poly(c, p, [Vector2(-6, 5), Vector2(-6, -1), Vector2(-2, 1.5), Vector2(-2, -1), Vector2(2, 1.5), Vector2(2, 5)], ink)
			_poly(c, p, [Vector2(3, 5), Vector2(3, -7), Vector2(6, -7), Vector2(6, 5)], ink)
		"cave":
			var arch: Array = []
			for i in 9: arch.append(Vector2(-6.0 * cos(PI * i / 8.0), 5.0 - 10.0 * sin(PI * i / 8.0)))
			_poly(c, p, arch, ink)
			var hole: Array = []
			for i in 7: hole.append(Vector2(-3.0 * cos(PI * i / 6.0), 5.0 - 5.5 * sin(PI * i / 6.0)))
			_poly(c, p, hole, fill)
		_:
			c.draw_circle(p, 4.0, ink)

# --- A28: quest targets on the map (scripts/systems/quests.gd world_marks()): a flag over every known place an
# active quest points to, with a ring around the flag of the quest tracked on the HUD.
func quest_marks() -> Array:
	var out: Array = []
	for m in G.quests().world_marks():
		if _world["known"].has(m["loc"]): out.append(m)
	return out

func _a28_draw_marks(c: Control, view: Rect2) -> void:
	for m in quest_marks():
		var p := _w2s(Travel.loc_pos(DB.locations[m["loc"]]))
		if not view.has_point(p): continue
		var top := p + Vector2(0, -30)
		c.draw_line(p + Vector2(0, -10), top, INK, 2.0, true)
		var flag := PackedVector2Array([top, top + Vector2(15, 5), top + Vector2(0, 10)])
		c.draw_colored_polygon(flag, ROUTE if m["tracked"] else Color(0.78, 0.5, 0.08))
		c.draw_polyline(PackedVector2Array([top, top + Vector2(15, 5), top + Vector2(0, 10)]), INK, 1.2, true)
		if m["tracked"]: c.draw_arc(p, 17.0 + 2.5 * sin(_t * 4.0), 0.0, TAU, 40, ROUTE, 2.0, true)

func _a28_info(id: String) -> String:
	var s := ""
	for m in quest_marks():
		if m["loc"] != id: continue
		s += UI.col("Quest    %s" % String(m["name"]), UI.BRASS) + "\n"
		if String(m["text"]) != "": s += UI.col(String(m["text"]), UI.GREEN) + "\n"
	return s
