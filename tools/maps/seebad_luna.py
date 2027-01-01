"""Lunapark Seebad: a seaside funfair on the Drowned Coast. Twelve people live in it; the ghost train on the pier still runs.
Run: ~/tools/venv/bin/python tools/maps/seebad_luna.py [--ascii]
Layout (north = sea, y grows toward the land):
  y 0-13   sea, beach, the pier with the ghost train shed (a small dungeon of four rooms)
  y 14-16  promenade
  y 17-51  the park inside its fence: avenue (x 34-37), carousel plaza west, big wheel north-east, cafe, stalls,
           staff house and the squatters' yard west, beer garden and turnip beds east, ticket booths at the gate
  y 52     fence and gate;  y 53-65 car park and the coast road (exit south)
"""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
for f in ("grass_lush", "sand_wet", "moss", "asphalt_overgrown", "swamp_mud"):       # biome floors of A15 (assets/floors)
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

m = Map("seebad_luna", "Lunapark Seebad", 72, 66, floor="sand", music="settlement", amb="wind", region="drowned_coast", biome="coast",
        weather=["fog", "fog", "rain", "overcast", "overcast", "clear"], spawn_face=6,
        first_enter=["show_text('Lunapark Seebad', 'A big wheel stands against the sea with nobody in it. Below it a carousel, a row of striped stalls, a pier, and at the end of the pier a long shed with a grinning moon over the door.\\n\\nSomebody has swept the path to the gate. Somebody has repainted the word OPEN.')",
                     "discover('seebad_luna')"])
m.rng = random.Random(2073)
GREEN = ("grass_lush", "moss", "grass_dry")
DARK = {"if": "not flag('luna_dark')"}

# ---------------------------------------------------------------- ground
m.fill(0, 0, 72, 8, "water")
m.fill(0, 8, 72, 3, "sand_wet")
for cx in range(2, 72, 7): m.blob(cx, 7.5 + m.rng.random() * 1.5, 2.2, "water", .3)          # a ragged tide line
for cx in range(5, 72, 9): m.blob(cx, 10.5, 2.0, "sand_wet", .4, only=["sand"])
m.fill(0, 17, 72, 36, "grass_lush")                    # the park was lawn once and has gone to meadow
m.patches("moss", 16, 1.5, 3.5, rect=(0, 17, 72, 36), only=["grass_lush"])
m.patches("grass_dry", 10, 1.5, 3, rect=(0, 17, 72, 36), only=["grass_lush"])
m.patches("sand", 8, 1.5, 3, rect=(0, 17, 72, 8), only=["grass_lush"])                       # the dunes come in from the beach
m.fill(0, 53, 72, 13, "grass_dry")
m.patches("grass_lush", 12, 2, 4, rect=(0, 53, 72, 13), only=["grass_dry"])
m.patches("dirt", 6, 1.5, 3, rect=(0, 53, 72, 13), only=["grass_dry"])
m.fill(3, 14, 66, 3, "concrete_cracked")               # promenade
m.patches("sand", 9, 1, 2, rect=(3, 14, 66, 2), only=["concrete_cracked"])
m.fill(25, 0, 22, 14, "wood_planks")                   # the pier
m.fill(12, 55, 48, 8, "asphalt")                       # car park
m.patches("asphalt_overgrown", 14, 1.5, 3.5, rect=(12, 55, 48, 8), only=["asphalt"])
m.patches("concrete_cracked", 6, 1, 2, rect=(12, 55, 48, 8), only=["asphalt"])
m.blob(20, 24, 8.4, "cobble", .06)                     # carousel plaza
m.blob(24, 40, 3.2, "cobble", .1)                      # the moon statue
m.fill(57, 17, 10, 4, "wood_planks")                   # boarding platform of the big wheel
m.fill(28, 51, 16, 1, "cobble")                        # forecourt behind the gate
m.fill(42, 36, 11, 10, "gravel")                       # beer garden
m.patches("grass_lush", 4, 1, 1.8, rect=(42, 36, 11, 10), only=["gravel"])
m.fill(56, 37, 8, 7, "mud")                            # turnip beds
m.road([(36, 17), (36, 53)], "cobble", 4)              # the avenue: promenade to gate (x 34-37)
m.road([(36, 56), (36, 65)], "asphalt", 4)             # coast road
m.road([(27, 24), (34, 24)], "cobble", 2)              # carousel lane
m.road([(38, 22), (66, 22)], "cobble", 2)              # wheel lane
m.road([(5, 32), (62, 32)], "gravel", 3)               # cross lane: staff house to the gallery
m.road([(10, 34), (10, 37)], "dirt", 1)                # into the squatters' yard
m.road([(26, 34), (26, 38)], "gravel", 1)              # to the moon statue
m.road([(47, 34), (47, 36)], "gravel", 1)              # into the beer garden
m.road([(59, 34), (59, 37)], "dirt", 1)                # to the turnip beds
m.road([(40, 51), (38, 51)], "cobble", 1)              # east booth door to the avenue
m.patches("moss", 10, 1, 1.6, only=["cobble"])

