"""Render Tripo animated GLB characters into the game's sprite sheets (see docs/ART_SPEC.md).

usage: python art_tripo_chars.py <glb> <out_id> [height_m] [--frame 144] [--quad] [--yaw deg] [--test]
       python art_tripo_chars.py <glb> <out_id> --beast --shoulder 0.8 [--frame 176] [--yaw deg]
Sheet: 8 rows (facing k*45 deg) x 26 columns: idle 0-3, walk 4-11, melee 12-15, shoot 16-18, hit 19-20, death 21-25.
--beast: a four-legged animal with real clips (idle, walk, run, hit, die and attack or graze). Its sheet has more
columns, named in the manifest: "run": [26, 6] and, if the model can graze, "graze": [32, 6]. --shoulder scales the
animal by the height of its back instead of its full height (antlers and a raised head would make it too small).
--pose <kind>: a four-legged creature whose model has no clips worth using (a walk alone, or none): every frame is posed
by tools/pose_beast.py from the rest pose. The sheet is that of --beast, with "listen": [32, 6] (looking about) at its end.
--part 0/3 draws every third column into /tmp, so that three can run side by side; --join 3 puts them together.
--atlas [--scale 2.5] [--frames walk=16,..]: big creatures: more pictures for every movement, each cut to the figure and packed (see there); always resumable.
--resume: every finished column is kept in /tmp/tripo_keep_<id>_<column>.png and not drawn again when the same call is repeated.
--cut 19: a creature so large that 38 columns in high resolution do not fit into one picture: those from column 19 on go into
<id>_b (manifest "cut" and, for that sheet, "first" and "n"; scripts/world/actor.gd).
--water idle=.6,walk=.55,..: in the water. The figure is sunk so deep (metres, for each clip) and what is below the surface is not drawn.
--death: only the five dying columns anew, in a sheet that exists: the body lies on the ground and nothing of it is cut
off. They may sit elsewhere in their frames than the others; the manifest says how far ("die": [dx, dy]).
"""
import bpy, sys, math, json, os
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageFilter

args = sys.argv[1:]
glb, out_id = args[0], args[1]
height = float(args[2]) if len(args) > 2 and not args[2].startswith('--') else 1.78
def opt(name, default=None):
    if name in args:
        i = args.index(name)
        return args[i + 1] if i + 1 < len(args) and not args[i + 1].startswith('--') else True
    return default
FRAME = int(opt('--frame', 144)); QUAD = bool(opt('--quad', False)); YAW = float(opt('--yaw', 0)); TEST = bool(opt('--test', False))
POSE = opt('--pose', None); BEAST = bool(opt('--beast', False)) or bool(POSE); PB = None; SHOULDER = float(opt('--shoulder', 0))
STATIC = bool(opt('--static', False))      # model without skeleton (tracked robot, drone, static boss): all motion is synthesised
HOVER = float(opt('--hover', 0))           # metres above ground (drones)
STYLE = opt('--style', 'beast')            # beast | machine : flavour of the synthesised attack / death
FINE = '--extra' in args or '--wear' in args      # people: the camera comes close to them, so they are drawn at three times their size
SS = int(opt('--ss', 3 if FINE else 2)); DS = 2      # DS: scale of the depth sheets, which only have to know what lies in front
CUT = int(opt('--cut', 0))
WATER = {k_: float(v_) for k_, v_ in (e_.split('=') for e_ in str(opt('--water')).split(','))} if opt('--water', None) else {}
HD = 1 if (opt('--sd', False) or FRAME * SS * (CUT or 26) > 16000 + 383 * bool(CUT)) else SS      # sheet resolution: 2 = high resolution (manifest "s"), saved as WebP
PX = 67.882
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = str(opt('--out', os.path.join(ROOT, 'assets', 'chars')))
ANCH = (FRAME // 2, int(round(FRAME * float(opt('--foot', 112 / 144)))))      # --foot .62: where the ground is in the frame, for something long and low

bpy.ops.wm.read_factory_settings(use_empty=True)
if glb.endswith('.blend'): bpy.ops.wm.open_mainfile(filepath=glb)      # a prepared model: fewer triangles, added pieces, an empty skeleton for --pose
else: bpy.ops.import_scene.gltf(filepath=glb)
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
    if mat.use_nodes and not mat.name.startswith('keep_'):       # (added pieces keep what they are: a wet eye, iron, a light)
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED':
                n.inputs['Roughness'].default_value = 0.85
                if 'Specular IOR Level' in n.inputs: n.inputs['Specular IOR Level'].default_value = 0.25

# render setup
sc.render.engine = 'CYCLES'; sc.cycles.samples = 32 if SS > 2 else 16; sc.cycles.use_denoising = SS <= 2      # (the denoiser costs more time than the rays and blurs the cloth)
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
elif POSE:
    import importlib.util
    _sp = importlib.util.spec_from_file_location('pose_beast', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pose_beast.py')); _pb = importlib.util.module_from_spec(_sp); _sp.loader.exec_module(_pb)
    PB = _pb.Rig(arm, POSE); acts = {a: a for a in PB.moves}; hipn = PB.k['root']; PB.at = 'idle'
    def set_clip(name): PB.at = name; PB.apply(name, 0.0); return (0.0, 1.0)
    def bone_pos(name): return arm.pose.bones[name].head.copy()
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
    NCOL += 6 + (6 if 'graze' in acts or 'listen' in acts else 0)
    HD = 1 if (opt('--sd', False) or FRAME * SS * (max(CUT, NCOL - CUT) if CUT else NCOL) > 16383) else SS
    lo, hi = set_clip('idle'); sc.frame_set(int(lo)); bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get(); pts = []
    for m in meshes:
        ev = m.evaluated_get(dg); me = ev.to_mesh()
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co)
        M = np.array(ev.matrix_world); pts.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
    P = np.concatenate(pts); lo3, hi3 = P.min(axis=0), P.max(axis=0)
    ax = 0 if (hi3[0] - lo3[0]) >= (hi3[1] - lo3[1]) else 1
    mid = (lo3[ax] + hi3[ax]) / 2; ln = hi3[ax] - lo3[ax]
    bkh = P[np.abs(P[:, ax] - mid) < ln * 0.14][:, 2].max() - lo3[2]
    k = (SHOULDER / bkh) if SHOULDER > 0 else 1.0
    S *= k
    BC = Vector(((lo3[0] + hi3[0]) / 2 * k, (lo3[1] + hi3[1]) / 2 * k, lo3[2] * k))
    print('beast: long axis %s, length %.2f m, back %.2f m, full height %.2f m, columns %d, HD %d' % ('xy'[ax], ln * k, bkh * k, (hi3[2] - lo3[2]) * k, NCOL, HD))
def lowest():
    """how far the lowest point of the figure is above the ground, with the body where it is now"""
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); z = 1e9
    for m in meshes:
        ev = m.evaluated_get(dg); me = ev.to_mesh(); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co)
        M = np.array(ev.matrix_world); z = min(z, float((co.reshape(-1, 3) @ M[2, :3]).min() + M[2, 3])); ev.to_mesh_clear()
    return z
def pose(clip, f, yaw_k, extra=None):
    if PB:
        PB.apply(clip, f); arm.location = (-BC.x, -BC.y, -BC.z); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
        pivot.rotation_euler = (0, 0, 0)
        if PB.ground: arm.location.z -= lowest()               # it lies on what is lowest of it
        if WATER: arm.location.z -= WATER.get(clip, 0.0)
        pivot.rotation_euler = (0, 0, -math.radians(yaw_k * 45) + math.radians(YAW))
        return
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
FRAMES = {'idle': 12, 'walk': 16, 'attack': 10, 'hit': 4, 'die': 10, 'run': 12, 'listen': 12, 'sp1': 10, 'sp2': 10}      # --atlas: how many pictures each movement gets
ATLAS = bool(opt('--atlas', False)); first = {}
if ATLAS:
    FRAMES.update({k_: int(v_) for k_, v_ in (e_.split('=') for e_ in str(opt('--frames')).split(','))} if opt('--frames', None) else {})
    for c_, n_ in FRAMES.items():
        if not has(c_) or not n_: continue
        first[c_] = [len(plan), n_]; cyc = {'walk': .5, 'run': .5}.get(c_, 1.0)                   # (walk and run hold two rounds)
        plan += span(c_, [(i / n_ * cyc) if c_ in ('idle', 'walk', 'run') else ((i + 1) / n_ if c_ == 'die' else (i + .5) / n_) for i in range(n_)])
    NCOL = len(plan)
elif BEAST:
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
    elif has('listen'): plan += span('listen', (.10, .24, .38, .55, .75, .90))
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
assert ATLAS or len(plan) == NCOL, len(plan)

