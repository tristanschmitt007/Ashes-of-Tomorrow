extends RefCounted
## The Wehr: the hedge round Gruenwehr (scripts/world/ext/wehr.gd, tools/maps/gruenwehr.py). It moves every morning at five and has three
## ways through it, one after the other. Nobody in the town says so; they say that no path leads to it twice.
const HOUR := 5
const WAYS := 3

static func count(time: float) -> int:
	## How many mornings there have been: a new number every day at five.
	return int(floor((time - HOUR * 60.0) / 1440.0))

static func way(time: float) -> int:
	return posmod(count(time), WAYS)

static func left(time: float) -> int:
	## Minutes until it moves again.
	return int(ceil((count(time) + 1) * 1440.0 + HOUR * 60.0 - time))

static func open(gate: Dictionary, time: float, cuts: float) -> bool:
	## gate: {"id", "days": [0, 2], ...}; cuts: the morning (count) for which somebody has cut it open, plus one; 0 = never.
	if int(cuts) == count(time) + 1: return true
	for d in gate.get("days", []):
		if int(d) == way(time): return true
	return false
