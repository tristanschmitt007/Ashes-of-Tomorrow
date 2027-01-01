"""Drijfmarkt's own pieces as .blend files for tools/art_kit.py: pontoons on oil drums, gangplanks, garden rafts, rowing boats, the weigh house, the mast with a lamp
for every boat, and what stands in the water round the three places where the town ties up. (The houseboats themselves: tools/boat_blend.py.)
Run: python -I tools/art_drijfmarkt.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up. Height 0 is the deck of a pontoon; the water stands at -0.76, and what is below it is cut away."""
import sys, os, math, json
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_wrackhafen.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the houses')], _p, 'exec'), globals())
exec(compile('def text(' + _s.split('\ndef text(', 1)[1].split('\ndef container(', 1)[0], _p, 'exec'), globals()); exec(compile('def stall(' + _s.split('\ndef stall(', 1)[1].split('\ndef g_fish(', 1)[0], _p, 'exec'), globals())
WATER = -.76; HEMP, TARRED, SLATE, BRICK, LEAF, REED, STRAW = (.42, .36, .25), (.050, .043, .033), (.062, .066, .068), (.24, .095, .060), (.060, .125, .030), (.20, .215, .060), (.42, .34, .15)
ALLC = [[-60, -60, 60, 60, WATER, 60]]; GLOW = {'glow': [1.0, .62, .28, 3.0, 1.0], 'glass': [1.0, .60, .26, 1.9, .7]}
def many(name, builds, turn=(False,), glow=False, samples=20, s=2, clips=ALLC):
    """one piece, or the same along x and along z; with `glow` also the picture of its lamps by night"""
    global TURN
    for t in turn:
        n = name + (('_y' if t else '_x') if len(turn) > 1 else '')
        if ONLY and n not in ONLY and name not in ONLY: continue
        R.seed(zlib.crc32(name.encode())); TURN = t; new(); builds(); J = [dict(out=n, show=['a'], clips=clips, s=s, samples=samples)]
        if glow: J.append(dict(J[0], out=n + '_glow', glow=GLOW))
        save(n, J)
import zlib
XY = (False, True)
def rope(a, b, sag, r=.022, col=HEMP, n=10, layer='a'): pipe(layer, 'plain', [(a[0] + (b[0] - a[0]) * i / n, a[1] + (b[1] - a[1]) * i / n, a[2] + (b[2] - a[2]) * i / n - sag * 4 * (i / n) * (1 - i / n)) for i in range(n + 1)], r, col, 6, cap=False)
def coil(x, z, h, r, turns, col=HEMP, q=.026): [torus('a', 'plain', (x + .012 * (k % 3), z, h + q + 1.7 * q * k), r - .010 * (k % 2), q, col, 2, 22, 6) for k in range(turns)]
def drum(z, x0, x1, h, r, col):
    """an oil drum on its side, along x"""
    for q in (0, .33, .66, .97): a = x0 + (x1 - x0) * q; pipe('a', 'steel', [(a, z, h), (a + .03, z, h)], r * 1.045, col, 20)
    pipe('a', 'steel', [(x0, z, h), (x1, z, h)], r, col, 20); pipe('a', 'plain', [(x1, z, h), (x1 + .004, z, h)], r * .9, tuple(v * .6 for v in col), 20)
def tyre(x, z, h, axis=1, r=.30, q=.11): torus('a', 'plain', (x, z, h), r, q, (.020, .020, .021), axis, 20, 9)

# ---------------------------------------------------------------- the streets
def pont(k):
    """four by four metres of street: boards of every age, nailed across the way people walk"""
    def f():
        x = 0.0
        while x < 3.99:
            w = min(R.uniform(.17, .30), 4 - x); w = 4 - x if 4 - x - w < .12 else w; q = R.random(); cut = R.choice((0, 0, 0, 1)); o = R.uniform(-.008, .008)
            for a, b in ([(0, 4)] if not cut else [(0, (m := R.uniform(1.2, 2.8))), (m + .012, 4)]):
                new_ = R.random() < .16; beam('a', 'paint' if q < .08 and not new_ else 'wood', (x + w / 2, a + R.uniform(0, .02), -.03 + o), (x + w / 2, b - R.uniform(0, .02), -.03 + o + R.uniform(-.006, .006)), w - .014, .05, R.choice((TEAL, OXIDE, BONE, OCHRE, NAVY)) if q < .08 else (1.0, .92, .78) if new_ else (.66, .62, .56), k=.22)
                for z in (a + .14, b - .14, 2.0): (a < z < b) and pipe('a', 'steel', [(x + w / 2, z, -.006), (x + w / 2, z, .003)], .011, OXIDE, 6)
            x += w
        if k == 1: box('a', 'steel', 1.2, 1.0, -.005, 2.35, 2.05, .018, (.19, .17, .15)); [pipe('a', 'steel', [(x, z, .015), (x, z, .03)], .018, OXIDE, 7) for x in (1.28, 2.27) for z in (1.08, 1.97)]      # a plate over a hole
        if k == 2: [beam('a', 'wood', (.4 + .9 * i, .35, .012), (.4 + .9 * i, 3.65, .012), .05, .03, (.8, .72, .6)) for i in range(4)]                     # laths, for wet feet
    return f
for k, c in enumerate('abc'): many('dm_pont_' + c, pont(k), XY)
def side(k):
    """the near edge of a pontoon, seen from the water: the frame, the drums it swims on, an old tyre"""
    def f():
        beam('a', 'wood', (0, 3.93, -.13), (4, 3.93, -.13), .16, .14, (.50, .45, .38), up=(0, 1, 0)); face('a', 'plain', [(0, 3.3, -.1), (4, 3.3, -.1), (4, 3.3, -1), (0, 3.3, -1)], (.006, .007, .007)); face('a', 'plain', [(0, 3.3, -.06), (4, 3.3, -.06), (4, 3.95, -.06), (0, 3.95, -.06)], (.02, .018, .015))
        for i, x in enumerate((.06, 1.05, 2.04, 3.03)):
            if (i + k) % 5 == 4: continue
            drum(3.64, x, x + .90, -.50, .29, ((.055, .10, .15), (.20, .06, .03), (.09, .10, .10), TEAL, (.10, .19, .28), (.30, .15, .04))[(i * 2 + k * 3 + R.randint(0, 1)) % 6])
        for x in (1.0, 2.98): pipe('a', 'plain', [(x, 3.98, .0), (x, 4.0, -.2), (x, 3.96, -.9)], .018, HEMP, 5)
        if k != 2: x = (1.02, 2.96)[k % 2]; tyre(x, 4.02, -.38); pipe('a', 'plain', [(x, 4.0, .02), (x, 4.05, -.1)], .02, HEMP, 5)
        if k == 2: drape('a', [[(.3 + .5 * i, 4.0, -.02) for i in range(6)], [(.35 + .48 * i, 4.06, -.45 - .2 * math.sin(i * 1.7) ** 2) for i in range(6)]], (.10, .14, .12))
        for i in range(24): x = R.uniform(0, 4); pipe('a', 'plain', [(x, 3.97, -.58), (x + R.uniform(-.05, .05), 4.0, -.80)], .014, R.choice(((.05, .09, .02), (.08, .11, .03))), 4)
    return f
for k, c in enumerate('abc'): many('dm_side_' + c, side(k), XY)
def rail(k):
    """posts and rope along an edge, four metres"""
    def f():
        H = [1.02, 1.08, .98]
        for i, x in enumerate((.12, 2.0, 3.88)): pipe('a', 'wood', [(x, .5, -.05), (x + .02, .5, H[i])], .055, (.66, .58, .46), 9); [torus('a', 'plain', (x + .01, .5, H[i] - d), .062, .018, HEMP, 2, 12, 5) for d in (.10, .55)]
        for d, s in ((.10, .09), (.55, .13)): rope((.12, .5, H[0] - d), (2.0, .5, H[1] - d), s); rope((2.0, .5, H[1] - d), (3.88, .5, H[2] - d), s * 1.2)
        if k == 1: lifebuoy('a', 2.0, .54, .55, (0, 1))
        if k == 2: drape('a', [[(2.2 + .3 * i, .52, .90 - .10 * math.sin(i * .6)) for i in range(6)], [(2.2 + .3 * i, .60, .20 + .1 * math.sin(i * 2)) for i in range(6)]], (.07, .13, .13)); [pipe('a', 'plain', [(2.3 + .3 * i, .62, .24), (2.3 + .3 * i, .62, .33)], .045, (.42, .20, .05), 8) for i in range(5)]
    return f
