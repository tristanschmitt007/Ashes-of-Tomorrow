extends Control
## MUTATION SYSTEM (agent A08). One file, two roles:
##   * static rule functions, reached everywhere as `G.Mut.<function>(...)` (G loads this script lazily);
##   * an instance (created once by the HUD: `G.Mut.new()`) that draws the ability bar above the console, runs the
##     targeting mode, queues mutation offers, and listens to G.request / G.time_passed.
##
## ---------------------------------------------------------------------------------------------------------------
## DATA  data/mutations.json   {id: definition}      (25 ids, see docs/MUTATIONS.md)
##   name, cat ("physical"|"sensory"|"survival"|"regeneration"|"bioelectric"|"mental"), desc, good, bad, unlock (texts)
##   visible: bool      people can see it.   look: sentence shown to the player.   vis: 1..3 weight for NPC reactions
##   tint: "#rrggbb"    multiplied onto the player sprite while the mutation is active
##   instability: n     stability cost while active (Rules.stability also takes 5 per stage above the first)
##   rad: weight        chance weight when radiation makes an offer (0 = never from radiation)
##   start: true        may be chosen in character creation (a few weaker ones; the rest is found in the world)
##   incompatible: [ids]  cannot be awake together (checked in both directions)
##   levels: [{desc, mods, flags} x3]   the three stages; exactly one is applied (Rules.sources)
##   specs:  [{id, name, desc, mods, flags, params} x2]   final specialisations, chosen once at stage 3
##   synergy: [{with, name, desc, mods, flags, params}]   applied while both mutations are active
##   params: {key: number | [stage1, stage2, stage3]}     numbers read by this file with p(c, id, key); `params` of
##                                                        the chosen spec and of active synergies are ADDED
##   ability: {name, desc, ap: n | [..], cd: n | [..] (rounds in a fight = game minutes outside), target:
##             "self"|"hex"|"actor"|"any", range: n | "<param key>", combat: "any"|"only"|"never"}
##   grow: {event: xp}  growth through use, see EVENTS.   stages: [100, 300] cumulative xp for stage 2 and 3 (default)
##   grow_text: sentence shown in the window
##   offer: sentence logged when the mutation is offered (A09).   notice: {fear, awe} what people of a faction's
##   settlement do when they see it; logged once per day and place on arrival, see notice_text() (A09, visible ones)
## Player state  G.player["muts"][id] = {lvl 1..3, active, spec, xp, cd, lock (game minute until which it cannot be
##   woken), used (Spare Heart / Bone Bloom charges spent since the last rest), scars [dtypes], dodges, foreseen,
##   riposte, acc}.   Other player keys: voices [{id, name, team}], voice {...} (the voice worn now), mut_clock,
##   mut_strain, mut_pounce, mut_capacitor.  Everything is plain JSON and saved with the game.
##
## MODS used by the first data set (all are read by Rules): dr_normal, dt_normal, ap_move, ap, ac, sequence,
##   ap_first_round, ap_aimed, taken_pct_<blunt|energy|fire|electric|explosive|psychic>, carry_pct, melee_dmg,
##   attr_STR / attr_WIL / attr_CHA, dmg_pct_melee, dmg_pct_unarmed, sight, bright_penalty, crit, skill_<skill>,
##   loot_luck, dr_poison, dr_cold, dr_psychic, dr_all, med_pct, rad_resist, hunger_pct, thirst_pct, aim_pct,
##   max_hp, max_hp_pct, regen, stability, dmg_vs_machine.
##   New mod key of this system: "trap_dmg_pct" (read by G.hurt(n, 'trap') and by trap_damage(c, n) below).
## FLAGS: ironhide (combat log line), night_vision (Rules.hit_chance, MapView light), fearless, immune_<status>,
##   rapid_knit / spare_heart / scar_memory / bone_bloom / shared_pain (kept for old data; this file tests the
##   mutation itself with has(c, id), so the flags are no longer needed for the effect).
## PARAMS read here (per mutation):
##   hollow_bones: run_pct (running speed outside fights, applied by the instance in _process)
##   tendon_coil: jump_range, winded (rounds of -2 AP), fatigue, pounce_pct, free_hop
##   echo_sense: pulse_radius, pulse_rounds, reveal_rounds, silent       scent_reader: wounded_dmg_pct, read_radius, read_rounds
##   future_twitch: dodges (free dodges per fight), riposte              gill_lungs: dive_range, dive_sneak, dry_immune
##   sump_gut: clean_less_pct, glow_rad_pct, foul_more_pct, foul_heal, foul_food (read by drink_use, called by G.use_item)
##   sunskin: sun_turn_pct, sun_hour, dim_light                          cold_heart: cold_immune
##   rapid_knit: knit_pct, surge                                         spare_heart: revive_pct, charges, purge
##   scar_memory: adapt_pct, other_pct, memory                           bone_bloom: charges, thorns
##   arc_nerves: arc_range, arc_stun, arc_dmg, overload                  static_veil: machine_sight_pct (Rules.sight), machine_aim, ally_aim, dead_zone
##   living_battery: hp_per_round, cell_hp, device_hp, cost_mult, capacitor
##   magnetic_grip: pull_range, pull_chance                              choir_link: choir_range, choir_chance, shepherd, chorus
##   borrowed_voice: voice_minutes, voice_risk (% per 5 minutes near their people), voice_risk_mult, voice_rep, voice_cd, ventriloquist
##   shared_pain: share_pct, share_cut, return_pct                       quiet_mind: loyalty_gain_pct
## EVENTS for `grow`: turn, turn_dark, hit_taken, hit_taken_<dtype>, hit_dealt, hit_dealt_melee, kill, rest, hour,
##   hour_dark, hour_night, hour_sun (all active mutations that list the event), and per mutation: use (its ability
##   worked), special (its own effect triggered: a dodge, a wound closed by the sun, a limb saved ...).
## STATUSES (data/statuses/mutations.json): mut_strained, mut_unstable, mut_critical (stability tiers, kept in sync
##   by refresh()), mut_stabilized, mut_recovery, revealed, pinged, scent_swamped, gills_dry, borrowed_voice.
##   Also used: exhausted_jump (Winded), stunned, knockdown, nauseous.
## ITEMS (data/items/mutagens.json): mutagen_raw, mutagen_<cat>, mut_stabilizer, mut_catalyst.
## HOOKS FOR MAP AND QUEST AUTHORS (never required to finish anything, only extra routes):
##   conditions  has_mut('<id>'), mut_stage('<id>'), mut_spec('<id>') == '<spec>', stability(), mut_reaction('<faction>'),
##               voice_team('<team>'), voice_of('<actor id>'), visible_mut(), mut_count()
##   effects     mutate('<id>') (offer, can be refused), grant_mut('<id>'), mutagen('<cat>'), mut_grow('<id>', n),
##               mut_remove('<id>'), mut_clinic(price_mult), mut_slot()
##   prop keys   "arc": [effects] (Arc Nerves discharged at it), "power": [effects] (Living Battery, once; the prop
##               then has state "powered"), "pull": [effects] (Magnetic Grip). Water floor tiles are swimmable with
##               Gill Lungs (Dive), anything lower than a wall can be crossed with Tendon Coil (Leap).
##   weapon key  "metal": false  keeps a weapon safe from Magnetic Grip.     map key "smoke": true = Scent Reader is useless there.
## COMBAT HOOKS called by scripts/world/combat.gd: combat_start, turn_start, hit_mod, on_damage, block_status, cheat_death.
## OTHER CALLERS: G.learn_mutation -> learned(); G.pass_time(resting) -> on_rest(); G.hurt(n, 'trap') -> trap_damage();
##   G.mutate(id) -> offer_request(); Rules.sight() reads static_veil.machine_sight_pct; the HUD creates the instance.
## REQUESTS (G.request): "rad_threshold" level 1..4 (A10 survival, at 200/400/600/800 rads) -> rad_offer();
##   "mutation_offer_q" arg {id, source, refund, do, refuse_do} -> queued, shown by the window "mutation_offer" when no
##   window is open and no fight runs; "dialogue" -> the speaker's voice is remembered (Borrowed Voice).
## FLAGS WRITTEN (G.state.flags): mut_refused_<id>, mut_offers (count), mut_rad_day_<level> (day of the last radiation
##   offer roll), mut_slot_mastery (the slot for the first fully grown mutation was given), voice_burned_<team>,
##   spare_heart_used, bone_bloom_used.
## TUNING CONSTANTS below: TIER_MIN, SPASM_CHANCE, EPISODE_MINUTES, STAGE_XP, AWAKEN_MINUTES, REMOVE_BASE /
##   REMOVE_PER_STAGE, RAD_CHANCE, VOICE_MAX. Slots: Rules.mut_slots (2 + mut_slots_bonus + mod "mut_slots", at most 4).
## Stability: Rules.stability (100 + 2 x WIL + mod "stability" - per awake mutation: instability + 5 per stage above 1).
## RULES THAT LIVE IN OTHER AGENTS' FILES (keep the data texts in line with them): heat and cold zones for cold_heart
##   and gill_lungs (survival.gd eff_heat / eff_cold), metal traps x1.25 for magnetic_grip (world/ext/events.gd),
##   echo_sense / scent_reader help to notice hidden things (dungeon_events.gd notice_score), faction standing from
##   visible mutations (factions.gd reads G.mut_reaction).
## ---------------------------------------------------------------------------------------------------------------

const TIER_MIN := [60, 40, 20]                       # stability below: strained, unstable, coming apart
const TIER_NAME := ["Stable", "Strained", "Unstable", "Coming apart"]
const TIER_STATUS := ["", "mut_strained", "mut_unstable", "mut_critical"]
const TIER_TEXT := ["Your body holds its changes without complaint.",
	"Below 60: -3 to hit. The changes have started to argue.",
	"Below 40: -8 to hit, Charisma -1, an 8% chance each turn to lose 2 action points, and a breakdown about every three hours.",
	"Below 20: -15 to hit, Charisma -2, -10% health, an 18% chance each turn to lose half your action points, and a breakdown every ninety minutes."]
const SPASM_CHANCE := [0, 0, 8, 18]                  # % per own combat turn, by tier
const EPISODE_MINUTES := [0, 0, 180, 90]             # a breakdown every so many game minutes, by tier
const STAGE_XP := [100, 300]                         # cumulative growth for stage 2 and stage 3
const CAT_NAME := {"physical": "Physical", "sensory": "Sensory", "survival": "Survival", "regeneration": "Regeneration", "bioelectric": "Bioelectric", "mental": "Mental"}
const AWAKEN_MINUTES := 60                           # waking a dormant mutation takes this long
const REMOVE_BASE := 150                             # clinic price: base + per stage (ration tokens)
const REMOVE_PER_STAGE := 100
const RAD_CHANCE := [35, 50, 65, 80]                 # % that a radiation threshold (level 1..4) makes an offer
const VOICE_MAX := 12
const DEAF_TEAMS := ["beasts", "machines", "hollows", "hostile", "neutral", ""]   # a borrowed voice fools nobody here
const FIRE_WORDS := ["fire", "stove", "brazier", "smoke"]
const MINT := Color("7dffb0")

static var test_roll := -1.0                         # tests: >= 0 replaces every chance roll (0 = always succeeds, 99.9 = always fails)

static func roll() -> float:
	return test_roll if test_roll >= 0.0 else randf() * 100.0

# ================================================================= definitions and state
static func mdef(id: String) -> Dictionary:
	return DB.mutations.get(id, {})

static func mstate(c: Dictionary, id: String) -> Dictionary:
	var m = c.get("muts", {}).get(id)
	return m if m is Dictionary else {}

static func has(c: Dictionary, id: String) -> bool:
	## The character carries the mutation and it is awake.
	var m = c.get("muts", {}).get(id)
	return m is Dictionary and m.get("active", false)

static func stage(c: Dictionary, id: String) -> int:
	## 1..3 while active, otherwise 0.
	var m = c.get("muts", {}).get(id)
	return int(m.get("lvl", 1)) if (m is Dictionary and m.get("active", false)) else 0

static func _lv(v, lvl: int) -> float:
	if v is Array:
		return float(v[clampi(lvl - 1, 0, v.size() - 1)]) if v.size() > 0 else 0.0
	return float(v)

static func p(c: Dictionary, id: String, key: String, dflt := 0.0) -> float:
	## Parameter `key` of mutation `id` for this character: the value of its stage, plus the chosen spec's and the
	## active synergies' additions. `dflt` when the mutation is not active or the key is missing.
	var m = c.get("muts", {}).get(id)
	if not (m is Dictionary) or not m.get("active", false): return dflt
	var md: Dictionary = mdef(id)
	var pr: Dictionary = md.get("params", {})
	var v := _lv(pr[key], int(m.get("lvl", 1))) if pr.has(key) else dflt
	for sp in md.get("specs", []):
		if sp.get("id", "") == m.get("spec", "-") and sp.get("params", {}).has(key): v += float(sp["params"][key])
	for sy in md.get("synergy", []):
		if sy.get("params", {}).has(key) and has(c, String(sy.get("with", ""))): v += float(sy["params"][key])
	return v

