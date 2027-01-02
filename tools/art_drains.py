"""What stands in the drains under the towns (tools/maps/drains_*.py) as .blend files for tools/art_kit.py: salt as it grows (the people in it: tools/art_salt_people.py), lager tuns, a treadwheel, the flush gate,
a punt, a shrine of found things, walls of skulls, an engine that fell through the roof.
Run: python -I tools/art_drains.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up. Height 0 is the walkway; the water of a channel stands at -0.26."""
import sys, os, math, json
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_drijfmarkt.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the streets')], _p, 'exec'), globals())
SALT, CRUST, IRON, OAK, WAX, BONES, MOLD, BRASS = (.56, .55, .50), (.42, .39, .32), (.060, .058, .056), (.20, .125, .060), (.52, .47, .33), (.44, .40, .30), (.10, .115, .06), (.40, .28, .09)
DRY = [[-60, -60, 60, 60, -.02, 60]]; WET = [[-60, -60, 60, 60, -.26, 60]]; GLOW = {'glow': [1.0, .62, .28, 3.0, 1.0]}
def ball(layer, mat, at, r, col, n=9, m=6, squash=(1, 1, 1), k=.05, lump=0.0):
    c = tone(col, k); q = lambda i, j: tuple(at[a] + r * squash[a] * v * (1 + lump * noise.noise(Vector((at[0] * 3 + i * 1.7, at[1] * 3 + j * 1.3, at[2])))) for a, v in enumerate((math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n), math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n), math.cos(math.pi * j / m))))
    for i in range(n):
        for j in range(m): face(layer, mat, [q(i, j), q(i + 1, j), q(i + 1, j + 1), q(i, j + 1)], c)
def crystal(at, s, col=SALT):
    """one cube of salt, sitting askew"""
    a, b, c = (R.uniform(-.7, .7) for _ in range(3)); M = [Vector((1, a * .5, b * .5)).normalized()]; M.append(M[0].cross(Vector((c, .3, 1))).normalized()); M.append(M[0].cross(M[1])); t = tone(col, .14); P = [Vector(at) + M[0] * s * i + M[1] * s * j + M[2] * s * k for k in (-.5, .5) for j in (-.5, .5) for i in (-.5, .5)]
    for f in ((0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)): face('a', 'plain', [P[i] for i in f], tuple(min(.8, v * (1.0 + .10 * (f[0] == 4))) for v in t))
def crusted(pts, r, n, s=(.016, .042), col=SALT, lump=.16):
    """a limb or a trunk, lumpy like cloth that has dried stiff, and the salt that has grown on it"""
    V = [Vector(p) for p in pts]; rr = list(r) if isinstance(r, (list, tuple)) else [r] * len(V); body = tuple(v * .84 for v in col); C, D = [], []
    for i, (p, q) in enumerate(zip(V, V[1:])):
        m = max(2, int((q - p).length / .045))
        for k in range(m + (i == len(V) - 2)): t = k / m; C.append(p.lerp(q, t)); D.append(rr[i] * (1 - t) + rr[i + 1] * t)
    for _ in range(2): C = [C[0]] + [(C[i - 1] + C[i] * 2 + C[i + 1]) / 4 for i in range(1, len(C) - 1)] + [C[-1]]
    e0, e1 = D[0], D[-1]; d0, d1 = (C[0] - C[1]).normalized(), (C[-1] - C[-2]).normalized(); C = [C[0] + d0 * e0 * .8, C[0] + d0 * e0 * .5] + C + [C[-1] + d1 * e1 * .5, C[-1] + d1 * e1 * .8]; D = [e0 * .15, e0 * .8] + D + [e1 * .8, e1 * .15]; m = 18; rings, u = [], None
    for i, (p, q) in enumerate(zip(C, D)):
        d = (C[min(len(C) - 1, i + 1)] - C[max(0, i - 1)]).normalized(); u = (d.orthogonal() if u is None else u - d * u.dot(d)).normalized(); w = d.cross(u); R_ = []
        for j in range(m): g = u * math.cos(6.283 * j / m) + w * math.sin(6.283 * j / m); f = 1 + lump * (noise.noise((p + g * q) * 7) + .6 * noise.noise((p + g * q) * 17)); R_.append(p + g * q * f)
        rings.append(R_)
    for A, B_ in zip(rings, rings[1:]):
        for j in range(m): face('a', 'plain', [A[j], A[(j + 1) % m], B_[(j + 1) % m], B_[j]], tone(body, .05))
    for A in (rings[0], rings[-1]): face('a', 'plain', A, body)
    for _ in range(int(n * 9)): i = R.randrange(1, len(rings) - 1); j = R.randrange(m); p = Vector(rings[i][j]).lerp(Vector(rings[i][(j + 1) % m]), R.random()); crystal(p, R.uniform(.007, .019), tuple(v * 1.05 for v in col))
    for _ in range(int(n * .45)): i = R.randrange(2, len(rings) - 2); j = R.randrange(m); crystal(rings[i][j], R.uniform(*s) * (1.6 if R.random() < .1 else 1), col)
def foot_salt(r, n, hi=.10):
    for _ in range(int(n * 3)): a, q = R.uniform(0, 6.283), math.sqrt(R.random()); crystal((r * q * math.cos(a), r * q * math.sin(a), R.uniform(0, hi) * (1.2 - q)), R.uniform(.02, .07 if R.random() < .85 else .13) * (1.25 - .6 * q))
