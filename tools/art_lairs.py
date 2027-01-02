"""What stands in the places of the bosses, as .blend files for tools/art_kit.py: the session chamber of the Hollow Court (the Chair, benches, the Table of the House, drapes, columns),
the concert hall of the Kantorei (walls with boxes, the organ, rows of seats, risers, instruments), the Mirror Field (standing glass, what the heat left on the ground, the mirrors),
Fort Letzte Wacht (the map table, maps, cradles, the medical plant, the main switch) and two things for Kladivo Works.
Run: python -I tools/art_lairs.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. Fronts look to +z; the _y of a pair looks to +x."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_talsperre.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the face.')], _p, 'exec'))
OAK, OAKD, GOLD, GOLDD, LEATH, VELV, VELVD, CREAM, PLAST, MARB, IRON, PAPER, INK, TIN, BLACKL = (.30, .185, .095), (.17, .095, .05), (.52, .36, .10), (.30, .20, .06), (.030, .085, .052), (.24, .020, .022), (.11, .012, .014), (.52, .47, .36), (.40, .37, .30), (.46, .44, .40), (.055, .054, .052), (.62, .57, .44), (.06, .055, .05), (.36, .36, .35), (.018, .017, .017)
BOTH = (False, True); WARM = {'glow': [1.0, .68, .34, 3.2, 1.0]}
_new3 = new
def new():
    """two more: glass one sees through a little, and a mirror"""
    _new3()
    m = MAT['pane'] = bpy.data.materials.new('pane'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; o = t.nodes['Material Output']; co = N(t, 'ShaderNodeTexCoord').outputs['Object']; col = N(t, 'ShaderNodeVertexColor', layer_name='Col').outputs['Color']
    st = ramp(t, noise_n(t, co, 1.1, 6, .6), .44, .64); c = mix(t, math_n(t, 'MULTIPLY', st, .55), col, (.34, .44, .40)); t.links.new(c, b.inputs['Base Color']); b.inputs['Roughness'].default_value = .06; b.inputs['Metallic'].default_value = .35
    tr = N(t, 'ShaderNodeBsdfTransparent'); tr.inputs[0].default_value = (1, 1, 1, 1); mx = N(t, 'ShaderNodeMixShader'); f = math_n(t, 'ADD', math_n(t, 'MULTIPLY', st, .30), .40)
    t.links.new(f, mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(b.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])
    m = MAT['melt'] = bpy.data.materials.new('melt'); m.use_nodes = True; t = m.node_tree; em = N(t, 'ShaderNodeEmission', Strength=1.25); co = N(t, 'ShaderNodeTexCoord').outputs['Object']; t.links.new(mix(t, ramp(t, noise_n(t, co, 2.2, 6, .6), .42, .62), (1.0, .36, .06), (.34, .05, .01)), em.inputs[0]); t.links.new(em.outputs[0], t.nodes['Material Output'].inputs[0])      # steel that is still liquid
    m = MAT['mirror'] = bpy.data.materials.new('mirror'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.62, .70, .72, 1); b.inputs['Metallic'].default_value = 1; b.inputs['Roughness'].default_value = .08
    m = MAT['brass'] = bpy.data.materials.new('brass'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; co = N(t, 'ShaderNodeTexCoord').outputs['Object']; col = N(t, 'ShaderNodeVertexColor', layer_name='Col').outputs['Color']
    t.links.new(mix(t, ramp(t, noise_n(t, co, 2.6, 6, .65), .46, .66), col, (.085, .085, .050)), b.inputs['Base Color']); b.inputs['Metallic'].default_value = .55; b.inputs['Roughness'].default_value = .38
def bar(x0, x1, h, z, col, t=.05, d=.05, mat='plain'): box('a', mat, x0, z - .02, h, x1, z + d, h + t, col, .05)
def post(x, h0, h1, z, col, t=.05, d=.05, mat='plain'): box('a', mat, x, z - .02, h0, x + t, z + d, h1, col, .05)
def framed(x0, x1, h0, h1, z, col, t=.05, d=.04, mat='plain', fill=None, fm='plain'):
    """a panel in its mouldings"""
    if fill: box('a', fm, x0 + .004, z - .03, h0 + .004, x1 - .004, z + .012, h1 - .004, fill, .07)      # (nothing may lie in one plane with the wall: that comes out black)
    bar(x0, x1, h0, z, col, t, d, mat); bar(x0, x1, h1 - t, z, col, t, d, mat); post(x0 + .003, h0 + t, h1 - t, z, col, t, d - .003, mat); post(x1 - t - .003, h0 + t, h1 - t, z, col, t, d - .003, mat)
def cloth(x0, x1, h0, h1, z, col, folds=5, deep=.07, rag=.0, tie=None, n=40, m=12, mat='plain'):
    """a curtain: folds, a ragged hem, drawn to one side by a cord if tie = (x, h)"""
    cut = [rag * (R.random() ** 2) for _ in range(n + 1)]
    def f(u, v):
        i = min(n, int(u * n + .5)); h = h1 - (h1 - h0 - cut[i] * (h1 - h0)) * v; x = x0 + (x1 - x0) * u
        if tie: q = math.exp(-((h - tie[1]) / .55) ** 2) if h > tie[1] else 1 - .45 * (tie[1] - h) / max(.1, tie[1] - h0); x = x + (tie[0] - x) * .78 * q
        return (x, z + deep * math.sin(u * folds * 2 * math.pi) * (.5 + .5 * v) + .02 * math.sin(v * 9 + u * 5), h)
    grid('a', mat, f, n, m, col, .10, tint=lambda i, j: tuple(c * (.72 + .5 * (.5 + .5 * math.sin((i / n) * folds * 2 * math.pi + .6))) for c in col))
def disc(x, z, h, r, col, out=1, mat='plain', n=18): face('a', mat, [(x + r * math.cos(2 * math.pi * i / n), z, h + r * math.sin(2 * math.pi * i / n)) for i in range(n)][::out], col)
def papers(n, x0, z0, x1, z1, h, s=.11):
    for _ in range(n):
        x, z, a = R.uniform(x0, x1), R.uniform(z0, z1), R.uniform(0, 3.14); c, e = math.cos(a), math.sin(a); h += .002
        face('a', 'plain', [(x + (i * s * c - j * s * 1.35 * e), z + (i * s * e + j * s * 1.35 * c), h) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))], tone(PAPER, .12))
def rubbish(n, x0, z0, x1, z1, r=.07, col=PLAST):
    for _ in range(n):
        x, z, q = R.uniform(x0, x1), R.uniform(z0, z1), r * R.uniform(.4, 1.5); c = tone(col, .15); P = [(x + i * q * R.uniform(.6, 1.1), z + j * q * R.uniform(.6, 1.1), q * R.uniform(.5, 1.1) * k) for k in (0, 1) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for f in ((4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): face('a', 'plain', [P[i] for i in f], c)
def scroll(x, z, h, r, col, mat='wood'): torus('a', mat, (x, z, h), r * .62, r * .38, col, 1, 14, 6)
def pilaster(x, w, h0, h1, z, col, cap, grooves=3):
    box('a', 'plain', x - w / 2 - .06, z - .05, h0, x + w / 2 + .06, z + .17, h0 + .30, tone(col, .03)); box('a', 'plain', x - w / 2, z - .05, h0 + .30, x + w / 2, z + .12, h1 - .45, col, .04)
    for i in range(grooves): a = x - w / 2 + w * (i + .5) / grooves; box('a', 'plain', a - w * .07, z + .1, h0 + .42, a + w * .07, z + .125, h1 - .55, tuple(c * .45 for c in col), .03)
    for i, (a, b) in enumerate(((.02, .07), (.05, .22), (.09, .09))): h = h1 - .45 + (0, .07, .29)[i]; box('a', 'brass' if i < 2 else 'plain', x - w / 2 - a, z - .05, h, x + w / 2 + a, z + .12 + a, h + b, cap if i < 2 else col, .05)
    for s in (-1, 1): torus('a', 'brass', (x + s * (w / 2 - .02), z + .17, h1 - .26), .075, .035, cap, 1, 12, 6)

# ---------------------------------------------------------------- walls of a hall, seven metres high, in lengths of four. They stand in front of the rear walls
def cornice(h, z, col, gold):
    for i, (d, t) in enumerate(((.10, .10), (.20, .08), (.16, .14), (.30, .10), (.38, .12))): box('a', 'plain', -2, -.5, h, 2, z + d, h + t, col if i != 2 else gold, .03); h += t
    for i in range(16): x = -2 + .25 * i; box('a', 'plain', x + .05, z + .1, h - .30, x + .17, z + .30, h - .20, col, .05)
def wall_k(kind):
    """the Kantorei: cream and gold, red damask, a box on every second length"""
    def b():
        z = -.30; box('a', 'plain', -2, -.5, 0, 2, z, 6.35, CREAM, .02); box('a', 'wood', -2, z - .02, 0, 2, z + .07, .36, OAKD); bar(-2, 2, .36, z, GOLDD, .05, .09)
        for x0, x1 in ((-1.66, 1.66),):
            framed(x0, x1, .52, 2.45, z, GOLD, .06, .05, 'brass', VELVD if kind != 'c' else (.10, .03, .025)); 
            for i in range(7):
                for j in range(4): disc(x0 + .28 + .46 * i + (.23 if j % 2 else 0) * (1 if i < 6 else 0), z + .016, .80 + .44 * j, .07, tone((.17, .03, .03), .1))
        bar(-2, 2, 2.62, z, GOLD, .07, .10, 'brass'); pilaster(-2 + .0, .44, 0, 6.35, z, CREAM, GOLD); pilaster(2, .44, 0, 6.35, z, CREAM, GOLD)
        if kind == 'a':                                                                                          # a box: dark inside, its curtains, its bulging front
            box('a', 'plain', -1.4, z - .01, 3.05, 1.4, z + .012, 5.55, (.012, .010, .010)); framed(-1.5, 1.5, 3.0, 5.65, z, GOLD, .10, .12, 'brass')
            cloth(-1.42, -.35, 3.2, 5.55, z + .10, VELV, 4, .05, .02, (-1.30, 4.1)); cloth(.35, 1.42, 3.2, 5.55, z + .10, VELV, 4, .05, .05, (1.30, 4.1)); cloth(-1.42, 1.42, 5.15, 5.55, z + .17, VELV, 9, .04, .2)
            g = lambda u, v: (-1.62 + 3.24 * u, z + .06 + .62 * math.sin(math.pi * u) ** .5 * (1 - .32 * v ** 2), 3.86 - .92 * v); grid('a', 'plain', g, 24, 6, CREAM, .03); face('a', 'plain', [(-1.62 + 3.24 * i / 24, z + .06 + .62 * math.sin(math.pi * i / 24) ** .5, 3.86) for i in range(25)] + [(1.62, z, 3.86), (-1.62, z, 3.86)], VELV)
            for v, t in ((0, .045), (.52, .018), (.98, .035)): pipe('a', 'brass', [g(.02 + .96 * i / 20, v) for i in range(21)], t, GOLD, 7)
            for i in range(5): p = g(.14 + .18 * i, .30); torus('a', 'brass', (p[0], p[1] + .03, p[2]), .11, .022, GOLD, 1, 14, 5)
            for s in (-.9, .9): pipe('a', 'brass', [(s, z + .05, 2.95), (s, z + .34, 2.72), (s, z + .08, 2.66)], [.06, .05, .03], GOLD, 7)
            p = g(.5, .1); pipe('a', 'brass', [(0, p[1], 3.5), (0, p[1] + .16, 3.46), (0, p[1] + .18, 3.6)], .018, GOLD, 6); ball((0, p[1] + .18, 3.70), .085, (.9, .6, .25), mat='glow')
        else:                                                                                                    # a blind arch with a mask, and on the third kind the plaster is down
            A = [(-1.2, 3.05)] + [(1.2 * math.cos(math.pi * (1 - i / 14)), 4.55 + 1.1 * math.sin(math.pi * i / 14)) for i in range(15)] + [(1.2, 3.05)]
            face('a', 'plain', [(x, z + .01, h) for x, h in A], (.30, .24, .17) if kind == 'b' else (.16, .13, .10)); pipe('a', 'brass', [(x, z + .03, h) for x, h in A] + [(-1.2, z + .03, 3.05)], .05, GOLD, 7)
            if kind == 'b':
                for i in range(9): a = math.pi * (i + .5) / 9; beam('a', 'brass', (.22 * math.cos(a), z + .03, 4.45 + .22 * math.sin(a)), (.95 * math.cos(a), z + .03, 4.45 + .95 * math.sin(a)), .05, .03, GOLD)
                ball((0, z + .04, 4.42), .25, CREAM, 14, 10, (1, .6, 1.2)); [ball((s * .09, z + .19, 4.48), .032, (.05, .04, .03)) for s in (-1, 1)]; ball((0, z + .18, 4.31), .07, (.05, .03, .03), squash=(1, .5, 1.1))      # it sings
                for i in range(5): x = -.72 + .36 * i; pipe('a', 'plain', [(x, z + .06, 3.1), (x, z + .06, 3.85 - .1 * abs(i - 2))], .07, tone(CREAM, .05), 9)
            else:
                for r_ in range(15):
                    for q in range(8):
                        x = -1.05 + .28 * q + (.14 if r_ % 2 else 0); h = 3.0 + .17 * r_
                        if (x / 1.15) ** 2 + ((h - 4.2) / 1.35) ** 2 < 1 + R.uniform(-.25, .1): box('a', 'plain', x, z, h, x + .265, z + .03, h + .15, (.22, .09, .055), .22)
                rubbish(40, -1.7, z + .2, 1.7, .28, .07, CREAM); rubbish(12, -1.2, z + .2, 1.2, .2, .10, (.22, .09, .055))
        cornice(6.35, z, CREAM, GOLD)
    return b
def wall_c(kind):
    """the House: oak to the height of two men, tall blind windows above it, drapes, lamps; it has stood in water up to the knee"""
    def b():
        z = -.30; box('a', 'plain', -2, -.5, 0, 2, z, 6.35, (.27, .29, .25), .02); box('a', 'wood', -2, z - .02, 0, 2, z + .05, 2.95, OAKD)
        for i in range(4): x = -1.72 + .88 * i; framed(x, x + .78, .62, 2.05, z + .05, OAK, .07, .045, 'wood', OAKD, 'wood'); framed(x, x + .78, 2.15, 2.72, z + .05, OAK, .06, .04, 'wood', OAKD, 'wood'); torus('a', 'wood', (x + .39, z + .10, 2.43), .13, .025, OAK, 1, 12, 5)
        box('a', 'wood', -2, z, 0, 2, z + .12, .46, OAKD); bar(-2, 2, 2.86, z + .04, OAK, .12, .13, 'wood'); box('a', 'plain', -2, z, 0, 2, z + .135, .30, (.04, .045, .03), .1)
        pilaster(-2, .40, 2.98, 6.35, z, (.33, .33, .28), GOLDD); pilaster(2, .40, 2.98, 6.35, z, (.33, .33, .28), GOLDD); box('a', 'wood', -1.995, z, .004, -1.78, z + .17, 2.975, OAK); box('a', 'wood', 1.78, z, .004, 1.995, z + .17, 2.975, OAK)
        if kind == 'a':                                                                                          # a window that looks at earth; green drapes
            box('a', 'plain', -.95, z - .01, 3.2, .95, z + .01, 6.0, (.018, .020, .018)); [box('a', 'plain', x - .03, z, 3.2, x + .03, z + .04, 6.0, (.34, .34, .29)) for x in (-.95, -.32, .32, .95)]; [box('a', 'plain', -.95, z, h - .03, .95, z + .035, h + .03, (.34, .34, .29)) for h in (3.2, 3.9, 4.6, 5.3, 6.0)]
            G_ = (.035, .085, .060); pipe('a', 'brass', [(-1.6, z + .2, 6.12), (1.6, z + .2, 6.12)], .035, GOLDD, 7); cloth(-1.55, -.55, 3.1, 6.1, z + .2, G_, 5, .07, .10, (-1.42, 4.2)); cloth(.55, 1.55, 3.1, 6.1, z + .2, G_, 5, .07, .30, (1.42, 4.2) if R.random() < 2 else None)
        elif kind == 'b':                                                                                        # the seal of the House: a ring of thirty spokes round an open hand
            framed(-1.3, 1.3, 3.2, 6.0, z, GOLDD, .08, .06, 'brass', (.10, .13, .11)); torus('a', 'brass', (0, z + .07, 4.62), .98, .07, GOLD, 1, 40, 8); torus('a', 'brass', (0, z + .07, 4.62), .52, .035, GOLD, 1, 30, 6)
            for i in range(30): a = 2 * math.pi * i / 30; beam('a', 'brass', (.54 * math.cos(a), z + .05, 4.62 + .54 * math.sin(a)), (.94 * math.cos(a), z + .05, 4.62 + .94 * math.sin(a)), .045, .03, GOLD if i not in (7, 8, 9, 21) else GOLDD)
            box('a', 'brass', -.15, z, 4.30, .15, z + .07, 4.60, GOLD); [pipe('a', 'brass', [(x, z + .05, 4.58), (x * 1.25, z + .05, 4.58 + l)], .034, GOLD, 7) for x, l in ((-.12, .24), (-.04, .30), (.04, .29), (.12, .23))]; pipe('a', 'brass', [(.15, z + .05, 4.40), (.28, z + .05, 4.55)], .035, GOLD, 7)
        else:                                                                                                    # a row of portraits, one face cut out of each
            for i, (x, h, w, g) in enumerate(((-1.25, 3.5, .78, 1.0), (-.38, 3.5, .78, 1.0), (.50, 3.38, .78, 1.0), (-1.25, 4.9, .78, 1.0), (.50, 4.9, .78, 1.0))):
                framed(x, x + w, h, h + 1.15, z + .02, GOLD if i != 3 else GOLDD, .08, .06, 'brass', (.055, .045, .035)); box('a', 'plain', x + .2, z + .02, h + .1, x + w - .2, z + .03, h + .52, tone((.05, .06, .07), .2)); box('a', 'plain', x + .31, z + .02, h + .5, x + w - .31, z + .034, h + .74, (.30, .22, .16)); ball((x + w / 2, z + .02, h + .80), .135, (.012, .012, .012), squash=(1, .15, 1.15))
            box('a', 'plain', -.34, z, 4.95, .36, z + .012, 6.0, (.34, .36, .31))
        for s in (-1, 1): pipe('a', 'brass', [(s * 1.89, z + .18, 2.10), (s * 1.89, z + .34, 2.06), (s * 1.89, z + .36, 2.20)], .016, GOLDD, 6); ball((s * 1.89, z + .36, 2.28), .085, (.9, .6, .25), mat='glow' if kind != 'c' or s < 0 else 'glass')
        cornice(6.35, z, (.33, .33, .28), GOLDD)
    return b
for k in 'abc': piece('bo_kwall_' + k, wall_k(k), BOTH, WARM if k == 'a' else None)
for k in 'abc': piece('bo_cwall_' + k, wall_c(k), BOTH, WARM)
def column(c, gold, band):
    def b():
        box('a', 'plain', -.52, -.52, 0, .52, .52, .22, MARB); pipe('a', 'plain', [(0, 0, .22), (0, 0, .30), (0, 0, .40), (0, 0, .44)], [.50, .50, .42, .40], c, 24)
        n = 20; rr = lambda h: .37 - .05 * (h - .44) / 5.0
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; am = (a0 + a1) / 2
            for k in range(6):
                h0, h1 = .44 + 5.0 * k / 6, .44 + 5.0 * (k + 1) / 6; P = lambda a, h, q=1.0: (rr(h) * q * math.cos(a), rr(h) * q * math.sin(a), h); col = tone(c, .05)
                face('a', 'plain', [P(a0, h0), P(am, h0, .90), P(am, h1, .90), P(a0, h1)], col); face('a', 'plain', [P(am, h0, .90), P(a1, h0), P(a1, h1), P(am, h1, .90)], col)
        pipe('a', 'brass', [(0, 0, 5.44), (0, 0, 5.52), (0, 0, 5.60), (0, 0, 5.95)], [.34, .40, .36, .50], gold, 20); box('a', 'plain', -.56, -.56, 5.95, .56, .56, 6.12, MARB); box('a', 'plain', -.62, -.62, 6.12, .62, .62, 6.30, MARB)
        for i in range(8): a = 2 * math.pi * i / 8; pipe('a', 'brass', [(.36 * math.cos(a), .36 * math.sin(a), 5.58), (.47 * math.cos(a), .47 * math.sin(a), 5.80), (.56 * math.cos(a), .56 * math.sin(a), 5.78)], [.07, .05, .03], gold, 6)
        if band: pipe('a', 'plain', [(0, 0, .44), (0, 0, .62)], .375, (.05, .055, .035), 20)
    return b
piece('bo_column_k', column(CREAM, GOLD, False)); piece('bo_column_c', column((.20, .24, .21), GOLDD, True))

# ---------------------------------------------------------------- the House
def chair():
    """the Chair: two steps, a seat for somebody large, pillars, a canopy with the seal"""
    box('a', 'wood', -1.5, -1.0, 0, 1.5, 1.0, .17, OAKD); box('a', 'wood', -1.15, -.95, .17, 1.15, .70, .34, OAK); box('a', 'plain', -.62, -.3, .342, .62, .705, .352, VELV); box('a', 'plain', -.62, .70, .17, .62, .712, .345, VELV); box('a', 'plain', -.62, .70, .172, .62, 1.005, .182, VELV); box('a', 'plain', -.62, 1.0, 0, .62, 1.012, .182, VELV)
    z0 = -.62; box('a', 'wood', -.62, z0, .34, .62, .22, .80, OAK); framed(-.58, .58, .40, .76, .22, OAKD, .06, .03, 'wood'); grid('a', 'plain', lambda u, v: (-.56 + 1.12 * u, z0 + .10 + .74 * v, .82 + .09 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .4), 10, 8, LEATH, .06)
    box('a', 'wood', -.74, z0 - .12, .34, .74, z0 + .02, 3.15, OAKD)
    grid('a', 'plain', lambda u, v: (-.52 + 1.04 * u, z0 + .03 + .07 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .4 - .02 * (abs(math.sin(u * 5 * math.pi)) < .2), .95 + 1.45 * v), 15, 15, LEATH, .06)
    for i in range(5):
        for j in range(6): ball((-.42 + .21 * i, z0 + .10, 1.08 + .24 * j), .018, GOLD, 8, 6, mat='brass')
    framed(-.60, .60, .88, 2.50, z0 + .02, OAK, .09, .06, 'wood')
    torus('a', 'brass', (0, z0 + .06, 2.82), .22, .03, GOLD, 1, 24, 6); [beam('a', 'brass', (.05 * math.cos(a), z0 + .05, 2.82 + .05 * math.sin(a)), (.21 * math.cos(a), z0 + .05, 2.82 + .21 * math.sin(a)), .018, .02, GOLD) for a in [2 * math.pi * i / 14 for i in range(14)]]
    for s in (-1, 1):
        box('a', 'wood', s * .66 - .07, z0, .34, s * .66 + .07, .26, 1.10, OAK); pipe('a', 'wood', [(s * .66, z0 + .05, 1.13), (s * .66, .24, 1.15), (s * .66, .36, 1.08), (s * .66, .36, .98)], [.075, .08, .085, .05], OAK, 9); scroll(s * .66, .32, 1.03, .11, OAK)
        for k in range(3): pipe('a', 'wood', [(s * .84 + .055 * math.cos(6.28 * (q / 9 + k / 3)), .30 + .055 * math.sin(6.28 * (q / 9 + k / 3)), .46 + 2.52 * q / 26) for q in range(27)], .045, OAK, 7)      # twisted pillars
        box('a', 'wood', s * .84 - .13, .17, .34, s * .84 + .13, .43, .48, OAKD); box('a', 'wood', s * .84 - .12, .18, 2.96, s * .84 + .12, .42, 3.15, OAKD); ball((s * .96, .34, 3.98), .10, GOLD, 10, 8, (1, 1, 1.3), 'brass'); pipe('a', 'brass', [(s * .96, .34, 3.72), (s * .96, .34, 3.92)], [.10, .03], GOLD, 9)
    box('a', 'wood', -1.05, z0 - .14, 3.15, 1.05, .46, 3.32, OAK); box('a', 'wood', -1.12, z0 - .14, 3.32, 1.12, .54, 3.44, OAKD); bar(-1.14, 1.14, 3.44, .50, GOLD, .05, .06, 'brass')
    cloth(-1.02, 1.02, 2.78, 3.16, .43, VELV, 9, .035, .25, None, 54, 5); [cloth(s * .98 - .1, s * .98 + .1, 1.3, 3.15, z0 + .14, VELV, 2, .05, .15, None, 12, 8) for s in (-1, 1)]
    P = [(-1.05, 3.49), (1.05, 3.49), (.62, 3.86), (.26, 4.02), (0, 4.34), (-.26, 4.02), (-.62, 3.86)]                       # the top: a broken pediment
    face('a', 'wood', [(x, .46, h) for x, h in P], OAK, [(x / 2, h / 2) for x, h in P]); pipe('a', 'brass', [(x, .47, h) for x, h in (P[1:] + P[:1])], .035, GOLD, 7)
    [face('a', 'wood', [(P[i][0], .46, P[i][1]), (P[(i + 1) % 7][0], .46, P[(i + 1) % 7][1]), (P[(i + 1) % 7][0], .20, P[(i + 1) % 7][1]), (P[i][0], .20, P[i][1])], OAKD) for i in range(1, 7)]; torus('a', 'brass', (0, .50, 3.80), .17, .032, GOLD, 1, 20, 6); ball((0, .5, 3.80), .07, GOLD, mat='brass')
piece('bo_chair', chair, BOTH)
def benchh(front, damage=0):
    """three metres of the benches of the House: green leather, oak, a brass plate for every member. front 1: one sees the seats, -1: one sees the backs"""
    def b():
        f = front; Z = lambda z0, z1: (min(f * z0, f * z1), max(f * z0, f * z1)); B = lambda x0, z0, h0, x1, z1, h1, c, m='wood', k=.07: box('a', m, x0, Z(z0, z1)[0], h0, x1, Z(z0, z1)[1], h1, c, k)
        B(-1.42, -.28, 0, 1.42, .30, .34, OAKD); B(-1.44, -.36, 0, 1.44, -.27, 1.08, OAK); B(-1.46, -.42, 1.06, 1.46, -.22, 1.13, OAKD)
        for i in range(4):
            x = -1.38 + .69 * i; c = tone(LEATH, .12)
            if not (damage and i == 1): grid('a', 'plain', lambda u, v: (x + .01 + .67 * u, f * (-.24 + .56 * v), .35 + .12 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .35), 8, 6, c, .05)
            else: B(x + .05, -.2, .34, x + .64, .26, .36, (.30, .26, .18), 'plain')
            grid('a', 'plain', lambda u, v: (x + .01 + .67 * u, f * (-.265 + .07 * (math.sin(math.pi * u) * math.sin(math.pi * v)) ** .4), .46 + .56 * v), 8, 5, c, .05)
            B(x + .04, -.375, .42, x + .65, -.36, .96, OAKD); B(x + .25, -.385, .76, x + .44, -.37, .83, GOLD, 'brass')
        for s in (-1, 1): B(s * 1.44 - .05, -.42, 0, s * 1.44 + .05, .34, .70, OAK); B(s * 1.44 - .05, -.42, .70, s * 1.44 + .05, -.18, 1.16, OAK); scroll(s * 1.44, f * .22, .68, .12, OAK)
        if damage: papers(4, -1.2, -.2, 1.2, .25, .47); papers(5, -1.3, f * .35, 1.3, f * .48, .01)
        else: papers(1, -.9, -.1, .9, .2, .475)
    return b
for a, q in (('f', 1), ('b', -1)):
    for i, k in enumerate('ab'): piece('bo_bench_%s%s' % (a, k), benchh(q, i), BOTH)
def tablehouse():
    """the Table of the House: two boxes, the mace on its cushions, books, the lamps with green shades"""
    for s in (-1, 1):
        box('a', 'wood', s * 1.55 - .28, -.62, 0, s * 1.55 + .28, .62, .74, OAKD); framed(s * 1.55 - .22, s * 1.55 + .22, .12, .66, .62, OAK, .05, .03, 'wood'); [box('a', 'wood', s * 1.83 - .01 if s > 0 else s * 1.83 - .03, -.5, .12, s * 1.83 + .03 if s > 0 else s * 1.83 + .01, .5, .66, OAK)]
    box('a', 'wood', -1.3, -.06, .25, 1.3, .06, .36, OAK); box('a', 'wood', -2.0, -.80, .74, 2.0, .80, .84, OAK); box('a', 'plain', -1.88, -.68, .84, 1.88, .68, .848, (.05, .11, .075))
    for s in (-1, 1): box('a', 'wood', s * 1.25 - .26, -.18, .85, s * 1.25 + .26, .18, 1.08, OAKD); box('a', 'brass', s * 1.25 - .27, .18, .95, s * 1.25 + .27, .19, .99, GOLD); box('a', 'brass', s * 1.25 - .04, .18, .90, s * 1.25 + .04, .20, 1.02, GOLD)
    for x in (-.45, .45): box('a', 'plain', x - .12, .25, .85, x + .12, .50, .93, VELV)
    pipe('a', 'brass', [(-.95, .38, .99), (-.9, .38, .99), (.62, .38, .99), (.66, .38, .99), (.78, .38, .99), (.98, .38, .99), (1.02, .38, .99)], [.05, .028, .030, .06, .11, .10, .02], GOLD, 12); [torus('a', 'brass', (x, .38, .99), .04, .018, GOLD, 0, 12, 5) for x in (-.5, 0, .4)]; [pipe('a', 'brass', [(.80 + .05 * (i % 2), .38 + .12 * math.cos(i * 1.05), .99 + .12 * math.sin(i * 1.05)), (1.06, .38 + .09 * math.cos(i * 1.05), .99 + .09 * math.sin(i * 1.05))], .012, GOLD, 5) for i in range(6)]
    for x, z, n in ((-.6, -.35, 4), (.25, -.42, 3), (1.7, .3, 3)):
        h = .85
        for i in range(n): t = R.uniform(.04, .07); box('a', 'plain', x - .15 + R.uniform(-.02, .02), z - .11, h, x + .15, z + .11 + R.uniform(-.02, .02), h + t, R.choice(((.16, .04, .03), (.05, .08, .07), (.20, .14, .06)))); h += t
    for s in (-1, 1): pipe('a', 'brass', [(s * .05 - .1 + s * .72, -.5, .85), (s * .05 - .1 + s * .72, -.5, .88), (s * .05 - .1 + s * .72, -.5, 1.20)], [.09, .07, .015], GOLD, 10); x = s * .05 - .1 + s * .72; pipe('a', 'glow', [(x, -.5, 1.18), (x, -.5, 1.24)], [.10, .05], (.9, .6, .25), 10); pipe('a', 'plain', [(x - .17, -.5, 1.27), (x + .17, -.5, 1.27)], .085, (.03, .17, .09), 12)
    papers(16, -1.7, -.55, 1.7, .6, .85); pipe('a', 'glass', [(1.0, -.3, .85), (1.0, -.3, .98), (1.0, -.3, 1.02), (1.0, -.3, 1.10)], [.07, .08, .03, .045], (.20, .26, .20), 12)
piece('bo_table', tablehouse, BOTH, WARM)
def rail():
    for x in (-.95, .95): pipe('a', 'brass', [(x, 0, 0), (x, 0, .03), (x, 0, .07), (x, 0, .95)], [.16, .15, .04, .028], GOLDD, 12); ball((x, 0, 1.0), .055, GOLD, mat='brass')
    for h, r in ((.93, .025), (.5, .016)): pipe('a', 'brass', [(-.95, 0, h), (.95, 0, h)], r, GOLDD, 8)
piece('bo_rail', rail, BOTH)
def candelabra():
    pipe('a', 'brass', [(0, 0, 0), (0, 0, .05), (0, 0, .12), (0, 0, .20), (0, 0, .9), (0, 0, .98), (0, 0, 1.06), (0, 0, 1.7)], [.26, .24, .08, .05, .03, .07, .03, .025], GOLDD, 14)
    for i in range(7):
        a = 2 * math.pi * i / 6; r = .30 if i < 6 else 0; x, z = r * math.cos(a), r * math.sin(a); h = 1.55 if i < 6 else 1.72
        if i < 6: pipe('a', 'brass', [(0, 0, 1.38), (x * .5, z * .5, 1.28), (x, z, 1.36), (x, z, h)], .013, GOLDD, 6)
        pipe('a', 'brass', [(x, z, h), (x, z, h + .03)], [.03, .06], GOLDD, 9); pipe('a', 'plain', [(x, z, h + .03), (x, z, h + .17)], .018, (.6, .56, .44), 7); pipe('a', 'glow', [(x, z, h + .17), (x, z, h + .21), (x, z, h + .27)], [.012, .024, .003], (.9, .6, .25), 7)
piece('bo_candelabra', candelabra, glow=WARM)
def fallen_light(c1):
    """a chandelier that has come down: bent rings, arms, strings of glass"""
    def b():
        T = lambda x, z, h: (x + .22 * h, z, h * .9 + .16 * x + .14)
        for r, h in ((1.15, .10), (.78, .42), (.42, .74)): pipe('a', 'brass', [T(r * math.cos(a), r * math.sin(a) * (1 - .10 * math.sin(a * 2)), h + .04 * math.sin(3 * a)) for a in [2 * math.pi * i / 36 for i in range(37)]], .035, c1, 7)
        pipe('a', 'brass', [T(0, 0, .0), T(0, 0, .5), T(.0, 0, 1.0), T(.05, 0, 1.25)], [.10, .16, .07, .03], c1, 10); P = T(.05, 0, 1.25); pipe('a', 'steel', [P, (P[0] + .4, P[1] + .1, .75), (P[0] + .7, P[1] - .2, .10), (P[0] + .9, P[1] + .35, .03)], .018, IRON, 5)
        for i in range(12):
            a = 2 * math.pi * i / 12; p, q = T(.12 * math.cos(a), .12 * math.sin(a), .35), T(1.15 * math.cos(a), 1.15 * math.sin(a), .12); pipe('a', 'brass', [p, ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2, max(.1, min(p[2], q[2]) - .05)), q], .018, c1, 6); pipe('a', 'plain', [q, (q[0], q[1], q[2] + .16)], .02, (.55, .50, .40), 6)
            for r0, r1, h0, h1 in ((1.15, .78, .10, .42), (.78, .42, .42, .74)):
                for k in range(3):
                    b0 = a + k * .17
                    for t in range(7): q_ = t / 6; r = r0 + (r1 - r0) * q_; h = h0 + (h1 - h0) * q_ - .10 * math.sin(math.pi * q_); w = T(r * math.cos(b0), r * math.sin(b0), h); ball((w[0], w[1], max(.03, w[2])), .024, (.55, .60, .56), 6, 5, mat='glass')
        for _ in range(150): a, r = R.uniform(0, 6.28), 1.45 * math.sqrt(R.random()); q = R.uniform(.012, .04); x, z = r * math.cos(a), r * math.sin(a); face('a', 'glass', [(x, z, .012), (x + q, z + q * R.uniform(-.6, .9), .012 + q * .5), (x - q * .4, z + q, .012 + q * R.random())], tone((.46, .52, .48), .25))
        rubbish(26, -1.3, -1.3, 1.3, 1.3, .06, CREAM)
    return b
piece('bo_chandelier', fallen_light(GOLDD))

# ---------------------------------------------------------------- the concert hall
def headset(x, z, h, s=1.0): pipe('a', 'plain', [(x + .085 * s * math.cos(a), z, h + .02 + .10 * s * math.sin(a)) for a in [math.pi * i / 8 for i in range(9)]], .009, INK, 5); [pipe('a', 'plain', [(x + k * .085 * s - .018, z, h + .02), (x + k * .085 * s + .018, z, h + .02)], .038 * s, INK, 9) for k in (-1, 1)]
def stalls(kind):
    """five seats of the stalls, seen from behind: everybody has put a coat there, a hat, and the headset on top of it"""
    COATS = ((.08, .09, .12), (.20, .16, .11), (.05, .05, .05), (.16, .06, .05), (.12, .14, .10), (.26, .24, .20))
    def b():
        for i in range(6): x = -1.5 + .6 * i; box('a', 'steel', x - .025, -.30, 0, x + .025, .22, .58, IRON); box('a', 'wood', x - .04, -.32, .58, x + .04, .16, .63, OAKD)
        for i in range(5):
            x = -1.2 + .6 * i; gone = kind == 'c' and i in (1, 2); up = R.random() < .35 or kind == 'b' and i == 3
            if gone: rubbish(5, x - .2, -.2, x + .2, .2, .05, OAKD); continue
            lean = lambda h: .20 + .14 * (h - .30)                                                               # the back leans to the viewer
            grid('a', 'wood', lambda u, v: (x - .26 + .52 * u, lean(.30 + .72 * v) + .03 - .05 * (2 * u - 1) ** 2, .30 + .72 * v - .06 * (2 * u - 1) ** 2 * v), 6, 6, OAK, .05); grid('a', 'plain', lambda u, v: (x - .26 + .52 * u, lean(.30 + .74 * v) - .07 - .05 * (2 * u - 1) ** 2, .30 + .74 * v - .06 * (2 * u - 1) ** 2 * v), 6, 6, VELV, .07)
            pipe('a', 'plain', [(x - .26 + .52 * u / 6, lean(1.0) - .02 - .05 * (2 * u / 6 - 1) ** 2, 1.035 - .06 * (2 * u / 6 - 1) ** 2) for u in range(7)], .055, VELV, 8); box('a', 'brass', x - .05, lean(.90) + .035, .88, x + .05, lean(.9) + .045, .93, GOLD)
            if up: box('a', 'plain', x - .25, -.02, .44, x + .25, .10, .92, VELV)
            else: box('a', 'plain', x - .25, -.34, .40, x + .25, .14, .50, VELV)
            if kind == 'c' or (kind == 'b' and i in (0, 3)): continue
            c = COATS[R.randrange(6)]; hang = R.uniform(.35, .55)                                                  # the coat over the back, its collar up, then the hat and the headset
            grid('a', 'plain', lambda u, v: (x - .24 + .48 * u + .03 * math.sin(v * 5 + i), (lean(1.05 - hang * v) + .075 + .018 * math.sin(u * 15)) if v > .12 else lean(1.0) - .10 + .17 * v / .12, 1.10 - hang * v + (.03 * math.sin(u * 9 + i) if v > .8 else 0)), 12, 8, c, .12)
            if R.random() < .6: pipe('a', 'plain', [(x, lean(1.0) - .04, 1.11), (x, lean(1.0) - .04, 1.13), (x, lean(1.0) - .04, 1.135), (x, lean(1.0) - .04, 1.24)], [.17, .165, .10, .085], tone(c, .3), 14)
            headset(x + R.uniform(-.05, .05), lean(1.0) + .04, 1.14 if R.random() < .5 else 1.23); pipe('a', 'plain', [(x + .08, lean(1.0) + .05, 1.12), (x + .11, lean(.8) + .12, .8), (x + .05, lean(.5) + .10, .35), (x + .2, .36, .02), (x + .5, .40, .015)], .007, INK, 4)
    return b
for k in 'abc': piece('bo_stalls_' + k, stalls(k))
def organ():
    """the organ: five towers of pipes, flats between them, the loudspeakers of the field unit screwed to its front, wires everywhere"""
    Z = -.55; box('a', 'wood', -5, -1, 0, 5, Z + .05, 2.3, OAKD)
    for i in range(10): framed(-4.85 + .98 * i, -3.97 + .98 * i, .35, 1.95, Z + .05, OAK, .08, .05, 'wood', OAKD, 'wood')
    box('a', 'wood', -5.1, -1, 2.3, 5.1, Z + .32, 2.48, OAK); bar(-5.12, 5.12, 2.48, Z + .28, GOLD, .07, .08, 'brass'); box('a', 'plain', -4.9, -.95, 2.5, 4.9, Z - .12, 4.45, (.015, .013, .012)); [box('a', 'wood', x - w, -.95, 2.5, x + w, Z - .05, t_, OAKD) for x, w, t_ in ((-4.35, .62, 5.95), (-2.15, .52, 5.05), (0, .78, 7.05), (2.15, .52, 5.05), (4.35, .62, 5.95))]
    def rohr(x, z, h0, h1, r, c=None, bent=0):
        c = tone(c or TIN, .10); pipe('a', 'brass', [(x, z, h0), (x, z, h0 + .32), (x + bent * .3, z + abs(bent) * .1, (h0 + h1) / 2), (x + bent, z + abs(bent) * .4, h1)], [r * .35, r, r, r], c, 12); box('a', 'plain', x - r * .6, z + r * .80, h0 + .36, x + r * .6, z + r * 1.02, h0 + .36 + r * .7, (.02, .02, .02)); box('a', 'brass', x - r * .7, z + r * .9, h0 + .30, x + r * .7, z + r * 1.06, h0 + .36, c)
    for x, w, top, n in ((-4.35, .62, 5.9, 5), (-2.15, .52, 5.0, 5), (0, .78, 7.0, 7), (2.15, .52, 5.0, 5), (4.35, .62, 5.9, 5)):
        for i in range(n): a = math.pi * (i + .5) / n; d = 1 - .10 * abs(math.cos(a)); rohr(x - w * .86 * math.cos(a), Z + .05 + w * .62 * math.sin(a), 2.56, 2.56 + (top - 2.95) * d, w * .17 if n == 5 else w * .135, None if R.random() < .85 else (.20, .20, .17), 0 if not (x == 2.15 and i == 3) else .35)
        for h, q in ((2.5, .05), (top - .28, 0), (top - .16, .08), (top, .16)): P = [(x - (w + q) * math.cos(math.pi * i / 12), Z + (w * .78 + q) * math.sin(math.pi * i / 12)) for i in range(13)]; face('a', 'wood', [(a, b, h + .12) for a, b in P], OAK); [face('a', 'wood' if q != .08 else 'brass', [(*P[i], h), (*P[i + 1], h), (*P[i + 1], h + .12), (*P[i], h + .12)], OAK if q != .08 else GOLD) for i in range(12)]
        cloth_ = [(x - w * math.cos(math.pi * i / 16), Z + w * .80 * math.sin(math.pi * i / 16)) for i in range(17)]
        for i in range(16): l = .20 + .16 * abs(math.sin(i * 1.7)); face('a', 'brass', [(*cloth_[i], top - .28), (*cloth_[i + 1], top - .28), ((cloth_[i][0] + cloth_[i + 1][0]) / 2, (cloth_[i][1] + cloth_[i + 1][1]) / 2, top - .28 - l)], GOLD)      # carved leaves over the pipe tops
        ball((x, Z + .2, top + .30), .15 if w < .7 else .22, GOLD, 12, 9, (1, 1, 1.25), 'brass')
    for x0, x1, top in ((-3.68, -2.72, 4.5), (-1.58, -.84, 5.0), (.84, 1.58, 5.0), (2.72, 3.68, 4.5)):
        n = 8; s = 1 if x0 < 0 else -1
        for i in range(n): q = i / (n - 1); q = q if s > 0 else 1 - q; rohr(x0 + (x1 - x0) * (i + .5) / n, Z + .05, 2.56, 2.56 + (top - 2.7) * (.55 + .4 * (q if abs(x0) < 2 else 1 - q)), .052, None if R.random() < .8 else (.18, .18, .15))
        box('a', 'wood', x0 - .05, -.95, top, x1 + .05, Z + .18, top + .14, OAK); bar(x0 - .05, x1 + .05, top + .14, Z + .14, GOLD, .05, .07, 'brass')
    for x, h in ((-3.2, 3.55), (-1.2, 2.95), (1.25, 3.3), (3.3, 2.9), (0, 3.9)):                                 # grey horns of the field unit
        pipe('a', 'steel', [(x, Z + .55, h), (x, Z + .62, h), (x, Z + .95, h - .06)], [.06, .07, .26], (.24, .25, .22), 14); pipe('a', 'plain', [(x, Z + .945, h - .058), (x, Z + .955, h - .06)], .22, (.02, .02, .02), 14)
        P = [(x, Z + .5, h)]; [P.append((x + .2 * math.sin(k * 1.3 + x), Z + .42 + .03 * k, max(.05, h - (h / 7) * k))) for k in range(1, 8)]; pipe('a', 'plain', P, .018, INK, 5)
    for k in range(5): h = 2.05 + .09 * k; pipe('a', 'plain', [(-4.9 + 9.8 * i / 20, Z + .14 + .02 * k, h - .25 * math.sin(math.pi * ((i * .31 + k * .2) % 1))) for i in range(21)], .014, INK if k % 2 else (.16, .05, .03), 5)
piece('bo_organ', organ)
def console():
    """where the organist sits: four rows of keys, the stops, the pedals, the bench"""
    box('a', 'wood', -.85, -.62, 0, .85, -.10, 1.25, OAKD); framed(-.7, .7, .1, .62, -.10, OAK, .06, .03, 'wood'); [box('a', 'wood', s * .85 - .06, -.62, 0, s * .85 + .06, .22, 1.10, OAK) for s in (-1, 1)]; box('a', 'wood', -.92, -.66, 1.25, .92, -.18, 1.33, OAK)
    for k in range(4):
        z, h = .16 - .11 * k, .76 + .075 * k; box('a', 'wood', -.62, z - .12, h - .05, .62, z + .02, h, OAKD); box('a', 'plain', -.58, z - .11, h, .58, z + .015, h + .012, (.60, .56, .44)); [box('a', 'plain', -.56 + .0245 * i, z - .11, h + .012, -.548 + .0245 * i, z - .035, h + .024, INK) for i in range(46) if i % 7 not in (2, 6)]
    for s in (-1, 1):
        for i in range(4):
            for j in range(3): pipe('a', 'plain', [(s * (.66 + .05 * j), .02 - .02 * j, .78 + .10 * i), (s * (.66 + .05 * j), .09 - .02 * j, .78 + .10 * i)], .018, (.62, .58, .46), 8)
    box('a', 'wood', -.36, -.20, 1.33, .36, -.12, 1.62, OAK); papers(1, -.05, -.1, .05, -.05, 1.34); face('a', 'plain', [(-.28, -.10, 1.35), (.28, -.10, 1.35), (.28, -.14, 1.60), (-.28, -.14, 1.60)], PAPER); [box('a', 'wood', -.60 + .08 * i, -.05, .05, -.55 + .08 * i, .62, .08, OAKD) for i in range(16)]
    box('a', 'wood', -.55, .48, .50, .55, .80, .56, OAK); [box('a', 'wood', s * .5 - .03, .50, 0, s * .5 + .03, .78, .5, OAKD) for s in (-1, 1)]
piece('bo_console', console)
def riser():
    """three steps for a choir. The choir has gone; its shoes stand where it stood"""
    for k in range(3): z0, h = -.9 + .58 * k, .72 - .24 * k; box('a', 'wood', -2, z0, 0, 2, z0 + .60, h, OAKD); beam('a', 'wood', (-2, z0 + .3, h + .012), (2, z0 + .3, h + .012), .60, .025, OAK, k=.1)
    for x in (-1.95, 0, 1.95): pipe('a', 'steel', [(x, -.88, .72), (x, -.88, 1.72)], .022, IRON, 6)
    for h in (1.2, 1.7): pipe('a', 'steel', [(-1.95, -.88, h), (1.95, -.88, h)], .020, IRON, 6)
    for k in range(3):
        for i in range(8):
            if R.random() < .12: continue
            x, z, h = -1.72 + .49 * i + R.uniform(-.03, .03), -.62 + .58 * k + R.uniform(-.04, .04), .735 - .24 * k; c = R.choice((INK, INK, (.10, .05, .03), (.14, .10, .06), (.18, .04, .04)))
            for s in (-1, 1): a = x + s * .065; pipe('a', 'plain', [(a, z - .11, h + .05), (a, z - .04, h + .045), (a + s * .008, z + .07, h + .03), (a + s * .004, z + .14, h + .022)], [.035, .042, .040, .022], c, 8); pipe('a', 'plain', [(a, z - .08, h + .07), (a, z - .075, h + .105)], [.034, .038], c, 8)
piece('bo_riser', riser, BOTH)
def podium():
    box('a', 'wood', -.65, -.65, 0, .65, .65, .28, OAKD); box('a', 'plain', -.6, -.6, .28, .6, .6, .30, VELV); [pipe('a', 'brass', [(x, .6, .3), (x, .6, 1.15)], .022, GOLDD, 7) for x in (-.58, .58)]; pipe('a', 'brass', [(-.58, .6, 1.15), (.58, .6, 1.15)], .028, GOLDD, 8); pipe('a', 'brass', [(-.58, .6, .7), (.58, .6, .7)], .018, GOLDD, 8)
    pipe('a', 'steel', [(0, -.42, .3), (0, -.42, 1.15)], .025, IRON, 7); face('a', 'wood', [(-.36, -.60, 1.38), (.36, -.60, 1.38), (.36, -.30, 1.12), (-.36, -.30, 1.12)], OAKD); [face('a', 'plain', [(s * .01, -.585, 1.375), (s * .31, -.585, 1.375), (s * .31, -.33, 1.155), (s * .01, -.33, 1.155)], tone(PAPER, .1)) for s in (-1, 1)]; pipe('a', 'plain', [(-.1, -.40, 1.24), (.22, -.36, 1.20)], .007, (.75, .7, .6), 5)
piece('bo_podium', podium)
def piano():
    """a concert grand that has lost a leg"""
    O = [(-.74, 1.30), (.74, 1.30), (.74, .35), (.60, -.25), (.30, -.62), (.06, -1.02), (-.28, -1.28), (-.60, -1.24), (-.74, -1.0)]; T = lambda x, z, h: (x, z, h + .17 * (-z - .2) * -.55 - .10 * (z < -5))
    lo, hi = .66, .98
    for i in range(9): (x0, z0), (x1, z1) = O[i], O[(i + 1) % 9]; face('a', 'glass', [T(x0, z0, lo), T(x1, z1, lo), T(x1, z1, hi), T(x0, z0, hi)], BLACKL)
    face('a', 'plain', [T(x, z, lo + .10) for x, z in O], (.16, .10, .04)); face('a', 'brass', [T(x * .9, z * .9, lo + .17) for x, z in O], (.28, .19, .06)); [pipe('a', 'steel', [T(-.55 + .055 * i, .85, lo + .20), T(-.58 + .035 * i, -1.0 + .055 * i, lo + .20)], .004, TIN, 4) for i in range(22) if i not in (5, 6, 13)]
    L_ = [(x, z, h) for x, z, h in [(-.74 + .0, z, hi + .02 + (x + .74) * .95) for x, z in O]]; W = lambda x, z: (-.76 + (x + .74) * .60, z * 1.0, T(x, z, hi)[2] + .03 + (x + .74) * .80); face('a', 'glass', [W(x, z) for x, z in O if z < .9] + [W(-.74, .85)], (.022, .021, .021)); pipe('a', 'wood', [T(.70, .1, hi), W(.60, .05)], .016, OAKD, 5)
    box('a', 'glass', -.76, 1.28, .60, .76, 1.62, .74, BLACKL); box('a', 'plain', -.64, 1.40, .74, .64, 1.58, .765, (.60, .56, .45)); [box('a', 'plain', -.62 + .0245 * i, 1.40, .765, -.607 + .0245 * i, 1.50, .782, INK) for i in range(51) if i % 7 not in (2, 6)]; [box('a', 'glass', s * .73 - .04, 1.28, .60, s * .73 + .04, 1.64, .90, BLACKL) for s in (-1, 1)]
    for x, z in ((-.6, 1.1), (.6, 1.1)): pipe('a', 'glass', [(x, z, .0), (x, z, .08), (x, z, .7)], [.04, .05, .09], BLACKL, 9)
    pipe('a', 'glass', [(-.5, -1.5, .06), (.05, -1.75, .08)], [.05, .09], BLACKL, 9); box('a', 'wood', -.35, -1.15, 0, .0, -.85, .34, (.22, .17, .10)); papers(9, -1.2, -1.4, 1.2, 1.9, .01); box('a', 'plain', -.42, 1.95, .44, .42, 2.25, .52, INK); [pipe('a', 'plain', [(x, z, 0), (x, z, .45)], .025, INK, 6) for x in (-.36, .36) for z in (2.0, 2.2)]
piece('bo_piano', piano, BOTH)
def kettledrums():
    for x, z, r in ((-.62, .05, .40), (.50, -.18, .36), (.42, .62, .31)):
        pipe('a', 'brass', [(x, z, .30), (x, z, .36), (x, z, .50), (x, z, .66), (x, z, .84)], [.06, .20, r * .84, r * .97, r], (.30, .13, .06), 20); pipe('a', 'steel', [(x, z, .84), (x, z, .88)], r + .025, TIN, 20); pipe('a', 'plain', [(x, z, .875), (x, z, .885)], r - .01, (.52, .47, .36), 20)
        for i in range(3): a = 2 * math.pi * i / 3 + .4; pipe('a', 'steel', [(x + (r + .03) * math.cos(a), z + (r + .03) * math.sin(a), .84), (x + (r + .01) * math.cos(a), z + (r + .01) * math.sin(a), .4), (x + .9 * r * math.cos(a), z + .9 * r * math.sin(a), .0)], .018, IRON, 6)
    face('a', 'plain', [(-.72, .0, .893), (-.50, .05, .893), (-.55, .22, .893), (-.66, .16, .893)], (.02, .02, .02)); [pipe('a', 'wood', [(.46 + .05 * i, -.3, .90), (.60 + .02 * i, .02, .90)], .009, OAK, 5) for i in range(2)]; [ball((.46 + .05 * i, -.3, .905), .03, (.5, .46, .38)) for i in range(2)]
piece('bo_drums', kettledrums)
def deskplayer(kind):
    """a player's place: the chair, the stand with the part on it, the instrument laid down"""
    def b():
        for x in (-.2, .2):
            for z in (-.42, -.05): pipe('a', 'steel', [(x, z, 0), (x, z, .46)], .014, IRON, 5)
        box('a', 'plain', -.23, -.45, .46, .23, -.02, .50, INK); box('a', 'plain', -.22, -.47, .62, .22, -.43, .90, INK); [pipe('a', 'steel', [(x, -.44, .46), (x, -.46, .7)], .014, IRON, 5) for x in (-.18, .18)]
        for a in (90, 210, 330): pipe('a', 'steel', [(.0, .42, .25), (.24 * math.cos(math.radians(a)), .42 + .24 * math.sin(math.radians(a)), .01)], .010, IRON, 5)
        pipe('a', 'steel', [(0, .42, .22), (0, .42, 1.05)], .012, IRON, 6); face('a', 'steel', [(-.24, .48, 1.0), (.24, .48, 1.0), (.24, .36, 1.28), (-.24, .36, 1.28)], IRON); [face('a', 'plain', [(s * .005, .465, 1.02), (s * .21, .465, 1.02), (s * .21, .355, 1.27), (s * .005, .355, 1.27)], tone(PAPER, .1)) for s in (-1, 1)]
        V = (.24, .10, .035)
        if kind == 'a':                                                                                          # a violin on the chair
            for z, r in ((-.33, .085), (-.24, .055), (-.15, .10)): pipe('a', 'plain', [(-.02, z, .51), (-.02, z, .55)], r, V, 12)
            pipe('a', 'plain', [(-.02, -.34, .55), (.0, -.64, .57)], .014, INK, 5)
        elif kind == 'b':                                                                                        # a cello, lying on its side
            for x, r in ((-.28, .20), (-.02, .14), (.24, .24)): pipe('a', 'plain', [(x + .2, .02, .24), (x + .2, .16, .24)], r, V, 16)
            pipe('a', 'plain', [(-.18, .15, .26), (-.78, .14, .36)], .022, INK, 6); torus('a', 'plain', (-.82, .14, .38), .035, .018, V, 1, 10, 5)
        else:                                                                                                    # a horn
            torus('a', 'brass', (.02, -.24, .56), .15, .025, GOLD, 2, 20, 6); torus('a', 'brass', (.02, -.24, .58), .09, .018, GOLD, 2, 16, 6); pipe('a', 'brass', [(.15, -.18, .57), (.26, -.05, .60), (.34, .06, .62)], [.03, .07, .17], GOLD, 12)
    return b