static func ability(id: String) -> Dictionary:
	return mdef(id).get("ability", {})

static func _vent(map, id: String) -> bool:
	## Borrowed Voice with the Ventriloquist spec has a second, in-fight use.
	return id == "borrowed_voice" and map != null and map.in_combat and p(G.player, id, "ventriloquist") > 0.0

static func ab_ap(c: Dictionary, id: String, map = null) -> int:
	if _vent(map, id): return 3
	return int(_lv(ability(id).get("ap", 0), int(mstate(c, id).get("lvl", 1))))

static func ab_cd(c: Dictionary, id: String, map = null) -> int:
	if _vent(map, id): return 4
	return int(_lv(ability(id).get("cd", 0), int(mstate(c, id).get("lvl", 1))))

static func ab_range(c: Dictionary, id: String, map = null) -> int:
	if _vent(map, id): return 8
	var r = ability(id).get("range", 0)
	return int(p(c, id, r)) if r is String else int(r)

static func ab_target(map, id: String) -> String:
	if _vent(map, id): return "actor"
	return String(ability(id).get("target", "self"))

static func mods_text(src: Dictionary) -> String:
	## "+25 Physical DR%, Move AP cost +1" for a level, spec or synergy entry.
	var out: Array = []
	var m: Dictionary = src.get("mods", {})
	for k in m:
		var v := float(m[k])
		out.append("%s %s%s" % [UI.mod_name(k), "+" if v >= 0.0 else "", str(snappedf(v, 0.1)).trim_suffix(".0")])
	for f in src.get("flags", []):
		if String(f).begins_with("immune_"): out.append("immune: " + String(DB.statuses.get(String(f).substr(7), {}).get("name", String(f).substr(7))).to_lower())
	return ", ".join(out)

# ================================================================= stability
static func tier(c: Dictionary) -> int:
	## 0 stable, 1 strained, 2 unstable, 3 coming apart.
	if (c.get("muts", {}) as Dictionary).is_empty(): return 0
	var s := Rules.stability(c)
	for i in 3:
		if s >= int(TIER_MIN[i]): return i
	return 3

static func refresh(c: Dictionary) -> void:
	## Keeps the stability status of a character in line with its stability, and its health under the maximum.
	if not c.has("statuses"): return
	var t := tier(c)
	for i in range(1, 4):
		if i == t: c["statuses"][TIER_STATUS[i]] = 99999
		else: c["statuses"].erase(TIER_STATUS[i])
	if int(c.get("hp", 0)) > 0: c["hp"] = mini(int(c["hp"]), Rules.max_hp(c))

static func _clash(c: Dictionary, id: String) -> String:
	## Id of an active mutation that cannot be awake together with `id` ("" = none).
	for o in mdef(id).get("incompatible", []):
		if has(c, String(o)): return String(o)
	for o in c.get("muts", {}):
		if o != id and has(c, o) and (mdef(o).get("incompatible", []) as Array).has(id): return o
	return ""

static func why_not_active(c: Dictionary, id: String) -> String:
	## "" when the dormant mutation can be woken now, otherwise the reason.
	var st := mstate(c, id)
	if st.is_empty(): return "You do not carry that mutation."
	if st.get("active", false): return ""
	var left := int(st.get("lock", 0)) - int(G.state["time"])
	if left > 0: return "Your body refuses it for another %d minutes." % left
	if Rules.active_muts(c) >= Rules.mut_slots(c): return "No free slot (%d of %d in use). Suppress another mutation first." % [Rules.active_muts(c), Rules.mut_slots(c)]
	var o := _clash(c, id)
	if o != "": return "It cannot be awake together with %s." % mdef(o).get("name", o)
	return ""

static func set_active(c: Dictionary, id: String, on: bool, free := false) -> String:
	## Wakes or suppresses a mutation. Returns "" on success, otherwise the reason. Waking takes AWAKEN_MINUTES
	## (unless `free`); neither is possible in a fight.
	var st := mstate(c, id)
	if st.is_empty(): return "You do not carry that mutation."
	if st.get("active", false) == on: return ""
	var mine := is_same(c, G.player)
	if mine and G.mapview != null and is_instance_valid(G.mapview) and G.mapview.in_combat: return "Not in the middle of a fight."
	var nm: String = mdef(id).get("name", id)
	if on:
		var why := why_not_active(c, id)
		if why != "": return why
		st["active"] = true
		if mine:
			G.say("You let %s wake. It takes the better part of an hour." % nm, "mut")
			if not free: G.pass_time(AWAKEN_MINUTES)
	else:
		_asleep(c, id)
		if mine: G.say("You force %s down. It goes quiet." % nm, "mut")
	refresh(c)
	if mine:
		refresh_env(G.mapview if (G.mapview != null and is_instance_valid(G.mapview)) else null)
		G.changed.emit()
	return ""

static func _asleep(c: Dictionary, id: String) -> void:
	var st := mstate(c, id)
	if st.is_empty(): return
	st["active"] = false
	if id == "borrowed_voice" and is_same(c, G.player) and c.has("voice"): voice_end(false)

static func learned(c: Dictionary, id: String) -> void:
	## Called by G.learn_mutation after the state was created.
	refresh(c)
	if is_same(c, G.player): refresh_env(G.mapview if (G.mapview != null and is_instance_valid(G.mapview)) else null)

static func remove(c: Dictionary, id: String) -> bool:
	## Cuts a mutation out for good (clinic). Stage, growth and specialisation are lost.
	if not (c.get("muts", {}) as Dictionary).has(id): return false
	_asleep(c, id)
	c["muts"].erase(id)
	refresh(c)
	if is_same(c, G.player):
		refresh_env(G.mapview if (G.mapview != null and is_instance_valid(G.mapview)) else null)
		G.say("%s is gone. The place where it was aches." % mdef(id).get("name", id), "mut")
		G.changed.emit()
	return true

static func remove_price(c: Dictionary, id: String, mult := 1.0) -> int:
	return maxi(1, int(round((REMOVE_BASE + REMOVE_PER_STAGE * int(mstate(c, id).get("lvl", 1))) * mult)))

# ================================================================= growth
static func xp_next(c: Dictionary, id: String) -> int:
	## Cumulative growth needed for the next stage; 0 at the last stage.
	var lvl := int(mstate(c, id).get("lvl", 1))
	var stages: Array = mdef(id).get("stages", STAGE_XP)
	if lvl - 1 >= stages.size() or lvl >= (mdef(id).get("levels", []) as Array).size(): return 0
	return int(stages[lvl - 1])

static func grow(c: Dictionary, id: String, n: int) -> void:
	var st := mstate(c, id)
	if st.is_empty() or not st.get("active", false) or n <= 0: return
	var need := xp_next(c, id)
	if need <= 0: return
	st["xp"] = int(st.get("xp", 0)) + n
	var mine := is_same(c, G.player)
	var up := false
	while need > 0 and int(st["xp"]) >= need:
		st["lvl"] = int(st.get("lvl", 1)) + 1
		up = true
		if mine:
			var lv: Array = mdef(id).get("levels", [])
			G.say("%s deepens: stage %d. %s" % [mdef(id).get("name", id), int(st["lvl"]), String(lv[int(st["lvl"]) - 1].get("desc", "")) if int(st["lvl"]) <= lv.size() else ""], "mut")
			Audio.sfx("mutate")
			if xp_next(c, id) <= 0:
				G.say("It has gone as far as it can on its own. Decide how it finishes (M).", "mut")
				if not G.flag("mut_slot_mastery"):
					# the first mutation brought to its last stage widens the vessel: one more active slot
					G.state["flags"]["mut_slot_mastery"] = true
					if int(c.get("mut_slots_bonus", 0)) < 2 and Rules.mut_slots(c) < 4: G.mut_slot()
		need = xp_next(c, id)
	if up:
		refresh(c)
		if mine: G.changed.emit()

static func grow_ev(c: Dictionary, id: String, ev: String, n := 1.0) -> void:
	## Growth of one mutation from one of its own events ("use", "special").
	if not is_same(c, G.player): return
	var g: Dictionary = mdef(id).get("grow", {})
	if g.has(ev): grow(c, id, int(round(float(g[ev]) * n)))

static func event(c: Dictionary, ev: String, n := 1.0) -> void:
	## A general event: every active mutation that lists it in "grow" gains growth.
	if not is_same(c, G.player): return
	var muts: Dictionary = c.get("muts", {})
	for id in muts.keys():
		if not muts[id].get("active", false): continue
		var g: Dictionary = mdef(id).get("grow", {})
		if g.has(ev): grow(c, id, int(round(float(g[ev]) * n)))

static func choose_spec(c: Dictionary, id: String, spec: String) -> String:
	## Final specialisation: only at the last stage, only once. Returns "" on success, otherwise the reason.
	var st := mstate(c, id)
	if st.is_empty(): return "You do not carry that mutation."
	if xp_next(c, id) > 0: return "It has to reach its last stage first."
	if String(st.get("spec", "")) != "": return "It has already finished growing."
	for sp in mdef(id).get("specs", []):
		if sp.get("id", "") == spec:
			st["spec"] = spec
			refresh(c)
			if is_same(c, G.player):
				G.say("%s settles into its final shape: %s." % [mdef(id).get("name", id), sp.get("name", spec)], "mut")
				Audio.sfx("mutate")
				G.changed.emit()
			return ""
	return "No such specialisation."

# ================================================================= offers, reactions
static func candidates(c: Dictionary, cat := "", for_rad := false) -> Array:
	var out: Array = []
	for id in DB.mutations:
		var md: Dictionary = DB.mutations[id]
		if (c.get("muts", {}) as Dictionary).has(id): continue
		if cat != "" and String(md.get("cat", "")) != cat: continue
		if for_rad and float(md.get("rad", 1.0)) <= 0.0: continue
		out.append(id)
	return out

static func pick(c: Dictionary, cat := "", for_rad := false) -> String:
	## A mutation the character does not have yet ("" = none left). Radiation uses the "rad" weights; mutations that
	## would clash with an active one are four times less likely.
	var ids := candidates(c, cat, for_rad)
	if ids.is_empty(): return ""
	var total := 0.0
	var ws: Array = []
	for id in ids:
		var w := float(mdef(id).get("rad", 1.0)) if for_rad else 1.0
		if _clash(c, id) != "": w *= 0.25
		ws.append(w)
		total += w
	var r := randf() * total
	for i in ids.size():
		r -= float(ws[i])
		if r <= 0.0: return ids[i]
	return ids[-1]

static func rad_offer(level: int) -> Dictionary:
	## Radiation crossed threshold `level` (1..4, A10). Each threshold speaks at most once a game day and not every
	## time. Returns an offer for the window "mutation_offer" or {}.
	var pc: Dictionary = G.player
	if pc.is_empty(): return {}
	level = clampi(level, 1, 4)
	var key := "mut_rad_day_%d" % level
	if int(G.num(key)) == G.day(): return {}
	G.state["flags"][key] = G.day()
	if roll() >= float(RAD_CHANCE[level - 1]): return {}
	var id := pick(pc, "", true)
	if id == "": return {}
	G.say("The radiation has found something in you that wants to change.", "mut")
	return {"id": id, "source": "radiation"}

static func offer_request(id: String, source := "script", extra := {}) -> bool:
	## Queues an offer for the window "mutation_offer" (always voluntary; the runtime on the HUD opens it as soon as no
	## other window is open and no fight is running). False when there is nothing to offer.
	if not DB.mutations.has(id) or G.knows_mut(id): return false
	var arg := {"id": id, "source": source}
	arg.merge(extra)
	G.request.emit("mutation_offer_q", arg)
	return true

static func mutagen(cat := "", refund := "") -> void:
	## A mutagen was taken: offers a random mutation of the category ('' = any). `refund` is the item id that comes
	## back when the offer is refused or nothing is left to offer.
	var pc: Dictionary = G.player
	var id := pick(pc, cat)
	if id == "":
		G.say("The mutagen finds nothing in you that it has not already tried. You keep it down, and nothing happens.", "dim")
		if refund != "" and DB.items.has(refund): G.add_item(pc, G.make_item(refund, 1))
		return
	G.say("The mutagen goes to work. Something in you asks a question.", "mut")
	offer_request(id, "mutagen", {"refund": refund})

static func grow_by(id: String, n: int) -> void:
	## Script effect mut_grow(id, n): growth for one mutation, or for every active one when id is ''.
	var pc: Dictionary = G.player
	if id != "":
		grow(pc, id, n)
		return
	for m in (pc.get("muts", {}) as Dictionary).keys(): grow(pc, m, n)

static func visible_weight(c: Dictionary) -> int:
	var w := 0
	for id in c.get("muts", {}):
		if has(c, id) and mdef(id).get("visible", false): w += int(mdef(id).get("vis", 1))
	return w