def heap(k):
    """salt that grows where the brine drips"""
    def f():
        n, r, h = ((60, .36, .5), (120, .70, 1.3), (170, .80, .45))[k]
        for _ in range(n * 5):
            a, q = R.uniform(0, 6.283), math.sqrt(R.random()); top = h * (1 - q) ** 1.4; crystal((r * q * math.cos(a), r * q * math.sin(a), R.uniform(max(0, top - .22), top + .03)), R.uniform(.05, .11 if R.random() < .8 else .20) * (1.1 - .5 * q))
        for _ in range((0, 4, 2)[k]): a = R.uniform(0, 6.283); x, z = .3 * r * math.cos(a), .3 * r * math.sin(a); crusted([(x, z, 0), (x * 1.1, z * 1.1, h * R.uniform(.7, 1.25))], [.15, .035], 26)
    return f
for k, c in enumerate('abc'): many('dr_salt_' + c, heap(k), clips=DRY)
def crust():
    """along the foot of a wall: a hem of crystals, and teeth of salt that hang from a seam"""
    for _ in range(210): x = R.uniform(.02, 2.98); q = R.random() ** 2; crystal((x, .04 + .42 * q, .05 + (.34 - .3 * q) * R.random()), R.uniform(.05, .15))
    for _ in range(26): x = R.uniform(.05, 2.95); l = R.uniform(.12, .55); pipe('a', 'plain', [(x, .06, 1.55), (x + .01, .07, 1.55 - l)], [.045, .008], tone(SALT, .1), 6)
    for _ in range(120): crystal((R.uniform(.02, 2.98), R.uniform(.03, .10), 1.55 + R.uniform(-.07, .09)), R.uniform(.04, .10))
many('dr_crust', crust, XY, clips=DRY)

# ---------------------------------------------------------------- Hradek: the cold cellars
def tun():
    """a lager tun on its cradle: staves, hoops, a door one can crawl through, a number burnt into the head"""
    L, r, h = 2.7, 1.16, 1.36; n = 30; rad = lambda t: r * (1 - .10 * (2 * t - 1) ** 2)
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + .94) / n; c = tone(OAK, .30)
        for k in range(6):
            t, u = k / 6, (k + 1) / 6; P = lambda t, a: (rad(t) * math.cos(a), -L / 2 + L * t, h + rad(t) * math.sin(a)); face('a', 'wood', [P(t, a0), P(t, a1), P(u, a1), P(u, a0)], tuple(v * 2.6 for v in c), [(i * .3, t * 1.3), (i * .3 + .1, t * 1.3), (i * .3 + .1, u * 1.3), (i * .3, u * 1.3)])
    for t in (.04, .16, .34, .66, .84, .96): torus('a', 'steel', (0, -L / 2 + L * t, h), rad(t) + .012, .026, IRON, 1, 34, 6)
    for i in range(9): x = -1.0 + .25 * i; q = math.sqrt(max(.01, (rad(1) - .05) ** 2 - x * x)); beam('a', 'wood', (x, L / 2 - .06, h - q), (x, L / 2 - .06, h + q), .24, .05, (.60, .40, .22), up=(0, 1, 0))
    for y in (-.45, .45): beam('a', 'wood', (-.92, L / 2 - .02, h + y), (.92, L / 2 - .02, h + y), .13, .05, (.42, .28, .15), up=(0, 1, 0))
    box('a', 'wood', -.20, L / 2 - .03, h - 1.0, .20, L / 2 + .03, h - .58, (.34, .22, .12)); beam('a', 'steel', (-.26, L / 2 + .05, h - .78), (.26, L / 2 + .05, h - .78), .05, .03, IRON, up=(0, 1, 0)); pipe('a', 'steel', [(0, L / 2, h - .88), (0, L / 2 + .16, h - .90), (0, L / 2 + .16, h - 1.0)], .025, BRASS, 7)
    for z in (-.85, .85): beam('a', 'wood', (-1.1, z, .14), (1.1, z, .14), .22, .28, (.30, .21, .12)); [beam('a', 'wood', (s * .98, z, .26), (s * .72, z, .62), .2, .2, (.30, .21, .12)) for s in (-1, 1)]
    for _ in range(26): a = R.uniform(-.4, 3.5); ball('a', 'plain', (1.06 * math.cos(a) * 1.02, R.uniform(-1.2, 1.2), h + 1.10 * math.sin(a)), R.uniform(.03, .09), R.choice((MOLD, (.30, .30, .26))), 6, 4, (1, 1, .5))
