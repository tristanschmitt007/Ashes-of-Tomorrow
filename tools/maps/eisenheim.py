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
m.patches("grass_dry", 34, 2, 5)
m.patches("ash", 16, 2, 4)
m.patches("gravel", 10, 1.5, 3)
m.patches("mud", 5, 1.5, 2.5)
m.fill(24, 19, 15, 15, "cobble")                      # the square
m.blob(31, 26, 9.5, "cobble", .18)
m.road([(39, 27), (65, 27)], "gravel", 3)             # east road to the gate
m.road([(31, 34), (31, 59)], "gravel", 3)             # south road
m.road([(46, 12), (46, 27)], "gravel", 2)             # clinic lane
m.road([(31, 19), (31, 8), (36, 3)], "dirt", 2)       # path to the graves
m.road([(24, 27), (10, 27)], "gravel", 2)             # west lane
m.blob(27.5, 30.5, 2.6, "mud", .3)
# ---------------------------------------------------------------- palisade
m.wall(7, 7, 58, 7, "wood"); m.wall(7, 52, 58, 52, "wood"); m.wall(7, 7, 7, 52, "wood"); m.wall(58, 7, 58, 52, "wood")
for y in (26, 27, 28): m.gap(58, y)                   # east gate
for x in (30, 31, 32): m.gap(x, 52)                   # south gate
for x in (31, 32): m.gap(x, 7)                        # north wicket to the graves
m.prop("sandbags", 59, 24, 1); m.prop("sandbags", 59, 30, 1)
m.prop("fire_barrel", 60, 25)
m.prop("lamp_post", 57, 24); m.prop("lamp_post", 57, 30)
m.prop("sign_post", 61, 30, name="Sign", desc="EISENHEIM. 212 souls. Wash your hands. Somebody has scratched out the number.")
# ---------------------------------------------------------------- the square
m.prop("t_tower", 30, 25, name="Clock tower", desc="The Eisenheim clock, wound every morning by old Brandt for forty years. The hands stand at 03:17.", see_through=False)
m.trigger("clock", 27, 23, 9, 8, ["say('The tower clock has stopped. 03:17.', 'quest')", "sfx('clock_stop')", "set_flag('saw_clock')"])
m.prop("well", 26, 30, name="Well", desc="The town well. The bucket is still wet.", use=["say('You drink. The water is cold and tastes of iron.')", "quench(100)", "sfx('drink')"])
for x, y in ((25, 20), (37, 20), (25, 33), (37, 33)): m.prop("lamp_post", x, y)
m.prop("market_stall", 34, 21, name="Market stall", desc="Turnips, laid out for the morning. Nobody came to buy.")
m.container("crate", 36, 22, items=[["canned_food", 2], ["water_clean", 1]], name="Market crate")
m.prop("market_stall_b", 34, 31, 1)
m.prop("bench", 28, 21); m.prop("bench", 33, 33, 1)
m.prop("notice_board", 27, 19, name="Notice board", text="NOTICES\n\n- Night patrol this week: {name}. Report to the gate at dusk.\n- Clinic hours unchanged. Dr. Hallas asks again that NOBODY drink from the east cistern.\n- The pump house is closed until the Council decides about the noise below. Do not go down. This means you, Jonas.\n- Harvest dance postponed.")
m.prop("wall_clock_post", 38, 24, name="Standing clock", desc="A standing clock from before the war. Stopped. 03:17.")
m.prop("cooking_pot", 29, 32, name="Stew pot", desc="Stew, still warm. Someone was stirring it.")
m.prop("campfire", 30, 32)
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
m.prop("bed", 28, 13); m.prop("table_round", 31, 14, name="Table", desc="Two cups of chicory coffee. Both full, both cold.")
m.prop("chair", 30, 14, solid=False); m.prop("chair", 32, 14, 1, solid=False)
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
m.prop("bed", 50, 32); m.prop("desk", 52, 32); m.container("footlocker", 50, 36, items=[["ammo_shells", 6], ["meat_dried", 2]])
m.prop("radio_set", 52, 36, name="Radio", desc="A home-built receiver. Static, and under the static something like breathing.")
# ---------------------------------------------------------------- the Anvil (meeting hall)
m.building("anvil", 12, 12, 9, 6, mat="wood", floor="wood_planks", roof="gable_rust", name="The Anvil", doors=[(16, 17, "wood", {"open": True})],
           enter=["say('The Anvil. Mugs on every table. One chair lies on its side.')"])
