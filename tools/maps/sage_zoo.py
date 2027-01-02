"""Sage Zoo: a town of the Rhine Republics whose people live inside the enclosures, because the fences keep the beasts out.
Run: ~/tools/venv/bin/python tools/maps/sage_zoo.py [--ascii]      -> data/maps/sage_zoo.json (needs data/kit.json, tools/kit.py)
The park is the Afterlight zoo in its real size (tools/data/zoo_plan.json); tile = metre from the centre of the park + (CX, CZ).
Each of the eight enclosures is 46 x 60 m behind bars, its gate is in the middle of the south side:
  lions, the Director's den        palm house, the Kornblums     bears, the lookouts       bison, workshop and wards
  savanna stable, for visitors     aviary, the school            lagoon, the fisher        reptile house, council and beds
  (0, 0) the elephant and the market     (0, 98) the gate     y 221-289 forecourt: car park, road, the traders' fire
Gates, bell and the beasts of the night are in scripts/world/ext/zoo.gd, the people in data/actors/zoo.json."""
import sys, os, json, math, random, re
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
for f in ("grass_lush", "meadow", "asphalt_overgrown", "leaf_litter", "moss", "farmland"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)
Z = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../data/zoo_plan.json')))

W, H, CX, CZ = 290, 290, 145, 110
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("sage_zoo", "Sage Zoo", W, H, floor="grass_dry", music="settlement", amb="town_day", region="rhine_republics", water_look="pond", wildlife=False, zoo=[CX, CZ], croc={"feed": [176, 165]},
        weather=["clear", "overcast", "overcast", "rain", "fog", "clear"], spawn_face=6, border_force={"n": "trees", "w": "trees"}, on_enter=["shells()", "zoo()"],
        first_enter=["show_text('Sage Zoo', 'The ticket office is still there. Somebody has painted over the prices: VISITORS FREE. BE INSIDE BY EIGHT.\\n\\nBehind the gate the paths run as straight as on the day when they were laid. There are eight big enclosures with iron bars, and there is washing on the bars, and smoke, and a smell of fried onions. The people are in the cages.\\n\\nOn the paths there is nobody at all, only droppings. They are quite large.')",
                     "discover('sage_zoo')"])
m.rng = random.Random(226718); R = m.rng
def light(x, y, c="#ffd9a0", r=6, e=.9, fl=.03, z=2.2): m.light(x, y, c, r, e, fl, z)
PLOT = {k: (CX + v[0], CZ + v[1]) for k, v in Z["plots"].items()}
def at(k): a, b = PLOT[k]; return lambda x, z: (a + x, b + z)
def put(k, pid_, x, z, r=0, **kw): a, b = at(k)(x, z); return m.prop(pid_, a, b, r, **kw)
def box(k, pid_, x, z, r=0, **kw): a, b = at(k)(x, z); return m.container(pid_, a, b, r=r, **kw)

# ---------------------------------------------------------------- ground
m.patches("meadow", 150, 2, 6); m.patches("leaf_litter", 46, 1.5, 4, rect=(0, 0, W, 220))
y = CZ - 108
for k, row in Z["rows"]:
    for _ in range(k):
        x = CX - 144
        for n, c in re.findall(r"(\d+)(.)", row):
            for i in range(int(n)):
                f = {"g": "meadow", "p": "concrete_cracked", "w": "water"}.get(c)
                if f: m.fl[y][x + i] = f
                if c == "p": m.keep.add((x + i, y))
            x += int(n)
        y += 1
m.patches("grass_lush", 70, 2, 5, rect=(0, 0, W, 218), only=["meadow"]); m.patches("grass_dry", 50, 1.5, 3.5, rect=(0, 0, W, 218), only=["meadow"]); m.patches("moss", 24, 1, 2.5, rect=(0, 0, W, 218), only=["meadow"])
m.patches("gravel", 26, 1, 2.4, rect=(0, 0, W, 218), only=["concrete_cracked"]); m.patches("dirt", 30, 1, 2.2, rect=(0, 0, W, 218), only=["concrete_cracked"])
PV = "concrete_cracked"
m.fill(120, 206, 50, 28, PV); m.fill(139, 234, 12, 34, PV)                                                      # the square in front of the gate, the way to the road
m.fill(48, 226, 68, 38, "asphalt_overgrown"); m.patches("asphalt", 26, 2, 4, rect=(48, 226, 68, 38), only=["asphalt_overgrown"]); m.patches("grass_dry", 20, 1, 2.6, rect=(48, 226, 68, 38))
m.fill(116, 240, 24, 6, "asphalt_overgrown")
m.fill(0, 268, W, 8, "asphalt"); m.patches("asphalt_overgrown", 34, 1, 2.6, rect=(0, 268, W, 8), only=["asphalt"]); m.fill(0, 266, W, 2, PV); m.fill(139, 264, 12, 4, PV)
for a, b, c, d in ((0, 266, W, 10), (139, 206, 12, 62), (48, 226, 68, 38), (116, 240, 24, 6)):
    for i in range(a, a + c):
        for j in range(b, b + d): m.keep.add((i, j))

# ---------------------------------------------------------------- the wall: the edge of the map in the north and west
WALL = dict(solid=False, name="Zoo wall", desc="Three metres of concrete. On this side somebody has painted the sea on it, once.")
for i in range(29): m.prop("z_wall_x", i * 10, 0, **WALL)
for i in range(22): m.prop("z_wall_z", 0, i * 10, **WALL); m.prop("z_wall_z", 288, i * 10, **WALL)
m.block(0, 0, W, 2); m.block(0, 2, 2, 218); m.block(288, 2, 2, 218)
for i in (*range(12), *range(17, 29)): m.prop("z_wall_x", i * 10, 218, **WALL)
m.prop("z_wall_x", 115, 218, **WALL); m.prop("z_wall_x", 165, 218, **WALL)
m.block(0, 218, 125, 2); m.block(165, 218, 125, 2)
for x in (124, 165): m.prop("z_wall_z", x, 209, **WALL); m.block(x, 209, 2, 11)
G = m.kit("z_gate", CX, CZ + 98, id="zoo_gate", name="Sage Zoo")

