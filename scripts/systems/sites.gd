extends RefCounted
## Sites (A16): every world location can be entered.
##   const Sites = preload("res://scripts/systems/sites.gd")
##   G.goto_map(Sites.prepare(loc_id), "from_world")        # what the world map does; "" = cannot be entered
## prepare() prefers a hand-made map (data/maps/<location id>.json or the location's own `map`), otherwise it builds a
## map from the location's type, region, faction and danger with the templates of data/sites.json and stores it in
## G.state["maps"]["s_<loc>"]["def"]. Generation is deterministic per location (the seed is the hash of its id) and
## happens once: afterwards the stored definition is the place. Dungeon, bunker, cave and facility locations get a
## surface map with an entrance prop and levels "s_<loc>_L<n>" from DunGen.build (scripts/systems/dungen.gd); level
## n + 1 is generated when level n is entered (scripts/world/ext/sitelife.gd), so stairs always lead somewhere.
## Generated definitions carry "loc": location id and, on underground levels, "lvl": n.
## Layout rules (the owner's wish: nothing placed without sense): a settlement is a street grid around a square,
## every door opens onto a street or footpath, lamps stand along streets, furniture stands along walls, yards and
## fields are fenced, wrecks stand on roads, door fronts stay free. check(def) proves that the spawn reaches every
## exit, door, entrance, actor and container.

const MapGen = preload("res://scripts/systems/mapgen.gd")
const Travel = preload("res://scripts/systems/travel.gd")
const Buildings = preload("res://scripts/systems/buildings.gd")      # A40: Tristan's 3D building shells (data/buildings.json)
const Lakes = preload("res://scripts/systems/lakes.gd")
const Borders = preload("res://scripts/systems/borders.gd")
const Placement = preload("res://scripts/systems/placement.gd")      # A40: placement rules for generated places
const Furnish = preload("res://scripts/systems/furnish.gd")          # chairs at tables, nothing in front of a cupboard
const Outland = preload("res://scripts/systems/outland.gd")          # the wide land around every place
const Undertown = preload("res://scripts/systems/undertown.gd")      # drains under generated towns
const DUNGEN := "res://scripts/systems/dungen.gd"
const WALL_CH := {"concrete": "C", "brick": "B", "scrap": "S", "plaster": "P", "bunker": "K", "wood": "W", "rock": "R"}
const GENS := ["village", "town", "camp", "ruin", "landmark", "park", "facility", "entrance", "farm", "shore"]
static var last_attempt := 0        # which try build() accepted last (0 = first; 2 = the bare fallback layout)

# ================================================================ public API
static func loc_def(loc_id: String) -> Dictionary:
	var loc = DB.locations.get(loc_id)
	return loc if loc is Dictionary else {}

static func conf(loc_id: String) -> Dictionary:
	## The location merged over the defaults of its type (data/sites.json "types").
	var loc := loc_def(loc_id)
	var out: Dictionary = (DB.sites.get("types", {}).get(String(loc.get("type", "")), {}) as Dictionary).duplicate()
	for k in loc: out[k] = loc[k]
	var place = DB.sites.get("places", {}).get(loc_id)          # A40: per-place settings kept in data/sites.json, e.g. {"gen": "farm"}
	if place is Dictionary:
		for k in place: out[k] = place[k]
	if loc.get("site") is Dictionary:
		for k in loc["site"]: out[k] = loc["site"][k]
	if not out.has("biome") and loc.has("x") and hand_map(loc_id) == "":      # the place lies in the country the world map shows
		var own := Travel.own_biome(Travel.loc_pos(loc), DB.regions.get(String(loc.get("region", "")), {}))
		if own != "": out["biome"] = own
	return out

static func hand_map(loc_id: String) -> String:
	## Id of the hand-made map of a location, "" when it has none.
	var loc := loc_def(loc_id)
	var m := String(loc.get("map", ""))
	if m != "" and DB.has_map(m): return m
	if DB.has_map(loc_id): return loc_id
	return ""

static func can_enter(loc_id: String) -> bool:
	if loc_def(loc_id).is_empty(): return false
	if hand_map(loc_id) != "": return true
	return GENS.has(String(conf(loc_id).get("gen", "")))

static func map_id(loc_id: String, level := 0) -> String:
	return "s_%s" % loc_id if level <= 0 else "s_%s_L%d" % [loc_id, level]

static func loc_of(mid: String) -> String:
	## Location id of a map id ("" when the map belongs to no location).
	if mid == "": return ""
	if mid.begins_with("s_"):
		var s := mid.substr(2)
		var i := s.rfind("_L")
		if i > 0 and s.substr(i + 2).is_valid_int(): s = s.substr(0, i)
		if DB.locations.has(s): return s
	if DB.locations.has(mid) and DB.has_map(mid): return mid
	for id in DB.locations:
		var loc = DB.locations[id]
		if loc is Dictionary and String(loc.get("map", "")) == mid: return id
	return Undertown.loc_of(mid)                      # the drains under a generated town

static func level_of(mid: String) -> int:
	## 0 on the surface (or on a map that is no site), n on underground level n.
	if not mid.begins_with("s_"): return 0
	var i := mid.rfind("_L")
	if i > 0 and mid.substr(i + 2).is_valid_int(): return int(mid.substr(i + 2))
	return 0

static func levels(loc_id: String) -> int:
	## Number of underground levels of a location (0 = none). `levels` of the location wins, else by tier and danger.
	var c := conf(loc_id)
	var gen := String(c.get("gen", ""))
	if gen != "entrance" and gen != "facility": return 0
	if hand_map(loc_id) != "": return 0
	if c.has("levels"): return clampi(int(c["levels"]), 0, 5)
	var tier := int(c.get("tier", c.get("danger", 1)))
	if tier <= 1: return 1 + (loc_id.hash() % 2)
	return clampi(tier, 2, 5)

static func prepare(loc_id: String) -> String:
	## Returns the id of a map that can be entered for this location, "" if there is none.
	if loc_def(loc_id).is_empty(): return ""
	var hm := hand_map(loc_id)
	if hm != "":
		_settled_before(loc_id, hm)
		return hm
	if not can_enter(loc_id): return ""
	var mid := map_id(loc_id)
	var maps: Dictionary = G.state["maps"]
	if maps.has(mid) and (maps[mid] as Dictionary).has("def"): return mid
	var def := build(loc_id)
	if def.is_empty(): return ""
	if not maps.has(mid): maps[mid] = {}
	maps[mid]["def"] = def
	if levels(loc_id) > 0: ensure_level(loc_id, 1)
	return mid

static func _settled_before(loc_id: String, hm: String) -> void:
	## A place that was generated when this save was made and has a map of its own now: a boss who was killed there then does
	## not stand here again (the flag gone_<id> keeps an actor off its map).
	var tpl := boss_of(loc_id)
	if tpl == "": return
	for mid in G.state["maps"]:
		if not String(mid).begins_with("s_") or loc_of(mid) != loc_id: continue
		var old: Dictionary = G.state["maps"][mid].get("actors", {})
		for aid in old:
			var c = old[aid].get("c")
			if not (String(aid).ends_with("_boss") or (c is Dictionary and String(c.get("tpl", "")) == tpl)): continue
			if not old[aid].get("removed", false) and not (c is Dictionary and int(c.get("hp", 1)) <= 0): continue
			for a in DB.map(hm).get("actors", []):
				if String(a.get("tpl", "")) == tpl: G.set_flag("gone_" + String(a["id"]))

static func ensure_level(loc_id: String, n: int) -> String:
	## Makes sure underground level n exists; returns its map id ("" when the location has no such level).
	if n < 1 or n > levels(loc_id): return ""
	var mid := map_id(loc_id, n)
	var maps: Dictionary = G.state["maps"]
	if maps.has(mid) and (maps[mid] as Dictionary).has("def"): return mid
	var def := build_level(loc_id, n)
	if def.is_empty(): return ""
	if not maps.has(mid): maps[mid] = {}
	maps[mid]["def"] = def
	return mid

static func enter(loc_id: String, level := 0) -> bool:
	## Script entry (G.enter_site): prepares the place and walks in.
	var mid := prepare(loc_id)
	if mid != "" and level > 0 and hand_map(loc_id) == "":
		for i in range(1, level + 1): mid = ensure_level(loc_id, i)
	if mid == "": return false
	var loc := loc_def(loc_id)
	if loc.has("x") and G.state.has("world"):
		G.state["world"]["x"] = float(loc["x"]); G.state["world"]["y"] = float(loc["y"])
		if not G.state["world"].has("visited"): G.state["world"]["visited"] = {}
		G.state["world"]["visited"][loc_id] = true
	G.goto_map(mid, String(loc.get("spawn", "from_world")) if level <= 0 else "from_up")
	return true

static func seed_of(loc_id: String, salt := 0) -> int:
	return int((loc_id.hash() + salt * 7919) & 0x7fffffff)

static func build(loc_id: String, grow := true) -> Dictionary:
	## The surface map of a location (pure: nothing is stored). {} when the type has no generator.
	var c := conf(loc_id)
	var gen := String(c.get("gen", ""))
	var def := {}
	if gen == "shore":                      # a beach with a name (scripts/systems/shore.gd does all of it, the country behind it too)
		def = load("res://scripts/systems/shore.gd").for_place(loc_id, c, map_id(loc_id), seed_of(loc_id, 11))
		if not def.is_empty(): def["loc"] = loc_id
		return def
	for attempt in 3:
		var bare := attempt == 2
		match gen:
			"village": def = _gen_settlement(loc_id, c, false, attempt)
			"town": def = _gen_settlement(loc_id, c, true, attempt)
			"camp": def = _gen_camp(loc_id, c, attempt)
			"ruin": def = _gen_ruin(loc_id, c, attempt, bare)
			"landmark": def = _gen_landmark(loc_id, c, attempt, bare)
			"park": def = _gen_park(loc_id, c, attempt, bare)
			"facility": def = _gen_facility(loc_id, c, attempt, bare)
			"entrance": def = _gen_entrance(loc_id, c, attempt, bare)
			"farm": def = _gen_farm(loc_id, c, attempt)
			_: return {}
		if def.is_empty(): continue
		def["id"] = map_id(loc_id)
		def["loc"] = loc_id
		last_attempt = attempt
		# placement rules (scripts/systems/placement.gd): no tree against a house wall or in front of a sign, benches and
		# lamps where they make sense. If carrying a bench somewhere cuts a way off, only the plants are tidied.
		var before: Array = (def.get("props", []) as Array).duplicate(true)
		var fine := check(def).is_empty()
		Placement.tidy(def, false, true, func() -> bool: return not fine or check(def).is_empty())
		if fine and not check(def).is_empty():
			def["props"] = before
			Placement.tidy(def, false, false)
		Furnish.tidy(def, func() -> bool: return not fine or check(def).is_empty())
		def["tidy"] = true
		if check(def).is_empty(): break
	if def.is_empty(): return def
	if grow:
		Outland.for_site(def, c, seed_of(loc_id, 55))
		Placement.tidy(def, false, false)      # what the wide land has planted against a house or in the middle of a path
		var fine := check(def).is_empty()
		Furnish.tidy(def, func() -> bool: return not fine or check(def).is_empty())
		def["id"] = map_id(loc_id)
	else:
		for k in ["ways", "gn", "gbase"]: def.erase(k)
	Borders.for_site(def, seed_of(loc_id, 77), biome(c))      # rock, fences and trees close the edges nothing leads out of
	if grow and not check(def).is_empty():
		push_warning("Outland: %s stays small (%s)" % [loc_id, String(check(def)[0])])
		return build(loc_id, false)
	return def

# ================================================================ underground levels
static func theme_of(c: Dictionary) -> String:
	var th := String(c.get("theme", "bunker"))
	return th if DB.sites.get("themes", {}).has(th) else "bunker"

static func level_spec(loc_id: String, n: int) -> Dictionary:
	var c := conf(loc_id)
	var total := levels(loc_id)
	var th := theme_of(c)
	# the place's danger is that of its deepest levels; the upper ones of a deep place are a step easier
	var danger := clampi(clampi(int(c.get("danger", c.get("tier", 1))), 1, 5) - (total - n) / 2, 1, 5)
	var enemies: Array = []
	if c.get("enemies") is Array:
		enemies = (c["enemies"] as Array).duplicate()
	else:
		# what lives in such a place at this danger, plus up to two kinds from the region that are no stronger
		enemies = _theme_enemies(th, danger)
		var top := 1
		for e in enemies: top = maxi(top, int(DB.actors[e].get("level", 1)))
		var extra := 0
		for e in _region_enemies(String(c.get("region", "")), danger, th):
			if extra >= 2: break
			if enemies.has(e) or int(DB.actors[e].get("level", 1)) > top + 1: continue
			enemies.append(e)
			extra += 1
	var size := 64 + 6 * mini(danger, 4) + (8 if n == total and total > 1 else 0)
	var spec := {"id": map_id(loc_id, n), "seed": seed_of(loc_id, n), "theme": th, "w": size, "h": size, "danger": danger, "level": n, "levels": total,
		"name": String(c.get("name", loc_id)), "region": String(c.get("region", "")), "enemies": enemies, "boss": "",
		"up": {"map": map_id(loc_id, n - 1), "spawn": "entrance" if n == 1 else "from_down"},
		"down": {"map": map_id(loc_id, n + 1), "spawn": "from_up"} if n < total else null}
	if n == total: spec["boss"] = boss_of(loc_id)
	return spec

static func boss_of(loc_id: String) -> String:
	## Actor template of the boss that lives on the last level of a location ("" = none), from data/bosses.json.
	var c := conf(loc_id)
	if String(c.get("boss_tpl", "")) != "" and DB.actors.has(String(c["boss_tpl"])): return String(c["boss_tpl"])
	for bid in DB.bosses:
		var bd = DB.bosses[bid]
		if not (bd is Dictionary): continue
		var at := String(bd.get("loc", bd.get("location", bd.get("lair", bd.get("map", "")))))
		if at != loc_id: continue
		for k in ["actor", "tpl", "template"]:
			if DB.actors.has(String(bd.get(k, ""))): return String(bd[k])
		if DB.actors.has(bid): return bid
	return ""

static var _dungen_data = null
static func _theme_enemies(theme: String, danger: int) -> Array:
	## The enemy table of the theme for a danger (data/dungen.json of DunGen), else the short list of data/sites.json.
	if _dungen_data == null: _dungen_data = DB.read_json("res://data/dungen.json", {})
	var out: Array = []
	var by = (_dungen_data as Dictionary).get("themes", {}).get(theme, {}).get("enemies", {}) if _dungen_data is Dictionary else {}
	if by is Dictionary:
		var d := danger
		while d >= 1 and not by.has(str(d)): d -= 1
		for e in by.get(str(d), []):
			if DB.actors.has(String(e)): out.append(String(e))
	if out.is_empty():
		for e in DB.sites["themes"].get(theme, {}).get("enemies", []):
			if DB.actors.has(String(e)): out.append(String(e))
	return out

static func _region_enemies(region_id: String, danger: int, theme: String) -> Array:
	## Hostile actor templates of the region's encounter tables that fit below ground.
	var out: Array = []
	var deep: bool = ["cave", "mine", "sewer"].has(theme)
	for eid in DB.encounters:
		var e = DB.encounters[eid]
		if not (e is Dictionary) or String(e.get("kind", "")) != "hostile" or int(e.get("danger", 1)) > danger + 1: continue
		var reg = e.get("region", "any")
		if reg is Array and not (reg as Array).has(region_id): continue
		if reg is String and reg != "any" and reg != region_id: continue
		for a in e.get("actors", []):
			var tpl := String(a[0])
			if not DB.actors.has(tpl) or out.has(tpl): continue
			var tags: Array = DB.actors[tpl].get("tags", [])
			if deep != (tags.has("animal") or tags.has("beast")): continue
			if tags.has("raider") and theme != "factory": continue
			out.append(tpl)
	return out

static func hand_level(loc_id: String, n: int) -> String:
	## Id of the hand-made map that is underground level n of a generated place ("" = generated too), data/sites.json "hand_levels".
	var mid := String(DB.sites.get("hand_levels", {}).get(loc_id, {}).get(str(n), ""))
	return mid if mid != "" and DB.has_map(mid) else ""

static func _level_by_hand(mid: String, spec: Dictionary) -> Dictionary:
	## The hand-made level under the id it has in this place; its stair up leads to the level above.
	var def: Dictionary = DB.map(mid).duplicate(true)
	for p in def["props"]:
		if String(p.get("to", "")).begins_with("map:s_"): p["to"] = "map:%s:%s" % [spec["up"]["map"], spec["up"]["spawn"]]
	def["hand"] = mid
	def["gen"] = {}                                   # no rooms of a generator in it: nothing is added at random (DungeonEvents), but its checks still run
	for a in def["actors"]:
		if String(a.get("tpl", "")) == String(spec["boss"]) and spec["boss"] != "": def["gen"]["boss"] = {"actor": a["id"], "x": a["x"], "y": a["y"], "tpl": a["tpl"]}
	return def

static func build_level(loc_id: String, n: int) -> Dictionary:
	var spec := level_spec(loc_id, n)
	var def := {}
	if hand_level(loc_id, n) != "": def = _level_by_hand(hand_level(loc_id, n), spec)
	elif ResourceLoader.exists(DUNGEN):
		var dg = load(DUNGEN)
		if dg != null and dg.has_method("build"):
			var r = dg.build(spec.duplicate(true))
			if r is Dictionary and r.has("w") and r.has("floor") and (r.get("spawns", {}) as Dictionary).has("from_up"):
				def = r
				if not (def["spawns"] as Dictionary).has("default"): def["spawns"]["default"] = def["spawns"]["from_up"]
				if not check(def, true).is_empty(): def = {}
	if def.is_empty(): def = _simple_level(spec)
	def["id"] = spec["id"]
	def["loc"] = loc_id
	def["lvl"] = n
	return def

