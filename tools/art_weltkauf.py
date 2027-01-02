"""The Weltkauf, as .blend files for tools/art_kit.py: the arcades (shop fronts with the gallery above them, the gates of the departments, fountain, Christmas tree, escalator), the food hall with its cold store,
and the furniture store with its show rooms. The other departments, the deck and the outside are in tools/art_weltkauf_b.py, which uses this file's head.
Run: python -I tools/art_weltkauf.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. Fronts look to +z; the _y of a pair looks to +x; _xb and _yb are the same things seen from behind."""
import sys, os, math, json
_all = len(sys.argv) < 3
if _all: sys.argv.append('-')                                       # (the heads below build their own pieces when no names are given)
_e = os.path.dirname(os.path.abspath(__file__)); _q = os.path.join(_e, 'art_lairs.py'); _r = open(_q).read(); exec(compile(_r[:_r.index('# ---------------------------------------------------------------- walls of a hall')], _q, 'exec'))
if _all: ONLY = []
# the colours of a good year: cream, petrol, orange, and chrome that has had a hundred and twenty-four years to go dull
CRM, TEAL, ORNG, CHROM, DKGL, MARBD, MUST, AVOC, BROWN, WALN, LINEN, ROSE, GLOWC, ASHY = (.44, .40, .31), (.045, .145, .135), (.40, .135, .030), (.36, .37, .36), (.020, .030, .030), (.065, .058, .055), (.42, .28, .06), (.16, .19, .06), (.115, .065, .035), (.19, .095, .045), (.47, .43, .35), (.36, .15, .13), (.9, .6, .25), (.16, .155, .145)
FONT = {}
def label(s, x, z, h, size, col=CRM, mat='plain', font='Barlow', thick=.02, space=1.0, tilt=0.0):
    """letters on a front; in the turned piece they are set anew and not mirrored"""
    fo = os.path.join(ROOT, 'assets/fonts'); f = [q for q in sorted(os.listdir(fo)) if q.endswith('.ttf') and font.lower() in q.lower()]; cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.font = bpy.data.fonts.load(os.path.join(fo, f[-1]), check_existing=True); cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.extrude = thick; cu.space_character = space; cu.resolution_u = 3
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); t.location = (z, -x, h) if TURN else (x, -z, h); t.rotation_euler = (math.pi / 2, tilt, math.pi / 2 if TURN else 0); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.transform(t.matrix_world); bpy.data.objects.remove(t)
    for p in me.polygons: v = [me.vertices[i].co for i in p.vertices]; BUF.setdefault(('a', mat), []).append(([tuple(q) for q in v], col, [(q.x / 2, q.z / 2) for q in v]))
_new4 = new
def new():
    """tubes of light in four colours (each has its own colour in the glow picture), screens, and cloth that is only cloth"""
    _new4()
    for n, c, k in (('nr', (1, .16, .08), 1.5), ('nt', (.10, .85, .70), 1.1), ('ny', (1, .66, .20), 1.4), ('tv', (.34, .60, .75), .75)):
        m = MAT[n] = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*[v * .6 for v in c], 1); b.inputs['Emission Color'].default_value = (*c, 1); b.inputs['Emission Strength'].default_value = k
    t = MAT['tv'].node_tree; b = t.nodes['Principled BSDF']; co = N(t, 'ShaderNodeTexCoord').outputs['Object']; s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(co, s.inputs[0]); ln = math_n(t, 'ABSOLUTE', math_n(t, 'SUBTRACT', math_n(t, 'FRACT', math_n(t, 'MULTIPLY', s.outputs[2], 22.0), 0), .5), 0); g = noise_n(t, co, 5.5, 4, .6)
    t.links.new(mix(t, ramp(t, g, .36, .66), mix(t, ramp(t, ln, .05, .45), (.05, .12, .17), (.10, .22, .28)), (.62, .80, .84)), b.inputs['Emission Color'])
LIT = {'glow': [1.0, .68, .34, 3.0, 1.0], 'nr': [1.0, .20, .10, 2.8, 1.0], 'nt': [.14, .95, .78, 2.2, 1.0], 'ny': [1.0, .66, .24, 2.6, 1.0], 'tv': [.42, .72, .90, 2.2, 1.0]}
def back(build): return lambda: moved(build, (0, 0, 180))
def four(name, build, glow=None):
    """one thing from all its four sides"""
    piece(name, build, BOTH, glow); piece(name + '_b', back(build), BOTH, glow)
def tube(pts, mat='nr', r=.022): pipe('a', mat, pts, r, GLOWC, 6, 0)
def rbox(x0, z0, h0, x1, z1, h1, col, r=.05, mat='plain', k=.06):
    """a cushion: a box with round edges"""
    c = tone(col, k); X, Z, H = (x0 + x1) / 2, (z0 + z1) / 2, (h0 + h1) / 2; a, b, d = (x1 - x0) / 2, (z1 - z0) / 2, (h1 - h0) / 2; r = min(r, a * .98, b * .98, d * .98); sg = lambda v: (v > 0) - (v < 0)
    def f(u, v):
        t, p = 2 * math.pi * u, math.pi * (v - .5); q = lambda w, e: sg(w) * abs(w) ** e; x, z, y = math.cos(p) * math.cos(t), math.cos(p) * math.sin(t), math.sin(p); m = max(abs(x), abs(z), 1e-6); m2 = max(m, abs(y)); px, pz, py = x / m2, z / m2, y / m2
        n = Vector((x, z, y)); return (X + px * (a - r) + n.x * r, Z + pz * (b - r) + n.y * r, H + py * (d - r) + n.z * r)
    grid('a', mat, f, 24, 14, c, 0)
def legs(xs, zs, h0, h1, col=CHROM, r=.018, mat='steel'): [pipe('a', mat, [(x, z, h0), (x, z, h1)], r, col, 6) for x in xs for z in zs]
def tin(x, z, h, r=.045, l=.11, col=None): c = col or R.choice(((.36, .06, .04), (.07, .17, .10), (.42, .30, .07), (.10, .14, .26), (.40, .36, .27))); pipe('a', 'plain', [(x, z, h), (x, z, h + l)], r, c, 9); pipe('a', 'steel', [(x, z, h + l), (x, z, h + l + .004)], r * 1.02, CHROM, 9)
def carton(x, z, h, w, d, l, col=None): box('a', 'plain', x - w / 2, z - d / 2, h, x + w / 2, z + d / 2, h + l, col or R.choice(((.38, .07, .05), (.40, .28, .08), (.09, .18, .20), (.34, .30, .22), (.17, .24, .09))), .15)

# ---------------------------------------------------------------- the arcades: lengths of four metres, seven metres high, before the rear walls: a shop below, the gallery above it
SHOPS = dict(a=('SHOES', CRM, 'nr', 'whole'), b=('PHOTO', TEAL, 'nt', 'boards'), c=('SALON', ROSE, 'nr', 'shutter'), d=('TRAVEL', MUST, 'ny', 'open'), e=('RECORDS', ORNG, 'nt', 'boards'), f=('HATS', AVOC, 'ny', 'shutter'))
def gallery(z, lit):
    """the floor above: its edge, its railing of glass and chrome, and the dark shops behind it"""
    box('a', 'plain', -2, -.5, 3.95, 2, z + .95, 4.22, CRM, .03); box('a', 'plain', -2, z + .95, 3.90, 2, z + 1.0, 4.27, TEAL, .03)
    for i in range(3): box('a', 'glow' if lit and i != 1 else 'plain', -1.75 + 1.25 * i, z + .25, 3.935, -.75 + 1.25 * i, z + .65, 3.949, GLOWC if lit and i != 1 else (.3, .28, .22), .02)
    box('a', 'plain', -2, -.5, 4.22, 2, z, 6.75, tone(ASHY, .05)); 
    for a, b in ((-1.85, -.1), (.1, 1.85)): box('a', 'plain', a, z, 4.45, b, z + .012, 6.1, DKGL); framed(a, b, 4.42, 6.12, z + .01, CHROM, .05, .05, 'steel'); face('a', 'plain', [(a + .2, z + .02, 4.6), (a + .55, z + .02, 4.6), (b - .2, z + .02, 5.9), (b - .6, z + .02, 5.9)], (.05, .065, .065))
    for i in range(3): post(-2 + 1.98 * i, 4.22, 5.22, z + .90, CHROM, .04, .04, 'steel')
    for x in (-1.0, .98): box('a', 'pane', x - .9, z + .90, 4.34, x + .9, z + .915, 5.08, (.16, .24, .23), .05) if R.random() < .62 else [face('a', 'pane', [(x - .9, z + .9, 4.34), (x + R.uniform(-.2, .7), z + .9, 4.34), (x - .9 + R.uniform(.1, .5), z + .9, 5.0)], (.16, .24, .23))]
    pipe('a', 'steel', [(-2, z + .92, 5.22), (2, z + .92, 5.22)], .035, CHROM, 8)
    for i, (d, t, c) in enumerate(((.12, .12, CRM), (.34, .10, TEAL), (.28, .18, CRM))): box('a', 'plain', -2, -.5, 6.75 + sum((.12, .10, .18)[:i]), 2, z + d, 6.75 + sum((.12, .10, .18)[:i]) + t, c, .03)
def arcade(k):
    name, col, neon, state = SHOPS[k]
    def b():
        z = -.30; lit = k in 'ade'; box('a', 'plain', -2, -.5, 0, 2, z - .10, 3.95, (.11, .105, .10)); [box('a', 'plain', s * 1.86 - .14, -.495, .002, s * 1.86 + .132, z + .10, 3.94, MARBD, .05) for s in (-1, 1)]; [box('a', 'plain', s * 1.86 - .145, z + .09, h, s * 1.86 + .136, z + .11, h + .03, CHROM) for s in (-1, 1) for h in (.4, 2.95)]
        # the name over the shop
        box('a', 'plain', -1.72, z - .1, 2.98, 1.72, z + .12, 3.90, tone(tuple(c * .6 for c in col)), .03); q = z + 1.0; box('a', 'plain', -1.66, q - .10, 3.46, 1.66, q + .08, 4.36, col, .03); bar(-1.70, 1.70, 3.42, q + .05, CHROM, .05, .06, 'steel'); bar(-1.70, 1.70, 4.35, q + .05, CHROM, .05, .06, 'steel'); label(name, 0, q + .12, 3.93, .74 if len(name) < 7 else .64, CRM if col != CRM else ORNG, font='Barlow', thick=.04, space=1.14); tube([(-1.5, q + .13, 3.56), (1.5, q + .13, 3.56)], neon if lit else 'plain', .020)
        gl = (-1.70, 1.70)
        if state in ('whole', 'boards'):
            box('a', 'plain', *(-1.72, z - .1), 0, 1.72, z + .06, .42, MARBD, .05); bar(-1.72, 1.72, .42, z + .02, CHROM, .05, .06, 'steel'); box('a', 'plain', -1.72, z - .099, .47, 1.72, z - .09, 2.96, (.030, .032, .028)); box('a', 'plain', -1.6, z - .09, .50, 1.6, z + .02, .58, (.20, .15, .10))
            if k == 'a':                                                    # shoes that nobody took, in pairs
                for i in range(7):
                    for j in (0, 1): x = -1.35 + .44 * i; c = R.choice((MARBD, (.20, .07, .04), (.28, .20, .12), (.10, .05, .06))); pipe('a', 'plain', [(x + .09 * j, z - .06, .62), (x + .09 * j + .01, z + .02, .61), (x + .09 * j, z + .05, .60)], [.035, .035, .02], c, 6); pipe('a', 'plain', [(x + .09 * j, z - .06, .60), (x + .09 * j, z - .06, .74)], .034, c, 6)
                for x, h in ((-.9, 1.25), (.35, 1.25), (1.1, 1.7)): box('a', 'steel', x - .4, z - .09, h, x + .4, z + .0, h + .02, CHROM); [pipe('a', 'plain', [(x + e, z - .05, h + .05), (x + e, z + .02, h + .04)], .035, (.18, .06, .04), 6) for e in (-.25, -.15, .12, .22)]
                label('LAST PAIRS', 0, z + .03, 2.35, .30, (.40, .07, .04), font='Stencil', thick=.004, tilt=.05)
            else:
                for i in range(6): a = R.uniform(-.06, .06); h = .55 + .41 * i; beam('a', 'wood', (-1.72, z + .05, h + a), (1.72, z + .05, h - a), .035, .30, tone(OAK, .25), up=(0, 1, 0)) if i not in (3,) else None
                beam('a', 'wood', (-1.3, z + .085, .6), (.2, z + .085, 2.9), .03, .22, OAKD, up=(0, 1, 0)); label('NOTHING LEFT' if k == 'b' else 'KEEP OUT', .1, z + .10, 1.42, .34, CRM, font='Stencil', thick=.004)
            if k == 'a':
                for a, c in (((-1.70, .47), (-.1, 2.95)), ((.02, .47), (1.70, 2.95))): box('a', 'pane', a[0], z + .035, a[1], c[0], z + .045, c[1], (.17, .25, .24), .04)
                post(-.06, .47, 2.96, z + .03, CHROM, .05, .05, 'steel')
        elif state == 'shutter':
            box('a', 'plain', -1.72, z - .099, 0, 1.72, z - .09, 2.96, (.025, .025, .023)); lo = .0 if k == 'c' else .85; n = int((2.96 - lo) / .11)
            for i in range(n): h = lo + .11 * i; box('a', 'steel', -1.70, z - .05, h + .012, 1.70, z + .0 + .012 * (i % 2), h + .108, tone((.24, .25, .24), .05), .05)
            box('a', 'steel', -1.70, z - .06, lo, 1.70, z + .05, lo + .07, CHROM); [box('a', 'steel', s * 1.70 - .03, z - .06, 0, s * 1.70 + .03, z + .06, 2.96, CHROM) for s in (-1, 1)]
            if k == 'c': label('ONE DAY MORE', 0, z + .02, 1.35, .40, (.34, .05, .035), font='Stencil', thick=.004, tilt=.04)
            else: box('a', 'plain', -1.2, z - .05, .0, -.5, z + .15, .34, (.20, .17, .12)); box('a', 'plain', .3, z - .05, .0, .9, z + .25, .22, (.24, .20, .13)); rubbish(9, -1.5, z, 1.5, z + .5, .05)
        else:                                                               # a travel agent's, its door open, its posters still blue
            box('a', 'plain', -1.72, z - .099, 0, 1.72, z - .09, 2.96, (.13, .12, .10)); box('a', 'plain', -.35, z - .09, 0, .75, z - .07, 2.55, (.012, .012, .012)); framed(-.40, .80, 0, 2.60, z - .06, CHROM, .06, .08, 'steel')
            for x, h, c in ((-1.35, 1.0, (.06, .19, .27)), (1.0, .9, (.34, .16, .05))): box('a', 'plain', x - .32, z - .09, h, x + .62 if x > 0 else x + .7, z - .07, h + 1.45, c); face('a', 'plain', [(x - .30, z - .06, h + .02), (x + .55, z - .06, h + .02), (x + .55, z - .06, h + .30), (x + .1, z - .06, h + .55), (x - .30, z - .06, h + .32)], (.36, .30, .17)); disc(x + .35, z - .058, h + 1.1, .13, (.48, .38, .16))
            label('ITALY', -1.16, z - .05, 2.28, .22, CRM, thick=.004); label('MARS', 1.18, z - .05, 2.18, .22, CRM, thick=.004)
        gallery(z, lit)
    return b
