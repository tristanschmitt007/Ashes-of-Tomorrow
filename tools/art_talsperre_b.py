# The rest of tools/art_talsperre.py (run from there): what stands on the dam, under it and in it.
# ---------------------------------------------------------------- the crest
def parapet(broken=0):
    def f():
        slab(-2, -.22, 0, 2, .22, .92); slab(-2.0, -.30, .92, 2.0, .30, 1.06)
        for x in (-2, 0, 2): slab(max(-1.99, x - .18), -.27, 0, min(1.99, x + .18), .27, .93)
        for x in (-1, 1): pipe('a', 'steel', [(x, 0, 1.06), (x, 0, 1.34)], .03, GREYG, 6)
        if not broken: pipe('a', 'steel', [(-2, 0, 1.34), (2, 0, 1.34)], .032, GREYG, 7)
        else: pipe('a', 'steel', [(-2, 0, 1.34), (-.9, 0, 1.33), (-.2, .18, 1.10), (.1, .34, .7)], .032, OXIDE, 7); pipe('a', 'steel', [(.9, 0, 1.34), (2, 0, 1.34)], .032, GREYG, 7); [ball((R.uniform(-.8, .6), .5 + R.uniform(0, .5), .06), R.uniform(.06, .13), DAM, 6, 4, (1, 1, .7), 'dam') for _ in range(9)]
    return f
piece('ts_par', parapet(), XY, clips=DRY); piece('ts_par_b', parapet(1), XY, clips=DRY)
def crestlamp():
    """a lamp of 1934: a concrete mast and a lamp on either side"""
    slab(-.22, -.22, 0, .22, .22, .5); pipe('a', 'dam', [(0, 0, .5), (0, 0, 4.9)], [.15, .09], DAM, 8)
    for s in (-1, 1): pipe('a', 'steel', [(0, 0, 4.7), (s * .35, 0, 5.02), (s * .8, 0, 5.05)], .035, PAINTG, 6); pipe('a', 'steel', [(s * .85, 0, 5.02), (s * .85, 0, 4.94), (s * .85, 0, 4.80)], [.07, .30, .33], PAINTG, 14); ball((s * .85, 0, 4.74), .15, (.9, .6, .25), 12, 8, (1, 1, 1), 'glow')
piece('ts_lamp', crestlamp, XY, glow=LAMPS, clips=DRY)
def num(s):
    def f():
        pipe('a', 'plain', [(0, 0, 1.0), (0, .05, 1.0)], .52, ENAMEL if s else (.16, .155, .14), 28); torus('a', 'plain', (0, .05, 1.0), .47, .03, (.03, .05, .09) if s else (.19, .185, .17), 1, 28, 5)
        if s: text('a', s, 0, .07, .74, .62, (.03, .05, .09), 1)
        else: [pipe('a', 'plain', [(a * .3, .05, 1 + b * .3), (a * .3, .07, 1 + b * .3)], .035, (.02, .02, .02), 8) for a in (-1, 1) for b in (-1, 1)]
    return f
for i, s in enumerate(('I', 'II', 'III', '')): piece('ts_num_%d' % (i + 1), num(s), clips=DRY)
def strip(x0, x1, z, h0, h1, n, lit=(), out=(0, 1), col=PAINTG):
    for i in range(n): a = x0 + (x1 - x0) * i / n; b = x0 + (x1 - x0) * (i + 1) / n; frame('a', (x0, z), (x1, z), a - x0 + .07, b - x0 - .07, h0, h1, col, out, True, False, False)
def sidestrip(z0, z1, x, h0, h1, n, lit=(), col=PAINTG):
    for i in range(n): a = (z1 - z0) * i / n; b = (z1 - z0) * (i + 1) / n; frame('a', (x, z0), (x, z1), a + .07, b - .07, h0, h1, col, (1, 0), True, False, False)
def flatroof(x0, z0, x1, z1, h, over=.45):
    slab(x0 - over, z0 - over, h, x1 + over, z1 + over, h + .28); face('a', 'plain', [(x0 - over + .1, z0 - over + .1, h + .29), (x1 + over - .1, z0 - over + .1, h + .29), (x1 + over - .1, z1 + over - .1, h + .29), (x0 - over + .1, z1 + over - .1, h + .29)], (.060, .058, .054))
def gatetower():
    """the hoist house over a gate"""
    slab(-2.4, -1.9, 0, 2.4, 1.9, 5.2); slab(-2.55, -2.05, 0, 2.55, 2.05, .5); flatroof(-2.4, -1.9, 2.4, 1.9, 5.2); strip(-2.0, 2.0, 1.92, 3.3, 4.5, 4, (1, 2)); sidestrip(-1.5, 1.5, 2.42, 3.3, 4.5, 3, (0,))
    box('a', 'steel', -1.9, 1.86, .1, -.8, 1.96, 2.25, PAINTG); torus('a', 'steel', (-1.0, 2.0, 1.15), .09, .015, BRASS, 1, 10, 5); slab(-2.1, 1.9, 2.3, -.6, 2.5, 2.42); bulkhead(-.35, 1.92, 2.35)
    for x in (.3, 1.3): pipe('a', 'steel', [(x, 1.95, 0), (x, 1.95, 3.1)], .05, (.16, .16, .15), 7)
    pipe('a', 'steel', [(-1.2, -.6, 5.5), (-1.2, -.6, 6.3)], .22, GREYG, 12); pipe('a', 'steel', [(-1.2, -.6, 6.3), (-1.2, -.6, 6.5)], [.34, .05], GREYG, 12); railing((-2.7, 2.2), (2.7, 2.2), 5.48, GREYG); railing((2.7, -2.2), (2.7, 2.2), 5.48, GREYG)
    pipe('a', 'steel', [(1.6, .8, 5.5), (1.6, .8, 8.6)], .03, TAR, 5); [pipe('a', 'steel', [(1.6 - .5 + .1 * i, .8, 7.2 + .4 * i), (1.6 + .5 - .1 * i, .8, 7.2 + .4 * i)], .014, TAR, 4) for i in range(4)]
