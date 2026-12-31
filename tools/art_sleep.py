"""The pictures of a night beside the fire (scripts/world/ext/sleep.gd): the figure kneels down, a sleeping bag is rolled
out, the figure sits in it, lies back under the cover and breathes.

usage: python art_sleep.py <glb> <figure id> [--frame 144] [--test] [--only kneel|sleep|bare|bag|sit|lie|rest] [--big 1.2]
(rest: what everybody but the player needs, sitting and lying, about 5 minutes; lie: only the lying part; --big for figures larger than a man)
Writes to assets/fx (frames of FW x FH logical px, twice that in the file, the ground point ANCH in each):
  sleep_<id>.webp   4 rows (the figure sits facing 0, 2, 4, 6: along the tiles), columns SIT_N from sitting up to lying, then BREATH_N
  bare_<id>.webp    the same without a sleeping bag, on the bare ground
  kneel_<id>.webp   8 rows (facing), columns: 1 half down, 2..KNEEL_N on the knees, the hands going forward
  sit_<id>.webp     8 rows (facing), columns SITS: on the ground beside a fire (arms round the knees, hands to the fire, dozing) and on
                    a seat 45 cm high (upright, leaning on the knees, talking); the ground point is under the hip
  rest_<id>.webp    4 rows as sleep_, only the BREATH_N columns lying under the cover
  bedroll.webp      4 rows, columns BAG_N from rolled up to flat and open (no figure; --only bag writes only this)
and their entries into assets/fx/sleep.json. The poses are built with the arm and finger helpers of art_tripo_chars.py.
"""
import sys, os, json, math
A0 = sys.argv[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'art_tripo_chars.py')).read()
sys.argv = ['x', A0[0], A0[1], '--frame', A0[A0.index('--frame') + 1] if '--frame' in A0 else '144', '--hands', '--extra']
__file__ = os.path.join(HERE, 'art_tripo_chars.py')
exec(compile(src[:src.index("\nif HANDS:\n    from mathutils.bvhtree")], 'chars', 'exec'), globals())      # the model, light, camera and pose helpers
from mathutils.bvhtree import BVHTree
import bmesh
import random
TST = '--test' in A0; ONLY = A0[A0.index('--only') + 1] if '--only' in A0 else ''
OUTF = os.path.join(ROOT, 'assets', 'fx')
FW, FH, ANX, ANY = 176, 144, 88, 92
BIG = float(A0[A0.index('--big') + 1]) if '--big' in A0 else 1.0      # Oren: a larger bag, and a taller frame when he sits
if BIG > 1 and ONLY == 'sit': FH, ANY = 176, 124
SIT_N, BREATH_N, KNEEL_N, BAG_N = 6, 4, 4, 6

# ---- the figure without its backpack: what stands out behind the back is pressed flat, for it lies on it
B = arm.data.bones
sc.frame_set(0); ad.action = None
for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()
sp_ = B['Spine01'].head_local; zlo = B['Hip'].head_local.z - 0.02; zhi = B['Head'].head_local.z + 0.02
for m in list(meshes):
    names = [g.name for g in m.vertex_groups]; mw = arm.matrix_world.inverted() @ m.matrix_world; mi = mw.inverted()
    tors = []
    for v in m.data.vertices:
        g = max(v.groups, key=lambda g_: g_.weight, default=None); n_ = names[g.group] if g else ''
        if any(t in n_ for t in ('Spine', 'Waist', 'Hip', 'Pelvis', 'Neck', 'Clavicle')):
            p = mw @ v.co
            if zlo < p.z < zhi: tors.append((v.index, p))
    fw = np.array([(p - sp_).dot(KF) for _, p in tors]); f98 = float(np.percentile(fw, 98)); back_ = min(0.075, 0.85 * f98)
    far = {i for (i, p), f_ in zip(tors, fw) if f_ < -back_}
    print('behind the back: %d of %d vertices, deepest %.3f, plane %.3f' % (len(far), len(tors), -fw.min(), back_), flush=True)
    for (i, p), f_ in zip(tors, fw):
        if i in far: m.data.vertices[i].co = mi @ (p + KF * (-back_ - f_ + (f_ + back_) * 0.06))