# ---------------------------------------------------------------- hands, head and chest (--hands) and the extra poses (--extra)
# A weapon is not painted into a figure's sheet: the game lays a picture of it over the hand (assets/hands/, made by
# tools/art_hands.py), and so can show every weapon on every figure. For that it has to know, for each frame of the
# sheet, where the hand is on the picture, which way the weapon points and whether the body hides it. --hands works that
# out from the skeleton (nothing is rendered) and writes it to assets/chars/hands.json. The same goes for the head and
# the chest, which helmets and vests are laid on.
# --extra renders the sheets of such a figure (--sheet mxyzw, default all): the main one again, with closed hands, and the
# poses the clips do not have, whose columns are numbered on from it (hands.json "anims").
# --wear renders stiff body armour on this figure: one sheet a vest (assets/wear/<vest>__<id>.webp). The vest hangs on
# the chest bone and the figure itself is only there to cover it, so an arm, a backpack or a coat tail in front of the
# vest stays in front. Each frame is cut to the vest and packed; the manifest says where each piece lies in its frame.
HANDS = bool(opt('--hands', False)); EXTRA = bool(opt('--extra', False)); WEAR = opt('--wear', None)
XCOLS = 0
if (HANDS or EXTRA or WEAR) and not (BEAST or QUAD or STATIC) and has('fire') and has('idle'):
    def basis(clip, f):
        set_clip(clip); sc.frame_set(int(f), subframe=f - int(f)); bpy.context.view_layer.update()
        return {b.name: b.matrix_basis.copy() for b in arm.pose.bones}
    def loosen():
        """Coat tails that hang on the arm. The skins were weighted by machine, from a pose with the arms held out, and
        long coats partly follow the hand that is nearest: a raised hand lifted a corner of the coat like a flag. An arm
        bone keeps only what lies near it; what it loses goes to the vertex's other bones, or to the hip."""
        B_ = arm.data.bones; k_ = 1.78 / h0; cut = {}                                          # name of the bone: (segments, near, far) in metres
        for sd in ('L_', 'R_'):
            hd = [b for b in B_ if b.name.startswith(sd) and any(t in b.name for t in ('Hand', 'Thumb', 'Index', 'Mid', 'Ring', 'Pinky'))]
            seg = [(np.array(b.head_local), np.array(b.tail_local)) for b in hd] + [(np.array(b.parent.head_local), np.array(b.head_local)) for b in hd if b.parent]
            for b in hd: cut[b.name] = (seg, 0.09, 0.14)
            if sd + 'Forearm' in B_ and sd + 'Hand' in B_: cut[sd + 'Forearm'] = ([(np.array(B_[sd + 'Forearm'].head_local), np.array(B_[sd + 'Hand'].head_local))], 0.15, 0.22)
        n_ = 0
        for m in meshes:
            vg = m.vertex_groups; idx = {g.index: cut[g.name] for g in vg if g.name in cut}
            hip = vg.get(hipn) or vg.new(name=hipn); mw = arm.matrix_world.inverted() @ m.matrix_world
            for v in m.data.vertices:
                gs = [(g.group, g.weight) for g in v.groups if g.weight > 0]
                if not any(g in idx for g, _ in gs): continue
                p_ = np.array(mw @ v.co); out = {}; dist = {}
                for g, w_ in gs:
                    if g in idx:
                        seg, near, far = idx[g]; key = id(seg)
                        if key not in dist:
                            d_ = 1e9
                            for a_, b_ in seg:
                                ab = b_ - a_; t_ = max(0.0, min(1.0, float((p_ - a_).dot(ab)) / max(1e-12, float(ab.dot(ab))))); d_ = min(d_, float(np.linalg.norm(p_ - a_ - t_ * ab)))
                            dist[key] = d_ * k_
                        w_ = w_ * max(0.0, min(1.0, (far - dist[key]) / (far - near)))
                    out[g] = w_
                if all(abs(out[g] - w_) < 1e-4 for g, w_ in gs): continue
                n_ += 1; left = sum(out.values()); was = sum(w_ for _, w_ in gs)
                if left < 0.15 * was: out[hip.index] = out.get(hip.index, 0.0) + was - left; left = was
                for g, w_ in out.items(): vg[g].add([v.index], w_ / left, 'REPLACE')
        print('loosened', n_, 'vertices from the arms', flush=True)
    if not opt('--noloosen', False): loosen()                  # (a figure whose model holds something of its own in the hand)
    # Every pose is a frame of a clip whose arms and fingers are placed by hand (khand): the clips were made with empty,
    # flat hands, and a weapon laid over those floats. The columns after the main sheet's:
    #   sheet <id>_x   draw 3, reload 3, use 3, idle2 4 and walk2 8 (a long gun in both hands, a low ready)
    #   sheet <id>_y   shoot1 3   a pistol fired with one hand, the arm stretched out
    #                  stab 3     a short thrust from the hip (knives, fists)
    #                  thrust 3   a spear pushed forward with both hands
    #                  swing2 4   a heavy blow over the head with both hands (sledgehammer, fire axe)
    #                  hip 2      a heavy gun fired from the hip          shoulder 2   a tube fired from the shoulder
    #   sheet <id>_z   idle3 4 and walk3 8 (a spear, sledgehammer or axe carried across the body), hit2 2 (hit, a gun in both hands)
    #   sheet <id>_w   with --aimwalk (the figures the player walks): walk_aim2 8 and walk_aim1 8, walking with the gun
    #                  held up, with both hands and with one; walk_tube 8, walking with a tube on the shoulder
    #   sheet <id>_s   with --stall: lean 5, sort 5, wipe 6, wave 4, give 3 (behind a counter), talk 6, cross 2, look 6 (a customer)
    # What the hand holds and which way it points is said by the pose itself, in HINT; --hands writes that into the tracks.
    YCOLS = WCOLS = ZCOLS = SCOLS = 0; HINT = {}; YANIMS = {}
    _ilo2 = set_clip('idle')[0]; _wa, _wb = analyse_walk(); _flo, _fhi = set_clip('fire')
    pbn = arm.pose.bones
    if all(n_ in pbn for n_ in ('L_Upperarm', 'L_Forearm', 'L_Hand', 'R_Upperarm', 'R_Forearm', 'R_Hand', 'L_Thigh', 'R_Thigh', 'Waist', 'Spine01', 'Head')):
        _B = arm.data.bones
        # forward, up and left of the figure: across the hips. (Not along a foot: those stand with the toes turned out, and every
        # weapon would point past its target by as much.)
        KU = Vector((0, 0, 1)); KL = _B['L_Thigh'].head_local - _B['R_Thigh'].head_local; KL.z = 0; KL.normalize(); KF = KL.cross(KU)
        AL = (_B['R_Forearm'].head_local - _B['R_Upperarm'].head_local).length + (_B['R_Hand'].head_local - _B['R_Forearm'].head_local).length
        FING = [b.name for b in pbn if b.name[:2] in ('L_', 'R_') and any(t in b.name for t in ('Thumb', 'Index', 'Mid', 'Ring', 'Pinky'))]
        def kupd(): bpy.context.view_layer.update()
        def kbody(clip, f):
            """The body of a clip's frame."""
            set_clip(clip); sc.frame_set(int(f), subframe=f - int(f)); kupd()
            base = {b.name: b.matrix_basis.copy() for b in pbn}
            ad.action = None
            for b in pbn: b.matrix_basis = base[b.name]
            kupd()
        # ---- hands. The frame of a hand: d from the wrist to the middle knuckle, a along the knuckles from the little finger
        # to the index (the way the thumb is: a handle in the fist lies along it), q out of the palm.
        HK = {}
        for sd_ in ('R', 'L'):
            w_ = _B[sd_ + '_Hand'].head_local; m_ = _B[sd_ + '_Mid1'].head_local
            d_ = (m_ - w_).normalized(); a_ = _B[sd_ + '_Index1'].head_local - _B[sd_ + '_Pinky1'].head_local; a_ = (a_ - d_ * a_.dot(d_)).normalized()
            q_ = a_.cross(d_) if sd_ == 'R' else d_.cross(a_)
            if (_B[sd_ + '_Thumb3'].head_local - w_).dot(q_) < 0: print('WARNING: the thumb of', sd_, 'is not on the side of the palm', flush=True)
            HK[sd_] = {'M0': Matrix((d_, a_, q_)).transposed(), 'L': (m_ - w_).length, 'rest': _B[sd_ + '_Hand'].matrix_local.to_3x3()}
        # Where the middle of a handle lies in the closed fist, in lengths wrist to knuckle: along d, a and q.
        CEN_GRIP = (0.86, -0.06, 0.30); CEN_FORE = (0.72, 0.0, 0.40)
        def kframe(side):
            """d, a, q of that hand as it is now."""
            M_ = pbn[side + '_Hand'].matrix.to_3x3().normalized() @ HK[side]['rest'].inverted() @ HK[side]['M0']
            return M_.col[0].copy(), M_.col[1].copy(), M_.col[2].copy()
        def kcen(side, c_=None):
            """The middle of a handle in that fist."""
            d_, a_, q_ = kframe(side); c_ = c_ or CEN_GRIP
            return pbn[side + '_Hand'].head + (d_ * c_[0] + a_ * c_[1] + q_ * c_[2]) * HK[side]['L']
        # How far each of the three joints of a finger is bent, in degrees from the line of the hand (0) towards the palm
        # (90) and back to the wrist (180); the thumb as directions (d, a, q) of its two outer joints.
        CURL = {
            #          index            the other three                 thumb
            'grip':  ((52, 138, 200), (56, 144, 205), ((0.62, 0.05, 0.78), (0.80, -0.50, 0.33))),         # round a handle
            'gun':   ((24, 74, 118),  (56, 144, 205), ((0.80, 0.12, 0.58), (0.97, -0.10, 0.20))),         # round a pistol grip, the index at the trigger
            'fore':  ((30, 88, 140),  (32, 92, 146),  ((0.55, 0.30, 0.78), (0.75, 0.05, 0.66))),          # under a fore-end
            'loose': ((22, 48, 70),   (28, 58, 84),   ((0.80, 0.30, 0.52), (0.88, 0.12, 0.46))),          # empty, at rest
        }
        def kbend(name, want, tail=None):
            b = pbn[name]; h_ = b.head.copy(); cur = (tail or b.tail) - h_
            if cur.length < 1e-6: return
            b.matrix = Matrix.Translation(h_) @ cur.rotation_difference(want).to_matrix().to_4x4() @ Matrix.Translation(-h_) @ b.matrix; kupd()
        def kfingers(side, kind, k=1.0):
            """Bends the fingers of that hand as CURL says."""
            d_, a_, q_ = kframe(side); idx, oth, th = CURL[kind]
            for f_ in ('Index', 'Mid', 'Ring', 'Pinky'):
                for j_ in (1, 2, 3):
                    n_ = '%s_%s%d' % (side, f_, j_)
                    if n_ not in pbn: continue
                    t_ = math.radians((idx if f_ == 'Index' else oth)[j_ - 1] * k)
                    nx = '%s_%s%d' % (side, f_, j_ + 1)
                    kbend(n_, d_ * math.cos(t_) + q_ * math.sin(t_), pbn[nx].head.copy() if nx in pbn else None)
            for j_, v_ in ((2, th[0]), (3, th[1])):
                n_ = '%s_Thumb%d' % (side, j_); nx = '%s_Thumb%d' % (side, j_ + 1)
                if n_ in pbn: kbend(n_, (d_ * v_[0] + a_ * v_[1] + q_ * v_[2]).normalized(), pbn[nx].head.copy() if nx in pbn else None)
        def kturn(name, deg, axis):
            b = pbn[name]; h = b.head.copy()
            b.matrix = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, axis) @ Matrix.Translation(-h) @ b.matrix; kupd()
        def ktorso(twist=0.0, lean=0.0):
            """lean: forward, about the hips; twist: the chest turned to the left (the right shoulder forward), the head stays."""
            if lean: kturn('Waist', lean, KL)
            if twist: kturn('Spine01', twist, KU); kturn('Head', -twist, KU)
        def kvec(f=0.0, l=0.0, u=0.0): return (KF * f + KL * l + KU * u) * AL                 # arm lengths forward, left, up
        def kdir(pitch=0.0, yaw=0.0):                                                          # a direction: degrees up, degrees to the left
            p_, y_ = math.radians(pitch), math.radians(yaw)
            return (KF * math.cos(y_) + KL * math.sin(y_)) * math.cos(p_) + KU * math.sin(p_)
        def ksh(side): return pbn[side + '_Upperarm'].head.copy()
        def khand(side, at, d, a, pole, curl, cen=None):
            """That hand round a handle whose middle is `at` and which lies along `a`; the back of the hand goes along d
            (as far as a allows), the elbow points along pole. Returns where the middle of the handle came to: an arm
            that is too short stops short."""
            a = a.normalized(); d = (d - a * d.dot(a)).normalized(); q = a.cross(d) if side == 'R' else d.cross(a)
            hk = HK[side]; c_ = cen or CEN_GRIP; off = (d * c_[0] + a * c_[1] + q * c_[2]) * hk['L']
            ua, fa, hd = pbn[side + '_Upperarm'], pbn[side + '_Forearm'], pbn[side + '_Hand']
            s_ = ua.head.copy(); l1 = (fa.head - s_).length; l2 = (hd.head - fa.head).length
            v = at - off - s_; dist = max(abs(l1 - l2) + 1e-4, min((l1 + l2) * 0.995, v.length)); n = v.normalized()
            a1 = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist); h_ = math.sqrt(max(0.0, l1 * l1 - a1 * a1))
            p_ = pole - n * pole.dot(n); p_ = p_.normalized() if p_.length > 1e-5 else n.orthogonal().normalized()
            r_ = (fa.head - s_).rotation_difference(n * a1 + p_ * h_)
            ua.matrix = Matrix.Translation(s_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-s_) @ ua.matrix; kupd()
            e_ = fa.head.copy(); wr = s_ + n * dist; r_ = (hd.head - e_).rotation_difference(wr - e_)
            fa.matrix = Matrix.Translation(e_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-e_) @ fa.matrix; kupd()
            Rh = Matrix((d, a, q)).transposed() @ hk['M0'].inverted() @ hk['rest']                  # the hand as it shall lie
            # half of the turn of the hand about the forearm is taken by the forearm, or the wrist is wrung out
            rel = _B[side + '_Forearm'].matrix_local.to_3x3().inverted() @ hk['rest']
            dq = (Rh @ (fa.matrix.to_3x3().normalized() @ rel).inverted()).to_quaternion(); ax_ = (hd.head - e_).normalized()
            tw_ = 2 * math.atan2(Vector((dq.x, dq.y, dq.z)).dot(ax_), dq.w); tw_ = (tw_ + math.pi) % (2 * math.pi) - math.pi
            fa.matrix = Matrix.Translation(e_) @ Matrix.Rotation(tw_ * 0.5, 4, ax_) @ Matrix.Translation(-e_) @ fa.matrix; kupd()
            hd.matrix = Matrix.Translation(hd.head.copy()) @ Rh.to_4x4(); kupd()
            kfingers(side, curl)
            return kcen(side, c_)
        def ktilt(w_, u_, deg):
            """The direction deg degrees from u_ towards w_: how a pistol grip leans."""
            t_ = math.radians(deg); return u_ * math.cos(t_) + w_ * math.sin(t_)
        # A long gun held with both hands. The right hand is round the grip, which leans RAKE degrees forward at its top; the
        # left hand lies under the fore-end, FORE metres ahead and FZ above the grip. A gun whose fore-end is higher or
        # lower than that is turned a little about its grip by the game until it lies in that hand (hands.json "sup").
        RAKE = 24; FORE = 0.31; FZ = 0.035
        def mu(): return 1.0 / S                                                                 # one metre in the model's units
        def klong(rp, w_, u_=None, fore=FORE, fz=FZ, pole_r=None, pole_l=None):
            u_ = u_ or KU; w_ = w_.normalized(); u_ = (u_ - w_ * u_.dot(w_)).normalized(); r_ = w_.cross(u_)          # r_: to the right of the gun
            got = khand('R', rp, w_ + u_ * 0.15, ktilt(w_, u_, RAKE), pole_r or (-KU - KL * 0.7 - KF * 0.3), 'gun')
            sp_ = got + (w_ * fore + u_ * fz) * mu()
            gl = khand('L', sp_, r_ * 0.75 + w_ * 0.55 - u_ * 0.25, w_ * 0.9 - r_ * 0.4, pole_l or (-KU + KL * 0.45), 'fore', CEN_FORE)
            HINT['gun2'] = HINT['gun1'] = (w_, u_, got); HINT['sup'] = gl
            return got
        # A long handle (spear, sledgehammer, axe) in both fists: the right one at `rp`, the left one sep metres ahead.
        def kpole(rp, w_, sep, d_r, d_l, pole_r, pole_l, edge=None):
            w_ = w_.normalized()
            got = khand('R', rp, d_r, w_, pole_r, 'grip')
            gl = khand('L', got + w_ * sep * mu(), d_l, w_, pole_l, 'grip')
            HINT['melee'] = HINT['melee2'] = (w_, edge or KU, got); HINT['sup'] = gl
            return got
        def kfist(side='R', kind='grip'):
            """A hand left where the clip has it, closed."""
            kfingers(side, kind)
        def p_one(clip, f, kick=0.0, tw=10.0):
            def fn():
                kbody(clip, f); ktorso(twist=tw)
                d = kdir(3 + 17 * kick)
                got = khand('R', ksh('R') + kvec(1.11 - 0.10 * kick, 0.10, 0.02 + 0.11 * kick), d, ktilt(d, KU, 14), -KU - KL * 0.5, 'gun')
                kfingers('L', 'loose')
                HINT['gun1'] = (d, KU, got)
            return fn
        def p_stab(p):                                                                           # p: 0 drawn back, 1 stretched out
            def fn():
                kbody('idle', _ilo2); ktorso(twist=-16 + 38 * p, lean=13 * p)
                d = kdir(2 + 14 * (1 - p), 4)
                # a knife is held like a hammer: the blade leaves the fist on the thumb's side, the hand is turned so that it points ahead
                a_ = ktilt(d, KU, 72); got = khand('R', ksh('R') + kvec(0.10 + 0.82 * p, -0.26 + 0.42 * p, -0.56 + 0.32 * p), d - KU * 0.5, a_, (-KF + KU * 0.3) * (1 - p) + (-KU - KL * 0.3) * p, 'grip')
                khand('L', ksh('L') + kvec(0.42 - 0.5 * p, -0.15 + 0.1 * p, -0.28 - 0.35 * p), KU * (1 - p) + KF * p, -KL * 0.6 + KU * 0.4, -KU + KL * 0.5, 'loose')
                HINT['melee'] = (a_, KU, got)
            return fn
        def p_thrust(p):
            def fn():
                kbody('idle', _ilo2); ktorso(twist=-30 + 12 * p, lean=16 * p)
                w_ = kdir(-6 + 4 * p, 10 - 8 * p)
                kpole(ksh('R') + kvec(0.36 + 0.36 * p, -0.10 + 0.16 * p, -0.66 + 0.14 * p), w_, 0.32 - 0.03 * p, -KU * 0.8 + KL * 0.6, -KL * 0.8 + KU * 0.1, -KF - KL * 0.5 + KU * 0.2, -KU + KL * 0.6)
            return fn
        def p_swing(pitch, rf, ru, lean):
            def fn():
                kbody('idle', _ilo2); ktorso(lean=lean)
                w_ = kdir(pitch); c_ = (ksh('L') + ksh('R')) / 2; p_ = math.radians(pitch); up_ = KU * math.cos(p_) - KF * math.sin(p_)
                if ru > 0: kpole(c_ + kvec(rf, -0.26, ru), w_, 0.12, KL * 0.7 + up_ * 0.5, -KL * 0.7 + up_ * 0.5, -KL + KF * 0.4 - KU * 0.3, -KU + KF * 0.5 + KL * 0.4, up_)      # hands together by the right ear, not over the head: the frame ends there
                else: kpole(c_ + kvec(rf, -0.12, ru), w_, 0.20, KL * 0.7 + up_ * 0.6, -KL * 0.7 + up_ * 0.6, -KL * 0.6 - KU, KL * 0.6 - KU, up_)
            return fn
        def p_slash(pitch, yaw, at, tw, lean):
            """One hand strikes with a club or a blade: from beside the right ear across to the left hip. The clip the models
            come with is a chop with both arms high over the head; that leaves the frame."""
            def fn():
                kbody('idle', _ilo2); ktorso(twist=tw, lean=lean)
                w_ = kdir(pitch, yaw); t_ = (tw + 28) / 56.0
                got = khand('R', ksh('R') + kvec(*at), kdir(pitch - 90, yaw), w_, -KL * (1 - t_) - KU * 0.6, 'grip')
                khand('L', ksh('L') + kvec(0.46 - 0.40 * t_, -0.10 + 0.22 * t_, -0.36 - 0.24 * t_), KU * (1 - t_) + KF * 0.6, -KL * 0.6 + KU * 0.4, -KU + KL * 0.5, 'loose')
                HINT['melee'] = (w_, kdir(pitch - 90, yaw), got)
            return fn
        def p_hip(kick):
            def fn():
                kbody('idle', _ilo2); ktorso(twist=-42, lean=-2 - 4 * kick)
                klong(ksh('R') + kvec(0.76 - 0.07 * kick, 0.04, -0.60), kdir(1 + 6 * kick, 8), pole_r=-KF * 0.5 - KL * 0.9 - KU * 0.4, pole_l=-KU + KL * 0.7)
            return fn
        def p_shoulder(clip='idle', f=None, kick=0.0, tw=-26.0):
            """A tube on the right shoulder: the right hand round its grip, the left one round the handle ahead of it."""
            def fn():
                kbody(clip, _ilo2 if f is None else f); ktorso(twist=tw, lean=-2 - 5 * kick); kturn('Head', -6, KF)
                w_ = kdir(3 + 6 * kick, 2); u_ = (KU - w_ * KU.dot(w_)).normalized()
                got = khand('R', ksh('R') + kvec(0.40, 0.02, 0.07), w_, ktilt(w_, u_, 14), -KU - KL * 0.7, 'gun')
                gl = khand('L', got + (w_ * 0.22 + u_ * 0.012) * mu(), -KL * 0.4 + w_ * 0.9, u_, -KU + KL * 0.5, 'grip')
                HINT['gun2'] = HINT['gun1'] = (w_, u_, got); HINT['sup'] = gl
            return fn
        def p_aim2(clip, f, kick=0.0, tw=-32.0):
            """The butt in the right shoulder, the cheek near the stock."""
            def fn():
                kbody(clip, f); ktorso(twist=tw, lean=5 - 5 * kick); kturn('Head', 8, KF)
                w_ = kdir(1 + 4 * kick, 2); butt = ksh('R') + kvec(0.16 - 0.06 * kick, 0.13, 0.04)
                klong(butt + (w_ * 0.29 - KU * 0.04) * mu(), w_, pole_r=-KU - KL * 0.9)
            return fn
        def p_low2(clip, f):
            """A low ready: the butt near the shoulder, the muzzle at the ground ahead, a little to the left."""
            def fn():
                kbody(clip, f); ktorso(twist=-12)
                klong(ksh('R') + kvec(0.56, 0.10, -0.50), kdir(-30, 20))
            return fn
        def p_port(clip, f):
            """A long handle carried across the body with both hands, its head up on the left."""
            def fn():
                kbody(clip, f)
                w_ = kdir(38, 62)
                kpole(ksh('R') + kvec(0.66, 0.0, -0.66), w_, 0.36, KF * 0.6 - KU * 0.3 + KL * 0.3, KF * 0.5 + KU * 0.6 - KL * 0.2, -KU - KL * 0.5 - KF * 0.4, -KU + KL * 0.8, KF)
            return fn
        def p_draw(p):
            """Out of the holster or off the back: the right hand comes up from the hip, the other hangs."""
            def fn():
                kbody('idle', _ilo2); ktorso(twist=-10 * (1 - p))
                w_ = kdir(-78 + 58 * p, 12 * p); u_ = KU * math.sin(math.radians(20 + 70 * p)) + KF * math.cos(math.radians(20 + 70 * p))
                u_ = (u_ - w_ * u_.dot(w_)).normalized()
                a_ = ktilt(w_, u_, 14); got = khand('R', ksh('R') + kvec(-0.06 + 0.70 * p, -0.40 + 0.46 * p, -0.86 + 0.36 * p), w_, a_, -KF - KL * 0.5 - KU * 0.2, 'grip')
                kfingers('L', 'loose')
                HINT['gun1'] = HINT['gun2'] = (w_, u_, got); m_ = ktilt(w_, a_, 12); HINT['melee'] = HINT['melee2'] = (m_, w_, got)
            return fn
        def p_reload(p):
            """The gun across the chest, muzzle up; the left hand goes from the magazine (0) to the belt (1)."""
            def fn():
                kbody('idle', _ilo2)
                w_ = kdir(24, 30); u_ = (KU - w_ * KU.dot(w_)).normalized()
                got = khand('R', ksh('R') + kvec(0.74, 0.08, -0.46), w_ + u_ * 0.15, ktilt(w_, u_, 20), -KU - KL * 0.7, 'gun')
                mag = got + (w_ * 0.12 - u_ * 0.10) * mu(); belt = ksh('L') + kvec(0.16, 0.02, -0.86)
                khand('L', mag.lerp(belt, p), (KF * 0.2 - KL + KU * 0.4) * (1 - p) + (-KU + KF * 0.3) * p, (KF * 0.4 + KU) * (1 - p) + (KF - KL * 0.4) * p, -KU + KL * 0.7, 'grip')
                HINT['gun1'] = HINT['gun2'] = (w_, u_, got)
            return fn
        def p_use(p):
            """Something small held up in front of the chest and brought to the mouth (1); the left hand steadies it."""
            def fn():
                kbody('idle', _ilo2)
                c_ = (ksh('L') + ksh('R')) / 2; a_ = (KU - KF * 0.35 * p).normalized()
                got = khand('R', c_ + kvec(0.50 - 0.12 * p, -0.10, -0.42 + 0.50 * p), KL * 0.9 + KF * 0.2, a_, -KU - KL * 0.6, 'grip')
                khand('L', c_ + kvec(0.46, 0.12, -0.52 + 0.22 * p), -KL * 0.7 + KF * 0.5 + KU * 0.4, KF * 0.3 + KU * 0.3 + KL * 0.4, -KU + KL * 0.6, 'loose')
                HINT['melee'] = (a_, KF, got); HINT['gun1'] = (KL, KU, got)
            return fn
        # ---- behind a stall and in front of it (sheet <id>_s). kat: a point f metres ahead of the hips, l to the left, h above the ground;
        # it does not sway with the body, so a hand on a counter stays where it is.
        CURL['flat'] = ((6, 12, 16), (7, 14, 20), ((0.72, 0.62, 0.10), (0.84, 0.50, 0.10)))           # lying on something
        CURL['open'] = ((10, 22, 32), (14, 30, 42), ((0.66, 0.66, 0.26), (0.80, 0.52, 0.22)))         # talking, waving
        _hipc = (_B['L_Thigh'].head_local + _B['R_Thigh'].head_local) / 2
        def kat(f, l, h):
            p_ = _hipc + (KF * f + KL * l) * mu(); p_.z = (arm.matrix_world.inverted() @ Vector((0, 0, 0))).z + h * mu(); return p_
        TOP = 0.96                                                                               # the palm on a counter
        def klook(down=0.0, left=0.0):
            if left: kturn('Head', left, KU)
            if down: kturn('Head', down, (KL * math.cos(math.radians(left)) - KF * math.sin(math.radians(left))).normalized())
        def kflat(side, f, l, h=TOP, out=18):
            """That hand flat on the counter, the fingers ahead and a little outwards."""
            o_ = KL if side == 'L' else -KL; t_ = math.radians(out)
            khand(side, kat(f, l, h), KF * math.cos(t_) + o_ * math.sin(t_), -o_, -KF * 0.7 + o_ * 0.6 - KU * 0.1, 'flat', (0.70, 0.0, 0.12))
        def kpick(side, f, l, h, down=35):
            """That hand over something small it is about to take or has just put down."""
            o_ = KL if side == 'L' else -KL; t_ = math.radians(down)
            return khand(side, kat(f, l, h), KF * math.cos(t_) - KU * math.sin(t_) - o_ * 0.25, -o_ * 0.8 + KU * 0.35, -KU * 0.5 - KF * 0.4 + o_ * 0.7, 'fore', (0.9, 0.0, 0.3))
        def p_lean(yaw, t_):
            """Both hands on the counter, the weight on them, looking along the row."""
            def fn():
                kbody('idle', _ilo2 + t_); ktorso(lean=15, twist=yaw * 0.25); klook(-20, yaw); kflat('R', 0.50, -0.34); kflat('L', 0.50, 0.34)
            return fn
        def p_sort(p):
            """Goods go from the right to the left, one hand after the other."""
            def fn():
                kbody('idle', _ilo2); ktorso(lean=17, twist=-10 + 20 * p); klook(20, -12 + 24 * p); b_ = math.sin(math.pi * p)
                got = kpick('R', 0.52, -0.36 + 0.32 * p, TOP + 0.05 + 0.13 * b_); kpick('L', 0.50, 0.10 + 0.28 * p, TOP + 0.05 + 0.07 * (1 - b_))
                HINT['gun1'] = (KF, KU, got)
            return fn
        def p_wipe(k_):
            """The right hand goes round and round with a rag, the left one holds on."""
            def fn():
                t_ = k_ * math.pi / 3; kbody('idle', _ilo2); ktorso(lean=19, twist=6 * math.sin(t_)); klook(17, -8 + 7 * math.sin(t_))
                kflat('L', 0.44, 0.36, TOP, 30); kflat('R', 0.50 + 0.11 * math.cos(t_), -0.14 + 0.17 * math.sin(t_), TOP + 0.02, -6)
                HINT['gun1'] = (KF, KU, kcen('R'))
            return fn
        def p_wave(up_, sway):
            def fn():
                kbody('idle', _ilo2); ktorso(twist=5); klook(-5, 0); s_ = ksh('R')
                khand('R', s_ + kvec(0.34 + 0.08 * (1 - up_), -0.34 + 0.20 * sway, -0.30 + 0.98 * up_), KU * (0.35 + 0.65 * up_) + KL * 0.30 * sway + KF * (1 - up_), KL - KU * 0.3 * sway, -KU * 0.8 - KL * 0.7, 'open', (0.8, 0.0, 0.1))
                kfingers('L', 'loose')
            return fn
        def p_give(p):
            """Hands something across the counter (1: the arm stretched out)."""
            def fn():
                kbody('idle', _ilo2); ktorso(lean=6 + 11 * p, twist=8 + 12 * p); klook(4, -4); kfingers('L', 'loose')
                a_ = (KU + KF * 0.15).normalized(); got = khand('R', kat(0.38 + 0.44 * p, -0.16 + 0.10 * p, TOP + 0.10 + 0.13 * p), KF * 0.9 + KL * 0.35, a_, -KU - KL * 0.5, 'grip')
                HINT['melee'] = (a_, KF, got); HINT['gun1'] = (KL, KU, got)
            return fn
        def p_talk(r, l, nod=0.0, yaw=0.0):
            """Talks with the hands: r, l: how far each is raised and opened (0 hanging, 1 open beside the chest)."""
            def fn():
                kbody('idle', _ilo2); ktorso(twist=6 * (r - l)); klook(nod, yaw)
                for sd_, k_, o_ in (('R', r, -KL), ('L', l, KL)):
                    if k_ <= 0: kfingers(sd_, 'loose'); continue
                    s_ = ksh(sd_); khand(sd_, s_ + KF * (0.10 + 0.52 * k_) * AL + o_ * (0.06 + 0.26 * k_) * AL - KU * (0.92 - 0.44 * k_) * AL, KF * 0.8 + o_ * 0.45 + KU * (0.55 * k_ - 0.35), o_ * (0.8 * k_) + KU * (1 - 0.8 * k_) + KF * 0.1, -KU - KF * 0.3 + o_ * 0.25, 'open', (0.8, 0.0, 0.2))
            return fn
        def p_cross(t_):
            """Arms crossed."""
            def fn():
                kbody('idle', _ilo2 + t_); ktorso(lean=-2); klook(2, 6 if t_ else 0); c_ = (ksh('L') + ksh('R')) / 2
                khand('R', c_ + kvec(0.36, 0.34, -0.50), KL * 0.9 + KU * 0.25 - KF * 0.15, KU - KL * 0.2, -KU - KL * 0.9 + KF * 0.15, 'loose', (0.6, 0.0, 0.2))
                khand('L', c_ + kvec(0.47, -0.30, -0.44), -KL * 0.9 + KU * 0.20 - KF * 0.25, KU + KL * 0.2, -KU + KL * 0.9 + KF * 0.15, 'loose', (0.6, 0.0, 0.2))
            return fn
        def p_look(yaw, r=0.0, lift=0.0):
            """A customer: bends over the goods, takes something (r 1) and looks at it (lift 1)."""
            def fn():
                kbody('idle', _ilo2); ktorso(lean=13 - 8 * lift, twist=yaw * 0.3 + 8 * r); klook(24 - 4 * lift, yaw)
                khand('L', kat(-0.06, 0.26, 0.86 - 0.02 * r), -KU * 0.9 + KF * 0.35, KF * 0.9 + KU * 0.3, -KF * 0.8 + KL * 0.5, 'loose')
                if r or lift:
                    got = khand('R', kat(0.58 - 0.24 * lift, -0.12 + 0.06 * lift, TOP + 0.08 + 0.24 * lift), KF * 0.8 + KL * 0.45 * lift - KU * 0.4 * (1 - lift), KU * (0.3 + 0.7 * lift) + KL * 0.6 * (1 - lift), -KU - KL * 0.6, 'grip')
                    HINT['melee'] = (KU, KF, got); HINT['gun1'] = (KL, KU, got)
                else: kfingers('R', 'loose')
            return fn
        def p_flinch2(clip, f):
            """Hit while a long gun is in both hands."""
            def fn():
                kbody(clip, f); kf_ = kdir(-24, 30); klong(ksh('R') + kvec(0.36, 0.14, -0.50), kf_)
            return fn
        def p_clip(clip, f):
            """A frame of a clip as it is, the right hand closed round what it may hold."""
            def fn(): kbody(clip, f); kfingers('R', 'grip'); kfingers('L', 'loose')
            return fn
        def kheld():
            """What the right hand would hold in the pose as it stands: kind -> (direction, up, middle of the grip)."""
            d_, a_, q_ = kframe('R'); g_ = kcen('R')
            def lean(deg):
                t_ = math.radians(deg); return d_ * math.cos(t_) + a_ * math.sin(t_), a_ * math.cos(t_) - d_ * math.sin(t_), g_
            m_ = (a_ * math.cos(math.radians(12)) + d_ * math.sin(math.radians(12)), d_, g_)
            out = {'gun1': lean(14), 'gun2': lean(RAKE), 'melee': m_, 'melee2': m_}
            out.update({k_: v_ for k_, v_ in HINT.items() if k_ != 'sup'})
            return out
        def kadd(name, fns):
            YANIMS[name] = [len(plan), len(fns)]
            for fn_ in fns: plan.append(('@', fn_, None))
        for i_, (c_, f_, _e) in enumerate(list(plan)): plan[i_] = ('@', p_clip(c_, f_), None)
        for i_, k_ in zip((16, 17, 18), (0.0, 1.0, 0.35)): plan[i_] = ('@', p_aim2('idle', _ilo2, k_), None)
        for i_, a_ in enumerate(((112, 0, (0.14, -0.24, 0.26), -28, -4), (62, 8, (0.50, -0.04, 0.26), -8, 4), (-20, 28, (0.80, 0.30, -0.34), 18, 15), (-38, 62, (0.52, 0.56, -0.62), 28, 13))):
            plan[12 + i_] = ('@', p_slash(*a_), None)
        kadd('draw', [p_draw(p_) for p_ in (0.25, 0.65, 1.0)])
        kadd('reload', [p_reload(p_) for p_ in (0.10, 1.0, 0.25)])
        kadd('use', [p_use(p_) for p_ in (0.35, 1.0, 0.5)])
        kadd('idle2', [p_low2('idle', _ilo2 + t_) for t_ in (0, 14, 28, 14)])
        kadd('walk2', [p_low2('walk', _wa + (_wb - _wa) * i / 8) for i in range(8)])
        XCOLS = 21
        _n0 = len(plan)
        kadd('shoot1', [p_one('idle', _ilo2, k_) for k_ in (0.0, 1.0, 0.35)])
        kadd('stab', [p_stab(p_) for p_ in (0.0, 1.0, 0.5)])
        kadd('thrust', [p_thrust(p_) for p_ in (0.0, 1.0, 0.5)])
        kadd('swing2', [p_swing(*a_) for a_ in ((115, 0.10, 0.24, -8), (52, 0.42, 0.26, 6), (-38, 0.62, -0.42, 24), (-8, 0.48, -0.30, 10))])
        kadd('hip', [p_hip(k_) for k_ in (0.0, 1.0)])
        kadd('shoulder', [p_shoulder(kick=k_) for k_ in (0.0, 1.0)])
        YCOLS = len(plan) - _n0; _n0 = len(plan)
        kadd('idle3', [p_port('idle', _ilo2 + t_) for t_ in (0, 14, 28, 14)])
        kadd('walk3', [p_port('walk', _wa + (_wb - _wa) * i / 8) for i in range(8)])
        _hlo, _hhi = set_clip('hit_to_body_01')
        kadd('hit2', [p_flinch2('hit_to_body_01', _hlo + (_hhi - _hlo) * t_) for t_ in (0.25, 0.5)])
        ZCOLS = len(plan) - _n0
        if opt('--aimwalk', False):
            _n0 = len(plan)
            kadd('walk_aim2', [p_aim2('walk', _wa + (_wb - _wa) * i / 8, 0.0, -20.0) for i in range(8)])
            kadd('walk_aim1', [p_one('walk', _wa + (_wb - _wa) * i / 8, 0.0, 0.0) for i in range(8)])
            kadd('walk_tube', [p_shoulder('walk', _wa + (_wb - _wa) * i / 8, 0.0, -10.0) for i in range(8)])
            WCOLS = len(plan) - _n0
        if opt('--stall', False):
            _n0 = len(plan)
            kadd('lean', [p_lean(y_, t_) for y_, t_ in ((-26, 0), (-13, 7), (0, 14), (13, 21), (26, 28))])
            kadd('sort', [p_sort(p_ / 4) for p_ in range(5)])
            kadd('wipe', [p_wipe(k_) for k_ in range(6)])
            kadd('wave', [p_wave(*a_) for a_ in ((0.45, 0), (1, -1), (1, 0), (1, 1))])
            kadd('give', [p_give(p_) for p_ in (0.0, 0.5, 1.0)])
            kadd('talk', [p_talk(*a_) for a_ in ((0.45, 0.0, 2, 0), (1.0, 0.0, -3, 5), (0.5, 0.5, 4, 0), (1.0, 1.0, -5, 0), (0.0, 0.5, 3, -6), (0.15, 1.0, 0, -10))])
            kadd('cross', [p_cross(t_) for t_ in (0, 14)])
            kadd('look', [p_look(*a_) for a_ in ((-22,), (0,), (22,), (0, 0.6, 0.0), (0, 1.0, 0.0), (0, 1.0, 1.0))])
            SCOLS = len(plan) - _n0
    _pose0 = pose
    def pose(clip, f, yaw_k, extra=None):
        HINT.clear()
        # a bone no clip moves (fingers) keeps what the pose before left on it: every pose starts from rest
        for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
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

