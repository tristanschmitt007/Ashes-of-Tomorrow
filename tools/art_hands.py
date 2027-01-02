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
           melee swung, stands up out of the fist           fist  on the right hand, along it (glove, knuckles)
           palm  lies in the closed hand (grenades)
           melee2 swung or thrust with both hands (spear, sledgehammer, fire axe): carried like a long gun
  grip     (a, b[, c]): where the middle of the closed fist is: a from the rear end (0) to the tip (1), b above (+) or
           below (-) the middle, c to the left (+) or right (-) of it, all in lengths
The left hand holds a long gun FORE ahead of the grip and FZ above it (tools/art_tripo_chars.py klong). SUP says where the
middle of what it holds is on the model, in metres above the grip; without an entry it is read from a slice of the model.
Every gun is turned about its grip by a few degrees until the two meet.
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
PX = 67.882; SS = 2; NYAW = 24; NPITCH = 7         # SS: scale of the depth pictures and of what is worn on the head
COLOUR = bool(opt('--colour', False))               # only the colour pictures: the depth pictures stay as they are
def fine(hid):
    """How many times its logical size a thing is drawn. The camera comes as close as 1.8, a 2560 x 1440 screen adds 1.6: from
    2.9 on nothing blurs. Small things that fit one hand get 4, long guns and clubs 3."""
    if MODELS[hid][3] == 'head': return SS
    return 4 if MODELS[hid][5] <= 72 else 3
GRID = {'head': (36, 13)}               # what is worn on the head turns with it in finer steps: 36 headings x 13 pitches
TONE = {'helm_goggles': 0.80, 'hood': 0.78, 'boss_jaw': 0.80}     # how much of its brightness a pale model keeps beside the dark figures

