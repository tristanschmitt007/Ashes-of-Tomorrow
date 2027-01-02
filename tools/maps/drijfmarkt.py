"""Drijfmarkt: a market of houseboats in the Sunken Lowlands that ties up somewhere else every six days (scripts/systems/drift.gd).
Run: ~/tools/venv/bin/python tools/maps/drijfmarkt.py [--ascii]      -> data/maps/drijfmarkt.json (needs data/kit.json, tools/kit.py)
Layout (tiles; +x = screen right-down, +y = screen left-down). Land only along the back edge, the rest is water:
  the dyke with its road y 5-9, reed banks to about y 24
  the gangway x 148-151, y 20-71, down to the Ring: streets round a basin, x 120-179, y 72-123, its wide side (the market) y 116-123
  in the basin the weigh house on its own pontoon, x 142-157, y 88-103, with a bridge north and one south
  Long Street West x 40-119 and Long Street East x 180-239, y 96-99; Fish Street x 148-151, y 124-203, with the fish quay at its end, y 204-215
  Last Street y 164-167, x 64-147 to the west (No. 117 is the gap in it) and x 152-235 to the east
Everything one walks on is a pontoon (boards(), 4 x 4 m) or a boat (boat()); the deck of everything is as high as the land, the water 0.76 m lower.
The three moorings differ in what stands in the water north-west of the Ring: props with "if": "drift_at() == n"."""
import sys, os, random, math, json
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map, KIT
for f in ("swamp_mud", "grass_lush", "moss", "forest_floor"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)
W, H = 256, 236; STILL = .90; MAP = "drijfmarkt"
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map(MAP, "Drijfmarkt", W, H, floor="swamp_mud", music="settlement", amb="wind", region="sunken_lowlands", biome="swamp",
        weather=["fog", "overcast", "clear", "rain", "overcast", "clear"], spawn_face=2, border_force={"n": "trees"}, on_enter=["shells()"],
        first_enter=["show_text('Drijfmarkt', 'From the dyke it looks like a town that has been set down on the water by somebody who meant to come back for it.\\n\\nThen the wind turns and the whole of it breathes: two hundred boats lift and settle, one after the other, and every rope takes its turn to complain. There is smoke, and somebody is laughing, and it smells of eel. In the middle stands a mast hung with lanterns from top to bottom, at noon as at night.\\n\\nA plank leads over. Somebody has painted on the first board: MIND THE GAP.')", "discover('drijfmarkt')"])
m.rng = random.Random(201117); R = m.rng
THEFT = ["add_num('dm_thefts', 1)", "karma_add(-1)", say("On a boat everything has its place. Somebody will notice before supper.", "dim")]
def light(x, y, c="#ffc888", r=6, e=.9, fl=.05, z=2.5, **kw): m.light(x, y, c, r, e, fl, z, **kw)

