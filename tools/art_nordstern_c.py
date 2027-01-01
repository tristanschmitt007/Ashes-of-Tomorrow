# Under the sand: leg three and what has lived in it since (part of tools/art_nordstern.py). The wall a piece stands against is .35 m behind its footprint.
KELP, KELP2, YEL, BONEC, SANDW, SCRAT = (.026, .032, .013), (.048, .042, .016), (.185, .128, .036), (.40, .36, .27), (.215, .175, .118), (.33, .315, .29)
def ribbon(P, w, col, mat='plain', k=.25, twist=.5):
    """a flat band through the points P, broad in the middle: kelp, a strip of cloth"""
    V = [Vector(p) for p in P]; n = len(V); L = []; tw = R.uniform(0, 6.28); c = tone(col, k)
    for i, p in enumerate(V):
        d = (V[min(n - 1, i + 1)] - V[max(0, i - 1)]).normalized(); s = d.cross(Vector((0, 0, 1))); s = s.normalized() if s.length > .05 else Vector((math.cos(tw), math.sin(tw), 0)); a = twist * math.sin(tw + i * .9)
        b = (s * math.cos(a) + d.cross(s) * math.sin(a)) * w * .5 * (.35 + .65 * math.sin(math.pi * min(.98, (i + .6) / n))); L.append((p - b, p + b))
    for (a, b), (c_, d_) in zip(L, L[1:]): face('a', mat, [tuple(a), tuple(b), tuple(d_), tuple(c_)], c)
def blob(at, r, col, n=18, m=12, mat='plain', k=.04, lump=.0):
    s = R.random() * 9; c = tone(col, k); q = lambda u, v: (1 + lump * noise.noise(Vector((u * 5 + s, v * 4, s))), math.sin(math.pi * v) * math.cos(2 * math.pi * u), math.sin(math.pi * v) * math.sin(2 * math.pi * u), math.cos(math.pi * v))
    grid('a', mat, lambda u, v: tuple(at[i] + r[i] * q(u % 1, v)[0] * q(u % 1, v)[i + 1] for i in range(3)), n, m, c, 0)
def gouges(x, h, a, L, n=4, z=-.845, gap=.055):
    """one stroke of a hand with claws, on the wall"""
    for i in range(n):
        o = (i - n / 2) * gap; l = L * (1 - .18 * abs(i - 1.4)) * R.uniform(.85, 1.1); ca, sa = math.cos(a), math.sin(a); P = [(x + ca * (t - .5) * l - sa * (o + .06 * math.sin(t * 3)), h + sa * (t - .5) * l + ca * (o + .06 * math.sin(t * 3))) for t in (0, .25, .5, .75, 1)]
        for (p, q), (r_, s_), w0, w1 in zip(P, P[1:], (.002, .005, .0065, .005), (.005, .0065, .005, .001)):
            nx, nh = -(s_ - q), r_ - p; d = math.hypot(nx, nh) or 1; nx, nh = nx / d, nh / d
            for k_, c, off in ((1.7, (.060, .032, .022), 0), (1, SCRAT, .004)): face('a', 'plain', [(p - nx * w0 * k_, z + off, q - nh * w0 * k_), (r_ - nx * w1 * k_, z + off, s_ - nh * w1 * k_), (r_ + nx * w1 * k_, z + off, s_ + nh * w1 * k_), (p + nx * w0 * k_, z + off, q + nh * w0 * k_)], tone(c, .12))
def man(x, col):
    """one of the eleven: on his back, head to the wall, buttoned up to the neck, his hands laid together, the hood over his face"""
    dk = tuple(v * .62 for v in col); j = lambda s=.015: R.uniform(-s, s); x += j(.03); z = j(.03)
    blob((x, z - .33, .17), (.245, .42, .165), col, 40, 26, lump=.16); blob((x, z + .16, .13), (.235, .36, .125), col, 40, 26, lump=.22); blob((x, z - .86, .15), (.15, .18, .145), col, 30, 20, lump=.14); blob((x + j(), z - .83, .245), (.095, .10, .055), dk)
    for s in (-1, 1):
        pipe('a', 'plain', [(x + s * .22, z - .60, .19), (x + s * .30, z - .32, .13), (x + s * .19, z - .16, .25), (x + s * .05, z - .13 + .03 * s, .325)], [.085, .078, .068, .055], col, 20, .05); blob((x + s * .025, z - .12 + .03 * s, .33), (.05, .065, .035), (.16, .13, .10) if R.random() < .5 else BONEC)
        pipe('a', 'plain', [(x + s * .10, z + .38, .12), (x + s * .115 + j(), z + .66, .105)], [.10, .085], tuple(v * .8 for v in col), 20); a = s * R.uniform(.02, .07); pipe('a', 'plain', [(x + s * .115, z + .62, .105), (x + s * .12 + a * .3, z + .86, .10)], [.088, .080], (.020, .021, .020), 10); pipe('a', 'plain', [(x + s * .12 + a * .3, z + .87, .07), (x + s * .12 + a, z + .90, .27)], [.075, .05], (.020, .021, .020), 9)
    for i in range(5): blob((x, z - .62 + .17 * i, .335 - .012 * i * i * .8), (.016, .016, .010), (.03, .03, .03), 8, 5)
    pipe('a', 'plain', [(x - .235, z + .02, .15), (x - .12, z + .03, .26), (x + .12, z + .03, .26), (x + .235, z + .02, .15)], .013, (.30, .26, .18), 5)
