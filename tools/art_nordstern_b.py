# the second half of tools/art_nordstern.py: what stands on the deck, and the list of pictures
def lattice(p0, p1, q0, q1, n, r=.05, col=CREAM):
    """two legs of a mast (p0-p1 and q0-q1) and what ties them together"""
    A = lambda a, b, t: tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n; c = tone(col, .15); pipe('a', 'steel', [A(p0, p1, t0), A(q0, q1, t0)], r, c, 5, cap=False)
        if R.random() < .93: pipe('a', 'steel', [A(p0, p1, t0), A(q0, q1, t1)], r * .8, c, 5, cap=False)
        if R.random() < .93: pipe('a', 'steel', [A(q0, q1, t0), A(p0, p1, t1)], r * .8, c, 5, cap=False)
DB, DF, DT = 5.8, 5.0, 38.0                              # half the foot of the derrick, its floor, its top
def derrick_low():
    for x in (-1, 1):
        for z in (-1, 1): box('a', 'steel', x * DB - .55, z * DB - .55, 0, x * DB + .55, z * DB + .55, DF, HULL); box('a', 'steel', x * DB - .9, z * DB - .9, 0, x * DB + .9, z * DB + .9, .25, TAR)
    for s in (-1, 1): lattice((-DB, s * DB, .4), (-DB, s * DB, DF), (DB, s * DB, .4), (DB, s * DB, DF), 1, .14, HULL); lattice((s * DB, -DB, .4), (s * DB, -DB, DF), (s * DB, DB, .4), (s * DB, DB, DF), 1, .14, HULL)
    for z in (-5.9, -2, 2, 5.9): beam('a', 'steel', (-6.2, z, DF - .35), (6.2, z, DF - .35), .3, .5, tuple(v * .8 for v in HULL))
    pipe('a', 'steel', [(0, 0, 0), (0, 0, DF)], .32, (.14, .13, .12), 12); pipe('a', 'steel', [(0, 0, 1.0), (0, 0, 3.6)], .75, (.30, .10, .03), 16); [torus('a', 'steel', (0, 0, h), .78, .12, TAR, 2, 20, 6) for h in (1.0, 1.9, 2.8, 3.6)]; [pipe('a', 'steel', [(0, 0, h), (1.7 * s, 0, h)], .22, (.30, .10, .03), 10) for h in (1.45, 2.35) for s in (-1, 1)]
def derrick_top():
    """the drill floor with its hut, and the tower over it"""
    box('a', 'steel', -6.6, -6.6, DF - .1, 6.6, 6.6, DF + .1, PLATE); [railing(a, b, DF + .1, SAFE) for a, b in (((-6.5, 6.5), (1.2, 6.5)), ((3.8, 6.5), (6.5, 6.5)), ((6.5, -6.5), (6.5, 6.5)), ((-6.5, -6.5), (-6.5, 6.5)), ((-6.5, -6.5), (6.5, -6.5)))]
    b, t = 4.7, 1.25; C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; foot = [(x * b, z * b, DF + .1) for x, z in C]; head = [(x * t, z * t, DT) for x, z in C]
    for p, q in zip(foot, head): pipe('a', 'steel', [p, q], .17, CREAM, 8)
    for i in range(4): j = (i + 1) % 4; lattice(foot[i], head[i], foot[j], head[j], 11, .062, CREAM)
    at = lambda h: b + (t - b) * (h - DF) / (DT - DF)
    for h, k in ((14.3, 1), (23.6, 1)):                  # where a man stood and caught the pipes
        w = at(h) + .2; box('a', 'steel', -w, -w - 1.1, h, w, -w + .6, h + .07, (.13, .12, .11)); railing((-w, -w - 1.1), (w, -w - 1.1), h, SAFE)
        box('a', 'steel', w - .6, -w, h, w + 1.1, w, h + .07, (.13, .12, .11)); railing((w + 1.1, -w), (w + 1.1, w), h, SAFE)
    for s, ax in ((1, 0), (1, 1)):                       # boards against the wind, as far as the wind has left them
        for i in range(9):
            for lv in range(2):
                if R.random() < .30: continue
                u0, u1 = -4.5 + i, -3.52 + i; h0 = DF + .2 + 2.1 * lv; V = [(u0, at(h0) + .2, h0), (u1, at(h0) + .2, h0), (u1, at(h0 + 2) + .2, h0 + 2), (u0, at(h0 + 2) + .2, h0 + 2)]; face('a', 'steel', V if ax == 0 else [(q, p, h) for p, q, h in V], tuple(v * R.uniform(.7, 1.2) for v in (.30, .085, .03)))
    for i in range(13): x = -3.2 + .32 * i; pipe('a', 'steel', [(x, -2.6 + .1 * (i % 3), DF + .1), (x * .62 + .2, -at(23.6) + .5, 23.4)], .085, (.13, .09, .07), 6)      # stands of pipe, all leaning on one side
    for x in (-.25, -.08, .08, .25): pipe('a', 'plain', [(x, 0, DT - .6), (x, 0, 17.5)], .022, TAR, 4)
    box('a', 'paint', -.55, -.35, 15.6, .55, .35, 17.5, SAFE); torus('a', 'steel', (0, 0, 15.0), .38, .09, TAR, 1, 16, 6); pipe('a', 'steel', [(0, 0, 14.5), (0, 0, 9.4)], .16, (.14, .13, .12), 9); pipe('a', 'steel', [(0, 0, 9.4), (0, 0, DF)], .09, (.15, .11, .09), 8)
    box('a', 'steel', -1.9, -1.9, DT - .2, 1.9, 1.9, DT, (.13, .12, .11)); [railing(a_, b_, DT, SAFE) for a_, b_ in (((-1.9, 1.9), (1.9, 1.9)), ((1.9, -1.9), (1.9, 1.9)))]; [torus('a', 'steel', (-.6 + .3 * i, 0, DT + .5), .5, .07, OXIDE, 0, 18, 5) for i in range(5)]
    for s in (-1, 1): pipe('a', 'steel', [(s * 1.2, 0, DT), (0, 0, DT + 3.4)], .07, CREAM, 6)
    pipe('a', 'steel', [(0, 0, DT + 3.4), (0, 0, DT + 6.0)], .04, TAR, 5); ball((0, 0, DT + 4.0), .18, (.3, .04, .03), 10, 6, (1, 1, 1), 'plain')
    box('a', 'steel', 3.0, .4, DF + .1, 6.2, 5.8, DF + 2.7, CREAM); flat2(3.0, .4, 6.2, 5.8, DF + 2.7); opening('z', 5.8, 4.6, DF + .2, .9, 2.0, False, 0); [opening('x', 6.2, 1.6 + 1.5 * i, DF + 1.1, 1.1, 1.0, False, 2) for i in range(3)]
    box('a', 'steel', -6.0, 2.2, DF + .1, -3.4, 5.6, DF + 1.5, (.05, .10, .085)); pipe('a', 'steel', [(-5.9, 3.9, DF + 1.2), (-3.5, 3.9, DF + 1.2)], .75, (.16, .12, .09), 18)      # the drum
    for i in range(14): q = i / 13; box('a', 'steel', 1.3, 6.6 + 3.1 * q, DF - DF * q - .0, 3.7, 6.6 + 3.1 * q + .3, DF - DF * q + .06, (.14, .13, .12))
    for x in (1.3, 3.7): beam('a', 'steel', (x, 6.6, DF - .1), (x, 9.9, 0), .08, .22, SAFE); pipe('a', 'steel', [(x, 6.6, DF + 1), (x, 9.9, 1.0)], .03, SAFE, 5); [pipe('a', 'steel', [(x, 6.6 + 3.3 * q, DF - DF * q), (x, 6.6 + 3.3 * q, DF - DF * q + 1)], .025, SAFE, 4) for q in (.33, .66, 1)]