for k, c in enumerate('abc'): many('dm_rope_' + c, rail(k), XY)
def plank():
    """from a street to a boat (it lies along z)"""
    for i in range(4): beam('a', 'wood', (-.48 + i * .32, -.95, .045), (-.48 + i * .32 + R.uniform(-.02, .02), .95, .035), .30, .05, (.86, .78, .66), k=.25)
    for z in (-.7, -.35, 0, .35, .7): beam('a', 'wood', (-.62, z, .08), (.62, z, .08), .06, .035, (.6, .52, .42))
    for x in (-.66, .66): rope((x, -.95, .05), (x, .95, .05), .02, .02)
many('dm_plank', plank, XY)
def mooring(cut):
    """two posts and a tarred hawser round them in eights. At one place on the last street the hawser is cut"""
    def f():
        for x in (-.55, .55): pipe('a', 'wood', [(x, 0, -.1), (x, 0, .78)], .14, (.52, .46, .38), 14); pipe('a', 'steel', [(x, 0, .74), (x, 0, .83)], .155, OXIDE, 14)
        for q in range(4): h = .20 + .085 * q; pipe('a', 'plain', [(.55 * math.cos(t) * 1.34 * (1 if abs(math.cos(t)) > .2 else 1), .22 * math.sin(2 * t) + .02, h + .02 * math.sin(t)) for t in [i * math.pi / 14 for i in range(29)]], .042, TARRED, 7, cap=False)
        if not cut: pipe('a', 'plain', [(-.75, .05, .3), (-1.0, -.45, .12), (-1.2, -1.0, -.15), (-1.3, -1.5, -.3)], .042, TARRED, 7)
        else:
            pipe('a', 'plain', [(.72, .05, .34), (.95, .35, .05), (1.02, .75, .05), (1.0, 1.05, -.02), (.98, 1.16, -.30), (.97, 1.15, -.48)], .046, TARRED, 8)
            for i in range(16): a = i * .393; pipe('a', 'plain', [(.97, 1.15, -.46), (.97 + .05 * math.cos(a), 1.15 + .05 * math.sin(a), -.53), (.97 + R.uniform(.05, .11) * math.cos(a), 1.15 + R.uniform(.05, .11) * math.sin(a), -.62 - R.uniform(0, .07))], .008, (.36, .31, .21), 4)
    return f
many('dm_moor', mooring(False), XY); many('dm_cut', mooring(True))

# ---------------------------------------------------------------- lamps. Every boat hangs one out, and somebody counts them
def storm(x, z, h, k=1.0, col=(.30, .175, .045), layer='a'):
    """a storm lantern, h = its foot"""
    pipe(layer, 'steel', [(x, z, h), (x, z, h + .05 * k)], .085 * k, col, 12); pipe(layer, 'glow', [(x, z, h + .05 * k), (x, z, h + .12 * k), (x, z, h + .21 * k)], [.055 * k, .078 * k, .05 * k], None, 12); pipe(layer, 'steel', [(x, z, h + .21 * k), (x, z, h + .27 * k), (x, z, h + .31 * k)], [.062 * k, .05 * k, .03 * k], col, 12)
    for a in (.8, .8 + math.pi): pipe(layer, 'steel', [(x + .095 * k * math.cos(a), z + .095 * k * math.sin(a), h + .02), (x + .105 * k * math.cos(a), z + .105 * k * math.sin(a), h + .15 * k), (x + .05 * k * math.cos(a), z + .05 * k * math.sin(a), h + .29 * k), (x, z, h + .40 * k)], .009 * k, col, 5)
def lamp():
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .24)], .24, (.26, .25, .22), 16); pipe('a', 'steel', [(0, 0, .1), (0, 0, 2.9)], .035, GREY, 9); pipe('a', 'steel', [(0, 0, 2.86), (.25, .25, 2.98), (.42, .42, 2.92)], .022, GREY, 7); pipe('a', 'steel', [(.42, .42, 2.93), (.42, .42, 2.80)], .008, TAR, 4); storm(.42, .42, 2.40, 1.25)
    box('a', 'paint', -.17, .045, 1.62, .17, .07, 1.86, WHITE); rope((0, 0, 1.2), (.0, .1, .5), .0, .016); coil(0, 0, .95, .09, 5)
many('dm_lamp', lamp, glow=True)
def bulbs():
    """eight metres of bulbs on a wire, rags between them"""
    for x in (.15, 7.85): beam('a', 'wood', (x, .5, -.1), (x, .5, 3.25), .11, .11, (.62, .55, .46)); beam('a', 'wood', (x, .2, 3.1), (x, .8, 3.1), .06, .06, (.62, .55, .46))
    sag = lambda t: 3.14 - .62 * 4 * t * (1 - t)
    pipe('a', 'plain', [(.15 + 7.7 * i / 22, .5, sag(i / 22)) for i in range(23)], .012, TAR, 5, cap=False)
    for i in range(1, 15):
        t = i / 15; x = .15 + 7.7 * t; h = sag(t)
        if i % 2: pipe('a', 'plain', [(x, .5, h), (x, .5, h - .07)], .024, TAR, 7); pipe('a', 'glow', [(x, .5, h - .07), (x, .5, h - .11), (x, .5, h - .165), (x, .5, h - .19)], [.022, .042, .042, .012], None, 10)
        else: c = tone(R.choice((OXIDE, TEAL, BONE, OCHRE, NAVY)), .1); face('a', 'plain', [(x - .10, .5, h), (x + .10, .5, h), (x + R.uniform(-.05, .05), .54, h - .28)], c)
many('dm_bulbs', bulbs, XY, glow=True)
def mast():
    """the Count: a ship's mast with one lantern for every boat of the town"""
    for i in range(12): a = i * .5236; pipe('a', 'plain', [(.85 * math.cos(a), .85 * math.sin(a), 0), (.78 * math.cos(a), .78 * math.sin(a), R.uniform(.30, .42))], R.uniform(.20, .27), (.25, .24, .22), 8)
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .34)], .8, (.21, .20, .18), 14); pipe('a', 'wood', [(0, 0, .2), (0, 0, 8.9)], [.17, .085], (.82, .70, .52), 14); pipe('a', 'plain', [(0, 0, 8.9), (0, 0, 9.05)], .12, OCHRE, 10)
    k = 0
    for h, w, n in ((3.1, 2.35, 13), (4.6, 1.95, 11), (6.0, 1.55, 7), (7.3, 1.1, 6)):
        for d in ((1, 0), (0, 1)):
            pipe('a', 'wood', [(-w * d[0], -w * d[1], h), (w * d[0], w * d[1], h)], [.045, .045], (.80, .68, .50), 8)
            for s in (-1, 1): rope((s * w * d[0], s * w * d[1], h), (0, 0, h + 1.15), .03, .012, TARRED, 5)
            for i in range(n):
                t = -1 + 2 * i / (n - 1); x, z = t * w * .97 * d[0], t * w * .97 * d[1]
                if abs(t) < .08 or (h == 7.3 and i == 5 and d[1]): continue
                k += 1; q = R.uniform(.52, .62); pipe('a', 'plain', [(x, z, h - .03), (x, z, h - q + .33)], .006, HEMP, 4); storm(x, z, h - q - .04, .82, R.choice(((.30, .175, .045), OXIDE, TEAL, (.12, .12, .12))))
    for x, z in ((-1.9, -1.9), (1.9, -1.9), (-1.9, 1.9), (1.9, 1.9)): rope((x, z, .02), (0, 0, 7.7), -.0, .018, TARRED, 4); pipe('a', 'steel', [(x, z, 0), (x, z, .12)], .05, OXIDE, 8)
    for i in range(14): h = .7 + .24 * i; (h < 3.0) and pipe('a', 'wood', [(-.20, .02, h), (.24, .02, h)], .02, (.7, .6, .46), 6)
    print('LANTERNS', k)
