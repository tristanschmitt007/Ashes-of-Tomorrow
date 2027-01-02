"""The Wet Casemates under Dijkfort Zeven (quest wc_steps).
Run: python tools/maps/drains_dijkfort.py            -> data/maps/drains_dijkfort.json
x 6-20, y 6-17 the guardroom; x 24-48, y 5-23 the wheel hall with two treadwheels and the sump (y 16-18); x 52-70, y 5-23 the engine hall with the beam pump;
x 6-20, y 26-46 the cells; x 24-48, y 27-46 the drowned magazine; x 52-70, y 27-48 the sluice chamber with the stairs to the dyke.
`wc_pump`: the beam pump runs. `wc_flood`: the sluice is open and the casemates are under water. `wc_bought`: the debts are paid. `wc_gone`: the treaders have left."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maps.drains import *
DRY, WET, STAY, GONE = "not flag('wc_flood')", "flag('wc_flood')", "not flag('wc_gone')", "flag('wc_gone')"

def build():
    m = drain("drains_dijkfort", "The Wet Casemates", 76, 54, "sunken_lowlands", ("The wet casemates", "Somewhere a wheel's turning. You can feel it in the steps before you hear it.\n\nDijkfort Zeven has never flooded. That's written over the gate, it's on the money, and every child there can say it. It lies two metres and a half below the sea."),
              water_look="sump", ambient=[.20, .23, .24])
    F2 = "concrete_cracked"; B = "concrete"
    m.mats = [(51, 4, 71, 24, "concrete"), (51, 26, 71, 49, "concrete")]
    room(m, 6, 6, 20, 17, "tiles_dark"); room(m, 24, 5, 48, 23, F2); room(m, 52, 5, 70, 23, B); room(m, 6, 26, 20, 46, F2); room(m, 24, 27, 48, 46, W); room(m, 52, 27, 70, 48, B)
    room(m, 24, 16, 70, 18, W); room(m, 49, 16, 51, 18, W); room(m, 26, 7, 33, 11, F2)
    for x in (34, 35, 60, 61): room(m, x, 16, x, 18, G)
    for x, y in ((21, 11), (22, 11), (23, 11), (12, 18), (12, 19), (12, 20), (12, 21), (12, 22), (12, 23), (12, 24), (12, 25), (49, 10), (50, 10), (51, 10), (36, 24), (36, 25), (36, 26), (61, 24), (61, 25), (61, 26), (21, 36), (22, 36), (23, 36), (49, 40), (50, 40), (51, 40)): room(m, x, y, x, y, F2)
    room(m, 36, 27, 37, 46, G); room(m, 24, 36, 48, 37, G); room(m, 24, 44, 30, 46, F2); room(m, 42, 28, 48, 31, F2); room(m, 44, 32, 45, 35, G); room(m, 27, 38, 28, 43, G); room(m, 44, 38, 45, 40, G); room(m, 46, 40, 48, 40, G)
    room(m, 56, 33, 66, 39, W); room(m, 66, 35, 69, 37, W)
    for x, y in ((21, 11), (50, 10), (12, 25), (22, 36), (36, 25), (50, 40), (61, 25)): room(m, x, y, x, y, F2)
    enclose(m)
    flood = [(24, 11, 25, 5), (38, 19, 10, 5), (6, 30, 15, 12), (52, 19, 12, 5), (14, 26, 7, 4), (52, 40, 10, 5), (24, 19, 8, 5)]
    m.meta["patches"] = [dict(x=x, y=y, w=w, h=h, floor="water", **{"if": WET}) for x, y, w, h in flood]; m.meta["drowns"] = True
    # ---------------- the guardroom
    up(m, 8, 6, "map:s_dijkfort_zeven:under", "Ladder to the parade ground", "It says ENGINE ROOM on the lid, upstairs.")
    m.prop("f_desk_metal", 13, 9, name="Overseer's desk", desc="A lamp, a pipe, and a wooden box with a pendulum on it that goes *tock*. Forty to the minute."); m.prop("w_desk_lamp", 14, 9, solid=False, name="Lamp", light=dict(color="#ffd9a0", r=6, e=1.3, flicker=0, z=1.2, always=True)); m.prop("chair", 13, 10, solid=False)
    m.prop("f_lockers_red", 17, 6, 1, name="Lockers", container={"loot": "locker"}); m.prop("bunk", 6, 13, 1, name="Bunk"); m.prop("stove", 6, 10, 1, name="Stove", light=dict(color="#ff9a4a", r=5, e=1.0, flicker=.2, z=1.0, always=True)); m.prop("f_table_round", 17, 14, name="Table", desc="Cards, and a saucer with matches in it. They play for matches, since nobody down here is allowed any.")
    m.prop("notice_board", 10, 6, id="wc_board", name="Notice", text="TREADWHEEL DUTY\n\nFour hours on, four hours off. Forty steps a minute. Thirty-eight is too few: see the marks on the wall.\n\nIN THE TOWN WE SAY: THE ENGINE. In the town we say: it's running nicely, thank you.\n\nBeam pump out of order since 9.11.88. Valve ordered. (Crossed out: Valve too dear.)", use=["set_flag('wc_read')"], desc="Typed, and signed by the commandant.")
    m.prop("shelf", 15, 6, id="wc_papers", name="Debt papers", text="Eleven folders. Inside: a loaf not paid for. A window broken. Two months' rent. Somebody's brother's window.\n\nEach has a sum on the front, and beneath it, every month, a new sum, for bread and lodging. They all get bigger.", use=["set_flag('wc_papers')"], desc="Eleven grey folders, very neat.")
    lamps(m, [(12, 6), (20, 9)], light=dict(OIL, r=7, e=1.3), name="Lamp", desc="Oil. There's no current down here. There's only steps."); m.door(21, 11, "metal", name="Wheel hall", desc="It trembles a little, forty times a minute."); m.zone("wc_guard", 6, 6, 15, 12, name="Guardroom", indoor=True)
    # ---------------- the wheel hall
    for i, x in enumerate((27, 37)): m.prop("dr_wheel_x", x, 8, id="wc_wheel%d" % i, name="Treadwheel", desc="Like the thing in a mouse's cage, if the mouse were four people. The treads are worn through in the middle, and have been turned round, and are worn through on the other side.")
    for x in (26, 30, 34, 38, 42): m.prop("dr_main_x", x, 14, name="Rising main", desc="It goes up the wall and out over the dyke, and every time the wheel comes round it shudders.")
    for i, (x, y) in enumerate(((43, 5), (46, 5))): m.prop("bench", x, y, solid=False, name="Bench", desc="Four hours off.")
    m.prop("w_barrel_stove", 47, 12, name="Stove", light=dict(color="#ff9a4a", r=5, e=1.0, flicker=.25, z=.8, always=True)); m.prop("barrel", 45, 21, name="Water butt", desc="For drinking. It's got a mug on a chain."); m.prop("notice_board", 33, 5, id="wc_marks", name="Marks on the wall", text="A row of white strokes on the brick, with dates. Each is a little higher than the last.\n\nBeside the highest, at the height of a child's head, it says: *Eleven minutes. Jaap had cramp.*", use=["set_flag('wc_marks')"], desc="Strokes of whitewash, with dates.")
    lamps(m, [(25, 6), (36, 6), (48, 9), (30, 21), (40, 21)], light=dict(OIL, r=8, e=1.5), name="Lamp", desc="Oil."); [m.light(x, y, **dict(OIL, r=7, e=1.25, z=2.2)) for x, y in ((29, 12), (39, 12), (45, 9))]; m.zone("wc_hall", 24, 5, 25, 19, name="Wheel hall", indoor=True)
    m.trigger("wc_hear", 24, 9, 3, 6, [say("The wheels are going round. There are people in them. None of them looks up, because then you miss the step.")], **{"if": STAY})
    # ---------------- the engine hall
    m.prop("dr_pump_x", 57, 9, id="wc_engine", name="Beam pump", dialogue="wc_engine", desc="Green iron, taller than you are, and not a speck of dust on it. Somebody's kept it polished for nine years. It doesn't go."); m.prop("dr_pump_x", 63, 9, name="Beam pump, second half", desc="It's waiting for the first half."); m.prop("dr_main_x", 56, 14, name="Rising main"); m.prop("dr_main_x", 62, 14, name="Rising main")
    m.prop("generator", 53, 6, name="Boiler"); m.prop("f_workbench", 66, 6, name="Fitter's bench", container={"loot": "toolbox"}); m.prop("crate", 69, 12, name="Crate", container={"loot": "toolbox"}); m.prop("sack_pile", 54, 21, name="Coal", desc="Nine years' dust on it, and under the dust it's still coal.")
    lamps(m, [(56, 6), (68, 15), (58, 21)], light=dict(DEAD, r=8, e=1.5, flicker=.25), name="Lamp"); [m.light(x, y, **dict(DEAD, r=7.5, e=1.3, flicker=.1)) for x, y in ((58, 11), (64, 11))]; m.zone("wc_engineh", 52, 5, 19, 19, name="Engine hall", indoor=True); m.door(50, 10, "metal", name="Engine hall", desc="THE ENGINE. Visitors are brought as far as this door, on feast days, and may put their ear to it. What they hear's the wheel.")
    # ---------------- the cells
    for i, y in enumerate((28, 32, 36, 40, 44)): m.prop("bunk", 6, y, 1, name="Bunk", desc="The mattress has a hollow in it for somebody who sleeps on one side, with their knees up."); i < 4 and m.prop("bunk", 18, y + 1, 1, name="Bunk")
    m.prop("f_table_trestle_r", 12, 36, name="Table", desc="Somebody's carved a windmill into it, and a cow, and a cow."); m.prop("bench", 12, 37, solid=False); m.prop("barrel", 20, 44, name="Bucket"); m.prop("notice_board", 15, 26, name="Scratched into the wall", text="Strokes. Not days: steps. Somebody's been counting, in thousands, along the whole wall, round the corner, and back along the bottom.\n\nThe last entry says: *That makes Amsterdam, there and back, twice. H.*", desc="The whole wall's full.")
    m.door(12, 25, "grate", name="Cells", desc="It isn't locked. Where would they go?"); lamps(m, [(10, 26), (20, 34), (10, 46)], light=dict(OIL, r=6, e=1.1), name="Lamp"); m.zone("wc_cells", 6, 26, 15, 21, name="Cells", indoor=True)
    # ---------------- the magazine
    m.door(22, 36, "metal", name="Old magazine", desc="POWDER. NO NAILED BOOTS. Cold air comes through under it, and the smell of the sea."); m.door(36, 25, "metal", name="Old magazine", desc="POWDER. NO NAILED BOOTS.")
    for i, (x, y) in enumerate(((26, 29), (30, 30), (31, 41), (40, 43), (41, 34))): m.prop("barrel" if i % 2 else "crate", x, y, name="Floating barrel" if i % 2 else "Floating crate", desc="It turns round, slowly, and shows you its other side.")
    m.prop("w_chest_locked", 46, 29, id="wc_chest", name="Spares chest", container={"items": [["wc_valve", 1], ["machine_oil", 1]], "lock": 35}, desc="BEAM PUMP, SPARES. It's been standing here, dry, on the only dry piece of floor, for nine years. Somebody said it was lost."); m.prop("w_crate_wood", 25, 45, name="Powder crate", container={"items": [["dynamite", 2]]}, desc="NO SPARKS. NO NAILED BOOTS. NO HENK."); m.prop("bone_pile", 29, 46, name="Somebody who looked for the valve", container={"items": [["lockpick", 2], ["coin", 31]]}, desc="A fitter, by the apron. He was nine years early, or nine years late.")
    m.actor("tunnel_lurker", 44, 29, id="wc_lurk1", face=4); m.actor("tunnel_lurker", 29, 44, id="wc_lurk2", face=6); lamps(m, [(48, 28), (24, 44)], light=dict(DEAD, r=5, e=.9), name="Lamp"); m.zone("wc_mag", 24, 27, 25, 20, name="Old magazine", indoor=True)
    m.trigger("wc_deep", 36, 27, 2, 6, [say("The gratings lie just above the water. It's black, and so clear that you can see the floor of the magazine, three metres down, with everything still standing where it stood.")])
    # ---------------- the sluice
    m.prop("valve_wheel", 61, 29, id="wc_sluice", name="Sluice wheel", dialogue="wc_sluice", desc="Behind it's a gate, and behind the gate's the sea. It's been painted shut. Eleven coats."); m.prop("lever_panel", 60, 29, name="Gauge", desc="OUTSIDE: 2.41. INSIDE: 0. Both needles have been polished."); m.prop("pipe_cluster", 62, 29, solid=True, name="Pipes")
    m.prop("sw_bars", 66, 35, 1, name="Bars"); m.prop("sw_bars", 66, 36, 1, name="Bars"); m.prop("sw_bars", 66, 37, 1, name="Bars"); m.prop("rubble_pile", 54, 46, name="Brick"); m.prop("sandbags", 56, 31, name="Sandbags", desc="For the day when it happens. They're about a metre short."); m.prop("sandbags", 65, 31, name="Sandbags")
    m.prop("stairs_up", 69, 27, to="map:s_dijkfort_zeven:from_world", name="Stairs to the dyke", desc="Sixty-one steps. At the forty-first you're level with the sea."); m.light(69, 29, **DAY); lamps(m, [(54, 28), (65, 28), (54, 41), (66, 46)], light=dict(DEAD, r=6, e=1.05), name="Lamp"); m.zone("wc_sluiceh", 52, 27, 19, 22, name="Sluice chamber", indoor=True); m.door(50, 40, "metal", name="Sluice chamber", lock=30, desc="NOT TO BE OPENED. Somebody's hung a little wooden shoe on the handle, for luck."); m.door(61, 25, "metal", name="Sluice chamber", lock=30, desc="NOT TO BE OPENED.")
    # ---------------- people
    T = {"if": STAY}
    for i, (x, y, f) in enumerate(((28, 11, 6), (30, 11, 6), (38, 11, 6), (40, 11, 6), (43, 8, 2), (46, 8, 4), (11, 40, 6), (16, 30, 2))): m.actor("wc_t%d" % (i % 4), x, y, id="wc_tr%d" % i, face=f, **T)
    m.actor("wc_hille", 44, 7, id="wc_hille", face=2, **T); m.actor("wc_ruurd", 15, 11, id="wc_ruurd", face=2, **{"if": DRY}); m.actor("wc_guard", 25, 13, id="wc_guard", face=7, **{"if": DRY}); m.actor("wc_guard", 10, 14, id="wc_guard2", face=7, **{"if": DRY})
    m.meta["voices"] = [{"id": "wc_creak", "sfx": "dr_tread", "x": 33, "y": 10, "db": -6, "fall": .7, "reach": 44, "wall": 6, "gap": [0, .05], "if": STAY}, {"id": "wc_beat", "sfx": "dr_beam", "x": 60, "y": 10, "db": -6, "fall": .7, "reach": 44, "wall": 6, "gap": [0, .05], "if": "flag('wc_pump') and not flag('wc_flood')"}]
    masonry(m, skip=((24, 27, 48, 46),)); dirt(m, 30, only=(F2, B))
    m.spawns = {"default": [9, 8], "ladder": [9, 8], "hall": [34, 20], "engine": [60, 12], "river": [68, 31]}
    return m

if __name__ == "__main__":
    build().save()
