"""Inside the Great Fir of Gruenwehr: the Root Hall, the seed vault with its sixty-one jars, and behind a door that roots have closed the
bracing station of a forestry office that has not existed since 2073.
Run: ~/tools/venv/bin/python tools/maps/gruenwehr_fir.py            -> data/maps/gruenwehr_fir.json
  x 20-37, y 14-29  Root Hall     x 4-13, y 12-29  seed vault     x 45-60, y 18-32  Station 1
Ways in: the door below ("door"), the stairs from the Crowns ("top")."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from maps.e2 import room, enclose
for f in ("forest_floor", "moss"):
    if f not in maplib.FLOORS and len(maplib.FLOORS) < 26: maplib.FLOORS.append(f)
GLOW = dict(color="#8df0a6", r=5.5, e=1.15, flicker=.06, z=2.2, always=True)
COLD = dict(color="#bcd6c8", r=5.5, e=.85, flicker=.45, z=2.2, always=True)
SCREEN = dict(color="#5aff8a", r=3.5, e=.8, flicker=.12, z=1.0, always=True)
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
THEFT = ["add_num('gw_thefts', 1)", "karma_add(-1)", say("Nobody has seen it. That is not how they put it here. Here they say: nobody has said anything.", "dim")]

def build():
    m = Map("gruenwehr_fir", "The Great Fir", 64, 40, floor="", outdoor=False, cutaway="all", region="black_forest", weather=["clear"], music="settlement", amb="cave_drips", ambient=[.27, .31, .27], dark=12, spawn_face=6,
            first_enter=["show_text('Inside', 'It is a tree. You have to tell yourself that. The walls are wood, but they have never been boards; the rings go round the whole room, eleven hundred of them, and somebody has written years on them in white chalk. 1348. 1648. 1789. After that they wrote every one.\\n\\nRight at the edge, a finger from the bark, there is a black one.')"])
    m.mat = "wood"; m.mats = [(2, 10, 15, 31, "rock"), (43, 16, 62, 34, "concrete")]
    # ---- the hall, round as far as tiles can be
    for y, a in ((14, 4), (15, 2), (16, 1), (17, 1), (18, 0)): room(m, 20 + a, y, 37 - a, y, "wood_planks"); room(m, 20 + a, 43 - y, 37 - a, 43 - y, "wood_planks")
    room(m, 20, 19, 37, 24, "wood_planks"); m.patches("moss", 5, 1.2, 2.2, rect=(20, 14, 18, 16), only=["wood_planks"]); room(m, 28, 30, 29, 32, "wood_planks")
    room(m, 14, 20, 19, 21, "dirt"); room(m, 4, 12, 13, 29, "dirt"); m.patches("moss", 5, 1, 2, rect=(4, 12, 10, 18), only=["dirt"])
    room(m, 38, 22, 43, 23, "dirt"); m.patches("rubble", 2, .8, 1.4, rect=(40, 22, 4, 2), only=["dirt"])
    room(m, 44, 22, 44, 22, "concrete_cracked"); room(m, 45, 18, 60, 25, "concrete_cracked"); room(m, 45, 27, 52, 32, "tiles_dark"); room(m, 48, 26, 48, 26, "concrete_cracked"); m.patches("moss", 4, 1, 2.2, rect=(45, 18, 10, 8), only=["concrete_cracked"])
    enclose(m)
    m.door(14, 20, "wood", id="gw_vault_door", name="Door to the seed vault", open=True); m.wall(14, 21, 14, 21, "wood")
    m.door(44, 22, "metal", id="gw_station_door", name="A steel door behind roots", lock=60, key="gw_station_key", desc="Roots as thick as an arm have grown across it, and somebody has asked them to. Behind them, in the steel, there are letters: FORSTAMT. STATION 1. AUTHORISED PERSONNEL.")
    m.wall(44, 23, 44, 23, "concrete"); m.door(48, 26, "metal", name="Door")
    # ---- the hall
    m.exits.append({"x": 28, "y": 32, "w": 2, "h": 1, "to": "map:gruenwehr:from_fir", "name": "Out to Root Square"}); m.light(28, 31, color="#cfe0d0", r=5.5, e=1.6, z=1.8, shaft=dict(r=0))
    m.prop("stairs_up", 33, 16, id="gw_up", name="Stairs to the Crowns", to="map:gruenwehr_up:from_fir", desc="They go round on the inside of the bark, three hundred and nine of them. At every fiftieth there is a seat.")
    for x, y in ((23, 17), (35, 20), (22, 26), (34, 26), (27, 15), (12, 14), (12, 27), (5, 20)): m.prop("gw_lamp", x, y, name="Foxfire lamp", light=dict(GLOW), desc="A glass with glowing mushrooms in it. Down here they hardly need to be fed.")
    for x, y in ((26, 20), (26, 23), (31, 20), (31, 23)): m.prop("bench", x, y, name="Bench", solid=False, desc="Cut from storm wood. Nothing in Grünwehr is made from a tree that was asked to fall.")
    m.prop("table_round", 29, 21, name="Table", desc="Tea, of a kind. There is always some, and nobody has ever been seen making it.")
    for x, y in ((21, 19), (36, 23), (24, 27)): m.prop("overgrowth_roots_a", x, y, flat=True, solid=False)
    m.prop("f_wardrobe", 30, 14, 1, name="Cloaks", desc="Green, grey, brown. They belong to everybody. In the pockets: string, acorns, a letter that begins *Dear Forest*."); m.prop("shelf", 25, 15, name="Rings", desc="A slice of every tree that has come down in the last thirty-four years, with its name on it.")
    m.prop("w_mushrooms", 36, 25, solid=False); m.prop("bush_fern", 21, 22, solid=False); m.prop("g_fern", 36, 18, solid=False)
    # ---- the vault
    for k, y in enumerate((14, 17, 23, 26)): m.prop("gw_jars_x", 5, y, name="The jars", dialogue="gw_jars", id="gw_jars%d" % (k + 1), desc="Wheat, rye, oats, flax. Sixty-one jars, and on every one of them a name. They aren't the names of the plants.")
    m.prop("gw_jars_y", 13, 24, name="Seed stock", desc="What is traded. There is a list, and it's shorter than it used to be."); m.prop("f_table_trestle", 9, 20, name="The keeper's table", desc="A scale for single grains, a lens, and a book: WHAT WENT OUT. The last line but one is from 2171."); m.prop("chair", 8, 20, solid=False, name="Chair")
    m.prop("bed", 11, 28, name="Bed", desc="She sleeps here. Somebody has to."); m.prop("sack_pile", 4, 29, name="Sacks")
    # ---- Station 1
    m.prop("corpse_bag", 50, 31, solid=False, name="A forester", desc="In a green uniform, in a bunk, with his boots beside it. He put his hat over his face. On the wall, in pencil: 11 OCT. TREES STANDING. 12 OCT. TREES STANDING. It goes on for a year and a half.", container={"items": [["gw_forester_log", 1], ["coin", [6, 14]]]})
    m.prop("bunk", 46, 28, name="Bunk"); m.prop("locker", 51, 28, name="Locker", container={"loot": "toolbox"}, lock=0); m.prop("f_lockers_blue", 46, 31, name="Lockers", container={"loot": "locker", "lock": 35}, desc="STAATSFORST. Inside the door, a calendar, October 2073: a fir."); m.prop("lamp_bunker", 49, 28, light=COLD, name="Lamp")
    m.prop("console", 50, 18, id="gw_station", name="Load monitor", dialogue="gw_station", light=SCREEN, desc="Eight lamps in a ring, a number under each of them. Seven are green. The printer next to it has been printing for a hundred and twenty-four years, and the paper has been used up for ninety.")
    m.prop("printer_terminal", 53, 18, light=SCREEN, name="Chart printer", desc="A pen on an arm. It still writes, every quarter of an hour, on the drum, over what it has written before."); m.prop("server_rack", 56, 18, name="Cabinet", desc="CROWN BRACING, HERITAGE STAND 7. EIGHT TREES. IN CASE OF ALARM REDUCE LOAD."); m.prop("generator", 58, 20, name="Battery", desc="A wire goes up the wall, along the ceiling, and into the tree. It lives on lightning.")
    m.prop("w_workbench", 57, 24, name="Workbench", station="workbench"); m.prop("overgrowth_roots_b", 46, 20, flat=True, solid=False); m.prop("overgrowth_roots_a", 47, 23, flat=True, solid=False); m.prop("lamp_bunker", 55, 25, light=COLD, name="Lamp"); m.prop("lamp_bunker", 60, 18, light=COLD, name="Lamp")
    m.prop("crate", 60, 24, name="Spares", container={"items": [["rope", 2], ["scrap_metal", 4], ["machine_oil", 1]]}, desc="Turnbuckles, shackles, grease. GOOD FOR 200 YEARS, somebody has written on the lid, and then, IF GREASED.")
    m.actor("gw_irmgard", 9, 22, id="gw_irmgard", face=2); m.actor("gw_gisel", 28, 25, id="gw_gisel")
    maplib.daily("gruenwehr_fir", {"gw_irmgard": [[5, "stand", 9, 22, 2], [8, "seat", 8, 20], [11, "work", 8, 16], [13, "stand", 9, 22, 2], [17, "work", 8, 25], [22, "sleep", 11, 28]], "gw_gisel": [[6, "stroll", 28, 25], [9, "seat", 26, 20], [14, "stroll", 30, 18], [19, "seat", 31, 23]]})
    m.spawn("default", 28, 29); m.spawn("door", 28, 29); m.spawn("top", 32, 18); m.spawn("station", 46, 22)
    m.apart = ["station"]
    m.validate(); m.save()
build()