# ---------------------------------------------------------------- bars round the eight enclosures, a gate that slides (ext/zoo.gd)
FENCE = dict(solid=False, name="Bars", desc="Three metres eighty, iron, and painted every spring, on the inside. Facing out, at the height of a hand, are the bite marks.")
for k in ("lions", "palm_hall", "bears", "bison", "savanna", "sky_cage", "lagoon", "reptiles"):
    x, z = PLOT[k]
    for a, n in ((-23, "zf_x20"), (-3, "zf_x20"), (17, "zf_x6")): m.prop(n, x + a, z - 30, **FENCE)
    for a in (-30, -10, 10): m.prop("zf_z20", x - 24, z + a, **FENCE); m.prop("zf_z20", x + 23, z + a, **FENCE)
    m.prop("zf_x20", x - 23, z + 30, **FENCE); m.prop("zf_x20", x + 3, z + 30, **FENCE)
    for a, b in ((-24, -30), (23, -30), (-24, 30), (23, 30)): m.prop("zf_post", x + a, z + b, solid=False)
    m.prop("zf_gate", x - 3, z + 30, solid=False, name="Gateway")
    m.prop("zf_x6", x + 3, z + 30, id="zoo_g_" + k, solid=False, zoo_gate=k, use="zoo('gate', '%s')" % k, name="Gate", desc="It runs on a rail. Open from five in the morning until eight in the evening." if k != "lions" else "The only gate in the zoo that is shut by day, and open at night.")
    m.block(x - 24, z - 30, 48, 1, 2); m.block(x - 24, z - 29, 1, 60, 2); m.block(x + 23, z - 29, 1, 60, 2); m.block(x - 24, z + 30, 21, 1, 2); m.block(x + 3, z + 30, 21, 1, 2)

# ---------------------------------------------------------------- what the architect left
KIT = {}
for k, kid in (("lions", "z_lions"), ("palm_hall", "z_palm_hall"), ("bears", "z_bears"), ("bison", "z_barn"), ("savanna", "z_barn"), ("sky_cage", "z_dome"), ("lagoon", "z_lagoon"), ("reptiles", "z_reptiles"), ("mara", "z_elephant")):
    KIT[k] = m.kit(kid, *PLOT[k], id="zoo_" + k, pave="farmland" if k == "palm_hall" else None if k in ("sky_cage", "lions", "bears", "lagoon", "mara") else PV, grass=k in ("sky_cage", "lions", "bears", "lagoon"), inside=k != "sky_cage", **({"grass_in": True} if k == "sky_cage" else {}))
for k in ("bison", "savanna"): m.kit("z_tank", *PLOT[k], id="zoo_tank_" + k); m.kit("z_shelter", *PLOT[k], id="zoo_shelter_" + k)
m.kit("z_boulders", *PLOT["bears"], id="zoo_boulders", pave=None, grass=True)
for i, (x, z) in enumerate(((0, 0), (9, 4), (18, 7))): m.kit("z_platform", PLOT["bears"][0] + x, PLOT["bears"][1] + z, id="zoo_platform%d" % i, pave=None, grass=True)
SIGNS = {"lions": "PANTHERA LEO. Below, in another hand: THE DIRECTOR. Ursus cinereus. Came in the winter of '81 through a gate that somebody had forgotten. Nobody has ever told her that she does not work here.",
         "palm_hall": "FAMILY KORNBLUM. Homo sapiens. Omnivorous. Four individuals. Active from five in the morning. Do not tap on the glass.",
         "bears": "THE BROTHERS SEDLMAYR. Homo sapiens. Two males. Not compatible. Please do not ask which is the elder.",
         "bison": "THE KEEPERS. Homo sapiens. Seldom asleep. If a gate is open that ought to be shut, tell one of these.",
         "savanna": "VISITORS. Homo sapiens (migratory). Numbers vary. Harmless if they are fed.",
         "sky_cage": "HERR VOGT. Homo sapiens. One specimen, the last of his kind, he says. Below: SCHOOL, if it isn't raining in.",
         "lagoon": "RUBEN AND PETRA HAAS. Homo sapiens. A pair. They mate for life. Do not put your hand into the water.",
         "reptiles": "COUNCIL AND DORMITORY. Homo sapiens. Sixteen individuals. Cold-blooded before breakfast."}
SIGN = {"bears": (-9, 31), "lions": (-9, 31), "bison": (-9, 31), "savanna": (-9, 31), "reptiles": (-9, 31), "palm_hall": (-9, 31), "sky_cage": (-9, 31), "lagoon": (5, 31)}
for k, (x, z) in SIGN.items(): put(k, "z_sign_" + k, x, z, id="zoo_sign_" + k, solid=False, name="Sign", desc=SIGNS[k])
for k in ("palm_hall", "reptiles"): put(k, "z_planter", -13, 12, name="Raised beds"); put(k, "z_planter", 5, 12, name="Raised beds")

# ---------------------------------------------------------------- furniture of the park, trees and boulders
OCC = m._occupied()
for n, v in Z["things"].items():
    for e in v:
        pid_ = {"zoo_laterne": "z_laterne", "zoo_bank_x": "z_bank_x", "zoo_bank_z": "z_bank_z", "zoo_muelleimer": "z_muelleimer"}[n]; w, h = m.size(pid_); x, z = round(CX + e[0] - w / 2), round(CZ + e[1] - h / 2)
        if (x, z) in OCC: continue
        m.prop(pid_, x, z, **({"light": dict(color="#ffe0b0", r=8, e=1.0, flicker=.02, z=4.2)} if n == "zoo_laterne" and len(e) < 3 else {}), **({"solid": False} if "bank" in n else {}))