# ---------------------------------------------------------------- the pier and the ghost train
GT = m.building("luna_ghost", 27, 1, 18, 9, "wood", "wood_planks", "gable_rust", "Ghost Train", indoor=True, once=True,
    doors=[(29, 9, "metal", {"id": "luna_turnstile", "key": "luna_ride_token", "req": "has_item('luna_ride_token')", "name": "Turnstile",
                             "req_fail": "The turnstile is locked. A slot beside it takes brass tokens with a moon on them, and nothing else.",
                             "use": ["take('luna_ride_token')", "say('The token drops. Somewhere inside, a bell rings once, for nobody.', 'dim')"]}),
           (42, 9, "metal", {"id": "luna_service", "lock": 50, "key": "luna_staff_key", "name": "Service door"})],
    enter=["say('Dark, and the smell of the sea coming up through the floor. A chain is running somewhere, slowly, link by link.', 'dim')"])
m.wall(32, 2, 32, 8, "wood"); m.wall(38, 2, 38, 8, "wood"); m.wall(33, 5, 37, 5, "wood")
m.door(32, 3, "wood", name="Tunnel mouth")
m.door(36, 5, "wood", name="Swing doors")
m.door(38, 6, "metal", name="Machine room")
for t in ((33, 7), (33, 8), (34, 8)): m.fl[t[1]][t[0]] = "water"       # the Drop: the floor has gone into the sea
# station
m.prop("bench_r", 28, 6, name="Waiting bench", desc="Worn to the shape of people who are not here.")
m.prop("lever_panel", 28, 2, name="Dispatch lever", desc="FORWARD. STOP. The lever is in FORWARD and has rusted there.")
m.prop("sign_post", 31, 8, name="Sign", desc="KEEP YOUR ARMS INSIDE THE CAR. NO STANDING. CHILDREN MUST BE ACCOMPANIED BY A CHILD.")
m.light(30, 4, "#ff5a4a", 4, .7, .2, 2.4, **DARK)
# hall of grins
m.prop("w_cattle_skeleton", 33, 2, solid=False, name="Plaster skeleton", desc="On a wire. It used to drop. Somebody has propped it with a broom.")
m.prop("specimen_tank", 37, 2, name="The Thing in the Jar", desc="A cabbage, a doll's arm and a hundred and twenty years. It has grown into something that deserves the sign.")
m.prop("grave_marker", 35, 2, name="Painted gravestone", desc="HERE LIES THE LAST PERSON WHO STOOD UP.")
m._add(dict(id="luna_trap_wire", x=34, y=4, solid=False, name="Drop wire", trap=dict(kind="snare", tier=2, name="Drop wire",
    desc="A trip wire across the track. It used to drop a plaster skeleton on the car; the counterweight is a sack of ballast now, and the loop at the end has become a noose.",
    found="A wire across the track at ankle height. It is one of the old frights, and it has gone bad.",
    spring="Something drops out of the dark, a loop closes on your ankle, and the floor goes out from under you with a crash that the whole shed hears.",
    disarmed="You take the tension off the counterweight and unhook the loop.")))
m._add(dict(id="luna_trap_fog", x=36, y=4, solid=False, name="Fog machine", trap=dict(kind="gas", tier=2, name="Fog machine",
    desc="A pressure plate under the boards and a nozzle in the wall. The fog fluid has had more than a century to turn into something else.",
    found="A plate under the boards, and a nozzle in the wall with a yellow crust round it. The fog machine. It still has pressure.",
    spring="The boards sink a finger's width. The wall coughs, and the tunnel fills with a yellow fog that tastes of pennies.",
    disarmed="You bleed the pressure off into a rag and wedge the plate.")))