for k in 'abc': piece('bo_player_' + k, deskplayer(k))
def harp():
    pipe('a', 'brass', [(-.42, 0, .1), (-.42, 0, 1.75)], [.05, .04], GOLD, 10); pipe('a', 'brass', [(-.42, 0, 1.72), (-.22, 0, 1.86), (.02, 0, 1.70), (.22, 0, 1.52), (.38, 0, 1.55)], [.06, .05, .045, .05, .06], GOLD, 9); pipe('a', 'wood', [(-.30, 0, .18), (.38, 0, 1.52)], [.15, .05], OAK, 10); box('a', 'wood', -.52, -.18, 0, -.08, .18, .14, OAKD)
    for i in range(20): q = (i + 1) / 21; a = (-.30 + .68 * q, 0, .22 + 1.32 * q); t = -.36 + .72 * q; pipe('a', 'plain', [a, (t, 0, 1.80 - .30 * q)], .003, (.6, .56, .44), 4) if i not in (4, 11, 12) else None
piece('bo_harp', harp)

# ---------------------------------------------------------------- the Mirror Field
GL, GE = (.10, .20, .17), (.30, .52, .44)
def standing(W, H, seed, tilt=.0, broken=.3, twin=False):
    """a sheet of glass that stands in the ground, as it was thrown up and froze: wavy, thick at the foot, its upper edge broken"""
    def b():
        for s_, (dx, dz, k) in enumerate(((0, 0, 1.0),) + (((W * .34, .42, .62),) if twin else ())):
            n, m = 18, 16; w, h = W * k, H * k; top = [h * (1 - broken * abs(math.sin(i * 1.13 + seed + s_)) * R.uniform(.3, 1.0) - .25 * abs(2 * i / n - 1) ** 3) for i in range(n + 1)]; side = lambda v, s: s * w / 2 * (1 - .22 * v ** 1.6 + .05 * math.sin(v * 9 + s * 2 + seed))
            wave = lambda u, v: .10 * math.sin(u * 3.1 + seed + v * 1.7) * v + tilt * v * h + .05 * math.sin(v * 7 + seed)
            th = lambda v: .07 * (1 - v) ** 2 + .035
            def P(i, j, s): u, v = i / n, j / m; h_ = top[i] * v; q = v * top[i] / h; return (dx + side(q, -1) + (side(q, 1) - side(q, -1)) * u, dz + wave(u, q) + s * th(q), h_)
            for s in (-1, 1): [face('a', 'pane', [P(i, j, s), P(i + 1, j, s), P(i + 1, j + 1, s), P(i, j + 1, s)], tone(GL, .10)) for i in range(n) for j in range(m)]
            for i in range(n): face('a', 'glass', [P(i, m, -1), P(i + 1, m, -1), P(i + 1, m, 1), P(i, m, 1)], tone(GE, .12))
            for i in (0, n): [face('a', 'glass', [P(i, j, -1), P(i, j + 1, -1), P(i, j + 1, 1), P(i, j, 1)], tone(GE, .12)) for j in range(m)]
            for c in range(4):                                                                                    # cracks run through it
                i, j = R.randrange(2, n - 2), m - 1; L = [P(i, j, 1)]
                while j > 2 and 0 < i < n and len(L) < 9: j -= R.randrange(1, 3); i = max(0, min(n, i + R.randrange(-2, 3))); L.append(P(i, max(0, j), 1))
                pipe('a', 'glass', [(x, z + .006, h_) for x, z, h_ in L], .007, (.52, .66, .60), 4)
            g = lambda u, v: (dx + (w * .62 * (1 - .15 * v)) * math.cos(2 * math.pi * u) * (1 - v), dz + .42 * math.sin(2 * math.pi * u) * (1 - v), .26 * k * v ** .7 * (1 + .3 * math.sin(u * 19 + seed)) + .004); grid('a', 'glass', g, 26, 5, (.045, .075, .058), .2)
        for _ in range(16): x, z, q = R.uniform(-W * .6, W * .6), R.uniform(.25, .75) * R.choice((-1, 1)), R.uniform(.05, .17); a = R.uniform(0, 3.1); face('a', 'glass', [(x, z, .01), (x + q * math.cos(a), z + q * math.sin(a), .012 + q * .25), (x + q * .5 * math.cos(a + 1.2), z + q * .5 * math.sin(a + 1.2), .012 + q * R.uniform(.2, .9))], tone(GE, .25))
    return b