piece('ts_tower', gatetower, XY, glow=LAMPS, clips=DRY)
def horn(x, z, h, a): c, s = math.cos(a), math.sin(a); pipe('a', 'steel', [(x, z, h), (x + .35 * c, z + .35 * s, h), (x + .75 * c, z + .75 * s, h)], [.06, .10, .30], (.30, .27, .16), 14, cap=False)
def control():
    """where three valleys are switched on and off: a ground floor of concrete and above it a room of glass"""
    slab(-6.5, -3.4, 0, 6.5, 3.4, 3.6); slab(-6.7, -3.6, 0, 6.7, 3.6, .6); slab(-7.2, -4.0, 3.6, 7.2, 4.2, 3.95)
    for x in range(-6, 7, 2): slab(x - .22, 3.2, 0, x + .22, 3.95, 3.6)
    box('a', 'steel', -1.1, 3.36, .12, 1.1, 3.5, 2.5, PAINTG); beam('a', 'steel', (0, 3.52, .2), (0, 3.52, 2.5), .05, .04, TAR, up=(0, 1, 0)); slab(-1.7, 3.4, 2.7, 1.7, 4.9, 2.85); [slab(-1.6, 3.9 + .34 * i, 0, 1.6, 4.24 + .34 * i, .34 - .11 * i) for i in range(3)]; bulkhead(0, 3.98, 3.15)
    text('a', 'LEITSTAND', -5.9, 3.98, 3.66, .30, (.40, .38, .33), 1)
    for s in (-1, 1): strip(s * 4 - 1.6, s * 4 + 1.6, 3.43, 1.2, 2.5, 3, (1,) if s > 0 else ())
    slab(-6.4, -3.2, 3.95, 6.4, 3.2, 4.75); slab(-6.3, -3.1, 4.7, -5.9, 3.1, 6.9)
    strip(-6.4, 6.4, 3.22, 4.8, 6.7, 10, (1, 2, 4, 5, 6, 8)); sidestrip(-3.2, 3.2, 6.42, 4.8, 6.7, 5, (1, 2, 3)); box('a', 'plain', -5.9, -2.9, 4.75, 5.9, 2.7, 4.8, (.05, .05, .05)); flatroof(-6.4, -3.2, 6.4, 3.2, 6.9, .8)
    pipe('a', 'steel', [(-4.6, -1.2, 7.2), (-4.6, -1.2, 11.4)], [.08, .03], TAR, 6); [pipe('a', 'steel', [(-4.6, -1.2, 10.9), (-4.6 + 2.2 * a, -1.2 + 2.0 * b, 7.2)], .008, TAR, 3) for a, b in ((-1, 0), (1, 0), (0, 1))]
    slab(1.8, -1.2, 7.18, 3.6, .2, 7.5); [horn(2.7, -.5, 8.3, a) for a in (.3, 2.4, 4.4)]; pipe('a', 'steel', [(2.7, -.5, 7.5), (2.7, -.5, 8.4)], .07, TAR, 7)
    for i in range(3): pipe('a', 'steel', [(6.45, -2.6 + .3 * i, .2), (6.45, -2.6 + .3 * i, 3.6)], .05, (.17, .17, .16), 6)
piece('ts_control', control, glow=LAMPS, clips=DRY, samples=24)
def cabin():
    """a cabin of the cable car, hanging, with room for eleven"""
    h = 1.1; box('a', 'paint', -1.5, -1.05, h, 1.5, 1.05, h + .95, PAINTR); box('a', 'paint', -1.55, -1.1, h + 1.95, 1.55, 1.1, h + 2.2, ENAMEL); [beam('a', 'paint', (x, z, h + .9), (x, z, h + 2.0), .09, .09, PAINTR) for x in (-1.45, -.5, .5, 1.45) for z in (-1.0, 1.0)]
    for z in (-1.02, 1.02): face('a', 'glass', [(-1.4, z, h + .95), (1.4, z, h + .95), (1.4, z, h + 1.95), (-1.4, z, h + 1.95)], (.05, .06, .065))
    for x in (-1.47, 1.47): face('a', 'glass', [(x, -.95, h + .95), (x, .95, h + .95), (x, .95, h + 1.95), (x, -.95, h + 1.95)], (.05, .06, .065))
    text('a', '2', -.2, 1.08, h + .2, .6, ENAMEL, 1); pipe('a', 'steel', [(0, 0, h + 2.2), (0, 0, h + 4.0), (0, -.25, h + 4.5)], .07, TAR, 7); [torus('a', 'steel', (x, -.3, h + 4.55), .17, .05, OXIDE, 1, 14, 5) for x in (-.6, -.2, .2, .6)]; beam('a', 'steel', (-.8, -.3, h + 4.45), (.8, -.3, h + 4.45), .08, .14, TAR)