def flat2(x0, z0, x1, z1, h, col=(.085, .078, .070)):
    box('a', 'steel', x0 - .15, z0 - .15, h, x1 + .15, z1 + .15, h + .14, col)
QW, QL, QS = 7.0, 15.0, 3.1                              # half the width, half the length, a storey
def quarters():
    """where forty-seven people slept: three storeys and a room of glass on top (the fire stair outside is a piece of its own, np_fire)"""
    H = 3 * QS
    plates('x', QW, -QL, QL, .0, H, CREAM, 3.0, 3); plates('z', QL, -QW, QW, .0, H, CREAM, 2.8, 3); box('a', 'plain', -QW, -QL, 0, QW - .1, QL - .1, H, (.03, .03, .03)); flat2(-QW, -QL, QW, QL, H)
    for h in (QS, 2 * QS): beam('a', 'steel', (QW + .14, -QL, h), (QW + .14, QL, h), .16, .26, (.24, .06, .03)); beam('a', 'steel', (-QW, QL + .14, h), (QW, QL + .14, h), .16, .26, (.24, .06, .03))
    lit = {(2, 8): 1, (2, 7): 1, (1, 8): 0, (0, 2): 0}
    for s in range(3):
        for i in range(9):
            z = -13 + 3.2 * i
            if s == 0 and i in (4, 5): continue
            opening('x', QW, z, s * QS + 1.15, 1.2, 1.05, bool(lit.get((s, i))), 0 if (s * 7 + i * 5) % 11 else 1)
        for i in range(4): opening('z', QL, -4.9 + 3.2 * i, s * QS + 1.15, 1.2, 1.05, (s, i) == (2, 1), 0 if (s + i) % 5 else 1)
    opening('x', QW, 1.3, .1, 1.5, 2.2, False, 0); box('a', 'steel', QW + .05, .5, .12, QW + .15, 2.0, 2.25, (.05, .11, .10)); torus('a', 'steel', (QW + .22, 1.25, 1.3), .2, .03, TAR, 0, 14, 5); slab(QW, -.3, 2.6, QW + 1.6, 3.0, 2.72, CREAM, 'steel'); bulkhead(QW + .02, 2.5, 2.3, (1, 0))
    text('a', 'NORDSTERN', QW + .17, 1.2, 2 * QS + .42, .62, (.05, .055, .06), 0)
    pipe('a', 'steel', [(QW + .16, -3.0, H + .1), (QW + .16, -3.0, 4.5), (QW + .35, -3.0, 4.2), (QW + 1.0, -3.0, 4.0), (QW + 1.0, -3.0, 3.55)], .075, (.22, .20, .17), 8); [pipe('a', 'steel', [(QW, -3.0, h_), (QW + .26, -3.0, h_)], .11, OXIDE, 6) for h_ in (8.4, 6.9, 5.0)]      # rain from the roof, down into the tank
    pipe('a', 'plain', [(QW + 1.0, -3.0, 3.62), (QW + 1.02, -3.0, 3.25)], [.10, .05], (.36, .30, .22), 8)
    for a, b in (((-QW, QL), (QW, QL)), ((QW, -QL), (QW, QL))): railing(a, b, H + .14, SAFE)
    h = H + .14; box('a', 'plain', -5.6, 4.2, h, 4.6, 13.4, h + 2.8, (.03, .03, .03)); plates('x', 4.7, 4.1, 13.5, h, h + 1.0, CREAM, 3, 1); plates('z', 13.5, -5.7, 4.7, h, h + 1.0, CREAM, 3, 1); strip(-5.6, 4.6, 13.52, h + 1.0, h + 2.4, 7); sidestrip(4.2, 13.4, 4.72, h + 1.0, h + 2.4, 6)
    for z in (7.8, 11): face('a', 'glow', [(4.745, z - .6, h + 1.1), (4.745, z + .6, h + 1.1), (4.745, z + .6, h + 2.3), (4.745, z - .6, h + 2.3)], (.9, .6, .25))
    flat2(-5.9, 3.9, 4.9, 13.7, h + 2.8); pipe('a', 'steel', [(-3, 8, h + 2.9), (-3, 8, h + 12.5)], [.12, .04], CREAM, 7); [pipe('a', 'steel', [(-3, 8, h + 12), (-3 + a, 8 + b, h + 2.9)], .012, TAR, 3) for a, b in ((-2.6, 0), (6, 0), (0, 5), (0, -3))]; [pipe('a', 'steel', [(-3 - .9 + .2 * i, 8, h + 7 + 1.2 * i), (-3 + .9 - .2 * i, 8, h + 7 + 1.2 * i)], .025, TAR, 4) for i in range(4)]
    grid('a', 'paint', lambda u, v: (1.5 + 1.5 * v * math.cos(6.283 * u), 6 + 1.5 * v * math.sin(6.283 * u) * .8, h + 3.6 + .9 * v * math.sin(6.283 * u) + .5 * v * v), 20, 5, CREAM, .05); pipe('a', 'steel', [(1.5, 6, h + 2.9), (1.5, 6, h + 3.7)], .1, TAR, 7)
    for z in (-12, -8.6): pipe('a', 'steel', [(-3.5, z, h), (-3.5, z, h + 2.0)], 1.35, (.27, .075, .03), 22); torus('a', 'steel', (-3.5, z, h + 2.0), 1.3, .07, TAR, 2, 22, 5)
    for x, z in ((2, -11), (4, -6), (0, -3.5), (-4, 0)): pipe('a', 'steel', [(x, z, h), (x, z, h + 1.0), (x + .25, z + .25, h + 1.3)], .2, GREYG, 9); ball((x + .3, z + .3, h + 1.35), .32, GREYG, 10, 6, (1, 1, .7), 'steel')
    pipe('a', 'plain', [(5.9, -12.5, h + 1.9), (5.9, -7, h + 1.75), (5.9, -1.5, h + 1.9)], .012, (.4, .38, .3), 4); [pipe('a', 'steel', [(5.9, z, h), (5.9, z, h + 2)], .03, TAR, 5) for z in (-12.5, -1.5)]      # somebody's washing
    for i, (w, l, c) in enumerate(((.8, 1.1, (.44, .42, .36)), (.5, .6, (.12, .05, .05)), (.9, 1.2, (.10, .14, .19)), (.3, .5, (.5, .46, .36)), (.3, .5, (.5, .46, .36)), (1.2, 1.3, (.42, .40, .34)))): z = -11.6 + 1.6 * i; cloth2(5.9, z, h + 1.82, w, l, c)
    for i in range(46):
        on = R.random() < .6; u = R.uniform(-QL + 1, QL - 1) if on else R.uniform(-QW + .5, QW - .5); y = R.choice((H, 2 * QS, QS)) - .1; w, l = R.uniform(.04, .22), R.uniform(.6, 2.4); c = tone(R.choice(((.14, .05, .018), (.10, .04, .02), (.20, .09, .035))), .2); V = [(u - w, y), (u + w, y), (u + w * .3, max(.1, y - l)), (u - w * .3, max(.1, y - l))]; face('a', 'plain', [(QW + .07, a, b) if on else (a, QL + .07, b) for a, b in V], c)
