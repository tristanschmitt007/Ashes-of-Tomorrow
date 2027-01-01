"""Grünwehr's own pieces as .blend files for tools/art_kit.py: firs as thick as silos, the decks, rope bridges and cabins up in them, farmhouses that the
forest has swallowed to the eaves, the hedge that moves, and what people who plant for a living have standing about.
Run: python -I tools/art_gruenwehr.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up."""
import sys, os, zlib
import numpy as np
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_wrackhafen.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the houses')], _p, 'exec'), globals())
BIG = []                                                # surfaces with more points than faces can be written down one by one: (layer, points [rows][cols][3], colours)
MOSS, MOSS2, BARK, SHINGLE, LOG, LEAF, CREAM = (.060, .100, .020), (.105, .165, .032), (.150, .112, .080), (.175, .150, .125), (.200, .145, .095), (.045, .090, .025), (.52, .46, .33)

# ---------------------------------------------------------------- noise over grids; `per`: after how many cells it starts again (round a trunk)
def vn(u, v, seed, per=None):
    T = np.random.RandomState(seed).rand(256, 256).astype(np.float32); i, j = np.floor(u).astype(int), np.floor(v).astype(int); f, g = u - i, v - j; f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    w = (lambda q: np.mod(q, per) % 256) if per else (lambda q: q % 256); a = lambda p, q: T[w(p), q % 256]
    return (a(i, j) * (1 - f) + a(i + 1, j) * f) * (1 - g) + (a(i, j + 1) * (1 - f) + a(i + 1, j + 1) * f) * g
def fbm(u, v, seed, per=None, n=4):
    s, k, t = 0, 1, 0
    for q in range(n): s = s + k * vn(u * 2 ** q, v * 2 ** q, seed + q, per * 2 ** q if per else None); t += k; k *= .55
    return s / t