piece('ts_cabin', cabin, XY, clips=DRY)
def cable():
    """the station: an open hall, wheels as high as a man, and the ropes that go down into the valley"""
    slab(-3.6, -3.0, 0, 3.6, 3.0, .7); [slab(x - .25, z - .25, .7, x + .25, z + .25, 5.0) for x in (-3.3, 3.3) for z in (-2.7, 2.7)]; slab(-3.6, -3.0, .7, 3.6, -2.7, 5.0); slab(-3.6, -3.0, .7, -3.3, .6, 5.0)
    for i in range(18): x = -3.9 + 7.8 * (i + .5) / 18; beam('a', 'wood', (x, -3.5, 5.9), (x, 3.6, 4.95), .44, .06, (.34, .28, .22), up=(1, 0, 0))
    for z in (-2.7, 0, 2.7): beam('a', 'wood', (-3.6, z, 5.15 - z * .13), (3.6, z, 5.15 - z * .13), .2, .26, (.24, .18, .13))
    for z in (-.9, .9): torus('a', 'steel', (-.8, z, 2.6), 1.15, .09, OXIDE, 1, 30, 6); [pipe('a', 'steel', [(-.8, z, 2.6), (-.8 + 1.1 * math.cos(a), z, 2.6 + 1.1 * math.sin(a))], .035, OXIDE, 5) for a in [6.283 * i / 8 for i in range(8)]]; pipe('a', 'steel', [(-.8, z, 3.75), (6.5, z, 4.0)], .03, TAR, 5); pipe('a', 'steel', [(-.8, z, 1.45), (6.5, z, 3.2)], .022, TAR, 5)
    beam('a', 'steel', (-.8, -1.4, 2.6), (-.8, 1.4, 2.6), .2, .2, TAR); [beam('a', 'steel', (-.8 + s, z, .7), (-.8, z, 2.7), .12, .12, PAINTG) for s in (-.8, .8) for z in (-1.3, 1.3)]; box('a', 'steel', -2.9, -2.4, .7, -1.5, -1.3, 1.9, PAINTG); box('a', 'paint', 1.5, -2.65, .7, 3.0, -1.2, 2.9, ENAMEL); frame('a', (1.5, -1.2), (3.0, -1.2), .2, 1.3, 1.6, 2.6, PAINTG, (0, 1), True, False, False)
    bulkhead(0, 2.72, 4.55); text('a', 'KALTWASSER', -2.9, 3.03, .14, .42, (.42, .40, .34), 1); railing((-3.5, 2.9), (1.2, 2.9), .7, PAINTG); [slab(1.4 + .0 * i, 3.0 + .3 * i, 0, 2.9, 3.3 + .3 * i, .5 - .2 * i) for i in range(2)]
piece('ts_cable', cable, glow=LAMPS, clips=[[-8, -8, 6.5, 8, 0, 20]], samples=22)
# ---------------------------------------------------------------- electricity
def insul(x, z, h, n=7, r=.13, up=1): [pipe('a', 'plain', [(x, z, h + up * .11 * i), (x, z, h + up * (.11 * i + .05))], [r, r * .45], (.17, .075, .045), 12) for i in range(n)]
def trafo():
    slab(-1.9, -1.2, 0, 1.9, 1.2, .25); box('a', 'steel', -1.3, -.7, .3, 1.3, .7, 2.2, GREYG); [beam('a', 'steel', (x, s * .78, .45), (x, s * .78, 2.05), .05, .30, GREYG, up=(1, 0, 0)) for x in [-1.15 + .2 * i for i in range(12)] for s in (-1, 1)]; pipe('a', 'steel', [(-1.2, 0, 2.75), (1.2, 0, 2.75)], .28, GREYG, 14); pipe('a', 'steel', [(.7, 0, 2.2), (.7, 0, 2.5)], .05, GREYG, 6)
    for x in (-.9, 0, .9): insul(x, .45, 2.25, 8); pipe('a', 'steel', [(x, .45, 3.1), (x, .45, 3.35)], .03, BRASS, 6)
    face('a', 'plain', [(-.3, 1.0, 1.0), (.3, 1.0, 1.0), (.0, 1.0, 1.52)], (.42, .32, .05)); text('a', 'K%d' % R.randint(1, 3), -1.1, 1.0, .6, .3, ENAMEL, 1)
piece('ts_trafo', trafo, XY, clips=DRY)
def bars():
    """insulators in a row under a steel frame"""
    for x in (-2.8, 2.8): [beam('a', 'steel', (x, s * .35, 0), (x, s * .12, 4.6), .09, .09, GREYG) for s in (-1, 1)]; [beam('a', 'steel', (x, -.3 + .04 * i, .6 + .8 * i), (x, .3 - .04 * i, 1.2 + .8 * i), .05, .05, GREYG) for i in range(5)]
    beam('a', 'steel', (-3.0, 0, 4.65), (3.0, 0, 4.65), .28, .2, GREYG)
    for x in (-1.9, 0, 1.9): insul(x, 0, 4.5, 10, .13, -1); pipe('a', 'steel', [(x, -1.2, 3.1), (x, 0, 3.35), (x, 1.2, 3.1)], .018, COPPER, 5)
piece('ts_bars', bars, XY, clips=DRY)
def pylon():
    H, a, b = 17.0, 1.7, .42; L = lambda h: a + (b - a) * min(1, h / 12.5); C = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for x, z in C: slab(x * a - .3, z * a - .3, 0, x * a + .3, z * a + .3, .35); beam('a', 'steel', (x * a, z * a, .3), (x * b, z * b, 12.5), .13, .13, GREYG); beam('a', 'steel', (x * b, z * b, 12.5), (x * b * .6, z * b * .6, H), .10, .10, GREYG)
    hs = [.3, 2.6, 4.7, 6.6, 8.3, 9.8, 11.2, 12.5, 13.6, 14.7, 15.8]
    for i in range(len(hs) - 1):
        for k in range(4):
            (x0, z0), (x1, z1) = C[k], C[(k + 1) % 4]; l0, l1 = L(hs[i]), L(hs[i + 1]); beam('a', 'steel', (x0 * l0, z0 * l0, hs[i]), (x1 * l1, z1 * l1, hs[i + 1]), .06, .06, GREYG, end=False); beam('a', 'steel', (x1 * l0, z1 * l0, hs[i]), (x0 * l1, z0 * l1, hs[i + 1]), .06, .06, GREYG, end=False); beam('a', 'steel', (x0 * l1, z0 * l1, hs[i + 1]), (x1 * l1, z1 * l1, hs[i + 1]), .06, .06, GREYG, end=False)
    for h, w in ((12.6, 3.6), (15.0, 2.7)):
        for s in (-1, 1): beam('a', 'steel', (0, 0, h + .7), (s * w, 0, h), .09, .09, GREYG); beam('a', 'steel', (0, 0, h), (s * w, 0, h), .09, .09, GREYG); insul(s * w * .96, 0, h - .05, 9, .12, -1); insul(s * w * .55, 0, h - .05, 9, .12, -1)