def cloth2(x, z, h, w, l, col): grid('a', 'plain', lambda u, v: (x + .10 * v * math.sin(u * 9 + z * 3) + .16 * v, z + w * u, h - l * v), 8, 6, col, .05)
def boom():
    """the arm the flame stands at the end of: from the foot at the origin up and out, straight to the right of the picture"""
    L, Hh = 9.0, 5.5; n = 6; A = lambda t, a, b: (L * t + a * .7071, -L * t + a * .7071, 1.2 + Hh * t + b); S_ = ((-.9, 0), (.9, 0), (0, 1.5))
    sc_ = lambda t: 1 - .45 * t
    P = [[A(i / n, a * sc_(i / n), b * sc_(i / n)) for i in range(n + 1)] for a, b in S_]
    for k in range(3): pipe('a', 'steel', P[k], .11, SAFE if k < 2 else (.28, .15, .03), 7)
    for i in range(n):
        for a, b in ((0, 1), (1, 2), (0, 2)): c = tone(SAFE, .2); pipe('a', 'steel', [P[a][i], P[b][i]], .05, c, 5, cap=False); pipe('a', 'steel', [P[a][i], P[b][i + 1]] if i % 2 else [P[b][i], P[a][i + 1]], .045, c, 5, cap=False)
    pipe('a', 'steel', [(-1.42, .79, 1.3), (-.95, .79, 1.3), (-.40, .35, 1.05), A(0, .0, -.6), A(.02, .0, -.3)], [.24, .24, .2, .17, .16], (.24, .10, .04), 12); torus('a', 'steel', (-1.35, .79, 1.3), .30, .07, TAR, 0, 16, 5)      # from the valve
    pipe('a', 'steel', [A(0, .0, -.6)] + [A(t, 0, .35) for t in (.05, .5, 1.0)] + [A(1.03, 0, 1.3)], .16, (.16, .12, .10), 9); pipe('a', 'steel', [A(t, .35, .25) for t in (0, .5, 1.0)], .05, (.25, .16, .06), 6)
    e = A(1.03, 0, 1.3); pipe('a', 'steel', [e, (e[0], e[1], e[2] + 1.0), (e[0], e[1], e[2] + 1.1)], [.2, .34, .44], SOOT, 14); torus('a', 'steel', (e[0], e[1], e[2] + .9), .62, .06, SOOT, 2, 18, 5); [pipe('a', 'steel', [(e[0] + .6 * math.cos(a), e[1] + .6 * math.sin(a), e[2] + .9), (e[0] + .35 * math.cos(a), e[1] + .35 * math.sin(a), e[2] + .4)], .03, SOOT, 4) for a in (0, 2.1, 4.2)]
    for s in (-.9, .9): x, z = s * .7071, s * .7071; pipe('a', 'steel', [(x - .8, z + .8, 0), A(.18, s * .9, 0)], .10, HULL, 7); box('a', 'steel', x - .35, z - .35, 0, x + .35, z + .35, 1.25, HULL)
    for s in (-1, 1): pipe('a', 'plain', [A(.72, s * .6, .8), (-1.5 + 5 * (s > 0), -1.5 - 5 * (s < 0) , .4)], .03, TAR, 4)
def valvehouse():
    """the foot of the flare: a pipe as thick as a thigh, three wheels, and somebody's chair in the lee of it. 5 by 4"""
    pipe('a', 'steel', [(-2.4, .6, -.0), (-2.4, .6, 1.0), (-1.9, .6, 1.3), (2.90, .6, 1.3)], .24, (.30, .10, .03), 12); [torus('a', 'steel', (x, .6, 1.3), .30, .07, TAR, 0, 16, 5) for x in (-1.2, -.4, .6, 1.3, 2.78)]
    for x, r in ((-.8, .30), (.95, .46)): pipe('a', 'steel', [(x, .6, 1.4), (x, .6, 2.0)], .09, TAR, 8); torus('a', 'steel', (x, .6, 2.02), r, .045, (.34, .035, .02), 2, 22, 6); [pipe('a', 'steel', [(x - r * math.cos(a), .6 - r * math.sin(a), 2.02), (x + r * math.cos(a), .6 + r * math.sin(a), 2.02)], .025, (.34, .035, .02), 5) for a in (.3, 1.35, 2.4)]
    pipe('a', 'plain', [(.1, .86, 1.3), (.1, .96, 1.3)], .17, (.5, .47, .4), 18); pipe('a', 'steel', [(.1, .84, 1.3), (.1, .94, 1.3)], .20, BRASS, 18)
    for x in (-1.6, 1.6): beam('a', 'steel', (x, .6, 0), (x, .6, 1.1), .16, .16, HULL)
    W = (.20, .195, .17)                                 # the lee: three sheets of tin, and a roof on them
    for i in range(9): beam('a', 'steel', (-2.3 + .28 * i, -1.5, 0), (-2.3 + .28 * i, -1.5, 2.15 + .03 * (i % 3)), .285, .03, tone(R.choice((W, (.10, .13, .12), (.26, .08, .035))), .2), up=(0, 1, 0))
    for i in range(6): beam('a', 'steel', (-2.44, -1.5 + .28 * i, 0), (-2.44, -1.5 + .28 * i, 2.1), .285, .03, tone(W, .2), up=(1, 0, 0))
    for i in range(9): beam('a', 'steel', (-2.3 + .28 * i, -1.7, 2.3), (-2.3 + .28 * i, .15, 2.05), .285, .03, tone(W, .25))
    beam('a', 'wood', (-.1, .1, 0), (-.1, .1, 2.05), .09, .09, (.3, .2, .12)); cx, cz = -1.2, -.75; C = (.25, .15, .08)
    for a, b in ((-.3, -.28), (.3, -.28), (-.3, .28), (.3, .28)): beam('a', 'wood', (cx + a, cz + b, 0), (cx + a, cz + b, .5 if b > 0 else 1.15), .06, .06, C)
    box('a', 'plain', cx - .36, cz - .33, .46, cx + .36, cz + .33, .60, (.17, .06, .05)); box('a', 'plain', cx - .33, cz - .34, .6, cx + .33, cz - .22, 1.15, (.17, .06, .05)); grid('a', 'plain', lambda u, v: (cx - .38 + .76 * u, cz + .36 + .05 * math.sin(u * 14), .62 - .42 * v), 8, 4, (.30, .27, .20), .1)
    crate('a', -.35, -.95, .5); pipe('a', 'plain', [(-.35, -.95, .5), (-.35, -.95, .62)], .05, CREAM, 10); pipe('a', 'glass', [(-.5, -1.05, .5), (-.5, -1.05, .7), (-.5, -1.05, .78)], [.045, .045, .016], (.03, .08, .04), 10)
    pipe('a', 'steel', [(-1.9, -1.35, 1.75), (-1.9, -1.35, 1.95)], .07, TAR, 8); pipe('a', 'glow', [(-1.9, -1.35, 1.58), (-1.9, -1.35, 1.75)], .06, (.9, .6, .25), 10)
    for i in range(7): x = -2.1 + .2 * i; pipe('a', 'glass', [(x, .42, 0), (x, .42, .22), (x, .42, .3)], [.045, .045, .016], R.choice(((.03, .08, .04), (.10, .05, .02))), 9)
def piperack():
    """drill pipe, nine metres to the length, in a bed of posts: 12 by 6, and it has run down to one side"""
    for x in (-4.6, 0, 4.6):
        beam('a', 'steel', (x, -3, .22), (x, 3, .22), .3, .3, HULL); [beam('a', 'steel', (x, z, 0), (x, z, 2.6), .2, .2, SAFE, up=(0, 1, 0)) for z in (-3, 3)]
    for k in range(7):
        for i in range(30 - 4 * k):
            z = -2.8 + .19 * i + .09 * (k % 2) + .02 * R.random(); y = .48 + .165 * k
            if z > 2.85: continue
            o = R.uniform(-.25, .25) + (R.uniform(.5, 1.6) if R.random() < .06 else 0); c = tone(R.choice(((.13, .07, .05), (.15, .09, .06), (.11, .10, .09), (.17, .07, .035))), .2); pipe('a', 'steel', [(-5.3 + o, z, y), (5.3 + o, z, y)], .088, c, 8); pipe('a', 'plain', [(5.3 + o, z, y), (5.31 + o, z, y)], .06, (.01, .01, .01), 8); pipe('a', 'steel', [(4.9 + o, z, y), (5.25 + o, z, y)], .10, c, 8)