for k, (a, t) in dict(a=((2.3, 4.6, 1.0, .03), False), b=((1.7, 3.3, 4.0, -.05), False), c=((3.4, 3.0, 7.0, .05, .5), False), d=((2.0, 5.4, 9.0, -.02, .25), True)).items(): piece('bo_pane_' + k, standing(*a, **({'twin': True} if t else {})), BOTH)
def splash(r, seed):
    """the ground threw up a crown of glass and it stayed up"""
    def b():
        n = 44
        for k in range(2):
            q = r * (1 - .42 * k); H = [(.34 + .55 * abs(math.sin(i * 2.1 + seed)) * R.uniform(.4, 1)) * (1 - .35 * k) for i in range(n)]
            for i in range(n):
                if (i + seed * 3) % 11 < 1.5: continue
                j = (i + 1) % n; a, b_ = 2 * math.pi * i / n, 2 * math.pi * j / n; P = lambda a, v, h: ((q + .34 * v ** 2) * math.cos(a), (q + .34 * v ** 2) * math.sin(a), h * v)
                for s in range(4): v0, v1 = s / 4, (s + 1) / 4; face('a', 'pane' if s > 1 else 'glass', [P(a, v0, H[i]), P(b_, v0, H[j]), P(b_, v1, H[j]), P(a, v1, H[i])], tone(GL if s > 1 else (.05, .09, .07), .15))
                m_ = (a + b_) / 2; face('a', 'pane', [P(a, 1, H[i]), P(b_, 1, H[j]), P(m_, 1.25, max(H[i], H[j]) * 1.05)], tone(GE, .2)); pipe('a', 'glass', [P(a, 1, H[i]), P(b_, 1, H[j])], .012, GE, 4)
    return b
