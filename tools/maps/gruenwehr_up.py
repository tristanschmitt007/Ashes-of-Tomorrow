"""The Crowns of Gruenwehr: the town itself, seventeen metres up, on decks round eight firs.
Run: ~/tools/venv/bin/python tools/maps/gruenwehr_up.py [--ascii]      -> data/maps/gruenwehr_up.json
The map is void with islands of planks in it. ISLES lists them in squares of 4 x 4 tiles; railings, edges and the picture of the depth
below (scripts/world/ext/height.gd, key "height") follow from that, BRIDGES joins them. One walks in a ring, and across it:
  A Crown 44-67, 32-55: the Great Fir, the tensioner, the Warden's house, the long table     B School 16-35, 20-39
  C Healer 44-59, 8-27      D Ropewalk 72-91, 12-31      E Thorns 76-95, 40-59      F Sleepers 68-91, 68-91      G Kitchen 40-59, 64-83
  H Lookout 12-31, 52-71
What stands at (x, y) up here stands over (x + 30, y + 28) of tools/maps/gruenwehr.py."""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map

W, H = 108, 104
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("gruenwehr_up", "Grünwehr, the Crowns", W, H, floor="", music="settlement", amb="wind", region="black_forest", biome="forest",
        weather=["fog", "overcast", "clear", "rain", "overcast"], spawn_face=2, on_enter=["shells()"],
        first_enter=["show_text('The Crowns', 'You come out of the trunk into wind.\\n\\nThere is a street up here. It is made of planks, it goes round a fir, and where it ends a bridge of rope begins, and where the bridge ends there is another fir and another street. Smoke, a bell, somebody beating a carpet over the railing. A child runs across a gap that you would think about for some time.\\n\\nYou look over the edge, once. There are trees down there. You are looking at the tops of them.')",
                     "set_flag('gw_been_up')", "xp(40)"])
m.rng = R = random.Random(318905)
THEFT = ["add_num('gw_thefts', 1)", "karma_add(-1)", say("Nobody has seen it. That is not how they put it here. Here they say: nobody has said anything.", "dim")]
def light(x, y, c="#9df5b4", r=5, e=.8, fl=.05, z=1.9, **kw): m.light(x, y, c, r, e, fl, z, **kw)
GLOW = dict(color="#8df0a6", r=5.5, e=.95, flicker=.06, z=2.7)
WARM = dict(color="#ffb060", r=5.5, e=1.0, flicker=.10, z=1.1)

# ---------------------------------------------------------------- planks, railings, bridges
ISLES = {"A": (11, 8, 16, 13, [(11, 8), (16, 13), (11, 13)]), "B": (4, 5, 8, 9, [(4, 9), (8, 5)]), "C": (11, 2, 14, 6, [(14, 2)]), "D": (18, 3, 22, 7, [(18, 3), (18, 7)]), "E": (19, 10, 23, 14, [(23, 10), (19, 14)]),
         "F": (17, 17, 22, 22, [(22, 17), (22, 22)]), "G": (10, 16, 14, 20, [(10, 20), (14, 20)]), "H": (3, 13, 7, 17, [(3, 13), (3, 17)])}