# ---- the ground space: metres, forward x, left y, up z, turned with the figure
gnd = bpy.data.objects.new('gnd', None); sc.collection.objects.link(gnd); gnd.parent = pivot
Rg = Matrix((KF, KL, KU)).transposed().to_4x4(); gnd.matrix_local = Rg
def cloth(name, col, col2, scale=60.0, rough=0.95):
    mt = bpy.data.materials.new(name); mt.use_nodes = True; nt = mt.node_tree; bs = nt.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = rough
    if 'Specular IOR Level' in bs.inputs: bs.inputs['Specular IOR Level'].default_value = 0.1
    tc = nt.nodes.new('ShaderNodeTexCoord'); n1 = nt.nodes.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 5.0; n1.inputs['Detail'].default_value = 8.0
    n2 = nt.nodes.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = scale; n2.inputs['Detail'].default_value = 3.0
    mx = nt.nodes.new('ShaderNodeMix'); mx.data_type = 'RGBA'; mx.inputs[6].default_value = (*col, 1); mx.inputs[7].default_value = (*col2, 1)
    rp = nt.nodes.new('ShaderNodeValToRGB'); rp.color_ramp.elements[0].position = 0.38; rp.color_ramp.elements[1].position = 0.66
    nt.links.new(tc.outputs['Object'], n1.inputs['Vector']); nt.links.new(tc.outputs['Object'], n2.inputs['Vector'])
    nt.links.new(n1.outputs['Fac'], rp.inputs['Fac']); nt.links.new(rp.outputs['Color'], mx.inputs[0]); nt.links.new(mx.outputs[2], bs.inputs['Base Color'])
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.35; bp.inputs['Distance'].default_value = 0.01
    nt.links.new(n2.outputs['Fac'], bp.inputs['Height']); nt.links.new(bp.outputs['Normal'], bs.inputs['Normal'])
    return mt
SHELL = cloth('shell', (0.060, 0.066, 0.040), (0.115, 0.105, 0.060)); LINER = cloth('liner', (0.115, 0.070, 0.042), (0.075, 0.046, 0.030), 90.0)
PILLOW = cloth('sack', (0.115, 0.095, 0.065), (0.075, 0.060, 0.042), 80.0)
STRAP = cloth('strap', (0.05, 0.035, 0.02), (0.08, 0.05, 0.03))
L0, L1, HW = -1.02 * BIG, 1.04 * BIG, 0.37 * BIG                       # the bag: from head to foot, half its width

def grid_obj(name, nx, ny, fn, mat, mat2=None, two=None):
    """A sheet of cloth from fn(u, v) in 0..1 -> Vector (ground space); two(u, v): True where the lining shows."""
    vs = [fn(i / (nx - 1), j / (ny - 1)) for i in range(nx) for j in range(ny)]
    fs = [(i * ny + j, (i + 1) * ny + j, (i + 1) * ny + j + 1, i * ny + j + 1) for i in range(nx - 1) for j in range(ny - 1)]
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs], [], fs); me.materials.append(mat)
    if mat2 is not None: me.materials.append(mat2)
    for k_, p_ in enumerate(me.polygons):
        p_.use_smooth = True
        if two is not None:
            i, j = divmod(k_, ny - 1)
            if two((i + 0.5) / (nx - 1), (j + 0.5) / (ny - 1)): p_.material_index = 1
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); o.parent = gnd; o.matrix_parent_inverse = Matrix.Identity(4)
    return o
def quilt(x, y): return 0.016 * abs(math.sin(math.pi * (x - L0) / 0.155)) ** 0.5
random.seed(4); NS = [[random.random() for _ in range(40)] for _ in range(40)]
def noise(x, y, f=4.0):
    x = (x + 8) * f; y = (y + 8) * f; i, j = int(x), int(y); a, b = x - i, y - j; a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b)
    g = lambda p, q: NS[p % 40][q % 40]
    return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b - 0.5
