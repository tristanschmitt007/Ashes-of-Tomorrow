extends RefCounted
## Hands:   const Hands = preload("res://scripts/systems/hands.gd")
## (no class_name on purpose: a copy of the game that is started without an import pass knows no new global classes)
##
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
static var _wear: Dictionary = {}
static var _ready := false

static func _load() -> void:
	if _ready: return
	_ready = true
	_map = DB.read_json("res://data/hands.json", {})
	_tracks = DB.read_json("res://assets/chars/hands.json", {})
	_wear = DB.read_json("res://data/wear.json", {})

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
		if d.has("base") and String(d["base"]) != item_id: return model(String(d["base"]))      # a variant looks like the weapon it was made from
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
	## upright in the fist, a grenade in the closed hand, a glove or knuckles on the right hand whatever the stance.
	var hold := String(info(hid).get("hold", "gun1"))
	match hold:
		"gun2": return tr.get("gun2", [])
		"melee", "palm": return tr.get("melee", [])
		"melee2": return tr.get("melee2", tr.get("melee", []))      # a spear, a sledgehammer: both hands where the figure has the poses
		"fist": return tr.get("fist", tr.get("gun1", []))
	return tr.get("gun1", [])

static func move(hid: String) -> String:
	## The movement a hand model is used with (Actor.MOVES): named in data/hands.json "moves", else by the way it is
	## held: a pistol is fired with one hand, a fist or knuckles punch straight. "" = the plain blow or shot.
	_load()
	var mv := String(_map.get("moves", {}).get(hid, ""))
	if mv != "": return "" if mv == "-" else mv
	match String(info(hid).get("hold", "")):
		"gun1": return "shoot1"
		"fist": return "stab"
	return ""

static func reload_kind(hid: String) -> String:
	## How a hand model is reloaded (Actor.RELOADS): "shells", "quick", "slow" or "" for the plain movement.
	_load()
	return String(_map.get("reload", {}).get(hid, ""))

static func cycle(hid: String) -> String:
	## The picture a hand model shows for a moment after each shot: the same gun with its lever down. "" = nothing is worked.
	_load()
	var o := String(_map.get("cycle", {}).get(hid, ""))
	return o if o != "" and not info(o).is_empty() else ""

static func tip(hid: String, tile: int) -> Vector2:
	## From the grip to the muzzle or point, in px, for the picture "tile" of a hand model (the camera of the figures).
	var inf := info(hid)
	var th := float(tile % YAWS) * TAU / YAWS
	var ph := deg_to_rad(float(tile / YAWS) * 30.0 - 90.0)
	var f := Vector3(cos(ph) * cos(th), cos(ph) * sin(th), sin(ph)) * float(inf.get("tip", 0.2))
	f += Vector3(-sin(ph) * cos(th), -sin(ph) * sin(th), cos(ph)) * float(inf.get("bore", 0.0))
	return Vector2((f.x + f.y) * 0.70711, -((f.y - f.x) * 0.35355 + f.z * 0.86603)) * PX

# ---------------------------------------------------------------- helmets, masks, stiff body armour
static func head_model(item_id: String) -> String:
	## Head model of a helmet or mask, "" when the item shows nothing (scarf, goggles) or its pictures are missing.
	_load()
	var hid := String(_wear.get("head", {}).get(item_id, ""))
	return hid if String(info(hid).get("hold", "")) == "head" else ""

static func vest_sheet(item_id: String, sprite: String) -> String:
	## Sheet of assets/wear that shows a piece of body armour on a figure, "" when it is not rendered for that figure.
	_load()
	var vid := String(_wear.get("body", {}).get(item_id, ""))
	var sid := "%s__%s" % [vid, sprite]
	return sid if vid != "" and DB.manifests.get("wear", {}).has(sid) else ""

static func worn(c: Dictionary, sprite: String) -> Dictionary:
	## What is seen of a character's armour: {"head": head model, "body": sheet of assets/wear}, "" for nothing.
	## Only the player's party is dressed this way; everybody else wears what the figure itself shows (a soldier's
	## helmet is part of the soldier), unless the character says "show_gear".
	var out := {"head": "", "body": ""}
	if String(c.get("team", "")) != "player" and not c.get("show_gear", false): return out
	var eq: Dictionary = c.get("eq", {})
	# what somebody wore when joining is what the figure itself shows: it is not laid over the figure a second time
	var own: Dictionary = DB.actors.get(String(c.get("id", "")), {}).get("eq", {})
	if eq.get("head") is Dictionary and String(eq["head"]["id"]) != String(own.get("head", "")): out["head"] = head_model(String(eq["head"]["id"]))
	if eq.get("armor") is Dictionary and String(eq["armor"]["id"]) != String(own.get("armor", "")): out["body"] = vest_sheet(String(eq["armor"]["id"]), sprite)
	return out