for k in SHOPS: piece('wk_arc_' + k, arcade(k), BOTH, LIT)
def pillar():
    """a pillar of the arcades: mirror tiles to the height of a man, then plaster"""
    box('a', 'plain', -.46, -.46, 0, .46, .46, .22, MARBD); box('a', 'plain', -.36, -.36, .22, .36, .36, 4.6, CRM, .03); w = .18
    for i in range(4):
        for j in range(12):
            if R.random() < .16: continue
            for a in (0, 1): u0, u1, h = -.36 + w * i + .008, -.36 + w * (i + 1) - .008, .26 + w * j; c = tone((.34, .40, .40), .2); box('a', 'mirror', *((u0, .36) if a == 0 else (.36, u0)), h + .008, *((u1, .368) if a == 0 else (.368, u1)), h + w - .008, c)
    for h, e in ((2.42, .05), (4.42, .09), (4.55, .16)): box('a', 'plain', -.36 - e, -.36 - e, h, .36 + e, .36 + e, h + .09, TEAL if e < .1 else CRM, .04)
piece('wk_pillar', pillar)
GATES = dict(home=('FURNITURE', WALN, 'ny', 'LIVE NICELY'), food=('FOOD HALL', TEAL, 'nt', 'FRESH EVERY DAY'), toys=('TOYS', (.10, .14, .28), 'nr', 'NO GROWN-UPS'), style=('FASHION', (.10, .08, .085), 'ny', 'AUTUMN 2073'))
def gate(k):
    """the way into a department: two piers and a beam with its name, twelve metres wide and seven high"""
    name, col, neon, line = GATES[k]
    def b():
        for s in (-1, 1): box('a', 'plain', s * 5.35 - .65, -.5, 0, s * 5.35 + .65, .30, 6.3, col, .03); box('a', 'plain', s * 5.35 - .70, -.5, 0, s * 5.35 + .70, .36, .35, MARBD); [box('a', 'steel', s * 5.35 - .66, .29, h, s * 5.35 + .66, .315, h + .035, CHROM) for h in (.6, 1.0, 1.4, 4.3)]; tube([(s * 5.35, .33, 1.7), (s * 5.35, .33, 4.1)], neon, .03); [tube([(s * 5.35 + e, .33, 2.0), (s * 5.35 + e, .33, 3.8)], 'plain' if e * s > 0 else neon, .02) for e in (-.25, .25)]
        box('a', 'plain', -6.02, -.52, 4.5, 6.02, .32, 6.32, col, .03); box('a', 'plain', -6.1, -.5, 6.3, 6.1, .42, 6.5, CRM); box('a', 'plain', -4.7, -.5, 4.38, 4.7, .36, 4.52, CHROM); [box('a', 'glow' if i % 3 else 'plain', -4.4 + 1.1 * i, -.2, 4.365, -3.7 + 1.1 * i, .15, 4.378, GLOWC if i % 3 else (.3, .28, .22)) for i in range(9)]
        label(name, 0, .41, 5.56, 1.75, CRM, font='Barlow', thick=.08, space=1.22); label(line, 0, .36, 4.73, .30, MUST if k != 'home' else CRM, font='Barlow', thick=.012, space=1.3); tube([(-5.8, .36, 6.16), (5.8, .36, 6.16)], neon, .03)
        if k == 'toys':                                                     # the children painted it over
            for x, h, t, c in ((-3.0, 5.6, 'OUR', (.42, .06, .04)),): label(t, (x - .1) * (-1 if TURN else 1), .37, h - .05, 1.15, c, font='Stencil', thick=.012, tilt=.10)
            for _ in range(26): x, h = R.choice((-5.35, 5.35)) + R.uniform(-.5, .5), R.uniform(.5, 2.0); disc(x, .33, h, R.uniform(.05, .11), R.choice(((.42, .06, .04), (.45, .32, .06), (.08, .22, .34), (.12, .28, .10))), n=9)
        if k == 'food': [box('a', 'plain', s * 5.35 - .5, .31, 1.2, s * 5.35 + .5, .325, 1.35, (.42, .06, .04)) for s in (-1, 1)]
    return b
for k in GATES: piece('wk_gate_' + k, gate(k), BOTH, LIT)
def totem(name, col, neon, sub):
    """a sign one can walk round: the name of a department on both sides one sees"""
    def b():
        pipe('a', 'steel', [(0, 0, 0), (0, 0, .07)], .55, CHROM, 24); box('a', 'plain', -.42, -.42, .07, .42, .42, 3.3, col, .03); [box('a', 'steel', -.44, -.44, h, .44, .44, h + .05, CHROM) for h in (.45, 2.95, 3.3)]
        for ax in (0, 1):
            global TURN; old = TURN; TURN = old ^ bool(ax)
            for i, ch in enumerate(name): label(ch, 0, .43, 2.72 - (2.1 / max(6, len(name))) * i, min(.42, 2.3 / max(6, len(name))), CRM, thick=.02)
            label(sub, 0, .43, .27, .13, CRM, thick=.006); tube([(-.34, .45, .55), (-.34, .45, 2.88)], neon, .016); TURN = old
        pipe('a', 'steel', [(0, 0, 3.35), (0, 0, 3.6)], .03, CHROM, 6); ball((0, 0, 3.72), .16, GLOWC, mat=neon)
    return b
for k, a in dict(food=('FOOD', TEAL, 'nt', 'LEVEL 0'), home=('HOME', WALN, 'ny', 'LEVEL 0'), toys=('TOYS', (.10, .14, .28), 'nr', 'LEVEL 0'), style=('STYLE', (.10, .08, .085), 'ny', 'LEVEL 0'), radio=('RADIO', ORNG, 'nr', 'LEVEL 0'), garden=('GARDEN', AVOC, 'nt', 'LEVEL 0')).items(): piece('wk_totem_' + k, totem(*a), glow=LIT)
def fountain():
    """the Fountain of Plenty: three bowls, what is left of a goddess with a shopping bag, and green water with coins in it"""
    n = 36; ring = lambda r, h: [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), h) for i in range(n + 1)]
    for a, b in ((3.1, 0), (3.1, .48), (2.72, .48), (2.72, .12)): pass
    P = [(3.1, 0), (3.1, .42), (3.18, .44), (3.18, .54), (2.66, .54), (2.66, .2)]; grid('a', 'plain', lambda u, v: (P[min(5, int(v * 5 + .01))][0] * math.cos(6.2832 * u), P[min(5, int(v * 5 + .01))][0] * math.sin(6.2832 * u), P[min(5, int(v * 5 + .01))][1]), 48, 5, (.40, .37, .31), .05); [box('a', 'plain', 0, 0, 0, 0, 0, 0)] if 0 else None
    face('a', 'glass', [(2.68 * math.cos(6.2832 * i / 40), 2.68 * math.sin(6.2832 * i / 40), .34) for i in range(40)], (.030, .070, .045))
    for _ in range(46): r, a = R.uniform(.9, 2.5), R.uniform(0, 6.28); pipe('a', 'brass', [(r * math.cos(a), r * math.sin(a), .343), (r * math.cos(a), r * math.sin(a), .350)], .03, GOLD, 7)
    for _ in range(24): r, a = R.uniform(1.0, 2.5), R.uniform(0, 6.28); disc_ = [(r * math.cos(a) + .14 * math.cos(i), r * math.sin(a) + .10 * math.sin(i), .352) for i in range(6)]; face('a', 'plain', disc_, tone((.09, .15, .045), .3))
    for r, h, q in ((1.45, 1.05, .30), (.95, 1.75, .24)): grid('a', 'plain', lambda u, v: ((.18 + (r - .18) * v) * math.cos(6.2832 * u), (.18 + (r - .18) * v) * math.sin(6.2832 * u), h - q + q * v ** 2.2), 36, 6, (.42, .39, .33), .05); grid('a', 'plain', lambda u, v: ((r - .10 * v) * math.cos(6.2832 * u), (r - .10 * v) * math.sin(6.2832 * u), h + .03 * math.sin(3.14 * v) - .10 * v), 36, 3, (.42, .39, .33), .05); face('a', 'glass', [((r - .1) * math.cos(6.2832 * i / 30), (r - .1) * math.sin(6.2832 * i / 30), h - .09) for i in range(30)], (.03, .06, .04))
    pipe('a', 'plain', [(0, 0, .2), (0, 0, .5), (0, 0, .8), (0, 0, 1.1), (0, 0, 1.5), (0, 0, 1.8)], [.42, .30, .20, .26, .16, .22], (.40, .37, .31), 18)
    c = (.44, .41, .35); pipe('a', 'plain', [(0, 0, 1.7), (0, 0, 1.9), (0, 0, 2.35), (.02, 0, 2.62), (0, 0, 2.95), (0, 0, 3.12), (0, 0, 3.2)], [.34, .30, .20, .15, .22, .15, .06], c, 16); pipe('a', 'plain', [(.16, 0, 3.05), (.42, .05, 2.75), (.60, .16, 2.9)], [.07, .05, .04], c, 8); pipe('a', 'plain', [(-.16, 0, 3.05), (-.38, .05, 2.75), (-.36, .1, 2.4)], [.07, .05, .04], c, 8)
    box('a', 'plain', -.50, .02, 1.98, -.22, .20, 2.34, ORNG); pipe('a', 'plain', [(-.46, .11, 2.34), (-.36, .11, 2.46), (-.26, .11, 2.34)], .012, c, 5)                     # her head has been missing since the third winter; the bag is still orange
    for a in range(0, 360, 60): x, z = 1.38 * math.cos(math.radians(a)), 1.38 * math.sin(math.radians(a)); pipe('a', 'plain', [(x, z, 1.02), (x * 1.06, z * 1.06, .8), (x * 1.05, z * 1.05, .45)], [.03, .02, .012], (.10, .16, .06), 5)