# the drop
m.prop("bridge_plank", 34, 7, flat=True, solid=False, name="Loose planks", desc="Somebody has laid planks over the worst of it. Below them, black water, and the piles going down.")
m._add(dict(id="luna_trap_rail", x=37, y=6, solid=False, name="Live rail", trap=dict(kind="shock", tier=1, name="Live pickup rail",
    desc="Where the boards have gone the pickup rail of the cars lies bare, and it is carrying whatever the tide drive is making.",
    found="The pickup rail lies bare where the boards have rotted. It hums.",
    spring="Your boot finds the rail. The rail finds everything else.",
    disarmed="You lift the feeder off its clip with something that does not conduct and lay it aside.")))
m.light(35, 6, "#6ab0ff", 3.5, .5, .3, 2.0)
# machine room
m.prop("generator", 40, 2, id="luna_drive", name="Tide drive", dialogue="luna_drive",
       desc="A flywheel as tall as a man, a rack going down through the floor, a chain going out through the wall. It turns as slowly as breathing.")
m.prop("lever_panel", 43, 2, name="Dead man's handle", desc="Painted red, a hundred coats deep. Wired open with a coat hanger.")
m.prop("fuse_box", 39, 2, name="Lamp board", desc="Somebody young and patient has run new wire from here to every lamp on the midway.")
m.prop("vent", 41, 5, solid=False, flat=True, name="Well grating", desc="Under it the sea goes up and down in a brick well, lifting a float the size of a rowing boat.")
m.container("locker", 39, 8, items=[["flashlight", 1], ["machine_oil", 1]], loot="luna_machine_room", name="Operator's locker",
            desc="H. KROLL on a strip of tape. A lunch tin, three days old.")
m.container("w_chest_locked", 43, 8, id="luna_chest", loot="luna_till", lock=45, key="luna_staff_key", name="Takings chest", use=["dun_reward(2, '', true)"],
            desc="The ride's takings, and whatever the operators did not want to leave in the booth. Brass tokens show through the crack of the lid.")
m.prop("lamp_bunker", 43, 5, unlit=True, name="Work lamp")
m.light(42, 4, "#ffe9b0", 6, .9, .08, 2.2, **DARK)
# pier deck: the queue, the rail it stands at, the fisherman
m.fence(31, 11, 36, 11, "fence_wood", name="Queue rail")
m.prop("sign_post", 28, 11, name="Sign", desc="GEISTERBAHN. ONE TOKEN. A grinning moon, repainted every spring by somebody who cannot draw.")
m.prop("w_crate_wood", 25, 13, name="Fish crate"); m.prop("barrel", 26, 13, name="Brine barrel")
m.container("w_crate_bottles", 46, 12, name="Crate of empties")
m.prop("w_lantern", 25, 11, solid=False, name="Pelle's lantern")
m.light(36, 10, "#ff5a4a", 5, .8, .25, 3.0, **DARK)
m.light(30, 10, "#ffd27a", 4, .8, .1, 3.0, **DARK)
m.light(42, 10, "#ffd27a", 4, .8, .1, 3.0, **DARK)

# ---------------------------------------------------------------- beach
m.container("w_crate_broken", 12, 12, loot="luna_beach", name="Flotsam", desc="What the last tide thought you should have.")
m.container("w_crate_broken", 58, 12, loot="luna_beach", name="Flotsam", desc="A crate with a shipping mark nobody has been able to read for a century.")
m.scatter(["reed_clump"], 26, rect=(0, 8, 72, 4), floors=("sand_wet",), solid=False)
m.scatter(["rock_small", "bone_pile"], 7, rect=(0, 9, 72, 5), floors=("sand", "sand_wet"))

