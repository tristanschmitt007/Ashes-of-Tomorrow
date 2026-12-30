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
var manifests := {"chars": {}, "props": {}, "walls": {}, "roofs": {}}
var _maps := {}
var _tex := {}

const CATS := ["skills", "attrs", "traits", "backgrounds", "perks", "mutations", "items", "affixes", "actors", "loot",
	"dialogues", "quests", "factions", "locations", "regions", "encounters", "recipes", "lore", "statuses", "endings", "events", "vehicles"]

func _ready() -> void:
	for c in CATS:
		set(c, _load_cat(c))
	for m in manifests:
		manifests[m] = read_json("res://assets/%s/manifest.json" % m, {})
	for id in items:
		items[id]["id"] = id
	for id in actors:
		actors[id]["id"] = id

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
		_maps[id] = read_json("res://data/maps/%s.json" % id, {})
	return _maps[id]

func has_map(id: String) -> bool:
	return FileAccess.file_exists("res://data/maps/%s.json" % id)

func tex(path: String) -> Texture2D:
	if _tex.has(path):
		return _tex[path]
	var t: Texture2D = null
	var p := "res://assets/" + path
	if not ResourceLoader.exists(p) and p.ends_with(".png"): p = p.trim_suffix(".png") + ".webp"      # high resolution sheets are stored as WebP
	if ResourceLoader.exists(p):
		t = load(p)
	_tex[path] = t
	return t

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
	var pre := ""
	var suf := ""
	for a in inst.get("affixes", []):
		var ad: Dictionary = affixes.get(a, {})
		if ad.get("suffix", false):
			suf += " " + ad.get("name", "")
		else:
			pre += ad.get("name", "") + " "
	return pre + n + suf
