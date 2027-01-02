"""Talsperre Kaltwasser, the foot: the wall seen from below, the power house, the river, and the hamlet of the pledges.
Run: ~/tools/venv/bin/python tools/maps/talsperre_fuss.py      -> data/maps/kaltwasser_foot.json
Layout (tiles): the wall stands along y = 8, x 16-135, ten pieces of 12 m as on the crest (gate I x 46, II 58, III 94, IV 106);
  the stilling basin under gates I and II, x 38-67, y 9-27, from it the river x 44-61 to the south edge; a dry basin under III and IV, x 88-112;
  the power house x 64-88, y 10-18; the hamlet x 76-138, y 34-84; the cable car and the lower door of the wall on the left bank; the bridge y 46-51.
States as in tools/maps/talsperre.py; when all gates have been opened (kw_drowned) nobody gets down here any more."""
import sys, os, random
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map, KIT
for f in ("alpine_rock", "snow", "moss", "forest_floor", "sand_wet", "farmland"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)
W, H = 150, 104
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("kaltwasser_foot", "Kaltwasser, under the wall", W, H, floor="grass_dry", music="settlement", amb="weir", region="alpine_vaults", biome="mountains",
        weather=["overcast", "clear", "fog", "overcast", "rain", "clear"], spawn_face=2, border_force={"n": "alp", "w": "alp"}, border_gap={"n": [8, 120]}, on_enter=["shells()"],
        first_enter=["show_text('Under the wall', 'It takes you a while to find the top of it.\\n\\nFrom up there it was a road. From down here it is the end of the world, and it is wet, and behind it there is a lake. One can hear it: a long way up, white water is coming down the second gate, and the ground trembles with it, very slightly, like the skin of an animal asleep.\\n\\nThere are three houses. Somebody is baking bread.')", "set_flag('kw_foot')", "xp(30)"])
m.rng = R = random.Random(20810314)
THEFT = ["add_num('kw_pilfer', 1)", "karma_add(-1)", say("They are guests here, and so are you. One doesn't.", "dim")]
def light(x, y, c="#ffd08a", r=6, e=.9, fl=.0, z=2.5, **kw): m.light(x, y, c, r, e, fl, z, **kw)
yy, xx = np.mgrid[0:H, 0:W] + .5
# ---------------------------------------------------------------- the river
mid = np.interp(yy[:, 0], [0, 27, 40, 50, 66, 84, 104], [53, 53, 52, 53, 55, 51, 49]); half = np.interp(yy[:, 0], [0, 26, 31, 44, 60, 104], [15, 15, 10, 8.5, 9, 10]); wob = np.sin(yy[:, 0] * .55) * .7 + np.sin(yy[:, 0] * .23 + 1) * .9
off = half[:, None] + wob[:, None] * (yy > 28) - np.abs(xx - mid[:, None]); bed = np.interp(off, [-2.0, 0, 2, 5], [1.5, 1.12, .2, -.9]); bed = np.where(off < -2.0, 9, bed); bed = np.where((yy < 27) & (off > -1), np.where(off > .3, -.9, 9), bed); bed = np.where(yy < 9.2, 9, bed)
WET = bed < 5; STILL = [["flag('kw_truth')", 1.16], .95]
m.patches("alpine_rock", 26, 2, 5); m.patches("moss", 20, 1.5, 4); m.patches("gravel", 14, 1.5, 3); m.patches("snow", 15, 1.5, 3.6); m.patches("forest_floor", 16, 2, 5, rect=(100, 20, 50, 84))
for y in range(H):
    for x in range(W):
        if WET[y, x]: m.fl[y][x] = "gravel" if R.random() < .8 else "sand_wet"
m.fill(14, 8, 126, 2, "concrete_cracked"); m.fill(0, 0, W, 8, "concrete")
for x in range(W):
    for y in range(8): m.block(x, y) if y == 7 else None
m.meta["blocks"] = [b for b in m.meta.get("blocks", []) if b[1] != 7] + [[0, 0, W, 8, 1]]
# the right bank: where the wall ends the mountain goes on, with scree in front of it
m.fill(136, 0, W - 136, 10, "alpine_rock"); R2 = random.Random(77)
for x in range(136, W):
    for y in range(0, 10):
        if R2.random() < .22: m.fl[y][x] = "snow" if R2.random() < .6 else "gravel"