# ---------------------------------------------------------------- promenade
for x in (6, 12, 18, 49, 54): m.prop("bench", x, 14, name="Promenade bench", desc="It faces the sea. Everything here does, in the end.", lint=False)      # a row along the sea edge of the promenade, on purpose
for x in (9, 16, 23, 48, 53): m.prop("lamp_post", x, 16)
m.prop("w_streetlamp_broken", 66, 14, name="Fallen lamp")
m.prop("w_vending", 21, 14); m.prop("w_newsbox", 22, 14); m.prop("w_phonebooth", 23, 14)
m.prop("notice_board", 30, 16, name="Tide table", desc="Chalked fresh every week. LOW WATER SPRINGS is underlined twice, and beside it, smaller: stay in.")
m.prop("sign_post", 39, 16, name="Sign", desc="PIER. GHOST TRAIN. NO BATHING AT ANY STATE OF THE TIDE.")

# ---------------------------------------------------------------- the big wheel
m.prop("t_ferris_r", 58, 18, name="The Big Wheel", desc="Twelve gondolas, ivy to the axle. In a gale it still turns a little, complaining. Nobody rides it. Nobody alive.")
m.prop("market_stall", 55, 19, name="Wheel kiosk", desc="TWO TOKENS A TURN. The price has been crossed out and nothing written in.")
m.prop("sign_post", 66, 20, name="Sign", desc="DO NOT ROCK THE GONDOLAS.")
m.container("t_stall_r", 40, 19, loot="luna_stall", name="Coconut shy", desc="Five wooden balls, glued to their cups by a hundred winters. The coconuts were eaten in the first one.")
m.container("t_stall_r", 44, 19, loot="luna_stall", name="Waffles", desc="An iron, a board, and a price in a currency nobody has seen. Somebody still scrubs the iron.")
m.prop("t_stall_r", 48, 19, name="Guess your weight", desc="A scale with a brass dial. It adds four kilos. It always did.")
m.prop("w_pole_lamp", 47, 23); m.prop("w_pole_lamp", 56, 23); m.prop("bench", 51, 23, name="Bench")
m.light(62, 21, "#ffd27a", 5, .8, .1, 3.2, **DARK)

# ---------------------------------------------------------------- the carousel
m.prop("t_carousel", 16, 20, name="Carousel", desc="Twenty-two horses and a swan, beech, every one. Somebody oils the pole bearings every week of his life.")
for x, y in ((13, 19), (27, 19), (13, 29), (27, 29)): m.prop("lamp_post", x, y)
m.prop("bench", 18, 29, name="Bench"); m.prop("bench", 21, 29, name="Bench"); m.prop("bench_r", 13, 22, name="Bench"); m.prop("bench_r", 13, 25, name="Bench")
m.container("w_toolbox", 25, 26, name="Jannis's toolbox", loot="luna_workshop", solid=False, desc="Every spanner has a horse's name scratched on it.")
m.prop("w_floodlight", 25, 22, unlit=True, name="Work light", desc="Wired to the midway lamps, which are wired to the pier.")
m.light(20, 19, "#ffd27a", 6, .9, .08, 3.4, **DARK); m.light(20, 28, "#ffd27a", 6, .9, .08, 3.4, **DARK)

# ---------------------------------------------------------------- the avenue: stalls face it from the west, lamps and benches stand east
STALLS = [(18, "Candy floss", "A drum, a pedal and a paper cone gone grey. One of the beachcombers was born under this counter. It was the driest place."),
          (27, "Ring toss", "Three rings a go. The bottles are still standing, which tells you everything about the rings."),
          (35, "Lucky dip", "A tub of sawdust. People still put things in it. Nobody takes anything out."),
          (40, "Fortune booth", "MADAME LUNA KNOWS. The curtain has been turned into a child's coat.")]
for y, name, desc in STALLS:
    m.container("t_stall", 32, y, loot="luna_stall", name=name, desc=desc)
for y in (19, 27, 37, 44): m.prop("w_streetlamp", 38, y)
for y in (24, 34, 41): m.prop("bench_r", 38, y, name="Bench", lint=False)      # between the avenue lamps, facing the stalls across the way
for y in (20, 25, 30, 35, 40, 45, 49): m.light(36, y, "#ffd27a", 4.5, .85, .1, 3.2, **DARK)   # the string of lamps over the midway

