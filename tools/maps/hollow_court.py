"""The Hollow Court (Berlin Hollows): the flooded session chamber and the body in the Chair. Lair of boss_hollow_king.
Run: python tools/maps/hollow_court.py      -> data/maps/hollow_court.json
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kladivo_works import level, room, enclose, door, say, txt, fixture, snap, LAMP_COLD, LAMP_WARM


ALWAYS = {"from": 0, "to": 24}
def hall(m, x0, y0, nx, ny, kind, order_n, order_w, corner):
    """the two rear walls of a hall, seven metres high (tools/art_lairs.py): nx lengths of four along y0 from x0 + 1, ny along x0 from y0 + 1, a column in the corner"""
    for i in range(nx):
        k = order_n[i % len(order_n)]; m.prop("bo_%swall_%s_x" % (kind, k), x0 + 1 + 4 * i, y0, name=WALLS[kind][k][0], desc=WALLS[kind][k][1], lint=False, **({"lit": ALWAYS} if kind == "c" or k == "a" else {}))
    for i in range(ny):
        k = order_w[i % len(order_w)]; m.prop("bo_%swall_%s_y" % (kind, k), x0, y0 + 1 + 4 * i, name=WALLS[kind][k][0], desc=WALLS[kind][k][1], lint=False, **({"lit": ALWAYS} if kind == "c" or k == "a" else {}))
    if corner: m.prop(corner, x0, y0, name="Column", lint=False)
WALLS = {"c": {"a": ("A window", "A tall window with green drapes. There is no daylight behind it, and there never was: behind the glass is a wall, painted the colour of an evening."),
               "b": ("The seal of the House", "An open hand in a ring of thirty spokes. Four of the spokes have gone black. Nobody living could tell you which countries they were."),
               "c": ("Former Chairs", "Five portraits and a pale place where the sixth hung. Somebody has cut the face out of each of them, neatly, and kept it.")},
         "k": {"a": ("A box", "Red plush, gilt, a small lamp. There is a pair of opera glasses on the ledge, and they are pointing at you."),
               "b": ("The singing wall", "A plaster mask with its mouth open, five plaster candles below it. All along the hall they are singing the same vowel."),
               "c": ("Where the plaster fell", "The plaster has come down. It fell on the beat, going by the crack.")}}


def build():
    m = level("hollow_court", "The Hollow Court", 54, 50, "plaster", "berlin_hollows", music="dungeon_deep", amb="cave_drips",
              ambient=[0.32, 0.34, 0.38], dark=12, spawn_face=5,
              first_enter=[txt("The Session Chamber", "The stair goes down past a cloakroom where three hundred coats still hang, each on its numbered hook.\n\nBelow, the chamber is ankle deep in black water. The benches rise out of it in a horseshoe. On every bench somebody is sitting, very upright, facing the dais.\n\nNobody turns round. The member for whichever seat you are standing behind is listening to the Chair.")])
    # ---- floors
    room(m, 8, 6, 36, 30, "carpet_red")                # the chamber: 29 by 25
    room(m, 16, 13, 28, 30, "mud")                     # the well of the house and the gangway: silt, where the water stood
    room(m, 14, 7, 30, 11, "wood_planks")              # the dais
    room(m, 13, 32, 31, 44, "tiles_dark")              # stair hall and cloakroom, wall to wall with the chamber
    room(m, 6, 36, 11, 43, "concrete")                 # drain room
    room(m, 12, 39, 12, 39, "concrete")
    room(m, 33, 35, 44, 44, "carpet_red"); room(m, 33, 32, 36, 34, "carpet_red")      # members' tea room, its counter in the alcove
    room(m, 32, 39, 32, 39, "tiles_dark")
    room(m, 38, 8, 40, 33, "wood_planks")              # public gallery, along the east side (the way round)
    room(m, 39, 34, 39, 34, "wood_planks")
    room(m, 42, 6, 51, 14, "carpet_red")               # the Chair's robing room
    room(m, 41, 10, 41, 10, "wood_planks"); room(m, 37, 9, 37, 9, "wood_planks")
    enclose(m, 90)
    hall(m, 8, 6, 7, 6, "c", "acabaca", "acaaca", "bo_column_c")
    # ---- doors
    door(m, 22, 31, "wood", floor="carpet_red", open=True, name="Members' entrance", desc="MEMBERS ONLY. The brass is green.")
    door(m, 12, 39, "metal", name="Drainage", desc="DRAINAGE. STAFF.")
    door(m, 32, 39, "wood", name="Tea room", desc="MEMBERS' TEA ROOM. STRANGERS WILL BE ASKED TO WITHDRAW.")
    door(m, 39, 34, "wood", floor="wood_planks", name="Gallery door", desc="PUBLIC GALLERY. Visitors are reminded that they may not address the House.")
    door(m, 41, 10, "wood", floor="wood_planks", name="Robing room", desc="THE CHAIR. Nobody has knocked for a long time.")
    door(m, 37, 9, "wood", floor="wood_planks", lock=50, name="Door beside the Chair", desc="The Chair's own door, at the end of the dais. Locked from the robing room side.")
    # ---- stair hall: the stair comes down in the south, the cloakroom is along the west wall
    m.exit(20, 44, 5, 1, to="world")
    m.spawn("default", 22, 42); m.spawn("from_world", 22, 42)
    m.prop("counter", 16, 33, name="Cloakroom", text="Three hundred numbered hooks, three hundred coats, gone to felt. On the counter a saucer of brass tokens. One hook is empty: number 1. He kept his coat on.")
    m.prop("bo_coats_y", 13, 32, name="Coats", desc="Three hundred coats on numbered hooks, gone to felt. They still smell of rain.")
    m.prop("bo_coats_y", 13, 36, name="Coats", desc="Row two. A child's coat hangs among them. The House did not admit children."); m.prop("bo_coats_y", 15, 36, name="Coats", desc="Row three. Somebody has buttoned every one of them up to the neck.")
    m.container("locker", 18, 32, items=[["junk_forms", 2], ["val_ring", 1], ["coin", 40]], name="Usher's cupboard")
    m.prop("bo_candelabra", 20, 32, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM)); m.prop("bo_candelabra", 25, 32, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM))
    m.prop("statue_broken", 30, 33, name="A founder", desc="One of the founders, as far as the waist. The rest of him is used as a doorstop in the tea room.")
    m.prop("bench", 30, 36, face="w"); m.prop("bench", 30, 42, face="w")
    m.prop("notice_board", 27, 32, name="Order of business", text="CLOSED SESSION - 6 NOVEMBER 2073\n\n1. Report of the Continuity Office\n2. Allocation of places\n3. Any other business\n\nThe House sat at 21:00. There is no record that it rose.")
    # ---- the chamber: the dais, the Table, the benches round three sides of it
    m.prop("bo_chair_x", 21, 7, id="hc_chair", name="The Chair", desc="Oak, green leather, a canopy with the seal. The seat is worn to the shape of one man.", text="The bench of the House. A carafe, furred green. A glass, full, and the water in it clean. A card in a brass holder: DR. W. ADELUNG - CHAIR.")
    m.actor("boss_hollow_king", 22, 10, id="hc_king", face=2)
    for x in (18, 26): m.prop("bo_candelabra", x, 8, name="Candelabra", lit=ALWAYS, light=dict(color="#ffcf8a", r=6.5, e=.9, flicker=.14, z=1.9), desc="Electric candles. They flicker because somebody once thought that would be dignified.")
    for x in (15, 29): m.prop("bo_column_c", x, 8, name="Column", lint=False)
    fixture(m, "boss_hollow_king", "hc_clerk_desk", 20, 14, piece="bo_table_x", lit=ALWAYS, light=dict(color="#d8f0b0", r=4.5, e=.7, flicker=.03, z=1.6))
    k = 0
    for x, f in ((11, "f"), (13, "f"), (30, "b"), (32, "b")):                       # left and right of the well, looking at each other
        for y in (14, 18, 22):
            k += 1; m.prop("bo_bench_%s%s_y" % (f, "ab"[(k * 5 // 3) % 2]), x + (1 if f == "b" else 0), y, name="Bench of the House", desc="Green leather, a brass plate for every member. The leather is dented where they sat.", view=True, lint=False)
    for y in (26, 28):                                                              # and opposite the Chair, with the gangway between them
        for x in (13, 16, 26, 29): k += 1; m.prop("bo_bench_b%s_x" % "ab"[(k * 5 // 3) % 2], x, y, name="Bench of the House", desc="Green leather, a brass plate for every member. NOT TO BE OCCUPIED BY STRANGERS.", view=True, lint=False)
    for x in (18, 25): m.prop("bo_rail_x", x, 24, name="The bar of the House", desc="A brass rail. Beyond it one has to be somebody.", see_through=True)
    for i, (x, y, f) in enumerate(((12, 15, 7), (29, 16, 5), (12, 20, 7), (29, 21, 5), (15, 27, 6), (27, 27, 6))):      # they stand when he stands
        m.actor("boss_court_hollow", x, y, id="hc_member%d" % (i + 1), face=f)
    m.prop("bo_chandelier", 24, 19, name="Fallen chandelier", desc="It came down during a speech. Nobody interrupted.", see_through=True)
    for x, y in ((18, 18), (20, 22), (27, 24), (17, 30), (23, 27), (24, 16)): m.prop("water_puddle", x, y)
    m.prop("rubble_pile", 35, 29, solid=False, flat=True, lint=False)
    for x, y in ((10, 12), (34, 12), (10, 25), (34, 25)): m.light(x, y, color="#bfe0ff", r=9, e=.9, flicker=.05, z=2.6)
    m.light(22, 9, color="#ffe0a0", r=8, e=1.15, z=3.0); m.light(22, 20, color="#a8c8e0", r=11, e=.8, flicker=.04, z=3.0)
    m.trigger("hc_rail", 19, 26, 7, 2, [say("You are standing at the brass rail where a member waits to be recognised. At the far end of the chamber, something very tall is sitting quite still, and the whole room is arranged around the direction it is facing.", "quest")])
    # ---- drain room
    fixture(m, "boss_hollow_king", "hc_pump", 7, 37)
    m.prop("pipe_cluster", 6, 42); m.prop("water_tank", 10, 36); m.prop("lamp_bunker", 11, 42); m.prop("f_tool_cabinet", 9, 36, name="Tool cabinet")
    # ---- tea room: two aldermen who have never been told that the sitting goes on
    for x, y in ((36, 37), (41, 37), (36, 41), (41, 41)):
        m.prop("f_table_round", x, y, name="Tea table", desc="Cups, saucers, a sugar bowl. The tea has dried to a brown ring, and the ring has been stirred."); m.prop("chair", x - 1, y, view=True, solid=False); m.prop("chair", x + 1, y, view=True, solid=False)
    m.prop("counter", 33, 32, name="Tea counter", desc="TEA, COFFEE, BOVRIL. MEMBERS ARE ASKED TO SIGN FOR BUNS."); m.container("fridge", 36, 32, items=[["coffee_real", 1], ["tea_nettle", 2], ["junk_cup", 2]], name="Pantry cupboard")
    m.container("f_sideboard", 42, 35, items=[["val_ring", 1], ["coin", 65], ["wine_prewar", 1]], name="Sideboard", desc="Silver, or something that was told it was silver.")
    m.prop("bo_candelabra", 39, 35, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM)); m.actor("hollow_alderman", 38, 39, id="hc_alderman1", face=3); m.actor("hollow_alderman", 43, 43, id="hc_alderman2", face=5)
    # ---- public gallery and robing room
    for y in (12, 15, 18, 24, 27, 30): m.prop("chair", 40, y, view=True, solid=False, name="Gallery seat", desc="PUBLIC GALLERY. A folded programme lies on it.")
    m.prop("notice_board", 38, 21, name="A view of the chamber", text="From up here you can see all of it: the horseshoe of benches, the black water, three hundred bowed heads, and the one head that is not bowed.\n\nNothing down there looks up. The gallery was built so that the public could watch without being part of the proceedings. It still works.")
    m.container("safe", 43, 6, items=[["bs_chair_signet", 1], ["val_medal", 1], ["coin", 220]], lock=60, name="Robing room safe")
    m.container("footlocker", 50, 7, items=[["coil_pistol", 1], ["ammo_coil", 12], ["medkit", 1]], name="Protection officer's case")
    m.prop("desk", 46, 9, name="His desk", use=["lore('bs_hollow_king')", "xp(60)"], text="A fountain pen, a blotter, a framed photograph turned face down. Under the blotter, one typed sheet:\n\nPLACES: 11,400. MEMBERS AND HOUSEHOLDS: 9,870. STAFF, ESSENTIAL: 1,530. PUBLIC: 0.\n\nIn the margin, in ink: And one for the Chair. Do not minute this.")
    m.prop("rg_chair_chief", 46, 8, name="His chair", view=True, solid=False); m.container("f_wardrobe", 48, 6, items=[["val_watch", 1], ["junk_cigarettes", 1]], name="Robes", desc="Four identical robes. The fifth hanger is empty.")
    m.prop("bo_coats_x", 44, 14, name="Robes of office", desc="Black silk, gold thread, moth."); m.prop("bo_candelabra", 45, 6, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM)); m.prop("statue_broken", 50, 12, name="Bust of the first Chair")
    m.meta["boss"] = {"hc_king": {"summon": snap(m, [(21, 30), (23, 30), (10, 29), (34, 29)])}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("hollow_court", "OK" if build() else "HAS PROBLEMS")