static func _simple_level(spec: Dictionary) -> Dictionary:
	## Fallback when DunGen is missing or its result fails the check: a chain of rooms with stairs at both ends.
	var cave: bool = ["cave", "mine"].has(String(spec.get("theme", "")))
	var mat := "rock" if cave else ("bunker" if String(spec.get("theme", "")) == "bunker" else "concrete")
	var floor_id := "rock" if cave else "concrete"
	var rooms := 3 + mini(int(spec.get("danger", 1)), 3)
	var W := 12 + rooms * 9
	var H := 22
	var b := B.new()
	b.setup(W, H, int(spec.get("seed", 1)), "")
	b.margin = 0
	b.wall(0, 0, W - 1, H - 1, mat)
	var enemies: Array = spec.get("enemies", [])
	var x := 2
	var prev_y := -1
	for i in rooms:
		var rw := 7
		var rh := 7 + b.rng.randi() % 4
		var ry := 3 + b.rng.randi() % (H - rh - 6)
		for yy in range(ry, ry + rh):
			for xx in range(x, x + rw):
				b.wl[yy * W + xx] = ""; b.fl[yy * W + xx] = floor_id
		var my := ry + rh / 2
		if prev_y >= 0:                             # corridor from the previous room
			for yy in range(mini(prev_y, my), maxi(prev_y, my) + 1):
				b.wl[yy * W + x - 1] = ""; b.fl[yy * W + x - 1] = floor_id
			b.wl[prev_y * W + x - 2] = ""; b.fl[prev_y * W + x - 2] = floor_id
		if i == 0:
			var up = spec.get("up")
			var to := "world" if not (up is Dictionary) else "map:%s:%s" % [up["map"], up.get("spawn", "default")]
			b.put("stairs_up", x, ry, 0, {"to": to, "name": "Way up"})
			b.spawns["from_up"] = [x + 2, ry + 1]
			b.spawns["default"] = [x + 2, ry + 1]
			b.put(["w_lantern", "lamp_bunker"], x + 3, ry)
		else:
			b.put(["w_lantern", "lamp_bunker"], x + 3, ry)
			var tpl := String(enemies[b.rng.randi() % enemies.size()]) if enemies.size() > 0 else ""
			for k in 1 + (int(spec.get("danger", 1)) + i) / 3:
				if tpl != "": b.actor(tpl, x + 2 + k, ry + 2 + (k % 3), {"wander": 2})
			b.put(["w_crate_wood", "crate"] if i % 2 == 1 else ["w_ammo_box", "footlocker"], x + rw - 1, ry)
		if i == rooms - 1:
			var down = spec.get("down")
			if down is Dictionary:
				b.put("stairs_down", x + rw - 1, ry + rh - 2, 0, {"to": "map:%s:%s" % [down["map"], down.get("spawn", "from_up")], "name": "Way down"})
			b.spawns["from_down"] = [x + rw - 3, ry + rh - 2]
			if String(spec.get("boss", "")) != "" and DB.actors.has(String(spec["boss"])): b.actor(String(spec["boss"]), x + 3, ry + rh / 2, {})
			else: b.put(["w_chest_locked", "footlocker"], x + rw - 1, ry + 1)
		prev_y = my
		x += rw + 2
	var def := b.to_def({"name": "%s, level %d" % [spec.get("name", "Below"), int(spec.get("level", 1))], "outdoor": false, "cutaway": "all", "dark": true,
		"ambient": [0.3, 0.32, 0.36], "music": "dungeon_deep" if cave else "dungeon_bunker", "amb": "cave_drips" if cave else "bunker_hum", "region": String(spec.get("region", ""))})
	def.erase("exits")
	return def

# ================================================================ reachability check
static func check(def: Dictionary, lenient := false) -> Array:
	## Problems of a map definition ([] = fine): the default spawn must reach every spawn, exit, door, entrance (prop
	## with `to`), actor, container and usable prop. lenient: only spawns, exits and `to` props (maps of other generators).
	var out: Array = []
	var w := int(def.get("w", 0))
	var h := int(def.get("h", 0))
	if w <= 0 or h <= 0: return ["no size"]
	var spawns: Dictionary = def.get("spawns", {})
	if not spawns.has("default"): return ["no default spawn"]
	var blocked := PackedByteArray()
	blocked.resize(w * h); blocked.fill(0)
	var fk: Dictionary = def.get("floor_key", {})
	var rows: Array = def.get("floor", [])
	var wk: Dictionary = def.get("wall_key", {})
	var wrows: Array = def.get("walls", [])
	for y in h:
		var row: String = rows[y] if y < rows.size() else ""
		var wrow: String = wrows[y] if y < wrows.size() else ""
		for x in w:
			var ft := String(fk.get(row[x] if x < row.length() else " ", ""))
			if ft == "" or ft == "water" or ft == "toxic_deep": blocked[y * w + x] = 1
			if x < wrow.length() and String(wk.get(wrow[x], "")) != "": blocked[y * w + x] = 1
	var man: Dictionary = DB.manifests["props"]
	var props: Array = def.get("props", [])
	for pd in props:
		if pd.has("door") or pd.has("if"): continue
		var nm := String(pd.get("prop", ""))
		var dflt: Dictionary = DB.props.get(nm, {})
		var flat: bool = pd.get("flat", false)
		if not bool(pd.get("solid", dflt.get("solid", not flat))): continue
		for t in _tiles(man, pd):
			if t.x >= 0 and t.y >= 0 and t.x < w and t.y < h: blocked[t.y * w + t.x] = 1
	for pd in props:
		if pd.has("door"): blocked[int(pd["y"]) * w + int(pd["x"])] = 0
	var sp := Vector2i(int(spawns["default"][0]), int(spawns["default"][1]))
	if sp.x < 0 or sp.y < 0 or sp.x >= w or sp.y >= h or blocked[sp.y * w + sp.x] == 1: return ["default spawn blocked"]
	for lt in [Lakes.tiles(def)]:
		for t: Vector2i in lt:
			if lt[t] != "," and t.x >= 0 and t.y >= 0 and t.x < w and t.y < h: blocked[t.y * w + t.x] = 1
	var seen := Outland.flood(w, h, blocked, sp)
	for sn in spawns:
		var s := Vector2i(int(spawns[sn][0]), int(spawns[sn][1]))
		if s.x < 0 or s.y < 0 or s.x >= w or s.y >= h or seen[s.y * w + s.x] == 0: out.append("spawn %s unreachable" % sn)
	var ei := 0
	for e in def.get("exits", []):
		ei += 1
		var hit := false
		for y in range(int(e["y"]), int(e["y"]) + int(e.get("h", 1))):
			for x in range(int(e["x"]), int(e["x"]) + int(e.get("w", 1))):
				if x >= 0 and y >= 0 and x < w and y < h and seen[y * w + x] == 1: hit = true
		if not hit: out.append("exit %d unreachable" % ei)
	var pi := 0
	for pd in props:
		pi += 1
		if pd.has("if"): continue
		var important: bool = pd.has("to")
		var inter: bool = pd.has("door") or pd.has("container") or pd.has("use") or pd.has("dialogue") or pd.has("text") or DB.props.get(String(pd.get("prop", "")), {}).has("container")
		if not important and (lenient or not inter): continue
		var ok := false
		for t in _tiles(man, pd):
			if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h: continue
			if seen[t.y * w + t.x] == 1: ok = true
			for n in MapGen.neighbors(t):
				if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and seen[n.y * w + n.x] == 1: ok = true
		if not ok: out.append("prop %d (%s at %d,%d) unreachable" % [pi, pd.get("prop", "door"), int(pd["x"]), int(pd["y"])])
	if not lenient:
		var ai := 0
		for ad in def.get("actors", []):
			ai += 1
			var t := Vector2i(int(ad["x"]), int(ad["y"]))
			if t.x < 0 or t.y < 0 or t.x >= w or t.y >= h or seen[t.y * w + t.x] == 0: out.append("actor %d (%s at %d,%d) unreachable" % [ai, ad.get("tpl", "?"), t.x, t.y])
	return out

static func _tiles(man: Dictionary, pd: Dictionary) -> Array:
	var nm := String(pd.get("prop", ""))
	if int(pd.get("r", 0)) == 1 and man.has(nm + "_r"): nm += "_r"
	var s: Array = man.get(nm, {}).get("size", [1, 1])
	var out: Array = []
	for dy in int(s[1]):
		for dx in int(s[0]): out.append(Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy))
	return out

static func ascii(def: Dictionary) -> String:
	## Text picture of a definition for tests and debugging: # wall, + door, letters = props, @ actors, digits = floors.
	var w := int(def["w"])
	var h := int(def["h"])
	var g: Array = []
	var fk: Dictionary = def.get("floor_key", {})
	var soft := {}
	var k := 0
	for ch in fk:
		soft[ch] = [".", ",", ":", "-", "=", "~", "_", ";", "'", "`"][k % 10]
		k += 1
	for y in h:
		var row: Array = []
		for x in w:
			var c := String(soft.get(String(def["floor"][y])[x], " "))
			var wrow := String(def["walls"][y]) if y < (def.get("walls", []) as Array).size() else ""
			if x < wrow.length() and String(def.get("wall_key", {}).get(wrow[x], "")) != "": c = "#"
			row.append(c)
		g.append(row)
	var man: Dictionary = DB.manifests["props"]
	for pd in def.get("props", []):
		if pd.has("door"): g[int(pd["y"])][int(pd["x"])] = "+"; continue
		var nm := String(pd.get("prop", ""))
		var c := nm.trim_prefix("w_").trim_prefix("t_").substr(0, 1)
		var sol: bool = bool(pd.get("solid", DB.props.get(nm, {}).get("solid", not pd.get("flat", false))))
		c = c.to_upper() if sol else c.to_lower()
		if pd.has("to"): c = "!"
		for t in _tiles(man, pd):
			if t.x >= 0 and t.y >= 0 and t.x < w and t.y < h: g[t.y][t.x] = c
	for ad in def.get("actors", []): g[int(ad["y"])][int(ad["x"])] = "@"
	var sp: Array = def.get("spawns", {}).get("default", [0, 0])
	g[int(sp[1])][int(sp[0])] = "$"
	var s := ""
	for y in h: s += "".join(PackedStringArray(g[y])) + "\n"
	return s