def ten():
    """ten men in a row. 7 by 2"""
    for i in range(10): man(-3.13 + .695 * i, tuple(v * R.uniform(.7, 1.05) for v in R.choice((YEL, YEL, (.165, .115, .045), (.165, .082, .032), (.115, .105, .055)))))
def last():
    """the eleventh, who buttoned up the others: he sits against the wall, his hood back, beside his tin; over it the list he scratched. 3 by 2"""
    c = (.180, .122, .034); z = -.98; blob((-.15, z, .42), (.25, .20, .40), c, 44, 30, lump=.18); blob((-.15, z + .12, .16), (.27, .30, .15), c, 44, 30, lump=.18); blob((-.15, z - .13, .84), (.17, .13, .08), tuple(v * .8 for v in c))
    blob((-.12, z + .06, .98), (.085, .10, .115), BONEC, 16, 12); blob((-.11, z + .12, .90), (.055, .07, .05), BONEC, 12, 8); [blob((-.12 + s * .035, z + .145, .985), (.020, .018, .022), (.01, .01, .01), 8, 6) for s in (-1, 1)]; blob((-.125, z + .03, 1.06), (.10, .115, .055), (.10, .05, .035), 16, 8)      # a knitted cap
    for s, e, hnd in ((-1, (-.44, z + .16, .36), (-.34, z + .46, .20)), (1, (.17, z + .18, .34), (.36, z + .34, .26))): pipe('a', 'plain', [(-.15 + s * .22, z, .70), e, hnd], [.085, .075, .06], c, 22); [pipe('a', 'plain', [hnd, (hnd[0] + d, hnd[1] + .10, hnd[2] - .02)], [.014, .008], BONEC, 5) for d in (-.03, 0, .03)]
    for s in (-1, 1): pipe('a', 'plain', [(-.15 + s * .11, z + .25, .15), (-.15 + s * .17, z + .68, .17 + (.10 if s > 0 else 0)), (-.15 + s * .19, z + 1.05, .10)], [.105, .09, .085], tuple(v * .8 for v in c), 22); pipe('a', 'plain', [(-.15 + s * .19, z + 1.02, .10), (-.15 + s * .20, z + 1.24, .09), (-.15 + s * .23, z + 1.27, .28)], [.088, .078, .05], (.02, .021, .02), 10)
    box('a', 'plain', .30, z + .18, 0, .72, z + .50, .22, (.20, .035, .022)); box('a', 'plain', .28, z + .16, .20, .74, z + .52, .245, (.26, .05, .03)); box('a', 'plain', .36, z + .24, .246, .66, z + .44, .249, (.42, .36, .22))
    pipe('a', 'steel', [(-.72, z + .35, 0), (-.72, z + .35, .05), (-.72, z + .35, .06), (-.72, z + .35, .20), (-.72, z + .35, .24)], [.075, .075, .05, .05, .06], (.10, .13, .10), 12); torus('a', 'plain', (-.72, z + .35, .27), .06, .006, TAR, 1, 14, 4)
    for i in range(4): pipe('a', 'plain', [(-.98 + .13 * i, z + .62 + .05 * (i % 2), 0), (-.98 + .13 * i, z + .62 + .05 * (i % 2), .085)], .042, (.17, .17, .16), 10)      # cups
    for r_ in range(11):                                  # a list, one below the other; the last line stops
        h = 1.92 - .082 * r_; x = .22; n = R.randint(8, 12) if r_ < 10 else 4
        for i in range(n):
            if i == 5: x += .03
            l = R.uniform(.030, .052); a = R.uniform(-.25, .25); beam('a', 'plain', (x + a * .02, -1.342, h), (x - a * .02, -1.342, h + l), .008, .006, SCRAT, up=(0, 1, 0)); (R.random() < .6) and beam('a', 'plain', (x, -1.342, h + R.uniform(0, l)), (x + .030, -1.342, h + R.uniform(0, l)), .007, .006, SCRAT, up=(0, 1, 0)); x += R.uniform(.045, .062)
    for i in range(23): beam('a', 'plain', (.22 + .037 * i + .012 * (i // 5), -1.342, 2.06), (.225 + .037 * i + .012 * (i // 5), -1.342, 2.14), .008, .006, SCRAT, up=(0, 1, 0))      # and the days
def shaft(k):
    """a ladder on the wall, up into a hatch. k = 0: leg three, where something has been at it from below; 1: leg one. 2 by 1"""
    def f():
        w = -.85; col = (.085, .042, .030) if k else (.070, .036, .027)
        for s in (-.23, .23): pipe('a', 'steel', [(s, w + .24, 0), (s, w + .24, 2.95)], .028, SAFE, 7); [beam('a', 'steel', (s, w + .01, h), (s, w + .24, h), .05, .012, SAFE) for h in (.35, 1.35, 2.3)]
        for i in range(10): pipe('a', 'steel', [(-.23, w + .24, .25 + .28 * i), (.23, w + .24, .25 + .28 * i)], .017, WHITE if k and i == 6 else SAFE, 6)
        x0, x1, z0, z1, h0, h1 = -.56, .56, w + .01, w + 1.06, 2.42, 3.28                 # the trunk: four plates, dark inside
        for a in ((x0, z1 - .03, x1, z1), (x0, z0, x0 + .03, z1 - .031), (x1 - .03, z0, x1, z1 - .031)): box('a', 'steel', a[0], a[1], h0, a[2], a[3], h1, col)
        box('a', 'plain', x0 + .03, z0, h1 - .03, x1 - .03, z1 - .03, h1, (.01, .009, .008)); box('a', 'steel', x0 - .05, z0, h1, x1 + .05, z1 + .05, h1 + .05, tuple(v * .8 for v in col)); [box('a', 'steel', *q, h0 - .03, *r_, h0 + .05, tuple(v * .75 for v in col)) for q, r_ in (((x0 - .05, z1 - .04), (x1 + .05, z1 + .05)), ((x0 - .05, z0), (x0 + .05, z1)), ((x1 - .05, z0), (x1 + .05, z1)))]
        pipe('a', 'steel', [(0, w + .53, h1 + .05), (0, w + .53, h1 + .13), (0, w + .53, h1 + .17)], [.44, .44, .36], (.13, .10, .085), 28); [blob((.38 * math.cos(a), w + .53 + .38 * math.sin(a), h1 + .15), (.035, .035, .035), TAR, 8, 6) for a in [6.283 * i / 8 for i in range(8)]]
        if k == 0:
            for _ in range(8): gouges(R.uniform(-.38, .38), R.uniform(h0 + .2, h1 - .2), R.uniform(1.1, 2.0), R.uniform(.3, .6), z=z1 + .004, gap=.045)
            for _ in range(9): x = R.choice((-1, 1)) * R.uniform(.45, .9); gouges(x, R.uniform(1.0, 2.2), R.uniform(1.2, 1.95), R.uniform(.5, 1.0), z=w + .006)
    return f
def claws():
    """strokes of claws on a wall, one over the other, for years. 4 by 1"""
    for _ in range(13): gouges(R.gauss(0, .85), min(2.2, max(.45, R.gauss(1.15, .42))), R.choice((R.uniform(.9, 2.2), R.uniform(.9, 2.2), R.uniform(-.3, .3))), R.uniform(.4, 1.15))
def spine(P, r, L, n, col=BONEC, up=1):
    """a backbone through P with n pairs of ribs of length L standing up (or lying)"""
    pipe('a', 'plain', P, r, col, 7); V = [Vector(p) for p in P]
    for i in range(n * 3): a = V[0].lerp(V[-1], i / (n * 3)); blob(tuple(a), (r * 1.5,) * 3, col, 8, 6)
    d = (V[-1] - V[0]).normalized(); s = Vector((-d.y, d.x, 0))
    for i in range(n):
        c = V[0].lerp(V[-1], .12 + .7 * i / n); l = L * math.sin(math.pi * (i + 1.2) / (n + 1.6))
        for q in (-1, 1):
            if R.random() < .1: continue
            pipe('a', 'plain', [tuple(c + s * q * l * a + Vector((0, 0, up * l * b)) + d * .05 * a) for a, b in ((0, 0), (.42, .16), (.66, .5), (.60, .95), (.34, 1.25))], [r * .55, r * .5, r * .45, r * .35, r * .2], col, 6)
def skull(at, a, s=1.0, col=BONEC):
    """a seal's or a dog's"""
    c, q = math.cos(a), math.sin(a); blob(at, (.10 * s, .10 * s, .085 * s), col, 14, 10); blob((at[0] + c * .11 * s, at[1] + q * .11 * s, at[2] - .02 * s), (.075 * s, .075 * s, .05 * s), col, 12, 8); [blob((at[0] + c * .07 * s - o * q * .055 * s, at[1] + q * .07 * s + o * c * .055 * s, at[2] + .035 * s), (.03 * s,) * 3, (.012, .011, .010), 8, 6) for o in (-1, 1)]
def fishbone(x, z, h, a, L): c, s = math.cos(a), math.sin(a); pipe('a', 'plain', [(x, z, h), (x + c * L, z + s * L, h)], .008, BONEC, 5); blob((x - c * .04, z - s * .04, h), (.05, .05, .03), BONEC, 8, 6); [pipe('a', 'plain', [(x + c * L * t - s * w, z + s * L * t + c * w, h + .01), (x + c * L * t, z + s * L * t, h), (x + c * L * t + s * w, z + s * L * t - c * w, h + .01)], .004, BONEC, 4) for t, w in [(.1 + .8 * i / 9, .07 * (1 - i / 11)) for i in range(9)]]
def longbone(x, z, h, a, L): c, s = math.cos(a), math.sin(a); col = tone(BONEC, .2); pipe('a', 'plain', [(x, z, h), (x + c * L, z + s * L, h + R.uniform(-.02, .04))], .017, col, 7); [blob((x + c * L * t, z + s * L * t, h + .01), (.032, .032, .026), col, 8, 6) for t in (0, 1)]
def bones(k):
    """k = 0: years of meals, pushed up into a heap against the wall, 4 by 2; 1: what lies about, 4 by 3"""
    def f():
        if k == 0:
            H = lambda x, z: .55 * math.exp(-(x / .95) ** 2) * max(0.0, 1 - (z + 1.3) / 1.9); grid('a', 'plain', lambda u, v: (-1.9 + 3.8 * u, -1.33 + 1.9 * v, max(-.02, H(-1.9 + 3.8 * u, -1.33 + 1.9 * v) * .86 - .03 + .05 * noise.noise(Vector((u * 9, v * 6, 2))))), 46, 26, (.060, .050, .036), .25)
            spine([(-1.2, -.55, .22), (-.2, -.72, .50)], .026, .42, 8); spine([(.35, -.35, .30), (1.25, .1, .10)], .020, .30, 7); spine([(-.5, .1, .14), (-1.2, .45, .08)], .016, .22, 6)
            for x, z, a, s in ((.1, .30, 1.2, 1.25), (-.85, .05, 2.2, 1.0), (.75, .35, .6, 1.1), (1.35, -.5, 1.0, .9), (-.1, -.3, 1.6, 1.2), (-1.45, .1, 2.0, .8)): skull((x, z, H(x, z) * .86 + .07), a, s)
            for _ in range(95): x, z = R.gauss(0, .8), R.uniform(-1.2, .55); longbone(x, z, max(.02, H(x, z) * .86 + R.uniform(0, .05)), R.uniform(0, 6.28), R.uniform(.12, .34))
            for _ in range(26): x, z = R.gauss(0, .95), R.uniform(-1.0, .65); fishbone(x, z, max(.02, H(x, z) * .86 + .04), R.uniform(0, 6.28), R.uniform(.2, .4))
        else:
            spine([(-.9, -.3, .05), (-.1, .1, .05)], .018, .24, 6); skull((.5, -.5, .07), 2.3, 1.0); skull((1.2, .6, .06), .4, .8)
            for _ in range(17): longbone(R.uniform(-1.6, 1.6), R.uniform(-1.1, 1.1), .02, R.uniform(0, 6.28), R.uniform(.12, .3))
            for _ in range(13): fishbone(R.uniform(-1.6, 1.6), R.uniform(-1.1, 1.1), .02, R.uniform(0, 6.28), R.uniform(.2, .38))
    return f
def den():
    """where it sleeps: kelp, nets, ropes and eleven men's spare clothes, carried in over years and pressed round by one body. 5 by 5"""
    Q = lambda a, r, h: (r * math.cos(a), r * math.sin(a), h); ridge = lambda r: .40 * math.exp(-((r - 1.72) / .44) ** 2)
    grid('a', 'plain', lambda u, v: Q(u * 6.2832, 2.45 * v, ridge(2.45 * v) * (1 + .25 * noise.noise(Vector((3 * math.cos(u * 6.2832), 3 * math.sin(u * 6.2832), v * 3)))) + .012 - .05 * max(0, v - .93) * 14), 72, 26, (.022, .024, .013), .3)
    for _ in range(900):
        r, a = min(2.45, max(.9, R.gauss(1.75, .34))), R.uniform(0, 6.283); l = R.uniform(.5, 1.5); dr = R.uniform(-.35, .35); s = R.choice((-1, 1)); P = []
        for i in range(7): t = i / 6; rr = r + dr * t; P.append(Q(a + s * l * t / max(.9, rr), rr, ridge(rr) + R.uniform(.0, .07) + .02))
        ribbon(P, R.uniform(.03, .11), R.choice((KELP, KELP, KELP2, (.060, .038, .014))), 'glass' if R.random() < .25 else 'plain')
    for col, a, n in ((YEL, .7, 1), ((.30, .12, .03), 2.5, 1), ((.07, .09, .12), 4.1, 1), (YEL, 5.3, 1), ((.19, .17, .14), 3.3, 1), ((.19, .17, .14), 1.6, 1)):      # an oilskin, a life jacket, a jersey, blankets: trodden into the rim
        s0 = R.random() * 9; grid('a', 'plain', lambda u, v: Q(a + (u - .5) * .62 + .05 * noise.noise(Vector((u * 4, v * 4, s0))), 1.28 + .85 * v, ridge(1.28 + .85 * v) + .055 + .05 * noise.noise(Vector((u * 5 + s0, v * 5, 1))) + .03 * math.sin(u * 14 + v * 5 + s0)), 18, 14, col, .08)
    for i in range(7): a = R.uniform(0, 6.28); pipe('a', 'plain', [Q(a + .22 * j, 1.5 + .45 * math.sin(j * .7 + i), ridge(1.5 + .45 * math.sin(j * .7 + i)) + .07) for j in range(12)], .022, R.choice(((.05, .11, .12), (.28, .24, .16), (.25, .10, .03))), 6)
    for i in range(4):                                  # net
        a = R.uniform(0, 6.28); [pipe('a', 'plain', [Q(a + .09 * j + .02 * (q % 2), 1.35 + .09 * q + .03 * math.sin(j * 2 + q), ridge(1.35 + .09 * q) + .06) for j in range(9)], .006, (.06, .13, .11), 4) for q in range(8)]; [pipe('a', 'plain', [Q(a + .09 * j + .02 * (q % 2), 1.35 + .09 * q, ridge(1.35 + .09 * q) + .06) for q in range(8)], .006, (.06, .13, .11), 4) for j in range(9)]
    for _ in range(9): a = R.uniform(0, 6.28); longbone(*Q(a, R.uniform(.5, 1.5), .07)[:2], ridge(1.2) * .4 + .05, R.uniform(0, 6.28), R.uniform(.15, .3))
    skull(Q(2.0, 1.15, .12), 5.0, 1.0); fishbone(.2, -.3, .03, 1.0, .35); fishbone(-.5, .35, .03, 2.6, .3)
def trail():
    """where it drags itself from the pool: wet, and the plates scraped bright. 7 by 2"""
    e = lambda x, z: 1 - (abs(z - .18 * math.sin(x * 1.3)) / (.62 + .16 * noise.noise(Vector((x * 1.4, 1, 4))))) ** 2 - (abs(x) / 3.5) ** 8; n, m = 280, 80
    for i in range(n):
        for j in range(m):
            P = [(-3.5 + 7 * (i + a) / n, -.95 + 1.9 * (j + b) / m) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
            if min(e(*p) + .45 * noise.noise(Vector((p[0] * 3, p[1] * 5, 8))) for p in P) > .12: face('a', 'glass', [(*p, .008 + .006 * noise.noise(Vector((p[0] * 4, p[1] * 7, 2)))) for p in P], tone((.020, .024, .017), .2))
    for _ in range(46):
        x, z, l = R.uniform(-3.3, 2.2), R.gauss(0, .28), R.uniform(.4, 1.7); z += .18 * math.sin(x * 1.3); P = [(x + l * t, z + .05 * math.sin(t * 3 + x)) for t in (0, .33, .66, 1)]
        for (a, b), (c, d) in zip(P, P[1:]): w = R.uniform(.004, .011); face('a', 'plain', [(a, b - w, .017), (c, d - w, .017), (c, d + w, .017), (a, b + w, .017)], tone((.30, .285, .26), .2))
    for _ in range(40): x, z, a = R.uniform(-3.3, 3.2), R.gauss(0, .45), R.uniform(-.7, .7); ribbon([(x + .11 * i * math.cos(a), z + .11 * i * math.sin(a) + .03 * math.sin(i), .022) for i in range(R.randint(3, 7))], R.uniform(.02, .06), R.choice((KELP, KELP2)))
def silt(k):
    """what the tides have brought. 0: a long drift against the wall, 6 by 2; 1: a short one, 4 by 2; 2: a tongue on the open floor, 4 by 3"""
    def f():
        W, D = ((6.2, 2.3), (4.2, 2.3), (4.2, 3.0))[k]; s = 3.7 * k + 1; z0 = -1.36 if k < 2 else -D / 2; n, m = int(W / .032), int(D / .032)
        def H(x, z):
            a = x / (W / 2); g = noise.noise(Vector((x * .8 + s, z * .9, s))) * .6 + noise.noise(Vector((x * 2.6, z * 2.6, s + 3))) * .28 + noise.noise(Vector((x * 9, z * 9, s))) * .07
            b = (1 - a * a) * 1.0 - (max(0.0, (z - z0) / (D * .78)) ** 1.3 if k < 2 else (2 * z / D) ** 2 * .95) + g * .62 - .12
            return (.20 if k < 2 else .10) * (1 - math.exp(-2.2 * b)) + .008 * math.sin(z * 34 + 2.5 * math.sin(x * 2.2) + x * 3) if b > 0 else -1
        for i in range(n):
            for j in range(m):
                P = [(-W / 2 + W * (i + a) / n, z0 + D * (j + b) / m) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]; hs = [H(*p) for p in P]
                if max(hs) < 0: continue
                hs = [max(.002, h) for h in hs]; w = min(1, max(hs) * 11); g = noise.noise(Vector((P[0][0] * 2, P[0][1] * 2, 5))); face('a', 'plain', [(*p, h) for p, h in zip(P, hs)], tone(tuple(v * (.62 + .38 * w + .22 * g) for v in SANDW), .05))
        on = lambda: next((p for p in ((R.uniform(-W / 2, W / 2), R.uniform(z0, z0 + D)) for _ in range(60)) if H(*p) > .01), (0, z0 + .4))
        for _ in range((70, 46, 52)[k]): x, z = on(); a = R.gauss(0, .5); P = [(x + .12 * i * math.cos(a), z + .12 * i * math.sin(a) + .04 * math.sin(i * 1.7)) for i in range(R.randint(3, 9))]; ribbon([(*p, max(.006, H(*p)) + .016) for p in P], R.uniform(.02, .07), R.choice((KELP, KELP, KELP2, (.060, .038, .014))))
        for _ in range((34, 22, 30)[k]): x, z = on(); h = H(x, z); c = R.choice(((.36, .34, .30), (.30, .25, .20), (.030, .034, .045))); blob((x, z, h + .01), (R.uniform(.018, .04), R.uniform(.018, .035), .012), c, 8, 5)
        x, z = on(); torus('a', 'plain', (x, z, H(x, z) + .03), .13, .012, (.24, .09, .03), 2, 18, 5) if k == 0 else fishbone(x, z, H(x, z) + .02, .6, .3)
    return f
def weed():
    """kelp that hangs on the stringer and dries until the next tide. 4 by 1"""
    for _ in range(150):
        x = R.gauss(R.choice((-1.3, .2, 1.2)), .38)
        if abs(x) > 1.95: continue
        h, l, o = R.uniform(1.02, 1.12), R.uniform(.25, 1.0), R.uniform(.03, .09); ribbon([(x + .03 * math.sin(i * 1.1 + x * 7), -.85 + o + .025 * math.sin(i * .8 + x * 5), h - l * i / 7) for i in range(8)], R.uniform(.025, .09), R.choice((KELP, KELP, KELP2, (.055, .036, .014))), 'glass' if R.random() < .3 else 'plain', twist=.9)
def rim():
    """the edge of the hole in the floor of leg three: plates torn open downwards, grown over. 10 by 10, the hole is 8.4 across"""
    n = 46
    for i in range(n):
        a0, a1 = 6.2832 * i / n, 6.2832 * (i + R.uniform(.80, 1.0)) / n; r1 = 4.62 + .10 * math.sin(i * 1.9); r0 = R.uniform(3.35, 4.15); d = R.uniform(.05, .20); p = lambda a, r, h: (r * math.cos(a), r * math.sin(a), h); am = (a0 + a1) / 2 + R.uniform(-.03, .03)
        c = tone((.060, .050, .040), .3); face('a', 'steel', [p(a0, r1, .016), p(a1, r1, .016), p(a1, (r0 + r1) / 2 + .1, .0), p(a0, (r0 + r1) / 2 + .1, .0)], c); face('a', 'steel', [p(a0, (r0 + r1) / 2 + .1, 0), p(a1, (r0 + r1) / 2 + .1, 0), p(am + .03, r0, -d), p(am - .03, r0 + .05, -d)], tuple(v * .62 for v in c))
        pipe('a', 'plain', [p(a0, r1, .018), p(a1, r1, .018)], .014, (.12, .055, .025), 4, cap=False)
    for _ in range(300): a, r = R.uniform(0, 6.283), R.uniform(3.9, 4.75); l = R.uniform(.25, .95); ribbon([((r - l * i / 6) * math.cos(a + .05 * math.sin(i + a * 9)), (r - l * i / 6) * math.sin(a + .05 * math.sin(i + a * 9)), .03 - .12 * max(0, (4.1 - r + l * i / 6)) * .6) for i in range(7)], R.uniform(.025, .09), R.choice((KELP, KELP, KELP2)), 'glass' if R.random() < .3 else 'plain')
    for _ in range(620): a, r = R.uniform(0, 6.283), R.gauss(4.35, .16); blob((r * math.cos(a), r * math.sin(a), .02), (R.uniform(.02, .045),) * 2 + (.03,), R.choice((MUSSEL, MUSSEL, (.035, .034, .04), (.20, .19, .17))), 7, 5)
def run_over():
    """four metres of pipes high up on a wall: they pass over the doors. 4 by 1"""
    P = ((2.46, .10, HULL), (2.25, .07, (.05, .10, .085)), (2.11, .045, SAFE), (2.46, .06, GREYG))
    for i, (h, r, c) in enumerate(P): o = -.85 + (.16 if i < 3 else .40); pipe('a', 'steel', [(-2.01, o, h), (2.01, o, h)], r, c, 12); torus('a', 'steel', (.9 - i * .5, o, h), r + .018, .024, TAR, 0, 14, 4)
    for x in (-1.5, .5): beam('a', 'steel', (x, -.84, 2.0), (x, -.84, 2.58), .07, .05, TAR, up=(0, 1, 0)); [beam('a', 'steel', (x, -.85, h - r - .02), (x, -.38, h - r - .02), .05, .035, TAR) for h, r in ((2.46, .10), (2.11, .045))]
def genset(k):
    """a diesel as long as a lorry, and behind it what it turns. k = 1: some of it has gone into its neighbour. 3 by 6, along z"""
    def f():
        col = (.075, .105, .085); dk = (.035, .038, .036); box('a', 'steel', -1.05, -2.7, 0, 1.05, 2.7, .22, (.13, .11, .055)); [box('a', 'steel', s * .95 - .08, -2.75, .2, s * .95 + .08, 2.75, .30, (.10, .085, .05)) for s in (-1, 1)]      # its bed
        box('a', 'paint', -.62, -2.35, .25, .62, .55, 1.02, col); box('a', 'paint', -.50, -2.30, 1.0, .50, .50, 1.24, tuple(v * 1.15 for v in col))
        for i in range(6):                              # six cylinders
            z = -2.02 + .46 * i
            if k and i in (1, 2, 4): box('a', 'plain', -.34, z - .15, 1.22, .34, z + .15, 1.245, (.010, .010, .010)); continue
            box('a', 'steel', -.40, z - .19, 1.22, .40, z + .19, 1.50, (.16, .15, .13)); box('a', 'paint', -.30, z - .15, 1.5, .30, z + .15, 1.60, (.20, .055, .030)); [blob((s * .2, z, 1.62), (.03, .03, .03), BRASS, 8, 6) for s in (-1, 1)]; pipe('a', 'steel', [(.38, z, 1.36), (.62, z, 1.42), (.66, z, 1.62)], .06, (.14, .07, .04), 9)
        pipe('a', 'steel', [(.66, -2.25, 1.68), (.66, .55, 1.68)], .13, (.15, .075, .045), 14); pipe('a', 'steel', [(.66, -2.2, 1.68), (.66, -2.2, 2.55), (.66, -2.2, 3.3)], .14, (.10, .055, .04), 14); pipe('a', 'steel', [(.66, -2.2, 2.15), (.66, -2.2, 2.22), (.66, -2.2, 2.95), (.66, -2.2, 3.02)], [.14, .24, .24, .14], (.12, .065, .045), 16)      # exhaust
        for i in range(5): z = -1.9 + .52 * i; pipe('a', 'plain', [(-.62, z, .62), (-.655, z, .62)], .13, dk, 16); [blob((-.66, z + .1 * math.cos(a), .62 + .1 * math.sin(a)), (.015,) * 3, BRASS, 6, 4) for a in (0, 1.57, 3.14, 4.71)]      # inspection covers
        pipe('a', 'steel', [(0, .55, .78), (0, .80, .78)], .52, dk, 26); pipe('a', 'paint', [(0, .80, .84), (0, 2.35, .84)], .60, (.13, .145, .12), 30); [torus('a', 'steel', (0, z, .84), .60, .035, dk, 1, 30, 6) for z in (.84, 1.3, 1.85, 2.33)]; pipe('a', 'steel', [(0, 2.35, .84), (0, 2.52, .84)], .30, dk, 20); box('a', 'paint', -.34, 1.05, 1.36, .34, 1.9, 1.66, (.13, .145, .12)); [box('a', 'plain', -.5, z, .28, .5, z + .1, .4, dk) for z in (1.0, 2.1)]
        box('a', 'paint', -1.0, .9, .3, -.72, 1.7, 1.45, (.17, .165, .14)); [pipe('a', 'glass', [(-1.0, z, h), (-1.03, z, h)], .075, (.30, .29, .24), 16) for z, h in ((1.1, 1.25), (1.32, 1.25), (1.54, 1.25))]; [blob((-1.01, 1.05 + .12 * i, 1.0), (.02,) * 3, ((.25, .03, .02), (.05, .20, .06), TAR, (.25, .15, .02))[i % 4], 8, 5) for i in range(5)]      # its board
        pipe('a', 'plain', [(-.4, 1.5, 1.66), (-.7, 1.9, 1.9), (-1.0, 2.5, 1.2), (-1.0, 2.9, .05)], .045, TAR, 8); pipe('a', 'steel', [(-.62, -2.2, .5), (-.9, -2.2, .5), (-.9, -2.2, .06), (-.9, -2.95, .05)], .05, (.30, .17, .05), 8)
        if k: box('a', 'paint', -1.0, -1.6, .3, -.72, -1.2, .58, (.20, .055, .030)); pipe('a', 'steel', [(-.85, -.9, .3), (-.85, -.9, .62)], .11, (.17, .16, .14), 14)
    return f
piece('np_run_c', run_over, XY, clips=DRY, s=2.5); piece('np_gen_a', genset(0), XY, clips=DRY, s=2.5, samples=26); piece('np_gen_b', genset(1), XY, clips=DRY, s=2.5, samples=26)
piece('np_den', den, clips=DRY, s=2.5, samples=28); piece('np_ten', ten, XY, clips=DRY, s=3, samples=26); piece('np_last', last, XY, clips=DRY, s=3, samples=28); piece('np_shaft_a', shaft(0), XY, clips=DRY, s=3, samples=24); piece('np_shaft_b', shaft(1), XY, clips=DRY, s=3, samples=24); piece('np_claws', claws, XY, clips=DRY, s=3)
piece('np_bones_a', bones(0), XY, clips=DRY, s=3, samples=26); piece('np_bones_b', bones(1), clips=DRY, s=3); piece('np_trail', trail, XY, clips=DRY, s=2.5); piece('np_silt_a', silt(0), XY, clips=DRY, s=2); piece('np_silt_b', silt(1), XY, clips=DRY, s=2); piece('np_silt_c', silt(2), XY, clips=DRY, s=2); piece('np_weed', weed, XY, clips=DRY, s=2.5); piece('np_rim', rim, clips=[[-6, -6, 6, 6, -.3, .3]], s=1.5)