B = m.blocked(); OCC = m._occupied()
def tree(x, z, s):
    x, z = round(x), round(z); w, h = m.size(s)
    if (x, z) == (26, 130): return                                    # it would grow into the wall of the lodge
    if not all(m.inside(a, b) and not B[b][a] and (a, b) not in OCC and m.fl[b][a] not in ("water", PV) for a in range(x, x + w) for b in range(z, z + h)): return
    m.prop(s, x, z); OCC.update((a, b) for a in range(x, x + w) for b in range(z, z + h))
LEAF = ["tree_oak", "tree_oak_autumn", "tree_beech_autumn", "tree_birch", "tree_beech"]; BARE = ["tree_dead", "tree_dead_gnarled", "tree_dead_forked"]
for i, (x, z, h, bare) in enumerate(Z["trees"]):
    if (round(x), round(z)) != (-119, 20): tree(CX + x, CZ + z, BARE[i % 3] if bare else LEAF[i % 5])
for k, v in Z["exhibits"].items():
    a, b = PLOT[k]
    for x, z, h, s in v["trees"]:
        if k == "sky_cage" and 11 < math.hypot(x, z) < 21: continue
        tree(a + x, b + z, s)
    for x, z, s in v["rocks"]: tree(a + x - 2, b + z - 1, s)

# ---------------------------------------------------------------- the middle of the park: the elephant, the market, the clock
KIT["mara"]["elephant"].update(name="Mara", dialogue="zoo_elephant", desc="An elephant in bronze, larger than life. One of her knees is as bright as gold.")
def mid(pid_, x, z, r=0, **kw): return m.prop(pid_, CX + x, CZ + z, r, **kw)
MK = {"zoo_samira": m.stall("tinker", CX - 18, CZ - 10, "blue", name="Samira's stall", desc="Saucepans, boots, lamp oil. Everything hangs so that it can be taken down in four minutes.")}; mid("crate", -20, -9); mid("sack_pile", -15, -9, name="Sacks"); mid("handcart", -22, -8, name="Samira's cart", desc="Packed by ten to eight, every evening since the evening when it wasn't.")
MK["zoo_lise"] = m.stall("bread", CX + 14, CZ - 10, "red", name="Lise's stall", desc="A striped roof, an oven on wheels, and a queue that knows each other by name."); mid("w_barrel_stove", 17, -9, name="Oven"); mid("cooking_pot", 18, -8, name="Bean soup"); mid("table_round", 21, -6, name="Standing table"); mid("table_round", 24, -7, name="Standing table")
MK["zoo_petra"] = m.stall("fish", CX - 11, CZ + 14, "green", "y", name="Fish stall", desc="Carp, by the head. Two heads count as one."); mid("barrel", -10, 18, name="Live carp", desc="It looks at you with all of its eyes.")
MK[""] = m.stall("cloth", CX - 11, CZ - 20, "rust", "y", name="Exchange", desc="Children's clothes, in sizes. You bring the last size and take the next one."); mid("crate", -10, -15)
mid("wall_clock_post", 4, 12, name="Zoo clock", desc="Underneath it hangs the feeding bell, as big as a bucket. The rope has been darkened by hands. OTTILIE ONLY.")
mid("notice_board", -4, 12, name="Notice board", use="window('jobs')", desc="LOST, FOUND, WANTED. And a list: who was late last month, and by how many minutes.")
for x, z in ((-5, 18), (3, 18)): mid("z_bank_x", x, z, solid=False, name="Bench", desc="Made for looking at an elephant.")
for x, z in ((-13, -8), (20, -9), (-9, 13), (-9, -14)): mid("w_lantern", x, z, name="Market lamp")

# ---------------------------------------------------------------- the lions: where the Director lives
L = at("lions")
for x, z in ((-2, -5), (-1, -5), (-2, -4), (0, -6)): put("lions", "f_bedding" if "f_bedding" in maplib.PROPS else "sw_nest", x, z, flat=True, solid=False, name="Old coats", desc="Winter coats, forty or so. Everybody in the town has given one. She has sorted them.")
put("lions", "bone_pile", 4, -3, name="Bones", desc="Goat, mostly. They have been put in a heap. She is a tidy animal."); put("lions", "bone_pile", -6, -7); put("lions", "log_fallen", 5, -7, name="Scratching log"); put("lions", "water_puddle", -6, -2, name="Trough", flat=True, solid=False)
light(*L(0, -4), "#8fa8c8", 7, .5, 0, 1.0)

# ---------------------------------------------------------------- palm house: the Kornblums
IN = lambda k, t: [say(t)]
def crops(k, xs, zs, kinds, **kw):
    for i, x in enumerate(xs):
        for j, z in enumerate(zs): put(k, kinds[(i * 3 + j) % len(kinds)], x, z, solid=False, **kw)