piece('wk_fountain', fountain)
def xmas():
    """it went up on the first of November, as every year"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .5)], [.85, .95], (.34, .05, .04), 24); torus('a', 'brass', (0, 0, .46), .96, .05, GOLDD, 2, 30, 6); pipe('a', 'wood', [(0, 0, .4), (0, 0, 7.2)], [.12, .03], OAKD, 8); G_ = (.035, .075, .038)
    for t in range(17):
        h = 1.0 + .37 * t; r = 2.05 * (1 - t / 17.5) ** .9 + .12; n = max(8, int(26 * r / 2)); ph = R.random() * 6
        for i in range(n):
            a = ph + 6.2832 * i / n + R.uniform(-.1, .1); q = r * R.uniform(.82, 1.06); 
            if t < 5 and R.random() < .18: continue
            c, s = math.cos(a), math.sin(a); tip = (q * c, q * s, h - .30 * q / 2 - .08); pipe('a', 'plain', [(.05 * c, .05 * s, h + .14), (q * .55 * c, q * .55 * s, h + .05), tip], [.02, .016, .006], G_, 4, .2)
            for k in range(7):
                f = .25 + .75 * k / 6; x, z, y = q * f * c, q * f * s, h + .14 - (.44 * f ** 1.4) * (.3 * q + .2); w = .17 * (1.1 - f * .5); [face('a', 'plain', [(x, z, y + .01), (x + w * math.cos(a + e), z + w * math.sin(a + e), y - .05), (x + w * 1.15 * math.cos(a + e * .6), z + w * 1.15 * math.sin(a + e * .6), y - .03)], tone(G_, .4)) for e in (-1.0, -.45, .45, 1.0)]
            if R.random() < .33: ball((tip[0], tip[1], tip[2] - .10), .085, R.choice(((.42, .05, .04), (.44, .30, .07), (.34, .36, .36), (.08, .16, .26))), 10, 7, mat='brass' if R.random() < .5 else 'plain')
            elif R.random() < .30: ball((tip[0], tip[1], tip[2] + .03), .035, GLOWC, 6, 5, mat=R.choice(('ny', 'nr', 'ny', 'nt')))
    for t in range(3): P = [((1.95 - .5 * t - .2 * i / 30) * math.cos(6.2832 * i / 30), (1.95 - .5 * t - .2 * i / 30) * math.sin(6.2832 * i / 30), 1.1 + 1.55 * t + 1.0 * i / 30 + .06 * math.cos(i * 1.6)) for i in range(31)]; pipe('a', 'brass', P, .025, GOLD, 5)
    for i in range(5):
        for s in (0, 1): a, b = 1.5708 + 1.25664 * i, 1.5708 + 1.25664 * (i + (.5 if s else -.5)); face('a', 'ny', [(0, .08, 7.35), (.34 * math.cos(a), 0, 7.35 + .34 * math.sin(a)), (.14 * math.cos(b), 0, 7.35 + .14 * math.sin(b))], GLOWC)
    for x, z, w, c, b in ((1.0, 1.3, .5, (.34, .05, .04), GOLD), (.2, 1.6, .38, (.08, .17, .24), (.44, .42, .36)), (-.6, 1.5, .55, (.10, .18, .08), (.40, .06, .04)), (1.55, .5, .42, (.42, .30, .08), (.34, .05, .04)), (-1.3, 1.0, .4, (.36, .34, .30), (.34, .05, .04))):
        box('a', 'plain', x - w / 2, z - w / 2, 0, x + w / 2, z + w / 2, w * .8, c); box('a', 'plain', x - .035, z - w / 2 - .004, 0, x + .035, z + w / 2 + .004, w * .8 + .005, b); box('a', 'plain', x - w / 2 - .004, z - .035, 0, x + w / 2 + .004, z + .035, w * .8 + .006, b); [torus('a', 'plain', (x + e * .07, z, w * .8 + .05), .06, .018, b, 1, 10, 5) for e in (-1, 1)]
piece('wk_xmas', xmas, glow=LIT)
def escalator():
    """up to the gallery. It stopped with the seventh step folding under"""
    L, Hh = 7.0, 4.1; f = lambda q: (-.3, -3.4 + L * (1 - q), Hh * q)
    for s in (-1, 1):
        x = s * .85; P = [(3.3, 0), (3.3, .28), (2.6, .34), (-2.9, 4.0), (-3.5, 4.05), (-3.5, 3.5), (-3.2, 3.3), (2.1, 0)]; face('a', 'steel', [(x, z, h) for z, h in P], CHROM); face('a', 'steel', [(x + s * .10, z, h) for z, h in P], CHROM); pipe('a', 'plain', [(x + s * .05, 3.35, .75), (x + s * .05, 3.30, 1.10), (x + s * .05, 2.6, 1.28), (x + s * .05, -2.9, 4.92), (x + s * .05, -3.5, 4.95)], .05, (.05, .05, .05), 8)
        face('a', 'pane', [(x + s * .05, 2.9, .34), (x + s * .05, 2.9, 1.14), (x + s * .05, -2.9, 4.86), (x + s * .05, -2.9, 4.02)], (.16, .24, .23)); face('a', 'steel', [(x, 2.6, .345), (x + s * .1, 2.6, .345), (x + s * .1, -2.9, 4.01), (x, -2.9, 4.01)], CHROM)
    box('a', 'steel', -.84, 2.5, .0, .84, 3.4, .06, (.20, .20, .19)); n = 20
    for i in range(n):
        z, h = 2.5 - 5.4 * i / n, .06 + 3.9 * (i + 1) / n
        if i == 6: box('a', 'plain', -.80, z - .30, h - .5, .80, z, h - .45, (.012, .012, .012)); continue
        box('a', 'steel', -.82, z - .28, h - .20, .82, z, h, (.13, .13, .125), .08); box('a', 'plain', -.82, z - .012, h - .03, .82, z + .004, h + .004, (.42, .32, .05)); [box('a', 'steel', -.78 + .2 * k, z - .26, h, -.68 + .2 * k, z - .02, h + .012, (.20, .20, .19)) for k in range(8)]
    box('a', 'plain', -.95, -3.55, 3.95, .95, -2.9, 4.04, CRM); [pipe('a', 'steel', [(s * .9, -3.2, 0), (s * .9, -3.2, 3.4)], .09, CHROM, 10) for s in (-1, 1)]; box('a', 'plain', -.34, 3.0, 0, .34, 3.06, 1.05, (.42, .33, .06)); label('OUT OF', 0, 3.08, .80, .18, INK, thick=.004); label('ORDER', 0, 3.08, .58, .18, INK, thick=.004); rubbish(14, -.8, 2.4, .8, 3.6, .04)
piece('wk_escal', escalator, BOTH)
def info():
    """the information desk: round, orange, with a lamp one sees from everywhere"""
    for r, h0, h1, c in ((1.85, 0, .14, MARBD), (1.75, .14, .98, ORNG), (1.95, .98, 1.06, CRM)): grid('a', 'plain', lambda u, v: (r * math.cos(.5 + 5.28 * u - 2.4), r * math.sin(.5 + 5.28 * u - 2.4), h0 + (h1 - h0) * v), 40, 1, c, .04); grid('a', 'plain', lambda u, v: ((r - .5 * v) * math.cos(.5 + 5.28 * u - 2.4), (r - .5 * v) * math.sin(.5 + 5.28 * u - 2.4), h1), 40, 1, c, .03); grid('a', 'plain', lambda u, v: ((r - .5) * math.cos(.5 + 5.28 * u - 2.4), (r - .5) * math.sin(.5 + 5.28 * u - 2.4), h0 + (h1 - h0) * v), 40, 1, tuple(q * .6 for q in c), .04)
    [torus('a', 'steel', (0, 0, h), 1.76, .02, CHROM, 2, 48, 5) for h in (.3, .8)]; pipe('a', 'steel', [(0, 0, 0), (0, 0, 3.2)], .06, CHROM, 10)
    pipe('a', 'plain', [(0, 0, 3.2), (0, 0, 3.25), (0, 0, 3.95), (0, 0, 4.0)], [.3, .62, .62, .3], ORNG, 28); [torus('a', 'ny', (0, 0, h), .635, .02, GLOWC, 2, 36, 5) for h in (3.28, 3.92)]
    global TURN; old = TURN
    for t in (False, True): TURN = t; label('i', 0, .64, 3.58, .80, CRM, font='Barlow', thick=.03)
    TURN = old; box('a', 'plain', .55, 1.05, 1.06, 1.0, 1.45, 1.36, (.34, .32, .26)); box('a', 'tv', .60, 1.451, 1.10, .95, 1.456, 1.32, GLOWC); papers(14, -.9, 1.25, .3, 1.7, 1.065); pipe('a', 'brass', [(-1.2, 1.15, 1.06), (-1.2, 1.15, 1.10), (-1.2, 1.15, 1.13)], [.07, .06, .01], GOLD, 12); papers(9, -2.0, 1.5, 1.4, 2.5, .01)
piece('wk_info', info, glow=LIT)
def plastic(x, z, h, s=1.0):
    """a palm that never needed light: plastic, and dustier every year"""
    P = [(x, z, h), (x + .05 * s, z + .02, h + .6 * s), (x + .02, z, h + 1.25 * s)]; pipe('a', 'wood', P, [.07 * s, .055 * s, .045 * s], BROWN, 8)
    for i in range(9):
        a = i * .6981 + R.uniform(-.2, .2); l = R.uniform(.75, 1.05) * s; q = lambda t: (x + math.cos(a) * l * t, z + math.sin(a) * l * t, h + 1.25 * s + .42 * s * math.sin(t * 2.6) - .30 * s * t * t); pipe('a', 'plain', [q(t / 5) for t in range(6)], .010, (.10, .12, .05), 4)
        for k in range(1, 9):
            t = k / 9 + .06; c = q(t); w = .30 * s * math.sin(math.pi * (t * .85 + .1)) + .05; [face('a', 'plain', [c, (c[0] - e * math.sin(a) * w + .10 * math.cos(a), c[1] + e * math.cos(a) * w + .10 * math.sin(a), c[2] - .10 * s), (c[0] + .07 * math.cos(a), c[1] + .07 * math.sin(a), c[2] - .01)], tone((.075, .115, .055), .3)) for e in (-1, 1)]
def planter():
    """a round bench about a tub of plastic palms"""
    for r0, r1, h0, h1, c, m in ((.0, .92, 0, .62, CRM, 'plain'),): pipe('a', m, [(0, 0, h0), (0, 0, h1)], r1, c, 28); pipe('a', 'plain', [(0, 0, .60), (0, 0, .64)], .84, (.07, .055, .04), 24); torus('a', 'plain', (0, 0, .62), .89, .06, TEAL, 2, 36, 6)
    n = 30
    for i in range(n):
        a, b = 6.2832 * i / n, 6.2832 * (i + .8) / n
        if i in (7, 19): continue
        face('a', 'wood', [(r * math.cos(t), r * math.sin(t), .45) for r, t in ((.95, a), (1.42, a), (1.42, b), (.95, b))], tone(WALN, .2)); face('a', 'wood', [(1.42 * math.cos(t), 1.42 * math.sin(t), h) for t, h in ((a, .45), (b, .45), (b, .40), (a, .40))], tone(WALN, .2))
    [pipe('a', 'steel', [(1.3 * math.cos(a), 1.3 * math.sin(a), 0), (1.3 * math.cos(a), 1.3 * math.sin(a), .42)], .03, CHROM, 6) for a in (.3, 1.35, 2.4, 3.45, 4.5, 5.5)]; plastic(.15, .1, .6, 1.25); plastic(-.35, -.25, .6, .9); plastic(.3, -.45, .6, .7); rubbish(8, -.6, -.2, .6, .6, .03)
piece('wk_planter', planter)
def palm(): box('a', 'plain', -.34, -.34, 0, .34, .34, .55, CRM); box('a', 'plain', -.37, -.37, .50, .37, .37, .58, TEAL); box('a', 'plain', -.30, -.30, .57, .30, .30, .59, (.07, .055, .04)); plastic(0, 0, .58, 1.15)
piece('wk_palm', palm)
def banner():
    """hung across the wall of the rotunda on the evening of the fifth of November"""
    f = lambda u, v: (-4.9 + 9.8 * u, .08 * math.sin(u * 17) + .05 * math.sin(v * 5 + u * 8), 2.55 - 2.3 * v - .28 * math.sin(math.pi * u) + .05 * math.sin(u * 23) * v); grid('a', 'plain', f, 50, 12, (.34, .045, .03), .06)
    for s in (-1, 1): pipe('a', 'plain', [(s * 4.9, 0, 2.55), (s * 5.3, -.1, 3.3)], .02, LINEN, 5); pipe('a', 'plain', [(s * 4.9, 0, .25), (s * 5.3, -.1, .1)], .02, LINEN, 5)
    label('LAST DAY OF THE SALE', 0, .17, 1.56, .98, LINEN, font='Barlow', thick=.012, space=1.06); label('EVERYTHING MUST GO', 0, .17, .62, .52, (.46, .34, .10), font='Barlow', thick=.012, space=1.25)
piece('wk_banner', lambda: moved(banner, (0, 0, 0), at=(0, 0, 3.0)), BOTH)
def kiosk():
    """soft ice and pretzels"""
    n = 8; P = lambda r, h, o=0: [(r * math.cos(.3927 + .7854 * i), r * math.sin(.3927 + .7854 * i), h) for i in range(n)]
    for i in range(n):
        a, b = P(1.35, 0)[i], P(1.35, 0)[(i + 1) % n]; front = i in (0, 1); face('a', 'plain', [(*a[:2], 0), (*b[:2], 0), (*b[:2], 1.05), (*a[:2], 1.05)], tone(CRM if i % 2 else TEAL, .05)); 
        if not front: face('a', 'plain', [(*a[:2], 1.05), (*b[:2], 1.05), (*b[:2], 2.35), (*a[:2], 2.35)], tone((.12, .11, .09), .06))
        pipe('a', 'steel', [(*a[:2], 0), (*a[:2], 2.4)], .04, CHROM, 7); A, B = P(1.9, 2.45)[i], P(1.9, 2.45)[(i + 1) % n]; [face('a', 'plain', [tuple(A[j] + (B[j] - A[j]) * k / 3 for j in range(3)), tuple(A[j] + (B[j] - A[j]) * (k + 1) / 3 for j in range(3)), (0, 0, 3.35)], tone(ORNG if k % 2 else LINEN, .08)) for k in range(3)]; [face('a', 'plain', [tuple(A[j] + (B[j] - A[j]) * k / 3 for j in range(3)), tuple(A[j] + (B[j] - A[j]) * (k + 1) / 3 for j in range(3)), tuple(A[j] + (B[j] - A[j]) * (k + .5) / 3 - (.28 if j == 2 else 0) for j in range(3))], tone(ORNG if k % 2 else LINEN, .08)) for k in range(3)]
    pipe('a', 'plain', [(0, 0, 1.05), (0, 0, 1.10)], 1.55, CRM, 8); box('a', 'steel', -.2, -.3, 1.1, .3, .2, 1.75, CHROM); cone = [(0, 0, 3.3), (0, 0, 4.05)]; pipe('a', 'plain', [(0, 0, 3.3), (0, 0, 4.0)], [.02, .24], (.34, .20, .09), 12)
    for i, r in enumerate((.30, .25, .17, .08)): pipe('a', 'plain', [(0, 0, 4.0 + .13 * i), (0, 0, 4.07 + .13 * i), (0, 0, 4.13 + .13 * i)], [r * .8, r, r * .7], (.46, .40, .32), 14)
    global TURN; old = TURN
    for t in (False, True): TURN = t; label('ICE', 0, 1.27, .55, .42, CRM if t else ORNG, thick=.012)
    TURN = old
piece('wk_kiosk', kiosk)
def board():
    """where everything is: lit from behind, with an X in the wrong place"""
    for s in (-1, 1): box('a', 'steel', s * .85 - .05, -.06, 0, s * .85 + .05, .06, 2.2, CHROM)
    box('a', 'plain', -.93, -.07, .75, .93, .05, 2.3, TEAL); box('a', 'plain', -.80, .05, .85, .80, .06, 2.0, (.40, .38, .30)); label('YOU ARE HERE', 0, .065, 2.14, .17, CRM, thick=.006)
    for x0, h0, x1, h1, c in ((-.74, 1.48, -.06, 1.94, WALN), (.06, 1.48, .74, 1.94, TEAL), (-.74, .90, -.42, 1.36, (.10, .14, .28)), (-.38, .90, -.06, 1.36, (.10, .08, .085)), (.06, .90, .36, 1.36, ORNG), (.40, .90, .74, 1.36, AVOC)): box('a', 'plain', x0, .06, h0, x1, .066, h1, c)
    label('X', .02, .075, 1.42, .17, (.50, .04, .03), font='Stencil', thick=.004)
piece('wk_board', board, BOTH)
def clock():
    """four faces, and all of them say ten to eight: the gates closed at eight"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .35), (0, 0, .45)], [.42, .42, .16], MARBD, 16); pipe('a', 'steel', [(0, 0, .4), (0, 0, 3.3)], .09, CHROM, 12); box('a', 'plain', -.52, -.52, 3.3, .52, .52, 4.35, TEAL); [box('a', 'steel', -.56, -.56, h, .56, .56, h + .06, CHROM) for h in (3.27, 4.33)]
    global TURN; old = TURN
    for t in (False, True):
        TURN = t; disc(0, .53, 3.83, .44, GLOWC if 0 else (.46, .43, .34), n=28); torus('a', 'steel', (0, .53, 3.83), .45, .025, CHROM, 1, 30, 6); [beam('a', 'plain', (.36 * math.sin(i * .5236), .54, 3.83 + .36 * math.cos(i * .5236)), (.42 * math.sin(i * .5236), .54, 3.83 + .42 * math.cos(i * .5236)), .03, .01, INK) for i in range(12)]
        for a, l, w in ((7.83 / 12 * 6.2832, .24, .05), (50 / 60 * 6.2832, .36, .03)): beam('a', 'plain', (0, .55, 3.83), (l * math.sin(a), .55, 3.83 + l * math.cos(a)), w, .01, INK)
    TURN = old