piece('ts_pylon', pylon, XY, clips=DRY, samples=22)
def power():
    """the power house at the foot of the wall: 1934, and proud of it"""
    W, D, H = 12.5, 4.4, 9.2; slab(-W, -D, 0, W, D, H); slab(-W - .25, -D - .25, 0, W + .25, D + .3, 1.1); flatroof(-W, -D, W, D, H, .55)
    for i in range(8): x = -W + 1.1 + (2 * W - 2.2) * i / 7; slab(x - .42, D - .1, 1.1, x + .42, D + .45, H)
    for i in range(7):
        x = -W + 1.1 + (2 * W - 2.2) * (i + .5) / 7
        if i == 3: box('a', 'steel', x - 1.15, D - .05, .1, x + 1.15, D + .12, 3.6, PAINTG); beam('a', 'steel', (x, D + .14, .2), (x, D + .14, 3.6), .06, .05, TAR, up=(0, 1, 0)); [slab(x - 1.8, D + .3 + .4 * k, 0, x + 1.8, D + .7 + .4 * k, .5 - .16 * k) for k in range(3)]; frame('a', (x - 1.1, D), (x + 1.1, D), .1, 2.1, 4.6, 7.9, PAINTG, (0, 1), True, False); bulkhead(x, D + .1, 4.15)
        else:
            for k in range(3): frame('a', (x - 1.1, D), (x + 1.1, D), .1, 2.1, 2.2 + 2.0 * k, 4.05 + 2.0 * k, PAINTG, (0, 1), True, False)
    for i in range(3): z = -D + 1.4 + 3.0 * i; [frame('a', (W, z - .8), (W, z + .8), .05, 1.55, 2.2 + 2.0 * k, 4.05 + 2.0 * k, PAINTG, (1, 0), True, False) for k in range(3)]
    text('a', 'KALTWASSER  1934', -7.6, D + .62, H - .05, .0001, DAM, 1); slab(-7.5, D + .3, H - .85, 7.5, D + .55, H - .05); text('a', 'KRAFTWERK KALTWASSER', -7.0, D + .57, H - .72, .66, (.44, .42, .36), 1)
    for x in (-8, -4, 8): pipe('a', 'steel', [(x, -1, H + .28), (x, -1, H + 1.1)], .35, GREYG, 14); pipe('a', 'steel', [(x, -1, H + 1.1), (x, -1, H + 1.45)], [.55, .1], GREYG, 14)
    for x in (2, 4, 6): insul(x, 2.4, H + .3, 12, .2); pipe('a', 'steel', [(x, 2.4, H + 1.6), (x, 2.4, H + 1.9)], .04, BRASS, 6)
piece('ts_power', power, glow=LAMPS, clips=DRY, samples=24)
# ---------------------------------------------------------------- the machines
def gen(off=0):
    """a generator on an upright shaft; its crown turns (ext/rotor.gd draws that), or has stood under a sheet since the fourteenth of March 2081"""
    def f():
        slab(-2.7, -2.7, 0, 2.7, 2.7, .22); pipe('a', 'steel', [(0, 0, .22), (0, 0, 1.25)], 2.35, PAINTG if not off else (.11, .11, .10), 40); torus('a', 'steel', (0, 0, 1.25), 2.33, .07, BRASS if not off else OXIDE, 2, 40, 6); torus('a', 'steel', (0, 0, .32), 2.38, .08, TAR, 2, 40, 6)
        for i in range(16): a = 6.283 * i / 16; c, s = math.cos(a), math.sin(a); beam('a', 'steel', (2.38 * c, 2.38 * s, .35), (2.38 * c, 2.38 * s, 1.2), .10, .08, TAR, up=(c, s, 0))
        for i in range(8): a = 6.283 * (i + .5) / 8; c, s = math.cos(a), math.sin(a); [pipe('a', 'plain', [(2.37 * c * 1.0 - s * q, 2.37 * s + c * q, .6 + .12 * k), (2.37 * c - s * (q + .0), 2.37 * s + c * q, .62 + .12 * k)], .02, TAR, 4) for q in (-.3, 0, .3) for k in range(4)]
        if not off:
            pipe('a', 'steel', [(0, 0, 1.25), (0, 0, 1.75), (0, 0, 1.95)], [1.75, 1.62, 1.35], PAINTG, 36); torus('a', 'steel', (0, 0, 1.9), 1.38, .035, BRASS, 2, 36, 5); pipe('a', 'steel', [(0, 0, 1.95), (0, 0, 2.6)], .82, (.10, .10, .095), 28); torus('a', 'steel', (0, 0, 2.6), .80, .04, BRASS, 2, 28, 5)
            [pipe('a', 'steel', [(1.9 * math.cos(a), 1.9 * math.sin(a), 1.25), (1.9 * math.cos(a), 1.9 * math.sin(a), 2.2)], .02, GREYG, 5) for a in [6.283 * i / 14 for i in range(14)]]; torus('a', 'steel', (0, 0, 2.2), 1.9, .022, GREYG, 2, 40, 5)
        else:
            f2 = lambda u, v: ((2.25 * v ** .7 + .10 * v * math.sin(u * 6.283 * 9)) * math.cos(6.283 * u), (2.25 * v ** .7 + .10 * v * math.sin(u * 6.283 * 9)) * math.sin(6.283 * u), 2.75 - 2.0 * v ** 2.2 + .05 * math.sin(u * 40) * v); grid('a', 'plain', f2, 72, 14, (.25, .235, .20), .05); torus('a', 'plain', (0, 0, 1.35), 2.10, .03, HEMP, 2, 40, 5)
        box('a', 'steel', -2.4, 2.35, .22, -1.5, 2.65, 1.5, GREYG); [pipe('a', 'glass', [(-2.2 + .25 * i, 2.66, 1.25), (-2.2 + .25 * i, 2.69, 1.25)], .08, ENAMEL, 10) for i in range(3)]; pipe('a', 'glow' if not off else 'plain', [(-1.95, 2.66, .9), (-1.95, 2.70, .9)], .05, (.9, .6, .25) if not off else (.05, .02, .02), 10)
    return f
