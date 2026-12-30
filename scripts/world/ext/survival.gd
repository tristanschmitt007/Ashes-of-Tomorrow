extends Node
## Map extension "survival" (agent A10), reached with G.mapview.ext["survival"].
## - Hazards of the place: zones (or entries of the map key "hazards") with any of the keys
##     "rad": rads per minute, "heat" / "cold" / "toxic": level 1..3, "dust": % per hour to catch Rust Lung
##   e.g. {"x": 10, "y": 4, "w": 6, "h": 5, "name": "Reactor hall", "rad": 4} in data/maps or data/map_adds ("hazards" does
##   not touch roofs and cutaway, a "zones" entry does). Leaking props radiate by themselves (AURAS, or a prop key
##   "rad": [radius, rads per minute]; "rad": 0 switches a default off), toxic floor tiles poison and irradiate,
##   the open air of a dead-zone region carries a little radiation, ash weather carries dust.
## - Heavy hits on the player may leave an injury, bites a disease (Survival.on_hit).
## - Beds, bunks and tents that do nothing else become places to sleep (use: rest_at).
## - Keys: T rest / wait, H medical.
const Survival = preload("res://scripts/systems/survival.gd")

const AURAS := {"w_rock_uranium": [3, 0.8], "w_toxic_barrels": [2, 0.5], "barrel_toxic": [1, 0.25]}    # prop sprite -> [radius, rads per minute]
const HAZARD_KEYS := ["rad", "heat", "cold", "toxic", "dust"]

var map = null
var hazards: Array = []          # {rect: Rect2i, name, rad?, heat?, cold?, toxic?, dust?}
var auras: Array = []            # {prop: runtime prop, r: int, rad: float}
var env := {}                    # what the player's tile does right now (see Survival.expose)
var dose := 0.0                  # rads per minute at the player's tile, before resistance (the HUD shows it with a Geiger counter)
var _mark := ""
var _taken := 0.0

func attach(m) -> void:
	map = m
	var def: Dictionary = m.def
	for zd in (def.get("zones", []) as Array) + (def.get("hazards", []) as Array):
		if not (zd is Dictionary): continue
		var hz := {}
		for k in HAZARD_KEYS:
			if (zd.get(k) is float or zd.get(k) is int) and float(zd[k]) > 0.0: hz[k] = float(zd[k])
		if hz.is_empty(): continue
		hz["rect"] = Rect2i(int(zd.get("x", 0)), int(zd.get("y", 0)), int(zd.get("w", 1)), int(zd.get("h", 1)))
		hz["name"] = String(zd.get("name", ""))
		hazards.append(hz)
	for pid in m.props:
		var pr: Dictionary = m.props[pid]
		var pd: Dictionary = pr["def"]
		var nm := String(pd.get("prop", ""))
		var au = pd.get("rad", AURAS.get(nm))
		if au is Array and au.size() >= 2 and float(au[1]) > 0.0: auras.append({"prop": pr, "r": int(au[0]), "rad": float(au[1])})
		var kind: String = Survival.prop_kind(nm)
		if (kind == "bed" or kind == "tent") and not m._interactive(pd):
			pd["use"] = "rest_at('%s')" % kind
			if not pd.has("name"): pd["name"] = "Bed" if kind == "bed" else "Tent"
			for t in pr["tiles"]:
				if not m.prop_tile.has(t): m.prop_tile[t] = pr
	if not G.time_passed.is_connected(_on_time): G.time_passed.connect(_on_time)
	if m.combat != null and not m.combat.hit.is_connected(_on_hit): m.combat.hit.connect(_on_hit)
	if m.player != null:
		env = exposure(m.player.hex)
		dose = float(env["rad"])
		_mark = _key()

func _exit_tree() -> void:
	if G.time_passed.is_connected(_on_time): G.time_passed.disconnect(_on_time)

