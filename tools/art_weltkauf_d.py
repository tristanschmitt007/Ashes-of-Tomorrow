"""The Weltkauf, fourth part, as .blend files for tools/art_kit.py: the building behind the front (roofs, skylights, the dome over the rotunda, the glasshouse as a house and not as a wall) and the closed show rooms of the furniture store.
Run: python -I tools/art_weltkauf_d.py <out dir> [name,name]     (as tools/art_weltkauf_b.py, whose head is used here)
Roofs are made with their surface at height 0 and are lifted into place by the map (prop key "lift"); rows of eight metres fit together in both directions."""
import sys, os
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_weltkauf_b.py'); _b = open(_f).read(); exec(compile(_b[:_b.index('# ---------------------------------------------------------------- fashion: the dummies')] + _b[_b.index('def vine(P'):_b.index('def glasshouse(v)')], _f, 'exec'))
_new5 = new
def new():
    """one more: what lies under the skylights. By day one sees that there is something; at night it is the only light in the county"""
    _new5(); m = MAT['under'] = bpy.data.materials.new('under'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; co = N(t, 'ShaderNodeTexCoord').outputs['Object']; b.inputs['Base Color'].default_value = (.05, .045, .03, 1); t.links.new(mix(t, ramp(t, noise_n(t, co, .8, 4, .6), .35, .65), (.10, .075, .035), (1.0, .66, .30)), b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = .16
SKY = {'under': [1.0, .70, .38, 1.5, 1.0]}
TAR, GRAV, ZINC, MOSSY = (.072, .070, .066), (.20, .19, .165), (.27, .285, .28), (.055, .075, .022)
def leaves(n, at, r, squash=(1, 1, 1), s=.26, c=LEAF, half=True):
    n, s = int(n * 2.6), s * .62
    """a mass of leaves, as it comes out of a roof: small faces on a ball, lighter towards the top"""
    for _ in range(n):
        a, u = R.uniform(0, 6.283), (R.uniform(-.15, 1) if half else R.uniform(-1, 1)); w = math.sqrt(max(0, 1 - u * u)); q = R.uniform(.72, 1.06); d = Vector((w * math.cos(a), w * math.sin(a), u)); p = Vector(at) + Vector((d.x * squash[0], d.y * squash[1], d.z * squash[2])) * r * q
        t = Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-.7, .5))); t = (t - d * t.dot(d) * .7).normalized(); b = d.cross(t).normalized(); l = s * R.uniform(.6, 1.4); k = .55 + .75 * max(0, u) * q
        face('a', 'plain', [tuple(p), tuple(p + t * l * .45 + b * l * .27), tuple(p + t * l + Vector((0, 0, -.25 * l))), tuple(p + t * l * .45 - b * l * .27)], tone(tuple(v * k for v in c), .35))
def puddle(x, z, r, h=.03, n=26): face('a', 'glass', [(x + r * (1 + .3 * math.sin(i * 2.3 + x)) * math.cos(6.283 * i / n), z + .6 * r * (1 + .3 * math.cos(i * 1.7 + z)) * math.sin(6.283 * i / n), h) for i in range(n)], (.030, .036, .038))

# ---------------------------------------------------------------- the roof: eighteen hectares of bitumen
def deckling(tuft=7):
    """eight by eight metres of roofing felt, seams every metre, with gravel where the felt has been mended"""
    for i in range(8): box('a', 'plain', -4 + i, -4, -.25, -3 + i, 4, .0 + .004 * (i % 2), TAR, .22)
    for i in range(8): box('a', 'plain', -4.02 + i, -4, .0, -3.94 + i, 4, .016, tuple(v * .55 for v in TAR), .1)
    for i in range(3): x, z = R.uniform(-3, 2), R.uniform(-3, 2); w, d = R.uniform(.7, 1.6), R.uniform(.5, 1.3); q = R.choice((.62, 1.35)); box('a', 'plain', x, z, 0, x + w, z + d, .020 + .003 * i, tuple(v * q for v in TAR), .08)
    for i in range(2): puddle(R.uniform(-2.8, 2.8), R.uniform(-2.8, 2.8), R.uniform(.4, .9), .030 + .002 * i)
    for _ in range(tuft): x, z = R.uniform(-3.6, 3.6), R.uniform(-3.6, 3.6); leaves(R.randrange(12, 40), (x, z, 0), R.uniform(.15, .42), (1, 1, .6), .15, MOSSY)
    rubbish(8, -3.6, -3.6, 3.6, 3.6, .05, GRAV)
def duct(P, w=.62, h=.5):
    for j, (a, b) in enumerate(zip(P, P[1:])): beam('a', 'steel', (a[0], a[1], .45 + .006 * j), (b[0], b[1], .45 + .006 * j), w, h, ZINC, k=.05); n = max(1, int(math.dist(a, b) / 1.0)); [box('a', 'steel', a[0] + (b[0] - a[0]) * i / n - (w / 2 + .03 if a[0] == b[0] else .03), a[1] + (b[1] - a[1]) * i / n - (w / 2 + .03 if a[1] == b[1] else .03), .17, a[0] + (b[0] - a[0]) * i / n + (w / 2 + .03 if a[0] == b[0] else .03), a[1] + (b[1] - a[1]) * i / n + (w / 2 + .03 if a[1] == b[1] else .03), .73, tuple(v * .7 for v in ZINC)) for i in range(n + 1)]
