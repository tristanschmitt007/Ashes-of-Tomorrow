"""Birds: one Tripo model of a standing crow becomes crow, hooded crow, pigeon and gull, standing, walking, pecking and flying.

usage: python -I tools/art_birds.py <crow.blend|glb> [crow,hooded,pigeon,gull] [--test]
The model has no skeleton and needs none at this size: head, legs, tail and body are bent round their joints with soft
weights, and for the flight it gets a pair of wings made of single feathers here (its own are folded and stay folded).
Output: assets/critters/<id>.webp, 8 rows (facing k * 45 deg, 0 = +x, 2 = +y) x 20 columns, three pixels per logical pixel,
and the entry in assets/critters/manifest.json. Columns:
  stand 0-3 (straight, looks left, looks right, head down) · walk 4-7 · peck 8-10 · fly 11-16 · glide 17 · land 18-19
"""
import bpy, sys, os, math, json
import numpy as np
from mathutils import Vector
from PIL import Image
args = sys.argv[1:]; TEST = '--test' in args
SRC = args[0]; WANT = (args[1] if len(args) > 1 and not args[1].startswith('--') else 'crow,hooded,pigeon,gull').split(',')
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'critters'); os.makedirs(OUT, exist_ok=True)
SS, PX, NCOL = 3, 67.882, 20
# id: (height in metres, frame, colours of back and wings, belly, head, beak, legs, tail as factors on the light of the texture, (gain, lift))
KIND = {
    'crow':   (0.50, 92, dict(wing=(.040, .043, .052), belly=(.043, .044, .052), head=(.036, .038, .047), beak=(.05, .05, .052), leg=(.055, .055, .058), tail=(.034, .036, .045))),
    'hooded': (0.50, 92, dict(wing=(.055, .056, .064), belly=(.44, .42, .39), head=(.05, .051, .058), beak=(.05, .05, .052), leg=(.055, .055, .058), tail=(.05, .05, .058))),
    'pigeon': (0.34, 64, dict(wing=(.27, .29, .32), belly=(.22, .235, .27), head=(.12, .15, .16), beak=(.16, .14, .13), leg=(.42, .15, .12), tail=(.15, .16, .18))),
    'gull':   (0.54, 104, dict(wing=(.38, .40, .42), belly=(.74, .73, .69), head=(.76, .75, .71), beak=(.70, .46, .08), leg=(.62, .42, .30), tail=(.72, .71, .67))),
}
bpy.ops.wm.read_factory_settings(use_empty=True)
if SRC.endswith('.blend'): bpy.ops.wm.open_mainfile(filepath=SRC)
else: bpy.ops.import_scene.gltf(filepath=SRC)
sc = bpy.context.scene
ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
for o in list(bpy.data.objects):
    if o is not ob: bpy.data.objects.remove(o)
ob.data.transform(ob.matrix_world); ob.parent = None; ob.matrix_world.identity()
me = ob.data; n = len(me.vertices)
V = np.empty(n * 3, np.float64); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3)
V -= [0, (V[:, 1].min() + V[:, 1].max()) / 2, 0]; V[:, 2] -= V[:, 2].min() + 0.5                # looks along +x, feet at z = -0.5, one unit high
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
X, Y, Z = V.T
# ---------------------------------------------------------------- what is what
NECK = np.array([0.06, 0, 0.27]); HIP = np.array([-0.05, 0, -0.17]); up_ = np.array([0.25, 0, 0.97])
w_head = ss(-0.06, 0.08, (V - NECK) @ up_)
w_leg = ss(-0.15, -0.21, Z) * ss(-0.19, -0.15, X) * np.where(np.abs(Y) > 0.015, 1, 0)
w_tail = ss(-0.19, -0.27, X) * ss(-0.17, -0.25, Z) * ss(0.11, 0.07, np.abs(Y)) * (1 - w_leg)
w_foot = w_leg * ss(-0.355, -0.395, Z)
beak = ss(0.205, 0.225, X) * ss(0.24, 0.27, Z)
wing = ss(0.10, 0.145, np.abs(Y)) * ss(0.20, 0.10, Z) * (1 - w_leg) * ss(0.14, 0.09, X)
back = ss(0.02, -0.05, X - 0.32 * (Z - 0.0) + 0.02) * (1 - w_leg) * (1 - w_head)
SIDE = np.sign(Y)
def rot(P, c, axis, a):
    """Turns points round an axis ('x', 'y', 'z') through c; a may be one angle per point. Positive y: the nose goes down."""
    q = P - c; s_, c_ = np.sin(a), np.cos(a); o = q.copy()
    i, j = {'y': (2, 0), 'z': (0, 1), 'x': (1, 2)}[axis]
    o[:, i] = q[:, i] * c_ - q[:, j] * s_; o[:, j] = q[:, i] * s_ + q[:, j] * c_
    return o + c