# ================================================================ the map builder (the runtime sibling of tools/maplib.py)
class B extends RefCounted:
	const FLAT := ["water_puddle", "blood_stain", "crater", "bridge_plank", "stairs_down", "ladder_down", "hatch_open", "hatch_closed"]
	const NON_SOLID := ["grass_tuft", "mushroom_glow", "bush_dry", "bone_pile", "stairs_up", "ladder_up", "corpse_bag", "grave_marker", "chair"]
	const LIGHTS := {
		"campfire": {"color": "#ff9a4a", "r": 7, "e": 1.1, "flicker": 0.35, "z": 0.4, "always": true},
		"fire_barrel": {"color": "#ff9a4a", "r": 6, "e": 1.0, "flicker": 0.35, "always": true},
		"lamp_post": {"color": "#ffcf8a", "r": 8, "flicker": 0.05, "z": 3.6},
		"lamp_floor": {"color": "#ffd9a0", "r": 5, "e": 0.9, "z": 1.5},
		"lamp_bunker": {"color": "#ffe9b0", "r": 6, "e": 0.9, "flicker": 0.08, "z": 2.2},
		"barrel_toxic": {"color": "#6dff5a", "r": 3.5, "e": 0.7, "flicker": 0.1, "z": 0.6, "always": true},
		"desk_terminal": {"color": "#5aff8a", "r": 3, "e": 0.6, "flicker": 0.12, "always": true},
		"console": {"color": "#5aff8a", "r": 3, "e": 0.5, "flicker": 0.1, "always": true},
		"server_rack": {"color": "#6ab0ff", "r": 2.5, "e": 0.4, "flicker": 0.2, "z": 1.2, "always": true},
		"specimen_tank": {"color": "#5affb0", "r": 4, "e": 0.8, "flicker": 0.05, "z": 1.2, "always": true}}
	var w := 0
	var h := 0
	var fl: Array = []            # floor id per tile
	var wl: Array = []            # wall material per tile, "" = none
	var props: Array = []
	var actors: Array = []
	var zones: Array = []
	var triggers: Array = []
	var patrols: Array = []       # who walks a round (scripts/world/ext/patrol.gd)
	var spawns := {}
	var keep := {}                # tiles that stay free of solid things: streets, paths, door fronts
	var used := {}                # tiles that hold a prop or an actor
	var hard := {}                # tiles blocked by a solid prop
	var rng := RandomNumberGenerator.new()
	var man: Dictionary = {}
	var soil: Array = []          # floors that plants may stand on
	var margin := 1               # the outermost ring belongs to the exits
	var cold := false             # a snow region
	const WINTER := {"tree_oak": "tree_oak_winter", "tree_beech": "tree_oak_winter", "tree_willow": "tree_oak_winter", "tree_birch": "tree_birch_winter", "tree_apple": "tree_birch_winter", "tree_acacia": "tree_birch_winter", "tree_sapling": "tree_birch_winter"}
	var _has := {}
	var gn: Array = []            # the noise fields of the ground (Outland carries them on beyond the edge)

	func setup(pw: int, ph: int, rng_seed: int, floor_id: String) -> void:
		w = pw; h = ph
		rng.seed = rng_seed
		man = DB.manifests["props"]
		fl.resize(w * h); fl.fill(floor_id)
		wl.resize(w * h); wl.fill("")

	# ---------------- floors
	func inb(x: int, y: int) -> bool: return x >= 0 and y >= 0 and x < w and y < h
	func f(x: int, y: int) -> String: return String(fl[y * w + x]) if inb(x, y) else ""
	func setf(x: int, y: int, floor_id: String, kp := false) -> void:
		if not inb(x, y): return
		fl[y * w + x] = floor_id
		if kp: keep[Vector2i(x, y)] = true
	func fill(x: int, y: int, fw: int, fh: int, floor_id: String, kp := false) -> void:
		for j in range(y, y + fh):
			for i in range(x, x + fw): setf(i, j, floor_id, kp)
	func disc(cx: float, cy: float, r: float, floor_id: String, kp := false) -> void:
		for j in range(int(cy - r) - 1, int(cy + r) + 2):
			for i in range(int(cx - r) - 1, int(cx + r) + 2):
				if Vector2(i + 0.5 - cx, j + 0.5 - cy).length() <= r: setf(i, j, floor_id, kp)
	func road(pts: Array, floor_id: String, width := 2) -> void:
		## Axis-aligned polyline of the given width; its tiles are kept free.
		for k in pts.size() - 1:
			var a: Vector2i = pts[k]
			var c: Vector2i = pts[k + 1]
			var lo := -((width - 1) / 2)
			for j in range(mini(a.y, c.y) + lo, maxi(a.y, c.y) + lo + width):
				for i in range(mini(a.x, c.x) + lo, maxi(a.x, c.x) + lo + width): setf(i, j, floor_id, true)
	func keep_rect(x: int, y: int, kw: int, kh: int) -> void:
		for j in range(y, y + kh):
			for i in range(x, x + kw): keep[Vector2i(i, j)] = true

	# ---------------- walls and buildings
	func wall(x0: int, y0: int, x1: int, y1: int, mat: String) -> void:
		for j in range(mini(y0, y1), maxi(y0, y1) + 1):
			for i in range(mini(x0, x1), maxi(x0, x1) + 1):
				if inb(i, j): wl[j * w + i] = mat
	func box(x: int, y: int, bw: int, bh: int, mat: String) -> void:
		wall(x, y, x + bw - 1, y, mat); wall(x, y + bh - 1, x + bw - 1, y + bh - 1, mat)
		wall(x, y, x, y + bh - 1, mat); wall(x + bw - 1, y, x + bw - 1, y + bh - 1, mat)
	func gap(x: int, y: int) -> void:
		if inb(x, y):
			wl[y * w + x] = ""
			keep[Vector2i(x, y)] = true
	func is_wall(x: int, y: int) -> bool: return inb(x, y) and String(wl[y * w + x]) != ""
	func door(x: int, y: int, type := "wood", opts := {}) -> Dictionary:
		wl[y * w + x] = ""
		var d := {"type": type}
		var pd := {"x": x, "y": y, "door": d}
		for k in opts:
			if ["open", "lock", "key", "req", "req_fail"].has(k): d[k] = opts[k]
			else: pd[k] = opts[k]
		props.append(pd)
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: keep[Vector2i(x, y) + o] = true
		used[Vector2i(x, y)] = true
		return pd

	# ---------------- props
	func has(prop: String) -> bool:
		if prop == "": return false
		if not _has.has(prop):
			var ok: bool = man.has(prop)
			if ok:
				var p := "res://assets/props/%s" % prop
				ok = ResourceLoader.exists(p + ".png") or ResourceLoader.exists(p + ".webp") or FileAccess.file_exists(p + ".png") or FileAccess.file_exists(p + ".webp")
			_has[prop] = ok
		return _has[prop]
	func first(prop) -> String:
		## A prop id or a list of alternatives: the first one that exists. In the snow a leafy tree is one without leaves.
		if prop is String: return _bare(prop) if has(prop) else ""
		for p in prop:
			if has(String(p)): return _bare(String(p))
		return ""
	func _bare(nm: String) -> String:
		if not cold or not nm.begins_with("tree_"): return nm
		for k in WINTER:
			if nm.begins_with(k): return WINTER[k]
		return nm
	func size(prop: String, r := 0) -> Vector2i:
		var n := prop + "_r" if r == 1 and man.has(prop + "_r") else prop
		var s: Array = man.get(n, {}).get("size", [1, 1])
		return Vector2i(int(s[0]), int(s[1]))
	func is_solid(prop: String, extra: Dictionary) -> bool:
		if extra.has("solid"): return bool(extra["solid"])
		var d: Dictionary = DB.props.get(prop, {})
		if d.has("solid"): return bool(d["solid"])
		return not (NON_SOLID.has(prop) or FLAT.has(prop))
	func tile_ok(t: Vector2i, on_keep := false) -> bool:
		if t.x < margin or t.y < margin or t.x >= w - margin or t.y >= h - margin: return false
		if String(wl[t.y * w + t.x]) != "" or used.has(t): return false
		var ft := String(fl[t.y * w + t.x])
		if ft == "" or ft == "water" or ft == "toxic": return false
		return on_keep or not keep.has(t)
	func can(prop: String, x: int, y: int, r := 0, on_keep := false) -> bool:
		var s := size(prop, r)
		for dy in s.y:
			for dx in s.x:
				if not tile_ok(Vector2i(x + dx, y + dy), on_keep): return false
		return true
	func put(prop, x: int, y: int, r := 0, extra := {}, on_keep := false) -> Dictionary:
		## Places a prop when it exists and its footprint is free; returns its definition or {}.
		var nm := first(prop)
		if nm == "": return {}
		if r == 1 and not man.has(nm + "_r"): r = 0
		var sol := is_solid(nm, extra)
		if not can(nm, x, y, r, on_keep): return {}
		var pd := {"prop": nm, "x": x, "y": y}
		if r == 1: pd["r"] = 1
		if FLAT.has(nm): pd["flat"] = true
		elif not sol and not DB.props.get(nm, {}).has("solid"): pd["solid"] = false
		if LIGHTS.has(nm): pd["light"] = (LIGHTS[nm] as Dictionary).duplicate()
		for k in extra:
			if k != "solid" or bool(extra[k]) != bool(DB.props.get(nm, {}).get("solid", not FLAT.has(nm))): pd[k] = extra[k]
		props.append(pd)
		var s := size(nm, r)
		for dy in s.y:
			for dx in s.x:
				var t := Vector2i(x + dx, y + dy)
				used[t] = true
				if sol: hard[t] = true
		return pd
	func raw(pd: Dictionary) -> void:
		## A40: a prop exactly where the caller says, keep tiles or not (doors, railings and furniture of a building shell).
		props.append(pd)
		var t0 := Vector2i(int(pd["x"]), int(pd["y"]))
		if pd.has("door"):
			if inb(t0.x, t0.y): wl[t0.y * w + t0.x] = ""
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: keep[t0 + o] = true
			used[t0] = true
			return
		var nm := String(pd.get("prop", ""))
		var sol := bool(pd.get("solid", false))
		var s := Vector2i(1, 1)
		if nm != "":
			if int(pd.get("r", 0)) == 1 and not man.has(nm + "_r"): pd.erase("r")
			if LIGHTS.has(nm) and not pd.has("light"): pd["light"] = (LIGHTS[nm] as Dictionary).duplicate()
			if FLAT.has(nm): pd["flat"] = true
			sol = is_solid(nm, pd)
			if not sol and not pd.has("solid") and not FLAT.has(nm) and not DB.props.get(nm, {}).has("solid"): pd["solid"] = false
			s = size(nm, int(pd.get("r", 0)))
		for dy in s.y:
			for dx in s.x:
				var t := t0 + Vector2i(dx, dy)
				used[t] = true
				if sol and not pd.has("zb"): hard[t] = true
	func stamp(st: Dictionary) -> void:
		## A40: walls, floors, doors and zones of a building shell (Buildings.stamp()); nothing else may stand on its footprint.
		for e in st["floors"]:
			if not inb(int(e[0]), int(e[1])): continue
			setf(int(e[0]), int(e[1]), String(e[2]), true)
			wl[int(e[1]) * w + int(e[0])] = ""
		for e in st["walls"]:
			if inb(int(e[0]), int(e[1])): wl[int(e[1]) * w + int(e[0])] = String(e[2])
		for pd in st["props"]: raw(pd)
		for z in st["zones"]: zones.append(z)
		var r: Rect2i = st["rect"]
		keep_rect(r.position.x, r.position.y, r.size.x, r.size.y)
	func rect_free(r: Rect2i, pad := 0) -> bool:
		## True when nothing stands in the rectangle (grown by pad) and it lies inside the map.
		for y in range(r.position.y - pad, r.end.y + pad):
			for x in range(r.position.x - pad, r.end.x + pad):
				var t := Vector2i(x, y)
				if x < margin + 1 or y < margin + 1 or x >= w - margin - 1 or y >= h - margin - 1: return false
				if String(wl[y * w + x]) != "" or used.has(t): return false
				var ft := String(fl[y * w + x])
				if ft == "" or ft == "water" or ft == "toxic": return false
		return true
	func unput(pd: Dictionary) -> void:
		## Takes back a prop placed by put().
		props.erase(pd)
		var s := size(String(pd["prop"]), int(pd.get("r", 0)))
		for dy in s.y:
			for dx in s.x:
				var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
				used.erase(t); hard.erase(t)
	func light(x: int, y: int, color := "#ffc070", r := 5.0, e := 0.9) -> void:
		props.append({"x": x, "y": y, "solid": false, "light": {"color": color, "r": r, "e": e, "flicker": 0.05}})
	func walk(t: Vector2i) -> bool:
		if not inb(t.x, t.y) or String(wl[t.y * w + t.x]) != "" or hard.has(t): return false
		var ft := String(fl[t.y * w + t.x])
		return ft != "" and ft != "water"
	func actor(tpl: String, x: int, y: int, extra := {}) -> Dictionary:
		if not DB.actors.has(tpl) or not inb(x, y): return {}
		var t := Vector2i(x, y)
		if not walk(t) or used.has(t):
			var found := false
			for n in MapGen.neighbors(t) + [Vector2i(x + 2, y), Vector2i(x - 2, y), Vector2i(x, y + 2), Vector2i(x, y - 2)]:
				if walk(n) and not used.has(n) and n.x >= margin and n.y >= margin and n.x < w - margin and n.y < h - margin:
					t = n; found = true; break
			if not found: return {}
		var ad := {"tpl": tpl, "x": t.x, "y": t.y}
		ad.merge(extra, true)
		actors.append(ad)
		used[t] = true
		return ad
	func row(prop, x: int, y: int, dx: int, dy: int, n: int, r := 0, extra := {}) -> int:
		var c := 0
		for k in n:
			if not put(prop, x + dx * k, y + dy * k, r, extra.duplicate()).is_empty(): c += 1
		return c
	func fence(x0: int, y0: int, x1: int, y1: int, prop: String, gaps := {}) -> void:
		## Straight fence between two tiles (axis aligned). gaps: tiles left open. Long pieces step by their length.
		if not has(prop): prop = "fence_wood"
		var along_x := y0 == y1
		var r := 0
		var s := size(prop, 0)
		if s == Vector2i(1, 1): r = 0 if along_x else 1
		elif along_x != (s.x > s.y): r = 1
		s = size(prop, r)
		var len := s.x if along_x else s.y
		var a := mini(x0, x1) if along_x else mini(y0, y1)
		var e := maxi(x0, x1) if along_x else maxi(y0, y1)
		var p := a
		while p + len - 1 <= e:
			var t := Vector2i(p, y0) if along_x else Vector2i(x0, p)
			var open := false
			for k in len:
				if gaps.has(t + (Vector2i(k, 0) if along_x else Vector2i(0, k))): open = true
			if not open: put(prop, t.x, t.y, r, {}, true)
			p += len
	func yard(x: int, y: int, yw: int, yh: int, prop: String, gaps := {}) -> void:
		fence(x, y, x + yw - 1, y, prop, gaps); fence(x, y + yh - 1, x + yw - 1, y + yh - 1, prop, gaps)
		fence(x, y + 1, x, y + yh - 2, prop, gaps); fence(x + yw - 1, y + 1, x + yw - 1, y + yh - 2, prop, gaps)
	func pick(table: Array) -> String:
		## Weighted pick from [[prop, weight]..] among the props that exist.
		var total := 0.0
		for e in table:
			if has(String(e[0])): total += float(e[1])
		if total <= 0.0: return ""
		var v := rng.randf() * total
		for e in table:
			if not has(String(e[0])): continue
			v -= float(e[1])
			if v <= 0.0: return String(e[0])
		return ""
	func scatter(table: Array, n: int, rect: Rect2i, floors: Array = [], extra := {}) -> int:
		## n props from a weighted table on free tiles of the given floors: only for nature and rubble.
		var c := 0
		var tries := 0
		while c < n and tries < n * 25:
			tries += 1
			var nm := pick(table)
			if nm == "": break
			var x := rng.randi_range(rect.position.x, rect.end.x - 1)
			var y := rng.randi_range(rect.position.y, rect.end.y - 1)
			if not floors.is_empty() and not floors.has(f(x, y)): continue
			if not put(nm, x, y, rng.randi() % 2, extra.duplicate()).is_empty(): c += 1
		return c

	# ---------------- reachability
	func reach(from: Vector2i) -> Dictionary:
		var seen := {}
		if not walk(from): return seen
		seen[from] = true
		var q: Array = [from]
		var i := 0
		while i < q.size():
			var cur: Vector2i = q[i]
			i += 1
			for n in MapGen.neighbors(cur):
				if not seen.has(n) and walk(n):
					seen[n] = true
					q.append(n)
		return seen
	func prune(from: Vector2i) -> void:
		## Drops actors that stand where the spawn cannot walk to and containers nobody can reach.
		var seen := reach(from)
		for i in range(actors.size() - 1, -1, -1):
			if not seen.has(Vector2i(int(actors[i]["x"]), int(actors[i]["y"]))): actors.remove_at(i)
		for i in range(props.size() - 1, -1, -1):
			var pd: Dictionary = props[i]
			if pd.has("door") or pd.has("to") or not pd.has("prop"): continue
			if not (pd.has("container") or pd.has("use") or pd.has("text") or DB.props.get(String(pd["prop"]), {}).has("container")): continue
			var s := size(String(pd["prop"]), int(pd.get("r", 0)))
			var ok := false
			for dy in s.y:
				for dx in s.x:
					var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
					if seen.has(t): ok = true
					for n in MapGen.neighbors(t):
						if seen.has(n): ok = true
			if not ok: unput(pd)

	func load_def(def: Dictionary, rng_seed: int) -> void:
		## Takes over a finished definition (e.g. of MapGen) so that more can be placed on it.
		setup(int(def["w"]), int(def["h"]), rng_seed, "")
		var fk: Dictionary = def.get("floor_key", {})
		var wk: Dictionary = def.get("wall_key", {})
		for y in h:
			var row := String(def["floor"][y])
			var wrow := String(def["walls"][y]) if y < (def.get("walls", []) as Array).size() else ""
			for x in w:
				fl[y * w + x] = String(fk.get(row[x], "")) if x < row.length() else ""
				wl[y * w + x] = String(wk.get(wrow[x], "")) if x < wrow.length() else ""
		props = def.get("props", [])
		actors = def.get("actors", [])
		zones = def.get("zones", [])
		spawns = def.get("spawns", {})
		for pd in props:
			var nm := String(pd.get("prop", ""))
			var sol: bool = bool(pd.get("solid", DB.props.get(nm, {}).get("solid", not pd.get("flat", false))))
			var s := size(nm, int(pd.get("r", 0)))
			for dy in s.y:
				for dx in s.x:
					var t := Vector2i(int(pd["x"]) + dx, int(pd["y"]) + dy)
					used[t] = true
					if sol: hard[t] = true
		for ad in actors: used[Vector2i(int(ad["x"]), int(ad["y"]))] = true

	# ---------------- output
	func to_def(meta: Dictionary) -> Dictionary:
		var letters := "abcdefghijklmnopqrstuvwxyz"
		var code := {}
		var fkey := {}
		var rows: Array = []
		var wrows: Array = []
		var wkey := {}
		for y in h:
			var s := ""
			var ws := ""
			for x in w:
				var ft := String(fl[y * w + x])
				if ft == "": s += " "
				else:
					if not code.has(ft):
						code[ft] = letters[code.size()]
						fkey[code[ft]] = ft
					s += String(code[ft])
				var wm := String(wl[y * w + x])
				if wm == "": ws += "."
				else:
					var ch := String(WALL_CH.get(wm, "C"))
					wkey[ch] = wm
					ws += ch
			rows.append(s)
			wrows.append(ws.rstrip("."))                 # the engine reads a short row as "no wall": saves a fifth of the definition
		var def := {"w": w, "h": h}
		def.merge(meta, true)
		def.merge({"floor_key": fkey, "floor": rows, "wall_key": wkey, "walls": wrows, "zones": zones, "props": props, "actors": actors,
			"exits": [{"x": 0, "y": 0, "w": w, "h": 1, "to": "world"}, {"x": 0, "y": h - 1, "w": w, "h": 1, "to": "world"},
				{"x": 0, "y": 1, "w": 1, "h": h - 2, "to": "world"}, {"x": w - 1, "y": 1, "w": 1, "h": h - 2, "to": "world"}],
			"spawns": spawns, "triggers": triggers}, true)
		if triggers.is_empty(): def.erase("triggers")
		if not patrols.is_empty(): def["patrols"] = patrols
		if def.get("outdoor", false):                    # for scripts/systems/borders.gd: an edge with a road or a kept yard on it stays a way out
			var busy := {"n": false, "e": false, "s": false, "w": false}
			for t in keep:
				if t.y <= 1: busy["n"] = true
				if t.x <= 1: busy["w"] = true
				if t.y >= h - 2: busy["s"] = true
				if t.x >= w - 2: busy["e"] = true
			def["edge_busy"] = busy
			if not gn.is_empty(): def["gn"] = gn
			var ways: Array = []                          # the roads that reach an edge: Outland leads them on
			for e in ["n", "e", "s", "w"]:
				var run := 0
				var span := w if e == "n" or e == "s" else h
				for i in span + 1:
					var t: Vector2i = {"n": Vector2i(i, 0), "s": Vector2i(i, h - 1), "w": Vector2i(0, i), "e": Vector2i(w - 1, i)}[e]
					if i < span and keep.has(t): run += 1
					else:
						if run > 0: ways.append({"e": e, "p": i - run, "n": run})
						run = 0
			if not def.has("ways"): def["ways"] = ways
		for z in zones:                                  # A40: building shells need their map extension (scripts/world/ext/shells.gd)
			if String(z.get("roof", "")).begins_with("tb_"):
				Buildings.hook(def)
				break
		return def

# ================================================================ shared pieces of the generators
static func _floor_ok(fid: String) -> bool:
	var p := "res://assets/floors/%s" % fid
	if not (ResourceLoader.exists(p + ".webp") or ResourceLoader.exists(p + ".png") or FileAccess.file_exists(p + ".webp") or FileAccess.file_exists(p + ".png")): return false
	var cm: Dictionary = (load("res://scripts/world/map_view.gd") as Script).get_script_constant_map()
	return not cm.has("FLOOR_ORDER") or (cm["FLOOR_ORDER"] as Array).has(fid)

static func _floor(want, fallback: String) -> String:
	## The first floor of `want` (id or list) that the engine can draw.
	if want is String: return want if _floor_ok(want) else fallback
	for fid in want:
		if _floor_ok(String(fid)): return String(fid)
	return fallback

static func biome_id(c: Dictionary) -> String:
	var bid := String(c.get("biome", DB.regions.get(String(c.get("region", "")), {}).get("biome", "wasteland")))
	return bid if DB.sites["biomes"].has(bid) or DB.biomes.has(bid) else "wasteland"

static func biome(c: Dictionary) -> Dictionary:
	## The biome of a place: data/biomes.json with the region's own overrides (MapGen.biome_data of A15: the Ash Plains are
	## plains under ash), the built-in table of data/sites.json as fallback; only floors the engine can draw.
	var bid := biome_id(c)
	var fb: Dictionary = DB.sites["biomes"].get(bid, DB.sites["biomes"]["wasteland"])
	var src: Dictionary = DB.biomes.get(bid, {}) if DB.biomes.get(bid) is Dictionary else {}
	var mg = load("res://scripts/systems/mapgen.gd")
	if mg != null and mg.has_method("biome_data"):
		var bd = mg.biome_data(String(c.get("region", "")), {"biome": bid} if c.has("biome") else {})
		if bd is Dictionary and String(bd.get("id", "")) == bid: src = bd
	var out := {"id": bid}
	var ground: Array = []
	for e in src.get("ground", []):
		if e is Array and e.size() >= 2 and _floor_ok(String(e[0])): ground.append(e)
	if ground.is_empty():
		for e in fb["ground"]:
			if _floor_ok(String(e[0])): ground.append(e)
	if ground.is_empty(): ground = [["dirt", 1]]
	out["ground"] = ground
	out["path"] = _floor([src.get("path", ""), fb.get("path", "gravel")], "gravel")
	for k in ["trees", "bushes", "rocks"]:
		out[k] = src[k] if src.get(k) is Array and not (src[k] as Array).is_empty() else fb.get(k, [])
	out["snow"] = bool(src.get("snow", false))
	out["tree_density"] = float(src.get("tree_density", fb.get("tree_density", 0.02)))
	out["bush_density"] = float(src.get("bush_density", fb.get("bush_density", 0.03)))
	out["rock_density"] = float(src.get("rock_density", 0.012))
	return out

static func _start(loc_id: String, c: Dictionary, W: int, H: int, attempt: int) -> Dictionary:
	## Common beginning: builder, biome ground. Returns {b, bio}.
	var bio := biome(c)
	var b := B.new()
	b.setup(W, H, seed_of(loc_id, attempt), String(bio["ground"][0][0]))
	b.cold = bool(bio.get("snow", false))
	var g: Array = bio["ground"]
	for e in g: b.soil.append(String(e[0]))
	if g.size() > 1:
		# The first ground of the biome is the base. Of the others a place shows at most three, each as a few large
		# patches of its own whose share of the area follows its weight: grounds lie beside each other as areas, not
		# tile by tile. (Two numbers are drawn from the builder's dice, as before, so that everything placed
		# afterwards stays where it was.)
		var s1 := int(b.rng.randi() & 0x7fffffff)
		var s2 := int(b.rng.randi() & 0x7fffffff)
		var dice := RandomNumberGenerator.new()
		dice.seed = s2
		var cand: Array = range(1, g.size())
		var chosen: Array = []
		while chosen.size() < 3 and not cand.is_empty():
			var sum := 0.0
			for k in cand: sum += float(g[k][1])
			var roll := dice.randf() * sum
			var hit: int = cand[-1]
			for k in cand:
				roll -= float(g[k][1])
				if roll <= 0.0:
					hit = k
					break
			cand.erase(hit)
			chosen.append(hit)
		chosen.sort()
		var total := float(g[0][1])
		for k in chosen: total += float(g[k][1])
		var vals := PackedFloat32Array()
		vals.resize(W * H)
		for ci in chosen.size():
			var k: int = chosen[ci]
			var nz := FastNoiseLite.new()
			nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			nz.seed = (s1 + 977 * (ci + 1)) & 0x7fffffff
			nz.frequency = 0.04 if ci < 2 else 0.055
			nz.fractal_octaves = 2
			for y in H:
				for x in W: vals[y * W + x] = nz.get_noise_2d(x, y)
			var sorted := vals.duplicate()
			sorted.sort()
			var share := clampf(float(g[k][1]) / total, 0.0, 0.9)
			var th: float = sorted[clampi(int((1.0 - share) * W * H), 0, W * H - 1)]
			for i in W * H:
				if vals[i] > th: b.fl[i] = String(g[k][0])
			b.gn.append({"s": nz.seed, "f": nz.frequency, "o": 2, "th": th, "fl": String(g[k][0])})
	return {"b": b, "bio": bio}

static func _wild(b: B, bio: Dictionary, skip: Rect2i, mult := 1.0) -> void:
	## Trees, bushes and rocks of the biome on soil outside `skip` (the planned area), trees in groves.
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; nz.seed = int(b.rng.randi() & 0x7fffffff); nz.frequency = 0.09
	var td := float(bio["tree_density"]) * mult
	var bd := float(bio["bush_density"]) * mult
	var rd := float(bio["rock_density"]) * mult
	for y in range(1, b.h - 1):
		for x in range(1, b.w - 1):
			var t := Vector2i(x, y)
			if skip.has_point(t) or b.keep.has(t) or not b.soil.has(b.f(x, y)): continue
			var grove := clampf(nz.get_noise_2d(x, y) * 2.0 + 0.6, 0.0, 2.2)
			var roll := b.rng.randf()
			if roll < td * grove:
				b.put(b.pick(bio["trees"]), x, y)
			elif roll < td * grove + bd:
				b.put(b.pick(bio["bushes"]), x, y)
			elif roll < td * grove + bd + rd:
				b.put(b.pick(bio["rocks"]), x, y, b.rng.randi() % 2)