MODELS = {
    # id            source                              tip in the file   length  hold     grip            tile
    'pistol':      ('eigen_11_pistole_9mm',             (0, 1, 0),        0.24,  'gun1',  (0.205, 0.015),   48),
    'pistol_heavy': ('eigen_12_pistole_45',             (0, -1, 0),       0.26,  'gun1',  (0.18, 0.06),   48),
    'pistol_makeshift': ('eigen_13_eigenbau_pistole',   (0, -1, 0),       0.28,  'gun1',  (0.155, 0.03),   56),
    'shotgun_sawn': ('eigen_14_abgesaegte_flinte',      (0, -1, 0),       0.45,  'gun1',  (0.1, -0.045),   72),
    'laser_pistol': ('eigen_17_laserpistole',           (0, -1, 0),       0.30,  'gun1',  (0.17, -0.03),   56),
    'revolver':    ('eigen_01_revolver',                (0, -1, 0),       0.27,  'gun1',  (0.10, 0.015),   48),
    'ball_pistol': ('38_kugelpistole',                  (0, 1, 0),        0.27,  'gun1',  (0.10, -0.02),   48),
    'plasma_pistol': ('37_plasmapistole',               (0, 1, 0),        0.30,  'gun1',  (0.145, -0.05),   56),
    'smg':         ('26_sturmgewehr_gruen',             (0, 1, 0),        0.62,  'gun2',  (0.3, -0.037),   72),
    'rifle':       ('26_sturmgewehr_gruen',             (0, 1, 0),        0.92,  'gun2',  (0.3, -0.037),   96),
    'rifle_star':  ('25_sturmgewehr_stern',             (0, 1, 0),        0.92,  'gun2',  (0.295, -0.027),   96),
    'hunting':     ('27_scharfschuetze_holz',           (0, 1, 0),        1.12,  'gun2',  (0.236, -0.012),  112),
    'sniper':      ('28_scharfschuetze_gelb',           (0, 1, 0),        1.18,  'gun2',  (0.244, -0.049),  120),
    'shotgun':     ('eigen_02_pumpflinte',              (0, 1, 0),        0.98,  'gun2',  (0.305, 0.003),  104),
    'crossbow':    ('eigen_03_armbrust',                (-1, 0, 0),       0.82,  'gun2',  (0.26, -0.027),   96),
    'flamer':      ('eigen_04_flammenwerfer',           (0, -1, 0),       0.80,  'gun2',  (0.137, -0.026),  128),
    'lmg':         ('eigen_05_lmg',                     (0, 1, 0),        1.15,  'gun2',  (0.347, -0.027),  120),
    'laser':       ('eigen_06_lasergewehr',             (0, -1, 0),       0.95,  'gun2',  (0.333, -0.075),  104),
    'coil':        ('eigen_07_spulengewehr',            (0, 1, 0),        1.05,  'gun2',  (0.212, -0.002),  120),
    'launcher':    ('eigen_19_raketenwerfer',           (0, 1, 0),        1.10,  'gun2',  (0.342, -0.053),   128),
    'mg':          ('eigen_18_maschinengewehr',         (0, -1, 0),       1.20,  'gun2',  (0.028, 0.105, 0.038),  136),
    'arc':         ('eigen_20_lichtbogenwerfer',        (0, 1, 0),        0.90,  'gun2',  (0.087, -0.053),  112),
    'chainblade':  ('eigen_08_kettenklinge',            (1, 0, 0),        0.85,  'melee', (0.08, 0.013),    120),
    'power_fist':  ('eigen_09_powerfaust',              (1, 0, 0),        0.42,  'fist',  (0.70, 0.0),     64),
    'mace':        ('eigen_10_zahnradkeule',            (0, -1, 1),       0.80,  'melee', (0.17, 0.01),    112),
    'bat':         ('29_baseballschlaeger',             (0, 1, 0.4),      0.85,  'melee', (0.1, 0.039),    120),
    'crowbar':     ('30_brecheisen',                    (0, 1, 0.35),     0.72,  'melee', (0.14, 0.01),    104),
    'wrench':      ('31_rohrzange',                     (0, 1, 1),        0.50,  'melee', (0.15, -0.025),     72),
    'club':        ('32_knueppel',                      (0, 1, 0.6),      0.75,  'melee', (0.12, 0.0),    104),
    'machete':     ('eigen_16_machete',                 (0, -1, 0),       0.65,  'melee', (0.15, 0.087),     88),
    'knife':       ('eigen_15_messer',                  (0, -1, 0),       0.32,  'melee', (0.21, 0.),     48),
    'axe':         ('eigen_21_feueraxt',                (0, -1, 0),       0.88,  'melee2',(0.14, -0.005),   120),
    'spear':       ('eigen_25_speer',                   (0, -1, 0),       1.80,  'melee2',(0.42, 0.0),    160),
    'hammer':      ('eigen_24_vorschlaghammer',         (0, -1, 0),       0.95,  'melee2',(0.14, 0.008),    128),
    'pipe':        ('eigen_22_rohr',                    (0, 1, 0),        0.70,  'melee', (0.14, 0.07),   104),
    'shock_baton': ('eigen_23_schockstab',              (0, 1, 0),        0.62,  'melee', (0.14, 0.059),    88),
    # brass knuckles lie across the fist: "length" is their thickness along the arm (the piece is 11 cm wide), and the
    # grip is the middle of the hand, behind them
    'knuckles':    ('eigen_26_schlagring',              (1, 0, 0),        0.0132, 'fist', (-3.5, 0.3),     32),
    'molotov':     ('eigen_27_brandflasche',            (0, 0, 1),        0.28,  'melee', (0.6, 0.),     48),
    'charge':      ('eigen_28_sprengladung',            (0, 1, 0),        0.25,  'palm',  (0.50, 0.0),     48),
    'grenade':     ('33_splittergranate',               (0, 0, 1),        0.11,  'palm',  (0.45, 0.0),     32),
    'grenade_plasma': ('34_plasmagranate',              (0, 0, 1),        0.12,  'palm',  (0.45, 0.0),     32),
    'grenade_emp': ('35_impulsgranate',                 (0, 0, 1),        0.12,  'palm',  (0.45, 0.0),     32),
    'grenade_smoke': ('36_rauchgranate',                (0, 0, 1),        0.13,  'palm',  (0.45, 0.0),     32),
    'bottle':      ('make:bottle',                      None,             0.28,  'melee', (0.6, 0.),     48),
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
    'cap_keeper':  ('make:keeper',                      None,             0.272, 'head',  (0.419, -0.415), 56),
    'wig':         ('make:wig',                         None,             0.210, 'head',  (0.569, -0.119), 72),
    'headset':     ('make:headset',                     None,             0.168, 'head',  (0.161, -0.404, -0.016), 56),
    # what the bosses leave behind
    'boss_hook':   ('make:hook',                        None,             1.18,  'melee2',(0.16, 0.0),    152),
    'boss_right':  ('make:right',                       None,             1.30,  'gun2',  (0.2405, -0.0547), 140),
    'boss_jaw':    ('make:jaw',                         None,             0.86,  'melee', (0.12, 0.0),    120),
    'boss_gavel':  ('make:gavel',                       None,             0.46,  'melee', (0.16, 0.0),     72),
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

def worn(name, col, rough=.7, metal=0.0, wear=(.10, .055, .03), amount=.52, scale=9.0):
    """paint or bone that has been used: a second colour comes through in patches"""
    m = mat(name, col, rough, metal); t = m.node_tree; b = t.nodes['Principled BSDF']
    co = t.nodes.new('ShaderNodeTexCoord'); n = t.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = 7; n.inputs['Roughness'].default_value = .68
    r = t.nodes.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = amount; r.inputs['From Max'].default_value = amount + .09; x = t.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'
    A, B = [i for i in x.inputs if i.type == 'RGBA'][:2]; O = [o for o in x.outputs if o.type == 'RGBA'][0]
    A.default_value = (*col, 1); B.default_value = (*wear, 1); t.links.new(co.outputs['Object'], n.inputs['Vector']); t.links.new(n.outputs[0], r.inputs['Value']); t.links.new(r.outputs[0], x.inputs[0]); t.links.new(O, b.inputs['Base Color'])
    return m
def tube(name, P, r, m, flat=1.0, n=12):
    """a bent bar through the points P, its thickness r(t) with t from 0 to 1, flattened across"""
    V = []; F = []; k = len(P); P = [Vector(p) for p in P]
    for i, p in enumerate(P):
        d = (P[min(k - 1, i + 1)] - P[max(0, i - 1)]).normalized(); y = Vector((0, 1, 0)); u = d.cross(y).normalized(); q = r(i / (k - 1))
        V += [p + u * q * math.cos(2 * math.pi * j / n) + y * q * flat * math.sin(2 * math.pi * j / n) for j in range(n)]
    for i in range(k - 1): F += [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for j in range(n)]
    F += [tuple(range(n)), tuple(range((k - 1) * n, k * n))]
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.materials.append(m); me.shade_smooth(); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def make_hook():
    """the Foreman's own: a length of his crane arm, the cable block, the hook; a strap of belting where one has to hold it"""
    yel = worn('crane', (.42, .25, .03), .62, .3, amount=.50); blk = worn('stripe', (.03, .03, .03), .7, .2, amount=.56); st = worn('iron', (.13, .125, .12), .5, .7, amount=.55); belt = mat('belting', (.045, .035, .028), .95)
    box('strut', (.66, .050, .050), (.33, 0, 0), yel)
    for i in range(5): box('s%d' % i, (.045, .052, .052), (.33 + .068 * i, 0, 0), blk)
    for y in (-.030, .030): cyl('rod', .009, .60, (.33, y, .030), st)
    cyl('belt', .036, .20, (.16, 0, 0), belt); [cyl('b%d' % i, .039, .012, (.075 + .034 * i, 0, 0), belt) for i in range(6)]; cyl('cap', .034, .03, (-.005, 0, 0), st)
    box('block', (.13, .085, .115), (.70, 0, 0), yel); cyl('sheave', .066, .05, (.70, 0, .012), st, axis='Y', verts=20); cyl('axle', .018, .10, (.70, 0, .012), BRIGHT(), axis='Y')
    cyl('swivel', .034, .06, (.79, 0, 0), st); cyl('nut', .046, .028, (.815, 0, 0), BRIGHT(), verts=6)
    R = .125; P = [(.82, 0, 0), (.86, 0, .01)] + [(.985 - R * math.cos(a), 0, R * math.sin(a)) for a in [math.radians(q) for q in range(18, 235, 12)]]
    tube('hook', P, lambda t: .030 + .020 * math.sin(min(1, t * 1.15) * math.pi) - .024 * max(0, t - .82) / .18, st, .78, 14)
    tube('latch', [(.90, 0, .045), (.95, 0, .0), (.985, 0, -.055)], lambda t: .009, BRIGHT(), 1.6, 8)
def make_right():
    """South Seven's left gun, cut down so that a person can lift it: a cooled barrel, a belt box, and the priority road sign of its crossroads for a shield. Built to size, the grip at the origin."""
    gun = worn('gunmetal', (.050, .054, .052), .50, .55, (.13, .10, .075), .56, 13.0); ol = worn('olive', (.075, .082, .045), .72, .1, (.10, .065, .04), .55, 11.0); br = BRIGHT(); belt = worn('belting', (.05, .04, .032), .9, 0, (.03, .025, .02), .5, 20.0); brass = worn('brass', (.34, .22, .07), .40, .6, (.14, .09, .04), .6, 30.0)
    yel = worn('signyellow', (.70, .43, .02), .45, 0, (.16, .075, .035), .58, 8.0); whi = worn('signwhite', (.62, .61, .56), .45, 0, (.20, .11, .06), .57, 8.0); blk = mat('signedge', (.018, .018, .018), .6)
    box('receiver', (.36, .075, .105), (.07, 0, .060), ol); box('cover', (.25, .066, .022), (.055, 0, .122), gun); box('rear', (.03, .083, .115), (-.115, 0, .060), gun); [cyl('bolt', .007, .086, (-.06 + .07 * i, 0, .030 + .055 * (i % 2)), br, axis='Y', verts=6) for i in range(5)]
    box('grip', (.040, .032, .115), (0, 0, -.030), belt, rot=(0, .28, 0)); tube('guard', [(.020, 0, -.004), (.030, 0, -.050), (.062, 0, -.056), (.085, 0, -.005)], lambda t: .0055, gun, 1.5, 8)
    box('stockbar', (.19, .022, .026), (-.215, 0, .072), gun); box('stockbar2', (.17, .020, .020), (-.205, 0, .018), gun); box('butt', (.030, .048, .135), (-.315, 0, .040), belt)
    cyl('sleeve', .043, .17, (.325, 0, .060), ol, verts=20); [cyl('slot', .0445, .010, (.27 + .030 * i, 0, .060), gun, verts=20) for i in range(5)]; box('hand', (.11, .040, .030), (.315, 0, .012), belt)
    cyl('barrel', .0215, .58, (.70, 0, .060), gun, verts=18); [cyl('fin', .031, .009, (.52 + .024 * i, 0, .060), gun, verts=18) for i in range(9)]; cyl('gas', .011, .36, (.62, 0, .100), gun, verts=12); box('gasblock', (.03, .030, .060), (.80, 0, .078), gun)
    cyl('brake', .033, .105, (.985, 0, .060), br, verts=18); [box('port', (.014, .072, .022), (.955 + .030 * i, 0, .060), blk) for i in range(3)]; cyl('bore', .0135, .012, (1.036, 0, .060), blk, verts=14)
    # the sign: a square on its point, bolted across the sleeve
    q = math.radians(45)
    for nm, a, x, m_, t_ in (('back', .305, .436, gun, .006), ('edge', .305, .441, blk, .004), ('white', .292, .445, whi, .005), ('yellow', .205, .449, yel, .005)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, 0, .075), rotation=(q, 0, 0)); o = bpy.context.active_object; o.name = nm; o.scale = (t_, a, a); o.data.materials.append(m_)
        bv = o.modifiers.new('b', 'BEVEL'); bv.width = .004; bv.segments = 2
    for y, z in ((0, .145), (0, -.070), (.108, .075), (-.108, .075)): cyl('nut', .010, .014, (.456, y, .075 + z if y == 0 else z), br, verts=6)
    cyl('hole', .037, .016, (.450, 0, .060), blk, verts=20); box('bracket', (.09, .016, .020), (.395, 0, .112), gun); box('bracket2', (.09, .016, .020), (.395, 0, .006), gun)
    # the belt box under the left side and the belt that climbs out of it
    box('ammo', (.155, .085, .135), (.120, .082, -.012), ol); box('lid', (.163, .092, .012), (.120, .082, .060), gun); box('stripe', (.157, .087, .018), (.120, .082, -.040), yel)
    for i in range(8): a = math.radians(12 + 22 * i); cyl('round', .0085, .078, (.115, .060 + .034 * math.cos(a), .072 + .040 * math.sin(a)), brass, verts=10)
    box('sight', (.016, .010, .040), (.16, 0, .150), gun); tube('carry', [(.155, 0, .130), (.165, 0, .185), (.255, 0, .190), (.285, 0, .105)], lambda t: .0095, gun, 1.0, 10)