piece('ts_gen', gen(), glow=GREENS, clips=DRY, samples=22); piece('ts_gen_off', gen(1), clips=DRY, samples=22)
def desk():
    """the desk: four levers, four dials, and the fourth of each is a hole that somebody has dusted"""
    W = 2.3; box('a', 'steel', -W, -.35, 0, W, .45, .78, PAINTG); face('a', 'steel', [(-W, .47, .80), (W, .47, .80), (W, -.30, 1.10), (-W, -.30, 1.10)], GREYG); [face('a', 'steel', [(e * (W + .012), .47, .0), (e * (W + .012), -.35, 0), (e * (W + .012), -.30, 1.10), (e * (W + .012), .47, .80)][::e], PAINTG) for e in (1, -1)]; [box('a', 'plain', e * (W + .012) - .004, -.18, .30 + .07 * i, e * (W + .012) + .012, .30, .325 + .07 * i, (.03, .032, .03)) for e in (1, -1) for i in range(5)];       # closed ends, with slots for the warm air
    box('a', 'steel', -W, -.42, .78, W, -.28, 1.95, PAINTG); beam('a', 'wood', (-W, .50, .80), (W, .50, .80), .08, .05, (.3, .18, .10))
    for i in range(4):
        x = -1.7 + 1.13 * i
        if i < 3: pipe('a', 'plain', [(x, -.27, 1.53), (x, -.22, 1.53)], .30, ENAMEL, 26); torus('a', 'steel', (x, -.22, 1.53), .30, .03, BRASS, 1, 26, 5); a = (.9, 1.3, 1.1)[i]; pipe('a', 'plain', [(x, -.20, 1.53), (x + .24 * math.cos(a + .6), -.20, 1.53 + .24 * math.sin(a + .6))], .012, (.02, .02, .02), 5); pipe('a', 'steel', [(x, .08, .98), (x, .02, 1.34)], .025, GREYG, 6); ball((x, .01, 1.38), .055, (.25, .03, .02)); pipe('a', 'glow', [(x + .30, .24, .88), (x + .30, .23, .92)], .035, (.9, .6, .25), 10)
        else: pipe('a', 'plain', [(x, -.27, 1.53), (x, -.262, 1.53)], .30, (.006, .006, .006), 26); torus('a', 'plain', (x, -.265, 1.53), .31, .02, (.16, .17, .15), 1, 26, 5); box('a', 'plain', x - .09, .0, .97, x + .09, .16, 1.01, (.006, .006, .006)); pipe('a', 'plain', [(x + .30, .24, .88), (x + .30, .23, .90)], .035, (.03, .03, .03), 10)
        box('a', 'plain', x - .22, .36, .845, x + .16, .42, .875, ENAMEL)
    pipe('a', 'plain', [(.3, .3, .86), (.3, .3, .96)], .045, ENAMEL, 12); box('a', 'plain', 1.0, .2, .88, 1.35, .42, .91, (.42, .38, .28))
piece('ts_desk', desk, XY, glow=GREENS, clips=DRY, s=3)
def mimic():
    """the board: a lake, four pipes, four valleys"""
    W = 2.9; box('a', 'steel', -W, -.10, .9, W, .06, 3.1, (.105, .12, .11)); [beam('a', 'wood', (a, .07, .9), (a, .07, 3.1), .09, .05, (.25, .15, .08), up=(0, 1, 0)) for a in (-W, W)]; [beam('a', 'wood', (-W, .07, h), (W, .07, h), .09, .05, (.25, .15, .08), up=(0, 1, 0)) for h in (.9, 3.1)]
    box('a', 'plain', -2.5, .06, 2.45, 2.5, .09, 2.85, (.05, .12, .17))
    for i in range(4):
        x = -2.0 + 1.33 * i; on = i < 3; c = BRASS if on else (.085, .095, .09); [pipe('a', 'plain', [a, b], .022, c, 6) for a, b in (((x, .09, 2.45), (x, .09, 1.9)), ((x, .09, 1.9), (x + .25 * (-1) ** i, .09, 1.7)), ((x + .25 * (-1) ** i, .09, 1.7), (x + .25 * (-1) ** i, .09, 1.35)))]; torus('a', 'plain', (x, .10, 2.05), .11, .02, c, 1, 16, 5)
        for k in range(5): y = x + .25 * (-1) ** i + (-.24 + .12 * k); pipe('a', 'glow' if on and k != (i * 2) % 5 else 'plain', [(y, .07, 1.25 - .06 * (k % 2)), (y, .11, 1.25 - .06 * (k % 2))], .032, (.9, .6, .25) if on else (.04, .045, .043), 8)
        if on: box('a', 'plain', x - .30, .06, .98, x + .36, .085, 1.10, ENAMEL)
piece('ts_mimic', mimic, XY, glow=GREENS, clips=DRY, s=3)
def phone():
    """one telephone and four lines"""
    box('a', 'wood', -.42, -.05, 1.0, .42, .12, 1.95, (.24, .13, .07)); [pipe('a', 'steel', [(s * .15, .12, 1.72), (s * .15, .18, 1.72)], .085, BRASS, 14) for s in (-1, 1)]; pipe('a', 'plain', [(-.52, .12, 1.68), (-.52, .14, 1.30)], .035, TAR, 8); pipe('a', 'plain', [(-.52, .12, 1.72), (-.52, .12, 1.64)], .065, TAR, 10); pipe('a', 'plain', [(-.52, .14, 1.34), (-.52, .14, 1.26)], .065, TAR, 10); pipe('a', 'plain', [(-.52, .14, 1.26), (-.50, .22, .95), (-.3, .2, .92), (-.2, .12, 1.02)], .010, TAR, 5)
    for i in range(4): x = -.27 + .18 * i; pipe('a', 'steel', [(x, .12, 1.36), (x, .20, 1.40 if i < 3 else 1.30)], .018, GREYG, 6); box('a', 'plain', x - .07, .12, 1.18, x + .07, .13, 1.26, ENAMEL if i < 3 else (.30, .25, .17))
    pipe('a', 'steel', [(.42, .03, 1.45), (.56, .03, 1.45), (.56, .03, 1.58)], .015, GREYG, 6)