static func _style(c: Dictionary) -> Dictionary:
	## Look and people of a settlement: defaults, then the region's entry, then the owning faction's.
	var st: Dictionary = (DB.sites["styles"]["default"] as Dictionary).duplicate()
	for key in [String(c.get("region", "")), String(c.get("faction", ""))]:
		var o = DB.sites["styles"].get(key)
		if o is Dictionary:
			for k in o: st[k] = o[k]
	if c.get("style") is Dictionary:
		for k in c["style"]: st[k] = c["style"][k]
	st["street"] = _floor(st.get("street", "gravel"), "gravel")
	st["square"] = _floor(st.get("square", "cobble"), "gravel")
	st["cold"] = bool(biome(c).get("snow", false))
	return st

static func _meta(c: Dictionary, bio: Dictionary, extra := {}) -> Dictionary:
	var m := {"name": String(c.get("name", "Somewhere")), "outdoor": true, "region": String(c.get("region", "")), "biome": String(bio["id"])}
	var weather = DB.regions.get(String(c.get("region", "")), {}).get("weather")
	if c.has("biome") and DB.biomes.get(String(c["biome"]), {}).has("weather"): weather = DB.biomes[String(c["biome"])]["weather"]      # as MapGen does: no sandstorm in the snow
	if weather is Array: m["weather"] = (weather as Array).duplicate()
	m.merge(extra, true)
	return m

static func _tb_pick(b: B, role: String, side: String, max_w: int, max_h: int, want := "") -> Dictionary:
	## A40: one of the 3D building shells of data/buildings.json for this lot, or {}. want: "" = by the chance of the role in
	## data/sites.json "tb", "tb" = any that fits, or a building id. A shell is furnished by one of its own layouts.
	## In a row facing south only shells with a south door are used: their step lies one row further south, on the street,
	## and three tiles east of them stay open so that the next roof does not hide the porch.
	var tbc: Dictionary = DB.sites.get("tb", {})
	var chance := float(tbc.get("chance", {}).get(role, 0.0))
	if want == "" and (chance <= 0.0 or b.rng.randf() >= chance): return {}
	var lay := String(tbc.get("roles", {}).get(role, role))
	var clear := 3 if side == "s" else 0
	var cand: Array = []
	for id in Buildings.for_role(lay, side, max_w - clear, max_h + (2 if side == "s" else 0)):
		if want == "" or want == "tb" or want == id: cand.append(id)
	if cand.is_empty(): return {}
	var id := String(cand[b.rng.randi() % cand.size()])
	var d: Dictionary = Buildings.db()[id]
	return {"tb": id, "roof": id, "lay": lay, "w": int(d["size"][0]) + clear, "h": int(d["size"][1]) - (1 if side == "s" else 0), "door": 0, "mat": String(d.get("mat", "brick"))}

static func _shell(b: B, st: Dictionary, role: String, side: String, max_w: int, max_h: int, want_tb := "") -> Dictionary:
	## Chooses a building exterior for a role whose door is on the wanted side ("s" or "e") and that fits the lot.
	if bool(st.get("tb", true)) or want_tb != "":
		var tb := _tb_pick(b, role, side, max_w, max_h, want_tb)
		if not tb.is_empty(): return tb
	var shells: Dictionary = DB.sites["shells"]
	var roofs: Dictionary = DB.manifests["roofs"]
	var want: Array = []
	match role:
		"inn": want = ["gable_rust", "t_houseb", "t_house"]
		"shop": want = ["t_houseb", "t_fachwerkb", "t_house", "t_fachwerk", "gable_rust"]
		"clinic": want = ["t_clinic", "t_fachwerkb", "t_fachwerk", "flat_concrete"]
		"workshop", "barracks", "garage", "gatehouse", "lab", "office", "staff", "booth": want = [String(st.get("work", "flat_concrete")), "flat_concrete"]
		"hall", "chapel", "store": want = [String(st.get("public", "gable_rust")), "gable_rust", "flat_concrete", "t_houseb"]
		_:
			want = (st.get("homes", []) as Array).duplicate()
			for i in range(want.size() - 1, 0, -1):
				var j := b.rng.randi_range(0, i)
				var tmp = want[i]; want[i] = want[j]; want[j] = tmp
			want.append("flat_concrete")
	var big: bool = ["inn", "hall", "barracks", "workshop", "lab", "clinic"].has(role)
	for roof in want:
		var sh: Dictionary = shells.get(roof, {})
		if sh.is_empty(): continue
		var sd := String(sh.get("side", "any"))
		if sd != "any" and sd != side and not (roof == "gable_rust"): continue
		var sizes: Array = sh.get("sizes", [[int(sh.get("w", 0)), int(sh.get("h", 0))]])
		var order: Array = sizes.duplicate()
		if big: order.reverse()
		elif order.size() > 1 and b.rng.randf() < 0.5: order.reverse()
		for sz in order:
			var sw := int(sz[0])
			var shh := int(sz[1])
			if sw > max_w or shh > max_h or not roofs.has("%s_%dx%d" % [roof, sw, shh]): continue
			var off := int(sh.get("door", -1))
			if off < 0 or sd != side: off = (sw / 2) if side == "s" else (shh / 2)
			var mat := String(sh.get("mat", "brick"))
			if ["workshop", "garage"].has(role): mat = String(st.get("work_mat", "scrap"))
			elif role == "clinic": mat = "plaster"
			elif roof == "flat_concrete" and st.has("work_mat") and not ["scrap"].has(String(st["work_mat"])): mat = String(st["work_mat"])
			return {"roof": roof, "w": sw, "h": shh, "door": off, "mat": mat}
	return {}

static func _building(b: B, x: int, y: int, sh: Dictionary, side: String, role: String, name: String, door_opts := {}) -> Dictionary:
	## Walls, floor, roof zone and door of one building. Returns {rect, door, inward, role, name}.
	if sh.has("tb"):                                 # A40: a 3D shell; its plan says where walls and doors are
		var stp: Dictionary = Buildings.stamp(String(sh["tb"]), x, y, {"role": String(sh.get("lay", role)), "name": name, "door": door_opts,
			"zid": "z%d" % (b.zones.size() + 1), "furnish": false, "ground": String(sh.get("ground", ""))})
		b.stamp(stp)
		return {"rect": stp["rect"], "door": stp["door"], "inward": stp["inward"], "role": role, "name": name, "tb": String(sh["tb"]),
			"lay": String(stp["layout"]), "out": stp["out"], "keeper": stp["keeper"], "free": stp["free"], "inner": stp["inner"]}
	var bw := int(sh["w"])
	var bh := int(sh["h"])
	var room: Dictionary = DB.sites["rooms"].get(role, {})
	b.fill(x, y, bw, bh, _floor(room.get("floor", "wood_planks"), "wood_planks"))
	b.box(x, y, bw, bh, String(sh["mat"]))
	b.keep_rect(x, y, bw, 1); b.keep_rect(x, y + bh - 1, bw, 1); b.keep_rect(x, y, 1, bh); b.keep_rect(x + bw - 1, y, 1, bh)
	var d := Vector2i(x + int(sh["door"]), y + bh - 1) if side == "s" else Vector2i(x + bw - 1, y + int(sh["door"]))
	var inward := Vector2i(0, -1) if side == "s" else Vector2i(-1, 0)
	if side == "n":
		d = Vector2i(x + int(sh["door"]), y); inward = Vector2i(0, 1)
	var dtype := "metal" if ["concrete", "bunker", "scrap"].has(String(sh["mat"])) else "wood"
	b.door(d.x, d.y, dtype, door_opts)
	b.keep[d + inward * 2] = true
	b.keep[d - inward * 2] = true
	var z := {"id": "z%d" % (b.zones.size() + 1), "x": x, "y": y, "w": bw, "h": bh, "name": name}
	if String(sh.get("roof", "")) != "": z["roof"] = sh["roof"]
	b.zones.append(z)
	return {"rect": Rect2i(x, y, bw, bh), "door": d, "inward": inward, "role": role, "name": name}

static func _inner_ok(b: B, r: Rect2i, from: Vector2i) -> bool:
	## True when every free tile inside the building can still be walked to from the door.
	var seen := {from: true}
	var q: Array = [from]
	var i := 0
	while i < q.size():
		var cur: Vector2i = q[i]
		i += 1
		for n in [cur + Vector2i(1, 0), cur + Vector2i(-1, 0), cur + Vector2i(0, 1), cur + Vector2i(0, -1)]:
			if seen.has(n) or not r.has_point(n) or b.hard.has(n): continue
			seen[n] = true
			q.append(n)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			if not b.hard.has(t) and not seen.has(t): return false
	return true

static func _furnish(b: B, info: Dictionary, danger := 1, scale := 1.0) -> Dictionary:
	## Furniture of data/sites.json "rooms" along the walls of a building. Returns info with "keeper" (tile for the
	## person who works here) and "free" (a quiet tile inside, e.g. where a resident sleeps).
	if info.has("tb"):                               # A40: a 3D shell brings its own furniture (data/buildings.json layouts)
		var r0: Rect2i = info["rect"]
		for pd in Buildings.furniture(String(info["tb"]), r0.position.x, r0.position.y, {"layout": String(info["lay"]), "rng": b.rng, "scale": scale, "danger": danger}):
			b.raw(pd)
		b.keep_rect(r0.position.x, r0.position.y, r0.size.x, r0.size.y)
		return info
	var r: Rect2i = info["rect"]
	var inner := Rect2i(r.position + Vector2i(1, 1), r.size - Vector2i(2, 2))
	var d: Vector2i = info["door"]
	var inw: Vector2i = info["inward"]
	var din := d + inw
	var room: Dictionary = DB.sites["rooms"].get(String(info["role"]), {})
	var prev := {}
	var keeper := Vector2i(-1, -1)
	for it in room.get("items", []):
		var o: Dictionary = it[2] if it.size() > 2 else {}
		if o.has("opt") and b.rng.randf() > float(o["opt"]) * scale: continue
		var nm := b.first(it[0])
		if nm == "": continue
		var extra := {}
		for k in o:
			if k == "c": extra["container"] = {"loot": o["c"]}
			elif k == "lock":
				if extra.has("container"): extra["container"]["lock"] = int(o["lock"]) + 5 * (danger - 1)
				else: extra["container"] = {"lock": int(o["lock"]) + 5 * (danger - 1)}
			elif k != "opt" and k != "n" and k != "flip": extra[k] = o[k]
		if extra.has("container") and not (extra["container"] as Dictionary).has("loot"):
			var dl = DB.props.get(nm, {}).get("container", {}).get("loot", "")
			if String(dl) != "": extra["container"]["loot"] = dl
		var side := String(it[1])
		var placed := {}
		if side == "bar":
			keeper = _bar(b, inner, inw, nm)
			continue
		elif side == "on":
			if not prev.is_empty():
				var pd := {"prop": nm, "x": int(prev["x"]), "y": int(prev["y"]), "zb": 6}
				if not DB.props.get(nm, {}).has("solid"): pd["solid"] = false
				b.props.append(pd)
			continue
		elif side == "t":
			if prev.is_empty(): continue
			var ps := b.size(String(prev["prop"]), int(prev.get("r", 0)))
			var cand: Array = []
			for dy in range(-1, ps.y + 1):
				for dx in range(-1, ps.x + 1):
					if (dx == -1 or dx == ps.x) != (dy == -1 or dy == ps.y):
						var t := Vector2i(int(prev["x"]) + dx, int(prev["y"]) + dy)
						if inner.has_point(t) and b.tile_ok(t, false): cand.append(t)
			if cand.is_empty(): continue
			var t2: Vector2i = cand[b.rng.randi() % cand.size()]
			placed = b.put(nm, t2.x, t2.y, 1 if t2.x != int(prev["x"]) and b.size(nm) == Vector2i(1, 1) and b.rng.randf() < 0.5 else 0, extra)
			if not placed.is_empty() and b.hard.has(t2) and not _inner_ok(b, inner, din):
				b.unput(placed)
			continue
		elif side == "c":
			var s := b.size(nm, 0)
			var cand: Array = []
			for y in range(inner.position.y + 1, inner.end.y - s.y):
				for x in range(inner.position.x + 1, inner.end.x - s.x):
					if b.can(nm, x, y, 0): cand.append(Vector2i(x, y))
			if cand.is_empty(): continue
			var t3: Vector2i = cand[b.rng.randi() % cand.size()]
			placed = b.put(nm, t3.x, t3.y, 0, extra)
		else:
			for ch in side:
				var rr := 0 if ch == "n" or ch == "s" else 1
				# A40: furniture pictures have a front (data/props.json "front"). "x": the plain picture faces +x, so it
				# belongs to the wall on the small-x side and the r picture to the wall on the small-y side: the opposite
				# of the old props. "y": the plain picture faces +y and the r picture shows the back: only for n and s.
				var front := String(DB.props.get(nm, {}).get("front", ""))
				if front == "y" and (ch == "w" or ch == "e"): continue
				if bool(o.get("flip", front == "x")): rr = 1 - rr
				var s := b.size(nm, rr)
				var cand: Array = []
				if ch == "n" or ch == "s":
					var yy := inner.position.y if ch == "n" else inner.end.y - s.y
					for x in range(inner.position.x, inner.end.x - s.x + 1): cand.append(Vector2i(x, yy))
				else:
					var xx := inner.position.x if ch == "w" else inner.end.x - s.x
					for y in range(inner.position.y, inner.end.y - s.y + 1): cand.append(Vector2i(xx, y))
				if b.rng.randf() < 0.5: cand.reverse()
				for t in cand:
					if b.can(nm, t.x, t.y, rr):
						placed = b.put(nm, t.x, t.y, rr, extra)
						break
				if not placed.is_empty(): break
		if placed.is_empty(): continue
		if b.hard.has(Vector2i(int(placed["x"]), int(placed["y"]))) and not _inner_ok(b, inner, din):
			b.unput(placed)
			continue
		prev = placed
	# a quiet free tile, and the keeper's place when there is no counter
	var free := Vector2i(-1, -1)
	var best := -1
	for y in range(inner.position.y, inner.end.y):
		for x in range(inner.position.x, inner.end.x):
			var t := Vector2i(x, y)
			if b.used.has(t) or b.hard.has(t) or b.keep.has(t): continue
			var sc := absi(t.x - din.x) + absi(t.y - din.y)
			if sc > best:
				best = sc; free = t
	if free.x < 0: free = din + inw
	info["free"] = free
	if keeper.x < 0:
		keeper = din + inw * 2
		if not inner.has_point(keeper) or b.hard.has(keeper): keeper = free
	info["keeper"] = keeper
	b.keep_rect(r.position.x, r.position.y, r.size.x, r.size.y)       # nothing grows through a floor
	return info

static func _bar(b: B, inner: Rect2i, inw: Vector2i, prop: String) -> Vector2i:
	## A counter one step in front of the wall opposite the door, open at one end. Returns the tile behind it.
	if inw.y != 0:                                   # door in the south (or north) wall: the bar runs along the far wall
		var back := inner.position.y if inw.y < 0 else inner.end.y - 1
		var row_y := back - inw.y
		if inner.size.y < 4 or inner.size.x < 4: return Vector2i(-1, -1)
		var x := inner.position.x
		while x + 1 <= inner.end.x - 2:
			b.put(prop, x, row_y, 0)
			x += 2
		var kx := inner.position.x + (inner.size.x - 1) / 2
		for xx in range(kx, inner.end.x): b.keep[Vector2i(xx, back)] = true
		b.keep[Vector2i(inner.end.x - 1, row_y)] = true
		return Vector2i(kx, back)
	var backx := inner.position.x if inw.x < 0 else inner.end.x - 1
	var col_x := backx - inw.x
	if inner.size.x < 4 or inner.size.y < 4: return Vector2i(-1, -1)
	var y := inner.position.y
	while y + 1 <= inner.end.y - 2:
		b.put(prop, col_x, y, 1)
		y += 2
	var ky := inner.position.y + (inner.size.y - 1) / 2
	for yy in range(ky, inner.end.y): b.keep[Vector2i(backx, yy)] = true
	b.keep[Vector2i(col_x, inner.end.y - 1)] = true
	return Vector2i(backx, ky)

static func _behind(info: Dictionary) -> int:
	## The way a keeper looks who stands at info["keeper"] behind the bar: over the counter, towards the door.
	var inw: Vector2i = info["inward"]
	return (2 if inw.y < 0 else 6) if inw.y != 0 else (0 if inw.x < 0 else 4)

static func _stall(b: B, goods: String, back: String, x: int, y: int, across := false) -> Dictionary:
	## A market stall (tools/art_market.py), 3 tiles wide and 3 deep: shelf and canvas, a tile for whoever sells, the counter.
	## It faces +y from (x, y), with `across` +x. Returns {at, face} for the seller, {} when there is no room for it.
	var suf := "_y" if across else "_x"
	for j in 4:
		for i in 3:
			var t := Vector2i(x + j, y + i) if across else Vector2i(x + i, y + j)
			if not b.inb(t.x, t.y) or b.used.has(t) or b.hard.has(t): return {}
	var c := Vector2i(x + 2, y) if across else Vector2i(x, y + 2)
	if b.put("mk_back_%s%s" % [back, suf], x, y, 0, {"name": "Market stall", "lint": false}, true).is_empty(): return {}
	b.put("mk_%s%s" % [goods, suf], c.x, c.y, 0, {"name": "Market stall", "lint": false, "see_through": true, "lit": {}}, true)
	for i in 3:
		for j in [1, 3]: b.keep[Vector2i(x + j, y + i) if across else Vector2i(x + i, y + j)] = true
	for k in range(3, 9):                                # no tree between the stall and whoever looks at the picture
		for o in range(-2, 4): b.keep[Vector2i(x + k + o - 1, y + k)] = true
	return {"at": Vector2i(x + 1, y + 1), "face": 0 if across else 2}

static func _name(b: B, st: Dictionary, female: bool) -> String:
	var nm: Dictionary = DB.sites["names"].get(String(st.get("names", "de")), DB.sites["names"]["de"])
	var firsts: Array = nm["f"] if female else nm["m"]
	return "%s %s" % [firsts[b.rng.randi() % firsts.size()], nm["sur"][b.rng.randi() % (nm["sur"] as Array).size()]]