def make_jaw():
    """the lower jaw of an old crocodile, both halves, bound where they meet; the grip is its own hide and a length of its own chain"""
    bone = worn('bone', (.36, .30, .20), .75, 0, (.13, .085, .045), .53, 7.0); tooth = worn('tooth', (.52, .47, .34), .45, 0, (.24, .17, .08), .60, 14.0); hide = worn('hide', (.055, .07, .035), .9, 0, (.03, .035, .02), .5, 30.0); iron = worn('chain', (.14, .09, .06), .6, .6, amount=.5)
    Y = lambda t: .062 * (1 - t) ** .8 + .012; Z = lambda t: .030 * math.sin(t * 3.0) - .01
    for s in (-1, 1):
        tube('ramus', [(.10 + .70 * t, s * Y(t), Z(t)) for t in [i / 16 for i in range(17)]], lambda t: .030 - .010 * t + .008 * math.sin(t * math.pi), bone, .62, 12)
        for i in range(11):
            t = .24 + .072 * i; x, y, z = .10 + .70 * t, s * Y(t), Z(t) + .020; h = .040 + .030 * ((i * 7) % 3 == 0) + .022 * (i in (8, 9))
            tube('tooth', [(x, y, z), (x - .006, y + s * .006, z + h * .6), (x - .022, y + s * .004, z + h)], lambda q: .0125 * (1 - q) ** .7 + .0008, tooth, .9, 8)
        box('hinge', (.07, .020, .060), (.115, s * .070, .022), bone, rot=(0, .5, 0))
    cyl('grip', .026, .21, (.065, 0, 0), hide); [cyl('w%d' % i, .029, .010, (-.02 + .030 * i, 0, 0), hide) for i in range(6)]; box('bind', (.05, .15, .045), (.165, 0, 0), hide)
    for i in range(7):
        bpy.ops.mesh.primitive_torus_add(major_radius=.016, minor_radius=.0048, major_segments=14, minor_segments=6, location=(.180 + .004 * (i % 2), .052 * math.cos(i * .9 + .4), .040 * math.sin(i * .9 + .4)), rotation=(i * .9, (i % 2) * 1.4, .5)); bpy.context.active_object.data.materials.append(iron)
