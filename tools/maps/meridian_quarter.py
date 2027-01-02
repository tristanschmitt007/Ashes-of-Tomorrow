"""The Meridian Quarter: an avenue of the dead capital where thirty-six Hollows still keep office hours.
Run: ~/tools/venv/bin/python tools/maps/meridian_quarter.py [--ascii]      -> data/maps/meridian_quarter.json (needs data/kit.json, tools/kit.py)
Layout (tiles; +x = screen right-down, +y = screen left-down). Everything tall stands on the north side of the avenue and has its
front to it: what stands behind a tower of 120 m would never be seen. South of the avenue everything is low.
  y 66-77            Meridian Allee (kerbs 66-67 and 76-77); the yellow cash van at (114,74), the queue along y 75
  x 10-83,  y 22-67  Orbit Car Park = Deck Zero, the salvagers
  x 88-119           Meridian House     x 129-158  Vesper Tower     x 167-199  Beacon Tower (fronts at y 62)
  x 92-128, y 78-104 plaza: subway stairs, the clock, eighteen benches     x 44-88, y 79-104  park
  x 132-158, y 79-96 diner, Personnel     x 168-178 a shop     x 20-34, y 82-98 overgrown filling station
  y 109-121          old houses, Agathe Lindner's at (112,114)     y 124-129  Lindenstrasse
  (22,128) North House, those who were off sick     (190,124) the Kestrel, raiders
The day of the Hollows is in DAYS below (data/daily.json), the people in data/actors/meridian.json."""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib, buildings
from maplib import Map
for f in ("grass_lush", "meadow", "asphalt_overgrown", "leaf_litter", "moss"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

W, H = 212, 152
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("meridian_quarter", "The Meridian Quarter", W, H, floor="concrete_cracked", music="wasteland", amb="wind", region="berlin_hollows",
        weather=["overcast", "overcast", "fog", "rain", "clear", "ash"], spawn_face=0, on_enter=["shells()"],
        first_enter=["show_text('Meridian Allee', 'An avenue so wide that the other side has weather of its own. Towers on the left, with most of their glass. Cars, bumper to bumper, all of them pointing out of the city.\\n\\nIt is not silent, as you had been told. Somewhere underneath, a great many people are breathing in, and after a while, all together, they breathe out.')",
                     "discover('meridian_quarter')"])
m.rng = random.Random(930372)
LOOT = [say("You take it. Nobody in this street will ever ask for it, except politely.", "dim")]
def light(x, y, c="#ffd9a0", r=6, e=.9, fl=.03, z=2.2): m.light(x, y, c, r, e, fl, z)

# ---------------------------------------------------------------- ground
PV = "concrete_cracked"
m.patches("rubble", 40, 1.5, 4, rect=(0, 0, W, 58)); m.patches("asphalt_overgrown", 26, 2, 5, rect=(0, 0, W, 60)); m.patches("dirt", 30, 1.5, 4)
m.patches("gravel", 24, 1.5, 3.5); m.patches("moss", 16, 1.5, 3)
m.fill(0, 68, W, 8, "asphalt"); m.patches("asphalt_overgrown", 26, 1, 2.6, rect=(0, 68, W, 8), only=["asphalt"])
m.fill(0, 66, W, 2, PV); m.fill(0, 76, W, 2, PV)
m.fill(44, 79, 45, 26, "grass_lush"); m.patches("leaf_litter", 16, 1.5, 3.5, rect=(44, 79, 45, 26)); m.patches("meadow", 10, 2, 4, rect=(44, 79, 45, 26))
m.road([(44, 92), (66, 92), (89, 92)], PV, 2); m.road([(66, 79), (66, 105)], PV, 2)
m.fill(92, 78, 37, 27, "cobble"); m.patches(PV, 12, 1, 2.4, rect=(92, 78, 37, 27), only=["cobble"])
m.fill(124, 78, 6, 46, "asphalt"); m.patches("asphalt_overgrown", 7, 1, 2, rect=(124, 78, 6, 46), only=["asphalt"])
m.fill(44, 124, 124, 6, "asphalt"); m.patches("asphalt_overgrown", 24, 1.5, 3, rect=(44, 124, 124, 6), only=["asphalt"]); m.fill(44, 122, 124, 2, PV); m.fill(44, 130, 124, 1, PV)
m.fill(44, 107, 80, 15, "grass_dry"); m.patches("grass_lush", 22, 2, 4, rect=(44, 107, 80, 15)); m.fill(132, 107, 36, 15, "grass_dry"); m.patches("grass_lush", 10, 2, 4, rect=(132, 107, 36, 15))
m.fill(44, 131, 124, 21, "grass_dry"); m.patches("dirt", 24, 2, 4, rect=(44, 131, 124, 21)); m.patches("meadow", 16, 2, 5, rect=(44, 131, 124, 21)); m.patches("rubble", 12, 1.5, 3, rect=(44, 131, 124, 21))
m.fill(0, 79, 42, 73, "asphalt_overgrown"); m.patches(PV, 30, 2, 5, rect=(0, 79, 42, 73)); m.patches("rubble", 18, 1.5, 4, rect=(0, 108, 46, 44)); m.patches("grass_lush", 14, 2, 4, rect=(6, 80, 36, 24))
m.patches("rubble", 22, 1.5, 4, rect=(168, 104, 44, 48))
for y in (66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77):
    for x in range(W): m.keep.add((x, y))
for y in range(78, 124):
    for x in range(124, 130): m.keep.add((x, y))
for y in range(122, 130):
    for x in range(44, 168): m.keep.add((x, y))

# ---------------------------------------------------------------- Orbit, Deck Zero (a camp on a parking deck: its furniture has no walls to lean on, hence lint=False)
O = m.kit("k_orbit", 40, 42, id="mn_orbit", name="Deck Zero", enter=[say("Orbit Car Park, ground floor. Six decks of cars above you, and a smell of soup. The people here walk on felt, and they all look at your boots first.")]); T = O["T"]
def P(pid_, x, z, r=0, **kw): a, b = T(x, z); return m.prop(pid_, a, b, r, **kw)
def C(pid_, x, z, r=0, **kw): a, b = T(x, z); return m.container(pid_, a, b, r=r, **kw)
P("campfire", 10, -1, id="mn_fire", name="Deck fire", desc="Parquet from the third floor. It burns with a small blue edge.")
for x, z, r in ((10, -3, 0), (10, 1, 0), (8, -1, 1), (12, -1, 1)): P("bench", x, z, r, solid=False, name="Bench", desc="From the plaza. They have been put back once, and then taken again.")
P("w_camper_bus", 14, 7, 1, name="Prill's camper", desc="No wheels, curtains, a clock in the window. The clock is stopped; he likes the look of it.")
P("f_desk_metal", 20, 4, name="Prill's desk", desc="An adding machine without paper, a book, nine years of a single sum."); C("safe", 23, 2, lint=False, lock=60, items=[["coin", [60, 110]], ["val_silver", 1]], name="Prill's safe", desc="It came out of the second floor. It took eleven people and two said sorry to the stairs. It stands where their backs gave out.", use=["karma_add(-3)", say("It's the wages of fourteen people who are asleep or at work.", "dim")])
P("chair", 21, 5, solid=False, name="Prill's chair")
DORA = m.stall("tins", *T(6, -11), "blue", name="Dora's store", desc="Everything in the city that fits through a door."); P("stove", 13, -11, lint=False, name="Cooking place", desc="A stove from a show kitchen. The price is still on it."); P("cooking_pot", 14, -9) if "cooking_pot" in maplib.PROPS else None
P("f_table_trestle", 16, -9, 1, name="Mess table", desc="A door on two trestles. The door says MANAGING DIRECTOR."); P("chair", 16, -8, solid=False); P("chair", 17, -10, solid=False)
for x, z in ((20, -11), (23, -11), (20, -8), (23, -8)): P("bunk", x - 1, z, name="Bunk", desc="A conference table with a mattress on it. Very solid, and it sleeps six.")
for x, z in ((-26, -11), (-26, -9), (-26, -7)): P("shack_wall_junk", x, z, name="Doors", desc="Oak, twelve of them, all with their handles on.")
for x, z, n, d in ((-23, -11, "crate_large", "COPPER, FLOOR 2."), (-21, -11, "crate_large", "COPPER, FLOOR 3."), (-25, -4, "crate", "TAPS."), (-25, -3, "crate", "TAPS, BETTER."), (-20, -9, "scrap_pile", "Lead on the right.")): P(n, x, z, name="Salvage", desc=d)
C("w_crate_wood", -23, -6, items=[["wire", 3], ["scrap_metal", 3], ["circuit_board", 1]], lock=20, name="Sorted parts", use=["karma_add(-1)"]); C("footlocker", -26, 1, loot="toolbox", name="Tool locker", use=["karma_add(-1)"])
P("workbench", -1, -11, name="Ewald's bench", desc="Everything on it has been moved to the right-hand side."); P("generator", 2, -11, name="Generator", desc="It runs for an hour in the evening. The hour is voted on.")
P("f_table_trestle", -8, 9, 1, name="Card index", desc="Four hundred cards in shoe boxes, and a lamp with a green shade."); P("chair", -8, 8, solid=False); P("shelf", -11, 8, lint=False, name="Shoe boxes", desc="LIMPS. HUMS. HOLDS DOORS. SMILES."); P("w_desk_lamp", -5, 9, name="Lamp") if "w_desk_lamp" in maplib.PROPS else None
for x, z in ((-20, 8), (-12, -9), (-4, 1), (7, 9), (12, -7), (22, -5), (3, -8), (-24, 4), (-2, 12), (19, 11), (-17, 0), (5, 7)): P("lamp_floor", x, z, name="Deck lamp", light=dict(color="#ffcf94", r=8, e=1.05, flicker=.03, z=2.0))
P("fire_barrel", -3, 10, name="Fire barrel"); P("barrel", 5, -12); P("barrel", 6, -12, name="Rain water"); P("w_crate_bottles", 9, -10); P("sack_pile", 24, 5); P("notice_board", -4, 8, 0, name="Deck rules", use="window('jobs')", desc="FELT SOLES. NO RUNNING. OFF THE STREET AT FIVE. IF IT HOLDS THE DOOR, GO THROUGH IT.")
for a, it in (("auto3", [["scrap_metal", 2], ["battery", 1]]), ("auto7", [["cloth", 2], ["junk_cigarettes", 1]]), ("auto12", [["wire", 2], ["duct_tape", 1]]), ("auto5", [["scrap_metal", 2], ["junk_toy", 1]])):
    if a in O: O[a].update(name="Wreck", container={"items": it}, desc="Parked on the fifth of November at 8:41, for two hours. There is a ticket for it under the wiper.")
m.prop("sandbags", 33, 64); m.prop("sandbags", 46, 64); m.prop("crate", 48, 65, name="Tick's crate", desc="There are strokes on the lid, in sixties."); m.prop("fire_barrel", 32, 66, name="Fire barrel")
m.prop("sign_post", 50, 66, name="Sign", desc="DECK ZERO. SALVAGE, SOUP, BEDS. PLEASE WALK.")

# ---------------------------------------------------------------- the towers
TW = {}
for kid, x, y, zid, name in (("k_meridian", 104, 52, "mn_meridian", "Meridian House"), ("k_vesper", 143, 50, "mn_vesper", "Vesper Insurance"), ("k_beacon", 183, 50, "mn_beacon", "Beacon Tower")):
    m.kit(kid, x, y, id=zid, name=name, inside=False); TW[zid] = (x, 61)
for x, y, t in ((98, 65, "MERIDIAN HOUSE. Forty-one firms on fourteen floors. Somebody has polished the plate as far up as one can reach."), (137, 65, "VESPER INSURANCE. WE THINK OF EVERYTHING."), (177, 65, "BEACON TOWER. VISITORS PLEASE WAIT TO BE CALLED.")): m.prop("sign_post", x, y, name="Brass plate", desc=t)
for x in (92, 112, 131, 152, 170, 200): m.prop("g_planter", x, 65) if "g_planter" in maplib.PROPS else m.prop("bush_juniper_low", x, 65)
# the visitors' bench
m.prop("bench", 191, 62, id="mn_bench", solid=False, name="Visitors' bench", desc="Eleven days have not made it any softer.")
for i in range(5): m.prop("fence_chain", 190 + i, 65, name="Chain", desc="A brass hook, a card. VISITORS WILL BE CALLED.")
m.prop("w_newsbox", 189, 66, name="News box", text="MERKUR\nThursday morning, 6 November 2073\n\nNO CAUSE FOR CONCERN, SAYS MINISTER\n\nVESPER GIVES ITS STAFF A FUTURE: the whole house insured for Morgenrot, \"as a small thank you\". Gathering this evening in the canteen, wine is being provided.\n\nWeather: none expected.")

# ---------------------------------------------------------------- Meridian Allee
for i, x in enumerate(range(8, 206, 18)):
    lit = i in (3, 5, 6, 9); m.prop("w_streetlamp", x, 67, **({} if lit else {"unlit": True, "name": "Street lamp", "desc": "Out. Like most of them."})) if x not in (116,) else None
    if 10 < x + 9 < 206 and not (76 <= x + 9 <= 120): m.prop("w_streetlamp", x + 9, 77, **({} if i in (2, 7) else {"unlit": True, "name": "Street lamp", "desc": "Out. Like most of them."}))
JAM = [("t_car", 2, 69), ("w_wreck_sedan", 13, 72), ("w_wreck_burnt", 20, 69), ("w_wreck_wagon_red", 27, 73), ("truck_wreck", 50, 69), ("w_wreck_sedan", 56, 69), ("w_wreck_wagon_red", 64, 69), ("t_car", 71, 69), ("w_wreck_van_yellow_x", 82, 69), ("w_wreck_sedan", 89, 69), ("w_wreck_burnt", 100, 69),
       ("t_car", 121, 69), ("w_wreck_wagon_red", 128, 69), ("w_wreck_sedan", 136, 69), ("truck_wreck", 143, 72), ("w_wreck_sedan", 151, 72), ("t_car", 154, 69), ("w_wreck_burnt", 158, 72), ("w_wreck_wagon_green_x", 164, 69), ("w_wreck_sedan", 172, 72), ("w_wreck_wagon_red", 179, 72), ("t_car", 190, 69), ("w_wreck_burnt", 197, 72), ("car_wreck", 203, 69)]
CARD = ["A family's worth of suitcases on the roof, and a goldfish bowl.", "The hazard lights were on until the battery gave up. That was in 2073.", "Key in the lock, door shut, everything in its place. They got out as one gets out of a car.", "On the back seat a present, with a bow.", "It's locked. Somebody locked it.", "The seat belt is done up. There is nobody in it."]
for i, (n, x, y) in enumerate(JAM):
    r = 1 if n.endswith("_x") else 0; n = n[:-2] if r else n
    kw = dict(name="Wreck", desc=CARD[i % len(CARD)])
    if i % 4 == 1: m.container(n, x, y, r=r, items=[["scrap_metal", 1], [("cloth", "wire", "junk_toy", "junk_cards")[i % 3], 1]] if i % 8 == 1 else None, loot=None if i % 8 == 1 else "junk", **kw)
    else: m.prop(n, x, y, r, **kw)
V = m.prop("w_wreck_van_yellow", 114, 74, 1, id="mn_van", name="Cash van", dialogue="mn_van", desc="MERIDIAN CASH SERVICES. It hit the lamp post at walking pace.")
m.prop("w_streetlamp_broken", 119, 75, lint=False, name="Lamp post", desc="It has been holding up a van since 2073, or the other way about.")
m.prop("barricade", 100, 72, name="Barrier", desc="DIVERSION."); m.prop("sign_road_closed", 2, 72, name="Sign", desc="CITY CENTRE CLOSED FOR THE EVENING. WE APOLOGISE."); m.prop("w_phonebooth", 90, 77, name="Telephone box", desc="You lift the receiver. \"...one moment please, I'm putting you through...\" says a voice, and it is very close.")
m.prop("w_newsbox", 131, 77, name="News box", desc="Empty, and the coin tray has been swept."); m.prop("sign_stop", 123, 67); m.prop("sign_stop", 130, 77)
for x, y in ((18, 71), (44, 73), (70, 72), (106, 70), (126, 74), (161, 70), (186, 74), (126, 96), (70, 127), (150, 126)): m.prop("water_puddle", x, y)
for x, y in ((38, 71), (110, 72), (168, 74)): m.prop("sw_manhole", x, y, flat=True, solid=False, name="Manhole", desc="Warm air comes up through the holes, and stops, and comes again.")

# ---------------------------------------------------------------- the plaza
m.prop("w_tunnel_stairs", 94, 80, id="mn_stairs", name="Subway, Meridian Allee", dialogue="mn_stairs", desc="White on blue: MERIDIAN ALLEE.")
m.prop("wall_clock_post", 110, 80, id="mn_clock", name="Plaza clock", dialogue="mn_clock", desc="Seventeen minutes past three.")
m.prop("statue_broken", 105, 99, name="Monument", desc="THE CUSTOMER. What is left of him has a hand out.")
BENCH = [(x, y) for y in (84, 88, 92) for x in (100, 104, 108, 112, 116, 120)]
for x, y in BENCH: m.prop("bench", x, y, solid=False, name="Bench", desc="Two hollows side by side in the wood, and a polish that no varnish gives.")
for x in (102, 110, 118):
    for y in (86, 90): m.prop("tree_acacia_autumn", x, y, name="Plane tree", desc="It drops its leaves on the same day every year. They sweep them up at lunch.")
for x, y in ((98, 84), (98, 88), (98, 92), (123, 84), (123, 88), (123, 92)): m.prop("w_newsbox", x, y, name="Litter bin", desc="There is never anything in it.", unlit=True) if (x + y) % 3 == 0 else None
for x, y in ((94, 96), (94, 103), (120, 98), (120, 103), (112, 103)): m.prop("tree_acacia_autumn", x, y)
for x, y in ((98, 96), (122, 95), (108, 82), (100, 78)): m.prop("w_streetlamp", x, y, **({} if (x, y) in ((98, 96), (122, 95)) else {"unlit": True}))

# ---------------------------------------------------------------- the park
m.prop("well", 64, 90, name="Fountain", desc="Rain water, leaves, and on the bottom a layer of coins. Nobody takes them. That was the second thing that Prill's people agreed on.")
for x, y in ((58, 90), (72, 90), (58, 95), (72, 95)):
    m.prop("bench", x, y, solid=False, name="Park bench"); m.prop("tree_acacia_autumn", x + 1, y - 2, name="Plane tree")
for t, x, y in (("tree_oak_autumn", 50, 84), ("tree_beech_autumn", 58, 82), ("tree_oak_autumn", 75, 83), ("tree_birch_autumn", 83, 86), ("tree_beech_autumn", 48, 97), ("tree_birch_autumn", 55, 101), ("tree_oak_autumn", 76, 100), ("tree_beech_autumn", 84, 97), ("tree_acacia_autumn", 62, 100), ("tree_birch_autumn", 70, 84), ("tree_sapling", 53, 88), ("tree_sapling", 80, 89)): m.prop(t, x, y)
m.scatter(["bush_hazel_autumn", "bush_rosehip_autumn", "bush_sloe_autumn", "bush_ivy_mound"], 22, (45, 80, 43, 24)); m.scatter(["grass_tuft", "g_weeds", "bush_fern"], 46, (45, 80, 43, 24))
m.prop("sign_post", 89, 90, name="Sign", desc="COMPANY PARK. STAFF ONLY. ENJOY RESPONSIBLY.")

# ---------------------------------------------------------------- diner, Personnel, shop, filling station
d = buildings.stamp(m, "tb_diner", 133, 80, layout="diner_ruin", name="Diner", door=dict(open=True), zone={"enter": [say("The Lunch Counter. Every stool is turned the same way, towards the window.")]})
pe = buildings.stamp(m, "tb_brick", 148, 82, name="Personnel", door=dict(open=True, name="Personnel, lost property"), zone={"enter": [say("PERSONNEL. LOST PROPERTY. PLEASE TAKE A NUMBER. The machine gives you one. It's 413.")]}); t = pe["t"]
def R(n, x, y, r=0, **kw): a, b = t(x, y); return m.prop(n, a, b, r, **kw)
def RC(n, x, y, r=0, **kw): a, b = t(x, y); return m.container(n, a, b, r=r, **kw)
R("desk", 2, 1, id="mn_typewriter", name="Typewriter", dialogue="mn_typewriter", desc="Somebody has oiled it. VESPER INSURANCE, PERSONNEL, on the paper in the tray."); R("chair", 3, 2, solid=False)
RC("f_locker_green", 6, 1, id="mn_cardbox", items=[["mn_cards", 1]], name="Grey drawer", desc="STAFF, SMALL INDEX, A to Z."); RC("f_locker_green", 7, 1, loot="e2_files", name="Files", desc="OLD CASES. NEW CASES. CASES.")
R("rg_files", 1, 3, name="Personal files", desc="Four hundred folders. In each the same last page: *Transferred*.")
RC("f_lockers_blue", 1, 7, id="mn_keyboard", items=[["mn_van_key", 1], ["junk_spectacles", 1], ["val_watch", 1]], name="Lost property", desc="Umbrellas, one glove, a cello. On a board with hooks: keys, each with a tag and a date. Number 88 is brass.")
RC("desk", 4, 6, id="mn_stampdesk", items=[["mn_stamp", 1], ["junk_forms", 2], ["junk_stamp", 1]], name="Passes and permits", desc="RECEPTION SUPPLIES. Slips, hooks, brass cards, and a drawer for stamps.")
R("counter", 4, 9, name="Counter"); R("bench", 6, 11, solid=False); R("bench", 3, 11, solid=False); R("lamp_floor", 7, 5, unlit=True, name="Lamp"); RC("medical_cabinet", 1, 11, items=[["bandage", 2], ["painkiller", 1]], name="First aid"); R("server_rack", 7, 3, name="Time clock", desc="Three hundred and ninety-nine cards on the left, IN. One card on the right, OUT. It is the driver's.")
sh = buildings.stamp(m, "tb_shop", 168, 82, layout="shop_ruin", name="Stationer's", door=dict(open=True))
st = buildings.stamp(m, "tb_station", 22, 82, layout="station_ruin", name="Filling station", door=dict(open=True))
for x, y in ((20, 81), (24, 99), (36, 84), (37, 96), (19, 90), (33, 80), (29, 100)): m.prop("bush_ivy_mound", x, y)
for x, y in ((18, 84), (38, 90), (22, 101), (14, 95)): m.prop("tree_birch_autumn", x, y)
m.prop("w_wreck_wagon_green", 38, 84, name="Wreck", desc="It had the nozzle in when they left. The hose has become a root."); m.prop("sign_gas", 41, 80)
m.prop("w_camper_bus", 160, 84, name="Mobile canteen", desc="COFFEE, ROLLS, WARM THINGS. The hatch is down."); m.prop("cargo_container", 178, 96, name="Container"); m.prop("scrap_pile", 176, 80)
m.prop("sign_post", 146, 96, name="Sign", desc="PERSONNEL. LOST PROPERTY. PASSES. Entrance at the side."); m.prop("sign_post", 131, 95, name="Sign", desc="THE LUNCH COUNTER. 12:00 TO 12:48.")

# ---------------------------------------------------------------- the houses in Lindenstrasse
ROOM = {"alder_s": [("stove", 5, 2, 0), ("f_dresser_kitchen", 6, 2, 0), ("fridge", 7, 2, 0), ("shelf", 9, 2, 0), ("f_wardrobe", 11, 2, 0), ("f_table_round", 9, 5, 0), ("chair", 8, 5, 0), ("chair", 10, 5, 0), ("bed", 3, 5, 0), ("bed", 3, 7, 0), ("f_sideboard", 11, 6, 0)],
        "solis_s": [("bed", 2, 1, 1), ("f_wardrobe", 3, 1, 0), ("stove", 5, 1, 0), ("f_dresser_kitchen", 6, 1, 0), ("fridge", 7, 1, 0), ("shelf", 9, 1, 0), ("bed", 2, 5, 1), ("f_table_round", 8, 5, 0), ("chair", 7, 5, 0), ("chair", 9, 5, 0)],
        "aspen_s": [("stove", 8, 2, 0), ("f_dresser_kitchen", 9, 2, 0), ("fridge", 10, 2, 0), ("shelf", 12, 2, 0), ("f_wardrobe", 14, 2, 0), ("f_table_round", 11, 5, 0), ("chair", 10, 5, 0), ("chair", 12, 5, 0), ("bed", 7, 6, 1)],
        "dune_s": [("stove", 5, 2, 0), ("f_dresser_kitchen", 6, 2, 0), ("fridge", 7, 2, 0), ("shelf", 9, 2, 0), ("f_wardrobe", 11, 2, 0), ("f_wardrobe", 3, 6, 0), ("bed", 2, 6, 1), ("bed", 2, 8, 1), ("f_table_round", 7, 6, 0), ("chair", 6, 6, 0), ("chair", 8, 6, 0)]}
DUST = ["Two cups on the table, one of them washed.", "On the calendar the sixth has a ring round it: DENTIST.", "A child's drawing of a tower, with a small person at every window, waving."]
def house(kind, x, y, no, name, text=None, loot=True):
    k = m.kit("k_%s_s" % kind, x, y, id="mn_h%d" % no, name=name, enter=[say(text, "dim")] if text else None); ox, oy = k["at"]; out = []
    for p, a, b, r in ROOM["%s_s" % kind]:
        kw = {"solid": False} if p == "chair" else {}
        if loot and p in ("f_wardrobe", "fridge", "f_sideboard", "shelf"): out.append(m.container(p, ox + a, oy + b, r=r, loot={"fridge": "kitchen", "shelf": "junk"}.get(p, "junk"), **kw))
        else: out.append(m.prop(p, ox + a, oy + b, r, **kw))
    dx, dy = k["K"]["door"]; m.prop("sign_post", ox + dx + 2, oy + dy + 1, name="No. %d" % no, desc="Lindenstrasse %d." % no); k["things"] = out; return k
AG = house("alder", 112, 114, 14, "Lindenstrasse 14", "Warm. It smells of potatoes, and of candle.", loot=False)
ag = [p for p in AG["things"] if p["prop"] == "f_table_round"][0]; ag.update(name="The table", desc="White cloth, two plates, a candle. One of the forks has worn a place for itself.")
house("solis", 88, 114, 10, "Lindenstrasse 10", DUST[0]); house("dune", 62, 114, 6, "Lindenstrasse 6", DUST[1]); house("aspen", 146, 114, 20, "Lindenstrasse 20", DUST[2])
ax, ay = AG["at"]; m.light(ax + 9, ay + 6, "#ffb86a", 5, 1.0, .14, 1.3); light(ax + 6, ay + 4, "#ffcf94", 5, .7)
for t_, x, y in (("tree_apple_red", 100, 112), ("tree_beech_autumn", 76, 110), ("tree_oak_autumn", 132, 117), ("tree_birch_autumn", 160, 110), ("tree_acacia_autumn", 50, 112), ("tree_apple", 50, 119), ("tree_birch_autumn", 120, 108)): m.prop(t_, x, y)
for x in (98, 99, 100, 101, 102, 103): m.prop("fence_wood", x, 121)
for x in (52, 58, 74, 80, 134, 156, 162): m.prop("w_streetlamp", x, 130, unlit=True, name="Street lamp") if x in (58, 80, 134, 156) else None
m.prop("t_car", 92, 125, name="Wreck", desc="Somebody has swept the leaves off the windscreen."); m.prop("w_wreck_wagon_red", 138, 128, name="Wreck"); m.prop("w_wreck_burnt", 56, 127, name="Wreck"); m.prop("handcart", 104, 123, name="Handcart", desc="Potatoes, a spade. Agathe Lindner has a bed of them on the company lawn.")
m.prop("w_well", 122, 118, name="Pump") if "w_well" in maplib.PROPS else None

# ---------------------------------------------------------------- North House, the absentees
m.kit("k_north", 24, 128, id="mn_north", name="North House", inside=False)
m.prop("sign_post", 41, 122, name="Sign", desc="Chalk on a door panel: NOT HERE. THESE WERE OFF SICK."); m.prop("barricade", 42, 118); m.prop("barricade_r", 42, 124)
for x, y in ((40, 130), (38, 142), (28, 143), (42, 137)): m.prop("bed_hospital", x, y, solid=False, lint=False, name="Bed", desc="It fell nine floors and landed on its feet.")
m.container("safe", 39, 134, items=[["coin", [50, 90]], ["val_banknotes", 2]], loot="safe", lock=55, name="Office safe", desc="BEHRENS. It fell nine floors. He is at lunch.", use=["only(not flag('mn_safe'), \"give_random('pistol_silenced', 'rare')\")", "set_flag('mn_safe')"])
m.container("f_wardrobe", 43, 141, lint=False, loot="locker", name="Wardrobe"); m.container("desk", 31, 144, loot="desk", name="Desk"); m.prop("corpse_bag", 41, 145); m.prop("bone_pile", 36, 146)

# ---------------------------------------------------------------- the Kestrel, raiders
m.kit("k_kestrel", 190, 124, id="mn_kestrel", name="The Kestrel", inside=False)
m.prop("campfire", 173, 126, id="mn_kfire", name="Raiders' fire"); m.prop("tent", 170, 120, name="Tent"); m.prop("tent", 171, 131, name="Tent"); m.prop("sandbags_r", 168, 125); m.prop("w_barrel_stove", 176, 121); m.prop("crate", 175, 131)
m.container("footlocker", 176, 129, loot="crate", lock=35, name="Raiders' chest", desc="A plan of the avenue is glued inside the lid. A yellow square, ringed four times."); m.prop("scrap_pile", 174, 135); m.prop("motorcycle", 169, 135, name="Motorcycle", desc="No wheels. He sits on it in the evenings.")

# ---------------------------------------------------------------- green and rubble
m.scatter(["rubble_pile", "rock_small", "bush_dry"], 30, (2, 2, 208, 20)); m.scatter(["tree_dead_broken", "tree_birch_sick", "tree_dead_forked", "tree_birch_autumn"], 26, (2, 2, 208, 22))
m.scatter(["tree_birch_autumn", "tree_sapling", "tree_dead_forked", "tree_acacia_autumn"], 24, (46, 134, 120, 17)); m.scatter(["bush_bramble", "bush_hazel_autumn", "g_weeds", "bush_rosehip_autumn"], 60, (44, 106, 124, 45)); m.scatter(["g_weeds", "grass_tuft"], 80, (44, 106, 124, 45))
m.scatter(["rubble_pile", "rock_small", "bush_bramble", "g_weeds"], 46, (4, 104, 40, 46)); m.scatter(["rubble_pile", "rock_small", "bush_bramble", "g_weeds"], 50, (168, 100, 42, 50)); m.scatter(["tree_birch_sick", "tree_dead_broken"], 10, (4, 104, 40, 46)); m.scatter(["tree_birch_sick", "tree_dead_broken"], 12, (168, 102, 42, 48))
m.scatter(["rubble_large"], 5, (176, 138, 34, 12)); m.scatter(["bush_dry", "g_weeds", "grass_tuft"], 46, (84, 56, 128, 8)); m.scatter(["g_weeds", "grass_tuft", "bush_ivy_mound"], 20, (12, 80, 28, 24))

# ---------------------------------------------------------------- people
def A(tpl, x, y, face=2, id=None, **kw): return m.actor(tpl, x, y, id=id or tpl, face=face, **kw)
A("mn_prill", *T(21, 6), 6); A("mn_dora", *DORA["sell"][:3]); A("mn_ewald", *T(-1, -9), 6); A("mn_asch", *T(-7, 7), 2); A("mn_tick", 49, 64, 1); A("mn_agathe", ax + 7, ay + 4, 1); A("mn_mila", 192, 64, 2); A("mn_commissionaire", 187, 66, 2)
for i, (x, z, f) in enumerate(((-7, 20, 2), (6, 20, 2), (0, 8, 2)), 1): A("mn_guard", *T(x, z), f, "mn_guard%d" % i)
for i, (tp, x, z) in enumerate((("mn_digger", 11, 3), ("mn_digwoman", -22, -8), ("mn_digger", -19, -7), ("mn_digwoman", 15, -5), ("mn_digger", 5, 6), ("mn_digwoman", 18, -7)), 1): A(tp, *T(x, z), 2, "mn_folk%d" % i, wander=2)
for i, (tp, x, y) in enumerate((("raider_boss", 175, 126), ("raider_gunner", 172, 123), ("raider_scav", 171, 128), ("raider_sniper", 168, 122)), 1): A(tp, x, y, 4, "mn_kestrel%d" % i)
for i, (tp, x, y) in enumerate((("mn_absent", 39, 127), ("mn_absent", 42, 132), ("mn_absent", 40, 139), ("mn_absent", 33, 145), ("mn_absent_big", 41, 135), ("mn_absent", 27, 146), ("mn_absent", 45, 143)), 1): A(tp, x, y, 0, "mn_absent%d" % i)
N = 36; ERNST = 19; DOOR = [TW["mn_meridian"], TW["mn_vesper"], TW["mn_beacon"]]
SEATS = [(x + k, y) for y in (84, 88, 92) for x in (100, 104, 108, 112, 116, 120) for k in (0, 1)]
DAYS = {}; BLK = m.blocked()
def free(x, y): return min(((i, j) for i in range(x - 3, x + 4) for j in range(y - 3, y + 4) if not BLK[j][i]), key=lambda t: abs(t[0] - x) + abs(t[1] - y))
for i in range(1, N + 1):
    hid = "mn_ernst" if i == ERNST else "mn_h%d" % i; qx = 113 - i; dx, dy = DOOR[1] if i == ERNST else DOOR[(i * 7) % 3]; sx, sy = SEATS[(i * 5) % 36]
    A("mn_ernst" if i == ERNST else "mn_clerk_f" if i % 3 == 0 else "mn_clerk", qx, 75, 0, hid)
    up, late = round(7.55 + i * .012, 3), round(i * .004, 3); stairs = (99, 81, 97, 44)           # out of sight: a tile within Meridian House
    wk = [[up, "stroll", 104 + (i % 9) * 2, 79 + i % 3, 2], [round(7.95 + late, 3), "inside", dx, dy, dx, dy - 12]]
    noon = [[round(12 + late, 3), "seat", sx, sy], [round(12.8 + late, 3), "inside", dx, dy, dx, dy - 12]]
    day = wk + noon + [[round(17 + late, 3), "stand", qx, 75, 0], [round(19.5 + i * .006, 3), "inside", *stairs]]
    paid = wk + noon + [[round(17 + late, 3), "stroll", 104 + (i % 9) * 2, 79 + i % 3, 2], [round(17.16 + late, 3), "inside", *stairs]]
    px, py = free(50 + (i * 11) % 34, 84 + (i * 7) % 18); sunday = [[round(up + 1, 3), "stroll", px, py, 3], [round(19.5 + i * .006, 3), "inside", *stairs]]
    DAYS[hid] = {"day() % 7 == 0": sunday, "flag('mn_paid')": paid, "": day}
CH = [(p["x"], p["y"]) for p in AG["things"] if p["prop"] == "chair"]; BD = [(p["x"], p["y"]) for p in AG["things"] if p["prop"] == "bed"]
e = DAYS["mn_ernst"]; home = [[6.5, "seat", *CH[1]], [22, "sleep", *BD[0]]]; e2 = [x for x in e["flag('mn_paid')"] if x[0] < 17] + [[17.1, "stroll", ax + 9, ay + 14, 2], [17.97, "seat", *CH[1]], [22, "sleep", *BD[0]]]
DAYS["mn_ernst"] = {"flag('mn_ernst_home')": home, "flag('mn_paid')": e2, "day() % 7 == 0": e["day() % 7 == 0"], "": e[""]}
DAYS["mn_agathe"] = [[6.5, "post"], [17.9, "seat", *CH[0]], [20, "post"], [22.3, "sleep", *BD[1]]]
DAYS["mn_mila"] = {"flag('mn_mila_free')": [[6, "stand", 50, 65, 3], [12, "fire", *T(10, -1)], [13, "stand", 50, 65, 3], [19, "fire", *T(10, -1)], [22, "sleep", *T(19, -11)]], "": [[0, "seat", 191, 62]]}
DAYS["mn_tick"] = {"flag('mn_mila_free')": [[6, "post"], [12, "fire", *T(10, -1)], [13, "post"], [19, "fire", *T(10, -1)], [21, "sleep", *T(22, -11)]], "": [[5, "post"], [23, "sleep", *T(22, -11)]]}
DAYS["mn_commissionaire"] = {"flag('mn_taxi')": [[0, "stand", 186, 68, 2]], "": [[0, "post"]]}
DAYS["mn_prill"] = [[6, "post"], [19.6, "fire", *T(10, -1)], [22, "sleep", *T(19, -8)]]; DAYS["mn_dora"] = [[5.5, "sell", *DORA["sell"]], [21, "fire", *T(10, -1)], [22.5, "sleep", *T(22, -8)]]
DAYS["mn_asch"] = [[7, "post"], [7.55, "stand", 92, 82, 0], [8.2, "post"], [16.9, "stand", 90, 78, 7], [19.7, "post"], [23.5, "sleep", *T(10, -1)]]
DAYS["mn_ewald"] = [[7, "post"], [18, "fire", *T(10, -1)], [22, "sleep", *T(10, -1)]]
for i in range(1, 7): DAYS["mn_folk%d" % i] = [[round(6.5 + i * .05, 2), "post"], [12, "seat", *T(10 + i % 2, -3)] if i < 3 else [12, "stroll", *T(14, 1), 3], [13, "post"], [round(18.5 + i * .1, 2), "fire", *T(10, -1)], [round(22 + i * .1, 2), "sleep", *T(10, -1)]]
maplib.daily("meridian_quarter", DAYS)

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 6, 75); m.spawn("from_world", 6, 75); m.spawn("plaza", 110, 96)
m.exit(0, 64, 1, 15, "world", name="Meridian Allee, out of the city"); m.exit(W - 1, 64, 1, 15, "world", name="Meridian Allee, into the city")
m.trigger("mn_t_queue", 84, 72, 30, 2, [say("They stand one pace apart. Nobody pushes. Nobody has pushed for a hundred and twenty-four years.", "dim")], **{"if": "hour() >= 17.1 and hour() < 19.4 and not flag('mn_paid')"})
m.trigger("mn_t_sick", 43, 112, 3, 16, [say("Somebody coughs. It comes from nine floors up, and from the ground, and from behind you.", "bad")])

if "--ascii" in sys.argv:
    b = m.blocked(); at = {(a["x"], a["y"]): "@" for a in m.actors}
    for j in range(0, H, 1): print("%3d %s" % (j, "".join(at.get((i, j), "#" if b[j][i] else {"asphalt": "=", "concrete_cracked": "-", "gravel": ":", "grass_lush": "'", "cobble": "o"}.get(m.fl[j][i], " ")) for i in range(W))))
m.seats((152, 87), (31, 143), name="Chair")
m.save()
