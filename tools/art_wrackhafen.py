"""Wrackhafen's own buildings as .blend files for tools/art_kit.py: houses with an upturned boat for a roof, a house of containers, the jetty,
the door in the side of the Atlas, the flood bell, and the gear that lies about in a harbour. Everything is made here, from boards, plates and ropes.
Run: python -I tools/art_wrackhafen.py <out dir> [name,name]     (a folder "texturen" with weathered_brown_planks_diff.jpg must lie, or be linked, in the out dir)
     then art_kit.py with the job files it writes beside them (<name>.json), then tools/kit.py.
Metres, x = right-down, z = left-down, h = up. Houses: the origin is the middle; `turn` swaps x and z, so that the door looks to the other side."""
import bpy, sys, os, math, json, random
from mathutils import Vector, noise
OUT = os.path.abspath(sys.argv[1]); ONLY = sys.argv[2].split(',') if len(sys.argv) > 2 else None; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
R = random.Random(7); TURN = False; BUF = {}
BONE, WHITE, TEAL, NAVY, OCHRE, RED, OXIDE, GREEN, TAR, GREY, WOOD = (.36, .34, .285), (.42, .405, .355), (.040, .115, .112), (.030, .055, .080), (.30, .175, .045), (.235, .045, .028), (.135, .045, .030), (.062, .100, .055), (.022, .021, .020), (.155, .160, .158), None

# ---------------------------------------------------------------- materials: everything takes its colour from the corner attribute "Col" and its grain from the UVs
def N(t, kind, **kw):
    n = t.nodes.new(kind)
    for k, v in kw.items():
        if k in n.inputs: n.inputs[k].default_value = v
        else: setattr(n, k, v)
    return n