TRUNKS = [(52, 40, "c"), (22, 30, "a"), (46, 21, "b"), (74, 17, "a"), (88, 50, "b"), (82, 81, "a"), (41, 68, "b"), (14, 57, "a")]
BRIDGES = [("x", 36, 36, 2), ("y", 50, 28, 1), ("x", 60, 24, 3), ("y", 86, 32, 2), ("x", 68, 49, 2), ("y", 84, 60, 2), ("x", 60, 78, 2), ("y", 49, 56, 2), ("x", 32, 65, 2), ("y", 21, 40, 3)]
CELLS = {(i, j) for a, b, c, d, out in ISLES.values() for i in range(a, c + 1) for j in range(b, d + 1) if (i, j) not in out}
decks, edges, spans = [], [], []
OPEN = set()                                           # sides of squares where a bridge begins
for d, x, y, n in BRIDGES:
    for k in range(n):
        a, b = (x + 4 * k, y) if d == "x" else (x, y + 4 * k); spans.append([a, b, d]); m.fill(a, b, 4 if d == "x" else 2, 2 if d == "x" else 4, "wood_planks")
        m.prop("gw_bridge_%s_far" % d, a, b, solid=False); m.prop("gw_bridge_%s_near" % d, *((a, b + 1) if d == "x" else (a + 1, b)), solid=False)
    L = 4 * n
    if d == "x": OPEN |= {("e", (x - 1) // 4, y // 4), ("w", (x + L) // 4, y // 4)}; m.prop("gw_post_x", x - 1, y, solid=False); m.prop("gw_post_x", x + L, y, solid=False)
    else: OPEN |= {("s", x // 4, (y - 1) // 4), ("n", x // 4, (y + L) // 4)}; m.prop("gw_post_y", x, y - 1, solid=False); m.prop("gw_post_y", x, y + L, solid=False)
    for a in range(x - 2, x + (L if d == "x" else 2) + 2):
        for b in range(y - 2, y + (2 if d == "x" else L) + 2): m.keep.add((a, b))
for i, j in sorted(CELLS, key=lambda c: (c[0] + c[1], c[0])):
    x, y = 4 * i, 4 * j; m.fill(x, y, 4, 4, "wood_planks"); decks.append([x, y, "%s_%s" % (R.choice("abc"), "xy"[(i * 7 + j * 3) % 5 < 2])])
    v = R.choice("aab")
    if (i, j + 1) not in CELLS: o = ("s", i, j) in OPEN; edges.append([x, y + 3, ("o" if o else v) + "_x"]); o or m.prop("gw_edge_%s_x" % v, x, y + 3, solid=False)
    if (i + 1, j) not in CELLS: o = ("e", i, j) in OPEN; edges.append([x + 3, y, ("o" if o else v) + "_y"]); o or m.prop("gw_edge_%s_y" % v, x + 3, y, solid=False)
    if (i, j - 1) not in CELLS and ("n", i, j) not in OPEN: m.prop("gw_rail_%s_x" % v, x, y, solid=False)
    if (i - 1, j) not in CELLS and ("w", i, j) not in OPEN: m.prop("gw_rail_%s_y" % v, x, y, solid=False)
for x, y, v in TRUNKS: m.prop("gw_up_%s_top" % v, x, y, name="Fir", desc="It goes up as far as it has come, and then a bit. The planks are not nailed to it. They are tied, with a hand's breadth of room, and in spring somebody goes round and lets the ropes out.")
m.meta["height"] = {"drop": 17, "decks": decks, "edges": edges, "bridges": spans, "trunks": [list(t) for t in TRUNKS]}

# ---------------------------------------------------------------- houses
LIT = {"from": 17.5, "to": 22.3, "morning": [5.2, 7.5]}
def house(kid, x, y, id, name, enter=None, lit=LIT):
    """its corner at (x, y)"""
    o = maplib.KIT[kid]["org"]; S = m.kit(kid, x + o[0], y + o[1], id=id, name=name, pave=None, enter=enter, lit=dict(lit)); S["P"] = lambda p, a, b, r=0, **kw: m.prop(p, x + a, y + b, r, **kw); S["C"] = lambda p, a, b, r=0, **kw: m.container(p, x + a, y + b, r=r, **kw)
    w, h = maplib.KIT[kid]["size"]; q = maplib.KIT[kid]["inner"][0]; light(x + q[0] + q[2] // 2, y + q[1] + q[3] // 2, "#ffc27a", 6, .95, .06, 2.0); return S
BED = dict(name="Bed", desc="Moss, sewn into sacking. It is changed twice a year, and it smells of the day it was changed.")
# A: the Warden
S = house("gw_cab_a_s", 57, 33, "gw_warden", "The Warden's house", [say("There is no bread in this house, no stove that has been lit, and no lamp. There is a skylight, and under it a chair.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("rg_chair", 5, 3, face="+y", name="The chair under the skylight", desc="She sits here from ten until two. Where the arms are, the wood has gone pale, and everywhere else it hasn't.", solid=False, id="gw_chair")
P("table", 7, 1, name="Table", desc="Seven pressed leaves, a magnifying glass, a letter from Soltau. At the top somebody has practised a sentence: THE FOREST THANKS YOU. Four times."); P("shelf", 3, 1, name="Shelf", desc="The Warden's books. Forestry, all of them, before the war: thinning, drainage, yield. In the margins, in pencil, somebody has been arguing for forty years.", use=["set_flag('gw_books')"], id="gw_books")
C("footlocker", 8, 5, items=[["sb_leaf_primer", 1], ["herb_woundwort", 2]], name="Chest", desc="A cloak, folded. Under it, a baker's apron.", use=THEFT); P("overgrowth_leaves", 2, 4, flat=True, solid=False)
# C: the healer
S = house("gw_cab_b_e", 44, 9, "gw_heal", "Mechthild's", [say("Bunches from the rafters, so low that you part them with your hands. It smells of mint, resin, and something that will hurt.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("bed", 3, 1, **BED); P("bed", 1, 7, **BED); P("f_table_trestle", 5, 7, name="Work table", desc="A mortar, a saw, a honey jar. The honey is for after the saw."); P("shelf", 6, 1, name="Remedies", desc="WOUNDWORT. YARROW. WILLOW. NOT THIS ONE. The last jar is the largest."); P("chair", 5, 6, solid=False, name="Stool")
C("w_medkit_box", 1, 4, loot="medicine_cabinet", name="Medicine box", desc="From before the war, with a red cross on it. She has crossed out the cross and drawn a leaf. Then she has thought again, and drawn the cross.", use=THEFT)
# D: Kern, ropemaker
S = house("gw_cab_b_s", 80, 13, "gw_kern", "The Kerns'", [say("Two beds, two hooks, two bowls. Over one of the beds hangs a rope with sixteen knots in it, a hand apart. They are his height, year by year. The knots stop at sixteen, because after that one can't reach.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("bed", 3, 1, **BED, id="gw_veit_bed"); P("table_round", 6, 3); P("chair", 5, 3, solid=False); P("chair", 7, 3, 1, solid=False); P("stove", 8, 1); C("shelf", 6, 1, items=[["rope", 1]], name="Shelf", desc="Hemp, wax, a spare bowl. It has a name scratched in it, and the name isn't anybody's here.", use=THEFT)
# E: the Thorns
S = house("gw_cab_a_e", 77, 41, "gw_thorns", "The Thorn House", [say("Saws on the wall, sorted by size. They have been taken from people, and each of them has a tag with a place on it and a date.")]); P, C = S["P"], S["C"]
P("bunk", 1, 1, **BED); P("bunk", 3, 1, **BED); P("bunk", 1, 7, **BED); P("f_table_trestle", 4, 4, name="Map table", desc="The Iron Basin, drawn on a bedsheet. Pumps, pylons, a colliery. Some are crossed out. Next to the colliery somebody has drawn a very small flower.", id="gw_dorn_map", use=["set_flag('gw_saw_map')"]); P("bench", 4, 5, view=True, solid=False, name="Bench"); P("bench", 4, 3, view=True, solid=False, name="Bench")
C("w_ammo_box", 6, 1, loot="locker", lock=45, name="Ammunition", desc="Counted, in chalk, on the lid: 84. Crossed out: 78. Crossed out: 71.", use=THEFT); P("shelf", 6, 7, name="Shelf", desc="Fuses, clockwork, a primer for children with a pressed leaf on every page.")
# B: the school
S = house("gw_cab_c_s", 18, 20, "gw_school", "The school", [say("Small benches, a stove with a guard, and on the wall a map of the world with a hole in it at the height where children stand. They all wanted to touch where they were.")]); P, C = S["P"], S["C"]
for a, b in ((4, 2), (6, 2), (8, 2), (4, 4), (6, 4), (8, 4)): P("bench", a, b, solid=False, name="Bench", desc="Initials, hearts, a squirrel with teeth. Under the squirrel: AFRA SAW THIS.")
P("table", 2, 3, 1, name="Teacher's desk", desc="Nineteen slates, and a tin: TEETH. Under it, smaller: YOUR OWN."); P("gw_jars_x", 9, 1, name="School shelf", desc="Seeds, feathers, a hand grenade with the inside taken out. Labelled, like the others: DO NOT PLANT."); P("stove", 12, 1); C("f_pantry_blue", 1, 1, loot="toolbox", name="Cupboard", desc="Chalk, string, lost mittens. There are eleven, and no two are for the same child.")
# F: sleepers
S = house("gw_cab_c_s", 69, 69, "gw_sleep1", "The sleeping house", [say("Two rows of beds, curtains made of everything. It is the warmest room in the Crowns, and the only one where people whisper by day.")]); P, C = S["P"], S["C"]
SL1 = [(69 + a, 69 + b) for a, b in ((1, 1), (3, 1), (5, 1), (7, 1), (9, 1), (11, 1), (1, 5), (3, 5), (5, 5), (10, 5), (12, 5))]
for a, b in SL1: m.prop("bed", a, b, **BED)
S = house("gw_cab_a_e", 69, 80, "gw_sleep2", "The family house", [say("Three families, one stove, and a line drawn across the floor in chalk. It has been drawn several times, in several places.")]); P, C = S["P"], S["C"]
SL2 = [(69 + a, 80 + b) for a, b in ((1, 1), (3, 1), (1, 4), (1, 7), (3, 7))]
for a, b in SL2: m.prop("bed", a, b, **BED)
P("stove", 6, 1); P("table_round", 5, 7); C("footlocker", 3, 4, loot="toolbox", name="Chest", desc="Children's shoes, in eleven sizes. They go down the line, and then back to the beginning.", use=THEFT)
# G: the kitchen
S = house("gw_cab_a_s", 48, 65, "gw_kitchen", "Ottilie's kitchen", [say("Heat, onions, and a woman's voice that says: \"Feet.\"")]); P, C = S["P"], S["C"]
P("stove", 1, 1); P("stove", 2, 1); P("f_table_trestle", 4, 3, name="Kitchen table", desc="Acorn flour, mushrooms in order of trust."); P("shelf", 5, 1, name="Bowls", desc="A hundred and twelve, one for each of them. A hundred and thirteen. Somebody has put out one for you."); P("barrel", 8, 1, name="Barrel", desc="Sauerkraut. It is older than you would like, and better."); P("bench", 4, 4, view=True, solid=False, name="Bench", desc="Where one peels."); P("sack_pile", 10, 1, name="Acorns, washed")
C("f_pantry_blue", 7, 1, loot="kitchen", name="Larder", desc="Honey, dried mushrooms, a ham with a tag on it: FOR WHEN IT MATTERS.", use=THEFT); P("bed", 1, 5, **BED)
# H: the lookout
S = house("gw_cab_b_s", 20, 53, "gw_look", "The watch house", [say("Three hammocks, two people, and a card game that has been going on since October.")]); P, C = S["P"], S["C"]
for a, b in ((1, 1), (3, 1), (8, 1)): P("bunk", a, b, **BED)
P("table_round", 5, 4, name="Table", desc="A card game. The stakes are acorns, and somebody is down four hundred."); P("chair", 4, 4, solid=False); P("chair", 6, 4, 1, solid=False); C("locker", 6, 1, loot="locker", lock=30, name="Watch locker", use=THEFT)

# ---------------------------------------------------------------- what stands on the decks
m.prop("gw_table_x", 47, 51, id="gw_long_table", name="The long table", desc="Half a fir, flat side up. Everybody in Grünwehr eats here on a clear evening. The places are not marked, and it is known whose they are.")
m.prop("gw_winch", 46, 42, id="gw_winch", name="The Listener", dialogue="gw_winch", desc="A drum with a wire rope on it, thick as an arm, that goes up into the crown and hums. Moss on the iron, ribbons in the moss. On the side there is a round dial. They call it the Listener, and nobody leans on it.")
light(47, 43, r=4.5, e=.8)
m.prop("hatch_open", 55, 46, id="gw_down", name="Stairs in the Great Fir", to="map:gruenwehr_fir:top", desc="A hatch at the foot of the trunk, and under it steps, worn like a river bed.")
m.prop("gw_lift", 68, 44, id="gw_lift_up", name="The basket", solid=True, use=["say('The rope runs out through your hands, and the fir goes past, and goes past.', 'dim')", "say('Down.', 'dim')", "goto_map('gruenwehr', 'lift')"], desc="A basket on a rope. It goes to the ground in about a minute. There is another way of saying that.")
m.prop("barrel", 60, 44, name="Rain barrel", desc="It is emptied every evening and full every morning. They call that *the early shift*."); m.prop("bench", 58, 47, view=True, name="Bench", solid=False); m.prop("bench", 62, 43, 1, view=True, name="Bench", solid=False)
m.prop("notice_board", 59, 51, name="Board", dialogue="gw_board", id="gw_board", desc="Leaves with writing on them, pinned with thorns.")
for a, b in ((46, 49), (57, 53), (65, 42), (54, 34), (34, 30), (17, 36), (31, 26), (52, 21), (57, 25), (73, 27), (90, 22), (82, 54), (91, 43), (93, 56), (85, 70), (79, 79), (89, 86), (56, 74), (44, 77), (30, 62), (22, 69)):
    m.prop("gw_lamp", a, b, name="Foxfire lamp", light=dict(GLOW), desc="A glass with glowing mushrooms in it. Nobody lights a flame up here who does not have to. The mushrooms have to be fed.")
# school yard
for a, b in ((27, 32), (29, 32), (27, 34), (29, 34)): m.prop("bench", a, b, view=True, name="Bench", desc="For lessons when it isn't raining, which is called *good weather* here.", solid=False)
m.prop("table_round", 31, 36, name="Nature table", desc="Acorns, a jaw, a pine cone that has closed because rain is coming. It is never wrong.")
# ropewalk
None
m.prop("gw_walk", 75, 29, name="Ropewalk", desc="Three strands of hemp, drawn out over trestles the whole length of the deck. He walks it backwards, twisting, forty steps, without looking. Behind him is the edge.")
m.prop("wh_rope", 88, 24, name="Coils", desc="Every bridge in Grünwehr is his, or his father's. He has carved a K into the post wherever one begins.", solid=False); m.prop("wh_rope", 82, 24, name="Coils", solid=False); m.prop("crate_large", 90, 20, name="Hemp"); m.prop("bench", 84, 24, view=True, name="Bench", solid=False)
# healer's yard
m.prop("gw_bed_b_x", 55, 15, name="Herb box", desc="Yarrow, woundwort, and something with a skull on its label. The skull is smiling."); m.prop("gw_bed_a_x", 55, 19, name="Herb box", desc="It wants nothing but rain, and it gets that."); m.prop("bench", 54, 11, view=True, name="Bench", desc="The waiting room.", solid=False)
# the Thorns' deck: what is hidden here is heavy
m.prop("gw_gel", 78, 53, id="gw_gel", name="Boxes under a tarpaulin", dialogue="gw_gel", desc="Wooden boxes, a dozen or so, roped down. A tarpaulin over them, and fir branches over the tarpaulin. The planks below have a bend in them, and the bend is new.")
m.prop("sack_pile", 80, 55, name="Sacks", desc="Sand. Somebody has carried sand up seventeen metres in order to have something to put in front of something."); None
m.prop("crate_large", 86, 44, name="Saw crate", desc="Blade Camp, autumn. Nine saws, one boot."); m.prop("bench", 90, 46, 1, view=True, solid=False, name="Bench"); m.prop("w_workbench", 88, 42, name="Grindstone and bench", desc="Axes are not allowed in Grünwehr. Here they are made blunt.")
# sleepers
m.prop("wh_line_y", 88, 74, name="Washing", desc="Somebody's shirt, and the wind in it.", solid=False); m.prop("bench", 79, 86, view=True, solid=False, name="Bench"); m.prop("bench", 86, 79, view=True, solid=False, name="Bench"); m.prop("barrel", 78, 82, name="Rain barrel"); m.prop("gw_bed_b_y", 89, 79, name="Salad", desc="Every family has one plant. There are discussions about which.")
# kitchen
m.prop("w_barrel_stove", 49, 76, id="gw_smoke", name="Smoke barrel", light=dict(WARM, always=True), desc="The only open fire in the Crowns. It stands on slate, on sand, on slate, with two buckets beside it, and somebody always looks."); m.prop("sack_pile", 57, 76, name="Acorns", desc="Forty sacks a winter. They have to be washed for three days, or they turn your mouth inside out."); m.prop("bench", 52, 77, view=True, solid=False, name="Bench"); m.prop("barrel", 46, 76, name="Barrel"); m.prop("barrel", 47, 76, name="Barrel")
# lookout
m.prop("bench", 14, 64, 1, view=True, id="gw_view", name="The seat at the edge", solid=False, desc="From here one sees over the whole of the Black Forest, and at night a light, in the north, that comes and goes.", use=["show_text('The seat at the edge', 'Tops of firs, as far as the sky. They move one after the other, like something passing along under a blanket.\\n\\nYou notice after a while that you have been looking for a road.')"])
m.prop("w_lantern", 30, 67, name="Signal lantern", light=dict(WARM), desc="Shuttered. Three long: come home. Two short: don't."); m.prop("gw_sign", 24, 64, name="Counting cord", desc="One leaf for every day, and a knot for every stranger. There is a knot for today.")

# ---------------------------------------------------------------- people
def who(tpl, x, y, **kw): m.actor("gw_" + tpl, x, y, id="gw_" + tpl, **kw)
DAYS = {}
def day(id, *rows): DAYS["gw_" + id] = [list(r) for r in rows]
who("hedda", 49, 44, face=6, **{"if": "not flag('gw_hedda_gone')"}); day("hedda", [5, "stand", 49, 44, 6], [10, "stand", 62, 37, 2], [14, "stroll", 56, 50], [16, "stand", 49, 44, 6], [20, "stand", 51, 53, 6], [21.5, "sleep", 58, 34])
who("wendelin", 78, 26); day("wendelin", [6, "work", 78, 26], [8, "work", 84, 26], [12, "stand", 48, 53, 6], [13, "work", 78, 26], [18, "seat", 84, 24], [19.5, "stand", 50, 53, 6], [21, "sleep", 81, 14])
V = "not flag('gw_veit_planted')"
who("veit", 86, 26, **{"if": V}); day("veit", [6.5, "work", 86, 26], [11, "stroll", 30, 34], [12, "stand", 50, 53, 6], [13, "work", 88, 26], [17, "seat", 62, 43], [19.5, "stand", 49, 53, 6], [22, "sleep", 83, 14])
who("ulrich", 84, 53); day("ulrich", [6, "stand", 84, 53, 3], [9, "stand", 83, 46, 4], [12, "stand", 54, 53, 6], [13, "stand", 84, 53, 3], [17, "stroll", 86, 47], [20, "stand", 83, 46, 4], [23, "sleep", 78, 42])
who("xaver", 86, 47); day("xaver", [7, "work", 88, 44], [12, "stand", 55, 53, 6], [13, "guard", [[86, 47], [92, 44], [86, 56]]], [18, "seat", 90, 46], [22, "sleep", 80, 42])
who("severin", 80, 52); day("severin", [6, "sleep", 78, 48], [13, "stand", 53, 53, 6], [14, "work", 88, 44], [18, "guard", [[80, 52], [82, 57], [88, 57]]])
who("mechthild", 50, 15); day("mechthild", [6, "work", 55, 17], [8, "sell", 48, 16, 0, [[48, 17]]], [12, "stand", 52, 53, 6], [13, "sell", 48, 16, 0, [[48, 17]]], [18, "seat", 54, 11], [21.5, "sleep", 45, 16])
who("patient", 54, 13); day("patient", [8, "seat", 54, 11], [18, "sleep", 47, 10])
who("afra", 25, 25); day("afra", [7, "stand", 30, 30, 2], [8, "stand", 21, 24, 0], [10.5, "stand", 30, 30, 2], [12, "stand", 48, 49, 2], [13, "stand", 21, 24, 0], [16, "stroll", 28, 36], [19.5, "stand", 50, 49, 2], [22, "sleep", SL1[0][0], SL1[0][1]])
KIDS = (("lene", (22, 22), (27, 32), SL2[0]), ("bastel", (24, 22), (29, 32), SL2[1]), ("kuni", (26, 22), (27, 34), SL2[2]), ("wunibald", (22, 24), (29, 34), SL2[3]))
for i, (k, a, b, s) in enumerate(KIDS): who(k, 27 + i, 36); day(k, [7, "stroll", 56, 47 + i % 3], [8, "seat", *a], [10.5, "stroll", 30, 35 + i % 3], [12, "stand", 47 + i, 49, 2], [13, "seat", *b], [15, "stroll", (60, 30, 24, 56)[i], (48, 36, 37, 50)[i]], [20, "sleep", *s])
who("ottilie", 52, 70); day("ottilie", [5, "stand", 50, 67, 6], [9, "sell", 51, 68, 0, [[51, 69]]], [11.5, "stand", 55, 50, 3], [13.5, "work", 50, 78], [17, "stand", 50, 67, 6], [19, "stand", 55, 50, 3], [21.5, "sleep", 49, 70])
who("stani", 54, 76); day("stani", [6, "work", 48, 78], [12, "stand", 51, 49, 2], [13, "work", 55, 77], [19, "seat", 52, 77], [22, "sleep", *SL1[1]])
who("gisbert", 16, 66); day("gisbert", [6, "guard", [[16, 66], [24, 68], [19, 62]]], [18, "stand", 24, 57, 0], [23, "sleep", 21, 54])
who("ruth", 26, 66); day("ruth", [6, "sleep", 23, 54], [13, "stand", 52, 49, 2], [14, "stand", 26, 58, 4], [18, "guard", [[16, 66], [24, 68], [19, 62]]])
FOLK = [(64, 48, 84, 73), (40, 79, 58, 79), (86, 73, 70, 79), (72, 79, 64, 49), (80, 79, 30, 36), (58, 50, 54, 20)]
for i, (a, b, c, d) in enumerate(FOLK, 1):
    who("folk%d" % i, a if (a, b) != (40, 79) else 45, b); s = SL1[i + 1]
    day("folk%d" % i, [6, "stroll", a if i != 2 else 45, b], [9 + i % 3, "work", c, d], [12, "stand", 49 + i * 2, 53 if i % 2 else 49, 6 if i % 2 else 2] if i < 3 else [12, "stroll", 58, 48 + i % 3], [13.5, "work", c, d], [17.5, "stroll", a if i != 2 else 45, b], [20 + i % 3 * .5, "seat", *((58, 47), (62, 43), (79, 86), (86, 79), (52, 77), (84, 24))[i - 1]], [22 + i % 2 * .7, "sleep", *s])

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 55, 48); m.spawn("from_fir", 55, 47); m.spawn("lift", 66, 45)
maplib.daily("gruenwehr_up", DAYS)
m.validate(); m.save()
if "--ascii" in sys.argv:
    b = m.blocked()
    for y in range(H): print("".join(" " if m.fl[y][x] == "" else "#" if b[y][x] else "." for x in range(W)))
