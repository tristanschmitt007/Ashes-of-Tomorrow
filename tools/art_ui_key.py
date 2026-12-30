"""Title key art + ending background. Cycles layers (background / foreground) + numpy atmosphere. usage: art_ui_key.py [menu|ending] [--draft]"""
import sys, bpy, bmesh, math, numpy as np
from mathutils import Vector, Matrix, noise as mn
import art_ui_bl as B
from art_ui_bl import R, box, cyl, lathe, tube, ball, ext, add, mat
from art_ui_common import *
W, H = 1600, 900; F = 1555.; HY = 520      # focal px, horizon row
DR = "--draft" in sys.argv; RS = .5 if DR else 1.
TMP = "/tmp/ui_key"; os.makedirs(TMP, exist_ok=True)
rng = np.random.default_rng(1961)

def setup(sun_dir, sun_e, sun_c, amb, amb_e, rim=None, samples=40, eye=0., hy=HY):
    B.reset(); s = bpy.context.scene; s.cycles.samples = 12 if DR else samples; s.render.resolution_x, s.render.resolution_y = W, H; s.render.resolution_percentage = int(100 * RS)
    for o in list(s.collection.objects): bpy.data.objects.remove(o)
    nt = s.world.node_tree; bg = nt.nodes["Background"]; [nt.links.remove(l) for l in list(bg.inputs[0].links)]; bg.inputs[0].default_value = (*amb, 1); bg.inputs[1].default_value = amb_e
    def sun(d, e, c, a):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = c; l.angle = a; o = bpy.data.objects.new("s", l); s.collection.objects.link(o); o.rotation_euler = Vector(d).to_track_quat("Z", "Y").to_euler(); return o
    sun(sun_dir, sun_e, sun_c, .06)
    if rim: sun(*rim)
    c = bpy.data.cameras.new("c"); c.sensor_width = 36; c.lens = 36 * F / W; c.shift_y = (hy - H / 2) / W; c.clip_end = 5000; o = bpy.data.objects.new("c", c); s.collection.objects.link(o); s.camera = o; o.location = (0, 0, eye); o.rotation_euler = (R(90), 0, 0)
def px(x, y, d): return ((x - W / 2) * d / F, (HY - y) * d / F)      # world x,z of a pixel at distance d
def coll(n):
    c = bpy.data.collections.new(n); bpy.context.scene.collection.children.link(c); return c
def grab(c, before):
    for o in [o for o in bpy.data.objects if o not in before]:
        for k in list(o.users_collection): k.objects.unlink(o)
        c.objects.link(o)
def shoot(name, show, hide):
    """returns rgb (straight, linear), alpha, depth, worldz"""
    s = bpy.context.scene
    for c in hide: c.hide_render = True
    for c in show: c.hide_render = False
    s.render.image_settings.file_format = "OPEN_EXR"; s.render.image_settings.color_depth = "32"; s.render.image_settings.color_mode = "RGBA"; vl = bpy.context.view_layer
    m = bpy.data.materials.get("posmat")
    if not m:
        m = bpy.data.materials.new("posmat"); m.use_nodes = True; N = m.node_tree.nodes; L = m.node_tree.links; N.clear(); g = N.new("ShaderNodeNewGeometry"); sp = N.new("ShaderNodeSeparateXYZ"); cb = N.new("ShaderNodeCombineXYZ"); e = N.new("ShaderNodeEmission"); o = N.new("ShaderNodeOutputMaterial")
        L.new(g.outputs["Position"], sp.inputs[0]); L.new(sp.outputs[1], cb.inputs[0]); L.new(sp.outputs[2], cb.inputs[1]); L.new(cb.outputs[0], e.inputs[0]); L.new(e.outputs[0], o.inputs[0])
    out = []
    for i, ov in enumerate((None, m)):
        vl.material_override = ov; sm = s.cycles.samples; dn = s.cycles.use_denoising
        if ov: s.cycles.samples = 12; s.cycles.use_denoising = False
        p = f"{TMP}/{name}{i}.exr"; s.render.filepath = p; bpy.ops.render.render(write_still=True); s.cycles.samples = sm; s.cycles.use_denoising = dn
        im = bpy.data.images.load(p); im.colorspace_settings.name = "Non-Color"; w, h = im.size; a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); out.append(a.reshape(h, w, 4)[::-1].astype(float)); bpy.data.images.remove(im)
    vl.material_override = None; a = np.clip(out[0][..., 3], 0, 1); k = np.maximum(a, 1e-4)[..., None]; q = out[1][..., :3] / np.maximum(out[1][..., 3:], 1e-4)
    return np.where(k > 2e-3, out[0][..., :3] / k, 0), a, q[..., 0], q[..., 1]