m.prop("counter", 13, 13); m.prop("counter", 15, 13); m.container("shelf", 18, 13, items=[["vodka", 2], ["soup", 1], ["coin", [5, 15]]], name="Bar shelf")
m.prop("table", 14, 15); m.prop("table", 17, 15); m.prop("chair", 13, 15, solid=False); m.prop("chair", 18, 16, 1, solid=False); m.prop("bench", 15, 16, solid=False)
m.light(15, 14, "#ffb060", 6, 1.0, .1); m.light(18, 15, "#ffb060", 4, .7, .1)
# ---------------------------------------------------------------- workshop and pump house
m.building("workshop", 44, 38, 7, 6, mat="scrap", floor="concrete", roof="flat_concrete", name="Workshop", doors=[(50, 41, "metal", {"lock": 30, "name": "Workshop door"})])
m.prop("workbench", 45, 39, name="Workbench", use=["window('crafting')"]); m.prop("machine_press", 48, 39)
m.container("locker", 45, 42, items=[["tool_kit", 1], ["scrap_metal", 4], ["duct_tape", 2], ["ammo_9mm", 10]], name="Tool locker")
m.container("crate_large", 48, 42, items=[["wire", 2], ["gears", 2], ["electronics", 1]], loot="junk")
m.prop("generator", 51, 40, name="Generator", desc="Still running. The fuel gauge reads a quarter.")
m.building("pumphouse", 50, 12, 5, 5, mat="concrete", floor="concrete_cracked", roof="flat_concrete", name="Pump house",
           doors=[(52, 16, "metal", {"key": "pump_key", "lock": 60, "name": "Pump house door", "req_fail": "Chained and padlocked. The Council's seal is unbroken."})],
           enter=["say('The pump is silent. Cold air rises from the hatch in the floor.', 'quest')"])
m.prop("water_pump", 51, 13); m.prop("valve_wheel", 53, 13)
m.prop("hatch_closed", 52, 14, name="Maintenance hatch E-2", desc="A steel hatch stencilled E-2. The bolt has been drawn from below. Something has scraped the paint on this side.",
       use=["sfx('door_metal')", "goto_map('e2_b1', 'from_top')"])
m.prop("fence_chain", 49, 17); m.prop("barrel_toxic", 55, 13)
# ---------------------------------------------------------------- yards, clutter, the edges
m.prop("car_wreck", 61, 20, name="Wreck", desc="It was a wreck before your grandmother was born.")
m.prop("water_tank", 20, 10); m.prop("windmill_small", 54, 44); m.prop("scrap_pile", 52, 46); m.prop("barrel", 43, 44); m.prop("barrel", 44, 45)
m.prop("fence_wood", 19, 29); m.prop("fence_wood", 21, 29); m.prop("crate", 26, 22); m.prop("sack_pile", 24, 34)
m.prop("banner_freecities", 33, 51, name="Trade banner", desc="The Free Cities' caravan mark. Eisenheim paid its dues.")
for x, y in ((33, 3), (35, 2), (37, 4), (39, 2), (41, 3), (36, 5)): m.prop("grave_marker", x, y, name="Grave", desc="A cross made of pipe. The name plate is too weathered to read.")
m.prop("grave_marker", 38, 5, name="Fresh grave", desc="The earth is fresh. The plate says only: 03:17.")
m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 26, (0, 0, 66, 7)); m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 22, (0, 53, 66, 7))
m.scatter(["tree_dead", "tree_dead_b"], 14, (0, 7, 7, 46)); m.scatter(["tree_dead", "tree_pine_sick"], 12, (59, 7, 7, 46))
m.scatter(["rock_small", "rock_large", "rubble_pile", "bush_dry"], 30)
m.scatter(["grass_tuft", "bush_dry", "grass_tuft"], 70)
m.scatter(["barrel", "crate", "scrap_pile", "sack_pile"], 10, (8, 8, 50, 44))
m.scatter(["water_puddle"], 8, (8, 8, 50, 44))
# ---------------------------------------------------------------- the living
m.actor("mara_voss", 47, 17, id="mara_voss", face=3, dialogue="mara")
m.actor("mutant_hound", 34, 4, id="hound1", wander=2); m.actor("mutant_hound", 38, 3, id="hound2", wander=2); m.actor("mutant_hound", 40, 5, id="hound3", wander=2)
# ---------------------------------------------------------------- ways in and out
m.spawn("default", 56, 27); m.spawn("from_world", 62, 27); m.spawn("south", 31, 56); m.spawn("from_hatch", 52, 15)
m.exit(65, 24, 1, 8, "world", name="East road"); m.exit(29, 59, 6, 1, "world", name="South road")
m.save()