crops("palm_hall", (-12, -10), range(-17, 7, 2), ["g_bush_berry_green", "g_fern", "g_bush_berry"], name="Tomatoes", desc="Tied up with strips of an old flag. Somebody has written a name on every stick.")
crops("palm_hall", (-7, -5), range(-17, -8, 2), ["g_yucca", "w_agave", "g_fern"], name="Old planting", desc="It was here before the Kornblums, and it is left in peace for that.")
crops("palm_hall", (-7, -5), range(-2, 7, 2), ["bush_fern", "g_fern"], name="Beans", desc="Mind the beans.")
put("palm_hall", "water_tank", -4, -6, name="Rain water", desc="It comes through the roof, where the glass is out. That is why the glass is out there."); put("palm_hall", "w_toolbox", -13, 7, name="Garden tools")
for n in ("z_planter",): pass
put("palm_hall", "f_dresser_kitchen", 2, -18, name="Dresser"); put("palm_hall", "stove", 4, -18, name="Kitchen range"); put("palm_hall", "sink", 6, -18, name="Sink"); box("palm_hall", "f_pantry_blue", 8, -18, face="+y", items=[["canned_food", 2], ["bread", 1] if False else ["water_clean", 1]], name="Larder", use=["karma_add(-1)", say("Omnivorous, says the sign. It seems to be true of you as well.", "dim")])
put("palm_hall", "f_table_trestle", 5, -12, 1, name="Kitchen table", desc="Six chairs for four people. One never knows, says Lise."); 
for x, z in ((5, -13), (6, -13), (5, -11), (6, -11), (4, -12), (7, -12)): put("palm_hall", "chair", x, z, solid=False)
PALM = [(11, -17), (11, -14), (11, -11), (11, -8)]
for x, z in PALM: put("palm_hall", "bed", x, z, name="Bed", desc="A patchwork cover. Every patch used to be a uniform.")
put("palm_hall", "f_wardrobe", 9, -18, name="Wardrobe"); put("palm_hall", "table_round", 5, 2, name="Painting table", desc="Green paint, white paint, a jar of brushes, and a board on which it says: IS."); put("palm_hall", "chair", 4, 2, solid=False)
for x, z in ((3, -2), (11, 1), (-3, 3), (-12, -18)): put("palm_hall", "w_lantern", x, z, name="Lamp")
put("palm_hall", "rug" if "rug" in maplib.PROPS else "overgrowth_leaves", 5, -12, flat=True, solid=False) if "rug" in maplib.PROPS else None
for x, z in ((11, 5), (11, 7), (8, 7)): put("palm_hall", "sack_pile", x, z, name="Onions")

# ---------------------------------------------------------------- reptile house: the council, the doctor, the dormitory
k = "reptiles"
put(k, "lr_long_table", -12, -8, name="Council table", desc="Out of the staff canteen. Under the edge there are a hundred and twenty years of chewing gum."); put(k, "chair", -11, -10, solid=False); put(k, "chair", -9, -10, solid=False); put(k, "chair", -12, -5, 1, solid=False); put(k, "chair", -10, -5, 1, solid=False)
for z in (-17, -14, -11): put(k, "specimen_tank", -17, z, name="Empty terrarium", desc="PYTHON. In it sits a cushion, and on the cushion a hot-water bottle, for guests." if z == -14 else "Empty. At the bottom lies a child's drawing of a snake. It is smiling.")
put(k, "rg_files", -14, -19, name="The old signs", desc="A hundred and twenty years of families, painted over and over. Nobody throws one away."); put(k, "rg_files", -11, -19, name="The old signs"); put(k, "pipe_cluster", -7, -19, name="The warm pipe"); put(k, "w_barrel_stove", -4, -18, name="Boiler stove"); put(k, "banner_freecities", -5, -12, name="Banner of the Free Cities", desc="It was sent with the tax form. It keeps the draught out.")
put(k, "bed_hospital", -16, 0, name="Treatment couch", desc="For calves, originally."); put(k, "bed_hospital", -16, 3, name="Treatment couch"); put(k, "operating_table", -11, 2, name="Cattle scale", desc="BACK SOON, it says on the one side of the card, and STAND STILL on the other."); put(k, "f_trolley_med", -8, 1, name="Instruments")
box(k, "medical_cabinet", -17, 6, r=1, items=[["bandage", 2], ["painkiller", 1]], lock=35, name="Dr. Falk's cabinet", use=["karma_add(-2)", say("Somebody will come in today who needs that.", "dim")]); put(k, "sink", -14, 7) if False else None
for x, z in ((-16, -7), (-3, -2), (-14, 5), (2, -12), (2, 2), (14, -2)): put(k, "w_lantern", x, z, name="Lamp")
BEDS = [(x, z) for z in (-17, -14, -11, 0, 3, 6) for x in (4, 8, 12)]
for x, z in BEDS: put(k, "bed", x, z, name="Bed", desc="A number, a name, a made bed."); put(k, "footlocker", x + 2, z, name="Locker")
put(k, "pipe_cluster", 7, -19, name="The warm pipe"); put(k, "pipe_cluster", 11, -19); put(k, "f_table_trestle", 8, -7, 1, name="Long evening table", desc="A game of ludo that has been going on since the autumn.")
for x in (7, 9): put(k, "bench", x, -8, solid=False); put(k, "bench", x, -5, solid=False)

for z in (-8, -5): put(k, "specimen_tank", -17, z, name="Empty terrarium", desc="MONITOR. In it, seven pairs of children's boots, by size.")
for x in (-14, -12, -10, -8): put(k, "bench", x - (x % 4 == 2), -1 if x % 4 else -2, view=True, solid=False, name="Public bench", desc="For whoever wants to listen to the council. It is mostly the same four.") if x in (-14, -10) else None
put(k, "rg_drawers", -7, 6, id="zoo_register", name="Register", dialogue="zoo_register", desc="Born, died, moved into the palm house."); put(k, "f_table_drawer", -4, 4, name="Dr. Falk's desk"); put(k, "chair", -5, 4, solid=False); put(k, "shelf", -13, 8, name="Dressings") if False else None
for x, z in ((-16, -19), (-3, -9), (15, -19), (1, -18), (2, 8), (15, 8)): put(k, "g_fern", x, z, solid=False, name="Fern", desc="It was here before anybody. The warm pipe suits it.")
for x, z in ((15, -8), (15, -5)): put(k, "f_lockers_blue", x, z, name="Lockers", desc="The staff lockers of 2049, in the middle of the floor now, as a wall for somebody's corner.", lint=False)
put(k, "f_table_trestle", 4, -7, 1, name="Mending table", desc="Forty socks, and a wooden egg."); put(k, "bench", 3, -5, solid=False); put(k, "f_wardrobe", 3, -19, name="Coats, for everybody"); put(k, "f_wardrobe", 5, -19, name="Coats, for everybody")

