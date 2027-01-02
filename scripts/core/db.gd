extends Node
## Static game data. Every category is a folder (or single file) of JSON under res://data.
## Each JSON file is a dictionary {id: definition}; files of one category are merged.

var skills := {}
var attrs := {}
var traits := {}
var backgrounds := {}
var perks := {}
var mutations := {}
var items := {}
var affixes := {}
var specials := {}        # data/specials.json: the one special property of a rare weapon (item key "special"), written like an affix
var actors := {}
var loot := {}
var dialogues := {}
var quests := {}
var factions := {}
var locations := {}
var regions := {}
var encounters := {}
var recipes := {}
var lore := {}
var statuses := {}
var endings := {}
var events := {}
var vehicles := {}
var props := {}          # data/props.json: default behaviour per prop sprite (light, container, station, name)
var biomes := {}         # data/biomes.json
var sites := {}          # data/sites*.json: templates that turn a world location into a map
var bosses := {}         # data/bosses.json
var puzzles := {}        # data/puzzles.json
var manifests := {"chars": {}, "props": {}, "walls": {}, "roofs": {}, "flora": {}, "hands": {}, "wear": {}, "lakes": {}}
var _maps := {}
var map_adds := {}       # data/map_adds/*.json, see map()
var _tex := {}

const CATS := ["skills", "attrs", "traits", "backgrounds", "perks", "mutations", "items", "affixes", "specials", "actors", "loot",
	"dialogues", "quests", "factions", "locations", "regions", "encounters", "recipes", "lore", "statuses", "endings", "events", "vehicles", "props", "biomes", "sites", "bosses", "puzzles"]

func _ready() -> void:
	for c in CATS:
		set(c, _load_cat(c))
	for m in manifests:
		manifests[m] = read_json("res://assets/%s/manifest.json" % m, {})
	var ad := "res://data/map_adds"
	if DirAccess.dir_exists_absolute(ad):
		var files := Array(DirAccess.get_files_at(ad))
		files.sort()
		for f in files:
			if not f.ends_with(".json"): continue
			var d = read_json(ad + "/" + f)
			if not (d is Dictionary): continue
			for mid in d:
				if not map_adds.has(mid): map_adds[mid] = {}
				for k in d[mid]:
					if d[mid][k] is Array: map_adds[mid][k] = (map_adds[mid].get(k, []) as Array) + (d[mid][k] as Array)
	for id in items:
		items[id]["id"] = id
	for id in actors:
		actors[id]["id"] = id
	apply_quality.call_deferred()      # A39: texture detail of the settings, once G has read them

func read_json(path: String, default = null):
	if not FileAccess.file_exists(path):
		return default
	var txt := FileAccess.get_file_as_string(path)
	var j := JSON.new()
	if j.parse(txt) != OK:
		push_error("JSON error in %s line %d: %s" % [path, j.get_error_line(), j.get_error_message()])
		return default
	return j.data

func _load_cat(cat: String) -> Dictionary:
	var out := {}
	var single = read_json("res://data/%s.json" % cat)
	if single is Dictionary:
		out.merge(single, true)
	var dir := "res://data/%s" % cat
	if DirAccess.dir_exists_absolute(dir):
		var files := Array(DirAccess.get_files_at(dir))
		files.sort()
		for f in files:
			if f.ends_with(".json"):
				var d = read_json(dir + "/" + f)
				if d is Dictionary:
					out.merge(d, true)
	return out

func map(id: String) -> Dictionary:
	if not _maps.has(id):
		var d: Dictionary = read_json("res://data/maps/%s.json" % id, {})
		# data/map_adds/*.json: {map_id: {actors: [], props: [], triggers: [], zones: []}} is appended to a hand-made map,
		# so content can be placed on an existing map without touching the file of its author
		var adds: Dictionary = map_adds.get(id, {})
		for k in adds:
			if adds[k] is Array: d[k] = (d.get(k, []) as Array) + (adds[k] as Array)
		if not d.is_empty(): load("res://scripts/systems/outland.gd").for_hand(d, id)      # the wide land around it
		_maps[id] = d
	return _maps[id]

func has_map(id: String) -> bool:
	return FileAccess.file_exists("res://data/maps/%s.json" % id)

