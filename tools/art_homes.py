"""A home of one's own, as .blend files for tools/art_kit.py: Signal Box North with its lever room, the dead rails before it, what one can build there (garden on a flat wagon, water crane, palisade of sleepers,
watch platform, trophies), the signal that says whether somebody is coming, and the shelter of the family Brenner.
Run: python -I tools/art_homes.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py; head: tools/art_weltkauf.py)
Metres, x = right-down, z = left-down, h = up. Fronts look to +z, the _y of a pair to +x."""
import sys, os
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_weltkauf.py'); _g = open(_f).read(); exec(compile(_g[:_g.index('# ---------------------------------------------------------------- the arcades')], _f, 'exec'))
BRICK, BRICKD, SLATE, TIMB, TIMBL, WHITE, GREENP, REDP, RUSTY, EARTH, LEAF, LEAFL, SLEEP = (.185, .068, .040), (.120, .048, .032), (.060, .066, .072), (.24, .17, .11), (.50, .40, .28), (.46, .44, .38), (.055, .105, .072), (.34, .050, .030), (.20, .085, .035), (.055, .038, .025), (.07, .15, .04), (.16, .26, .06), (.085, .060, .042)
def courses(layer, p, q, h0, h1, col=BRICK, holes=(), t=.24, step=.082):
    """a wall of bricks from p to q: thin courses that stand out by turns; holes = (from, to, low, high) along it"""
    L = math.hypot(q[0] - p[0], q[1] - p[1]); d = ((q[0] - p[0]) / L, (q[1] - p[1]) / L); n = int(round((h1 - h0) / step))
    for i in range(n):
        a, b = h0 + (h1 - h0) * i / n, h0 + (h1 - h0) * (i + 1) / n; cuts = sorted((u, v) for u, v, lo, hi in holes if lo < b - .01 and hi > a + .01); s = 0
        for u, v in cuts + [(L, L)]:
            x = s + (-(R.random() * .24) if s == 0 else 0)
            while x < u - .01:
                e = min(u, x + .245); w = t + R.uniform(-.006, .008)
                if e > s + .02: f = max(x, s); m = ((f + e) / 2, ); cx, cz = p[0] + d[0] * (f + e) / 2, p[1] + d[1] * (f + e) / 2; beam(layer, 'plain', (p[0] + d[0] * f, p[1] + d[1] * f, (a + b) / 2), (p[0] + d[0] * (e - .012), p[1] + d[1] * (e - .012), (a + b) / 2), w, b - a - .010, tone(col if R.random() > .12 else BRICKD, .22))
                x = e
            s = v
        lo = [(0, L)] if not cuts else []
    for u, v, lo, hi in [(0, L, h0, h1)] if not holes else []: beam(layer, 'plain', (*p, (h0 + h1) / 2), (*q, (h0 + h1) / 2), t - .03, h1 - h0, (.17, .155, .135))
    if holes:                                                                      # the mortar behind the bricks, round the holes
        for a, b in zip([h0] + sorted({v for o in holes for v in o[2:] if h0 < v < h1}), sorted({v for o in holes for v in o[2:] if h0 < v < h1}) + [h1]):
            s = 0
            for u, v in sorted((o[0], o[1]) for o in holes if o[2] < b - .01 and o[3] > a + .01) + [(L, L)]:
                if u > s + .01: beam(layer, 'plain', (p[0] + d[0] * s, p[1] + d[1] * s, (a + b) / 2), (p[0] + d[0] * u, p[1] + d[1] * u, (a + b) / 2), t - .03, b - a, (.17, .155, .135))
                s = v
def sash(layer, p, q, a, b, h0, h1, out, col=WHITE, n=2, m=3, glass=(.045, .065, .060)):
    """a window in a wall from p to q, between a and b metres along it: frame, bars, dark panes, a stone below and a flat arch above"""
    L = math.hypot(q[0] - p[0], q[1] - p[1]); d = ((q[0] - p[0]) / L, (q[1] - p[1]) / L); W = lambda u, o, h: (p[0] + d[0] * u + out[0] * o, p[1] + d[1] * u + out[1] * o, h)
    face(layer, 'pane', [W(a, .02, h0), W(b, .02, h0), W(b, .02, h1), W(a, .02, h1)], glass)
    for i in range(n + 1): u = a + (b - a) * i / n; beam(layer, 'paint', W(u, .05, h0), W(u, .05, h1), .07 if i in (0, n) else .04, .07, col)
    for i in range(m + 1): h = h0 + (h1 - h0) * i / m; beam(layer, 'paint', W(a, .05, h), W(b, .05, h), .07 if i in (0, m) else .035, .07, col)
    beam(layer, 'plain', W(a - .12, .10, h0 - .07), W(b + .12, .10, h0 - .07), .12, .30, (.30, .28, .24)); k = max(4, int((b - a) / .11))
    for i in range(k): u = a - .1 + (b - a + .2) * (i + .5) / k; beam(layer, 'plain', W(u, .09, h1 + .02), W(u + (u - (a + b) / 2) * .12, .09, h1 + .27), .095, .09, tone(BRICKD, .2), up=(0, 1, 0) if out[0] else (1, 0, 0))

