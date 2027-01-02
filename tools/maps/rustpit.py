"""Rustpit: a raider camp in a scrapyard (The Iron Basin). Run: python tools/maps/rustpit.py
Team `rustpit` (not hostile on sight). Flags, quests, dialogues: prefix rp_ (data/dialogues/camps.json, data/quests/camps.json)."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map, ROOT

m = Map("rustpit", "Rustpit", 60, 56, floor="dirt", music="wasteland", amb="wind", region="iron_basin",
        weather=["overcast", "ash", "overcast", "fog", "rain"], spawn_face=4,
        first_enter=["show_text('Rustpit', 'You smell it before you see it: burnt rubber, old oil, somebody frying something that used to bark.\\n\\nA wall of crushed cars and welded sheet metal rings the old scrapyard. Smoke rises behind it. Two figures lean at the gate and watch you come up the track, the way people watch a coin roll towards them.')",
                     "discover('rustpit')"])
R = m.rng
TEAM = "rustpit"
def ready(prop): return os.path.exists(os.path.join(ROOT, "assets/props/%s.png.import" % prop))
T_CAR = ready("t_car") and ready("t_car_r")
if not T_CAR: print("  note: t_car is not imported yet, using car_wreck (re-run this script after the import)")
def car(x, y, r=0, **kw):
    """Car wreck on a reserved 5x2 (r=0) or 2x5 (r=1) footprint: the new t_car model when it is ready, the older car_wreck otherwise."""
    kw.setdefault("name", "Wreck")
    return m.prop("t_car" if T_CAR else "car_wreck", x, y, r, **kw)

# ---------------------------------------------------------------- ground
m.patches("gravel", 26, 2, 5)
m.patches("ash", 14, 2, 4)
m.patches("rubble", 12, 1.5, 3)
m.patches("mud", 8, 1.5, 3)
m.patches("grass_dry", 12, 1.5, 3, rect=(0, 0, 60, 8))
m.patches("grass_dry", 12, 1.5, 3, rect=(0, 48, 60, 8))
m.blob(29, 27, 8, "gravel", .25)                       # the yard
m.fill(38, 36, 8, 9, "concrete_cracked")               # workshop slab
m.patches("metal_plate", 5, 1, 2, rect=(38, 36, 8, 9))
m.road([(59, 27), (44, 27), (30, 27)], "gravel", 3)    # track to the gate and into the yard
m.road([(30, 27), (30, 34)], "gravel", 2)              # to the mess
m.road([(30, 27), (36, 20), (36, 17)], "dirt", 2)      # to the boss shack
# ---------------------------------------------------------------- the scrap wall
m.box(10, 9, 38, 38, "scrap")                          # x 10..47, y 9..46
for y in (26, 27, 28): m.gap(47, y)                    # main gate (east)
m.prop("gate_big_open", 47, 26, 1, solid=False, name="Gate", desc="Two bus doors on a rail. They stand open in daytime. Nobody has ever needed to close them in a hurry.")
m.gap(10, 30)                                          # the hole in the fence (west), hidden behind wrecks
m.prop("scrap_pile", 8, 31, name="Torn sheet metal", desc="Somebody peeled the fence back here and never told the boss. The gap is just wide enough.")
m.door(41, 9, "metal", lock=40, name="Side door", desc="A fire door welded into the scrap wall. The padlock is new. The hinges are not.")
for t in ((9, 30), (8, 30), (11, 30), (11, 31), (11, 32), (11, 29), (12, 32), (13, 32), (14, 32), (41, 8), (41, 10), (40, 10), (42, 10), (41, 7)): m.keep.add(t)
# ---------------------------------------------------------------- the gate
m.prop("sandbags", 49, 23, 1); m.prop("sandbags", 49, 30, 1)
m.prop("fire_barrel", 51, 23); m.prop("lamp_post", 48, 24); m.prop("lamp_post", 48, 30)
m.prop("sign_post", 52, 31, name="Sign", desc="Hand-painted on a car door: RUSTPIT. TOLL 20. NO CREDIT. NO HEROES.")
m.prop("tank_trap", 53, 22); m.prop("tank_trap", 54, 32); m.prop("tank_trap", 51, 33)
m.actor("raider_bruiser", 50, 25, id="rp_schrott", name="Schrott", team=TEAM, face=0, dialogue="rp_gate")
m.actor("raider_gunner", 50, 29, id="rp_bolzen", name="Bolzen", team=TEAM, face=0, dialogue="rp_gate")
m.trigger("rp_gate_stop", 52, 24, 2, 7, ["dialogue('rp_gate')"], **{"if": "not flag('rp_gate_pass') and not flag('rp_alarm')"})
m.trigger("rp_gate_trespass", 44, 25, 3, 5, ["say('You walk in without paying. Behind you somebody shouts: TOLL-DODGER!', 'bad')", "sfx('alarm')", "set_flag('rp_alarm')", "start_combat('rustpit')"],
          once=False, **{"if": "not flag('rp_gate_pass') and not flag('rp_alarm')"})
m.prop("sandbags", 44, 22); m.prop("barricade", 44, 31)
m.actor("raider_sniper", 45, 23, id="rp_sniper", name="Lookout", team=TEAM, face=0)
# ---------------------------------------------------------------- the yard and its watch fires
m.prop("fire_barrel", 37, 24); m.prop("fire_barrel", 37, 30); m.prop("fire_barrel", 22, 27)
m.prop("radio_mast", 27, 22, name="Mast", desc="A scaffold pole with a car radio wired to the top. It picks up nothing. The boss says it is for morale.")
m.actor("raider_gunner", 35, 26, id="rp_yard_gunner", team=TEAM, wander=3)
m.trigger("rp_caught", 22, 21, 16, 14, ["dialogue('rp_caught')"], **{"if": "not flag('rp_gate_pass') and not flag('rp_alarm') and not check('stealth', 35)"})
# ---------------------------------------------------------------- mess
m.prop("tent", 26, 35, name="Mess tent", desc="A tarpaulin over four poles. Under it: benches, flies and an argument about whose turn it is to cook.")
m.prop("tent", 34, 35, 1, name="Mess tent")
m.prop("campfire", 30, 36); m.prop("cooking_pot", 31, 36, name="Stew pot", desc="Grey, bubbling, and full of small bones.",
       use=["say('You try a spoonful. It tastes of pepper and regret, but it is hot.')", "feed(20)", "sfx('eat')"])
m.prop("table", 28, 38); m.prop("table", 32, 38); m.prop("bench", 28, 39, solid=False); m.prop("bench", 32, 39, solid=False)
m.container("crate", 26, 38, loot="rp_mess", name="Ration crate")
m.container("fridge", 35, 38, items=[["vodka", [1, 2]], ["meat_dried", [1, 3]]], name="Dead fridge", desc="It has not been cold in a century. It keeps the rats out.")
m.prop("barrel", 25, 37); m.prop("barrel", 36, 37); m.prop("sack_pile", 29, 41)
m.actor("raider_scav", 29, 37, id="rp_scav1", team=TEAM, wander=2); m.actor("raider_scav", 33, 37, id="rp_scav2", team=TEAM, wander=2)
m.actor("raider_scav", 31, 40, id="rp_scav3", team=TEAM, wander=2)
m.stall("guns", 22, 34, "rust", name="Elster's counter", desc="A car bonnet on two oil drums. Everything on it used to belong to somebody else.")
m.actor("rp_elster", 23, 35, id="rp_elster", team=TEAM, face=2, dialogue="rp_elster")
# ---------------------------------------------------------------- boss shack
m.building("rp_shack", 33, 11, 7, 5, mat="scrap", floor="wood_planks", roof="gable_rust", name="Krall's shack",
           doors=[(36, 15, "metal", {"name": "Shack door"})], enter=["say('The shack smells of gun oil and boiled coffee substitute.')"])
m.prop("chair", 34, 13, solid=False); m.prop("desk", 34, 12, name="Desk", desc="Ledgers. Krall keeps books: who owes, who paid, who is in the ground.")
m.prop("bed", 37, 12)
m.container("footlocker", 38, 14, items=[["rp_cage_key", 1], ["coin", [30, 60]], ["ammo_shells", [4, 8]], ["stim", 1]], lock=35, name="Krall's footlocker")
m.container("shelf", 34, 14, items=[["bf_tally", 1], ["vodka", 1]], name="Trophy shelf", desc="Number plates, a child's shoe, and a long string of cattle bones scratched with marks.",
            use=["set_flag('rp_tally_taken')"])
m.light(36, 13, "#ffb060", 5, .9, .08)
m.actor("raider_boss", 36, 13, id="rp_krall", name="Krall", team=TEAM, face=2, dialogue="rp_krall", on_death=["set_flag('rp_krall_dead')", "quest_advance('rp_q_leverage', 90)"])
m.actor("raider_bruiser", 38, 17, id="rp_ox", name="Ox", team=TEAM, face=2)
m.prop("scrap_pile", 32, 17); m.prop("barrel", 40, 16)
# ---------------------------------------------------------------- the cage
for x in range(41, 46):
    m.prop("fence_chain", x, 17, see_through=True, name="Cage")
    if x != 43: m.prop("fence_chain", x, 21, see_through=True, name="Cage")
for y in range(18, 21):
    m.prop("fence_chain", 41, y, 1, see_through=True, name="Cage"); m.prop("fence_chain", 45, y, 1, see_through=True, name="Cage")
m.door(43, 21, "metal", lock=50, key="rp_cage_key", name="Cage door", desc="Rebar and chain. The padlock is the only clean thing in Rustpit.",
       use=["set_flag('rp_cage_open')", "quest_advance('rp_q_cage', 20)", "say('The cage door swings open. The woman inside does not move yet. She is watching the yard.', 'quest')"])
m.prop("sack_pile", 44, 18, name="Straw", desc="Bedding, generously speaking.")
m.actor("rp_ilse", 43, 19, id="rp_ilse", face=2, dialogue="rp_ilse",
        on_death=["set_flag('rp_ilse_dead')", "karma_add(-15)", "quest_advance('rp_q_cage', 90)"])
for t in ((43, 22), (42, 22), (44, 22), (43, 23)): m.keep.add(t)
# ---------------------------------------------------------------- the stash
m.building("rp_stash", 13, 36, 6, 6, mat="scrap", floor="concrete", roof="flat_concrete", name="The stash",
           doors=[(18, 39, "metal", {"lock": 45, "name": "Stash door"})])
m.container("safe", 14, 37, items=[["coin", [140, 220]], ["medkit", 2], ["antirad", 2], ["electronics", 3]], loot="rp_strongbox", lock=85, key="rp_strongbox_code", name="Caravan strongbox",
            desc="The pay chest of the Haas caravan from Kreuzweg: steel, with a dial. A brass plate warns that a wrong combination burns the contents. Scratches show somebody tried a crowbar first.",
            use=["set_flag('rp_stash_robbed')", "say('The dial clicks home. The lid comes up on oiled hinges.', 'good')"])
m.container("crate_large", 16, 37, loot="rp_stash", name="Loot crate", use=["set_flag('rp_stash_robbed')"])
m.container("locker", 14, 40, items=[["ammo_9mm", [10, 20]], ["ammo_shells", [4, 8]], ["ammo_rifle", [4, 8]]], name="Ammunition locker", use=["set_flag('rp_stash_robbed')"])
m.container("crate", 16, 40, loot="rp_stash", name="Loot crate", use=["set_flag('rp_stash_robbed')"])
m.light(15, 38, "#ffb060", 4, .6, .1)
m.actor("raider_scav", 20, 40, id="rp_stash_guard", name="Stash guard", team=TEAM, face=0)
m.trigger("rp_stash_alarm", 19, 37, 3, 5, ["say('The stash guard looks at your pockets, then at the open door. He starts yelling.', 'bad')", "sfx('alarm')", "set_flag('rp_alarm')", "start_combat('rustpit')"],
          once=False, **{"if": "flag('rp_stash_robbed') and not flag('rp_alarm') and not check('stealth', 45)"})
# ---------------------------------------------------------------- bunks (north-west)
for x, y, r in ((14, 13, 0), (19, 13, 1), (14, 19, 1), (19, 19, 0)): m.prop("tent", x, y, r, name="Bunk tent")
m.prop("fire_barrel", 17, 17)
m.container("footlocker", 16, 14, loot="raider_common", lock=20, name="Footlocker"); m.container("footlocker", 21, 20, loot="raider_common", name="Footlocker")
m.building("rp_bunks", 23, 10, 7, 5, mat="scrap", floor="wood_planks", roof="gable_rust", name="Bunk shack", doors=[(27, 14, "metal", {"open": True, "name": "Bunk shack door"})], light=(26, 12))
m.prop("bunk", 24, 11); m.prop("bunk", 26, 11, name="Bunk", desc="The top one belongs to whoever won it last. The bottom one smells of whoever lost.")
m.container("footlocker", 24, 13, loot="raider_common", name="Footlocker")
m.prop("table_round", 28, 13, name="Card table", desc="A spool for a table. Somebody has scratched a tally into it: HOOK 31, OX 4, and under that, in another hand, OX CANNOT COUNT.")
m.prop("motorcycle", 22, 17, name="Motorcycle", desc="No tank, no chain, no front wheel. Its owner still polishes it.")
m.actor("raider_gunner", 20, 17, id="rp_bunk_gunner", team=TEAM, wander=2)
# ---------------------------------------------------------------- workshop (south-east)
car(39, 38, name="Car on blocks", desc="Stripped to the frame. Whatever still turned has been sold twice.")
m.prop("workbench", 40, 43, name="Workbench", use=["window('crafting')"]); m.prop("generator", 43, 43, name="Generator", desc="It runs on anything that burns. Today that is cooking fat.")
m.container("crate_large", 45, 40, items=[["scrap_metal", [3, 6]], ["gears", [1, 3]], ["wire", [1, 3]], ["duct_tape", 1]], loot="junk", name="Parts crate")
m.prop("machine_press", 42, 37, name="Car crusher", desc="Half a car is still in it.")
m.prop("barrel_toxic", 45, 44); m.prop("w_floodlight", 38, 41, name="Work light", light=dict(color="#e8f0ff", r=8.0, e=1.25, z=1.5))
# ---------------------------------------------------------------- wrecks: inside along the walls, and the fields outside
car(12, 26, 1, desc="It hides the hole in the fence from the yard. Nobody in Rustpit has wondered why it was parked so carefully.")
m.prop("car_wreck", 12, 33); m.prop("truck_wreck", 21, 44, name="Truck wreck"); m.prop("cargo_container", 29, 44, name="Container", desc="KESTREL 21. Whatever it carried was eaten or burnt long ago.")
m.prop("car_wreck_r", 45, 11)
m.prop("scrap_pile", 43, 13, 1); m.prop("shack_wall_junk", 29, 33, name="Windbreak", desc="Two car bonnets and a door, welded to a bed frame. It keeps the dust out of the soup."); m.prop("shack_wall_junk", 31, 33, name="Windbreak", desc="The other half. Somebody has painted a hearth on it, with a cat.")
car(3, 27, 1); m.prop("car_wreck", 4, 33); m.prop("car_wreck_r", 6, 22)
car(50, 12, 0); m.prop("truck_wreck_r", 52, 36); m.prop("car_wreck", 51, 44); car(18, 2, 0); m.prop("cargo_container", 30, 3); m.prop("car_wreck", 42, 4)
m.prop("truck_wreck", 14, 50); car(30, 50, 0); m.prop("car_wreck_r", 44, 48); m.prop("car_wreck", 2, 14); m.prop("car_wreck_r", 55, 5)
m.container("crate", 5, 31, loot="junk", name="Hidden crate", desc="Tucked under a wheel arch outside the fence. Somebody in Rustpit is skimming.")
m.scatter(["scrap_pile", "scrap_pile", "rubble_pile", "tank_trap", "barrel", "rock_small", "tree_dead", "bush_dry"], 44, (0, 0, 60, 9))
m.scatter(["scrap_pile", "scrap_pile", "rubble_pile", "tank_trap", "barrel", "rock_small", "tree_dead_b", "bush_dry"], 44, (0, 47, 60, 9))
m.scatter(["scrap_pile", "rubble_pile", "tank_trap", "rock_small", "tree_dead", "bush_dry"], 24, (0, 9, 10, 38))
m.scatter(["scrap_pile", "rubble_pile", "tank_trap", "rock_small", "tree_dead", "bush_dry"], 22, (48, 9, 12, 38))
m.scatter(["scrap_pile", "scrap_pile_r", "barrel", "crate", "rubble_pile", "sack_pile"], 22, (11, 10, 36, 36))
m.scatter(["water_puddle", "blood_stain"], 12, (11, 10, 36, 36))
m.scatter(["grass_tuft", "bush_dry"], 40)
# ---------------------------------------------------------------- ways in and out
m.spawn("default", 56, 27); m.spawn("from_world", 57, 27); m.spawn("west", 2, 30)
m.exit(59, 22, 1, 11, "world", name="Track"); m.exit(0, 22, 1, 16, "world", name="Scrap fields")

def route(a, b, forbid=()):
    """True when b can be walked to from a without stepping on the forbidden tiles."""
    blk = m.blocked(); seen = {a}; q = [a]
    while q:
        x, y = q.pop(); o = y & 1
        for n in ((x + 1, y), (x - 1, y), (x - 1 + o, y - 1), (x + o, y - 1), (x - 1 + o, y + 1), (x + o, y + 1)):
            if m.inside(*n) and not blk[n[1]][n[0]] and n not in seen and n not in forbid: seen.add(n); q.append(n)
    return b in seen
gate = {(47, 26), (47, 27), (47, 28)}
if not route((2, 30), (30, 27), gate | {(41, 9)}): print("  ! the hole in the fence does not lead into the yard")
if not route((2, 30), (30, 27), gate | {(10, 30)}): print("  ! the side door does not lead into the yard")
m.save()
