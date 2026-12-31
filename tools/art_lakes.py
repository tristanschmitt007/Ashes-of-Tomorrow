"""Ponds and small lakes with modelled banks (the Stillwater kit, /mnt/project-files/stillwater/fertig) for the 2D map.

usage: python -I tools/art_lakes.py list | [--test] [--snow] <id> [<id> ...]        id = <set>_<basin>[_r]   (_r: turned by 90 degrees)

A lake is three pictures and an entry in assets/lakes/manifest.json, placed by scripts/world/ext/lakes.gd:
  <id>.webp    the bank and the bed, lying flat on the ground like a floor. Towards the outside it fades into the ground
               of the map, so it goes with any floor of its set.
  <id>_w.png   the water: red = depth (0 at the shore, 160 a good metre from it, 255 far out), green = how much of the pixel
               is water that nothing stands in front of. shaders/lake.gdshader paints the moving water from it.
  <id>_t.webp  everything on the bank that stands up (reeds, rocks, dead wood), cut into slices one tile deep, so that a
               figure behind the reeds is covered by them and one before them is not.
--snow: only the bank and what stands on it once more with snow on it, <id>_snow.webp and <id>_t_snow.webp, exactly over the first
(for the lakes of biomes with "snow" in data/biomes.json).
The entry: s (scale), anchor (the middle of the lake in the flat picture, logical px), size [w, h] and grid: for each tile
of the area around the middle "." free, "," bank (walkable, but nothing may be placed), "~" water, "#" rock or timber
(cover), "H" the same, higher than a man looks over.
slices: [x, y, w, h (in <id>_t), dx, dy (from the middle, logical px), key (x + y of the slice, in tiles)].
"""
import bpy, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image
from scipy import ndimage

KIT = os.environ.get('STILLWATER', '/mnt/project-files/stillwater/fertig/')
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'lakes')
PX = 67.882; SS = 2; WL = 0.108
SETS = {'oed': 'oedland', 'wald': 'wald', 'alp': 'alpen', 'kue': 'kueste', 'tod': 'todeszone'}
BASINS = ['coyote_spring', 'reed_pond', 'ash_hollow', 'sump_nine', 'ferry_lake', 'copper_quarry', 'splitwater', 'salt_mirror']
args = sys.argv[1:]; TEST = '--test' in args; SNOW = '--snow' in args; ids = [a for a in args if not a.startswith('--')]
if ids == ['list']:
    print(' '.join('%s_%s%s' % (s, b, r) for s in SETS for b in BASINS for r in ('', '_r'))); sys.exit(0)

def world(o): return np.array([o.matrix_world @ v.co for v in o.data.vertices])