many('dm_mast', mast, glow=True)

# ---------------------------------------------------------------- the weigh house
def waag():
    W, D = 3.7, 2.6; P = [(x, z) for x in (-W, W) for z in (-D, D)]
    for x in range(-9, 10): beam('a', 'wood', (x * .45, -3.2, .10), (x * .45, 4.95, .10), .43, .07, (.72, .66, .58))
    beam('a', 'wood', (-4.25, 4.97, .05), (4.25, 4.97, .05), .22, .10, (.5, .44, .37), up=(0, 1, 0)); beam('a', 'wood', (4.25, -3.2, .05), (4.25, 4.95, .05), .22, .10, (.5, .44, .37), up=(1, 0, 0))
    for x, z in P: beam('a', 'wood', (x, z, .1), (x, z, 4.0), .30, .30, (.50, .43, .36)); box('a', 'plain', x - .26, z - .26, .1, x + .26, z + .26, .42, (.24, .23, .21)); [beam('a', 'wood', (x, z, 3.05), (x - math.copysign(.95, x), z, 3.98), .16, .14, (.52, .45, .37)), beam('a', 'wood', (x, z, 3.05), (x, z - math.copysign(.95, z), 3.98), .16, .14, (.52, .45, .37))]
    for z in (-D, D): beam('a', 'wood', (-W - .5, z, 4.12), (W + .5, z, 4.12), .26, .28, (.52, .45, .37))
    for x in (-W, W): beam('a', 'wood', (x, -D - .5, 4.12), (x, D + .5, 4.12), .26, .28, (.52, .45, .37))
    # a hipped roof of slates cut from roofing felt, a little open turret, a ship for a weathercock
    E, top, rl = .75, 6.35, 1.35; X, Z = W + E, D + E; n = 11
    for g in (-1, 1): face('a', 'plain', [(-X, g * Z, 4.0), (X, g * Z, 4.0), (rl, 0, top - .05), (-rl, 0, top - .05)], (.05, .045, .04)); face('a', 'plain', [(g * X, -Z, 4.0), (g * X, Z, 4.0), (g * rl, 0, top - .05)], (.05, .045, .04))
    for s in (1, 3):                                          # (the two slopes at the back are never seen)
        for r_ in range(n):
            a, b = r_ / n, (r_ + 1) / n; h0, h1 = 4.05 + (top - 4.05) * a, 4.05 + (top - 4.05) * b + .03
            lx = lambda t: X + (rl - X) * t; lz = lambda t: Z * (1 - t); m = int((lx(a) if s < 2 else lz(a)) * 2 / .30) + 1
            for i in range(m):
                u0, u1 = -1 + 2 * i / m, -1 + 2 * (i + 1) / m
                if R.random() < .015: continue
                c = tone(SLATE if R.random() > .14 else R.choice((OXIDE, (.12, .13, .10), TEAL)), .25); j = R.uniform(-.015, .02)
                if s < 2: g = 1 if s else -1; q = [(u0 * lx(a), g * lz(a), h0 + j), (u1 * lx(a), g * lz(a), h0 + j), (u1 * lx(b), g * lz(b), h1), (u0 * lx(b), g * lz(b), h1)]
                else: g = 1 if s == 3 else -1; q = [(g * lx(a), u0 * lz(a), h0 + j), (g * lx(a), u1 * lz(a), h0 + j), (g * lx(b), u1 * lz(b), h1), (g * lx(b), u0 * lz(b), h1)]
                face('a', 'plain', q, c)
    for a, b in (((-X, Z), (-rl, 0)), ((X, Z), (rl, 0)), ((X, -Z), (rl, 0)), ((-X, -Z), (-rl, 0))): beam('a', 'wood', (*a, 4.08), (*b, top + .06), .16, .07, (.4, .36, .31))
    beam('a', 'wood', (-rl - .1, 0, top + .05), (rl + .1, 0, top + .05), .2, .10, (.4, .36, .31))
    for x, z in ((-.5, -.5), (.5, -.5), (-.5, .5), (.5, .5)): beam('a', 'paint', (x, z, 5.9), (x, z, 7.5), .11, .11, BONE)
    for s in range(4):
        q = [(-.75, .75), (.75, .75), (.75, -.75), (-.75, -.75)]; a, b = q[s], q[(s + 1) % 4]; face('a', 'steel', [(*a, 7.45), (*b, 7.45), (0, 0, 8.35)], TEAL)
    storm(0, 0, 6.65, 1.9); pipe('a', 'steel', [(0, 0, 8.3), (0, 0, 9.2)], .025, TAR, 6); [face('a', 'steel', q, OCHRE) for q in ([(-.45, 0, 9.0), (.5, 0, 9.05), (.35, 0, 8.86), (-.35, 0, 8.84)], [(-.05, 0, 9.05), (.34, 0, 9.08), (-.02, 0, 9.55)], [(-.09, 0, 9.05), (-.38, 0, 9.08), (-.09, 0, 9.42)])]
    # the scale: an iron beam as long as a boat's keel, two pans of boiler plate
    zs = 4.05; [beam('a', 'wood', (x, 2.2, 3.72), (x, 4.35, 3.86), .17, .20, (.52, .45, .37)) for x in (-1.0, 1.0)]; beam('a', 'wood', (-1.25, 4.05, 3.98), (1.25, 4.05, 3.98), .18, .16, (.52, .45, .37))
    pipe('a', 'steel', [(0, zs, 3.95), (0, zs, 3.25)], .05, TAR, 9); torus('a', 'steel', (0, zs, 3.16), .13, .035, OCHRE, 1, 16, 7); tilt = .055
    for s in (-1, 1): pipe('a', 'steel', [(0, zs, 3.02), (s * 1.0, zs, 3.05 - s * tilt * .4), (s * 2.55, zs, 2.98 - s * tilt * 2.5)], [.13, .095, .05], OXIDE, 10)
    face('a', 'steel', [(-.05, zs + .04, 3.1), (.05, zs + .04, 3.1), (.10, zs + .04, 3.72)], OCHRE)
    for s in (-1, 1):
        e = (s * 2.5, zs, 2.95 - s * tilt * 2.5); y = .62 - s * tilt * 2.5
        for a in range(4): t = a * math.pi / 2 + .785; pipe('a', 'steel', [e, (e[0] + .78 * math.cos(t), zs + .78 * math.sin(t), y + .04)], .014, GREY, 5)
        pipe('a', 'steel', [(e[0], zs, y), (e[0], zs, y + .03), (e[0], zs, y + .09)], [.72, .86, .92], (.26, .22, .17), 26)
    for i, (x, r) in enumerate(((-2.85, .15), (-2.5, .125), (-2.2, .10))): pipe('a', 'plain', [(x, zs - .1, .72), (x, zs - .1, .72 + r * 1.9), (x, zs - .1, .74 + r * 2.0), (x, zs - .1, .74 + r * 2.6)], [r, r, r * .35, r * .42], (.38, .25, .06), 14)
    for x, z, r in ((2.25, zs - .2, .26), (2.72, zs + .05, .24), (2.45, zs + .32, .22)): pipe('a', 'plain', [(x, z, .46), (x, z, .58), (x, z, .74), (x, z, .84)], [r, r * 1.1, r * .9, r * .3], (.40, .34, .22), 12)
    # the bench with the weights, the chest, the board
    box('a', 'wood', -1.05, 2.35, .78, 1.05, 2.85, .86, (.7, .6, .48)); [beam('a', 'wood', (x, 2.6, .1), (x, 2.6, .8), .1, .36, (.6, .5, .4)) for x in (-.9, .9)]
    for i in range(7): r = .105 - .012 * i; x = -.82 + .25 * i; pipe('a', 'plain', [(x, 2.6, .86), (x, 2.6, .86 + r * 2), (x, 2.6, .86 + r * 2.1), (x, 2.6, .86 + r * 2.8)], [r, r, r * .3, r * .45], (.40, .26, .06), 14)
    for x in (-1.6, 1.6): beam('a', 'wood', (x, 3.1, 4.1), (x, 3.1, 5.0), .09, .09, (.5, .44, .37))
    beam('a', 'paint', (-2.0, 3.18, 4.74), (2.0, 3.18, 4.74), .62, .06, NAVY, up=(0, 1, 0)); text('a', 'DE WAAG', 0, 3.23, 4.58, .50, (.55, .42, .15)); [storm(x, 3.35, 2.95, 1.4) for x in (-3.0, 3.0)]; [pipe('a', 'steel', [(x, 2.7, 3.9), (x, 3.35, 3.9), (x, 3.35, 3.48)], .02, TAR, 5) for x in (-3.0, 3.0)]
