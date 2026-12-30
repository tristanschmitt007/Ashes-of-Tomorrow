"""Blender helper for UI icon renders: tiny modelling kit + worn procedural materials (Cycles CPU, 2 threads)."""
import bpy, bmesh, math, os, numpy as np
from mathutils import Vector, Matrix
from scipy import ndimage as ndi
from PIL import Image, ImageDraw
R = math.radians
MATS = {}
def reset(res=224, samples=24):
    bpy.ops.wm.read_factory_settings(use_empty=True); MATS.clear()
    s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.device = "CPU"; s.cycles.samples = samples; s.cycles.use_denoising = True
    s.render.threads_mode = "FIXED"; s.render.threads = 2; s.render.film_transparent = True; s.render.resolution_x = s.render.resolution_y = res
    s.cycles.max_bounces = 4; s.view_settings.view_transform = "Standard"; s.view_settings.look = "None"; s.render.image_settings.color_mode = "RGBA"
    s.render.use_persistent_data = True
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; nt = w.node_tree
    bg = nt.nodes["Background"]; tc = nt.nodes.new("ShaderNodeTexCoord"); gr = nt.nodes.new("ShaderNodeSeparateXYZ"); rp = nt.nodes.new("ShaderNodeValToRGB")
    nt.links.new(tc.outputs["Generated"], gr.inputs[0]); nt.links.new(gr.outputs[2], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0])
    rp.color_ramp.elements[0].color = (.03, .025, .02, 1); rp.color_ramp.elements[1].color = (.75, .75, .72, 1); rp.color_ramp.elements[0].position = .15; bg.inputs[1].default_value = .55
    def sun(rot, e, col, ang=.15):
        l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = col; l.angle = ang; o = bpy.data.objects.new("s", l); s.collection.objects.link(o)
        o.rotation_euler = Vector(rot).to_track_quat("Z", "Y").to_euler()
    sun((-.6, -.75, .9), 4.2, (1, .94, .84)); sun((1, .15, .25), 2.2, (1, .62, .25)); sun((-.2, -1, -.2), .5, (.6, .75, 1))
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; c.ortho_scale = 2.1; o = bpy.data.objects.new("c", c); s.collection.objects.link(o); s.camera = o
    o.location = (0, -10, 0); o.rotation_euler = (R(90), 0, 0)

def mat(name, col, rough=.55, metal=0., wear=None, wearamt=.6, dirt=.5, nscale=6., bump=.15, rust=0., emit=0., alpha=1., trans=0., weave=False, grain=None, col2=None):
    """cached worn material; wear = edge colour, rust = 0..1, grain = wood stretch"""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); MATS[name] = m; m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    P = N["Principled BSDF"]; col = [(c / 255) ** 2.2 for c in col]
    tc = N.new("ShaderNodeTexCoord"); src = tc.outputs["Object"]
    if grain:
        mp = N.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = grain; L.new(src, mp.inputs[0]); src = mp.outputs[0]
    def nz(sc, det=5):
        n = N.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = sc; n.inputs["Detail"].default_value = det; L.new(src, n.inputs["Vector"]); return n.outputs["Fac"]
    def mx(f, a, b, mode="MIX"):
        x = N.new("ShaderNodeMix"); x.data_type = "RGBA"; x.blend_type = mode
        for i, v in ((0, f), (6, a), (7, b)):
            if hasattr(v, "node"): L.new(v, x.inputs[i])
            elif i == 0: x.inputs[0].default_value = v
            else: x.inputs[i].default_value = (*v, 1)
        return x.outputs[2]
    def ramp(v, a, b, x=0, y=1):
        r = N.new("ShaderNodeMapRange"); r.interpolation_type = "SMOOTHSTEP"; L.new(v, r.inputs[0])
        for i, k in enumerate((a, b, x, y)): r.inputs[i + 1].default_value = k
        return r.outputs[0]
    n1 = nz(nscale); n2 = nz(nscale * 4)
    c = mx(ramp(n1, .3, .7), [v * .72 for v in col], [min(v * 1.25, 1) for v in (col2 and [(q / 255) ** 2.2 for q in col2] or col)])
    if dirt: c = mx(ramp(n2, .45, .75, 0, dirt), c, (.022, .015, .010))
    ro = rough
    if rust: 
        rm = ramp(n1, .66 - rust * .3, .72 - rust * .22); rc = mx(ramp(n2, .35, .65), (.06, .02, .008), (.26, .085, .022)); c = mx(rm, c, rc)
    if wear:
        bv = N.new("ShaderNodeBevel"); bv.samples = 4; bv.inputs[0].default_value = .035; ge = N.new("ShaderNodeNewGeometry"); dt = N.new("ShaderNodeVectorMath"); dt.operation = "DOT_PRODUCT"
        L.new(bv.outputs[0], dt.inputs[0]); L.new(ge.outputs["Normal"], dt.inputs[1]); e = ramp(dt.outputs["Value"], .995, .86)
        mu = N.new("ShaderNodeMath"); mu.operation = "MULTIPLY"; L.new(e, mu.inputs[0]); L.new(ramp(n2, .3, .6, .25 * wearamt, wearamt), mu.inputs[1]); c = mx(mu.outputs[0], c, [(v / 255) ** 2.2 for v in wear])
    if weave:
        w = N.new("ShaderNodeTexWave"); w.inputs["Scale"].default_value = 14; w.inputs["Distortion"].default_value = 1.5; L.new(src, w.inputs[0]); c = mx(ramp(w.outputs["Fac"], .2, .8, 0, .25), c, [v * .4 for v in col])
    if hasattr(c, "node"): L.new(c, P.inputs["Base Color"])
    P.inputs["Roughness"].default_value = ro; P.inputs["Metallic"].default_value = metal
    if bump:
        b = N.new("ShaderNodeBump"); b.inputs["Strength"].default_value = bump; b.inputs["Distance"].default_value = .05; L.new(n2, b.inputs["Height"]); L.new(b.outputs[0], P.inputs["Normal"])
    if emit: P.inputs["Emission Color"].default_value = (*col, 1); P.inputs["Emission Strength"].default_value = emit
    if trans: P.inputs["Transmission Weight"].default_value = trans; P.inputs["IOR"].default_value = 1.15
    if alpha < 1: P.inputs["Alpha"].default_value = alpha
    return m
