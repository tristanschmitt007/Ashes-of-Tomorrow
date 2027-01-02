"""The Weltkauf, second part, as .blend files for tools/art_kit.py: fashion, toys, radio and television, the garden centre, the underground car park, the studio of the voice and the outside.
Run: python -I tools/art_weltkauf_b.py <out dir> [name,name]     (as tools/art_weltkauf.py, whose head is used here)"""
import sys, os
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_weltkauf.py'); _g = open(_f).read(); exec(compile(_g[:_g.index('# ---------------------------------------------------------------- the arcades')] + 'def plastic(' + _g.split('\ndef plastic(', 1)[1].split('\ndef planter(', 1)[0] + '\ndef trolley_at(' + _g.split('\ndef trolley_at(', 1)[1].split('\ndef trolley(', 1)[0], _f, 'exec'))
LEAF, LEAFD, MEAT, CONC, RUSTY = (.10, .17, .045), (.045, .085, .030), (.34, .06, .075), (.27, .265, .245), (.20, .085, .035)

# ---------------------------------------------------------------- fashion: the dummies. One body, many poses, all without a face
SKINS = dict(c=(.47, .43, .34), d=(.075, .07, .068), g=(.34, .36, .36))
def dummy(x, z, h, pose, skin, dress=None, turn=0, s=1.0):
    """pose: angles of the joints in degrees: lean, hip l/r, knee l/r, shoulder l/r (forward), out l/r, elbow l/r, head (turn, nod)"""
    P = dict(lean=0, hl=0, hr=0, kl=0, kr=0, sl=0, sr=0, ol=8, or_=8, el=10, er=10, nod=0, yaw=0); P.update(pose); c = SKINS[skin]; sk = lambda p, r, m='plain', n=12: pipe('a', m, p, r, c, n, .01)
    def b():
        D = lambda a, o=0: Vector((math.sin(math.radians(o)), math.sin(math.radians(a)) * math.cos(math.radians(o)), -math.cos(math.radians(a)) * math.cos(math.radians(o)))); V = lambda *a: Vector(a); hip = V(0, 0, .96 - .02 * (abs(P['hl']) + abs(P['hr'])) / 40)
        up = V(0, math.sin(math.radians(P['lean'])), math.cos(math.radians(P['lean']))); ch = hip + up * .42; neck = hip + up * .58
        torso = [hip - up * .06, hip + up * .02, hip + up * .16, hip + up * .30, hip + up * .44, hip + up * .53, hip + up * .58]; R_ = (.09, .158, .118, .142, .150, .085, .05)
        n = 16
        for i in range(6):
            for j in range(n):
                q = lambda k, a: torso[k] + V(math.cos(a) * R_[k] * 1.12, math.sin(a) * R_[k] * .74, 0); a0, a1 = 6.2832 * j / n, 6.2832 * (j + 1) / n; face('a', 'plain', [tuple(q(i, a0)), tuple(q(i, a1)), tuple(q(i + 1, a1)), tuple(q(i + 1, a0))], c)
        hd = neck + up * .17 + V(0, .03 * P['nod'] / 20, 0); sk([tuple(neck - up * .02), tuple(neck + up * .09)], .045); ball(tuple(hd), .098, c, 16, 11, (.80, 1.0, 1.22), k=.01)
        for s_, hh, kk in ((-1, P['hl'], P['kl']), (1, P['hr'], P['kr'])):
            a = hip + V(s_ * .085, 0, -.02); d1 = D(hh, s_ * 3); k_ = a + d1 * .44; d2 = D(hh - kk, s_ * 1); f = k_ + d2 * .44; sk([tuple(a + V(0, 0, .03)), tuple(a + d1 * .15), tuple(k_ - d1 * .04)], [.085, .078, .055]); ball(tuple(k_), .054, tuple(v * .8 for v in c), 10, 7); sk([tuple(k_ + d2 * .03), tuple(k_ + d2 * .16), tuple(f)], [.050, .056, .032]); sk([tuple(f), tuple(f + V(0, .05, -.05)), tuple(f + V(0, .17, -.065))], [.033, .035, .018])
        H_ = []
        for s_, sh, o, el in ((-1, P['sl'], P['ol'], P['el']), (1, P['sr'], P['or_'], P['er'])):
            a = ch + V(s_ * .165, 0, .075); ball(tuple(a), .058, tuple(v * .85 for v in c), 10, 7); d1 = D(sh, s_ * o); e = a + d1 * .28; d2 = D(sh + el, s_ * o * .6); w = e + d2 * .25; sk([tuple(a), tuple(a + d1 * .12), tuple(e)], [.045, .046, .036]); ball(tuple(e), .037, tuple(v * .8 for v in c), 9, 6); sk([tuple(e), tuple(w)], [.034, .024]); sk([tuple(w), tuple(w + d2 * .08), tuple(w + d2 * .16)], [.024, .034, .012]); H_.append(w)
        if dress:
            kind, col = dress; W = lambda h0, h1, r0, r1, c2, fl=0, o=.02: grid('a', 'plain', lambda u, v: tuple((torso[1] + up * (h0 + (h1 - h0) * v)) + V(math.cos(6.2832 * u) * (r0 + (r1 - r0) * v) * (1 + fl * (1 - v) * math.sin(u * 50)), math.sin(6.2832 * u) * (r0 + (r1 - r0) * v) * .78 * (1 + fl * (1 - v) * math.sin(u * 50)), 0)), 30, 6, c2, .03)
            if kind in ('dress', 'coat'): W(-.52 if kind == 'dress' else -.62, .14, .30 if kind == 'dress' else .24, .15, col, .05); W(.14, .30, .145, .175, col); W(.30, .44, .175, .178, col); W(.44, .54, .178, .09, col); W(.13, .17, .156, .156, tuple(v * .45 for v in col))
            if kind == 'coat': [sk2 for sk2 in ()]; [pipe('a', 'plain', [tuple(ch + V(s_ * .165, 0, .08)), tuple(H_[i] + V(0, 0, .02))], [.075, .050], col, 10) for i, s_ in enumerate((-1, 1)) if abs(P['sl' if s_ < 0 else 'sr']) < 60]; torus('a', 'plain', tuple(neck), .085, .035, (.20, .15, .10), 2, 16, 7)
            if kind == 'shirt': W(-.08, .30, .175, .175, col); W(.30, .44, .175, .178, col); W(.44, .54, .178, .09, col)
            if kind == 'hat' or kind == 'coat' and R.random() < .6: t = hd + up * .07; pipe('a', 'plain', [tuple(t), tuple(t + up * .012)], .20, tuple(v * .7 for v in col), 20); pipe('a', 'plain', [tuple(t), tuple(t + up * .11)], [.105, .095], tuple(v * .7 for v in col), 16)
    moved(b, (0, 0, turn), (x, z, h)) if not (turn == 0 and x == 0 and z == 0 and h == 0) else b()
POSES = dict(a=dict(hl=-4, hr=8, kr=10, sl=-8, sr=20, el=20, er=60, or_=14), b=dict(sl=35, sr=-15, el=70, er=15, ol=20, yaw=20), c=dict(hl=14, kl=16, hr=-10, sr=70, er=30, or_=10, lean=4), d=dict(sl=150, el=20, ol=14, sr=0, er=90, lean=-4), e=dict(lean=12, nod=20, sl=14, sr=14, el=4, er=4), f=dict(hl=6, hr=-6, sl=-20, sr=-20, el=60, er=60, ol=34, or_=34))
def stand(x=0, z=0): pipe('a', 'steel', [(x, z, 0), (x, z, .02)], .24, CHROM, 20)
for k, (pose, skin, dress) in dict(a=('a', 'c', ('dress', (.36, .09, .03))), b=('b', 'd', ('coat', (.30, .25, .15))), c=('c', 'c', ('shirt', (.06, .16, .15))), d=('d', 'g', None), e=('e', 'c', ('coat', (.12, .07, .05))), f=('f', 'd', ('dress', (.40, .29, .07)))).items():
    piece('wk_dum_' + k, (lambda pose, skin, dress: lambda: (stand(), dummy(0, 0, .02, POSES[pose], skin, dress)))(pose, skin, dress), BOTH)
def dummyheap():
    """what was left when the others had been dressed: arms, legs, and one that looks up"""
    for i in range(7): a = R.uniform(0, 360); moved(lambda: dummy(0, 0, 0, POSES[R.choice('abcdef')], R.choice('ccdg')), (R.choice((84, 96, -88)), R.uniform(-20, 20), a), (R.uniform(-.5, .5), R.uniform(-.4, .4), .12 + .12 * i))
    for _ in range(9): x, z, a = R.uniform(-1.1, 1.1), R.uniform(-.8, .8), R.uniform(0, 3.1); pipe('a', 'plain', [(x, z, .05), (x + .28 * math.cos(a), z + .28 * math.sin(a), .06), (x + .50 * math.cos(a + .5), z + .50 * math.sin(a + .5), .05)], [.045, .036, .022], SKINS[R.choice('ccdg')], 9)
    ball((.9, .7, .10), .10, SKINS['c'], 14, 10, (.8, 1, 1.2)); ball((-1.0, .5, .10), .10, SKINS['d'], 14, 10, (1.2, .8, 1))