func tex(path: String) -> Texture2D:
	if _tex.has(path):
		var inf = _tex_info.get(path)                    # A39: remember when it was last asked for
		if inf != null: inf[1] = _tex_clock
		return _tex[path]
	var t0 := Time.get_ticks_usec()
	var t: Texture2D = null
	var p := _tex_res(path)
	if p != "":
		if _tex_pending.has(path):                       # A39: a loader thread has it or will have it (tex_begin)
			_tex_pending.erase(path)
			t = _tex_take(path, p)
		else: t = load(p)
	if t == null and (OS.has_feature("editor") or not OS.has_feature("template")):
		# development run: art that was written after the last import pass is read straight from disk
		for ext in [".png", ".webp"]:
			var fp := ProjectSettings.globalize_path("res://assets/" + path.get_basename() + ext)
			if FileAccess.file_exists(fp):
				var img := Image.load_from_file(fp)
				if img != null:
					img.generate_mipmaps()
					t = ImageTexture.create_from_image(img)
					break
	if t != null and tex_half and _tex_hi(path): t = _tex_halved(t)
	_tex[path] = t
	if t != null:
		var keep := true
		for pre in TEX_EVICT:
			if path.begins_with(pre): keep = false
		_tex_info[path] = [_tex_bytes(t), _tex_clock, keep]
	tex_loads += 1
	tex_ms += float(Time.get_ticks_usec() - t0) / 1000.0
	return t