# ---------------------------------------------------------------- Signal Box North
def signalbox(turn=False):
    """16 x 10 metres. Below: brick, a living room and a bunk room. Above: the lever room, glass on all sides, from which one sees every train there is not"""
    global TURN; W, D, hw = 16, 10, 2.75; new(); TURN = turn; X, Z = W / 2 - .5, D / 2 - .5; LOW = .95; R.seed(7007); door = -.5
    for i in range(round(D / .22)):
        z = -D / 2 + .22 * (i + .5); x = -W / 2 + .1
        while x < W / 2 - .1: e = min(W / 2 - .1, x + R.uniform(1.6, 3.4)); beam('haus', 'wood', (x, z, .05), (e - .01, z, .05), .212, .10, tone((.66, .52, .38), .12), k=.14); x = e
    box('haus', 'plain', -W / 2, -D / 2, -.02, W / 2, D / 2, .01, (.22, .20, .18))
    A, B, C, E = (-X, -Z), (X, -Z), (X, Z), (-X, Z); wins = ((-5.6, 1.3, 1.25), (-3.0, 1.3, 1.25), (2.2, 1.3, 1.25), (5.2, 1.3, 1.25)); front = [(door - .6 + X, door + .6 + X, 0, 2.1)] + [(a + X - w / 2, a + X + w / 2, 1.0, 1.0 + h) for a, w, h in wins]; sw = [(D / 2 - 2.3, D / 2 - 1.1, 1.0, 2.2), (D / 2 + 1.3, D / 2 + 2.5, 1.0, 2.2)]
    for p, q in ((E, A), (A, B)): courses('haus', p, q, 0, hw)
    for p, q in ((E, A), (A, B)):                                                     # inside: whitewash above a green dado
        L = math.hypot(q[0] - p[0], q[1] - p[1]); o = (.14, 0) if p is E else (0, .14)
        box('haus', 'plain', *((-X + .10, -Z + .1, .05, -X + .135, Z - .1, hw - .1) if p is E else (-X + .1, -Z + .10, .05, X - .1, -Z + .135, hw - .1)), (.40, .38, .31)); box('haus', 'plain', *((-X + .10, -Z + .1, .05, -X + .145, Z - .1, 1.1) if p is E else (-X + .1, -Z + .10, .05, X - .1, -Z + .145, 1.1)), GREENP); box('haus', 'wood', *((-X + .10, -Z + .1, 1.1, -X + .165, Z - .1, 1.16) if p is E else (-X + .1, -Z + .10, 1.1, X - .1, -Z + .165, 1.16)), TIMB)
    for p, q, hs, out in ((E, C, front, (0, 1)), (C, B, sw, (1, 0))):
        courses('haus', p, q, 0, LOW, holes=[h for h in hs if h[2] < .5]); courses('vorn', p, q, LOW, hw, holes=hs)
        beam('haus', 'plain', (p[0], p[1], LOW), (q[0], q[1], LOW), .30, .06, (.30, .28, .24), up=(0, 0, 1)) if out[0] else [beam('haus', 'plain', (a, Z, LOW), (b, Z, LOW), .30, .05, (.30, .28, .24), up=(0, 0, 1)) for a, b in ((-X, door - .62), (door + .62, X))]
        for a, b, lo, hi in hs: lo > .5 and sash('vorn', p, q, a, b, lo, hi, (out[0] * .1, out[1] * .1))
    def pier(layer, x, z, a, b, r=.145):                                              # a corner: bricks laid by turns to one side and to the other
        n = int(round((b - a) / .082))
        for i in range(n): lo, hi = a + (b - a) * i / n, a + (b - a) * (i + 1) / n - .010; e = .0 if i % 2 else .006; box(layer, 'plain', x - r - e, z - r - e, lo, x + r + e, z + r + e, hi, tone(BRICK if R.random() > .15 else BRICKD, .2), 0)
        box(layer, 'plain', x - r + .012, z - r + .012, a, x + r - .012, z + r - .012, b, (.17, .155, .135))
    for x, z in (A, B, C, E): pier('haus', x, z, 0, hw if (x, z) == A else LOW); (x, z) != A and pier('vorn', x, z, LOW, hw)
    for x, z in (B, E): pier('haus', x, z, LOW, hw)
    px = 2.5                                                                          # the wall between living room and bunk room, as high as a counter, with a door in it
    for a, b in ((-Z + .1, -.1), (1.1, Z - .1)): courses('haus', (px, a), (px, b), 0, LOW); beam('haus', 'wood', (px, a, LOW + .03), (px, b, LOW + .03), .34, .05, TIMB, up=(0, 0, 1))
    for z in (-.1, 1.1): beam('haus', 'paint', (px, z, 0), (px, z, LOW + .06), .30, .10, GREENP)
    for s_ in (-.68, .68): beam('haus', 'plain', (door + s_, Z + .05, 0), (door + s_, Z + .05, LOW), .16, .34, (.30, .28, .24)); beam('vorn', 'plain', (door + s_, Z + .05, LOW), (door + s_, Z + .05, 2.2), .16, .34, (.30, .28, .24))
    beam('vorn', 'plain', (door - .86, Z + .05, 2.24), (door + .86, Z + .05, 2.24), .36, .18, (.30, .28, .24)); [box('haus', 'plain', door - .9 - .12 * i, Z + .1, 0, door + .9 + .12 * i, Z + .9 - .32 * (1 - i) - .0, .16 - .08 * i, (.27, .25, .22)) for i in (0, 1)]; box('vorn', 'plain', door - .6, Z - .10, .1, door + .6, Z - .07, 2.12, (.010, .010, .011))
    a = math.radians(110); p0 = Vector((door + .58, Z + .18, 0)); dv = Vector((-math.cos(a), math.sin(a), 0)) * 1.1
    for i in range(5): q = p0 + dv * ((i + .5) / 5); beam('vorn', 'paint', (q.x, q.y, .16), (q.x, q.y, 2.06), .215, .05, GREENP, up=(-dv.y, dv.x, 0))
    # ---- above: a floor of its own, a gallery along the front, a room of glass
    h1, h2 = hw + .30, hw + 3.1;  box('dach', 'plain', -W / 2 + .2, -D / 2 + .2, hw, W / 2 - .2, D / 2 - .2, h1, (.27, .25, .22)); G_ = 1.25
    for i in range(int((W + .4) / .24)): x = -W / 2 - .2 + .24 * (i + .5); beam('dach', 'wood', (x, Z - .1, h1 + .02), (x, Z + G_ + .35, h1 + .02), .225, .06, tone(TIMB, .2), up=(0, 0, 1))
    for i in range(9): x = -W / 2 + .1 + (W - .2) * i / 8; beam('dach', 'wood', (x, Z + .1, hw - .55), (x, Z + G_ + .2, h1 - .08), .14, .14, TIMB); beam('dach', 'wood', (x, Z, h1 - .07), (x, Z + G_ + .3, h1 - .07), .14, .12, TIMB)
    rz = Z + G_ + .25; [beam('dach', 'paint', (-W / 2 - .15 + (W + .3) * i / 16, rz, h1), (-W / 2 - .15 + (W + .3) * i / 16, rz, h1 + 1.05), .07, .07, GREENP) for i in range(17)]; [beam('dach', 'paint', (-W / 2 - .2, rz, h), (W / 2 + .2, rz, h), .06 if h < h1 + 1 else .08, .06, GREENP) for h in (h1 + .35, h1 + .70, h1 + 1.08)]
    for s_ in (-1, 1): [beam('dach', 'paint', (s_ * (W / 2 + .15), Z + .1, h), (s_ * (W / 2 + .15), rz, h), .06, .06, GREENP) for h in (h1 + .35, h1 + .70, h1 + 1.08)]
    lo = h1 + .85
    for p, q in ((E, C), (C, B), (E, A), (A, B)): courses('dach', p, q, h1, lo); beam('dach', 'wood', (*p, lo + .03), (*q, lo + .03), .30, .07, WHITE, up=(0, 0, 1))
    for x, z in (A, B, C, E): pier('dach', x, z, h1, lo); beam('dach', 'paint', (x, z, lo), (x, z, h2), .20, .20, WHITE)
    def glass(p, q, out, doorat=None):
        L = math.hypot(q[0] - p[0], q[1] - p[1]); d = ((q[0] - p[0]) / L, (q[1] - p[1]) / L); n = int(L / .82); P_ = lambda u, o, h: (p[0] + d[0] * u + out[0] * o, p[1] + d[1] * u + out[1] * o, h); broken = (3, 8)
        face('dach', 'plain', [P_(0, -.10, lo), P_(L, -.10, lo), P_(L, -.10, h2), P_(0, -.10, h2)], (.018, .020, .019))
        for i in range(n + 1): u = L * i / n; beam('dach', 'paint', P_(u, 0, lo), P_(u, 0, h2), .09 if i % 3 else .15, .11, WHITE)
        for i in range(n):
            u, v = L * i / n, L * (i + 1) / n
            for j, (a, b) in enumerate(((lo + .05, lo + .95), (lo + .95, h2 - .05))):
                if (i * 2 + j) in broken and out[1]: P5 = [P_(u + .05, .0, a), P_(v - .05, .0, a), P_(v - .05, .0, a + .5), P_(u + .5, .0, a + .15), P_(u + .05, .0, a + .7)]; face('dach', 'pane', P5, (.07, .10, .09))
                elif (i * 7 + j * 3) % 11 == 4: [beam('dach', 'wood', P_(u, .03, a + .15 + .28 * k), P_(v, .03, a + .15 + .28 * k + R.uniform(-.05, .05)), .03, .24, tone(TIMBL, .2), up=(0, 0, 1)) for k in range(3)]
                else: face('dach', 'pane', [P_(u, .0, a), P_(v, .0, a), P_(v, .0, b), P_(u, .0, b)], tone((.075, .105, .095), .25)); t = R.random(); t < .4 and face('dach', 'plain', [P_(u + .1, .012, a + .1), P_(u + .3, .012, a + .1), P_(u + .62, .012, b - .1), P_(u + .46, .012, b - .1)], (.11, .14, .13))
        beam('dach', 'paint', P_(0, .01, lo + .95), P_(L, .01, lo + .95), .07, .08, WHITE); beam('dach', 'paint', P_(-.1, .01, h2), P_(L + .1, .01, h2), .22, .16, WHITE)
    glass(E, C, (0, 1)); glass(C, B, (1, 0)); glass(E, A, (-1, 0)); glass(A, B, (0, -1))
    # the roof: slate, hipped, with a lantern of a chimney and the wires that came from everywhere
    eh, hd, hx, pi_ = h2 + .05, D / 2 + .55, W / 2 + .65, math.radians(33); t_ = math.tan(pi_); top = eh + hd * t_; rid = hx - hd; c, s_ = math.cos(pi_), math.sin(pi_); rows = int(hd / c / .24)
    box('dach', 'wood', -hx, -hd, eh - .10, hx, hd, eh, WHITE, .1)
    for r_ in range(rows):
        u = r_ / rows; z0 = hd * (1 - u); h = eh + u * hd * t_; xe = hx - u * hd
        for sd in (1, -1):
            x = -xe + R.uniform(-.3, 0)
            while x < xe: e = x + .30; a, b = max(-xe, x), min(xe, e - .01); (b > a + .02) and beam('dach', 'plain', (a, sd * (z0 - .11 * c), h + .11 * s_ + .03), (b, sd * (z0 - .11 * c), h + .11 * s_ + .03), .25, .022, tone(SLATE if R.random() > .07 else (.10, .09, .07), .28), up=(0, sd * s_, c)) if R.random() > .015 else None; x = e
            z = -z0 + R.uniform(-.3, 0)
            while z < z0: e = z + .30; a, b = max(-z0, z), min(z0, e - .01); (b > a + .02) and beam('dach', 'plain', (sd * (xe - .11 * c), a, h + .11 * s_ + .03), (sd * (xe - .11 * c), b, h + .11 * s_ + .03), .25, .022, tone(SLATE if R.random() > .07 else (.10, .09, .07), .28), up=(sd * s_, 0, c)) if R.random() > .015 else None; z = e
    for sd in (1, -1): face('dach', 'plain', [(-hx, sd * hd, eh), (hx, sd * hd, eh), (rid, 0, top - .03), (-rid, 0, top - .03)], (.03, .03, .03)); face('dach', 'plain', [(sd * hx, -hd, eh), (sd * hx, hd, eh), (sd * rid, 0, top - .03)], (.03, .03, .03))
    beam('dach', 'plain', (-rid, 0, top + .06), (rid, 0, top + .06), .26, .12, (.12, .11, .10)); [beam('dach', 'plain', (sx * rid, 0, top + .05), (sx * hx, sz * hd, eh + .06), .20, .10, (.12, .11, .10)) for sx in (-1, 1) for sz in (-1, 1)]
    for a, b, k in ((-4.3, -1.6, 2.5),): zz = eh + (hd - abs(b)) * t_ - .3; courses('dach', (a - .42, b + .32), (a + .42, b + .32), zz, top + .95); courses('dach', (a + .42, b + .32), (a + .42, b - .32), zz, top + .95); courses('dach', (a - .42, b - .32), (a + .42, b - .32), zz, top + .95); courses('dach', (a - .42, b - .32), (a - .42, b + .32), zz, top + .95); [pier('dach', a + sx * .42, b + sz * .32, zz, top + .95, .13) for sx in (-1, 1) for sz in (-1, 1)]; box('dach', 'plain', a - .5, b - .5, top + .95, a + .5, b + .5, top + 1.05, (.27, .25, .22)); [pipe('dach', 'plain', [(a + o, b, top + 1.05), (a + o, b, top + 1.45)], .13, (.24, .10, .06), 12) for o in (-.2, .2)]
    beam('dach', 'wood', (3.4, 0, top - .2), (3.4, 0, top + 2.3), .14, .14, TIMB); [beam('dach', 'wood', (3.4, -.7, top + h), (3.4, .7, top + h), .10, .08, TIMB) for h in (1.5, 2.0)]; [pipe('dach', 'plain', [(3.4, o, top + h + .05), (3.4, o, top + h + .22)], .05, WHITE, 8) for h in (1.5, 2.0) for o in (-.6, -.25, .25, .6)]; [pipe('dach', 'steel', [(3.4, o, top + 2.2), (6.4, o + .4, top + .9), (W / 2 + .7, o + 1.2, eh + .2)], .010, (.05, .05, .05), 4) for o in (-.6, .6)]
    for w_, d_ in (((0, Z + .22), 0), ((X + .22, 0), 1)):                                # the name, in front and at the end, as every signal box has it
        bx = (w_[0] - 1.9, w_[1], h1 - .48, w_[0] + 1.9, w_[1] + .06, h1 - .0) if not d_ else (w_[0], -1.9, h1 - .48, w_[0] + .06, 1.9, h1 - .0); z_ = rz + .10
        if not d_: box('dach', 'plain', -2.2, z_, h1 + .30, 2.2, z_ + .05, h1 + .98, WHITE, .02); [box('dach', 'plain', -2.2, z_ + .05, q, 2.2, z_ + .07, q + .05, (.03, .03, .03)) for q in (h1 + .30, h1 + .93)]
        else: box('dach', 'plain', w_[0], -1.7, h1 + .12, w_[0] + .05, 1.7, h1 + .74, WHITE, .02); [box('dach', 'plain', w_[0] + .05, -1.7, q, w_[0] + .07, 1.7, q + .05, (.03, .03, .03)) for q in (h1 + .12, h1 + .69)]
    def word(s, x, z, h, size, side):
        keep = BUF.pop(('a', 'plain'), None); T0 = TURN; globals()['TURN'] = side; label(s, *((x, z) if not side else (-z, x)), h, size, (.025, .025, .025), thick=.012); got = BUF.pop(('a', 'plain')); globals()['TURN'] = T0; BUF.setdefault(('dach', 'plain'), []).extend(got)
        if keep: BUF[('a', 'plain')] = keep
    if not turn: word('NORTH', 0, rz + .17, h1 + .64, .56, False); word('NORTH', X + .30, 0, h1 + .43, .50, True)
    lantern('vorn', door - 1.15, Z + .18, 1.85, (0, 1)) if 'lantern' in globals() else None
    for i in range(6): pipe('vorn', 'wood', [(5.9 + .3 * i, Z + .45, 0), (5.9 + .3 * i, Z + .45, .0 + .02)], .02, TIMB, 4)
    n = 'hm_box_%s' % ('e' if turn else 's'); q = [[-40, Z - .2, 40, 40, .42, 40], [X - .2, -40, 40, Z - .2, .42, 40]] if not turn else [[Z - .2, -40, 40, 40, .42, 40], [-40, X - .2, Z - .2, 40, .42, 40]]
    save(n, [dict(out=n + '_shell', show=['haus', 'vorn', 'dach'], rest='gone', samples=18), dict(out=n + '_offen', show=['haus'], rest='gone', samples=18), dict(out=n + '_front', show=['haus'], rest='gone', samples=8, clips=q)])
    TURN = False
