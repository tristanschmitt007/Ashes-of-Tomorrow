"""Kreuzweg: walled market town in the ruin of a motorway junction, 70 km east of Eisenheim.
Run: ~/tools/venv/bin/python tools/maps/kreuzweg.py [--ascii]"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map

m = Map("kreuzweg", "Kreuzweg", 70, 64, floor="dirt", music="settlement", amb="town_day", region="iron_basin",
        weather=["overcast", "clear", "ash", "overcast", "rain", "fog"], spawn_face=2,
        first_enter=["show_text('Kreuzweg', 'Two motorways crossed here once. One of them still does; the other lies broken across it like a felled tree, and in the angle of the wreck somebody has built a town out of crash barriers, containers and stubbornness.\\n\\nSmoke from a dozen chimneys. A hammer on iron. A dog, a quarrel, a child laughing at something.\\n\\nYou stand on the cracked asphalt and listen to it for a while. After Eisenheim you had started to wonder whether anybody was left at all.')",
                     "discover('kreuzweg')"])
import random
m.rng = random.Random(1313)      # maplib seeds from hash(id), which changes per process; keep this map reproducible
THEFT = ["add_num('kw_thefts', 1)", "karma_add(-1)", "say('Nobody saw you. You think.', 'dim')"]

# ---------------------------------------------------------------- ground
m.patches("grass_dry", 30, 2, 5)
m.patches("ash", 18, 2, 4)
m.patches("gravel", 14, 1.5, 3)
m.patches("mud", 6, 1.5, 2.5)
m.blob(35, 32, 8.5, "cobble", .12)                     # market square around the crossing
m.fill(32, 0, 7, 21, "concrete_cracked")               # the fallen overpass deck, north of the crossing
m.patches("rubble", 9, 1.2, 2.4, rect=(31, 0, 9, 20))
m.blob(55, 12, 4.5, "ash", .2)                         # the Cinder (chapel corner)
m.fill(43, 38, 18, 9, "gravel")                        # caravan yard
m.patches("dirt", 6, 1.5, 3, rect=(43, 38, 18, 9))
m.fill(38, 49, 24, 7, "mud")                           # back alley and the dead strip under the south wall
m.fill(21, 37, 4, 8, "mud")   # turnip beds
m.road([(9, 19), (61, 19)], "gravel", 2)               # north lane
m.road([(19, 19), (19, 30)], "gravel", 2)              # inn lane
m.road([(48, 19), (48, 30)], "gravel", 2)              # toll lane
m.road([(19, 35), (19, 52)], "gravel", 2)              # west quarter lane
m.road([(50, 35), (50, 38)], "gravel", 4)              # yard entrance
m.road([(0, 32), (69, 32)], "asphalt", 5)              # the motorway that still stands
m.road([(35, 21), (35, 63)], "asphalt", 5)             # south ramp of the fallen one
m.road([(0, 46), (4, 58), (24, 63)], "asphalt", 3, keep=False)   # a slip road going nowhere
m.patches("concrete_cracked", 16, 1, 2.2, only=["asphalt"])
m.patches("gravel", 8, 1, 1.8, only=["asphalt"])

m.fill(38, 35, 6, 10, "cobble"); m.fill(55, 27, 5, 3, "gravel")      # under the market

# ---------------------------------------------------------------- the wall: crash barriers, scrap and concrete
m.wall(7, 7, 62, 7, "scrap"); m.wall(7, 56, 62, 56, "scrap"); m.wall(7, 7, 7, 56, "scrap"); m.wall(62, 7, 62, 56, "scrap")
m.wall(7, 27, 7, 37, "concrete"); m.wall(62, 27, 62, 37, "concrete"); m.wall(30, 56, 40, 56, "concrete"); m.wall(30, 7, 40, 7, "concrete")
for y in (31, 32, 33): m.gap(7, y); m.gap(62, y)       # west and east gate
for x in (34, 35, 36): m.gap(x, 56)                    # south gate
m.prop("gate_big_open_r", 7, 31, solid=False, name="West gate", desc="Two leaves of welded crash barrier on truck hinges. They close at dusk for wagons, never quite for people.")
m.prop("gate_big_open_r", 62, 31, solid=False, name="East gate", desc="The Dreistrom road starts here. Three weeks by wagon, if the Salt Kingdoms are in a good mood.")
# the overpass: one pier stands, the rest came down (pieces of tools/art_crossing.py)
OVER = dict(lint=False, solid=True)
m.prop("br_deck_a", 32, 8, name="Fallen overpass", desc="The other motorway. It came down in the second winter, in one night, and has been the north wall's best neighbour since: nobody brings a wagon over it.", **OVER)
m.prop("br_pier_a", 34, 16, name="Bridge pier", desc="The only pier that still stands. It holds up two metres of road that lead from nothing to nothing. Pigeons have the lease.", **OVER)
m.prop("br_drum_x", 36, 16, name="Broken pier", desc="A length of column, thick as a wine cask for giants. The reinforcing was cut off it long ago by somebody with patience and a hacksaw.", **OVER)
m.prop("br_deck_b", 32, 0, name="Fallen overpass", desc="Forty metres of this used to be in the air. The white line still knows where it was going.", **OVER)
m.prop("br_pier_b", 34, 5, name="Bridge pier", desc="Snapped off at head height. The bars stick out of it like straw out of a doll.", **OVER)
m.prop("rubble_large", 38, 9); m.prop("rubble_pile", 31, 17); m.prop("tank_trap", 33, 20); m.prop("tank_trap", 37, 20)
m.prop("t_car_r", 39, 2, name="Wreck", desc="It went over the edge with the bridge. The driver's door is still locked.")
m.container("footlocker", 36, 14, items=[["tool_kit", 1], ["duct_tape", 2], ["ammo_9mm", [6, 14]]], loot="junk", lock=30, name="Buried toolbox",
            desc="A road crew's toolbox, half under the fallen deck.")
m.prop("sign_post", 36, 21, name="Sign", desc="DANGER. FALLING CONCRETE. Underneath, in chalk: 'it already fell, Otto'.")

# ---------------------------------------------------------------- gates
m.prop("sandbags_r", 5, 29); m.prop("sandbags_r", 5, 34); m.prop("fire_barrel", 6, 30); m.prop("lamp_post", 8, 29); m.prop("lamp_post", 8, 35)
m.prop("banner_freecities", 6, 35, name="Trade banner", desc="The scales and river of the Free Cities. Under it a painted board: TOLL 5 TOKENS A HEAD. ANIMALS HALF. LIES DOUBLE.")
m.prop("sign_post", 4, 35, name="Sign", desc="KREUZWEG. Market every day the clock says so. No shooting inside the barriers.")
m.prop("tank_trap", 3, 29); m.prop("tank_trap", 2, 35)
m.prop("sandbags_r", 64, 29); m.prop("sandbags_r", 64, 34); m.prop("fire_barrel", 63, 35); m.prop("lamp_post", 59, 29); m.prop("lamp_post", 60, 35)
m.prop("sandbags", 32, 58); m.prop("sandbags", 37, 58); m.prop("fire_barrel", 38, 57); m.prop("lamp_post", 32, 52); m.prop("lamp_post", 38, 51)
m.prop("t_car_r", 66, 36, name="Wreck", desc="Stripped to the shell generations ago. Somebody grows onions in the engine bay.")
m.prop("truck_wreck", 12, 2, name="Wreck"); m.prop("t_car", 22, 59, name="Wreck", desc="A family car on the slip road, pointing away from the city. They nearly made it.")
m.container("crate", 27, 60, loot="junk", name="Trunk litter")
m.prop("car_wreck", 64, 14, name="Wreck"); m.prop("tank_trap", 66, 29)

# ---------------------------------------------------------------- market square
for x, y in ((30, 26), (42, 38), (32, 38), (32, 29), (38, 29)): m.prop("lamp_post", x, y)
m.prop("wall_clock_post", 40, 29, id="kw_toll_clock", name="Toll clock", dialogue="kw_toll_clock",
       desc="A pre-war station clock on an iron post, in a cage of welded mesh. Every toll, contract and market hour in Kreuzweg is stamped by it. It is running.")
m.prop("banner_freecities", 41, 28, name="Toll banner", desc="Free Cities Toll Station Nine. 'Fair weight, fair time.'")
m.prop("notice_board", 44, 28, name="Notice board", text="TOLL STATION NINE - NOTICES\n\n- The Haas caravan (six wagons, Eisenheim run) is OVERDUE. Anyone with news: the caravan yard, ask for Bruno.\n- By order of the Tollmaster: the clock was NOT wrong on the 14th. Stop asking.\n- Lt. Stahl of the Iron Directorate buys a hot meal for any able adult who will hear him out. The Toll Station takes no position.\n- The Children of Ash hold vigil at the north-east corner at dusk. The Toll Station takes no position on that either.\n- Lost: one goat, answers to 'Minister'.")
m.stall("sausage", 39, 36, "red", name="Marta's kitchen", desc="Turnip soup, flat bread, and something on a stick that Marta declines to name.")
m.prop("cooking_pot", 38, 37, name="Soup pot", desc="It has been simmering since before the last toll master. Marta just adds water.")
m.stall("tinker", 56, 27, "rust", name="Tinker's stall", desc="Pots, pans, a tray of spectacles with one lens each. The tinker is at lunch. The tinker is always at lunch.")
m.container("crate", 59, 28, items=[["scrap_metal", 2], ["wire", 1]], loot="junk", name="Tinker's scrap crate", desc="A hand-lettered card: 'take what you like, it is all broken'.")
m.prop("table", 29, 36, id="kw_recruit_table", name="Recruiting table", desc="A folding table, a stack of forms weighted down with a bayonet, a tin of boiled sweets for the children.", **{"if": "not flag('kw_stahl_gone')"})
m.prop("banner_directorate", 28, 36, name="Directorate pennant", desc="Black and iron grey. ORDER REMEMBERS.", **{"if": "not flag('kw_stahl_gone')"})
m.prop("banner_directorate", 9, 30, id="kw_banner_dir", name="Directorate banner", desc="It went up over the west gate the morning after the muster.", **{"if": "flag('kw_town_directorate')"})
m.prop("banner_ash", 33, 29, id="kw_banner_ash", name="Ash banner", desc="The cinder-and-hand of the Children. Somebody has hung paper prayers on the pole.", **{"if": "flag('kw_town_ash')"})
m.prop("bench", 30, 34, solid=False); m.prop("bench_r", 38, 26, solid=False); m.prop("barrel", 42, 35); m.prop("crate", 31, 36); m.prop("bench", 26, 28, solid=False); m.prop("barrel", 31, 28)      # the bench stands against the inn wall, beside the door
m.stall("empty", 38, 41, "green", "y", name="Empty stall", desc="Reserved for the Eisenheim turnip sellers. Their chalk mark is three weeks old.", lamp=False)

# ---------------------------------------------------------------- north-west: homes, inn, bunkhouse
m.building("kw_home_a", 10, 11, 6, 5, mat="wood", floor="wood_planks", roof="t_fachwerkb", name="Weigand house", doors=[(12, 15, "wood", {"lock": 20})])
m.prop("bed", 11, 12); m.prop("stove", 14, 12); m.prop("table_round", 14, 14); m.prop("chair", 13, 14, solid=False)
m.container("footlocker", 11, 14, items=[["cloth", 2], ["bread", 1], ["coin", [6, 14]]], name="Footlocker", use=THEFT)
m.light(13, 13, "#ffc070", 5, .9, .05)
m.building("kw_home_b", 18, 10, 7, 6, mat="brick", floor="wood_planks", roof="t_houseb", name="Oster house", doors=[(20, 15, "wood")])
m.prop("bed", 19, 11); m.prop("bed", 19, 13); m.prop("table", 22, 13, name="Table", desc="Three bowls, three spoons, a slate with sums on it. Someone is learning long division and resenting it.")
m.prop("chair", 22, 12, solid=False); m.prop("stove", 23, 11); m.prop("shelf", 23, 14, name="Shelf", desc="Preserves, labelled in a careful hand. Not yours.")
m.light(22, 13, "#ffc070", 5, .9, .05)
m.building("kw_home_c", 26, 11, 6, 5, mat="wood", floor="wood_planks", roof="t_fachwerkb", name="Old Hartmann's house", doors=[(28, 15, "wood", {"lock": 15})])
m.prop("bed", 27, 12); m.prop("table_round", 30, 12, name="Table", desc="A toll collector's cap from before the war, brushed and set exactly in the middle of the table.")
m.container("shelf", 30, 14, items=[["vodka", 2], ["coin", [4, 10]], ["book_clockwork", 1]], name="Shelf", use=THEFT)
m.light(29, 13, "#ffb060", 4, .8, .08)
m.building("kw_bunkhouse", 10, 22, 7, 5, mat="wood", floor="wood_planks", roof="gable_rust", name="Slip Road bunkhouse", doors=[(13, 26, "wood", {"open": True})],
           enter=["say('Six bunks, one stove, the smell of other people\\'s boots.')"])
m.prop("bunk", 11, 23); m.prop("bunk", 14, 23, name="Bunk", desc="Made with military corners. A grey greatcoat hangs at the foot.")
m.prop("bunk", 11, 25, name="Bunk", desc="The inn's guest bunk. Otto Ramm rents it by the night.")
m.container("footlocker", 15, 25, items=[["kw_enlist_papers", 1], ["ammo_9mm", 12], ["coin", [20, 35]], ["painkiller", 1]], lock=40, name="Grey footlocker",
            desc="Directorate issue, stencilled STAHL V. The padlock is newer than the box.", use=["set_flag('kw_stahl_box')", "karma_add(-1)"])
m.prop("stove", 15, 23); m.light(13, 24, "#ffb060", 5, .8, .1)
m.building("kw_inn", 21, 22, 9, 6, mat="brick", floor="wood_planks", roof="gable_rust", name="The Slip Road", doors=[(25, 27, "wood", {"open": True, "name": "Inn door"})],
           enter=["say('The Slip Road. Wood smoke, onion, wet wool. Conversations stop, look you over, and start again a little quieter.')"])
m.prop("shelf", 22, 23, name="Bar shelf", desc="Bottles with hand-written labels: POTATO. ALSO POTATO. GUEST."); m.prop("stove", 28, 23)
m.prop("counter", 23, 24); m.prop("counter", 25, 24)
m.prop("table", 22, 26); m.prop("chair", 24, 26, solid=False); m.prop("table_round", 28, 25); m.prop("chair", 27, 25, solid=False); m.prop("chair_r", 28, 26, solid=False)
m.light(24, 25, "#ffb060", 6, 1.0, .1); m.light(27, 24, "#ffb060", 4, .7, .1)
m.prop("sign_post", 24, 28, name="Inn sign", desc="A motorway exit sign, repainted: THE SLIP ROAD. BEDS. SOUP. NO CREDIT, NO PROPHETS BEFORE NOON.")
m.prop("barrel", 21, 28); m.prop("barrel", 22, 29); m.prop("bench", 22, 21, solid=False)
m.prop("lamp_post", 17, 20); m.prop("lamp_post", 17, 28)

# ---------------------------------------------------------------- north-east: medic, chapel corner, toll office, store
m.building("kw_medic", 40, 11, 6, 5, mat="plaster", floor="tiles_clinic", roof="t_fachwerkb", name="Dr. Falk's practice", doors=[(42, 15, "wood", {"open": True})],
           enter=["say('Carbolic and boiled linen. A sign: NO WEAPONS ON THE TABLE. NO TABLE ON THE WEAPONS.')"])
m.prop("bed_hospital", 41, 12); m.prop("iv_stand", 43, 12, solid=False)
m.container("medical_cabinet", 44, 12, items=[["antibiotics", 1], ["medkit", 1], ["painkiller", 2], ["stim", 1]], lock=35, name="Dispensary cabinet",
            desc="Locked. The doctor counts what is in it every evening.", use=["set_flag('kw_stole_medic')"] + THEFT)
m.prop("lamp_floor", 44, 14)
m.building("kw_toll", 39, 22, 7, 6, mat="concrete", floor="concrete", roof="flat_concrete", name="Toll Station Nine", doors=[(42, 27, "metal", {"open": True, "name": "Toll office door"})],
           enter=["say('The toll office. Ledgers to the ceiling, every spine dated. A rubber stamp hangs on a chain like a relic.')"])
m.prop("desk", 41, 24, name="Tollmaster's desk", desc="Ink, sand, stamp, scales. And the day book for 14 October, open, with one line ruled through in red.")
m.container("safe", 40, 23, id="kw_toll_safe", items=[["coin", [220, 280]]], lock=55, name="Toll strongbox",
            desc="The week's tolls for Dreistrom. A lead seal with the scales on it hangs from the handle.", use=["set_flag('kw_robbed_toll')", "karma_add(-3)", "say('The lead seal breaks with a small, final sound.', 'bad')"])
m.prop("shelf", 44, 23, name="Day books", text="TOLL STATION NINE - DAY BOOK, 14 OCTOBER\n\n02:50  Wagon, 1 (salt). 5 tokens. Stamp.\n03:05  Foot, 2. 10 tokens. Stamp.\n03:16  Foot, 1. 5 tokens. Stamp.\n03:17  -----  (ruled through in red; in the margin, in the Tollmaster's hand: 'CLOCK. See apprentice.')\n03:18  -----\n03:19  Foot, 1. 5 tokens. Stamp.\n\nBetween 03:17 and 03:18 the night clerk has written, very small: 'I counted. It was sixty-one.'")
m.prop("lamp_floor", 44, 26); m.prop("chair", 42, 25, solid=False)
m.building("kw_store", 50, 22, 7, 6, mat="brick", floor="wood_planks", roof="t_houseb", name="Lindner's Sundries", doors=[(52, 27, "wood", {"open": True})],
           enter=["say('Shelves to the rafters: rope, lamp oil, boots in pairs and boots in singles. Everything has a price tag. Some have two.')"])
m.prop("counter", 52, 25); m.prop("counter", 54, 25); m.prop("shelf", 55, 23); m.prop("shelf", 51, 23); m.prop("sack_pile", 55, 26)
m.container("crate_large", 54, 26, items=[["canned_food", 3], ["lockpick", 1], ["duct_tape", 1]], lock=30, name="Stock crate", desc="Nailed shut and tagged LINDNER.", use=["set_flag('kw_stole_store')"] + THEFT)
m.light(53, 25, "#ffc070", 6, .9, .05)
m.prop("sign_post", 54, 28, name="Shop sign", desc="LINDNER'S SUNDRIES. If we do not have it, you do not need it. If you need it anyway, ask.")
# the Cinder: chapel corner of the Children of Ash
m.prop("campfire", 55, 12, id="kw_cinder", name="The Cinder", desc="A fire the Children have not let go out since they came to Kreuzweg. They feed it a pinch of grey dust at dusk; it burns green for a breath.", **{"if": "not flag('kw_vesna_gone')"})
m.prop("crater", 55, 12, id="kw_cold_hearth", name="Cold hearth", desc="A ring of blackened stones. They took the fire with them, in a clay pot.", **{"if": "flag('kw_vesna_gone')"})
m.prop("banner_ash", 53, 10, name="Ash banner", desc="A hand rising out of a cinder. The cloth has been burnt at the edges on purpose.")
m.prop("banner_ash", 58, 10); m.prop("bench", 53, 14, solid=False); m.prop("bench", 56, 14, solid=False); m.prop("bench_r", 58, 12, solid=False)
m.prop("tent", 58, 15, name="Pilgrim tent"); m.prop("bone_pile", 52, 12); m.prop("mushroom_glow", 57, 9); m.prop("mushroom_glow", 60, 11)
m.container("footlocker", 51, 14, items=[["kw_ash_letter", 1], ["coin", [25, 45]], ["antirad", 1]], lock=35, name="Reliquary chest",
            desc="Blackened wood, bound in wire. The Children keep their offerings in it.", use=["set_flag('kw_vesna_box')", "karma_add(-1)"])
m.prop("lamp_post", 49, 17); m.prop("lamp_post", 46, 20); m.prop("lamp_post", 58, 20)
m.prop("water_tank", 47, 10, name="Cistern", desc="Rain off the overpass, filtered through sand and optimism."); m.prop("crate", 46, 14); m.prop("barrel", 51, 20)

# ---------------------------------------------------------------- south-west: homes, gardens, gunsmith, clock shop
for y, k, n, d in ((37, "potato", 0, 0), (38, "potato", 0, 0), (39, "turnip", 1, 1), (40, "bare", 2, 2), (41, "turnip", 1, 1), (42, "turnip", 1, 1), (43, "seed", 3, 3)):      # tools/art_field.py
    m.prop("fl_%s_x" % k, 21, y, name=("Potatoes", "Turnips", "Ploughed earth", "Seedlings")[n], desc=("Potato plants, earthed up by hand.", "Kreuzweg turnips. Smaller than the Eisenheim sort, and according to Marta, ruder.", "Turned twice, and turned again. Two years in three it gives nothing back.", "Turnips, as big as a thumbnail. Somebody has counted them: there is a notched stick at the end of the row.")[d], flat=True, solid=False, lint=False)
m.building("kw_home_d", 10, 37, 6, 7, mat="brick", floor="wood_planks", roof="t_house", name="Dietz quarters", doors=[(15, 41, "wood", {"lock": 25})])
m.prop("bed", 11, 38); m.prop("bunk", 11, 42); m.prop("table", 13, 40, name="Table", desc="A disassembled rifle on an oilcloth, every part in its place, and a child's wooden horse standing guard over it.")
m.container("locker", 14, 38, items=[["ammo_rifle", 8], ["bandage", 2], ["coin", [10, 20]]], name="Locker", use=THEFT)
m.light(13, 40, "#ffc070", 5, .9, .05)
m.building("kw_home_e", 11, 46, 5, 6, mat="wood", floor="wood_planks", roof="t_fachwerk", name="Marta's house", doors=[(15, 49, "wood")])
m.prop("bed", 12, 47); m.prop("stove", 12, 50); m.prop("table_round", 13, 49, name="Table", desc="A place laid for one who is not here: bowl, spoon, a folded teamster's scarf.")
m.container("crate", 14, 50, items=[["bread", 2], ["soup", 1], ["meat_dried", 1]], name="Larder crate", use=THEFT)
m.light(13, 48, "#ffb060", 4, .8, .08)
m.prop("fence_wood", 21, 36); m.prop("fence_wood", 22, 36); m.prop("fence_wood", 23, 36); m.prop("fence_wood", 24, 36)
m.prop("water_tank", 21, 46); m.prop("windmill_small", 23, 49); m.prop("well", 21, 51, name="Well", desc="Kreuzweg's well. The rope is new, the bucket older than the town.",
       use=["say('You drink. Cold, a little sweet. No iron in it.')", "quench(100)", "sfx('drink')"])
m.prop("sack_pile", 22, 45); m.prop("lamp_post", 20, 44); m.prop("lamp_post", 17, 36)
m.building("kw_gunsmith", 26, 39, 6, 7, mat="brick", floor="concrete", roof="t_house", name="Kranz & Niece, Gunsmiths", doors=[(31, 43, "wood", {"open": True})],
           enter=["say('Gun oil and hot brass. On the wall, a row of rifles, each with a tag: REPAIRED. PAID. REPAIRED. OWES.')"])
m.prop("workbench", 27, 40, name="Workbench", use=["window('crafting')"]); m.prop("machine_press", 27, 44)
m.container("locker", 30, 40, items=[["ammo_9mm", 20], ["ammo_shells", 8], ["pistol_9mm", 1]], lock=50, name="Gun locker", desc="Steel, double-locked. Kranz keeps the keys on a chain round his neck.",
            use=["set_flag('kw_stole_kranz')"] + THEFT)
m.prop("crate", 30, 44); m.light(29, 42, "#ffc070", 5, .9, .05)
m.building("kw_clockshop", 27, 47, 5, 6, mat="wood", floor="wood_planks", roof="t_fachwerk", name="Clock repairs", doors=[(31, 50, "wood", {"open": True})],
           enter=["say('A dozen clocks, a dozen opinions about the time. Only one of them is ticking.')"])
m.prop("chair", 29, 49, solid=False); m.prop("desk", 28, 48, name="Bench", desc="Loupe, tweezers, a movement in pieces on green felt. A photograph is propped against the lamp: an old man in front of a clock tower.")
m.prop("wall_clock_post", 30, 48, name="Regulator clock", desc="Tilda's regulator. A card is tucked into the case: 'Set by the tower. J.B.'")
m.prop("bed", 28, 51); m.light(29, 49, "#ffd9a0", 4, .9, .03)
m.prop("sign_post", 32, 48, name="Shop sign", desc="CLOCKS MENDED. T. MAREK, APPRENTICE TO J. BRANDT OF EISENHEIM. The second line has been repainted more often than the first.")
m.prop("sign_post", 32, 41, name="Shop sign", desc="KRANZ & NIECE. GUNS BOUGHT, SOLD AND FORGIVEN.")

# ---------------------------------------------------------------- south-east: caravan yard and the back alley
m.prop("cargo_container", 43, 36, name="Container", desc="KESTREL 21. The Haas family has shipped out of this box for three generations.")
m.prop("cargo_container", 53, 36, name="Container")
m.prop("truck_wreck", 44, 40, name="Wagon", desc="A truck chassis with the engine taken out and a mule pole put in. Haas & Daughter is painted on the door.")
m.prop("truck_wreck_r", 57, 39, name="Wagon", desc="Up on blocks. One axle is missing."); m.prop("tent", 44, 43); m.prop("tent_r", 49, 43)
m.prop("campfire", 52, 44); m.prop("cooking_pot", 53, 45); m.prop("bench", 50, 42, solid=False); m.prop("motorcycle", 54, 40, name="Motorcycle", desc="A courier bike. The tank is dry and the owner is in the Slip Road explaining why.")
m.container("crate_large", 55, 43, items=[["meat_dried", 2], ["water_clean", 2], ["cloth", 2]], name="Caravan stores", desc="Stencilled HAAS. The lid is not nailed; teamsters trust each other, or say they do.", use=THEFT)
m.prop("crate", 56, 45); m.prop("sack_pile", 55, 45); m.prop("barrel", 43, 42); m.prop("barrel", 47, 45); m.prop("lamp_post", 51, 39); m.prop("lamp_post", 54, 45)      # yard lamps stand clear of the lorry and the containers
m.prop("sign_post", 50, 36, name="Yard sign", desc="HAAS & DAUGHTER. FREIGHT, PASSAGE, LETTERS. Eisenheim run: Tuesdays. Someone has chalked a question mark after 'Tuesdays'.")
# the back alley: behind the container row, open to the south ramp; the strip under the south wall is dead ground
for x in (40, 47, 54): m.prop("cargo_container", x, 47, name="Container", desc="Rust, and under the rust a shipping line that stopped existing on the same afternoon as everything else.")
m.prop("fire_barrel", 51, 51, name="Fire barrel", desc="Nadel's office heating.")
m.prop("table", 53, 51, name="Card table", desc="A crate with a door laid over it. Dice, a ledger with no words in it, only tally marks, and a very clean knife.")
m.prop("chair", 55, 50, solid=False); m.prop("shack_wall_junk", 56, 49, name="Junk wall")
m.container("safe", 58, 50, id="kw_nadel_safe", items=[["kw_ransom_note", 1], ["coin", [90, 140]], ["lockpick", 1], ["stim", 1]], lock=60, name="Fixer's strongbox",
            desc="A pre-war deposit box set into a block of poured concrete. Whoever owns it wanted it to stay.", use=["set_flag('kw_nadel_box')", "karma_add(-1)"])
m.prop("barrel_toxic", 60, 51); m.prop("scrap_pile", 43, 51); m.prop("crate", 47, 50); m.prop("barrel", 41, 49); m.prop("water_puddle", 49, 51); m.prop("water_puddle", 44, 49)
m.prop("scrap_pile", 46, 54); m.prop("scrap_pile", 55, 54); m.prop("barrel", 50, 54); m.prop("rubble_pile", 42, 54); m.prop("bush_dry", 58, 53); m.prop("bush_dry", 48, 53)
m.light(45, 50, "#ff9a4a", 3, .5, .3, always=True)

# ---------------------------------------------------------------- the living
m.actor("kw_dietz", 10, 34, id="kw_dietz", face=6)
m.actor("kw_guard", 10, 30, id="kw_guard_w", face=6); m.actor("kw_guard", 58, 34, id="kw_guard_e", face=2); m.actor("kw_guard", 36, 58, id="kw_guard_s", face=4)
m.actor("kw_ramm", 24, 23, id="kw_ramm", face=2)
m.actor("kw_hartmann", 23, 25, id="kw_hartmann", face=2)
m.actor("kw_stahl", 30, 37, id="kw_stahl", face=2)
m.actor("kw_weiss", 42, 23, id="kw_weiss", face=4)
m.actor("kw_greta", 53, 24, id="kw_greta", face=2)
m.actor("kw_falk", 43, 13, id="kw_falk", face=4)
m.actor("kw_vesna", 55, 14, id="kw_vesna", face=4)
m.actor("kw_convert", 54, 11, id="kw_convert1", face=2); m.actor("kw_convert", 57, 13, id="kw_convert2", face=6)
m.actor("kw_kranz", 28, 42, id="kw_kranz", face=2)
m.actor("kw_tilda", 29, 49, id="kw_tilda", face=2)
m.actor("kw_bruno", 51, 41, id="kw_bruno", face=6)
m.actor("kw_rika", 47, 43, id="kw_rika", face=2)
m.actor("kw_jette", 53, 42, id="kw_jette", face=6, **{"if": "flag('kw_jette_free') and day() >= num('kw_jette_day')"})
m.actor("kw_nadel", 54, 50, id="kw_nadel", face=6, on_death=["set_flag('kw_nadel_dead')"])
m.actor("kw_marta", 40, 37, id="kw_marta", face=2)
m.actor("kw_finch", 31, 27, id="kw_finch", wander=3)
m.actor("kw_townsman", 20, 17, id="kw_folk1", wander=3); m.actor("kw_townswoman", 45, 31, id="kw_folk2", wander=3)
m.actor("kw_townsman", 39, 44, id="kw_folk3", wander=2); m.actor("kw_townswoman", 22, 41, id="kw_folk4", wander=2)
m.actor("kw_teamster", 55, 41, id="kw_teamster1", wander=2)

# ---------------------------------------------------------------- clutter and the outside
m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 22, (0, 0, 30, 7)); m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 18, (40, 0, 30, 7))
m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 24, (0, 57, 70, 7)); m.scatter(["tree_dead", "tree_dead_b"], 12, (0, 7, 7, 49)); m.scatter(["tree_dead", "tree_pine_sick"], 12, (63, 7, 7, 49))
m.scatter(["rock_small", "rock_large", "rubble_pile", "bush_dry"], 26)
m.scatter(["grass_tuft", "bush_dry", "grass_tuft"], 70)
m.scatter(["barrel", "crate", "scrap_pile", "sack_pile"], 14, (8, 8, 54, 48))
m.scatter(["water_puddle"], 8, (8, 8, 54, 48))

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 11, 32); m.spawn("from_world", 2, 32); m.spawn("east", 67, 32); m.spawn("south", 35, 61)
m.exit(0, 28, 1, 9, "world", name="West road, to Eisenheim"); m.exit(69, 28, 1, 9, "world", name="East road, to Dreistrom"); m.exit(31, 63, 9, 1, "world", name="South ramp")
m.trigger("kw_gate_hail", 4, 30, 2, 5, ["dialogue('kw_dietz')"], **{"if": "not flag('kw_met_dietz')"})
# consequences that must fire wherever the player stands (checked on every step)
m.trigger("kw_nadel_dead_t", 0, 0, 70, 64, ["quest_set('kw_late_caravan', 190)"], stop=False,
          **{"if": "flag('dead_kw_nadel') and quest('kw_late_caravan') >= 10 and not quest_done('kw_late_caravan')"})

if "--ascii" in sys.argv:
    b = m.blocked(); occ = {}
    for p in m.props:
        if "prop" in p:
            sw, sh = m.size(p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw): occ[(p["x"] + i, p["y"] + j)] = "o" if p.get("solid", True) and not p.get("flat") else ","
        if "door" in p: occ[(p["x"], p["y"])] = "D"
        if "container" in p: occ[(p["x"], p["y"])] = "c"
    for a in m.actors: occ[(a["x"], a["y"])] = "@"
    seen = {}
    for p in m.props:
        if "prop" in p and p.get("solid", True) and not p.get("flat"):
            sw, sh = m.size(p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw):
                    t = (p["x"] + i, p["y"] + j)
                    if t in seen: print("  ! props overlap at", t, seen[t], p["prop"])
                    seen[t] = p["prop"]
    print("    " + "".join(str(i % 10) for i in range(m.w)))
    for j in range(m.h):
        print("%3d " % j + "".join("#" if m.wl[j][i] else occ.get((i, j), {"asphalt": "=", "cobble": ":", "gravel": "-", "wood_planks": "_", "concrete": "_", "tiles_clinic": "_"}.get(m.fl[j][i], " ")) for i in range(m.w)))
m.save()