many('dm_waag', waag, glow=True, samples=24)
def arch(new=False):
    """over the gangway where one comes in; `new`: somebody has been there in the night with a pot of paint"""
    for x in (-2.35, 2.35): beam('a', 'wood', (x, 0, -.1), (x, 0, 4.1), .22, .22, (.55, .48, .40)); beam('a', 'wood', (x, 0, 3.0), (x * .55, 0, 3.9), .13, .12, (.55, .48, .40)); coil(x, 0, .9, .17, 7); storm(x * 1.0, .30, 2.45, 1.3)
    for x in (-2.35, 2.35): pipe('a', 'steel', [(x, 0, 2.95), (x, .30, 2.95), (x, .30, 2.84)], .014, TAR, 5)
    for i, w in enumerate((.36, .34, .30)): beam('a', 'paint', (-2.75, .13, 3.92 - i * .345), (2.75, .13, 3.94 - i * .345), w, .055, (TEAL, TEAL, BONE)[i], up=(0, 1, 0))
    text('a', 'DRIJFMARKT', 0, .18, 3.58, .56, (.50, .46, .36)); text('a', 'TWO HUNDRED AND ONE.' if new else 'TWO HUNDRED BOATS. MIND THE GAP.', .05 if new else 0, .18, 3.165 if new else 3.18, .235 if new else .17, (.30, .035, .02) if new else (.16, .04, .025)); beam('a', 'wood', (-2.9, 0, 4.14), (2.9, 0, 4.14), .3, .07, (.45, .40, .33))
many('dm_arch', arch, glow=True); many('dm_arch_new', lambda: arch(True), glow=True)
def rod():
    """Bartel's line: a post with an arm, a line as thick as a finger down between the boards, a cowbell, and the stool"""
    beam('a', 'wood', (-.35, 0, -.1), (-.35, 0, 1.55), .15, .15, (.55, .48, .40)); beam('a', 'wood', (-.45, 0, 1.45), (.42, 0, 1.52), .10, .10, (.5, .44, .37)); beam('a', 'wood', (-.35, 0, 1.0), (.05, 0, 1.45), .07, .07, (.5, .44, .37))
    pipe('a', 'plain', [(.36, 0, 1.47), (.365, .01, .8), (.37, .0, .02)], .014, HEMP, 6); coil(-.35, 0, .62, .11, 6)
    pipe('a', 'plain', [(.365, 0, 1.18), (.365, 0, 1.10), (.365, 0, .93)], [.035, .06, .085], (.40, .28, .08), 12)
    for a in (0, 2.1, 4.2): beam('a', 'wood', (-.15 + .15 * math.cos(a), .55 + .15 * math.sin(a), 0), (-.15 + .10 * math.cos(a), .55 + .10 * math.sin(a), .40), .045, .045, (.5, .42, .33))
    pipe('a', 'wood', [(-.15, .55, .40), (-.15, .55, .45)], .19, (.62, .52, .40), 14); pipe('a', 'steel', [(.45, .5, .0), (.45, .5, .30)], [.13, .16], (.30, .33, .34), 14)
many('dm_rod', rod)
def board(at):
    """the way to the next mooring. The peg is moved by hand, at four in the morning"""
    def f():
        for x in (-1.05, 1.05): beam('a', 'wood', (x, 0, -.05), (x, 0, 2.35), .12, .12, (.58, .5, .42))
        for i in range(5): beam('a', 'paint', (-1.2, .09, .88 + i * .27), (1.2, .09, .88 + i * .27), .265, .035, (.075, .095, .085), up=(0, 1, 0), k=.06)
        beam('a', 'wood', (-1.35, 0, 2.38), (1.35, 0, 2.38), .36, .06, (.5, .44, .36)); text('a', 'WE ARE AT', 0, .12, 1.98, .17, (.42, .40, .33))
        for i, n in enumerate(('THE MILL', 'THE RIBS', 'THE STEEPLE')):
            h = 1.62 - i * .31; on = i == at; text('a', n, .16, .12, h, .20, (.50, .46, .36) if on else (.20, .215, .19)); pipe('a', 'plain', [(-.92, .10, h + .06), (-.92, .15, h + .06)], .035, TAR, 8)
            if on: pipe('a', 'plain', [(-.92, .12, h + .06), (-.92, .30, h + .08)], .045, (.42, .06, .03), 10); torus('a', 'plain', (-.92, .17, h + .06), .085, .018, HEMP, 1, 14, 6)
    return f
for i in range(3): many('dm_board_%d' % i, board(i))

# ---------------------------------------------------------------- on the water
def garden(k):
    """a raft with earth on it: cabbages, beans, a scarecrow of a diver's suit"""
    def f():
        for i in range(7): pipe('a', 'wood', [(-3.0, -1.35 + .45 * i, -.66), (3.0, -1.35 + .45 * i, -.66)], .17, (.46, .41, .34), 10)
        for z in (-1.42, 1.42): beam('a', 'wood', (-2.9, z, -.36), (2.9, z, -.36), .34, .06, (.62, .55, .46), up=(0, 1, 0))
        for x in (-2.9, 2.9): beam('a', 'wood', (x, -1.42, -.36), (x, 1.42, -.36), .34, .06, (.62, .55, .46), up=(1, 0, 0))
        box('a', 'plain', -2.86, -1.38, -.5, 2.86, 1.38, -.25, (.045, .032, .022))
        def leaf(x, z, h, a, l, w, c, up=.5): d = (math.cos(a), math.sin(a)); face('a', 'plain', [(x, z, h), (x + d[0] * l * .55 - d[1] * w, z + d[1] * l * .55 + d[0] * w, h + l * up), (x + d[0] * l, z + d[1] * l, h + l * up * .7), (x + d[0] * l * .55 + d[1] * w, z + d[1] * l * .55 - d[0] * w, h + l * up)], tone(c, .2))
        if k == 0:
            for i in range(8):
                for j in range(4):
                    x, z = -2.45 + .70 * i, -1.0 + .66 * j
                    if R.random() < .1: continue
                    c = R.choice(((.075, .15, .05), (.11, .17, .07), (.10, .06, .10)))
                    for q in range(15): leaf(x, z, -.25, q * .84 + R.random() * .4, R.uniform(.20, .30), .085, c, .25 + .9 * (q / 15))
                    pipe('a', 'plain', [(x, z, -.22), (x, z, -.10), (x, z, -.02)], [.08, .12, .05], tuple(v * 1.3 for v in c), 10)
        else:
            for i in range(6):
                x = -2.4 + .95 * i; T = (x, 0, 1.55)
                for dx, dz in ((-.3, -.9), (.3, -.9), (-.3, .9), (.3, .9)):
                    pipe('a', 'wood', [(x + dx, dz, -.25), (x - dx * .12, -dz * .12, 1.7)], .018, (.8, .7, .5), 6)
                    for q in range(16): t = R.uniform(.05, .95); leaf(x + dx * (1 - 1.12 * t), dz * (1 - 1.12 * t), -.25 + 1.9 * t, R.uniform(0, 6.28), R.uniform(.14, .24), .08, LEAF, R.uniform(-.5, .5))
                    for q in range(3): t = R.uniform(.3, .85); y = -.25 + 1.9 * t; pipe('a', 'plain', [(x + dx * (1 - 1.12 * t), dz * (1 - 1.12 * t), y), (x + dx * (1 - 1.12 * t) + .03, dz * (1 - 1.12 * t) + .03, y - .2)], .012, (.13, .20, .05), 5)
            pipe('a', 'wood', [(-2.4, 0, 1.62), (2.4, 0, 1.62)], .02, (.8, .7, .5), 6)
        if k == 2: pass
        for x in (-2.6, 2.6): rope((x, 1.45, -.3), (x + .2, 1.9, -.75), .05)
    return f
