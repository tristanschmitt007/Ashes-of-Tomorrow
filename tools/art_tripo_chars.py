"""Render Tripo animated GLB characters into the game's sprite sheets (see docs/ART_SPEC.md).

usage: python art_tripo_chars.py <glb> <out_id> [height_m] [--frame 144] [--quad] [--yaw deg] [--test]
       python art_tripo_chars.py <glb> <out_id> --beast --shoulder 0.8 [--frame 176] [--yaw deg]
Sheet: 8 rows (facing k*45 deg) x 26 columns: idle 0-3, walk 4-11, melee 12-15, shoot 16-18, hit 19-20, death 21-25.
--beast: a four-legged animal with real clips (idle, walk, run, hit, die and attack or graze). Its sheet has more
columns, named in the manifest: "run": [26, 6] and, if the model can graze, "graze": [32, 6]. --shoulder scales the
animal by the height of its back instead of its full height (antlers and a raised head would make it too small).
"""
import bpy, sys, math, json, os
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image

args = sys.argv[1:]
glb, out_id = args[0], args[1]
height = float(args[2]) if len(args) > 2 and not args[2].startswith('--') else 1.78
def opt(name, default=None):
    if name in args:
        i = args.index(name)
        return args[i + 1] if i + 1 < len(args) and not args[i + 1].startswith('--') else True
    return default
FRAME = int(opt('--frame', 144)); QUAD = bool(opt('--quad', False)); YAW = float(opt('--yaw', 0)); TEST = bool(opt('--test', False))
BEAST = bool(opt('--beast', False)); SHOULDER = float(opt('--shoulder', 0))
STATIC = bool(opt('--static', False))      # model without skeleton (tracked robot, drone, static boss): all motion is synthesised
HOVER = float(opt('--hover', 0))           # metres above ground (drones)
STYLE = opt('--style', 'beast')            # beast | machine : flavour of the synthesised attack / death
SS = 2
HD = 1 if (opt('--sd', False) or FRAME * SS * 26 > 16000) else SS      # sheet resolution: 2 = high resolution (manifest "s"), saved as WebP
PX = 67.882
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'chars')
ANCH = (FRAME // 2, int(round(FRAME * 112 / 144)))

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.parent is None and o.name.startswith('Icosphere'):
        bpy.data.objects.remove(o)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
sc = bpy.context.scene
if STATIC:
    arm = bpy.data.objects.new('static_root', None); sc.collection.objects.link(arm)
    for o in list(bpy.data.objects):
        if o.parent is None and o is not arm: o.parent = arm
else:
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
# rest height
bpy.context.view_layer.update()
zs = []
for m in meshes:
    for c in m.bound_box: zs.append((m.matrix_world @ Vector(c)).z)
h0 = max(zs) - min(zs)
S = height / h0
pivot = bpy.data.objects.new('pivot', None); sc.collection.objects.link(pivot)
arm.parent = pivot; arm.scale = (S, S, S); arm.rotation_mode = 'XYZ'

# materials: make them matte and slightly gritty
for mat in bpy.data.materials:
    if mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value = 0.85
                if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.25

# render setup
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = True
sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.resolution_x = sc.render.resolution_y = FRAME * SS; sc.render.film_transparent = True
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
sc.render.use_persistent_data = True
cam_d = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cam_d); sc.collection.objects.link(cam); sc.camera = cam
cam_d.type = 'ORTHO'; cam_d.ortho_scale = FRAME / PX; cam_d.clip_start = 0.1; cam_d.clip_end = 100
cam.rotation_euler = (math.radians(60), 0, math.radians(45))
R = cam.rotation_euler.to_matrix()
up = R @ Vector((0, 1, 0)); back = R @ Vector((0, 0, 1)); right = R @ Vector((1, 0, 0))
dy = (ANCH[1] - FRAME / 2) / PX; dx = (FRAME / 2 - ANCH[0]) / PX
cam.location = up * dy + right * dx + back * 20
def sun(name, rot, energy, col, angle):
    d = bpy.data.lights.new(name, 'SUN'); d.energy = energy; d.color = col; d.angle = math.radians(angle)
    o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]; return o
# key from screen upper-left (world -x side), warm; cool fill from the right
sun('key', (50, 0, 135), 3.4, (1.0, 0.93, 0.82), 25)
sun('fill', (60, 0, -20), 0.9, (0.75, 0.82, 1.0), 60)
sun('rim', (-55, 0, 45), 1.2, (1.0, 0.9, 0.8), 30)
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.32, 0.33, 0.36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.55
# shadow catcher


if STATIC:
    bpy.context.view_layer.update()
    lo3 = Vector((1e9,) * 3); hi3 = Vector((-1e9,) * 3)
    for m in meshes:
        for c in m.bound_box:
            q = m.matrix_world @ Vector(c)
            for i in range(3): lo3[i] = min(lo3[i], q[i]); hi3[i] = max(hi3[i], q[i])
    CEN = Vector(((lo3.x + hi3.x) / 2 / S, (lo3.y + hi3.y) / 2 / S, lo3.z / S))   # bottom centre in unscaled model units
    HGT = (hi3.z - lo3.z) / S
    acts = {}
    def set_clip(name): return (0, 1)
    hipn = None
    def bone_pos(name): return Vector((CEN.x, CEN.y, CEN.z + HGT * 0.5))
else:
    ad = arm.animation_data
    for t in ad.nla_tracks: t.mute = True
    acts = {a.name: a for a in bpy.data.actions}
    def set_clip(name):
        a = acts[name]; ad.action = a
        if hasattr(ad, 'action_slot') and len(a.slots): ad.action_slot = a.slots[0]
        return a.frame_range
    hipn = 'Hip' if 'Hip' in arm.pose.bones else max(arm.pose.bones, key=lambda b: len(b.children_recursive) - (1000 if b.parent is None else 0)).name
    print('hip bone', hipn)
    def bone_pos(name):
        return arm.pose.bones[name].head.copy()