D = math.radians
def bird(pitch=0, head=0, look=0, tilt=0, legs=(0, 0), lift=(0, 0), bob=0, tuck=0.0, fan=0.0, sink=0.0):
    """One pose: body pitched round the hips, head pitched and turned on the neck, legs swung, the feet kept level."""
    P = V.copy()
    P = rot(P, NECK, 'y', D(head) * w_head); P = rot(P, NECK, 'z', D(look) * w_head); P = rot(P, NECK, 'x', D(tilt) * w_head)
    if fan: P[:, 1] *= 1 + fan * w_tail * ss(-0.2, -0.33, X)
    P = rot(P, HIP, 'y', D(pitch) * (1 - w_leg))
    for k, s in enumerate((1, -1)):
        m = SIDE == s; c = np.array([HIP[0], 0, HIP[2]])
        a = D(legs[k]) * w_leg * m; P = rot(P, c, 'y', a)
        an = np.array([[0.02, 0, -0.38]]); an = rot(an, c, 'y', np.array([D(legs[k])]))[0]
        P = rot(P, an, 'y', -D(legs[k]) * w_foot * m * (1 - tuck))
        P[:, 2] += lift[k] * w_leg * m * ss(-0.2, -0.36, Z)
    if tuck:                                                            # in the air: drawn up under the tail
        P = P + (np.array([-0.16, 0, 0.0]) + (P - np.array([-0.05, 0, -0.2])) * -0.78) * (w_leg * tuck)[:, None]
    P[:, 2] += bob - sink * (1 - w_foot)
    return P
# ---------------------------------------------------------------- wings of single feathers
SH = np.array([0.07, 0.10, 0.20])
def feather(base, tip, wid, seed):
    """A leaf from base to tip, wid wide; flat, a little roof along the quill. Returns vertices and faces."""
    d = tip - base; L = np.linalg.norm(d[:2]); u = d / max(L, 1e-6); s = np.array([-u[1], u[0], 0]); r = []
    for t, w in ((0, .45), (.3, .9), (.7, 1.0), (.9, .75), (1.0, .12)):
        c = base + d * t; r += [c - s * wid * w / 2 - [0, 0, .006], c + [0, 0, .004], c + s * wid * w / 2 - [0, 0, .006]]
    f = []
    for i in range(4):
        for j in range(2): a = i * 3 + j; f.append((a, a + 1, a + 4, a + 3))
    return r, f
def wing_mesh(flap, fold, spread):
    """One left wing in its own plane (y = outwards, x = forwards), bent at the wrist: flap and fold in degrees."""
    Q, F, C, G = [], [], [], []
    def add(r, f, shade, part): F.extend([tuple(len(Q) + i for i in q) for q in f]); Q.extend(r); C.extend([shade] * len(r)); G.extend([part] * len(r))
    rs = np.random.RandomState(5); wr = 0.40                              # the wrist
    for i in range(8):                                                     # secondaries
        y = 0.02 + i * 0.052; add(*feather(np.array([0.02 + 0.10 * (i / 7), y, -.002 * i]), np.array([-0.31 + 0.02 * i, y + 0.02 + .012 * i, -.002 * i]), 0.09, i), rs.uniform(.68, .85), 0)
    for i in range(7):                                                     # primaries, the fingers of the wing
        a = D(82 - i * (9.8 * spread)); L = 0.60 - 0.012 * (i - 2) ** 2 * (1 if i > 2 else .6); b = np.array([0.10 - i * 0.012, wr + 0.01, 0.002 * i])
        add(*feather(b, b + np.array([-math.cos(a) * L, math.sin(a) * L, 0]), 0.098, 10 + i), rs.uniform(.62, .8), 1)
    for i in range(11):                                                    # coverts, in two rows
        y = 0.0 + i * 0.05; add(*feather(np.array([0.115 if y > .1 else 0.07, y, .014]), np.array([-0.10, y + .02, .010]), 0.095, 30 + i), rs.uniform(.78, .92), 0)
    for i in range(6):
        y = 0.02 + i * 0.078; add(*feather(np.array([0.13, y, .022]), np.array([0.02, y + .05, .016]), 0.13, 50 + i), rs.uniform(.85, 1.0), 0)
    Q = np.array(Q); G = np.array(G); far = ss(wr - .03, wr + .05, Q[:, 1])
    Q = rot(Q, np.array([0, wr, 0]), 'x', D(fold) * far); Q = rot(Q, np.array([0, 0, 0]), 'x', np.full(len(Q), D(flap)))
    return Q, F, np.array(C)
