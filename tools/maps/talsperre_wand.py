"""Talsperre Kaltwasser, inside the wall: the control room, two galleries one under the other, the gate chambers, and the turbine hall.
Run: ~/tools/venv/bin/python tools/maps/talsperre_wand.py      -> data/maps/kaltwasser_wall.json
Layout (tiles), four parts that stairs join (spawns in brackets):
  the control room x 6-23, y 5-14 (control: from the crest)
  the upper gallery x 6-112, y 26-29 (upper, niche), thirteen metres down: gate chambers I-IV to the north (x 18-28, 34-44, 70-80, 86-96, y 17-24), the plumb line x 54-60, y 21-24, the niche behind the last buttress x 104-111, y 19-24
  the lower gallery x 6-112, y 40-44 (lower: from the foot of the wall; stairs), wet, under water in the east; the turbine hall x 24-76, y 54-71 (hall)."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from maps.e2 import room, enclose
maplib.FLOORS += [f for f in ("sand_wet", "swamp_mud", "moss") if f not in maplib.FLOORS]
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
MAP = "kaltwasser_wall"
m = Map(MAP, "Inside the wall", 120, 76, floor="", outdoor=False, cutaway="all", region="alpine_vaults", weather=["clear"], music="dungeon_bunker", amb="turbines", ambient=[.29, .305, .295], dark=16, spawn_face=6)
m.mat, m.mats = "concrete", []; P = m.prop; C = m.container; A = m.actor
BULB = dict(color="#ffc070", r=7.5, e=1.2, flicker=.04, z=2.4, always=True); GREEN = dict(color="#8cffb0", r=6, e=.9, flicker=.03, z=1.6, always=True); HALL = dict(color="#ffe0b0", r=11, e=1.2, flicker=.0, z=5.0, always=True); DIM = dict(color="#d89a50", r=5.5, e=.85, flicker=.35, z=2.4, always=True)
def bulb(x, y, L=BULB, lamp=False):
    if lamp: P("lamp_bunker", x, y, name="Gallery lamp", light=dict(L), desc="Wire over glass, and inside it a filament like a red thread. They run day and night. Nobody knows what happens if one turns them off.")
    else: m.light(x, y, **L)
def stairs(prop, x, y, name, to, desc): P(prop, x, y, name=name, desc=desc, to="map:%s:%s" % (MAP, to))

room(m, 6, 5, 23, 14, "tiles_dark"); room(m, 12, 15, 15, 16, "tiles_dark")                                             # control
room(m, 6, 26, 112, 29, "concrete")                                                                                    # upper gallery
for x in (18, 34, 70, 86): room(m, x, 17, x + 10, 24, "metal_plate"); room(m, x + 5, 25, x + 5, 25, "metal_plate")
room(m, 53, 20, 61, 24, "concrete"); room(m, 56, 25, 58, 25, "concrete"); room(m, 104, 19, 111, 24, "concrete"); room(m, 108, 25, 108, 25, "concrete")
room(m, 6, 40, 112, 44, "concrete_cracked"); room(m, 48, 45, 51, 53, "concrete"); room(m, 24, 54, 76, 71, "tiles_clinic"); room(m, 48, 72, 51, 73, "tiles_clinic")
m.fill(24, 62, 53, 3, "metal_plate"); m.patches("metal_grate", 10, 1, 1.8, rect=(8, 26, 102, 4), only=["concrete"])
for x in range(62, 113):                                                                                               # the east end of the lower gallery stands in water
    for y in range(40, 45):
        if x > 66 or m.rng.random() < (x - 60) / 7: m.fl[y][x] = "swamp_mud"
m.patches("moss", 12, .8, 1.8, rect=(40, 40, 70, 5), only=["concrete_cracked"]); enclose(m)
m.spawn("default", 13, 14); m.spawn("control", 13, 14); m.spawn("down", 21, 12); m.spawn("upper", 9, 28); m.spawn("upper2", 8, 27); m.spawn("lower", 8, 43); m.spawn("lower2", 10, 41); m.spawn("hall", 49, 71); m.spawn("east", 110, 28); m.spawn("east2", 110, 42)
m.apart = m.meta["apart"] = ["upper", "lower"]
m.exit(12, 16, 4, 1, "map:talsperre_kaltwasser:control", name="Out on the crest"); m.exit(48, 73, 4, 1, "map:kaltwasser_foot:hall", name="Out to the river", **{"if": "not flag('kw_drowned')", "else": "The door's holding. What it's holding back is a river: it comes in through the crack at the bottom, as thin and as hard as a knife."})

# ---------------------------------------------------------------- the control room
KEPT = "not flag('kw_ruhl')"
P("ts_mimic_x", 7, 5, name="The board", desc="A lake, four pipes, four valleys. Three of them have little lamps for the villages, and a brass plate each. Where the fourth plate was there are two screw holes, and somebody has painted over them.", id="kw_mimic", use=["set_flag('kw_saw_plate')", say("A lake, four pipes, four valleys. Under three of them a brass plate. Under the fourth, two screw holes, painted over.")])
P("ts_desk_y", 6, 7, name="The desk", dialogue="kw_desk", id="kw_desk", light=GREEN); P("ts_phone_x", 17, 5, name="Telephone", dialogue="kw_phone", id="kw_phone"); P("f_locker_green", 19, 5, name="Oilskins", desc="Six hooks, and a name over each of them. The first name has been filed off.", id="kw_hooks", use=["set_flag('kw_saw_hooks')", say("Six hooks with six names. The first has been filed off.")])
P("rg_table", 13, 10, name="The table", dialogue="kw_fourchairs", id="kw_fourchairs"); P("rg_chair", 7, 9, solid=False, face="-x", name="The watch", desc="The leather has gone from the left arm. That's the side of the levers."); P("chair", 13, 9, solid=False, name="Chair", desc="STEINTAL, it says on the back."); P("chair", 15, 9, solid=False, name="Chair", desc="MÜHLTAL, it says on the back."); P("chair", 13, 11, solid=False, name="Chair", desc="LÄRCHENTAL, it says on the back."); P("chair", 23, 5, solid=False, face="-y", name="A fourth chair", desc="It stands in the corner with its face to the wall. There's a stack of old newspapers on it, so that nobody need ask what it's for.", id="kw_chair4", use=["set_flag('kw_saw_chair')", say("The fourth chair stands in the corner, face to the wall, with old newspapers on it.")])
P("rg_ledger", 14, 5, name="The log", dialogue="kw_log", id="kw_log"); C("f_tool_cabinet", 21, 5, r=1, loot="kw_gear", lock=35, name="Key cabinet", desc="Gate chambers I to IV. Three keys are shiny.", use=["add_num('kw_pilfer', 1)"], id="kw_keys"); P("chair", 18, 6, solid=False, face="-y", name="Chair"); P("w_barrel_stove", 23, 8, name="Stove", desc="Two logs in the morning, two at noon. There's a list.", light=dict(color="#ff9a50", r=5, e=.9, flicker=.15, z=.9, always=True)); P("w_crate_wood", 23, 9, name="Firewood"); P("radio_set", 18, 5, name="Radio", solid=True, desc="On every frequency there's the same hum. They've long since stopped hearing it.")
stairs("stairs_down", 22, 11, "Stairs down", "upper", "Sixty-six steps, and on every one of them the year in which it was last painted."); bulb(14, 11); bulb(19, 7); bulb(8, 11)
# ---------------------------------------------------------------- the upper gallery
stairs("stairs_up", 6, 28, "Stairs up", "down", "To the control room. Sixty-six steps."); stairs("stairs_down", 6, 26, "Stairs down", "lower2", "To the lower gallery. It smells of wet stone.")
NUMB = ("I", "II", "III", "")
for i, x in enumerate((18, 34, 70, 86)):
    g = NUMB[i]; m.door(x + 5, 25, "metal", name="Gate chamber %s" % g if g else "A gate chamber without a number", id="kw_gd%d" % (i + 1), **({} if g else dict(lock=60, key="kw_key4")))
    P("ts_valve_x", x + 3, 19, name="Gate %s" % (g or "without a number"), dialogue="kw_gate%d" % (i + 1), id="kw_gate%d" % (i + 1)); P("pipe_cluster", x, 17, name="Pipes"); P("valve_wheel", x + 9, 17, name="Bypass", desc="Shut, and sealed with lead."); P("ts_num_%d" % (i + 1), x + 7, 25, solid=False, lift=.9) if 0 else None
    bulb(x + 5, 22, BULB if g else DIM)
C("w_toolbox", 19, 19, loot="kw_gear", name="Toolbox", desc="Everything in it has been oiled."); C("crate", 44, 19, loot="kw_gear", name="Spares"); P("bench", 71, 24, name="Bench", desc="For nights when gate three sings.")
C("crate_large", 96, 19, items=[["kw_seal", 1], ["gears", 2]], name="A crate from 1934", desc="SPARE SEAL, GATE 4. Never opened. They had everything here to mend it, for a hundred and sixteen years. All that was missing was somebody who'd say what for.", id="kw_crate4"); P("bone_pile", 88, 22, name="Somebody", desc="A man in oilskins. He's sitting with his back to the gate, as if he had wanted to hold it shut with that. In his pocket there's a strip of brass with two screw holes: HINTERTAL.", solid=False, id="kw_first", dialogue="kw_first")
P("ts_plumb", 57, 21, name="The plumb line", dialogue="kw_plumb", id="kw_plumb", light=dict(color="#ffc070", r=4, e=.8, flicker=.0, z=1.4, always=True)); P("notice_board", 53, 20, name="The plumb line book", desc="One number for each spring, since 1935. For a hundred and forty-six years it's the same number. Then it isn't.", id="kw_plumbbook", use=["set_flag('kw_saw_plumb')", say("One number for each spring since 1935. For a hundred and forty-six years it is the same one. From 2081 on it grows.")])
for x in (12, 30, 48, 65, 81, 99): bulb(x, 26, lamp=True)
for x in (28, 47, 66, 82): P("dr_bench_x", x, 29, name="Pipe bench", solid=True, desc="Somebody has laid out candle ends on it, in order of size.") if x == 82 else None
# Vreni's niche
P("bed", 105, 19, name="A bed", desc="Made of two doors. On the wall over it, in pencil, strokes in fives. You stop counting at four hundred."); P("w_lantern", 107, 19, name="Lantern", solid=False, light=dict(color="#ffb668", r=5, e=.9, flicker=.14, z=1.2, always=True)); P("shelf", 110, 19, name="Shelf", desc="Two cups. One of them has never been used."); P("rock_small", 109, 22, name="Stones", desc="Smooth, and all about the same size. She brings them down in her apron, one each morning.", solid=False); C("footlocker", 104, 22, items=[["canned_food", 1], ["rope", 1]], name="Box", desc="A spare jersey, a photograph of a valley with a river in it, a child's shoe.", use=["karma_add(-1)", "set_flag('kw_saw_shoe')"])
stairs("stairs_down", 112, 28, "Stairs down", "east2", "The steps are wet from the fourth one on, and the fifth one has gone.")
# ---------------------------------------------------------------- the lower gallery
stairs("stairs_up", 6, 41, "Stairs up", "upper2", "To the upper gallery."); stairs("stairs_up", 112, 41, "Stairs up", "east", "Back up into the dry.")
m.exit(6, 43, 1, 2, "map:kaltwasser_foot:lower", name="Out at the foot of the wall", **{"if": "not flag('kw_drowned')", "else": "The door's holding. What it's holding back is a river: it comes in through the crack at the bottom, as thin and as hard as a knife."}); m.door(48, 45, "metal", name="Turbine hall", desc="EARS, it says. Under it somebody has drawn a pair.", id="kw_halldoor") if 0 else None
for i, x in enumerate((21, 37, 73, 89)): P("ts_notch_x", x, 40, name="Seepage %s" % (NUMB[i] or "without a number"), dialogue="kw_seep%d" % (i + 1), id="kw_seep%d" % (i + 1)); m.prop("puddle" if "puddle" in maplib.PROPS else "water_puddle", x + 1, 42, solid=False)
for x in (12, 28, 45, 56): bulb(x, 40, lamp=True)
for x in (70, 86, 102): bulb(x, 40, DIM, lamp=True)
P("dr_pump_x", 62, 40, name="Pump", dialogue="kw_pump", id="kw_pump"); P("pipe_cluster", 30, 40, name="Pipes"); P("bone_pile", 97, 43, name="A boot", solid=False, desc="A warden's boot, size forty-six, with the laces still done up. Behind it, along the wall, there are five parallel scratches, as deep as a thumb."); C("f_lockers_blue_r", 104, 40, loot="kw_deep", name="Lockers", desc="Waist-deep in water since the year before last. Nobody has fetched their sandwiches."); C("crate", 110, 44, loot="kw_deep", name="Flotsam")
for i, (x, y) in enumerate(((76, 42), (84, 43), (92, 41), (99, 42), (106, 43))): A("kw_lurker", x, y, id="kw_lurk%d" % i, face=4)
# ---------------------------------------------------------------- the turbine hall
NAMES = (("Rosa", "ROSA, on a brass plate. Steintal. She's the oldest, and she has never been off for longer than a christening."), ("Anneli", "ANNELI, on a brass plate. Mühltal. Somebody has put a vase in front of her, with a fir twig."), ("Grete", "GRETE, on a brass plate. Lärchental. She coughs."))
for i, x in enumerate((28, 41, 54, 67)):
    if i < 3: P("ts_gen", x, 56, name=NAMES[i][0], desc=NAMES[i][1], id="kw_gen%d" % (i + 1), light=dict(color="#8cffb0", r=4, e=.5, flicker=.02, z=.9, always=True))
    else: P("ts_gen_off", x, 56, name="The fourth machine", dialogue="kw_ida", id="kw_gen4")
for x in (31, 44, 57, 70): bulb(x, 66, HALL)
for x in (31, 57): bulb(x, 56, dict(HALL, r=7))
P("f_workbench", 24, 66, name="Workbench", station="workbench"); m.seats((25, 66), name="Stool"); P("machine_press", 27, 71, name="Press", desc="For bearings. He does them himself, and he does them twice."); P("barrel", 30, 71, name="Bearing oil"); P("barrel", 31, 71, name="Bearing oil"); m.light(26, 68, "#ffd9a0", 6, 1.1, .0, 2.4); P("f_tool_cabinet", 24, 68, name="Tools", desc="Every spanner has its name painted under it. Not the size: the name."); C("crate", 24, 70, loot="kw_gear", name="Scrap box"); C("w_toolbox", 24, 65, loot="kw_gear", name="Balz Ruoff's toolbox", desc="B. R. AND ONLY B. R.", use=["add_num('kw_pilfer', 1)", "karma_add(-1)"])
P("f_table_trestle", 72, 68, 1, name="Table", desc="A flask of tea, a paper on bearings from 1958, half a loaf from Matthis."); m.seats((72, 67), (73, 69)); P("w_barrel_stove", 76, 70, name="Stove", light=dict(color="#ff9a50", r=4, e=.8, flicker=.15, z=.9, always=True)); P("f_locker_green", 76, 64, name="Locker", desc="A jacket, a second jacket, and a tie, for when the valleys send somebody."); P("bunk", 76, 66, 1, name="Bunk", desc="He sleeps here when Grete coughs. She mostly coughs."); m.seats((46, 66), name="Chair", desc="On casters. There's a groove in the tiles, from here to ROSA and back."); P("desk_terminal", 46, 65, name="Load desk", desc="STEINTAL 4.1. MÜHLTAL 6.0. LÄRCHENTAL 2.2. And a fourth needle that lies at the left end of its dial and has never so much as trembled.")
P("ts_bars_x", 30, 71, name="Busbars", solid=True) if 0 else None
m.meta["dam"] = {"rotors": [dict(x=x + 2.5, y=58.5, h=2.62, r=.78, spokes=6, speed=s, line=61.2, **{"if": "not flag('kw_drowned')"}) for x, s in ((28, 2.7), (41, 3.0), (54, 2.3))]}
# ---------------------------------------------------------------- people
WARD = "not flag('kw_ruhl') and not flag('kw_drowned')"
A("kw_ottla", 9, 7, id="kw_ottla", face=6, **{"if": WARD + " and not flag('kw_truth')"}); A("kw_toni", 19, 9, id="kw_toni", face=6, **{"if": WARD}); A("kw_balz", 52, 65, id="kw_balz", face=6, **{"if": "not flag('kw_drowned')"}); A("kw_vreni", 107, 22, id="kw_vreni", face=2, **{"if": WARD + " and not flag('kw_truth')"})
A("kw_ruhl", 9, 7, id="kw_ruhl_in", face=6, **{"if": "flag('kw_ruhl') and day() % 2 == 0"}); A("kw_soldier", 18, 9, id="kw_in0", face=2, **{"if": "flag('kw_ruhl')"}); A("kw_soldier", 47, 68, id="kw_in1", face=2, **{"if": "flag('kw_ruhl')"})
m.validate(); m.save()