def sack():
    """A stuffed sack for a pillow."""
    def fn(u, v):
        a = u * 2 * math.pi; b_ = (v - 0.5) * math.pi; sg = lambda q, e: math.copysign(abs(q) ** e, q)
        x = 0.135 * sg(math.cos(b_), 0.7) * sg(math.cos(a), 0.75); y = 0.235 * sg(math.sin(b_), 0.8); z = 0.062 * sg(math.cos(b_), 0.7) * sg(math.sin(a), 0.9)
        w_ = 1 + 0.10 * noise(x + z, y, 9)
        return Vector((-0.715 * BIG + x * w_, y * w_, 0.115 + z * w_ * 1.2 - 0.02 * math.exp(-(y / 0.09) ** 2)))
    return grid_obj('sack', 48, 24, fn, PILLOW)
junk = []
def drop():
    for o in junk: bpy.data.objects.remove(o, do_unlink=True)
    junk.clear()

def bag(p, cover=True):
    """The empty bag, rolled out as far as p (0 rolled up, 1 flat): the roll lies at the far (foot) end and gets thinner."""
    ln = L1 - L0; t_ = 0.040; x1 = L0 + 0.24 + (ln - 0.24) * p if p < 1 else L1
    if p > 0.02 or p >= 1:
        def lower(u, v):
            x = L0 + (x1 - L0) * u; y = HW * (2 * v - 1); e = min(1.0, (1 - abs(2 * v - 1)) * 9, u * 14 if p < 1 else min(u, 1 - u) * 16)
            return Vector((x, y * (1 + 0.03 * noise(x, y, 3)), 0.006 + (t_ + quilt(x, y) + 0.016 * noise(x, y, 7)) * math.sqrt(max(0.0, e))))
        junk.append(grid_obj('lower', 90, 36, lower, SHELL, LINER, lambda u, v: abs(2 * v - 1) < 0.90 and u > 0.02))
    if p < 1:                                                      # what is left of it, rolled
        turns = math.sqrt(max(0.05, (1 - p))); r = 0.045 + 0.095 * turns; n = 80
        cx = x1 + r * 0.55
        def roll(u, v):
            a = u * 2 * math.pi * (1.0 + 2.2 * turns); rr = r * (0.35 + 0.65 * u) if turns > 0.2 else r
            y = HW * 0.98 * (2 * v - 1); w_ = 1.0 + 0.05 * noise(a, y, 3) + 0.03 * noise(y * 3, a, 5)
            return Vector((cx - math.sin(a - math.pi) * rr * w_, y, r + 0.004 - math.cos(a - math.pi) * rr * w_ * -1 * -1))
        junk.append(grid_obj('roll', n * 2, 30, roll, SHELL, LINER, lambda u, v: u < 0.86))
        for sy in (-0.55, 0.55) if p < 0.02 else ():                # two straps round it while it is tied
            junk.append(grid_obj('strap', 48, 3, lambda u, v, s_=sy: Vector((cx + math.cos(u * 2 * math.pi) * (r + 0.008), HW * s_ + 0.018 * (2 * v - 1), r + 0.006 + math.sin(u * 2 * math.pi) * (r + 0.008))), STRAP))
    elif cover:                                                    # flat: the upper half lies on it, its head end folded back
        fold = L0 + 0.62
        def upper(u, v):
            x = fold + (L1 - 0.01 - fold) * u; y = HW * 0.985 * (2 * v - 1); e = min(1.0, (1 - abs(2 * v - 1)) * 7, (1 - u) * 14, 0.45 + u * 9)
            return Vector((x, y, 0.045 + (0.055 + 1.6 * quilt(x, y) + 0.05 * noise(x, y, 5)) * math.sqrt(max(0.0, e))))
        junk.append(grid_obj('upper', 80, 36, upper, SHELL, LINER, lambda u, v: u < 0.07))