def mudtank(k=0):
    """5 by 5, 3.4 high: one of the silos that fed the hole"""
    pipe('a', 'steel', [(0, 0, 1.0), (0, 0, 1.6), (0, 0, 5.2), (0, 0, 5.7)], [.5, 1.9, 1.9, .9], (.38, .36, .30) if not k else (.27, .075, .03), 26)
    for a in (.4, 1.97, 3.54, 5.11): c, s = math.cos(a) * 1.85, math.sin(a) * 1.85; pipe('a', 'steel', [(c, s, 0), (c, s, 2.4)], .11, HULL, 7)
    for h in (2.2, 3.6, 5.0): torus('a', 'steel', (0, 0, h), 1.91, .05, TAR, 2, 30, 5)
    caged(1.35, 1.35, .2, 5.0, (.707, .707), SAFE, False); pipe('a', 'steel', [(0, 0, 5.7), (0, 0, 6.2), (.8, 0, 6.2), (1.9, .3, 6.0), (2.1, .3, 0)], .10, GREYG, 7); pipe('a', 'steel', [(0, 0, .2), (0, 0, 1.0)], .18, TAR, 8); text('a', ('B', 'C')[k], .0, 1.96, 3.9, 1.0, (.06, .06, .055), 1)
def rail(k=0):
    """four metres of railing along the edge, with a plate at its foot"""
    def f():
        n = 3; P = [-2 + 4 * i / n for i in range(n + 1)]; lean = [(0, 0) for _ in P] if not k else [(0, 0), (.02, .25), (.1, .75), (.05, .3)]
        for x, (dx, dz) in zip(P, lean): pipe('a', 'steel', [(x, 0, 0), (x + dx, dz, 1.12 - dz * .4)], .038, SAFE, 6)
        for y in (.55, 1.1):
            for i in range(n):
                if k and (i, y) in ((1, 1.1), (2, .55)): continue
                a, b = lean[i], lean[i + 1]; q = y / 1.12; pipe('a', 'steel', [(P[i] + a[0] * q, a[1] * q, y - a[1] * .4 * q), (P[i + 1] + b[0] * q, b[1] * q, y - b[1] * .4 * q)], .032, SAFE, 6)
        beam('a', 'steel', (-2, 0, .10), (2, 0, .10), .03, .2, OXIDE)
        if k: pipe('a', 'plain', [(P[1], .25, 1.0), (-.2, .35, .62), (P[2] + .1, .75, .8)], .018, TAR, 4)
    return f
def firestair():
    """the way out if the house burns: from the deck to a door on each floor, with a landing in front of it. Wall at z = -1; 12 by 2. The doors are 1.1 m left of the middle"""
    G_ = (.14, .13, .12); y1, y2, yh = QS, 2 * QS, 1.5 * QS
    def flight(x0, h0, x1, h1, z, rails=()):
        n = max(3, round((h1 - h0) / .19))
        for i in range(n): q = (i + .5) / n; x = x0 + (x1 - x0) * q; h = h0 + (h1 - h0) * (i + 1) / n; box('a', 'steel', x - .15, z - .43, h - .045, x + .15, z + .43, h, tone(G_, .12))
        for s_ in (-.45, .45): beam('a', 'steel', (x0, z + s_, h0 + .02), (x1, z + s_, h1 - .06), .05, .2, SAFE)
        for s_ in rails: pipe('a', 'steel', [(x0, z + s_, h0 + 1.0), (x1, z + s_, h1 + 1.0)], .026, SAFE, 5); pipe('a', 'steel', [(x0, z + s_, h0 + .5), (x1, z + s_, h1 + .5)], .02, SAFE, 5); [pipe('a', 'steel', [(x0 + (x1 - x0) * q, z + s_, h0 + (h1 - h0) * q), (x0 + (x1 - x0) * q, z + s_, h0 + (h1 - h0) * q + 1.0)], .024, SAFE, 4) for q in (0, .33, .66, 1)]
    def landing(x0, x1, h): box('a', 'steel', x0, -1, h - .07, x1, 1, h, G_); beam('a', 'steel', (x0, .98, h - .08), (x1, .98, h - .08), .06, .18, SAFE); [beam('a', 'steel', (x, -1, h - .08), (x, .98, h - .08), .06, .18, SAFE) for x in (x0, x1)]
    for x, h in ((.28, y2), (-2.5, y2), (-5.78, yh)): box('a', 'steel', x - .18, .74, 0, x + .18, 1.0, .05, TAR); beam('a', 'steel', (x, .9, 0), (x, .9, h - .1), .13, .13, HULL, up=(1, 0, 0))
    beam('a', 'steel', (.28, .9, .2), (-2.5, .9, y1 - .2), .05, .05, HULL); beam('a', 'steel', (-2.5, .9, .2), (.28, .9, y1 - .2), .05, .05, HULL)
    flight(4.7, 0, .3, y1, -.5, (.45,)); landing(-2.55, .32, y1); flight(-2.55, y1, -4.65, yh, -.5); landing(-5.85, -4.62, yh); flight(-4.65, yh, -2.55, y2, .5, (.45,)); landing(-2.55, .32, y2)
    railing((-2.5, .97), (.3, .97), y1, SAFE); railing((.3, .05), (.3, .97), y1, SAFE); railing((-2.5, .97), (.3, .97), y2, SAFE); railing((.3, -.95), (.3, .97), y2, SAFE); railing((-5.82, -.95), (-5.82, .97), yh, SAFE); railing((-5.82, .97), (-4.65, .97), yh, SAFE); railing((-2.55, -.95), (-2.55, .0), y2, SAFE)
    for i, h in ((1, y1), (2, y2)):                      # a door to each, a lamp over it, and the number of the floor
        opening('z', -1.02, -1.1, h + .04, .96, 2.06, False, 0); box('a', 'steel', -1.52, -.96, h + .06, -.68, -.90, h + 2.04, (.05, .11, .10)); torus('a', 'steel', (-.84, -.86, h + 1.05), .09, .018, TAR, 1, 12, 5); bulkhead(-1.1, -1.0, h + 2.42, (0, 1)); text('a', str(i), -1.1, -.885, h + 1.55, .42, (.40, .38, .31), 1)
def flattext(s, x, z, size, col, turn=0.0, h=.012):
    """letters painted on the deck; turn 0 reads along x"""
    fo = os.path.join(ROOT, 'assets/fonts'); cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.font = bpy.data.fonts.load([os.path.join(fo, f) for f in sorted(os.listdir(fo)) if f.endswith('.ttf') and ('stencil' in f.lower() or 'blackops' in f.lower().replace('-', '') or 'saira' in f.lower())][0]); cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); t.location = (x, -z, h); t.rotation_euler = (0, 0, math.radians(turn)); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.transform(t.matrix_world); bpy.data.objects.remove(t)
    for p in me.polygons: v = [me.vertices[i].co for i in p.vertices]; BUF.setdefault(('a', 'plain'), []).append(([tuple(q) for q in v], col, [(q.x / 2, q.y / 2) for q in v]))
