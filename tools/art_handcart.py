"""Builds the handcart of the travelling traders and saves it as a .blend for tools/art_tripo_props.py.

    python -I tools/art_handcart.py /tmp/handcart.blend [--load crates|sacks|bottles]
    python -I tools/art_tripo_props.py /tmp/handcart.blend handcart --foot 2 1 --size 2.35

A two-wheeled wooden cart with shafts, a prop leg and a load. The cart itself is made here (boards, spoked wheels with
iron tyres, rope, a canvas roll); the crates, sacks and the lantern on it are the Tripo models of the world set
(/mnt/project-files/assets/tripo/welt). The long side lies along +X, the shafts point to +X.
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

args = sys.argv[1:]
OUT = args[0] if args and not args[0].startswith('--') else '/tmp/handcart.blend'
LOAD = args[args.index('--load') + 1] if '--load' in args else 'crates'
SRC = '/mnt/project-files/assets/tripo/welt'
random.seed(7)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def mat(name, col, rough=0.85, metal=0.0, noise=0.0, scale=18.0, stretch=(1, 1, 1)):
    """A plain material; noise > 0 breaks the colour up (wood grain when stretched along the board)."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if noise > 0:
        tc = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = stretch
        nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = scale; nz.inputs['Detail'].default_value = 6.0; nz.inputs['Roughness'].default_value = 0.65
        ramp = nt.nodes.new('ShaderNodeValToRGB')
        ramp.color_ramp.elements[0].position = 0.3; ramp.color_ramp.elements[0].color = (*[c * (1 - noise) for c in col], 1)
        ramp.color_ramp.elements[1].position = 0.75; ramp.color_ramp.elements[1].color = (*[min(1, c * (1 + noise * 0.6)) for c in col], 1)
        nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], nz.inputs['Vector'])
        nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
        bump = nt.nodes.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 0.35
        nt.links.new(nz.outputs['Fac'], bump.inputs['Height']); nt.links.new(bump.outputs['Normal'], b.inputs['Normal'])
    return m

WOOD = mat('wood', (0.19, 0.115, 0.06), 0.8, 0, 0.5, 9.0, (1.0, 14.0, 14.0))
WOOD_D = mat('wood_dark', (0.11, 0.07, 0.04), 0.85, 0, 0.45, 9.0, (1.0, 14.0, 14.0))
IRON = mat('iron', (0.05, 0.045, 0.04), 0.6, 0.7, 0.4, 30.0)
CANVAS = mat('canvas', (0.30, 0.27, 0.19), 0.95, 0, 0.35, 40.0)
ROPE = mat('rope', (0.33, 0.26, 0.15), 0.95, 0, 0.3, 60.0)
RED = mat('cloth_red', (0.30, 0.07, 0.05), 0.95, 0, 0.35, 40.0)

def box(name, size, loc, m, rot=(0, 0, 0), bevel=0.006):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object; o.name = name; o.scale = size; o.data.materials.append(m)
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        md = o.modifiers.new('b', 'BEVEL'); md.width = bevel; md.segments = 2
    return o

def cyl(name, r, length, loc, m, axis='X', r2=None, verts=16, rot=None):
    r_ = {'X': (0, math.radians(90), 0), 'Y': (math.radians(-90), 0, 0), 'Z': (0, 0, 0)}[axis] if rot is None else rot
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r if r2 is None else r2, depth=length, location=loc, rotation=r_)
    o = bpy.context.active_object; o.name = name; o.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return o

def between(name, a, b, r, m, verts=10):
    a, b = Vector(a), Vector(b); d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=d.length, location=(a + b) / 2)
    o = bpy.context.active_object; o.name = name; o.data.materials.append(m)
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); bpy.ops.object.shade_smooth()
    return o