piece('wk_dumheap', dummyheap)
def dais():
    """three ladies on a turntable. It turns a little every night"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .30)], 1.45, (.08, .07, .07), 44); pipe('a', 'plain', [(0, 0, .30), (0, 0, .34)], 1.5, (.16, .14, .13), 44); torus('a', 'ny', (0, 0, .16), 1.46, .022, GLOWC, 2, 50, 5); torus('a', 'brass', (0, 0, .33), 1.5, .025, GOLD, 2, 50, 5)
    dummy(-.65, .1, .34, POSES['b'], 'c', ('coat', (.34, .06, .06)), 20); dummy(.1, -.5, .34, POSES['d'], 'd', ('dress', (.40, .36, .26)), 0); dummy(.72, .35, .34, POSES['a'], 'g', ('dress', (.06, .15, .17)), -35)
piece('wk_dais', dais, glow=LIT)
def garment(x, z, h, c, a=0.0, l=.85, w=.21):
    """one thing on its hanger, seen from the edge; a = the way it hangs"""
    ca, sa = math.cos(a), math.sin(a); f = lambda u, v: (x + (u - .5) * 2 * w * (.72 + .28 * min(1, v * 4)) * sa + .035 * math.sin(u * 9 + x * 7) * v * ca, z + (u - .5) * 2 * w * (.72 + .28 * min(1, v * 4)) * ca - .035 * math.sin(u * 9 + x * 7) * v * sa, h - .07 * abs(2 * u - 1) * (1 - v) - .03 - l * v); grid('a', 'plain', f, 7, 5, c, .08); pipe('a', 'steel', [(x, z, h + .05), (x, z, h - .03)], .006, CHROM, 4)
CLOTHS = ((.30, .07, .05), (.07, .13, .15), (.34, .27, .14), (.10, .10, .11), (.13, .17, .07), (.38, .33, .25), (.24, .10, .16), (.36, .17, .04))
def rackround():
    pipe('a', 'steel', [(0, 0, 0), (0, 0, .03)], .34, CHROM, 18); pipe('a', 'steel', [(0, 0, 0), (0, 0, 1.55)], .025, CHROM, 8); torus('a', 'steel', (0, 0, 1.45), .62, .018, CHROM, 2, 30, 5); [pipe('a', 'steel', [(0, 0, 1.45), (.62 * math.cos(a), .62 * math.sin(a), 1.45)], .012, CHROM, 5) for a in (0, 1.57, 3.14, 4.71)]
    for i in range(32):
        if R.random() < .8: a = 6.2832 * i / 32; garment(.62 * math.cos(a), .62 * math.sin(a), 1.42, CLOTHS[(i // 4) % 8], -a + 1.5708 if 0 else a, R.uniform(.6, .95), .18)
    box('a', 'plain', -.22, .0, 1.55, .22, .02, 1.85, (.42, .32, .06)); label('-50', 0, .03, 1.70, .20, (.40, .05, .03), thick=.003)
piece('wk_rackround', rackround)
def racklong():
    [(pipe('a', 'steel', [(x, -.28, .03), (x, .28, .03)], .02, CHROM, 6), pipe('a', 'steel', [(x, 0, .03), (x, 0, 1.6)], .02, CHROM, 7)) for x in (-1.4, 1.4)]; pipe('a', 'steel', [(-1.4, 0, 1.6), (1.4, 0, 1.6)], .018, CHROM, 7); x = -1.3
    while x < 1.3: R.random() < .82 and garment(x, 0, 1.56, R.choice(CLOTHS), 0, R.uniform(.7, 1.15), .22); x += .075
    [box('a', 'plain', x, -.14, .05, x + .1, .12, .13, R.choice(CLOTHS)) for x in (-1.1, -.95, -.2, .5, .65)]
piece('wk_racklong', racklong, BOTH)
def cabins():
    """fitting rooms: four, one curtain drawn. There are feet under it"""
    z = -.45; box('a', 'plain', -1.98, -.5 - .05, 0, 1.98, z - .02, 2.4, (.10, .085, .085)); [box('a', 'wood', x - .03, -.5, 0, x + .03, .48, 2.3, WALN) for x in (-1.95, -.98, 0, .98, 1.95)]; box('a', 'wood', -2, .40, 2.2, 2, .50, 2.44, WALN); pipe('a', 'brass', [(-1.95, .45, 2.1), (1.95, .45, 2.1)], .018, GOLD, 6); label('TRY IT ON', 0, .515, 2.32, .15, GOLD, thick=.004, space=1.3)
    for i in range(4):
        a = -1.92 + .98 * i; box('a', 'mirror', a + .2, z - .02, .4, a + .74, z - .01, 1.9, (.3, .36, .36)); box('a', 'wood', a + .02, z, .42, a + .35, z + .3, .46, OAK)
        if i == 1: cloth(a + .01, a + .90, .22, 2.1, .45, (.20, .035, .06), 7, .04, .0); [(pipe('a', 'plain', [(a + e, .36, 0), (a + e, .36, .28)], .035, SKINS['c'], 9), pipe('a', 'plain', [(a + e, .36, .03), (a + e, .52, .025)], [.036, .02], SKINS['c'], 8)) for e in (.34, .54)]
        else: cloth(a + .02, a + .26, .06, 2.1, .45, (.20, .035, .06), 4, .04, .12 * i)
piece('wk_cabins', cabins, BOTH)
def mirror3():
    """a mirror in three wings; the middle one is fogged from inside"""
    for x0, z0, x1, z1 in ((-1.0, .30, -.42, -.18), (-.42, -.18, .42, -.18), (.42, -.18, 1.0, .30)): face('a', 'mirror', [(x0, z0, .12), (x1, z1, .12), (x1, z1, 2.0), (x0, z0, 2.0)], (.3, .36, .36)); pipe('a', 'brass', [(x0, z0, .08), (x0, z0, 2.05), (x1, z1, 2.05), (x1, z1, .08), (x0, z0, .08)], .028, GOLD, 7)
    face('a', 'plain', [(-1.02, .28, .1), (-.42, -.21, .1), (-.42, -.21, 2.02), (-1.02, .28, 2.02)], OAKD); pipe('a', 'plain', [(-.05, -.17, 1.45), (.0, -.17, 1.38), (.06, -.17, 1.46)], .008, (.10, .11, .11), 4); rbox(-.42, .0, .0, .42, .6, .36, (.20, .035, .06), .06)
piece('wk_mirror3', mirror3, BOTH)
def shoewall():
    box('a', 'plain', -1.95, -.5, 0, 1.95, -.42, 2.5, (.11, .095, .09)); [box('a', 'ny' if h < 0 else 'brass', -1.9, -.42, h, 1.9, -.12, h + .02, GOLDD) for h in (.3, .72, 1.14, 1.56, 1.98)]
    for h in (.32, .74, 1.16, 1.58, 2.0):
        for i in range(13):
            if R.random() < .42: continue
            x = -1.78 + .29 * i; c = R.choice(((.05, .045, .045), (.20, .08, .04), (.30, .05, .05), (.36, .31, .22), (.07, .10, .15))); [(pipe('a', 'plain', [(x + e, -.36, h + .05), (x + e, -.27, h + .04), (x + e, -.17, h + .028)], [.032, .035, .02], c, 7), pipe('a', 'plain', [(x + e, -.37, h), (x + e, -.37, h + .09)], .028, c, 7)) for e in (-.045, .045)]
    rbox(-.9, .05, .0, .9, .45, .42, (.20, .035, .06), .07)
piece('wk_shoewall', shoewall, BOTH)

# ---------------------------------------------------------------- toys: a country with its own border
def castle():
    """the castle of the Under-Fourteens: ply, paint and a hundred years of repairs"""
    c, d, r = (.34, .32, .27), (.24, .22, .19), (.36, .06, .05)
    def crown(x0, z0, x1, z1, h): n = max(2, round(max(x1 - x0, z1 - z0) / .5)); [box('a', 'plain', x0 + (x1 - x0) * i / n if x1 - x0 > z1 - z0 else x0, z0 + (z1 - z0) * i / n if x1 - x0 <= z1 - z0 else z0, h, x0 + (x1 - x0) * (i + .55) / n if x1 - x0 > z1 - z0 else x1, z0 + (z1 - z0) * (i + .55) / n if x1 - x0 <= z1 - z0 else z1, h + .3, c) for i in range(n)]
    for x0, z0, x1, z1 in ((-2.4, -2.5, 2.4, -2.3), (-2.5, -2.4, -2.3, 2.4), (2.3, -2.4, 2.5, 2.4), (-2.4, 2.3, -.8, 2.5), (.8, 2.3, 2.4, 2.5)): box('a', 'plain', x0, z0, 0, x1, z1, 2.1, c, .04); crown(x0, z0, x1, z1, 2.1)
    box('a', 'wood', -2.3, -2.3, 1.45, 2.3, 1.2, 1.52, OAKD); box('a', 'plain', -.8, 2.32, 1.9, .8, 2.48, 2.5, c); box('a', 'plain', -.72, 2.25, 0, .72, 2.32, 1.9, (.03, .025, .02))
    for x, z, H in ((-2.4, -2.4, 4.2), (2.4, -2.4, 4.6), (-2.4, 2.4, 3.4), (2.4, 2.4, 3.6)):
        pipe('a', 'plain', [(x, z, 0), (x, z, H - 1.1)], .62, c, 20); pipe('a', 'plain', [(x, z, H - 1.15), (x, z, H - .95)], .74, d, 20); pipe('a', 'plain', [(x, z, H - .95), (x, z, H + .35)], [.80, .02], r if x * z > 0 else (.08, .17, .27), 20); pipe('a', 'wood', [(x, z, H + .3), (x, z, H + .95)], .015, OAKD, 5); face('a', 'plain', [(x, z, H + .93), (x + .42, z + .05, H + .80), (x, z, H + .66)], MUST)
        for a in (.2, 1.2): box('a', 'plain', x + .60 * math.cos(a) - .09, z + .60 * math.sin(a) - .05, H - 2.0, x + .60 * math.cos(a) + .09, z + .60 * math.sin(a) + .05, H - 1.6, (.03, .025, .02))
        for j in range(14): a, h = R.uniform(-.5, 2.1), R.uniform(.3, H - 1.6); box('a', 'plain', x + .625 * math.cos(a) - .10, z + .625 * math.sin(a) - .04, h, x + .625 * math.cos(a) + .10, z + .625 * math.sin(a) + .02, h + .12, d)
    for _ in range(40): x, h = R.uniform(-2.2, 2.2), R.uniform(.1, 1.8); abs(x) > .95 and box('a', 'plain', x - .14, 2.49, h, x + .14, 2.51, h + .13, d); z = R.uniform(-2.2, 2.2); box('a', 'plain', 2.49, z - .14, h, 2.51, z + .14, h + .13, d)
    label('UNDER 14', 0, 2.50, 2.20, .36, (.38, .05, .04), font='Stencil', thick=.01); [beam('a', 'wood', (-.68 + .17 * i, 2.5, .03), (-.68 + .17 * i, 3.4, .03), .16, .04, OAK) for i in range(9)]; [pipe('a', 'steel', [(s * .7, 2.45, 1.8), (s * .66, 3.35, .08)], .012, IRON, 4) for s in (-1, 1)]
    for x in (-1.5, 1.5): box('a', 'plain', x - .4, 2.51, .7, x + .4, 2.54, 1.5, R.choice((MUST, TEAL))); disc(x, 2.55, 1.1, .25, (.40, .06, .04), n=16)
piece('wk_castle', castle)
def ballpit():
    """the ball pit. It is deeper than it should be"""
    n = 8; P = [(2.2 * math.cos(.3927 + .7854 * i), 2.2 * math.sin(.3927 + .7854 * i)) for i in range(n)]; Q = [(1.95 * math.cos(.3927 + .7854 * i), 1.95 * math.sin(.3927 + .7854 * i)) for i in range(n)]; C = ((.36, .06, .05), (.42, .31, .07), (.07, .18, .30), (.11, .24, .09))
    for i in range(n):
        a, b, c, d = P[i], P[(i + 1) % n], Q[(i + 1) % n], Q[i]; col = C[i % 4]; face('a', 'plain', [(*a, 0), (*b, 0), (*b, .55), (*a, .55)], col); face('a', 'plain', [(*a, .55), (*b, .55), (*c, .55), (*d, .55)], tuple(v * 1.1 for v in col)); face('a', 'plain', [(*c, .1), (*d, .1), (*d, .55), (*c, .55)], tuple(v * .7 for v in col))
    for _ in range(1100):
        x, z = R.uniform(-1.9, 1.9), R.uniform(-1.9, 1.9)
        if max(abs(x), abs(z), (abs(x) + abs(z)) * .7071) < 1.72: ball((x, z, .34 + R.uniform(-.05, .05) + .06 * math.sin(x * 3) * math.cos(z * 2)), .072, tone(R.choice(C + ((.40, .38, .31),)), .12), 7, 5)
    [pipe('a', 'plain', [(.35 + e, .2, .36), (.35 + e, .22, .62 + .1 * (1 - abs(e) * 12)), (.35 + e * 1.3, .2, .72 + .06 * (1 - abs(e) * 12))], .016, (.42, .39, .30), 6) for e in (-.06, -.02, .02, .06)]; pipe('a', 'plain', [(.35, .2, .3), (.35, .2, .56)], [.03, .045], (.42, .39, .30), 8)
    for _ in range(22): a, r = R.uniform(0, 6.28), R.uniform(2.3, 3.0); ball((r * math.cos(a), r * math.sin(a), .07), .072, R.choice(C), 7, 5)
piece('wk_ballpit', ballpit)
def teddy():
    """a teddy bear of two metres and a half. Somebody sits in it at night and keeps watch"""
    c, b = (.24, .145, .07), (.36, .27, .16); F = lambda at, r, sq=(1, 1, 1), col=c, n=20: ball(at, r, col, n, 14, sq, k=.10)
    F((0, 0, .78), .78, (1, .88, 1.05)); F((0, .34, .78), .52, (1, .75, 1.1), b); F((0, .05, 1.92), .58, (1.05, .95, .95)); F((0, .52, 1.80), .24, (1.1, .9, .85), b); F((0, .72, 1.88), .075, (1.2, .8, .8), (.03, .025, .025), 10); [F((s * .46, .0, 2.38), .20, (1, .5, 1)) for s in (-1, 1)]; [F((s * .46, .08, 2.38), .13, (1, .4, 1), b) for s in (-1, 1)]
    F((-.22, .54, 2.06), .05, col=(.03, .025, .025), n=9); pipe('a', 'plain', [(.16, .565, 2.11), (.28, .55, 2.01)], .012, (.03, .025, .02), 4); pipe('a', 'plain', [(.16, .565, 2.01), (.28, .55, 2.11)], .012, (.03, .025, .02), 4)
    for s in (-1, 1): F((s * .60, .78, .30), .34, (.9, 1.5, .9)); F((s * .62, 1.26, .34), .27, (1, .45, 1.15), b); F((s * .84, .32, 1.05), .26, (.8, 1.0, 1.7)); F((s * .86, .56, .72), .20, (1, 1, 1), b)
    pipe('a', 'plain', [(-.1, .69, 1.72), (0, .735, 1.68), (.1, .69, 1.72)], .014, (.03, .025, .02), 4); torus('a', 'plain', (0, .05, 1.45), .44, .05, (.34, .05, .05), 2, 26, 7); pipe('a', 'plain', [(-.3, .74, .5), (-.1, .78, .9), (.1, .78, 1.1)], .010, (.03, .025, .02), 4); [beam('a', 'plain', (-.34 + .07 * i, .765 if i > 1 else .74, .56 + .09 * i), (-.22 + .07 * i, .765 if i > 1 else .74, .52 + .09 * i), .012, .01, (.03, .025, .02)) for i in range(6)]
piece('wk_teddy', teddy, BOTH)
def blocks():
    """letter blocks, as big as chairs"""
    L = 'NO ADULTS'; C = ((.36, .06, .05), (.42, .31, .07), (.07, .18, .30), (.11, .24, .09)); i = 0
    for x, h, ch in ((-1.35, 0, 'N'), (-.8, 0, 'O'), (-.05, 0, 'A'), (.5, 0, 'D'), (1.05, 0, 'U'), (.2, .5, 'L'), (.75, .5, 'T'), (1.35, .0, None), (-1.1, .5, None)):
        if ch is None: continue
        a = R.uniform(-5, 5); c = C[i % 4]; i += 1; box('a', 'wood', x - .25, -.25, h, x + .25, .25, h + .495, (.9, .75, .5)); [box('a', 'plain', x - .25, .25, h + e, x + .25, .262, h + e + .05, c) for e in (0, .445)]; [box('a', 'plain', x + e, .25, h + .05, x + e + .05, .262, h + .445, c) for e in (-.25, .20)]; label(ch, x * (-1 if TURN else 1), .27, h + .25, .42, c, font='Stencil', thick=.008)
piece('wk_blocks', blocks, BOTH)
def toyshelf():
    """a wall of toys the children no longer play with; they are the currency"""
    box('a', 'plain', -1.95, -.48, 0, 1.95, -.42, 2.3, (.08, .16, .24)); [box('a', 'plain', x - .03, -.46, 0, x + .03, .02, 2.3, CRM) for x in (-1.94, -.65, .65, 1.94)]; C = ((.36, .06, .05), (.42, .31, .07), (.07, .18, .30), (.11, .24, .09), (.38, .35, .28)); [box('a', 'plain', -1.95, -.46, h, 1.95, .04, h + .04, MUST) for h in (.06, .62, 1.18, 1.74, 2.28)]
    for h in (.10, .66, 1.22, 1.78):
        x = -1.84
        while x < 1.75:
            t = R.randrange(7); c = R.choice(C)
            if t == 0: F = lambda at, r: ball(at, r, (.26, .16, .08), 9, 7); F((x + .1, -.2, h + .11), .11); F((x + .1, -.16, h + .27), .085); [F((x + .1 + e, -.16, h + .345), .03) for e in (-.06, .06)]; x += .28
            elif t == 1: box('a', 'plain', x, -.32, h + .05, x + .34, -.10, h + .15, c); box('a', 'plain', x + .08, -.30, h + .15, x + .24, -.12, h + .23, CRM); [pipe('a', 'plain', [(x + e, -.095, h + .05), (x + e, -.075, h + .05)], .045, (.04, .04, .04), 9) for e in (.08, .27)]; x += .42
            elif t == 2: ball((x + .12, -.2, h + .12), .12, c, 12, 8); x += .30
            elif t == 3: [carton(x + .11, -.22, h + .07 * i, .24, .2, .065, R.choice(C)) for i in range(R.randrange(2, 6))]; x += .30
            elif t == 4: pipe('a', 'steel', [(x + .1, -.2, h), (x + .1, -.2, h + .22), (x + .1, -.2, h + .34)], [.07, .07, .005], c, 10); [face('a', 'plain', [(x + .1, -.2, h + .12), (x + .1 + .12 * math.cos(a), -.2 + .12 * math.sin(a), h), (x + .1 + .06 * math.cos(a), -.2 + .06 * math.sin(a), h)], MUST) for a in (.5, 2.6, 4.7)]; x += .26
            elif t == 5: [(pipe('a', 'plain', [(x + .05 + .09 * i, -.18, h), (x + .05 + .09 * i, -.18, h + .13)], [.03, .02], c, 7), ball((x + .05 + .09 * i, -.18, h + .155), .026, (.36, .25, .17), 6, 5)) for i in range(4)]; x += .42
            else: x += .25
piece('wk_toyshelf', toyshelf, BOTH)
def slide():
    """a slide and its tower"""
    for x in (-1.9, -1.0):
        for z in (-.45, .45): box('a', 'plain', x - .05, z - .05, 0, x + .05, z + .05, 2.5, (.36, .06, .05))
    box('a', 'plain', -1.95, -.5, 1.45, -.95, .5, 1.53, MUST); f = lambda u, v: (-.95 + 2.9 * u, (v - .5) * .8, .18 + 1.32 * (1 - u) ** 1.25 * (1 if u < .98 else .98) + .30 * abs(2 * v - 1) ** 3); grid('a', 'plain', f, 20, 10, (.07, .18, .30), .03); grid('a', 'plain', lambda u, v: (f(u, v)[0], f(u, v)[1], f(u, v)[2] - .04), 20, 10, (.05, .12, .2), .03)
    face('a', 'plain', [(-2.05, -.6, 2.45), (-.85, -.6, 2.45), (-.85, 0, 3.0), (-2.05, 0, 3.0)], (.11, .24, .09)); face('a', 'plain', [(-2.05, .6, 2.45), (-.85, .6, 2.45), (-.85, 0, 3.0), (-2.05, 0, 3.0)], (.13, .28, .10)); [box('a', 'plain', -1.9, .44, h, -1.0, .48, h + .05, CRM) for h in (1.75, 2.05)]; [pipe('a', 'plain', [(-1.96, -.35, .2 + .22 * i), (-1.96, .35, .2 + .22 * i)], .022, CRM, 6) for i in range(6)]; pipe('a', 'steel', [(1.6, -.3, 0), (1.6, -.3, .2)], .03, CHROM, 6); pipe('a', 'steel', [(1.6, .3, 0), (1.6, .3, .2)], .03, CHROM, 6)
piece('wk_slide', slide, BOTH)
def rocket():
    """a coin ride: three minutes in space for one Mark"""
    box('a', 'plain', -.75, -.45, 0, .75, .45, .22, TEAL); box('a', 'steel', -.78, -.48, .18, .78, .48, .24, CHROM); pipe('a', 'steel', [(0, 0, .2), (0, 0, .6)], .09, CHROM, 9); P = [(-1.0, 0, .75), (-.85, 0, .78), (-.3, 0, .9), (.35, 0, 1.05), (.8, 0, 1.16), (1.15, 0, 1.24)]; pipe('a', 'plain', P, [.14, .22, .32, .30, .18, .01], CRM, 18); pipe('a', 'plain', [(.72, 0, 1.14), (.8, 0, 1.16), (1.17, 0, 1.245)], [.205, .185, .012], (.38, .06, .05), 18)
    box('a', 'plain', -.35, -.2, 1.05, .2, .2, 1.24, (.05, .04, .04)); rbox(-.4, -.2, 1.0, -.22, .2, 1.5, (.20, .035, .06), .05); [face('a', 'plain', [(-.9, s * .15, .8), (-.35, s * .3, .92), (-.9, s * .72, .66), (-1.15, s * .72, .60)], (.38, .06, .05)) for s in (-1, 1)]; face('a', 'plain', [(-.95, 0, .95), (-.4, 0, 1.2), (-.95, 0, 1.5), (-1.15, 0, 1.45)], (.38, .06, .05)); [pipe('a', 'plain', [(-.1 + .4 * i, .30 - .02 * i, .97 + .08 * i), (-.1 + .4 * i, .325 - .02 * i, .97 + .08 * i)], .07, (.10, .20, .24), 12) for i in range(2)]; box('a', 'plain', .45, .46, .28, .72, .60, .78, ORNG); disc(.58, .61, .64, .05, CHROM)
piece('wk_rocket', rocket, BOTH)
def border():
    """the border of the toy department: building bricks up to a grown-up's hip, a boom made from a ladder, a bucket for the toll"""
    C = ((.36, .06, .05), (.42, .31, .07), (.07, .18, .30), (.11, .24, .09), (.38, .35, .28))
    for x0, x1 in ((-2.0, -.9), (.9, 2.0)):
        for j in range(5):
            x = x0 + (.0 if j % 2 else -.1)
            while x < x1 - .05: w = R.choice((.2, .4)); a, b = max(x, x0), min(x + w, x1); box('a', 'plain', a + .004, -.2, .19 * j, b - .004, .2, .19 * j + .185, R.choice(C), .05); [pipe('a', 'plain', [(a + .1 + .2 * q, z, .19 * (j + 1)), (a + .1 + .2 * q, z, .19 * (j + 1) + .035)], .05, C[0] if 0 else R.choice(C), 8) for q in range(int((b - a + .01) / .2)) for z in (-.1, .1)] if j == 4 else None; x += w
    pipe('a', 'plain', [(-.95, .0, 1.05), (1.0, .0, 1.12)], .03, (.42, .40, .33), 7); [pipe('a', 'plain', [(-.9 + .38 * i, 0, 1.052 + .014 * i), (-.72 + .38 * i, 0, 1.059 + .014 * i)], .032, (.38, .05, .04), 7) for i in range(5)]; pipe('a', 'steel', [(1.25, .45, 0), (1.25, .45, .30)], [.13, .17], (.08, .18, .30), 14); box('a', 'plain', -.5, -.02, 1.12, .5, .02, 1.46, CRM); label('TOLL', 0, .03, 1.34, .17, (.38, .05, .04), font='Stencil', thick=.003); label('1 TOY', 0, .03, 1.19, .12, INK, font='Stencil', thick=.003)
