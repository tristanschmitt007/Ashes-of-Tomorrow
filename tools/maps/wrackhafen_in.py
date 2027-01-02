"""Inside the ships of Wrackhafen: the Atlas (market hall, harbour office, chart room) and the Oriole (saloon, cabins, bridge).
Run: ~/tools/venv/bin/python tools/maps/wrackhafen_in.py      -> data/maps/wrackhafen_atlas.json, data/maps/wrackhafen_oriole.json
The town outside is tools/maps/wrackhafen.py; people and talk are data/actors|dialogues/wrackhafen.json."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from maps.e2 import room, enclose

OIL = dict(color="#ffb668", r=7, e=1.1, flicker=.10, z=1.6, always=True)
HANG = dict(color="#ffd092", r=10, e=1.1, flicker=.04, z=4.5, always=True)
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
THEFT = ["add_num('wh_thefts', 1)", "karma_add(-1)", say("Found it is yours, the sign says. This had not been lost.", "dim")]


def atlas():
    m = Map("wrackhafen_atlas", "The Atlas", 72, 36, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="settlement", amb="wind", ambient=[.40, .38, .34], dark=6, spawn_face=6,
            first_enter=["show_text('In the hold', 'You come in through the side of a ship, and you are standing in the market.\\n\\nThe hold is as high as a church. Lamps hang on the hook of a crane, and under them there are stalls, and behind the stalls, up into the dark, stands the cargo: steel boxes, four high, each with a number, and most of them open and with curtains in them.\\n\\nIt smells of sausage and cold iron. NO SMOKING, it says, in letters taller than you are.')"])
    m.mat = "scrap"; m.mats = [(46, 2, 70, 34, "bunker")]
    F = "metal_plate"
    room(m, 4, 6, 44, 30, F); room(m, 22, 31, 25, 33, "metal_grate")                                          # the hold, and the way in
    room(m, 6, 10, 42, 15, "wood_planks"); room(m, 6, 16, 14, 28, "wood_planks"); room(m, 24, 17, 32, 23, "wood_planks"); room(m, 21, 24, 26, 30, "metal_grate")      # boards in front of the stalls and under the council's table, a grating where one comes in
    room(m, 45, 16, 64, 17, "metal_grate"); room(m, 49, 5, 61, 13, "carpet_red"); room(m, 63, 5, 67, 13, "wood_planks")          # the gangway; the harbour office; where she sleeps
    room(m, 49, 20, 66, 30, "wood_planks")                                                                   # the chart room
    room(m, 55, 14, 55, 15, "carpet_red"); room(m, 55, 18, 55, 19, "wood_planks"); room(m, 62, 9, 62, 9, "wood_planks")
    enclose(m)
    m.exit(22, 33, 4, 1, "map:wrackhafen:from_atlas", name="Out, and down the steps"); m.spawn("default", 24, 30)
    m.door(55, 14, "office", id="wh_door_office", name="Harbour office", desc="PETERSEN. Knock, it says, and somebody has: there's a dent."); m.door(55, 19, "office", id="wh_door_chart", name="Chart room", desc="QUIET PLEASE. THE MOON."); m.door(62, 9, "office", name="Private", desc="It is only a door with PRIVATE on it. She has nothing in there but a bed.")
    # the cargo along the back of the hold, and what has been made of it
    BOX = ["Box 398", "Box 12", "Box 2204", "Box 731", "Box 5", "Box 3119"]; TX = ["Opened on Sunday. Pistols and toasters.", "Umbrellas. Nine hundred.", "Still shut. Children have drawn on it what they think is in it: a horse.", "Somebody lives here. The curtains were flags.", "Left shoes, eleven thousand.", "Shut. It hums a little. It has been put at the end of the list."]
    for i in range(6): m.prop("cargo_container", 5 + 6 * i + (i > 2) * 2, 6, name=BOX[i], desc=TX[i])
    for i, y in enumerate((9, 16, 23)): m.prop("cargo_container", 4, y, 1, name=("Box 880", "Box 4031", "Box 66")[i], desc=("A barber, Tuesdays.", "Ping-pong balls. They had to shut it again at once.", "Nobody draws number sixty-six. They put it back into the hat and say nothing about it.")[i])
    # the market
    def P(n, x, y, r=0, **kw): return m.prop(n, x, y, r, **kw)
    st = {"wh_trader": m.stall("guns", 12, 10, "rust", name="Ilse's stall", desc="Box 398, as far as it goes."), "wh_hauke": m.stall("sausage", 19, 10, "red", name="Sausages", desc="What they're made of is written up on a board, and rubbed out again, and written up."),
          "wh_lene": m.stall("tins", 27, 10, "green", name="Tins without a label", desc="Three tokens, or five with a hint."), "wh_folkert": m.stall("fish", 34, 10, "blue", name="Dried fish", desc="It was alive at low water."),
          "wh_gesche": m.stall("cloth", 8, 17, "red", "y", name="Coats", desc="Out of the wardrobes of the Saint Elmo. In some of the pockets there are still theatre tickets."), "wh_momke": m.stall("lamps", 8, 23, "green", "y", name="Lamps and wicks")}
    fronts = [q for v in st.values() for q in v["front"][::2]]
    P("crate", 15, 10, name="Toasters"); P("w_crate_wood", 11, 10, name="Toasters"); P("w_barrel_stove", 22, 10, name="Smoker", desc="Under the NO SMOKING."); P("crate", 30, 10); P("crate", 31, 10); P("handcart_sacks", 14, 27, name="Sea salt"); P("barrel", 36, 18, name="Brine"); P("barrel", 37, 19, name="Brine"); P("sack_pile", 42, 22, name="Salt"); P("sack_pile", 42, 23, name="Salt")
    for x, y in ((16, 15), (28, 15), (38, 23), (15, 23)): P("w_pole_lamp", x, y, name="Market lamp", light=dict(OIL, z=4.2), desc="A cargo lamp on a boat's derrick.")
    for x, y in ((14, 14), (26, 14), (38, 13), (20, 22), (32, 22), (10, 22), (24, 29), (40, 27)): m.light(x, y, **{k: v for k, v in HANG.items() if k != "z"}, z=4.5)
    m.container("crate", 41, 11, loot="wh_crate", name="Drawn and not fetched", desc="A name on a slip. He drowned on the Thursday before.", use=THEFT); m.container("w_trunk_duffel", 42, 12, loot="wh_crate", name="Box 12, the rest", use=THEFT); m.container("crate", 8, 29, loot="wh_crate", name="A box", use=THEFT)
    # the council: a table in the market, where everybody can listen
    for i in range(2): P("f_table_trestle", 26 + 2 * i, 20, 1, id="wh_council%d" % i, name="The council table", desc="Anybody may sit down at it. Each chair has a price tag on a string: 12. The string on the one at the end has been worn through, and mended, and worn through.")
    for x in (26, 27, 28, 29): P("chair", x, 19, solid=False, name="Chair", desc="Twelve tokens. Don't buy it. Everybody does."); P("chair", x, 21, solid=False, name="Chair", desc="Twelve tokens.")
    P("notice_board", 31, 17, name="The lots", desc="SUNDAY, AFTER THE BELL: BOXES 399 TO 402. ONE BOX A FAMILY. NO EXCHANGES. THE SHOES WERE NOT OUR FAULT."); P("banner_freecities", 25, 17, name="Flag of the Free Cities", desc="Two years behind with the dues. They hang it up all the same. It was in a box.")
    for x, y in ((18, 27), (30, 27)): P("bench", x, y, name="Bench", lint=False, desc="Out of the lifeboat.")
    # in the middle, where the two ways of the market cross: her anchor, and who has time
    P("wh_hook", 19, 18, name="The anchor of the Atlas", desc="They got it in through the side, in the second winter, with forty people and a song. It was to hold her, they said. She has been lying quite still since 2073.")
    for x, y in ((18, 21), (21, 21)): P("bench", x, y, lint=False, name="Bench", desc="Out of the lifeboat. THIRTY PERSONS, it says on the back.")
    P("fire_barrel", 20, 28, name="Fire barrel"); P("ladder_up", 43, 8, name="Ladder to the bulwark", desc="Up there one can read things out, and be heard in the whole town. It is not often done.")
    # the harbour office
    P("f_desk_metal", 54, 8, name="Swantje Petersen's desk", desc="Three telephones. None of them has a wire. They stop people from sitting on the edge."); P("chair", 54, 10, solid=False, id="wh_chair", name="The chair", desc="It costs twelve tokens. It's a fair price."); P("chair", 55, 10, solid=False, name="The other chair")
    P("rg_drawers", 50, 5, name="Files", desc="FOUND. FOUND. FOUND. MARLIN, and that is a drawer of its own."); P("safe", 60, 5, name="Safe", desc="Her father's. Open, and empty, and dusted. She does her hiding elsewhere."); P("shelf", 58, 5, name="Log books", desc="The Atlas's own. The last entry is: a noise amidships."); P("f_sideboard", 54, 5, name="Sideboard", desc="A hat, a bell rope, a photograph of a man who is looking past the camera at a light."); P("lamp_floor", 60, 12, name="Lamp", light=OIL); P("lamp_floor", 49, 9, name="Lamp", light=OIL)
    m.container("f_tool_cabinet", 49, 7, r=1, items=[["coin", [20, 45]], ["val_watch", 1]], lock=55, name="Petty cash", use=["karma_add(-1)", "add_num('wh_thefts', 1)", say("Petty cash, it says. It isn't all that petty.", "dim")])
    P("bed", 64, 5, name="A narrow bed", desc="Her father's. She has never bought a wider one."); P("f_wardrobe", 67, 5, name="Wardrobe"); P("w_lantern", 67, 11, name="Lamp", light=OIL)
    # the chart room
    P("wh_machine", 56, 23, id="wh_machine", name="The tide machine", dialogue="wh_machine", desc="Eleven brass wheels, one for each thing that pulls at the sea. It takes up most of the room and all of his life.", light=dict(color="#ffd890", r=6, e=.9, flicker=.04, z=2.0, always=True))
    P("f_table_trestle", 62, 24, 1, name="Chart table", desc="The sandbanks, drawn afresh every winter. They never stay where he puts them."); P("rg_files", 50, 20, name="Tables, 2147 to today", desc="Two sheets for a day. All in the same hand from the fourth year on."); P("rg_files", 52, 20, name="Tables, his father's"); P("shelf", 57, 20, name="Almanacs"); P("shelf", 58, 20, name="Almanacs", desc="NAUTICAL ALMANAC FOR THE YEAR 2073. It goes on for some months after there was anybody to use it."); P("wall_clock_post", 60, 20, name="Ship's clock", desc="Right, to the second. He sets it by the sea."); P("wh_helm", 62, 28, name="The Atlas's wheel", desc="They carried it down here when the bridge began to lean. It still turns. Something far away below turns with it.")
    P("bed", 50, 28, name="Ommen's bunk"); P("footlocker", 52, 28, name="Ommen's chest"); P("lamp_floor", 49, 24, name="Lamp", light=OIL); P("lamp_floor", 66, 22, name="Lamp", light=OIL); P("chair", 58, 25, solid=False, name="Stool", desc="It isn't quite where he thinks it is."); P("w_barrel_stove", 65, 20, name="Stove")
    for x, y in ((55, 9), (65, 9), (55, 26), (63, 26), (51, 22), (50, 16), (60, 16)): m.light(x, y, color="#ffd8a0", r=8, e=.95, flicker=.03, z=3.0, always=True)
    # who is here
    A = lambda t, x, y, f=2, id=None, **kw: m.actor(t, x, y, id=id or t, face=f, **kw)
    A("wh_swantje", 54, 7, 2); A("wh_tjark", 57, 25, 6); [A(k, *v["sell"][:2], v["sell"][2]) for k, v in st.items()]; A("wh_watch1", 27, 29, 4, id="wh_watch4"); A("wh_folk1", 24, 14, 6, id="wh_folk9", wander=3); A("wh_folk2", 18, 20, 2, id="wh_folk10", wander=4); A("wh_folk6", 34, 18, 1, id="wh_folk11", wander=4); A("wh_folk5", 30, 14, 6, id="wh_folk12", wander=2)
    maplib.daily(m.id, {"wh_swantje": {"quest('wh_high_water') == 110": [[6, "post"], [18, "stand", 52, 11, 2], [22.5, "sleep", 64, 5]], "": [[6, "post"], [20, "stroll", 56, 11, 4], [23.8, "sleep", 64, 5]]}, "wh_tjark": [[5, "post"], [14, "stand", 62, 25, 6], [16, "post"], [21.5, "sleep", 50, 28]],
                        "wh_trader": [[7, "sell", *st["wh_trader"]["sell"]], [20, "seat", 27, 19], [22, "stand", 15, 14, 2]], "wh_folk9": [[7, "browse", fronts], [14, "post"], [19, "seat", 26, 21], [23, "post"]], "wh_folk10": [[8, "browse", fronts[5:] + fronts[:5]], [19.2, "seat", 28, 21], [22.8, "post"]], "wh_folk11": [[6.5, "post"], [10, "browse", fronts[8:] + fronts[:8]], [18.5, "seat", 18, 27]], "wh_folk12": [[6.8, "post"], [12, "browse", fronts[3:] + fronts[:3]], [18.8, "seat", 30, 27]],
                        # the stallholders live in the boxes behind their stalls
                        **{k: [[h, "sell", *st[k]["sell"]], [e, "stroll", 20 + 5 * i, 24, 4], [e + 1.6, "inside", 7 + 6 * i, 9, 7 + 6 * i, 7]] for i, (k, h, e) in enumerate((("wh_hauke", 8, 21), ("wh_lene", 8.5, 19), ("wh_folkert", 7, 18.5), ("wh_gesche", 9, 20), ("wh_momke", 7.5, 21.5)))}})
    m.validate(); m.save()


def oriole():
    m = Map("wrackhafen_oriole", "The Oriole", 72, 22, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="settlement", amb="wind", ambient=[.48, .45, .39], dark=5, spawn_face=6,
            first_enter=["show_text('Welcome aboard', 'The carpet has been beaten. The brass has been polished. There are twelve tables in the saloon with a cloth on each, and on each of the cloths are four cups, upside down, so that no dust gets in.\\n\\nYou have sand in your boots, and you are suddenly very much aware of it.\\n\\nA clock is ticking. It is the only thing in Wrackhafen that is in a hurry.')"])
    m.mat, m.mats = "plaster", []; C, W, T = "carpet_red", "wood_planks", "tiles_clinic"
    room(m, 3, 4, 28, 15, C); room(m, 30, 4, 39, 15, W); room(m, 29, 9, 29, 10, W); room(m, 34, 16, 35, 18, W)               # saloon, foyer, the gangway door
    room(m, 41, 9, 60, 10, C); room(m, 40, 9, 40, 10, C)                                                                    # the corridor
    CAB = [(41, 4), (46, 4), (51, 4), (56, 4), (41, 12), (46, 12), (51, 12), (56, 12)]
    for i, (x, y) in enumerate(CAB): room(m, x, y, x + 3, y + 3, W); room(m, x + 1, 8 if y < 9 else 11, x + 1, 8 if y < 9 else 11, W)
    room(m, 62, 5, 68, 14, "metal_plate"); room(m, 61, 9, 61, 10, "metal_plate")                                            # the bridge
    enclose(m)
    m.exit(34, 18, 2, 1, "map:wrackhafen:from_oriole", name="The gangway"); m.spawn("default", 34, 16)
    P = lambda n, x, y, r=0, **kw: m.prop(n, x, y, r, **kw)
    BRASS = dict(color="#ffe0a8", r=6.5, e=1.0, flicker=.02, z=2.2, always=True)
    n = 0
    for r, y in enumerate((6, 12)):
        for c in range(6):
            n += 1; x = 5 + 4 * c; P("table_round", x, y, id="wh_table%d" % n, name="Table %d" % n, desc={11: "She stops here at nine, and looks for something in her bag.", 12: "The cloth has been darned by somebody with a great deal of time. One cup is the right way up."}.get(n, "A cloth, four cups, upside down. It was laid in the year '57, and then again, every evening."), light=dict(BRASS, r=3.6, e=.6, z=1.0) if n in (2, 5, 8, 12) else {})
            if n not in (2, 5, 8, 12): m.props[-1].pop("light")
            for a, b, q in ((0, -1, 0), (-1, 0, 1)): P("chair", x + a, y + b, q, solid=False, name="Chair", desc="Mended. All forty-eight of them have been.")
            for a, b, q in ((1, 0, 1), (0, 1, 0)): P("chair", x + a, y + b, q, solid=False, name="Chair", desc="Mended, twice.")
    for x in (4, 12, 20, 27): P("lamp_floor", x, 4, name="Saloon lamp", light=BRASS)
    for x in (8, 24): P("lamp_floor", x, 15, name="Saloon lamp", light=BRASS)
    P("counter", 7, 4, name="Buffet"); P("counter", 9, 4, name="Buffet", desc="TEA. COFFEE. OPEN SANDWICHES. Underneath, very small: as soon as we sail."); P("w_jukebox", 15, 4, name="Music box", desc="It plays at seven, for the passenger."); P("g_fern", 3, 15, solid=False, name="Potted fern", desc="It has come through forty years of this. It must be the tea."); P("g_fern", 28, 4, solid=False, name="Potted fern"); P("sink", 18, 4, name="Sink", desc="Forty-eight cups on the rack. They were never used. They've been washed.")
    for x, y in ((7, 9), (15, 9), (23, 9), (34, 11), (44, 9), (51, 9), (58, 9), (65, 9)): m.light(x, y, color="#ffe4b4", r=9 if x < 40 else 6, e=.9, flicker=.02, z=3.2, always=True)
    # the foyer
    P("counter", 33, 7, name="Purser's counter", desc="A passenger list, a stamp, a cash box with the right change in it for forty years."); P("counter", 35, 7, name="Purser's counter"); P("wall_clock_post", 38, 5, name="The clock", desc="It is fast by half a minute. She sets it back every evening, at one minute to nine."); P("shelf", 33, 4, name="Keys", desc="Sixteen hooks, sixteen keys."); P("rg_files", 35, 4, name="Lost property", desc="One umbrella. A glove. A teddy bear with a label: CLAIMED. It was never claimed.")
    P("bench", 31, 13, name="Bench", lint=False); P("notice_board", 37, 13, name="Board", desc="TODAY: HELGOLAND. DEP. 21:00. SEA STATE: and there somebody has put, every day, in chalk, the truth."); P("lamp_floor", 31, 4, name="Lamp", light=BRASS); P("lamp_floor", 39, 12, name="Lamp", light=BRASS); P("w_trunk_duffel", 39, 15, name="A suitcase", desc="NOT WANTED ON VOYAGE.")
    # the cabins
    for i, (x, y) in enumerate(CAB):
        k = i + 1; dy = 8 if y < 9 else 11; m.door(x + 1, dy, "office", id="wh_cabin%d" % k, name="Cabin %d" % k, **({"lock": 45, "desc": "PURSER. Locked, and the key is on the inside."} if k == 8 else {"desc": "For whoever comes."}))
        P("bed", x, y + (0 if y < 9 else 1), name="Bunk, cabin %d" % k, desc="Starched. There's a card on the pillow with a small blue ship on it.", **({"use": "rest_at('bed')"} if k == 3 else {})); P("sink" if i % 2 else "f_sideboard", x + 3, y + (0 if y < 9 else 1), name="Basin" if i % 2 else "Locker"); P("w_lantern", x + 3, y + 3, name="Lamp", light=dict(BRASS, r=4.5))
    m.container("footlocker", 59, 14, items=[["coin", [8, 20]], ["val_watch", 1]], name="The purser's locker", desc="A uniform, folded. Under it, wrapped in tissue paper, and much too small: a yellow coat. So it was the yellow one.", use=THEFT)
    for x in (44, 54): P("w_lantern", x, 9, name="Lamp", light=BRASS, solid=False)
    # the bridge
    P("wh_helm", 64, 7, 0, name="The wheel", desc="West-north-west, it says, and then there was something in the way. She dusts it at six."); P("desk_terminal", 62, 5, name="Radio", desc="Here is the Oriole, says a slip beside it. We are delayed. It was sent eleven thousand times and then the battery was needed for the lamps."); P("rg_ledger", 66, 5, name="Log", desc="21:00. Delayed. 21:00. Delayed. It fills nine volumes. The handwriting gets better."); P("lamp_floor", 68, 13, name="Lamp", light=BRASS); P("radio_set", 68, 5, name="Whistle cord", desc="A brass handle on a chain. She has polished it, and never pulled it."); P("bench", 64, 13, name="Pilot's bench", lint=False)
    P("chair", 62, 6, solid=False, name="Chair")
    A = lambda t, x, y, f=2, id=None, **kw: m.actor(t, x, y, id=id or t, face=f, **kw)
    A("wh_dorothee", 34, 6, 2); A("wh_feldt", 24, 11, 2, **{"if": "quest('wh_ferry') != 110"})
    ROUND = [[7, 9], [11, 9], [15, 9], [19, 9], [23, 9], [27, 9], [7, 14], [11, 14], [15, 14], [18, 14]]
    maplib.daily(m.id, {"wh_dorothee": {"quest('wh_ferry') == 100 or quest('wh_ferry') == 120": [[1, "sleep", 56, 13], [6, "post"], [19, "seat", 26, 12], [20.9, "stand", 65, 9, 2], [22, "post"]], "": [[1, "sleep", 56, 13], [6, "post"], [20.9, "guard", ROUND], [22, "post"]]},
                        "wh_feldt": [[0, "seat", 25, 11]]})
    m.validate(); m.save()


atlas(); oriole()
