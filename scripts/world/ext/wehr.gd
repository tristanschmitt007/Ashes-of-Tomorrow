extends Node
## Map extension "wehr": a hedge that moves. A map with the key "wehr" gets it:
##   "wehr": {"gates": [{"id": "oa", "days": [0], "props": ["gw_g_oa0", ..], "rects": [[x, y, w, h], ..], "caps": ["gw_c_oa0", ..]}, ..]}
## On the days of a gate (scripts/systems/wehr.gd counts them) its thicket is gone and one can walk there; foxfire ("caps") marks the gap.
## On the others it has grown shut, for the eye as well. Nothing closes on somebody who is standing in it: it waits.
## The thickets are props with "solid": false; what they block is kept here. Effect: wehr('cut', '<gate>') opens one until the morning.
const Wehr = preload("res://scripts/systems/wehr.gd")
const TICK := 0.5
const GROW := 2.6                       # seconds

var map
var gates: Array = []                   # {"def", "open", "nodes", "caps", "lights", "k"}
var _t := 0.0
var _count := -1

func attach(m) -> void:
	map = m
	var d: Dictionary = map.def.get("wehr", {})
	if d.is_empty():
		set_process(false)
		return
	for g in d.get("gates", []):
		var e := {"def": g, "open": Wehr.open(g, now(), G.num("gw_cut_" + String(g["id"]))), "nodes": [], "caps": [], "lights": [], "k": 0.0}
		for pid in g.get("props", []):
			if map.props.has(pid) and map.props[pid]["node"] != null: e["nodes"].append(map.props[pid]["node"])
		for pid in g.get("caps", []):
			if not map.props.has(pid): continue
			if map.props[pid]["node"] != null: e["caps"].append(map.props[pid]["node"])
			for L in map.lights:
				if L["prop"] is Dictionary and String(L["prop"].get("id", "")) == String(pid): e["lights"].append([L, float(L["energy"])])
		e["k"] = 0.0 if e["open"] else 1.0
		gates.append(e)
		_shut(e, e["open"])
		_look(e)
	_count = Wehr.count(now())

func now() -> float: return float(G.state["time"])

func _tiles(e: Dictionary) -> Array:
	var out: Array = []
	for r in e["def"].get("rects", []):
		for y in range(int(r[1]), int(r[1]) + int(r[3])):
			for x in range(int(r[0]), int(r[0]) + int(r[2])): out.append(Vector2i(x, y))
	return out

func _shut(e: Dictionary, v: bool) -> void:
	e["open"] = v
	for t in _tiles(e):
		map.set_blocked(t, not v)
		map.opaque[map.ti(t)] = 0 if v else 1
	for L in e["lights"]:
		L[0]["energy"] = L[1] if v else 0.0

func _look(e: Dictionary) -> void:
	var k: float = e["k"]
	for n in e["nodes"]:
		if not is_instance_valid(n): continue
		n.visible = k > 0.01
		n.self_modulate.a = 1.0
		for c in ([n] if n is Sprite2D else n.get_children()): c.self_modulate.a = k
	for n in e["caps"]:
		if is_instance_valid(n): n.visible = k < 0.5

func _taken(e: Dictionary) -> bool:
	for t in _tiles(e):
		if map.occ.has(t): return true
	return false

func is_open(id: String) -> bool:
	for e in gates:
		if String(e["def"]["id"]) == id: return e["open"]
	return false

func _process(dt: float) -> void:
	for e in gates:
		var to := 0.0 if e["open"] else 1.0
		if float(e["k"]) != to:
			e["k"] = move_toward(float(e["k"]), to, dt / GROW)
			_look(e)
	_t += dt
	if _t < TICK: return
	_t = 0.0
	tick()

func tick(quick := false) -> void:
	## Twice a second, and at once after hours that were slept or waited away.
	var moved := false
	for e in gates:
		var v: bool = Wehr.open(e["def"], now(), G.num("gw_cut_" + String(e["def"]["id"])))
		if v == e["open"]: continue
		if not v and _taken(e): continue
		_shut(e, v)
		if quick:
			e["k"] = 0.0 if v else 1.0
			_look(e)
		moved = true
	var c := Wehr.count(now())
	if c != _count:
		_count = c
		if moved and map.player != null: _morning()

func _morning() -> void:
	Audio.sfx("hedge", 0.05, -6.0)
	G.say("Five in the morning. All round the town something creaks and rustles, unhurried, like somebody turning over in bed. The hedge has moved.", "info")