NCOL = 26
if BEAST:
    # The clips are made on the spot, so the animal is placed once, by the box of its standing pose: a lunge or a fall keeps its travel.
    NCOL += 6 + (6 if 'graze' in acts else 0)
    HD = 1 if (opt('--sd', False) or FRAME * SS * NCOL > 16384) else SS
    lo, hi = set_clip('idle'); sc.frame_set(int(lo)); bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get(); pts = []
    for m in meshes:
        ev = m.evaluated_get(dg); me = ev.to_mesh()
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co)
        M = np.array(ev.matrix_world); pts.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
    P = np.concatenate(pts); lo3, hi3 = P.min(axis=0), P.max(axis=0)
    ax = 0 if (hi3[0] - lo3[0]) >= (hi3[1] - lo3[1]) else 1
    mid = (lo3[ax] + hi3[ax]) / 2; ln = hi3[ax] - lo3[ax]
    back = P[np.abs(P[:, ax] - mid) < ln * 0.14][:, 2].max() - lo3[2]
    k = (SHOULDER / back) if SHOULDER > 0 else 1.0
    S *= k
    BC = Vector(((lo3[0] + hi3[0]) / 2 * k, (lo3[1] + hi3[1]) / 2 * k, lo3[2] * k))
    print('beast: long axis %s, length %.2f m, back %.2f m, full height %.2f m, columns %d, HD %d' % ('xy'[ax], ln * k, back * k, (hi3[2] - lo3[2]) * k, NCOL, HD))
def pose(clip, f, yaw_k, extra=None):
    if BEAST:
        set_clip(clip); sc.frame_set(int(f), subframe=f - int(f))
        arm.location = (-BC.x, -BC.y, -BC.z); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
        if extra: extra()
        pivot.rotation_euler = (0, 0, -math.radians(yaw_k * 45) + math.radians(YAW))
        return
    if STATIC:
        arm.location = (-S * CEN.x, -S * CEN.y, -S * CEN.z + HOVER)
        arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
        if extra: extra()
        pivot.rotation_euler = (0, 0, -math.radians(yaw_k * 45) + math.radians(YAW))
        return
    set_clip(clip); sc.frame_set(int(f), subframe=f - int(f)); bpy.context.view_layer.update()
    hp = bone_pos(hipn)
    arm.location = (-S * hp.x, -S * hp.y, 0)
    arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
    if extra: extra()
    pivot.rotation_euler = (0, 0, -math.radians(yaw_k * 45) + math.radians(YAW))

def analyse_walk():
    lo, hi = set_clip('walk')
    foot = [b.name for b in arm.pose.bones if 'Foot' in b.name or 'Limb_3' in b.name or 'Limb_2' in b.name]
    fn = foot[0] if foot else None
    if not fn: return lo, hi
    vals = []
    fr = np.arange(lo, hi, 0.5)
    for f in fr:
        sc.frame_set(int(f), subframe=float(f - int(f))); bpy.context.view_layer.update()
        vals.append((bone_pos(fn) - bone_pos(hipn)).x)
    v = np.array(vals); v = v - v.mean()
    cr = [i for i in range(1, len(v)) if v[i - 1] < 0 <= v[i]]
    if len(cr) >= 2: return fr[cr[0]], fr[cr[1]]
    return lo, hi

def analyse_peak(clip, bone):
    lo, hi = set_clip(clip); fr = np.arange(lo, hi, 1.0); ps = []
    for f in fr:
        sc.frame_set(int(f)); bpy.context.view_layer.update(); ps.append(np.array(bone_pos(bone) - bone_pos(hipn)))
    sp = np.linalg.norm(np.diff(np.array(ps), axis=0), axis=1)
    return fr[int(sp.argmax())], lo, hi

plan = []  # (clip, frame, extra)
has = lambda c: c in acts
def span(clip, ts, part=1.0):
    lo, hi = set_clip(clip)
    return [(clip, lo + (hi - lo) * part * t, None) for t in ts]
if BEAST:
    plan += span('idle', (0, .25, .5, .75))
    plan += span('walk', [i / 8 for i in range(8)], 0.5)            # the clip holds two cycles
    if has('attack'):
        plan += span('attack', (.2, .44, .58, .8)); plan += span('attack', (.3, .5, .7))
    else:
        # no attack clip (deer): a butt with the lowered head, built from the standing pose
        lo, hi = set_clip('idle')
        def butt(p, wind=0.0):
            def f():
                arm.rotation_euler = (0, math.radians(10 * p - 6 * wind), 0)
                arm.location.x += (0.30 * p - 0.10 * wind) * (SHOULDER or height)
            return f
        for p, wd in ((0.0, 1.0), (0.6, 0.0), (1.0, 0.0), (0.35, 0.0)): plan.append(('idle', lo, butt(p, wd)))
        plan += span('idle', (.1, .4, .7))
    plan += span('hit', (.35, .65))
    plan += span('die', (.2, .4, .6, .8, 1.0))
    plan += span('run', [i / 6 for i in range(6)], 0.5)
    if has('graze'): plan += span('graze', (.08, .22, .4, .55, .7, .9))
elif not QUAD and not STATIC:
    lo, hi = set_clip('idle')
    for t in (0, 14, 28, 14): plan.append(('idle', lo + t, None))
    a, b = analyse_walk()
    for i in range(8): plan.append(('walk', a + (b - a) * i / 8, None))
    mc = 'slash' if has('slash') else 'hit_to_body_01'
    hand = 'R_Hand' if 'R_Hand' in arm.pose.bones else hipn
    pk, lo, hi = analyse_peak(mc, hand)
    for d in (-7, -2, 2, 8): plan.append((mc, min(max(pk + d, lo), hi), None))
    fc = 'fire' if has('fire') else mc
    lo, hi = set_clip(fc)
    for t in (0.35, 0.5, 0.65): plan.append((fc, lo + (hi - lo) * t, None))
    lo, hi = set_clip('hit_to_body_01')
    for t in (0.25, 0.5): plan.append(('hit_to_body_01', lo + (hi - lo) * t, None))
    lo, hi = set_clip('fall')
    for t in (0.2, 0.4, 0.6, 0.8, 1.0): plan.append(('fall', lo + (hi - lo) * t, None))