def make_gavel():
    """the chairman's: walnut and brass, heavier than it needed to be"""
    wal = worn('walnut', (.085, .038, .018), .38, 0, (.035, .018, .01), .5, 16.0); br = worn('brass', (.20, .13, .04), .5, .45, (.08, .055, .025), .54, 12.0)
    tube('haft', [(0, 0, 0), (.05, 0, 0), (.12, 0, 0), (.24, 0, 0), (.34, 0, 0), (.39, 0, 0)], lambda t: .016 + .005 * math.sin(t * 6.3 + .5), wal, 1.0, 14); cyl('pommel', .021, .018, (.0, 0, 0), br, verts=18)
    cyl('head', .046, .13, (.415, 0, 0), wal, axis='Z', verts=26)
    for z in (-.068, .068): cyl('face', .049, .014, (.415, 0, z), br, axis='Z', verts=26)
    for z in (-.034, .034): cyl('ring', .0485, .008, (.415, 0, z), br, axis='Z', verts=26)
    cyl('plate', .0475, .030, (.415, 0, 0), br, axis='Z', verts=26)

def make_keeper():
    """the head keeper's cap: bottle green, a cracked peak, the zoo's brass badge"""
    cl = worn('cloth', (.030, .052, .036), .95, 0, (.060, .058, .040), .56, 16.0); pk = worn('peak', (.018, .016, .015), .32, 0, (.06, .05, .04), .60, 20.0); br = worn('brass', (.28, .18, .05), .42, .6, (.09, .06, .03), .58, 30.0)
    cyl('band', .107, .046, (0, 0, .006), cl, axis='Z', verts=30); cyl('crown', .110, .038, (.004, 0, .046), cl, axis='Z', r2=.137, verts=30); cyl('top', .137, .022, (.006, 0, .075), cl, axis='Z', r2=.118, verts=30)
    cyl('cord', .1085, .009, (.001, 0, .024), br, axis='Z', verts=30); cyl('badge', .019, .010, (.116, 0, .050), br, axis='X', verts=14)
    V = []; n = 13
    for r in (0, 1):
        for i in range(n): a = math.radians(-74 + 148 * i / (n - 1)); q = .105 + r * .062 * max(0, math.cos(a)) ** .6; V.append((q * math.cos(a), q * math.sin(a) * .98, -.006 - r * .030 * math.cos(a)))
    F = [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)]; me = bpy.data.meshes.new('peak'); me.from_pydata(V, [], F); me.materials.append(pk); me.shade_smooth(); o = bpy.data.objects.new('peak', me); bpy.context.scene.collection.objects.link(o)
    s = o.modifiers.new('s', 'SOLIDIFY'); s.thickness = .004; bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_apply(modifier='s')