piece('wk_clock', clock)
def rollgate():
    """the gate of the main entrance from inside: eight metres of steel that came down at eight o'clock; the marks of hands, tools and a trolley on it"""
    z = -.25
    for i in range(36): h = .11 * i; box('a', 'steel', -3.95, z - .05, h + .010, 3.95, z + .014 * (i % 2), h + .108, tone((.25, .26, .25), .05), .05)
    for x in (-4.0, -1.33, 1.33, 4.0): box('a', 'steel', x - .09, z - .1, 0, x + .09, z + .09, 4.0, (.16, .16, .155))
    box('a', 'plain', -4.2, z - .2, 3.95, 4.2, z + .28, 4.75, TEAL); label('EXIT', 0, z + .32, 4.35, .52, (.36, .34, .28), thick=.03, space=1.4); box('a', 'steel', -4.0, z - .07, 0, 4.0, z + .07, .09, CHROM)
    for x, h, r in ((-2.5, 1.1, .5), (-2.0, .9, .34), (.3, 1.25, .55), (2.6, 1.0, .42)): ball((x, z + .02, h), r, (.13, .10, .08), 14, 8, (1, .06, .75))
    for k, (x, h) in enumerate(((-3.3, 1.5), (-.7, 1.45), (2.05, 1.5), (3.3, 1.2))):
        for i in range(26 - 4 * k): beam('a', 'plain', (x - .45 + .055 * i, z + .028, h + .0), (x - .45 + .055 * i, z + .028, h + .17), .008, .004, (.48, .46, .40)) if i % 5 != 4 else beam('a', 'plain', (x - .45 + .055 * (i - 4), z + .03, h + .02), (x - .45 + .055 * i, z + .03, h + .15), .008, .004, (.48, .46, .40), up=(0, 1, 0))
    label('LET US OUT', 0, z + .03, 2.35, .62, (.36, .06, .04), font='Stencil', thick=.004, tilt=.03)
