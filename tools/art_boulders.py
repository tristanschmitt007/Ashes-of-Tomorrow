"""Boulders and stones for every region, taken out of the banks of the Stillwater lakes (/mnt/project-files/stillwater/fertig), so
that the rocks lying about are of the same stone as the rocks round the water.

usage: python -I tools/art_boulders.py [--test] [--snow] [set ...]          set: oed wald alp kue tod
Writes assets/props/rk_<set>_<a..h>.png and their manifest entries: a, b, g, h big (2 x 2 tiles; h is another stone), c, d a man could sit on (1 x 1),
e, f a few stones (1 x 1, walkable). The old beige rock_large and rock_small get the pictures of oed_a and oed_e.
--snow: only a second picture of each, with snow on it: rk_<set>_<x>_snow.png, exactly over the first (alp is the set that needs it).
"""
import bpy, sys, os, math, json, collections
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image
KIT = os.environ.get('STILLWATER', '/mnt/project-files/stillwater/fertig/')
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'props')
PX = 67.882; SS = 3
SETS = {'oed': 'oedland', 'wald': 'wald', 'alp': 'alpen', 'kue': 'kueste', 'tod': 'todeszone'}
# (lake the stone is from, its rank by volume there, turn in degrees, scale, x, y) in metres round the middle of the prop
BIG = {
 'a': [('copper_quarry', 19, 60, 0.92, 0, 0), ('coyote_spring', 3, 80, 0.55, 0.74, 0.60), ('splitwater', 21, 10, 0.5, -0.62, 0.78), ('splitwater', 25, 60, 0.5, 0.22, 0.98)],
 'b': [('copper_quarry', 12, 30, 0.84, -0.05, 0), ('splitwater', 7, 40, 0.42, 0.72, 0.55), ('sump_nine', 7, 200, 0.7, -0.55, 0.86)],
 'c': [('splitwater', 2, 120, 0.60, 0, 0), ('sump_nine', 11, 0, 0.6, 0.38, 0.36)],
 'd': [('splitwater', 0, 30, 0.58, -0.04, 0), ('splitwater', 22, 90, 0.42, 0.42, 0.28), ('splitwater', 23, 20, 0.34, -0.30, 0.44)],
 'g': [('copper_quarry', 24, 200, 1.0, 0, -0.05), ('copper_quarry', 23, 10, 0.42, 0.62, 0.62), ('splitwater', 25, 0, 0.6, -0.30, 0.90)],
 'h': [('salt_mirror', 1, 30, 0.72, -0.15, -0.20), ('ash_hollow', 1, 80, 0.62, 0.66, 0.30), ('ash_hollow', 14, 10, 0.55, -0.25, 0.78)],
 'e': [('reed_pond', 9, 0, 0.62, -0.12, 0.05), ('reed_pond', 13, 70, 0.62, 0.22, 0.12), ('reed_pond', 15, 140, 0.6, 0.05, -0.24), ('reed_pond', 22, 30, 0.6, 0.34, -0.12), ('reed_pond', 24, 0, 0.6, -0.36, 0.24)],
 'f': [('reed_pond', 10, 210, 0.66, 0.10, -0.02), ('reed_pond', 16, 20, 0.6, -0.26, 0.10), ('reed_pond', 21, 100, 0.6, 0.30, 0.26), ('reed_pond', 25, 0, 0.7, -0.10, 0.32), ('reed_pond', 20, 60, 0.6, -0.36, -0.16)],
}
SIZE = {k: [2, 2] for k in 'abgh'}
args = sys.argv[1:]; TEST = '--test' in args; SNOW = '--snow' in args; sets = [a for a in args if not a.startswith('--')] or list(SETS)