def make_wig():
    """the full horsehair of the Chair: rolls in rows, two tails behind, a hundred and twenty-four years of dust"""
    hair = worn('horsehair', (.33, .29, .22), .95, 0, (.15, .12, .08), .50, 22.0)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=.112, location=(-.006, 0, -.012)); o = bpy.context.active_object; o.scale = (1.02, .95, .96); o.data.materials.append(hair)
    bpy.ops.object.transform_apply(scale=True); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(.03, 0, .010), plane_no=(.55, 0, -1), clear_outer=True); bm.to_mesh(o.data); bm.free()
    for row in range(5):                                                       # rolls that lie along the head, from the brow to the nape
        for s in (-1, 1):
            for k in range(3):
                y = s * (.100 + .010 * row * (row < 3)); cyl('roll', .0165, .050, (.050 - .052 * k, y, .028 - .032 * row), hair, verts=12); cyl('end', .009, .054, (.050 - .052 * k, y, .028 - .032 * row), mat('dark', (.05, .04, .03), 1.0), verts=10)
    for row in range(6): cyl('back', .0165, .15 - .008 * abs(row - 2), (-.108 - .006 * (row in (1, 2, 3)), 0, .030 - .030 * row), hair, axis='Y', verts=12)
    for s in (-1, 1): tube('tail', [(-.110, s * .030, -.14), (-.122, s * .034, -.19), (-.112, s * .032, -.24)], lambda t: .015 - .006 * t, hair, 1.0, 10)
