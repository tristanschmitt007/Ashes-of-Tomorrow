"""Mutterschacht (Salt Kingdoms): the Cradle under the Red Orchard, and what grew in it. Lair of boss_mother.
Run: python tools/maps/mutterschacht.py      -> data/maps/mutterschacht.json
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kladivo_works import level, room, enclose, door, say, txt, fixture, snap, LAMP_COLD, GLOW_GREEN

GLOW_PALE = dict(color="#ffd8c8", r=5, e=.6, flicker=.08, z=1.0, always=True)


def build():
    m = level("mutterschacht", "Mutterschacht", 42, 42, "rock", "salt_kingdoms", music="dungeon_deep", amb="cave_drips",
              ambient=[0.20, 0.20, 0.24], dark=14, spawn_face=0,
              first_enter=[txt("Mutterschacht", "The shaft comes down through salt, then through something that is not salt: a pale crust over the rock, warm to the hand, with threads in it as fine as hair.\n\nBelow the last ladder the old foundry begins. The machines are dead and furred white. But there is a hum in the floor, slow and even, and the air smells of bread.\n\nSmall quick things are moving in the dark ahead. They are keeping pace with you. They have not decided anything yet.")])
    # ---- caves
    m.blob(21, 37, 3.2, "rock", rough=.2)              # foot of the shaft
    room(m, 19, 38, 23, 40, "rock")
    room(m, 20, 29, 22, 35, "rock")                    # tunnel north
    m.blob(21, 17, 10.5, "mud", rough=.18)             # the Cradle
    m.blob(21, 11, 5.5, "rock", rough=.1)
    room(m, 31, 18, 35, 19, "rock")                    # tunnel to the pump chamber
    room(m, 34, 15, 39, 22, "concrete_cracked")        # pump chamber
    room(m, 12, 37, 18, 37, "metal_grate")             # catwalk (the way round): west, then north
    room(m, 4, 5, 5, 37, "metal_grate")
    room(m, 6, 37, 11, 37, "metal_grate")
    room(m, 6, 5, 14, 5, "metal_grate")
    room(m, 14, 2, 27, 5, "concrete_cracked")          # foundry control room, above and behind her
    room(m, 16, 22, 26, 27, "mud")
    for x, y in ((17, 15), (25, 15), (15, 20), (27, 20), (21, 22)): m.fl[y][x] = "toxic"
    enclose(m)
    # ---- shaft
    m.prop("ladder_up", 21, 39, name="Shaft ladder", solid=False, flat=True, desc="Forty metres of salt-eaten rungs, and daylight the size of a coin.")
    m.exit(19, 40, 5, 1, to="world")
    m.spawn("default", 21, 37); m.spawn("from_world", 21, 37)
    m.container("corpse_bag", 23, 36, items=[["bs_brood_scent", 1], ["water_clean", 2], ["junk_cigarettes", 1]], name="Pilgrim", desc="A Child of Ash, laid out neatly with the hands crossed. No wound. A stoppered flask is tucked into the belt, and a card: FOR THE NEXT ONE. WEAR IT AND SHE WILL NOT MIND YOU.")
    m.prop("lamp_floor", 19, 36, light=dict(LAMP_COLD))
    m.prop("sign_post", 23, 38, name="Foundry plate", text="CRADLE - TISSUE FOUNDRY, PILOT\n\nOutput to date: 0 bodies fit for issue.\nProject assessment: too slow. Recommend Press.\nInstruction: maintain nutrient feed pending decision.\n\nThe decision is not recorded.")
    m.trigger("mb_tunnel", 20, 29, 3, 2, [say("The tunnel opens into a cavern the size of a church. Somebody stands at the far end of it, drinking, with her back to you. What you took for the cavern wall was her back.", "quest")])
    # ---- the Cradle
    m.actor("boss_mother", 21, 9, id="mb_mother", face=4)
    for i, (x, y) in enumerate(((16, 14), (26, 14), (14, 19), (28, 19))):
        m.actor("boss_broodling", x, y, id="mb_brood%d" % (i + 1), wander=2)
    fixture(m, "boss_mother", "mb_feed_line", 13, 17)
    m.prop("pipe_cluster", 28, 16, name="Feed line", desc="A feed line as thick as your leg, pulsing slowly. It is warm.")
    m.prop("cryo_pod", 17, 10, name="Growth cell", desc="A growth cell from the pilot plant, cracked open from the inside a hundred years ago. Whatever was in it did not stay that size.")
    m.prop("cryo_pod_open", 25, 10); m.prop("specimen_tank", 12, 15, light=dict(GLOW_GREEN))
    for x, y in ((19, 13), (24, 18), (17, 23), (23, 25)): m.prop("mushroom_glow", x, y)
    for x, y in ((15, 12), (27, 12), (21, 14)): m.light(x, y, **GLOW_PALE)
    m.prop("bone_pile", 25, 24); m.prop("bone_pile", 18, 19)
    # ---- pump chamber
    fixture(m, "boss_mother", "mb_pump", 37, 16)
    m.prop("generator", 37, 20, name="Feed pump 4 of 4", desc="Seized solid. A bird has nested in the flywheel, and left again, a long time ago.")
    m.prop("pipe_cluster", 34, 21); m.prop("lamp_bunker", 39, 15)
    m.container("locker", 34, 15, items=[["scrap_metal", 3], ["duct_tape", 1], ["gland_adrenal", 1]], name="Fitter's locker")
    # ---- catwalk and control room
    m.prop("vent", 13, 37, name="Catwalk gate", solid=False, flat=True, text="INSPECTION WALKWAY. The gate hangs open. The walkway runs round the outside of the cavern to the old control room, high up and behind her. The grating is sound. The handrail is not.")
    m.container("safe", 15, 2, items=[["bs_cradle_graft", 1], ["chem_reagent", 3], ["medkit", 2], ["coin", 90]], lock=45, name="Sample safe")
    m.prop("console", 20, 2, name="Foundry console", use=["lore('bs_mother')", "xp(60)"], text="NUTRIENT FEED: 1 OF 4 PUMPS.\nMASS: OUT OF RANGE.\nVIABLE EMPTY BODIES: 0 ISSUED. STOCK: SEE MASS.\n\nThe last operator has typed a note under the readout:\n\nShe is not a fault. She is what we asked for, all at once. I am turning nothing off. Somebody may need her.")
    m.prop("console_broken", 24, 2); m.prop("lamp_bunker", 26, 5, light=dict(LAMP_COLD)); m.prop("chair", 21, 4)
    m.prop("notice_board", 17, 5, name="Window on the cavern", text="A slot of armoured glass looks down on her from behind. From here she is only a pale hill, rising and falling very slowly. The small things in the dark do not look up. Nothing has come this way in their lifetimes.")
    m.meta["boss"] = {"mb_mother": {"summon": snap(m, [(13, 13), (27, 12), (11, 20), (26, 21)])}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("mutterschacht", "OK" if build() else "HAS PROBLEMS")
