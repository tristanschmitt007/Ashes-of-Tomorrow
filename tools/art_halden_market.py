"""The Issue Hall of Bastion Halden as .blend files for tools/art_kit.py: numbered stalls of the Directorate, the issue counter, a platform scale, queue rails,
lamps on a wire, the issue list, blankets on a line between two sleeping places.
Run: python -I tools/art_halden_market.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. Every stall faces +z, towards the aisle."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_talsperre.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the face.')], _p, 'exec'))
XY = (False, True); FIELD, IRON, CANVAS, BAND, LETTER, LINEN, BROWN = (.085, .098, .080), (.050, .054, .056), (.215, .215, .185), (.052, .060, .058), (.46, .45, .40), (.33, .31, .26), (.13, .085, .048)
def label(s, x, z, h, size, col=LETTER): text('a', s, *((z, x) if TURN else (x, z)), h, size, col, 0 if TURN else 1)
def ball(x, z, h, r, col, q=1.0, n=9): pipe('a', 'plain', [(x, z, h - r * q * .98), (x, z, h - r * q * .7), (x, z, h), (x, z, h + r * q * .7), (x, z, h + r * q * .98)], [r * .2, r * .72, r, r * .72, r * .2], col, n)
def lamp_(x, z, h, drop=.35):
    """an enamel shade with its bulb, hanging"""
    pipe('a', 'plain', [(x, z, h), (x, z, h - drop)], .008, TAR, 4); pipe('a', 'paint', [(x, z, h - drop), (x, z, h - drop - .05), (x, z, h - drop - .17)], [.03, .07, .20], (.11, .15, .13), 16, cap=False); pipe('a', 'glow', [(x, z, h - drop - .09), (x, z, h - drop - .13), (x, z, h - drop - .19)], [.03, .055, .03], (1, .75, .4), 10)
# A stall is two pieces with a tile to stand on between them: behind, the shelf and the canvas; in front, the counter with the goods, the front posts and
# the sign. So whoever sells stands BEHIND the counter and under the canvas, whose front edge is high enough not to cover the face (see "Sellers" in docs/ARCHITECTURE.md).
# goods() draws both halves; only(front, drop) lets through what belongs to one of them: what lay on the counter (z > -.15) or on the shelf behind.
RAW = {n: globals()[n] for n in ('pipe', 'box', 'beam', 'face', 'torus', 'text')}
def only(front, dz, dh):
    def pts(P): return [(q[0], q[1] + dz, q[2] + dh) for q in P]
    SEE = {'pipe': lambda P: [q[1] for q in P], 'face': lambda P: [q[1] for q in P], 'box': lambda x0, z0, h0, x1, z1, h1: [z0, z1], 'beam': lambda p, q: [p[1], q[1]], 'torus': lambda c: [c[1]]}
    MOVE = {'pipe': lambda P: [pts(P)], 'face': lambda P: [pts(P)], 'box': lambda x0, z0, h0, x1, z1, h1: [x0, z0 + dz, h0 + dh, x1, z1 + dz, h1 + dh], 'beam': lambda p, q: pts([p, q]), 'torus': lambda c: pts([c])}
    N = {'pipe': 1, 'face': 1, 'box': 6, 'beam': 2, 'torus': 1}; mine = {}
    def make(n):
        def f(layer, mat, *k, **w):
            g, k = k[:N[n]], k[N[n]:]; zs = SEE[n](*g)
            if (sum(zs) / len(zs) > -.15) != front: return
            whole(); RAW[n](layer, mat, *MOVE[n](*g), *k, **w); globals().update(mine)      # (a box is made of faces, which must not be moved twice)
        return f
    for n in N: mine[n] = make(n)
    def words(layer, t, x, z, h, *k, **w):
        if (z > -.15) == front: whole(); RAW['text'](layer, t, x, z + dz, h + dh, *k, **w); globals().update(mine)
    mine['text'] = words; globals().update(mine)
def whole(): globals().update(RAW)
def stall_(no, goods, drop, shut):
    """the half behind: two tubes, the canvas over everything, two boards with the stock. Its front is the tile of the seller."""
    def b():
        H = lambda z: 2.64 - .085 * (z + .46)
        for x in (-1.36, 1.36): pipe('a', 'steel', [(x, -.34, 0), (x, -.34, H(-.34))], .032, IRON, 8); pipe('a', 'steel', [(x, -.40, H(-.40)), (x, 1.57, H(1.57) - .03)], .022, IRON, 6)
        for z in (-.34, .60, 1.57): pipe('a', 'steel', [(-1.36, z, H(z) - .02), (1.36, z, H(z) - .02)], .022, IRON, 6)
        n = 12; cv = tone(R.choice((CANVAS, (.19, .20, .165), (.23, .22, .18))), .12)               # the canvas: grey, a dark band at both ends, sagging a little between the tubes
        for i in range(n):
            x0, x1 = -1.47 + 2.94 * i / n, -1.47 + 2.94 * (i + 1) / n; c = tone(BAND if i in (0, n - 1) else cv, .05); Z = [-.46 + 2.06 * k / 6 for k in range(7)]
            P = [(x, z, H(z) + .03 - .05 * abs(math.sin((z + .34) / .95 * math.pi)) - .018 * math.sin((x + 1.47) / 2.94 * math.pi * 4) ** 2) for z in Z for x in (x0, x1)]
            for k in range(0, 12, 2): face('a', 'plain', [P[k], P[k + 1], P[k + 3], P[k + 2]], c)
            e = (.12, .13, .14, .12)[i % 4]; face('a', 'plain', [P[12], P[13], (P[13][0], 1.612, P[13][2] - e), (P[12][0], 1.612, P[12][2] - e)], tone(BAND, .06))
        if shut: return
        for h in ((.45, .85) if drop > .8 else (.22,)): beam('a', 'wood', (-1.34, -.18, h), (1.34, -.18, h), .30, .03, (.5, .44, .37))
        for x in (-1.33, 0, 1.33): beam('a', 'wood', (x, -.30, 0), (x, -.30, .86), .05, .04, (.45, .38, .3))
        only(False, .42, -drop); goods(); whole()
    return b
def table_(no, title, goods, shut):
    """the half in front: the counter (its board reaches back over the seller's tile, to where the hands lie), posts, sign and lamp"""
    def b():
        for x in (-1.36, 1.36): pipe('a', 'steel', [(x, -.44, 0), (x, -.44, 2.46)], .032, IRON, 8)
        box('a', 'paint', -.66, -.40, 2.50, .66, -.37, 2.86, IRON); label(str(no), -.45, -.365, 2.68, .34); label(title, .16, -.365, 2.68, .19 if len(title) < 7 else .155); [pipe('a', 'steel', [(x, -.42, 2.42), (x, -.42, 2.56)], .012, IRON, 4) for x in (-.55, .55)]
        box('a', 'paint', -1.34, .34, .05, 1.34, .40, .92, FIELD); box('a', 'paint', -1.34, .395, .05, 1.34, .415, .20, IRON); [box('a', 'paint', x - .02, .40, .20, x + .02, .418, .90, tuple(v * .8 for v in FIELD)) for x in (-.67, 0, .67)]; [box('a', 'paint', x, -.50, .05, x + .03, .338, .90, FIELD) for x in (-1.34, 1.31)]
        [beam('a', 'wood', (-1.38, -.48 + .20 * k, .94), (1.38, -.48 + .20 * k, .94), .195, .04, (.62, .55, .46)) for k in range(5)]; label('ONE PER BOOK', 0, .42, .55, .11, (.36, .36, .31))
        if shut:
            for k in range(15): beam('a', 'steel', (-1.33, -.40, .99 + .096 * k), (1.33, -.40, .99 + .096 * k), .088, .03, (.12, .135, .12), up=(0, 1, 0))
            box('a', 'plain', -.26, -.375, 1.42, .26, -.365, 1.74, LINEN); label('OPENS 6:40', 0, -.36, 1.62, .075, (.10, .03, .02)); label('NOT BEFORE', 0, -.36, 1.52, .055, (.06, .06, .06)); return
        lamp_(.95, -.38, 2.44, .26); only(True, -.12, 0); goods(); whole()
    return b
def crate(x, z, h, w, d, t=.20, col=(.55, .47, .36)):
    [beam('a', 'wood', (x - w, z + s * d, h + .05 + k * .09), (x + w, z + s * d, h + .05 + k * .09), .075, .016, col, up=(0, 1, 0)) for s in (-1, 1) for k in range(int(t / .09))]; [beam('a', 'wood', (x + s * w, z - d, h + .05 + k * .09), (x + s * w, z + d, h + .05 + k * .09), .075, .016, col, up=(1, 0, 0)) for s in (-1, 1) for k in range(int(t / .09))]; box('a', 'wood', x - w, z - d, h, x + w, z + d, h + .02, col)
def turnips():
    for x, k in ((-.95, 0), (-.28, 1), (.40, 0)):
        crate(x, .34, .96, .29, .26, .18)
        for _ in range(26): a, b, h = x + R.uniform(-.23, .23), .34 + R.uniform(-.20, .20), 1.03 + R.uniform(0, .13); ball(a, b, h, R.uniform(.045, .068), (.42, .37, .30) if not k else (.30, .17, .075), .9); k or ball(a, b, h + .028, .042, (.19, .055, .10), .5, 7); k or pipe('a', 'plain', [(a, b, h + .04), (a + R.uniform(-.03, .03), b, h + .10)], [.010, .004], (.07, .11, .03), 4)
    pipe('a', 'steel', [(1.05, .30, .96), (1.05, .30, 1.00)], .14, IRON, 14); pipe('a', 'steel', [(1.05, .22, .98), (1.05, .22, 1.36)], .018, IRON, 6); pipe('a', 'plain', [(1.05, .25, 1.30), (1.05, .27, 1.30)], .085, LETTER, 16)
    for i in range(7): x = -1.15 + .38 * i; pipe('a', 'plain', [(x, -.6, 1.30), (x, -.6, 1.36), (x, -.6, 1.50), (x, -.6, 1.56)], [.12, .15, .13, .05], tone((.25, .22, .16), .15), 9)
    for i in range(5): x = -1.1 + .5 * i; box('a', 'plain', x - .15, -.7, 1.68, x + .15, -.5, 1.68 + R.choice((.14, .24)), tone((.20, .15, .09), .2))
def soap():
    for i in range(5):
        for j in range(3):
            for k in range(3 - (i + j) % 2): x, z = -1.15 + .19 * i, .10 + .17 * j; box('a', 'plain', x - .075, z - .055, .965 + .055 * k, x + .075, z + .055, 1.012 + .055 * k, tone((.36, .33, .20) if i % 2 else (.33, .30, .27), .08))
    for i in range(8): x, z = .02 + .15 * (i % 4), .14 + .24 * (i // 4); pipe('a', 'glass', [(x, z, .96), (x, z, 1.14), (x, z, 1.18), (x, z, 1.25)], [.052, .052, .018, .018], (.16, .11, .03) if i % 3 else (.05, .10, .09), 9)
    for i in range(3): x = .78 + .24 * i; box('a', 'paint', x - .09, .18, .96, x + .09, .40, 1.28, tone((.17, .035, .022) if i % 2 else FIELD, .1)); torus('a', 'steel', (x, .29, 1.31), .045, .011, IRON, 1, 12, 5)
    for h in (1.30, 1.68):
        for i in range(13): x = -1.2 + .2 * i; (pipe('a', 'plain', [(x, -.6, h), (x, -.6, h + R.uniform(.12, .2))], .07, tone(R.choice((LINEN, FIELD, (.12, .05, .03))), .1), 10) if R.random() < .6 else box('a', 'plain', x - .08, -.68, h, x + .08, -.52, h + .16, tone(LINEN, .15)))
def tins():
    for c, x in ((0, -.85), (1, .0), (2, .85)):
        for k in range(4):
            for i in range(4 - k): a = x - .165 + .11 * (i + k * .5); [pipe('a', 'steel', [(a, z, .96 + .125 * k), (a, z, 1.075 + .125 * k)], .050, tone(((.19, .17, .13), (.21, .042, .028), FIELD)[c], .06), 11) for z in (.16, .28, .40)[:3 - (k > 1)]]
    for h in (1.30, 1.68):
        for i in range(18): x = -1.22 + .143 * i; pipe('a', 'steel', [(x, -.6, h), (x, -.6, h + .125)], .055, tone(R.choice(((.19, .17, .13), (.19, .042, .028), FIELD, (.04, .07, .10))), .1), 10)
def coats():
    for x in (-1.05, -.55): [box('a', 'plain', x - .19, .08 - .0 * k, .965 + .06 * k, x + .19, .50, 1.02 + .06 * k, tone(R.choice((FIELD, BROWN, (.10, .11, .12), LINEN)), .12)) for k in range(5 if x < -1 else 3)]
    for k in range(3): pipe('a', 'plain', [(.05 + .02 * k, .12 + .17 * k, 1.04), (.62, .12 + .17 * k, 1.04)], .075, tone((LINEN, (.14, .04, .03), (.06, .075, .085))[k], .1), 11)
    pipe('a', 'steel', [(-1.32, -.42, 1.95), (1.32, -.42, 1.95)], .016, IRON, 6)
    for i in range(9):
        x = -1.18 + .285 * i; c = tone(R.choice((FIELD, FIELD, BROWN, (.085, .09, .10))), .15); w = .10; f = R.uniform(-.02, .02)
        for (za, ha), (zb, hb) in zip(((-.60, 1.84), (-.66, 1.45), (-.68, 1.00)), ((-.66, 1.45), (-.68, 1.00), (-.70, .96))): [face('a', 'plain', [(x + s * w * .6, za, ha), (x + s * w * .6, za + .38, ha), (x + s * w + f, zb + .44, hb), (x + s * w + f, zb, hb)], c) for s in (-1, 1)]
        face('a', 'plain', [(x - .06, -.22, 1.84), (x + .06, -.22, 1.84), (x + .10, -.22, .98), (x - .10, -.22, .98)], c); face('a', 'plain', [(x - .06, -.62, 1.84), (x + .06, -.62, 1.84), (x + .06, -.20, 1.86), (x - .06, -.20, 1.86)], c)
    crate(1.02, .30, .96, .24, .22, .12); [pipe('a', 'plain', [(1.02 + R.uniform(-.2, .2), .30 + R.uniform(-.17, .17), 1.02), (1.02 + R.uniform(-.2, .2), .30 + R.uniform(-.17, .17), 1.05)], .016, R.choice((LETTER, BRASS, TAR)), 7) for _ in range(40)]
def boots():
    for i in range(6):
        for s in (-.055, .055):
            x = -1.18 + .30 * i + s; c = tone((.055, .035, .022) if i % 3 else (.028, .026, .025), .15); pipe('a', 'plain', [(x, .20, .97), (x, .20, 1.10), (x, .18, 1.24)], [.050, .046, .055], c, 9); pipe('a', 'plain', [(x, .17, 1.00), (x, .30, 1.00), (x, .42, .995), (x, .46, .99)], [.045, .048, .042, .02], c, 8); box('a', 'plain', x - .045, .15, .955, x + .045, .46, .972, TAR)
    pipe('a', 'steel', [(.98, .28, .96), (.98, .28, 1.20), (.94, .34, 1.26)], [.05, .03, .03], IRON, 8); pipe('a', 'steel', [(.90, .24, 1.28), (.97, .36, 1.27), (1.02, .44, 1.255)], [.035, .045, .02], IRON, 8)      # the last
    for i in range(10): x = -1.2 + .27 * i; pipe('a', 'wood', [(x, -.5, 1.62), (x, -.5, 1.42)], .016, None, 6); (beam('a', 'steel', (x - .07, -.5, 1.38), (x + .07, -.5, 1.38), .05, .05, IRON) if i % 2 else pipe('a', 'steel', [(x, -.5, 1.42), (x, -.5, 1.30)], [.018, .006], GREY, 6))
    for i in range(6): x = -1.1 + .44 * i; box('a', 'plain', x - .17, -.70, 1.68, x + .17, -.5, 1.68 + R.choice((.12, .24)), tone((.19, .15, .10), .2))
def uniforms():
    for x, n in ((-1.05, 6), (-.60, 5), (-.15, 6)): [box('a', 'plain', x - .19, .10, .965 + .055 * k, x + .19, .50, 1.016 + .055 * k, tone(FIELD, .07)) for k in range(n)]
    for i in range(3):
        for j in range(2 - (i == 2)): x, z = .30 + .30 * i, .18 + .26 * j; pipe('a', 'paint', [(x, z, .97), (x, z, 1.00), (x, z, 1.09), (x, z, 1.135)], [.150, .135, .10, .02], tone((.07, .085, .065), .08), 14)
    for h in (1.30, 1.68):
        for i in range(7): x = -1.15 + .385 * i; [box('a', 'plain', x - .16, -.70, h + .065 * k, x + .16, -.5, h + .06 + .065 * k, tone(FIELD if h < 1.5 else (.16, .15, .12), .08)) for k in range(4)]
    box('a', 'plain', 1.08, .50, .965, 1.30, .52, 1.24, LINEN)
def arms():
    for k in range(4): z = .08 + .13 * k; pipe('a', 'plain', [(-1.2, z, 1.00), (-.95, z, 1.01), (.05, z, 1.00), (.16, z, 1.0)], [.045, .060, .038, .02], tone((.24, .20, .14), .08), 8); [torus('a', 'plain', (x, z, 1.0), .054, .007, (.10, .07, .04), 0, 12, 4) for x in (-1.0, -.6, -.2)]
    for i in range(2): box('a', 'paint', .35 + .44 * i, .12, .96, .72 + .44 * i, .42, 1.14, tone((.060, .075, .045), .08)); beam('a', 'steel', (.42 + .44 * i, .43, 1.06), (.65 + .44 * i, .43, 1.06), .03, .015, IRON, up=(0, 1, 0))
    for i in range(9): x = -1.16 + .29 * i; beam('a', 'wood', (x, -.52, 1.00), (x, -.50, 1.30), .055, .035, (.45, .28, .16)); pipe('a', 'steel', [(x, -.50, 1.28), (x, -.48, 1.95)], .016, IRON, 6); beam('a', 'steel', (x, -.50, 1.24), (x, -.49, 1.50), .045, .03, IRON)
    beam('a', 'wood', (-1.3, -.44, 1.62), (1.3, -.44, 1.62), .05, .04, None); pipe('a', 'steel', [(-1.3, -.41, 1.42), (1.3, -.41, 1.42)], .008, GREY, 5)
for no, title, goods, drop in ((1, 'SOAP. OIL', soap, .83), (2, 'STORES', uniforms, .83), (3, 'TINS', tins, .83), (4, 'CLOTH', coats, .48), (5, 'BOOTS', boots, .83), (6, 'BREAD', None, 0), (7, 'TURNIPS', turnips, .83), (8, 'ARMS', arms, .74)):
    piece('hd_stall_%d' % no, stall_(no, goods, drop, goods is None), clips=DRY); piece('hd_table_%d' % no, table_(no, title, goods, goods is None), glow=None if goods is None else LAMPS, clips=DRY)
def counter_():
    """where the books are stamped: a counter with three windows behind bars. 4 by 1"""
    box('a', 'paint', -1.92, -.30, 0, 1.92, .30, 1.04, FIELD); box('a', 'paint', -1.94, -.32, 0, 1.94, .32, .14, IRON); box('a', 'wood', -1.98, -.40, 1.04, 1.98, .42, 1.10, (.55, .46, .36)); [box('a', 'paint', x - .02, .30, .16, x + .02, .325, 1.02, tuple(v * .75 for v in FIELD)) for x in (-1.28, -.64, 0, .64, 1.28)]
    for x in (-1.90, -.64, .64, 1.90): box('a', 'paint', x - .05, -.05, 1.10, x + .05, .05, 2.12, IRON)
    box('a', 'paint', -1.96, -.09, 2.12, 1.96, .09, 2.52, IRON); label('ISSUE', -.02, .10, 2.36, .24); label('ONE BOOK.  ONE PERSON.  THE SCALE IS FINAL', 0, .10, 2.19, .072)
    for c in (-1.27, 0, 1.27):
        [pipe('a', 'steel', [(c - .50 + .125 * i, 0, 1.36), (c - .50 + .125 * i, 0, 2.12)], .011, GREY, 5) for i in range(9)]; [pipe('a', 'steel', [(c - .58, 0, h), (c + .58, 0, h)], .013, GREY, 5) for h in (1.36, 1.74)]
        box('a', 'paint', c - .17, .06, 1.90, c + .17, .08, 2.10, LINEN); label(str(int(c / 1.27 + 2)), c, .085, 2.0, .17, (.05, .05, .05)); box('a', 'plain', c - .15, .10, 1.10, c + .10, .30, 1.125, LINEN); pipe('a', 'wood', [(c + .24, .18, 1.10), (c + .24, .18, 1.20), (c + .24, .18, 1.26)], [.035, .014, .026], (.3, .13, .07), 8)
    lamp_(-.64, .26, 2.12, .10); lamp_(.64, .26, 2.12, .10)
piece('hd_issue', counter_, XY, glow=LAMPS, clips=DRY)
def scales():
    """the platform scale: a plate on the ground, a column, the long beam with its sliding weight, and the seal of the Supply Directorate hanging from it. 1 by 1"""
    box('a', 'paint', -.44, -.34, .04, .44, .44, .17, (.10, .11, .10)); box('a', 'steel', -.40, -.28, .17, .40, .40, .20, (.20, .20, .19)); [pipe('a', 'steel', [(x, z, 0), (x, z, .05)], .045, IRON, 8) for x in (-.38, .38) for z in (-.28, .38)]
    pipe('a', 'paint', [(0, -.36, .10), (0, -.36, .20), (0, -.36, 1.22), (0, -.36, 1.32)], [.10, .055, .050, .075], (.10, .11, .10), 12); beam('a', 'plain', (-.50, -.33, 1.36), (.52, -.33, 1.36), .030, .075, BRASS, up=(0, 1, 0)); [beam('a', 'plain', (-.44 + .06 * i, -.31, 1.36), (-.44 + .06 * i, -.305, 1.36), .008, .05 if i % 5 else .07, TAR) for i in range(16)]
    box('a', 'plain', .08, -.37, 1.28, .18, -.28, 1.45, BRASS); pipe('a', 'plain', [(.50, -.33, 1.34), (.50, -.33, 1.12)], .008, BRASS, 5); pipe('a', 'plain', [(.50, -.33, .98), (.50, -.33, 1.10), (.50, -.33, 1.13)], [.07, .07, .03], BRASS, 12); pipe('a', 'plain', [(-.48, -.33, 1.34), (-.48, -.33, 1.18)], .006, TAR, 4); pipe('a', 'plain', [(-.48, -.325, 1.12), (-.48, -.305, 1.12)], .075, (.48, .30, .08), 18)
    for i in range(4): x, r = -.30 + .17 * i, .065 - .009 * i; pipe('a', 'plain', [(x, .30, .20), (x, .30, .20 + r * 2.1), (x, .30, .20 + r * 2.3), (x, .30, .20 + r * 2.9)], [r, r, r * .35, r * .45], BRASS, 12)
piece('hd_scales', scales, XY, clips=DRY, s=3)
def rail_():
    """a queue rail: four posts and a chain. 4 by 1"""
    for x in (-1.9, -.633, .633, 1.9): pipe('a', 'steel', [(x, 0, 0), (x, 0, .035), (x, 0, .05)], [.17, .16, .04], IRON, 16); pipe('a', 'paint', [(x, 0, .03), (x, 0, .98)], .024, (.17, .175, .16), 8); pipe('a', 'plain', [(x, 0, .97), (x, 0, 1.0), (x, 0, 1.05)], [.03, .038, .012], BRASS, 9)
    for a in (-1.9, -.633, .633):
        for h in (.90, .48): pipe('a', 'steel', [(a + 1.267 * i / 10, 0, h - .13 * 4 * (i / 10) * (1 - i / 10)) for i in range(11)], .013, (.16, .15, .13), 5)
piece('hd_rail', rail_, XY, clips=DRY)
def wire():
    """three lamps on a wire from pillar to pillar, 8 metres"""
    f = lambda x: 3.45 - .30 * (1 - (x / 4.0) ** 2); pipe('a', 'plain', [(-4 + .5 * i, 0, f(-4 + .5 * i)) for i in range(17)], .013, TAR, 5); pipe('a', 'plain', [(-4 + .5 * i, .03, f(-4 + .5 * i) - .03 - .02 * (i % 2)) for i in range(17)], .009, (.05, .03, .02), 4)
    for x in (-2.6, 0, 2.6): lamp_(x, 0, f(x), .22)
    for s in (-1, 1): pipe('a', 'plain', [(s * 3.96, 0, 3.40), (s * 3.96, 0, 3.52)], .045, (.34, .32, .27), 9)
piece('hd_wire', wire, XY, glow=LAMPS, clips=DRY)
def issuelist():
    """the list everybody reads: what is given out on which day, and the number whose turn it is. 3 by 1"""
    [pipe('a', 'steel', [(x, 0, 0), (x, 0, 2.5)], .04, IRON, 8) for x in (-1.3, 1.3)]; [beam('a', 'steel', (x, -.35, .02), (x, .35, .02), .09, .03, IRON) for x in (-1.3, 1.3)]; box('a', 'paint', -1.36, -.05, .82, 1.36, .04, 2.46, FIELD); box('a', 'paint', -1.36, .04, 2.16, 1.36, .055, 2.46, IRON); label('ISSUE LIST', -.42, .06, 2.31, .18); label('NOW', .62, .06, 2.37, .07); label('SERVING', .62, .06, 2.27, .07)
    for i, c in enumerate('114'): x = .86 + .16 * i; box('a', 'plain', x - .07, .055, 2.20, x + .07, .075, 2.42, TAR); label(c, x, .08, 2.31, .17)
    for i, (d, g) in enumerate((('MON', 'SOAP'), ('TUE', 'TURNIPS'), ('WED', 'TURNIPS'), ('THU', 'COMPLAINTS'), ('FRI', 'LAMP OIL'), ('SAT', 'TURNIPS'))): h = 2.02 - .185 * i; label(d, -1.08, .045, h, .11, (.38, .22, .05)); label(g, -.45, .045, h, .11); beam('a', 'plain', (-1.28, .045, h - .09), (.05, .045, h - .09), .008, .005, (.3, .3, .26), up=(0, 1, 0))
    for i in range(3):
        for j in range(2): x, h = .30 + .36 * i, 1.55 - .58 * j; box('a', 'plain', x - .14, .04, h - .02, x + .14, .05, h + .40, tone(LINEN, .1)); [beam('a', 'plain', (x - .11, .055, h + .34 - .04 * k), (x + R.uniform(.02, .11), .055, h + .34 - .04 * k), .010, .003, (.10, .10, .11), up=(0, 1, 0)) for k in range(8)]
    lamp_(-.9, .30, 2.50, .02); lamp_(.9, .30, 2.50, .02); [pipe('a', 'steel', [(x, 0, 2.48), (x, .18, 2.60), (x, .30, 2.50)], .012, IRON, 5) for x in (-.9, .9)]
piece('hd_list', issuelist, glow=LAMPS, clips=DRY)
def blankets(k):
    """a line with two blankets: the wall between one bed and the next. 1 by 3"""
    def b():
        for x in (-1.42, 1.42): pipe('a', 'wood', [(x, 0, 0), (x, 0, 1.95)], .035, None, 7); beam('a', 'wood', (x, -.28, .03), (x, .28, .03), .07, .05, None)
        pipe('a', 'plain', [(-1.42 + .284 * i, 0, 1.88 - .05 * math.sin(i * math.pi / 10)) for i in range(11)], .010, (.40, .35, .25), 5)
        for j, (x0, w, l) in enumerate(((-1.33, 1.28, 1.30), (.02, 1.30, 1.18))):
            c = ((FIELD, (.15, .035, .025)), ((.24, .22, .17), (.055, .065, .085)))[k][j]; d = tuple(v * .55 for v in c); n = 16
            for i in range(n):
                for q in range(8):
                    u, v = i / n, q / 8; g = lambda u, v: (x0 + w * u, .035 * math.sin(u * 15 + j) * (.3 + v) + .02, 1.855 - .05 * math.sin((x0 + w * u + 1.42) / 2.84 * math.pi) - l * v); face('a', 'plain', [g(u, v), g(u + 1 / n, v), g(u + 1 / n, v + .125), g(u, v + .125)], tone(d if q in (1, 6) else c, .03))
    return b
piece('hd_blanket_a', blankets(0), XY, clips=DRY); piece('hd_blanket_b', blankets(1), XY, clips=DRY)