# --- architecture ---------------------------------------------------------------
def stone(n, col, **k): return mat(n, col, rough=.9, dirt=.55, nscale=k.pop("ns", .18), bump=0, **k)
def facade(w, h, fl=3.4, ww=1.3, wh=1.9, pitch=3.2, ruin=.5, seed=0, cell=.65, th=.45):
    """wall grid as bmesh (x 0..w, z 0..h) with window holes and collapsed top"""
    r = np.random.default_rng(seed); nx, nz = max(int(w / cell), 2), max(int(h / cell), 2); b = bmesh.new(); V = {}
    ph = r.random() * 9; cut = h * (1 - ruin * np.clip(.25 + .75 * np.array([mn.fractal(Vector((i * cell / 7 + ph, seed * 3.1, 0)), 1, 2, 4) for i in range(nx)]) + .25, 0, 1)); jag = r.random(nx) * cell * 1.6
    x0 = (w % pitch) / 2 + (pitch - ww) / 2
    for i in range(nx):
        for j in range(nz):
            x, z = (i + .5) * cell, (j + .5) * cell
            if z > cut[i] - jag[i] * (ruin > .05): continue
            u = (x - x0) % pitch; f = z % fl; k = (int((x - x0) // pitch), int(z // fl))
            if 0 <= u < ww and 1.0 < f < 1.0 + wh and x > .6 and x < w - .6: continue
            if ruin > .15 and mn.fractal(Vector((x / 5, z / 5, seed * 1.7)), 1, 2, 3) > .62 - ruin * .25: continue
            q = []
            for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                if (a, c) not in V: V[a, c] = b.verts.new((a * cell, 0, c * cell))
                q.append(V[a, c])
            b.faces.new(q)
    me = bpy.data.meshes.new("f"); b.to_mesh(me); return me
def wall(me, m, th=.5):
    o = add(me, m, smooth=False); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = th; return o
def building(x, y, z, w, d, h, rot=0, ruin=.5, seed=0, m="st1", roof=0, trim=True):
    T = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(rot), 4, "Z"); O = []; rr = ruin; roofed = ruin < .3 or roof; ruin = .04 if roofed else ruin
    for k, (ln, M_) in enumerate(((w, Matrix.Translation((-w / 2, -d / 2, 0))), (w, Matrix.Translation((-w / 2, d / 2, 0))), (d, Matrix.Translation((-w / 2, -d / 2, 0)) @ Matrix.Rotation(R(90), 4, "Z")), (d, Matrix.Translation((w / 2, -d / 2, 0)) @ Matrix.Rotation(R(90), 4, "Z")))):
        o = wall(facade(ln, h, ruin=ruin, seed=seed * 7 + k), STM[m]); o.matrix_world = T @ M_
    r = np.random.default_rng(seed + 99); nf = int(h / 3.4)
    for f in range(1, nf):
        if r.random() < .75 - ruin * .5: o = box(r.normal(0, .5), r.normal(0, .5), f * 3.4, w * (1 if r.random() > ruin else .6), d * .98, .3, STM["dk"], 0); o.matrix_world = T @ o.matrix_basis
    ruin = rr
    if roofed:
        rh = roof or d * .42; n = int(w / .7)
        for s in (1, -1):
            b = bmesh.new(); V = {}; g = 8
            for i in range(n):
                for j in range(g):
                    if mn.fractal(Vector((i * .2, j * .28, seed + s * 5.)), 1, 2, 3) > .42 - ruin * .6: continue
                    q = []
                    for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                        if (a, c) not in V: V[a, c] = b.verts.new((-w / 2 - .4 + a * (w + .8) / n, s * (d / 2 + .5) * (1 - c / g), h + rh * c / g))
                        q.append(V[a, c])
                    b.faces.new(q)
            me = bpy.data.meshes.new("r"); b.to_mesh(me); o = wall(me, STM["rf"], .25); o.matrix_world = T
            for i in range(0, n, 3): o = cyl((-w / 2 + i * w / n, s * d / 2, h), (-w / 2 + i * w / n, 0, h + rh), .12, STM["dk"], seg=5, bev=0); o.matrix_world = T @ o.matrix_basis
        for i in range(2): o = box(r.uniform(-.35, .35) * w, 0, h + rh * .75, 1.2, 1., rh * .9, STM["st2"], 0); o.matrix_world = T @ o.matrix_basis
    if trim and ruin < .6: o = box(0, -d / 2 - .15, 3.5, w + .3, .5, .4, STM[m], 0); o.matrix_world = T @ o.matrix_basis
    # rubble heap at the foot
    for i in range(3): o = ball(r.uniform(-.5, .5) * w, -d / 2 - 1, 0, r.uniform(2, 5), 3, r.uniform(1, 2.6), STM["dk"], .5, 4, seed + i); o.matrix_world = T @ o.matrix_basis
STM = {}
def stmats():
    STM.clear(); STM.update(st1=stone("st1", (128, 104, 84)), st2=stone("st2", (112, 74, 56)), st3=stone("st3", (134, 124, 106)), dk=stone("dk", (54, 47, 42)), rf=stone("rf", (72, 48, 42), ns=.5), iron=stone("iron", (62, 48, 40), ns=.6), gr=stone("gr", (78, 66, 50), ns=.03))
def clockface(x, y, z, r, hh, mm, m_face, emit=False):
    """dial facing -Y"""
    lathe([(0, 0), (r, 0), (r, .1), (0, .1)], m_face, (x, y, z), (90, 0, 0), seg=64); ik = STM["ink"]; lathe([(r, -.1), (r * 1.13, -.1), (r * 1.13, .5), (r, .5), (r, -.1)], STM["iron"], (x, y, z), (90, 0, 0), seg=64)
    lathe([(r * .92, .1), (r * .97, .1), (r * .97, .14), (r * .92, .14), (r * .92, .1)], ik, (x, y, z), (90, 0, 0), seg=64)
    for i in range(12): a = R(i * 30); l = .26 if i % 3 == 0 else .17; w = .10 if i % 3 == 0 else .06; o = box(0, -.16, 0, r * w, .08, r * l, ik, 0); o.matrix_world = Matrix.Translation((x + math.sin(a) * r * (.9 - l / 2), y - .16, z + math.cos(a) * r * (.9 - l / 2))) @ Matrix.Rotation(a, 4, "Y")
    for a, l, w in ((R((hh % 12 + mm / 60) * 30), .54, .125), (R(mm * 6), .82, .085)):
        q = [(-w * .5 * r, -.14 * r), (w * .5 * r, -.14 * r), (w * .62 * r, l * r * .75), (0, l * r), (-w * .62 * r, l * r * .75)]; o = ext(q, .1, ik, bev=0); o.matrix_world = Matrix.Translation((x, y - .3, z)) @ Matrix.Rotation(a, 4, "Y")
    cyl((x, y, z), (x, y - .45, z), r * .09, ik)
def tower(x, y, base, top, w, hh, mm, rot=0, faceem=.35):
    before = set(bpy.data.objects); m = STM["st1"]; hz = top - base; zc = top - w * 1.55; STM["ink"] = mat("ink2", (16, 13, 12), dirt=0, bump=0); fm = mat("dial", (226, 206, 160), dirt=.45, nscale=.25, bump=0, emit=faceem)
    # shaft with tall slit windows
    b = zc - w * .62 - base
    for k in range(4):
        me = facade(w, b, fl=9, ww=1.4, wh=5.5, pitch=w / 3, ruin=.0, seed=50 + k, cell=.7); o = wall(me, m, .8); a = R(90 * k); o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((-w / 2, -w / 2, base))
    for s in (1, -1):
        for t in (1, -1): box(s * w * .47, t * w * .47, base + b / 2, w * .16, w * .16, b, m, 0)
    for z, e in ((base + b * .33, 1.06), (base + b * .7, 1.06), (base + b, 1.18), (zc + w * .62, 1.2), (base + 6, 1.15)): box(0, 0, z, w * e, w * e, .9, STM["st3"], .1)
    box(0, 0, zc, w * 1.06, w * 1.06, w * 1.24, m, .1); clockface(0, -w * .54, zc, w * .44, hh, mm, fm)
    for s in (1, -1): o0 = set(bpy.data.objects); clockface(0, -w * .54, zc, w * .44, hh, mm, fm); [setattr(o, "matrix_world", Matrix.Rotation(R(90 * s), 4, "Z") @ o.matrix_basis) for o in bpy.data.objects if o not in o0]
    # belfry: open arches, copper pyramid half stripped to its ribs
    zb = zc + w * .62
    for s in (1, -1):
        for t in (1, -1): box(s * w * .42, t * w * .42, zb + w * .2, w * .16, w * .16, w * .4, m, 0); ext([(-w * .05, 0), (w * .05, 0), (0, w * .28)], w * .1, STM["st3"], loc=(s * w * .52, t * w * .52, zb), bev=0)
    for s in (0, 90, 180, 270): 
        for u in (-.14, .14): o = box(0, 0, 0, w * .06, w * .08, w * .4, m, 0); o.matrix_world = Matrix.Rotation(R(s), 4, "Z") @ Matrix.Translation((u * w, -w * .44, zb + w * .2))
    box(0, 0, zb + w * .42, w * 1.1, w * 1.1, .7, STM["st3"], .1); zr = zb + w * .42; cop = stone("cop", (86, 108, 88), ns=.35); ap = zr + w * .95
    for k in range(4):
        b2 = bmesh.new(); g = 9; V = {}
        for i in range(g):
            for j in range(g):
                if mn.fractal(Vector((i * .33 + k * 9, j * .4, 2.)), 1, 2, 3) > .12: continue
                q = []
                for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)):
                    if (a, c) not in V: t = c / g; V[a, c] = b2.verts.new(((a / g - .5) * w * 1.0 * (1 - t), -w * .5 * (1 - t), zr + (ap - zr) * t))
                    q.append(V[a, c])
                try: b2.faces.new(q)
                except ValueError: pass
        me = bpy.data.meshes.new("c"); b2.to_mesh(me); o = wall(me, cop, .2); o.matrix_world = Matrix.Rotation(R(90 * k), 4, "Z")
    for u in np.linspace(-.5, .5, 5):
        for s in (0, 90, 180, 270): o = cyl((u * w, -w * .5, zr), (0, 0, ap), .16, STM["iron"], seg=5, bev=0); o.matrix_world = Matrix.Rotation(R(s), 4, "Z") @ o.matrix_basis
    cyl((0, 0, ap - 1), (.5, 0, ap + w * .3), .12, STM["iron"], seg=5, bev=0)
    T = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(R(rot), 4, "Z")
    for o in bpy.data.objects:
        if o not in before: o.matrix_world = T @ o.matrix_basis