static func _person(b: B, role: String, t: Vector2i, st: Dictionary, team: String, extra := {}) -> Dictionary:
	## A resident: actor template, name, generic dialogue and stock from data/sites.json "people".
	var pr: Dictionary = DB.sites["people"].get(role, DB.sites["people"]["settler"])
	var female := b.rng.randf() < 0.5
	var tpls: Array = pr.get("f" if female else "m", [])
	if role == "guard" or role == "watch": tpls = st.get("guard", ["caravan_guard"])
	elif role == "settler" or role == "farmer": tpls = st.get("folk_f" if female else "folk_m", tpls)
	var tpl := ""
	for i in tpls.size():
		var cand := String(tpls[(i + b.rng.randi()) % tpls.size()])
		if DB.actors.has(cand):
			tpl = cand; break
	if tpl == "": tpl = "traveller_f" if female else "traveller_m"
	var spr := String(DB.actors.get(tpl, {}).get("sprite", ""))
	if spr.ends_with("_f"): female = true
	elif spr.ends_with("_m") or spr == "tp_merchant" or spr == "tp_soldier": female = false
	var ad := {"dialogue": String(pr.get("dialogue", "generic_settler"))}
	if team != "": ad["team"] = team
	if pr.has("name"): ad["name"] = pr["name"]
	else: ad["name"] = (String(pr["title"]) + " " if pr.has("title") else "") + _name(b, st, female)
	if pr.has("barter"): ad["barter"] = (pr["barter"] as Dictionary).duplicate(true)
	ad.merge(extra, true)
	if ad.get("night") is Array and (ad["night"] as Array).is_empty(): ad.erase("night")
	return b.actor(tpl, t.x, t.y, ad)

static func _banner(b: B, c: Dictionary, st: Dictionary, x: int, y: int) -> void:
	## The banner of the owning faction (or of the region's folk); factions without their own cloth get a dyed one.
	var fac := String(c.get("faction", st.get("folk", "")))
	if fac == "": return
	var fd: Dictionary = DB.factions.get(fac, {})
	var nm := "%s banner" % String(fd.get("short", fd.get("name", "Faction")))
	if st.has("banner"): b.put(String(st["banner"]), x, y, 0, {"name": nm})
	else: b.put("banner_directorate", x, y, 0, {"name": nm, "tint": String(fd.get("colors", {}).get("main", "#8a8a84"))})

static func _lamp(b: B, st: Dictionary, x: int, y: int, lit := true) -> bool:
	var names: Array = st.get("lamp", ["w_pole_lamp", "lamp_post"]) if lit else ["w_streetlamp_broken", "lamp_post"]
	var extra := {}
	if not lit and b.first(names) == "lamp_post": extra["light"] = null
	return not b.put(names, x, y, 0, extra).is_empty()

static func _lore_id(b: B, c: Dictionary) -> String:
	## A lore entry of data/lore that fits the region ("" when there is none).
	var pool: Array = []
	for id in DB.sites["lore"].get(String(c.get("region", "")), []) + DB.sites["lore"].get("any", []):
		if DB.lore.has(id): pool.append(id)
	return "" if pool.is_empty() else String(pool[b.rng.randi() % mini(pool.size(), 5)])

static func _note(b: B, c: Dictionary, x: int, y: int, prop = "desk", name := "Papers", on_keep := false) -> bool:
	## A story note as a thing of its own; reading it files the lore entry. A box that would hold loot holds the papers instead.
	var id := _lore_id(b, c)
	if id == "": return false
	var pd := b.put(prop, x, y, 0, {"name": name, "use": "read_lore('%s')" % id}, on_keep)
	if pd.is_empty(): return false
	if DB.props.get(String(pd["prop"]), {}).has("container"): pd["container"] = null
	return true

const NOTE_ON := ["desk", "desk_terminal", "console_broken", "console", "shelf_empty", "shelf", "table", "counter", "locker", "bed"]
static func _note_in(b: B, c: Dictionary, lots: Array, name: String) -> bool:
	## A story note inside one of the buildings: on a piece of furniture that has no other use, else a bundle on the floor.
	var id := _lore_id(b, c)
	if id == "" or lots.is_empty(): return false
	var first := int(b.rng.randi() % lots.size())
	for want in NOTE_ON:
		for k in lots.size():
			var r: Rect2i = lots[(first + k) % lots.size()]["rect"]
			for pd in b.props:
				if not pd.has("prop") or String(pd["prop"]).trim_suffix("_r") != want or not r.has_point(Vector2i(int(pd["x"]), int(pd["y"]))): continue
				if pd.has("use") or pd.has("container") or pd.has("to") or pd.has("text") or pd.has("door"): continue
				pd["use"] = "read_lore('%s')" % id
				pd["name"] = name
				return true
	var at: Vector2i = lots[first].get("keeper", lots[first].get("free", Vector2i(-1, -1)))
	return not b.put("corpse_bag", at.x, at.y, 0, {"name": name, "use": "read_lore('%s')" % id}, true).is_empty()

static func _foes(c: Dictionary, rng: RandomNumberGenerator, groups: int) -> Array:
	## Groups of enemies for a place from the region's hostile encounter tables: [[tpl, ...], ...]. Honour `enemies`.
	var out: Array = []
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	if c.get("enemies") is Array and not (c["enemies"] as Array).is_empty():
		var list: Array = c["enemies"]
		for g in groups:
			var grp: Array = []
			var tpl := String(list[rng.randi() % list.size()])
			for i in 1 + rng.randi() % (1 + (danger + 1) / 2):
				if DB.actors.has(tpl): grp.append(tpl)
			out.append(grp)
		return out
	var region := String(c.get("region", ""))
	var pool: Array = []
	for eid in DB.encounters:
		var e = DB.encounters[eid]
		if not (e is Dictionary) or String(e.get("kind", "")) != "hostile": continue
		var dg := int(e.get("danger", 1))
		if dg > danger + 1 or dg < danger - 2: continue
		var reg = e.get("region", "any")
		if reg is Array and not (reg as Array).has(region): continue
		if reg is String and reg != "any" and reg != region: continue
		pool.append(e)
	if pool.is_empty(): return out
	for g in groups:
		var e: Dictionary = pool[rng.randi() % pool.size()]
		var grp: Array = []
		for a in e.get("actors", []):
			var n = a[1] if a.size() > 1 else 1
			if n is Array: n = rng.randi_range(int(n[0]), int(n[1]))
			for i in int(n):
				if DB.actors.has(String(a[0])) and grp.size() < 5: grp.append(String(a[0]))
		out.append(grp)
	return out

static func _group(b: B, grp: Array, at: Vector2i, extra := {}) -> void:
	var k := 0
	for tpl in grp:
		var o := Vector2i([0, 2, -1, 1, -2, 3][k % 6], [0, 1, 2, -2, -1, 0][k % 6])
		var tags: Array = DB.actors.get(tpl, {}).get("tags", [])
		var ex := {"wander": 3 if tags.has("animal") else 2}
		ex.merge(extra, true)
		b.actor(String(tpl), at.x + o.x, at.y + o.y, ex)
		k += 1

static func _wreck(b: B, x: int, y: int, along_x: bool, on_keep := true) -> bool:
	## A car wreck whose long side follows the road.
	var cand: Array = []
	for nm in ["w_wreck_sedan", "w_wreck_wagon_red", "w_wreck_wagon_green", "w_wreck_van_yellow", "w_wreck_burnt", "car_wreck", "t_car", "w_wreck_flipped"]:
		if not b.has(nm): continue
		for r in 2:
			if r == 1 and not b.man.has(nm + "_r"): continue
			var s := b.size(nm, r)
			if (s.x > s.y) == along_x: cand.append([nm, r])
	if cand.is_empty(): return false
	var pick: Array = cand[b.rng.randi() % cand.size()]
	return not b.put(String(pick[0]), x, y, int(pick[1]), {}, on_keep).is_empty()

# ================================================================ settlements and towns
const INN_NAMES := ["The Last Kettle", "The Tin Stag", "The Crooked Lamp", "The Warm Brick", "The Salt Spoon", "The Patient Mule", "The Mended Boot", "The Quiet Bell",
	"The Dry Well", "The Ninth Hour", "The Coal Canary", "The Lantern and Rope", "The Three Rations", "The Open Door"]
const ROLE_NAMES := {"shop": "General store", "clinic": "Clinic", "workshop": "Workshop", "hall": "Council hall", "barracks": "Guard house", "chapel": "Ember chapel", "store": "Storehouse"}

static func _lot_name(b: B, st: Dictionary, role: String) -> String:
	if role == "inn": return INN_NAMES[b.rng.randi() % INN_NAMES.size()]
	if ROLE_NAMES.has(role): return ROLE_NAMES[role]
	return "%s house" % _name(b, st, false).get_slice(" ", 1)

static func _door_opts(b: B, role: String, danger: int) -> Dictionary:
	if ["inn", "shop", "clinic", "workshop", "hall", "chapel"].has(role): return {"open": true}
	if role == "store": return {"lock": 25 + 5 * danger}
	return {}

static func _row_s(b: B, st: Dictionary, roles: Array, x_from: int, x_to: int, south_y: int, max_h: int, street_y: int, out: Array, danger: int) -> void:
	## A row of buildings whose doors open south onto a street: packed left to right, the spare room spread between them.
	var picks: Array = []
	var x := x_from
	for role in roles:
		var rn := String(role).get_slice("@", 0).get_slice(":", 0)
		var sh := _shell(b, st, rn, "s", x_to - x + 1, max_h, String(role).get_slice("@", 1) if String(role).find("@") > 0 else "")
		if sh.is_empty(): continue
		picks.append([String(role).get_slice("@", 0), sh])
		x += int(sh["w"]) + 1
	if picks.is_empty(): return
	var slack := maxi(0, x_to - x + 2)
	var pad := mini(slack / (picks.size() + 1), 3)
	x = x_from + pad
	for pk in picks:
		var role := String(pk[0])
		var rn := role.get_slice(":", 0)
		var sh: Dictionary = pk[1]
		var info := _building(b, x, south_y - int(sh["h"]) + 1, sh, "s", rn, _lot_name(b, st, rn), _door_opts(b, rn, danger))
		info["tag"] = role
		var po: Vector2i = info.get("out", Vector2i(int(info["door"].x), south_y + 1))      # a 3D shell says where its step ends
		for yy in range(po.y, street_y): b.setf(po.x, yy, String(st["street"]), true)
		out.append(info)
		x += int(sh["w"]) + 1 + pad

static func _col_e(b: B, st: Dictionary, roles: Array, east_x: int, y_from: int, y_to: int, max_w: int, street_x: int, out: Array, danger: int) -> void:
	## A column of buildings whose doors open east onto a street.
	var picks: Array = []
	var y := y_from
	for role in roles:
		var rn := String(role).get_slice("@", 0).get_slice(":", 0)
		var sh := _shell(b, st, rn, "e", max_w, y_to - y + 1, String(role).get_slice("@", 1) if String(role).find("@") > 0 else "")
		if sh.is_empty(): continue
		picks.append([String(role).get_slice("@", 0), sh])
		y += int(sh["h"]) + 1
	if picks.is_empty(): return
	var slack := maxi(0, y_to - y + 2)
	var pad := mini(slack / (picks.size() + 1), 3)
	y = y_from + pad
	for pk in picks:
		var role := String(pk[0])
		var rn := role.get_slice(":", 0)
		var sh: Dictionary = pk[1]
		var info := _building(b, east_x - int(sh["w"]) + 1, y, sh, "e", rn, _lot_name(b, st, rn), _door_opts(b, rn, danger))
		info["tag"] = role
		for xx in range(east_x + 1, street_x): b.setf(xx, int(info.get("out", info["door"]).y), String(st["street"]), true)
		out.append(info)
		y += int(sh["h"]) + 1 + pad

static func _field(b: B, st: Dictionary, r: Rect2i, gate: Vector2i, crop: Array) -> void:
	## A fenced field: ploughed ground, crops in rows, a gate tile left open.
	var soil := _floor(["farmland", "mud"], "dirt")
	if bool(st.get("cold", false)): crop = ["bush_dry"]      # nothing ripens in the snow: last year's stalks
	b.fill(r.position.x + 1, r.position.y + 1, r.size.x - 2, r.size.y - 2, soil)
	b.keep[gate] = true
	b.yard(r.position.x, r.position.y, r.size.x, r.size.y, String(st.get("fence", "fence_wood")), {gate: true})
	var nm := b.first(crop)
	if nm == "": return
	for y in range(r.position.y + 2, r.end.y - 2, 2):
		for x in range(r.position.x + 2, r.end.x - 2):
			if (x + y / 2) % 2 == 0: b.put(nm, x, y)

