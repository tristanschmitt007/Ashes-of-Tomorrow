"""The Mirror Field (Glass Heath, hidden): ground zero. The ground ran like water for a second and stood still again, and some of it stood still in the air. Lair of boss_glass_walker.
Run: python tools/maps/spiegelgrund.py      -> data/maps/spiegelgrund.json
The panes, the crowns of glass, the shadows and the mirrors are tools/art_lairs.py. The panes stand in rings round the middle and look at it."""
import sys, os, math, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import maplib
from maplib import Map
from kladivo_works import say, txt, fixture, snap

maplib.FLOORS += [f for f in ("heather_ground", "glass_ground") if f not in maplib.FLOORS]
GX, GY = 46, 40
PALE = dict(color="#bfe8ff", r=6, e=.7, flicker=.04, z=1.4, always=True)


def build():
    R = random.Random(11401)
    m = Map("spiegelgrund", "The Mirror Field", 96, 84, floor="heather_ground", region="glass_heath", biome="glassfield", music="dungeon_deep", amb="wind", weather=["clear", "fog", "overcast"],
            first_enter=[txt("The Mirror Field", "The heather stops at a line, as if somebody had drawn it. Behind the line the ground is glass.\n\nIt ran like water, once, for about a second. Then it stood still, and some of it stood still in the air: sheets taller than a man, in rings, one behind the other, and every one of them faces the same point.\n\nYou can see yourself walking in them. In the third ring you are a little early.")])
    m.patches("sand", 14, 2.5, 6); m.patches("gravel", 9, 1.5, 4)
    m.blob(GX, GY, 36, "ash", rough=.10); m.blob(GX, GY, 32, "glass_ground", rough=.08)
    m.road([(46, 83), (47, 72), (45, 62), (46, 52)], "gravel", width=3); m.blob(GX, GY, 5, "ash", rough=.25)
    # ---- the relay station: its roof was lifted off and came down as rain
    for x in range(55, 65):
        for y in range(24, 31): m.fl[y][x] = "concrete_cracked"
    m.wall(54, 23, 65, 23, "concrete"); m.wall(54, 24, 54, 31, "concrete"); m.wall(65, 23, 65, 27, "concrete"); m.wall(54, 31, 58, 31, "concrete"); m.wall(63, 31, 65, 31, "concrete")
    fixture(m, "boss_glass_walker", "sg_core_rack", 56, 24); m.prop("server_rack", 58, 24, name="Relay rack", desc="Dead. The glass has run into it from above and set."); fixture(m, "boss_glass_walker", "sg_logbook", 61, 25)
    m.prop("chair", 61, 26, view=True, solid=False, name="Duty operator's chair", desc="There is a pale shape of a person on the backrest. The rest of the chair is black."); m.prop("bunk", 55, 27, name="Bunk"); m.prop("console_broken", 63, 24, name="Dead console")
    m.container("f_locker_green", 55, 30, items=[["electronics", 3], ["wire", 3], ["power_cell", 2], ["medkit", 1]], lock=40, name="Relay stores"); m.container("safe", 64, 29, items=[["coin", 160], ["ammo_core", 6], ["val_watch", 1]], lock=55, name="Relay safe", desc="The door has been polished by the blast. Somebody's fingerprint is in it.")
    m.prop("radio_mast", 67, 25, name="Relay mast", desc="Forty metres of it lay down in the same second and pointed away from the middle. What still stands is the foot.")
    fixture(m, "boss_glass_walker", "sg_grid", 56, 34)
    # ---- two mirrors that can be turned to face each other, the middle between them
    fixture(m, "boss_glass_walker", "sg_mirror", 37, 44, piece="bo_helio_y"); m.prop("bo_helio_x", 52, 33, name="Second mirror", desc="The other one of the pair. It has been turned by the wind for a hundred and twenty-four years and still runs like a watch.")
    # ---- rings of glass: high ones behind the middle, lower ones in front of it, so that one sees what stands there
    gang = lambda x, y: abs(x - 46) < 4 and y > 44
    for r, k, off in ((11, 7, .3), (17, 12, .1), (23, 16, .5), (29, 19, .2)):
        for i in range(k):
            a = 2 * math.pi * (i + off) / k + R.uniform(-.06, .06); x, y = round(GX + r * math.cos(a) + R.uniform(-.8, .8)), round(GY + r * math.sin(a) + R.uniform(-.8, .8)); along = "y" if abs(math.cos(a)) > abs(math.sin(a)) else "x"
            back = (x - GX) + (y - GY) < 3; kind = R.choice("aadd" if back and r > 11 else "ac" if back else "bcb"); w = {"c": 3}.get(kind, 2); sz = (w, 1) if along == "x" else (1, w)
            if gang(x, y) or 51 < x < 68 and 20 < y < 36: continue
            if all(m.free(x + p, y + q) for p in range(-1, sz[0] + 1) for q in range(-1, sz[1] + 1)):
                m.prop("bo_pane_%s_%s" % (kind, along), x, y, name="Standing glass", see_through=True, lint=False, desc=R.choice(("You see yourself in it, walking. You are standing still.", "A sheet of glass, as thick as a hand at the foot. Near the top there is a bird in it.", "It rings when the wind goes round it, just below what one can hear.", "Somebody has written a name on it with a finger, from the inside.")))
    for x, y, k in ((40, 33, "a"), (30, 50, "b"), (62, 47, "a"), (27, 30, "a"), (58, 60, "b"), (35, 62, "a"), (69, 40, "b"), (49, 17, "a"), (22, 42, "b")):
        if m.free(x - 1, y - 1, 5, 5): m.prop("bo_splash_" + k, x, y, name="Crown of glass", see_through=True, desc="A drop fell here, the size of a cart. It is still splashing.")
    for x, y, k, d in ((44, 28, "a", "x"), (36, 30, "b", "x"), (31, 38, "c", "y"), (48, 24, "b", "x"), (25, 36, "a", "y"), (39, 22, "c", "x"), (33, 43, "a", "y"), (52, 19, "a", "x")):
        if m.free(x, y, 2, 2): m.prop("bo_shadow_%s_%s" % (k, d), x, y, name="A shadow", solid=False, flat=True, lint=False, desc={"a": "Somebody stood here. The sand behind them did not turn to glass.", "b": "Two people stood here. One of them was small, and was pointing at something.", "c": "Somebody had got off a bicycle to look."}[k])
    # ---- what walks here
    m.actor("boss_glass_walker", GX, GY, id="sg_walker", face=1)
    for i, (x, y, f) in enumerate(((26, 46, 0), (28, 49, 7), (68, 50, 4), (66, 53, 5), (50, 64, 5), (38, 20, 2))): m.actor("glass_walker", *snap(m, [(x, y)])[0], id="sg_one%d" % (i + 1), face=f)
    m.light(GX, GY, **dict(PALE, r=8)); m.light(56, 27, **dict(PALE, color="#a0ffd8", r=4)); [m.light(x, y, **PALE) for x, y in ((31, 33), (60, 52), (35, 60), (66, 36), (44, 20))]
    # ---- those who came to see it
    m.container("handcart", 41, 66, items=[["scrap_metal", 4], ["val_ring", 1], ["coin", 55], ["water_clean", 1]], name="A cart, up to its axles", desc="A glazier's cart. He had come to fetch some of it. It had set round his wheels by the morning.")
    m.prop("tent", 52, 74, name="Glazier's tent"); m.prop("campfire", 50, 72, unlit=True, name="Cold fire"); m.container("footlocker", 55, 76, items=[["tool_kit", 1], ["bandage", 2], ["vodka", 1]], name="Glazier's box")
    m.prop("grave_marker", 53, 71, name="A note under a stone", use=["lore('bs_walker')", "xp(40)"], text="Went in with a lamp on the night of the full moon. Counted eleven of me in the glass.\n\nOn the way back there were twelve, and one of them had the lamp.\n\nIf you have to go, go with no lamp, on a night with no moon. And do not go.")
    m.prop("sign_radiation", 43, 78, name="Old warning sign", desc="The paint has run down off it, and stopped half way.")
    # ---- heath round about, rocks along the rim
    m.scatter(["rk_oed_c", "rk_oed_d", "rk_oed_e", "rk_oed_f"], 16, floors=["heather_ground", "gravel"]); m.scatter(["tree_dead_forked", "tree_dead_gnarled", "g_dead_forked"], 20, floors=["heather_ground", "sand"]); m.scatter(["bush_heather", "bush_dead_thorn"], 60, floors=["heather_ground"])
    m.exit(40, 83, 14, 1, to="world"); m.exit(0, 30, 1, 16, to="world"); m.exit(95, 30, 1, 16, to="world")
    m.spawn("default", 46, 80); m.spawn("from_world", 46, 80)
    m.trigger("sg_line", 40, 70, 14, 3, [say("Your steps begin to ring. In the glass ahead somebody starts to walk in the same moment as you do, and it is you, and it is not quite you.", "quest")])
    m.meta["boss"] = {"sg_walker": {"summon": snap(m, [(41, 36), (51, 44), (41, 45), (50, 35)])}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("spiegelgrund", "OK" if build() else "HAS PROBLEMS")