piece('wk_border', border, BOTH)
def trainset():
    """a table with a railway on it that still goes round"""
    box('a', 'wood', -1.4, -.9, .62, 1.4, .9, .72, OAK); legs((-1.25, 1.25), (-.75, .75), 0, .62, OAKD, .05, 'wood'); box('a', 'plain', -1.36, -.86, .715, 1.36, .86, .73, (.12, .18, .07)); Q = lambda t: (1.05 * math.copysign(abs(math.cos(t)) ** .7, math.cos(t)), .62 * math.copysign(abs(math.sin(t)) ** .7, math.sin(t)))
    for r in (-.035, .035): pipe('a', 'steel', [(Q(6.2832 * i / 60)[0] * (1 + r), Q(6.2832 * i / 60)[1] * (1 + r * 1.6), .75) for i in range(61)], .008, CHROM, 4)
    [beam('a', 'wood', (Q(6.2832 * i / 70)[0] * .94, Q(6.2832 * i / 70)[1] * .91, .738), (Q(6.2832 * i / 70)[0] * 1.06, Q(6.2832 * i / 70)[1] * 1.09, .738), .02, .01, OAKD) for i in range(70)]
    for k, c in enumerate(((.05, .05, .05), (.34, .06, .05), (.08, .20, .12), (.34, .06, .05))): t = 1.2 + .19 * k; x, z = Q(t); box('a', 'plain', x - .09, z - .05, .76, x + .09, z + .05, .87, c); k == 0 and pipe('a', 'plain', [(x - .05, z, .87), (x - .05, z, .94)], .02, c, 7)
    for x, z, c in ((-.5, -.1, CRM), (-.2, .2, (.34, .25, .16)), (.35, -.15, CRM), (.5, .15, (.36, .30, .20))): box('a', 'plain', x - .1, z - .08, .73, x + .1, z + .08, .86, c); face('a', 'plain', [(x - .12, z - .1, .86), (x + .12, z - .1, .86), (x + .12, z, .95), (x - .12, z, .95)], (.32, .08, .05)); face('a', 'plain', [(x - .12, z + .1, .86), (x + .12, z + .1, .86), (x + .12, z, .95), (x - .12, z, .95)], (.34, .09, .05))
    [pipe('a', 'plain', [(x, z, .73), (x, z, .9)], [.05, .003], (.05, .11, .05), 7) for x, z in [(R.uniform(-.8, .8), R.uniform(-.4, .4)) for _ in range(12)]]