elif STATIC:
    # no skeleton: idle hum / bob, rolling walk, lunge or recoil attack, flinch, collapse
    mach = STYLE == 'machine'
    def tf(dx=0.0, dz=0.0, pitch=0.0, roll=0.0, sz=1.0, yaw=0.0):
        def f():
            arm.location.x += dx; arm.location.z += dz
            arm.rotation_euler = (math.radians(roll), math.radians(pitch), math.radians(yaw))
            arm.scale = (S, S, S * sz)
        return f
    for p in (0.0, 0.5, 1.0, 0.5):                                   # idle
        plan.append((None, 0, tf(dz=(0.05 if HOVER else 0.012) * p * height, yaw=(0 if HOVER else 2.5 * (p - 0.5)))))
    for i in range(8):                                               # walk: rocking on the tracks / hover sway
        ph = i / 8 * 2 * math.pi
        plan.append((None, 0, tf(dz=abs(math.sin(ph)) * 0.02 * height + (0.03 * height * math.sin(ph) if HOVER else 0), pitch=3.0 * math.sin(ph), roll=2.0 * math.cos(ph))))
    for p in (0.35, 1.0, 0.7, 0.2): plan.append((None, 0, tf(dx=0.22 * p * height, pitch=-(9 if mach else 14) * p)))      # melee: ram / slam
    for p in (0.4, 1.0, 0.4): plan.append((None, 0, tf(dx=-0.06 * p * height, pitch=5 * p)))                             # shoot: recoil
    for p in (1.0, 0.5): plan.append((None, 0, tf(dx=-0.05 * p * height, roll=7 * p, pitch=6 * p)))                     # hit
    for p in (0.25, 0.5, 0.75, 0.95, 1.0):                                                                                # death: topple
        plan.append((None, 0, tf(dz=-HOVER * p - 0.10 * height * p, roll=(38 if mach else 80) * p, pitch=(16 if mach else 0) * p)))
else:
    # walk-only rig (quadrupeds, insects): everything else is built from the walk pose
    a, b = analyse_walk()
    st = a
    hz = lambda: S * bone_pos(hipn).z
    def breathe(p):
        def f():
            arm.scale = (S, S * (1.0 + 0.012 * p), S * (1.0 + 0.03 * p)); arm.rotation_euler = (0, math.radians(1.5 * p), 0)
        return f
    for p in (0.0, 0.5, 1.0, 0.5): plan.append(('walk', st, breathe(p)))
    for i in range(8): plan.append(('walk', a + (b - a) * i / 8, None))
    def lunge(p, wind=0.0):
        def f():
            arm.rotation_euler = (0, math.radians(-16 * p + 10 * wind), 0)
            arm.location.x += 0.32 * p * height * 1.6 - 0.12 * wind * height
            arm.location.z += 0.10 * math.sin(math.pi * min(p, 1.0)) * height
        return f
    plan.append(('walk', a + (b - a) * 0.15, lunge(0.0, 1.0)))       # wind up
    plan.append(('walk', a + (b - a) * 0.30, lunge(0.6)))
    plan.append(('walk', a + (b - a) * 0.45, lunge(1.0)))            # bite / strike
    plan.append(('walk', a + (b - a) * 0.60, lunge(0.35)))
    for p in (0.5, 1.0, 0.4): plan.append(('walk', a + (b - a) * 0.25, lunge(p)))
    def flinch(p):
        def f():
            arm.rotation_euler = (math.radians(12 * p), math.radians(9 * p), 0); arm.location.x -= 0.10 * p * height
        return f
    for p in (1.0, 0.5): plan.append(('walk', st, flinch(p)))
    def roll(p):
        def f():
            arm.rotation_euler = (math.radians(88 * p), 0, math.radians(12 * p))
            arm.location.z = -hz() * 0.72 * p
        return f
    for p in (0.25, 0.5, 0.75, 0.95, 1.0): plan.append(('walk', a + (b - a) * (0.1 + 0.2 * p), roll(p)))
assert len(plan) == NCOL, len(plan)

# ---------------------------------------------------------------- hands, head and chest (--hands) and the extra poses (--extra)
# A weapon is not painted into a figure's sheet: the game lays a picture of it over the hand (assets/hands/, made by
# tools/art_hands.py), and so can show every weapon on every figure. For that it has to know, for each frame of the
# sheet, where the hand is on the picture, which way the weapon points and whether the body hides it. --hands works that
# out from the skeleton (nothing is rendered) and writes it to assets/chars/hands.json. The same goes for the head and
# the chest, which helmets and vests are laid on.
# --extra renders the poses the clips do not have (drawing a weapon, reloading, using something in the hands) into
# <id>_x.webp: 9 more columns, numbered on from the main sheet (26-28 draw, 29-31 reload, 32-34 use).
# --wear renders stiff body armour on this figure: one sheet a vest (assets/wear/<vest>__<id>.webp). The vest hangs on
# the chest bone and the figure itself is only there to cover it, so an arm, a backpack or a coat tail in front of the
# vest stays in front. Each frame is cut to the vest and packed; the manifest says where each piece lies in its frame.
HANDS = bool(opt('--hands', False)); EXTRA = bool(opt('--extra', False)); WEAR = opt('--wear', None)
XCOLS = 0
if (HANDS or EXTRA or WEAR) and not (BEAST or QUAD or STATIC) and has('fire') and has('idle'):
    LARM = [b.name for b in arm.pose.bones if b.name.startswith('L_') and any(t in b.name for t in ('Clavicle', 'Upperarm', 'Forearm', 'Hand', 'Thumb', 'Index', 'Mid', 'Ring', 'Pinky', 'Elbow'))]
    def basis(clip, f):
        set_clip(clip); sc.frame_set(int(f), subframe=f - int(f)); bpy.context.view_layer.update()
        return {b.name: b.matrix_basis.copy() for b in arm.pose.bones}
    _ilo = set_clip('idle')[0]; _flo, _fhi = set_clip('fire')
    P_IDLE = basis('idle', _ilo); P_AIM = basis('fire', _flo)
    def blend(t, only=None, base=None):
        """The standing pose turned into the aiming pose by t (0..1); only: just these bones, the rest stays `base`."""
        def f():
            ad.action = None
            for b in arm.pose.bones:
                if only is not None and b.name not in only: b.matrix_basis = (base or P_IDLE)[b.name]
                else: b.matrix_basis = P_IDLE[b.name].lerp(P_AIM[b.name], t)
            bpy.context.view_layer.update()
        return f
    for t in (0.34, 0.68, 1.0): plan.append(('@', blend(t), None))                            # draw (holster: backwards)
    for t in (0.45, 0.0, 0.55): plan.append(('@', blend(t, LARM, P_AIM), None))                # reload: the left hand goes to the belt and comes back
    for t in (0.55, 0.9, 0.6): plan.append(('@', blend(t), None))                              # use: both hands come up in front of the chest
    # Carrying a long gun with both hands (columns 35-38 standing, 39-46 walking): the body of the standing or walking
    # clip with the two arms of the aiming pose, swung down about the line through the shoulders. Both hands turn about
    # the same line, so they keep their place on the gun: the butt stays at the shoulder and the muzzle points at the
    # ground ahead (a low ready).
    ARMS = [b.name for b in arm.pose.bones if b.name[:2] in ('L_', 'R_') and any(t in b.name for t in ('Clavicle', 'Upperarm', 'Forearm', 'Hand', 'Thumb', 'Index', 'Mid', 'Ring', 'Pinky', 'Elbow'))]
    CARRY_LOW = float(opt('--carry-low', 50))
    def carry(clip, f):
        def fn():
            set_clip(clip); sc.frame_set(int(f), subframe=f - int(f)); bpy.context.view_layer.update()
            base = {b.name: b.matrix_basis.copy() for b in arm.pose.bones}
            ad.action = None
            for b in arm.pose.bones: b.matrix_basis = P_AIM[b.name] if b.name in ARMS else base[b.name]
            bpy.context.view_layer.update()
            pb = arm.pose.bones
            lu, ru, rh = pb.get('L_Upperarm'), pb.get('R_Upperarm'), pb.get('R_Hand')
            if not (lu and ru and rh) or CARRY_LOW == 0: return
            ax = (ru.head - lu.head).normalized()
            def swing(deg):
                for b in (lu, ru):
                    h = b.head.copy()
                    b.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, ax) @ Matrix.Translation(-h) @ b.matrix
                    bpy.context.view_layer.update()
            z0 = rh.head.z
            swing(CARRY_LOW)
            if rh.head.z > z0: swing(-2 * CARRY_LOW)                                           # that was upwards: the other way
        return fn
    _ilo2 = set_clip('idle')[0]
    for t in (0, 14, 28, 14): plan.append(('@', carry('idle', _ilo2 + t), None))
    _wa, _wb = analyse_walk()
    for i in range(8): plan.append(('@', carry('walk', _wa + (_wb - _wa) * i / 8), None))
    XCOLS = 21
    _pose0 = pose
    def pose(clip, f, yaw_k, extra=None):
        if clip != '@': return _pose0(clip, f, yaw_k, extra)
        f()                                                                                    # (the blend sits in the frame slot)
        hp = bone_pos(hipn)
        arm.location = (-S * hp.x, -S * hp.y, 0); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
        pivot.rotation_euler = (0, 0, -math.radians(yaw_k * 45) + math.radians(YAW))

