extends RefCounted
## Ponds and small lakes with modelled banks (assets/lakes, made by tools/art_lakes.py). A map lists them in its def:
## "lakes": [{"id": "wald_reed_pond", "x": 20, "y": 14, "look": "pond"}], x and y the tile corner in the middle of the lake,
## look an entry of data/water.json (left out: the water of the map's biome). This is the ground plan of it all; the
## pictures are drawn by scripts/world/ext/lakes.gd and the wild maps get theirs from place() (data/biomes.json, "lakes").

static func art(id: String) -> Dictionary:
	return DB.manifests.get("lakes", {}).get(id, {})

static func plan(id: String, x: int, y: int) -> Dictionary:
	## tile -> "~" water, "#" rock or timber that gives cover, "H" rock higher than a man, "," bank (walkable, nothing stands there).
	var out := {}
	var e := art(id)
	if e.is_empty(): return out
	var ox := x - int(e["size"][0]) / 2
	var oy := y - int(e["size"][1]) / 2
	var rows: Array = e["grid"]
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			if row[i] != ".": out[Vector2i(ox + i, oy + j)] = row[i]
	return out

static func tiles(def: Dictionary) -> Dictionary:
	## The same for every lake of a map.
	var out := {}
	for l in def.get("lakes", []): out.merge(plan(String(l["id"]), int(l["x"]), int(l["y"])))
	return out

static func place(rng_seed: int, conf: Dictionary, w: int, h: int, free: Callable, tight: Dictionary = {}) -> Array:
	## Finds room for the lakes of a wild map. conf: {"chance": 0..1, "list": [[id, weight]..], "max": 2}; free(tile, kind) -> bool
	## says whether a tile may become part of a lake; tight: edge id -> true, edges that are closed and need more distance.
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("lakes:%d" % rng_seed)            # (seeds that lie close together start with much the same number)
	if rng.randf() > float(conf.get("chance", 0.0)): return out
	var table: Array = []
	for e in conf.get("list", []):
		if not art(String(e[0])).is_empty(): table.append([String(e[0]), float(e[1])])
	var taken := {}
	var left := int(conf.get("max", 2))
	var fails := 0
	while left > 0 and not table.is_empty() and fails < 5:
		var total := 0.0
		for e in table: total += e[1]
		var r := rng.randf() * total
		var pick := 0
		while pick < table.size() - 1 and r > table[pick][1]:
			r -= table[pick][1]
			pick += 1
		var id: String = table[pick][0]
		table.remove_at(pick)
		var found := false
		var shape := plan(id, 0, 0)
		var spots: Array = []                 # every place it could lie, in a random order: the large ones fit hardly anywhere
		for y in range(5, h - 5):
			for x in range(5, w - 5): spots.append(Vector2i(x, y))
		for i in range(spots.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp: Vector2i = spots[i]
			spots[i] = spots[j]
			spots[j] = tmp
		for at: Vector2i in spots:
			var ok := true
			for q: Vector2i in shape:
				var k: String = shape[q]
				var t: Vector2i = q + at
				if t.x < (8 if tight.has("w") else 2) or t.y < (8 if tight.has("n") else 2) or t.x > w - (9 if tight.has("e") else 3) or t.y > h - (9 if tight.has("s") else 3) \
						or taken.has(t) or not free.call(t, k):
					ok = false
					break
			if not ok: continue
			for q: Vector2i in shape:
				for dy in range(-2, 3):
					for dx in range(-2, 3): taken[q + at + Vector2i(dx, dy)] = true
			out.append({"id": id, "x": at.x, "y": at.y})
			left -= 2 if shape.size() > 90 else 1
			found = true
			break
		if not found: fails += 1
	return out

static func banks(lakes: Array, rng_seed: int, table: Array) -> Array:
	## Plants at the water's edge, in tufts of a few tiles: [{"prop", "x", "y", "solid": false}]. table: "banks" of data/biomes.json
	## ([[prop, weight]..]); only for banks whose picture has no reeds of its own. They stand on bank tiles, where nothing else does.
	var out: Array = []
	var man: Dictionary = DB.manifests.get("props", {})
	var kinds: Array = []
	var total := 0.0
	for e in table:
		if not man.has(String(e[0])): continue
		kinds.append(e)
		total += float(e[1])
	if kinds.is_empty(): return out
	var rng := RandomNumberGenerator.new()
	var nz := FastNoiseLite.new()
	nz.seed = rng_seed & 0x7fffffff
	nz.frequency = 0.23
	for l in lakes:
		rng.seed = hash("banks:%d:%d:%d" % [rng_seed, int(l["x"]), int(l["y"])])
		var shape := plan(String(l["id"]), int(l["x"]), int(l["y"]))
		for t: Vector2i in shape:
			if shape[t] != ",": continue
			var wet := false
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if String(shape.get(t + d, "")) == "~": wet = true
			var roll := rng.randf() * total
			if not wet or nz.get_noise_2d(t.x, t.y) + rng.randf_range(-0.15, 0.15) < 0.02: continue
			for e in kinds:
				roll -= float(e[1])
				if roll <= 0.0:
					out.append({"prop": String(e[0]), "x": t.x, "y": t.y, "solid": false})
					break
	return out
