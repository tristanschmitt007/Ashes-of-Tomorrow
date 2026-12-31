"""Weapons as they are held: one picture set per hand model, laid over a figure's hand by the game (scripts/world/actor.gd).

usage: python art_hands.py [--src DIR] [--test] [id ...]        (no id: all)

A figure's sheet does not contain its weapon. tools/art_tripo_chars.py --hands writes, for every frame of every figure,
where the hand is, which way it points and whether the body hides it (assets/chars/hands.json); this tool renders each
weapon once in every direction it can point: 24 headings x 7 pitches (straight down to straight up), seen by the same
camera and lit by the same lamps as the figures. The picture of a direction is one tile of <id>.webp; the grip is the
middle of the tile. So every weapon can be shown on every figure, in every pose, without rendering figure x weapon.

MODELS: id -> (source, length in metres, hold, where the hand grips, tile size in logical px)
  source   a model in --src (default /mnt/project-files/assets/tripo/ausruestung, the "_godot.glb" files) with the
           direction its muzzle or tip points in the file, or the name of a builder in this file ("make:...")
  hold     gun1  one hand, barrel along the hand; held out in the forward hand when the figure aims
           gun2  long gun, lies towards the other hand when aiming, carried level at the side otherwise
           melee swung, stands up out of the fist           fist  in or on the right hand, along it (glove, grenade)
  grip     (a, b): a from the rear end (0) to the tip (1), b above (+) or below (-) the middle, in lengths
"""
import bpy, bmesh, sys, os, math, json
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image

args = [a for a in sys.argv[1:] if a != '--']
def opt(name, default=None):
    if name in args:
        i = args.index(name)
        return args[i + 1] if i + 1 < len(args) and not args[i + 1].startswith('--') else True
    return default
SRC = opt('--src', '/mnt/project-files/assets/tripo/ausruestung'); TEST = bool(opt('--test', False))
ids = [a for i, a in enumerate(args) if not a.startswith('--') and (i == 0 or args[i - 1] != '--src')]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'hands')
PX = 67.882; SS = 2; NYAW = 24; NPITCH = 7
GRID = {'head': (36, 13)}               # what is worn on the head turns with it in finer steps: 36 headings x 13 pitches
TONE = {'helm_goggles': 0.80, 'hood': 0.78}     # how much of its brightness a pale model keeps beside the dark figures