piece('ts_phone', phone, XY, clips=DRY, s=3)
def plumb():
    """the plumb line: a wire from the crest to the rock, and a brass weight that shows how far the wall leans"""
    slab(-.7, -.5, 0, .7, .5, .12); pipe('a', 'steel', [(0, 0, .12), (0, 0, .62)], .36, GREYG, 20); pipe('a', 'plain', [(0, 0, .60), (0, 0, .605)], .33, (.018, .016, .010), 20); pipe('a', 'steel', [(0, 0, .5), (0, 0, .78), (0, 0, .95), (0, 0, 1.0)], [.10, .15, .12, .02], BRASS, 16); pipe('a', 'steel', [(0, 0, 1.0), (0, 0, 3.6)], .006, GREYG, 4)
    for a in (40, 160, 280): c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); pipe('a', 'steel', [(.62 * c, .46 * s, .12), (.30 * c, .25 * s, 1.35)], .018, TAR, 5)
    torus('a', 'steel', (0, 0, 1.35), .30, .016, TAR, 2, 20, 5); box('a', 'plain', -.34, .30, 1.30, .34, .34, 1.38, ENAMEL); [box('a', 'plain', -.31 + .062 * i, .345, 1.30, -.302 + .062 * i, .35, 1.35 + .02 * (i % 5 == 0), (.02, .02, .02)) for i in range(11)]; box('a', 'steel', .42, .25, .12, .66, .47, .95, PAINTG); pipe('a', 'glow', [(.54, .36, .95), (.54, .36, 1.05)], [.05, .035], (.9, .6, .25), 8)
piece('ts_plumb', plumb, glow=LAMPS, clips=DRY, s=3)
def valve():
    """a pipe one could walk through, and the wheel that shuts it"""
    pipe('a', 'steel', [(-2, 0, 1.25), (-.55, 0, 1.25)], 1.05, (.13, .135, .12), 30); pipe('a', 'steel', [(.55, 0, 1.25), (2, 0, 1.25)], 1.05, (.13, .135, .12), 30); pipe('a', 'steel', [(-.55, 0, 1.25), (-.35, 0, 1.25), (.35, 0, 1.25), (.55, 0, 1.25)], [1.05, 1.24, 1.24, 1.05], PAINTR, 30)
    for x in (-1.95, -.5, .5, 1.95): torus('a', 'steel', (x, 0, 1.25), 1.10, .09, OXIDE, 0, 30, 6)
    for i in range(14): a = 6.283 * i / 14; [pipe('a', 'steel', [(x - .07, 1.10 * math.cos(a), 1.25 + 1.10 * math.sin(a)), (x + .07, 1.10 * math.cos(a), 1.25 + 1.10 * math.sin(a))], .04, TAR, 6) for x in (-.5, .5)]
    for x in (-1.3, 1.3): slab(x - .3, -.9, 0, x + .3, .9, .45)
    pipe('a', 'steel', [(0, 1.1, 1.25), (0, 1.55, 1.25)], .10, TAR, 10); torus('a', 'steel', (0, 1.58, 1.25), .52, .035, PAINTR, 1, 30, 6); [pipe('a', 'steel', [(0, 1.56, 1.25), (.5 * math.cos(a), 1.58, 1.25 + .5 * math.sin(a))], .022, PAINTR, 5) for a in (.3, 1.87, 3.44, 5.01)]
piece('ts_valve', valve, XY, clips=DRY, samples=22)
def notch():
    """seepage, measured: a trough with a notch in it, and a scale"""
    for z in (-.42, .42): box('a', 'dam', -1.3, z - .08, 0, 1.3, z + .08, .62, DAM)
    box('a', 'dam', -1.3, -.42, 0, -1.15, .42, .62, DAM); face('a', 'glass', [(-1.15, -.34, .40), (.45, -.34, .40), (.45, .34, .40), (-1.15, .34, .40)], (.020, .035, .035)); face('a', 'glass', [(.5, -.34, .10), (1.3, -.34, .10), (1.3, .34, .10), (.5, .34, .10)], (.020, .035, .035)); face('a', 'steel', [(.45, -.34, 0), (.45, .34, 0), (.45, .34, .58), (.45, .12, .58), (.45, 0, .30), (.45, -.12, .58), (.45, -.34, .58)], (.3, .3, .28), [(0, 0)] * 7)
    for i in range(7): face('a', 'glass', [(.46 + .05 * i, -.05, .36 - .009 * i * i), (.46 + .05 * i, .05, .36 - .009 * i * i), (.51 + .05 * i, .05, .36 - .009 * (i + 1) ** 2), (.51 + .05 * i, -.05, .36 - .009 * (i + 1) ** 2)], (.30, .34, .34))
    box('a', 'plain', -.5, .505, .1, -.38, .52, .95, ENAMEL); [box('a', 'plain', -.49, .521, .14 + .07 * i, -.43 + .03 * (i % 5 == 0), .525, .155 + .07 * i, (.02, .02, .02)) for i in range(11)]