static func reaction(faction: String) -> int:
	## How the people of a faction react to what they can see of the player: mut_attitude (-2..2) x visible weight
	## (at most 3) x 5, so -30 .. +30. 0 when nothing shows. Unknown factions and plain folk distrust it (-1).
	var w := mini(3, visible_weight(G.player))
	if w <= 0: return 0
	return int(DB.factions.get(faction, {}).get("mut_attitude", -1)) * w * 5

static func notice_text(faction: String) -> String:
	## A09: what the people of a faction do when they see the player's most visible mutation (data key "notice":
	## {fear, awe}). "" when nothing shows or nobody there has an opinion.
	var r := reaction(faction)
	if r == 0: return ""
	var best := ""; var bw := 0
	for id in G.player.get("muts", {}):
		var md: Dictionary = mdef(id)
		if not has(G.player, id) or not md.get("visible", false) or not (md.get("notice") is Dictionary): continue
		if int(md.get("vis", 1)) > bw:
			bw = int(md.get("vis", 1)); best = id
	return String(mdef(best)["notice"].get("awe" if r > 0 else "fear", "")) if best != "" else ""

static func look_text(c: Dictionary) -> String:
	var out: Array = []
	for id in c.get("muts", {}):
		if has(c, id) and mdef(id).get("visible", false): out.append(String(mdef(id).get("look", mdef(id).get("name", id))))
	return " ".join(out)

static func trap_damage(c: Dictionary, n: int) -> int:
	## Damage of a metal trap (mine, snare, spring blade) against this character: Magnetic Grip makes it worse.
	return int(round(n * (1.0 + Rules.mod(c, "trap_dmg_pct") / 100.0)))

# ================================================================= environment
static func sunlight(map, c: Dictionary) -> float:
	## 0..1: how much the sun feeds Sunskin here and now.
	if map == null or not is_instance_valid(map): return 0.0
	var dim := p(c, "sunskin", "dim_light") > 0.0
	var inside: bool = not map.def.get("outdoor", true) or (is_same(c, G.player) and map.in_zone_indoor())
	if inside: return 0.5 if dim else 0.0
	var dl: float = map.daylight()
	if dl < 0.5: return 0.0
	var wf: float = {"clear": 1.0, "overcast": 0.6, "radstorm": 0.0}.get(String(map.weather), 0.3)
	if dim: wf = maxf(wf, 0.6)
	return dl * wf

static func smoke_at(map) -> bool:
	## Ash fall, storm, fire: the Scent Reader smells nothing else.
	var pc: Dictionary = G.player
	if pc.get("statuses", {}).has("burning"): return true
	if map == null or not is_instance_valid(map) or map.player == null: return false
	if map.def.get("smoke", false): return true
	if map.def.get("outdoor", true) and ["ash", "radstorm", "sandstorm"].has(String(map.weather)) and not map.in_zone_indoor(): return true
	var ph: Vector2i = map.player.hex
	for pid in map.props:
		var pr: Dictionary = map.props[pid]
		var nm := String(pr["def"].get("prop", ""))
		var fire := false
		for wd in FIRE_WORDS:
			if nm.find(wd) >= 0: fire = true
		if not fire: continue
		for t in pr["tiles"]:
			if absi(t.x - ph.x) <= 2 and absi(t.y - ph.y) <= 2: return true
	return false

static func _water(map, t: Vector2i) -> bool:
	return map.is_water(t)

static func dry_heat(map) -> bool:
	## Clear sky around midday, outdoors, no water within three tiles: bad for gills.
	if map == null or not is_instance_valid(map) or map.player == null: return false
	if not map.def.get("outdoor", true) or String(map.weather) != "clear" or map.in_zone_indoor(): return false
	var hr := G.hour()
	if hr < 10 or hr >= 17 or map.daylight() < 0.8: return false
	var ph: Vector2i = map.player.hex
	for dy in range(-3, 4):
		for dx in range(-3, 4):
			if _water(map, ph + Vector2i(dx, dy)): return false
	return true

static func _set_status(c: Dictionary, id: String, on: bool) -> void:
	if on: c["statuses"][id] = 99999
	else: c["statuses"].erase(id)

static func refresh_env(map) -> void:
	## Statuses that depend on where the player stands: Nose-blind (Scent Reader), Dry gills (Gill Lungs).
	var pc: Dictionary = G.player
	if pc.is_empty() or not pc.has("statuses"): return
	_set_status(pc, "scent_swamped", has(pc, "scent_reader") and smoke_at(map))
	var dry := false
	if has(pc, "gill_lungs") and dry_heat(map):
		dry = not (p(pc, "gill_lungs", "dry_immune") > 0.0 and float(pc.get("thirst", 0.0)) < 50.0)
	_set_status(pc, "gills_dry", dry)

# ================================================================= combat hooks (called by scripts/world/combat.gd)
static func combat_start(combat) -> void:
	var pc: Dictionary = G.player
	if pc.is_empty(): return
	pc.erase("mut_pounce")
	_release_allies(combat.map)
	if has(pc, "future_twitch"):
		var st := mstate(pc, "future_twitch")
		st["dodges"] = int(p(pc, "future_twitch", "dodges", 1.0))
		for k in ["foreseen", "riposte", "dodge_att"]: st.erase(k)
		for a in combat.order:
			if combat._gone(a) or a.dead or not a.hostile_now: continue
			G.say("Future Twitch: %s" % intent_text(combat, a), "mut")
			a.float_text("...", MINT)
			break

static func intent_text(combat, a) -> String:
	## What an enemy is about to do, as far as the player's half second of foresight can tell.
	var pl = combat.map.player
	var w := Rules.weapon(a.c)
	var nm: String = a.c.get("name", "Something")
	var d := MapView.hex_dist(a.hex, pl.hex)
	if a.c.get("ai", "") == "civilian" or a.c.get("ai_state", "") == "flee": return "%s is about to run." % nm
	if combat.can_attack(a, pl) == "":
		var ch := Rules.hit_chance(a.c, pl.c, d, "torso", combat.shot_ctx(a, pl, w))
		return "%s is about to %s you with %s (%d%% to hit)." % [nm, "strike at" if w.get("melee", false) else "fire at", String(w.get("name", "something")).to_lower(), ch]
	if w.get("melee", false): return "%s is going to close in on you (%d hexes away)." % [nm, d]
	return "%s is going to move for a line of fire." % nm

static func turn_start(combat, a) -> void:
	## Start of an actor's turn, after its action points were set.
	var c: Dictionary = a.c
	var map = combat.map
	var pl = map.player
	var pc: Dictionary = G.player
	if not (c.get("muts", {}) as Dictionary).is_empty():
		var mx := Rules.max_hp(c)
		if has(c, "rapid_knit") and int(c["hp"]) < mx:
			var pct := p(c, "rapid_knit", "knit_pct", 5.0)
			if p(c, "rapid_knit", "surge") > 0.0 and float(c["hp"]) < mx * 0.25: pct *= 2.0
			c["hp"] = mini(mx, int(c["hp"]) + maxi(1, int(mx * pct / 100.0)))
			if a == pl: grow_ev(pc, "rapid_knit", "special")
		if has(c, "sunskin") and int(c["hp"]) < mx:
			var sun := sunlight(map, c)
			if sun > 0.0:
				c["hp"] = mini(mx, int(c["hp"]) + maxi(1, int(mx * p(c, "sunskin", "sun_turn_pct", 3.0) * sun / 100.0)))
				if a == pl: grow_ev(pc, "sunskin", "special")
		a.refresh_bar()
	if a == pl:
		_player_turn(combat)
	elif a.hostile_now and not pc.is_empty():
		var dz := int(p(pc, "static_veil", "dead_zone"))
		if dz > 0 and Rules.has_tag(c, "machine") and MapView.hex_dist(a.hex, pl.hex) <= dz:
			c["ap"] = maxi(0, int(c.get("ap", 0)) - 2)
			a.float_text("Static", MINT)
			grow_ev(pc, "static_veil", "special")

static func _player_turn(combat) -> void:
	var pc: Dictionary = G.player
	var muts: Dictionary = pc.get("muts", {})
	if muts.is_empty(): return
	var map = combat.map
	for id in muts:
		if int(muts[id].get("cd", 0)) > 0: muts[id]["cd"] = int(muts[id]["cd"]) - 1
	pc.erase("mut_pounce")
	event(pc, "turn")
	if map.darkness() > 10: event(pc, "turn_dark")
	if pc["statuses"].has("poisoned"): grow_ev(pc, "filter_blood", "special")
	refresh_env(map)
	refresh(pc)
	var t := tier(pc)
	if int(SPASM_CHANCE[t]) > 0 and roll() < float(SPASM_CHANCE[t]):
		var lose := 2 if t == 2 else maxi(2, int(pc.get("ap", 0)) / 2)
		pc["ap"] = maxi(1, int(pc.get("ap", 0)) - lose)
		G.say("A spasm runs through you: your mutations are fighting each other. You lose %d action points." % lose, "bad")
		map.player.float_text("Spasm", Color("ff6a55"))

static func hit_mod(combat, att, tgt, ch: int, _w: Dictionary, shot := 0) -> int:
	## To-hit chance of one shot after the rules had their say. 0 = the shot cannot hit (foreseen).
	var pc: Dictionary = G.player
	if pc.is_empty() or (pc.get("muts", {}) as Dictionary).is_empty(): return ch
	var pl = combat.map.player
	if tgt == pl:
		if has(pc, "future_twitch"):
			var st := mstate(pc, "future_twitch")
			var aid: int = att.get_instance_id()
			var dodge := false
			if shot > 0:
				dodge = int(st.get("dodge_att", 0)) == aid
			else:
				st.erase("dodge_att")
				if att.id != "" and String(st.get("foreseen", "")) == att.id:
					st.erase("foreseen")
					dodge = true
				elif int(st.get("dodges", 0)) > 0:
					st["dodges"] = int(st["dodges"]) - 1
					dodge = true
				if dodge:
					st["dodge_att"] = aid
					G.say("You saw it coming: %s strikes at where you no longer are." % att.c.get("name", "it"), "mut")
					pl.float_text("Foreseen", MINT)
					grow_ev(pc, "future_twitch", "special")
					if p(pc, "future_twitch", "riposte") > 0.0: st["riposte"] = att.id
			if dodge: return 0
		if has(pc, "static_veil") and Rules.has_tag(att.c, "machine"):
			ch -= int(p(pc, "static_veil", "machine_aim", 10.0))
			if shot == 0: grow_ev(pc, "static_veil", "special")
	elif att == pl:
		var st2 := mstate(pc, "future_twitch")
		if not st2.is_empty() and tgt.id != "" and String(st2.get("riposte", "")) == tgt.id:
			ch += int(p(pc, "future_twitch", "riposte"))
			st2.erase("riposte")
	elif att.c.get("companion", false) and has(pc, "static_veil") and Rules.has_tag(att.c, "machine"):
		ch -= int(p(pc, "static_veil", "ally_aim", 10.0))
	return clampi(ch, 5, 95)