def cover(edge, lift=0.0, top=0.4):
    """The upper half of the bag laid over the figure as it lies now, from the feet up to `edge` (x)."""
    V, T = _world_verts(); G = np.array(gnd.matrix_world.inverted()); V = V @ G[:3, :3].T + G[:3, 3]
    bvh = BVHTree.FromPolygons([Vector(v) for v in V], [tuple(int(i) for i in t) for t in T])
    x0, dx_ = edge, 0.02; nx = int((L1 - x0) / dx_) + 1; ny = int(2 * HW / dx_) + 1
    H = np.zeros((nx, ny))
    for i in range(nx):
        for j in range(ny):
            h_ = bvh.ray_cast(Vector((x0 + i * dx_, -HW + j * dx_, 3.0)), Vector((0, 0, -1)), 6.0)[0]
            if h_ is not None: H[i, j] = max(0.0, h_.z)
    from scipy import ndimage
    H = ndimage.grey_dilation(H, size=(3, 3)); H = np.minimum(H, top); raw = ndimage.grey_dilation(H, size=(3, 3))
    # the cloth spans from height to height: a tent over the body, then eased
    y_ = np.linspace(-1, 1, ny); drape = H.copy(); st_ = 1.05 * dx_
    for _ in range(40):
        q = np.pad(drape, 1, mode='edge')
        drape = np.maximum(drape, np.maximum(np.maximum(q[:-2, 1:-1], q[2:, 1:-1]), np.maximum(q[1:-1, :-2], q[1:-1, 2:])) - st_)
        drape = np.maximum(drape, np.maximum(np.maximum(q[:-2, :-2], q[2:, 2:]), np.maximum(q[2:, :-2], q[:-2, 2:])) - st_ * 1.41)
    # (at its edge the cloth lies close on the chest and falls off beside it, or one looks into a tunnel)
    cling = np.clip((np.arange(nx) * dx_) / 0.30, 0, 1)[:, None]; low = np.maximum(0.05, H.max(axis=1, keepdims=True) * np.sqrt(np.clip(1 - (y_[None, :] / 0.86) ** 2, 0, 1)))
    H = np.maximum(H, drape * cling + np.minimum(drape, low) * (1 - cling))
    H = ndimage.gaussian_filter(np.maximum(ndimage.gaussian_filter(H, (3.4, 2.2), mode='nearest'), raw), 1.0, mode='nearest')      # (never lower than what lies under it: no toe comes through)
    H = np.maximum(H, raw)
    H = np.maximum(H, 0.05) + 0.026 + lift
    edgef = np.minimum(1.0, (1 - np.abs(y_)) * 7); H = 0.03 + (H - 0.03) * np.sqrt(np.clip(edgef, 0, 1))[None, :]
    end = np.clip((nx - 1 - np.arange(nx)) * dx_ / 0.10, 0, 1); H = np.maximum(0.02 + (H - 0.02) * np.sqrt(end)[:, None], np.where(raw > 0.07, raw + 0.022, 0))
    lip = np.maximum(raw[0], 0.045) + 0.006                        # its edge at the head end hangs down on whoever lies there
    # the foot end is sewn shut: past the toes the cloth goes straight down
    def fn(u, v):
        i, j = u * (nx - 1), v * (ny - 1); i0, j0 = min(int(i), nx - 2), min(int(j), ny - 2); a, b_ = i - i0, j - j0
        h_ = (H[i0, j0] * (1 - b_) + H[i0, j0 + 1] * b_) * (1 - a) + (H[i0 + 1, j0] * (1 - b_) + H[i0 + 1, j0 + 1] * b_) * a
        x = x0 + (L1 - x0) * u; y = HW * 1.0 * (2 * v - 1)
        if v <= 0.0 or v >= 1.0: return Vector((x, y, 0.03))          # tucked in at the sides, over a knee or an elbow too
        if u <= 0.0: return Vector((x + 0.004 - 0.02 * noise(y, x, 6), y, min(h_, lip[j0] * (1 - b_) + lip[j0 + 1] * b_)))
        if u >= 1.0: return Vector((x + 0.004, y, 0.02))
        return Vector((x - 0.02 * noise(y, x, 6) * (1 - u), y, h_ + 1.5 * quilt(x, y) * min(1, edgef[j0] + 0.2) + 0.028 * noise(x, y, 6)))
    junk.append(grid_obj('cover', nx * 2, ny * 2, fn, SHELL, LINER, lambda u, v: u < 0.055))
    under(edge)
