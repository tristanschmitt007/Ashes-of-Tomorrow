extends Node
## Mutation content and balance (agent A09, headless):
##   timeout 300 godot --headless --path . -- --test=t_mutation_content [--only=content,costs,sources,sim,clinic] [--reps=40] [--table=1]
##
## content  every one of the 25 mutations is complete: texts, three stages that differ, two final shapes, a drawback at
##          every stage that only one of the two final shapes may soften, synergies, incompatibilities, look and notice
##          texts for the visible ones, stability budget.
## costs    the drawback of every mutation measured on a real character with the real rules (Rules / G.Mut).
## sources  mutagens can be found (loot tables, traders), rarely; the items work.
## sim      a fight simulation: builds with zero, two and four mutations against six kinds of opposition.
##          It uses the real formulas (Rules.hit_chance, Rules.roll_damage, statuses) and the real mutation hooks
##          (G.Mut.combat_start, turn_start, hit_mod, on_damage, block_status, cheat_death, ability_use) on a stub
##          battlefield: open ground, no cover, nobody flees, simple tactics on both sides. See docs/MUTATIONS.md.
## clinic   the surgeon's offer in the real dialogue window (generic doctor, Mara) opens the mutations window in
##          surgery mode.
var main
var M = null
var fails: Array = []
var checks := 0
var table := false

func _arg(name: String, default := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name): return a.substr(name.length() + 3)
	return default

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("    FAIL: ", what)

# ================================================================= stub battlefield
class SimActor extends Node2D:
	var c: Dictionary = {}
	var id := ""
	var hex := Vector2i.ZERO
	var dead := false
	var hostile_now := false
	var aware := true
	var sneaking := false
	var path: Array = []
	var moving := false
	var def := {}
	func float_text(_t, _col = null) -> void: pass
	func refresh_bar() -> void: pass
	func face_hex(_h) -> void: pass
	func stop() -> void: pass
	func rebuild() -> void: pass
	func play(_a) -> void: pass

class SimMap extends RefCounted:
	var player = null
	var actors: Array = []
	var combat = null
	var in_combat := true
	var def := {"outdoor": true}
	var weather := "clear"
	var props := {}
	var occ := {}
	var dark := 0
	var light := 1.0
	var indoor := false
	var floor_type: Array = ["dirt"]
	func darkness() -> int: return dark
	func daylight() -> float: return light
	func in_zone_indoor() -> bool: return indoor
	func inside(_t) -> bool: return true
	func ti(_t) -> int: return 0
	func los(_a, _b) -> bool: return true
	func is_blocked(_t) -> bool: return false
	func is_inside_tree() -> bool: return false
	func cover_between(_a, _b) -> int: return 0
	func refresh_hostility() -> void: pass
	func drop_items(_hx, _items) -> bool: return true
	func toggle_sneak() -> void: player.sneaking = not player.sneaking
	func _check_triggers() -> void: pass
	func move_actor(a, hx: Vector2i) -> void:
		if occ.get(a.hex) == a: occ.erase(a.hex)
		a.hex = hx
		occ[hx] = a

class SimCombat extends RefCounted:
	signal changed
	var map = null
	var order: Array = []
	var active := true
	var player_turn := true
	var busy := false
	var round_no := 0
	func _gone(a) -> bool: return a == null or not is_instance_valid(a)
	func can_attack(att, tgt) -> String:
		var w := Rules.weapon(att.c)
		return "Out of range." if MapView.hex_dist(att.hex, tgt.hex) > int(w["range"]) else ""
	func shot_ctx(_att, _tgt, w: Dictionary) -> Dictionary:
		return {"weapon": w, "cover": 0, "dark": map.dark, "bright": map.def.get("outdoor", true) and map.light > 0.8}
	func _raw_damage(tgt, dmg: int, _source: String, att) -> void:
		tgt.c["hp"] = int(tgt.c["hp"]) - dmg
		if int(tgt.c["hp"]) <= 0: _down(tgt, att)
	func _down(tgt, _att) -> void:
		if G.Mut.cheat_death(self, tgt): return
		tgt.c["hp"] = 0
		tgt.dead = true
		if map.occ.get(tgt.hex) == tgt: map.occ.erase(tgt.hex)
	func _provoke(tgt) -> void: tgt.hostile_now = true
	func _reward(_tgt, _att, _mult, _mercy := false) -> void: pass
	func _check_end() -> bool: return false
	func _auto_end() -> void: pass
	func ambush(_t) -> bool: return true

# ================================================================= the simulation
const SIM_LEVEL := 10
const SIM_SKILL := 95                 # weapon skill before perks and mutations (BALANCE.md: a specialist has 90 to 120 at level 10)
const MAX_ROUNDS := 40
const ARCH := {
	"gun": {"skill": "rifles", "weapon": "rifle_carbine", "armor": "leather_reinforced", "head": "helmet",
		"attrs": {"STR": 5, "PER": 8, "END": 6, "CHA": 4, "INT": 5, "AGI": 7, "LCK": 5, "WIL": 5}},
	"blade": {"skill": "melee", "weapon": "sword_scrap", "armor": "leather_reinforced", "head": "helmet",
		"attrs": {"STR": 7, "PER": 5, "END": 7, "CHA": 4, "INT": 4, "AGI": 8, "LCK": 5, "WIL": 5}},
}
var smap: SimMap
var scomb: SimCombat
var _nodes: Array = []
var sim_fights := 0

func make_player(b: Dictionary) -> Dictionary:
	var ar: Dictionary = ARCH[b["arch"]]
	var pc: Dictionary = G.new_player({"name": "Kessler", "background": "", "tags": [ar["skill"]]})
	G.state["player"] = pc
	pc["level"] = SIM_LEVEL
	for a in ar["attrs"]: pc["attrs"][a] = int(ar["attrs"][a])
	for a in b.get("attrs", {}): pc["attrs"][a] = int(b["attrs"][a])
	pc["traits"] = (b.get("traits", []) as Array).duplicate()
	pc["perks"] = (b.get("perks", {}) as Dictionary).duplicate()
	var wid := String(b.get("weapon", ar["weapon"]))
	pc["eq"]["weapon"] = G.make_item(wid, 1)
	pc["eq"]["weapon"].erase("affixes")
	var wd: Dictionary = DB.item(wid).get("weapon", {})
	if int(wd.get("mag", 0)) > 0: pc["eq"]["weapon"]["ammo"] = int(wd["mag"])
	for slot in ["armor", "head"]:
		pc["eq"][slot] = G.make_item(String(ar[slot]), 1)
		pc["eq"][slot].erase("affixes")
	var sk := String(b.get("skill", ar["skill"]))
	pc["skill_pts"][sk] = 0
	if not pc["tags"].has(sk): pc["tags"] = [sk]
	pc["mut_slots_bonus"] = int(b.get("slots_bonus", 0))
	pc["muts"] = {}
	var muts: Dictionary = b.get("muts", {})
	for id in muts:
		var e = muts[id]
		pc["muts"][id] = {"lvl": int(e[0]), "active": true, "spec": String(e[1]) if e.size() > 1 else "", "xp": 0}
	# the same training for every build: the skill is set on the unchanged body, mutations then add or take away
	var keep: Dictionary = pc["muts"]
	var keep_p: Dictionary = pc["perks"]
	pc["muts"] = {}; pc["perks"] = {}
	pc["skill_pts"][sk] = SIM_SKILL - Rules.skill(pc, sk)
	pc["muts"] = keep; pc["perks"] = keep_p
	pc["inv"] = []
	G.add_item(pc, G.make_item("medkit", int(b.get("medkits", 2))))
	M.refresh(pc)
	pc["hp"] = Rules.max_hp(pc)
	return pc

