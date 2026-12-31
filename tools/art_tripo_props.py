"""Render static Tripo GLB models into prop or building sprites (projection of docs/ART_SPEC.md).

prop:      python art_tripo_props.py <glb | .blend> <id> --foot W H --size S [--yaw deg] [--z dz]
           -> assets/props/<id>.png, manifest entry {anchor (footprint centre), size:[W,H], height}
building:  python art_tripo_props.py <glb> <id> --foot W H --height M --roof [--yaw deg] [--inset m]
           -> assets/roofs/<id>_WxH.png, manifest entry {anchor (footprint corner 0,0), size}; the model is stretched to the footprint.
--size S scales uniformly so the longest horizontal side is S metres. --long S: longest side on any axis is S metres.
--auto takes the footprint from the scaled bounding box (use with --yaw 45 for models that follow a 3/4 view picture).
snow:      python art_tripo_props.py <glb | .blend> <id> --snow      -> assets/props/<id>_snow.png: the prop that is there already, with snow
           on it (art_snow.py), exactly over the first picture. Size and turn are found from that picture and its manifest entry.
"""
import bpy, sys, os, math, json
from mathutils import Vector, Matrix
from PIL import Image
args = sys.argv[1:]
glb, pid = args[0], args[1]
def opt(name, n=1, default=None):
    if name in args:
        i = args.index(name)
        if n == 0: return True
        v = args[i + 1:i + 1 + n]
        return v[0] if n == 1 else v
    return default
FW, FH = [int(v) for v in opt('--foot', 2, ['1', '1'])]
YAW = float(opt('--yaw', 1, 0)); ROOF = bool(opt('--roof', 0, False)); SIZE = opt('--size'); HEIGHT = opt('--height'); DZ = float(opt('--z', 1, 0)); INSET = float(opt('--inset', 1, 0.0))
TEST = bool(opt('--test', 0, False)); AUTO = bool(opt('--auto', 0, False)); LONG = opt('--long')
PX = 67.882; SS = 2
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
if glb.endswith('.blend'):                       # a model built in Blender (tools/art_handcart.py) in place of a GLB
    bpy.ops.wm.open_mainfile(filepath=glb)
    KEEP_MAT = True
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=glb)
    KEEP_MAT = False
sc = bpy.context.scene
objs = [o for o in bpy.data.objects if o.type == 'MESH']
root = bpy.data.objects.new('root', None); sc.collection.objects.link(root)
for o in bpy.data.objects:
    if o.parent is None and o is not root: o.parent = root