def fan(x, z, h, r=.55):
    pipe('a', 'steel', [(x, z, h), (x, z, h + .16)], [r, r], ZINC, 22); pipe('a', 'plain', [(x, z, h + .15), (x, z, h + .165)], r * .9, (.012, .012, .012), 22)
    for i in range(6): a = i * 1.047; beam('a', 'steel', (x + .08 * math.cos(a), z + .08 * math.sin(a), h + .18), (x + r * .86 * math.cos(a), z + r * .86 * math.sin(a), h + .18), .16, .012, RUSTY, up=(.3, 0, 1))
    for q in (.35, .62, .88): torus('a', 'steel', (x, z, h + .21), r * q, .012, (.14, .14, .13), 2, 24, 4)
def aircon():
    deckling(4); box('a', 'plain', -2.6, -1.7, 0, 1.6, 1.3, .22, CONC); box('a', 'steel', -2.45, -1.55, .22, 1.45, 1.15, 1.95, ZINC, .05); [fan(x, -.2, 1.95, .62) for x in (-1.75, -.45, .85)]
    for i in range(3): [box('a', 'steel', -2.35 + 1.3 * i, 1.15, .40 + .14 * j, -1.2 + 1.3 * i, 1.19, .47 + .14 * j, tuple(v * (.55 + .1 * (j % 2)) for v in ZINC), .04) for j in range(10)]
    [box('a', 'steel', 1.45, -1.4 + .8 * i, .4, 1.48, -.75 + .8 * i, 1.8, tuple(v * .5 for v in ZINC)) for i in range(3)]; duct([(1.5, -.9), (3.4, -.9), (3.4, 4.0)]); label('COOL 73', -.5, 1.2, 1.78, .22, (.36, .05, .03), thick=.005)
def vents():
    deckling(8)
    for x, z in ((-2.6, -1.8), (.4, -2.2), (2.6, .6)): pipe('a', 'steel', [(x, z, 0), (x, z, .55)], .20, ZINC, 14); pipe('a', 'steel', [(x, z, .62), (x, z, .70), (x, z, .86)], [.36, .34, .04], ZINC, 14); [pipe('a', 'steel', [(x + .18 * math.cos(a), z + .18 * math.sin(a), .5), (x + .24 * math.cos(a), z + .24 * math.sin(a), .66)], .012, RUSTY, 4) for a in (0, 2.1, 4.2)]
    box('a', 'plain', -3.0, 1.2, 0, -1.2, 2.6, 2.1, (.30, .285, .24), .04); box('a', 'plain', -3.1, 1.1, 2.1, -1.1, 2.8, 2.24, TAR); framed(-2.6, -1.65, .02, 1.95, 2.61, (.20, .07, .04), .07, .05, 'steel', (.15, .07, .045), 'steel'); label('ROOF. STAFF ONLY.', -2.12, 2.67, 1.55, .10, CRM, thick=.003)
    for s in (0, 1): pipe('a', 'steel', [(-4, 3.3 + .22 * s, .18), (4, 3.3 + .22 * s, .18)], .05, (.22, .10, .05) if s else ZINC, 8)
    [box('a', 'wood', -3.6 + 1.6 * i, 3.2, 0, -3.45 + 1.6 * i, 3.65, .13, OAKD) for i in range(5)]
def skylight(k):
    """glass over an arcade: a long ridge of it, which at night is the only thing in the county with light behind it"""
    def b():
        deckling(3); w, h = 1.75, .84; box('a', 'plain', -4, -w - .15, 0, 4, w + .15, .42, (.30, .285, .24), .04); box('a', 'plain', -3.99, -w + .05, .40, 3.99, w - .05, .44, (.030, .034, .032))
        box('a', 'under', -3.9, -1.5, .445, 3.9, 1.5, .455, (.9, .6, .25))
        for i in range(8):
            x0, x1 = -4 + i + .03, -3 + i - .03
            for s in (-1, 1):
                if R.random() < (.10 if k == 'a' else .34): continue
                face('a', 'pane', [(x0, s * w, .44), (x1, s * w, .44), (x1, 0, .44 + h), (x0, 0, .44 + h)], tone((.22, .30, .27), .15))
        for i in range(9): x = -4 + i; [beam('a', 'steel', (min(3.97, max(-3.97, x)), s * w, .44), (min(3.97, max(-3.97, x)), 0, .46 + h), .06, .06, ZINC) for s in (-1, 1)]
        beam('a', 'steel', (-4, 0, .47 + h), (4, 0, .47 + h), .14, .09, ZINC); [beam('a', 'steel', (-4, s * w * .5, .46 + h / 2), (4, s * w * .5, .46 + h / 2), .05, .05, ZINC) for s in (-1, 1)]
        if k == 'b': leaves(260, (1.2, .3, .7), 1.0, (1.5, 1, .9), .24); leaves(90, (-2.4, -.8, .5), .6, (1.2, 1, .9), .2); box('a', 'plain', -1.2, 1.1, .44, -.2, 2.4, .50, OAKD)
    return b
