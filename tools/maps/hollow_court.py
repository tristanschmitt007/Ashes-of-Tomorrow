"""The Hollow Court (Berlin Hollows): the flooded session chamber and the body in the Chair. Lair of boss_hollow_king.
Run: python tools/maps/hollow_court.py      -> data/maps/hollow_court.json
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kladivo_works import level, room, enclose, door, say, txt, fixture, snap, LAMP_COLD, LAMP_WARM


def build():
    m = level("hollow_court", "The Hollow Court", 42, 42, "plaster", "berlin_hollows", music="dungeon_deep", amb="cave_drips",
              ambient=[0.22, 0.25, 0.30], dark=12, spawn_face=0,
              first_enter=[txt("The Session Chamber", "The stair goes down past a cloakroom where three hundred coats still hang, each on its numbered hook.\n\nBelow, the chamber is ankle deep in black water. The benches rise out of it in a horseshoe. On every bench somebody is sitting, very upright, facing the dais.\n\nNobody turns round. The member for whichever seat you are standing behind is listening to the Chair.")])
    # ---- floors
    room(m, 15, 33, 27, 40, "tiles_dark")              # stair hall and cloakroom
    room(m, 20, 29, 22, 32, "tiles_dark")              # members' entrance
    room(m, 8, 8, 34, 28, "carpet_red")                # the chamber
    room(m, 10, 16, 32, 26, "mud")                     # the flooded well of the house
    room(m, 17, 8, 25, 11, "wood_planks")              # the dais
    room(m, 2, 15, 6, 21, "concrete")                  # drain room
    room(m, 28, 36, 37, 37, "tiles_dark")              # stair to the public gallery (the way round)
    room(m, 36, 4, 38, 37, "wood_planks")              # public gallery, east side
    room(m, 21, 6, 21, 6, "wood_planks")
    room(m, 22, 4, 36, 5, "wood_planks")               # gallery, behind the dais
    room(m, 15, 1, 27, 5, "carpet_red")                # the Chair's robing room
    enclose(m)
    # ---- doors
    door(m, 21, 28, "wood", floor="carpet_red", open=True, name="Members' entrance", desc="MEMBERS ONLY. The brass is green.")
    door(m, 7, 18, "metal", name="Drainage", desc="DRAINAGE. STAFF.")
    door(m, 21, 7, "wood", floor="wood_planks", lock=50, name="Door behind the Chair", desc="The Chair's own door, behind the dais. Locked from the robing room side.")
    # ---- stair hall
    m.exit(19, 40, 5, 1, to="world")
    m.spawn("default", 21, 38); m.spawn("from_world", 21, 38)
    m.prop("counter", 16, 34, name="Cloakroom", text="Three hundred numbered hooks, three hundred coats, gone to felt. On the counter a saucer of brass tokens. One hook is empty: number 1. He kept his coat on.")
    m.prop("lamp_floor", 26, 34, light=dict(LAMP_WARM)); m.prop("bench", 17, 40); m.prop("statue_broken", 26, 39)
    m.prop("notice_board", 23, 33, name="Order of business", text="CLOSED SESSION - 6 NOVEMBER 2073\n\n1. Report of the Continuity Office\n2. Allocation of places\n3. Any other business\n\nThe House sat at 21:00. There is no record that it rose.")
    m.container("locker", 16, 39, items=[["junk_forms", 2], ["val_ring", 1], ["coin", 40]], name="Usher's cupboard")
    # ---- the chamber
    m.actor("boss_hollow_king", 21, 10, id="hc_king", face=4)
    for i, (x, y) in enumerate(((13, 14), (29, 14), (12, 19), (30, 19), (17, 23), (25, 23))):
        m.actor("boss_court_hollow", x, y, id="hc_member%d" % (i + 1), face=0)
    for y in (14, 18, 22):
        for x in (11, 14, 26, 30):
            m.prop("bench", x, y + (1 if x in (14, 26) else 0))
    m.prop("desk", 21, 12, name="The bench", solid=True, text="The bench of the House. A carafe, furred green. A glass, full, and the water in it clean. A card in a brass holder: DR. W. ADELUNG - CHAIR.")
    fixture(m, "boss_hollow_king", "hc_clerk_desk", 15, 12)
    for x, y in ((13, 18), (20, 20), (27, 21), (17, 25), (24, 17)): m.prop("water_puddle", x, y)
    for x, y in ((9, 9), (33, 9), (9, 27), (33, 27)): m.prop("lamp_floor", x, y, light=dict(LAMP_COLD))
    m.light(21, 9, color="#ffe0a0", r=6, e=.9, z=2.6)
    m.trigger("hc_rail", 19, 26, 5, 2, [say("You are standing at the brass rail where a member waits to be recognised. At the far end of the chamber, something very tall is sitting quite still, and the whole room is arranged around the direction it is facing.", "quest")])
    # ---- drain room
    fixture(m, "boss_hollow_king", "hc_pump", 3, 16)
    m.prop("pipe_cluster", 2, 20); m.prop("lamp_bunker", 6, 15)
    # ---- public gallery and robing room
    m.prop("stairs_up", 28, 36, name="Gallery stair", solid=False, flat=True, text="PUBLIC GALLERY. Visitors are reminded that they may not address the House.")
    for y in (10, 16, 24, 30): m.prop("chair", 38, y)
    m.prop("notice_board", 37, 20, name="A view of the chamber", text="From up here you can see all of it: the horseshoe of benches, the black water, three hundred bowed heads, and the one head that is not bowed.\n\nNothing down there looks up. The gallery was built so that the public could watch without being part of the proceedings. It still works.")
    m.container("safe", 16, 2, items=[["bs_chair_signet", 1], ["val_medal", 1], ["coin", 220]], lock=60, name="Robing room safe")
    m.container("footlocker", 26, 2, items=[["coil_pistol", 1], ["ammo_coil", 12], ["medkit", 1]], name="Protection officer's case")
    m.prop("desk", 20, 2, name="His desk", use=["lore('bs_hollow_king')", "xp(60)"], text="A fountain pen, a blotter, a framed photograph turned face down. Under the blotter, one typed sheet:\n\nPLACES: 11,400. MEMBERS AND HOUSEHOLDS: 9,870. STAFF, ESSENTIAL: 1,530. PUBLIC: 0.\n\nIn the margin, in ink: And one for the Chair. Do not minute this.")
    m.prop("lamp_floor", 24, 4, light=dict(LAMP_WARM)); m.prop("chair", 21, 3)
    m.meta["boss"] = {"hc_king": {"summon": snap(m, [(9, 13), (33, 13), (9, 24), (33, 24)])}}
    ok = m.validate()
    m.seats((21, 11), prop="rg_chair_chief", name="The King's chair"); m.seats((15, 11), name="Chair")
    m.save()
    return ok


if __name__ == "__main__":
    print("hollow_court", "OK" if build() else "HAS PROBLEMS")