many('dr_tun', tun, XY, clips=DRY, samples=24)
def feast():
    """the table of a wedding in the spring of 2073; nobody has cleared it"""
    for i in range(4): beam('a', 'wood', (-2.9, -.36 + .24 * i, .74), (2.9, -.36 + .24 * i, .74), .23, .05, (.50, .36, .22))
    for x in (-2.3, 0, 2.3): beam('a', 'wood', (x, -.40, 0), (x, .22, .72), .09, .09, OAK); beam('a', 'wood', (x, .40, 0), (x, -.22, .72), .09, .09, OAK)
    C = (.36, .335, .27); N = 132; X = [-3.02 + 6.04 * i / N for i in range(N + 1)]; wob = lambda a, b=0.0: noise.noise(Vector((a * 1.1, b, 4.2)))
    top = [[(x, z, .772 + .004 * noise.noise(Vector((x * 2.2, z * 2.2, 1)))) for x in X] for z in (-.49, -.25, 0, .25, .49)]
    def drop(x): return .34 + .07 * wob(x) + .030 * wob(x * 5, 3) + .17 * math.exp(-((x + .35) / .42) ** 2) + .09 * math.exp(-((x - 2.1) / .30) ** 2)      # how far it hangs down; somebody has pulled at it twice
    def fold(x, t): return .50 + (.006 + .050 * t) * math.sin(x * 15 + 2.4 * wob(x * 1.3, 7)) + .020 * t * math.sin(x * 41 + 1.3) + .012
    hang = [[(x, fold(x, t), .770 - .012 * min(1, t * 9) - drop(x) * t) for x in X] for t in (0, .06, .2, .4, .6, .8, 1)]
    def stain(x, z): v = noise.noise(Vector((x * 1.4, z * 2.3, 9.1))); return .74 if v > .33 else .88 if v > .20 else 1.0
    for a, b in list(zip(top, top[1:])) + list(zip(hang, hang[1:])):
        for i in range(N): mx, mz = (a[i][0] + b[i + 1][0]) / 2, a[i][1] + 1.3 * (.77 - a[i][2]); k = stain(mx, mz) * (1 + .05 * noise.noise(Vector((mx * 7, mz * 7, 2)))); face('a', 'plain', [a[i], a[i + 1], b[i + 1], b[i]], tuple(v * k * w for v, w in zip(C, (1, .97 if k < .9 else 1, .88 if k < .9 else 1))))
    for s in (-1, 1):                            # the short ends
        E = [[(s * (3.02 + .018 + (.004 + .03 * t) * math.sin(z * 21)), z, .768 - .012 * min(1, t * 9) - (.27 + .05 * wob(z * 3, s)) * t) for z in [-.49 + 1.0 * j / 24 for j in range(25)]] for t in (0, .06, .3, .6, 1)]
        for a, b in zip(E, E[1:]):
            for j in range(24): face('a', 'plain', [a[j], a[j + 1], b[j + 1], b[j]], tone(C, .03))
    for i in range(26):
        x, z = R.uniform(-2.7, 2.7), R.choice((-.30, .30)) + R.uniform(-.08, .08); q = R.random()
        if q < .45: pipe('a', 'steel' if q < .2 else 'plain', [(x, z, .77), (x, z, .93)], .05, (.20, .20, .19) if q < .2 else (.30, .25, .17), 9); q < .2 and torus('a', 'steel', (x + .07, z, .85), .035, .010, (.2, .2, .19), 1, 8, 5)
        elif q < .75: pipe('a', 'plain', [(x, z, .775), (x, z, .786 + .0008 * i)], .11, (.42, .40, .35), 12)      # (two at one height would be black)
        else: [pipe('a', 'plain', [(x, z, .77), (x + .02, z, .95), (x + .02, z, 1.05)], [.045, .04, .016], (.03, .07, .03), 9)]
    for x in (-1.7, 0, 1.7): pipe('a', 'plain', [(x, 0, .77), (x, 0, .83)], .07, BRASS, 9); pipe('a', 'plain', [(x, 0, .83), (x, 0, 1.0)], .026, WAX, 7); ball('a', 'glow', (x, 0, 1.03), .020, WAX, 6, 4, (1, 1, 1.8))
    for i in range(70): x = R.uniform(-2.8, 2.8); ball('a', 'plain', (x, .08 * math.sin(x * 4), .79), R.uniform(.02, .05), R.choice(((.10, .075, .035), (.14, .10, .05), (.16, .05, .04))), 5, 3)      # a garland of fir and paper roses
many('dr_feast', feast, XY, glow=True, clips=DRY, samples=24)
def bench():
    beam('a', 'wood', (-1.4, 0, .44), (1.4, 0, .44), .30, .05, (.46, .33, .2)); [beam('a', 'wood', (x, 0, 0), (x, 0, .42), .26, .06, OAK, up=(1, 0, 0)) for x in (-1.1, 1.1)]
many('dr_bench', bench, XY, clips=DRY)

def brickup(broken):
    """an arched cellar door that was walled up in one afternoon: good stone round it, bad brick in it. Broken: one can climb through"""
    def f():
        ST = (.30, .27, .22); H, W_ = 1.75, .92
        for s in (-1, 1):
            for k in range(5): box('a', 'plain', s * (W_ + .02), -.26, k * .36, s * (W_ + .30 + .10 * (k % 2)), .26, k * .36 + .34, ST, .16)
        for k in range(9):
            a, b = math.pi * k / 9 + .015, math.pi * (k + 1) / 9 - .015; P = lambda r, t, z: (r * math.cos(t), z, H + .05 + r * .62 * math.sin(t)); c = tone(ST, .16); r1 = 1.30 + .10 * (k == 4)
            face('a', 'plain', [P(W_, a, .27), P(W_, b, .27), P(r1, b, .27), P(r1, a, .27)], c); face('a', 'plain', [P(r1, a, .27), P(r1, b, .27), P(r1, b, -.26), P(r1, a, -.26)], tuple(v * 1.1 for v in c)); face('a', 'plain', [P(W_, a, .27), P(W_, b, .27), P(W_, b, -.26), P(W_, a, -.26)], tuple(v * .8 for v in c))
        for r_ in range(23):
            h = r_ * .105; off = .125 * (r_ % 2)
            for k in range(-5, 5):
                x0, x1 = k * .25 + off + R.uniform(-.008, .008), k * .25 + off + .236; x0, x1 = max(-W_, x0), min(W_, x1); m = (x0 + x1) / 2
                if x1 - x0 < .04 or h + .08 > H + .05 + .62 * math.sqrt(max(0, W_ ** 2 - m * m)): continue
                if broken and ((m / .74) ** 2 + ((h - .75) / 1.02) ** 2) < 1 + .22 * noise.noise(Vector((m * 5, h * 5, 1))): continue
                z = .12 + R.uniform(-.016, .022); box('a', 'plain', x0, -.10, h, x1, z, h + .092, R.choice(((.235, .105, .070), (.20, .088, .060), (.26, .135, .085), (.17, .085, .065))), .18)
                if R.random() < .5: box('a', 'plain', x0, .10, h + .086, x1, z + .018, h + .108, (.33, .31, .27), .12)                 # the mortar has come out between them, nobody scraped it off
        if not broken: [beam('a', 'plain', (-.16 + .08 * i, .155, 1.30), (-.16 + .08 * i, .155, 1.48), .018, .01, (.62, .60, .55), up=(0, 1, 0)) for i in range(5)]; beam('a', 'plain', (-.20, .158, 1.31), (.20, .158, 1.47), .018, .01, (.62, .60, .55), up=(0, 1, 0))
        else:
            for _ in range(44): a, q = R.uniform(0, 6.283), R.random() ** .6; crystal((.95 * q * math.cos(a), .10 + .62 * q * math.sin(a), .03 + .05 * (1 - q)), R.uniform(.05, .12), R.choice(((.235, .105, .070), (.20, .088, .060), (.33, .31, .27))))
    return f