# ---------------------------------------------------------------- cross lane, east: cafe and the gallery
m.building("luna_cafe", 42, 25, 9, 6, "wood", "wood_planks", "gable_tile", "Strandcafe", doors=[(46, 30, "wood")])
m.prop("counter", 43, 26, name="Counter"); m.prop("counter", 45, 26, name="Counter")
m.container("w_fridge", 49, 26, name="Ice chest", desc="Packed with wet sand and seaweed. It works well enough for herring.")
m.prop("stove", 48, 26, name="Smoking stove")
m.prop("table_round", 44, 28); m.prop("chair", 43, 28); m.prop("chair_r", 45, 28)
m.prop("table_round", 48, 28); m.prop("chair", 47, 28); m.prop("chair_r", 49, 28)
m.container("shelf", 49, 29, loot="kitchen", name="Shelf")      # an open rack can stand at a near wall; the jukebox has one painted side and takes the far one
m.prop("w_jukebox", 43, 29)
m.prop("lamp_floor", 47, 26)
m.prop("t_stall_r", 53, 29, id="luna_gallery", name="Ten Ducks", dialogue="luna_gallery",
       desc="A shooting gallery. Ten tin ducks on a chain, and a rifle the colour of a fire engine chained to the counter.")
m.container("t_stall_r", 57, 29, loot="luna_stall", name="Hook a duck", desc="A trough, dry, with one plastic duck in it, on its side.")
m.prop("w_pole_lamp", 61, 29); m.prop("sign_post", 52, 30, name="Sign", desc="TEN SHOTS. TEN DUCKS. TAKE HOME THE BEAR.")

# ---------------------------------------------------------------- cross lane, west: staff house and the squatters' yard
m.building("luna_staff", 4, 25, 7, 6, "brick", "wood_planks", "flat_concrete", "Staff house", doors=[(7, 30, "wood")])
m.prop("bed", 5, 26, name="Wanda's bed"); m.prop("bed", 8, 26, name="Henrik's bed", desc="Made. It has been made for three days.")
m.container("locker", 7, 26, loot="locker", name="Locker")      # between the beds, doors to the room
m.container("footlocker", 5, 29, items=[["luna_ride_token", 2], ["coin", [6, 14]]], loot="luna_till", lock=35, name="Cash box", desc="The season's takings.",
            use=["karma_add(-2)", "say('This is the money of twelve people who own nothing else.', 'dim')"])
m.prop("w_workbench", 5, 27, name="Jannis's bench")      # against the far wall: its picture has one side only
m.prop("stove", 9, 28, 1, name="Stove"); m.prop("lamp_floor", 9, 27)
m.prop("lamp_post", 11, 30)
m.yard(4, 37, 11, 11, "fence_wood", name="Yard fence")
m.prop("w_camper_bus", 5, 38, name="Camper bus", desc="Three families sleep in it. It has curtains, a chimney and a window box.")
m.prop("fire_barrel", 10, 41); m.prop("tent", 11, 44, name="Tent"); m.prop("table", 10, 39, name="Table"); m.prop("chair", 12, 39)
m.container("w_crate_wood", 12, 46, loot="crate", name="Driftwood crate"); m.prop("sack_pile", 9, 46, name="Nets")
m.prop("cooking_pot", 11, 42, name="Fish kettle")

# ---------------------------------------------------------------- south-west: the moon statue
m.prop("statue_broken", 23, 39, name="The Moon", desc="A plaster moon with a face, three metres across, fallen from the gate arch. The children have given it a pipe.")
m.prop("bench", 22, 37, name="Bench"); m.prop("bench_r", 21, 40, name="Bench"); m.prop("lamp_post", 27, 39)
m.row("tree_birch_green", 16, 35, 3, 0, 5, name="Birch")

# ---------------------------------------------------------------- south-east: beer garden and turnip beds
for x, y in ((44, 38), (48, 38), (44, 42), (48, 42)):
    m.prop("table", x, y, name="Beer table"); m.prop("chair", x, y - 1); m.prop("chair_r", x + 1, y + 1)
m.prop("well", 50, 44, name="Dry fountain", desc="A dolphin, noseless, spitting nothing into a basin of sand.")
m.prop("fire_barrel", 46, 40); m.prop("w_pole_lamp", 43, 44)
m.yard(55, 36, 10, 9, "fence_wood", name="Garden fence")
m.prop("water_pump", 57, 38, name="Pump"); m.prop("sack_pile", 62, 38, name="Seed sacks"); m.prop("scrap_pile", 60, 42, name="Bean poles")
m.row("bush_rosehip_green", 57, 40, 2, 0, 3, name="Turnip row", desc="Turnips, earthed up by hand.")