DEATH = bool(opt('--death', False))
if HANDS or EXTRA or WEAR or DEATH:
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

if DEATH:
    from PIL import ImageChops
    mp = os.path.join(OUT, 'manifest.json'); ent = json.load(open(mp))[out_id]
    assert ent['frame'] == FRAME, 'the sheet has frames of %d, give --frame' % ent['frame']
    C5 = range(21, 26); mid_ = {'on': False}
    def lay(c, k):
        """The pose of a dying column, the lowest point on the ground. Returns the vertices."""
        pivot.location = (0, 0, 0); pose(plan[c][0], plan[c][1], k, plan[c][2]); bpy.context.view_layer.update()
        P = _world_verts()[0]; d = Vector((0, 0, -float(np.percentile(P[:, 2], 0.05))))
        if mid_['on']:                                                     # a long body: it comes to lie over the place where it stood
            q = (P.min(axis=0) + P.max(axis=0)) / 2 * ((c - 20) / 5); d.x = -q[0]; d.y = -q[1]
        pivot.location = d; bpy.context.view_layer.update()
        return P + np.array(d)
    def box():
        Q = [project(lay(c, k)) + np.array(ANCH) for c in C5 for k in (range(8))]
        return np.min([q.min(axis=0) for q in Q], axis=0), np.max([q.max(axis=0) for q in Q], axis=0)
    lo2, hi2 = box(); room = FRAME - 6
    if (hi2 - lo2).max() > room: mid_['on'] = True; lo2, hi2 = box()
    old = Image.open(sheet_path).convert('RGBA'); ncol = round(old.width / (FRAME * kk)); F0 = FRAME
    if (hi2 - lo2).max() > room:                                            # still too large: all frames of the sheet grow
        FRAME = int(math.ceil(((hi2 - lo2).max() + 6) / 4) * 4); A2 = (FRAME // 2, int(round(FRAME * 112 / 144)))
        new = Image.new('RGBA', (FRAME * kk * ncol, FRAME * kk * 8), (0, 0, 0, 0)); o = ((A2[0] - ANCH[0]) * kk, (A2[1] - ANCH[1]) * kk)
        for c in range(ncol):
            for k in range(8): new.paste(old.crop((c * F0 * kk, k * F0 * kk, (c + 1) * F0 * kk, (k + 1) * F0 * kk)), (c * FRAME * kk + o[0], k * FRAME * kk + o[1]))
        lo2 = lo2 - np.array(ANCH) + np.array(A2); hi2 = hi2 - np.array(ANCH) + np.array(A2); ANCH = A2; old = new
    lo2 = [float(v) for v in lo2]; hi2 = [float(v) for v in hi2]; ANCH = (int(ANCH[0]), int(ANCH[1]))
    sh2 = [int(round(3 - lo2[i])) if lo2[i] < 3 else int(round(FRAME - 3 - hi2[i])) if hi2[i] > FRAME - 3 else 0 for i in (0, 1)]
    print('death %s: frame %d -> %d, shift %s, centred %s, scale %d' % (out_id, F0, FRAME, sh2, mid_['on'], kk), flush=True)
    sc.render.resolution_x = sc.render.resolution_y = FRAME * SS; cam_d.ortho_scale = FRAME / PX
    ax_, ay_ = ANCH[0] + sh2[0], ANCH[1] + sh2[1]
    cam.location = up * float((ay_ - FRAME / 2) / PX) + right * float((FRAME / 2 - ax_) / PX) + back * 20
    tmp = '/tmp/tripo_d_%s.png' % out_id; F2 = FRAME * kk
    for c in C5:
        for k in range(8):
            lay(c, k); sc.render.filepath = tmp; bpy.ops.render.render(write_still=True); im = Image.open(tmp).convert('RGBA')
            old.paste(im if SS == kk else im.resize((F2, F2), Image.LANCZOS), (c * F2, k * F2))
        print('col', c, flush=True)
    if TEST:
        bg = Image.new('RGBA', (F2 * 6, F2 * 8), (70, 64, 58, 255)); bg.alpha_composite(old.crop((0, 0, F2, F2 * 8))); bg.alpha_composite(old.crop((21 * F2, 0, 26 * F2, 8 * F2)), (F2, 0))
        bg.convert('RGB').save('/tmp/tripo_death_%s.jpg' % out_id, quality=88); sys.exit(0)
    if sheet_path.endswith('.webp'): old.save(sheet_path + '.new', 'WEBP', quality=92, method=4, alpha_quality=100)
    else: old.save(sheet_path + '.new', 'PNG')
    os.replace(sheet_path + '.new', sheet_path)
    import fcntl
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)); man[out_id]['frame'] = FRAME; man[out_id]['anchor'] = list(ANCH)
        man[out_id].pop('die', None)
        if any(sh2): man[out_id]['die'] = sh2
        json.dump(man, open(mp + '.new', 'w'), indent=1); os.replace(mp + '.new', mp)
    print('done death', out_id); sys.exit(0)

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
    # which way the figure looks in its rest pose: across the hips, for the toes are turned out
    lt, rt = bn('L_Thigh'), bn('R_Thigh'); foot = bn('L_Foot'); toe = bn('L_ToeBase')
    if lt and rt:
        FR = B[lt].head_local - B[rt].head_local; FR.z = 0; FR = FR.normalized().cross(Vector((0, 0, 1)))
    else:
        FR = (B[toe].head_local - B[foot].head_local) if foot and toe else Vector((1, 0, 0)); FR.z = 0
    FR.normalize()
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
    TR = {k_: [] for k_ in ('gun1', 'gun2', 'melee', 'melee2', 'fist', 'left', 'head', 'chest')}
    # DEPTH: beside every sheet lies <sheet>_d.png, how near the figure is to the camera at each pixel, so that the game can
    # put a weapon between the fingers and the palm (shaders/held.gdshader). Stored is the distance towards the camera
    # less SLOPE times the height on the picture: for a standing figure that is how far it reaches forward of its axis.
    # 0: nothing there; 1..254: -DEPTH_R .. +DEPTH_R metres.
    SLOPE = 0.57735; DEPTH_R = 0.75; DEPTH = bool(XCOLS)
    DSH = {}
    def depth_frame(ci, k_, V, bvh, rzi):
        F2 = FRAME * DS; q = V @ np.array(rzi.inverted()).T; qx = q @ np.array(right) * PX * DS + ANCH[0] * DS; qy = -(q @ np.array(up)) * PX * DS + ANCH[1] * DS
        x0, x1 = max(0, int(qx.min()) - 1), min(F2 - 1, int(qx.max()) + 1); y0, y1 = max(0, int(qy.min()) - 1), min(F2 - 1, int(qy.max()) + 1)
        rr_, uu_, bb_ = rzi @ right, rzi @ up, rzi @ back; d_ = -bb_; out = np.zeros((F2, F2), np.uint8); rc = bvh.ray_cast
        for y_ in range(y0, y1 + 1):
            v_ = -(y_ + 0.5 - ANCH[1] * DS) / (PX * DS); base = uu_ * v_ + bb_ * 30.0
            for x_ in range(x0, x1 + 1):
                t_ = rc(base + rr_ * ((x_ + 0.5 - ANCH[0] * DS) / (PX * DS)), d_, 60.0)[3]
                if t_ is not None: out[y_, x_] = max(1, min(254, int(round((30.0 - t_ - SLOPE * v_ + DEPTH_R) / (2 * DEPTH_R) * 253)) + 1))
        DSH[(ci, k_)] = out
    def depth_save():
        F2 = FRAME * DS; a_ = 0
        for suf, n_ in (('', NCOL), ('_x', XCOLS), ('_y', YCOLS), ('_z', ZCOLS), ('_w', WCOLS), ('_s', SCOLS)):
            if n_ and a_ >= KEEP_T:
                sh_ = np.zeros((F2 * 8, F2 * n_), np.uint8)
                for c_ in range(n_):
                    for k_ in range(8): sh_[k_ * F2:(k_ + 1) * F2, c_ * F2:(c_ + 1) * F2] = DSH[(a_ + c_, k_)]
                Image.fromarray(sh_, 'L').save(os.path.join(OUT, out_id + suf + '_d.png'), optimize=True)
            a_ += n_
    cols = len(plan)
    rows = {k_: [[None] * cols for _ in range(8)] for k_ in TR}
    # --stall on a figure that has its other sheets already: only the new columns are measured, the rest is taken from hands.json
    KEEP_T = 0; hp0_ = os.path.join(OUT, 'hands.json'); old_t = json.load(open(hp0_)).get(out_id) if SCOLS and os.path.exists(hp0_) else None
    if old_t and int(old_t['cols']) >= cols - SCOLS and not opt('--all-tracks', False):
        KEEP_T = cols - SCOLS; oc_ = int(old_t['cols'])
        for name in rows:
            w_ = len(old_t[name]) // (8 * oc_)
            for k_ in range(8):
                for ci in range(KEEP_T): rows[name][k_][ci] = old_t[name][(k_ * oc_ + ci) * w_:(k_ * oc_ + ci + 1) * w_]
    for ci, (clip, f, extra) in enumerate(plan):
        if ci < KEEP_T: continue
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
        if XCOLS:                                                                              # the poses know what they hold and where
            R3 = MW.to_3x3()
            for k2, (hf, hu, hg) in kheld().items():
                items[k2] = (MW @ hg, (R3 @ hf).normalized(), (R3 @ hu).normalized(), {'gun1': (0.06, 0.13, 0.2), 'gun2': (-0.2, 0.15, 0.35, 0.55)}.get(k2, (0.2, 0.4, 0.6)))
            # a lamp in the left hand points where a gun in both hands would, else ahead and a little down
            lf = (R3 @ HINT['gun2'][0]).normalized() if 'sup' in HINT and 'gun2' in HINT else carry
            items['left'] = (MW @ kcen('L'), lf, Vector((0, 0, 1)), (0.05, 0.12))
        else:
            items['melee2'] = items['melee']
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
                    # [x, y, picture, in front of the body, how near to the camera (mm, see DEPTH), turn]: the pictures point in
                    # steps of 15 and 30 degrees; "turn" is what is missing on the screen, in degrees clockwise
                    t_ = tile(fk, uk); th_ = math.radians(t_ % 24 * 15); ph_ = math.radians(t_ // 24 * 30 - 90)
                    ft = Vector((math.cos(ph_) * math.cos(th_), math.cos(ph_) * math.sin(th_), math.sin(ph_)))
                    a_ = Vector((fk.dot(right), -fk.dot(up))); b_ = Vector((ft.dot(right), -ft.dot(up))); turn = 0
                    if a_.length > 0.3 and b_.length > 0.3: turn = max(-24, min(24, int(round(math.degrees(math.atan2(b_.x * a_.y - b_.y * a_.x, a_.dot(b_)))))))
                    rows[name][k_][ci] = [int(round(sx * 10)), int(round(sy * 10)), t_, front, int(round((pk.dot(back) - SLOPE * pk.dot(up)) * 1000)), turn]
            if DEPTH: depth_frame(ci, k_, V, bvh, rzi)
        print('track', ci, flush=True)
    if DEPTH: depth_save()
    # sizes the equipment is fitted to
    sc.frame_set(0); ad.action = None
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    V, _ = _world_verts()
    top = float(V[:, 2].max()); MW = arm.matrix_world
    head_z = (MW @ arm.pose.bones[HEAD].head).z
    lu, ru = bn('L_Upperarm'), bn('R_Upperarm')
    sw = ((MW @ arm.pose.bones[lu].head) - (MW @ arm.pose.bones[ru].head)).length if lu and ru else 0.36
    entry = {'cols': cols, 'st': 6, 'frame': FRAME, 'head_h': round(top - head_z, 3), 'shoulders': round(sw, 3), 'height': round(S * h0, 3)}
    if XCOLS:
        entry['anims'] = dict(YANIMS); entry['x'] = [NCOL, XCOLS]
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
    lt, rt = bn('L_Thigh'), bn('R_Thigh')                 # forward: across the hips (the toes are turned out)
    FR = (B[lt].head_local - B[rt].head_local) if lt and rt else Vector((0, 1, 0))
    FR.z = 0; UPV = Vector((0, 0, 1)); FR = FR.normalized().cross(UPV); LEFT = UPV.cross(FR)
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
        # the models have 300 000 triangles and more; on a chest of 60 pixels a tenth of them shows the same and renders three times as fast
        tri_ = sum(len(o.data.polygons) for o in vm)
        if tri_ > 30000:
            dg_ = bpy.context.evaluated_depsgraph_get
            for o in vm:
                md_ = o.modifiers.new('less', 'DECIMATE'); md_.ratio = 30000.0 / tri_
                me_ = bpy.data.meshes.new_from_object(o.evaluated_get(dg_())); o.modifiers.clear(); o.data = me_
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
    cols_w = [0, 6, 13, 17, 24, NCOL + 2, NCOL + 7][:5 + (2 if XCOLS else 0)] if TEST else list(range(len(plan)))
    if TEST and opt('--cols', None): cols_w = [int(c_) for c_ in str(opt('--cols')).split(',')]
    # --add: the frames a vest's sheet already holds are taken from it, only the columns after them are rendered
    WOUT = os.path.join(ROOT, 'assets', 'wear'); keepc = 0; oldw = {}
    if opt('--add', False) and not TEST:
        Image.MAX_IMAGE_PIXELS = None
        man0 = json.load(open(os.path.join(WOUT, 'manifest.json'))) if os.path.exists(os.path.join(WOUT, 'manifest.json')) else {}
        for vid in want:
            e0 = man0.get('%s__%s' % (vid, out_id)); p0 = os.path.join(WOUT, '%s__%s.webp' % (vid, out_id))
            if e0 and os.path.exists(p0): oldw[vid] = (e0, Image.open(p0).convert('RGBA'))
        if len(oldw) == len(want):
            keepc = min([int(opt('--keep', 99)), len(plan)] + [int(e0['cols']) for e0, _ in oldw.values()])
            a_, b_ = [int(c_) for c_ in str(opt('--fresh', '0-0')).split('-')] if opt('--fresh', None) else (0, -1)      # --fresh 12-18: these are done anew as well
            fresh = set(range(a_, b_ + 1)); cols_w = [c_ for c_ in range(len(plan)) if c_ >= keepc or c_ in fresh]
        print('kept %d columns of %d vest sheet(s) of %s' % (len(plan) - len(cols_w), len(oldw), out_id), flush=True)
    F2 = FRAME * SS
    tmpw = '/tmp/tripo_wear_%s_%d.png' % (out_id, os.getpid())
    frames = {vid: {} for vid in want}
    import time as _time
    from bpy_extras.object_utils import world_to_camera_view
    t0 = _time.time(); tp_ = [0.0, 0.0, 0.0]; sc.render.use_border = True; sc.render.use_crop_to_border = False
    for ci, c in enumerate(cols_w):
        clip, f, extra = plan[c]
        for k_ in range(8):
            t_ = _time.time(); pose(clip, f, k_, extra); bpy.context.view_layer.update(); tp_[0] += _time.time() - t_      # (where the vests are now, not in the pose before)
            for vid in want:
                show(vid)
                # only the part of the frame where the vest is
                q_ = [world_to_camera_view(sc, sc.camera, o.matrix_world @ Vector(co_)) for o in roots[vid][1] for co_ in o.bound_box]
                sc.render.border_min_x = max(0.0, min(v_.x for v_ in q_) - 0.01); sc.render.border_max_x = min(1.0, max(v_.x for v_ in q_) + 0.01)
                sc.render.border_min_y = max(0.0, min(v_.y for v_ in q_) - 0.01); sc.render.border_max_y = min(1.0, max(v_.y for v_ in q_) + 0.01)
                t_ = _time.time(); sc.render.filepath = tmpw; bpy.ops.render.render(write_still=True); tp_[1] += _time.time() - t_; t_ = _time.time()
                fr = np.asarray(Image.open(tmpw).convert('RGBA')).astype(np.float32)
                fr[:, :, :3] *= VESTS[vid][4]
                im = Image.fromarray(fr.clip(0, 255).astype(np.uint8), 'RGBA')
                if not TEST:                                                              # only the piece with something on it: whole frames of 100 columns do not fit into memory
                    a_ = fr[:, :, 3] > 6
                    if a_.any():
                        ys_, xs_ = np.where(a_); x0, y0 = int(xs_.min()), int(ys_.min()); im = (im.crop((x0, y0, int(xs_.max()) + 1, int(ys_.max()) + 1)), x0, y0)
                    else: im = None
                frames[vid][(k_, c)] = im; tp_[2] += _time.time() - t_
        print('wear col', c, '%.0f s' % (_time.time() - t0), 'pose %.1f render %.1f picture %.1f' % tuple(tp_), flush=True)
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
    ncol = len(plan); PAD = 4; MAXW = 4096
    entries = {}
    for vid in want:
        cuts = []
        for k_ in range(8):
            for c in range(ncol):
                if (k_, c) not in frames[vid]:                                             # as it lies in the sheet that exists
                    e0, sh0 = oldw[vid]; r0 = e0['rects'][(k_ * int(e0['cols']) + c) * 6:(k_ * int(e0['cols']) + c) * 6 + 6]
                    if r0[:4] == [0, 0, 4, 4]: cuts.append(None)
                    else: cuts.append((sh0.crop((r0[0], r0[1], r0[0] + r0[2], r0[1] + r0[3])), int(r0[4]), int(r0[5])))
                    continue
                cuts.append(frames[vid][(k_, c)])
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
    # --sheet all (default) or some of m (the main sheet, its hands closed), x, y, z, w, s: see the list of poses above; --cols 12,13: only these columns of it
    want = str(opt('--sheet', 'all')); want = {'all': 'mxyzws', 'none': ''}.get(want, want)      # none: only the tracks and depth sheets
    first = {'m': (0, NCOL), 'x': (NCOL, XCOLS), 'y': (NCOL + XCOLS, YCOLS), 'z': (NCOL + XCOLS + YCOLS, ZCOLS), 'w': (NCOL + XCOLS + YCOLS + ZCOLS, WCOLS), 's': (NCOL + XCOLS + YCOLS + ZCOLS + WCOLS, SCOLS)}
    tmp = '/tmp/tripo_%s_%s.png' % (out_id, want); F2 = FRAME * SS
    for SHEET in want:
        XFIRST, XN = first[SHEET]
        if not XN: continue
        name = out_id + ('' if SHEET == 'm' else '_' + SHEET)
        xs = Image.new('RGBA', (F2 * XN, F2 * 8), (0, 0, 0, 0))
        old_ = os.path.join(OUT, name + '.webp')
        if opt('--cols', None) and not TEST: xs.paste(Image.open(old_).convert('RGBA'), (0, 0))      # only these columns anew, the rest stays
        xcols = [int(c_) for c_ in str(opt('--cols')).split(',')] if opt('--cols', None) else list(range(XN))
        for ci in xcols:
            clip, f, extra = plan[XFIRST + ci]
            for k_ in range(8):
                pose(clip, f, k_, extra)
                sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
                xs.paste(Image.open(tmp).convert('RGBA'), (ci * F2, k_ * F2))
            print('sheet', SHEET, 'col', ci, flush=True)
        if TEST:
            bg = Image.new('RGBA', xs.size, (70, 64, 58, 255)); bg.alpha_composite(xs); bg.convert('RGB').save('/tmp/tripo_test_%s.jpg' % name, quality=85); continue
        xs.save(os.path.join(OUT, name + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
        import fcntl
        mp = os.path.join(OUT, 'manifest.json')
        with open(mp + '.lock', 'w') as lk:
            fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp))
            e_ = {'frame': FRAME, 'anchor': list(ANCH), 'layer': 'body', 'bare_head': False, 'flash': False, 'tripo': True, 's': SS}
            if SHEET != 'm': e_['first'] = XFIRST; e_['n'] = XN
            man[name] = e_
            json.dump(man, open(mp, 'w'), indent=1)
    print('done sheets', out_id, want)
    sys.exit(0)

tmp = '/tmp/tripo_%s.png' % out_id
if POSE:
    # where hands, feet and a body that lies there meet the ground: a dark soft edge, drawn by a second picture of the ground alone
    bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0)); GROUND = bpy.context.object; GROUND.hide_render = True
    gm = bpy.data.materials.new('contact'); gm.use_nodes = True; gn = gm.node_tree.nodes; gn.clear()
    ao = gn.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value = .17; ao.samples = 12; em = gn.new('ShaderNodeEmission'); go = gn.new('ShaderNodeOutputMaterial')
    gm.node_tree.links.new(ao.outputs['AO'], em.inputs['Color']); gm.node_tree.links.new(em.outputs['Emission'], go.inputs['Surface']); GROUND.data.materials.append(gm)
    if WATER:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, .002)); SURF = bpy.context.object; sm = bpy.data.materials.new('surface'); sm.use_nodes = True; sn_ = sm.node_tree.nodes; sn_.clear()
        sm.node_tree.links.new(sn_.new('ShaderNodeHoldout').outputs[0], sn_.new('ShaderNodeOutputMaterial').inputs['Surface']); SURF.data.materials.append(sm)
        for v_ in ('diffuse', 'glossy', 'transmission', 'shadow'): setattr(SURF, 'visible_' + v_, False)
    def contact(size=None):
        for m in meshes: m.visible_camera = False
        if WATER: SURF.hide_render = True
        GROUND.hide_render = False; keep = sc.cycles.samples, sc.cycles.use_denoising, sc.render.resolution_percentage; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.render.resolution_percentage = keep[2] // 2      # (it is blurred anyway)
        sc.render.filepath = tmp + '.g.png'; bpy.ops.render.render(write_still=True); v = np.asarray(Image.open(tmp + '.g.png').convert('RGB').resize(size or (int(sc.render.resolution_x * keep[2] / 100), int(sc.render.resolution_y * keep[2] / 100)), Image.BICUBIC))[..., 0] / 255.0
        for m in meshes: m.visible_camera = True
        if WATER: SURF.hide_render = False
        GROUND.hide_render = True; sc.cycles.samples, sc.cycles.use_denoising, sc.render.resolution_percentage = keep
        lin = np.where(v <= .04045, v / 12.92, ((v + .055) / 1.055) ** 2.4); d = np.clip((1 - lin - .05) / .75, 0, 1) ** .85 * .8
        return np.asarray(Image.fromarray((d * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.6 * HD)), float) / 255.0
