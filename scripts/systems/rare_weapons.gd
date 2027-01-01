extends RefCounted
## Rare weapons:   const RareWeapons = preload("res://scripts/systems/rare_weapons.gd")
## (no class_name on purpose, see hands.gd)
##
## data/items/rare_weapons.json holds one rare, named variant of every normal weapon: "base" = the normal weapon,
## "tier" = 1 to 5, "special" = its one special property (data/specials.json: extra projectiles, rate of fire, critical
## chance ...), higher numbers, and an attribute bonus for the wielder while it is in the main hand. A star marks its name. Each is found once in a game: in a container in place of its normal weapon, or in a dungeon reward.
## Shops never have them. The flag "rare_<id>" remembers what was found.

const SWAP := 6.0                                  # % that a normal weapon in a container is its rare variant
const SWAP_LUCK := 0.5                             # % more for each point of Luck (and of the modifier loot_luck)
const FIND := [15.0, 18.0, 22.0, 28.0, 35.0]       # % that a dungeon reward of tier 1 to 5 holds one
const FIND_BOSS := 75.0
const THROWN := 3                                  # throwing weapons come as a small set

static var _by_base := {}

static func by_base() -> Dictionary:
	## {normal weapon id: id of its rare variant}; what somebody gives you for a piece of work ("gift") is never found in a box
	if _by_base.is_empty():
		for id in DB.items:
			if DB.items[id].has("base") and not DB.items[id].get("gift", false): _by_base[String(DB.items[id]["base"])] = id
	return _by_base

static func found(id: String) -> bool:
	return bool(G.flag("rare_" + id))

static func take(id: String) -> Dictionary:
	## The item instance; from now on it counts as found.
	G.state["flags"]["rare_" + id] = true
	return G.make_item(id, THROWN if Rules.is_thrown(DB.item(id)) else 1)

static func swap_chance() -> float:
	return SWAP + SWAP_LUCK * (Rules.attr(G.player, "LCK") + Rules.mod(G.player, "loot_luck"))

static func upgrade(items: Array, chance := -1.0) -> Array:
	## Freshly rolled loot: now and then a normal weapon turns out to be its rare variant. Changes and returns `items`.
	if chance < 0.0: chance = swap_chance()
	for i in items.size():
		var id := String(by_base().get(items[i].get("id", ""), ""))
		if id == "" or found(id) or randf() * 100.0 >= chance: continue
		items[i] = take(id)
		G.say("Among the rest lies a weapon with a name: %s." % DB.item_name(items[i]), "loot")
	return items

static func pick(tier: int) -> String:
	## A variant for a dungeon of this tier that was not found yet: of this tier or the one below, else of any lower one.
	var near: Array = []
	var low: Array = []
	for id in by_base().values():
		var t := int(DB.items[id].get("tier", 1))
		if t > tier or found(id): continue
		if t >= tier - 1: near.append(id)
		else: low.append(id)
	var pool := near if not near.is_empty() else low
	return "" if pool.is_empty() else String(pool[randi() % pool.size()])

static func dungeon_find(tier: int, boss := false) -> Array:
	## [] or [one rare weapon] on top of a dungeon reward.
	var chance: float = FIND_BOSS if boss else float(FIND[clampi(tier, 1, 5) - 1])
	if randf() * 100.0 >= chance: return []
	var id := pick(tier)
	return [] if id == "" else [take(id)]