many('dr_brickup', brickup(False), XY, clips=DRY); many('dr_brickup_open', brickup(True), XY, clips=DRY)
def casks():
    """small casks on a stillage, two rows and one that somebody is working on"""
    def cask(x, h, r=.34, L=.82):
        n = 20; rad = lambda t: r * (1 - .18 * (2 * t - 1) ** 2); base = R.choice(((.50, .34, .19), (.42, .28, .16), (.56, .40, .24)))
        for i in range(n):
            a0, a1 = 6.283 * i / n, 6.283 * (i + .93) / n; c = tone(base, .2)
            for k in range(5): t, u = k / 5, (k + 1) / 5; P = lambda t, a: (x + rad(t) * math.cos(a), -L / 2 + L * t, h + rad(t) * math.sin(a)); face('a', 'wood', [P(t, a0), P(t, a1), P(u, a1), P(u, a0)], c, [(i * .3, t), (i * .3 + .1, t), (i * .3 + .1, u), (i * .3, u)])
        for t in (.05, .27, .73, .95): torus('a', 'steel', (x, -L / 2 + L * t, h), rad(t) + .008, .014, IRON, 1, 22, 5)
        pipe('a', 'wood', [(x, L / 2 - .05, h), (x, L / 2 - .03, h)], rad(1) - .03, tuple(v * .9 for v in base), 18); pipe('a', 'plain', [(x, L / 2 - .03, h - .15), (x, L / 2 + .03, h - .15)], .035, (.6, .48, .3), 7)
    for z in (-.26, .26): beam('a', 'wood', (-1.45, z, .16), (1.45, z, .16), .14, .12, (.30, .21, .12)); [beam('a', 'wood', (x, z, 0), (x, z, .12), .12, .12, OAK, up=(1, 0, 0)) for x in (-1.3, 0, 1.3)]
    for x in (-1.06, -.35, .36, 1.07): cask(x, .56)
    for x in (-.70, .0, .71): cask(x + R.uniform(-.02, .02), 1.17)
    if R.random() < 2: cask(.35, 1.78)
many('dr_casks', casks, XY, clips=DRY)
def ice():
    """blocks of winter, cut out of the castle pond in January, under straw"""
    for l, (n, k) in enumerate(((3, 3), (3, 2), (2, 1))):
        for i in range(n):
            for j in range(k):
                if R.random() < .1: continue
                x, z = -.88 + .60 * i + R.uniform(-.03, .03) + .12 * l, -.86 + .60 * j + R.uniform(-.03, .03) + .1 * l; c = R.choice(((.38, .47, .52), (.44, .52, .56), (.33, .43, .50))); box('a', 'glass' if R.random() < .35 else 'plain', x, z, l * .38, x + .56, z + .56, l * .38 + .36, c, .06); [face('a', 'plain', [(x + a, z + .562, l * .38 + .03), (x + a + .05, z + .562, l * .38 + .03), (x + a + .03, z + .562, l * .38 + .30), (x + a, z + .562, l * .38 + .30)], (.62, .68, .70)) for a in (.1, .34)]
    for _ in range(420): x, z = R.uniform(-1, 1), R.uniform(-1, 1); l = 0 if max(abs(x), abs(z)) > .9 else R.choice((0, .38, .76)); a = R.uniform(0, 3.14); d = R.uniform(.08, .2); beam('a', 'plain', (x, z, l + .01), (x + d * math.cos(a), z + d * math.sin(a), l + .02 + R.uniform(0, .03)), .012, .006, R.choice(((.50, .42, .22), (.40, .33, .17))), end=False)
many('dr_ice', ice, clips=DRY)
def cake():
    """five storeys on a round table; the sugar has gone grey, and nobody has cut it"""
    pipe('a', 'wood', [(0, 0, .70), (0, 0, .75)], .46, (.34, .24, .15), 26); pipe('a', 'wood', [(0, 0, 0), (0, 0, .70)], .06, OAK, 8); [beam('a', 'wood', (0, 0, .16), (.34 * math.cos(a), .34 * math.sin(a), .03), .06, .05, OAK) for a in (.5, 2.6, 4.7)]; pipe('a', 'plain', [(0, 0, .752), (0, 0, .76)], .47, (.40, .375, .31), 26)
    n = 22; prof = [(.47, .755), (.485, .62), (.47, .50)]
    for i in range(n):
        a, b = 6.283 * i / n, 6.283 * (i + 1) / n; w = lambda t, k: 1 + .05 * math.sin(t * 9) * k
        for k, ((r0, y0), (r1, y1)) in enumerate(zip(prof, prof[1:])): face('a', 'plain', [(r0 * w(a, k) * math.cos(a), r0 * w(a, k) * math.sin(a), y0), (r0 * w(b, k) * math.cos(b), r0 * w(b, k) * math.sin(b), y0), (r1 * w(b, k + 1) * math.cos(b), r1 * w(b, k + 1) * math.sin(b), y1), (r1 * w(a, k + 1) * math.cos(a), r1 * w(a, k + 1) * math.sin(a), y1)], tone((.40, .375, .31), .12))
    h = .76
    for i, r in enumerate((.33, .265, .205, .15, .10)):
        pipe('a', 'plain', [(0, 0, h), (0, 0, h + .145)], r, (.60, .575, .50), 24, .03); torus('a', 'plain', (0, 0, h + .012), r + .008, .016, (.66, .62, .53), 2, 26, 6); torus('a', 'plain', (0, 0, h + .145), r - .004, .012, (.66, .62, .53), 2, 26, 6)
        for k in range(8 - i): a = 6.283 * k / (8 - i) + i * .4; ball('a', 'plain', (r * math.cos(a), r * math.sin(a), h + .075), .022, R.choice(((.42, .17, .15), (.38, .22, .18), (.20, .22, .12))), 6, 4)
        h += .150
    for x, c in ((-.035, (.62, .60, .56)), (.035, (.06, .06, .065))): pipe('a', 'plain', [(x, 0, h), (x, 0, h + .09)], .020, c, 8); ball('a', 'plain', (x, 0, h + .105), .020, (.50, .36, .27), 7, 5)
    beam('a', 'steel', (.34, .28, .775), (.10, .41, .775), .035, .008, (.62, .62, .60)); beam('a', 'plain', (.10, .41, .78), (.00, .46, .78), .035, .022, (.55, .50, .42)); ball('a', 'plain', (.11, .405, .79), .03, (.55, .52, .47), 6, 4)
