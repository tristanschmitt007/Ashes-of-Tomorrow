"""Platform Nordstern as .blend files for tools/art_kit.py: a drilling rig of 72 by 56 metres on four legs, torn loose in the storm of '81 and driven aground.
np_full = the whole of it, leaning, as one sees it from the flats; np_body = what one sees of it when one looks down from its deck (sides, legs, braces); np_leg_* = the feet of the legs,
which stand among the people; everything else = what stands on the deck or inside (upright: the camera of those maps leans instead, "lean" in scripts/world/ext/rig.gd).
Run: python -I tools/art_nordstern.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up. The rig's middle is the origin, the sand is at height 0, the deck at 20."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_talsperre.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the face.')], _p, 'exec'))
_b = open(os.path.join(_d, 'art_talsperre_b.py')).read(); exec(compile(_b[_b.index('def strip('):_b.index('def gatetower(')], 'panes', 'exec'))
XY = (False, True)
HX, HZ, BOT, DECK, LEAN = 36.0, 28.0, 14.0, 20.0, 2.48                     # 2.48 degrees towards +x and as much away from +z: three and a half in all, straight to the right of the picture
LEGS = {1: (-27, 19), 2: (-27, -19), 3: (27, -19), 4: (27, 19)}
HULL, CREAM, SAFE, ORANGE, SOOT, MUSSEL, WEEDG, PLATE = (.185, .048, .026), (.40, .375, .31), (.34, .20, .035), (.36, .105, .025), (.022, .020, .019), (.020, .024, .032), (.045, .065, .022), (.115, .105, .095)
def ring(x, z, h, r, w, t, col, n=36):
    """a band round a leg"""
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; P = lambda q, k, y: (x + k * math.cos(q), z + k * math.sin(q), y)
        face('a', 'steel', [P(a, r + t, h), P(b, r + t, h), P(b, r + t, h + w), P(a, r + t, h + w)], col); face('a', 'steel', [P(a, r, h + w), P(b, r, h + w), P(b, r + t, h + w), P(a, r + t, h + w)], col)
def tube(x, z, h0, h1, r, col, n=36, rows=None, holes=None, sea=-99):
    """a leg, plate by plate: every one has had its own weather"""
    rows = rows or max(1, round((h1 - h0) / 2.4)); cols = 9
    shade = [[R.uniform(.72, 1.22) for _ in range(cols)] for _ in range(rows + 1)]
    for j in range(rows * 2):
        a_, b_ = h0 + (h1 - h0) * j / rows / 2, h0 + (h1 - h0) * (j + 1) / rows / 2
        for i in range(n):
            a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            if holes and holes((a + b) / 2, (a_ + b_) / 2): continue
            s = shade[j // 2][int(i * cols / n + .5 * (j // 2 % 2)) % cols]; k_ = max(0, min(1, (sea + 3.6 - (a_ + b_) / 2) / 1.4)); col_ = tuple(v * s * (1 - k_) + w * k_ for v, w in zip(col, (.050, .047, .036))); face('a', 'steel', [(x + r * math.cos(a), z + r * math.sin(a), a_), (x + r * math.cos(b), z + r * math.sin(b), a_), (x + r * math.cos(b), z + r * math.sin(b), b_), (x + r * math.cos(a), z + r * math.sin(a), b_)], col_)
def caged(x, z, h0, h1, out, col=SAFE, cage=True):
    """a ladder on a wall, with hoops"""
    ux, uz = -out[1], out[0]
    for s in (-.24, .24): pipe('a', 'steel', [(x + ux * s + out[0] * .2, z + uz * s + out[1] * .2, h) for h in (h0, h1 + 1)], .032, col, 5)
    for i in range(int((h1 - h0) / .33)): h = h0 + .2 + i * .33; pipe('a', 'steel', [(x + ux * .24 + out[0] * .2, z + uz * .24 + out[1] * .2, h), (x - ux * .24 + out[0] * .2, z - uz * .24 + out[1] * .2, h)], .018, col, 4, cap=False)
    if not cage: return
    H = [(-.24, .2), (-.38, .45), (-.3, .78), (0, .92), (.3, .78), (.38, .45), (.24, .2)]
    for i in range(int((h1 - h0 - 2.2) / .95) + 1): h = h0 + 2.3 + i * .95; pipe('a', 'steel', [(x + ux * a + out[0] * b, z + uz * a + out[1] * b, h) for a, b in H], .018, col, 4, cap=False)
    for a, b in H[1:-1:1]: pipe('a', 'steel', [(x + ux * a + out[0] * b, z + uz * a + out[1] * b, h) for h in (h0 + 2.3, h1 + .8)], .014, col, 4)
def leg(n, h0=-3.0, h1=BOT, foot=True, sunk=True):
    x, z = LEGS[n]; col = HULL if n != 3 else tuple(v * .8 for v in HULL); r = 4.5; up_ = -(x - z) * .0433 if sunk else 0.0; W = lambda h: h - up_      # W: metres over the sand -> metres on the leg
    torn = (lambda a, h: n == 2 and -.15 + .10 * math.sin(h * 5) < a - .62 < .30 + .12 * math.cos(h * 4) and h + up_ < 2.5 + .5 * math.sin(a * 9)) if n == 2 else None
    tube(x, z, h0, h1, r, col, 48, rows=round((h1 - h0) / 1.5), holes=torn, sea=W(0)); ring_ = [(x + 4.4 * math.cos(6.283 * i / 30), z + 4.4 * math.sin(6.283 * i / 30), W(.05)) for i in range(30)]; face('a', 'plain', ring_, (.010, .010, .009))
    for h in [v for v in (1.1, 4.1, 7.1, 10.1, 13.1) if h0 - .5 < v < h1]: ring(x, z, h, r, .26, .16, tuple(v * .85 for v in col))
    for i in range(10):                                  # stiffeners, and runs of rust and lime
        a = 6.283 * i / 10 + .2; c, s = math.cos(a), math.sin(a)
        if not (torn and abs(a - .7) < .5): beam('a', 'steel', (x + c * (r + .06), z + s * (r + .06), max(h0, -3)), (x + c * (r + .06), z + s * (r + .06), h1), .14, .12, tuple(v * .8 for v in col), up=(c, s, 0))
    for i in range(26):
        a, h = R.uniform(-.6, 2.2), R.uniform(3, h1); w, l = R.uniform(.05, .22), R.uniform(.8, 3.4); c, s = math.cos(a), math.sin(a); k = r + .02
        face('a', 'plain', [(x + c * k - s * w, z + s * k + c * w, h), (x + c * k + s * w, z + s * k - c * w, h), (x + c * k + s * w * .3, z + s * k - c * w * .3, h - l), (x + c * k - s * w * .3, z + s * k + c * w * .3, h - l)], tone(R.choice(((.11, .035, .012), (.30, .28, .24), (.045, .03, .022))), .2))
    for a, d in ((.45, 0), (1.15, 0)): c, s = math.cos(a), math.sin(a); pipe('a', 'steel', [(x + c * (r + .45), z + s * (r + .45), h0), (x + c * (r + .45), z + s * (r + .45), h1)], .17, (.13, .12, .11), 9); [beam('a', 'steel', (x + c * r, z + s * r, h), (x + c * (r + .6), z + s * (r + .6), h), .5, .10, TAR) for h in (3.4, 8.0, 12.4) if h < h1]
    if h1 > 9.5: a = math.pi / 4; c, s = math.cos(a), math.sin(a); disc(x + c * (r + .05), z + s * (r + .05), 9.0 if n != 4 else 9.4, n)
    if foot:                                             # the sea has lived on them: mussels as high as it comes, weed above and below
        for i in range(2600):
            a, h = R.uniform(-.95, 2.55), W(2.6 * R.random() ** .8); c, s = math.cos(a), math.sin(a)
            if torn and torn(a, h): continue
            ball((x + c * (r + .05), z + s * (r + .05), h), R.uniform(.05, .13), tone(R.choice((MUSSEL, MUSSEL, (.035, .034, .04), (.16, .155, .14))), .3), 5, 3, (1, 1, 1.5))
        for i in range(700):
            a, h = R.uniform(-.95, 2.55), W(R.uniform(1.6, 3.1)); c, s = math.cos(a), math.sin(a); l = R.uniform(.15, .8); w = R.uniform(.02, .05); k = r + .12; face('a', 'plain', [(x + c * k - s * w, z + s * k + c * w, h), (x + c * k + s * w, z + s * k - c * w, h), (x + c * (k + .04), z + s * (k + .04), h - l)], tone(WEEDG, .4))
def disc(x, z, h, n):
    """the number of the leg, as high as two men, on the side one comes from"""
    fo = os.path.join(ROOT, 'assets/fonts'); cu = bpy.data.curves.new('t', 'FONT'); cu.body = str(n); cu.font = bpy.data.fonts.load([os.path.join(fo, f) for f in sorted(os.listdir(fo)) if f.endswith('.ttf') and ('stencil' in f.lower() or 'blackops' in f.lower().replace('-', '') or 'saira' in f.lower())][0]); cu.size = 4.0; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    cx, cz = LEGS[n]; k = 4.5 + .03                     # bent round the leg
    for p in me.polygons:
        vs = [me.vertices[i].co for i in p.vertices]; cols = [(math.pi / 4 - v.x / k, h + v.y) for v in vs]; face('a', 'plain', [(cx + k * math.cos(a), cz + k * math.sin(a), y) for a, y in cols], (.42, .40, .34))
def braces():
    """the tubes between the legs"""
    G = tuple(v * .9 for v in HULL)
    for (a, b) in ((1, 4), (4, 3), (1, 2), (2, 3)):
        p, q = LEGS[a], LEGS[b]; m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2); d = math.dist(p, q); u = ((q[0] - p[0]) / d, (q[1] - p[1]) / d)
        pipe('a', 'steel', [(p[0] + u[0] * 4, p[1] + u[1] * 4, 5.2), (q[0] - u[0] * 4, q[1] - u[1] * 4, 5.2)], .85, G, 16)
        for w, s in ((p, 1), (q, -1)): pipe('a', 'steel', [(w[0] + s * u[0] * 4.2, w[1] + s * u[1] * 4.2, 6.6), (m[0] - s * u[0] * 1.2, m[1] - s * u[1] * 1.2, BOT)], .6, G, 14)
        for t_ in (.25, .5, .75): x, z = p[0] + (q[0] - p[0]) * t_, p[1] + (q[1] - p[1]) * t_; torus('a', 'steel', (x, z, 5.2), .88, .09, TAR, 0 if abs(u[0]) > .5 else 1, 18, 5)
    for x, z in ((-2.2, 0), (2.2, 0), (0, 2.0), (0, -2.0), (0, 0)): pipe('a', 'steel', [(x, z, 2.5 + abs(x) * 2), (x * .9, z * .9, BOT)], .34, (.15, .12, .10), 10)      # what is left of the string
def plates(axis, at, a0, a1, h0, h1, col, step=3.0, rows=2):
    """a wall of plates: axis 'z' = it looks to +z and runs along x"""
    n = round((a1 - a0) / step)
    for i in range(n):
        for j in range(rows):
            u0, u1, y0, y1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n, h0 + (h1 - h0) * j / rows, h0 + (h1 - h0) * (j + 1) / rows; q_ = R.uniform(.72, 1.18); c = tuple(v * q_ * R.uniform(.97, 1.03) for v in col); o = at + R.uniform(-.02, .03)
            V = [(u0, o, y0), (u1, o, y0), (u1, o, y1), (u0, o, y1)]; face('a', 'steel', V if axis == 'z' else [(b, a, c_) for a, b, c_ in V], c)
    P = (lambda u, o, h: (u, at + o, h)) if axis == 'z' else (lambda u, o, h: (at + o, u, h)); up = (0, 1, 0) if axis == 'z' else (1, 0, 0)
    for i in range(n + 1): u = a0 + (a1 - a0) * i / n; beam('a', 'steel', P(u, .10, h0), P(u, .10, h1), .16, .20, tuple(v * .8 for v in col), up=up)
def opening(axis, at, u, h, w, t, lit=False, kind=0):
    P = (lambda a, o, y: (a, at + o, y)) if axis == 'z' else (lambda a, o, y: (at + o, a, y)); up = (0, 1, 0) if axis == 'z' else (1, 0, 0)
    face('a', 'glow' if lit else 'plain', [P(u - w / 2, .04, h), P(u + w / 2, .04, h), P(u + w / 2, .04, h + t), P(u - w / 2, .04, h + t)], (.9, .6, .25) if lit else (.014, .013, .012))
    for a, b in ((P(u - w / 2, .1, h), P(u - w / 2, .1, h + t)), (P(u + w / 2, .1, h), P(u + w / 2, .1, h + t)), (P(u - w / 2, .1, h), P(u + w / 2, .1, h)), (P(u - w / 2, .1, h + t), P(u + w / 2, .1, h + t))): beam('a', 'steel', a, b, .14, .14, OXIDE, up=up)
    if kind == 1: [beam('a', 'steel', P(u - w / 2, .12, h + .2 + .26 * i), P(u + w / 2, .12, h + .2 + .26 * i), .05, .16, (.10, .09, .08)) for i in range(int((t - .2) / .26))]
    if kind == 2: [beam('a', 'steel', P(u - w / 2 + w * (i + 1) / 4, .1, h), P(u - w / 2 + w * (i + 1) / 4, .1, h + t), .06, .06, OXIDE, up=up) for i in range(3)]
def catwalk2(axis, at, a0, a1, h, gaps=()):
    P = (lambda u, o, y: (u, at + o, y)) if axis == 'z' else (lambda u, o, y: (at + o, u, y)); n = round((a1 - a0) / 3)
    for i in range(n):
        u0, u1 = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        if i in gaps: continue
        drop = .0 if (i - 1) not in gaps and (i + 1) not in gaps else .25
        beam('a', 'steel', P(u0, .75, h), P(u1, .75, h - drop * R.random()), 1.2, .07, (.13, .12, .11)); railing(P(u0, 1.3, 0)[:2], P(u1, 1.3, 0)[:2], h, SAFE); beam('a', 'steel', P(u0 + .1, .1, h - 1.0), P(u0 + .1, 1.3, h - .05), .09, .09, OXIDE)
def dropped(p, l, col=TAR, r=.02): pipe('a', 'plain', [p, (p[0] + .05, p[1] + .1, p[2] - l)], r, col, 4)
def box_():
    """the box the legs carry: three rooms high, and every side of it has been somewhere else when it was painted"""
    plates('z', HZ, -HX, HX, BOT, DECK, HULL); plates('x', HX, -HZ, HZ, BOT, DECK, HULL); H = BOT + 3
    for a, b in (((-HX, HZ + .12), (HX, HZ + .12)), ((HX + .12, -HZ), (HX + .12, HZ))): [beam('a', 'steel', (*a, h), (*b, h), .22, w, tuple(v * .8 for v in HULL), up=(0, 0, 1)) for h, w in ((BOT + .2, .5), (H, .3), (DECK - .25, .5))]
    face('a', 'plain', [(-HX, -HZ, BOT), (HX, -HZ, BOT), (HX, HZ, BOT), (-HX, HZ, BOT)], (.012, .011, .010))
    plates('z', HZ + .05, 3.0, 34.5, H + .15, DECK - .55, CREAM, 3.5, 1); plates('x', HX + .05, -25, 6.5, H + .15, DECK - .55, CREAM, 3.5, 1)
    for i, ch in enumerate('NORDSTERN'): text('a', ch, 4.75 + 3.5 * i, HZ + .15, H + 1.32, 2.7, (.045, .050, .055) if i != 6 else (.10, .045, .03), 1); text('a', ch, HX + .15, 4.75 - 3.5 * i, H + 1.32, 2.7, (.045, .050, .055) if i != 2 else (.16, .07, .04), 0)
    for u, h, w, t, l, k in ((-32.8, 14.9, 2.2, 1.5, 0, 1), (-27.5, 15.0, 1.1, 1.2, 1, 2), (-25.3, 15.0, 1.1, 1.2, 0, 2), (-20, 14.6, 3.0, 2.1, 0, 0), (-13.5, 15.0, 1.1, 1.2, 0, 2), (-9, 14.9, 3.2, 1.6, 0, 1), (-2, 15.0, 1.1, 1.2, 0, 2), (.4, 15.0, 1.1, 1.2, 1, 2), (7, 14.5, 4.2, 2.3, 0, 0), (14, 15.0, 1.1, 1.2, 0, 2), (20, 14.9, 3.2, 1.6, 0, 1), (28, 15.0, 1.1, 1.2, 0, 2), (-28, 18, 2.4, 1.3, 0, 1)): opening('z', HZ, u, h, w, t, bool(l), k)
    for u, h, w, t, l, k in ((-24, 14.9, 3.0, 1.6, 0, 1), (-18, 15.0, 1.1, 1.2, 0, 2), (-12, 14.5, 4.0, 2.4, 0, 0), (-4, 15.0, 1.1, 1.2, 0, 2), (10, 18, 1.1, 1.2, 0, 2), (5, 14.9, 3.2, 1.6, 0, 1), (14, 14.6, 3.2, 2.2, 0, 0), (22, 18, 2.4, 1.3, 0, 1), (20, 15, 1.1, 1.2, 0, 2)): opening('x', HX, u, h, w, t, bool(l), k)
    catwalk2('z', HZ, -34, 26, 14.3, gaps=(9, 10)); catwalk2('x', HX, -26, 24, 14.3, gaps=(4,)); caged(-34.8, HZ, 14.4, DECK, (0, 1)); caged(HX, 26.0, 14.4, DECK, (1, 0))
    for x in (-22.5, 11.2): pipe('a', 'steel', [(x, HZ + .5, BOT - 3.5), (x, HZ + .5, DECK - .8), (x, HZ - .1, DECK - .6)], .22, (.14, .13, .12), 9)
    for i in range(70):                                  # what has run down the sides since
        on = R.random() < .6; u = R.uniform(-HX + 1, HX - 1) if on else R.uniform(-HZ + 1, HZ - 1); h = R.choice((DECK - .5, DECK - .5, H, 15)); w, l = R.uniform(.06, .4), R.uniform(.8, 3.2); o = .17
        V = [(u - w, h), (u + w, h), (u + w * .3, max(BOT, h - l)), (u - w * .3, max(BOT, h - l))]; c = tone(R.choice(((.10, .032, .012), (.05, .03, .02), (.16, .06, .02))), .2); face('a', 'plain', [(a, HZ + o, b) if on else (HX + o, a, b) for a, b in V], c)
    for _ in range(26):
        x = R.uniform(-34, 34); dropped((x, HZ + R.uniform(.2, 1.4), BOT + .2), R.uniform(.6, 4.5)); z = R.uniform(-26, 26); dropped((HX + R.uniform(.2, 1.3), z, BOT + .2), R.uniform(.6, 4))
    for z in (8.5, 12.5):                                # davits, swung out: the boats went in the night
        pipe('a', 'steel', [(HX - .2, z, DECK - 1.2), (HX + 1.0, z, DECK + .6), (HX + 2.6, z, DECK + 1.0), (HX + 3.3, z, DECK + .4)], .16, CREAM, 8)
    pipe('a', 'plain', [(HX + 3.3, 8.5, DECK + .4), (HX + 3.3, 8.5, DECK - 7.2)], .03, (.3, .26, .18), 5); pipe('a', 'plain', [(HX + 3.3, 12.5, DECK + .4), (HX + 3.3, 12.6, DECK - 2.6)], .03, (.3, .26, .18), 5)
    moved(lifeboat, (78, 0, 0), (HX + 3.2, 8.2, DECK - 10.6))
def lifeboat(col=ORANGE, L=6.6):
    """a boat with a lid, closed all round; along z"""
    def f(u, v):
        t = -1 + 2 * u; w = 1.15 * (1 - abs(t) ** 3.2) ** .5; a = math.pi * v * 2; return (w * math.cos(a), t * L / 2, 1.1 + (1.05 if math.sin(a) > 0 else .95) * (1 - abs(t) ** 4) ** .5 * math.sin(a))
    grid('a', 'paint', f, 22, 18, col, .05); beam('a', 'plain', (-1.17, -L * .36, 1.1), (-1.17, L * .36, 1.1), .10, .16, TAR, up=(1, 0, 0)); beam('a', 'plain', (1.17, -L * .36, 1.1), (1.17, L * .36, 1.1), .10, .16, TAR, up=(1, 0, 0))
    box('a', 'paint', -.62, .9, 1.9, .62, 2.3, 2.45, col); [box('a', 'glass', s * .62 - .01, 1.1, 2.1, s * .62 + .02, 2.1, 2.35, (.03, .035, .04)) for s in (-1, 1)]; [box('a', 'glass', s * 1.02 - .04, -1.6 + .9 * i, 1.45, s * 1.02 + .04, -1.1 + .9 * i, 1.65, (.03, .035, .04)) for s in (-1, 1) for i in range(3)]
def helideck(stub=True):
    """a plate with eight corners and a letter; origin in its middle, its face at height 0"""
    r = 11.0 / math.cos(math.pi / 8); V = [(r * math.cos(math.pi / 8 + math.pi / 4 * i), r * math.sin(math.pi / 8 + math.pi / 4 * i)) for i in range(8)]
    face('a', 'plain', [(p[0], p[1], -.03) for p in V], tuple(v * .8 for v in PLATE))
    for i in range(11):                                  # planks of plate, cut to the eight corners
        x0, x1 = -11 + 2 * i, -9 + 2 * i; e = lambda x: 11 if abs(x) < 4.556 else 11 - (abs(x) - 4.556); q_ = R.uniform(.8, 1.15); c = tuple(v * q_ for v in PLATE)
        for z0 in range(-12, 12, 4): P = [(x, max(-e(x), min(e(x), z))) for x, z in ((x0, z0), (x1, z0), (x1, z0 + 4), (x0, z0 + 4))]; q2 = R.uniform(.9, 1.1); c2 = tuple(v * q2 for v in c); face('a', 'steel', [(x, z, 0) for x, z in P], c2)
    def line(p, q, w, col=(.40, .38, .31)): beam('a', 'plain', (*p, .012), (*q, .012), w, .012, col, k=.04)
    for i in range(40): a, b = 6.283 * i / 40, 6.283 * (i + 1) / 40; (i % 11 != 4) and line((7.6 * math.cos(a), 7.6 * math.sin(a)), (7.6 * math.cos(b), 7.6 * math.sin(b)), .42, (.36, .22, .04))
    for s in (-1, 1): line((s * 1.5 * .7 - 2.3 * .7, s * 1.5 * .7 + 2.3 * .7), (s * 1.5 * .7 + 2.3 * .7, s * 1.5 * .7 - 2.3 * .7), .6)
    line((-.84, -.84), (.84, .84), .6)
    for i in range(8):
        a, b = V[i], V[(i + 1) % 8]; beam('a', 'steel', (*a, -.215), (*b, -.215), .25, .5, OXIDE); m = [(p[0] * 1.10, p[1] * 1.10) for p in (a, b)]; n = 9
        if not stub and a[1] + b[1] < -8: continue         # no net where it touches the deck: one walks on there
        for k in range(n + 1): p = [a[j] + (b[j] - a[j]) * k / n for j in (0, 1)]; q = [m[0][j] + (m[1][j] - m[0][j]) * k / n for j in (0, 1)]; pipe('a', 'steel', [(*p, -.1), (*q, .12)], .03, SAFE, 4)
        for q in (.5, 1.0): pipe('a', 'steel', [(a[0] * (1 + .1 * q), a[1] * (1 + .1 * q), -.1 + .22 * q), (b[0] * (1 + .1 * q), b[1] * (1 + .1 * q), -.1 + .22 * q)], .03, SAFE, 4)
    for i in range(34):                                  # rust that has come through the paint: no two patches have the same edge
        x, z = R.uniform(-9, 9), R.uniform(-9, 9); k = R.uniform(.15, .9); y_ = .004 + .0003 * i; n = 22; ph = [R.uniform(0, 6.283) for _ in range(4)]; st = R.uniform(.45, 1.0); tw = R.uniform(0, 3.14); col = tone((.105, .055, .032), .22)
        if abs(x) + abs(z) > 13: continue
        rr = [k * (1 + .30 * math.sin(2 * t + ph[0]) + .20 * math.sin(3 * t + ph[1]) + .15 * math.sin(5 * t + ph[2]) + .12 * math.sin(9 * t + ph[3])) for t in [6.283 * j / n for j in range(n)]]
        Q = [(x + q * (math.cos(t) * math.cos(tw) - st * math.sin(t) * math.sin(tw)), z + q * (math.cos(t) * math.sin(tw) + st * math.sin(t) * math.cos(tw)), y_) for q, t in zip(rr, [6.283 * j / n for j in range(n)])]
        for j in range(n): face('a', 'steel', [(x, z, y_), Q[j], Q[(j + 1) % n]], col)
    if stub:                                             # what holds it: struts back to the box
        for x in (-7, 0, 7): pipe('a', 'steel', [(x, 7.5, -.5), (x, -4, -5.4)], .22, HULL, 9); pipe('a', 'steel', [(x, 0, -.5), (x, -4, -5.4)], .16, HULL, 8)
        for z in (1, 7.5): beam('a', 'steel', (-9, z, -.6), (9, z, -.6), .3, .5, HULL)
HELI = (-10.0, 32.5)
exec(open(os.path.join(_d, 'art_nordstern_b.py')).read())
exec(open(os.path.join(_d, 'art_nordstern_c.py')).read())
