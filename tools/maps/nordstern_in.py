"""Platform Nordstern, inside: the machine deck in the box, the pontoons under the sand, and the quarters of the crew.
Run: ~/tools/venv/bin/python tools/maps/nordstern_in.py [machine|legs|quarters]      -> data/maps/nordstern_machine.json, nordstern_legs.json, nordstern_quarters.json
The machine deck (80 x 64, the middle of the rig at (40, 32)): corridors y 20-21 and 42-43, x 28-29 and 49-50, nine blocks between them
  chain locker | generators | leg three    (y 5-18)      control, lockers, sick bay, laundry | moon pool | pumps (y 23-40)      muster hall with leg one | workshop | drill store, leg four (y 45-58)
The pontoons (96 x 60): leg two (14, 14) - tube - leg three (70, 14); leg one (14, 44) - tube - leg four (70, 44); a tube across at x 38-41. They slope, and the sea is in them: scripts/world/ext/tide.gd.
The quarters (74 x 60): ground floor x 4-17, first floor x 26-39, second floor x 48-61, y 4-33 each; the bridge on the roof x 26-36, y 42-51."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from maps.e2 import room, enclose
maplib.FLOORS += [f for f in ("sand_wet", "swamp_mud", "moss") if f not in maplib.FLOORS]
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
BULB = dict(color="#ffc070", r=7.5, e=1.15, flicker=.05, z=2.4, always=True); RED = dict(color="#ff6a4a", r=5, e=.8, flicker=.02, z=2.2, always=True); GREEN = dict(color="#8cffb0", r=6, e=.9, flicker=.03, z=1.6, always=True); DIM = dict(color="#d89a50", r=5.5, e=.8, flicker=.35, z=2.4, always=True); OIL = dict(color="#ffb668", r=6, e=1.0, flicker=.12, z=1.4, always=True)
NEST = "not flag('ns_burnt') and not flag('ns_gone') and not flag('ns_cleared')"
UNITS = ["only(has_item('ns_tags11') or flag('ns_eleven_done'), \"set_hostile('ns_units', false)\", \"set_hostile('ns_units', true)\")"]      # the watch units ask for a tag; whoever carries the brass ones is staff
AWAY = "(hour() == 6 or hour() == 15 or hour() == 0) and num('ns_watch') == 0 and not (flag('ns_clock') or flag('ns_burnt') or flag('ns_gone') or flag('ns_dark') or flag('ns_cleared'))"      # she is out at the valve
def doors(m, L):
    for x, y, f, kw in L: m.fl[y][x] = f; m.door(x, y, kw.pop("type", "metal"), **kw)

def machine():
    m = Map("nordstern_machine", "The machine deck", 80, 64, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="dungeon_bunker", amb="wind", ambient=[.27, .285, .30], dark=18, spawn_face=6, lean=3.5,
            first_enter=["show_text('Uphill, indoors', 'The ladder ends in a hatch, and the hatch in a hall, and the floor of the hall goes uphill.\\n\\nNot by much. By as much as makes a dropped screw roll away from you and go on rolling, round a corner, until you can no longer hear it. Everything here that was not bolted down has done that once. It is all lying along the other wall.\\n\\nSomewhere behind two doors a machine is running, slowly, like a person who has been told to keep calm.')"])
    m.mat, m.mats = "bunker", [(4, 4, 27, 19, "scrap"), (51, 4, 75, 19, "scrap")]; P = m.prop; C = m.container; A = m.actor
    S, G, T, K = "metal_plate", "metal_grate", "tiles_dark", "concrete"
    for a in ((5, 20, 74, 21), (5, 42, 74, 43), (28, 5, 29, 58), (49, 5, 50, 58)): room(m, *a, G)
    for a, f in (((5, 5, 18, 18), S), ((21, 5, 26, 10), "tiles_clinic"), ((21, 12, 26, 18), S), ((31, 5, 47, 18), S), ((52, 5, 59, 18), K), ((61, 5, 74, 18), S), ((5, 23, 17, 31), T), ((5, 33, 17, 40), "tiles_clinic"), ((19, 23, 26, 31), "tiles_clinic"), ((19, 33, 26, 40), "tiles_clinic"),
                 ((31, 23, 47, 40), S), ((52, 23, 74, 40), S), ((5, 45, 26, 58), S), ((31, 45, 47, 58), K), ((52, 45, 58, 58), S), ((61, 45, 72, 53), S)): room(m, *a, f)
    m.fill(35, 27, 9, 10, ""); m.patches(G, 12, .8, 1.8, rect=(31, 23, 44, 18), only=[S]); m.patches("concrete_cracked", 8, .8, 1.8, rect=(31, 45, 28, 14), only=[K])
    doors(m, [(12, 19, S, dict(name="Chain locker")), (24, 19, S, dict(name="Stair A")), (23, 11, S, dict(name="Cold store")), (39, 19, S, dict(name="Generators")), (30, 12, S, {}), (48, 12, S, {}), (55, 19, S, dict(name="Mud laboratory")), (60, 12, S, dict(name="Leg three", id="ns_door3", lock=50, key="ns_key3")),
              (11, 22, S, dict(name="Ballast control")), (11, 41, S, dict(name="Changing room")), (27, 27, S, dict(name="Sick bay")), (27, 36, S, dict(name="Laundry")), (30, 31, S, dict(name="Moon pool")), (48, 31, S, dict(name="Moon pool")), (39, 22, S, dict(name="Moon pool")), (51, 31, S, dict(name="Pumps")), (63, 22, S, {}), (63, 41, S, {}),
              (27, 51, S, {}), (15, 44, S, dict(name="Muster hall")), (30, 51, S, dict(name="Workshop")), (39, 44, S, {}), (48, 51, S, {}), (51, 51, S, dict(name="Drill store")), (66, 44, S, dict(name="Leg four"))])
    enclose(m)
    for x in range(35, 44):
        for y in range(27, 37): m.wl[y][x] = ""
    for x in range(35, 44):
        for y in range(27, 37): m.block(x, y, 1, 1, 2)
    m.spawn("default", 14, 56); m.spawn("leg1", 14, 56); m.spawn("leg1in", 14, 50); m.spawn("stair_a", 24, 16); m.spawn("stair_b", 44, 47); m.spawn("leg3", 65, 15)
    m.meta["rig"] = {"below": {"map": "platform_nordstern", "at": [146, 78], "here": [40, 32], "drop": 14, "hole": [35, 27, 9, 10]}}
    m.meta["voices"] = [{"id": "gen", "amb": "turbines", "x": 39, "y": 11, "db": -20, "fall": .9, "reach": 26, "if": "not flag('ns_dark')"}]
    def bulb(x, y, L=BULB): m.light(x, y, **L)
    for x, L in ((8, BULB), (18, DIM), (34, BULB), (44, BULB), (55, DIM), (66, RED)): bulb(x, 20, L)
    for x, L in ((9, BULB), (20, BULB), (35, BULB), (45, DIM), (56, DIM), (70, RED)): bulb(x, 42, L)
    for y, x, L in ((8, 28, DIM), (30, 28, BULB), (55, 28, BULB), (9, 49, DIM), (29, 49, DIM), (54, 49, BULB)): bulb(x, y, L)
    # the pipes: along the whole back wall of every passage, over the doors, on brackets
    def pipe(d, x, y): P("np_run_c_%s" % d, x, y, name="Pipes", solid=False, lint=False, hang="n" if d == "x" else "w", desc="They've been numbered by three different people, who didn't know each other.")
    for y in (20, 42):
        for x in (5, 9, 13, 17, 21, 24, 30, 34, 38, 42, 45, 51, 55, 59, 63, 67, 71): pipe("x", x, y)
    for x in (28, 49):
        for y in (5, 9, 13, 16, 22, 26, 30, 34, 38, 44, 48, 52, 55): pipe("y", x, y)
    # ---- the watch units: one in each of the long passages, up and down for sixteen years
    A("ns_unit", 40, 42, id="ns_unit0", face=4); A("ns_unit", 52, 20, id="ns_unit1", face=0); m.meta["on_enter"] = UNITS
    maplib.daily("nordstern_machine", {"ns_unit0": [[0, "guard", [[24, 42], [72, 43]]]], "ns_unit1": [[0, "guard", [[8, 20], [72, 21]]]]})
    # ---- muster hall: the head of leg one, and the board
    P("hatch_open", 13, 56, id="ns_ladder", name="The good ladder", desc="Down the outside of leg one, in its cage. The rungs are bright in the middle.", to="map:platform_nordstern:stage", **{"if": "sea() < .6"}); P("hatch_open", 13, 56, id="ns_ladder_wet", name="The good ladder", dialogue="ns_boat", desc="Down the outside of leg one. Fourteen metres below you the sea is going about its business.", **{"if": "sea() >= .6"})
    P("ladder_down", 13, 50, id="ns_leg1in", name="Down inside leg one", to="map:nordstern_legs:leg1", desc="There's a draught coming up, cold, and it smells of low water. NO SMOKING BELOW THIS POINT. Somebody has added: NO ANYTHING."); P("dr_bell_x", 10, 57, id="ns_bell", name="The boat bell", dialogue="ns_boat", desc="Brass. It has been polished, lately, and by somebody with time.")
    # west half: the two ladders and what one takes along; east half: benches in rows, and everybody looks at the board
    for x in (5, 6, 7): C("f_locker_green", x, 45, loot="ns_gear", name="Foul-weather gear") if x == 6 else P("f_locker_green", x, 45, name="Foul-weather gear", desc="Oilskins, size large. They'd all have been size large.")
    for x in range(8, 13): P("f_lockers_red", x, 45, 1, name="Lifejackets", desc="Forty-seven hooks, and eleven jackets on them.")
    P("fuse_box", 17, 45, name="Fuse box", desc="Labels in three handwritings. The newest says: LEAVE THIS ONE. I MEAN IT. R.B.")
    P("np_tags_x", 20, 45, id="ns_tags", name="The board", dialogue="ns_tags", desc="ON BOARD. Forty-seven hooks, a brass tag for each man: he takes it off when he goes to the boats."); P("wall_clock_post", 24, 45, name="Clock", desc="Ten past two.")
    for y in (48, 50, 52, 54):
        for x in (17, 19, 22, 24): P("bench", x, y, name="Bench", view=True, desc="Here they sat in rows with their jackets on, and somebody read names.")
    P("crate", 5, 57, name="Letters, outgoing", desc="A crate with a slot cut in the lid. It's empty. She takes her post down to the landing herself."); P("w_lantern_t", 5, 57, solid=False, lift=.75, light=dict(OIL), name="Ruta's lamp", desc="It's filled, and the glass is clean.", lint=False)
    for y in (53, 54, 55): P("crate", 5, y, name="Boat stores", desc="BISCUITS, SHIP'S. 47 MEN, 3 DAYS. The seal is unbroken, which tells you something about the biscuits." if y != 54 else "WATER IN TINS. She has written on it: for guests.")
    bulb(13, 53); bulb(21, 50, DIM)
    # ---- workshop, with stair B
    # benches along the back walls, the winch on the floor in front of them, the stores at the other end by the stair
    P("stairs_up", 46, 45, id="ns_stair_b", name="Stair B", to="map:nordstern_top:stair_b", desc="Up to the open deck, between the crane and the edge.")
    for i, y in enumerate((46, 48)): P("w_workbench", 31, y, name="Workbench", **({"station": "workbench"} if not i else {}), desc=("Vices, files, a lathe under a cloth. She keeps the cloth on it so that it doesn't see what has become of the place.", "On it in a row: eleven valve spindles, each a little less worn than the one before. The last one is new, and made by hand.")[i])
    m.seats((32, 47), name="Stool"); C("f_tool_cabinet", 33, 45, loot="ns_tools2", name="Tool cabinet", desc="Everything hangs on its painted shadow. One shadow is empty: 32.", id="ns_toolcab"); P("f_tool_cabinet", 34, 45, name="Tool cabinet", desc="Files, by length, and then by temper."); C("w_toolbox", 32, 49, loot="ns_tools2", name="Toolbox")
    P("w_workbench_r", 36, 45, name="Workbench", desc="Packing for glands, cut to size, and threaded on a wire by size."); P("machine_press", 39, 45, name="Press"); P("machine_press", 41, 45, name="Press", desc="This one bends. That one straightens. They've stood side by side for thirty years."); P("generator", 43, 45, name="A compressor", desc="It gives one sigh when you lean on it, and then no more.")
    P("np_winch_x", 36, 50, name="A winch in pieces", desc="Somebody took it apart in '81 to clean it. The rag is still in it."); P("w_toolbox", 41, 52, name="Toolbox", desc="Open, and everything in it in its place, but for one spanner. That lies on the winch.")
    for x in (44, 45, 46, 47): P("barrel", x, 58, name="Oil")
    for x in (40, 42): P("crate_large", x, 57, name="Spare parts")
    for x in (31, 32, 33): P("scrap_pile", x, 58, name="Offcuts") if x == 31 else None
    P("water_puddle", 38, 54)
    bulb(34, 47); bulb(43, 52)
    # ---- drill store, leg four
    for x in range(52, 59): P("shelf", x, 45, name="Drill bits", desc="Each one as big as a head, with three sets of teeth. They've been greased and wrapped, and none of them will ever bite anything again.")
    for y in (47, 48, 49): P("shelf", 52, y, 1, name="Drill bits", desc="The small ones. Small is a manner of speaking.")
    C("crate", 52, 57, loot="ns_gear", name="Crate"); P("crate", 52, 58, name="Crate"); C("crate_large", 54, 57, loot="ns_gear", name="Crate"); bulb(55, 50, DIM); A("ns_lurker", 56, 54, id="ns_m4", wander=2, **{"if": NEST})
    # leg four: a small room with a lid in it, and the pipes that end there
    P("hatch_closed", 67, 49, name="Leg four", desc="Welded. Across it in chalk: SOUND. That was in '81, and it still is."); P("water_tank", 62, 46, name="Ballast header"); P("pipe_cluster", 69, 45, name="Manifold", desc="SEA SUCTION IV. Everything that ever went into leg four went through here, and it's all still there."); P("valve_wheel", 68, 45, name="A valve", desc="Shut, and so stiff that it might as well be a picture of one."); P("fuse_box", 64, 45, name="Alarm panel", desc="LEG IV: WATER. LEG IV: GAS. LEG IV: DOOR. Three lamps, and all three are out, and that's how it should be.")
    C("footlocker", 72, 46, 1, loot="ns_gear", name="A chest by the wall", lock=40); [P("barrel", x, 53, name="Grease") for x in (70, 71, 72)]
    bulb(67, 50, RED)
    # ---- pumps
    for i, y in enumerate((26, 31, 36)): P("np_pump_x", 58, y, name="Mud pump %s" % ("one", "two", "three")[i], desc=("It took four men to start it and eleven to stop it.", "On the casing somebody has written the names of his children, in the order of their births, with a gap.", "The bearing has gone. One can hear that it has gone by how quiet it is.")[i])
    P("pipe_cluster", 53, 23, name="Manifold"); P("pipe_cluster", 55, 23, name="Manifold", desc="From here to the three pumps, and from the three pumps to the drill string, and from there straight down."); P("valve_wheel", 58, 23, name="A valve", desc="MUD RETURN."); P("transformer", 67, 23, name="Transformer"); P("fuse_box", 69, 23, name="Breakers", desc="All down, but one."); P("fuse_box", 70, 23, name="Breakers"); C("w_toolbox", 66, 23, loot="ns_tools2", name="Toolbox")
    for y in (25, 28, 31): P("water_tank", 73, y, name="Mud tank", desc="They mixed it here: water, clay, and things in sacks with a skull on them. It went down the pipe grey, and came up with the news.")
    for x, y in ((74, 37), (74, 38), (74, 39), (74, 40), (73, 39), (73, 40), (72, 40)): P("barrel", x, y, name="Additive", desc="BARITE. IT IS HEAVY. BEND YOUR KNEES.")
    P("water_puddle", 66, 33); P("water_puddle", 69, 29); P("bone_pile", 71, 34, name="Bones", desc="Gulls, mostly. They were brought here to be eaten in peace.")
    bulb(56, 29, DIM); bulb(68, 37, RED); A("ns_lurker", 68, 33, id="ns_m1", wander=2, **{"if": NEST}); A("ns_lurker", 71, 27, id="ns_m2", wander=2, **{"if": NEST})
    # ---- moon pool: a hole in the middle of everything
    for x in (35, 39): P("np_rail_x", x, 26, name="Railing", desc="One can lean on it. One doesn't."); P("np_rail_%sx" % ("b_" if x == 35 else ""), x, 37, name="Railing", desc="Something heavy went through here, or something light, in a hurry.")
    for y in (27, 31): P("np_rail_y", 34, y, name="Railing"); P("np_rail_y", 44, y, name="Railing")
    P("valve_wheel", 32, 23, name="A valve", desc="DIVERTER. Nobody has diverted anything here for a long time."); P("lever_panel", 44, 23, name="The driller's levers", desc="Raise. Lower. Stop. STOP has been pressed so hard that it stayed down."); P("desk_terminal", 46, 23, id="ns_drill", name="Drill log", desc="The screen still glows. DEPTH 3,118 M. Then a line of dashes, and the time: 02:10.", text="DEPTH 3,118 M. STRING WEIGHT NORMAL. RETURNS NORMAL.\n\n02:04. RIG MOVING.\n02:07. STRING PARTED AT 20 M. WELL IS FLOWING TO FLARE.\n02:10. THE CAPTAIN HAS ORDERED\n\nThat's the last line. The well has been flowing to the flare ever since, sixteen years of it. Nobody has told it that it may stop."); m.seats((46, 24), name="Stool")
    for x, y in ((31, 40), (32, 40), (33, 40), (31, 39)): P("crate", x, y, name="Thread protectors", desc="Caps for the ends of drill pipe, a hundred to the crate. They're yellow, and somebody has kept seedlings in some of them.")
    for x in (34, 35, 36): P("barrel", x, 40, name="Pipe dope", desc="Grease with copper in it. It doesn't come off. It has never come off anybody.")
    bulb(33, 25, BULB); bulb(46, 38, DIM); A("ns_lurker", 45, 36, id="ns_m3", wander=2, **{"if": NEST})
    # ---- generators
    # three diesels side by side with their boards to the aisle, a grating over the cables in front of them; the engineer's corner by the door
    m.fill(31, 16, 17, 1, G)
    for i, x in enumerate((35, 39, 43)):
        P("np_gen_%s_x" % "aab"[i], x, 9, name="Generator %s" % ("one", "two", "three")[i], desc=("Cold.", "It runs on what comes up from below. It has been oiled this morning, and talked to.", "Cold. Parts of it are in number two.")[i])
    m.light(40, 12, color="#ffb060", r=4, e=.6, flicker=.25, z=.8, always=True)
    for x, t in ((35, "ONE. Down."), (36, "TWO. Up."), (39, "FLARE PILOT. QUARTERS. BRIDGE. All the others are off, and have a strip of plaster over them."), (40, "THREE. Down. Somebody has hung a little wreath on it, made of cable."), (43, "CRANE. Down.")): P("fuse_box", x, 5, name="Switchboard", desc=t)
    P("transformer", 37, 5, name="Transformer"); P("transformer", 41, 5, name="Transformer")
    P("water_tank", 46, 5, name="Day tank", desc="Diesel, for starting. It's a third full. She dips it on the first of the month.")
    P("desk", 31, 5, name="Engineer's desk", desc="The running hours, every day since the spring of '88, in the same hand. Before that there are seven years of nothing."); m.seats((31, 6)); C("f_locker_green", 33, 5, loot="ns_gear", name="Engineer's locker", desc="A boiler suit, size small, patched at the knees and the elbows, and then at the patches."); [P("barrel", 31, y, name="Lubricating oil") for y in (8, 9, 10)]; P("w_toolbox", 32, 10, name="Oil cans", desc="Three, and a funnel, and a rag folded in four.")
    bulb(33, 14); bulb(45, 15, DIM); bulb(40, 7, BULB)
    # ---- leg three: the anteroom with a chair in it, and the hatch
    # the mud laboratory: the cores in drawers along the back walls, one long bench in the middle
    for y in (6, 9): P("rg_drawers_r", 52, y, name="Drill cores", desc="Three thousand one hundred and eighteen metres of sea floor, one metre to a drawer, in order. The last drawer is empty and has a date on it.", solid=True)
    P("gw_jars_x", 53, 5, name="Samples", desc="Jam jars of what came up: grey, grey, grey, black, grey. She has used some of them for jam."); P("gw_jars_x", 56, 5, name="Samples", desc="Each with a depth on it. One can see how it gets older from left to right."); P("sink", 59, 6, 1, name="Sink")
    for x in (54, 56): P("desk", x, 10, name="Bench for samples", desc="A pair of scales, a hand lens, and a tray with a little of 3,118 m in it. It smells of eggs, still.")
    m.seats((54, 11), (56, 11), face="-y", name="Stool"); bulb(55, 9, BULB)
    P("np_third", 66, 10, id="ns_third", name="The hatch of leg three", dialogue="ns_third", desc="A lid as wide as a cartwheel. Two beams over it, chains over the beams, three padlocks. All of it on this side."); P("chair", 65, 14, face="-y", solid=False, name="A chair", desc="A kitchen chair with a cushion, facing the hatch. The cushion is new. The chair has been here so long that its feet have left four rings on the plates."); P("w_lantern", 63, 14, solid=False, light=dict(OIL), name="A lamp beside a chair", desc="There's a book with it. It's a cookery book, and it has been read to somebody.")
    P("pipe_cluster", 62, 5, name="Vent pipes"); P("valve_wheel", 66, 5, name="VENT, LEG 3", id="ns_vent", dialogue="ns_vent", desc="A red wheel on a pipe that goes down into leg three. It was meant for letting air in. A tee has been welded into it, with a blind flange: gas could go the same way."); [P("barrel", x, 18, name="Empty drums") for x in (71, 72, 73, 74)]; bulb(67, 8, RED)
    # ---- ballast control, lockers, sick bay, laundry
    P("ts_desk_x", 5, 23, id="ns_ballast", name="Ballast desk", dialogue="ns_ballast", light=GREEN, desc="Four legs in a row, and a little ship's level under glass. The bubble is stuck at one end."); m.seats((7, 24), prop="rg_chair", name="The ballast man's chair", desc="It was bolted to the floor. He must have been glad of that."); P("rg_ledger", 14, 23, id="ns_log", name="The log", dialogue="ns_log", desc="PLATFORM NORDSTERN, LOG. The last page has been read so often that it falls open there."); P("wall_clock_post", 17, 23, name="Clock", desc="Ten past two.")
    P("f_table_trestle", 9, 27, name="Chart table", desc="A chart of a place where the rig isn't, with a cross where it was."); m.seats((8, 27), (10, 28)); C("f_tool_cabinet", 5, 29, loot="ns_tools2", name="Cabinet"); bulb(11, 27)
    for x in range(7, 15): C("f_lockers_red", x, 33, r=1, loot="ns_locker" if x % 2 else None, name="Locker", desc=("A photograph of a dog, and one of a woman, and the one of the dog is bigger.", "A pair of good shoes, for going home in.", "Empty. He was tidy.", "Soap, still in its paper.")[x % 4]) if x % 2 else P("f_lockers_red", x, 33, 1, name="Locker", desc="A pair of good shoes, for going home in.")
    for x in (7, 9, 11, 13): P("bench", x, 35, lint=False, name="Bench", desc="Worn by forty-seven behinds.")
    for y in (35, 36, 37, 38): P("sink", 17, y, 1, name="Basin", desc="A mirror over each of them, and a hook for the razor."); y % 2 and P("toilet", 5, y, name="Toilet")
    P("water_puddle", 14, 38); bulb(11, 37, DIM)
    [P("bed_hospital", 19, y, name="Bed", desc=d) for y, d in ((24, "The straps are for weather."), (27, "Made, with the corners folded. Nobody has lain in it since."), (30, "There's a dent in the pillow, and it's an old one."))]; P("f_trolley_med", 19, 26, name="Trolley"); C("medical_cabinet", 22, 23, loot="ns_med", name="Medicine cabinet", desc="Seasickness, mostly."); P("desk", 23, 23, name="The medic's desk", desc="A book of who came, and with what. It's mostly thumbs."); m.seats((23, 24)); P("sink", 26, 23, name="Sink"); bulb(23, 28)
    P("water_tank", 19, 33, name="Boiler"); P("sink", 22, 33, name="Trough"); P("sink", 23, 33, name="Trough"); C("f_wardrobe", 25, 33, loot="ns_linen", name="Linen", desc="Forty-seven sets, folded. One set is missing, and hangs on a line on the roof."); P("table", 21, 37, name="Ironing table", desc="There's an iron on it, a flat one, and a boiler suit, half done."); bulb(23, 36, DIM)
    # ---- chain locker, stair A, cold store
    [P("np_winch_y", x, 7, name="Anchor winch %s" % "ab"[x > 9], desc=d) for x, d in ((7, "The cable goes down through a pipe in the floor, and out of sight, and ends somewhere a long way off in a place where it was made fast."), (12, "The drum is bare. This is the one that let go first, at four minutes past two."))]; P("hatch_closed", 10, 15, name="Leg two", desc="One can lift it. The ladder begins, and has four rungs, and stops. Below that there's only the noise."); C("crate_large", 5, 12, loot="ns_gear", name="Shackles"); P("crate", 5, 14, name="Shackles"); P("crate", 5, 15, name="Shackles", desc="Each of them weighs as much as a dog."); [P("wh_rack", x, 5, name="Hawsers", desc="Coiled by somebody who'd been taught to.") for x in (6, 11)]; [P("barrel", 18, y, name="Tar") for y in (5, 6, 7)]; bulb(12, 10, DIM)
    P("stairs_up", 25, 12, id="ns_stair_a", name="Stair A", to="map:nordstern_top:stair_a", desc="Up to the open deck, by the quarters. The handrail is worn on the high side."); bulb(23, 15)
    P("f_pantry_blue", 22, 5, name="Shelves", desc="Hooks for half an ox. On one of them hangs a string of onion skins, kept for the look of it."); C("fridge", 24, 5, loot="ns_food", name="Cold store", desc="It isn't cold any more, only used to it."); C("crate", 26, 10, loot="ns_food", name="Tins", desc="PEAS. She has arranged them with the writing to the front."); C("crate", 25, 10, loot="ns_food", name="Tins"); bulb(23, 8, DIM)
    return m

def legs():
    """Two tubes under the sand, and a third across. bed = how high the floor lies over the level at which the sea counts; the left end stands high"""
    W, H = 96, 60; m = Map("nordstern_legs", "The pontoons", W, H, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="dungeon_bunker", amb="wind", ambient=[.20, .225, .235], dark=26, spawn_face=0, lean=3.5,
            first_enter=["show_text('Under the sand', 'The legs of the rig don\\'t stand in the sand. They stand on something that lies in it: two steel tubes as long as the whole platform, one under the back legs and one under the front ones, with a third across the middle. They were full of air once, and it swam on them.\\n\\nNow the sea goes in and out of them twice a day. You can hear how it breathes.\\n\\nAnd then, a long way off, in the dark, somebody says in an old woman\\'s voice, quite friendly: *Good night, three.*')"])
    m.mat, m.mats = "hull", [(77, 7, 94, 21, "hulldry"), (21, 47, 33, 55, "hulldry"), (47, 47, 61, 55, "hulldry")]; P = m.prop; C = m.container; A = m.actor; S, G, B = "metal_plate", "metal_grate", "sand_wet"
    def leg(cx, cy, *half):                                                                                              # a leg from inside: eight sides
        for w, h in half: room(m, cx - w, cy - h, cx + w, cy + h, S)
    room(m, 14, 12, 70, 16, S); room(m, 14, 42, 70, 46, S); room(m, 38, 17, 41, 41, S)
    for c in ((14, 14), (14, 44), (70, 44)): leg(*c, (6, 3), (5, 5), (3, 6))
    leg(70, 14, (8, 4), (6, 6), (4, 8)); room(m, 79, 9, 91, 18, G); room(m, 78, 13, 78, 15, G); room(m, 48, 48, 60, 54, S); room(m, 22, 48, 32, 53, S); room(m, 19, 17, 21, 18, B)
    enclose(m); doors(m, [(27, 47, S, dict(type="metal", name="Stores", open=True)), (54, 47, S, dict(type="metal", name="Pump room", open=True))])
    def bed(x, y):
        if x >= 78: return 9.0
        if 48 <= x <= 60 and y >= 47: return 2.15
        if 22 <= x <= 32 and y >= 47: return 9.0
        if y < 30 and math.hypot(x - 69.5, y - 13.5) < 4.2: return -1.2                                                   # the pool in leg three, where the floor has gone
        if 17 <= y <= 41 and x > 30: return .95 - (x - 38) * .05                                                          # the tube across
        v = (.62 if y < 30 else 1.35) - max(0, x - 16) * (.0162 if y < 30 else .0195); return max(-.25, v)
    rows = ["".join("~" if m.fl[y][x] == "" or bed(x, y) >= 2.1 else chr(97 + max(0, min(25, round((bed(x, y) + 1.2) / .15)))) for x in range(W)) for y in range(H)]
    m.meta["tide"] = {"rows": rows, "decks": [], "bell": False, "steep": True, "less": [["flag('ns_pumped')", .75], 0], "warn": "Somewhere ahead the tube draws a long breath, and then it doesn't breathe out again. The water is coming back. In about %d minutes it will be up to your chest here.", "ashore": "It comes along the tube without a sound, and it doesn't push, it only lifts. Something large goes past your legs, twice, and is careful not to touch you. Then there's a step under your foot, and you're out of it, and you stand there and breathe."}
    m.spawn("default", 18, 44); m.spawn("leg1", 14, 40); m.spawn("hole", 17, 17); m.spawn("leg3", 80, 11); L = lambda x, y, k=DIM: m.light(x, y, **k); low = dict(flat=True, solid=False, lint=False); wall = dict(solid=False, lint=False)
    def silt(k, d, x, y): P("np_silt_%s_%s" % (k, d), x, y, name="Silt", desc="Every tide brings a little, and takes a little less.", **low)
    def line(d, x, y, kind="a"): P("np_run_%s_%s" % (kind, d), x, y, name="Ballast line", desc="BALLAST, AND AN ARROW. The arrow points both ways.", hang="n" if d == "x" else "w", **wall)
    def weed(d, x, y): P("np_weed_%s" % d, x, y, name="Weed", desc="It hangs there and waits for the water.", hang="n" if d == "x" else "w", **wall)
    # the two long tubes: the ballast line runs the whole way along the back wall, and the sea has left things against it
    for y in (12, 42):
        for i, x in enumerate(range(21, 61, 4)):
            if y == 42 and x in (37, 41): continue                                                                       # (the tube across comes in here)
            line("x", x, y)
            if i % 2: weed("x", x, y)
        for i, x in enumerate((22, 31, 44, 52, 57)): silt("ab"[i % 2], "x", x, y)
        for x in (26, 36, 47, 61): silt("c", "x", x, y + 2)
    for i, y in enumerate(range(18, 38, 4)): line("y", 38, y); i % 2 and weed("y", 38, y)
    silt("a", "y", 38, 19); silt("b", "y", 38, 30); silt("c", "y", 39, 26); silt("c", "y", 39, 36)
    P("wh_mussels", 60, 42, name="Mussels", desc="They've come a good way in, for something with one foot.", **low)
    for x, y in ((43, 15), (34, 15), (50, 45), (40, 34)): P("water_puddle", x, y)
    # leg one: the foot of the ladder
    P("np_shaft_b_x", 13, 38, id="nl_up1", name="Up inside leg one", to="map:nordstern_machine:leg1in", solid=False, desc="Sixty rungs. One of them has been painted white, where a man of middling height has his eyes: from there on, somebody has told them, it isn't far any more."); P("barrel", 15, 38, name="Grease"); P("barrel", 16, 38, name="Grease"); C("w_toolbox", 11, 39, loot="ns_tools2", name="Toolbox"); L(14, 40, BULB); silt("c", "y", 9, 43); silt("b", "x", 16, 48)
    # leg two: torn open, and what comes in by it stays where the first wave drops it
    m.exit(21, 17, 1, 2, "map:platform_nordstern:hole", name="Out through the hole", **{"if": "sea() < .55", "else": [say("The hole's under water. It's green outside, and then it's black.", "bad")]})
    L(19, 17, dict(color="#8fb0c0", r=7, e=.75, flicker=.0, z=2, always=True)); silt("c", "x", 16, 16); silt("a", "x", 11, 8); silt("b", "y", 9, 10); silt("c", "y", 9, 14); P("wh_nets", 11, 8, name="Nets", desc="Torn off somebody, once, and rolled up by the sea as tidily as anyone could."); P("wh_buoy_r", 16, 8, name="Buoy", desc="It came in through the hole on some tide or other, and it won't fit out again."); P("be_log_a_y", 9, 11, name="Driftwood", desc="Half a mast.") ; weed("x", 12, 8)
    # the ballast store, dry: the eleven were fetched from here
    P("workbench", 22, 48, name="Bench"); C("w_toolbox", 24, 48, loot="ns_tools2", name="Toolbox"); [C("f_lockers_red", x, 48, r=1, loot="ns_locker", name="Locker") for x in (30, 31, 32)]
    P("table", 25, 51, name="Table", desc="A flask, a card game, and eleven hands of it face down. They meant to come back."); m.seats((25, 50), (26, 50), (25, 52), (26, 52)); L(26, 50, OIL); [P("crate", 22, y, name="Gaskets") for y in (52, 53)]; P("crate", 23, 53, name="Gaskets")
    # the pump room: dry until the very top of a tide
    P("dr_pump_x", 49, 48, id="nl_pump", name="The ballast pump", dialogue="ns_pump", desc="It could empty a tube in a night. It has a diesel of its own, and a handle, and instructions for frightened people: 1, 2, 3."); line("x", 57, 48, "b"); [P("barrel", x, 49, name="Diesel", desc="A finger's breadth at the bottom.") for x in (58, 59, 60)]; C("crate", 60, 53, loot="ns_gear", name="Crate"); P("crate", 60, 54, name="Filters"); P("water_puddle", 54, 51); L(51, 49, RED)
    # leg four, the lowest place of all: it never quite runs dry, and something eats here
    for k, d, x, y in (("a", "x", 67, 38), ("c", "x", 71, 41), ("b", "y", 74, 40), ("c", "y", 68, 46), ("c", "x", 72, 46)): silt(k, d, x, y)
    weed("x", 68, 38); P("np_bones_b", 69, 42, name="Bones", desc="Fish, mostly, and gulls. The ones of the gulls have been sucked.", **low)
    # leg three: the pool, and what stands round it
    P("np_rim", 65, 9, name="Where the floor was", desc="The plates are bent downwards. Whatever went through here went out, and later it came in again, and by then it knew the way.", **low)
    for n, x, y in (("a", 67, 6), ("b", 71, 6), ("b", 63, 17), ("a", 66, 20), ("b", 71, 20)): P("np_eggs_%s" % n, x, y, id="nl_eggs%d_%d" % (x, y), name="Something's brood", solid=False, lint=False, desc="Skin, and something in it that turns over when your light falls on it. It turns towards the light and then, slowly, away.", **{"if": NEST}); m.light(x + 1, y + 1, color="#7fae92", r=3.4, e=.34, flicker=.12, z=0, **{"if": NEST})
    weed("x", 66, 6); weed("x", 70, 6); silt("b", "x", 64, 8); silt("c", "x", 72, 18)
    A("ns_listener", 77, 14, id="ns_listener", face=4, **{"if": NEST + " and not flag('ns_hunt')"})
    for i, (x, y) in enumerate(((56, 14), (40, 24), (66, 45), (46, 44))): A("ns_lurker_in", x, y, id="ns_l%d" % i, wander=3, **{"if": NEST})
    # the shelf, the one dry place down here. Eleven men waited on it in '81; the one who was left buttoned up the other ten and scratched the list. What has lived on it since has never touched them, and sleeps across from them
    P("np_shaft_a_x", 79, 9, id="nl_up3", name="Up to the hatch of leg three", dialogue="ns_under3", solid=False, desc="It ends at the lid. All round it, where the light from your lamp falls, the steel is scratched bright."); L(80, 10, dict(OIL, r=4.2, e=.8))                     # the lamp beside the chair, up there, through the crack
    P("np_ten_x", 82, 9, name="Oilskins", desc="Ten of them. They lie in a row, buttoned up to the neck, each with the hood pulled over. Somebody did that for them, one after the other."); P("np_last_x", 89, 9, id="nl_tin", name="The eleventh", dialogue="ns_wall", desc="Nobody did it for him. He sits against the wall with his hood back, beside a tin, and above him on the plates, scratched with a nail, is a list.")
    P("np_claws_y", 79, 10, hang="w", name="Scratches", desc="Four and four and four. The lowest are as high as your knee, and very old, and small.", **wall); P("np_bones_a_y", 79, 15, name="What it ate", desc="Forty years of seals, dogs and fish, swept together against the wall. It keeps the place clean.")
    P("np_trail_x", 76, 13, name="A trail", desc="Wet. The plates have been rubbed bright by something that comes up here on its belly, every night.", **low); P("np_den", 84, 13, name="Where it sleeps", desc="Kelp, nets, a life jacket, a jersey, blankets. Carried here one at a time, trodden round by one body, and lined with what was softest. From here it can see the ten.", solid=False, lint=False); P("np_bones_b", 81, 16, name="Bones", desc="Not put away yet.", **low)
    return m

def quarters():
    m = Map("nordstern_quarters", "The quarters", 74, 60, floor="", outdoor=False, cutaway="all", region="drowned_coast", weather=["clear"], music="settlement", amb="wind", ambient=[.33, .33, .32], dark=14, spawn_face=4, lean=3.5,
            first_enter=["show_text('Forty-seven men', 'It smells of soap.\\n\\nYou had expected a good many things, but not that. The passage has been scrubbed, all the way along and a hand\\'s breadth up the walls. On a hook hangs an oilskin, and under it is a tin to catch the drips, and the tin has been emptied.\\n\\nOnly from the first landing on is it as it was. Somebody has put a rope across the stairs there, and on the rope hangs a card: NOT TODAY.')"])
    m.mat, m.mats = "plaster", []; P = m.prop; C = m.container; A = m.actor; W, T, D, S = "wood_planks", "tiles_clinic", "tiles_dark", "metal_plate"
    # ---- ground floor: the mess, the galley, the room for being off duty
    room(m, 5, 5, 16, 14, D); room(m, 5, 16, 11, 23, T); room(m, 13, 16, 16, 24, D); room(m, 5, 26, 16, 32, W)
    doors(m, [(14, 15, D, dict(type="wood", name="Mess")), (12, 19, T, dict(type="wood", name="Galley")), (8, 15, T, dict(type="wood")), (14, 25, D, dict(type="wood", name="Recreation"))])
    # ---- first floor: cabins for two
    X = 26; room(m, X + 6, 5, X + 7, 32, D)
    for i, y in enumerate((5, 11, 17, 23, 28)): h = 4 if i < 4 else 4; room(m, X + 1, y, X + 4, y + h, W); room(m, X + 9, y, X + 12, y + h, W)
    doors(m, [(X + 5, y + 2, D, dict(type="wood", name="Cabin %d" % (101 + 2 * i))) for i, y in enumerate((5, 11, 17, 23, 28))] + [(X + 8, y + 2, D, dict(type="wood", name="Cabin %d" % (102 + 2 * i))) for i, y in enumerate((5, 11, 17, 23, 28))])
    # ---- second floor: the captain, the radio, the office, the long cabin
    Y = 48; room(m, Y + 6, 5, Y + 7, 32, D); room(m, Y + 1, 5, Y + 4, 12, "carpet_red"); room(m, Y + 9, 5, Y + 12, 12, D); room(m, Y + 1, 14, Y + 4, 21, D); room(m, Y + 9, 14, Y + 12, 21, W); room(m, Y + 1, 23, Y + 4, 32, W); room(m, Y + 9, 23, Y + 12, 32, W)
    doors(m, [(Y + 5, 8, D, dict(type="wood", name="Master")), (Y + 8, 8, D, dict(type="wood", name="Radio")), (Y + 5, 17, D, dict(type="wood", name="Office")), (Y + 8, 17, D, dict(type="wood", name="Chief engineer")), (Y + 5, 27, D, dict(type="wood", name="Library")), (Y + 8, 27, D, dict(type="wood", name="Chapel"))])
    # ---- the bridge: one room of glass, and she lives in it
    room(m, 27, 43, 36, 51, W); enclose(m)
    m.spawn("default", 15, 20); m.spawn("deck", 15, 20); m.spawn("up0", 14, 23); m.spawn("down1", X + 7, 29); m.spawn("up1", X + 6, 7); m.spawn("down2", Y + 6, 7); m.spawn("up2", Y + 7, 29); m.spawn("bridge", 29, 49)
    m.apart = m.meta["apart"] = ["down1", "down2", "bridge"]; ME = "map:nordstern_quarters:"
    for y in (20, 21): m.fl[y][17] = D; m.wl[y][17] = ""
    m.exit(17, 20, 1, 2, "map:nordstern_top:quarters", name="Out on deck")
    for x in (X + 6, Y + 6): m.fl[33][x] = D; m.wl[33][x] = ""; m.exit(x, 33, 1, 1, "map:nordstern_top:fire", name="Down the fire stair")      # the way out if the house burns: at the end of both corridors
    m.spawn("fire", X + 6, 31)
    L = lambda x, y, k=BULB: m.light(x, y, **k)
    st = lambda p, x, y, to, nm, d: P(p, x, y, to=ME + to, name=nm, desc=d)
    st("stairs_up", 13, 23, "down1", "Up to the cabins", "A rope hangs across it with a card: NOT TODAY. It's been there so long that the dust lies on it evenly."); st("stairs_down", X + 7, 31, "up0", "Down to the mess", "It smells of soap down there."); st("stairs_up", X + 7, 5, "down2", "Up to the second floor", "Narrower, and with a handrail of brass: officers."); st("stairs_down", Y + 7, 5, "up1", "Down to the cabins", "The carpet stops here."); st("stairs_up", Y + 7, 31, "bridge", "Up to the bridge", "There's a mat in front of it. WELCOME, it says, and it's new.") ; st("stairs_down", 27, 50, "up2", "Down into the house", "Eleven steps. The sixth one talks.")
    # mess: the tables have been bolted down, which is why they're still tables
    for i, y in enumerate((8, 11)):
        for x in (6, 11): P("table", x, y, name="Mess table", desc="Bolted down. Forty-seven men, in three sittings." if x == 6 else "Carved into it, neatly: the days until Christmas, struck through up to the ninth of November."); m.seats((x, y - 1), (x + 1, y - 1), (x, y + 1), (x + 1, y + 1), name="Chair", desc="On a chain as long as a man needs.")
    P("f_sideboard", 6, 5, name="Crockery", desc="Each cup in its own hole. Four are missing. One is upstairs."); P("notice_board", 9, 5, id="nq_board", name="The notice board", desc="BOATS TO THE SHORE: a list, with names, for a day that came and went. Under it in another hand, and another year: TODAY: PEAS."); P("w_jukebox", 14, 5, name="Jukebox", desc="Six of the titles have to do with the sea. Nobody ever pressed those."); P("wall_clock_post", 16, 5, name="Clock", desc="It's right. It's the only one on board."); L(9, 9); L(13, 12)
    P("stove", 5, 17, name="The range", desc="Eight rings, and one of them is warm."); P("f_dresser_kitchen", 6, 16, name="Dresser"); P("sink", 9, 16, name="Sink", desc="One plate, one cup, one spoon. She's washed up."); P("f_pantry_blue", 10, 16, name="Larder", desc="Peas. Behind the peas there's a row of jars, and they're peas as well, but pickled."); C("fridge", 11, 16, loot="ns_food", name="Fridge", use=["add_num('ns_took', 1)"]); P("f_table_drawer", 8, 19, name="Kitchen table", desc="Onion skins in a saucer, as brown as paper. They've been there since autumn, she can't bring herself to."); m.seats((7, 19), name="Stool"); L(8, 18, OIL)
    P("w_lantern", 16, 23, solid=False, name="Storm lamp", light=dict(OIL), desc="It's the one she goes round with at night.") ; P("f_locker_green", 15, 16, name="Oilskins", desc="One of them has been mended so often that it's mostly mending.")
    P("np_bottles_x", 6, 26, id="nq_bottles", name="The bottles", desc="What the crew of '81 left behind in the way of good taste. There were a hundred and forty-seven. All of them are empty now, and hers go by sea.", text="Riesling, mostly. Somebody on this rig knew something about wine, and somebody else knew how to get it on a helicopter.\n\nOn the shelf, in front of the empty ones, stands a little card: LAST ONE: 9 NOVEMBER. And under that: *miscounted. Found one behind the piano.*")
    P("f_table_round", 8, 29, name="Card table", desc="A patience laid out on it. She's stuck, and has been for a while: there's a saucer standing on the nine."); m.seats((7, 29), (9, 29), (8, 30)); C("f_sideboard", 11, 26, loot="ns_office", name="Games", desc="Chess, with a cork for a bishop."); L(9, 29, OIL); L(14, 28)
    P("f_table_round", 13, 30, name="Skat table", desc="Three hands, face down. Somebody was going to win with the one by the wall."); m.seats((12, 30), (14, 30), (13, 31)); P("shelf", 13, 26, name="Novels", desc="Every one of them has lost its last page. There was a man on board who did that, and they never found out which."); P("radio_set", 16, 26, name="Wireless", desc="It was for the football.")
    # the cabins: bunks are bolted down, and everything else went to the other wall that night. Two of them have been looked into since
    for i, y in enumerate((5, 11, 17, 23, 28)):
        for s in (0, 1):
            x = X + 1 + 8 * s; no = 101 + 2 * i + s; rum = no in (103, 108)
            P("bunk", x, y, name="Bunks", desc=("Two beds, made.", "The upper one has a photograph of a mountain over it. He was from there, or he wanted to be.", "The lower one has been slept in by somebody who was afraid of falling out.", "Under the pillow lies a letter with no stamp on it.", "The blanket is tucked in on three sides.")[(i + s * 2) % 5])
            if rum: m.block(x + s, y + 2, 3, 3, 1); P("np_slid_%s_x" % "ab"[s], x, y + 2, solid=False, name="What was loose", desc="Table, chairs, books, bottles. It all went the same way that night, and it has stayed there together.", lint=False)
            else:
                C("f_lockers_red", x + 2, y, r=1, loot="ns_locker", name="Locker") if (i + s) % 2 else P("f_lockers_red", x + 2, y, 1, name="Locker", desc="A suit, in a bag, for going ashore in."); P("f_table_round", x + 1, y + 3, name="Table") if (i + s) % 3 != 1 else None; m.seats((x, y + 3)) if (i + s) % 3 != 1 else None
        L(X + 6, y + 2, DIM if i % 2 else BULB)
    # second floor
    P("bed", Y + 1, 5, name="The master's bed"); P("desk", Y + 1, 10, name="The master's desk", id="nq_master", desc="Empty, but for a cap. He put it down here before he went, quite straight."); m.seats((Y + 1, 11), prop="rg_chair_chief", name="His chair"); C("safe", Y + 4, 5, loot="ns_safe", lock=65, name="The safe", desc="A Hartung, pre-war. It has come through the storm better than anybody."); L(Y + 3, 8, OIL)
    P("desk", Y + 10, 5, id="nq_radio", name="The radio", dialogue="ns_radio", desc="The set is dead, but the headphones have a shine on the left ear."); m.seats((Y + 10, 6)); P("radio_set", Y + 12, 5, name="Spare set"); C("f_tool_cabinet", Y + 9, 10, loot="ns_tools2", name="Valves"); L(Y + 11, 8, GREEN)
    P("desk", Y + 1, 15, name="Office desk", desc="Time sheets. Everybody was paid up to the ninth."); m.seats((Y + 1, 16)); C("f_desk_metal", Y + 3, 14, loot="ns_office", name="Filing drawers", desc="A file for every man. Eleven are missing. They've been taken out with care, and the gap has been closed with a piece of card."); L(Y + 2, 18, DIM)
    P("bed", Y + 9, 14, name="The chief's bed"); C("f_wardrobe", Y + 12, 14, loot="ns_linen", name="Wardrobe"); P("f_table_round", Y + 10, 18, name="Table", desc="A model of the rig, made of matches. It stands on a wedge, so that it's level."); m.seats((Y + 9, 18), (Y + 11, 18)); L(Y + 11, 17, DIM)
    for x in (Y + 1, Y + 2, Y + 3): P("shelf", x, 23, name="Books", desc=("Westerns. All of them fall open at the horse.", "MANUAL OF BALLAST. Somebody has read it very late, and very fast, and in pencil.", "Cookery books. There are two gaps.")[x - Y - 1])
    P("f_table_drawer", Y + 2, 27, name="Reading table"); m.seats((Y + 1, 27), (Y + 3, 28)); P("lamp_floor", Y + 4, 32, name="Lamp")
    P("table", Y + 10, 23, id="nq_altar", name="The table", dialogue="ns_chapel", desc="A white cloth, and on it eleven cups, upside down. They've been dusted.");
    for y in (26, 29):
        P("bench", Y + 10, y, view=True, name="Bench")
    m.light(Y + 11, 24, **dict(OIL, r=5, e=.9))
    # the bridge
    P("bed", 27, 43, name="Ruta's bed", id="nq_bed", desc="A patchwork, mostly signal flags. If you could read it, it would say something like: I AM ON FIRE AND HAVE A DOCTOR ON BOARD."); P("f_wardrobe", 30, 43, name="Her things", desc="Three of everything. The fourth is being worn."); P("w_barrel_stove", 32, 43, name="Stove", desc="It burns what comes up from the well, and a little of the piano."); P("f_dresser_kitchen", 34, 43, name="Dresser", desc="A cup with a name on it. It isn't her name."); P("ts_desk_y", 27, 45, id="nq_helm", name="The bridge", desc="Where they steered her, as far as one can steer a table. All the lamps are out but one: FLARE.", light=GREEN)
    m.seats((29, 46), prop="rg_chair_chief", name="The captain's chair", desc="She doesn't sit in it. She dusts it."); P("w_crate_wood", 36, 45, name="Peas", desc="Six tins, and a tin opener on a string."); P("w_crate_wood", 36, 46, name="Peas", desc="More peas.")
    P("table", 31, 47, id="nq_table", name="Her table", desc="Paper, a pencil as long as a thumb, and a glass with one flower in it. It's made of wire.", **{"if": "not (%s)" % AWAY}); m.seats((31, 46), (32, 48), name="Chair"); P("lamp_floor", 36, 43, name="Lamp"); P("shelf", 35, 43, name="The flare books", id="nq_flarebook", desc="The valve, every nine hours, and a tick behind it. You turn back, and back. There isn't one missing."); L(31, 46, OIL); L(34, 49)
    A("ns_ruta", 31, 48, id="ns_ruta", face=6, **{"if": "not flag('ns_ruta_gone') and not (%s)" % AWAY})
    P("table", 31, 47, id="nq_table2", name="Her table", desc="A card stands against the glass: AT THE VALVE. BACK IN HALF AN HOUR. THE TEA IS STILL WARM. It has been used a good many times; the corners are round.", **{"if": AWAY})
    maplib.daily("nordstern_quarters", {"ns_ruta": [[1, "sleep", 27, 43], [5.7, "stand", 32, 44, 6], [7, "seat", 31, 46], [9, "stand", 28, 46, 4], [12, "seat", 31, 46], [14, "stand", 34, 44, 6], [16.5, "sleep", 27, 43], [19, "seat", 31, 46], [21, "stand", 28, 46, 4]]})
    return m
if __name__ == "__main__":
    for n, f in (("machine", machine), ("legs", legs), ("quarters", quarters)):
        if len(sys.argv) < 2 or n in sys.argv[1:]: f().save()
