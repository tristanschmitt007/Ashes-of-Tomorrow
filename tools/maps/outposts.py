"""The ten posts that change hands (data/fronts.json, scripts/systems/fronts.gd, scripts/world/ext/front.gd; docs/ARCHITECTURE.md section 51).
Run: ~/tools/venv/bin/python tools/maps/outposts.py [op_gantry ..]      -> data/maps/op_*.json   (pieces: tools/art_outposts.py, flags: tools/art_flags.py)
Every post is one small place somebody would really want: something that works, somewhere to sleep, somewhere to lie with a gun, a pole. Who stands there is not written here: "front" says
where (spots: the first is whoever is in charge), where the others lie when they want it (attack), where they come from (from), and where the dead are put (graves).
What belongs to the holder carries op_goods=True: taking it is theft as long as somebody sits there, and not if nobody does."""
import sys, os, random, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from kladivo_works import say, txt
for f in ("grass_lush", "meadow", "asphalt_overgrown", "moss", "farmland", "orchard_grass", "forest_floor", "leaf_litter", "alpine_rock", "snow", "swamp_mud"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)
STONE = "concrete"
ONLY = [a for a in sys.argv[1:] if a.startswith("op_")]
NIGHT = {"from": 18, "to": 7}
def start(id, name, w, h, floor, region, biome, text, **kw):
    m = Map(id, name, w, h, floor=floor, music="wasteland", amb="wind", region=region, biome=biome, on_enter=["shells()"], first_enter=[txt(name, text), "xp(25)"], **dict(dict(weather=["clear", "overcast", "overcast", "rain", "fog", "clear"], spawn_face=5), **kw))
    m.rng = random.Random(sum(map(ord, id)) * 7); return m
