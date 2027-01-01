"""Talsperre Kaltwasser, the crest: a dam of 1934 with its lake on one side and twenty-five metres of air on the other (scripts/world/ext/dam.gd).
Run: ~/tools/venv/bin/python tools/maps/talsperre.py      -> data/maps/talsperre_kaltwasser.json (people and talk: data/*/kaltwasser.json)
Layout (tiles; +x = screen right-down, +y = screen left-down):
  the lake y 0-57 between the left bank (x < 44) and the right bank (x > 158); the drowned village of Kaltwasser round (62, 28)
  the crest x 40-159, y 58-65, in ten pieces of 12 m: plain, plain, gate I (x 70), gate II (82), plain, plain, gate III (118), gate IV (130), plain, plain;
    the control house on a terrace in the lake, x 90-109, y 48-57
  left bank: the wardens' houses, the transformer, the cable car (x 35-42, y 86-91), all of it ends in the air at x = 44 and y = 102
  right bank: the road tunnel (175, 41), the way in; the Directorate's camp; rock behind it, a wood to the east, all of it ends at x = 204 and y = 102
What lies at (x, y) in tools/maps/talsperre_fuss.py lies at (x + 24, y + 64) here, twenty-five metres down.
States: flag('kw_truth') = the lake has been let down and the lamps are out; kw_fixed; kw_ruhl = the Directorate holds the wall; kw_drowned = all gates stand open."""
import sys, os, random, math
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map, KIT
for f in ("alpine_rock", "snow", "moss", "forest_floor", "swamp_mud", "leaf_litter"):
    if f not in maplib.FLOORS and len(maplib.FLOORS) < 26: maplib.FLOORS.append(f)
W, H, EDGE, RIGHT = 216, 116, 102, 204
LOW = "flag('kw_truth') or flag('kw_drowned')"; FULL = "not (%s)" % LOW; LAMPS = "not (flag('kw_truth') or flag('kw_drowned'))"; WARDENS = "not flag('kw_ruhl') and not flag('kw_drowned')"
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("talsperre_kaltwasser", "Talsperre Kaltwasser", W, H, floor="", music="wasteland", amb="wind", region="alpine_vaults", biome="mountains",
        weather=["overcast", "clear", "snow", "fog", "overcast", "clear"], spawn_face=2, border_force={"n": "alp", "w": "alp"}, border_gap={"n": [150, 260], "w": [EDGE - 4, 200]}, on_enter=["shells()"],
        first_enter=["show_text('Kaltwasser', 'The tunnel has been dark for eleven hundred paces. Then it lets go of you, and there is so much light that you put a hand up.\\n\\nOn the right there is a lake. On the left there is nothing at all. Between the two runs a road, eight metres wide and dead straight, and it hums. You can feel it in your teeth.\\n\\nFar down, where the nothing has a floor, three windows are lit: one red, one blue, one yellow.')", "xp(40)", "set_flag('kw_been')"])
m.rng = R = random.Random(193481)
THEFT = ["add_num('kw_pilfer', 1)", "karma_add(-1)", say("There are eleven people up here, and they count the spoons.", "dim")]
def light(x, y, c="#ffd08a", r=6, e=.9, fl=.0, z=2.5, **kw): m.light(x, y, c, r, e, fl, z, **kw)