def noise_n(t, vec, scale, detail=4.0, rough=.6): n = N(t, 'ShaderNodeTexNoise', Scale=scale, Detail=detail, Roughness=rough); t.links.new(vec, n.inputs['Vector']); return n.outputs['Fac' if 'Fac' in n.outputs else 'Factor']
def ramp(t, src, a, b): n = N(t, 'ShaderNodeMapRange', interpolation_type='SMOOTHSTEP'); n.inputs['From Min'].default_value = a; n.inputs['From Max'].default_value = b; t.links.new(src, n.inputs['Value']); return n.outputs['Result']
def math_n(t, op, a, b):
    n = N(t, 'ShaderNodeMath', operation=op)
    for i, v in enumerate((a, b)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        else: t.links.new(v, n.inputs[i])
    return n.outputs[0]
def mix(t, f, a, b, mode='MIX'):
    n = t.nodes.new('ShaderNodeMixRGB'); n.blend_type = mode
    for i, v in zip((0, 1, 2), (f, a, b)):
        if isinstance(v, (int, float)): n.inputs[i].default_value = v
        elif isinstance(v, tuple): n.inputs[i].default_value = (*v, 1)
        else: t.links.new(v, n.inputs[i])
    return n.outputs[0]
def material(name, build):
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; b.inputs['Metallic'].default_value = 0
    co = N(t, 'ShaderNodeTexCoord'); col = N(t, 'ShaderNodeVertexColor', layer_name='Col').outputs['Color']; c, bump, rough = build(t, co.outputs['Object'], co.outputs['UV'], col)
    t.links.new(c, b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough
    if bump is not None: bn = N(t, 'ShaderNodeBump', Strength=.55, Distance=.02); t.links.new(bump, bn.inputs['Height']); t.links.new(bn.outputs['Normal'], b.inputs['Normal'])
    return m
def planks(t, uv):
    n = N(t, 'ShaderNodeTexImage', image=bpy.data.images.load(os.path.join(OUT, 'texturen', 'weathered_brown_planks_diff.jpg'), check_existing=True)); t.links.new(uv, n.inputs['Vector']); return n.outputs['Color']
def dirt(t, ob, c, k=.55):
    """darker and green towards the ground, blotched everywhere"""
    s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(ob, s.inputs[0]); low = ramp(t, math_n(t, 'ADD', s.outputs[2], math_n(t, 'MULTIPLY', noise_n(t, ob, 1.7), 1.1)), 1.35, .35)
    c = mix(t, math_n(t, 'MULTIPLY', low, k), c, (.045, .050, .030)); return mix(t, ramp(t, noise_n(t, ob, .9, 6), .40, .74), c, mix(t, 1.0, c, (.60, .58, .55), 'MULTIPLY'))
def m_paint(t, ob, uv, col):
    """paint on boards, peeled: alpha of the colour is not used; black paint stays black"""
    w = mix(t, 1.0, planks(t, uv), (1.15, 1.08, 1.0), 'MULTIPLY'); g = noise_n(t, uv, 3.0, 5); p = math_n(t, 'ADD', noise_n(t, ob, 2.3, 7, .68), math_n(t, 'MULTIPLY', g, .22)); f = ramp(t, p, .62, .665)
    c = mix(t, f, mix(t, .22, col, w, 'MULTIPLY'), w); return dirt(t, ob, c), g, .8
def m_wood(t, ob, uv, col): w = planks(t, uv); return dirt(t, ob, mix(t, 1.0, w, mix(t, .5, (1.0, 1.0, 1.0), col), 'MULTIPLY')), noise_n(t, uv, 3.0, 5), .85
def m_steel(t, ob, uv, col):
    mp = N(t, 'ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1, 1, .22); t.links.new(ob, mp.inputs[0]); run = noise_n(t, mp.outputs[0], 2.6, 7, .66); f = ramp(t, math_n(t, 'ADD', math_n(t, 'MULTIPLY', noise_n(t, ob, 1.1, 8, .62), .6), math_n(t, 'MULTIPLY', run, .45)), .55, .63)
    rust = mix(t, noise_n(t, ob, 9, 4), (.085, .032, .016), (.27, .115, .042)); return dirt(t, ob, mix(t, f, mix(t, .5, col, mix(t, noise_n(t, ob, 5, 3), (.7, .7, .7), (1.15, 1.15, 1.15)), 'MULTIPLY'), rust), .4), noise_n(t, ob, 26, 2), .62
def m_plain(t, ob, uv, col): return dirt(t, ob, mix(t, .5, col, mix(t, noise_n(t, ob, 7, 4), (.7, .7, .7), (1.2, 1.2, 1.2)), 'MULTIPLY'), .3), None, .8
def m_glass(t, ob, uv, col): return col, None, .18
def m_net(t, ob, uv, col):
    """a fishing net: the knots are drawn, the holes are not there"""
    return col, None, .9
def new():
    global MAT; bpy.ops.wm.read_factory_settings(use_empty=True); BUF.clear()
    MAT = {n: material(n, f) for n, f in (('paint', m_paint), ('wood', m_wood), ('steel', m_steel), ('plain', m_plain), ('glass', m_glass), ('net', m_net))}
    for n in ('glow',):
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.9, .6, .25, 1); b.inputs['Emission Color'].default_value = (1, .62, .25, 1); b.inputs['Emission Strength'].default_value = 1.6; MAT[n] = m
    t = MAT['net'].node_tree; b = t.nodes['Principled BSDF']; co = N(t, 'ShaderNodeTexCoord').outputs['UV']; s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(co, s.inputs[0]); hole = []
    for op in ('ADD', 'SUBTRACT'): hole.append(ramp(t, math_n(t, 'ABSOLUTE', math_n(t, 'SUBTRACT', math_n(t, 'FRACT', math_n(t, 'MULTIPLY', math_n(t, op, s.outputs[0], s.outputs[1]), 5.0), 0), .5), 0), .40, .44))
    t.links.new(math_n(t, 'MAXIMUM', *hole), b.inputs['Alpha'])

# ---------------------------------------------------------------- shapes: faces are collected for each layer and material and made into one mesh at the end
def face(layer, mat, pts, col, uv=None):
    """pts: (x, z, h) seen from outside, anticlockwise or not (Cycles does not mind)"""
    if TURN: pts = [(b, a, c) for a, b, c in pts]
    BUF.setdefault((layer, mat), []).append(([(a, -b, c) for a, b, c in pts], col, (uv or [(0, 0), (1, 0), (1, 1), (0, 1)][:len(pts)] if len(pts) <= 4 else uv if uv and len(uv) == len(pts) else [(p[0] / 2, p[2] / 2) for p in pts])))
def tone(c, k=.16): f = 1 + R.uniform(-k, k); c = c or (1, 1, 1); return tuple(max(0, v * f * (1 + R.uniform(-.04, .04))) for v in c)
def beam(layer, mat, p, q, w, h, col=None, up=(0, 0, 1), k=.16, end=True):
    """a board from p to q: w wide, h thick, the grain along it"""
    a, b, u = Vector(p), Vector(q), Vector(up); d = (b - a); ln = d.length; d = d.normalized(); s = d.cross(u); s = (d.cross(Vector((1, 0, 0))) if s.length < .05 else s).normalized(); t = s.cross(d).normalized(); c = tone(col, k); ou, ov = R.random() * 4, R.random() * 4
    A = [a + s * i * w / 2 + t * j * h / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; B = [v + d * ln for v in A]
    for i in range(4): j = (i + 1) % 4; g = (A[i] - A[j]).length / 2; face(layer, mat, [A[i], A[j], B[j], B[i]], c, [(ou, ov), (ou, ov + g), (ou + ln / 2, ov + g), (ou + ln / 2, ov)])
    if end: face(layer, mat, A, tuple(v * .7 for v in c)); face(layer, mat, B, tuple(v * .7 for v in c))
def box(layer, mat, x0, z0, h0, x1, z1, h1, col=None, k=.1):
    c = tone(col, k); P = lambda i, j, l: (x1 if i else x0, z1 if j else z0, h1 if l else h0); ou, ov = R.random() * 4, R.random() * 4
    for a in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        V = [P(i in (1, 2, 5, 6), i in (2, 3, 6, 7), i > 3) for i in a]; e, g = Vector(V[1]) - Vector(V[0]), Vector(V[3]) - Vector(V[0]); face(layer, mat, V, c, [(ou, ov), (ou + e.length / 2, ov), (ou + e.length / 2, ov + g.length / 2), (ou, ov + g.length / 2)])
def pipe(layer, mat, pts, r, col=None, n=8, k=.08, cap=True):
    c = tone(col, k); rings = []
    for i, p in enumerate(pts):
        a, b = Vector(pts[max(0, i - 1)]), Vector(pts[min(len(pts) - 1, i + 1)]); d = (b - a).normalized(); u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized(); w = d.cross(u); q = r[i] if isinstance(r, (list, tuple)) else r
        rings.append([Vector(p) + u * q * math.cos(2 * math.pi * j / n) + w * q * math.sin(2 * math.pi * j / n) for j in range(n)])
    for i in range(len(rings) - 1):
        for j in range(n): face(layer, mat, [rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j]], c, [(i, j / n), (i, (j + 1) / n), (i + 1, (j + 1) / n), (i + 1, j / n)])
    if cap: face(layer, mat, rings[0], c); face(layer, mat, rings[-1], c)
def torus(layer, mat, at, r, q, col, axis=2, n=18, m=8, stripe=None):
    for i in range(n):
        for j in range(m):
            V = []
            for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                u, v = 2 * math.pi * a / n, 2 * math.pi * b / m; e, f, g = (r + q * math.cos(v)) * math.cos(u), (r + q * math.cos(v)) * math.sin(u), q * math.sin(v); o = {0: (g, e, f), 1: (e, g, f), 2: (e, f, g)}[axis]; V.append((at[0] + o[0], at[1] + o[1], at[2] + o[2]))
            face(layer, mat, V, stripe if stripe and (i * 4 // n) % 2 else col)
def save(name, jobs):
    for (layer, mat), F in BUF.items():
        v, f, c, uv = [], [], [], []
        for p, col, u in F: f.append(tuple(range(len(v), len(v) + len(p)))); v += p; c += [(*col, 1)] * len(p); uv += u
        me = bpy.data.meshes.new(mat); me.from_pydata(v, [], f); me.materials.append(MAT[mat]); a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); a.data.foreach_set('color', [q for x in c for q in x]); l = me.uv_layers.new(name='UV'); l.data.foreach_set('uv', [q for x in uv for q in (x if isinstance(x, tuple) else tuple(x))])
        o = bpy.data.objects.new('%s:%s' % (layer, mat), me); bpy.context.scene.collection.objects.link(o)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name + '.blend')); json.dump(jobs, open(os.path.join(OUT, name + '.json'), 'w')); print('BLEND', name, sum(len(F) for F in BUF.values()), 'faces')

# ---------------------------------------------------------------- parts of houses
def wall(layer, mat, a, b, h0, h1, col, holes=(), step=.24, th=.07, ragged=.0):
    """upright boards from a to b (x, z); holes: [from, to, h0, h1] in metres along the wall"""
    ax, az = a; d = math.dist(a, b); ux, uz = (b[0] - ax) / d, (b[1] - az) / d; n = max(1, round(d / step)); w = d / n
    for i in range(n):
        m = (i + .5) * w; top = h1 + R.uniform(-ragged, ragged); parts = [(h0, top)]
        for p, q, y0, y1 in holes:
            if p < m < q: parts = [s for lo, hi in parts for s in ((lo, min(hi, y0)), (max(lo, y1), hi)) if s[1] - s[0] > .03]
        off = R.uniform(-.012, .012)
        for lo, hi in parts: beam(layer, mat, (ax + ux * m - uz * off, az + uz * m + ux * off, lo), (ax + ux * m - uz * off, az + uz * m + ux * off, hi), w * .97, th, col, up=(-uz, ux, 0), k=.20)
def frame(layer, a, b, p, q, h0, h1, col, out, glass=True, lit=False, cross=True):
    """a window in the wall a-b between p and q; out = which way is outside (x, z)"""
    d = math.dist(a, b); ux, uz = (b[0] - a[0]) / d, (b[1] - a[1]) / d; P = lambda s, h, o=.05: (a[0] + ux * s + out[0] * o, a[1] + uz * s + out[1] * o, h); up = (*out, 0)
    if glass: face(layer, 'glow' if lit else 'glass', [P(p, h0, -.01), P(q, h0, -.01), P(q, h1, -.01), P(p, h1, -.01)], (.035, .045, .05))
    for s in (p, q): beam(layer, 'paint', P(s, h0 - .08), P(s, h1 + .08), .10, .09, col, up=up)
    for h in (h0, h1): beam(layer, 'paint', P(p - .1, h), P(q + .1, h), .10, .11, col, up=up)
    if cross: beam(layer, 'paint', P((p + q) / 2, h0), P((p + q) / 2, h1), .05, .05, col, up=up); beam(layer, 'paint', P(p, (h0 + h1) / 2), P(q, (h0 + h1) / 2), .05, .05, col, up=up)
def porthole(layer, x, z, h, out, r=.27, col=OCHRE):
    ax = 0 if out[0] else 1; torus(layer, 'steel', (x + out[0] * .06, z + out[1] * .06, h), r, .055, col, ax, 16, 6); n = 14; face(layer, 'glass', [(x + out[0] * .03 + (0 if ax == 0 else r * math.cos(6.283 * i / n)), z + out[1] * .03 + (0 if ax == 1 else r * math.cos(6.283 * i / n)), h + r * math.sin(6.283 * i / n)) for i in range(n)], (.03, .05, .055), [(0, 0)] * n)
def hull_shape(L, B, D, blunt=.58, sheer=.42, rocker=.14):
    """an upturned hull: t -1 (stern) .. 1 (bow), s 0 (keel, on top) .. 1 (gunwale, below) -> (x, z, h over the gunwale amidships), z on one side"""
    def w(t): a = abs(t); return B / 2 * ((1 - a ** 2.5) ** .72 if t > 0 else 1 - (1 - blunt) * a ** 3.0)
    def f(t, s):
        a = s * math.pi / 2; full = .62 + .30 * max(0, t) ** 2; bw = w(t); return (t * L / 2 * (1 - .035 * (1 - s) * (1 if t > 0 else .2)), bw * math.sin(a) ** full, D * (1 - rocker * t * t) * math.cos(a) ** .86 - sheer * t * t * s)
    return f
def boat_roof(h0, L, B, D, paint, bottom, strakes=10, steel=False, stripe=WHITE, patches=5, **kw):
    """the roof: strake over strake, the keel on top; bottom = the colour that was under water"""
    f = hull_shape(L, B, D, **kw); m = 'steel' if steel else 'paint'; n = 44; lap = .0 if steel else .045; S = [i / strakes for i in range(strakes + 1)]
    for side in (-1, 1):
        for i in range(strakes):
            s0, s1 = S[i], S[i + 1]; col = bottom if s1 <= .62 else stripe if s1 <= .62 + 1.01 / strakes else paint; cuts = sorted(R.sample(range(4, n - 4), 2)); c = tone(col, .13); u0 = R.random() * 5; v0 = R.random() * 5
            for j in range(n):
                if j in cuts: c = tone(col, .13); u0 = R.random() * 5
                t0, t1 = -1 + 2 * j / n, -1 + 2 * (j + 1) / n; P = []
                for t, s, o in ((t0, s0, 0), (t1, s0, 0), (t1, s1, lap), (t0, s1, lap)): x, z, h = f(t, min(s, 1)); nz = math.sin(s * 1.57); P.append((x, side * (z + o * nz), h0 + h + o * (1 - nz)))
                face('dach', m, P, c, [(u0 + j * L / n / 2, v0), (u0 + (j + 1) * L / n / 2, v0), (u0 + (j + 1) * L / n / 2, v0 + .16), (u0 + j * L / n / 2, v0 + .16)])
                if lap:                                       # the edge of the strake, and its shadow
                    Q = []
                    for t, o in ((t0, lap), (t1, lap), (t1, -.01), (t0, -.01)): x, z, h = f(t, s1); nz = math.sin(s1 * 1.57); Q.append((x, side * (z + o * nz), h0 + h + o * (1 - nz)))
                    face('dach', m, Q, tuple(q * .6 for q in c))
            if steel and i % 2 == 0:                         # rows of rivets
                for j in range(0, n * 3): x, z, h = f(-1 + 2 * (j + .5) / (n * 3), s1 * .985); box('dach', 'steel', x - .025, side * z - .025, h0 + h - .02, x + .025, side * z + .025, h0 + h + .035, tuple(q * 1.1 for q in col))
    K = [f(-1 + 2 * j / 24, 0) for j in range(25)]           # the keel, the stem, the flat stern
    for a, b in zip(K, K[1:]): beam('dach', m, (a[0], 0, h0 + a[2] + .10), (b[0], 0, h0 + b[2] + .10), .20, .32, TAR if steel else bottom, k=.05, end=False)
    st = [(f(-1, s / 8), 1) for s in range(9)]; face('dach', m, [(p[0] - .02, p[1], h0 + p[2]) for p, _ in st] + [(p[0] - .02, -p[1], h0 + p[2]) for p, _ in reversed(st)], tone(paint), [(p[1] / 2, p[2] / 2) for p, _ in st] + [(-p[1] / 2, p[2] / 2) for p, _ in reversed(st)])
    for side in (-1, 1):                                     # the gunwale: the eaves now
        for j in range(n): a, b = f(-1 + 2 * j / n, 1), f(-1 + 2 * (j + 1) / n, 1); beam('dach', 'wood', (a[0], side * (a[1] + .05), h0 + a[2] - .03), (b[0], side * (b[1] + .05), h0 + b[2] - .03), .13, .15, (.7, .62, .5), k=.06, end=False)
    for _ in range(patches):                                 # sheets of tin over the leaks, tarred at the edge; they follow the curve
        t, s, side = R.uniform(-.7, .6), R.uniform(.25, .8), 1 if R.random() < .7 else -1; w, hh, q = R.uniform(.35, .7) / L * 2, R.uniform(.06, .11), 5; col = tone(R.choice([GREY, OXIDE, TEAL]), .1)
        for o, e, c, mm in ((.085, .012, TAR, 'plain'), (.10, 0, col, 'steel')):
            G = [[f(t + (2 * i / q - 1) * (w + e * .4), s + (2 * j / q - 1) * (hh + e)) for i in range(q + 1)] for j in range(q + 1)]; U = lambda i, j: (G[j][i][0], side * (G[j][i][1] + o * math.sin((s + (2 * j / q - 1) * hh) * 1.57)), h0 + G[j][i][2] + o * (1 - math.sin((s + (2 * j / q - 1) * hh) * 1.57)) + .02)
            for i in range(q):
                for j in range(q): face('dach', mm, [U(i, j), U(i + 1, j), U(i + 1, j + 1), U(i, j + 1)], c)
    return f
def chimney(x, z, h0, h1, r=.13): pipe('dach', 'steel', [(x, z, h0), (x, z, h1)], r, GREY, 10); pipe('dach', 'steel', [(x, z, h1 + .12), (x, z, h1 + .30)], [r * 1.9, .02], OXIDE, 10); [pipe('dach', 'steel', [(x + a * r, z + b * r, h1 - .1), (x + a * r, z + b * r, h1 + .16)], .012, GREY, 4) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]; torus('dach', 'steel', (x, z, h0 + .5), r + .01, .025, OXIDE, 2, 10, 5)
def lantern(layer, x, z, h, out): pipe(layer, 'steel', [(x, z, h + .32), (x + out[0] * .28, z + out[1] * .28, h + .36), (x + out[0] * .30, z + out[1] * .30, h + .22)], .018, TAR, 5); a, b = x + out[0] * .30, z + out[1] * .30; box(layer, 'glow', a - .07, b - .07, h - .02, a + .07, b + .07, h + .16); box(layer, 'steel', a - .1, b - .1, h + .16, a + .1, b + .1, h + .22, TAR); box(layer, 'steel', a - .09, b - .09, h - .06, a + .09, b + .09, h - .02, TAR)
def lifebuoy(layer, x, z, h, out): torus(layer, 'plain', (x + out[0] * .1, z + out[1] * .1, h), .33, .085, (.42, .40, .35), 0 if out[0] else 1, 24, 8, stripe=(.25, .045, .028))
def barrel(layer, x, z, col, h0=0.0, r=.29, h=.88, mat='steel'):
    pipe(layer, mat, [(x, z, h0), (x, z, h0 + h)], r, col, 16)
    for k in (.02, .33, .66, .98): torus(layer, mat, (x, z, h0 + h * k), r + .005, .022, tuple(q * .8 for q in col), 2, 16, 5)
def crate(layer, x, z, s=.7, h0=0.0, col=None, rot=0.0):
    c = col or (.85, .75, .6)
    for k in range(4): hh = h0 + (k + .5) * s / 4; [beam(layer, 'wood', (x - s / 2, z + e * s / 2, hh), (x + s / 2, z + e * s / 2, hh), s / 4 * .9, .03, c, up=(0, 1, 0)) for e in (-1, 1)]; [beam(layer, 'wood', (x + e * s / 2, z - s / 2, hh), (x + e * s / 2, z + s / 2, hh), s / 4 * .9, .03, c, up=(1, 0, 0)) for e in (-1, 1)]
    for a in (-1, 1):
        for b in (-1, 1): beam(layer, 'wood', (x + a * s * .47, z + b * s * .47, h0), (x + a * s * .47, z + b * s * .47, h0 + s), .07, .07, c)
def drape(layer, pts, col=(.10, .13, .10), sag=.25, n=10):
    """a net hung over a rail: pts = two lines of points, top and bottom"""
    a, b = pts
    for i in range(len(a) - 1):
        for j in range(n):
            P = []
            for q, s in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)): u = s / n; p = Vector(a[q]).lerp(Vector(b[q]), u); p.x += .10 * math.sin(q * 2.1 + s * .7); p.y += .10 * math.cos(q * 1.7 + s * .9); P.append(tuple(p))
            face(layer, 'net', P, tone(col, .1), [(i * .5, j * .25), ((i + 1) * .5, j * .25), ((i + 1) * .5, (j + 1) * .25), (i * .5, (j + 1) * .25)])