piece('bo_splash_a', splash(1.15, 1)); piece('bo_splash_b', splash(.75, 4))
def shadow(kind):
    """what was left of them: where somebody stood the sand did not turn to glass"""
    def b():
        c = (.022, .020, .018); D = [.004]                                                       # (every part a hair above the last: in one plane they come out black)
        def man(x, s, arm=0):
            def L(pts): D[0] += .0012; face('a', 'plain', [(x + a * s, .0 - h * s, D[0]) for a, h in pts], c)
            L([(-.20, 0), (-.05, 0), (-.03, .85), (-.16, .85)]); L([(.05, 0), (.20, 0), (.16, .85), (.03, .85)]); L([(-.19, .80), (.19, .80), (.23, 1.45), (-.23, 1.45)]); L([(.22, 1.44), (.16, 1.44), (.24, .80), (.32, .80)])
            L([(-.22, 1.44), (-.15, 1.44), (-.24, .80), (-.32, .80)] if not arm else [(-.20, 1.44), (-.16, 1.34), (-.62, 1.62), (-.66, 1.72)]); L([(-.05, 1.43), (.05, 1.43), (.05, 1.54), (-.05, 1.54)]); L([(.12 * math.cos(i * .6), 1.65 + .14 * math.sin(i * .6)) for i in range(10)])
        if kind == 'a': man(0, 1.25)
        elif kind == 'b': man(-.3, 1.25); man(.42, .72, 1)
        else:
            man(.1, 1.2, 1)
            for x in (-.55, .75): torus('a', 'plain', (x, -.45, .004), .40, .022, c, 2, 26, 3)
            pipe('a', 'plain', [(-.55, -.45, .006), (-.1, -.95, .006), (.55, -.95, .006), (.75, -.45, .006), (.1, -.45, .006), (-.1, -.95, .006)], .02, c, 4)
    return b
