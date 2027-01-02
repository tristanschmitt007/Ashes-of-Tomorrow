"""Wrackhafen: a harbour town of the Drowned Coast, built from beached ships between two giants, at the edge of a sea that goes away twice a day.
Run: ~/tools/venv/bin/python tools/maps/wrackhafen.py [--ascii]      -> data/maps/wrackhafen.json (needs data/kit.json, tools/kit.py)
Layout (tiles; +x = screen right-down, +y = screen left-down). The land is the back of the map, the sea its front:
  the Atlas, a freighter in two halves, along the back edge in the north (x 44-220, y 25-59); the road comes in between the halves (x 132-140)
  the Saint Elmo, a liner, along the back edge in the west (x 13-44, y 71-271); breakers' yard in front of her
  Hull Street y 86-91 from the yard to the dunes; Boardwalk x 134-140 from the gap over the plaza to the jetty; Net Lane y 118-122
  the jetty x 150-153, y 154-235, the boat stage x 196-243, y 122-125
  dunes, pines and the graveyard of the drowned x 222-289, y 0-92
  the flats: bed() has their height; what lies there, and when one can walk there, is scripts/world/ext/tide.gd with the key "tide"
Inside the Atlas and the Oriole: tools/maps/wrackhafen_in.py."""
import sys, os, random, math
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map, KIT
for f in ("sand_wet", "swamp_mud", "grass_lush", "moss", "salt_flat"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

W, H = 290, 280
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("wrackhafen", "Wrackhafen", W, H, floor="sand", music="settlement", amb="wind", region="drowned_coast", biome="coast",
        weather=["fog", "overcast", "clear", "rain", "overcast", "storm"], spawn_face=2, border_force={"w": "trees"}, on_enter=["shells()"],
        first_enter=["show_text('Wrackhafen', 'The road goes through a ship.\\n\\nShe was a freighter, two hundred metres long, and something broke her in the middle and left the halves lying a street apart. You walk in between them. On both sides the plates go up and up, and there are lamps burning in there, and somebody is hanging out washing from the third deck.\\n\\nBehind her lies the town. There is hardly a house in it that has not been to sea. They have been turned over, keel to the sky, and given doors.\\n\\nAnd behind the town, where you had expected the water, there is nothing at all. Wet sand, out to the edge of the world. Far off, very small, people are walking about on the bottom of the sea.')",
                     "discover('wrackhafen')"])
m.rng = random.Random(174528); R = m.rng
THEFT = ["add_num('wh_thefts', 1)", "karma_add(-1)", say("Found it is yours, the sign says. This had not been lost.", "dim")]
def light(x, y, c="#ffd09a", r=6, e=.9, fl=.05, z=2.2): m.light(x, y, c, r, e, fl, z)

# ---------------------------------------------------------------- the height of the bed
SHORE = [(290, 92), (250, 100), (215, 112), (190, 130), (165, 150), (140, 168), (110, 180), (85, 200), (60, 230), (44, 262), (40, 280)]
yy, xx = np.mgrid[0:H, 0:W] + .5
def dist_to(line):
    d = np.full((H, W), 1e9); t = np.zeros((H, W)); ln = [math.dist(a, b) for a, b in zip(line, line[1:])]; tot = sum(ln); run = 0
    for (x0, y0), (x1, y1), l in zip(line, line[1:], ln):
        u = np.clip(((xx - x0) * (x1 - x0) + (yy - y0) * (y1 - y0)) / l ** 2, 0, 1); q = np.hypot(xx - x0 - u * (x1 - x0), yy - y0 - u * (y1 - y0)); k = q < d
        d[k] = q[k]; t[k] = ((run + u * l) / tot)[k]; run += l
    return d, t
def land():
    poly = SHORE + [(0, 280), (0, 0), (290, 0)]; ins = np.zeros((H, W), bool)
    for (x0, y0), (x1, y1) in zip(poly, poly[1:] + poly[:1]):
        if y0 == y1: continue
        c = ((y0 > yy) != (y1 > yy)) & (xx < (x1 - x0) * (yy - y0) / (y1 - y0) + x0); ins ^= c
    return ins
def field(step, seed):
    r = np.random.RandomState(seed).rand(H // step + 3, W // step + 3); y, x = yy / step, xx / step; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (r[i, j] * (1 - fx) + r[i, j + 1] * fx) * (1 - fy) + (r[i + 1, j] * (1 - fx) + r[i + 1, j + 1] * fx) * fy
ISLAND = land(); D, _ = dist_to(SHORE); D = np.where(ISLAND, -D, D) + (field(13, 5) - .5) * 7
bed = np.interp(D, [-8, 0, 5, 12, 40, 62, 74, 82, 92, 104, 118, 140], [2.6, 1.92, 1.42, 1.02, .62, .34, .30, .58, .42, .0, -.9, -1.2]) + np.clip(D / 20, 0, 1) * ((field(17, 1) - .5) * .42 + (field(6, 2) - .5) * .20)
GULLY = [([(171, 158), (177, 176), (168, 194), (182, 214), (188, 240), (212, 266)], 1), ([(112, 202), (120, 216), (112, 236), (132, 258), (138, 280)], 2), ([(238, 114), (246, 134), (262, 150), (268, 174), (290, 192)], 3)]
FORD = [(174, 186), (116, 226), (254, 142), (184, 226), (265, 162)]
ford = np.min([np.hypot(xx - a, yy - b) for a, b in FORD], axis=0)
for line, sd in GULLY:
    d, t = dist_to(line); d = d + (field(7, 20 + sd) - .5) * 2.4; w = 1.6 + 3.4 * t; floor_ = .55 - 1.15 * t; k = np.clip(1 - (d / (w + 2.6)) ** 2, 0, 1); k = k * k * (3 - 2 * k)
    deep = np.minimum(bed, floor_); deep = np.where(ford < 5, np.maximum(deep, .12), deep); bed = bed * (1 - k) + np.minimum(bed, deep) * k
basin = np.hypot((xx - 152) / 1.0, (yy - 238) / .9); bed = np.minimum(bed, np.interp(basin, [6, 15, 22], [-.55, -.35, 3]))                      # dug out round the head of the jetty, for boats
stage = np.clip(np.maximum(np.abs(xx - 222) - 24, np.abs(yy - 129.5) - 2.2), 0, 9); bed = np.minimum(bed, np.interp(stage, [0, 3.5, 4], [.25, .9, 9]))      # and along the boat stage
hump = np.clip(1 - np.hypot(np.maximum(np.abs(xx - 128) - 10, 0), np.maximum(np.abs(yy - 183) - 11, 0)) / 5, 0, 1); bed = np.maximum(bed, np.where(hump > 0, 1.14 * np.minimum(1, hump * 2.2) - .2 * (hump < .3), -9))      # the sand that has piled up against the Marlin
bed = np.maximum(bed, np.where((np.abs(xx - 90) < 8) & (np.abs(yy - 198) < 7) | ((np.abs(xx - 91) < 4) & (yy > 176) & (yy < 198)), 1.56, -9))      # and before the gangway of the ferry
bed = np.where(ISLAND & (D < -3), 9, bed); bed = np.clip(bed, -1.2, 9)
def depth_ok(x, y, lv): return bed[y, x] >= 1.95 or lv - bed[y, x] <= .42

# ---------------------------------------------------------------- ground
for y in range(H):
    for x in range(W):
        b = bed[y, x]; m.fl[y][x] = "sand" if b >= 1.75 else "sand_wet" if b > -.05 else "swamp_mud"
n1, n2 = field(9, 31), field(4, 32)
for y in range(H):
    for x in range(W):
        if .9 < bed[y, x] <= 1.75 and n1[y, x] + .4 * n2[y, x] > .92: m.fl[y][x] = "gravel"                      # shingle
        if .2 < bed[y, x] < .8 and n1[y, x] * .7 + n2[y, x] * .5 > .90: m.fl[y][x] = "swamp_mud"
m.patches("gravel", 60, 1.5, 4, rect=(44, 58, 180, 120), only=["sand"]); m.patches("dirt", 50, 1.5, 4.5, rect=(44, 58, 180, 110), only=["sand"]); m.patches("rubble", 10, 1, 2.2, rect=(48, 140, 60, 60), only=["sand", "dirt"])
m.patches("grass_lush", 64, 2.5, 6.5, rect=(222, 0, 68, 88), only=["sand"]); m.patches("grass_dry", 26, 2, 5, rect=(222, 0, 68, 94), only=["sand"]); m.patches("moss", 20, 1.5, 3, rect=(222, 0, 68, 84), only=["grass_lush"])
m.patches("grass_lush", 26, 1.5, 4, rect=(46, 58, 176, 24), only=["sand", "dirt"]); m.patches("grass_dry", 26, 1.5, 3.5, rect=(46, 62, 180, 90), only=["sand"])
m.patches("grass_lush", 20, 2, 5, rect=(0, 0, 130, 24), only=["sand"]); m.patches("grass_lush", 16, 2, 5, rect=(142, 0, 80, 22), only=["sand"]); m.patches("grass_lush", 24, 2, 5, rect=(0, 20, 14, 250), only=["sand"])
DECKS = []
def boards(x, y, w, h):
    """a street of ships' planks (wh_walk*), in pieces of eight metres; the sand stays under it and shows through"""
    along = "x" if w > h else "y"; n = (w if along == "x" else h) // 8; wide = min(w, h)
    for i in range(n):
        a, b = (x + 8 * i, y) if along == "x" else (x, y + 8 * i); m.prop("wh_walk%d%s_%s" % (wide, "ab"[R.randrange(2)], along), a, b, flat=True, solid=False, name="Planks", desc="Decks, doors, a shutter. All of it has been walked on before, by somebody else.")
    w, h = (8 * n, h) if along == "x" else (w, 8 * n); DECKS.append([x, y, w, h])
    for i in range(x, x + w):
        for j in range(y, y + h): m.keep.add((i, j))
m.fill(133, 0, 8, 62, "gravel"); m.patches("dirt", 14, 1, 2.4, rect=(133, 0, 8, 62), only=["gravel"]); m.patches("sand", 8, 1, 2, rect=(133, 0, 8, 60), only=["gravel"])      # the road through the gap
for i in range(133, 141):
    for j in range(0, 62): m.keep.add((i, j))
for a, b, c, d in ((134, 62, 6, 24), (134, 91, 6, 64), (52, 86, 168, 5), (62, 118, 72, 4), (140, 118, 48, 4), (140, 150, 16, 5), (188, 91, 4, 32), (188, 123, 8, 4)): boards(a, b, c, d)
m.fill(124, 82, 26, 22, "gravel"); m.patches("salt_flat", 10, 1.2, 2.6, rect=(124, 82, 26, 22), only=["gravel"])      # the plaza, white with shells
m.fill(224, 86, 66, 4, "gravel"); m.patches("sand", 12, 1, 2.4, rect=(224, 86, 66, 4), only=["gravel"]); m.road([(244, 86), (244, 62)], "gravel", 2)
for i in range(224, 290):
    for j in range(86, 90): m.keep.add((i, j))
m.fill(44, 142, 62, 42, "gravel"); m.patches("dirt", 26, 2, 4.5, rect=(44, 142, 62, 42), only=["gravel"]); m.patches("ash", 10, 1.5, 3, rect=(48, 144, 56, 38)); m.patches("sand", 20, 1.5, 4, rect=(44, 142, 64, 44), only=["gravel", "dirt"])      # the breakers' yard

# ---------------------------------------------------------------- the ships
def ship(kid, x, y, id=None, name=None, desc="", deb=True, **kw):
    if kid not in KIT: print("  ~", kid, "not in the kit yet"); return {"T": lambda a, b: (x + a, y + b)}
    S = m.kit(kid, x, y, id=id, pave=None, inside=False); S["hull"].update(name=name or KIT[kid]["name"], desc=desc, **kw)
    if "deb" in S:
        if deb: S["deb"].update(name="Wreckage", desc="What has come off her. It is sorted by size. Somebody has a list.")
        else: m.props.remove(S["deb"])
    return S
AT = (132, 42)
ship("wf_atlas_a", *AT, id="wh_atlas_a", lit={"from": 16, "to": 23.6, "morning": [5, 8]}, name="The Atlas", desc="A freighter in two halves; this is the stern. Six thousand containers, the harbour office says, and four hundred still shut. There are curtains on the bridge.")
ship("wf_atlas_b", *AT, id="wh_atlas_b", name="The Atlas", desc="The bow half. On the anchor pocket somebody has painted a very small ship, and under it in neat capitals: I WAS HERE FIRST.")
DEB = []      # what lies round the Atlas and is higher than a knee: heaps of more than nine tiles stop people
D_ = __import__("json").load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "kit_plans.json")))["wf_atlas_deb"]; DT = {(AT[0] + D_["x0"] + i, AT[1] + D_["z0"] + j) for j, r in enumerate(D_["plan"]) for i, c in enumerate(r) if c == "#"}; todo = set(DT)
while todo:
    q = [todo.pop()]; g = list(q)
    while q:
        x, y = q.pop()
        for t in [(x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1)]:
            if t in todo: todo.remove(t); q.append(t); g.append(t)
    if len(g) > 9: DEB += g