def house(m, kid, x, y, id, name, enter=None):
    o = maplib.KIT[kid]["org"]; m.kit(kid, x + o[0], y + o[1], id=id, name=name, pave=None, enter=enter, lit=NIGHT); q = maplib.KIT[kid]["inner"][0]; m.light(x + q[0] + q[2] // 2, y + q[1] + q[3] // 2, "#ffc27a", 6.5, .95, .05, 2.0)
    return lambda p, a, b, r=0, **k: m.prop(p, x + a, y + b, r, lint=False, **k)
def P(m): return lambda p, x, y, r=0, **k: m.prop(p, x, y, r, lint=False, **k)
def pole(m, x, y):
    m.prop("op_pole", x, y, id="op_pole", lint=False, name="Pole", dialogue="op_flag", desc="Seven metres of pole, white once. One can see it from a long way off, and that is what it is for.")
def fire(m, x, y, desc="Somebody has hung a kettle over it. It is the only thing here that all of them have been glad to take over.", seats="ew"):
    p = P(m); p("campfire", x, y, id="op_fire", name="Fire", lit={"from": 17, "to": 8}, desc=desc); m.blob(x + .5, y + .5, 2.4, "dirt", .2)
    if "n" in seats: p("bench", x - 1, y - 2, solid=False, name="Bench")
    if "s" in seats: p("bench", x - 1, y + 2, solid=False, name="Bench")
    if "e" in seats: p("bench", x + 2, y, 1, solid=False, name="Bench")
    if "w" in seats: p("bench", x - 2, y, 1, solid=False, name="Bench")
def box(m, k, x, y, n, d, loot="crate", r=0, **kw): return m.container(k, x, y, r=r, lint=False, loot=loot, name=n, desc=d, op_goods=True, **kw)
# What goes together stands together: stores under a roof, tools on a bench, an engine with a cable that leads to what it is for. Nothing lies about on its own (Tristan, 2 January 2027).
def store(m, x, y, d, text, r=0, loot="crate", n="Stores", **kw): return m.container("op_store_" + "xy"[r], x, y, lint=False, loot=loot, name=n, desc=text, op_goods=True, **dict(dict(id=d), **kw))
def work(m, x, y, d, text, r=0, n="Workbench", **kw): return m.container("op_work_" + "xy"[r], x, y, lint=False, loot="toolbox", name=n, desc=text, op_goods=True, **dict(dict(id=d), **kw))
def engine(m, x, y, text, *to):
    """a generator; `to`: for each cable the points it goes over, from the switch on"""
    m.prop("op_genset_x", x, y, lint=False, name="Generator", desc=text)
    for c in to: m.meta.setdefault("cables", []).append({"at": [[x + 2.16, y + 2.03]] + [list(q) for q in c]})
def tube(m, *at): m.meta.setdefault("cables", []).append({"kind": "pipe", "at": [list(q) for q in at]})
def bags(m, at, d="Sandbags. They have been filled, emptied, and filled again, and by now half of it is moss."):
    for x, y, r in at: m.prop("sandbags", x, y, r, lint=False, name="Sandbags", desc=d)
def front(m, spots, attack, frm, graves, ex):
    m.meta["front"] = dict(spots=[list(s) for s in spots], attack=[list(s) for s in attack], **{"from": list(frm)}, pole="op_pole", graves=[list(g) for g in graves])
    for s in list(spots) + list(attack) + [frm] + list(graves): m.keep.add((s[0], s[1]))
    for x, y, w, h, n in ex: m.exit(x, y, w, h, to="world", name=n)
def woods(m, trees, bushes, n, nb, rects, floors, far=2.6):
    for r, k in rects: m.scatter(trees, int(n * k), rect=r, floors=floors)
    for r, k in rects: m.scatter(bushes, int(nb * k), rect=r, floors=floors)
def done(m, spawn):
    m.spawn("default", *spawn); m.spawn("from_world", *spawn); m.validate(); m.save()
JOBS = {}
def job(f): JOBS["op_" + f.__name__] = f; return f

# ---------------------------------------------------------------- six dead lanes, and a gantry one can see everything from
@job
def gantry():
    W, H = 62, 68
    m = start("op_gantry", "The Gantry", W, H, "meadow", "rhine_republics", "plains", "Six lanes, and grass in all of them. Across them stands a gantry with three signs on it, and the signs still know exactly where everything is.\n\nOn top of it, between SANKT GEREON and ZOLL, somebody has hung out a shirt.")
    p = P(m); m.patches("grass_lush", 40, 2, 5); m.patches("dirt", 6, 1, 2)
    m.fill(22, 0, 17, H, "asphalt_overgrown"); m.patches("asphalt", 42, 1.4, 3.6, rect=(22, 0, 17, H), only=["asphalt_overgrown"]); m.patches("grass_lush", 26, .7, 1.5, rect=(22, 0, 17, H), only=["asphalt_overgrown", "asphalt"])
    m.fill(29, 0, 2, 31, "grass_lush"); m.fill(29, 46, 2, 22, "grass_lush"); m.fill(28, 31, 4, 15, "concrete_cracked")
    for x in range(22, 39):
        for y in range(26, 50): m.keep.add((x, y))
    sy = 30                                                                                # the gantry: two legs, and what goes across
    p("op_leg", 22, sy, name="Leg of the gantry", desc="A lattice column with a ladder inside it. The rungs are shiny in the middle."); p("op_leg", 36, sy, name="Leg of the gantry", desc="A lattice column. Somebody has scratched a line into it for every day, then for every week, and then a face.")
    p("op_span_x", 23, sy, id="op_span", solid=False, see_through=True, zb=1.2, name="The gantry", desc="SANKT GEREON. EISENHEIM. TOLL. There are more holes in the last one than in the others.")
    p("op_booth_x", 28, 35, id="op_booth", name="Toll booth", desc="STOP AND PAY. The slot has been filed wider. Apparently people have been paying in other things.", lit=NIGHT, light=dict(color="#ffcf8a", r=6, e=.9, flicker=.03, z=1.8))
    p("hm_gate_dn_x", 23, 38, name="Barrier", desc="Down. It weighs nothing, and nobody has ever walked round it."); p("hm_gate_up_x", 32, 38, name="Barrier", solid=False, desc="Up. It has not come down for a hundred years, and everybody runs a little when they are under it.")
    for x, y, t, d in ((23, 52, "w_wreck_sedan_r", "It was third in the queue. The window is down, and there is a coin on the sill."), (26, 58, "w_wreck_wagon_red_r", "Two sledges on the roof. It was November."), (33, 54, "w_wreck_burnt", "It did not burn in the war. Somebody was cold."), (33, 62, "w_wreck_sedan_r", "A road map on the back seat, folded properly. That is how one knows nobody has used it.")):
        p(t, x, y, name="A car in the queue", desc=d)
    p("truck_wreck_r", 24, 8, name="A lorry", desc="Somebody has lived in it, and moved out in good order."); p("w_wreck_van_yellow", 34, 14, name="A van", desc="POST. It is still waiting to be let through."); p("car_wreck", 25, 19, name="A wreck")
    bags(m, ((23, 43, 0), (25, 43, 0), (32, 43, 0), (34, 43, 0))); p("barricade", 28, 44, name="Barricade", desc="Road signs, mostly. GIVE WAY is in front."); p("tank_trap", 30, 45, name="Tank trap")
    # where they live: on the grass to the left of the road, behind the gantry's leg
    m.road([(21, 38), (15, 38), (11, 36)], "dirt", 2); m.blob(13, 36, 6.5, "dirt", .25)
    p("tent", 8, 31, name="Tent", desc="Three mats, and one pillow that they take in turns."); p("tent", 12, 30, name="Tent"); fire(m, 13, 36, seats="ws")
    p("water_tank", 17, 31, name="Water tank", desc="Rain off the gantry, by way of a gutter, a boot and a hose."); p("dm_rope_a_x", 7, 41, solid=False, name="Washing line", desc="Two shirts, and a flag of somebody who used to be here. It makes a good tea towel.")
    store(m, 7, 34, "p29", "TOLLS, it says on the first crate. Tins, string, one shoe. People pay in what they have.", 1, n="Tolls"); work(m, 17, 34, "p30", "Everything for the lamp on the gantry, and for whatever drives up and doesn't drive on."); box(m, "footlocker", 10, 33, "Chest", "Locked with a piece of wire and a request.", "locker")
    engine(m, 29, 31, "It runs for ten minutes in the evening, to see who is coming. One cable goes to the booth, and one goes up to the lamp on the gantry.", [(31.0, 34.2), (30.6, 35.2, .5)], [(33.4, 32.9), (36.3, 32.1)]); pole(m, 20, 41)
    for y in (32, 35, 39, 42): p("op_block_y", 36, y, name="Concrete block", desc="Once they kept two lanes apart. Now they keep everybody in the one where one pays.")
    p("sign_road_closed", 27, 47, name="Sign", desc="ROAD CLOSED. Under it, in chalk: *depends*.")
    for x in (21, 39):
        for y in list(range(1, 25, 7)) + list(range(50, 66, 7)): p("lamp_post", x, y, name="Lamp", desc="It has leaned over to look at the road.")
    G = ["meadow", "grass_lush"]; T = ["tree_birch_green", "tree_oak", "g_oak_green", "tree_birch_green", "g_sapling_green"]; B = ["bush_sloe_green", "bush_rosehip_green", "g_bush_round_green", "g_bush_berry_green"]
    woods(m, T, B, 10, 9, (((0, 0, 20, 27), 1.1), ((42, 0, 20, 30), 1.1), ((42, 44, 20, 24), .9), ((0, 46, 20, 22), .9), ((46, 30, 16, 14), .4)), G)
    front(m, [(26, 40, 2), (34, 42, 2), (24, 42, 2), (15, 37, 0), (37, 34, 0)], [(27, 60, 6), (31, 59, 6), (36, 60, 6), (24, 60, 6), (30, 64, 6)], (30, 65), [(45, 40), (47, 40), (49, 40), (45, 43), (47, 43), (49, 43), (51, 40), (51, 43)], [(20, H - 2, 21, 2, "South"), (20, 0, 21, 2, "North")]); done(m, (36, 63))

# ---------------------------------------------------------------- a pumpjack that has never stopped
@job
def pump():
    W, H = 62, 56
    m = start("op_pump", "Eleven Litres", W, H, "dirt", "iron_basin", "wasteland", "You hear it an hour before you see it. It creaks, and then it sighs, and then for the length of a held breath there is nothing at all.\n\nIt nods. It has been saying yes to somebody since before the war. Eleven litres a day, and people have died for each of them.", weather=["overcast", "clear", "ash", "overcast", "clear", "rain"])
    p = P(m); m.patches("ash", 26, 2, 5); m.patches("gravel", 20, 1.5, 4); m.patches("grass_dry", 22, 1.5, 4)
    m.road([(0, 40), (18, 39), (34, 37), (48, 40), (62, 41)], "gravel", 4)
    m.fill(19, 15, 24, 15, "gravel"); m.patches("dirt", 10, 1, 2.4, rect=(19, 15, 24, 15)); m.patches("mud", 7, .8, 1.8, rect=(20, 17, 20, 10)); m.fill(20, 18, 9, 4, "concrete_cracked"); m.fill(33, 23, 9, 4, "concrete_cracked")
    p("op_jack_0", 21, 19, id="op_jack", name="Pumpjack", use=["op_use('pump')"], desc="One stroke in eight seconds. They have tried to stop it, once, to see how. It lifted four men off the ground, politely, and set them down again.")
    p("op_jack_4", 34, 24, id="op_jack_b", name="The other one", desc="It gives nothing. It hasn't given anything for eighty years. It keeps the first one company.")
    p("hm_tank_x", 39, 15, name="Tank", desc="Somebody has painted a line on it, and next to it: OURS. Above that there are five more lines."); p("hm_tank_x", 39, 18, name="Tank"); p("pipe_cluster", 36, 16, name="Pipes")
    tube(m, (28.1, 20.3), (35.4, 20.3), (35.4, 16.5), (36.2, 16.5)); tube(m, (37.9, 16.3), (39.3, 16.3)); tube(m, (40.9, 24.5), (40.9, 19.3))
    for x, y in ((45, 16), (46, 16), (45, 17), (46, 17), (45, 18)): p("barrel", x, y, name="Barrel", desc="Full. That is rarer than one would think.")
    Q = house(m, "wh_box_s", 4, 15, "op_hut", "The pump hut", [say("It smells of oil, feet and onions. The creak comes through the floor.")])
    Q("bunk", 1, 1, name="Bunk", desc="One learns to sleep in time with it."); Q("bunk", 4, 1, name="Bunk", desc="Somebody has carved into the frame: IT SAYS YES."); box(m, "footlocker", 7, 16, "Chest", "What four people own.", "locker"); Q("stove", 12, 1, name="Stove", lit={"from": 0, "to": 24}, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8), desc="It burns what the thing outside brings up.")
    Q("f_table_trestle", 9, 2, name="Table", desc="A game of cards, face down. They know each other."); Q("chair", 8, 2, solid=False); Q("chair", 10, 3, 1, solid=False); Q("shelf", 10, 1, name="Shelf", desc="Onions. And eleven glass jars in a row, one for each litre, for show.")
    bags(m, ((26, 33, 0), (28, 33, 0), (37, 33, 0), (39, 33, 0), (44, 26, 1), (44, 28, 1))); p("barricade", 31, 33, name="Barricade", desc="Half a fence, a bedstead, a door with a number on it.")
    fire(m, 15, 30, "They don't light it near the barrels. They did once.", "nw"); p("tent", 9, 29, name="Tent", desc="For whoever snores."); store(m, 18, 15, "p34", "VALVES, it says on the largest crate. The rest is what they have put there since.", 1, "toolbox"); box(m, "w_ammo_box", 40, 32, "Ammunition box", "There is more air in it than one would like.", "crate")
    p("handcart", 44, 20, name="Cart", desc="Once a week it takes two barrels to whoever is paying this week."); p("water_tank", 15, 23, name="Water tank", desc="WATER. Somebody has underlined it twice.")
    engine(m, 18, 21, "For the light in the hut. It drinks one of the eleven litres, and nobody mentions it.", [(19.2, 23.2), (17.9, 21.9), (17.7, 21.1, .2), (17.7, 21.1, 1.5)]); pole(m, 34, 31)
    p("tank_trap", 41, 35, name="Tank trap"); p("tank_trap", 24, 35, name="Tank trap")
    G = ["dirt", "ash", "grass_dry", "gravel"]; T = ["tree_dead", "tree_dead_b", "g_dead_forked", "tree_dead_broken", "g_dead_gnarled"]; B = ["bush_dead_thorn", "bush_dry", "g_bush_thorn", "rock_small", "rock_large"]
    woods(m, T, B, 7, 10, (((0, 0, 62, 12), 1.3), ((46, 12, 16, 20), .7), ((0, 45, 62, 11), 1.1), ((0, 12, 6, 22), .3)), G)
    front(m, [(32, 29, 2), (29, 32, 2), (38, 32, 2), (13, 27, 1), (43, 27, 0)], [(33, 47, 6), (28, 46, 6), (38, 47, 6), (43, 46, 6), (24, 48, 6)], (36, 53), [(50, 20), (52, 20), (54, 20), (50, 23), (52, 23), (54, 23), (50, 26), (52, 26)], [(0, 34, 2, 12, "West"), (W - 2, 35, 2, 12, "East"), (20, H - 2, 30, 2, "South")]); done(m, (57, 42))