static func on_damage(combat, att, tgt, dmg: int, res: Dictionary, w: Dictionary) -> int:
	## Final damage of a hit before it is taken off the target's health.
	var pc: Dictionary = G.player
	var tc: Dictionary = tgt.c
	var pl = combat.map.player
	var dtype: String = res.get("dtype", "normal")
	var melee: bool = w.get("melee", false)
	# --- the player strikes
	if att != null and att == pl and tgt != pl and not pc.is_empty():
		if not (pc.get("muts", {}) as Dictionary).is_empty():
			if has(pc, "scent_reader") and not pc["statuses"].has("scent_swamped") and (tc.get("statuses", {}).has("bleeding") or float(tc.get("hp", 0)) < Rules.max_hp(tc) * 0.5):
				dmg = int(round(dmg * (1.0 + p(pc, "scent_reader", "wounded_dmg_pct", 15.0) / 100.0)))
				grow_ev(pc, "scent_reader", "special")
			if melee and pc.get("mut_pounce", false):
				pc.erase("mut_pounce")
				dmg = int(round(dmg * (1.0 + p(pc, "tendon_coil", "pounce_pct") / 100.0)))
				tgt.float_text("Pounce", MINT)
			if pc.get("mut_capacitor", false):
				pc.erase("mut_capacitor")
				dmg = int(round(dmg * (1.0 + p(pc, "living_battery", "capacitor", 30.0) / 100.0)))
			event(pc, "hit_dealt")
			if melee: event(pc, "hit_dealt_melee")
		var v = pc.get("voice")
		if v is Dictionary and String(tc.get("team", "")) == String(v.get("team", "-")): voice_end(true)
	# --- whoever is hit
	if not (tc.get("muts", {}) as Dictionary).is_empty():
		if dtype == "cold" and p(tc, "cold_heart", "cold_immune") > 0.0 and dmg > 0:
			dmg = 0
			if tgt == pl:
				G.say("The cold finds nothing in you to take.", "mut")
				grow_ev(pc, "cold_heart", "special")
		if has(tc, "scar_memory") and dmg > 0:
			var st := mstate(tc, "scar_memory")
			var mem: Array = st.get("scars", [])
			if mem.has(dtype):
				dmg = maxi(1, int(round(dmg * (1.0 - p(tc, "scar_memory", "adapt_pct", 30.0) / 100.0))))
				if tgt == pl: grow_ev(pc, "scar_memory", "special")
			else:
				dmg = int(round(dmg * (1.0 + maxf(0.0, p(tc, "scar_memory", "other_pct", 12.0)) / 100.0)))
			mem.erase(dtype)
			mem.push_front(dtype)
			while mem.size() > maxi(1, int(p(tc, "scar_memory", "memory", 1.0))): mem.pop_back()
			st["scars"] = mem
		if tgt == pl:
			event(pc, "hit_taken")
			event(pc, "hit_taken_" + dtype)
			var back := p(pc, "shared_pain", "return_pct")
			if back > 0.0 and dmg >= 10:
				var near = null
				for o in combat.map.actors:
					if o.dead or o == pl or not o.c.get("companion", false): continue
					if near == null or MapView.hex_dist(o.hex, pl.hex) < MapView.hex_dist(near.hex, pl.hex): near = o
				var pass_on := int(dmg * back / 100.0)
				if near != null and pass_on > 0:
					dmg -= pass_on
					combat._raw_damage(near, pass_on, "Shared Pain", att)
			if melee and att != null and att != pl and not att.dead and p(pc, "bone_bloom", "thorns") > 0.0:
				combat._raw_damage(att, randi_range(2, 4), "bone spurs", pl)
	# --- Shared Pain: part of a companion's damage arrives in the player, past any armour
	if tc.get("companion", false) and tgt != pl and not pc.is_empty() and not pl.dead and has(pc, "shared_pain") and dmg > 0:
		var take := int(dmg * p(pc, "shared_pain", "share_pct", 30.0) / 100.0)
		if take > 0:
			dmg -= take
			combat._raw_damage(pl, maxi(1, int(round(take * (1.0 - p(pc, "shared_pain", "share_cut") / 100.0)))), "Shared Pain", att)
			grow_ev(pc, "shared_pain", "special")
	return maxi(0, dmg)

static func block_status(combat, tgt, st: String) -> bool:
	## Bone Bloom: a crippling injury does not take (a limited number of times per rest).
	if st != "crippled_leg" and st != "crippled_arm": return false
	var tc: Dictionary = tgt.c
	if not has(tc, "bone_bloom"): return false
	var ms := mstate(tc, "bone_bloom")
	if int(ms.get("used", 0)) >= maxi(1, int(p(tc, "bone_bloom", "charges", 1.0))): return false
	ms["used"] = int(ms.get("used", 0)) + 1
	tgt.float_text("Bone Bloom", MINT)
	if tgt == combat.map.player:
		G.state["flags"]["bone_bloom_used"] = true
		G.say("Bone Bloom knits the limb back together.", "mut")
		grow_ev(tc, "bone_bloom", "special")
	return true

static func cheat_death(combat, tgt) -> bool:
	## Spare Heart: a lethal hit leaves the character standing (once per rest, or as often as "charges" says).
	var tc: Dictionary = tgt.c
	if not has(tc, "spare_heart"): return false
	var ms := mstate(tc, "spare_heart")
	var charges := maxi(1, int(p(tc, "spare_heart", "charges", 1.0)))
	if int(ms.get("used", 0)) >= charges: return false
	ms["used"] = int(ms.get("used", 0)) + 1
	tc["hp"] = maxi(1, int(Rules.max_hp(tc) * p(tc, "spare_heart", "revive_pct", 20.0) / 100.0))
	if p(tc, "spare_heart", "purge") > 0.0:
		for s in ["bleeding", "poisoned"]: tc["statuses"].erase(s)
	tgt.float_text("Spare Heart", MINT)
	tgt.refresh_bar()
	if tgt == combat.map.player:
		if int(ms["used"]) >= charges: G.state["flags"]["spare_heart_used"] = true
		G.say("Your first heart stops. The second one takes over.", "mut")
		grow_ev(tc, "spare_heart", "special")
	else:
		G.say("%s should be dead. Something in its chest disagrees." % tc.get("name", "It"), "bad")
	return true

static func on_rest() -> void:
	## Called by G.pass_time when the player rests or sleeps.
	var pc: Dictionary = G.player
	if pc.is_empty(): return
	G.state["flags"]["spare_heart_used"] = false
	G.state["flags"]["bone_bloom_used"] = false
	var muts: Dictionary = pc.get("muts", {})
	if muts.has("spare_heart"): muts["spare_heart"].erase("used")
	if muts.has("bone_bloom"):
		muts["bone_bloom"].erase("used")
		if has(pc, "bone_bloom"):
			for s in pc["statuses"].keys():
				if String(s).begins_with("crippled") or String(s).begins_with("fracture") or String(s).begins_with("broken"):
					pc["statuses"].erase(s)
					G.say("Bone Bloom has mended the injury while you rested (%s)." % String(DB.statuses.get(s, {}).get("name", s)).to_lower(), "mut")
					grow_ev(pc, "bone_bloom", "special")
					break
	event(pc, "rest")

static func _release_allies(map) -> void:
	## Creatures that fought for the player through Choir Link (Shepherd) go their own way again.
	if map == null or not is_instance_valid(map): return
	for a in map.actors:
		if a.c.get("choir_ally", false):
			a.c.erase("choir_ally")
			a.c["team"] = "calmed"
			a.hostile_now = false

# ================================================================= time (called by the instance on G.time_passed)
static func tick(minutes: int) -> void:
	var pc: Dictionary = G.player
	if pc.is_empty() or minutes <= 0 or not pc.has("statuses"): return
	var muts: Dictionary = pc.get("muts", {})
	var map = G.mapview if (G.mapview != null and is_instance_valid(G.mapview)) else null
	if map != null and map.in_combat: return
	if muts.is_empty():
		if pc.has("voice"): voice_end(false)
		return
	for id in muts:
		if int(muts[id].get("cd", 0)) > 0: muts[id]["cd"] = maxi(0, int(muts[id]["cd"]) - minutes)
	pc["mut_clock"] = int(pc.get("mut_clock", 0)) + minutes
	var hours := mini(8, int(pc["mut_clock"]) / 60)
	if hours > 0:
		pc["mut_clock"] = int(pc["mut_clock"]) % 60
		event(pc, "hour", hours)
		if map != null:
			if map.darkness() > 10: event(pc, "hour_dark", hours)
			if map.def.get("outdoor", true) and map.daylight() < 0.2: event(pc, "hour_night", hours)
			if sunlight(map, pc) >= 0.5: event(pc, "hour_sun", hours)
	if has(pc, "sunskin") and int(pc.get("hp", 0)) > 0 and int(pc["hp"]) < Rules.max_hp(pc):
		var sun := sunlight(map, pc)
		if sun > 0.0:
			var st: Dictionary = muts["sunskin"]
			var acc := float(st.get("acc", 0.0)) + p(pc, "sunskin", "sun_hour", 5.0) * sun * mini(minutes, 600) / 60.0
			var h := int(acc)
			st["acc"] = acc - h
			if h > 0:
				pc["hp"] = mini(Rules.max_hp(pc), int(pc["hp"]) + h)
				grow_ev(pc, "sunskin", "special", ceilf(h / 3.0))
	refresh_env(map)
	var t := tier(pc)
	if int(EPISODE_MINUTES[t]) > 0:
		pc["mut_strain"] = int(pc.get("mut_strain", 0)) + minutes
		var n := 0
		while int(pc["mut_strain"]) >= int(EPISODE_MINUTES[t]) and n < 2:
			pc["mut_strain"] = int(pc["mut_strain"]) - int(EPISODE_MINUTES[t])
			n += 1
			episode(pc, t)
			t = tier(pc)
			if int(EPISODE_MINUTES[t]) <= 0: break
		if n >= 2: pc["mut_strain"] = 0
	else:
		pc.erase("mut_strain")
	voice_tick(minutes)
	refresh(pc)

static func episode(pc: Dictionary, t: int, kind := -1) -> void:
	## A breakdown of an unstable body: a wound from inside, a mutation that shuts down, or a wave of sickness.
	if int(pc.get("hp", 0)) <= 0: return
	if kind < 0: kind = randi() % 3
	Audio.sfx("mutate")
	match kind:
		0:
			var lose := maxi(1, int(Rules.max_hp(pc) * (0.05 if t <= 2 else 0.09)))
			lose = mini(lose, int(pc["hp"]) - 1)
			if lose > 0: pc["hp"] = int(pc["hp"]) - lose
			G.say("Something inside you tears and sets itself again. You lose %d health." % maxi(0, lose), "bad")
		1:
			var act: Array = []
			for id in pc.get("muts", {}):
				if has(pc, id): act.append(id)
			if act.is_empty(): return
			var id2: String = act[randi() % act.size()]
			_asleep(pc, id2)
			pc["muts"][id2]["lock"] = int(G.state["time"]) + 120
			G.say("Your body shuts %s down to save the rest. It will not wake for two hours." % mdef(id2).get("name", id2), "bad")
		_:
			G.status_add(pc, "nauseous", 45)
			pc["fatigue"] = minf(100.0, float(pc.get("fatigue", 0.0)) + 10.0)
			G.say("A wave of sickness: your cells are taking a vote.", "bad")
	refresh(pc)
	G.changed.emit()

# ================================================================= Borrowed Voice
static func _is_person(c: Dictionary) -> bool:
	var tags: Array = c.get("tags", [])
	return (tags.has("human") or tags.is_empty()) and not Rules.has_tag(c, "machine")

static func _faction(c: Dictionary) -> String:
	## The faction a character answers to (own key, template, team, the team's home location); "" = nobody.
	for cand in [c.get("faction", ""), DB.actors.get(String(c.get("tpl", "")), {}).get("faction", ""), c.get("team", "")]:
		if cand is String and cand != "" and DB.factions.has(cand): return cand
	var lf = DB.locations.get(String(c.get("team", "")), {}).get("faction", "")
	return lf if (lf is String and DB.factions.has(lf)) else ""

static func voice_record(c: Dictionary) -> void:
	## Remembers the voice of somebody the player talks to (the last VOICE_MAX people).
	var pc: Dictionary = G.player
	if pc.is_empty() or not _is_person(c) or String(c.get("team", "")) == "player" or c.get("companion", false): return
	var key := String(c.get("id", ""))
	if key == "" or key == "player": return
	var voices: Array = pc.get("voices", [])
	for v in voices.duplicate():
		if v is Dictionary and String(v.get("id", "")) == key: voices.erase(v)
	voices.push_front({"id": key, "name": String(c.get("name", "Somebody")), "team": String(c.get("team", "neutral")), "faction": _faction(c)})
	while voices.size() > VOICE_MAX: voices.pop_back()
	pc["voices"] = voices

static func voice_now() -> Dictionary:
	var v = G.player.get("voice")
	return v if v is Dictionary else {}

static func voice_why(key: String) -> String:
	## "" when the voice of actor `key` can be put on now, otherwise the reason.
	var pc: Dictionary = G.player
	if not has(pc, "borrowed_voice"): return "Borrowed Voice is dormant."
	if G.mapview != null and is_instance_valid(G.mapview) and G.mapview.in_combat: return "Not in the middle of a fight."
	if pc.has("voice"): return "You are already wearing a voice."
	var known := false
	for v in pc.get("voices", []):
		if v is Dictionary and String(v.get("id", "")) == key:
			if G.flag("voice_burned_" + String(v.get("team", ""))): return "Their people have heard that trick. It will not work on them again."
			known = true
	if not known: return "You have never heard that voice."
	var cd := int(mstate(pc, "borrowed_voice").get("cd", 0))
	if cd > 0: return "Your throat is raw. Another %d minutes." % cd
	return ""

static func voice_wear(key: String) -> bool:
	var pc: Dictionary = G.player
	var why := voice_why(key)
	if why != "":
		G.say(why, "bad")
		return false
	var v: Dictionary = {}
	for x in pc.get("voices", []):
		if x is Dictionary and String(x.get("id", "")) == key: v = x
	var team := String(v.get("team", ""))
	var rec := {"id": key, "name": String(v.get("name", "")), "team": team, "faction": String(v.get("faction", "")), "had": G.state["hostile"].has(team), "was": bool(G.state["hostile"].get(team, false)), "t10": 0, "near": 0, "pacified": false}
	if not DEAF_TEAMS.has(team) and G.hostile_to_player(team):
		rec["pacified"] = true
		G.set_hostile(team, false)
	pc["voice"] = rec
	pc["statuses"]["borrowed_voice"] = maxi(1, int(p(pc, "borrowed_voice", "voice_minutes", 30.0)))
	G.say("You clear your throat, and it is %s who speaks." % rec["name"], "mut")
	if rec["pacified"]: G.say("As long as nobody looks too closely, their people will take you for one of their own.", "mut")
	grow_ev(pc, "borrowed_voice", "use")
	G.changed.emit()
	return true