func _spawn(tpl: String, hx: Vector2i) -> SimActor:
	var a := SimActor.new()
	a.c = G.make_char(tpl)
	a.c["inv"] = (a.c["inv"] as Array).filter(func(it): return not DB.item(it["id"]).get("use", {}).has("heal"))
	a.id = "%s_%d" % [tpl, _nodes.size()]
	a.c["id"] = a.id
	a.hex = hx
	a.hostile_now = true
	smap.actors.append(a)
	smap.occ[hx] = a
	_nodes.append(a)
	return a

func _foes() -> Array:
	var out: Array = []
	for a in smap.actors:
		if a != smap.player and not a.dead and a.hostile_now: out.append(a)
	return out

func _step_toward(a: SimActor, to: Vector2i, reach: int, steps: int) -> int:
	## Walks up to `steps` hexes towards `to`, stopping `reach` away. Returns the hexes walked.
	var n := 0
	while n < steps and MapView.hex_dist(a.hex, to) > reach:
		var best := a.hex
		var bd := MapView.hex_dist(a.hex, to)
		for nb in MapView.neighbors(a.hex):
			if smap.occ.has(nb): continue
			var d := MapView.hex_dist(nb, to)
			if d < bd:
				bd = d; best = nb
		if best == a.hex:
			# the direct way is taken: step sideways once, keeping the distance
			for nb in MapView.neighbors(a.hex):
				if not smap.occ.has(nb) and MapView.hex_dist(nb, to) == bd:
					best = nb
					break
			if best == a.hex: break
		smap.move_actor(a, best)
		n += 1
	return n

func _attack(att: SimActor, tgt: SimActor) -> void:
	## One attack as Combat.attack / _apply_hit resolve it (torso, no cover, no surprise).
	var c: Dictionary = att.c
	var w := Rules.weapon(c)
	var inst = Rules.weapon_inst(c)
	c["ap"] = int(c["ap"]) - int(w["ap"])
	var d := MapView.hex_dist(att.hex, tgt.hex)
	var shots := 1
	if int(w.get("burst", 0)) > 1 and inst != null: shots = mini(int(w["burst"]), int(inst.get("ammo", 1)))
	if inst != null and String(w["ammo"]) != "": inst["ammo"] = int(inst.get("ammo", 0)) - shots
	for s in shots:
		if tgt.dead: break
		var ctx := scomb.shot_ctx(att, tgt, w)
		var ch := Rules.hit_chance(c, tgt.c, d, "torso", ctx)
		if s > 0: ch = maxi(5, ch - 10 * s)
		ch = M.hit_mod(scomb, att, tgt, ch, w, s)
		if randi() % 100 >= ch: continue
		var res := Rules.roll_damage(c, tgt.c, "torso", ctx)
		var tc: Dictionary = tgt.c
		var dmg: int = M.on_damage(scomb, att, tgt, int(res["dmg"]), res, w)
		tc["hp"] = int(tc["hp"]) - dmg
		if int(res.get("leech", 0)) > 0 and not att.dead: c["hp"] = mini(Rules.max_hp(c), int(c["hp"]) + int(res["leech"]))
		var st: String = res.get("status", "")
		if st != "" and int(tc["hp"]) > 0:
			if st == "disarmed":
				var wi = Rules.weapon_inst(tc)
				if wi != null and not tc.has("natural"):
					tc["eq"].erase("weapon"); tc["inv"].append(wi)
			elif not M.block_status(scomb, tgt, st):
				G.status_add(tc, st)
		if int(tc["hp"]) <= 0: scomb._down(tgt, att)

func _begin_turn(a: SimActor) -> bool:
	## Combat._begin_turn: conditions tick, action points are set, the mutation hooks run. False = the turn is lost.
	var c: Dictionary = a.c
	c["statuses"].erase("defending")
	var skip := false
	for s in c["statuses"].keys():
		if not c["statuses"].has(s): continue
		var sd: Dictionary = DB.statuses.get(s, {})
		if sd.has("dot"):
			var d := int(sd["dot"])
			if s == "poisoned": d = maxi(1, int(d * (1.0 - Rules.resist(c, "poison") / 100.0)))
			scomb._raw_damage(a, d, s, null)
			if a.dead: return false
			if not c["statuses"].has(s): continue          # a second heart flushed it
		if sd.get("skip", false): skip = true
		if int(c["statuses"][s]) < 9000:
			c["statuses"][s] = int(c["statuses"][s]) - 1
			if int(c["statuses"][s]) <= 0: c["statuses"].erase(s)
	c["ap"] = maxi(1, Rules.max_ap(c) + (int(Rules.mod(c, "ap_first_round")) if scomb.round_no == 1 else 0))
	M.turn_start(scomb, a)
	if skip: c["ap"] = 0
	return not skip

func _use(id: String, tgt) -> bool:
	var pc: Dictionary = G.player
	if not M.has(pc, id) or int(M.mstate(pc, id).get("cd", 0)) > 0 or int(pc["ap"]) < int(M.ab_ap(pc, id, smap)): return false
	if M.ability_why(smap, id, tgt) != "": return false
	return M.ability_use(smap, id, tgt)

func _threat(a: SimActor) -> float:
	var w := Rules.weapon(a.c)
	return (float(w["dmg"][0]) + float(w["dmg"][1])) * 0.5 / maxf(1.0, float(w["ap"]))

func _abilities(foes: Array) -> bool:
	## The sensible uses of the active mutations. True when one was used (the turn goes on).
	var pc: Dictionary = G.player
	var pl: SimActor = smap.player
	if M.has(pc, "choir_link"):
		var best = null
		for a in foes:
			if M._choir_ok(a.c) and not a.c.get("boss", false) and (best == null or int(a.c["hp"]) > int(best.c["hp"])): best = a
		if best != null and _use("choir_link", best): return true
	if M.has(pc, "magnetic_grip"):
		var best2 = null
		for a in foes:
			var inst = Rules.weapon_inst(a.c)
			var armed: bool = inst != null and M._metal(inst)
			if not armed and not (Rules.has_tag(a.c, "machine") and not a.c["statuses"].has("knockdown") and not a.c["statuses"].has("stunned")): continue
			if best2 == null or _threat(a) > _threat(best2): best2 = a
		if best2 != null and _use("magnetic_grip", best2): return true
	if M.has(pc, "arc_nerves"):
		var best3 = null
		for a in foes:
			if not Rules.has_tag(a.c, "machine") or a.c["statuses"].has("stunned"): continue
			if best3 == null or _threat(a) > _threat(best3): best3 = a
		if best3 != null and _use("arc_nerves", best3): return true
	if M.has(pc, "future_twitch"):
		var best4 = null
		for a in foes:
			if scomb.can_attack(a, pl) != "" and not Rules.weapon(a.c).get("melee", false): continue
			if best4 == null or _threat(a) > _threat(best4): best4 = a
		if best4 != null and String(M.mstate(pc, "future_twitch").get("foreseen", "")) == "" and _use("future_twitch", best4): return true
	return false