# ---------------------------------------------------------------- the sawmill
@job
def mill():
    W, H = 62, 58
    m = start("op_mill", "The Quiet Saw", W, H, "forest_floor", "rhine_republics", "forest", "It smells of resin. That is the first thing, and then one notices what is missing: there is no sound at all.\n\nIn a clearing stands a saw as tall as a child, with a trunk in it. It is cut halfway through. Whoever did that put down his gloves beside it, one on top of the other, and went to see what the noise was.", weather=["overcast", "fog", "clear", "rain", "overcast", "fog"])
    p = P(m); m.patches("moss", 46, 1.5, 4); m.patches("leaf_litter", 18, 1.5, 3)
    m.blob(31, 28, 15, "dirt", .22); m.patches("leaf_litter", 14, 1, 2.4, rect=(17, 15, 28, 27), only=["dirt"]); m.patches("moss", 8, .8, 1.8, rect=(17, 15, 28, 27), only=["dirt"]); m.road([(31, 30), (34, 44), (33, 58)], "dirt", 4); m.road([(40, 26), (52, 24), (62, 25)], "dirt", 3)
    p("op_saw_x", 28, 23, id="op_saw", name="The saw", desc="Oak, iron, and a blade with sixty-two teeth. Two are missing. They are in the trunk, and that is why everybody stopped.")
    for x, y, d in ((18, 19, "Spruce. Cut before the sides had agreed on whose spruce it was."), (18, 24, "Moss on the north side, and a wren on the south side."), (38, 16, "Spruce, thirty metres, in three pieces.")): p("op_logs_x", x, y, name="Trunks", desc=d)
    for x, y in ((38, 30), (43, 30), (38, 33), (43, 33), (26, 31)): p("op_planks_x", x, y, name="Boards", desc="Laid up to dry, with laths between them, by somebody who meant to come back in spring.")
    p("log_fallen", 46, 20, name="Trunk"); p("handcart", 34, 27, name="Cart", desc="For four boards. They always take six.")
    Q = house(m, "gw_cab_c_s", 22, 7, "op_cabin", "The sawyers' hut", [say("Sawdust in every crack, and a calendar that somebody has gone on ruling by hand.")])
    for a in (1, 4, 7): Q("bunk", a, 1, name="Bunk", desc="Boards. They had enough of those.")
    Q("stove", 12, 1, name="Stove", lit={"from": 0, "to": 24}, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8), desc="It has never in its life been cold."); Q("f_dresser_kitchen", 10, 1, name="Dresser", container={"loot": "kitchen"}, op_goods=True, desc="Eleven cups, and all of them have a splinter in them."); Q("f_table_trestle", 9, 4, name="Table", desc="Made here. One can tell because it is straight."); Q("chair", 8, 4, solid=False); Q("chair", 11, 5, 1, solid=False); box(m, "footlocker", 24, 11, "Chest", "Gloves, mostly left ones.", "locker"); Q("shelf", 1, 3, 1, name="Shelf", desc="Files for the teeth, from coarse to fine. Somebody has dusted them.")
    fire(m, 21, 33, "Offcuts. It is the only post on the line where nobody steals the chairs.", "ns"); p("tent", 15, 31, name="Tent", desc="The hut has three bunks."); work(m, 30, 20, "p31", "Files, a vice, spare teeth. On the board somebody has written FINGERS: 9. Underneath, in another hand: 8."); store(m, 36, 8, "p32", "Nails, and tins that look like nails.", 1)
    bags(m, ((29, 39, 0), (36, 39, 0), (38, 39, 0), (47, 27, 1), (47, 29, 1))); p("op_planks_x", 24, 39, name="Boards", desc="Good oak. It has stopped eleven bullets, and the grain is better for it."); pole(m, 33, 35)
    G = ["forest_floor", "moss", "leaf_litter"]; T = ["tree_spruce", "tree_spruce", "tree_spruce_black", "tree_fir_young", "tree_fir_young_b", "tree_pine_green"]; B = ["bush_fern", "g_fern", "g_bracken", "bush_hazel_autumn", "bush_juniper"]
    woods(m, T, B, 24, 16, (((0, 0, 20, 18), 1), ((0, 18, 13, 40), 1.1), ((38, 0, 24, 14), .9), ((51, 34, 11, 24), .8), ((49, 12, 13, 10), .3), ((12, 48, 15, 10), .45), ((40, 49, 9, 9), .3)), G)
    front(m, [(31, 29, 2), (37, 38, 2), (30, 38, 2), (46, 27, 0), (22, 31, 1)], [(33, 51, 6), (30, 50, 6), (36, 51, 6), (39, 49, 6), (28, 52, 6)], (34, 56), [(8, 26), (10, 26), (8, 29), (10, 29), (8, 32), (10, 32), (8, 35), (10, 35)], [(28, H - 2, 12, 2, "South, to the road"), (W - 2, 20, 2, 10, "East")]); done(m, (57, 25))