piece('wk_trainset', trainset, BOTH)

# ---------------------------------------------------------------- radio and television: the adverts never stopped
def tvset(x, z, h, w, on, c=(.13, .075, .04)):
    d = w * .55; box('a', 'plain', x - w / 2, z - d, h, x + w / 2, z, h + w * .78, c, .12); rbox(x - w * .44, z - .03, h + w * .08, x + w * .28, z + .035, h + w * .70, GLOWC if on else (.04, .055, .052), .05, 'tv' if on else 'glass', 0); [pipe('a', 'plain', [(x + w * .38, z, h + w * q), (x + w * .38, z + .018, h + w * q)], w * .045, CHROM, 9) for q in (.62, .48)]; [box('a', 'plain', x + w * .32, z, h + w * (.10 + .05 * i), x + w * .45, z + .006, h + w * (.12 + .05 * i), INK) for i in range(5)]
def tvwall(v):
    """a wall of screens; some show the same smiling family that they have shown for a hundred and twenty-four years"""
    def b():
        box('a', 'plain', -1.98, -.5, 0, 1.98, .05, .35, MARBD); box('a', 'plain', -1.98, -.5, .35, 1.98, -.44, 3.4, (.10, .09, .085)); W = .76
        for j in range(4):
            for i in range(5): on = R.random() < (.60 if v == 'a' else .22); c = R.choice(((.13, .075, .04), (.05, .05, .05), (.34, .32, .26), (.36, .12, .03))); tvset(-1.58 + .79 * i, .0, .37 + .70 * j, W, on, c)
        box('a', 'steel', -2, -.5, 3.2, 2, .06, 3.32, CHROM)
        if v == 'b': [pipe('a', 'plain', [(x, .03, h), (x + .1, .2, h - .5), (x - .05, .14, h - 1.1)], .012, INK, 4) for x, h in ((-.7, 1.7), (.9, 2.3))]; rubbish(12, -1.6, .1, 1.6, .5, .05, (.10, .12, .12))
    return b
for v in 'ab': piece('wk_tvwall_' + v, tvwall(v), BOTH, LIT)
def tvstack():
    """a heap of sets at the edge of an aisle, and one of them on"""
    tvset(-.45, .25, 0, .85, False); tvset(.45, .28, 0, .80, True, (.34, .32, .26)); tvset(0, .22, .66, .78, True, (.36, .12, .03)); moved(lambda: tvset(0, 0, 0, .6, False), (0, 0, 25), (.15, .15, 1.28)); pipe('a', 'steel', [(.1, -.05, 1.75), (-.25, -.1, 2.2)], .006, CHROM, 4); pipe('a', 'steel', [(.1, -.05, 1.75), (.4, -.1, 2.15)], .006, CHROM, 4)
piece('wk_tvstack', tvstack, BOTH, LIT)
def showcase():
    """a counter of glass with the small things: watches, pocket radios, batteries like jewels"""
    box('a', 'plain', -1.45, -.40, 0, 1.45, .40, .42, WALN); box('a', 'plain', -1.43, -.38, .42, 1.43, .38, .44, (.34, .30, .22)); box('a', 'plain', -1.42, -.38, .70, 1.42, .30, .715, (.20, .22, .22)); [box('a', 'steel', x - .012, z - .012, .42, x + .012, z + .012, .98, CHROM) for x in (-1.44, 0, 1.44) for z in (-.39, .39)]; box('a', 'pane', -1.44, .385, .44, 1.44, .392, .96, (.18, .25, .25)); box('a', 'pane', -1.45, -.40, .97, 1.45, .40, .985, (.18, .25, .25)); [pipe('a', 'steel', [(-1.45, z, .985), (1.45, z, .985)], .014, CHROM, 5) for z in (-.40, .40)]
    for h in (.445, .72):
        for i in range(10):
            x, t = -1.25 + .27 * i, R.randrange(4)
            if t == 0: box('a', 'plain', x, .0, h, x + .15, .08, h + .10, R.choice((ORNG, CRM, TEAL))); disc(x + .05, .085, h + .05, .03, INK)
            elif t == 1: [pipe('a', 'brass', [(x + .05 * k, .1, h), (x + .05 * k, .1, h + .07)], .018, (GOLD, (.10, .10, .10))[k % 2], 7) for k in range(3)]
            elif t == 2: torus('a', 'brass', (x + .06, .1, h + .045), .035, .01, GOLD, 1, 12, 4)
    box('a', 'plain', .5, -.25, .985, 1.05, .15, 1.22, (.27, .26, .22)); [box('a', 'plain', .56 + .09 * k, .0, 1.22, .62 + .09 * k, .10, 1.245, CRM) for k in range(5)]; box('a', 'plain', .6, -.2, 1.22, .95, -.12, 1.42, TEAL)
piece('wk_showcase', showcase, BOTH)
def radios():
    """radio sets with green eyes, three of them listening"""
    box('a', 'wood', -1.95, -.48, 0, 1.95, -.44, 2.2, WALN); [box('a', 'wood', -1.95, -.46, h, 1.95, .0, h + .04, WALN) for h in (.1, .68, 1.26, 1.84)]; [box('a', 'wood', x - .02, -.46, 0, x + .02, .0, 2.2, WALN) for x in (-1.94, 0, 1.94)]
    for h in (.14, .72, 1.30):
        for i in range(5):
            if R.random() < .2: continue
            x = -1.58 + .79 * i; w = R.uniform(.25, .31); c = R.choice(((.20, .10, .05), (.34, .31, .25), (.34, .11, .03), (.06, .14, .13))); rbox(x - w, -.38, h, x + w, -.04, h + .36, c, .06); box('a', 'plain', x - w * .8, -.045, h + .12, x + w * .8, -.03, h + .32, (.30, .25, .15)); [box('a', 'plain', x - w * .75 + .05 * k, -.032, h + .13, x - w * .75 + .05 * k + .012, -.026, h + .31, (.12, .09, .05)) for k in range(int(w * 1.5 / .05))]; [pipe('a', 'plain', [(x + s * w * .7, -.04, h + .06), (x + s * w * .7, -.005, h + .06)], .032, CRM, 10) for s in (-1, 1)]; ball((x, -.03, h + .06), .024, GLOWC, 8, 6, mat='nt' if R.random() < .35 else 'plain')
    for i in range(9): x = -1.6 + .4 * i; R.random() < .6 and box('a', 'plain', x, -.35, 1.88, x + .3, -.1, 1.88 + R.uniform(.1, .25), R.choice((CRM, ORNG, TEAL)))
piece('wk_radios', radios, BOTH, LIT)
def viewers():
    """two rows of chairs before a screen, worn to the shape of those who sit there"""
    for x in (-.9, 0, .9):
        for z in (-.5, .5): c = R.choice((ORNG, MUST, TEAL)); rbox(x - .30, z - .25, .34, x + .30, z + .28, .48, c, .06); rbox(x - .30, z + .18, .40, x + .30, z + .32, .92, c, .06); legs((x - .22, x + .22), (z - .16, z + .2), 0, .34)