for x, y, k in ((136, 7, "rk_alp_a"), (138, 4, "rk_alp_b"), (141, 7, "rk_alp_e"), (143, 3, "tree_spruce_black"), (139, 1, "tree_spruce"), (145, 6, "rk_alp_c"), (147, 2, "tree_spruce_black"), (148, 8, "rk_alp_f"), (136, 2, "tree_dead_conifer"), (141, 1, "rk_alp_d")): m.prop(k, x, y, lint=False, name="Scree" if k[:2] == "rk" else None) if k[:2] == "rk" else m.prop(k, x, y, lint=False)
def edge(x0, x1, y0, y1):                                   # the walls of the basin
    for y in range(y0, y1):
        for x in (x0, x1): m.fl[y][x] = "concrete"
m.fill(34, 9, 4, 20, "concrete"); m.fill(68, 20, 4, 9, "concrete"); m.fill(38, 27, 4, 2, "concrete")
for y in (11, 15, 19, 23): m.prop("ts_par_y", 37, y)
for y in (20, 24): m.prop("ts_par_y", 68, y)
# the dry basin under III and IV
m.fill(87, 9, 27, 13, "concrete_cracked"); m.patches("gravel", 9, 1.5, 3, rect=(88, 10, 24, 10), only=["concrete_cracked"]); m.patches("moss", 8, 1, 2.5, rect=(88, 9, 26, 12), only=["concrete_cracked", "gravel"])
for x in (87, 91, 95): m.prop("ts_par_x", x, 22)
for x in (107, 111): m.prop("ts_par_b_x" if x == 107 else "ts_par_x", x, 22)
# roads
m.fill(62, 19, 28, 6, "concrete_cracked"); m.road([(76, 20), (76, 30), (84, 44), (84, 48), (64, 48)], "gravel", 4); m.road([(40, 48), (20, 46), (19, 30), (19, 12)], "gravel", 3); m.road([(84, 46), (96, 54), (112, 56), (128, 52)], "gravel", 3); m.road([(84, 46), (80, 66), (74, 84), (73, 103)], "gravel", 4); m.road([(103, 30), (103, 20)], "gravel", 2); m.road([(96, 54), (103, 42), (103, 30)], "gravel", 2); m.road([(112, 56), (108, 74), (100, 80)], "gravel", 2)
m.fill(94, 52, 20, 10, "gravel"); m.patches("concrete_cracked", 4, 1.5, 2.5, rect=(94, 52, 20, 10), only=["gravel"])
# the bridge
DECKS = []
for i, x in enumerate((40, 48, 56)): m.prop("wh_walk6%s_x" % "aba"[i], x, 46, flat=True, solid=False, name="Bridge"); DECKS.append([x, 46, 8, 6])
m.fill(40, 46, 24, 6, "wood_planks")
for x in range(40, 64, 4): m.prop("gw_rail_a_x", x, 46) if x not in () else None; m.prop("gw_rail_b_x", x, 51)
for x in range(36, 68):
    for y in range(46, 52): m.keep.add((x, y))