def make_headset():
    """an operator's set out of the Kantorei, row twelve: two cups, a sprung band, a microphone that is not connected to anything"""
    bk = worn('bakelite', (.022, .020, .020), .35, 0, (.08, .06, .04), .58, 16.0); st = worn('band', (.16, .155, .15), .45, .7, amount=.58); pad = mat('pad', (.05, .035, .028), .95)
    tube('band', [(0, .104 * math.cos(a), -.062 + .172 * math.sin(a)) for a in [math.radians(q) for q in range(0, 181, 10)]], lambda t: .0085, st, 1.9, 8)
    for s in (-1, 1): cyl('pad', .040, .018, (.004, s * .098, -.072), pad, axis='Y', verts=22); cyl('cup', .036, .026, (.004, s * .117, -.072), bk, axis='Y', verts=22); cyl('ring', .038, .006, (.004, s * .110, -.072), st, axis='Y', verts=22); cyl('hub', .012, .008, (.004, s * .132, -.072), st, axis='Y', verts=14)
    tube('boom', [(.010, .126, -.086), (.060, .122, -.118), (.112, .085, -.142), (.132, .040, -.146)], lambda t: .0052, st, 1.0, 8); cyl('mic', .015, .030, (.134, .026, -.146), bk, axis='Y', verts=14); cyl('lamp', .0055, .008, (.004, .138, -.050), mat('lamp', (.9, .25, .05), .4, 0, (1.0, .30, .05)), axis='Y', verts=10)

# ---------------------------------------------------------------- scene
def scene(tile, ss=SS):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 20 if ss == SS else 32; sc.cycles.use_denoising = False
    sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.resolution_x = sc.render.resolution_y = tile * ss; sc.render.film_transparent = True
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

FORE = 0.31; FZ = 0.035
SUP = {'coil': 0.085, 'lmg': 0.07, 'mg': FZ, 'arc': 0.03, 'rifle_star': 0.022, 'laser': 0.018, 'flamer': 0.07, 'boss_right': FZ, 'launcher': None}