piece('wk_viewers', viewers, BOTH)
def servo():
    """a demonstration model of the household servant: it bows when one pays"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .10), (0, 0, .22)], [.38, .42, .30], CHROM, 20); pipe('a', 'plain', [(0, 0, .2), (0, 0, .5), (0, 0, 1.0), (0, 0, 1.25)], [.22, .30, .34, .20], CRM, 20); pipe('a', 'plain', [(0, 0, 1.25), (0, 0, 1.33)], .09, CHROM, 10); ball((0, 0, 1.52), .22, CRM, 18, 12, (1.1, .95, .9)); pipe('a', 'nt', [(-.13, .17, 1.55), (0, .215, 1.55), (.13, .17, 1.55)], .035, GLOWC, 7); [pipe('a', 'plain', [(s * .32, 0, 1.1), (s * .46, .1, .85), (s * .38, .38, .82)], [.06, .05, .04], ORNG, 9) for s in (-1, 1)]; box('a', 'steel', -.42, .36, .80, .42, .62, .82, CHROM); pipe('a', 'glass', [(0, .5, .82), (0, .5, .96)], .04, (.3, .33, .30), 9); box('a', 'plain', -.14, .30, .85, .14, .325, 1.05, TEAL); label('SERVO', 0, .33, .95, .09, CRM, thick=.003); torus('a', 'plain', (0, 0, 1.02), .335, .018, ORNG, 2, 24, 5)
piece('wk_servo', servo, BOTH, LIT)
def studio():
    """the desk of the announcer: a microphone, two tape machines, and the chair of Irmgard Voss"""
    box('a', 'plain', -1.6, -.35, 0, 1.6, .25, .68, WALN); box('a', 'plain', -1.66, -.40, .68, 1.66, .30, .74, CRM); face('a', 'plain', [(-1.5, .1, .745), (.2, .1, .745), (.2, -.36, .98), (-1.5, -.36, .98)], (.10, .105, .11)); [pipe('a', 'plain', [(-1.35 + .14 * i, -.02 - .1 * j, .81 + .05 * j), (-1.35 + .14 * i, -.01 - .1 * j, .84 + .05 * j)], .03, R.choice((CRM, ORNG, TEAL)), 8) for i in range(11) for j in range(3)]; ball((.1, -.2, .91), .028, GLOWC, 8, 6, mat='nr')
    for x in (.62, 1.22): box('a', 'plain', x - .28, -.36, .74, x + .28, .05, 1.34, (.22, .22, .20)); [(torus('a', 'steel', (x + e, .07, 1.16), .10, .016, CHROM, 1, 18, 5), pipe('a', 'plain', [(x + e, .055, 1.16), (x + e, .075, 1.16)], .075, (.14, .08, .05), 14)) for e in (-.13, .13)]; box('a', 'plain', x - .14, .05, .86, x + .14, .065, .96, (.36, .33, .22))
    pipe('a', 'steel', [(-.4, .15, .74), (-.4, .15, .76), (-.4, .12, 1.05), (-.4, .22, 1.18)], [.10, .02, .012, .012], CHROM, 9); pipe('a', 'plain', [(-.4, .20, 1.14), (-.4, .26, 1.24)], [.05, .05], CHROM, 12); box('a', 'plain', -.9, .262, .30, .9, .27, .52, (.38, .05, .03)); label('ON AIR', 0, .275, .41, .18, CRM, thick=.004)
    pipe('a', 'steel', [(-.4, .85, 0), (-.4, .85, .03), (-.4, .85, .42)], [.26, .22, .03], CHROM, 14); rbox(-.64, .62, .42, -.16, 1.08, .52, (.28, .05, .05), .05); rbox(-.64, 1.02, .5, -.16, 1.12, .98, (.28, .05, .05), .05)
piece('wk_studio', studio, BOTH, LIT)
def tapes():
    """every sentence she ever said, in tins"""
    box('a', 'steel', -1.95, -.45, 0, 1.95, -.41, 2.3, (.16, .17, .16)); [box('a', 'steel', -1.95, -.43, h, 1.95, -.02, h + .03, CHROM) for h in (.08, .50, .92, 1.34, 1.76, 2.18)]; [box('a', 'steel', x - .02, -.44, 0, x + .02, -.02, 2.3, CHROM) for x in (-1.94, -.65, .65, 1.94)]
    for h in (.11, .53, .95, 1.37, 1.79):
        x = -1.88
        while x < 1.85:
            if R.random() < .88: pipe('a', 'steel', [(x, -.24, h + .18), (x + .032, -.24, h + .18)], .175, tone((.33, .33, .30), .15), 16); box('a', 'plain', x + .004, -.068, h + .12, x + .03, -.060, h + .24, R.choice((CRM, CRM, ORNG)))
            x += .040
piece('wk_tapes', tapes, BOTH)
def hausmeister():
    """the building itself: the control that runs doors, lamps, gates and the voice. It asks for the stock every night"""
    box('a', 'steel', -2.4, -.55, 0, 2.4, .25, .16, IRON)
    for i in range(6):
        x = -2.0 + .8 * i; box('a', 'plain', x - .39, -.5, .16, x + .39, .18, 2.5, (.28, .30, .28) if i % 2 else (.24, .26, .25), .03); [box('a', 'plain', x - .33, .18, h, x + .33, .19, h + .02, INK) for h in (.3, .34, .38, .42)]
        if i in (0, 3, 4): [(torus('a', 'steel', (x, .21, h), .22, .025, CHROM, 1, 24, 5), pipe('a', 'plain', [(x, .18, h), (x, .205, h)], .19, (.13, .08, .05), 20)) for h in (2.1, 1.5)]; box('a', 'plain', x - .1, .18, 1.74, x + .1, .22, 1.84, CHROM)
        else:
            for j in range(9):
                for k in range(8): box('a', R.choice(('nr', 'ny', 'nt', 'plain', 'plain', 'plain')), x - .30 + .077 * k, .18, 1.25 + .12 * j, x - .262 + .077 * k, .192, 1.29 + .12 * j, GLOWC if R.random() < .5 else (.10, .09, .08))
        box('a', 'plain', x - .28, .18, .62, x + .28, .195, 1.0, (.36, .34, .27) if i == 2 else (.14, .15, .14))
    box('a', 'plain', -2.4, -.55, 2.5, 2.4, .28, 2.85, TEAL); label('HAUSMEISTER', 0, .30, 2.68, .27, CRM, thick=.008, space=1.35); box('a', 'plain', -.95, .2, .68, .15, .62, .74, CHROM); [box('a', 'plain', -.85 + .09 * i, .30 + .09 * j, .74, -.78 + .09 * i, .37 + .09 * j, .765, CRM) for i in range(10) for j in range(3)]; rbox(-.72, .19, .98, -.06, .24, 1.42, GLOWC, .04, 'nt', 0); papers(20, -2.0, .4, 1.8, 1.3, .01); face('a', 'plain', [(.4, .20, .9), (.75, .20, .9), (.8, .6, .02), (.42, .6, .02)], PAPER)
piece('wk_haus', hausmeister, BOTH, LIT)

# ---------------------------------------------------------------- the garden centre: glass, and what has grown through it
LEAVES = ((.085, .150, .040), (.060, .115, .032), (.110, .170, .045), (.045, .090, .030), (.150, .175, .050), (.075, .135, .050))
def leaf(q, a, u, l, c=None, wide=.36, droop=.5):
    """one leaf with a rib: q where it is fixed, a the way it points, u how steeply it rises, l its length. Heart-shaped, folded along the rib, the tip hangs"""
    c = tone(c or R.choice(LEAVES), .22); ca, sa = math.cos(a), math.sin(a); n = 6; X = []; x = z = 0.0; e = u
    for i in range(n + 1): X.append((x, z, e)); x += l / n * math.cos(e); z += l / n * math.sin(e); e -= droop * (.35 + .9 * i / n) * 2.2 / n
    W = [0, .78, 1.0, .93, .70, .38, 0]; tw = R.uniform(-.25, .25); at = lambda i, s, up=0.0: (q[0] + X[i][0] * ca - s * W[i] * wide * l * sa, q[1] + X[i][0] * sa + s * W[i] * wide * l * ca, q[2] + X[i][1] + (abs(s) * .30 + s * tw - s * s * .16) * W[i] * wide * l + up)
    for i in range(n):
        for s in (-1, 1):
            k = .90 + .16 * (i % 2) + (.06 if s > 0 else -.04); d = tuple(v * k for v in c); face('a', 'plain', [at(i, 0), at(i + 1, 0), at(i + 1, .55 * s), at(i, .55 * s)], d); e_ = tuple(v * k * .86 for v in c) if R.random() > .07 else tone((.24, .17, .06), .2); face('a', 'plain', [at(i, .55 * s), at(i + 1, .55 * s), at(i + 1, s), at(i, s)], e_)
    pipe('a', 'plain', [at(i, 0, .003) for i in range(n)], [.016 * l, .012 * l, .010 * l, .008 * l, .006 * l, .003 * l], tuple(min(.5, v * 1.9) for v in c), 4)
def stem(P, r, c=(.15, .125, .075), ribs=7, seed=0.0, moss=.0):
    """a stem with bark: ridges that wind round it, knots, and moss on the side away from the light"""
    n = len(P) - 1; r = r if isinstance(r, (list, tuple)) else [r] * (n + 1)
    def f(u, v):
        t = min(n - 1e-6, v * n); i = int(t); w = t - i; p = Vector(P[i]).lerp(Vector(P[i + 1]), w); q = (Vector(P[i + 1]) - Vector(P[i])).normalized(); s = q.cross(Vector((0.0, 1.0, .02))).normalized(); o = s.cross(q); a = 6.2832 * u; h = v * n * .5
        k = (r[i] + (r[i + 1] - r[i]) * w) * (1 + .11 * abs(math.sin(a * ribs * .5 + h * 1.3 + seed)) + .07 * math.sin(a * 3 + h * 5 + seed * 2) + .05 * math.sin(a * 13 + h * 9 + seed)); return tuple(p + (s * math.cos(a) + o * math.sin(a)) * k)
    grid('a', 'wood', f, 30, max(6, n * 4), c, .22)
def vine(P, r, c=LEAFD, leaves=14, s=.14):
    """a shoot with its leaves; they stand on short stalks"""
    pipe('a', 'plain', P, r, c, 7)
    for _ in range(leaves):
        i = R.randrange(len(P) - 1); t = R.random(); q = [P[i][k] + (P[i + 1][k] - P[i][k]) * t for k in range(3)]; a, u = R.uniform(0, 6.28), R.uniform(.0, .8); l = .3 * s; e = (q[0] + l * math.cos(a), q[1] + l * math.sin(a), q[2] + l * .5); pipe('a', 'plain', [tuple(q), e], .006 + .01 * s, c, 4); leaf(e, a, u - .35, s * R.uniform(.7, 1.25), droop=R.uniform(.35, .8))
def glasshouse(v):
    """the rear wall of the glasshouse, six metres and a half high, and the start of its roof"""
    def b():
        z = -.40; G = (.20, .27, .24); box('a', 'plain', -2, -.5, 0, 2, z + .06, .6, CONC, .05); box('a', 'plain', -2.01, -.51, .6, 2.01, z + .09, .68, (.33, .32, .28)); S = (.30, .33, .30)
        for i in range(5): x = -1.97 + .985 * i; box('a', 'steel', x - .035, z - .05, .68, x + .035, z + .05, 6.0, S); pipe('a', 'steel', [(x, z, 5.95), (x, z + .5, 6.5)], .035, S, 6)
        for h in (1.95, 3.3, 4.65, 5.95): box('a', 'steel', -2, z - .03, h, 2, z + .03, h + .06, S)
        pipe('a', 'steel', [(-2, z + .5, 6.5), (2, z + .5, 6.5)], .03, S, 6)
        for i in range(4):
            for j in range(4):
                x0, h0 = -1.93 + .985 * i, (.68, 2.01, 3.36, 4.71)[j]; h1 = (1.95, 3.3, 4.65, 5.95)[j]; t = R.random()
                if t < .62: box('a', 'pane', x0, z - .01, h0, x0 + .915, z, h1, tone(G, .12), .1)
                elif t < .85: P = [(x0, h0), (x0 + .915, h0), (x0 + .915, h0 + R.uniform(.1, .6)), (x0 + R.uniform(.5, .8), h0 + R.uniform(.05, .3)), (x0 + R.uniform(.2, .4), h0 + R.uniform(.4, 1.0)), (x0, h0 + R.uniform(.2, 1.1))]; face('a', 'pane', [(a, z, c) for a, c in P], G)
        for _ in range(9 if v == 'a' else 16):
            x = R.uniform(-1.9, 1.9); P = [(x, z + .12, 0)]; 
            while P[-1][2] < (4.5 if v == 'a' else 6.2) * R.uniform(.5, 1): P.append((max(-1.95, min(1.95, P[-1][0] + R.uniform(-.35, .35))), z + R.uniform(.08, .26), P[-1][2] + R.uniform(.3, .55)))
            vine(P, [max(.008, .035 * (1 - i / len(P))) for i in range(len(P))], LEAFD, 20 + 5 * len(P), .22)
    return b
for v in 'ab': piece('wk_glass_' + v, glasshouse(v), BOTH)
def trunk():
    """what was sold as a balcony plant in 2073: five stems that wind round each other, roots that have lifted the floor, leaves as long as an arm. It went through the roof about 2110"""
    B = ((.155, .130, .080), (.125, .110, .065), (.170, .140, .085), (.120, .115, .060), (.145, .120, .075))
    for i in range(5):
        a = i * 1.2566; P = [(.8 * math.cos(a + .25), .8 * math.sin(a + .25), .10), (.60 * math.cos(a + .45), .60 * math.sin(a + .45), .42), (.40 * math.cos(a + .8), .40 * math.sin(a + .8), 1.4), (.31 * math.cos(a + 1.9), .31 * math.sin(a + 1.9), 2.8), (.27 * math.cos(a + 3.0), .27 * math.sin(a + 3.0), 4.3), (.31 * math.cos(a + 4.0), .31 * math.sin(a + 4.0), 5.7), (.62 * math.cos(a + 4.6), .62 * math.sin(a + 4.6), 6.9 + .2 * (i % 3)), (1.1 * math.cos(a + 4.9), 1.1 * math.sin(a + 4.9), 7.5 + .25 * (i % 3))]
        sm = lambda k, t, j: .5 * (2 * P[k][j] + (P[k + 1][j] - P[max(0, k - 1)][j]) * t + (2 * P[max(0, k - 1)][j] - 5 * P[k][j] + 4 * P[k + 1][j] - P[min(7, k + 2)][j]) * t * t + (-P[max(0, k - 1)][j] + 3 * P[k][j] - 3 * P[k + 1][j] + P[min(7, k + 2)][j]) * t ** 3)
        Q = [tuple(sm(k, t / 5, j) for j in range(3)) for k in range(7) for t in range(5)] + [P[-1]]; n = len(Q); stem(Q, [(.07 + .19 * max(0.0, 1 - abs(k / (n - 1) - .22)) ** 1.3) * (1 if k < n - 9 else ((n - 1 - k) / 9) ** .6 + .06) for k in range(n)], B[i], 7 + i % 3, i * 1.7)
        for d, l in ((-.30, 1.5), (.22, 1.9), (.62, 1.25)): b = a + d; stem([(.72 * math.cos(b), .72 * math.sin(b), .30), (.95 * math.cos(b + .05), .95 * math.sin(b + .05), .15), (.6 * l * math.cos(b + .1) + .3 * math.cos(b), .6 * l * math.sin(b + .1) + .3 * math.sin(b), .07), (l * math.cos(b + .22), l * math.sin(b + .22), .02), (l * 1.15 * math.cos(b + .34), l * 1.15 * math.sin(b + .34), -.03)], [.15, .11, .075, .045, .015], B[(i + 1) % 5], 5, i + d)
        for _ in range(9): k = R.randrange(n - 12, n - 1); leaf(Q[k], R.uniform(0, 6.28), R.uniform(-.1, .9), R.uniform(.55, .95), droop=R.uniform(.5, .9))
        for _ in range(26): k = R.randrange(6, n - 4); b = R.uniform(0, 6.28); leaf((Q[k][0] + .16 * math.cos(b), Q[k][1] + .16 * math.sin(b), Q[k][2]), b, R.uniform(-.2, .8), R.uniform(.28, .62), droop=R.uniform(.4, .9))
    for i in range(17):
        a, h = i * 2.4 + R.uniform(-.3, .3), 1.5 + 5.0 * i / 17 + R.uniform(-.2, .2); l = R.uniform(.9, 1.9) * (1.1 - .3 * i / 17); P = [(.3 * math.cos(a), .3 * math.sin(a), h), (l * .35 * math.cos(a), l * .35 * math.sin(a), h + .22), (l * .7 * math.cos(a + .08), l * .7 * math.sin(a + .08), h + .20), (l * math.cos(a + .2), l * math.sin(a + .2), h - .2), (l * 1.08 * math.cos(a + .3), l * 1.08 * math.sin(a + .3), h - .75), (l * 1.05 * math.cos(a + .34), l * 1.05 * math.sin(a + .34), h - 1.15)]; vine(P, [.055, .045, .035, .026, .018, .008], (.085, .095, .045), 30, .44)
    for _ in range(7):
        a, h = R.uniform(0, 6.28), R.uniform(1.6, 4.5); x, z = .78 * math.cos(a), .78 * math.sin(a); pipe('a', 'plain', [(.3 * math.cos(a), .3 * math.sin(a), h + .45), (x * .8, z * .8, h + .46), (x, z, h + .2)], [.03, .022, .02], LEAFD, 6)
        grid('a', 'plain', lambda u, v: (x + (.15 * max(0.0, math.sin(3.14 * v)) ** .8 * (1 + .09 * abs(math.sin(u * 6.2832 * 3)))) * math.cos(6.2832 * u), z + (.15 * max(0.0, math.sin(3.14 * v)) ** .8 * (1 + .09 * abs(math.sin(u * 6.2832 * 3)))) * math.sin(6.2832 * u), h + .22 - .46 * v), 24, 12, MEAT, .22); [leaf((x, z, h + .21), a + 1.256 * j, -.3, .16, LEAFD) for j in range(5)]
piece('wk_trunk', trunk)
def snapplant(k):
    """one of the plants Florian feeds: closed (a), open (b), fed (c)"""
    def b():
        for i in range(9): a = i * .698; l = R.uniform(.55, .95); q = lambda t, e: (l * t * math.cos(a) - e * .16 * math.sin(3.14 * min(1, t + .1)) * math.sin(a), l * t * math.sin(a) + e * .16 * math.sin(3.14 * min(1, t + .1)) * math.cos(a), .05 + .28 * math.sin(t * 2.6)); [face('a', 'plain', [q(j / 6, 0), q(j / 6, e), q((j + 1) / 6, e), q((j + 1) / 6, 0)], tone(LEAF, .25)) for j in range(6) for e in (-1, 1)]
        P = [(0, 0, 0), (-.10, -.05, .45), (.02, -.05, .95), (.05, .10, 1.28)]; pipe('a', 'plain', P, [.10, .075, .07, .09], LEAF, 10); op = dict(a=14, b=58, c=26)[k]; cx, cz, ch = .05, .12, 1.34
        for s in (-1, 1):
            A = math.radians(s * op); ca, sa = math.cos(A), math.sin(A)
            def f(u, v, off=0.0):
                r, t = v, 6.2832 * u; x, y = .40 * r * math.cos(t), .46 + .46 * r * math.sin(t); dome = (.20 - off) * (1 - r * r) * s; return (cx + x, cz + y * ca - dome * sa * s * s, ch + y * sa + dome * ca)
            grid('a', 'plain', lambda u, v: f(u, v), 26, 7, LEAF, .15); grid('a', 'plain', lambda u, v: f(u, v, .05), 26, 7, MEAT, .12)
            for i in range(22):
                t = 6.2832 * i / 22
                if math.sin(t) < -.55: continue
                p = f(i / 22, 1.0); d = Vector((.10 * math.cos(t), .12 * math.sin(t) * ca, -s * .17)); pipe('a', 'plain', [p, tuple(Vector(p) + d)], [.016, .003], (.40, .38, .22), 5)
        if k == 'c': pipe('a', 'plain', [(cx - .05, cz + .55, ch), (cx - .05, cz + .95, ch - .10), (cx - .02, cz + 1.12, ch - .35)], [.06, .05, .03], (.20, .15, .10), 8); box('a', 'plain', cx - .10, cz + 1.05, ch - .50, cx + .05, cz + 1.25, ch - .36, (.06, .05, .045))
        if k == 'b': [pipe('a', 'glass', [(cx + x, cz + .7, ch - .05), (cx + x, cz + .74, ch - .35)], [.014, .004], (.28, .30, .16), 5) for x in (-.15, .1)]
    return b
for k in 'abc': piece('wk_snap_' + k, snapplant(k), BOTH)
def plants(v):
    """a table of pots: seedlings that are watched day and night, and some that watch back"""
    def b():
        [box('a', 'wood', -1.9, -.55 + .22 * i, .74, 1.9, -.35 + .22 * i, .78, tone(OAK, .2)) for i in range(5)]; legs((-1.8, 0, 1.8), (-.48, .48), 0, .74, (.26, .28, .25), .025); [pipe('a', 'steel', [(-1.8, z, .25), (1.8, z, .25)], .016, (.26, .28, .25), 5) for z in (-.48, .48)]
        for i in range(9):
            for j in range(3):
                if R.random() < .16: continue
                x, z = -1.68 + .42 * i, -.36 + .35 * j; r = .09; pipe('a', 'plain', [(x, z, .78), (x, z, .93)], [r * .75, r], tone((.28, .12, .06), .15), 10); pipe('a', 'plain', [(x, z, .925), (x, z, .93)], r * .9, (.06, .045, .03), 10); t = R.random()
                if t < .3: [pipe('a', 'plain', [(x, z, .93), (x + .1 * math.cos(a), z + .1 * math.sin(a), 1.05), (x + .17 * math.cos(a), z + .17 * math.sin(a), 1.0)], [.01, .02, .003], LEAF, 4) for a in [q * 1.047 for q in range(6)]]
                elif t < .6: vine([(x, z, .93), (x + .02, z, 1.1), (x - .03, z + .02, 1.25 + R.uniform(0, .2))], .008, LEAF, 12, .13); R.random() < .5 and ball((x, z, 1.2), .035, (.38, .08, .05), 7, 5)
                elif t < .8 and v == 'b': pipe('a', 'plain', [(x, z, .93), (x, z + .02, 1.12)], .012, LEAF, 5); [ball((x, z + .05, 1.15 + s * .022), .055, MEAT if s < 0 else LEAF, 9, 6, (1, 1, .35)) for s in (-1, 1)]
                else: [face('a', 'plain', [(x, z, .93), (x + .05 * math.cos(a + .4), z + .05 * math.sin(a + .4), 1.05), (x + .03 * math.cos(a), z + .03 * math.sin(a), 1.28), (x + .05 * math.cos(a - .4), z + .05 * math.sin(a - .4), 1.05)], tone(LEAFD, .4)) for a in [q * .9 for q in range(7)]]
        [pipe('a', 'plain', [(x, .1, 0), (x, .1, .24)], [.13, .17], (.28, .12, .06), 12) for x in (-1.2, .3, .75)]
    return b
for v in 'ab': piece('wk_plants_' + v, plants(v), BOTH)
def gnomes():
    """garden gnomes, arranged. They were arranged differently yesterday"""
    for i, (x, z, s, c) in enumerate(((-.9, .1, 1.0, (.36, .05, .04)), (-.45, -.25, 1.15, (.07, .16, .28)), (0, .15, .95, (.36, .05, .04)), (.42, -.2, 1.1, (.10, .22, .08)), (.9, .05, 1.0, (.38, .27, .06)), (.05, -.5, 1.2, (.36, .05, .04)))):
        pipe('a', 'plain', [(x, z, 0), (x, z, .05), (x, z, .22 * s), (x, z, .32 * s)], [.10 * s, .13 * s, .12 * s, .07 * s], R.choice(((.08, .15, .24), (.12, .18, .08), (.26, .15, .07))), 12); ball((x, z, .38 * s), .085 * s, (.40, .26, .18), 10, 8); pipe('a', 'plain', [(x, z + .02, .41 * s), (x, z, .46 * s), (x + .01, z - .02, .68 * s)], [.095 * s, .085 * s, .004], c, 12); ball((x, z + .075 * s, .31 * s), .075 * s, (.44, .42, .37), 9, 7, (.9, .6, 1.3)); ball((x, z + .088 * s, .385 * s), .02, (.42, .20, .15), 6, 5); [ball((x + e * s, z + .078 * s, .41 * s), .010, INK, 5, 4) for e in (-.03, .03)]
piece('wk_gnomes', gnomes, BOTH)
def gnome(): globals().__setitem__('_', 0); x = z = 0; s = 1.15; pipe('a', 'plain', [(x, z, 0), (x, z, .05), (x, z, .22 * s), (x, z, .32 * s)], [.10 * s, .13 * s, .12 * s, .07 * s], (.08, .15, .24), 12); ball((x, z, .38 * s), .085 * s, (.40, .26, .18), 10, 8); pipe('a', 'plain', [(x, z + .02, .41 * s), (x, z, .46 * s), (x + .01, z - .02, .68 * s)], [.095 * s, .085 * s, .004], (.36, .05, .04), 12); ball((x, z + .075 * s, .31 * s), .075 * s, (.44, .42, .37), 9, 7, (.9, .6, 1.3)); ball((x, z + .088 * s, .385 * s), .02, (.42, .20, .15), 6, 5); [ball((x + e * s, z + .078 * s, .41 * s), .010, INK, 5, 4) for e in (-.03, .03)]
piece('wk_gnome', gnome, BOTH)
def soil():
    """bags of soil on a pallet; one bag moves now and then"""
    [beam('a', 'wood', (-.9, -.5 + .2 * i, .12), (.9, -.5 + .2 * i, .12), .12, .025, tone(OAK, .2)) for i in range(6)]; [beam('a', 'wood', (x, -.55, .06), (x, .55, .06), .1, .1, OAKD) for x in (-.8, 0, .8)]
    for j in range(5):
        for a in range(2):
            for b_ in range(2): (j == 4 and R.random() < .5) or (rbox(-.88 + .9 * a, -.52 + .53 * b_, .13 + .17 * j, -.02 + .9 * a, .0 + .53 * b_, .31 + .17 * j, tone((.10, .20, .08) if (a + j) % 3 else (.34, .30, .20), .08), .08), b_ == 1 and box('a', 'plain', -.60 + .9 * a, .532, .17 + .17 * j, -.30 + .9 * a, .537, .27 + .17 * j, CRM))
    heap(1.1, .35, .35, .18, (.06, .045, .03)) if 0 else [ball((1.05 + .1 * math.cos(q), .42 + .1 * math.sin(q), .02), .14, (.055, .042, .03), 9, 6, (1.2, 1, .7)) for q in range(5)]
piece('wk_soil', soil, BOTH)
def shed():
    """Florian's shed: a show model with a bed in it"""
    W, D, H_ = 1.9, 1.4, 2.1
    for a, b_, hole in (((-W, -D), (W, -D), ()), ((-W, -D), (-W, D), ()), ((W, -D), (W, D), ()), ((-W, D), (W, D), ([2.3, 3.2, 0, 1.9], [.5, 1.4, 1.0, 1.7]))): wall('a', 'wood', a, b_, 0, H_, OAK, hole, .16)
    face('a', 'plain', [(-W - .15, D + .2, H_ - .08), (W + .15, D + .2, H_ - .08), (W + .15, 0, H_ + .75), (-W - .15, 0, H_ + .75)], (.09, .11, .085)); face('a', 'plain', [(-W - .15, -D - .2, H_ - .08), (W + .15, -D - .2, H_ - .08), (W + .15, 0, H_ + .75), (-W - .15, 0, H_ + .75)], (.08, .10, .08)); [face('a', 'wood', [(s * W, -D, H_), (s * W, D, H_), (s * W, 0, H_ + .70)], OAK) for s in (-1, 1)]
    box('a', 'plain', .42, D - .03, .02, 1.28, D - .01, 1.9, (.02, .018, .015)); box('a', 'glass', -1.4, D + .01, 1.0, -.5, D + .02, 1.7, (.08, .10, .07)); framed(-1.45, -.45, .95, 1.75, D + .03, CRM, .05, .05, 'wood'); framed(.38, 1.32, 0, 1.95, D + .03, CRM, .05, .05, 'wood'); label('SHOW MODEL', 0, D + .09, 2.02, .14, INK, thick=.003)
    for _ in range(5): x = R.uniform(-1.8, 1.9); P = [(x, D + .1, 0)] + [(x + R.uniform(-.2, .2), D + R.uniform(.06, .2), .5 * i) for i in range(1, 5)]; vine(P, .014, LEAFD, 16, .16)
    [pipe('a', 'wood', [(W + .08, .3 + .2 * i, 0), (W + .02, .25 + .2 * i, 1.4)], .016, OAKD, 6) for i in range(3)]