def hall(x, y, z, w, d, h, rot=0):
    """station hall: broken steel arch ribs over a low masonry front"""
    before = set(bpy.data.objects); ir = STM["iron"]
    for i in range(9):
        yy = -d / 2 + i * d / 8; n = 22; k0 = 0 if i % 4 else 2; P = [(w / 2 * math.cos(a), yy, h * .35 + h * .65 * math.sin(a)) for a in np.linspace(math.pi, 0, n)]
        P = P if i not in (2, 5) else P[:n // 2 + 2]; tube(P, .35, ir, smooth=False); tube([(p[0] * .93, p[1], p[2] * .93) for p in P], .18, ir, smooth=False)
        for q in P[::1]: cyl(q, (q[0] * .93, q[1], q[2] * .93), .12, ir, seg=4, bev=0)
        for s in (1, -1): box(s * w / 2, yy, h * .17, 1, 1, h * .36, STM["st1"], 0)
    for a in np.linspace(.25, math.pi - .25, 9): cyl((w / 2 * math.cos(a), -d / 2, h * .35 + h * .65 * math.sin(a)), (w / 2 * math.cos(a), d / 2 * (1 if a > 1 else .2), h * .35 + h * .65 * math.sin(a)), .15, ir, seg=4, bev=0)
    o = wall(facade(w, h * .4, fl=8, ww=3, wh=5, pitch=5.5, ruin=.25, seed=77), STM["st1"], .8); o.matrix_world = Matrix.Translation((-w / 2, -d / 2 - .5, 0))
    T = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(rot), 4, "Z")
    for o in bpy.data.objects:
        if o not in before: o.matrix_world = T @ o.matrix_basis
def terrain(x0, x1, y0, y1, nx, ny, hf, m, warp=1.):
    b = bmesh.new(); X = np.linspace(x0, x1, nx); Y = y0 + (y1 - y0) * np.linspace(0, 1, ny) ** warp; V = [[b.verts.new((x, y, hf(x, y))) for x in X] for y in Y]
    for j in range(ny - 1):
        for i in range(nx - 1): b.faces.new((V[j][i], V[j][i + 1], V[j + 1][i + 1], V[j + 1][i]))
    me = bpy.data.meshes.new("t"); b.to_mesh(me); return add(me, m)
def fr(x, y, s, sd=0, o=5): return mn.fractal(Vector((x / s, y / s, sd)), .9, 2.1, o)
def deadtree(x, y, z, h, seed, m, lean=.0, r0=.05):
    r = np.random.default_rng(seed)
    def br(p, d, l, rad, k):
        pts = [p]; q = p.copy(); dd = d.copy()
        for i in range(4): dd = (dd + Vector(r.normal(0, .22, 3))).normalized(); q = q + dd * l / 4; pts.append(q.copy())
        c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = rad; c.bevel_resolution = 1; s = c.splines.new("POLY"); s.points.add(4)
        for i, (sp, v) in enumerate(zip(s.points, pts)): sp.co = (*v, 1); sp.radius = 1 - .55 * i / 4
        o = bpy.data.objects.new("b", c); bpy.context.scene.collection.objects.link(o); c.materials.append(m)
        if k:
            for i in range(3 if k > 1 else 2): t = r.integers(2, 5); nd = (dd + Vector(r.normal(0, .75, 3)) + Vector((0, 0, .15))).normalized(); br(pts[t], nd, l * r.uniform(.5, .75), rad * .48, k - 1)
    br(Vector((x, y, z)), Vector((lean, 0, 1)).normalized(), h * .5, h * r0, 4)