# palette of standard materials ------------------------------------------------
def M(n):
    W = (176, 168, 150)
    T = dict(
        gun=dict(col=(92, 94, 98), rough=.42, metal=.55, wear=W, rust=.18), gunl=dict(col=(120, 120, 118), rough=.38, metal=.6, wear=(215, 208, 190), rust=.2),
        steel=dict(col=(168, 166, 158), rough=.32, metal=.75, wear=(235, 230, 215), rust=.35), rusty=dict(col=(128, 104, 84), rough=.7, metal=.3, wear=W, rust=.85),
        dark=dict(col=(56, 55, 53), rough=.6, wear=(130, 124, 112), wearamt=.5), rubber=dict(col=(40, 40, 40), rough=.75, wear=(100, 96, 90), wearamt=.4),
        wood=dict(col=(134, 84, 46), rough=.55, grain=(1.5, 6, 9), wear=(190, 140, 90), nscale=2.5), woodd=dict(col=(92, 56, 34), rough=.55, grain=(1.5, 6, 9), wear=(150, 104, 66), nscale=2.5),
        plank=dict(col=(156, 116, 74), rough=.8, grain=(1, 6, 12), wear=(200, 164, 116), nscale=2.),
        olive=dict(col=(96, 102, 62), rough=.6, wear=W, rust=.25), oliv2=dict(col=(82, 86, 58), rough=.85, dirt=.4, weave=True), red=dict(col=(160, 40, 28), rough=.5, wear=(190, 170, 150), rust=.2),
        yellow=dict(col=(206, 150, 44), rough=.5, wear=(110, 100, 84), rust=.2), white=dict(col=(212, 204, 184), rough=.6, wear=(130, 110, 86), dirt=.35), cream=dict(col=(214, 192, 146), rough=.8, dirt=.35),
        brass=dict(col=(206, 156, 72), rough=.32, metal=.75, wear=(245, 215, 140), dirt=.4), copper=dict(col=(196, 104, 60), rough=.35, metal=.75, wear=(240, 170, 120), dirt=.4),
        leather=dict(col=(124, 78, 44), rough=.55, wear=(180, 128, 80), nscale=5, bump=.3), leatherd=dict(col=(70, 46, 32), rough=.5, wear=(126, 88, 58), nscale=5, bump=.3),
        cloth=dict(col=(140, 126, 98), rough=.95, weave=True), clothd=dict(col=(84, 76, 66), rough=.95, weave=True), clothb=dict(col=(72, 84, 92), rough=.95, weave=True), burg=dict(col=(108, 44, 38), rough=.95, weave=True),
        hazy=dict(col=(208, 160, 52), rough=.5, dirt=.45, wear=(150, 110, 50)), gauze=dict(col=(222, 210, 184), rough=.95, weave=True, dirt=.25),
        green=dict(col=(70, 124, 60), rough=.45, wear=(170, 170, 140), dirt=.4), blue=dict(col=(62, 98, 128), rough=.45, wear=(170, 170, 160), dirt=.4), pcb=dict(col=(38, 96, 60), rough=.45, wear=(150, 160, 110), dirt=.3),
        glowg=dict(col=(140, 255, 70), emit=2.2, dirt=0, bump=0), glowa=dict(col=(255, 170, 50), emit=2.5, dirt=0, bump=0), glowb=dict(col=(120, 200, 255), emit=2.5, dirt=0, bump=0), glowr=dict(col=(255, 60, 30), emit=2., dirt=0, bump=0),
        glass=dict(col=(170, 190, 170), rough=.08, alpha=.38, dirt=.2, bump=0), glassg=dict(col=(70, 130, 60), rough=.08, alpha=.78, dirt=.3, bump=0), glassb=dict(col=(120, 70, 30), rough=.08, alpha=.85, dirt=.3, bump=0),
        water=dict(col=(110, 170, 200), rough=.05, alpha=.75, dirt=0, bump=0), mudw=dict(col=(122, 104, 54), rough=.1, alpha=.92, dirt=.4, bump=0),
        meat=dict(col=(168, 54, 44), col2=(206, 110, 90), rough=.35, nscale=4, dirt=.2), fat=dict(col=(232, 204, 168), rough=.45, dirt=.1), meatd=dict(col=(104, 48, 30), rough=.6, nscale=9, dirt=.5, wear=(160, 90, 54)),
        bread=dict(col=(184, 122, 62), col2=(214, 160, 92), rough=.85, nscale=3, dirt=.2), breadi=dict(col=(224, 190, 132), rough=.9, nscale=12, dirt=.25), bone=dict(col=(220, 206, 170), rough=.55, dirt=.4, wear=(240, 230, 205)),
        chit=dict(col=(94, 62, 36), col2=(130, 96, 44), rough=.25, dirt=.3, wear=(190, 150, 80)), flesh=dict(col=(150, 88, 96), col2=(120, 130, 70), rough=.25, dirt=.2, nscale=5), paper=dict(col=(216, 196, 150), rough=.9, dirt=.25, nscale=3),
        ink=dict(col=(48, 38, 30), rough=.9, dirt=0), cap=dict(col=(170, 76, 48), col2=(200, 120, 70), rough=.5, dirt=.2), soup=dict(col=(190, 104, 40), rough=.2, dirt=.2), coffee=dict(col=(44, 24, 14), rough=.12, dirt=0),
        skin=dict(col=(196, 150, 110), rough=.6), tape=dict(col=(150, 152, 150), rough=.35, metal=.3, dirt=.35), powd=dict(col=(70, 70, 72), rough=1, nscale=20, bump=.8), pink=dict(col=(190, 120, 110), rough=.5))
    return mat(n, **T[n])
