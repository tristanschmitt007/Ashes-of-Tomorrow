"""The Ash Pits under Kingsyard (quest ap_ninety).
Run: python tools/maps/drains_kingsyard.py            -> data/maps/drains_kingsyard.json
x 6-22, y 6-17 the skimmers' landing; x 26-60, y 5-29 the pit: black water, the chutes of the King's boilers along the back wall, and engine number ninety-nine, which fell
through the roof in 2073, with its firebox on an island of clinker (x 46-52, y 13-20); x 63-72, y 6-22 the stokehold; x 36-39, y 30-37 the outflow; x 26-56, y 38-50 the separator;
x 6-22, y 23-46 the wagon pits.
`ap_burnt`: the pit has burnt out. `ap_cold`: the fires were banked for a night and the brood has left. `ap_king`: the oil goes to the King, and the skimmers are gone. `ap_shut`: the separator is closed."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maps.drains import *
NEST, CLEAR, FOLK, HOT = "not flag('ap_burnt') and not flag('ap_cold')", "flag('ap_burnt') or flag('ap_cold')", "not flag('ap_king')", "not flag('ap_cold')"
EMBER = dict(color="#ff6a28", r=7.5, e=1.5, flicker=.35, z=.5, always=True)
FIRE = {"z": .15, "size": .8, "smoke": True, "sparks": True}

def build():
    m = drain("drains_kingsyard", "The Ash Pits", 76, 54, "amber_railway", ("The ash pits", "It's warm down here, and it snows. It's ash.\n\nKingsyard is a palace made of engines, and every one of them is under steam. What's burnt in it falls down here through the chutes, still glowing, and what drips from it runs down after. There are a hundred and twenty-four years of oil on this water. Nobody's ever seen its face."),
              water_look="oil", ambient=[.235, .205, .19], dark=15)
    F2 = "concrete_cracked"; A = "ash"; m.mats = [(61, 4, 73, 23, "concrete"), (4, 21, 23, 47, "concrete")]
    room(m, 6, 6, 22, 17, F2); room(m, 26, 5, 60, 29, F2); room(m, 29, 9, 57, 26, W); room(m, 63, 6, 72, 22, "metal_plate"); room(m, 6, 23, 22, 46, A); room(m, 26, 38, 56, 50, F2); room(m, 35, 30, 41, 37, F2); room(m, 36, 27, 39, 43, W)
    room(m, 46, 13, 52, 20, A); m.blob(49, 16, 3.6, A, only=(W,)); room(m, 49, 21, 50, 26, G); room(m, 47, 9, 48, 12, G); room(m, 36, 33, 39, 34, G); room(m, 30, 40, 46, 46, W); room(m, 41, 40, 42, 46, G)
    for x, y in ((23, 11), (24, 11), (25, 11), (61, 13), (62, 13), (14, 18), (14, 19), (14, 20), (14, 21), (14, 22), (23, 42), (24, 42), (25, 42)): room(m, x, y, x, y, F2)
    room(m, 23, 17, 28, 18, W)
    for x in range(26, 61):
        for y in (5, 6, 7):
            if m.seed_.random() < .75: m.fl[y][x] = A
    m.patches("rubble", 6, 1, 2.2, rect=(7, 25, 14, 20), only=[A]); m.patches(A, 5, 1, 2, rect=(44, 39, 12, 11), only=[F2])
    enclose(m)
    # ---------------- the landing
    up(m, 8, 6, "map:s_kingsyard:under", "Ladder to the yard", "It comes out between two rails. You've got to listen first.")
    def own(p, x, y, r=0, **k): m.prop(p, x, y, r, **dict(k, **{"if": FOLK}))
    own("f_table_trestle_r", 13, 9, name="Table", desc="Bread, a knife, and a bottle of something one shouldn't put near the lamp."); own("w_lantern_t", 14, 8, solid=False, name="Lantern", light=dict(OIL, r=7.5, e=1.4)); own("bench", 13, 10, solid=False, name="Bench"); own("stove", 18, 6, name="Stove", light=dict(color="#ff9a4a", r=5, e=1.1, flicker=.2, z=1.0, always=True), desc="It burns what they skim. It smells like a garage that has gone to heaven.")
    for y in (8, 12, 15): own("bunk", 6, y, 1, name="Bunk")
    for x, y in ((20, 9), (21, 9), (20, 10), (21, 15), (20, 15)): own("barrel", x, y, name="Drum of oil", desc="Skimmed, strained through a stocking, and as clear as honey. Forty tokens a drum, up in the yard.")
    own("shelf", 11, 6, name="Shelf", container={"loot": "ap_shelf"}); own("w_crate_wood", 17, 16, name="Crate", container={"items": [["machine_oil", 2], ["rope", 1]]}); own("notice_board", 15, 6, name="Slate", text="OTT 11 drums\nEMIL 9 drums\nMA 14 drums\nFRITZ 6 drums\nBIG KARL 2 drums\nTHE NEW ONE --\n\nThe last three have been crossed out, and then the cross has been wiped away with a sleeve, and then it's been put back.", use=["set_flag('ap_slate')"])
    m.door(23, 11, "metal", name="The pit", desc="Somebody's written on it in chalk: NO PIPES. NO NAILS. NO HURRY."); lamps(m, [(12, 6), (22, 13)], light=dict(DEAD, r=6.5, e=1.15), name="Lamp", desc="Behind thick glass, with wire round it. You'd want that, here."); m.zone("ap_camp", 6, 6, 17, 12, name="Skimmers' landing", indoor=True)
    # ---------------- the pit
    m.prop("dr_loco_x", 39, 15, id="ap_loco", name="Number ninety-nine", desc="She came through the roof on the first night, with her lamps on, and she's been lying here ever since with her nose under water. They built the palace round the hole. The King says she's the foundation stone. Light falls on her through a grating, and sometimes crumbs.")
    m.light(43, 17, color="#e0b070", r=9, e=1.4, z=3.0, always=True, flicker=.05); m.light(40, 15, color="#ffcf90", r=5, e=1.0, z=3.2, always=True, shaft=dict(r=.9, h=4.2))       # the hole she came through has a grating over it now, and above that is the throne room
    for x in (33, 41, 54): m.prop("rubble_pile", x, 5, id="ap_chute%d" % x, name="Hot clinker", fire=FIRE, light=EMBER, desc="It comes down the chute from the King's boilers, every quarter of an hour, and lies there glowing. By the time it's gone out there's more.", **{"if": HOT}); m.prop("rubble_pile", x, 5, name="Cold clinker", desc="Grey. You can put your hand on it.", **{"if": "flag('ap_cold')"}); m.prop("vent", x + 2, 5, name="Ash chute", solid=True)
    for x, y in ((31, 7), (37, 6), (45, 7), (51, 6), (58, 7)): m.prop("rubble_pile", x, y, name="Ash") if x in (37, 51) else m.prop("sw_litter_b", x, y)
    for i, (x, y) in enumerate(((47, 14), (51, 14), (52, 19), (47, 19))): m.prop("sw_nest", x, y, solid=False, name="Clutch", container={"loot": "ap_clutch"}, desc=("Eggs, as big as fists, packed in warm ash. You can hear them." if i != 2 else "Eggs, and a shoe."), **{"if": NEST})
    m.prop("rubble_pile", 46, 16, id="ap_box", name="Firebox of number ninety-nine", text="The door's open. Inside it's as warm as a bakery. The clinker from the chute rolls down right in front of it, every quarter of an hour, and something's pushed it together into a ring, very neatly, and lies down in it.\n\nBeetles don't like cold. Anyone could see that who wasn't busy running away.", use=["set_flag('ap_warm')"], light=dict(EMBER, r=6, e=1.3), desc="A black hole with a red bottom.", **{"if": NEST})
    m.prop("rubble_pile", 46, 16, name="Firebox of number ninety-nine", container={"items": [["coin", 45], ["val_ring", 1]], "loot": "junk"}, desc="Empty, and cold. There are three pairs of boots in it, standing next to each other.", **{"if": CLEAR})
    m.actor("slag_beetle", 48, 17, id="ap_brood", name="The Stoker's Darling", face=2, scale=1.55, tint="#d89a78", on_death=["set_flag('ap_killed')", "only(quest('ap_ninety') >= 10 and quest('ap_ninety') < 100, \"quest_set('ap_ninety', 105)\")"], **{"if": NEST})
    for i, (x, y, f) in enumerate(((50, 14, 1), (51, 18, 0), (48, 20, 2), (47, 11, 6), (34, 7, 2))): m.actor("slag_beetle", x, y, id="ap_beetle%d" % i, face=f, **{"if": NEST})
    for x, y in ((43, 12), (34, 21), (31, 12)): m.light(x, y, color="#ff6a28", r=4, e=.5, flicker=.4, z=.2, always=True, **{"if": HOT})
    for x, y in ((31, 22), (36, 11), (44, 23), (54, 12), (55, 22), (46, 18), (50, 15)): m.prop("sw_litter_b", x, y, name="Still burning", fire=dict(FIRE, size=.9), light=dict(EMBER, r=6), solid=False, desc="It'll go on burning till Thursday.", **{"if": "flag('ap_burnt')"})
    m.prop("crate", 33, 27, id="ap_edge", name="Skimmers' step", dialogue="ap_edge", desc="A box to stand on, at the edge of the black water, and a wooden rake. You can see your face in it. It looks better than it ought to.")
    lamps(m, [(27, 9), (27, 24), (59, 17), (45, 29), (59, 27)], light=dict(DEAD, r=7, e=1.2), name="Lamp", desc="Behind thick glass, with wire round it."); m.zone("ap_pit", 26, 5, 35, 25, name="The pit", indoor=True)
    m.trigger("ap_see", 26, 9, 3, 5, [say("It looks like a floor. It's only when a flake of ash comes down on it, and goes round once, and sinks, that you take your foot back.")])
    m.trigger("ap_click", 46, 21, 7, 4, [say("Something's ticking, in front of you, like an engine that's cooling down. It isn't an engine.")], **{"if": NEST})
    # ---------------- the stokehold
    m.door(61, 13, "metal", name="Stokehold", desc="It's hot to the touch. There's a rag round the handle."); m.prop("generator", 65, 6, name="The King's boiler, from below", light=dict(EMBER, r=7.5, e=1.6), desc="Six fire doors, one above the other. It's what keeps the lights on in the throne room, and it's what heats the bath."); m.prop("generator", 69, 6, name="The King's boiler, from below", light=dict(EMBER, r=7.5, e=1.6)); m.prop("sack_pile", 71, 12, name="Coal"); m.prop("sack_pile", 71, 14, name="Coal"); m.prop("lever_panel", 64, 18, name="Dampers", desc="BANK. SLOW. FULL. The handle on FULL has been worn bright. The one on BANK's still got its paint."); m.prop("locker", 72, 18, 1, name="Locker", container={"loot": "locker"}); m.prop("chair", 66, 10, solid=False, face="-y", name="Chair", desc="Facing the fire, like a chair in a theatre.")
    m.prop("ladder_up", 63, 16, 1, to="map:s_kingsyard:from_world", name="Ladder to the palace yard", desc="You come out behind the coal. Nobody looks behind the coal."); m.light(64, 16, **DAY); m.prop("sack_pile", 64, 14, name="Coal"); m.zone("ap_stoke", 63, 6, 10, 17, name="Stokehold", indoor=True)
    # ---------------- the separator
    m.prop("dr_separator_x", 48, 42, id="ap_sep", name="Oil separator", dialogue="ap_sep", desc="What's water goes out at the bottom. What isn't stays on top, and runs over a lip into the skimmers' drums. It's the only thing down here that isn't dirty."); m.prop("barrel", 52, 42, name="Drum"); m.prop("barrel", 53, 42, name="Drum"); m.prop("dr_main_x", 50, 39, name="Pipe to the King's tank", desc="It's been there since the palace was built. There's a cock on it, and it's never been opened, because then somebody would've had to ask where it came from."); m.prop("pipe_cluster", 55, 39, solid=True, name="Pipes")
    m.prop("crate", 28, 48, name="Crate", container={"loot": "toolbox"}); m.prop("bone_pile", 46, 49, name="The new one", container={"items": [["val_watch", 1], ["coin", 12]]}, desc="He'd got all the way here. He'd only been down for a day, and nobody had asked him for his name yet.", use=["set_flag('ap_new')"])
    lamps(m, [(35, 38), (47, 40), (56, 46), (29, 39), (40, 30)], light=dict(DEAD, r=6.5, e=1.15), name="Lamp", desc="Behind thick glass, with wire round it."); m.zone("ap_sepz", 26, 38, 31, 13, name="Separator", indoor=True)
    for x in (36, 37, 38, 39): m.prop("sw_bars", x, 37, name="Rake")
    # ---------------- the wagon pits
    for x, y in ((8, 26), (16, 30), (9, 36), (17, 41)): m.prop("scrap_pile", x, y, name="Scrap")
    m.prop("machine_press", 19, 25, name="Wheel press"); m.prop("dr_main_x", 9, 31, name="Brake pipe"); m.prop("w_toolbox", 21, 34, name="Toolbox", container={"loot": "toolbox"}); m.prop("w_chest_locked", 7, 44, name="Paymaster's chest", container={"items": [["coin", 90], ["val_silver", 2]], "lock": 50}, desc="RAILWAY PROPERTY. It's been through the roof, a fire and a flood, and it's still shut."); m.prop("bone_pile", 15, 37, name="Big Karl", container={"items": [["crowbar", 1]]}, desc="You'd know him by the size of the boots. He was carrying something heavy, and didn't want to put it down.")
    for i, (x, y) in enumerate(((11, 28), (18, 36), (10, 41))): m.actor("giant_rat", x, y, id="ap_rat%d" % i, wander=3)
    lamps(m, [(14, 23), (6, 33), (20, 45)], light=dict(DEAD, r=5.5, e=.95), name="Lamp"); m.zone("ap_wagon", 6, 23, 17, 24, name="Wagon pits", indoor=True); m.door(14, 20, "metal", name="Wagon pits"); m.door(24, 42, "metal", name="Wagon pits")
    # ---------------- people
    P = {"if": FOLK}
    m.actor("ap_grete", 15, 10, id="ap_grete", face=2, **P); m.actor("ap_ott", 11, 9, id="ap_ott", face=0, **P); m.actor("ap_emil", 18, 13, id="ap_emil", face=4, **P); m.actor("ap_lohe", 67, 10, id="ap_lohe", face=6)
    m.actor("ap_kingman", 51, 44, id="ap_kingman", face=4, **{"if": "flag('ap_king')"})
    m.meta["voices"] = [{"id": "ap_tick", "sfx": "beetle_click", "x": 48, "y": 16, "db": -6, "fall": .9, "reach": 26, "gap": [1.5, 6], "if": "alive('ap_brood') and not flag('ap_burnt') and not flag('ap_cold')"}]
    masonry(m, every=5, skip=((26, 5, 60, 9),)); dirt(m, 30, kinds=("sw_litter_b", "sw_sludge_a", "sw_litter_a"), only=(F2, A))
    m.spawns = {"default": [9, 8], "ladder": [9, 8], "pit": [28, 11], "stoke": [66, 14], "sep": [51, 46]}
    return m

if __name__ == "__main__":
    build().save()