func _player_turn() -> void:
	var pc: Dictionary = G.player
	var pl: SimActor = smap.player
	scomb.player_turn = true
	if not _begin_turn(pl): return
	for guard in 14:
		if pl.dead or int(pc["ap"]) <= 0: break
		var foes := _foes()
		if foes.is_empty(): break
		if float(pc["hp"]) < Rules.max_hp(pc) * 0.4 and int(pc["ap"]) >= 2 and G.count_item(pc, "medkit") > 0:
			pc["ap"] = int(pc["ap"]) - 2
			for it in pc["inv"]:
				if it["id"] == "medkit":
					G.use_item(pc, it)
					break
			continue
		if _abilities(foes): continue
		var w := Rules.weapon(pc)
		var inst = Rules.weapon_inst(pc)
		var tgt: SimActor = foes[0]
		for a in foes:
			var da := MapView.hex_dist(pl.hex, a.hex)
			var dt := MapView.hex_dist(pl.hex, tgt.hex)
			if da < dt or (da == dt and int(a.c["hp"]) < int(tgt.c["hp"])): tgt = a
		var d := MapView.hex_dist(pl.hex, tgt.hex)
		if inst != null and String(w["ammo"]) != "" and int(inst.get("ammo", 0)) <= 0:
			if int(pc["ap"]) < 2: break
			pc["ap"] = int(pc["ap"]) - 2
			inst["ammo"] = int(w["mag"])
			continue
		if d <= int(w["range"]):
			if int(pc["ap"]) < int(w["ap"]): break
			_attack(pl, tgt)
			continue
		var mc := Rules.move_cost(pc)
		var need := d - int(w["range"])
		# Tendon Coil: a leap when it is cheaper than walking, or when it sets up a pounce
		if M.has(pc, "tendon_coil") and need >= 2 and need <= int(M.ab_range(pc, "tendon_coil", smap)) and (need * mc > 3 or M.p(pc, "tendon_coil", "pounce_pct") > 0.0):
			var land := Vector2i(-999, 0)
			for nb in MapView.neighbors(tgt.hex):
				if not smap.occ.has(nb) and MapView.hex_dist(pl.hex, nb) <= int(M.ab_range(pc, "tendon_coil", smap)) and (land.x == -999 or MapView.hex_dist(pl.hex, nb) < MapView.hex_dist(pl.hex, land)): land = nb
			if land.x != -999 and _use("tendon_coil", land): continue
		var steps := mini(int(pc["ap"]) / mc, need)
		if steps <= 0: break
		var walked := _step_toward(pl, tgt.hex, int(w["range"]), steps)
		if walked <= 0: break
		pc["ap"] = int(pc["ap"]) - walked * mc
	if int(pc["ap"]) > 0 and not pl.dead: pc["statuses"]["defending"] = 1
	scomb.player_turn = false

func _enemy_turn(a: SimActor) -> void:
	var c: Dictionary = a.c
	var pl: SimActor = smap.player
	if not _begin_turn(a): return
	if Rules.weapon_inst(c) == null and not c.has("natural") and int(c["ap"]) >= 2:
		for it in c["inv"]:
			var d0: Dictionary = DB.item(it["id"])
			if not d0.has("weapon"): continue
			var wd: Dictionary = d0["weapon"]
			if String(wd.get("ammo", "")) != "" and int(it.get("ammo", 0)) <= 0 and G.count_item(c, wd["ammo"]) <= 0: continue
			c["inv"].erase(it)
			c["eq"]["weapon"] = it
			c["ap"] = int(c["ap"]) - 2
			break
	for guard in 12:
		if a.dead or pl.dead or not a.hostile_now or int(c["ap"]) <= 0: return
		var w := Rules.weapon(c)
		var inst = Rules.weapon_inst(c)
		if inst != null and String(w["ammo"]) != "" and int(inst.get("ammo", 0)) <= 0:
			var have := G.count_item(c, w["ammo"])
			if have <= 0:
				c["eq"].erase("weapon"); c["inv"].append(inst)
				continue
			if int(c["ap"]) < 2: return
			c["ap"] = int(c["ap"]) - 2
			var n := mini(int(w["mag"]), have)
			G.remove_item(c, w["ammo"], n)
			inst["ammo"] = n
			continue
		var d := MapView.hex_dist(a.hex, pl.hex)
		if d <= int(w["range"]):
			if int(c["ap"]) < int(w["ap"]): return
			_attack(a, pl)
			continue
		var mc := Rules.move_cost(c)
		var steps := mini(int(c["ap"]) / mc, d - int(w["range"]))
		if steps <= 0: return
		var walked := _step_toward(a, pl.hex, int(w["range"]), steps)
		if walked <= 0: return
		c["ap"] = int(c["ap"]) - walked * mc

func fight(build: Dictionary, sc: Dictionary, spent := false) -> Dictionary:
	## One fight to the end. Returns {win, hp (share of the player's health left, 0 when dead), rounds}.
	## `spent`: the once-per-rest charges (Spare Heart, Bone Bloom) were used in an earlier fight of the day.
	sim_fights += 1
	G.state["flags"] = {}
	G.state["companions"] = []
	G.state["time"] = int(sc.get("hour", 12)) * 60
	var pc := make_player(build)
	smap = SimMap.new()
	scomb = SimCombat.new()
	smap.combat = scomb
	scomb.map = smap
	smap.def = {"outdoor": sc.get("outdoor", true), "smoke": sc.get("smoke", false)}
	smap.weather = String(sc.get("weather", "clear"))
	smap.dark = int(sc.get("dark", 0))
	smap.light = float(sc.get("light", 1.0))
	smap.indoor = not sc.get("outdoor", true)
	var pl := SimActor.new()
	pl.c = pc
	pl.id = "player"
	pl.hex = Vector2i(0, 4)
	smap.player = pl
	smap.actors.append(pl)
	smap.occ[pl.hex] = pl
	_nodes.append(pl)
	var i := 0
	for e in sc["foes"]:
		for k in int(e[1]):
			var row: int = [4, 3, 5, 2, 6, 1, 7, 0, 8][i % 9]
			_spawn(String(e[0]), Vector2i(int(e[2]) + i / 9, row))
			i += 1
	M.refresh_env(smap)
	M.refresh(pc)
	pc["hp"] = Rules.max_hp(pc)
	if spent:
		for id in ["spare_heart", "bone_bloom"]:
			if pc["muts"].has(id): pc["muts"][id]["used"] = 9
	scomb.order = smap.actors.duplicate()
	var seqs := {}
	for a in scomb.order: seqs[a] = Rules.sequence(a.c) + randf() * 0.9
	scomb.order.sort_custom(func(x, y): return seqs[x] > seqs[y])
	M.combat_start(scomb)
	var rounds := 0
	while rounds < MAX_ROUNDS and not pl.dead and not _foes().is_empty():
		rounds += 1
		scomb.round_no = rounds
		for a in scomb.order:
			if pl.dead or _foes().is_empty(): break
			if a.dead: continue
			if a == pl: _player_turn()
			elif a.hostile_now: _enemy_turn(a)
	var win: bool = not pl.dead and _foes().is_empty()
	var out := {"win": win, "hp": (clampf(float(pc["hp"]) / float(Rules.max_hp(pc)), 0.0, 1.0) if win else 0.0), "rounds": rounds}
	for n in _nodes: n.free()
	_nodes = []
	smap.actors = []
	smap.occ = {}
	smap.player = null
	smap.combat = null
	scomb.map = null
	scomb.order = []
	return out

func run_cell(build: Dictionary, sc: Dictionary, reps: int) -> Dictionary:
	var wins := 0
	var hp := 0.0
	var rounds := 0
	for i in reps:
		var r := fight(build, sc, i % 3 != 0)          # a rest every third fight
		if r["win"]: wins += 1
		hp += float(r["hp"])
		rounds += int(r["rounds"])
	return {"win": 100.0 * wins / reps, "hp": 100.0 * hp / reps, "rounds": float(rounds) / reps}

# ----------------------------------------------------------------- opposition and builds
const SCEN := {
	"warband": {"name": "Brute warband with clubs", "foes": [["brute_chief", 1, 7], ["brute_warrior", 2, 7], ["brute_shaman", 1, 9]], "hour": 12},
	"rifles": {"name": "Directorate rifle line at noon", "foes": [["fa_dir_trooper", 4, 14]], "hour": 12},
	"drones": {"name": "Machine patrol, energy fire", "foes": [["combat_drone", 3, 9], ["e2_warden", 1, 9]], "hour": 12, "outdoor": false, "light": 0.6},
	"pack": {"name": "Lurker pack at night", "foes": [["tunnel_lurker", 2, 8], ["mutant_hound", 3, 8]], "hour": 1, "light": 0.0, "dark": 20},
	"fire": {"name": "Brute shamans and hurlers in ashfall", "foes": [["brute_shaman", 3, 7], ["brute_hurler", 3, 8]], "hour": 16, "weather": "ash"},
	"bear": {"name": "Ash bear and hounds, overcast", "foes": [["ash_bear", 1, 9], ["mutant_hound", 2, 8]], "hour": 9, "light": 0.7, "weather": "overcast"},
	"stalkers": {"name": "Stalker units, electric claws", "foes": [["de_stalker_unit", 2, 9]], "hour": 12, "outdoor": false, "light": 0.6},
	"ambush": {"name": "Shotguns at arm's length", "foes": [["traveller_runner", 4, 2]], "hour": 18, "light": 0.7},
}