# ---------------------------------------------------------------- bison: keepers and workshop
k = "bison"
put(k, "w_workbench", -16, -20, 1, name="Workbench"); put(k, "machine_press", -13, -21, name="Press"); put(k, "f_tool_cabinet", -10, -21, name="Tool cabinet"); put(k, "server_rack", -7, -21, name="Public address", desc="ZONE 1 TO 8. Every wire has a label, in a round hand. The microphone is missing."); put(k, "radio_set", -5, -21, name="Amplifier")
put(k, "w_generator", -3, -20, name="Generator"); put(k, "f_table_trestle", -12, -16, 1, name="Bench with horns", desc="Nine loudspeaker horns, taken apart. One has a nest in it, very old."); put(k, "chair", -12, -14, 1, solid=False)
KB = [(2, -20), (2, -17), (2, -14)]
for x, z in KB: put(k, "bed", x, z, name="Keeper's bed", desc="A lamp at the head, boots at the foot, in the right order for the dark.")
put(k, "f_lockers_blue", 5, -20, name="Keepers' lockers"); put(k, "w_lantern", -1, -12, name="Lamp"); put(k, "w_lantern", -14, -12, name="Lamp"); put(k, "w_lantern", 0, -20, name="Lamp")
for x, z in ((0, 16), (2, 16)): put(k, "f_table_trestle", x, z, name="Gate wheels", desc="Eight wheels, one spare. They are greased and lie in a row, on a cloth.")
put(k, "bench", -2, 14, solid=False, name="Keepers' bench"); put(k, "fire_barrel", 4, 19, name="Fire barrel"); put(k, "scrap_pile", 15, 4, name="Scrap"); put(k, "scrap_pile", 17, 6, name="Scrap"); put(k, "barrel", 13, -14, name="Lamp oil", desc="For forty-two lamps."); put(k, "barrel", 14, -14, name="Lamp oil"); put(k, "handcart", -18, -4, name="Dung cart", desc="It goes round at five, when the gates open. In the palm house they wait for it.")

# ---------------------------------------------------------------- savanna: the visitors
k = "savanna"; VB = [(-15, -21), (-11, -21), (-7, -21), (-3, -21), (1, -21), (-15, -15)]
for (x, z), n in zip(VB, ("KUDU", "OKAPI", "GNU", "ZEBRA", "ORYX", "IMPALA")): put(k, "bed", x, z, name="Bed: %s" % n, desc="Over it a small enamel plate: %s. The straw is clean." % n); put(k, "footlocker", x + 2, z, name="Locker")
put(k, "counter", 1, -15, name="Hedwig's counter", desc="Chalk strokes for everybody who is in. She wipes out a stroke at the gate, and not before."); put(k, "w_barrel_stove", 4, -18, name="Stove"); put(k, "f_table_trestle", -9, -16, 1, name="Supper table"); put(k, "bench", -10, -17, solid=False); put(k, "bench", -10, -14, solid=False); put(k, "bed", 4, -13, name="Hedwig's bed") if False else None
put(k, "bed", -15, -12, name="The boy's bed", desc="Two blankets. There ought to be three.") ; put(k, "w_lantern", -1, -13, name="Lamp"); put(k, "w_lantern", -12, -18, name="Lamp"); put(k, "bed", -11, -12, name="Hedwig's bed")
put(k, "sack_pile", 4, -12, name="Oats"); put(k, "sack_pile", 5, -12, name="Oats")
put(k, "fire_barrel", 1, 18, name="Fire barrel", desc="Visitors sit here in the evening and look at what is looking at them."); put(k, "bench", -2, 16, solid=False); put(k, "bench", 2, 16, solid=False)
put(k, "w_crate_wood", 16, -12, name="Upturned pail", desc="A pail, and a folded newspaper to sit on."); put(k, "sw_outlet" if False else "w_ground_hatch", 18, -25, name="Drain", desc="It goes through under the wall. There is a blanket in it, folded.", flat=True, solid=False)
put(k, "sign_post", 5, 33, id="zoo_yoursign", name="A new sign", dialogue="zoo_yoursign", solid=False, desc="A board on a post, and the paint is still fresh.")

# ---------------------------------------------------------------- aviary: Herr Vogt and the school
k = "sky_cage"
put(k, "notice_board", -1, -8, name="Blackboard", desc="LARK. BLACKBIRD. NIGHTINGALE. WREN. Next to them, in coloured chalk, what they sound like. It looks like weather.")
for z in (-3, -1, 1):
    for x in (-4, 2): put(k, "bench", x, z, solid=False, name="School bench", desc="Carved into it: a great many birds.")
put(k, "tent", 7, -8, name="Herr Vogt's tent", desc="Open at the top, so that he can see the gap."); put(k, "f_table_drawer", 10, -6, name="Table", desc="A book with ruled columns, and a pair of opera glasses."); put(k, "shelf", 10, -9, name="Feathers", desc="Three hundred and six, sorted by size. Under glass.")
put(k, "w_lantern", -5, -6, name="Lamp"); put(k, "w_lantern", 6, 3, name="Lamp"); put(k, "fire_barrel", 9, -2, name="Fire barrel")

# ---------------------------------------------------------------- bears: the lookouts
k = "bears"
put(k, "tent", -14, -3, name="Alois's tent"); put(k, "tent", 4, 4, name="Xaver's tent", desc="As far from the other one as the platform allows."); put(k, "campfire", -3, 7, id="zoo_bearfire", name="Fire", desc="There are two seats. They are on opposite sides.")
put(k, "sandbags", -6, 9) if False else None; put(k, "w_ammo_box", -11, 3, name="Ammunition"); put(k, "crate", -10, 1); put(k, "w_flightcase", 7, 8, name="Field glasses, spare"); put(k, "radio_mast", 15, 14, name="Mast", desc="It doesn't send. They've hung a flag on it, for the wind.")