YEL, WHI = (.30, .205, .035), (.34, .325, .27)
def worn(a, b, w, col, gap=.10):
    """a painted line, as far as boots and weather have left it"""
    d = math.dist(a, b); n = max(1, round(d / .22)); px, pz = -(b[1] - a[1]) / d * w / 2, (b[0] - a[0]) / d * w / 2
    for i in range(n):
        if R.random() < gap: continue
        q, q2 = i / n, (i + 1.02) / n; c = tone(col, .22); k = R.uniform(.72, 1); P_ = lambda t, s_: (a[0] + (b[0] - a[0]) * t + px * s_, a[1] + (b[1] - a[1]) * t + pz * s_, .008); face('a', 'plain', [P_(q, -1), P_(q2, -1), P_(q2, k), P_(q, k)], c)
def lane():
    """where one is allowed to walk: two yellow lines. 4 by 2"""
    [worn((-2, s_ * .9), (2, s_ * .9), .11, YEL) for s_ in (-1, 1)]
def crossing():
    """where two of them meet: the four corners. 2 by 2"""
    [worn(a, b, .11, YEL) for sx in (-1, 1) for sz in (-1, 1) for a, b in (((sx * 1.0, sz * .9), (sx * .9, sz * .9)), ((sx * .9, sz * 1.0), (sx * .9, sz * .9)))]
def bay(no):
    """a place for a container of six metres, with its letter at the end. 7 by 2; the container stands on the first six"""
    def f():
        x0, x1, w = -3.72, 2.72, 1.40; [worn(a, b, .10, WHI, .16) for a, b in (((x0, -w), (x1, -w)), ((x0, w), (x1, w)), ((x0, -w), (x0, w)), ((x1, -w), (x1, w)))]; flattext(no, 3.2, 0, .95, tuple(v * .8 for v in WHI), 90)
    return f
def keepclear():
    """keep clear: yellow stripes in a frame. 4 by 2"""
    [worn(a, b, .10, YEL) for a, b in (((-1.9, -.9), (1.9, -.9)), ((-1.9, .9), (1.9, .9)), ((-1.9, -.9), (-1.9, .9)), ((1.9, -.9), (1.9, .9)))]; [worn((x, .85), (x + 1.3, -.85), .16, YEL, .14) for x in (-1.85, -1.1, -.35, .4)]
def stairhatch():
    """a hole in the deck with a stair in it, a wall round three sides of it, and a door that no longer shuts. 4 by 3"""
    for a, b in (((-2, -1.5), (2, -1.5)), ((-2, -1.5), (-2, 1.5)), ((2, -1.5), (2, 1.5))): beam('a', 'steel', (*a, .5), (*b, .5), .12, 1.0, HULL)
    face('a', 'plain', [(-1.95, -1.45, .02), (1.95, -1.45, .02), (1.95, 1.5, .02), (-1.95, 1.5, .02)], (.008, .008, .008))
    for i in range(7): q = i / 6; c = tuple(v * (1 - q * .9) for v in (.16, .15, .135)); box('a', 'steel', -1.9 + .55 * i, -1.3, .03, -1.9 + .55 * i + .42, 1.3, .05 + .001 * i, c)
    for s in (-1.45, 1.45): pipe('a', 'steel', [(-2, s, 1.95), (2, s, 1.95)], .03, SAFE, 5) if s < 0 else None
    for x in (-2, 0, 2): pipe('a', 'steel', [(x, -1.5, 1), (x, -1.5, 1.95)], .03, SAFE, 5)
    pipe('a', 'steel', [(2, -1.5, 1.95), (2, 1.5, 1.95)], .03, SAFE, 5); pipe('a', 'steel', [(2, 1.5, 1), (2, 1.5, 1.95)], .03, SAFE, 5); beam('a', 'steel', (-2.05, 1.55, .9), (-3.3, 2.3, .9), .06, 1.75, (.05, .11, .10))
def ventbox():
    """a cowl, and a mast that breathes. 2 by 2"""
    box('a', 'steel', -.9, -.9, 0, .9, .9, 1.3, GREYG); [beam('a', 'steel', (-.8, .93, .25 + .16 * i), (.8, .93, .25 + .16 * i), .05, .11, (.09, .09, .085)) for i in range(6)]; [beam('a', 'steel', (.93, -.8, .25 + .16 * i), (.93, .8, .25 + .16 * i), .05, .11, (.09, .09, .085)) for i in range(6)]
    pipe('a', 'steel', [(-.2, -.2, 1.3), (-.2, -.2, 2.3), (-.05, -.05, 2.8), (.35, .35, 3.0)], [.34, .34, .42, .62], CREAM, 16, cap=False); pipe('a', 'plain', [(.34, .34, 2.98), (.35, .35, 3.0)], .58, (.01, .01, .01), 16)
def winch():
    """an anchor winch, with a cable nobody will haul again. 5 by 4"""
    for s in (-1.5, 1.5): box('a', 'steel', s - .15, -1.1, 0, s + .15, 1.1, .5, HULL); pipe('a', 'steel', [(s - .1, 0, 1.15), (s + .1, 0, 1.15)], 1.1, (.05, .10, .085), 26)
    pipe('a', 'steel', [(-1.4, 0, 1.15), (1.4, 0, 1.15)], .78, (.15, .10, .075), 24); [torus('a', 'steel', (-1.3 + .1 * i, 0, 1.15), .80, .05, (.14, .085, .06), 0, 26, 5) for i in range(27)]
    box('a', 'steel', 1.7, -.9, 0, 2.4, .5, 1.2, (.05, .10, .085)); pipe('a', 'plain', [(.2, .75, 1.35), (.3, 1.6, .25), (.5, 2.0, .05)], .05, (.14, .085, .06), 6); pipe('a', 'steel', [(-1.9, .9, 0), (-1.9, .9, 1.3)], .03, TAR, 5); ball((-1.9, .9, 1.35), .07, (.3, .03, .02))
def sling(col=(.16, .20, .19)):
    """the container on the hook: what the crane was lifting when it happened. Origin = the eye it hangs from"""
    moved(lambda: (container('a', -3.05, -1.22, -5.6, 'x', col, 6.06), lid('a', -3.05, -1.22, 3.01, 1.22, -5.6 + 2.59, col), corners('a', -3.05, -1.22, 3.01, 1.22, -5.6, -3.0, tuple(v * .8 for v in col)), [pipe('a', 'plain', [(x, z, -3.0), (0, 0, 0)], .03, TAR, 4) for x in (-3, 3) for z in (-1.2, 1.2)], text('a', 'NORDSTERN', 0, 1.26, -4.3, .7, (.4, .38, .32), 1)), (0, 0, 0))
def chute():
    """a lifeboat that never left: on its cradle, door open. 4 by 9"""
    lifeboat(); [beam('a', 'steel', (-1.5, z, .15), (1.5, z, .15), .25, .3, HULL) for z in (-2, 2)]; [beam('a', 'steel', (s * 1.4, z, .2), (s * .95, z, 1.0), .2, .2, HULL) for s in (-1, 1) for z in (-2, 2)]