for x, y in DEB:
    if m.inside(x, y) and not 132 <= x <= 141: m.block(x, y, 1, 1, 2)
EL = (26, 172)
ship("wf_elmo_a", *EL, id="wh_elmo_a", name="The Saint Elmo", desc="A liner, broken amidships. First class is up there, under the yellow funnels. Nobody lives in her. At night, when the wind is in the west, she sounds like a room full of people.")
ship("wf_elmo_b", *EL, id="wh_elmo_b", name="The Saint Elmo", desc="The other half of the liner. The breakers have taken her plates as far up as a ladder goes.")
m.block(0, 0, 131, 24); m.block(0, 24, 43, 40); m.block(142, 0, 78, 32); m.block(0, 64, 13, 216); m.block(13, 64, 8, 8)                                        # behind the giants nobody would ever be seen again
ship("wf_oriole", 92, 192, id="wh_oriole", lit={}, name="The Oriole", desc="A ferry, the white paint still on her. All her lamps are lit. On the side, in letters a metre high: DEPARTS 21:00. PASSENGERS ARE KINDLY REQUESTED.")
ship("wf_mole", 212, 204, id="wh_mole", name="The Mole", desc="A suction dredger. She used to keep the channel open. She lies across it now.")
ship("wf_brutus_g0", 214, 160, id="wh_brutus0", name="A tug", desc="Her name has gone from the bow. The children call her the Fat Aunt.")
ship("wf_brutus_g1", 100, 236, id="wh_brutus1", name="A tug", desc="She went out to pull the ferry off the sand, it is said, and the ferry is still there, and so is she.")
ship("wf_marlin_o0", 128, 190, id="wh_marlin0", lit={"from": 22.4, "to": 2.5, "e": .8}, name="The Marlin", desc="A trawler with the nets still out. Something has been mending them.")
ship("wf_marlin_g1", 251, 110, id="wh_marlin1", name="A trawler", desc="Rust as thick as bread. A cormorant has the wheelhouse.")
ship("wf_marlin_k0", 78, 162, id="wh_marlin2", name="A trawler in the yard", desc="Half of her has been sold already. One can read the prices in chalk.")
ship("wf_marlin_k1", 54, 198, id="wh_marlin3", name="A trawler in the yard", desc="Next in line. She has been next in line for eleven years; there is some question about an uncle.")
ship("wf_kite_o0", 186, 176, id="wh_kite0", name="The Kite", desc="A sloop that has lain down in the gully. At high water only her mast is to be seen.")
ship("wf_kite_o1", 240, 146, id="wh_kite1", name="A sloop", desc="She floats a little, at the very top of a spring tide. Then she changes her mind.")
ship("wf_kite_g0", 200, 146, id="wh_kite2", name="A sloop", desc="Grey to the waterline, and green below it.")
ship("wf_kite_k1", 162, 182, id="wh_kite3", name="A sloop", desc="FOR SALE. FLOATS. The second word has been crossed out by somebody else.")
ship("wf_wren_0", 176, 148, id="wh_wren0", name="A launch", desc="Turned on her side to dry, in 2181."); ship("wf_wren_1", 112, 174, id="wh_wren1", name="A launch", desc="There are geraniums in her."); ship("wf_wren_0", 62, 214, id="wh_wren2", name="A launch", desc="She belonged to the Saint Elmo. Forty persons, it says."); ship("wf_wren_1", 236, 104, id="wh_wren3", name="A launch", desc="Two planks sound out of every three.")

# ---------------------------------------------------------------- the houses
def house(kid, x, y, id, name, **kw):
    if kid not in KIT: print("  ~", kid, "not in the kit yet"); return {"T": lambda a, b: (x + a, y + b)}
    return m.kit(kid, x, y, id=id, name=name, pave=None, **kw)
HS = {}
HOUSES = (("wh_tar_s", 68, 80, "wh_h1", "The Hinnerk house"), ("wh_bone_s", 90, 80, "wh_h2", "Widow Rehm's house"), ("wh_anker_s", 114, 78, "wh_inn", "Zum Anker"), ("wh_green_s", 164, 80, "wh_chandler", "Chandler's"), ("wh_box_s", 187, 80, "wh_doctor", "Surgery"), ("wh_tar_s", 209, 80, "wh_h3", "The pilots' house"),
                          ("wh_box2_e", 72, 105, "wh_h4", "Breakers' bunkhouse"), ("wh_green_e", 94, 105, "wh_loft", "Net loft"), ("wh_tar_e", 116, 105, "wh_h5", "The Vosses"), ("wh_bone_e", 164, 105, "wh_smoke", "Smokehouse"), ("wh_green_s", 78, 132, "wh_h6", "The Lührs house"), ("wh_box_s", 104, 132, "wh_h7", "Box house"), ("wh_bone_e", 166, 132, "wh_h8", "Jetty master's house"))
LIT = {"wh_inn": {"from": 16, "to": .9}, "wh_doctor": {"from": 16, "to": 23.5, "morning": [5, 8]}, "wh_loft": {"from": 16, "to": 3, "morning": [6, 8]}, "wh_h4": {"from": 16, "to": 21.8, "morning": [4.5, 8]}}      # who sits up how long; the net loft is Wiebke's, and she does not sleep
for kid, x, y, id, nm in HOUSES: HS[id] = house(kid, x, y, id, nm, lit=LIT.get(id, {"from": 16, "to": 22.6, "morning": [5, 8]}))

# ---------------------------------------------------------------- the jetties
def jetty(x, y, n, along, ends=True):
    """n sections from (x, y); what belongs to the deck is dry, the strip beside it is where the piles stand"""
    w, h = (4, 8) if along == "y" else (8, 4)
    for i in range(n):
        a, b = (x, y + 8 * i) if along == "y" else (x + 8 * i, y)
        m.prop("wh_jetty_%s_deck" % along, a, b, flat=True, solid=False, dry=True, name="Jetty", desc="Hatch covers, cabin doors, a dance floor."); DECKS.append([a, b, w, h])
        if along == "y": m.prop("wh_jetty_y_side", a + 3, b, solid=False, bed=.45, name="Piles", desc="Green up to here, white above. That is how high it comes.")
        else: m.prop("wh_jetty_x_side", a, b + 3, solid=False, bed=.45, name="Piles", desc="Green up to here, white above. That is how high it comes.")
    if ends: m.prop("wh_jetty_y_end", x, y + 8 * n - 1, solid=False, bed=.45) if along == "y" else m.prop("wh_jetty_x_end", x + 8 * n - 1, y, solid=False, bed=.45)
