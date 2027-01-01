"""Under Bastion Halden: the storm drain, the intake basin, the laundry, the Lower Ward, the mine gallery and the Count Room.
Run: python tools/maps/halden_under.py            -> data/maps/halden_under.json
Ways in: the culvert outside the south wall ("culvert"), the intake shaft beside the water tower ("shaft"), the laundry lift of
the hospital ("lift"), the stairs of the Census Hall ("count"). The Count Room cannot be walked to: the gallery ends at a grating
(hd_crack) which is a goto_map, so that the guards' "if" (they are upstairs from 5:00 to 6:30) is read again.
  y 44-48  collector, x 30-85, the grating at x 74      x 40-60, y 18-38  intake basin
  x 62-72, y 26-37  laundry     x 62-70, y 15-22  the Ward Sister     x 72-87, y 8-22  Lower Ward     x 74-83, y 25-32  treatment
  x 8-27,  y 8-24   Count Room   x 10-36, y 28-42  mine gallery"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map
from maps.e2 import room, enclose

OIL = dict(color="#ffb060", r=6.5, e=1.2, flicker=.16, z=1.0, always=True)
CANDLE = dict(color="#ffa050", r=3.4, e=.8, flicker=.3, z=.5, always=True)
DEAD = dict(color="#d2b46a", r=4.2, e=.75, flicker=.55, z=2.0, always=True)
COLD = dict(color="#cfe0e6", r=7, e=1.15, flicker=.03, z=2.2, always=True)
WARD = "not flag('lower_ward_freed')"
SHIFT = "not (hour() >= 5 and hour() < 6.5)"      # the salute
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)


def build():
    m = Map("halden_under", "Under Bastion Halden", 92, 56, floor="", outdoor=False, cutaway="all", region="iron_basin", weather=["clear"],
            music="dungeon_deep", amb="cave_drips", ambient=[.21, .23, .23], dark=16, spawn_face=2, water_look="sewage",
            first_enter=["show_text('Under the street', 'Up there every door has a number. Down here nobody has thought of that.\\n\\nThe brick sweats. Far off, and not quite regularly enough to be forgotten, something heavy falls and is lifted again. Thud. You find that you have begun to breathe in time with it.')"])
    m.mat = "brick"; m.mats = [(28, 26, 38, 43, "rock"), (8, 26, 37, 42, "rock"), (61, 25, 73, 38, "plaster"), (61, 14, 89, 33, "plaster"), (71, 7, 89, 24, "plaster"), (6, 6, 28, 25, "concrete")]
    F, W, G, T = "concrete_cracked", "water", "metal_grate", "tiles_dark"

    # ---------------- floors
    room(m, 30, 44, 85, 46, W); room(m, 30, 47, 85, 48, F)                                       # collector
    room(m, 40, 20, 58, 36, W); room(m, 40, 18, 60, 19, F); room(m, 59, 18, 60, 38, F); room(m, 40, 37, 60, 38, F); room(m, 38, 30, 39, 38, F)      # basin and the walk round it
    room(m, 47, 26, 52, 30, F); room(m, 49, 31, 50, 36, G)                                        # island, catwalk
    room(m, 61, 18, 61, 19, F)
    room(m, 49, 39, 50, 43, F); room(m, 49, 44, 50, 46, G)                                        # basin to collector
    room(m, 66, 38, 67, 43, F); room(m, 66, 44, 67, 46, G); room(m, 62, 26, 72, 37, T)            # laundry
    room(m, 64, 23, 65, 25, T); room(m, 62, 15, 70, 22, T)                                        # the Ward Sister
    room(m, 71, 19, 71, 19, T); room(m, 72, 8, 87, 22, "tiles_clinic"); room(m, 78, 23, 78, 24, "tiles_clinic"); room(m, 74, 25, 83, 32, "tiles_clinic")
    room(m, 33, 44, 34, 46, G); room(m, 33, 42, 34, 43, "rock"); room(m, 30, 34, 36, 41, "rock"); room(m, 24, 36, 29, 38, "rock"); room(m, 15, 32, 24, 41, "rock"); room(m, 17, 28, 19, 31, "rock"); room(m, 10, 34, 14, 37, "rock")      # gallery
    m.patches("dirt", 8, 1.5, 3, rect=(10, 30, 26, 12), only=["rock"]); m.patches("gravel", 7, 1, 2.4, rect=(10, 30, 26, 12), only=["rock"])
    room(m, 8, 8, 27, 23, "concrete"); room(m, 12, 12, 23, 19, "metal_plate")                      # Count Room
    enclose(m)

    # ---------------- collector, from the culvert
    m.exits.append({"x": 85, "y": 47, "w": 1, "h": 2, "to": "map:bastion_halden:culvert", "name": "Out through the south wall"})
    m.light(85, 47, color="#a9bccb", r=6.5, e=1.9, z=1.6, shaft=dict(r=0))
    for x in (32, 38, 44, 55, 60, 71, 79): m.prop("sw_rib", x, 44)
    for x in (36, 57, 82): m.prop("sw_outlet", x, 44)
    for y in (44, 45, 46, 48): m.prop("sw_bars", 74, y, 1, name="Bars", desc="New bars in old brick. Somebody has taken trouble over this.")
    m.door(74, 47, "grate", id="hd_grate", name="Vandersloot's grating", lock=40, key="hd_grate_key", desc="A grating with a good lock, far too good for a drain. Around the keyhole there are some scratches that lead nowhere.")
    m.prop("sw_litter_a", 81, 48); m.prop("sw_sludge_b", 77, 47); m.prop("reed_clump", 84, 44, solid=False); m.prop("sw_litter_b", 62, 48); m.prop("sw_sludge_a", 54, 47); m.prop("water_puddle", 69, 47); m.prop("sw_litter_b", 41, 47)
    m.prop("barrel", 79, 48, name="Two milk cans", desc="Empty, rinsed, and turned upside down to dry. There is a little flour in the seam.", use=["set_flag('hd_cans')", say("He rinses them. He carries stolen bread through a sewer, and then he rinses the cans.")])
    m.prop("lamp_bunker", 65, 48, light=DEAD, name="Drain lamp", desc="It is on the plans as burnt out.", solid=True); m.prop("lamp_bunker", 46, 48, light=DEAD, name="Drain lamp"); m.prop("lamp_bunker", 31, 48, light=DEAD, name="Drain lamp")
    m.prop("bone_pile", 36, 48, name="Bones", desc="Rat, rat, rat, and a hand."); m.prop("w_trunk_duffel", 31, 47, name="A carrier's bag", container={"items": [["ammo_9mm", 12], ["vodka", 1], ["lockpick", 2]]}, desc="Vandersloot's man got this far. The strap has been undone from the inside.")
    m.trigger("hd_u_voice", 52, 47, 3, 2, [say("Somebody calls from the dark behind the brick, quite cheerfully: \"All right down there?\"")], **{"if": "quest('hd_well') < 30 and alive('hd_swallower')"})

    # ---------------- intake basin
    m.door(49, 39, "metal", name="Door to the basin"); m.wall(50, 39, 50, 39, "brick")
    m.prop("ladder_up", 60, 18, to="map:bastion_halden:shaft", id="hd_ladder", name="Ladder to the pump yard", desc="Wet rungs, a long way up to a round of grey light. On every third rung there is the print of a hand. It has one finger too many.")
    m.light(60, 19, color="#b7c6cf", r=5, e=1.7, z=2.4, shaft=dict(r=.55, h=3.0))
    m.prop("w_lantern", 57, 19, light=OIL, name="Harro's lantern", desc="It has been burning for three weeks. It can't have been.")
    m.prop("f_tool_cabinet", 54, 18, name="Fitter's cabinet", container={"items": [["tool_kit", 1], ["machine_oil", 1], ["hd_tag", 1]], "lock": 0}, desc="PETZOLD, in chalk. His jacket hangs on the door, and his brass tag on a nail beside it, at the height where one hangs a thing one means to come back for.")
    for x in (43, 48, 53): m.prop("sw_rib", x, 20)
    for y in (24, 29, 33): m.prop("sw_rib", 40, y, 1)
    m.prop("sw_outlet", 46, 20); m.prop("sw_outlet", 51, 20)
    m.prop("sw_sluice", 39, 30, id="hd_gate", solid=True, name="Flushing gate", dialogue="hd_sluice", desc="A wheel, two arrows, and a slot of black water. LEFT: FLUSH."); m.prop("lamp_bunker", 38, 34, light=DEAD, name="Gate lamp"); m.prop("valve_wheel", 38, 37, name="Level gauge", desc="The needle moves. It goes down a little, and comes up a little. It is breathing.")
    m.prop("pipe_cluster", 49, 26, name="Intake screen", desc="A cage of iron bars as thick as your wrist. They have been bent outwards, one at a time, very patiently."); m.prop("sw_nest", 51, 29, solid=False, name="Nest", container={"items": [["coin", [18, 40]], ["val_watch", 1], ["ammo_rifle", 7]]}, desc="Boots, a spanner, a set of false teeth, all licked clean and laid in a row. It has been practising.")
    m.prop("sw_sludge_a", 47, 30); m.prop("sw_sludge_b", 59, 27); m.prop("sw_litter_a", 60, 33); m.prop("water_puddle", 59, 23); m.prop("sw_sludge_a", 44, 37); m.prop("bone_pile", 56, 38); m.prop("barrel", 60, 37); m.prop("crate", 60, 30, name="Crate", container={"loot": "toolbox"})
    live = {"if": "quest('hd_well') != 40 and not flag('hd_flushed')"}
    m.actor("hd_swallower", 48, 29, id="hd_swallower", face=2, on_death=["quest_advance('hd_well', 30)", "set_flag('hd_swallower_dead')"], **live)
    m.actor("hd_spawn", 59, 29, id="hd_spawn1", face=7, **live); m.actor("hd_spawn", 47, 38, id="hd_spawn2", face=1, **live)
    m.trigger("hd_u_basin", 58, 18, 3, 3, ["show_text('The intake', 'The basin is as big as a church, and as quiet.\\n\\nOut in the middle, on the island, somebody is standing with his back to you. He is very tall. He has his head on one side.\\n\\n\"Matz?\" he says. \"Is that you, Matz? It is all right down here. Go home.\"\\n\\nThen he turns round, and there is a good deal more of him than there ought to be.')"], once=True, **{"if": "alive('hd_swallower') and not flag('hd_flushed')"})

    # ---------------- laundry
    m.door(66, 38, "metal", name="Laundry door", desc="It sticks. Warm air comes out underneath."); m.wall(67, 38, 67, 38, "plaster")
    m.prop("elevator", 70, 26, id="hd_lift_down", name="Laundry lift", desc="UP. There is only the one button.", use=["set_flag('hd_lift_open')", "goto_map('bastion_halden', 'lift')"])
    for x in (62, 64, 66): m.prop("water_tank", x, 26, name="Wash copper", desc="Grey water, going round by itself.")
    m.prop("rg_table", 64, 31, name="Folding table", desc="Sheets, in forties. On top of the last pile lies a small one."); m.prop("rg_table", 64, 34, name="Folding table", desc="Nightshirts. The sleeves have been sewn shut at the ends.")
    m.prop("stove", 62, 29, name="Boiler stove", light=OIL); m.prop("handcart", 70, 30, 1, name="Linen cart", desc="Two straps with buckles are fixed to the frame, under the sheet."); m.prop("handcart", 70, 34, 1, name="Linen cart", desc="Under the linen: nothing. The linen is still warm.")
    m.prop("sink", 62, 33, r=1, name="Sink"); m.prop("shelf", 68, 26, name="Soap shelf", container={"items": [["cloth", 3], ["bandage", 2]]}, desc="Soap, soda, blue. And a jar of sugar lumps."); m.prop("lamp_bunker", 72, 32, light=COLD, name="Lamp"); m.prop("lamp_bunker", 62, 37, light=COLD, name="Lamp"); m.prop("water_puddle", 66, 29); m.prop("water_puddle", 68, 33)
    m.actor("hd_laundress", 66, 32, id="hd_laundress", face=1)
    m.zone("hd_u_laundry", 62, 26, 11, 12, name="Laundry", indoor=True)

    # ---------------- the Ward Sister
    m.door(64, 25, "wood", name="Door", open=False); m.wall(65, 25, 65, 25, "plaster"); m.gap(64, 24); m.gap(65, 24)
    m.prop("f_desk_metal", 67, 18, r=1, name="Ward Sister's desk", desc="Inkwell, blotter, register. A bell. The clapper has been taken out and lies beside it, with a label."); m.prop("rg_files", 62, 15, name="Certificates of unfitness", desc="Form 9, by number. The signature on the first forty is VOSS. The last folder in the drawer is thin, and has no signature at all.")
    m.prop("rg_files", 66, 15, name="Linen returns", desc="Every sheet of four years."); m.prop("bench", 62, 21, solid=False); m.prop("lamp_floor", 70, 16, light=COLD, name="Lamp"); m.prop("wall_clock_post", 65, 15, name="Ward clock", desc="It is eleven minutes fast, so that nobody is ever late.")
    m.actor("comp_ward_sister", 68, 19, id="comp_ward_sister", face=4)
    m.zone("hd_u_sister", 62, 15, 9, 8, name="Lower Ward, admission", indoor=True)
    m.door(71, 19, "metal", id="hd_ward_door", name="Steel door", lock=60, key="hd_ward_key", desc="A steel door with a hatch in it. Behind the hatch somebody is humming, very quietly, and stops.")

    # ---------------- Lower Ward
    for i, x in enumerate((73, 76, 79, 82, 85)):
        for y in (8, 20): m.prop("bed_hospital", x, y, r=1, name="Bed %d" % (i * 2 + (1 if y == 8 else 2)), desc="A number, a strap, a blanket. Somebody has embroidered a small fish on the corner of the blanket, where it folds under.")
    for y in (12, 15): m.prop("bed_hospital", 86, y, name="Bed %d" % (37 if y == 12 else 41), desc="The last bed. There is a place on the floor beside it that is polished, the size of a small hand." if y == 15 else "The rubber sheet has been bitten through.")
    for x in (75, 81, 87): m.prop("w_lantern", x, 11, light=OIL, name="Ward lantern", desc="Lamp oil, six litres a month. There is no electricity down here; it would show on the meter.")
    for x in (78, 84): m.prop("w_lantern", x, 18, light=OIL, name="Ward lantern")
    m.prop("iv_stand", 75, 9); m.prop("iv_stand", 84, 21); m.prop("rg_table", 79, 14, name="Ward table", desc="A chess set made of bread. It is black's move. It has been black's move for some weeks; they are waiting for somebody who was taken to the other room."); m.prop("bench", 79, 15, solid=False); m.prop("bench", 79, 13, solid=False)
    m.prop("f_trolley_med", 73, 15, name="Trolley", container={"items": [["painkiller", 2], ["morphine", 1], ["bandage", 2]], "lock": 20}, desc="Everything on it is to keep people quiet.")
    for i, (t, x, y, f) in enumerate((("hd_patient_m", 75, 21, 7), ("hd_patient_f", 78, 10, 1), ("hd_patient_f", 77, 10, 0), ("hd_patient_m", 81, 15, 4), ("hd_patient_f", 81, 21, 7), ("hd_patient_m", 84, 10, 1), ("hd_patient_m", 87, 18, 4), ("hd_patient_m", 73, 12, 1))): m.actor(t, x, y, id="hd_pat%d" % (i + 1), face=f, **{"if": WARD})
    m.actor("hd_jaro", 85, 16, id="hd_jaro", face=2, **{"if": WARD + " and quest('hd_lower') < 40"})
    m.zone("hd_u_ward", 72, 8, 16, 15, name="The Lower Ward", indoor=True, enter=["show_text('The Lower Ward', 'Nobody speaks when you come in. Then somebody at the back says \"It is not Sunday,\" and it goes from bed to bed, quite softly, until everybody knows.\\n\\nYou can see what each of them has. Bark. Gills. A fine grey down. None of them looks ill. They look like people in a waiting room.')"])

    # ---------------- treatment
    m.door(78, 24, "metal", id="hd_treat_door", name="Treatment room", lock=35, key="hd_ward_key"); m.gap(78, 23)
    m.prop("operating_table", 78, 28, name="Table", desc="It has been scrubbed so hard that the enamel has gone."); m.prop("specimen_tank", 74, 25, name="Specimen", desc="It is a hand. It is webbed, and quite small."); m.prop("specimen_tank", 74, 27, name="Specimen", desc="Something like a root. It has grown towards the door."); m.prop("specimen_tank", 74, 29, name="Specimen", desc="Empty. The label says FORTY-ONE.")
    m.prop("medical_cabinet", 81, 25, name="Cabinet", container={"items": [["antibiotics", 1], ["stim", 1], ["mut_stabilizer", 1]], "lock": 45}); m.prop("iv_stand", 80, 28); m.prop("lamp_floor", 77, 31, light=COLD, name="Lamp"); m.prop("sink", 83, 27)
    m.prop("rg_ledger", 81, 31, name="Treatment book", text="LOWER WARD, TREATMENT\n\n12. Bark: removed. Grows back in nine days. Removed.\n19. Gills: closed by suture. Patient drowned in air; sutures taken out. Patient thanked us.\n22. Transfer of blood from 19 to a healthy volunteer: volunteer died.\n23. As above.\n24. As above. NOTE: not to be called volunteers in correspondence.\n31. F. D. asks for how long. Told her: until we can do it to a soldier.\n\nThe last entry, in another hand:\n41. Boy. Hears through stone. Would be worth a great deal on the wall. No surgeon's signature. WAIT.")
    m.prop("blood_stain", 79, 30); m.zone("hd_u_treat", 74, 25, 10, 8, name="Treatment", indoor=True)

    # ---------------- mine gallery
    for x, y in ((30, 34), (36, 39), (24, 38), (15, 41), (21, 32), (12, 37)): m.prop("rock_small", x, y)
    for x, y in ((23, 41), (36, 34), (10, 34)): m.prop("rock_large" if x != 10 else "rubble_pile", x - (1 if x != 10 else 0), y - (1 if y == 41 else 0))
    m.prop("rubble_pile", 31, 40, name="Broken brick", desc="Somebody came through here from the other side with a pick, a long time ago, and was surprised."); m.prop("w_mushrooms", 17, 39, solid=False, light=dict(color="#8fd6b4", r=3.2, e=.8, flicker=.05, z=.4, always=True)); m.prop("mushroom_glow", 27, 37, light=dict(color="#8fd6b4", r=3, e=.7, flicker=.05, z=.3, always=True)); m.prop("mushroom_glow", 33, 35, light=dict(color="#8fd6b4", r=3, e=.7, flicker=.05, z=.3, always=True))
    m.prop("barrel", 20, 41, name="Blasting powder", container={"items": [["gunpowder", 5]]}, desc="GALLERY SIX. KEEP DRY."); m.prop("crate", 14, 34, name="Miner's chest", container={"items": [["lead_scrap", 3], ["val_silver", 1], ["ammo_shells", 5]], "lock": 25}); m.prop("bone_pile", 11, 36, name="Miner", desc="He sat down with his back to the wall. There is a pipe in his hand, filled, and he had been looking for a match.")
    m.prop("w_lantern", 19, 33, light=CANDLE, name="Lantern", desc="Vandersloot's. It is trimmed.")
    for i, (x, y) in enumerate(((32, 37), (22, 36), (18, 38), (13, 36))): m.actor("slag_beetle", x, y, id="hd_beetle%d" % (i + 1), wander=2)
    m.prop("vent", 18, 28, id="hd_crack", name="Grating behind the boiler", dialogue="hd_crack", desc="Warm air, lamplight, and behind the slats a noise like a giant knocking, without much hope, at a door.")

    # ---------------- Count Room
    m.prop("stairs_up", 9, 9, id="hd_count_up", name="Stairs to the Census Hall", use=["goto_map('bastion_halden', 'count')"], desc="Stone steps, worn in the middle.")
    m.prop("rg_press", 17, 15, id="hd_machine", name="The stamping machine", dialogue="hd_machine", desc="Three tons of pre-war iron with one thought in its head.", light=dict(color="#ffd9a0", r=5, e=1.0, flicker=.02, z=2.2, always=True))
    m.prop("conveyor", 13, 15, name="Belt", desc="Grey books run in. They are the same grey books that ran in yesterday."); m.prop("conveyor", 20, 15, name="Belt", desc="Grey books run out, and round the back, and in again.")
    for x in (12, 21): m.prop("machine_press", x, 12, name="Numbering press", desc="Stopped in 2091. It is dusted on Fridays.")
    for x, y in ((12, 19), (15, 19), (19, 19), (22, 19)): m.prop("crate", x, y, name="Ration books", desc="Grey, blank, in bundles of a hundred. Without the number they are good cardboard.")
    m.prop("rg_files", 23, 8, name="The Count, 2073 to date", desc="Every person who was ever here, one line each. The handwriting changes about every thirty years."); m.prop("rg_files", 20, 8, name="The Count, 2073 to date"); m.prop("rg_files", 13, 8, name="Struck off", desc="This one is fuller.")
    m.prop("generator", 24, 22, name="Boiler", desc="It heats the Census Hall and dries the ink. Behind it a grating hangs on one screw."); m.prop("f_lockers_blue", 27, 10, name="Guards' lockers", container={"items": [["ammo_rifle", 10], ["helmet", 1]], "lock": 35}); m.prop("f_table_trestle", 9, 20, name="Guards' table", desc="Two cups, a pack of cards, and a tally: who has counted higher."); m.prop("bench", 9, 22, solid=False)
    for x, y in ((11, 9), (25, 13), (11, 17), (25, 18)): m.prop("lamp_floor", x, y, light=dict(color="#ffe2b0", r=6.5, e=1.1, flicker=.02, z=2.0, always=True), name="Lamp")
    m.prop("banner_directorate", 17, 8, name="Banner", desc="ORDER REMEMBERS."); m.prop("safe", 27, 21, name="Count Room safe", container={"items": [["coin", [110, 170]], ["val_medal", 1]] , "lock": 65}, use=["add_num('hd_thefts', 1)", "karma_add(-1)"])
    for i, (x, y, f) in enumerate(((16, 18, 3), (10, 11, 1), (22, 14, 4)), 1): m.actor("hd_vaultguard", x, y, id="hd_vault%d" % i, face=f, **{"if": SHIFT + " and not flag('hd_vault_dead')"})
    m.trigger("hd_u_stop", 11, 11, 14, 12, ["dialogue('hd_vaultguard')"], once=False, **{"if": "alive('hd_vault1') and not flag('hd_count_ok') and not quest_done('seal_census')"})
    m.trigger("hd_u_empty", 21, 20, 6, 4, [say("Nobody. Two cups, still warm. From above, through the ceiling, comes the sound of very many heels meeting at once.")], **{"if": "hour() >= 5 and hour() < 6.5"})
    m.zone("hd_u_count", 8, 8, 20, 16, name="The Count Room", indoor=True)

    m.spawns = {"default": [83, 47], "culvert": [83, 47], "shaft": [59, 19], "lift": [70, 29], "count": [10, 12], "vent": [18, 30], "count_vent": [25, 21]}
    m.apart = m.meta["apart"] = ["count", "count_vent"]
    m.seats((68, 18), name="Chair")
    return m


if __name__ == "__main__":
    import maplib
    build().save()
    # some of them have not got up for a long time; the others lie down at half past nine, when the lanterns are turned low
    bed = {1: (76, 20), 2: (76, 8), 3: (79, 8), 4: (82, 20), 5: (79, 20), 6: (85, 8), 7: (85, 20), 8: (73, 8)}
    maplib.daily("halden_under", {"hd_pat%d" % n: [[0, "sleep", *b]] if n in (1, 5, 6, 7) else [[6.5, "post"], [21.5, "sleep", *b]] for n, b in bed.items()})