def under(edge):
    """What lies under the cover, below the ground or beside the bag is cut away: no toe, robe or pack comes through."""
    dg = bpy.context.evaluated_depsgraph_get(); gi = gnd.matrix_world.inverted()
    for m in meshes:
        ev = m.evaluated_get(dg); me = bpy.data.meshes.new_from_object(ev, depsgraph=dg); me.transform(gi @ ev.matrix_world)
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
        gone = (co[:, 0] > edge + 0.05) | (co[:, 2] < 0.03) | (np.abs(co[:, 1]) > HW - 0.01) & (co[:, 2] < 0.10)
        bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(gone[v.index] for v in f.verts)], context='FACES'); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new('cut', me); sc.collection.objects.link(o); o.parent = gnd; o.matrix_parent_inverse = Matrix.Identity(4); junk.append(o); m.hide_render = True

# ---- poses
hipb = arm.pose.bones[hipn]
def kmove(v):
    hipb.matrix = Matrix.Translation(v) @ hipb.matrix; kupd()
def kleg(side, at, pole, toe=None):
    """The ankle of that leg to `at` (armature space), the knee towards pole, the foot along toe."""
    th, ca, fo = pbn[side + '_Thigh'], pbn[side + '_Calf'], pbn[side + '_Foot']
    s_ = th.head.copy(); l1 = (ca.head - s_).length; l2 = (fo.head - ca.head).length
    v = at - s_; dist = max(abs(l1 - l2) + 1e-4, min((l1 + l2) * 0.998, v.length)); n = v.normalized()
    a1 = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist); h_ = math.sqrt(max(0.0, l1 * l1 - a1 * a1))
    p_ = pole - n * pole.dot(n); p_ = p_.normalized() if p_.length > 1e-5 else n.orthogonal().normalized()
    r_ = (ca.head - s_).rotation_difference(n * a1 + p_ * h_); th.matrix = Matrix.Translation(s_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-s_) @ th.matrix; kupd()
    e_ = ca.head.copy(); r_ = (fo.head - e_).rotation_difference(s_ + n * dist - e_)
    ca.matrix = Matrix.Translation(e_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-e_) @ ca.matrix; kupd()
    if toe is not None:
        f0 = fo.head.copy(); d_ = pbn[side + '_ToeBase'].head - f0; r_ = d_.rotation_difference(toe)
        fo.matrix = Matrix.Translation(f0) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-f0) @ fo.matrix; kupd()
def W(x, y, z):                                         # metres in the ground space -> armature space (the hip is over the ground point)
    return ORG + (KF * x + KL * y + KU * z) / S
ORG = Vector()
def stand():
    global ORG
    kbody('idle', _ilo2); h_ = bone_pos(hipn); ORG = Vector((h_.x, h_.y, 0.0))
HIPX = -0.02
def sleeper(p, breath=0.0, bare=False):
    """p: 0 sitting upright, 1 lying. bare: without a bag, so lower, the hands on the belly."""
    def fn():
        stand(); e = p * p * (3 - 2 * p)
        kturn(hipn, -(14 + 73 * e), KL)
        kmove(W(HIPX, 0, 0.165 - 0.025 * e - (0.03 if bare else 0)) - hipb.head)
        # upright: the back is bent, the head looks ahead; lying: the head is raised by the pillow
        kturn('Waist', 14 * (1 - e) + 3 * breath, KL); kturn('Spine01', 10 * (1 - e) + 4 * e, KL); kturn('Head', 6 * (1 - e) + (8 if bare else 20) * e, KL); kturn('Head', 14 * e, KU)
        for sd, s_ in (('L', 1), ('R', -1)):
            kleg(sd, W(0.76 + 0.09 * e, s_ * (0.12 - 0.02 * e), 0.10), KU + KL * s_ * 0.5, KU * 0.12 + KF * 0.75 + KL * s_ * 0.65)
            sit = W(0.30, s_ * 0.16, 0.30); prop = W(-0.30, s_ * 0.33, 0.10); lie = W(-0.10, s_ * 0.10, 0.27 + 0.01 * breath) if bare else W(0.02, s_ * 0.21, 0.17)
            at = sit.lerp(prop, min(1, e * 2)) if e < 0.5 else prop.lerp(lie, (e - 0.5) * 2)
            khand(sd, at, KF * 0.8 - KU * 0.4 - KL * s_ * (0.2 + 0.5 * e), KL * -s_, KU * -0.2 + KL * s_ - KF * 0.5, 'loose')
    return fn