if not ONLY or 'hm_box_s' in ONLY: signalbox()

# ---------------------------------------------------------------- the dead rails, and what still stands on them
def track(k):
    """six metres of line: sleepers, two rails; b: overgrown, one rail has sprung"""
    def b():
        rubbish(90, -3, -1.5, 3, 1.5, .09, (.17, .15, .13))
        for i in range(9): x = -2.75 + .68 * i; (k == 'b' and i in (3, 6)) or beam('a', 'wood', (x, -1.28 + R.uniform(-.04, .04), .07), (x + R.uniform(-.04, .04), 1.28, .07), .25, .13, tone(SLEEP, .25), up=(0, 0, 1))
        for s in (-1, 1):
            z = .75 * s; P = [(-3.0, z, .17), (-1, z, .17), (1, z, .17), (3.0, z, .17)] if not (k == 'b' and s > 0) else [(-3.0, z, .17), (-.6, z, .17), (1.2, z + .10, .24), (2.4, z + .42, .44)]
            for a, c in zip(P, P[1:]): beam('a', 'steel', a, c, .065, .05, (.20, .10, .055), up=(0, 1, 0)); beam('a', 'steel', (a[0], a[1], a[2] + .055), (c[0], c[1], c[2] + .055), .07, .025, (.24, .14, .085), up=(0, 1, 0)); beam('a', 'steel', (a[0], a[1], a[2] - .04), (c[0], c[1], c[2] - .04), .13, .02, (.16, .08, .045), up=(0, 1, 0))
        if k == 'b':
            for _ in range(60): x, z = R.uniform(-2.9, 2.9), R.uniform(-1.2, 1.2); l = R.uniform(.12, .34); [pipe('a', 'plain', [(x, z, .03), (x + math.cos(a) * l * .3, z + math.sin(a) * l * .3, l)], [.012, .003], tone((.15, .17, .05), .3), 4) for a in (R.random() * 6, R.random() * 6, R.random() * 6)]
    return b
for k in 'ab': piece('hm_track_' + k, track(k), BOTH)
def buffer():
    """where the line ends"""
    for s in (-1, 1): beam('a', 'steel', (-.9, .75 * s, 0), (.45, .75 * s, 1.15), .12, .14, RUSTY); beam('a', 'steel', (.5, .75 * s, 0), (.5, .75 * s, 1.35), .16, .16, RUSTY); pipe('a', 'steel', [(.62, .75 * s, 1.05), (.86, .75 * s, 1.05)], .07, CHROM, 10); pipe('a', 'steel', [(.86, .75 * s, 1.05), (.91, .75 * s, 1.05)], .20, (.13, .12, .11), 18)
    for i in range(7): z = -1.25 + 2.5 * i / 7; box('a', 'plain', .58, z, .85, .66, z + 2.5 / 7, 1.28, WHITE if i % 2 else REDP)
    rubbish(14, -1, -1, 1, 1, .12, (.17, .15, .13))
piece('hm_buffer', buffer, BOTH)
def bogie(x, r=.42):
    for s in (-1, 1): pipe('a', 'steel', [(x, .71 * s, r + .16), (x, .80 * s, r + .16)], r, (.13, .075, .05), 26); pipe('a', 'steel', [(x, .80 * s, r + .16), (x, .86 * s, r + .16)], [.16, .12], (.16, .10, .07), 12); box('a', 'steel', x - .5, .86 * s - .05, r + .22, x + .5, .86 * s + .05, r + .40, (.09, .06, .045))
    pipe('a', 'steel', [(x, -.75, r + .16), (x, .75, r + .16)], .06, (.10, .07, .05), 8)
def frame_wagon(L, h=.95):
    for x in (-L / 2 + 1.15, L / 2 - 1.15): bogie(x)
    for s in (-1, 1): beam('a', 'steel', (-L / 2, .95 * s, h), (L / 2, .95 * s, h), .10, .22, (.10, .065, .05))
    for s in (-1, 1): [pipe('a', 'steel', [(s * L / 2, z, h), (s * (L / 2 + .38), z, h)], .06, CHROM, 8) for z in (-.72, .72)]; [pipe('a', 'steel', [(s * (L / 2 + .38), z, h), (s * (L / 2 + .43), z, h)], .19, (.11, .10, .10), 16) for z in (-.72, .72)]; box('a', 'steel', s * L / 2 - .08, -1.2, h - .14, s * L / 2 + .08, 1.2, h + .12, (.10, .065, .05))