def render(w_=0, h_=0):
    sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
    im = Image.open(tmp).convert('RGBA')
    if POSE:
        a = np.asarray(im).astype(np.float32) / 255; d = contact(im.size); o = a[..., 3] + d * (1 - a[..., 3]); q = np.zeros_like(a); q[..., 3] = o
        q[..., :3] = a[..., :3] * (a[..., 3] / np.maximum(o, 1e-5))[..., None]; im = Image.fromarray((np.clip(q, 0, 1) * 255 + .5).astype(np.uint8))
    return im if HD == SS or ATLAS else im.resize((FRAME, FRAME), Image.LANCZOS)

if opt('--fit', False):
    # how much of the frame every pose needs, seen from all eight sides; nothing is drawn
    worst = np.array([1e9] * 4); where = [None] * 4; by = {}
    for c, (clip, f, extra) in enumerate(plan):
        pose(clip, f, 0, extra); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); pts = []
        for m in meshes:
            ev = m.evaluated_get(dg); me = ev.to_mesh(); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co)
            M = np.array(ev.matrix_world); pts.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
        V_ = np.concatenate(pts)
        for k in range(8):
            a = -math.radians(45 * k); W_ = V_ @ np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]).T
            x = ANCH[0] + W_ @ np.array(right) * PX; y = ANCH[1] - W_ @ np.array(up) * PX
            for i, v in enumerate((x.min(), FRAME - x.max(), y.min(), FRAME - y.max())):
                by.setdefault(clip, [1e9] * 4)[i] = min(by.setdefault(clip, [1e9] * 4)[i], v)
                if v < worst[i]: worst[i] = v; where[i] = '%s %.2f dir %d' % (clip, f, k)
    print('fit by clip (left right top bottom):', {c: [int(v) for v in b] for c, b in by.items()})
    print('fit: room left %.0f (%s), right %.0f (%s), top %.0f (%s), bottom %.0f (%s)' % tuple(v for p_ in zip(worst, where) for v in p_)); sys.exit(0)