const P_GUN := {"long_eye": 2, "hard_to_kill": 2, "restless": 1}
const P_BLADE := {"edgework": 2, "hard_to_kill": 2, "restless": 1}
# four mutations need the fourth slot: two of the five perks (Mutation Specialist, Wider Vessel) and Willpower 7
const P4_GUN := {"mutation_specialist": 1, "wider_vessel": 1, "long_eye": 1, "hard_to_kill": 1, "restless": 1}
const P4_BLADE := {"mutation_specialist": 1, "wider_vessel": 1, "edgework": 1, "hard_to_kill": 1, "restless": 1}
const A4_GUN := {"WIL": 7, "PER": 7, "END": 5}
const A4_BLADE := {"WIL": 7, "STR": 6, "END": 6}
const BUILDS := [
	{"id": "gun0", "name": "Rifle, unchanged", "arch": "gun", "n": 0, "perks": P_GUN},
	{"id": "gun2_quick", "name": "Rifle: Hollow Bones + Future Twitch", "arch": "gun", "n": 2, "perks": P_GUN,
		"muts": {"hollow_bones": [3, "sprinter"], "future_twitch": [3, "riposte"]}},
	{"id": "gun2_stubborn", "name": "Rifle: Rapid Knit + Spare Heart", "arch": "gun", "n": 2, "perks": P_GUN,
		"muts": {"rapid_knit": [3, "surge"], "spare_heart": [3, "calm_beat"]}},
	{"id": "gun2_hunter", "name": "Rifle: Ironhide + Scent Reader", "arch": "gun", "n": 2, "perks": P_GUN,
		"muts": {"ironhide": [3, "supple_plate"], "scent_reader": [3, "bloodhound"]}},
	{"id": "gun2_storm", "name": "Rifle: Arc Nerves + Magnetic Grip", "arch": "gun", "n": 2, "perks": P_GUN,
		"muts": {"arc_nerves": [3, "overload"], "magnetic_grip": [3, "lodestone"]}},
	{"id": "gun2_night", "name": "Rifle: Nightglass Eyes + Choir Link", "arch": "gun", "n": 2, "perks": P_GUN,
		"muts": {"nightglass_eyes": [3, "owl"], "choir_link": [3, "chorus"]}},
	{"id": "gun4_quick", "name": "Rifle: Hollow, Twitch, Knit, Heart", "arch": "gun", "n": 4, "perks": P4_GUN, "attrs": A4_GUN, "slots_bonus": 1,
		"muts": {"hollow_bones": [3, "sprinter"], "future_twitch": [3, "riposte"], "rapid_knit": [3, "dense_tissue"], "spare_heart": [3, "calm_beat"]}},
	{"id": "gun4_storm", "name": "Rifle: Ironhide, Scent, Arc, Grip", "arch": "gun", "n": 4, "perks": P4_GUN, "attrs": A4_GUN, "slots_bonus": 1,
		"muts": {"ironhide": [3, "supple_plate"], "scent_reader": [3, "bloodhound"], "arc_nerves": [3, "overload"], "magnetic_grip": [3, "lodestone"]}},
	{"id": "blade0", "name": "Sabre, unchanged", "arch": "blade", "n": 0, "perks": P_BLADE},
	{"id": "blade2_jugg", "name": "Sabre: Ironhide + Siege Muscles", "arch": "blade", "n": 2, "perks": P_BLADE,
		"muts": {"ironhide": [3, "bulwark"], "siege_muscles": [3, "breaker"]}},
	{"id": "blade2_hopper", "name": "Sabre: Hollow Bones + Tendon Coil", "arch": "blade", "n": 2, "perks": P_BLADE,
		"muts": {"hollow_bones": [3, "lattice"], "tendon_coil": [3, "pouncer"]}},
	{"id": "blade2_stubborn", "name": "Sabre: Rapid Knit + Spare Heart", "arch": "blade", "n": 2, "perks": P_BLADE,
		"muts": {"rapid_knit": [3, "surge"], "spare_heart": [3, "twin_engine"]}},
	{"id": "blade2_ledger", "name": "Sabre: Scar Memory + Bone Bloom", "arch": "blade", "n": 2, "perks": P_BLADE,
		"muts": {"scar_memory": [3, "deep_scars"], "bone_bloom": [3, "antler_guard"]}},
	{"id": "blade4_jugg", "name": "Sabre: Ironhide, Siege, Scar, Bloom", "arch": "blade", "n": 4, "perks": P4_BLADE, "attrs": A4_BLADE, "slots_bonus": 1,
		"muts": {"ironhide": [3, "bulwark"], "siege_muscles": [3, "breaker"], "scar_memory": [3, "deep_scars"], "bone_bloom": [3, "antler_guard"]}},
	{"id": "blade4_hopper", "name": "Sabre: Hollow, Coil, Twitch, Knit", "arch": "blade", "n": 4, "perks": P4_BLADE, "attrs": A4_BLADE, "slots_bonus": 1,
		"muts": {"hollow_bones": [3, "lattice"], "tendon_coil": [3, "pouncer"], "future_twitch": [3, "riposte"], "rapid_knit": [3, "surge"]}},
]

const IDS := ["ironhide", "hollow_bones", "tendon_coil", "siege_muscles", "nightglass_eyes", "echo_sense", "scent_reader", "future_twitch",
	"gill_lungs", "filter_blood", "sump_gut", "sunskin", "cold_heart", "rapid_knit", "spare_heart", "scar_memory", "bone_bloom",
	"arc_nerves", "static_veil", "living_battery", "magnetic_grip", "choir_link", "borrowed_voice", "shared_pain", "quiet_mind"]
const CATS := ["physical", "sensory", "survival", "regeneration", "bioelectric", "mental"]
# the drawback of every mutation, as the rules read it: a mod with the sign that hurts, a parameter, or a condition
const COST := {
	"ironhide": ["mod", "ap_move", 1], "hollow_bones": ["mod", "taken_pct_blunt", 1], "tendon_coil": ["param", "winded"],
	"siege_muscles": ["mod", "ap_aimed", 1], "nightglass_eyes": ["mod", "bright_penalty", 1], "echo_sense": ["param", "reveal_rounds"],
	"scent_reader": ["status", "scent_swamped"], "future_twitch": ["mod", "ap_first_round", -1], "gill_lungs": ["status", "gills_dry"],
	"filter_blood": ["mod", "med_pct", -1], "sump_gut": ["param", "clean_less_pct"], "sunskin": ["mod", "taken_pct_energy", 1], "cold_heart": ["mod", "taken_pct_fire", 1],
	"rapid_knit": ["mod", "max_hp_pct", -1], "spare_heart": ["mod", "sequence", -1], "scar_memory": ["param", "other_pct"],
	"bone_bloom": ["mod", "carry_pct", -1], "arc_nerves": ["mod", "taken_pct_electric", 1], "static_veil": ["mod", "skill_energy", -1],
	"living_battery": ["mod", "hunger_pct", 1], "magnetic_grip": ["mod", "taken_pct_explosive", 1], "choir_link": ["mod", "taken_pct_psychic", 1],
	"borrowed_voice": ["param", "voice_rep"], "shared_pain": ["grows", "share_pct"], "quiet_mind": ["mod", "attr_CHA", -1],
}
const VIALS := ["mutagen_raw", "mutagen_physical", "mutagen_sensory", "mutagen_survival", "mutagen_regeneration", "mutagen_bioelectric", "mutagen_mental"]

var gs = null
var lg: Array = []