# ---------------------------------------------------------------- lagoon: the fisher
k = "lagoon"
put(k, "tent", -19, 22, name="The Haases' tent", desc="Two bedrolls, one rod."); put(k, "w_barrel_stove", -16, 24, name="Smoker", desc="Carp, both heads."); put(k, "f_table_trestle", -13, 26, 1, name="Gutting table"); put(k, "barrel", -10, 27, name="Live carp"); put(k, "w_lantern", -15, 27, name="Lamp"); put(k, "z_bank_x", 3, 28, solid=False, name="Bench")
# behind the gap in the rocks: a bank of mud, and a bell. What lives in the water comes out here (ext/croc.gd)
LX, LZ = PLOT[k]; BANK = set()
for z in range(6, 26):
    for x in range(-18, 14):
        e = ((x + 3) / 11.5) ** 2 + ((z - 16.5) / (7.6 if z < 17 else 9)) ** 2 + .16 * math.sin(x * .9 + z * .5) * math.cos(z * .8 - x * .3)
        if e < 1 and m.fl[LZ + z][LX + x] == "water": m.fl[LZ + z][LX + x] = "mud"; BANK.add((x, z))
for z in range(22, 29):
    for x in range(-5, 0): m.fl[LZ + z][LX + x] = "mud" if z < 25 else "dirt"
put(k, "dr_bell_x", -9, 17, id="zoo_feedbell", name="Feeding bell", dialogue="zoo_feedbell", desc="A brass bell on an upright slab of concrete. The rope rotted away long ago; the clapper still swings.")
put(k, "bone_pile", 3, 17, name="Bones", desc="A bear, by the skull. Everything has been bitten through once, and then left tidily in one place.")
put(k, "log_fallen", -13, 13, name="Driftwood", desc="Smooth on top. Something has lain on it, often.")
for x, z in ((-14, 11), (-12, 9), (6, 12), (7, 15), (5, 10)): put(k, "dm_reed_" + "abc"[(x + z) % 3], x, z, solid=False, lint=False, name="Reeds")
put(k, "sign_post", 1, 26, id="zoo_bailiff_sign", name="A new sign", solid=False, **{"if": "flag('croc_free')"}, text="BAILIFF\nCrocodylus niloticus. One male, hatched 2019.\n\nEats heads. Bites. Is a perfect gentleman if you ring.\n\nIn another hand, below, and very large: DO NOT RING FOR FUN.")