many('dr_cake', cake, clips=DRY)
# ---------------------------------------------------------------- Dijkfort Zeven: the wet casemates
def treadwheel():
    """four men walk in it, or six; it lifts the water of the whole fort"""
    r, w, h = 1.55, 1.9, 1.62
    for s in (-1, 1):
        z = s * w / 2
        for q in (r, r - .22): [beam('a', 'wood', (q * math.cos(a), z, h + q * math.sin(a)), (q * math.cos(a + .2618), z, h + q * math.sin(a + .2618)), .16, .07, (.44, .32, .2), up=(0, 1, 0)) for a in (i * .2618 for i in range(24))]
        for i in range(4): a = i * math.pi / 4 + .2; beam('a', 'wood', (-r * math.cos(a), z, h - r * math.sin(a)), (r * math.cos(a), z, h + r * math.sin(a)), .12, .08, OAK, up=(0, 1, 0))
        for x in (-1, 1): beam('a', 'wood', (x * 1.15, z + s * .24, 0), (x * .12, z + s * .24, h + .04), .18, .16, (.34, .25, .16), up=(0, 1, 0))
        beam('a', 'wood', (-1.35, z + s * .24, .10), (1.35, z + s * .24, .10), .2, .2, (.34, .25, .16))
    for i in range(30): a = i * .2094; beam('a', 'wood', ((r - .05) * math.cos(a), -w / 2, h + (r - .05) * math.sin(a)), ((r - .05) * math.cos(a), w / 2, h + (r - .05) * math.sin(a)), .24, .035, (.62, .5, .36), up=(math.cos(a), 0, math.sin(a)))
    pipe('a', 'steel', [(0, -w / 2 - .5, h), (0, w / 2 + .75, h)], .075, IRON, 10); torus('a', 'steel', (0, w / 2 + .62, h), .42, .05, IRON, 1, 22, 7); [beam('a', 'steel', (.4 * math.cos(a), w / 2 + .62, h + .4 * math.sin(a)), (-.4 * math.cos(a), w / 2 + .62, h - .4 * math.sin(a)), .05, .04, IRON, up=(0, 1, 0)) for a in (0, 1.05, 2.1)]
    beam('a', 'wood', (-1.4, w / 2 - .25, 1.05), (1.4, w / 2 - .25, 1.05), .07, .07, (.55, .42, .28)); [pipe('a', 'steel', [(x, w / 2 - .25, 1.02), (x + .05, w / 2 - .2, .80), (x, w / 2 - .22, .62)], .012, IRON, 5) for x in (-.9, -.3, .3, .9)]      # the rail they hold on to, and the chains
many('dr_wheel', treadwheel, XY, clips=DRY, samples=24)
def pump():
    """a beam pump: two cylinders, a rocking beam, a sump under it; its wheel has not turned by steam since 2073"""
    box('a', 'plain', -1.3, -.55, 0, 1.3, .55, .22, (.19, .175, .155))
    for x in (-.7, .7): pipe('a', 'steel', [(x, 0, .2), (x, 0, 1.25)], .26, (.09, .13, .11), 18); [torus('a', 'steel', (x, 0, q), .27, .035, (.07, .10, .09), 2, 20, 6) for q in (.25, .72, 1.22)]; pipe('a', 'steel', [(x, 0, 1.2), (x, 0, 1.78 + .12 * (x > 0))], .035, (.35, .34, .32), 7)
    for s in (-1, 1): beam('a', 'steel', (-.28, s * .30, .2), (0, s * .30, 1.92), .10, .08, (.10, .14, .12)); beam('a', 'steel', (.28, s * .30, .2), (0, s * .30, 1.92), .10, .08, (.10, .14, .12))
    beam('a', 'steel', (-.98, 0, 1.76), (.98, 0, 2.0), .16, .26, (.10, .14, .12)); pipe('a', 'steel', [(0, -.4, 1.9), (0, .4, 1.9)], .06, IRON, 8); pipe('a', 'steel', [(1.0, 0, .5), (1.45, 0, .5), (1.5, .0, .45), (1.5, 0, -.2)], .11, (.12, .11, .10), 10)
many('dr_pump', pump, XY, clips=DRY)
def main():
    """four metres of iron main on its saddles, sweating"""
    pipe('a', 'steel', [(0, 0, .52), (4, 0, .52)], .27, (.085, .080, .072), 18, cap=False); [pipe('a', 'steel', [(x, 0, .52), (x + .09, 0, .52)], .35, (.07, .066, .06), 18) for x in (.02, 1.98, 3.90)]; [pipe('a', 'steel', [(x, .33 * math.cos(a), .52 + .33 * math.sin(a)), (x + .17, .33 * math.cos(a), .52 + .33 * math.sin(a))], .022, OXIDE, 6) for x in (1.94,) for a in (i * .785 for i in range(8))]
    for x in (.9, 3.1): box('a', 'plain', x - .14, -.30, 0, x + .14, .30, .30, (.20, .18, .16))
