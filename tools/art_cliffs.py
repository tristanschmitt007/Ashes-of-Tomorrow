"""Render cliff walls into prop sprites (projection and suns of tools/art_tripo_props.py).

Two kits that are never mixed on one map:
  gulch  the free-standing mesa walls for wasteland (oedland_*) and dead zone (todeszone_*): 8 m pieces whose rim rocks
         reach past both ends, so neighbouring sprites overlap. Their vertex colours carry the shading (the glTF
         importer multiplies them into the base colour).
  tripo  the one-sided rock faces for mountains, forest and hills. They come as short segments with numbered cuts
         (s1 0|1, s2 1|2, s3 2|3 and their mirrors); a panel is a chain that starts and ends on cut 0, so any panel
         joins any other. A slice of the neighbouring panel is rendered at each end: the sprites overlap there with
         the same rock and no seam shows.

A piece is anchored by its origin, never by its bounding box. Orientation "x": the wall runs along the map's x axis and
shows its front to +y (the north edge of a map). Orientation "y": it runs along y and shows its front to +x (west edge).

  python -I tools/art_cliffs.py list                 ids of all sprites
  python -I tools/art_cliffs.py <id> [--test]        one sprite -> assets/props/<id>.png and its manifest entry
"""
import bpy, bmesh, sys, os, math, json
from mathutils import Vector, Matrix
from PIL import Image

GULCH = os.environ.get('CLIFF_GULCH', '/mnt/project-files/gulch/waende_fertig/')
TRIPO = os.environ.get('CLIFF_TRIPO', '/mnt/project-files/assets/tripo/gelaende/kacheln/')
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PX = 67.882; SS = 2
OVERLAP = 0.35                                    # metres of the neighbouring panel rendered at each end (tripo)

# tripo walls: file stem, scale (metres per model unit), depth of the footprint in tiles, panels
TRIPO_SETS = {
    'alp':    ('fels_01_alpenwand', 8.3333, 8, {'a': ['s1', 's1_m'], 'b': ['s1', 's2', 's2_m', 's1_m']}),
    'alp2':   ('fels_02_alpenwand2', 14.2857, 3, {'a': ['s1', 's1_m'], 'b': ['s1', 's2', 's3', 's3_m', 's2_m', 's1_m']}),
    'niche':  ('fels_03_alpen_bunkernische', 16.6667, 6, {'a': ['s1', 's2', 's2_m', 's1_m']}),
    'moss':   ('fels_04_mooswand', 14.2857, 3, {'a': ['s1', 's1_m'], 'b': ['s1', 's2', 's2_m', 's1_m'], 'c': ['s1', 's2', 's3', 's3_m', 's2_m', 's1_m']}),
    'blocks': ('fels_05_moosbloecke', 14.2857, 4, {'a': ['s1', 's1_m'], 'b': ['s1', 's2', 's3', 's3_m', 's2_m', 's1_m']}),
    'slope':  ('fels_06_grashang', 17.8571, 3, {'a': ['s1', 's1_m'], 'b': ['s1', 's2', 's2_m', 's1_m']}),
}
GULCH_PIECES = [('wall', 8, 4), ('shelves', 8, 4), ('low', 8, 4), ('terrace', 8, 4), ('cap', 5, 4), ('spire', 4, 4), ('rubble', 4, 2)]