def van():
    """a covered goods wagon. Its door has been open since 2073 and somebody has used it as a shed ever since"""
    L, h = 7.2, .95; frame_wagon(L); RB = (.17, .060, .038); box('a', 'wood', -L / 2, -1.35, h + .1, L / 2, 1.35, h + .2, TIMB)
    for i in range(round(L / .17)):
        x = -L / 2 + .17 * (i + .5); beam('a', 'wood', (x, -1.32, h + .2), (x, -1.32, h + 2.35), .164, .05, tone(RB, .2), up=(0, 1, 0))
        if not (-1.0 < x < .95): beam('a', 'wood', (x, 1.32, h + .2), (x, 1.32, h + 2.35), .164, .05, tone(RB, .2), up=(0, 1, 0))
    for i in range(round(2.6 / .17)): z = -1.28 + .17 * (i + .5); [beam('a', 'wood', (s * L / 2, z, h + .2), (s * L / 2, z, h + 2.35), .164, .05, tone(RB, .2), up=(1, 0, 0)) for s in (-1, 1)]
    for s in (-1, 1): [beam('a', 'steel', (x, 1.36, h + .1), (x, 1.36, h + 2.4), .09, .05, (.10, .055, .04)) for x in (s * L / 2 - .05 * s, s * 1.05)]; beam('a', 'steel', (s * 1.1, 1.37, h + .2), (s * (L / 2 - .1), 1.37, h + 2.3), .08, .04, (.10, .055, .04)); [beam('a', 'steel', (s * (L / 2 + .03), z, h + .1), (s * (L / 2 + .03), z, h + 2.45), .05, .08, (.10, .055, .04)) for z in (-1.3, 0, 1.3)]
    for i in range(12): x = .98 + .17 * i; beam('a', 'wood', (x, 1.45, h + .15), (x, 1.45, h + 2.3), .164, .05, tone((.20, .075, .045), .2), up=(0, 1, 0))      # the sliding door, pushed aside
    beam('a', 'steel', (-1.1, 1.44, h + 2.38), (3.2, 1.44, h + 2.38), .06, .05, CHROM); box('a', 'plain', -1.0, .6, h + .2, .95, .62, h + 2.3, (.015, .014, .013))
    for i in range(18):                                                                # the round roof of tarred canvas
        a0, a1 = math.pi * (.16 + .68 * i / 18), math.pi * (.16 + .68 * (i + 1) / 18); r = 1.62; f = lambda a: (r * math.cos(a), h + 1.60 + r * .78 * math.sin(a)); (z0, y0), (z1, y1) = f(a0), f(a1); face('a', 'plain', [(-L / 2 - .12, z0, y0), (L / 2 + .12, z0, y0), (L / 2 + .12, z1, y1), (-L / 2 - .12, z1, y1)], tone((.075, .070, .062), .12)); [face('a', 'plain', [(s * (L / 2 + .02), z0, y0), (s * (L / 2 + .02), z1, y1), (s * (L / 2 + .02), z1, h + 2.2), (s * (L / 2 + .02), z0, h + 2.2)], RB) for s in (-1, 1)]
    label('NORD 7  31 04', -2.35, 1.36, h + 1.75, .22, WHITE, thick=.004); label('3:17', -2.35, 1.36, h + 1.15, .44, (.42, .41, .36), font='Barlow', thick=.003, tilt=.1)
    for i in range(4): box('a', 'wood', -.9, 1.42 + .26 * i, .0, .85, 1.68 + .26 * i, h + .12 - .24 * (i + 1) + .12, tone(TIMBL, .15))
piece('hm_van', van, BOTH)
def flat(garden):
    """a flat wagon; and the same as a garden: beds in old crates, beans up the stakes, out of reach of the rats"""
    def b():
        L, h = 7.2, .95; frame_wagon(L)
        for i in range(round(L / .22)): x = -L / 2 + .22 * (i + .5); (not garden and i in (9, 20, 21)) or beam('a', 'wood', (x, -1.3, h + .13), (x + R.uniform(-.02, .02), 1.3, h + .13), .205, .07, tone(TIMB, .3), up=(0, 0, 1))
        if not garden:
            [beam('a', 'steel', (x, s * 1.33, h + .05), (x, s * 1.33, h + .75), .08, .06, RUSTY) for x in (-3.2, -1.1, 1.1, 3.2) for s in (-1, 1)]; [pipe('a', 'plain', [(x, z, h + .16), (x + .05, z, h + .16 + l)], [.014, .003], (.16, .17, .05), 4) for x, z, l in [(R.uniform(-3.4, 3.4), R.uniform(-1.2, 1.2), R.uniform(.15, .4)) for _ in range(50)]]; return
        for x0, x1, kind in ((-3.5, -1.25, 'beans'), (-1.1, 1.15, 'cabbage'), (1.3, 3.5, 'roots')):
            for z0, z1 in ((-1.22, -.08), (.08, 1.22)):
                g = h + .17; box('a', 'wood', x0, z0, g, x1, z1, g + .10, EARTH); [beam('a', 'wood', (x0, z, g + .17), (x1, z, g + .17), .05, .34, tone(TIMBL, .2)) for z in (z0, z1)]; [beam('a', 'wood', (x, z0, g + .17), (x, z1, g + .17), .05, .34, tone(TIMBL, .2)) for x in (x0, x1)]; box('a', 'plain', x0 + .03, z0 + .03, g + .1, x1 - .03, z1 - .03, g + .30, EARTH)
                n = {'beans': 7, 'cabbage': 4, 'roots': 8}[kind]
                for i in range(n):
                    for j in range(2):
                        x, z, y = x0 + (x1 - x0) * (i + .5) / n, z0 + (z1 - z0) * (j + .5) / 2, g + .30
                        if kind == 'beans':
                            pipe('a', 'wood', [(x, z, y), (x + .03, (z0 + z1) / 2 + (z - (z0 + z1) / 2) * .15, y + 1.45)], .012, TIMBL, 5)
                            for k_ in range(22): t = k_ / 22; a = k_ * 2.1; px_, pz_, py_ = x + .03 * t + .06 * math.cos(a), z + ((z0 + z1) / 2 - z) * .85 * t + .06 * math.sin(a), y + 1.4 * t; l = .10; face('a', 'plain', [(px_, pz_, py_), (px_ + l * math.cos(a) - .04, pz_ + l * math.sin(a), py_ - .05), (px_ + l * 1.4 * math.cos(a), pz_ + l * 1.4 * math.sin(a), py_ - .10), (px_ + l * math.cos(a) + .04, pz_ + l * math.sin(a), py_ - .03)], tone(R.choice((LEAF, LEAFL)), .3))
                            [pipe('a', 'plain', [(x + .05, z * .9 + .1 * (z0 + z1) / 2, y + .5 + .3 * k_), (x + .06, z * .9 + .1 * (z0 + z1) / 2, y + .36 + .3 * k_)], .012, (.34, .06, .03), 5) for k_ in range(3)]
                        elif kind == 'cabbage':
                            ball((x, z, y + .13), .13, (.17, .26, .11), 12, 8, (1, 1, .9), k=.15)
                            for k_ in range(11): a = k_ * .61 + i; l = R.uniform(.20, .30); w = .10; c_, s_ = math.cos(a), math.sin(a); face('a', 'plain', [(x + c_ * .08, z + s_ * .08, y + .02), (x + c_ * l * .6 - s_ * w, z + s_ * l * .6 + c_ * w, y + .14), (x + c_ * l, z + s_ * l, y + .20), (x + c_ * l * .6 + s_ * w, z + s_ * l * .6 - c_ * w, y + .12)], tone((.13, .22, .10), .25))
                        else:
                            for k_ in range(9): a = k_ * .7 + i; l = R.uniform(.14, .28); [pipe('a', 'plain', [(x, z, y), (x + math.cos(a) * l * .4, z + math.sin(a) * l * .4, y + l * .8), (x + math.cos(a) * l * .8, z + math.sin(a) * l * .8, y + l * .9)], [.008, .016, .004], tone(LEAF, .3), 4)]
                            pipe('a', 'plain', [(x, z, y - .01), (x, z, y + .05)], [.035, .02], (.36, .13, .03) if j else (.28, .05, .10), 8)
        box('a', 'wood', -.5, 1.42, 0, .5, 1.95, .46, TIMBL); pipe('a', 'steel', [(2.6, 1.62, 0), (2.6, 1.62, .34)], [.14, .17], (.30, .32, .31), 14); pipe('a', 'steel', [(2.74, 1.62, .1), (3.0, 1.62, .32), (3.08, 1.62, .36)], [.022, .016, .035], (.30, .32, .31), 8)
    return b