def figure(x, y, z, heading):
    """seen from behind: long wind-blown coat, hood, pack with bedroll, rifle in the left hand"""
    before = set(bpy.data.objects); ct = mat("fcoat", (92, 76, 58), rough=.85, dirt=.5, nscale=7, bump=.25, wear=(130, 108, 80), wearamt=.3); dk = mat("fdk", (48, 42, 36), rough=.8, dirt=.4, nscale=8, bump=.2); pk = mat("fpk", (98, 94, 62), rough=.9, dirt=.5, nscale=9, bump=.25, wear=(140, 130, 100), wearamt=.4); lt = mat("flt", (100, 62, 36), rough=.6, dirt=.4, bump=.2); sc = mat("fsc", (140, 46, 32), rough=.95, dirt=.4, nscale=9, bump=.2); st = mat("fst", (70, 68, 66), rough=.35, metal=.7, dirt=.3, wear=(170, 160, 140)); wd = mat("fwd", (110, 66, 36), rough=.5, dirt=.4)
    # legs / boots
    for s, fy, fx in ((-1, .10, -.13), (1, -.10, .13)):
        cyl((fx, fy, .1), (s * .10, 0, .85), .075, dk, r2=.10, bev=0); cyl((fx, fy, .08), (fx, fy, .36), .075, lt, r2=.085); ball(fx * 1.05, fy + .07, .06, .065, .15, .065, lt); box(fx * 1.05, fy + .06, .015, .13, .31, .04, dk, .01)
    # coat body
    def coat():
        b = bmesh.new(); n = 96; zz = np.linspace(.30, 1.47, 70); rings = []
        for zq in zz:
            t = (zq - .30) / 1.17; rx = np.interp(t, [0, .30, .52, .60, .80, .93, 1], [.36, .275, .20, .205, .235, .215, .10]); ry = np.interp(t, [0, .30, .52, .60, .80, .93, 1], [.29, .22, .145, .15, .165, .14, .085]); dn = max(0, .55 - t); ring = []
            for i in range(n):
                a = 2 * math.pi * i / n; fold = dn * (.10 * math.sin(7 * a + 1.3 + 2 * dn) + .06 * math.sin(12 * a + 4 * t)) + .012 * mn.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, zq * 7))); k = 1 + fold
                wx = dn ** 1.6 * .62 * (1 + .5 * math.cos(a - .3)); vx = rx * k * math.cos(a) + wx * .75; vy = ry * k * math.sin(a) + wx * .30
                if t < .03: zq2 = zq + .035 * math.sin(5 * a) + .10 * max(0, math.cos(a - .3)) + .02 * mn.noise(Vector((a * 9, 0, 0)))
                else: zq2 = zq + (.10 * max(0, math.cos(a - .3)) * max(0, 1 - t * 2.5))
                ring.append(b.verts.new((vx, vy, zq2)))
            rings.append(ring)
        for p, q in zip(rings, rings[1:]):
            for i in range(n): b.faces.new((p[i], p[(i + 1) % n], q[(i + 1) % n], q[i]))
        b.faces.new(rings[-1]); me = bpy.data.meshes.new("coat"); b.to_mesh(me); o = add(me, ct); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .015
    coat()
    # arms: left carries rifle low, right thumb hooked in strap
    def limb(P, rr, m): 
        for (p, q), (r1, r2) in zip(zip(P, P[1:]), zip(rr, rr[1:])): cyl(p, q, r1, m, r2=r2, bev=0); ball(*q, r2, r2, r2, m)
        ball(*P[0], rr[0], rr[0], rr[0], m)
    limb([(-.215, 0, 1.36), (-.33, -.03, 1.08), (-.36, .10, .82)], (.088, .072, .062), ct); ball(-.365, .12, .77, .045, .055, .06, lt)
    limb([(.215, 0, 1.36), (.36, -.02, 1.12), (.25, .17, 1.17)], (.088, .074, .06), ct)
    # belt, hood, scarf
    lathe([(.205, 0), (.222, 0), (.222, .05), (.205, .05), (.205, 0)], lt, (0, 0, .93)).scale = (1, .75, 1)
    ball(0, .005, 1.63, .118, .135, .145, ct, .06, 3); ball(0, -.03, 1.52, .15, .13, .10, ct, .08, 3, 2); ball(0, .06, 1.62, .098, .11, .115, dk)
    lathe([(.10 + .05 * math.cos(a), .045 * math.sin(a)) for a in np.linspace(0, 6.283, 13)], sc, (0, .0, 1.485), (8, 0, 0)).scale = (1.1, 1, 1.1)
    for k, (dz, l) in enumerate(((0, .62), (-.05, .46))):
        b = bmesh.new(); n = 26; pv = None
        for i in range(n):
            u = i / (n - 1); c = Vector((.06 + l * u, -.13 - .06 * u + .05 * math.sin(u * 8 + k), 1.50 + dz + .05 * math.sin(u * 7 + 1 + k * 2) - .10 * u * u)); wv = Vector((0, .02 * math.sin(u * 9), .052 * (1 + .4 * u))); v = (b.verts.new(c - wv), b.verts.new(c + wv))
            if pv: b.faces.new((pv[0], v[0], v[1], pv[1]))
            pv = v
        me = bpy.data.meshes.new("s"); b.to_mesh(me); o = add(me, sc); s = o.modifiers.new("s", "SOLIDIFY"); s.thickness = .012
    # pack
    box(0, -.25, 1.20, .33, .20, .42, pk, .05); box(0, -.29, 1.36, .35, .22, .13, pk, .05); box(0, -.37, 1.12, .22, .07, .20, pk, .03); [box(s * .195, -.24, 1.1, .07, .14, .20, pk, .025) for s in (1, -1)]
    [box(s * .085, -.385, 1.22, .025, .05, .34, lt, .006) for s in (1, -1)]; cyl((-.25, -.25, 1.49), (.25, -.25, 1.49), .075, sc if False else mat("fbr", (112, 96, 74), rough=.95, dirt=.4, nscale=9, bump=.3)); [cyl((s * .14, -.25, 1.49), (s * .14 + .025, -.25, 1.49), .081, lt) for s in (1, -1)]
    cyl((.24, -.2, .95), (.24, -.2, 1.12), .045, st); [tube([(s * .12, -.16, 1.42), (s * .13, .0, 1.47), (s * .13, .14, 1.35)], .018, lt) for s in (1, -1)]; tube([(-.17, -.33, 1.0), (-.12, -.36, .86), (0, -.36, .84)], .012, lt); lathe([(0, 0), (.045, 0), (.055, .03), (.055, .1), (0, .1)], st, (.10, -.36, .86))
    # rifle carried at the trail, muzzle forward and slightly down
    r0 = set(bpy.data.objects); M_ = lambda pts, d, m, b=.008: ext(pts, d, m, bev=b)
    cyl((.02, 0, .02), (.80, 0, .02), .0135, st); cyl((.74, 0, .02), (.82, 0, .02), .02, st); M_([(-.22, .035), (.42, .025), (.42, -.018), (-.05, -.035), (-.22, -.03)], .05, wd); M_([(-.22, .035), (-.22, -.03), (-.30, -.075), (-.62, -.13), (-.64, .0), (-.34, .02)], .045, wd); box(-.06, 0, .035, .24, .042, .05, st, .006); cyl((-.16, 0, .095), (.12, 0, .095), .020, st); cyl((.10, 0, .095), (.17, 0, .095), .027, st); box(-.10, 0, .07, .02, .02, .04, st, 0); box(.05, 0, .07, .02, .02, .04, st, 0); M_([(-.02, -.02), (.06, -.02), (.05, -.11), (-.02, -.10)], .03, st); tube([(.36, 0, -.02), (.1, .02, -.22), (-.3, .02, -.24), (-.55, 0, -.11)], .009, lt)
    T = Matrix.Translation((-.40, .17, .77)) @ Matrix.Rotation(R(137), 4, "Z") @ Matrix.Rotation(R(-13), 4, "Y")
    for o in bpy.data.objects:
        if o not in r0: o.matrix_world = T @ o.matrix_basis
    T = Matrix.Translation((x, y, z)) @ Matrix.Rotation(R(heading), 4, "Z")
    bpy.context.view_layer.update()
    for o in bpy.data.objects:
        if o not in before: o.matrix_world = T @ o.matrix_basis
# --- numpy atmosphere --------------------------------------------------------------
def pn(h, w, sx, sy, seed, octs=6):
    t = 0; a = 1
    for i in range(octs): t = t + a * noise((h, w), (max(sy / 2 ** i, .6), max(sx / 2 ** i, .6)), seed + i); a *= .58
    return t / t.std()
def lerp3(y, ks): return np.stack([np.interp(y, [k[0] for k in ks], [k[1][i] / 255 for k in ks]) for i in range(3)], -1)
def tone(c): c = np.maximum(c, 0); return c * (1 + c / 2.6) / (1 + c)
def to_srgb(l): return np.clip(l, 0, None) ** (1 / 2.2)
def blurs(im, s): return np.stack([G(im[..., i], s) for i in range(3)], -1)
def over(b, c, a): return b * (1 - a[..., None]) + c * a[..., None]
def hills(sky, Y, X, seed, y0, amp, sc, col, fog=0., rough=1.):
    w = X.shape[1]; n = pn(8, w, sc, 3, seed, 7)[4]; line = y0 - amp * n
    a = np.clip((Y - line[None]) / 1.2 + .5, 0, 1); c = np.broadcast_to(C(*col), sky.shape) ; g = np.clip((Y - line[None]) / (amp * 3 + 30), 0, 1); c = c * (1 - fog * g)[..., None] + sky * (fog * g)[..., None]; return over(sky, c, a)