def fallen():
    """where the snow of 2091 went through"""
    deckling(9); Q = [(-2.2, -1.6), (-.6, -2.3), (1.2, -1.9), (2.5, -.7), (2.3, 1.0), (.9, 2.0), (-1.0, 1.8), (-2.5, .6)]; face('a', 'plain', [(x, z, .03) for x, z in Q], (.010, .010, .011))
    for i, (x, z) in enumerate(Q):
        a, c = Q[i], Q[(i + 1) % 8]; m = ((a[0] + c[0]) / 2, (a[1] + c[1]) / 2); beam('a', 'steel', (*a, .08), (*c, .05), .22, .07, RUSTY); beam('a', 'steel', (m[0], m[1], .10), (m[0] * .62 + R.uniform(-.2, .2), m[1] * .62 + R.uniform(-.2, .2), -.05), .10, .05, RUSTY)
        face('a', 'plain', [(*a, .05), (*c, .05), (c[0] * 1.28, c[1] * 1.28, .16), (a[0] * 1.22, a[1] * 1.22, .20)], tone(TAR, .3))
    rubbish(40, -3.2, -2.8, 3.2, 2.8, .12, GRAV); leaves(330, (.2, .1, -.25), 1.5, (1.25, 1, .8), .30); [vine([(x, z, .05), (x * 1.3, z * 1.3, .22), (x * 1.7, z * 1.6, .10)], .025, LEAFD, 24, .2) for x, z in Q[::2]]
    box('a', 'wood', -3.9, -3.2, .03, -1.0, -2.9, .08, OAK); box('a', 'wood', -3.6, -3.6, .09, -3.3, -1.0, .14, OAK)
R8 = dict(a=lambda: (deckling(9), pipe('a', 'steel', [(-4, -1.2, .16), (4, -1.2, .16)], .06, ZINC, 8), [box('a', 'plain', -3.5 + 2 * i, -1.4, 0, -3.3 + 2 * i, -1.0, .10, CONC) for i in range(4)]), b=aircon, c=skylight('a'), d=skylight('b'), e=vents, f=fallen)
for k in R8: piece('wk_roof_' + k, R8[k], (False,), SKY if k in 'cd' else None)
def dome():
    """over the rotunda: a drum with a ring of orange, and a hemisphere of glass the architect was given a prize for"""
    D = 6.0; n = 24; pipe('a', 'plain', [(0, 0, -.2), (0, 0, 1.5)], [D + .25, D + .25], (.33, .31, .26), 48); pipe('a', 'plain', [(0, 0, 1.28), (0, 0, 1.62)], [D + .36, D + .36], ORNG, 48); pipe('a', 'plain', [(0, 0, 1.60), (0, 0, 1.66)], D - .1, (.030, .034, .032), 48)
    for i in range(24): a = i * .2618; box_ = (D + .27); beam('a', 'plain', (box_ * math.cos(a), box_ * math.sin(a), .1), (box_ * math.cos(a), box_ * math.sin(a), 1.28), .30, .10, CRM, up=(math.cos(a), math.sin(a), 0))
    pipe('a', 'under', [(0, 0, 1.66), (0, 0, 1.70)], D * .93, (.9, .6, .25), 40); H = 4.3; P = lambda i, j: (D * math.cos(.2618 * i) * math.cos(j * 1.5708 / 7), D * math.sin(.2618 * i) * math.cos(j * 1.5708 / 7), 1.62 + H * math.sin(j * 1.5708 / 7))
    for i in range(n):
        for j in range(6):
            if R.random() < .13: continue
            face('a', 'pane', [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], tone((.24, .33, .30), .18))
        pipe('a', 'steel', [P(i, j) for j in range(7)], .05 if i % 2 else .075, ZINC, 6)
    for j in range(7): pipe('a', 'steel', [P(i, j) for i in range(n + 1)], .05, ZINC, 6, cap=False)
    pipe('a', 'steel', [(0, 0, 1.55 + H), (0, 0, 1.85 + H)], [.75, .6], ZINC, 20); pipe('a', 'steel', [(0, 0, 1.8 + H), (0, 0, 4.6 + H)], [.07, .02], CHROM, 8)
    for i in range(5): a = 2.4 + i * .5; vine([(5.9 * math.cos(a), 5.9 * math.sin(a), 1.7 + .0 * i), *[tuple(Vector(P(a / .2618, j)) * 1.02) for j in range(0, 4)]], .03, LEAFD, 40, .26)
piece('wk_dome', dome, (False,), SKY)