# ---------------------------------------------------------------- four thousand drawers
@job
def seed():
    W, H = 64, 58
    m = start("op_seed", "The Seed House", W, H, "orchard_grass", "red_orchard", "orchard", "A white house, a gravel path, nine glass beds in three rows. The path has been raked.\n\nOn the door there is an enamel plate: PLEASE CLOSE. Round the keyhole there are bullet holes, and the door is closed.")
    p = P(m); m.patches("meadow", 30, 2, 4.5); m.patches("leaf_litter", 26, 1.2, 3)
    m.fill(17, 22, 30, 20, "grass_lush"); m.road([(31, 20), (31, 44), (31, 58)], "gravel", 3); m.road([(18, 32), (46, 32)], "gravel", 2); m.road([(46, 32), (64, 33)], "dirt", 3)
    X, Y = 23, 9; Q = house(m, "k_alder_s", X, Y, "op_house", "The Seed House", [say("It is cool, dry and dark, and it smells of paper. Forty-one thousand drawers were planned. Four thousand were built, and they are full.")])
    # the long back wall: drawers; a table under the window to sort on; where they sleep now
    for a, k in ((5, "rg_drawers"), (8, "rg_drawers_b")): Q(k, a, 2, name="Seed drawers", desc="RYE. RYE, BLACK. RYE, GRANDMOTHER'S. Each with a date, a field, and a name.")
    Q("rg_drawers", 2, 5, 1, name="Seed drawers", id="op_drawers", use=[say("You pull one out. APPLE, unknown, tree behind the school, sweet. Nine pips in a twist of newspaper. You push it in again until it clicks.")], desc="APPLES, A to K.")
    Q("rg_table", 7, 5, name="Sorting table", desc="A lamp, a pair of tweezers, and a heap of lentils that somebody has divided into good and bad."); Q("chair", 8, 6, solid=False); box(m, "footlocker", X + 11, Y + 8, "Chest", "Blankets, and a packet marked NOT TO BE EATEN.", "locker")
    for j, y in enumerate((26, 29, 35)):
        for i, x in enumerate((19, 23, 36, 40)): p("op_frame_x", x, y, name="Cold frame", desc=("Lettuce. It has been lettuce under five flags.", "Little green hooks, in rows, each with a label. They come up without asking who is in charge.", "One pane is a windscreen.", "Leeks. Somebody has drawn a face on the label.")[(i + j) % 4], **({"container": {"items": [["herb_woundwort", 1]]}, "op_goods": True} if (i, j) == (1, 1) else {}))
    p("dm_garden_a_x", 18, 39, name="Bed", desc="Beans on strings."); p("dm_garden_b_x", 38, 39, name="Bed", desc="Cabbages, and marigolds against whatever eats cabbages."); p("fl_scarecrow", 26, 39, name="Scarecrow", desc="It wears a helmet of the Directorate and a cloak of the Roots. Nobody has shot at it since.")
    for g in ((16, 21, 22, 21), (39, 21, 47, 21), (16, 21, 16, 43), (16, 43, 29, 43), (34, 43, 47, 43), (47, 35, 47, 43), (47, 21, 47, 30)): m.fence(*g, lint=False, name="Fence")
    p("water_tank", 43, 22, name="Rain butt", desc="One dips, one doesn't drink."); p("well", 36, 23, name="Well")
    fire(m, 52, 24, "As far away from the seeds as the fence lets one.", "ns"); p("tent", 54, 19, name="Tent"); p("tent", 50, 18, name="Tent", desc="They are not allowed to sleep in the house. They snore, and the lentils jump."); store(m, 57, 20, "p114", "Supplies. It is full of things that will never grow.")
    work(m, 39, 22, "p115", "String, a knife, labels, more labels.", n="Gardener's bench"); bags(m, ((27, 47, 0), (34, 47, 0), (36, 47, 0), (50, 31, 1), (50, 33, 1))); pole(m, 35, 20)
    p("bench", 27, 21, solid=False, name="Bench", desc="Whoever has guard sits here and shells peas.")
    T = ["tree_apple_red", "tree_apple", "tree_apple_red"]
    for x0, x1, y0, y1 in ((3, 14, 4, 54), (50, 62, 40, 55), (3, 20, 4, 16)):
        for y in range(y0, y1, 6):
            for x in range(x0, x1, 5):
                if m.free(x, y): p(m.rng.choice(T), x + m.rng.choice((0, 0, 1)), y, name="Apple tree", desc="Planted in a row, and it has remembered.")
    woods(m, ["tree_birch_autumn", "tree_apple_red"], ["bush_rosehip_autumn", "bush_bramble", "bush_hazel_autumn", "bush_sloe_autumn"], 5, 12, (((40, 0, 24, 15), 1), ((0, 0, 22, 58), .9), ((16, 49, 13, 9), .3), ((36, 49, 14, 9), .3), ((52, 36, 12, 22), .5)), ["orchard_grass", "meadow", "leaf_litter"])
    front(m, [(33, 22, 2), (28, 46, 2), (35, 46, 2), (49, 32, 0), (52, 26, 7)], [(32, 54, 6), (29, 53, 6), (35, 54, 6), (38, 53, 6), (26, 54, 6)], (32, 56), [(56, 29), (58, 29), (60, 29), (56, 37), (58, 37), (60, 37), (54, 37), (62, 29)], [(24, H - 2, 18, 2, "South"), (W - 2, 27, 2, 12, "East, to Apfelhain")]); done(m, (60, 34))

# ---------------------------------------------------------------- twenty-two metres of listening
@job
def mast():
    W, H = 60, 58
    m = start("op_mast", "Long Ear", W, H, "alpine_rock", "alpine_vaults", "mountains", "A bare shoulder of the mountain, a mast in red and white, and a wind that has been looking for it all morning.\n\nHalfway up sits somebody in a tarpaulin with a pair of headphones on. He puts a finger to his lips. It is meant for you, or for the mountain.", weather=["clear", "overcast", "snow", "clear", "fog", "snow"])
    p = P(m); m.patches("gravel", 24, 1.5, 4); m.patches("moss", 16, 1.2, 3); m.patches("grass_dry", 16, 1.4, 3); m.patches("snow", 24, 1.6, 4.5)
    m.road([(0, 46), (14, 42), (26, 36), (31, 30)], "gravel", 3); m.road([(28, 36), (36, 46), (38, 58)], "gravel", 3); m.blob(33, 24, 9, "gravel", .2)
    p("op_mast", 34, 19, id="op_mast", name="The mast", use=["op_use('mast')"], light=dict(color="#ff5040", r=7, e=.8, flicker=0, z=4), lit=NIGHT, desc="Twenty-two metres. Three dishes, a horn, a seat. On a clear night, they say, one can hear the sea arguing with itself.")
    Q = house(m, "gw_cab_b_s", 13, 15, "op_hut", "The listeners' hut", [say("Warm, and full of wires. Everybody in here talks quietly, from habit.")])
    Q("bunk", 1, 1, name="Bunk", desc="Whoever has been up there gets this one, and the blanket."); Q("bunk", 1, 3, name="Bunk"); Q("lr_telegraph", 4, 1, name="Receiver", id="op_radio", use=["op_use('mast')"], desc="Two dials, and a pencil on a string. The last page says: *static, static, somebody laughing, static*.") ; Q("chair", 5, 2, solid=False); Q("stove", 8, 1, name="Stove", lit={"from": 0, "to": 24}, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8), desc="A kettle that has been told not to whistle.")
    Q("f_table_trestle", 6, 4, name="Table", desc="A map with pins in it. Under the map there is another map with other pins."); box(m, "footlocker", 14, 20, "Chest", "Batteries, sorted by how dead they are.", "locker")
    engine(m, 39, 19, "It is down for the night, so that they can hear. One cable goes to the mast, and one goes to the hut.", [(39.0, 21.8), (37.0, 21.3, .5)], [(38.6, 22.6), (33.0, 22.8), (27.0, 22.0), (23.9, 21.0), (23.5, 20.6, 1.7)]); p("barrel", 42, 19, name="Barrel"); p("barrel", 42, 20, name="Barrel"); work(m, 39, 16, "p125", "For up there. Every tool has a string on it, and every string has a loop for the wrist."); store(m, 24, 15, "p126", "All of it has been brought up on somebody's back.", 1)
    fire(m, 25, 29, "Small, and behind a wall. Nobody up here wants to be seen from far away, apart from the red lamp on top of it all.", "nw"); p("tent", 19, 29, name="Tent", desc="Guyed to a rock, and the rock guyed to another rock.")
    bags(m, ((27, 39, 0), (34, 41, 0), (36, 41, 0), (22, 33, 1), (22, 35, 1))); p("barricade", 30, 38, name="Barricade") ; pole(m, 31, 32)
    for x, y, k in ((45, 15, "rock_large"), (47, 16, "rock_small"), (46, 30, "rock_large"), (9, 31, "rock_large"), (11, 33, "rock_small"), (23, 47, "rock_large"), (25, 49, "rock_small"), (22, 49, "rock_small")): p(k, x, y, name="Rock", desc="It came down one night, and it is staying.")
    G = ["alpine_rock", "gravel", "moss", "grass_dry", "snow"]; T = ["tree_fir_wind", "tree_spruce", "tree_fir_young", "tree_fir_wind", "tree_snag"]; B = ["bush_juniper_low", "rock_small", "bush_juniper_low", "bush_juniper", "rock_small"]
    woods(m, T, B, 11, 12, (((0, 0, 60, 10), 1.5), ((48, 10, 12, 48), .9), ((0, 10, 9, 30), .6), ((8, 48, 26, 10), .5)), G)
    front(m, [(33, 25, 2), (28, 38, 2), (35, 40, 2), (23, 34, 3), (27, 27, 1)], [(37, 51, 6), (33, 50, 6), (40, 50, 6), (36, 54, 6), (31, 52, 6)], (38, 56), [(50, 14), (52, 14), (54, 14), (50, 17), (52, 17), (54, 17), (50, 20), (52, 20)], [(30, H - 2, 18, 2, "Down, to the south"), (0, 38, 2, 14, "Down, to the west")]); done(m, (5, 45))