many('dr_main', main, XY, clips=DRY)

# ---------------------------------------------------------------- Dreistrom: the three drains
def flush():
    """the flush gate: what it holds back is a river"""
    for x in (-2.35, 2.35): box('a', 'plain', x - .25, -.28, -.3, x + .25, .28, 3.1, (.17, .155, .135)); beam('a', 'steel', (x * .93, .30, -.2), (x * .93, .30, 3.0), .16, .10, IRON, up=(0, 1, 0))
    for i in range(5): box('a', 'steel', -2.1, .02, -.3 + .46 * i, 2.1, .14, .14 + .46 * i, (.10, .085, .070)); [pipe('a', 'steel', [(x, .14, -.24 + .46 * i), (x, .17, -.24 + .46 * i)], .028, OXIDE, 6) for x in (-1.95 + .39 * k for k in range(11))]
    for x in (-1.4, 0, 1.4): beam('a', 'steel', (x, .20, -.3), (x, .20, 2.05), .14, .10, (.085, .075, .065), up=(0, 1, 0))
    beam('a', 'steel', (-2.6, 0, 3.05), (2.6, 0, 3.05), .30, .26, (.09, .08, .07)); [pipe('a', 'steel', [(x, .12, 2.0), (x, .12, 2.95)], .03, IRON, 6) for x in (-1.1, 1.1)]; torus('a', 'steel', (0, .36, 2.95), .44, .045, (.24, .05, .03), 1, 24, 7); [beam('a', 'steel', (.42 * math.cos(a), .36, 2.95 + .42 * math.sin(a)), (-.42 * math.cos(a), .36, 2.95 - .42 * math.sin(a)), .045, .04, (.24, .05, .03), up=(0, 1, 0)) for a in (0, 1.05, 2.1)]
    for _ in range(40): x = R.uniform(-2, 2); l = R.uniform(.1, .7); pipe('a', 'plain', [(x, .17, .5 + R.random()), (x, .18, .5 - l)], .012, (.05, .07, .03), 4)
many('dr_flush', flush, XY, clips=WET)
def column():
    """holds up the vault where the drains meet; the brick is green up to where the water has stood"""
    for r_ in range(30):
        h = -.3 + r_ * .115; rr = .80 + (.16 if r_ < 4 else 0) + (.06 * (r_ - 25) if r_ > 25 else 0); wet_ = .65 * max(0, min(1, (1.5 - h) / .5)); half = r_ % 2 * .5
        for k in range(20):
            a, b = 6.283 * (k + half) / 20, 6.283 * (k + half + .92) / 20
            if R.random() < .015: continue
            c = tuple(x * (1 - wet_) + y * wet_ for x, y in zip(tone((.20, .095, .065), .34), (.040, .050, .024))); P = lambda t, y: (rr * math.cos(t), rr * math.sin(t), y); face('a', 'plain', [P(a, h), P(b, h), P(b, h + .098), P(a, h + .098)], c); face('a', 'plain', [P(a, h + .098), P(b, h + .098), (.7 * rr * math.cos(b), .7 * rr * math.sin(b), h + .098), (.7 * rr * math.cos(a), .7 * rr * math.sin(a), h + .098)], tuple(v * .8 for v in c))
    pipe('a', 'plain', [(0, 0, -.3), (0, 0, 3.15)], .77, (.10, .09, .075), 20)
many('dr_column', column, clips=WET, samples=24)
def punt():
    """flat as a tray, tarred, with a lantern on a hook and a sieve: the boat of people who live on what others lose"""
    L = [(-1.95, .30), (-1.5, .50), (1.3, .52), (1.95, .34)]
    for (x0, w0), (x1, w1) in zip(L, L[1:]):
        h0, h1 = (.06 if abs(x0) > 1.9 else -.12), (.06 if abs(x1) > 1.9 else -.12); face('a', 'wood', [(x0, -w0, h0), (x1, -w1, h1), (x1, w1, h1), (x0, w0, h0)], (.26, .22, .17))
        for s in (-1, 1): beam('a', 'wood', (x0, s * w0, h0 + .13), (x1, s * w1, h1 + .13), .30, .04, (.13, .105, .08), up=(0, s, 0)); beam('a', 'wood', (x0, s * w0, h0 + .29), (x1, s * w1, h1 + .29), .07, .05, (.34, .27, .19))
    for x in (-1.95, 1.95): w = .30 if x < 0 else .34; beam('a', 'wood', (x, -w, .2), (x, w, .2), .24, .05, (.2, .16, .12), up=(1, 0, 0))
    for x in (-.9, .75): beam('a', 'wood', (x, -.5, .14), (x, .5, .14), .22, .04, (.42, .34, .24))
    pipe('a', 'wood', [(-1.9, .2, .22), (1.7, -.1, .26)], .022, (.5, .4, .28), 6); torus('a', 'plain', (.15, .1, .0), .26, .03, (.30, .24, .15), 2, 18, 6); pipe('a', 'steel', [(1.75, 0, .2), (1.78, 0, .95), (1.55, 0, 1.02)], .014, IRON, 5); box('a', 'steel', 1.49, -.06, .74, 1.61, .06, .96, IRON); box('a', 'glow', 1.485, -.045, .77, 1.615, .045, .91, WAX)
    for _ in range(18): crystal((R.uniform(-.7, -.1), R.uniform(-.3, .3), R.uniform(-.06, .04)), R.uniform(.05, .13), R.choice((BRASS, IRON, (.10, .16, .12), BONES, OXIDE)))