def flank():
    """the long side of the high part, above the roofs of the glasshouse: eight metres of it along x (its turned picture is the one that is used)"""
    z = -.5; box('a', 'dam', -4, z - .4, 0, 4, z, 9.98, (.30, .285, .24), .03); box('a', 'plain', -4, z - .46, 9.98, 4, z + .07, 10.15, CRM, .03)
    for i in range(3): x = -2.67 + 2.67 * i; box('a', 'plain', x - .16, z, 0, x + .16, z + .10, 9.97, (.33, .31, .26), .03)
    for x, h in ((-1.3, 8.9), (1.35, 8.9)): framed(x - .55, x + .55, h - .5, h + .5, z + .01, ZINC, .05, .04, 'steel', (.030, .033, .031)); [box('a', 'steel', x - .5, z + .02, h - .42 + .14 * i, x + .5, z + .06, h - .35 + .14 * i, tuple(v * .7 for v in ZINC)) for i in range(6)]
    pipe('a', 'steel', [(3.5, z + .12, 9.9), (3.5, z + .12, 0)], .09, ZINC, 10); [vine([(x + .2 * math.sin(i), z + .08, 9.9 - .45 * i) for i in range(R.randrange(4, 11))], .02, LEAFD, 60, .18) for x in (-3.5, -3.1, -.3, 2.4)]
piece('wk_flank', flank, BOTH)

# ---------------------------------------------------------------- the glasshouse: bays of eight metres, each with its own gable
SG, EAVE, RIDGE = (.30, .33, .30), 6.0, 8.3
def roofglass(z0, z1, holes, over=()):
    """two slopes of glass from z0 to z1 over a bay, lit from above, with something green pressed against them from below"""
    n = round((z1 - z0) / 1.0); Y = lambda s, t, off=0.0: (s * 4 * (1 - t), EAVE + (RIDGE - EAVE) * t + off)
    for s in (-1, 1):
        face('a', 'plain', [(Y(s, 0)[0], z0, EAVE - .55), (Y(s, 0)[0], z1, EAVE - .55), (0, z1, RIDGE - .75), (0, z0, RIDGE - .75)], (.018, .032, .014))
        for i in range(n):
            for j in range(4):
                a, c = z0 + (z1 - z0) * i / n + .03, z0 + (z1 - z0) * (i + 1) / n - .03; t0, t1 = j / 4 + .008, (j + 1) / 4 - .008; x, h = Y(s, t0); x2, h2 = Y(s, t1)
                if R.random() < holes:
                    if R.random() < .5: leaves(70, ((x + x2) / 2, (a + c) / 2, (h + h2) / 2 - .25), .62, (1, 1, 1.0), .28)
                    continue
                face('a', 'pane', [(x, a, h), (x, c, h), (x2, c, h2), (x2, a, h2)], tone((.20, .28, .24), .2))
        for i in range(n + 1): z = z0 + (z1 - z0) * i / n; beam('a', 'steel', (s * 4, z, EAVE + .02), (0, z, RIDGE + .02), .07 if i % 4 else .13, .08, SG, up=(0, 0, 1))
        for j in range(1, 4): x, h = Y(s, j / 4); beam('a', 'steel', (x, z0, h + .02), (x, z1, h + .02), .05, .05, SG)
    beam('a', 'steel', (0, z0, RIDGE + .06), (0, z1, RIDGE + .06), .22, .10, SG); [beam('a', 'steel', (s * 3.93, z0, EAVE), (s * 3.93, z1, EAVE), .16, .18, SG) for s in (-1, 1)]
    for _ in range(190): x, z = R.uniform(-3.6, 3.6), R.uniform(z0 + .2, z1 - .2); h = EAVE + (RIDGE - EAVE) * (1 - abs(x) / 4) - .32; a = R.uniform(0, 6.28); l = R.uniform(.3, .8); d = Vector((math.cos(a), math.sin(a), R.uniform(-.1, .15))); e = Vector((-d.y, d.x, 0)); p = Vector((x, z, h)); face('a', 'plain', [tuple(p), tuple(p + d * l * .5 + e * l * .3), tuple(p + d * l), tuple(p + d * l * .5 - e * l * .3)], tone(LEAF, .45))
    for x, z, r, k in over: leaves(k, (x, z, EAVE + (RIDGE - EAVE) * (1 - abs(x) / 4) - .35 * r), r, (1, 1, .8), .32)