# ---------------------------------------------------------------- three tubes of barley
@job
def silo():
    W, H = 70, 62
    m = start("op_silo", "Barley Three", W, H, "meadow", "salt_kingdoms", "plains", "Three concrete tubes under one tin roof, and you have been walking towards them since yesterday. There is nothing else out here to walk towards.\n\nAt the foot of each tube there is a spout. Under the first one lies barley, under the second one lie pigeons, and under the third one a man in a deck chair, with his hat over his face.")
    p = P(m); m.patches("grass_lush", 26, 2, 5); m.patches("dirt", 8, 1.2, 3)
    for y0 in (4, 40, 48): m.fill(44 if y0 > 30 else 48, y0, 24 if y0 > 30 else 20, 7, "farmland")                # the fields, in strips
    m.fill(2, 46, 20, 12, "farmland")
    m.fill(20, 16, 36, 15, "gravel"); m.patches("dirt", 14, 1.2, 2.6, rect=(20, 16, 36, 15)); m.road([(0, 36), (22, 35), (48, 34), (70, 32)], "dirt", 4); m.road([(38, 34), (37, 50), (36, 62)], "dirt", 3)
    p("op_silo_x", 31, 14, id="op_silo", name="The silos", use=["op_use('silo')"], desc="1, 2, 3. Somebody climbed up there on a rope to paint that, and took trouble over the 3.")
    Q = house(m, "gw_farm_s", 8, 15, "op_barn", "The granary", [say("Sacks up to the ceiling, and behind them, in the warm, where they live.")])
    for a in (1, 4, 7): Q("bunk", a, 1, name="Bunk", desc="On sacks. There are worse beds, and they don't sprout.")
    for a, b in ((12, 1), (13, 1), (14, 1), (13, 2), (14, 2), (14, 3)): Q("sack_pile", a, b, name="Sacks", desc="BARLEY. SALT KINGDOMS PROPERTY. Crossed out four times.")
    Q("stove", 10, 1, name="Stove", lit={"from": 0, "to": 24}, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8), desc="Flat bread on the lid."); Q("lr_long_table", 8, 5, name="Table", desc="For ten. They lay it for as many as there are."); Q("bench", 9, 4, solid=False, name="Bench"); Q("bench", 9, 7, solid=False, name="Bench"); box(m, "footlocker", 9, 19, "Chest", "Flour on everything.", "locker"); Q("f_dresser_kitchen", 1, 6, 1, name="Dresser", container={"loot": "kitchen"}, op_goods=True, desc="Bread, and things to put on bread.")
    p("handcart_sacks", 45, 21, name="Cart", desc="Ready to go. It has been ready to go for three owners."); p("handcart", 45, 23, name="Cart", desc="Empty. It is waiting for the first one to come back."); store(m, 25, 21, "p23", "Under the top crate there is a second one, and under that a mouse.", 1); work(m, 45, 16, "p24", "For the lift. It has had a new rope, a new motor and a new cage, and it is still the old lift."); p("hd_scales_x", 41, 21, name="Scales", desc="They are honest. It is the thumb one has to watch.")
    for x, y in ((49, 16), (50, 16), (50, 17), (49, 17)): p("barrel", x, y, name="Barrel", desc="The second thing one can make out of barley.")
    fire(m, 26, 27, "One roasts barley on it, and calls that coffee.", "ne"); p("water_tank", 25, 18, name="Water tank"); p("fl_scarecrow", 54, 44, name="Scarecrow", desc="The pigeons sit on it."); pole(m, 46, 30)
    bags(m, ((31, 38, 0), (33, 38, 0), (41, 38, 0), (43, 38, 0), (55, 29, 1), (55, 31, 1))); p("barricade", 28, 38, name="Barricade", desc="A harrow. It works better here than it ever did in the field.")
    for x in range(45, 67, 4):
        for y in (42, 50): p("g_bunchgrass", x, y, solid=False, name="Barley", desc="It sows itself by now.")
    for x in range(3, 21, 3):
        for y in (48, 51, 54): p("g_bunchgrass", x, y, solid=False, name="Barley", desc="It sows itself by now.")
    G = ["meadow", "grass_lush"]; T = ["tree_oak", "g_oak_green", "tree_birch_green", "tree_willow"]; B = ["bush_sloe_green", "bush_rosehip_green", "g_bush_round_green", "g_bush_berry_green"]
    woods(m, T, B, 7, 9, (((0, 0, 46, 12), 1), ((58, 12, 12, 18), .5), ((24, 42, 11, 20), .2), ((0, 20, 7, 14), .2)), G)
    front(m, [(38, 24, 2), (32, 37, 2), (42, 37, 2), (54, 30, 0), (27, 29, 3)], [(37, 51, 6), (33, 50, 6), (41, 50, 6), (36, 55, 6), (30, 52, 6)], (36, 59), [(60, 22), (62, 22), (64, 22), (60, 25), (62, 25), (64, 25), (66, 22), (66, 25)], [(28, H - 2, 18, 2, "South"), (0, 30, 2, 12, "West"), (W - 2, 27, 2, 12, "East, to the salt")]); done(m, (64, 33))