MODELS = {
    # id            source                              tip in the file   length  hold     grip            tile
    'pistol':      ('make:pistol',                      None,             0.25,  'gun1',  (0.20, -0.20),   48),
    'revolver':    ('eigen_01_revolver',                (0, -1, 0),       0.27,  'gun1',  (0.14, -0.20),   48),
    'ball_pistol': ('38_kugelpistole',                  (0, 1, 0),        0.27,  'gun1',  (0.20, -0.14),   48),
    'plasma_pistol': ('37_plasmapistole',               (0, 1, 0),        0.30,  'gun1',  (0.17, -0.16),   56),
    'smg':         ('26_sturmgewehr_gruen',             (0, 1, 0),        0.62,  'gun2',  (0.33, -0.05),   72),
    'rifle':       ('26_sturmgewehr_gruen',             (0, 1, 0),        0.92,  'gun2',  (0.33, -0.05),   96),
    'rifle_star':  ('25_sturmgewehr_stern',             (0, 1, 0),        0.92,  'gun2',  (0.33, -0.05),   96),
    'hunting':     ('27_scharfschuetze_holz',           (0, 1, 0),        1.12,  'gun2',  (0.30, -0.02),  112),
    'sniper':      ('28_scharfschuetze_gelb',           (0, 1, 0),        1.18,  'gun2',  (0.30, -0.03),  120),
    'shotgun':     ('eigen_02_pumpflinte',              (0, 1, 0),        0.98,  'gun2',  (0.32, -0.04),  104),
    'crossbow':    ('eigen_03_armbrust',                (-1, 0, 0),       0.82,  'gun2',  (0.30, -0.05),   96),
    'flamer':      ('eigen_04_flammenwerfer',           (0, -1, 0),       0.95,  'gun2',  (0.13, -0.10),  128),
    'lmg':         ('eigen_05_lmg',                     (0, 1, 0),        1.15,  'gun2',  (0.33, -0.09),  120),
    'laser':       ('eigen_06_lasergewehr',             (0, -1, 0),       0.95,  'gun2',  (0.34, -0.10),  104),
    'coil':        ('eigen_07_spulengewehr',            (0, 1, 0),        1.05,  'gun2',  (0.27, -0.04),  120),
    'launcher':    ('make:launcher',                    None,             1.10,  'gun2',  (0.42, -0.08),  104),
    'chainblade':  ('eigen_08_kettenklinge',            (1, 0, 0),        0.85,  'melee', (0.08, 0.0),    120),
    'power_fist':  ('eigen_09_powerfaust',              (1, 0, 0),        0.42,  'fist',  (0.70, 0.0),     64),
    'mace':        ('eigen_10_zahnradkeule',            (0, -1, 1),       0.80,  'melee', (0.12, 0.0),    112),
    'bat':         ('29_baseballschlaeger',             (0, 1, 0.4),      0.85,  'melee', (0.10, 0.0),    120),
    'crowbar':     ('30_brecheisen',                    (0, 1, 0.35),     0.72,  'melee', (0.14, 0.0),    104),
    'wrench':      ('31_rohrzange',                     (0, 1, 1),        0.50,  'melee', (0.15, 0.0),     72),
    'club':        ('32_knueppel',                      (0, 1, 0.6),      0.75,  'melee', (0.12, 0.0),    104),
    'machete':     ('make:machete',                     None,             0.62,  'melee', (0.10, 0.0),     88),
    'knife':       ('make:knife',                       None,             0.32,  'melee', (0.18, 0.0),     48),
    'axe':         ('make:axe',                         None,             0.80,  'melee', (0.14, 0.0),    112),
    'spear':       ('make:spear',                       None,             1.85,  'melee', (0.42, 0.0),    160),
    'hammer':      ('make:hammer',                      None,             0.95,  'melee', (0.14, 0.0),    128),
    'grenade':     ('33_splittergranate',               (0, 0, 1),        0.11,  'fist',  (0.45, 0.0),     32),
    'grenade_plasma': ('34_plasmagranate',              (0, 0, 1),        0.12,  'fist',  (0.45, 0.0),     32),
    'grenade_emp': ('35_impulsgranate',                 (0, 0, 1),        0.12,  'fist',  (0.45, 0.0),     32),
    'grenade_smoke': ('36_rauchgranate',                (0, 0, 1),        0.13,  'fist',  (0.45, 0.0),     32),
    'bottle':      ('make:bottle',                      None,             0.28,  'melee', (0.30, 0.0),     48),
    'lamp':        ('make:lamp',                        None,             0.20,  'gun1',  (0.30, 0.0),     40),
    'can':         ('make:can',                         None,             0.11,  'melee', (0.50, 0.0),     32),
    'bandage':     ('make:bandage',                     None,             0.09,  'gun1',  (0.50, 0.0),     32),
    # worn on the head (hold 'head'): "length" is the depth front to back on a man of 1.78 m, the grip is the joint of
    # head and neck (where assets/chars/hands.json puts the head), the direction is the way the face looks
    'helm_pot':    ('05_helm_tarnnetz',                 (1, 0, 0),        0.300, 'head',  (0.45, -0.40),   56),
    'helm_goggles': ('06_helm_brille',                  (1, 0, 0),        0.290, 'head',  (0.40, -0.37),   56),
    'gasmask':     ('07_gasmaske',                      (1, 0, 0),        0.270, 'head',  (0.33, -0.29),   56),
    'helm_visor':  ('08_helm_visier_gelb',              (1, 0, 0),        0.310, 'head',  (0.42, -0.29),   56),
    'helm_riot':   ('17_helm_gruen_visier',             (1, 0, 0),        0.310, 'head',  (0.42, -0.40),   56),
    'helm_diver':  ('18_helm_taucher',                  (1, 0, 0),        0.330, 'head',  (0.45, -0.40),   64),
    'helm_welder': ('19_helm_schweisser',               (1, 0, 0),        0.300, 'head',  (0.42, -0.31),   56),
    'hood':        ('20_helm_weiss',                    (1, 0, 0),        0.310, 'head',  (0.44, -0.41),   56),
    'helm_bucket': ('make:bucket',                      None,             0.252, 'head',  (0.50, -0.43),   56),
    'cap':         ('make:cap',                         None,             0.225, 'head',  (0.47, -0.62),   48),
}

# ---------------------------------------------------------------- builders: forward +X, up +Z, in metres, any origin
def mat(name, col, rough=0.6, metal=0.0, emit=None):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if emit:
        b.inputs['Emission Color'].default_value = (*emit, 1); b.inputs['Emission Strength'].default_value = 2.5
    return m