piece('wk_shed', shed)

# ---------------------------------------------------------------- the deck below: where the cars wait for their owners
def deckpillar(n, c):
    def b():
        box('a', 'plain', -.35, -.35, 0, .35, .35, 3.2, CONC, .03); box('a', 'plain', -.355, -.355, .9, .355, .355, 1.9, c, .03); [face('a', 'plain', [(-.357 + .18 * i, .357, .15), (-.267 + .18 * i, .357, .15), (-.177 + .18 * i, .357, .55), (-.267 + .18 * i, .357, .55)], (.42, .32, .05)) for i in range(3)]
        global TURN; old = TURN
        for t in (False, True): TURN = t; label(n, 0, .36, 1.4, .62, CRM, font='Stencil', thick=.004)
        TURN = old
    return b
for n, c in (('A', TEAL), ('B', ORNG), ('C', (.10, .14, .28)), ('D', AVOC)): piece('wk_deck_' + n.lower(), deckpillar(n, c))
def barrier():
    """boom and ticket machine: PLEASE TAKE A TICKET"""
    box('a', 'plain', -1.9, -.30, 0, 1.9, .30, .14, CONC); box('a', 'plain', -1.75, -.22, .14, -1.25, .22, 1.15, (.42, .31, .05)); pipe('a', 'plain', [(-1.5, .25, .98), (2.6, .25, 1.12)], .045, CRM, 8); [pipe('a', 'plain', [(-1.2 + .62 * i, .25, .99 + .021 * i), (-.9 + .62 * i, .25, 1.0 + .021 * i)], .047, (.38, .05, .04), 8) for i in range(6)]; box('a', 'plain', .9, -.2, .14, 1.4, .18, 1.4, TEAL); box('a', 'plain', .97, .18, .95, 1.33, .19, 1.25, (.05, .07, .05)); box('a', 'plain', 1.05, .18, .72, 1.25, .195, .76, INK); face('a', 'plain', [(1.07, .19, .74), (1.22, .19, .74), (1.24, .32, .68), (1.09, .32, .68)], PAPER); label('TICKET', 1.15, .195, .56, .11, CRM, thick=.003) if not TURN else label('TICKET', 1.15, .195, .56, .11, CRM, thick=.003); ball((1.15, .0, 1.45), .06, GLOWC, 10, 7, mat='nr')