# ---------------------------------------------------------------- a chapel without a roof
@job
def chapel():
    W, H = 60, 58
    m = start("op_chapel", "The Cold Chapel", W, H, "ash", "ash_plains", "plains", "The ash blows in at one end and out at the other. In between there are benches, and on the benches somebody has laid out blankets, one for each.\n\nBeside it stands the tower, and it still has its bell. Nobody rings it. They have all promised each other that, all of them that were ever here.", weather=["ash", "overcast", "ash", "clear", "overcast"])
    p = P(m); m.patches("dirt", 30, 1.6, 4.5); m.patches("gravel", 16, 1.5, 3.5); m.patches("grass_dry", 18, 1.2, 3)
    m.road([(0, 40), (20, 39), (32, 37), (46, 40), (60, 42)], "dirt", 3); m.road([(30, 29), (31, 37)], "gravel", 2)
    X, Y, w, h = 20, 11, 20, 17
    m.building("op_nave", X, Y, w, h, mat=STONE, floor="cobble", name="The chapel", enter=[say("There is no roof. It is quieter in here all the same.")])
    for d in (9, 10): m.gap(X + d, Y + h - 1); m.fl[Y + h - 1][X + d] = "cobble"
    for x in range(X + 14, X + 18): m.gap(x, Y + h - 1); m.fl[Y + h - 1][x] = "rubble"                    # where the front wall has come down
    m.gap(X + w - 1, Y + 6); m.gap(X + w - 1, Y + 7); m.fl[Y + 6][X + w - 1] = m.fl[Y + 7][X + w - 1] = "rubble"; p("rubble_large", X + 14, Y + h - 1, solid=False, name="Stones") ; p("rubble_pile", X + 17, Y + h, solid=False, name="Stones"); p("rubble_pile", X + w - 1, Y + 6, solid=False, name="Stones")
    m.fill(X + 1, Y + 1, w - 2, 4, "tiles_dark"); m.patches("ash", 12, .8, 2, rect=(X + 1, Y + 5, w - 2, h - 6), only=["cobble"]); m.patches("rubble", 4, .7, 1.4, rect=(X + 1, Y + 6, w - 2, h - 8), only=["cobble"])
    p("dr_shrine_x", X + 9, Y + 1, name="Altar", desc="A table, a candle, a tin plate. Every one of them has left something on it: a cartridge, a token, an acorn, a page, a bolt."); p("bo_lectern", X + 6, Y + 3, name="Lectern", desc="A book. Somebody has used the first half of it, page by page, to light the stove. They have stopped at a passage about patience.")
    p("bo_candelabra", X + 12, Y + 2, name="Candles", lit=NIGHT, light=dict(color="#ffb060", r=5, e=.8, flicker=.15, z=1.4)); p("bo_candelabra", X + 7, Y + 2, name="Candles", lit=NIGHT, light=dict(color="#ffb060", r=5, e=.8, flicker=.15, z=1.4))
    for j in range(3):                                                                     # the pews, in two blocks with an aisle
        for a in (3, 12): p("dr_bench_x", X + a, Y + 6 + 2 * j, name="Pew", desc=("A blanket, folded. Under it a knife, in case.", "Names. They go back further than the alphabet they are written in.", "The last row. It was always the fullest.")[j], solid=True)
    p("bunk", X + 1, Y + 13, 1, name="Bed", desc="In the corner where the wind doesn't come.") ; p("bunk", X + 3, Y + 13, 1, name="Bed"); box(m, "footlocker", X + 2, Y + 12, "Chest", "Whoever goes leaves it unlocked for whoever comes. It is the only rule that has lasted.", "locker"); p("w_barrel_stove", X + 6, Y + 14, name="Stove", lit={"from": 17, "to": 8}, light=dict(color="#ff9040", r=5, e=.8, flicker=.2, z=.8), desc="It eats furniture. The pews are forbidden. So far.")
    p("op_steeple", 15, 22, id="op_steeple", name="The tower", use=["op_use('bell')"], desc="Nine metres of field stones, and a bell with a crack in it. On the rope hangs a piece of cardboard: *PLEASE*.")
    fire(m, 45, 31, "Nobody cooks in there. Nobody has said one mustn't.", "ns"); p("tent", 48, 26, name="Tent"); store(m, 42, 26, "p23", "Candles and ammunition. They are the same size."); box(m, "medical_cabinet", X + 18, Y + 1, "Cabinet", "It used to hold the wine.", "medicine_cabinet"); pole(m, 35, 33)
    bags(m, ((25, 42, 0), (27, 42, 0), (35, 42, 0), (37, 42, 0), (48, 32, 1), (48, 34, 1))); p("barricade", 31, 43, name="Barricade", desc="A confessional. It has heard worse.")
    for i in range(12): p("grave_marker", 4 + 3 * (i % 3), 18 + 3 * (i // 3), name="Old grave", desc=("So old that it leans on its neighbour.", "*Here rests*, and then the stone has gone.", "A name one still knows from the villages.", "Only a year. It was a long one.")[i % 4])
    for g in ((2, 15, 11, 15), (2, 15, 2, 31), (2, 31, 6, 31), (11, 15, 11, 24)): m.fence(*g, lint=False, name="Fence")
    G = ["ash", "dirt", "gravel", "grass_dry"]; T = ["tree_dead_gnarled", "g_dead_gnarled", "tree_dead", "tree_dead_forked", "g_dead_forked"]; B = ["bush_dead_thorn", "bush_dry", "rock_small", "g_bush_thorn"]
    woods(m, T, B, 8, 10, (((0, 0, 60, 9), 1.2), ((50, 10, 10, 26), .6), ((0, 46, 26, 12), .5), ((38, 46, 22, 12), .5)), G)
    front(m, [(32, 31, 2), (26, 41, 2), (36, 41, 2), (47, 33, 0), (30, 24, 2)], [(32, 52, 6), (28, 51, 6), (36, 52, 6), (40, 51, 6), (25, 52, 6)], (32, 56), [(5, 35), (7, 35), (9, 35), (11, 35), (52, 20), (54, 20), (52, 23), (54, 23)], [(22, H - 2, 20, 2, "South"), (0, 34, 2, 12, "West"), (W - 2, 36, 2, 12, "East")]); done(m, (55, 41))

# ---------------------------------------------------------------- three locomotives
@job
def shed():
    W, H = 66, 66
    m = start("op_shed", "Shed Nine", W, H, "ash", "ash_plains", "plains", "A turntable, and behind it a shed as long as a street. Three locomotives stand in it with their lamps to the front, as if somebody had called.\n\nTwo of them have been eaten up to the wheels. The third has a flowerpot on the step.", weather=["ash", "overcast", "clear", "ash", "overcast", "rain"])
    p = P(m); m.patches("gravel", 26, 1.8, 4.5); m.patches("dirt", 22, 1.5, 4); m.patches("grass_dry", 14, 1.2, 3)
    X, Y, w, h = 12, 6, 34, 20
    m.fill(10, 26, 40, 24, "gravel"); m.patches("ash", 12, 1, 2.6, rect=(10, 26, 40, 24)); m.patches("grass_dry", 9, .8, 1.8, rect=(10, 26, 40, 24))
    m.building("op_hall", X, Y, w, h, mat="brick", floor="concrete_cracked", name="Shed Nine", enter=[say("Coal, cold iron, pigeons. The roof fell in the year nobody swept the snow off it.")])
    m.patches("rubble", 9, .8, 1.8, rect=(X + 1, Y + 1, w - 2, h - 2), only=["concrete_cracked"]); m.patches("gravel", 8, 1, 2, rect=(X + 1, Y + 1, w - 2, h - 2), only=["concrete_cracked"])
    TR = (X + 4, X + 14, X + 24)                                                           # three roads: each comes out of a gate of five tiles and runs to the table
    for t in TR:
        for a in range(-1, 4): m.gap(t + a, Y + h - 1); m.fl[Y + h - 1][t + a] = "gravel"
        for y in range(Y + 1, 33, 6): p("hm_track_a_y" if (y // 6) % 2 else "hm_track_b_y", t, y, flat=True, solid=False, name="Rails")
    p("op_turntable", TR[1] - 5, 33, id="op_table", flat=True, solid=False, name="Turntable", desc="Two people who agree can turn forty tonnes with it. It has not moved for a long time.")
    for x in range(TR[1] + 9, W - 5, 6): p("hm_track_a_x", x, 38, flat=True, solid=False, name="Rails")
    p("hm_buffer_y", TR[0], 7, name="Buffer") ; p("hm_buffer_y", TR[1], 7, name="Buffer"); p("hm_buffer_y", TR[2], 7, name="Buffer")
    for t, d in zip(TR, ("Number 4. It has been turned into pipes, ploughs and a church bell.", "Number 9. Somebody has oiled it. Somebody oils it every week, whoever is here.", "Number 11. There is a bed in the boiler, and it is the warmest one on the line.")): p("dr_loco_y", t, 12, name="Locomotive", desc=d)
    # between the roads: what one needs for it; in the right-hand bay they live
    p("workbench", X + 8, Y + 1, name="Workbench", desc="A vice, and in the vice a spoon, half finished."); box(m, "f_tool_cabinet", X + 10, Y + 1, "Tool cabinet", "Spanners from 8 to 60. 32 is missing. 32 is always missing.", "toolbox"); p("barrel", X + 18, Y + 1, name="Barrel"); p("barrel", X + 19, Y + 1, name="Barrel"); p("generator", X + 20, Y + 1, name="Generator", desc="For the two lamps, and for the coffee."); m.meta["cables"] = [{"at": [[X + 22, Y + 1.9], [X + 23.4, Y + 1.5], [X + 29.0, Y + 1.5], [X + 31.4, Y + 1.5], [X + 31.4, Y + 5.6]]}, {"at": [[X + 20.1, Y + 1.9], [X + 17.6, Y + 2.6], [X + 12.6, Y + 1.6], [X + 11.0, Y + 1.7]]}]
    for y in (8, 10, 12): p("bunk", X + w - 3, y, name="Bunk", desc="A carriage seat. First class.")
    box(m, "footlocker", X + w - 2, 14, "Chest", "FIRST CLASS LUGGAGE.", "locker"); p("w_barrel_stove", X + w - 5, 15, name="Stove", lit={"from": 16, "to": 9}, light=dict(color="#ff9040", r=6, e=.9, flicker=.2, z=.8), desc="It has a whistle. They have been asked not to."); p("f_table_trestle", X + w - 4, 18, name="Table", desc="A timetable. Somebody has filled in this week."); p("chair", X + w - 5, 18, solid=False); p("chair", X + w - 2, 19, 1, solid=False)
    box(m, "crate_large", X + 1, 16, "Crate", "SPARES. Somebody has written *ha* beneath it."); p("handcart", X + 1, 19, name="Cart", desc="For the spares. It is itself a spare.")
    m.light(TR[1] + 1, 20, "#ffc27a", 7, .8, .04, 2.2, lit=NIGHT); m.light(X + 29, 12, "#ffc27a", 6, .8, .04, 2.2, lit=NIGHT)
    fire(m, 50, 31, "On the sleepers, off the rails. That is the only rule.", "ns"); p("water_tank", 49, 23, name="Water tower", desc="It was for the engines. They drank three thousand litres each, and never said thank you."); store(m, 54, 27, "p50", "Coal in front. One has to reach behind it."); pole(m, 44, 35); p("hm_sema_a", 52, 41, name="Signal", desc="It says STOP. They have left it at that.")
    bags(m, ((22, 51, 0), (24, 51, 0), (34, 51, 0), (36, 51, 0), (56, 37, 1), (56, 39, 1))); p("barricade", 28, 52, name="Barricade", desc="Sleepers. Nothing goes through a sleeper.")
    G = ["ash", "dirt", "grass_dry", "gravel"]; T = ["tree_dead_gnarled", "tree_dead", "g_dead_conifer", "tree_dead_broken"]; B = ["bush_dead_thorn", "bush_dry", "rock_small", "g_bush_thorn", "g_weeds"]
    woods(m, T, B, 7, 10, (((48, 0, 18, 20), .8), ((0, 0, 10, 60), .9), ((0, 56, 24, 10), .4), ((40, 54, 26, 12), .6)), G)
    front(m, [(34, 30, 2), (24, 50, 2), (35, 50, 2), (55, 38, 0), (42, 21, 2)], [(30, 60, 6), (26, 59, 6), (34, 60, 6), (38, 59, 6), (22, 60, 6)], (30, 63), [(58, 22), (60, 22), (62, 22), (58, 25), (60, 25), (62, 25), (58, 28), (60, 28)], [(18, H - 2, 24, 2, "South"), (W - 2, 32, 2, 14, "East, along the line")]); done(m, (61, 41))

# ---------------------------------------------------------------- a library on wheels
@job
def bus():
    W, H = 60, 56
    m = start("op_bus", "Reading Room 47", W, H, "forest_floor", "bohemian_ring", "forest", "In the middle of the forest stands a bus. It is green and cream, its side has been let down, and it is full of books.\n\nA sign hangs on the mirror: TUESDAYS. Nobody knows which one they meant. There is a queue of moss up to the counter.", weather=["overcast", "rain", "fog", "clear", "overcast", "clear"])
    p = P(m); m.patches("moss", 42, 1.5, 4); m.patches("leaf_litter", 26, 1.4, 3.2)
    m.blob(29, 26, 12, "grass_lush", .25); m.patches("leaf_litter", 9, .9, 2, rect=(18, 15, 24, 24), only=["grass_lush"]); m.patches("moss", 8, .9, 2, rect=(18, 15, 24, 24), only=["grass_lush"]); m.road([(29, 27), (31, 40), (30, 56)], "dirt", 3); m.road([(38, 24), (50, 27), (60, 26)], "dirt", 3); m.fill(23, 21, 12, 4, "dirt")
    p("op_bus_x", 22, 16, id="op_bus", name="Reading Room 47", use=["op_use('read')"], lit=NIGHT, light=dict(color="#ffd090", r=6, e=.9, flicker=.03, z=1.8), desc="Eleven metres, four wheels, two thousand three hundred books. The tyres have been flat for a hundred years. It is the only reason it is still here.")
    p("rg_table", 20, 23, 1, name="Reading table", desc="Three books open, face down. One ought not to do that, and every one of them has told the others so."); m.seats((19, 24), (21, 24), lint=False, name="Chair")
    p("f_table_round", 31, 23, name="Small table", desc="A chess game. White is a Roots cloak clasp and seven bullets."); m.seats((30, 23), (32, 23), lint=False, name="Chair")
    fire(m, 35, 29, "No paper. There is a sign, and a drawing of what happens.", "ne"); p("tent", 38, 19, name="Tent", desc="It hangs half off. Somebody had been reading the instructions."); p("tent", 42, 22, name="Tent"); store(m, 34, 17, "p13", "DUPLICATES, it says on the crates. Somebody has put the food in there because nobody steals duplicates.", n="Box of books"); box(m, "footlocker", 41, 25, "Chest", "Blankets, glasses, more glasses.", "locker"); work(m, 18, 18, "p15", "Glue, cloth, needle, thread, and a press made of a car jack. It is for the books.", n="Bookbinder's bench")
    p("notice_board", 15, 22, name="Board", desc="LOANS. The list goes back to 2071. One is not overdue: *Please keep it. K.*"); p("water_tank", 15, 17, name="Water tank"); pole(m, 26, 31)
    bags(m, ((26, 37, 0), (33, 37, 0), (35, 37, 0), (46, 26, 1), (46, 28, 1))); p("log_fallen", 20, 35, name="Trunk", desc="It fell across the path all by itself. They have said thank you."); p("barricade", 23, 37, name="Barricade", desc="Encyclopaedias, M to R. A bullet gets as far as *Ohm*.")
    G = ["forest_floor", "moss", "leaf_litter"]; T = ["tree_beech", "tree_spruce", "tree_beech", "tree_fir_young", "tree_birch", "tree_spruce"]; B = ["bush_fern", "g_fern", "g_bracken", "bush_hazel_autumn", "bush_bramble"]
    woods(m, T, B, 22, 15, (((0, 0, 60, 12), 1.5), ((0, 12, 12, 34), 1.0), ((48, 12, 12, 11), .35), ((49, 36, 11, 20), .7), ((8, 46, 15, 10), .4), ((38, 48, 10, 8), .25)), G)
    front(m, [(28, 23, 2), (27, 36, 2), (34, 36, 2), (45, 27, 0), (19, 26, 2)], [(30, 49, 6), (27, 48, 6), (33, 49, 6), (36, 47, 6), (24, 49, 6)], (30, 53), [(51, 15), (53, 15), (55, 15), (51, 18), (53, 18), (55, 18), (53, 21), (55, 21)], [(24, H - 2, 14, 2, "South"), (W - 2, 20, 2, 12, "East")]); done(m, (56, 26))

# ---------------------------------------------------------------- two pairs of gates
@job
def lock():
    W, H = 64, 64
    m = start("op_lock", "The Lower Lock", W, H, "grass_lush", "elbe_march", "swamp", "The water on this side is a metre higher than the water on that side, and two pairs of wooden gates have been seeing to it since before anybody was born.\n\nThey need greasing every day. Four different armies have held this lock, and every one of them has greased the gates.", weather=["fog", "overcast", "rain", "overcast", "clear", "rain"])
    p = P(m); m.patches("moss", 34, 1.5, 4); m.patches("swamp_mud", 18, 1.4, 3.4); m.patches("leaf_litter", 10, 1.2, 2.6)
    C = 27; R = 10                                                                         # the river comes down from the top of the map, 23 wide; the pier (22 .. 27) parts it: on the left it falls over the weir, on the right are the gates
    m.fill(R, 0, 23, H, "water"); m.fill(22, 10, 5, 32, "cobble"); m.patches("moss", 9, .7, 1.3, rect=(22, 10, 5, 32), only=["cobble"]); m.fill(33, 10, 1, 36, "cobble"); m.fill(34, 8, 2, 40, "gravel"); m.fill(8, 12, 2, 16, "gravel"); m.patches("grass_lush", 20, .8, 1.6, rect=(34, 0, 2, H), only=["gravel"]); m.patches("grass_lush", 8, .8, 1.5, rect=(8, 11, 1, 18), only=["gravel"])
    for x in range(8, 37):
        for y in range(H): m.keep.add((x, y))
    m.fill(R, 26, 12, 2, "wood_planks"); m.fill(C, 26, 6, 2, "wood_planks")                # the footbridge: twelve metres over the river, and six that turn aside when a boat comes
    ban = lambda y0, y1: [["op_bank%s_y" % "b"[:k % 2], 9, y] for k, y in enumerate(range(y0, y1, 6))]
    m.meta["river"] = dict(look="peat", land=[[22, 10, 5, 32], [33, -40, 90, 190]], sides=ban(-24, 12) + [["op_quay_y", 9, y] for y in (12, 16, 20, 24)] + ban(28, 100) + [["op_quay%s_y" % ("l" if y in (22, 30) else ""), 26, y] for y in range(10, 42, 4)] + [["op_quay_x", 22, 41], ["op_quay_x", 23, 41]],
        reaches=[dict(rect=[R, -26, 23, 43], level=-.45, run=.55), dict(rect=[C, 17, 6, 1], banks=[R, 33], level=-.45, run=.55), dict(rect=[R, 18.7, 23, 80], level=-1.75, run=1.25, foam=1, reach=9, fade=[.5, 0], under=[26.9, 29.2, .45]), dict(rect=[C, 16.6, 6, 28], level=-1.75, run=.35, foam=.9, reach=5, jet=[28.8, 31.2], fade=[0, 4], under=[26.9, 29.2, .45])],
        weir=dict(x=R, y=17, w=12, h0=-.45, h1=-1.75, l=2.2, bed="op_weir_low"), float=[["dr_punt_x", 28, 8, -.45], ["wh_skiff_a_y", 28, 29, -1.75]],
        over=[["op_lip_y", 33, y] for y in range(-26, 10, 6)] + [["op_lip_y", 33, y] for y in range(46, 94, 6)] + [["op_cap_y", 33, y] for y in range(10, 46, 4)] + [["op_cap_y", 22, y] for y in range(10, 42, 4)] + [["op_cap_x", 22, 10], ["op_cap_x", 23, 10], ["op_foot_a", R, 26], ["op_foot_b", C, 26]])
    m.meta["voices"] = [dict(id="weir", amb="weir", x=16, y=19, db=-13, fall=.55, reach=34)]
    p("op_weir_top", R, 16, solid=False, name="The weir", desc="The river would like to go down all at once. This is where one has talked it into doing so in an orderly way.")
    p("op_lock_shut_x", C - 3, 17, id="op_gate_up", see_through=True, solid=False, name="Upper gates", desc="Oak, as thick as a hand is long. The water leans on them, and they lean back. It gets through all the same, at two places, and one has made taps of those.")
    p("op_lock_open_x", C - 1, 34, id="op_gate_dn", see_through=True, solid=False, name="Lower gates", desc="Open. To open them takes two people and a quarter of an hour, and nobody has found a way of doing it with one hand on a gun.")
    for x, y in ((35, 15), (35, 33), (24, 15), (24, 33)): p("op_windlass_x", x, y, name="Windlass", desc="For the sluice. Eleven turns. The handle has broken more than one thumb, and all of them on the twelfth.")
    for i, (x, y) in enumerate(((R, 25), (R, 27))): p("op_rail_a", x, y, solid=False, name="Railing"); p("op_rail_b", C, y, solid=False, name="Railing")
    m.road([(0, 27), (5, 27), (R - 1, 27)], "dirt", 2); m.road([(34, 27), (46, 28), (64, 30)], "dirt", 3); m.road([(42, 29), (42, 46), (43, 64)], "dirt", 3)
    Q = house(m, "gw_cab_c_s", 39, 10, "op_cottage", "The lock-keeper's cottage", [say("A clock, a stove, a row of hooks. On the door frame, in pencil, there are two hundred years of water levels.")])
    Q("bunk", 1, 1, name="Bunk"); Q("bunk", 4, 1, name="Bunk", desc="Under the pillow: a tin of grease. One gets up at night, too."); Q("f_wardrobe", 7, 1, name="Wardrobe", desc="A cap with an anchor on it. They have all tried it on."); Q("f_dresser_kitchen", 9, 1, name="Dresser", container={"loot": "kitchen"}, op_goods=True, desc="Cups with a river on them that no longer exists."); Q("stove", 12, 1, name="Stove", lit={"from": 0, "to": 24}, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8)); Q("f_table_trestle", 9, 4, name="Table", desc="The book. 2073, 6 November: *level normal*."); Q("chair", 8, 4, solid=False); Q("chair", 11, 5, 1, solid=False); box(m, "footlocker", 40, 15, "Chest", "Dry things.", "locker")
    p("dm_garden_a_x", 44, 22, name="Vegetable bed", desc="On the highest spot there is, and that is a hand's breadth."); p("dm_moor_x", 34, 9, name="Bollards", solid=False, desc="Rope has cut grooves into them that one can lay a finger in."); p("dm_moor_x", 34, 30, name="Bollards", solid=False, desc="For whoever waits down there until it has filled up.")
    store(m, 53, 10, "p23", "GREASE. It really is.", 1); work(m, 48, 18, "p24", "For the gates. Everything on it is large."); p("barrel", 53, 14, name="Barrel", desc="Grease."); p("barrel", 54, 14, name="Barrel", desc="Grease.")
    fire(m, 47, 34, "Smoky. Everything here is damp, and the wood most of all.", "nw"); p("tent", 51, 30, name="Tent") ; pole(m, 40, 33)
    bags(m, ((39, 43, 0), (44, 43, 0), (46, 43, 0), (54, 31, 1), (54, 33, 1), (23, 26, 1), (23, 28, 1))); p("barricade", 36, 43, name="Barricade", desc="Half a boat.")
    G = ["grass_lush", "moss", "swamp_mud", "leaf_litter"]; T = ["tree_willow", "tree_birch", "tree_willow", "tree_birch_green"]; B = ["g_reeds", "g_cattails", "reed_clump", "bush_fern", "g_bush_round_green"]
    woods(m, T, B, 9, 18, (((0, 0, 8, 23), .7), ((0, 31, 8, 33), .8), ((54, 0, 10, 26), .5), ((51, 48, 13, 16), .5)), G)
    front(m, [(38, 29, 2), (40, 42, 2), (45, 42, 2), (53, 32, 0), (24, 27, 3)], [(42, 55, 6), (39, 54, 6), (45, 55, 6), (48, 53, 6), (42, 59, 6)], (43, 61), [(56, 14), (58, 14), (60, 14), (56, 17), (58, 17), (60, 17), (56, 20), (58, 20)], [(36, H - 2, 16, 2, "South"), (W - 2, 24, 2, 12, "East, to the kings of salt"), (0, 21, 2, 12, "West")]); done(m, (60, 30))

for k, f in JOBS.items():
    if not ONLY or k in ONLY: f()