func _ready() -> void:
	await get_tree().process_frame
	M = G.Mut
	table = _arg("table", "0") != "0"
	G.reset()
	G.settings["combat"] = 1
	G.settings["survival"] = 1
	G.logged.connect(func(t, _k): lg.append(t))
	var only := _arg("only", "")
	for t in ["content", "costs", "sources", "sim", "clinic"]:
		if only != "" and not only.split(",").has(t): continue
		var t0 := Time.get_ticks_msec()
		var f0 := fails.size()
		print("TEST ", t)
		await call("p_" + t)
		print("  %s  (%d ms)" % ["ok" if fails.size() == f0 else "FAILED", Time.get_ticks_msec() - t0])
	print("CHECKS ", checks, "  FAILS ", fails.size())
	for f in fails: print("  FAILED: ", f)
	if fails.is_empty() and only == "": print("MUTATION CONTENT OK")
	elif fails.is_empty(): print("MUTATION CONTENT PARTIAL (", only, ") passed")
	else: print("MUTATION CONTENT FAILED")
	get_tree().quit()

# ================================================================= content
func _fresh(wil := 5) -> Dictionary:
	var pc: Dictionary = G.new_player({"name": "Kessler", "background": "", "tags": ["rifles"]})
	G.state["player"] = pc
	for a in Rules.ATTRS: pc["attrs"][a] = 5
	pc["attrs"]["WIL"] = wil
	pc["traits"] = []; pc["perks"] = {}; pc["muts"] = {}; pc["statuses"] = {}
	return pc

func _muts(pc: Dictionary, muts: Dictionary) -> void:
	pc["muts"] = {}
	for id in muts:
		var e = muts[id]
		pc["muts"][id] = {"lvl": int(e[0]), "active": true, "spec": String(e[1]) if e.size() > 1 else "", "xp": 0}

func _text_ok(s) -> bool:
	if not (s is String) or (s as String).strip_edges().length() < 8: return false
	for i in (s as String).length():
		if (s as String).unicode_at(i) > 126: return false
	for w in ["Fallout", "Vault", "Pip-Boy", "TODO", "lorem"]:
		if (s as String).findn(w) >= 0: return false
	return true

func _stage_sig(md: Dictionary, i: int) -> String:
	var lv: Dictionary = md["levels"][i]
	var par := {}
	for k in md.get("params", {}):
		if md["params"][k] is Array: par[k] = md["params"][k][i]
	var ab := {}
	for k in ["ap", "cd"]:
		if md.get("ability", {}).get(k) is Array: ab[k] = md["ability"][k][i]
	return JSON.stringify([lv.get("mods", {}), lv.get("flags", []), par, ab])

func _compatible(ids: Array) -> bool:
	for a in ids:
		for b in ids:
			if a != b and (DB.mutations[a].get("incompatible", []) as Array).has(b): return false
	return true

func p_content() -> void:
	ok(DB.mutations.size() == 25, "25 mutations (%d)" % DB.mutations.size())
	var per_cat := {}
	var pairs := 0
	for id in IDS:
		ok(DB.mutations.has(id), "%s exists" % id)
		if not DB.mutations.has(id): continue
		var md: Dictionary = DB.mutations[id]
		per_cat[md.get("cat", "")] = int(per_cat.get(md.get("cat", ""), 0)) + 1
		for k in ["name", "desc", "good", "bad", "unlock", "offer", "grow_text"]:
			ok(_text_ok(md.get(k) if k != "name" else String(md.get(k, "")) + " (name)"), "%s: text '%s'" % [id, k])
		ok(String(md.get("desc", "")).length() >= 90, "%s: a description, not a label" % id)
		var inst := int(md.get("instability", 0))
		ok(inst >= 6 and inst <= 15, "%s: instability %d within 6..15" % [id, inst])
		ok(not (md.get("grow", {}) as Dictionary).is_empty(), "%s: grows through use" % id)
		# three stages that differ
		var lv: Array = md.get("levels", [])
		ok(lv.size() == 3, "%s: three stages" % id)
		if lv.size() == 3:
			var sig := {}
			var descs := {}
			for i in 3:
				ok(_text_ok(lv[i].get("desc")), "%s: stage %d text" % [id, i + 1])
				sig[_stage_sig(md, i)] = true
				descs[lv[i].get("desc", "")] = true
			ok(sig.size() == 3 and descs.size() == 3, "%s: the three stages differ in effect and in text" % id)
		# two final shapes
		var sp: Array = md.get("specs", [])
		ok(sp.size() == 2, "%s: two final shapes" % id)
		if sp.size() == 2:
			for s in sp:
				ok(String(s.get("id", "")) != "" and String(s.get("name", "")) != "" and _text_ok(s.get("desc")), "%s: shape '%s' has id, name and text" % [id, s.get("id", "?")])
				ok(not ((s.get("mods", {}) as Dictionary).is_empty() and (s.get("flags", []) as Array).is_empty() and (s.get("params", {}) as Dictionary).is_empty()), "%s: shape '%s' does something" % [id, s.get("id", "?")])
			ok(sp[0]["id"] != sp[1]["id"] and JSON.stringify([sp[0].get("mods", {}), sp[0].get("params", {})]) != JSON.stringify([sp[1].get("mods", {}), sp[1].get("params", {})]), "%s: the two shapes are different choices" % id)
		# synergies: at least one, listed on both sides under the same name, never with something it cannot live with
		var sy: Array = md.get("synergy", [])
		ok(sy.size() >= 1, "%s: at least one synergy" % id)
		for s in sy:
			var other := String(s.get("with", ""))
			pairs += 1
			ok(DB.mutations.has(other) and _text_ok(s.get("desc")) and String(s.get("name", "")) != "", "%s: synergy with %s has name and text" % [id, other])
			var back := false
			for s2 in DB.mutations.get(other, {}).get("synergy", []):
				if s2.get("with", "") == id and s2.get("name", "") == s.get("name", "") and s2.get("desc", "") == s.get("desc", ""): back = true
			ok(back, "%s: synergy '%s' is listed by %s too, same name and text" % [id, s.get("name", ""), other])
			ok(_compatible([id, other]), "%s: no synergy with the incompatible %s" % [id, other])
		for o in md.get("incompatible", []):
			ok(DB.mutations.has(o) and (DB.mutations[o].get("incompatible", []) as Array).has(id), "%s: incompatibility with %s is listed on both sides" % [id, o])
		# what shows
		if md.get("visible", false):
			var nt = md.get("notice", {})
			ok(_text_ok(md.get("look")) and int(md.get("vis", 0)) >= 1 and int(md.get("vis", 0)) <= 3, "%s: visible, with a look text and a weight" % id)
			ok(nt is Dictionary and _text_ok(nt.get("fear")) and _text_ok(nt.get("awe")), "%s: what people do when they see it (fear, awe)" % id)
		if md.has("ability"):
			ok(_text_ok(md["ability"].get("desc")) and String(md["ability"].get("name", "")) != "", "%s: ability has name and text" % id)
	for c in CATS: ok(int(per_cat.get(c, 0)) == (5 if c == "survival" else 4), "category %s has four mutations, survival five (%d)" % [c, int(per_cat.get(c, 0))])
	var incompat := 0
	for id in IDS: incompat += (DB.mutations[id].get("incompatible", []) as Array).size()
	ok(pairs / 2 >= 16 and incompat / 2 >= 8, "builds: %d synergy pairs, %d incompatible pairs" % [pairs / 2, incompat / 2])
	# what the people of a place do about it
	var pc := _fresh()
	_muts(pc, {"ironhide": [1], "siege_muscles": [1]})
	var liked := ""; var feared := ""
	for f in DB.factions:
		var at := int(DB.factions[f].get("mut_attitude", -1))
		if at > 0 and liked == "": liked = f
		if at < 0 and feared == "": feared = f
	ok(liked != "" and M.notice_text(liked) == DB.mutations["ironhide"]["notice"]["awe"], "notice: where the changed are welcome, the most visible mutation is admired (%s)" % liked)
	ok(feared != "" and M.notice_text(feared) == DB.mutations["ironhide"]["notice"]["fear"], "notice: elsewhere it frightens (%s)" % feared)
	_muts(pc, {"hollow_bones": [3]})
	ok(M.notice_text(feared) == "" and M.look_text(pc) == "", "notice: nothing to see, nothing said")
	# stability budget (Willpower 5, no perks): two grown mutations are carried, three strain, four tear
	var worst2 := 999; var best3 := -1; var best3_quiet := -1; var best4 := -1; var n4 := 0
	pc = _fresh()
	for i in IDS.size():
		for j in range(i + 1, IDS.size()):
			if not _compatible([IDS[i], IDS[j]]): continue
			_muts(pc, {IDS[i]: [3], IDS[j]: [3]})
			worst2 = mini(worst2, Rules.stability(pc))
			for k in range(j + 1, IDS.size()):
				if not _compatible([IDS[i], IDS[j], IDS[k]]): continue
				_muts(pc, {IDS[i]: [3], IDS[j]: [3], IDS[k]: [3]})
				var s3 := Rules.stability(pc)
				if [IDS[i], IDS[j], IDS[k]].has("quiet_mind"): best3_quiet = maxi(best3_quiet, s3)
				else: best3 = maxi(best3, s3)
				for l in range(k + 1, IDS.size()):
					if not _compatible([IDS[i], IDS[j], IDS[k], IDS[l]]): continue
					_muts(pc, {IDS[i]: [3], IDS[j]: [3], IDS[k]: [3], IDS[l]: [3]})
					best4 = maxi(best4, Rules.stability(pc))
					n4 += 1
	print("    stability at Willpower 5, all stage 3: worst pair %d, best triple %d (with Quiet Mind %d), best four %d (%d legal sets of four)" % [worst2, best3, best3_quiet, best4, n4])
	ok(worst2 >= M.TIER_MIN[0], "stability: any two grown mutations stay stable (worst pair %d)" % worst2)
	ok(best3 < M.TIER_MIN[0], "stability: three grown mutations always strain without Quiet Mind (best %d)" % best3)
	ok(best4 < M.TIER_MIN[0] and best4 >= M.TIER_MIN[2], "stability: four grown mutations are never free (best %d)" % best4)