piece('wk_barrier', barrier, BOTH, LIT)
def valetbooth():
    """the booth of the Valets; a hundred and ninety keys on hooks, and each of them knows its car"""
    box('a', 'plain', -1.4, -1.0, 0, 1.4, 1.0, .12, CONC); box('a', 'plain', -1.35, -.95, .12, 1.35, -.88, 2.4, (.34, .31, .24)); box('a', 'plain', -1.35, -.95, .12, -1.28, .95, 2.4, (.34, .31, .24)); box('a', 'plain', -1.35, .88, .12, 1.35, .95, 1.05, ORNG); box('a', 'plain', 1.28, -.95, .12, 1.35, .2, 1.05, ORNG); [box('a', 'steel', x - .03, z - .03, 1.05, x + .03, z + .03, 2.4, CHROM) for x, z in ((1.31, .91), (-.1, .91), (1.31, .2))]; box('a', 'plain', -1.5, -1.1, 2.4, 1.5, 1.1, 2.55, CRM); box('a', 'plain', -1.0, 1.1, 2.42, 1.0, 1.14, 2.85, TEAL); label('VALET', 0, 1.16, 2.64, .34, CRM, thick=.01, space=1.2); box('a', 'plain', -1.3, .6, 1.05, 1.3, 1.02, 1.10, WALN)
    for i in range(16):
        for j in range(8): R.random() < .8 and (pipe('a', 'brass', [(-1.15 + .15 * i, -.87, 2.1 - .13 * j), (-1.15 + .15 * i, -.85, 2.03 - .13 * j)], .012, GOLD, 5), box('a', 'plain', -1.17 + .15 * i, -.86, 2.0 - .13 * j, -1.13 + .15 * i, -.85, 2.05 - .13 * j, R.choice((ORNG, TEAL, CRM))))
    pipe('a', 'brass', [(.3, .8, 1.10), (.3, .8, 1.15), (.3, .8, 1.18)], [.07, .06, .01], GOLD, 12); box('a', 'plain', -.6, .65, 1.1, -.2, .9, 1.14, (.20, .05, .04)); ball((0, 0, 2.34), .12, GLOWC, 10, 7, mat='glow')
piece('wk_valet', valetbooth, BOTH, LIT)
def vaultdoor():
    """the strong room of the Weltkauf: what a hundred and twenty-four years of last days have brought in"""
    z = -.3; box('a', 'plain', -2, -.5, 0, 2, z, 3.3, (.24, .24, .225), .03); [box('a', 'steel', -2, z, h, 2, z + .03, h + .05, CHROM) for h in (.05, 3.2)]; torus('a', 'steel', (0, z + .05, 1.55), 1.38, .10, (.22, .23, .22), 1, 48, 10); pipe('a', 'steel', [(0, z, 1.55), (0, z + .18, 1.55), (0, z + .24, 1.55)], [1.30, 1.30, 1.22], (.34, .35, .34), 48); torus('a', 'steel', (0, z + .24, 1.55), 1.0, .03, CHROM, 1, 44, 6)
    [pipe('a', 'steel', [(1.14 * math.cos(a), z + .22, 1.55 + 1.14 * math.sin(a)), (1.14 * math.cos(a), z + .28, 1.55 + 1.14 * math.sin(a))], .055, CHROM, 10) for a in [i * .5236 for i in range(12)]]; torus('a', 'steel', (0, z + .48, 1.55), .42, .03, CHROM, 1, 30, 7); [pipe('a', 'steel', [(0, z + .46, 1.55), (.42 * math.cos(a), z + .48, 1.55 + .42 * math.sin(a))], .022, CHROM, 6) for a in (.5, 1.547, 2.594, 3.64, 4.69, 5.73)]; pipe('a', 'steel', [(0, z + .2, 1.55), (0, z + .52, 1.55)], .07, CHROM, 12); [box('a', 'steel', -1.75, z + .05, h, -1.2, z + .30, h + .34, (.20, .21, .20)) for h in (.75, 2.0)]; pipe('a', 'plain', [(.72, z + .22, .95), (.72, z + .27, .95)], .12, (.05, .05, .05), 16); pipe('a', 'plain', [(.72, z + .26, .95), (.72, z + .29, .95)], .05, CHROM, 10)
piece('wk_vault', vaultdoor, BOTH)
def cashpile():
    """Mark notes in bundles, as high as a table, worth nothing; and under them what is"""
    for _ in range(150): x, z = R.gauss(0, .5), R.gauss(0, .33); h = max(0, .62 * (1 - (x / 1.3) ** 2 - (z / .9) ** 2)) * R.uniform(.5, 1); a = R.uniform(0, 3.14); beam('a', 'plain', (x - .11 * math.cos(a), z - .11 * math.sin(a), h + .03), (x + .11 * math.cos(a), z + .11 * math.sin(a), h + .03), .11, .055, tone(R.choice(((.24, .29, .20), (.33, .24, .17), (.22, .25, .32))), .1)); beam('a', 'plain', (x - .02 * math.cos(a), z - .02 * math.sin(a), h + .032), (x + .02 * math.cos(a), z + .02 * math.sin(a), h + .032), .114, .058, CRM)
    ball((0, 0, .1), .5, (.20, .22, .17), 14, 8, (1.8, 1.2, .8)); papers(24, -1.4, -.9, 1.4, .9, .01, .06)
piece('wk_cash', cashpile)

