"""The Weltkauf, third part, as .blend files for tools/art_kit.py: what stands under it and above it. The cars that the Valets have looked after since 2073, the way down to them, the main switch, the director at his desk and the announcer on her camp bed.
Run: python -I tools/art_weltkauf_c.py <out dir> [name,name]     (as tools/art_weltkauf_b.py, whose head and dummies are used here)"""
import sys, os
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_weltkauf_b.py'); _b = open(_f).read(); _i = _b.index('def dummy(x, z, h'); _j = _b.index('\nPOSES', _i) if '\nPOSES' in _b else _b.index('\nfor k', _i)
exec(compile(_b[:_b.index('# ---------------------------------------------------------------- the deck below')].split('\npiece(')[0] if False else _b[:_j], _f, 'exec'))
GLASSC, TYRE, RED = (.10, .15, .155), (.020, .020, .022), (.34, .045, .03)
def loft(rows, col, mat='plain', n=28, e=.42, k=.03, close=True):
    """a skin over rounded rectangles standing one behind the other: rows of (z, half width, bottom, top)"""
    sg = lambda v: (v > 0) - (v < 0)
    def f(u, v):
        i = min(len(rows) - 2, int(v * (len(rows) - 1))); t = v * (len(rows) - 1) - i; z, w, a, b = (rows[i][j] * (1 - t) + rows[i + 1][j] * t for j in range(4)); c, s = math.cos(6.2832 * u), math.sin(6.2832 * u)
        return (w * sg(c) * abs(c) ** e, z, (a + b) / 2 + (b - a) / 2 * sg(s) * abs(s) ** e)
    grid('a', mat, f, n, (len(rows) - 1) * 2, col, k)
    if close:
        for z, w, a, b in (rows[0], rows[-1]): c = [(w * sg(math.cos(q)) * abs(math.cos(q)) ** e, z, (a + b) / 2 + (b - a) / 2 * sg(math.sin(q)) * abs(math.sin(q)) ** e) for q in (6.2832 * i / n for i in range(n))]; face('a', mat, c if z == rows[0][0] else c[::-1], col)
def wheel(x, z, r=.31):
    s = 1 if x > 0 else -1; pipe('a', 'plain', [(x - .10 * s, z, r), (x + .09 * s, z, r)], r, TYRE, 22); pipe('a', 'steel', [(x + .085 * s, z, r), (x + .105 * s, z, r)], [r * .62, r * .56], CHROM, 18); pipe('a', 'steel', [(x + .10 * s, z, r), (x + .125 * s, z, r)], [r * .2, r * .12], CHROM, 10)
def car(col, kind='sedan', lit=False, plate='DS-KA 44'):
    """four metres and thirty of the best year, washed, waxed, and never driven since"""
    def b():
        h0, h1 = .27, .86
        if kind == 'van': body = [(-2.15, .80, .34, 1.72), (-2.08, .88, .28, 1.90), (-.6, .90, .26, 1.95), (.9, .90, .26, 1.94), (1.55, .88, .26, 1.80), (1.98, .86, .28, 1.02), (2.12, .80, .34, .92)]
        else: body = [(-2.14, .72, .40, .78), (-2.04, .81, .31, .86), (-1.3, .855, h0, .90), (-.3, .865, h0 - .01, .91), (.7, .865, h0 - .01, .90), (1.5, .85, h0, .87), (2.02, .81, .31, .82), (2.14, .72, .40, .72)]
        loft(body, col); loft([(z, w + .012, .50, .545) for z, w, _, _ in body[1:-1]], CHROM, 'steel', close=False)
        for x in (-.79, .79):
            for z in (-1.30, 1.32): pipe('a', 'plain', [(x * .97, z, .33), (x * 1.085, z, .33)], .385, (.018, .018, .018), 22); wheel(x * 1.07, z)
        if kind != 'van':
            a, e_ = (-1.55, .62) if kind == 'sedan' else (-2.02, .62); q = lambda v: [(-.76 + .15 * v, a + (.42 if kind == 'sedan' else .16) * v), (.76 - .15 * v, a + (.42 if kind == 'sedan' else .16) * v), (.76 - .15 * v, e_ + .16 - .62 * v), (-.76 + .15 * v, e_ + .16 - .62 * v)]
            lo, hi = q(0), q(1); H0, H1 = .88, 1.36
            for i in range(4): j = (i + 1) % 4; face('a', 'plain', [(*lo[j], H0), (*lo[i], H0), (*hi[i], H1), (*hi[j], H1)], GLASSC)
            for i in range(4): pipe('a', 'plain', [(*lo[i], H0 - .02), (*hi[i], H1)], .034, col, 7); j = (i + 1) % 4; pipe('a', 'plain', [(*hi[i], H1), (*hi[j], H1)], .034, col, 7); pipe('a', 'steel', [(*lo[i], H0 + .015), (*lo[j], H0 + .015)], .016, CHROM, 5)
            for s in (0, 1):                                                 # the post between the doors
                i, j = ((1, 2), (0, 3))[s]; t = .52; p = tuple(lo[i][k] * (1 - t) + lo[j][k] * t for k in (0, 1)); r = tuple(hi[i][k] * (1 - t) + hi[j][k] * t for k in (0, 1)); pipe('a', 'plain', [(*p, H0), (*r, H1)], .030, col, 6)
            loft([(hi[0][1] - .05, .54, H1 - .03, H1 + .01), (hi[0][1] + .12, .60, H1 - .03, H1 + .055), ((hi[0][1] + hi[2][1]) / 2, .62, H1 - .03, H1 + .075), (hi[2][1] - .12, .60, H1 - .03, H1 + .055), (hi[2][1] + .04, .54, H1 - .03, H1 + .01)], col)
            for x in (-.70, .70): pipe('a', 'steel', [(x * 1.2, .50, .98), (x * 1.36, .48, 1.02)], [.02, .05], CHROM, 7)
            for z in (-.72, .22): [box('a', 'steel', s * .872 - .012, z - .09, .70, s * .872 + .012, z + .09, .73, CHROM) for s in (-1, 1)]
        else:
            face('a', 'plain', [(-.74, 1.62, 1.74), (.74, 1.62, 1.74), (.78, 1.965, 1.10), (-.78, 1.965, 1.10)][::-1], GLASSC); [face('a', 'plain', [(s * .905, .95, 1.10), (s * .895, 1.66, 1.10), (s * .895, 1.42, 1.62), (s * .905, .95, 1.66)][::s], GLASSC) for s in (-1, 1)]
            label('HOLZ-HOFER', 0, .0, 0, .01) if False else None
        zf = body[-1][0]
        for z, d in ((zf - .02, 1), (-2.12, -1)): pipe('a', 'steel', [(-.80, z - .10 * d, .43), (-.74, z + .07 * d, .43), (0, z + .10 * d, .43), (.74, z + .07 * d, .43), (.80, z - .10 * d, .43)], .052, CHROM, 9)
        box('a', 'plain', -.42, zf - .04, .55, .42, zf + .015, .70, (.03, .03, .03)); [box('a', 'steel', -.42, zf, .56 + .035 * i, .42, zf + .022, .572 + .035 * i, CHROM) for i in range(4)]
        for s in (-1, 1): pipe('a', 'steel', [(s * .56, zf - .05, .63), (s * .56, zf + .03, .63)], .105, CHROM, 16); pipe('a', 'glow' if lit else 'plain', [(s * .56, zf + .0, .63), (s * .56, zf + .045, .63)], [.085, .075], GLOWC if lit else (.50, .50, .46), 16); box('a', 'plain', s * .62 - .10, -2.17, .62, s * .62 + .10, -2.10, .74, RED)
        box('a', 'plain', -.26, zf + .085, .36, .26, zf + .10, .48, CRM); label(plate, 0, zf + .103, .42, .10, (.03, .03, .03), thick=.002)
    return b
for n, c in (('a', (.06, .17, .16)), ('b', (.38, .36, .29)), ('c', (.20, .05, .035)), ('d', (.10, .14, .24)), ('e', (.33, .15, .04))): piece('wk_car_' + n, car(c, 'wagon' if n in 'bd' else 'sedan', plate='DS-%s %d' % (('KU', 'RB', 'EL', 'VA', 'MI')['abcde'.index(n)], 131 + 17 * 'abcde'.index(n))), BOTH)
piece('wk_komet', car((.50, .33, .03), 'sedan', True), BOTH, LIT); piece('wk_komet_off', car((.50, .33, .03), 'sedan'), BOTH)
def van():
    car((.34, .33, .28), 'van', plate='MZ-HH 12')()
    for s in (-1, 1): TXT = 'HOLZ-HOFER'; [None for _ in TXT]
    box('a', 'plain', -.905, -1.95, .62, -.903, .8, .80, ORNG); box('a', 'plain', .903, -1.95, .62, .905, .8, .80, ORNG); [box('a', 'wood', -.62 + .14 * i, -1.9, 1.94, -.53 + .14 * i, .05, 2.0, OAKD) for i in range(9)]; [pipe('a', 'steel', [(-.75, z, 1.98), (.75, z, 1.98)], .02, CHROM, 6) for z in (-1.6, -.3)]
piece('wk_van', van, BOTH)
def covered():
    """a car under its cloth, with the corners tied; on the bonnet a number"""
    c = (.36, .34, .29); w = lambda z: (.90 + .03 * math.sin(z * 5)); top = lambda z: .92 if z > .85 else (1.42 if -.95 < z < .05 else (.92 + .50 * max(0, min(1, (.85 - z) / .8)) if z >= .05 else 1.42 - .44 * max(0, min(1, (-.95 - z) / .8))))
    def f(u, v):
        z = -2.24 + 4.48 * v; a = math.pi * u; s = abs(math.cos(a)) ** .38 * (1 if math.cos(a) > 0 else -1); h = top(z) * (abs(math.sin(a)) ** .40); e = max(0, abs(z) - 2.05) / .19; h *= 1 - .75 * e * e; fl = 1 + .05 * (1 - min(1, h / .6)) * math.sin(z * 11 + 3 * s)
        return (s * w(z) * fl * (.84 if h > 1.0 else 1), z, max(.06, h))
    grid('a', 'plain', f, 34, 46, c, .03)
    for z in (-1.1, .9): pipe('a', 'plain', [(-.93, z, .25), (-.90, z, .75), (-.60, z, top(z) + .02), (.60, z, top(z) + .02), (.90, z, .75), (.93, z, .25)], .012, (.13, .10, .06), 5)
piece('wk_carcover', covered, BOTH)
def bay():
    """two metres sixty by five: the white lines of a bay, repainted so often that one could trip over them"""
    for x in (-1.5, 1.5): box("a", "plain", x - .055, -2.45, .002, x + .055, 2.45, .012, (.42, .41, .36), .1)
    box("a", "plain", -1.5, -2.5, .002, 1.5, -2.39, .012, (.42, .41, .36), .1)
piece('wk_bay', bay, BOTH)
def zebra():
    for i in range(6): box('a', 'plain', -1.75 + .6 * i, -1.9, .002, -1.43 + .6 * i, 1.9, .012, (.42, .41, .36), .12)
piece('wk_zebra', zebra, BOTH)
def garage():
    """eight metres of the front, with the way down: P"""
    z = -.5; box('a', 'plain', -4, -1.0, 3.3, 4, z, 10.0, (.33, .31, .26), .03)
    for s in (-1, 1): box('a', 'plain', *((-4, -1.0, 0, -2.9, z, 3.3) if s < 0 else (2.9, -1.0, 0, 4, z, 3.3)), (.33, .31, .26), .03); [face('a', 'plain', [(s * 2.9 + .28 * s * 0 + (.0 if s > 0 else -.0) + (.14 * i if s > 0 else -.14 * i), z + .004, .3 + .0 * i), (s * 2.9 + (.14 * i + .07 if s > 0 else -.14 * i - .07), z + .004, .3), (s * 2.9 + (.14 * i + .07 if s > 0 else -.14 * i - .07), z + .004, 1.2), (s * 2.9 + (.14 * i if s > 0 else -.14 * i), z + .004, 1.2)], (.42, .32, .05)) for i in range(0, 7, 2)]
    box('a', 'plain', -2.9, -.98, 0, 2.9, -.96, 3.3, (.006, .006, .007)); box('a', 'plain', -2.9, -.97, 0, 2.9, z + .02, .02, (.045, .044, .042))
    for i in range(6): box('a', 'plain', -2.9, -.955 + .07 * i, 3.3 - .42 + .07 * i, 2.9, -.945 + .07 * i, 3.3, (.05, .05, .048))
    box('a', 'plain', -4.02, -1.02, 9.7, 4.02, z + .45, 10.15, CRM, .03); box('a', 'plain', -3.2, z, 3.3, 3.2, z + .5, 3.75, ORNG, .03); label('LEVEL P', -.9, z + .505, 3.52, .36, CRM); label('2.10 M', 1.9, z + .505, 3.52, .26, CRM)
    box('a', 'plain', -1.3, z, 5.2, 1.3, z + .16, 8.2, (.06, .12, .26)); framed(-1.3, 1.3, 5.2, 8.2, z + .16, CHROM, .06, .05, 'steel'); label('P', 0, z + .17, 6.7, 2.9, CRM, 'ny', thick=.03)
    for i in range(8): x0 = -4 + i; face('a', 'plain', [(x0 + .03, z + .02, 8.5), (x0 + .97, z + .02, 8.5), (x0 + .5, z + .24, 9.05)], tone(TEAL, .12)); face('a', 'plain', [(x0 + .97, z + .02, 8.5), (x0 + .97, z + .02, 9.6), (x0 + .5, z + .24, 9.05)], tone(TEAL, .12)); face('a', 'plain', [(x0 + .97, z + .02, 9.6), (x0 + .03, z + .02, 9.6), (x0 + .5, z + .24, 9.05)], tone(TEAL, .2)); face('a', 'plain', [(x0 + .03, z + .02, 9.6), (x0 + .03, z + .02, 8.5), (x0 + .5, z + .24, 9.05)], tone(TEAL, .2))
    for _ in range(7): x = R.uniform(-3.9, 3.9); face('a', 'plain', [(x, z + .46, 9.7), (x + .08, z + .46, 9.7), (x + .05, z + .25, 8.9), (x + .02, z + .25, 8.9)], (.14, .09, .05))
piece('wk_garage', garage, BOTH, LIT)
def switch():
    """the main switch: a lever as long as an arm, in red"""
    box('a', 'plain', -.9, -.32, 0, .9, .12, 2.1, (.17, .21, .19)); framed(-.84, .84, .12, 2.02, .121, (.11, .14, .125), .03, .02); [(pipe('a', 'steel', [(x, .12, 1.72), (x, .15, 1.72)], .13, CHROM, 18), pipe('a', 'plain', [(x, .151, 1.72), (x, .156, 1.72)], .11, CRM, 18), pipe('a', 'plain', [(x, .16, 1.72), (x + .06, .16, 1.78)], .008, RED, 4)) for x in (-.45, 0, .45)]
    box('a', 'plain', -.16, .12, .55, .16, .20, 1.40, (.05, .05, .05)); pipe('a', 'steel', [(0, .20, .75), (0, .34, 1.05), (0, .44, 1.45)], [.035, .035, .03], RED, 9); ball((0, .45, 1.50), .065, RED, 12, 8); label('MAIN SWITCH', 0, .125, .36, .13, CRM, thick=.004); [ball((.62, .14, 1.0 + .12 * i), .03, GLOWC, 8, 5, mat='glow') for i in range(3)]; [pipe('a', 'plain', [(x, -.1, 2.1), (x, -.1, 3.0)], .05, (.05, .05, .05), 8) for x in (-.5, -.2, .5)]
piece('wk_switch', switch, BOTH, LIT)
SEAT = dict(hl=82, hr=78, kl=84, kr=80, sl=38, sr=46, el=34, er=26, lean=10, nod=34, ol=6, or_=6)
def director():
    """Anselm Kessler, in a meeting"""
    COAT, W = (.055, .060, .075), WALN
    box('a', 'wood', -1.15, .0, .74, 1.15, .90, .80, W); [box('a', 'wood', a, .05, 0, b, .85, .74, tuple(v * .8 for v in W)) for a, b in ((-1.1, -.62), (.62, 1.1))]; box('a', 'wood', -1.1, .80, .18, 1.1, .84, .74, tuple(v * .9 for v in W))
    box('a', 'plain', -.42, .22, .80, .30, .66, .83, (.40, .37, .28)); box('a', 'plain', -.07, .22, .83, -.05, .66, .835, (.2, .18, .13)); [box('a', 'plain', a, .26 + .045 * i, .831, a + .28, .268 + .045 * i, .834, (.10, .10, .12)) for a in (-.38, -.02) for i in range(8)]
    pipe('a', 'brass', [(.78, .5, .80), (.78, .5, 1.12), (.66, .5, 1.22)], .014, GOLD, 7); pipe('a', 'plain', [(.50, .5, 1.19), (.80, .5, 1.25)], [.06, .06], (.06, .16, .11), 10); ball((.66, .5, 1.16), .05, GLOWC, 8, 6, mat='glow'); box('a', 'plain', -.95, .25, .80, -.70, .29, 1.02, (.24, .17, .08)); papers(14, -1.0, .1, 1.0, .8, .80, .02)
    rbox(-.34, -.62, .42, .34, -.06, .54, (.13, .055, .035), .05); rbox(-.34, -.72, .50, .34, -.58, 1.25, (.13, .055, .035), .06); pipe('a', 'steel', [(0, -.35, .05), (0, -.35, .42)], .04, CHROM, 8); [beam('a', 'steel', (0, -.35, .06), (.32 * math.cos(a), -.35 + .32 * math.sin(a), .05), .04, .04, CHROM) for a in (.3, 1.56, 2.8, 4.1, 5.3)]
    def body():
        P = dict(SEAT); dummy(0, 0, 0, P, 'c', None); hip = Vector((0, 0, .96)); up = Vector((0, math.sin(.17), math.cos(.17)))
        for a, b_, r in ((0, .30, (.20, .16)), (.30, .52, (.20, .15))): pipe('a', 'plain', [tuple(hip + up * a), tuple(hip + up * b_)], [r[0], r[1]], COAT, 18)
        pipe('a', 'plain', [tuple(hip + up * .52), tuple(hip + up * .57)], [.15, .08], COAT, 16)
        for s in (-1, 1): a = hip + up * .49 + Vector((s * .17, 0, 0)); e = a + Vector((s * .03, .19, -.21)); w = e + Vector((-s * .05, .25, .04)); ball(tuple(a), .085, COAT, 10, 7); pipe('a', 'plain', [tuple(a), tuple(e)], [.078, .066], COAT, 10); ball(tuple(e), .066, COAT, 9, 6); pipe('a', 'plain', [tuple(e), tuple(w)], [.066, .054], COAT, 10); k = hip + Vector((s * .09, .42, -.02)); pipe('a', 'plain', [tuple(hip + Vector((s * .09, 0, 0))), tuple(k)], [.10, .085], COAT, 10)
    moved(body, (0, 0, 0), (0, -.34, -.38))
piece('wk_director', director, BOTH, LIT)
def announcer():
    """Irmgard Selle on her camp bed, with a shawl round her throat, and the microphone that was her own"""
    [pipe('a', 'steel', [(x, z, 0), (x, z, .38)], .022, CHROM, 7) for x in (-.95, .95) for z in (-.34, .34)]; rbox(-1.0, -.38, .36, 1.0, .38, .44, (.20, .22, .17), .03); rbox(-.95, -.25, .44, -.55, .25, .54, (.42, .40, .34), .06)
    ball((-.68, 0, .60), .115, (.36, .29, .20), 14, 10, (1.15, .85, .9)); [pipe('a', 'plain', [(-.72 - .04 * i, -.10 + .03 * i, .62), (-.80 - .03 * i, -.16 + .05 * i, .56), (-.74, -.2 + .06 * i, .545)], .022, (.34, .32, .29), 6) for i in range(7)]; pipe('a', 'plain', [(-.56, -.10, .52), (-.54, .0, .62), (-.56, .10, .52)], .05, RED, 9)
    grid('a', 'plain', lambda u, v: (-.50 + 1.44 * u, -.39 + .78 * v, .45 + math.sin(math.pi * v) ** .7 * (.24 - .09 * u + .05 * (u > .85)) + .012 * math.sin(u * 23 + v * 4)), 30, 18, (.13, .17, .20), .05)
    pipe('a', 'steel', [(-1.18, .45, 0), (-1.18, .45, .9), (-.95, .2, 1.05)], .016, CHROM, 7); pipe('a', 'steel', [(-.97, .22, 1.02), (-.86, .10, .98)], [.045, .05], CHROM, 12); papers(18, -.9, .45, 1.0, .9, .01, .03); [box('a', 'plain', .3 + .16 * i, .52, 0, .44 + .16 * i, .70, .14 + .05 * (i % 2), (.24, .23, .19)) for i in range(4)]; tin(.1, .55, 0, .05, .1, (.3, .3, .28))
piece('wk_selle', announcer, BOTH)
def boxes():
    """the safe deposit boxes: two hundred doors as big as a hand"""
    box('a', 'steel', -2, -.5, 0, 2, -.05, 2.5, (.20, .21, .20))
    for i in range(16):
        for j in range(9):
            x, h = -1.9 + .24 * i, .2 + .245 * j; o = R.random() < .12
            if o: box('a', 'plain', x, -.06, h, x + .21, -.04, h + .21, (.01, .01, .01)); box('a', 'steel', x, -.05, h, x + .015, .15, h + .21, GOLD)
            else: box('a', 'steel', x, -.05, h, x + .21, -.03, h + .21, tone((.30, .24, .11), .12)); pipe('a', 'steel', [(x + .16, -.03, h + .1), (x + .16, -.015, h + .1)], .016, CHROM, 6)
piece('wk_boxes', boxes, BOTH)