# ---------------------------------------------------------------- land, water, air
yy, xx = np.mgrid[0:H, 0:W] + .5
def field(step, seed):
    r = np.random.RandomState(seed).rand(H // step + 3, W // step + 3); y, x = yy / step, xx / step; i, j = y.astype(int), x.astype(int); fy, fx = y - i, x - j; fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    return (r[i, j] * (1 - fx) + r[i, j + 1] * fx) * (1 - fy) + (r[i + 1, j] * (1 - fx) + r[i + 1, j + 1] * fx) * fy
left = np.interp(yy[:, 0], [0, 12, 24, 36, 46, 54, 58], [13, 16, 21, 27, 33, 40, 44]); right = np.interp(yy[:, 0], [0, 14, 28, 31, 58], [186, 190, 192, 157, 158])
n1, n2 = field(9, 3) - .5, field(4, 8) - .5
off = np.minimum(xx - left[:, None] + (n1 * 7 + n2 * 2) * np.clip((56 - yy) / 8, 0, 1), np.where(yy > 30, 99, right[:, None] - xx + n1 * 5))        # metres from the shore, out on the lake
off = np.where((yy > 30) & (xx > 150), np.minimum(off, 158 - xx), off)
bed = np.interp(off, [-2.5, 0, 3, 9, 20, 60], [2.5, 2.2, 1.5, .62, .48, -.9]) + n1 * .25
village = np.hypot((xx - 62) / 1.5, yy - 27); bed = np.where(off > 3, np.maximum(bed, np.interp(village, [0, 12, 24, 34], [.62, .55, .25, -1.1]) + n2 * .22), bed)
bed = np.where((yy > 40) & (xx > 52), np.minimum(bed, np.interp(yy, [40, 50], [.3, -1.2])), bed)                                   # it is deepest at the wall
bed = np.where(off < -2.5, 9, bed); bed = np.where((yy >= 58), 9, bed); bed = np.where(yy >= 57, 9, bed); bed = np.where((xx >= 90) & (xx < 110) & (yy >= 48), 9, bed)      # (the control house stands on a block of its own in the lake)
LAND = (bed > 5) & (yy < 58) | (yy >= 58) & (yy < EDGE) & ((xx < 44) | (xx > 156) & (xx < RIGHT)) | (yy < 58) & (xx > 158) & (xx < RIGHT) & (off < -2.5)
LAND |= (yy >= 31) & (yy < 58) & (xx > 158) & (xx < RIGHT)
WATER = (yy < 58) & ~LAND & (xx < RIGHT)
for y in range(H):
    for x in range(W):
        if LAND[y, x]: m.fl[y][x] = "alpine_rock" if field is None else "grass_dry"
        elif WATER[y, x]: m.fl[y][x] = "swamp_mud"
GROUND = ["grass_dry"]
m.patches("alpine_rock", 46, 2, 6, only=GROUND); m.patches("moss", 26, 1.5, 4, only=GROUND); m.patches("gravel", 22, 1.5, 3.5, only=GROUND); m.patches("snow", 30, 1.5, 4.5, only=["grass_dry", "alpine_rock", "moss", "gravel"])
m.patches("gravel", 9, 2, 4, rect=(30, 10, 70, 34), only=["swamp_mud"])
# the lane of the old village, which goes on where the shore road ends
m.road([(26, 50), (36, 42), (46, 35), (58, 31), (74, 27), (88, 20)], "cobble", 3); m.road([(58, 31), (56, 20), (52, 10)], "cobble", 2)
for y in range(H):                                    # (only what is under water or right at the shore keeps the old stones)
    for x in range(W):
        if m.fl[y][x] == "cobble" and R.random() < (.16 if WATER[y, x] else .30): m.fl[y][x] = "swamp_mud" if WATER[y, x] else "grass_dry"

# ---------------------------------------------------------------- the crest
m.fill(40, 58, 120, 8, "concrete"); m.fill(40, 60, 120, 4, "asphalt"); m.fill(90, 48, 20, 10, "concrete")
for _ in range(60): x, y = R.randrange(40, 160), R.randrange(58, 66); m.fl[y][x] = "concrete_cracked"
for x in range(40, 160):
    for y in range(58, 66): m.keep.add((x, y))
SEG = "abggabgdba"; X0 = 46; GATES = {"I": 70, "II": 82, "III": 118, "": 130}
face = [["ts_dn_" + c, X0 + 12 * i, 66] for i, c in enumerate(SEG)]
face += [["ts_crag_x", 50, EDGE], ["ts_crag_x", 210, EDGE]]                     # (goes on round the corner, under the next piece: no gap there)
for x in range(-10, 44, 12): face.append(["ts_crag_x", x, EDGE])
for y in (EDGE - 6, EDGE - 18, EDGE - 30): face.append(["ts_crag_y", 44, y])
for x in range(162, 210, 12): face.append(["ts_crag_x", min(x, 198), EDGE])
for y in range(EDGE - 6, -12, -12): face.append(["ts_crag_y", RIGHT, y])
WALLTEXT = dict(name="Parapet", look=None)
for x in range(40, 160, 4):
    if not (88 <= x < 112): m.prop(R.choices(("ts_par_x", "ts_par_b_x"), (9, 1))[0], x, 58)
    m.prop(R.choices(("ts_par_x", "ts_par_b_x"), (12, 1))[0], x, 65)
for y in (50, 54): m.prop("ts_par_y", 109, y)
for x in (90, 105): m.prop("ts_par_x", x, 48)
m.prop("ts_par_x", 88, 58); m.prop("ts_par_x", 109, 58)
LAMP = dict(color="#ffcf88", r=8, e=1.05, flicker=.02, z=4.6)
for x in (52, 64, 88, 112, 124, 136, 148): m.prop("ts_lamp_x", x, 59 if x not in (88, 112) else 57, name="Lamp", **{"light": LAMP, "if": LAMPS, "lit": {}})
for x in (52, 64, 124, 136, 148): m.prop("ts_lamp_x", x, 59, name="Lamp", desc="It has been switched off. On the mast hangs a small card: BACK IN SPRING.", **{"if": LOW})
NUM = {"I": "ts_num_1", "II": "ts_num_2", "III": "ts_num_3", "": "ts_num_4"}
for g, x in GATES.items():
    i = list(GATES).index(g) + 1
    m.prop("ts_tower_x", x - 2, 58, name="Gate tower %s" % (g or "without a number"), id="kw_tower%d" % i, lit={"from": 16, "to": 23} if g else {"from": 0, "to": 0}, dialogue="kw_tower%d" % i)
    m.prop(NUM[g], x, 62, solid=False, lift=.45)
    light(x - 2, 62, "#ffb060", 4, .8, .03, 2.2)
m.prop("ts_control", 93, 50, id="kw_house", name="Control house", desc="A ground floor of concrete, and on top of it a room of glass. Somebody is standing up there with their back to you, looking at the lake.", to="map:kaltwasser_wall:control", lit={})
light(100, 58, "#ffd08a", 7, 1.0, .0, 3.0, always=False); light(104, 54, "#b8ffd0", 5, .6, .0, 5.0)
m.prop("notice_board", 95, 59, name="Notice board", dialogue="kw_board", id="kw_board"); m.prop("bench", 103, 59, view=True, name="Bench", desc="It faces the lake. On the other side there is a better view, and nobody has ever put a bench there.")
m.prop("sign_post", 112, 59, name="Lake gauge", dialogue="kw_gauge", id="kw_gauge")
m.prop("dr_bench_x", 78, 64, name="Tool bench", desc="A grease gun, a hammer with a brass head, a tin of tea. Everything has its outline painted under it."); m.prop("w_toolbox", 76, 64, name="Toolbox", solid=True)
m.prop("crate", 146, 64, name="Grit", desc="Ashes and gravel, for the ice."); m.prop("crate", 147, 64, name="Grit", desc="Ashes and gravel, for the ice."); m.prop("barrel", 56, 64, name="Tar", desc="For the joints. They are done every summer, all of them, on one's knees.")

# ---------------------------------------------------------------- left bank: the wardens
m.fill(30, 58, 14, 8, "gravel"); m.road([(42, 62), (28, 62), (26, 66), (26, 96)], "gravel", 4); m.road([(26, 90), (36, 90)], "gravel", 3); m.road([(28, 60), (27, 52), (27, 49)], "gravel", 3); m.road([(26, 74), (14, 74)], "gravel", 2); m.road([(26, 92), (15, 92)], "gravel", 2)
LIT = {"from": 16.5, "to": 22.5, "morning": [5.5, 8]}
def house(kid, x, y, id, name, enter=None, lit=LIT):
    o = KIT[kid]["org"]; S = m.kit(kid, x + o[0], y + o[1], id=id, name=name, pave="gravel", enter=enter, lit=dict(lit)); S["P"] = lambda p, a, b, r=0, **kw: m.prop(p, x + a, y + b, r, **kw); S["C"] = lambda p, a, b, r=0, **kw: m.container(p, x + a, y + b, r=r, **kw)
    q = KIT[kid]["inner"][0]; light(x + q[0] + q[2] // 2, y + q[1] + q[3] // 2, "#ffc27a", 7, .95, .04, 2.2); return S
BED = dict(name="Bed", desc="Grey blankets, tucked in so hard that one could drop a coin on them.")
S = house("k_alder_s", 5, 61, "kw_ottla", "The Warden's house", [say("One chair at the table, one cup, one hook by the door. The radio is on, very low. It is only playing the hum.")]); P, C = S["P"], S["C"]
P("bed", 2, 5, **BED); P("rg_chair", 6, 5, name="Chair", desc="The only one in the house. It goes from the desk to the table and back, and there's a track in the boards. From here one sees the whole crest, and the lake behind it.", solid=False); P("table", 7, 5, name="Table", desc="Bread, a knife, six pencils of the same length."); P("shelf", 10, 2, name="Shelf", desc="Six log books with the same green back. The first one isn't there. It has left a gap, and the others lean into it.", id="kw_shelf")
P("desk", 5, 2, lint=False, name="The Warden's desk", dialogue="kw_drawer", id="kw_drawer"); C("footlocker", 2, 7, loot="kw_house", name="Chest", use=THEFT); P("w_barrel_stove", 11, 7, name="Stove")
S = house("k_alder_s", 5, 79, "kw_crew", "The crew house", [say("Four beds and five names on the door. They take it in turns.")]); P, C = S["P"], S["C"]
for a, b in ((5, 2), (7, 2), (2, 8)): P("bunk", a, b, **BED)
P("table", 7, 6, name="Table", desc="Cards. The joker is missing, and somebody has drawn one on a beer mat: it's the Warden."); P("chair", 6, 6, solid=False); P("chair", 9, 6, 1, solid=False); C("locker", 10, 2, loot="kw_house", name="Locker", use=THEFT); C("f_locker_green", 11, 2, loot="kw_house", lock=30, name="Locker", use=THEFT); P("stove", 2, 6, name="Stove", desc="Soup, for eleven. It has been the same soup since the autumn.")
# the boat house and the landing
m.kit("wh_tar_s", 24, 42, id="kw_boat", name="Boat house", pave="gravel", lit={"from": 17, "to": 21}); m.prop("bed", 18, 39, **BED); m.prop("wh_nets", 23, 39, name="Nets", desc="Char nets. The mesh is so fine that it looks like breath."); m.container("crate", 28, 39, loot="kw_house", name="Fish box", desc="Smoked char, in newspaper. The newspaper is from 2071.", use=THEFT); light(24, 41, "#ffc27a", 6, .9, .06, 2.0)
m.prop("dm_row_a_x", 33, 43, name="Urs Gamper's boat", desc="Flat, tarred, and patched with a road sign. NO ENTRY, it says, upside down, under the waterline.", id="kw_rowboat", **{"if": FULL}); m.prop("dm_row_a_x", 30, 44, name="Urs Gamper's boat", desc="It lies on the grass. He has turned it over and painted it. It's the first time that he has seen the bottom of it, he says, and the lake says the same.", **{"if": LOW})
m.prop("wh_rack", 29, 47, name="Drying rack") if "wh_rack" in maplib.PROPS else None
# the transformer, for the lamps up here and the heating of the gates
for x, y in ((31, 72), (31, 76)): m.prop("ts_trafo_x", x, y, name="Transformer", desc="It hums on one note. The whole place is tuned to it: people up here whistle in B flat.")
m.prop("ts_bars_x", 31, 69, name="Insulators"); m.prop("ts_pylon_y", 38, 73, name="Pylon", desc="Seventeen metres. Somebody has tied a ribbon to it, as high as they dared.")
for x in range(30, 43):
    for y in (68, 79):
        if x != 34: m.prop("fence_chain", x, y)
for y in range(69, 79): m.prop("fence_chain", 30, y, 1); m.prop("fence_chain", 43, y, 1)
m.fill(30, 68, 14, 12, "gravel"); m.prop("sign_radiation", 29, 74, name="Sign", desc="HIGH VOLTAGE. Under it, in a child's hand: *hello voltage*.") if 0 else None
# the cable car
m.fill(34, 85, 10, 8, "concrete_cracked"); m.prop("ts_cable", 35, 85, id="kw_cable", name="Cable car", desc="Two wheels as high as a man, two ropes, and a cabin for eleven. TO THE FOOT: 4 MINUTES.", dialogue="kw_cable", lit={"from": 16.5, "to": 22}); m.prop("ts_cabin_x", 41, 92, solid=False, name="The other cabin", desc="Number 2. It's only used for spare parts.") if 0 else None
light(39, 91, "#ffd08a", 7, .9, .0, 4.2); m.prop("bench", 34, 93, view=True, name="Bench", desc="For those who'd rather think about it first.")
m.prop("grave_marker", 9, 97, name="Grave", desc="ALOIS KEMPF, SECOND WARDEN. *HE SLEPT BADLY.*"); m.prop("grave_marker", 12, 98, name="Grave", desc="MARGRIT SUTER, THIRD WARDEN. *SHE COUNTED.*"); m.prop("grave_marker", 15, 97, name="Grave", desc="JOST AND VRENA SENN, FOURTH AND FIFTH. *IT HELD.*"); m.prop("grave_marker", 6, 96, name="Grave", desc="There's no name on it. Under it, very small: FIRST WARDEN. And below that, scratched with a nail by somebody else, a number: 412.", id="kw_grave1", use=["set_flag('kw_saw_412')", say("There is no name on it. FIRST WARDEN. And under that, scratched with a nail: 412.")])

# ---------------------------------------------------------------- right bank: rock, the tunnel, the Directorate
ROCK = ("cl_alp_b_x", "cl_alp_a_x")
x = 158
while x < 196: n = R.choice(ROCK); m.prop(n, x, 31, name="Rock face"); x += m.size(n)[0]
x = 156
while x < 192: n = R.choice(ROCK); m.prop(n, x, 26, lift=6.6, tint="#d9dbe2", name="Rock face"); x += m.size(n)[0]
m.prop("cl_alp_end_x", 196, 31) if m.size("cl_alp_end_x")[0] <= 8 else None
m.prop("ts_tunnel", 166, 38, name="Road tunnel", desc="KALTWASSER 1961. Eleven hundred paces to the other side, and not one lamp. Something drips in there, and keeps good time.", to="world", lit={})
m.exit(172, 41, 7, 1, name="Through the tunnel"); m.spawn("default", 175, 44); light(172, 41, "#ffc070", 7, .9, .05, 5.0); light(178, 41, "#ffc070", 7, .9, .05, 5.0)
m.fill(160, 41, 40, 1, "gravel"); m.road([(175, 41), (175, 58), (172, 62), (158, 62)], "asphalt", 6); m.road([(176, 60), (190, 66), (194, 76)], "gravel", 3); m.road([(184, 62), (198, 48), (199, 30), (197, 14)], "dirt", 2)
CAMP = "not flag('kw_ruhl_gone')"
# the camp is laid out with a ruler: a row of tents, before them the fire with its benches, and by the track the truck with what has come off it
m.fill(181, 50, 15, 9, "dirt"); m.patches("gravel", 7, 1, 2, rect=(181, 50, 15, 9), only=["dirt"])
m.fill(182, 60, 16, 5, "dirt"); m.patches("gravel", 9, 1, 2.2, rect=(182, 60, 16, 5), only=["dirt"]); m.fill(176, 65, 8, 5, "gravel"); m.patches("dirt", 4, 1, 2, rect=(176, 65, 8, 5), only=["gravel"])
for y in range(40, 80):                                     # nothing wild in the camp, on the road or in front of the tunnel
    for x in range(160, 203): m.keep.add((x, y))
for y in range(80, 96):                                     # (and no fir stands between the map table and whoever looks)
    for x in range(176, 203): m.keep.add((x, y))
for x in (182, 185, 188, 191): m.prop("tent", x, 50, name="Army tent", desc="Grey canvas, pegged out with a ruler.", **{"if": CAMP})
for x, y, r in ((187, 53, 0), (185, 55, 1), (189, 55, 1)): m.prop("bench", x, y, r, name="Bench", solid=False, desc="A plank on two ammunition boxes.", **{"if": CAMP})
m.prop("cooking_pot", 191, 56, name="Field kitchen", desc="Barley. It's Tuesday.", **{"if": CAMP})
# the post on the road: two arms of sandbags with a gap between them
for y in (58, 64): m.prop("sandbags_r", 161, y, name="Sandbags", desc="Laid by people who have been taught how.", **{"if": CAMP})
m.prop("sandbags", 162, 59, name="Sandbags", **{"if": CAMP}); m.prop("sandbags", 162, 65, name="Sandbags", **{"if": CAMP})
m.prop("banner_directorate", 163, 57, name="Banner", desc="The iron hand. It's been starched.", **{"if": CAMP}); m.prop("banner_directorate", 163, 66, name="Banner", **{"if": CAMP})
m.prop("w_floodlight", 165, 58, name="Floodlight", light=dict(color="#dfe8ff", r=9, e=1.1, flicker=.0, z=2.2), desc="It's pointed at the control house, across a hundred metres of road. It's on all night. It's meant politely.", **{"if": CAMP})
m.seats((178, 66), (180, 68), prop="rg_chair", name="Field chair", **{"if": CAMP}); m.prop("banner_directorate", 182, 67, name="Banner", **{"if": CAMP}); m.prop("rg_table", 178, 67, name="Map table", desc="Three valleys in three colours. Somebody has written numbers into them: bushels, rifles, hands.", dialogue="kw_table", id="kw_table", **{"if": CAMP}); m.prop("campfire", 187, 55, name="Camp fire", **{"if": CAMP}); m.prop("w_tow_truck", 190, 61, name="Army truck", desc="It got as far as this. Twelve mules pulled it.", **{"if": CAMP})
m.container("w_ammo_box", 187, 62, loot="kw_army", lock=45, name="Ammunition", desc="PROPERTY OF THE IRON DIRECTORATE. Counted daily.", use=["set_hostile('kw_iron')", say("\"Hey!\"", "bad")], **{"if": CAMP}); m.container("crate", 186, 62, loot="kw_army2", name="Rations", use=["set_hostile('kw_iron')", say("\"Hey!\"", "bad")], **{"if": CAMP}); m.prop("crate_large", 185, 62, name="Cement", desc="Sixty sacks, and it's the good sort. One doesn't bring that along for a visit.", **{"if": CAMP}); m.prop("crate_large", 184, 62, name="Cement", **{"if": CAMP})
m.prop("fire_barrel", 165, 64, name="Fire barrel", **{"if": CAMP}); m.prop("ts_pylon_x", 196, 88, name="Pylon", desc="The line to the Steintal goes off from here, over the ridge.")
m.prop("w_wreck_sedan", 164, 78, name="Car", desc="Somebody drove it as far as the edge and then thought better of it."); m.prop("bench", 170, 97, view=True, name="Bench", desc="It looks at the wall. Somebody has carved into the back: SHE IS BIGGER THAN US, B. R."); m.prop("bench", 180, 97, view=True, name="Bench", desc="TO SIT HERE IS FREE OF CHARGE. KRAFTWERKE KALTWASSER AG, 1936.")
# the wood behind the rock: somebody has waited here for the lake to give something back
m.prop("tent", 196, 12, name="Somebody's tent", desc="The canvas has grown green. Nobody has been here for years."); m.prop("campfire_out", 199, 14, name="Cold fire"); m.prop("grave_marker", 197, 18, name="Grave", desc="AGNES HINTER, 2064 TO 2139. *SHE WAS AT HER AUNT'S.*", id="kw_agnes", use=["set_flag('kw_agnes')", say("AGNES HINTER, 2064 TO 2139. SHE WAS AT HER AUNT'S.")])
m.container("w_chest_locked", 195, 15, items=[["kw_doll", 1], ["coin", 85], ["ammo_shells", 6]], lock=40, name="Chest", desc="Under the flysheet, wrapped in oilcloth.")
m.container("w_trunk_duffel", 200, 74, loot="kw_cache", name="Kitbag", desc="Somebody from the Directorate has buried it, and not very well. One strap sticks out. He's planning to go home.")

# ---------------------------------------------------------------- the drowned village
m.prop("ts_church_top", 60, 22, name="A belfry", desc="The top of a church, standing in the lake. The bell's still in it. The water comes up to the sill of the sound window. In the autumn it was above it.", id="kw_belfry", bed=-1, **{"if": FULL})
m.prop("ts_church", 60, 22, name="The church of Kaltwasser", desc="It was under the water from 1934 on. The door's been gone for a while. Inside there's a floor of fine grey silt without a single footprint, and a hymn board: 14, 7, 226.", id="kw_church", dialogue="kw_church", no_snow=True, **{"if": LOW})
for i, (n, x, y) in enumerate((("a_x", 48, 27), ("b_x", 66, 33), ("a_y", 72, 17), ("c_x", 42, 24), ("b_y", 79, 29), ("a_x", 50, 14), ("b_x", 82, 15), ("c_y", 69, 40), ("c_x", 90, 26), ("a_x", 60, 39))):
    m.prop("ts_drown_" + n, x, y, name="Drowned house", desc=("They took the windows out with them, and the doors, and the stove. They left the threshold: it has a hollow in it, from feet.", "A wall, a hearth, and something that was a pear tree.", "The stairs go up to a sky.", "An orchard. It has stood under water for two hundred and sixty years and hasn't rotted. It hasn't heard about it.")[i % 4], no_snow=True, **{"if": LOW})
for i, (x, y) in enumerate(((52, 31), (70, 30), (76, 25), (57, 15))): m.container(("footlocker", "crate", "w_chest_locked", "crate")[i], x, y, loot="kw_mud", name="Something in the mud", desc="It comes free with a sound like a kiss.", no_snow=True, **{"if": LOW})
m.prop("bone_pile", 86, 22, name="A cow", desc="She didn't want to go. It's in the parish book.", solid=False, no_snow=True, **{"if": LOW})

# ---------------------------------------------------------------- the dam: face, water, air
OPEN = "flag('kw_drowned')"
m.meta["dam"] = {"deep": {"drop": 25, "river": [[66, 84], [88, 84], [90, 100], [84, 120], [88, 150], [70, 150], [66, 120], [68, 100]], "open": [[84, 72, 30, 14], [100, 96, 66, 52], [40, 84, 30, 40]], "things": [["ts_power", 100.5, 78.5], ["roof:gw_cab_a_s_10x10", 117, 105], ["roof:gw_cab_b_s_10x10", 141, 103], ["roof:gw_cab_c_s_14x10", 126, 124]]},
                 "face": face, "lamps_if": LAMPS,
                 "falls": [dict(id="g%d" % (i + 1), x=x, y=66, w=9.7, top=-5.2, foot=-25, slope=.30, lean=5.0, flow=[[OPEN, 1.0]] + ([["flag('kw_truth')", .95], ["flag('kw_fixed')", .22], 0] if i == 3 else [["flag('kw_truth')", .7], .46] if i == 1 else [["flag('kw_truth')", .55], 0])) for i, x in enumerate(GATES.values())],
                 "spray": [dict(x=x + 9, y=66 + 14, r=8, e=[[OPEN, .55], .22 if i == 1 else 0]) for i, x in enumerate(GATES.values())],
                 "ropes": [[45.5, 87.2, 4.0, 57, 102, -19, .6], [45.5, 88.9, 4.0, 57, 104, -19, .8]] + [[40 + a, 75 + b, h, 198 + b * .2, 90 + a, h, 9] for a, b, h in ((0, -3.3, 12), (0, 3.3, 12), (0, 2.5, 14.5), (0, -2.5, 14.5))],
                 "bell": {"if": "quest('kw_bell') < 100 and " + FULL, "sfx": "tide_bell", "every": [50, 110], "db": -19, "at": [62, 24]}}
m.meta["voices"] = m.meta.get("voices", []) + [{"id": "weir", "amb": "weir", "x": 82, "y": 74, "db": -13, "fall": .28, "reach": 66}]        # gate II runs all year: one hears it on the crest before one sees it
m.meta["tide"] = {"steep": True, "still": [[LOW, .16], 2.2], "rows": ["".join("~" if v > 5 or (y >= 58) or xx[0][x] > RIGHT else chr(97 + int(np.clip(round((v + 1.2) / .15), 0, 24))) for x, v in enumerate(bed[y])) for y in range(H)], "decks": []}
m.meta["tide"]["decks"] = [[90, 48, 20, 10]]
m.meta["lurkers"] = {"tpl": "lake_lurker", "n": 2}          # by night, where nobody lives (scripts/world/ext/lurk.gd)

# ---------------------------------------------------------------- what grows here
TREES = ["tree_spruce_black", "tree_spruce_black", "tree_spruce", "tree_fir_wind", "tree_fir_young", "tree_fir_young_b", "tree_dead_conifer"]; SOIL = ["grass_dry", "alpine_rock", "moss", "snow"]
m.scatter(TREES, 26, rect=(0, 22, 28, 24), floors=SOIL); m.scatter(TREES, 26, rect=(0, 56, 24, 44), floors=SOIL); m.scatter(TREES, 70, rect=(186, 0, 17, 34), floors=SOIL); m.scatter(TREES, 34, rect=(160, 76, 42, 24), floors=SOIL); m.scatter(TREES, 9, rect=(192, 42, 11, 32), floors=SOIL)
m.scatter(["rock_small", "rock_large", "bush_juniper", "bush_juniper_low"], 46, rect=(0, 40, 43, 60), floors=SOIL); m.scatter(["rock_small", "rock_large", "bush_juniper", "bush_juniper_low"], 50, rect=(158, 42, 45, 58), floors=SOIL)
# ---------------------------------------------------------------- people
m.spawn("control", 100, 60); m.spawn("cable", 38, 93); m.spawn("lake", 30, 46)
A = m.actor
A("kw_ruhl", 176, 66, id="kw_ruhl", face=2, **{"if": CAMP + " and not flag('kw_ruhl')"})
for i, (x, y, f) in enumerate(((162, 61, 4), (162, 63, 4), (186, 55, 0), (174, 47, 2))): A("kw_soldier", x, y, id="kw_soldier%d" % i, face=f, **{"if": CAMP})
for i, (x, y, f) in enumerate(((98, 59, 2), (76, 61, 0), (122, 61, 4), (44, 60, 0))): A("kw_soldier", x, y, id="kw_guard%d" % i, face=f, **{"if": "flag('kw_ruhl')"})
A("kw_ruhl", 104, 60, id="kw_ruhl2", face=2, **{"if": "flag('kw_ruhl')"})
A("kw_kari", 92, 61, id="kw_kari", face=0, wander=3, **{"if": WARDENS}); A("kw_luzi", 79, 63, id="kw_luzi", face=6, **{"if": WARDENS}); A("kw_nell", 37, 92, id="kw_nell", face=2, **{"if": WARDENS})
A("kw_urs", 29, 46, id="kw_urs", face=0, **{"if": "not flag('kw_drowned')"})
A("kw_ottla", 38, 60, id="kw_ottla_out", face=7, **{"if": "flag('kw_truth')"}); A("kw_vreni", 57, 29, id="kw_vreni_out", face=2, **{"if": "flag('kw_truth')"})
m.validate(); m.save()