if "wh_jetty_y_deck" in maplib.PROPS:
    jetty(150, 155, 9, "y", False); jetty(148, 227, 1, "y", True); jetty(152, 227, 1, "y", True); jetty(197, 122, 6, "x", True)
for x, y, w, h in ((149, 163, 1, 64), (154, 163, 1, 64), (147, 227, 1, 9), (156, 227, 1, 9), (147, 235, 10, 1), (203, 121, 43, 1), (203, 126, 43, 1), (245, 121, 1, 6)): m.block(x, y, w, h, 2)
for x in range(150, 154):
    for y in range(155, 235): m.keep.add((x, y))

# ---------------------------------------------------------------- the tide
rows = []
for y in range(H):
    rows.append("".join("~" if bed[y, x] >= 2.0 else chr(97 + max(0, min(25, round((bed[y, x] + 1.2) / .15)))) for x in range(W)))
m.meta["tide"] = {"rows": rows, "decks": DECKS}

# ---------------------------------------------------------------- what stands about in the town
OCC = DT | {(x, y) for q in m.props if "shell" not in q and not q.get("flat") and "prop" in q for x in range(q["x"], q["x"] + m.size(q["prop"])[0]) for y in range(q["y"], q["y"] + m.size(q["prop"])[1])}; BL = m.blocked()
def free(x, y, w=1, h=1): return all(m.inside(a, b) and not BL[b][a] and (a, b) not in OCC and (a, b) not in m.keep for a in range(x, x + w) for b in range(y, y + h))
def put(n, x, y, r=0, **kw):
    """a thing out of doors; it says so when something is in its way"""
    w, h = m.size(n, r)
    if not kw.get("flat") and kw.get("solid", True) and not all(m.inside(a, b) and not BL[b][a] and (a, b) not in OCC for a in range(x, x + w) for b in range(y, y + h)): print("  ! in the way:", n, x, y, [(a, b, "#" if BL[b][a] else [q["id"] for q in m.props if (a, b) == (q["x"], q["y"])]) for a in range(x, x + w) for b in range(y, y + h) if BL[b][a] or (a, b) in OCC][:3])
    OCC.update((a, b) for a in range(x, x + w) for b in range(y, y + h)) if not kw.get("flat") else None
    return m.prop(n, x, y, r, **kw)
LAMP = dict(color="#ffc878", r=8, e=1.0, flicker=.05, z=3.0)
def lamp(x, y): put("wh_lamp", x, y, name="Lamp", desc="The masthead of a yacht, in a tractor tyre. Somebody walks round at dusk with a ladder that is a little too short.", light=dict(LAMP))
for x, y in ((56, 85), (77, 92), (100, 85), (125, 85), (142, 85), (154, 92), (174, 85), (198, 92), (218, 85), (133, 73), (140, 76), (133, 100), (141, 106), (133, 114), (140, 128), (133, 138), (141, 147), (66, 117), (88, 122), (108, 117), (150, 122), (158, 117), (176, 122), (192, 104), (186, 124)): lamp(x, y)

# the square: the screw of the Saint Elmo, the market, the board with the jobs
put("wh_screw", 126, 94, id="wh_screw", name="The screw of the Saint Elmo", desc="Bronze, four blades, and one of them is short. They burn a candle here for everybody who did not come in with the tide. The names go round the plinth. There is room for more; they measured.", light=dict(color="#ffb060", r=5, e=.7, flicker=.3, z=.5))
put("bench", 126, 98, name="Bench", desc="A thwart, and the two people who used to row on it have been rubbed into the wood."); put("bench", 130, 94, 1, name="Bench", lint=False); put("notice_board", 130, 84, id="wh_jobs", name="Notice board", use="window('jobs')", desc="WANTED. FOUND. FOUND. FOUND. Nobody in this town has ever put up a LOST.")
# the market: two stalls along the planks, two along the side, and room between them to walk about in
STALLS = {"wh_geske": m.stall("fish", 141, 91, "blue", name="Fish stall", desc="Plaice, cod, and something that is sold by the eye."), "wh_fokke": m.stall("junk", 145, 91, "rust", name="Stall of found things", desc="One left shoe of every size."),
          "wh_trine": m.stall("rope", 139, 96, "green", "y", name="Rope and tar", desc="By the fathom. She measures it with her own arms, so go to the tall sister."), "wh_tine": m.stall("brolly", 139, 100, "red", "y", name="Umbrellas", desc="Nine hundred, less the ones in the street.")}
FRONTS = [q for v in STALLS.values() for q in v["front"][::2]]
put("barrel", 144, 92, name="Live eels"); put("crate", 140, 92, name="Ice", desc="Sawdust, mostly."); put("crate", 139, 104); put("handcart", 148, 97, name="Handcart")
put("water_pump", 125, 101, id="wh_pump", name="Pump", desc="Sweet water, by some miracle and sixty metres of pipe."); put("barrel", 127, 101, name="Rain water"); put("wh_hook", 125, 104, name="The old anchor", desc="Nobody can say which ship. It was here first. They built the town round it, in a way.")
for x, y in ((143, 94), (147, 99), (140, 98)): m.prop("overgrowth_leaves", x, y, flat=True, solid=False) if False else None

# Hull Street and the lanes
put("bench", 108, 85, name="Bench", lint=False, desc="For those who have been asked to leave, until they can find the way."); put("barrel", 106, 85, name="Empties"); put("barrel", 105, 85, name="Empties"); put("w_crate_bottles", 117, 85, name="Empties")
for n, x, y, nm, ds in (("wh_line_x", 77, 79, "Washing", "Everything in it has been something else. The sheets were sails."), ("wh_line_x", 98, 79, "Washing", "Two small pairs of trousers and a captain's jacket."), ("wh_line_y", 199, 93, "Washing", "Hung with the wind. They know how."), ("wh_line_y", 110, 99, "Washing", ""), ("wh_line_x", 86, 124, "Washing", "Socks. They belong to a great many feet."), ("wh_line_x", 174, 78, "Washing", "One sheet, and under it in the sand: a doll's sheet."),
                        ("wh_skiff_a_x", 78, 82, "A rowing boat", "On trestles, keel up. The paint is for next year."), ("wh_skiff_b_y", 174, 92, "A rowing boat", "She leaks at one place only. They have drawn a ring round it."), ("wh_skiff_b_x", 196, 81, "A rowing boat", "TO LET. CHILDREN HALF."), ("wh_skiff_a_y", 131, 104, "A rowing boat", ""), ("wh_skiff_b_x", 144, 124, "A rowing boat", "A cat has had kittens under her. Nobody has needed the boat enough."), ("wh_skiff_a_x", 93, 124, "A rowing boat", ""), ("wh_skiff_a_x", 158, 143, "A rowing boat", "Ready to go in. She has been ready since Tuesday."), ("wh_skiff_b_y", 131, 140, "A rowing boat", ""),
                        ("wh_nets", 101, 93, "Nets", "Dried and mended, and folded so that one can be let go in the dark."), ("wh_nets", 84, 93, "Nets", ""), ("wh_nets", 100, 114, "Nets", "One of them is for a fish which is no longer that size."), ("wh_nets", 104, 123, "Nets", ""), ("wh_nets", 142, 143, "Nets", ""), ("wh_nets", 166, 123, "Nets", ""), ("wh_pots", 60, 93, "Lobster pots", "What comes up in them now is let out again, with a stick."), ("wh_pots", 104, 112, "Lobster pots", ""), ("wh_pots", 146, 146, "Lobster pots", ""), ("wh_pots", 150, 97, "Lobster pots", ""), ("wh_pots", 176, 124, "Lobster pots", ""), ("wh_pots", 193, 117, "Lobster pots", ""),
                        ("wh_rack", 170, 99, "Flounder", "Split, salted, hung by the tail. By the evening they clatter."), ("wh_rack", 170, 102, "Flounder", ""), ("wh_rack", 170, 105, "Flounder", "The gulls have stopped trying. There is a man with a stick in their history."), ("wh_rack", 170, 108, "Eel", "Eel's finished."), ("wh_rack", 154, 100, "Flounder", ""), ("wh_rack", 154, 104, "Flounder", ""), ("wh_rack", 154, 108, "Flounder", ""),
                        ("wh_fence_x", 52, 93, "Fence", "Planks, an oar, a piece of net. The oar is in case."), ("wh_fence_x", 56, 93, "Fence", ""), ("wh_fence_y", 101, 99, "Fence", ""), ("wh_fence_y", 101, 103, "Fence", ""), ("wh_fence_x", 150, 112, "Fence", ""), ("wh_fence_x", 154, 112, "Fence", ""), ("wh_fence_x", 176, 112, "Fence", ""), ("wh_fence_x", 180, 112, "Fence", ""), ("wh_fence_y", 184, 100, "Fence", ""), ("wh_fence_y", 184, 104, "Fence", ""), ("wh_fence_y", 184, 108, "Fence", ""), ("wh_sledge", 146, 155, "Mud sledge", "One knee on it, one foot in the mud. Children can do nine miles an hour."), ("wh_sledge", 130, 166, "Mud sledge", "")):
    put(n, x, y, name=nm, **({"desc": ds} if ds else {}))