for k in 'abc': piece('bo_shadow_' + k, shadow(k), BOTH)
def helio():
    """a signalling mirror as tall as a door, on gimbals: it still turns"""
    for a in (90, 210, 330): x, z = .62 * math.cos(math.radians(a)), .62 * math.sin(math.radians(a)); beam('a', 'steel', (x, z, 0), (x * .15, z * .15, .62), .07, .07, (.20, .215, .20)); pipe('a', 'steel', [(x, z, 0), (x, z, .05)], .10, IRON, 9)
    pipe('a', 'steel', [(0, 0, .5), (0, 0, .78)], .10, IRON, 12); torus('a', 'brass', (0, 0, .70), .18, .02, GOLDD, 2, 20, 6); [pipe('a', 'steel', [(0, 0, .78), (s * .62, 0, .95), (s * .68, 0, 1.72)], .045, (.20, .215, .20), 8) for s in (-1, 1)]
    T = lambda x, h, d=0: (x, .18 * (h - 1.7) * -1 + d, h); R_ = [(.60 * math.copysign(abs(math.cos(a)) ** .5, math.cos(a)), 1.72 + .98 * math.copysign(abs(math.sin(a)) ** .5, math.sin(a))) for a in [2 * math.pi * i / 40 for i in range(40)]]
    face('a', 'mirror', [T(x, h, .03) for x, h in R_], (1, 1, 1)); face('a', 'steel', [T(x, h, -.03) for x, h in R_], IRON); pipe('a', 'brass', [T(x, h) for x, h in R_ + R_[:1]], .035, GOLDD, 7); [pipe('a', 'brass', [(s * .60, 0, 1.72), (s * .74, 0, 1.72)], .05, GOLDD, 10) for s in (-1, 1)]; torus('a', 'brass', (.80, 0, 1.72), .12, .016, GOLDD, 0, 16, 5); pipe('a', 'glass', [T(-.25, 2.3, .036), T(-.02, 1.9, .036), T(.20, 1.75, .036), T(.38, 1.2, .036)], .006, (.1, .12, .12), 4)