def add(me, mt, loc=(0, 0, 0), rot=(0, 0, 0), smooth=True, bev=0., sub=0):
    if isinstance(mt, str): mt = M(mt)
    o = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(o); me.materials.append(mt); o.location = loc; o.rotation_euler = [R(a) for a in rot]
    if smooth: me.shade_smooth()
    if bev: b = o.modifiers.new("b", "BEVEL"); b.width = bev; b.segments = 2; b.limit_method = "ANGLE"; b.angle_limit = R(35); b.harden_normals = False
    if sub: s = o.modifiers.new("s", "SUBSURF"); s.levels = s.render_levels = sub
    if smooth and (bev or not sub): 
        me.set_sharp_from_angle(angle=R(40))
    return o
def box(x, y, z, sx, sy, sz, m, bev=.02, rot=(0, 0, 0)):
    b = bmesh.new(); bmesh.ops.create_cube(b, size=1); bmesh.ops.scale(b, vec=(sx, sy, sz), verts=b.verts); me = bpy.data.meshes.new("m"); b.to_mesh(me); return add(me, m, (x, y, z), rot, bev=bev)
def cyl(p0, p1, r, m, r2=None, seg=24, bev=.012):
    p0, p1 = Vector(p0), Vector(p1); d = p1 - p0; b = bmesh.new(); bmesh.ops.create_cone(b, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
    me = bpy.data.meshes.new("m"); b.to_mesh(me); o = add(me, m, (p0 + p1) / 2, bev=bev); o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); return o
