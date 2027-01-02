"""Gruenwehr, the forest floor: eight firs as thick as silos, two farms the forest has taken back, and round it all the Wehr, a double hedge
that moves every morning at five (scripts/world/ext/wehr.gd, key "wehr").
Run: ~/tools/venv/bin/python tools/maps/gruenwehr.py [--ascii]      -> data/maps/gruenwehr.json (needs data/kit.json, tools/kit.py)
The town lives upstairs (tools/maps/gruenwehr_up.py; what stands at (x, y) up there stands over (x + 30, y + 28) here). One gets there
through the Great Fir (tools/maps/gruenwehr_fir.py) or in the basket.
  the outer hedge 26-141, 24-131, the inner one 38-129, 36-119, each two tiles thick, ten tiles of belt between them, and six hedges across
  the belt. RING lists the gaps and on which of the three days (wehr_way()) they are open; every part of the belt can be left at least once
  in three days. Three surveyors went in: one lies in the north-east (way 0), one in the north-west (way 2), and one sits in the north (way 1).
  inside: the Great Fir and Root Square 74-98, 66-92; the swallowed farm 58-73, 42-62; the Gardeners' farm 46-68, 94-112; seed beds
  90-120, 54-66; bees 96-112, 84-106
  outside: the path from the east along y 138, Blasius's post at 146, 138, the charcoal clearing 156-178, 50-76, the pits in the west"""