# ---------------------------------------------------------------- outside: the square, the car park, the road, the two camps
m.prop("g_terminal", 137, 216, id="zoo_guidebox", name="Audio guide", dialogue="zoo_guidebox", desc="A green box on a post. PRESS THE NUMBER OF THE ANIMAL.")
m.prop("sign_post", 153, 214, name="Board", desc="Adults 18, children 9, groups by arrangement. It has been painted over: VISITORS FREE. BE INSIDE BY EIGHT."); m.prop("g_vending", 134, 218, name="Ice cream", desc="Empty. Somebody looks every spring, to be sure.")
for x, y in ((128, 224), (161, 224), (136, 244), (153, 244), (136, 262), (153, 262)): m.prop("w_streetlamp", x, y)
for x in (126, 158): m.prop("z_bank_x", x, 220, solid=False, name="Bench")
m.prop("tent", 176, 230, name="Von Stetten's tent", desc="Green canvas, a flag, a boot-scraper."); m.prop("f_table_folding", 173, 233, 1, name="Folding table", desc="A white cloth. Two forks, for the asparagus."); m.prop("chair", 173, 234, solid=False); m.prop("w_trunk_duffel", 179, 231, name="Trunk"); m.prop("w_chest_locked", 179, 233, name="Gun case", desc="Velvet inside. There is a hollow in it, in the shape of a rifle."); m.prop("fire_barrel", 170, 231, name="Fire barrel"); m.prop("w_lantern", 175, 234)
m.prop("campfire", 190, 252, id="zoo_travfire", name="Carters' fire"); m.prop("handcart_sacks", 193, 248, name="Cart"); m.prop("handcart", 186, 248, name="Cart"); m.prop("tent", 194, 254); m.prop("log_fallen", 188, 255, name="Log")
WR = [("w_wreck_sedan", 52, 229), ("w_wreck_wagon_red", 52, 233), ("w_wreck_sedan", 52, 241), ("w_wreck_burnt", 53, 249), ("w_wreck_wagon_red", 52, 257), ("car_wreck", 66, 229), ("w_wreck_sedan", 66, 237), ("t_car", 66, 245), ("car_wreck", 67, 253), ("w_wreck_wagon_red", 80, 229), ("w_wreck_burnt", 81, 233), ("w_wreck_sedan", 80, 249), ("t_car", 80, 257), ("w_wreck_sedan", 94, 229), ("car_wreck", 95, 237), ("w_wreck_burnt", 95, 253), ("w_wreck_wagon_red", 94, 257)]
WR = [(n, x, 228 + 3 * ((y - 228) // 3)) for n, x, y in WR]                       # every car in a bay of its own, and the bays painted as they were
for x in (52, 66, 80, 94):
    for y in range(228, 262, 3):
        if all(m.fl[y + b][x + a].startswith('asphalt') for a in (0, 2, 4) for b in (0, 2)) or any(q[1] - x in (0, 1) and q[2] == y for q in WR): m.prop('wk_bay_y', x, y, lint=False, solid=False)
for i, (n, x, y) in enumerate(WR): (m.container(n, x, y, items=[["scrap_metal", 2], ["wire", 1]], name="Wreck", desc="A sticker on the rear window: I LOVE SAGE ZOO. Two child seats.") if i % 5 == 1 else m.prop(n, x, y, name="Wreck", desc="Parked, locked, and a note under the wiper: BACK AT FIVE."))
m.prop("truck_wreck", 106, 232, 1, name="Coach", desc="ST. GEREON PRIMARY SCHOOL, YEAR 3.") if m.size("truck_wreck", 1)[0] < 4 else m.prop("truck_wreck", 104, 232, name="Coach", desc="ST. GEREON PRIMARY SCHOOL, YEAR 3.")
for x, y in ((62, 231), (76, 240), (90, 245), (62, 252), (76, 254), (90, 231), (104, 246)): m.prop("z_laterne", x, y, lint=False)
m.prop("sign_stop", 137, 265, name="Bus stop", desc="LINE 9: ZOO. Every ten minutes."); m.prop("z_bank_x", 133, 264, solid=False, name="Bench")
for n, x, y in (("w_wreck_van_yellow", 24, 270), ("t_car", 212, 269), ("w_wreck_sedan", 246, 272)): m.prop(n, x, y, 0 if n != "w_wreck_van_yellow" else 1, name="Wreck", lint=False)
m.scatter(["bush_rosehip_autumn", "bush_hazel_autumn", "bush_sloe", "g_bush_round", "bush_bramble", "g_fern"], 90, rect=(2, 2, 286, 214), floors=["grass_dry", "meadow", "grass_lush"]); m.scatter(["bush_rosehip_autumn", "bush_hazel_autumn", "bush_bramble", "tree_birch", "tree_oak_autumn", "tree_sapling", "g_sapling_green"], 120, rect=(0, 222, W, 44), floors=["grass_dry", "meadow"]); m.scatter(["tree_oak", "tree_beech_autumn", "bush_hazel_autumn", "tree_birch", "bush_rosehip"], 60, rect=(0, 277, W, 13), floors=["grass_dry", "meadow"])
for i in range(90):
    x, y = R.randrange(4, 286), R.randrange(4, 216)
    if m.fl[y][x] == PV and (x, y) not in m._occupied(): m.prop(R.choice(["overgrowth_leaves", "overgrowth_moss_a", "overgrowth_cracks_a", "overgrowth_cracks_b", "overgrowth_leaves_red", "overgrowth_moss_b"]), x, y, flat=True, solid=False)

# ---------------------------------------------------------------- people
def A(tpl, k, x, z, face=2, id=None, **kw): a, b = at(k)(x, z) if k else (x, z); return m.actor(tpl, a, b, id=id or tpl, face=face, **kw)
A("zoo_bolko", None, 150, 213, 2); A("zoo_stetten", None, 174, 236, 6); A("zoo_trav1", None, 191, 250, 2); A("zoo_trav2", None, 188, 253, 0)
for k in ("zoo_samira", "zoo_lise", "zoo_petra"): A(k, None, *MK[k]["sell"][:3])
A("zoo_director", "lions", 1, -5, 1, **{"if": "not flag('zoo_bear_dead') and not (flag('zoo_roar') and day() > num('zoo_roar_day') + 3)"})
A("zoo_jakob", "palm_hall", -8, 2, 4, wander=3); A("zoo_erna", "palm_hall", 7, -13, 4); A("zoo_nele", "palm_hall", 5, 4, 6)
A("zoo_magda", "reptiles", -9, -9, 2); A("zoo_falk", "reptiles", -9, 3, 4)
A("zoo_ottilie", "bison", 0, 18, 6); A("zoo_wilma", "bison", -11, -14, 6); A("zoo_oswin", "bison", -1, 15, 2, **{"if": "not flag('zoo_oswin_dead')"})
A("zoo_hedwig", "savanna", 1, -13, 2); A("zoo_guest1", "savanna", -8, -13, 6); A("zoo_guest2", "savanna", 0, 15, 2)
GONE = {"if": "quest('zoo_gates') != 110"}
A("zoo_theo", "savanna", -6, 4, 2, **GONE); A("zoo_irmgard", "savanna", 15, -10, 3, **{"if": "quest('zoo_gates') < 110"})
A("zoo_ansgar", "sky_cage", 0, -5, 2); A("zoo_brother1", "bears", -11, -1, 6); A("zoo_brother2", "bears", 6, 7, 2); A("zoo_ruben", "lagoon", 2, 26, 6); A("boss_croc", "lagoon", 2, -2, 2, id="zoo_bailiff", swims=True)
for i, (x, z) in enumerate(((-3, 0), (3, 0), (-3, 2), (3, 2)), 1): A("zoo_pupil%d" % i, "sky_cage", x, z, 6)
FOLK = [("mara", -16, -5), ("mara", 17, -5), ("reptiles", 10, -3), ("mara", -6, -16), ("palm_hall", -9, -8), ("mara", 1, 15), ("reptiles", 0, 16), ("mara", -5, 14)]
for i, (k, x, z) in enumerate(FOLK, 1): A("zoo_folk%d" % i, k, x, z, 2, wander=2)

# ---------------------------------------------------------------- what they do all day: home before the bell
BLK = m.blocked()
def near(k, x, z): a, b = at(k)(x, z); return list(min(((i, j) for i in range(a - 5, a + 6) for j in range(b - 5, b + 6) if not BLK[j][i]), key=lambda t: abs(t[0] - a) + abs(t[1] - b)))
def day(up, home, bed, k, *noon):
    x, z = at(k)(*bed)
    return [[up, "post"]] + list(noon) + ([[home, "sleep", x, z]] if home >= 21 else [[home, "stroll", *near(k, *bed), 3], [22.2, "sleep", x, z]])
RB = [("zoo_samira", 0), ("zoo_falk", 1), ("zoo_magda", 2)] + [("zoo_folk%d" % i, i + 2) for i in range(1, 9)] + [("zoo_pupil%d" % i, i + 10) for i in range(1, 5)]
DAYS = {}
for n, b in RB:
    e = .01 * b; home = {"zoo_samira": 19.3, "zoo_falk": 20, "zoo_magda": 20}.get(n, 19.1 + e * 2)
    DAYS[n] = day(round((8.6 if "pupil" in n else 6.2) + e, 2), round(home, 2), BEDS[b], "reptiles", *([[13, "stroll", CX + (-6 + b % 4 * 4), CZ + 16, 4]] if "pupil" in n else []))
for i, n in enumerate(("zoo_jakob", "zoo_lise", "zoo_erna", "zoo_nele")): DAYS[n] = day([5.2, 6.5, 7, 7.5][i], [21, 19.2, 20.5, 20][i], PALM[i], "palm_hall", *([[12.5, "seat", *at("palm_hall")(5 if i == 0 else 6, -13)], [13.5, "post"]] if i in (0, 2) else []))
for i, n in enumerate(("zoo_ottilie", "zoo_wilma", "zoo_oswin")): DAYS[n] = day([4.8, 7, 9][i], [22.5, 21.5, 19.5][i], KB[i], "bison")
e = at("savanna"); DAYS["zoo_hedwig"] = day(5.1, 22, (-11, -12), "savanna"); DAYS["zoo_guest1"] = day(8, 21.5, VB[1], "savanna"); DAYS["zoo_guest2"] = day(8.5, 21.2, VB[2], "savanna")
DAYS["zoo_theo"] = {"quest('zoo_gates') < 100": [[1.5, "sleep", *e(-15, -12)], [5, "post"], [19.6, "stroll", *e(-4, -8), 3], [22.4, "stand", *e(12, -9), 2]], "": [[5, "post"], [20, "stroll", *e(-4, -8), 3], [22, "sleep", *e(-15, -12)]]}
DAYS["zoo_irmgard"] = {"quest('zoo_gates') < 100": [[1.5, "inside", *near("savanna", 17, -23), *e(13, -18)], [22.3, "stand", *e(15, -10), 3]], "": [[5, "stroll", *e(14, -8), 3], [9, "sleep", *e(-15, -15)], [17, "stroll", *e(6, 8), 6], [20.6, "guard", [list(e(0, 34)), [CX - 67, CZ], [CX, CZ + 14], [CX + 67, CZ], [CX + 67, CZ + 82], [CX, CZ + 84], [CX - 67, CZ + 82]]]]}
e = at("sky_cage"); DAYS["zoo_ansgar"] = [[6, "post"], [13, "stroll", *e(0, 6), 5], [21, "stand", *e(6, -5), 6], [23, "lie", *e(8, -4), 2]]
e = at("bears"); DAYS["zoo_brother1"] = [[1, "sleep", *e(-3, 7)], [8, "post"], [20, "fire", *e(-3, 7)], [21, "post"]]; DAYS["zoo_brother2"] = [[1, "post"], [18, "fire", *e(-3, 7)], [21, "sleep", *e(-3, 7)]]
e = at("lagoon"); DAYS["zoo_ruben"] = [[5, "post"], [21.5, "lie", *e(-16, 22), 2]]; DAYS["zoo_petra"] = [[6, "post"], [19, "stand", *e(-12, 27), 6], [21.8, "lie", *e(-16, 26), 2]]
DAYS["zoo_bolko"] = [[5, "post"], [19.9, "inside", 150, 213, 155, 208]]; DAYS["zoo_stetten"] = [[7, "post"], [22, "lie", 178, 234, 2]]
DAYS["zoo_trav1"] = [[6, "post"], [18, "fire", 190, 252], [22, "sleep", 190, 252]]; DAYS["zoo_trav2"] = [[6, "post"], [18.5, "fire", 190, 252], [22.5, "sleep", 190, 252]]
ROUND = [[x, y] for x, y in ((44, 108), (78, 110), (132, 124), (158, 124), (212, 110), (278, 110), (278, 192), (212, 192), (145, 194), (78, 192), (12, 192), (12, 112))]
DAYS["zoo_director"] = {"flag('zoo_bear_well')": [[4.2, "post"], [20.9, "guard", ROUND]], "": [[0, "post"]]}
# the market under the feet of the founder: three sell, and half a dozen look
for k in ("zoo_samira", "zoo_lise", "zoo_petra"): DAYS[k] = [[r[0], "sell", *MK[k]["sell"]] if r[1] == "post" else r for r in DAYS[k]]
LOOK = [q for v in MK.values() for q in v["front"]]
for i, k in enumerate(("zoo_folk1", "zoo_folk2", "zoo_folk4", "zoo_folk6", "zoo_folk8")): DAYS[k] = [[r[0], "browse", LOOK[i * 2 % len(LOOK):] + LOOK[:i * 2 % len(LOOK)]] if r[1] == "post" else r for r in DAYS[k]]
DAYS["zoo_falk"] = [DAYS["zoo_falk"][0], [8, "work", *at("reptiles")(-10, 3), 6, "use"], [10, "post"], [15, "work", *at("reptiles")(-10, 3), 6, "use"], [17, "post"], *DAYS["zoo_falk"][1:]]
b_ = at("bison"); DAYS["zoo_wilma"] = [[r[0], "sell", *b_(-12, -17), 2, [list(b_(-11, -17))]] if r[1] == "post" else r for r in DAYS["zoo_wilma"]]
maplib.daily("sage_zoo", DAYS)

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 145, 262); m.spawn("from_world", 145, 270); m.spawn("statue", 145, 122)
m.exit(0, 266, 1, 10, "world", name="Road to the west"); m.exit(W - 1, 266, 1, 10, "world", name="Road to the east")
if "--ascii" in sys.argv:
    b = m.blocked(); print("\n".join("".join("#" if b[j][i] else "~" if m.fl[j][i] == "water" else "." for i in range(0, W)) for j in range(H)))
m.validate(); m.save()