piece('bo_helio', helio, BOTH)

# ---------------------------------------------------------------- Fort Letzte Wacht
OLIVE, OLD = (.105, .115, .070), (.20, .21, .16)
def maptable():
    """the front as he knows it, in plaster and paint, two and a half metres by four and a half; the little flags are moved every morning"""
    box('a', 'steel', -2.25, -1.2, .0, 2.25, 1.2, .10, IRON); [box('a', 'steel', x - .12, z - .12, .1, x + .12, z + .12, .78, OLIVE) for x in (-2.0, 0, 2.0) for z in (-.95, .95)]; box('a', 'wood', -2.4, -1.35, .78, 2.4, 1.35, .94, OAKD); [bar(-2.4, 2.4, .94, z, GOLDD, .06, .04, 'brass') for z in (1.30, -1.34)]; [box('a', 'brass', x - .02, -1.34, .94, x + .02, 1.34, 1.0, GOLDD) for x in (-2.38, 2.38)]
    H = lambda x, z: .955 + max(0, .16 * math.sin(x * 1.5 + .7) * math.cos(z * 1.7 + .4) + .09 * math.sin(x * 3.3 + z * 2.1) + .02 * math.sin(x * 9) * math.sin(z * 8)) ; rv = lambda x: .25 + .32 * math.sin(x * 1.15) + .12 * math.sin(x * 2.9)
    n, m = 60, 32
    for i in range(n):
        for j in range(m):
            x0, x1, z0, z1 = -2.3 + 4.6 * i / n, -2.3 + 4.6 * (i + 1) / n, -1.25 + 2.5 * j / m, -1.25 + 2.5 * (j + 1) / m; xm, zm = (x0 + x1) / 2, (z0 + z1) / 2; h = H(xm, zm); wet = abs(zm - rv(xm)) < .06
            c = (.05, .10, .13) if wet else (.28, .25, .17) if h > 1.10 else (.15, .17, .08) if h > 1.0 else (.10, .15, .065) if (i * 7 + j * 5) % 11 > 3 else (.20, .19, .09); face('a', 'plain', [(x, z, H(x, z) if not wet else .955) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))], tone(c, .08))
    for side, c in ((-1, (.30, .03, .02)), (1, (.05, .09, .22))):
        P = [(-2.2 + 4.4 * i / 16, rv(-2.2 + 4.4 * i / 16) + side * (.30 + .12 * math.sin(i * .9))) for i in range(17)]; pipe('a', 'plain', [(x, z, H(x, z) + .012) for x, z in P if abs(z) < 1.2], .012, c, 4)
        for i in range(0, 17, 2):
            x, z = P[i][0], P[i][1] + side * .16
            if abs(z) < 1.18: h = H(x, z); pipe('a', 'steel', [(x, z, h), (x, z, h + .20)], .005, TIN, 4); face('a', 'plain', [(x, z, h + .20), (x + .10, z + .01, h + .17), (x, z, h + .13)], c); box('a', 'wood', x - .15, z - .03, h, x - .07, z + .03, h + .05, c)
    for _ in range(14): x, z = R.uniform(-2.1, 2.1), R.uniform(-1.1, 1.1); h = H(x, z); [box('a', 'plain', x + .05 * k, z + .03 * (k % 2), h, x + .05 * k + .035, z + .03 * (k % 2) + .03, h + .03, (.34, .30, .24)) for k in range(3)] if abs(z - rv(x)) > .1 else None
    for x, z, a in ((-1.2, 1.0, .5), (1.5, -.9, 2.4)): pipe('a', 'wood', [(x, z, 1.16), (x + 1.3 * math.cos(a), z + .5 * math.sin(a), 1.20)], .013, OAK, 6); beam('a', 'wood', (x - .12 * math.sin(a), z + .12 * math.cos(a), 1.14), (x + .12 * math.sin(a), z - .12 * math.cos(a), 1.14), .03, .05, OAK)
    for s in (-1, 1):
        for x in (-1.5, 1.5): pipe('a', 'steel', [(x, s * 1.38, .94), (x, s * 1.42, 1.50), (x, s * 1.20, 1.70), (x, s * .95, 1.66)], .018, IRON, 6); pipe('a', 'steel', [(x, s * .95, 1.70), (x, s * .90, 1.60)], [.05, .15], OLIVE, 12); pipe('a', 'glow', [(x, s * .90, 1.61), (x, s * .895, 1.59)], [.13, .12], (.9, .6, .25), 12)