# ---------------------------------------------------------------- the bed: letters a (1.2 m below nothing) upwards, ~ = land
yy, xx = np.mgrid[0:H, 0:W] + .5
def field(step, seed):
    r = np.random.RandomState(seed).rand(H // step + 3, W // step + 3); y, x = yy / step, xx / step; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (r[i, j] * (1 - fx) + r[i, j + 1] * fx) * (1 - fy) + (r[i + 1, j] * (1 - fx) + r[i + 1, j + 1] * fx) * fy
shore = np.interp(xx[0], [0, 20, 44, 70, 96, 124, 140, 150, 160, 178, 205, 232, 256], [30, 22, 27, 19, 24, 17, 20, 23, 20, 18, 26, 19, 24])
D = yy - shore[None, :] + (field(11, 5) - .5) * 9 + (field(4, 6) - .5) * 2.4
bed = np.interp(D, [-3, 0, 2.5, 6, 12], [1.6, 1.05, .55, -.2, -1.2]); bed = np.where(D < -3, 9, bed)
isle = np.full((H, W), 99.)                                       # two reed islands, so that the water has an end to the south
for a, b, r in ((26, 150, 9), (18, 214, 12), (88, 222, 7), (214, 214, 10), (246, 128, 8), (20, 62, 7), (236, 52, 8), (120, 190, 5)): isle = np.minimum(isle, np.hypot((xx - a) / 1.25, yy - b) - r + (field(5, 9) - .5) * 6)
bed = np.maximum(bed, np.interp(isle, [-3, 0, 3], [.95, .5, -1.2]))
LAND = bed > 5
for y in range(H):
    for x in range(W):
        if LAND[y, x]: m.fl[y][x] = "grass_lush"
m.patches("moss", 26, 2, 5, rect=(0, 0, W, 30), only=["grass_lush"]); m.patches("grass_dry", 22, 1.5, 4, rect=(0, 0, W, 30), only=["grass_lush"]); m.patches("dirt", 18, 1, 2.5, rect=(0, 0, W, 30), only=["grass_lush"])
for y in range(5, 10):
    for x in range(W): m.fl[y][x] = "asphalt" if 6 <= y <= 8 or R.random() < .72 else "gravel"
for y in range(10, 30):
    for x in range(146, 154):
        if LAND[y, x] and (148 <= x <= 151 or R.random() < .45): m.fl[y][x] = "gravel"

# ---------------------------------------------------------------- pontoons
DECKS, PONTS, SIDES, STREET = [], [], [], set()
def boards(x, y, w, h, along="x", plain=False):
    """a street of 4 x 4 m pontoons: `along` = the way people walk on it"""
    for j in range(0, h, 4):
        for i in range(0, w, 4): PONTS.append([x + i, y + j, "%s_%s" % (R.choices("abc", (7, 1, 2))[0] if not plain else "a", along)])
    DECKS.append([x, y, w, h]); STREET.update((a, b) for a in range(x, x + w) for b in range(y, y + h)); m.keep.update((a, b) for a in range(x, x + w) for b in range(y, y + h))
boards(148, 20, 4, 52, "y"); boards(120, 72, 60, 4); boards(120, 76, 4, 40, "y"); boards(176, 76, 4, 40, "y"); boards(120, 116, 60, 8)
boards(142, 88, 16, 16); boards(148, 76, 4, 12, "y"); boards(148, 104, 4, 12, "y")
boards(40, 96, 80, 4); boards(180, 96, 60, 4); boards(148, 124, 4, 80, "y"); boards(144, 204, 12, 12)
boards(64, 164, 84, 4); boards(152, 164, 84, 4)
for x in range(0, W - 3, 4):                                      # near edges: every 4 m with water before them
    for y in range(3, H, 4):
        if all((x + i, y) in STREET and (x + i, y + 1) not in STREET for i in range(4)): SIDES.append([x, y, R.choice("aabc") + "_x"])
for y in range(0, H - 3, 4):
    for x in range(3, W, 4):
        if all((x, y + i) in STREET and (x + 1, y + i) not in STREET for i in range(4)): SIDES.append([x, y, R.choice("aabc") + "_y"])

# ---------------------------------------------------------------- boats
BOATS, TAKEN = {}, set()
def at(kid, x, y): return (lambda a, b: (x + a, y + b)) if "_s" in kid[:8] else (lambda a, b: (x + b, y - a - 1))      # a tile of the boat's own plan (bow +x, door +z) on the map
def boat(kid, x, y, id, name, lit=None, far=False, **kw):
    """a houseboat whose door looks at a street: of the s kinds the street begins at y + 5, of the e kinds at x + 5; `far` = out on the water, nobody gets there"""
    K = KIT[kid]; h = m.kit(kid, x, y, id, name, pave=None, inside=not far, lit=lit if lit is not None else {"from": 16.5 + R.random(), "to": 21.5 + 2.5 * R.random(), "morning": [5.2, 7.8]}, mirror=True, **kw)
    h["side"].update(low=True, mirror=True); h["gear"].update(lit=dict(h_lit(h)), mirror=.8); s = kid[7] == "s"
    for k in [k for k in ("side", "deck", "rail", "gear", "front", "hinten", "tisch") if k in h]:
        h[k]["name"] = name
        if "if" in kw: h[k]["if"] = kw["if"]
    if far: [m.props.remove(h[k]) for k in ("hinten", "front", "tisch") if k in h]
    else:
        for a, b, w in K["deck"]: DECKS.append([h["at"][0] + a, h["at"][1] + b, w, 1])
        if s: m.prop("dm_plank_x", x - 1, y + 4, flat=True, solid=False, name="Gangplank"); DECKS.append([x - 1, y + 4, 1, 1])
        else: m.prop("dm_plank_y", x + 4, y, flat=True, solid=False, name="Gangplank"); DECKS.append([x + 4, y, 1, 1])
    for a, b, w in K["deck"]: TAKEN.update((h["at"][0] + a + i, h["at"][1] + b) for i in range(-1, w + 1))
    BOATS[id] = dict(h, kid=kid, F=at(kid, x, y), x=x, y=y); return h
def h_lit(h): return m.zones[-1].get("lit") or next(z["lit"] for z in reversed(m.zones) if "lit" in z)
LATE = {"from": 16.5, "to": 1.5, "morning": [5, 8]}; ALWAYS = {}; DARK = {"from": 0, "to": 0}
# the Ring
boat("dm_way_s", 135, 67, "inn", "The Wayfarer", LATE); boat("dm_fin_s", 163, 67, "prins", "No. 7, Prins & Daughter"); boat("dm_way_e", 115, 86, "office", "No. 1, the Harbour Office", LATE); boat("dm_jun_e", 115, 108, "truus", "No. 4, Teeth and Bones")
boat("dm_jun_s", 133, 111, "jikke", "No. 2, the Juniper"); boat("dm_fin_s_grau", 165, 111, "waag", "No. 9, the Evenaar"); boat("dm_way_e_ocker", 171, 90, "ruud", "No. 12, Irons")
# Long Street, east and west
boat("dm_jun_s_ocker", 190, 91, "bartel", "No. 31, the Kleine Zorg"); boat("dm_way_s_grau", 209, 91, "geertje", "No. 34, the Zeven Broers"); boat("dm_fin_s", 229, 91, "marijn", "No. 38, the Morgen Beter")
boat("dm_fin_s_grau", 98, 91, "chapel", "No. 51, the Ark of Some", LATE); boat("dm_jun_s_oliv", 80, 91, "ada", "No. 53, the Stille Willem"); boat("dm_way_s_grau", 60, 91, "school", "No. 56, the School"); boat("dm_jun_s_ocker", 44, 91, "teun", "No. 60, the Diepgang", LATE)
# Fish Street
boat("dm_way_e", 143, 136, "klaas", "No. 71, Smoke"); boat("dm_jun_e_oliv", 143, 154, "floor", "No. 74, the Drie Gebroken Borden"); boat("dm_fin_e", 143, 180, "finch", "No. 80, the Red Finch", LATE); boat("dm_jun_e_ocker", 143, 197, "pier", "No. 83, the Laatste Cent")
# Last Street; between 116 and 118 there is nothing
boat("dm_fin_s", 128, 159, "n115", "No. 115, the Vrouwe Jansje"); boat("dm_jun_s_oliv", 110, 159, "n116", "No. 116, the Halve Maan"); boat("dm_way_s_grau", 74, 159, "n118", "No. 118, the Lange Adem", LATE, **{"if": "not flag('dm_wiet_gone')"})
boat("dm_way_s_grau", 163, 159, "n91", "No. 91, the Klein Geluk"); boat("dm_jun_s", 181, 159, "n94", "No. 94, the Tweede Kans"); boat("dm_fin_s_grau", 200, 159, "n97", "No. 97, the Oude Vrijster"); boat("dm_way_s_grau", 220, 159, "n99", "No. 99, the Meer Lucht")
# the ones out on the water, tied to each other
FAR = ["Nr. 120", "Nr. 128", "Nr. 131", "Nr. 136", "Nr. 140", "Nr. 144", "Nr. 147", "Nr. 152", "Nr. 155", "Nr. 161", "Nr. 163", "Nr. 166", "Nr. 170", "Nr. 174", "Nr. 181", "Nr. 188", "Nr. 192", "Nr. 195", "Nr. 199", "Nr. 200"]
for i, (kid, x, y) in enumerate((("dm_jun_s_ocker", 62, 122), ("dm_fin_s", 79, 126), ("dm_way_s_grau", 98, 124), ("dm_jun_s_oliv", 48, 136), ("dm_way_s", 66, 140) if False else ("dm_fin_s_grau", 68, 139), ("dm_jun_s", 92, 140) if False else ("dm_jun_s_ocker", 90, 139),
                                 ("dm_way_e_ocker", 206, 122), ("dm_jun_e", 218, 128), ("dm_fin_e_oliv", 232, 124), ("dm_way_e", 196, 136), ("dm_jun_e_oliv", 212, 144), ("dm_fin_s_grau", 60, 184), ("dm_jun_s_oliv", 80, 188), ("dm_way_s_grau", 100, 185), ("dm_jun_s_ocker", 176, 186), ("dm_fin_s", 195, 189), ("dm_way_s_grau", 184, 205), ("dm_jun_e_ocker", 212, 66), ("dm_fin_e_oliv", 226, 70), ("dm_way_e", 200, 62))):
    boat(kid, x, y, "far%d" % i, FAR[i].replace("Nr", "No"), far=True)
for b in BOATS.values(): b["cont"] = {}
COT = {"jun": (-2.46, -.63, .90), "fin": (-2.36, -.67, .86), "way": (-2.39, -1.66, .88)}        # where the bunk is in the boat (metres of its own plan) and how high its blanket lies
def own(p, id): return dict(p, **({"if": "not flag('dm_wiet_gone')"} if id == "n118" else {}))
def bunk(id, loot=None, items=None, desc="A bunk with a blanket in stripes. Under it there's room for one box, and for whatever one would rather not look at.", use=None, **kw):
    """the bunk in the cabin: somebody sleeps in it ("cot", ext/daily.gd), and there is a box underneath"""
    b = BOATS[id]; kid = b["kid"][3:6]; x, y, z = COT[kid]; s = b["kid"][7] == "s"; t = b["F"](-2, -2 if kid == "way" else -1)
    p = dict(id="dm_%s_bunk" % id, x=t[0], y=t[1], size=[1, 1], solid=True, name="Bunk", desc=desc, cot=[b["x"] + x, b["y"] + y, z, 0] if s else [b["x"] + y, b["y"] - x, z, 6])
    if loot or items: p["container"] = {"items": items} if items else {"loot": loot}; p["use"] = use if use is not None else THEFT
    p.update(kw); b["bunk"] = t; return m._add(own(p, id))
for id, b in BOATS.items():                                       # the lamp on the table: it burns all night, turned down
    if not id.startswith("far"): t = b["F"](*{"jun": (1, 1), "fin": (2, 1), "way": (2, 0)}[b["kid"][3:6]]); light(*t, "#ffb870", 4.5, .85, .06, 1.35, **({"if": "not flag('dm_wiet_gone')"} if id == "n118" else {}))      # def cabin_lamp
SPOT = {"jun": {"locker": (-5, 1), "table": (1, 0), "stove": (1, -1)}, "fin": {"locker": (-5, 1), "table": (2, 0), "stove": (2, -1)}, "way": {"locker": (-6, 1), "table": (2, 0), "stove": (3, -2)}}
def locker(id, spot, name, items=None, loot="dm_boat", desc="", use=None, **kw):
    """something in a cabin that can be opened or looked at: the furniture itself is part of the boat's picture"""
    b = BOATS[id]; t = b["F"](*SPOT[b["kid"][3:6]][spot]); p = dict(id="dm_%s_%s" % (id, spot), x=t[0], y=t[1], size=[1, 1], solid=True, name=name, desc=desc)
    if items or loot: p["container"] = {"items": items} if items else {"loot": loot}; p["use"] = use if use is not None else THEFT
    elif use: p["use"] = use
    p.update(kw); return m._add(own(p, id))

# ---------------------------------------------------------------- the streets' own things
m.prop("dm_arch_new", 147, 26, id="dm_arch_new", solid=False, name="Drijfmarkt", desc="Two hundred and one. The line has been painted by several people, in the dark, and not all of them were painters.", **{"if": "flag('dm_arch_new')"}); m.prop("dm_arch", 147, 26, id="dm_arch", solid=False, name="Drijfmarkt", **{"if": "not flag('dm_arch_new')"}, desc="Two hundred boats, it says. Mind the gap. The second line is in fresher paint than the first."); [m.props.append(dict(id="dm_arch_p%d" % i, x=x, y=26, size=[1, 1], solid=True, name="Post")) for i, x in ((0, 147), (1, 152))]; light(147, 27); light(152, 27)
for i in range(3): m.prop("dm_board_%d" % i, 153, 17, id="dm_board_%d" % i, solid=False, when="drift_at() == %d" % i)
m._add(dict(id="dm_board", x=153, y=17, size=[3, 1], solid=True, name="Board", dialogue="dm_board", desc="A black board with three names on it, and a red peg beside one of them."))
WA = m.prop("dm_waag", 145, 90, id="dm_waag", name="De Waag", lit={}, mirror=True, desc="The weigh house. An iron beam as long as a boat's keel, two pans of boiler plate, and a row of brass weights that shine as if somebody kissed them every night."); light(147, 99, r=8, z=2.9); light(153, 99, r=8, z=2.9); light(149, 94, r=5, e=.6, z=6.6)
MA = m.prop("dm_mast", 158, 119, id="dm_mast", name="The Count", lit={}, mirror=.7, desc="A ship's mast with sixty-seven lanterns on it, one for every three boats. It is the first thing of the town one sees from the dyke, and the last. They are lit at dusk by an old woman with a pole, and she says the numbers out loud.")
for z, e in ((2.6, .9), (5.0, .8), (7.0, .6)): light(159, 120, "#ffbe78", 11, e, .04, z)
STALLS = {}                                                       # who sells what: the goods, where, the canvas
for n, g, x, c, nm, tx in (("aagje", "veg", 124, "green", "Garden stall", "Cabbages, turnips, beetroot, and carrots that are all exactly nine centimetres long."), ("geertje", "eel", 137, "blue", "Eel stall", "Eels, smoked and in the barrel. The ones in the barrel are still discussing it."),
                           ("joop", "fish", 141, "blue", "Fish stall", "Perch, bream and roach, side by side and by size. NO EEL, it says on the board, and it is underlined."), ("neeltje", "cloth", 153, "red", "Wool stall", "Jerseys, folded so that one sees the pattern. There's a boat's name on every pile."),
                           ("kees", "junk", 169, "rust", "Stall of drowned things", "Taps, clocks, a doorbell, half a telephone. Everything is dry, and everything has a tide mark."), ("hanne", "bread", 173, "red", "Bread stall", "Loaves, rolls, and a cloth to keep the gulls off. The gulls know the cloth.")):
    STALLS[n] = m.stall(g, x, 116, c, name=nm, desc=tx)
FRONTS = [q for n in ("aagje", "geertje", "joop", "neeltje", "kees", "hanne") for q in STALLS[n]["front"][::2]]
def selling(h, n): return [h, "sell", *STALLS[n]["sell"]]
def looking(h, k=0): return [h, "browse", FRONTS[k:] + FRONTS[:k]]
def lamp(x, y, c="#ffc27a"): m.prop("dm_lamp", x, y, name="Lamp", lit={}, light={"color": c, "r": 7, "e": .95, "flicker": .05, "z": 2.5}, mirror=True)
for x, y in ((147, 32), (152, 44), (147, 56)): pass
for x, y in ((151, 34), (148, 48), (151, 62), (121, 75), (145, 75), (173, 75), (120, 95), (179, 84), (179, 104), (120, 104), (142, 103), (157, 103), (142, 88), (157, 88), (184, 99), (198, 99), (218, 99), (236, 99), (110, 99), (88, 99), (70, 99), (52, 99), (151, 128), (151, 146), (148, 162), (151, 172), (151, 190), (155, 205), (144, 205), (144, 213), (137, 167), (118, 167), (84, 167), (66, 167), (154, 167), (172, 167), (190, 167), (210, 167), (232, 167)): lamp(x, y)
def bulbs(x, y, along): m.prop("dm_bulbs_" + along, x, y, solid=False, name="String of bulbs", lit={}, mirror=True); cx, cy = (x + 4, y) if along == "x" else (x, y + 4); light(cx, cy, r=6, e=.75, fl=.02, z=2.5)
for x in (121, 129, 139, 161, 169): bulbs(x, 123, "x")
bulbs(179, 77, "y"); bulbs(179, 86, "y"); bulbs(179, 105, "y"); bulbs(151, 134, "y"); bulbs(151, 180, "y"); bulbs(186, 99, "x"); bulbs(224, 99, "x"); bulbs(98, 99, "x"); bulbs(58, 99, "x"); bulbs(121, 72, "x") if False else None
# ropes along the edges where no boat lies
def rope(x, y, along, k=None): m.prop("dm_rope_%s_%s" % (k or R.choice("aaabc"), along), x, y, solid=False, name="Rope", mirror=True)
def moor(x, y, along): m.prop("dm_moor_" + along, x, y, name="Mooring posts", desc="Two posts and a hawser in eights, black with tar. They check it every night. They cut it with an axe when they have to.")
for x in (44, 48, 64, 76, 80, 92, 112): rope(x, 99, "x")
for x in (180, 202, 206, 212, 230): rope(x, 99, "x")
for y in (28, 36, 40, 52, 56, 64): rope(151, y, "y"); rope(148, y, "y") if y % 8 else None
for y in (124, 142, 150, 156, 172, 176, 194): rope(151, y, "y")
for x in (68, 72, 88, 104, 108, 122, 126, 140, 156, 160, 176, 182, 196, 200, 214, 224): rope(x, 167, "x")
for x in (124, 130, 162, 168): rope(x, 75, "x")
for y in (80, 84, 104, 108): rope(120 + 3, y, "y")
for x, y, a in ((126, 75, "x"), (171, 75, "x"), (118, 97, "y"), (200, 99, "x"), (74, 99, "x"), (151, 170, "y"), (151, 154, "y"), (100, 167, "x"), (128, 167, "x"), (206, 167, "x"), (168, 167, "x"), (154, 215, "x")): moor(x, y, a) if (x, y) in STREET else None
# No. 117
CUT = m.prop("dm_cut", 91, 164, id="dm_cut", name="Mooring posts, No. 117", text="The number is still on the post: 117. The hawser is wound round it in eights as everywhere else. Then it goes over the edge, for the length of an arm, and ends. Not frayed. Cut, in one blow, by somebody who was good with an axe.", use=["set_flag('dm_saw_cut')", "only(quest('dm_lantern') == 10, \"quest_set('dm_lantern', 20)\")"])
lamp(95, 164)
# work
m.prop("dm_smoker", 152, 140, id="dm_smoker", name="Eel smoker", lit={}, fire={"z": 2.9, "size": .01, "flame": 0, "sparks": 0, "smoke": 1.0, "dense": True}) if False else None
SM = m.prop("dm_smoker", 146, 209, id="dm_smoker", name="Eel smoker", lit={}, mirror=True); light(147, 211, "#ff9a4a", 4, .8, .25, .6)
for x, y, a in ((144, 214, "x"), (149, 214, "x")): m.prop("dm_fykes_" + a, x, y, name="Fykes", desc="Long nets with hoops in them, each smaller than the last. An eel never looks back.", mirror=True)
m.prop("dm_fykes_y", 155, 207, name="Fykes", mirror=True); m.prop("dm_rain", 165, 119, name="Rain sail", desc="What falls into it is what they drink. There is a saying about people who wash under it."); m.prop("dm_rain", 143, 100, name="Rain sail")
m.prop("wh_pots", 153, 205, name="Eel pots"); m.prop("wh_rack", 145, 205, name="Drying rack")
# on the water beside the streets
def water(n, x, y, **kw): m.prop(n, x, y, solid=False, name=kw.pop("name", "Boat"), mirror=0, **kw)
for n, x, y in (("dm_garden_a_x", 126, 125), ("dm_garden_b_x", 133, 126), ("dm_garden_a_x", 165, 126), ("dm_garden_b_x", 102, 102), ("dm_garden_a_x", 82, 102), ("dm_garden_b_x", 206, 102), ("dm_garden_a_x", 214, 103), ("dm_garden_a_y", 182, 78), ("dm_garden_b_y", 182, 86), ("dm_garden_a_y", 154, 130), ("dm_garden_b_y", 155, 138), ("dm_garden_a_x", 104, 170), ("dm_garden_b_x", 112, 171), ("dm_garden_a_x", 194, 171), ("dm_garden_b_x", 178, 171)): water(n, x, y, name="Garden raft")
for n, x, y in (("dm_row_a_x", 140, 125), ("dm_row_c_x", 172, 125), ("dm_row_b_y", 181, 107), ("dm_row_a_y", 181, 112), ("dm_row_c_y", 153, 148), ("dm_row_b_y", 153, 176), ("dm_row_a_y", 153, 186), ("dm_row_c_y", 157, 206), ("dm_row_a_y", 157, 211), ("dm_row_b_x", 145, 217), ("dm_row_a_x", 151, 218), ("dm_row_b_x", 66, 101), ("dm_row_a_x", 48, 101), ("dm_row_c_x", 190, 101), ("dm_row_a_x", 232, 101), ("dm_row_b_x", 70, 169), ("dm_row_a_x", 130, 169), ("dm_row_c_x", 218, 169), ("dm_row_a_y", 153, 38), ("dm_row_b_y", 145, 52), ("dm_row_a_x", 127, 84), ("dm_row_c_x", 160, 80), ("dm_row_b_y", 138, 92), ("dm_row_a_x", 161, 101)): water(n, x, y)
for i, (x, y) in enumerate(((118, 78), (118, 118), (182, 74), (182, 120), (39, 101), (39, 94), (241, 94), (241, 101), (142, 222), (158, 218), (62, 170), (62, 162), (238, 162), (238, 170), (108, 122), (114, 132), (190, 118), (52, 150), (110, 206), (172, 214), (222, 196), (144, 40), (156, 54), (130, 60), (176, 58))):
    lit = i % 3 == 0; m.prop("dm_pile_lit" if lit else "dm_pile", x, y, name="Mooring piles", solid=False, mirror=0, **({"lit": {}, "light": {"color": "#ffbe78", "r": 6, "e": .8, "flicker": .05, "z": 1.5}} if lit else {}))
# what stands in the water where they tie up
m.prop("dm_mill", 104, 50, id="dm_mill", name="The mill", solid=False, mirror=0, desc="A polder mill, in the water to its knees. It was built to keep this dry.", when="drift_at() == 0"); m.prop("dm_ribs_x", 90, 48, id="dm_ribs", name="The ribs", solid=False, mirror=0, desc="The frame of a greenhouse. Forty thousand tomatoes at a time, once; now it grows itself.", when="drift_at() == 1"); m.prop("dm_ribs_y", 196, 46, id="dm_ribs2", name="The ribs", solid=False, mirror=0, when="drift_at() == 1") ; m.prop("dm_steeple", 106, 52, id="dm_steeple", name="The steeple", solid=False, mirror=0, desc="The clock stopped at twenty past four. They leave at four. Everybody here will tell you that this is a coincidence.", when="drift_at() == 2")

TOLD_ = "(quest('dm_lantern') == 100 or quest('dm_lantern') == 105)"
# ---------------------------------------------------------------- what can be used: the scales, the knot, the line, the grey paint
m._add(dict(id="dm_brass", x=148, y=98, size=[3, 1], solid=True, name="The weights", dialogue="dm_brass", desc="Ten brass weights in a block of oak. They shine as if somebody kissed them every night."))
m.prop("dm_moor_y", 151, 70, id="dm_king", name="The big knot", dialogue="dm_king", mirror=True, desc="A hawser as thick as a thigh, in eights round two posts. All three streets hang on this one.")
m.prop("dm_rod", 153, 213, id="dm_rod", name="Bartel's line", dialogue="dm_night", mirror=True, desc="A line as thick as a finger goes down between two boards. There's a cowbell tied to it.")
m._add(dict(id="dm_paint", x=BOATS["n118"]["F"](-4, 2)[0], y=BOATS["n118"]["F"](-4, 2)[1], size=[2, 1], solid=True, name="No. 118, the Lange Adem", dialogue="dm_paint", desc="Grey paint, thick, and put on by somebody who was in a hurry.", **{"if": "not flag('dm_wiet_gone')"}))
m._add(dict(id="dm_118_off", x=BOATS["n118"]["x"] - 1, y=BOATS["n118"]["y"] + 4, size=[1, 1], solid=True, name="Water", **{"if": "flag('dm_wiet_gone')"}))
m.prop("dm_lamp", 92, 166, id="dm_lamp_117", name="A lamp", lit={}, light={"color": "#ffc27a", "r": 8, "e": 1.0, "flicker": .05, "z": 2.5}, mirror=True, desc="One for every three, and one over. She lights it herself.", **{"if": "flag('dm_arch_new')"})
for x, y, r in ((132, 122, 0), (147, 122, 0), (164, 122, 0), (154, 14, 1), (149, 207, 0), (148, 150, 1)): m.prop("bench", x, y, r=r, name="Bench", view=True)
m.prop("campfire", 157, 14, id="dm_lam_fire", name="A small fire"); m.keep.update((a, b) for a in range(152, 162) for b in range(11, 19))

# ---------------------------------------------------------------- the cabins
bunk("jikke", items=[["coin", [14, 26]], ["candle", 1]] if False else [["coin", [14, 26]], ["bread", 1]], desc="A bunk, very short. Under it there's a box of lantern glasses, each one wrapped in a sock."); locker("jikke", "table", "Table", items=None, loot=None, desc="A school exercise book. Every page has a date, and under it one number. For nine winters the number is two hundred. Since November it's two hundred and one, and after the first one there's an exclamation mark, and after that there aren't any more.")
bunk("inn", items=[["beer_dark", 2], ["coin", [10, 30]]]); locker("inn", "stove", "The soup", items=None, loot=None, desc="It's never gone out. Her mother's in there, in a manner of speaking.")
bunk("prins", loot="pool_valuables" if False else "dm_boat"); locker("prins", "locker", "Locked chest", loot=None, items=[["coin", [60, 110]], ["battery", 2]], desc="The second-best lock in the Lowlands. He sells the best one.")
bunk("office", items=[["coin", [20, 40]], ["ammo_rifle", 6]]); locker("office", "table", "The harbour book", items=None, loot=None, desc="As thick as a loaf. Length, draught, souls, what it owes. Between 116 and 119 two pages have been cut out, very neatly, with a ruler.")
bunk("truus"); locker("truus", "locker", "Medicine cupboard", items=[["bandage", 3], ["herbal_poultice", 1], ["dm_litre", 1]], loot=None, desc="Everything has a label. Some of the labels say: NOT THIS ONE.")
bunk("waag", items=None, loot=None, desc="Under the bunk there's a sack. It's heavy. When you push it with your foot, it sounds like a beach.", use=[say("Stones. All sorts, fist-sized and smaller, and every one of them has been washed.", "dim"), "set_flag('dm_saw_sack')"]); locker("waag", "table", "Table", items=None, loot=None, desc="Brick dust in a saucer, oil, eleven leathers, all of them golden.")
bunk("ruud", items=[["ammo_9mm", 8], ["coin", [12, 30]]]); locker("ruud", "table", "Work bench", loot="dm_stock_arms" if False else "dm_boat", desc="A harpoon, half finished. Beside it a wooden duck, entirely finished, with a name burnt into the bottom.")
bunk("bartel"); locker("bartel", "table", "Table", items=None, loot=None, desc="Hooks, sorted by size. After the biggest there's an empty place, and then eight more.")
bunk("geertje", loot="dm_boat"); locker("geertje", "table", "Table", items=[["dm_eel", 2]], loot=None)
bunk("marijn", loot="dm_boat"); bunk("chapel", items=None, loot=None, desc="A bunk as narrow as a pew. On the wall above it hangs a picture of a boat with a great many animals looking out of it, and a few people who aren't on it.", use=[]); locker("chapel", "table", "Font", items=None, loot=None, desc="Full of letters. All of them are to the same address.")
bunk("ada", loot="dm_boat"); bunk("school", loot=None, items=[["@pool_books", 1]] if False else [["bread", 1], ["coin", [3, 9]]], desc="A bunk with a slate on it. I WILL NOT JUMP OVER THE GAP, it says, forty times."); bunk("teun", items=None, loot=None, desc="He sleeps with his boots on. The blanket has given up.", use=[]); locker("teun", "locker", "Shelf", items=None, loot=None, desc="Mud, in jam jars, with labels. MILL. MILL. RIBS. CHURCH, GOOD. CHURCH, TIRED.")
bunk("klaas", items=[["dm_eel", 1], ["coin", [5, 15]]]); bunk("floor", loot="dm_boat"); bunk("finch", items=[["coin", [8, 20]], ["beer_dark", 1]]); bunk("pier", loot="dm_boat")
bunk("n115", loot=None, items=[["coin", [6, 14]], ["tea_nettle", 1]], desc="The bunk has been taken off the wall on the one side, and screwed on again on the other. You can still see the holes."); locker("n115", "locker", "Shelf", items=None, loot=None, desc="An iron, the heavy kind, polished. It stands in the middle of an otherwise empty shelf, like something in a museum."); bunk("n116", loot="dm_boat"); locker("n116", "table", "Table", items=None, loot=None, desc="Two plates, and a third, a small one with a duck on it, that nobody's put away.")
bunk("n118", items=None, loot=None, desc="A bunk, and it's made. There are four more blankets folded up at the end of it, by size. The smallest is on top.", use=[]); locker("n118", "table", "Table", items=None, loot=None, desc="It's laid for five.")
for i in ("n91", "n94", "n97", "n99"): bunk(i, loot="dm_boat")
for i, t in (("marijn", "locker"), ("ada", "locker"), ("school", "locker"), ("floor", "locker"), ("pier", "locker"), ("n94", "locker"), ("n97", "locker")): locker(i, t, "Locker")
for x, y in ((123, 122), (160, 117), (179, 121), (150, 205), (155, 168) if False else (120, 79), (176, 92), (186, 96), (66, 96)): m.container("crate", x, y, loot="dm_rubbish", name="Crate", desc="Fish, once. Then nails. Now whatever was left over.") if (x, y) in STREET else print("crate not on a street", x, y)

# ---------------------------------------------------------------- people
def who(tpl, x, y, **kw): m.actor("dm_" + tpl, x, y, id="dm_" + tpl, **kw)
DAYS = {}
def day(id, *rows): DAYS["dm_" + id] = [list(r) for r in rows]
def P(id, a, b): return BOATS[id]["F"](a, b)
def abed(h, id): return [h, "sleep", *BOATS[id]["bunk"]]
def at_home(h, id, a=0, b=0): return [h, "stand", *P(id, a, b), 2 if BOATS[id]["kid"][7] == "s" else 0]
who("jikke", 157, 122, face=6); day("jikke", [5.5, "work", 157, 122, 6], [8, "stroll", 150, 121, 3], [11, "seat", 164, 122], [14, "stroll", 140, 121, 3], [17, "work", 157, 122, 6], [20, "stand", 155, 122, 6], [22.5, *abed(0, "jikke")[1:]])
who("wietske", 72, 165, face=2, **{"if": "not flag('dm_wiet_gone')"})
DAYS["dm_wietske"] = {"flag('dm_wiet_axe') and quest('dm_lantern') == 40": [abed(4, "n118"), [10, "work", 72, 165, 2], [21.5, "stand", 149, 74, 0]], TOLD_: [abed(0, "n118"), [7, "work", 72, 165, 2], [12, "stroll", 84, 165, 3], [15, "work", 86, 165, 0], [18.5, "stand", 92, 165, 2], [20, "seat", 164, 122], [22.5, *abed(0, "n118")[1:]]], "": [[1.5, *abed(0, "n118")[1:]], [8, "work", 72, 165, 2], [19, *at_home(0, "n118")[1:]], [23, "stand", 149, 74, 0]]}
who("alida", *P("office", 1, 0), face=0); day("alida", at_home(6, "office", 1), [12, "stroll", 124, 100, 4], [13.5, *at_home(0, "office", 1)[1:]], [18, "stroll", 150, 121, 5], [20, *at_home(0, "office", 1)[1:]], abed(23, "office"))
who("cornelis", 149, 100, face=6); day("cornelis", [6, "work", 149, 100, 6], [12, "stroll", 149, 101, 3], [13, "work", 149, 100, 6], [19, *at_home(0, "waag")[1:]], [21, "work", 149, 100, 6], [23.9, *abed(0, "waag")[1:]])
who("geertje", *STALLS["geertje"]["sell"][:2], face=2); day("geertje", selling(5, "geertje"), [18, *at_home(0, "geertje")[1:]], abed(21, "geertje"))
who("prins", *P("prins", 1, 0), face=2); day("prins", at_home(8, "prins", 1), [19, "stand", *P("inn", 0, 1), 6], [22, *abed(0, "prins")[1:]])
who("sanne", *P("prins", -1, 1), face=6); day("sanne", at_home(8, "prins", -1, 1), [15, "stroll", 168, 74, 4], [17, *at_home(0, "prins", -1, 1)[1:]], [21, "lie", *P("prins", -3, 1), 0])
who("bartel", 193, 97, face=4); day("bartel", [5, *abed(0, "bartel")[1:]], [12, "stand", 193, 97, 4], [14, "stroll", 196, 97, 4], [16, "stand", 193, 97, 4], [19.5, "seat", 149, 207], [21, "stand", 152, 211, 2])
who("teun", *P("teun", 0, 0), face=2); day("teun", at_home(6, "teun"), [13, "stroll", 48, 97, 3], [15, *at_home(0, "teun")[1:]], abed(21, "teun"))
who("truus", *P("truus", 0, 0), face=0); day("truus", at_home(6.5, "truus"), [13, "stroll", 124, 110, 4], [14.5, *at_home(0, "truus")[1:]], abed(22, "truus"))
who("klaas", 148, 211, face=6); day("klaas", [6, "work", 148, 211, 6], [12, "seat", 149, 207], [13, "work", 148, 211, 6], [20, *at_home(0, "klaas")[1:]], abed(22, "klaas"))
who("marijke", *P("inn", 1, 0), face=2); day("marijke", at_home(6, "inn", 1), [14, "stroll", 134, 74, 3], [15, *at_home(0, "inn", 1)[1:]], [23.9, *abed(0, "inn")[1:]])
who("ruud", *P("ruud", 1, 0), face=0); day("ruud", at_home(7, "ruud", 1), [22.5, *abed(0, "ruud")[1:]])
who("hendrik", *P("chapel", 0, 0), face=2); day("hendrik", at_home(6, "chapel"), [12, "stroll", 100, 97, 4], [14, *at_home(0, "chapel")[1:]], [17, "stand", 97, 97, 2], [19, *at_home(0, "chapel")[1:]], [22, *abed(0, "chapel")[1:]])
who("lieve", 161, 120, face=2); day("lieve", [2, *abed(0, "finch")[1:]], [10.5, "stand", 161, 120, 2], [14, "stroll", 150, 184, 4], [17, "stand", *P("inn", -1, 0), 2], [22, *at_home(0, "finch")[1:]])
for k, x in (("pim", 128), ("floor", 131)): who(k, x, 120, wander=3); day(k, [7, "stroll", x, 120, 4], [11, "stroll", 149, 140 + (x - 128), 5], [14, "stroll", x + 14, 121, 5], [17.5, "stroll", 150, 158 + (x - 128), 3], [20.5, "lie", *P("floor", -3 if k == "pim" else 0, 1), 6])
who("lambert", 155, 12, face=2); day("lambert", [6, "seat", 154, 14], [10, "stand", 150, 18, 2], [11, "seat", 154, 14], [19, "fire", 157, 14], [21.5, "sleep", 157, 14])
who("ada", 127, 165, face=4); day("ada", [6, "work", 127, 165, 4], [9, "stroll", 132, 165, 4], [11, "work", 127, 165, 4], [17, *at_home(0, "n115")[1:]], abed(21, "n115"))
who("evert", 106, 165, face=0); day("evert", [6, "stand", 106, 165, 0], [10, "stroll", 114, 165, 4], [13, "stand", 106, 165, 0], [18, *at_home(0, "n116")[1:]], [21.5, *abed(0, "n116")[1:]])
if True: DAYS["dm_evert"] = {TOLD_: [[6, "stand", 104, 165, 4], [9, "stand", 88, 165, 4], [12, "stroll", 108, 165, 4], [15, "stand", 88, 165, 4], [19, *at_home(0, "n116")[1:]], [21.5, *abed(0, "n116")[1:]]], "": DAYS["dm_evert"]}
who("watch1", 149, 60); day("watch1", [5, "guard", [[149, 60], [150, 72], [149, 40]]], [20, *abed(0, "n99")[1:]])
who("watch2", 150, 105); day("watch2", [5, *abed(0, "n97")[1:]], [13, "stroll", 200, 165, 5], [19, "guard", [[150, 73], [122, 73], [121, 100], [122, 121], [152, 121], [178, 122], [178, 76]]])
who("watch3", 150, 130); day("watch3", [5, *abed(0, "n94")[1:]], [13, "stroll", 190, 165, 5], [19, "guard", [[150, 126], [150, 165], [100, 165], [150, 166], [210, 165], [150, 200]]])
who("folk1", 152, 120, face=2); day("folk1", looking(7, 6), [18, "stroll", 220, 97, 4], abed(21, "marijn"))
who("folk2", 127, 119, face=2); day("folk2", looking(7), [18, "stroll", 84, 97, 5], abed(21.5, "ada"))
who("folk3", 168, 119, face=2); day("folk3", looking(8, 9), [18, "stroll", 62, 97, 5], [22, *abed(0, "school")[1:]])
who("folk4", 150, 145); day("folk4", [6, "stroll", 150, 148, 5], looking(12, 2), [18, *at_home(0, "floor")[1:]], abed(21, "floor"))
who("folk5", 150, 195); day("folk5", [6, "work", 146, 206, 6], [13, "stroll", 150, 190, 6], [19, "stand", *P("inn", -3, 1), 0], [23, *abed(0, "pier")[1:]])
who("folk6", 170, 165); day("folk6", [6, "stroll", 170, 165, 6], looking(12, 8), [18, *at_home(0, "n91")[1:]], abed(21, "n91"))
who("folk7", 185, 165); day("folk7", [7, "work", 186, 165, 6], [12, "stroll", 190, 165, 5], [15, "stroll", 205, 97, 6], [19.5, "seat", 147, 122], [21.5, *abed(0, "n94")[1:]])
who("folk8", 205, 97); day("folk8", [6, "stroll", 205, 97, 6], looking(12, 4), [16, "stroll", 200, 165, 6], [20, "seat", 132, 122], [22, *abed(0, "n97")[1:]])
for n, h, b, ev in (("aagje", 6.5, "marijn", (132, 97)), ("joop", 6, "pier", (150, 190)), ("neeltje", 8, "school", (70, 97)), ("kees", 9, "n91", (170, 165)), ("hanne", 7, "n99", (210, 165))):      # the other five stalls: a day behind the counter, an evening walk, a mattress on somebody's floor
    who(n, *STALLS[n]["sell"][:2], face=2); day(n, selling(h, n), [18 if n != "hanne" else 13, "stroll", *ev, 4], [21.5 if n != "hanne" else 18, "lie", *P(b, -3, 1), 0 if BOATS[b]["kid"][7] == "s" else 6])
maplib.daily(MAP, DAYS)
m.spawn("waag", 151, 102); m.spawn("mast", 155, 121); m.spawn("office", 123, 92)
# ---------------------------------------------------------------- reeds, lilies, the bank
TAKEN |= STREET
def wet(x, y): return 0 <= x < W and 0 <= y < H and not LAND[y, x]
def clear(x, y, n): return all((a, b) not in TAKEN and 0 <= a < W and 0 <= b < H for a in range(x - 1, x + n + 1) for b in range(y - 1, y + n + 1))
k = 0
for _ in range(5200):
    x, y = R.randrange(W), R.randrange(H); d = bed[y, x]
    if not (.05 < d < 1.45) or (x, y) in m.keep or not clear(x, y, 3): continue
    n = R.choices((("dm_reed_a", 3), ("dm_reed_b", 2), ("dm_reed_c", 1)), (4, 4, 2))[0]; m.prop(n[0], x, y, solid=False, name="Reed", mirror=0); TAKEN.update((x + a, y + b) for a in range(n[1] - 1) for b in range(n[1] - 1)); k += 1
for _ in range(900):
    x, y = R.randrange(W), R.randrange(H); d = bed[y, x]
    if not (-1.1 < d < .5) or not clear(x, y, 4): continue
    m.prop(R.choice(("dm_lily_a", "dm_lily_b")), x, y, flat=True, solid=False, low=True, name="Water lilies"); TAKEN.update((x + a, y + b) for a in range(3) for b in range(3))
print("reeds", k)
letter = lambda b: "~" if b > 5 else chr(97 + int(np.clip(round((b + 1.2) / .15), 0, 24)))
rows = ["".join(letter(bed[y, x]) for x in range(W)) for y in range(H)]
m.meta["tide"] = {"rows": rows, "decks": DECKS, "still": STILL}; m.meta["afloat"] = {"ponts": PONTS, "sides": SIDES, "lady": {"until": "flag('dm_lady_dead')", "path": [[133, 82], [165, 80], [170, 98], [160, 110], [146, 112], [134, 128], [124, 142], [136, 156], [140, 172], [134, 190], [140, 210], [156, 221], [166, 204], [160, 178], [170, 160], [188, 150], [190, 126], [200, 108], [190, 86], [166, 66], [140, 60], [118, 70], [106, 88], [112, 104], [128, 104]]}}
m.exit(0, 5, 1, 5, name="West, along the dyke"); m.exit(W - 1, 5, 1, 5, name="East, along the dyke")
m.spawn("default", 150, 74); m.spawn("from_world", 150, 12); m.spawn("moved", 150, 84)
for y in range(0, 5):
    for x in range(147, 153): m.fl[y][x] = "gravel"
m.validate(); m.save()