m.container("crate", 82, 92, loot="wh_crate", name="Fish box", desc="BREMERHAVEN, it says. Whatever that was.", use=THEFT); OCC.add((82, 92)); m.container("crate_large" if m.size("crate_large") == [1, 1] else "crate", 176, 92, loot="wh_crate", name="Crate", use=THEFT); OCC.add((176, 92)); m.container("crate", 202, 92, loot="wh_crate", name="Crate", use=THEFT)
for n, x, y in (("barrel", 81, 93), ("barrel", 113, 92), ("crate", 114, 93), ("sack_pile", 116, 92), ("barrel", 120, 92), ("crate", 158, 92), ("crate", 159, 92), ("crate", 158, 93), ("barrel", 161, 93), ("sack_pile", 178, 85), ("barrel", 179, 85), ("handcart_sacks", 164, 92), ("handcart_bottles", 204, 92), ("crate", 128, 116), ("barrel", 129, 116), ("crate", 148, 116), ("barrel", 150, 115), ("handcart", 124, 122), ("sack_pile", 156, 122), ("crate", 141, 133), ("crate", 142, 134), ("barrel", 132, 130), ("crate", 131, 131)): put(n, x, y)
put("fire_barrel", 145, 111, name="Fire barrel", desc="Driftwood burns blue, from the salt. They're very proud of it."); put("bench", 144, 113, name="Bench"); put("bench", 143, 109, name="Bench")
put("wh_sign", 142, 64, id="wh_sign", name="Wrackhafen", desc="FOUND IT IS YOURS. FLOATS IT IS OURS. There is a good deal of case law.")
put("sandbags", 142, 60, name="Guard post"); put("fire_barrel", 145, 61, name="Fire barrel", desc="The gap makes its own wind. The watch has learnt where to stand."); put("crate", 144, 60, name="Crate", desc="A game of draughts, with nuts for white and washers for black.")
# kitchen gardens behind the houses, in fish boxes
for gx, gy in ((66, 65), (88, 67), (158, 65), (182, 65), (204, 65)):
    FX = [(gx + 4 * k, gy + 9) for k in range(3)]; FY = [(gx - 1, gy + 1 + 4 * k) for k in range(2)]
    for x, y in FX:
        if free(x, y, 4, 1): put("wh_fence_x", x, y, name="Garden fence")
    for x, y in FY:
        if free(x, y, 1, 4): put("wh_fence_y", x, y, name="Garden fence")
    for i in range(5):
        for j in range(4):
            n = ("g_bush_berry_green", "bush_fern", "g_weeds", "g_bush_berry", "g_fern")[(i * 2 + j + gx) % 5]; x, y = gx + 1 + 2 * i, gy + 1 + 2 * j
            if free(x - 1, y - 1, 3, 3): put(n, x, y, solid=False, name="Potatoes" if (i + j) % 3 else "Sea kale", desc="In a fish box, in seaweed, in the lee of a freighter.")
    put("barrel", gx + 11, gy + 1, name="Rain water") if free(gx + 11, gy + 1) else None
for i, (x, y) in enumerate(((80, 66), (80, 70), (148, 66), (148, 70), (152, 74), (174, 66), (174, 70), (196, 66), (196, 70))): put("wh_rack" if i % 3 else "wh_nets", x, y, name="Flounder" if i % 3 else "Nets") if free(x, y, 4, 1) else None
# Fiete's shells: along the wall of his house and round the corner
for k in range(3): m.prop("wh_shells_x", 84 + 4 * k, 86, flat=True, solid=False, name="A row of shells", desc="One beside the other, the small ones too. It goes round the corner. You mustn't step on it.", bed=9)
for k in range(2): m.prop("wh_shells_y", 97, 78 + 4 * k, flat=True, solid=False, name="A row of shells", desc="One beside the other. You mustn't step on it.", bed=9)

# the root of the jetty
put("wh_bell", 157, 148, id="wh_bell", name="The tide bell", desc="From the Saint Elmo. It has her name on it, and a dent from being taken down. When the water turns, whoever is nearest rings it. In forty years nobody has ever not been near.")
put("notice_board", 147, 148, id="wh_tideboard", name="Walking hours", dialogue="wh_tideboard", desc="A blackboard with a little roof. WALKING HOURS.")
put("wh_lamp", 156, 153, name="Lamp", light=dict(LAMP)); put("wh_pots", 142, 148, name="Lobster pots"); put("bench", 151, 148, name="Bench", desc="From here one can see them coming in, and count."); put("wh_bollard", 156, 156, name="Bollard") if free(156, 156) else None
for y in (166, 184, 202, 220): m.prop("wh_lamp", 150, y, name="Lamp", light=dict(LAMP), bed=9, desc="They are lit from the land outwards. The last one is the one that counts.")
for n, x, y, nm in (("wh_bollard", 148, 233, "Bollard"), ("wh_bollard", 155, 233, "Bollard"), ("wh_lamp", 155, 228, "The last lamp"), ("crate", 148, 228, "Crate"), ("crate", 149, 228, "Crate"), ("barrel", 148, 229, "Tar"), ("wh_lamp", 148, 231, "Lamp")): m.prop(n, x, y, name=nm, bed=9, **({"light": dict(LAMP)} if n == "wh_lamp" else {}))
m.prop("wh_pots", 152, 232, name="Lobster pots", bed=9); m.prop("bench", 151, 229, name="Bench", lint=False, bed=9, desc="Facing out. FOR THOSE WHO WAIT, somebody has carved, and somebody else: FOR THE BUS.")
for x, y in ((205, 122), (221, 122), (237, 122)): m.prop("wh_lamp", x, y, name="Lamp", light=dict(LAMP), bed=9)
for x in (213, 229): m.prop("wh_bollard", x, 125, name="Bollard", bed=9)
for n, x, y, c in (("wh_buoy_r", 160, 244, 0), ("wh_buoy_g", 143, 246, 0), ("wh_buoy_r", 176, 228, 0), ("wh_buoy_g", 138, 268, 0), ("wh_buoy_r", 228, 246, 0), ("wh_buoy_g", 196, 266, 0), ("wh_buoy_r", 276, 196, 0)): m.prop(n, x, y, name="Buoy", float=.35, desc="It rides when there is something to ride on, and lies on its side like a drunk when there is not. Its bell doesn't know the difference.")

# ---------------------------------------------------------------- the Atlas: the harbour office; and the ferry
put("wh_hatch", 108, 51, id="wh_hatch", name="Harbour office", use=["sfx('door_metal')", "goto_map('wrackhafen_atlas', 'default')"], light=dict(color="#ffd9a0", r=6, e=1.0, flicker=.04, z=2.4), desc="A door cut in the side of the Atlas, with steps up to it. HARBOUR OFFICE. MARKET. WIPE YOUR FEET.")
m.spawn("from_atlas", 110, 55); m.spawn("from_oriole", 90, 203)
m.prop("wh_gangway", 90, 197, id="wh_gangway", name="Gangway", use=["sfx('step_metal1')", "goto_map('wrackhafen_oriole', 'default')"], solid=False, light=dict(color="#ffe2b0", r=7, e=1.0, flicker=.02, z=2.8), desc="White paint, brass rails, a mat. WELCOME ABOARD. The mat has been washed this week.")
m.block(90, 197, 1, 4, 2)
for x, y in ((92, 202), (86, 202)): m.prop("wh_lamp", x, y, name="Lamp", light=dict(LAMP), desc="She has them lit every evening, from eight.")
for x in (80, 88, 98, 106): light(x, 197, "#ffdca0", 6, .8, .02, 4.0)
m.prop("sign_post", 88, 203, name="Board", solid=False, desc="DEPARTS 21:00. The chalk of the nine is fresh. The chalk of the 21 is, too.")

# the two bollards, the two ropes, the ladder
ropes = (("h", 133, "HINNERK"), ("l", 125, "LUEHRS"))
for k, x, nm in ropes:
    m.prop("wh_bollard", x, 170, id="wh_rope_" + k, name="Rope: " + nm.replace("UE", "Ü"), dialogue="wh_rope_" + k, bed=9, desc="A bollard that two people have worn smooth, one after the other, from the same family.")
    m.prop("wh_rope", x, 170, flat=True, solid=False, dry=True, id="wh_marlin0_rope_" + k, name="A rope", desc="Tarred so often that it is a stick.", **{"if": "not flag('wh_cut_%s') and quest('wh_salvage') != 100" % k})
m.prop("wh_ladder", 126, 193, id="wh_marlin_hatch", name="Ladder on the Marlin", dialogue="wh_marlin_hatch", solid=False, desc="It leans as if somebody had forgotten it. Somebody forgets it every evening.", **{"if": "quest('wh_salvage') != 100"})
for q in m.props:
    if q["id"] in ("wh_marlin0_hull", "wh_marlin0_deb"): q["if"] = "quest('wh_salvage') != 100"
gone = [b for b in m.meta["blocks"] if 118 <= b[0] < 138 and 187 <= b[1] <= 192 and b[3] == 1]
for i, b in enumerate(gone): m.meta["blocks"].remove(b); m.props.append({"id": "wh_marlin0_solid%d" % i, "x": b[0], "y": b[1], "size": [b[2], 1], "solid": True, "name": "The Marlin", "desc": "A trawler with the nets still out. Something has been mending them.", "if": "quest('wh_salvage') != 100"})

