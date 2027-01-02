"""The fallen motorway bridge of Kreuzweg as .blend files for tools/art_kit.py: a pier that still stands with its head, two broken ones, a length of the deck
that came down and lies with one end on the rubble, the same flat on the ground, a broken piece of column; and a rack with tallow dips hung up to harden.
Run: python -I tools/art_crossing.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. The bridge ran along z."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_talsperre.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the face.')], _p, 'exec'))
CON, PALE, RUSTY, TARMAC, PAINTW, WDD, WDL = (.27, .262, .235), (.36, .35, .32), (.20, .085, .035), (.072, .070, .066), (.48, .46, .38), (.50, .40, .30), (.66, .54, .40)
def rebar(x, z, h, d, n=5, r=.45, ln=.55):
    """bars that stick out of a break, each bent its own way"""
    for i in range(n):
        a = R.uniform(0, 6.28); q = r * math.sqrt(R.random()); p = (x + q * math.cos(a), z + q * math.sin(a), h); P = [p]; v = [d[0] + R.uniform(-.2, .2), d[1] + R.uniform(-.2, .2), d[2] + R.uniform(-.1, .15)]; l = ln * R.uniform(.5, 1.3)
        for k in range(4): P.append(tuple(P[-1][j] + v[j] * l / 4 for j in range(3))); v = [v[0] + R.uniform(-.35, .35), v[1] + R.uniform(-.35, .35), v[2] - R.uniform(0, .35)]
        pipe('a', 'steel', P, .016, RUSTY, 6)
def lump(x, z, h, r, col=CON, seed=None):
    """a piece of broken concrete: a box with its corners pulled about"""
    c = tone(col, .14); P = [(x + sx * r * R.uniform(.55, 1.1), z + sz * r * R.uniform(.55, 1.1), h + (r * R.uniform(.5, 1.15) if s else 0)) for s in (0, 1) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): face('a', 'dam', [P[i] for i in f], c)
def debris(n, x0, z0, x1, z1, r=.18):
    for _ in range(n): lump(R.uniform(x0, x1), R.uniform(z0, z1), 0, r * R.uniform(.4, 1.3), R.choice((CON, CON, PALE)))
def shaft(h0, h1, top=None, w=.50):
    """an eight sided column; top = list of heights for a broken end"""
    n = 16; A = [(w * max(-.82, min(.82, 1.12 * math.cos(2 * math.pi * (i + .5) / n))) / .82, w * max(-.82, min(.82, 1.12 * math.sin(2 * math.pi * (i + .5) / n))) / .82) for i in range(n)]; T = top or [h1] * n
    lv = [h0 + (min(T) - h0) * k / 4 for k in range(5)]
    for i in range(n):
        j = (i + 1) % n; c = tone(CON, .02)
        for k in range(4): face('a', 'dam', [(*A[i], lv[k]), (*A[j], lv[k]), (*A[j], lv[k + 1]), (*A[i], lv[k + 1])], c)
        face('a', 'dam', [(*A[i], lv[4]), (*A[j], lv[4]), (*A[j], T[j]), (*A[i], T[i])], c)
        m = (0, 0, min(T) - .10 if top else h1); face('a', 'dam', [(*A[i], T[i]), (*A[j], T[j]), (A[j][0] * .5, A[j][1] * .5, (T[j] + m[2]) / 2), (A[i][0] * .5, A[i][1] * .5, (T[i] + m[2]) / 2)], tone(PALE, .1)); face('a', 'dam', [(A[i][0] * .5, A[i][1] * .5, (T[i] + m[2]) / 2), (A[j][0] * .5, A[j][1] * .5, (T[j] + m[2]) / 2), m], tone(PALE, .12))
def foot(h=3.4): box('a', 'dam', -.74, -.74, 0, .74, .74, .16, CON); pipe('a', 'plain', [(.50, -.22, .16), (.50, -.22, h)], .045, (.10, .10, .095), 8)
def band(h, col=PAINTW):
    """the number of the pier, painted on by the road board"""
    for k in range(6): a = -.36 + .12 * k; face('a', 'plain', [(a, .507, h), (a + .06, .507, h), (a + .12, .507, h + .22), (a + .06, .507, h + .22)], tone((.30, .22, .04), .1))
def pier_a():
    """the one that stands: its head carries the stub of the two girders, torn off"""
    foot(); shaft(.16, 3.5); band(1.25)
    W, D = 1.9, .55; P = [(-.5, 3.3), (.5, 3.3), (W, 3.85), (W, 4.25), (-W, 4.25), (-W, 3.85)]                          # the head, a hammer
    for s in (-D, D): face('a', 'dam', [(x, s, h) for x, h in P], tone(CON, .02), [(0, 0)] * 6)
    for i in range(6): (x0, h0), (x1, h1) = P[i], P[(i + 1) % 6]; face('a', 'dam', [(x0, -D, h0), (x1, -D, h1), (x1, D, h1), (x0, D, h0)], tone(CON, .03))
    for x in (-1.15, 1.15):
        box('a', 'plain', x - .26, -.26, 4.25, x + .26, .26, 4.33, TAR)
        z0, z1 = (-.75, .35) if x < 0 else (-.35, .62); beam('a', 'dam', (x, z0, 4.66), (x, z1, 4.66), .50, .66, CON, k=.03); rebar(x, z0, 4.66, (0, -1, 0), 7, .24, .7); rebar(x, z1, 4.66, (0, 1, 0), 7, .24, .6)
    for i in range(7): x = -1.45 + .42 * i; z0, z1 = -.55 + R.uniform(-.2, .25), .35 + R.uniform(-.25, .22); beam('a', 'dam', (x, z0, 5.08), (x, z1, 5.08), .425, .20, CON, k=.05); beam('a', 'plain', (x, z0 + .08, 5.20), (x, z1 - .10, 5.20), .425, .05, TARMAC)
    rebar(0, .35, 5.06, (0, 1, 0), 9, .9, .5); debris(9, -.95, -.95, .95, .95, .13)
def pier_b(h, lean=0):
    def b(): foot(h - .55); T = [h + .42 * math.sin(i * .9 + lean) * (.6 + .4 * math.sin(i * 2.3)) + R.uniform(-.1, .1) for i in range(16)]; shaft(.16, h, T); rebar(0, 0, h - .1, (0, 0, 1), 11, .40, .85); band(1.25) if h > 1.6 else None; debris(12, -.95, -.95, .95, .95, .15)
    return b
def drum():
    """a length of column that lies on its side"""
    n = 14; w = .50; E = lambda q: R.uniform(-.22, .22) * q; ring = lambda x, e: [(x + e[i % n], w * 1.02 * math.cos(2 * math.pi * (i + .5) / n), .48 + w * math.sin(2 * math.pi * (i + .5) / n)) for i in range(n)]
    A = [ring(-1.35, [E(1) for _ in range(n)]), ring(-.5, [0] * n), ring(.4, [0] * n), ring(1.35, [E(1) for _ in range(n)])]
    for k in range(3): [face('a', 'dam', [A[k][i], A[k][(i + 1) % n], A[k + 1][(i + 1) % n], A[k + 1][i]], tone(CON, .02)) for i in range(n)]
    for r, x, d in ((A[0], -1.28, -1), (A[3], 1.28, 1)): [face('a', 'dam', [r[i], r[(i + 1) % n], (x, 0, .48)], tone(PALE, .12)) for i in range(n)]; [pipe('a', 'steel', [(x, .34 * math.cos(q), .48 + .34 * math.sin(q)), (x + d * .25, .36 * math.cos(q), .48 + .36 * math.sin(q)), (x + d * R.uniform(.3, .55), .36 * math.cos(q) + R.uniform(-.2, .2), .42 + .36 * math.sin(q) + R.uniform(-.25, .05))], .016, RUSTY, 6) for q in (0, .9, 1.8, 2.7, 3.6, 4.5, 5.4)]
    debris(10, -1.4, -.5, 1.4, .5, .14)
def deck(L, rise, W=2.9, n=12, rail=True, flat=False):
    """a length of the carriageway: strips of its slab, each torn off at its own length, two girders below, kerbs, the line in the middle, the barrier bent.
    The end at -z lies on the ground, the one at +z is up on the rubble."""
    def b():
        a = math.asin(rise / L); base = .30 if flat else .22
        def T(x, l, h): q = l + L / 2; return (x, -L / 2 + q * math.cos(a) - h * math.sin(a), base + q * math.sin(a) + h * math.cos(a))
        E0, E1 = [-L / 2 + R.uniform(0, .5) + .25 * math.sin(i * 1.3) for i in range(n)], [L / 2 - R.uniform(0, .55) - .4 * abs(math.sin(i * .8)) for i in range(n)]; w = 2 * W / n; up = (0, -math.sin(a), math.cos(a)); cut = [R.uniform(-1.2, 1.2) for _ in range(n)]
        for i in range(n):
            x = -W + w * (i + .5); e0, e1 = E0[i], E1[i]; c = tone(CON, .03); beam('a', 'dam', T(x, e0, 0), T(x, e1, 0), w - .003, .26, c, up, k=0)
            q = e0 + R.uniform(.02, .12); dk = tone(TARMAC, .05)                                                       # the asphalt: a crack wanders across, here and there a hole down to the slab
            for l0, l1 in ((q, cut[i] - .035), (cut[i] + .035, e1 - R.uniform(.03, .22))):
                if i in (0, n - 1): continue
                beam('a', 'plain', T(x, l0, .155), T(x, l1, .155), w - (.002 if i % 4 else .03), .05, dk, up, k=.03)
        for x in (-W + w * .55, W - w * .55): l0, l1 = max(E0[0], E0[-1]) + .1, min(E1[0], E1[-1]) - .05; beam('a', 'dam', T(x, l0, .22), T(x, l1, .22), w * 1.05, .20, PALE, up, k=.04)
        l = -L / 2 + .9
        while l < L / 2 - 1.2: beam('a', 'plain', T(-.02, l, .187), T(.0, l + .8, .187), .13, .008, PAINTW, up); l += 1.7
        if not flat:
            for x in (-1.5, 1.5): beam('a', 'dam', T(x, -L / 2 + 1.6, -.48), T(x, L / 2 - .35 - R.random() * .3, -.48), .42, .72, CON, up, k=.03); p = T(x, L / 2 - .5, -.5); rebar(x, p[1], p[2], (0, .9, .2), 9, .24, .8)
        for x in [-W + .3 + .55 * i for i in range(int(2 * W / .55))]: k = min(n - 1, int((x + W) / w)); p = T(x, E1[k], 0); rebar(x, p[1], p[2], (0, .9, .25), 2, .1, .6)
        if rail:
            for s in (-1, 1):
                x = s * (W - w * .55); P = []
                for i in range(6):
                    l = -L / 2 + .9 + (L - 1.9) * i / 5; bend = (0, .05, .12, .30, .14, 0)[i] * s * (1 if s > 0 else .5); p, q = T(x, l, .30), T(x + bend, l, .98 - abs(bend) * .9); pipe('a', 'steel', [p, q], .032, (.24, .24, .225), 6); P.append(q)
                for i in range(5):
                    if s < 0 and i == 1: continue                                                                # a length is gone: somebody needed the sheet for the wall
                    for o, t in ((-.085, .02), (.0, .0), (.085, .02)): beam('a', 'steel', (P[i][0] + s * (.03 + t), P[i][1], P[i][2] - .08 + o), (P[i + 1][0] + s * (.03 + t), P[i + 1][1], P[i + 1][2] - .08 + o), .018, .09, R.choice(((.27, .27, .25), (.24, .22, .19), RUSTY)), up=(0, 0, 1), k=.08)
        for _ in range(34): k = R.randrange(1, n - 1); l = R.uniform(E0[k] + .2, E1[k] - .3); p = T(-W + w * (k + R.random()), l, .18); lump(p[0], p[1], p[2], R.uniform(.03, .10), R.choice((CON, PALE, TARMAC)))
        for _ in range(26): k = R.choice((1, 1, n - 2, n - 2, n - 2, R.randrange(n))); l = R.uniform(-L / 2 + .4, L / 2 - .8); p = T(-W + w * (k + R.random()), l, .18); [pipe('a', 'plain', [p, (p[0] + R.uniform(-.10, .10), p[1] + R.uniform(-.10, .10), p[2] + R.uniform(.10, .26))], [.010, .002], R.choice(((.22, .20, .07), (.15, .17, .05), (.28, .24, .10))), 4) for _ in range(6)]
        if not flat:                                                                                             # what it came down on
            for _ in range(58): x, z = R.uniform(-W * .95, W * .95), R.uniform(.6, L / 2 + .25); lump(x, z, 0, R.uniform(.12, .46) * (1 if z < L / 2 - .5 else .6), R.choice((CON, CON, PALE)))
        debris(26, -W - .1, -L / 2, W + .1, L / 2, .13)
    return b
def dips():
    """two trestles, three poles, on them the dips by their wicks: rows of eight, the oldest row nearly as thick as a thumb; a tray below for the drops"""
    for x in (-.92, .92):
        for s in (-1, 1): beam('a', 'wood', (x, s * .36, 0), (x, s * .05, 1.62), .06, .045, WDD, up=(1, 0, 0))
        for h, q in ((.42, .29), (1.00, .19), (1.38, .13)): beam('a', 'wood', (x, -q, h), (x, q, h), .05, .035, WDL)
    for r, (z, h) in enumerate(((-.19, 1.03), (.19, 1.03), (0, 1.60))):
        pipe('a', 'wood', [(-1.06, z, h), (1.06, z, h)], .020, WDL, 7)
        for g in range(2):
            for i in range(8):
                x = -.82 + .86 * g + .098 * i; q = (.016, .022, .027)[r] * R.uniform(.93, 1.07); l = R.uniform(.27, .30); d = R.uniform(-.008, .008); w = tone(((.50, .44, .29), (.47, .40, .25), (.54, .49, .35))[r], .05)
                pipe('a', 'plain', [(x, z, h + .02), (x + d * .3, z, h - .09)], .004, (.42, .38, .30), 4); pipe('a', 'plain', [(x + d * .3, z, h - .085), (x + d * .4, z, h - .11), (x + d, z, h - .09 - l), (x + d, z, h - .11 - l)], [q * .3, q * .9, q, q * .55], w, 8)
    box('a', 'steel', -.84, -.27, .44, .84, .27, .47, (.20, .19, .17)); [box('a', 'steel', *e, (.24, .23, .20)) for e in ((-.84, -.27, .47, .84, -.25, .53), (-.84, .25, .47, .84, .27, .53))]
    for _ in range(26): x, z = R.uniform(-.78, .78), R.choice((-.19, .19, 0)) + R.uniform(-.03, .03); pipe('a', 'plain', [(x, z, .470), (x, z, .476)], R.uniform(.012, .03), (.48, .43, .30), 7)
piece('br_pier_a', pier_a); piece('br_pier_b', pier_b(2.5)); piece('br_pier_c', pier_b(1.0, 2)); piece('br_drum', drum, (False, True)); piece('br_deck_a', deck(6.0, 2.15)); piece('br_deck_b', deck(5.0, .35, n=12, flat=True)); piece('kz_dips', dips, (False, True))