def valve3():
    """the hatch of leg three: a lid as wide as a cartwheel, a beam over it, chains over the beam, three padlocks. 4 by 4"""
    pipe('a', 'steel', [(0, 0, 0), (0, 0, .55)], 1.75, HULL, 36); torus('a', 'steel', (0, 0, .55), 1.72, .10, TAR, 2, 40, 6); pipe('a', 'steel', [(0, 0, .55), (0, 0, .72), (0, 0, .86)], [1.5, 1.45, .9], (.10, .105, .10), 36); [pipe('a', 'steel', [(1.55 * math.cos(a), 1.55 * math.sin(a), .5), (1.55 * math.cos(a), 1.55 * math.sin(a), .78)], .09, TAR, 6) for a in [6.283 * i / 14 for i in range(14)]]
    torus('a', 'steel', (0, 0, 1.15), .55, .05, (.34, .035, .02), 2, 26, 6); pipe('a', 'steel', [(0, 0, .8), (0, 0, 1.15)], .08, TAR, 8); [pipe('a', 'steel', [(-.55 * math.cos(a), -.55 * math.sin(a), 1.15), (.55 * math.cos(a), .55 * math.sin(a), 1.15)], .03, (.34, .035, .02), 5) for a in (.2, 1.25, 2.3)]
    beam('a', 'steel', (-2.0, .9, .95), (2.0, .9, .95), .26, .22, (.17, .065, .03)); beam('a', 'steel', (-2.0, -.9, .95), (2.0, -.9, .95), .26, .22, (.17, .065, .03))
    for z, n in ((.9, 0), (-.9, 1)):
        for s in (-1.3, 1.3):
            for i in range(11): a = math.pi * i / 10; torus('a', 'steel', (s, z + .32 * math.cos(a), .72 + .42 * math.sin(a)), .065, .02, (.13, .12, .11), i % 2 * 2, 8, 4)
    for x, z in ((-1.3, 1.25), (1.3, 1.25), (1.3, -.5)): box('a', 'plain', x - .09, z - .03, .66, x + .09, z + .05, .86, BRASS); pipe('a', 'steel', [(x - .05, z, .86), (x - .05, z, .95), (x + .05, z, .95), (x + .05, z, .86)], .015, (.3, .3, .3), 4)
    text('a', 'III', 0, 1.77, .28, .36, (.42, .40, .34), 1)
def nest_():
    """what hangs from the walls down there: sacks of skin with something in them that turns over. 3 by 2"""
    for i in range(15):
        x, z = R.uniform(-1.3, 1.3), R.uniform(-.7, .7); r = R.uniform(.16, .36); ball((x, z, r * .9), r, tone(R.choice(((.19, .17, .13), (.14, .15, .12), (.22, .17, .15))), .2), 34, 22, (1, 1, 1.25), 'glass'); [pipe('a', 'plain', [(x + r * .9 * math.cos(a), z + r * .9 * math.sin(a), r * .7), (x + r * 1.7 * math.cos(a), z + r * 1.7 * math.sin(a), .02)], [.02, .008], (.10, .10, .08), 4) for a in [R.uniform(0, 6.28) for _ in range(5)]]