static func voice_end(discovered: bool) -> void:
	var pc: Dictionary = G.player
	var v = pc.get("voice")
	if not (v is Dictionary): return
	pc.erase("voice")
	pc["statuses"].erase("borrowed_voice")
	var team := String(v.get("team", ""))
	if v.get("pacified", false):
		if discovered or v.get("had", false):
			G.set_hostile(team, true if discovered else bool(v.get("was", false)))
		else:
			G.state["hostile"].erase(team)
			if G.mapview != null and is_instance_valid(G.mapview): G.mapview.refresh_hostility()
	var ms := mstate(pc, "borrowed_voice")
	if not ms.is_empty(): ms["cd"] = int(_lv(mdef("borrowed_voice").get("params", {}).get("voice_cd", 120), 1))
	if discovered:
		G.say("%s's voice, out of your mouth. They have noticed, and they will not forget it." % v.get("name", "Somebody"), "bad")
		var fac := String(v.get("faction", ""))
		if fac == "" and DB.factions.has(team): fac = team
		if fac != "": G.rep_add(fac, int(_lv(mdef("borrowed_voice").get("params", {}).get("voice_rep", -30), int(ms.get("lvl", 1)))))
		else: G.karma_add(-3)
		if team != "": G.state["flags"]["voice_burned_" + team] = true
	else:
		G.say("The borrowed voice wears off.", "dim")
	G.changed.emit()

static func voice_tick(minutes: int) -> void:
	var pc: Dictionary = G.player
	var v = pc.get("voice")
	if not (v is Dictionary): return
	if not pc["statuses"].has("borrowed_voice") or not has(pc, "borrowed_voice"):
		voice_end(false)
		return
	v["t10"] = int(v.get("t10", 0)) + minutes
	while int(v["t10"]) >= 10:
		v["t10"] = int(v["t10"]) - 10
		grow_ev(pc, "borrowed_voice", "special")
	var map = G.mapview
	if map == null or not is_instance_valid(map) or map.player == null: return
	var team := String(v.get("team", ""))
	var witnesses := 0
	for a in map.actors:
		if a == map.player or a.dead or a.c.get("unconscious", false): continue
		var d := MapView.hex_dist(a.hex, map.player.hex)
		if a.id == String(v.get("id", "")) and d <= 10 and map.los(a.hex, map.player.hex):
			G.say("%s hears their own voice answer from across the room." % a.c.get("name", "Somebody"), "bad")
			voice_end(true)
			return
		if String(a.c.get("team", "")) == team and d <= 6 and _is_person(a.c) and map.los(a.hex, map.player.hex): witnesses += 1
	if witnesses <= 0:
		v["near"] = 0
		return
	v["near"] = int(v.get("near", 0)) + minutes
	var risk := p(pc, "borrowed_voice", "voice_risk", 10.0) * maxf(0.1, p(pc, "borrowed_voice", "voice_risk_mult", 1.0))
	risk = maxf(1.0, risk - (Rules.attr(pc, "CHA") + Rules.attr(pc, "WIL") - 10) * 0.5)
	var checks := 0
	while int(v["near"]) >= 5 and checks < 4:
		v["near"] = int(v["near"]) - 5
		checks += 1
		if roll() < risk:
			voice_end(true)
			return

# ================================================================= abilities
static func _reach(map, hx: Vector2i, rng: int) -> String:
	if MapView.hex_dist(map.player.hex, hx) > rng: return "Out of reach (%d hexes at most)." % rng
	if not map.los(map.player.hex, hx): return "Something is in the way."
	return ""

static func _prop_reach(map, pr: Dictionary, rng: int) -> String:
	var why := "Out of reach (%d hexes at most)." % rng
	for t in pr["tiles"]:
		var w := _reach(map, t, rng)
		if w == "": return ""
		why = w
	return why

static func _choir_ok(c: Dictionary) -> bool:
	var tags: Array = c.get("tags", [])
	if Rules.has_tag(c, "machine") or tags.has("human") or tags.has("brute"): return false
	return tags.has("animal") or tags.has("beast") or tags.has("mutant")

static func _metal(inst) -> bool:
	return inst is Dictionary and DB.item(inst.get("id", "")).get("weapon", {}).get("metal", true)

static func is_foul(id: String, u: Dictionary) -> bool:
	## A drink that carries dirt, disease or radiation. `id`: the item, `u`: its "use".
	return float(u.get("water", 0)) > 0.0 and (float(u.get("rad", 0)) > 0.0 or ["water_dirty", "water_irradiated", "rainwater"].has(id))

static func drink_use(c: Dictionary, id: String, u: Dictionary, drunk := false) -> Dictionary:
	## Called by G.use_item: what a drink does to somebody with an awake Sump Gut. Foul water loses its illness and its
	## radiation, clean drinks quench less. Returns `u` itself when nothing changes, otherwise a changed copy.
	## `drunk`: it is really being drunk, so it feeds the mutation (the world map only asks what would be best).
	if float(u.get("water", 0)) <= 0.0 or not has(c, "sump_gut") or String(DB.item(id).get("type", "")) != "drink": return u
	var out := u.duplicate(true)
	if not is_foul(id, u):
		out["water"] = float(u["water"]) * maxf(0.0, 1.0 - p(c, "sump_gut", "clean_less_pct") / 100.0)
		return out
	out["sick"] = []                                              # nothing to catch (Survival.used)
	var rad := float(u.get("rad", 0))
	var left := rad * (1.0 - p(c, "sump_gut", "glow_rad_pct") / 100.0) if rad >= 20.0 else 0.0      # dirty water is clean to it, glowing water only later
	if left > 0.0: out["rad"] = left
	else: out.erase("rad")
	out["water"] = float(u["water"]) * (1.0 + p(c, "sump_gut", "foul_more_pct") / 100.0)
	var heal := p(c, "sump_gut", "foul_heal")
	if heal > 0.0: out["heal"] = float(u.get("heal", 0)) + heal
	var food := p(c, "sump_gut", "foul_food")
	if food > 0.0: out["food"] = float(u.get("food", 0)) + food
	if drunk and float(c.get("thirst", 0.0)) >= 10.0: grow_ev(c, "sump_gut", "special")      # water for its own sake teaches it nothing
	return out

static func at_water(map) -> bool:
	for n in MapView.neighbors(map.player.hex):
		if _water(map, n): return true
	return false

static func _do_drink(_map) -> void:
	## Sump Gut at the water's edge: as good as bottles of dirty water until the thirst is gone.
	var pc: Dictionary = G.player
	var u := drink_use(pc, "water_dirty", DB.item("water_dirty").get("use", {}))
	pc["thirst"] = 0.0
	if u.has("food"): pc["hunger"] = maxf(0.0, float(pc.get("hunger", 0.0)) - float(u["food"]))
	if u.has("heal"): pc["hp"] = mini(Rules.max_hp(pc), int(pc["hp"]) + int(u["heal"]))
	Audio.sfx("drink")
	G.say("You kneel and drink until you are full. It tastes of leaves and old iron, and it does you good.", "mut")
	G.pass_time(2)

static func dive_targets(map) -> Dictionary:
	## Shore hexes the player can reach under water from here: hex -> hexes of water swum.
	var out := {}
	var pc: Dictionary = G.player
	var pl: Vector2i = map.player.hex
	var rng := int(p(pc, "gill_lungs", "dive_range", 6.0))
	var dist := {}
	var q: Array = []
	for n in MapView.neighbors(pl):
		if _water(map, n):
			dist[n] = 1
			q.append(n)
	while q.size() > 0:
		var cur: Vector2i = q.pop_front()
		var d: int = dist[cur]
		for n in MapView.neighbors(cur):
			if _water(map, n):
				if not dist.has(n) and d + 1 <= rng:
					dist[n] = d + 1
					q.append(n)
			elif map.inside(n) and not map.is_blocked(n) and not map.occ.has(n) and MapView.hex_dist(n, pl) > 1:
				if not out.has(n) or int(out[n]) > d: out[n] = d
	return out

static func battery_plan(map) -> Dictionary:
	## What Living Battery would charge right now: {kind: "device"|"weapon"|"cell", cost (health), ...} or {why}.
	var pc: Dictionary = G.player
	var mult := maxf(0.2, p(pc, "living_battery", "cost_mult", 1.0))
	for pid in map.props:
		var pr: Dictionary = map.props[pid]
		var pd: Dictionary = pr["def"]
		if not pd.has("power") or String(pd.get("state", "")) == "powered": continue
		for t in pr["tiles"]:
			if MapView.hex_dist(t, map.player.hex) <= 1:
				return {"kind": "device", "prop": pr, "cost": int(ceil(p(pc, "living_battery", "device_hp", 10.0) * mult))}
	var inst = Rules.weapon_inst(pc)
	if inst != null:
		var w := Rules.weapon_of(inst)
		if int(w["mag"]) > 0 and String(w["ammo"]) != "" and (String(w["ammo"]) == "ammo_cell" or String(w["skill"]) == "energy"):
			var miss := int(w["mag"]) - int(inst.get("ammo", 0))
			if miss > 0:
				return {"kind": "weapon", "inst": inst, "rounds": miss, "cost": maxi(2, int(ceil(miss * p(pc, "living_battery", "hp_per_round", 0.5) * mult)))}
	if G.count_item(pc, "power_cell_dead") > 0 and DB.items.has("power_cell"):
		return {"kind": "cell", "cost": int(ceil(p(pc, "living_battery", "cell_hp", 8.0) * mult))}
	return {"why": "Nothing here needs current: no dead device beside you, no energy weapon to fill, no spent power cell."}

static func ability_why(map, id: String, target = null, check_target := true) -> String:
	## "" when the ability can be used now (on `target`, if check_target), otherwise the reason for the player.
	var pc: Dictionary = G.player
	var ab := ability(id)
	if ab.is_empty(): return "That mutation has nothing to trigger."
	if not has(pc, id): return "%s is dormant." % mdef(id).get("name", id)
	if map == null or not is_instance_valid(map) or map.player == null or map.player.dead: return "Not now."
	var comb: bool = map.in_combat
	var mode := String(ab.get("combat", "any"))
	if _vent(map, id): mode = "any"
	if mode == "only" and not comb: return "%s only works in a fight." % ab.get("name", "It")
	if mode == "never" and comb: return "Not in the middle of a fight."
	var cd := int(mstate(pc, id).get("cd", 0))
	if cd > 0: return "%s is not ready: %d %s." % [ab.get("name", "It"), cd, "rounds" if comb else "minutes"]
	if comb:
		if not map.combat.player_turn or map.combat.busy: return "Wait for your turn."
		var ap := ab_ap(pc, id, map)
		if int(pc.get("ap", 0)) < ap: return "Not enough action points (%d needed)." % ap
	if not check_target: return ""
	return _target_why(map, id, target)

static func _target_why(map, id: String, target) -> String:
	var pc: Dictionary = G.player
	var pl = map.player
	var rng := ab_range(pc, id, map)
	match id:
		"tendon_coil":
			if not (target is Vector2i): return "Pick a hex to land on."
			if not map.inside(target) or map.is_blocked(target) or map.occ.has(target): return "You cannot land there."
			if MapView.hex_dist(pl.hex, target) > rng: return "Too far: you can leap %d hexes." % rng
			if not map.los(pl.hex, target): return "You cannot leap through a wall."
		"gill_lungs":
			if not (target is Vector2i): return "Pick a shore to come up at."
			var water := false
			for n in MapView.neighbors(pl.hex):
				if _water(map, n): water = true
			if not water: return "You are not standing at the water's edge."
			if not dive_targets(map).has(target): return "The water does not reach that shore within %d hexes." % rng
		"sump_gut":
			if not at_water(map): return "You are not standing at the water's edge."
			if float(pc.get("thirst", 0.0)) < 10.0: return "You are not thirsty."
		"scent_reader":
			if pc["statuses"].has("scent_swamped"): return "You cannot smell anything but ash and smoke."
		"living_battery":
			var plan := battery_plan(map)
			if plan.has("why"): return plan["why"]
			if int(pc.get("hp", 0)) <= int(plan["cost"]): return "That much current would kill you (%d health)." % int(plan["cost"])
		"future_twitch":
			if not (target is Node) or target.dead or target == pl or target.c.get("team", "") == "player" or not target.hostile_now: return "Pick an enemy."
		"arc_nerves":
			if target is Node:
				if target.dead or target == pl: return "Pick a machine, a creature or a device."
				if target.c.get("team", "") == "player": return "Not your own people."
				return _reach(map, target.hex, rng)
			if target is Dictionary and target.get("def", {}).has("arc"): return _prop_reach(map, target, rng)
			return "Pick a machine, a creature or a device."
		"magnetic_grip":
			if target is Node:
				if target == pl or target.c.get("team", "") == "player": return "Not your own people."
				var why := _reach(map, target.hex, rng)
				if why != "": return why
				if target.dead:
					return "" if (not (target.c.get("inv", []) as Array).is_empty() or not (target.c.get("eq", {}) as Dictionary).is_empty()) else "There is nothing left on that body."
				if Rules.has_tag(target.c, "machine"): return "It is too heavy to move, and it knows it." if target.c.get("boss", false) else ""
				return "" if _metal(Rules.weapon_inst(target.c)) else "It carries nothing your grip can take."
			if target is Dictionary and target.has("def"):
				var pd: Dictionary = target["def"]
				if pd.has("container"):
					var cd: Dictionary = pd["container"]
					if (int(cd.get("lock", 0)) > 0 or String(cd.get("key", "")) != "") and not cd.get("unlocked", false): return "It is locked. The lid strains and stays shut."
					return _prop_reach(map, target, rng)
				if pd.has("pull"): return _prop_reach(map, target, rng)
			return "Nothing there that iron would move."
		"choir_link":
			if not (target is Node) or target.dead or target == pl or target.c.get("team", "") == "player": return "Pick a creature."
			if not _choir_ok(target.c): return "It does not hear the choir. Only beasts and the changed do."
			if target.c.get("boss", false): return "It hears you. It does not care."
			if not target.hostile_now: return "It is not your enemy."
			return _reach(map, target.hex, rng)
		"borrowed_voice":
			if _vent(map, id):
				if not (target is Node) or target.dead or not target.hostile_now or not _is_person(target.c): return "Pick a human enemy."
				return _reach(map, target.hex, rng)
	return ""