def box(name, size, loc, m, rot=(0, 0, 0), taper=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = size; o.data.materials.append(m)
    if taper:                                            # (x factor at +X end for y, z)
        bpy.ops.object.transform_apply(scale=True)
        for v in o.data.vertices:
            if v.co.x > 0: v.co.y *= taper[0]; v.co.z *= taper[1]
    return o
def cyl(name, r, length, loc, m, axis='X', r2=None, verts=12):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=length, location=loc,
                                    rotation={'X': (0, math.radians(90), 0), 'Y': (math.radians(-90), 0, 0), 'Z': (0, 0, 0)}[axis])
    o = bpy.context.active_object; o.name = name; o.data.materials.append(m); return o
STEEL = lambda: mat('steel', (0.10, 0.10, 0.11), 0.58, 0.55)      # dark: the lamps of the figures' scene are strong
BRIGHT = lambda: mat('bright', (0.26, 0.27, 0.28), 0.42, 0.8)
WOOD = lambda: mat('wood', (0.24, 0.13, 0.06), 0.7)
WRAP = lambda: mat('wrap', (0.30, 0.26, 0.19), 0.9)
RUST = lambda: mat('rust', (0.28, 0.14, 0.08), 0.8, 0.5)
def make_pistol():
    # a little broader than a real one: at 68 px a metre a true pistol is two pixels thick and cannot be seen in the hand
    s, g = STEEL(), mat('grip', (0.22, 0.14, 0.08), 0.8)
    box('slide', (0.20, 0.038, 0.044), (0.10, 0, 0.022), s); box('frame', (0.14, 0.034, 0.022), (0.08, 0, -0.008), s)
    box('grip', (0.052, 0.038, 0.10), (0.024, 0, -0.06), g, rot=(0, math.radians(-14), 0)); box('guard', (0.045, 0.012, 0.034), (0.076, 0, -0.03), s)
    box('sight', (0.012, 0.01, 0.01), (0.19, 0, 0.048), s)
def make_launcher():
    s, o = mat('tube', (0.19, 0.22, 0.15), 0.7, 0.3), STEEL()
    cyl('tube', 0.055, 1.1, (0.55, 0, 0), s); cyl('muzzle', 0.068, 0.1, (1.05, 0, 0), o); cyl('rear', 0.066, 0.14, (0.07, 0, 0), o)
    box('grip', (0.04, 0.03, 0.11), (0.46, 0, -0.09), o, rot=(0, math.radians(-12), 0)); box('fore', (0.04, 0.03, 0.10), (0.68, 0, -0.085), o)
    box('sight', (0.06, 0.02, 0.07), (0.52, 0.03, 0.075), o)
def make_machete():
    b, w = BRIGHT(), WRAP()
    box('blade', (0.47, 0.009, 0.062), (0.385, 0, 0.004), b, taper=(1.0, 0.62)); box('guard', (0.012, 0.022, 0.07), (0.142, 0, 0), STEEL())
    cyl('handle', 0.015, 0.14, (0.07, 0, 0), w)
def make_knife():
    box('blade', (0.17, 0.008, 0.034), (0.205, 0, 0.002), BRIGHT(), taper=(1.0, 0.3)); box('guard', (0.01, 0.016, 0.045), (0.115, 0, 0), STEEL())
    cyl('handle', 0.013, 0.11, (0.055, 0, 0), WRAP())
def make_axe():
    cyl('handle', 0.016, 0.78, (0.39, 0, 0), WOOD()); box('head', (0.07, 0.03, 0.17), (0.72, 0, 0.055), mat('axered', (0.5, 0.08, 0.06), 0.6, 0.4), taper=(1.0, 1.0))
    box('bit', (0.05, 0.006, 0.2), (0.72, 0, 0.14), BRIGHT())
def make_spear():
    cyl('shaft', 0.015, 1.6, (0.8, 0, 0), WOOD()); cyl('head', 0.03, 0.26, (1.72, 0, 0), BRIGHT(), r2=0.0, verts=4); cyl('bind', 0.02, 0.08, (1.58, 0, 0), WRAP())
def make_hammer():
    cyl('handle', 0.018, 0.9, (0.45, 0, 0), WOOD()); box('head', (0.11, 0.09, 0.22), (0.88, 0, 0), RUST()); cyl('wrap', 0.021, 0.2, (0.12, 0, 0), WRAP())
def make_bottle():
    g = mat('glass', (0.10, 0.22, 0.10), 0.25)
    cyl('body', 0.036, 0.16, (0.08, 0, 0), g); cyl('neck', 0.036, 0.09, (0.2, 0, 0), g, r2=0.013); cyl('rag', 0.014, 0.06, (0.265, 0, 0), mat('rag', (0.75, 0.68, 0.55), 0.95))