many('dr_punt', punt, XY, glow=True, clips=WET)
def shrine():
    """what comes down the drains of a city in a hundred and twenty years, and that somebody thought should not lie in the dirt"""
    for i, h in enumerate((.42, .84, 1.26)): beam('a', 'wood', (-.95 + .1 * i, -.12, h), (.95 - .1 * i, -.12, h), .30, .04, (.38, .29, .19)); [beam('a', 'wood', (s * (.90 - .1 * i), -.14, h - .42), (s * (.90 - .1 * i), -.14, h), .05, .22, OAK, up=(1, 0, 0)) for s in (-1, 1)]
    for h in (.01, .44, .86, 1.28):
        for _ in range(17):
            x, z = R.uniform(-.82, .82), R.uniform(-.24, .02) + (.24 if h < .1 else 0); q = R.random()
            if q < .22: pipe('a', 'plain', [(x, z, h), (x, z, h + R.uniform(.05, .16))], .024, WAX, 7); R.random() < .6 and ball('a', 'glow', (x, z, h + .17), .016, WAX, 6, 4, (1, 1, 1.8))
            elif q < .40: ball('a', 'plain', (x, z, h + .10), .045, (.44, .33, .26), 9, 6); pipe('a', 'plain', [(x, z, h), (x, z, h + .08)], [.05, .025], R.choice((RED, NAVY, BONE, OCHRE)), 8)      # a doll
            elif q < .58: pipe('a', 'plain', [(x, z, h), (x, z, h + .13), (x, z, h + .19)], [.035, .03, .012], R.choice(((.03, .09, .05), (.10, .06, .02), (.12, .15, .15))), 8)
            elif q < .70: torus('a', 'steel', (x, z + .05, h + .05), .035, .007, BRASS, 1, 12, 5); torus('a', 'steel', (x + .085, z + .05, h + .05), .035, .007, BRASS, 1, 12, 5)      # spectacles
            elif q < .84: box('a', 'paint', x - .05, z - .04, h, x + .05, z + .04, h + R.uniform(.03, .14), R.choice((TEAL, OXIDE, BONE, NAVY)))
            else: torus('a', 'plain', (x, z, h + .035), .05, .014, R.choice((BRASS, (.3, .3, .29))), R.choice((0, 2)), 14, 5)
    for i in range(9): x = -.8 + .2 * i; pipe('a', 'plain', [(x, -.02, 1.24), (x + .01, .03, 1.02 - .05 * (i % 3))], .005, IRON, 4); beam('a', 'steel', (x, .03, 1.02 - .05 * (i % 3)), (x, .03, .93 - .05 * (i % 3)), .03, .008, BRASS)      # keys
many('dr_shrine', shrine, XY, glow=True, clips=DRY, samples=26)
def skulls():
    """three metres of wall made of those the city had no more room for"""
    for r_ in range(7):
        h = .12 + r_ * .215
        if r_ in (2, 5):
            for i in range(21): x = .08 + i * .142; ball('a', 'plain', (x, .16, h), .082, BONES, 10, 7, (.9, 1.05, 1.0), .14); [ball('a', 'plain', (x + s * .030, .235, h - .005), .020, (.03, .026, .02), 6, 4) for s in (-1, 1)]; ball('a', 'plain', (x, .242, h - .038), .010, (.03, .026, .02), 5, 3); box('a', 'plain', x - .038, .18, h - .092, x + .038, .232, h - .060, BONES)
        else:
            for k in range(3):
                for i in range(38): x = .04 + i * .078 + R.uniform(-.01, .01); ball('a', 'plain', (x, .19 + R.uniform(-.02, .02), h - .07 + .070 * k), .034, BONES, 6, 4, (1, 1.2, 1), .22)
    box('a', 'plain', 0, -.05, 0, 3, .13, 1.58, (.10, .085, .06)); beam('a', 'plain', (0, .10, 1.60), (3, .10, 1.60), .36, .07, (.22, .20, .17))
many('dr_skulls', skulls, XY, clips=DRY)

# ---------------------------------------------------------------- Kingsyard: under the engine sheds
def loco():
    """it came through the roof of the drain in the last winter of the railway and has stood on its nose ever since"""
    a = math.radians(24); ca, sa = math.cos(a), math.sin(a); P = lambda l, z, y: (l * ca + y * sa - 1.0, z, -l * sa + y * ca + 1.35)      # along the boiler, across, above its axis; the nose to +x, down
    D = (.050, .050, .052)
    pipe('a', 'steel', [P(-2.4, 0, 0), P(2.3, 0, 0)], .78, D, 26); pipe('a', 'steel', [P(2.3, 0, 0), P(3.15, 0, 0)], .86, D, 26); pipe('a', 'steel', [P(3.15, 0, 0), P(3.24, 0, 0)], .70, (.07, .068, .066), 24); torus('a', 'steel', P(3.2, 0, 0), .30, .03, BRASS, 0, 18, 6)
    for l in (-2.3, -1.2, -.1, 1.0, 2.1): pipe('a', 'steel', [P(l, 0, 0), P(l + .07, 0, 0)], .80, (.16, .09, .045), 26)
    pipe('a', 'steel', [P(2.75, 0, .8), P(2.75, 0, 1.5)], [.20, .24], D, 16); pipe('a', 'steel', [P(1.1, 0, .7), P(1.1, 0, 1.12)], [.30, .24], D, 16); pipe('a', 'steel', [P(-.6, 0, .7), P(-.6, 0, 1.05)], [.28, .22], (.34, .24, .08), 16)
    for s in (-1, 1):
        beam('a', 'steel', P(-3.2, s * .62, -.85), P(3.5, s * .62, -.85), .10, .30, (.10, .035, .025)); pipe('a', 'steel', [P(3.3, s * .62, -.85), P(3.75, s * .62, -.85)], .09, IRON, 9); pipe('a', 'steel', [P(3.75, s * .62, -.85), P(3.80, s * .62, -.85)], .22, IRON, 14)
        for l in (-1.9, -.5, .9):
            c = P(l, s * .80, -1.05); R_ = .62; Q = lambda t, q: (c[0] + q * math.cos(t), c[1], c[2] + q * math.sin(t)); [beam('a', 'steel', Q(t, R_), Q(t + .2618, R_), .10, .09, (.10, .035, .025), up=(0, 1, 0)) for t in (i * .2618 for i in range(24))]; [beam('a', 'steel', Q(t, .05), Q(t, R_), .05, .05, (.10, .035, .025), up=(0, 1, 0)) for t in (i * .6283 for i in range(10))]
        beam('a', 'steel', P(-1.9, s * .90, -1.15), P(.9, s * .90, -1.15), .09, .05, (.3, .29, .28), up=(0, 1, 0)); pipe('a', 'steel', [P(-2.2, s * .84, .30), P(3.0, s * .9, .30)], .018, BRASS, 6)
    beam('a', 'steel', P(3.55, -1.05, -.85), P(3.55, 1.05, -.85), .36, .12, (.20, .035, .025), up=(1, 0, 0)); [pipe('a', 'steel', [P(3.3, s * .5, .62), P(3.48, s * .5, .62)], .13, BRASS, 12) for s in (-1, 1)]
    box('a', 'plain', -4.4, -1.3, -.3, -3.2, 1.3, .5, (.14, .12, .10)); [crystal((R.uniform(-4.6, -1.6), R.uniform(-1.6, 1.6), R.uniform(0, .4)), R.uniform(.12, .4), R.choice(((.16, .085, .06), (.15, .14, .12), IRON))) for _ in range(90)]