piece('wk_rollgate', rollgate, BOTH)
def horn():
    """a loudspeaker on its mast. It is never quite silent"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .12)], .30, MARBD, 14); pipe('a', 'steel', [(0, 0, .1), (0, 0, 3.5)], .05, CHROM, 9); box('a', 'steel', -.10, -.08, 3.3, .10, .08, 3.55, (.2, .2, .19))
    for dx, dz in ((1, 0), (0, 1), (-.7, -.7)): pipe('a', 'steel', [(dx * .08, dz * .08, 3.48), (dx * .25, dz * .25, 3.49), (dx * .48, dz * .48, 3.50), (dx * .55, dz * .55, 3.50)], [.05, .08, .24, .28], CRM, 18, cap=False); pipe('a', 'plain', [(dx * .30, dz * .30, 3.49), (dx * .32, dz * .32, 3.49)], .11, (.02, .02, .02), 14)
    ball((.0, .10, 3.2), .03, GLOWC, 7, 5, mat='nr')
piece('wk_horn', horn, glow=LIT)
def bin_(): pipe('a', 'steel', [(0, 0, 0), (0, 0, .78)], [.24, .27], CHROM, 16); pipe('a', 'plain', [(0, 0, .78), (0, 0, .80)], .24, (.02, .02, .02), 16); torus('a', 'steel', (0, 0, .79), .27, .025, ORNG, 2, 22, 6); rubbish(7, -.14, -.14, .14, .14, .05); moved(lambda: rubbish(6, -.16, -.16, .16, .16, .08), at=(0, 0, .74))
piece('wk_bin', bin_)
def ropes(): [(pipe('a', 'brass', [(x, 0, 0), (x, 0, .04), (x, 0, .95)], [.17, .03, .025], GOLDD, 12), ball((x, 0, 1.0), .05, GOLD, 9, 7, mat='brass')) for x in (-1.4, 0, 1.4)]; [pipe('a', 'plain', [(x + 1.4 * i / 8, 0, .88 - .30 * math.sin(math.pi * i / 8)) for i in range(9)], .028, VELV, 7) for x in (-1.4, 0)]
piece('wk_ropes', ropes, BOTH)
def corner(h, top):
    """where two rear walls meet: a pier as high as they are"""
    def b():
        box('a', 'plain', -.5, -.5, 0, .5, .5, h, tone(ASHY, .05)); box('a', 'plain', -.5, -.5, 0, .52, .52, .30, MARBD); box('a', 'plain', -.5, -.5, h, .56, .56, h + .12, top); box('a', 'plain', -.5, -.5, h - .5, .53, .53, h - .38, CHROM)
    return b
piece('wk_corner_s', corner(4.88, CRM)); piece('wk_corner_l', corner(7.03, CRM))
def arch():
    """one of the gates that ring when something is carried out which has not been paid for: one walks between two of them"""
    box('a', 'plain', -.52, -.13, 0, .52, .13, .09, MARBD); rbox(-.48, -.055, .08, .48, .055, 1.62, CRM, .05); box('a', 'plain', -.36, -.062, .30, .36, .062, 1.30, tone(TEAL, .05)); [pipe('a', 'plain', [(x, s * .066, .36), (x, s * .066, 1.24)], .008, CHROM, 5) for x in (-.24, -.12, 0, .12, .24) for s in (-1, 1)]
    for s in (-1, 1): label('UNPAID?', 0, s * .066, 1.40, .15, (.40, .06, .03), font='Barlow', thick=.004) if s > 0 else None
    box('a', 'plain', -.16, -.07, 1.60, .16, .07, 1.66, MARBD); rbox(-.13, -.06, 1.64, .13, .06, 1.78, GLOWC, .04, mat='nr'); rubbish(5, -.5, -.45, .5, .45, .02)
piece('wk_arch', arch, BOTH, LIT)

# ---------------------------------------------------------------- walls of the departments: four metres by five
def dwall(k, v):
    def b():
        z = -.34; w = lambda c, h0, h1, m='plain': box('a', m, -2, -.5, h0, 2, z, h1, c, .025)
        if k == 'home':                                                     # walnut below, a paper of big rings above, lamps like drops
            w(WALN, 0, 1.0, 'wood'); w((.36, .27, .12) if v == 'a' else (.13, .20, .17), 1.0, 4.7); bar(-2, 2, 1.0, z, OAKD, .07, .05, 'wood'); bar(-2, 2, 0, z, OAKD, .14, .04, 'wood')
            for i in range(4):
                for j in range(3): x, h = -1.5 + i, 1.62 + 1.05 * j; [pipe('a', 'plain', [(x, z - .01, h), (x, z + .004 + .002 * q, h)], r, c, 20) for q, (r, c) in enumerate(((.42, (.44, .17, .05) if v == 'a' else (.06, .11, .10)), (.30, (.44, .34, .18) if v == 'a' else (.20, .29, .23)), (.17, BROWN)))]
            if v == 'a': framed(-.95, .95, 1.9, 3.3, z + .01, OAKD, .08, .05, 'wood', LINEN); label('LIVE', 0, z + .03, 2.90, .62, BROWN, thick=.006); label('NICELY', 0, z + .03, 2.28, .58, ORNG, thick=.006)
            else: [pipe('a', 'plain', [(x, z + .45, 4.7), (x, z + .45, 3.5)], .010, INK, 4) for x in (-1, 1)]; [pipe('a', 'plain', [(x, z + .45, 3.5), (x, z + .45, 3.42), (x, z + .45, 3.16)], [.05, .16, .27], ORNG, 16) for x in (-1, 1)]; [ball((x, z + .45, 3.18), .11, GLOWC, 10, 7, mat='glow') for x in (-1, 1)]
        elif k == 'food':                                                   # white tiles, a frieze of fruit
            w((.40, .41, .36), 0, 4.7); [box('a', 'plain', -2, z, .2 * i - .004, 2, z + .006, .2 * i + .004, (.22, .22, .19)) for i in range(1, 16)]; [box('a', 'plain', -2 + .2 * i - .004, z, 0, -2 + .2 * i + .004, z + .005, 3.1, (.22, .22, .19)) for i in range(20)]; box('a', 'plain', -1.995, z, 3.102, 1.995, z + .03, 4.298, (.05, .15, .13), .02); bar(-2, 2, 3.06, z, CHROM, .05, .06, 'steel'); bar(-2, 2, 4.28, z, CHROM, .05, .06, 'steel')
            if v == 'a':
                for x, h, r, c in ((-1.35, 3.6, .36, (.42, .07, .04)), (-.55, 3.66, .30, (.44, .25, .05)), (.85, 3.62, .33, (.18, .28, .07)), (1.45, 3.55, .25, (.42, .07, .04))): ball((x, z + .03, h), r, c, 16, 10, (1, .25, 1)); pipe('a', 'plain', [(x, z + .1, h + r * .9), (x + .05, z + .1, h + r * 1.25)], .018, BROWN, 5)
                pipe('a', 'plain', [(-.1, z + .1, 3.9), (.1, z + .1, 3.55), (.42, z + .1, 3.42)], [.03, .09, .03], MUST, 8)
            else: label('BREAD  MILK  MEAT', 0, z + .05, 3.70, .48, CRM, thick=.02)
            for _ in range(5): x, h = R.randrange(-9, 9) * .2, R.randrange(1, 14) * .2; box('a', 'plain', x + .01, z, h + .01, x + .19, z + .008, h + .19, (.14, .125, .10))
        elif k == 'toys':                                                   # a painted sky over painted hills
            w((.10, .23, .33), 0, 4.7); H = lambda x, s: .9 + .30 * math.sin(x * 1.6 + s) + .12 * math.sin(x * 3.7 + s * 2)
            for s, c, e in ((0.0, (.13, .25, .09), .45), (2.0, (.20, .30, .09), 0)): face('a', 'plain', [(-2, z + .006 - e * .006, 0)] + [(-2 + .2 * i, z + .006 - e * .006, H(-2 + .2 * i, s * 0) + e * (1 - math.sin(i * .31) * .5)) for i in range(21)] + [(2, z + .006 - e * .006, 0)], c)
            for x, h in (((-1.0, 3.6), (.9, 2.9)) if v == 'a' else ((.4, 3.9),)): [disc(x + dx, z + .012 + .002 * i, h + dh, r, (.45, .44, .38), n=16) for i, (dx, dh, r) in enumerate(((-.35, 0, .28), (0, .12, .36), (.38, 0, .28), (.05, -.10, .30)))]
            if v == 'a': disc(1.2, z + .01, 4.0, .38, (.46, .33, .06), n=24); [beam('a', 'plain', (1.2 + .46 * math.cos(a), z + .01, 4.0 + .46 * math.sin(a)), (1.2 + .62 * math.cos(a), z + .01, 4.0 + .62 * math.sin(a)), .06, .004, (.46, .33, .06), up=(0, 1, 0)) for a in [i * .5236 for i in range(12)]]
            else:
                for i, c in enumerate(((.40, .06, .04), (.44, .24, .05), (.44, .36, .08), (.12, .28, .10), (.08, .20, .36))): r = 1.75 - .14 * i; pipe('a', 'plain', [(r * math.cos(math.pi * j / 20), z + .012, 1.3 + r * math.sin(math.pi * j / 20)) for j in range(21)], .068, c, 4)
            for _ in range(7): x, h = R.uniform(-1.8, 1.8), R.uniform(.25, 1.15); [pipe('a', 'plain', p, .012, INK, 4) for p in ([(x, z + .02, h), (x, z + .02, h + .22)], [(x - .1, z + .02, h - .12), (x, z + .02, h), (x + .1, z + .02, h - .12)], [(x - .12, z + .02, h + .13), (x + .12, z + .02, h + .15)])]; torus('a', 'plain', (x, z + .02, h + .29), .065, .012, INK, 1, 12, 4)
        elif k == 'style':                                                  # mirrors between black and gold, or a drape
            w((.065, .055, .06), 0, 4.7); [post(x, 0, 4.5, z, GOLDD, .05, .05, 'brass') for x in (-2, -.025, 1.95)]; bar(-2, 2, 4.5, z, GOLDD, .07, .07, 'brass'); bar(-2, 2, .1, z, GOLDD, .05, .05, 'brass')
            if v == 'a': [box('a', 'mirror', a, z - .01, .2, c, z + .008, 3.5, (.3, .36, .36)) for a, c in ((-1.9, -.08), (.08, 1.9))]; [pipe('a', 'plain', p, .006, (.02, .02, .02), 4) for p in ([(-1.5, z + .012, 3.4), (-1.1, z + .012, 2.2), (-1.4, z + .012, 1.2), (-.9, z + .012, .3)], [(-1.1, z + .012, 2.2), (-.1, z + .012, 1.7)])]; [box('a', 'ny', a, z, 3.62, c, z + .05, 3.70, GLOWC) for a, c in ((-1.9, -.08), (.08, 1.9))]
            else: cloth(-1.9, -.1, .15, 4.3, z + .12, (.17, .03, .05), 7, .07, .05, None); cloth(.1, 1.9, .15, 4.3, z + .12, (.17, .03, .05), 7, .07, .22, (1.75, 1.7)); box('a', 'plain', .2, z - .01, .2, 1.85, z + .004, 4.3, (.02, .018, .02)); label('AUTUMN', .98, z + .02, 3.2, .42, GOLD, thick=.006)
        else:                                                               # radio: perforated boards, lines of light that still go round
            w((.13, .11, .10), 0, 4.7); [box('a', 'plain', -2 + 1.0 * i + .02, z, .15, -2 + 1.0 * (i + 1) - .02, z + .03, 3.3, (.19, .15, .12) if (i + (v == 'a')) % 2 else (.16, .17, .165), .05) for i in range(4)]
            for i in range(4):
                for j in range(13): [box('a', 'plain', -1.9 + i + .115 * q, z + .03, .3 + .22 * j, -1.86 + i + .115 * q, z + .032, .34 + .22 * j, (.03, .03, .03), .05) for q in range(8)]
            for j, (m, h) in enumerate((('nr', 3.55), ('nt', 3.80), ('ny', 4.05))): tube([(-2, z + .05, h), (-.6, z + .05, h), (-.3, z + .05, h + .25), (.3, z + .05, h + .25), (.6, z + .05, h), (2, z + .05, h)], m if (j + (v == 'a')) % 3 else 'plain', .025)
            if v == 'a': box('a', 'plain', -.85, z + .03, 1.5, .85, z + .12, 2.6, MARBD); label('SOUND', 0, z + .14, 2.28, .46, ORNG, thick=.01); label('OF TOMORROW', 0, z + .14, 1.80, .25, CRM, thick=.01)
        if k != 'radio': bar(-2, 2, 4.7, z - .05, CRM if k != 'style' else GOLDD, .14, .18)
        else: bar(-2, 2, 4.7, z - .05, CHROM, .14, .18, 'steel')
    return b
for k in ('home', 'food', 'toys', 'style', 'radio'):
    for v in 'ab': piece('wk_w_%s_%s' % (k, v), dwall(k, v), BOTH, LIT if (k, v) in (('home', 'b'), ('style', 'a'), ('radio', 'a'), ('radio', 'b')) else None)

# ---------------------------------------------------------------- the food hall
def till():
    """a till with its belt; the people of the Tills sit behind it as their grandparents did"""
    box('a', 'plain', -1.65, -.42, 0, 1.65, .30, .12, MARBD); box('a', 'plain', -1.6, -.38, .12, 1.6, .26, .84, CRM, .03); box('a', 'steel', -1.66, -.44, .84, 1.66, .32, .90, CHROM); box('a', 'plain', -1.55, -.28, .90, .25, .18, .912, (.035, .035, .035)); [box('a', 'plain', -1.5 + .22 * i, -.28, .913, -1.47 + .22 * i, .18, .916, (.06, .06, .06)) for i in range(8)]
    box('a', 'plain', -1.58, .261, .40, 1.58, .27, .56, ORNG); label('TILL', -.9, .275, .67, .15, TEAL, thick=.004); box('a', 'plain', .42, -.36, .90, .92, .0, 1.02, (.24, .23, .20)); box('a', 'plain', .46, -.30, 1.02, .88, -.06, 1.30, (.28, .27, .23)); face('a', 'plain', [(.50, -.055, 1.05), (.84, -.055, 1.05), (.84, -.10, 1.26), (.50, -.10, 1.26)], (.05, .07, .05)); [box('a', 'plain', .48 + .07 * (i % 5), .01 - .07 * (i // 5), 1.0, .53 + .07 * (i % 5), .05 - .07 * (i // 5), 1.045, (.40, .38, .30)) for i in range(15)]
    pipe('a', 'steel', [(1.35, -.30, .9), (1.35, -.30, 2.25)], .025, CHROM, 7); box('a', 'plain', 1.14, -.38, 2.0, 1.56, -.22, 2.36, TEAL); global TURN; [label('3', 1.35, -.21, 2.18, .32, CRM, thick=.01)]
    for x, z in ((-1.3, -.1), (-1.12, .05), (-.82, -.05), (-.3, -.12), (-.1, .06)): tin(x, z, .917)
    carton(-.58, -.02, .917, .18, .09, .24); box('a', 'plain', .95, -.2, .9, 1.55, .2, .93, CHROM); papers(4, 1.0, -.1, 1.4, .15, .94, .05); legs((.62, .95), (-.95, -.62), 0, .46); box('a', 'plain', .58, -.99, .46, .99, -.58, .52, ORNG)
four('wk_till', till)
def shelfrow(k):
    """four metres of shelf, open on both sides, as high as a man's chin. a: nearly bare; b: what the Tills still sell, sorted by colour; c: plundered, with a fire's black on it"""
    def b():
        col = (.34, .33, .29) if k != 'c' else (.22, .20, .18); box('a', 'plain', -1.95, -.42, 0, 1.95, .42, .14, TEAL if k != 'c' else MARBD, .05); box('a', 'steel', -1.95, -.02, .14, 1.95, .02, 1.72, col)
        for x in (-1.95, -.65, .65, 1.93): box('a', 'steel', x - .02, -.40, .1, x + .02, .40, 1.76, CHROM if k != 'c' else ASHY)
        for j, h in enumerate((.14, .55, .96, 1.37)):
            for i in range(3):
                x0 = -1.93 + 1.3 * i; drop = .12 if k == 'c' and (i, j) in ((1, 2), (2, 1)) else 0
                face('a', 'steel', [(x0, -.40, h + .03), (x0 + 1.27, -.40, h + .03 - drop), (x0 + 1.27, .40, h + .03 - drop), (x0, .40, h + .03)], col); box('a', 'plain', x0, .395, h - drop * .5, x0 + 1.27, .41, h + .06 - drop * .5, (.40, .38, .30) if k != 'c' else ASHY)
                n = dict(a=.10, b=.82, c=.05)[k]; x = x0 + .07; c = R.choice(((.36, .06, .04), (.42, .30, .07), (.07, .17, .10), (.10, .14, .26), (.40, .36, .27), (.40, .16, .04)))
                while x < x0 + 1.2:
                    if R.random() < n:
                        if (i + j) % 3 == 0: carton(x + .05, .27, h + .035 - drop, .13, .16, R.uniform(.18, .27), c); x += .15
                        else: tin(x + .03, .30, h + .035 - drop, .046, R.uniform(.09, .15), c); (R.random() < .5) and tin(x + .03, .19, h + .035 - drop, .046, .12, c); x += .105
                    else: x += .11
        box('a', 'plain', -1.97, -.42, 1.74, 1.97, .42, 1.78, TEAL if k != 'c' else ASHY)
        if k == 'b': box('a', 'plain', -.5, .40, 1.79, .5, .42, 2.0, (.42, .33, .06)); label('3 CAPS. NO ASKING.' if 0 else 'TWO PER HEAD', 0, .43, 1.89, .13, INK, thick=.003)
        if k == 'c': rubbish(26, -1.9, .3, 1.9, 1.1, .07); [tin(R.uniform(-1.8, 1.8), R.uniform(.5, .95), 0) for _ in range(5)]
    return b
for k in 'abc': piece('wk_shelf_' + k, shelfrow(k), BOTH)
def freezer():
    """a chest freezer, its glass lids blind. In some of them somebody grows mushrooms"""
    box('a', 'plain', -1.5, -.52, 0, 1.5, .52, .14, MARBD); box('a', 'plain', -1.48, -.50, .14, 1.48, .50, .86, LINEN, .03); box('a', 'steel', -1.53, -.55, .86, 1.53, .55, .94, CHROM); box('a', 'plain', -1.43, -.45, .80, 1.43, .45, .945, (.05, .05, .045)); box('a', 'plain', -1.48, .501, .48, 1.48, .512, .66, (.08, .20, .30)); label('FROZEN', -.7, .52, .57, .15, CRM, thick=.003)
    for _ in range(40): x, z = R.uniform(-1.35, 1.35), R.uniform(-.38, .38); h = R.uniform(.03, .10); pipe('a', 'plain', [(x, z, .94), (x, z, .945 + h)], .012, (.42, .38, .30), 5); pipe('a', 'plain', [(x, z, .94 + h), (x, z, .96 + h), (x, z, .985 + h)], [.05, .045, .01], R.choice(((.32, .20, .12), (.40, .30, .20))), 8)
    for a, b in ((-1.45, -.5), (.53, 1.46)): box('a', 'pane', a, -.47, .99, b, .47, 1.0, (.20, .27, .27)); [box('a', 'steel', x - .02, -.49, .97, x + .02, .49, 1.02, CHROM) for x in (a, b)]
piece('wk_freezer', freezer, BOTH)
def cooler(v):
    """the cooling shelves along the wall: light that has not gone out, and nothing in them that one would eat"""
    def b():
        box('a', 'plain', -1.98, -.5, 0, 1.98, .42, .30, TEAL, .04); box('a', 'plain', -1.97, -.49, .3, 1.97, -.38, 2.1, (.32, .33, .30) if v == 'a' else (.10, .11, .11)); box('a', 'plain', -1.98, -.5, 2.05, 1.98, .36, 2.35, TEAL, .04); box('a', 'glow' if v == 'a' else 'plain', -1.9, .18, 2.035, 1.9, .30, 2.048, GLOWC if v == 'a' else ASHY); [box('a', 'steel', s * 1.97 - .03, -.5, .29, s * 1.97 + .03, .40 if 0 else .34, 2.06, CHROM) for s in (-1, 1)]
        label('DAIRY' if v == 'a' else 'MEAT', 0, .375, 2.2, .20, CRM, thick=.006, space=1.3)
        for j, (h, d) in enumerate(((.32, .38), (.78, .26), (1.20, .18), (1.60, .10))):
            box('a', 'steel', -1.94, -.38, h, 1.94, d, h + .025, CHROM); x = -1.85
            while x < 1.8:
                if R.random() < (.42 if v == 'a' else .22):
                    if v == 'a': pipe('a', 'plain', [(x, d - .10, h + .03), (x, d - .10, h + .16), (x, d - .10, h + .20), (x, d - .10, h + .24)], [.04, .04, .018, .018], R.choice(((.42, .42, .36), (.30, .33, .22), (.38, .36, .26))), 8)
                    else: box('a', 'plain', x - .06, d - .2, h + .026, x + .10, d - .04, h + .06, R.choice(((.10, .05, .035), (.12, .11, .05))))
                x += .17
        pipe('a', 'plain', [(-1.9, .41, .33), (1.9, .41, .33)], .03, ORNG, 7)
    return b
for v in 'ab': piece('wk_cooler_' + v, cooler(v), BOTH, LIT if v == 'a' else None)
def trolley_at(x0, z0, tipped=0):
    """one shopping trolley, its front to +x"""
    c = (.33, .34, .33); B = [(-.42, -.26, .46), (.42, -.18, .52), (.42, .18, .52), (-.42, .26, .46)]; T = [(-.50, -.29, .98), (.46, -.21, .94), (.46, .21, .94), (-.50, .29, .98)]; P = lambda p: (x0 + p[0], z0 + p[1], p[2])
    for A in (B, T): pipe('a', 'steel', [P(q) for q in A + A[:1]], .012, c, 5)
    for i in range(4):
        a, b, d, e = B[i], B[(i + 1) % 4], T[i], T[(i + 1) % 4]; n = 8 if i % 2 == 0 else 5; [pipe('a', 'steel', [P([a[j] + (b[j] - a[j]) * k / n for j in range(3)]), P([d[j] + (e[j] - d[j]) * k / n for j in range(3)])], .006, c, 4) for k in range(n + 1)]; [pipe('a', 'steel', [P([a[j] + (d[j] - a[j]) * f for j in range(3)]), P([b[j] + (e[j] - b[j]) * f for j in range(3)])], .006, c, 4) for f in (.33, .66)]
    [pipe('a', 'steel', [P((-.40 + .1 * k, -.25 + .008 * k, .465 + .007 * k)), P((-.40 + .1 * k, .25 - .008 * k, .465 + .007 * k))], .006, c, 4) for k in range(9)]; pipe('a', 'plain', [P((-.58, -.28, 1.03)), P((-.58, .28, 1.03))], .022, ORNG, 7)
    for s in (-1, 1): pipe('a', 'steel', [P((-.58, s * .28, 1.03)), P((-.48, s * .27, .9)), P((-.36, s * .24, .16)), P((.46, s * .20, .14))], .014, c, 6); [pipe('a', 'plain', [P((x, s * z - .015, .06)), P((x, s * z + .015, .06))], .06, (.05, .05, .05), 10) for x, z in ((-.36, .24), (.44, .19))]
def trolley(): trolley_at(0, 0); tin(.1, .05, .5); carton(-.15, 0, .5, .2, .14, .25); rubbish(4, -.3, -.1, .3, .1, .05)
piece('wk_trolley', trolley, BOTH)
piece('wk_trolley_t', lambda: moved(lambda: trolley_at(0, 0), (84, 0, 20), (.1, -.35, .28)), BOTH)
def trolleys(): [trolley_at(-.95 + .30 * i, R.uniform(-.01, .01)) for i in range(8)]
piece('wk_trolleys', trolleys, BOTH)
def barricade():
    """trolleys, pallets and a till, wired to each other: the Tills trust nobody after closing time"""
    for x, z, rot, h in ((-1.4, .1, (88, 0, 15), .30), (-.4, -.1, (0, 78, -20), .45), (.6, .15, (92, 10, 200), .32), (1.5, -.05, (0, -80, 40), .45)): moved(lambda: trolley_at(0, 0), rot, (x, z, h))
    for x, a in ((-1.0, 62), (.1, 70), (1.1, 64)): moved(lambda: [beam('a', 'wood', (-.5, -.4 + .2 * i, .05), (.5, -.4 + .2 * i, .05), .11, .02, tone(OAK, .2)) for i in range(5)] + [beam('a', 'wood', (e, -.45, 0), (e, .45, 0), .09, .08, OAKD) for e in (-.45, 0, .45)], (a, 0, 0), (x, .42, .42))
    for k in range(3): P = [(-1.9 + 3.8 * i / 50, .35 + .18 * math.sin(i * 1.3 + k), .35 + .4 * k + .15 * math.cos(i * 1.3 + k)) for i in range(51)]; pipe('a', 'steel', P, .008, IRON, 4)
    box('a', 'plain', -.55, .52, .62, .55, .535, 1.0, LINEN); label('CLOSED', 0, .54, .81, .26, (.38, .05, .03), font='Stencil', thick=.003)
piece('wk_barricade', barricade, BOTH)
def fruit():
    """the fruit stand: an awning of green stripes; it sells roots, mushrooms and rats' plums now"""
    for s in (-1, 1): pipe('a', 'steel', [(s * 1.4, -.5, 0), (s * 1.4, -.5, 2.45)], .03, CHROM, 7); pipe('a', 'steel', [(s * 1.4, .6, 0), (s * 1.4, .6, 2.0)], .03, CHROM, 7)
    for i in range(12): a = -1.5 + .25 * i; c = (.10, .20, .08) if i % 2 else LINEN; face('a', 'plain', [(a, -.6, 2.5), (a + .25, -.6, 2.5), (a + .25, .85, 1.98), (a, .85, 1.98)], tone(c, .08)); face('a', 'plain', [(a, .85, 1.98), (a + .25, .85, 1.98), (a + .22, .86, 1.80), (a + .03, .86, 1.80)], tone(c, .08))
    for j, (z0, z1, h) in enumerate(((-.5, -.1, 1.0), (-.1, .32, .75), (.32, .74, .5))):
        box('a', 'wood', -1.4, z0, 0, 1.4, z1, h - .06, OAKD if j % 2 else OAK)
        for i in range(4):
            x = -1.38 + .69 * i; [box('a', 'wood', *q, tone(OAK, .2)) for q in ((x, z0, h - .06, x + .66, z0 + .02, h + .1), (x, z1 - .02, h - .06, x + .66, z1, h + .1), (x, z0 + .02, h - .06, x + .02, z1 - .02, h + .1), (x + .64, z0 + .02, h - .06, x + .66, z1 - .02, h + .1))]; t = (i * 2 + j * 3) % 6
            if t == 5: continue
            for _ in range(20):
                a, b = R.uniform(x + .08, x + .58), R.uniform(z0 + .08, z1 - .08); r = R.uniform(.035, .06)
                if t in (0, 1): ball((a, b, h + R.uniform(-.01, .07)), r, ((.30, .16, .07), (.22, .05, .09))[t], 8, 6)
                elif t == 2: pipe('a', 'plain', [(a, b, h), (a + R.uniform(-.1, .1), b + .05, h + .05), (a + R.uniform(-.15, .15), b + .1, h + .03)], [.012, .03, .008], (.38, .24, .10), 6)
                elif t == 3: pipe('a', 'plain', [(a, b, h), (a, b, h + .06), (a, b, h + .10)], [.02, .055, .01], (.40, .34, .25), 8)
                else: ball((a, b, h + .02), r * 1.3, (.13, .20, .06), 8, 6, (1, 1, .8))
    for i in range(3): box('a', 'plain', -1.05 + .69 * i * 1.5, .745, .52, -.75 + .69 * i * 1.5, .755, .70, (.44, .40, .30)); label(str((4, 7, 9)[i]), -.9 + 1.035 * i, .758, .61, .15, INK, thick=.002)