many('dm_garden_a', garden(0), XY); many('dm_garden_b', garden(1), XY)
def row(k):
    """a rowing boat, the right way up: a = oars and a can, b = under a sheet, c = baskets of eels"""
    col, tr = ((TEAL, BONE), (OXIDE, WHITE), (GREEN, OCHRE))[k]
    def f():
        L, B = 2.35, .80; w = lambda t: B * max(.03, 1 - abs(t) ** 2.7) ** .72; sh = lambda t: -.36 + .17 * t * t + (.05 * t); T = [-1 + i / 12 for i in range(25)]; S = [(.70, -.92), (.84, -.74), (.94, -.56), (1.0, 0)]
        for s in (-1, 1):
            for (a, h), (b, g) in zip(S, S[1:]):
                for t, q in zip(T, T[1:]):
                    P = lambda t, a, h: (t * L * (.93 + .07 * (a - .7) / .3), s * w(t) * a, h if h < -.5 else sh(t)); u = [(t * L / 2, a), (q * L / 2, a), (q * L / 2, a + .2), (t * L / 2, a + .2)]; c = tone(tr if h == -.56 else col, .06)
                    face('a', 'paint', [P(t, a, h), P(q, a, h), P(q, b, g), P(t, b, g)], c, u); I = lambda t, a, h: (P(t, a, h)[0] * .985, P(t, a, h)[1] - s * .03, P(t, a, h)[2]); face('a', 'wood', [I(t, a, h), I(q, a, h), I(q, b, g), I(t, b, g)], tone((.62, .56, .47), .1), u)
            pipe('a', 'wood', [(t * L, s * w(t) * 1.01, sh(t) + .015) for t in T], .032, (.55, .48, .38), 7)
        for i in range(7): z = -.48 + .16 * i; n = [t for t in T if w(t) * .70 > abs(z) + .05]; (n) and beam('a', 'wood', (n[0] * L * .9, z, -.70), (n[-1] * L * .9, z, -.70), .15, .03, (.66, .60, .5))
        for t in (-.62, -.05, .48): beam('a', 'wood', (t * L, -w(t) * .95, -.44), (t * L, w(t) * .95, -.44), .24, .045, (.74, .67, .55))
        rope((L * .96, 0, -.2), (L * 1.10, .55, -.74), .04, .02)
        if k == 0: [pipe('a', 'wood', [(-1.4, z, -.34), (1.1, z * .5, -.36)], .026, (.85, .76, .58), 7) for z in (-.28, .28)]; [beam('a', 'paint', (1.05, z * .5, -.36), (1.62, z * .42, -.37), .15, .025, BONE) for z in (-.28, .28)]; box('a', 'steel', -1.75, -.13, -.68, -1.5, .13, -.40, OXIDE)
        if k == 1:
            def q(t, v): return (t * L * .93, v * (w(t) * 1.06), sh(t) + .05 + (.34 * (1 - abs(v)) * (1 - t * t * .8)) + .02 * math.sin(t * 9 + v * 5))
            V = [-1.02, -.8, -.5, -.2, .1, .4, .7, .9, 1.02]
            for t, u in zip(T[1:], T[2:-1]): [face('a', 'plain', [q(t, v), q(u, v), q(u, y), q(t, y)], tone((.11, .125, .10), .05)) for v, y in zip(V, V[1:])]
            for t in (-.6, -.1, .42): pipe('a', 'plain', [tuple(c + (0, 0, .012)[i] for i, c in enumerate(q(t, v))) for v in V], .016, HEMP, 5, cap=False)
        if k == 2:
            for x in (-.85, .35, .95):
                for i in range(5): h = -.66 + .085 * i; torus('a', 'plain', (x, 0, h), .25 + .015 * i, .045, (.34, .25, .13), 2, 18, 6)
                for i in range(7): a = i * .9; pipe('a', 'plain', [(x + .18 * math.cos(a), .18 * math.sin(a), -.28), (x + .1 * math.cos(a + .8), .1 * math.sin(a + .8), -.22), (x + .17 * math.cos(a + 1.7), .17 * math.sin(a + 1.7), -.27)], .028, (.055, .06, .045), 6)
    return f
for k, c in enumerate('abc'): many('dm_row_' + c, row(k), XY)
def dolphin(light):
    """three piles lashed together in deep water, a white cap"""
    def f():
        for a in (0.4, 2.5, 4.6): pipe('a', 'wood', [(.38 * math.cos(a), .38 * math.sin(a), -1.0), (.17 * math.cos(a), .17 * math.sin(a), 1.35)], [.17, .145], (.40, .36, .31), 12); pipe('a', 'plain', [(.17 * math.cos(a), .17 * math.sin(a), 1.34), (.165 * math.cos(a), .165 * math.sin(a), 1.60)], .155, WHITE, 12); pipe('a', 'plain', [(.385 * math.cos(a), .385 * math.sin(a), -.95), (.36 * math.cos(a), .36 * math.sin(a), -.55)], .18, (.04, .06, .02), 12)
        for h in (.80, .87, .94, 1.01): torus('a', 'plain', (0, 0, h), .345 - .03 * (h - .8), .03, TARRED, 2, 20, 6)
        if light: pipe('a', 'steel', [(0, 0, 1.4), (0, 0, 2.05)], .03, GREY, 7); storm(0, 0, 2.05, 1.5, OXIDE)
    return f
many('dm_pile', dolphin(False)); many('dm_pile_lit', dolphin(True), glow=True)
def reeds(seed, r, n, tall):
    """the edge of the land: reed, last year's and this year's"""
    def f():
        for i in range(n):
            a, q = R.uniform(0, 6.283), r * R.random() ** .6; x, z = q * math.cos(a), q * math.sin(a) * .8; h = tall * R.uniform(.6, 1.05) * (1 - .25 * q / r); dx, dz = R.uniform(-.22, .30), R.uniform(-.25, .18); old = R.random() < .45; c = tone(STRAW if old else REED, .25); g = -.95
            p = lambda t: (x + dx * t * t, z + dz * t * t, g + (h + .2) * t); w = .012
            for t, u in ((0, .35), (.35, .7), (.7, 1)): A, B_ = p(t), p(u); k, l = w * (1.2 - t), w * (1.2 - u); face('a', 'plain', [(A[0] - k, A[1] + k, A[2]), (A[0] + k, A[1] - k, A[2]), (B_[0] + l, B_[1] - l, B_[2]), (B_[0] - l, B_[1] + l, B_[2])], c)
            for _ in range(3): t = R.uniform(.25, .85); A = p(t); b = R.uniform(0, 6.28); l = R.uniform(.25, .55); d = (math.cos(b) * l, math.sin(b) * l); face('a', 'plain', [(A[0], A[1], A[2]), (A[0] + d[0] * .5 - .012, A[1] + d[1] * .5 + .012, A[2] + l * .55), (A[0] + d[0], A[1] + d[1], A[2] + l * .35), (A[0] + d[0] * .5 + .012, A[1] + d[1] * .5 - .012, A[2] + l * .5)], tone(c, .2))
            if R.random() < .5:
                A = p(1)
                for _ in range(5): face('a', 'plain', [A, (A[0] + R.uniform(-.06, .10), A[1] + R.uniform(-.09, .05), A[2] + R.uniform(.05, .18)), (A[0] + R.uniform(-.03, .12), A[1] + R.uniform(-.1, .04), A[2] - R.uniform(.02, .10))], tone((.20, .145, .095), .25))
            elif R.random() < .25: A = p(.96); pipe('a', 'plain', [(A[0], A[1], A[2] - .10), (A[0], A[1], A[2] + .08)], .024, (.11, .055, .025), 7)
    return f