def _world_verts():
    dg = bpy.context.evaluated_depsgraph_get(); pts = []; tris = []; n0 = 0
    for m in meshes:
        ev = m.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles()
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co)
        M = np.array(ev.matrix_world); pts.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3])
        tr = np.empty(len(me.loop_triangles) * 3, np.int32); me.loop_triangles.foreach_get('vertices', tr); tris.append(tr.reshape(-1, 3) + n0)
        n0 += len(me.vertices); ev.to_mesh_clear()
    return np.concatenate(pts), np.concatenate(tris)

if HANDS or EXTRA or WEAR:
    # The sheet in the game was rendered at some height and yaw that nobody wrote down: both are read back from it.
    RV = np.array(right); UV = np.array(up); BV = np.array(back)
    def project(P): return np.stack([P @ RV * PX, -(P @ UV) * PX], axis=1)           # logical px from the anchor
    sheet_path = next((os.path.join(OUT, out_id + e) for e in ('.webp', '.png') if os.path.exists(os.path.join(OUT, out_id + e))), None)
    if sheet_path and not opt('--nofit', False):
        Image.MAX_IMAGE_PIXELS = None
        sh = Image.open(sheet_path).convert('RGBA'); kk = sh.width / (FRAME * NCOL if abs(sh.width / (FRAME * NCOL) - round(sh.width / (FRAME * NCOL))) < 0.01 else FRAME * 26)
        kk = int(round(kk))
        def alpha(k_):
            a = np.asarray(sh.crop((0, k_ * FRAME * kk, FRAME * kk, (k_ + 1) * FRAME * kk)).resize((FRAME, FRAME), Image.BOX))[:, :, 3] > 60
            return a
        def mask(k_):
            pose(*plan[0][:2], k_, plan[0][2]); bpy.context.view_layer.update()
            q = project(_world_verts()[0]) + np.array(ANCH)
            m = np.zeros((FRAME, FRAME), bool); xi = np.clip(q[:, 0].round().astype(int), 0, FRAME - 1); yi = np.clip(q[:, 1].round().astype(int), 0, FRAME - 1)
            m[yi, xi] = True
            m[1:] |= m[:-1].copy(); m[:, 1:] |= m[:, :-1].copy()
            return m, q
        best = None
        for yw in ((YAW,) if opt('--yaw', None) is not None else (0, 90, 180, 270)):
            YAW = yw
            for it in range(3):                                                                # height: the top of the figure above its feet
                r = []
                for k_ in (0, 2, 5):
                    a = alpha(k_); m, q = mask(k_)
                    r.append((ANCH[1] - np.argwhere(a)[:, 0].min()) / max(1e-6, ANCH[1] - q[:, 1].min()))
                S *= float(np.mean(r))
            iou = []
            for k_ in (0, 1, 3, 6):
                a = alpha(k_); m, q = mask(k_); iou.append((a & m).sum() / max(1, (a | m).sum()))
            if best is None or np.mean(iou) > best[0]: best = (float(np.mean(iou)), yw, S)
        _, YAW, S = best
        print('fit %s: height %.3f m, yaw %d, silhouette overlap %.2f' % (out_id, S * h0, YAW, best[0]), flush=True)
        if best[0] < 0.55: print('WARNING: the model does not match the sheet (overlap %.2f)' % best[0], flush=True)