piece('wk_fruit', fruit, BOTH)
def pyramid():
    """tins piled up for the sale of the century. Nobody has ever dared to take one from below"""
    c = (.36, .06, .04)
    for j in range(7):
        n = 7 - j
        for a in range(n):
            for b in range(n): (a in (0, n - 1) or b in (0, n - 1)) and tin(-.135 * (n - 1) / 2 + .135 * a, -.135 * (n - 1) / 2 + .135 * b, .12 + .165 * j, .065, .16, tone(c if (a + b + j) % 5 else CRM, .1))
    box('a', 'plain', -.56, -.56, 0, .56, .56, .12, ORNG); box('a', 'plain', -.3, .50, .14, .3, .515, .44, CRM); label('1 + 1', 0, .52, .29, .22, (.40, .05, .03), thick=.003)
piece('wk_tins', pyramid)
def coldwall(v):
    """the cold store from inside: white panels, rime that has never gone; b has the hooks"""
    def b():
        z = -.36; [box('a', 'plain', -2 + .8 * i + .006, -.5, 0, -2 + .8 * (i + 1) - .006, z + .004 * (i % 2), 4.4, tone((.36, .39, .40), .04)) for i in range(5)]; box('a', 'steel', -2, -.5, 4.4, 2, z + .12, 4.6, CHROM)
        for i in range(34):
            x = R.uniform(-1.9, 1.9); h = R.choice((R.uniform(0, .5), 4.4 - R.uniform(0, .5))); r = R.uniform(.12, .5); ball((x, z, h), r, (.46, .50, .52), 9, 6, (1.3, .12, .55))
        if v == 'a': [pipe('a', 'plain', [(R.uniform(-1.9, 1.9),) * 1 + (z + .1, 4.4), ], .01, CRM) if 0 else None]; [(lambda x, l: pipe('a', 'glass', [(x, z + .10, 4.42), (x, z + .11, 4.42 - l * .5), (x, z + .11, 4.42 - l)], [.035, .022, .003], (.40, .47, .50), 6))(R.uniform(-1.9, 1.9), R.uniform(.2, .8)) for _ in range(22)]
        else:
            pipe('a', 'steel', [(-2, z + .55, 3.1), (2, z + .55, 3.1)], .045, IRON, 8); [pipe('a', 'steel', [(x, z + .1, 3.25), (x, z + .55, 3.2), (x, z + .55, 3.1)], .03, IRON, 6) for x in (-1.6, 1.6)]
            for i, x in enumerate((-1.4, -.7, .1, .8, 1.5)):
                pipe('a', 'steel', [(x, z + .55, 3.1), (x, z + .55, 2.9), (x + .05, z + .6, 2.82), (x, z + .66, 2.86)], .014, CHROM, 6)
                if i in (0, 3): pipe('a', 'plain', [(x, z + .6, 2.85), (x, z + .6, 2.6), (x + .02, z + .6, 2.1), (x, z + .6, 1.55), (x, z + .6, 1.25)], [.05, .17, .24, .19, .05], LINEN, 12); [torus('a', 'plain', (x + .01, z + .6, h), r, .014, (.30, .27, .20), 2, 12, 5) for h, r in ((2.5, .19), (2.2, .235), (1.9, .23), (1.6, .2))]
        rubbish(10, -1.8, z + .1, 1.8, z + .7, .06, (.46, .50, .52))
    return b
for v in 'ab': piece('wk_cold_' + v, coldwall(v), BOTH)
def nest():
    """what nests in the cold store has carried together: cling film, cartons, coats, trolleys, bones"""
    n = 44
    for i in range(190):
        a, r = R.uniform(0, 6.28), R.uniform(1.25, 2.35); h = max(0, .75 - abs(r - 1.75) * 1.1) * R.uniform(.3, 1.1); l = R.uniform(.3, .8); t = a + 1.57 + R.uniform(-.6, .6); x, z = r * math.cos(a), r * math.sin(a); c = R.choice(((.38, .36, .31), (.30, .24, .17), (.24, .15, .09), (.10, .12, .14), (.36, .08, .05), (.42, .44, .44)))
        if i % 5 == 0: pipe('a', 'plain', [(x, z, h), (x + l * .5 * math.cos(t), z + l * .5 * math.sin(t), h + .08), (x + l * math.cos(t), z + l * math.sin(t), h * .8)], [.05, .025, .045], (.44, .40, .31), 7)
        else: beam('a', 'plain', (x - l / 2 * math.cos(t), z - l / 2 * math.sin(t), h), (x + l / 2 * math.cos(t), z + l / 2 * math.sin(t), h + R.uniform(-.1, .25)), R.uniform(.08, .30), .02, c, up=(R.uniform(-.5, .5), R.uniform(-.5, .5), 1))
    for i in range(60): a, r = R.uniform(0, 6.28), R.uniform(0, 1.35); x, z = r * math.cos(a), r * math.sin(a); face('a', 'plain', [(x + .22 * math.cos(k * 1.57 + a), z + .22 * math.sin(k * 1.57 + a), .03 + .10 * r ** 2 + R.uniform(0, .05)) for k in range(4)], tone((.34, .32, .28), .3))
    for x, z, s in ((-.45, .1, 1), (.1, -.25, .85), (.25, .4, .95), (-.1, .55, .7)): ball((x, z, .26 * s), .25 * s, (.36, .38, .33), 14, 10, (1, .9, 1.25)); [ball((x + R.uniform(-.2, .2) * s, z + .2 * s, .2 * s + R.uniform(-.1, .2)), .03, (.20, .16, .13), 6, 5) for _ in range(5)]
    moved(lambda: trolley_at(0, 0), (80, 0, 60), (-1.7, -.9, .35)); ball((1.5, 1.2, .35), .10, (.46, .43, .34), 12, 9, (1, 1, 1.1)); [ball((1.5 + e, 1.29, .36), .026, (.02, .02, .02), 6, 5) for e in (-.035, .035)]
piece('wk_nest', nest)
def pallet():
    """what the Tills keep for the winter, under a net"""
    [beam('a', 'wood', (-.6, -.5 + .2 * i, .12), (.6, -.5 + .2 * i, .12), .12, .025, tone(OAK, .2)) for i in range(6)]; [beam('a', 'wood', (x, -.55, .06), (x, .55, .06), .1, .1, OAKD) for x in (-.5, 0, .5)]
    for j in range(4):
        for a in range(3):
            for b in range(2): (j == 3 and R.random() < .4) or carton(-.38 + .38 * a, -.26 + .52 * b, .135 + .26 * j, .36, .49, .25, tone((.28, .20, .12), .15)); 
    [box('a', 'plain', -.50 + .38 * a, .505 - .02, .2 + .26 * j, -.28 + .38 * a, .498, .32 + .26 * j, R.choice((CRM, ORNG, TEAL))) for a in range(3) for j in range(3) if R.random() < .7]
piece('wk_pallet', pallet, BOTH)
def baskets(): [(box('a', 'plain', -.26 + .01 * i, -.18, .02 + .055 * i, .26 - .0 * i, .18, .05 + .055 * i, tone((.36, .06, .04), .1)), pipe('a', 'plain', [(-.24, .19, .07 + .055 * i), (.24, .19, .07 + .055 * i)], .012, (.42, .08, .05), 5)) for i in range(9)]; pipe('a', 'steel', [(-.22, 0, .5), (-.2, 0, .72), (.2, 0, .72), (.22, 0, .5)], .012, CHROM, 5)
piece('wk_baskets', baskets)