# ---------------------------------------------------------------- the cart
BED_Z = 0.62; BL = 1.45; BW = 0.82; WR = 0.44                # bed height, length, width; wheel radius
for i in range(5):                                            # floor boards, a gap between each
    y = -BW / 2 + BW / 10 + i * BW / 5
    box('floor%d' % i, (BL, BW / 5 - 0.012, 0.035), (0, y, BED_Z + random.uniform(-0.004, 0.004)), WOOD if i % 2 else WOOD_D)
for sgn in (-1, 1):                                           # side frames: two rails on four stakes
    for k, z in enumerate((0.11, 0.27)):
        box('rail', (BL + 0.04, 0.03, 0.07), (0, sgn * (BW / 2 + 0.005), BED_Z + z), WOOD_D if k else WOOD, rot=(0, random.uniform(-0.01, 0.01), 0))
    for x in (-0.62, -0.2, 0.22, 0.64):
        box('stake', (0.045, 0.04, 0.36), (x, sgn * (BW / 2 + 0.03), BED_Z + 0.15), WOOD)
box('tail', (0.03, BW + 0.02, 0.2), (-BL / 2 - 0.005, 0, BED_Z + 0.12), WOOD_D)
box('front', (0.03, BW + 0.02, 0.14), (BL / 2 + 0.005, 0, BED_Z + 0.09), WOOD)
for x in (-0.45, 0.0, 0.45):                                  # bearers under the floor
    box('bearer', (0.06, BW + 0.06, 0.06), (x, 0, BED_Z - 0.045), WOOD_D)
cyl('axle', 0.028, BW + 0.3, (-0.05, 0, WR), IRON, axis='Y')
for sgn in (-1, 1):                                           # axle blocks
    box('block', (0.16, 0.07, BED_Z - WR - 0.03), (-0.05, sgn * (BW / 2 - 0.06), (BED_Z + WR) / 2 - 0.035), WOOD_D)

def wheel(y):
    bpy.ops.mesh.primitive_torus_add(major_radius=WR - 0.035, minor_radius=0.035, major_segments=40, minor_segments=10, location=(-0.05, y, WR), rotation=(math.radians(90), 0, 0))
    rim = bpy.context.active_object; rim.data.materials.append(WOOD); rim.scale = (1, 1, 1.35); bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_torus_add(major_radius=WR - 0.004, minor_radius=0.014, major_segments=40, minor_segments=8, location=(-0.05, y, WR), rotation=(math.radians(90), 0, 0))
    tyre = bpy.context.active_object; tyre.data.materials.append(IRON); tyre.scale = (1, 1, 3.2); bpy.ops.object.shade_smooth()
    cyl('hub', 0.075, 0.13, (-0.05, y, WR), WOOD_D, axis='Y'); cyl('cap', 0.035, 0.16, (-0.05, y, WR), IRON, axis='Y')
    for k in range(10):
        a = k * math.tau / 10 + 0.2
        between('spoke', (-0.05 + math.cos(a) * 0.06, y, WR + math.sin(a) * 0.06), (-0.05 + math.cos(a) * (WR - 0.05), y, WR + math.sin(a) * (WR - 0.05)), 0.016, WOOD, 8)
for sgn in (-1, 1): wheel(sgn * (BW / 2 + 0.11))

# shafts: two poles from under the bed forward, a crossbar to pull on, a leg that keeps the cart level when it stands
for sgn in (-1, 1):
    between('shaft', (-0.55, sgn * 0.27, BED_Z - 0.03), (1.72, sgn * 0.31, BED_Z + 0.16), 0.027, WOOD)
between('bar', (1.66, -0.36, BED_Z + 0.155), (1.66, 0.36, BED_Z + 0.155), 0.024, WOOD_D)
between('leg', (0.95, 0, BED_Z + 0.02), (1.02, 0, 0.0), 0.024, WOOD_D)
between('legbar', (0.95, -0.3, BED_Z + 0.03), (0.95, 0.3, BED_Z + 0.03), 0.022, WOOD_D)
for sgn in (-1, 1):                                           # a strap of the harness hangs from the bar
    between('strap', (1.6, sgn * 0.2, BED_Z + 0.15), (1.52, sgn * 0.22, BED_Z - 0.2), 0.012, ROPE, 6)