if HANDS:
    from mathutils.bvhtree import BVHTree
    B = arm.data.bones
    def bn(*names):
        for n_ in names:
            if n_ in arm.pose.bones: return n_
        return None
    RH, LH, HEAD, CHEST = bn('R_Hand'), bn('L_Hand'), bn('Head'), bn('Spine02', 'Spine01')
    if not (RH and LH and HEAD and CHEST): raise SystemExit('no hand, head or chest bone in %s' % glb)
    def kid(hand, key):
        return next((b.name for b in arm.pose.bones[hand].children if key in b.name), None)
    # which way the figure looks in its rest pose: from heel to toe
    foot = bn('L_Foot'); toe = bn('L_ToeBase')
    FR = (B[toe].head_local - B[foot].head_local) if foot and toe else Vector((1, 0, 0))
    FR.z = 0; FR.normalize()
    def loc_dir(bone, v): return (B[bone].matrix_local.to_3x3().inverted() @ v).normalized()
    HEAD_F, HEAD_U = loc_dir(HEAD, FR), loc_dir(HEAD, Vector((0, 0, 1)))
    CH_F, CH_U = loc_dir(CHEST, FR), loc_dir(CHEST, Vector((0, 0, 1)))
    def tile(f, u):
        """Which picture of the 24 x 7 set shows something pointing along f (u: its top)."""
        pi_ = int(round((math.degrees(math.asin(max(-1.0, min(1.0, f.z)))) + 90) / 30))
        if pi_ in (0, 6): th = math.atan2(u.y, u.x) if f.z < 0 else math.atan2(-u.y, -u.x)
        else: th = math.atan2(f.y, f.x)
        return int(round(math.degrees(th) / 15)) % 24 + 24 * pi_
    def fine(f, u):
        """Head and chest are followed more closely: heading in 10 degree steps (0-35), pitch in 15 degree steps (0-12, 6 = level)."""
        pi_ = int(round((math.degrees(math.asin(max(-1.0, min(1.0, f.z)))) + 90) / 15))
        if pi_ in (0, 12): th = math.atan2(u.y, u.x) if f.z < 0 else math.atan2(-u.y, -u.x)
        else: th = math.atan2(f.y, f.x)
        return int(round(math.degrees(th) / 10)) % 36, pi_
    TR = {k_: [] for k_ in ('gun1', 'gun2', 'melee', 'fist', 'left', 'head', 'chest')}
    cols = len(plan)
    rows = {k_: [[None] * cols for _ in range(8)] for k_ in TR}
    for ci, (clip, f, extra) in enumerate(plan):
        pose(clip, f, 0, extra); bpy.context.view_layer.update()
        MW = arm.matrix_world.copy()
        def wp(name): return MW @ arm.pose.bones[name].head
        def wd(name, v): return ((MW @ arm.pose.bones[name].matrix).to_3x3() @ v).normalized()
        V, T = _world_verts()
        bvh = BVHTree.FromPolygons([Vector(v) for v in V], [tuple(int(i) for i in t) for t in T])
        hands = {}
        for side, hb in (('r', RH), ('l', LH)):
            wr = wp(hb); mid = kid(hb, 'Mid') or kid(hb, 'Index'); th = kid(hb, 'Thumb')
            d = (wp(mid) - wr) if mid else wd(hb, Vector((0, 1, 0)))
            ln = d.length; d = d.normalized()
            palm = wr + d * ln * 0.75
            r = (wp(th) - wr) if th else wd(hb, Vector((1, 0, 0)))
            r = (r - d * r.dot(d)).normalized()
            hands[side] = (palm, d, r)
        pr, dr, rr = hands['r']; pl, dl, rl = hands['l']
        across = pl - pr
        # a long gun lies towards the other hand while that hand supports it; otherwise it is carried at the side, level
        # with the ground and a little muzzle down, pointing where the body faces (along the hanging arm it would stand on its muzzle)
        fwd = wd(CHEST, CH_F); fwd.z = 0
        fwd = fwd.normalized() if fwd.length > 1e-4 else dr
        carry = (fwd * math.cos(math.radians(22)) - Vector((0, 0, 1)) * math.sin(math.radians(22))).normalized()
        aims = 0.12 * S / (1.78 / h0) < across.length < 0.8 and across.normalized().dot(dr) > 0.25
        two = across.normalized() if aims else carry
        # a pistol hangs in the right hand; when the figure aims (its clip is a two-handed stance) it is held out in the forward hand
        one_p, one_d, one_r = (pl, across.normalized(), rl) if aims else (pr, dr, rr)
        mel = (dr * math.cos(math.radians(68)) + rr * math.sin(math.radians(68))).normalized()
        head_p = wp(HEAD); chest_p = wp(CHEST)
        items = {'gun1': (one_p, one_d, one_r, (0.06, 0.13, 0.2)), 'gun2': (pr, two, rr, (-0.2, 0.15, 0.35, 0.55)), 'melee': (pr, mel, dr, (0.2, 0.4, 0.6)),
                 'fist': (pr, dr, rr, (0.03, 0.08)),
                 'left': (pl, dl, rl, (0.05, 0.12)), 'head': (head_p, wd(HEAD, HEAD_F), wd(HEAD, HEAD_U), ()), 'chest': (chest_p, wd(CHEST, CH_F), wd(CHEST, CH_U), ())}
        for k_ in range(8):
            rz = Matrix.Rotation(-math.radians(k_ * 45), 3, 'Z'); rzi = rz.inverted()
            for name, (p, f_, u_, samples) in items.items():
                pk = rz @ p; fk = rz @ f_; uk = rz @ u_
                uk = (uk - fk * uk.dot(fk)); uk = uk.normalized() if uk.length > 1e-5 else Vector((0, 0, 1))
                sx = pk.dot(right) * PX; sy = -pk.dot(up) * PX
                hid = 0
                for s_ in samples:                                                             # does the body stand between this point and the camera?
                    q = p + f_ * s_
                    o = q + (rzi @ back) * 0.03
                    if bvh.ray_cast(o, rzi @ back, 30.0)[0] is not None: hid += 1
                front = 1 if (not samples or hid * 2 <= len(samples)) else 0
                if name in ('head', 'chest'):                                                  # [x, y, heading, pitch]: what is worn there has its own, finer picture set
                    rows[name][k_][ci] = [int(round(sx * 10)), int(round(sy * 10))] + list(fine(fk, uk))
                else:
                    rows[name][k_][ci] = [int(round(sx * 10)), int(round(sy * 10)), tile(fk, uk), front]
        print('track', ci, flush=True)
    # sizes the equipment is fitted to
    sc.frame_set(0); ad.action = None
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    V, _ = _world_verts()
    top = float(V[:, 2].max()); MW = arm.matrix_world
    head_z = (MW @ arm.pose.bones[HEAD].head).z
    lu, ru = bn('L_Upperarm'), bn('R_Upperarm')
    sw = ((MW @ arm.pose.bones[lu].head) - (MW @ arm.pose.bones[ru].head)).length if lu and ru else 0.36
    entry = {'cols': cols, 'frame': FRAME, 'head_h': round(top - head_z, 3), 'shoulders': round(sw, 3), 'height': round(S * h0, 3)}
    if XCOLS: entry['anims'] = {'draw': [NCOL, 3], 'reload': [NCOL + 3, 3], 'use': [NCOL + 6, 3], 'idle2': [NCOL + 9, 4], 'walk2': [NCOL + 13, 8]}; entry['x'] = [NCOL, XCOLS]
    for name in rows:
        flat = []
        for k_ in range(8):
            for ci in range(cols): flat += rows[name][k_][ci]
        entry[name] = flat
    import fcntl
    hp_ = os.path.join(OUT, 'hands.json')
    with open(hp_ + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        allh = json.load(open(hp_)) if os.path.exists(hp_) else {}
        allh[out_id] = entry
        with open(hp_, 'w') as fh:
            fh.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(k_), json.dumps(allh[k_], separators=(',', ':'))) for k_ in sorted(allh)) + '\n}\n')
    print('hands', out_id, 'columns', cols, 'head', entry['head_h'], 'shoulders', entry['shoulders'], flush=True)
    if not EXTRA: sys.exit(0)