static func _gen_settlement(loc_id: String, c: Dictionary, town: bool, attempt: int) -> Dictionary:
	var W := 74 if town else 58
	var H := 66 if town else 54
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var st := _style(c)
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	var team := String(c.get("faction", ""))
	if team == "": team = "s_" + loc_id
	var m := 7
	var X0 := m
	var Y0 := m
	var X1 := W - 1 - m
	var Y1 := H - 1 - m
	var base := Y0 + (19 if town else 8)           # south wall of the building row north of the square
	var cy := base + 12                            # middle row of the main street
	var cx := (X0 + X1) / 2 + b.rng.randi_range(-2, 2)
	var street := String(st["street"])
	var path := String(bio["path"])
	var bare := attempt >= 2

	# --- streets: main street east to west, cross street to the south gate, the upper street along the square
	b.road([Vector2i(0 if town else X0 + 1, cy), Vector2i(W - 1, cy)], street, 3)
	b.road([Vector2i(cx, cy), Vector2i(cx, H - 1)], street, 3)
	b.road([Vector2i(X0 + 1, base + 1), Vector2i(X1 - 1, base + 1)], street, 2)
	b.fill(cx - 7, base + 1, 15, 10, String(st["square"]), true)
	if town:
		b.road([Vector2i(X0 + 1, base - 9), Vector2i(X1 - 1, base - 9)], street, 2)
		b.road([Vector2i(cx + 6, base - 9), Vector2i(cx + 6, base + 1)], street, 2)

	# --- the wall and its gates
	b.box(X0, Y0, X1 - X0 + 1, Y1 - Y0 + 1, String(st["wall"]))
	for k in [-1, 0, 1]:
		b.gap(X1, cy + k); b.gap(cx + k, Y1)
		if town: b.gap(X0, cy + k)
	b.put("gate_big_open", X1, cy - 1, 1, {"solid": false, "name": "East gate"}, true)
	b.put("gate_big_open", cx - 1, Y1, 0, {"solid": false, "name": "South gate"}, true)
	if town: b.put("gate_big_open", X0, cy - 1, 1, {"solid": false, "name": "West gate"}, true)

	# --- A40: 3D building shells mixed in. The lot on the cross street gets one of the sets of data/sites.json "tb"
	# (a farmhouse, a garage, in a town the old filling station, a diner, a blockhouse, the works); the clinic may be
	# the long infirmary that faces the square; a shop in a row may be the trading post with its porch.
	var tbc: Dictionary = DB.sites.get("tb", {})
	var col_roles: Array = ["house", "house", "house"] if town else ["house", "house"]
	var col_sets: Array = tbc.get("town_column" if town else "village_column", [])
	if not col_sets.is_empty() and not bare: col_roles = (col_sets[b.rng.randi() % col_sets.size()] as Array).duplicate()
	var col_work := false
	for cr in col_roles:
		if String(cr).begins_with("workshop"): col_work = true
	var clinic_tb := {} if bare else _tb_pick(b, "clinic", "e", cx - 9 - X0, 7)

	# --- buildings: every door opens south or east onto a street
	var lots: Array = []
	var inn := _shell(b, st, "inn", "s", 9, 7)
	var inn_x := cx - int(inn.get("w", 7)) / 2
	var extra: Array = st.get("extra", [])
	var extra_role := String(extra[0]) if extra.size() > 0 and DB.sites["rooms"].has(String(extra[0])) else ""
	var n_homes := 2 + b.rng.randi() % 2
	var left: Array = ["house", "shop"]
	var right: Array = ["house", "house"] if extra_role == "" or town else [extra_role, "house"]
	if not inn.is_empty():
		var info := _building(b, inn_x, base - int(inn["h"]) + 1, inn, "s", "inn", _lot_name(b, st, "inn"), {"open": true})
		info["tag"] = "inn"
		lots.append(info)
	if town:
		left = ["house", "house", "shop"]
		right = ["shop:arms", "house", "house"]
		_row_s(b, st, left, X0 + 2, inn_x - 2, base, 7, base + 1, lots, danger)
		_row_s(b, st, right, cx + 9, X1 - 2, base, 7, base + 1, lots, danger)
		var hall := _shell(b, st, "hall", "s", 9, 7)
		var hall_x := cx - int(hall.get("w", 7)) / 2
		if not hall.is_empty():
			var hi := _building(b, hall_x, base - 10 - int(hall["h"]) + 1, hall, "s", "hall", String(DB.factions.get(String(c.get("faction", "")), {}).get("short", "Council")) + " hall", {"open": true})
			hi["tag"] = "hall"
			lots.append(hi)
		_row_s(b, st, ["house", "store", "house"], X0 + 2, hall_x - 2, base - 10, 7, base - 9, lots, danger)
		_row_s(b, st, [extra_role if extra_role != "" else "barracks", "house", "house"], hall_x + int(hall.get("w", 7)) + 1, X1 - 2, base - 10, 7, base - 9, lots, danger)
		if clinic_tb.is_empty(): _row_s(b, st, ["house", "clinic"], X0 + 2, cx - 9, base + 9, 6, cy - 1, lots, danger)
		else:
			_col_e(b, st, ["clinic@" + String(clinic_tb["tb"])], cx - 9, base + 3, base + 9, 12, cx - 7, lots, danger)
			_row_s(b, st, ["house"], X0 + 2, cx - 9 - int(clinic_tb["w"]) - 1, base + 9, 6, cy - 1, lots, danger)
		_row_s(b, st, ["store" if col_work else "workshop", "house"], cx + 9, X1 - 2, base + 9, 6, cy - 1, lots, danger)
		_col_e(b, st, col_roles, cx - 3, cy + 3, Y1 - 2, 20, cx - 1, lots, danger)
	else:
		if n_homes < 3: left = ["shop"]
		_row_s(b, st, left, X0 + 2, inn_x - 2, base, 7, base + 1, lots, danger)
		_row_s(b, st, right, inn_x + int(inn.get("w", 7)) + 1, X1 - 2, base, 7, base + 1, lots, danger)
		if clinic_tb.is_empty(): _row_s(b, st, ["clinic"] if n_homes < 3 else ["clinic", "house"], X0 + 2, cx - 9, base + 9, 6, cy - 1, lots, danger)
		else: _col_e(b, st, ["clinic@" + String(clinic_tb["tb"])], cx - 9, base + 3, base + 9, 12, cx - 7, lots, danger)
		_row_s(b, st, ["store" if col_work else "workshop"], cx + 9, X1 - 2, base + 9, 6, cy - 1, lots, danger)
		_col_e(b, st, col_roles, cx - 3, cy + 3, Y1 - 2, 10, cx - 1, lots, danger)

	# --- the square: well, job board, market, benches, lamps at the corners
	b.put(["w_well", "well"], cx - 1, base + 5, 0, {"name": "Well", "use": ["quench(100)", "sfx('drink')"]}, true)
	b.put("notice_board", cx + 3, base + 9, 0, {"name": "Job board", "use": "window('jobs')"}, true)
	_banner(b, c, st, cx + 6, base + 9)
	var stalls: Array = []
	for s3 in [[["veg", "bread", "fish"], cx - 6, base + 3, true], [["tinker", "junk", "lamps"], cx + 3, base + 3, false]] + ([[["cloth", "tins", "herbs"], cx - 6, base + 6, true]] if town else []):
		var s4 := _stall(b, String(s3[0][absi(hash(loc_id)) % 3]), ["red", "green", "blue", "rust"][(absi(hash(loc_id)) / 3 + stalls.size()) % 4], int(s3[1]), int(s3[2]), bool(s3[3]))
		if not s4.is_empty(): stalls.append(s4)
	b.put("bench", cx - 2, base + 9, 0, {}, true)
	b.put("bench", cx + 1, base + 7, 0, {}, true)
	for lp in [Vector2i(cx - 7, base + 3), Vector2i(cx + 7, base + 3), Vector2i(cx - 7, base + 8), Vector2i(cx + 7, base + 8)]:
		b.put(st.get("lamp", ["w_pole_lamp", "lamp_post"]), lp.x, lp.y, 0, {}, true)

	# --- lamps along the streets, on the side without doors
	for x in range(X0 + 4, X1 - 1, 8):
		if absi(x - cx) > 3: _lamp(b, st, x, cy + 2)
	for y in range(cy + 6, Y1 - 2, 8): _lamp(b, st, cx + 2, y)
	if town:
		for x in range(X0 + 5, X1 - 1, 9): _lamp(b, st, x, base - 7)

	# --- gates: lamps and guards inside, sandbags, banners and a sign outside
	_lamp(b, st, X1 - 2, cy - 4); _lamp(b, st, X1 - 2, cy + 3)
	b.put("sandbags", X1 + 2, cy - 4, 1); b.put("sandbags", X1 + 2, cy + 3, 1)
	b.put(["w_barrel_stove", "fire_barrel"], X1 + 1, cy + 2)
	_banner(b, c, st, X1 + 1, cy - 2)
	b.put("sign_post", X1 + 5, cy + 2, 0, {"name": String(c.get("name", "Sign"))})
	b.put("sandbags", cx - 4, Y1 + 2); b.put("sandbags", cx + 3, Y1 + 2)
	_banner(b, c, st, cx + 2, Y1 + 1)
	_lamp(b, st, cx - 3, Y1 - 3)
	if town:
		_lamp(b, st, X0 + 2, cy + 2)
		b.put("sandbags", X0 - 3, cy - 4, 1); b.put("sandbags", X0 - 3, cy + 3, 1)
		_banner(b, c, st, X0 - 1, cy - 2)

	# --- fields in the south-east, behind a fence with a gate towards the cross street
	var crop: Array = c.get("crop", ["w_spikefruit", "w_rosette", "bush_dry"])
	var fr := Rect2i(cx + 5, cy + 4, X1 - 2 - (cx + 5), Y1 - 2 - (cy + 4))
	if fr.size.x >= 8 and fr.size.y >= 7:
		var split := fr.size.y >= 14
		var fh := (fr.size.y - 1) / 2 if split else fr.size.y
		var g1 := Vector2i(fr.position.x, fr.position.y + fh / 2)
		_field(b, st, Rect2i(fr.position.x, fr.position.y, fr.size.x, fh), g1, crop)
		for xx in range(cx + 2, g1.x): b.setf(xx, g1.y, path, true)
		if split:
			var g2 := Vector2i(fr.position.x, fr.position.y + fh + 1 + fh / 2)
			_field(b, st, Rect2i(fr.position.x, fr.position.y + fh + 1, fr.size.x, fh), g2, crop)
			for xx in range(cx + 2, g2.x): b.setf(xx, g2.y, path, true)
		b.put("tent", fr.position.x + 1, fr.position.y + 1, 0, {"name": "Field tent"})
		b.put("sack_pile", fr.position.x + 3, fr.position.y + 1)
		b.put(["w_windpump", "windmill_small"], fr.end.x - 3, fr.position.y + 1)

	# --- gardens behind the houses of the cross street, stores beside the workshop, water behind the inn
	for info in lots:
		var r: Rect2i = info["rect"]
		var role := String(info["role"])
		if info["inward"] == Vector2i(-1, 0) and role == "house" and r.position.x - 8 > X0 + 1:
			var gr := Rect2i(r.position.x - 7, r.position.y, 6, r.size.y)
			var gg := Vector2i(gr.position.x + 3, gr.end.y - 1)
			_field(b, st, gr, gg, crop)
			b.put("barrel", gr.end.x - 2, gr.position.y + 1)
		elif role == "workshop":
			b.put("scrap_pile", r.end.x + 1, r.position.y + 1); b.put("scrap_pile", r.end.x + 1, r.position.y + 3, 1)
			b.put("barrel", r.end.x + 1, r.end.y - 1); b.put(["w_tow_truck", "truck_wreck"], r.end.x + 4, r.position.y, 1, {"name": "Tow truck", "container": null})
		elif role == "inn":
			b.put(["w_watertower", "water_tank"], r.position.x - 3, r.position.y); b.put("barrel", r.end.x + 1, r.position.y + 1)
			b.put("crate_large", r.end.x + 1, r.position.y + 2)
		elif role == "store" or role == "shop":
			b.put("crate_large", r.end.x, r.position.y + 1); b.put("barrel", r.end.x, r.position.y + 2)
	if not bare: _wild(b, bio, Rect2i(X0 - 1, Y0 - 1, X1 - X0 + 3, Y1 - Y0 + 3))
	# a few trees people left standing inside the wall
	if not bare:
		for i in (10 if town else 6):
			var tx := b.rng.randi_range(X0 + 2, X1 - 2)
			var ty := b.rng.randi_range(Y0 + 1, Y1 - 1)
			if b.soil.has(b.f(tx, ty)) and not b.is_wall(tx, ty + 1) and not b.is_wall(tx + 1, ty): b.put(b.pick(bio["trees"]), tx, ty)

	# --- furniture and the people who live here
	var homes: Array = []
	var keepers := {}
	for info in lots:
		_furnish(b, info, danger, 0.0 if bare else 1.0)
		var role := String(info["role"])
		var tag := String(info["tag"])
		if role == "house": homes.append(info)
		var kp := String(DB.sites["rooms"].get(role, {}).get("keeper", ""))
		if tag.find(":") > 0: kp = tag.get_slice(":", 1)
		if kp != "":
			var k: Vector2i = info["keeper"]
			var ad := _person(b, kp, k, st, team, {"face": _behind(info)})
			if not ad.is_empty(): keepers[kp] = ad
	if not keepers.has("elder"):
		_person(b, "elder", Vector2i(cx + 2, base + 5), st, team, {"wander": 2, "night": _night(homes, 0)})
	_person(b, "guard", Vector2i(X1 - 1, cy - 2), st, team, {"face": 0})
	_person(b, "guard", Vector2i(X1 - 1, cy + 2), st, team, {"face": 0})
	_person(b, "watch", Vector2i(cx - 2, Y1 - 1), st, team, {"face": 2})
	if town:
		_person(b, "guard", Vector2i(X0 + 1, cy - 2), st, team, {"face": 4})
		_person(b, "watch", Vector2i(cx + 3, base + 3), st, team, {"wander": 4})
	var k2 := 0
	for sp in stalls:
		_person(b, ["stallkeeper", "tinker", "merchant"][k2], sp["at"], st, team, {"face": sp["face"], "night": _night(homes, k2 + 1)})
		k2 += 1
	var n_folk := (7 if town else 3) + b.rng.randi() % 3
	for i in n_folk:
		var t := Vector2i(cx - 6 + b.rng.randi() % 13, base + 3 + b.rng.randi() % 7)
		if i % 3 == 2: t = Vector2i(b.rng.randi_range(X0 + 3, X1 - 3), cy + (b.rng.randi() % 3) - 1)
		_person(b, "settler", t, st, team, {"wander": 3, "night": _night(homes, i + 2)})
	_person(b, "farmer", Vector2i(fr.position.x + 3, fr.position.y + 3), st, team, {"wander": 3, "night": _night(homes, 1)})
	_person(b, "scavenger", Vector2i(inn_x + 2, base - 2), st, team, {"wander": 1})
	for k in range(1, extra.size()):
		if DB.sites["people"].has(String(extra[k])) and not keepers.has(String(extra[k])):
			_person(b, String(extra[k]), Vector2i(cx - 3 + 2 * k, base + 3), st, team, {"wander": 2})
	var way := [Vector2i(X1 - 4, cy), Vector2i(cx + 4, cy), Vector2i(cx + 5, base + 5), Vector2i(cx - 4, base + 5), Vector2i(cx - 4, cy), Vector2i(X0 + 4, cy), Vector2i(cx, cy + 3), Vector2i(cx, Y1 - 4)]
	if town: way.append_array([Vector2i(cx, cy), Vector2i(cx + 7, base - 3), Vector2i(X1 - 4, base - 8), Vector2i(X0 + 4, base - 8), Vector2i(cx + 7, base - 8)])
	_rounds(b, loc_id, st, team, way, homes, Vector2i(cx - 2, base + 9), town)

	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4, "music": "settlement", "amb": "town_day"}))

static func _tb_at(b: B, id: String, x: int, y: int, role: String, name := "", door_opts := {}, lay := "") -> Dictionary:
	## A40: the 3D building shell `id` with its footprint corner at (x, y), not yet furnished; {} when its picture is missing.
	if not Buildings.has(id): return {}
	if lay == "": lay = String(DB.sites.get("tb", {}).get("roles", {}).get(role, role))
	if name == "": name = String(Buildings.db()[id].get("name", "House"))
	var info := _building(b, x, y, {"tb": id, "lay": lay}, String(Buildings.db()[id].get("side", "e")), role, name, door_opts)
	info["tag"] = role
	return info

const CALLS := ["Nothing. Same as yesterday.", "My left boot squeaks. Listen.", "Who leaves a gate like that?", "Twice round and then soup.", "I counted the lamps. I always count the lamps.",
	"If it rains I'm walking under the eaves.", "Did you hear that? No. Neither did I.", "Shutters. Shutters. Cat. Shutters."]
const NIGHT_CALLS := ["Lights down. Doors shut. Good.", "Somebody snores on this street like a diesel.", "*Quiet.* I said that to myself.", "Only me."]
const HOURS := ["{hour} o'clock, and nothing on the road.", "{hour} o'clock. All doors shut.", "{hour}. Sleep."]
const HALTS := ["*The lamp comes up.* Late, aren't you? Go on.", "Ah. You. Mind the step, it's dark.", "Who's there? ... Right. Keep to the lamps.", "Walking or looking? Walking's allowed."]
static func _rounds(b: B, loc_id: String, st: Dictionary, team: String, way: Array, homes: Array, bench: Vector2i, town: bool) -> void:
	## The watch: in a town two by day, and everywhere one with a lamp by night, who sits on the bench by the well when it is light.
	var route: Array = []
	for t: Vector2i in way:
		if b.walk(t): route.append([t.x, t.y])
	if route.size() < 3: return
	var dice: int = b.rng.state                           # its own throws: the rest of the place stays as it was
	var at := Vector2i(int(route[0][0]), int(route[0][1]))
	if town:
		var ids: Array = []
		for k in 2:
			var ad := _person(b, "watch", at - Vector2i(2 * k, 0), st, team, {"id": "%s_round%d" % [loc_id, k], "face": 4, "daily": [[6, "round"], [18, "free"], [21, "home"]], "night": _night(homes, k + 3), "wander": 2})
			if not ad.is_empty(): ids.append(ad["id"])
		if not ids.is_empty(): b.patrols.append({"id": loc_id + "_day", "who": ids, "route": route, "shift": true, "pause": [2.0, 7.0], "speed": 1.35, "calls": CALLS})
	var nw := _person(b, "watch", bench + Vector2i(0, 1), st, team, {"id": loc_id + "_lamp", "name": "Night watchman", "face": 2, "daily": [[6, "seat", bench.x, bench.y], [20, "round"]]})
	if not nw.is_empty(): b.patrols.append({"id": loc_id + "_night", "who": [nw["id"]], "route": route, "shift": true, "lamp": true, "pause": [3.0, 9.0], "speed": 1.2, "calls": NIGHT_CALLS, "hours": HOURS, "halt": {"say": HALTS}})
	b.rng.state = dice

static func _night(homes: Array, i: int) -> Array:
	## Where a resident sleeps: the quiet tile of one of the houses.
	if homes.is_empty(): return []
	var f: Vector2i = homes[i % homes.size()]["free"]
	return [f.x, f.y]

# ================================================================ camps (terrain and people from MapGen, the camp itself from here)
static func _gen_camp(loc_id: String, c: Dictionary, attempt: int) -> Dictionary:
	var crews: Dictionary = DB.sites["crews"]
	var crew: Dictionary = crews.get(String(c.get("crew", "raiders")), crews["raiders"])
	var danger := clampi(int(c.get("danger", 2)), 1, 5)
	var hostile := String(crew.get("kind", "hostile")) == "hostile"
	var who: Array = (crew["actors"] as Array).duplicate(true)
	if crew.has("boss") and danger >= int(crew.get("boss_at", 3)): who.append([crew["boss"], 1])
	if crew.has("extra") and danger >= int(crew.get("extra_at", 9)): who.append(crew["extra"])
	var enc := {"title": String(c.get("name", "Camp")), "kind": "hostile" if hostile else "neutral", "danger": danger, "actors": who}
	if not hostile: enc["team"] = "s_" + loc_id
	if c.has("biome"): enc["biome"] = c["biome"]
	enc["no_border"] = true                             # the camp is laid out first; Borders.for_site() closes edges afterwards
	var def: Dictionary = MapGen.wilderness(seed_of(loc_id, attempt), String(c.get("region", "")), enc)
	if def.is_empty() or not def.has("floor"): return {}
	var road_edges: Array = def.get("road_edges", [])
	var focus := Vector2i(int(def.get("focus", [22, 22])[0]), int(def.get("focus", [22, 22])[1]))
	var sp := Vector2i(int(def["spawns"]["default"][0]), int(def["spawns"]["default"][1]))
	var meta := {}
	for k in ["name", "outdoor", "music", "amb", "region", "weather", "spawn_face", "biome", "gn", "gbase", "ways"]:
		if def.has(k): meta[k] = def[k]
	var b := B.new()
	b.load_def(def, seed_of(loc_id, attempt + 11))
	for ad in b.actors:
		if not hostile:
			var tags: Array = DB.actors.get(String(ad["tpl"]), {}).get("tags", [])
			ad["dialogue"] = String(crew.get("trade", crew.get("dialogue", "generic_settler"))) if tags.has("merchant") else String(crew.get("dialogue", "generic_settler"))
	if attempt < 2:
		# tents in a ring around the fire, each with its stores; the strongbox by the fire; cover towards the way in
		var n_tents := 2 + danger / 2
		var placed := 0
		for o in [Vector2i(-5, -3), Vector2i(3, -5), Vector2i(4, 2), Vector2i(-3, 4), Vector2i(-6, 1), Vector2i(1, 5), Vector2i(6, -2)]:
			if placed >= n_tents: break
			var t: Vector2i = focus + o
			if b.put("tent", t.x, t.y, placed % 2).is_empty(): continue
			placed += 1
			b.put(["w_crate_wood", "crate"] if placed % 2 == 1 else ["sack_pile"], t.x + 2, t.y + 1)
			if placed == 2: b.put(["w_ammo_box", "footlocker"], t.x - 1, t.y + 1, 0, {"container": {"loot": "pool_ammo", "lock": 20 + 8 * danger}} if danger >= 3 else {})
		b.put(["w_chest_locked", "footlocker"], focus.x + 1, focus.y - 2, 0, {"name": "Camp strongbox"})
		b.put("bench", focus.x - 1, focus.y + 2); b.put(["w_barrel_stove", "barrel"], focus.x + 2, focus.y + 1)
		var dir := Vector2(sp - focus).normalized()
		var side := Vector2(-dir.y, dir.x)
		for k in [-1, 1]:
			var q: Vector2 = Vector2(focus) + dir * 7.0 + side * 3.0 * float(k)
			b.put("barricade" if absf(dir.y) > absf(dir.x) else "sandbags", int(q.x), int(q.y), 0 if absf(dir.y) > absf(dir.x) else 1)
		if String(c.get("faction", "")) != "": _banner(b, c, _style(c), focus.x - 2, focus.y - 2)
		_note(b, c, focus.x + 3, focus.y + 3, ["w_trunk_duffel", "footlocker"], "Camp chest")
		# A40: where there is room at the edge of the camp somebody has towed a caravan, or nailed a shack together (3D shells)
		var huts: Array = DB.sites.get("tb", {}).get("camp", [])
		var hid := String(huts[b.rng.randi() % huts.size()]) if not huts.is_empty() else ""
		if Buildings.has(hid):
			var hs: Array = Buildings.db()[hid]["size"]
			for o in [Vector2i(-12, -4), Vector2i(-11, 4), Vector2i(4, -12), Vector2i(-5, 8), Vector2i(8, 5), Vector2i(-13, -9), Vector2i(8, -9), Vector2i(-3, 10)]:
				var hr := Rect2i(focus + o, Vector2i(int(hs[0]), int(hs[1])))
				if not b.rect_free(hr, 1): continue
				var hut := _tb_at(b, hid, hr.position.x, hr.position.y, "hut", "", {"open": b.rng.randf() < 0.5})
				if not hut.is_empty(): _furnish(b, hut, danger, 1.0)
				break
	var out := b.to_def(meta)
	if out.has("edge_busy"):
		for e in road_edges: out["edge_busy"][e] = true    # the road through the camp runs on at both ends
	return out

