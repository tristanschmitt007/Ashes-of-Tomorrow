"""The Last Litre: an overgrown motorway service station between Eisenheim and Kreuzweg, and the tank gallery under its garage.
Run: ~/tools/venv/bin/python tools/maps/roadhouse.py [--ascii]      -> data/maps/roadhouse.json, data/maps/roadhouse_under.json
Layout (tiles; +x = screen right-down, +y = screen left-down). The four station buildings are 3D shells from data/buildings.json
(tools/buildings.py: stamp()); their doors are where the pictures show them:
  x 4-11,  y 10-23  diner (tb_diner, door on the east face, at the west end of the motel court)
  x 4-16,  y 26-41  filling station (tb_station: lube bay, pay office, canopy with pumps 1 and 2 on its east side)
  x 20-28, y 19-27  station shop (tb_shop, door south, counter under the porch on the east side)
  x 36-45, y 21-27  garage (tb_garage, two roller doors east; the grease pit goes down to roadhouse_under)
  y 10-15  motel row (two blocks, four rooms, doors south)     y 16-17  the court
  y 28-41  forecourt      y 42-43  verge with the GAS sign      y 44-49  the motorway      x 39-57, y 6-19  the back lot
New plants, floors and decals from this wave are used when they exist at generation time; older ones stand in otherwise."""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
import buildings
from maplib import Map, PROPS, ROOFS, ROOT

EXTRA_FLOORS = ["asphalt_overgrown", "grass_lush", "meadow", "moss", "leaf_litter", "forest_floor"]
for f in EXTRA_FLOORS:                       # maplib knows only the first floor set; map files carry their own floor_key
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

def F(name, fallback):
    return name if os.path.exists(os.path.join(ROOT, "assets", "floors", name + ".webp")) else fallback

def P(*names):
    for n in names:
        if n in PROPS: return n
    return names[-1]

def roof(kind, w, h, fallback):
    return kind if "%s_%dx%d" % (kind, w, h) in ROOFS else fallback

def say(text, kind="info"):
    return "say('%s', '%s')" % (text.replace("'", "\\'"), kind)

def txt(title, text):
    return "show_text('%s', '%s')" % (title.replace("'", "\\'"), text.replace("'", "\\'").replace("\n", "\\n"))

GRASS = F("grass_lush", "grass_dry"); MEADOW = F("meadow", "grass_dry"); MOSS = F("moss", "grass_dry")
LITTER = F("leaf_litter", "dirt"); WEEDY = F("asphalt_overgrown", "concrete_cracked")
SOIL = tuple({GRASS, MEADOW, MOSS, LITTER, "dirt", "grass_dry", "mud"})
ROAD = ("asphalt", WEEDY, "concrete_cracked")
BIRCH = [P("tree_birch_green", "tree_dead"), P("tree_birch", "tree_dead_b"), P("tree_sapling", "tree_birch_green", "tree_dead")]
WOOD = [P("tree_birch_green", "tree_dead"), P("tree_pine_green", "tree_pine_sick"), P("tree_oak", "tree_acacia_green", "tree_dead_b"),
        P("tree_willow", "tree_birch", "tree_dead"), P("tree_pine_green", "tree_pine_sick")]
BUSH = [P("bush_bramble", "bush_sloe_green", "bush_dry"), P("bush_sloe_green", "bush_dry"), P("bush_rosehip_green", "bush_dry"),
        P("bush_hazel", "bush_thornfruit_green", "bush_dry"), P("bush_ivy_mound", "bush_rosehip_green", "bush_dry")]
DECALS = sorted(k for k in PROPS if k.startswith("overgrowth_") and not k.endswith("_r"))

THEFT = ["add_num('rh_thefts', 1)", "karma_add(-1)", say("Nobody saw you. You think.", "dim")]
POWER = "not flag('rh_power_off')"            # the Litre has electric light as long as Henk's tap is in place
DARK = "flag('rh_power_off')"
LAMPS = {"w_streetlamp": dict(color="#ffe2a8", r=8.5, e=1.15, z=4.4), "w_pole_lamp": dict(color="#ffb860", r=7.5, e=1.05, flicker=.06, z=4.0),
         "w_floodlight": dict(color="#e8f0ff", r=8.0, e=1.25, z=1.5), "w_desk_lamp": dict(color="#ffc880", r=3.5, e=.9, z=1.1)}

def lamp(m, prop, x, y, **kw):
    """An electric lamp: the sprite always stands, its light burns only while the Litre has current."""
    m.prop(prop, x, y, light=None, **kw)
    m._add(dict(x=x, y=y, solid=False, light=dict(LAMPS[prop]), **{"if": POWER}))