dirs = range(int(opt('--dirs', 8)))      # --dirs 2 with --test: a quick look
cols = range(NCOL)
if TEST:
    cols = [0, 6, 13, 17, 24] + ([27, NCOL - 3] if BEAST else [])
if ATLAS:
    # --atlas: every picture is cut to the figure, and the pictures are packed into pages (<id>.webp, <id>_p1.webp ...). <id>_a.json says where each
    # one lies and where it belongs in the frame: seven numbers for every column of every direction: page, x, y, width, height, offset x, offset y.
    import json, fcntl
    KD = '/tmp/tripo_atlas_%s' % out_id; os.makedirs(KD, exist_ok=True); SC = float(opt('--scale', SS)); F2 = int(round(FRAME * SC)); HD = SC
    sc.render.resolution_x = sc.render.resolution_y = F2; sc.render.use_border = True; sc.render.use_crop_to_border = True; ex = np.array(right) * PX * SC; ey = np.array(up) * PX * SC
    if opt('--samples', None): sc.cycles.samples = int(opt('--samples'))
    sc.cycles.use_denoising = True
    job = [(c, k) for c in range(NCOL) for k in range(8)]; PART = opt('--part', None)
    if opt('--only', None): want_ = {int(v) for v in str(opt('--only')).split(',')}; job = [j for j in job if j[0] in want_]
    if PART: job = job[int(PART.split('/')[0])::int(PART.split('/')[1])]; tmp = '/tmp/tripo_%s_%s.png' % (out_id, PART.split('/')[0])
    if not opt('--join', None):
        import time; t0_ = time.time(); n_ = 0
        for c, k in job:
            fn = '%s/%03d_%d.png' % (KD, c, k)
            if os.path.exists(fn): continue
            pose(plan[c][0], plan[c][1], k, plan[c][2]); bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); pts = []
            for m in meshes:
                ev = m.evaluated_get(dg); me = ev.to_mesh(); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); M = np.array(ev.matrix_world); pts.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); ev.to_mesh_clear()
            V_ = np.concatenate(pts); V_ = V_[V_[:, 2] > -.02] if WATER else V_; V_ = V_ if len(V_) else np.zeros((1, 3)); x = ANCH[0] * SC + V_ @ ex; y = ANCH[1] * SC - V_ @ ey; g_ = V_[:, 2] < .35; pad = .22 * PX * SC
            lo_x = min(x.min() - 3, (x[g_].min() - pad) if g_.any() else 1e9); hi_x = max(x.max() + 3, (x[g_].max() + pad) if g_.any() else -1e9); lo_y = min(y.min() - 3, (y[g_].min() - pad * .6) if g_.any() else 1e9); hi_y = max(y.max() + 3, (y[g_].max() + pad * .6) if g_.any() else -1e9)
            x0, y0, x1, y1 = [int(min(F2, max(0, v))) // 2 * 2 for v in (lo_x, lo_y, hi_x + 2, hi_y + 2)]; r = sc.render
            r.border_min_x = x0 / F2; r.border_max_x = x1 / F2; r.border_min_y = 1 - y1 / F2; r.border_max_y = 1 - y0 / F2; im = render(x1 - x0, y1 - y0)
            a_ = np.asarray(im)[..., 3] > 3; ys, xs = np.nonzero(a_.any(axis=1))[0], np.nonzero(a_.any(axis=0))[0]
            if len(ys) == 0: im = Image.new('RGBA', (2, 2)); bx = (0, 0, 2, 2)
            else: bx = (int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1)
            im = im.crop(bx); q_ = Image.new('RGBA', im.size); q_.paste(im)
            from PIL.PngImagePlugin import PngInfo
            inf = PngInfo(); inf.add_text('at', '%d,%d' % (x0 + bx[0], y0 + bx[1])); q_.save(fn + '.tmp', 'PNG', compress_level=1, pnginfo=inf); os.replace(fn + '.tmp', fn); n_ += 1
            if n_ % 8 == 0: print('%d of %d, %.1f s each' % (n_, len(job), (time.time() - t0_) / n_), flush=True)
        print('part', PART, n_, '%.0f s' % (time.time() - t0_)); sys.exit(0)
    PG = int(opt('--page', 8192)); rec = {}; items = []
    for c, k in job:
        im = Image.open('%s/%03d_%d.png' % (KD, c, k)); ox, oy = [int(v) for v in im.text['at'].split(',')]; items.append((im.size[1], im.size[0], c, k, ox, oy))
    items.sort(reverse=True); pages = []                                 # shelves: the tallest first
    for h_, w_, c, k, ox, oy in items:
        for pi, pg in enumerate(pages):
            sh = next((s_ for s_ in pg if s_[2] + w_ + 4 <= PG and h_ <= s_[1] and h_ > s_[1] * .72), None)
            if sh is None and (pg[-1][0] + pg[-1][1] + 4 + h_ + 4 <= PG): sh = [pg[-1][0] + pg[-1][1] + 4, h_, 4]; pg.append(sh)
            if sh: break
        else: pages.append([[4, h_, 4]]); pi = len(pages) - 1; sh = pages[pi][0]
        rec[(k, c)] = [pi, sh[2], sh[0], w_, h_, ox, oy]; sh[2] += w_ + 4
    for ext in ('.png', '.png.import', '.webp', '_b.webp', '_b.webp.import', '_b.png', '_b.png.import'):
        try: os.remove(os.path.join(OUT, out_id + ext))
        except OSError: pass
    Image.MAX_IMAGE_PIXELS = None; area = 0
    for pi, pg in enumerate(pages):
        H_ = (pg[-1][0] + pg[-1][1] + 4 + 3) // 4 * 4; W_ = (max(s_[2] for s_ in pg) + 3) // 4 * 4; S_ = Image.new('RGBA', (W_, H_)); area += W_ * H_
        for (k, c), e_ in rec.items():
            if e_[0] == pi: S_.paste(Image.open('%s/%03d_%d.png' % (KD, c, k)), (e_[1], e_[2]))
        S_.save(os.path.join(OUT, out_id + ('_p%d' % pi if pi else '') + '.webp'), 'WEBP', quality=int(opt('--quality', 92)), method=4, alpha_quality=100)
    with open(os.path.join(OUT, out_id + '_a.json'), 'w') as fh: fh.write('{"cols":%d,"r":[\n' % NCOL + ',\n'.join(','.join(str(v) for c in range(NCOL) for v in rec[(k, c)]) for k in range(8)) + '\n]}\n')
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)); man.pop(out_id + '_b', None)
        sec = {'idle': (float(opt('--t-idle', 2.4)), True), 'walk': (.73, True), 'attack': (float(opt('--t-attack', .75)), False), 'hit': (.42, False), 'die': (float(opt('--t-die', 1.1)), False), 'run': (.5, True), 'listen': (2.4, True), 'sp1': (float(opt('--t-sp', .95)), False), 'sp2': (float(opt('--t-sp', .95)), False)}; fps = lambda c_: round(first[c_][1] / sec[c_][0], 1)
        e_ = {'frame': FRAME, 'anchor': list(ANCH), 'layer': 'body', 'bare_head': False, 'flash': False, 'tripo': True, 's': int(SC) if SC == int(SC) else SC, 'atlas': len(pages)}; an = {}
        for c_, n_ in (('idle', 'idle'), ('walk', 'walk'), ('attack', 'melee'), ('hit', 'hit'), ('die', 'death'), ('sp1', 'sp1'), ('sp2', 'sp2')):
            if c_ in first: an[n_] = first[c_] + [fps(c_), sec[c_][1]]
        if 'attack' in first: an['shoot'] = an['melee']; e_['hit_t'] = round(.56 * sec['attack'][0], 2)
        e_['anims'] = an
        if 'run' in first: e_['run'] = first['run'] + [fps('run')]
        if POSE: e_['stride'] = [round(v * S, 2) for v in _pb.stride(POSE)]
        if 'listen' in first: e_['listen'] = first['listen'] + [fps('listen')]
        man[out_id] = e_; json.dump(man, open(mp, 'w'), indent=1)
    print('done', out_id, NCOL, 'columns', len(pages), 'pages', '%.0f MPix' % (area / 1e6)); sys.exit(0)