# ================================================================ farms (A40)
static func _gen_farm(loc_id: String, c: Dictionary, attempt: int) -> Dictionary:
	## A fenced farmstead made of the 3D building shells: a gate with two towers, farmhouse, barn, trading post, greenhouse
	## and the hands' quarters around a yard with the well, fields behind. It counts as a settlement: people who sleep
	## in its houses, two traders, guards, a job board.
	var W := 56
	var H := 52
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var st := _style(c)
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	var team := String(c.get("faction", ""))
	if team == "": team = "s_" + loc_id
	var bare := attempt >= 2
	var X0 := 6
	var Y0 := 6
	var X1 := 46                                  # the fence line with the gate
	var Y1 := H - 7
	var cy := 24                                  # the track through the gate: rows cy and cy + 1
	var street := String(st["street"])
	var path := String(bio["path"])
	var fence := String(st.get("fence", "fence_wood"))
	var tbc: Dictionary = DB.sites.get("tb", {}).get("farm", {})
	var lots: Array = []
	var homes: Array = []
	# the yard and the track
	b.fill(19, 18, 21, 14, path, true)
	b.road([Vector2i(19, cy), Vector2i(W - 1, cy)], street, 2)
	# the gate: its two towers stand in the fence line
	var gate := _tb_at(b, String(tbc.get("gate", "tb_campgate")), X1 - 2, cy - 6, "gate", String(c.get("name", "Farm")) + " gate")
	var gaps := {}
	if gate.is_empty():
		gaps[Vector2i(X1, cy)] = true; gaps[Vector2i(X1, cy + 1)] = true
	else:
		for yy in range(cy - 6, cy + 8): gaps[Vector2i(X1, yy)] = true
	b.yard(X0, Y0, X1 - X0 + 1, Y1 - Y0 + 1, fence, gaps)
	# the farmhouse on the west side of the yard, its door towards it
	var houses: Array = tbc.get("house", ["tb_farm_porch", "tb_ranch", "tb_farm"])
	var hid := String(houses[b.rng.randi() % houses.size()])
	if Buildings.has(hid):
		var hw := int(Buildings.db()[hid]["size"][0])
		var house := _tb_at(b, hid, 18 - hw, cy - 5, "house", "%s farmhouse" % _name(b, st, false).get_slice(" ", 1))
		for xx in range(int(house["out"].x), 19): b.setf(xx, int(house["out"].y), path, true)
		lots.append(house); homes.append(house)
	# barn, trading post and greenhouse along the north side
	var barn := _tb_at(b, String(tbc.get("barn", "tb_barn")), 8, 8, "store", "Barn", {"open": true})
	if not barn.is_empty():
		for xx in range(int(barn["out"].x), 24): b.setf(xx, int(barn["out"].y), path, true)
		for yy in range(int(barn["out"].y), 18): b.setf(23, yy, path, true)
		lots.append(barn)
	var shop := _tb_at(b, String(tbc.get("shop", "tb_shop")), 25, 8, "shop", "Farm store", {"open": true})
	if not shop.is_empty():
		b.setf(int(shop["out"].x), int(shop["out"].y), path, true)
		lots.append(shop)
	var green := _tb_at(b, String(tbc.get("greenhouse", "tb_greenhouse")), 38, 8, "greenhouse", "Greenhouse", {"open": true})
	if not green.is_empty():
		b.setf(int(green["out"].x), int(green["out"].y), path, true)
		lots.append(green)
	# the hands' quarters in the south-west: a caravan, a shack, a container, on a lane of their own
	b.road([Vector2i(12, 32), Vector2i(28, 32)], path, 1)
	b.setf(28, 31, path, true)
	var qx := 9
	for qid in tbc.get("quarters", ["tb_caravan", "tb_shack", "tb_container"]):
		if not Buildings.has(String(qid)): continue
		var qs: Array = Buildings.db()[String(qid)]["size"]
		var q := _tb_at(b, String(qid), qx, 34, "hut", "", {})
		var qo: Vector2i = q["out"]
		if String(Buildings.db()[String(qid)].get("side", "e")) == "s":
			for xx in range(qo.x, qx + int(qs[0]) + 2): b.setf(xx, qo.y, path, true)
			for yy in range(32, qo.y + 1): b.setf(qx + int(qs[0]) + 1, yy, path, true)
		else:
			for yy in range(32, qo.y + 1):
				b.setf(qo.x, yy, path, true)
				b.setf(qo.x + 1, yy, path, true)
		lots.append(q); homes.append(q)
		qx += int(qs[0]) + 4
	# fields in the south-east, a gate towards the yard
	var crop: Array = c.get("crop", ["w_spikefruit", "w_rosette", "bush_dry"])
	var fr := Rect2i(31, 34, 15, 11)
	var fg := Vector2i(36, 34)
	_field(b, st, fr, fg, crop)
	for yy in range(32, 34): b.setf(fg.x, yy, path, true)
	b.put(["w_windpump", "windmill_small"], fr.end.x - 3, fr.position.y + 1)
	b.put("sack_pile", fr.position.x + 1, fr.position.y + 1)
	# the yard: well, job board, benches, lamps, what a farm leaves standing about
	b.put(["w_well", "well"], 28, 20, 0, {"name": "Well", "use": ["quench(100)", "sfx('drink')"]}, true)
	b.put("notice_board", 34, 22, 0, {"name": "Job board", "use": "window('jobs')"}, true)
	_banner(b, c, st, 37, 22)
	b.put("bench", 25, 29, 0, {}, true); b.put("bench", 33, 19, 0, {}, true)
	for lp in [Vector2i(20, 19), Vector2i(38, 19), Vector2i(20, 30), Vector2i(38, 29), Vector2i(X1 - 2, cy - 2), Vector2i(X1 - 2, cy + 3)]:
		b.put(st.get("lamp", ["w_pole_lamp", "lamp_post"]), lp.x, lp.y, 0, {}, true)
	b.put("sack_pile", 24, 15); b.put("crate_large", 24, 16); b.put("barrel", 22, 16); b.put(["w_barrel_stove", "fire_barrel"], 36, 28, 0, {}, true)
	b.put("sandbags", X1 + 4, cy - 3, 1); b.put("sandbags", X1 + 4, cy + 3, 1)
	b.put("sign_post", X1 + 6, cy + 2, 0, {"name": String(c.get("name", "Sign"))})
	if not bare:
		_wild(b, bio, Rect2i(X0 - 1, Y0 - 1, X1 - X0 + 3, Y1 - Y0 + 3))
		for i in 9:                                       # fruit and shade trees inside the fence
			var tx := b.rng.randi_range(X0 + 2, X1 - 2)
			var ty := b.rng.randi_range(Y0 + 2, Y1 - 2)
			if b.soil.has(b.f(tx, ty)): b.put(b.pick(bio["trees"]), tx, ty)
	# furniture and people
	for info in lots: _furnish(b, info, danger, 0.0 if bare else 1.0)
	if not shop.is_empty(): _person(b, "merchant", shop["keeper"], st, team, {"face": _behind(shop)})
	if not barn.is_empty(): _person(b, "tinker", Vector2i(int(barn["out"].x) + 1, int(barn["out"].y) + 1), st, team, {"face": 0, "night": _night(homes, 1)})
	_person(b, "elder", Vector2i(21, cy - 2), st, team, {"wander": 2, "night": _night(homes, 0)})
	_person(b, "guard", Vector2i(X1 - 2, cy - 1), st, team, {"face": 0})
	_person(b, "guard", Vector2i(X1 - 2, cy + 2), st, team, {"face": 0})
	_person(b, "watch", Vector2i(30, 30), st, team, {"wander": 4})
	for i in 3: _person(b, "farmer", Vector2i(fr.position.x + 3 + 4 * i, fr.position.y + 3 + i), st, team, {"wander": 3, "night": _night(homes, i)})
	for i in 3: _person(b, "settler", Vector2i(24 + 5 * i, 22 + 3 * i), st, team, {"wander": 3, "night": _night(homes, i + 1)})
	_person(b, "scavenger", Vector2i(32, 27), st, team, {"wander": 1})
	_rounds(b, loc_id, st, team, [Vector2i(X1 - 4, cy), Vector2i(34, cy), Vector2i(34, 25), Vector2i(27, 25), Vector2i(23, 30), Vector2i(36, 31)], homes, Vector2i(25, 29), false)
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4, "music": "settlement", "amb": "town_day"}))

# ================================================================ ruins
static func _ruin_lot(b: B, x: int, y: int, bw: int, bh: int, side: String, role: String, roofed: bool, danger: int, bare: bool) -> Dictionary:
	## One ruined building: walls with breaches, rubble on the floor, what is left of the furniture and what can be taken.
	var st: Dictionary = DB.sites["styles"]["default"]
	var sh := {}
	if roofed:
		st = st.duplicate()
		st["tb"] = false
		st["homes"] = ["gable_rust", "flat_concrete", "gable_tile"]
		sh = _shell(b, st, "house", side, bw, bh)
	if sh.is_empty():
		roofed = false
		sh = {"roof": "", "w": bw, "h": bh, "door": (bw / 2) if side != "e" else (bh / 2), "mat": ["brick", "concrete", "plaster", "brick"][b.rng.randi() % 4]}
	elif String(sh["mat"]) == "wood": sh["mat"] = "brick"
	var bx := x
	var by := y + (bh - int(sh["h"])) if side == "s" else y
	if side == "e": bx = x + (bw - int(sh["w"]))
	var info := _building(b, bx, by, sh, side, role, "Ruin", {"open": b.rng.randf() < 0.6})
	var r: Rect2i = info["rect"]
	if not roofed:
		var d: Vector2i = info["door"]
		for i in 2 + b.rng.randi() % 3:                 # breaches, never at a corner
			var horiz := b.rng.randf() < 0.5
			var t := Vector2i(b.rng.randi_range(r.position.x + 1, r.end.x - 2), r.position.y if b.rng.randf() < 0.6 else r.end.y - 1) if horiz else Vector2i(r.position.x if b.rng.randf() < 0.6 else r.end.x - 1, b.rng.randi_range(r.position.y + 1, r.end.y - 2))
			if absi(t.x - d.x) + absi(t.y - d.y) < 2: continue
			b.gap(t.x, t.y)
			b.setf(t.x, t.y, "rubble")
		for yy in range(r.position.y + 1, r.end.y - 1):
			for xx in range(r.position.x + 1, r.end.x - 1):
				if b.rng.randf() < 0.22: b.setf(xx, yy, "rubble")
	_furnish(b, info, danger, 0.0 if bare else 1.0)
	return info

static func _gen_ruin(loc_id: String, c: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var W := 56
	var H := 48
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var danger := clampi(int(c.get("danger", 2)), 1, 5)
	var st := _style(c)
	var cy := H / 2 - 1
	var cx := b.rng.randi_range(24, 32)
	var asph := _floor([String(bio["path"]) if String(bio["path"]).begins_with("asphalt") else "asphalt", "asphalt"], "gravel")
	var walk := _floor("concrete_cracked", "gravel")
	# the old street with its pavements, a side street to the south
	b.fill(0, cy - 2, W, 6, walk)
	b.road([Vector2i(0, cy), Vector2i(W - 1, cy)], asph, 4)
	b.fill(cx - 2, cy + 3, 5, H - cy - 3, walk)
	b.road([Vector2i(cx, cy + 2), Vector2i(cx, H - 1)], asph, 3)
	# lots: north of the street with doors to the south, west of the side street with doors to the east
	var roles: Array = ["ruin_home", "ruin_shop", "ruin_office", "ruin_store", "ruin_home", "ruin_clinic", "ruin_home", "ruin_store"]
	var lots: Array = []
	var x := 4 + b.rng.randi() % 3
	var k := 0
	while x + 6 <= W - 5:
		var bw := 6 + b.rng.randi() % 4
		if x + bw > W - 4: bw = W - 4 - x
		if bw < 5: break
		var bh := 5 + b.rng.randi() % 3
		lots.append(_ruin_lot(b, x, cy - 3 - bh + 1, bw, bh, "s", String(roles[k % roles.size()]), b.rng.randf() < 0.45, danger, bare))
		x += bw + 1 + b.rng.randi() % 3
		k += 1
	var y := cy + 5
	while y + 6 <= H - 4:
		var bh := 6 + b.rng.randi() % 2
		var bw := 6 + b.rng.randi() % 3
		lots.append(_ruin_lot(b, cx - 3 - bw + 1, y, bw, bh, "e", String(roles[k % roles.size()]), b.rng.randf() < 0.45, danger, bare))
		y += bh + 1 + b.rng.randi() % 2
		k += 1
	# the lot south-east of the crossing: a car park with what never drove away, and a house that fell down
	var px := cx + 5
	# A40: at its east end stands the largest ruin of the place, one of the 3D shells: a filling station, a diner, a blockhouse, a works
	var big := {}
	var rset: Array = (DB.sites.get("tb", {}).get("ruin", []) as Array).duplicate()
	var r0 := b.rng.randi() % maxi(1, rset.size())
	for i in rset.size():
		if bare or not big.is_empty(): break
		var pick: Array = rset[(i + r0) % rset.size()]
		var rid := String(pick[0])
		if not Buildings.has(rid): continue
		var rs: Array = Buildings.db()[rid]["size"]
		var rx := W - 6 - int(rs[0])
		if rx < cx + 4 or cy + 5 + int(rs[1]) > H - 3: continue
		b.fill(rx - 1, cy + 4, int(rs[0]) + 4, int(rs[1]) + 2, asph)
		big = _tb_at(b, rid, rx, cy + 5, String(Buildings.layout(rid, String(pick[1])).get("role", "ruin_store")), "", {"open": b.rng.randf() < 0.6}, String(pick[1]))
		for yy in range(cy + 4, int(big["out"].y) + 1): b.setf(int(big["out"].x), yy, walk, true)
		_furnish(b, big, danger, 1.0)
		lots.append(big)
	var park_end := W - 5 if big.is_empty() else int(big["rect"].position.x) - 2
	if park_end - px >= 4: b.fill(px, cy + 5, park_end - px, 8, asph)
	var bay := px + 1
	while bay + 2 <= park_end - 1:
		if b.rng.randf() < 0.6: _wreck(b, bay, cy + 6, false, false)
		bay += 4
	b.put("t_ruin", px + 2, cy + 15, 0, {"name": "Collapsed house"})
	b.put("rubble_large", px + 9, cy + 16); b.put("rubble_pile", px + 12, cy + 15)
	# wrecks on the road, never two side by side, none near the way in
	var lane := 0
	var wx := 6 + b.rng.randi() % 5
	while wx < W - 14:
		if absi(wx + 2 - cx) > 5 and _wreck(b, wx, cy - 1 + 2 * lane, true): lane = 1 - lane
		wx += 9 + b.rng.randi() % 6
	_wreck(b, cx - 1, cy + 10 + b.rng.randi() % 6, false)
	# street furniture on the pavement
	for lx in range(px + 1, W - 4, 9): _lamp(b, st, lx, cy + 3, false)
	b.put(["w_newsbox", "barrel"], cx + 3, cy - 2); b.put(["w_phonebooth", "sign_post"], cx - 4, cy + 3)
	b.put(["sign_stop", "sign_post"], cx + 2, cy + 3, 0, {"name": String(c.get("name", "Sign"))})
	# who is here now
	var foes := _foes(c, b.rng, 2 + danger / 2)
	var spots: Array = [Vector2i(W / 3, cy), Vector2i(px + 6, cy + 11) if big.is_empty() else Vector2i(int(big["out"].x) + 1, int(big["out"].y)), Vector2i(8, cy + 1)]
	for info in lots: spots.append(info["free"])
	for i in foes.size():
		var at: Vector2i = spots[i] if i < 3 else spots[3 + (i * 2) % maxi(1, spots.size() - 3)]
		if i == 2 and lots.size() > 0: at = lots[lots.size() / 2]["free"]
		_group(b, foes[i], at)
	_note_in(b, c, lots, "Somebody's last papers")
	if not bare: _wild(b, bio, Rect2i(0, cy - 2, W, 6), 0.8)
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4}))

# ================================================================ landmarks
static func _gen_landmark(loc_id: String, c: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var W := 44
	var H := 44
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var danger := clampi(int(c.get("danger", 1)), 1, 5)
	var st := _style(c)
	var cx := W / 2 - 2 + b.rng.randi_range(-1, 1)
	var cy := H / 2 + b.rng.randi_range(-1, 1)
	var path := String(bio["path"])
	var feats: Dictionary = DB.sites["features"]
	var fid := String(c.get("feature", ""))
	if not feats.has(fid): fid = ["statue", "mast", "tank", "mill"][loc_id.hash() % 4]
	var feat: Dictionary = feats[fid]
	if fid == "clean_cars":
		# a road without a single wreck on it: the cars stand parked along the shoulder, doors shut
		var asph := _floor("asphalt", "gravel")
		b.road([Vector2i(0, cy), Vector2i(W - 1, cy)], asph, 4)
		var px := 3
		while px + 5 < W - 6:
			if px + 5 < cx + 8 or px > cx + 17: _wreck(b, px, cy - 4, true, false)      # the lane to the keeper's hut stays open
			px += 7
		b.fill(0, cy - 4, W, 2, _floor("concrete_cracked", "gravel"))
	else:
		b.road([Vector2i(cx, cy), Vector2i(W - 1, cy)], path, 2)
		b.disc(cx + 0.5, cy + 0.5, 6.2, _floor(["cobble"] if ["statue", "tower", "spire"].has(fid) else [path], path), true)
		if feat.has("pool"): b.disc(cx - 8.0, cy - 1.0, 3.6, _floor(String(feat["pool"]), "mud"))
		for e in feat.get("props", []):
			var ex: Dictionary = e[4] if e.size() > 4 else {}
			b.put(e[0], cx + int(e[1]), cy + int(e[2]), int(e[3]) if e.size() > 3 else 0, ex.duplicate(), true)
		if feat.has("ring"):
			var ring: Array = feat["ring"]
			for i in int(ring[1]):
				var a := TAU * float(i) / float(ring[1]) + 0.3
				var t := Vector2i(cx + int(round(cos(a) * float(ring[2]))), cy + int(round(sin(a) * float(ring[2]))))
				if absi(t.y - cy) > 1 or t.x < cx: b.put(ring[0], t.x, t.y)
	# the keeper's hut beside the path, its door on the path side
	var sh := _shell(b, st, "house", "s", 7, 6)
	var hut := {}
	if not sh.is_empty():
		hut = _building(b, cx + 9, cy - 4 - int(sh["h"]), sh, "s", "hut", "Keeper's hut", {"open": b.rng.randf() < 0.5})
		for yy in range(cy - 4, cy): b.setf(int(hut["door"].x), yy, path, true)
		_furnish(b, hut, danger, 0.0 if bare else 1.0)
		_lamp(b, st, cx + 8, cy - 3, danger <= 2)
	# a place where people rest on the way: fire, bench, a cache
	var camp := Vector2i(cx + 6, cy + 6)
	b.put("campfire", camp.x, camp.y); b.put("bench", camp.x - 1, camp.y + 2); b.put("bench", camp.x + 2, camp.y - 1, 1)
	b.put(["w_crate_wood", "crate"], camp.x - 2, camp.y)
	b.put(["w_trunk_duffel", "footlocker"], cx - 5, cy + 5, 0, {"container": {"loot": "wl_cache_good" if danger >= 3 else "wl_cache", "lock": 15 + 10 * danger}})
	_note(b, c, cx + 3, cy + 4, "sign_post", "%s: weathered plaque" % String(c.get("name", "Landmark")))
	if danger <= 1 or fid == "bell":
		var role := "scavenger"
		_person(b, role, camp + Vector2i(1, 1), st, "s_" + loc_id, {"wander": 1})
		_person(b, "settler", camp + Vector2i(-1, -1), st, "s_" + loc_id, {"wander": 2})
	else:
		var foes := _foes(c, b.rng, 1 + danger / 3)
		for i in foes.size(): _group(b, foes[i], camp if i == 0 else Vector2i(cx - 9, cy - 8))
	var boss := boss_of(loc_id)                      # a landmark with a master (data/bosses.json): it waits at the thing itself
	if boss != "": b.actor(boss, cx - 3, cy + 1, {"face": 2})
	if not bare: _wild(b, bio, Rect2i(cx - 7, cy - 7, 15, 15))
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4}))