# ---------------------------------------------------------------- the load
def load(src, size, loc, yaw=0.0, lay=None):
    """A model of the world set, its longest side `size` metres, standing on `loc`."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, src + '_godot.glb'))
    new = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new('ld_' + src, None); sc.collection.objects.link(root)
    for o in new:
        if o.parent is None: o.parent = root
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in new if o.type == 'MESH' for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))); hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    k = size / max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
    c = (lo + hi) / 2
    root.matrix_world = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(yaw, 4, 'Z') @ (lay or Matrix.Identity(4)) @ Matrix.Scale(k, 4) @ Matrix.Translation(Vector((-c.x, -c.y, -lo.z)))
    return root

TOP = BED_Z + 0.02
if os.path.isdir(SRC):
    if LOAD == 'crates':
        load('77_holzkiste', 0.52, (-0.42, -0.14, TOP), 0.12)
        load('89_munitionskiste', 0.44, (-0.44, 0.24, TOP), 1.5)
        load('80_kiste_kaputt_saecke', 0.62, (0.2, 0.05, TOP), -0.2)
        load('02_kiste_seesack', 0.5, (-0.2, 0.02, TOP + 0.36), 0.5)
        load('81_oellaterne', 0.3, (0.6, 0.27, TOP), 0.3)
    elif LOAD == 'bottles':
        load('78_flaschenkiste', 0.46, (-0.42, -0.16, TOP), 0.1)
        load('78_flaschenkiste', 0.46, (-0.4, 0.2, TOP), 1.7)
        load('78_flaschenkiste', 0.44, (-0.38, 0.02, TOP + 0.3), 0.6)
        load('90_verbandskasten', 0.36, (0.1, -0.18, TOP), -0.3)
        load('79_truhe_schloss', 0.5, (0.22, 0.14, TOP), 0.2)
        load('81_oellaterne', 0.3, (0.6, -0.26, TOP), 0.3)
    else:
        load('80_kiste_kaputt_saecke', 0.64, (-0.38, 0.0, TOP), 0.3)
        load('80_kiste_kaputt_saecke', 0.56, (0.16, 0.1, TOP), 2.2)
        load('91_werkzeugkasten', 0.4, (0.15, -0.22, TOP), -0.2)
        load('02_kiste_seesack', 0.5, (-0.12, 0.0, TOP + 0.38), 1.2)
        load('81_oellaterne', 0.3, (0.6, 0.27, TOP), 0.3)
# a canvas roll across the front, tied twice; a blanket over the tailboard
cyl('roll', 0.085, BW - 0.06, (0.52, 0, TOP + 0.085), CANVAS, axis='Y', verts=20)
for y in (-0.22, 0.22):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.088, minor_radius=0.008, major_segments=20, minor_segments=6, location=(0.52, y, TOP + 0.085), rotation=(math.radians(90), 0, 0))
    bpy.context.active_object.data.materials.append(ROPE)
box('blanket', (0.05, 0.5, 0.26), (-BL / 2 - 0.03, -0.1, BED_Z + 0.12), RED, bevel=0.012)
# a cooking pot hangs under the bed, a water skin on the side
cyl('pot', 0.1, 0.12, (-0.5, 0.0, BED_Z - 0.2), IRON, axis='Z', r2=0.085, verts=18)
between('pothook', (-0.5, 0.0, BED_Z - 0.03), (-0.5, 0.0, BED_Z - 0.14), 0.006, IRON, 6)
bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.1, location=(0.25, -(BW / 2 + 0.09), BED_Z + 0.12))
skin = bpy.context.active_object; skin.scale = (0.75, 0.5, 1.2); skin.data.materials.append(mat('skin', (0.2, 0.13, 0.08), 0.7, 0, 0.3, 30.0)); bpy.ops.object.shade_smooth()

bpy.ops.wm.save_as_mainfile(filepath=OUT)
print('saved', OUT)
