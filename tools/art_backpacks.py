"""Inventory icons of the backpacks (128 px), modelled and rendered in Cycles with the kit of tools/art_ui_bl.py.

usage: ~/tools/venv/bin/python tools/art_backpacks.py [--sheet out.png] [id ...]
Own designs, no outside models. Writes assets/ui/icons/<id>.png; the ids are the icon ids of data/items/backpacks.json.
"""
import sys, os, math, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_ui_bl import *
from mathutils import noise
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "icons")
I = {}
def ic(**kw):
    def d(f): I[f.__name__] = (f, kw); return f
    return d
def cloth(name, col, **kw): return mat(name, col, **{**dict(rough=.95, dirt=.35, nscale=4., bump=.25, wear=tuple(min(255, int(c * 1.45) + 18) for c in col), wearamt=.35), **kw})
def bag(x, y, z, sx, sy, sz, m, p=5., folds=.03, sag=.08, seed=1, rot=(0, 0, 0)):
    """a filled cloth body: rounded block (half sizes sx sy sz), heavier at the bottom, with soft creases"""
    b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=6, radius=1); off = Vector((seed * 5.1, seed * 2.3, 0))
    for v in b.verts:
        c = v.co; k = (abs(c.x) ** p + abs(c.y) ** p + abs(c.z) ** p) ** (1 / p); c = c / k
        w = 1 - sag * c.z
        f = folds * (noise.noise(Vector((c.x * 1.6, c.y * 1.6, c.z * 4.5)) + off) + .5 * noise.noise(c * 5 + off))
        v.co = Vector((c.x * sx * w, c.y * sy * w, c.z * sz)) * (1 + f)
    me = bpy.data.meshes.new("m"); b.to_mesh(me); o = add(me, m, (x, y, z), rot); me.shade_smooth(); return o
def strap(pts, m="leatherd", w=.045, t=.018):
    """flat band along points"""
    o = tube(pts, 1., m); c = o.data; c.bevel_depth = 0; c.extrude = w; c.bevel_depth = t; c.bevel_resolution = 2; c.twist_mode = "Z_UP"; return o
def vband(x, y, z0, z1, m="leatherd", w=.1, t=.05): return box(x, y, (z0 + z1) / 2, w, t, abs(z1 - z0), m, .015)
def buckle(x, y, z, m="brass", w=.15, h=.12):
    for dz in (-h / 2, h / 2): box(x, y, z + dz, w, .035, .025, m, .008)
    for dx in (-w / 2, w / 2): box(x + dx, y, z, .025, .035, h + .025, m, .008)
    box(x, y - .01, z, .02, .03, h, m, .006)
def roll(y, z, r, l, m, band="leatherd", core=None):
    cyl((-l, y, z), (l, y, z), r, m, seg=40, bev=.05)
    for s in (1, -1):
        for q in (.3, .6, .85): lathe([(r * q, 0), (r * q + .018, .012), (r * q + .036, 0)], core or "clothd", (s * l, y, z), (0, 90 * s, 0))
        lathe([(r + .004, -.05), (r + .022, -.045), (r + .022, .045), (r + .004, .05)], band, (s * l * .55, y, z), (0, 90, 0))
V = dict(tilt=(10, -24))

# The look follows the pack the man wears on his back (figure tp_player): dark waxed canvas and leather worn to grey-brown,
# a loose flap with a round stud, leather straps, blackened iron. The woman (tp_player_f) has the pouch on her belt.
WAX = (92, 80, 66); WAXD = (66, 57, 48)

@ic(**V)
def pack_road():
    c = cloth("wax", WAX); d = cloth("waxd", WAXD)
    bag(0, 0, -.06, .56, .34, .74, c, p=4, folds=.05, sag=.14)
    puff([[(-.52, .66), (-.3, .74), (.3, .74), (.52, .66), (.57, .2), (.44, .0), (.3, .07), (.1, -.05), (-.14, .03), (-.34, -.06), (-.56, .14)]], "leatherd", .1, folds=.018, y=-.34, w=.1, seed=3, lines=[[(-.47, .6), (-.5, .2), (-.34, .03), (-.14, .11), (.1, .04), (.3, .15), (.42, .09), (.5, .24), (.46, .6)]], lw=.014, ld=.02)
    bag(0, -.02, .66, .52, .33, .11, "leatherd", p=4, folds=.03, seed=5)
    cyl((.02, -.42, .42), (.02, -.48, .42), .06, "gunl"); cyl((.02, -.47, .42), (.02, -.5, .42), .03, "dark"); box(0, -.43, .6, .26, .04, .07, "leather", .02)
    bag(.2, -.38, -.42, .3, .14, .24, c, p=4.5, folds=.05, seed=6); box(.2, -.5, -.25, .58, .1, .14, "leatherd", .03, (14, 0, 0)); vband(.2, -.56, -.24, -.46, "leather", .08, .035); buckle(.2, -.58, -.38, "gunl", .12, .09)
    vband(-.28, -.42, .04, -.62, "leather", .08, .035); buckle(-.28, -.45, -.18, "gunl", .13, .1); bag(.6, .02, -.34, .13, .22, .3, d, p=4, folds=.05, seed=9)
    for s in (1, -1): tube([(s * .32, .22, .68), (s * .64, .36, .5), (s * .7, .34, -.2), (s * .52, .2, -.66)], .05, "leatherd")
    tube([(-.13, .12, .74), (-.11, .12, .88), (.11, .12, .88), (.13, .12, .74)], .032, "leatherd")