F2 = FRAME * HD; PART = opt('--part', None); JOIN = int(opt('--join', 0)); RESUME = '--resume' in sys.argv
CS = [int(v) for v in str(opt('--cols', '')).split('-') if v]; CS = list(range(CS[0], CS[1] + 1)) if CS else []      # --cols 4-11: only these again; the join takes the rest from the parts of the last whole run
if PART: cols = (CS or list(range(NCOL)))[int(PART.split('/')[0])::int(PART.split('/')[1])]; tmp = '/tmp/tripo_%s_%s.png' % (out_id, PART.split('/')[0])
if JOIN: cols = []
sheet = Image.new('RGBA', (F2 * max(1, len(list(cols))), F2 * 8), (0, 0, 0, 0))
for ci, c in enumerate(cols):
    clip, f, extra = plan[c]
    keep_ = '/tmp/tripo_keep_%s_%02d.png' % (out_id, c)      # --resume: a column that is already drawn is not drawn again (big figures take hours)
    if RESUME and os.path.exists(keep_): sheet.paste(Image.open(keep_), (ci * F2, 0)); continue
    for k in dirs:
        pose(clip, f, k, extra)
        sheet.paste(render(), (ci * F2, k * F2))
    if RESUME: sheet.crop((ci * F2, 0, (ci + 1) * F2, F2 * 8)).save(keep_ + '.tmp', 'PNG', compress_level=1); os.replace(keep_ + '.tmp', keep_)
    print('col', c, flush=True)
