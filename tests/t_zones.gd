extends Node
## The world map and the land behind it (headless):  godot --headless --path . -- --test=t_zones
## The picture assets/ui/worldmap.webp is painted from assets/ui/worldmap_zones.png (tools/art_worldmap.py). This test holds the
## game to it: the biome shown at a point is the biome of the map the player gets there, for places and for open country.
## Prints ZONES OK when all passed.
const Travel = preload("res://scripts/systems/travel.gd")
const Sites = preload("res://scripts/systems/sites.gd")
var main
var fails := 0

func ok(cond: bool, what: String) -> void:
	if not cond: fails += 1
	print("  ok   " if cond else "  FAIL ", what)

func _ready() -> void:
	await get_tree().process_frame
	G.reset()
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "survival"]})
	_picture()
	_places()
	await _land()
	print("ZONES OK" if fails == 0 else "ZONES FAILED (%d)" % fails)
	get_tree().quit()

func _picture() -> void:
	var im := Travel.zone_image()
	ok(im != null and Vector2(im.get_size()) == Travel.MAP_SIZE, "the zones cover the whole map, one pixel per map unit")
	var pic: Texture2D = DB.tex("ui/worldmap.webp")
	ok(pic != null and absf(pic.get_size().aspect() - Travel.MAP_SIZE.aspect()) < 0.001 and pic.get_width() >= 3000, "the picture has the same shape and is much finer")
	var n := {}
	for y in range(2, 1250, 5):
		for x in range(2, 1500, 5):
			var z := Travel.zone_at(Vector2(x, y))
			n[z] = int(n.get(z, 0)) + 1
	var bad: Array = []
	for z in Travel.ZONES:
		if not n.has(z): bad.append("%s is nowhere" % z)
		if z != "sea" and not DB.biomes.has(z): bad.append("%s is no biome" % z)
	ok(bad.is_empty() and not n.has(""), "every zone is on the map and is a biome of data/biomes.json %s" % [bad])
	ok(Travel.zone_at(Vector2(-5, 10)) == "" and Travel.zone_at(Vector2(750, 60)) == "sea" and Travel.land_zone(Vector2(750, 60)) == "coast", "off the map is nothing, the north is sea, its edge is shore")
	# shown on the picture: snow is bright, sea is dark and blue
	var pim := pic.get_image()
	if pim.is_compressed(): pim.decompress()
	var k := float(pim.get_width()) / Travel.MAP_SIZE.x
	var sum := {"snowfield": Vector3.ZERO, "sea": Vector3.ZERO, "forest": Vector3.ZERO, "wasteland": Vector3.ZERO}
	var cnt := {}
	for y in range(40, 1210, 7):
		for x in range(40, 1460, 7):
			var z := Travel.zone_at(Vector2(x, y))
			if not sum.has(z): continue
			var c := pim.get_pixel(int(x * k), int(y * k))
			sum[z] += Vector3(c.r, c.g, c.b)
			cnt[z] = int(cnt.get(z, 0)) + 1
	for z in sum: sum[z] /= float(cnt[z])
	ok(sum["snowfield"].x > sum["wasteland"].x + 0.12 and sum["snowfield"].z > sum["wasteland"].z + 0.2, "snow is the brightest land")
	ok(sum["forest"].y > sum["forest"].x and sum["wasteland"].x > sum["wasteland"].z, "woods are green, the waste is brown")
	ok(sum["sea"].z > sum["sea"].x, "the sea is blue")

func _places() -> void:
	var bad: Array = []
	var snow: Array = []
	var n := 0
	for id in DB.locations:
		var loc = DB.locations[id]
		if not (loc is Dictionary) or not loc.has("x"): continue
		var z := Travel.zone_at(Travel.loc_pos(loc))
		if z == "sea": bad.append("%s lies in the sea" % id)
		var hm := Sites.hand_map(id)
		var is_: String
		if hm != "":
			var def := DB.map(hm)
			if not bool(def.get("outdoor", false)): continue
			is_ = String(def.get("biome", DB.regions[loc["region"]]["biome"]))
		else:
			if not Sites.can_enter(id): continue
			is_ = Sites.biome_id(Sites.conf(id))
		n += 1
		if z == "snowfield": snow.append(id)
		if is_ == "glassfield": is_ = "heath"      # fused land is a piece of the heath (tools/art_worldmap.py)
		if is_ != z: bad.append("%s: shown as %s, is %s" % [id, z, is_])
	ok(n > 120 and bad.is_empty(), "all %d places lie in the country the map shows %s" % [n, bad])
	print("       in the snow: ", snow)
	if snow.is_empty(): return
	var sd := Sites.build(snow[0])
	ok(String(sd.get("biome", "")) == "snowfield" and _share(sd, "snow") > 0.3, "%s stands in the snow (%d%% of the ground)" % [snow[0], int(100 * _share(sd, "snow"))])

func _share(def: Dictionary, fl: String) -> float:
	var n := 0
	var t := 0
	for row in def["floor"]:
		for ch in String(row):
			t += 1
			if String(def["floor_key"].get(ch, "")) == fl: n += 1
	return float(n) / maxf(1.0, t)

func _spot(zone: String) -> Vector2:
	## a point well inside a zone
	for r in [14, 7, 3]:
		for y in range(60, 1190, 6):
			for x in range(60, 1440, 6):
				var p := Vector2(x, y)
				if Travel.zone_at(p) != zone: continue
				var inside := true
				for o in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]: inside = inside and Travel.zone_at(p + o) == zone
				if inside: return p
	return Vector2.ZERO

func _land() -> void:
	var gs := GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	G.world_map()
	var w = gs.window
	ok(w != null and gs.window_name == "worldmap", "the world map opens")
	if w == null: return
	w.encounters_enabled = false
	for z in Travel.ZONES:
		if z == "sea": continue
		var p := _spot(z)
		w._pos = p
		var id: String = w._wild_map({"id": "", "kind": "event", "title": "Open country", "text": "", "region": [w._region_id()], "weight": 1, "danger": 1, "actors": []})
		var def: Dictionary = G.state["maps"].get(id, {}).get("def", {})
		ok(String(def.get("biome", "")) == z and w.land_name(p).begins_with(String(DB.biomes[z]["name"])), "%s at %s: the map there is %s, the pointer says \"%s\"" % [z, p, def.get("biome", "?"), w.land_name(p)])
		if z == "snowfield": ok(_share(def, "snow") > 0.5, "deep snow covers it (%d%%)" % int(100 * _share(def, "snow")))
		G.state["maps"].erase(id)
	# the whole way as a player goes it: click on snow, walk there, look around
	var to := _spot("snowfield")
	w._pos = to + Vector2(0, 9)
	ok(w.travel_to(to), "a click on snow sends the party there")
	var n := 0
	while w.is_travelling() and n < 4000:
		w._process(0.1)
		n += 1
	ok(w.party_pos().distance_to(to) < 0.6 and w._terrain() == "snow", "they arrive, in deep snow")
	w.look_around()
	for i in 600:
		await get_tree().process_frame
		if gs.map != null and String(gs.map.def.get("biome", "")) == "snowfield": break
	ok(gs.map != null and String(gs.map.def.get("biome", "")) == "snowfield", "and stand in the snow")