# The stock of a few models is longer than the way from a figure's hand to its shoulder: what lies more than 5 cm behind the
# grip is pushed together by this factor.
STOCK = {'lmg': 0.66, 'laser': 0.80}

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
    g = Vector((lo[0] + grip[0] * L0, (lo[1] + hi[1]) / 2 + (grip[2] if len(grip) > 2 else 0.0) * L0, (lo[2] + hi[2]) / 2 + grip[1] * L0))
    root = bpy.data.objects.new('root', None); bpy.context.scene.collection.objects.link(root)
    tilt = 0.0
    if hold == 'gun2' and SUP.get(hid, 0) is not None:
        C = (Q - np.array(g)) * k; b_ = C[(C[:, 0] > FORE - 0.02) & (C[:, 0] < FORE + 0.04) & (np.abs(C[:, 1]) < 0.05)]
        z_ = SUP[hid] if hid in SUP else (float(np.percentile(b_[:, 2], 2)) + 0.028 if len(b_) else FZ)
        tilt = math.atan2(FZ, FORE) - math.atan2(z_, FORE)
        print('%s: what the left hand holds is %.3f m above the grip, turned %.1f degrees' % (hid, z_, math.degrees(tilt)), flush=True)
    T = Matrix.Rotation(-tilt, 4, 'Y') @ Matrix.Scale(k, 4) @ Matrix.Translation(-g) @ Mr.to_4x4()
    for o in bpy.data.objects:
        if o.parent is None and o is not root:
            mw = o.matrix_world.copy(); o.parent = root; o.matrix_parent_inverse = Matrix.Identity(4); o.matrix_world = T @ mw
    bpy.context.view_layer.update()
    if hid in STOCK:
        for o in root.children_recursive:
            if o.type != 'MESH': continue
            M = o.matrix_world.copy(); Mi = M.inverted()
            for v in o.data.vertices:
                w = M @ v.co
                if w.x < -0.05: w.x = -0.05 + (w.x + 0.05) * STOCK[hid]; v.co = Mi @ w
            o.data.update()
    tx, tz = (1.0 - grip[0]) * length, -grip[1] * length
    return root, tx * math.cos(tilt) - tz * math.sin(tilt), tx * math.sin(tilt) + tz * math.cos(tilt)

SLOPE = 0.57735
def depth(root, T2, ny, npi):
    """How near the weapon is to the camera at each pixel of every picture, measured as in the figures' own depth sheets
    (tools/art_tripo_chars.py DEPTH) but from the grip: 1..254 = -dz .. +dz metres, 0 = nothing there."""
    from mathutils.bvhtree import BVHTree
    root.matrix_world = Matrix.Identity(4); bpy.context.view_layer.update()
    V = []; F = []; n0 = 0
    for o in root.children_recursive:
        if o.type != 'MESH': continue
        me = o.data; me.calc_loop_triangles(); M = o.matrix_world
        V += [M @ v.co for v in me.vertices]; F += [tuple(i + n0 for i in t.vertices) for t in me.loop_triangles]; n0 += len(me.vertices)
    bvh = BVHTree.FromPolygons(V, F); A = np.array([tuple(v) for v in V]); rc = bvh.ray_cast
    Rc = bpy.context.scene.camera.rotation_euler.to_matrix(); right, up, back = Rc.col[0].copy(), Rc.col[1].copy(), Rc.col[2].copy()
    dz = round(float(np.linalg.norm(A, axis=1).max()) * 1.16 + 0.01, 3); k = PX * SS
    sheet = np.zeros((T2 * npi, T2 * ny), np.uint8)
    for pi in range(npi):
        ph = math.radians(pi * 180 / (npi - 1) - 90)
        for yi in range(ny):
            R = (Matrix.Rotation(math.radians(yi * 360 / ny), 4, 'Z') @ Matrix.Rotation(-ph, 4, 'Y')).to_3x3(); Ri = R.inverted()
            q = A @ np.array(R).T; qx = q @ np.array(right) * k + T2 / 2; qy = -(q @ np.array(up)) * k + T2 / 2
            r_, u_, b_ = Ri @ right, Ri @ up, Ri @ back; d_ = -b_
            for y in range(max(0, int(qy.min()) - 1), min(T2 - 1, int(qy.max()) + 1) + 1):
                v = -(y + 0.5 - T2 / 2) / k; base = u_ * v + b_ * 10.0
                for x in range(max(0, int(qx.min()) - 1), min(T2 - 1, int(qx.max()) + 1) + 1):
                    t = rc(base + r_ * ((x + 0.5 - T2 / 2) / k), d_, 20.0)[3]
                    if t is not None: sheet[pi * T2 + y, yi * T2 + x] = max(1, min(254, int(round((10.0 - t - SLOPE * v + dz) / (2 * dz) * 253)) + 1))
    return dz, Image.fromarray(sheet, 'L')