if WEAR:
    WEAR_SRC = opt('--wear-src', '/mnt/project-files/assets/tripo/ausruestung')
    VESTS = {
        # id               file ("_godot.glb")          clip   top    len    tone   in the file the front is +X, the wearer's left +Y
        #   clip  cut everything further out than this share of the half width (sleeves and arm pieces would hang stiff)
        #   top   share of the height above the shoulder line (collar, neck ring)
        #   len   how far down it reaches, in lengths shoulder joint to hip joint
        #   tone  how much of its brightness stays (pale plates would glow beside the dark coats of the figures)
        'vest_flak':      ('09_plattenweste_gruen',    None,  0.05,  1.00,  0.62),
        'vest_plate':     ('11_plattenweste_grau',     None,  0.06,  1.00,  0.95),
        'vest_plate_mk2': ('12_plattenweste_sand',     None,  0.08,  1.00,  0.72),
        'vest_leather':   ('21_lederweste_riemen',     None,  0.04,  1.05,  0.85),
        'vest_utility':   ('23_taschenweste',          None,  0.04,  1.05,  0.72),
        'vest_apron':     ('24_schuerzenruestung',     0.74,  0.06,  1.10,  0.90),
        'vest_medic':     ('02_sanitaeter_ruestung',   0.56,  0.10,  1.10,  0.70),
        'vest_frame':     ('03_rahmen_torso',          0.62,  0.10,  1.00,  0.90),
        'vest_diver':     ('04_taucher_torso',         None,  0.14,  1.05,  0.90),
    }
    want = list(VESTS) if WEAR is True or WEAR == 'all' else [v for v in str(WEAR).split(',') if v]
    for v in want:
        if v not in VESTS: raise SystemExit('unknown vest %s' % v)
    import bmesh
    B = arm.data.bones
    def bn(*names):
        for n_ in names:
            if n_ in arm.pose.bones: return n_
        return None
    CHEST, HIPB = bn('Spine02', 'Spine01'), bn('Hip')
    LU, RU = bn('L_Upperarm'), bn('R_Upperarm')
    if not (CHEST and HIPB and LU and RU): raise SystemExit('no chest, hip or shoulder bone in %s' % glb)
    # ---- the torso in the rest pose, in the armature's own space: forward, left, up, how wide and deep
    sc.frame_set(0); ad.action = None
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    arm.location = (0, 0, 0); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S); pivot.rotation_euler = (0, 0, 0)
    bpy.context.view_layer.update()
    AW = arm.matrix_world.copy(); AWI = np.array(AW.inverted())
    V, _ = _world_verts()
    VL = V @ AWI[:3, :3].T + AWI[:3, 3]
    kind = []                                             # 0 torso, 1 arm, 2 leg, 3 head: by the bone that moves the vertex most
    ARMK = ('Upperarm', 'Forearm', 'Hand', 'Thumb', 'Index', 'Mid', 'Ring', 'Pinky', 'Elbow'); LEGK = ('Thigh', 'Calf', 'Foot', 'Toe', 'Knee'); HEADK = ('Head', 'Neck')
    for m in meshes:
        names = [g.name for g in m.vertex_groups]
        for v in m.data.vertices:
            best = max(v.groups, key=lambda g: g.weight, default=None)
            n_ = names[best.group] if best is not None else ''
            kind.append(1 if any(t in n_ for t in ARMK) else 2 if any(t in n_ for t in LEGK) else 3 if any(t in n_ for t in HEADK) else 0)
    kind = np.array(kind)
    if len(kind) != len(VL): raise SystemExit('the meshes changed their vertex count when evaluated')
    foot = bn('L_Foot'); toe = bn('L_ToeBase')
    FR = (B[toe].head_local - B[foot].head_local) if foot and toe else Vector((1, 0, 0))
    FR.z = 0; FR.normalize(); UPV = Vector((0, 0, 1)); LEFT = UPV.cross(FR)
    zh = B[HIPB].head_local.z; zs = (B[LU].head_local.z + B[RU].head_local.z) / 2; T = zs - zh
    sp = B[CHEST].head_local
    band = (kind == 0) & (VL[:, 2] > zh + 0.25 * T) & (VL[:, 2] < zh + 0.62 * T)
    fw = VL[band] @ np.array(FR) - sp.dot(FR); lf = VL[band] @ np.array(LEFT) - sp.dot(LEFT)
    f_ = float(np.percentile(fw, 99)); b_ = float(-np.percentile(fw, 1)); wd_ = float(np.percentile(lf, 99) - np.percentile(lf, 1)); lc = float((np.percentile(lf, 99) + np.percentile(lf, 1)) / 2)
    b_ = min(b_, 0.9 * f_)                               # a backpack or a coat's back is not the back: it will stand out of the vest
    print('torso of %s: width %.3f, front %.3f, back %.3f, shoulder to hip %.3f (model units; one unit = %.2f m)' % (out_id, wd_, f_, b_, T, S), flush=True)
    # ---- the vests: cut, measured the same way, laid on the torso, hung on the chest bone
    body_mats = set(bpy.data.materials)
    roots = {}
    for vid in want:
        src, clip, top, ln, _tone = VESTS[vid]
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(WEAR_SRC, src + '_godot.glb'))
        new = [o for o in bpy.data.objects if o not in before]
        vm = [o for o in new if o.type == 'MESH']
        bpy.context.view_layer.update()
        if clip is not None:
            for o in vm:
                bm_ = bmesh.new(); bm_.from_mesh(o.data)
                mwi = o.matrix_world.inverted()
                ys = [(o.matrix_world @ v.co).y for v in bm_.verts]; half = max(abs(min(ys)), abs(max(ys)))
                for sgn in (1, -1):
                    geom = bm_.verts[:] + bm_.edges[:] + bm_.faces[:]
                    co = mwi @ Vector((0, sgn * clip * half, 0)); no = (mwi.to_3x3() @ Vector((0, sgn, 0))).normalized()
                    bmesh.ops.bisect_plane(bm_, geom=geom, plane_co=co, plane_no=no, clear_outer=True)
                bm_.to_mesh(o.data); bm_.free(); o.data.update()
            bpy.context.view_layer.update()
        P = np.concatenate([np.array([o.matrix_world @ v.co for v in o.data.vertices]) for o in vm])
        lo, hi = P.min(axis=0), P.max(axis=0); H = hi[2] - lo[2]
        bd = P[(P[:, 2] > lo[2] + 0.2 * H) & (P[:, 2] < lo[2] + 0.5 * H)]
        vx0, vx1 = np.percentile(bd[:, 0], 1), np.percentile(bd[:, 0], 99); vy0, vy1 = np.percentile(bd[:, 1], 1), np.percentile(bd[:, 1], 99)
        sx = (f_ + b_) * 1.12 / (vx1 - vx0); sy = wd_ * 1.10 / (vy1 - vy0); sz = (0.08 + ln) * T / ((1 - top) * H)
        # model point -> armature space: its band centre goes to the torso's, its shoulder line a little above the joints
        cx = (vx0 + vx1) / 2; cy = (vy0 + vy1) / 2; zsh = hi[2] - top * H
        org = Vector(sp) - FR * sp.dot(FR) - LEFT * sp.dot(LEFT); org.z = 0
        org += FR * (sp.dot(FR) + (f_ - b_) / 2) + LEFT * (sp.dot(LEFT) + lc) + UPV * (zs + 0.08 * T)
        Rm = Matrix((FR * sx, LEFT * sy, UPV * sz)).transposed().to_4x4()
        ML = Matrix.Translation(org) @ Rm @ Matrix.Translation(Vector((-cx, -cy, -zsh)))
        root = bpy.data.objects.new('wear_' + vid, None); sc.collection.objects.link(root)
        for o in new:
            if o.parent is None:
                mw = o.matrix_world.copy(); o.parent = root; o.matrix_parent_inverse = Matrix.Identity(4); o.matrix_world = mw
        bpy.context.view_layer.update()
        root.parent = arm; root.parent_type = 'BONE'; root.parent_bone = CHEST
        bpy.context.view_layer.update()
        root.matrix_world = AW @ ML
        bpy.context.view_layer.update()
        roots[vid] = (root, vm)
        print('vest %s: scale depth %.2f width %.2f height %.2f' % (vid, sx, sy, sz), flush=True)
    for mat in bpy.data.materials:
        if mat not in body_mats and mat.use_nodes:
            for n in mat.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    n.inputs['Roughness'].default_value = 0.85
                    if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.25
    if not opt('--wear-show', False):
        for m in meshes: m.is_holdout = True              # the figure only covers
    def show(vid):
        for v2, (root, vm) in roots.items():
            for o in vm: o.hide_render = v2 != vid
    cols_w = [0, 6, 13, 17, 24, NCOL + 2, NCOL + 7][:5 + (2 if XCOLS else 0)] if TEST else list(range(NCOL + XCOLS))
    # --add: the frames a vest's sheet already holds are taken from it, only the columns after them are rendered
    WOUT = os.path.join(ROOT, 'assets', 'wear'); keepc = 0; oldw = {}
    if opt('--add', False) and not TEST:
        Image.MAX_IMAGE_PIXELS = None
        man0 = json.load(open(os.path.join(WOUT, 'manifest.json'))) if os.path.exists(os.path.join(WOUT, 'manifest.json')) else {}
        for vid in want:
            e0 = man0.get('%s__%s' % (vid, out_id)); p0 = os.path.join(WOUT, '%s__%s.webp' % (vid, out_id))
            if e0 and os.path.exists(p0): oldw[vid] = (e0, Image.open(p0).convert('RGBA'))
        if len(oldw) == len(want):
            keepc = min([int(opt('--keep', 99)), NCOL + XCOLS] + [int(e0['cols']) for e0, _ in oldw.values()])
            cols_w = list(range(keepc, NCOL + XCOLS))
        print('kept %d columns of %d vest sheet(s) of %s' % (keepc, len(oldw), out_id), flush=True)
    F2 = FRAME * SS
    tmpw = '/tmp/tripo_wear_%s.png' % out_id
    frames = {vid: {} for vid in want}
    import time as _time
    t0 = _time.time()
    for ci, c in enumerate(cols_w):
        clip, f, extra = plan[c]
        for k_ in range(8):
            pose(clip, f, k_, extra)
            for vid in want:
                show(vid)
                sc.render.filepath = tmpw; bpy.ops.render.render(write_still=True)
                fr = np.asarray(Image.open(tmpw).convert('RGBA')).astype(np.float32)
                fr[:, :, :3] *= VESTS[vid][4]
                frames[vid][(k_, c)] = Image.fromarray(fr.clip(0, 255).astype(np.uint8), 'RGBA')
        print('wear col', c, '%.0f s' % (_time.time() - t0), flush=True)
    if TEST:
        for vid in want:
            bg = Image.new('RGBA', (F2 * len(cols_w), F2 * 8), (70, 64, 58, 255))
            body = Image.open(sheet_path).convert('RGBA') if sheet_path else None
            xb = os.path.join(OUT, out_id + '_x.webp'); xbody = Image.open(xb).convert('RGBA') if os.path.exists(xb) else None
            for ci, c in enumerate(cols_w):
                for k_ in range(8):
                    if body is not None and c < NCOL: bg.alpha_composite(body.crop((c * F2, k_ * F2, (c + 1) * F2, (k_ + 1) * F2)), (ci * F2, k_ * F2))
                    elif xbody is not None and c >= NCOL: bg.alpha_composite(xbody.crop(((c - NCOL) * F2, k_ * F2, (c - NCOL + 1) * F2, (k_ + 1) * F2)), (ci * F2, k_ * F2))
                    bg.alpha_composite(frames[vid][(k_, c)], (ci * F2, k_ * F2))
            bg.convert('RGB').save('/tmp/tripo_wear_test_%s__%s.jpg' % (vid, out_id), quality=88)
        print('done wear test', out_id); sys.exit(0)
    os.makedirs(WOUT, exist_ok=True)
    ncol = NCOL + XCOLS; PAD = 4; MAXW = 4096
    entries = {}
    for vid in want:
        cuts = []
        for k_ in range(8):
            for c in range(ncol):
                if c < keepc:                                                              # as it lies in the sheet that exists
                    e0, sh0 = oldw[vid]; r0 = e0['rects'][(k_ * int(e0['cols']) + c) * 6:(k_ * int(e0['cols']) + c) * 6 + 6]
                    if r0[:4] == [0, 0, 4, 4]: cuts.append(None)
                    else: cuts.append((sh0.crop((r0[0], r0[1], r0[0] + r0[2], r0[1] + r0[3])), int(r0[4]), int(r0[5])))
                    continue
                im = frames[vid][(k_, c)]; a = np.asarray(im)[:, :, 3] > 6
                if not a.any(): cuts.append(None); continue
                ys_, xs_ = np.where(a); x0, x1, y0, y1 = xs_.min(), xs_.max() + 1, ys_.min(), ys_.max() + 1
                cuts.append((im.crop((x0, y0, x1, y1)), int(x0), int(y0)))
        # shelves, tallest first; the corner (0, 0) stays empty for frames that show nothing of the vest
        order = sorted([i for i, c_ in enumerate(cuts) if c_], key=lambda i: -cuts[i][0].height)
        x, y, rowh, place = 8 + PAD, 0, 0, {}
        for i in order:
            w_, h_ = cuts[i][0].size
            if x + w_ > MAXW: x = 0; y += rowh + PAD; rowh = 0
            place[i] = (x, y); x += w_ + PAD; rowh = max(rowh, h_)
        sheet = Image.new('RGBA', (MAXW if y > 0 else max(16, x), max(16, y + rowh)), (0, 0, 0, 0))
        rects = []
        for i, c_ in enumerate(cuts):
            if c_ is None: rects += [0, 0, 4, 4, 0, 0]; continue
            sheet.paste(c_[0], place[i]); rects += [place[i][0], place[i][1], c_[0].width, c_[0].height, c_[1], c_[2]]
        name = '%s__%s' % (vid, out_id)
        sheet.save(os.path.join(WOUT, name + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
        entries[name] = {'s': SS, 'cols': ncol, 'frame': FRAME, 'anchor': list(ANCH), 'size': list(sheet.size), 'rects': rects}
        print('sheet %s %dx%d' % (name, sheet.width, sheet.height), flush=True)
    import fcntl
    mp = os.path.join(WOUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        man = json.load(open(mp)) if os.path.exists(mp) else {}
        man.update(entries)
        with open(mp, 'w') as fh:
            fh.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(k_), json.dumps(man[k_], separators=(',', ':'))) for k_ in sorted(man)) + '\n}\n')
    print('done wear', out_id)
    sys.exit(0)