def specs():
    S = {}
    for st, short in (('oedland', 'oed'), ('todeszone', 'tod')):
        pieces = list(GULCH_PIECES) + ([('basalt_wall', 8, 4)] if st == 'todeszone' else [])
        for role, L, D in pieces:
            for o in 'xy':
                if role in ('spire', 'rubble') and o == 'y': continue          # round things: one view is enough
                S['cl_%s_%s_%s' % (short, role, o)] = {'kit': 'gulch', 'o': o, 'len': L, 'depth': D, 'centre': True, 'scale': 1.0,
                    'pieces': [(GULCH + '%s_%s.glb' % (st, role), 0.0)], 'slices': []}
    for key, (stem, sc, D, panels) in TRIPO_SETS.items():
        meta = json.load(open(TRIPO + stem + '.json'))
        seg = {s['file'][len(stem) + 1:]: float(s['length']) for s in meta['segments']}
        for pn, chain in panels.items():
            x = 0.0; pcs = []
            for s in chain:
                pcs.append((TRIPO + '%s_%s.glb' % (stem, s), x)); x += seg[s] * sc
            L = int(round(x))
            assert abs(L - x) < 0.02, (key, pn, x)
            sl = [(TRIPO + stem + '_s1_m.glb', -seg['s1_m'] * sc, -OVERLAP, 0.0),      # the panel before ends on s1_m,
                  (TRIPO + stem + '_s1.glb', x, x, x + OVERLAP)]                     # the one after starts with s1
            for o in 'xy':
                S['cl_%s_%s_%s' % (key, pn, o)] = {'kit': 'tripo', 'o': o, 'len': L, 'depth': D, 'centre': False, 'scale': sc,
                    'pieces': pcs, 'slices': sl, 'zmax': float(meta['z_max']) * sc, 'h': float(meta['height']) * sc}
        # where a wall stops inside the picture it turns away from the map: the outer corner at the east end of a north
        # wall, and its mirror image at the south end of a west wall. Both join cut 0, like every panel.
        ce = float(meta['ecke_aussen']['c']) * sc + float(meta['z_max']) * sc
        S['cl_%s_end_x' % key] = {'kit': 'tripo', 'o': 'x', 'len': int(math.ceil(ce)), 'depth': D, 'centre': False, 'scale': sc, 'end': 1,
            'pieces': [(TRIPO + stem + '_ecke_aussen.glb', 0.0)], 'slices': [(TRIPO + stem + '_s1_m.glb', -seg['s1_m'] * sc, -OVERLAP, 0.0)], 'zmax': float(meta['z_max']) * sc}
        S['cl_%s_end_y' % key] = {'kit': 'tripo', 'o': 'y', 'len': int(math.ceil(ce)), 'depth': D, 'centre': False, 'scale': sc, 'end': -1,
            'pieces': [(TRIPO + stem + '_ecke_aussen.glb', 0.0)], 'slices': [(TRIPO + stem + '_s1.glb', 0.0, 0.0, OVERLAP)], 'zmax': float(meta['z_max']) * sc}
    return S