def gable(z, v):
    """its front: a plinth, glass to the gutter, and the triangle above"""
    G = (.20, .27, .24); box('a', 'plain', -4, z - .30, 0, 4, z, .62, CONC, .05); box('a', 'plain', -4.01, z - .32, .62, 4.01, z + .05, .70, (.33, .32, .28)); box('a', 'plain', -4, z - 1.2, .0, 4, z - .9, EAVE, (.012, .022, .012))
    top = lambda x: EAVE + (RIDGE - EAVE) * (1 - abs(x) / 4)
    for i in range(9): x = max(-3.95, min(3.95, -4 + i)); box('a', 'steel', x - .045, z - .10, .70, x + .045, z + .02, top(x) - .03, SG)
    for h in (2.0, 3.35, 4.7, EAVE): box('a', 'steel', -4, z - .08, h - .04, 4, z + .03, h + .05, SG)
    for i in range(8):
        for j in range(4):
            x0, h0 = -4 + i + .05, (.70, 2.05, 3.40, 4.75)[j]; h1 = (1.96, 3.31, 4.66, 5.96)[j]; t = R.random()
            if t < (.74 if v != 'b' else .55): box('a', 'pane', x0, z - .05, h0, x0 + .90, z - .04, h1, tone(G, .14), .1)
            elif t < .88: q = [(x0, h0), (x0 + .9, h0), (x0 + .9, h0 + R.uniform(.1, .6)), (x0 + R.uniform(.5, .8), h0 + R.uniform(.05, .3)), (x0 + R.uniform(.2, .4), h0 + R.uniform(.4, 1.0)), (x0, h0 + R.uniform(.2, 1.1))]; face('a', 'pane', [(a, z - .05, c) for a, c in q], G)
            else: leaves(60, (x0 + .45, z - .25, (h0 + h1) / 2), .62, (.8, .7, 1), .24, half=False)
        x0 = -4 + i + .05; x1 = x0 + .9; face('a', 'pane', [(x0, z - .05, EAVE + .06), (x1, z - .05, EAVE + .06), (x1, z - .05, max(EAVE + .07, top(x1) - .05)), (x0, z - .05, max(EAVE + .07, top(x0) - .05))], tone(G, .14))
    for s in (-1, 1): beam('a', 'steel', (s * 4, z - .03, EAVE + .02), (0, z - .03, RIDGE + .03), .16, .14, SG)
    for _ in range(300): x, h = R.uniform(-3.9, 3.9), R.uniform(.5, 5.6); a = R.uniform(0, 6.28); l = R.uniform(.2, .75); d = Vector((math.cos(a), 0, math.sin(a) - .2)); e = Vector((-d.z, R.uniform(-.4, .4), d.x)); p = Vector((x, z - .55 + R.uniform(-.25, .1), h)); face('a', 'plain', [tuple(p), tuple(p + d * l * .5 + e * l * .3), tuple(p + d * l), tuple(p + d * l * .5 - e * l * .3)], tone(LEAFD if R.random() < .6 else LEAF, .4))
    for _ in range(11 if v == 'a' else 19):
        x = R.uniform(-3.8, 3.8); P = [(x, z + .12, 0)]; m = (4.0 if v == 'a' else 6.6) * R.uniform(.45, 1)
        while P[-1][2] < m: P.append((max(-3.9, min(3.9, P[-1][0] + R.uniform(-.35, .35))), z + R.uniform(.05, .22), P[-1][2] + R.uniform(.3, .55)))
        vine(P, [max(.008, .035 * (1 - i / len(P))) for i in range(len(P))], LEAFD, 20 + 6 * len(P), .22)
