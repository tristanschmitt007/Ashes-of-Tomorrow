"""Platform Nordstern, seen from below: the flats with the rig that the storm of '81 set down on them, and the strip of coast one comes from.
Run: ~/tools/venv/bin/python tools/maps/nordstern.py [--ascii]      -> data/maps/platform_nordstern.json
Layout (tiles; +x = screen right-down, +y = screen left-down): land x < 26 along the back edge in the west, the salvagers' camp on it in the south; the marked way goes from (26, 84) over two channels
with a ford each to leg one at (119, 97). The middle of the rig is (146, 78), its box x 110-182, y 50-106, fourteen metres up; its legs stand at (119, 97), (119, 59), (173, 59), (173, 97).
What the sea does here: scripts/world/ext/tide.gd. What hangs over it all: scripts/world/ext/rig.gd. Inside and on top: nordstern_in.py, nordstern_top.py."""
import sys, os, random, math
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
for f in ("sand_wet", "swamp_mud", "grass_lush", "moss"):
    if f not in maplib.FLOORS and len(maplib.FLOORS) < 26: maplib.FLOORS.append(f)
W, H = 216, 156; CX, CY = 146, 78; LEG = {1: (119, 97), 2: (119, 59), 3: (173, 59), 4: (173, 97)}
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("platform_nordstern", "Platform Nordstern", W, H, floor="sand", music="wasteland", amb="wind", region="drowned_coast", biome="coast", weather=["overcast", "fog", "rain", "overcast", "clear", "storm"], spawn_face=0,
        border_force={"w": "trees"}, on_enter=["shells()"],
        first_enter=["show_text('The star in the wrong place', 'At night one has seen it from as far as Wrackhafen: a star that stands too low, and flickers, and never sets.\\n\\nNow you see what it is standing on. Seventy metres of steel, on four legs as thick as houses. It was somewhere else once, out where the water is deep. The storm of eighty-one pulled it loose and pushed it in front of itself until the sand stopped it, and there it stands, with one leg in a hole, leaning a little, like somebody listening.\\n\\nOn a long arm at the high corner of it a flame is burning. One can hear it from here.')", "discover('platform_nordstern')"])
