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
def lockgate(open_):
    """one pair of gates across six metres of water, with the walk on top; the long beams are what one pushes"""
    def build():
        for s in (-1, 1):
            hinge = Vector((s * 3.2, 0, 0)); a = math.radians(18 if not open_ else 84); d = Vector((-s * math.cos(a), -math.sin(a), 0)); L = 3.36; e = hinge + d * L
            for h in (-.25, .15, .55, .95): beam('a', 'wood', hinge + Vector((0, 0, h)), e + Vector((0, 0, h)), .24, .30, tone((.115, .085, .055), .2))
            n = 14; o = Vector((d.y, -d.x, 0)) * (-.15 if s > 0 else .15); [beam('a', 'wood', hinge + d * L * (i + .5) / n + o + Vector((0, 0, -.35)), hinge + d * L * (i + .5) / n + o + Vector((0, 0, 1.10)), L / n - .012, .06, tone((.10, .085, .05), .3), up=(d.y, -d.x, 0)) for i in range(n)]
            [beam('a', 'steel', p + Vector((0, 0, -.35)), p + Vector((0, 0, 1.18)), .30, .30, IRON) for p in (hinge, e)]; beam('a', 'wood', hinge - d * 3.0 + Vector((0, 0, 1.30)), e + Vector((0, 0, 1.22)), .30, .30, tone((.50, .47, .40), .1)); beam('a', 'plain', hinge - d * 3.0 + Vector((0, 0, 1.30)), hinge - d * 2.3 + Vector((0, 0, 1.30)), .315, .315, (.40, .05, .03))
            [beam('a', 'wood', hinge + d * L * (i + .5) / 13 - o * 2.6 + Vector((0, 0, 1.05)), hinge + d * L * (i + .5) / 13 + o * .2 + Vector((0, 0, 1.05)), L / 13 - .02, .05, tone(TIMB, .25)) for i in range(13)]; R0 = [hinge + d * L * t - o * 2.6 for t in (0, .5, 1)]; [pipe('a', 'steel', [p + Vector((0, 0, 1.05)), p + Vector((0, 0, 2.0))], .022, IRON, 6) for p in R0]; pipe('a', 'steel', [p + Vector((0, 0, 2.0)) for p in R0], .022, IRON, 6)
            m = hinge + d * L * .55 + o; beam('a', 'steel', m + Vector((0, 0, .1)), m + Vector((0, 0, 1.75)), .07, .05, GALV)
    return build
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