SNOW = bool(opt('--snow', 0, False))
if SNOW:
    import numpy as np
    old = Image.open(os.path.join(ROOT, 'assets', 'props', pid + '.png')).convert('RGBA'); have = json.load(open(os.path.join(ROOT, 'assets', 'props', 'manifest.json')))[pid]
    assert have.get('s', 1) == SS, pid
    FW, FH = have['size']; HEIGHT = have['height']; SIZE = LONG = None; AUTO = ROOF = False
    seen = np.asarray(old.getchannel('A').resize((old.width // 8, old.height // 8), Image.BOX), float) / 255
    # a silhouette for every five degrees, from the corner points of the meshes: the turn whose outline fits the picture best
    P = np.concatenate([np.array([tuple(o.matrix_world @ v.co) for v in o.data.vertices]) for o in objs]); q = max(1, len(P) // 60000); P = P[::q]
    C = np.array([tuple(o.matrix_world @ Vector(c)) for o in objs for c in o.bound_box]); k = float(HEIGHT) / (C[:, 2].max() - C[:, 2].min()); P, C = P * k, C * k; P[:, 2] -= C[:, 2].min()
    ax, ay = have['anchor'][0] * SS / 8, have['anchor'][1] * SS / 8
    def fit(deg):
        c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg)); x = P[:, 0] * c - P[:, 1] * n; y = P[:, 0] * n + P[:, 1] * c; X = C[:, 0] * c - C[:, 1] * n; Y = C[:, 0] * n + C[:, 1] * c
        x = x - (X.min() + X.max()) / 2; y = -(y - (Y.min() + Y.max()) / 2)
        u = (ax + (x - y) * 48 * SS / 8).astype(int); v = (ay + ((x + y) * 24 - P[:, 2] * 58.79) * SS / 8).astype(int)
        m = np.zeros((seen.shape[0] + 2, seen.shape[1] + 2), bool); ok = (u >= 0) & (v >= 0) & (u < seen.shape[1]) & (v < seen.shape[0]); m[v[ok], u[ok]] = True
        m = m[:-2, :-2]; b = seen > .5; return ((m & b).sum() - (~ok).mean() * b.sum()) / (m | b).sum()
    F = {g: fit(g) for g in range(0, 360, 3)}; TURNS = [g for g in F if F[g] >= max(F[(g - 3) % 360], F[(g + 3) % 360]) and F[g] > max(F.values()) - .12]
    TURNS = sorted((max([g + d / 2 for d in range(-6, 7)], key=fit) for g in TURNS), key=fit)[-4:]; YAW = TURNS[-1]; TURNS = sorted(set(TURNS + [round(g / q) * q % 360 for g in TURNS for q in (45, 15)]))       # boxes fit several ways round: a small picture of each decides, below
root.rotation_euler = (0, 0, math.radians(YAW))
bpy.context.view_layer.update()
def bbox():
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            p = o.matrix_world @ Vector(c)
            for i in range(3): lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
    return lo, hi
lo, hi = bbox(); d = hi - lo
if ROOF:
    sx = (FW - 2 * INSET) / d.x; sy = (FH - 2 * INSET) / d.y; sz = float(HEIGHT) / d.z
else:
    s = float(SIZE) / max(d.x, d.y) if SIZE else (float(HEIGHT) / d.z if HEIGHT else 1.0); sx = sy = sz = s
    if LONG: sx = sy = sz = s = float(LONG) / max(d.x, d.y, d.z)        # --long S: longest side of the model (any axis) is S metres
    if AUTO:                                                             # --auto: footprint from the scaled bounding box
        FW = max(1, int(math.ceil(d.x * s - 0.45))); FH = max(1, int(math.ceil(d.y * s - 0.45)))
# scale in world axes (after yaw): wrap in another empty
outer = bpy.data.objects.new('outer', None); sc.collection.objects.link(outer); root.parent = outer
outer.scale = (sx, sy, sz); bpy.context.view_layer.update()
lo, hi = bbox()
# place: footprint in game coords [0,FW]x[0,FH] -> blender x in [0,FW], y in [-FH,0]; centre the model there, base on the ground
outer.location = (FW / 2 - (lo.x + hi.x) / 2, -FH / 2 - (lo.y + hi.y) / 2, -lo.z + DZ)
bpy.context.view_layer.update()
lo, hi = bbox(); height = hi.z
for mat in bpy.data.materials:
    if mat.use_nodes and not (KEEP_MAT and not any(n.type == 'TEX_IMAGE' for n in mat.node_tree.nodes)):      # materials made in Blender keep their own values
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value = 0.9
                if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.2
# screen bounds from bbox corners
cs = [(x, -y, z) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
sxs = [(x - y) * 48 for x, y, z in cs]; sys_ = [(x + y) * 24 - z * 58.79 for x, y, z in cs]
L_, R_, T_, B_ = math.floor(min(sxs)) - 4, math.ceil(max(sxs)) + 4, math.floor(min(sys_)) - 4, math.ceil(max(sys_)) + 4
W, H = R_ - L_, B_ - T_
if SNOW:
    L_ = int(round((FW / 2 - FH / 2) * 48 - have['anchor'][0])); T_ = int(round((FW / 2 + FH / 2) * 24 - have['anchor'][1])); R_, B_ = L_ + old.width // SS, T_ + old.height // SS; W, H = R_ - L_, B_ - T_
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48 if not TEST else 8; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'
sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.resolution_x = W * SS; sc.render.resolution_y = H * SS; sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
cd.type = 'ORTHO'; cd.sensor_fit = 'HORIZONTAL'; cd.ortho_scale = W / PX; cd.clip_end = 400
cam.rotation_euler = (math.radians(60), 0, math.radians(45)); Rm = cam.rotation_euler.to_matrix()
up, back, right = Rm @ Vector((0, 1, 0)), Rm @ Vector((0, 0, 1)), Rm @ Vector((1, 0, 0))
cam.location = right * ((L_ + R_) / 2 / PX) + up * (-(T_ + B_) / 2 / PX) + back * 150
def sun(dv, e, col, ang):
    ld = bpy.data.lights.new('s', 'SUN'); ld.energy = e; ld.color = col; ld.angle = math.radians(ang)
    lo_ = bpy.data.objects.new('s', ld); sc.collection.objects.link(lo_); lo_.rotation_euler = Vector(dv).normalized().to_track_quat('Z', 'Y').to_euler()
sun((-.64, -.27, .72), 3.2, (1, .95, .86), 14); sun((.85, -.45, .35), .8, (.8, .86, 1), 50)
wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True
wd.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.33, 0.36, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .55
tmp = '/tmp/tprop_%s.png' % pid
if SNOW:                                          # which way round? then the same picture with snow on it
    small = np.asarray(old.resize((old.width // 4, old.height // 4), Image.BOX), float) / 255; sc.render.resolution_percentage = 25; sc.cycles.samples = 6; sc.render.filepath = tmp
    def off(deg):
        root.rotation_euler = (0, 0, math.radians(deg)); outer.location = (0, 0, 0); bpy.context.view_layer.update(); a, b = bbox()
        outer.location = (FW / 2 - (a.x + b.x) / 2, -FH / 2 - (a.y + b.y) / 2, -a.z); bpy.context.view_layer.update()
        bpy.ops.render.render(write_still=True); t = np.asarray(Image.open(tmp).convert('RGBA').resize((small.shape[1], small.shape[0])), float) / 255
        return np.abs(t[..., :3] * t[..., 3:] - small[..., :3] * small[..., 3:]).mean() + np.abs(t[..., 3] - small[..., 3]).mean()
    D = {g: off(g) for g in TURNS}; YAW = min(D, key=D.get)
    for st in (1.0, .4):
        for g in (YAW - st, YAW + st): D[g] = off(g)
        YAW = min(D, key=D.get)
    off(YAW); print('turn', pid, YAW, 'off %.4f' % D[YAW], len(D), flush=True)
    sc.render.resolution_percentage = 100; sc.cycles.samples = 48
    import art_snow; art_snow.snow_all()
sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
im = Image.open(tmp).convert('RGBA')          # kept at SS: high resolution art, manifest "s"
if SNOW:
    A, B = np.asarray(im)[..., 3] > 140, np.asarray(old)[..., 3] > 140; k = (A & B).sum() / max(1, (A | B).sum())
    if k > .95: im.save(os.path.join(ROOT, 'assets', 'props', pid + '_snow.png'), optimize=True)
    print('snow', pid, 'fits %.3f' % k, '' if k > .95 else 'NOT SAVED', flush=True); sys.exit()
if TEST:
    bg = Image.new('RGBA', im.size, (70, 64, 58, 255)); bg.alpha_composite(im); bg.save('/tmp/tprop_test_%s.png' % pid); print('test', pid, im.size); sys.exit()
if ROOF:
    out = os.path.join(ROOT, 'assets', 'roofs'); name = '%s_%dx%d' % (pid, FW, FH); entry = {'anchor': [-L_, -T_], 'size': [FW, FH], 's': SS}
else:
    out = os.path.join(ROOT, 'assets', 'props'); name = pid
    cx, cy = (FW / 2 - FH / 2) * 48, (FW / 2 + FH / 2) * 24
    entry = {'anchor': [int(round(cx - L_)), int(round(cy - T_))], 'size': [FW, FH], 'height': round(height, 2), 's': SS}
os.makedirs(out, exist_ok=True)
im.save(os.path.join(out, name + '.png'))
import fcntl
mp = os.path.join(out, 'manifest.json')
with open(mp + '.lock', 'w') as lk:
    fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)) if os.path.exists(mp) else {}
    man[name] = entry; json.dump(man, open(mp, 'w'), indent=0)      # the layout the manifest is kept in: a new entry is a short diff
print('done', name, entry)