many('dr_loco', loco, XY, clips=WET, samples=26)
def separator():
    """the oil separator: water goes out below, what swims on it stays"""
    box('a', 'steel', -1.4, -.9, .1, 1.4, .9, 1.15, (.11, .10, .085)); [beam('a', 'steel', (x, .93, .1), (x, .93, 1.15), .08, .05, (.08, .07, .06), up=(0, 1, 0)) for x in (-1.3, -.65, 0, .65, 1.3)]; [beam('a', 'steel', (1.43, z, .1), (1.43, z, 1.15), .08, .05, (.08, .07, .06), up=(1, 0, 0)) for z in (-.8, 0, .8)]
    face('a', 'glass', [(-1.3, -.8, 1.08), (1.3, -.8, 1.08), (1.3, .8, 1.08), (-1.3, .8, 1.08)], (.012, .011, .010)); [beam('a', 'steel', *e, .1, .1, (.09, .08, .07)) for e in (((-1.4, -.9, 1.17), (1.4, -.9, 1.17)), ((1.4, -.9, 1.17), (1.4, .9, 1.17)), ((1.4, .9, 1.17), (-1.4, .9, 1.17)), ((-1.4, .9, 1.17), (-1.4, -.9, 1.17)))]
    pipe('a', 'steel', [(.7, .95, .45), (.7, 1.25, .45), (.7, 1.3, -.2)], .13, (.12, .11, .1), 12); torus('a', 'steel', (-.7, 1.12, .75), .27, .03, (.28, .05, .03), 1, 20, 6); pipe('a', 'steel', [(-.7, .9, .75), (-.7, 1.14, .75)], .03, IRON, 6); [beam('a', 'steel', (-.7 + .25 * math.cos(t), 1.12, .75 + .25 * math.sin(t)), (-.7 - .25 * math.cos(t), 1.12, .75 - .25 * math.sin(t)), .03, .03, (.28, .05, .03), up=(0, 1, 0)) for t in (0, 1.57)]
many('dr_separator', separator, XY, clips=WET)
def bell(hung):
    """the flush bell: bronze, the size of a bucket"""
    def f():
        h = 1.55 if hung else .0; prof = [(.02, .40), (.10, .40), (.13, .36), (.15, .24), (.17, .14), (.20, .06), (.25, .02), (.265, .0)]
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            for i in range(22): a, b = 6.283 * i / 22, 6.283 * (i + 1) / 22; face('a', 'steel' if R.random() < .10 else 'plain', [(r0 * math.cos(a), r0 * math.sin(a), h + y0), (r0 * math.cos(b), r0 * math.sin(b), h + y0), (r1 * math.cos(b), r1 * math.sin(b), h + y1), (r1 * math.cos(a), r1 * math.sin(a), h + y1)], tone((.30, .23, .10), .06))
        torus('a', 'plain', (0, 0, h + .02), .262, .014, (.36, .28, .12), 2, 24, 6); torus('a', 'plain', (0, 0, h + .43), .045, .014, (.30, .23, .10), 1, 12, 6)
        if hung: box('a', 'plain', -.34, -.48, 0, .34, -.34, 2.5, (.20, .185, .16)); beam('a', 'steel', (0, -.36, 2.2), (0, .12, 2.2), .07, .10, IRON); beam('a', 'steel', (0, -.36, 1.7), (0, .0, 2.16), .05, .06, IRON); pipe('a', 'steel', [(0, 0, 2.2), (0, 0, 1.98)], .02, IRON, 6); rope((.16, .1, 1.9), (.20, .14, .75), 0); [pipe('a', 'steel', [(x, -.34, y), (x, -.31, y)], .03, IRON, 6) for x in (-.26, .26) for y in (1.5, 2.3)]
        else: [crystal((R.uniform(-.5, .5), R.uniform(-.5, .5), .0), R.uniform(.04, .14), (.16, .15, .13)) for _ in range(26)]
    return f
many('dr_bell', bell(True), XY, clips=DRY); many('dr_bell_low', bell(False), clips=DRY)