WM = {}
def wings(pitch, flap, fold, spread=1.0, sweep=0.0):
    root = rot(SH[None], HIP, 'y', np.array([D(pitch)]))[0]; Q, F, C = wing_mesh(flap, fold, spread)
    Q = rot(Q, np.array([0, 0, 0]), 'z', np.full(len(Q), D(sweep)))
    L = Q + root; R_ = Q * [1, -1, 1] + root * [1, -1, 1]
    return np.concatenate([L, R_]), F + [tuple(len(Q) + i for i in reversed(q)) for q in F], np.concatenate([C, C])
# ---------------------------------------------------------------- the columns
P_ = []
P_ += [(bird(), None), (bird(look=42, tilt=6), None), (bird(look=-48, head=8, tilt=-8), None), (bird(pitch=14, head=22), None)]
for i in range(4):
    a = (26, 0, -26, 0)[i]; P_.append((bird(pitch=10, head=(-14, -2, -14, -2)[i], legs=(a, -a), lift=(0.05 if i == 1 else 0, 0.05 if i == 3 else 0), bob=(0, .015, 0, .015)[i]), None))
P_ += [(bird(pitch=38, head=30), None), (bird(pitch=74, head=36, sink=.05), None), (bird(pitch=58, head=14, look=20), None)]
for i in range(6):                                                         # the wing tip trails behind the arm
    ph = i / 6 * 2 * math.pi; fl = 10 + 40 * math.cos(ph); fo = -8 + 34 * math.cos(ph + 1.25) - 8
    P_.append((bird(pitch=56, head=-46, tuck=1, fan=.5, bob=-.035 * math.cos(ph)), wings(56, fl, fo, 1.0 if fl > -5 else 1.1, sweep=6 * math.sin(ph))))
P_.append((bird(pitch=58, head=-48, tuck=1, fan=.7), wings(58, 11, 5, 1.15)))
P_ += [(bird(pitch=28, head=-20, legs=(-18, -18), fan=1.0), wings(28, 42, 10, 1.15, sweep=10)), (bird(pitch=34, head=-24, legs=(-10, -10), fan=1.0), wings(34, -18, -20, 1.0))]
assert len(P_) == NCOL
# ---------------------------------------------------------------- colour: the light of the texture, the hue of the kind
def lin(c): return tuple(c)
mat = me.materials[0]; nt = mat.node_tree; bs = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); tex = next(x for x in nt.nodes if x.type == 'TEX_IMAGE')
at = nt.nodes.new('ShaderNodeVertexColor'); at.layer_name = 'kind'; bw = nt.nodes.new('ShaderNodeRGBToBW'); mu = nt.nodes.new('ShaderNodeMath'); mu.operation = 'MULTIPLY_ADD'
mx = nt.nodes.new('ShaderNodeVectorMath'); mx.operation = 'SCALE'
nt.links.new(tex.outputs['Color'], bw.inputs[0]); nt.links.new(bw.outputs[0], mu.inputs[0]); nt.links.new(at.outputs['Color'], mx.inputs[0]); nt.links.new(mu.outputs[0], mx.inputs['Scale']); nt.links.new(mx.outputs[0], bs.inputs['Base Color'])
bs.inputs['Roughness'].default_value = .62; bs.inputs['Specular IOR Level'].default_value = .35
img = tex.image; a_ = np.empty(img.size[0] * img.size[1] * 4, np.float32); img.pixels.foreach_get(a_); lum = a_.reshape(-1, 4)[::37, :3] @ [.2126, .7152, .0722]; md = float(np.median(lum[lum > .002]))
print('texture light: median %.3f' % md)
md = md if md < .2 else ((md + .055) / 1.055) ** 2.4
wm = bpy.data.materials.new('feather'); wm.use_nodes = True; wb = wm.node_tree.nodes['Principled BSDF']; wa = wm.node_tree.nodes.new('ShaderNodeVertexColor'); wa.layer_name = 'kind'
wm.node_tree.links.new(wa.outputs['Color'], wb.inputs['Base Color']); wb.inputs['Roughness'].default_value = .6; wb.inputs['Specular IOR Level'].default_value = .35
ca = me.color_attributes.new('kind', 'FLOAT_COLOR', 'POINT')
# ---------------------------------------------------------------- camera and light as in art_tripo_chars.py
sc.render.engine = 'CYCLES'; sc.cycles.samples = 32; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.film_transparent = True; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam; cam_d.type = 'ORTHO'; cam_d.clip_end = 100
cam.rotation_euler = (D(60), 0, D(45)); R = cam.rotation_euler.to_matrix(); up = R @ Vector((0, 1, 0)); bk = R @ Vector((0, 0, 1))
def sun(name, r, energy, col, angle):
    d = bpy.data.lights.new(name, 'SUN'); d.energy = energy; d.color = col; d.angle = D(angle); o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.rotation_euler = [D(a) for a in r]
