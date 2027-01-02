"""The shelter of the family Brenner, at the other end of the bell wire of Signal Box North; it can become a second home (data/homes.json "brs").
Run: ~/tools/venv/bin/python tools/maps/brenner.py      -> data/maps/brenner_shelter.json (garden on the spoil heap), data/maps/brenner_in.json (below)   docs/ARCHITECTURE.md section 49
Above: what is left of a garden on a heap of spoil: fence, apple tree, shed with the hatch. Below: a hall with the door wheel, the living room with kitchen in the middle, the children's room,
the parents' room, the machine room with the clock that rings the bell, and the store with tank and plant benches. Two people stayed here; the two children slept in the signal box."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from kladivo_works import level, room, enclose, door, txt
H, ALWAYS, BOOK = "brs", {"from": 0, "to": 24}, "home_book()"
def has(b): return "home('%s')" % b
W, HH = 46, 38
m = Map("brenner_shelter", "Brenner's Garden", W, HH, floor="gravel", music="wasteland", amb="wind", region="iron_basin", biome="wasteland", weather=["overcast", "fog", "clear", "overcast", "rain"], spawn_face=7, home=H,
        first_enter=[txt("The garden on the heap", "A spoil heap like all the others, except that somebody has carried earth up here, bucket by bucket, and put a fence round it.\n\nAn apple tree. A bench with a view of the line. A shed without a roof, and in the middle of the shed, where the mower should stand, a lid.")])
m.rng = R = random.Random(1974); P = m.prop
m.patches("dirt", 16, 1.4, 3.8); m.patches("ash", 10, 1, 3); m.patches("rubble", 7, .8, 2)
m.fill(13, 9, 21, 16, "dirt"); m.patches("grass_dry", 14, 1.2, 2.8, rect=(13, 9, 21, 16)); m.fill(22, 20, 3, 18, "gravel")
for y in range(18, HH): [m.keep.add((x, y)) for x in range(21, 26)]
P("hm_shed", 21, 12, lint=False, id="br_shed", name="What is left of a shed", desc="Three walls of planks, a spade, and where the mower should stand, a lid with a wheel on it."); P("hm_peg", 27, 15, lint=False, name="Sign", desc="CAUTION: CESSPIT. In very neat letters. It has kept people away for a hundred and twenty-four years.")
P("hatch_closed", 23, 15, lint=False, id="br_hatch", name="The lid", to="map:brenner_in:from_up", desc="The wheel turns as if it had been oiled last week. It was oiled in 2073, by somebody thorough."); m.keep.add((23, 16))
FENCE = dict(lint=False, name="Garden fence", desc="Painted green once, and then again, and then never again.")
for x in range(13, 35):
    if x not in (22, 23, 24): P("fence_wood", x, 25, **FENCE)
for y in range(9, 25):
    if y not in (17, 18, 21): P("fence_wood", 34, y, 1, **FENCE)
P("tree_dead_forked", 17, 14, lint=False, name="Apple tree", desc="A hundred and twenty-four springs without an apple. Two notches in the trunk, at the height of a nine-year-old and of a six-year-old. Beside them two more, and after that there is a lot of room upwards."); P("bench", 29, 21, 0, lint=False, solid=False, name="Bench", desc="One sees the signal box from here. One sees the arm, if one knows where to look. Somebody has worn two hollows into the plank.")
for x, y in ((15, 19), (17, 20), (19, 19)): P("w_planter" if "w_planter" in maplib.PROPS else "bush_dry", x, y, lint=False, name="Flower bed", desc="Something still comes up here. It is not flowers, but it makes an effort.")
m.scatter(["rock_small", "bush_dry"], 18, rect=(0, 0, W, 9), floors=["gravel", "dirt", "ash"]); m.scatter(["rock_small", "bush_dry", "tree_dead"], 16, rect=(0, 26, 20, 12), floors=["gravel", "dirt", "ash"]); m.scatter(["rock_small", "bush_dry", "tree_dead"], 14, rect=(27, 27, 19, 11), floors=["gravel", "dirt", "ash"]); m.scatter(["rock_small", "tree_dead"], 8, rect=(0, 9, 11, 16), floors=["gravel", "dirt", "ash"]); m.scatter(["rock_small", "tree_dead"], 8, rect=(36, 9, 10, 16), floors=["gravel", "dirt", "ash"])
m.spawn("default", 23, 34); m.spawn("from_world", 23, 34); m.spawn("from_below", 24, 17); m.exit(0, 36, W, 2, to="world", name="Down from the heap"); m.exit(0, 0, W, 2, to="world", name="Down from the heap"); m.exit(0, 2, 2, 34, to="world", name="Down from the heap"); m.exit(W - 2, 2, 2, 34, to="world", name="Down from the heap")
m.save()
# ================================================================ below
u = level("brenner_in", "The Brenner Shelter", 38, 26, "bunker", "iron_basin", music="dungeon_bunker", amb="cave_drips", ambient=[.34, .33, .30], dark=10, spawn_face=5, flora=False, home=H, parent="brenner_shelter",
          first_enter=[txt("The Brenner Shelter", "It does not smell of a bunker. It smells of floor wax.\n\nShoes stand in a row beside the door: a large pair, a smaller pair. Then there is a gap in the row, as wide as two small pairs.\n\nSomewhere further in a clock is going.")])
P = u.prop
room(u, 3, 11, 8, 15, "tiles_dark"); room(u, 10, 9, 21, 17, "wood_planks"); room(u, 10, 3, 15, 7, "carpet_red"); room(u, 17, 3, 21, 7, "wood_planks"); room(u, 23, 3, 29, 9, "metal_plate"); room(u, 23, 11, 34, 18, "concrete")
for x, y, t in ((9, 13, "metal"), (12, 8, "wood"), (19, 8, "wood"), (22, 14, "metal"), (27, 10, "metal")): door(u, x, y, t if t in ("metal", "wood") else "metal")
enclose(u)
# hall
P("ladder_up", 4, 11, lint=False, id="br_up", name="Up the ladder", to="map:brenner_shelter:from_below", desc="Eleven rungs. The fourth one has been mended."); P("locker", 5, 11, lint=False, face="s", id="br_store", name="Cupboard", use="home_store()", desc="Four hooks inside, and a name over each: KLAUS, HEDDA, JONAS, LENE. The coats of the last two are not there."); P("footlocker_r", 7, 11, lint=False, name="Shoes", desc="Two pairs, polished. And a gap.")
u.light(6, 13, "#ffdca8", 5, .7, .02, 2.2)
# living room: table for four, kitchen along the back wall, the calendar, the receiver
P("f_table_round", 14, 13, lint=False, id="br_table", name="Table", dialogue="br_table", desc="Laid for four. Two of the plates have never been used."); u.seats((13, 13), (15, 13), (14, 12), (14, 14))
P("sink", 14, 9, lint=False, face="s", name="Sink", desc="Washed up. Everything here is washed up."); P("stove", 15, 9, lint=False, face="s", id="br_stove", name="Cooker", use="home_cook()", desc="Two rings. One of them was for the soup, and the other one was for when there was something to celebrate."); P("shelf", 16, 9, lint=False, face="s", name="Shelf", desc="Plates, cups, and a tin that says BUTTONS and is full of chalk.")
P("hm_calend_x", 18, 9, lint=False, id="br_calend", name="Calendar", dialogue="br_calend", desc="A page for every day, and a little machine that tears one off at midnight. The floor in front of it is white."); P("radio_set", 20, 11, lint=False, id="br_radio", name="Receiver", desc="Tuned to nothing. Beside it lies a list: 11 March, nothing. 12 March, nothing. It goes on for four pages, in two different hands.")
P("wk_rug_b_x", 17, 12, lint=False, name="Rug", desc="Two worn places, where two chairs stand, turned to the same wall."); [P("wk_armchair_b_x", x, 14, lint=False, name="Armchair", desc="Turned to the wall with the clock behind it. One sat here to hear something.", id="br_arm_%d" % x) for x in (17, 19)]
u.light(14, 13, "#ffd090", 6, .9, .02, 2.1); u.light(19, 11, "#ffe0b0", 4, .6, .02, 2.1)
# the children's room (carpet) and the parents'
P("bed", 10, 3, lint=False, id="br_bed_j", name="Bed", desc="JONAS, on a wooden sign. Made, with the corners folded in. Nobody has slept in it since March 2074."); P("bed", 10, 6, lint=False, id="br_bed_l", name="Bed", desc="LENE. On the pillow there is a hollow the size of a small bear, and no bear."); P("desk", 13, 3, lint=False, name="Desk", dialogue="br_kids", id="br_kids", desc="Two exercise books, two pencils, sharpened."); P("chair", 13, 4, view=True, face="n", solid=False, lint=False, name="Chair"); P("shelf", 15, 3, lint=False, face="s", name="Toys", desc="In order of size. A railway with a signal, of course, and the arm is down.")
u.light(13, 5, "#ffe6c0", 4.5, .8, .02, 2.1)
P("bed", 17, 3, lint=False, id="br_bed", name="The big bed", dialogue="br_bed", desc="Two people lie in it, side by side, under one blanket. The blanket has been smoothed. One of them must have been second."); P("shelf", 21, 3, lint=False, face="s", name="Books", desc="Timetables. And one novel, with a bookmark ten pages before the end."); P("footlocker", 20, 6, lint=False, name="Chest", container={"items": [["cloth", 4]]}, desc="Winter things. At the bottom a wedding dress, in tissue paper.")
u.light(19, 5, "#ffdcb0", 4.5, .6, .02, 2.1)
# machine room: the clock
P("br_clock_x", 24, 3, lint=False, id="br_clock", name="The clock", dialogue="br_clock", lit=ALWAYS, light=dict(color="#ffcf80", r=4, e=.8, flicker=.02, z=1.4), desc="Out of a signal box, and as high as a door. One wire goes into the wall. NORTH, somebody has written beside it in pencil.") if "br_clock_x" in maplib.PROPS else P("hm_desk_x", 24, 3, lint=False, id="br_clock", name="The clock", dialogue="br_clock", lit=ALWAYS, light=dict(color="#ffcf80", r=4, e=.8, flicker=.02, z=1.4), desc="A signal box clock on a desk, with a cam as big as a plate. One wire goes into the wall. NORTH, somebody has written beside it in pencil.")
P("generator", 27, 3, lint=False, id="br_gen", name="Accumulators", desc="Lead, acid, and a wheel in the brook four hundred metres away that has not stopped since. He thought of everything that can be thought of."); P("valve_wheel", 29, 6, lint=False, name="Air", desc="FILTER I of II, it says. The place for II is empty. DELIVERY: WEEK 47, somebody has pencilled there, and the week has been underlined.")
P("workbench", 24, 8, lint=False, id="br_bench", name="Workbench", use="home_craft()", desc="Small, and very well kept. The vice still has a doll's arm in it.")
u.light(26, 6, "#e8f0d8", 6, .8, .02, 2.2)
# store: tank, plant benches, shelves
P("hm_tank_x", 24, 11, lint=False, id="br_tank", name="Tank", use="home_water()", desc="Three thousand litres, fed by the hill. It tastes of iron and of nothing else.")
G = has("grow"); P("hm_grow_x", 28, 11, lint=False, id="br_grow", name="Plant bench", use="home_garden()", lit=ALWAYS, light=dict(color="#d0a0ff", r=4, e=.9, flicker=.0, z=1.2), desc="Lettuce, cress, and one tomato that means it.", **{"if": G}); P("hm_peg", 29, 12, lint=False, name="Room for a plant bench", use=BOOK, desc="Two frames lean on the wall, with tubes in them. The earth in them is older than bread.", **{"if": "not " + G})
for x in (31, 32, 33): P("shelf", x, 11, lint=False, face="s", name="Stores", desc="Empty tins, washed, in rows, labels to the front. He must have had a great deal of time.")
u.container("crate_large", 33, 16, loot="bk_supply_t2", lint=False, name="Crate", desc="FOR WHEN THE CHILDREN COME BACK. It has never been opened.", id="br_crate"); P("crate", 31, 17, lint=False, name="Crate", desc="Candles. Birthday ones.")
for n, x in ((1, 24), (2, 28)): P("bed", x, 16, lint=False, id="br_bunk_%d" % n, name="Bed", desc="A new one. It still smells of wood.", **{"if": has("bunk%d" % n)}); P("hm_chalk", x, 16, lint=False, flat=True, solid=False, name="Room for a bed", use=BOOK, **{"if": "not " + has("bunk%d" % n)})
P("hm_desk_y", 10, 11, lint=False, id="br_book", name="Shelter log", dialogue="br_book", lit=ALWAYS, light=dict(color="#ffd890", r=4, e=.7, flicker=.02, z=1.2), desc="K. BRENNER, DISTRICT INSPECTOR, it says on the cover, and under it, in brackets: FATHER.")
B = has("bed"); P("bed", 20, 15, lint=False, id="br_mine", name="Your bed", use="home_sleep()", desc="In the warm corner. One hears the clock through the wall.", **{"if": B}); P("hm_chalk", 20, 15, lint=False, flat=True, solid=False, name="Room for a bed", use=BOOK, **{"if": "not " + B})
u.light(25, 14, "#ffe0b0", 6, .7, .02, 2.2); u.light(31, 14, "#ffe0b0", 6, .7, .02, 2.2)
u.spawn("default", 5, 13); u.spawn("from_up", 5, 13); u.spawn("bed", 19, 16); u.spawn("book", 12, 12)
u.save()