def cx(x0, x1, z, r, m, y=0, r2=None, seg=24): return cyl((x0, y, z), (x1, y, z), r, m, r2, seg)
def ext(pts, d, m, y=0., bev=.015, loc=(0, 0, 0), rot=(0, 0, 0)):
    """polygon in XZ extruded along Y (thickness d, centred at y)"""
    b = bmesh.new(); f = b.faces.new([b.verts.new((p[0], y - d / 2, p[1])) for p in pts]); g = bmesh.ops.extrude_face_region(b, geom=[f])
    bmesh.ops.translate(b, vec=(0, d, 0), verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)]); bmesh.ops.recalc_face_normals(b, faces=b.faces); bmesh.ops.triangulate(b, faces=[q for q in b.faces if len(q.verts) > 4])
    me = bpy.data.meshes.new("m"); b.to_mesh(me); return add(me, m, loc, rot, bev=bev)
def lathe(prof, m, loc=(0, 0, 0), rot=(0, 0, 0), seg=40, sub=0, wob=0.):
    """profile [(r,z)..] around Z"""
    b = bmesh.new(); rng = np.random.default_rng(3); rings = []
    for r, z in prof: rings.append([b.verts.new((max(r, 1e-4) * math.cos(a) * (1 + wob * math.sin(3 * a + z * 5)), max(r, 1e-4) * math.sin(a), z)) for a in np.linspace(0, 2 * math.pi, seg, endpoint=False)])
    for p, q in zip(rings, rings[1:]):
        for i in range(seg): b.faces.new((p[i], p[(i + 1) % seg], q[(i + 1) % seg], q[i]))
    bmesh.ops.recalc_face_normals(b, faces=b.faces); me = bpy.data.meshes.new("m"); b.to_mesh(me); return add(me, m, loc, rot, sub=sub)
def tube(pts, r, m, cyc=False, smooth=True):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 4; c.use_fill_caps = True; c.resolution_u = 8
    s = c.splines.new("NURBS" if smooth else "POLY"); s.points.add(len(pts) - 1)
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    s.use_cyclic_u = cyc
    if smooth: s.use_endpoint_u = True; s.order_u = 3
    o = bpy.data.objects.new("t", c); bpy.context.scene.collection.objects.link(o); c.materials.append(M(m) if isinstance(m, str) else m); return o
def ball(x, y, z, sx, sy, sz, m, nz=0., f=3., seed=0, rot=(0, 0, 0)):
    b = bmesh.new(); bmesh.ops.create_icosphere(b, subdivisions=5 if nz else 4, radius=1)
    if nz:
        from mathutils import noise
        for v in b.verts: v.co *= 1 + nz * noise.fractal(v.co * f * .5 + Vector((seed * 7.3, 0, 0)), 1, 2, 4)
    bmesh.ops.scale(b, vec=(sx, sy, sz), verts=b.verts); me = bpy.data.meshes.new("m"); b.to_mesh(me); return add(me, m, (x, y, z), rot)