sun('key', (50, 0, 135), 3.4, (1.0, .93, .82), 25); sun('fill', (60, 0, -20), .9, (.75, .82, 1.0), 60); sun('rim', (-55, 0, 45), 1.2, (1.0, .9, .8), 30)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.32, .33, .36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
piv = bpy.data.objects.new('piv', None); sc.collection.objects.link(piv); ob.parent = piv
wo = None; man = {}; mp = os.path.join(OUT, 'manifest.json')
if os.path.exists(mp): man = json.load(open(mp))
for kind in WANT:
    H, FR, col = KIND[kind]; AN = (FR // 2, int(round(FR * .66))); F2 = FR * SS
    C = np.ones((n, 4)); base = np.array(col['belly'])[None] * np.ones((n, 1)); mixc = lambda b, c, m: b * (1 - m[:, None]) + np.array(c)[None] * m[:, None]
    base = mixc(base, col['wing'], np.maximum(wing, back * (0.25 if kind == 'hooded' else 1))); base = mixc(base, col['head'], w_head); base = mixc(base, col['tail'], w_tail); base = mixc(base, col['leg'], w_leg * ss(-.235, -.255, Z)); base = mixc(base, col['beak'], beak)
    C[:, :3] = base; ca.data.foreach_set('color', C.astype(np.float32).ravel())
    light = kind in ('gull', 'pigeon', 'hooded'); mu.inputs[1].default_value = (.35 if light else .8) / md; mu.inputs[2].default_value = .62 if light else .2
    sc.render.resolution_x = sc.render.resolution_y = F2; cam_d.ortho_scale = FR / PX; cam.location = up * ((AN[1] - FR / 2) / PX) + bk * 20; piv.scale = (H, H, H)
    cols = range(NCOL) if not TEST else (0, 2, 5, 9, 11, 13, 14, 15, 17, 18)
    dirs = range(8) if not TEST else (0, 1, 3, 6)
    sheet = Image.new('RGBA', (F2 * len(cols), F2 * len(dirs)), (0, 0, 0, 0))
    for ci, c in enumerate(cols):
        P, W = P_[c]; me.vertices.foreach_set('co', (P + [0, 0, .5]).astype(np.float32).ravel()); me.update()
        if wo is not None: bpy.data.objects.remove(wo); wo = None
        if W is not None:
            m2 = bpy.data.meshes.new('w'); m2.from_pydata([tuple(v + [0, 0, .5]) for v in W[0]], [], W[1]); k2 = m2.color_attributes.new('kind', 'FLOAT_COLOR', 'POINT')
            wc = np.ones((len(W[0]), 4)); wc[:, :3] = np.array(col['wing'])[None] * W[2][:, None]
            if kind == 'gull': tip = np.abs(W[0][:, 1]) > .80; wc[tip, :3] = (.06, .06, .065)
            k2.data.foreach_set('color', wc.astype(np.float32).ravel()); m2.materials.append(wm); wo = bpy.data.objects.new('wo', m2); sc.collection.objects.link(wo); wo.parent = piv
        for ki, k in enumerate(dirs):
            piv.rotation_euler = (0, 0, -D(k * 45)); sc.render.filepath = '/tmp/bird_%s.png' % kind; bpy.ops.render.render(write_still=True)
            sheet.paste(Image.open(sc.render.filepath).convert('RGBA'), (ci * F2, ki * F2))
    a = np.asarray(sheet)[:, :, 3]; edge = sum(int((a[y * F2:(y + 1) * F2, x * F2:(x + 1) * F2][[0, -1]] > 30).any() or (a[y * F2:(y + 1) * F2, x * F2:(x + 1) * F2][:, [0, -1]] > 30).any()) for y in range(len(dirs)) for x in range(len(cols)))
    print('%s %s, frames that touch the edge: %d' % (kind, sheet.size, edge), flush=True)
    if TEST: bg = Image.new('RGBA', sheet.size, (112, 106, 94, 255)); bg.alpha_composite(sheet); bg.convert('RGB').save('/tmp/bird_test_%s.jpg' % kind, quality=90); continue
    sheet.save(os.path.join(OUT, kind + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    man[kind] = {'frame': FR, 'anchor': list(AN), 's': SS, 'cols': NCOL, 'h': H, 'anims': {'stand': [0, 4], 'walk': [4, 4], 'peck': [8, 3], 'fly': [11, 6], 'glide': [17, 1], 'land': [18, 2]}}
    with open(mp + '.new', 'w') as fh: json.dump(man, fh, indent=1, sort_keys=True)
    os.replace(mp + '.new', mp)
print('done')