if __name__ == '__main__':
    args = sys.argv[1:]
    S = specs()
    if not args or args[0] == 'list':
        for k, v in S.items(): print(k, v['len'], v['depth'])
        sys.exit()
    pid = args[0]; TEST = '--test' in args
    sp = S[pid]
    L = sp['len']; D = sp['depth']; sc_ = sp['scale']
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scn = bpy.context.scene
    holder = bpy.data.objects.new('holder', None); scn.collection.objects.link(holder)

    def load(path, xoff, cut=None, mirror=False):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in before]
        grp = bpy.data.objects.new('g', None); scn.collection.objects.link(grp)
        for o in new:
            if o.parent is None: o.parent = grp
        grp.scale = (-sc_ if mirror else sc_, sc_, sc_); grp.location = (xoff, 0, 0); grp.parent = holder
        bpy.context.view_layer.update()
        if cut is not None:                       # keep only lo <= x <= hi (holder space, before the turn)
            lo, hi = cut
            for o in new:
                if o.type != 'MESH': continue
                bm = bmesh.new(); bm.from_mesh(o.data)
                inv = o.matrix_world.inverted()
                for xc, nrm in ((lo, Vector((-1, 0, 0))), (hi, Vector((1, 0, 0)))):
                    co = inv @ Vector((xc, 0, 0)); no = (inv.to_3x3().transposed().inverted() @ nrm).normalized()
                    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
                    bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, clear_outer=True)
                bm.to_mesh(o.data); bm.free(); o.data.update()
        return new
    for path, xoff in sp['pieces']: load(path, xoff, None, sp.get('end', 0) == -1)
    for path, xoff, lo, hi in sp['slices']: load(path, xoff, (lo, hi))
    objs = [o for o in bpy.data.objects if o.type == 'MESH']

    # footprint in game tiles and where the kit origin lies in it
    if sp['o'] == 'x':
        FW, FH = L, D; yaw = 0.0
        org = (L / 2.0 if sp['centre'] else 0.0, D / 2.0)
        if sp['kit'] == 'tripo': org = (0.0, D - sp['zmax'] - 0.1)          # the foot of the face ends at the footprint's front row
    else:
        FW, FH = D, L; yaw = 90.0
        org = (D / 2.0, L / 2.0 if sp['centre'] else float(L))
        if sp['kit'] == 'tripo': org = (D - sp['zmax'] - 0.1, 0.0 if sp.get('end', 0) == -1 else float(L))
    holder.rotation_euler = (0, 0, math.radians(yaw))
    holder.location = (org[0], -org[1], 0)          # game (x, y) = blender (x, -y)
    bpy.context.view_layer.update()

    for mat in bpy.data.materials:
        if not mat.use_nodes: continue
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value = 0.92
                if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.15

    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        mw = o.matrix_world; n = len(o.data.vertices)
        co = [0.0] * (n * 3); o.data.vertices.foreach_get('co', co)
        for j in range(0, n, 5):
            p = mw @ Vector(co[j * 3:j * 3 + 3])
            for i in range(3): lo[i] = min(lo[i], p[i]); hi[i] = max(hi[i], p[i])
    height = hi.z
    cs = [(x, -y, z) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]
    sxs = [(x - y) * 48 for x, y, z in cs]; sys_ = [(x + y) * 24 - z * 58.79 for x, y, z in cs]
    L_, R_, T_, B_ = math.floor(min(sxs)) - 6, math.ceil(max(sxs)) + 6, math.floor(min(sys_)) - 6, math.ceil(max(sys_)) + 6
    W, H = R_ - L_, B_ - T_
    scn.render.engine = 'CYCLES'; scn.cycles.samples = 40 if not TEST else 6; scn.cycles.use_denoising = True; scn.cycles.device = 'CPU'
    scn.render.threads_mode = 'FIXED'; scn.render.threads = 2
    k = 0.5 if TEST else 1.0
    scn.render.resolution_x = int(W * SS * k); scn.render.resolution_y = int(H * SS * k); scn.render.film_transparent = True
    scn.view_settings.view_transform = 'Standard'
    cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); scn.collection.objects.link(cam); scn.camera = cam
    cd.type = 'ORTHO'; cd.sensor_fit = 'HORIZONTAL'; cd.ortho_scale = W / PX; cd.clip_end = 600
    cam.rotation_euler = (math.radians(60), 0, math.radians(45)); Rm = cam.rotation_euler.to_matrix()
    up, back, right = Rm @ Vector((0, 1, 0)), Rm @ Vector((0, 0, 1)), Rm @ Vector((1, 0, 0))
    cam.location = right * ((L_ + R_) / 2 / PX) + up * (-(T_ + B_) / 2 / PX) + back * 250
    def sun(dv, e, col, ang):
        ld = bpy.data.lights.new('s', 'SUN'); ld.energy = e; ld.color = col; ld.angle = math.radians(ang)
        lo_ = bpy.data.objects.new('s', ld); scn.collection.objects.link(lo_); lo_.rotation_euler = Vector(dv).normalized().to_track_quat('Z', 'Y').to_euler()
    sun((-.64, -.27, .72), 3.2, (1, .95, .86), 14); sun((.85, -.45, .35), .8, (.8, .86, 1), 50)
    wd = bpy.data.worlds.new('w'); scn.world = wd; wd.use_nodes = True
    wd.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.33, 0.36, 1); wd.node_tree.nodes['Background'].inputs[1].default_value = .55
    tmp = '/tmp/cliff_%s.png' % pid
    scn.render.filepath = tmp; bpy.ops.render.render(write_still=True)
    im = Image.open(tmp).convert('RGBA')
    if TEST:
        bg = Image.new('RGBA', im.size, (70, 64, 58, 255)); bg.alpha_composite(im); bg.convert('RGB').save('/tmp/cliff_test_%s.jpg' % pid, quality=88)
        print('test', pid, im.size, 'foot', FW, FH, 'height %.2f' % height, 'lo', [round(v, 2) for v in lo], 'hi', [round(v, 2) for v in hi]); sys.exit()
    out = os.path.join(ROOT, 'assets', 'props')
    cx, cy = (FW / 2 - FH / 2) * 48, (FW / 2 + FH / 2) * 24
    entry = {'anchor': [int(round(cx - L_)), int(round(cy - T_))], 'size': [FW, FH], 'height': round(height, 2), 's': SS}
    im.save(os.path.join(out, pid + '.png'))
    import fcntl
    mp = os.path.join(out, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp))
        man[pid] = entry; json.dump(man, open(mp, 'w'), indent=0)
    print('done', pid, entry)