def ash(img, seed, n, colr, big=26, wind=(1, .35), Sc=1.):
    """ash and embers; soft near flakes, crisp far ones"""
    h, w = img.shape[:2]; r = np.random.default_rng(seed); L = Image.new("L", (w * 2, h * 2)); d = ImageDraw.Draw(L)
    for _ in range(n): x, y = r.random() * w * 2, r.random() * h * 2; s = r.uniform(.6, 2.0) * Sc; l = r.uniform(0, 3) * Sc; d.line([(x, y), (x + wind[0] * l, y + wind[1] * l)], fill=int(r.uniform(70, 235)), width=max(1, int(s * 1.4)))
    m = np.asarray(L.resize((w, h), Image.BOX)) / 255.; img = over(img, np.broadcast_to(np.array(colr), img.shape), m * .75)
    for sg, k, al in ((1.4, 90, .5), (3.2, big, .34), (7, 9, .20)):
        L = Image.new("L", (w, h)); d = ImageDraw.Draw(L)
        for _ in range(k): x, y = r.random() * w, r.random() * h; s = sg * Sc * r.uniform(.9, 1.8); a = r.random() * 3; q = [(x + s * rr * math.cos(t + a), y + s * .75 * rr * math.sin(t + a)) for t, rr in zip(np.linspace(0, 6.28, 7)[:-1], r.uniform(.6, 1.3, 6))]; d.polygon(q, fill=255)
        img = over(img, np.broadcast_to(np.array(colr) * .8, img.shape), G(np.asarray(L) / 255., sg * .45 * Sc) * al)
    return img