def stones(o):
    """The loose stones of a lake, biggest first: lists of polygon indices."""
    me = o.data; mats = [m.name.split('.')[0] for m in me.materials]
    V = np.array([o.matrix_world @ v.co for v in me.vertices]); u, inv = np.unique(np.round(V * 2000).astype(np.int64), axis=0, return_inverse=True); inv = inv.ravel(); par = np.arange(len(u))
    def f(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    first = {}
    for p in me.polygons:
        if mats[p.material_index] not in ('rock', 'basalt'): continue
        vs = [inv[i] for i in p.vertices]; r = f(vs[0])
        for x in vs[1:]: par[f(x)] = r
        first[p.index] = vs[0]
    g = collections.defaultdict(list)
    for pi, v in first.items(): g[f(v)].append(pi)
    def vol(ps):
        q = np.concatenate([V[list(me.polygons[i].vertices)] for i in ps]); d = q.max(0) - q.min(0); return d[0] * d[1] * d[2]
    return sorted(g.values(), key=lambda ps: -vol(ps)), V

def cut(o, polys, V, name):
    """A mesh of its own from some polygons of o, standing on the ground round its own middle."""
    me = o.data; idx = {}; vs = []; fs = []; uv = []; col = []; uvl = me.uv_layers.active.data; ca = me.color_attributes.active_color if len(me.color_attributes) else None
    for pi in polys:
        p = me.polygons[pi]; f = []
        for li in p.loop_indices:
            vi = me.loops[li].vertex_index
            if vi not in idx: idx[vi] = len(vs); vs.append(V[vi])
            f.append(idx[vi]); uv.append(tuple(uvl[li].uv)); col.append(tuple(ca.data[li if ca.domain == 'CORNER' else vi].color) if ca else (1, 1, 1, 1))
        fs.append(f)
    vs = np.array(vs); c = (vs.max(0) + vs.min(0)) / 2; vs = vs - [c[0], c[1], vs[:, 2].min() + 0.06 * (vs[:, 2].max() - vs[:, 2].min())]
    m = bpy.data.meshes.new(name); m.from_pydata(vs.tolist(), [], fs); m.uv_layers.new(name=me.uv_layers.active.name)
    for i, t in enumerate(uv): m.uv_layers[0].data[i].uv = t
    if ca:
        a = m.color_attributes.new(ca.name, 'FLOAT_COLOR', 'CORNER')
        for i, t in enumerate(col): a.data[i].color = t
        m.color_attributes.active_color = a
    m.materials.append(me.materials[me.polygons[polys[0]].material_index]); m.update(); return m

for sid in sets:
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; lib = {}
    for n in sorted({s[0] for v in BIG.values() for s in v}):
        bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, SETS[sid], n + '.gltf'))
        o = [x for x in bpy.context.selected_objects if x.type == 'MESH'][0]; S, V = stones(o)
        for k in {s[1] for v in BIG.values() for s in v if s[0] == n}: lib[(n, k)] = cut(o, S[k], V, '%s_%d' % (n, k))
        for x in list(bpy.context.selected_objects): bpy.data.objects.remove(x)
    for m in bpy.data.materials:
        if m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED': n.inputs['Roughness'].default_value = 0.92
    if SNOW:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import art_snow; art_snow.snow_all()
    rot = Matrix.Rotation(math.radians(45), 3, 'Z') @ Matrix.Rotation(math.radians(60), 3, 'X'); right, up, back = (np.array(rot.col[i]) for i in range(3))
    sc.render.engine = 'CYCLES'; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; sc.cycles.samples = 16 if TEST else 64
    sc.render.film_transparent = True; sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam; cam_d.type = 'ORTHO'; cam_d.clip_end = 200; cam.rotation_euler = rot.to_euler()
    suns = []
    for r, e, col, a in (((50, 0, 135), 2.5, (1.0, 0.94, 0.84), 20), ((60, 0, -20), 0.8, (0.75, 0.82, 1.0), 60), ((-55, 0, 45), 0.8, (1.0, 0.9, 0.8), 30)):
        d = bpy.data.lights.new('s', 'SUN'); d.energy = e; d.color = col; d.angle = math.radians(a); o = bpy.data.objects.new('s', d); sc.collection.objects.link(o); o.rotation_euler = [math.radians(q) for q in r]; suns.append(o)
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (0.36, 0.38, 0.42, 1); bg.inputs[1].default_value = 0.7
    bpy.ops.mesh.primitive_plane_add(size=14); plane = bpy.context.object
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; tests = []
    for name, parts in BIG.items():
        objs = []
        for n, k, ang, s, x, y in parts:
            o = bpy.data.objects.new('r', lib[(n, k)]); sc.collection.objects.link(o); o.scale = (s, s, s); o.rotation_euler[2] = math.radians(ang); o.location = (x, -y, 0); objs.append(o)      # (map y runs the other way)
        bpy.context.view_layer.update(); P = np.concatenate([np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in objs]); u, v = P @ right * PX, -(P @ up) * PX
        x0, x1, y0, y1 = math.floor(u.min()) - 14, math.ceil(u.max()) + 14, math.floor(v.min()) - 5, math.ceil(v.max()) + 14; W, H = x1 - x0, y1 - y0
        sc.render.resolution_x, sc.render.resolution_y = W * SS, H * SS; cam_d.ortho_scale = max(W, H) / PX; cam.location = Vector(right * (x0 + x1) / 2 / PX - up * (y0 + y1) / 2 / PX + back * 60)
        def shot():
            sc.render.filepath = '/tmp/boulder_%s.png' % sid; bpy.ops.render.render(write_still=True); return np.asarray(Image.open(sc.render.filepath).convert('RGBA')).astype(np.float32) / 255
        plane.is_shadow_catcher = False; plane.is_holdout = True; body = shot()
        # the ground is a little darker round the foot: what the stones take of the light of the sky, no shadow of the sun
        plane.is_holdout = False; plane.is_shadow_catcher = True
        for s in suns: s.hide_render = True
        for o in objs: o.visible_camera = False
        sh = shot()[:, :, 3]
        for s in suns: s.hide_render = False
        a = body[:, :, 3:]; vy, vx = np.mgrid[0:H * SS, 0:W * SS]; rim = np.clip(np.minimum(np.minimum(vx, W * SS - 1 - vx), np.minimum(vy, H * SS - 1 - vy)) / (12.0 * SS), 0, 1)      # nothing of it at the edge of the picture: on snow one would see the frame
        k = np.clip(sh * 0.85 - 0.03, 0, 0.6)[:, :, None] * (1 - a) * (rim * rim * (3 - 2 * rim))[:, :, None]; al = a + k; rgb = np.where(al > 0, body[:, :, :3] * a / np.maximum(al, 1e-4), 0)
        if sid == 'wald':                          # the green of the kit is mint; moss and wet stone are duller
            g = (rgb @ np.array([0.3, 0.59, 0.11], np.float32))[:, :, None]; rgb = (g + (rgb - g) * 0.55) * np.array([0.93, 0.90, 0.80], np.float32)
        im = Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA'); names = ['rk_%s_%s' % (sid, name)] + ({'a': ['rock_large'], 'e': ['rock_small']}.get(name, []) if sid == 'oed' else [])
        if TEST: tests.append(im)
        elif SNOW:
            for nm in names:
                assert Image.open(os.path.join(OUT, nm + '.png')).size == im.size, nm; im.save(os.path.join(OUT, nm + '_snow.png'), optimize=True)
        else:
            import fcntl
            for nm in names: im.save(os.path.join(OUT, nm + '.png'), optimize=True)
            with open('/tmp/props_manifest.lock', 'w') as lk:
                fcntl.flock(lk, fcntl.LOCK_EX); mp = os.path.join(OUT, 'manifest.json'); man = json.load(open(mp))
                for nm in names: man[nm] = {'anchor': [-x0, -y0], 'size': SIZE.get(name, [1, 1]), 'height': round(float(P[:, 2].max()), 2), 's': SS}
                open(mp, 'w').write(json.dumps(dict(sorted(man.items())), indent=0))
        for o in objs: bpy.data.objects.remove(o)
        print('done', names, W, H, round(float(P[:, 2].max()), 2), flush=True)
    if TEST:
        W = sum(t.width for t in tests); H = max(t.height for t in tests); o = Image.new('RGBA', (W, H), (84, 76, 62, 255)); x = 0
        for t in tests: o.alpha_composite(t, (x, H - t.height)); x += t.width
        o.convert('RGB').save('/tmp/boulders_%s.jpg' % sid, quality=90)