func exposure(hx: Vector2i) -> Dictionary:
	## Everything the tile `hx` does to somebody standing on it: {rad, heat, cold, toxic, dust, fire, names}
	var e := {"rad": 0.0, "heat": 0, "cold": 0, "toxic": 0, "dust": 0.0, "fire": false, "names": []}
	if map == null or not is_instance_valid(map): return e
	for hz in hazards:
		if not (hz["rect"] as Rect2i).has_point(hx): continue
		e["rad"] += float(hz.get("rad", 0.0))
		for k in ["heat", "cold", "toxic"]: e[k] = maxi(int(e[k]), clampi(int(hz.get(k, 0)), 0, 3))
		e["dust"] = maxf(float(e["dust"]), float(hz.get("dust", 0.0)))
		if String(hz["name"]) != "": e["names"].append(hz["name"])
	for au in auras:
		var d: int = Survival._prop_dist(au["prop"], hx)
		if d <= int(au["r"]): e["rad"] += float(au["rad"]) * (1.0 if d <= 1 else 0.5)
	if map.inside(hx) and String(map.floor_type[map.ti(hx)]) == "toxic":
		e["rad"] += 1.5
		e["toxic"] = maxi(int(e["toxic"]), 2)
	var def: Dictionary = map.def
	if def.get("outdoor", true) and not map.in_zone_indoor():
		var biome := String(def.get("biome", DB.regions.get(String(def.get("region", "")), {}).get("biome", "")))
		if biome == "deadzone": e["rad"] += 0.3
		if map.weather == "ash": e["dust"] = maxf(float(e["dust"]), 3.0)
		elif map.weather == "radstorm": e["dust"] = maxf(float(e["dust"]), 2.0)
	if int(e["cold"]) > 0:
		for pid in map.props:
			var pr: Dictionary = map.props[pid]
			var k2: String = Survival.prop_kind(String(pr["def"].get("prop", "")))
			if (k2 == "fire" or String(pr["def"].get("station", "")) == "campfire") and Survival._prop_dist(pr, hx) <= 3:
				e["fire"] = true
				break
	return e

func _key() -> String:
	return "%d%d%d%d" % [1 if dose > 0.0 else 0, int(env.get("heat", 0)), 0 if env.get("fire", false) else int(env.get("cold", 0)), int(env.get("toxic", 0))]

func _on_time(minutes: int) -> void:
	if map == null or not is_instance_valid(map) or map.player == null or G.player.is_empty(): return
	if int(G.player.get("hp", 0)) <= 0: return
	var was_rad := dose > 0.0
	var old := env
	env = exposure(map.player.hex)
	dose = float(env["rad"])
	var res: Dictionary = Survival.expose(env, minutes)
	var geiger: bool = G.count_item(G.player, "geiger_counter") > 0
	var key := _key()
	if key != _mark:
		_mark = key
		if dose > 0.0 and not was_rad:
			G.say(("The Geiger counter starts to tick: about %s rads a minute here." % str(snappedf(dose, 0.1))) if geiger else "A taste of metal on your tongue. Something here is hot.", "bad")
		elif dose <= 0.0 and was_rad:
			G.say("The counter falls silent." if geiger else "The metal taste fades.", "dim")
			_taken = 0.0
		if Survival.lvl() > 0:
			if int(env["heat"]) > int(old.get("heat", 0)): G.say("The air here is an oven. You will not last long without water.", "bad")
			var cold_was := 0 if old.get("fire", false) else int(old.get("cold", 0))
			if not env["fire"] and int(env["cold"]) > cold_was: G.say("The cold here goes through everything you wear. Find a fire.", "bad")
			if int(env["toxic"]) > int(old.get("toxic", 0)): G.say("The air stings your eyes and throat. Do not stay.", "bad")
	if dose > 0.0:
		if geiger: Audio.sfx("geiger", 0.2, -12.0)
		_taken += float(res.get("rads", 0.0))
		if _taken >= 25.0:
			G.say("You have taken about %d rads in this place." % int(_taken), "bad")
			_taken = 0.0

func _on_hit(att, tgt, res) -> void:
	if map == null or not is_instance_valid(map) or tgt == null or tgt != map.player or not (res is Dictionary): return
	var ac: Dictionary = att.c if (att != null and is_instance_valid(att)) else {}
	Survival.on_hit(ac, tgt.c, res)

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo or map == null or map.player == null: return
	if ev.keycode != KEY_T and ev.keycode != KEY_H: return
	var gs = map.get_parent()
	if gs == null or not gs.has_method("open_window"): return
	var want := "rest" if ev.keycode == KEY_T else "medical"
	if gs.get("window") != null:
		if String(gs.get("window_name")) == want and not gs.window.get("running") == true:
			gs.close_window()
			get_viewport().set_input_as_handled()
		return
	gs.open_window(want)
	get_viewport().set_input_as_handled()
