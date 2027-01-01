"""What lies behind the beaches (scripts/systems/shore.gd): the insides of the wrecks, of Red Sand Light and of the Blackwater.
Run: ~/tools/venv/bin/python tools/maps/shore_in.py      -> data/maps/wreck_sloop|wreck_trawler|wreck_tug|red_light_in|blackwater_in.json
The three wrecks are patterns: Shore.ensure_inside() makes one of them into the inside of a certain ship, puts her name for @SHIP, her log for
@LOG, the way back to her ladder for map:@OUT, and throws the dice for everything that has "odds". People: data/actors|dialogues/shore.json."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from maps.e2 import room, enclose
maplib.FLOORS += [f for f in ("sand_wet", "swamp_mud") if f not in maplib.FLOORS]

OIL = dict(color="#ffb668", r=6, e=1.0, flicker=.12, z=1.6, always=True)
DAY = dict(color="#a9bcc4", r=6, e=.75, flicker=.0, z=3.0, always=True)          # what comes in through a porthole
LOG = dict(name="Log book", text="@SHIP\n\n@LOG", solid=False)
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
def wreck(id, w, h, amb=.24):
    m = Map(id, "@SHIP", w, h, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="wasteland", amb="wind", ambient=[amb * .92, amb, amb * 1.06], dark=30, spawn_face=6, pattern=True)
    m.mat, m.mats = "scrap", []
    return m


def sloop():
    m = wreck("wreck_sloop", 22, 14); P = m.prop
    room(m, 4, 4, 14, 8, "wood_planks"); room(m, 15, 5, 16, 7, "wood_planks"); room(m, 17, 6, 17, 6, "wood_planks"); room(m, 9, 9, 10, 10, "metal_grate")
    m.patches("swamp_mud", 2, 1.2, 2.0, rect=(4, 4, 6, 3), only=["wood_planks"]); m.patches("sand_wet", 3, 1, 1.8, rect=(10, 5, 7, 3), only=["wood_planks"]); enclose(m)
    m.exit(9, 10, 2, 1, "map:@OUT", name="Up the companionway"); m.spawn("default", 9, 8)
    P("bunk", 12, 4, name="Bunk", desc="The blanket has been folded into a square, and it's still a square, and it's green."); P("bunk", 15, 5, name="Bunk", solid=False, desc="Too short for anybody but a boy.")
    P("f_table_folding", 9, 5, name="Cabin table", desc="There's a rim round it so that nothing falls off when she rolls. Everything has slid against the rim on one side, and stayed there."); P("chair", 8, 5, solid=False, name="Stool")
    P("desk", 6, 4, name="Chart table", desc="A chart with a pencil line on it. The line goes very straight for a long way, and then it stops, and there's a small hole where the pencil went through."); m.prop("rg_ledger", 6, 6, **LOG)
    m.container("footlocker", 12, 7, loot="sh_wreck", name="Seaman's chest", desc="There's a photograph inside the lid. The sea has taken the faces and left the dresses."); m.container("f_locker_green", 4, 4, loot="sh_hut", name="Oilskins", desc="They're hanging up, all four, and the boots are under them, as if it were only that nobody was in them just now.")
    m.container("crate", 15, 7, loot="sh_small", name="Stores", desc="Tins. No labels: the sea has eaten them off. Dinner will be a surprise."); P("w_barrel_stove", 4, 7, name="Stove", desc="Cold. There's a pan on it, and the rust in the pan has kept the shape of two eggs.")
    P("w_lantern", 11, 7, name="Lantern", solid=False, light=OIL, odds=.5); m.light(7, 6, **DAY); m.light(13, 6, **DAY)
    P("bone_pile", 15, 6, name="Somebody", desc="He had lain down for a minute.", solid=False, odds=.35)
    m.actor("sh_hermit", 12, 6, id="sh_hermit", face=4, odds=.28)
    m.validate(); m.save()


def trawler():
    m = wreck("wreck_trawler", 32, 22); P = m.prop
    room(m, 4, 4, 11, 9, "wood_planks"); room(m, 12, 6, 13, 7, "metal_grate"); room(m, 14, 4, 25, 11, "metal_plate"); room(m, 26, 6, 26, 9, "metal_plate")
    room(m, 7, 10, 8, 12, "metal_grate"); room(m, 4, 13, 12, 17, "metal_plate"); room(m, 13, 15, 14, 16, "metal_grate")
    m.patches("swamp_mud", 5, 1.4, 2.8, rect=(14, 4, 12, 8), only=["metal_plate"]); m.patches("sand_wet", 3, 1.2, 2, rect=(14, 7, 12, 4), only=["metal_plate"]); m.patches("metal_grate", 2, 1, 1.6, rect=(4, 13, 8, 4), only=["metal_plate"]); enclose(m)
    m.exit(14, 15, 1, 2, "map:@OUT", name="Out on deck"); m.spawn("default", 12, 15); m.door(12, 6, "metal", name="Fish hold", desc="It shuts from this side. It has been kicked from the other.")
    # the mess
    P("bunk", 4, 4, name="Bunk", desc="Initials in the wood, and a tally in fives. It gets to forty-five."); P("bunk", 7, 4, name="Bunk", desc="One boot under it. The other one will be looking for it."); m.container("f_lockers_blue", 11, 4, loot="sh_hut", name="Crew lockers", desc="Five names on sticking plaster. One has been stuck over another, and that one over a third.")
    P("f_table_trestle", 6, 7, 1, name="Mess table", desc="Cards, dealt for three. It was a good hand, this one. He'd have won."); P("chair", 6, 6, solid=False, name="Chair"); P("chair", 7, 8, solid=False, name="Chair"); P("stove", 4, 9, name="Galley stove", desc="A rail round it, and a pot tied to the rail. The soup is a mineral now.")
    m.container("crate", 11, 9, loot="sh_small", name="Stores")
    # the hold
    for x, y, t in ((15, 4, "Full, once. One would rather it were empty than what it is."), (17, 4, "HERRING, in chalk. And under it, in another hand: *we hope*."), (22, 4, "It has burst, and something has gone in and out.")): P("crate", x, y, name="Fish boxes", desc=t)
    P("wh_nets", 18, 10, name="Nets", desc="They've caught two gulls, a chair, and a school atlas."); P("wh_hook", 23, 9, name="Hook"); m.container("crate_large", 25, 5, loot="sh_wreck", name="Under the tarpaulin", desc="It isn't fish. That'll have been the point."); m.container("w_crate_wood", 24, 11, loot="sh_box", name="Washed into the corner")
    P("bone_pile", 20, 6, name="Two of the crew", desc="They had got the hatch open a hand's breadth.", solid=False, odds=.5)
    m.actor("sh_lurker", 21, 8, id="sh_hold1", face=4, odds=.45); m.actor("sh_lurker", 23, 7, id="sh_hold2", face=4, odds=.22)
    # the wheelhouse
    P("wh_helm", 4, 14, name="The wheel", desc="Lashed, hard to port, with a good knot. Whoever did it came back once to check."); P("desk_terminal", 10, 13, name="Radio", desc="A handset hanging on its cord. Held to the ear: the sea, of course. What else."); m.prop("rg_ledger", 4, 16, **LOG)
    P("chair", 10, 14, solid=False, name="Chair")
    m.container("f_tool_cabinet", 9, 17, loot="sh_wreck", name="Flare locker", lock=35, desc="Six hooks. Six empty hooks. He did try, then.")
    for x, y in ((6, 6), (16, 7), (23, 7), (8, 15)): m.light(x, y, **DAY)
    P("w_lantern", 9, 9, name="Lantern", solid=False, light=OIL, odds=.5)
    m.validate(); m.save()


def tug():
    m = wreck("wreck_tug", 32, 22); P = m.prop
    room(m, 4, 4, 18, 11, "metal_grate"); room(m, 21, 4, 27, 9, "wood_planks"); room(m, 19, 6, 20, 7, "metal_plate"); room(m, 14, 12, 15, 13, "metal_grate"); room(m, 10, 14, 20, 18, "metal_plate"); room(m, 21, 16, 22, 17, "metal_grate")
    m.patches("swamp_mud", 4, 1.3, 2.4, rect=(4, 7, 14, 5), only=["metal_grate"]); enclose(m)
    m.exit(22, 16, 1, 2, "map:@OUT", name="Out on deck"); m.spawn("default", 20, 16); m.door(20, 6, "metal", name="Cabin", desc="CAPTAIN, on brass. Under it, on a beer mat: KNOCK, I MIGHT BE ASLEEP."); m.door(14, 12, "metal", name="Engine room", desc="EAR PROTECTION. It's quiet enough in there now.")
    # the engine, two thousand horses, all of them dead
    P("generator", 7, 6, name="Main engine", desc="Eight cylinders. One of them stands open, and the spanner's still on the nut, and he'd got it almost off."); P("generator", 10, 6, name="Main engine", desc="Eight cylinders. It would take a crane, two weeks and a miracle."); P("machine_press", 13, 4, name="Pump", desc="Primed once, by the look of it. She'd have needed it twice.")
    P("pipe_cluster", 4, 4, name="Pipes"); P("pipe_cluster", 16, 4, name="Pipes", desc="Painted every spring until the end. One can count the colours where they flake, like the rings in a tree."); P("valve_wheel", 4, 9, name="Sea cock", desc="Open. All the way. Nobody does that by mistake."); P("barrel", 17, 10, name="Oil"); P("barrel", 17, 11, name="Oil"); P("f_workbench", 4, 6, name="Bench", desc="Every tool has its outline painted on the board, and every outline is empty.")
    m.container("w_toolbox", 12, 9, loot="sh_wreck", name="Toolbox", desc="Property of the chief. HANDS OFF, and he'd drawn the hands."); m.container("crate_large", 18, 8, loot="sh_box", name="Spares")
    m.actor("sh_lurker", 8, 9, id="sh_hold1", face=0, odds=.5); m.actor("sh_lurker", 11, 10, id="sh_hold2", face=0, odds=.25)
    # his cabin
    P("bed", 24, 4, name="The captain's bunk", desc="Made. He'd have slept in the chair, they do, the last weeks."); P("desk", 21, 4, name="Desk"); m.prop("rg_ledger", 21, 8, **LOG); m.container("footlocker", 27, 8, loot="sh_wreck", name="The captain's chest", lock=40, desc="The lock's brass, and the key will be at the bottom of something.")
    P("chair", 22, 5, solid=False, name="The chair"); P("bone_pile", 22, 6, name="The captain", desc="In the chair, or what's left of the two of them.", solid=False, odds=.4)
    # the wheelhouse
    P("wh_helm", 16, 14, name="The wheel", desc="There's a worn place at ten and one at two, and in between a strip of varnish as good as new."); P("console_broken", 11, 14, name="Radar", desc="A green ring burnt into the glass, and near the middle of it a dot. It's burnt in as well. It must have been there for a long time."); m.container("f_tool_cabinet", 20, 14, loot="sh_pillbox", name="Gun locker", lock=45)
    for x, y in ((8, 8), (15, 8), (24, 6), (12, 16), (18, 16)): m.light(x, y, **DAY)
    P("w_lantern", 19, 18, name="Lantern", solid=False, light=OIL, odds=.5)
    m.validate(); m.save()


def light():
    m = Map("red_light_in", "Red Sand Light", 40, 34, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="settlement", amb="wind", ambient=[.34, .33, .31], dark=12, spawn_face=6,
            first_enter=["show_text('Red Sand Light', 'It smells of oil and brass polish, and it is warm. Somebody has swept. By the door stands a mat, and it says WIPE YOUR FEET in four languages, and the brush beside it has been used so often that there is hardly any brush left.\\n\\nFrom far up, through two floors, comes a voice, level and friendly, counting.')"])
    m.mat, m.mats = "brick", []; P = m.prop
    LAMP = dict(color="#ffd08a", r=7, e=1.0, flicker=.06, z=2.2, always=True)
    # round rooms: the store at the bottom, where the keepers lived, the lamp
    def ring(cx, cy, r, f):
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + r * .6: m.fill(x, y, 1, 1, f)
    ring(9, 23, 5, "cobble"); room(m, 8, 29, 9, 30, "cobble"); ring(9, 8, 5, "wood_planks"); ring(28, 12, 6, "metal_grate"); enclose(m)
    m.exit(8, 30, 2, 1, "map:s_red_sand_light:from_light", name="Out on the sand"); m.spawn("default", 8, 27)
    m.spawn("mid", 11, 10); m.spawn("low", 11, 24); m.spawn("top", 28, 16); m.spawn("down", 7, 10); m.apart = m.meta["apart"] = ["mid", "top"]
    P("stairs_up", 12, 22, name="Stairs up", to="map:red_light_in:mid"); P("stairs_down", 12, 7, name="Stairs down", to="map:red_light_in:low"); P("ladder_up", 5, 8, name="Ladder to the lamp", to="map:red_light_in:top"); P("hatch_open", 28, 17, name="Hatch", to="map:red_light_in:down", solid=False)
    # the store
    for x, y, t in ((5, 21, "Lamp oil. FIRST OF THE MONTH, somebody has chalked on it, and a tick."), (5, 22, "Lamp oil, and fresh. There are cart tracks at the door, and they go east, to the town."), (6, 20, "Lamp oil, from somebody who wants the lamp to burn.")): P("barrel", x, y, name="Oil drum", desc=t, id="sh_oil%d" % (x * 10 + y))
    P("notice_board", 8, 19, name="A slip of paper", id="sh_note", dialogue="sh_note", desc="Pinned to the board with a fish bone: a slip of paper, and the writing's been disguised."); P("f_workbench", 13, 24, name="Bench", desc="Wicks, laid out by length. He'll never use them up.")
    m.container("crate", 6, 26, loot="sh_small", name="Kitchen things", desc="No robot needs a potato masher. It's been oiled, though."); P("w_lantern", 9, 20, solid=False, name="Lantern", light=LAMP)
    # the keepers' room
    P("bed", 7, 4, name="The head keeper's bed", desc="H. Amsinck, retired 2073. The sheets are changed on Mondays."); P("bed", 9, 4, name="The second keeper's bed", desc="The sheets are changed on Mondays as well. He had only been here for a week."); P("f_table_drawer", 9, 8, name="Table", desc="Two cups, two plates. At six he lays it, and at seven he clears it again and says: *you've not eaten much.*")
    P("chair", 8, 8, solid=False, name="Chair"); P("chair", 10, 8, solid=False, name="Chair"); P("w_barrel_stove", 5, 6, name="Stove", desc="It's lit. For whom?", light=dict(color="#ff9a50", r=5, e=.9, flicker=.2, z=1.0, always=True)); P("radio_set", 13, 9, name="Radio", desc="The weather for the coast, on a loop, from the 9th of October 2073. Wind light. Visibility good.")
    m.container("f_wardrobe", 7, 12, loot="sh_hut", name="Two uniforms", desc="Brushed. The moths have kept to the lining, out of respect."); P("w_lantern", 11, 12, solid=False, name="Lantern", light=LAMP)
    # the lamp
    P("wh_lamp", 28, 12, name="The lamp", id="sh_lens", desc="A beehive of glass as tall as you are, every prism polished, and in the middle of it a flame that one could cover with a hat. Twenty-one sea miles.", light=dict(color="#fff0c0", r=13, e=1.7, flicker=.02, z=2.4, always=True, **{"if": "quest('sh_ships') != 110"}))
    P("desk", 24, 8, name="The watch desk", desc="A pencil, sharpened at both ends. He won't be the one who runs out."); m.prop("rg_ledger", 30, 9, name="The book", id="sh_book", solid=False, text="SHIPS PASSED TONIGHT\n\n1 January 2197: 0\n31 December: 0\n30 December: 0\n29 December: 0. Visibility good. I may have blinked.\n28 December: 0\n\n(It goes on like that for forty-five thousand nights. On six of them there's a 1, and after each of the ones, in very small writing: *aground. I don't understand it. The lamp was lit.*)")
    P("chair", 24, 9, solid=False, name="Chair"); P("chair", 32, 14, solid=False, name="Chair")
    P("desk_terminal", 32, 13, name="Chart desk", id="sh_chart", desc="Chart 89, corrected to October 2073. The Red Sand lies two miles north of the light, and the channel leads in close to it, deep and clean, white all the way.\n\nThat's where you walked across."); m.light(24, 14, color="#cfd8dc", r=5, e=.4, z=3, always=True)
    m.actor("sh_lt3", 27, 15, id="sh_lt3", face=2)
    m.validate(); m.save()


def blackwater():
    m = Map("blackwater_in", "The Blackwater", 86, 46, floor="", outdoor=False, cutaway="all", region="amber_railway", weather=["clear"], music="settlement", amb="hull", ambient=[.36, .37, .36], dark=8, spawn_face=6,
            first_enter=["show_text('Man overboard', 'Hands take hold of you, a great many of them. A blanket. Something hot, in a tin cup. *Breathe,* says somebody, *you are aboard, you are safe, don\\'t try to talk,* and somebody else says: *his boots are dry,* and is hushed.\\n\\nThen the circle opens, and you see where you are. There is a corridor with a rail along both sides of it, polished by hands. The lamps are swinging, slowly, all together, left and right. You look at them for quite a while before you notice the string.')"])
    m.mat, m.mats = "bunker", []; P = m.prop; S = "metal_plate"; G = "metal_grate"
    HALL = dict(color="#ffe2b0", r=8, e=1.0, flicker=.03, z=3.2, always=True); GROW = dict(color="#e6c8ff", r=7, e=1.1, flicker=.01, z=3.0, always=True)
    room(m, 6, 23, 79, 26, S); m.patches(G, 9, 1.2, 2.2, rect=(6, 23, 74, 4), only=[S])                                     # the long corridor
    room(m, 6, 7, 26, 20, "wood_planks"); room(m, 15, 21, 16, 22, S)                                                       # the mess
    room(m, 29, 11, 40, 20, "wood_planks"); room(m, 34, 21, 35, 22, S)                                                     # the school
    for i in range(4): x = 43 + 5 * i; room(m, x, 15, x + 3, 20, "wood_planks"); room(m, x + 1, 21, x + 1, 22, S)           # cabins
    room(m, 65, 8, 79, 20, S); room(m, 71, 21, 72, 22, S); room(m, 67, 15, 77, 19, "carpet_red")                           # the bridge
    room(m, 6, 29, 31, 41, S); room(m, 18, 27, 19, 28, G)                                                                  # tank three
    room(m, 35, 30, 45, 36, G); room(m, 39, 27, 40, 29, G); room(m, 39, 37, 40, 39, G)                                     # where the shipwrecked are brought in
    room(m, 49, 30, 64, 41, G); room(m, 56, 27, 57, 29, G)                                                                 # the engine room
    room(m, 68, 30, 79, 37, S); room(m, 73, 27, 74, 29, G); enclose(m)                                                     # the loading port
    m.exit(39, 39, 2, 1, "map:s_blackwater:from_ship", name="The hatch"); m.spawn("default", 39, 35); m.spawn("port", 74, 34)
    D = lambda x, y, n, t="", **kw: m.door(x, y, "metal", name=n, **(dict(desc=t, **kw) if t else kw))
    D(15, 22, "Mess"); D(34, 22, "School"); D(71, 22, "Bridge", "BRIDGE. KNOCK. And lower down, in crayon: *pleas*."); D(18, 27, "Tank three"); D(56, 27, "Engine room", "MIND YOUR EARS."); D(73, 27, "Loading port", "NO ENTRY. Not locked. It's never been necessary.")
    N = ["Farr", "Low", "Reet", "Hale and the girls"]
    for i in range(4): D(44 + 5 * i, 22, "Cabin %d" % (i + 1), N[i].upper() + ", on a strip of brass." if i < 3 else "HALE, on a strip of brass, and two paper flowers.")
    # the mess: forty-one places
    for r in range(3):
        for c in range(4):
            x, y = 9 + 4 * c, 10 + 3 * r; P("table", x, y, name="Table", desc=["A rim round the edge, against the sea. In forty years nothing has slid.", "The plates stand in racks. She might roll.", "Somebody has carved a fish. Somebody has given it feet.", "Forty-one places. One of them has been laid for the pilot, since 2073."][(r * 3 + c) % 4])
            P("chair", x, y + 1, solid=False, name="Chair", desc="Screwed to the deck."); P("chair", x + 1, y - 1, solid=False, name="Chair", desc="Screwed to the deck.")
    for x in (9, 11, 13): P("counter", x, 7, name="Galley", desc={9: "Potatoes, mushrooms, and on Fridays the other kind of mushrooms.", 11: "FISH DAY: when there is fish.", 13: "A bell. It's rung for meals and for icebergs."}[x])
    P("stove", 7, 7, name="Galley stove", light=dict(color="#ff9a50", r=4, e=.8, flicker=.2, z=1.0, always=True)); P("f_dresser_kitchen", 16, 7, name="Dresser"); P("w_fridge", 17, 7, name="Cold store"); P("notice_board", 21, 7, name="Ship's board", id="bw_board", desc="NOON POSITION: 41 N, 38 W. SEA: CALM. NINE DAYS TO PORT.\n\nThe nine's on a little tin plate of its own, on a hook. There aren't any other plates.")
    P("wall_clock_post", 25, 8, name="Ship's clock", desc="Bells every half hour. Ship's time. It's eleven hours and ten minutes wrong, and everybody is very punctual.")
    # the school
    P("notice_board", 31, 11, name="The chart", id="bw_chart", desc="The North Atlantic, and on it a pencil line, day by day, noon by noon, out and round and back again. It has been round so often that there's a groove, and in the groove there's a hole. Through the hole one can see the wall.")
    P("notice_board", 35, 11, name="Drawings", id="bw_drawings", desc="MY SHIP. MY SHIP. MY SHIP. And one, in the corner, by Wren, seven: LAND. It's green, it has legs, and it's smiling.")
    for r in range(2):
        for c in range(3): P("desk", 30 + 3 * c, 15 + 2 * r, name="Desk", desc="Knots, tied to the leg: bowline, sheet bend, and one that's nobody's.")
        for c in range(3): P("chair", 30 + 3 * c, 16 + 2 * r, solid=False, name="Chair", desc="Small, and screwed down.")
    P("shelf", 29, 12, name="Books", desc="Eleven of them. The last page of each has been copied out again by hand, several times."); P("specimen_tank", 39, 12, name="A tank", desc="A plaice. She's called Europa, and she's the only one on board who knows.")
    # the cabins
    for i in range(4): x = 43 + 5 * i; P("bunk", x, 15, name="Bunk", desc="With a strap, in case of heavy weather."); P("f_locker_green" if i % 2 else "footlocker", x + 3, 15, name="Locker"); P("w_lantern", x + 3, 18, solid=False, name="Lamp", light=dict(HALL, r=4, e=.8))
    P("sink", 43, 20, name="Basin"); P("bunk", 58, 18, name="Two small bunks", desc="One on top of the other. There's a rail on the top one and a tail of a toy whale on the bottom one.")
    m.container("footlocker", 51, 20, items=[["coin", [6, 14]], ["canned_fish", 2]], name="Berta Low's box", desc="FOR PORT, it says on the lid.", use=["karma_add(-1)", say("She's been saving it up, for port.", "dim")])
    # the bridge: the windows have been painted from the inside
    for x in (67, 70, 73, 76): P("console", x, 8, name="Bridge console", desc="All the needles stand where they should. Two of them have been drawn on.")
    P("wh_helm", 71, 11, name="The wheel", id="bw_helm", desc="It turns, quite easily, all the way round. It isn't connected to anything. Somebody stands at it, day and night, in watches of four hours."); P("desk", 76, 13, name="Chart table"); P("wall_clock_post", 79, 12, name="Chronometer")
    P("notice_board", 66, 11, name="A window", id="bw_window", desc="The sea, by evening: grey-green, with a bit of light on it. It's been painted on the inside of the glass, and it's been done well, by three hands, one after another. In the corner sits a gull. It's been sitting there for ninety years."); P("desk_terminal", 78, 17, name="Speaking tube", desc="Engine room. *Half ahead.* *Half ahead it is.* Every morning at six.")
    P("chair", 76, 14, solid=False, name="Chair"); P("chair", 78, 18, solid=False, name="Chair")
    P("bed", 65, 18, name="The captain's couch", desc="She doesn't sleep in her cabin. It's the one with the thin wall: one can hear the birds.")
    # tank three: what they live on
    for x, y in ((8, 31), (13, 31), (22, 31), (27, 31), (8, 36), (13, 36), (22, 36)): P("gw_bed_a_x" if (x + y) % 2 else "gw_bed_b_x", x, y, name="Beds", desc="Potatoes, in what used to be crude oil. They taste of it a bit. They taste of nothing else on land."); m.light(x + 1, y + 1, **GROW)
    P("water_puddle", 28, 37, name="A seam", id="bw_crack", dialogue="bw_crack", solid=False, desc="Salt water, down the plates, in a thin bright line. Twice a day, for about four hours."); P("water_tank", 6, 39, name="Fresh water"); P("water_tank", 9, 39, name="Fresh water", desc="Somebody has chalked a mark for every week. They've been getting closer together.")
    P("mushroom_glow", 17, 40, name="Mushrooms"); P("mushroom_glow", 20, 41, name="Mushrooms"); P("crate", 30, 29, name="Seed potatoes"); P("handcart_sacks", 15, 39, name="Earth", desc="It was brought aboard as ballast, in 2070. It's the most valuable thing they've got.")
    # where you came in
    P("bench", 36, 30, name="Bench", lint=False); P("medical_cabinet", 43, 30, name="For the shipwrecked", desc="Blankets, brandy, a list: 2081, 2104, 2139, 2166. *All delirious. All said the same thing.*"); P("bed_hospital", 43, 34, name="Cot"); P("f_lockers_red", 35, 33, name="Life jackets", desc="Forty-one, and one spare."); m.light(40, 33, **HALL)
    # the engine room, and the Noise
    P("generator", 51, 31, name="Main engine", desc="Cold for a hundred and twenty-three years. It's been greased every one of them."); P("generator", 54, 31, name="Main engine"); P("generator", 60, 31, name="Dynamo", desc="This one runs. It runs on the gas out of tank five, and on Juno Reet.", light=dict(color="#ffb060", r=4, e=.6, flicker=.15, z=1, always=True))
    P("machine_press", 52, 36, name="The Noise", id="bw_noise", dialogue="bw_noise", desc="An electric motor, bolted to the keel, with a flywheel as big as a table, and on one side of the flywheel somebody has welded an anvil. It goes round. The whole ship goes *dumm*, and *dumm*, and *dumm*.")
    P("pipe_cluster", 49, 30, name="Pipes"); P("pipe_cluster", 62, 30, name="Pipes"); P("water_tank", 62, 35, name="Ballast tank"); P("barrel", 49, 38, name="Oil"); P("barrel", 49, 39, name="Oil", desc="The last one but two."); P("pipe_cluster", 49, 41, name="Pipes"); P("machine_press", 55, 40, name="Lathe", desc="She makes every bolt herself. There's no more iron aboard than there was in 2073; there's only less ship."); P("crate", 59, 41, name="Bolts"); P("w_toolbox", 58, 38, name="Juno's tools", desc="Each one wrapped in a rag of its own."); P("f_lockers_red", 64, 40, name="Ear defenders", desc="Nobody wears them. Nobody hears it any more."); P("f_workbench", 64, 33, name="Bench"); P("valve_wheel", 49, 35, name="Ballast", desc="HEEL 2 DEG. TO STARBOARD AT SIX, TO PORT AT TEN. Somebody lets water run from one side to the other, so that she rolls.")
    P("hatch_open", 62, 39, name="The bilge", id="bw_bilge", dialogue="bw_bilge", solid=False, desc="A pump, a ladder, a lamp. And something on the bottom rung that glitters."); m.light(57, 35, color="#ffcf90", r=9, e=.9, flicker=.05, z=3.4, always=True); m.light(51, 39, color="#ff9860", r=5, e=.6, flicker=.1, z=2, always=True)
    # the loading port
    SHUT = "quest('bw_nine') != 100 and quest('bw_nine') != 120"; OPENED = "quest('bw_nine') == 100 or quest('bw_nine') == 120"
    P("blast_door_big_closed", 73, 37, name="Loading port", id="bw_port", dialogue="bw_port", desc="Three metres of steel, and a weld all the way round, as wide as a thumb. It's the best weld on the ship. Whoever did it took all night, and wept on it: one can see the places.", **{"if": SHUT})
    P("blast_door_big_open", 73, 37, name="Loading port", id="bw_port_open", solid=False, to="map:s_blackwater:from_port", desc="Daylight. It comes in as far as the third rivet, and there's always somebody sitting in it.", light=dict(color="#dfe9ee", r=9, e=1.3, flicker=0, z=2.5, always=True), **{"if": OPENED})
    P("crate_large", 69, 31, name="For port", desc="Presents. They've been wrapped, and wrapped again, and handed down."); P("crate_large", 70, 31, name="For port"); P("crate", 78, 31, name="For port", desc="A doll, for a girl who'd be a hundred and thirty."); m.light(72, 33, color="#ffe2b0", r=6, e=.6, flicker=.03, z=3, always=True)
    for x in (10, 20, 30, 40, 50, 60, 70, 78): m.light(x, 24, **HALL)
    for x, y in ((11, 11), (21, 11), (16, 17), (34, 15), (72, 12), (72, 17), (67, 17)): m.light(x, y, **HALL)
    A = lambda t, x, y, f=2, id=None, **kw: m.actor(t, x, y, id=id or t, face=f, **kw)
    HERE = "quest('bw_nine') != 100"                     # afterwards half of them sit outside on the sand
    A("bw_edda", 73, 13, 2); A("bw_farr", 66, 14, 0); A("bw_juno", 55, 37, 2); A("bw_hale", 35, 13, 2); A("bw_berta", 11, 9, 2)
    A("bw_wren", 33, 18, 6, **{"if": HERE}); A("bw_kit", 36, 18, 6, **{"if": HERE}); A("bw_folk1", 72, 12, 6); A("bw_folk2", 11, 34, 2, wander=3); A("bw_folk3", 20, 34, 2, wander=3); A("bw_folk4", 25, 24, 0, wander=6); A("bw_folk5", 60, 25, 4, wander=6, **{"if": HERE}); A("bw_folk6", 19, 17, 4, **{"if": HERE}); A("bw_pell", 77, 25, 0)
    maplib.daily(m.id, {"bw_farr": [[5.5, "stand", 53, 38, 6], [6.5, "post"], [13, "seat", 14, 9], [14, "post"], [22, "sleep", 43, 15]], "bw_juno": [[6.5, "post"], [12.5, "seat", 9, 11], [13.5, "stand", 27, 35, 2], [16, "post"], [23, "sleep", 53, 15]], "bw_hale": [[7.5, "post"], [13, "seat", 17, 11], [14, "post"], [18.5, "seat", 21, 14], [22, "sleep", 58, 15]],
                        "bw_berta": [[5, "post"], [21, "seat", 10, 9], [22.5, "sleep", 48, 15]], "bw_folk2": [[6.5, "post"], [12.3, "seat", 13, 11], [13.3, "post"], [18.3, "seat", 13, 14], [20, "stroll", 25, 24, 6]], "bw_folk3": [[6.8, "post"], [12.4, "seat", 17, 14], [13.4, "post"], [18.4, "seat", 9, 14], [20, "stroll", 45, 24, 6]],
                        "bw_folk4": [[7, "post"], [12.2, "seat", 9, 17], [13.2, "post"], [19, "seat", 13, 17]], "bw_folk6": [[8, "stroll", 20, 24, 5], [12, "seat", 21, 17], [15, "stroll", 64, 24, 5], [18, "seat", 21, 11]], "bw_wren": [[7.5, "post"], [13, "seat", 18, 12], [14, "stroll", 30, 25, 4], [20, "sleep", 58, 18]], "bw_kit": [[7.5, "post"], [13, "seat", 14, 12], [14, "stroll", 38, 25, 4], [20, "post"]]})
    m.validate(); m.save()


if __name__ == "__main__":
    for f in (sloop, trawler, tug, light, blackwater): f()