def kneeler(p, reach):
    """p: 0 standing, 1 on both knees; reach: how far ahead the hands are."""
    def fn():
        stand(); h0_ = hipb.head.copy(); e = p
        kturn(hipn, 22 * e, KL); kmove(W(-0.16 * e, 0, (1 - e) * (h0_ - ORG).dot(KU) * S + e * 0.52) - hipb.head)
        kturn('Waist', 20 * e + 14 * reach * e, KL); kturn('Head', -14 * e, KL)
        for sd, s_ in (('L', 1), ('R', -1)):
            kn = e if sd == 'R' else max(0.0, e * 1.35 - 0.35)
            kleg(sd, W(-0.02 * (1 - kn) - 0.50 * kn, s_ * 0.12, 0.13 - 0.02 * kn), KF + KL * s_ * 0.3 - KU * 0.3 * kn, KF * (1 - kn) - KU * (0.35 + 0.6 * kn) - KF * 0.25 * kn)
            khand(sd, W(0.10 + 0.25 * e + 0.32 * reach, s_ * (0.26 - 0.04 * e), 0.75 * (1 - e) + 0.20 * e), KF * 0.8 - KU * 0.6, KL * -s_, KL * s_ - KF * 0.4 + KU * 0.1, 'loose')
    return fn

SITS = ['fire', 'warm', 'doze', 'seat', 'lean', 'talk']
def sitter(how):
    """On the ground (hip on it, knees drawn up) or on a bench or crate (how = seat, lean, talk)."""
    def fn():
        stand(); high = how in ('seat', 'lean', 'talk')
        back = {'fire': 14, 'warm': 12, 'doze': 10, 'seat': 4, 'lean': -8, 'talk': 2}[how]
        kturn(hipn, -back, KL); kmove(W(0, 0, 0.55 if high else 0.135) - hipb.head)
        w_, s1, hd = {'fire': (24, 16, -12), 'warm': (28, 16, -16), 'doze': (30, 20, 22), 'seat': (6, 4, 0), 'lean': (26, 14, -14), 'talk': (8, 4, -2)}[how]
        kturn('Waist', w_, KL); kturn('Spine01', s1, KL); kturn('Head', hd, KL)
        if how == 'talk': kturn('Head', 16, KU)
        for sd, s_ in (('L', 1), ('R', -1)):
            if high: kleg(sd, W(0.40 + (0.05 if sd == 'L' else 0), s_ * 0.15, 0.12), KF + KU * 0.7 + KL * s_ * 0.25, KF * 0.9 + KL * s_ * 0.35 - KU * 0.1)
            else: kleg(sd, W(0.44 - (0.05 if sd == 'L' else 0), s_ * 0.13, 0.12), KU + KF * 0.2 + KL * s_ * 0.18, KF * 0.9 + KL * s_ * 0.3 - KU * 0.12)
            if how in ('fire', 'doze'): at = W(0.40, s_ * 0.045, 0.36 if how == 'fire' else 0.32); fd = KF * 0.35 - KL * s_ * 0.9 - KU * 0.2; pm = -KF * 0.7 - KL * s_ * 0.2
            elif how == 'warm': at = W(0.62, s_ * 0.12, 0.44); fd = KF + KU * 0.35; pm = KF * 0.3 - KU
            elif how == 'seat' or (how == 'talk' and sd == 'L'): at = W(0.33, s_ * 0.17, 0.665); fd = KF - KL * s_ * 0.25; pm = -KU
            elif how == 'lean': at = W(0.52, s_ * 0.05, 0.60); fd = KF * 0.5 - KU * 0.8 - KL * s_ * 0.2; pm = -KL * s_
            else: at = W(0.40, s_ * 0.22, 0.90); fd = KF * 0.7 + KU * 0.6; pm = KU * 0.7 + KL * 0.4
            khand(sd, at, fd, pm, KL * s_ * 0.9 - KU * 0.5 - KF * 0.3, 'loose')
    return fn

def setpose(fn, k_):
    HINT.clear()
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    fn(); arm.location = (-S * ORG.x, -S * ORG.y, 0); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
    pivot.rotation_euler = (0, 0, -math.radians(k_ * 45) + math.radians(YAW)); kupd()
def show(fig, pil):
    for m in meshes: m.hide_render = not fig
    if pil: junk.append(sack())