def sstep(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def blend(f, a, b): return np.asarray(a) * (1 - f[..., None]) + np.asarray(b) * f[..., None]
def sheet(layer, X, Z, Y, C, ground=False):
    """ground: what is under the earth is not there"""
    BIG.append((layer, np.stack([X, -Z, Y] if not TURN else [Z, -X, Y], -1).astype(np.float32), C.astype(np.float32), ground))
def m_bark(t, ob, uv, col):
    f = noise_n(t, ob, 22, 5, .7); return mix(t, .75, col, mix(t, f, (.45, .45, .45), (1.5, 1.5, 1.5)), 'MULTIPLY'), f, .95
def pipe(layer, mat, pts, r, col=None, n=8, k=.08, cap=True):
    """as in art_wrackhafen.py, but the grain runs along it at its true size"""
    c = tone(col, k); rings, u = [], R.random() * 4; ov = R.random() * 4; us = []
    for i, p in enumerate(pts):
        a, b = Vector(pts[max(0, i - 1)]), Vector(pts[min(len(pts) - 1, i + 1)]); d = (b - a).normalized(); e = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized(); w = d.cross(e); q = r[i] if isinstance(r, (list, tuple)) else r
        rings.append([Vector(p) + e * q * math.cos(2 * math.pi * j / n) + w * q * math.sin(2 * math.pi * j / n) for j in range(n)]); u += (Vector(p) - Vector(pts[i - 1])).length / 2 if i else 0; us.append((u, q))
    for i in range(len(rings) - 1):
        for j in range(n): (u0, q0), (u1, q1) = us[i], us[i + 1]; face(layer, mat, [rings[i][j], rings[i][(j + 1) % n], rings[i + 1][(j + 1) % n], rings[i + 1][j]], c, [(u0, ov + j * q0 * 3.14 / n), (u0, ov + (j + 1) * q0 * 3.14 / n), (u1, ov + (j + 1) * q1 * 3.14 / n), (u1, ov + j * q1 * 3.14 / n)])
    if cap: face(layer, mat, rings[0], tuple(v * .8 for v in c)); face(layer, mat, rings[-1], tuple(v * .8 for v in c))
_new = new
def new():
    _new(); BIG.clear(); MAT['bark'] = material('bark', m_bark)
    m = bpy.data.materials.new('foxfire'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.10, .45, .20, 1); b.inputs['Emission Color'].default_value = (.10, .90, .34, 1); b.inputs['Emission Strength'].default_value = .75; MAT['foxfire'] = m
_save = save
def save(name, jobs):
    for layer, P, C, ground in BIG:
        ny, nx = P.shape[:2]; i = np.arange((ny - 1) * (nx - 1)).reshape(ny - 1, nx - 1); i = (i // (nx - 1)) * nx + i % (nx - 1); q = np.stack([i, i + 1, i + nx + 1, i + nx], -1).reshape(-1, 4)
        bad = np.isnan(P).any(-1).reshape(-1); q = q[~bad[q].any(1)]; P, C = np.nan_to_num(P), np.nan_to_num(C)
        if ground: z_ = P[..., 2].reshape(-1); q = q[(z_[q] > 0).any(1)]; P[..., 2] = np.maximum(P[..., 2], -.01)
        me = bpy.data.meshes.new('bark'); me.vertices.add(ny * nx); me.vertices.foreach_set('co', P.reshape(-1)); me.loops.add(q.size); me.loops.foreach_set('vertex_index', q.reshape(-1).astype(np.int32)); me.polygons.add(len(q)); me.polygons.foreach_set('loop_start', np.arange(0, q.size, 4, dtype=np.int32)); me.polygons.foreach_set('loop_total', np.full(len(q), 4, np.int32)); me.polygons.foreach_set('use_smooth', np.ones(len(q), bool)); me.update(calc_edges=True)
        a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); a.data.foreach_set('color', np.concatenate([C.reshape(-1, 3), np.ones((ny * nx, 1), np.float32)], 1).reshape(-1)); me.materials.append(MAT['bark']); o = bpy.data.objects.new('%s:bark' % layer, me); bpy.context.scene.collection.objects.link(o)
    _save(name, jobs)

# ---------------------------------------------------------------- the firs. Before the war somebody made them grow like this
def bark(u, v, seed, per):
    """depth 0 (crack) .. 1 (plate), and its colour. u counts plates round the trunk, v metres along it"""
    w = v + .55 * vn(u * .5, v * 1.3, seed + 9, max(1, per // 2)) + .12 * vn(u * 2, v * 4, seed + 8, per * 2); uu = u + .55 * (vn(u * .5, v * .9, seed + 6, max(1, per // 2)) - .5); uu = np.mod(uu, per)
    rid = lambda q: 1 - np.abs(2 * q - 1); a = rid(vn(uu, w * .55, seed, per)); b = rid(vn(np.mod(uu * 2, per * 2), w * 1.5 + 7, seed + 1, per * 2)); c_ = rid(vn(np.mod(uu * 4, per * 4), w * 3.4 + 3, seed + 5, per * 4)); fine = fbm(u * 7, v * 8, seed + 2, per * 7, 3)
    d = sstep(a, .03, .42) * (.45 + .55 * sstep(b, .03, .45)) * (.72 + .28 * sstep(c_, .02, .5)); d = d * (.70 + .30 * fine); tint = vn(u * .35, v * .3, seed + 3, max(1, int(per * .35))); c = blend(np.clip(d * 1.25, 0, 1) ** 1.25, (.0075, .0055, .0045), (.158, .117, .086)); c = c * (.62 + .62 * tint[..., None]) * (.80 + .4 * fine[..., None])
    return d, blend(sstep(fbm(u * .45, v * .7, seed + 4, max(1, int(per * .45)), 4), .56, .70) * .6 * d, c, (.200, .222, .172))
def mossy(c, m, u, v, seed, per):
    """moss over the bark: a pelt with lights and hollows, and last year's needles in it"""
    f = fbm(u * 9, v * 11, seed + 40, per * 9, 3); g = vn(u * .9, v * 1.1, seed + 41, max(1, int(per * .9))); k = blend(f ** 1.3, np.array((.016, .030, .005)), (.118, .168, .030)); k = blend(g * .55, k, (.090, .098, .022)); n = vn(u * 22, v * 22, seed + 42, per * 22) > .955; k[n] = (.13, .075, .03); return blend(m, c, k), f
def trunk(layer, r0, lo, hi, seed, roots=7, hole=None, mist=None, taper=.016, step=.021, cut=None):
    rs = np.random.RandomState(seed); nt = int(2 * math.pi * r0 / step); nh = int((hi - lo) / step / 1.25); th = np.linspace(0, 2 * math.pi, nt + 1)[None, :]; h = np.linspace(lo, hi, nh)[:, None]; th, h = np.broadcast_arrays(th, h); per = int(2 * math.pi * r0 / .26); u = th / (2 * math.pi) * per
    r = r0 * (1 - taper * np.maximum(h, 0)) * (1 + .05 * np.sin(2 * th + seed) + .03 * np.sin(3 * th + seed * 2 + h * .12)); flare = np.zeros_like(r); R_ = []
    if lo >= -1 and roots:
        for k in range(roots):
            a = 2 * math.pi * (k + rs.uniform(-.22, .22)) / roots; amp, wd, fall = rs.uniform(.75, 1.45), rs.uniform(.20, .30), rs.uniform(.75, 1.25); q = np.abs(np.angle(np.exp(1j * (th - a)))); flare += amp * np.exp(-(q / wd) ** 2) * np.exp(-np.maximum(h, 0) / fall); R_.append((a, amp, wd))
        r = r + flare + .35 * np.exp(-np.maximum(h, 0) / .7)
    d, c = bark(u, h, seed, per); big = fbm(u * .25, h * .35, seed + 20, max(1, int(per * .25)), 3); r = r + .15 * d + .30 * (big - .5)
    m = sstep(fbm(u * .42, h * .8, seed + 30, max(1, int(per * .42)), 5) + .34 * np.exp(-np.maximum(h, 0) / 1.7) + .10 * np.cos(th + 2.3) + .10 * (1 - d), .60, .74) * (.55 + .45 * sstep(vn(u * 5, h * 8, seed + 31, per * 5), .2, .6)); c, fz = mossy(c, m, u, h, seed, per); r = r + m * (.03 + .05 * fz)
    if hole:                                             # a way in: the wood is gone there, and it is dark
        a, w, top = hole; s = np.angle(np.exp(1j * (th - a))) * r0; arch = top - .9 * (s / w) ** 2; k = sstep(w - np.abs(s), -.06, .16) * sstep(arch - h, -.06, .16); r = r - k * (flare + 1.15); c = c * (1 - .93 * k[..., None])
    if mist: k = sstep(-h, 1.0, mist); c = blend(k * .92, c, (.030, .046, .044))
    X, Z = r * np.cos(th), r * np.sin(th)
    for name_, a, b in (cut or ((layer, lo, hi),)):
        i = (h[:, 0] >= a - .03) & (h[:, 0] <= b + .03); sheet(name_, X[i], Z[i], h[i], c[i])
    return R_
def root(layer, a, r0, ln, r1, seed, wob=.5, fork=True, start=None):
    """a root that leaves the trunk at the angle a and has gone under after ln metres"""
    rs = np.random.RandomState(seed); n = int(ln / .028); t = np.linspace(0, 1, n); ph = rs.uniform(0, 6, 4); ang = a + wob * (np.sin(t * 3.1 + ph[0]) - math.sin(ph[0])) * .6 + .22 * (np.sin(t * 8 + ph[1]) - math.sin(ph[1])); dx, dz = np.cos(ang), np.sin(ang); x0, z0 = start or (r0 * math.cos(a), r0 * math.sin(a)); x = x0 + np.cumsum(dx) * ln / n; z = z0 + np.cumsum(dz) * ln / n
    rad = r1 * (1 - .78 * t ** .8); h = r1 * (.75 - 1.02 * t) * (1 - .35 * np.sin(t * 9 + ph[2]) * t) ; m = 64; q = np.linspace(0, 2 * math.pi, m + 1)[None, :]; tt = t[:, None]; per = max(4, int(2 * math.pi * r1 / .20)); u = np.broadcast_to(q / (2 * math.pi) * per, (n, m + 1)); v = np.broadcast_to(tt * ln, (n, m + 1)); d, c = bark(u, v, seed, per)
    up = np.sin(q); mm = sstep(fbm(u * .7, v * 1.1, seed + 5, max(1, int(per * .7)), 4) + .30 * up + .18 * (.5 - tt), .55, .72); c, fz = mossy(c, mm, u, v, seed, per); R2 = rad[:, None] * (1 + .10 * np.sin(2 * q + ph[3] + tt * 5)) + .10 * (d - .5) * min(1, r1 * 2) + mm * (.015 + .035 * fz)
    sheet(layer, x[:, None] - dz[:, None] * np.cos(q) * R2, z[:, None] + dx[:, None] * np.cos(q) * R2, h[:, None] + up * R2, c, True)
    if fork and ln > 2.4: i = int(n * rs.uniform(.28, .5)); root(layer, float(ang[i]) + rs.choice([-1, 1]) * rs.uniform(.5, .8), 0, ln * rs.uniform(.45, .7), float(rad[i]) * .8, seed + 77, wob, False, (float(x[i]), float(z[i])))
def bracket(layer, a, r, h, w, col=CREAM):
    """a shelf of fungus on the bark"""
    n = 12; o = (r * math.cos(a), r * math.sin(a))
    for k, (rr, hh, c) in enumerate(((w, 0, col), (w * .97, .05, tuple(q * .62 for q in col)), (w * .55, .11, (.20, .12, .06)))):
        ring = [(o[0] + rr * math.cos(a + e), o[1] + rr * math.sin(a + e), h + hh) for e in [(-1.5 + 3.0 * i / n) for i in range(n + 1)]]; face(layer, 'plain', ring, tone(c, .06))
        if k: [face(layer, 'plain', [old[i], old[i + 1], ring[i + 1], ring[i]], tone(c, .06)) for i in range(n)]
        old = ring
def stub(layer, a, r, h, ln, seed): rs = random.Random(seed); d = (math.cos(a), math.sin(a)); pipe(layer, 'plain', [(d[0] * (r - .2), d[1] * (r - .2), h), (d[0] * (r + ln * .5), d[1] * (r + ln * .5), h + .05), (d[0] * (r + ln), d[1] * (r + ln), h - .12 - rs.random() * .2)], [.13, .08, .05], (.045, .036, .030), 9)
def collar(layer, r, h, cables):
    """the old bracing: a band of steel round the trunk, with the cables that go from tree to tree"""
    for k in (-.16, .16): torus(layer, 'steel', (0, 0, h + k), r, .035, GREY, 2, 60, 6)
    pipe(layer, 'steel', [(0, 0, h - .13), (0, 0, h + .13)], r, (.10, .11, .10), 60, cap=False)
    for a in cables: d = (math.cos(a), math.sin(a)); box(layer, 'steel', d[0] * (r + .2) - .13, d[1] * (r + .2) - .13, h - .16, d[0] * (r + .2) + .13, d[1] * (r + .2) + .13, h + .16, OCHRE); pipe(layer, 'steel', [(d[0] * (r + .3), d[1] * (r + .3), h), (d[0] * (r + 1.0), d[1] * (r + 1.0), h + .22)], .055, OCHRE, 8); pipe(layer, 'steel', [(d[0] * (r + 1.0), d[1] * (r + 1.0), h + .22), (d[0] * (r + 9), d[1] * (r + 9), h + 2.9)], .028, TAR, 6)
def fir(name, r0, seed, roots=7, hole=None, more=None, H=13.5):
    if not want(name): return
    new(); q = trunk('a', r0, -.15, H, seed, roots, hole); rs = random.Random(seed)
    for k, (a, amp, w) in enumerate(q):
        if hole and abs(math.atan2(math.sin(a - hole[0]), math.cos(a - hole[0]))) < .5: continue
        root('a', a, r0 + amp * .45, rs.uniform(3.4, 6.5), .36 + amp * .20, seed * 10 + k)
    for _ in range(3): stub('a', rs.uniform(-.6, 2.2), r0, rs.uniform(4.5, H - 2), rs.uniform(.7, 1.9), rs.randrange(999))
    for _ in range(3): a, h = rs.uniform(-.2, 1.8), rs.uniform(.9, 2.6); [bracket('a', a + .10 * i, r0 + .16 + .5 * math.exp(-h), h + .34 * i, rs.uniform(.18, .36)) for i in range(rs.randint(1, 3))]
    if more: more()
    save(name, [dict(out=name, rest='gone', s=2, samples=20)])
fir('gw_fir_a', 2.45, 3, more=lambda: collar('a', 2.45 * .88 + .22, 7.4, (-.35, 1.9)))
fir('gw_fir_b', 2.1, 11, 6)
fir('gw_fir_c', 2.75, 23, 8, more=lambda: collar('a', 2.75 * .87 + .22, 8.3, (.15, 2.5)))
def great_door():
    """the way into the Great Fir: the frame is as old as the town, the leaf over it older"""
    z = 3.1 + .62
    for s_ in (-1, 1): beam('a', 'wood', (s_ * 1.02, z, 0), (s_ * .92, z - .25, 2.35), .24, .26, (.62, .52, .40), up=(0, 1, 0)); beam('a', 'wood', (s_ * .95, z - .25, 2.25), (0, z - .28, 3.05), .22, .24, (.62, .52, .40), up=(0, 1, 0)); lantern_leaf('a', s_ * 1.34, z + .05, 1.9)
    pts = [(0, .62), (.10, .50), (.34, .44), (.24, .28), (.44, .10), (.24, .02), (.30, -.18), (.08, -.16), (.03, -.42), (-.03, -.42), (-.08, -.16), (-.30, -.18), (-.24, .02), (-.44, .10), (-.24, .28), (-.34, .44), (-.10, .50)]
    face('a', 'steel', [(x * .8, z + .0, 3.10 + y * .8) for x, y in pts], (.10, .22, .12), pts)
    box('a', 'plain', -.90, 2.3, .0, .90, 3.42, 2.20, (.006, .006, .007)); face('a', 'plain', [(-.90, z - .30, 2.19), (.90, z - .30, 2.19), (0, z - .30, 2.95)], (.006, .006, .007))
    for s_ in (-1, 1):                                  # a porch of boards from the frame back into the bark
        for k in range(5): h = .05 + k * .45; beam('a', 'wood', (s_ * 1.0, 2.2, h + .2), (s_ * 1.0, z - .02, h + .2), .07, .43, (.50, .42, .32), up=(0, 0, 1))
        for k in range(4): u = k / 4 + .125; beam('a', 'wood', (s_ * 1.22 * (1 - u), 2.1, 2.34 + .82 * u), (s_ * 1.22 * (1 - u), z + .22, 2.30 + .82 * u), .40, .05, (.44, .37, .28), up=(s_ * .56, 0, .83))
    for k in range(3): box('a', 'wood', -1.0 - .12 * k, z + .05 + .40 * k, -.02, 1.0 + .12 * k, z + .48 + .40 * k, .30 - .10 * k, (.62, .54, .42))
def lantern_leaf(layer, x, z, h):
    """a glass with foxfire in it. Nobody up here lights a flame who does not have to"""
    pipe(layer, 'steel', [(x, z, h + .44), (x, z, h + .30)], .012, TAR, 5); pipe(layer, 'foxfire', [(x, z, h), (x, z, h + .05), (x, z, h + .20), (x, z, h + .25)], [.06, .10, .10, .05], None, 10); torus(layer, 'steel', (x, z, h + .25), .055, .018, TAR, 2, 10, 5); torus(layer, 'steel', (x, z, h), .06, .016, TAR, 2, 10, 5)
fir('gw_fir_hollow', 3.1, 41, 9, hole=(math.pi / 2, 1.02, 2.75), H=14, more=lambda: great_door())

# ---------------------------------------------------------------- up in them: the trunks as they go through the decks and on, and down into the haze
def upper(name, r0, seed, cables):
    if not want(name): return
    new(); trunk('oben', r0, -13, 9.5, seed, 0, mist=10.5, taper=.022, cut=(('unten', -13, 0), ('oben', 0, 9.5))); collar('oben', r0 * .95 + .22, 4.6, cables); rs = random.Random(seed)
    for _ in range(3): stub('oben', rs.uniform(-.6, 2.2), r0, rs.uniform(3.4, 8), rs.uniform(.7, 1.6), rs.randrange(999))
    save(name, [dict(out=name + '_low', show=['unten'], rest='gone', s=1.5, samples=16), dict(out=name + '_top', show=['oben'], rest='gone', s=2, samples=20)])
upper('gw_up_a', 2.0, 103, (-.35, 1.9)); upper('gw_up_b', 1.75, 111, (.2, 2.6)); upper('gw_up_c', 2.6, 141, (-.2, .9, 1.9, 3.1))

GW = (.66, .58, .46)                                    # the wood they build with: larch, grey in a year
def deck(c, seed):
    def f():
        R.seed(seed); z = -.02
        while z < 4.0:
            w = R.uniform(.20, .34); w = min(w, 4.04 - z) if z + w > 3.9 else w
            if w < .1: break
            x = -.03
            while x < 4.0: e = 4.03 if x > 1.7 or R.random() < .35 else R.uniform(1.4, 2.8); beam('a', 'wood', (x, z + w / 2, -.04 + R.uniform(-.012, .012)), (e - .012, z + w / 2, -.04 + R.uniform(-.012, .012)), w * .965, .07, GW if R.random() > .16 else (.42, .50, .30), k=.20); x = e
            z += w
        for x in (.5, 2.0, 3.5): beam('a', 'wood', (x, .0, -.17), (x, 4.0, -.17), .22, .18, (.22, .19, .15), k=.03)
        for _ in range(c): x, z = R.uniform(.3, 3.7), R.uniform(.3, 3.7); beam('a', 'wood', (x - .4, z, .015), (x + .4, z + R.uniform(-.1, .1), .015), .24, .04, (.74, .64, .48))
    return f
def many(name, builds, turn=(False,), jobs=None):
    global TURN
    for q in turn:
        n = name + ('' if len(turn) == 1 else '_y' if q else '_x')
        if want(n): new(); TURN = q; R.seed(zlib.crc32(name.encode())); builds(); save(n, [dict(out=n, rest='gone', s=2, samples=18)] if not jobs else [dict(out=n + '_' + o, show=[l], rest='gone', s=2, samples=18) for o, l in jobs]); TURN = False
for i, v in enumerate('abc'): many('gw_deck_' + v, deck(i, 50 + i), (False, True))
def rail(layer, z, kind, x0=0., x1=4.):
    """a railing of what the storms bring down: posts with the bark on, a wattle of hazel, a rope"""
    for x in (x0 + .06, (x0 + x1) / 2, x1 - .06): pipe(layer, 'plain', [(x, z, -.25), (x + R.uniform(-.03, .03), z, 1.02 + R.uniform(-.03, .08))], .055, (.13, .10, .07), 8)
    for h, r in ((.95, .042), (.50, .034)) if kind != 'w' else ((.95, .042),): pipe(layer, 'plain', [(x0 + (x1 - x0) * i / 6, z + R.uniform(-.02, .02), h + R.uniform(-.03, .03)) for i in range(7)], r, (.17, .13, .09), 7)
    if kind == 'w':
        n = 27
        for k in range(13): pipe(layer, 'plain', [(x0 + (x1 - x0) * i / n, z + .045 * math.sin(i * math.pi / 3 + k * math.pi), .04 + k * .066 + .012 * math.sin(i * .9 + k)) for i in range(n + 1)], .017, R.choice(((.14, .10, .06), (.19, .14, .085), (.10, .085, .055), (.13, .14, .07))), 5, k=.2)
def hang(layer, x, z, h, ln, seed):
    """a beard of moss and root under the edge"""
    rs = random.Random(seed)
    for i in range(14): a, b, l = x + rs.uniform(-.35, .35), z + rs.uniform(-.05, .08), ln * rs.uniform(.35, 1); pipe(layer, 'plain', [(a, b, h), (a + rs.uniform(-.05, .05), b + .02, h - l * .5), (a + rs.uniform(-.09, .09), b, h - l)], [.030, .020, .004], rs.choice((MOSS, MOSS2, (.11, .12, .06), (.10, .08, .05))), 5, k=.2)
def edge(kind, seed):
    """the edge of a deck that looks at us: the rim log, the ends of the joists, the struts that go down and back to the trunk, and the railing"""
    def f():
        pipe('a', 'wood', [(0, 3.98, -.19), (2, 3.99, -.20), (4, 3.98, -.19)], .15, (.52, .43, .32), 12)
        for x in (.5, 1.5, 2.5, 3.5): pipe('a', 'wood', [(x, 3.6, -.34), (x, 4.16 + R.uniform(-.04, .05), -.34)], .10, (.62, .50, .36), 9)
        for x in (1.0, 3.0): beam('a', 'wood', (x, 3.86, -.38), (x + R.uniform(-.1, .1), 2.55, -2.6), .17, .17, (.34, .28, .21), up=(1, 0, 0))
        if kind != '0': rail('a', 3.93, kind)
        for _ in range(3): hang('a', R.uniform(.4, 3.6), 4.02, -.26, R.uniform(.35, 1.1), R.randrange(999))
    return f
for v, k in (('a', 'r'), ('b', 'w'), ('o', '0')): many('gw_edge_' + v, edge(k, 0), (False, True))
for v, k in (('a', 'r'), ('b', 'w')): many('gw_rail_' + v, lambda k=k: rail('a', .07, k), (False, True))      # the railing on the far side

def bridge():
    """4 m of a hanging bridge, 2 wide: slats on two ropes, two more to hold on to, and a zigzag of cord between them"""
    x = .0
    while x < 3.98:
        w = R.uniform(.13, .24)
        if x + w > 4.0: w = 4.0 - x
        if R.random() > .05: dz = R.uniform(-.05, .05); beam('deck', 'wood', (x + w / 2, .12 + dz, -.03 + R.uniform(-.012, .012)), (x + w / 2 + R.uniform(-.02, .02), 1.88 + dz, -.03 + R.uniform(-.012, .012)), w * .90, .045, GW if R.random() > .2 else (.44, .50, .32), k=.22)
        x += w + R.uniform(.012, .045)
    for z, l in ((.10, 'fern'), (1.90, 'nah')):
        for h, r in ((-.08, .035), (.98, .030), (.50, .018)): pipe(l, 'plain', [(i * .5, z + .01 * math.sin(i * 2), h) for i in range(9)], r, (.26, .21, .13), 7)
        for i in range(8): pipe(l, 'plain', [(i * .5, z, -.08), (i * .5 + .25, z, .98), (i * .5 + .5, z, -.08)], .012, (.22, .18, .11), 5)
        for q in (0, 2, 4): pipe(l, 'plain', [(q, z, -.10), (q, z, .98)], .016, (.22, .18, .11), 5)
many('gw_bridge', bridge, (False, True), (('deck', 'deck'), ('far', 'fern'), ('near', 'nah')))
def gatepost():
    """where a bridge is tied up: two posts, carved, a turn of rope round each"""
    for z in (.02, 1.98): pipe('a', 'wood', [(0, z, -.5), (0, z, 1.62), (0, z, 1.70)], [.13, .12, .05], (.58, .47, .34), 11); [torus('a', 'plain', (0, z, h), .135, .028, (.28, .23, .14), 2, 14, 6) for h in (.90, .955, 1.01)]; torus('a', 'plain', (0, z, 1.42), .125, .018, (.05, .10, .03), 2, 14, 5)
many('gw_post', gatepost, (False, True))

# ---------------------------------------------------------------- cabins: logs with moss in the cracks, shingles split by hand, a door with a leaf on it
def logs(layer, a, b, h0, h1, holes=(), r=.13, col=LOG, over=.28):
    """round logs laid from a to b (x, z), one on the other; holes: [from, to, h0, h1] in metres along the wall"""
    d = math.dist(a, b); ux, uz = (b[0] - a[0]) / d, (b[1] - a[1]) / d; n = max(1, round((h1 - h0) / (2 * r * .93))); st = (h1 - h0) / n
    for i in range(n):
        h = h0 + st * (i + .5); cuts = [(-over, d + over)]
        for p, q, y0, y1 in holes:
            if y0 < h < y1: cuts = [s_ for lo, hi in cuts for s_ in ((lo, min(hi, p)), (max(lo, q), hi)) if s_[1] - s_[0] > .05]
        for lo, hi in cuts:
            m = max(2, int((hi - lo) / .8) + 1); w = R.uniform(-.012, .012); pipe(layer, 'wood', [(a[0] + ux * (lo + (hi - lo) * k / (m - 1)) + uz * (w + R.uniform(-.008, .008)), a[1] + uz * (lo + (hi - lo) * k / (m - 1)) - ux * (w + R.uniform(-.008, .008)), h + R.uniform(-.008, .008)) for k in range(m)], r * R.uniform(.96, 1.05), col, 11, k=.16)
            if i: pipe(layer, 'plain', [(a[0] + ux * max(lo, 0), a[1] + uz * max(lo, 0), h - st / 2), (a[0] + ux * min(hi, d), a[1] + uz * min(hi, d), h - st / 2)], r * .62, MOSS if R.random() < .6 else (.10, .10, .06), 6, cap=False)
def shingles(layer, p0, along, up, ln, wd, col, moss, seed, sag=0., expo=.21, skip=None):
    """a slope of split shingles: p0 = its lower corner, along and up = unit vectors, ln along, wd up the slope. moss 0 .. 1"""
    rs = random.Random(seed); A, U, P = Vector(along), Vector(up), Vector(p0); No = A.cross(U).normalized(); No = -No if No.z < 0 else No; rows = int(wd / expo); nz = np.random.RandomState(seed); gx, gy = np.meshgrid(np.arange(64) * .5, np.arange(64) * .5); M = fbm(gx, gy, seed + 3, None, 3)
    for i in range(rows + 1):
        y = i * expo; x = -.06 - rs.random() * .12
        while x < ln + .04:
            w = rs.uniform(.11, .22); t = (x + w / 2) / ln; dip = -sag * math.sin(min(1, max(0, t)) * math.pi) * (y / wd)
            if skip and skip(x + w / 2, y): x += w; continue
            m = M[int(y * 3.5) % 64, int((x + w / 2) * 2.6) % 64]; green = moss > 0 and m > .70 - .34 * moss; c = tone(col, .30) if not green else tuple(a * (1 - .8) + b * .8 for a, b in zip(col, rs.choice((MOSS, MOSS2, (.075, .120, .028))))); hh = .035 + rs.uniform(0, .018) + (.02 if green else 0); q = P + A * (x + w / 2) + U * y + Vector((0, 0, dip)); e = min(.50, wd - y + .10)
            beam(layer, 'plain' if green else 'wood', tuple(q + No * hh), tuple(q + U * e + No * .012), w * .96, .028, c, up=tuple(No), k=.05); x += w
def pelt(layer, p0, along, up, ln, wd, k, thick, seed, sag=0., skip=None):
    """moss on a slope: it grows out between the shingles where the noise wants it. k = how much of the slope (0 .. 1), thick = metres"""
    A, U, P = np.array(along, float), np.array(up, float), np.array(p0, float); No = np.cross(A, U); No /= np.linalg.norm(No); No = -No if No[2] < 0 else No; st = .028; x, y = np.meshgrid(np.arange(-.05, ln + .05, st), np.arange(-.03, wd, st)); n_ = fbm(x * .62 + 30, y * .8 + 30, seed, None, 5) + .10 * (1 - y / wd) - .05; m = sstep(n_, .66 - .36 * k, .78 - .34 * k); f = fbm(x * 9 + 9, y * 9 + 9, seed + 1, None, 3)
    d = -.10 + m * (.135 + thick * (.35 + .65 * fbm(x * 1.6 + 5, y * 1.6 + 5, seed + 2, None, 3)) + .07 * f)
    if skip: d = np.where(np.vectorize(skip)(x, y), np.nan, d)
    dip = -sag * np.sin(np.clip(x / ln, 0, 1) * math.pi) * y / wd; Q = P + A * x[..., None] + U * y[..., None] + No * d[..., None]; c, _ = mossy(np.full(x.shape + (3,), .03), np.ones_like(x), x * 4, y * 4, seed, 4096); sheet(layer, Q[..., 0], Q[..., 1], Q[..., 2] + dip, c * (.55 + .6 * np.clip(d / .2, 0, 1))[..., None])
def tuft(layer, x, z, h, n, ln, seed, cols=(MOSS, MOSS2, (.10, .15, .04))):
    rs = random.Random(seed)
    for _ in range(n): a = rs.uniform(0, 6.28); b, l = rs.uniform(.15, .6), ln * rs.uniform(.5, 1); q = (x + rs.uniform(-.12, .12), z + rs.uniform(-.12, .12)); pipe(layer, 'plain', [(q[0], q[1], h), (q[0] + math.cos(a) * l * b * .4, q[1] + math.sin(a) * l * b * .4, h + l * .6), (q[0] + math.cos(a) * l * b, q[1] + math.sin(a) * l * b, h + l * (1 - b * .5))], [.018, .013, .003], rs.choice(cols), 4, k=.2)
def cushion(layer, x, z, h, w, k, seed):
    """a cushion of moss"""
    rs = np.random.RandomState(seed); n, m = 20, 10; a = np.linspace(0, 2 * math.pi, n + 1)[None, :]; t = np.linspace(0, 1, m)[:, None]; a, t = np.broadcast_arrays(a, t); r = w * t * (1 + .18 * np.sin(3 * a + seed) + .10 * np.sin(5 * a)); hh = k * (1 - t ** 2.2); u, v = x + r * np.cos(a), z + r * np.sin(a); f = fbm(u * 9 + 40, v * 9 + 40, seed % 97, None, 3); sheet(layer, u, v, h + hh + .05 * f * (1 - t ** 4), blend(f ** 1.2, np.array((.022, .040, .006)), (.125, .180, .034)))
def gable(h0, W, D, pitch, eave, col, moss, seed, sag=.10, over=.5, hip=0., thick=.05):
    """the roof over W x D, the ridge along x: two slopes, the ends boarded up, or cut back at the top (hip, metres). Returns the height of the ridge"""
    hd = D / 2 + eave; t_ = math.tan(pitch); ht = t_ * hd; top = h0 - t_ * eave + ht; L_ = W + 2 * over; c, s_ = math.cos(pitch), math.sin(pitch); sl = hd / c; lo = h0 - t_ * eave; cut = (lambda x, y: min(x, L_ - x) < (y * s_ - ht + hip) * .9) if hip else None
    for sd in (-1, 1):
        face('dach', 'plain', [(-L_ / 2 + .1, sd * hd, lo - .05), (L_ / 2 - .1, sd * hd, lo - .05), (L_ / 2 - .1 - hip * .9, 0, top - .10 - sag), (-L_ / 2 + .1 + hip * .9, 0, top - .10 - sag)], (.05, .04, .03)); q = dict(p0=(-L_ / 2, sd * hd, lo), along=(1, 0, 0), up=(0, -sd * c, s_), ln=L_, wd=sl, sag=sag, skip=cut)
        shingles('dach', col=col, moss=0, seed=seed + sd, **q); pelt('dach', k=moss, thick=thick, seed=seed + sd + 5, **q)
    for e in (-1, 1):
        x = e * (W / 2 - .42); n = int(D / .26)
        for i in range(n): z = -D / 2 + D * (i + .5) / n; t = min(top - .12 - abs(z) * t_, top - hip * .9); (t > h0 + .05) and beam('dach', 'wood', (x, z, h0 - .05), (x, z, t), D / n * .96, .05, (.44, .34, .24), up=(1, 0, 0), k=.2)
        for sd in (-1, 1): beam('dach', 'wood', (e * (L_ / 2 - .05), sd * (hd + .02), lo - .02), (e * (L_ / 2 - .05), sd * hip / t_, top - .02 - hip), .20, .07, (.56, .46, .34), up=(0, sd * s_, c))
        if hip: w0 = hip / t_ + .1; g_ = math.hypot(.9, 1); wd = hip * g_; q = dict(p0=(e * L_ / 2, -w0, top - hip - .02), along=(0, 1, 0), up=(-e * .9 / g_, 0, 1 / g_), ln=2 * w0, wd=wd, skip=lambda x, y: abs(x - w0) > w0 * (1 - y / wd) + .04); shingles('dach', col=col, moss=0, seed=seed + 9 + e, **q); pelt('dach', k=moss, thick=thick, seed=seed + 15 + e, **q)
    for i in range(int(L_ - 1.8 * hip)): x = -L_ / 2 + hip * .9 + i + .5; d_ = -sag * math.sin((x + L_ / 2) / L_ * math.pi); [beam('dach', 'wood', (x - .52, sd * .09, top + .03 + d_), (x + .52, sd * .09, top + .03 + d_), .24, .05, col, up=(0, sd * .7, .7), k=.2) for sd in (-1, 1)]
    return top
def cabin(name, W, D, hw, door, turn, windows, trim, roof, extra=None, side_win=True, logcol=LOG):
    """like house() in art_wrackhafen.py, of logs. W along the front, D deep, hw = height of the walls, door = x of its middle"""
    global TURN; new(); TURN = turn; X, Z = W / 2 - .5, D / 2 - .5; LOW = .95; R.seed(zlib.crc32(name.encode()))
    for i in range(round(D / .28)):
        z = -D / 2 + .28 * (i + .5) + .05; x = -W / 2 + .15
        while x < W / 2 - .15 and z < D / 2 - .1: e = min(W / 2 - .15, x + R.uniform(2.0, 4.2)); beam('haus', 'wood', (x, z, .05), (e - .01, z, .05), .27, .10, (.80, .68, .52), k=.14); x = e
    box('haus', 'wood', -W / 2 + .1, -D / 2 + .1, -.02, W / 2 - .1, D / 2 - .1, .01, (.25, .22, .2))
    A, B, C, E = (-X, -Z), (X, -Z), (X, Z), (-X, Z); front = [(door - .55 + X, door + .55 + X, 0, 1.98)] + [(a + X - w / 2, a + X + w / 2, 1.0, 1.0 + h) for a, w, h in windows]; sw = [(D / 2 - 1.2, D / 2 - .1, 1.0, 1.75)] if side_win else []
    logs('haus', E, A, .02, hw, col=logcol); logs('haus', A, B, .02, hw, col=logcol)
    for p, q, hs, out in ((E, C, front, (0, 1)), (C, B, sw, (1, 0))): logs('haus', p, q, .02, LOW, [h for h in hs if h[2] < .5], col=logcol); logs('vorn', p, q, LOW, hw, hs, col=logcol)
    for a, w, h in windows: frame('vorn', E, C, a + X - w / 2, a + X + w / 2, 1.0, 1.0 + h, trim, (0, 1))
    if sw: frame('vorn', C, B, D / 2 - 1.2, D / 2 - .1, 1.0, 1.75, trim, (1, 0))
    for s_ in (-.62, .62): beam('haus', 'wood', (door + s_, Z, 0), (door + s_, Z, LOW), .14, .28, (.62, .52, .40)); beam('vorn', 'wood', (door + s_, Z, LOW), (door + s_, Z, 2.06), .14, .28, (.62, .52, .40))
    beam('vorn', 'wood', (door - .78, Z, 2.08), (door + .78, Z, 2.08), .16, .30, (.62, .52, .40)); beam('haus', 'wood', (door - .6, Z + .38, .05), (door + .6, Z + .38, .05), .55, .12, (.62, .54, .42), up=(0, 0, 1)); box('vorn', 'plain', door - .54, Z - .10, .1, door + .54, Z - .07, 2.0, (.010, .010, .011))
    a = math.radians(112); p0 = Vector((door + .54, Z + .16, 0)); dv = Vector((-math.cos(a), math.sin(a), 0)) * 1.0
    for i in range(5): q = p0 + dv * ((i + .5) / 5); beam('vorn', 'paint', (q.x, q.y, .14), (q.x, q.y, 1.96), .195, .05, trim, up=(-dv.y, dv.x, 0))
    lantern_leaf('vorn', door - .95, Z + .22, 1.72)
    top = roof()
    if extra: extra(X, Z, top)
    n = '%s_%s' % (name, 'e' if turn else 's'); q = [[-40, Z - .2, 40, 40, .42, 40], [X - .2, -40, 40, Z - .2, .42, 40]] if not turn else [[Z - .2, -40, 40, 40, .42, 40], [-40, X - .2, Z - .2, 40, .42, 40]]
    save(n, [dict(out=n + '_shell', show=['haus', 'vorn', 'dach'], rest='gone', samples=18), dict(out=n + '_offen', show=['haus'], rest='gone', samples=18), dict(out=n + '_front', show=['haus'], rest='gone', samples=8, clips=q)])
    TURN = False      # its ground plan: tools/data/kit_plans.json
def stovepipe(x, z, h0, h1): pipe('dach', 'steel', [(x, z, h0), (x + .03, z, h1)], .10, (.10, .09, .08), 10); pipe('dach', 'steel', [(x + .03, z, h1 + .10), (x + .03, z, h1 + .26)], [.19, .02], OXIDE, 10)
def stuff_a(X, Z, top):
    for i in range(7):                                   # firewood under the eaves
        for j in range(5): pipe('vorn', 'wood', [(X + .32, -1.5 + i * .2, .12 + j * .19), (X + .32 + .48, -1.5 + i * .2, .12 + j * .19)], .092, (.60, .46, .30), 8)
    stovepipe(-X * .45, -.5, top - .9, top + .6); pipe('vorn', 'wood', [(-X + .5, Z + .55, .42), (-X + 2.1, Z + .55, .42)], .09, (.6, .5, .36), 8); [pipe('vorn', 'wood', [(-X + e, Z + .55, 0), (-X + e, Z + .55, .40)], .07, (.5, .4, .3), 8) for e in (.7, 1.9)]
def stuff_b(X, Z, top):
    for i in range(6): h = 1.95 - .03 * (i % 2); x = -X + .4 + i * .32; pipe('vorn', 'plain', [(x, Z + .30, h), (x, Z + .32, h - .22), (x, Z + .30, h - .50)], [.02, .085, .02], R.choice(((.20, .26, .09), (.30, .16, .05), (.24, .09, .05), (.12, .17, .05))), 7)      # herbs, hung up to dry
    barrel('vorn', X + .35, .6, (.30, .22, .13), r=.30, h=.8, mat='wood'); stovepipe(X * .4, -.6, top - .9, top + .5)
CAB = (('gw_cab_a', 10, 8, 2.45, -.5, ((-3.2, 1.1, .75), (2.6, 1.2, .75)), (.055, .115, .060), SHINGLE, .55, math.radians(43), stuff_a), ('gw_cab_b', 9, 7, 2.40, .5, ((-2.3, 1.2, .75), (2.9, .9, .7)), (.26, .145, .040), (.20, .155, .115), .30, math.radians(47), stuff_b), ('gw_cab_c', 13, 8, 2.5, 1.5, ((-4.6, 1.2, .8), (-1.8, 1.2, .8), (4.5, 1.1, .8)), (.045, .090, .100), (.150, .135, .115), .75, math.radians(40), stuff_a))
for n, W, D, hw, dr, win, tr, sc, mo, pi_, st in CAB:
    for turn in (False, True):
        if want(n + ('_e' if turn else '_s')): cabin(n, W, D, hw, dr, turn, win, tr, lambda W=W, D=D, hw=hw, pi_=pi_, sc=sc, mo=mo, n=n: gable(hw, W - .4, D - .4, pi_, .32, sc, mo, zlib.crc32(n.encode()) % 1000), st)
def swallowed():
    """the roof of a farmhouse two hundred years old. The forest has sown it, and nobody has weeded"""
    pi_ = math.radians(40); top = gable(2.6, 15.6, 9.6, pi_, .9, (.115, .095, .075), .93, 71, .28, 1.0, hip=2.0, thick=.22); rs = random.Random(5); t = math.tan(pi_); H = lambda x, z: top - abs(z) * t - .28 * math.sin((x + 8.8) / 17.6 * math.pi) * (1 - abs(z) / 5.7)
    for _ in range(120): x, z = rs.uniform(-7.9, 7.9), rs.uniform(.4, 5.4); abs(x) < 8.3 - max(0, H(x, z) - top + 2.0) and tuft('dach', x, z, H(x, z) + .08, 10, rs.uniform(.25, .65), rs.randrange(999))
    for x, z, k in ((-5.2, 2.6, 1.3), (-4.7, 2.9, .8), (3.6, 1.7, 1.7), (4.1, 2.2, 1.0), (.4, 3.9, .7)):      # spruce seedlings: somebody would have had to pull them out
        h = H(x, z); pipe('dach', 'plain', [(x, z, h), (x, z, h + k)], [.035, .008], (.10, .08, .05), 6)
        for i in range(int(k * 12)): y = h + .12 * k + (k * .92) * i / (k * 12); q = (.42 * k) * (1 - i / (k * 12)) + .05; [pipe('dach', 'plain', [(x, z, y + .05), (x + math.cos(a + i) * q, z + math.sin(a + i) * q, y - q * .30)], [.030, .012], tone((.022, .052, .020), .3), 5, k=.25) for a in [j * 6.28 / 9 for j in range(9)]]
    return top
def farm_gear(X, Z, top):
    stovepipe(-3.2, -.4, top - .6, top + .5)
    for k, x in enumerate((-6.2, -5.4)): barrel('vorn', x, Z + .6, (.28, .2, .12), r=.32, h=.85, mat='wood')
    pipe('vorn', 'wood', [(4.6, Z + .7, .42), (6.6, Z + .7, .42)], .10, (.6, .5, .36), 8); [pipe('vorn', 'wood', [(e, Z + .7, 0), (e, Z + .7, .40)], .07, (.5, .4, .3), 8) for e in (4.9, 6.3)]
for turn in (False, True):
    if want('gw_farm_' + 'se'[turn]): cabin('gw_farm', 16, 10, 2.45, -1.5, turn, ((-5.4, 1.3, .8), (-3.4, 1.1, .8), (1.4, 1.1, .8), (4.2, 1.3, .8)), (.24, .060, .035), swallowed, farm_gear, logcol=(.16, .115, .075))

# ---------------------------------------------------------------- the hedge that moves, and what stands about
def briar(w, d, h, n, seed, door=False):
    """a thicket w x d tiles, h high: old canes as thick as a wrist, arching over one another, thorns, a few leaves, the red of the hips"""
    def f():
        rs = random.Random(seed); g = np.random.RandomState(seed)
        for k in range(n):
            x, z = rs.uniform(.1, w - .1), rs.uniform(.1, d - .1); a = rs.uniform(0, 6.28); ln = rs.uniform(.45, 1) * min(2.6, max(w, d)); hh = h * rs.uniform(.45, 1.05); r = rs.uniform(.018, .062); pts = []
            for i in range(10):
                t = i / 9; q = (x + math.cos(a + t * .9) * ln * t * .75, z + math.sin(a + t * .9) * ln * t * .75); q = (min(w + .12, max(-.12, q[0])), min(d + .12, max(-.12, q[1]))); pts.append((*q, max(.0, hh * math.sin(min(1, t * 1.02) * math.pi * .93) ** .8 * (1 - .25 * t)) + .04 * math.sin(i * 2 + k)))
            c = rs.choice(((.060, .040, .030), (.085, .050, .035), (.040, .045, .022), (.100, .080, .055))); pipe('a', 'plain', pts, [r * (1 - .75 * i / 9) for i in range(10)], c, 6, k=.2)
            for p, q in zip(pts, pts[1:]):
                P, Q = Vector(p), Vector(q); D_ = (Q - P)
                for _ in range(2): o = P + D_ * rs.random(); b = Vector((rs.uniform(-1, 1), rs.uniform(-1, 1), rs.uniform(-.4, 1))).normalized() * rs.uniform(.05, .10); face('a', 'plain', [tuple(o + D_.normalized() * .018), tuple(o - D_.normalized() * .018), tuple(o + b)], (.16, .12, .08))
                for _ in range(rs.randint(3, 7)):       # leaves, in threes
                    o = P + D_ * rs.random() + Vector((rs.uniform(-.12, .12), rs.uniform(-.12, .12), rs.uniform(-.04, .12))); u = Vector((rs.uniform(-1, 1), rs.uniform(-1, 1), rs.uniform(-.3, .5))).normalized(); v = u.cross(Vector((rs.uniform(-.4, .4), rs.uniform(-.4, .4), 1))).normalized(); l = rs.uniform(.06, .12); c2 = tone(rs.choice((LEAF, (.030, .065, .022), (.075, .110, .030), (.115, .060, .022))), .25); face('a', 'plain', [tuple(o - v * l * .1), tuple(o + u * l * .5 - v * l * .38), tuple(o + u * l), tuple(o + u * l * .5 + v * l * .38)], c2)
                if rs.random() < .16: o = P + D_ * .5 + Vector((0, 0, .03)); pipe('a', 'plain', [tuple(o), tuple(o + Vector((0, 0, .035))), tuple(o + Vector((0, 0, .07)))], [.012, .030, .012], (.30, .022, .012), 6)
    return f
many('gw_briar_a', briar(4, 2, 2.3, 150, 1), (False, True)); many('gw_briar_b', briar(4, 2, 2.1, 140, 2), (False, True)); many('gw_briar_c', briar(2, 2, 2.0, 70, 3)); many('gw_briar_d', briar(3, 3, 2.5, 140, 4))
def glowcaps(n, seed, spread):
    def f():
        rs = random.Random(seed)
        for _ in range(n):
            a, q = rs.uniform(0, 6.28), spread * rs.random() ** .7; x, z = q * math.cos(a), q * math.sin(a); h = rs.uniform(.06, .26); r = h * rs.uniform(.30, .48); lx, lz = rs.uniform(-.03, .03), rs.uniform(-.03, .03); pipe('a', 'plain', [(x, z, 0), (x + lx, z + lz, h)], [.014, .010], (.30, .34, .26), 6); pipe('a', 'foxfire', [(x + lx, z + lz, h - r * .15), (x + lx, z + lz, h), (x + lx, z + lz, h + r * .35), (x + lx, z + lz, h + r * .5)], [r, r * .96, r * .55, .005], None, 12, cap=False)
    return f
many('gw_caps_a', glowcaps(13, 4, .42)); many('gw_caps_b', glowcaps(7, 9, .25))
def lamp_post():
    """a young larch with its bark on, bent over by hand while it was green; a glass hangs from its tip"""
    pts = [(0, 0, -.05), (.0, .01, 1.0), (.02, .02, 2.0), (.10, .06, 2.65), (.28, .18, 2.98), (.50, .32, 2.95), (.60, .38, 2.80)]; pipe('a', 'wood', pts, [.085, .075, .062, .05, .04, .03, .02], (.50, .40, .28), 10); [torus('a', 'plain', (0, .01, h), .085, .022, (.28, .23, .14), 2, 12, 5) for h in (1.28, 1.33, 1.38)]; lantern_leaf('a', .60, .38, 2.34); cushion('a', 0, 0, -.02, .34, .16, 5)
many('gw_lamp', lamp_post)
def oath():
    """the stone they swear on. Sixty-one notches, and a leaf"""
    th = np.linspace(0, 2 * math.pi, 181)[None, :]; h = np.linspace(-.1, 2.55, 110)[:, None]; th, h = np.broadcast_arrays(th, h); q = np.abs(np.cos(th)) ** 3 / .82 ** 3 + np.abs(np.sin(th)) ** 3 / .36 ** 3; r = q ** (-1 / 3) * (1 - .10 * h / 2.5) * np.sqrt(np.clip(1 - (np.maximum(h - 1.6, 0) / .95) ** 2.4, 0, 1)); n_ = fbm(th / 6.283 * 16, h * 2.4, 5, 16, 5); r = r * (1 + .10 * (n_ - .5)) ; u = r * np.cos(th)
    front = (np.sin(th) > .3) & (h > .5) & (h < 2.2); c = np.broadcast_to(np.array((.20, .205, .185)), th.shape + (3,)) * (.55 + .8 * n_)[..., None]; k = np.zeros_like(r)
    for i in range(61): a, b = i % 16, i // 16; x = -.60 + a * .080; y = 1.02 - b * .16; (i < 61) and np.maximum(k, ((np.abs(u - x) < .013) & (h > y - .055) & (h < y + .055) & front) * 1., out=k)
    for x0, y0, x1, y1 in ((0, 1.2, 0, 2.05), (0, 1.45, .28, 1.72), (0, 1.45, -.28, 1.72), (0, 1.65, .24, 1.92), (0, 1.65, -.24, 1.92), (.28, 1.72, 0, 2.05), (-.28, 1.72, 0, 2.05), (.28, 1.72, 0, 1.25), (-.28, 1.72, 0, 1.25)): dx, dy = x1 - x0, y1 - y0; t = np.clip(((u - x0) * dx + (h - y0) * dy) / (dx * dx + dy * dy), 0, 1); np.maximum(k, (np.hypot(u - x0 - t * dx, h - y0 - t * dy) < .022) * front * 1., out=k)
    r = r - .03 * k; c = c * (1 - .8 * k[..., None]); m = sstep(fbm(th / 6.283 * 9, h * 1.5, 8, 9, 4) + .25 * np.exp(-h / .5) - .15 * (np.sin(th) > .2), .56, .70); c, fz = mossy(c, m, th / 6.283 * 20, h * 3, 9, 20); r = r + m * .05 * (.4 + fz); sheet('a', r * np.cos(th), r * np.sin(th), h, c, True)
    for a, q, w in ((.3, 1.1, .32), (1.2, .9, .40), (2.2, 1.2, .35), (3.4, 1.0, .4), (5.0, .9, .3)): cushion('a', q * math.cos(a), q * math.sin(a) * .7, -.03, w, .14, int(a * 10))
many('gw_oath', oath)
def hive():
    """bees in a hollow log, a slab of bark for a roof, held down with a stone"""
    pipe('a', 'wood', [(0, 0, .28), (0, 0, 1.28)], .29, (.50, .38, .25), 18); [torus('a', 'plain', (0, 0, h), .295, .018, (.20, .16, .09), 2, 22, 5) for h in (.45, 1.1)]; box('a', 'plain', -.07, .27, .50, .07, .31, .55, (.01, .01, .01))
    for x, z in ((-.2, -.2), (.2, -.2), (0, .24)): pipe('a', 'wood', [(x * 1.3, z * 1.3, 0), (x, z, .32)], .045, (.5, .4, .3), 7)
    for i in range(5): beam('a', 'plain', (-.42, -.34 + i * .17, 1.34 + .03 * (2 - abs(i - 2))), (.42, -.34 + i * .17, 1.30 + .03 * (2 - abs(i - 2))), .18, .03, (.075, .058, .045), k=.25)
    cushion('a', .05, .0, 1.36, .15, .13, 3); cushion('a', -.2, .1, 1.35, .22, .07, 4)
many('gw_hive', hive)
def bed(seed, tall):
    """a bed of seed plants, 3 x 1.4 m, edged with split logs; a tag on a stick for every row"""
    def f():
        rs = random.Random(seed); [pipe('a', 'wood', [(-1.5, z, .09), (1.5, z, .09)], .11, (.55, .44, .32), 9) for z in (-.68, .68)]; [pipe('a', 'wood', [(x, -.68, .09), (x, .68, .09)], .10, (.55, .44, .32), 9) for x in (-1.5, 1.5)]; box('a', 'plain', -1.45, -.62, 0, 1.45, .62, .13, (.040, .028, .018))
        for r_ in range(4):
            z = -.45 + r_ * .30; cs = rs.choice((((.09, .17, .04), (.13, .20, .05)), ((.20, .19, .06), (.26, .22, .08)), ((.05, .12, .05), (.07, .15, .06))))
            for i in range(16):
                x = -1.3 + i * .172 + rs.uniform(-.03, .03)
                if rs.random() < .08: continue
                if tall: tuft('a', x, z, .12, 6, rs.uniform(.45, .85), rs.randrange(9999), cs); (rs.random() < .7) and pipe('a', 'plain', [(x, z, .5), (x + .02, z, .82), (x + .05, z + .02, .98)], [.008, .010, .030], (.34, .27, .11), 5)
                else: [pipe('a', 'plain', [(x, z, .13), (x + .09 * math.cos(a), z + .09 * math.sin(a), .22), (x + .17 * math.cos(a), z + .17 * math.sin(a), .17)], [.010, .035, .006], rs.choice(cs), 5, k=.25) for a in [rs.uniform(0, 6.28) for _ in range(6)]]
            pipe('a', 'wood', [(-1.38, z, .1), (-1.38, z, .42)], .012, (.7, .6, .45), 5); box('a', 'plain', -1.45, z - .01, .34, -1.31, z + .01, .46, CREAM)
    return f
many('gw_bed_a', bed(2, True), (False, True)); many('gw_bed_b', bed(5, False), (False, True))
def kiln():
    """a charcoal clamp: wood stacked on end, sods over it, earth over the sods, and a hole at the top that has to be watched"""
    th = np.linspace(0, 2 * math.pi, 241)[None, :]; t = np.linspace(0, 1, 90)[:, None]; th, t = np.broadcast_arrays(th, t); n_ = fbm(th / 6.283 * 24, t * 9, 3, 24, 5); r = 2.35 * np.cos(t * math.pi / 2) ** .75 * (1 + .05 * (n_ - .5)) + .25 * (1 - t) ** 6; h = 1.95 * np.sin(t * math.pi / 2) ** .9 + .16 * (n_ - .5); c = blend(n_, (.020, .016, .013), (.110, .085, .060)); m = sstep(fbm(th / 6.283 * 12, t * 5, 7, 12, 4), .60, .70) * (t < .8); c, f = mossy(c, m * .7, th / 6.283 * 60, t * 14, 4, 60); sheet('a', r * np.cos(th), r * np.sin(th), h, c, True)
    pipe('a', 'plain', [(0, 0, 1.75), (0, 0, 2.05)], [.34, .24], (.030, .024, .020), 14); torus('a', 'plain', (0, 0, 2.04), .23, .05, (.06, .045, .035), 2, 16, 6)
    for i in range(14): a = i * 6.283 / 14; x, z = 2.45 * math.cos(a), 2.45 * math.sin(a); pipe('a', 'wood', [(x, z, .02), (x * .80, z * .80, .95)], .05, (.35, .28, .2), 6)
    for a in (.4, 1.3, 2.6): x, z = 2.25 * math.cos(a), 2.25 * math.sin(a); pipe('a', 'plain', [(x, z, .30), (x * .93, z * .93, .32)], .075, (.005, .005, .005), 8)
    beam('a', 'wood', (2.9, .6, .03), (2.0, -.1, 2.15), .09, .05, (.6, .5, .36)); beam('a', 'wood', (2.9, .95, .03), (2.0, .25, 2.15), .09, .05, (.6, .5, .36)); [beam('a', 'wood', (2.9 - .9 * k / 7, .6 - .7 * k / 7, 2.15 * k / 7), (2.9 - .9 * k / 7, .95 - .7 * k / 7, 2.15 * k / 7), .05, .04, (.6, .5, .36)) for k in range(1, 7)]
many('gw_kiln', kiln)
def lift():
    """a basket on a rope, big enough for two sacks or one person who is not afraid"""
    n = 20
    for k in range(9): r = .52 + .09 * math.sin(k / 8 * 1.6); pipe('a', 'plain', [((r + .025 * (-1) ** (i + k)) * math.cos(6.283 * i / n), (r + .025 * (-1) ** (i + k)) * math.sin(6.283 * i / n), .10 + k * .085) for i in range(n + 1)], .030, R.choice(((.22, .16, .09), (.28, .20, .11), (.18, .13, .08))), 5, k=.2)
    for i in range(n): a = 6.283 * i / n; pipe('a', 'plain', [(.50 * math.cos(a), .50 * math.sin(a), .04), (.62 * math.cos(a), .62 * math.sin(a), .88)], .018, (.20, .15, .09), 5)
    box('a', 'wood', -.4, -.4, .05, .4, .4, .10, (.6, .5, .36))
    for a in (.8, 2.9, 5.0): pipe('a', 'plain', [(.6 * math.cos(a), .6 * math.sin(a), .85), (0, 0, 2.4)], .016, (.30, .25, .15), 6)
    pipe('a', 'plain', [(0, 0, 2.35), (0, 0, 9.0)], .026, (.30, .25, .15), 7); torus('a', 'steel', (0, 0, 2.42), .07, .018, GREY, 1, 12, 5)
many('gw_lift', lift)
def winch():
    """the tensioner: a drum with the cable of the Great Fir on it, a ratchet as tall as a man, a dial from before the war"""
    for z in (-.62, .62): beam('a', 'steel', (-.95, z, .09), (.95, z, .09), .16, .18, GREY, up=(0, 0, 1)); [beam('a', 'steel', (e * .8, z, .1), (0, z, 1.35), .14, .12, (.10, .16, .11), up=(0, 1, 0)) for e in (-1, 1)]
    pipe('a', 'steel', [(0, -.60, 1.1), (0, .60, 1.1)], .30, (.11, .10, .09), 20); [torus('a', 'steel', (0, -.46 + .085 * i, 1.1), .32, .038, (.075, .07, .065), 1, 24, 6) for i in range(12)]; [pipe('a', 'steel', [(0, z - .03, 1.1), (0, z + .03, 1.1)], .56, OCHRE, 24) for z in (-.55, .55)]
    for i in range(24): a = 6.283 * i / 24; x, h = .58 * math.cos(a), 1.1 + .58 * math.sin(a); box('a', 'steel', x - .035, .50, h - .035, x + .035, .60, h + .035, OCHRE)
    pipe('a', 'steel', [(.1, .74, 1.1), (.75, .78, 2.25)], .035, (.24, .05, .03), 8); pipe('a', 'steel', [(0, 0, 1.4), (-.5, 0, 9)], .034, TAR, 7)
    box('a', 'steel', .85, -.45, 0, 1.35, .15, 1.15, (.16, .20, .15)); pipe('a', 'plain', [(1.10, .15, .82), (1.10, .20, .82)], .17, CREAM, 20); pipe('a', 'steel', [(1.10, .19, .82), (1.10, .215, .82)], [.19, .17], TAR, 20, cap=False); beam('a', 'plain', (1.10, .215, .82), (1.21, .215, .92), .025, .01, (.35, .03, .02), up=(0, 1, 0)); box('a', 'plain', .93, .15, .35, 1.27, .165, .50, (.30, .175, .045))
many('gw_winch', winch)
def table():
    """a fir split lengthwise, and everybody sits at it"""
    beam('a', 'wood', (-3.9, -.26, .76), (3.9, -.26, .76), .52, .12, (.80, .64, .44), k=.06); beam('a', 'wood', (-3.9, .26, .76), (3.9, .26, .76), .52, .12, (.76, .60, .42), k=.06); [pipe('a', 'wood', [(x, 0, 0), (x, 0, .70)], .22, (.5, .4, .28), 12) for x in (-3, 0, 3)]
    for z in (-.95, .95): beam('a', 'wood', (-3.8, z, .42), (3.8, z, .42), .34, .10, (.70, .56, .40), k=.06); [pipe('a', 'wood', [(x, z, 0), (x, z, .38)], .12, (.5, .4, .28), 10) for x in (-3.1, 0, 3.1)]
    for i in range(9): x = -3.4 + i * .85; z = R.choice((-.28, .28)); pipe('a', 'plain', [(x, z, .82), (x, z, .87)], [.10, .15], R.choice(((.30, .22, .13), (.22, .15, .09), CREAM)), 14); (i % 3 == 0) and pipe('a', 'plain', [(x + .3, 0, .82), (x + .3, 0, 1.02)], .07, (.16, .11, .07), 10)
    for x in (-2.1, 1.9): lantern_leaf('a', x, 0, .84)
many('gw_table', table, (False, True))
def jars():
    """a shelf of seed: sixty-one jars, a name on every one"""
    for h in (.05, .50, .95, 1.40, 1.85): beam('a', 'wood', (-1.5, 0, h), (1.5, 0, h), .42, .05, (.70, .58, .42))
    for x in (-1.5, 1.5): beam('a', 'wood', (x, 0, 0), (x, 0, 2.1), .42, .06, (.62, .50, .36), up=(0, 1, 0))
    k = 0
    for h in (.10, .55, 1.00, 1.45, 1.90):
        for i in range(13 if h < 1.9 else 9):
            x = -1.36 + i * .226; k += 1
            if k == 17: continue
            pipe('a', 'plain', [(x, .04, h), (x, .04, h + .20)], .080, R.choice(((.28, .21, .09), (.10, .07, .04), (.34, .28, .16), (.20, .13, .06), (.12, .13, .06))), 12); pipe('a', 'glass', [(x, .04, h + .20), (x, .04, h + .245)], [.080, .062], (.10, .14, .12), 12); pipe('a', 'plain', [(x, .04, h + .245), (x, .04, h + .275)], .066, (.35, .10, .05), 10); box('a', 'plain', x - .045, .115, h + .05, x + .045, .127, h + .13, CREAM)
many('gw_jars', jars, (False, True))
def gel():
    """blasting gel, in the boxes it was stolen in, under an oilcloth that is a little too small"""
    B = ((-.5, 0, 0), (.25, .05, 0), (-.15, .02, .42), (.95, -.05, 0), (-.45, -.55, 0), (.3, -.55, 0), (-.1, -.5, .42))
    for x, z, h in B:
        box('a', 'wood', x - .35, z - .24, h + .01, x + .35, z + .24, h + .40, (.85, .66, .36)); box('a', 'plain', x - .36, z + .235, h + .12, x + .36, z + .25, h + .28, (.34, .045, .025)); [beam('a', 'wood', (x + e * .33, z + .26, h + .02), (x + e * .33, z + .26, h + .40), .06, .03, (.7, .55, .32), up=(0, 1, 0)) for e in (-1, 1)]
    def lie(x, z):                                       # as high as what is under it, and sloping off beside it
        t = .03
        for a, b, h in B: d = math.hypot(max(0, abs(x - a) - .36), max(0, abs(z - b) - .25)); t = max(t, h + .425 - 1.5 * d - 1.2 * d * d)
        return t + .018 * math.sin(7.3 * x + 3.1 * z) * math.sin(4.1 * z - 2.2 * x) + (.03 if t > .03 else .012) * abs(math.sin(5.2 * x - 6.4 * z))
    n, m = 46, 26; X = [-1.02 + 2.2 * i / n for i in range(n + 1)]; q = lambda i, k: (X[i] + .03 * math.sin(k * .8), (z := -.98 + (1.17 + .07 * math.sin(i * .55) + .04 * math.sin(i * 1.7)) * k / m), lie(X[i], z))
    for i in range(n):
        for k in range(m): face('a', 'plain', [q(i, k), q(i, k + 1), q(i + 1, k + 1), q(i + 1, k)], (.105, .125, .085))
    for x in (-.62, .42): pipe('a', 'plain', [(x, z / 20, lie(x, z / 20) + .018) for z in range(-19, 5)], .014, (.42, .34, .20), 6)
many('gw_gel', gel)
def ropewalk():
    """a rope being made, twelve metres of it: three hooks turned by one wheel, the strands over the pegs of the trestles, the wooden
    top with its three grooves, and behind it the finished rope, tied to a sledge with a stone on it"""
    HEMP = (.46, .37, .22); hx = lambda t, k, r: (r * math.cos(t + k * 2.094), r * math.sin(t + k * 2.094))
    for z in (-.34, .34): beam('a', 'wood', (-5.55, z, 0), (-5.55, z, 1.72), .12, .12, (.5, .4, .28)); beam('a', 'wood', (-5.95, z, .07), (-5.0, z, .07), .15, .13, (.45, .36, .25)); pipe('a', 'plain', [(-5.95, z, .1), (-5.58, z, .95)], .045, (.15, .12, .08), 7)
    beam('a', 'wood', (-5.55, -.42, 1.06), (-5.55, .42, 1.06), .26, .07, (.55, .44, .3)); beam('a', 'wood', (-5.55, -.42, 1.66), (-5.55, .42, 1.66), .1, .1, (.5, .4, .28))
    torus('a', 'wood', (-5.72, 0, 1.06), .46, .045, (.55, .42, .26), 0, 28, 7); [beam('a', 'wood', (-5.72, -.44 * math.cos(q), 1.06 - .44 * math.sin(q)), (-5.72, .44 * math.cos(q), 1.06 + .44 * math.sin(q)), .05, .04, (.5, .4, .26)) for q in (.3, 1.35, 2.4)]
    pipe('a', 'steel', [(-5.72, .30, 1.3), (-5.98, .30, 1.3)], .022, (.14, .13, .12), 6)
    S = [(-.22, 1.06), (0, 1.13), (.22, 1.06)]
    for z, h in S: pipe('a', 'steel', [(-5.52, z, h), (-5.34, z, h), (-5.28, z, h + .04), (-5.24, z, h)], .016, (.12, .11, .11), 6)
    T = (-3.6, -1.4, .8)
    for x in T:
        for e in (-1, 1): pipe('a', 'plain', [(x - .05, e * .42, 0), (x, e * .30, .96)], .045, (.17, .13, .09), 7)
        beam('a', 'wood', (x, -.42, .97), (x, .42, .97), .09, .08, (.55, .44, .3)); [pipe('a', 'plain', [(x, z, .99), (x, z, 1.15)], .016, (.30, .23, .14), 6) for z in (-.33, -.11, .11, .33)]
    K = [-5.24] + list(T) + [2.3]
    for j, (z, h) in enumerate(S):
        P = []
        for a, b in zip(K, K[1:]):
            for i in range(8):
                t = i / 8; x = a + (b - a) * t; e = max(0, (x - .8) / 1.5); P.append((x, z * (1 - e) + .05 * (j - 1) * e, (h if a < -5 else 1.03) * (1 - t) + 1.03 * t - .09 * math.sin(math.pi * t) + .02 * (1 if j == 1 else 0) * e))
        pipe('a', 'plain', P + [(2.3, .05 * (j - 1), 1.03)], .019, HEMP, 7)
    pipe('a', 'wood', [(2.12, 0, 1.03), (2.2, 0, 1.03), (2.5, 0, 1.03)], [.06, .105, .045], (.62, .46, .28), 14); pipe('a', 'plain', [(2.3, 0, .96), (2.3, 0, .55)], .012, (.3, .24, .15), 5)
    n = 84
    for k in range(3): pipe('a', 'plain', [(2.5 + 2.6 * i / n, hx(i * .62, k, .021)[0], 1.03 - .10 * math.sin(math.pi * i / n) + hx(i * .62, k, .021)[1]) for i in range(n + 1)], .019, HEMP, 6)
    beam('a', 'wood', (5.1, 0, 0), (5.1, 0, 1.18), .11, .11, (.5, .4, .28)); [beam('a', 'wood', (4.75, z, .05), (5.85, z, .05), .1, .09, (.45, .36, .25)) for z in (-.3, .3)]; beam('a', 'wood', (5.1, -.36, .12), (5.1, .36, .12), .09, .09, (.5, .4, .28)); pipe('a', 'plain', [(5.6, 0, .14), (5.15, 0, .9)], .04, (.17, .13, .09), 7)
    for q in range(3): torus('a', 'plain', (5.1, 0, .98 + q * .042), .075, .022, HEMP, 2, 14, 6)
    box('a', 'plain', 5.32, -.2, .1, 5.7, .19, .33, (.15, .145, .13))
    for q in range(5): torus('a', 'plain', (3.5 + .01 * q, .18, .03 + .045 * q), .30 - .012 * (q % 2), .026, HEMP, 2, 26, 6)
    for z in (-.17, 0, .16): pipe('a', 'plain', [(-2.6 + i * .12, z + .05 * math.sin(i * 1.3 + z * 9), .07 + .05 * math.sin(i * .9 + z * 20) ** 2) for i in range(9)], [.03, .06, .075, .08, .08, .075, .07, .05, .02], (.50, .42, .27), 8)
many('gw_walk', ropewalk)
def sign():
    """today's way, as they write it: leaves on a cord"""
    for x in (-.62, .62): pipe('a', 'wood', [(x, 0, -.05), (x * .96, 0, 1.9)], .065, (.5, .4, .28), 8)
    pipe('a', 'wood', [(-.8, 0, 1.78), (.8, 0, 1.82)], .05, (.5, .4, .28), 8)
    for i in range(5): x = -.48 + i * .24; l = .35 + .22 * ((i * 7) % 3) / 2; pipe('a', 'plain', [(x, .02, 1.78), (x, .03, 1.78 - l)], .008, (.28, .23, .14), 4); y = 1.78 - l; [face('a', 'plain', [(x, .03, y), (x + s_ * .09, .035, y - .09), (x, .03, y - .24)], tone(R.choice((MOSS2, (.20, .16, .04), (.22, .08, .03))), .2)) for s_ in (-1, 1)]
many('gw_sign', sign)
