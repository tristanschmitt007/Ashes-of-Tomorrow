extends RefCounted
## A town that does not stay where it is. A place in data/locations with "moorings": [[x, y], ...] and "stay": days lies at one of them after the other and
## casts off at four in the morning. Worked out from the clock alone, so that every save and every test agrees. Everybody reads the coordinates of a place from
## DB.locations, so moving it means writing them there (apply); the map on the wall, the traders and the quests then follow by themselves.
const HOUR := 240                       # minutes after midnight

static func _loc(id: String) -> Dictionary:
	var l = DB.locations.get(id, {})
	return l if l is Dictionary and l.has("moorings") else {}

static func stay(id: String) -> int: return maxi(1, int(_loc(id).get("stay", 6)))

static func count(id: String, time: float) -> int:
	## How often it has moved since the first morning.
	return maxi(0, int(floor((time - HOUR) / (stay(id) * 1440.0))))

static func at(id: String, time: float) -> int:
	var n: int = (_loc(id).get("moorings", []) as Array).size()
	return count(id, time) % n if n > 0 else 0

static func left(id: String, time: float) -> float:
	## Minutes until it casts off.
	return HOUR + (count(id, time) + 1) * stay(id) * 1440.0 - time

static func apply(time: float) -> Array:
	## Puts every such town where it is now. Returns the ids of those that were somewhere else before.
	var moved: Array = []
	for id in _ids():
		var p: Array = _loc(id)["moorings"][at(id, time)]
		var l: Dictionary = DB.locations[id]
		if int(l["x"]) == int(p[0]) and int(l["y"]) == int(p[1]): continue
		l["x"] = p[0]
		l["y"] = p[1]
		moved.append(id)
	return moved

static var _known: Array = []
static var _for := -1
static func _ids() -> Array:
	if _for != DB.locations.size():
		_for = DB.locations.size()
		_known = DB.locations.keys().filter(func(k): return DB.locations[k] is Dictionary and DB.locations[k].has("moorings"))
	return _known