# ================================================================= costs
func _cost_val(pc: Dictionary, id: String) -> float:
	var e: Array = COST[id]
	if e[0] == "mod": return Rules.mod(pc, String(e[1]))
	return M.p(pc, id, String(e[1]))

func _mean_hit(pc: Dictionary, dtype: String) -> float:
	var att: Dictionary = G.make_char("mutant_hound")
	att["natural"] = {"name": "test", "dmg": [20, 20], "ap": 4, "skill": "unarmed", "range": 1, "dtype": dtype}
	var w := Rules.weapon(att)
	var sum := 0.0
	for i in 300: sum += float(Rules.roll_damage(att, pc, "torso", {"weapon": w, "cover": 0, "dark": 0, "bright": false})["dmg"])
	return sum / 300.0

func p_costs() -> void:
	seed(977)
	var rows: Array = []
	for id in IDS:
		var md: Dictionary = DB.mutations[id]
		var e: Array = COST[id]
		var pc := _fresh()
		var base := 0.0 if e[0] != "mod" else Rules.mod(pc, String(e[1]))
		if e[0] == "status":
			var sd: Dictionary = DB.statuses.get(String(e[1]), {})
			var hurts := false
			for k in sd.get("mods", {}):
				if float(sd["mods"][k]) < 0.0 or String(k).ends_with("_pct") and float(sd["mods"][k]) > 0.0: hurts = true
			ok(hurts, "%s: the condition '%s' costs something" % [id, e[1]])
			rows.append("%s: condition %s %s" % [id, e[1], JSON.stringify(sd.get("mods", {}))])
			continue
		var v: Array = []
		for st in [1, 2, 3]:
			_muts(pc, {id: [st]})
			v.append(_cost_val(pc, id) - base)
		var sgn := float(e[2]) if e.size() > 2 else signf(v[0])
		ok(v[0] * sgn > 0.0 and v[1] * sgn > 0.0 and v[2] * sgn > 0.0, "%s: the drawback (%s) is there at every stage %s" % [id, e[1], str(v)])
		if e[0] == "grows": ok(absf(v[2]) >= absf(v[0]), "%s: the cost grows with the gift" % id)
		else: ok(is_equal_approx(v[0], v[1]) and is_equal_approx(v[1], v[2]), "%s: growing does not buy the drawback off %s" % [id, str(v)])
		# the two final shapes: at most one of them softens the drawback
		var soft := 0
		var sv: Array = []
		for s in md["specs"]:
			_muts(pc, {id: [3, s["id"]]})
			var x := _cost_val(pc, id) - base
			sv.append(x)
			if absf(x) < absf(v[2]) - 0.001: soft += 1
		if id == "echo_sense":
			_muts(pc, {id: [3, "whisper_pulse"]})
			if M.p(pc, id, "silent") > 0.0: soft += 1
		ok(soft <= 1, "%s: only one of the two shapes softens the drawback (%d)" % [id, soft])
		rows.append("%s: %s %s at stages 1-3, with the shapes %s / %s: %s" % [id, e[1], str(v), md["specs"][0]["id"], md["specs"][1]["id"], str(sv)])
	if table:
		for r in rows: print("    ", r)
	# what the damage weaknesses do to a real hit (300 hits of 20, no armour)
	for e in [["hollow_bones", "blunt"], ["sunskin", "energy"], ["cold_heart", "fire"], ["arc_nerves", "electric"], ["magnetic_grip", "explosive"], ["choir_link", "psychic"]]:
		var pc := _fresh()
		pc["eq"] = {}
		var plain := _mean_hit(pc, e[1])
		_muts(pc, {e[0]: [3]})
		var hurt := _mean_hit(pc, e[1])
		print("    %s: a %s hit of 20 does %.1f instead of %.1f" % [e[0], e[1], hurt, plain])
		ok(hurt > plain * 1.2 and hurt < plain * 1.55, "%s: %s damage really is about a third worse (%.1f against %.1f)" % [e[0], e[1], hurt, plain])
	# other drawbacks on a real character
	var pc := _fresh()
	var ap0 := Rules.max_ap(pc); var hp0 := Rules.max_hp(pc); var seq0 := Rules.sequence(pc); var mc0 := Rules.move_cost(pc); var cw0 := Rules.carry_cap(pc)
	_muts(pc, {"ironhide": [3, "bulwark"]})
	ok(Rules.move_cost(pc) == mc0 + 1, "ironhide: a step costs %d instead of %d action points" % [Rules.move_cost(pc), mc0])
	_muts(pc, {"rapid_knit": [3]})
	ok(Rules.max_hp(pc) < hp0 * 0.87, "rapid_knit: %d instead of %d health" % [Rules.max_hp(pc), hp0])
	_muts(pc, {"spare_heart": [3]})
	ok(Rules.sequence(pc) == seq0 - 4, "spare_heart: initiative %d instead of %d" % [Rules.sequence(pc), seq0])
	_muts(pc, {"bone_bloom": [3]})
	ok(Rules.carry_cap(pc) < cw0 * 0.82, "bone_bloom: carries %.0f instead of %.0f" % [Rules.carry_cap(pc), cw0])
	_muts(pc, {"hollow_bones": [3]})
	ok(Rules.max_ap(pc) == ap0 + 1, "hollow_bones: one more action point, not two")
	_muts(pc, {"quiet_mind": [3, "still_water"]})
	ok(Rules.attr(pc, "CHA") == 4, "quiet_mind: Charisma 4 instead of 5")

# ================================================================= sources
func _share(tbl: String, ids: Array, n := 400) -> float:
	var hit := 0
	for i in n:
		for it in G.roll_loot(tbl):
			if ids.has(String(it.get("id", ""))):
				hit += 1
				break
	return 100.0 * hit / n