m.rng = random.Random(81047); R = m.rng
# ---------------------------------------------------------------- the height of the bed
yy, xx = np.mgrid[0:H, 0:W] + .5
def field(step, seed):
    r = np.random.RandomState(seed).rand(H // step + 3, W // step + 3); y, x = yy / step, xx / step; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (r[i, j] * (1 - fx) + r[i, j + 1] * fx) * (1 - fy) + (r[i + 1, j] * (1 - fx) + r[i + 1, j + 1] * fx) * fy
def dist_to(line):
    d = np.full((H, W), 1e9); t = np.zeros((H, W)); ln = [math.dist(a, b) for a, b in zip(line, line[1:])]; tot = sum(ln); run = 0
    for (x0, y0), (x1, y1), l in zip(line, line[1:], ln):
        u = np.clip(((xx - x0) * (x1 - x0) + (yy - y0) * (y1 - y0)) / l ** 2, 0, 1); q = np.hypot(xx - x0 - u * (x1 - x0), yy - y0 - u * (y1 - y0)); k = q < d; d[k] = q[k]; t[k] = ((run + u * l) / tot)[k]; run += l
    return d, t
shore = 26 + 5 * np.sin(yy / 21.0) + 3 * np.sin(yy / 9.0 + 1) - np.clip((yy - 88) / 12, 0, 1) * -4; D = xx - shore + (field(11, 5) - .5) * 5
bed = np.interp(D, [-8, 0, 5, 12, 26, 60, 110, 190], [2.6, 1.92, 1.42, 1.0, .66, .42, .34, .30]) + np.clip(D / 20, 0, 1) * ((field(17, 1) - .5) * .30 + (field(6, 2) - .5) * .16)
edge = np.minimum(np.minimum(yy, H - yy), W - xx) + np.clip(44 - xx, 0, 99) * 1.6 + (field(12, 8) - .5) * 7; bed = np.minimum(bed, np.interp(edge, [0, 9, 17, 25, 30], [-1.2, -.75, -.1, .28, 9]))      # the bank ends, and then it is the sea
FORD = [(62, 85), (95, 91)]; ford = np.min([np.hypot(xx - a, yy - b) for a, b in FORD], axis=0)
for line, sd in (([(70, -4), (60, 26), (68, 52), (62, 85), (54, 112), (60, 160)], 1), ([(104, -4), (94, 24), (100, 50), (93, 72), (95, 91), (104, 118), (98, 160)], 2)):
    d, t = dist_to(line); d = d + (field(7, 20 + sd) - .5) * 2.6; u = np.abs(t - .53) * 2; w = 2.4 + 3.2 * u; k = np.clip(1 - (d / (w + 3.0)) ** 2, 0, 1); k = k * k * (3 - 2 * k)
    deep = np.minimum(bed, -.32 - .75 * u); deep = np.where(ford < 6.5, np.maximum(deep, -.20), deep); bed = bed * (1 - k) + np.minimum(bed, deep) * k
for (x, y), r, v in ((LEG[3], 15, -1.05), (LEG[1], 7, .18), (LEG[2], 8, .06), (LEG[4], 8, .05)): q = np.hypot(xx - x, yy - y); bed = np.minimum(bed, np.interp(q, [5, r, r + 4], [v, v * .4 + .15, 3]))      # the sea goes round every leg and takes the sand with it, and most of all at the third
for (x, y), r, v in (((194, 92), 9, .34), ((132, 120), 9, .36), ((80, 85), 7, .72), ((118, 108), 8, .46)): q = np.hypot(xx - x, yy - y); bed = np.where(q < r, np.maximum(bed, v - .03 * np.clip(q - 3, 0, 9)), bed)      # humps
bed = np.where(D < -3, 9, bed); bed = np.clip(bed, -1.2, 9)
# ---------------------------------------------------------------- ground
n1, n2 = field(9, 31), field(4, 32)
for y in range(H):
    for x in range(W):
        b = bed[y, x]; m.fl[y][x] = "sand" if b >= 1.75 else "sand_wet" if b > -.05 else "swamp_mud"
        if .9 < b <= 1.75 and n1[y, x] + .4 * n2[y, x] > .92: m.fl[y][x] = "gravel"
        if .2 < b < .8 and n1[y, x] * .7 + n2[y, x] * .5 > .90: m.fl[y][x] = "swamp_mud"
m.patches("grass_lush", 30, 2, 5, rect=(0, 0, 24, H), only=["sand"]); m.patches("grass_dry", 22, 1.5, 4, rect=(0, 0, 26, H), only=["sand"]); m.patches("moss", 8, 1.5, 2.6, rect=(0, 0, 20, H), only=["grass_lush"])
m.road([(0, 78), (12, 79), (24, 83)], "gravel", 4); m.road([(13, 80), (15, 94), (16, 104)], "dirt", 2)
# ---------------------------------------------------------------- the tide, the rig
m.meta["tide"] = {"rows": ["".join("~" if bed[y, x] >= 2.0 else chr(97 + max(0, min(25, round((bed[y, x] + 1.2) / .15)))) for x in range(W)) for y in range(H)], "decks": [], "bell": False,
                  "ashore": "The water has you by the knees, and then by the belt, and then it stops asking. You go where it goes. When you can stand again it's on dry sand, with your boots full, and the flame is where it always was, a long way out."}
LOW = "flag('ns_low') or flag('ns_salv')"
m.meta["lean"] = 0
m.meta["rig"] = {"whole": {"pic": "np_full", "x": CX, "y": CY, "drop": 14, "box": [CX - 36, CY - 28, 72, 56], "alt": "flag('ns_dropped')"}, "rope": {"x": 193.9, "y": 92.05, "from": 21.0, "to": 2.9, "if": "flag('ns_dropped')"},
                 "flares": [{"id": "ns", "x": 186.6, "y": 45.4, "h": 26.2, "size": 7.5, "r": 62, "if": "not flag('ns_dark') and not flag('ns_burnt')", "low": LOW}]}
BL = m.blocked(); OCC = set()
def sea_ok(x, y, lo, hi): return m.inside(x, y) and lo <= bed[y, x] <= hi and not BL[y][x]
def put(n, x, y, r=0, **kw):
    w, h = m.size(n, r)
    if not kw.get("flat") and kw.get("solid", True): bad = [(a, b) for a in range(x, x + w) for b in range(y, y + h) if (a, b) in OCC or not m.inside(a, b)]; bad and print("  ! in the way:", n, x, y, bad[:3])
    if not kw.get("flat"): OCC.update((a, b) for a in range(x, x + w) for b in range(y, y + h))
    return m.prop(n, x, y, r, **kw)
def light(x, y, c="#ffd09a", r=6, e=.9, fl=.05, z=2.2): m.light(x, y, c, r, e, fl, z)
LEGS = {1: "Leg one. It stands straight, as far as anything does here. A ladder goes up its front inside a cage, and the rungs are bright in the middle from one pair of boots.", 2: "Leg two. The ship that hit it in '81 isn't here any more. The hole is.", 3: "Leg three. It stands in a hole of its own making, full of black water, even now. The plates hum when the wind is in the west. That's the wind.", 4: "Leg four. It carries the crane, and it looks as if it had been told so once and has been doing it ever since."}
for n, (x, y) in LEG.items():
    m.prop("np_leg_%d" % n, x - 5, y - 5, id="np_leg%d" % n, solid=False, bed=float(round(max(bed[y + 5, x], -1.2), 2)), name="Leg %s" % ("one", "two", "three", "four")[n - 1], desc=LEGS[n])
    for j in range(-5, 5):
        for i in range(-5, 5):
            if math.hypot(i + .5, j + .5) < 4.75: m.block(x + i, y + j, 1, 1, 1); OCC.add((x + i, y + j))
put("np_stage", 115, 102, id="np_stage", name="The landing at leg one", desc="A grating on four posts, tyres for boats, a brass bell, a stair down into the sand. From here the good ladder goes up. Somebody has painted on the lowest step, in white: WIPE YOUR FEET.", to="map:nordstern_machine:leg1", bed=.3)
m.exit(122, 62, 2, 2, to="map:nordstern_legs:hole", name="Into leg two", **{"if": "sea() < .55", "else": [say("The hole is under water. Something inside it breathes in when the swell goes out.", "bad")]}); m.keep.update((x, y) for x in range(120, 127) for y in range(60, 68))
light(119, 104, "#ffc878", 7, .9, .06, 4.5)
put("np_cage", 78, 83, id="np_cage", name="The refuge", use="tide('wait')", bed=.6, desc="A box on four poles, with a ladder and a roof. On the board it says: IF YOU ARE READING THIS FROM INSIDE, YOU LEFT TOO LATE. Somebody has scratched below it: six hours is not long. You can hear her from here.")
m.prop("np_tail", 130, 117, id="np_tail", name="The tail of a helicopter", solid=True, bed=.3, desc="It came down here, and the rest of it stayed up there on the deck. The rotor is stuck in the sand like a toy windmill. NORTH SEA HELICOPTERS. WE ALWAYS COME BACK.")
# ---------------------------------------------------------------- the way, and what stands beside it
WAY = [(25, 83), (44, 82), (62, 85), (78, 88), (95, 91), (110, 106), (116, 110)]; W_ = set()
for (x0, y0), (x1, y1) in zip(WAY, WAY[1:]):
    n = int(math.dist((x0, y0), (x1, y1)))
    for i in range(n + 1): W_.update((int(x0 + (x1 - x0) * i / n) + a, int(y0 + (y1 - y0) * i / n) + b) for a in (-1, 0, 1) for b in (-1, 0, 1))
run = 0
for (x0, y0), (x1, y1) in zip(WAY, WAY[1:]):
    d = math.dist((x0, y0), (x1, y1)); ux, uy = (x1 - x0) / d, (y1 - y0) / d
    for i in range(5, int(d), 8):
        x, y = int(x0 + ux * i - uy * 2.4), int(y0 + uy * i + ux * 2.4)
        if (x, y) not in OCC: m.prop("wh_withy", x, y, solid=False, name="A withy", desc="Birch, stuck in the mud with the twigs up. One walks from one to the next. There's a bit of red wool on every one, so that it's clear who put it there."); OCC.add((x, y))
for a, b in FORD:
    for u, v in ((-3, -2), (-3, 2), (3, -2), (3, 2)): (a + u, b + v) not in OCC and m.prop("wh_withy", a + u, b + v, solid=False, name="Two withies", desc="Where there are two, there's a channel, and here one can get through it, if one doesn't stand about.")
put("wh_sign", 20, 86, id="ns_board", name="The board", dialogue="ns_tideboard", desc="A board with a little roof, and a slate under it. PLATFORM NORDSTERN. WALKING HOURS."); m.prop("wh_gauge", 31, 86, solid=False, name="A gauge", bed=1.0, desc="White and red. The red goes up to a metre above your head.")
put("bench", 21, 77, view=True, name="A bench", desc="It looks out at the rig. In the back of it: FOR MY MOTHER, WHO LIKED TO WAIT."); light(23, 85, "#ffc878", 5, .8, .05, 2.6); put("wh_lamp", 24, 87, name="Lamp", desc="It's filled. Somebody comes over at low water to do it, and goes back again.", light=dict(color="#ffc878", r=7, e=.9, flicker=.05, z=3.0))
# ---------------------------------------------------------------- the salvagers, on the dry end of things: tents with their backs to the trees, the fire before them, the tools by the cart
GONE = "(num('ns_dark_day') > 0 and day() > num('ns_dark_day'))"      # they pack up the morning after
ALL = {"if": "not " + GONE}
for i, y in enumerate((99, 103)): put("tent", 9, y, name="Tent", desc=("Two of them sleep here.", "One bed made, and somebody's boots beside it, size forty-six. He didn't go in his good ones.")[i], **ALL)
put("campfire", 14, 102, id="ns_fire", name="Campfire", **ALL); put("bench", 13, 100, name="Plank", **ALL); put("bench", 13, 104, name="Plank", **ALL)
put("w_gasbottle", 19, 104, name="Oxygen", desc="Twelve bottles, and eleven of them are full. She's counted them.", **ALL) if "w_gasbottle" in maplib.PROPS else put("barrel", 19, 104, name="Oxygen", **ALL)
put("crate_large", 19, 101, name="Cutting gear", desc="Torches, hoses, chains. On the lid: KROL AND CREW, EVERYTHING COMES APART.", **ALL); m.container("toolbox", 19, 103, loot="ns_tools", name="Tool chest", desc="Everything in it is the wrong size but one.", use=["set_hostile('ns_krol')", say("\"Oi!\"", "bad")], **ALL) if "toolbox" in maplib.PROPS else None
put("wh_sledge", 21, 99, name="A sledge", desc="For the mud. It has had steel on it, and it has had Joost on it.", **ALL); put("wh_skiff_a_y", 24, 102, name="Their boat", desc="It floats. They've drawn lots over who has to sit at the back.", **ALL)
m.actor("ns_krol", 16, 101, id="ns_krol", face=0, **ALL); m.actor("ns_joost", 13, 101, id="ns_joost", face=1, **ALL); m.actor("ns_pim", 20, 97, id="ns_pim", wander=2, face=0, **ALL); m.actor("ns_wim", 15, 105, id="ns_wim_shore", face=6, **{"if": "flag('ns_wim_home') and not " + GONE})
# ---------------------------------------------------------------- what the sea has left
SO = {(x, y) for q in m.props if "prop" in q for x in range(q["x"] - 1, q["x"] + m.size(q["prop"])[0] + 1) for y in range(q["y"] - 1, q["y"] + m.size(q["prop"])[1] + 1)} | W_ | OCC
def lay(n, k, lo, hi, rect, **kw):
    w, h = m.size(n); c = 0
    for _ in range(5000):
        if c == k: break
        x, y = R.randrange(rect[0], rect[0] + rect[2]), R.randrange(rect[1], rect[1] + rect[3]); T = [(a, b) for a in range(x, x + w) for b in range(y, y + h)]
        if all(sea_ok(a, b, lo, hi) and (a, b) not in SO for a, b in T): m.prop(n, x, y, flat=n in ("wh_mussels", "wh_wrack"), **kw); SO.update((a + i, b + j) for a, b in T for i in (-2, 0, 2) for j in (-2, 0, 2)); c += 1
    if c < k: print("  only", c, "of", k, n)
lay("wh_mussels", 30, .1, .75, (30, 14, 180, 128), solid=False, name="Mussels", desc="They shut as you come, all of them, like a street."); lay("wh_wrack", 12, 1.45, 2.3, (16, 4, 40, 148), solid=False, name="Wrack", desc="Weed, cork, a green bottle with no letter in it.")
lay("wh_ribs", 2, .1, .8, (30, 90, 90, 50), name="Ribs of a ship", desc="The sand lets her out for some years, and takes her in again."); lay("rock_small", 10, .8, 1.6, (22, 4, 24, 148), name="Stone")
def crate(n, x, y, nm, d, **kw):
    c = [(a, b) for a in range(x - 12, x + 13) for b in range(y - 12, y + 13) if all(sea_ok(a + i, b + j, .12, .95) and (a + i, b + j) not in SO for i in (0, 1) for j in (0, 1))]
    if not c: print("  no room for", nm); return
    x, y = min(c, key=lambda t: math.hypot(t[0] - x, t[1] - y)); SO.update((x + i, y + j) for i in (-1, 0, 1, 2) for j in (-1, 0, 1, 2)); m.container(n, x, y, loot="ns_drift", name=nm, desc=d, **kw); print("loot", nm, x, y, round(float(bed[y, x]), 2))
crate("crate", 140, 88, "A crate under the rig", "NORDSTERN, GALLEY. It fell off in '81 and has been waiting to be picked up."); crate("footlocker", 128, 74, "A seaman's chest", "M. HINRICHS. Inside the lid somebody has pasted a picture of a cow."); crate("crate", 158, 104, "A crate under the rig", "DRILL BITS, HANDLE WITH CARE. Somebody has handled it from twenty metres.")
crate("w_trunk_duffel", 46, 64, "A sea bag", "Tied with a knot that somebody was proud of."); crate("crate", 182, 112, "A crate under the crane", "It was the first thing that slipped. Nobody was hurt. That's what they said of it."); crate("scrap_pile", 84, 112, "Flotsam", "A door, a winch, half a radio. The sea has sorted it by weight.")
m.prop("be_box_a_x", 191, 91, id="ns_box", bed=.34, name="The container", desc="It hung on that hook for sixteen years, and now it lies here with its doors open, as if it had only been waiting for a good reason.", container={"items": [["diesel_can", 1]] if "diesel_can" in maplib.PROPS else [], "loot": "ns_box"}, **{"if": "flag('ns_dropped')"}) if "be_box_a_x" in maplib.PROPS else None
x, y = 92, 124; m.kit("wf_wren_0", x, y, id="ns_boat4", pave=None, inside=False)["hull"].update(name="Lifeboat four", desc="She lies on her side with her keel to the rig. NORDSTERN 4, 24 PERSONS. All the blankets are still folded.", text="Lifeboat four. She was launched: the falls are cut, not run out. In the locker under the thwart lies a tin with the boat list. Twenty-four names, and behind twenty-three of them there's a tick. The last one says *O. Behrens*, and somebody has written behind it: *went back for the others.*", use=["set_flag('ns_boatlist')"])
x, y = min(((a, b) for a in range(150, 196) for b in range(40, 90) if sea_ok(a, b, .05, .55) and (a, b) not in SO), key=lambda t: math.hypot(t[0] - 166, t[1] - 68)); SO.add((x, y)); print("drain of leg three", x, y, round(float(bed[y, x]), 2))
m.prop("valve_wheel", x, y, id="ns_drain3", name="DRAIN, LEG 3", dialogue="ns_leg3", bed=float(round(bed[y, x], 2)), desc="A stub of pipe that comes up out of the sand, with a wheel on it that no longer turns. It ends at the height of an ear.")
# ---------------------------------------------------------------- whoever lives down there
for i, (x, y) in enumerate(((170, 71), (184, 62), (100, 46), (62, 44))):
    c = min(((a, b) for a in range(x - 12, x + 13) for b in range(y - 12, y + 13) if sea_ok(a, b, -1.1, -.30)), key=lambda t: math.hypot(t[0] - x, t[1] - y)); m.actor("ns_lurker", *c, id="ns_lurk%d" % i, wander=2, **{"if": "not flag('ns_burnt') and not flag('ns_gone') and not flag('ns_cleared')"})
m.spawn("from_world", 5, 79); m.spawn("default", 5, 79); m.spawn("stage", 118, 111); m.spawn("hole", 125, 65)
m.exit(0, 74, 2, 9, name="Back to the coast road")
if __name__ == "__main__":
    import json
    lvl = lambda t: .82 + (.86 + .2 * math.cos(2 * math.pi * (t - 2880) / 21263)) * math.cos(2 * math.pi * (t - 250) / 745)
    def walk(lv):
        B = m.blocked(); seen = {(24, 83)}; q = [(24, 83)]
        while q:
            x, y = q.pop()
            for t in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if t not in seen and m.inside(*t) and not B[t[1]][t[0]] and lv - bed[t[1], t[0]] <= .42: seen.add(t); q.append(t)
        return [(118, 110) in seen, (124, 64) in seen, (190, 93) in seen, (131, 124) in seen]
    for lv in (0, .1, .2, .22, .3, .45, .6): print("sea", lv, "leg one, the hole, the container, the tail:", walk(lv))
    print("minutes a tide one can walk it: day 1 %d, day 8 %d" % tuple(sum(lvl(d * 1440 + t) <= .22 for t in range(745)) for d in (0, 9)))
    m.save()
