"""The drains under Eisenheim (quest sew_high_water).
Run: python tools/maps/eisenheim_sewer.py            -> data/maps/eisenheim_sewer.json
The water stands high until the two sluices are open: "patches" lay mud where it has gone (docs/ARCHITECTURE.md, section 7).
Entrances: the manhole in the square, the outfall in the south wall, the hatch in the workshop (data/map_adds/sewer.json).
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map
from maps.e2 import room, enclose, say, txt

LOW1 = "num('sew_sluices') >= 1"
LOW2 = "num('sew_sluices') >= 2"
OIL = dict(color="#ffb060", r=6.5, e=1.25, flicker=.18, z=1.0, always=True)
CANDLE = dict(color="#ffa050", r=3, e=.7, flicker=.3, z=.5, always=True)
DEAD = dict(color="#d2b46a", r=4.2, e=.75, flicker=.55, z=2.0, always=True)


def build():
    m = Map("eisenheim_sewer", "The Drains under Eisenheim", 58, 46, floor="", outdoor=False, cutaway="all", region="iron_basin", weather=["clear"],
            music="dungeon_deep", amb="cave_drips", ambient=[.20, .22, .21], dark=16, spawn_face=2, water_look="sewage",
            wake="num('sew_sluices') < 2",
            first_enter=[txt("The drains", "Brick vaults, older than the town that empties itself into them. The air is warm and has been used before.\n\nThe channel is full to its lip. Something in it turns over, slowly, and goes on.")])
    m.mat = "brick"; m.mats = [(25, 26, 42, 37, "rock")]
    F, W, G = "concrete_cracked", "water", "metal_grate"

    # ---------------- floors
    room(m, 8, 20, 35, 22, W); room(m, 8, 23, 35, 24, F)                            # main collector and its walkway
    room(m, 2, 20, 7, 22, W); room(m, 2, 23, 7, 24, F)                              # outfall, behind the bars at x = 7
    room(m, 11, 8, 16, 13, F); room(m, 13, 14, 14, 19, F); room(m, 13, 20, 14, 22, G)      # shaft under the square, bridge
    room(m, 19, 8, 29, 14, "wood_planks"); room(m, 24, 15, 24, 15, F); room(m, 24, 16, 25, 19, F); room(m, 24, 20, 25, 22, G)      # the warden's post
    room(m, 9, 26, 15, 31, F); room(m, 9, 26, 12, 26, W); room(m, 14, 25, 14, 25, F)       # west sluice
    room(m, 18, 26, 23, 32, F); room(m, 18, 30, 21, 32, W); room(m, 20, 25, 20, 25, F)     # tool store, half under water
    room(m, 29, 25, 29, 27, F); room(m, 26, 28, 33, 35, "rock"); m.blob(29.5, 31.5, 2.2, "mud", only=("rock",))      # broken wall, the rats
    room(m, 34, 32, 35, 32, W); room(m, 36, 30, 41, 35, "rock")                            # flooded crawl, the still
    room(m, 36, 12, 50, 27, W); room(m, 36, 23, 37, 27, F); room(m, 36, 26, 50, 27, F); room(m, 49, 12, 50, 27, F)      # settling basin
    room(m, 41, 16, 45, 19, F); room(m, 42, 20, 43, 25, G)                                 # island and catwalk
    room(m, 51, 23, 51, 23, F); room(m, 52, 20, 56, 26, F); room(m, 52, 20, 54, 20, W)     # east sluice
    room(m, 45, 28, 45, 31, F); room(m, 43, 32, 47, 36, F)                                 # shaft under the workshop
    enclose(m)

    patch = lambda x, y, w, h, cond, floor="mud": m.meta.setdefault("patches", []).append({"x": x, "y": y, "w": w, "h": h, "floor": floor, "if": cond})
    patch(8, 22, 28, 1, LOW1); patch(2, 22, 5, 1, LOW1); patch(18, 30, 4, 3, LOW1)
    patch(8, 21, 28, 1, LOW2); patch(34, 32, 2, 1, LOW2)
    patch(36, 19, 5, 4, LOW2); patch(38, 21, 4, 5, LOW2); patch(44, 20, 5, 6, LOW2); patch(46, 17, 3, 3, LOW2)
    for x in (13, 24): m.meta["patches"].append({"x": x, "y": 20, "w": 2, "h": 3, "floor": G})      # the bridges stay

    # ---------------- masonry
    for x in (9, 17, 21, 28, 32): m.prop("sw_rib", x, 20)
    for x in (39, 43, 47): m.prop("sw_rib", x, 12)
    for y in (15, 19): m.prop("sw_rib", 36, y, 1)
    for x in (11, 19, 30): m.prop("sw_outlet", x, 20)
    for x in (41, 45): m.prop("sw_outlet", x, 12)
    m.prop("sw_outlet", 37, 12); m.prop("sw_outlet", 36, 17, 1); m.prop("sw_outlet", 2, 21, 1); m.prop("sw_outlet", 11, 26); m.prop("sw_outlet", 53, 20)
    for y in (20, 21, 22, 24): m.prop("sw_bars", 7, y, 1, name="Bars", desc="Iron bars as thick as a thumb, set into the brick before anybody now alive was born.")
    m.door(7, 23, "grate", id="sew_grate", name="Outfall grate", lock=45, key="sew_keys", use=["set_flag('sew_grate_open')", say("The grate swings out over the ledge and stays there. A little cold air comes in from outside.", "good")],
           desc="A door of bars across the walkway. It locks from both sides.")

    # ---------------- outfall
    m.exits.append({"x": 2, "y": 23, "w": 1, "h": 2, "to": "map:eisenheim:outfall", "name": "Out through the south wall"})
    m.light(2, 23, color="#a9bccb", r=6.5, e=1.9, z=1.6, shaft=dict(r=0))
    m.prop("sw_litter_b", 4, 23); m.prop("reed_clump", 3, 20, solid=False); m.prop("sw_sludge_b", 5, 24)

    # ---------------- shaft under the square
    m.prop("ladder_up", 13, 8, to="map:eisenheim:from_drain", name="Ladder to the square", desc="Rungs let into the brick. Far up there is a coin of daylight with two finger holes in it.")
    m.light(13, 9, color="#b7c6cf", r=5, e=1.7, z=2.4, shaft=dict(r=.55, h=3.0))
    m.prop("sw_sludge_a", 15, 12); m.prop("sw_litter_a", 12, 12); m.prop("water_puddle", 14, 10); m.prop("sw_litter_b", 16, 9)
    m.prop("sack_pile", 16, 8, name="Sacks", container={"items": [["water_dirty", 1], ["rope", 1]], "loot": "junk"}, desc="Somebody let these down on a rope and never came to fetch them.")
    m.prop("notice_board", 11, 10, r=1, name="Water board notice", text="DRAINS OF EISENHEIM\nMain collector, two sluices, one settling basin.\n\nOnly the drain warden may work the sluices.\nIn high water no person is to enter alone.\n\nUnder it, in chalk, in a careful hand: a stroke for every day since the fourteenth of October.")
    m.trigger("sew_foot", 13, 16, 2, 3, [say("The brick is worn to a polish at shoulder height, on one side only. Somebody has been leaning on this wall for forty years.", "info")])

    # ---------------- collector
    m.prop("sw_litter_a", 18, 23); m.prop("sw_sludge_b", 27, 24); m.prop("sw_litter_b", 33, 23); m.prop("sw_sludge_a", 10, 24); m.prop("water_puddle", 22, 24)
    m.prop("bone_pile", 34, 24, name="Bones", desc="A dog, or most of one. The bones are clean and have been put in order of size.")
    m.prop("lamp_bunker", 16, 23, light=DEAD, name="Drain lamp", desc="It has been about to go out since before the war.")
    m.trigger("sew_wake", 19, 23, 3, 2, [say("A long low ripple comes down the channel against the current. It stops when you stop.", "info"), "sfx('water_swirl')"], **{"if": "num('sew_sluices') < 2"})

    # ---------------- Irmel Sasse, drain warden
    m.door(24, 15, "wood", name="Warden's door", desc="A house door, painted green, in a sewer wall. There is a mat.")
    m.actor("sew_irmel", 23, 11, id="sew_irmel", face=2, **{"if": "not flag('sew_irmel_gone')"})
    m.prop("bed", 19, 8, name="Bed", desc="Made up tight as a drum, with a hot brick wrapped in flannel at the foot of it."); m.prop("f_wardrobe", 22, 8, r=1, name="Wardrobe", container={"items": [["coat", 1], ["cloth", 1]]}, use=["set_flag('sew_robbed')", "karma_add(-1)"], desc="A dead woman's clothes, brushed and mended.")
    m.prop("shelf", 23, 8, name="Preserves", container={"items": [["kraut", 2], ["canned_fish", 1], ["mushroom_grey", 2]]}, use=["set_flag('sew_robbed')", "karma_add(-1)"], desc="Jars with dates on them. She eats them in order.")
    m.prop("stove", 26, 8, name="Stove", desc="Its pipe goes up into the brick and comes out, she says, in somebody else's chimney. Forty years and nobody has asked why their kitchen is warm.")
    m.prop("shelf", 28, 8, name="Flow books", text="DRAINS OF EISENHEIM, FLOW BOOK\nForty-one volumes. Twice a day, every day, in the same upright hand.\n\nThe last page:\n14 Oct. 03:17. Pump stopped. Steps overhead, in pairs, from the square to the pump house. One hundred and five pairs and one over. One voice, humming. None came back.\n14 Oct. 06:00. Level plus 2.\n14 Oct. 18:00. Level plus 5. Nobody has pulled a chain all day.", use=["set_flag('sew_read_flow')"])
    m.prop("table", 25, 11, name="Table"); m.prop("w_lantern_t", 25, 12, light=OIL, solid=False, name="Lantern", desc="Trimmed, filled, and turned down as far as it will go.")
    m.prop("chair", 24, 11, solid=False); m.prop("barrel", 29, 14, name="Rain barrel", desc="A pipe comes down from some roof far above, and drips into a barrel of clear rainwater. A tin cup hangs on a nail. There is no tap on the main in here. Where one was, the pipe has been cut and hammered flat.", use=["give('rainwater', 2)"], once=True, used_text="You leave her the rest.")
    m.prop("f_tool_cabinet", 29, 10, r=1, name="Tool cabinet", container={"items": [["machine_oil", 1], ["wire", 2]], "loot": "toolbox", "lock": 30}, use=["set_flag('sew_robbed')", "karma_add(-1)"])
    m.prop("w_lantern", 19, 13, light=CANDLE, solid=False, name="Lantern")
    m.zone("sew_post", 19, 8, 11, 7, name="The warden's post", indoor=True)

    # ---------------- west sluice
    m.door(14, 25, "metal", name="Sluice chamber")
    gate = lambda pid, side: dict(id=pid, name="%s sluice" % side, state_sprite="sw_sluice_open", req="has_item('sew_sluice_key')", once=True, used_text="The gate is up. The water goes through under it without a word.",
        req_fail="The wheel will not turn. A bolt as long as your arm has been run through the spindle, and only a sluice key will draw it. It hangs in the tool store, if it hangs anywhere.",
        desc="An iron plate in an iron frame, holding back everything the town has not drunk.",
        use=["sfx('sluice')", "shake(6)", "add_num('sew_sluices', 1)", "set_flag('sew_last_w', %s)" % str(side == "West").lower(), "set_flag('sew_last_e', %s)" % str(side == "East").lower(), "add_time(1)", "goto_map('eisenheim_sewer', 'sluice_%s')" % side[0].lower()])
    m.prop("sw_sluice", 10, 26, solid=True, **gate("sew_sluice_w", "West"))
    m.prop("barrel", 15, 31); m.prop("crate", 9, 31, name="Crate", container={"loot": "junk"}); m.prop("sw_litter_a", 12, 29); m.prop("sw_sludge_a", 9, 28); m.prop("lamp_bunker", 15, 28, light=DEAD, name="Drain lamp")
    m.prop("sw_sludge_b", 11, 30)

    # ---------------- tool store
    m.door(20, 25, "metal", id="sew_store", name="Tool store", lock=35, key="sew_keys")
    m.prop("shelf", 18, 26, name="Tool shelf", container={"items": [["sew_sluice_key", 1], ["tool_kit", 1], ["machine_oil", 1]]}, desc="Rods, hooks, a coil of lead pipe, and on two nails of its own a T-shaped iron key as long as an arm.")
    m.prop("crate_large", 22, 26, name="Crate", container={"items": [["scrap_metal", 3], ["duct_tape", 1]], "loot": "toolbox"})
    m.prop("barrel", 23, 28); m.prop("sw_litter_b", 20, 29); m.prop("sw_sludge_b", 22, 31)
    m.actor("giant_rat", 22, 29, id="sew_rat1"); m.actor("giant_rat", 19, 28, id="sew_rat2")
    m.prop("footlocker", 19, 31, name="Locker under water", container={"items": [["ammo_9mm", 14], ["ammo_shells", 4], ["val_watch", 1]]}, **{"if": LOW1}, desc="It was under the water until an hour ago. It has a good seal.")

    # ---------------- the rats
    m.prop("rubble_pile", 28, 28, name="Fallen brick", desc="The wall came down here from the outside. Something wanted in."); m.keep.add((29, 26))
    for i, (x, y) in enumerate(((27, 33), (32, 29), (31, 34))): m.prop("sw_nest", x, y, solid=False, name="Nest", container={"loot": "wl_rat" if i else "junk"}, desc="Rags, straw, and what was in the pockets.")
    m.prop("sw_litter_a", 28, 29); m.prop("sw_litter_b", 33, 35); m.prop("bone_pile", 30, 33); m.prop("sw_sludge_a", 26, 31)
    for i, (x, y) in enumerate(((28, 32), (31, 31), (30, 34))): m.actor("giant_rat", x, y, id="sew_rat%d" % (i + 3), wander=2)
    m.actor("giant_rat", 32, 33, id="sew_rat6", face=5)
    m.trigger("sew_crawl", 32, 31, 2, 3, [say("The tunnel goes on to the east, under water up to the roof.", "info")], **{"if": "num('sew_sluices') < 2"})

    # ---------------- the still
    m.prop("w_purifier", 37, 30, name="Still", text="Copper, solder and a great deal of patience. The landlord of the Anvil made his plum schnapps down here, sold it upstairs as the last of the pre-war stock, and drew the water for it out of the basin.\n\nIt was the only thing in Eisenheim, that night, that nobody had put anything into.")
    m.prop("w_crate_bottles", 40, 30, name="Bottles", container={"items": [["schnapps_plum", 3], ["bottle_empty", 4], ["radiator_spirit", 1]]})
    m.prop("w_chest_locked", 41, 33, r=1, name="Strongbox", container={"items": [["coin", 85], ["val_silver", 1], ["ammo_357", 10]], "loot": "safe", "lock": 50}, desc="The landlord's own bank, and nobody ever audited it.")
    m.prop("w_lantern", 38, 34, solid=False, name="Lantern", desc="Dry."); m.prop("sack_pile", 36, 34, name="Plum stones", desc="Four sacks of plum stones. He could not throw them away where anybody would see."); m.prop("sw_litter_b", 39, 35)

    # ---------------- settling basin
    m.prop("valve_wheel", 43, 16, name="Float gauge", text="A brass float in an iron cage, and a scale on the wall behind it. NORMAL is a finger's width above the floor. The needle has gone past HIGH and bent against the pin.")
    m.prop("lamp_bunker", 50, 12, light=DEAD, name="Drain lamp"); m.prop("lamp_bunker", 36, 27, light=DEAD, name="Drain lamp")
    m.prop("barrel", 50, 17); m.prop("barrel", 50, 18); m.prop("sw_litter_a", 49, 20); m.prop("sw_sludge_a", 40, 27); m.prop("sw_sludge_b", 47, 26); m.prop("water_puddle", 49, 24)
    m.prop("footlocker", 41, 17, name="Gauge box", container={"items": [["battery", 2], ["filter_cartridge", 1]], "loot": "toolbox"})
    m.prop("w_flightcase", 45, 22, id="sew_case", name="Steel case, stencilled E-2", text="It lay on the floor of the basin, under the inlet from the main. The lid has been opened by a catch on a clockwork release.\n\nDRINKING WATER, RESIDENTIAL\nSEDATION, GENERAL. FOR 212 PERSONS.\nTo be introduced at 02:40. Wait for silence.\n\nTwelve glass necks in a foam tray, all of them empty. The form in the lid is stamped, and signed with a time instead of a name: 03:17.", use=["set_flag('sew_case')", "lore('sew_sedation')", "xp(40)"], **{"if": LOW2})
    m.prop("bone_pile", 39, 21, **{"if": LOW2}); m.prop("sw_sludge_a", 46, 20, **{"if": LOW2}); m.prop("sw_sludge_b", 40, 24, **{"if": LOW2}); m.prop("sw_litter_b", 48, 23, **{"if": LOW2}); m.prop("sw_sludge_a", 38, 20, **{"if": LOW2})
    m.prop("sw_sludge_b", 12, 22, **{"if": LOW1}); m.prop("sw_litter_a", 20, 22, **{"if": LOW1}); m.prop("sw_sludge_a", 29, 22, **{"if": LOW1}); m.prop("sw_litter_b", 33, 21, **{"if": LOW2}); m.prop("sw_sludge_a", 17, 21, **{"if": LOW2})

    # ---------------- east sluice
    m.door(51, 23, "metal", name="Sluice chamber")
    m.prop("sw_sluice", 52, 20, solid=True, **gate("sew_sluice_e", "East"))
    m.prop("lamp_bunker", 56, 22, light=DEAD, name="Drain lamp"); m.prop("f_lockers_red", 56, 20, r=1, name="Locker", container={"loot": "locker"}) ; m.prop("sw_litter_a", 53, 25); m.prop("sw_sludge_a", 52, 22)
    m.prop("chair", 55, 25, solid=False, face="-y", name="Chair", desc="Facing the gate. The seat is dusty and the arms are not.")

    # ---------------- shaft under the workshop
    m.prop("ladder_up", 45, 32, id="sew_hatch", name="Ladder to the workshop", desc="A short ladder to an iron hatch with a bolt on this side.", use=["set_flag('sew_hatch_open')", "sfx('door_metal')", "goto_map('eisenheim', 'from_workshop')"])
    m.prop("crate", 47, 32, name="Crate", container={"loot": "toolbox"}); m.prop("sw_litter_b", 43, 35); m.prop("barrel", 47, 36); m.prop("water_puddle", 45, 34)
    m.prop("fuse_box", 43, 32, solid=False, name="Lamp circuit", desc="One fuse of eleven is whole. Somebody has scratched a small face into the lid and kept it clean.")

    # ---------------- what lives in the basin
    free = "num('sew_sluices') >= 2 and not flag('sew_grate_open')"
    m.actor("sew_lodger", 46, 21, id="sew_lodger", face=2, **{"if": free + " and flag('sew_last_e')"})
    m.actor("sew_lodger", 21, 22, id="sew_lodger_w", face=2, **{"if": free + " and flag('sew_last_w')"})
    line = "The water goes down the wall a brick at a time. It takes an hour, and it makes the noise of a great many people leaving a hall.\\n\\n"
    def after(tid, x, y, w, h, cond, extra):
        m.trigger(tid, x, y, w, h, ["quest_set('sew_high_water', 20)" if "half" in tid else "quest_set('sew_high_water', 30)", "show_text('The water', '%s%s')" % (line, extra)], **{"if": cond})
    for side, r in (("w", (9, 28, 7, 4)), ("e", (52, 22, 5, 5))):
        o = "flag('sew_last_%s')" % side
        after("sew_half_" + side, *r, "num('sew_sluices') == 1 and " + o, "It stops a hand below the walkway. The other gate is still shut.")
    for side, r in (("w", (9, 28, 7, 4)), ("e", (52, 22, 5, 5))):
        after("sew_low_" + side, *r, "num('sew_sluices') >= 2 and not flag('sew_grate_open') and flag('sew_last_%s')" % side, "Then it is quiet, and in the quiet something that has been swimming all this time stands up.")
        after("sew_out_" + side, *r, "num('sew_sluices') >= 2 and flag('sew_grate_open') and flag('sew_last_%s')" % side, "Then it is quiet. Something long goes by outside the door, low down and in a hurry, and a good way off the outfall grate knocks once against the wall. Everything wants to leave by a door, if there is one.")

    # ---------------- where one comes in
    m.spawns = {"default": [14, 10], "from_market": [14, 10], "outfall": [4, 24], "from_workshop": [45, 34], "sluice_w": [12, 28], "sluice_e": [54, 23], "post": [24, 13]}
    return m


if __name__ == "__main__":
    build().save()