def house(name, W, D, hw, roof, wallcol, trim, door, turn, mat='paint', windows=(), extra=None):
    """W along the front, D deep, hw = height of the walls; door = x of its middle. The front is at z = D / 2, its right side at x = W / 2."""
    global TURN; new(); TURN = turn; X, Z = W / 2 - .5, D / 2 - .5; LOW = .95
    for i in range(round(D / .3)):                           # the floor: ship's planks
        z = -D / 2 + .3 * (i + .5); x = -W / 2 + .1
        while x < W / 2 - .1: e = min(W / 2 - .1, x + R.uniform(2.2, 4.5)); beam('haus', 'wood', (x, z, .05), (e - .01, z, .05), .288, .10, (.72, .66, .58), k=.14); x = e
    box('haus', 'wood', -W / 2, -D / 2, -.02, W / 2, D / 2, .01, (.25, .22, .2))
    A, B, C, E = (-X, -Z), (X, -Z), (X, Z), (-X, Z); front = [(door - .58 + X, door + .58 + X, 0, 2.02)] + [(a + X - w / 2, a + X + w / 2, 1.0, 1.0 + h) for a, w, h in windows]
    wall('haus', mat, E, A, 0, hw, wallcol); wall('haus', mat, A, B, 0, hw, wallcol, ragged=.02)
    for p, q, hs, out in ((E, C, front, (0, 1)), (C, B, [(D / 2 - 1.3, D / 2 - .1, 1.0, 1.75)], (1, 0))):      # (the walls towards us: low, so that one sees in, and what belongs on top of them)
        wall('haus', mat, p, q, 0, LOW, wallcol, [h for h in hs if h[2] < .5]); wall('vorn', mat, p, q, LOW, hw, wallcol, hs)
        beam('haus', 'wood', (p[0], p[1], LOW), (q[0], q[1], LOW), .13, .05, (.7, .6, .5)) if out[0] else [beam('haus', 'wood', (a, Z, LOW), (b, Z, LOW), .13, .05, (.7, .6, .5)) for a, b in ((-X, door - .6), (door + .6, X))]
    for a, w, h in windows: frame('vorn', E, C, a + X - w / 2, a + X + w / 2, 1.0, 1.0 + h, trim, (0, 1))
    frame('vorn', C, B, D / 2 - 1.3, D / 2 - .1, 1.0, 1.75, trim, (1, 0))
    for x, z in (A, B, C, E):
        beam('haus', 'wood', (x, z, 0), (x, z, LOW if (x, z) != A else hw), .20, .20, (.6, .5, .42))
        if (x, z) != A: beam('vorn', 'wood', (x, z, LOW), (x, z, hw), .20, .20, (.6, .5, .42))
    for s in (-.64, .64): beam('haus', 'paint', (door + s, Z, 0), (door + s, Z, LOW), .12, .16, trim); beam('vorn', 'paint', (door + s, Z, LOW), (door + s, Z, 2.1), .12, .16, trim)
    beam('vorn', 'paint', (door - .72, Z, 2.1), (door + .72, Z, 2.1), .14, .18, trim); beam('haus', 'wood', (door - .62, Z + .35, .05), (door + .62, Z + .35, .05), .62, .12, (.7, .62, .5), up=(0, 0, 1))
    box('vorn', 'plain', door - .56, Z - .06, .1, door + .56, Z - .03, 2.05, (.012, .012, .014))      # it is dark inside
    a = math.radians(108); p0 = Vector((door + .56, Z + .04, 0)); dv = Vector((-math.cos(a), math.sin(a), 0)) * 1.05      # the door, standing open
    for i in range(5): q = p0 + dv * ((i + .5) / 5); beam('vorn', 'paint', (q.x, q.y, .14), (q.x, q.y, 2.0), .205, .05, trim, up=(-dv.y, dv.x, 0))
    for z, out in ((Z, (0, 1)),): lantern('vorn', door - 1.0, z + .04, 1.75, out)
    for i in range(round((W + .1) / .3)): x = -W / 2 - .05 + .3 * (i + .5); beam('dach', 'wood', (x, -D / 2 - .05 + R.uniform(-.05, .05), hw + .05), (x, D / 2 + .05 + R.uniform(-.06, .06), hw + .05), .295, .07, (.34, .31, .28), k=.16)      # the deck the boat was turned over on
    f = roof()
    if extra: extra(X, Z, f)
    n = '%s_%s' % (name, 'e' if turn else 's'); q = [[-40, Z - .2, 40, 40, .42, 40], [X - .2, -40, 40, Z - .2, .42, 40]] if not turn else [[Z - .2, -40, 40, 40, .42, 40], [-40, X - .2, Z - .2, 40, .42, 40]]
    save(n, [dict(out=n + '_shell', show=['haus', 'vorn', 'dach'], rest='gone', samples=18), dict(out=n + '_offen', show=['haus'], rest='gone', samples=18), dict(out=n + '_front', show=['haus'], rest='gone', samples=8, clips=q)])
    TURN = False; w, d = int(W), int(D); plan = [''.join('#' if i in (0, w - 1) or j in (0, d - 1) and not (j == d - 1 and -w // 2 + i == math.floor(door)) else '.' for i in range(w)) for j in range(d)]; PLANS[name] = dict(x0=-w // 2, z0=-d // 2, plan=plan)
PLANS = {}
def want(n): return not ONLY or n in ONLY

# ---------------------------------------------------------------- the houses
def gear_a(X, Z, f):
    lifebuoy('vorn', -2.6, Z + .04, 1.45, (0, 1)); barrel('vorn', X + .55, -.6, OXIDE); barrel('vorn', X + .62, .15, NAVY); crate('vorn', X + .6, 1.1, .7); crate('vorn', X + .62, 1.12, .5, .7)
    pipe('vorn', 'wood', [(-X + .6, Z + .9, .0), (-X + .35, Z + .15, 2.3)], .035, (.8, .7, .6)); pipe('vorn', 'wood', [(-X + .95, Z + .8, .0), (-X + .6, Z + .15, 2.5)], .03, (.8, .7, .6))
def gear_b(X, Z, f):
    box('vorn', 'wood', 1.4, Z + .25, .42, 3.6, Z + .62, .48, (.8, .7, .6)); [beam('vorn', 'wood', (x, Z + .43, 0), (x, Z + .43, .42), .08, .3, (.7, .6, .5)) for x in (1.6, 3.4)]
    drape('vorn', [[(X + .12 + .02 * i, -Z + .8 + i * .55, 2.0 - .12 * (i % 2)) for i in range(7)], [(X + .75, -Z + .7 + i * .58, .15) for i in range(7)]], (.20, .11, .07)); barrel('vorn', -X + .7, Z + .6, (.30, .20, .10), mat='wood')
def tower(X, Z, f): pass
HOUSES = (('wh_bone', 14, 8, 2.35, dict(L=15.6, B=9.3, D=3.1, paint=BONE, bottom=OXIDE), BONE, TEAL, 1.5, ((-3.6, 1.3, .8), (4.4, 1.3, .8)), gear_a),
          ('wh_tar', 14, 8, 2.35, dict(L=15.2, B=9.2, D=2.8, paint=NAVY, bottom=TAR, stripe=OCHRE, blunt=.72), (.170, .060, .034), BONE, -1.5, ((-4.6, 1.2, .8), (3.9, 1.5, .8)), gear_b),
          ('wh_green', 14, 8, 2.35, dict(L=15.8, B=9.3, D=3.3, paint=GREEN, bottom=(.120, .045, .035), stripe=BONE, blunt=.5), (.115, .155, .148), OCHRE, .5, ((-4.2, 1.3, .8), (4.0, 1.3, .8)), gear_a))
for n, W, D, hw, roof, wc, tr, door, win, ex in HOUSES:
    for turn in (False, True):
        if want(n + ('_e' if turn else '_s')) or want(n):
            def rf(roof=roof, hw=hw): f = boat_roof(hw, **roof); chimney(-roof['L'] * .22, -roof['B'] * .12, hw + roof['D'] * .8, hw + roof['D'] + .75); return f
            house(n, W, D, hw, rf, wc, tr, door, turn, windows=win, extra=ex)
if want('wh_anker'):                                         # the inn: a steel trawler, keel up, on walls of hatch covers
    def rf():
        f = boat_roof(2.7, 21.5, 12.4, 4.0, NAVY, OXIDE, strakes=8, steel=True, patches=7, blunt=.66, sheer=.5); chimney(-5.5, -1.2, 5.6, 7.6, .17); chimney(4.5, -1.6, 5.4, 7.0, .14)
        pipe('dach', 'steel', [(-10.4, 0, 4.6), (-11.7, 0, 4.35)], .09, TAR, 8)                       # the shaft, and the screw still on it
        for k in range(4):
            a = k * math.pi / 2 + .5; P = [(-11.6, .10 * math.cos(a), 4.36 + .10 * math.sin(a)), (-11.75, .62 * math.cos(a - .30), 4.36 + .62 * math.sin(a - .30)), (-11.6, .80 * math.cos(a), 4.36 + .80 * math.sin(a)), (-11.45, .62 * math.cos(a + .30), 4.36 + .62 * math.sin(a + .30))]; face('dach', 'steel', P, OCHRE)
        return f
    def ex(X, Z, f):
        beam('dach', 'paint', (-3.1, 6.42, 2.62), (2.1, 6.42, 2.62), .78, .08, TEAL, up=(0, 1, 0)); text('dach', 'ZUM ANKER', -.5, 6.48, 2.62, .56, (.52, .43, .22)); [pipe('dach', 'steel', [(x, 6.42, 3.0), (x, 6.2, 3.7)], .025, TAR, 5) for x in (-2.8, 1.8)]; lantern('vorn', 1.7, Z + .04, 1.75, (0, 1)); lifebuoy('vorn', -7.2, Z + .04, 1.5, (0, 1))
        # the anchor that gave it its name
        pipe('vorn', 'steel', [(X + .9, 2.4, .2), (X + .25, 2.6, 2.5)], .075, TAR, 8); pipe('vorn', 'steel', [(X + .55, 1.7, 2.1), (X + .45, 3.4, 2.15)], .05, TAR, 8); pipe('vorn', 'steel', [(X + .55, 1.35, .95), (X + .88, 1.7, .35), (X + .95, 2.4, .12), (X + .9, 3.1, .35), (X + .6, 3.45, .95)], [.03, .08, .1, .08, .03], TAR, 8); torus('vorn', 'steel', (X + .22, 2.6, 2.68), .16, .035, TAR, 0, 12, 6)
        for x in (-6.4, 5.4): box('vorn', 'wood', x - 1.1, Z + .3, .42, x + 1.1, Z + .7, .48, (.8, .7, .6)); [beam('vorn', 'wood', (x + e, Z + .5, 0), (x + e, Z + .5, .42), .08, .32, (.7, .6, .5)) for e in (-.9, .9)]
        barrel('vorn', -X + .2, Z + .65, (.30, .20, .10), mat='wood'); barrel('vorn', -X + .9, Z + .75, (.28, .18, .09), mat='wood')
def text(layer, s, x, z, h, size, col, axis=1):
    fo = os.path.join(ROOT, 'assets/fonts'); cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.font = bpy.data.fonts.load([os.path.join(fo, f) for f in sorted(os.listdir(fo)) if f.endswith('.ttf') and ('stencil' in f.lower() or 'blackops' in f.lower().replace('-', '') or 'saira' in f.lower())][0]); cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.extrude = .012
    t = bpy.data.objects.new('t', cu); bpy.context.scene.collection.objects.link(t); t.location = (x, -z, h); t.rotation_euler = (math.pi / 2, 0, 0 if axis == 1 else math.pi / 2); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.transform(t.matrix_world); bpy.data.objects.remove(t)
    for p in me.polygons: v = [me.vertices[i].co for i in p.vertices]; BUF.setdefault((layer, 'plain'), []).append(([tuple(q) for q in v], col, [(q.x / 2, q.z / 2) for q in v]))
if want('wh_anker'): house('wh_anker', 20, 11, 2.7, rf, (.150, .062, .036), BONE, -.5, False, windows=((-7.0, 1.6, .9), (-3.4, 1.6, .9), (4.2, 1.6, .9), (7.4, 1.3, .9)), extra=ex)

def container(layer, x0, z0, h0, along, col, ln=12.19, w=2.44, h=2.59, holes=(), sides='nswe', rails=(0, 1)):
    """a shipping container: along 'x' or 'z'. holes: (side, from, to, h0, h1). sides: which of its walls are drawn"""
    x1, z1 = (x0 + ln, z0 + w) if along == 'x' else (x0 + w, z0 + ln); c = col
    for sd, a, b, out in (('n', (x0, z0), (x1, z0), (0, -1)), ('s', (x0, z1), (x1, z1), (0, 1)), ('w', (x0, z0), (x0, z1), (-1, 0)), ('e', (x1, z0), (x1, z1), (1, 0))):
        if sd not in sides: continue
        d = math.dist(a, b); ux, uz = (b[0] - a[0]) / d, (b[1] - a[1]) / d; n = round(d / .28); st = d / n; prof = ((0, 0), (.30, 0), (.42, .045), (.88, .045), (1, 0))
        for i in range(n):
            for (p, o), (q, r_) in zip(prof, prof[1:]):
                s0, s1 = (i + p) * st, (i + q) * st; m = (s0 + s1) / 2; parts = [(h0 + .14, h0 + h - .12)]
                for hs, f0, f1, y0, y1 in holes:
                    if hs == sd and f0 < m < f1: parts = [s for lo, hi in parts for s in ((lo, min(hi, h0 + y0)), (max(lo, h0 + y1), hi)) if s[1] - s[0] > .02]
                for lo, hi in parts: face(layer, 'steel', [(a[0] + ux * s0 - out[0] * o, a[1] + uz * s0 - out[1] * o, lo), (a[0] + ux * s1 - out[0] * r_, a[1] + uz * s1 - out[1] * r_, lo), (a[0] + ux * s1 - out[0] * r_, a[1] + uz * s1 - out[1] * r_, hi), (a[0] + ux * s0 - out[0] * o, a[1] + uz * s0 - out[1] * o, hi)], c)
        for hh in [(h0 + .07, h0 + h - .06)[k] for k in rails]: beam(layer, 'steel', (a[0], a[1], hh), (b[0], b[1], hh), .14, .12, c, up=(*out, 0), k=.04)
    return x0, z0, x1, z1
def lid(layer, x0, z0, x1, z1, h, col): [beam(layer, 'steel', (x0 + .28 * (i + .5), z0, h + .01 * (i % 2)), (x0 + .28 * (i + .5), z1, h + .01 * (i % 2)), .285, .04, col, k=.05) for i in range(int((x1 - x0) / .28))]
def corners(layer, x0, z0, x1, z1, h0, h1, col): [box(layer, 'steel', x - .09, z - .09, h0, x + .09, z + .09, h1, col) for x in sorted({x0, x1}) for z in sorted({z0, z1})]
def containers(name, cols, turn):
    """two containers side by side with the wall between them cut out, a third across the top with a rail and a ladder"""
    global TURN; new(); TURN = turn; X0, X1, Z0, Z1 = -6.1, 6.1, -2.5, 2.5; a, b, c = cols; LOW = .95; door = (1.0, 2.1); W = ((2.1, 3.5), (8.6, 10.2))
    for i in range(17): z = Z0 + .05 + .29 * (i + .5); x = X0; e = R.uniform(-2, 2); beam('haus', 'wood', (X0 + .05, z, .05), (e, z, .05), .28, .1, (.62, .55, .46)); beam('haus', 'wood', (e, z, .05), (X1 - .05, z, .05), .28, .1, (.62, .55, .46))
    container('haus', X0, Z0, 0, 'x', a, 12.2, 2.5, sides='nw'); container('haus', X0, 0, 0, 'x', b, 12.2, 2.5, sides='w')
    holes = [('s', 6.1 + door[0], 6.1 + door[1], 0, 2.1)] + [('s', p, q, 1.05, 1.9) for p, q in W]
    for ly, lo, hi in (('haus', 0, LOW), ('vorn', LOW, 2.59)):
        cut = [('s', 0, 13, 0, lo), ('s', 0, 13, hi, 3), ('e', 0, 13, 0, lo), ('e', 0, 13, hi, 3)]; container(ly, X0, 0, 0, 'x', b, 12.2, 2.5, holes=holes + cut, sides='se', rails=(0,) if ly == 'haus' else (1,)); container(ly, X0, Z0, 0, 'x', a, 12.2, 2.5, holes=cut, sides='e', rails=(0,) if ly == 'haus' else (1,))
    [beam('haus', 'wood', (p, Z1, LOW), (q, Z1, LOW), .12, .05, (.7, .6, .5)) for p, q in ((X0, door[0]), (door[1], X1))]; beam('haus', 'wood', (X1, Z0, LOW), (X1, Z1, LOW), .12, .05, (.7, .6, .5))
    corners('haus', X0, Z0, X0, Z0, 0, 2.6, a); corners('haus', X1, Z0, X1, Z1, 0, LOW, a); corners('haus', X0, Z1, X0, Z1, 0, LOW, b); corners('vorn', X1, Z0, X1, Z1, LOW, 2.6, a); corners('vorn', X0, Z1, X0, Z1, LOW, 2.6, b); corners('vorn', X0, 0, X1, 0, 2.3, 2.6, b)
    for p, q in W: frame('vorn', (X0, Z1), (X1, Z1), p, q, 1.05, 1.9, BONE, (0, 1))
    for x in door: beam('haus', 'steel', (x, Z1, 0), (x, Z1, LOW), .1, .12, TAR); beam('vorn', 'steel', (x, Z1, LOW), (x, Z1, 2.15), .1, .12, TAR)
    beam('vorn', 'steel', (door[0] - .05, Z1, 2.15), (door[1] + .05, Z1, 2.15), .1, .14, TAR); box('vorn', 'plain', door[0], Z1 - .08, .1, door[1], Z1 - .05, 2.1, (.012, .012, .014)); beam('haus', 'wood', (door[0] - .05, Z1 + .32, .05), (door[1] + .05, Z1 + .32, .05), .6, .12, (.7, .62, .5))
    for i in range(4): beam('vorn', 'steel', (door[1] + .05 + .25 * (i + .5), Z1 + .05, .15), (door[1] + .05 + .25 * (i + .5), Z1 + .05, 2.1), .25, .05, c, up=(0, 1, 0))      # the door is the old hatch, swung flat against the wall
    lid('dach', X0, Z0, X1, 0, 2.60, a); lid('dach', X0, 0, X1, Z1, 2.60, b); lantern('vorn', door[0] - .5, Z1 + .03, 1.8, (0, 1))
    x0, z0, x1, z1 = container('dach', -5.6, Z0 - .2, 2.68, 'z', c, 6.06, holes=[('e', 1.0, 2.0, 0, 2.05), ('e', 3.2, 4.6, .9, 1.75), ('s', .7, 1.8, .9, 1.7)]); lid('dach', x0, z0, x1, z1, 5.28, c); corners('dach', x0, z0, x1, z1, 2.68, 5.3, c)
    frame('dach', (x1, z0), (x1, z1), 3.2, 4.6, 3.58, 4.43, BONE, (1, 0)); frame('dach', (x0, z1), (x1, z1), .7, 1.8, 3.58, 4.38, BONE, (0, 1)); face('dach', 'plain', [(x1 - .05, z0 + 1.0, 2.7), (x1 - .05, z0 + 2.0, 2.7), (x1 - .05, z0 + 2.0, 4.73), (x1 - .05, z0 + 1.0, 4.73)], (.012, .012, .014))
    for x in [x1 + .3 + i * 1.55 for i in range(6)]: pipe('dach', 'steel', [(x, Z1 - .1, 2.6), (x, Z1 - .1, 3.55)], .022, GREY, 5)      # the rail of the terrace
    for h in (3.1, 3.55): pipe('dach', 'steel', [(x1 + .2, Z1 - .1, h), (X1 - .1, Z1 - .1, h), (X1 - .1, Z0 + .2, h)], .02, GREY, 5)
    for z in (-1.0, .6): pipe('dach', 'steel', [(X1 - .1, z, 2.6), (X1 - .1, z, 3.55)], .022, GREY, 5)
    for s in (-.22, .22): pipe('vorn', 'steel', [(4.9 + s, Z1 + .75, 0), (4.9 + s, Z1 + .06, 3.5)], .025, GREY, 6)
    for k in range(10): h = .3 + .32 * k; zz = Z1 + .75 - .69 * h / 3.5; pipe('vorn', 'steel', [(4.68, zz, h), (5.12, zz, h)], .016, GREY, 5)
    barrel('dach', 1.2, -1.4, NAVY, 2.62); barrel('dach', 2.0, -1.2, OXIDE, 2.62); crate('dach', 3.2, -1.3, .8, 2.62); chimney(-4.2, -.6, 5.2, 6.3, .11)
    drape('dach', [[(x1 + .4 + i * .7, Z1 - .08, 3.55) for i in range(8)], [(x1 + .4 + i * .7, Z1 + .12, 2.15 + .25 * math.sin(i * 1.3)) for i in range(8)]], (.10, .14, .12)); barrel('vorn', -5.6, Z1 + .5, c); crate('vorn', -4.7, Z1 + .5, .75)
    n = '%s_%s' % (name, 'e' if turn else 's'); q = [[-40, Z1 - .2, 40, 40, .42, 40], [X1 - .2, -40, 40, Z1 - .2, .42, 40]] if not turn else [[Z1 - .2, -40, 40, 40, .42, 40], [-40, X1 - .2, Z1 - .2, 40, .42, 40]]
    save(n, [dict(out=n + '_shell', show=['haus', 'vorn', 'dach'], rest='gone', samples=18), dict(out=n + '_offen', show=['haus'], rest='gone', samples=18), dict(out=n + '_front', show=['haus'], rest='gone', samples=8, clips=q)]); TURN = False
    PLANS[name] = dict(x0=-7, z0=-3, plan=['#' * 14] + ['#............#'] * 4 + ['########.#####'])
BLUE, CRED, CYEL = (.035, .070, .110), (.170, .038, .026), (.255, .150, .034)
for n, cols in (('wh_box', (BLUE, CRED, CYEL)), ('wh_box2', (CYEL, (.060, .115, .108), CRED))):
    if want(n): containers(n, cols, n == 'wh_box2')

# ---------------------------------------------------------------- the jetty: decks that lie on the picture of the water, and the piles one sees under their near edges
if want('wh_jetty'):
    for n, turn in (('wh_jetty_x', False), ('wh_jetty_y', True)):      # a section 8 long and 4 wide, corner at the origin; `turn`: along z
        new(); TURN = turn
        for i in range(27): x = .148 + .2963 * i; l, r = (-.10 + R.uniform(-.08, .05), 4.08 + R.uniform(-.04, .08)); beam('deck', 'wood', (x, l, -.04), (x, r, -.04), .275, .07, (.80, .74, .66), k=.20)
        for z in (.5, 2.0, 3.5): beam('deck', 'wood', (0, z, -.18), (8, z, -.18), .2, .2, (.35, .3, .26), k=.03)
        D_ = 1.95                                             # down to the mud
        beam('seite', 'wood', (0, 4.02, -.17), (8, 4.02, -.17), .24, .12, (.60, .52, .44), up=(0, 1, 0))
        for x in (1.0, 3.67, 6.33): pipe('seite', 'wood', [(x, 3.9, -D_), (x + R.uniform(-.04, .04), 3.9, .02)], .14, (.42, .38, .32), 10); pipe('seite', 'plain', [(x, 3.9, -D_), (x, 3.9, -D_ + 1.05)], .152, (.035, .045, .025), 10)
        for a, b in ((1.0, 3.67), (6.33, 3.67)): beam('seite', 'wood', (a, 3.98, -1.55), (b, 3.98, -.35), .13, .06, (.42, .36, .30), up=(0, 1, 0))
        beam('kopf', 'wood', (8.02, .06, -.17), (8.02, 3.94, -.17), .24, .12, (.60, .52, .44), up=(1, 0, 0))
        for z in (.35, 2.0, 3.65): pipe('kopf', 'wood', [(7.9, z, -D_), (7.9, z, .02)], .14, (.42, .38, .32), 10); pipe('kopf', 'plain', [(7.9, z, -D_), (7.9, z, -D_ + 1.05)], .152, (.035, .045, .025), 10)
        for a, b in ((.35, 2.0), (3.65, 2.0)): beam('kopf', 'wood', (7.98, a, -1.5), (7.98, b, -.35), .13, .06, (.42, .36, .30), up=(1, 0, 0))
        save(n, [dict(out=n + '_deck', show=['deck'], rest='gone', samples=16), dict(out=n + '_side', show=['seite'], rest='gone', samples=14), dict(out=n + '_end', show=['kopf'], rest='gone', samples=14)]); TURN = False

# ---------------------------------------------------------------- single things: each stands on its own spot, one job for each
def thing(name, build, s=2):
    if not want(name): return
    new(); build(); save(name, [dict(out=name, rest='gone', s=s, samples=20)])
def hatch():
    """the way into the Atlas: a hole cut into the plates, steps of hatch boards, two lamps, the name of the office over it. Its back (z = 0) is at the hull."""
    box('a', 'plain', -1.3, -.06, .55, 1.3, -.02, 3.0, (.02, .017, .014)); face('a', 'glow', [(-1.05, -.015, .75), (1.05, -.015, .75), (.8, -.015, 1.5), (-.8, -.015, 1.5)], (.3, .2, .1)) if False else None
    for s in (-1, 1): beam('a', 'steel', (s * 1.42, .06, .4), (s * 1.42, .06, 3.15), .26, .16, OCHRE, up=(0, 1, 0)); lantern('a', s * 1.50, .12, 2.25, (0, 1)); pipe('a', 'steel', [(s * 1.35, .2, .62), (s * 1.35, .2, 1.6), (s * 1.35, 2.3, 1.0), (s * 1.35, 2.3, .0)], .03, GREY, 6)
    beam('a', 'steel', (-1.55, .06, 3.15), (1.55, .06, 3.15), .28, .18, OCHRE, up=(0, 1, 0)); beam('a', 'paint', (-2.3, .10, 3.75), (2.3, .10, 3.75), .74, .08, TEAL, up=(0, 1, 0)); text('a', 'HARBOUR OFFICE', 0, .15, 3.75, .42, (.72, .62, .36))
    for k in range(4): box('a', 'wood', -1.3, .05 + k * .56, .50 - k * .15, 1.3, .62 + k * .56, .60 - k * .15, (.8, .72, .6)); box('a', 'wood', -1.2, .1 + k * .56, 0, 1.2, .55 + k * .56, .50 - k * .15, (.35, .3, .25))
    for i in range(6): beam('a', 'steel', (1.45 + .05 * i, .35 + .02 * i, .5), (1.5 + .05 * i + .16, .35 + .2 * i, 2.9), .22, .03, OXIDE, up=(1, 0, 0)) if False else None
thing('wh_hatch', hatch)
def bell():
    """the flood bell: four legs of ship's timber, a roof of a dinghy's bottom boards, a bell as tall as a child"""
    for a in (-1, 1):
        for b in (-1, 1): beam('a', 'wood', (a * 1.25, b * 1.25, 0), (a * .75, b * .75, 4.6), .24, .24, (.55, .48, .40)); box('a', 'plain', a * 1.25 - .3, b * 1.25 - .3, 0, a * 1.25 + .3, b * 1.25 + .3, .35, (.28, .27, .25))
    for h, r in ((1.5, 1.08), (3.0, .92), (4.55, .78)):
        for s in (-1, 1): beam('a', 'wood', (-r, s * r, h), (r, s * r, h), .16, .10, (.6, .52, .42), up=(0, 1, 0)); beam('a', 'wood', (s * r, -r, h), (s * r, r, h), .16, .10, (.6, .52, .42), up=(1, 0, 0))
    for s in (-1, 1): beam('a', 'wood', (-1.05 * s, 1.12, 1.5), (.92 * s, .95, 3.0), .12, .06, (.6, .52, .42), up=(0, 1, 0)); beam('a', 'wood', (1.12, -1.05 * s, 1.5), (.95, .92 * s, 3.0), .12, .06, (.6, .52, .42), up=(1, 0, 0))
    beam('a', 'steel', (-.85, 0, 4.45), (.85, 0, 4.45), .14, .14, TAR); pipe('a', 'steel', [(0, 0, 4.4), (0, 0, 4.22), (0, 0, 4.1), (0, 0, 3.8), (0, 0, 3.5), (0, 0, 3.28), (0, 0, 3.2)], [.06, .20, .30, .36, .42, .55, .58], (.20, .17, .07), 20, cap=False); torus('a', 'steel', (0, 0, 3.22), .57, .04, (.22, .18, .07), 2, 20, 6); pipe('a', 'steel', [(0, 0, 3.6), (0, 0, 3.05)], [.03, .07], TAR, 8); pipe('a', 'plain', [(0, 0, 3.05), (.1, .2, 2.0), (.35, .7, 1.1)], .018, (.45, .38, .26), 5)
    for s in (-1, 1):
        for i in range(8): x = -1.25 + i * .357; beam('a', 'paint', (x, 0, 5.55), (x, s * 1.35, 4.75), .345, .05, BONE if s < 0 else OXIDE, up=(0, s * .5, 1))
    beam('a', 'wood', (-1.35, 0, 5.58), (1.35, 0, 5.58), .14, .1, (.5, .45, .4)); beam('a', 'paint', (-.95, 1.24, 2.2), (.95, 1.24, 2.2), .5, .05, BONE, up=(0, 1, 0)); text('a', 'FLOOD', 0, 1.28, 2.2, .40, (.28, .05, .03))
thing('wh_bell', bell)
def rack():
    """fish on a drying rack, split and hung by the tail"""
    for x in (-1.9, 1.9): beam('a', 'wood', (x, -.7, 0), (x, .08, 2.25), .11, .09, (.75, .68, .58)); beam('a', 'wood', (x, .7, 0), (x, -.08, 2.25), .11, .09, (.75, .68, .58))
    for h, z in ((2.05, 0), (1.35, .32), (1.35, -.32)):
        pipe('a', 'wood', [(-2.15, z, h), (2.15, z, h)], .035, (.8, .72, .6), 6)
        for i in range(15):
            if R.random() < .12: continue
            x = -1.72 + i * .245 + R.uniform(-.03, .03); l, w = R.uniform(.42, .58), R.uniform(.05, .075); c = tone((.50, .42, .30), .22); g = R.uniform(-.06, .06)
            for s in (-1, 1): face('a', 'plain', [(x, z + s * .03, h - .01), (x + w * .4, z + s * .05, h - .10), (x + w + g, z + s * .07, h - l * .5), (x + w * .7 + g, z + s * .07, h - l), (x - w * .7 + g, z + s * .07, h - l), (x - w + g, z + s * .07, h - l * .5), (x - w * .4, z + s * .05, h - .10)], c, [(0, 0)] * 7)
thing('wh_rack', rack)
def nets():
    """a net over a rail, with its corks"""
    for x in (-2.0, 0, 2.0): beam('a', 'wood', (x, 0, 0), (x, 0, 1.55), .10, .10, (.7, .62, .52))
    pipe('a', 'wood', [(-2.25, 0, 1.55), (2.25, 0, 1.55)], .045, (.75, .68, .58), 6); P = [(-2.1 + i * .42, 0, 1.6) for i in range(11)]
    drape('a', [P, [(x + .05, .62 + .10 * math.sin(i * 1.9), .06) for i, (x, _, _) in enumerate(P)]], (.13, .16, .12)); drape('a', [P, [(x - .03, -.45, .25 + .1 * math.cos(i * 2.3)) for i, (x, _, _) in enumerate(P)]], (.10, .12, .10)); drape('a', [P[:5], [(x + .02, .35, .4) for x, _, _ in P[:5]]], (.24, .12, .07))
    for i in range(16): x = -2.0 + i * .27; h = R.uniform(.1, .2); pipe('a', 'plain', [(x, .66 + .1 * math.sin(i), h), (x + .13, .66 + .1 * math.sin(i), h)], .055, (.30, .135, .045), 8)
thing('wh_nets', nets)
def pots():
    """crab pots, stacked"""
    def pot(x, z, h, c):
        for a in range(9): t = math.pi * a / 8; pipe('a', 'wood', [(x - .32, z + .27 * math.cos(t), h + .04 + .34 * math.sin(t)), (x + .32, z + .27 * math.cos(t), h + .04 + .34 * math.sin(t))], .010, (.9, .8, .65), 4)
        for e in (-.32, 0, .32): pipe('a', 'wood', [(x + e, z + .28 * math.cos(math.pi * a / 10), h + .04 + .35 * math.sin(math.pi * a / 10)) for a in range(11)], .018, (.6, .5, .4), 5)
        box('a', 'wood', x - .36, z - .30, h, x + .36, z + .30, h + .045, (.7, .6, .5)); drape('a', [[(x - .33 + .165 * i, z + .1, h + .38) for i in range(5)], [(x - .33 + .165 * i, z + .30, h + .05) for i in range(5)]], c, n=4); drape('a', [[(x + .34, z - .25 + .12 * i, h + .05 + .34 * math.sin(math.pi * (.05 + .9 * i / 4))) for i in range(5)], [(x + .34, z - .25 + .12 * i, h + .04) for i in range(5)]], c, n=3)
    for x, z, h in ((-.8, -.35, 0), (0, -.35, 0), (.8, -.35, 0), (-.8, .35, 0), (.05, .36, 0), (-.4, -.35, .42), (.4, -.33, .42), (-.42, .34, .42), (0, -.3, .84)): pot(x + R.uniform(-.04, .04), z, h, R.choice([(.10, .16, .15), (.30, .13, .05), (.12, .12, .11)]))
    torus('a', 'plain', (.85, .55, .06), .24, .05, (.42, .35, .22), 2); torus('a', 'plain', (.86, .55, .15), .20, .05, (.44, .37, .24), 2)
thing('wh_pots', pots)
def buoy(c1, c2):
    def b():
        pipe('a', 'steel', [(0, 0, 0), (0, 0, .25), (0, 0, .95), (0, 0, 1.10)], [.55, .82, .82, .45], c1, 18); torus('a', 'plain', (0, 0, .55), .83, .07, TAR, 2, 20, 6)
        for k in range(4): t = k * math.pi / 2 + .4; pipe('a', 'steel', [(.42 * math.cos(t), .42 * math.sin(t), 1.05), (.14 * math.cos(t), .14 * math.sin(t), 2.5)], .035, c1, 6)
        for h, r in ((1.55, .34), (2.05, .24)): torus('a', 'steel', (0, 0, h), r, .022, c1, 2, 14, 5)
        pipe('a', 'steel', [(0, 0, 2.5), (0, 0, 2.62), (0, 0, 2.95)], [.16, .22, .03], c2, 12); box('a', 'steel', -.02, -.5, 1.35, .02, .5, 2.0, c2)
    return b
thing('wh_buoy_r', buoy(RED, WHITE)); thing('wh_buoy_g', buoy(GREEN, OCHRE))
def gauge():
    """the tide gauge out on the bank: a pile with white marks, and newer ones over them"""
    pipe('a', 'wood', [(0, 0, 0), (0, 0, 4.4)], .17, (.45, .40, .33), 12); beam('a', 'paint', (.02, .19, .1), (.02, .19, 4.2), .30, .05, BONE, up=(0, 1, 0))
    for i in range(20): h = .2 + .2 * i; beam('a', 'plain', (-.12, .225, h), (.02 if i % 5 else .16, .225, h), .035, .01, TAR, up=(0, 1, 0))
    for h, c in ((2.05, RED), (2.35, RED), (2.8, RED), (3.25, RED)): beam('a', 'plain', (-.28, .235, h), (.32, .235, h), .05, .02, c, up=(0, 1, 0))
    beam('a', 'wood', (-.6, -.3, 0), (-.05, -.05, 1.6), .1, .1, (.4, .35, .3)); beam('a', 'wood', (.6, -.3, 0), (.05, -.05, 1.6), .1, .1, (.4, .35, .3)); box('a', 'steel', -.2, -.2, 4.3, .2, .2, 4.42, OCHRE); pipe('a', 'steel', [(0, 0, 4.4), (0, 0, 5.0)], .03, GREY, 6)
thing('wh_gauge', gauge)
def cockles():
    """what the cocklers bring in: a hand sledge with baskets"""
    for s in (-.38, .38): beam('a', 'wood', (-.9, s, .06), (.8, s, .06), .09, .10, (.75, .66, .55)); beam('a', 'wood', (.8, s, .06), (1.1, s, .28), .09, .08, (.75, .66, .55))
    for i in range(5): beam('a', 'wood', (-.75 + i * .36, -.46, .16), (-.75 + i * .36, .46, .16), .26, .04, (.8, .72, .6))
    for x in (-.5, .25):
        pipe('a', 'wood', [(x, 0, .18), (x, 0, .58)], [.25, .34], (.95, .8, .55), 14, cap=False); torus('a', 'wood', (x, 0, .58), .34, .03, (.9, .75, .5), 2, 16, 5)
        for _ in range(70): a, r = R.random() * 6.28, .30 * math.sqrt(R.random()); h = .50 + .10 * (1 - r / .3) + R.uniform(0, .03); c = tone(R.choice([(.55, .50, .40), (.40, .34, .26), (.62, .58, .50)]), .2); p = (x + r * math.cos(a), r * math.sin(a), h); box('a', 'plain', p[0] - .03, p[1] - .025, h - .02, p[0] + .03, p[1] + .025, h + .02, c)
    pipe('a', 'plain', [(1.1, -.3, .28), (1.5, -.1, .12), (1.6, .1, .04), (1.3, .3, .03)], .018, (.45, .38, .26), 5); beam('a', 'wood', (-.85, .62, .03), (.85, .58, .75), .035, .035, (.8, .7, .6)); [pipe('a', 'steel', [(.85 + .05 * i, .5 + .05 * i, .72), (1.0 + .05 * i, .5 + .05 * i, .58)], .009, GREY, 4) for i in range(5)]
thing('wh_sledge', cockles)
def bollard(): pipe('a', 'steel', [(0, 0, 0), (0, 0, .45), (0, 0, .5), (0, 0, .62), (0, 0, .66)], [.15, .13, .2, .2, .12], TAR, 14); torus('a', 'plain', (0, 0, .2), .18, .035, (.45, .38, .26), 2); torus('a', 'plain', (.02, 0, .28), .18, .035, (.42, .35, .24), 2); pipe('a', 'plain', [(.17, .05, .22), (.5, .3, .05), (.7, .2, .03), (.9, .4, .03)], .033, (.44, .37, .25), 6)
thing('wh_bollard', bollard)
def stall(c1, c2, goods):
    def b():
        for x in (-1.35, 1.35):
            beam('a', 'wood', (x, -.75, 0), (x, -.75, 2.5), .09, .09, (.7, .6, .5)); beam('a', 'wood', (x, .75, 0), (x, .75, 2.1), .09, .09, (.7, .6, .5))
        for i in range(10): x = -1.5 + i * .333; P = [(x + e, z, 2.56 - .2 * (z + .95) - .10 * math.sin((z + .95) / 2 * math.pi)) for z in (-.95, -.3, .35, 1.0) for e in (0, .333)]; [face('a', 'plain', [P[k], P[k + 1], P[k + 3], P[k + 2]], c1 if i % 2 else c2) for k in (0, 2, 4)]; face('a', 'plain', [P[6], P[7], (P[7][0], 1.02, P[7][2] - .25), (P[6][0] + .16, 1.02, P[6][2] - .32), (P[6][0], 1.02, P[6][2] - .25)], c1 if i % 2 else c2, [(0, 0)] * 5)
        for k in range(5): beam('a', 'wood', (-1.35, .0 + k * .17, .92), (1.35, .0 + k * .17, .92), .165, .04, (.8, .7, .6))
        for k in range(4): beam('a', 'wood', (-1.35, .78, .15 + k * .2), (1.35, .78, .15 + k * .2), .19, .03, (.7, .6, .5), up=(0, 1, 0))
        goods()
    return b
def g_fish():
    for i in range(3): x = -.9 + i * .85; box('a', 'wood', x - .36, .08, .94, x + .36, .66, 1.02, (.8, .7, .6)); [pipe('a', 'plain', [(x - .28 + .1 * k, .14, 1.05), (x - .28 + .1 * k, .30, 1.07), (x - .28 + .1 * k, .52, 1.05), (x - .28 + .1 * k, .60, 1.05)], [.012, .045, .018, .04], R.choice([(.30, .33, .34), (.38, .36, .30), (.22, .27, .28)]), 6) for k in range(6)]
    pipe('a', 'steel', [(1.1, .3, .95), (1.1, .3, 1.35)], .02, GREY, 6); box('a', 'steel', .92, .15, 1.33, 1.28, .45, 1.36, GREY)
def g_junk():
    for _ in range(26): x, z, r = R.uniform(-1.2, 1.2), R.uniform(.05, .65), R.uniform(.05, .12); R.choice([lambda: box('a', 'steel', x - r, z - r, .94, x + r, z + r, .94 + r * 1.6, R.choice([OXIDE, TEAL, GREY, OCHRE])), lambda: pipe('a', 'steel', [(x, z, .94), (x, z, .94 + r * 2)], r * .7, R.choice([OCHRE, GREY, NAVY]), 10), lambda: torus('a', 'plain', (x, z, .97), r, .025, (.42, .35, .22), 2, 12, 5)])()
    lantern('a', -1.0, .78, 1.75, (0, 1)); lifebuoy('a', .9, .80, .5, (0, 1))
thing('wh_stall_fish', stall((.34, .32, .27), (.055, .095, .11), g_fish)); thing('wh_stall_junk', stall((.20, .050, .030), (.33, .30, .24), g_junk))
def gangway():
    """planks with cleats from the sand up to a door in a hull, 5.2 long, up to 2.3"""
    for i in range(4): z = -.45 + .3 * i; beam('a', 'wood', (z, 5.2, .06), (z, 0, 2.3), .285, .07, (.80, .74, .66), k=.18)
    for i in range(13): t = .05 + i * .075; beam('a', 'wood', (-.6, 5.2 - 5.2 * t, .14 + 2.24 * t), (.6, 5.2 - 5.2 * t, .14 + 2.24 * t), .06, .05, (.55, .48, .4))
    for s in (-.64, .64):
        for t in (.03, .36, .68, .98): pipe('a', 'wood', [(s, 5.2 - 5.2 * t, .02 + 2.24 * t), (s, 5.2 - 5.2 * t, 1.1 + 2.24 * t)], .04, (.6, .52, .44), 6)
        pipe('a', 'plain', [(s, 5.2 - 5.2 * (.03 + .95 * i / 12), 1.05 + 2.24 * (.03 + .95 * i / 12) - .13 * abs(math.sin(i * math.pi / 4))) for i in range(13)], .022, (.42, .36, .24), 5)
    for z, h in ((1.4, 1.55), (3.0, .85)): [pipe('a', 'wood', [(s * .5, z, 0), (s * .5, z, h)], .07, (.5, .44, .36), 7) for s in (-1, 1)]
def ladder():
    """an iron ladder that leans on a hull"""
    for s in (-.24, .24): pipe('a', 'steel', [(s, 1.15, 0), (s, .05, 4.3)], .032, (.20, .16, .12), 6)
    for k in range(13): h = .3 + .31 * k; pipe('a', 'steel', [(-.24, 1.15 - 1.1 * h / 4.3, h), (.24, 1.15 - 1.1 * h / 4.3, h)], .02, (.24, .17, .11), 5)
    drape('a', [[(-.1 + .07 * i, .12, 4.1) for i in range(4)], [(-.12 + .09 * i, .9 + .05 * i, .5) for i in range(4)]], (.16, .14, .10), n=5)
def withy():
    """a birch pole with its twigs bound up: it says where the sand carries"""
    pipe('a', 'wood', [(0, 0, 0), (.03, .02, 1.2), (-.02, .0, 2.3)], [.05, .042, .03], (.62, .56, .48), 7); torus('a', 'plain', (-.01, 0, 1.72), .05, .02, (.25, .045, .028), 2, 10, 5)
    for i in range(46): a, t = R.uniform(0, 6.3), R.uniform(0, 1); r = R.uniform(.10, .34) * (1 - .5 * t); z = 1.75 + .62 * t; pipe('a', 'plain', [(0, 0, z), (math.cos(a) * r * .6, math.sin(a) * r * .6, z + .20), (math.cos(a) * r, math.sin(a) * r, z + .42 + R.uniform(-.1, .12))], [.009, .007, .003], (.10, .075, .05), 4)
def groyne():
    """old posts in a row, worn to different heights by the sea, 7.6 m"""
    for i in range(20):
        x = -3.8 + .4 * i; q = x * .62, x * .78; h = max(.18, .95 - .06 * abs(i - 9) + R.uniform(-.35, .25)) * (.35 if i in (6, 7, 14) else 1); c = R.uniform(.28, .5)
        pipe('a', 'wood', [(q[0], q[1] + R.uniform(-.05, .05), 0), (q[0] + R.uniform(-.05, .05), q[1] + R.uniform(-.07, .07), h * .6), (q[0] + R.uniform(-.06, .06), q[1] + R.uniform(-.08, .08), h)], [.155, .15, .10], (c, c * .92, c * .8), 9); pipe('a', 'plain', [(*q, 0), (*q, h * .45)], .165, (.030, .045, .022), 9)
        if i % 2: torus('a', 'plain', (*q, .06), .17, .05, (.05, .06, .035), 2, 10, 5)
def ribs():
    """what is left of a wooden ship: the keel and her ribs, 9 m"""
    beam('a', 'wood', (-4.6, 0, .10), (4.4, 0, .05), .30, .32, (.34, .30, .26)); beam('a', 'wood', (4.3, 0, .1), (5.4, 0, 2.5), .26, .28, (.36, .32, .28)); beam('a', 'wood', (-4.5, 0, .1), (-4.9, 0, 1.5), .24, .26, (.36, .32, .28))
    for i in range(12):
        x = -3.9 + .68 * i; b = 1.75 * math.sqrt(max(.05, 1 - ((x + .1) / 5.0) ** 2))
        for s in (-1, 1):
            k = R.choice((1, 1, .85, .62, .4)) if not (s > 0 and i in (3, 7)) else .22; P = [(x, s * b * math.sin(t * 1.45), .12 + 1.9 * (1 - math.cos(t * 1.45))) for t in (0, .3, .55, .8, 1.0)]; n = max(2, round(1 + 4 * k))
            pipe('a', 'wood', [(q[0] + .05 * j * (k < 1) * R.uniform(-1, 1), q[1], q[2]) for j, q in enumerate(P[:n])], [.115, .11, .10, .09, .07][:n], (.40, .36, .31), 7)
        if i in (2, 3, 4): pass
    for h, s, a, b in ((.95, -1, -3.3, 1.9), (.62, -1, -3.9, 3.0), (.60, 1, -1.5, 2.4)):
        for j in range(3): beam('a', 'wood', (a + (b - a) * j / 3, s * 1.36 * (1 + h * .12), h), (a + (b - a) * (j + 1) / 3 - .05, s * 1.36 * (1 + h * .12), h), .26, .05, (.44, .40, .34), up=(0, s * .8, -.5))
def mussels():
    """a bed of mussels: some hundred shells, blue-black, standing close"""
    for i in range(520):
        a, r = R.uniform(0, 6.3), R.random() ** .6; x, z = math.cos(a) * r * 1.9 + .25 * math.sin(a * 3), math.sin(a) * r * 1.3; q, l = R.uniform(0, 3.14), R.uniform(.05, .085); h = .05 * (1 - r) + .03; c = R.choice(((.020, .024, .034), (.028, .028, .036), (.05, .045, .045), (.014, .016, .022)))
        pipe('a', 'plain', [(x - math.cos(q) * l, z - math.sin(q) * l, h), (x, z, h + .035), (x + math.cos(q) * l, z + math.sin(q) * l, h)], [.008, .030, .012], c, 6, cap=False)
def wrack():
    """the line the last tide has left: weed, cork, a shoe"""
    for i in range(150):
        x = R.uniform(-2.8, 2.8); z = .30 * math.sin(x * 1.3) + R.gauss(0, .16); a = R.uniform(0, 6.3); l = R.uniform(.12, .34); c = R.choice(((.035, .032, .014), (.055, .045, .018), (.028, .038, .016), (.07, .05, .025)))
        x, z = x * .78 + z * .62, z * .78 - x * .62; pipe('a', 'plain', [(x, z, .02), (x + math.cos(a) * l * .5, z + math.sin(a) * l * .5, .05), (x + math.cos(a + .6) * l, z + math.sin(a + .6) * l, .015)], [.022, .03, .012], c, 5, cap=False)
    for x, z, c in ((-1.7, .5, (.42, .22, .07)), (.6, .35, (.42, .40, .34)), (1.9, -.1, (.42, .22, .07)), (-.4, -.4, (.05, .1, .09))): x, z = x * .78 + z * .62, z * .78 - x * .62; box('a', 'plain', x - .06, z - .05, 0, x + .07, z + .05, .09, c)
    beam('a', 'wood', (-.3, 1.1, .05), (1.2, .1, .05), .16, .05, (.6, .55, .46))
def rope():
    """a tarred rope from a bollard over the shingle to a ship's side, 17 m along z, and up to the rail"""
    P = [(.28 * math.sin(z * .8) + .10 * math.sin(z * 2.3 + 1), z, .05) for z in [i * .35 for i in range(47)]]; P += [(P[-1][0] * (1 - t), 16.1 + 1.1 * t, .05 + 2.3 * t ** 1.5) for t in (.25, .5, .75, 1)]; pipe('a', 'plain', P, .055, (.060, .050, .036), 8)
def sign():
    for x in (-2.2, 2.2): beam('a', 'wood', (x, 0, 0), (x, 0, 3.3), .20, .20, (.6, .5, .42))
    for i, w in enumerate((.42, .40, .38)): beam('a', 'paint', (-2.6, .12, 3.05 - i * .41), (2.6, .12, 3.05 - i * .41), w, .06, BONE, up=(0, 1, 0))
    text('a', 'WRACKHAFEN', 0, .17, 2.86, .58, NAVY); text('a', 'FOUND IT IS YOURS. FLOATS IT IS OURS.', 0, .17, 2.30, .19, (.30, .05, .03)); drape('a', [[(-2.2 + .5 * i, .05, 1.95) for i in range(6)], [(-2.3 + .5 * i, .15, 1.0 + .2 * math.sin(i * 2)) for i in range(6)]], (.12, .15, .12)); lifebuoy('a', 2.2, .1, 1.3, (0, 1))
thing('wh_sign', sign); thing('wh_gangway', gangway); thing('wh_ladder', ladder); thing('wh_withy', withy); thing('wh_groyne', groyne); thing('wh_ribs', ribs); thing('wh_mussels', mussels); thing('wh_wrack', wrack); thing('wh_rope', rope)
# ---------------------------------------------------------------- the town's own furniture
def many(name, builds, turn=(False,)):
    """several pictures from one call: name_x and name_y where a thing exists in both directions"""
    global TURN
    for q in turn:
        n = name + ('' if len(turn) == 1 else '_y' if q else '_x')
        if want(n): new(); TURN = q; builds(); save(n, [dict(out=n, rest='gone', s=2, samples=18)]); TURN = False
def walk(wide):
    """8 m of street out of ships' planks, laid across; half of it has sunk in"""
    def f():
        n = 27
        for i in range(n):
            x = .148 + .2963 * i; q = R.random()
            if q < .07: continue
            l, r = -.06 + R.uniform(-.22, .16), wide + .06 + R.uniform(-.16, .22); h = .03 + R.uniform(-.012, .012)
            if q > .62: m = R.uniform(.3, .7) * wide; beam('a', 'wood', (x, l, h), (x, m - .015, h), .27, .07, (.72, .67, .60), k=.22); beam('a', 'wood', (x + R.uniform(-.02, .02), m + .015, h), (x, r, h + R.uniform(-.01, .02)), .27, .07, (.72, .67, .60), k=.22)
            else: beam('a', 'wood' if q < .58 else 'paint', (x, l, h), (x + R.uniform(-.03, .03), r, h), .27, .07, (.72, .67, .60) if q < .58 else R.choice((BONE, TEAL, GREEN)), k=.22)
        for k in range(2): x = R.uniform(.3, 4.5); z = R.uniform(.5, wide - .5); beam('a', 'wood', (x, z, .08), (x + R.uniform(2, 3.2), z + R.uniform(-.1, .1), .08), .26, .05, (.66, .62, .55))
    return f
for w in (4, 5, 6):
    for c in 'ab': many('wh_walk%d%s' % (w, c), walk(w), (False, True))
def screw():
    """the propeller of a liner, set up as a memorial; she looks at whoever comes up the street"""
    BR = (.27, .175, .065); ax = Vector((1, 1, 0)).normalized(); u = Vector((1, -1, 0)).normalized(); v = Vector((0, 0, 1)); C = Vector((0, 0, 2.55))
    box('a', 'plain', -1.15, -1.15, 0, 1.15, 1.15, .28, (.30, .295, .27)); box('a', 'plain', -.85, -.85, .28, .85, .85, .52, (.33, .325, .30)); pipe('a', 'plain', [C - ax * .45, C - ax * .2, C + ax * .25, C + ax * .5, C + ax * .68], [.34, .42, .40, .27, .05], BR, 18)
    for b in range(4):
        f0 = math.radians(45 + 90 * b); G = []
        for i in range(9):
            t = i / 8; r = .36 + (2.05 if b != 1 else 1.55) * t; ch = .30 + .98 * math.sin(math.pi * min(1, .12 + .80 * t)) ** .8 * (1 if t < .97 else .6); tw = math.radians(58 - 34 * t); row = []
            for j in range(7):
                q = (j / 6 - .5) * ch * (1 + (.25 * math.sin(j * 2.1 + i) if b == 1 and i > 7 else 0)); an = f0 + q * math.cos(tw) / r + .28 * t; row.append(C + (u * math.cos(an) + v * math.sin(an)) * r + ax * (q * math.sin(tw) - .12 * t))
            G.append(row)
        for i in range(8):
            for j in range(6): g = min(1, .9 * abs(j / 5 - .5) ** 1.5 * 2 + .5 * (i / 7) ** 2 * (.5 + .5 * math.sin(b * 2 + i * .7 + j * .5))); face('a', 'plain', [G[i][j], G[i][j + 1], G[i + 1][j + 1], G[i + 1][j]], tuple(x + (y - x) * .62 * g for x, y in zip(BR, (.10, .17, .13))))
    for i in range(26): a = i * .46; q = 1.02 + .05 * math.sin(i * 1.7); torus('a', 'steel', (q * math.cos(a), q * math.sin(a), .36), .085, .028, TAR, i % 3, 8, 5)
    for i in range(11): a = R.uniform(-.6, 2.1); q = R.uniform(.95, 1.5); x, z, h = q * math.cos(a), q * math.sin(a), .28 if q < 1.1 else .0; pipe('a', 'plain', [(x, z, h), (x, z, h + .10)], .035, BONE, 8); box('a', 'glow', x - .012, z - .012, h + .10, x + .012, z + .012, h + .15)
    for i in range(5): x = -.7 + .35 * i; beam('a', 'plain', (x, .87, .30), (x, .87, .50), .26, .02, BONE, up=(0, 1, 0))
thing('wh_screw', screw)
def lamp():
    """a street lamp: the masthead of a yacht in a tractor tyre, and a ship's lantern"""
    torus('a', 'plain', (0, 0, .14), .30, .14, (.020, .020, .021), 2, 20, 10); pipe('a', 'plain', [(0, 0, 0), (0, 0, .2)], .3, (.26, .24, .18), 14); pipe('a', 'wood', [(0, 0, .1), (0, 0, 3.75)], [.085, .055], (.8, .7, .56), 10); d = .46
    pipe('a', 'wood', [(-.2, -.2, 3.42), (d, d, 3.50)], .035, (.8, .7, .56), 7); pipe('a', 'steel', [(0, 0, 2.95), (d * .7, d * .7, 3.44)], .018, TAR, 5); pipe('a', 'steel', [(d, d, 3.48), (d, d, 3.30)], .012, TAR, 5)
    pipe('a', 'steel', [(d, d, 3.33), (d, d, 3.24), (d, d, 3.22)], [.03, .13, .15], (.30, .175, .045), 12); pipe('a', 'glow', [(d, d, 3.21), (d, d, 2.97)], .105, None, 12); pipe('a', 'steel', [(d, d, 2.98), (d, d, 2.92)], [.14, .10], (.30, .175, .045), 12)
    for i in range(6): a = i * math.pi / 3; pipe('a', 'steel', [(d + .125 * math.cos(a), d + .125 * math.sin(a), 3.22), (d + .125 * math.cos(a), d + .125 * math.sin(a), 2.97)], .009, (.30, .175, .045), 4)
    for h in (1.2, 1.32, 1.44): torus('a', 'plain', (0, 0, h), .10, .022, (.38, .32, .22), 2, 12, 5)
thing('wh_lamp', lamp)
def cloth(x0, x1, h1, h0, col, kind=0):
    n, m_ = 9, 5; ph = R.uniform(0, 6)
    def P(i, j):
        t, q = i / n, j / m_; x = x0 + (x1 - x0) * t; w = .5 - abs(t - .5)
        if kind == 1: x = (x0 + x1) / 2 + (x - (x0 + x1) / 2) * (1 if q < .42 else .62)      # a shirt: the sleeves hang wider than the body
        return (x, .07 * q * math.sin(ph + t * 9) + .10 * q * math.sin(ph * 2), h1 - .09 * w * 2 - (h1 - h0) * q * (1 + .05 * math.sin(ph + t * 7)))
    for i in range(n):
        for j in range(m_):
            if kind == 1 and j > 2 and i in (0, n - 1): continue
            if kind == 2 and j > 2 and i == n // 2: continue
            face('a', 'plain', [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], tone(col, .05))
def line():
    for x in (-2.5, 2.5): beam('a', 'wood', (x, 0, 0), (x, 0, 2.15), .10, .10, (.72, .65, .55)); beam('a', 'wood', (x, -.45, 2.05), (x, .45, 2.05), .07, .06, (.72, .65, .55))
    for z in (-.38, .38): pipe('a', 'plain', [(-2.5 + .5 * i, z, 2.06 - .10 * math.sin(math.pi * i / 10)) for i in range(11)], .010, (.42, .38, .30), 5)
    global cz; k = [(WHITE, 0, 1.25), (OXIDE, 1, .8), (NAVY, 2, .95), (OCHRE, 1, .75), (BONE, 0, 1.1)]; R.shuffle(k); x = -2.35
    for c, t, l in k: w = .95 if t == 0 else .72 if t == 1 else .5; cloth(x, x + w, 2.02, 2.02 - l, c, t); x += w + .13
many('wh_line', line, (False, True))
def fence():
    for x in (-1.9, 0, 1.9): beam('a', 'wood', (x, -.05, 0), (x + R.uniform(-.05, .05), -.05, 1.25), .11, .11, (.66, .6, .5))
    for h in (.35, .95): beam('a', 'wood', (-2.02, .03, h + R.uniform(-.05, .05)), (2.02, .03, h + R.uniform(-.05, .05)), .11, .05, (.66, .6, .5), up=(0, 1, 0))
    x = -1.95
    while x < 1.9:
        w = R.uniform(.13, .24); h = R.uniform(.85, 1.45); q = R.random()
        if q > .10: beam('a', 'paint' if q < .62 else 'wood', (x + w / 2, .08, .02), (x + w / 2 + R.uniform(-.05, .05), .08, h), w, .035, R.choice((BONE, TEAL, GREEN, OXIDE, NAVY)) if q < .62 else (.8, .72, .62), up=(0, 1, 0))
        x += w + R.uniform(.015, .07)
    x = R.uniform(-1.2, 1.0); pipe('a', 'wood', [(x, .14, 0), (x + .10, .14, 1.5)], .03, (.9, .8, .6), 7); beam('a', 'paint', (x + .10, .14, 1.45), (x + .14, .14, 2.05), .16, .03, OXIDE, up=(0, 1, 0)); drape('a', [[(-1.9 + .4 * i, .10, 1.1) for i in range(5)], [(-1.95 + .42 * i, .16, .35 + .12 * math.sin(i * 2)) for i in range(5)]], (.12, .15, .12))
many('wh_fence', fence, (False, True))
def skiff(col, tr):
    def f():
        for x in (-1.1, 1.1):
            beam('a', 'wood', (x, -.62, .50), (x, .62, .50), .09, .09, (.7, .62, .5))
            for z in (-.5, .5): beam('a', 'wood', (x - .18, z * 1.15, 0), (x, z, .5), .07, .05, (.7, .62, .5)); beam('a', 'wood', (x + .18, z * 1.15, 0), (x, z, .5), .07, .05, (.7, .62, .5))
        B = lambda t: .74 * max(.02, 1 - abs(t) ** 2.6) ** .7; L = 2.15; S = [(1, .55), (.96, .72), (.84, .90), (.60, 1.04), (.30, 1.11), (0, 1.14)]; T = [-1 + i / 10 for i in range(21)]
        for s in (-1, 1):
            for (a, h), (b, g) in zip(S, S[1:]):
                for t, q in zip(T, T[1:]): P = lambda t, a, h: (t * L * (1 - .06 * (h - .55)), s * B(t) * a, h + .10 * t * t * (1 if a else .4)); face('a', 'paint', [P(t, a, h), P(q, a, h), P(q, b, g), P(t, b, g)], tone(tr if a == 1 else col, .05), [(t * L / 2, a), (q * L / 2, a), (q * L / 2, a + .2), (t * L / 2, a + .2)])
        beam('a', 'wood', (-2.05, 0, 1.19), (2.05, 0, 1.19), .07, .07, (.6, .52, .42)); pipe('a', 'plain', [(-.3, .80, .02), (.0, .95, .02), (.4, .85, .02), (.2, .7, .02), (-.1, .8, .05)], .03, (.42, .36, .26), 6)
    return f
for c, a, b in (('a', TEAL, WHITE), ('b', OXIDE, BONE)): many('wh_skiff_' + c, skiff(a, b), (False, True))
def oar(k):
    def f():
        for i in range(9): a = i * .7; pipe('a', 'plain', [(.34 * math.cos(a), .34 * math.sin(a), 0), (.34 * math.cos(a), .34 * math.sin(a), R.uniform(.06, .11))], R.uniform(.06, .10), (.38, .37, .33), 7)
        g = R.uniform(-.07, .07); pipe('a', 'wood', [(0, 0, 0), (g, 0, 1.35)], .032, (.9, .82, .66), 8); beam('a', 'paint', (g, 0, 1.3), (g * 1.4, 0, 2.0), .19, .028, (BONE, TEAL, OXIDE)[k], up=(0, 1, 0))
        if k == 0: beam('a', 'paint', (-.38, .06, .95), (.42, .06, .99), .20, .03, WHITE, up=(0, 1, 0))
        if k == 1: torus('a', 'plain', (g * .5, .05, .88), .25, .065, (.42, .40, .35), 1, 20, 8, stripe=(.25, .045, .028))
        if k == 2: beam('a', 'paint', (-.3, .06, 1.02), (.36, .06, .98), .18, .03, BONE, up=(0, 1, 0)); pipe('a', 'plain', [(g * 1.4, 0, 1.98), (g * 1.4, 0, 2.10), (g * 1.4, 0, 2.14)], [.13, .12, .02], NAVY, 12)
    return f
for k, c in enumerate('abc'): thing('wh_oar_' + c, oar(k))
def anchor():
    """a stockless thing it is not: an old anchor, stood against its own stock"""
    pipe('a', 'steel', [(0, 0, .35), (0, -.25, 2.5)], [.12, .085], TAR, 10); pipe('a', 'steel', [(-1.0, -.24, 2.25), (1.0, -.20, 2.25)], .055, TAR, 8); torus('a', 'steel', (0, -.27, 2.68), .18, .035, TAR, 1, 14, 6)
    pipe('a', 'steel', [(-1.05, .02, 1.05), (-.8, .02, .55), (-.4, .0, .22), (0, 0, .12), (.4, .0, .22), (.8, .02, .55), (1.05, .02, 1.05)], [.06, .10, .125, .14, .125, .10, .06], TAR, 10)
    for s in (-1, 1): face('a', 'steel', [(s * 1.12, -.02, 1.22), (s * 1.12, .26, .84), (s * .80, .24, .66), (s * .72, 0, .74), (s * .80, -.24, .66), (s * 1.12, -.24, .84)], TAR)
    P = [(0, -.27, 2.5), (.3, .1, 1.5), (.55, .4, .5), (.9, .6, .08), (1.3, .5, .08), (1.5, .1, .08)]
    for a, b in zip(P, P[1:]):
        n = max(1, int(math.dist(a, b) / .15))
        for i in range(n): t = i / n; torus('a', 'steel', tuple(a[q] + (b[q] - a[q]) * t for q in range(3)), .075, .022, OXIDE, i % 2, 8, 5)
thing('wh_hook', anchor)
def plates():
    """hull plates, cut and stacked by the breakers"""
    for i in range(9):
        a = R.uniform(-.18, .18); x, z, h = R.uniform(-.25, .25), R.uniform(-.2, .2), .05 + .10 * i; l, w = R.uniform(1.5, 1.9) * (1 - .03 * i), R.uniform(1.0, 1.25) * (1 - .03 * i); c = R.choice((OXIDE, NAVY, WHITE, TEAL, GREY)); q = [(-l, -w), (-l * .2, -w), (l * .1, -w * .8), (l, -w), (l, w * .5), (l * .7, w), (-l, w)]; r = [(x + e * math.cos(a) - f * math.sin(a), z + e * math.sin(a) + f * math.cos(a)) for e, f in q]
        face('a', 'steel', [(e, f, h + .04) for e, f in r], tone(c)); [face('a', 'steel', [(*r[j], h), (*r[(j + 1) % 7], h), (*r[(j + 1) % 7], h + .04), (*r[j], h + .04)], tuple(v * .6 for v in c)) for j in range(7)]
    face('a', 'steel', [(-1.9, 1.15, 0), (1.2, 1.55, 0), (1.1, .95, 1.7), (-1.7, .75, 1.9)], tone(WHITE)); face('a', 'steel', [(1.3, 1.3, 0), (2.1, -.9, 0), (1.75, -.9, 1.3), (1.35, .9, 1.5)], tone(OXIDE))
    for x in (-1.2, -.3, .6): porthole('a', x, 1.16 + .05 * x, .95, (0, 1), .2) if x != .6 else None
def plates_b():
    """the same, another day: ribs, a hatch, a bow plate with half a name"""
    for i in range(8):
        a = R.uniform(-.18, .18); x, z, h = R.uniform(-.25, .25), R.uniform(-.2, .2), .05 + .10 * i; l, w = R.uniform(1.5, 1.9) * (1 - .03 * i), R.uniform(1.0, 1.25) * (1 - .03 * i); c = R.choice((OXIDE, GREEN, OXIDE, GREY, NAVY)); q = [(-l, -w), (-l * .2, -w), (l * .1, -w * .8), (l, -w), (l, w * .5), (l * .7, w), (-l, w)]; r = [(x + e * math.cos(a) - f * math.sin(a), z + e * math.sin(a) + f * math.cos(a)) for e, f in q]
        face('a', 'steel', [(e, f, h + .04) for e, f in r], tone(c)); [face('a', 'steel', [(*r[j], h), (*r[(j + 1) % 7], h), (*r[(j + 1) % 7], h + .04), (*r[j], h + .04)], tuple(v * .6 for v in c)) for j in range(7)]
    for k in range(5): x = -1.5 + .55 * k; pipe('a', 'steel', [(x, 1.25, 0), (x + .05, 1.15, .7), (x + .02, .7, 1.25), (x, .1, 1.45)], .05, OXIDE, 6)
    face('a', 'steel', [(1.15, 1.35, 0), (2.0, .2, 0), (1.9, -.1, 1.15), (1.1, 1.0, 1.45)], tone(NAVY)); pipe('a', 'steel', [(-.9, -.3, 1.0), (-.9, -.3, 1.22)], .42, GREY, 14); torus('a', 'steel', (-.9, -.3, 1.3), .16, .03, OXIDE, 2, 14, 6)
thing('wh_plates_b', plates_b); thing('wh_plates', plates)
BRASS = (.40, .255, .075)
def machine():
    """the tide machine: eleven wheels, one for each thing that pulls at the sea, and a wire that adds them up"""
    box('a', 'wood', -1.45, -.42, 0, 1.45, .42, .78, (.52, .34, .22), .05); box('a', 'wood', -1.5, -.47, .78, 1.5, .47, .84, (.45, .30, .20), .03)
    for x in (-1.0, -.0, 1.0): box('a', 'wood', x - .44, .42, .10, x + .44, .44, .70, (.60, .42, .28), .04); pipe('a', 'plain', [(x, .45, .4), (x, .48, .4)], .03, BRASS, 8)
    for x in (-1.42, 1.42): beam('a', 'plain', (x, -.1, .84), (x, -.1, 2.05), .07, .07, BRASS)
    for h in (1.08, 1.98): beam('a', 'plain', (-1.45, -.1, h), (1.45, -.1, h), .07, .05, BRASS, up=(0, 1, 0))
    top = []; 
    for i in range(11):
        up = i % 2; x = -1.22 + .215 * i; r = (.17, .145, .125, .155, .11, .165, .12, .14, .105, .15, .115)[i]; h = 1.72 if up else 1.34; torus('a', 'plain', (x, -.02, h), r, .018, BRASS, 1, 26, 6)
        for q in range(5 if i != 7 else 4): a = q * 2 * math.pi / 5 + i; pipe('a', 'plain', [(x, -.02, h), (x + r * math.cos(a), -.02, h + r * math.sin(a))], .010, BRASS, 5)
        pipe('a', 'plain', [(x, -.10, h), (x, .03, h)], .03, BRASS, 10); top.append((x, .0, h + r if up else h - r))
    pipe('a', 'plain', [(-1.42, 0, 1.5)] + top + [(1.34, .0, 1.5), (1.34, .1, 1.05)], .006, (.5, .48, .42), 4)
    pipe('a', 'plain', [(.75, .16, 1.02), (1.25, .16, 1.02)], .14, WHITE, 18); pipe('a', 'plain', [(.70, .16, 1.02), (1.30, .16, 1.02)], .025, BRASS, 8); face('a', 'plain', [(.76, .30, 1.02), (1.24, .30, 1.02), (1.24, .56, .86), (.76, .56, .86)], WHITE); face('a', 'plain', [(.76, .50, .86), (1.24, .50, .86), (1.26, .48, .30), (.78, .50, .25)], WHITE)
    pipe('a', 'plain', [(.80 + .05 * i, .31 + .002 * i, 1.02 + .035 * math.sin(i * 1.3)) for i in range(9)], .005, NAVY, 4); pipe('a', 'plain', [(-1.5, .1, 1.3), (-1.66, .1, 1.3), (-1.66, .1, 1.13), (-1.78, .1, 1.13)], .018, BRASS, 7)
    box('a', 'plain', -1.15, .05, .84, -.75, .34, .88, (.10, .045, .03)); box('a', 'plain', -1.12, .07, .88, -.78, .32, .90, WHITE); pipe('a', 'plain', [(-.45, .2, .84), (-.45, .2, .90), (-.45, .2, .96)], [.05, .05, .02], BRASS, 10); pipe('a', 'plain', [(-.15, .22, .85), (.15, .30, .85)], .012, BRASS, 5)
thing('wh_machine', machine)
def helm():
    """what is left of a bridge: wheel, compass, telegraph"""
    box('a', 'steel', -1.4, -.55, 0, 1.4, -.05, 1.0, (.36, .35, .31), .04); beam('a', 'steel', (-1.45, -.3, 1.03), (1.45, -.3, 1.03), .62, .05, TAR)
    for i in range(9): x = -1.25 + .31 * i; pipe('a', 'plain', [(x, -.42, 1.05), (x, -.42, 1.09)], .09, BRASS, 14); pipe('a', 'plain', [(x, -.42, 1.09), (x, -.42, 1.10)], .075, WHITE, 14)
    pipe('a', 'steel', [(0, .25, 0), (0, .25, 1.0)], [.16, .10], TAR, 12); torus('a', 'wood', (0, .33, 1.05), .42, .035, (.75, .5, .3), 1, 26, 7)
    for i in range(8): a = i * math.pi / 4 + .2; pipe('a', 'wood', [(0, .33, 1.05), (.58 * math.cos(a), .33, 1.05 + .58 * math.sin(a))], .020, (.75, .5, .3), 6)
    pipe('a', 'plain', [(0, .28, 1.05), (0, .38, 1.05)], .07, BRASS, 12); x = .95; pipe('a', 'plain', [(x, .3, 0), (x, .3, .95)], [.14, .07], BRASS, 12); pipe('a', 'plain', [(x, .18, 1.1), (x, .42, 1.1)], .19, BRASS, 18); pipe('a', 'plain', [(x, .42, 1.1), (x, .43, 1.1)], .16, WHITE, 18); pipe('a', 'plain', [(x, .44, 1.1), (x + .12, .46, 1.36)], .018, BRASS, 6)
    x = -.95; pipe('a', 'wood', [(x, .3, 0), (x, .3, .95)], .17, (.6, .4, .26), 8); pipe('a', 'plain', [(x, .3, .95), (x, .3, 1.08), (x, .3, 1.2)], [.19, .19, .06], BRASS, 14)
thing('wh_helm', helm)
def shells():
    """a row of shells, four metres of a boy's counting"""
    for i in range(24): x, z = -1.95 + i * .168 + R.uniform(-.02, .02), R.uniform(-.03, .03); q = R.uniform(.045, .065); pipe('a', 'plain', [(x, z, .0), (x, z, .03), (x, z, .05)], [q, q * .8, .01], R.choice((WHITE, WHITE, BONE, (.33, .22, .17), (.16, .18, .22))), 9)
many('wh_shells', shells, (False, True))
json.dump(PLANS, open(os.path.join(OUT, 'plans%s.json' % ('_' + ONLY[0] if ONLY else '')), 'w'))
