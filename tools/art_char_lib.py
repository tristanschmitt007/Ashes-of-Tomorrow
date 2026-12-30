"""Ashes of Tomorrow character art: SDF modelling, skinning, Cycles rendering helpers.

Models are signed distance fields made of organic primitives, meshed with surface nets in numpy.
Each primitive belongs to a bone, so skin weights, colours and materials come from the primitives.
Local character space: +x forward, +y left, +z up, metres.
"""
import math, os, zlib
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter
from PIL import Image

A = np.array
PX = 67.882

def srgb(h):
    if isinstance(h, str):
        h = h.lstrip('#'); c = A([int(h[i:i+2], 16) / 255 for i in (0, 2, 4)])
    else: c = A(h, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)

# ---------------------------------------------------------------- noise
_lat = np.random.default_rng(7).random((32, 32, 32)).astype(np.float32)
def noise(P, f=1.0, seed=0):
    """Smooth value noise 0..1; f = frequency per metre (scalar or per-axis)."""
    Q = (P * f + seed * 3.717).T
    fl = np.floor(Q); fr = Q - fl; fr = fr * fr * (3 - 2 * fr)
    return map_coordinates(_lat, fl + fr, order=1, mode='grid-wrap')
def fbm(P, f=1.0, seed=0, o=3):
    r = 0; a = .5; s = 0
    for i in range(o):
        r = r + a * noise(P, A(f) * 2.03 ** i, seed + i * 5); s += a; a *= .5
    return r / s

# ---------------------------------------------------------------- primitives
class Prim:
    def __init__(s, fn, lo, hi, bone, col='#888888', rough=.8, metal=0., emi=0., k=.02, sub=False, wfn=None, tag='', rigid=False):
        s.fn, s.lo, s.hi, s.bone, s.k, s.sub, s.wfn, s.tag, s.rigid = fn, A(lo, float), A(hi, float), bone, k, sub, wfn, tag, rigid
        s.col, s.rough, s.metal, s.emi = srgb(col), rough, metal, emi

def _unit(v): v = A(v, float); return v / (np.linalg.norm(v) + 1e-12)
def frame(d, up):
    """columns: d, side, up-ish"""
    d = _unit(d); u = A(up, float); u = u - d * (u @ d)
    if np.linalg.norm(u) < 1e-5:
        u = A([1., 0, 0]) - d * d[0]
        if np.linalg.norm(u) < 1e-5: u = A([0, 1., 0])
    u = _unit(u); return np.stack([d, np.cross(u, d), u], 1)