static func ability_use(map, id: String, target = null) -> bool:
	## Uses the ability of an active mutation. Checks everything, pays the action points, sets the cooldown.
	## An ability aimed at somebody outside a fight opens the fight like a first shot would.
	var pc: Dictionary = G.player
	var why := ability_why(map, id, target)
	if why != "":
		G.say(why, "bad")
		Audio.sfx("ui_error")
		return false
	var comb = map.combat
	if not map.in_combat and target is Node and not target.dead and ["arc_nerves", "magnetic_grip"].has(id):
		comb.ambush(target)
		if map.in_combat:
			why = ability_why(map, id, target)
			if why != "":
				G.say(why, "bad")
				return false
	var ap := ab_ap(pc, id, map)
	var cd := ab_cd(pc, id, map)
	if map.in_combat and ap > 0: pc["ap"] = int(pc["ap"]) - ap
	Audio.sfx("mutate", 0.0, -8.0)
	match id:
		"tendon_coil": _do_leap(map, target)
		"gill_lungs": _do_dive(map, target)
		"sump_gut": _do_drink(map)
		"echo_sense": _do_pulse(map)
		"scent_reader": _do_read(map)
		"future_twitch": _do_foresee(map, target)
		"arc_nerves": _do_arc(map, target)
		"living_battery": _do_charge(map)
		"magnetic_grip": _do_pull(map, target)
		"choir_link": _do_address(map, target)
		"borrowed_voice":
			if _vent(map, id): _do_throw_voice(map, target)
			else:
				G.ctx["mut_select"] = "borrowed_voice"
				G.window("mutations")
				return true
	var st := mstate(pc, id)
	if not st.is_empty(): st["cd"] = cd
	G.changed.emit()
	if is_instance_valid(comb):
		comb.changed.emit()
		if comb.active and not comb._check_end(): comb._auto_end()
	return true

static func _fling(map, a, hx: Vector2i, hop: float) -> void:
	## Moves an actor to a hex without walking the way (leap, dive).
	var from: Vector2 = a.position
	a.path = []
	a.moving = false
	a.face_hex(hx)
	map.move_actor(a, hx)
	var dst := MapView.hex_pos(hx)
	if a.is_inside_tree():
		var tw: Tween = a.create_tween()
		tw.tween_property(a, "position", from.lerp(dst, 0.5) + Vector2(0, -hop), 0.13)
		tw.tween_property(a, "position", dst, 0.13)
	else:
		a.position = dst
	if a == map.player:
		if map.has_method("_on_player_step"): map._on_player_step()
		else: map._check_triggers()

static func _do_leap(map, hx: Vector2i) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	var d := MapView.hex_dist(pl.hex, hx)
	_fling(map, pl, hx, 36.0)
	Audio.sfx("swing")
	var free := int(p(pc, "tendon_coil", "free_hop"))
	if not (free > 0 and d <= free):
		# one more than the rounds of the penalty: the status is counted down before the action points are set
		G.status_add(pc, "exhausted_jump", int(p(pc, "tendon_coil", "winded", 2.0)) + 1)
		if int(G.settings.get("survival", 1)) > 0: pc["fatigue"] = minf(100.0, float(pc.get("fatigue", 0.0)) + p(pc, "tendon_coil", "fatigue", 3.0))
	if p(pc, "tendon_coil", "pounce_pct") > 0.0:
		for n in MapView.neighbors(hx):
			var o = map.occ.get(n)
			if o != null and not o.dead and o.hostile_now: pc["mut_pounce"] = true
	G.say("You leap %d hexes." % d, "mut")
	grow_ev(pc, "tendon_coil", "use")

static func _do_dive(map, hx: Vector2i) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	var tiles := int(dive_targets(map).get(hx, 1))
	var fight: bool = map.in_combat
	Audio.sfx("water_splash")
	_fling(map, pl, hx, 0.0)
	pc["statuses"].erase("burning")
	G.say("You go under and come up %d hexes of water away." % tiles, "mut")
	grow_ev(pc, "gill_lungs", "use")
	grow_ev(pc, "gill_lungs", "special", tiles)
	if not fight:
		G.pass_time(maxi(1, tiles / 3))
		if p(pc, "gill_lungs", "dive_sneak") > 0.0 and not pl.sneaking and is_instance_valid(map) and not map.in_combat: map.toggle_sneak()

static func _ring_fx(map, pos: Vector2, col: Color, radius := 22.0, life := 3.5, grow_to := 1.0) -> void:
	## A flat ring on the ground that fades (drawn above roofs, so it shows what a roof hides).
	if not map.is_inside_tree(): return
	var l := Line2D.new()
	l.width = 2.5
	l.default_color = col
	for i in 25:
		var ang := i * TAU / 24.0
		l.add_point(Vector2(cos(ang) * radius, sin(ang) * radius * 0.5))
	l.position = pos
	map.fx.add_child(l)
	var tw := l.create_tween()
	if grow_to != 1.0:
		l.scale = Vector2(0.1, 0.1)
		tw.tween_property(l, "scale", Vector2(grow_to, grow_to), life * 0.6)
		tw.parallel().tween_property(l, "modulate:a", 0.0, life).set_delay(life * 0.3)
	else:
		tw.tween_property(l, "modulate:a", 0.0, life)
	tw.tween_callback(l.queue_free)

static func _bolt_fx(map, from: Vector2, to: Vector2) -> void:
	if not map.is_inside_tree(): return
	var l := Line2D.new()
	l.width = 3.0
	l.default_color = Color(0.6, 0.95, 1.0, 0.95)
	var n := 6
	for i in n + 1:
		var q := from.lerp(to, float(i) / n)
		if i > 0 and i < n: q += Vector2(randf_range(-9, 9), randf_range(-9, 9))
		l.add_point(q)
	map.fx.add_child(l)
	map.flash_light(to, Color(0.6, 0.9, 1.0), 0.25)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

static func _dir(from: Vector2i, to: Vector2i) -> String:
	## Compass word as seen on the screen (north = up).
	var v := MapView.hex_pos(to) - MapView.hex_pos(from)
	if v.length() < 1.0: return "here"
	var names := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return names[posmod(int(round(atan2(v.y, v.x) / (PI / 4.0))), 8)]

static func _do_pulse(map) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	var r := int(p(pc, "echo_sense", "pulse_radius", 8.0))
	var rounds := maxi(1, int(p(pc, "echo_sense", "pulse_rounds", 3.0)))
	var silent := p(pc, "echo_sense", "silent") > 0.0
	var found := 0
	var hidden := 0
	var foes: Array = []
	for a in map.actors:
		if a == pl or a.dead or a.c.get("team", "") == "player": continue
		var d := MapView.hex_dist(a.hex, pl.hex)
		if d > r: continue
		found += 1
		_ring_fx(map, a.position, Color(1.0, 0.35, 0.25, 0.95) if a.hostile_now else Color(1.0, 0.9, 0.5, 0.9))
		if a.hostile_now:
			foes.append(a)
			if not map.los(pl.hex, a.hex): hidden += 1
			G.status_add(a.c, "pinged", rounds)
			if not silent: a.aware = true
	_ring_fx(map, pl.position, Color(0.5, 1.0, 0.7, 0.8), 48.0, 1.4, maxf(1.0, r * 1.4))
	Audio.sfx("beetle_click")
	if found == 0:
		G.say("Echo: nothing moves within %d hexes." % r, "mut")
	else:
		G.say("Echo: %d within %d hexes, %d of them hostile%s." % [found, r, foes.size(), (" (%d out of sight)" % hidden) if hidden > 0 else ""], "mut")
		grow_ev(pc, "echo_sense", "use")
	if silent or foes.is_empty(): return
	if pl.sneaking: map.toggle_sneak()
	if map.in_combat:
		G.status_add(pc, "revealed", maxi(1, int(p(pc, "echo_sense", "reveal_rounds", 2.0))))
		G.say("Everything the pulse touched knows exactly where you are.", "bad")
	else:
		G.say("Everything the pulse touched knows where you are.", "bad")
		for a in foes:
			var d2 := MapView.hex_dist(a.hex, pl.hex)
			if d2 <= 5 or (d2 <= Rules.sight(a.c) and map.los(a.hex, pl.hex)):
				map.combat.start(a)
				break

static func _do_read(map) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	var r := int(p(pc, "scent_reader", "read_radius", 12.0))
	var rounds := maxi(1, int(p(pc, "scent_reader", "read_rounds", 5.0)))
	var living := 0
	var bodies := 0
	var hurt: Array = []
	for a in map.actors:
		if a == pl or a.c.get("team", "") == "player": continue
		if MapView.hex_dist(a.hex, pl.hex) > r: continue
		if a.dead:
			if not (a.c.get("inv", []) as Array).is_empty() or not (a.c.get("eq", {}) as Dictionary).is_empty():
				bodies += 1
				_ring_fx(map, a.position, Color(0.75, 0.75, 0.7, 0.9), 18.0)
			continue
		if Rules.has_tag(a.c, "machine"): continue
		living += 1
		var wounded: bool = a.c["statuses"].has("bleeding") or float(a.c.get("hp", 0)) < Rules.max_hp(a.c) * 0.5
		if wounded:
			hurt.append(_dir(pl.hex, a.hex))
			if a.hostile_now: G.status_add(a.c, "pinged", rounds)
		_ring_fx(map, a.position, Color(1.0, 0.3, 0.25, 0.95) if wounded else Color(0.9, 0.85, 0.45, 0.85), 26.0 if wounded else 20.0)
	Audio.sfx("creature_growl", 0.0, -14.0)
	var txt := "Scent: %d living within %d hexes" % [living, r]
	if not hurt.is_empty(): txt += ", %d of them wounded (%s)" % [hurt.size(), ", ".join(hurt)]
	txt += "; %d %s worth searching." % [bodies, "body" if bodies == 1 else "bodies"]
	G.say(txt, "mut")
	if living + bodies > 0: grow_ev(pc, "scent_reader", "use")

static func _do_foresee(map, tgt) -> void:
	var pc: Dictionary = G.player
	mstate(pc, "future_twitch")["foreseen"] = tgt.id
	G.say("Future Twitch: %s Its next attack on you will miss." % intent_text(map.combat, tgt), "mut")
	tgt.float_text("Foreseen", MINT)
	grow_ev(pc, "future_twitch", "use")

static func _elec(map, tgt, base: float) -> int:
	var tc: Dictionary = tgt.c
	var dmg := base * (1.0 + (Rules.mod(tc, "taken_pct_electric") + Rules.mod(tc, "taken_pct")) / 100.0) * (1.0 - Rules.resist(tc, "electric") / 100.0)
	var n := maxi(1, int(round(dmg)))
	G.say("The arc burns %s for %d." % [tc.get("name", "it"), n], "combat")
	map.combat._raw_damage(tgt, n, "the arc", map.player)
	return n