# ---------------------------------------------------------------- the furniture store: rooms with two walls, in which families have lived for five generations
def partition(k):
    """a show-room wall, two and a half metres high, four long"""
    PAP = dict(a=((.33, .25, .12), (.42, .33, .17)), b=((.12, .19, .17), (.17, .27, .24)), c=((.34, .17, .14), (.42, .25, .20)), d=((.40, .37, .29), (.33, .30, .22)))[k]
    def b():
        z = -.40; box('a', 'plain', -2, -.5, 0, 2, z, 2.55, PAP[0], .02); box('a', 'wood', -2.01, -.51, 2.55, 2.01, z + .02, 2.62, WALN); box('a', 'wood', -2, z, 0, 2, z + .03, .12, WALN)
        for i in range(20):
            x = -1.9 + .2 * i
            if k in 'ad': box('a', 'plain', x - .025, z, .12, x + .025, z + .003, 2.55, PAP[1], .06)
            else: [pipe('a', 'plain', [(x + .1 * (j % 2), z, .32 + .22 * j), (x + .1 * (j % 2), z + .003, .32 + .22 * j)], .062, PAP[1], 8 if k == 'b' else 4) for j in range(10) if x + .1 * (j % 2) < 1.95]
        if k == 'a':                                                        # a window that looks at a printed lake
            framed(-1.0, 1.0, .95, 2.15, z + .01, LINEN, .07, .06, 'wood'); box('a', 'plain', -.95, z + .005, 1.0, .95, z + .012, 2.12, (.20, .31, .38)); face('a', 'plain', [(-.95, z + .015, 1.0), (.95, z + .015, 1.0), (.95, z + .015, 1.34), (-.95, z + .015, 1.30)], (.07, .18, .24)); face('a', 'plain', [(-.95, z + .014, 1.3), (-.5, z + .014, 1.75), (-.2, z + .014, 1.5), (.25, z + .014, 1.95), (.95, z + .014, 1.36)], (.17, .24, .20)); post(-.03, .95, 2.15, z + .01, LINEN, .06, .05, 'wood'); cloth(-1.25, -.72, .7, 2.3, z + .10, (.38, .15, .05), 4, .04); cloth(.72, 1.25, .7, 2.3, z + .10, (.38, .15, .05), 4, .04); pipe('a', 'brass', [(-1.35, z + .1, 2.33), (1.35, z + .1, 2.33)], .018, GOLDD, 6)
        elif k == 'b':                                                      # their own pictures, and the pencil marks of the children's heights
            for x, h, w, g in ((-1.3, 1.2, .5, .6), (-.6, 1.45, .36, .46), (-.1, 1.15, .42, .34), (.55, 1.4, .5, .5)): framed(x, x + w, h, h + g, z + .005, WALN, .035, .03, 'wood', R.choice(((.36, .33, .26), (.30, .22, .15), (.20, .24, .22)))); ball((x + w / 2, z + .02, h + g * .6), .07, (.30, .22, .17), 8, 6, (1, .2, 1.2)); box('a', 'plain', x + w * .3, z + .018, h + .05, x + w * .7, z + .026, h + g * .45, R.choice(((.12, .10, .09), (.24, .07, .05), (.08, .13, .18))))
            for i in range(17): h = .75 + .055 * i + .01 * (i % 3); beam('a', 'plain', (1.5, z + .006, h), (1.62 + .05 * (i % 4), z + .006, h), .01, .004, INK)
        elif k == 'c':                                                      # a shelf with what one shows to guests
            for h in (1.15, 1.7): box('a', 'wood', -1.3, z, h, 1.3, z + .24, h + .035, WALN)
            for h in (1.19, 1.74):
                x = -1.2
                while x < 1.15:
                    t = R.random()
                    if t < .5: [box('a', 'plain', x + .045 * i, z + .03, h, x + .045 * i + .038, z + .18, h + R.uniform(.18, .26), R.choice(((.28, .06, .05), (.08, .14, .12), (.34, .27, .13), (.08, .10, .19), (.15, .09, .05)))) for i in range(R.randrange(3, 7))]; x += .33
                    elif t < .7: pipe('a', 'plain', [(x + .07, z + .12, h), (x + .07, z + .12, h + .08), (x + .07, z + .12, h + .2), (x + .07, z + .12, h + .25)], [.04, .08, .03, .05], R.choice((ORNG, TEAL, CRM)), 10); x += .24
                    elif t < .85: ball((x + .08, z + .12, h + .07), .07, GOLDD, 9, 7, mat='brass'); x += .22
                    else: x += .18
        else: box('a', 'plain', -.5, z, 1.25, .5, z + .012, 1.95, CRM); label('FAMILY', 0, z + .018, 1.78, .16, INK, thick=.003); label('BRAND' , 0, z + .018, 1.58, .22, (.36, .05, .03), thick=.003); label('FLOOR MODEL. DO NOT BUY.', 0, z + .018, 1.36, .075, INK, thick=.002); cloth(.9, 1.9, .05, 2.3, z + .1, (.12, .15, .12), 6, .05, .05); pipe('a', 'steel', [(.8, z + .1, 2.33), (1.95, z + .1, 2.33)], .015, CHROM, 5)
    return b
for k in 'abcd': piece('wk_part_' + k, partition(k), BOTH)
def sofa(c, w=2.1):
    def b():
        rbox(-w / 2, -.45, .14, w / 2, .42, .36, tuple(v * .8 for v in c), .05); [rbox(-w / 2 + .16 + (w - .32) / 3 * i + .005, -.20, .34, -w / 2 + .16 + (w - .32) / 3 * (i + 1) - .005, .44, .50, c, .07) for i in range(3)]; rbox(-w / 2, -.48, .30, w / 2, -.22, .88, tuple(v * .9 for v in c), .09); [rbox(s * (w / 2 - .09) - .10, -.46, .14, s * (w / 2 - .09) + .10, .44, .64, tuple(v * .88 for v in c), .08) for s in (-1, 1)]; legs((-w / 2 + .12, w / 2 - .12), (-.36, .34), 0, .15, WALN, .025, 'wood')
        rbox(-w / 2 + .22, -.20, .50, -w / 2 + .58, -.02, .82, ORNG if c[0] < .3 else TEAL, .07); cloth(w / 2 - .62, w / 2 - .22, .36, .90, -.195, (.34, .30, .22), 3, .02, .0, None, 12, 6); face('a', 'plain', [(w / 2 - .62, -.5, .895), (w / 2 - .22, -.5, .895), (w / 2 - .22, -.19, .895), (w / 2 - .62, -.19, .895)], (.34, .30, .22))
    return b
four('wk_sofa_a', sofa(AVOC)); four('wk_sofa_b', sofa((.30, .10, .05)))
def armchair():
    c = (.38, .24, .06); [pipe('a', 'plain', [(0, 0, .0), (0, 0, .04), (0, 0, .32)], [.30, .28, .05], CHROM, 16)]; rbox(-.36, -.30, .32, .36, .38, .50, c, .09); grid('a', 'plain', lambda u, v: (.44 * math.cos(math.pi * (1.12 + .76 * 1.0) - math.pi * 1.0 * u * 0 + 0) if 0 else .46 * math.sin((u - .5) * 3.7), -.06 - .42 * math.cos((u - .5) * 3.7), .36 + v * (.62 - .34 * abs(2 * u - 1) ** 2)), 24, 8, c, .03); grid('a', 'plain', lambda u, v: (.53 * math.sin((u - .5) * 3.7), -.06 - .49 * math.cos((u - .5) * 3.7), .34 + v * (.64 - .34 * abs(2 * u - 1) ** 2)), 24, 8, tuple(v * .75 for v in c), .03); pipe('a', 'plain', [(.495 * math.sin((u / 24 - .5) * 3.7), -.06 - .455 * math.cos((u / 24 - .5) * 3.7), .36 + .63 - .34 * abs(2 * u / 24 - 1) ** 2) for u in range(25)], .045, c, 8); rbox(-.20, -.30, .50, .20, -.16, .80, ORNG, .06)
four('wk_armchair', armchair)
def table_low():
    grid('a', 'wood', lambda u, v: (.72 * v * math.cos(6.2832 * u) * (1 + .12 * math.cos(12.566 * u)), .42 * v * math.sin(6.2832 * u), .42), 30, 2, WALN, .03); torus('a', 'plain', (0, 0, .40), .001, .001, WALN) if 0 else pipe('a', 'wood', [(.72 * math.cos(6.2832 * i / 30) * (1 + .12 * math.cos(12.566 * i / 30)), .42 * math.sin(6.2832 * i / 30), .405) for i in range(31)], .018, WALN, 6); [pipe('a', 'wood', [(x * .8, z * .8, .40), (x, z, 0)], [.025, .014], OAKD, 6) for x, z in ((-.55, -.28), (.55, -.28), (-.55, .28), (.55, .28))]
    pipe('a', 'plain', [(-.25, .05, .42), (-.25, .05, .50)], .045, ORNG, 10); pipe('a', 'plain', [(.02, -.1, .42), (.02, -.1, .48)], .04, CRM, 10); box('a', 'plain', .15, -.12, .42, .44, .10, .445, TEAL); box('a', 'plain', .17, -.10, .445, .42, .09, .465, (.34, .27, .13)); papers(2, -.1, .1, .1, .2, .425, .07)
piece('wk_table_low', table_low)
def dbed():
    """a show bed in which somebody was born"""
    box('a', 'wood', -.95, -1.1, .1, .95, 1.0, .32, WALN); rbox(-.90, -1.0, .30, .90, .98, .54, LINEN, .08); box('a', 'wood', -1.0, -1.16, .05, 1.0, -1.06, 1.15, WALN); [framed(a, a + .6, .5, 1.05, -1.06, OAKD, .04, .02, 'wood') for a in (-.95, -.30, .35)]; f = lambda u, v: (-.96 + 1.92 * u, -.42 + 1.46 * v, .565 + .018 * math.sin(u * 11 + v * 3) + .014 * math.sin(v * 13 + u * 4) - (0 if 0 < u < 1 and v < 1 else .28)); cols = ((.36, .11, .04), (.40, .28, .07), (.07, .17, .15), (.38, .34, .26), (.20, .08, .06)); grid('a', 'plain', f, 14, 12, CRM, .08, tint=lambda i, j: cols[(i // 2 * 3 + j // 2 * 2) % 5])
    [rbox(s * .44 - .34, -1.0, .52, s * .44 + .34, -.58, .70, CRM, .09) for s in (-1, 1)]; rbox(-.14, -.72, .58, .10, -.50, .80, (.28, .18, .10), .08); ball((-.02, -.60, .84), .085, (.28, .18, .10), 10, 8); [ball((-.02 + e, -.62, .91), .03, (.28, .18, .10), 7, 5) for e in (-.06, .06)]
piece('wk_dbed', dbed, BOTH)
def bunk():
    """bunks for four children in a room for two"""
    for x in (-1.0, 1.0):
        for z in (-.45, .45): box('a', 'wood', x - .04, z - .04, 0, x + .04, z + .04, 1.95, tone(OAK, .05))
    for h, c in ((.34, (.36, .07, .05)), (1.24, (.08, .18, .26))): box('a', 'wood', -1.0, -.45, h - .10, 1.0, .45, h, OAK); rbox(-.96, -.41, h, .96, .41, h + .14, LINEN, .05); rbox(-.5, -.42, h + .08, .97, .44, h + .20, c, .05); rbox(-.94, -.32, h + .12, -.58, .32, h + .24, CRM, .05)
    [box('a', 'wood', -1.0, .44, h, .40, .47, h + .07, OAK) for h in (1.52, 1.68)]; [pipe('a', 'wood', [(.52, .50, h), (.92, .50, h)], .02, OAKD, 6) for h in (.3, .6, .9, 1.2, 1.5)]; [pipe('a', 'wood', [(x, .50, 0), (x, .50, 1.75)], .022, OAKD, 6) for x in (.52, .92)]; cloth(-.98, -.2, .55, 1.18, .46, (.38, .30, .12), 4, .02, .1)
piece('wk_bunk', bunk, BOTH)
def kitchen():
    """a kitchen in petrol and orange, built for showing, used for a hundred years"""
    box('a', 'plain', -1.8, -.42, 0, 1.8, .18, .10, MARBD); box('a', 'plain', -1.8, -.42, .10, 1.8, .20, .86, TEAL, .03); box('a', 'plain', -1.83, -.44, .86, 1.83, .24, .91, CRM); [(framed(-1.78 + .6 * i, -1.22 + .6 * i, .14, .82, .205, tuple(v * 1.5 for v in TEAL), .02, .01), box('a', 'steel', -1.60 + .6 * i, .215, .74, -1.40 + .6 * i, .235, .76, CHROM)) for i in range(6)]
    box('a', 'plain', -1.8, -.48, .91, 1.8, -.42, 1.45, (.38, .36, .29)); [box('a', 'plain', -1.8 + .2 * i, -.421, .91 + .18 * j, -1.62 + .2 * i, -.414, 1.08 + .18 * j, R.choice((CRM, ORNG, MUST, CRM))) for i in range(18) for j in range(3)]; box('a', 'plain', -1.8, -.48, 1.45, .55, -.14, 2.1, ORNG, .03); [framed(-1.78 + .59 * i, -1.24 + .59 * i, 1.48, 2.07, -.135, tuple(v * 1.25 for v in ORNG), .02, .01) for i in range(4)]
    box('a', 'steel', .62, -.44, 1.5, 1.45, -.02, 1.62, CHROM); box('a', 'steel', .85, -.44, 1.62, 1.22, -.2, 2.3, CHROM); box('a', 'steel', .70, -.36, .905, 1.38, .16, .925, (.05, .05, .05)); [torus('a', 'steel', (x, z, .93), .11, .016, IRON, 2, 16, 5) for x in (.87, 1.21) for z in (-.22, .03)]; pipe('a', 'steel', [(.87, .03, .94), (.87, .03, 1.12)], .12, (.24, .07, .05), 14); pipe('a', 'steel', [(.87, .03, 1.12), (.87, .03, 1.14)], .125, CHROM, 14)
    box('a', 'steel', -1.05, -.34, .90, -.45, .12, .914, CHROM); box('a', 'plain', -1.0, -.30, .912, -.50, .08, .918, (.07, .07, .065)); pipe('a', 'steel', [(-.75, -.38, .91), (-.75, -.38, 1.16), (-.75, -.20, 1.20), (-.75, -.16, 1.12)], .016, CHROM, 7); [pipe('a', 'plain', [(-1.55 + .11 * i, -.2, .91), (-1.55 + .11 * i, -.2, 1.05 + .05 * (i % 3))], .045, R.choice((CRM, TEAL, ORNG)), 9) for i in range(4)]; [pipe('a', 'plain', [(-.2 + .05 * i, 0, .915 + .012 * i), (-.2 + .05 * i, 0, .925 + .012 * i)], .11, CRM, 14) for i in range(5)]; pipe('a', 'plain', [(.25 + .1 * i, -.40, 1.42) for i in range(2)], .01, CHROM); cloth(.15, .45, .45, .78, .245, LINEN, 3, .015, .1, None, 12, 5)
piece('wk_kitchen', kitchen, BOTH)
def dining():
    """a round table, four shells on chrome feet; the table is laid, the fifth plate is for whoever comes"""
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .03), (0, 0, .25), (0, 0, .72)], [.34, .30, .07, .07], CRM, 20); pipe('a', 'plain', [(0, 0, .72), (0, 0, .76)], .66, CRM, 32)
    for i in range(4):
        a = .785 + 1.5708 * i; x, z = .98 * math.cos(a), .98 * math.sin(a); c = ORNG if i % 2 else MUST; pipe('a', 'steel', [(x, z, 0), (x, z, .03), (x, z, .42)], [.22, .19, .03], CHROM, 14); pipe('a', 'plain', [(x, z, .42), (x, z, .46)], [.20, .25], c, 16); ca, sa = math.cos(a), math.sin(a); grid('a', 'plain', lambda u, v: (x + .25 * math.cos(a + (u - .5) * 2.2) * (1 + .1 * v), z + .25 * math.sin(a + (u - .5) * 2.2) * (1 + .1 * v), .45 + .40 * v * (1 - .3 * abs(2 * u - 1) ** 2)), 12, 6, c, .04)
        p = .42; pipe('a', 'plain', [(p * ca, p * sa, .76), (p * ca, p * sa, .775)], [.07, .13], LINEN, 16); pipe('a', 'plain', [(p * math.cos(a + .5), p * math.sin(a + .5), .76), (p * math.cos(a + .5), p * math.sin(a + .5), .85)], .032, TEAL, 8)
    pipe('a', 'plain', [(0, 0, .76), (0, 0, .78), (0, 0, .84), (0, 0, .90)], [.07, .12, .13, .05], TEAL, 14); pipe('a', 'plain', [(0, 0, .9), (.03, .02, 1.12)], .006, (.12, .16, .07), 4); ball((.03, .02, 1.14), .045, (.42, .25, .06), 8, 6)