# ---------------------------------------------------------------- the wall
SEG = "abggabgdba"; face = [["ts_up_" + c, 22 + 12 * i, 8] for i, c in enumerate(SEG)]; GATES = (46, 58, 94, 106)
m.prop("ts_power", 64, 10, id="kw_power", name="Power house", desc="KRAFTWERK KALTWASSER. Every pane is clean. Behind them it is green and warm, and something very big goes round.", to="map:kaltwasser_wall:hall", lit={})
light(76, 21, "#ffd9a0", 8, 1.0, .0, 4.0); light(68, 20, "#ffb060", 5, .7, .0, 3.0); light(84, 20, "#ffb060", 5, .7, .0, 3.0)
m._add(dict(x=18, y=8, size=[3, 1], solid=False, name="Steel door", to="map:kaltwasser_wall:lower", id="kw_lowdoor", desc="A door in the foot of the wall. Above it a lamp, on it a sign: GALLERY. MIND THE WET.")); light(19, 9, "#ffb060", 5, .9, .0, 2.8)
m._add(dict(x=126, y=8, size=[3, 1], solid=False, name="Steel door", text="Welded shut. The weld is a hundred years old, and somebody did it in a hurry: it runs, and where it has run it has dripped on the step. One could take it for wax.", id="kw_lowdoor2")); light(127, 9, "#ffb060", 4, .7, .0, 2.8)
# the dry chute: four hundred and twelve stones
for i, (x, y, v) in enumerate(((100, 10, "x"), (104, 11, "x"), (108, 10, "x"), (102, 14, "y"), (110, 14, "y"))): m.prop("ts_candles_" + v, x, y, no_snow=True, name="Candles", desc="Jam jars. Three of them are burning. Somebody was here this morning.", light=dict(color="#ffb45a", r=4, e=.8, flicker=.30, z=.3, always=True), **{"if": "not flag('kw_drowned')"})
m.prop("rock_small", 105, 9, id="kw_stones", name="Stones", dialogue="kw_stones", solid=False)
# ---------------------------------------------------------------- left bank: cable car
m.fill(20, 32, 10, 7, "concrete_cracked"); m.prop("ts_cabin_y", 23, 33, id="kw_cabin", name="Cable car", desc="Number 1. Room for eleven. On the bench inside there is a cushion, and the cushion has a name on it: DORLI.", dialogue="kw_cable2"); m.prop("bench", 20, 33, 1, view=True, name="Bench", desc="For those who are waiting for number 1."); light(27, 36, "#ffd08a", 6, .9, .0, 3.0); m.prop("notice_board", 21, 39, name="Sign", desc="UP: 4 MINUTES. DOWN: 4 MINUTES. IN A THUNDERSTORM: NOT AT ALL.")
m.prop("sandbags", 30, 56, name="Flood wall", desc="Two rows of sandbags, and behind them nothing that one could protect with them. They were laid for the feeling of it."); m.prop("sandbags", 32, 56)
# ---------------------------------------------------------------- the hamlet
LIT = {"from": 16.5, "to": 22.0, "morning": [4.5, 7.5], "tint": "#f5b261"}; ALIVE = "not flag('kw_truth')"
def house(kid, x, y, id, name, enter=None, lit=LIT):
    o = KIT[kid]["org"]; S = m.kit(kid, x + o[0], y + o[1], id=id, name=name, pave=None, enter=enter, lit=dict(lit)); S["P"] = lambda p, a, b, r=0, **kw: m.prop(p, x + a, y + b, r, **kw); S["C"] = lambda p, a, b, r=0, **kw: m.container(p, x + a, y + b, r=r, **kw)
    w, h = KIT[kid]["size"]; q = KIT[kid]["inner"][0]
    for j in range(q[1], q[1] + q[3]):
        for i in range(q[0], q[0] + q[2]): m.fl[y + j][x + i] = "wood_planks"
    light(x + q[0] + q[2] // 2, y + q[1] + q[3] // 2, "#ffc27a", 6, .95, .06, 2.0); return S
BED = dict(name="Bed", desc="A patchwork quilt. Every patch is from a different shirt, and somebody could tell you whose.")
S = house("gw_cab_a_s", 88, 40, "kw_dorli", "Steintal House", [say("Fifty-one calendars on the wall, one over the other, so that the newest sticks out a good hand's breadth. It smells of coffee made of acorns.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("rg_chair", 5, 3, name="Armchair", desc="It has taken her shape.", solid=False); P("table_round", 6, 3, name="Table", desc="A game of patience, laid out. It doesn't come out. It hasn't come out since Tuesday."); P("stove", 8, 1, name="Stove"); P("shelf", 3, 1, name="Shelf", desc="Fifty-one jars of plum jam. One from every year. The first has gone black."); C("footlocker", 1, 5, items=[["kw_plum", 2], ["coin", 24]], name="Chest", use=THEFT)
S = house("gw_cab_b_s", 116, 42, "kw_matthis", "Mühltal House", [say("It's as warm as the inside of a loaf. There's flour on everything, and a fiddle on the wall with flour on it too.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("f_table_trestle", 4, 3, name="Dough table", desc="Forty rolls in rows. He has pressed his thumb into each of them."); P("stove", 8, 1, name="Oven", desc="It's never been cold, he says, since he came."); P("shelf", 6, 1, name="Flour", desc="From the Mühltal. It comes up every month with the cable car, and it's the only letter that he gets."); C("crate", 1, 6, loot="kw_bread", name="Bread box", desc="For the crew, for the pledges, for whoever comes by.", use=THEFT)
S = house("gw_cab_c_s", 102, 66, "kw_sepp", "Lärchental House", [say("Everything in here is too high: the hooks, the shelf, the table. Somebody has built a little set of steps, and it goes with him from one to the next.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("bed", 3, 1, name="Bed", desc="Made. Nobody sleeps in it. \"That's for when my brother comes,\" says a slip of paper on the pillow."); P("table", 6, 3, name="Table", desc="Drawings. All of them are the wall. On one of them it has a face.", id="kw_drawings", use=["set_flag('kw_drawn')", say("Drawings, and all of them are the wall. On one of them it has a face, and a long black crack from the eye down to the chin. Beside it, with an arrow: HERE. EVERY YEAR LONGER.")]); P("chair", 8, 3, 1, solid=False); P("stove", 11, 1, name="Stove"); C("footlocker", 1, 6, items=[["kw_marble", 3], ["rope", 1]], name="Treasure chest", desc="TOP SECRET, it says on it. SEPP AMREIN. HANDS OFF. PLEASE.", use=THEFT)
for (x, y, c, col, nm, tx) in ((98, 51, "red", "#ff5a3c", "The lamp of the Steintal", "A red lamp on a pole. As long as it burns, the Steintal has somebody here, and the dam keeps its word."), (126, 53, "blue", "#5a9cff", "The lamp of the Mühltal", "A blue lamp on a pole. As long as it burns, the Mühltal has somebody here."), (112, 77, "yellow", "#ffc83c", "The lamp of the Lärchental", "A yellow lamp on a pole. It hangs lower than the others, so that he can reach it.")):
    m.prop("ts_pledge_" + c, x, y, name=nm, desc=tx, solid=False, light=dict(color=col, r=6, e=1.1, flicker=.06, z=2.5), **{"if": ALIVE})
m.prop("fence_wood", 86, 72, 1, name="A fourth pole", dialogue="kw_pole", id="kw_pole", solid=True)
for x, y in ((84, 70), (85, 70), (88, 70), (89, 70), (84, 77), (89, 77)): m.prop("rock_small", x, y, solid=False, name="Foundation", desc="Somebody has laid out a house here, in stones, and then never built it.")
m.fill(84, 70, 6, 8, "moss")
# the green between the houses
m.prop("gw_table_x", 99, 56, name="The long table", desc="Three sit here, and there's room for sixteen."); m.prop("w_well", 109, 53, name="Well", desc="It tastes of stone. It's the only water here that hasn't been through the wall."); [m.prop("bench", x, y, name="Bench", solid=False) for y in (55, 58) for x in (99, 101, 103, 105)]; m.prop("fire_barrel", 97, 57, name="Fire barrel", desc="It stands at the head of the table, like a grandfather."); m.prop("clothesline", 91, 52) if "clothesline" in maplib.PROPS else None
for x, y, v in ((88, 54, "dm_garden_a_x"), (88, 58, "dm_garden_b_x"), (128, 58, "dm_garden_a_x"), (118, 66, "dm_garden_b_x")): m.prop(v, x, y, name="Vegetable bed", desc="Cabbage, leeks, beet. The soil came down by cable car, in sacks.", solid=True)
m.prop("ts_pylon_x", 130, 30, name="Pylon", desc="From here it goes over the ridge: one line to the Steintal, one to the Mühltal, one to the Lärchental. A fourth arm sticks out, and there's nothing on it."); m.prop("ts_pylon_x", 132, 88, name="Pylon")
m.fill(90, 25, 20, 7, "gravel"); m.prop("ts_trafo_x", 92, 27, name="Transformer", desc="ROSA feeds this one."); m.prop("ts_trafo_x", 97, 27, name="Transformer", desc="ANNELI feeds this one."); m.prop("ts_trafo_x", 105, 27, name="Transformer", desc="GRETE feeds this one. It's the loud one."); m.prop("ts_bars_x", 91, 25, name="Insulators"); m.prop("ts_bars_x", 104, 25, name="Insulators")
for x in range(90, 110):
    if x not in (102, 103): m.prop("fence_chain", x, 31)
# a little graveyard of pledges
for i, (x, t) in enumerate(((132, "RUEDI KAST, STEINTAL. 31 YEARS HERE."), (134, "LINA ZUMBACH, MÜHLTAL. 7 YEARS HERE."), (136, "TWO CHILDREN FROM THE LÄRCHENTAL. THE COUGH."), (138, "JOHANN AMREIN, LÄRCHENTAL. HE WANTED TO SEE THE SEA."))): m.prop("grave_marker", x, 72 + i % 2, name="Grave", desc=t)
m.exit(70, 102, 8, 2, name="Down the valley"); m.prop("sign_post", 79, 98, name="Signpost", desc="STEINTAL 3 DAYS. MÜHLTAL 2 DAYS. LÄRCHENTAL 4 DAYS. Of the fourth arm only the stump is left. It's been sawn off, and quite tidily.", id="kw_signpost", use=["set_flag('kw_saw_sign')", say("STEINTAL 3 DAYS. MÜHLTAL 2. LÄRCHENTAL 4. The fourth arm has been sawn off, and quite tidily.")])
m.container("crate", 24, 60, loot="kw_cache", name="Something in the bushes", desc="A box under a tarpaulin. Whoever pulled it out of the river wanted to come back for it."); m.prop("w_wreck_wagon_green", 12, 66, name="Car", desc="It came down here with the water, once. There's a birch growing through it that is a good deal older than you.")
# ---------------------------------------------------------------- water in the air
OPEN = "flag('kw_drowned')"
m.meta["dam"] = {"no_haze": ["n"], "bare": [[16, -60, 132, 68]], "face": face,
                 "falls": [dict(x=x, y=8, w=9.7, top=17.5, foot=0, slope=.30, flow=[["flag('kw_truth')", .95], ["flag('kw_fixed')", .22], 0] if i == 3 else [["flag('kw_truth')", .7], .46] if i == 1 else [["flag('kw_truth')", .55], 0]) for i, x in enumerate(GATES)],
                 "foam": [dict(x=53, y=8.4, w=10, h=17, flow=[["flag('kw_truth')", 1.0], .8]), dict(x=41, y=8.4, w=10, h=17, flow=[["flag('kw_truth')", .9], 0]), dict(x=46, y=24, w=14, h=40, flow=.5), dict(x=46, y=58, w=14, h=46, flow=.42)],
                 "spray": [dict(x=58, y=10.5, r=8.5, e=[["flag('kw_truth')", .8], .62]), dict(x=46, y=10.5, r=8, e=[["flag('kw_truth')", .6], 0]), dict(x=94, y=10.5, r=8, e=[["flag('kw_truth')", .6], 0]), dict(x=106, y=10.5, r=9, e=[["flag('kw_truth')", .9], ["flag('kw_fixed')", .25], 0])],
                 "ropes": [[24, 35.5, 5.6, 21.5, 16, 24, .5], [24.6, 35.5, 5.6, 22.5, 16, 24, .6]] + [[132 + a, 32 + b, h, 134 + a, 90 + b, h, 3] for a, b, h in ((-3.3, 0, 12), (3.3, 0, 12), (-2.5, 0, 14.5), (2.5, 0, 14.5))]}
m.meta["tide"] = {"steep": True, "still": STILL, "rows": ["".join("~" if v > 5 else chr(97 + int(np.clip(round((v + 1.2) / .15), 0, 24))) for v in bed[y]) for y in range(H)], "decks": DECKS}
# ---------------------------------------------------------------- what grows here
TREES = ["tree_spruce_black", "tree_spruce_black", "tree_spruce", "tree_fir_young", "tree_fir_young_b", "tree_birch_winter", "tree_dead_conifer"]; SOIL = ["grass_dry", "alpine_rock", "moss", "snow", "forest_floor"]
for p in list(m.props): pass
for y in range(H):
    for x in range(W):
        if WET[y, x]: m.keep.add((x, y))
for y in range(48, 66):                                     # (nobody plants a fir in front of the table)
    for x in range(92, 116): m.keep.add((x, y))
m.scatter(TREES, 74, rect=(0, 12, 36, 90), floors=SOIL); m.scatter(TREES, 60, rect=(112, 10, 37, 92), floors=SOIL); m.scatter(TREES, 26, rect=(62, 76, 60, 26), floors=SOIL); m.scatter(TREES, 8, rect=(64, 30, 22, 12), floors=SOIL)
m.scatter(["rock_small", "rock_large", "bush_juniper", "bush_juniper_low"], 80, rect=(0, 12, 150, 90), floors=SOIL)
# ---------------------------------------------------------------- people
m.spawn("default", 73, 98); m.spawn("cable", 24, 40); m.spawn("hall", 76, 21); m.spawn("lower", 19, 11)
A = m.actor; HERE = "not flag('kw_ruhl') and not flag('kw_drowned')"
A("kw_dorli", 97, 54, id="kw_dorli", face=2, **{"if": HERE}); A("kw_matthis", 113, 55, id="kw_matthis", face=2, **{"if": HERE}); A("kw_sepp", 104, 62, id="kw_sepp", face=6, **{"if": HERE + " and not flag('kw_sepp_left')"})
A("kw_soldier", 78, 24, id="kw_foot0", face=2, **{"if": "flag('kw_ruhl')"}); A("kw_soldier", 100, 52, id="kw_foot1", face=2, **{"if": "flag('kw_ruhl')"}); A("kw_soldier", 68, 48, id="kw_foot2", face=2, **{"if": "flag('kw_ruhl')"})
for i, (x, y) in enumerate(((95, 57), (107, 57), (100, 59), (111, 59))): A("kw_guest%d" % (i % 3), x, y, id="kw_guest%d" % i, face=(2, 4, 6, 0)[i], **{"if": "flag('kw_truth')"})
m.meta["lurkers"] = {"tpl": "lake_lurker", "n": 1}          # by night, in the old river (scripts/world/ext/lurk.gd)
m.validate(); m.save()
