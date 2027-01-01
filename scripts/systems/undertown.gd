extends RefCounted
## The ways down into the drains under towns that are not made by hand (data/undertown.json). Their streets are generated, and may lie in a save since long before there
## was anything under them, so the cover is put into the finished map when somebody walks in: always on the same paved spot near the middle, in the open.
##   "<location>": {"map": drains map, "spawn": where one comes out below, "prop", "name", "desc", "say": what one notices up here, "if"}
## The map below leads back to "map:s_<location>:under". Towns made by hand have their covers in data/map_adds/undertown.json.
const PAVED := ["cobble", "concrete", "concrete_cracked", "asphalt", "gravel", "wood_planks", "dirt", "sand", "rock", "salt_flat", "ash", "snow"]
static var _conf = null

static func conf(loc_id: String) -> Dictionary:
	if _conf == null: _conf = DB.read_json("res://data/undertown.json", {})
	var c = (_conf as Dictionary).get(loc_id, {})
	return c if c is Dictionary else {}

static func loc_of(map_id: String) -> String:
	conf("")
	for id in _conf:
		if _conf[id] is Dictionary and String(_conf[id]["map"]) == map_id: return id
	return ""

static func way_in(map_id: String, def: Dictionary) -> void:
	if not map_id.begins_with("s_") or def.is_empty(): return
	var c := conf(map_id.substr(2))
	if c.is_empty() or (def.get("spawns", {}) as Dictionary).has("under"): return
	var t := spot(def)
	if t.x < 0: return
	def["spawns"]["under"] = [t.x, t.y + 1]
	(def["props"] as Array).append({"prop": String(c.get("prop", "sw_manhole")), "x": t.x, "y": t.y, "id": "under_way", "flat": true, "solid": false, "name": String(c["name"]), "desc": String(c["desc"]),
		"use": ["sfx('door_metal')", "goto_map('%s', '%s')" % [c["map"], c.get("spawn", "default")]]})
	if c.has("say"):
		if not def.has("triggers"): def["triggers"] = []
		(def["triggers"] as Array).append({"id": "under_say", "x": t.x - 3, "y": t.y - 3, "w": 7, "h": 7, "stop": false, "if": "not visited('%s')" % c["map"], "do": ["say('%s')" % String(c["say"]).replace("'", "\\'")]})

static func spot(def: Dictionary) -> Vector2i:
	## A paved tile with nothing round it and no wall in front that would hide it; the nearest one to the middle of the town.
	var w := int(def["w"])
	var h := int(def["h"])
	var core: Array = def.get("core", [0, 0, w, h])
	var mid := Vector2(float(core[0]) + float(core[2]) * 0.5, float(core[1]) + float(core[3]) * 0.5)
	var taken := {}
	var man: Dictionary = DB.manifests["props"]
	for pd in def.get("props", []):
		for t in load("res://scripts/systems/sites.gd")._tiles(man, pd): taken[t] = true
	for a in def.get("actors", []): taken[Vector2i(int(a["x"]), int(a["y"]))] = true
	for k in def["spawns"]: taken[Vector2i(int(def["spawns"][k][0]), int(def["spawns"][k][1]))] = true
	var best := Vector2i(-1, -1)
	var far := 1.0e9
	for rank in [PAVED.slice(0, 6), PAVED]:
		for y in range(int(core[1]) + 6, int(core[1]) + int(core[3]) - 6):
			for x in range(int(core[0]) + 6, int(core[0]) + int(core[2]) - 6):
				var d := Vector2(x, y).distance_squared_to(mid)
				if d >= far or not rank.has(String(def["floor_key"].get(String(def["floor"][y])[x], ""))): continue
				var ok := true
				for dy in range(-1, 5):
					for dx in range(-1, 5):
						var row := String(def["walls"][y + dy])              # (rows end where the last wall stands)
						if (x + dx < row.length() and row[x + dx] != "." and row[x + dx] != " ") or (dx < 2 and dy < 3 and taken.has(Vector2i(x + dx, y + dy))): ok = false
					if not ok: break
				if ok:
					for z in def.get("zones", []):
						if Rect2i(int(z["x"]), int(z["y"]), int(z["w"]), int(z["h"])).grow(1).has_point(Vector2i(x, y)) and (z.has("roof") or z.get("indoor", false)): ok = false
				if ok:
					far = d
					best = Vector2i(x, y)
		if best.x >= 0: return best
	return best