import sys, os, random, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import json
import maplib
from maplib import Map
for f in ("grass_lush", "farmland", "meadow", "moss", "forest_floor", "leaf_litter"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

W, H = 188, 176
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("gruenwehr", "Grünwehr", W, H, floor="forest_floor", music="settlement", amb="wind", region="black_forest", biome="forest",
        weather=["fog", "overcast", "clear", "rain", "overcast", "fog"], spawn_face=4, border_force={"n": "trees", "w": "trees"}, on_enter=["shells()"],
        first_enter=["show_text('The Wehr', 'There was a path. You have been walking on it for an hour, and you could swear to it.\\n\\nNow there is a hedge. It is twice as high as you are and as thick as a house wall, and it has thorns in it as long as a finger. Behind it, far up, where the trunks go into the mist, there is a light. Then another one. Somebody up there is laughing.\\n\\nYou look round for the path. It has been very quiet about it.')",
                     "discover('gruenwehr')"])
m.rng = R = random.Random(905318)
THEFT = ["add_num('gw_thefts', 1)", "karma_add(-1)", say("Nobody has seen it. That is not how they put it here. Here they say: nobody has said anything.", "dim")]
GLOW = dict(color="#8df0a6", r=5.5, e=.95, flicker=.06, z=2.7)
CAPS = dict(color="#7df0a0", r=3.2, e=.85, flicker=.05, z=.3)
def light(x, y, c="#ffc27a", r=6, e=.9, fl=.05, z=2.0): m.light(x, y, c, r, e, fl, z)

# ---------------------------------------------------------------- ground
m.patches("moss", 90, 2, 6); m.patches("leaf_litter", 70, 2, 5); m.patches("grass_lush", 34, 2, 5)
m.fill(40, 38, 88, 80, "grass_lush"); m.patches("moss", 60, 1.5, 4, rect=(40, 38, 88, 80)); m.patches("meadow", 26, 2, 5, rect=(40, 38, 88, 80)); m.patches("leaf_litter", 16, 1.5, 3, rect=(40, 38, 88, 80))
m.fill(28, 26, 112, 10, "moss"); m.fill(28, 120, 112, 10, "moss"); m.fill(28, 26, 10, 104, "moss"); m.fill(130, 26, 10, 104, "moss")
for r in ((28, 26, 112, 10), (28, 120, 112, 10), (28, 26, 10, 104), (130, 26, 10, 104)): m.patches("forest_floor", 22, 1.5, 3.5, rect=r, only=["moss"]); m.patches("leaf_litter", 12, 1.5, 3, rect=r, only=["moss"])
def path(pts, w=2, f="dirt"): m.road(pts, f, w)
# outside: one path in, and it forks
path([(187, 140), (172, 139), (158, 141), (146, 139), (120, 137), (100, 138), (87, 137), (66, 138), (44, 137), (30, 139)], 3); path([(87, 138), (87, 131)], 3); path([(43, 138), (43, 131)], 3)
path([(148, 139), (147, 124), (149, 110), (147, 99), (150, 84), (156, 72), (162, 66)], 3); path([(148, 99), (141, 99)], 3); path([(30, 139), (20, 134), (14, 124), (16, 112)], 2)
# inside: from the gaps to the Great Fir
path([(128, 83), (122, 84), (112, 86), (98, 82), (88, 80)], 3); path([(71, 118), (70, 110), (78, 104), (80, 92), (85, 84)], 3); path([(40, 95), (44, 93), (58, 90), (66, 88), (80, 82)], 3); path([(83, 38), (84, 48), (86, 58), (92, 66), (94, 76), (88, 80)], 2)
path([(66, 54), (74, 60), (76, 72), (80, 80)], 2); path([(57, 102), (62, 94), (66, 88)], 2); path([(94, 56), (102, 62), (100, 74), (96, 80)], 2); path([(101, 106), (104, 96), (102, 86)], 2)
m.blob(85, 80, 9, "dirt", .25); m.patches("moss", 9, 1, 2, rect=(76, 73, 18, 16), only=["dirt"]); m.patches("leaf_litter", 6, 1, 2, rect=(76, 73, 18, 16), only=["dirt"])
for a in range(76, 95):
    for b in range(74, 89): m.keep.add((a, b))
m.fill(92, 55, 26, 11, "farmland"); m.fill(58, 54, 16, 9, "farmland"); m.fill(59, 98, 9, 14, "farmland")
m.fill(156, 52, 22, 24, "dirt"); m.patches("ash", 16, 1.5, 3.2, rect=(156, 54, 20, 20)); m.patches("leaf_litter", 8, 1, 2, rect=(154, 50, 24, 26), only=["dirt"])

# ---------------------------------------------------------------- the Wehr
GATES = {"oa": [0], "ob": [1], "of": [2], "ia": [1], "ib": [0], "if": [2], "id": [1], "ab": [0, 1], "bc": [0], "ef": [2], "fa": [2]}
RING = {("o", "s", 86): "oa", ("o", "e", 98): "ob", ("o", "s", 42): "of", ("i", "s", 70): "ia", ("i", "e", 82): "ib", ("i", "w", 94): "if", ("i", "n", 82): "id"}
CROSS = [("ab", "s", 112), ("bc", "e", 64), ("cd", "n", 102), ("de", "n", 66), ("ef", "w", 66), ("fa", "s", 58)]
HEDGE = dict(solid=False, name="The Wehr", desc="Blackthorn, dog rose, bramble, grown into each other and through each other. It is warm if you hold your hand close to it.")
gates = {k: {"id": k, "days": v, "props": [], "rects": [], "caps": []} for k, v in GATES.items()}
fixed = []
def briar(x, y, w, h, gate=None, **kw):
    n = "gw_briar_%s_%s" % (R.choice("ab"), "x" if w > h else "y") if max(w, h) == 4 else "gw_briar_c"
    if gate:
        pid = "gw_g_%s%d" % (gate, len(gates[gate]["props"])); m.prop(n, x, y, id=pid, dialogue="gw_hedge_" + gate, **HEDGE); gates[gate]["props"].append(pid); gates[gate]["rects"].append([x, y, w, h])
    else: m.prop(n, x, y, **HEDGE); m.block(x, y, w, h); fixed.append((x, y, w, h))
    for a in range(x - 1, x + w + 1):
        for b in range(y - 1, y + h + 1): m.keep.add((a, b))
def caps(gate, *at):
    for x, y in at:
        pid = "gw_c_%s%d" % (gate, len(gates[gate]["caps"])); m.prop(R.choice(("gw_caps_a", "gw_caps_b")), x, y, id=pid, solid=False, light=dict(CAPS), name="Foxfire", desc="Mushrooms that glow in the dark. They stand on both sides of the gap, like people at a door."); gates[gate]["caps"].append(pid)
def strip(ring, side, a0, a1, at, along):
    """one side of a ring, in lengths of four; it wavers by a tile, but not where it has to fit"""
    o = 0; marks = [k[2] for k in RING if k[0] == ring and k[1] == side]; cross = [c[2] for c in CROSS if c[1] == side]
    for a in range(a0, a1, 4):
        still = a < a0 + 8 or a > a1 - 12 or any(abs(a - q) <= 6 for q in marks + cross); o = 0 if still and abs(o) <= 1 else max(-1, min(1, o + R.choice((-1, 0, 1))))
        g = RING.get((ring, side, a)); x, y = (a, at + o) if along == "x" else (at + o, a); briar(x, y, *((4, 2) if along == "x" else (2, 4)), gate=g)
        if g:
            if along == "x": caps(g, (x - 1, y - 1), (x + 4, y - 1), (x - 1, y + 2), (x + 4, y + 2))
            else: caps(g, (x - 1, y - 1), (x - 1, y + 4), (x + 2, y - 1), (x + 2, y + 4))
for ring, (x0, y0, x1, y1) in (("o", (26, 24, 142, 132)), ("i", (38, 36, 130, 120))):
    strip(ring, "n", x0, x1, y0, "x"); strip(ring, "s", x0, x1, y1 - 2, "x"); strip(ring, "w", y0 + 2, y1 - 2, x0, "y"); strip(ring, "e", y0 + 2, y1 - 2, x1 - 2, "y")
for g, side, a in CROSS:
    b0 = {"n": 26, "s": 120, "w": 28, "e": 130}[side]; v = side in "ns"
    for k, (o, n) in enumerate(((0, 2), (2, 2), (4, 4), (8, 2))):
        x, y = (a, b0 + o) if v else (b0 + o, a); gg = g if n == 4 and g in gates else None; briar(x, y, *(((2, n) if v else (n, 2))), gate=gg)
        if gg: caps(g, *(((x - 1, y), (x + 2, y), (x - 1, y + 3), (x + 2, y + 3)) if v else ((x, y - 1), (x, y + 2), (x + 3, y - 1), (x + 3, y + 2))))
m.meta["wehr"] = {"gates": list(gates.values())}

# ---------------------------------------------------------------- the firs
FIR = dict(name="Fir", desc="Eleven people could hold hands round it. They have tried: it is how they decide whether somebody is grown up.")
for x, y, v in ((52, 58, "a"), (76, 49, "b"), (104, 45, "a"), (118, 78, "b"), (112, 109, "a"), (71, 96, "b"), (44, 85, "a"), (160, 92, "b"), (152, 30, "c"), (168, 118, "a"), (110, 150, "c"), (62, 156, "b"), (8, 150, "a"), (10, 60, "b"), (70, 6, "a"), (122, 8, "b"), (30, 4, "c")): m.prop("gw_fir_" + v, x, y, **FIR)
m.prop("gw_fir_hollow", 81, 67, id="gw_great_fir", name="The Great Fir", to="map:gruenwehr_fir:door", desc="There is a door in it. The steps are worn hollow, the lanterns are mushrooms, and from inside comes the smell of resin and people.")
m.prop("gw_lift", 98, 72, id="gw_lift_down", name="The basket", use=["say('You sit down. Somebody you can\\'t see begins to whistle, and the ground goes away.', 'dim')", "goto_map('gruenwehr_up', 'lift')"], desc="A basket on a rope that goes up, and up, and into the mist. Two sacks, or one person who isn't afraid.")

# ---------------------------------------------------------------- Root Square
m.prop("gw_oath", 88, 77, id="gw_oath", name="The oath-stone", dialogue="gw_oath", desc="Sixty-one notches and a leaf. The moss has been kept out of the letters with a fingernail.")
for a, b in ((79, 76), (92, 76), (77, 86), (93, 86), (100, 74), (68, 90), (122, 87), (74, 112), (46, 97), (69, 63), (92, 54), (106, 84)): m.prop("gw_lamp", a, b, name="Foxfire lamp", light=dict(GLOW), desc="A glass with glowing mushrooms in it, hung from a young larch that somebody bent over while it was green.")
KUNO = m.stall("tinker", 89, 84, "green", name="Kuno's stall", desc="Needles, salt, lamp glass, a wind-up tortoise. NOTHING WITH AN ENGINE, says a board. The tortoise has been argued about.", lamp=False); m.prop("crate_large", 92, 84, name="Kuno's stock"); m.prop("handcart", 94, 88, name="Kuno's cart", desc="The wheels are wrapped in felt. They ask that of everybody.")
m.prop("gw_sign", 82, 86, name="Today's leaves", desc="Leaves on a cord: alder, beech, larch. Everybody who walks by looks at it, and nobody says why.", id="gw_sign", dialogue="gw_sign")
m.prop("well", 76, 78, name="Spring", desc="So cold that it hurts behind the eyes. It has been filtered by a mountain.")
for a, b, r in ((76, 87, 0), (90, 81, 1)): m.prop("bench", a, b, r, name="Bench", solid=False, view=True)

# ---------------------------------------------------------------- farms and houses
LIT = {"from": 17.3, "to": 21.8, "morning": [4.8, 7.2]}
def house(kid, x, y, id, name, enter=None, lit=LIT):
    o = maplib.KIT[kid]["org"]; S = m.kit(kid, x + o[0], y + o[1], id=id, name=name, pave=None, enter=enter, lit=dict(lit)); S["P"] = lambda p, a, b, r=0, **kw: m.prop(p, x + a, y + b, r, **kw); S["C"] = lambda p, a, b, r=0, **kw: m.container(p, x + a, y + b, r=r, **kw)
    w, h = maplib.KIT[kid]["size"]; q = maplib.KIT[kid]["inner"][0]; light(x + q[0] + q[2] // 2, y + q[1] + q[3] // 2, "#ffc27a", 6.5, .95, .06, 2.0); return S
BED = dict(name="Bed", desc="Moss, sewn into sacking. It is changed twice a year, and it smells of the day it was changed.")
S = house("gw_farm_s", 58, 41, "gw_farm1", "The swallowed farm", [say("A farmhouse parlour. The forest has come in through one corner, and somebody has hung a coat on it.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED, id="gw_nb_bed"); P("bed", 3, 1, name="Bed", desc="Made. Nobody has slept in it since 2163. The sheet is changed every spring."); P("stove", 6, 1); P("f_table_trestle", 9, 4, name="Table", desc="Two plates, one cup."); P("chair", 8, 4, solid=False); P("chair", 11, 4, 1, solid=False)
C("f_dresser_kitchen", 11, 1, loot="kitchen", name="Dresser", desc="Plates with a blue rim. One is missing, and where it stood there is an empty seed jar, washed out and turned upside down.", id="gw_nb_dresser", use=["set_flag('gw_jar_seen')", "only(quest('gw_jar') == 10, \"quest_set('gw_jar', 20)\")", say("Behind the plates stands an empty jar. It has been washed. On its lid is a name: GENOVEVA.")])
P("overgrowth_roots_a", 13, 6, flat=True, solid=False); P("f_wardrobe", 5, 1, name="Wardrobe", desc="Somebody's Sunday coat, and lavender, renewed every year."); P("footlocker", 1, 2, name="Chest", desc="Linen, folded along creases that have worn through."); P("gw_jars_x", 7, 1, name="Preserves", desc="Plums of 2162. Nobody has wanted to be the one who opens the last jar."); P("g_sapling_green", 14, 7, solid=False, name="Ash sapling", desc="It has come up between the floorboards. It has been given a stick to lean on.")
S = house("gw_farm_e", 46, 93, "gw_farm2", "The Gardeners' farm", [say("Seed trays on every windowsill, on the stairs, in the cradle. There are people here as well. They have the rest.")]); P, C = S["P"], S["C"]
for a, b in ((1, 1), (3, 1), (5, 1), (1, 11), (3, 11), (5, 11)): P("bed", a, b, **BED)
P("f_table_trestle", 4, 6, name="Sorting table", desc="Wheat, one grain at a time. To the left: sets true. To the right: does not. The right-hand heap is the larger one."); P("gw_jars_y", 1, 6, name="Seed shelf", desc="For trade. Every jar says what it is, where it came from, and who carried it.", id="gw_trade_jars"); C("sack_pile", 7, 1, items=[["cloth", 2]], loot="kitchen", name="Sacks", use=THEFT); P("stove", 8, 14 - 1)
for a, b, n in ((1, 2, "Maren"), (3, 2, "Ivo"), (1, 12, "Old Till"), (3, 12, "The twins")): P("footlocker", a, b, name="Chest", desc="%s, painted on the lid. Work clothes, washed thin, and a twist of paper with seeds in it." % n)
P("chair", 3, 7, 0, solid=False, name="Sorter's chair"); P("chair", 6, 7, 1, solid=False, name="Sorter's chair"); P("w_crate_wood", 8, 3, name="Seed trays", desc="Stacked, washed, and waiting for March."); P("w_crate_wood", 8, 4, name="Seed trays"); P("shelf", 8, 10, 1, name="Boots", desc="Eleven pairs, by size. The smallest stand in the largest."); P("sink", 6, 13, name="Wash-stand", desc="Rain water. It runs on into the seed beds.")
S = house("gw_cab_c_s", 88, 42, "gw_guests", "The guest house", [say("A house for people who aren't allowed upstairs yet. It is very clean. There are four beds, and on each of them lies a leaf.")]); P, C = S["P"], S["C"]
for a in (1, 3, 5, 7): P("bed", a, 1, name="Guest bed", desc="A leaf on the pillow.", id="gw_guest_bed%d" % a)
P("table_round", 10, 4); P("chair", 9, 4, solid=False); P("stove", 12, 1); P("chair", 11, 4, 1, solid=False); P("shelf", 10, 1, name="Guest book", desc="Names, dates, and one column: PLANTED. Most have put a tree. A few have put a question mark. One column is filled in by somebody else's hand.", id="gw_guestbook", use=["set_flag('gw_guestbook')"])
S = house("gw_cab_b_s", 94, 96, "gw_bees", "Pirmin's", [say("Everything here sticks.")]); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("table_round", 6, 4); P("chair", 5, 4, solid=False); P("f_workbench", 1, 4, name="Honey press", desc="Everything on it has stuck to everything else."); P("footlocker", 1, 2, name="Chest", desc="Gloves, a veil, and eleven left socks."); P("w_crate_bottles", 7, 1, name="Jars", desc="Empty, boiled, upside down."); C("f_pantry_blue", 8, 1, items=[["gw_honey", 2]], name="Honey", desc="Lime, fir, clover, and one jar with a skull on it. \"Rhododendron\", it says underneath. \"Ask first.\"", use=THEFT); P("stove", 4, 1)

# ---------------------------------------------------------------- what grows
SEED = dict(name="Seed bed", desc="A label on a stick at the end of every row: what it is, from where, and who it is in memory of.")
for k, (x, y) in enumerate(((93, 56), (97, 56), (101, 56), (105, 56), (109, 56), (113, 56), (93, 60), (97, 60), (101, 60), (105, 60), (109, 60), (113, 60), (97, 63), (105, 63), (109, 63))): m.prop("gw_bed_%s_x" % "ab"[(k * 5 + k // 6) % 2], x, y, **SEED)
for k, (x, y) in enumerate(((59, 55), (63, 55), (59, 59), (63, 59), (67, 59))): m.prop("gw_bed_%s_x" % "ba"[k % 2], x, y, name="Old bed", desc="Weeded. Nothing has been sown here since the grey year. It has been weeded for thirty-four years.")
m.prop("gw_bed_b_x", 69, 55, id="gw_row", name="A row of something green", dialogue="gw_row", desc="One bed, and one row in it. The soil has been sieved through somebody's fingers.")
for k, (x, y) in enumerate(((60, 99), (64, 99), (60, 104), (64, 104), (60, 109))): m.prop("gw_bed_%s_y" % "ab"[k % 2], x, y, **SEED)
for x, y in ((106, 88), (109, 89), (112, 88), (107, 92), (110, 93), (113, 92), (106, 96), (110, 97)): m.prop("gw_hive", x, y, name="Hive", desc="A hollow log with a roof of bark and a stone on the roof. They come and go past your ear. They have been told about you.")
m.meta["lakes"] = [{"id": "wald_reed_pond", "x": 62, "y": 76, "look": "pond"}, {"id": "wald_coyote_spring_r", "x": 124, "y": 52, "look": "pond"}]
LK = json.load(open(os.path.join(maplib.ROOT, "assets/lakes/manifest.json")))
for l in m.meta["lakes"]:
    a, b = LK[l["id"]]["size"]; ox, oy = l["x"] - a // 2, l["y"] - b // 2
    for j, row in enumerate(LK[l["id"]]["grid"]):
        for i, ch in enumerate(row):
            if ch != ".": m.keep.add((ox + i, oy + j))
            if ch in "~#H": m.block(ox + i, oy + j, 1, 1, 1 if ch == "H" else 2)
# the forest outside, the undergrowth in the belt, and a few trees between the firs
TREES = ["tree_spruce_black", "tree_spruce_black", "tree_spruce", "tree_spruce", "tree_fir_young", "tree_fir_young_b", "tree_pine_green", "tree_beech", "tree_oak", "tree_snag"]
UNDER = ["bush_fern", "bush_fern", "g_fern", "g_fern", "bush_hazel", "bush_bramble", "w_mushrooms", "w_stump_fungus", "log_fallen", "log_fallen_b", "rk_wald_e", "rk_wald_f"]
for r, n in (((0, 0, W, 23), 170), ((0, 23, 25, 110), 110), ((143, 23, 45, 110), 170), ((0, 133, W, 43), 300)): m.scatter(TREES, n, rect=r, floors=["forest_floor", "moss", "leaf_litter", "grass_lush"]); m.scatter(UNDER, int(n * .55), rect=r, floors=["forest_floor", "moss", "leaf_litter", "grass_lush"])
for r in ((28, 26, 112, 10), (28, 120, 112, 10), (28, 36, 10, 84), (130, 36, 10, 84)): m.scatter(["bush_fern", "g_fern", "w_mushrooms", "bush_hazel", "g_sapling_green", "w_stump_fungus", "tree_fir_young"], 26, rect=r, floors=["moss", "forest_floor", "leaf_litter"])
m.scatter(["tree_beech", "tree_birch_green", "tree_fir_young", "tree_oak", "tree_apple_red", "tree_apple"], 26, rect=(41, 39, 86, 78), floors=["grass_lush", "meadow", "moss"]); m.scatter(["bush_fern", "g_fern", "bush_hazel", "g_bush_berry_green", "w_mushrooms", "g_bush_round_green", "rk_wald_e", "g_sapling_green"], 70, rect=(41, 39, 86, 78), floors=["grass_lush", "meadow", "moss", "leaf_litter"])
for p in [p for p in m.props if str(p.get("prop", "")).startswith("tree_") and 90 <= p["x"] <= 99 and 86 <= p["y"] <= 95]: m.props.remove(p)      # nothing grows between the path and Kuno's stall

# ---------------------------------------------------------------- outside: Blasius, the charcoal burner, the pits
m.prop("tent", 150, 133, name="Blasius's shelter", desc="Bark on poles, a bed of ferns, and a very good view of everybody who doesn't know where they are going."); m.prop("gw_lamp", 144, 142, name="Foxfire lamp", light=dict(GLOW)); m.prop("bench", 149, 142, name="Blasius's bench", solid=False, desc="Worn on the one side. On the other side it is as good as new: nobody sits down next to him for long.")
m.prop("sign_post", 154, 138, name="Signpost", desc="Five arms, all blank. On the post, small: YOU ARE HERE.")
m.prop("gw_kiln", 161, 60, id="gw_kiln", fire=dict(z=1.0, size=1.25, flame=False, sparks=False, dense=3.0), name="Charcoal clamp", dialogue="gw_kiln", desc="Forty metres of beech, stacked on end, under sods and earth. It breathes. A thin blue smoke comes out at the top, and if it's the wrong blue, nine days have been for nothing."); m._add(dict(x=163, y=62, solid=False, light=dict(color="#ff8a3c", r=5, e=.8, flicker=.25, z=1.6, always=True)))
S = house("gw_cab_b_e", 170, 56, "gw_burner", "Landolin's hut", [say("One bed. It has not been slept in for nine days. He has stopped looking at it.")], lit={}); P, C = S["P"], S["C"]
P("bed", 1, 1, **BED); P("stove", 5, 1); P("table", 5, 7); P("chair", 4, 7, solid=False); P("f_wardrobe", 1, 4, 1, name="Wardrobe", desc="One half is empty. He has not moved his things over."); C("footlocker", 3, 1, loot="toolbox", name="Chest", desc="Shirts, all of them black.", use=THEFT)
for a, b in ((158, 68), (160, 70), (166, 70)): m.prop("log_fallen", a, b, name="Beech", desc="Next month's.")
m.prop("sack_pile", 168, 67, name="Charcoal", desc="Forty sacks. The Roots take ten, for letting him."); m.prop("bench", 166, 58, name="His seat", desc="One leg has been sawn off short. If he falls asleep, it tips.", solid=False, id="gw_seat"); m.prop("barrel", 167, 62, name="Water"); m.prop("barrel", 167, 63, name="Water"); m.prop("handcart", 174, 70)
for k, (x, y) in enumerate(((19, 133), (15, 126), (14, 118))): m.prop("overgrowth_leaves", x, y, flat=True, solid=False, name="Leaves", desc="A great many leaves for one place." if k else "Leaves."); m.trigger("gw_pit%d" % k, x - 1, y - 1, 3, 3, ["only(attr('PER') >= 7, \"say('You put your foot down, and take it back. Under the leaves there is nothing at all.', 'info')\", \"hurt(%d)\")" % (9 + 3 * k), "only(attr('PER') < 7, \"say('The ground gives way like a lid. Stakes, and somebody else\\\\'s boot.', 'bad')\")"], once=True)
m.prop("corpse_bag", 17, 110, name="Somebody in a leather coat", desc="They got past all three pits. Then they sat down against a tree to be pleased about it.", container={"items": [["coin", [20, 45]], ["ammo_rifle", 6], ["bandage", 2]]}, solid=False)
# the three who went in
m.prop("corpse_bag", 133, 31, id="gw_survey1", name="A surveyor", solid=False, container={"items": [["gw_map_a", 1], ["coin", [12, 24]], ["canned_food", 1]]}, desc="A man with a field book on his knees. He has drawn the same corner eleven times. The last one is right.", use=["set_flag('gw_found1')", "only(quest('gw_three') == 10 and flag('gw_found2') and flag('gw_found3'), \"quest_set('gw_three', 20)\")"])
m.prop("w_flightcase", 135, 30, name="Instrument case", desc="A theodolite, wrapped in a shirt. DIRECTORATE OF WORKS, and a number.", container={"loot": "toolbox"})
m.prop("corpse_bag", 31, 33, id="gw_survey3", name="A surveyor", solid=False, container={"items": [["gw_map_c", 1], ["flashlight", 1], ["ammo_9mm", 9]]}, desc="A woman. She tried to burn a way out. The matches lie in a row beside her, all eighteen, and not a leaf is singed.", use=["set_flag('gw_found3')", "only(quest('gw_three') == 10 and flag('gw_found1') and flag('gw_found2'), \"quest_set('gw_three', 20)\")"])
m.prop("sw_nest", 86, 29, flat=True, solid=False, name="A bed of moss", desc="Eight scratches on a stone beside it. And then a ninth, that has been crossed out, because he wasn't sure.")

# ---------------------------------------------------------------- people
def who(tpl, x, y, **kw): m.actor("gw_" + tpl, x, y, id="gw_" + tpl, **kw)
DAYS = {}
def day(id, *rows): DAYS["gw_" + id] = [list(r) for r in rows]
who("blasius", 148, 140, face=0); day("blasius", [5, "stand", 148, 140, 0], [8, "seat", 149, 142], [10, "stand", 148, 140, 0], [17, "seat", 149, 142], [19, "stand", 148, 140, 0])
who("maren", 100, 66); day("maren", [5.5, "work", 100, 65], [9, "stand", 89, 80, 6], [10.5, "work", 104, 62], [12, "stroll", 86, 82], [13.5, "work", 96, 65], [17, "stand", 57, 101, 4], [21, "sleep", 47, 94])
who("notburga", 68, 53); day("notburga", [5, "stroll", 69, 53], [6.5, "stand", 69, 57, 6], [9, "seat", 76, 87], [12, "stand", 68, 53, 2], [17, "stand", 69, 57, 6], [20, "sleep", 59, 42])
who("kuno", *KUNO["sell"][:2], face=2); day("kuno", [7, "sell", *KUNO["sell"]], [19, "stand", 91, 46, 2], [22, "sleep", 89, 43])
who("pirmin", 108, 90); day("pirmin", [6, "work", 108, 90], [10, "work", 111, 95], [13, "stand", 99, 105, 2], [14, "work", 105, 90], [18, "stroll", 102, 90], [21, "sleep", 95, 97])
who("gard1", 62, 102); day("gard1", [6, "work", 62, 102], [12, "stroll", 84, 84], [13.5, "work", 62, 107], [18, "stroll", 58, 96], [21, "sleep", 49, 94])
who("gard2", 104, 59); day("gard2", [6, "work", 104, 59], [12, "stroll", 82, 82], [13.5, "work", 112, 59], [18, "stroll", 66, 90], [21.3, "sleep", 51, 94])
who("gard3", 96, 59); day("gard3", [6, "work", 96, 59], [11, "work", 108, 66], [12.5, "seat", 90, 81], [14, "work", 98, 59], [18, "stroll", 80, 88], [21.6, "sleep", 47, 104])
who("gard4", 66, 106); day("gard4", [6, "work", 66, 102], [12, "stroll", 80, 84], [14, "work", 62, 112], [18, "stroll", 58, 98], [21.2, "sleep", 49, 104])
who("watch1", 124, 86); day("watch1", [5, "guard", [[124, 86], [113, 88], [124, 84]]], [20, "sleep", 93, 43]); who("watch2", 72, 114); day("watch2", [5, "guard", [[72, 114], [64, 113], [74, 108]]], [20, "sleep", 95, 43]); who("watch3", 42, 92); day("watch3", [5, "sleep", 51, 104], [19, "guard", [[88, 84], [100, 82], [80, 92], [66, 88]]])
who("landolin", 166, 60); DAYS["gw_landolin"] = {"quest('gw_burner') == 10": [[0, "sleep", 171, 57]], "quest('gw_burner') < 100": [[0, "work", 167, 60], [6, "stroll", 166, 62, 2], [8, "work", 167, 60]], "": [[7, "stroll", 166, 62, 3], [10, "work", 167, 60], [18, "seat", 166, 58], [21, "sleep", 171, 57]]}
who("hedda", 66, 53, face=2, **{"if": "flag('gw_hedda_gone')"}); day("hedda", [3, "work", 65, 44, 6], [9, "stand", 66, 54, 2], [12, "stroll", 84, 84], [14, "stand", 66, 54, 2], [18, "seat", 76, 87], [20, "sleep", 61, 42])
who("jonas", 85, 31, **{"if": "not flag('gw_jonas_out')"}); None
m.prop("tree_fir_young", 99, 90, id="gw_veit_fir", name="A young fir", desc="Somebody has hung a cap on it. At night the cap is taken in, and in the morning it is hung up again.", **{"if": "flag('gw_veit_planted')"})

for x, y in ((18, 90), (21, 93), (16, 95)): m.actor("gw_wolf", x, y)

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 176, 140); m.spawn("from_world", 182, 140); m.exit(W - 1, 138, 1, 5, "world", name="East, out of the forest"); m.spawn("from_fir", 84, 76); m.spawn("lift", 97, 74)
m.spawns.update({"way0": [87, 134], "inside": [86, 90]})
for i, (k, h, e) in enumerate((("gw_gard1", 12, 13.5), ("gw_gard2", 12, 13.5), ("gw_gard4", 12, 14), ("gw_maren", 12, 13.5), ("gw_hedda", 12, 14))):      # round noon somebody always looks at what Kuno has brought
    DAYS[k] = [[r[0], "browse", KUNO["front"][i % 3:] + KUNO["front"][:i % 3]] if r[0] == h else r for r in DAYS[k]]
maplib.daily("gruenwehr", DAYS)
m.apart = ["inside", "pa", "pb", "pc", "pd", "pe", "pf"]; m.spawns.update({"pa": [90, 126], "pb": [134, 90], "pc": [134, 50], "pd": [88, 33], "pe": [32, 50], "pf": [32, 90]})      # what the hedge keeps apart on any one day
m.validate(); m.save()
if "--ascii" in sys.argv:
    b = m.blocked()
    for y in range(H): print("".join("#" if b[y][x] else "." for x in range(W)))