piece('bo_maptable', maptable, BOTH, WARM)
def mapwall(kind):
    def b():
        z = -.42; box('a', 'wood', -1.95, -.5, .75, 1.95, z, 2.75, OAKD); box('a', 'plain', -1.85, z, .85, 1.85, z + .012, 2.65, PAPER); framed(-1.95, 1.95, .75, 2.75, z, OAK, .09, .05, 'wood'); S = R.randrange(99)
        co = lambda k, t: (-1.8 + 3.6 * t, 1.0 + .36 * k + .16 * math.sin(t * 6 + k * 1.3 + S) + .05 * math.sin(t * 17 + k + S))
        for k in range(5): P = [co(k, i / 30) for i in range(31)]; pipe('a', 'plain', [(x, z + .014, h) for x, h in P if .9 < h < 2.6], .006, (.25, .19, .10), 4)
        P = [(x, z + .016, h) for x, h in [(-1.8 + 3.6 * i / 24, 1.9 + .35 * math.sin(i * .35 + S) + .05 * math.sin(i * 1.9)) for i in range(25)]]; pipe('a', 'plain', P, .016, (.06, .11, .17), 5)
        for _ in range(46): x, h = R.uniform(-1.75, 1.7), R.uniform(.95, 2.55); box('a', 'plain', x, z + .012, h, x + R.uniform(.02, .09), z + .015, h + .012, (.12, .10, .07))
        for i in range(4): x, h = -1.3 + .85 * i, 2.25 - .12 * (i % 2); pipe('a', 'plain', [(x, z + .02, h), (x + .12, z + .02, h - .25), (x + .05, z + .02, h - .52)], .024, (.34, .03, .02), 5); face('a', 'plain', [(x - .06, z + .022, h - .50), (x + .16, z + .022, h - .52), (x + .04, z + .022, h - .68)], (.34, .03, .02))
        for _ in range(22): x, h = R.uniform(-1.7, 1.7), R.uniform(1.0, 2.5); ball((x, z + .03, h), .018, R.choice(((.40, .04, .03), (.05, .10, .30), (.45, .38, .08))), 6, 5)
        if kind == 'b': framed(.9, 1.75, .95, 1.75, z + .015, INK, .02, .004, 'plain', (.55, .52, .42)); [box('a', 'plain', .98, z + .018, 1.0 + .08 * i, .98 + R.uniform(.3, .7), z + .022, 1.02 + .08 * i, INK) for i in range(8)]
        for x in (-1.2, 0, 1.2): pipe('a', 'steel', [(x, z, 2.80), (x, z + .28, 2.92), (x, z + .36, 2.88)], .014, IRON, 6); pipe('a', 'steel', [(x - .22, z + .36, 2.86), (x + .22, z + .36, 2.86)], .05, OLIVE, 10); box('a', 'glow', x - .18, z + .33, 2.80, x + .18, z + .39, 2.815, (.9, .6, .25))
    return b
for k in 'ab': piece('bo_mapwall_' + k, mapwall(k), BOTH, WARM)
def cradle():
    """where a sentry unit stands until it is called: a niche of steel, clamps, one thick cable for the back, a number, a lamp"""
    box('a', 'steel', -.75, -.5, 0, .75, .5, .14, IRON); [box('a', 'steel', s * .68 - .09, -.5, .14, s * .68 + .09, .28, 2.55, OLIVE) for s in (-1, 1)]; box('a', 'steel', -.77, -.5, 2.55, .77, .34, 2.80, OLIVE); box('a', 'steel', -.60, -.5, .14, .60, -.42, 2.55, (.07, .07, .065))
    for h in (.9, 1.65): [pipe('a', 'steel', [(s * .60, -.05, h), (s * .44, .14, h), (s * .28, .18, h)], [.05, .045, .03], OLD, 8) for s in (-1, 1)]; [box('a', 'plain', s * .28 - .05, .12, h - .09, s * .28 + .05, .24, h + .09, INK) for s in (-1, 1)]
    pipe('a', 'plain', [(.0, -.38, 2.5), (.02, -.25, 2.1), (-.05, -.12, 1.75), (.0, -.05, 1.45)], .05, INK, 9); pipe('a', 'brass', [(.0, -.05, 1.46), (.0, -.02, 1.36)], [.065, .05], GOLDD, 10); [pipe('a', 'plain', [(x, -.40, 2.55), (x * 1.1, -.36, 1.3), (x * .9, -.34, .2)], .018, c, 5) for x, c in ((-.35, (.25, .04, .03)), (-.28, INK), (.32, INK))]
    for i in range(7): x = -.75 + .214 * i; face('a', 'plain', [(x, .505, .02), (x + .107, .505, .02), (x + .19, .505, .13), (x + .083, .505, .13)], (.42, .33, .05) if i < 7 else IRON)
    box('a', 'plain', -.28, .34, 2.60, .28, .352, 2.75, PAPER); box('a', 'plain', -.20, .35, 2.63, -.06, .357, 2.72, INK); box('a', 'plain', .02, .35, 2.63, .20, .357, 2.72, INK); ball((.55, .36, 2.68), .05, (.9, .6, .25), 10, 8, mat='glow'); [face('a', 'plain', [(s * .22 - .10, .1, .145), (s * .22 + .10, .1, .145), (s * .22 + .10, .40, .145), (s * .22 - .10, .40, .145)], (.30, .28, .18)) for s in (-1, 1)]
piece('bo_cradle', cradle, BOTH, {'glow': [1.0, .16, .08, 3.0, 1.0]})
def chairs_row():
    """four folding chairs, for a briefing: seen from behind"""
    for i in range(4):
        x = -1.35 + .9 * i; t = R.uniform(-.04, .04)
        for s in (-.20, .20): pipe('a', 'steel', [(x + s, -.24, .0), (x + s + t, .22, .88)], .014, OLD, 5); pipe('a', 'steel', [(x + s, .24, .0), (x + s, -.18, .46)], .014, OLD, 5)
        box('a', 'steel', x - .21, -.20, .45, x + .21, .18, .475, OLIVE); beam('a', 'steel', (x - .21 + t, .19, .78), (x + .21 + t, .19, .78), .02, .19, OLIVE); box('a', 'plain', x - .05, .205, .76, x + .05, .212, .82, PAPER); papers(1, x - .05, -.05, x + .05, .05, .48, .08)
piece('bo_chairs', chairs_row, BOTH)
def lectern():
    box('a', 'wood', -.34, -.24, 0, .34, .24, .10, OAKD); box('a', 'wood', -.28, -.18, .10, .28, .18, 1.02, OAK); framed(-.22, .22, .2, .92, .18, OAKD, .05, .03, 'wood'); face('a', 'wood', [(-.36, .26, 1.10), (.36, .26, 1.10), (.36, -.24, 1.02), (-.36, -.24, 1.02)], OAKD); box('a', 'wood', -.36, .20, 1.0, .36, .26, 1.12, OAKD); torus('a', 'brass', (0, .22, .60), .12, .018, GOLD, 1, 18, 5); beam('a', 'brass', (0, .22, .50), (0, .22, .70), .03, .02, GOLD, up=(1, 0, 0)); beam('a', 'brass', (-.10, .22, .6), (.10, .22, .6), .03, .02, GOLD)
    pipe('a', 'steel', [(.18, .0, 1.05), (.20, .05, 1.30), (.12, -.12, 1.42)], .010, IRON, 5); ball((.11, -.14, 1.44), .035, INK)
piece('bo_lectern', lectern)
def flag(c1, c2):
    def b():
        pipe('a', 'brass', [(0, 0, 0), (0, 0, .05), (0, 0, .14)], [.22, .20, .05], GOLDD, 14); pipe('a', 'wood', [(0, 0, .1), (0, 0, 2.75)], .022, OAKD, 8); pipe('a', 'brass', [(0, 0, 2.75), (0, 0, 2.84), (0, 0, 2.98)], [.02, .05, .004], GOLD, 8)
        f = lambda u, v: (.03 + .62 * u * (1 - .55 * v) + .03 * math.sin(v * 6), .10 * math.sin(u * 9 + v * 2) * (.4 + .6 * u), 2.68 - .30 * u * u - 1.55 * v * (1 - .10 * u)); grid('a', 'plain', f, 16, 14, c1, .05, tint=lambda i, j: c2 if 4 < j < 9 else c1); pipe('a', 'brass', [f(u / 12, 1) for u in range(13)], .014, GOLDD, 5)
    return b
piece('bo_flag', flag((.13, .025, .022), (.34, .31, .22)))
def medplant():
    """what keeps him: brown glass, pumps, a bellows that still breathes; its lines go into the wall"""
    box('a', 'steel', -1.5, -.6, 0, 1.5, .45, .12, IRON); box('a', 'steel', -1.5, -.6, .12, 1.5, -.5, 2.3, ENAMEL); [box('a', 'steel', x - .03, -.5, .12, x + .03, .40, 2.3, OLD) for x in (-1.47, -.35, 1.47)]; box('a', 'steel', -1.5, -.5, 1.05, -.35, .40, 1.10, OLD)
    for i, (x, h, r, l) in enumerate(((-1.22, .12, .17, .78), (-.86, .12, .17, .78), (-.55, .12, .11, .6), (-1.25, 1.10, .13, .62), (-.95, 1.10, .13, .70), (-.62, 1.10, .15, .55))): pipe('a', 'glass', [(x, .05, h), (x, .05, h + l * .85), (x, .05, h + l * .93), (x, .05, h + l)], [r, r, r * .5, r * .4], ((.16, .075, .02), (.14, .06, .02), (.10, .13, .05))[i % 3], 14); pipe('a', 'steel', [(x, .05, h + l), (x, .05, h + l + .05)], r * .5, TIN, 10); pipe('a', 'plain', [(x, .05, h + l + .04), (x + .05, -.1, min(2.25, h + l + .28)), (x + .1, -.48, min(2.3, h + l + .2))], .014, (.22, .16, .10), 5)
    for k in range(9): pipe('a', 'plain', [(.05, -.02, .55 + .07 * k), (.05, -.02, .585 + .07 * k), (.05, -.02, .62 + .07 * k)], [.20, .27, .20], INK, 16)
    pipe('a', 'steel', [(.05, -.02, .12), (.05, -.02, .55)], .22, ENAMEL, 16); pipe('a', 'steel', [(.05, -.02, 1.18), (.05, -.02, 1.24)], .28, TIN, 16); pipe('a', 'steel', [(.05, -.02, 1.24), (.05, -.02, 2.1)], .03, TIN, 8)
    box('a', 'steel', .55, -.45, .12, 1.40, .30, 1.05, OLD); [torus('a', 'brass', (.72 + .25 * i, .31, .86), .075, .014, GOLDD, 1, 16, 5) for i in range(3)]; [pipe('a', 'plain', [(.72 + .25 * i, .305, .86), (.72 + .25 * i, .312, .86)], .066, (.60, .57, .46), 14) for i in range(3)]; [beam('a', 'plain', (.72 + .25 * i, .316, .86), (.72 + .25 * i + .05 * math.cos(i * 2), .316, .86 + .05 * math.sin(i * 2 + 1)), .01, .006, INK) for i in range(3)]; pipe('a', 'steel', [(.72, .0, 1.05), (.72, 0, 1.30), (1.2, 0, 1.30), (1.2, 0, 1.05)], .05, TIN, 9); ball((.97, .0, 1.35), .15, (.14, .16, .15), 14, 10, mat='steel')
    for i in range(4): pipe('a', 'plain', [(.6 + .2 * i, .1, 1.0), (.55 + .2 * i, .28, 1.5), (.5 + .18 * i, -.1, 1.9), (.5 + .18 * i, -.5, 2.05)], .020, ((.20, .03, .03), (.22, .16, .10), INK, (.26, .24, .18))[i], 6)
    ball((1.30, .33, .52), .035, (.9, .6, .25), 8, 6, mat='glow'); ball((1.15, .33, .52), .035, (.9, .6, .25), 8, 6, mat='glow')