def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    if axis == 'x': return A([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == 'y': return A([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return A([[c, -s, 0], [s, c, 0], [0, 0, 1.]])
def euler(yaw=0, pitch=0, roll=0):
    """pitch>0 = lean forward/down, roll>0 = lean to right side, yaw>0 = turn left"""
    return rot('z', yaw) @ rot('y', pitch) @ rot('x', roll)

def cap(a, b, ra, rb=None, bone='', **kw):
    a, b = A(a, float), A(b, float); rb = ra if rb is None else rb; ab = b - a; L2 = ab @ ab + 1e-12; r = max(ra, rb)
    def fn(P):
        t = np.clip((P - a) @ ab / L2, 0, 1)
        return np.linalg.norm(P - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)
    return Prim(fn, np.minimum(a, b) - r, np.maximum(a, b) + r, bone, **kw)

def ell(c, r, bone='', R=None, **kw):
    c = A(c, float); r = A(r if np.ndim(r) else [r] * 3, float); R = np.eye(3) if R is None else R
    def fn(P):
        q = (P - c) @ R; k0 = np.linalg.norm(q / r, axis=1); k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1) / (k1 + 1e-9)
    m = r.max() if R is not None else r
    return Prim(fn, c - m, c + m, bone, **kw)

def box(c, h, rd=.01, bone='', R=None, **kw):
    c = A(c, float); h = A(h, float); R = np.eye(3) if R is None else R
    def fn(P):
        q = np.abs((P - c) @ R) - (h - rd)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - rd
    ex = np.abs(R) @ h
    return Prim(fn, c - ex, c + ex, bone, **kw)

def cyl(a, b, r, rd=.004, bone='', **kw):
    a, b = A(a, float), A(b, float); d = b - a; L = np.linalg.norm(d); d = d / L
    def fn(P):
        t = (P - a) @ d; rad = np.linalg.norm(P - a - t[:, None] * d, axis=1)
        q0 = rad - r + rd; q1 = np.abs(t - L / 2) - L / 2 + rd
        return np.hypot(np.maximum(q0, 0), np.maximum(q1, 0)) + np.minimum(np.maximum(q0, q1), 0) - rd
    return Prim(fn, np.minimum(a, b) - r, np.maximum(a, b) + r, bone, **kw)

def torus(c, R0, r, axis=(0, 0, 1), bone='', sx=1., **kw):
    c = A(c, float); F = frame(axis, (1, 0, 0))
    def fn(P):
        q = (P - c) @ F; rad = np.hypot(q[:, 1], q[:, 2] / sx)
        return np.hypot(rad - R0, q[:, 0]) - r
    m = R0 * max(1, sx) + r
    return Prim(fn, c - m, c + m, bone, **kw)

def loft(a, b, secs, bone='', front=(1, 0, 0), e=2.2, inf=0., rd=.01, **kw):
    """Tube from a to b. secs: (t, r_front, r_side[, off_front, off_side]). inf inflates."""
    a, b = A(a, float), A(b, float); d = b - a; L = np.linalg.norm(d); F = frame(d, front)
    S = A([list(s) + [0] * (5 - len(s)) for s in secs], float); T = np.linspace(0, 1, 65)
    from scipy.interpolate import PchipInterpolator
    tab = PchipInterpolator(S[:, 0], S[:, 1:])(T) if len(S) > 2 else np.stack([np.interp(T, S[:, 0], S[:, i]) for i in range(1, 5)], 1)
    tab[:, :2] += inf
    def fn(P):
        q = (P - a) @ F; t = q[:, 0] / L; tc = np.clip(t, 0, 1)
        rf, rs, of, os_ = (np.interp(tc, T, tab[:, i]) for i in range(4))
        x = np.abs(q[:, 2] - of) / rf; y = np.abs(q[:, 1] * 1 - os_) / rs
        n = (x ** e + y ** e) ** (1 / e)
        # distance scale: local radius in that direction
        ex = np.hypot(q[:, 2] - of, q[:, 1] - os_)
        d2 = np.where(n > 1e-4, ex * (1 - 1 / np.maximum(n, 1e-4)), -np.minimum(rf, rs)) + rd
        dz = np.maximum(-t, t - 1) * L + rd
        return np.hypot(np.maximum(d2, 0), np.maximum(dz, 0)) + np.minimum(np.maximum(d2, dz), 0) - rd
    m = tab[:, :2].max() + np.abs(tab[:, 2:]).max()
    return Prim(fn, np.minimum(a, b) - m, np.maximum(a, b) + m, bone, **kw)

def band(parent, t, n, c, w, **kw):
    """Strip of width 2w wrapped around parent, thickness t, around plane n.p=c."""
    n = _unit(n); ps = parent if isinstance(parent, (list, tuple)) else [parent]
    def fn(P):
        d = ps[0].fn(P)
        for q in ps[1:]: d = smin(d, q.fn(P), .03)
        return np.maximum(d - t, np.abs(P @ n - c) - w)
    lo = np.min([p.lo for p in ps], 0) - t; hi = np.max([p.hi for p in ps], 0) + t
    kw.setdefault('bone', ps[0].bone); kw.setdefault('wfn', ps[0].wfn)
    return Prim(fn, lo, hi, **kw)

def shell(parent, t, clip, **kw):
    """Plate: parent inflated by t, intersected with another primitive."""
    ps = parent if isinstance(parent, (list, tuple)) else [parent]
    def fn(P):
        d = ps[0].fn(P)
        for q in ps[1:]: d = smin(d, q.fn(P), .03)
        return np.maximum(d - t, clip.fn(P))
    kw.setdefault('bone', ps[0].bone)
    return Prim(fn, clip.lo, clip.hi, **kw)

def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25

# ---------------------------------------------------------------- meshing
class Geo:
    """V rest verts, F quads, col, mat(rough,metal,emi), W idx/weights"""
    def __init__(s, V, F, col, mat, bones, W):
        s.V, s.F, s.col, s.mat, s.bones, s.W = V, F, col, mat, bones, W

def surface_nets(F, org, h):
    s = F < 0
    c = np.zeros(tuple(n - 1 for n in F.shape), np.uint8)
    sl = lambda o, n: slice(o, n - 1 + o)
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    X, Y, Z = F.shape
    for i, j, k in corners: c += s[sl(i, X), sl(j, Y), sl(k, Z)]
    act = (c > 0) & (c < 8)
    I = np.argwhere(act)
    if len(I) == 0: return np.zeros((0, 3)), np.zeros((0, 4), int)
    idx = np.full(act.shape, -1, np.int64); idx[act] = np.arange(len(I))
    v = {o: F[I[:, 0] + o[0], I[:, 1] + o[1], I[:, 2] + o[2]] for o in corners}
    acc = np.zeros((len(I), 3)); cnt = np.zeros(len(I))
    for o in corners:
        for ax in range(3):
            if o[ax]: continue
            o2 = list(o); o2[ax] = 1; o2 = tuple(o2)
            a, b = v[o], v[o2]; m = (a < 0) != (b < 0)
            t = np.where(m, a / np.where(m, a - b, 1), 0)
            p = np.tile(A(o, float), (len(I), 1)); p[:, ax] += t
            acc[m] += p[m]; cnt[m] += 1
    V = (I + acc / cnt[:, None]) * h + org
    quads = []
    for ax in range(3):
        a1, a2 = (ax + 1) % 3, (ax + 2) % 3
        s0 = np.moveaxis(s, (ax, a1, a2), (0, 1, 2)); id0 = np.moveaxis(idx, (ax, a1, a2), (0, 1, 2))
        cr = s0[:-1, 1:-1, 1:-1] != s0[1:, 1:-1, 1:-1]
        E = np.argwhere(cr); i, j, k = E[:, 0], E[:, 1] + 1, E[:, 2] + 1
        q = np.stack([id0[i, j - 1, k - 1], id0[i, j, k - 1], id0[i, j, k], id0[i, j - 1, k]], 1)
        fl = ~s0[i, j, k]
        q[fl] = q[fl][:, ::-1]; quads.append(q)
    return V, np.concatenate(quads)

def mesh_normals(V, F):
    n = np.cross(V[F[:, 2]] - V[F[:, 0]], V[F[:, 3]] - V[F[:, 1]]); N = np.zeros_like(V)
    for i in range(4):
        for a in range(3): N[:, a] += np.bincount(F[:, i], n[:, a], len(V))
    return N / (np.linalg.norm(N, axis=1, keepdims=True) + 1e-12)

def curvature(V, F, N, it=2):
    """>0 convex edge, <0 cavity (metres, roughly)"""
    S = np.zeros_like(V); c = np.zeros(len(V))
    for i in range(4):
        j = (i + 1) % 4
        for a in range(3):
            S[:, a] += np.bincount(F[:, i], V[F[:, j], a], len(V)) + np.bincount(F[:, j], V[F[:, i], a], len(V))
        c += np.bincount(F[:, i], minlength=len(V)) + np.bincount(F[:, j], minlength=len(V))
    k = ((V - S / c[:, None]) * N).sum(1)
    for _ in range(it):
        s = np.zeros(len(V))
        for i in range(4):
            j = (i + 1) % 4
            s += np.bincount(F[:, i], k[F[:, j]], len(V)) + np.bincount(F[:, j], k[F[:, i]], len(V))
        k = .5 * k + .5 * s / c
    return k

VK = [1.]   # global voxel scale (portraits use finer meshes)
def group(prims, vox=.011, disp=None, paint=None, tau=.012, wear=.25, dirt=.35, seed=1, cav=1., dirt_z=.55):
    """Mesh one blended group of primitives."""
    vox = vox * VK[0]
    add = [p for p in prims if not p.sub]; m = .035
    lo = np.min([p.lo for p in add], 0) - m; hi = np.max([p.hi for p in add], 0) + m
    n = np.ceil((hi - lo) / vox).astype(int) + 1
    F = np.full(n, .5, np.float32); ax = [lo[i] + np.arange(n[i]) * vox for i in range(3)]
    def region(p, pad):
        i0 = np.clip(np.floor((p.lo - pad - lo) / vox).astype(int), 0, n - 1); i1 = np.clip(np.ceil((p.hi + pad - lo) / vox).astype(int) + 1, 1, n)
        return tuple(slice(a, b) for a, b in zip(i0, i1))
    def pts(sl):
        g = np.meshgrid(*[ax[i][sl[i]] for i in range(3)], indexing='ij'); return np.stack([x.ravel() for x in g], 1)
    for p in add:
        sl = region(p, p.k + .02)
        if any(s.stop <= s.start for s in sl): continue
        d = p.fn(pts(sl)).reshape(F[sl].shape).astype(np.float32); F[sl] = smin(F[sl], d, max(p.k, 1e-4))
    for p in prims:
        if not p.sub: continue
        sl = region(p, p.k * 2 + .03)
        if any(s.stop <= s.start for s in sl): continue
        d = p.fn(pts(sl)).reshape(F[sl].shape).astype(np.float32); F[sl] = -smin(-F[sl], d, max(p.k, 1e-4))
    if disp is not None:
        near = np.argwhere(np.abs(F) < .05); P = lo + near * vox
        F[tuple(near.T)] += disp(P).astype(np.float32)
    F[0] = F[-1] = .5; F[:, 0] = F[:, -1] = .5; F[:, :, 0] = F[:, :, -1] = .5
    V, Q = surface_nets(F, lo, vox)
    N = mesh_normals(V, Q); cur = np.clip(curvature(V, Q, N) / vox, -.6, .6)
    D = np.full((len(add), len(V)), 9.)
    for i, p in enumerate(add):
        ok = ((V > p.lo - .1) & (V < p.hi + .1)).all(1)
        if ok.any(): D[i, ok] = p.fn(V[ok])
    best = D.argmin(0)
    col = A([p.col for p in add])[best]; mat = A([[p.rough, p.metal, p.emi] for p in add])[best]
    # weights
    bones = []; 
    for p in add:
        for b in (p.wfn(V[:1]).keys() if p.wfn else [p.bone]):
            if b not in bones: bones.append(b)
    W = np.zeros((len(V), len(bones))); E = np.exp(-np.clip(D - D.min(0), 0, .3) / tau)
    rg = A([p.rigid for p in add])[best]
    E[:, rg] = 0; E[best[rg], np.nonzero(rg)[0]] = 1
    for i, p in enumerate(add):
        if p.wfn:
            for b, w in p.wfn(V).items(): W[:, bones.index(b)] += E[i] * w
        else: W[:, bones.index(p.bone)] += E[i]
    W /= W.sum(1, keepdims=True)
    # weathering
    st = dict(P=V, N=N, cur=cur, col=col, mat=mat, best=best, prims=add, tags=A([p.tag for p in add])[best])
    if paint: paint(st)
    col, mat = st['col'], st['mat']; em = mat[:, 2] > 0
    n1 = fbm(V, 7, seed); n2 = noise(V, 38, seed + 3); n3 = noise(V, 90, seed + 9)
    f = 1 + wear * 1.3 * (n1 - .5) + wear * .5 * (n2 - .5) + wear * .35 * (n3 - .5)
    f *= np.where(cur > 0, 1 + 1.1 * cur * (1 + mat[:, 1]), 1 + 1.5 * cav * cur)
    dz = np.clip((dirt_z - V[:, 2]) / max(dirt_z, 1e-3), 0, 1) * dirt * np.clip(n1 * 2.2 - .3, 0, 1.3) + dirt * .55 * np.clip(n1 * 2.4 - 1.25, 0, 1)
    dz = np.clip(dz, 0, .85)[:, None]
    c2 = np.clip(col * f[:, None], 0, 1); c2 = c2 * (1 - dz) + srgb('#5b4a37') * dz * .8
    st['col'] = np.where(em[:, None], col, c2)
    mat[:, 0] = np.clip(mat[:, 0] + .25 * (n1 - .5) + dz[:, 0] * .4, .15, 1); mat[:, 1] *= 1 - dz[:, 0]
    return Geo(V, Q, st['col'], mat, bones, W)

def merge(gs, bones):
    """Merge Geo list to one with common bone index. returns Geo with W=(idx4, w4)"""
    V, F, C, M, WI, WW = [], [], [], [], [], []; o = 0
    for g in gs:
        if len(g.V) == 0: continue
        full = np.zeros((len(g.V), len(bones)), np.float32)
        for i, b in enumerate(g.bones): full[:, bones.index(b)] += g.W[:, i]
        k = min(4, len(bones)); ii = np.argsort(-full, 1)[:, :k]; ww = np.take_along_axis(full, ii, 1); ww /= ww.sum(1, keepdims=True)
        V.append(g.V); F.append(g.F + o); C.append(g.col); M.append(g.mat); WI.append(ii); WW.append(ww); o += len(g.V)
    return Geo(np.concatenate(V), np.concatenate(F), np.concatenate(C), np.concatenate(M), bones, (np.concatenate(WI), np.concatenate(WW)))

def skin(g, rest, pose):
    """rest: {bone: origin}; pose: {bone: (R, origin)}"""
    R = np.stack([pose[b][0] for b in g.bones]); T = np.stack([A(pose[b][1]) - pose[b][0] @ A(rest[b]) for b in g.bones])
    I, W = g.W; out = np.zeros_like(g.V)
    for j in range(I.shape[1]):
        w = W[:, j]; m = w > 1e-3; i = I[m, j]
        out[m] += w[m, None] * (np.einsum('nij,nj->ni', R[i], g.V[m]) + T[i])
    return out

# ---------------------------------------------------------------- blender
TMP = '/dev/shm/aot_char_%d' % os.getpid()
class Stage:
    def __init__(s, size=144, anchor=(72, 112), ss=2, samples=8, threads=1, ground=True, cam=None, slots=1, pad=0):
        import bpy; s.bpy = bpy; s.size, s.anchor, s.ss, s.slots, s.pad = size, anchor, ss, slots, pad
        bpy.ops.wm.read_factory_settings(use_empty=True); sc = s.sc = bpy.context.scene
        r = sc.render; r.engine = 'CYCLES'; c = sc.cycles; c.device = 'CPU'; c.samples = samples
        c.use_adaptive_sampling = False; c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'
        try: c.denoising_input_passes = 'RGB_ALBEDO_NORMAL'; c.denoising_prefilter = 'FAST'
        except Exception: pass
        c.max_bounces = 3; c.diffuse_bounces = 2; c.glossy_bounces = 2; c.transparent_max_bounces = 4; c.caustics_reflective = c.caustics_refractive = False
        r.use_persistent_data = True; r.threads_mode = 'FIXED'; r.threads = threads; r.film_transparent = True
        r.resolution_x = (size + 2 * pad) * slots * ss; r.resolution_y = (size + 2 * pad) * ss; r.resolution_percentage = 100
        r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'; r.image_settings.color_depth = '8'; r.image_settings.compression = 0
        sc.view_settings.view_transform = 'Standard'; c.pixel_filter_type = 'BLACKMAN_HARRIS'; c.filter_width = 1.2
        cam_d = bpy.data.cameras.new('c'); co = s.cam = bpy.data.objects.new('c', cam_d); sc.collection.objects.link(co); sc.camera = co
        if cam is None:
            cam_d.type = 'ORTHO'; cam_d.ortho_scale = (size + 2 * pad) * slots / PX; cam_d.clip_end = 120; cam_d.sensor_fit = 'HORIZONTAL'
            from mathutils import Euler
            e = Euler((math.radians(60), 0, math.radians(45))); M = A(e.to_matrix()); s.M = M
            co.rotation_euler = e; co.location = M[:, 2] * 15 + M[:, 1] * (anchor[1] - size / 2) / PX - M[:, 0] * (anchor[0] - size / 2) / PX
            to = _unit(M @ A([-.62, .60, .55])); s.sun(to, 3.4, (1, .965, .9), 5)
            rim = _unit(M @ A([.8, .35, -.55])); s.sun(rim, 1.1, (.8, .88, 1), 20)
            w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
            w.node_tree.nodes['Background'].inputs[0].default_value = (.62, .66, .72, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
            if ground:
                me = bpy.data.meshes.new('g'); me.from_pydata([(-60, -60, 0), (60, -60, 0), (60, 60, 0), (-60, 60, 0)], [], [(0, 1, 2, 3)])
                g = bpy.data.objects.new('g', me); sc.collection.objects.link(g); g.visible_camera = False
                m = bpy.data.materials.new('g'); m.use_nodes = True; m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.12, .1, .08, 1)
                me.materials.append(m)
        s.mat = s._material(); s.objs = {}
        os.makedirs(TMP, exist_ok=True)
    def sun(s, to, e, col, ang):
        from mathutils import Vector
        l = s.bpy.data.lights.new('s', 'SUN'); l.energy = e; l.color = col; l.angle = math.radians(ang)
        o = s.bpy.data.objects.new('s', l); o.rotation_euler = Vector(to).to_track_quat('Z', 'Y').to_euler(); s.sc.collection.objects.link(o); return o
    def _material(s, bump=.25, bf=55, sss=0):
        m = s.bpy.data.materials.new('m'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; L = t.links.new
        def at(n): a = t.nodes.new('ShaderNodeAttribute'); a.attribute_name = n; return a
        c, k, p = at('col'), at('mat'), at('rest'); sp = t.nodes.new('ShaderNodeSeparateXYZ'); L(k.outputs['Vector'], sp.inputs[0])
        L(c.outputs['Color'], b.inputs['Base Color']); L(sp.outputs[0], b.inputs['Roughness']); L(sp.outputs[1], b.inputs['Metallic'])
        L(c.outputs['Color'], b.inputs['Emission Color']); L(sp.outputs[2], b.inputs['Emission Strength'])
        b.inputs['Specular IOR Level'].default_value = .3
        nz = t.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = bf; nz.inputs['Detail'].default_value = 3; L(p.outputs['Vector'], nz.inputs['Vector'])
        bp = t.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump; bp.inputs['Distance'].default_value = .02
        L(nz.outputs[0], bp.inputs['Height']); L(bp.outputs[0], b.inputs['Normal']); return m
    def add(s, name, g, holdout=False, mat=None, rest=None):
        me = s.bpy.data.meshes.new(name); n = len(g.V); f = len(g.F)
        me.vertices.add(n); me.vertices.foreach_set('co', g.V.astype(np.float32).ravel())
        me.loops.add(f * 4); me.loops.foreach_set('vertex_index', g.F.astype(np.int32).ravel())
        me.polygons.add(f); me.polygons.foreach_set('loop_start', np.arange(0, f * 4, 4, dtype=np.int32))
        me.polygons.foreach_set('use_smooth', np.ones(f, bool))
        me.update(calc_edges=True)
        for nm, d in (('col', g.col), ('mat', g.mat), ('rest', g.V if rest is None else rest)):
            a = me.attributes.new(nm, 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', d.astype(np.float32).ravel())
        me.materials.append(mat or s.mat); o = s.bpy.data.objects.new(name, me); s.sc.collection.objects.link(o); o.is_holdout = holdout
        s.objs[name] = (o, g); return o
    def place(s, name, slot, k):
        """Put object into a strip slot, turned to direction k."""
        o = s.objs[name][0]; o.rotation_euler = (0, 0, math.radians(-45 * k)); o.location = s.M[:, 0] * (slot - (s.slots - 1) / 2) * (s.size + 2 * s.pad) / PX
    def strip(s):
        """Render all slots -> list of float RGBA frames, plus max alpha outside the frame (clip check)."""
        a = s.render(); w = s.size + 2 * s.pad; p = s.pad; out = []; clip = []
        for i in range(s.slots):
            f = a[:, i * w:(i + 1) * w]; g = f[p:w - p, p:w - p]; out.append(g); m = np.ones((w, w), bool); m[p + 1:w - p - 1, p + 1:w - p - 1] = 0; clip.append(float(f[..., 3][m].max()) if p else 0.)
        return out, clip
    def set_verts(s, name, V):
        me = s.objs[name][0].data; me.vertices.foreach_set('co', V.astype(np.float32).ravel()); me.update()
    def render(s, raw=False):
        s.sc.render.filepath = TMP + '/f.png'; s.bpy.ops.render.render(write_still=True)
        im = Image.open(TMP + '/f.png').convert('RGBA'); return im if raw else down(im, s.ss)
    def clear(s):
        for o, _ in s.objs.values():
            me = o.data; s.bpy.data.objects.remove(o); s.bpy.data.meshes.remove(me)
        s.objs = {}
    def project(s, V):
        q = V @ s.M; return np.stack([s.anchor[0] + q[:, 0] * PX, s.anchor[1] - q[:, 1] * PX], 1)

def down(im, ss):
    """Premultiplied downsample + mild sharpening."""
    a = np.asarray(im).astype(np.float32) / 255; al = a[..., 3:]; a = np.concatenate([a[..., :3] * al, al], 2)
    h, w = a.shape[:2]
    if ss > 1: a = a.reshape(h // ss, ss, w // ss, ss, 4).mean((1, 3))
    b = gaussian_filter(a[..., :3], (.8, .8, 0)); rgb = a[..., :3] + .45 * (a[..., :3] - b)
    al = a[..., 3:]; rgb = np.clip(rgb, 0, al) / np.maximum(al, 1e-4)
    al = np.where(al < .03, 0, al)
    return np.concatenate([rgb * (al > 0), al], 2)

def contact_shadow(P2, z, size, strength=.32):
    """P2: ground-projected pixel positions of verts, z heights."""
    w = np.clip(1 - z / .45, 0, 1) ** 2; H = np.zeros((size, size))
    i = np.round(P2 - .5).astype(int); ok = ((i >= 0) & (i < size)).all(1) & (w > 0)
    np.maximum.at(H, (i[ok, 1], i[ok, 0]), w[ok])
    H = gaussian_filter(H, 1.2) * 1.3 + gaussian_filter(H, 4) * 1.6
    # fade at frame border so nothing is cut
    y, x = np.mgrid[:size, :size]; e = np.minimum.reduce([x, y, size - 1 - x, size - 1 - y]) / 5.
    return np.clip(H, 0, 1) * strength * np.clip(e, 0, 1)

def over_shadow(rgba, sh):
    a = rgba[..., 3]; o = a + sh * (1 - a); rgb = rgba[..., :3] * a[..., None] / np.maximum(o, 1e-4)[..., None]
    return np.dstack([rgb, o])

def to8(a): return Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
def seed_of(s): return zlib.crc32(s.encode()) % 1000