piece('wk_dining', dining)
def wallunit():
    """the wall unit: television, records, the good glasses, and the urn with grandfather's grandfather"""
    box('a', 'wood', -1.9, -.46, .0, 1.9, .02, .50, WALN); [framed(-1.88 + .94 * i, -.96 + .94 * i, .05, .46, .025, OAKD, .03, .015, 'wood') for i in range(4)]; [box('a', 'brass', -1.44 + .94 * i, .035, .24, -1.38 + .94 * i, .06, .27, GOLDD) for i in range(4)]; box('a', 'wood', -1.9, -.48, .5, 1.9, -.44, 2.1, OAKD); [box('a', 'wood', x - .02, -.44, .5, x + .02, -.06, 2.1, WALN) for x in (-1.88, -.62, .62, 1.88)]; [box('a', 'wood', a, -.44, h, b, -.06, h + .03, WALN) for a, b, h in ((-1.88, 1.88, 2.08), (-1.86, -.64, 1.0), (-1.86, -.64, 1.52), (.64, 1.86, 1.0), (.64, 1.86, 1.52), (-.60, .60, 1.62))]
    box('a', 'plain', -.50, -.42, .52, .50, -.02, 1.24, (.12, .07, .04)); rbox(-.44, -.06, .58, .22, .0, 1.18, (.05, .075, .07), .05, 'glass'); [pipe('a', 'plain', [(.36, -.02, h), (.36, .015, h)], .045, CHROM, 10) for h in (1.05, .88)]; pipe('a', 'steel', [(0, -.2, 1.24), (-.25, -.2, 1.58)], .006, CHROM, 4); pipe('a', 'steel', [(0, -.2, 1.24), (.25, -.2, 1.58)], .006, CHROM, 4)
    for x0 in (-1.84, .68):
        for h in (.52, 1.03, 1.55):
            x = x0
            while x < x0 + 1.05:
                if R.random() < .68: w = .03; [box('a', 'plain', x + w * i, -.40, h, x + w * i + .026, -.14, h + R.uniform(.2, .32), R.choice(((.28, .06, .05), (.08, .14, .12), (.34, .27, .13), (.08, .10, .19), (.15, .09, .05)))) for i in range(6)]; x += .2
                else: pipe('a', 'glass' if h > 1.5 else 'plain', [(x + .08, -.2, h), (x + .08, -.2, h + .07), (x + .08, -.2, h + .18)], [.03, .07, .05], (.34, .36, .33) if h > 1.5 else ORNG, 10); x += .22
    pipe('a', 'brass', [(0, -.22, 1.65), (0, -.22, 1.70), (0, -.22, 1.86), (0, -.22, 1.94), (0, -.22, 1.97)], [.05, .09, .11, .05, .07], GOLDD, 14)
piece('wk_wallunit', wallunit, BOTH)
def rug(k):
    """a rug, a finger thick"""
    def b():
        if k == 'a':
            for i, (r, c) in enumerate(((1.45, BROWN), (1.15, ORNG), (.82, MUST), (.48, LINEN), (.24, BROWN))): pipe('a', 'plain', [(0, 0, .003), (0, 0, .012 + .004 * i)], r, c, 40)
        else:
            A, B2 = (((.28, .05, .04), (.07, .09, .14)) if k == 'b' else ((.12, .17, .13), (.36, .31, .20))); box('a', 'plain', -1.5, -1.0, .003, 1.5, 1.0, .012, A); box('a', 'plain', -1.36, -.86, .011, 1.36, .86, .015, B2); box('a', 'plain', -1.24, -.74, .014, 1.24, .74, .018, A)
            for i in range(5): x = -.92 + .46 * i; [pipe('a', 'plain', [(x, z, .016), (x, z, .021)], .17 if z == 0 else .10, (.38, .29, .13), 4) for z in (-.48, 0, .48)]; pipe('a', 'plain', [(x, 0, .020), (x, 0, .024)], .09, B2, 4)
            [beam('a', 'plain', (s * 1.5, -.96 + .08 * i, .006), (s * 1.6, -.96 + .08 * i + R.uniform(-.02, .02), .006), .02, .006, LINEN) for s in (-1, 1) for i in range(25)]
        for _ in range(3): x, z = R.uniform(-.8, .8), R.uniform(-.5, .5); pipe('a', 'plain', [(x, z, .024), (x, z, .027)], R.uniform(.08, .2), (.10, .08, .06), 9)
    return b
piece('wk_rug_a', rug('a')); piece('wk_rug_b', rug('b'), BOTH); piece('wk_rug_c', rug('c'), BOTH)
def tag():
    """the price of a room. It was crossed out five times"""
    pipe('a', 'steel', [(0, 0, 0), (0, 0, .04)], .30, CHROM, 18); pipe('a', 'steel', [(0, 0, .04), (0, 0, 1.1)], .02, CHROM, 7)
    def q(): box('a', 'plain', -.42, .0, 1.05, .42, .025, 1.75, (.42, .32, .06)); box('a', 'plain', -.38, .024, 1.09, .38, .03, 1.71, CRM); label('999', 0, .034, 1.55, .22, INK, thick=.003); beam('a', 'plain', (-.28, .036, 1.50), (.28, .036, 1.60), .025, .005, (.44, .04, .03), up=(0, 1, 0)); label('49', 0, .034, 1.28, .32, (.44, .05, .03), thick=.003)
    q(); global TURN; TURN = not TURN; moved(q, (0, 0, 0), (0, .0, 0)) if 0 else None; TURN = not TURN
piece('wk_tag', tag, BOTH)
def arrow(k):
    """an arrow on the floor: the way through the store. It has been walked along in this direction only, for ever"""
    def b():
        s = 1 if k == 'p' else -1; c = (.40, .31, .07); P = [(-.9, -.13), (.25, -.13), (.25, -.38), (.9, 0), (.25, .38), (.25, .13), (-.9, .13)]
        for i in range(13):
            for j in range(9):
                x0, x1, z0, z1 = -.9 + 1.8 * i / 13, -.9 + 1.8 * (i + 1) / 13, -.38 + .76 * j / 9, -.38 + .76 * (j + 1) / 9; xm, zm = (x0 + x1) / 2, (z0 + z1) / 2; ins = (xm < .25 and abs(zm) < .13) or (xm >= .25 and abs(zm) < .38 * (.9 - xm) / .65)
                if ins and R.random() < .86: face('a', 'plain', [(s * x0, z0, .004), (s * x1, z0, .004), (s * x1, z1, .004), (s * x0, z1, .004)], tone(c, .14))
    return b
for k in 'pn': piece('wk_arrow_' + k, arrow(k), BOTH)
def washing():
    """the washing of a family of seven, between two lamps"""
    [pipe('a', 'steel', [(s * 1.95, 0, 0), (s * 1.95, 0, .03), (s * 1.95, 0, 2.1)], [.2, .03, .02], CHROM, 10) for s in (-1, 1)]; L = lambda x: 2.05 - .14 * (1 - (x / 1.95) ** 2); pipe('a', 'plain', [(-1.95 + .195 * i, 0, L(-1.95 + .195 * i)) for i in range(21)], .006, LINEN, 4)
    for x, w, h, c in ((-1.5, .5, .75, (.36, .33, .26)), (-.85, .44, .6, (.28, .08, .06)), (-.25, .42, .85, (.10, .15, .22)), (.35, .5, .6, (.34, .26, .09)), (1.15, .85, 1.1, (.38, .36, .30))): t = L(x); cloth(x - w / 2, x + w / 2, t - h, t, 0, c, 3, .03, .05, None, 16, 8); [box('a', 'wood', x + e - .01, -.02, t - .03, x + e + .01, .02, t + .05, OAK) for e in (-w / 2 + .05, w / 2 - .05)]
piece('wk_washing', washing, BOTH)
def bath():
    """a show bathroom: the tub was never connected; they carry the water here in buckets"""
    box('a', 'plain', -1.5, -.95, 0, 1.5, .95, .05, (.30, .32, .29)); [box('a', 'plain', -1.5 + .25 * i + .006, -.95 + .25 * j + .006, .05, -1.256 + .25 * i, -.706 + .25 * j, .056, tone((.10, .19, .18) if (i + j) % 2 else CRM, .06)) for i in range(12) for j in range(7)]; G = (.42, .42, .37)
    f = lambda r, h: [(-.55 + (.80 * r) * math.copysign(abs(math.cos(6.2832 * i / 36)) ** .6, math.cos(6.2832 * i / 36)), -.45 + (.38 * r) * math.copysign(abs(math.sin(6.2832 * i / 36)) ** .6, math.sin(6.2832 * i / 36)), h) for i in range(37)]
    for (r0, h0), (r1, h1) in zip([(.80, .06), (.92, .30), (1.0, .62), (1.05, .64), (.92, .64), (.88, .40)], [(.92, .30), (1.0, .62), (1.05, .64), (.92, .64), (.88, .40), (.70, .22)]): A, B2 = f(r0, h0), f(r1, h1); [face('a', 'plain', [A[i], A[i + 1], B2[i + 1], B2[i]], G) for i in range(36)]
    face('a', 'glass', f(.88, .42)[:36], (.14, .16, .13)); pipe('a', 'steel', [(.28, -.45, .6), (.28, -.45, .85), (.10, -.45, .85)], .02, CHROM, 7); pipe('a', 'plain', [(1.0, -.6, .05), (1.0, -.6, .74), (1.0, -.6, .80)], [.10, .09, .10], G, 12); rbox(.72, -.85, .78, 1.28, -.40, .92, G, .08); pipe('a', 'steel', [(1.0, -.80, .92), (1.0, -.80, 1.08), (1.0, -.66, 1.08)], .014, CHROM, 6); [pipe('a', 'steel', [(x, z, .06), (x, z, .34)], [.11, .14], c, 12) for x, z, c in ((.55, .35, CHROM), (.95, .45, (.30, .06, .05)))]
    [pipe('a', 'steel', [(x, .1, .05), (x, .1, 1.95)], .014, CHROM, 5) for x in (-1.42, .1)]; pipe('a', 'steel', [(-1.42, .1, 1.95), (.1, .1, 1.95)], .014, CHROM, 5); cloth(-1.40, -.65, .15, 1.93, .1, (.34, .27, .10), 6, .05, .03)
piece('wk_bath', bath, BOTH)
def lamps():
    """nine lamps on a stand: six of them still want to be bought"""
    box('a', 'plain', -1.1, -1.1, 0, 1.1, 1.1, .16, CRM); box('a', 'plain', -1.14, -1.14, .14, 1.14, 1.14, .19, WALN)
    for i in range(9):
        x, z = -.72 + .72 * (i % 3), -.72 + .72 * (i // 3); h = (1.75, 1.2, 1.5, 1.35, 1.9, 1.1, 1.0, 1.3, .8)[i]; c = (ORNG, CRM, TEAL, MUST, ROSE, CRM, ORNG, AVOC, MUST)[i]; lit = i not in (1, 5, 6); pipe('a', 'steel', [(x, z, .19), (x, z, .23), (x, z, .19 + h)], [.16, .03, .018], CHROM, 10); H = .19 + h
        if i % 3 == 0: pipe('a', 'plain', [(x, z, H - .08), (x, z, H + .26)], [.24, .13], c, 18, cap=False); ball((x, z, H + .02), .10, GLOWC, 9, 7, mat='glow' if lit else 'plain')
        elif i % 3 == 1: ball((x, z, H + .1), .19, GLOWC if lit else CRM, 16, 11, mat='glow' if lit else 'plain')
        else: pipe('a', 'plain', [(x, z, H - .02), (x, z, H + .08), (x, z, H + .22)], [.27, .22, .04], c, 18); pipe('a', 'glow' if lit else 'plain', [(x, z, H - .025), (x, z, H - .02)], .20, GLOWC, 14)
piece('wk_lamps', lamps, glow=LIT)
def carpets(): [(pipe('a', 'plain', [(-1.35, z, h), (1.35, z, h)], r, c, 14), pipe('a', 'plain', [(1.352, z, h), (1.356, z, h)], r * .3, (.05, .04, .03), 10), [torus('a', 'plain', (1.353, z, h), r * f, .008, tuple(v * .6 for v in c), 0, 16, 4) for f in (.5, .75)]) for z, h, r, c in ((-.36, .17, .17, (.30, .07, .05)), (.0, .16, .16, (.36, .29, .15)), (.36, .18, .18, (.08, .13, .17)), (-.18, .46, .16, (.14, .17, .08)), (.2, .47, .16, (.34, .17, .05)))]
piece('wk_carpets', carpets, BOTH)
def mattresses(): [rbox(-.98 + R.uniform(-.04, .04), -.7 + R.uniform(-.05, .05), .02 + .22 * i, .98, .7, .23 + .22 * i, c, .06) for i, c in enumerate((LINEN, (.34, .36, .34), CRM, (.36, .28, .24), LINEN))]; box('a', 'plain', -.4, .71, .5, .4, .72, .85, (.42, .32, .06)); label('NEW', 0, .725, .68, .28, (.40, .05, .03), thick=.003)
piece('wk_mattress', mattresses, BOTH)
