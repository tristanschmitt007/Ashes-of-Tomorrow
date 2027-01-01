"""Render a green-phosphor CRT portrait (192x192) from a Tripo biped model.

usage: python art_tripo_portraits.py <animated glb> <portrait id> [--yaw 25] [--zoom 0.62] [--up 0.07] [--test]
       old people: [--age f_old|m_old] draws the years into the face of that very view (AGE below: strokes in the 384 px picture)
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
AGE = {   # "lines": [points, width, strength]; "white": [polygon, how light]: hair and beard; positions belong to one yaw and zoom
    "f_old": {"lines": [[[(152, 196), (166, 203), (184, 199)], 3, .5], [[(150, 203), (165, 211), (182, 206)], 2, .3], [[(222, 199), (238, 202), (250, 194)], 3, .5], [[(224, 206), (238, 210), (250, 202)], 2, .3],
        [[(184, 226), (170, 244), (164, 262), (168, 276)], 4, .6], [[(224, 226), (238, 243), (243, 258), (240, 272)], 4, .6], [[(166, 262), (163, 276), (167, 290)], 3, .4], [[(238, 262), (241, 274), (238, 288)], 3, .4],
        [[(138, 178), (131, 172)], 2, .5], [[(138, 184), (129, 184)], 2, .5], [[(139, 189), (131, 195)], 2, .5], [[(256, 178), (262, 172)], 2, .5], [[(256, 186), (263, 188)], 2, .5],
        [[(176, 128), (200, 123), (226, 128)], 2, .4], [[(172, 138), (200, 133), (232, 138)], 2, .45], [[(170, 148), (200, 144), (238, 149)], 2, .4], [[(195, 156), (194, 168)], 2, .5], [[(206, 156), (207, 168)], 2, .5],
        [[(140, 214), (150, 236), (156, 252)], 9, .22], [[(254, 212), (250, 232), (246, 246)], 8, .22], [[(184, 268), (184, 276)], 2, .3], [[(194, 270), (194, 278)], 2, .3], [[(206, 270), (206, 278)], 2, .3], [[(216, 268), (217, 275)], 2, .3], [[(180, 286), (200, 290), (220, 285)], 3, .35],
        [[(150, 300), (158, 330), (166, 352)], 4, .35], [[(232, 300), (228, 326), (222, 350)], 4, .35], [[(178, 306), (182, 334)], 3, .3], [[(206, 306), (206, 334)], 3, .3]],
        "white": [[[(196, 102), (170, 122), (152, 140), (140, 164), (128, 196), (118, 190), (120, 150), (140, 122), (170, 106)], .5], [[(206, 102), (226, 122), (244, 140), (256, 168), (262, 190), (268, 180), (258, 140), (236, 112), (218, 102)], .45]]},
    "m_old": {"lines": [[[(118, 206), (130, 211), (146, 206)], 3, .5], [[(120, 213), (132, 218), (146, 213)], 2, .3], [[(182, 210), (198, 212), (214, 204)], 3, .5], [[(184, 217), (200, 219), (216, 211)], 2, .3],
        [[(142, 236), (132, 252), (130, 266)], 4, .55], [[(184, 236), (196, 250), (200, 264)], 4, .55], [[(224, 200), (233, 196)], 2, .5], [[(224, 206), (235, 207)], 2, .5], [[(223, 212), (232, 218)], 2, .5], [[(110, 224), (114, 244)], 6, .25], [[(216, 226), (212, 248), (206, 262)], 9, .25]],
        "white": [[[(108, 252), (130, 262), (140, 252), (164, 258), (190, 254), (206, 258), (226, 240), (238, 200), (252, 196), (250, 250), (236, 290), (204, 324), (176, 330), (146, 322), (124, 296)], .55], [[(240, 160), (254, 158), (258, 200), (246, 206)], .45]]}}
def age(im, how):
    from PIL import ImageDraw
    a = np.asarray(im).astype(np.float32) / 255
    for poly, k in how["white"]:
        m = Image.new('L', im.size, 0); ImageDraw.Draw(m).polygon(poly, fill=255); m = np.asarray(m.filter(ImageFilter.GaussianBlur(4))).astype(np.float32) / 255
        lum = a[..., :3].mean(-1); hair = np.clip((.42 - lum) / .2, 0, 1) if k <= .5 else np.clip((.60 - lum) / .2, 0, 1)      # the dark of the hair, not the skin beside it
        fine = lum - np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(np.float32) / 255
        w = (m * hair * k)[..., None]; a[..., :3] = a[..., :3] * (1 - w) + (.62 + 2.2 * fine[..., None]) * w
    d = np.zeros(im.size[::-1], np.float32); h = d.copy()
    for pts, wd, k in how["lines"]:
        m = Image.new('L', (im.size[0] * 4, im.size[1] * 4), 0); g = ImageDraw.Draw(m); n = 24
        P = [np.array(p, float) for p in pts]; seq = []
        for i in range(len(P) - 1):                       # Catmull-Rom, thin at both ends
            p0, p1, p2, p3 = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
            for t in np.linspace(0, 1, n): seq.append(.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        for i, q in enumerate(seq):
            r = wd * 2 * (.35 + .65 * math.sin(math.pi * i / max(1, len(seq) - 1))); g.ellipse([q[0] * 4 - r, q[1] * 4 - r, q[0] * 4 + r, q[1] * 4 + r], fill=255)
        m = m.resize(im.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(.5 + wd * .22)); m = np.asarray(m).astype(np.float32) / 255
        d = np.maximum(d, m * k); h = np.maximum(h, np.roll(m, (2, 1), (0, 1)) * k * .35)      # the fold and the light on its lower lip
    a[..., :3] *= (1 - np.minimum(d * 1.35, .85))[..., None] * .70; a[..., :3] = np.clip(a[..., :3] * (1 + h * (1 - d))[..., None], 0, 1)
    return Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')
tmp = '/tmp/portrait_%s.png' % pid
sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
im = Image.open(tmp).convert('RGBA')
if '--age' in args: im = age(im, AGE[args[args.index('--age') + 1]])
im = im.resize((192, 192), Image.LANCZOS)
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
