"""The Weltkauf from inside: a shopping centre of 2071 whose gates came down in the middle of the closing-down sale.
Run: ~/tools/venv/bin/python tools/maps/weltkauf_mall.py      -> data/maps/weltkauf_mall.json (people, talk, quests: data/*/weltkauf.json; docs/ARCHITECTURE.md section 48)
Layout (tiles; +x = screen right-down, +y = screen left-down). The rear walls of the halls are five and seven metres high, so behind each of them (to the north and west) lie seven to ten tiles of nothing:
  the Long Arcade       x 8-190, y 66-81       its west end is the returns desk of the Bargain Hunters, its east end goes dark and down to the car park
  the rotunda           x 85-118, y 58-81      fountain, Christmas tree, information, the escalator to the offices
  the Cross Arcade      x 94-109, y 10-145     main entrance in the south (the gap under the gate), the closed north gate
  Furniture         x 8-51, y 8-55         four columns and five rows of show rooms, each 8 by 7, aisles of 4 and 3; one follows the arrows
  Fashion               x 60-83, y 10-45
  Food hall             x 119-162, y 8-55      tills in the south, shelves, coolers along the walls; cold store x 171-198, y 8-31; goods-in (where the Tills live) x 171-198, y 39-54
  Toys                  x 59-82, y 90-145
  Radio & Television    x 8-51, y 90-145       in its south-west corner the patch room
  Garden centre         x 120-195, y 91-146    its south-east corner has fallen in: a way out
States: wk_open = the gates are up; wk_dark = because the current is off; wk_rule 1 home / 2 food / 3 toys = who holds the microphone; wk_hunters_gone; wk_pass = the Hunters let one pass."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from kladivo_works import level, room, enclose, door, say, txt
MALL = ("mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play")
maplib.FLOORS += [f for f in MALL if f not in maplib.FLOORS]
ALWAYS = {"from": 0, "to": 24}
OPEN, SHUT, DARK, LIT = "flag('wk_open')", "not flag('wk_open')", "flag('wk_dark')", "not flag('wk_dark')"
HUNT = "not flag('wk_hunters_gone')"
m = level("weltkauf_mall", "Weltkauf", 202, 150, "plaster", "rhine_republics", music="mall", amb="mall_hum", ambient=[.70, .67, .61], dark=6, spawn_face=6, flora=False,
          first_enter=[txt("Weltkauf", "You crawl in on your stomach, under eight metres of steel that somebody propped up with gas pipes in the year 2131 and has been meaning to do properly ever since.\n\nInside it is warm. It smells of floor polish, soup, and people. Somewhere music is playing, a little too slowly.\n\nThen a chime, and a woman with a smile in her voice says: dear customers, today is the last day of the sale."), "set_flag('wk_seen')", "set_hostile('wk_hunters', true)", "set_hostile('wk_plants', true)", "quest_set('wk_last_day', 10)"])
m.rng = R = random.Random(20731106)
P = m.prop

# ---------------------------------------------------------------- the halls
room(m, 8, 66, 190, 81, "mall_terrazzo"); room(m, 85, 58, 118, 81, "mall_terrazzo"); room(m, 94, 10, 109, 145, "mall_terrazzo")
room(m, 8, 8, 51, 55, "mall_lino"); room(m, 26, 56, 33, 65, "mall_lino")
room(m, 60, 10, 83, 45, "mall_carpet"); room(m, 84, 24, 93, 31, "mall_carpet")
room(m, 119, 8, 162, 55, "mall_lino"); room(m, 137, 56, 144, 65, "mall_lino")
room(m, 171, 8, 198, 31, "metal_plate"); room(m, 163, 20, 170, 23, "metal_plate")
room(m, 171, 39, 198, 54, "concrete"); room(m, 163, 43, 170, 46, "concrete")
room(m, 59, 90, 82, 145, "mall_play"); room(m, 83, 108, 93, 115, "mall_play")
room(m, 8, 90, 51, 145, "mall_carpet"); room(m, 24, 82, 35, 89, "mall_carpet")
room(m, 120, 91, 195, 146, "concrete"); room(m, 110, 112, 119, 121, "mall_terrazzo")
m.mats += [(169, 6, 200, 56, "concrete"), (118, 89, 198, 149, "brick")]
enclose(m)
SPAN = {}
def rear(x, y, names, d="x", floor="mall_terrazzo", lit=True, **kw):
    """lengths of four metres in a row along a rear wall: the wall tiles go, the piece stands in their place, and nobody walks or sees through it"""
    for i, n in enumerate(names):
        a, b = (x + 4 * i, y) if d == "x" else (x, y + 4 * i); w, h = (4, 1) if d == "x" else (1, 4)
        if n == "-": continue
        for j in range(b, b + h):
            for q in range(a, a + w): m.wl[j][q] = None; m.fl[j][q] = floor
        if n is None: continue
        k = dict(TEXT.get(n.split("_")[1] + "_" + n.split("_")[2] if n.count("_") > 1 else n, {}))
        k.update(kw); m.block(a, b, w, h, 1); P("%s_%s" % (n, d), a, b, lint=False, solid=False, zb=-14, **({"lit": ALWAYS, "if": LIT} if lit else {}), **k)
        if lit: P("%s_%s" % (n, d), a, b, lint=False, solid=False, zb=-14, **dict(k, **{"if": DARK}))
def gate(n, x, y, d="x", floor="mall_terrazzo", **kw):
    """a gate of twelve metres: one walks through under its beam (the eight tiles in the middle)"""
    for i in range(12):
        q, j = (x + i, y) if d == "x" else (x, y + i); m.wl[j][q] = None; m.fl[j][q] = floor
    for i in (0, 10): m.block(*((x + i, y, 2, 1) if d == "x" else (x, y + i, 1, 2)), 1)
    P("wk_gate_%s_%s" % (n, d), x, y, lint=False, solid=False, lit=ALWAYS, **kw)
TEXT = {"arc_a": dict(name="Shoes", desc="LAST PAIRS. They are all left shoes. Somebody in Fashion has the right ones and is waiting for an offer."), "arc_b": dict(name="Photo", desc="NOTHING LEFT. In the window a family of four is still smiling about the quality of the paper."),
        "arc_c": dict(name="Salon", desc="The shutter is down. Behind it a hood dryer has been running since the sixth of November."), "arc_d": dict(name="Travel", desc="FOURTEEN DAYS OF SUN FROM 399. The people here ask each other what the blue part of the poster is."),
        "arc_e": dict(name="Records", desc="KEEP OUT. They burnt the records in the winter of 2081 and have been sorry ever since. It was not even warm."), "arc_f": dict(name="Hats", desc="The shutter was forced in 2090. Whoever did it took one hat."),
        "w_home": dict(name="Furniture"), "wk_cold_b": dict(name="Cold store", desc="White panels under a finger of rime, and a rail of hooks. The hooks are polished. Something goes along them.")}
ARC = ["wk_arc_" + c for c in "abcdef"]
def arcs(n, seed):
    r = random.Random(seed); out = []
    while len(out) < n: c = r.choice(ARC); (not out or c != out[-1]) and (len(out) < 2 or c != out[-2]) and out.append(c)
    return out
# ---- the Long Arcade
rear(8, 65, arcs(4, 3)); gate("home", 24, 65, name="Furniture", desc="LIVE NICELY. It was a slogan. They have made it a law."); rear(36, 65, arcs(12, 5))
rear(119, 65, arcs(4, 8)); gate("food", 135, 65, name="Food hall", desc="FRESH EVERY DAY. Somebody has painted two lines across the piers, at the height of a grown man and at the height of a child: what one may carry out."); rear(147, 65, arcs(6, 9)); rear(171, 65, arcs(5, 10), lit=False)
rear(7, 66, ["wk_arc_f"], "y"); rear(7, 78, ["wk_arc_c"], "y", lit=False)
for y in range(70, 78): m.wl[y][7] = None; m.fl[y][7] = "mall_terrazzo"
m.block(7, 70, 1, 8, 1); P("wk_rollgate_y", 7, 70, lint=False, solid=False, name="West gate", desc="Eight metres of steel. It came down at eight o'clock in the evening of 6 November 2073. There are the marks of a trolley, a fire axe, and a great many hands.", **{"if": SHUT})
# ---- the rotunda and the Cross Arcade
rear(85, 57, ["wk_arc_d", "wk_arc_a"]); rear(111, 57, ["wk_arc_e", "wk_arc_b"]); rear(84, 58, ["wk_arc_b", "wk_arc_f"], "y")
for x in (93, 110): m.wall(x, 57, x, 57, "plaster"); P("wk_pillar", x, 58, lint=False, name="Pillar", desc="Mirror tiles up to the height of a man. Some are missing. People take one when they move in together.")
rear(93, 10, arcs(3, 21), "y"); gate("style", 93, 22, "y", name="Fashion", desc="AUTUMN 2073. It has been autumn in there for a hundred and twenty-four years."); rear(93, 34, arcs(6, 22), "y")
rear(93, 90, arcs(4, 23), "y"); gate("toys", 93, 106, "y", name="Toys", desc="OUR TOYS. NO GROWN-UPS. The first word is newer than the rest, and so is the handwriting."); rear(93, 118, arcs(7, 24), "y")
rear(94, 9, ["wk_arc_c"]); rear(106, 9, ["wk_arc_e"], lit=False)
for x in range(98, 106): m.wl[9][x] = None; m.fl[9][x] = "mall_terrazzo"
m.block(98, 9, 8, 1, 1); P("wk_rollgate_x", 98, 9, lint=False, solid=False, name="North gate", desc="It has not moved since it fell. In front of it the tiles are worn hollow, in two places, side by side: somebody stood here every day for a very long time.", **{"if": SHUT})
# ---- the departments
H2 = ["wk_w_home_a", "wk_w_home_b"]; rear(8, 7, [H2[i % 3 == 1] for i in range(11)], floor="mall_lino", lit=False, name="Furniture"); rear(7, 8, [H2[i % 3 == 2] for i in range(12)], "y", "mall_lino", False, name="Furniture")
S2 = ["wk_w_style_a", "wk_w_style_b"]; rear(60, 9, [S2[i % 2] for i in range(6)], floor="mall_carpet", name="Fashion"); rear(59, 10, [S2[(i + 1) % 2] for i in range(9)], "y", "mall_carpet", name="Fashion")
F2 = ["wk_w_food_a", "wk_w_food_b"]; rear(119, 7, [F2[i % 2] for i in range(11)], floor="mall_lino", lit=False, name="Food hall"); rear(118, 8, [F2[i % 3 == 1] for i in range(12)], "y", "mall_lino", False, name="Food hall")
C2 = ["wk_cold_a", "wk_cold_b"]; rear(171, 7, [C2[i % 2] for i in range(7)], floor="metal_plate", lit=False, name="Cold store"); rear(170, 8, [C2[i % 2] if i != 3 else "-" for i in range(6)], "y", "metal_plate", False, name="Cold store")
rear(171, 38, [F2[i % 3 == 2] for i in range(7)], floor="concrete", lit=False, name="Goods-in"); rear(170, 39, ["wk_w_food_b", "-", "wk_w_food_a", "wk_w_food_b"], "y", "concrete", False, name="Goods-in")
T2 = ["wk_w_toys_a", "wk_w_toys_b"]; rear(59, 89, [T2[i % 2] for i in range(6)], floor="mall_play", lit=False, name="Toys"); rear(58, 90, [T2[(i + 1) % 2] for i in range(14)], "y", "mall_play", False, name="Toys")
V2 = ["wk_w_radio_a", "wk_w_radio_b"]; rear(8, 89, [V2[i % 2] for i in range(4)], floor="mall_carpet", name="Radio & Television"); rear(36, 89, [V2[i % 2] for i in range(4)], floor="mall_carpet", name="Radio & Television"); rear(7, 90, [V2[(i + 1) % 2] for i in range(14)], "y", "mall_carpet", name="Radio & Television")
G2 = ["wk_glass_a", "wk_glass_b"]; rear(120, 90, [G2[i in (3, 9, 10, 15)] for i in range(19)], floor="concrete", lit=False, name="Glasshouse", desc="Green glass, and behind it the real sky. People from the other departments do not like to look at it."); rear(119, 91, [G2[i in (2, 9)] if i not in (5, 6, 7) else "-" for i in range(14)], "y", "concrete", False, name="Glasshouse")
for y in range(111, 123): m.wl[y][119] = None if 112 <= y <= 121 else m.wl[y][119]

for x in (24, 35): m.block(x, 89, 1, 1, 1); P("wk_corner_s", x, 89, lint=False, solid=False, name="Pier")      # the wall of Radio & Television ends at its way in
# where two rear walls meet: a pier, so that one does not look through the corner into the dark
for x, y, k in ((7, 7, "s"), (59, 9, "s"), (118, 7, "s"), (170, 7, "s"), (170, 38, "s"), (58, 89, "s"), (7, 89, "s"), (119, 90, "s"), (84, 57, "l"), (93, 9, "l"), (7, 65, "l")):
    m.wl[y][x] = None; m.fl[y][x] = "concrete"; m.block(x, y, 1, 1, 1); P("wk_corner_" + k, x, y, lint=False, solid=False, name="Pier")

# ---------------------------------------------------------------- zones: what it is called, how bright it is
def zone(i, name, x0, y0, x1, y1, **kw): m.zone(i, x0, y0, x1 - x0 + 1, y1 - y0 + 1, name=name, indoor=True, **kw)
zone("wk_home", "Furniture", 8, 8, 51, 64, ambient=[.80, .74, .64], amb_if=LIT); zone("wk_style", "Fashion", 60, 10, 90, 45, ambient=[.74, .69, .73], amb_if=LIT); zone("wk_food", "Food hall", 119, 8, 162, 64, ambient=[.80, .82, .76], amb_if=LIT)
zone("wk_cold_lit", "Cold store", 166, 8, 198, 31, ambient=[.66, .72, .76], amb_if="flag('wk_lodger_gone') and not flag('wk_dark')"); zone("wk_cold", "Cold store", 166, 8, 198, 31, ambient=[.085, .105, .13]); zone("wk_goods", "Goods-in", 166, 39, 198, 54, ambient=[.66, .62, .55], amb_if=LIT); zone("wk_toys", "Toys", 59, 90, 90, 145, ambient=[.78, .73, .64], amb_if=LIT)
zone("wk_radio", "Radio & Television", 8, 86, 51, 145, ambient=[.44, .50, .60], amb_if=LIT); zone("wk_garden", "Garden centre", 114, 91, 195, 146, ambient=[.22, .28, .25], sky=1.0)
zone("wk_east", "The east end", 160, 66, 190, 81, ambient=[.28, .285, .31], amb_if=LIT); zone("wk_dark_all", "Weltkauf", 0, 0, 201, 149, ambient=[.11, .12, .15], amb_if=DARK)

# ---------------------------------------------------------------- helpers for furniture
def lamp(x, y, c="#ffd29a", r=6, e=.85, fl=.02, z=3.0, **kw): m.light(x, y, c, r, e, fl, z, **dict({"if": LIT}, **kw))
def stand(x, y, **kw): P("lamp_floor", x, y, **kw)
def free(x, y, w=1, h=1): return m.free(x, y, w, h)
def put(prop, x, y, **kw):
    """only where nothing stands yet"""
    sz = m.size(prop) if hasattr(m, "size") else (1, 1)
    assert free(x, y, *sz), (prop, x, y, sz); return P(prop, x, y, lint=False, **kw)

THEFT = ["add_num('wk_pilfer', 1)", "karma_add(-1)", say("In here everything has a price on it, and everybody knows who has not paid it.", "dim")]

# ================================================================ HOME & LIVING
# what the makers called their ranges is what the families are called now
X, Y = (8, 20, 32, 44), (8, 18, 28, 38, 48)
def walls(c, r, k, n="", price=None, floor=None, door=False):
    """A show room of eight by seven metres with all its four walls. k = its paper, then what hangs on the left and the right half of the rear wall and on the side wall: w window, p pictures, s shelf, f sign.
    The two near walls are as high as a table (the customers looked over them), with a gap of three metres in the southern one; they stand on the outer edge of the last tiles, so the aisles keep their width."""
    x, y = X[c], Y[r]; a, b, d, e = k; d_ = dict(lint=False, zb=-14, name="Show room", desc=n)
    for q in range(y, y + 7):
        for p in range(x, x + 8): m.fl[q][p] = floor or "mall_parquet"
    P("wk_rw_%s%s_x" % (a, b), x, y, **d_); P("wk_rw_%s%s_x" % (a, d), x + 4, y, **d_); P("wk_rw3_%s_y" % a, x, y, **d_); P("wk_rw_%s%s_y" % (a, e), x, y + 3, **d_)
    l = dict(lint=False, name="Show room", desc="The wall on the customers' side. It is as high as a table. Nobody who lives here has ever found that strange.")
    P("wk_lw3_x", x, y + 6, **l); P("wk_lw2_x", x + 6, y + 6, **l); P("wk_lw7_y", x + 7, y, **l)
    if door: P("wk_lwdoor_x", x + 3, y + 6, lint=False, solid=False, name="Door", desc="A door of their own. It is always ajar, so that everybody can see that it is one."); m.block(x + 3, y + 6, 1, 1, 1); m.block(x + 5, y + 6, 1, 1, 1)
    if price: P("wk_tag_x", x + 7, y + 6, lint=False, name=price[0], desc=price[1])
    return x, y
def sofa_room(x, y, s="a", lived=True, tv=True):
    P("wk_rug_a", x + 2, y + 2, lint=False)
    if tv: P("wk_wallunit_y", x + 1, y + 2, lint=False, name="Wall unit", desc="The television, the records, the good glasses, and between them an urn: grandfather's grandfather. He chose it himself. The range was called RUSTIKA.", lit=ALWAYS)
    P("wk_sofa_%s_b_y" % s, x + 5, y + 2, lint=False, name="Sofa", desc="Two seats, one hollow each."); P("wk_table_low", x + 3, y + 3, lint=False, name="Coffee table"); P("wk_armchair_x", x + 3, y + 1, lint=False, name="Armchair"); stand(x + 6, y + 1)
def chat_room(x, y, s="b"):
    P("wk_rug_a", x + 3, y + 2, lint=False); P("wk_sofa_%s_x" % s, x + 3, y + 1, lint=False, name="Sofa"); P("wk_table_low", x + 3, y + 3, lint=False, name="Coffee table"); P("wk_armchair_y", x + 2, y + 3, lint=False, name="Armchair"); P("wk_armchair_b_y", x + 5, y + 3, lint=False, name="Armchair"); stand(x + 6, y + 1)
def bed_room(x, y, wardrobe=True):
    P("wk_dbed_x", x + 3, y + 1, lint=False, name="Double bed", desc="A show bed. The mattress still has its plastic under the sheet. It creaks like a crisp packet and they would not have it any other way."); P("wk_rug_b_x", x + 3, y + 3, lint=False); stand(x + 6, y + 1)
    if wardrobe: P("wk_wallunit_y", x + 1, y + 2, lint=False, name="Wall unit", lit=ALWAYS)
def kids_room(x, y):
    P("wk_bunk_x", x + 2, y + 1, lint=False, name="Bunk bed"); P("wk_bunk_x", x + 5, y + 1, lint=False, name="Bunk bed"); P("wk_rug_c_x", x + 3, y + 3, lint=False); P("wk_blocks_x", x + 3, y + 5, lint=False, name="Letter blocks", desc="FOR SAL. The E is in Toys. It has been the subject of three wars.")
def kitchen(x, y):
    P("wk_kitchen_x", x + 2, y + 1, lint=False, name="Show kitchen", desc="Petrol and orange. The hob was never connected. Under it stands a stove made of a filing cabinet, and that one works.", station="cooking"); P("wk_dining", x + 3, y + 3, lint=False, name="Dining table", desc="Laid for four. The fifth plate is for whoever comes."); lamp(x + 4, y + 4, "#ffc888", 4, .7, .03, 2.2)
def bath(x, y):
    P("wk_bath_x", x + 2, y + 1, lint=False, name="Show bathroom", desc="The tub has never had a pipe. They carry the water here in buckets, on Saturdays, in the order of the price tags."); P("wk_washing_x", x + 2, y + 4, lint=False, name="Washing", desc="Everything a family of seven owns, and every piece has a number in it.")
LIVED = "They live here. They say good morning to you as you walk through their bedroom."
x, y = walls(0, 0, "awpp", "HANNE. " + LIVED, ("Living room HANNE", "1,299. Then 999. Then 499. Then ASK. The last line is in pencil: not for sale, O. Lind.")); sofa_room(x, y, "a")
x, y = walls(1, 0, "cpsp", "SIGRID. The only show room that was sold with a door. There is a list of families pinned to it, and every name but two is crossed out.", ("Bedroom SIGRID", "A DOOR OF YOUR OWN! 849. Somebody has added: when?"), door=True); bed_room(x, y)
x, y = walls(2, 0, "dfww", "The common kitchen.", ("Kitchen ULLA", "2,199 with oven. They have cooked for two hundred people on it. It was made for showing."), "tiles_clinic"); kitchen(x, y)
x, y = walls(3, 0, "bpwp", "TORSTEN. " + LIVED, ("Children's room TORSTEN", "299 each. Four children, three numbers; the smallest one has not been priced yet.")); kids_room(x, y)
x, y = walls(0, 1, "bswp", "GUNNAR. " + LIVED, ("Bedroom GUNNAR", "599. Mattress sold separately.")); bed_room(x, y)
x, y = walls(1, 1, "awpw", "BENGT. " + LIVED, ("Living room BENGT", "899 incl. rug.")); chat_room(x, y, "b")
x, y = walls(2, 1, "dwfp", "The long table. Everybody eats in two sittings.", ("Dining room RUSTIKA", "Seats four. It has been doing so in shifts since 2073.")); P("wk_dining", x + 2, y + 3, lint=False, name="Dining table", desc="The soup of the day is always the soup of the day before."); P("wk_dining", x + 5, y + 3, lint=False, name="Dining table"); P("wk_wallunit_y", x + 1, y + 1, lint=False, name="Wall unit", lit=ALWAYS); lamp(x + 4, y + 3, "#ffc888", 5, .8, .03, 2.2)
x, y = walls(3, 1, "dfpw", "The common bathroom. KNOCK ON THE PARTITION.", ("Bathroom LAGUNE", "1,450. Water not included."), "tiles_clinic"); bath(x, y)
x, y = walls(0, 2, "cwsp", "TORSTEN. " + LIVED, ("Living room TORSTEN", "749. Seven people.")); sofa_room(x, y, "b")
x, y = walls(1, 2, "aswp", "The school. One learns to read from price tags.", ("Children's room FIPS", "Reading, adding, subtracting. Nobody here has ever needed to multiply.")); kids_room(x, y)
x, y = walls(2, 2, "bpwp", "BENGT. " + LIVED, ("Bedroom BENGT", "699.")); bed_room(x, y)
x, y = walls(3, 2, "awss", "A show room as it was: nobody has touched it. They call it the museum and take their shoes off.", ("Living room MODERNA", "DISPLAY MODEL. PLEASE DO NOT SIT. Nobody has.")); chat_room(x, y, "a")
x, y = walls(0, 3, "bwpw", "GUNNAR. " + LIVED, ("Living room GUNNAR", "599.")); chat_room(x, y, "a")
x, y = walls(1, 3, "dwfw", "The second kitchen.", ("Kitchen KOMPAKT", "For the small household. Eleven people."), "tiles_clinic"); kitchen(x, y)
x, y = walls(2, 3, "dpwf", "The sick room. The Showrooms have no doctor. They have a leaflet.", ("Guest room BESUCH", "For visitors. It says so on the tag, and they take it seriously.")); bed_room(x, y, False); P("wk_mattress_y", x + 1, y + 2, lint=False, name="Mattress"); m.container("locker", x + 2, y + 1, id="p442", loot="bk_med_t2", name="First-aid cupboard", lock=35)
x, y = walls(3, 3, "cwpp", "The empty one. Somebody died in it in 2188 and they are waiting until nobody remembers who.", ("Bedroom HELGA", "Reduced.")); bed_room(x, y)
# the last row: carpets in the west, lamps in the east, and between them the place where one comes in
x, y = X[0], Y[4]
for i in range(2): P("wk_carpets_x", x + 1 + 4 * i, y + 1, lint=False, name="Carpets", desc="Rolled up, standing. At night children sleep in them, like pencils in a box.")
P("wk_mattress_x", x + 1, y + 4, lint=False, name="Mattresses"); P("wk_mattress_x", x + 4, y + 4, lint=False, name="Mattresses"); P("wk_rug_c_x", x + 1, y + 5, lint=False); P("wk_rug_b_x", x + 5, y + 5, lint=False) if free(x + 5, y + 5, 3, 2) else None
x, y = X[3], Y[4]
for i, (a, b) in enumerate(((1, 1), (5, 1), (3, 4))): P("wk_lamps", x + a, y + b, lint=False, name="Lamps", desc="Nine on a stand. Six still burn. Each family has one that is theirs, and switches it off from here when it goes to bed.", lit=ALWAYS); lamp(x + a + 1, y + b + 1, "#ffcf88", 4.5, .75, .02, 1.6)
# between them what is left of the last row: sofas one may sit on, for once
for x in (38, 41): P("wk_sofa_%s_x" % ("a" if x == 38 else "b"), x, 50, lint=False, name="Sofa", desc="CLEARANCE. Sitting allowed. It is the only sign in the whole house that anybody is fond of.")
for x in (37, 39, 41): P("wk_armchair_b_x", x, 54, lint=False, name="Armchair", desc="Turned towards the sofas. They hold their meetings here. Whoever speaks sits in the one with the hole.")
P("wk_table_low", 39, 52, lint=False, name="Coffee table", desc="Rings from cups, a hundred and twenty-four years of them. One can see who always sat where."); P("wk_tag_x", 43, 52, lint=False, name="CLEARANCE", desc="Was 999. Was 499. Is: please ask at the desk.")
P("wk_dbed_x", 16, 52, lint=False, name="Trial bed", desc="LIE DOWN FOR A MOMENT. In November 2073 somebody did. They let him sleep for three days before they told him."); P("wk_rug_b_x", 16, 54, lint=False)
# arrows: up the middle, round, and down again
for x, y in ((29, 52), (29, 44), (29, 34), (29, 24), (29, 15)): P("wk_arrow_n_y", x, y, lint=False, name="Arrow", desc="THIS WAY. In Furniture one walks with the arrows. Against them costs a tin.")
for x, y in ((17, 12), (17, 22), (17, 32), (17, 42), (41, 12), (41, 22), (41, 32), (41, 42)): P("wk_arrow_p_y", x, y, lint=False, name="Arrow", desc="THIS WAY.")
for x, y in ((22, 16), (36, 16)): P("wk_arrow_%s_x" % ("n" if x < 28 else "p"), x, y, lint=False, name="Arrow", desc="THIS WAY.")
P("wk_board_x", 23, 55, lint=False, name="House rules", text="FURNITURE\n\n1. Walk with the arrows.\n2. Knock on the partition.\n3. Whoever looks at a room from the aisle is a customer. One goes on with what one was doing.\n4. Nobody is to be told what their number is. They know.\n5. A room belongs to whoever was born in it. If two were born in it, see O. Lind.\n6. Shoes off on rugs.", lit=ALWAYS)

P("desk", 34, 51, name="Customer service", desc="A desk of the range KONTOR. On it a bell, and a card: RING FOR ASSISTANCE. The bell has been rung so often that the button is a hole."); P("chair", 34, 50, view=True, solid=False)
P("wk_tag_x", 26, 50, lint=False, name="Sales target", desc="ROOMS: 18. FAMILIES: 23. Somebody has drawn a small sad face.")
P("wk_trolley_t_x", 21, 52, lint=False, name="Trolley")
lamp(30, 51, "#ffdcae", 7, .5, .0, 4.5)

# ================================================================ FASHION
for i, x in enumerate((62, 67, 72, 77)):
    for j, y in enumerate((14, 19)): P("wk_rackround", x, y, lint=False, name="Round rack", desc="Coats, by colour. There are tags on some of the sleeves with a date and a name. The dates are not from 2073.")
DUMS = "abcdef"
def dummy(x, y, d=None, **kw):
    if free(x, y): P("wk_dum_%s_%s" % (R.choice(DUMS), d or R.choice("xy")), x, y, lint=False, name="Shop dummy", desc=R.choice(DUMTXT), **kw)
DUMTXT = ["Smooth, pale, no face. The shoes do not match.", "Smooth, pale, no face. It was looking at the door, you would have said.", "It has a price tag round its neck. The price is a name.", "Somebody has dressed it with care. The top button is done up.", "No face. There are scratches where one would be.", "You have the feeling that the arm was lower."]
# in rank and file, as the decorator left them: one beside each rack, one at the end of each rail. Whoever stands out of line was not put there
for y in (15, 20):
    for x in (65, 70, 75, 80): dummy(x, y, "x")
P("wk_dais", 70, 26, lint=False, name="Turntable", desc="Three ladies in evening dress. It turns a little every night. There is no motor in it.", lit=ALWAYS); lamp(71, 27, "#ffe0c0", 5, .9, .0, 3.4)
for i, x in enumerate((64, 69, 74, 79)):
    for y in (33, 37, 41):
        if (x, y) != (64, 41): P("wk_racklong_x", x, y, lint=False, name="Rail", desc="A hundred and twenty suits for a hundred and twenty men who had a meeting on the seventh.")
for y in (33, 37, 41):
    for x in (67, 72, 77, 82): dummy(x, y, "x")
for x in (77, 80, 83, 86, 89, 92):                         # two rows along the way from the gate to the turntable, all with their faces to whoever comes in
    for y in (24, 31): dummy(x, y, "y")
P("wk_shoewall_x", 61, 10, lint=False, name="Shoe wall", desc="The right ones."); P("wk_shoewall_x", 66, 10, lint=False, name="Shoe wall", desc="Row four is empty, and the dust on it has footprints."); P("wk_mirror3_x", 72, 10, lint=False, name="Mirror", desc="Three wings. In the middle one there is a patch that fogs up from the inside, about as high as a mouth.")
P("wk_cabins_y", 60, 14, lint=False, name="Fitting rooms", desc="One curtain is drawn. Under it stand two feet in good shoes. They are not pointing at the mirror.", id="wk_cabin", dialogue="wk_cabin"); P("wk_cabins_y", 60, 19, lint=False, name="Fitting rooms", desc="Four empty ones. Somebody has written a date on the wall of the last, and under it: still here.")
P("wk_dumheap", 61, 24, lint=False, name="Dummies", desc="Arms, legs, and one that looks up at you.")
# Madame Vogel's workshop, in the south-west corner, lit, with her back to the wall
P("workbench", 61, 42, 1, face="e", name="Sewing table", desc="Needles, wax, a hundred faces drawn on tissue paper.", lint=False); P("wk_mattress_y", 60, 36, lint=False, name="Mattress", desc="She sleeps with her face to the room."); stand(60, 41); m.container("locker", 60, 45, loot="bk_wealth_t2", name="Haberdashery", lock=40); P("wk_mirror3_y", 60, 32, lint=False, name="Mirror", desc="Set so that one can see the whole department in it while one sews.")
for x, y, c in ((65, 17, "#ffd8c8"), (77, 17, "#ffd8c8"), (80, 28, "#ffe2d0"), (62, 41, "#ffc890"), (74, 39, "#ffd8c8"), (88, 27, "#ffe2d0")): lamp(x, y, c, 5.5, .6, .03 if x != 77 else .25, 3.5)

# ================================================================ FOOD HALL
for i in range(9): P("wk_cooler_%s_x" % "ab"[i % 3 == 1], 122 + 4 * i + (i // 5), 8, lint=False, name="Cooling shelf", desc=R.choice(("DAIRY. The light has never gone out. What is in the bottles is not milk any more, and it is not for sale either: it is a clock. They look how high it has climbed.", "MEAT. Seven parcels in brown paper, with today's date on them. Every day the date is changed.")), lit=ALWAYS)
for i in range(8): P("wk_cooler_%s_y" % "ba"[i % 3 == 1], 119, 11 + 4 * i, lint=False, name="Cooling shelf", lit=ALWAYS)
AISLES = {126: "aabcab", 132: "babaca", 138: "bbabab", 144: "ababba", 150: "acbaab", 156: "cacbca"}
SIGNS = {126: "TEA COFFEE BISCUITS", 132: "TINS I", 138: "TINS II", 144: "SOUP NOODLES", 150: "HOUSEHOLD", 156: "PETS"}
SHTXT = {"a": "Nearly bare. What is left stands right at the front, so that it looks like more.", "b": "Tins, by colour. None of them has a label that belongs to it. One buys by weight and by the sound it makes when one shakes it.", "c": "Burnt out in the winter of 2081. They never took it down. It is a warning, they say. They do not say about what."}
for x, v in AISLES.items():
    for i, y in enumerate((14, 18, 22, 29, 33, 37)):
        k = v[i]
        if k == "b": m.container("wk_shelf_b_y", x, y, loot="wk_shelf", lint=False, name=SIGNS[x].title(), desc=SHTXT[k], use=THEFT, lock=0) if i in (1, 4) else P("wk_shelf_b_y", x, y, lint=False, name=SIGNS[x].title(), desc=SHTXT[k])
        else: P("wk_shelf_%s_y" % k, x, y, lint=False, name=SIGNS[x].title(), desc=SHTXT[k])
for i, x in enumerate((123, 128, 133, 146, 151, 156)): P("wk_freezer_x", x, 43, lint=False, name="Chest freezer", desc=("Under the blind glass somebody grows mushrooms. They come in three sizes, and the biggest has a number." if i % 2 else "It hums. There is nothing in it. They keep it running so that it does not feel useless."))
TILLS = (122, 126, 130, 134, 138, 142, 146, 150, 154)
for i, x in enumerate(TILLS): P("wk_till_y", x, 47, lint=False, name="Till %d" % (i + 1), desc=("TILL 5. The belt moves when one puts something on it. Behind it a family has sat for five generations." if i == 4 else R.choice(("CLOSED. It has been closed since the customers stopped.", "The drawer holds eleven Marks, a tooth and a love letter.", "CLOSED. PLEASE USE THE NEXT TILL. The next till says so too."))))
P("wk_fruit_x", 128, 52, lint=False, name="Fruit stand", desc="FRESH. Roots, mushrooms, and what they call plums. Do not ask."); P("wk_fruit_x", 150, 52, lint=False, name="Fruit stand", desc="A pumpkin from the garden centre. It cost two lives and they talk about it as others talk about a wedding.")
P("wk_tins", 134, 52, lint=False, name="Tin pyramid", desc="Stacked for the sale of the century. Nobody has ever dared to take one from below."); P("wk_tins", 147, 54, lint=False, name="Tin pyramid", desc="This one has been repaired with glue.")
P("wk_trolleys_x", 120, 54, lint=False, name="Trolleys"); P("wk_trolleys_x", 124, 54, lint=False, name="Trolleys"); P("wk_trolleys_x", 156, 54, lint=False, name="Trolleys"); P("wk_baskets", 136, 55, lint=False, name="Baskets"); P("wk_baskets", 145, 55, lint=False, name="Baskets")
P("wk_pallet_x", 161, 13, lint=False, name="Under the net", desc="What the Tills keep for the winter. Inside there is no winter. They keep it all the same."); P("wk_pallet_x", 161, 15, lint=False, name="Under the net"); P("wk_pallet_x", 161, 30, lint=False, name="Under the net"); P("wk_pallet_x", 161, 32, lint=False, name="Under the net")
P("wk_board_x", 139, 45, lint=False, name="Today's prices", text="THE TILLS. TODAY'S PRICES.\n\nTin, heavy . . . . . . . 9\nTin, light . . . . . . . 6\nTin, heavy, rattles . . . . ask\nMushroom, size III . . . . 2\nWater, a cup . . . . . . 1\nAn hour at the window in the garden centre . . . . 15\n\nWhoever does not know what a thing costs does not know what it is worth. B. PFENNIG", lit=ALWAYS, **{"if": "quest('wk_tins') < 100 or quest('wk_tins') == 110"})
P("wk_board_x", 139, 45, lint=False, name="Today's prices", text="THE TILLS. TODAY'S PRICES.\\n\\nTin, heavy . . . . . . . 9\\nTin, light . . . . . . . 6\\n\\nTIN, PEACHES . . . . . . free\\nONE EACH. EVERY SUNDAY.\\nAS LONG AS THERE ARE ANY. THERE ARE A LOT.\\n\\nI have been asked to write that there always were. B. PFENNIG", lit=ALWAYS, **{"if": "quest('wk_tins') == 100"})
P("wk_board_x", 139, 45, lint=False, name="Today's prices", text="THE TILLS. TODAY'S PRICES.\\n\\nTin, heavy . . . . . . . 2\\nTin, light . . . . . . . 1\\nTin, heavy, rattles . . . . 1\\nMushroom, size III . . . . 2\\n\\nREDUCED. For a hundred and twenty-four years that word has hung above this board, and today is the first time it has been true. B. PFENNIG", lit=ALWAYS, **{"if": "quest('wk_tins') == 120"})

for x, y in ((135, 12), (159, 14), (123, 33), (141, 27), (158, 38), (131, 51), (150, 51)): lamp(x, y, "#e8f0e0", 7, .5, .0 if x not in (159, 123) else .3, 4.6)
# ---- the cold store
door(m, 167, 21, "metal", floor="metal_plate", name="Cold store", desc="Hand-thick, with a wheel. Somebody has hung a chain on it, and a card: NOT TODAY. B. P.", lock=45, key="wk_cold_key"); m.wall(167, 20, 167, 20, "concrete"); m.wall(167, 22, 167, 23, "concrete")
P("wk_nest", 188, 11, lint=False, name="Nest", desc="Cling film, cartons, coats, a trolley, bones. In the middle four eggs as big as heads, and they are warm. It is the only warm thing in here.", id="wk_nest")
for x, y in ((174, 11), (174, 16), (174, 26), (179, 13), (179, 18), (179, 25), (184, 20), (184, 26)): P("wk_shelf_%s_x" % R.choice("aac"), x, y, lint=False, name="Shelf", desc="Rime. Under the rime nothing.")
m.container("wk_pallet_x", 196, 29, loot="wk_cold", lint=False, name="Pallet", desc="PEACHES IN SYRUP. 144 TINS. The net has not been opened. It is the most beautiful thing you have seen this year."); m.container("wk_pallet_x", 194, 29, loot="wk_cold", lint=False, name="Pallet", desc="PEACHES IN SYRUP. 144 TINS.")
P("fuse_box", 172, 9, lint=False, id="wk_fuses", name="Fuse box", dialogue="wk_fuses", desc="It has a beard of ice. Somebody has unscrewed all the fuses and put them in a row, by size."); m.container("corpse_bag", 181, 22, id="wk_tally_body", items=[["wk_tally", 1], ["junk_cigarettes", 1]], name="The last stock-taker", desc="He sits against the shelf with his pencil behind his ear. The list on his knees goes up to 61."); P("wk_trolley_t_x", 177, 29, lint=False, name="Trolley"); P("bone_pile", 191, 17, name="Bones", solid=False); P("bone_pile", 186, 15, name="Bones", solid=False); P("wk_freezer_x", 190, 30, lint=False, name="Chest freezer")
m.light(190, 13, "#9ad8ff", 4, .35, .1, .6); m.light(169, 21, "#ff5a40", 4, .6, .3, 2.4); m.light(196, 28, "#bfe0ff", 4, .55, .18, 2.6)
# ---- goods-in, where the Tills live
for i in range(6): P("wk_bunk_x", 172 + 3 * i, 39, lint=False, name="Bunk bed", desc="Two metres by one, and a curtain. It is more than the Showrooms have, they say here, if one counts the curtain.")
P("wk_kitchen_x", 191, 39, lint=False, name="Canteen kitchen", station="cooking"); P("wk_dining", 191, 43, lint=False, name="Canteen table"); P("wk_dining", 194, 43, lint=False, name="Canteen table"); P("wk_washing_x", 183, 42, lint=False, name="Washing")
for x, y in ((172, 52), (174, 52), (176, 52), (172, 49)): P("wk_pallet_x", x, y, lint=False, name="Under the net", desc="Counted every evening.")
m.container("safe", 171, 43, loot="bk_wealth_t3", name="The takings", desc="A hundred and twenty-four years of takings. The Tills have never been able to decide what to buy.", lock=65, use=THEFT); P("workbench", 181, 53, name="Repair bench", face="n"); P("wk_trolleys_x", 186, 53, lint=False, name="Trolleys"); m.container("crate_large", 197, 52, loot="bk_supply_t2", name="Spare wheels")
for x, y in ((175, 42), (186, 42), (193, 44), (176, 50), (190, 51)): lamp(x, y, "#ffcf98", 6, .7, .03, 3.2)
for i in range(3): P("wk_rug_b_x", 173 + 6 * i, 40, lint=False)
P("wk_rug_a", 177, 44, lint=False); P("wk_sofa_b_x", 177, 43, lint=False, name="Sofa", desc="Exchanged with Furniture in 2121, for two hundred tins. Both sides still say they were robbed."); P("wk_table_low", 177, 45, lint=False, name="Coffee table", desc="A game of nine men's morris, with bottle tops. It is Ulf's turn. It has been Ulf's turn since spring."); P("wk_armchair_y", 175, 45, lint=False, name="Armchair")
P("wk_shelf_a_y", 189, 46, lint=False, name="Larder", desc="A shelf from the hall, put across so that the canteen is a room. One side is for eating. The other side is for counting what was eaten.")
P("wk_till_y", 184, 47, lint=False, name="The school till", desc="The children learn on it. It is not plugged in, and it has never been wrong."); P("wk_blocks_x", 187, 44, lint=False, name="Letter blocks", desc="Borrowed from Toys. There is a contract."); P("wk_board_x", 178, 48, lint=False, name="The rota", text="GOODS-IN. WEEK 6461.\n\nCOUNTING: Gerda, Ulf\nFLOOR: Trude\nCOLD STORE: nobody\nCOLD STORE: nobody\nCOLD STORE: nobody\nSOUP: Speck (tins ONLY)", desc="Chalk. The middle of it has been wiped and written again so often that it is grey.")

# ================================================================ TOYS
P("wk_castle", 64, 93, lint=False, name="The castle", desc="Ply, paint and a hundred years of repairs. OVER 13? GO AWAY. Fritzi lives in the tower with the red roof. The treasury is under the floor and everybody knows it.")
P("wk_ballpit", 74, 93, lint=False, name="Ball pit", desc="It is deeper than it should be. They send a rope down twice a year, and it comes up knotted."); P("wk_teddy_y", 60, 103, lint=False, id="wk_bear", dialogue="wk_bear", name="The Judge", desc="Two metres and a half of bear. Whoever has done something sits down in front of it and tells it. It has never been known to pass anything on."); P("wk_rug_c_x", 63, 103, lint=False)
P("wk_slide_x", 72, 101, lint=False, name="Slide", desc="Up: one point. Down: two."); P("wk_rocket_x", 78, 101, lint=False, name="Rocket", desc="Three minutes in space for one Mark. It still goes. The queue is organised by age, youngest first.", id="wk_rocket", use=["only(take('coin', 1), \"" + say("It shakes, it hums, a voice counts backwards from ten, and for three minutes you are the first human being on the moon. Four children stand round it and check that you are enjoying yourself.", "good") + "\", \"" + say("One Mark. A coin will do. The children look at you: they have seen poor people before.", "dim") + "\")"])
for x in (60, 70): P("wk_toyshelf_x", x, 90, lint=False, name="Toy wall", desc="Nobody plays with these any more. They are money. A tin soldier is a tin; a doll with both eyes is a week of peace.")
for y in (92, 97): P("wk_toyshelf_y", 59, y, lint=False, name="Toy wall")
P("wk_trainset_x", 62, 110, lint=False, name="Railway", desc="It goes round. There is a small person lying across the rails, in paper. The train stops in front of it every time; they are very proud of that."); P("wk_trainset_x", 67, 110, lint=False, name="Railway", desc="This one has been running backwards since the summer and nobody is allowed to say so.")
for i, y in enumerate((118, 123, 128)):
    for x in (61, 66, 72, 77): P("wk_toyshelf_x", x, y, lint=False, name="Toy wall", desc="Board games. All the dice are missing. They are in the castle, under guard.")
P("wk_border_y", 86, 108, lint=False, name="The border", desc="Building bricks up to a grown-up's hip and a boom that used to be a ladder. OVER 13? PAY. The bucket says what: something nice."); P("wk_blocks_y", 86, 113, lint=False, name="Letter blocks", desc="S T O. The P is being used as a table.")
P("wk_servo_x", 81, 105, lint=False, name="Servo, demonstration model", desc="It bows when one puts a coin in. The children have taught it to say a word. It says it very politely.", lit=ALWAYS)
for i in range(3):
    for j in range(2): P("wk_bunk_x", 60 + 4 * i, 135 + 4 * j, lint=False, name="Bunk bed", desc="Lights out when Fritzi says so. There is a wire from each bed to a bell at the border.")
P("wk_mattress_x", 74, 136, lint=False, name="Mattress"); P("wk_mattress_x", 78, 136, lint=False, name="Mattress"); P("wk_mattress_x", 74, 139, lint=False, name="Mattress"); P("wk_mattress_x", 78, 139, lint=False, name="Mattress"); P("wk_dining", 75, 142, lint=False, name="Table", desc="The bench is sawn off so that grown-ups look silly on it."); P("wk_rug_a", 66, 143, lint=False)
for x, y, c in ((67, 92, "#ffd9a0"), (76, 91, "#ffe2b0"), (62, 104, "#ffcf98"), (70, 106, "#ffe2b0"), (64, 113, "#ffd9a0"), (79, 112, "#ffe2b0"), (69, 121, "#ffe2b0"), (79, 126, "#ffe2b0"), (64, 133, "#ffb878"), (76, 138, "#ffb878"), (88, 111, "#ffe2b0")): lamp(x, y, c, 6.5, .65, .02, 4.2)

# ================================================================ RADIO & TELEVISION
TV = ["A wall of screens. On most of them a family of four is eating a yoghurt, and has been for a hundred and twenty-four years.", "The same family. If one looks long enough, the boy looks back.", "A woman with a vacuum cleaner. She says the same sentence every ninety seconds, and every time the last word is a different one."]
for i, y in enumerate((92, 97, 102, 107, 112, 117)):
    P("wk_tvwall_%s_y" % "ab"[i % 3 == 2], 8, y, lint=False, name="Wall of screens", desc=TV[i % 3], lit=ALWAYS, **{"if": LIT}); P("wk_tvwall_%s_y" % "ab"[i % 3 == 2], 8, y, lint=False, name="Wall of screens", desc="Dark. It is the first time since 1 March 2071, and you can hear how large the room is.", **{"if": DARK})
    if i % 2 == 0: m.light(10, y + 4, "#8fd0ff", 8.5, 1.0, .35, 1.6, **{"if": LIT})           # one for two walls: more than sixteen on one piece of floor are left out
    P("wk_viewers_y", 12, y, lint=False, name="Seats", desc="Worn to the shape of those who sit there.")
for i, x in enumerate((37, 42, 47)): P("wk_tvwall_%s_x" % "aba"[i], x, 90, lint=False, name="Wall of screens", desc=TV[(i + 1) % 3], lit=ALWAYS, **{"if": LIT}); (m.light(x + 4, 92, "#8fd0ff", 8, .9, .35, 1.6, **{"if": LIT}) if i < 2 else None); P("wk_viewers_x", x, 94, lint=False, name="Seats")
for x, y in ((20, 97), (20, 102), (20, 107)): P("wk_showcase_y", x, y, lint=False, name="Glass counter", desc="Watches, pocket radios, batteries laid out like jewels. All the watches say ten to eight.")
m.container("wk_showcase_y", 20, 112, loot="wk_radio", lint=False, name="Glass counter", desc="Batteries, laid out on velvet.", lock=40, use=THEFT)
for x in (26, 31, 36, 41): P("wk_radios_x", x, 102, lint=False, name="Radio sets", desc="Green eyes. Three of them are listening.", lit=ALWAYS); P("wk_radios_x", x, 109, lint=False, name="Radio sets", desc="They are all tuned to the voice. There is nothing else on.", lit=ALWAYS)
for x, y in ((28, 116), (34, 116), (40, 117), (46, 116), (30, 122), (37, 123), (44, 122)): P("wk_tvstack_%s" % R.choice("xy"), x, y, lint=False, name="Sets", desc="Brought here to be repaired. By whom, nobody has asked.", lit=ALWAYS); m.light(x + 1, y + 1, "#8fd0ff", 3.5, .6, .4, .8, **{"if": LIT})
P("wk_servo_y", 24, 92, lint=False, name="Servo, demonstration model", desc="THE SILENT HELP. It turns its head towards the screens when it thinks nobody is looking.", lit=ALWAYS); P("wk_servo_y", 35, 92, lint=False, name="Servo, demonstration model", lit=ALWAYS)
# the patch room: Lorenz and eleven hundred cables
for x in range(8, 22): m.wall(x, 129, x, 129, "plaster") if not 13 <= x <= 13 else None
for y in range(129, 146): m.wall(21, y, 21, y, "plaster")
door(m, 13, 129, "metal", floor="mall_carpet", name="Patch room", desc="NO ADMITTANCE. HIGH VOLTAGE. A grey door behind the last row of seats. The handle is worn on the inside, one can feel it through the metal.", lock=55, id="wk_patchdoor")
P("server_rack", 8, 131, 1, face="e", lint=False, name="Amplifiers"); P("server_rack", 8, 133, 1, face="e", lint=False, name="Amplifiers"); P("console", 8, 136, 1, face="e", lint=False, name="Patch board", desc="Eleven hundred sockets. Every screen and every loudspeaker in the Weltkauf comes past here. He can cut a word out of a yoghurt advertisement and put it where he needs it.", id="wk_patchboard", dialogue="wk_lorenz"); P("chair", 9, 136, view=True, solid=False); P("wk_mattress_x", 15, 132, lint=False, name="Mattress", desc="Made of insulation."); P("wk_tvstack_x", 18, 137, lint=False, name="Sets", lit=ALWAYS)
m.container("locker", 20, 131, items=[["electronics", 4], ["wire", 5], ["power_cell", 1]], name="Spare parts"); stand(11, 131); m.light(9, 137, "#5aff8a", 4, .8, .12, 1.0); m.light(18, 139, "#8fd0ff", 4, .6, .4, .8)
for x, y in ((30, 104), (44, 132)): lamp(x, y, "#c8d8ff", 7, .35, .1, 4.0)
# the quiet half: sets that were carried together and wait
for i, y in enumerate((129, 134, 139)):
    for j, x in enumerate((26, 31, 36, 41)): P("wk_showcase_x" if (i + j) % 2 else "wk_radios_x", x, y, lint=False, name="Glass counter" if (i + j) % 2 else "Radio sets", desc="Empty. In the dust somebody has written: I CAN HEAR YOU TOO." if (i, j) == (1, 2) else "Nobody has been here for years. The dust is as thick as a blanket.", **({} if (i + j) % 2 else {"lit": ALWAYS}))

# ================================================================ GARDEN CENTRE
SOIL = (("mud", 26), ("dirt", 30))
for f, n in SOIL: m.patches(f, n, 2.0, 5.0, rect=(124, 94, 68, 50), only=["concrete", "dirt"])
def path(x0, y0, x1, y1, f="cobble"): m.fill(min(x0, x1), min(y0, y1), abs(x1 - x0) + 1, abs(y1 - y0) + 1, f); [m.keep.add((i, j)) for i in range(min(x0, x1), max(x0, x1) + 1) for j in range(min(y0, y1), max(y0, y1) + 1)]
path(120, 115, 146, 118); path(144, 97, 147, 118); path(144, 97, 180, 99); path(177, 99, 180, 138); path(144, 118, 147, 138); path(144, 136, 193, 138)
P("wk_trunk", 161, 114, lint=False, name="Balcony plant", desc="SOLD AS A BALCONY PLANT, 4.95. It went through the roof about 2110. On stormy nights the whole Weltkauf hears it turn over.", id="wk_trunk")
for x, y, t in ((155, 104, "tree_beech"), (170, 106, "tree_acacia_green"), (153, 125, "tree_birch_green"), (171, 127, "tree_beech"), (188, 106, "tree_acacia_green"), (132, 100, "tree_birch_green"), (134, 132, "tree_acacia_green"), (188, 126, "tree_birch_green")): m.blob(x, y, 2.6, "dirt"); P(t, x, y, name="Tree", lint=False)
SNAP = ((150, 109), (157, 110), (167, 112), (157, 121), (168, 121), (172, 116), (152, 131), (164, 129), (174, 104), (186, 116), (134, 124), (128, 128))
for i, (x, y) in enumerate(SNAP): P("wk_snap_%s_%s" % ("abc"[i % 3], "xy"[i % 2]), x, y, lint=False, name="Dionaea grandis", desc=("Shut. It is digesting. There is a shoe." if i % 3 == 0 else "Open. It smells of warm fruit." if i % 3 == 1 else "It has had something today. Florian writes it down."), id="wk_snap_%d" % i)
for x, y in ((126, 104), (126, 108), (132, 108), (138, 104), (138, 108), (132, 104)): P("wk_plants_%s_x" % R.choice("ab"), x, y, lint=False, name="Seedlings", desc="Each pot has a name on a stick. Some of the names are of people.")
for x, y in ((150, 141), (156, 141), (162, 141), (168, 141)): P("wk_plants_%s_x" % R.choice("ab"), x, y, lint=False, name="Seedlings", desc="Beans, peas, and something with eyelashes.")
P("wk_shed", 123, 93, lint=False, name="Garden house ELFRIEDE", desc="1,490 with window boxes. Florian's grandfather moved in for a night.", id="wk_shed"); P("wk_soil_x", 129, 93, lint=False, name="Potting soil", desc="One of the bags moves now and then."); P("wk_soil_x", 132, 93, lint=False, name="Potting soil"); P("workbench", 136, 93, name="Potting bench", face="s", desc="Gloves. Left ones. Florian has only the one hand.", station="workbench")
for x, y in ((148, 101), (150, 101), (152, 101), (181, 121), (181, 123)): P("wk_gnomes_%s" % ("x" if x < 180 else "y"), x, y, lint=False, name="Garden gnomes", desc="Nobody moves them. They were arranged differently yesterday.")
for x, y in ((140, 113), (123, 120), (184, 140), (174, 134), (149, 120)): P("wk_gnome_x", x, y, lint=False, name="Garden gnome", desc="It is looking at you. They always look at the path.")
GREEN = ["bush_fern", "bush_fern", "bush_ivy_mound", "bush_hazel", "overgrowth_ivy_a", "overgrowth_moss_a", "overgrowth_moss_b", "overgrowth_ivy_b", "overgrowth_leaves", "bush_bramble", "w_mushrooms"]
[m.keep.add((x + i, y + j)) for x, y in ((153, 112), (166, 118), (160, 124), (175, 121), (168, 102), (149, 127)) for i in (-1, 0, 1) for j in (-1, 0, 1)]; m.scatter(GREEN, 120, rect=(148, 101, 46, 34), floors=["dirt", "mud"]); m.scatter(GREEN, 40, rect=(121, 122, 22, 23), floors=["dirt", "mud"]); m.scatter(["overgrowth_roots_a", "overgrowth_roots_b"], 10, rect=(155, 108, 16, 14), floors=["dirt", "mud", "concrete"])
for x, y in ((127, 97), (139, 97)): lamp(x, y, "#ffd9a0", 6, .7, .03, 3.0)
m.light(163, 116, "#a8ff9a", 7, .45, .06, 2.0); m.light(189, 142, "#d8e8ff", 6, .5, .0, 4.0, **{"if": "not night()"})
for x, y in ((188, 143), (192, 140), (194, 143)): P("rubble_pile", x, y, name="Fallen glass", solid=False, flat=True)

# ================================================================ THE ARCADES
P("wk_fountain", 99, 68, lint=False, name="Fountain of Plenty", desc="Three bowls, what is left of a goddess with a shopping bag, and green water with coins in it. Nobody has ever taken one out. It is the only thing in here that everybody agrees about.", id="wk_fountain"); m.light(102, 71, "#9affd8", 6, .5, .08, 1.4)
P("wk_xmas", 88, 61, lint=False, name="Christmas tree", desc="It went up on the first of November, as every year. It has not come down. The children of four generations believe that it grows here.", lit=ALWAYS, **{"if": LIT}); P("wk_xmas", 88, 61, lint=False, name="Christmas tree", desc="Dark.", **{"if": DARK}); m.light(89, 63, "#ffb060", 6, .9, .1, 2.2, **{"if": LIT})
P("wk_info", 112, 74, lint=False, name="Information", desc="Round, orange, with a lamp one sees from everywhere. The chair behind it is warm.", lit=ALWAYS, id="wk_info", dialogue="wk_info_desk"); m.light(114, 76, "#ffb870", 6, .9, .03, 2.0)
for c, kw in (("flag('wk_grille') or flag('wk_dark')", dict(to="map:weltkauf_office:default", desc="Up to MANAGEMENT. It stopped with the seventh step folding under. The grille has gone.", id="wk_escal")), ("not (flag('wk_grille') or flag('wk_dark'))", dict(dialogue="wk_grille", desc="Up to MANAGEMENT. It stopped with the seventh step folding under. Across it runs a roller grille with three locks, one under the other.", id="wk_grille"))): P("wk_escal_x", 115, 58, lint=False, name="Escalator", **dict(kw, **{"if": c}))
P("wk_kiosk", 88, 70, lint=False, name="Ice & pretzels", desc="SOFT ICE. The machine still turns. What comes out of it is grey and tastes of 2073, and there is a queue on Sundays.", id="wk_kiosk", dialogue="wk_kiosk"); P("wk_clock", 102, 64, lint=False, name="Clock", desc="Four faces. All of them say ten to eight.")
P("wk_banner_x", 97, 57, lint=False, solid=False, name="LAST DAY OF THE SALE", desc="Hung up on the evening of the fifth of November, for one day.", see_through=True)
for x, y in ((106, 60), (90, 76)): P("wk_planter", x, y, lint=False, name="Bench", desc="A round bench about a tub of plastic palms.")
TAN = dict(name="Loudspeaker", desc="It is never quite silent. If one stands close one hears somebody breathe in.", tannoy=True, lit=ALWAYS, lint=False)
for x, y in ((97, 66), (108, 78), (60, 67), (30, 68), (140, 68), (170, 67), (95, 20), (95, 46), (95, 104), (95, 128), (30, 46), (18, 36), (159, 50), (135, 27), (72, 24), (72, 108), (24, 100), (150, 117)): P("wk_horn", x, y, **TAN)
def grove(x, y): P("wk_planter", x, y, lint=False, name="Bench", desc=R.choice(("A round bench about a tub of plastic palms. Names are cut into it. The oldest say 2074.", "Plastic palms. Somebody dusts them; there is a rota.")))
for x in (42, 58, 74, 124, 152, 168): grove(x, 73)
for x, y in ((46, 74), (62, 74), (78, 74), (128, 74), (156, 74)): P("wk_bin", x, y, lint=False, name="Bin", desc="Empty. In here nothing is thrown away. It is a shelf with a hole in it.")
for x in (36, 66, 132, 148): P("wk_palm", x, 67, lint=False, name="Plastic palm")
P("wk_totem_home", 22, 67, lint=False, name="Furniture", lit=ALWAYS); P("wk_totem_food", 133, 67, lint=False, name="Food hall", lit=ALWAYS); P("wk_totem_radio", 37, 80, lint=False, name="Radio & Television", lit=ALWAYS, desc="An arrow. The screens down there are the only light some people ever look at.")
P("wk_totem_style", 95, 33, lint=False, name="Fashion", lit=ALWAYS, desc="Somebody has hung a sheet over the lower half: DO NOT LOOK AWAY."); P("wk_totem_toys", 95, 105, lint=False, name="Toys", lit=ALWAYS); P("wk_totem_garden", 108, 111, lint=False, name="Garden centre", lit=ALWAYS, desc="Under it, by hand: CHILDREN AND SMALL ADULTS ONLY ON A ROPE.")
for x, y in ((40, 78), (128, 78), (106, 50), (106, 100)): P("wk_board_x", x, y, lint=False, name="You are here", desc="A plan of the Weltkauf, lit from behind. The X is in the wrong place. It is in the car park.", lit=ALWAYS, id="wk_plan_%d" % x if y == 78 else None or "wk_plan_%d_%d" % (x, y))
P("wk_kiosk", 160, 77, lint=False, name="Ice & pretzels", desc="Shut. Somebody has lived in it, not long ago, and not for long."); P("wk_clock", 50, 79, lint=False, name="Clock", desc="Ten to eight.")
# the Cross Arcade
for y in (16, 38, 50, 94, 122): grove(101, y)
for x, y in ((105, 17), (105, 39), (105, 95), (100, 123)): P("wk_bin", x, y, lint=False, name="Bin")
P("wk_ropes_x", 98, 12, lint=False, name="Ropes", desc="PLEASE WAIT HERE. They did."); P("wk_ropes_x", 102, 12, lint=False, name="Ropes"); P("wk_clock", 96, 12, lint=False, name="Clock", desc="Ten to eight.")
P("wk_trolley_t_x", 107, 44, lint=False, name="Trolley"); P("wk_kiosk", 106, 86, lint=False, name="Ice & pretzels", desc="STRAWBERRY. SOLD OUT.")
# the entrance: the gates that ring, and what happened to those who tried
for i, x in enumerate((95, 98, 101, 104, 107)): P("wk_arch_y", x, 133, lint=False, name="Anti-theft gate", desc="It rings when something passes that has not been paid for. They were all born in here. None of them has ever been paid for.", lit=ALWAYS, **{"if": SHUT}); P("wk_arch_y", x, 133, lint=False, name="Anti-theft gate", desc="Silent.", **{"if": OPEN})
P("wk_trolleys_y", 94, 137, lint=False, name="Trolleys"); P("wk_trolleys_y", 94, 141, lint=False, name="Trolleys"); P("wk_bin", 109, 137, lint=False, name="Bin"); P("wk_board_x", 96, 128, lint=False, name="You are here", desc="WELCOME TO THE WELTKAUF. Nine hundred metres of arcades, seven departments, everything under one roof. The word everything has been underlined, much later, with a nail.", lit=ALWAYS)
m.container("corpse_bag", 108, 131, items=[["junk_toy", 1], ["wk_tagcoat", 1]], name="Under a coat", desc="Somebody who ran when the gates rang. The shutter is quick. They laid a coat over it and put a price on the coat.", **{"if": SHUT})
# lamps of the arcades: every second one still burns
for x in (30, 52, 72, 126, 141, 156): lamp(x, 74, "#ffe2b8", 9, .5, .0 if x != 126 else .3, 5.5)
for y in (16, 30, 46, 92, 111, 126, 137): lamp(102, y, "#ffe2b8", 9, .5, .0 if y != 46 else .35, 5.5)
m.light(184, 69, "#ff6a48", 5, .7, .3, 2.6); m.light(168, 80, "#ffe2b8", 4, .4, .5, 4.0)
m.light(102, 142, "#dfe8ff", 7, .8, .0, 2.0, **{"if": "not night()"})

# ---- the west end: the returns desk of the Bargain Hunters
for y in (66, 74, 78): P("wk_raid_y", 23, y, lint=False, name="RETURNS", desc="Trolleys, car doors, and dummies on poles with a price tag round their necks. The price is always the same: everything you have.", **{"if": HUNT})
P("wk_loot_y", 17, 71, lint=False, name="Returns desk", desc="BARGAINS. A deep freeze full of what they took, and a till drawer as an ashtray.", **{"if": HUNT}); P("wk_rug_a", 11, 71, lint=False, **{"if": HUNT}); P("wk_armchair_y", 12, 72, lint=False, name="Armchair", desc="Range HANNE. The Showrooms still have a pale square on the carpet where it stood.", **{"if": HUNT})
for i, x in enumerate((9, 12, 15)): P("wk_mattress_x", x, 67, lint=False, name="Mattress", desc="Plastic still on it. They are proud of that.", **{"if": HUNT})
P("fire_barrel", 20, 68, name="Fire barrel", **{"if": HUNT})
m.container("footlocker", 9, 73, loot="bk_arms_t3", name="Guarantee", desc="KEEP THE RECEIPT.", lock=45); m.container("crate_large", 9, 79, loot="bk_supply_t3", name="Returned goods"); m.container("crate", 11, 80, loot="bk_ammo_t2", name="Small parts"); P("wk_trolleys_x", 14, 80, lint=False, name="Trolleys", **{"if": HUNT})
m.light(13, 73, "#ffb060", 5, .7, .05, 2.0, **{"if": HUNT})
# ---- what stands about in the long arcade, from the west to the east
P("wk_trolleys_x", 33, 78, lint=False, name="Trolleys", desc="The Hunters drive them in front of them when they come. One hears the one with the bad wheel from as far as the fountain."); P("wk_trolley_t_x", 37, 70, lint=False, name="Trolley", desc="Tipped over, full of holes. It did its best.")
P("bone_pile", 47, 78, solid=False, name="Bones", desc="Somebody who did not have the receipt."); P("wk_cash", 32, 68, lint=False, solid=False, name="Money", desc="Marks, thousands of them, raked together to be burnt. It burns badly. It always did, says Ninety.")
for x, d in ((50, "x"), (53, "x")): P("wk_rackround", x, 70, lint=False, name="Sale rack", desc="70% OFF. Fashion puts out here what nobody has wanted for a century. Even the Hunters leave it alone.")
P("wk_tag_x", 52, 73, lint=False, name="SALE", desc="EVERYTHING ON THIS RACK. It is meant as a promise.")
for x, y in ((84, 76), (82, 71)): P("wk_dining", x, y, lint=False, name="Table", desc="The tables of the ice parlour. One sits here with an empty cup and watches who goes by. It is what people do on a Saturday.")
P("wk_showcase_x", 66, 72, lint=False, name="Glass case", desc="WEDDING RINGS FROM 199. Empty, and polished every day. There have been four hundred weddings in here, and the same two rings at every one of them."); P("wk_showcase_x", 66, 77, lint=False, name="Glass case", desc="WATCHES. Every one of them stands at eight.")
P("wk_sofa_a_x", 139, 74, lint=False, name="Sofa", desc="DEAR HUSBANDS, PLEASE WAIT HERE. The cushions have kept their shapes, all of them."); P("wk_sofa_b_x", 142, 74, lint=False, name="Sofa", desc="DEAR HUSBANDS, PLEASE WAIT HERE. On the arm somebody has drawn up strokes, in fives. They stop at two hundred and ten."); P("wk_table_low", 140, 76, lint=False, name="Coffee table", desc="A car magazine from October 2073. It has been read to pieces and mended.")
P("wk_trolleys_x", 148, 69, lint=False, name="Trolleys", desc="FOOD HALL. PLEASE BRING THEM BACK. Everybody does."); P("wk_baskets", 130, 68, lint=False, name="Baskets"); P("wk_tins", 120, 69, lint=False, name="Tin pyramid", desc="Empty tins, every one of them washed. It is as far as the Tills let anybody see that there was ever a shortage.")
for x, y, d in ((171, 70, "y"), (173, 69, "y"), (175, 71, "y"), (174, 73, "y")): P("wk_dum_%s_%s" % (R.choice("abcdef"), d), x, y, lint=False, name="Shop dummy", desc="They all look at the same piece of wall. There is nothing there. There is a very clean place on it.")
# ---- the east end: nobody has changed a tube here since the Valets went down
P("stairs_down", 188, 67, id="wk_down", name="Car park", desc="P. Three hundred and ten spaces. The sign says FREE: 0.", to="map:weltkauf_deck:from_mall")
P("wk_dumheap", 176, 78, lint=False, name="Dummies", desc="Somebody carries them here. Or they come here."); P("wk_barricade_x", 163, 67, lint=False, name="Barrier", desc="The Tills put it up in 2139, when the last one came back from the car park with the lights still on in his eyes."); P("wk_barricade_y", 164, 77, lint=False, name="Barrier"); P("wk_trolley_x", 179, 71, lint=False, name="Trolley"); P("bone_pile", 181, 79, solid=False, name="Bones")
m.container("crate", 189, 80, loot="bk_supply_t2", name="Cleaning cupboard")

for i, (x, y, d) in enumerate(((76, 24, "x"), (69, 17, "y"), (81, 35, "x"), (72, 35, "y"), (62, 31, "x"), (91, 26, "x"))): P("wk_dum_%s_%s" % ("abcdef"[i], d), x, y, lint=False, name="Shop dummy", desc="Smooth, pale, no face. EVENING OFF.", **{"if": "flag('wk_dummies_off')"})
m.trigger("wk_meet_ninety", 24, 65, 7, 17, ["dialogue('wk_ninety')"], **{"if": "not flag('wk_met_ninety') and not flag('wk_hunters_gone') and not flag('wk_pass') and alive('wk_ninety')"})
m.trigger("wk_meet_bruno", 88, 107, 3, 11, ["dialogue('wk_bruno')"], **{"if": "not flag('wk_border') and not flag('wk_met_bruno') and alive('wk_bruno')"})

# ================================================================ people (data/actors/weltkauf.json)
import weltkauf_people
weltkauf_people.mall(m, dict(OPEN=OPEN, SHUT=SHUT, DARK=DARK, LIT=LIT, HUNT=HUNT, SNAP=SNAP))

# ================================================================ ways in and out
m.exit(98, 145, 8, 1, to="map:weltkauf:from_mall", label="Under the gate"); m.spawn("default", 102, 141); m.spawn("from_outside", 102, 141)
m.exit(193, 145, 3, 2, to="map:weltkauf:from_garden", label="Out through the broken glass"); m.spawn("from_garden", 192, 142)
m.meta["cut_reach"] = 26; m.spawn("by_hunters", 27, 73); m.spawn("at_grille", 116, 69); m.spawn("at_cabin", 64, 16); m.spawn("from_deck", 187, 70); m.spawn("from_office", 116, 67)
m.meta["display"] = {"if": LIT, "hear": 15}
m.meta["tannoy"] = weltkauf_people.VOICE
m.meta["patrols"] = weltkauf_people.PATROLS
m.meta["voices"] = weltkauf_people.VOICES
# ================================================================ between the halls: bare concrete where the pipes run. Nobody gets in, but the building is one piece, and no black hole yawns between two departments.
def between():
    F = [[bool(m.fl[y][x]) or bool(m.wl[y][x]) for x in range(m.w)] for y in range(m.h)]; fill = set()
    for _ in range(2):                                          # the second time over what the first has filled: then the corners where four halls meet are closed as well
        new = set()
        for lines in ([[(x, y) for x in range(m.w)] for y in range(m.h)], [[(x, y) for y in range(m.h)] for x in range(m.w)]):
            for ln in lines:
                on = [k for k, (x, y) in enumerate(ln) if F[y][x]]
                for a, b in zip(on, on[1:]):
                    if 1 < b - a <= 64: new |= set(ln[a + 1:b])
        for x, y in new: F[y][x] = True
        fill |= new
    for x, y in fill: m.fl[y][x] = "concrete"; m.keep.add((x, y))
    for y in range(m.h):                                        # closed: one strip after the other
        row = sorted(x for x, q in fill if q == y)
        while row:
            n = 1
            while n < len(row) and row[n] == row[0] + n: n += 1
            m.block(row[0], y, n, 1, 1); row = row[n:]
    return len(fill)
between()
if __name__ == "__main__":
    ok = m.validate(); m.save(); print("weltkauf_mall", "OK" if ok else "HAS PROBLEMS", len(m.props), "props", len(m.actors), "actors")
