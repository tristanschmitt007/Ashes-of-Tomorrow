"""The Three Drains under Dreistrom (quest du_votes).
Run: python tools/maps/drains_dreistrom.py            -> data/maps/drains_dreistrom.json
Three collectors meet under the market in a round hall with one pillar; the fourth runs out to the river. y 26-33 the long axis (west drain x 4-28, east drain x 45-67),
x 32-39 the north drain with the flush gate at y 11 and the drain to the river (bars at y 52). x 6-26, y 38-50 the Commons, where twenty-seven people live;
x 42-52, y 7-15 the gate house; x 46-64, y 38-50 the bone house; x 8-17, y 14-22 what lies behind the council's vault; x 60-69, y 17-24 the fallen brick.
`du_flushed`: the gate has been opened and nobody was warned. `du_wreck`: it will never open again. `du_bell_up`: the bell hangs."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maps.drains import *
HERE, GONE = "not flag('du_flushed')", "flag('du_flushed')"

def build():
    m = drain("drains_dreistrom", "The Three Drains", 72, 60, "rhine_republics", ("The three drains", "Under the street it's warmer than in it.\n\nThree rivers meet in Dreistrom, and under it three drains do the same, in the dark, and with less conversation. The brick is two hundred years old. Somebody has swept it."))
    m.mats = [(41, 6, 53, 16, "plaster"), (59, 16, 70, 25, "rock"), (7, 13, 18, 23, "concrete")]
    # ---------------- floors
    room(m, 4, 26, 30, 33, F); room(m, 42, 26, 67, 33, F); room(m, 32, 12, 39, 24, F); room(m, 33, 11, 33, 11, F); room(m, 38, 4, 39, 11, F); room(m, 38, 34, 39, 56, F)
    disc(m, 36.5, 30, 9.6, F); disc(m, 36.5, 30, 6.4, W); disc(m, 36.5, 30, 2.4, F)
    room(m, 4, 28, 28, 31, W); room(m, 45, 28, 67, 31, W); room(m, 34, 4, 37, 22, W); room(m, 34, 38, 37, 56, W)
    room(m, 29, 28, 30, 31, W); room(m, 43, 28, 44, 31, W); room(m, 34, 23, 37, 24, W); room(m, 34, 36, 37, 37, W)      # the drains reach the round water under its walk ...
    room(m, 28, 28, 29, 31, G); room(m, 44, 28, 45, 31, G); room(m, 34, 21, 37, 22, G); room(m, 34, 38, 37, 39, G)        # ... which goes over them on gratings
    room(m, 36, 33, 37, 35, G)                                                                                            # to the pillar
    room(m, 14, 28, 15, 31, G); room(m, 56, 28, 57, 31, G); room(m, 34, 46, 37, 47, G)
    room(m, 22, 17, 28, 23, F); room(m, 25, 24, 25, 25, F)                                                               # under the manhole
    room(m, 8, 14, 17, 22, "concrete"); room(m, 12, 23, 12, 25, F)                                                       # behind the vault
    room(m, 6, 38, 26, 50, "wood_planks"); room(m, 16, 34, 17, 37, F); room(m, 20, 38, 26, 41, F); room(m, 21, 38, 26, 40, W)      # the Commons and their landing
    room(m, 42, 7, 52, 15, "tiles_dark"); room(m, 40, 9, 41, 9, F)                                                        # gate house
    room(m, 46, 38, 64, 50, "dirt"); room(m, 50, 34, 51, 37, F)                                                          # bone house
    room(m, 60, 17, 69, 24, "rock"); room(m, 63, 25, 64, 25, "rock"); m.blob(65, 21, 2.6, "mud", only=("rock",))
    enclose(m)
    # ---------------- what the drains are made of
    m.prop("dr_column", 36, 29, name="The pillar", desc="Everything above you stands on this: the market, the bank, the nine people in it. The brick is green to the height of a man's chest. That's how high it comes, when it comes.")
    m.prop("dr_flush_x", 33, 11, id="du_gate", name="Flush gate", dialogue="du_gate", desc="Iron, riveted, four metres wide. It doesn't hold back a drain. It holds back a river.", solid=True)
    for x in (34, 35, 36, 37): m.prop("sw_bars", x, 52, name="Bars")
    m.door(38, 52, "grate", id="du_out", name="River grate", lock=40, desc="Bars across the walk, and the river behind them. It locks from this side."); m.prop("sw_bars", 39, 52, name="Bars")
    m.exits.append({"x": 38, "y": 56, "w": 2, "h": 1, "to": "map:s_dreistrom:from_world", "name": "Out to the river bank"}); m.light(38, 55, **dict(DAY, r=6.5, shaft=dict(r=0)))
    up(m, 23, 17, "map:s_dreistrom:under", "Ladder to the street", "Twenty-two rungs. The top one's been greased as well.")
    m.prop("dr_main_x", 5, 26, name="Water main", desc="The city's drinking water goes through the city's drains. Most people upstairs would rather not have known."); m.prop("dr_main_x", 9, 26, name="Water main")
    lamps(m, [(33, 12), (39, 7)], light=dict(DEAD, r=6.5, e=1.15, flicker=.2)); lamps(m, [(28, 20), (20, 33), (8, 33), (39, 22), (48, 26), (60, 33), (38, 43)], **{})
    m.light(36, 27, **dict(DAY, e=1.5, r=8)); [m.prop("w_lantern", x, y, solid=False, name="Lantern", light=dict(OIL, r=6.5, e=1.15), desc="Somebody from the Commons fills it every evening.") for x, y in ((35, 32), (30, 27), (43, 34), (40, 24))]; m.prop("sw_litter_a", 35, 31); m.prop("bench", 24, 21, solid=False, name="Bench", desc="Somebody has put a bench here, with a cushion, for people who've just come down a ladder.")
    m.prop("notice_board", 27, 17, name="Notice", text="YOU ARE IN THE COMMONS OF LOWER DREISTROM\n\nWipe your feet.\nWhat you find belongs to the Kitchen.\nWhat you drop belongs to us.\nIf the water goes quiet: LADDERS.\n\nUnder it, in another hand: There was going to be a line here about the bell.")
    # ---------------- the Commons
    m.door(16, 36, "wood", name="A house door", desc="A good oak door with a brass number on it, 41. It must've stood in a street once.")
    m.prop("dr_punt_x", 22, 39, name="Punt", lit={}, light=dict(color="#ffb060", r=5, e=.9, flicker=.1, z=1.0, always=True), desc="Flat as a tray. They pole it up the west drain in the morning with a sieve, and come back at noon with other people's rings.")
    m.prop("dr_shrine_x", 9, 38, id="du_shrine", name="What the city has lost", lit={}, light=dict(color="#ffa850", r=5.5, e=1.1, flicker=.2, z=1.0, always=True), desc="Spectacles, keys, dolls, teeth. Nobody sells these. Somebody will be looking for them, they say, and where else would you look?", **{"if": HERE})
    m.prop("dr_shrine_x", 9, 38, id="du_shrine_x", name="What the city has lost", desc="It's fixed to the wall, and so it's still here. The water has put everything back in rows. It's very tidy.", text="One more thing stands on the lowest board, at the end, where there was still room. It's a pair of shoes. They've been wiped.", **{"if": GONE})
    stuff = []
    def own(p, x, y, r=0, **k): m.prop(p, x, y, r, **dict(k, **{"if": HERE}))
    [own("f_table_trestle_r", x, 42, name="Table", desc="Twenty-seven stools. They eat in one go, so that nobody has to say who was late.") for x in (12, 14, 16, 18, 20)]
    for x in (13, 15, 18, 20): own("bench", x, 44, solid=False, name="Bench")
    own("w_lantern_t", 15, 41, light=dict(OIL, r=8, e=1.45), solid=False, name="Lantern"); own("stove", 12, 38, name="Kitchen stove", desc="It came down the north drain in the autumn of '88, all of a piece, and killed a pig. They ate the pig and cooked it on the stove.", light=dict(color="#ff9a4a", r=6, e=1.2, flicker=.25, z=1.0, always=True))
    own("shelf", 13, 38, name="Kitchen shelf", container={"loot": "du_kitchen"}, desc="Onions in nets, dried eel, and eleven sorts of salt."); own("f_dresser_kitchen", 14, 38, 1, name="Dresser"); own("barrel", 15, 38, name="Rainwater")
    for i, (x, y) in enumerate(((6, 42), (6, 44), (6, 46), (6, 48), (9, 49), (12, 49))): own("bunk" if i < 4 else "bed", x, y, 1 if i < 4 else 0, name="Bunk", desc="Made, with a stone in the blanket, to keep it there when the draught comes.")
    own("f_wardrobe", 25, 43, 1, name="Sunday clothes", container={"loot": "du_rags"}); own("w_chest_locked", 25, 45, 1, name="The Kitchen's purse", container={"items": [["coin", 64], ["val_ring", 2]], "lock": 45}, use=["karma_add(-3)", "deed('greed')"], desc="Everything that's found goes in here, and on Saturdays it's divided by twenty-seven.")
    own("table_round", 23, 47, name="Table"); own("chair", 22, 47, solid=False); own("chair", 24, 48, solid=False); own("w_lantern_t", 23, 46, light=CANDLE, solid=False, name="Lantern")
    for x, y in ((8, 43), (8, 47), (11, 49), (17, 48), (22, 44)): own("w_lantern", x, y, light=dict(OIL, r=5, e=.95), solid=False, name="Lantern")
    m.prop("notice_board", 19, 38, id="du_coats", name="Nine hooks", text="Nine coats hang on nine hooks by the door. Two of them are very small.\n\nEach hook has a name over it, painted, in red: Anton. Liesel. Old Wim. Marta, and Marta's. Jost. Fee. The Hungarian. Paulchen.\n\nThere's no dust on the coats. Somebody brushes them.", use=["set_flag('du_names')"], desc="A row of hooks by the door, with coats on them.", **{"if": HERE})
    for x, y in ((8, 41), (14, 45), (21, 43), (11, 47), (18, 48), (24, 49)): m.prop(m.seed_.choice(("sw_sludge_a", "sw_sludge_b", "sw_litter_b")), x, y, **{"if": GONE})
    m.zone("du_commons", 6, 38, 21, 13, name="The Commons", indoor=True)
    for k, x, y, f in (("odile", 15, 45, 6), ("t1", 10, 40, 6), ("t2", 20, 46, 2), ("t3", 8, 45, 2), ("t4", 22, 48, 0), ("kid1", 17, 46, 2), ("kid2", 18, 47, 6)): m.actor("du_" + k, x, y, id="du_" + k, face=f, **{"if": HERE}, **({"wander": 3} if "kid" in k else {}))
    m.actor("du_ferris", 39, 17, id="du_ferris", face=4, **{"if": HERE}); m.prop("chair", 39, 16, solid=False, name="Chair", desc="Close to the gate. A blind man's chair: the arms are worn, and there's a string tied to it that goes all the way home.", **{"if": HERE})
    # ---------------- the gate house
    m.door(41, 9, "metal", id="du_gatedoor", name="Gate house", desc="GATE. NO ENTRY WITHOUT SIGNATURE. There's a pencil on a string.")
    m.prop("f_desk_metal", 46, 9, name="Desk", desc="A lamp, an inkwell, and a book that lies open at today."); m.prop("w_desk_lamp", 47, 9, light=dict(color="#ffd9a0", r=5.5, e=1.2, flicker=0, z=1.2, always=True), solid=False, name="Lamp")
    m.prop("valve_wheel", 44, 7, id="du_wheel", name="Gate wheel", dialogue="du_wheel", desc="As big as a cart's, painted red, and the paint's worn through in two places, where the hands go."); m.prop("lever_panel", 43, 7, name="Counterweight brake"); m.prop("pipe_cluster", 45, 7, solid=True, name="Pipes")
    m.prop("shelf", 48, 7, id="du_books", name="Flow books", text="FLUSHINGS, NORTH DRAIN. Forty volumes, one for every three years. Date, height of river, minutes open.\n\nIn the last one there's a new column. It's headed REMARKS. In a beautiful hand:\n\nObstruction, cleared.\nObstruction, cleared.\nObstruction, small, cleared.\n\nThere are nine.", use=["set_flag('du_book')"], desc="A wall of grey spines, very straight.")
    m.prop("bed", 51, 13, 1, name="Camp bed", desc="There's a pillow at each end. The second one goes over the ears."); m.prop("f_locker_green", 50, 7, name="Locker", container={"loot": "locker"}); m.prop("stove", 52, 8, 1, name="Stove"); m.prop("chair", 46, 10, solid=False); m.prop("lamp_bunker", 52, 11, light=COLD, name="Lamp")
    m.prop("dr_bell_y", 42, 13, id="du_bell_hung", name="Flush bell", solid=True, desc="It hangs where it always hung. The bolts are new.", use=["sfx('zoo_bell')", say("It's a small bell for so much noise.")], **{"if": "flag('du_bell_up')"})
    m.prop("fuse_box", 42, 12, 1, name="Empty bolts", desc="A bracket on the wall, four bolt holes, and a clean round patch on the plaster the size of a bell.", **{"if": "not flag('du_bell_up')"})
    m.actor("du_fahl", 47, 11, id="du_fahl", face=2); m.zone("du_gatehouse", 42, 7, 11, 9, name="Gate house", indoor=True)
    # ---------------- behind the vault
    m.door(12, 24, "metal", id="du_sumpdoor", name="A door without a handle", lock=55, desc="There was a handle. Somebody's filed it off, from this side.")
    m.prop("rubble_pile", 9, 14, name="Broken wall", desc="Behind the brick is concrete, behind the concrete is steel, and behind the steel somebody is coughing. The council is in session.", text="You put your ear to it. Nine voices. Somebody is saying that the lower districts have raised no objection.")
    m.prop("safe", 12, 14, id="du_safe", name="Strongbox, water-stained", container={"items": [["coin", 140], ["val_silver", 2], ["val_ring", 1]], "loot": "safe", "lock": 65}, desc="It came through the floor of the bank when the pipes froze in '94. The bank has never mentioned it.")
    m.prop("safe", 14, 14, name="Strongbox, open", container={"loot": "junk"}); m.prop("crate_large", 16, 16, name="Crate of forms", text="APPLICATION FOR THE RESTORATION OF A SIGNAL DEVICE (BELL), NORTH DRAIN.\nFiled by: Lower Dreistrom. Received. Received. Received.\n\nThere are eleven. They've been used to keep the damp off the strongboxes.", use=["set_flag('du_forms')"])
    m.prop("bone_pile", 15, 20, name="Somebody who nearly did it", container={"items": [["lockpick", 2], ["crowbar", 1]]}, desc="He had got as far as the concrete."); m.prop("w_lantern", 14, 20, solid=False, name="Lantern", desc="Dry.")
    # ---------------- the bone house
    for x in (46, 52, 55, 58, 61): m.prop("dr_skulls_x", x, 38, name="Wall of bones", desc="When the churchyards were full, two hundred years ago, they brought them down here with carts, by night, singing. They're sorted. Somebody thought that was polite.")
    for y in (39, 42, 45): m.prop("dr_skulls_y", 46, y, name="Wall of bones")
    m.prop("dr_bell_low", 62, 47, id="du_bell", name="Something under a sack", container={"items": [["du_bell", 1]]}, use=["only(quest('du_votes') >= 10 and quest('du_votes') < 30, \"quest_set('du_votes', 30)\")"], desc="It's the size of a bucket, and it's made a hole in the floor. When you touch it it says, very quietly, *dong*.")
    for x, y in ((48, 40), (54, 40), (57, 40), (60, 40), (63, 40), (48, 44)): m.prop("w_lantern", x, y, solid=False, name="Grave light", light=dict(CANDLE, r=3.8, e=1.0), desc="A stub of candle in a jar. Somebody changes them.")
    for x, y in ((52, 43), (58, 42), (55, 47), (60, 45)): m.prop("bone_pile", x, y)
    m.prop("w_crate_wood", 48, 48, name="Crate", container={"loot": "toolbox"}); m.prop("w_lantern", 50, 40, solid=False, name="Lantern", light=CANDLE, desc="Burning. So somebody does come here."); m.prop("grave_marker", 54, 49, name="Nine little stones", desc="Nine of them, in a row, where the floor's soft enough. There was nothing to put under them.")
    m.actor("tunnel_lurker", 60, 48, id="du_lurk1", face=5)
    # ---------------- the fallen brick
    m.prop("rubble_pile", 62, 18, name="Fallen brick"); m.prop("sw_nest", 67, 19, solid=False, name="Nest", container={"loot": "wl_rat"}); m.prop("sw_nest", 65, 23, solid=False, name="Nest", container={"items": [["val_watch", 1]], "loot": "junk"}); m.prop("bone_pile", 68, 23)
    m.actor("tunnel_lurker", 66, 21, id="du_lurk2", face=2); m.actor("giant_rat", 61, 23, id="du_rat1", wander=2)
    for i, (x, y) in enumerate(((6, 32), (10, 33), (58, 26), (62, 27))): m.actor("giant_rat", x, y, id="du_rat%d" % (i + 2), wander=3)
    m.trigger("du_quiet", 33, 13, 2, 4, [say("Behind the iron something leans. It's the whole river, and it's being patient.")]); m.trigger("du_hall", 29, 24, 15, 3, [say("Three streams come in, and one goes out. In the middle the water turns slowly round the pillar, like somebody stirring.")], stop=False)
    masonry(m, skip=((34, 4, 37, 12),)); dirt(m, 34)
    m.spawns = {"default": [24, 19], "ladder": [24, 19], "gate": [44, 11], "river": [38, 54]}
    return m

if __name__ == "__main__":
    build().save()