def render(hid):
    src, tip, length, hold, grip, tile = MODELS[hid]
    root, tip_d, bore = build(hid)
    if hold == 'head':
        # the wearer's skull, a little small, as a mask that only covers: from behind a gas mask shows its straps, not its inside
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1.0, location=(0, 0, 0))
        sk = bpy.context.active_object; sk.name = 'skull'; sk.parent = root; sk.matrix_parent_inverse = Matrix.Identity(4)
        sk.location = (0.012, 0, 0.085); sk.scale = (0.085, 0.068, 0.092); sk.is_holdout = True
    ss = fine(hid); sc = scene(tile, ss)
    tmp = '/tmp/hand_%s.png' % hid
    ny, npi = GRID.get(hold, (NYAW, NPITCH))
    yaws = range(ny) if not TEST else range(0, ny, ny // 8); pitches = range(npi) if not TEST else sorted({0, npi // 6, npi // 2, npi - 1 - npi // 6, npi - 1})
    T2 = tile * ss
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
    dz = None
    if hold not in ('head', 'fist'):
        if COLOUR: dz = json.load(open(os.path.join(OUT, 'manifest.json')))[hid]['dz']
        else:
            dz, dsheet = depth(root, tile * SS, ny, npi)
            dsheet.save(os.path.join(OUT, hid + '_d.png'), optimize=True)
    if hid in TONE:
        a = np.asarray(sheet).astype(np.float32); a[:, :, :3] *= TONE[hid]; sheet = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    os.makedirs(OUT, exist_ok=True)
    sheet.save(os.path.join(OUT, hid + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    import fcntl
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        man = json.load(open(mp)) if os.path.exists(mp) else {}
        man[hid] = {'tile': tile, 's': ss, 'yaws': ny, 'pitches': npi, 'hold': hold, 'tip': round(tip_d, 3), 'bore': round(bore, 3), 'length': length}
        if dz is not None: man[hid]['dz'] = dz
        json.dump(man, open(mp, 'w'), indent=1, sort_keys=True)
    print('done', hid, flush=True)

def icon(hid, name):
    """the same model as a picture for the bag: assets/ui/icons/<name>.png, 128 px with the dark contour of the others (tools/art_tripo_icons.py)"""
    from PIL import ImageFilter
    root, tip_d, bore = build(hid); sc = scene(300, 2); S = 128; head = MODELS[hid][3] == 'head'
    sc.camera.data.ortho_scale = MODELS[hid][2] * (3.2 if head else 1.5); sc.cycles.samples = 64
    root.matrix_world = Matrix.Translation((0, 0, 0)) @ sc.camera.rotation_euler.to_matrix().to_4x4() @ Matrix.Rotation(math.radians(48), 4, 'Z') @ Matrix.Rotation(math.radians(-62), 4, 'X') @ Matrix.Translation((-MODELS[hid][2] * (.5 - MODELS[hid][4][0]), 0, 0))
    if hid == 'boss_right': root.matrix_world = Matrix.Rotation(math.radians(-8), 4, 'Z') @ Matrix.Rotation(math.radians(-4), 4, 'Y')      # so that one sees the face of the road sign
    if head: c = sc.camera.matrix_world.translation; root.matrix_world = Matrix.Rotation(math.atan2(c.y, c.x) + .62, 4, 'Z')       # a cap looks at you, a little past you
    sc.render.filepath = '/tmp/hand_icon_%s.png' % hid; bpy.ops.render.render(write_still=True); im = Image.open(sc.render.filepath).convert('RGBA'); im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox())
    k = (S - 14) / max(im.size); im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2, 60, 2)); at = ((S - im.width) // 2, (S - im.height) // 2); a = Image.new('L', (S, S), 0); a.paste(im.getchannel('A'), at)
    out = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sh = Image.new('RGBA', (S, S), (0, 0, 0, 0)); sh.putalpha(a.filter(ImageFilter.GaussianBlur(4)).point(lambda v: int(v * .55))); out.alpha_composite(sh, (2, 3))
    co = Image.new('RGBA', (S, S), (10, 12, 10, 0)); co.putalpha(a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.8)).point(lambda v: int(v * .8))); out.alpha_composite(co); out.alpha_composite(im, at); out.save(os.path.join(ROOT, 'assets', 'ui', 'icons', name + '.png')); print('icon', name)

if opt('--icon'): icon(ids[0], opt('--icon')); raise SystemExit
for hid in (ids or list(MODELS)):
    if hid not in MODELS: raise SystemExit('unknown hand model %s' % hid)
    render(hid)