piece('ts_notch', notch, XY, clips=DRY, s=3)
# ---------------------------------------------------------------- what the lake has taken
def belfry(mud):
    """the church of the old village: what sticks out of the lake, and what stands in the mud when the lake has gone"""
    def f():
        W, H = 2.2, 5.6 if not mud else 10.2; B = H - 3.2
        def stones(a, b, out):
            d = math.dist(a, b); n = 12
            for j in range(int(H / .34)):
                h0 = j * .34; off = .5 * (j % 2)
                for i in range(n + 1):
                    p, q = max(0, (i - off) * d / n), min(d, (i + 1 - off) * d / n)
                    if q - p < .05: continue
                    m = (p + q) / 2
                    if B < h0 < B + 1.9 and abs(m - d / 2) < .62 - .35 * max(0, h0 - B - 1.2): continue
                    if mud and out == (0, 1) and h0 < 2.2 and abs(m - d / 2) < .75: continue
                    wet = mud and h0 < 5.2; c = tone(tuple(v * (.62 if wet else 1) for v in (.24, .225, .195)) if h0 > .9 or mud else (.06, .085, .035), .14); o = R.uniform(0, .05); P = lambda s, h: (a[0] + (b[0] - a[0]) * s / d + out[0] * o, a[1] + (b[1] - a[1]) * s / d + out[1] * o, h); face('a', 'mud' if wet and h0 < 3 else 'plain', [P(p, h0), P(q, h0), P(q, h0 + .335), P(p, h0 + .335)], c)
        stones((-W, W), (W, W), (0, 1)); stones((W, -W), (W, W), (1, 0)); box('a', 'plain', -W + .3, -W, 0, W - .25, W - .25, H, (.018, .017, .015)); stones((-W, -W), (W, -W), (0, -1))
        for a, b in (((-W, W), (W, W)), ((W, -W), (W, W))): beam('a', 'plain', (*a, H), (*b, H), .5, .22, (.20, .19, .165))
        pts = [(-W - .2, -W - .2), (W + .2, -W - .2), (W + .2, W + .2), (-W - .2, W + .2)]; T = H + 4.2
        for k in range(4):
            a, b = pts[k], pts[(k + 1) % 4]
            for i in range(9):
                for j in range(12):
                    if (k, i, j) in ((1, 3, 4), (1, 4, 4), (1, 4, 5), (2, 2, 7), (2, 3, 7), (2, 3, 8), (2, 6, 2)) or R.random() < .03: continue
                    L = lambda s, t: ((a[0] + (b[0] - a[0]) * s) * (1 - t), (a[1] + (b[1] - a[1]) * s) * (1 - t), H + .1 + (T - H) * t); face('a', 'wood', [L(i / 9, j / 12), L((i + 1) / 9, j / 12), L((i + 1) / 9, (j + 1) / 12), L(i / 9, (j + 1) / 12)], tone((.16, .14, .12), .25))
        pipe('a', 'steel', [(0, 0, T - .1), (.10, .04, T + 1.3)], .03, TAR, 6); pipe('a', 'steel', [(-.28, .0, T + .85), (.42, .05, T + .95)], .025, TAR, 6)
        pipe('a', 'steel', [(0, 0, B + 1.55), (0, 0, B + 1.3), (0, 0, B + .7), (0, 0, B + .45)], [.10, .30, .42, .58], COPPER, 18)
        if mud:
            for i in range(26): a = R.uniform(0, 6.28); r = R.uniform(W + .2, W + 2.2); ball((r * math.cos(a), r * math.sin(a), .0), R.uniform(.2, .55), MUD, 8, 5, (1, 1, .45), 'mud')
            for i in range(18): x = R.choice((-W, W)) + R.uniform(-.1, .5); z = R.uniform(-W, W); h = R.uniform(2.8, 5.2); pipe('a', 'plain', [(W + .06, z, h), (W + .1, z + .05, h - R.uniform(.4, 1.6))], .02, WEED, 4)
        else:
            for i in range(40): a = R.uniform(-1.2, 2.8); s = R.uniform(-W, W); p = (s, W + .05) if R.random() < .5 else (W + .05, s); pipe('a', 'plain', [(*p, R.uniform(.3, .8)), (*p, 0)], .025, WEED, 4)
    return f
piece('ts_church_top', belfry(0), clips=DRY, samples=22); piece('ts_church', belfry(1), clips=DRY, samples=22)
def drowned(k):
    """walls that have stood in a lake since 1934, coated with what settles"""
    def f():
        def w(a, b, hs):
            d = math.dist(a, b); along = a[1] == b[1]
            for j in range(9):
                h = j * .29; q = -R.uniform(0, .3)
                while q < d:
                    l = R.uniform(.32, .66); m = (max(0, q) + min(d, q + l)) / 2
                    if h < hs(m / d) + R.uniform(-.18, .12):
                        x, z = a[0] + (b[0] - a[0]) * m / d, a[1] + (b[1] - a[1]) * m / d; u = (min(d, q + l) - max(0, q)) / 2 * .97; t = .24 + R.uniform(-.03, .03); f_ = R.uniform(.8, 1.3); c = tuple(v * f_ for v in (MUD if h < .9 or R.random() < .5 else (.15, .135, .11)))
                        box('a', 'mud', *((x - u, z - t, h, x + u, z + t, h + .28) if along else (x - t, z - u, h, x + t, z + u, h + .28)), c)
                    q += l
        if k == 0: w((-2.6, -2), (2.6, -2), lambda q: 2.3 if q < .35 or q > .6 else .9); w((-2.6, -2), (-2.6, 2.2), lambda q: 2.3 - 1.6 * q); w((2.6, -2), (2.6, .4), lambda q: 1.4 - .9 * q)
        elif k == 1: w((-2.8, -1.6), (1.2, -1.6), lambda q: 1.2 + .9 * math.sin(q * 3.1)); w((-2.8, -1.6), (-2.8, 1.8), lambda q: 1.5 - .8 * q); [beam('a', 'wood', (-1.5 + i, -1.4, 1.6 - .2 * i), (-.6 + i, 1.7, .1), .16, .18, (.10, .085, .06)) for i in range(3)]; slab(.2, -1.2, 0, 1.0, -.4, 2.6, MUD, 'mud')
        else: [pipe('a', 'wood', [(x, z, 0), (x + R.uniform(-.1, .1), z, h), (x + R.uniform(-.4, .4), z + R.uniform(-.3, .3), h + .5)], [.20, .13, .03], (.12, .10, .075), 8) for x, z, h in ((-1.6, -.8, 1.1), (-.2, .5, 1.9), (1.4, -.5, .8), (1.9, 1.2, 1.4))]
        for i in range(16): ball((R.uniform(-3, 3), R.uniform(-2.2, 2.4), 0), R.uniform(.15, .5), MUD, 8, 5, (1, 1, .4), 'mud')
    return f
