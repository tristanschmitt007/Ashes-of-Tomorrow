"""Market stalls of the towns as .blend files for tools/art_kit.py: wood, rope and striped canvas. As in Halden (tools/art_halden_market.py) a stall is two
pieces with a tile to stand on between them: mk_back_<colour> (shelf and canvas, behind) and mk_<goods> (the counter with the goods, in front).
Run: python -I tools/art_market.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. Every piece is 3 by 1 and comes in both directions (_x: the counter runs along x
and faces +y on the map, _y: it runs along y and faces +x)."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_halden_market.py'); _s = open(_p).read(); exec(compile(_s[:_s.index("for no, title, goods, drop in")].replace('__file__', '_p'), _p, 'exec'))
WD, WL, ROPE, BREAD, LEAF = (.62, .52, .42), (.78, .68, .55), (.34, .27, .16), (.30, .16, .06), (.10, .16, .045)
def planks_(x0, x1, z, h0, h1, col=WL, k=.14):
    x = x0
    while x < x1 - .02: w = min(x1 - x, k * R.uniform(.9, 1.15)); beam('a', 'wood', (x + w / 2, z, h0), (x + w / 2, z, h1 - R.uniform(0, .015)), w - .008, .022, tone(col, .14), up=(0, 1, 0)); x += w
def back_(c1, c2, stock):
    """two posts, the striped canvas, two boards with the stock. Its front is the tile of the seller."""
    def b():
        H = lambda z: 2.64 - .085 * (z + .46) - .05 * math.sin((z + .46) / 2.06 * math.pi)
        for x in (-1.36, 1.36): beam('a', 'wood', (x, -.36, 0), (x, -.36, H(-.36)), .085, .085, WD); beam('a', 'wood', (x, -.42, 2.54), (x, 1.56, 2.39), .05, .05, WD)
        for z, h in ((-.36, 2.60), (1.55, 2.43)): beam('a', 'wood', (-1.42, z, h), (1.42, z, h), .06, .06, WD)
        n = 10
        for i in range(n):
            x0, x1 = -1.5 + 3.0 * i / n, -1.5 + 3.0 * (i + 1) / n; c = tone(c1 if i % 2 else c2, .05); Z = [-.46 + 2.06 * k / 6 for k in range(7)]
            P = [(x, z, H(z) + .05 - .018 * math.sin((x + 1.5) * 4.2) ** 2) for z in Z for x in (x0, x1)]
            for k in range(0, 12, 2): face('a', 'plain', [P[k], P[k + 1], P[k + 3], P[k + 2]], c)
            e = .15 + .035 * math.sin(i * 2.4); m = (x0 + x1) / 2; f = P[12][2]; face('a', 'plain', [P[12], P[13], (x1, 1.615, f - e * .75), (m, 1.618, f - e), (x0, 1.615, f - e * .75)], tone(c, .04))
        for h in (.45, .87): beam('a', 'wood', (-1.34, -.18, h), (1.34, -.18, h), .32, .03, WD)
        for x in (-1.33, 0, 1.33): beam('a', 'wood', (x, -.31, 0), (x, -.31, .90), .05, .04, WD)
        stock()
    return b
def st_boxes():
    for h in (.47, .89):
        x = -1.22
        while x < 1.15:
            w = R.uniform(.11, .2); k = R.random()
            if k < .45: box('a', 'plain', x, -.30, h, x + w * 1.5, -.08, h + R.uniform(.10, .26), tone(R.choice(((.22, .17, .10), (.19, .15, .10), (.25, .22, .16))), .15))
            elif k < .75: pipe('a', 'glass', [(x + w / 2, -.18, h), (x + w / 2, -.18, h + .17), (x + w / 2, -.18, h + .19), (x + w / 2, -.18, h + .22)], [w * .42, w * .42, w * .3, w * .3], tone(R.choice(((.20, .13, .04), (.07, .12, .05), (.16, .05, .03))), .2), 10)
            else: pipe('a', 'steel', [(x + w / 2, -.18, h), (x + w / 2, -.18, h + R.uniform(.12, .2))], w * .42, tone(R.choice((OXIDE, TEAL, GREY, OCHRE)), .15), 11)
            x += w * 1.6 + .03
def st_casks():
    for i in range(4): x = -1.05 + .69 * i; r = R.uniform(.17, .21); pipe('a', 'wood', [(x, -.14, .0), (x, -.14, .16), (x, -.14, .30), (x, -.14, .41)], [r * .86, r, r, r * .88], WD, 14); [torus('a', 'steel', (x, -.14, q), r * .98, .010, GREY, 2, 14, 4) for q in (.09, .33)]
    for i in range(7): x = -1.18 + .38 * i; w = .13; pipe('a', 'plain', [(x, -.18, .47), (x, -.18, .52), (x, -.18, .62), (x, -.18, .66)], [w * .8, w, w * .8, w * .25], tone((.26, .22, .15), .15), 9)
    st2 = lambda x: R.choice((lambda: crate(x, -.18, .87, .17, .12, .12), lambda: pipe('a', 'plain', [(x, -.18, .89), (x, -.18, .97), (x, -.18, 1.10), (x, -.18, 1.16)], [.12, .15, .13, .05], tone((.25, .22, .16), .15), 9)))()
    for i in range(6): st2(-1.1 + .44 * i)
def front_(goods, skirt=None, sign=None):
    """the half in front: the counter (its board reaches back to where the seller's hands lie), two posts that carry the edge of the canvas"""
    def b():
        for x in (-1.36, 1.36): beam('a', 'wood', (x, -.44, 0), (x, -.44, 2.42), .07, .07, WD); beam('a', 'wood', (x - .0, -.44, 2.05), (x - math.copysign(.30, x), -.44, 2.38), .045, .045, WD)
        if sign: box('a', 'wood', -.52, -.40, 2.50, .52, -.37, 2.80, WD); label(sign, 0, -.365, 2.65, .20 if len(sign) < 6 else .155, (.50, .46, .34)); [pipe('a', 'plain', [(x, -.40, 2.40), (x, -.40, 2.54)], .010, ROPE, 4) for x in (-.42, .42)]
        planks_(-1.36, 1.36, .36, .05, .92); [beam('a', 'wood', (-1.34, .34, h), (1.34, .34, h), .06, .03, WD) for h in (.18, .80)]; [beam('a', 'wood', (x, -.44 + .105 + .11 * k, .04), (x, -.44 + .105 + .11 * k, .92), .10, .022, tone(WL, .12), up=(1, 0, 0)) for x in (-1.335, 1.335) for k in range(7)]
        [beam('a', 'wood', (-1.40, -.48 + .20 * k, .94), (1.40, -.48 + .20 * k, .94), .194, .04, tone(WL, .08)) for k in range(5)]
        if skirt:                                           # a cloth over the front edge, held by the goods
            n = 24
            for i in range(n):
                x0, x1 = -1.30 + 2.6 * i / n, -1.30 + 2.6 * (i + 1) / n; w = lambda x, h: .425 + .022 * math.sin(x * 13) * (.96 - h) / .5; e = lambda x: .50 + .05 * math.sin(x * 3.1)
                for k in range(4): h0, h1 = [(.965 + (e(x0) - .965) * q / 4, .965 + (e(x1) - .965) * q / 4) for q in (k, k + 1)]; face('a', 'plain', [(x0, w(x0, h0[0]), h0[0]), (x1, w(x1, h0[1]), h0[1]), (x1, w(x1, h1[1]), h1[1]), (x0, w(x0, h1[0]), h1[0])], tone(skirt, .012))
                face('a', 'plain', [(x0, .05, .966), (x1, .05, .966), (x1, .425, .966), (x0, .425, .966)], tone(skirt, .012))
        goods()
    return b
Z0 = lambda: R.uniform(.06, .36)
def heap(x, z, n, r, col, w=.23, d=.14, h=1.02, top=.15):
    for _ in range(n): a, b = x + R.uniform(-w, w), z + R.uniform(-d, d); e = 1 - max(abs(a - x) / w, abs(b - z) / d); ball(a, b, h + top * e * R.uniform(.3, 1), r * R.uniform(.85, 1.15), tone(col, .14), .92, 9)
def g_veg():
    for x, c, r in ((-1.0, (.30, .10, .02), .042), (-.38, (.11, .17, .05), .085), (.28, (.33, .27, .18), .05), (.92, (.17, .035, .06), .055)):
        crate(x, .22, .96, .28, .17, .16); heap(x, .22, 34 if r < .05 else 20 if r < .06 else 9, r, c, .22, .12, 1.03, .13)
    for i in range(9): a = -1.2 + .05 * i; pipe('a', 'plain', [(a, .30, 1.13), (a + R.uniform(-.05, .05), .34, 1.22)], [.008, .018], LEAF, 5)
    pipe('a', 'steel', [(1.28, .22, .96), (1.28, .22, 1.32)], .014, GREY, 6)
def g_fish():
    for i in range(4):
        x = -.98 + .62 * i; box('a', 'wood', x - .28, .05, .96, x + .28, .40, 1.01, WD); [beam('a', 'wood', (x - .28, z, 1.02), (x + .28, z, 1.02), .05, .018, WL, up=(0, 1, 0)) for z in (.05, .40)]; face('a', 'plain', [(x - .26, .07, 1.014), (x + .26, .07, 1.014), (x + .26, .38, 1.014), (x - .26, .38, 1.014)], (.42, .46, .47))
        for k in range(6): a = x - .22 + .088 * k; c = tone(((.27, .30, .31), (.33, .24, .18), (.16, .20, .22), (.36, .34, .28))[i], .12); pipe('a', 'plain', [(a, .09, 1.035), (a + .004, .16, 1.045), (a, .27, 1.045), (a - .006, .335, 1.035), (a - .006, .36, 1.035), (a - .01, .395, 1.035)], [.012, .032, .030, .010, .016, .026], c, 8); ball(a + .010, .115, 1.062, .006, TAR)
    pipe('a', 'steel', [(1.28, .18, .96), (1.28, .18, 1.02), (1.28, .18, 1.40)], [.06, .02, .02], GREY, 8); pipe('a', 'steel', [(1.28, .24, 1.36), (1.28, .26, 1.36)], .095, (.40, .40, .36), 16); beam('a', 'plain', (1.28, .265, 1.36), (1.31, .265, 1.42), .008, .004, TAR, up=(0, 1, 0))
def g_eel():
    for i in range(2): x = -.95 + .62 * i; pipe('a', 'wood', [(x, .21, .96), (x, .21, 1.10), (x, .21, 1.20)], [.19, .215, .21], WD, 16); torus('a', 'steel', (x, .21, 1.05), .212, .008, GREY, 2, 16, 4); pipe('a', 'glass', [(x, .21, 1.16), (x, .21, 1.165)], .195, (.02, .035, .03), 16); [pipe('a', 'plain', [(x + .13 * math.cos(q * .9 + k), .21 + .13 * math.sin(q * .9 + k), 1.175 + .012 * (q % 2)) for q in range(5)], [.008, .022, .024, .018, .006], (.035, .045, .03), 7) for k in range(4)]
    for k in range(9): z = .07 + .037 * k; pipe('a', 'plain', [(.05, z, .985), (.25, z + R.uniform(-.01, .01), .995), (.60, z, .99), (.88, z + .01, .98)], [.014, .024, .020, .006], tone((.14, .075, .025), .2), 7)
    pipe('a', 'steel', [(-.2, -.43, 2.10), (1.30, -.43, 2.10)], .010, GREY, 5)
    for k in range(9): x = .08 + .135 * k; pipe('a', 'plain', [(x, -.43, 2.10), (x, -.43, 2.0), (x + .01, -.43, 1.78), (x, -.43, 1.60)], [.006, .022, .020, .007], tone((.16, .085, .03), .2), 7)
    box('a', 'wood', 1.0, .10, .96, 1.30, .36, .985, WL); beam('a', 'steel', (1.02, .2, .995), (1.18, .2, .995), .035, .004, (.45, .46, .46)); beam('a', 'wood', (1.18, .2, 1.0), (1.28, .2, 1.0), .03, .025, (.3, .2, .12))
def g_cloth():
    P = ((.26, .055, .035), (.055, .085, .14), (.33, .24, .06), (.10, .15, .09), (.34, .31, .25), (.17, .075, .12))
    for j, x in enumerate((-1.08, -.66, -.24)): [box('a', 'plain', x - .18, .06, .965 + .052 * k, x + .18, .39, 1.013 + .052 * k, tone(P[(k * 2 + j) % 6], .1)) for k in range((6, 4, 5)[j])]
    for k in range(4): z = .09 + .095 * k; pipe('a', 'plain', [(.12 + .02 * k, z, 1.01 + .07 * (k == 2)), (.80, z, 1.01 + .07 * (k == 2))], .045, tone(P[(k + 1) % 6], .1), 10)
    box('a', 'wood', .92, .08, .96, 1.28, .36, 1.05, WD); [pipe('a', 'plain', [(.97 + .065 * i, .14 + .08 * j, 1.05), (.97 + .065 * i, .14 + .08 * j, 1.09)], .026, tone(P[(i + j) % 6], .1), 8) for i in range(5) for j in range(3)]
    pipe('a', 'plain', [(-1.34, -.44, 2.18), (0, -.44, 2.13), (1.34, -.44, 2.18)], .008, ROPE, 4)
    for i, x in enumerate((-1.10, -.82, .80, 1.10)): w, l = .11, (.34, .28, .40, .30)[i]; c = tone(P[i], .1); [face('a', 'plain', [(x + w * (s - 1), -.43 + .012 * (s % 2), 2.15), (x + w * s, -.43 + .012 * ((s + 1) % 2), 2.15), (x + w * s, -.43 + .03 * ((s + 1) % 2), 2.15 - l), (x + w * (s - 1), -.43 + .03 * (s % 2), 2.15 - l)], tone(c, .06)) for s in (0, 1)]
def g_junk():
    for i in range(30):
        x, z, r = -1.22 + .083 * i, Z0(), R.uniform(.055, .095); k = i % 6; c = tone(R.choice((OXIDE, TEAL, GREY, OCHRE, NAVY)), .2)
        if k == 0: box('a', 'paint', x - r * 1.5, z - r, .96, x + r * 1.5, z + r, .96 + r * 2, c); pipe('a', 'plain', [(x - r * .6, z + r, .96 + r), (x - r * .6, z + r + .008, .96 + r)], r * .55, TAR, 10)
        elif k == 1: torus('a', 'steel', (x, z, .975), r, .014, GREY, 2, 12, 5)
        elif k == 2: pipe('a', 'steel', [(x, z, .96), (x, z, .96 + r * 2.2)], r * .7, c, 11); pipe('a', 'steel', [(x, z, .96 + r * 2.2), (x, z, .96 + r * 2.8)], r * .25, GREY, 6)
        elif k == 3: pipe('a', 'glass', [(x, z, .96), (x, z, 1.08), (x, z, 1.12), (x, z, 1.18)], [.035, .035, .014, .014], R.choice(((.05, .12, .06), (.16, .09, .02))), 9)
        elif k == 4: beam('a', 'steel', (x - .11, z, .975), (x + .11, z + R.uniform(-.06, .06), .975), .025, .012, GREY); pipe('a', 'steel', [(x + .11, z, .97), (x + .11, z, .985)], .028, GREY, 8)
        else: [pipe('a', 'steel', [(x, z, .965 + .018 * q), (x, z, .975 + .018 * q)], [.085 - .01 * q] * 2, tone((.30, .29, .26), .1), 14) for q in range(3)]
    lantern('a', -1.345, -.41, 1.92, (0, 1))
def g_rope():
    for i, x in enumerate((-1.05, -.55, -.05)):
        for k in range(4 - i % 2): [torus('a', 'plain', (x, .22, .975 + .036 * k), .17 - .034 * q, .018, tone(ROPE if i < 2 else (.09, .10, .09), .12), 2, 18, 5) for q in range(4)]
    for i in range(3): x = .42 + .24 * i; pipe('a', 'steel', [(x, .24, .96), (x, .24, 1.14), (x, .24, 1.15)], [.095, .10, .085], tone(R.choice((OXIDE, GREY, TEAL)), .1), 13); pipe('a', 'glass', [(x, .24, 1.148), (x, .24, 1.152)], .084, TAR, 13); i or pipe('a', 'wood', [(x, .22, 1.10), (x + .05, .14, 1.36)], .012, WD, 6)
    for k in range(7): torus('a', 'steel', (1.02 + .035 * k, .30 - .025 * (k % 2), .98), .026, .007, GREY, k % 3, 9, 4)
    box('a', 'plain', 1.05, .07, .96, 1.28, .22, 1.06, (.19, .15, .10))
    for i in range(5): x = -1.15 + .18 * i; [torus('a', 'plain', (x, -.43, 1.98 - .008 * q), .10 - .012 * q, .012, tone(ROPE, .1), 1, 14, 5) for q in range(3)]; pipe('a', 'steel', [(x, -.43, 2.12), (x, -.43, 2.07)], .006, GREY, 4)
    pipe('a', 'steel', [(-1.34, -.43, 2.12), (-.3, -.43, 2.12)], .010, GREY, 5)
def g_brolly():
    P = ((.24, .05, .035), (.05, .08, .13), (.30, .22, .06), (.06, .06, .065), (.10, .16, .11), (.30, .28, .23))
    for i in range(9):
        z = .08 + .035 * i; c = tone(P[i % 6], .1); x = -1.2 + .05 * (i % 3); pipe('a', 'plain', [(x, z, .985 + .03 * (i % 2)), (x + .12, z, .99 + .03 * (i % 2)), (x + .52, z, .99 + .03 * (i % 2)), (x + .66, z, .985 + .03 * (i % 2))], [.008, .018, .030, .012], c, 8); pipe('a', 'wood', [(x + .66, z, .985 + .03 * (i % 2)), (x + .80, z, .985 + .03 * (i % 2)), (x + .84, z + .03, .985 + .03 * (i % 2))], .010, (.3, .16, .08), 6)
    pipe('a', 'steel', [(.25, .22, .96), (.25, .22, 1.34)], .13, TEAL, 16, cap=False); [pipe('a', 'plain', [(.25 + .07 * math.cos(k * 1.05), .22 + .07 * math.sin(k * 1.05), 1.0), (.25 + .09 * math.cos(k * 1.05), .22 + .09 * math.sin(k * 1.05), 1.42), (.25 + .10 * math.cos(k * 1.05), .22 + .10 * math.sin(k * 1.05), 1.62)], [.012, .028, .010], tone(P[k], .1), 7) for k in range(6)]
    c0 = (.92, .20, 1.30)                                     # one stands open on the board
    for k in range(8):
        a0, a1 = k * math.pi / 4, (k + 1) * math.pi / 4; f = lambda a, r: (c0[0] + r * math.cos(a), c0[1] + r * .72 * math.sin(a), c0[2] + .12 - .9 * r * r); [face('a', 'plain', [f(a0, r0), f(a1, r0), f(a1, r1), f(a0, r1)], tone(P[0] if k % 2 else P[5], .05)) for r0, r1 in ((.01, .18), (.18, .36))]
    pipe('a', 'wood', [(c0[0], c0[1], .96), (c0[0], c0[1], 1.44)], .009, (.3, .16, .08), 6)
def g_sausage():
    box('a', 'steel', -1.28, .05, .96, -.52, .40, 1.10, (.07, .065, .06)); [pipe('a', 'steel', [(-1.26 + .05 * i, .06, 1.115), (-1.26 + .05 * i, .39, 1.115)], .006, GREY, 5) for i in range(15)]; [pipe('a', 'glow', [(x, z, 1.098), (x, z, 1.100)], R.uniform(.03, .05), (1.0, .28, .05), 8) for x, z in ((-1.1, .15), (-.95, .3), (-.75, .18), (-.62, .3))]
    for i in range(10): x = -1.22 + .068 * i; pipe('a', 'plain', [(x, .12, 1.135), (x, .14, 1.140), (x, .30, 1.140), (x, .33, 1.135)], [.008, .022, .022, .008], tone((.20, .065, .03), .25), 7)
    for i in range(8): x, z = -.34 + .15 * (i % 4), .13 + .15 * (i // 4); pipe('a', 'plain', [(x - .06, z, .99), (x - .03, z, 1.0), (x + .03, z, 1.0), (x + .06, z, .99)], [.02, .045, .045, .02], tone(BREAD, .15), 9)
    for i in range(3): x = .40 + .15 * i; pipe('a', 'glass', [(x, .16, .96), (x, .16, 1.10), (x, .16, 1.13), (x, .16, 1.16)], [.05, .05, .03, .03], ((.28, .17, .02), (.22, .03, .02), (.10, .13, .04))[i], 10)
    box('a', 'wood', .84, .08, .96, 1.28, .38, .985, WL); [pipe('a', 'plain', [(.90 + .09 * i, .23, 1.0), (.90 + .09 * i, .23, 1.02)], .06, tone((.20, .05, .035), .15), 12) for i in range(4)]
    pipe('a', 'steel', [(-.3, -.43, 2.12), (1.34, -.43, 2.12)], .010, GREY, 5)
    for i in range(8):
        x = -.2 + .20 * i; c = tone((.17, .05, .03), .2)
        for q in range(3): pipe('a', 'plain', [(x, -.43, 2.10 - .15 * q), (x, -.43, 2.07 - .15 * q), (x + .006, -.43, 1.99 - .15 * q), (x, -.43, 1.955 - .15 * q)], [.006, .022, .022, .006], c, 7)
def g_tins():
    for x, n in ((-.95, 5), (-.15, 4), (.60, 3)):
        for k in range(n):
            for i in range(n - k): a = x - .055 * (n - 1) + .11 * (i + k * .5); [pipe('a', 'steel', [(a, z, .962 + .118 * k), (a, z, 1.075 + .118 * k)], .050, tone((.34, .33, .30), .12), 11) for z in (.18, .30)[:2 if k < 2 else 1]]
    for i in range(3): x = .98 + .14 * i; pipe('a', 'steel', [(x, .22, .96), (x, .22, 1.05)], .060, tone((.30, .27, .20), .1), 11); beam('a', 'steel', (x - .05, .22, 1.055), (x + .05, .22, 1.10), .09, .004, GREY)
    box('a', 'plain', -.6, .405, 1.0, -.25, .415, 1.18, (.42, .38, .28)); label('ALL THE SAME', -.425, .42, 1.09, .045, (.08, .03, .02))
def stand(x, z, h, col):
    """a hurricane lamp that burns: the tank, the glass, the hood, the handle"""
    pipe('a', 'steel', [(x, z, h), (x, z, h + .05), (x, z, h + .07)], [.085, .085, .05], col, 14); pipe('a', 'glow', [(x, z, h + .08), (x, z, h + .13), (x, z, h + .20)], [.035, .055, .035], (1.0, .62, .28), 12); pipe('a', 'steel', [(x, z, h + .21), (x, z, h + .24), (x, z, h + .28)], [.065, .05, .02], col, 12)
    for s in (-1, 1): pipe('a', 'steel', [(x + s * .08, z, h + .05), (x + s * .085, z, h + .17), (x + s * .05, z, h + .25)], .008, col, 5)
    pipe('a', 'steel', [(x + .075 * math.cos(k * math.pi / 8), z, h + .25 + .12 * math.sin(k * math.pi / 8)) for k in range(9)], .005, GREY, 4)
def g_lamps():
    for i, x in enumerate((-1.15, -.80, -.42)): stand(x, .22, .96, (OXIDE, TEAL, GREY)[i])
    for i in range(6): x = -.05 + .15 * i; pipe('a', 'glass', [(x, .30, .96), (x, .30, 1.02), (x, .30, 1.10), (x, .30, 1.24)], [.035, .055, .03, .022], (.55, .60, .60), 10); pipe('a', 'plain', [(x, .12, .962), (x, .12, .99)], .04, (.44, .40, .30), 10)
    for i in range(12): x, z = .92 + .055 * (i % 6), .10 + .10 * (i // 6); h = R.uniform(.06, .2); pipe('a', 'plain', [(x, z, .96), (x, z, .96 + h)], .018, (.50, .46, .36), 8); pipe('a', 'plain', [(x, z, .96 + h), (x, z, .98 + h)], .003, TAR, 4)
    pipe('a', 'steel', [(1.15, .32, .96), (1.15, .32, 1.16), (1.15, .32, 1.20), (1.15, .32, 1.24)], [.09, .09, .03, .03], OXIDE, 12)
    lantern('a', -1.345, -.41, 1.92, (0, 1)); lantern('a', 1.345, -.41, 1.92, (0, 1))
def g_herbs():
    for i in range(15): x, z = -1.24 + .13 * (i % 8) + .05 * (i // 8), .12 + .17 * (i // 8); h = R.uniform(.09, .18); pipe('a', 'glass', [(x, z, .96), (x, z, .96 + h), (x, z, .98 + h), (x, z, 1.02 + h)], [.040, .040, .018, .018], tone(R.choice(((.18, .09, .02), (.05, .12, .07), (.30, .30, .24), (.05, .07, .15))), .2), 9)
    for i in range(6): x = -.02 + .11 * (i % 3); pipe('a', 'plain', [(x, .12 + .12 * (i // 3), .962), (x, .12 + .12 * (i // 3), 1.03)], .045, (.52, .49, .42), 11)
    crate(.62, .22, .96, .22, .16, .10); [pipe('a', 'plain', [(.62 + R.uniform(-.18, .18), .22 + R.uniform(-.12, .12), 1.03), (.62 + R.uniform(-.2, .2), .22 + R.uniform(-.14, .14), 1.10)], [.006, .025], tone(LEAF, .25), 5) for _ in range(46)]
    pipe('a', 'plain', [(1.08, .22, .96), (1.08, .22, 1.02), (1.08, .22, 1.07)], [.06, .10, .11], (.40, .38, .33), 14); pipe('a', 'plain', [(1.10, .22, 1.02), (1.17, .17, 1.19)], [.03, .014], (.42, .40, .35), 8)
    pipe('a', 'plain', [(-1.34, -.44, 2.14), (1.34, -.44, 2.14)], .008, ROPE, 4)
    for i in range(9): x = -1.16 + .29 * i; c = R.choice((LEAF, (.16, .17, .06), (.17, .10, .16), (.20, .15, .05))); [pipe('a', 'plain', [(x, -.44, 2.13), (x + R.uniform(-.05, .05), -.44 + R.uniform(-.03, .03), 1.98), (x + R.uniform(-.08, .08), -.44 + R.uniform(-.05, .05), 1.84)], [.005, .012, .020], tone(c, .2), 5) for _ in range(9)]
def g_tinker():
    box('a', 'paint', -1.26, .08, .96, -.86, .36, 1.20, tone(TEAL, .05)); pipe('a', 'plain', [(-1.14, .365, 1.08), (-1.14, .372, 1.08)], .075, TAR, 14); [pipe('a', 'plain', [(-.94, .36, h), (-.94, .385, h)], .018, LETTER, 8) for h in (1.03, 1.13)]; pipe('a', 'steel', [(-1.2, .12, 1.20), (-1.05, .10, 1.62)], .005, GREY, 4)
    for i in range(5): x, r = -.66 + .17 * i, .05 + .012 * (i % 3); pipe('a', 'steel', [(x, .14, .965), (x, .14, .985)], r, tone(GREY, .2), 12); [beam('a', 'steel', (x + r * .9 * math.cos(q * .785), .14 + r * .9 * math.sin(q * .785), .975), (x + r * 1.25 * math.cos(q * .785), .14 + r * 1.25 * math.sin(q * .785), .975), .018, .018, GREY) for q in range(8)]
    for i in range(7): x = -.70 + .11 * i; beam('a', 'steel', (x, .24, .975), (x + .03, .39, .975), .020, .012, (.30, .30, .29)); pipe('a', 'steel', [(x + .03, .39, .968), (x + .03, .39, .984)], .022, (.30, .30, .29), 7)
    for i in range(2): x = .30 + .30 * i; pipe('a', 'steel', [(x, .22, .96), (x, .22, 1.02), (x, .22, 1.10)], [.09, .125, .13], tone(((.30, .29, .26), OXIDE)[i], .1), 14, cap=False); beam('a', 'steel', (x + .12, .22, 1.09), (x + .26, .24, 1.11), .022, .012, TAR)
    box('a', 'paint', .84, .10, .96, 1.28, .34, 1.06, tone(OXIDE, .1)); box('a', 'plain', .86, .12, 1.055, 1.26, .32, 1.062, TAR); [pipe('a', 'steel', [(.88 + .045 * i, .15 + .07 * (i % 3), 1.07), (.90 + .045 * i, .17 + .07 * (i % 3), 1.08)], .012, GREY, 6) for i in range(8)]
    pipe('a', 'steel', [(-1.34, -.43, 2.14), (1.34, -.43, 2.14)], .010, GREY, 5)
    for i in range(8): x = -1.15 + .33 * i; (pipe('a', 'steel', [(x, -.43, 2.13), (x, -.43, 2.02), (x, -.43, 1.95), (x, -.43, 1.90)], [.006, .008, .07, .08], tone((.30, .29, .26), .15), 11) if i % 3 == 0 else beam('a', 'steel', (x, -.43, 2.12), (x, -.43, 1.90), .03, .014, GREY) if i % 3 == 1 else torus('a', 'plain', (x, -.43, 2.02), .085, .014, TAR, 1, 14, 5))
def g_bread():
    for x, n in ((-.95, 12), (-.30, 10)):
        crate(x, .22, .96, .30, .17, .12)
        for i in range(n): a, b = x - .22 + .147 * (i % 4), .13 + .09 * (i // 4); h = 1.04 + .05 * (i > 7); pipe('a', 'plain', [(a - .08, b, h), (a - .05, b, h + .01), (a + .05, b, h + .01), (a + .08, b, h)], [.02, .048, .048, .02], tone(BREAD, .2), 9)
    for i in range(6): x, z = .28 + .20 * (i % 3), .14 + .16 * (i // 3); pipe('a', 'plain', [(x, z, .965), (x, z, .99), (x, z, 1.045), (x, z, 1.06)], [.085, .095, .06, .01], tone((.24, .13, .05), .2), 12)
    box('a', 'wood', .88, .07, .96, 1.30, .38, .985, WL); pipe('a', 'plain', [(.94, .22, 1.03), (.98, .22, 1.04), (1.16, .22, 1.04)], [.03, .065, .065], tone(BREAD, .1), 11); pipe('a', 'plain', [(1.16, .22, 1.04), (1.162, .22, 1.04)], .060, (.46, .38, .24), 11); beam('a', 'steel', (1.05, .33, .99), (1.24, .33, .99), .025, .004, (.45, .46, .46))
def g_guns():
    for k in range(3): z = .10 + .12 * k; beam('a', 'wood', (-1.24, z, 1.00), (-.95, z, 1.0), .075, .035, (.42, .26, .14)); beam('a', 'steel', (-.98, z, 1.005), (-.72, z, 1.005), .05, .04, IRON); pipe('a', 'steel', [(-.74, z, 1.01), (-.22, z, 1.01)], .012, IRON, 7)
    for i in range(4): x = -.02 + .20 * i; beam('a', 'steel', (x, .14, .975), (x + .15, .14, .975), .04, .025, IRON); beam('a', 'wood', (x + .01, .14, .975), (x - .02, .23, .975), .035, .025, (.30, .18, .10))
    for i in range(3): x = .05 + .26 * i; box('a', 'plain', x - .10, .27, .96, x + .10, .39, 1.04, tone((.22, .16, .09), .2)); [pipe('a', 'plain', [(x - .07 + .035 * q, .33, 1.04), (x - .07 + .035 * q, .33, 1.06)], .012, BRASS, 7) for q in range(5)]
    for i in range(2): box('a', 'paint', .84 + .24 * i, .10, .96, 1.04 + .24 * i, .36, 1.14, tone((.060, .075, .045), .1))
    for i in range(5): x = -1.1 + .55 * i; beam('a', 'steel', (x, -.43, 2.10), (x, -.43, 1.82), .035, .006, (.34, .35, .35)); beam('a', 'wood', (x, -.43, 2.20), (x, -.43, 2.08), .03, .025, (.3, .18, .1))
def g_empty(): box('a', 'plain', -.4, .14, .96, .05, .34, .972, (.30, .27, .20)); pipe('a', 'plain', [(.7, .2, .96), (.7, .2, 1.02)], .05, tone((.26, .22, .15), .1), 9)
RED, BLUE, GREEN, RUST = ((.25, .055, .035), (.40, .35, .26)), ((.055, .095, .13), (.36, .35, .31)), ((.13, .18, .085), (.38, .35, .27)), ((.28, .14, .05), (.35, .32, .25))
for n, (c1, c2), stock in (('red', RED, st_boxes), ('blue', BLUE, st_casks), ('green', GREEN, st_casks), ('rust', RUST, st_boxes)): piece('mk_back_' + n, back_(c1, c2, stock), XY, clips=DRY)
SKIRT = {'cloth': (.20, .17, .12), 'herbs': (.09, .12, .07), 'bread': (.38, .34, .26), 'brolly': (.07, .09, .12)}; FIRE = ('sausage', 'junk', 'lamps')
for n, g in (('veg', g_veg), ('fish', g_fish), ('eel', g_eel), ('cloth', g_cloth), ('junk', g_junk), ('rope', g_rope), ('brolly', g_brolly), ('sausage', g_sausage), ('tins', g_tins), ('lamps', g_lamps), ('herbs', g_herbs), ('tinker', g_tinker), ('bread', g_bread), ('guns', g_guns), ('empty', g_empty)):
    piece('mk_' + n, front_(g, SKIRT.get(n)), XY, glow=LAMPS if n in FIRE else None, clips=DRY)