# ====================================================================================== the surface
def surface():
    W, H = 64, 56
    m = Map("roadhouse", "The Last Litre", W, H, floor=GRASS, music="settlement", amb="wind", region="iron_basin", biome="overgrown",
            weather=["overcast", "clear", "rain", "fog", "overcast", "clear"], spawn_face=2,
            first_enter=[txt("The Last Litre", "The old motorway runs straight through the birch scrub, and where it widens there is a filling station that nobody told to close.\n\nThe canopy still stands over two pumps. A diner with half its windows boarded, a brick garage, a row of motel doors behind. Everything that is not asphalt has gone green, and a good deal that is.\n\nThere is smoke from the diner flue. There is, absurdly, electric light in the window. Somebody has repainted the sign by hand, many times, one coat over another: THE LAST LITRE."),
                         "discover('roadhouse')"])
    m.rng = random.Random(3617)
    # ---------------------------------------------------------------- ground: green first, then what people laid on it
    m.patches(MEADOW, 34, 2, 5)
    m.patches(MOSS, 14, 1.5, 3)
    m.patches(LITTER, 16, 1.5, 3.5, rect=(0, 0, W, 9)); m.patches(LITTER, 14, 1.5, 3.5, rect=(0, 50, W, 6))
    m.patches("dirt", 8, 1.2, 2.5)
    m.road([(0, 46.5), (W - 1, 46.5)], "asphalt", 6)                          # the motorway, y 44..49
    m.fill(10, 28, 42, 14, "asphalt"); m.fill(10, 26, 9, 2, "asphalt")        # forecourt, and the apron in front of the lube bay
    m.fill(46, 22, 6, 6, "asphalt")                                           # the garage apron
    m.fill(18, 42, 8, 2, "asphalt"); m.fill(39, 42, 8, 2, "asphalt")          # the two ways in from the carriageway
    m.fill(40, 7, 17, 12, "asphalt")                                          # the motel car park: the back lot
    m.patches(WEEDY, 40, 1.2, 3.2, only=["asphalt"])
    m.patches("concrete_cracked", 12, 1, 2, only=["asphalt"])
    m.patches(GRASS, 9, 1.5, 3.5, rect=(40, 7, 17, 12), only=["asphalt", WEEDY])   # the lot is nearly gone
    m.patches(GRASS, 5, 1, 2, rect=(46, 29, 6, 13), only=["asphalt", WEEDY])
    m.fill(31, 31, 7, 9, "asphalt")                                           # swept asphalt round the lorry island: weeds do not swallow the pumps
    m.fill(11, 34, 4, 6, "concrete"); m.fill(33, 32, 3, 7, "concrete")        # under the canopy; the lorry island, three wide with a kerb's width either side of the pumps
    m.fill(28, 19, 1, 8, "gravel")                                            # the strip in front of the shop's porch counter belongs to the yard
    for x in range(W):                                                        # roads and paths stay free of scatter
        for y in range(44, 50): m.keep.add((x, y))
    for x in range(3, 53):
        for y in range(21, 44):
            if m.fl[y][x] in ROAD or m.fl[y][x] == "concrete": m.keep.add((x, y))
    for x in range(31, 38):                                                   # nor does scrub grow on the swept ring
        for y in range(31, 40): m.keep.add((x, y))
    m.road([(13, 17), (37, 17)], "gravel", 2)                                 # the court: from the diner door along the motel doors
    m.road([(13, 18), (13, 27)], "gravel", 2)                                 # service lane between diner and kitchen garden, down to the forecourt
    m.fill(29, 18, 7, 10, "gravel")                                           # the yard between shop and garage, up to the court
    for x in range(29, 36):
        for y in range(18, 28): m.keep.add((x, y))
    m.road([(46, 22), (45, 20), (44, 19), (44, 17)], "dirt", 1)               # from the garage apron to the back lot
    m.road([(37, 16), (41, 16)], "dirt", 1)
    m.fill(15, 20, 3, 4, "mud")                                               # Wilma's beds

    # ---------------------------------------------------------------- the diner (shell tb_diner: door on the long east face)
    D = buildings.stamp(m, "tb_diner", 4, 10, zid="rh_diner", name="The Last Litre, diner", door={"open": True, "name": "Diner door"},
                        zone={"enter": [say("Fried onion, chicory, hot fat. A jukebox with its lights on. For a moment it is a hundred and thirty years ago and nothing has happened yet.")]})
    t = D["t"]
    m.prop("w_fridge", *t(1, 1), name="Diner fridge", desc="It hums. You had forgotten that a kitchen could hum.",
           container={"items": [["sausage_smoked", 2], ["kraut", 2], ["beer_dark", 2], ["meat_raw", 2]]}, use=THEFT)
    m.container(P("f_dresser_kitchen", "shelf"), *t(2, 1), items=[["schnapps_plum", 2], ["beer_dark", 3], ["coffee_chicory", 2], ["coin", [8, 20]]], name="Bar dresser",
                desc="Bottles, a jar of tokens for the till, and a framed pump licence dated 2069.", use=["set_flag('rh_stole_bar')"] + THEFT)
    m.prop("stove", *t(3, 1), name="Range", desc="Six rings, four working. The stew has been on since Wilma's mother.")
    m.prop("sink", *t(4, 1))
    m.prop("w_crate_bottles", *t(5, 1), name="Empties", desc="Returned bottles. Wilma charges a token deposit and has never once given it back.")
    m.prop("counter", *t(2, 3), r=1, name="Counter", desc="Zinc, worn to pewter where a hundred and thirty years of elbows have rested.")
    m.prop("counter", *t(2, 5), r=1, name="Counter", desc="A bell, a pie stand with no pie, and a slate: SOUP 2. STEW 4. DO NOT ASK WHAT IS IN THE STEW. BED 12.")
    for j in (3, 4, 5, 6): m.prop("chair", *t(3, j), solid=False, name="Stool")
    m.container(P("f_pantry_blue", "shelf"), *t(1, 8), r=1, items=[["canned_food", 2], ["hardtack", 3], ["kraut", 1]], loot="kitchen", name="Pantry cupboard", use=THEFT)
    m.prop("w_jukebox", *t(1, 10), id="rh_jukebox", name="Jukebox", dialogue="rh_jukebox", look=None)
    m.light(*t(1, 10), "#7fe8c8", 3.5, .7, .08, z=1.0, always=True, **{"if": POWER})
    m.prop(P("f_table_diner", "table_r"), *t(3, 9), name="Booth", desc="Somebody has carved a heart into the table. Somebody else, later, has carved a price list.")
    for c, j in ((2, 9), (2, 10), (4, 9), (4, 10)): m.prop("chair", *t(c, j), solid=False)
    m.prop(P("f_table_diner", "table"), *t(3, 12), r=1, name="Booth", desc="A cup, still warm. A road map of a country that is not there, folded to the Basin.")
    for c in (3, 4): m.prop("chair", *t(c, 11), solid=False)
    m.prop(P("f_table_drawer", "table_r"), *t(5, 3), name="Prep table", desc="Onions, a cleaver, and a tusker's shoulder blade that somebody has scraped very clean.")
    m.light(*t(3, 4), "#ffd9a0", 7, 1.0, .03, z=2.2, **{"if": POWER}); m.light(*t(3, 10), "#ffd9a0", 5, .85, .03, z=2.2, **{"if": POWER})
    m.prop("w_lantern_t", *t(2, 4), zb=6, solid=False, **{"if": DARK})
    # outside the diner: the roof tank, the machine, papers, the phone, a bench
    m.prop("water_tank", 12, 10, name="Roof tank", desc="Rain off the diner roof. Green to the brim and full of frogs.")
    m.prop("w_vending", 12, 13, name="Drinks machine", desc="Henk levered the front off before Lotte was born. She fills it on Mondays with nettle tea in old bottles. The honesty tin on top is nailed down.",
           container={"items": [["tea_nettle", 2], ["bottle_empty", 1]]})
    m.prop("w_newsbox", 12, 14, name="Newspaper box", desc="One paper left behind the glass, dated 5 November 2073. The headline is about a football match.",
           container={"items": [["doc_evac_leaflet", 1], ["junk_forms", 1]]})
    m.prop("w_phonebooth", 12, 15, id="rh_phone", name="Phone booth", dialogue="rh_phone", look=None)
    m.prop("bench_r", 12, 19, solid=False, name="Bench")
    lamp(m, "w_streetlamp", 14, 14, name="Lamp")

    # ---------------------------------------------------------------- the filling station (shell tb_station: lube bay, pay office, canopy with the pumps)
    S = buildings.stamp(m, "tb_station", 4, 26, zid="rh_station", name="The Last Litre, filling station", door={"open": True, "name": "Office door"},
                        zone={"enter": [say("The filling station. A lube bay swept clean, and behind it the pay office: a desk, a rack of oil cans priced in a dead currency, a peaked cap on a nail. Everything is dusted. Nothing has been sold.")]})
    t = S["t"]
    for n, p in enumerate([q for q in m.props if q.get("prop") == "g_gas_pump"]):
        p.update(id="rh_pump%d" % (n + 1), name="Pump %d" % (n + 1), dialogue="rh_pump")
    m.zone("rh_canopy", 11, 34, 4, 6, name="Forecourt canopy")
    m.light(13, 36, "#e8f4ff", 7, .9, .1, z=2.4, **{"if": POWER})
    # the lube bay
    m.container(P("f_lockers_red", "locker"), *t(1, 1), face="+y", items=[["rags", 2], ["machine_oil", 1]], name="Attendants' lockers",
                desc="Four doors, four name plates: SAUER, SAUER, TESSEN, TESSEN. Two of them have been dead longer than the rust.", use=THEFT)
    m.container(P("f_tool_cabinet", "locker"), *t(2, 1), items=[["machine_oil", 1], ["duct_tape", 1]], loot="toolbox", name="Oil cabinet", use=THEFT)
    m.prop("barrel", *t(4, 1), name="Drum", desc="WASTE OIL. Full since before the war, and nobody has come for it.")
    m.prop("scrap_pile", *t(1, 6), name="Tyres and rims", desc="Bald tyres, stacked by size. Tessen dusts them.")
    m.prop("crate", *t(1, 4), name="Crate of wiper blades", desc="Wiper blades, unsold. They make good splints; ask the woman in Room 1.")
    lamp(m, "w_floodlight", *t(1, 3), name="Work light")
    # the pay office
    m.seats(t(3, 9), name="Chair")
    m.container(P("f_desk_metal", "desk"), *t(3, 8), items=[["junk_forms", 1], ["coin", [3, 9]], ["junk_stamp", 1]], name="Pay desk",
                desc="A cash drawer with compartments for coins nobody mints. Tessen still balances it every night: nothing in, nothing out, correct.", use=THEFT)
    m.container(P("f_lockers_blue", "locker"), *t(1, 8), r=1, loot="locker", name="Uniform lockers", desc="Two pump attendants' coats, brushed, with the Litre's badge sewn on by hand.", use=THEFT)
    m.prop("shelf", *t(5, 8), name="Oil rack", desc="Tins of motor oil at 4.90 the litre. The price tags are newer than the tins: he rewrites them when they fade.")
    m.prop(P("g_terminal", "console"), *t(1, 10), name="Pump console", desc="PUMP 1: 00.0 L. PUMP 2: 00.0 L. A green cursor has been waiting since 2073 for somebody to lift a nozzle.")
    m.container(P("f_sideboard", "crate"), *t(1, 12), r=1, items=[["tea_nettle", 1], ["junk_cup", 1]], loot="desk", name="Sideboard", use=THEFT)
    m.prop(P("f_table_round", "table_round"), *t(3, 12), name="Table", desc="A thermos, a clothes brush for the cap, and a ledger of customers. The last page has four entries for this year. You are welcome to be the fifth.")
    m.prop("chair", *t(3, 11), solid=False); m.prop("chair", *t(2, 12), solid=False)
    m.prop("crate", *t(1, 14), name="Crate of road maps", desc="FALK ROAD ATLAS 2072, forty copies. Every road in it is still there. It is the towns that have gone.")
    m.light(*t(3, 11), "#fff0d0", 6, .95, .04, z=2.2, **{"if": POWER}); m.prop("w_lantern_t", *t(4, 8), zb=6, solid=False, **{"if": DARK})
    m.prop(P("w_wreck_wagon_red", "t_car"), 15, 34, 1, name="Estate car",
           desc="It pulled up to pump 2 on the last evening and is still waiting to be served. Tessen wipes its windscreen on Sundays.")
    # the lorry island out on the forecourt: the old pumps
    m.prop("w_gas_pump", 34, 34, name="Diesel pump", desc="The lorry island. The hose was cut off short a lifetime ago and is holding up somebody's trousers.")
    m.prop("w_gas_pump", 34, 36, name="Diesel pump", desc="HGV ONLY. The counter stopped at 311.4 litres, and the lorry that took them is lying on the carriageway.")
    for y in range(32, 39): m.prop("pump_island", 34, y, flat=True, solid=False, name="Lorry island")      # a raised kerb the length of the island
    lamp(m, "w_streetlamp", 34, 32, name="Island lamp")                       # the island has its own lamp at the head and a drum at the foot
    m.prop("barrel", 34, 38, name="Sand drum", desc="FIRE SAND. Filled in 2071 and never needed, which is the best thing a sand drum can say.")

    # ---------------------------------------------------------------- the station shop (shell tb_shop: a room and a counter under the porch)
    SH = buildings.stamp(m, "tb_shop", 20, 19, zid="rh_shop", name="Station shop", door={"open": True, "name": "Shop door"},
                         zone={"enter": [say("Shelves of things for journeys nobody makes: road maps, fan belts, a rack of sunglasses. And the things people do need, lower down, with prices in chalk.")]})
    t = SH["t"]
    m.container("safe", *t(1, 1), id="rh_shop_safe", items=[["coin", [70, 110]], ["val_ring", 1]], lock=45, name="Station safe",
                desc="The filling station's night safe. The Sauers keep what the Litre has saved in it, which is not much.", use=["set_flag('rh_robbed_safe')", "karma_add(-3)"] + THEFT[:1])
    m.prop("shelf_empty", *t(2, 1), name="Map rack", desc="Sunglasses on a wire carousel, and a rack of picture postcards of the motorway, in colour.")
    m.container("shelf", *t(3, 1), items=[["rope", 1], ["duct_tape", 1], ["junk_soap", 1]], name="Shelf", use=THEFT)
    m.container("shelf", *t(4, 1), items=[["canned_fish", 1], ["hardtack", 2], ["battery", 1]], name="Shelf", use=THEFT)
    m.prop("fridge", *t(1, 3), name="Cooler", desc="Empty. Lotte keeps her schoolbook in it, because the door shuts.")
    m.container(P("f_sideboard", "crate"), *t(1, 5), r=1, items=[["junk_cards", 1], ["junk_forms", 1]], loot="desk", name="Sideboard",
                desc="String, price tags, and a drawer of letters addressed to a telephone number.", use=THEFT)
    m.prop("crate", *t(1, 6), name="Crate of fan belts", desc="Fan belts. They make good slings, Tessen says.")
    m.prop("counter", *t(7, 1), r=1, name="Shop counter", desc="A cash register with its drawer open and empty, and beside it a cigar box, which is the till.")
    m.prop("counter", *t(7, 4), r=1, name="Shop counter", desc="Chalk prices on a slate. Under the glass, the day's paper: 5 November 2073.")
    m.prop(P("w_crate_wood", "crate"), *t(6, 6), name="Deliveries", desc="What the last caravan left: salt, lamp wicks, a sack of nails.")
    m.light(*t(3, 3), "#fff0d0", 6, .95, .04, z=2.2, **{"if": POWER}); m.light(*t(6, 3), "#fff0d0", 4, .8, .04, z=2.0, **{"if": POWER})
    m.prop("w_lantern_t", *t(7, 1), zb=6, solid=False, **{"if": DARK})
    m.prop(P("w_wreck_sedan", "t_car"), 26, 29, 1, name="Sedan", desc="Parked square in its bay in front of the shop. The owner went in for a road map in 2073.")

    # ---------------------------------------------------------------- garage (shell tb_garage: two roller doors on the east gable)
    GA = buildings.stamp(m, "tb_garage", 36, 21, zid="rh_garage", name="Garage",
                         zone={"enter": [say("Oil, cold iron, a radio valve glowing in a corner. Under the grate in the floor there is a darkness that is deeper than a grease pit should be.")]})
    t = GA["t"]
    m.fill(t(4, 4)[0], t(4, 4)[1], 3, 1, "metal_grate")
    m.prop("ladder_down", *t(4, 4), id="rh_pit", name="Grease pit", dialogue="rh_pit")
    m.prop(P("f_workbench", "w_workbench"), *t(1, 1), r=1, name="Workbench")
    m.container(P("f_tool_cabinet", "locker"), *t(3, 1), items=[["wrench", 1], ["machine_oil", 2], ["spring", 2], ["fuse_cord", 1]], lock=25, name="Tool locker", use=["set_flag('rh_stole_henk')"] + THEFT)
    m.prop("shelf", *t(4, 1), name="Parts shelf", desc="Carburettors, labelled by the make of cars nobody has seen run.")
    m.container(P("f_lockers_red", "locker"), *t(5, 1), loot="locker", name="Henk's locker", desc="Overalls, a welding mask, and a schoolgirl's drawing of a tow truck with a face.", use=["set_flag('rh_stole_henk')"] + THEFT)
    m.prop("machine_press", *t(6, 1), name="Tyre press", desc="For tyres. There have been no tyres since before Henk's grandfather; he presses apples in it.")
    m.prop("barrel", *t(8, 1), name="Drum", desc="Stencilled SUPER. It smells of petrol, strongly, and it is not as old as it should be.")
    m.prop("w_toolbox", *t(1, 3), solid=False, name="Henk's toolbox", container={"items": [["tool_kit", 1], ["wire", 2], ["duct_tape", 1]]}, use=["set_flag('rh_stole_henk')"] + THEFT)
    m.prop("scrap_pile", *t(1, 5), name="Scrap")
    lamp(m, "w_floodlight", *t(1, 4), name="Work light")
    m.prop(P("w_tow_truck", "truck_wreck"), 49, 22, 1, name="Tow truck",
           desc="SAUER & SONS, RECOVERY, DAY AND NIGHT. Four flat tyres and a full set of tools. Henk starts the engine on the first of every month, to show it who is master.")
    m.prop(P("w_wreck_van_yellow", "car_wreck"), 48, 30, name="Delivery van", desc="Booked in for a clutch. The docket under the wiper says: READY THURSDAY.")
    m.prop("barrel", 46, 28); m.prop("barrel", 47, 28)
    m.prop("scrap_pile", 33, 20, name="Scrap", desc="Axles, a bonnet, half a gearbox. Henk says he knows where everything is.")
    m.prop("bench", 21, 27, solid=False, name="Bench", desc="Against the shop wall, beside the door. Whoever waits for Lotte to find the right fan belt waits here.")
    for (ox, oy, w, h) in ((4, 10, 8, 14), (4, 26, 13, 16), (20, 19, 9, 9), (36, 21, 10, 7)):      # nothing grows right in front of an open interior
        for j in range(oy - 1, oy + h + 3):
            for i in range(ox - 1, ox + w + 3):
                if i >= ox + w or j >= oy + h: m.keep.add((i, j))
    for j in range(26, 44):
        for i in range(0, 4): m.keep.add((i, j))                               # nor a wood between the camera and the pay office
    # ---------------------------------------------------------------- motel row
    mr = roof("gable_tile", 9, 6, "gable_rust")
    m.building("rh_motel_a", 18, 10, 9, 6, mat="wood", floor="wood_planks", roof=mr, name="Motel, rooms 1 and 2",
               doors=[(20, 15, "wood", {"name": "Room 1"}), (24, 15, "wood", {"name": "Room 2", "key": "rh_key_2", "lock": 30, "req_fail": "Locked. Rooms are twelve tokens; ask in the diner."})])
    m.wall(22, 11, 22, 14, "wood")
    m.building("rh_motel_b", 28, 10, 9, 6, mat="wood", floor="wood_planks", roof=mr, name="Motel, rooms 3 and 4",
               doors=[(30, 15, "wood", {"name": "Room 3", "key": "rh_key_3", "lock": 35, "req_fail": "Locked from inside. Somebody on the other side of the door stops breathing."}),
                      (34, 15, "wood", {"name": "Room 4", "lock": 30})])
    m.wall(32, 11, 32, 14, "wood")
    # room 1: the courier
    m.prop("bed", 19, 11, name="Bed", desc="The blanket is army grey and the splints are cut from a road sign."); m.prop("table_round", 21, 13, name="Table", desc="A bowl of Wilma's soup, a crutch made from a wiper arm, a pack of cards laid out for patience.")
    m.container("footlocker", 21, 11, id="rh_roth_box", items=[["sq_courier_bag", 1], ["coin", [12, 20]], ["bandage", 1]], lock=40, name="Courier's footlocker",
                desc="Free Cities issue, with the scales burnt into the lid.", use=["set_flag('sq_bag_stolen')", "karma_add(-2)"], **{"if": "not flag('sq_bag_given')"})
    m.light(20, 13, "#ffc070", 4, .8, .06)
    # room 2: the guest room
    m.prop("bed", 23, 11, id="rh_bed", name="Bed", desc="Clean sheets, a hundred and thirty years of other people's dreams.", use=["rest(8)", "heal(10)", say("You sleep behind a door that locks.")])
    m.prop("table_round", 25, 13); m.prop("chair", 24, 13, solid=False); m.prop("sink", 25, 11)
    lamp(m, "w_desk_lamp", 25, 13, zb=6, solid=False)
    # room 3: the man who is not here
    m.prop("bed", 29, 11, name="Bed", desc="Not slept in. He sleeps on the floor, behind it, with the door in view.")
    m.prop("chair", 30, 13, solid=False); m.prop("desk", 29, 13, 1, name="Desk", desc="Columns of figures on the back of a menu. Every column ends in the same number, underlined until the paper tore.")
    m.container("footlocker", 31, 11, id="rh_thal_box", items=[["sq_census_cards", 1], ["doc_census_form", 1], ["coin", [5, 12]]], lock=45, name="Grey footlocker",
                desc="Directorate grey, the stencil scraped off with a knife.", use=["set_flag('sq_cards_stolen')", "karma_add(-2)"], **{"if": "not flag('sq_cards_given')"})
    m.light(30, 13, "#ffb060", 3, .6, .1)
    # room 4: Henk's
    m.prop("bed", 33, 11, name="Henk's bed"); m.prop("sink", 35, 11); m.prop("toilet", 35, 14)
    m.prop("chair", 34, 13, solid=False); m.container("desk", 33, 13, items=[["rh_henk_notes", 1], ["coin", [6, 14]]], r=1, name="Henk's desk", desc="Valve diagrams. A girl's hair ribbon. An exercise book with a rubber band round it.",
                use=["set_flag('rh_read_notes')"] + THEFT)
    m.light(34, 13, "#ffc070", 4, .8, .05, **{"if": POWER})
    # the court in front of the rooms
    lamp(m, "w_pole_lamp", 26, 17, name="Court lamp")
    m.prop("barrel", 27, 15, name="Rain barrel"); m.prop("bench", 21, 16, solid=False); m.prop("bench", 31, 16, solid=False)      # under the room windows, between the doors
    m.prop("sign_motel", 28, 27, name="Motel sign", desc="MOTEL, and an arrow up the lane. Under it on a shingle: BEDS 12. NO HOUNDS. NO PROPHETS. ASK IN THE DINER.")
    # ---------------------------------------------------------------- the kitchen garden and the well
    m.yard(14, 19, 5, 6, gaps=[(16, 19)])
    m.prop("sack_pile", 15, 20); m.prop("crate", 17, 20, name="Seed crate"); m.prop("barrel", 15, 23, name="Water butt")
    m.prop("sign_post", 15, 25, name="Board", desc="KEEP OUT OF THE BEANS. THIS MEANS HOUNDS, TUSKERS AND TESSEN.")
    m.prop("well", 15, 12, name="Station well", desc="Sunk by the first Sauer when the mains went. Sweet water; the birches have found it too.",
           use=[say("You drink. Cold, with a taste of leaves."), "quench(100)", "sfx('drink')"])
    # ---------------------------------------------------------------- forecourt and verge
    m.prop("sign_gas", 28, 42, name="Station sign", desc="GAS, in enamel, and under it a board repainted by hand in many coats: THE LAST LITRE. FOOD. BEDS. NO FUEL SINCE 2073. ASK ANYWAY.")
    for x in (16, 31): lamp(m, "w_streetlamp", x, 42, name="Forecourt lamp")
    m.prop("w_streetlamp_broken", 37, 41, name="Broken lamp", desc="A birch has grown up through the bracket and wears the lamp head like a hat.")
    m.prop(P("tree_birch_green", "tree_dead"), 36, 42); m.prop(P("bush_rosehip_green", "bush_dry"), 33, 42)
    m.prop("w_warning_post", 17, 43, light=None, name="Marker post"); m.prop("w_warning_post", 38, 43, light=None, name="Marker post")
    # the collector's corner of the forecourt: two machines that run, which is its own kind of threat
    m.prop("motorcycle", 20, 38, id="rh_bike1", name="Rustpit motorcycle", desc="Welded from three others. A car door is wired to the frame as a shield, and on the door, in red lead: TOLL.", **{"if": "not flag('rh_tax_gone')"})
    m.prop("motorcycle", 22, 34, 1, id="rh_bike2", name="Rustpit motorcycle", desc="The tank is full. You can smell that it is full.", **{"if": "not flag('rh_tax_gone')"})
    # wrecks on the carriageway, where they stopped
    m.prop(P("w_wreck_burnt", "car_wreck"), 9, 47, name="Burnt wreck", desc="Burnt to the springs. It was in the fast lane.")
    m.prop("w_wreck_flipped", 29, 45, name="Overturned wreck", desc="On its roof across two lanes. The birch growing through the engine bay is thicker than your arm.")
    m.prop("w_wreck_wagon_green", 46, 44, 1, name="Estate car", desc="Bonnet up, facing the slip road. Forty metres short of the pumps.")
    m.prop(P("w_wreck_sedan", "t_car"), 52, 48, name="Sedan", desc="Doors open on both sides. They got out and walked.")
    m.prop("truck_wreck", 15, 49, name="Lorry", desc="A fuel tanker, split along the seam. Whatever it carried went into the ground a century ago and the grass there still will not grow.")
    m.prop(P("tree_sapling", "tree_dead"), 31, 45)                            # through the overturned wreck: a sapling, low enough to leave the station sign in view
    # ---------------------------------------------------------------- the back lot: the old car park, and who lives in it now
    m.fence(39, 6, 57, 6, "fence_chain"); m.fence(57, 7, 57, 19, "fence_chain", gaps=[(57, 12), (57, 13)])
    m.fence(39, 7, 39, 19, "fence_chain", gaps=[(39, 15), (39, 16), (39, 17)])   # the breach on the garden side
    m.fence(40, 19, 56, 19, "fence_chain", gaps=[(43, 19), (44, 19)])
    m.prop("w_camper_bus", 44, 9, 1, id="rh_bus", name="Camper bus",
           desc="A holiday bus, settled on its axles. Under it the earth has been hollowed and lined with birch leaves, and it smells of animal.")
    m.prop("crate", 47, 13, id="rh_den", name="Trough", dialogue="rh_den", solid=True)
    m.prop("w_wreck_flipped", 54, 13, name="Wreck"); m.prop("w_wreck_burnt", 50, 16, name="Wreck")
    m.prop("sign_post", 38, 18, name="Sign", desc="GUEST PARKING. Somebody has added, in charcoal: HER PARKING.")
    for x, y in ((42, 8), (55, 8), (42, 13), (53, 12), (47, 17)): m.prop(BIRCH[(x + y) % 3], x, y, lint=False)      # the car park is going back to wood: these grow through the asphalt on purpose
    for x, y in ((48, 17), (54, 8), (41, 11), (56, 17)): m.prop(BUSH[(x + y) % len(BUSH)], x, y, lint=False)
    # ---------------------------------------------------------------- green: woods at the edges, birches through the asphalt, scrub in every joint
    for x, y in ((2, 30), (17, 31), (47, 30), (45, 38), (37, 19), (16, 10), (38, 9), (48, 42), (2, 22), (52, 36)):
        if m.free(x, y): m.prop(BIRCH[(x * 3 + y) % 3], x, y)
    m.scatter(WOOD, 46, (0, 0, W, 6), floors=SOIL); m.scatter(WOOD, 40, (0, 51, W, 5), floors=SOIL)
    m.scatter(WOOD, 12, (0, 6, 4, 20), floors=SOIL); m.scatter(WOOD, 14, (58, 0, 6, 42), floors=SOIL)
    m.scatter(BIRCH, 12, (4, 6, 34, 4), floors=SOIL); m.scatter(BIRCH, 8, (46, 20, 12, 22), floors=SOIL)
    m.scatter(BUSH, 44, floors=SOIL)
    m.scatter(BUSH, 10, (10, 28, 42, 14), floors=(WEEDY,))
    m.scatter(["rock_small", "rubble_pile"], 8, floors=SOIL)
    m.scatter(["grass_tuft"], 60, floors=SOIL + (WEEDY,))
    m.scatter(["w_rosette", "w_mushrooms", "w_spikefruit"], 10, floors=SOIL, solid=False)
    if DECALS:
        m.scatter(DECALS, 46, floors=ROAD, flat=True, solid=False)
    m.scatter(["water_puddle"], 6, (10, 28, 42, 22), floors=ROAD)
    # ---------------------------------------------------------------- the living
    m.actor("rh_wilma", 5, 14, id="rh_wilma", face=0)
    m.actor("rh_henk", 39, 24, id="rh_henk", face=0, on_death=["set_flag('rh_henk_dead')"])
    m.actor("rh_tessen", 12, 36, id="rh_tessen", face=0)
    m.actor("rh_lotte", 26, 21, id="rh_lotte", face=0)                        # behind the porch counter; the roof opens as soon as somebody steps up to it (zone "peek")
    next(z for z in m.zones if z["id"] == "rh_shop_shell")["peek"] = [29, 19, 3, 8]
    m.actor("rh_roth", 20, 12, id="rh_roth", face=4)
    m.actor("rh_thal", 30, 12, id="rh_thal", face=4, on_death=["set_flag('sq_thal_dead')"], **{"if": "not flag('sq_thal_gone')"})
    m.actor("rh_collector", 20, 36, id="rh_collector", face=6, on_death=["set_flag('rh_collector_dead')"], **{"if": "not flag('rh_tax_gone')"})
    m.actor("rh_taxman", 19, 39, id="rh_taxman1", face=6, **{"if": "not flag('rh_tax_gone')"})
    m.actor("rh_taxman", 23, 38, id="rh_taxman2", face=4, **{"if": "not flag('rh_tax_gone')"})
    m.actor("rh_sow", 48, 14, id="rh_sow", wander=2, on_death=["set_flag('rh_sow_dead')"], **{"if": "not flag('rh_sow_gone')"})
    m.actor("rh_piglet", 49, 15, id="rh_piglet1", wander=2, **{"if": "not flag('rh_sow_gone')"})
    m.actor("rh_piglet", 46, 14, id="rh_piglet2", wander=2, **{"if": "not flag('rh_sow_gone')"})
    m.actor("rh_walker", 15, 16, id="rh_walker", wander=1)
    # ---------------------------------------------------------------- things that happen
    m.trigger("rh_night", 0, 0, W, H, [txt("03:17", "Every lamp on the forecourt goes out at once.\n\nIn the dark the two pumps begin to tick. The little wheels behind the glass are turning: litres, tenths of litres, a price in a money nobody has. In the booth by the diner the telephone rings, twice, and stops in the middle of the third ring.\n\nYou count, because by now you always count. Sixty-one. Then the lamps come back, and a moth that had settled on the glass goes on walking as if nothing had happened."),
                                       "set_flag('rh_saw_317')", "sfx('clock_stop')"], stop=False, **{"if": "hour() == 3 and not flag('rh_quiet')"})
    m.trigger("rh_room1", 19, 11, 3, 4, [say("Room 1. A woman with her leg in splints looks up from a game of patience and puts her hand, without hurry, on a courier's pistol.")])
    m.trigger("rh_room3", 29, 11, 3, 4, [say("Room 3. The curtains are pinned shut. A young man in a grey shirt stands with his back to the wall, holding a table knife as if somebody had told him how.")], **{"if": "alive('rh_thal') and not flag('sq_thal_gone')"})
    m.trigger("rh_sow_t", 0, 0, W, H, ["quest_set('sq_back_lot', 100)"], stop=False, **{"if": "flag('rh_sow_dead') and quest('sq_back_lot') >= 10 and not quest_done('sq_back_lot')"})
    m.trigger("rh_thal_t", 0, 0, W, H, ["remove_actor('rh_thal')"], stop=False, **{"if": "flag('sq_thal_gone')"})      # handed over while the player stood in Kreuzweg
    m.trigger("rh_tax_t", 0, 0, W, H, ["quest_set('sq_road_tax', 120)"], stop=False, **{"if": "flag('rh_collector_dead') and not quest_done('sq_road_tax')"})
    m.trigger("rh_lot_t", 40, 7, 17, 12, [say("The old car park. Something heavy has made paths through the weeds, all of them leading to the bus.")])
    # ---------------------------------------------------------------- ways in and out
    m.spawn("default", 5, 46); m.spawn("from_world", 3, 46); m.spawn("east", 60, 46); m.spawn("from_pit", 40, 24)
    m.exit(0, 40, 1, 14, "world", name="Motorway west, to Eisenheim"); m.exit(W - 1, 40, 1, 14, "world", name="Motorway east, to Kreuzweg")
    return m