for i, c in enumerate('abc'): piece('ts_drown_' + c, drowned(i), XY, clips=DRY)
def candles():
    """jam jars with candles in them, as many as there is room for"""
    for i in range(7):
        for j in range(4): x, z = -1.35 + .45 * i + R.uniform(-.07, .07), -.66 + .44 * j + R.uniform(-.06, .06); pipe('a', 'plain', [(x, z, 0), (x, z, .05)], .075, tone(STONE), 8); pipe('a', 'glow', [(x, z, .06), (x, z, .17)], .055, (.9, .6, .25), 9); torus('a', 'steel', (x, z, .18), .055, .010, GREYG, 2, 10, 4)
piece('ts_candles', candles, XY, glow=LAMPS, clips=DRY)
def pledge(c):
    """a lamp on a pole, in the colour of a valley"""
    def f():
        pipe('a', 'wood', [(0, 0, 0), (0, 0, 2.9)], .06, None, 8); pipe('a', 'steel', [(0, 0, 2.75), (.38, 0, 2.95), (.45, 0, 2.8)], .018, TAR, 5); pipe('a', 'glass', [(.45, 0, 2.3), (.45, 0, 2.66)], .13, c, 12); pipe('a', 'glow', [(.45, 0, 2.36), (.45, 0, 2.60)], .145, c, 12); pipe('a', 'steel', [(.45, 0, 2.66), (.45, 0, 2.82)], [.19, .03], TAR, 12); pipe('a', 'steel', [(.45, 0, 2.24), (.45, 0, 2.3)], .16, TAR, 12)
        for a in range(5): pipe('a', 'steel', [(.45 + .15 * math.cos(a * 1.257), .15 * math.sin(a * 1.257), 2.3), (.45 + .15 * math.cos(a * 1.257), .15 * math.sin(a * 1.257), 2.66)], .010, TAR, 4)
    return f
for n, c in (('red', (.55, .05, .03)), ('blue', (.05, .16, .50)), ('yellow', (.60, .38, .05))): piece('ts_pledge_' + n, pledge(c), glow={'glow': [*[min(1, v * 1.9) for v in c], 2.6, 1.0]}, clips=DRY)

def tunnel():
    """the road tunnel through the mountain, 1961: a concrete mouth in the rock, 7 m wide"""
    R_, W_ = 3.5, 7.0; f = lambda x, h: rocky(x, h, 21.0, 40.0)[0] * .8
    top = lambda x: 8.6 + 1.6 * noise.noise(Vector((x * .3, 1.1, 4.0))) + .5 * noise.noise(Vector((x * 1.1, 4.1, 2.0))) - .018 * x * x
    def at(u, v): x = -9 + 18 * u; h = top(x) * v; d, c = rocky(x, h, 21.0, 40.0); return (x, -.9 - v * 2.2 + d * .8, h), c
    n, m_ = 160, 84; V = {(i, j): at(i / n, j / m_) for i in range(n + 1) for j in range(m_ + 1)}
    for i in range(n):
        for j in range(m_):
            k = [V[i, j], V[i + 1, j], V[i + 1, j + 1], V[i, j + 1]]; q = [e[0] for e in k]; cx, ch = (q[0][0] + q[2][0]) / 2, (q[0][2] + q[2][2]) / 2
            if abs(cx) < R_ + .1 and ch < 5.4: continue
            c = sum(e[1] for e in k) / 4; col = tuple(v * c for v in ROCK); face('a', 'rock', q[:3], col); face('a', 'rock', [q[0], q[2], q[3]], col)
    ar = [(-R_, 0), (-R_, 2.4)] + [(R_ * math.cos(math.radians(180 - 180 * i / 14)), 2.4 + 2.7 * math.sin(math.radians(180 * i / 14))) for i in range(1, 14)] + [(R_, 2.4), (R_, 0)]
    out = [(x * 1.20, h * 1.13 if h else 0) for x, h in ar]; zf = .55
    for (a, b), (c, d), (e, g), (i, j) in zip(ar, ar[1:], out, out[1:]):                 # the ring in front, and the vault going in
        face('a', 'dam', [(a, zf, b), (c, zf, d), (i, zf, j), (e, zf, g)], DAM); face('a', 'dam', [(e, zf, g), (i, zf, j), (i, -2.4, j), (e, -2.4, g)], DAM); face('a', 'dam', [(a, zf, b), (c, zf, d), (c, -3.4, d), (a, -3.4, b)], tuple(v * .55 for v in DAM))
    face('a', 'plain', [(x, -2.6, h) for x, h in ar], (.006, .006, .007)); slab(-4.6, -2.0, 5.75, 4.6, .75, 6.25); text('a', 'KALTWASSER  1961', 0, .80, 5.86, .36, (.10, .10, .09), 1)
    for s in (-1, 1):
        slab(s * 4.9 - .5, -1.4, 0, s * 4.9 + .5, 1.5, 1.1); [face('a', 'plain', [(s * 4.9 - .5 + .25 * i, 1.505, .15), (s * 4.9 - .5 + .25 * i + .12, 1.505, .15), (s * 4.9 - .5 + .25 * i + .24, 1.505, .95), (s * 4.9 - .5 + .25 * i + .12, 1.505, .95)], (.62, .44, .03) if i % 2 else (.03, .03, .03)) for i in range(3)]
    bulkhead(-2.2, .58, 5.5); bulkhead(2.2, .58, 5.5)
    for _ in range(26): x, h = R.uniform(-8.6, 8.6), R.uniform(5.9, 8.4); h = min(h, top(x) - .5); z = -.9 - h / 9 * 2.2 + f(x, h); [pipe('a', 'plain', [(x, z, h), (x + R.uniform(-.4, .4), z + R.uniform(.1, .5), h + R.uniform(.2, .7))], [.03, .006], tone(SPRUCE, .3), 4) for _ in range(11)]
piece('ts_tunnel', tunnel, glow=LAMPS, clips=DRY, samples=22)