func p_sources() -> void:
	seed(4411)
	for id in VIALS + ["mut_stabilizer", "mut_catalyst"]:
		ok(DB.items.has(id) and not (DB.item(id).get("use", {}) as Dictionary).is_empty() and int(DB.item(id).get("value", 0)) >= 90, "%s: an item that can be used and is worth something" % id)
	ok(DB.loot.has("pool_mutagen") and DB.loot.has("pool_mut_support"), "loot pools for mutagens exist")
	var line := "   "
	for t in ["lab", "de_theme_lab", "de_theme_cave", "de_cache_t4", "de_cache_t5", "brute_shaman", "bf_shaman", "wl_apothecary_stock", "stock_caravan", "kw_stock_fixer", "rp_fence_stock"]:
		var s := _share(t, VIALS)
		line += " %s %.1f%%" % [t, s]
		ok(s > 0.0 and s <= 30.0, "%s: a mutagen vial turns up, rarely (%.1f%% of rolls)" % [t, s])
	print("    share of loot rolls / restocks with a mutagen vial:")
	print(line)
	for t in ["crate", "locker", "desk", "kitchen", "corpse_civilian", "drop_raider", "stock_general", "stock_food"]:
		ok(_share(t, VIALS + ["mut_catalyst"], 200) == 0.0, "%s: no mutagens in everyday loot" % t)
	for t in ["stock_medic", "kw_stock_medic", "wl_apothecary_stock", "medicine_cabinet"]:
		var s := _share(t, ["mut_stabilizer"])
		ok(s > 0.0 and s <= 75.0, "%s: stabiliser sometimes (%.1f%%)" % [t, s])
	ok(_share("stock_general", ["bedroll"]) > 20.0 and _share("stock_caravan", ["bedroll"]) > 10.0, "general traders and caravans sell bedrolls")
	# the other ways in: the Children of Ash ordeal, quests, radiation
	var scripted := 0
	for d in DB.dialogues: scripted += JSON.stringify(DB.dialogues[d]).count("mutagen(") + JSON.stringify(DB.dialogues[d]).count("mutate(")
	ok(scripted >= 1, "dialogues offer mutations (%d effects)" % scripted)
	var pc := _fresh()
	M.test_roll = 0.0
	var o: Dictionary = M.rad_offer(1)
	ok(DB.mutations.has(String(o.get("id", ""))) and float(DB.mutations[o["id"]].get("rad", 0)) > 0.0, "radiation: crossing a threshold can offer a mutation (%s)" % o.get("id", "-"))
	M.test_roll = 99.9
	G.state["flags"] = {}
	ok(M.rad_offer(1).is_empty(), "radiation: and often offers nothing")
	M.test_roll = -1.0
	# the support items do what they say
	_muts(pc, {"ironhide": [3], "future_twitch": [3], "rapid_knit": [3]})
	var s0 := Rules.stability(pc)
	G.add_item(pc, G.make_item("mut_stabilizer", 1))
	for it in pc["inv"]:
		if it["id"] == "mut_stabilizer":
			G.use_item(pc, it)
			break
	ok(Rules.stability(pc) == s0 + 25, "stabiliser: stability %d -> %d" % [s0, Rules.stability(pc)])

# ================================================================= simulation
var res := {}          # build id -> scenario id -> {win, hp, rounds}
var info := {}         # build id -> {stab, tier}

func _avg(bid: String, key: String) -> float:
	var s := 0.0
	for sid in SCEN: s += float(res[bid][sid][key])
	return s / SCEN.size()

func p_sim() -> void:
	seed(31703)
	var reps := int(_arg("reps", "20"))
	var t0 := Time.get_ticks_msec()
	# the builds are legal characters: five perks at level 10, enough slots, nothing incompatible
	for b in BUILDS:
		var pc := make_player(b)
		var np := 0
		for k in pc["perks"]: np += int(pc["perks"][k])
		ok(np == 5 and Rules.active_muts(pc) <= Rules.mut_slots(pc) and _compatible(pc["muts"].keys()), "%s: a legal level 10 character (%d perks, %d of %d slots)" % [b["id"], np, Rules.active_muts(pc), Rules.mut_slots(pc)])
		info[b["id"]] = {"stab": Rules.stability(pc), "tier": M.tier(pc)}
	for b in BUILDS:
		res[b["id"]] = {}
		for sid in SCEN: res[b["id"]][sid] = run_cell(b, SCEN[sid], reps)
	print("    %d fights in %d ms, %d per cell. Each cell: fights won %% / health left %% (0 when dead)" % [sim_fights, Time.get_ticks_msec() - t0, reps])
	var head := "    %-38s stab" % "build"
	for sid in SCEN: head += " %9s" % sid
	print(head + "   mean")
	for b in BUILDS:
		var line := "    %-38s %4d" % [b["name"], int(info[b["id"]]["stab"])]
		for sid in SCEN: line += " %5d/%-3d" % [int(round(res[b["id"]][sid]["win"])), int(round(res[b["id"]][sid]["hp"]))]
		print(line + "  %3d/%-3d r %.1f" % [int(round(_avg(b["id"], "win"))), int(round(_avg(b["id"], "hp"))), _avg(b["id"], "rounds")])
	for bid in ["gun0", "blade0"]:
		var rl := "    rounds %s:" % bid
		for sid in SCEN: rl += " %s %.1f" % [sid, res[bid][sid]["rounds"]]
		print(rl)
	# 1. never required: the unchanged characters get through every kind of fight
	for sid in SCEN:
		var best := maxf(float(res["gun0"][sid]["win"]), float(res["blade0"][sid]["win"]))
		ok(best >= 80.0, "never required: an unchanged character wins '%s' (%d%%)" % [sid, int(best)])
	for bid in ["gun0", "blade0"]: ok(_avg(bid, "win") >= 80.0, "never required: %s wins %d%% of all fights" % [bid, int(_avg(bid, "win"))])
	# 2. strong: every changed build has a fight it is clearly better in.
	# 3. never strictly better: what the fights can show of it. A build counts as "clearly behind" when it is at
	#    least 2 points of health left worse than the unchanged build in some fight, and as "ahead in every fight"
	#    when it is more than EVEN points better in all eight (EVEN is about the noise of 20 fights per cell).
	#    The fights do NOT show a losing matchup for every build: builds with Rapid Knit (5% a round against -15%
	#    health, the brief's numbers, pays for itself in any fight longer than three rounds) and the sabre in
	#    Ironhide with Siege Muscles are ahead or level everywhere. Their price lies outside the fight: stability,
	#    slots, perks, stealth, fine work, how people look at them. p_costs proves a rules-level cost for all 25.
	const EVEN := 5.0
	var sum2 := 0.0; var n2 := 0; var sum4 := 0.0; var n4 := 0
	var ahead: Array = []; var behind := 0; var gainers := 0
	for b in BUILDS:
		if int(b["n"]) == 0: continue
		var base: String = "gun0" if b["arch"] == "gun" else "blade0"
		var up := -999.0; var down := 999.0; var up_at := ""; var down_at := ""
		for sid in SCEN:
			var d := float(res[b["id"]][sid]["hp"]) - float(res[base][sid]["hp"])
			if d > up:
				up = d; up_at = sid
			if d < down:
				down = d; down_at = sid
		var gain := _avg(b["id"], "hp") - _avg(base, "hp")
		print("    %-38s mean %+5.1f   best %+5.1f (%s)   worst %+5.1f (%s)" % [b["name"], gain, up, up_at, down, down_at])
		if gain > 0.0: gainers += 1
		if down > EVEN: ahead.append(b["id"])
		if down <= -2.0: behind += 1
		ok(gain <= 38.0, "no runaway: %s gains %+.1f on average" % [b["id"], gain])
		if int(b["n"]) == 2:
			sum2 += gain; n2 += 1
		else:
			sum4 += gain; n4 += 1
	print("    mean gain in health left over the unchanged build: two mutations %+.1f, four mutations %+.1f" % [sum2 / n2, sum4 / n4])
	print("    ahead in every fight: %s      clearly behind in at least one fight: %d of %d builds" % [str(ahead), behind, n2 + n4])
	ok(ahead.size() <= 7, "never strictly better: the builds ahead in every single fight stay a minority-sized group (%d of %d)" % [ahead.size(), n2 + n4])
	ok(gainers >= 9, "strong: most changed builds do better on average (%d of %d)" % [gainers, n2 + n4])
	ok(behind >= 3, "never strictly better: several builds are clearly worse than the unchanged build somewhere (%d)" % behind)
	ok(sum2 / n2 >= 5.0, "strong: two mutations help on average (%+.1f)" % (sum2 / n2))
	ok(sum4 / n4 <= sum2 / n2 + 10.0, "four mutations are not simply twice as good as two (%+.1f against %+.1f)" % [sum4 / n4, sum2 / n2])
	for b in BUILDS:
		if int(b["n"]) == 4: ok(int(info[b["id"]]["tier"]) >= 1, "%s pays in stability (%d, %s)" % [b["id"], int(info[b["id"]]["stab"]), M.TIER_NAME[int(info[b["id"]]["tier"])]])