@ic(**V)
def pack_pouch():
    strap([(-1.05, .2, .24), (-.5, .27, .22), (.5, .27, .22), (1.05, .2, .24)], "leatherd", .13, .03); buckle(-.86, .16, .23, "gunl", .2, .24)
    bag(0, 0, -.08, .56, .27, .48, "leather", p=6, folds=.03, sag=.06); bag(0, -.05, .14, .59, .29, .3, "leatherd", p=6, folds=.025, sag=-.03, seed=4)
    for s in (1, -1): box(s * .36, .2, .24, .15, .2, .42, "leather", .02)
    vband(0, -.37, .2, -.36, "leather", .13, .045); cyl((0, -.39, -.12), (0, -.44, -.12), .065, "gunl"); cyl((0, -.43, -.12), (0, -.455, -.12), .03, "dark")

@ic(**V)
def pack_satchel():
    bag(0, 0, -.1, .8, .3, .56, "leather", p=9, folds=.015, sag=.02); bag(0, -.06, .12, .83, .32, .4, M("leatherd"), p=8, folds=.012, sag=-.02, seed=4)
    for s in (1, -1):
        vband(s * .42, -.4, .5, -.42, "leather", .15); buckle(s * .42, -.45, -.2, w=.2, h=.15); box(s * .42, .02, .53, .15, .6, .045, "leather", .015)
        tube([(s * .74, .22, .4), (s * 1.02, .26, .1), (s * .98, .2, -.5), (s * .7, .2, -.6)], .045, "leatherd")
    tube([(-.2, 0, .5), (-.18, 0, .7), (.18, 0, .7), (.2, 0, .5)], .05, "leatherd"); box(0, -.4, .2, .3, .02, .16, "paper", .01)

@ic(**V)
def pack_day():
    c = cloth("canvas", (112, 100, 74), weave=True); d = cloth("canvasd", (74, 64, 48), weave=True)
    bag(0, 0, 0, .62, .38, .85, c, p=3.4, folds=.04, sag=.1); bag(0, -.36, -.36, .47, .2, .36, c, p=4.5, folds=.04, seed=3)
    box(0, -.5, -.06, .86, .12, .05, d, .02, (16, 0, 0)); tube([(-.5, -.3, .1), (-.42, -.36, .5), (0, -.33, .76), (.42, -.36, .5), (.5, -.3, .1)], .022, "dark")
    box(.36, -.37, .48, .05, .05, .12, "steel", .01, (0, 30, 0)); tube([(-.14, .1, .82), (-.12, .1, .98), (.12, .1, .98), (.14, .1, .82)], .035, d)
    for s in (1, -1): tube([(s * .36, .26, .78), (s * .7, .36, .56), (s * .76, .34, -.2), (s * .56, .22, -.7)], .055, d)
    vband(0, -.57, .0, -.42, "leather", .11, .04); buckle(0, -.6, -.2, "gunl", .16, .12)

@ic(**V)
def pack_courier():
    c = cloth("post", (66, 74, 82), dirt=.25); d = cloth("postd", (48, 53, 60), dirt=.25); w = cloth("sash", (178, 168, 146))
    bag(0, 0, -.08, .58, .34, .76, c, p=5, folds=.03, sag=.04)
    cyl((-.52, -.02, .74), (.52, -.02, .74), .14, d, seg=32, bev=.03); [box(s * .55, -.02, .74, .07, .34, .2, "dark", .02) for s in (1, -1)]
    for s in (1, -1): vband(s * .34, -.36, .72, -.2, "dark", .07); box(s * .34, -.39, .2, .14, .05, .1, "gun", .015); tube([(s * .36, .24, .66), (s * .68, .34, .44), (s * .74, .32, -.25), (s * .5, .2, -.72)], .055, d)
    box(0, -.37, -.4, 1.14, .05, .17, w, .015); cyl((0, -.38, -.4), (0, -.46, -.4), .15, "brass", seg=36); cyl((0, -.45, -.4), (0, -.475, -.4), .1, "steel", seg=36)
    box(0, -.475, -.36, .11, .02, .018, "dark", .004); [cyl((s * .05, -.47, -.42), (s * .05, -.485, -.42), .03, "dark", seg=16) for s in (1, -1)]