sc.render.resolution_x, sc.render.resolution_y = FW * SS, FH * SS
cam_d.sensor_fit = 'HORIZONTAL'; cam_d.ortho_scale = FW / PX
cam.location = up * ((ANY - FH / 2) / PX) + right * ((FW / 2 - ANX) / PX) + back * 20
import tempfile
tmpf = os.path.join(tempfile.gettempdir(), 'sleep_%s.png' % out_id)
def shot():
    sc.render.filepath = tmpf; bpy.ops.render.render(write_still=True); return Image.open(tmpf).convert('RGBA')
def sheet(name, rows_, cols_, frame):
    """frame(row, col) prepares the scene. In a test only every other column and row."""
    im = Image.new('RGBA', (FW * SS * cols_, FH * SS * rows_), (0, 0, 0, 0))
    for c in range(cols_):
        for r in range(rows_):
            if TST and (r % 2 or (c % 2 and c != cols_ - 1 and name[:4] not in ('bedr', 'sit_'))): continue
            frame(r, c); im.paste(shot(), (c * FW * SS, r * FH * SS)); drop()
        print(name, c, flush=True)
    if TST:
        bg = Image.new('RGBA', im.size, (92, 84, 70, 255)); bg.alpha_composite(im); bg = bg.convert('RGB').resize((im.width // 2, im.height // 2), Image.LANCZOS); bg.save('/tmp/sleep_%s.jpg' % name, quality=88); return
    os.makedirs(OUTF, exist_ok=True); im.save(os.path.join(OUTF, name + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    mp = os.path.join(OUTF, 'sleep.json'); man = json.load(open(mp)) if os.path.exists(mp) else {}
    man[name] = {'cols': cols_, 'rows': rows_, 's': SS}
    if [FW, FH] == [176, 144]: man['frame'] = [FW, FH]; man['foot'] = [ANX, ANY]
    else: man[name].update(frame=[FW, FH], foot=[ANX, ANY])                 # a frame of its own (Actor.settle reads it)
    man.setdefault('s', SS); man['sit'] = SIT_N; man['breath'] = BREATH_N; man['sits'] = SITS
    with open(mp, 'w') as fh: json.dump(man, fh, indent=1, sort_keys=True)
def f_sleep(r, c):
    p = min(1.0, c / (SIT_N - 1)); br = math.sin(2 * math.pi * (c - SIT_N) / BREATH_N) if c >= SIT_N else 0.0
    setpose(sleeper(p), r * 2); show(True, True); bag(1.0, False); e = p * p * (3 - 2 * p)
    cover((0.10 - 0.44 * e) * BIG, 0.007 * br, (0.47 - 0.15 * e) * BIG)
def f_bare(r, c):
    p = min(1.0, c / (SIT_N - 1)); br = math.sin(2 * math.pi * (c - SIT_N) / BREATH_N) if c >= SIT_N else 0.0
    setpose(sleeper(p, br, True), r * 2); show(True, False)
def f_kneel(r, c):
    p, q = [(0.5, 0.0), (1.0, 0.0), (1.0, 0.5), (1.0, 1.0)][c]; setpose(kneeler(p, q), r); show(True, False)
def f_sit(r, c):
    setpose(sitter(SITS[c]), r); show(True, False)
def f_rest(r, c): f_sleep(r, c + SIT_N)
def f_bag(r, c):
    setpose(stand, r * 2); show(False, c >= BAG_N - 1); bag(c / (BAG_N - 1))
if ONLY in ('', 'bag'): sheet('bedroll', 4, BAG_N, f_bag)
if ONLY in ('', 'sleep'): sheet('sleep_' + out_id, 4, SIT_N + BREATH_N, f_sleep)
if ONLY in ('', 'bare'): sheet('bare_' + out_id, 4, SIT_N + BREATH_N, f_bare)
if ONLY in ('', 'kneel'): sheet('kneel_' + out_id, 8, KNEEL_N, f_kneel)
if ONLY in ('sit', 'rest'): sheet('sit_' + out_id, 8, len(SITS), f_sit)
if ONLY in ('rest', 'lie'): sheet('rest_' + out_id, 4, BREATH_N, f_rest)
print('done', out_id)
