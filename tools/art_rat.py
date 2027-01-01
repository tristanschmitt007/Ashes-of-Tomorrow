"""The ordinary rat, built from a few shapes (it is twenty pixels long in the game): body and head of metaballs, ears, four small feet, a naked tail.

usage: python -I tools/art_rat.py [--test]      writes assets/critters/rat.webp and its entry in assets/critters/manifest.json
Same sheet as the other small animals (tools/art_critters.py): 8 rows x 24 columns, stand 0-3, walk 4-11, run 12-17, low 18-20, sit 21-22, lie 23.
"""
import bpy, sys, os, math, json
from mathutils import Vector, Matrix
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'critters'); TEST = '--test' in sys.argv
SS, PX, FR, NCOL = 3, 67.882, 44, 24; D = math.radians; AN = (FR // 2, round(FR * .62)); F2 = FR * SS
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
def mat(name, c0, c1, scale, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']; bs.inputs['Roughness'].default_value = rough; bs.inputs['Specular IOR Level'].default_value = .25
    tc = nt.nodes.new('ShaderNodeTexCoord'); no = nt.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = scale; no.inputs['Detail'].default_value = 6; ra = nt.nodes.new('ShaderNodeValToRGB'); ra.color_ramp.elements[0].position = .35; ra.color_ramp.elements[1].position = .68
    ra.color_ramp.elements[0].color = c0 + (1,); ra.color_ramp.elements[1].color = c1 + (1,); nt.links.new(tc.outputs['Object'], no.inputs['Vector']); nt.links.new(no.outputs['Fac'], ra.inputs['Fac']); nt.links.new(ra.outputs['Color'], bs.inputs['Base Color']); return m
FUR = mat('fur', (.022, .016, .011), (.115, .082, .054), 38, .85); SKIN = mat('skin', (.16, .085, .07), (.30, .18, .15), 20, .6); EYE = mat('eye', (.003, .003, .003), (.006, .006, .006), 1, .15)
piv = bpy.data.objects.new('piv', None); sc.collection.objects.link(piv)
def wipe():
    for o in list(bpy.data.objects):
        if o.type in ('META', 'MESH', 'CURVE'): bpy.data.objects.remove(o)
    for c in (bpy.data.metaballs, bpy.data.meshes, bpy.data.curves):
        for b in list(c): c.remove(b)
def put(ob, m): sc.collection.objects.link(ob); ob.parent = piv; ob.data.materials.append(m); return ob
def ball(name, at, r, m, sc_=(1, 1, 1)):
    import bmesh
    me = bpy.data.meshes.new(name); bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=r); bm.to_mesh(me); bm.free()
    for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); o.location = at; o.scale = sc_; return put(o, m)