def lake(lid):
    parts = lid.split('_'); turned = parts[-1] == 'r'; sid = parts[0]; name = '_'.join(parts[1:-1] if turned else parts[1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for f in (name + '.gltf', name + '_water.gltf'): bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, SETS[sid], f))
    root = bpy.data.objects.new('root', None); sc.collection.objects.link(root)
    for o in list(bpy.data.objects):
        if o.parent is None and o is not root: o.parent = root
    if turned: root.rotation_euler[2] = math.radians(90)
    bpy.context.view_layer.update()
    # the water apart from everything else (leaves that lie on it belong to the bank)
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        if len(o.data.materials) > 1:
            bpy.context.view_layer.objects.active = o; o.select_set(True)
            bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
            bpy.ops.object.select_all(action='DESELECT')
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    mname = lambda o: o.data.materials[0].name if o.data.materials else ''
    water = [o for o in meshes if mname(o).startswith('StillWater')]; bank = [o for o in meshes if o not in water]
    for m in bpy.data.materials:
        if m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    n.inputs['Roughness'].default_value = 0.9
                    if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.2
    if SNOW:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import art_snow; art_snow.snow_all(WL + 0.01)
    # ---- the frame
    rot = Matrix.Rotation(math.radians(45), 3, 'Z') @ Matrix.Rotation(math.radians(60), 3, 'X')
    right, up, back = np.array(rot.col[0]), np.array(rot.col[1]), np.array(rot.col[2])
    P = np.concatenate([world(o) for o in bank])
    u, v = P @ right * PX, -(P @ up) * PX
    x0, x1 = math.floor(u.min()) - 4, math.ceil(u.max()) + 4; y0, y1 = math.floor(v.min()) - 4, math.ceil(v.max()) + 4
    W, H = x1 - x0, y1 - y0; cu, cv = (x0 + x1) / 2, (y0 + y1) / 2
    sc.render.engine = 'CYCLES'; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.resolution_x, sc.render.resolution_y = W * SS, H * SS; sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'; sc.cycles.pixel_filter_type = 'BLACKMAN_HARRIS'
    cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam
    cam_d.type = 'ORTHO'; cam_d.ortho_scale = max(W, H) / PX; cam_d.clip_start = 0.1; cam_d.clip_end = 300
    cam.rotation_euler = rot.to_euler(); cam.location = Vector(right * cu / PX + up * -cv / PX + back * 80)
    def sun(nm, r, e, col, a):
        d = bpy.data.lights.new(nm, 'SUN'); d.energy = e; d.color = col; d.angle = math.radians(a)
        o = bpy.data.objects.new(nm, d); sc.collection.objects.link(o); o.rotation_euler = [math.radians(q) for q in r]
    sun('key', (50, 0, 135), 2.5, (1.0, 0.94, 0.84), 20); sun('fill', (60, 0, -20), 0.8, (0.75, 0.82, 1.0), 60); sun('rim', (-55, 0, 45), 0.8, (1.0, 0.9, 0.8), 30)
    w_ = bpy.data.worlds.new('w'); sc.world = w_; w_.use_nodes = True
    w_.node_tree.nodes['Background'].inputs[0].default_value = (0.36, 0.38, 0.42, 1); w_.node_tree.nodes['Background'].inputs[1].default_value = 0.7
    tmp = '/tmp/lake_%s%s' % (lid, '_snow' if SNOW else '')
    def shot(samples, exr=False):
        sc.cycles.samples = samples; s_ = sc.render.image_settings
        s_.file_format = 'OPEN_EXR' if exr else 'PNG'; s_.color_mode = 'RGBA'; s_.color_depth = '32' if exr else '8'
        sc.render.filepath = tmp + ('.exr' if exr else '.png'); bpy.ops.render.render(write_still=True)
        if not exr: return np.asarray(Image.open(sc.render.filepath).convert('RGBA')).astype(np.float32) / 255
        im = bpy.data.images.load(sc.render.filepath, check_existing=False); a = np.zeros(W * SS * H * SS * 4, np.float32); im.pixels.foreach_get(a)
        bpy.data.images.remove(im); return a.reshape(H * SS, W * SS, 4)[::-1]
    def emission(nm, build):
        m = bpy.data.materials.new(nm); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
        o = t.nodes.new('ShaderNodeOutputMaterial'); e = t.nodes.new('ShaderNodeEmission'); t.links.new(e.outputs[0], o.inputs[0]); build(t, e); return m
    for o in water: o.hide_render = True
    beauty = shot(8 if TEST else 40); print(lid, 'bank', W, H, flush=True)
    # ---- where every pixel lies in the world
    sc.view_layers[0].material_override = emission('pos', lambda t, e: t.links.new(t.nodes.new('ShaderNodeNewGeometry').outputs['Position'], e.inputs[0]))
    sc.cycles.filter_width = 0.01; pos = shot(1, True); sc.cycles.filter_width = 1.5
    sc.view_layers[0].material_override = emission('white', lambda t, e: None)
    for o in water: o.hide_render = False
    for o in bank: o.is_holdout = True
    cover = shot(16)[:, :, 3]
    sc.view_layers[0].material_override = None
    # ---- the ground plan: 5 cm squares, seen from straight above
    from mathutils.bvhtree import BVHTree
    def tree(objs):
        V, F, n = [], [], 0
        for o in objs:
            o.data.calc_loop_triangles(); M = o.matrix_world; V += [M @ q.co for q in o.data.vertices]; F += [tuple(i + n for i in t.vertices) for t in o.data.loop_triangles]; n += len(o.data.vertices)
        return BVHTree.FromPolygons(V, F)
    bed = [o for o in bank if mname(o).startswith('dust')]; hard = [o for o in bank if o not in bed and not mname(o).startswith('Dry veg')]      # rock, basalt, timber, rust
    X = int(math.ceil(np.abs(P[:, 0]).max())) + 1; Y = int(math.ceil(np.abs(P[:, 1]).max())) + 1; C = 0.05
    gx = np.arange(-X + C / 2, X, C); gy = np.arange(-Y + C / 2, Y, C)            # Blender axes; the map's y is -y
    def plan(objs):
        t = tree(objs); a = np.full((len(gy), len(gx)), -9.0, np.float32)
        for j, y in enumerate(gy):
            for i, x in enumerate(gx):
                h = t.ray_cast(Vector((x, y, 20.0)), Vector((0, 0, -1)))[0]
                if h is not None: a[j, i] = h.z
        return a
    ground = plan(bed); solid = plan(hard); wet = plan(water)
    iswater = (wet > -1) & (ground < WL)
    shore = ndimage.distance_transform_edt(ndimage.binary_fill_holes(iswater)) * C
    onbank = ndimage.binary_closing(ground > -1, iterations=6); inner = ndimage.distance_transform_edt(np.pad(onbank, 2))[2:-2, 2:-2] * C
    def look(a, x, y):                                                               # value of a ground plan at world positions
        return ndimage.map_coordinates(a, [(y + Y) / C - 0.5, (x + X) / C - 0.5], order=1, mode='nearest')
    hit = pos[:, :, 3] > 0.5; z = np.where(hit, pos[:, :, 2], 0.0)
    fade = np.clip((look(inner, pos[:, :, 0], pos[:, :, 1]) - 0.05) / 0.75, 0, 1); rng = np.random.RandomState(3)
    n = ndimage.gaussian_filter(rng.rand(H * SS, W * SS), 5 * SS); n = (n - n.min()) / (n.max() - n.min())
    fade = np.clip(fade * 1.5 - 0.5 * n, 0, 1); fade = fade * fade * (3 - 2 * fade)
    over = z - np.maximum(0.0, look(np.maximum(ground, 0.0), pos[:, :, 0], pos[:, :, 1]))
    stands = hit & (over > 0.10)
    a = beauty[:, :, 3] * np.where(stands, 1.0, np.where(hit, fade, 0.0)); a = np.where(hit, a, np.minimum(beauty[:, :, 3], ndimage.maximum_filter(a, 3)))
    flat = np.dstack([beauty[:, :, :3], a])
    # ---- water
    vv, uu = np.mgrid[0:H * SS, 0:W * SS].astype(np.float32); uu = (uu + 0.5) / SS + x0; vv = (vv + 0.5) / SS + y0
    B = np.linalg.inv(np.array([[right[0], right[1]], [up[0], up[1]]])); ru, rv = uu / PX - WL * right[2], -vv / PX - WL * up[2]
    wx, wy = B[0, 0] * ru + B[0, 1] * rv, B[1, 0] * ru + B[1, 1] * rv
    depth = 1.0 - np.exp(-look(shore, wx, wy) / 1.2)
    # ---- what stands, cut into slices one tile deep
    key = np.floor(pos[:, :, 0] - pos[:, :, 1]).astype(int)                          # map x + y
    lab = ndimage.maximum_filter(np.where(stands, key + 1000, 0), 3); s2 = np.where(stands, key + 1000, np.where(~hit & (beauty[:, :, 3] > 0.02), lab, 0))
    slices = []; cuts = []
    for k in sorted(set(np.unique(s2)) - {0}):
        m = s2 == k
        if m.sum() < 30: continue
        ys, xs = np.where(m); bx0, bx1, by0, by1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        c = np.dstack([beauty[by0:by1, bx0:bx1, :3], beauty[by0:by1, bx0:bx1, 3] * m[by0:by1, bx0:bx1]]); cuts.append((c, bx0 / SS + x0, by0 / SS + y0, int(k) - 1000))
    # ---- which tiles are what (map axes)
    rows = []
    for ty in range(-Y, Y):
        row = ''
        for tx in range(-X, X):
            j0 = int(round((-(ty + 1) + Y) / C)); i0 = int(round((tx + X) / C)); q = (slice(j0, j0 + 20), slice(i0, i0 + 20))
            up_ = solid[q] - np.maximum(ground[q], 0)
            row += 'H' if (up_ > 1.50).mean() > 0.35 else '#' if (up_ > 0.40).mean() > 0.30 else '~' if iswater[q].mean() > 0.40 else ',' if (onbank[q].mean() > 0.35) else '.'
        rows.append(row)
    im8 = lambda f: Image.fromarray((np.clip(f, 0, 1) * 255 + 0.5).astype(np.uint8))
    if TEST:
        bg = np.dstack([np.full(a.shape, v_) for v_ in (0.33, 0.29, 0.23)]); bg = bg * (1 - a[:, :, None]) + flat[:, :, :3] * a[:, :, None]
        wc = np.array([0.10, 0.16, 0.17]) * (1 - depth[:, :, None]) * 1.8 + np.array([0.05, 0.09, 0.10]) * depth[:, :, None]; k_ = (cover * (0.6 + 0.38 * depth))[:, :, None]; bg = bg * (1 - k_) + wc * k_
        t = im8(bg); t.thumbnail((1800, 1400)); t.save('/tmp/lake_test_%s.jpg' % lid, quality=88); print('\n'.join(rows)); print('slices', len(cuts)); return
    os.makedirs(OUT, exist_ok=True)
    im8(flat).save(os.path.join(OUT, lid + ('_snow' if SNOW else '') + '.webp'), 'WEBP', quality=90, method=4, alpha_quality=100)
    if not SNOW: im8(np.dstack([depth, cover, np.zeros_like(depth)])).save(os.path.join(OUT, lid + '_w.png'), optimize=True)
    order = sorted(range(len(cuts)), key=lambda i: -cuts[i][0].shape[0]); MW = 4096; x = y = rh = 0; place = {}
    for i in order:
        h_, w2 = cuts[i][0].shape[:2]
        if x + w2 > MW: x = 0; y += rh + 4; rh = 0
        place[i] = (x, y); x += w2 + 4; rh = max(rh, h_)
    atlas = np.zeros((max(4, y + rh), MW if y > 0 else max(4, x), 4), np.float32)
    for i, (c, dx, dy, k) in enumerate(cuts):
        px, py = place[i]; atlas[py:py + c.shape[0], px:px + c.shape[1]] = c; slices.append([px, py, c.shape[1], c.shape[0], round(float(dx), 1), round(float(dy), 1), k])
    im8(atlas).save(os.path.join(OUT, lid + ('_t_snow' if SNOW else '_t') + '.webp'), 'WEBP', quality=90, method=4, alpha_quality=100)
    if SNOW:
        was = json.load(open(os.path.join(OUT, 'manifest.json')))[lid]
        assert was['slices'] == slices and was['anchor'] == [-x0, -y0], 'cut differently: %s' % lid
        print('snow', lid, flush=True); return
    import fcntl
    mp = os.path.join(OUT, 'manifest.json')
    with open('/tmp/lakes_manifest.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)) if os.path.exists(mp) else {}
        man[lid] = {'s': SS, 'anchor': [-x0, -y0], 'size': [2 * X, 2 * Y], 'grid': rows, 'slices': slices}
        with open(mp, 'w') as fh: fh.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(k), json.dumps(man[k])) for k in sorted(man)) + '\n}\n')
    print('done', lid, W, H, 'slices', len(slices), flush=True)

for i_ in ids: lake(i_)