def house(v): return lambda: (roofglass(-4, 3.95, .10 if v == 'a' else .22, () if v == 'a' else ((1.6, .8, 1.5, 420), (-2.0, -2.2, 1.0, 200))), gable(3.95, v), pipe('a', 'steel', [(-3.9, 3.9, EAVE - .1), (-3.9, 4.02, .1)], .06, ZINC, 8))
def houseroof(v): return lambda: roofglass(-4, 4, .12 if v == 'a' else .26, () if v == 'a' else ((-1.2, .6, 1.9, 620), (2.2, -2.4, 1.0, 200)))
for v in 'ab': piece('wk_gh_' + v, house(v)); piece('wk_ghr_' + v, houseroof(v))
def hole():
    """the bay that came down in 2110: the ribs are still there, bent, and behind them it is green and does not end"""
    box('a', 'plain', -4, -4, -.02, 4, 3.98, .01, (.075, .062, .040), .1); [leaves(R.randrange(20, 60), (R.uniform(-3.5, 3.5), R.uniform(-2.8, 3.3), .0), R.uniform(.2, .6), (1, 1, .22), .16, tuple(v * R.choice((.5, .8, 1.0)) for v in LEAFD)) for _ in range(34)]
    z = -3.2; box('a', 'plain', -4, z - .6, 0, 4, z - .4, 6.0, (.010, .018, .010)); [leaves(110, (x, z - .4, h), r, (1, .6, .8), .30, LEAFD if i % 2 else LEAF) for i, (x, h, r) in enumerate([(-3.6 + .8 * j, R.uniform(5.3, 6.3), R.uniform(.9, 1.4)) for j in range(10)])]
    for _ in range(2100): x, h = R.uniform(-4, 4), 6.9 * R.random() ** .8; a = R.uniform(0, 6.28); l = R.uniform(.15, .55); d = Vector((math.cos(a), R.uniform(0, .4), math.sin(a) - .35)).normalized(); e = Vector((-d.z, R.uniform(-.5, .5), d.x)); p = Vector((x, z - .3 + R.uniform(-.1, .9) * (1 - h / 9), h)); face('a', 'plain', [tuple(p), tuple(p + d * l * .5 + e * l * .28), tuple(p + d * l), tuple(p + d * l * .5 - e * l * .28)], tone(LEAFD if R.random() < .5 else LEAF, .45))
    for _ in range(16): x = R.uniform(-3.7, 3.7); h = R.uniform(6.2, 7.8); P = [(x + .12 * math.sin(i * 1.3), z + .2 + .12 * i, h - .5 * i) for i in range(R.randrange(5, 12))]; vine(P, .018, LEAFD, 46, .22)
    x = -3.93; box('a', 'plain', x - .1, -4, 0, x + .05, 3.95, .62, CONC); box('a', 'plain', x - .14, -4, .62, x - .10, 3.9, EAVE, (.012, .022, .012))         # the side of the next bay
    for i in range(9): q = -4 + .99 * i; box('a', 'steel', x - .04, q - .04, .62, x + .05, q + .04, EAVE, SG)
    for h in (.68, 2.0, 3.35, 4.7, EAVE): box('a', 'steel', x - .03, -4, h - .04, x + .07, 3.95, h + .05, SG)
    for i in range(8):
        for j in range(4):
            if R.random() < .62: box('a', 'pane', x, -3.95 + .99 * i, (.74, 2.05, 3.40, 4.75)[j], x + .01, -3.05 + .99 * i, (1.95, 3.3, 4.65, 5.95)[j], tone((.20, .27, .24), .14))
    for q in (-2.0, .6, 3.1):                                        # ribs
        o = R.uniform(-.3, .3); pipe('a', 'steel', [(-3.9, q, 0), (-3.9, q, 5.9), (-2.1, q + .1, 6.8 + o), (-.6, q + .2, 6.9 + o), (.9, q + .5, 5.4 + o), (1.7, q + .8, 3.6 + o)], .07, RUSTY, 7); pipe('a', 'steel', [(3.9, q, 0), (3.9, q, 4.6 + o), (3.3, q + .3, 5.8 + o), (2.5, q + .5, 5.9 + o)], .07, RUSTY, 7)
        vine([(-3.9, q, 5.9), (-2.1, q + .1, 6.85 + o), (-.6, q + .2, 6.95 + o), (.9, q + .5, 5.45 + o), (1.7, q + .8, 3.6 + o), (1.75, q + .85, 2.2 + o)], .03, LEAFD, 90, .26)
    pipe('a', 'steel', [(-3.9, 3.6, 4.7), (.5, 3.5, 4.1), (3.9, 3.7, 4.5)], .05, RUSTY, 6); beam('a', 'steel', (-1.8, 2.6, .1), (2.6, -1.4, 1.5), .10, .10, RUSTY); box('a', 'plain', -4, 3.65, 0, -2.3, 3.95, .55, CONC); box('a', 'plain', 2.8, 3.65, 0, 4, 3.95, .62, CONC)
    for _ in range(26): x, z = R.uniform(-3.4, 3.4), R.uniform(-2.2, 3.4); a = R.uniform(0, 3.14); s = R.uniform(.15, .5); face('a', 'glass', [(x, z, .04), (x + s * math.cos(a), z + s * math.sin(a), .05), (x + s * .7 * math.cos(a + 1.1), z + s * .7 * math.sin(a + 1.1), .10)], (.20, .27, .25))
    for x, z, r in ((-2.9, -1.6, .9), (2.9, -2.0, 1.1), (3.2, 1.0, .7), (-3.1, 1.6, .6)): leaves(int(240 * r), (x, z, .1), r, (1, 1, .8), .28)
piece('wk_gh_hole', hole)

# ---------------------------------------------------------------- the furniture store: show rooms with four walls, as a catalogue promises them
PAPERS = dict(a=((.33, .25, .12), (.42, .33, .17)), b=((.12, .19, .17), (.17, .27, .24)), c=((.34, .17, .14), (.42, .25, .20)), d=((.40, .37, .29), (.33, .30, .22)))
WT = -.36                                                            # the face of a rear wall: fourteen centimetres thick, at the far edge of its tiles
def paper(k, a, b, h1=2.56):
    """wall paper, skirting, rail, and half a post at either end, so that lengths meet in a whole one"""
    P = PAPERS[k]; z = WT; e = .004; box('a', 'plain', a + e, -.5, 0, b - e, z, h1, P[0], .02); box('a', 'wood', a, -.52, h1, b, z + .04, h1 + .09, WALN, .03); box('a', 'wood', a + e, z, 0, b - e, z + .03, .13, WALN, .03); box('a', 'wood', a + e, z, h1 - .11, b - e, z + .02, h1, WALN, .03)
    for x0, x1 in ((a, a + .06), (b - .06, b)): box('a', 'wood', x0, -.51, 0, x1, z + .045, h1 - .002, WALN, .03)
    n = round((b - a) / .2)
    for i in range(n):
        x = a + .1 + .2 * i
        if k in 'ad': box('a', 'plain', x - .026, z, .13, x + .026, z + .003, h1 - .11, P[1], .05)
        else: [pipe('a', 'plain', [(x + (.1 if j % 2 else 0), z, .30 + .2 * j), (x + (.1 if j % 2 else 0), z + .003, .30 + .2 * j)], .055, P[1], 10 if k == 'b' else 4) for j in range(11) if x + .1 * (j % 2) < b - .07]