if EXTRA:
    if not XCOLS: raise SystemExit('%s has no idle and fire clip to build the extra poses from' % glb)
    tmp = '/tmp/tripo_%s_x.png' % out_id
    xs = Image.new('RGBA', (FRAME * SS * XCOLS, FRAME * SS * 8), (0, 0, 0, 0))
    x0_ = 0
    xpath = os.path.join(OUT, out_id + '_x.webp')
    if opt('--add', False) and os.path.exists(xpath) and not TEST:                             # --add: columns the sheet has stay as they are
        Image.MAX_IMAGE_PIXELS = None
        oldx = Image.open(xpath).convert('RGBA'); x0_ = min(XCOLS, oldx.width // (FRAME * SS), int(opt('--keep', 99)))   # --keep 9: redo the carrying poses
        xs.paste(oldx.crop((0, 0, x0_ * FRAME * SS, FRAME * SS * 8)), (0, 0))
        print('kept %d extra columns of %s' % (x0_, out_id), flush=True)
    xcols = [int(c_) for c_ in str(opt('--cols')).split(',')] if opt('--cols', None) else list(range(x0_, XCOLS))
    for ci in xcols:
        clip, f, extra = plan[NCOL + ci]
        for k_ in range(8):
            pose(clip, f, k_, extra)
            sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
            xs.paste(Image.open(tmp).convert('RGBA'), (ci * FRAME * SS, k_ * FRAME * SS))
        print('extra col', ci, flush=True)
    if TEST:
        bg = Image.new('RGBA', xs.size, (70, 64, 58, 255)); bg.alpha_composite(xs); bg.convert('RGB').save('/tmp/tripo_test_%s_x.jpg' % out_id, quality=85)
    else:
        xs.save(os.path.join(OUT, out_id + '_x.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
        import fcntl
        mp = os.path.join(OUT, 'manifest.json')
        with open(mp + '.lock', 'w') as lk:
            fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp))
            man[out_id + '_x'] = {'frame': FRAME, 'anchor': list(ANCH), 'layer': 'body', 'bare_head': False, 'flash': False, 'tripo': True, 's': SS, 'first': NCOL}
            json.dump(man, open(mp, 'w'), indent=1)
    print('done extra', out_id)
    sys.exit(0)

tmp = '/tmp/tripo_%s.png' % out_id
def render():
    sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
    im = Image.open(tmp).convert('RGBA')
    a = np.asarray(im).astype(np.float32) / 255
    return im if HD == SS else im.resize((FRAME, FRAME), Image.LANCZOS)

dirs = range(8)
cols = range(NCOL)
if TEST:
    cols = [0, 6, 13, 17, 24] + ([27, NCOL - 3] if BEAST else [])
F2 = FRAME * HD
sheet = Image.new('RGBA', (F2 * (len(list(cols))), F2 * 8), (0, 0, 0, 0))
for ci, c in enumerate(cols):
    clip, f, extra = plan[c]
    for k in dirs:
        pose(clip, f, k, extra)
        sheet.paste(render(), (ci * F2, k * F2))
    print('col', c, flush=True)
if TEST:
    bg = Image.new('RGBA', sheet.size, (70, 64, 58, 255)); bg.alpha_composite(sheet); bg.save('/tmp/tripo_test_%s.png' % out_id)
else:
    import fcntl
    for ext in ('.png', '.png.import', '.webp'):
        try: os.remove(os.path.join(OUT, out_id + ext))
        except OSError: pass
    if HD > 1: sheet.save(os.path.join(OUT, out_id + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    else: sheet.save(os.path.join(OUT, out_id + '.png'))
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp))
        man[out_id] = {'frame': FRAME, 'anchor': list(ANCH), 'layer': 'body', 'bare_head': False, 'flash': False, 'tripo': True}
        if HD > 1: man[out_id]['s'] = HD
        if BEAST:
            man[out_id]['run'] = [26, 6]
            if has('graze'): man[out_id]['graze'] = [32, 6]
        json.dump(man, open(mp, 'w'), indent=1)
print('done', out_id)
