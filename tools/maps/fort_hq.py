"""The last level of Fort Letzte Wacht (Bunker 02), made by hand: the operations room of the southern line, the briefing for empty chairs, the corridor of the cradles. Lair of boss_commander.
Run: python tools/maps/fort_hq.py      -> data/maps/fort_hq.json
It is no place of its own: the levels above are generated, and Sites.build_level() puts this one in as the deepest (data/sites.json "hand_levels"). It gives the
level its id and ties the stair to the level above; Bunkers.fit() digs the strongroom below the last row, as on every deepest level.
Furniture: tools/art_lairs.py."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kladivo_works import level, room, enclose, door, say, txt, fixture, snap, LAMP_COLD, LAMP_WARM, LAMP_RED
from hollow_court import ALWAYS

GREEN = dict(color="#8cffb0", r=3.5, e=.55, flicker=.08, z=1.1)
CRADLE = dict(color="#ff5a3c", r=2.2, e=.5, flicker=.03, z=2.4)
TABLE = dict(color="#ffe6b0", r=6, e=1.05, flicker=.02, z=1.9)


def build():
    m = level("fort_hq", "Fort Letzte Wacht, Level 5", 72, 56, "bunker", "bavarian_dead_zone", music="dungeon_deep", amb="bunker_hum", ambient=[.43, .45, .46], dark=12, spawn_face=7,
              first_enter=[txt("Level 5, Operations", "No dust. That is the first thing. Four levels of dust above you, and down here the floor has been polished this morning.\n\nA line is painted on the concrete: KEEP RIGHT. Boots have worn it through on the right hand side, one pair of boots, for a hundred and twenty-four years.\n\nFrom somewhere ahead a dry voice reads out grid references, waits, and says that it is good, and to carry on.")])
    # ---- rooms: the long corridor first, everything opens from it
    room(m, 17, 6, 22, 52, "concrete")                # the corridor
    room(m, 24, 6, 50, 26, "tiles_dark")              # operations room
    room(m, 23, 28, 50, 31, "metal_plate")            # the corridor of the cradles
    room(m, 24, 33, 41, 47, "wood_planks")            # briefing room
    room(m, 43, 33, 55, 45, "carpet_red")             # the General's quarters
    room(m, 52, 6, 68, 20, "concrete")                # barrack room
    room(m, 52, 22, 68, 31, "concrete")               # armoury
    room(m, 4, 6, 15, 15, "tiles_clinic")             # medical
    room(m, 4, 17, 15, 27, "metal_plate")             # power
    room(m, 4, 29, 15, 39, "tiles_dark")              # orderly room
    room(m, 4, 41, 15, 52, "concrete")                # guard room, with the stair
    for x in range(34, 39):
        for y in range(18, 27): m.fl[y][x] = "carpet_red"
    enclose(m, 90)
    door(m, 16, 47, "metal", name="Guard room", desc="GUARD ROOM. SHOW PAPERS.")
    door(m, 16, 34, "wood", name="Orderly room", desc="ORDERLY ROOM. ALL FORMS IN TRIPLICATE.")
    door(m, 16, 22, "metal", name="Plant room", desc="PLANT. DANGER OF DEATH. Somebody has added: STILL.")
    door(m, 16, 11, "metal", name="Medical", desc="MEDICAL. ONE PATIENT.")
    door(m, 36, 27, "blast", name="Operations room", desc="OPERATIONS. Knock, and wait. The paint is worn away at the height of a knuckle.")
    door(m, 23, 16, "metal", name="Staff door", desc="STAFF. The officers of the watch went in here. The list of their names has been painted over, one line at a time.")
    door(m, 23, 40, "wood", name="Briefing room", desc="BRIEFING 06:00. BE SEATED BY 05:55.")
    door(m, 48, 32, "wood", floor="carpet_red", lock=45, name="The General's quarters", desc="G.O.C. The brass has been polished until the letters went.")
    door(m, 51, 29, "metal", name="Armoury", desc="ARMOURY. The cage is open. Nobody is left who would take anything.")
    door(m, 60, 21, "metal", name="Barrack room", desc="BARRACK ROOM 1. QUIET AFTER 22:00.")
    # ---- guard room: the stair comes down here
    m.prop("stairs_up", 5, 42, id="dg_up", name="Stairs up", to="map:s_fort_letzte_wacht:entrance", desc="Back up to level 4.")
    m.spawn("default", 7, 45); m.spawn("from_up", 7, 45); m.spawn("from_down", 36, 22)
    m.prop("desk", 12, 43, name="Guard desk", text="The guard book. Every page is ruled by hand, every line is signed.\n\n'06:00 Relieved by: Stahl. 14:00 Relieved by: Stahl. 22:00 Relieved by: Stahl.'\n\nIt goes back further than you care to turn."); m.prop("chair", 12, 42, view=True, solid=False)
    m.prop("f_locker_green", 9, 41); m.prop("bench", 10, 52, name="Bench"); m.prop("lamp_bunker", 15, 41, light=dict(LAMP_COLD)); m.prop("sandbags", 13, 49, name="Sandbags", desc="Filled with sand. He had them counted.")
    m.prop("notice_board", 7, 41, name="Orders of the day", text="ORDERS OF THE DAY\n\n1. The line will be held.\n2. Boots.\n3. The calendar clerk is to report to me. (Every morning. He has been dead since 2081.)\n\nStahl, Gen.")
    # ---- the corridor
    for y in (8, 20, 31, 44): m.prop("lamp_bunker", 17, y, light=dict(LAMP_COLD))
    m.prop("pipe_cluster", 18, 6); m.prop("vent", 21, 6)
    m.prop("sandbags", 20, 27, name="Second line", desc="Sandbags, chest high, with a gap one man wide. This is the second line. There is no third."); m.container("footlocker", 17, 51, loot="bk_supply_t5", lock=25, name="Ready box")
    # ---- medical: one patient
    fixture(m, "boss_commander", "lw_medical", 8, 6, piece="bo_medplant_x", lit=ALWAYS, light=dict(GREEN, r=4.5, e=.8))
    m.prop("operating_table", 8, 11, name="The table", desc="The straps are worn. It is laid with a clean sheet. There is a mirror above it, tilted so that the patient can see what is being done, and do it.")
    m.container("medical_cabinet", 12, 6, loot="bk_med_t5", lock=35, name="Dispensary", desc="Two shelves of brown glass with his name on them, and one shelf with nobody's."); m.prop("lamp_floor", 11, 10, light=dict(LAMP_COLD)); m.prop("sink", 4, 8, face="e") ; m.prop("bed_hospital", 5, 13, name="Bed", desc="Made so tightly that a coin would jump on it.")
    m.prop("w_crate_wood", 14, 14, name="A crate of left hands", desc="Six left hands, steel, packed in straw, each with a label and a signature. One space in the straw is empty.")
    # ---- power
    fixture(m, "boss_commander", "lw_power", 8, 17, piece="bo_mainswitch_x", lit=ALWAYS, light=dict(LAMP_RED, r=3.5, e=.5))
    m.prop("generator", 5, 21, name="Number one generator", desc="Running. It has been running for a hundred and twenty-four years, and somebody has oiled it every day of them."); m.prop("generator", 9, 23, name="Number two generator", desc="Taken apart to keep number one alive. The parts are laid out in order on a cloth.")
    m.prop("transformer", 12, 17); m.prop("f_tool_cabinet", 4, 25, face="e", name="Tool cabinet"); m.prop("lamp_bunker", 15, 18, light=dict(LAMP_COLD)); m.prop("barrel", 14, 26); m.prop("barrel", 15, 26)
    # ---- orderly room: every form the old army ever printed
    for x in (5, 8, 11): m.prop("bo_forms_x", x, 29, name="Pigeonholes", desc="Every form the old army ever printed, in order. K-1, Order of Relief, is empty. It has a little lamp over it.")
    fixture(m, "boss_commander", "lw_orderly_desk", 9, 33); m.prop("chair", 9, 34, view=True, solid=False, name="The adjutant's chair"); m.prop("rg_files", 4, 32, face="e") ; m.prop("rg_files", 4, 34, face="e"); m.container("f_desk_metal", 12, 36, items=[["junk_forms", 4], ["junk_stamp", 1]], name="Clerk's desk", desc="Forms, a rubber stamp, an ink pad he keeps wet."); m.prop("chair", 12, 37, view=True, solid=False)
    m.prop("lamp_floor", 14, 29, light=dict(LAMP_WARM))
    # ---- the corridor of the cradles: his sentries stand in the wall until they are called
    for i, x in enumerate((24, 27, 30, 33, 39, 42, 45)): m.prop("bo_cradle_x", x, 28, name="Cradle %d" % (i + 1), desc="A niche of steel, two clamps, one cable as thick as a wrist. " + ("It is empty, and warm." if i % 3 else "A sentry unit stands in it with its head down. A lamp on its chest goes on and off, slowly, like breath."), lit=ALWAYS, light=dict(CRADLE))
    m.prop("lamp_bunker", 49, 28, light=dict(LAMP_COLD))
    for x in (30, 42): m.prop("sandbags", x, 31, name="Sandbags")
    # ---- operations: the table, the walls of maps, the desks of a staff that is not there
    m.prop("bo_maptable_x", 34, 14, id="lw_table", name="The southern line", lit=ALWAYS, light=dict(TABLE), desc="The front as he knows it, in plaster and paint. Every morning he moves the little flags to where they were.",
           text="The southern line, spring 2073. Rivers, heights, four hundred metres of wire. Small flags: his in white, theirs in red.\n\nThe red ones have never moved. Where the town of Eisenheim ought to be he has put a question mark, in pencil, and has gone over it every day until it wore through the plaster.")
    m.actor("boss_commander", 36, 12, id="lw_commander", face=2)
    for x, k in ((26, "a"), (31, "b"), (38, "a"), (43, "b")): m.prop("bo_mapwall_%s_x" % k, x, 6, name="Map of the front", desc="Pins, tape, pencilled arrows. All of them point at us.", lit=ALWAYS, lint=False)
    for x in (30, 42): m.prop("bo_flag", x, 6, name="The old colours", desc="A flag of a state that is not on any map outside this room.")
    m.light(28, 8, color="#ffe9c0", r=6, e=.8, z=2.6); m.light(45, 8, color="#ffe9c0", r=6, e=.8, z=2.6); m.light(36, 23, color="#cfe0e8", r=9, e=.8, z=3.0); m.light(30, 14, color="#cfe0e8", r=7, e=.5, z=3.0); m.light(44, 15, color="#cfe0e8", r=7, e=.5, z=3.0)
    fixture(m, "boss_commander", "lw_signals_desk", 48, 9, face="w"); m.prop("chair", 47, 9, view=True, solid=False, name="The signaller's chair")
    for y in (9, 12): m.prop("console", 24, y, face="e", name="Fire control", lit=ALWAYS, light=dict(GREEN), desc="Batteries 1 to 9. Seven of them answer."); m.prop("chair", 26, y, view=True, solid=False, name="Gunner's chair", desc="Pushed in. There is a name on the back, and the name is crossed out.")
    for i, y in enumerate((19, 22)): m.prop("bo_cradle_y", 24, y, name="Guard cradle %d" % (i + 1), desc="The General's own guard. It stands where it can see the door.", lit=ALWAYS, light=dict(CRADLE))
    for x in (31, 40): m.prop("sandbags", x, 24, name="Sandbags", desc="Inside a room. He has thought about the door.")
    for x, y in ((29, 17), (44, 17)): m.prop("f_desk_metal", x, y, name="Staff desk", desc="A blotter, a pencil, a cup. The cup has been washed every day."); m.prop("chair", x, y + 1, view=True, solid=False, name="Staff chair")
    m.prop("rg_files", 49, 13, face="w"); m.prop("rg_files", 49, 16, face="w"); m.prop("lamp_bunker", 50, 22, light=dict(LAMP_COLD))
    m.trigger("dg_boss_warn", 34, 28, 5, 2, [say("Behind this door somebody is reading the day to an empty room. If you mean to go in, this is the moment to load, to bandage and to think.", "quest")])
    # ---- the briefing, for empty chairs
    m.prop("bo_mapwall_b_x", 30, 33, name="Situation", desc="SITUATION: UNCHANGED. The chalk has been rubbed out and written again in the same place so often that it has worn a hollow.", lit=ALWAYS, light=dict(LAMP_WARM, r=5, e=.8)); m.prop("bo_lectern", 35, 35, name="Lectern", lore="bs_commander", desc="His notes for today. They are yesterday's notes.",
           text="BRIEFING, 06:00.\n\n'Gentlemen. The position is unchanged. I am obliged to you all for your patience. Questions?'\n\nAfter 'Questions?' he has written: (wait).")
    for x in (26, 38): m.prop("bo_flag", x, 33, name="The old colours")
    for y in (38, 40, 42, 44):
        for x in (26, 35): m.prop("bo_chairs_x", x, y, name="Briefing chairs", see_through=True, desc=("A name is stencilled on every back. On every seat lies a sheet with today's date, or what he takes for it." if y < 42 else "The back rows. The names here are first names only. Those were the sons."))
    m.light(33, 40, color="#ffdca8", r=10, e=1.0, z=3.0); m.prop("counter", 39, 46, name="Coffee", desc="Twenty cups, upside down, on a cloth. One has been used.")
    # ---- the General's quarters: one bed, one plate, a piano nobody has tuned
    m.prop("bed", 52, 33, name="Camp bed", desc="A soldier's bed. He had a better one and gave it to the sick bay in 2075."); m.container("f_wardrobe", 50, 33, items=[["val_medal", 2], ["val_watch", 1], ["junk_boots", 1]], lock=30, name="Wardrobe", desc="Nine tunics. Each one is a little wider in the shoulder than the last, to let the metal in.")
    m.prop("bo_piano_y", 44, 40, name="Piano", desc="He had lessons as a boy. The steel hand has cracked four of the keys.", see_through=True); m.prop("desk", 52, 41, name="His desk", use=["xp(60)"], text="A letter, begun on good paper in a good hand:\n\n'My dear Hanna, the line is holding and I shall be home as soon as I am relieved.'\n\nThe same letter lies underneath, and under that. The drawer is full of them. In the oldest one the ink is blue.")
    m.prop("rg_chair_chief", 52, 42, view=True, solid=False, name="His chair"); m.prop("f_table_round", 49, 37, name="Dinner", desc="One plate, one glass, one knife, no fork. The fork went when the hand did."); m.prop("chair", 50, 37, view=True, solid=False)
    m.container("safe", 55, 35, face="w", items=[["coin", 260], ["val_silver", 2], ["ammo_core", 8]], lock=65, name="The General's safe", desc="The combination is a birthday, and not his."); m.prop("lamp_floor", 55, 39, light=dict(LAMP_WARM, e=1.0)); m.prop("rg_files", 43, 35, face="e", name="His books", desc="Regulations, all of them, and one novel. The novel has been read."); m.prop("lamp_floor", 45, 33, light=dict(LAMP_WARM))
    # ---- barrack room: twelve beds, made every morning
    for i, x in enumerate((53, 57, 61, 65)):
        for y in (7, 12, 17): m.prop("bunk", x, y, name="Bunk", desc="Made. The blanket is folded to a hand's breadth. " + ("There is a photograph under the pillow, and no face left on it." if (i + y) % 3 == 0 else "A name on a brass plate: " + ("Lindner", "Vogt", "Hase", "Brandl", "Ebner", "Kranz", "Petri", "Sauer", "Wieland", "Roth", "Maurer", "Fink")[(i * 3 + y // 5) % 12] + "."))
    for i, x in enumerate((55, 59, 63)): m.container("footlocker", x, 7, loot="bk_supply_t5", lock=20, name="Footlocker")
    for x in (56, 64): m.prop("lamp_bunker", x, 6, light=dict(LAMP_COLD))
    # ---- armoury
    for x in (54, 58): m.prop("mk_guns_x", x, 22, name="Issue counter", desc="Rifles, laid out and oiled. Every rifle has a name on a tag, and a row of dates where he has cleaned it.", lint=False)
    m.container("w_ammo_box", 62, 22, loot="bk_ammo_t5", lock=40, name="Ammunition"); m.container("crate_large", 64, 22, loot="bk_arms_t5", lock=55, name="Arms chest", desc="ISSUE ONLY AGAINST SIGNATURE. The pen hangs on a string."); m.prop("f_table_trestle", 57, 27, name="Cleaning table", desc="A rifle in eleven parts on a white cloth."); m.prop("bench", 57, 29)
    m.prop("crate", 66, 29, r=1); m.prop("crate", 67, 29); m.prop("crate", 67, 28); [m.prop("f_locker_green", 52, y, face="e", name="Rifle locker", desc="A name on a card, a rifle, a cleaning rod. The card has been written out again every time the ink went.") for y in (23, 24, 25, 26)]; m.prop("lamp_bunker", 67, 22, light=dict(LAMP_COLD))
    # ---- what is still on duty. The bed-makers are Hollows: it was they who were the sons
    for i, (tpl, x, y, f) in enumerate((("hollow_usher", 19, 38, 6), ("secbot_patrol", 20, 14, 2), ("hollow_usher", 59, 10, 2), ("hollow_usher", 63, 15, 4), ("hollow_usher", 55, 15, 0), ("combat_drone", 61, 26, 4), ("secbot_patrol", 46, 30, 4), ("hollow_usher", 11, 31, 2), ("hollow_usher", 29, 36, 2))):
        m.actor(tpl, x, y, id="lw_duty%d" % (i + 1), face=f)
    m.meta["boss"] = {"lw_commander": {"summon": snap(m, [(26, 20), (26, 23), (37, 29), (40, 29)])}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("fort_hq", "OK" if build() else "HAS PROBLEMS")