# ---------------------------------------------------------------- the breakers' yard
for n, x, y, r, nm, ds in (("wh_plates", 62, 152, 0, "Hull plates", "Sorted by ship, by year, by who is asking."), ("wh_plates_b", 60, 161, 0, "Hull plates", ""), ("wh_plates", 88, 150, 0, "Hull plates", "Still with a porthole in it. Somebody will want a window."), ("wh_plates_b", 54, 166, 0, "Hull plates", ""), ("wh_plates", 96, 156, 0, "Hull plates", ""), ("wh_plates_b", 60, 178, 0, "Hull plates", ""), ("wh_plates", 86, 174, 0, "Hull plates", ""), ("wh_plates_b", 52, 148, 0, "Hull plates", ""),
                           ("cargo_container", 72, 144, 0, "Breakers' store", "CAPS AND GLOVES. Two padlocks, one of them for show."), ("cargo_container", 80, 143, 0, "Container", "HAMBURG SÜD. It didn't get there."), ("cargo_container", 48, 156, 1, "Container", ""), ("f_table_trestle", 67, 167, 1, "Breakfast table", "A plate of ship's steel, on four oil drums. Forty centimetres of it are polished, by one man's elbows."), ("fire_barrel", 71, 170, 0, "Fire barrel", ""), ("w_workbench", 76, 150, 1, "Workbench", ""), ("generator", 80, 147, 0, "Generator", "For the cutting lamps."), ("w_floodlight", 74, 156, 0, "Floodlight", ""), ("w_floodlight", 90, 168, 0, "Floodlight", ""),
                           ("barrel", 66, 148, 0, "Acetylene", "NO SMOKING, in the handwriting of somebody who smokes."), ("barrel", 67, 148, 0, "Acetylene", ""), ("machine_press", 84, 150, 0, "Plate shears", ""), ("pipe_cluster", 92, 160, 0, "Pipes", ""), ("anvil" if "anvil" in maplib.PROPS else "crate", 78, 154, 0, "Crate", ""), ("w_toolbox", 78, 151, 0, "Tools", ""), ("truck_wreck", 92, 144, 0, "The yard's lorry", "It went as far as here.")):
    put(n, x, y, r, name=nm, **({"desc": ds} if ds else {}))
for i, (x, y) in enumerate(((58, 146), (64, 156), (72, 152), (84, 156), (94, 164), (56, 160), (70, 176), (80, 170), (98, 150), (102, 160), (66, 182), (92, 172), (50, 172), (102, 168))):
    if i % 3 == 0: m.container("scrap_pile", x, y, loot="wh_wreck", name="Scrap", desc="Sorted by how much it hurts to carry."); OCC.update(((x, y), (x + 1, y)))
    else: put("scrap_pile", x, y, name="Scrap")
for x, y in ((66, 167), (69, 167), (67, 169)): put("chair", x, y, solid=False, name="Chair", desc="Out of the first class. It is better than it sounds.")
for x, y in ((60, 166), (70, 172), (90, 158)): put("barrel", x, y)

# ---------------------------------------------------------------- the graveyard of the drowned
GR = [("HANNES", "Three weeks out, two days late."), ("THE HOPE OF BRAKE", "All hands. We found a spoon."), ("HAUKE REHM", "Twenty-five past four. The board has been painted by a child."), ("A HAT", "Nobody came for it."), ("ANOTHER HAT", "The same size."), ("JAN AND JAN", "Father and son. One oar, both names."), ("VIOLIN", "It had been played until quite late."), ("ELSKE", "She could swim. It says so, twice."), ("SECOND ENGINEER", "He said that it would hold."), ("UNKNOWN, TALL", "A good coat. We kept the coat and are ashamed of it."), ("OLD PETERSEN", "Harbour master. He went out to look at a light."), ("THE TWO FROM THE BUOY", "They'd held on for a night."),
      ("TAMM", "He couldn't abide fish."), ("WESSEL'S LEG", "The rest of Wessel is fine, and sends flowers."), ("MAREN", "Gone out to call the others in."), ("A PAIR OF GLOVES", "Left and left."), ("UWE", "On the shoal, with the lamp still burning."), ("CHILD'S SHOE", "Yellow lining. Somebody from the ferry comes here sometimes and doesn't come up to the fence."), ("KLAUS, COOK", "The pan he had with him was returned to the family."), ("LUETJE'S DOG", "He would go in.")]