many('dm_reed_a', reeds(1, 1.5, 330, 2.5)); many('dm_reed_b', reeds(2, 1.05, 190, 2.1)); many('dm_reed_c', reeds(3, .7, 90, 1.7))
def lily(n, r, seed):
    def f():
        P = []
        for _ in range(400):
            if len(P) >= n: break
            x, z, q = R.uniform(-r, r), R.uniform(-r, r) * .8, R.uniform(.13, .30)
            if (x / r) ** 2 + (z / r / .8) ** 2 > 1 or any(math.hypot(x - a, z - b) < (q + c) * .92 for a, b, c in P): continue
            P.append((x, z, q)); g = R.uniform(0, 6.28); c = tone(R.choice(((.055, .115, .035), (.085, .14, .035), (.13, .12, .04), (.10, .055, .03))), .2); h = WATER + .012 + R.uniform(0, .01); V = [(x, z, h)] + [(x + q * math.cos(g + .18 + i * (6.283 - .36) / 14), z + q * math.sin(g + .18 + i * (6.283 - .36) / 14), h + R.uniform(0, .012)) for i in range(15)]; face('a', 'plain', V, c)
            if R.random() < .13: [face('a', 'plain', [(x, z, h + .01), (x + .05 * math.cos(a - .3), z + .05 * math.sin(a - .3), h + .09), (x + .10 * math.cos(a), z + .10 * math.sin(a), h + .10), (x + .05 * math.cos(a + .3), z + .05 * math.sin(a + .3), h + .09)], (.55, .50, .42)) for a in [i * .7 for i in range(9)]]
    return f
many('dm_lily_a', lily(34, 2.2, 1)); many('dm_lily_b', lily(16, 1.4, 2))

# ---------------------------------------------------------------- work
def smoker():
    """an oil drum with a chimney: eels, all day"""
    pipe('a', 'steel', [(0, 0, .28), (0, 0, 1.5)], .42, (.10, .085, .075), 20); [pipe('a', 'steel', [(0, 0, h), (0, 0, h + .03)], .435, OXIDE, 20) for h in (.28, .68, 1.08, 1.47)]; pipe('a', 'steel', [(0, 0, 1.5), (0, 0, 1.62)], [.44, .18], OXIDE, 18); pipe('a', 'steel', [(-.05, -.05, 1.6), (-.05, -.05, 2.75)], .085, (.09, .08, .075), 10); pipe('a', 'steel', [(-.05, -.05, 2.82), (-.05, -.05, 2.95)], [.16, .02], OXIDE, 10)
    for a in range(4): t = a * 1.571 + .785; box('a', 'plain', .36 * math.cos(t) - .1, .36 * math.sin(t) - .1, 0, .36 * math.cos(t) + .1, .36 * math.sin(t) + .1, .28, BRICK)
    face('a', 'glow', [(-.15, .425, .40), (.15, .425, .40), (.15, .425, .62), (-.15, .425, .62)], (1, 1, 1)); [beam('a', 'steel', (-.15 + .1 * i, .44, .38), (-.15 + .1 * i, .44, .64), .02, .02, TAR) for i in range(4)]
    for x in (.9, 2.3): beam('a', 'wood', (x, 0, 0), (x, 0, 1.75), .08, .08, (.6, .52, .42)); beam('a', 'wood', (x, -.35, .05), (x, .35, .05), .08, .08, (.6, .52, .42))
    for h in (1.7, ): pipe('a', 'wood', [(.8, 0, h), (2.4, 0, h)], .025, (.7, .6, .46), 7)
    for i in range(11): x = .98 + .125 * i; l = R.uniform(.55, .85); pipe('a', 'plain', [(x, .0, 1.70), (x + .01, .02, 1.66), (x + .02, .03, 1.66 - l * .5), (x + R.uniform(-.03, .03), .02, 1.66 - l)], [.012, .034, .032, .008], R.choice(((.17, .095, .035), (.13, .07, .03), (.22, .13, .05))), 8)
    for i in range(9): pipe('a', 'wood', [(-.95 + .05 * (i % 3), -.35 + .1 * i, .08 + .11 * (i % 2)), (-.55, -.33 + .1 * i, .08 + .11 * (i % 2))], .055, (.5, .42, .33), 7)
many('dm_smoker', smoker, glow=True)
def fykes():
    """long nets with hoops in them, hung up to dry"""
    for x in (.15, 2.0, 3.85): beam('a', 'wood', (x, .5, 0), (x, .5, 2.15), .10, .10, (.6, .53, .44))
    pipe('a', 'wood', [(0, .5, 2.12), (4, .5, 2.10)], .04, (.68, .6, .48), 8)
    for q, x in enumerate((.62, 1.45, 2.55, 3.35)):
        H = [(2.0, .30), (1.60, .27), (1.18, .22), (.78, .16), (.42, .09)]
        for h, r in H: torus('a', 'plain', (x, .52, h), r, .014, (.5, .42, .28), 2, 18, 5)
        for (h, r), (g, s) in zip(H, H[1:]):
            for i in range(14): a, b = i * .4488, (i + 1) * .4488; face('a', 'net', [(x + r * math.cos(a), .52 + r * math.sin(a), h), (x + r * math.cos(b), .52 + r * math.sin(b), h), (x + s * math.cos(b), .52 + s * math.sin(b), g), (x + s * math.cos(a), .52 + s * math.sin(a), g)], ((.11, .15, .12), (.16, .12, .07))[q % 2], [(i * .20, h * 1.1), (i * .20 + .20, h * 1.1), (i * .20 + .20, g * 1.1), (i * .20, g * 1.1)])
        [pipe('a', 'plain', [(x + .30 * math.cos(a), .52 + .30 * math.sin(a), 2.0), (x, .52, 2.12)], .008, HEMP, 4) for a in (0, 2.1, 4.2)]; pipe('a', 'plain', [(x, .52, .42), (x + .05, .55, .12)], .02, (.11, .15, .12), 5)
    for x in (.9, 3.0): pipe('a', 'plain', [(x, .9, .02), (x, .9, .12)], .12, (.42, .20, .05), 10)
many('dm_fykes', fykes, XY)
def g_veg():
    for i in range(3): x = -.9 + i * .88; box('a', 'wood', x - .38, .06, .94, x + .38, .68, 1.06, (.78, .68, .54)); c = ((.11, .18, .06), (.34, .12, .03), (.26, .16, .22))[i]; [pipe('a', 'plain', [(x + a, z, 1.06), (x + a, z, 1.12 + R.uniform(0, .05)), (x + a, z, 1.20)], [.055, .075, .03], tone(c, .2), 9) for a in (-.28, -.14, 0, .14, .28) for z in (.16, .31, .46, .60)]
    for i in range(7): x = -1.2 + i * .4; pipe('a', 'plain', [(x, .9, 2.02), (x, .9, 1.75), (x, .9, 1.60)], [.01, .05, .012], R.choice(((.38, .33, .22), (.30, .10, .05))), 7)