def window_(z):
    CUR = R.choice(((.38, .15, .05), (.10, .17, .15), (.34, .24, .08)))
    framed(-1.0, 1.0, .95, 2.15, z + .01, LINEN, .07, .06, 'wood'); box('a', 'plain', -.95, z + .005, 1.0, .95, z + .012, 2.12, (.20, .31, .38)); face('a', 'plain', [(-.95, z + .015, 1.0), (.95, z + .015, 1.0), (.95, z + .015, 1.34), (-.95, z + .015, 1.30)], (.07, .18, .24)); face('a', 'plain', [(-.95, z + .014, 1.3), (-.5, z + .014, 1.75), (-.2, z + .014, 1.5), (.25, z + .014, 1.95), (.95, z + .014, 1.36)], (.17, .24, .20)); post(-.03, .95, 2.15, z + .01, LINEN, .06, .05, 'wood')
    for s in (-1, 1): cloth(min(s * .74, s * 1.28), max(s * .74, s * 1.28), .22, 2.32, z + .10, CUR, 5, .045)
    pipe('a', 'brass', [(-1.4, z + .1, 2.34), (1.4, z + .1, 2.34)], .018, GOLDD, 6); [ball((s * 1.42, z + .1, 2.34), .035, GOLDD, 8, 6, mat='brass') for s in (-1, 1)]; box('a', 'wood', -1.05, z, .90, 1.05, z + .14, .95, LINEN)
    [(pipe('a', 'plain', [(x, z + .08, .95), (x, z + .08, 1.06)], [.045, .06], (.28, .12, .06), 9), leaves(26, (x, z + .08, 1.10), .09, (1, .7, 1.2), .07, LEAF)) for x in (-.6, .5)]
def pictures(z):
    """their own, and the pencil marks of the children's heights"""
    for x, h, w, g in ((-1.35, 1.25, .52, .62), (-.66, 1.5, .36, .46), (-.16, 1.2, .44, .34), (-.1, 1.66, .30, .36), (.5, 1.38, .56, .56)): framed(x, x + w, h, h + g, z + .005, WALN, .035, .03, 'wood', R.choice(((.36, .33, .26), (.30, .22, .15), (.20, .24, .22)))); ball((x + w / 2, z + .02, h + g * .6), min(w, g) * .16, (.30, .22, .17), 10, 8, (1, .2, 1.2)); box('a', 'plain', x + w * .3, z + .018, h + .05, x + w * .7, z + .026, h + g * .45, R.choice(((.12, .10, .09), (.24, .07, .05), (.08, .13, .18))))
    for i in range(17): h = .75 + .055 * i + .01 * (i % 3); beam('a', 'plain', (1.5, z + .006, h), (1.62 + .05 * (i % 4), z + .006, h), .01, .004, INK)
def shelf_(z):
    for h in (1.15, 1.7): box('a', 'wood', -1.5, z, h, 1.5, z + .24, h + .035, WALN); [beam('a', 'steel', (x, z + .01, h - .16), (x, z + .20, h - .01), .03, .02, IRON) for x in (-1.3, 0, 1.3)]
    for h in (1.19, 1.74):
        x = -1.42
        while x < 1.32:
            t = R.random()
            if t < .55: w = 0; n = R.randrange(3, 8); [box('a', 'plain', x + .042 * i, z + .03, h, x + .042 * i + .036, z + R.uniform(.15, .19), h + R.uniform(.18, .27), R.choice(((.28, .06, .05), (.08, .14, .12), (.34, .27, .13), (.08, .10, .19), (.15, .09, .05), (.40, .36, .28)))) for i in range(n)]; x += .042 * n + .03
            elif t < .72: pipe('a', 'plain', [(x + .08, z + .12, h), (x + .08, z + .12, h + .08), (x + .08, z + .12, h + .2), (x + .08, z + .12, h + .25)], [.04, .08, .03, .05], R.choice((ORNG, TEAL, CRM)), 14); x += .21
            elif t < .84: ball((x + .08, z + .12, h + .07), .07, GOLDD, 12, 9, mat='brass'); x += .19
            elif t < .93: framed(x + .02, x + .20, h, h + .22, z + .08, GOLDD, .02, .015, 'brass', (.32, .28, .2)); x += .25
            else: x += .12
def brand(z):
    box('a', 'plain', -.55, z, 1.25, .55, z + .014, 1.98, CRM); framed(-.57, .57, 1.23, 2.0, z + .006, WALN, .03, .02, 'wood'); label('FAMILY', 0, z + .02, 1.80, .16, INK, thick=.003); label('BRAND', 0, z + .02, 1.59, .22, (.36, .05, .03), thick=.003); label('FLOOR MODEL. DO NOT BUY.', 0, z + .02, 1.38, .068, INK, thick=.002)
    [pipe('a', 'brass', [(x, z, 1.62), (x, z + .09, 1.60), (x, z + .09, 1.67)], .012, GOLDD, 6) for x in (.95, 1.2, 1.45, 1.7)]; cloth(.86, 1.10, .62, 1.62, z + .11, (.30, .24, .15), 2, .05, .05); cloth(1.38, 1.60, .85, 1.62, z + .11, (.10, .16, .15), 2, .05)
    pipe('a', 'plain', [(-1.2, z + .01, 1.75), (-1.2, z + .04, 1.75)], .22, ORNG, 26); pipe('a', 'plain', [(-1.2, z + .04, 1.75), (-1.2, z + .045, 1.75)], .18, CRM, 26); beam('a', 'plain', (-1.2, z + .05, 1.75), (-1.2, z + .05, 1.89), .014, .005, INK); beam('a', 'plain', (-1.2, z + .05, 1.75), (-1.11, z + .05, 1.70), .014, .005, INK)