for i, (nm, ds) in enumerate(GR):
    x, y = 236 + (i % 5) * 4, 58 + (i // 5) * 4; m.blob(x + .5, y + 1.2, 1.0, "dirt", .25, only=["sand", "grass_dry", "grass_lush", "moss"]); put("wh_oar_" + "abc"[(i * 2 + i // 5) % 3], x, y, solid=False, name=nm.replace("UE", "Ü"), desc=ds); m.keep.update(((x, y), (x, y + 1), (x + 1, y), (x - 1, y)))
m.blob(252.5, 75, 1.2, "dirt", .25); put("w_crate_wood", 251, 74, name="A small box", desc="It's the right size for a hat."); put("sack_pile", 254, 74, name="Sand"); put("bench", 242, 77, name="Bench", desc="Sundays.", lint=False); put("bench", 238, 77, name="Bench", lint=False); put("w_lantern", 247, 77, name="Lamp")
ship("wf_wren_1", 232, 74, id="wh_chapel", name="The chapel", desc="A lifeboat, and a cross made of two thwarts. He preaches from the bow. She holds forty persons, and has never had to.")
for k in range(7): put("wh_fence_x", 232 + 4 * k, 54, name="Fence")
for k in range(5): put("wh_fence_y", 231, 55 + 4 * k, name="Fence")
m.keep.update((x, y) for x in range(243, 247) for y in range(62, 88)); m.keep.update((x, y) for x in range(230, 258) for y in range(55, 78))
put("sign_post", 242, 84, name="Board", solid=False, desc="UP THERE: THE DROWNED. Please shut the gate. There isn't a gate; it was borrowed.")

# ---------------------------------------------------------------- out on the flats
def sea_ok(x, y, lo, hi): return m.inside(x, y) and lo <= bed[y, x] <= hi and not BL[y][x]
def along(a, b, lv=.55):
    """the best way over the sand from a to b: short, but rather high than straight"""
    import heapq
    B = m.blocked(); q = [(0, a)]; best = {a: 0}; came = {}; deck = {(x, y) for r in DECKS for x in range(r[0], r[0] + r[2]) for y in range(r[1], r[1] + r[3])}
    while q:
        d, t = heapq.heappop(q)
        if t == b: break
        if d > best[t]: continue
        x, y = t
        for u, v in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            n = (x + u, y + v)
            if not m.inside(*n) or B[n[1]][n[0]] or n in deck or min(bed[n[1], n[0]], 9) < lv - .42: continue
            c = d + math.hypot(u, v) * (1 + 3.5 * max(0, .62 - bed[n[1], n[0]]))
            if c < best.get(n, 1e9): best[n] = c; came[n] = t; heapq.heappush(q, (c, n))
    if b not in best: print("  ! no way over the sand to", b); return []
    w = [b]
    while w[-1] != a: w.append(came[w[-1]])
    return w[::-1]
gx, gy = max(((x, y) for x in range(150, 172) for y in range(252, 272) if all(sea_ok(x + i, y + j, .3, 9) for i in (-2, 0, 2) for j in (-2, 0, 2))), key=lambda t: bed[t[1], t[0]] - .012 * abs(t[0] - 156)); print("gauge at", gx, gy, "bed %.2f" % bed[gy, gx])
m.prop("wh_gauge", gx, gy, id="wh_gauge1", name="The gauge", dialogue="wh_gauge", desc="A painted post, far out on the sand. White, black, white.")
WAYS = [along((158, 158), (gx, gy - 2)), along((170, 190), (206, 211)), along((118, 182), (108, 246))]
BRUSH = set()
for w in WAYS:
    for i, (x, y) in enumerate(w):
        if i % 8 == 4 and bed[y, x] < 1.5:
            k = next(((x + u, y + v) for u, v in ((1, -1), (-1, 1), (2, 0), (-2, 0)) if sea_ok(x + u, y + v, -1, 1.8) and not any(abs(x + u - a) + abs(y + v - b) < 5 for a, b in BRUSH)), None)
            if k: BRUSH.add(k); m.prop("wh_withy", *k, solid=False, name="A withy", desc="A birch pole with the twigs left on. Where there's a broom, it carries.")
for a, b in FORD:
    for u, v in ((-2, -1), (2, 1)):
        if sea_ok(a + u, b + v, -.3, 1.8): m.prop("wh_withy", a + u, b + v, solid=False, name="Two withies", desc="Where there are two, there's a gully, and you can get through.")
def near_bed(x, y, lo, hi, r=12): c = [(a, b) for a in range(x - r, x + r + 1) for b in range(y - r, y + r + 1) if sea_ok(a, b, lo, hi)]; return min(c, key=lambda t: math.hypot(t[0] - x, t[1] - y))
COCK = [near_bed(x, y, .40, .62) for x, y in ((gx - 9, gy - 12), (gx + 10, gy - 16), (162, 214), (136, 214))]; print("cocklers", COCK)
SO = {(x, y) for q in m.props for x in range(q["x"] - 1, q["x"] + 2) for y in range(q["y"] - 1, q["y"] + 2)}
def lay(n, k, lo, hi, rect, **kw):
    w, h = m.size(n); c = 0
    for _ in range(4000):
        if c == k: break
        x, y = R.randrange(rect[0], rect[0] + rect[2]), R.randrange(rect[1], rect[1] + rect[3]); T = [(a, b) for a in range(x, x + w) for b in range(y, y + h)]
        if all(sea_ok(a, b, lo, hi) and (a, b) not in SO for a, b in T) and not any(t in W_ for t in T): m.prop(n, x, y, flat=n in ("wh_mussels", "wh_wrack"), **kw); SO.update((a + i, b + j) for a, b in T for i in (-2, 0, 2) for j in (-2, 0, 2)); c += 1
W_ = {t for w in WAYS for t in w} | set(COCK)
lay("wh_mussels", 26, .22, .75, (110, 190, 176, 88), solid=False, name="Mussels", desc="They shut as you come, all of them, like a street.")
lay("wh_wrack", 30, 1.45, 2.3, (44, 92, 240, 186), solid=False, name="Wrack", desc="Weed, cork, a float with another town's name on it, and one shoe. It is always one shoe.")
lay("wh_ribs", 6, .1, .8, (150, 196, 136, 80), name="Ribs of a ship", desc="The sand lets her out for some years, and takes her in again.")
lay("rock_small", 20, .5, 1.6, (110, 110, 176, 150), name="Stone")
for x, y in ((116, 181), (176, 148), (203, 128), (226, 112), (72, 216), (258, 102)):      # groynes: straight out from the shore
    w, h = m.size("wh_groyne")
    if all(not BL[min(H - 1, y + int(.78 / .62 * i))][min(W - 1, x + i)] for i in range(w)):
        m.prop("wh_groyne", x, y, solid=False, name="Groyne", desc="Oak, and older than the sea is now. It keeps the beach where it is. It is the only thing here that does.")
        for i in range(w): m.block(x + i, y + int(.78 / .62 * i), 1, 2 if i % 2 else 1, 2)
m.prop("wh_ladder", 219, 209, id="wh_mole_ladder", name="Ladder", use="tide('wait')", solid=False, desc="Up the side of the Mole. Whoever is caught out here by the water sits it out on top.")
m.prop("valve_wheel", 203, 209, id="wh_moletap", name="A hatch and a tap", dialogue="wh_moletap", solid=False, desc="A new brass tap, on a ship that nobody uses."); m.prop("w_toxic_barrels", 200, 210, name="Empty drums", desc="DIESEL. They smell of four men with short shovels.") if "w_toxic_barrels" in maplib.PROPS else None
m.prop("wh_ladder", 98, 246, id="wh_tug_ladder", name="Ladder", use="tide('wait')", solid=False, desc="Up the side of the tug. It is a long time till low water, but it is a dry one.")
m.prop("wh_ladder", 186, 180, id="wh_kite_ladder", name="Ladder", use="tide('wait')", solid=False, desc="Up the side of the Kite, into the only bunk with a sea view.") if sea_ok(186, 180, -.5, 1.6) else None

# what the sea has left at the wrecks: to be had only while it is away
for n, x, y, nm_, d in (("crate", 210, 200, "A crate in the sand", "It has been under water seven hundred times a year. The lid still shuts."),
                       ("footlocker", 246, 120, "A seaman's chest", "P. ALBERS, 2ND ENGINEER. The brass is green and the lock has given up."),
                       ("crate", 236, 152, "A crate in the sand", "Half full of sand. The other half looks better."),
                       ("w_trunk_duffel", 204, 154, "A sea bag", "Tied with a knot that somebody was proud of."),
                       ("footlocker", 108, 242, "A chest by the tug", "It was thrown overboard, or it jumped."),
                       ("crate", 212, 170, "A crate in the sand", "THIS SIDE UP. It lies on that side."),
                       ("scrap_pile", 158, 190, "Flotsam", "A door, a winch, half a radio. The sea has sorted it by weight."),
                       ("crate", 192, 184, "A crate in the sand", "From the Kite, by the look of the paint.")):
    c = [(a, b) for a in range(x - 14, x + 15) for b in range(y - 14, y + 15) if sea_ok(a, b, .32, .95) and sea_ok(a + 1, b, .2, 1.1) and sea_ok(a, b + 1, .2, 1.1) and (a, b) not in SO and (a, b) not in W_]
    if not c: print("no room for", nm_, x, y); continue
    x, y = min(c, key=lambda t: math.hypot(t[0] - x, t[1] - y)); SO.update((x + i, y + j) for i in (-1, 0, 1, 2) for j in (-1, 0, 1))
    m.container(n, x, y, loot="wh_wreck", name=nm_, desc=d); print("loot", n, x, y, round(float(bed[y, x]), 2))

# ---------------------------------------------------------------- in the houses. P(house, i, j): the tile in its plan
def P(h, i, j): ox, oy = HS[h]["at"]; return ox + i, oy + j
def inn(h, n, i, j, r=0, **kw): x, y = P(h, i, j); return m.prop(n, x, y, r, **kw)
def box_(h, n, i, j, r=0, **kw): x, y = P(h, i, j); return m.container(n, x, y, r=r, use=kw.pop("use", THEFT), **kw)
def lit(h, *at):
    for i, j in at: inn(h, "w_lantern", i, j, name="Lamp", desc="A riding light. Somewhere there is a mast without one.")
SEATS = {}
def sit(h, n, i, j, r=0, **kw): x, y = P(h, i, j); m.prop(n, x, y, r, solid=False, **kw); SEATS.setdefault(h, []).append((x, y))
def table(h, i, j, r=0, kind="f_table_trestle", **kw):      # with its chairs
    inn(h, kind, i, j, r, **kw); w, d = m.size(kind, r)
    for a in range(w): sit(h, "chair", i + a, j - 1)
BEDS = {}
def cot(h, i, j, r=0, kind="bed", **kw): inn(h, kind, i, j, r, name=kw.pop("name", "Bunk"), **kw); BEDS.setdefault(h, []).append(P(h, i, j))

h = "wh_h1"; cot(h, 1, 1, desc="A Hinnerk has slept in it since there have been Hinnerks."); cot(h, 4, 1, desc="Neat. Under the pillow, a spark plug."); inn(h, "f_wardrobe", 7, 1, name="Wardrobe"); inn(h, "stove", 9, 1, name="Stove"); inn(h, "f_dresser_kitchen", 10, 1, name="Dresser"); box_(h, "f_pantry_blue", 12, 1, items=[["canned_food", 1], ["bread", 1]], name="Larder"); table(h, 9, 4, 1, name="Table", desc="Set for two. There is a third plate, turned over, and it has been turned over for longer than she's been alive."); inn(h, "rope" if "rope" in maplib.PROPS else "barrel", 1, 6, name="Rope", desc="Spare. In case the other one should be cut."); lit(h, (1, 3), (12, 6), (7, 3))
h = "wh_h2"; cot(h, 1, 1, name="Silke's bed"); cot(h, 4, 1, name="Hauke's side", desc="Made. It's been made every morning."); cot(h, 1, 5, name="Fiete's bed", desc="Under it, in jars: shells. The good ones."); inn(h, "stove", 8, 1, name="Stove"); inn(h, "sink", 9, 1, name="Sink"); inn(h, "f_dresser_kitchen", 10, 1, name="Dresser", desc="A photograph, face down. It has been dusted, and put down again like that."); inn(h, "f_sideboard", 12, 1, name="Sideboard"); table(h, 10, 5, 1, name="Table", desc="A tide table from last year, used as a mat. Somebody has set a hot pot down on the Thursday."); lit(h, (4, 6), (12, 6), (7, 1))
h = "wh_inn"; [inn(h, "counter", 2 + 2 * i, 3, name="The bar", desc="The keel of a lifeboat, planed flat. If one leans on it, it leans back.") for i in range(4)]; inn(h, "shelf", 2, 1, name="Bottles", desc="What was in them, and what is in them."); inn(h, "shelf", 4, 1, name="Bottles"); inn(h, "barrel", 6, 1, name="Beer"); inn(h, "barrel", 7, 1, name="Beer"); inn(h, "stove", 9, 1, name="Galley stove"); inn(h, "cooking_pot", 11, 1, name="Flounder soup") ; inn(h, "w_jukebox", 1, 6, name="Music box", desc="It plays one tune, and that one only when a lorry goes by. There hasn't been a lorry.")
for i, j in ((3, 6), (7, 6), (11, 6), (14, 7)): inn(h, "table_round", i, j, name="Table", desc="Carved into it: ships. None of them is going anywhere."); sit(h, "chair", i, j - 1); sit(h, "chair", i - 1, j, 1) ; sit(h, "chair", i + 1, j)
for i in (14, 17): cot(h, i - 1, 1, name="Guest bed" if i == 17 else "Guest bed", use="rest_at('bed')", desc="In the forepeak. It creaks at high water.")
inn(h, "f_wardrobe", 18, 1, name="Wardrobe"); cot(h, 17, 4, 1, name="Meta's bed"); box_(h, "footlocker", 18, 7, items=[["vodka", 1]], name="Meta's chest"); inn(h, "w_barrel_stove", 16, 8, name="Stove"); lit(h, (10, 1), (15, 3), (1, 9), (12, 9), (18, 9), (5, 8))
h = "wh_chandler"; [inn(h, "counter", 4 + 2 * i, 4, name="Counter") for i in range(2)]; [inn(h, "shelf", i, 1, name="Shelf", desc=d) for i, d in ((1, "Lamp glasses, seven hundred. No lamps."), (2, "Left shoes, by size."), (4, "Tins without a label. Six tokens; you may shake them first."), (5, "Kettles."), (7, "Rope, rope, string."), (8, "Left shoes."))]; inn(h, "barrel", 10, 1, name="Tar"); inn(h, "barrel", 11, 1, name="Lamp oil"); inn(h, "crate", 12, 1, name="A box of something"); inn(h, "crate", 12, 2); box_(h, "w_trunk_duffel", 1, 6, loot="wh_crate", name="Unopened", desc="DO NOT OPEN BEFORE SUNDAY."); inn(h, "f_tool_cabinet", 1, 3, 1, name="Ironmongery"); inn(h, "safe", 12, 5, name="Cash box", desc="Full of left shoes, he says. It is a very good lock for shoes."); lit(h, (3, 1), (11, 6), (9, 1))
h = "wh_doctor"; inn(h, "bed_hospital", 1, 1, name="Cot"); inn(h, "bed_hospital", 4, 1, name="Cot", desc="Clean sheets, and a bucket."); inn(h, "operating_table", 9, 2, name="Table", desc="It was for cutting tuna. She has sharpened nothing and changed everything."); inn(h, "f_trolley_med", 8, 1, name="Instruments"); box_(h, "medical_cabinet", 12, 1, items=[["bandage", 2], ["painkiller", 1]], lock=35, name="Medicine", use=["karma_add(-2)", say("Somebody will come in with the tide who needs that.", "dim")]); inn(h, "sink", 11, 1, name="Sink"); inn(h, "f_desk_metal", 1, 4, name="Desk", desc="A register. CAUSE: and below it, in one hand, for thirty pages: drowned, drowned, drowned, tooth."); lit(h, (7, 1), (12, 4), (3, 4)); cot(h, 7, 4, name="The doctor's bunk", kind="bed") if False else None
inn(h, "chair", 1, 3, solid=False, name="Chair")
h = "wh_h3"; [cot(h, 1 + 3 * i, 1, kind="bunk", name="Watch bunk") for i in range(3)]; box_(h, "f_lockers_blue", 11, 1, 1, loot="wh_crate", lock=40, name="Watch locker"); table(h, 9, 5, 1, name="Table", desc="A log. WIND W, it says. WIND W. WIND W, AND BERND HAS MADE SOUP."); inn(h, "w_barrel_stove", 12, 3, name="Stove"); inn(h, "radio_set", 1, 5, name="Radio", desc="It gets the shipping forecast. Nobody knows who's still reading it."); inn(h, "f_sideboard", 1, 4, 1, name="Flags"); lit(h, (4, 6), (12, 6), (10, 1))
h = "wh_h4"; [cot(h, 1, 1 + 3 * i, kind="bunk", name="Breaker's bunk") for i in range(4)]; inn(h, "w_barrel_stove", 4, 1, name="Stove"); table(h, 3, 9, 1, name="Table"); inn(h, "f_lockers_red", 1, 12, 1, name="Locker"); inn(h, "f_lockers_red", 1, 11, 1, name="Locker"); lit(h, (4, 3), (4, 6), (4, 12))
h = "wh_loft"; [inn(h, "wh_nets", 2, j, name="Nets", desc=d) for j, d in ((2, "In work. One half is knotted to the left and one to the right."), (5, ""), (9, ""))]; inn(h, "f_workbench", 1, 1, name="Netmaker's bench") if False else None; inn(h, "barrel", 1, 7, name="Corks"); inn(h, "sack_pile", 1, 11, name="Twine"); inn(h, "crate", 1, 12); inn(h, "crate", 2, 12); inn(h, "f_sideboard", 1, 3, 1, name="Needles"); sit(h, "bench", 3, 4, name="Bench"); cot(h, 3, 11, name="Wiebke's bunk", desc="For when it gets late. It gets late every evening. A bucket of black water stands beside it, and a nail brush."); lit(h, (6, 1), (6, 12), (6, 5))
h = "wh_h5"; [cot(h, 1, 1 + 3 * i, name="Bed") for i in range(3)]; inn(h, "stove", 4, 1, name="Stove"); inn(h, "f_dresser_kitchen", 5, 1, name="Dresser"); box_(h, "f_pantry_blue", 6, 1, items=[["canned_food", 2]], name="Larder"); table(h, 4, 9, 1, name="Table", desc="Eleven chairs' worth of family, five chairs."); inn(h, "f_wardrobe", 1, 10, 1, name="Wardrobe"); inn(h, "crate", 1, 12, name="Left shoes", desc="He brings his work home."); lit(h, (6, 4), (6, 12), (3, 3))
h = "wh_smoke"; [inn(h, "wh_rack", 2, j, name="In the smoke", desc=d) for j, d in ((2, "Flounder."), (4, "Flounder."), (9, "Eel. Eel's finished, he says. Here is the eel."), (11, "And a bit of something else."))]; [inn(h, "w_barrel_stove", 1, j, name="Smoke oven", desc="Beech, and a shovel of wet weed.") for j in (1, 6, 8)]; inn(h, "wood" if "wood" in maplib.PROPS else "log_fallen", 4, 1, name="Beech"); inn(h, "barrel", 6, 12, name="Brine"); inn(h, "table", 4, 6, name="Counter", desc="Newspaper, a knife, and an oily rag that has nothing to do with fish."); lit(h, (6, 1), (6, 10)); light(*P(h, 3, 6), "#ff9a50", 6, .7, .25, 1.0)
h = "wh_h6"; cot(h, 1, 1, name="Alma's bed", desc="Grey knitting as a blanket. Metres of it."); cot(h, 4, 1, name="Jorin's bed"); inn(h, "stove", 8, 1, name="Stove"); inn(h, "f_dresser_kitchen", 9, 1, name="Dresser"); inn(h, "f_wardrobe", 12, 1, name="Wardrobe"); table(h, 9, 4, 1, name="Table", desc="Set for two. A third plate, turned over. It's the same plate as in the other house; they were six once."); inn(h, "barrel", 1, 6, name="Tar"); lit(h, (7, 1), (12, 6), (1, 4))
h = "wh_h7"; [cot(h, 1 + 3 * i, 1, kind="bunk", name="Bunk") for i in range(3)]; inn(h, "stove", 11, 1, name="Stove"); inn(h, "f_pantry_blue", 12, 1, name="Cupboard"); table(h, 4, 4, 1, name="Table", desc="A jigsaw of an alpine lake. It was in a container. There were nine hundred of them, and each of them lacks a piece; it's the same piece."); lit(h, (10, 1), (12, 4), (1, 4))
h = "wh_h8"; [cot(h, 1, 1 + 3 * i, name="Bed") for i in range(4)]; inn(h, "stove", 5, 1, name="Stove"); inn(h, "sink", 6, 1, name="Sink"); table(h, 4, 9, 1, name="Table", desc="A plan of the jetty, with every plank on it. Some have names."); inn(h, "f_wardrobe", 1, 12, 1, name="Oilskins"); lit(h, (4, 1), (6, 12), (4, 5))

for h in HS:      # a riding light under the keel of every house
    w, d = HS[h]["size"]; i, j = (KIT[dict((e[3], e[0]) for e in HOUSES)[h]]["inner"][0][k] for k in (2, 3))
    for k in range(3 if h == "wh_inn" else 2): light(*P(h, 1 + (int(i * (k + .5) / (3 if h == "wh_inn" else 2)) if i > j else i // 2), 1 + (j // 2 if i > j else int(j * (k + .5) / 2))), "#ffc27c", 7, .95 if h == "wh_inn" else .75, .03, 2.6)

# ---------------------------------------------------------------- people
def A(tpl, x, y, face=2, id=None, **kw): return m.actor(tpl, x, y, id=id or tpl, face=face, **kw)
def door(h): K = HS[h]["K"]; return P(h, *K["door"])
def front(h, d=2): x, y = door(h); return (x, y + d) if KIT[HK[h]]["size"][0] >= KIT[HK[h]]["size"][1] else (x + d, y)
HK = {id: kid for kid, _, _, id, _ in HOUSES}
SAIL = {"if": "quest('wh_salvage') != 100"}
A("wh_silke", *front("wh_h2"), 2); A("wh_fiete", 96, 84, 4); A("wh_gerrit", *m.size("wh_bollard") and (133, 171), 2); A("wh_alma", 125, 171, 2)
A("wh_wiebke", *P("wh_loft", 4, 3), 4, **SAIL); A("wh_jorin", *P("wh_smoke", 5, 8), 4, **SAIL); A("wh_hein", *P("wh_smoke", 5, 5), 2)
A("wh_onno", 149, 152, 2); A("wh_meta", *P("wh_inn", 5, 2), 2); A("wh_pieter", *P("wh_chandler", 6, 3), 2); A("wh_beeke", *P("wh_doctor", 6, 2), 2); A("wh_ruud", 69, 169, 6); A("wh_ulfert", 250, 76, 0)
for k, v in STALLS.items(): A(k, *v["sell"][:2], v["sell"][2])
A("wh_watch1", 143, 61, 6); A("wh_watch2", 145, 153, 2); A("wh_watch3", 128, 90, 2)
for i, (x, y) in enumerate(((120, 88), (141, 103), (102, 91), (170, 93), (74, 154), (84, 152), (180, 120), (130, 100)), 1): A("wh_folk%d" % i, x, y, 2, wander=3)
A("wh_kid1", 128, 104, 1, wander=5); A("wh_kid2", 130, 105, 3, wander=5)
HOME = {"wh_antje": "wh_h8", "wh_klaas": "wh_h8", "wh_momme": "wh_h7", "wh_grietje": "wh_h5"}; STAND = [(144, 156), (142, 158), (139, 163), (147, 158)]
for (k, h), c, s_ in zip(HOME.items(), COCK, STAND): A(k, *s_, 2, ebb={"at": list(c), "home": list(s_), "door": list(front(h, 1))})
LURK = [near_bed(x, y, -.6, .9, 6) for x, y in ((104, 252), (98, 253), (108, 247))]; print("lurkers", LURK)
for i, t in enumerate(LURK, 1): A("wh_lurker", *t, 2, id="wh_lurker%d" % i)

# ---------------------------------------------------------------- what they do all day
def b_(h, n): return list(BEDS[h][n])
def s_(h, n): return list(SEATS[h][n])
DAYS = {"wh_silke": [[5.5, "post"], [12, "seat", *s_("wh_h2", 0)], [13, "post"], [16, "stand", 147, 156, 2], [18.5, "seat", *s_("wh_h2", 0)], [21.5, "sleep", *b_("wh_h2", 0)]],
        "wh_fiete": [[7, "post"], [12.1, "seat", *s_("wh_h2", 1)], [13, "stroll", 96, 88, 4], [18.6, "seat", *s_("wh_h2", 1)], [20, "sleep", *b_("wh_h2", 2)]],
        "wh_gerrit": {"quest('wh_salvage') == 100": [[6, "seat", 125, 170], [21, "sleep", *b_("wh_h1", 0)]], "": [[5, "seat", 133, 170], [21, "sleep", *b_("wh_h1", 0)]]},
        "wh_alma": {"quest('wh_salvage') == 100": [[6, "stand", 126, 171, 2], [21, "sleep", *b_("wh_h6", 0)]], "": [[5, "seat", 125, 170], [21, "sleep", *b_("wh_h6", 0)]]},
        "wh_wiebke": [[2.5, "sleep", *b_("wh_loft", 0)], [7, "post"], [18, "seat", *s_("wh_h1", 0)], [19.5, "post"], [22.4, "inside", 126, 195, 127, 190]],      # aboard the Marlin, if the sea lets her
        "wh_jorin": [[2.6, "sleep", *b_("wh_h6", 1)], [7.5, "post"], [18, "seat", *s_("wh_h6", 0)], [19.6, "post"], [22.6, "inside", 127, 195, 127, 190]], "wh_hein": [[6, "post"], [21, "seat", *s_("wh_inn", 0)], [23.5, "sleep", *b_("wh_h7", 0)]],
        "wh_onno": [[5, "post"], [10, "guard", [[151, 160, 2], [152, 190, 2], [152, 222, 2], [150, 234, 2], [152, 190, 6]]], [13, "post"], [20, "seat", *s_("wh_h8", 0)], [22, "sleep", *b_("wh_h8", 0)]],
        "wh_meta": [[7, "post"], [0.5, "sleep", *b_("wh_inn", 2)]][::-1], "wh_pieter": [[7, "post"], [19.5, "seat", *s_("wh_h5", 0)], [22, "sleep", *b_("wh_h5", 0)]], "wh_beeke": [[7, "post"], [20, "seat", *s_("wh_inn", 3)], [22, "post"], [23.2, "sleep", *P("wh_doctor", 4, 1)]],
        "wh_geske": [[6, "sell", *STALLS["wh_geske"]["sell"]], [19, "seat", *s_("wh_h8", 1)], [21.5, "sleep", *b_("wh_h8", 1)]], "wh_ruud": [[6, "seat", 67, 169], [8, "post"], [19, "seat", *s_("wh_inn", 6)], [22.5, "sleep", *b_("wh_h4", 0)]],
        "wh_ulfert": [[6, "post"], [12, "seat", 242, 77], [13.5, "post"], [17, "stroll", 244, 66, 6], [20, "seat", *s_("wh_inn", 7)], [22, "inside", 232, 78, 232, 74]],
        "wh_watch1": [[6, "post"], [18, "seat", *s_("wh_h3", 0)], [21, "sleep", *b_("wh_h3", 0)]], "wh_watch2": [[2, "sleep", *b_("wh_h3", 1)], [9, "guard", [[150, 152], [137, 120], [137, 90], [170, 88], [215, 88], [190, 110], [145, 120]]]],
        "wh_watch3": [[6, "sleep", *b_("wh_h3", 2)], [13, "post"], [18, "stand", 143, 61, 6]]}
FB = [("wh_h7", 1), ("wh_h7", 2), ("wh_h5", 1), ("wh_h5", 2), ("wh_h4", 1), ("wh_h4", 2), ("wh_h8", 2), ("wh_h4", 3)]; PUB = [1, 2, 4, 5, 8, 9]
for i, (h, n) in enumerate(FB, 1):
    e = .07 * i; DAYS["wh_folk%d" % i] = [[round(6.3 + e, 2), "post"], [round((12, 11, 9, 12)[i % 4] + e, 2), "browse", FRONTS[i % 8:] + FRONTS[:i % 8]] if i % 4 < 3 else [round(12 + e, 2), "stroll", 120, 90, 5], [round(14 + e, 2), "post"], [round(18.5 + e, 2), "seat", *s_("wh_inn", PUB[i % 6])] if i % 4 != 3 else [round(18.5 + e, 2), "seat", 144, 113], [round(21.3 + 2 * e, 2), "sleep", *b_(h, n)]]
for i, k in enumerate(("wh_kid1", "wh_kid2")): DAYS[k] = [[7.5, "post"], [13, "stroll", 150, 158 - 4 * i, 5], [16, "stroll", 132 + 4 * i, 92, 6], [20.2, "inside", *front("wh_h5" if i else "wh_h7", 1), *P("wh_h5" if i else "wh_h7", 2, 2)]]
for i, (k, h, seat) in enumerate((("wh_fokke", 9, 10), ("wh_trine", 7.5, 11), ("wh_tine", 8, 3))):      # the other three: the counter, a seat in the inn, and a mattress
    DAYS[k] = [[h, "sell", *STALLS[k]["sell"]], [18 + .2 * i, "stroll", 150 - 12 * i, 100 - 6 * i, 4], [21.5 + .2 * i, "inside", *front("wh_h%d" % (4 + i), 1), *P("wh_h%d" % (4 + i), 2, 2)]]
DAYS["wh_meta"] = [[1, "sleep", *b_("wh_inn", 2)], [7, "post"]]
# the man who goes out to the Platform Nordstern, his boat, and the bench of a woman who may come back with him
m.prop("dm_row_b_x", 231, 127, name="The Trude", desc="Nine metres of boat, and four of them are patches. An engine off a lawnmower, a lamp on the stern that isn't lit, and a parcel in newspaper under the thwart.", id="wh_trude", float=.22)
m.actor("ns_focko", 235, 124, id="ns_focko", face=2, wander=0); m.actor("ns_ruta_quay", 108, 86, id="ns_ruta_quay", face=2, wander=0, **{"if": "flag('ns_ruta_gone')"})
DAYS["ns_focko"] = [[5, "post"], [22, "stroll", 239, 123, 2]]; DAYS["ns_ruta_quay"] = [[7, "seat", 108, 85], [21, "stand", 110, 87, 2], [23, "seat", 108, 85]]
for i, (nm, x, y) in enumerate((("ALBERS", 254, 57), ("BRODERSEN", 254, 59), ("CORDES", 254, 61), ("DIRKS", 254, 63), ("EHLERS", 254, 65), ("FOLKERTS", 254, 67), ("GERDES", 256, 58), ("HINRICHS", 256, 60), ("IHNEN", 256, 62), ("JANSEN", 256, 64), ("BEHRENS, PILOT", 256, 66))):
    m.prop("wh_oar_" + "abc"[i % 3], x, y, id="ns_oar%d" % i, name=nm, desc="A brass tag, the letters gone soft. NORDSTERN." if i < 10 else "A brass tag. He went down to them.", solid=False, **{"if": "flag('ns_eleven_done')"})
for i, (x, y) in enumerate(((163, 172), (182, 146), (206, 138))): m.actor("wh_lurker", x, y, id="ns_coast%d" % i, **{"if": "flag('ns_dark')"})      # where the next light is
maplib.daily("wrackhafen", DAYS)

# ---------------------------------------------------------------- dunes
m.scatter(["tree_pine_green", "tree_pine_green", "tree_birch_green", "tree_dead_forked"], 60, rect=(226, 0, 62, 56), floors=["grass_lush", "grass_dry", "moss", "sand"])
m.scatter(["tree_pine_green", "bush_sloe_green", "tree_birch_green"], 46, rect=(0, 0, 131, 22), floors=["grass_lush", "sand"]); m.scatter(["tree_pine_green", "bush_sloe_green"], 30, rect=(142, 0, 78, 20), floors=["grass_lush", "sand"])
m.scatter(["bush_rosehip_green", "bush_sloe_green", "g_grass", "bush_bramble"], 70, rect=(222, 0, 66, 88), floors=["grass_lush", "grass_dry", "moss"]); m.scatter(["g_grass", "bush_rosehip_green"], 24, rect=(46, 60, 176, 20), floors=["grass_lush", "grass_dry"])

# ---------------------------------------------------------------- ways in and out
m.exit(133, 0, 8, 1); m.spawn("default", 136, 60); m.spawn("from_world", 137, 4); m.exit(289, 86, 1, 4); m.spawn("from_east", 285, 88); m.spawn("from_rig", 237, 123)

# what can be reached, and when
def reach(level):
    b = m.blocked(); q = [tuple(m.spawns["default"])]; seen = set(q)
    while q:
        x, y = q.pop(); o = y & 1
        for a, c in ((x + 1, y), (x - 1, y), (x - 1 + o, y - 1), (x + o, y - 1), (x - 1 + o, y + 1), (x + o, y + 1)):
            if m.inside(a, c) and not b[c][a] and (a, c) not in seen and (depth_ok(a, c, level) or any(r[0] <= a < r[0] + r[2] and r[1] <= c < r[1] + r[3] for r in DECKS)): seen.add((a, c)); q.append((a, c))
    return seen
if "--flood" in sys.argv:
    for lv in (-.2, .16, .4, .7, 1.0, 1.5, 1.88):
        s = reach(lv); print("%5.2f m: %6d tiles, the Mole %s, Brutus %s, head of the jetty %s" % (lv, len(s), (212, 211) in s, (214, 167) in s, (151, 230) in s))
m.validate(); m.save()
if "--ascii" in sys.argv:
    for y in range(0, H, 4): print("".join(rows[y][x] for x in range(0, W, 2)))