# ====================================================================================== under the garage
def room(m, x0, y0, x1, y1, floor):
    m.fill(x0, y0, x1 - x0 + 1, y1 - y0 + 1, floor)

def enclose(m, mat, regions=()):
    for y in range(m.h):
        for x in range(m.w):
            if m.fl[y][x] != "": continue
            if any(m.inside(x + dx, y + dy) and m.fl[y + dy][x + dx] != "" for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                mm = mat
                for (a, b, c, d, k) in regions:
                    if a <= x <= c and b <= y <= d: mm = k
                m.wl[y][x] = mm

def under():
    m = Map("roadhouse_under", "Under the Last Litre", 36, 24, floor="", outdoor=False, cutaway="all", region="iron_basin", weather=["clear"],
            music="dungeon_bunker", amb="bunker_hum", ambient=[.22, .24, .27], dark=14, spawn_face=2,
            first_enter=[txt("The pit", "Under the grate the grease pit goes on down: somebody has broken through its floor and set a ladder in the hole.\n\nA gallery of poured concrete, older than the garage. Three steel hatches in the north wall, each as wide as a doorway, stencilled 1, 2, 3. The air is thick and sweet, and it catches at the back of the throat.\n\nSomewhere ahead a thing is humming that has no business to have power."),
                         "quest_set('sq_dead_line', 20)"])
    m.rng = random.Random(317)
    room(m, 3, 9, 6, 12, "concrete_cracked")                 # foot of the ladder
    room(m, 7, 10, 24, 11, "metal_grate")                    # the tank gallery
    room(m, 7, 8, 7, 9, "concrete")                          # fan niche
    for x in (9, 14, 19): room(m, x, 8, x + 2, 9, "concrete" if x < 19 else "concrete_cracked")
    m.fl[10][25] = "metal_plate"                             # vault door
    room(m, 26, 7, 32, 13, "tiles_dark")                     # line relay 4
    m.fl[12][13] = "rubble"; m.fl[13][13] = "rubble"         # where the wall gave
    room(m, 10, 14, 16, 18, "dirt"); room(m, 17, 15, 23, 17, "dirt"); room(m, 24, 15, 30, 17, "dirt")
    m.fl[14][29] = "rubble"                                  # the hole into the back of the vault
    m.patches("rock", 7, 1, 2, rect=(10, 14, 20, 5), only=["dirt"])
    enclose(m, "concrete", regions=[(8, 13, 33, 20, "rock"), (25, 6, 33, 14, "bunker"), (12, 12, 14, 13, "rock")])
    m.wl[14][29] = ""; m.wl[12][13] = ""; m.wl[13][13] = ""
    # ---- ladder and gallery
    m.prop("ladder_up", 3, 9, id="rh_ladder_up", name="Ladder", use=["sfx('step_metal1')", "goto_map('roadhouse', 'from_pit')"])
    m.prop("crate", 6, 12, name="Henk's crate", container={"items": [["fuel_can", 1], ["flashlight", 1], ["wire", 2]]}, use=["set_flag('rh_stole_henk')"] + THEFT)
    m.prop("lever_panel", 7, 8, id="rh_fan", name="Extractor switch", dialogue="rh_fan")
    for n, x in ((1, 9), (2, 14), (3, 19)):
        m.prop("pipe_cluster", x, 8, id="rh_tank%d" % n, name="Tank %d manifold" % n,
               **({"dialogue": "rh_tank3"} if n == 3 else {"desc": "The dip gauge reads EMPTY. You knock on the hatch and the whole tank answers, like a bell under water."}))
        m.prop("valve_wheel", x + 2, 8, name="Valve", desc="Chained shut in 2073 by somebody who expected to come back.")
    m.prop("water_puddle", 20, 9, name="Petrol", desc="It has been weeping out of the flange for a long time. Slag beetles have been at the seal: the edges are chewed bright.")
    m.light(5, 10, "#ffd9a0", 4, .7, .05, z=2.0, always=True)
    m.light(12, 10, "#ff5a40", 4, .5, .3, z=2.2, always=True); m.light(21, 11, "#ff5a40", 4, .5, .3, z=2.2, always=True)
    m.door(25, 10, "metal", lock=50, key="rh_vault_key", name="Steel door", desc="LINE RELAY 4. FEDERAL OFFICE FOR CONTINUITY. NO ADMITTANCE.",
           req_fail="Locked. A new padlock on an old door, and the hasp has been cut and rewelded.")
    # ---- the relay vault
    m.zone("rh_vault", 26, 7, 7, 7, name="Line Relay 4", indoor=True, enter=["quest_set('sq_dead_line', 30)", say("A room the size of a kitchen, warm as a stable. Two cabinets of relays are working: you can hear them, a dry click every second, like a clock that has only one hand.", "quest")])
    m.prop("server_rack", 27, 7, name="Relay cabinet", desc="FOC LINE EQUIPMENT. NO USER-SERVICEABLE PARTS. The seal on the door is a lead disc with a number. It is unbroken.")
    m.prop("server_rack", 28, 7, name="Relay cabinet", desc="Row after row of relays, closing and opening in an order that is nearly a pattern.")
    m.prop("console", 30, 7, id="rh_relay", name="Relay console", dialogue="rh_relay")
    m.prop("transformer", 32, 9, name="Cell bank", desc="Sealed cells in a steel frame, 2071, guaranteed by the maker for two hundred years. He is going to be right.")
    m.prop("fuse_box", 32, 11, id="rh_tap", name="Somebody's tap", dialogue="rh_tap", desc="Not part of the installation. A welder's cable is clamped across the cell bank with two mole wrenches and goes up through the ceiling in a length of garden hose.")
    m.prop("bone_pile", 29, 9, name="Line inspector", text="He is sitting against the cabinet with his knees drawn up, in what is left of a grey dust coat. A rubber stamp has fallen out of the finger bones. The duty log on his knee is open at 6 November 2073.\n\nThe last entry reads: '03:17. Eastern terminal lost. Western terminal answers. Holding the line open as instructed.'\n\nUnder it, in pencil, in the same hand, much later: 'Still holding.'")
    m.container("footlocker", 26, 13, items=[["rh_line_log", 1], ["val_watch", 1], ["junk_stamp", 1], ["ration_d4", 2]], lock=30, name="Inspector's locker")
    m.prop("w_warning_light", 31, 13, name="Fault lamp")
    m.light(29, 8, "#6ab0ff", 5, .7, .15, z=1.4, always=True)
    # ---- the nest
    m.prop("bone_pile", 15, 14, name="Bones", desc="A scavenger, by the boots. He came in the way you did and went no further than this.")
    m.container("sack_pile", 16, 14, loot="wl_scav_pack", items=[["lockpick", 1], ["coin", [10, 25]]], name="Rotted pack")
    m.prop("mushroom_glow", 11, 17); m.prop("mushroom_glow", 20, 15); m.prop("mushroom_glow", 27, 17); m.prop("w_mushrooms", 12, 14, solid=False); m.prop("bone_pile", 22, 17)
    m.prop("rubble_pile", 10, 14); m.prop("rubble_pile", 23, 15)
    for i, (x, y) in enumerate(((12, 16), (14, 17), (19, 16), (22, 16))):
        m.actor("slag_beetle", x, y, id="rh_beetle%d" % (i + 1), wander=2, on_death=["add_num('rh_beetles_dead', 1)"], **{"if": "not flag('rh_nest_gone')"})
    m.actor("giant_rat", 16, 11, id="rh_rat1", wander=2); m.actor("giant_rat", 22, 10, id="rh_rat2", wander=2)
    # ---- what happens down here
    m.trigger("rh_fumes", 17, 8, 8, 4, [say("Petrol fumes. Your eyes water and the lamp flame leans toward the third hatch. A spark down here would be heard in Kreuzweg.", "bad"), "risk(60, 'nauseous', 30)"],
              **{"if": "not flag('rh_vented')"})
    m.trigger("rh_breach", 12, 11, 3, 2, [say("Here the wall has been chewed through from the far side. Beyond it the concrete stops and the earth begins, warm, and ticking with small hard feet.")])
    m.trigger("rh_nest_t", 0, 0, 36, 24, ["set_flag('rh_nest_clear')", say("Nothing moves in the burrow any more.", "quest")], stop=False,
              **{"if": "num('rh_beetles_dead') >= 4 and not flag('rh_nest_clear')"})
    m.spawn("default", 4, 10); m.spawn("from_pit", 4, 10)
    return m

def ascii(m):
    occ = {}
    for p in m.props:
        if "prop" in p:
            sw, sh = m.size(p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw): occ[(p["x"] + i, p["y"] + j)] = ("u" if any(k in p for k in ("use", "dialogue", "text")) else "c" if "container" in p else "o") if p.get("solid", True) and not p.get("flat") else ","
        if "door" in p: occ[(p["x"], p["y"])] = "D"
    for a in m.actors: occ[(a["x"], a["y"])] = "@"
    sym = {"asphalt": "=", WEEDY: "~", "gravel": "-", "concrete": "_", "tiles_clinic": "_", "tiles_dark": "_", "wood_planks": "_", "mud": "m", "metal_grate": "+", "dirt": ".", "": " "}
    print("    " + "".join(str(i // 10 % 10) for i in range(m.w))); print("    " + "".join(str(i % 10) for i in range(m.w)))
    for j in range(m.h):
        print("%3d " % j + "".join("#" if m.wl[j][i] else occ.get((i, j), sym.get(m.fl[j][i], " ")) for i in range(m.w)))

if __name__ == "__main__":
    for build in (surface, under):
        m = build()
        buildings.orient_map(m)        # furniture turns its back to the wall it stands at
        if "--ascii" in sys.argv: ascii(m)
        m.save()
