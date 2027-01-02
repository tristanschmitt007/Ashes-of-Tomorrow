"""The ten outposts that change hands (docs/ARCHITECTURE.md section 51), as .blend files for tools/art_kit.py: the sign gantry and the toll booth, the pumpjack in eight positions, the saw and its timber, cold frames,
the radio mast, the grain silo, a bell tower, the turntable, the book bus, the lock gates with their windlass, and the pole for the flag (the flags: tools/art_flags.py).
Run: python -I tools/art_outposts.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py; head: tools/art_sued.py)
Metres, x = right-down, z = left-down, h = up. Fronts look to +z, the _y of a pair to +x."""
import sys, os
_j = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_sued.py'); _k = open(_j).read(); exec(compile(_k[:_k.index('def tank_a')], _j, 'exec'))
BLUE, GALV, TIN, STONE, STONED, OAK, PALE, CREAM, GREENB, SAW, REDW, IRON = (.030, .075, .190), (.30, .31, .31), (.34, .34, .32), (.29, .265, .225), (.20, .18, .15), (.27, .17, .10), (.58, .44, .27), (.52, .46, .33), (.060, .150, .095), (.50, .36, .20), (.36, .055, .035), (.085, .075, .068)

def lattice(a, b, w, n, r=.035, col=GALV, mat='steel', plane=None):
    """a truss of four chords from a to b (along h or along x or z), w wide, n fields"""
    a, b = Vector(a), Vector(b); d = (b - a).normalized(); u = Vector((0, 0, 1)) if abs(d.z) < .5 else Vector((1, 0, 0)); v = d.cross(u).normalized(); C = [(u * i + v * j) * w / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for c in C: beam('a', mat, a + c, b + c, r * 2.2, r * 2.2, col)
    for i in range(n):
        p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        for k in range(4): s, t = C[k], C[(k + 1) % 4]; pipe('a', mat, [p + (s if i % 2 else t), q + (t if i % 2 else s)], r * .55, col, 5); pipe('a', mat, [q + s, q + t], r * .5, col, 5)
def ladder(x, z, h0, h1, out=(0, 1), w=.44, col=IRON):
    o = (-out[1], out[0]); [beam('a', 'steel', (x + o[0] * s * w / 2, z + o[1] * s * w / 2, h0), (x + o[0] * s * w / 2, z + o[1] * s * w / 2, h1), .05, .03, col) for s in (-1, 1)]; n = int((h1 - h0) / .30)
    for i in range(n): h = h0 + .2 + .30 * i; pipe('a', 'steel', [(x - o[0] * w / 2, z - o[1] * w / 2, h), (x + o[0] * w / 2, z + o[1] * w / 2, h)], .014, col, 5)
def bags(x0, z0, x1, z1, rows=3, h0=0.0):
    """sandbags from one point to the other"""
    L = math.hypot(x1 - x0, z1 - z0); d = ((x1 - x0) / L, (z1 - z0) / L); n = max(1, int(L / .55))
    for r in range(rows):
        for i in range(n - (r % 2)):
            t = (i + .5 + .5 * (r % 2)) * L / n; c = (x0 + d[0] * t, z0 + d[1] * t, h0 + .10 + .19 * r); P = [(c[0] + d[0] * s, c[1] + d[1] * s, c[2] + R.uniform(-.01, .01)) for s in (-.27, -.20, 0, .20, .27)]; pipe('a', 'plain', P, [.05, .12, .135, .12, .05], tone((.25, .21, .14), .18), 9)
def tarp(P, col, sag=.15, n=12):
    """a tarpaulin between four corners: it hangs in the middle, and has folds"""
    A, B, C, D = (Vector(p) for p in P); k = R.uniform(0, 6)
    def at(u, v): p = A.lerp(B, u).lerp(D.lerp(C, u), v); q = 4 * u * (1 - u); w = 4 * v * (1 - v); return tuple(p + Vector((0, 0, -sag * (q * .55 + w * .45) + .022 * math.sin(u * 19 + k) * (.4 + w) + .016 * math.sin(v * 15 + u * 5 + k))))
    for i in range(n):
        for j in range(n): face('a', 'plain', [at(i / n, j / n), at((i + 1) / n, j / n), at((i + 1) / n, (j + 1) / n), at(i / n, (j + 1) / n)], tone(col, .10))
    for (a, b) in ((A, B), (B, C), (C, D), (D, A)): pipe('a', 'plain', [tuple(a), tuple(a.lerp(b, .5) + Vector((0, 0, -sag * .55))), tuple(b)], .012, tuple(c * .6 for c in col), 5)
# ---------------------------------------------------------------- the gantry
def leg():
    """one leg of the sign gantry: a lattice column on a concrete foot, with what people have hung on it"""
    box('a', 'plain', -.8, -.8, 0, .8, .8, .55, CONC); box('a', 'plain', -.74, -.74, .55, .74, .74, .60, (.24, .23, .21)); lattice((0, 0, .6), (0, 0, 6.1), .86, 6, .045)
    for i, c in enumerate((YEL, (.03, .03, .03), YEL, (.03, .03, .03))): box('a', 'plain', -.805, -.805, .06 + .12 * i, .805, .805, .17 + .12 * i, c)
    ladder(.0, .50, .6, 6.2); bags(-.9, 1.05, .9, 1.05, 2); grass(70, -1.0, .8, 1.0, 1.2, .5); [bolts((-.6, s * .6, .62), (.6, s * .6, .62), 2, .035, IRON) for s in (-1, 1)]
def span():
    """what goes across: 13 metres of truss, three signs, and on top a walk with a lookout in it that was never planned. Its left end is the left leg"""
    lattice((-6.9, 0, 6.5), (6.9, 0, 6.5), .86, 14, .045); R.seed(5)
    for i in range(62): x = -6.9 + 13.8 * (i + .5) / 62; beam('a', 'wood', (x, -.62, 6.98), (x, .62, 6.98), .20, .045, tone(TIMB, .25), up=(0, 0, 1))
    [pipe('a', 'steel', [(-6.9 + 1.97 * i, s * .6, 6.98), (-6.9 + 1.97 * i, s * .6, 8.0)], .022, GALV, 6) for i in range(8) for s in (-1, 1)]; [pipe('a', 'steel', [(-6.9, s * .6, h), (6.9, s * .6, h)], .018, GALV, 6) for s in (-1, 1) for h in (7.5, 8.0)]
    for x0, x1, big, small, k in ((-6.3, -2.5, 'SANKT GEREON', 'DREISTROM  4', 0), (-2.1, 2.1, 'EISENHEIM', 'HALDEN  31', 1), (2.5, 6.3, 'ZOLL', 'TOLL  PEAGE', 2)):
        h0, h1 = 4.75, 7.25; box('a', 'steel', x0, .50, h0, x1, .56, h1, GALV); box('a', 'plain', x0 + .05, .56, h0 + .05, x1 - .05, .575, h1 - .05, (.50, .50, .47)); box('a', 'plain', x0 + .11, .575, h0 + .11, x1 - .11, .585, h1 - .11, BLUE if k < 2 else (.47, .32, .04))
        c = (.56, .56, .52) if k < 2 else (.02, .02, .02); label(big, (x0 + x1) / 2, .595, h1 - .72, .50 if len(big) > 8 else .66, c, 'plain', 'Barlow', .006); label(small, (x0 + x1) / 2, .595, h0 + .62, .40, c, 'plain', 'Barlow', .006); [holed((R.uniform(x0 + .3, x1 - .3), .60, R.uniform(h0 + .2, h1 - .2)), (0, 1, 0), R.uniform(.03, .06)) for _ in range(5 if k != 1 else 9)]
    plate([(2.5, .60, 4.95), (3.9, .60, 5.0), (3.7, .60, 5.9), (2.5, .60, 5.6)], RUST, 'steel')
    # the lookout: sheets round three sides, a tarpaulin, a stool, a lamp
    for x0, x1 in ((-2.0, -.9), (-.9, .3), (.3, 1.6)): box('a', 'steel', x0, .60, 7.02, x1 - .03, .64, 7.98 + R.uniform(-.1, .1), tone((.16, .15, .13), .3))
    [beam('a', 'wood', (x, z, 7.0), (x, z, 9.1 if z < 0 else 8.9), .09, .09, OAK) for x in (-2.0, 1.6) for z in (-.6, .6)]; tarp([(-2.2, -.8, 9.15), (1.8, -.8, 9.15), (1.8, .85, 8.85), (-2.2, .85, 8.85)], (.115, .12, .085), .18); bags(-1.9, .36, 1.5, .36, 2, 7.0); box('a', 'plain', -.2, -.35, 7.0, .2, 0, 7.45, OAK); crate('a', .9, -.25, .5, 7.0)
    pipe('a', 'steel', [(1.6, .6, 8.7), (1.95, .6, 8.75), (1.95, .6, 8.55)], .018, IRON, 6); pipe('a', 'steel', [(1.95, .6, 8.55), (1.95, .6, 8.35)], [.05, .13], IRON, 12)
def booth():
    """a toll booth: rounded corners, a window one talks through, a slot one pays into, and a roof larger than it is"""
    box('a', 'plain', -1.5, -1.2, 0, 1.5, 1.2, .18, CONC); [box('a', 'plain', x0, -1.21, .0, x0 + .3, 1.21, .185, YEL if i % 2 else (.03, .03, .03)) for i, x0 in enumerate([-1.5 + .3 * k for k in range(10)])]
    W, D = 1.15, .88; box('a', 'paint', -W, -D, .18, W, D, 1.10, CREAM); box('a', 'paint', -W - .01, -D - .01, .62, W + .01, D + .01, .80, BLUE)
    face('a', 'pane', [(-W + .05, D - .03, 1.10), (W - .05, D - .03, 1.10), (W - .05, D - .03, 2.25), (-W + .05, D - .03, 2.25)], (.05, .075, .07)); face('a', 'pane', [(W - .03, -D + .05, 1.10), (W - .03, D - .05, 1.10), (W - .03, D - .05, 2.25), (W - .03, -D + .05, 2.25)], (.045, .065, .06))
    for x in (-W + .04, -.35, .35, W - .04): beam('a', 'paint', (x, D - .01, 1.1), (x, D - .01, 2.3), .07, .06, CREAM, up=(0, 1, 0))
    for z in (-D + .04, 0, D - .04): beam('a', 'paint', (W - .01, z, 1.1), (W - .01, z, 2.3), .07, .06, CREAM, up=(1, 0, 0))
    [box('a', 'paint', -W, s * D - .03, h, W, s * D + .03, h + .09, CREAM) for s in (-1, 1) for h in (1.08, 2.24)]; box('a', 'steel', -.33, D - .0, 1.08, .33, D + .30, 1.12, GALV); box('a', 'plain', -.13, D + .01, .88, .13, D + .05, .98, (.01, .01, .01)); box('a', 'steel', -.17, D, .84, .17, D + .04, 1.02, GALV)
    rbox(-1.45, -1.15, 2.33, 1.45, 1.20, 2.60, (.44, .40, .30)); box('a', 'plain', -1.0, 1.20, 2.36, 1.0, 1.24, 2.58, (.02, .02, .02)); label('STOP AND PAY', 0, 1.25, 2.47, .19, (.55, .40, .06), 'plain', 'Barlow', .004); pipe('a', 'steel', [(.9, -.6, 2.6), (.9, -.6, 3.1)], .05, IRON, 8); pipe('a', 'steel', [(.9, -.6, 3.1), (.9, -.6, 3.2)], [.12, .02], IRON, 8)
    [holed((R.uniform(-.9, .9), D + .01, R.uniform(.3, .6)), (0, 1, 0), .025) for _ in range(5)]; grass(110, -1.5, 1.1, 1.5, 1.45, .35)
# ---------------------------------------------------------------- the pumpjack
def jack(k):
    """a nodding donkey: k of eight positions of one stroke. The head hangs over the well at +x, the cranks turn at -x"""
    def build():
        R.seed(31); t = 2 * math.pi * k / 8; tilt = math.radians(17) * math.sin(t); P = (.35, 3.55); c, s = math.cos(tilt), math.sin(tilt); B = lambda u, v=0.0, z=0.0: (P[0] + c * u - s * v, z, P[1] + s * u + c * v); G, GD = (.075, .135, .095), (.05, .09, .065)
        box('a', 'plain', -3.3, -.75, 0, 1.5, .75, .28, CONC); [beam('a', 'steel', (-3.2, z, .38), (1.3, z, .38), .16, .20, G) for z in (-.5, .5)]; [beam('a', 'steel', (x, -.5, .38), (x, .5, .38), .14, .16, GD) for x in (-3.0, -2.0, -.6, .9)]
        for z in (-.5, .5):                                                                 # the tower
            [beam('a', 'steel', (x, z * 1.15, .45), (P[0], z * .32, P[1] - .1), .14, .12, G) for x in (-.55, 1.15)]; beam('a', 'steel', (-.15, z * .85, 1.7), (.80, z * .85, 1.7), .09, .09, GD)
        beam('a', 'steel', (-.15, -.42, 1.7), (-.15, .42, 1.7), .08, .08, GD); beam('a', 'steel', (.8, -.42, 1.7), (.8, .42, 1.7), .08, .08, GD); ladder(1.02, .0, .4, 3.0, (1, 0), .4); box('a', 'steel', P[0] - .22, -.28, P[1] - .18, P[0] + .22, .28, P[1] + .02, GD); pipe('a', 'steel', [(P[0], -.34, P[1]), (P[0], .34, P[1])], .10, IRON, 12)
        beam('a', 'steel', B(-2.5, .22), B(2.15, .22), .22, .34, G, up=(-s, 0, c)); [beam('a', 'steel', B(-2.5, h), B(2.15, h), .30, .05, GD, up=(-s, 0, c)) for h in (.05, .40)]        # the beam
        arc_ = [(2.35 + .62 * math.cos(a) - .62 + .25, .2 + 1.30 * math.sin(a)) for a in [math.radians(-48 + 12 * i) for i in range(9)]]                                          # the horse's head
        for z in (-.13, .13): face('a', 'steel', [B(2.0, .55, z), B(2.0, -.1, z)] + [B(u, v, z) for u, v in arc_], tone(REDW, .1))
        for (u, v), (u2, v2) in zip(arc_, arc_[1:]): face('a', 'steel', [B(u, v, -.13), B(u, v, .13), B(u2, v2, .13), B(u2, v2, -.13)], (.24, .04, .028))
        hx, hh = 2.72, .2; top = B(arc_[3][0], arc_[3][1]); [pipe('a', 'plain', [B(*arc_[6], z), B(*arc_[3], z), (P[0] + 2.47, z, 1.75 + 1.05 * math.sin(tilt))], .012, (.05, .05, .05), 4) for z in (-.07, .07)]; xw = P[0] + 2.47; box('a', 'steel', xw - .10, -.12, 1.68 + 1.05 * math.sin(tilt), xw + .10, .12, 1.76 + 1.05 * math.sin(tilt), IRON)
        pipe('a', 'steel', [(xw, 0, .9), (xw, 0, 1.70 + 1.05 * math.sin(tilt))], .018, (.55, .55, .55), 7)                                                                         # rod and well head
        pipe('a', 'steel', [(xw, 0, 0), (xw, 0, .25), (xw, 0, .26), (xw, 0, .55), (xw, 0, .56), (xw, 0, .92)], [.20, .20, .13, .13, .19, .10], tone(IRON, .2), 14); pipe('a', 'steel', [(xw, 0, .45), (xw, .7, .45), (xw, .7, .12), (xw - 1.0, .95, .12)], .05, RUST, 8); torus('a', 'steel', (xw, .42, .62), .11, .016, REDW, 2, 14, 5); pipe('a', 'plain', [(xw, 0, .004), (xw, 0, .012)], .62, (.018, .015, .012), 16)
        box('a', 'steel', -2.5, -.34, .48, -1.55, .34, 1.35, G); pipe('a', 'steel', [(-1.95, -.62, 1.05), (-1.95, .62, 1.05)], .09, IRON, 12)                                       # gearbox, cranks, weights
        C = (-1.95, 1.05); a = t + math.pi / 2; d = (math.cos(a), math.sin(a)); tail = B(-2.4, .05); rod = (C[0] + d[0] * .62, C[1] + d[1] * .62)
        for z in (-.58, .58):
            beam('a', 'steel', (C[0] + d[0] * .78, z, C[1] + d[1] * .78), (C[0] - d[0] * 1.15, z, C[1] - d[1] * 1.15), .24, .09, GD, up=(0, 1, 0)); q = [(C[0] - d[0] * (.95 - .0) + (d[0] * math.cos(w) * .30 - d[1] * math.sin(w) * .46), C[1] - d[1] * .95 + (d[1] * math.cos(w) * .30 + d[0] * math.sin(w) * .46)) for w in [2 * math.pi * i / 14 for i in range(14)]]
            o = 1 if z > 0 else -1; face('a', 'steel', [(x, z + o * .16, max(.12, h)) for x, h in q], tone(REDW, .1)); face('a', 'steel', [(x, z + o * .05, max(.12, h)) for x, h in q], REDW); [face('a', 'steel', [(x, z + o * .05, max(.12, h)), (x2, z + o * .05, max(.12, h2)), (x2, z + o * .16, max(.12, h2)), (x, z + o * .16, max(.12, h))], (.22, .038, .026)) for (x, h), (x2, h2) in zip(q, q[1:] + q[:1])]
            beam('a', 'steel', (rod[0], z + o * .05, rod[1]), (tail[0], z + o * .02, tail[2]), .08, .08, G); pipe('a', 'steel', [(rod[0], z - .06, rod[1]), (rod[0], z + .14, rod[1])], .07, IRON, 10)
        pipe('a', 'steel', [(tail[0], -.64, tail[2]), (tail[0], .64, tail[2])], .065, IRON, 10); box('a', 'paint', -3.25, -.34, .46, -2.62, .34, 1.00, (.30, .20, .05)); pipe('a', 'steel', [(-2.95, -.38, .74), (-2.95, .38, .74)], .22, IRON, 14); pipe('a', 'steel', [(-3.1, .2, 1.0), (-3.1, .2, 1.45), (-3.22, .2, 1.50)], .045, RUST, 8); grass(160, -3.3, .8, 1.6, 1.15, .45); leaves(60, -3.3, .7, -1.0, .9, .25, .09)
    return build
# ---------------------------------------------------------------- the mill
def trunk(a, b, r, col=(.115, .080, .050), cut=PALE):
    a, b = Vector(a), Vector(b); n = 5; pipe('a', 'wood', [a + (b - a) * i / n + Vector((0, R.uniform(-.015, .015), R.uniform(-.01, .01))) for i in range(n + 1)], [r * (1 - .06 * i / n) * R.uniform(.97, 1.03) for i in range(n + 1)], tone(col, .2), 14, cap=False); d = (b - a).normalized() * .004
    for p, s in ((a, -1), (b, 1)):
        q = r * (1 if s < 0 else .94); pipe('a', 'plain', [p + d * s, p + d * 2 * s], q, tone(cut, .12), 14); [pipe('a', 'plain', [p + d * (2 + i) * s, p + d * (2.5 + i) * s], q * f, tuple(c * g for c in cut), 14) for i, (f, g) in enumerate(((.86, .80), (.80, 1.0), (.56, .82), (.50, 1.0), (.24, .75)))]
def logs():
    """spruce, felled before the sides agreed on whose spruce it was"""
    r = .24; rows = [7, 6, 5, 3]
    for k, n in enumerate(rows): [trunk((-2.4 + R.uniform(-.12, .12), (i - (n - 1) / 2) * r * 2.04, r + k * r * 1.76), (2.4 + R.uniform(-.15, .15), (i - (n - 1) / 2) * r * 2.04, r + k * r * 1.76), r * R.uniform(.88, 1.02)) for i in range(n)]
    for x in (-1.7, 1.7): [beam('a', 'wood', (x, s * 1.85, 0), (x, s * 1.72, 1.5), .12, .12, OAK) for s in (-1, 1)]
    grass(180, -2.5, 1.7, 2.5, 2.1, .5); leaves(90, -2.3, -.6, 2.3, 1.5, .9, .08)
def planks_():
    """boards laid up to dry, with laths between them, and a stone on the lid"""
    for k in range(9):
        h = .16 + .088 * k; [beam('a', 'wood', (-1.95 + R.uniform(-.06, .06), -.56 + .225 * i, h), (1.95 + R.uniform(-.06, .10), -.56 + .225 * i, h), .20, .05, tone(PALE if k > 2 else (.46, .36, .24), .22)) for i in range(6)]
        if k < 8: [beam('a', 'wood', (x, -.66, h + .044), (x, .66, h + .044), .05, .034, OAK) for x in (-1.5, 0, 1.5)]
    [beam('a', 'wood', (x, -.7, .06), (x, .7, .06), .14, .12, OAK) for x in (-1.5, 0, 1.5)]; [box('a', 'steel', -2.1 + 1.06 * i, -.8, .945 + .008 * (i % 2), -1.0 + 1.06 * i, .8, .962 + .008 * (i % 2), tone((.20, .12, .08), .3)) for i in range(4)]; pipe('a', 'plain', [(-.9, .1, .96), (-.9, .1, 1.12), (-.9, .1, 1.16)], [.20, .18, .08], STONE, 8); pipe('a', 'plain', [(1.2, -.2, .96), (1.2, -.2, 1.10)], [.17, .12], STONED, 7); grass(90, -2.0, .7, 2.0, .95, .4)
def saw():
    """the saw: a blade as tall as a child, a carriage on rails with a trunk halfway through it, a belt that goes to an engine"""
    [beam('a', 'wood', (-3.3, z, .36), (3.3, z, .36), .16, .22, OAK) for z in (-.55, .35)]; [beam('a', 'steel', (-3.3, z, .49), (3.3, z, .49), .06, .05, (.30, .28, .25)) for z in (-.55, .35)]; [beam('a', 'wood', (x, -.8, .14), (x, .9, .14), .18, .24, TIMB) for x in (-3.0, -1.5, 0, 1.5, 3.0)]
    [beam('a', 'wood', (x, -.66, .68), (x, .46, .68), .14, .12, OAK) for x in (-2.7, -1.9, -1.1, .9, 1.7)]; [beam('a', 'wood', (-2.9, z, .60), (2.0, z, .60), .12, .10, OAK) for z in (-.55, .35)]; [pipe('a', 'steel', [(x, z - .05, .55), (x, z + .05, .55)], .11, IRON, 12) for x in (-2.6, -1.2, .4, 1.7) for z in (-.55, .35)]
    trunk((-2.75, -.12, 1.02), (1.9, -.12, 1.02), .29); box('a', 'plain', -.35, -.005, .78, 1.95, .018, 1.31, (.02, .015, .01)); [beam('a', 'steel', (x, .28, .74), (x, .16, 1.18), .05, .05, IRON) for x in (-2.2, -.9)]
    n = 44; x0, h0, r = -.35, .86, .62; Q = [(x0 + (r if i % 2 else r * .90) * math.cos(2 * math.pi * (i + (.35 if i % 2 else 0)) / n), .006, h0 + (r if i % 2 else r * .90) * math.sin(2 * math.pi * (i + (.35 if i % 2 else 0)) / n)) for i in range(n)]
    for z in (.0, .012): face('a', 'steel', [(x, z, h) for x, _, h in Q], (.42, .40, .38))
    pipe('a', 'steel', [(x0, -.02, h0), (x0, .05, h0)], .16, (.24, .22, .20), 16); pipe('a', 'steel', [(x0, 0, h0), (x0, 1.35, h0)], .045, IRON, 10); pipe('a', 'steel', [(x0, 1.15, h0), (x0, 1.35, h0)], .26, IRON, 20); [beam('a', 'wood', (x0 + s * .28, .85, 0), (x0 + s * .10, .85, h0), .12, .12, OAK) for s in (-1, 1)]; beam('a', 'wood', (x0 - .3, .85, h0 - .08), (x0 + .3, .85, h0 - .08), .12, .12, OAK)
    [beam('a', 'plain', (x0 + s * .0, 1.25, h0 + s * .26), (2.3, 1.25, .66 + s * .14), .14, .012, (.06, .045, .03)) for s in (-1, 1)]; box('a', 'paint', 1.95, .95, .12, 2.95, 1.55, .92, (.21, .05, .035)); pipe('a', 'steel', [(2.3, .9, .66), (2.3, 1.3, .66)], .14, IRON, 14); pipe('a', 'steel', [(2.7, 1.25, .92), (2.7, 1.25, 1.65), (2.85, 1.25, 1.72)], .05, RUST, 8); [box('a', 'plain', 2.05 + .18 * i, 1.55, .3, 2.15 + .18 * i, 1.56, .75, (.02, .02, .02)) for i in range(4)]
    for i in range(520): a, q = R.uniform(0, 6.28), R.random() ** .6; x, z = x0 + .35 + math.cos(a) * 1.5 * q, .9 + math.sin(a) * .85 * q; h = max(0, .34 * (1 - q)) + .012; box('a', 'plain', x, z, 0 if i < 200 else h - .02, x + .09, z + .05, h, tone(SAW, .25))
# ---------------------------------------------------------------- the seed house
def frame():
    """a cold frame: bricks, two panes one can lift, and what has been coming up in it since March"""
    courses('a', (-1.5, .72), (1.5, .72), 0, .34); courses('a', (1.5, .72), (1.5, -.72), 0, .42); courses('a', (-1.5, -.72), (1.5, -.72), 0, .56); courses('a', (-1.5, .72), (-1.5, -.72), 0, .42); box('a', 'plain', -1.4, -.62, 0, 1.4, .62, .26, EARTH)
    [box('a', 'plain', x - .13, z - .13, 0, x + .13, z + .13, h, tone((.115, .050, .035), .1)) for x, z, h in ((-1.5, .72, .345), (1.5, .72, .345), (1.5, -.72, .565), (-1.5, -.72, .565))]
    for i in range(7):
        for j in range(4): x, z = -1.2 + .40 * i, -.45 + .30 * j; leaves(9 if i < 4 else 5, x - .07, z - .07, x + .07, z + .07, .26, .11 if i < 4 else .07, LEAFL if (i + j) % 3 else LEAF, .12)
    for x0, x1, open_ in ((-1.5, -.02, 0), (.02, 1.5, 1)):
        P = (lambda u, v: (x0 + (x1 - x0) * u, -.78 + 1.56 * v, .62 - .22 * v)) if not open_ else (lambda u, v: (x0 + (x1 - x0) * u, -.76 + 1.05 * v, .60 + 1.05 * v)); [beam('a', 'paint', P(u, 0), P(u, 1), .06, .05, WHITE, up=(0, .2, 1)) for u in (.02, .5, .98)]; [beam('a', 'paint', P(0, v), P(1, v), .06, .05, WHITE, up=(0, .2, 1)) for v in (.02, .5, .98)]
        if not open_: face('a', 'pane', [P(0, .02), P(.5, .02), P(.5, .5), P(0, .5)], (.16, .22, .18))
    beam('a', 'wood', (.7, .30, .36), (.7, .22, 1.52), .04, .04, OAK); beam('a', 'plain', (-1.3, .80, .36), (-1.05, .80, .36), .02, .16, (.5, .48, .4), up=(0, 1, 0)); grass(120, -1.5, .8, 1.5, 1.1, .3)
# ---------------------------------------------------------------- the mast
def mast():
    """twenty-two metres of lattice, dishes, a horn, and a seat halfway up in which somebody listens"""
    box('a', 'plain', -1.3, -1.3, 0, 1.3, 1.3, .5, CONC); H = 22.0; w = lambda h: 1.9 - 1.45 * min(1, h / 18.0); n = 15; hs = [.5 + (H - .5) * (i / n) ** .96 for i in range(n + 1)]; C = lambda h: [(i * w(h) / 2, j * w(h) / 2, h) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i, (a, b) in enumerate(zip(hs, hs[1:])):
        A, B, c = C(a), C(b), (REDW if (i // 2) % 2 == 0 else (.50, .48, .43))
        for k in range(4): beam('a', 'steel', A[k], B[k], .11 - .004 * i, .11 - .004 * i, c); pipe('a', 'steel', [A[k], B[(k + 1) % 4]], .024, c, 5); pipe('a', 'steel', [A[(k + 1) % 4], B[k]], .024, c, 5); pipe('a', 'steel', [B[k], B[(k + 1) % 4]], .022, c, 5)
    ladder(0, .30, .5, 11.0, w=.40); pipe('a', 'steel', [(0, 0, H), (0, 0, H + 2.6)], [.05, .015], GALV, 8); ball((0, 0, H + .25), .14, (.60, .05, .03), 10, 8)
    def dish(x, z, h, r, d):
        u = Vector((d[1], -d[0], 0)); D = Vector((d[0], d[1], 0)); k = 16; o = Vector((x, z, h)); rim = [o + D * .28 * r + (u * math.cos(2 * math.pi * i / k) + Vector((0, 0, 1)) * math.sin(2 * math.pi * i / k)) * r for i in range(k)]; mid = [o + D * .06 * r + (u * math.cos(2 * math.pi * i / k) + Vector((0, 0, 1)) * math.sin(2 * math.pi * i / k)) * r * .5 for i in range(k)]
        for i in range(k): j = (i + 1) % k; plate([rim[i], rim[j], mid[j], mid[i]], (.46, .45, .41)); plate([mid[i], mid[j], o], (.40, .39, .35))
        pipe('a', 'steel', [o, o + D * .62 * r], .025, GALV, 6); pipe('a', 'steel', [o + D * .55 * r, o + D * .68 * r], .07, IRON, 8); pipe('a', 'steel', [o, o - D * .35], .05, GALV, 6)
    dish(.55, .75, 14.2, .85, (.3, .95)); dish(.85, -.2, 12.0, .62, (1, .1)); dish(-.3, .62, 17.2, .55, (-.5, .86)); [pipe('a', 'steel', [(s * 1.5, 0, 19.4 + .5 * i), (-s * 1.5, 0, 19.4 + .5 * i)], .02, GALV, 5) for i in range(4) for s in (1,)]; [pipe('a', 'steel', [(x, -.5, 19.2), (x, .5, 19.2)], .016, GALV, 5) for x in (-1.4, -.9, -.4, .4, .9, 1.4)]
    for i in range(7): beam('a', 'wood', (-1.15, -1.05 + .34 * i, 9.02), (1.15, -1.05 + .34 * i, 9.02), .32, .05, TIMB)                       # the seat
    [pipe('a', 'steel', [(x, z, 9.0), (x, z, 10.1)], .022, IRON, 5) for x in (-1.1, 1.1) for z in (-1.1, 1.1)]; [pipe('a', 'steel', [(-1.1, s * 1.1, h), (1.1, s * 1.1, h)], .018, IRON, 5) for s in (-1, 1) for h in (9.6, 10.1)]; [pipe('a', 'steel', [(s * 1.1, -1.1, h), (s * 1.1, 1.1, h)], .018, IRON, 5) for s in (-1, 1) for h in (9.6, 10.1)]; tarp([(-1.2, 1.12, 10.05), (1.2, 1.12, 10.05), (1.2, 1.14, 9.1), (-1.2, 1.14, 9.1)], (.12, .125, .085), .03); tarp([(-1.3, -1.2, 11.5), (1.3, -1.2, 11.5), (1.3, 1.25, 11.2), (-1.3, 1.25, 11.2)], (.17, .14, .085), .2)
    for x, z in ((1.25, .2), (.3, 1.25)): pipe('a', 'plain', [(x * .5, z * .5, 9.0), (x, z, 4.0), (x * .9, z * .95, .55)], .02, (.02, .02, .02), 5)
    box('a', 'steel', .62, .72, .5, 1.22, 1.16, 1.75, (.17, .19, .15)); label('DANGER', .92, 1.17, 1.3, .15, (.50, .36, .04), 'plain', 'Barlow', .004); grass(140, -1.4, 1.2, 1.4, 1.6, .45)
# ---------------------------------------------------------------- the silo
def silo():
    """three concrete tubes under one roof, and up the front the lift that used to fill them"""
    Hh = 11.5; r = 2.0
    for i, x in enumerate((-4.1, 0, 4.1)):
        k = 34
        for j in range(12): h0, h1 = Hh * j / 12, Hh * (j + 1) / 12; pipe('a', 'plain', [(x, 0, h0 + .02), (x, 0, h1)], r + R.uniform(-.012, .012), tone(CONC, .10), k, .05); pipe('a', 'plain', [(x, 0, h1 - .03), (x, 0, h1 + .03)], r - .012, (.19, .18, .16), k)
        torus('a', 'steel', (x, 0, 3.4), r + .02, .025, RUST, 2, k, 5); torus('a', 'steel', (x, 0, 7.6), r + .02, .025, RUST, 2, k, 5)
    for x in (-2.05, 2.05): box('a', 'plain', x - .5, -1.3, 0, x + .5, 1.15, Hh - .1, tone((.24, .23, .205), .08))
    box('a', 'plain', -6.3, -2.2, Hh, 6.3, 2.2, Hh + .28, (.26, .25, .22)); box('a', 'steel', -6.1, -1.5, Hh + .28, 6.1, 1.5, Hh + 2.7, (.20, .21, .19)); n = 46
    for i in range(n): x = -6.1 + 12.2 * (i + .5) / n; box('a', 'steel', x - .06, 1.5, Hh + .30, x + .06, 1.55, Hh + 2.68, tone((.22, .23, .205), .18))
    for i in range(12): z = -1.5 + 3.0 * (i + .5) / 12; box('a', 'steel', 6.1, z - .06, Hh + .30, 6.15, z + .06, Hh + 2.68, tone((.22, .23, .205), .18))
    plate([(-6.4, -1.8, Hh + 2.7), (6.4, -1.8, Hh + 2.7), (6.4, 0, Hh + 3.5), (-6.4, 0, Hh + 3.5)], (.15, .15, .14)); plate([(-6.4, 1.8, Hh + 2.7), (6.4, 1.8, Hh + 2.7), (6.4, 0, Hh + 3.5), (-6.4, 0, Hh + 3.5)], (.17, .165, .15)); plate([(6.3, -1.8, Hh + 2.7), (6.3, 1.8, Hh + 2.7), (6.3, 0, Hh + 3.5)], (.17, .17, .15))
    for x in (-4.4, -1.5, 1.5, 4.4): face('a', 'pane', [(x - .55, 1.57, Hh + 1.2), (x + .55, 1.57, Hh + 1.2), (x + .55, 1.57, Hh + 2.2), (x - .55, 1.57, Hh + 2.2)], (.03, .04, .04)); [box('a', 'steel', x + s * .55 - .03, 1.55, Hh + 1.15, x + s * .55 + .03, 1.60, Hh + 2.25, GALV) for s in (-1, 0, 1)]
    label('BARLEY', 0, 1.96 if False else 1.62, Hh + .75, .1, CRM) if False else None; lattice((2.05, 1.75, 0), (2.05, 1.75, Hh + .3), .8, 11, .04, IRON); box('a', 'steel', 1.75, 1.45, 1.0, 2.35, 2.05, Hh + 1.6, (.19, .17, .145)); ladder(-2.05, 1.30, .2, Hh + .3, w=.5)
    for x in (-4.1, 0, 4.1): pipe('a', 'steel', [(x, 1.90, 1.9), (x, 2.35, 1.35)], [.28, .20], IRON, 12); box('a', 'steel', x - .35, 1.85, .05, x + .35, 2.03, 1.15, tone((.19, .10, .05), .2))
    for s, x in (('1', -4.1), ('2', 0), ('3', 4.1)): label(s, x, 2.02, 9.3, 1.3, (.45, .43, .37), 'plain', 'Barlow', .02)
    for i in range(420): a, q = R.uniform(0, 6.28), R.random() ** .6; x, z = -4.1 + math.cos(a) * 1.3 * q, 2.5 + math.sin(a) * .6 * q; h = .30 * (1 - q) + .01; box('a', 'plain', x, z, 0, x + .07, z + .05, h, tone((.34, .25, .12), .25))
    grass(420, -6.2, 1.7, 6.2, 2.6, .5); leaves(300, -6.0, 1.4, -2.4, 2.0, 0, .14, LEAF, 4.2)
# ---------------------------------------------------------------- the chapel
def steeple():
    """a bell tower of field stones, nine metres, with its bell"""
    w, H = 1.35, 7.2; n = 30
    for i in range(n):
        h0, h1 = H * i / n, H * (i + 1) / n
        if 5.35 < (h0 + h1) / 2 < 6.75: [box('a', 'plain', x - .28, z - .28, h0, x + .28, z + .28, h1 - .012, tone(STONE, .22)) for x in (-w + .28, w - .28) for z in (-w + .28, w - .28)]; continue
        for s in (0, 1):
            x = -w
            while x < w - .02: e = min(w, x + R.uniform(.30, .72)); (box('a', 'plain', x, w - .3, h0, e - .015, w + R.uniform(-.01, .02), h1 - .015, tone(STONE, .30)) if s == 0 else box('a', 'plain', w - .3, x, h0, w + R.uniform(-.01, .02), e - .015, h1 - .015, tone(STONE, .30))); x = e
        box('a', 'plain', -w + .02, -w + .02, h0, w - .03, w - .03, h1, (.15, .135, .115))
    for z in (w,): box('a', 'plain', -.42, w - .02, 0, .42, w + .025, 1.75, (.012, .010, .008)); [beam('a', 'plain', (s * .50, w, 0), (s * .50, w, 1.8), .18, .16, STONED) for s in (-1, 1)]; beam('a', 'plain', (-.62, w, 1.88), (.62, w, 1.88), .20, .20, STONED); [beam('a', 'wood', (-.36 + .18 * i, w - .0, .02), (-.36 + .18 * i, w - .0, 1.74), .17, .05, tone((.17, .10, .06), .2), up=(0, 1, 0)) for i in range(5)]
    for x, z, a in ((0, w + .01, 0), (w + .01, 0, 1)): (box('a', 'plain', -.14, w - .01, 3.6, .14, w + .02, 4.5, (.012, .012, .012)) if not a else box('a', 'plain', w - .01, -.14, 3.6, w + .02, .14, 4.5, (.012, .012, .012)))
    box('a', 'plain', -w - .10, -w - .10, 5.22, w + .10, w + .10, 5.36, STONED); box('a', 'plain', -w - .10, -w - .10, 6.78, w + .10, w + .10, 6.95, STONED); beam('a', 'wood', (-w + .2, 0, 6.62), (w - .2, 0, 6.62), .16, .16, OAK); pipe('a', 'brass', [(0, 0, 6.52), (0, 0, 6.40), (0, 0, 6.15), (0, 0, 5.90), (0, 0, 5.74)], [.08, .22, .30, .36, .50], (.20, .13, .05), 20); pipe('a', 'steel', [(0, 0, 5.9), (0, 0, 5.62)], .05, IRON, 8); pipe('a', 'plain', [(.1, .2, 5.7), (.12, .22, 5.36)], .012, TIMBL, 5)
    A = [(-w - .22, -w - .22, 6.95), (w + .22, -w - .22, 6.95), (w + .22, w + .22, 6.95), (-w - .22, w + .22, 6.95)]; top = Vector((0, 0, 9.6))
    for k in (1, 2):
        p, q = Vector(A[k]), Vector(A[(k + 1) % 4])
        for i in range(16):
            a0, a1 = i / 16, (i + 1) / 16; L0, R0, L1, R1 = p.lerp(top, a0), q.lerp(top, a0), p.lerp(top, a1), q.lerp(top, a1); m = max(1, int((R0 - L0).length / .22)); [face('a', 'plain', [L0.lerp(R0, j / m), L0.lerp(R0, (j + 1) / m), L1.lerp(R1, (j + 1) / m), L1.lerp(R1, j / m)], tone(SLATE, .35)) for j in range(m) if R.random() > .035]
    pipe('a', 'steel', [(0, 0, 9.5), (0, 0, 10.5)], .03, IRON, 6); pipe('a', 'steel', [(-.26, 0, 10.2), (.26, 0, 10.2)], .03, IRON, 6); leaves(220, -1.4, 1.2, .2, 1.5, 0, .12, LEAF, 3.4); grass(150, -1.4, 1.3, 1.4, 1.75, .45)
# ---------------------------------------------------------------- the loco shed
def turntable():
    """a pit, a rail round its floor, and a bridge that can be turned by two people who agree"""
    n, r = 56, 6.6; ring = lambda q, h: [(q * math.cos(2 * math.pi * i / n), q * math.sin(2 * math.pi * i / n), h) for i in range(n)]; A, B, C = ring(r, .03), ring(r - .35, .03), ring(r - .36, .012)
    for i in range(n): j = (i + 1) % n; face('a', 'plain', [A[i], A[j], B[j], B[i]], tone((.27, .25, .22), .18)); face('a', 'plain', [B[i], B[j], (0, 0, .010)], tone((.060, .055, .048), .12))
    P = ring(r - .75, .03); [beam('a', 'steel', P[i], P[(i + 1) % n], .07, .03, (.17, .11, .08)) for i in range(n)]; a = math.radians(0); [beam('a', 'steel', (-r + .2, z, .06), (r - .2, z, .06), .22, .06, IRON) for z in (-1.25, 1.25)]
    for i in range(44): x = -r + .35 + (2 * r - .7) * (i + .5) / 44; beam('a', 'wood', (x, -1.6, .09), (x, 1.6, .09), .24, .05, tone(SLEEP, .35))
    [beam('a', 'steel', (-r + .2, z, .14), (r - .2, z, .14), .08, .07, (.33, .29, .26)) for z in (-.72, .72)]; pipe('a', 'steel', [(0, 0, .1), (0, 0, .16)], .5, IRON, 20); [beam('a', 'wood', (s * (r - .9), 1.5, .15), (s * (r - .9), 3.6, .55), .12, .12, OAK) for s in (-1, 1)]; grass(160, -5.4, 2.4, 5.0, 4.6, .3); leaves(120, -5, -5, 4, -2.5, .02, .10)
# ---------------------------------------------------------------- the book bus
def bus():
    """a library on wheels, 11 metres, its side let down; inside the shelves are still full"""
    L, W, h0, H = 5.5, 1.25, .42, 3.15; G, K = GREENB, CREAM
    for x in (-3.3, 2.9): [wheel(x, s * (W - .12), .48, .47, .28, GALV, s, .15, 8) for s in (-1, 1)]
    box('a', 'paint', -L, -W, h0, L, -W + .05, H, K); box('a', 'paint', -L, -W, h0, -L + .05, W, H, K); box('a', 'plain', -L, -W, h0, L, W, h0 + .32, (.05, .05, .045))
    def side(x0, x1, a, b, col): box('a', 'paint', x0, W - .05, a, x1, W, b, col)
    side(-L, -2.0, h0 + .0, H, K); side(2.55, L, h0, H, K); side(-2.0, 2.55, 2.75, H, K); side(-2.0, 2.55, h0, .95, G); [box('a', 'paint', x0, W - .045, h0, x1, W + .008, .95, G) for x0, x1 in ((-L, -3.95), (-2.65, -2.0), (2.55, 2.25 + .0), (3.55, L))]; [box('a', 'paint', x0, W - .045, 2.72, x1, W + .008, 2.82, G) for x0, x1 in ((-L, L),)]
    box('a', 'paint', L - .05, -W, h0, L, W, 1.35, G); box('a', 'paint', L - .05, -W, 2.55, L, W, H, K); face('a', 'pane', [(L + .01, -W + .1, 1.35), (L + .01, W - .1, 1.35), (L - .10, W - .1, 2.55), (L - .10, -W + .1, 2.55)], (.05, .075, .07)); [beam('a', 'paint', (L, z, 1.33), (L - .09, z, 2.57), .08, .06, K) for z in (-W + .04, 0, W - .04)]
    [(torus('a', 'steel', (L + .02, z, .82), .15, .03, GALV, 0, 16, 6), pipe('a', 'plain', [(L + .0, z, .82), (L + .03, z, .82)], .14, (.50, .48, .36), 14)) for z in (-.85, .85)]; box('a', 'steel', L, -W - .02, .38, L + .12, W + .02, .60, GALV); box('a', 'plain', L + .02, -.35, .62, L + .03, .35, .80, (.5, .48, .42))
    for x0, x1 in ((-5.2, -3.9), (-3.7, -2.25), (3.9, 5.2)): face('a', 'pane', [(x0, W + .012, 1.45), (x1, W + .012, 1.45), (x1, W + .012, 2.45), (x0, W + .012, 2.45)], (.05, .07, .065)); [beam('a', 'paint', (x, W + .01, 1.42), (x, W + .01, 2.48), .06, .03, K, up=(0, 1, 0)) for x in (x0, x1)]; [beam('a', 'paint', (x0, W + .01, h), (x1, W + .01, h), .03, .06, K, up=(0, 0, 1)) for h in (1.43, 2.47)]
    face('a', 'pane', [(2.75, W + .012, .7), (3.5, W + .012, .7), (3.5, W + .012, 2.5), (2.75, W + .012, 2.5)], (.045, .06, .055)); beam('a', 'paint', (3.12, W + .01, .6), (3.12, W + .01, 2.55), .06, .03, K, up=(0, 1, 0))
    box('a', 'plain', -2.0, -W + .06, .74, 2.55, W - .05, .78, (.20, .15, .10)); box('a', 'plain', -2.0, -W + .05, .78, 2.55, -W + .09, 2.75, (.09, .06, .04))                                    # inside: shelves, three boards high
    B = .05
    for k in range(4):
        h = .84 + .38 * k; beam('a', 'wood', (-1.98, B, h), (2.53, B, h), .36, .04, OAK); x = -1.9
        while x < 2.42:
            if R.random() < .05: x += R.uniform(.1, .25); continue
            w, t = R.uniform(.025, .065), R.uniform(.20, .31); box('a', 'plain', x, B - .12, h + .02, x + w - .004, B + .14, h + .02 + t, tone(R.choice(((.24, .05, .035), (.06, .12, .08), (.05, .07, .15), (.30, .22, .10), (.36, .32, .24), (.12, .07, .05))), .3)); x += w
    [beam('a', 'wood', (x, B, .78), (x, B, 2.02), .05, .36, OAK, up=(0, 1, 0)) for x in (-2.0, -.5, 1.0, 2.5)]
    for i in range(7): x = -1.6 + .6 * i; h = .78; z = .72 + .1 * (i % 2); [box('a', 'plain', x - .13, z - .1, h + .05 * j, x + .13, z + .1, h + .05 * j + .045, tone(R.choice(((.24, .05, .035), (.06, .12, .08), (.05, .07, .15), (.30, .22, .10), (.36, .32, .24))), .3)) for j in range(R.randint(2, 7))]
    for i in range(18): z = W + .05 + 1.5 * (i + .5) / 18; beam('a', 'wood', (-2.0, z, .78 - .012 * i), (2.55, z, .78 - .012 * i), .085, .03, tone(TIMB, .2))                                       # the side, let down as a counter
    [beam('a', 'steel', (x, W + 1.45, 0), (x, W + 1.45, .58), .05, .05, IRON) for x in (-1.8, .3, 2.35)]; [pipe('a', 'steel', [(x, W, 2.0), (x, W + 1.2, .66)], .012, IRON, 5) for x in (-1.98, 2.53)]
    tarp([(-2.2, W, 2.95), (-.55, W, 2.95), (-.55, W + 1.5, 2.55), (-2.2, W + 1.5, 2.55)], (.24, .055, .035), .10); [pipe('a', 'steel', [(x, W + 1.45, 0), (x, W + 1.45, 2.58)], .025, IRON, 6) for x in (-2.15, -.6)]
    for i in range(9): x = R.uniform(-1.8, 2.3); z = W + R.uniform(.2, 1.2); h = .80 - .15 * (z - W); [box('a', 'plain', x - .12, z - .09, h + .045 * j, x + .12 + R.uniform(-.02, .02), z + .09, h + .045 * j + .04, tone(R.choice(((.24, .05, .035), (.06, .12, .08), (.05, .07, .15), (.30, .22, .10))), .3)) for j in range(R.randint(1, 4))]
    rbox(-L + .0, -W, H, L - .0, W, H + .20, (.46, .42, .32), .09); box('a', 'steel', -3.5, -.5, H + .2, -2.2, .5, H + .42, GALV); [box('a', 'plain', -1.5 + 1.1 * i, -.6, H + .2, -.6 + 1.1 * i, .6, H + .38 + .1 * (i % 2), tone((.16, .14, .10), .3)) for i in range(4)]; label('READING ROOM', -.0 + .28, W + .02, 3.0, .30, GREENB, 'plain', 'Barlow', .006); label('47', 4.55, W + .02, 1.18, .30, GREENB, 'plain', 'Barlow', .006)
    leaves(260, -5.4, -1.2, -3.0, 1.2, H + .2, .12, LEAF, .1); leaves(150, -5.5, W - .02, -4.0, W + .12, .4, .12, LEAF, 2.6); grass(320, -5.4, W + .05, 5.4, W + .6, .5)
# ---------------------------------------------------------------- the lock
UPW, LOW = -.45, -1.75                 # where the water stands above the lock, and below it
def hid(x, edge, d=.8165): return -d * max(0.0, edge - x)      # how deep one can see beside a bank at `edge`: what lies lower there is behind it
def lockgate(open_):
    """one pair of gates across six metres of water, three metres deep, with the walk on top; the long beams are what one pushes"""
    def build():
        for s in (-1, 1):
            hinge = Vector((s * 3.2, 0, 0)); a = math.radians(18 if not open_ else 84); d = Vector((-s * math.cos(a), -math.sin(a), 0)); L = 3.36; e = hinge + d * L; bot = -1.95 if not (open_ and s > 0) else -.05
            deep = lambda q: max(bot, hid(q.x, 3.02)) if s > 0 else bot
            o = Vector((d.y, -d.x, 0)) * (-.15 if s > 0 else .15); wet = lambda h, c: tuple(v * (1.0 if h > -.4 else .62) * (1 if i != 1 else 1.0 if h > -.4 else 1.25) for i, v in enumerate(c))
            for h in (-1.75, -1.15, -.55, .05, .55, .98):
                t0 = next((t / 40 for t in range(41) if deep(hinge + d * L * t / 40) <= h + .05), None)
                if t0 is not None: beam('a', 'wood', hinge + d * L * t0 + Vector((0, 0, h)), e + Vector((0, 0, h)), .26, .24, tone(wet(h, (.115, .085, .055)), .2))
            n = 15
            for i in range(n):
                c = hinge + d * L * (i + .5) / n + o; lo = deep(c)
                for h0, h1 in ((lo, min(-.45, 1.1)), (max(lo, -.45), 1.10)):
                    if h1 - h0 > .04: beam('a', 'wood', c + Vector((0, 0, h0)), c + Vector((0, 0, h1)), .06, L / n - .014, tone(wet(h0, (.105, .088, .052)), .3), up=(d.x, d.y, 0))
            for h in (-1.45, -.15, .80):                                                     # iron straps across the boards, with their bolts
                t0 = next((t / 40 for t in range(41) if deep(hinge + d * L * t / 40) <= h), None)
                if t0 is not None: beam('a', 'steel', hinge + d * L * t0 + o * 1.25 + Vector((0, 0, h)), e + o * 1.25 + Vector((0, 0, h)), .03, .12, IRON); bolts(tuple(hinge + d * L * (t0 + .03) + o * 1.5 + Vector((0, 0, h))), tuple(e + o * 1.5 + Vector((0, 0, h))), 7, .03, IRON)
            [beam('a', 'steel', q + Vector((0, 0, max(bot, deep(q)))), q + Vector((0, 0, 1.18)), .30, .30, IRON) for q in (hinge, e)]
            beam('a', 'wood', hinge - d * 3.0 + Vector((0, 0, 1.30)), e + Vector((0, 0, 1.22)), .30, .30, tone((.50, .47, .40), .1)); q = hinge - d * 3.0 + Vector((0, 0, 1.30)); beam('a', 'plain', q + d * .02, q + d * .62, .33, .33, (.36, .055, .035))
            [beam('a', 'wood', hinge + d * L * (i + .5) / 13 - o * 2.6 + Vector((0, 0, 1.05)), hinge + d * L * (i + .5) / 13 + o * .2 + Vector((0, 0, 1.05)), L / 13 - .02, .05, tone(TIMB, .25)) for i in range(13)]; R0 = [hinge + d * L * t - o * 2.6 for t in (0, .33, .66, 1)]
            [pipe('a', 'steel', [q + Vector((0, 0, 1.05)), q + Vector((0, 0, 2.0))], .020, GALV, 6) for q in R0]; [pipe('a', 'steel', [R0[0] + Vector((0, 0, h)), R0[-1] + Vector((0, 0, h))], .016, GALV, 6) for h in (1.55, 2.0)]
            m = hinge + d * L * .62 + o * 1.3                                                  # the sluice in the leaf: a frame, a board in it, and the rack that lifts it
            if not (open_ and s > 0): [beam('a', 'steel', m + d * k + Vector((0, 0, -1.55)), m + d * k + Vector((0, 0, -.62)), .07, .06, IRON, up=(d.x, d.y, 0)) for k in (-.42, .42)]; beam('a', 'steel', m - d * .46 + Vector((0, 0, -.62)), m + d * .46 + Vector((0, 0, -.62)), .07, .08, IRON); beam('a', 'plain', m - d * .38 + Vector((0, 0, -1.02)), m + d * .38 + Vector((0, 0, -1.02)), .03, .66, (.012, .014, .012))
            beam('a', 'steel', m + Vector((0, 0, max(-.6, bot))), m + Vector((0, 0, 1.75)), .07, .05, GALV)
            if not (open_ and s > 0): [leaves(26, *(lambda c: (c.x - .2, c.y - .02, c.x + .2, c.y + .10))(hinge + d * L * t + o * 1.2), h, .09, (.05, .085, .03), .3) for t, h in ((.45, -.55), (.60, -.5), (.78, -.9), (.92, -.52), (.97, -1.5)) if deep(hinge + d * L * t) < h]
    return build
# ---- the river round it: what one sees of its sides. Faces look to +z (_x) or +x (_y); the edge of the land lies at z = 0
def blocks(x0, x1, h0, h1, z=0.0, rows=5, dark=-1.15, col=STONE):
    """a wall of large stones, wet and green where the water has stood"""
    box('a', 'plain', x0 + .03, z - .30, h0, x1 - .03, z - .05, h1, (.045, .042, .034)); rh = (h1 - h0) / rows
    for r in range(rows):
        a = h0 + rh * r; x = x0
        while x < x1 - .02:
            e = min(x1, x + R.uniform(.55, 1.05)); e = x1 if x1 - e < .3 else e; f = (1.0 if a > dark else .62) * R.uniform(.82, 1.12); g = 1.16 if a < dark + .5 else 1.0
            box('a', 'plain', x + .012, z - .25, a + .012, e - .012, z + R.uniform(-.02, .025), a + rh - .012, (col[0] * f, col[1] * f * g, col[2] * f), .08); x = e
    for _ in range(int((x1 - x0) * 5)): x = R.uniform(x0 + .1, x1 - .1); h = h0 + rh * R.randint(1, rows - 1); leaves(9, x - .14, z, x + .14, z + .06, h - .03, .07, (.055, .085, .028), .16)
def caps(x0, x1, sign=-1, h=.06):
    """the stones along the top: long, flat, hollowed by two hundred years of ropes"""
    x = x0
    while x < x1 - .02:
        e = min(x1, x + R.uniform(.85, 1.35)); e = x1 if x1 - e < .45 else e; f = R.uniform(.86, 1.10); z0, z1 = (-.62, .03) if sign < 0 else (-.03, .62); box('a', 'plain', x + .012, z0 + R.uniform(-.02, .03), -.24, e - .012, z1 + R.uniform(-.015, .015), h + R.uniform(-.012, .012), tuple(c * f for c in (.33, .305, .262)), .06)
        if R.random() < .4: beam('a', 'steel', (e - .12, (z0 + z1) / 2, h + .004), (e + .12, (z0 + z1) / 2, h + .004), .05, .02, RUST)
        x = e
    grass(int((x1 - x0) * 9), x0, *((-.72, x1, -.56) if sign < 0 else (.56, x1, .72)), .22)
def quay(): blocks(-2, 2, -2.05, -.20); caps(-2, 2); pipe('a', 'steel', [(1.05, .03, -.52), (1.05, .10, -.58), (1.05, .10, -.76), (1.05, .04, -.82)], .022, RUST, 6); grass(0, 0, 0, 0, 0)
def quayl():
    """the same with a ladder let into it"""
    blocks(-2, 2, -2.05, -.20); caps(-2, 2); box('a', 'plain', -.42, -.02, -2.05, .42, .03, -.10, (.05, .048, .04)); [beam('a', 'steel', (x, .07, -2.0), (x, .07, .30), .05, .05, RUST) for x in (-.24, .24)]; [pipe('a', 'steel', [(-.24, .07, -1.85 + .29 * i), (.24, .07, -1.85 + .29 * i)], .016, RUST, 6) for i in range(7)]
def cap(): caps(-2, 2, 1)
def turf(n, x0, z0, x1, z1, h=0.0, l=.4, hang=0.0, col=(.115, .165, .045)):
    """blades on a given height; those with `hang` lean over the edge"""
    for _ in range(n):
        x, z = R.uniform(x0, x1), R.uniform(z0, z1); a = R.uniform(0, 6.28); q = l * R.uniform(.45, 1.25); e = R.uniform(.05, .45) * q; dx, dz = math.cos(a), math.sin(a); w = .013; c = tone(col, .35); g = hang * R.uniform(.2, 1.0) * q; top = q * (1 - .9 * hang * R.random())
        face('a', 'plain', [(x - dz * w, z + dx * w, h), (x + dz * w, z - dx * w, h), (x + dx * e * .4 + dz * w * .7, z + dz * e * .4 + g * .5 - dx * w * .7, h + top * .7), (x + dx * e, z + dz * e + g, h + top)], c)
def bank():
    """a bank that the river has cut: a lip of turf, earth with roots in it, stones where the water is. Six metres"""
    k = R.uniform(0, 9); edge = lambda x: .10 * math.sin(x * 1.1 + k) + .07 * math.sin(x * 2.9 + 2 * k); W = lambda t: 1 - abs(t)
    def at(u, v): x = -3 + 6 * u; e = edge(x) * math.sin(math.pi * u); n = .05 * math.sin(x * 7 + v * 9) + .04 * math.sin(x * 13 - v * 17); return (x, e + (-.06 if v < .12 else .02) + .62 * v ** 1.5 + n * (.3 + v), .02 - 2.1 * v)
    grid('a', 'plain', at, 60, 22, (.085, .066, .042), .16)
    for _ in range(46): x = R.uniform(-2.9, 2.9); v = R.uniform(.5, .98); p = at((x + 3) / 6, v); r = R.uniform(.09, .24); ball((p[0], p[1] + .05, p[2]), r, tone((.19, .175, .145) if v < .8 else (.10, .105, .08), .25), 16, 10, (1.2, .8, .7))
    for _ in range(30): x = R.uniform(-2.9, 2.9); p = at((x + 3) / 6, .06); q = R.uniform(.2, .6); pipe('a', 'plain', [(p[0], p[1] + .04, -.05), (p[0] + R.uniform(-.1, .1), p[1] + .12, -.05 - q * .6), (p[0] + R.uniform(-.2, .2), p[1] + .14, -.05 - q)], [.012, .009, .004], (.10, .075, .045), 4)
    for i in range(24): x = -2.95 + 5.9 * (i + .5) / 24; e = edge(x) * math.sin(math.pi * (x + 3) / 6); turf(34, x - .14, e - .16, x + .14, e + .05, 0.0, .34, .9); turf(20, x - .14, e - .42, x + .14, e - .10, 0.0, .40, .0)
    for x in (-2.1, .4, 2.3): p = at((x + 3) / 6, .60); turf(40, x - .3, p[1] + .02, x + .3, p[1] + .22, p[2] + .05, .75, .1, (.10, .13, .045))
def lip():
    """the bank on the near side: nothing but its edge can be seen"""
    for i in range(24): x = -2.95 + 5.9 * (i + .5) / 24; turf(36, x - .14, -.05, x + .14, .32, 0.0, .36, 0.0); turf(14, x - .14, -.10, x + .14, .05, 0.0, .24, 0.0)
def weir_low():
    """the weir, as far as it is under water: a sill of stone, and a floor of planks the river slides down. Twelve metres, its right end behind the pier"""
    box('a', 'plain', -6, -.55, -.9, 6, .02, -.56, (.13, .12, .10)); n = 40
    for i in range(n):
        x = -6 + 12 * (i + .5) / n; lo = hid(x + .15, 6.0); t = min(1.0, max(0.0, (-.56 - lo) / 1.35)) if lo < -.56 else 0.0
        if t > .02: beam('a', 'wood', (x, 0, -.56), (x, 2.2 * t, -.56 - 1.35 * t), 12 / n - .012, .08, tone((.055, .050, .034), .25))
def weir_top():
    """the weir above the water: posts, a beam, the needles that are let down when it is dry, and a walk for whoever does that"""
    for i in range(9):
        x = -5.7 + 1.43 * i; beam('a', 'wood', (x, -.18, -.50), (x, -.18, 1.16), .17, .20, tone((.13, .10, .065), .2), up=(0, 1, 0)); beam('a', 'wood', (x, -1.05, -.44), (x, -.24, .85), .12, .12, tone((.12, .095, .06), .2)); ball((x, -.06, -.46), .13, (.40, .43, .42), 8, 5, (1.3, 1, .5))
    beam('a', 'wood', (-6, -.18, 1.22), (6, -.18, 1.22), .22, .16, tone((.16, .125, .08), .1)); [beam('a', 'wood', (-6 + 12 * (i + .5) / 42, -.92, 1.14), (-6 + 12 * (i + .5) / 42, -.30, 1.14), .25, .045, tone(TIMB, .28)) for i in range(42)]
    [pipe('a', 'steel', [(x, -.90, 1.1), (x, -.90, 2.05)], .020, GALV, 6) for x in (-5.9, -3.9, -1.9, .1, 2.1, 4.1, 5.9)]; [pipe('a', 'steel', [(-5.9, -.90, h), (5.9, -.90, h)], .016, GALV, 6) for h in (1.6, 2.05)]
    for i in (1, 2, 5): x0 = -5.7 + 1.43 * i; [beam('a', 'wood', (x0 + .16 + .16 * k, -.02, -.42), (x0 + .16 + .16 * k, -.12, 1.42 + R.uniform(-.06, .08)), .14, .07, tone((.125, .105, .065), .3), up=(0, 1, 0)) for k in range(8)]                      # needles: boards stood on end, side by side
    [beam('a', 'wood', (4.0 + .15 * k, -.52 - .04 * k, 1.20 + .05 * (k % 2)), (5.9 + .05 * k, -.56 - .03 * k, 1.20 + .05 * (k % 2)), .13, .05, tone(TIMB, .3)) for k in range(4)]
def foot(L):
    """a footbridge, two metres wide: planks on two beams, on trestles that stand in the river. Its deck lies as high as the land"""
    def build():
        n = int(L / .22); [beam('a', 'wood', (-L / 2 + L * (i + .5) / n, -1.02 + R.uniform(-.03, .03), .03), (-L / 2 + L * (i + .5) / n, 1.02 + R.uniform(-.03, .03), .03), L / n - .016, .06, tone(TIMB if i % 9 else (.34, .26, .16), .26)) for i in range(n)]
        for a, b in [(-L / 2 + 1.5 * i, min(L / 2 - .25, -L / 2 + 1.5 * (i + 1))) for i in range(int(L / 1.5 + .99))]: beam('a', 'wood', (a, .86, -.17), (b, .86, -.17), .16, .32, tone((.13, .10, .062), .15))
        for x in [q for q in (-3.0, 0.0, 3.0) if abs(q) < L / 2 - 1] if L > 8 else []:
            beam('a', 'wood', (x, -1.1, -.42), (x, 1.2, -.42), .20, .20, tone((.12, .092, .058), .15)); [beam('a', 'wood', (x, z, LOW - .05), (x, z, -.36), .20, .20, tone((.095, .078, .048), .2), up=(1, 0, 0)) for z in (-.8, .95)]; beam('a', 'wood', (x, -.8, LOW + .15), (x, .95, -.55), .09, .12, tone((.10, .08, .05), .2)); beam('a', 'plain', (x - .0, .95, LOW), (x, .95, LOW + .45), .215, .215, (.05, .062, .026), up=(1, 0, 0))
        if L < 8: pipe('a', 'steel', [(-L / 2 - .5, 0, .035), (-L / 2 - .5, 0, .07)], .75, IRON, 24); pipe('a', 'steel', [(-L / 2 - .5, 0, .07), (-L / 2 - .5, 0, .11)], .16, GALV, 12)      # this one turns: a ring of iron in the stone
    return build
def rail(L):
    """its railing: posts, a hand rail, a rope below it"""
    def build():
        n = int(L / 2); X = [-L / 2 + .12 + (L - .24) * i / n for i in range(n + 1)]; [beam('a', 'wood', (x, 0, -.25), (x, 0, 1.02), .09, .09, tone((.16, .125, .08), .2), up=(1, 0, 0)) for x in X]; beam('a', 'wood', (-L / 2, 0, 1.03), (L / 2, 0, 1.03), .10, .07, tone((.20, .155, .10), .1))
        for a, b in zip(X, X[1:]): pipe('a', 'plain', [(a + (b - a) * t / 8, .05, .55 - .07 * math.sin(math.pi * t / 8)) for t in range(9)], .018, (.24, .20, .13), 6)
    return build
# ---- what goes together: stores under a roof, somewhere to work, an engine that is connected to something. Nothing of this kind lies about on its own
def store():
    """stores: a floor of planks, a wall at the back, a roof of tin; crates, sacks and cans in rows. Four metres by two"""
    [beam('a', 'wood', (-1.95 + .26 * i, -.85, .09), (-1.95 + .26 * i, .80, .09), .24, .05, tone(TIMB, .25)) for i in range(16)]; [beam('a', 'wood', (-2.0, z, .04), (2.0, z, .04), .10, .08, OAK) for z in (-.7, 0, .7)]
    [beam('a', 'wood', (x, z, 0), (x, z, 2.30 if z < 0 else 1.98), .11, .11, tone(OAK, .15), up=(1, 0, 0)) for x in (-1.92, 0, 1.92) for z in ((-.88, .74) if x else (-.88,))]; [beam('a', 'wood', (-1.98, -.94, .30 + .19 * i), (1.98, -.94, .30 + .19 * i), .03, .17, tone(TIMB, .3)) for i in range(10)]
    [beam('a', 'wood', (x, -1.05, 2.36), (x, .92, 2.02), .08, .10, OAK) for x in (-1.9, 0, 1.9)]; W = .62
    for i in range(7): x = -2.08 + W * i * .97; c = tone((.20, .135, .09) if i % 3 == 1 else (.25, .25, .24), .2); [face('a', 'steel', [(x + W * j / 8, -1.10, 2.43 + .02 * (j % 2)), (x + W * (j + 1) / 8, -1.10, 2.43 + .02 * ((j + 1) % 2)), (x + W * (j + 1) / 8, .98, 2.07 + .02 * ((j + 1) % 2)), (x + W * j / 8, .98, 2.07 + .02 * (j % 2))], tone(c, .05)) for j in range(8)]
    [box('a', 'plain', x, z, 2.24 - z * .17, x + .22, z + .16, 2.36 - z * .17, tone(STONED, .2)) for x, z in ((-1.5, .2), (.6, -.5), (1.5, .45))]
    crate('a', -1.45, .22, .78, .12); crate('a', -.62, .26, .70, .12); crate('a', -1.36, .18, .56, .90, None, .2); crate('a', -.60, -.45, .74, .12)
    for r, (n, x0) in enumerate(((3, .18), (2, .42))): [pipe('a', 'plain', [(x0 + .46 * i, .58 - .05 * r, .24 + .22 * r), (x0 + .46 * i, .45 - .05 * r, .25 + .22 * r), (x0 + .46 * i, .10, .26 + .22 * r), (x0 + .46 * i, -.08, .24 + .22 * r)], [.07, .18, .19, .08], tone((.33, .28, .19), .14), 10) for i in range(n)]
    for i, c in enumerate(((.10, .13, .07), (.30, .05, .03), (.10, .13, .07))): x = 1.34 + .0 * i; z = .52 - .30 * i; box('a', 'paint', x, z - .10, .12, x + .40, z + .10, .62, c); [beam('a', 'steel', (x + .05 + .15 * j, z, .66), (x + .15 + .15 * j, z, .66), .04, .03, tuple(v * .7 for v in c)) for j in range(2)]; pipe('a', 'steel', [(x + .34, z, .60), (x + .40, z, .70)], .035, IRON, 8)
    grass(70, -2.0, .84, 2.0, 1.0, .3)
def work():
    """a place to work at: a bench of planks, a vice, a board with the outline of every tool, and the red box where it belongs. Three metres by one"""
    [beam('a', 'wood', (-1.35, -.34 + .17 * i, .88), (1.35, -.34 + .17 * i, .88), .16, .07, tone(TIMB, .2)) for i in range(5)]; [beam('a', 'wood', (x, z, 0), (x, z, .86), .11, .11, OAK, up=(1, 0, 0)) for x in (-1.22, 1.22) for z in (-.30, .30)]; beam('a', 'wood', (-1.3, .34, .76), (1.3, .34, .76), .05, .16, OAK); [beam('a', 'wood', (-1.25, -.25 + .2 * i, .26), (1.25, -.25 + .2 * i, .26), .18, .04, tone(TIMB, .25)) for i in range(3)]
    [beam('a', 'wood', (x, -.44, 0), (x, -.44, 2.02), .09, .09, OAK, up=(1, 0, 0)) for x in (-1.3, 1.3)]; [beam('a', 'wood', (-1.38, -.40, 1.16 + .19 * i), (1.38, -.40, 1.16 + .19 * i), .03, .18, tone((.20, .165, .11), .2)) for i in range(5)]
    Z = -.36; beam('a', 'wood', (-1.1, Z, 1.30), (-1.1, Z, 1.72), .05, .04, (.30, .2, .1)); box('a', 'steel', -1.24, Z - .03, 1.70, -.96, Z + .05, 1.80, IRON); plate([(-.78, Z, 1.72), (-.78, Z, 1.54), (-.20, Z, 1.66), (-.20, Z, 1.74)], GALV); box('a', 'wood', -.94, Z - .01, 1.52, -.78, Z + .03, 1.76, (.28, .16, .07))
    [pipe('a', 'steel', [(.02 + .13 * i, Z, 1.78), (.02 + .13 * i, Z, 1.48 + .03 * i)], .017, GALV, 6) for i in range(5)]; [torus('a', 'steel', (.02 + .13 * i, Z + .01, 1.80), .035, .012, GALV, 1, 10, 6) for i in range(5)]; torus('a', 'plain', (1.0, Z + .03, 1.58), .17, .035, (.03, .03, .03), 1, 18, 8)
    box('a', 'paint', -1.28, .10, .92, -.98, .40, 1.00, (.06, .11, .14)); box('a', 'paint', -1.26, .30, 1.0, -1.00, .38, 1.16, (.06, .11, .14)); box('a', 'paint', -1.26, .14, 1.0, -1.00, .20, 1.16, (.06, .11, .14)); pipe('a', 'steel', [(-1.13, .38, 1.04), (-1.13, .56, 1.04)], .018, GALV, 6); pipe('a', 'steel', [(-1.27, .55, 1.04), (-.99, .55, 1.04)], .012, GALV, 6)
    x, z = .48, .02; box('a', 'paint', x, z - .13, .92, x + .56, z + .16, 1.10, (.36, .035, .025)); box('a', 'plain', x + .03, z - .10, 1.10, x + .53, z + .13, 1.105, (.02, .018, .016)); face('a', 'paint', [(x, z - .13, 1.10), (x + .56, z - .13, 1.10), (x + .56, z - .28, 1.32), (x, z - .28, 1.32)], (.33, .035, .025)); [pipe('a', 'steel', [(x + .08 + .09 * i, z - .05, 1.115), (x + .14 + .09 * i, z + .10, 1.12)], .014, GALV, 6) for i in range(5)]
    pipe('a', 'steel', [(-.35, .12, .92), (-.35, .12, 1.08), (-.35, .12, 1.10), (-.35, .12, 1.18)], [.075, .075, .02, .008], (.30, .22, .05), 10); beam('a', 'wood', (-.10, .18, .94), (.30, .26, .94), .05, .03, (.34, .22, .11)); pipe('a', 'steel', [(.75, .05, .29), (.75, .05, .56)], [.13, .16], GALV, 12); crate('a', -.6, .02, .42, .28)
    grass(60, -1.4, .42, 1.4, .6, .3)
def genset():
    """an engine with a dynamo, on sleepers, under a roof of its own: cans, a switch on a post, and a cable that goes somewhere. Two metres by two"""
    [beam('a', 'wood', (-.85, z, .09), (.85, z, .09), .20, .18, tone(OAK, .15)) for z in (-.42, .30)]; G = (.085, .125, .060); box('a', 'paint', -.72, -.40, .20, .10, .26, .74, G); box('a', 'paint', -.62, -.30, .74, .02, .16, .92, tone(G, .1)); [pipe('a', 'steel', [(-.52 + .20 * i, -.07, .92), (-.52 + .20 * i, -.07, 1.02)], .06, IRON, 8) for i in range(3)]
    box('a', 'steel', -.84, -.36, .24, -.73, .22, .96, IRON); [beam('a', 'steel', (-.85, -.32 + .07 * i, .28), (-.85, -.32 + .07 * i, .92), .02, .02, GALV) for i in range(8)]; pipe('a', 'paint', [(.14, -.07, .47), (.16, -.07, .47), (.74, -.07, .47), (.80, -.07, .47)], [.18, .25, .25, .14], (.25, .15, .035), 20); [pipe('a', 'steel', [(.24 + .12 * i, -.07, .47), (.27 + .12 * i, -.07, .47)], .265, (.20, .12, .03), 20) for i in range(4)]
    pipe('a', 'steel', [(-.3, -.30, .80), (-.3, -.52, .88), (-.3, -.56, 1.2), (-.3, -.56, 2.25), (-.22, -.56, 2.34)], .045, RUST, 8); torus('a', 'steel', (-.55, .30, .50), .17, .025, IRON, 1, 18, 6); torus('a', 'steel', (-.10, .30, .44), .09, .02, IRON, 1, 14, 6); beam('a', 'plain', (-.55, .33, .67), (-.10, .33, .53), .03, .02, (.03, .03, .03)); beam('a', 'plain', (-.55, .33, .33), (-.10, .33, .35), .03, .02, (.03, .03, .03)); [holed((-.6 + .13 * i, .262, .60), (0, 1, 0), .014) for i in range(4)]
    [beam('a', 'wood', (x, z, 0), (x, z, 2.0 if z < 0 else 1.72), .09, .09, OAK, up=(1, 0, 0)) for x in (-1.0, 1.0) for z in (-.80, .72)]; [beam('a', 'wood', (x, -.95, 2.06), (x, .86, 1.74), .07, .09, OAK) for x in (-1.0, 1.0)]
    for i in range(4): x = -1.14 + .57 * i; c = tone((.24, .24, .23) if i != 2 else (.20, .12, .08), .15); [face('a', 'steel', [(x + .57 * j / 8, -1.0, 2.13 + .018 * (j % 2)), (x + .57 * (j + 1) / 8, -1.0, 2.13 + .018 * ((j + 1) % 2)), (x + .57 * (j + 1) / 8, .55, 1.855 + .018 * ((j + 1) % 2)), (x + .57 * j / 8, .55, 1.855 + .018 * (j % 2))], tone(c, .05)) for j in range(8)]
    box('a', 'steel', .88, .74, .95, 1.12, .84, 1.30, (.16, .165, .16)); box('a', 'plain', .95, .84, 1.08, 1.05, .88, 1.20, (.36, .04, .03)); pipe('a', 'plain', [(.60, .12, .40), (.80, .34, .10), (.98, .62, .05), (1.0, .79, .3), (1.0, .79, .95)], .020, (.02, .02, .02), 6); pipe('a', 'plain', [(1.06, .80, .95), (1.07, .82, .4), (1.10, .90, .06), (1.16, 1.0, .03)], .022, (.02, .02, .02), 6)
    for i, c in enumerate(((.10, .13, .07), (.30, .05, .03))): x = -.92 + .44 * i; box('a', 'paint', x, .56, 0, x + .36, .74, .46, c); beam('a', 'steel', (x + .06, .65, .50), (x + .26, .65, .50), .04, .03, tuple(v * .7 for v in c)); pipe('a', 'steel', [(x + .30, .65, .44), (x + .36, .65, .54)], .03, IRON, 8)
    grass(50, -1.0, .8, 1.0, 1.0, .28)
def block():
    """a block of concrete that keeps two lanes apart; the stripes were yellow"""
    P = [(.30, 0), (.30, .10), (.13, .36), (.09, .84), (-.09, .84), (-.13, .36), (-.30, .10), (-.30, 0)]; c = (.34, .33, .30)
    for (a, h), (b, k) in zip(P, P[1:]): face('a', 'plain', [(-1.48, a, h), (1.48, a, h), (1.48, b, k), (-1.48, b, k)], tone(c, .05))
    [face('a', 'plain', [(x, a, h) for a, h in P], tone(c, .1)) for x in (-1.48, 1.48)]
    for i in range(6): x = -1.40 + .48 * i; face('a', 'plain', [(x, .132, .38), (x + .22, .132, .38), (x + .34, .094, .80), (x + .12, .094, .80)], (.42, .28, .03) if i % 2 == 0 else (.05, .05, .045))
    [pipe('a', 'steel', [(x, -.08, .84), (x, -.08, .92), (x, .08, .92), (x, .08, .84)], .018, RUST, 6) for x in (-.9, .9)]; leaves(50, -1.4, .2, 1.4, .34, .02, .08, (.06, .09, .03), .2); grass(60, -1.5, .30, 1.5, .42, .3)
def windlass():
    """the winding gear beside a gate: rack, wheels, and a handle that has broken more than one thumb"""
    box('a', 'plain', -.55, -.45, 0, .55, .45, .25, CONC); [beam('a', 'steel', (-.35, s * .22, .2), (-.18, s * .22, 1.25), .10, .07, (.055, .10, .14)) for s in (-1, 1)]; [beam('a', 'steel', (.35, s * .22, .2), (.10, s * .22, 1.25), .10, .07, (.055, .10, .14)) for s in (-1, 1)]; [beam('a', 'steel', (-.25, s * .22, 1.2), (.2, s * .22, 1.2), .08, .08, (.055, .10, .14)) for s in (-1, 1)]
    def gear(x, z, h, r, n): pipe('a', 'steel', [(x, z - .035, h), (x, z + .035, h)], r * .9, IRON, 24); [beam('a', 'steel', (x + math.cos(a) * r * .86, z, h + math.sin(a) * r * .86), (x + math.cos(a) * r * 1.06, z, h + math.sin(a) * r * 1.06), .05, .07, GALV, up=(0, 1, 0)) for a in [2 * math.pi * i / n for i in range(n)]]; pipe('a', 'plain', [(x, z + .036, h), (x, z + .04, h)], r * .62, (.03, .03, .03), 20); [beam('a', 'steel', (x, z + .03, h), (x + math.cos(a) * r * .7, z + .03, h + math.sin(a) * r * .7), .05, .03, IRON, up=(0, 1, 0)) for a in (.4, 2.5, 4.6)]
    gear(-.05, .05, .80, .38, 26); gear(.12, .05, 1.28, .14, 10); pipe('a', 'steel', [(.12, -.3, 1.28), (.12, .46, 1.28), (.12, .48, 1.28)], .028, GALV, 8); beam('a', 'steel', (.12, .46, 1.28), (.46, .46, 1.05), .05, .03, GALV, up=(0, 1, 0)); pipe('a', 'wood', [(.46, .46, 1.05), (.46, .72, 1.05)], .026, OAK, 8); beam('a', 'steel', (-.42, 0, 0), (-.42, 0, 2.2), .07, .10, GALV); [box('a', 'steel', -.375, -.03, .25 + .075 * i, -.35, .03, .29 + .075 * i, IRON) for i in range(25)]; grass(60, -.6, .45, .6, .7, .35)
# ---------------------------------------------------------------- the pole
def pole():
    """seven metres, white once; the rope is newer than everything else about it"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .22), (0, 0, .26)], [.48, .46, .30], CONC, 18); pipe('a', 'paint', [(0, 0, .2), (0, 0, 3.5), (0, 0, 7.3)], [.075, .062, .040], (.50, .48, .42), 14); ball((0, 0, 7.38), .085, (.46, .32, .07), 12, 9, mat='brass'); pipe('a', 'plain', [(.085, .03, .95), (.07, .03, 4.0), (.05, .03, 7.15)], .009, TIMBL, 4); pipe('a', 'plain', [(.085, -.03, .95), (.075, -.05, 4.0), (.05, -.02, 7.15)], .009, TIMBL, 4); pipe('a', 'steel', [(.06, 0, .85), (.12, 0, .85)], .02, IRON, 6); beam('a', 'steel', (.12, 0, .74), (.12, 0, .98), .03, .03, IRON)
    for i in range(7): a = 2 * math.pi * i / 7 + .3; pipe('a', 'plain', [(math.cos(a) * .62, math.sin(a) * .62, 0), (math.cos(a) * .62, math.sin(a) * .62, R.uniform(.12, .2)), (math.cos(a) * .6, math.sin(a) * .6, .22)], [.15, .13, .05], tone((.48, .46, .41), .12), 8)
    grass(70, -.8, -.5, .8, .8, .3)

piece('op_leg', leg); piece('op_span', span, BOTH); piece('op_booth', booth, BOTH)
for _n in range(8): piece('op_jack_%d' % _n, jack(_n))
piece('op_logs', logs, BOTH); piece('op_planks', planks_, BOTH); piece('op_saw', saw, BOTH); piece('op_frame', frame, BOTH); piece('op_mast', mast); piece('op_silo', silo, BOTH); piece('op_steeple', steeple); piece('op_turntable', turntable); piece('op_bus', bus, BOTH)
piece('op_lock_shut', lockgate(False), BOTH); piece('op_lock_open', lockgate(True), BOTH); piece('op_windlass', windlass, BOTH); piece('op_pole', pole)
for _n, _f in dict(quay=quay, quayl=quayl, cap=cap, bank=bank, lip=lip, store=store, work=work, genset=genset, block=block).items(): piece('op_' + _n, _f, BOTH)
piece('op_bankb', bank, BOTH); piece('op_weir_low', weir_low); piece('op_weir_top', weir_top); piece('op_foot_a', foot(12)); piece('op_foot_b', foot(6.3)); piece('op_rail_a', rail(12)); piece('op_rail_b', rail(6.3))
