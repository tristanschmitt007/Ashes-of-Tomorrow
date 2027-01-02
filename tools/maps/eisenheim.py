"""Eisenheim: the player's home settlement, found empty at 04:40. Run: python tools/maps/eisenheim.py"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map

m = Map("eisenheim", "Eisenheim", 66, 60, floor="dirt", music="eisenheim", amb="wind", region="iron_basin",
        weather=["overcast", "ash", "fog", "overcast", "rain"], spawn_face=4,
        first_enter=["show_text('Eisenheim, 04:40', 'The patrol was quiet. Too quiet, you think now.\\n\\nThe gate stands open. No watchman on the wall. No smoke from the Anvil\\'s chimney, no dog barking at your boots. The lamps still burn over the square, and every door in Eisenheim is open.\\n\\nNobody is here.')",
                     "quest_set('main_silence', 10)"])
R = m.rng
# ---------------------------------------------------------------- ground
SOIL = ("dirt", "grass_dry", "ash", "mud")
m.patches("grass_dry", 40, 2, 5)
m.patches("ash", 12, 2, 4)
m.patches("gravel", 6, 1.5, 3)
m.fill(24, 19, 15, 15, "cobble")                      # the square
m.blob(31, 26, 9.5, "cobble", .12)
m.road([(39, 27), (65, 27)], "gravel", 3)             # east road to the gate
m.road([(31, 34), (31, 59)], "gravel", 3)             # south road
m.road([(46, 12), (46, 27)], "gravel", 2)             # clinic lane
m.road([(31, 19), (31, 8), (36, 3)], "dirt", 2)       # path to the graves
m.road([(24, 27), (10, 27)], "gravel", 2)             # west lane
# footpaths from every door to the nearest road: a town is its paths
m.road([(16, 18), (16, 27)], "gravel", 1)             # the Anvil
m.road([(29, 18), (29, 19)], "gravel", 1)             # Brandt house
m.road([(18, 34), (22, 34), (22, 28)], "gravel", 1)   # Weaver house
m.road([(38, 43), (38, 45), (33, 45)], "gravel", 1)   # Lindqvist house
m.road([(55, 35), (56, 35), (56, 29)], "gravel", 1)   # Okafor house
m.road([(51, 41), (56, 41), (56, 36)], "gravel", 1)   # workshop
m.road([(52, 17), (52, 25)], "gravel", 1)             # pump house
m.fill(11, 44, 16, 6, "mud")                          # the town's field, ploughed and empty
m.fill(12, 39, 5, 2, "mud")                           # Weaver garden beds
# ---------------------------------------------------------------- palisade
m.wall(7, 7, 58, 7, "wood"); m.wall(7, 52, 58, 52, "wood"); m.wall(7, 7, 7, 52, "wood"); m.wall(58, 7, 58, 52, "wood")
for y in (26, 27, 28): m.gap(58, y)                   # east gate
for x in (30, 31, 32): m.gap(x, 52)                   # south gate
for x in (31, 32): m.gap(x, 7)                        # north wicket to the graves
m.prop("sandbags", 59, 24, 1); m.prop("sandbags", 59, 30, 1)
m.prop("fire_barrel", 60, 25)
m.prop("lamp_post", 57, 25); m.prop("lamp_post", 57, 29)
m.prop("sign_post", 61, 30, name="Sign", desc="EISENHEIM. 212 souls. Wash your hands. Somebody has scratched out the number.")
m.prop("lamp_post", 30, 51); m.prop("lamp_post", 33, 51)
# ---------------------------------------------------------------- the square: the tower in the middle, the market along the north side, the well to the south-west
m.prop("t_tower", 29, 24, name="Clock tower", desc="The Eisenheim clock, wound every morning by old Brandt for forty years. Eighteen metres of brick, and you can see it from the Halden road. The hands stand at 03:17.", see_through=False)
m.trigger("clock", 26, 22, 11, 10, ["say('The tower clock has stopped. 03:17.', 'quest')", "sfx('clock_stop')", "set_flag('saw_clock')"])
m.prop("well", 26, 30, name="Well", desc="The town well. The bucket is still wet.", use=["say('You drink. The water is cold and tastes of iron.')", "quench(100)", "sfx('drink')"])
for x, y in ((24, 19), (38, 19), (24, 33), (38, 33)): m.prop("lamp_post", x, y)
m.prop("t_stall_r", 26, 20, name="Market stall", desc="Turnips, laid out for the morning. Nobody came to buy.")
m.prop("t_stall_r", 34, 20, name="Market stall", desc="Candles, lamp oil, a tray of buttons. The cash tin is open and full.")
m.container("crate", 25, 20, items=[["canned_food", 2], ["water_clean", 1]], name="Market crate")
m.prop("crate_large", 25, 19); m.prop("sack_pile", 33, 20); m.prop("barrel", 33, 21)
m.prop("bench", 26, 32); m.prop("bench", 28, 30, 1)    # at the well: one along its south side, one at its east side
m.fl[30][23] = "dirt"                                  # the tree at the edge of the square stands in its own bed
m.fill(52, 38, 2, 2, "dirt")                           # the foot of Okafor's mast
m.prop("bench", 32, 29)                                # at the foot of the clock tower, back to its wall, beside the notice board
m.prop("notice_board", 30, 29, name="Notice board", text="NOTICES\n\n- Night patrol this week: {name}. Report to the gate at dusk.\n- Clinic hours unchanged. Dr. Hallas asks again that NOBODY drink from the east cistern.\n- The pump house is closed until the Council decides about the noise below. Do not go down. This means you, Jonas.\n- The pump house key hangs behind the bar of the Anvil, as always. Whoever takes it signs for it.\n- Harvest dance postponed.")      # A38 fix: says where the key is
m.prop("wall_clock_post", 38, 24, name="Standing clock", desc="A standing clock from before the war. Stopped. 03:17.")
# the cooking fire of the Anvil, on its forecourt
m.prop("campfire", 13, 21); m.prop("cooking_pot", 14, 21, name="Stew pot", desc="Stew, still warm. Someone was stirring it.")
m.prop("bench", 13, 23); m.prop("bench", 12, 19); m.prop("bench", 10, 21, 1)
m.prop("barrel", 21, 18); m.prop("barrel", 21, 19); m.prop("crate", 20, 18)        # the Anvil's stores by its wall
# ---------------------------------------------------------------- clinic (Tripo exterior, plaster interior)
m.building("clinic", 37, 12, 9, 7, mat="plaster", floor="tiles_clinic", roof="t_clinic", name="Clinic", doors=[(45, 15, "metal", {"open": True, "name": "Clinic door"})],
           enter=["say('The clinic smells of iodine. Something is printing.', 'quest')", "sfx('printer')"])
m.wall(41, 15, 41, 17, "plaster"); m.wall(38, 15, 40, 15, "plaster"); m.door(39, 15, "wood", open=True)
m.prop("t_pc", 38, 13, name="Clinic computer", dialogue="clinic_terminal", desc="The clinic's records machine. The printer is running by itself.",
       light=dict(color="#5aff8a", r=4, e=.9, flicker=.2, z=1.0, always=True))
m.prop("table", 42, 13, name="Table"); m.prop("t_radio", 42, 13, zb=6, solid=False, name="Emergency radio", dialogue="emergency_radio", desc="The clinic's emergency set. Dead for years, they said.")
m.prop("bed_hospital", 43, 16); m.prop("bed_hospital", 43, 17, name="Bed", desc="The blanket is folded back. The pillow is still dented.")
m.prop("iv_stand", 44, 16, solid=False); m.prop("operating_table", 40, 16, 1)
m.container("medical_cabinet", 38, 17, items=[["bandage", 3], ["medkit", 1], ["antirad", 1], ["painkiller", 2]], name="Medicine cabinet")
m.container("medical_cabinet", 40, 13, items=[["bandage", 2], ["antibiotics", 1], ["stim", 1]], name="Medicine cabinet", lock=25)
m.prop("lamp_floor", 44, 13)
# ---------------------------------------------------------------- homes
m.building("home", 20, 21, 6, 7, mat="brick", floor="wood_planks", roof="t_house", name="Your house", doors=[(25, 25, "wood", {"open": True})])
m.prop("bed", 21, 22, name="Your bed", desc="You have not slept in it tonight.", use=["rest(8)"])
m.container("footlocker", 21, 26, items=[["ammo_9mm", 12], ["bandage", 2], ["coin", 35], ["canned_food", 1], ["photo_family", 1]], name="Your footlocker")
m.prop("table", 23, 24); m.prop("chair", 23, 23, solid=False); m.prop("stove", 24, 22)
m.light(22, 24, "#ffc070", 5, .9, .05)
m.building("house_n", 27, 12, 7, 6, mat="brick", floor="wood_planks", roof="t_houseb", name="Brandt house", doors=[(29, 17, "wood", {"open": True})])
m.prop("bed", 28, 13); m.prop("table_round", 31, 15, name="Table", desc="Two cups of chicory coffee. Both full, both cold.")
m.prop("chair", 30, 15, solid=False); m.prop("chair", 32, 15, 1, solid=False)
m.container("shelf", 32, 13, items=[["book_clockwork", 1], ["vodka", 1]], name="Shelf")
m.prop("wall_clock_post", 28, 16, name="Clock", desc="Brandt's own clock, the one he sets the tower by. 03:17.")
m.light(30, 15, "#ffc070", 5, .9, .05)
m.building("house_w", 12, 30, 6, 7, mat="brick", floor="wood_planks", roof="t_house", name="Weaver house", doors=[(17, 34, "wood", {"open": True})])
m.prop("bunk", 13, 31); m.prop("table", 15, 32, name="Table", desc="A child's drawing: stick people holding hands around a door in the ground. The door is coloured black.")
m.container("crate", 13, 35, items=[["cloth", 3], ["bread", 1]]); m.prop("sack_pile", 15, 35)
m.light(14, 33, "#ffb060", 5, .8, .08)
m.building("house_s", 36, 37, 7, 6, mat="brick", floor="wood_planks", roof="t_houseb", name="Lindqvist house", doors=[(38, 42, "wood", {"open": True})])
m.prop("bed", 37, 38); m.prop("stove", 41, 38); m.prop("table", 39, 40)
m.container("locker", 41, 41, items=[["knife", 1], ["leather", 2], ["coin", [8, 20]]], lock=20, name="Locker")
m.light(39, 39, "#ffc070", 5, .8, .05)
m.building("house_e", 49, 31, 6, 7, mat="brick", floor="wood_planks", roof="t_house", name="Okafor house", doors=[(54, 35, "wood", {"open": True})])
m.prop("bed", 50, 32); m.prop("desk", 52, 32); m.prop("chair", 53, 33, solid=False); m.container("footlocker", 50, 36, items=[["ammo_shells", 6], ["meat_dried", 2]])
m.prop("radio_set", 52, 36, name="Radio", desc="A home-built receiver. Static, and under the static something like breathing.")
# ---------------------------------------------------------------- the Anvil (meeting hall)
m.building("anvil", 12, 12, 9, 6, mat="wood", floor="wood_planks", roof="gable_rust", name="The Anvil", doors=[(16, 17, "wood", {"open": True})],
           enter=["say('The Anvil. Mugs on every table. One chair lies on its side.')"])
m.prop("counter", 13, 13); m.prop("counter", 15, 13); m.container("shelf", 18, 13, items=[["pump_key", 1], ["vodka", 2], ["soup", 1], ["coin", [5, 15]]], name="Bar shelf",      # A38 fix: nobody gave the pump house key
            desc="Bottles, a soup tin, the cash mug. On a nail beside them hangs the Council's key ring.")
m.prop("table", 14, 15); m.prop("table", 17, 15); m.prop("chair", 13, 15, solid=False); m.prop("chair", 18, 16, 1, solid=False); m.prop("bench", 15, 16, solid=False)
m.light(15, 14, "#ffb060", 6, 1.0, .1); m.light(18, 15, "#ffb060", 4, .7, .1)
# ---------------------------------------------------------------- workshop and pump house
m.building("workshop", 44, 38, 7, 6, mat="scrap", floor="concrete", roof="flat_concrete", name="Workshop", doors=[(50, 41, "metal", {"lock": 30, "name": "Workshop door"})])
m.prop("workbench", 45, 39, name="Workbench", use=["window('crafting')"]); m.prop("machine_press", 48, 39)
m.container("locker", 45, 42, items=[["tool_kit", 1], ["scrap_metal", 4], ["duct_tape", 2], ["ammo_9mm", 10]], name="Tool locker")
m.container("crate_large", 48, 42, items=[["wire", 2], ["gears", 2], ["electronics", 1]], loot="junk")
m.building("pumphouse", 50, 12, 5, 5, mat="concrete", floor="concrete_cracked", roof="flat_concrete", name="Pump house",
           doors=[(52, 16, "metal", {"key": "pump_key", "lock": 60, "name": "Pump house door",      # A38 fix: req shows req_fail, which names the key's place
                   "req": "has_item('pump_key') or skill('lockpicking') + 20 * int(has_item('lockpick')) >= 60",
                   "req_fail": "Chained and padlocked. The Council's seal is unbroken. The Council keeps its key behind the bar of the Anvil. [Or: Lockpicking 60]"})],
           enter=["say('The pump is silent. Cold air rises from the hatch in the floor.', 'quest')"])
m.prop("water_pump", 51, 13); m.prop("valve_wheel", 53, 13)
m.prop("hatch_closed", 52, 14, name="Maintenance hatch E-2", desc="A steel hatch stencilled E-2. The bolt has been drawn from below. Something has scraped the paint on this side.",
       use=["sfx('door_metal')", "goto_map('e2_b1', 'from_top')"])
# ---------------------------------------------------------------- yards and work places: everything stands where somebody would have put it
# pump house compound: chain-link, sealed by the Council
m.fence(48, 10, 56, 10, "fence_chain"); m.fence(48, 11, 48, 18, "fence_chain"); m.fence(56, 11, 56, 18, "fence_chain")
m.fence(49, 18, 55, 18, "fence_chain", gaps=[(52, 18)])
m.prop("barrel_toxic", 55, 12); m.prop("barrel_toxic", 55, 13)
# water tower behind the Anvil, the town's spare water
m.prop("water_tank", 21, 10); m.prop("barrel", 23, 11); m.prop("barrel", 24, 11)
# Weaver garden: fenced beds south of the house
m.yard(11, 38, 8, 5, gaps=[(18, 40)])
m.prop("sack_pile", 12, 41); m.prop("crate", 13, 41); m.prop("barrel", 17, 39)
# the town field in the south-west, fenced against the hounds
m.yard(10, 43, 18, 8, gaps=[(27, 46), (27, 47)])
m.prop("tent", 24, 44, name="Field tent", desc="Hoes, a seed drill, a water bottle left in the shade."); m.prop("sack_pile", 23, 47); m.prop("sack_pile", 24, 47); m.prop("crate", 25, 47)
# what grows there (tools/art_field.py): rows of four metres
ROWS = {"bare": ("Ploughed earth", "Turned twice, and turned again. Two years in three it gives nothing back."), "seed": ("Seedlings", "Turnips, as big as a thumbnail. Somebody has counted them: there is a notched stick at the end of the row."),
        "turnip": ("Turnips", "Eisenheim turnips. They taste of iron and keep until spring, which is all anybody asks of them."), "potato": ("Potatoes", "Potato plants, earthed up by hand.")}
def row(k, x, y): m.prop("fl_%s_x" % k, x, y, name=ROWS[k][0], desc=ROWS[k][1], flat=True, solid=False, lint=False)
for y, r in ((44, ("bare", "seed", "seed")), (45, ("turnip", "turnip", "bare")), (46, ("turnip",) * 3), (47, ("bare",) * 3), (48, ("seed", "seed", "bare")), (49, ("potato",) * 3)):
    for i, k in enumerate(r): row(k, 11 + 4 * i, y)
m.prop("fl_scarecrow", 22, 45, name="Scarecrow", desc="Old Weaver's coat, a respirator from the clinic, and straw. There have been no crows here for sixty years. The children say it is for the hounds.", lint=False)
row("turnip", 12, 39); row("potato", 12, 40)
# Lindqvist house: rain barrel and firewood by the wall
m.prop("barrel", 43, 38); m.prop("crate", 43, 39)
# Okafor house: the radio mast he built
m.prop("radio_mast", 52, 38, name="Radio mast", desc="Okafor's mast, guyed with fence wire. He said he could hear Halden on a clear night.", lint=False)      # in his yard, off the road
# workshop yard: scrap, the truck nobody could fix, the wind pump
m.prop("generator", 51, 42, name="Generator", desc="Still running. The fuel gauge reads a quarter.")      # against the workshop wall, by its door
m.prop("truck_wreck", 44, 46, name="Truck", desc="The workshop's eternal project. The bonnet is up. The tools are still laid out on the wing.")
m.prop("scrap_pile", 44, 44); m.prop("scrap_pile", 47, 44); m.prop("barrel", 51, 44); m.prop("barrel", 52, 44); m.prop("crate_large", 51, 46)
m.prop("windmill_small", 54, 45); m.prop("cargo_container", 36, 48, name="Store container", desc="The winter store. Padlocked, and the padlock is where it should be.")
# outside the east gate: the wreck that has always been there
m.prop("t_car", 60, 21, name="Wreck", desc="It was a wreck before your grandmother was born.")
# the graveyard north of the wall, in rows behind its fence
m.yard(32, 1, 13, 6, gaps=[(35, 6), (36, 6), (37, 6)])
m.row("grave_marker", 34, 2, 2, 0, 5, name="Grave", desc="A cross made of pipe. The name plate is too weathered to read.")
m.row("grave_marker", 34, 4, 2, 0, 2, name="Grave", desc="A cross made of pipe. The name plate is too weathered to read.")
m.prop("grave_marker", 40, 4, name="Fresh grave", desc="The earth is fresh. The plate says only: 03:17.")
m.row("grave_marker", 42, 4, 2, 0, 1, name="Grave", desc="A cross made of pipe. The name plate is too weathered to read.")
# trees people left standing: by the well, along the lanes, one in every yard
for x, y in ((23, 30), (11, 25), (20, 31), (44, 21), (47, 31), (40, 45), (56, 47), (9, 9), (25, 9), (36, 9), (47, 9), (56, 9), (9, 36), (34, 36)):
    if m.free(x, y): m.prop("tree_dead" if (x + y) % 3 else "tree_pine_sick", x, y)
# the wild edge outside the wall: dead wood, stone, scrub
for x in range(47, 55):                                # the hounds' clearing in the north wood, and the way out of it, stay open
    for y in range(1, 9): m.keep.add((x, y))
m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 30, (0, 0, 66, 7), floors=SOIL); m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 26, (0, 53, 66, 7), floors=SOIL)
m.scatter(["tree_dead", "tree_dead_b"], 16, (0, 7, 7, 46), floors=SOIL); m.scatter(["tree_dead", "tree_pine_sick"], 14, (59, 7, 7, 46), floors=SOIL)
for rect in ((0, 0, 66, 7), (0, 53, 66, 7), (0, 7, 7, 46), (59, 7, 7, 46)):
    m.scatter(["rock_small", "rock_large", "rubble_pile", "bush_dry", "bush_dry"], 12, rect, floors=SOIL)
# scrub and weeds inside the wall, only on soil, never on the paths
m.scatter(["bush_dry"], 22, (8, 8, 50, 44), floors=SOIL)
m.scatter(["grass_tuft"], 110, floors=SOIL)
m.scatter(["water_puddle"], 5, (8, 8, 50, 44), floors=("gravel", "dirt", "mud"))
# ---------------------------------------------------------------- the living
m.actor("mara_voss", 47, 17, id="mara_voss", face=3, dialogue="mara")
m.actor("mutant_hound", 49, 3, id="hound1", wander=2); m.actor("mutant_hound", 52, 2, id="hound2", wander=2); m.actor("mutant_hound", 51, 5, id="hound3", wander=2)
# ---------------------------------------------------------------- ways in and out
m.spawn("default", 56, 27); m.spawn("from_world", 62, 27); m.spawn("south", 31, 56); m.spawn("from_hatch", 52, 15)
m.spawn("from_drain", 38, 31); m.spawn("outfall", 36, 55); m.spawn("from_workshop", 47, 40)      # the ways out of the drains (data/map_adds/sewer.json)
m.exit(65, 24, 1, 8, "world", name="East road"); m.exit(29, 59, 6, 1, "world", name="South road")
# The lane along the north edge, past the graveyard fence, is the hounds' short way round to the north-west corner of
# the wall (33 steps instead of 70 by the east road): whatever the wild edge scattered into it is taken out again.
# tests/t_rules_throw.gd waits for them on the town side of the wall and fails when they cannot come.
LANE = {(x, 0) for x in range(28, 49)} | {(x, y) for x in (45, 46) for y in range(0, 7)}
m.props = [p for p in m.props if not (p.get("_sc") and p["prop"] != "grass_tuft" and (p["x"], p["y"]) in LANE)]
import buildings
buildings.orient_map(m, quiet=True)      # furniture turns its back to the wall it stands at
m.save()