piece('hm_flat', flat(False), BOTH); piece('hm_gard', flat(True), BOTH)
def crane():
    """the water crane that filled the engines. It fills a barrel now, from the roof, through two kilometres of pipe or so it seems"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .25)], .40, (.24, .22, .20), 20); pipe('a', 'steel', [(0, 0, .25), (0, 0, .4), (0, 0, 2.9)], [.24, .15, .12], (.07, .11, .085), 16); [torus('a', 'steel', (0, 0, h), .14, .035, (.07, .11, .085), 2, 18, 6) for h in (.55, 1.6, 2.7)]
    pipe('a', 'steel', [(0, 0, 2.9), (.15, 0, 3.15), (.5, 0, 3.22), (1.55, 0, 3.10)], [.12, .11, .10, .085], (.07, .11, .085), 12); pipe('a', 'plain', [(1.5, 0, 3.10), (1.62, 0, 2.95), (1.62, 0, 2.05)], [.085, .095, .075], (.10, .085, .06), 10); pipe('a', 'steel', [(0, 0, 3.0), (0, 0, 3.75), (1.3, 0, 3.18)], .018, CHROM, 5); torus('a', 'steel', (-.02, .26, 1.25), .20, .022, REDP, 1, 20, 6); pipe('a', 'steel', [(0, .1, 1.25), (0, .28, 1.25)], .03, CHROM, 7)
    for x, z in ((1.62, 0), (1.35, .95)):
        for i in range(18): a, b = 6.2832 * i / 18, 6.2832 * (i + .92) / 18; face('a', 'wood', [(x + .40 * math.cos(a), z + .40 * math.sin(a), 0), (x + .40 * math.cos(b), z + .40 * math.sin(b), 0), (x + .44 * math.cos(b), z + .44 * math.sin(b), .95), (x + .44 * math.cos(a), z + .44 * math.sin(a), .95)], tone(TIMB, .2))
        [torus('a', 'steel', (x, z, h), .43, .018, (.12, .10, .09), 2, 24, 5) for h in (.2, .72)]; pipe('a', 'pane', [(x, z, .84), (x, z, .86)], .40, (.05, .08, .08), 20)
    pipe('a', 'steel', [(1.9, .42, .0), (1.9, .42, .26)], [.13, .16], (.32, .33, .32), 12)
piece('hm_crane', crane)
def semaphore(danger):
    """the home signal. Arm level: somebody is coming. Arm down: nobody is, as far as one knows"""
    def b():
        pipe('a', 'plain', [(0, 0, 0), (0, 0, .3)], .42, (.24, .22, .20), 18)
        for s in (-1, 1): beam('a', 'steel', (s * .16, 0, .3), (s * .09, 0, 7.4), .07, .10, (.20, .19, .18))
        for i in range(16): h = .6 + .42 * i; w = .16 - .07 * (h - .3) / 7.1; beam('a', 'steel', (-w, 0, h), (w, 0, h + .42), .035, .03, (.20, .19, .18)); beam('a', 'steel', (w, 0, h), (-w, 0, h + .42), .035, .03, (.20, .19, .18))
        for i in range(17): h = .5 + .36 * i; pipe('a', 'steel', [(-.16, -.13, h), (.16, -.13, h)], .012, (.12, .11, .10), 5)
        [beam('a', 'steel', (s * .16, -.13, .4), (s * .16, -.13, 6.6), .025, .025, (.12, .11, .10)) for s in (-1, 1)]; pipe('a', 'steel', [(0, 0, 7.4), (0, 0, 7.9)], [.05, .012], (.20, .19, .18), 8); ball((0, 0, 7.55), .09, WHITE, 12, 8)
        a = 0 if danger else -math.radians(48); c, s_ = math.cos(a), math.sin(a); p = (.0, .12, 6.85); q = lambda u, v, o=0: (p[0] + u * c - v * s_, p[1] + o, p[2] + u * s_ + v * c)
        face('a', 'plain', [q(-.35, -.14), q(1.75, -.18), q(1.75, .18), q(-.35, .14)], (.40, .045, .025)); face('a', 'plain', [q(1.28, -.172, .006), q(1.46, -.176, .006), q(1.46, .176, .006), q(1.28, .172, .006)], WHITE); pipe('a', 'plain', [q(1.75, 0, -.004), q(1.75, 0, .004)], .20, (.40, .045, .025), 18); [beam('a', 'steel', q(-.35, v, .0), q(1.75, v * 1.25, .0), .025, .04, (.13, .035, .02), up=(0, 1, 0)) for v in (-.14, .14)]
        pipe('a', 'steel', [q(0, 0, -.1), q(0, 0, .05)], .06, CHROM, 10)
        for i, (col, m) in enumerate(((REDP, 'nr' if danger else 'plain'), ((.05, .22, .14), 'plain' if danger else 'nt'))): u = (-.42, -.42)[i]; r = -.22 - .30 * i; f = (.30, .12 + .04, 6.55 - .26 * i); torus('a', 'steel', (-.34, .15, 6.62 - .28 * i), .115, .03, (.12, .11, .10), 1, 18, 6); pipe('a', m, [(-.34, .14, 6.62 - .28 * i), (-.34, .16, 6.62 - .28 * i)], .10, GLOWC if m in ('nr', 'nt') else tuple(v * .35 for v in col), 16)
        box('a', 'steel', -.50, -.12, 6.18, -.18, .10, 6.80, (.06, .06, .058)); pipe('a', 'steel', [(-.16, .05, 6.6), (-.10, .05, 3), (-.10, .05, .5)], .012, CHROM, 4); box('a', 'steel', -.4, .2, 0, .4, .6, .42, (.16, .15, .14)); pipe('a', 'steel', [(.0, .4, .42), (.0, .4, .8)], .03, CHROM, 7)
    return b
piece('hm_sema_a', semaphore(True), glow=LIT); piece('hm_sema_b', semaphore(False), glow=LIT)
def palisade():
    """four metres of sleepers on end, rails across, wire on top"""
    for i in range(15):
        x = -1.87 + .267 * i; h = R.uniform(2.0, 2.45); beam('a', 'wood', (x, 0, 0), (x + R.uniform(-.03, .03), R.uniform(-.03, .03), h), .25, .15, tone(SLEEP, .3), up=(0, 1, 0)); R.random() < .5 and beam('a', 'steel', (x - .06, .08, .2 + R.random()), (x + .06, .08, .2 + R.random()), .03, .01, RUSTY)
    for h in (.55, 1.55): beam('a', 'steel', (-2.0, .13, h), (2.0, .13, h), .07, .13, (.20, .10, .055), up=(0, 1, 0)); beam('a', 'steel', (-2.0, .17, h + .06), (2.0, .17, h + .06), .07, .03, (.24, .14, .085), up=(0, 1, 0))
    for x in (-1.3, 1.3): beam('a', 'wood', (x, -.1, 1.5), (x, -1.1, 0), .16, .16, SLEEP)
    P = [(-2.0 + 4.0 * i / 90, .0 + .16 * math.sin(i * 1.25), 2.45 + .16 * math.cos(i * 1.25)) for i in range(91)]; pipe('a', 'steel', P, .009, (.20, .17, .15), 4)
piece('hm_pal', palisade, BOTH)
def barrier(up):
    """the barrier of a level crossing. It weighs as much as a horse and goes up with one hand"""
    def b():
        for s in (-1, 1): box('a', 'steel', s * 2.15 - .18, -.18, 0, s * 2.15 + .18, .18, 1.15, (.17, .16, .15)); box('a', 'plain', s * 2.15 - .24, -.24, 0, s * 2.15 + .24, .24, .18, (.24, .22, .20))
        a = math.radians(72 if up else 0); c, s_ = math.cos(a), math.sin(a); p = (-2.15, .0, 1.05); n = 12
        for i in range(n): u0, u1 = -.9 + 5.3 * i / n, -.9 + 5.3 * (i + 1) / n; pipe('a', 'plain', [(p[0] + u0 * c, .26, p[2] + u0 * s_), (p[0] + u1 * c, .26, p[2] + u1 * s_)], .065 - .002 * i, WHITE if i % 2 else REDP, 9)
        box('a', 'steel', p[0] - .9 * c - .22, .1, p[2] - .9 * s_ - .22, p[0] - .9 * c + .22, .42, p[2] - .9 * s_ + .22, (.10, .09, .085)); up or [pipe('a', 'steel', [(-1.7 + .33 * i, .26, 1.02), (-1.7 + .33 * i, .26, .18)], .010, WHITE, 4) for i in range(12)]; up or pipe('a', 'steel', [(-1.75, .26, .2), (2.0, .26, .2)], .016, WHITE, 5)
        pipe('a', 'plain', [(p[0] + 2.1 * c, .33, p[2] + 2.1 * s_), (p[0] + 2.1 * c, .345, p[2] + 2.1 * s_)], .26, REDP, 20); pipe('a', 'plain', [(p[0] + 2.1 * c, .346, p[2] + 2.1 * s_), (p[0] + 2.1 * c, .352, p[2] + 2.1 * s_)], .18, WHITE, 20)
    return b
piece('hm_gate_up', barrier(True), BOTH); piece('hm_gate_dn', barrier(False), BOTH)
def watch():
    """a platform on four rails set on end, a ladder, a roof of tin, a lamp on a swivel, and a stool nobody falls asleep on"""
    for x in (-1.2, 1.2):
        for z in (-1.2, 1.2): beam('a', 'steel', (x * 1.12, z * 1.12, 0), (x, z, 5.7), .12, .12, (.20, .10, .055))
        beam('a', 'steel', (x * 1.1, -1.3, .3), (x, 1.2, 3.1), .05, .05, RUSTY)
    beam('a', 'steel', (-1.3, 1.3, .3), (1.2, 1.2, 3.1), .05, .05, RUSTY); beam('a', 'steel', (1.3, 1.3, .3), (-1.2, 1.2, 3.1), .05, .05, RUSTY)
    for i in range(11): z = -1.45 + .28 * i; beam('a', 'wood', (-1.5, z, 3.3), (1.5, z + R.uniform(-.02, .02), 3.3), .265, .10, tone(SLEEP, .3), up=(0, 0, 1))
    for z, d in ((1.42, 0), (-1.42, 0), (1.42, 1), (-1.42, 1)):
        for h in (3.55, 3.85, 4.15): beam('a', 'wood', *(((-1.5, z, h), (1.5, z, h)) if not d else ((z, -1.5, h), (z, 1.5, h))), .04, .24, tone(TIMB, .25))
    for i in range(12): x = -1.8 + .30 * (i + .5); beam('a', 'steel', (x, -1.8, 6.0), (x, 1.8, 5.55), .29, .025, tone((.17, .10, .065), .25), up=(0, 0, 1))
    for s in (-.28, .28): beam('a', 'wood', (s, 2.3, 0), (s, 1.5, 4.3), .07, .09, TIMBL)
    for i in range(12): t = (i + .7) / 12.5; pipe('a', 'wood', [(-.28, 2.3 - .8 * t, 4.3 * t), (.28, 2.3 - .8 * t, 4.3 * t)], .024, TIMBL, 6)
    pipe('a', 'steel', [(1.3, 1.35, 4.2), (1.3, 1.35, 4.6)], .03, CHROM, 6); pipe('a', 'steel', [(1.3, 1.25, 4.75), (1.42, 1.62, 4.62)], [.14, .24], (.14, .14, .13), 16); pipe('a', 'glow', [(1.42, 1.62, 4.62), (1.425, 1.635, 4.615)], .21, GLOWC, 16); pipe('a', 'wood', [(-.2, .1, 3.35), (-.2, .1, 3.9)], .16, TIMB, 10)
    pipe('a', 'plain', [(-1.15, 1.3, 5.2), (-1.15, 1.3, 5.02)], [.05, .13], (.42, .28, .06), 14)
piece('hm_watch', watch, glow=LIT)
def benchroom():
    """the corner where things are mended: the bench itself is an old piece; this is the wall of tools over it"""
    box('a', 'wood', -1.5, -.47, .95, 1.5, -.42, 2.15, tone(TIMB, .1)); T = ((-1.25, 'saw'), (-.75, 'ham'), (-.45, 'ham'), (-.1, 'key'), (.12, 'key'), (.34, 'key'), (.75, 'saw'), (1.2, 'pli'))
    for x, k in T:
        if k == 'saw': face('a', 'steel', [(x - .1, -.40, 2.0), (x + .06, -.40, 2.0), (x + .02, -.40, 1.35), (x - .03, -.40, 1.35)], CHROM); box('a', 'wood', x - .1, -.42, 2.0, x + .07, -.38, 2.12, TIMBL)
        elif k == 'ham': pipe('a', 'wood', [(x, -.39, 1.45), (x, -.39, 1.95)], .016, TIMBL, 6); box('a', 'steel', x - .09, -.42, 1.93, x + .09, -.36, 2.0, (.12, .12, .12))
        elif k == 'key': pipe('a', 'steel', [(x, -.39, 1.5), (x, -.39, 1.9)], .012, CHROM, 5); torus('a', 'steel', (x, -.39, 1.93), .035, .012, CHROM, 1, 12, 5)
        else: pipe('a', 'plain', [(x - .03, -.39, 1.5), (x, -.39, 1.75), (x + .02, -.39, 1.9)], .014, REDP, 5); pipe('a', 'plain', [(x + .05, -.39, 1.5), (x, -.39, 1.75), (x - .02, -.39, 1.9)], .014, REDP, 5)
piece('hm_tools', benchroom, BOTH)

# ---------------------------------------------------------------- the lever room
def levers():
    """twelve levers as long as a child, brass handles, blue and red and black; three of them still do something"""
    box('a', 'steel', -2.0, -.35, 0, 2.0, .35, .16, (.10, .10, .095)); box('a', 'steel', -2.0, -.30, .16, 2.0, .25, .30, (.14, .13, .12))
    for i in range(12):
        x = -1.82 + .331 * i; c = (REDP, (.05, .08, .16), (.045, .045, .045), REDP, (.05, .08, .16), (.40, .30, .07))[i % 6]; dn = i in (4, 9); z1 = .48 if dn else -.10; beam('a', 'plain', (x, .0, .28), (x, z1, 1.25), .075, .04, c); pipe('a', 'brass', [(x, z1, 1.25), (x, z1 + (.10 if dn else -.02), 1.50)], [.022, .030], GOLD if 'GOLD' in globals() else (.5, .36, .12), 8); pipe('a', 'steel', [(x + .035, .03, .5), (x + .035, z1 + .05, 1.38)], .008, CHROM, 5); box('a', 'plain', x - .07, .26, .18, x + .07, .27, .30, WHITE)
    box('a', 'wood', -2.0, -.55, 1.72, 2.0, -.28, 1.77, TIMB); [pipe('a', 'steel', [(x, -.45, .16), (x, -.45, 1.72)], .028, (.14, .13, .12), 7) for x in (-1.9, 0, 1.9)]
    for i in range(5): x = -1.6 + .8 * i; box('a', 'wood', x - .17, -.52, 1.77, x + .17, -.30, 2.15, (.20, .11, .05)); pipe('a', 'plain', [(x, -.299, 1.98), (x, -.290, 1.98)], .11, WHITE, 16); pipe('a', 'plain', [(x, -.288, 1.98), (x + (.06 if i % 2 else -.06), -.288, 2.05)], .008, (.02, .02, .02), 4); pipe('a', 'brass', [(x, -.41, 2.15), (x, -.41, 2.19), (x, -.41, 2.22)], [.055, .05, .01], (.5, .36, .12), 10)
piece('hm_levers', levers, BOTH)
def desk():
    """the block desk: the house book, a lamp with a green shade, the key of the telegraph, a mug with a ring under it"""
    box('a', 'wood', -1.0, -.45, .70, 1.0, .40, .76, (.22, .12, .06)); [box('a', 'wood', s * .72 - .24, -.42, 0, s * .72 + .24, .36, .70, (.18, .10, .05)) for s in (-1, 1)]; [box('a', 'brass', s * .72 - .05, .365, h, s * .72 + .05, .38, h + .03, (.5, .36, .12)) for s in (-1, 1) for h in (.15, .36, .56)]
    box('a', 'plain', -.42, -.18, .76, .16, .24, .79, (.16, .05, .04)); face('a', 'plain', [(-.40, -.16, .80), (-.14, -.16, .815), (-.14, .22, .815), (-.40, .22, .80)], WHITE); face('a', 'plain', [(-.12, -.16, .815), (.14, -.16, .80), (.14, .22, .80), (-.12, .22, .815)], WHITE); [pipe('a', 'plain', [(-.36 + .26 * s, -.10 + .05 * i, .818), (-.20 + .26 * s, -.10 + .05 * i, .818)], .003, (.06, .06, .10), 3) for i in range(6) for s in (0, 1)]
    pipe('a', 'brass', [(.62, -.2, .76), (.62, -.2, .79)], .11, (.5, .36, .12), 16); pipe('a', 'brass', [(.62, -.2, .78), (.62, -.2, 1.12)], .014, (.5, .36, .12), 7); pipe('a', 'plain', [(.62, -.2, 1.05), (.62, -.2, 1.18)], [.17, .05], (.03, .16, .08), 18); pipe('a', 'glow', [(.62, -.2, 1.04), (.62, -.2, 1.05)], .15, GLOWC, 16)
    box('a', 'wood', -.86, -.25, .76, -.58, .05, .79, (.15, .08, .04)); beam('a', 'brass', (-.72, -.2, .83), (-.72, .0, .83), .025, .015, (.5, .36, .12)); ball((-.72, .0, .85), .025, (.02, .02, .02), 9, 6); [torus('a', 'brass', (-.72 + o, -.18, .82), .03, .012, (.4, .2, .08), 2, 12, 5) for o in (-.05, .05)]; pipe('a', 'plain', [(.34, .12, .76), (.34, .12, .86)], .045, (.09, .12, .15), 12)
piece('hm_desk', desk, BOTH, LIT)
def winwall(k):
    """four metres of the glass round the lever room, and behind it the land, as grey as it is"""
    def b():
        z = -.42; h1 = 2.5; box('a', 'plain', -2, -.5, 0, 2, z, .85, (.40, .38, .31)); box('a', 'plain', -2, z, 0, 2, z + .02, .72, GREENP); box('a', 'wood', -2, z - .02, .83, 2, z + .12, .89, WHITE)
        face('a', 'plain', [(-2, z - .05, .85), (2, z - .05, .85), (2, z - .05, h1), (-2, z - .05, h1)], (.16, .17, .155)); hz = 1.42; rs = random.Random(ord(k)); P = [(-2, z - .045, .85)] + [(-2 + 4 * i / 24, z - .045, hz + .10 * math.sin(i * .7 + ord(k)) + .06 * math.sin(i * 1.9)) for i in range(25)] + [(2, z - .045, .85)]
        for a, c in zip(P[1:], P[2:-1]): face('a', 'plain', [(a[0], a[1], .85), (c[0], c[1], .85), c, a], (.095, .105, .090))
        for a in range(25): x = -1.95 + .16 * a + rs.uniform(-.05, .05); h = hz - .05 + rs.uniform(-.05, .05); face('a', 'plain', [(x - .05, z - .04, h - .12), (x + .05, z - .04, h - .12), (x, z - .04, h + rs.uniform(.06, .22))], tone((.050, .060, .048), .2))
        face('a', 'plain', [(-2, z - .038, .85), (2, z - .038, .85), (2, z - .038, 1.12), (-2, z - .038, 1.20)], (.070, .066, .050)); [face('a', 'plain', [(-2, z - .034, h), (2, z - .034, h - .04), (2, z - .034, h - .03), (-2, z - .034, h + .015)], (.14, .12, .10)) for h in (1.0, 1.05)]
        for i in range(6): x = -2 + .8 * i; beam('a', 'paint', (x, z + .02, .88), (x, z + .02, h1), .05 if 0 < i < 5 else .09, .07, WHITE)
        for h in (.90, 1.72, h1 - .04): beam('a', 'paint', (-2, z + .02, h), (2, z + .02, h), .05 if h == 1.72 else .09, .07, WHITE)
        if k == 'b': [beam('a', 'wood', (.05, z + .05, 1.0 + .25 * i), (.78, z + .05, 1.02 + .25 * i), .03, .2, tone(TIMBL, .25)) for i in range(3)]
        if k == 'a': face('a', 'pane', [(-1.2, z + .0, .9), (-.4, z + .0, .9), (-.4, z + .0, 1.7), (-1.2, z + .0, 1.7)], (.10, .13, .12))
    return b
piece('hm_win_a', winwall('a'), BOTH); piece('hm_win_b', winwall('b'), BOTH)
def troph():
    """the board for what one has brought home: a plank with brass plates, waiting"""
    box('a', 'wood', -2.0, -.46, 1.05, 2.0, -.40, 2.35, (.20, .11, .055)); [box('a', 'wood', -2.05, -.47, h, 2.05, -.36, h + .08, (.14, .075, .035)) for h in (1.0, 2.33)]; [box('a', 'brass', -1.75 + .58 * i - .12, -.40, 1.16, -1.75 + .58 * i + .12, -.39, 1.22, (.5, .36, .12)) for i in range(7)]
piece('hm_troph', troph, BOTH)
def trophy(k):
    """one thing each, and a plate under it"""
    def b():
        z, h = -.34, 1.75
        if k == 'foreman': P = [(0, z, h + .35), (0, z, h + .12), (.12, z, h - .02), (.13, z, h - .18), (0, z, h - .28), (-.13, z, h - .2), (-.14, z, h - .08)]; pipe('a', 'steel', P, [.03, .035, .045, .05, .045, .035, .012], (.26, .17, .07), 10); torus('a', 'steel', (0, z, h + .40), .06, .02, (.2, .19, .18), 1, 16, 6)
        elif k == 'mother':
            for s in (-1, 1): pipe('a', 'plain', [(s * .22, z, h + .18), (s * .19, z + .05, h - .05), (0, z + .11, h - .15)], [.05, .05, .045], (.40, .36, .26), 9); [pipe('a', 'plain', [(s * (.03 + .045 * i), z + .10 - .012 * i, h - .12 + .02 * i), (s * (.03 + .045 * i), z + .12 - .012 * i, h + .02 + .02 * i)], [.018, .003], (.46, .42, .32), 6) for i in range(5)]
        elif k == 'stahl': box('a', 'plain', -.2, z - .05, h - .04, .2, z + .1, h, (.10, .11, .08)); pipe('a', 'plain', [(0, z + .02, h), (0, z + .02, h + .12), (0, z + .03, h + .16)], [.16, .19, .10], (.11, .12, .085), 18); face('a', 'plain', [(-.14, z + .17, h + .02), (.14, z + .17, h + .02), (.10, z + .26, h - .03), (-.10, z + .26, h - .03)], (.02, .02, .02)); ball((0, z + .2, h + .08), .03, (.5, .36, .12), 9, 6)
        elif k == 'choir':
            for i in range(3): x = -.15 + .15 * i; ball((x, z + .02, h + .06 * (i % 2)), .095, (.40, .33, .27), 12, 9, (.85, .6, 1.15)); pipe('a', 'plain', [(x, z + .065, h - .05 + .06 * (i % 2)), (x, z + .085, h - .05 + .06 * (i % 2))], .03, (.02, .01, .01), 9); [ball((x + s * .035, z + .07, h + .03 + .06 * (i % 2)), .014, (.02, .01, .01), 6, 5) for s in (-1, 1)]
        elif k == 'alien': ball((0, z + .03, h + .05), .15, (.30, .33, .30), 16, 12, (.85, .9, 1.35)); [ball((s * .065, z + .15, h + .02), .05, (.012, .012, .014), 10, 8, (.8, .5, 1.25)) for s in (-1, 1)]; pipe('a', 'plain', [(0, z + .03, h - .12), (0, z + .05, h - .2)], [.08, .05], (.30, .33, .30), 10)
        elif k == 'walker': pipe('a', 'steel', [(-.28, z, h), (.28, z, h + .02)], .05, (.12, .12, .115), 12); pipe('a', 'steel', [(.28, z, h + .02), (.36, z, h + .02)], .075, (.10, .10, .095), 12); [torus('a', 'steel', (-.15 + .15 * i, z, h + .005), .06, .012, CHROM, 0, 14, 5) for i in range(3)]; label('7', -.02, z + .055, h + .0, .07, WHITE, thick=.003)
        elif k == 'croc': pipe('a', 'plain', [(-.05, z, h + .25), (-.02, z + .03, h + .05), (.04, z + .06, h - .25)], [.075, .06, .006], (.46, .42, .31), 12); torus('a', 'plain', (-.05, z, h + .24), .075, .02, (.24, .15, .08), 2, 14, 6)
    return b
for k in ('foreman', 'mother', 'stahl', 'choir', 'alien', 'walker', 'croc'): piece('hm_tr_' + k, trophy(k), BOTH)

# ---------------------------------------------------------------- the shelter of the family Brenner
def shed():
    """what is left of a garden shed: three walls of planks, no roof, and under the mower the lid"""
    for i in range(16): x = -1.9 + .25 * i; h = R.uniform(1.2, 2.3); beam('a', 'wood', (x, -1.4, 0), (x + R.uniform(-.05, .05), -1.4, h), .24, .04, tone((.20, .17, .13), .3), up=(0, 1, 0))
    for i in range(9): z = -1.3 + .26 * i; h = R.uniform(.5, 1.9) * (1 - .05 * i); beam('a', 'wood', (-2.0, z, 0), (-2.0, z + R.uniform(-.04, .04), h), .04, .24, tone((.20, .17, .13), .3), up=(0, 1, 0))
    beam('a', 'wood', (-2.0, -1.4, 0), (-2.0, -1.4, 2.5), .12, .12, TIMB); beam('a', 'wood', (2.05, -1.4, 0), (2.05, -1.4, 2.2), .12, .12, TIMB); beam('a', 'wood', (-2, -1.4, 2.3), (.9, -1.38, 1.7), .10, .10, TIMB)
    for i in range(7): beam('a', 'wood', (R.uniform(-1.8, 1.8), R.uniform(.6, 1.5), .03), (R.uniform(-1.8, 1.8), R.uniform(.6, 1.5), .05), .22, .03, tone((.20, .17, .13), .3), up=(0, 0, 1))
    box('a', 'plain', -.95, -.85, 0, .95, .65, .16, (.24, .23, .21)); box('a', 'steel', -.72, -.66, .16, .72, .46, .24, (.11, .15, .11)); [box('a', 'steel', x - .03, -.66, .24, x + .03, .46, .27, (.09, .12, .09)) for x in (-.5, 0, .5)]; torus('a', 'steel', (0, -.1, .30), .17, .022, RUSTY, 2, 20, 6); pipe('a', 'steel', [(-.17, -.1, .30), (.17, -.1, .30)], .015, RUSTY, 5); pipe('a', 'steel', [(0, -.27, .30), (0, .07, .30)], .015, RUSTY, 5)
    [pipe('a', 'steel', [(x, -1.15, 0), (x, -1.15, .55), (x + .12, -1.15, .68), (x + .24, -1.15, .6)], .07, (.15, .13, .11), 9) for x in (1.3,)]; pipe('a', 'wood', [(-1.7, -1.2, .05), (-1.5, -1.3, 1.5)], .018, TIMBL, 6); face('a', 'steel', [(-1.58, -1.25, 1.5), (-1.42, -1.25, 1.5), (-1.44, -1.28, 1.78), (-1.52, -1.28, 1.82), (-1.60, -1.28, 1.76)], RUSTY)
piece('hm_shed', shed)
def growbench():
    """a shelf of green under violet tubes: lettuce, cress, and one tomato that means it"""
    for h in (.45, 1.15): box('a', 'steel', -1.4, -.45, h, 1.4, .25, h + .04, (.24, .25, .24)); box('a', 'plain', -1.36, -.41, h + .04, 1.36, .21, h + .15, (.10, .11, .12)); box('a', 'plain', -1.32, -.37, h + .15, 1.32, .17, h + .155, EARTH); box('a', 'steel', -1.35, -.2, h + .58, 1.35, .02, h + .62, (.2, .2, .2)); tube([(-1.3, -.09, h + .56), (1.3, -.09, h + .56)], 'nr', .025)
    [beam('a', 'steel', (x, z, 0), (x, z, 1.8), .04, .04, (.24, .25, .24)) for x in (-1.4, 1.4) for z in (-.45, .25)]
    for h in (.60, 1.30):
        for i in range(13):
            for z in (-.28, -.06, .12):
                x = -1.24 + .205 * i + R.uniform(-.02, .02)
                for k in range(7): a = k * .9 + i; l = R.uniform(.07, .15); face('a', 'plain', [(x, z, h), (x + l * .6 * math.cos(a) - .03, z + l * .6 * math.sin(a), h + .07), (x + l * math.cos(a), z + l * math.sin(a), h + .10), (x + l * .6 * math.cos(a) + .03, z + l * .6 * math.sin(a), h + .06)], tone(R.choice((LEAF, LEAFL, (.22, .09, .07))), .25))
piece('hm_grow', growbench, BOTH, LIT)
def tank():
    """a tank for six people and twelve years"""
    pipe('a', 'steel', [(-1.2, 0, .95), (1.2, 0, .95)], .72, (.13, .17, .16), 30); [pipe('a', 'steel', [(s * 1.2, 0, .95), (s * 1.34, 0, .95), (s * 1.38, 0, .95)], [.72, .5, .05], (.13, .17, .16), 30) for s in (-1, 1)]; [torus('a', 'steel', (x, 0, .95), .725, .018, (.09, .12, .11), 0, 30, 5) for x in (-.8, 0, .8)]; [box('a', 'plain', x - .12, -.6, 0, x + .12, .6, .42, (.24, .23, .21)) for x in (-.8, .8)]
    pipe('a', 'steel', [(1.0, .5, .5), (1.0, .85, .5), (1.0, .85, .36)], .035, (.5, .36, .12), 8); torus('a', 'steel', (1.0, .72, .62), .07, .014, REDP, 2, 14, 5); pipe('a', 'steel', [(-.9, 0, 1.6), (-.9, 0, 2.5)], .06, CHROM, 8); label('3000 L', 0, .735, 1.02, .26, WHITE, thick=.003); pipe('a', 'plain', [(1.0, .86, 0), (1.0, .86, .26)], [.14, .17], (.06, .12, .2), 12)
piece('hm_tank', tank, BOTH)
def calend():
    """a calendar with a page for every day until the children are grown, and a little machine that tears one off"""
    box('a', 'plain', -.42, -.48, 1.2, .42, -.45, 2.15, (.24, .10, .06)); box('a', 'plain', -.34, -.45, 1.3, .34, -.38, 1.85, WHITE); label('6', 0, -.375, 1.58, .42, (.30, .04, .03), thick=.003); box('a', 'plain', -.34, -.375, 1.76, .34, -.372, 1.85, (.30, .04, .03)); box('a', 'steel', -.40, -.46, 1.88, .40, -.32, 2.05, CHROM); tube([(.3, -.31, 1.96), (.31, -.31, 1.96)], 'nt', .02)
    for i in range(70): x, z, a = R.gauss(0, .38), R.gauss(.05, .22), R.random() * 3; h = .008 * i * max(0, 1 - abs(x) * 1.4) + .01; c, s = math.cos(a) * .15, math.sin(a) * .15; face('a', 'plain', [(x - c, z - s, h), (x + s, z - c, h + .01), (x + c, z + s, h), (x - s, z + c, h + .012)], tone(WHITE, .2))
piece('hm_calend', calend, BOTH, LIT)
def nightclock():
    """the clock out of a signal box: a tall case with a pendulum, and beside it the drum with fourteen pins that rings a bell two kilometres away"""
    WD = (.17, .085, .035); BR = (.5, .36, .12)
    box('a', 'wood', -.95, -.42, 0, -.15, .10, .16, tone(WD, .1)); box('a', 'wood', -.90, -.40, .16, -.20, .04, 1.55, WD); box('a', 'wood', -.97, -.43, 1.55, -.13, .12, 2.12, tone(WD, .1)); box('a', 'wood', -1.0, -.44, 2.12, -.10, .15, 2.18, TIMB); box('a', 'wood', -.90, -.38, 2.18, -.20, .08, 2.25, WD); [ball((x, .02, 2.29), .05, BR, 12, 8) for x in (-.84, -.55, -.26)]
    box('a', 'plain', -.80, .042, .30, -.30, .046, 1.45, (.035, .025, .02)); [box('a', 'wood', *b, tone(WD, .12)) for b in ((-.84, .045, .26, -.78, .075, 1.49), (-.32, .045, .26, -.26, .075, 1.49), (-.84, .045, 1.43, -.26, .075, 1.49), (-.84, .045, .26, -.26, .075, .32))]
    pipe('a', 'brass', [(-.53, .060, 1.42), (-.48, .060, .66)], .010, BR, 6); pipe('a', 'brass', [(-.475, .052, .58), (-.475, .070, .58)], .095, BR, 22); [pipe('a', 'brass', [(x, .058, 1.42), (x, .058, h)], .004, BR, 4) for x, h in ((-.68, 1.02), (-.38, .88))]; [pipe('a', 'brass', [(x, .058, h), (x, .058, h - .20)], .032, BR, 10) for x, h in ((-.68, 1.02), (-.38, .88))]
    pipe('a', 'brass', [(-.55, .118, 1.83), (-.55, .135, 1.83)], .245, BR, 32); pipe('a', 'plain', [(-.55, .136, 1.83), (-.55, .140, 1.83)], .215, WHITE, 32)
    for i in range(12): a = math.pi * i / 6; r = .17 if i % 3 else .155; beam('a', 'plain', (-.55 + r * math.sin(a), .143, 1.83 + r * math.cos(a)), (-.55 + .198 * math.sin(a), .143, 1.83 + .198 * math.cos(a)), .018 if i % 3 == 0 else .010, .004, (.03, .03, .03))
    for a, l, w in ((math.radians(98.5), .105, .020), (math.radians(102), .165, .012)): beam('a', 'plain', (-.55 - .03 * math.sin(a), .149 + w * .2, 1.83 - .03 * math.cos(a)), (-.55 + l * math.sin(a), .149 + w * .2, 1.83 + l * math.cos(a)), w, .005, (.02, .02, .02))
    box('a', 'wood', -.05, -.40, .62, .95, .16, .68, WD); [beam('a', 'wood', (x, z, 0), (x, z, .62), .06, .06, tone(WD, .1)) for x in (0, .9) for z in (-.34, .10)]; box('a', 'wood', -.02, -.36, .22, .92, .12, .26, WD)
    [box('a', 'brass', x - .02, -.25, .68, x + .02, .02, 1.02, BR) for x in (.10, .78)]; pipe('a', 'brass', [(.06, -.11, .93), (.84, -.11, .93)], .018, BR, 8); pipe('a', 'brass', [(.24, -.11, .93), (.66, -.11, .93)], .165, (.42, .30, .10), 28)
    for i in range(14): a = -.9 + (i + (3 if i > 6 else 0)) * .19; pipe('a', 'steel', [(.45 + (.10 if i % 2 else -.10), -.11 + .165 * math.sin(a), .93 + .165 * math.cos(a)), (.45 + (.10 if i % 2 else -.10), -.11 + .205 * math.sin(a), .93 + .205 * math.cos(a))], .011, CHROM, 6)
    torus('a', 'brass', (.93, -.11, .93), .12, .014, BR, 0, 24, 6); [beam('a', 'brass', (.93, -.11 - .11 * math.cos(a), .93 - .11 * math.sin(a)), (.93, -.11 + .11 * math.cos(a), .93 + .11 * math.sin(a)), .012, .012, BR) for a in (0, math.pi / 2)]; beam('a', 'steel', (.45, .12, .72), (.45, .06, 1.20), .022, .016, CHROM); ball((.45, .055, 1.21), .028, CHROM, 10, 7)
    box('a', 'plain', .30, -.34, .26, .60, -.05, .56, (.07, .09, .08)); [pipe('a', 'brass', [(x, -.2, .56), (x, -.2, .60)], .018, BR, 7) for x in (.37, .53)]; pipe('a', 'plain', [(.53, -.2, .60), (.66, -.38, .9), (.70, -.45, 1.5), (.70, -.46, 2.5)], .010, (.25, .04, .03), 5); pipe('a', 'plain', [(.37, -.2, .60), (.25, -.3, .8), (.0, -.38, 1.0), (-.16, -.36, 1.1)], .009, (.04, .04, .05), 5)
    pipe('a', 'glow', [(-.12, -.25, 2.0), (-.12, -.25, 2.01)], .001, GLOWC, 4)
piece('br_clock', nightclock, BOTH)
def peg():
    """room for something: a stake with a little board, and a chalk cross on it"""
    beam('a', 'wood', (0, 0, -.05), (.02, 0, 1.02), .065, .05, TIMBL, up=(0, 1, 0)); box('a', 'wood', -.24, .03, .66, .26, .055, .98, TIMB)
    for p, q in (((-.10, .06, .72), (.12, .06, .92)), ((-.10, .06, .92), (.12, .06, .72))): beam('a', 'plain', p, q, .006, .028, (.72, .71, .66), up=(0, 1, 0))
    for i in range(9): a = i * .7; x, z = .12 * math.cos(a), .12 * math.sin(a); face('a', 'plain', [(x - .03, z, .0), (x + .03, z + .01, .0), (x + .02, z + .02, .05 + .02 * (i % 3))], tone((.15, .13, .10), .3))
piece('hm_peg', peg)
def chalk():
    """the same on boards: four corners and a cross, drawn by somebody on their knees"""
    C = (.58, .57, .53)
    for sx in (-1, 1):
        for sz in (-1, 1): box('a', 'plain', min(sx * .42, sx * .20), sz * .42 - .014, .0, max(sx * .42, sx * .20), sz * .42 + .014, .004, C); box('a', 'plain', sx * .42 - .014, min(sz * .42, sz * .20), .0, sx * .42 + .014, max(sz * .42, sz * .20), .004, C)
    beam('a', 'plain', (-.13, -.13, .003), (.13, .13, .003), .03, .003, C, up=(0, 0, 1)); beam('a', 'plain', (-.13, .13, .003), (.13, -.13, .003), .03, .003, C, up=(0, 0, 1))
piece('hm_chalk', chalk)