# ---------------------------------------------------------------- the gate
m.building("luna_booth_w", 29, 46, 5, 5, "wood", "wood_planks", "flat_concrete", "Ticket booth", doors=[(33, 48, "wood")])
m.prop("counter_r", 30, 47, name="Ticket counter", desc="A roll of tickets, a punch on a chain, a tide table.")
m.container("shelf", 31, 47, loot="luna_kiosk", name="Kiosk shelf", desc="What Wanda sells: fish, tea, string, patience.",
            use=["karma_add(-1)", "say('Nobody saw you. Wanda counts the shelf every evening.', 'dim')"])
m.prop("chair", 30, 49, name="Folding stool")
m.building("luna_booth_e", 38, 46, 5, 5, "wood", "wood_planks", "flat_concrete", "Old ticket booth", doors=[(40, 50, "wood")])
m.prop("counter_r", 41, 47, name="Counter"); m.container("crate", 39, 47, loot="pool_junk", name="Box of lost property", desc="Gloves, one of each. A century of them.")
m.container("locker", 41, 49, face="-x", loot="locker", lock=25, name="Attendants' locker")
m.fence(3, 52, 68, 52, "fence_chain", name="Park fence")
m.prop("fence_chain", 37, 52, name="Park fence")
m.prop("gate_big_open", 34, 52, solid=False, name="Park gate", desc="Wrought iron, a moon in each leaf. One leaf has rusted open; the other is tied open with rope, to keep it company.")
m.fence(3, 14, 3, 51, "fence_chain", name="Park fence")
m.fence(68, 14, 68, 51, "fence_chain", gaps=((68, 46),), name="Park fence")
m.prop("sign_post", 38, 53, name="Sign", desc="LUNAPARK SEEBAD. OPEN. ADMISSION 5. Somebody repaints OPEN every spring.")
m.prop("notice_board", 31, 53, name="Price board", desc="ADMISSION 5. CHILDREN HALF. DOGS FREE. THE DROWNED BY ARRANGEMENT.")
m.prop("fire_barrel", 29, 51)

# ---------------------------------------------------------------- car park and road
for prop, x, y in (("t_car", 14, 56), ("w_wreck_sedan", 21, 56), ("car_wreck", 28, 56), ("w_wreck_wagon_red", 41, 56), ("w_wreck_burnt", 48, 56),
                   ("w_wreck_van_yellow_r", 16, 60), ("t_car", 24, 60), ("w_wreck_wagon_green_r", 44, 60), ("car_wreck", 52, 60)):
    m.prop(prop, x, y, name="Parked wreck", desc="It was parked here on the last day of the season and nobody came back for it.")
m.container("w_trunk_duffel", 55, 58, loot="corpse_civilian", name="Beach bag", desc="A towel, a novel, a bucket and spade.")
m.prop("w_streetlamp_broken", 33, 56); m.prop("w_pole_lamp", 38, 59); m.prop("w_streetlamp", 33, 62)
m.prop("sign_post", 38, 64, name="Road sign", desc="SEEBAD 0. Under it a painted hand, pointing at the sea.")

# ---------------------------------------------------------------- overgrown edges
TREES = ["tree_pine", "tree_pine", "tree_birch_green", "tree_willow", "bush_sloe_green", "bush_rosehip_green", "bush_bramble", "bush_juniper"]
m.scatter(TREES, 30, rect=(0, 17, 3, 48), floors=GREEN)
m.scatter(TREES, 30, rect=(69, 17, 3, 48), floors=GREEN)
m.scatter(TREES, 12, rect=(4, 17, 8, 7), floors=GREEN)
m.scatter(TREES, 14, rect=(60, 25, 8, 6), floors=GREEN)
m.scatter(TREES, 10, rect=(16, 44, 11, 7), floors=GREEN)
m.scatter(TREES, 10, rect=(45, 47, 22, 4), floors=GREEN)
m.scatter(TREES, 8, rect=(15, 36, 5, 8), floors=GREEN)
m.scatter(["bush_sloe_green", "bush_bramble", "tree_dead_forked", "tree_birch_green"], 14, rect=(0, 53, 11, 12), floors=("grass_dry", "grass_lush", "dirt"))
m.scatter(["bush_sloe_green", "bush_bramble", "tree_dead_broken", "tree_pine"], 14, rect=(61, 53, 11, 12), floors=("grass_dry", "grass_lush", "dirt"))
m.scatter(["overgrowth_ivy_a", "overgrowth_ivy_b", "overgrowth_cracks_a", "overgrowth_cracks_b", "overgrowth_moss_a"], 26, rect=(3, 14, 66, 49),
          floors=("cobble", "concrete_cracked", "asphalt", "asphalt_overgrown"), flat=True, solid=False)