piece('bo_medplant', medplant, BOTH, {'glow': [.35, 1.0, .45, 2.6, 1.0]})
def mainswitch():
    z = -.38; box('a', 'steel', -1.1, -.5, .1, 1.1, z - .05, 2.5, IRON); box('a', 'plain', -.98, z - .05, .55, .98, z, 2.40, (.12, .12, .125)); box('a', 'steel', -1.1, -.5, 0, 1.1, -.1, .45, OLIVE)
    for x in (-.28, 0, .28): [box('a', 'brass', x - .05, z, h, x + .05, z + .10, h + .12, (.34, .15, .07)) for h in (.80, 1.42)]; beam('a', 'brass', (x, z + .10, .86), (x, z + .42, 1.36), .05, .03, (.40, .18, .08), up=(1, 0, 0))
    pipe('a', 'wood', [(-.34, z + .42, 1.36), (.34, z + .42, 1.36)], .035, OAKD, 9); pipe('a', 'wood', [(0, z + .42, 1.36), (0, z + .58, 1.56)], .028, OAKD, 8)
    for i in range(3): x = -.62 + .62 * i; torus('a', 'brass', (x, z + .02, 2.02), .17, .022, GOLDD, 1, 20, 6); pipe('a', 'plain', [(x, z, 2.02), (x, z + .02, 2.02)], .155, (.60, .57, .46), 18); beam('a', 'plain', (x, z + .026, 1.98), (x - .09 + .08 * i, z + .026, 2.11), .012, .006, INK)
    for s in (-1, 1): [pipe('a', 'plain', [(s * (.62 + .1 * k), z + .02, .9 + .3 * k), (s * (.80 + .05 * k), z + .06, .6), (s * (.7 + .1 * k), z + .03, .44)], .024, INK if k else (.22, .04, .03), 6) for k in range(3)]; [box('a', 'plain', s * .74 - .10, z, .78 + .30 * k, s * .74 + .10, z + .05, .96 + .30 * k, (.34, .30, .20)) for k in range(3)]
    box('a', 'plain', -.40, z, 1.66, .40, z + .008, 1.76, PAPER); [box('a', 'plain', -.34 + .24 * i, z + .006, 1.69, -.16 + .24 * i, z + .012, 1.73, INK) for i in range(3)]; ball((.85, z + .03, 2.3), .04, (.9, .6, .25), 8, 6, mat='glow')
piece('bo_mainswitch', mainswitch, BOTH, {'glow': [1.0, .20, .10, 2.6, 1.0]})
def pigeonholes():
    """every form the old army ever printed"""
    box('a', 'wood', -1.0, -.45, 0, 1.0, -.38, 2.2, OAKD); [box('a', 'wood', -1.0 + .25 * i - .012, -.45, 0, -1.0 + .25 * i + .012, -.08, 2.2, OAK) for i in range(9)]; [box('a', 'wood', -1.0, -.45, .22 * j - .012, 1.0, -.08, .22 * j + .012, OAK) for j in range(11)]
    for i in range(8):
        for j in range(10):
            if (i, j) == (5, 6) or R.random() < .08: continue
            x, h = -.98 + .25 * i, .22 * j + .014; n = R.uniform(.03, .17); box('a', 'plain', x + .01, -.36, h, x + .20, -.10 + R.uniform(-.03, .03), h + n, tone(PAPER, .15)); box('a', 'plain', x + .07, -.08, h - .02, x + .15, -.072, h + .012, (.60, .57, .46))
    face('a', 'plain', [(.30, -.06, 1.30), (.42, -.06, 1.30), (.42, -.055, 1.42), (.30, -.055, 1.42)], (.34, .05, .03))
piece('bo_forms', pigeonholes, BOTH)

# ---------------------------------------------------------------- Kladivo Works
def ladle():
    """a ladle on its stand, half full; what is in it is still liquid"""
    for s in (-1, 1): box('a', 'steel', s * 1.15 - .14, -.35, 0, s * 1.15 + .14, .35, .14, IRON); box('a', 'steel', s * 1.15 - .09, -.14, .14, s * 1.15 + .09, .14, 1.35, (.16, .11, .06)); pipe('a', 'steel', [(s * .85, 0, 1.30), (s * 1.30, 0, 1.30)], .10, IRON, 12); beam('a', 'steel', (s * 1.15, -.5, .1), (s * 1.15, 0, .9), .08, .08, (.16, .11, .06)); beam('a', 'steel', (s * 1.15, .5, .1), (s * 1.15, 0, .9), .08, .08, (.16, .11, .06))
    pipe('a', 'steel', [(0, 0, .42), (0, 0, .48), (0, 0, 1.05), (0, 0, 1.70), (0, 0, 1.78)], [.62, .70, .80, .88, .94], (.13, .12, .115), 28, cap=False); pipe('a', 'plain', [(0, 0, 1.79), (0, 0, 1.45)], [.90, .74], (.10, .085, .075), 28, cap=False); face('a', 'melt', [(.76 * math.cos(2 * math.pi * i / 28), .76 * math.sin(2 * math.pi * i / 28), 1.55) for i in range(28)], (.9, .6, .25)); [torus('a', 'steel', (0, 0, h), r, .03, IRON, 2, 28, 6) for h, r in ((.75, .76), (1.30, .85))]
    face('a', 'steel', [(-.16, .86, 1.79), (.16, .86, 1.79), (.10, 1.14, 1.84), (-.10, 1.14, 1.84)], IRON); face('a', 'steel', [(-.16, .86, 1.60), (.16, .86, 1.60), (.10, 1.14, 1.84), (-.10, 1.14, 1.84)], IRON); pipe('a', 'plain', [(0, .95, 1.62), (.02, .93, 1.2), (.0, .84, .7)], [.05, .035, .02], (.14, .11, .09), 7)
piece('bo_ladle', ladle, BOTH, {'melt': [1.0, .36, .07, 4.0, 1.0]})
def moulds():
    """ingots in their moulds, cooling in a row on a bogie"""
    box('a', 'steel', -1.9, -.55, .28, 1.9, .55, .42, IRON); [pipe('a', 'steel', [(x, z, .18), (x, z + .09 * (1 if z > 0 else -1), .18)], .18, (.14, .13, .125), 14) for x in (-1.4, 1.4) for z in (-.5, .5)]
    for i in range(4):
        x = -1.38 + .92 * i; box('a', 'steel', x - .36, -.40, .42, x + .36, .40, 1.30, (.15, .125, .11)); [box('a', 'steel', x - .40, -.44, h, x + .40, .44, h + .07, IRON) for h in (.5, 1.225)]; box('a', 'melt' if i > 1 else 'plain', x - .25, -.29, 1.28, x + .25, .29, 1.312, (.9, .6, .25) if i > 1 else (.10, .06, .05)); [torus('a', 'steel', (x + s * .42, 0, 1.0), .08, .022, IRON, 1, 12, 5) for s in (-1, 1)]
piece('bo_moulds', moulds, BOTH, {'melt': [1.0, .30, .05, 3.2, 1.0]})
def unfinished():
    """the next Foreman: a hull and two legs on trestles, the others on the floor beside it"""
    Y = (.34, .24, .05)
    for x in (-.9, .9): [beam('a', 'steel', (x, s * .55, 0), (x, s * .2, .95), .08, .08, (.10, .12, .16)) for s in (-1, 1)]; box('a', 'steel', x - .06, -.55, .92, x + .06, .55, 1.02, (.10, .12, .16))
    box('a', 'steel', -1.15, -.48, 1.02, 1.15, .48, 1.62, Y); box('a', 'steel', -.95, -.40, 1.62, .25, .40, 2.15, Y); box('a', 'plain', -.80, .40, 1.72, .10, .41, 2.05, (.02, .025, .025)); box('a', 'steel', .35, -.35, 1.62, 1.05, .35, 1.78, IRON); [pipe('a', 'plain', [(.5 + .14 * i, .0, 1.78), (.55 + .16 * i, .25, 1.95), (.8 + .1 * i, .46, 1.55), (.7 + .1 * i, .52, 1.1)], .025, ((.22, .04, .03), INK, (.30, .24, .05), INK)[i], 6) for i in range(4)]
    for i in range(8): x = -1.15 + .29 * i; face('a', 'plain', [(x, .485, 1.05), (x + .14, .485, 1.05), (x + .24, .485, 1.18), (x + .10, .485, 1.18)], INK)
    for s in (-1, 1): pipe('a', 'steel', [(s * 1.05, .48, 1.32), (s * 1.05, .66, 1.32)], .17, IRON, 14)
    pipe('a', 'steel', [(-1.05, .70, 1.32), (-1.35, 1.02, 1.50), (-1.40, 1.16, .72), (-1.42, 1.2, .06)], [.10, .13, .10, .07], Y, 10); pipe('a', 'steel', [(-1.42, 1.2, .0), (-1.42, 1.2, .08)], .20, IRON, 12); pipe('a', 'steel', [(-.1, 1.15, .13), (.8, 1.05, .15), (1.45, 1.22, .12)], [.08, .13, .09], Y, 10); pipe('a', 'steel', [(.2, 1.42, .1), (1.2, 1.45, .1)], [.11, .08], IRON, 10)
piece('bo_unfinished', unfinished, BOTH)

# ---------------------------------------------------------------- cloakrooms and the front of a stage
def coats():
    """a rail with numbered hooks; the coats have gone to felt on them"""
    for x in (-1.9, 0, 1.9): pipe('a', 'steel', [(x, 0, 0), (x, 0, 1.78)], .028, IRON, 7); beam('a', 'steel', (x, -.32, .03), (x, .32, .03), .06, .05, IRON)
    box('a', 'wood', -1.98, -.05, 1.70, 1.98, .05, 1.82, OAKD); pipe('a', 'steel', [(-1.9, 0, .22), (1.9, 0, .22)], .018, IRON, 6)
    for s in (-1, 1):
        for i in range(13):
            x = -1.80 + .30 * i + (.06 if s > 0 else 0); pipe('a', 'brass', [(x, s * .05, 1.76), (x, s * .13, 1.74), (x, s * .15, 1.80)], .009, GOLDD, 5); box('a', 'plain', x - .03, s * .052 - .004, 1.775, x + .03, s * .052 + .004, 1.81, PAPER)
            if R.random() < .12: continue
            c = tone(R.choice(((.07, .075, .09), (.16, .125, .085), (.05, .05, .05), (.13, .05, .045), (.10, .115, .085), (.22, .20, .165), (.18, .15, .06))), .25); w, l = R.uniform(.11, .15), R.uniform(.85, 1.15); ph = R.random() * 6; rag = [R.random() ** 2 * .12 for _ in range(11)]
            f = lambda u, v: (x + w * (1.0 + .25 * v) * math.cos(math.pi * (1 - u)) * min(1, .25 + v * 5), s * (.13 + (.045 + .07 * v) * math.sin(math.pi * u) * min(1, .3 + v * 4) + .012 * math.sin(u * 17 + ph)), 1.73 - (l - rag[min(10, int(u * 10))]) * v); grid('a', 'plain', f, 10, 9, c, .1)
            for q in (-1, 1): pipe('a', 'plain', [(x + q * w * .85, s * .15, 1.62), (x + q * w * 1.15, s * .19, 1.35), (x + q * w * 1.1, s * .21, 1.08)], [.045, .042, .035], c, 7)
    for i in range(4): x = -1.5 + R.uniform(0, 3); ball((x, .12, 1.88), .11, tone((.10, .09, .08), .4), 12, 6, (1, 1, .55))
piece('bo_coats', coats, BOTH)
def footlights():
    """the front edge of a stage: a step, a brass strip, shells with a lamp behind each"""
    box('a', 'wood', -2, -.30, 0, 2, .14, .20, OAKD); beam('a', 'wood', (-2, -.08, .215), (2, -.08, .215), .46, .03, OAK, k=.06); box('a', 'brass', -2, .142, .16, 2, .155, .21, GOLDD)
    for i in range(7):
        x = -1.72 + .573 * i; grid('a', 'brass', lambda u, v: (x + .13 * math.sin(math.pi * .5 * v) * math.cos(math.pi * u), .10 - .10 * math.sin(math.pi * u) * math.cos(.9 * v) * .6, .24 + .15 * v * (.55 + .45 * math.sin(math.pi * u))), 8, 4, GOLDD, .06); ball((x, -.02, .27), .035, (.9, .6, .25), 8, 6, mat='glow' if i not in (2, 5) else 'glass')
piece('bo_footlights', footlights, glow=WARM)