# ---------------------------------------------------------------- ground materials (shaders/floor.gdshader)
## Floors whose tile is a built pattern (setts, tiles, boards, plates): the shader must not weave a shifted copy in.
const FLOOR_GRID := ["asphalt", "asphalt_overgrown", "carpet_red", "cobble", "concrete_cracked", "metal_grate", "metal_plate", "deck_steel", "salt_flat",
	"tiles_clinic", "tiles_dark", "wood_planks", "water", "toxic", "glass_ground", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play"]
const FLOOR_FIRM := ["concrete", "concrete_cracked", "asphalt", "asphalt_overgrown", "cobble", "tiles_clinic", "tiles_dark", "carpet_red", "wood_planks", "metal_plate", "deck_steel", "metal_grate", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play"]
var _floor_mats := {}
var _floor_noise: Texture2D = null
var _floor_flat: Texture2D = null

func floor_mat(ft: String) -> ShaderMaterial:
	## One material per floor type: large-scale variation, no visible repeat, and soft irregular edges where one ground
	## lies over the next. Used by MapView._build_floor, the flora extension's land beyond the edge and anything else
	## that draws a floor texture with UV = tile / 8.
	if _floor_mats.has(ft): return _floor_mats[ft]
	if _floor_noise == null:
		var chans: Array = []
		for i in 3:
			var fn := FastNoiseLite.new()
			fn.seed = 4177 + i * 131
			fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
			fn.frequency = 0.024
			fn.fractal_octaves = 4
			fn.fractal_gain = 0.55
			chans.append(fn.get_seamless_image(256, 256, false, false, 0.25))
		var img := Image.create(256, 256, true, Image.FORMAT_RGB8)
		for y in 256:
			for x in 256:
				img.set_pixel(x, y, Color(chans[0].get_pixel(x, y).r, chans[1].get_pixel(x, y).r, chans[2].get_pixel(x, y).r))
		img.generate_mipmaps()
		_floor_noise = ImageTexture.create_from_image(img)
		var flat := Image.create(4, 4, false, Image.FORMAT_L8)
		flat.fill(Color(0.5, 0.5, 0.5))
		_floor_flat = ImageTexture.create_from_image(flat)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/floor.gdshader")
	m.set_shader_parameter("noise_tex", _floor_noise)
	var h := tex("floors_h/%s.png" % ft)
	m.set_shader_parameter("hmap", h if h != null else _floor_flat)
	m.set_shader_parameter("mix_on", 0.0 if FLOOR_GRID.has(ft) else 1.0)
	m.set_shader_parameter("edge_k", 0.45 if FLOOR_FIRM.has(ft) else 1.0)      # built ground keeps a straighter edge
	_floor_mats[ft] = m
	return m

# --- water (data/water.json, shaders/water.gdshader, shaders/lake.gdshader)
var _water = null
var _water_mats := {}
var _water_rain := 0.0
var _water_ice := [0.0, 0.0]
func water_data() -> Dictionary:
	if _water == null:
		var d = read_json("res://data/water.json", {})
		_water = d if d is Dictionary else {}
	return _water

func water_of_biome(biome: String) -> String:
	return String(water_data().get("biomes", {}).get(biome, "muddy"))

func water_mat(ft: String, look: String, shader := "water") -> ShaderMaterial:
	## The material of a sheet of water: `look` is a name in data/water.json; a floor with a look of its own (toxic) keeps it.
	look = String(water_data().get("floors", {}).get(ft, look))
	var key := shader + ":" + look
	if _water_mats.has(key): return _water_mats[key]
	floor_mat("dirt")                                        # makes the noise
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	m.set_shader_parameter("noise_tex", _floor_noise)
	var e: Dictionary = water_data().get("looks", {}).get(look, {})
	for k in e: m.set_shader_parameter(k, Color(String(e[k])) if e[k] is String else float(e[k]))
	m.set_shader_parameter("rain", _water_rain)
	m.set_shader_parameter("ice", _water_ice[0])
	m.set_shader_parameter("ice_snow", _water_ice[1])
	_water_mats[key] = m
	return m

func floor_noise() -> Texture2D:
	## The noise all shaders of the ground share.
	floor_mat("dirt")
	return _floor_noise

var _weather = null
func weather(kind: String) -> Dictionary:
	## A kind of weather (data/weather.json); {} when there is none of that name.
	if _weather == null:
		var d = read_json("res://data/weather.json", {})
		_weather = d if d is Dictionary else {}
	var e = _weather.get(kind)
	return e if e is Dictionary else {}

func weathers() -> Array:
	## The names of all kinds.
	weather("clear")
	return _weather.keys().filter(func(k): return _weather[k] is Dictionary)

func water_rain(k: float) -> void:
	## Rings of falling drops on every water: 0 none, 1 rain.
	_water_rain = k
	for key in _water_mats: _water_mats[key].set_shader_parameter("rain", k)

func water_ice(ice: float, snow: float) -> void:
	## Ice on every water of the map: 0 none, 0.5 a rim along the shore, 1 frozen over; snow: how much lies there (ext/sky.gd).
	_water_ice = [ice, snow]
	for key in _water_mats:
		_water_mats[key].set_shader_parameter("ice", ice)
		_water_mats[key].set_shader_parameter("ice_snow", snow)

var _floor_rgb = null
func floor_rgb() -> Dictionary:
	## floor -> [red, green, blue]: the average colour of every ground texture (data/floor_tones.json, written by
	## tools/art_floor_tones.py). MapView tints the grounds of a map towards each other with it.
	if _floor_rgb == null:
		var d = read_json("res://data/floor_tones.json", {})
		_floor_rgb = d.get("tones", {}) if d is Dictionary else {}
	return _floor_rgb

# ---------------------------------------------------------------- A39: texture cache (docs/PERFORMANCE.md)
## World art is loaded when a map asks for it and freed when no node uses it any more. MapView.load_map() calls
## tex_begin(paths it knows it will need): unused art of earlier maps is freed (least recently used first, until what is
## left fits into tex_keep_bytes) and the missing textures are loaded on worker threads; tex() collects them, and
## tex_end() collects whatever was asked for but not used. Texture detail HALF (G.settings["tex_quality"] == 0) loads
## high resolution art (manifest "s": 2) without its largest mipmap and sets "s" to 1, so nothing else has to know.
const TEX_EVICT := ["chars/", "props/", "roofs/", "walls/", "floors/", "flora/", "lakes/"]      # art that nodes hold by reference; interface art is never freed
var tex_keep_bytes := 256 * 1024 * 1024    # video memory (estimate) that unused world art may keep for the way back
var tex_threads := true                    # false: the main thread loads everything itself, as it did before (measurements)
var tex_half := false
var tex_loads := 0                         # counters for tests/t_perf.gd
var tex_ms := 0.0
var tex_freed := 0
var _tex_info := {}                        # path -> [bytes of video memory (estimate), clock of the last request, never free]
var _tex_clock := 0
var _tex_pending := {}                     # path -> resource path: asked for by tex_begin(), not yet collected by tex()
var _tex_queue: Array = []                 # [path, resource path] no thread has started yet    (these three: _tex_mutex)
var _tex_loaded := {}                      # path -> texture, written by the loader threads
var _tex_stop := false
var _tex_mutex := Mutex.new()
var _tex_workers: Array = []               # Thread

func _tex_res(path: String) -> String:
	## Resource path of an imported texture, "" when the file is not imported.
	var p := "res://assets/" + path
	if ResourceLoader.exists(p): return p
	if p.ends_with(".png") and ResourceLoader.exists(p.trim_suffix(".png") + ".webp"): return p.trim_suffix(".png") + ".webp"      # high resolution sheets are stored as WebP
	return ""

func _tex_bytes(t: Texture2D) -> int:
	## Video memory of a texture with its mipmaps: 4 bytes a pixel, 1 when the GPU keeps it block compressed (BC7, BC3).
	var bpp := 4.0
	if t is CompressedTexture2D:
		var lp: String = t.load_path
		if lp.contains(".bptc.") or lp.contains(".s3tc.") or lp.contains(".astc.") or lp.contains(".etc2."): bpp = 1.0
	elif t is ImageTexture and int(t.get_format()) >= Image.FORMAT_DXT1: bpp = 1.0
	return int(t.get_width() * t.get_height() * bpp * 4.0 / 3.0)

func _tex_hi(path: String) -> bool:
	var parts := path.get_basename().split("/")
	if parts.size() != 2: return false
	if parts[0] == "critters": return true
	if parts[0] == "flora": return path.get_file() == String(manifests["flora"].get("atlas", {}).get("file", ""))
	if parts[0] == "lakes": parts[1] = parts[1].trim_suffix("_w").trim_suffix("_t")
	var e = manifests.get(parts[0], {}).get(parts[1])
	if e == null and parts[0] == "chars" and parts[1].contains("_p"): e = manifests["chars"].get(parts[1].get_slice("_p", 0))      # a further page of an atlas
	return e is Dictionary and int(e.get("s0", e.get("s", 1))) >= 2

func _tex_halved(t: Texture2D) -> Texture2D:
	## The same picture at half size: its own mipmap chain without the first level (no resampling, any format).
	var img := t.get_image()
	if img == null or img.is_empty() or img.get_width() < 8 or img.get_height() < 8: return t
	var out: Image = null
	if img.has_mipmaps():
		out = Image.create_from_data(maxi(1, img.get_width() >> 1), maxi(1, img.get_height() >> 1), true, img.get_format(), img.get_data().slice(img.get_mipmap_offset(1)))
	if out == null or out.is_empty():
		out = img
		if out.is_compressed(): out.decompress()
		out.shrink_x2()
		out.generate_mipmaps()
	return ImageTexture.create_from_image(out)

func apply_quality() -> void:
	## Texture detail of the settings. Called when the game starts and by tex_begin(); sprites that exist keep what they have.
	var half := int(G.settings.get("tex_quality", 1)) <= 0
	if half == tex_half: return
	tex_half = half
	for cat in ["chars", "props", "walls", "roofs", "hands", "wear", "lakes"]:
		for id in manifests[cat]:
			var e = manifests[cat][id]
			if not (e is Dictionary) or not e.has("s"): continue
			if not e.has("s0"): e["s0"] = e["s"]
			e["s"] = float(e["s0"]) / 2.0 if (half and int(e["s0"]) >= 2) else e["s0"]
	var fl: Dictionary = manifests["flora"]
	if fl.has("atlas") and fl.has("sprites"):
		var f := 0.5 if half else 2.0
		fl["atlas"]["size"] = [float(fl["atlas"]["size"][0]) * f, float(fl["atlas"]["size"][1]) * f]
		for id in fl["sprites"]:
			var e: Dictionary = fl["sprites"][id]
			if not e.has("rect"): continue
			for i in 4: e["rect"][i] = float(e["rect"][i]) * f
			e["s"] = float(e.get("s", 2)) * f
	tex_clear()

func tex_clear() -> void:
	## Forgets every cached texture; nodes that show one keep it alive until they are freed.
	tex_end()
	_tex.clear()
	_tex_info.clear()

func tex_begin(paths: Array) -> void:
	## A map is about to be built and will need these textures ("chars/x.png" ...); unknown paths are ignored.
	apply_quality()
	_tex_clock += 1
	for path in paths:
		if _tex_info.has(path): _tex_info[path][1] = _tex_clock
	tex_trim()
	if not tex_threads: return
	var jobs: Array = []
	for path in paths:
		if _tex.has(path) or _tex_pending.has(path): continue
		var p := _tex_res(path)
		if p == "": continue
		_tex_pending[path] = p
		jobs.append([path, p])
	if jobs.is_empty(): return
	_tex_mutex.lock()
	_tex_queue.append_array(jobs)
	_tex_mutex.unlock()
	# Own threads, one core left to the map build. (ResourceLoader.load_threaded_request runs as a low priority pool
	# task, a third of the cores; ResourceLoader.load inside a WorkerThreadPool task hangs the engine at exit.)
	for th in _tex_workers.duplicate():
		if not th.is_alive():
			th.wait_to_finish()
			_tex_workers.erase(th)
	for i in clampi(mini(OS.get_processor_count() - 1, jobs.size()) - _tex_workers.size(), 0, 6):
		var th := Thread.new()
		if th.start(_tex_worker) == OK: _tex_workers.append(th)

func _tex_worker() -> void:
	while true:
		_tex_mutex.lock()
		if _tex_stop or _tex_queue.is_empty():
			_tex_mutex.unlock()
			return
		var job: Array = _tex_queue.pop_front()
		_tex_mutex.unlock()
		var r = ResourceLoader.load(job[1])
		_tex_mutex.lock()
		_tex_loaded[job[0]] = r
		_tex_mutex.unlock()

func _tex_take(path: String, p: String) -> Texture2D:
	## The texture a loader thread was asked for. Not started yet: the caller loads it itself. In work: wait for it.
	while true:
		_tex_mutex.lock()
		if _tex_loaded.has(path):
			var r = _tex_loaded[path]
			_tex_loaded.erase(path)
			_tex_mutex.unlock()
			return r
		var mine := false
		for i in _tex_queue.size():
			if _tex_queue[i][0] == path:
				_tex_queue.remove_at(i)
				mine = true
				break
		_tex_mutex.unlock()
		if mine: return load(p)
		var alive := false
		for th in _tex_workers:
			if th.is_alive(): alive = true
		if not alive:                                    # nobody is working on it (should not happen): look once more, then load it here
			_tex_mutex.lock()
			var late = _tex_loaded.get(path)
			_tex_loaded.erase(path)
			_tex_mutex.unlock()
			return late if late != null else load(p)
		OS.delay_usec(150)
	return null

func tex_end() -> void:
	for path in _tex_pending.keys(): tex(path)       # nothing may stay behind
	for th in _tex_workers: th.wait_to_finish()
	_tex_workers.clear()

func _exit_tree() -> void:
	_tex_mutex.lock()
	_tex_stop = true
	_tex_queue.clear()
	_tex_mutex.unlock()
	for th in _tex_workers: th.wait_to_finish()
	_tex_workers.clear()

func tex_trim(keep := -1) -> int:
	## Frees cached world art that only this cache still holds, oldest first, until the unused rest fits into `keep`
	## bytes (default tex_keep_bytes). Returns the bytes freed.
	if keep < 0: keep = tex_keep_bytes
	var unused: Array = []
	var total := 0
	for path in _tex_info:
		var inf: Array = _tex_info[path]
		if inf[2] or int(inf[1]) >= _tex_clock or _tex_used(path): continue      # asked for by the map that is being built: stays
		unused.append([inf[1], -int(inf[0]), path])
		total += int(inf[0])
	if total <= keep: return 0
	unused.sort()
	var freed := 0
	for e in unused:
		if total - freed <= keep: break
		freed += -int(e[1])
		_tex.erase(e[2])
		_tex_info.erase(e[2])
	tex_freed += freed
	return freed

var _tex_ref_base := -1
func _tex_refs(path: String) -> int:
	var t: RefCounted = _tex[path]
	return t.get_reference_count()

func _tex_used(path: String) -> bool:
	## Does anything but this cache hold the texture? The count is compared with that of an object only the cache holds.
	if _tex_ref_base < 0:
		_tex["?"] = RefCounted.new()
		_tex_ref_base = _tex_refs("?")
		_tex.erase("?")
	return _tex_refs(path) > _tex_ref_base

func tex_stats() -> Dictionary:
	## {n, bytes, unused (bytes only the cache holds), world (bytes of art that can be freed), loads, ms, freed, half}
	var out := {"n": 0, "bytes": 0, "unused": 0, "world": 0, "loads": tex_loads, "ms": tex_ms, "freed": tex_freed, "half": tex_half}
	for path in _tex_info:
		var inf: Array = _tex_info[path]
		out["n"] += 1
		out["bytes"] += int(inf[0])
		if not inf[2]:
			out["world"] += int(inf[0])
			if not _tex_used(path): out["unused"] += int(inf[0])
	return out

func icon(item_id: String) -> Texture2D:
	var d: Dictionary = items.get(item_id, {})
	var t := tex("ui/icons/%s.png" % d.get("icon", item_id))
	if t == null:
		t = tex("ui/icons/misc.png")
	return t

func item(id: String) -> Dictionary:
	return items.get(id, {})

func item_name(inst: Dictionary) -> String:
	var d: Dictionary = items.get(inst.get("id", ""), {})
	var n: String = d.get("name", inst.get("id", "?"))
	var pre := "\u2605 " if d.has("special") else ""      # rare weapons carry a star
	var suf := ""
	for a in inst.get("affixes", []):
		var ad: Dictionary = affixes.get(a, {})
		if ad.get("suffix", false):
			suf += " " + ad.get("name", "")
		else:
			pre += ad.get("name", "") + " "
	return pre + n + suf