@ic(**V)
def pack_army():
    c = cloth("army", (84, 80, 58), weave=True); d = cloth("armyd", (62, 59, 44), weave=True)
    bag(0, 0, -.16, .68, .4, .74, c, p=5, folds=.035, sag=.08); bag(0, -.06, .4, .72, .44, .24, d, p=5, folds=.03, seed=5)
    roll(-.02, .8, .2, .78, cloth("blanket", (104, 92, 76), weave=True))
    for s in (1, -1):
        bag(s * .34, -.44, -.5, .27, .17, .27, c, p=5, folds=.03, seed=6 + s); box(s * .34, -.58, -.34, .52, .12, .14, d, .03, (14, 0, 0)); vband(s * .34, -.64, -.34, -.56, "leather", .08, .035); buckle(s * .34, -.66, -.48, "gunl", .12, .09)
        vband(s * .34, -.47, .42, -.06, "leather", .09, .04); buckle(s * .34, -.5, .04, "gunl", .14, .11); bag(s * .8, 0, -.36, .17, .26, .34, c, p=4, folds=.04, seed=9 + s)
    box(0, -.5, .36, .22, .03, .1, "cream", .01)

@ic(tilt=(10, -28))
def pack_porter():
    for s in (1, -1): tube([(s * .5, .24, -1.02), (s * .5, .24, .95), (s * .42, .24, 1.08)], .05, "gunl", smooth=False)
    for z in (-.9, -.2, .5, 1.05): cx(-.5, .5, z, .042, "gunl", y=.24)
    box(0, -.1, -.9, 1.06, .7, .06, "steel", .02)
    box(0, -.12, -.55, 1.0, .62, .6, "plank", .02); [box(0, -.44, -.55 + q * .2, 1.02, .03, .17, "plank", .015) for q in (-1, 0, 1)]; [box(s * .44, -.47, -.55, .1, .04, .62, "wood", .012) for s in (1, -1)]
    bag(0, -.1, .08, .52, .34, .3, cloth("sack", (132, 114, 86), weave=True), p=3.2, folds=.06, seed=2); roll(-.08, .58, .21, .6, cloth("tarp", (78, 80, 62)))
    for s in (1, -1): tube([(s * .24, .2, .86), (s * .24, -.24, .82), (s * .25, -.47, .35), (s * .25, -.52, -.3), (s * .25, -.48, -.84)], .028, "cream")
    tube([(-.54, -.1, .1), (-.3, -.46, .12), (.3, -.46, .1), (.54, -.1, .12)], .028, "cream"); ball(.25, -.5, .11, .06, .05, .06, "cream")

@ic(**V)
def pack_expedition():
    c = cloth("alp", (122, 70, 46), dirt=.3); d = cloth("alpd", (66, 62, 60), dirt=.25)
    bag(0, 0, .02, .56, .4, .84, c, p=4.5, folds=.03, sag=.03); bag(0, -.04, .84, .58, .44, .19, c, p=4, folds=.03, seed=5); bag(0, -.38, .0, .36, .14, .42, d, p=5, folds=.03, seed=7)
    roll(-.06, -1.02, .21, .66, cloth("mat", (110, 102, 72), dirt=.25), "dark", "dark")
    for s in (1, -1):
        vband(s * .42, -.4, .84, -.9, "dark", .06, .04); box(s * .42, -.43, .56, .12, .05, .1, "gun", .015); bag(s * .62, -.02, -.5, .14, .26, .3, d, p=4, folds=.04, seed=8 + s)
        for z in (.34, -.12): strap([(s * .42, -.4, z), (s * .6, -.2, z + .03), (s * .6, .2, z + .06)], "dark", .03, .012)
    cyl((-.66, -.28, -.66), (-.62, -.28, .78), .035, "wood"); ext([(-.9, .68), (-.62, .84), (-.4, .78), (-.4, .72), (-.62, .74), (-.88, .64)], .05, "steel", y=-.28)
    tube([(.3, -.44, .84), (.5, -.5, .74), (.36, -.52, .62)], .022, "yellow"); box(0, -.49, .84, .3, .03, .09, "cream", .01); tube([(-.13, .2, 1.0), (-.11, .2, 1.14), (.11, .2, 1.14), (.13, .2, 1.0)], .03, "dark")

if __name__ == "__main__":
    a = sys.argv[1:]; sheet = None
    if "--sheet" in a: k = a.index("--sheet"); sheet = a[k + 1]; del a[k:k + 2]
    tmp = tempfile.mkdtemp()
    for n in a or list(I):
        f, kw = I[n]; reset(448, 48); bpy.context.scene.render.threads = 3; f(); finish(**kw)
        render(f"{tmp}/{n}.png"); post(f"{tmp}/{n}.png", os.path.join(OUT, n + ".png"), size=128)
    if sheet:
        im = Image.new("RGBA", (256 * 4, 256 * 2), (34, 30, 26, 255))
        for i, n in enumerate(I): t = Image.open(os.path.join(OUT, n + ".png")).resize((256, 256), Image.LANCZOS); im.alpha_composite(t, (i % 4 * 256, i // 4 * 256))
        im.save(sheet)