# ================================================================ amusement parks
static func _gen_park(loc_id: String, c: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var W := 60
	var H := 52
	if not c.has("biome"): c["biome"] = "overgrown"
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var danger := clampi(int(c.get("danger", 2)), 1, 5)
	var st := _style(c)
	var cy := H / 2
	var paved := _floor(["cobble", "concrete_cracked"], "gravel")
	var X0 := 6
	var X1 := W - 7
	var car := Vector2i(30, cy)                       # centre of the carousel plaza
	var wheel := Vector2i(13, cy)
	# the midway from the gate to the big wheel, a ring around the carousel, side paths to the staff hut and the funhouse
	b.road([Vector2i(wheel.x, cy), Vector2i(W - 1, cy)], paved, 3)
	b.disc(car.x, car.y, 7.4, paved, true)
	b.disc(wheel.x + 0.5, wheel.y, 5.4, paved, true)
	b.road([Vector2i(car.x, 14), Vector2i(car.x, cy - 7)], paved, 2)
	b.road([Vector2i(car.x, cy + 7), Vector2i(car.x, cy + 11)], paved, 2)
	b.put("t_carousel", car.x - 4, car.y - 4, 0, {"name": "Carousel"}, true)
	b.put("t_ferris", wheel.x - 2, wheel.y - 4, 0, {"name": "Big wheel"}, true)
	# the fence, with the gate in the east and the holes a century makes
	var gaps := {}
	for k in [-1, 0, 1]: gaps[Vector2i(X1, cy + k)] = true
	for i in 7:
		var g := Vector2i(b.rng.randi_range(X0 + 2, X1 - 2), 6 if i % 2 == 0 else H - 7)
		gaps[g] = true; gaps[g + Vector2i(1, 0)] = true
	b.yard(X0, 6, X1 - X0 + 1, H - 12, "fence_chain", gaps)
	b.put(["sign_road_closed", "sign_post"], X1 + 2, cy + 2, 0, {"name": String(c.get("name", "Park"))})
	# ticket booth and kiosk at the gate
	var bsh := _shell(b, st, "booth", "s", 5, 5)
	var lots: Array = []
	if not bsh.is_empty():
		var booth := _building(b, X1 - 7, cy - 3 - int(bsh["h"]), bsh, "s", "booth", "Ticket booth", {"open": true})
		b.setf(int(booth["door"].x), cy - 2, paved, true)
		lots.append(booth)
	b.put(["t_stall", "market_stall"], X1 - 7, cy + 2, 1, {"name": "Ticket kiosk"})
	# stalls along the north side of the midway, benches and lamps along the south side
	var stall_x: Array = [X1 - 12, X1 - 16, 20]
	for i in stall_x.size():
		b.put(["t_stall", "market_stall"] if i != 1 else ["market_stall_b", "market_stall"], int(stall_x[i]), cy - 3, 1, {"name": "Stall"})
		b.put(["w_crate_broken", "crate"], int(stall_x[i]) + 3, cy - 3)
	for bx in [X1 - 13, X1 - 9, 19]: b.put("bench", bx, cy + 2)
	for lx in [X1 - 15, X1 - 4, 22]: _lamp(b, st, lx, cy + 2, lx == X1 - 4 and danger <= 2)
	b.put(["w_vending", "barrel"], X1 - 11, cy + 2, 0, {})
	b.put(["w_jukebox", "crate"], car.x + 9, cy - 3)
	# staff hut in the north, the funhouse shell in the south (entered through its broken front)
	var ssh := _shell(b, st, "staff", "s", 7, 6)
	if not ssh.is_empty():
		var staff := _building(b, car.x - int(ssh["door"]), 13 - int(ssh["h"]) + 1, ssh, "s", "staff", "Staff hut", {"lock": 20 + 5 * danger})
		lots.append(staff)
	var fun := _building(b, car.x - 5, cy + 12, {"roof": "", "w": 11, "h": 7, "door": 5, "mat": "plaster"}, "n", "ruin_store", "Funhouse", {"open": true})
	b.gap(car.x - 1, cy + 12); b.gap(car.x + 1, cy + 12)
	lots.append(fun)
	for info in lots: _furnish(b, info, danger, 0.0 if bare else 1.0)
	_note_in(b, c, lots, "Staff papers")
	var foes := _foes(c, b.rng, 2 + danger / 3)
	var spots: Array = [Vector2i(car.x + 6, cy + 5), Vector2i(wheel.x + 5, cy - 3), fun["free"]]
	for i in foes.size(): _group(b, foes[i], spots[i % spots.size()])
	if not bare: _wild(b, bio, Rect2i(X1 + 1, cy - 3, W, 7), 1.0)
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4}))

# ================================================================ entrances to what lies below
static func entrance_props(c: Dictionary) -> Array:
	## What the way down may be, best first: the place's own "entrance", then what its theme uses in this kind of
	## country (themes.<id>.entrance_by_biome: a blast door in the rock in the mountains, an overgrown bunker in green
	## hill country, a freestanding one on flat and built-up land), then the theme's default and plain hatches.
	var th: Dictionary = DB.sites["themes"][theme_of(c)]
	return [String(c.get("entrance", "")), String((th.get("entrance_by_biome", {}) as Dictionary).get(biome_id(c), "")), String(th.get("entrance", "")),
		"w_ground_hatch", "t_bunker", "hatch_closed"]

static func _entrance(b: B, c: Dictionary, loc_id: String, x1: int, cy: int) -> Vector2i:
	## The way down, its opening on the +x side at column x1. Returns the tile in front of it (spawn "entrance").
	var th := theme_of(c)
	var want: Array = entrance_props(c)
	var nm := b.first(want)
	var sz := b.size(nm, 0)
	var x := x1 - sz.x
	var y := cy - sz.y / 2
	var front := Vector2i(x1, cy)
	for dy in range(-1, sz.y + 1):
		for dx in range(-1, sz.x + 1): b.keep[Vector2i(x + dx, y + dy)] = true
	b.keep[front] = true
	b.keep[front + Vector2i(1, 0)] = true
	var pd := b.put(nm, x, y, 0, {"to": "map:%s:from_up" % map_id(loc_id, 1)}, true)
	if pd.is_empty() and nm.begins_with("bunker_gate") and x >= 0 and b.inb(x, y) and b.inb(x + sz.x - 1, y + sz.y - 1):
		# a door in the rock face stands on the edge rows themselves, where nothing else may
		pd = {"prop": nm, "x": x, "y": y, "to": "map:%s:from_up" % map_id(loc_id, 1)}
		b.raw(pd)
	if pd.is_empty():
		pd = {"prop": "hatch_closed", "x": x1 - 1, "y": cy, "flat": true, "to": "map:%s:from_up" % map_id(loc_id, 1), "name": "Way down"}
		b.props.append(pd)
	if not DB.props.get(String(pd["prop"]), {}).has("name"): pd["name"] = "Way down"
	var num := int(c.get("number", 0))
	if num > 0:                                          # every bunker has its number, painted large on the door (scripts/world/ext/doorsigns.gd)
		pd["number"] = num
		pd["name"] = "%s %02d" % [String(DB.props.get(String(pd["prop"]), {}).get("name", "Bunker door")), num]
	b.spawns["entrance"] = [front.x + 1, front.y]
	return front

static func _gen_entrance(loc_id: String, c: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var W := 40
	var H := 40
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var danger := clampi(int(c.get("danger", 2)), 1, 5)
	var st := _style(c)
	var th := theme_of(c)
	var cy := H / 2
	var cx := W / 2 - 3
	var path := String(bio["path"])
	var nm := b.first(entrance_props(c))
	var urban: bool = nm.begins_with("w_tunnel") or th == "metro" or th == "sewer"
	var rocky: bool = nm.begins_with("w_mine") or th == "cave" or th == "mine"
	# a blast door in a rock face: the rock is the west edge of the map (scripts/systems/borders.gd), the door stands
	# in it with its back on the edge row, and the forecourt is fenced on the three other sides
	var cliff: bool = nm.begins_with("bunker_gate") and not urban and not rocky
	if cliff: cx = b.size(nm, 0).x
	b.road([Vector2i(cx, cy), Vector2i(W - 1, cy)], _floor("asphalt", path) if urban else path, 3 if urban else 2)
	if rocky:
		# a rock face behind the mouth of the mine
		var rock_floor := _floor("rock", path)
		for y in range(cy - 8, cy + 9):
			for x in range(cx - 12, cx + 1):
				var d := Vector2((x - (cx - 6)) / 6.5, (y - cy) / 8.0).length()
				if d < 1.0 + 0.12 * sin(x * 1.7 + y * 0.9):
					b.setf(x, y, rock_floor)
					if x < cx - 1 and d < 0.86: b.wl[y * W + x] = "rock"
		var sz := b.size(nm, 0)
		for y in range(cy - sz.y / 2 - 1, cy - sz.y / 2 + sz.y + 1):
			for x in range(cx - sz.x - 1, cx + 2): b.wl[y * W + x] = ""
		b.disc(cx + 2.0, cy + 0.5, 4.0, rock_floor)
	elif urban:
		b.fill(cx - 7, cy - 4, 14, 9, _floor("concrete_cracked", path), true)
		b.road([Vector2i(cx + 10, 0), Vector2i(cx + 10, H - 1)], _floor("asphalt", path), 3)
	else:
		b.fill(cx - 1, cy - 3, 7, 7, _floor("concrete", path), true)
	var front := _entrance(b, c, loc_id, cx, cy)
	if rocky:
		b.put(["w_lantern", "lamp_floor"], front.x, front.y - 2, 0, {}, true); b.put(["w_crate_wood", "crate"], front.x + 1, front.y + 3)
		b.put("crate_large", front.x + 2, front.y + 3); b.put(["w_rock_uranium", "rock_large"], front.x + 3, front.y - 5)
		b.put("scrap_pile", front.x + 4, front.y + 3); b.put(["w_toolbox", "barrel"], front.x, front.y + 2, 0, {}, true)
		var sh := _shell(b, st, "store", "s", 7, 6)
		if not sh.is_empty():
			var hut := _building(b, cx + 8, cy - 3 - int(sh["h"]), sh, "s", "hut", "Pithead hut", {"open": true})
			for yy in range(cy - 3, cy): b.setf(int(hut["door"].x), yy, path, true)
			_furnish(b, hut, danger, 0.0 if bare else 1.0)
	elif urban:
		_wreck(b, cx + 9, cy - 9, false); _wreck(b, cx + 10, cy + 6, false)
		_lamp(b, st, cx + 7, cy - 6, false); _lamp(b, st, cx + 7, cy + 4, danger <= 2)
		b.put(["w_newsbox", "barrel"], cx + 5, cy - 3, 0, {}, true); b.put(["w_phonebooth", "sign_post"], cx + 5, cy + 3, 0, {}, true)
		_ruin_lot(b, cx - 8, cy - 12, 8, 6, "s", "ruin_shop", false, danger, bare)
		_ruin_lot(b, cx + 13, cy - 11, 7, 6, "s", "ruin_home", b.rng.randf() < 0.5, danger, bare)
		b.put("t_ruin", cx - 9, cy + 7, 0, {"name": "Collapsed house"})
	else:
		# a fenced compound: gate towards the road, a guard hut, cover in front of the door
		var gaps := {}
		for k in [-1, 0, 1]: gaps[Vector2i(cx + 11, cy + k)] = true
		if cliff:
			b.fence(1, cy - 9, cx + 11, cy - 9, "fence_chain", gaps); b.fence(1, cy + 9, cx + 11, cy + 9, "fence_chain", gaps)
			b.fence(cx + 11, cy - 8, cx + 11, cy + 8, "fence_chain", gaps)
		else: b.yard(cx - 9, cy - 9, 21, 19, "fence_chain", gaps)
		b.put("sandbags", front.x + 3, front.y - 3); b.put("sandbags", front.x + 3, front.y + 3)
		b.put(["w_warning_post", "sign_post"], front.x + 1, front.y - 2, 0, {}, true); b.put(["w_warning_post", "sign_post"], front.x + 1, front.y + 2, 0, {}, true)
		b.put(["sign_radiation", "sign_shelter", "sign_post"], cx + 13, cy + 2, 0, {"name": String(c.get("name", "Sign"))})
		var sh := _shell(b, st, "gatehouse", "s", 5, 5)
		if not sh.is_empty():
			var hut := _building(b, cx + 4, cy - 3 - int(sh["h"]), sh, "s", "gatehouse", "Guard hut", {"open": b.rng.randf() < 0.5})
			for yy in range(cy - 3, cy): b.setf(int(hut["door"].x), yy, path, true)
			_furnish(b, hut, danger, 0.0 if bare else 1.0)
		b.put(["w_floodlight", "lamp_floor"], cx + 9, cy + 3)
		b.put(["w_trunk_duffel", "footlocker"], cx + 2, cy + 6); b.put("barrel", cx + 3, cy + 6); b.put("crate_large", cx + 4, cy + 6)
		_wreck(b, cx + 15, cy - 4, true, false)
	_note(b, c, front.x + 4, front.y + 4, ["w_crate_broken", "footlocker"], "Scavenger's bundle")
	if danger >= 2:
		var foes := _foes(c, b.rng, 1)
		for g in foes: _group(b, g, Vector2i(cx + 6, cy + 9))
	# in front of a door in the rock nothing tall grows: the door and its number stay in view
	if not bare: _wild(b, bio, Rect2i(0, cy - 5, cx + 12, 16) if cliff else Rect2i(cx - 2, cy - 4, 10, 9))
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	var meta := {"spawn_face": 4}
	if cliff: meta["border_force"] = {"w": Borders.rock_of(String(bio["id"]))}
	return b.to_def(_meta(c, bio, meta))

# ================================================================ facility grounds
static func _gen_facility(loc_id: String, c: Dictionary, attempt: int, bare: bool) -> Dictionary:
	var W := 56
	var H := 50
	var s := _start(loc_id, c, W, H, attempt)
	var b: B = s["b"]
	var bio: Dictionary = s["bio"]
	var danger := clampi(int(c.get("danger", 2)), 1, 5)
	var st := _style(c)
	st["work_mat"] = "concrete"
	var cy := H / 2
	var X0 := 6
	var X1 := W - 7
	var asph := _floor("asphalt", "gravel")
	var conc := _floor("concrete", "gravel")
	# access road through the gate into a concrete yard
	b.fill(15, cy - 4, 27, 9, conc)
	b.road([Vector2i(22, cy), Vector2i(W - 1, cy)], asph, 3)
	var gaps := {}
	for k in [-1, 0, 1]: gaps[Vector2i(X1, cy + k)] = true
	b.yard(X0, 6, X1 - X0 + 1, H - 12, "fence_chain", gaps)
	b.put(["w_warning_post", "sign_post"], X1 + 1, cy - 2); b.put(["sign_road_closed", "sign_post"], X1 + 2, cy + 2, 0, {"name": String(c.get("name", "Sign"))})
	# buildings along the north side of the yard, doors to the yard; the garage in the south-west, door to the east
	var lots: Array = []
	var roles: Array = ["lab", "office", "gatehouse"]
	var bx := 17
	for role in roles:
		var sh := _shell(b, st, String(role), "s", 5 if role == "gatehouse" else 7, 6)
		if sh.is_empty(): continue
		if role == "gatehouse": bx = X1 - 7
		var info := _building(b, bx, cy - 5 - int(sh["h"]) + 1, sh, "s", String(role), {"lab": "Laboratory", "office": "Offices", "gatehouse": "Gatehouse"}[role], {"open": role != "lab", "lock": 0 if role != "lab" else 30 + 6 * danger})
		if role == "gatehouse":
			for yy in range(cy - 4, cy - 1): b.setf(int(info["door"].x), yy, conc, true)
		lots.append(info)
		bx += int(sh["w"]) + 3
	var gsh := _shell(b, st, "garage", "e", 7, 6)
	if not gsh.is_empty():
		b.fill(15, cy + 5, 5, 8, conc)
		lots.append(_building(b, 14 - int(gsh["w"]) + 1, cy + 6, gsh, "e", "garage", "Garage", {"open": true}))
	for info in lots: _furnish(b, info, danger, 0.0 if bare else 1.0)
	# the way down at the head of the yard
	var front := _entrance(b, c, loc_id, 21, cy)
	b.put(["w_warning_light", "w_warning_post", "sign_post"], front.x + 1, front.y - 2, 0, {}, true)
	b.put(["w_warning_light", "w_warning_post", "sign_post"], front.x + 1, front.y + 2, 0, {}, true)
	# plant in the south of the yard: tanks, containers in a row, the power corner behind its own fence
	b.put(["w_watertower", "water_tank"], 22, cy + 6); b.put("water_tank", 25, cy + 6); b.put("pipe_cluster", 28, cy + 7)
	b.put("cargo_container", 22, cy + 10); b.put("cargo_container", 22, cy + 13); b.put("cargo_container", 30, cy + 13)
	b.put(["w_generator", "generator"], 33, cy + 7); b.put("transformer", 36, cy + 7); b.put("transformer", 37, cy + 7)
	b.fence(32, cy + 9, 38, cy + 9, "fence_chain", {Vector2i(35, cy + 9): true})
	b.put(["w_toxic_barrels", "barrel_toxic"], 31, cy + 10); b.put("barrel", 39, cy + 6); b.put("barrel", 40, cy + 6)
	b.put(["w_floodlight", "lamp_floor"], 16, cy - 4); b.put(["w_floodlight", "lamp_floor"], 41, cy + 4)
	# parking bays by the gate
	b.fill(X1 - 8, cy + 3, 8, 7, asph)
	_wreck(b, X1 - 7, cy + 4, false, false); _wreck(b, X1 - 3, cy + 4, false, false)
	_lamp(b, st, X1 - 9, cy + 2, danger <= 2); _lamp(b, st, W - 4, cy + 2, false)
	_note_in(b, c, lots, "Site records")
	var foes := _foes(c, b.rng, 1 + danger / 2)
	var spots: Array = [Vector2i(30, cy + 2), Vector2i(26, cy + 9), Vector2i(36, cy - 2)]
	for i in foes.size(): _group(b, foes[i], spots[i % spots.size()])
	if not bare: _wild(b, bio, Rect2i(14, cy - 5, 30, 20), 0.7)
	b.spawns["default"] = [W - 3, cy]
	b.prune(Vector2i(W - 3, cy))
	return b.to_def(_meta(c, bio, {"spawn_face": 4}))
