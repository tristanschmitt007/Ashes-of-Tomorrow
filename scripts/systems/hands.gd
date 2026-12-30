class_name Hands
## What a figure holds in its hand: which hand model an item uses and where the hand is in every frame of a figure's sheet.
##
## A figure's sheet does not contain a weapon. tools/art_tripo_chars.py --hands writes assets/chars/hands.json: for each
## figure, facing and column the place of the hand, the picture of the direction it points in and whether the body covers
## it. tools/art_hands.py renders every hand model once in all those directions (assets/hands/<id>.webp, 24 headings x
## 7 pitches). scripts/world/actor.gd lays the one over the other. data/hands.json says which item uses which model.

const YAWS := 24
const PX := 67.882                      # px a metre in the figures' art

static var _map: Dictionary = {}
static var _tracks: Dictionary = {}
static var _ready := false

static func _load() -> void:
	if _ready: return
	_ready = true
	_map = DB.read_json("res://data/hands.json", {})
	_tracks = DB.read_json("res://assets/chars/hands.json", {})

static func reload() -> void:
	_ready = false

static func track(sprite: String) -> Dictionary:
	## Hand, head and chest of a figure in every frame; {} for a figure that cannot hold anything (animals, old sheets).
	_load()
	return _tracks.get(sprite, {})

static func info(hid: String) -> Dictionary:
	return DB.manifests.get("hands", {}).get(hid, {})

static func model(item_id: String) -> String:
	## Hand model of an item, "" when it shows nothing (fists, knuckles) or its pictures are missing.
	_load()
	var hid := String(_map.get("items", {}).get(item_id, ""))
	if hid == "":
		var d: Dictionary = DB.item(item_id)
		var w = d.get("weapon")
		if w is Dictionary: hid = String(_map.get("class", {}).get(String(w.get("sprite", "")), ""))
	return hid if info(hid).size() > 0 else ""

static func of(c: Dictionary) -> String:
	## Hand model of the weapon a character has equipped.
	var inst = Rules.weapon_inst(c)
	return model(String(inst["id"])) if inst != null else ""

static func use_model(item_id: String) -> String:
	## What is seen in the hand while an item is used: a bottle for a drink, a tin for food, a dressing for medicine.
	_load()
	var hid := String(_map.get("use_items", {}).get(item_id, ""))
	if hid == "": hid = String(_map.get("use", {}).get(String(DB.item(item_id).get("type", "")), ""))
	return hid if info(hid).size() > 0 else ""

static func grip(tr: Dictionary, hid: String) -> Array:
	## The track a hand model follows on a figure: a pistol along the hand, a long gun towards the other hand, a club
	## upright in the fist, a glove or grenade on the right hand whatever the stance.
	var hold := String(info(hid).get("hold", "gun1"))
	match hold:
		"gun2": return tr.get("gun2", [])
		"melee": return tr.get("melee", [])
		"fist": return tr.get("fist", tr.get("gun1", []))
	return tr.get("gun1", [])

static func tip(hid: String, tile: int) -> Vector2:
	## From the grip to the muzzle or point, in px, for the picture "tile" of a hand model (the camera of the figures).
	var inf := info(hid)
	var th := float(tile % YAWS) * TAU / YAWS
	var ph := deg_to_rad(float(tile / YAWS) * 30.0 - 90.0)
	var f := Vector3(cos(ph) * cos(th), cos(ph) * sin(th), sin(ph)) * float(inf.get("tip", 0.2))
	f += Vector3(-sin(ph) * cos(th), -sin(ph) * sin(th), cos(ph)) * float(inf.get("bore", 0.0))
	return Vector2((f.x + f.y) * 0.70711, -((f.y - f.x) * 0.35355 + f.z * 0.86603)) * PX