static func _do_arc(map, target) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	Audio.sfx("spark")
	if target is Dictionary:
		var pd: Dictionary = target["def"]
		var t0: Vector2i = target["tiles"][0] if (target["tiles"] as Array).size() > 0 else Vector2i(int(pd["x"]), int(pd["y"]))
		_bolt_fx(map, pl.position + Vector2(0, -60), MapView.hex_pos(t0) + Vector2(0, -30))
		G.ctx = {"prop": pd}
		G.say("Current jumps from your fingers into %s." % String(pd.get("name", "the device")).to_lower(), "mut")
		G.run(pd["arc"])
		grow_ev(pc, "arc_nerves", "use")
		return
	var tc: Dictionary = target.c
	pl.face_hex(target.hex)
	_bolt_fx(map, pl.position + Vector2(0, -60), target.position + Vector2(0, -50))
	if map.in_combat and not target.hostile_now: map.combat._provoke(target)
	var base := p(pc, "arc_nerves", "arc_dmg", 5.0)
	if Rules.has_tag(tc, "machine"):
		var stun := 1 if tc.get("boss", false) else maxi(1, int(p(pc, "arc_nerves", "arc_stun", 2.0)))
		G.status_add(tc, "stunned", stun)
		target.float_text("Shut down", Color("ffd24a"))
		G.say("%s locks up and goes dark for %d %s." % [tc.get("name", "The machine"), stun, "round" if stun == 1 else "rounds"], "mut")
		if p(pc, "arc_nerves", "overload") > 0.0: _elec(map, target, base * 3.0)
	else:
		_elec(map, target, base + randi_range(-1, 2))
		if not target.dead and roll() < 25.0:
			G.status_add(tc, "stunned", 1)
			target.float_text("Stunned", Color("ffd24a"))
	grow_ev(pc, "arc_nerves", "use")

static func _do_charge(map) -> void:
	var pc: Dictionary = G.player
	var plan := battery_plan(map)
	if plan.has("why"): return
	var cost := int(plan["cost"])
	pc["hp"] = maxi(1, int(pc["hp"]) - cost)
	Audio.sfx("spark")
	match String(plan["kind"]):
		"device":
			var pd: Dictionary = plan["prop"]["def"]
			pd["state"] = "powered"
			G.ctx = {"prop": pd}
			G.say("You lay your palms on %s and push. It wakes. It costs you %d health." % [String(pd.get("name", "the device")).to_lower(), cost], "mut")
			G.run(pd["power"])
		"weapon":
			var inst: Dictionary = plan["inst"]
			inst["ammo"] = int(inst.get("ammo", 0)) + int(plan["rounds"])
			G.say("You feed %d charges into the %s. It costs you %d health." % [int(plan["rounds"]), DB.item_name(inst), cost], "mut")
		"cell":
			G.remove_item(pc, "power_cell_dead", 1)
			G.add_item(pc, G.make_item("power_cell", 1))
			G.say("The spent cell warms in your hand and holds a charge again. It costs you %d health." % cost, "mut")
	map.player.float_text("-%d" % cost, Color(0.6, 0.95, 1.0))
	map.player.refresh_bar()
	if p(pc, "living_battery", "capacitor") > 0.0: pc["mut_capacitor"] = true
	grow_ev(pc, "living_battery", "use")

static func _do_pull(map, target) -> void:
	var pc: Dictionary = G.player
	var pl = map.player
	if target is Dictionary:
		var pd: Dictionary = target["def"]
		grow_ev(pc, "magnetic_grip", "use")
		if pd.has("container"):
			G.say("The lid answers your open hand. You sort through it from where you stand.", "mut")
			G.ctx = {"prop": pd}
			map._open_container(target)
		else:
			G.ctx = {"prop": pd}
			G.say("Iron shifts toward your open hand.", "mut")
			G.run(pd["pull"])
		return
	var tc: Dictionary = target.c
	if target.dead:
		G.say("What the dead carried slides across the floor to you.", "mut")
		grow_ev(pc, "magnetic_grip", "use")
		map._loot_actor(target)
		return
	pl.face_hex(target.hex)
	if map.in_combat and not target.hostile_now: map.combat._provoke(target)
	var ch := p(pc, "magnetic_grip", "pull_chance", 55.0) + 3.0 * (Rules.attr(pc, "WIL") - 5) - 4.0 * (Rules.attr(tc, "STR") - 5) - (30.0 if tc.get("boss", false) else 0.0)
	var ok := roll() < clampf(ch, 10.0, 95.0)
	var inst = Rules.weapon_inst(tc)
	if not _metal(inst):
		# a machine without a weapon in its hands: the pull takes its footing instead
		if ok:
			G.status_add(tc, "knockdown", 1)
			target.float_text("Pulled down", Color("ffd24a"))
			G.say("You wrench %s off its feet." % tc.get("name", "the machine"), "mut")
			grow_ev(pc, "magnetic_grip", "use")
		else:
			G.say("%s leans against the pull and stays up." % tc.get("name", "The machine"), "dim")
		return
	if ok:
		tc["eq"].erase("weapon")
		var nm := DB.item_name(inst)
		if not map.drop_items(pl.hex, [inst]): G.add_item(pc, inst)
		target.rebuild()
		target.float_text("Disarmed", Color("ffd24a"))
		G.say("%s's %s tears loose and lands at your feet." % [tc.get("name", "Its"), nm.to_lower()], "mut")
		grow_ev(pc, "magnetic_grip", "use")
	else:
		G.say("%s holds on to the %s." % [tc.get("name", "It"), DB.item_name(inst).to_lower()], "dim")

static func _calm(map, a, ally: bool) -> void:
	var c: Dictionary = a.c
	c.erase("ai_state")
	a.stop()
	c["calmed"] = true
	if ally:
		c["team"] = "player"
		c["choir_ally"] = true
	else:
		c["team"] = "calmed"
	a.hostile_now = false
	a.float_text("Calmed", MINT)
	a.refresh_bar()
	map.combat._reward(a, map.player, 0.6, true)

static func _do_address(map, tgt) -> void:
	var pc: Dictionary = G.player
	var tc: Dictionary = tgt.c
	map.player.face_hex(tgt.hex)
	var ch := p(pc, "choir_link", "choir_chance", 45.0) + 3.0 * (Rules.attr(pc, "WIL") + Rules.attr(pc, "CHA") - 10) - 4.0 * (int(tc.get("level", 1)) - int(pc.get("level", 1)))
	if float(tc.get("hp", 0)) < Rules.max_hp(tc) * 0.5: ch += 10.0
	ch = clampf(ch, 10.0, 90.0)
	Audio.sfx("creature_growl", 0.0, -8.0)
	if roll() >= ch:
		tgt.float_text("...", Color("ffd24a"))
		G.say("You speak into the choir. %s does not listen." % tc.get("name", "It"), "dim")
		return
	var ally: bool = p(pc, "choir_link", "shepherd") > 0.0 and map.in_combat
	var calmed := 1
	var reach := int(p(pc, "choir_link", "chorus"))
	if reach > 0:
		for o in map.actors:
			if o == tgt or o.dead or not o.hostile_now or String(o.c.get("tpl", "")) != String(tc.get("tpl", "-")): continue
			if MapView.hex_dist(o.hex, tgt.hex) <= reach and roll() < ch - 10.0:
				_calm(map, o, ally)
				calmed += 1
	_calm(map, tgt, ally)
	if ally: G.say("%s hears you and turns on its own pack." % tc.get("name", "It"), "mut")
	elif calmed > 1: G.say("The word passes from one to the next: %d of them lose interest in you." % calmed, "mut")
	else: G.say("%s hears you. Whatever it wanted from you, it no longer wants." % tc.get("name", "It"), "mut")
	grow_ev(pc, "choir_link", "use")

static func _do_throw_voice(map, tgt) -> void:
	G.status_add(tgt.c, "stunned", 1)
	tgt.float_text("Who said that?", Color("ffd24a"))
	G.say("%s turns to answer a voice that is not there." % tgt.c.get("name", "Somebody"), "mut")
	grow_ev(G.player, "borrowed_voice", "use")

# ================================================================= texts for the HUD and the windows
static func tier_text(c: Dictionary) -> String:
	var t := tier(c)
	return "Mutation stability %d: %s.\n%s\nSlots %d of %d in use." % [Rules.stability(c), TIER_NAME[t], TIER_TEXT[t], Rules.active_muts(c), Rules.mut_slots(c)]

static func ability_line(c: Dictionary, id: String) -> String:
	var ab := ability(id)
	if ab.is_empty(): return ""
	var bits: Array = []
	if ab_ap(c, id) > 0: bits.append("%d AP" % ab_ap(c, id))
	if ab_cd(c, id) > 0: bits.append("cooldown %d" % ab_cd(c, id))
	if ab_range(c, id) > 0 and String(ab.get("target", "self")) != "self": bits.append("reach %d" % ab_range(c, id))
	return "%s%s: %s" % [ab.get("name", ""), (" (%s)" % ", ".join(bits)) if not bits.is_empty() else "", ab.get("desc", "")]

static func tooltip(c: Dictionary, id: String) -> String:
	var md := mdef(id)
	var st := mstate(c, id)
	var lvl := int(st.get("lvl", 1))
	var lines: Array = ["%s   stage %d%s" % [md.get("name", id), lvl, "" if st.get("active", false) else "   (dormant)"]]
	var lv: Array = md.get("levels", [])
	if lvl <= lv.size(): lines.append(String(lv[lvl - 1].get("desc", "")))
	lines.append("+ " + String(md.get("good", "")))
	lines.append("- " + String(md.get("bad", "")))
	var al := ability_line(c, id)
	if al != "": lines.append(al)
	var need := xp_next(c, id)
	if need > 0: lines.append("Growth %d / %d" % [int(st.get("xp", 0)), need])
	elif String(st.get("spec", "")) == "": lines.append("Fully grown: choose how it finishes (M).")
	return "\n".join(lines)

# ================================================================= instance: ability bar, targeting, offers
var hud = null                       # Hud that owns this node
var map = null                       # current MapView
var _row: HBoxContainer
var _tip: Label
var _sig := "-"
var _target := ""                    # ability (mutation id) waiting for a click on the map
var _marks: Node2D = null
var _offers: Array = []              # queued arguments for the window "mutation_offer"
var _loy := {}                       # companion id -> loyalty last seen (Quiet Mind)
var _keys: Array = []                # mutation ids with an ability, in bar order (number keys)
var _tinted := false
var buttons := {}                    # mutation id -> Button (tests)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.theme
	_row = UI.hbox(4)
	_row.anchor_left = 0.5; _row.anchor_right = 0.5; _row.anchor_top = 1.0; _row.anchor_bottom = 1.0
	_row.offset_left = -Hud.BAR_W / 2.0 + 8; _row.offset_right = -60; _row.offset_top = -Hud.BAR_H - 54; _row.offset_bottom = -Hud.BAR_H - 6
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	_tip = UI.label("", 17, UI.AMBER, "condb")
	_tip.anchor_left = 0.5; _tip.anchor_right = 0.5; _tip.anchor_top = 1.0; _tip.anchor_bottom = 1.0
	_tip.offset_left = -Hud.BAR_W / 2.0 + 8; _tip.offset_right = 340; _tip.offset_top = -Hud.BAR_H - 82; _tip.offset_bottom = -Hud.BAR_H - 58
	_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_tip.add_theme_constant_override("outline_size", 5)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tip)
	G.changed.connect(_on_changed)
	G.request.connect(_on_request)
	G.time_passed.connect(_on_time)
	_on_changed()

func bind(m) -> void:
	## Called by the HUD whenever a map was entered.
	cancel_target()
	map = m
	if m != null and m.combat != null:
		if not m.combat.ended.is_connected(_on_combat_ended): m.combat.ended.connect(_on_combat_ended)
		if not m.combat.changed.is_connected(_on_changed): m.combat.changed.connect(_on_changed)
		if not m.combat.killed.is_connected(_on_killed): m.combat.killed.connect(_on_killed)
	if not G.player.is_empty():
		refresh(G.player)
		refresh_env(m)
	_sig = "-"
	_on_changed()
	_night_light.call_deferred()
	_notice.call_deferred()

var _noticed := {}                   # A09: location -> day on which the locals last remarked on what shows

func _notice() -> void:
	## A09: once per day and place, the people of a faction's settlement react to a visible mutation.
	if not _map_ok() or G.player.is_empty(): return
	var loc := String(G.state.get("map", ""))
	var f := String(map.def.get("faction", DB.locations.get(loc, {}).get("faction", "")))
	if f == "" or not DB.factions.has(f) or int(_noticed.get(loc, 0)) == G.day(): return
	var t := notice_text(f)
	if t == "": return
	_noticed[loc] = G.day()
	G.say(t, "mut")

func _map_ok() -> bool:
	return map != null and is_instance_valid(map) and not map.is_queued_for_deletion() and map.player != null

func offer(arg) -> void:
	## Queues a mutation offer (id or {id, source, refund, do, refuse_do}); it opens as soon as no window is open
	## and no fight is running.
	_offers.append(arg)