def g_cloth():
    for i in range(6): x = -1.15 + i * .46; h = .94; [box('a', 'plain', x - .19, .10 + .01 * j, h + j * .075, x + .19, .60, h + .065 + j * .075, tone(R.choice((OXIDE, NAVY, OCHRE, TEAL, BONE, GREEN)), .1)) for j in range(R.randint(2, 5))]
    for i, c in enumerate((NAVY, OCHRE, OXIDE)): x = -1.15 + .8 * i; [face('a', 'plain', [(x + .13 * k, .96 + .02 * math.sin(k * 2), 2.0), (x + .13 * k + .13, .96 + .02 * math.sin(k * 2 + 2), 2.0), (x + .13 * k + .13, .98 + .04 * math.sin(k * 2 + 2), 1.22), (x + .13 * k, .98 + .04 * math.sin(k * 2), 1.22)], tone(c, .06)) for k in range(4)]
def g_eel():
    for i in range(2): x = -.75 + i * 1.3; pipe('a', 'wood', [(x, .32, .94), (x, .32, 1.28)], [.36, .40], (.62, .54, .42), 18); pipe('a', 'plain', [(x, .32, 1.27), (x, .32, 1.275)], .36, (.03, .045, .045), 18); [pipe('a', 'plain', [(x + .2 * math.cos(a + .35 * t), .32 + .2 * math.sin(a + .35 * t), 1.285 + .015 * (t % 2)) for t in range(6)], [.012, .03, .034, .034, .026, .008], (.07, .075, .05), 6) for a in (0, 1.3, 2.4, 3.9, 5.0)]
    lantern('a', 1.2, .78, 1.75, (0, 1))
many('dm_stall_veg', stall((.20, .24, .09), (.38, .35, .27), g_veg)); many('dm_stall_cloth', stall((.25, .055, .035), (.36, .31, .21), g_cloth)); many('dm_stall_eel', stall((.045, .10, .13), (.36, .34, .28), g_eel))
def funnel():
    """rain is what one drinks out here: a sail spread over a frame, a barrel under it"""
    for x, z, h in ((-1.3, -1.0, 2.5), (1.3, -1.0, 2.5), (-1.3, 1.0, 2.2), (1.3, 1.0, 2.2)): pipe('a', 'wood', [(x, z, 0), (x, z, h)], .05, (.7, .6, .46), 8)
    n = 12; g = lambda i, j: (-1.3 + 2.6 * i / n, -1.0 + 2.0 * j / n, (2.48 - .3 * j / n) - .85 * math.exp(-(((i / n - .5) * 3.0) ** 2 + ((j / n - .5) * 2.8) ** 2)))
    for i in range(n): [face('a', 'plain', [g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)], tone((.36, .33, .26), .05)) for j in range(n)]
    barrel('a', 0, 0, (.10, .19, .28), r=.42, h=1.15); pipe('a', 'plain', [(0, 0, 1.3), (0, 0, 1.62)], [.03, .06], TAR, 8); pipe('a', 'steel', [(.30, .30, .3), (.45, .45, .3)], .02, OCHRE, 6); box('a', 'wood', .35, .35, 0, .68, .68, .12, (.6, .5, .4))
many('dm_rain', funnel)

# ---------------------------------------------------------------- the three places where the town ties up
def ribs():
    """a greenhouse for forty thousand tomatoes: the frame, a few panes, what climbs up it"""
    L, W, H = 11.0, 6.5, 8.4; G = (.24, .27, .26); arc = lambda t: (W * math.cos(t), -1.6 + (H + .8) * max(0, math.sin(t)) ** .8)
    for i in range(12):
        x = -L + 2 * i; lost = i in (4, 9); T = [k * math.pi / 16 for k in range(17)]; T = T if not lost else T[:6 + i % 3]; lean = .5 * math.sin(i * 2.1); pipe('a', 'steel', [(x + lean * (arc(t)[1] + 1.6) / 9, *arc(t)) for t in T], .10, G, 8)
        if i < 11:
            for k in range(1, 16):
                if R.random() < (.25 if 2 < k < 14 else .1) or lost or i + 1 in (4, 9) and k > 5: continue
                t = k * math.pi / 16; pipe('a', 'steel', [(x + lean * (arc(t)[1] + 1.6) / 9, *arc(t)), (x + 2, *arc(t))], .035, G, 5)
                if R.random() < .30 and k < 15: u = t + math.pi / 16; face('a', 'glass', [(x + .08, *arc(t)), (x + 1.92, *arc(t)), (x + 1.92, *arc(u)), (x + .08, *arc(u))], R.choice(((.07, .12, .12), (.10, .15, .14), (.05, .09, .07))))
    for _ in range(16):
        x, t0 = R.uniform(-L, L), R.uniform(.05, .5) + (math.pi - .6 if R.random() < .4 else 0); t = t0; V = []
        for k in range(int(R.uniform(6, 16))): V.append((x, *arc(t))); x += R.uniform(-.3, .3); t += .10 if t0 < 1 else -.10
        pipe('a', 'plain', V, .045, (.07, .09, .035), 5)
        for p in V: [face('a', 'plain', [(p[0] + R.uniform(-.5, .5), p[1] + R.uniform(-.4, .4), p[2] + R.uniform(-.5, .3)) for _ in range(3)], tone(LEAF, .35)) for _ in range(16)]
many('dm_ribs', ribs, XY)
def steeple():
    """the tower of Verdronken Kerk's sister: four metres of brick above the water, the clock at twenty past four, slates, the cock"""
    a = 3.0; H = 8.6; n = 30
    for s, (ax, sg) in enumerate(((1, 1), (0, 1))):
        for r_ in range(int((H + 1.2) / .125)):
            h = -1.2 + r_ * .125; o = (r_ % 2) * .17
            for i in range(-1, 18):
                u0, u1 = max(-a, -a + i * .345 + o), min(a, -a + i * .345 + o + .33)
                if u1 - u0 < .03 or (abs((u0 + u1) / 2) < .62 and 3.1 < h < 5.1 + .5 * math.cos((u0 + u1) / 2 * 2)): continue
                d = a + R.uniform(-.006, .010) + (.10 if abs((u0 + u1) / 2) > a - .42 or 5.55 < h < 5.85 or h > H - .5 else 0); c = tone(BRICK if R.random() > .12 else R.choice(((.16, .065, .045), (.30, .15, .09))), .22); c = tuple(x * (1 - .55 * max(0, min(1, (1.0 - h) / 1.5))) + y * .55 * max(0, min(1, (1.0 - h) / 1.5)) for x, y in zip(c, (.04, .06, .025)))
                q = [(u0, d, h), (u1, d, h), (u1, d, h + .113), (u0, d, h + .113)]; q = q if ax else [(b, u, g) for u, b, g in q]; face('a', 'plain', q, c)
        P = (lambda u, d, h: (u, d, h)) if ax else (lambda u, d, h: (d, u, h)); face('a', 'plain', [P(-a, a - .03, -1.2), P(a, a - .03, -1.2), P(a, a - .03, H), P(-a, a - .03, H)], (.15, .14, .12)); face('a', 'plain', [P(-.62, a - .02, 3.1), P(.62, a - .02, 3.1), P(.62, a - .02, 5.2), P(0, a - .02, 5.7), P(-.62, a - .02, 5.2)], (.012, .012, .012))
        for k in range(8): beam('a', 'wood', P(-.6, a + .01, 3.2 + .26 * k), P(.6, a + .01, 3.2 + .26 * k), .22, .03, (.45, .42, .36), up=P(0, .7, .7))
        N_ = 40; C = P(0, a + .14, 7.0); R1 = 1.12; face('a', 'paint', [P(R1 * math.cos(6.2832 * i / N_), a + .13, 7.0 + R1 * math.sin(6.2832 * i / N_)) for i in range(N_)], (.055, .065, .07)); torus('a', 'plain', C, R1, .06, (.40, .28, .08), 1 if ax else 0, 40, 6)
        for i in range(12): t = i * math.pi / 6; beam('a', 'plain', P(.86 * math.cos(t), a + .16, 7.0 + .86 * math.sin(t)), P(1.02 * math.cos(t), a + .16, 7.0 + 1.02 * math.sin(t)), .09 if i % 3 == 0 else .05, .02, (.48, .35, .11), up=P(0, 1, 0))
        for ln, t, w in ((.58, math.radians(90 - 130), .10), (.88, math.radians(90 - 120), .07)): beam('a', 'plain', P(0, a + .18, 7.0), P(ln * math.cos(t), a + .18, 7.0 + ln * math.sin(t)), w, .02, (.48, .35, .11), up=P(0, 1, 0))
    m, top = 22, 17.5
    for s in range(4):
        for r_ in range(m):
            p, q = r_ / m, (r_ + 1) / m; f = lambda t: (a + .45) * (1 - t) ** 1.12; h0, h1 = H + (top - H) * p, H + (top - H) * q + .06; c_ = max(1, int(2 * f(p) / .36))
            for i in range(c_):
                u0, u1 = -1 + 2 * i / c_, -1 + 2 * (i + 1) / c_
                if R.random() < .05 or (s == 0 and 5 < r_ < 10 and abs(u0 + .2) < .28): continue
                v = [(u0 * f(p), f(p) + .02, h0), (u1 * f(p), f(p) + .02, h0), (u1 * f(q), f(q), h1), (u0 * f(q), f(q), h1)]; t = s * math.pi / 2; face('a', 'plain', [(x * math.cos(t) + z * math.sin(t), -x * math.sin(t) + z * math.cos(t), y) for x, z, y in v], tone(SLATE if R.random() > .2 else (.065, .085, .06), .3))
        t = s * math.pi / 2 + math.pi / 4; pipe('a', 'steel', [((a + .45) * (1 - k / 10) ** 1.12 * 1.414 * math.cos(t), (a + .45) * (1 - k / 10) ** 1.12 * 1.414 * math.sin(t), H + (top - H) * k / 10) for k in range(11)], .05, (.18, .26, .22), 6)
        face('a', 'wood', [((a + .2) * (1 - .98 * k) * x, (a + .2) * (1 - .98 * k) * z, H + .1 + (top - H - .6) * k) for x, z, k in ((-1, 1, 0), (1, 1, 0), (0, 0, 1))], (.10, .085, .07)) if s == 0 else None
    pipe('a', 'steel', [(0, 0, top - .2), (0, 0, top + 1.5)], .05, TAR, 7); torus('a', 'plain', (0, 0, top + .5), .16, .07, (.42, .30, .08), 2, 14, 7); face('a', 'plain', [(-.55, .02, top + 1.5), (-.28, .02, top + 1.35), (.25, .02, top + 1.35), (.48, .02, top + 1.72), (.30, .02, top + 1.62), (.08, .02, top + 1.62), (-.22, .02, top + 1.85), (-.34, .02, top + 1.98)], (.42, .30, .08))