if PART: sheet.save('/tmp/tripo_%s_%s_%s.png' % ('cols' if CS else 'part', out_id, PART.split('/')[0])); print('part', PART); sys.exit(0)
if JOIN:
    sheet = Image.new('RGBA', (F2 * NCOL, F2 * 8), (0, 0, 0, 0))
    for i in range(JOIN):
        im = Image.open('/tmp/tripo_part_%s_%d.png' % (out_id, i))
        for n, c in enumerate(list(range(NCOL))[i::JOIN]): sheet.paste(im.crop((n * F2, 0, (n + 1) * F2, F2 * 8)), (c * F2, 0))
    for i in range(JOIN if CS else 0):
        im = Image.open('/tmp/tripo_cols_%s_%d.png' % (out_id, i))
        for n, c in enumerate(CS[i::JOIN]): sheet.paste(im.crop((n * F2, 0, (n + 1) * F2, F2 * 8)), (c * F2, 0))
        im.close()
if TEST:
    bg = Image.new('RGBA', sheet.size, (70, 64, 58, 255)); bg.alpha_composite(sheet); bg.save('/tmp/tripo_test_%s.png' % out_id)
else:
    import fcntl
    for ext in ('.png', '.png.import', '.webp'):
        try: os.remove(os.path.join(OUT, out_id + ext))
        except OSError: pass
    if CUT:
        sheet.crop((0, 0, CUT * F2, F2 * 8)).save(os.path.join(OUT, out_id + '.webp'), 'WEBP', quality=90, method=4, alpha_quality=100)
        sheet.crop((CUT * F2, 0, NCOL * F2, F2 * 8)).save(os.path.join(OUT, out_id + '_b.webp'), 'WEBP', quality=90, method=4, alpha_quality=100)
    elif HD > 1 or PB: sheet.save(os.path.join(OUT, out_id + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    else: sheet.save(os.path.join(OUT, out_id + '.png'))
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp))
        man[out_id] = {'frame': FRAME, 'anchor': list(ANCH), 'layer': 'body', 'bare_head': False, 'flash': False, 'tripo': True}
        if HD > 1: man[out_id]['s'] = HD
        if CUT: man[out_id + '_b'] = dict(man[out_id], first=CUT, n=NCOL - CUT); man[out_id]['cut'] = CUT
        if BEAST:
            man[out_id]['run'] = [26, 6]
            if POSE: man[out_id]['stride'] = [round(v * S, 2) for v in _pb.stride(POSE)]       # metres in one round of the legs, walking and running
            if has('graze'): man[out_id]['graze'] = [32, 6]
            elif has('listen'): man[out_id]['listen'] = [32, 6]
        json.dump(man, open(mp, 'w'), indent=1)
print('done', out_id)