func _on_request(what: String, arg) -> void:
	match what:
		"rad_threshold":
			var o := rad_offer(int(arg))
			if not o.is_empty(): _offers.append(o)
		"mutation_offer_q":
			_offers.append(arg)
		"dialogue":
			if arg is Dictionary and arg.get("actor") != null and is_instance_valid(arg["actor"]): voice_record(arg["actor"].c)

func _on_time(minutes: int) -> void:
	tick(minutes)
	_night_light.call_deferred()

func _on_combat_ended() -> void:
	cancel_target()
	if _map_ok(): _release_allies(map)
	if not G.player.is_empty(): G.player.erase("mut_pounce")

func _on_killed(_tgt, att) -> void:
	if _map_ok() and att == map.player: event(G.player, "kill")

func _process(_dt: float) -> void:
	if _target != "" and (not _map_ok() or map.paused or (map.in_combat and (not map.combat.player_turn or map.combat.busy))): cancel_target()
	# Hollow Bones: lighter on the feet outside fights too. Every walk order sets the plain running speed (4.6);
	# the raised value is outside the window below, so it is applied once per order.
	if _map_ok() and not map.in_combat and map.player.moving and map.player.speed > 4.5 and map.player.speed < 4.7:
		var run := p(G.player, "hollow_bones", "run_pct")
		if run > 0.0: map.player.speed *= 1.0 + run / 100.0
	if _offers.is_empty() or hud == null or hud.gs == null or hud.gs.window != null or not _map_ok(): return
	if map.in_combat or map.paused or map.player.dead: return
	var arg = _offers.pop_front()
	var id := String(arg.get("id", "")) if arg is Dictionary else str(arg)
	if not DB.mutations.has(id) or G.knows_mut(id):
		# a second mutagen offered the same change: the vial comes back unused
		var back := String(arg.get("refund", "")) if arg is Dictionary else ""
		if back != "" and DB.items.has(back): G.add_item(G.player, G.make_item(back, 1))
		return
	var feel := String(DB.mutations[id].get("offer", ""))                 # A09: how the change announces itself
	if feel != "": G.say(feel, "mut")
	hud.gs.open_window("mutation_offer", arg)

func _night_light() -> void:
	## Nightglass Eyes: the player's own light reaches much farther in the dark.
	if not _map_ok(): return
	var l = map.get("_player_light")
	if l == null or not is_instance_valid(l): return
	if Rules.has_flag(G.player, "night_vision") and map.darkness() > 8:
		l.texture_scale = 4.6
		l.energy = maxf(l.energy, 1.0)
	else:
		l.texture_scale = 2.6

func _look() -> void:
	## Visible mutations with a "tint" colour the player's sprite.
	if not _map_ok(): return
	var col := Color.WHITE
	var any := false
	for id in G.player.get("muts", {}):
		if has(G.player, id) and mdef(id).has("tint"):
			col = col * Color(String(mdef(id)["tint"]))
			any = true
	if not any and not _tinted: return
	var body = map.player.get("_body")
	if body != null and is_instance_valid(body): body.self_modulate = col
	_tinted = any

func _on_changed() -> void:
	var pc: Dictionary = G.player
	if pc.is_empty(): return
	# Quiet Mind: loyalty grows at a fraction of its pace
	var pct := p(pc, "quiet_mind", "loyalty_gain_pct", 100.0)
	for c in G.state.get("companions", []):
		var cid := String(c.get("id", ""))
		var now := int(c.get("loyalty", 50))
		if _loy.has(cid) and now > int(_loy[cid]) and pct < 100.0:
			var want := now
			now = int(_loy[cid]) + int(ceil((now - int(_loy[cid])) * pct / 100.0))
			c["loyalty"] = now
			if now < want: G.say("Quiet Mind: %s cannot quite reach you. Loyalty +%d instead of +%d." % [String(c.get("name", "Your companion")), now - int(_loy[cid]), want - int(_loy[cid])], "mut")
		_loy[cid] = now
	_look()
	var muts: Dictionary = pc.get("muts", {})
	var sig := ""
	if not muts.is_empty():
		sig = "%d/%d/%d/%s" % [Rules.stability(pc), Rules.active_muts(pc), Rules.mut_slots(pc), _target]
		for id in muts:
			var st: Dictionary = muts[id]
			if st.get("active", false): sig += "|%s:%d:%d:%d:%s" % [id, int(st.get("lvl", 1)), int(st.get("cd", 0)), int(st.get("xp", 0)), String(st.get("spec", ""))]
	if sig == _sig: return
	_sig = sig
	_rebuild()

func _box(border: Color, bg := Color(0.02, 0.07, 0.04, 0.92)) -> StyleBoxFlat:
	return UI.flat(bg, border, 1, 2, 3)

func _rebuild() -> void:
	for ch in _row.get_children(): ch.queue_free()
	buttons.clear()
	_keys.clear()
	var pc: Dictionary = G.player
	var muts: Dictionary = pc.get("muts", {})
	if muts.is_empty(): return
	var t := tier(pc)
	var chip := Button.new()
	chip.focus_mode = Control.FOCUS_NONE
	chip.custom_minimum_size = Vector2(62, 46)
	chip.text = "STAB\n%d" % Rules.stability(pc)
	chip.add_theme_font_override("font", UI.f_condb)
	chip.add_theme_font_size_override("font_size", 15)
	var tc: Color = [UI.GREEN, UI.AMBER, Color("ff9a48"), UI.RED][t]
	for sn in ["normal", "hover", "pressed"]: chip.add_theme_stylebox_override(sn, _box(tc.darkened(0.3)))
	for cn in ["font_color", "font_hover_color", "font_pressed_color"]: chip.add_theme_color_override(cn, tc)
	chip.tooltip_text = tier_text(pc) + "\nClick: mutations (M)."
	chip.pressed.connect(func(): _open_window(""))
	_row.add_child(chip)
	buttons["_stability"] = chip
	for id in muts:
		if not muts[id].get("active", false): continue
		_row.add_child(_make_btn(id))

func _make_btn(id: String) -> Button:
	var pc: Dictionary = G.player
	var ab := ability(id)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(46, 46)
	var armed := _target == id
	var border: Color = UI.AMBER if armed else (UI.GREEN if not ab.is_empty() else UI.GREEN_DARK)
	b.add_theme_stylebox_override("normal", _box(border))
	b.add_theme_stylebox_override("hover", _box(Color.WHITE if not ab.is_empty() else UI.GREEN_DIM, Color(0.05, 0.16, 0.09, 0.95)))
	b.add_theme_stylebox_override("pressed", _box(UI.AMBER, Color(0.1, 0.25, 0.12, 0.95)))
	var ic := UI.icon_rect(DB.tex("ui/mut/%s.png" % id), 40)
	ic.position = Vector2(3, 3); ic.size = Vector2(40, 40)
	b.add_child(ic)
	var tip := tooltip(pc, id)
	if not ab.is_empty():
		_keys.append(id)
		var cd := int(mstate(pc, id).get("cd", 0))
		if cd > 0:
			var veil := ColorRect.new()
			veil.color = Color(0, 0, 0, 0.62); veil.position = Vector2(2, 2); veil.size = Vector2(42, 42)
			veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(veil)
			var cl := UI.label(str(cd), 22, UI.AMBER, "condb")
			cl.position = Vector2(0, 8); cl.size = Vector2(46, 28); cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(cl)
		var ap := ab_ap(pc, id, map)
		var al := UI.label("%d" % ap if ap > 0 else "", 14, UI.AMBER, "condb")
		al.position = Vector2(33, 27); al.mouse_filter = Control.MOUSE_FILTER_IGNORE
		al.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1)); al.add_theme_constant_override("outline_size", 4)
		b.add_child(al)
		var kl := UI.label(str(_keys.size()), 13, UI.GREEN, "condb")
		kl.position = Vector2(4, 0); kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1)); kl.add_theme_constant_override("outline_size", 4)
		b.add_child(kl)
		tip += "\nClick or key %d to use%s." % [_keys.size(), "" if ab_target(map, id) == "self" else ", then click the target"]
	else:
		tip += "\nAlways on. Click for details."
	b.tooltip_text = tip
	b.pressed.connect(press.bind(id))
	buttons[id] = b
	return b

func _open_window(select: String) -> void:
	if hud == null or hud.gs == null: return
	if select != "": G.ctx["mut_select"] = select
	hud.gs.open_window("mutations")

func press(id: String) -> void:
	## A bar button (or its number key): passive mutations open the window, abilities fire or ask for a target.
	if not _map_ok(): return
	if ability(id).is_empty():
		_open_window(id)
		return
	if _target == id:
		cancel_target()
		return
	cancel_target()
	var why := ability_why(map, id, null, false)
	if why != "":
		G.say(why, "bad")
		Audio.sfx("ui_error")
		return
	if ab_target(map, id) == "self": ability_use(map, id, null)
	else: _begin_target(id)

func use(id: String, target = null) -> bool:
	return _map_ok() and ability_use(map, id, target)

func targeting() -> String:
	return _target

func _begin_target(id: String) -> void:
	_target = id
	var pc: Dictionary = G.player
	var ab := ability(id)
	var rng := ab_range(pc, id, map)
	var hexes: Array = []
	var kind := ab_target(map, id)
	if id == "gill_lungs":
		hexes = dive_targets(map).keys()
	else:
		var c: Vector2i = map.player.hex
		for y in range(c.y - rng, c.y + rng + 1):
			for x in range(c.x - rng - 1, c.x + rng + 2):
				var hx := Vector2i(x, y)
				if hx == c or not map.inside(hx) or MapView.hex_dist(c, hx) > rng: continue
				if kind == "hex":
					if _target_why(map, id, hx) == "": hexes.append(hx)
				elif map.los(c, hx) and (not map.is_blocked(hx) or map.prop_tile.has(hx)): hexes.append(hx)
	_marks = _Marks.new()
	_marks.hexes = hexes
	_marks.fill = kind == "hex"
	_marks.z_index = -4
	map.add_child(_marks)
	var what := {"hex": "a marked hex", "actor": "a target in reach", "any": "a target or an object in reach"}.get(kind, "a target") as String
	_tip.text = "%s: click %s. Right click or Esc cancels." % [String(ab.get("name", "")).to_upper(), what]
	if hexes.is_empty() and kind == "hex": _tip.text = "%s: nowhere in reach. Right click or Esc cancels." % String(ab.get("name", "")).to_upper()
	_sig = "-"
	_on_changed()

func cancel_target() -> void:
	if _target == "" and _marks == null: return
	_target = ""
	if _marks != null and is_instance_valid(_marks): _marks.queue_free()
	_marks = null
	if _tip != null: _tip.text = ""
	_sig = "-"
	_on_changed()

func _prop_at(hx: Vector2i):
	var pr = map.prop_tile.get(hx)
	if pr != null: return pr
	for pid in map.props:
		if (map.props[pid]["tiles"] as Array).has(hx): return map.props[pid]
	return null

func target_click(hx = null) -> bool:
	## Resolves the armed ability on whatever is under the mouse (or on / at `hx`: tests).
	if _target == "" or not _map_ok(): return false
	var id := _target
	var kind := ab_target(map, id)
	var tgt = null
	if hx == null:
		if map.has_method("_update_hover"): map._update_hover()
		hx = map.hover_hex
		if kind != "hex":
			tgt = map.hover_actor
			if tgt == null and kind == "any": tgt = map.hover_prop
	if kind == "hex": tgt = hx
	elif tgt == null:
		tgt = map.occ.get(hx)
		if tgt == null:
			for a in map.actors:
				if a.dead and a.hex == hx: tgt = a
		if tgt == null and kind == "any": tgt = _prop_at(hx)
	cancel_target()
	return ability_use(map, id, tgt)

func _unhandled_input(ev: InputEvent) -> void:
	if _target == "": return
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			target_click()
		elif ev.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			cancel_target()

func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.pressed or ev.echo: return
	if hud == null or hud.gs == null or hud.gs.window != null or not _map_ok() or map.paused: return
	if ev.keycode == KEY_ESCAPE:
		if _target != "":
			get_viewport().set_input_as_handled()
			cancel_target()
		return
	var n: int = ev.keycode - KEY_1
	if n >= 0 and n < _keys.size():
		get_viewport().set_input_as_handled()
		press(_keys[n])

class _Marks extends Node2D:
	## Hexes an armed ability can reach, drawn on the ground.
	var hexes: Array = []
	var fill := true
	func _draw() -> void:
		for hx in hexes:
			var c := MapView.hex_center(hx)
			var pts := PackedVector2Array()
			for o in [Vector2(0, -0.6667), Vector2(0.5, -0.3333), Vector2(0.5, 0.3333), Vector2(0, 0.6667), Vector2(-0.5, 0.3333), Vector2(-0.5, -0.3333)]:
				pts.append(MapView.w2s(c.x + o.x * 0.9, c.y + o.y * 0.9))
			if fill: draw_colored_polygon(pts, Color(0.45, 1.0, 0.75, 0.16))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.5, 1.0, 0.8, 0.6 if fill else 0.22), 1.5, true)