many('dm_steeple', steeple, samples=24)
def mill():
    """a windmill to its knees in the water. Nothing in it grinds any more; one sail is gone, one hangs"""
    n = 8; lean = (.06, .035); ring = lambda h, r: [(r * math.cos(math.pi / 8 + i * math.pi / 4) + lean[0] * h, r * math.sin(math.pi / 8 + i * math.pi / 4) + lean[1] * h, h) for i in range(n)]
    D0, D1 = ring(-1.0, 3.50), ring(2.34, 3.17); [face('a', 'plain', [D0[i], D0[(i + 1) % n], D1[(i + 1) % n], D1[i]], (.11, .10, .085)) for i in range(n)]      # the mortar, and the bricks on it
    for r_ in range(33):
        h = -1.0 + r_ * .1; A, B_ = ring(h, 3.55 - .01 * r_), ring(h + .085, 3.55 - .01 * r_); wet_ = .55 * max(0, min(1, (.9 - h) / 1.5)); half = r_ % 2 * .5
        for i in range(n):
            L_ = lambda P, t: tuple(P[i][q] + (P[(i + 1) % n][q] - P[i][q]) * t for q in range(3))
            for k in range(-1, 11):
                t, u = max(0, (k + half) / 11), min(1, (k + half + .93) / 11)
                if u - t < .01 or R.random() < .012: continue
                c = tuple(x * (1 - wet_) + y * wet_ for x, y in zip(tone(BRICK, .32), (.035, .055, .02))); face('a', 'plain', [L_(A, t), L_(A, u), L_(B_, u), L_(B_, t)], c)
    for r_ in range(34):                                       # thatch, grey, moss on the lee side
        h = 2.25 + r_ * .215; w = lambda h: 3.45 - (h - 2.25) * .195; A, B_ = ring(h - .12, w(h) + .07), ring(h + .22, w(h + .22))
        for i in range(n):
            for k in range(16):
                if r_ in (11, 12, 13, 14, 15) and i == 1 and 4 < k < 11: continue
                t, u = k / 16, (k + 1) / 16; L_ = lambda P, t: tuple(P[i][q] + (P[(i + 1) % n][q] - P[i][q]) * t for q in range(3)); j = R.uniform(-.06, .03); a_ = L_(A, t); b_ = L_(A, u); face('a', 'plain', [(a_[0], a_[1], a_[2] + j), (b_[0], b_[1], b_[2] + j), L_(B_, u), L_(B_, t)], tone((.17, .145, .105) if R.random() > .18 else (.075, .10, .035), .28))
    f0 = ring(2.1, 3.9); [beam('a', 'wood', f0[i], f0[(i + 1) % n], .5, .09, (.5, .44, .37)) for i in range(n)]; top = 9.55; cx, cz = lean[0] * top, lean[1] * top
    for r_ in range(9):                                        # the cap
        a, b = r_ * .157, (r_ + 1) * .157; C = lambda t, i: (cx + 2.05 * math.cos(t) * math.cos(i * .2618), cz + 1.85 * math.cos(t) * math.sin(i * .2618), top + 1.55 * math.sin(t))
        for i in range(24): face('a', 'plain', [C(a, i), C(a, i + 1), C(b, i + 1), C(b, i)], tone((.10, .105, .095), .25))
    hub = (cx + .5, cz + 2.55, top + .55); pipe('a', 'steel', [(cx, cz, top + .7), hub], .24, TAR, 10)
    for q, (ang, ln) in enumerate(((.62, 7.6), (.62 + math.pi / 2, 7.6), (.62 + math.pi, 3.1), (.62 - math.pi / 2, 7.0))):
        d = (math.cos(ang), math.sin(ang)); e = (-d[1], d[0]); at = lambda l, w: (hub[0] + d[0] * l + e[0] * w, hub[1] + .25 - .0 * l, hub[2] + d[1] * l + e[1] * w); beam('a', 'wood', at(-.3, 0), at(ln, 0), .24, .17, (.55, .48, .40), up=(0, 1, 0))
        if q == 2: continue
        for w in (.55, 1.1, 1.6): (q != 3 or w < 1.5) and beam('a', 'wood', at(1.4, w), at(ln - .1, w), .05, .045, (.58, .5, .42), up=(0, 1, 0))
        for k in range(int((ln - 1.3) / .42)): (R.random() > .12) and beam('a', 'wood', at(1.4 + .42 * k, -.25), at(1.4 + .42 * k, 1.62 if R.random() > .2 else 1.0), .055, .04, (.58, .5, .42), up=(0, 1, 0))
        if q == 0: drape('a', [[at(2.0 + .7 * i, .1) for i in range(7)], [tuple(x + (0, .25 * math.sin(i * 2), -.1)[j] for j, x in enumerate(at(2.0 + .7 * i, 1.5 - .5 * (i % 3 == 2)))) for i in range(7)]], (.30, .275, .22))
    face('a', 'plain', [(-.55 + .1, 3.42, .9), (.55 + .1, 3.42, .9), (.55 + .1, 3.38, 2.0), (-.55 + .1, 3.38, 2.0)], (.012, .012, .012)); pipe('a', 'plain', [(-.06, -.035, -1.0), (.13, .075, 2.3)], [3.22, 3.12], (.10, .095, .085), 8)
many('dm_mill', mill, samples=24)