def rays(mask, cx, cy, n=40, decay=.965, sp=.75):
    h, w = mask.shape; k = 4; m = np.asarray(Image.fromarray(mask.astype(np.float32)).resize((w // k, h // k), Image.BOX)); yy, xx = np.mgrid[0:h // k, 0:w // k].astype(float); cx, cy = cx / k, cy / k; o = 0; t = 1; s = 0
    for i in range(n): f = 1 - sp * i / n; o = o + t * ndi.map_coordinates(m, [cy + (yy - cy) * f, cx + (xx - cx) * f], order=1, mode="nearest"); s += t; t *= decay
    return np.asarray(Image.fromarray((G(o / s, 1.5)).astype(np.float32)).resize((w, h), Image.BICUBIC))
def grade(img, seed, vig=.5, grain=.012):
    h, w = img.shape[:2]; yy, xx = grid(h, w); r = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2)); img = img * (1 - vig * ss(.55, 1.5, r))[..., None]; s = to_srgb(tone(img)); s = np.clip(s + grain * np.random.default_rng(seed).standard_normal((h, w))[..., None], 0, 1); return Image.fromarray((s * 255 + .5).astype(np.uint8))

def town(kind="menu"):
    """valley floor, streets of shells, station with the clock tower; returns nothing"""
    zf = -26.; st = ("st1", "st2", "st3")
    terrain(-420, 420, 26, 900, 160, 150, lambda x, y: zf + 3 * fr(x, y, 60, 1) + 1.2 * fr(x, y, 9, 2) + (max(0, 60 - y) * .28) + max(0, abs(x) - 200) * .10 + max(0, y - 480) * .05, STM["gr"], 1.6)
    r = np.random.default_rng(5); n = 0
    for y0, cnt, sp in ((112, 9, 200), (150, 11, 270), (200, 13, 350), (265, 15, 450), (345, 17, 580), (440, 18, 720)):
        for i in range(cnt):
            x = (i - (cnt - 1) / 2) * sp / cnt + r.normal(0, 3); y = y0 + r.normal(0, 9); w = r.uniform(12, 24); d = r.uniform(10, 15); h = r.uniform(9, 19) + (3 if y0 > 200 else 0); px_ = 800 + x / y * F
            if y0 < 200 and abs(x - TX) < 30: continue           # square in front of the station
            if y0 == 200 and abs(x - TX) < 26: continue
            if y0 == 112: h *= .62
            building(x, y, zf, w, d, h, r.normal(0, 14), float(np.clip(r.normal(.5, .24), .08, .95)), 100 + n, st[n % 3], 0); n += 1
    # chimneys, gasometer, broken spire, pylons, crane
    for x, y, h in ((-150, 380, 62), (-136, 392, 48), (178, 420, 66)): cyl((x, y, zf), (x + 1.5, y, zf + h), 3.2, STM["st2"], r2=2.1, bev=0)
    building(92, 250, zf, 11, 11, 34, 8, .22, 300, "st3", 24)
    for x, y in ((-95, 210), (-190, 300), (150, 235)):
        b0 = set(bpy.data.objects); h = 30
        for s in (1, -1):
            for t in (1, -1): cyl((s * 2.6, t * 2.6, 0), (s * .3, t * .3, h), .14, STM["iron"], seg=4, bev=0)
        for k in range(6): z = k * 4.6; q = 2.6 - 2.3 * z / h; q2 = 2.6 - 2.3 * (z + 4.6) / h; [cyl((s * q, -q, z), (-s * q2, -q2, z + 4.6), .09, STM["iron"], seg=4, bev=0) for s in (1, -1)]
        for z, l in ((h * .72, 6), (h * .86, 4.6)): cyl((-l, 0, z), (l, 0, z), .16, STM["iron"], seg=4, bev=0); [cyl((s * l, 0, z), (0, 0, z + 2), .08, STM["iron"], seg=4, bev=0) for s in (1, -1)]
        T = Matrix.Translation((x, y, zf)) @ Matrix.Rotation(R(20), 4, "Z") @ Matrix.Rotation(R(-9 if x == -95 else 3), 4, "Y"); [setattr(o, "matrix_world", T @ o.matrix_basis) for o in bpy.data.objects if o not in b0]
    # rail yard: tracks and dead wagons before the station
    for k in range(4): [cyl((TX - 70, 118 + k * 5 + s, zf + 1.6), (TX + 80, 128 + k * 5 + s, zf + 1.6), .1, STM["iron"], seg=4, bev=0) for s in (0, 1.4)]
    for i in range(7): x = TX - 52 + i * 14 + (8 if i > 3 else 0); b = box(x, 124 + (i % 3) * 5, zf + 3.6, 12, 3, 3.2, STM["st2" if i % 2 else "iron"], .1, (r.normal(0, 3) + (14 if i == 5 else 0), 0, 4 + (12 if i == 5 else 0)))
TX = 0.
def compose(bg, fgl, sky, fogc, sunp, fogk, seed, lights=(), rayamt=.5, fglift=0., low=(-26, 9, .7)):
    rgb, a, dep, wz = bg; h, w = a.shape
    f = 1 - np.exp(-np.maximum(dep - 40, 0) / fogk); f = np.clip(f + low[2] * np.exp(-np.maximum(wz - low[0], 0) / low[1]) * ss(60, 230, dep), 0, 1)
    yy, xx = grid(h, w); X, Y = xx / RS, yy / RS; gl = np.exp(-(((X - sunp[0]) / 520) ** 2 + ((Y - sunp[1]) / 260) ** 2)); fc = mix(fogc[0], fogc[1], gl); n = pn(h, w, 160 * RS, 26 * RS, seed + 3); f = np.clip(f * (1 + .16 * n), 0, .985)
    col = rgb * (1 - f)[..., None] + fc * f[..., None]; img = over(sky, col, a)
    # emissive windows go through the fog
    for lx, ly, lw, lh, inten in lights:
        d = np.maximum(np.abs(X - lx) - lw / 2, 0) + np.maximum(np.abs(Y - ly) - lh / 2, 0); m = ss(1.2, 0, d) * (.75 + .25 * ss(-lh / 2, lh / 2, Y - ly)); m = m * (np.abs(X - lx) > .7); r2 = (X - lx) ** 2 + (Y - ly) ** 2
        img = over(img, np.broadcast_to(C(255, 176, 66) ** 2.2 * 5 * inten, img.shape), m) + (C(255, 140, 40) ** 2.2) * (inten * (.75 * np.exp(-r2 / 90) + .26 * np.exp(-r2 / 1100) + .07 * np.exp(-r2 / 9000)))[..., None]
    if rayamt: br = (sky.mean(-1) * (1 - a)) * gl; img = img + fogc[1] * (rayamt * rays(br / (br.max() + 1e-6), sunp[0] * RS, sunp[1] * RS))[..., None]
    b = blurs(np.maximum(img - .55, 0), 14 * RS); img = img + .5 * b
    # drifting haze between ridge and town
    hz = ss(-.4, 2.2, pn(h, w, 220 * RS, 34 * RS, seed + 11)) * np.exp(-((Y - 690) / 95) ** 2); img = over(img, fc * .8, hz * .5)
    if fgl: r2, a2, _, _ = fgl; img = over(img, r2 + fc * fglift, a2)
    return img, X, Y
def lin(*c): return C(*c) ** 2.2
def menu():
    global TX
    TD = 175.; TX = px(846, 0, TD)[0]
    setup((.10, 1, .16), 3.2, (1, .50, .22), (.30, .30, .42), .55, ((-1, .35, .45), 1.1, (.55, .62, .95), .5)); stmats(); bgc, fgc = coll("bg"), coll("fg"); b0 = set(bpy.data.objects)
    tw = 14.; top = px(0, 158, TD)[1] - 5; tower(TX, TD, -26, top, tw, 3, 17, rot=5, faceem=.10); hall(TX + 39, TD + 22, -26, 56, 60, 24, 5); building(TX - 24, TD + 4, -26, 34, 14, 17, 5, .28, 402, "st1", 7)
    town(); grab(bgc, b0); b0 = set(bpy.data.objects)
    # ridge
    gm = mat("ridge", (52, 43, 34), rough=.95, dirt=.6, nscale=2.2, bump=.5); FX, FZ = 2.02, -1.02; FY = 6.9
    def hf(x, y):
        k = -1.02 + .13 * (x - FX) - .035 * max(0, FX - x) ** 1.45 - .30 * math.exp(-((x + .2) / .9) ** 2) * 0 + .10 * max(0, x - 2.8)
        z = k + .10 * fr(x, y, 1.7, 3) + .045 * fr(x, y, .35, 4) + .20 * fr(x, y, 4, 9) * min(1, abs(x - FX))
        z += .07 * (y - FY) if y < FY else 0.; z -= max(0, y - FY - .8) ** 1.5 * .55; d = math.hypot(x - FX, y - FY); return z + (FZ - z) * math.exp(-(d / .33) ** 4)
    terrain(-9, 9, 2.6, 11, 420, 200, lambda x, y: hf(x, y) + (.02 * mn.noise(Vector((x * 14, y * 14, 0)))), gm)
    r = np.random.default_rng(8); rk = mat("rock", (92, 82, 72), rough=.9, dirt=.5, nscale=4, bump=.4)
    for i in range(120): x, y = r.uniform(-6.5, 6.5), r.uniform(4.4, 7.9); s = r.exponential(.035) + .012; ball(x, y, hf(x, y) + s * .15, s * 1.3, s, s * .7, rk, .5, 3, i, (0, 0, r.uniform(0, 180)))
    for x, y, s in ((3.4, 7.1, .34), (3.9, 6.7, .26), (.55, 7.3, .2), (-3.4, 6.2, .22), (4.6, 7.2, .5)): ball(x, y, hf(x, y), s * 1.3, s, s * .75, rk, .55, 2.4, int(s * 99))
    # dry grass
    gs = mat("grass", (120, 96, 58), rough=.95, dirt=.2, bump=0); b = bmesh.new()
    for i in range(5200):
        cx_, cy_ = r.uniform(-6.8, 6.8), r.uniform(4.6, 8.0)
        if fr(cx_, cy_, 1.1, 21, 3) < .10 or math.hypot(cx_ - FX, cy_ - FY) < .2: continue
        l = r.uniform(.06, .26); z = hf(cx_, cy_) - .01; bend = r.uniform(.2, .7) * l; w_ = .0035; dx = r.normal(0, .03); p = [(cx_, z), (cx_ + bend * .3 + dx, z + l * .6), (cx_ + bend + dx, z + l * .92)]; v = [b.verts.new((p[0][0] - w_, cy_, p[0][1])), b.verts.new((p[0][0] + w_, cy_, p[0][1])), b.verts.new((p[1][0] + w_ * .7, cy_, p[1][1])), b.verts.new((p[1][0] - w_ * .7, cy_, p[1][1])), b.verts.new((p[2][0], cy_ + .01, p[2][1]))]; b.faces.new(v[:4]); b.faces.new((v[3], v[2], v[4]))
    me = bpy.data.meshes.new("g"); b.to_mesh(me); add(me, gs, smooth=False)
    # fence posts with wire, leaning sign, dead tree on the right
    pw = mat("post", (84, 66, 50), rough=.9, dirt=.5, nscale=5, bump=.3); P = []
    for x, y, h, l in ((-5.2, 7.4, .95, -8), (-3.75, 7.3, .9, 6), (-2.2, 7.25, .85, -14), (-.75, 7.3, .8, 10), (.75, 7.45, .72, -20)):
        z = hf(x, y); q = Vector((x + math.sin(R(l)) * h, y, z + h * math.cos(R(l)))); cyl((x, y, z - .1), q, .035, pw, r2=.028, seg=8); P.append((Vector((x, y, z)), q))
    for t in (.92, .55):
        for (a, b_), (c, d) in zip(P, P[1:]):
            p, q = a.lerp(b_, t), c.lerp(d, t); tube([p, p.lerp(q, .5) - Vector((0, 0, .09)), q], .0045, "gun")
            for u in np.arange(.06, .97, .09): e = p.lerp(q, u) - Vector((0, 0, .09 * 2 * u * (1 - u) * 1.0)); [cyl(e - Vector((s * .014, 0, .018)), e + Vector((s * .014, 0, .018)), .003, "gun", seg=3, bev=0) for s in (1, -1)]
    deadtree(4.35, 7.6, hf(4.35, 7.6) - .1, 3.6, 12, pw, -.12, .024); deadtree(-4.9, 8.0, hf(-4.9, 8.) - .1, 1.5, 5, pw, .2, .02)
    figure(FX, FY, FZ, 24); grab(fgc, b0)
    bg = shoot("mbg", [bgc], [fgc]); 
    for o in bpy.context.scene.objects:      # softer key for the foreground: warm rim from the sun, cool fill
        if o.type == "LIGHT" and o.data.color[2] > .5: o.data.energy = 1.5
    fg = shoot("mfg", [fgc], [bgc]); np.savez(f"{TMP}/menu.npz", *bg, *fg); menu_comp()
LIT = [(681, 610, 10, 14, 1.0)]
def menu_comp():
    q = np.load(f"{TMP}/menu.npz"); q = [q[k] for k in q.files]; bg, fg = q[:4], q[4:]; h, w = bg[1].shape; yy, xx = grid(h, w); X, Y = xx / RS, yy / RS; sp = (900, 500)
    sky = lerp3(Y, [(0, (17, 20, 28)), (160, (36, 36, 44)), (300, (78, 60, 56)), (410, (142, 86, 56)), (490, (206, 124, 58)), (540, (222, 144, 70)), (900, (120, 80, 60))]) ** 2.2
    gl = np.exp(-(((X - sp[0]) / 560) ** 2 + ((Y - sp[1]) / 210) ** 2)); sky = sky * (.42 + .95 * gl)[..., None] + lin(255, 150, 60) * (.55 * np.exp(-(((X - sp[0]) / 230) ** 2 + ((Y - sp[1]) / 80) ** 2)))[..., None]
    n = pn(h, w, 210 * RS, 34 * RS, 31, 7); n2 = pn(h, w, 90 * RS, 12 * RS, 41, 6); cl = ss(-.5, 1.3, n + .35 * n2 + .25 * (300 - Y) / 300); lit = ss(.9, -.6, np.roll(n, int(14 * RS), 0) - n * .2) * gl
    cc = lin(38, 35, 40) * (.55 + .5 * gl)[..., None] + lin(240, 118, 52) * (lit * .55 * ss(60, 420, Y))[..., None]; sky = over(sky, cc, cl * .86 * ss(560, 420, Y))
    sky = hills(sky, Y, X, 61, 512, 13, 120 * RS, tuple(255 * to_srgb(lin(150, 92, 58) * .8)), .5) if False else sky
    for sd, y0, am, sc, k in ((61, 505, 11, 150, .55), (62, 522, 9, 90, .38)):
        ln = y0 - am * pn(8, w, sc * RS, 3, sd, 7)[4]; a = np.clip((Y - ln[None]) + .5, 0, 1); sky = over(sky, (lin(196, 118, 66) * gl[..., None] + lin(58, 50, 54) * (1 - gl)[..., None]) * k, a * .9)
    fogc = (lin(66, 56, 56), lin(204, 118, 58)); fg = (fg[0] * np.array([.90, .77, .64]), *fg[1:]); bg = (bg[0] * .8, *bg[1:]); img, X, Y = compose(bg, fg, sky, fogc, sp, 760., 7, LIT, .34, .0, low=(-27, 6, .42))
    # calm, darker left third for the menu
    img = img * (1 - .55 * ss(620, 120, X))[..., None]; img = ash(img, 3, 420, lin(196, 164, 134) * .42, 40, Sc=RS)
    r = np.random.default_rng(4)
    for _ in range(26): x, y = r.uniform(560, 1600), r.uniform(120, 860); d = np.exp(-(((X - x) ** 2 + (Y - y) ** 2) / r.uniform(1.0, 2.6))); img = img + lin(255, 130, 40) * (1.6 * r.random() * d)[..., None]
    grade(img * 1.42, 5).save(f"{TMP}/menu.png"); im = Image.open(f"{TMP}/menu.png"); 
    if not DR: save(im, "menu_bg.png")
def ending():
    global TX, HY
    TX = -38.; setup((.45, 1, .22), 4.6, (1, .74, .46), (.50, .56, .66), .9, ((-1, -.2, .8), .9, (.7, .78, 1), .8), eye=16., hy=430); stmats(); STM["gr"] = stone("gr2", (104, 98, 64), ns=.03); bgc, fgc = coll("bg"), coll("fg"); b0 = set(bpy.data.objects); st = ("st1", "st2", "st3")
    riv = lambda y: 40 + 34 * math.sin(y / 95 + .4) + y * .10
    def hf(x, y): d = abs(x - riv(y)); return -26 + 3.5 * fr(x, y, 60, 1) + 1.1 * fr(x, y, 9, 2) + max(0, 70 - y) * .30 + max(0, abs(x - 20) - 150 - y * .12) * .22 * (1 + .5 * fr(x, y, 90, 5)) - 9 * math.exp(-(d / (13 + y * .02)) ** 4)
    terrain(-520, 620, 24, 1300, 260, 220, hf, STM["gr"], 1.7); wm = mat("river", (196, 176, 140), rough=1., dirt=0, bump=0, emit=.10); box(50, 600, -30.2, 1400, 1300, .1, wm, 0)
    tower(-38, 190, -26, 30, 13, 3, 18, rot=-8, faceem=.05); hall(-76, 215, -26, 50, 60, 22, -8); r = np.random.default_rng(15); n = 0
    for y0, cnt, sp in ((120, 7, 190), (165, 10, 260), (225, 12, 330), (300, 14, 420), (390, 15, 520)):
        for i in range(cnt):
            x = (i - (cnt - 1) / 2) * sp / cnt - 20 + r.normal(0, 4); y = y0 + r.normal(0, 10); w = r.uniform(11, 22)
            if abs(x - riv(y)) < 30 or (y < 230 and -112 < x < -18): continue
            building(x, y, hf(x, y) - 1, w, r.uniform(9, 14), r.uniform(7, 16), r.normal(0, 20), float(np.clip(r.normal(.62, .22), .1, .95)), 700 + n, st[n % 3], 0); n += 1
    # broken bridge
    for k in range(7):
        y = 235; x = riv(y) - 42 + k * 14; box(x, y, -20, 3, 7, 16, STM["st3"], .2)
        if k not in (3, 4): o = box(x + 7, y, -11.4, 14.2, 7, 1.6, STM["st3"], .1); ext([(-7, 0), (-7, 7), (7, 7), (7, 0)] + [(5.6 * math.cos(a), 5.6 * math.sin(a)) for a in np.linspace(0, math.pi, 14)], 6.6, STM["st3"], loc=(x + 7, y, -18.5), bev=0)
    o = box(riv(235) + 7, 235, -21, 14, 7, 1.6, STM["st3"], .1, (0, 38, 0))
    for x, h in ((-170, 60), (-158, 44)): cyl((x, 420, -26), (x, 420, -26 + h), 3, STM["st2"], r2=2, bev=0)
    grab(bgc, b0); b0 = set(bpy.data.objects); gm = mat("ridge", (92, 82, 54), rough=.95, dirt=.5, nscale=1.6, bump=.5); E = 16.
    def hr(x, y): return E - 1.45 - .055 * (x + 1) ** 2 * (1 if x > -1 else .35) + .16 * fr(x, y, 1.9, 3) + .04 * fr(x, y, .35, 4) - max(0, y - 7) ** 1.5 * .5
    terrain(-9, 9, 2.6, 11, 360, 170, hr, gm); gs = mat("grass", (128, 128, 66), rough=.95, dirt=.2, bump=0); b = bmesh.new(); r = np.random.default_rng(9)
    for i in range(16000):
        x, y = r.uniform(-7, 7), r.uniform(4.2, 8.0)
        if fr(x, y, 1.2, 21, 3) < -.15: continue
        l = r.uniform(.07, .30); z = hr(x, y) - .01; bn = r.uniform(.1, .6) * l; w_ = .004; v = [b.verts.new(p) for p in ((x - w_, y, z), (x + w_, y, z), (x + bn * .3 + w_, y, z + l * .6), (x + bn * .3 - w_, y, z + l * .6), (x + bn, y, z + l))]; b.faces.new(v[:4]); b.faces.new((v[3], v[2], v[4]))
    me = bpy.data.meshes.new("g"); b.to_mesh(me); add(me, gs, smooth=False); fl = mat("flw", (230, 196, 90), rough=.8, dirt=0, bump=0, emit=.15)
    for i in range(70): x, y = r.normal(-3.0, 1.4), r.uniform(5, 7.4); z = hr(x, y); l = r.uniform(.15, .3); cyl((x, y, z), (x + .03, y, z + l), .004, gs, seg=4, bev=0); ball(x + .03, y, z + l, .02, .02, .014, fl)
    # rifle stuck in the ground with a helmet: the watch is over
    x, y = -2.62, 6.3; z = hr(x, y); wd = mat("fwd", (110, 66, 36), rough=.5, dirt=.4); st_ = "gun"; f0 = set(bpy.data.objects)
    cyl((.02, 0, .02), (.62, 0, .02), .014, st_); ext([(-.22, .035), (.42, .025), (.42, -.018), (-.05, -.035), (-.22, -.03)], .05, wd, bev=.008); ext([(-.22, .035), (-.22, -.03), (-.30, -.075), (-.62, -.13), (-.64, .0), (-.34, .02)], .045, wd, bev=.008); box(-.06, 0, .035, .24, .042, .05, st_, .006); tube([(.36, 0, -.02), (.1, .02, -.2), (-.3, .02, -.24), (-.55, 0, -.11)], .009, "leather"); lathe([(.155, -.02), (.17, -.03), (.15, .08), (.09, .145), (0, .16)], "olive", (-.66, 0, -.06), (0, -98, 0), sub=1)
    T = Matrix.Translation((x, y, z + .70)) @ Matrix.Rotation(R(25), 4, "Z") @ Matrix.Rotation(R(82), 4, "Y"); bpy.context.view_layer.update(); [setattr(o, "matrix_world", T @ o.matrix_basis) for o in bpy.data.objects if o not in f0]
    deadtree(-5.0, 7.5, hr(-5., 7.5) - .1, 3.6, 21, mat("post", (84, 66, 50), rough=.9, dirt=.5, nscale=5, bump=.3), .16, .024); grab(fgc, b0)
    bg = shoot("ebg", [bgc], [fgc]); fg = shoot("efg", [fgc], [bgc]); np.savez(f"{TMP}/ending.npz", *bg, *fg); ending_comp()
def ending_comp():
    q = np.load(f"{TMP}/ending.npz"); q = [q[k] for k in q.files]; bg, fg = q[:4], q[4:]; h, w = bg[1].shape; yy, xx = grid(h, w); X, Y = xx / RS, yy / RS; sp = (1130, 372)
    sky = lerp3(Y, [(0, (62, 84, 104)), (160, (112, 124, 128)), (280, (188, 160, 130)), (380, (238, 190, 122)), (440, (246, 206, 144)), (900, (150, 130, 110))]) ** 2.2
    gl = np.exp(-(((X - sp[0]) / 560) ** 2 + ((Y - sp[1]) / 230) ** 2)); r2 = (X - sp[0]) ** 2 + (Y - sp[1]) ** 2; sky = sky * (.6 + .8 * gl)[..., None] + lin(255, 214, 140) * (3.2 * ss(30, 24, r2 ** .5) + .9 * np.exp(-r2 / 9000) + .3 * np.exp(-r2 / 60000))[..., None]
    n = pn(h, w, 260 * RS, 26 * RS, 131, 7); cl = ss(.1, 1.6, n + .3 * (260 - Y) / 260); sky = over(sky, lin(118, 108, 114) * .9 + lin(255, 190, 120) * (.8 * gl * ss(.8, -.6, np.roll(n, int(8 * RS), 0) - .2 * n))[..., None], cl * .7 * ss(430, 330, Y))
    for sd, y0, am, sc, k in ((161, 402, 20, 190, .8), (162, 420, 13, 110, .6)):
        ln = y0 - am * pn(8, w, sc * RS, 3, sd, 7)[4]; a = np.clip((Y - ln[None]) + .5, 0, 1); sky = over(sky, (lin(236, 186, 124) * gl[..., None] + lin(126, 126, 126) * (1 - gl)[..., None]) * k, a)
    img, X, Y = compose(bg, fg, sky, (lin(150, 146, 136), lin(244, 196, 126)), sp, 900., 17, (), .4, .0, low=(-29, 6, .42))
    L = Image.new("L", (w * 2, h * 2)); d = ImageDraw.Draw(L); r = np.random.default_rng(3)
    for _ in range(17): x, y, s = r.normal(690, 90) * RS * 2, r.normal(190, 34) * RS * 2, r.uniform(5, 11) * RS * 2; f = r.uniform(.2, .8); d.line([(x - s, y - s * f), (x - s * .4, y - s * .35 * f - s * .12), (x, y), (x + s * .4, y - s * .35 * f - s * .12), (x + s, y - s * f)], fill=220, width=max(1, int(2.2 * RS * 1.4)), joint="curve")
    img = over(img, np.broadcast_to(lin(38, 36, 38), img.shape), np.asarray(L.resize((w, h), Image.BOX)) / 255.)
    img = np.maximum(img - .012, 0) * np.array([1.04, 1, .95]); img = img ** 1.12 * 1.06
    grade(img * 1.15, 6, .42).save(f"{TMP}/ending.png")
    if not DR: save(Image.open(f"{TMP}/ending.png"), "ending_bg.png")
if __name__ == "__main__":
    for k in [a for a in sys.argv[1:] if a[0] != "-"] or ["menu", "ending"]: globals()[k]()