def puff(polys, m, d=.25, holes=(), folds=.0, fs=(5, 9), n=150, y=0., seed=1, p=.5, w=.35, lines=(), lw=.02, ld=.03, ext_=1.05):
    """inflated cloth-like relief from 2D polygon(s) in XZ; lines = seams pressed in"""
    im = Image.new("L", (n * 4, n * 4)); dr = ImageDraw.Draw(im); T = lambda q: [((a + ext_) / (2 * ext_) * n * 4, (ext_ - b) / (2 * ext_) * n * 4) for a, b in q]
    for q in polys: dr.polygon(T(q), fill=255)
    for q in holes: dr.polygon(T(q), fill=0)
    a = np.asarray(im.resize((n, n), Image.BOX)) / 255.; a = ndi.gaussian_filter(a, .8); ins = a > .5
    dt = ndi.distance_transform_edt(ins) * 2 * ext_ / n; hh = d * np.clip(dt / w, 0, 1) ** p if p else d * ins
    hh = ndi.gaussian_filter(hh, 1.)
    rng = np.random.default_rng(seed); f1 = ndi.gaussian_filter(rng.standard_normal((n, n)), (fs[1], fs[0])); hh += folds * f1 / f1.std() * np.clip(dt / .08, 0, 1)
    if lines:
        li = Image.new("L", (n * 4, n * 4)); ld_ = ImageDraw.Draw(li)
        for q in lines: ld_.line(T(q), fill=255, width=int(lw / (2 * ext_) * n * 4 * 1.0) + 1, joint="curve")
        hh -= ld * ndi.gaussian_filter(np.asarray(li.resize((n, n), Image.BOX)) / 255., .8)
    b = bmesh.new(); xs = np.linspace(-ext_, ext_, n, endpoint=False) + ext_ / n; V = {}
    for i, j in zip(*np.nonzero(ins)): V[i, j] = b.verts.new((xs[j], y - hh[i, j], -xs[i]))
    for (i, j), v in V.items():
        q = [V.get((i, j)), V.get((i + 1, j)), V.get((i + 1, j + 1)), V.get((i, j + 1))]
        k = [t for t in q if t]
        if len(k) >= 3: b.faces.new(k)
    g = bmesh.ops.extrude_edge_only(b, edges=[e for e in b.edges if e.is_boundary]); 
    for v in g["geom"]:
        if isinstance(v, bmesh.types.BMVert): v.co.y = y + .06
    bmesh.ops.smooth_vert(b, verts=[v for v in b.verts], factor=.5, use_axis_x=True, use_axis_y=False, use_axis_z=True); bmesh.ops.recalc_face_normals(b, faces=b.faces)
    me = bpy.data.meshes.new("m"); b.to_mesh(me); o = add(me, m); me.shade_smooth(); return o
def finish(rot=0, tilt=(18, -14), scale=1., fit=.93, thick=1.):
    """pose the model: tilt towards camera, roll in the image plane, fit to frame"""
    bpy.context.view_layer.update(); obs = [o for o in bpy.context.scene.objects if o.type in ("MESH", "CURVE")]
    T = Matrix.Rotation(R(-rot), 4, "Y") @ Matrix.Rotation(R(tilt[0]), 4, "X") @ Matrix.Rotation(R(tilt[1]), 4, "Z") @ Matrix.Diagonal((1, thick, thick, 1))
    for o in obs: o.matrix_world = T @ o.matrix_world
    dg = bpy.context.evaluated_depsgraph_get(); dg.update(); P = []
    for o in obs:
        e = o.evaluated_get(dg); me = e.to_mesh(); a = np.empty(len(me.vertices) * 3); me.vertices.foreach_get("co", a); mw = np.array(o.matrix_world); P.append(a.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3]); e.to_mesh_clear()
    P = np.vstack(P); lo, hi = P.min(0), P.max(0); c = bpy.context.scene.camera
    c.location = ((lo[0] + hi[0]) / 2, -20, (lo[2] + hi[2]) / 2); c.data.ortho_scale = max(hi[0] - lo[0], hi[2] - lo[2]) / fit / scale
def render(path): 
    bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
def post(src, dst, size=64, con=1.12, outline=.75):
    """downsample, crisp, dark contour + soft shadow for a clear silhouette"""
    a = np.asarray(Image.open(src).convert("RGBA")).astype(float) / 255; H = a.shape[0]; k = H / size
    al = np.clip(a[..., 3], 0, 1); p = a[..., :3] * al[..., None]
    def dn(x): return np.asarray(Image.fromarray(x.astype(np.float32)).resize((size, size), Image.LANCZOS))
    A = np.clip(dn(al), 0, 1); c = np.dstack([dn(p[..., i]) for i in range(3)]); c = c / np.maximum(A, 1e-3)[..., None]
    b = np.dstack([ndi.gaussian_filter(c[..., i] * A, 1) / np.maximum(ndi.gaussian_filter(A, 1), 1e-3) for i in range(3)]); c = np.clip(c + .55 * (c - b), 0, 1)
    c = np.clip((c - .5) * con + .5 + .03, 0, 1)
    o = np.clip(ndi.gaussian_filter(A, .8) * 1.9, 0, 1) * outline; sh = np.roll(ndi.gaussian_filter(A, 1.8), (2, 1), (0, 1)) * .5; bk = np.maximum(o, sh)
    F = A + bk * (1 - A); c = (c * A[..., None] + np.array([.045, .032, .022]) * (bk * (1 - A))[..., None]) / np.maximum(F, 1e-3)[..., None]
    Image.fromarray((np.dstack([c, F]) * 255 + .5).clip(0, 255).astype(np.uint8), "RGBA").save(dst)
