"""Weltkauf from outside: the front with its eight letters, the glasshouse, and the car park for four thousand.
Run: ~/tools/venv/bin/python tools/maps/weltkauf.py      -> data/maps/weltkauf.json (people, talk, quests: data/*/weltkauf.json; docs/ARCHITECTURE.md section 48)
Layout: the front stands along y 7-8 and goes on beyond both edges of the map (roofs, dome and glass roofs behind it: tools/art_weltkauf_d.py, drawn outside the map at y < 0): windows and blank panels, the way down to level P at x 12-19, the main entrance at x 36-53, the glasshouse from x 62 on, fallen in at x 110-117. In front of it a pavement (y 9-13) and a drive (y 14-20), then the rows of bays with the footpath to the
entrance between them (x 41-48), hedges and trees on the strips between the rows, the road in the south (y 92-98) with the pylon. The Bargain Hunters have their fires in front of the way down to level P."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from kladivo_works import say, txt
import weltkauf_people
ALWAYS = {"from": 0, "to": 24}; OPEN, SHUT, DARK, LIT = "flag('wk_open')", "not flag('wk_open')", "flag('wk_dark')", "not flag('wk_dark')"; HUNT = "not flag('wk_hunters_gone')"
m = Map("weltkauf", "Weltkauf, car park", 124, 104, floor="grass_dry", music="wasteland", amb="wind", region="rhine_republics", biome="overgrown", weather=["overcast", "clear", "overcast", "fog", "rain", "clear"], spawn_face=6,
        first_enter=[txt("Weltkauf", "You see the letters first. Each of them is as tall as a house, and the third one is lit. It has been lit since 2073, and nobody has come to turn it off.\\n\\nThen the car park. Four thousand spaces, and in the first rows they are all still standing there, with flat tyres and trees growing through the bonnets, as close to the entrance as they could get.\\n\\nIt is quite still. If you hold your breath you can hear music."), "set_flag('wk_found')", "set_hostile('wk_hunters', true)", "set_hostile('wk_plants', true)"])
m.rng = R = random.Random(4000); P = m.prop; W, H = 124, 104
# ---------------------------------------------------------------- ground
m.fill(3, 8, 119, 92 - 8, "asphalt"); m.fill(3, 9, 119, 5, "concrete"); m.fill(0, 92, W, 7, "asphalt"); m.fill(0, 90, W, 2, "concrete_cracked"); m.fill(0, 99, W, 1, "concrete_cracked"); m.fill(41, 14, 8, 78, "cobble"); m.fill(0, 0, W, 8, "concrete")
for y in (44, 67): m.fill(8, y, 32, 2, "grass_dry"); m.fill(50, y, 66, 2, "grass_dry")
m.patches("grass_dry", 30, .8, 2.2, rect=(4, 24, 116, 66), only=["asphalt"]); m.patches("concrete_cracked", 16, 1, 2.4, rect=(4, 15, 116, 75), only=["asphalt"]); m.patches("mud", 7, .8, 1.8, rect=(4, 60, 116, 30), only=["asphalt"])
for x in range(0, W): [m.keep.add((x, y)) for y in range(93, 98)]
# ---------------------------------------------------------------- the front
def front(n, x, w=8, lit=None, **kw): m.block(x, 7, w, 2, 1); P("%s_x" % n, x, 7 if w != 8 else 8, lint=False, solid=False, **dict({"lit": ALWAYS} if lit else {}, **kw))
F = dict(name="The front", desc="Ten metres of cream and petrol. Behind the glass stands the last window of the year: a family of four, having breakfast. They are made of wax. One of them has moved.")
front("wk_fac_a", 4, **F); front("wk_garage", 12, lit=True, name="Level P", id="wk_ramp", dialogue="wk_garage", desc="The way down to the car park. A barrier, a roller door behind it, and behind that nothing but dark. It smells of wax."); front("wk_fac_b", 20, **dict(F, desc="Boarded up, from the inside. Between the boards there is light, and now and then something passes in front of it.")); front("wk_fac_a", 28, **F)
m.block(36, 7, 18, 2, 1)
E_ = dict(lint=False, solid=False, name="Main entrance")
P("wk_entrance_x", 36, 7, id="wk_main", to="map:weltkauf_mall:from_outside", desc="Three gates of steel, each as high as a house. Under the middle one somebody has wedged gas pipes. The gap is as high as your knee, and the edges are worn smooth, by stomachs.", lit=ALWAYS, **dict(E_, **{"if": "not flag('wk_open') and not flag('wk_stay')"}))
P("wk_entrance_x", 36, 7, id="wk_main_stay", to="map:weltkauf_mall:from_outside", desc="The gap under the middle gate has been closed with a new steel plate. Beside it there is a little door for staff now. It opens by itself, for you, and says good morning.", lit=ALWAYS, **dict(E_, **{"if": "flag('wk_stay')"}))
P("wk_entrance_x", 36, 7, id="wk_main_open", to="map:weltkauf_mall:from_outside", desc="The gates are up. Warm air comes out, and music, and the smell of soup. It has been waiting for a hundred and twenty-four years to do that.", lit=ALWAYS, **dict(E_, **{"if": "flag('wk_open') and not flag('wk_dark')"})); P("wk_entrance_x", 36, 7, id="wk_main_dark", to="map:weltkauf_mall:from_outside", desc="The gates are up. Inside it is dark, and somebody is calling a name, and somebody else is answering.", **dict(E_, **{"if": DARK}))
front("wk_fac_c", 54, **dict(F, desc="A lorry drove into it in the first winter. They took the lorry apart, from the inside, and closed the hole with refrigerators."))
# the glasshouse: bays of eight metres with a gable each, and behind each of them two more of roof
GH = dict(lint=False, solid=False, name="Glasshouse", desc="Eight metres of green glass to the ridge, and behind it another eight, and another. Something has laid a leaf against it from the inside, as large as a door.")
for i, x in enumerate(range(62, 142, 8)):
    if x != 110: x < W and m.block(x, 7, min(8, W - x), 1, 1); P("wk_gh_" + "aababbaaba"[i], x, 0, **GH)
    for j in (1, 2): P("wk_ghr_" + "abaabbabaabababaabba"[2 * i + j - 1], x, -8 * j, **GH)
P("wk_gh_hole", 110, 0, lint=False, solid=False, name="Glasshouse", desc="This bay came down in 2110. The ribs are still there. Behind them it is green, and it does not end.")
# the building itself: it goes on beyond both edges of the map, and behind the front there is a roof one could land on
for x, n in ((-4, "b"), (-12, "a"), (-20, "b")): P("wk_fac_%s_x" % n, x, 8, lint=False, solid=False, **F)
m.block(0, 7, 4, 2, 1); ROOF = dict(lint=False, solid=False, lift=9.72, zb=-700, name="The roof", desc="Eighteen hectares of roofing felt. There were plans for a heliport.")
for j, row in enumerate(("aebacacbae", "ccdcacccdc", "abfeabaefb")):
    for i, c in enumerate(row): P("wk_roof_" + c, -18 + 8 * i, -1 - 8 * j, **dict(ROOF, **({"lit": {"from": 17, "to": 8}, "if": LIT} if c in "cd" else {}))); c in "cd" and P("wk_roof_" + c, -18 + 8 * i, -1 - 8 * j, **dict(ROOF, **{"if": DARK}))
for q in (LIT, DARK): P("wk_dome", 42, -10, lint=False, solid=False, lift=9.72, zb=-400, name="The dome", desc="Glass over the rotunda. Under it there is a fir tree, and it is lit.", **dict({"if": q}, **({"lit": {"from": 17, "to": 8}} if q == LIT else {})))
for j in range(3): P("wk_flank_y", 62, -1 - 8 * j, lint=False, solid=False, zb=-200, name="The side", desc="Ten metres of concrete.")
m.meta["border"] = {"closed": {}, "rects": [[-24, -24, W + 48, 32]]}      # no tree grows where the building stands
m.block(110, 7, 8, 1, 1); m.exit(110, 8, 8, 1, to="map:weltkauf_mall:from_garden", label="In through the broken glass"); m.fill(109, 8, 10, 6, "mud")
for x, y in ((110, 9), (115, 10), (117, 9)): P("rubble_pile", x, y, name="Fallen glass", solid=False, flat=True, desc="Panes, putty, and a dog's collar.")
m.scatter(["bush_ivy_mound", "bush_fern", "overgrowth_ivy_a", "overgrowth_roots_a", "bush_bramble"], 12, rect=(106, 9, 15, 7), floors=["mud", "concrete", "asphalt"])
# ---------------------------------------------------------------- the pavement
for x in (30, 59, 66): P("wk_planter", x, 11, lint=False, name="Bench", desc="Round a tub. Something real has grown in it in the meantime.")
P("wk_trolleys_x", 54, 10, lint=False, name="Trolleys"); P("wk_trolleys_x", 57, 10, lint=False, name="Trolleys", desc="Chained together. In the first one sits a doll, looking forward."); P("wk_bin", 33, 12, lint=False, name="Bin"); P("wk_board_x", 63, 12, lint=False, name="Opening hours", text="WELTKAUF\\n\\nMon to Fri . . 9 to 8\\nSat . . . . . . 9 to 4\\n\\nFROM 7 NOVEMBER 2073:\\nCLOSED", lit=ALWAYS, desc="Lit from behind.")
P("wk_ropes_x", 38, 13, lint=False, name="Ropes", desc="PLEASE QUEUE HERE."); P("wk_ropes_x", 48, 13, lint=False, name="Ropes", desc="PLEASE QUEUE HERE.")
# Joost and his cart: as near to the gap as one can get without being seen from the fires
P("handcart_sacks", 57, 16, lint=False, name="Handcart", desc="Onions, in sacks. On the handle there is a row of notches, seven years long."); P("wk_mattress_x", 58, 15, lint=False, name="Mattress", desc="From Furniture, by way of the Hunters. He paid for it.", solid=False); P("crate", 59, 17, name="Crate", desc="Tins, without labels. He sorts them by sound."); P("campfire", 60, 15, name="Fire", desc="Small, and behind a crate, so that one cannot see it from over there.")
# ---------------------------------------------------------------- the rows
def bays(x0, x1, y, south, full):
    for x in range(x0, x1 - 1, 3):
        P("wk_bay_x", x, y, lint=False)
        if R.random() > full: continue
        k = R.choice(("w_wreck_sedan_r", "w_wreck_wagon_green", "w_wreck_wagon_red_r", "w_wreck_van_yellow", "car_wreck_r", "w_wreck_burnt_r"))
        d = dict(name="Wreck", lint=False, desc=R.choice(("On the back seat there is a carton: ONE SOFA, KNOCKED DOWN. They had already been, then.", "A birch has come up through the bonnet and out at the window, politely.", "The boot is open. In it there is a list: milk, bread, screws, something nice for Annegret.", "The handbrake is on. He was a careful man.", "A parking disc on the dashboard. It says: back at 20:00.")))
        if not m.free(x, y, 2, 5) and y < 24: continue
        if R.random() < .16: m.container(k, x, y, loot="wk_trunk", **d)
        else: P(k, x, y, **d)
for y, s, f in ((24, 1, .30), (34, 0, .62), (39, 1, .55), (46, 1, .42), (57, 0, .34), (62, 1, .26), (69, 1, .18), (80, 0, .12)):
    bays(9 if y > 30 else 30, 40, y, s, f); bays(50, 115, y, s, f)
# strips with trees between the rows, hedges that nobody has cut
for y in (44, 67):
    for x in range(10, 116, 9):
        if 39 <= x <= 50: continue
        P(R.choice(("tree_birch_green", "tree_beech", "tree_acacia_green")) if (x + y) % 2 else "tree_birch_green", x, y, lint=False, name="Tree", desc="Planted in 2071, for the shade.")
    m.scatter(["bush_hazel", "bush_bramble", "bush_fern", "bush_ivy_mound"], 26, rect=(8, y, 108, 2), floors=["grass_dry"])
for x, y in ((31, 21), (84, 21), (70, 52), (100, 52), (22, 52), (34, 75), (80, 75)): P("wk_shelter_x", x, y, lint=False, name="Trolley shelter", desc="A Mark for each one brought back. There are eleven Marks in it.")
for x, y in ((40, 30), (49, 30), (40, 54), (49, 54), (40, 78), (49, 78), (84, 30), (84, 54), (84, 78), (116, 42), (116, 66), (6, 42), (6, 66)): P("w_streetlamp" if (x, y) in ((40, 30), (49, 54), (84, 78)) else "w_streetlamp_broken", x, y, lint=False, name="Lamp", **({"lit": {"from": 18, "to": 7}, "if": LIT} if (x, y) in ((40, 30), (49, 54), (84, 78)) else {}))
for y in (25, 47, 71, 86): P("wk_zebra_y", 43, y, lint=False)
P("wk_pylon_x", 53, 87, lint=False, name="The sign", desc="Sixteen metres. WELTKAUF. PARKING 4000. LAST DAY. Crows sit on the W. One can see it from Weinsberg, on a clear night.", lit=ALWAYS, **{"if": LIT}); P("wk_pylon_x", 53, 87, lint=False, name="The sign", desc="Sixteen metres, and for the first time since 2071 it is dark.", **{"if": DARK})
# the motorway bus that brought the last customers
P("w_camper_bus", 66, 88, lint=False, name="Shuttle bus", desc="WELTKAUF EXPRESS. FREE. EVERY HALF HOUR."); P("wk_board_x", 37, 89, lint=False, name="Prices", text="PARKING\\n\\n4000 SPACES\\nFREE ON THE LAST DAY", desc="Shot at, a long time ago."); P("w_phonebooth", 72, 90, lint=False, name="Telephone box", desc="The receiver is off. Somebody was told to hold the line.")
# ---------------------------------------------------------------- the fires of the Bargain Hunters, in front of the way down
for x, y in ((10, 21), (14, 21), (22, 22)): P("wk_raid_x", x, y + 3, lint=False, name="RETURNS", desc="Trolleys, car doors, and dummies on poles with a price tag round their necks.", **{"if": HUNT})
P("fire_barrel", 18, 17, name="Fire barrel"); P("fire_barrel", 13, 20, name="Fire barrel"); P("wk_sofa_b_x", 15, 16, lint=False, name="Sofa", desc="Range TORSTEN. It has been rained on. They keep a cloth over it, and never use the cloth."); P("wk_armchair_y", 10, 17, lint=False, name="Armchair", desc="They carried it out to have a view."); P("wk_loot_x", 21, 14, lint=False, name="Returns desk, branch", desc="BARGAINS."); P("wk_mattress_y", 5, 15, lint=False, name="Mattress"); P("wk_mattress_y", 5, 18, lint=False, name="Mattress"); P("tent", 5, 22, lint=False, name="Tent", desc="Range TRAVEL. FOURTEEN DAYS OF SUN.")
m.container("footlocker", 8, 15, loot="bk_ammo_t2", name="Small parts", lock=30); m.container("crate_large", 8, 18, loot="bk_supply_t2", name="Returned goods"); P("wk_trolleys_x", 24, 17, lint=False, name="Trolleys"); m.light(17, 18, "#ffb060", 7, .8, .08, 1.4)
# ---------------------------------------------------------------- edges
m.scatter(["bush_hazel", "bush_bramble", "tree_birch_green", "bush_fern", "tree_acacia_green"], 46, rect=(0, 100, W, 4), floors=["grass_dry"]); m.scatter(["bush_bramble", "bush_hazel", "tree_birch_green"], 20, rect=(0, 10, 3, 80), floors=["grass_dry"]); m.scatter(["bush_bramble", "bush_hazel", "tree_beech"], 20, rect=(122, 10, 2, 80), floors=["grass_dry"])
m.scatter(["overgrowth_moss_a", "overgrowth_leaves", "bush_fern"], 40, rect=(4, 24, 116, 64), floors=["grass_dry"])
# ---------------------------------------------------------------- in and out
m.spawn("default", 45, 93); m.spawn("from_mall", 45, 11); m.spawn("from_garden", 113, 12); m.spawn("from_deck", 16, 12); m.exit(0, 92, 1, 7, label="The road west"); m.exit(W - 1, 92, 1, 7, label="The road east"); m.exit(40, H - 1, 12, 1, label="Away from the letters")
m.zone("wk_park", 3, 22, 118, 68, name="Car park", indoor=False); m.zone("wk_front", 3, 7, 118, 14, name="In front of the Weltkauf", indoor=False)
for x, c in ((45, "#ffd9a0"),): m.light(x, 11, c, 8, .8, .03, 3.5, **{"if": LIT})
m.light(45, 12, "#ffe8c8", 10, .8, .0, 1.2, **{"if": "flag('wk_open') and not flag('wk_dark')"})
weltkauf_people.outside(m, dict(HUNT=HUNT))
m.meta["voices"] = [{"id": "music", "amb": "mall_hum", "x": 45, "y": 8, "db": -14, "fall": 1.0, "reach": 26, "if": LIT}]
if __name__ == "__main__":
    ok = m.validate(); m.save(); print("weltkauf", "OK" if ok else "HAS PROBLEMS", len(m.props), "props", len(m.actors), "actors")