def rat(arch=0., stretch=1., head=(0, 0), nose=0., up=0., feet=((0, 0),) * 4, tail=0., low=0., air=0.):
    """metres, nose along +x; up: how far it sits up (0..1); feet: (forward, lifted) of front left, front right, rear left, rear right"""
    wipe(); mb = bpy.data.metaballs.new('b'); mb.resolution = mb.render_resolution = .006; mb.threshold = .12; z0 = .034 - low + air
    def bl(x, z, r, y=0.):
        a = D(62) * up; x0 = -.05; X, Z = (x - x0) * math.cos(a) - (z - .03) * math.sin(a) * .6, (x - x0) * math.sin(a) + (z - .03) * math.cos(a); return Vector((x0 + X * stretch, y, z0 + Z))
    pts = [(-.062, .034, .050), (-.035, .040 + arch * .5, .052), (-.005, .040 + arch, .048), (.025, .036 + arch * .6, .042), (.052, .034, .034)]
    for x, z, r in pts: e = mb.elements.new(); e.co = bl(x, z, r); e.radius = r * .98
    nk = bl(.056, .036, 0); ha = D(-8) - D(nose) + D(20) * up; hy = D(head[0]); f = Vector((math.cos(ha) * math.cos(hy), math.cos(ha) * math.sin(hy), math.sin(ha) + D(head[1]))).normalized(); sd = Vector((-math.sin(hy), math.cos(hy), 0)); uz = f.cross(sd)
    for d, r in ((.020, .031), (.040, .024), (.056, .0165), (.067, .012)): e = mb.elements.new(); e.co = nk + f * d; e.radius = r * .98
    put(bpy.data.objects.new('body', mb), FUR)
    for s in (1, -1):
        ball('ear', nk + f * .017 + sd * s * .016 + uz * .021, .0135, SKIN, (.45, .85, 1.05)); ball('eye', nk + f * .043 + sd * s * .0125 + uz * .009, .0038, EYE)
        for i, (x, w, r) in enumerate(((.045, .020, .0075), (-.055, .030, .0105))):
            fw, li = feet[(0 if s > 0 else 1) + i * 2]; b = bl(x, 0, 0); bz = (.006 + li + air) if not (up and i == 0) else b.z + .012; bx = b.x + fw if not (up and i == 0) else b.x + .03
            ball('foot', (bx + .006, s * w, bz), r, SKIN, (1.9, .8, .7)); ball('leg', ((bx + b.x) / 2 - .002, s * w * .9, bz + .014), r * 1.5, FUR, (1, .8, 1.5))
    ball('nose', nk + f * .0735, .0042, SKIN)
    cu = bpy.data.curves.new('tail', 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = .0058; cu.bevel_resolution = 2; sp = cu.splines.new('BEZIER'); b = bl(-.098, .026, 0); P = [b, Vector((b.x - .055, .018 + tail * .5, .010 + air * .6)), Vector((b.x - .115, -.012 + tail, .006 + air * .3)), Vector((b.x - .165, .012 + tail * 1.7, .006))]
    sp.bezier_points.add(3)
    for p, q, r in zip(sp.bezier_points, P, (1.25, .9, .6, .25)): p.co = q; p.radius = r; p.handle_left_type = p.handle_right_type = 'AUTO'
    put(bpy.data.objects.new('tail', cu), SKIN)
def frames():
    F = [dict(), dict(head=(38, 0)), dict(head=(-40, 6), tail=.012), dict(head=(0, 22), arch=.004)]
    for i in range(8):
        a = 2 * math.pi * i / 8; ft = [(.018 * math.cos(a + p), max(0, math.sin(a + p)) * .010) for p in (0, math.pi, math.pi, 0)]; F.append(dict(arch=.005 + .003 * math.cos(2 * a), feet=ft, nose=6, tail=.022 * math.sin(a), stretch=1.04))
    for i in range(6):
        a = 2 * math.pi * i / 6; c = math.cos(a); F.append(dict(arch=.010 - .012 * c, stretch=1.06 + .10 * c, nose=10, air=.008 * max(0, c), tail=.018 * math.sin(a), feet=[(.034 * c, .004)] * 2 + [(-.036 * c, .004)] * 2))
    F += [dict(nose=42, arch=.008), dict(nose=54, arch=.009, head=(14, 0)), dict(nose=46, arch=.008, head=(-16, 0))]
    F += [dict(up=1., nose=18), dict(up=1., nose=10, head=(36, 0)), dict(low=.008, nose=6, tail=.05)]
    return F
cd = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cd); sc.collection.objects.link(cam); sc.camera = cam; cd.type = 'ORTHO'; cd.ortho_scale = FR / PX; cam.rotation_euler = (D(60), 0, D(45)); R = cam.rotation_euler.to_matrix(); cam.location = R @ Vector((0, 1, 0)) * ((AN[1] - FR / 2) / PX) + R @ Vector((0, 0, 1)) * 10
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2; sc.render.film_transparent = True; sc.render.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Standard'; sc.render.resolution_x = sc.render.resolution_y = F2
for r, e, c, an in (((50, 0, 135), 3.4, (1, .93, .82), 25), ((60, 0, -20), .9, (.75, .82, 1), 60), ((-55, 0, 45), 1.2, (1, .9, .8), 30)):
    d = bpy.data.lights.new('s', 'SUN'); d.energy = e; d.color = c; d.angle = D(an); o = bpy.data.objects.new('s', d); sc.collection.objects.link(o); o.rotation_euler = [D(a) for a in r]
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.32, .33, .36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
F = frames(); assert len(F) == NCOL; cols = range(NCOL) if not TEST else (0, 1, 3, 4, 6, 12, 14, 15, 19, 21, 23); dirs = range(8) if not TEST else (0, 7, 2); sheet = Image.new('RGBA', (F2 * len(cols), F2 * len(dirs)), (0, 0, 0, 0))
for ci, c in enumerate(cols):
    rat(**F[c])
    for ki, k in enumerate(dirs): piv.rotation_euler = (0, 0, -D(k * 45)); sc.render.filepath = '/tmp/crit_rat.png'; bpy.ops.render.render(write_still=True); sheet.paste(Image.open('/tmp/crit_rat.png').convert('RGBA'), (ci * F2, ki * F2))
if TEST: bg = Image.new('RGBA', sheet.size, (112, 106, 94, 255)); bg.alpha_composite(sheet); bg.convert('RGB').save('/tmp/crit_test_rat.jpg', quality=90); sys.exit()
sheet.save(os.path.join(OUT, 'rat.webp'), 'WEBP', quality=92, method=4, alpha_quality=100); mp = os.path.join(OUT, 'manifest.json'); man = json.load(open(mp))
man['rat'] = {'frame': FR, 'anchor': list(AN), 's': SS, 'cols': NCOL, 'h': .12, 'anims': {'stand': [0, 4], 'walk': [4, 8], 'run': [12, 6], 'low': [18, 3], 'sit': [21, 2], 'lie': [23, 1]}}
with open(mp + '.rat', 'w') as fh: json.dump(man, fh, indent=1, sort_keys=True)
os.replace(mp + '.rat', mp); print('rat', sheet.size)