FEAT = dict(w=window_, p=pictures, s=shelf_, f=brand)
def rwall(k, f):
    def b(): paper(k, -2, 2); FEAT[f](WT)
    return b
for k in PAPERS:
    for f in FEAT: piece('wk_rw_%s%s' % (k, f), rwall(k, f), BOTH)
    piece('wk_rw3_' + k, (lambda k: lambda: paper(k, -1.5, 1.5))(k), BOTH)
PANEL, LH = (.37, .335, .26), .98
def low(n, end=()):
    """the near walls of a show room, as high as a table: who stands outside looks over them, like the customers"""
    def b():
        z0, z1 = .36, .5; a, c = -n / 2, n / 2; q = .004; box('a', 'plain', a + q, z0, 0, c - q, z1 - .012, LH, PANEL, .02); box('a', 'wood', a, z0 - .03, LH, c, z1 + .02, LH + .055, WALN, .03); box('a', 'wood', a + q, z1 - .012, 0, c - q, z1 + .008, .13, WALN, .03); box('a', 'plain', a + q, z1 - .012, .66, c - q, z1 - .004, .78, ORNG, .03); m = max(1, round(n))
        for i in range(m): x = a + n * i / m; framed(x + .07, x + n / m - .07, .18, .61, z1 - .012, (.30, .27, .20), .03, .015, 'wood')
        for x0 in (a, c - .06): box('a', 'wood', x0, z0 - .01, 0, x0 + .06, z1 + .012, LH - .002, WALN, .03)
        for e in end: x = a + .05 if e < 0 else c - .05; box('a', 'wood', x - .07, z0 - .03, 0, x + .07, z1 + .03, LH + .12, WALN, .03); ball((x, (z0 + z1) / 2, LH + .19), .075, WALN, 14, 10, mat='wood')
        for _ in range(3): x = R.uniform(a + .3, c - .5); face('a', 'plain', [(x, z1 - .003, .86), (x + .2, z1 - .003, .84), (x + .21, z1 - .003, .94), (x + .01, z1 - .003, .95)], tone(CRM, .1))
    return b
piece('wk_lw3', low(3, (1,)), BOTH); piece('wk_lw2', low(2, (-1,)), BOTH); piece('wk_lw7', low(7), BOTH)
def door():
    """the only show room that was sold with one"""
    z0, z1 = .36, .5; W = (.44, .41, .33)
    for s in (-1, 1): a, c = (-1.5, -.5) if s < 0 else (.5, 1.5); box('a', 'plain', a, z0, 0, c, z1 - .012, LH, PANEL, .02); box('a', 'wood', a, z0 - .03, LH, c, z1 + .02, LH + .055, WALN, .03); box('a', 'wood', a, z1 - .012, 0, c, z1 + .008, .13, WALN, .03); box('a', 'plain', a, z1 - .012, .66, c, z1 - .004, .78, ORNG, .03); box('a', 'wood', s * .5 - .06, z0 - .04, 0, s * .5 + .06, z1 + .04, 2.12, W, .03)
    box('a', 'wood', -.62, z0 - .05, 2.10, .62, z1 + .05, 2.24, W, .03); A = math.radians(68); c, s = math.cos(A), math.sin(A); H = Vector((-.44, .48, 0)); d = Vector((c, s, 0)); n = Vector((-s, c, 0)); Q = lambda u, v, h: tuple(H + d * u + n * v + Vector((0, 0, h)))
    for u0, u1, h0, h1, v, col in ((0, .86, .03, 2.06, 0, W), (.10, .76, .22, .92, .025, (.38, .35, .27)), (.10, .76, 1.08, 1.90, .025, (.38, .35, .27))):
        for w in (-.022 - v * .2, .022 + v * .2): face('a', 'wood', [Q(u0, w, h0), Q(u1, w, h0), Q(u1, w, h1), Q(u0, w, h1)], tone(col, .03))
    face('a', 'wood', [Q(0, -.022, 2.06), Q(.86, -.022, 2.06), Q(.86, .022, 2.06), Q(0, .022, 2.06)], tone(W, .03)); face('a', 'wood', [Q(.86, -.022, .03), Q(.86, .022, .03), Q(.86, .022, 2.06), Q(.86, -.022, 2.06)], tone(W, .03)); [ball(Q(.78, w, 1.0), .035, GOLDD, 10, 8, mat='brass') for w in (-.07, .07)]
    face('a', 'plain', [Q(.28, -.030, 1.25), Q(.58, -.030, 1.25), Q(.58, -.030, 1.70), Q(.28, -.030, 1.70)], CRM)
piece('wk_lwdoor', door, BOTH)