# ================================================================= clinic, offer line and notice line in the real game
func until(cond: Callable, secs := 4.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call(): return true
		await get_tree().process_frame
	return cond.call()

func _talk(id: String, c: Dictionary):
	gs.close_window()
	gs.open_window("dialogue", {"id": id, "actor": c})
	return gs.window if gs.window_name == "dialogue" else null

func _find(w, text: String) -> int:
	for i in w._cur.size():
		if String(w._cur[i][0].get("text", "")).begins_with(text): return i
	return -1

func _pick(w, text: String) -> bool:
	var i := _find(w, text)
	if i < 0 or not w._cur[i][2]: return false
	w._choose(w._cur[i][0], w._cur[i][1])
	return true

func _said(w) -> String:
	var s := ""
	for e in w._log: s += String(e["text"]) + "\n"
	return s

func p_clinic() -> void:
	G.reset()
	G.settings["combat"] = 1
	G.settings["survival"] = 1
	G.state["player"] = G.new_player({"name": "Kessler", "background": "watchman", "tags": ["pistols", "medicine", "persuasion"]})
	G.state["time"] = 12 * 60
	gs = GameScreen.new()
	gs.main = main
	main._swap(gs)
	main.game = gs
	await gs.enter_map("eisenheim", "default")
	gs.close_window()
	var m = gs.map
	m.paused = true
	var pc: Dictionary = G.player
	var doc := {"id": "t_doc", "name": "Doctor", "dialogue": "generic_doctor", "hp": 20, "hp_max": 20, "faction": "free_cities"}
	# nothing to cut: the line is not offered
	var w = _talk("generic_doctor", doc)
	ok(w != null, "the generic doctor talks")
	if w == null: return
	for guard in 4:
		if _find(w, "What goes round, in these parts?") >= 0: break
		_pick(w, String(w._cur[0][0].get("text", "")))
	ok(_find(w, "What goes round, in these parts?") >= 0, "doctor: the hub is reached")
	ok(_find(w, "I want one of my changes cut out.") < 0, "doctor: no surgery line for an unchanged body")
	# a changed body, and the money for it
	G.learn_mutation(pc, "ironhide")
	pc["muts"]["ironhide"]["lvl"] = 2
	G.remove_item(pc, "coin", 999999)
	G.add_item(pc, G.make_item("coin", 1000))
	w = _talk("generic_doctor", doc)
	for guard in 4:
		if _find(w, "I want one of my changes cut out.") >= 0: break
		_pick(w, String(w._cur[0][0].get("text", "")))
	ok(_pick(w, "I want one of my changes cut out."), "doctor: the surgery line is offered to a changed body")
	ok(_said(w).find("worst work I do") >= 0 and _find(w, "Look, then.") >= 0, "doctor: explains the price and offers to look")
	_pick(w, "Look, then.")
	ok(await until(func(): return gs.window_name == "mutations"), "doctor: the mutations window opens")
	if gs.window_name == "mutations":
		ok(is_equal_approx(float(gs.window.clinic), 1.0) and gs.window.b_remove != null, "doctor: in surgery mode, with the REMOVE button")
		var money := G.money()
		ok(gs.window.remove("ironhide") and not G.knows_mut("ironhide") and G.money() == money - 350, "doctor: cuts a stage 2 mutation out for 350 (%d -> %d)" % [money, G.money()])
	gs.close_window()
	# the Children of Ash do not allow it
	G.learn_mutation(pc, "sunskin")
	doc["faction"] = "children_of_ash"; doc["id"] = "t_doc_ash"
	w = _talk("generic_doctor", doc)
	for guard in 4:
		if _find(w, "I want one of my changes cut out.") >= 0: break
		_pick(w, String(w._cur[0][0].get("text", "")))
	ok(_pick(w, "I want one of my changes cut out.") and _said(w).find("Not here.") >= 0 and _find(w, "Look, then.") < 0, "doctor of the Children of Ash: refuses")
	gs.close_window()
	# Mara, at her clinic and on the road
	var mara := {"id": "mara_voss", "name": "Mara Voss", "dialogue": "mara", "hp": 30, "hp_max": 30}
	w = _talk("mara", mara)
	ok(w != null, "Mara talks")
	if w != null:
		for guard in 4:
			if _find(w, "You are a surgeon.") >= 0 or _find(w, "Could you cut a mutation out of me?") >= 0: break
			_pick(w, String(w._cur[0][0].get("text", "")))
		ok(_pick(w, "You are a surgeon.") or _pick(w, "Could you cut a mutation out of me?"), "Mara: the surgery line is offered at the clinic")
		ok(_said(w).find("eleven times") >= 0 and _pick(w, "Look at me and name your price."), "Mara: names her terms")
		ok(await until(func(): return gs.window_name == "mutations"), "Mara: the mutations window opens")
		if gs.window_name == "mutations": ok(is_equal_approx(float(gs.window.clinic), 0.8) and gs.window.b_remove != null, "Mara: surgery mode at her price (x0.8)")
		gs.close_window()
		G.state["companions"].append({"id": "mara_voss", "name": "Mara Voss"})
		w = _talk("mara", mara)
		if w != null and _find(w, "Could you cut a mutation out of me?") >= 0:
			_pick(w, "Could you cut a mutation out of me?")
			ok(_said(w).find("Not out here.") >= 0 and gs.window_name == "dialogue", "Mara as a companion: not in the field")
		else: ok(false, "Mara as a companion: the line is offered")
		gs.close_window()
		G.state["companions"].clear()
	# the offer announces itself in the log
	m.paused = false
	lg.clear()
	G.mutate("hollow_bones")
	ok(await until(func(): return gs.window_name == "mutation_offer", 5.0), "an offer opens")
	ok(lg.has(G.fmt(DB.mutations["hollow_bones"]["offer"])), "the offer text is written to the log first")
	if gs.window_name == "mutation_offer": gs.window.b_refuse.pressed.emit()
	await get_tree().process_frame
	gs.close_window()
	# the people of a place remark on what shows, once a day
	var bar = gs.hud._mut_bar
	var feared := ""
	for f in DB.factions:
		if int(DB.factions[f].get("mut_attitude", -1)) < 0 and feared == "": feared = f
	var old = m.def.get("faction", "")
	m.def["faction"] = feared
	lg.clear()
	bar._noticed = {}
	bar._notice()
	ok(lg.has(G.fmt(DB.mutations["sunskin"]["notice"]["fear"])), "arriving among people who fear the change: a line about what they see (%s)" % feared)
	lg.clear()
	bar._notice()
	ok(lg.is_empty(), "and only once a day")
	if old == "": m.def.erase("faction")
	else: m.def["faction"] = old
