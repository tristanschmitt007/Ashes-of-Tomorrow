"""Anlage Morgenrot, service levels B1 to B3 below Eisenheim (the first dungeon).
Run: python tools/maps/e2.py            -> data/maps/e2_b1.json, e2_b2.json, e2_b3.json
Rooms are carved as floor rectangles into a void map; enclose() then walls every void tile that touches floor.
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map


def level(id, name, w, h, mat, **meta):
    m = Map(id, name, w, h, floor="", outdoor=False, cutaway="all", region="iron_basin", weather=["clear"], **meta)
    m.mat = mat; m.mats = []
    return m

def room(m, x0, y0, x1, y1, floor):
    """Carve an interior rectangle (inclusive corners)."""
    m.fill(x0, y0, x1 - x0 + 1, y1 - y0 + 1, floor)

def enclose(m):
    for y in range(m.h):
        for x in range(m.w):
            if m.fl[y][x] != "": continue
            if any(m.inside(x + dx, y + dy) and m.fl[y + dy][x + dx] != "" for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                mat = m.mat
                for (a, b, c, d, mm) in m.mats:
                    if a <= x <= c and b <= y <= d: mat = mm
                m.wl[y][x] = mat

def door(m, x, y, type="metal", floor="concrete", **kw):
    m.fl[y][x] = floor
    return m.door(x, y, type, **kw)

def say(text, kind="info"):
    assert "'" not in text and '"' not in text, text
    return "say('%s', '%s')" % (text, kind)

def txt(title, text):
    assert "'" not in text and "'" not in title, text
    return "show_text('%s', '%s')" % (title, text.replace("\n", "\\n"))

LAMP_RED = dict(color="#ff5a40", r=4.5, e=.55, flicker=.25, z=2.2)
LAMP_COLD = dict(color="#bfe0ff", r=6, e=.7, flicker=.06, z=2.4)
GLOW_GREEN = dict(color="#5aff8a", r=3.5, e=.7, flicker=.12, z=1.0, always=True)


# ====================================================================================== B1: pump works
def b1():
    m = level("e2_b1", "Morgenrot B1: Pump Works", 48, 42, "concrete", music="dungeon_bunker", amb="cave_drips",
              ambient=[.24, .27, .31], dark=14, spawn_face=2,
              first_enter=[txt("Hatch E-2", "Forty rungs down, the air turns cold and tastes of wet iron.\n\nThe ladder ends in a concrete shaft. Somewhere ahead, big machines are standing still. The hatch above you was locked from this side, and the bolt was drawn back for you. Not long ago: the grease on it is fresh.\n\nNobody is here. But the dust on the floor has been walked flat by a great many feet."),
                           "quest_set('main_silence', 40)"])
    # ---- floors
    room(m, 4, 4, 8, 8, "concrete_cracked")            # ladder shaft
    room(m, 10, 3, 27, 14, "metal_plate")              # pump hall
    room(m, 10, 8, 27, 9, "metal_grate")
    room(m, 13, 16, 15, 26, "concrete_cracked")        # south corridor
    room(m, 11, 25, 34, 26, "concrete_cracked")        # long corridor
    room(m, 4, 17, 11, 23, "concrete")                 # workshop
    room(m, 17, 17, 24, 22, "tiles_dark")              # foreman's office
    room(m, 36, 20, 42, 27, "concrete")                # stairwell 2
    room(m, 29, 3, 43, 18, "water")                    # flooded gallery
    room(m, 29, 8, 38, 9, "metal_grate"); room(m, 37, 8, 38, 18, "metal_grate")
    room(m, 39, 10, 43, 16, "toxic")
    room(m, 4, 25, 9, 30, "metal_plate")               # service lift
    room(m, 31, 27, 31, 30, "rock")                    # crack into the rat cave
    room(m, 21, 30, 31, 35, "rock"); room(m, 19, 32, 29, 37, "rock"); room(m, 23, 36, 27, 39, "rock")
    m.mats.append((17, 27, 34, 41, "rock"))
    enclose(m)
    m.wall(25, 32, 26, 33, "rock")                     # a rock pillar in the cave
    # ---- doors
    door(m, 9, 6, "metal", open=True, name="Shaft door")
    door(m, 14, 15, "metal", name="Corridor door")
    door(m, 28, 8, "metal", floor="metal_grate", name="Gallery door", desc="GALLERY 1. A hand-painted addition: FLOODED. LIVE CABLE. USE CORRIDOR.")
    door(m, 12, 20, "metal", name="Workshop door")
    door(m, 16, 19, "metal", name="Office door", desc="FOREMAN. The name plate has been unscrewed.")
    door(m, 35, 25, "metal", key="e2_key_stair2", lock=30, id="e2_stair_door", name="Stair 2 door",
         desc="STAIR 2: REGISTRY. A magnetic bolt holds it. The override keyhole below the handle is older than the bolt.")
    door(m, 38, 19, "metal", floor="metal_grate", name="Gallery door")
    door(m, 10, 26, "metal", name="Lift room door")
    # ---- ladder shaft
    m.prop("ladder_up", 5, 5, to="map:eisenheim:from_hatch", name="Ladder to hatch E-2", desc="Forty rungs up to the pump house. The hatch is open now.")
    m.prop("lamp_bunker", 8, 4)
    m.prop("notice_board", 7, 8, name="Works notice", text="E-2 PUMP WORKS\n\nAuthorised water staff only.\nNo naked flame. No unaccompanied visitors.\nResidents are received at STAIR 2 and must be in possession of a number.\n\nUnderneath, in fresh grease pencil, in careful block capitals:\n\nTHANK YOU FOR WALKING. PLEASE DO NOT RUN.")
    m.trigger("e2_b1_line", 10, 5, 2, 4, [say("The dust in the hall is trodden into a narrow path, two abreast. Bare feet, boots, a walking stick. Nobody ran. Nobody turned round.", "quest")])
    # ---- pump hall
    for x in (12, 17, 22): m.prop("pipe_cluster", x, 4, name="Pump set", desc="A pump the size of a cart. Cold. The bearings were greased this week.")
    for x in (12, 17, 22): m.prop("pipe_cluster", x, 12, name="Pump set", desc="Stopped in mid-stroke. The pressure gauge has stuck where it stood.")
    m.prop("valve_wheel", 15, 4, name="Valve", desc="Chained open."); m.prop("valve_wheel", 20, 12, name="Valve", desc="Chained open.")
    m.prop("generator", 25, 12, name="Pump motor", desc="This is what the town heard through the floor. It ran until 03:17 and was then switched off. Switched off, not broken.")
    m.prop("transformer", 27, 3); m.prop("lamp_bunker", 11, 3); m.prop("lamp_bunker", 19, 6); m.prop("lamp_bunker", 26, 7, light=dict(LAMP_COLD))
    m.prop("lamp_bunker", 16, 14); m.prop("barrel", 10, 14); m.prop("barrel", 11, 14)
    m.container("crate", 27, 14, loot="e2_junk", name="Parts crate")
    for x, y in ((16, 10), (21, 7), (24, 10), (13, 6)): m.prop("water_puddle", x, y)
    m.prop("wall_clock_post", 23, 3, name="Works clock", desc="A railway clock on an iron post. 03:17. The second hand trembles and does not advance.")
    # ---- south corridor: the things people put down
    m.trigger("e2_b1_shoe", 13, 18, 3, 1, [say("A small shoe lies in the middle of the corridor. Left foot, a size for a child of six. The lace is still tied in a double bow. No blood, no scuffing: it was stepped out of, and nobody was allowed to stop for it.", "quest"), "give('e2_child_shoe', 1)", "lore('e2_orderly_line')"])
    m.light(14, 22, **LAMP_COLD)
    m.trigger("e2_b1_watch", 22, 25, 2, 2, [say("Something glints against the wall: a pocket watch on a broken chain, laid down rather than dropped. You know it. Old Brandt wound the tower clock by it for forty years.", "quest"), "give('e2_watch_brandt', 1)"])
    m.light(20, 25, **LAMP_COLD); m.light(30, 25, **LAMP_RED)
    # ---- workshop
    m.prop("workbench", 5, 17, name="Workbench", use=["window('crafting')"])
    m.container("locker", 4, 20, items=[["e2_crowbar", 1], ["duct_tape", 1], ["scrap_metal", 2]], name="Tool locker")
    m.container("shelf", 8, 17, items=[["lockpick", 1], ["wire", 2]], name="Fitter's shelf")
    m.container("crate_large", 10, 17, loot="e2_junk", name="Spares crate")
    m.prop("machine_press", 5, 23, name="Pipe press"); m.prop("lamp_bunker", 11, 23)
    m.actor("e2_rat", 8, 21, id="e2_rat_w1", wander=1); m.actor("e2_rat", 9, 19, id="e2_rat_w2", wander=1)
    # ---- foreman's office
    m.prop("desk_terminal", 18, 17, name="Works terminal", dialogue="e2_foreman", desc="The pump log. The screen has burned the same green page into itself for a hundred years.")
    m.container("desk", 22, 17, items=[["e2_key_stair2", 1], ["e2_doc_shiftlog", 1], ["coin", [6, 14]]], name="Foreman's desk")
    m.prop("chair", 19, 18, solid=False); m.prop("wall_clock_post", 24, 19, name="Office clock", desc="03:17. Of course.")
    m.container("safe", 17, 22, items=[["ammo_9mm", 14], ["stim", 1], ["coin", [20, 40]], ["bandage", 2]], lock=35, name="Office safe")
    m.container("locker", 24, 22, loot="e2_locker", name="Locker"); m.prop("lamp_bunker", 21, 22)
    # ---- stairwell 2
    m.prop("stairs_down", 41, 21, to="map:e2_b2:from_b1", name="Stair 2, down", desc="STAIR 2. REGISTRY. PLEASE HOLD THE HANDRAIL.")
    for x in (37, 38, 39, 40): m.prop("lamp_floor", x, 27, unlit=True, name="Lantern", desc="An Eisenheim storm lantern, set down against the wall with the others. The wick has been pinched out between two fingers.")
    m.prop("lamp_bunker", 42, 27)
    m.trigger("e2_b1_lanterns", 36, 22, 6, 5, [say("Four lanterns stand in a row by the stairs, put out and set down neatly. Whoever led them down here told them they would not need a light below.", "quest")])
    # ---- flooded gallery
    m.prop("pipe_cluster", 31, 12, 1, name="Sunken pipe"); m.prop("pipe_cluster", 34, 15, 1, name="Sunken pipe"); m.prop("pipe_cluster", 32, 4, name="Sunken pipe")
    m.light(33, 6, color="#5ad0c0", r=7, e=.6, flicker=.2, z=1.2); m.light(37, 14, color="#5ad0c0", r=6, e=.55, flicker=.25, z=1.2)
    m.light(31, 8, **LAMP_COLD); m.light(37, 10, **LAMP_COLD); m.light(31, 15, color="#4a90a8", r=7, e=.45, flicker=.15, z=1.0)
    m.prop("barrel_toxic", 43, 10); m.prop("barrel_toxic", 40, 16)
    m.container("footlocker", 43, 13, items=[["antirad", 1], ["ammo_9mm", [6, 10]], ["electronics", 1], ["coin", [5, 12]]], name="Drowned toolbox")
    m.trigger("e2_b1_cable_hit", 33, 8, 2, 2, [say("The grating is live. A cable has slipped off its tray and lies in the water under your boots.", "bad"), "sfx('spark')", "hurt(5)"],
              **{"if": "attr('PER') < 6 and not has_item('tool_kit') and not has_item('e2_crowbar')"})
    m.trigger("e2_b1_cable_seen", 32, 8, 1, 2, [say("A cable has slipped off its tray and lies in the water under the grating ahead. You hook it clear and walk on.", "good")],
              **{"if": "attr('PER') >= 6 or has_item('tool_kit') or has_item('e2_crowbar')"})
    m.trigger("e2_b1_sump", 39, 10, 5, 7, [say("You wade into the sump. The water is warm, which water down here should not be.", "bad"), "rads(25)"])
    m.actor("e2_beetle", 37, 13, id="e2_beetle_1", wander=1); m.actor("e2_beetle", 38, 16, id="e2_beetle_2", wander=1)
    # ---- rat cave behind the cracked wall
    for x, y in ((22, 31), (28, 34), (20, 36), (25, 38), (30, 31)): m.prop("mushroom_glow", x, y)
    m.prop("bone_pile", 23, 34); m.prop("bone_pile", 27, 31); m.prop("rubble_pile", 31, 34)
    m.light(24, 32, color="#6ad8a0", r=6, e=.35, flicker=.1, z=1.0); m.light(25, 37, color="#6ad8a0", r=5, e=.3, flicker=.1, z=1.0)
    m.prop("bone_pile", 21, 33, name="Old bones", text="A skeleton in the rags of a boiler suit, curled against the rock. It has been here since before the war ended. One hand still holds a stub of pencil.\n\nOn the rock beside it, in letters gone brown: IT SAYS WE ARE ALL ACCOUNTED FOR. I AM NOT GOING BACK UP TO BE ACCOUNTED FOR.")
    m.container("sack_pile", 20, 34, items=[["bandage", 2], ["ammo_9mm", [5, 9]], ["canned_food", 1], ["coin", [4, 10]]], name="Gnawed satchel")
    m.actor("e2_rat", 24, 34, id="e2_rat_c1", wander=1); m.actor("e2_rat", 22, 36, id="e2_rat_c2", wander=1); m.actor("e2_rat", 26, 37, id="e2_rat_c3", wander=1)
    # ---- service lift (shortcut from B3)
    m.prop("elevator", 5, 27, id="e2_lift_b1", see_through=True, name="Service lift", desc="SERVICE LIFT. EXPRESS B1 / B3. NO STOP AT REGISTRY.",
           req="flag('e2_lift_on')", req_fail="The cage is dark and the call button is dead. A plate reads: SERVICE LIFT. CALL FROM B3 ONLY.",
           use=[say("The cage drops through the dark with a long, patient groan."), "sfx('door_blast')", "goto_map('e2_b3', 'from_lift')"])
    m.prop("lamp_bunker", 9, 30, light=dict(LAMP_RED)); m.prop("fuse_box", 4, 25, name="Lift fuse box", desc="The fuses are good. The supply comes from below.")
    # ---- spawns
    m.spawn("default", 6, 6); m.spawn("from_top", 6, 6); m.spawn("from_b2", 40, 24); m.spawn("from_lift", 8, 27)
    m.seats((22, 18), name="Chair")
    return m.save()


# ====================================================================================== B2: registry
def b2():
    m = level("e2_b2", "Morgenrot B2: Registry", 50, 53, "bunker", music="dungeon_bunker", amb="bunker_hum",
              ambient=[.23, .24, .27], dark=12, spawn_face=4,
              first_enter=[say("The stairs end at a door with a brass plate: REGISTRY. PLEASE TAKE A NUMBER. The lights are on. Somewhere, very quietly, a public address system is playing a waltz.", "quest"),
                           "quest_set('main_silence', 50)"])
    # ---- floors
    room(m, 40, 3, 46, 8, "concrete")                  # stairwell 2
    room(m, 18, 3, 38, 16, "tiles_dark")               # waiting hall
    room(m, 6, 3, 16, 12, "tiles_dark")                # records office
    room(m, 27, 18, 29, 41, "concrete")                # spine corridor
    room(m, 14, 19, 25, 25, "concrete")                # filing A
    room(m, 14, 27, 25, 33, "concrete")                # filing C
    room(m, 16, 34, 16, 39, "metal_grate")             # ventilation duct (crawl way)
    room(m, 31, 20, 46, 22, "concrete")                # staff corridor
    room(m, 31, 24, 38, 31, "wood_planks")             # dormitory
    room(m, 40, 24, 46, 30, "carpet_red")              # supervisor
    room(m, 31, 34, 40, 38, "tiles_clinic")            # fitting room
    room(m, 23, 42, 33, 44, "metal_plate")             # checkpoint
    room(m, 12, 40, 21, 46, "metal_plate")             # lower access lock
    room(m, 35, 40, 40, 44, "concrete")                # security post
    room(m, 24, 46, 40, 50, "metal_grate")             # plant room
    enclose(m)
    # ---- doors
    door(m, 39, 6, "metal", name="Registry door")
    door(m, 17, 4, "metal", name="Records office", desc="RECORDS. STAFF. The door is not locked. Nothing down here is locked against the registered.")
    door(m, 28, 17, "metal", name="Corridor door")
    door(m, 26, 22, "metal", name="Filing A")
    door(m, 26, 30, "metal", name="Filing C")
    door(m, 30, 21, "wood", name="Staff quarters")
    door(m, 34, 23, "wood", name="Dormitory"); door(m, 43, 23, "wood", name="Supervisor", desc="DUTY SUPERVISOR. Knock and wait.")
    door(m, 30, 36, "metal", name="Fitting room")
    door(m, 22, 43, "blast", floor="metal_plate", id="e2_lock_door", lock=50, name="Lower access door",
         desc="LOWER ACCESS. A sliding door as thick as your arm is long. The indicator beside it is dark: NO SUPPLY. Below the indicator there is a mechanical lock, and beside the frame a manual release wheel.")
    door(m, 34, 43, "metal", name="Security post")
    door(m, 28, 45, "metal", floor="metal_plate", name="Plant room")
    # ---- stairwell
    m.prop("stairs_up", 45, 4, to="map:e2_b1:from_b2", name="Stair 2, up", desc="Back up to the pump works.")
    m.prop("lamp_bunker", 40, 3)
    # ---- waiting hall
    m.prop("printer_terminal", 37, 4, name="Ticket dispenser", dialogue="e2_ticket", desc="PLEASE TAKE A NUMBER. The paper roll is nearly full.")
    n = 0
    for y in (6, 9, 12):
        for x in (26, 29, 32, 35):
            n += 1
            d = {3: "Bench 03. A knitted cap, folded once, left on the seat.", 6: "Bench 06. Somebody has left a walking stick leaning here. Brandt had one like it.",
                 8: "Bench 08. The wood is still faintly warm, or you imagine it.", 11: "Bench 11. A rag doll sits upright in the middle of it, waiting its turn."}.get(n, "Bench %02d. Worn smooth by people waiting." % n)
            m.prop("bench", x, y, name="Bench %02d" % n, desc=d)
    for y in (5, 7, 9, 11, 13): m.prop("counter", 20, y, 1, name="Counter", desc="A service window. The blind is down. A card reads: THIS POSITION IS CLOSED. YOUR PATIENCE IS APPRECIATED.")
    m.prop("wall_clock_post", 29, 3, name="Hall clock", desc="03:17. Under it, a second, smaller dial counts something else. It reads 212.")
    m.prop("notice_board", 32, 3, name="Rules of the Registry", use=["lore('e2_registry_rules')"],
           text="RULES OF THE REGISTRY\n\n1. Take a number.\n2. Sit. You will be called.\n3. Persons without a number cannot be served.\n4. Staff areas are for staff. Show your badge to the patrol unit without being asked.\n5. Do not address the applicants in the gowns. They are waiting. They have been waiting for some time.\n6. Your absence will be noted.")
    m.prop("lamp_bunker", 23, 3); m.prop("lamp_bunker", 38, 15); m.prop("lamp_bunker", 30, 16); m.prop("lamp_bunker", 18, 16, light=dict(LAMP_COLD))
    m.light(28, 9, **LAMP_COLD); m.light(21, 9, **LAMP_COLD)
    for i, x in enumerate((21, 22, 23)): m.actor("hollow_clerk", x, 12, id="e2_h_queue%d" % (i + 1), face=4)
    m.trigger("e2_b2_hall", 36, 5, 3, 3, [say("Three figures in grey gowns stand in a queue at a closed counter. They do not turn. From the way they hold their heads you do not think they see much at all, unless you come close.", "quest")])
    # ---- records office
    m.prop("t_pc", 8, 3, name="Records terminal", dialogue="e2_records", desc="The registry's records terminal. The cursor is waiting for you in particular.", light=dict(GLOW_GREEN))
    for y in (6, 7, 8): m.prop("server_rack", 6, y, 1)
    m.container("shelf", 12, 3, loot="e2_files", name="Card index A to K"); m.container("shelf", 14, 3, items=[["e2_doc_intake", 1]], loot="e2_files", name="Card index L to Z")
    m.container("desk", 10, 8, items=[["coin", [8, 16]], ["painkiller", 1]], name="Clerk's desk"); m.prop("chair", 10, 9, solid=False)
    m.prop("lamp_bunker", 6, 12); m.prop("lamp_bunker", 16, 12)
    # ---- spine corridor
    m.light(28, 24, **LAMP_COLD); m.light(28, 33, **LAMP_COLD); m.light(28, 39, **LAMP_RED)
    # ---- filing A
    for x in (15, 17, 19, 21):
        for y in (19, 20, 24, 25): m.prop("shelf" if (x + y) % 3 else "shelf_empty", x, y, name="File shelf", desc="Dossiers, one per person, one person per page. Every page ends with the same stamp: ON FILE.")
    m.container("shelf", 23, 19, items=[["e2_doc_form12c", 1]], name="Complaints, pending")
    m.container("shelf", 23, 25, loot="e2_files", name="Stationery shelf")
    m.prop("lamp_bunker", 25, 25); m.actor("hollow_usher", 15, 22, id="e2_h_archivist", face=0)
    # ---- filing C and the loose grille
    for x in (15, 18, 20, 22):
        for y in (27, 28, 32): m.prop("shelf" if (x * y) % 4 else "shelf_empty", x, y, name="File shelf", desc="FILING C: CLOSED CASES. The newest folders are not dusty. There are 212 of them.")
    m.container("shelf", 24, 27, loot="e2_files", name="Closed cases, current"); m.prop("lamp_bunker", 25, 33)
    m.prop("vent", 16, 34, id="e2_vent", name="Ventilation grille", desc="A grille low in the wall behind the shelves. Cold air comes through it, and it rattles when you breathe on it.",
           req="has_item('tool_kit') or has_item('e2_crowbar') or attr('STR') >= 6", req_fail="The grille is rusted into its frame. With a crowbar or a tool kit, or a stronger back, it would come out.",
           use=[say("The grille comes out of the wall with a shriek. Behind it a duct runs south, big enough to crawl.", "good"), "sfx('door_metal')", "set_flag('e2_vent_open')", "set_prop('e2_vent', 'removed', true)"])
    # ---- staff quarters
    m.light(38, 21, **LAMP_COLD)
    for y in (24, 26, 28, 30): m.prop("bunk", 31, y, name="Bunk", desc="Made up tight enough to bounce a token on. Nobody has slept here in a century and the sheets are clean.")
    m.container("locker", 38, 24, face="-x", loot="e2_locker", name="Staff locker"); m.container("locker", 38, 25, loot="e2_locker", lock=25, name="Staff locker"); m.container("locker", 38, 26, loot="e2_locker", name="Staff locker")
    m.prop("table", 35, 31); m.prop("lamp_floor", 38, 31)
    m.actor("hollow_clerk", 34, 28, id="e2_h_dorm1", wander=1); m.actor("hollow_usher", 36, 29, id="e2_h_dorm2", wander=1)
    m.container("desk", 40, 24, items=[["e2_staff_badge", 1], ["e2_doc_engineer", 1], ["coin", [10, 20]]], name="Supervisor's desk")
    m.prop("chair", 40, 25, solid=False); m.prop("bed", 45, 30, name="Cot", desc="The blanket is folded at the foot. A registry gown lies on it, laid out for somebody.")
    m.container("safe", 46, 24, items=[["e2_keycard_sec", 1], ["coin", [30, 60]], ["stim", 1]], lock=45, name="Supervisor's safe")
    m.prop("wall_clock_post", 44, 24, name="Clock", desc="03:17."); m.prop("lamp_floor", 40, 30)
    m.prop("radio_set", 46, 27, name="Desk radio", desc="Tuned to the public address channel. The waltz again, and under it a calm voice reading numbers. It has reached two hundred and twelve and started over.")
    # ---- fitting room
    for x in (31, 32, 33, 34): m.prop("locker", x, 34, name="Gown locker", desc="Grey gowns on hangers, sorted by size. The smallest would fit a child of three.")
    m.prop("operating_table", 37, 38, name="Measuring couch", desc="A couch with a head clamp and a paper roll. The paper is fresh.")
    m.container("medical_cabinet", 40, 34, items=[["bandage", 2], ["painkiller", 1], ["antibiotics", 1]], lock=20, name="First aid cabinet")
    m.prop("notice_board", 35, 34, name="Fitting list", use=["lore('e2_hollows')"],
           text="FITTING AND INTAKE\n\nApplicants are measured, gowned and seated. An applicant who is called proceeds below.\n\nAn applicant who is NOT called within the service period remains an applicant. Staff are reminded that applicants who have waited beyond the service period may no longer respond to their names, and should be addressed by number, from a distance.\n\nRemedy: none on file.")
    m.prop("lamp_bunker", 31, 38); m.actor("hollow_clerk", 38, 36, id="e2_h_fit", wander=1)
    # ---- checkpoint and patrol unit
    m.actor("secbot_patrol", 28, 43, id="e2_secbot", team="e2_security", dialogue="e2_secbot", wander=2, face=6)
    cond = "alive('e2_secbot') and not flag('e2_bot_clear') and not flag('e2_bot_hostile')"
    m.trigger("e2_b2_check", 27, 41, 3, 1, ["dialogue('e2_secbot')"], once=False, **{"if": cond})
    m.trigger("e2_b2_trespass", 23, 42, 11, 3, [say("PATROL UNIT: You have entered a staff area without a badge. This has been noted. Please remain still.", "bad"), "sfx('alarm')", "set_flag('e2_bot_hostile')", "start_combat('e2_security')"], once=False, **{"if": cond})
    m.prop("valve_wheel", 23, 42, id="e2_release", name="Manual release", desc="MANUAL RELEASE. TWO PERSONS. The wheel has not been turned since it was painted.", once=True, used_text="The door has been cranked open.",
           req="attr('STR') >= 7 or (attr('STR') >= 5 and has_item('e2_crowbar'))", req_fail="You throw your weight on the wheel. It gives a finger's width and no more. This is a job for two people, or one very strong one, or a long lever.",
           use=[say("You haul the wheel round, hand over hand. Inside the wall something heavy unlatches and the door grinds back.", "good"), "sfx('door_blast')", "unlock('e2_lock_door')", "set_prop('e2_lock_door', 'open', true)", "xp(40)"])
    m.prop("lamp_bunker", 33, 42, light=dict(LAMP_RED)); m.light(25, 43, **LAMP_COLD)
    # ---- lower access lock (the way down)
    m.prop("stairs_down", 13, 42, to="map:e2_b3:from_b2", name="Stair 3, down", desc="STAIR 3. ANTECHAMBER. REGISTERED PERSONS ONLY BEYOND THIS POINT.")
    m.prop("lamp_bunker", 21, 40); m.prop("crate", 20, 46); m.prop("barrel", 21, 46)
    m.trigger("e2_b2_lock", 12, 40, 10, 7, ["quest_set('main_silence', 60)"])
    # ---- security post
    m.prop("console", 36, 40, name="Monitor desk", dialogue="e2_secpost", desc="Six screens. Five show empty corridors. The sixth shows something standing very still in a large room.")
    m.container("locker", 40, 40, items=[["ammo_9mm", 24], ["shotgun_sawn", 1], ["ammo_shells", 8], ["medkit", 1]], key="e2_keycard_sec", lock=40, name="Arms locker")
    m.container("desk", 36, 44, items=[["e2_doc_warden", 1], ["bandage", 2]], name="Duty desk"); m.prop("lamp_floor", 40, 44)
    # ---- plant room: valves, standby set, breakers
    m.prop("generator", 25, 46, id="e2_gen", name="Standby generator", desc="STANDBY SET 2. Water cooled. A brass plate: DO NOT START DRY.", once=True, used_text="The standby set is running. The floor hums with it.",
           req="flag('e2_v1_open') and flag('e2_v2_open')", req_fail="The starter turns the engine over twice. A red lamp comes on: COOLANT PRESSURE LOW. Two valve wheels on the pipe run beside it are closed.",
           use=[say("The engine catches, coughs black and settles into a steady beat. On the breaker panel a white lamp comes on: SUPPLY AVAILABLE.", "good"), "sfx('robot_servo')", "set_flag('e2_gen_on')", "xp(40)"])
    m.prop("valve_wheel", 30, 46, id="e2_v1", name="Valve: FEED", desc="FEED. Closed. Somebody has wired a card to it: RETURN FIRST. ALWAYS.", once=True, used_text="The FEED valve is open.",
           req="flag('e2_v2_open')", req_fail="You put your weight on the FEED wheel. The pipe bangs like a struck bell and the wheel kicks back against your hands: an airlock. The line has to be opened in the right order.",
           use=[say("The FEED valve opens. Water hammers down the line and the pressure needle climbs into the green.", "good"), "sfx('water_splash')", "set_flag('e2_v1_open')"])
    m.prop("valve_wheel", 32, 46, id="e2_v2", name="Valve: RETURN", desc="RETURN. Closed.", once=True, used_text="The RETURN valve is open.",
           use=[say("The RETURN valve opens stiffly. Somewhere below your feet, water begins to move."), "sfx('water_splash')", "set_flag('e2_v2_open')"])
    m.prop("pipe_cluster", 34, 46); m.prop("pipe_cluster", 37, 46); m.prop("transformer", 40, 46)
    m.prop("fuse_box", 40, 49, 1, name="Breaker panel", dialogue="e2_breakers", desc="Three breakers with engraved labels: LIGHTING. DOORS AND LOWER LOCK. PATROL CRADLE.")
    m.prop("lamp_bunker", 24, 50); m.prop("barrel", 39, 50); m.prop("barrel", 38, 50)
    m.prop("notice_board", 31, 50, name="Starting instructions", text="STANDBY SET 2: STARTING\n\n1. Open RETURN.\n2. Open FEED.\n3. Start engine.\n4. Close ONLY the breakers you need. The set carries two circuits, not three.\n\nSomebody has added in pencil: If the patrol unit is being difficult, it charges from circuit three. It does not like going hungry.")
    # ---- spawns
    m.spawn("default", 43, 6); m.spawn("from_b1", 43, 6); m.spawn("from_b3", 15, 43)
    m.seats((36, 43), name="Chair")
    return m.save()


# ====================================================================================== B3: antechamber
def b3():
    m = level("e2_b3", "Morgenrot B3: Antechamber", 46, 46, "bunker", music="dungeon_deep", amb="bunker_hum",
              ambient=[.23, .24, .29], dark=14, spawn_face=6,
              first_enter=[say("The last stair is longer than the others. At the bottom the walls are no longer concrete but something poured in one piece, and the air does not move at all.", "quest"),
                           "quest_set('main_silence', 70)"])
    # ---- floors
    room(m, 19, 38, 26, 42, "concrete")                # stair landing
    room(m, 16, 30, 29, 36, "tiles_dark")              # vestibule
    room(m, 7, 30, 14, 36, "metal_plate")              # service lift
    room(m, 31, 30, 38, 36, "tiles_clinic")            # sample store
    room(m, 9, 6, 36, 28, "metal_plate")               # the hall before the First Door
    room(m, 21, 6, 24, 28, "metal_grate")
    room(m, 9, 20, 36, 20, "tiles_clinic")             # the yellow line (pale tiles under amber floor lamps)
    room(m, 21, 5, 23, 5, "metal_plate")               # the door's threshold
    enclose(m)
    for x, y in ((14, 10), (30, 10), (14, 16), (30, 16), (14, 23), (30, 23)): m.wall(x, y, x + 1, y + 1, "bunker")
    # ---- doors
    door(m, 22, 37, "metal", name="Landing door")
    door(m, 22, 29, "blast", floor="metal_grate", open=True, name="Hall door"); door(m, 23, 29, "blast", floor="metal_grate", open=True, name="Hall door")
    door(m, 15, 33, "metal", name="Service lift"); door(m, 30, 33, "metal", name="Sample store", desc="SAMPLE STORE. COLD CHAIN. KEEP SHUT.")
    # ---- landing
    m.prop("stairs_up", 25, 40, to="map:e2_b2:from_b3", name="Stair 3, up", desc="Back up to the registry.")
    m.prop("lamp_bunker", 19, 42)
    # ---- vestibule
    m.prop("radio_set", 16, 31, id="e2_intercom", name="Wall intercom", dialogue="e2_echo", desc="A staff intercom. One green lamp is lit, though the panel says the line is disconnected.", light=dict(GLOW_GREEN))
    m.container("footlocker", 29, 36, items=[["medkit", 1], ["bandage", 3], ["ammo_9mm", 24], ["stim", 1]], name="Emergency cache")
    m.prop("notice_board", 18, 30, name="Note to the night shift", use=["lore('e2_warden')"],
           text="TO THE NIGHT SHIFT\n\nThe Warden is back on the floor as of tonight. Reminders:\n\n- It stands in front of the Door and it does NOT cross the yellow line. It does not need to.\n- It does not talk. The Registrar talks for it. Use the intercom post BEFORE the line, state your business and have your number or your badge ready.\n- If you must go past it without leave, go armed, go patched up, and use the pillars. Kessel did not use the pillars.\n\nThe cache by the door is for exactly this. Take what you need. Sign for it.")
    m.prop("bench", 25, 30); m.prop("lamp_bunker", 29, 30); m.prop("lamp_bunker", 16, 36)
    # ---- service lift (the shortcut)
    m.prop("elevator", 9, 32, id="e2_lift_b3", see_through=True, name="Service lift", desc="SERVICE LIFT. EXPRESS B1 / B3. The cage light is on.",
           use=[say("The cage climbs. When it stops, the call lamp stays lit: the lift will answer from above now.", "good"), "sfx('door_blast')", "set_flag('e2_lift_on')", "goto_map('e2_b1', 'from_lift')"])
    m.prop("lamp_floor", 14, 30); m.prop("crate", 7, 36); m.prop("crate_large", 8, 36)
    # ---- sample store
    for x in (33, 35, 37): m.prop("specimen_tank", x, 30, name="Culture tank", desc="Lit fluid, and in it something pale and no bigger than a hand, turning slowly. The label has been removed with a knife.")
    m.prop("fridge", 38, 33, 1, id="e2_sample_locker", name="Sample locker 7", desc="A steel cold locker with a hand-lettered card: BIOLOGICAL MATERIAL. DO NOT OPEN.",
           use=[say("Sample locker 7. BIOLOGICAL MATERIAL. DO NOT OPEN. The card reader blinks once: CLEARANCE BIOLOGY, GRADE 2: NOT ISSUED TO VISITOR. The frost on the door is fresh. Whatever is in there will keep until you know more about such things.", "quest"), "sfx('ui_error')", "set_flag('e2_saw_sample_locker')"])
    m.container("medical_cabinet", 31, 30, items=[["antirad", 1], ["antibiotics", 1], ["medkit", 1]], lock=30, name="Dispensary cabinet")
    m.container("shelf", 38, 36, items=[["e2_doc_ledger", 1], ["bandage", 1]], name="Ledger shelf"); m.prop("desk", 33, 36); m.prop("lamp_floor", 31, 36)
    # ---- the hall
    m.prop("blast_door_big_open", 21, 5, id="e2_first_door_open", name="The First Door", use=["goto_map('registry')"], desc="It stands open. Cold air comes out of it, and the sound of breathing.", **{"if": "quest_done('main_seals')"})
    m.prop("blast_door_big_closed", 21, 5, id="e2_first_door", name="The First Door", **{"if": "not quest_done('main_seals')"}, use=["lore('e2_first_door')", "set_flag('e2_read_plate')"],
           text="Layered steel, three times your height, seamless except for one hairline down the middle. The stencilled 2 is the number of the facility, not of the door.\n\nA bronze plate is set into it at eye level:\n\nANLAGE MORGENROT\nFIRST DOOR\n\nBEYOND THIS DOOR ALL PERSONS ARE IN THE KEEPING OF THE REGISTRAR.\nADMISSION BY THREE SEALS:\nCENSUS. RECORD. PASSAGE.\n\nBelow the plate are three round sockets, each as wide as a palm. All three are empty. The bronze around them is worn bright, as if by fingers.\n\nYou put your ear to the steel. It is cold enough to burn, and far behind it something is humming on one note, like a great many people breathing in their sleep.")
    m.prop("console", 18, 6, id="e2_door_console", name="Door terminal", dialogue="e2_door_terminal", desc="The door's own terminal. The screen wakes as you look at it.")
    m.prop("fuse_box", 25, 6, name="Seal sockets, service side", desc="A service hatch behind the three sockets. Three keyed contacts, labelled CENSUS, RECORD and PASSAGE. All three read OPEN CIRCUIT.")
    m.light(22, 8, color="#fff0c8", r=9, e=1.0, flicker=.04, z=3.0)
    for x in (10, 14, 18, 22, 26, 30, 34): m.light(x, 20, color="#ffcf30", r=3.4, e=1.0, flicker=.05, z=.3)
    for x, y in ((12, 13), (33, 13), (18, 24), (27, 24), (12, 24), (33, 24)): m.light(x, y, **LAMP_COLD)
    m.prop("lamp_bunker", 10, 27); m.prop("lamp_bunker", 35, 27); m.prop("lamp_bunker", 10, 7, light=dict(LAMP_COLD)); m.prop("lamp_bunker", 35, 7, light=dict(LAMP_COLD))
    m.prop("printer_terminal", 20, 24, name="Intercom post", dialogue="e2_vigil", desc="INTERCOM. STATE YOUR BUSINESS BEFORE THE LINE.")
    for i, y in enumerate((11, 12, 13, 14)):
        num = 211 + i
        if num == 213:
            m.container("locker", 9, y, r=1, items=[["e2_quiet_hour", 1], ["ammo_9mm", 30], ["e2_gown", 1]], key="e2_key_213", lock=70, id="e2_locker_213", name="Effects locker 213",
                        desc="EFFECTS 213. The label is typed. The name under the number is yours.")
        else:
            m.prop("locker", 9, y, 1, name="Effects locker %d" % num, desc="EFFECTS %d. Sealed with a paper strip: HELD FOR OWNER." % num)
    m.actor("e2_warden", 22, 10, id="e2_warden", face=2)
    m.trigger("e2_b3_warn", 21, 26, 4, 3, [txt("The hall before the First Door", "The hall is the size of the Eisenheim square, and almost empty.\n\nAt the far end stands a door you could drive a wagon train through. In front of the door stands a machine, taller than a man, and it has already turned to look at you.\n\nBetween you and it a yellow line is painted across the floor. On this side of the line an intercom post is blinking.\n\nIf you mean to cross that line without leave, this is the moment to load, to bandage and to think.")])
    m.trigger("e2_b3_line", 9, 20, 28, 1, [say("You cross the yellow line. The Warden unfolds.", "bad"), "sfx('alarm')", "set_flag('e2_warden_hostile')", "start_combat('e2_warden')"], once=False,
              **{"if": "alive('e2_warden') and not flag('e2_pass') and not flag('e2_warden_hostile') and skill('stealth') < 55"})
    m.trigger("e2_b3_door", 9, 6, 28, 4, ["quest_set('main_silence', 80)"])
    # ---- spawns
    m.spawn("default", 22, 40); m.spawn("from_b2", 22, 40); m.spawn("from_lift", 12, 33); m.spawn("from_door", 22, 7)
    m.seats((33, 35), name="Chair")
    return m.save()


if __name__ == "__main__":
    ok = [b1(), b2(), b3()]
    print("E2 maps", "OK" if all(ok) else "HAVE PROBLEMS")