# ---------------------------------------------------------------- outside: eighteen metres of letters
def facade(k):
    """eight metres of the front, ten metres high. a: windows with what was the last display; b: blank panels; c: fallen in"""
    def b():
        z = -.5; box('a', 'plain', -4, -1.0, 0, 4, z, 10.0, (.33, .31, .26), .03); box('a', 'plain', -4, z, 0, 4, z + .25, .7, MARBD)
        for i in range(8):
            for j in range(4):
                if k == 'c' and R.random() < .35: box('a', 'plain', -4 + i + .03, z, 4.7 + 1.25 * j, -3.03 + i, z + .03, 5.9 + 1.25 * j, (.12, .11, .10)); continue
                x0, h0 = -4 + i, 4.65 + 1.25 * j; face('a', 'plain', [(x0 + .03, z + .02, h0 + .03), (x0 + .97, z + .02, h0 + .03), (x0 + .5, z + .24, h0 + .62)], tone(TEAL, .12)); face('a', 'plain', [(x0 + .97, z + .02, h0 + .03), (x0 + .97, z + .02, h0 + 1.2), (x0 + .5, z + .24, h0 + .62)], tone(TEAL, .12)); face('a', 'plain', [(x0 + .97, z + .02, h0 + 1.2), (x0 + .03, z + .02, h0 + 1.2), (x0 + .5, z + .24, h0 + .62)], tone(TEAL, .12)); face('a', 'plain', [(x0 + .03, z + .02, h0 + 1.2), (x0 + .03, z + .02, h0 + .03), (x0 + .5, z + .24, h0 + .62)], tone(TEAL, .12))
        box('a', 'plain', -4.02, -1.02, 9.7, 4.02, z + .45, 10.15, CRM, .03); box('a', 'plain', -4.0, z, 4.15, 4.0, z + 1.9, 4.45, CRM, .03); box('a', 'plain', -4.0, z + 1.88, 4.1, 4.0, z + 1.96, 4.52, ORNG, .03); [pipe('a', 'steel', [(x, z + 1.6, 4.15), (x, z + .1, 6.2)], .03, CHROM, 6) for x in (-3.0, 0, 3.0)]
        for a, c in ((-3.8, -1.35), (-1.2, 1.2), (1.35, 3.8)):
            box('a', 'plain', a, z, .7, c, z + .01, 4.0, (.030, .032, .030)); framed(a, c, .68, 4.0, z + .02, CHROM, .07, .10, 'steel')
            if k == 'a': [box('a', 'pane', a + .05, z + .05, .75, c - .05, z + .06, 3.95, (.16, .22, .21))] if R.random() < .6 else [face('a', 'pane', [(a + .05, z + .05, .75), (c - .05, z + .05, .75), (c - .4, z + .05, 1.6), (a + .9, z + .05, 1.1), (a + .05, z + .05, 2.6)], (.16, .22, .21))]
            elif k == 'b': [beam('a', 'wood', (a, z + .1, 1.0 + .5 * i + R.uniform(-.08, .08)), (c, z + .1, 1.0 + .5 * i + R.uniform(-.08, .08)), .04, .36, tone(OAK, .25), up=(0, 1, 0)) for i in range(6) if R.random() < .85]
        if k == 'a': label('SALE', 0, z + .09, 2.5, .9, (.40, .06, .04), thick=.005, tilt=.06)
        if k == 'c': rubbish(50, -3.8, z + .2, 3.8, z + 2.2, .22, (.25, .24, .21)); [pipe('a', 'steel', [(x, z + .1, 6.5), (x + .3, z + .5, 6.1), (x + .1, z + .9, 5.2)], .015, RUSTY, 4) for x in (-2.5, -.4, 1.9)]
        for _ in range(9): x = R.uniform(-3.9, 3.9); face('a', 'plain', [(x, z + .46, 9.7), (x + .08, z + .46, 9.7), (x + .05, z + .25, 8.9), (x + .02, z + .25, 8.9)], (.14, .09, .05))
    return b
for k in 'abc': piece('wk_fac_' + k, facade(k), BOTH)
def entrance():
    """the main entrance: eight letters of two and a half metres on a comb of steel; the third has burnt since 2073 without a pause"""
    z = -1.0; box('a', 'plain', -9, -2.0, 0, 9, z, 11.0, (.33, .31, .26), .03); box('a', 'plain', -9.03, -2.03, 10.7, 9.03, z + .6, 11.3, CRM, .03); [box('a', 'plain', s * 8.0 - .9, z, 0, s * 8.0 + .9, z + 1.0, 11.0, ORNG, .03) for s in (-1, 1)]; [box('a', 'steel', s * 8.0 - .92, z + .98, h, s * 8.0 + .92, z + 1.03, h + .06, CHROM) for s in (-1, 1) for h in (1.2, 2.4, 3.6, 4.8)]
    for i in range(29): x = -7 + .5 * i; box('a', 'plain', x - .07, z, 5.6, x + .07, z + .35, 10.4, TEAL)
    box('a', 'plain', -7.1, z, 4.5, 7.1, z + 2.6, 4.85, CRM, .03); box('a', 'plain', -7.1, z + 2.58, 4.42, 7.1, z + 2.68, 4.95, ORNG, .03); [pipe('a', 'steel', [(x, z + 2.3, 0), (x, z + 2.3, 4.5)], .09, CHROM, 10) for x in (-6.6, -2.3, 2.3, 6.6)]; [box('a', 'glow' if i % 3 == 0 else 'plain', -6.5 + 1.3 * i, z + 1.0, 4.48, -5.6 + 1.3 * i, z + 1.6, 4.492, GLOWC if i % 3 == 0 else (.3, .28, .22)) for i in range(10)]
    L = 'WELTKAUF'; [label(ch, (-5.9 + 1.68 * i) * (-1 if TURN else 1), z + .62, 8.0 + (-.25 if i == 5 else 0), 3.3, GLOWC if i == 2 else CRM, mat='ny' if i == 2 else 'plain', thick=.10, tilt=.16 if i == 5 else 0) for i, ch in enumerate(L)]; label('EVERYTHING. EVERY DAY.', 0, z + .42, 5.95, .62, CRM, thick=.03, space=1.35)
    box('a', 'plain', -7, z - .01, 0, 7, z + .01, 4.5, (.05, .05, .048))
    for i in range(38):
        h = .115 * i; [box('a', 'steel', a, z + .05, h + .01, c, z + .115 + .014 * (i % 2), h + .11, tone((.25, .26, .25), .05), .05) for a, c in ((-6.9, -2.4), (-2.2, 2.2), (2.4, 6.9)) if not (a == -2.2 and h < .7)]
    [box('a', 'steel', x - .1, z, 0, x + .1, z + .2, 4.5, (.16, .16, .155)) for x in (-7, -2.3, 2.3, 7)]; box('a', 'steel', -2.2, z + .02, .68, 2.2, z + .16, .80, CHROM); box('a', 'plain', -2.15, z + .02, 0, 2.15, z + .04, .70, (.012, .012, .012)); pipe('a', 'steel', [(-.6, z + .15, 0), (-.6, z + .15, .7)], .05, RUSTY, 7); pipe('a', 'steel', [(.9, z + .15, 0), (.9, z + .15, .7)], .05, RUSTY, 7); label('CLOSED', -4.65 * (-1 if TURN else 1), z + .14, 2.4, .8, (.36, .06, .04), font='Stencil', thick=.005); label('CLOSED', 4.65 * (-1 if TURN else 1), z + .14, 2.6, .8, (.36, .06, .04), font='Stencil', thick=.005, tilt=-.05)
    rubbish(26, -6, z + .4, 6, z + 2.4, .10, (.25, .24, .21))
piece('wk_entrance', entrance, BOTH, LIT)
def pylon():
    """the sign by the road, sixteen metres; one can see it from the next county"""
    [box('a', 'steel', s * 1.1 - .18, -.18, 0, s * 1.1 + .18, .18, 15.0, CHROM) for s in (-1, 1)]; [beam('a', 'steel', (-1.1, 0, h), (1.1, 0, h + 1.5 * (1 if i % 2 else -1) + (1.5 if i % 2 == 0 else 0)), .08, .08, CHROM) for i, h in enumerate((.5, 2, 3.5, 5))]; box('a', 'plain', -1.5, -1.5, 0, 1.5, .6, .5, CONC)
    pipe('a', 'plain', [(0, -.5, 12.6), (0, .5, 12.6)], 2.5, TEAL, 40); torus('a', 'steel', (0, .5, 12.6), 2.5, .09, CHROM, 1, 44, 7); torus('a', 'nt', (0, .56, 12.6), 2.2, .05, GLOWC, 1, 44, 5); label('W', 0, .56, 12.6, 3.6, CRM, thick=.08)
    for h, t, c in ((8.9, 'WELTKAUF', ORNG), (7.6, 'PARKING 4000', CRM), (6.5, 'LAST DAY', (.38, .05, .04))): box('a', 'plain', -2.6, -.25, h - .48, 2.6, .25, h + .48, c); box('a', 'steel', -2.64, -.27, h + .48, 2.64, .27, h + .54, CHROM); label(t, 0, .28, h, .80 if len(t) < 9 else .62, CRM if c != CRM else TEAL, thick=.03)
piece('wk_pylon', pylon, BOTH, LIT)
def shelter():
    """trolley shelter on the car park"""
    [pipe('a', 'steel', [(x, z, 0), (x, z, 2.2)], .035, CHROM, 7) for x in (-2.4, 0, 2.4) for z in (-.9, .9)]; grid('a', 'pane', lambda u, v: (-2.5 + 5 * u, -1.05 + 2.1 * v, 2.2 + .45 * math.sin(3.14 * v)), 5, 10, (.20, .25, .22), .1); [pipe('a', 'steel', [(x, -1.05 + .21 * i, 2.2 + .45 * math.sin(.314 * i)) for i in range(11)], .025, CHROM, 6) for x in (-2.5, -1.25, 0, 1.25, 2.5)]; [pipe('a', 'steel', [(-2.4, z, .9), (2.4, z, .9)], .022, CHROM, 6) for z in (-.9, .9)]; [trolley_at(-1.9 + .31 * i, .4) for i in range(6)]; [trolley_at(-1.9 + .31 * i, -.45) for i in range(3)]; moved(lambda: trolley_at(0, 0), (84, 0, 30), (1.6, -.5, .28))
piece('wk_shelter', shelter, BOTH)
def raidgate():
    """the camp of the Bargain Hunters: trolleys, car doors, dummies on poles with price tags round their necks"""
    for i, c in enumerate(((.28, .07, .05), (.10, .16, .18), (.33, .30, .22), (.34, .20, .05), (.14, .17, .10))): x = -1.6 + .8 * i; moved(lambda: (rbox(-.42, -.04, .05, .42, .04, .75, c, .04, 'steel'), box('a', 'plain', -.32, -.05, .78, .32, .05, 1.12, (.05, .06, .06))), (-8 + 5 * (i % 3), R.uniform(-6, 6), 0), (x, .1 * (i % 2), 0))
    for x, k in ((-1.7, 'f'), (1.6, 'd')): pipe('a', 'wood', [(x, -.15, 0), (x, -.15, 1.5)], .04, OAKD, 7); dummy(x, -.15, 1.1, POSES[k], 'c', None, 0); box('a', 'plain', x - .16, .05, 1.75, x + .16, .07, 1.98, (.42, .32, .06)); label('-90' if k == 'f' else 'SOLD', x * (-1 if TURN else 1), .08, 1.87, .12, (.38, .05, .03), thick=.003)
    for h in (.5, 1.2): P = [(-2.0 + 4.0 * i / 50, .22 + .12 * math.sin(i * 1.3), h + .12 * math.cos(i * 1.3)) for i in range(51)]; pipe('a', 'steel', P, .008, IRON, 4)
piece('wk_raid', raidgate, BOTH)
def dropbox():
    """their counter: a deep freeze full of what they took, and a till drawer as an ashtray"""
    box('a', 'plain', -1.2, -.45, 0, 1.2, .45, .9, LINEN, .05); box('a', 'steel', -1.24, -.49, .9, 1.24, .49, .97, CHROM); [carton(R.uniform(-1, 1), R.uniform(-.3, .3), .97, .25, .2, R.uniform(.12, .35)) for _ in range(7)]; label('BARGAINS', 0, .46, .5, .30, (.38, .05, .03), font='Stencil', thick=.004, tilt=.05); [tin(x, .32, .97) for x in (-.3, -.1, .12)]
piece('wk_loot', dropbox, BOTH)