def make_lamp():
    y = mat('lampbody', (0.55, 0.42, 0.08), 0.6, 0.2)
    cyl('body', 0.027, 0.15, (0.075, 0, 0), y); cyl('head', 0.04, 0.05, (0.175, 0, 0), STEEL()); cyl('lens', 0.034, 0.006, (0.202, 0, 0), mat('lens', (1, 0.95, 0.75), 0.2, 0, emit=(1.0, 0.9, 0.6)))
    box('crank', (0.012, 0.05, 0.012), (0.06, 0.045, 0), STEEL())

def make_can():
    cyl('can', 0.037, 0.105, (0.0525, 0, 0), mat('tin', (0.28, 0.28, 0.27), 0.45, 0.8)); cyl('label', 0.0378, 0.07, (0.05, 0, 0), mat('label', (0.55, 0.16, 0.10), 0.8))
def make_bandage():
    g = mat('gauze', (0.82, 0.78, 0.68), 0.95)
    cyl('roll', 0.042, 0.075, (0.0375, 0, 0), g); cyl('core', 0.013, 0.079, (0.0375, 0, 0), mat('core', (0.45, 0.35, 0.25), 0.9)); box('tail', (0.07, 0.004, 0.06), (0.0375, 0.04, -0.045), g)

def make_bucket():
    # a scrap helmet: a cut-down pail with a welded brow band, an eye slit and a strip over the crown
    rust = mat('scrap', (0.15, 0.085, 0.05), 0.85, 0.55); dk = mat('dark', (0.01, 0.01, 0.01), 0.95)
    cyl('pail', 0.120, 0.215, (0, 0, 0.1075), rust, axis='Z', r2=0.106, verts=20); cyl('rim', 0.126, 0.018, (0, 0, 0.010), STEEL(), axis='Z', verts=20)
    cyl('band', 0.117, 0.03, (0, 0, 0.150), STEEL(), axis='Z', r2=0.114, verts=20)
    box('slit', (0.03, 0.14, 0.022), (0.108, 0, 0.105), dk); box('weld', (0.01, 0.012, 0.20), (-0.115, 0, 0.1075), STEEL())
    box('crown', (0.20, 0.03, 0.008), (0, 0, 0.217), STEEL())
    for y in (-0.05, 0.05): cyl('rivet', 0.008, 0.01, (0.112, y, 0.150), BRIGHT(), axis='X')
def make_cap():
    wool = mat('wool', (0.045, 0.055, 0.075), 1.0)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.105, location=(0, 0, 0))
    o = bpy.context.active_object; o.scale = (1.04, 0.94, 0.86); bpy.ops.object.transform_apply(scale=True); o.data.materials.append(wool)
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
    bm.to_mesh(o.data); bm.free()
    bpy.ops.mesh.primitive_torus_add(major_radius=0.104, minor_radius=0.017, major_segments=24, minor_segments=8, location=(0, 0, 0.006))
    t = bpy.context.active_object; t.scale = (1.04, 0.94, 1.0); t.data.materials.append(mat('cuff', (0.06, 0.07, 0.095), 1.0))

# ---------------------------------------------------------------- scene
def scene(tile):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 20; sc.cycles.use_denoising = False
    sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.resolution_x = sc.render.resolution_y = tile * SS; sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    sc.render.use_persistent_data = True; sc.cycles.pixel_filter_type = 'BLACKMAN_HARRIS'
    cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam
    cam_d.type = 'ORTHO'; cam_d.ortho_scale = tile / PX; cam_d.clip_start = 0.1; cam_d.clip_end = 100
    cam.rotation_euler = (math.radians(60), 0, math.radians(45))
    cam.location = cam.rotation_euler.to_matrix() @ Vector((0, 0, 20))
    def sun(name, rot, energy, col, angle):
        d = bpy.data.lights.new(name, 'SUN'); d.energy = energy; d.color = col; d.angle = math.radians(angle)
        o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]
    sun('key', (50, 0, 135), 3.4, (1.0, 0.93, 0.82), 25); sun('fill', (60, 0, -20), 0.9, (0.75, 0.82, 1.0), 60); sun('rim', (-55, 0, 45), 1.2, (1.0, 0.9, 0.8), 30)
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.33, 0.36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.75
    return sc