# ---------------------------------------------------------------- people
m.actor("luna_wanda", 33, 51, id="luna_wanda", face=2)
m.actor("luna_jannis", 24, 24, id="luna_jannis", face=4)
m.actor("luna_pelle", 25, 10, id="luna_pelle", face=4)
m.actor("luna_henrik", 35, 7, id="luna_henrik", face=2)
m.actor("luna_squatter_m", 9, 42, id="luna_sq1", wander=1)
m.actor("luna_squatter_f", 12, 41, id="luna_sq2")
m.actor("luna_squatter_f", 46, 41, id="luna_sq3", wander=2)
m.actor("luna_squatter_m", 58, 39, id="luna_sq4", wander=1)
m.actor("luna_squatter_m", 14, 15, id="luna_sq5", wander=3)
m.actor("luna_squatter_f", 45, 27, id="luna_sq6")
for i, x in enumerate((31, 32, 33, 34)): m.actor("luna_rider", x, 10, id="luna_q%d" % (i + 1), face=4)      # the queue
m.actor("luna_rider", 28, 4, id="luna_r1"); m.actor("luna_rider", 30, 7, id="luna_r2")
m.actor("luna_rider_usher", 31, 5, id="luna_usher", face=6)
m.actor("luna_rider", 34, 6, id="luna_r3"); m.actor("luna_rider", 36, 7, id="luna_r4")

# ---------------------------------------------------------------- triggers
m.trigger("luna_gate_hail", 34, 49, 4, 3, ["dialogue('luna_wanda')"], **{"if": "not flag('luna_met_wanda')"})
m.trigger("luna_pier", 25, 10, 22, 4, ["say('A queue stands at the turnstile of the ghost train. Summer coats, barnacles on the shoes. Nobody in it turns round. The one at the back shuffles up to make room for you.', 'quest')"], stop=False)
m.trigger("luna_station", 28, 2, 4, 6, ["say('The one with the stripe on his sleeve turns his whole body to look at you. \"...tickets, please...\" Then, having seen whatever he needed to see, he turns back.', 'quest')"], stop=False)
m.trigger("luna_drop", 33, 6, 5, 3, ["say('The floor ends. Below the broken boards there is black water, the piles of the pier going down into it, and wet handprints on the edge, coming up.', 'quest')"], stop=False)

# ---------------------------------------------------------------- ways in and out
m.exit(33, 65, 6, 1, "world", name="Coast road")
m.spawn("default", 36, 62)
m.spawn("from_world", 36, 63)

if "--ascii" in sys.argv:
    b = m.blocked()
    occ = {}
    for p in m.props:
        if "prop" in p:
            sw, sh = m.size(p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw): occ[(p["x"] + i, p["y"] + j)] = "o" if p.get("solid", not p.get("flat", False)) else ","
        elif "door" in p: occ[(p["x"], p["y"])] = "+"
        elif "trap" in p: occ[(p["x"], p["y"])] = "^"
    for a in m.actors: occ[(a["x"], a["y"])] = "@"
    CH = {"water": "~", "sand": ".", "sand_wet": ":", "grass_lush": '"', "moss": '"', "grass_dry": "'", "cobble": "=", "gravel": "-", "asphalt": "a",
          "asphalt_overgrown": "a", "wood_planks": "_", "concrete_cracked": "c", "mud": "m", "dirt": "d"}
    print("    " + "".join(str(i // 10) for i in range(m.w)))
    print("    " + "".join(str(i % 10) for i in range(m.w)))
    for j in range(m.h):
        print("%3d " % j + "".join("#" if m.wl[j][i] else occ.get((i, j), CH.get(m.fl[j][i], "?")) for i in range(m.w)))
m.save()