def tagboard():
    """a board with forty-seven hooks by the lifeboat deck; on eleven of them a tag is still hanging. 3 wide"""
    box('a', 'paint', -1.3, -.06, .9, 1.3, .04, 2.3, (.05, .11, .10)); [beam('a', 'steel', (s, 0, 0), (s, 0, 2.4), .08, .08, TAR) for s in (-1.25, 1.25)]; text('a', 'ON BOARD', 0, .05, 2.14, .17, (.45, .43, .36), 1); left = set(R.sample(range(47), 11))
    for i in range(47):
        x, h = -1.08 + .24 * (i % 10), 1.92 - .20 * (i // 10); pipe('a', 'steel', [(x, .04, h), (x, .09, h)], .009, BRASS, 5)
        if i in left: pipe('a', 'plain', [(x, .085, h - .06), (x, .095, h - .06)], .055, BRASS, 12)
def bottles():
    """a hundred and forty-seven bottles, and no wine in any of them. 3 by 1"""
    for lv in range(3):
        beam('a', 'wood', (-1.5, 0, .06 + .52 * lv), (1.5, 0, .06 + .52 * lv), .5, .05, None)
        for i in range(17):
            for j in range(3):
                if lv == 2 and R.random() < .55: continue
                x, z, h = -1.38 + .172 * i, -.16 + .16 * j, .09 + .52 * lv; c = R.choice(((.02, .07, .03), (.02, .07, .03), (.09, .045, .015), (.16, .19, .17))); pipe('a', 'glass', [(x, z, h), (x, z, h + .20), (x, z, h + .27), (x, z, h + .34)], [.055, .055, .02, .02], c, 9)
    for s in (-1.5, 1.5): beam('a', 'wood', (s, 0, 0), (s, 0, 1.55), .5, .05, None, up=(0, 1, 0))
def clockwork():
    """a hand for the valve, made of another clock: brass wheels in a crate, a weight, a lever. 2 by 2"""
    [beam('a', 'wood', (x, z, 0), (x, z, 2.2), .1, .1, None) for x in (-.7, .7) for z in (-.4, .4)]; box('a', 'wood', -.8, -.5, 2.2, .8, .5, 2.28, None); box('a', 'wood', -.75, -.45, .5, .75, .45, .56, None)
    for x, h, r in ((-.3, 1.5, .42), (.28, 1.35, .28), (.05, 1.9, .2), (.45, 1.85, .14)): torus('a', 'plain', (x, .2, h), r, .03, BRASS, 1, 26, 5); [pipe('a', 'plain', [(x - r * math.cos(a), .2, h - r * math.sin(a)), (x + r * math.cos(a), .2, h + r * math.sin(a))], .014, BRASS, 4) for a in (.2, 1.0, 1.8, 2.6)]; [box('a', 'plain', x + (r + .03) * math.cos(a) - .018, .18, h + (r + .03) * math.sin(a) - .018, x + (r + .03) * math.cos(a) + .018, .22, h + (r + .03) * math.sin(a) + .018, BRASS) for a in [6.283 * i / int(40 * r + 8) for i in range(int(40 * r + 8))]]
    pipe('a', 'plain', [(-.3, .05, 1.5), (-.3, .05, .95)], .012, TAR, 4); pipe('a', 'steel', [(-.3, .05, .6), (-.3, .05, .95)], .12, TAR, 12); beam('a', 'steel', (.45, .2, 1.85), (1.5, .6, 1.95), .05, .05, BRASS); pipe('a', 'plain', [(0, .5, 1.95), (0, .53, 1.95)], .16, CREAM, 18)
def cage():
    """a refuge for those the tide has caught, half way: a box on four poles, a ladder, and a board with a proverb. 4 by 4"""
    for x in (-1, 1):
        for z in (-1, 1): beam('a', 'wood', (x * 1.5, z * 1.5, -.5), (x * .95, z * .95, 6.2), .22, .22, (.30, .25, .19))
    for h in (1.2, 2.6): w = 1.5 - .55 * (h + .5) / 6.7; [beam('a', 'wood', (-w, s * w, h), (w, s * w, h), .10, .14, (.3, .25, .19)) for s in (-1, 1)]; [beam('a', 'wood', (s * w, -w, h), (s * w, w, h), .10, .14, (.3, .25, .19)) for s in (-1, 1)]
    [beam('a', 'wood', (-1.35, -1.3 + .27 * i, 3.7), (1.35, -1.3 + .27 * i, 3.7), .26, .06, None) for i in range(11)]
    for h in (4.1, 4.45, 4.8): beam('a', 'wood', (-1.3, 1.3, h), (1.3, 1.3, h), .04, .2, (.45, .10, .05)); beam('a', 'wood', (1.3, -1.3, h), (1.3, 1.3, h), .04, .2, (.45, .43, .38)); beam('a', 'wood', (-1.3, -1.3, h), (1.3, -1.3, h), .04, .2, (.45, .43, .38)); beam('a', 'wood', (-1.3, -1.3, h), (-1.3, 1.3, h), .04, .2, (.45, .10, .05))
    for i in range(10): beam('a', 'wood', (-1.5 + .31 * i, -1.6, 6.7), (-1.5 + .31 * i, 1.6, 6.15), .31, .04, (.28, .09, .05))
    for s in (-.28, .28): beam('a', 'wood', (s, 2.3, -.2), (s, 1.35, 4.4), .07, .09, None)
    for i in range(13): q = (i + .7) / 14; beam('a', 'wood', (-.3, 2.3 - .95 * q, -.2 + 4.6 * q), (.3, 2.3 - .95 * q, -.2 + 4.6 * q), .05, .05, None)
    pipe('a', 'steel', [(0, 0, 6.5), (0, 0, 9.0)], .05, TAR, 6); box('a', 'paint', -.7, -.03, 8.2, .7, .03, 8.95, (.5, .12, .05)); [ball((x * 1.45, z * 1.45, R.uniform(.1, 1.6)), R.uniform(.06, .12), MUSSEL, 5, 3) for x in (-1, 1) for z in (-1, 1) for _ in range(40)]
def stage(k=0):
    """the landing at the foot of leg one: a grating on four posts three metres up, a stair down into the sand, tyres for boats, a bell. 7 by 4"""
    for x in (-3.3, 0, 3.3):
        for z in (-1.7, 1.7): pipe('a', 'steel', [(x, z, -.5), (x, z, 3.0)], .15, HULL, 9); [ball((x + .16 * math.cos(a), z + .16 * math.sin(a), R.uniform(.1, 2.2)), R.uniform(.05, .09), MUSSEL, 5, 3) for a in [R.uniform(0, 6.28) for _ in range(30)]]
    [beam('a', 'steel', (-3.4, z, 2.85), (3.4, z, 2.85), .16, .22, HULL) for z in (-1.7, 1.7)]
    for i in range(23): beam('a', 'steel', (-3.4 + .31 * i, -1.9, 3.0), (-3.4 + .31 * i, 1.9, 3.0), .06, .07, (.15, .14, .13)); beam('a', 'steel', (-3.28 + .31 * i, -1.9, 2.99), (-3.28 + .31 * i, 1.9, 2.99), .10, .03, (.05, .05, .047))
    railing((-3.4, 1.9), (1.4, 1.9), 3.03, SAFE); railing((3.4, -1.9), (3.4, 1.9), 3.03, SAFE)
    for i in range(10): q = (i + .5) / 10; box('a', 'steel', 1.6, 1.9 + 2.6 * q, 3.0 - 3.0 * q - .03, 3.2, 1.9 + 2.6 * q + .24, 3.0 - 3.0 * q + .03, (.15, .14, .13))
    for x in (1.55, 3.25): beam('a', 'steel', (x, 1.9, 2.95), (x, 4.6, -.1), .07, .2, SAFE); pipe('a', 'steel', [(x, 1.9, 4.0), (x, 4.5, 1.0)], .03, SAFE, 5)
    for x in (-2.6, -1.3, 0): torus('a', 'plain', (x, 2.05, 2.2), .42, .15, (.03, .03, .03), 1, 20, 8); pipe('a', 'plain', [(x, 2.05, 2.6), (x, 1.9, 3.0)], .02, TAR, 4)
    pipe('a', 'steel', [(-3.2, -1.5, 3), (-3.2, -1.5, 5.4), (-2.6, -1.5, 5.6)], .05, TAR, 6); pipe('a', 'plain', [(-2.6, -1.5, 5.55), (-2.6, -1.5, 5.4), (-2.6, -1.5, 5.2), (-2.6, -1.5, 5.1)], [.06, .15, .19, .27], BRASS, 16)
def slid(k):
    """everything that was in the room, where it has been since the night the floor moved. 4 by 2, against the wall behind it"""
    def chair_(x, z, h, r):
        C = R.choice(((.28, .17, .09), (.05, .11, .10), (.30, .06, .03))); moved(lambda: ([beam('a', 'wood', (a, b, 0), (a, b, .46 if b > 0 else .95), .04, .04, C) for a in (-.2, .2) for b in (-.2, .2)], box('a', 'wood', -.23, -.23, .44, .23, .23, .48, C), box('a', 'wood', -.22, -.24, .7, .22, -.2, .94, C)), r, (x, z, h))
    def table_(x, z, h, r, w=.8): moved(lambda: ([beam('a', 'wood', (a, b, 0), (a, b, .74), .06, .06, (.3, .2, .12)) for a in (-w, w) for b in (-.35, .35)], box('a', 'wood', -w - .1, -.45, .74, w + .1, .45, .79, (.34, .24, .14))), r, (x, z, h))
    def f():
        table_(-.8, -.1, .25, (62, 8, 10)); table_(1.1, -.2, .2, (-70, 0, -14)); [chair_(R.uniform(-1.7, 1.7), R.uniform(-.4, .6), R.uniform(.1, 1.0), tuple(R.uniform(-95, 95) for _ in range(3))) for _ in range(7 if k == 0 else 4)]
        if k == 1: [box('a', 'steel', x - .45, -.6, 0, x + .45, -.05, 1.75, (.10, .13, .12)) for x in (-1.3,)]; moved(lambda: box('a', 'steel', -.45, -.28, 0, .45, .28, 1.8, (.10, .13, .12)), (0, -62, 0), (-.2, .1, .35)); moved(lambda: box('a', 'plain', -.95, -.45, 0, .95, .45, .22, (.34, .31, .25)), (74, 0, 6), (.9, .5, .15))
        for i in range(34): x, z = R.uniform(-1.9, 1.9), R.uniform(-.2, 1.0); moved(lambda: box('a', 'plain', -.10, -.14, 0, .10, .14, R.choice((.01, .03, .05)), tone(R.choice(((.5, .47, .38), (.45, .40, .3), (.25, .07, .05), (.07, .12, .16))), .2)), (R.uniform(-20, 20), R.uniform(-20, 20), R.uniform(0, 180)), (x, z, .02))
        for i in range(9): x, z = R.uniform(-1.9, 1.9), R.uniform(.1, 1.1); pipe('a', 'glass', [(x, z, .06), (x + .2, z + .07, .06), (x + .3, z + .1, .06)], [.05, .05, .015], (.03, .08, .04), 8); pipe('a', 'plain', [(x + .3, z - .3, .0), (x + .3, z - .3, .10)], .045, CREAM, 9)
    return f
def mudpump():
    """one of three, as long as a car, and it has not turned since. 6 by 3"""
    box('a', 'steel', -2.8, -1.1, 0, 2.8, 1.1, .35, HULL); box('a', 'steel', -2.5, -.9, .35, .1, .9, 1.9, (.05, .10, .085)); pipe('a', 'steel', [(-1.3, -1.0, 1.5), (-1.3, 1.0, 1.5)], .95, (.05, .10, .085), 24); pipe('a', 'steel', [(-1.3, 1.0, 1.5), (-1.3, 1.16, 1.5)], .8, TAR, 24)
    for z in (-.6, 0, .6): pipe('a', 'steel', [(.1, z, .95), (1.5, z, .95)], .24, GREYG, 12); box('a', 'steel', 1.4, z - .28, .4, 2.3, z + .28, 1.6, (.30, .10, .03)); pipe('a', 'steel', [(1.85, z, 1.6), (1.85, z, 1.95)], .2, TAR, 10)
    pipe('a', 'steel', [(2.55, -1.0, .8), (2.55, 1.0, .8), (2.55, 1.3, .8)], .16, (.30, .10, .03), 9); pipe('a', 'steel', [(1.85, .6, 1.95), (1.85, .6, 2.9)], .12, GREYG, 9); pipe('a', 'steel', [(1.3, -.6, 1.9), (1.3, -.6, 2.4)], .3, (.34, .2, .035), 12); ball((1.3, -.6, 2.5), .33, (.34, .2, .035), 12, 8, (1, 1, 1), 'steel')
def pipewall(k=0):
    """four metres of wall with what runs along it"""
    def f():
        P = (((2.35, .13, HULL), (2.02, .09, (.05, .10, .085)), (1.75, .06, SAFE)), ((2.3, .20, GREYG), (1.85, .07, (.34, .05, .03)), (.5, .12, HULL)))[k]
        for h, r, c in P: pipe('a', 'steel', [(-2, .28, h), (2, .28, h)], r, c, 10); [torus('a', 'steel', (x, .28, h), r + .02, .03, TAR, 0, 12, 4) for x in (-1.0, 1.1)]
        for x in (-1.5, 1.5): beam('a', 'steel', (x, .1, P[-1][0] - .2), (x, .1, 2.6), .08, .1, TAR, up=(0, 1, 0)); [beam('a', 'steel', (x, 0, h - r - .05), (x, .5, h - r - .05), .07, .06, TAR) for h, r, c in P]
        if k == 0: pipe('a', 'steel', [(.4, .28, 2.35), (.4, .28, 1.3)], .07, HULL, 8); torus('a', 'steel', (.4, .42, 1.3), .2, .028, (.34, .035, .02), 1, 18, 5)
        else: pipe('a', 'plain', [(-.6, .5, 1.35), (-.6, .56, 1.35)], .16, CREAM, 16); pipe('a', 'steel', [(-.6, .28, 1.85), (-.6, .28, 1.35), (-.6, .5, 1.35)], .05, TAR, 7)
    return f
# ---------------------------------------------------------------- the pictures
def crew_things():
    """everything on the deck that is mine; the crane and the helicopter come from Tristan's kits (tools/rig_build.py puts them in)"""
    moved(derrick_low, (0, 0, 0), (2, -6, DECK)); moved(derrick_top, (0, 0, 0), (2, -6, DECK)); moved(quarters, (0, 0, 0), (-27, 9, DECK)); moved(boom, (0, 0, 0), (30, -22, DECK)); moved(valvehouse, (0, 0, 0), (26, -22, DECK)); moved(piperack, (0, 0, 0), (16, -12, DECK)); moved(piperack, (0, 0, 0), (16, -19, DECK))
    for i, x in enumerate((-15, -10, -5)): moved(lambda: mudtank(i % 2), (0, 0, 0), (x, -23, DECK))
    moved(winch, (0, 0, 0), (-29, -22, DECK)); moved(winch, (0, 0, 0), (31, 24.5, DECK)); moved(stairhatch, (0, 0, 0), (-12, -11, DECK)); moved(stairhatch, (0, 0, 0), (7, 21, DECK)); moved(chute, (0, 0, 90), (-27, -12, DECK))
    for x, z, y, c in ((-15, 2, 0, CRED_), (-15, 4.8, 0, (.05, .09, .12)), (-14, 3.2, 2.6, (.27, .16, .035)), (-7, 9, 0, (.10, .14, .12))): container('a', x, z, DECK + y, 'x', c, 6.06); lid('a', x, z, x + 6.06, z + 2.44, DECK + y + 2.59, c)
    for x, z in ((-4, -17), (9, 3), (30, -3), (-17, 17)): moved(ventbox, (0, 0, 0), (x, z, DECK))
    for x in range(-34, 36, 4):
        if not (-24 < x < 4): moved(rail(0), (0, 0, 0), (x, HZ - .2, DECK))
        moved(rail(0), (0, 0, 0), (x, -HZ + .2, DECK))
    for z in range(-26, 28, 4): moved(rail(1 if z in (-6, 14) else 0), (0, 0, 90), (HX - .2, z, DECK)); moved(rail(0), (0, 0, 90), (-HX + .2, z, DECK))
    moved(helideck, (0, 0, 0), (HELI[0], HELI[1], DECK + .15))
CRED_ = (.24, .055, .035)
def whole(top):
    def f():
        def all_():
            for n in LEGS: leg(n, -7.0, BOT, True, bool(top))
            braces(); box_()
            if top: crew_things(); box('a', 'steel', -HX, -HZ, DECK - .2, HX, HZ, DECK, PLATE)
            else: moved(lambda: helideck(True), (0, 0, 0), (HELI[0], HELI[1], DECK + .15))
        moved(all_, (-LEAN, -LEAN, 0) if top else (0, 0, 0))
        if top: T = Matrix.Rotation(math.radians(LEAN), 4, 'Y') @ Matrix.Rotation(math.radians(-LEAN), 4, 'X') @ Vector((46, -16, DECK + 24.95)); moved(sling, (0, 0, 4), (T.x, -T.y, T.z - 24.95 + 1.0 - 1.955))      # it hangs plumb from the hook (tools/rig_build.py, HOOK)
    return f
def foot_of(n):
    def f(): moved(lambda: moved(lambda: (leg(n, -7.0, BOT), n == 1 and caged(-27, 23.55, 4.2, 13, (0, 1))), (-LEAN, -LEAN, 0)), (0, 0, 0), (-LEGS[n][0], -LEGS[n][1], 0))      # leaning with the rig, its own middle at the origin
    return f
BIG = [[-90, -90, 90, 90, 0, 90]]
piece('np_full', whole(1), glow=LAMPS, clips=[[-90, -90, 90, 90, 8.0, 99]], s=.75, samples=20); piece('np_body', whole(0), clips=[[-90, -90, 90, 90, -1.0, DECK - .15]], s=1, samples=18)
for n in LEGS: piece('np_leg_%d' % n, foot_of(n), clips=[[-8, -8, 8, 8, 0, 8.02]], s=2, samples=18)
piece('np_derrick_low', derrick_low, clips=DRY, s=1.5); piece('np_derrick', derrick_top, glow=LAMPS, clips=DRY, s=1.25); piece('np_quarters', quarters, glow=LAMPS, clips=DRY, s=1.5, samples=22); piece('np_boom', boom, clips=DRY, s=1.25); piece('np_valve', valvehouse, glow=LAMPS, clips=DRY, s=2.5, samples=24)
piece('np_pipes', piperack, XY, clips=DRY); piece('np_silo_a', lambda: mudtank(0), clips=DRY); piece('np_silo_b', lambda: mudtank(1), clips=DRY); piece('np_rail', rail(0), XY, clips=DRY); piece('np_rail_b', rail(1), XY, clips=DRY); piece('np_hatch', stairhatch, XY, clips=DRY); piece('np_vent', ventbox, clips=DRY); piece('np_winch', winch, XY, clips=DRY)
piece('np_heli', lambda: helideck(False), clips=[[-14, -14, 14, 14, -.05, .3]], s=1.5); piece('np_boat', chute, XY, clips=DRY); piece('np_sling', sling, clips=ALLH, s=1.5); piece('np_third', valve3, clips=DRY, s=3, samples=24); piece('np_eggs_a', nest_, clips=DRY, s=2.5); piece('np_eggs_b', nest_, clips=DRY, s=2.5); piece('np_tags', tagboard, XY, clips=DRY, s=3); piece('np_bottles', bottles, XY, clips=DRY, s=3); piece('np_clock', clockwork, clips=DRY, s=3, samples=24); piece('np_cage', cage, clips=DRY, s=2); piece('np_stage', stage, clips=DRY, s=2)
piece('np_slid_a', slid(0), XY, clips=DRY, s=2.5); piece('np_slid_b', slid(1), XY, clips=DRY, s=2.5); piece('np_pump', mudpump, XY, clips=DRY); piece('np_run_a', pipewall(0), XY, clips=DRY); piece('np_run_b', pipewall(1), XY, clips=DRY)
piece('np_fire', firestair, glow=LAMPS, clips=DRY, s=2, samples=22); piece('np_lane', lane, XY, clips=DRY, s=2); piece('np_cross', crossing, clips=DRY, s=2); piece('np_keep', keepclear, XY, clips=DRY, s=2)
for n in 'abcdef': piece('np_bay_' + n, bay(n.upper()), clips=DRY, s=2)