def build(hid):
    """Loads or builds the model and returns an empty that holds it gripped at the origin, pointing along +X, top +Z."""
    src, tip, length, hold, grip, tile = MODELS[hid]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if src.startswith('make:'):
        globals()['make_' + src[5:]]()
        fwd = Vector((1, 0, 0)); upv = Vector((0, 0, 1))
    else:
        bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, src + '_godot.glb'))
        for m in bpy.data.materials:
            if m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == 'BSDF_PRINCIPLED':
                        n.inputs['Roughness'].default_value = max(0.55, n.inputs['Roughness'].default_value)
        fwd = Vector(tip).normalized(); upv = None
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    bpy.context.view_layer.update()
    P = np.concatenate([np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in meshes])
    if not src.startswith('make:'):
        if abs(abs(fwd.x) + abs(fwd.y) + abs(fwd.z) - 1.0) > 1e-3:       # lies askew in its file: the long axis of the point cloud, the hint only says which end
            c = P - P.mean(axis=0); w_, v_ = np.linalg.eigh(c.T @ c); ax = Vector(v_[:, -1])
            fwd = ax if ax.dot(fwd) > 0 else -ax
        ref = Vector((0, 0, 1)) if abs(fwd.z) < 0.9 else Vector((1, 0, 0))
        if abs(fwd.z) > 0.2 and abs(fwd.z) < 0.9:                        # askew in the Y-Z plane: its top is what is left of "up" there
            ref = Vector((0, 0, 1))
        upv = (ref - fwd * ref.dot(fwd)).normalized()
    side = upv.cross(fwd).normalized()
    Mr = Matrix((fwd, side, upv))                                          # world -> canonical
    Q = P @ np.array(Mr).T
    lo, hi = Q.min(axis=0), Q.max(axis=0); L0 = hi[0] - lo[0]; k = length / L0
    g = Vector((lo[0] + grip[0] * L0, (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2 + grip[1] * L0))
    root = bpy.data.objects.new('root', None); bpy.context.scene.collection.objects.link(root)
    T = Matrix.Scale(k, 4) @ Matrix.Translation(-g) @ Mr.to_4x4()
    for o in bpy.data.objects:
        if o.parent is None and o is not root:
            mw = o.matrix_world.copy(); o.parent = root; o.matrix_parent_inverse = Matrix.Identity(4); o.matrix_world = T @ mw
    bpy.context.view_layer.update()
    return root, (1.0 - grip[0]) * length, -grip[1] * length

def render(hid):
    src, tip, length, hold, grip, tile = MODELS[hid]
    root, tip_d, bore = build(hid)
    if hold == 'head':
        # the wearer's skull, a little small, as a mask that only covers: from behind a gas mask shows its straps, not its inside
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=(0, 0, 0))
        sk = bpy.context.active_object; sk.name = 'skull'; sk.parent = root; sk.matrix_parent_inverse = Matrix.Identity(4)
        sk.location = (0.012, 0, 0.085); sk.scale = (0.085, 0.068, 0.092); sk.is_holdout = True
    sc = scene(tile)
    tmp = '/tmp/hand_%s.png' % hid
    ny, npi = GRID.get(hold, (NYAW, NPITCH))
    yaws = range(ny) if not TEST else range(0, ny, ny // 8); pitches = range(npi) if not TEST else sorted({0, npi // 6, npi // 2, npi - 1 - npi // 6, npi - 1})
    T2 = tile * SS
    sheet = Image.new('RGBA', (T2 * len(list(yaws)), T2 * len(list(pitches))), (0, 0, 0, 0))
    for pj, pi in enumerate(pitches):
        ph = math.radians(pi * 180 / (npi - 1) - 90)
        for yj, yi in enumerate(yaws):
            th = math.radians(yi * 360 / ny)
            root.matrix_world = Matrix.Rotation(th, 4, 'Z') @ Matrix.Rotation(-ph, 4, 'Y')
            sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
            sheet.paste(Image.open(tmp).convert('RGBA'), (yj * T2, pj * T2))
        print(hid, 'pitch', pi, flush=True)
    if TEST:
        bg = Image.new('RGBA', sheet.size, (70, 64, 58, 255)); bg.alpha_composite(sheet); bg.convert('RGB').save('/tmp/hand_test_%s.jpg' % hid, quality=88)
        return
    if hid in TONE:
        a = np.asarray(sheet).astype(np.float32); a[:, :, :3] *= TONE[hid]; sheet = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, hid + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    import fcntl
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        man = json.load(open(mp)) if os.path.exists(mp) else {}
        man[hid] = {'tile': tile, 's': SS, 'yaws': ny, 'pitches': npi, 'hold': hold, 'tip': round(tip_d, 3), 'bore': round(bore, 3), 'length': length}
        json.dump(man, open(mp, 'w'), indent=1, sort_keys=True)
    print('done', hid, flush=True)

for hid in (ids or list(MODELS)):
    if hid not in MODELS: raise SystemExit('unknown hand model %s' % hid)
    render(hid)
