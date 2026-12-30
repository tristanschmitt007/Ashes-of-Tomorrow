"""Render a green-phosphor CRT portrait (192x192) from a Tripo biped model.

usage: python art_tripo_portraits.py <animated glb> <portrait id> [--yaw 25] [--zoom 0.62] [--up 0.07] [--test]
       animals: [--bone tripo::Head_0] name of the head bone, [--height 0.9] full height in metres (default 1.78, a person),
                [--turn -90] turns a model that does not look along +X, [--fwd 0.1] moves the aim along the muzzle
-> assets/portraits/<id>.png   (dark screen, green monochrome face, scanlines)
"""
import bpy, sys, os, math
import numpy as np
from mathutils import Vector, Matrix
from PIL import Image, ImageFilter
args = sys.argv[1:]
glb, pid = args[0], args[1]
def opt(name, default):
    return float(args[args.index(name) + 1]) if name in args else default
YAW = opt('--yaw', 25.0); ZOOM = opt('--zoom', 0.47); UP = opt('--up', 0.045); TEST = '--test' in args
HEIGHT = opt('--height', 1.78); TURN = opt('--turn', 0.0); FWD = opt('--fwd', 0.0)
BONE = args[args.index('--bone') + 1] if '--bone' in args else 'Head'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.parent is None and o.name.startswith('Icosphere'): bpy.data.objects.remove(o)
arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
ad = arm.animation_data
if ad:
    for t in ad.nla_tracks: t.mute = True
    a = bpy.data.actions.get('idle') or bpy.data.actions[0]
    ad.action = a
    if hasattr(ad, 'action_slot') and len(a.slots): ad.action_slot = a.slots[0]
    sc.frame_set(int(a.frame_range[0]) + 6)
bpy.context.view_layer.update()
zs = [(m.matrix_world @ Vector(c)).z for m in meshes for c in m.bound_box]
S = HEIGHT / (max(zs) - min(zs))
hb = arm.pose.bones[BONE]
head = (arm.matrix_world @ hb.head) * S
top = (arm.matrix_world @ hb.tail) * S
arm.scale = tuple(v * S for v in arm.scale); arm.location = arm.location * S
bpy.context.view_layer.update()
target = head + Vector((math.cos(math.radians(TURN)) * FWD, -math.sin(math.radians(TURN)) * FWD, UP))      # TURN: the model looks along another axis, so camera and lamps go round it
for mat in bpy.data.materials:
    if mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED': n.inputs['Roughness'].default_value = 0.7
sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'
sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.resolution_x = sc.render.resolution_y = 384; sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
cd.type = 'ORTHO'; cd.ortho_scale = ZOOM
yaw = math.radians(YAW + TURN)
d = Vector((math.cos(yaw), -math.sin(yaw), 0.10)).normalized()
cam.location = target + d * 5
cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
def sun(rot, energy, col, angle):
    l = bpy.data.lights.new('s', 'SUN'); l.energy = energy; l.color = col; l.angle = math.radians(angle)
    o = bpy.data.objects.new('s', l); sc.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in (rot[0], rot[1], rot[2] - TURN)]
sun((55, 0, 150), 4.2, (1, 1, 1), 12)      # hard key from upper left front
sun((70, 0, 20), 0.5, (1, 1, 1), 40)       # weak fill
sun((-50, 0, -70), 1.6, (1, 1, 1), 20)     # rim from behind
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.2, 0.2, 0.2, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 0.35
tmp = '/tmp/portrait_%s.png' % pid
sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
im = Image.open(tmp).convert('RGBA').resize((192, 192), Image.LANCZOS)
a = np.asarray(im).astype(np.float32) / 255
lum = (0.3 * a[..., 0] + 0.55 * a[..., 1] + 0.15 * a[..., 2])
lum = np.clip((lum - 0.02) * 2.0, 0, 1) ** 0.8
al = a[..., 3]
yy, xx = np.mgrid[0:192, 0:192]
vig = np.clip(1.0 - ((xx - 96) ** 2 + (yy - 96) ** 2) / (150.0 ** 2), 0.35, 1.0)
bg = 0.055 + 0.03 * vig
v = lum * al + bg * (1 - al)
rng = np.random.default_rng(abs(hash(pid)) % (2 ** 32))
v = v + (rng.random((192, 192)) - 0.5) * 0.035
# ordered dither into ~14 levels like an old terminal
bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.5
v = np.round(np.clip(v, 0, 1) * 13 + np.tile(bayer, (48, 48)) * 0.6) / 13
scan = np.where(yy % 2 == 0, 1.0, 0.80)
v = np.clip(v * scan * (0.75 + 0.25 * vig), 0, 1)
lo = np.array([0.008, 0.045, 0.022]); hi = np.array([0.34, 1.0, 0.54])
rgb = lo + (hi - lo) * v[..., None] ** 1.05
rgb = rgb + np.clip(v[..., None] - 0.82, 0, 1) * np.array([1.6, 0.0, 1.2])     # hot highlights go whitish
out = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGB')
glow = out.filter(ImageFilter.GaussianBlur(2.2))
out = Image.blend(out, Image.fromarray(np.maximum(np.asarray(out), (np.asarray(glow) * 0.6).astype(np.uint8))), 0.6)
dst = ('/tmp/portrait_test_%s.png' % pid) if TEST else os.path.join(ROOT, 'assets', 'portraits', pid + '.png')
out.convert('RGBA').save(dst)
print('done', pid, dst)
