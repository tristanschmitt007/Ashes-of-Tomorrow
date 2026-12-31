"""Builds the blast door that stands in a rock face and saves it as a .blend for tools/art_tripo_props.py.

    python -I tools/art_bunker_gate.py /tmp/gate.blend [--snow]
    python -I tools/art_tripo_props.py /tmp/gate.blend bunker_gate --foot 2 5 --size 5.0

A concrete portal, 5 m wide, 4.3 m high and 2 m deep, with a steel double door 3.4 m wide in a recess: ribs, rivets,
hinges, a locking wheel, a striped lintel and a cage lamp. The door faces +X (east on a map), so the portal stands with
its back in a wall along the west edge. The number is not part of the picture: the game paints it on
(scripts/world/ext/doorsigns.gd), so every bunker has its own.
"""
import bpy, sys, math, random
from mathutils import Vector

args = sys.argv[1:]
OUT = args[0] if args and not args[0].startswith('--') else '/tmp/gate.blend'
SNOW = '--snow' in args
random.seed(11)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

def mat(name, col, rough=0.85, metal=0.0, noise=0.0, scale=6.0, bump=0.4, col2=None, emit=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*col, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if emit > 0:
        b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = emit
    if noise > 0:
        tc = nt.nodes.new('ShaderNodeTexCoord')
        nz = nt.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = scale; nz.inputs['Detail'].default_value = 8.0; nz.inputs['Roughness'].default_value = 0.65
        ramp = nt.nodes.new('ShaderNodeValToRGB')
        lo = col2 if col2 else [c * (1 - noise) for c in col]
        ramp.color_ramp.elements[0].position = 0.38; ramp.color_ramp.elements[0].color = (*lo, 1)
        ramp.color_ramp.elements[1].position = 0.68; ramp.color_ramp.elements[1].color = (*[min(1, c * (1 + noise * 0.35)) for c in col], 1)
        nt.links.new(tc.outputs['Object'], nz.inputs['Vector']); nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac']); nt.links.new(ramp.outputs['Color'], b.inputs['Base Color'])
        bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump
        nz2 = nt.nodes.new('ShaderNodeTexNoise'); nz2.inputs['Scale'].default_value = scale * 5.0; nz2.inputs['Detail'].default_value = 6.0
        nt.links.new(tc.outputs['Object'], nz2.inputs['Vector']); nt.links.new(nz2.outputs['Fac'], bp.inputs['Height']); nt.links.new(bp.outputs['Normal'], b.inputs['Normal'])
    return m

CONC = mat('concrete', (0.36, 0.33, 0.29), 0.92, 0, 0.45, 2.2, 0.5, (0.17, 0.15, 0.13))
CONC_D = mat('concrete_dark', (0.2, 0.185, 0.165), 0.95, 0, 0.3, 4.0, 0.4)
STEEL = mat('steel', (0.16, 0.19, 0.17), 0.62, 0.55, 0.75, 3.2, 0.25, (0.2, 0.085, 0.04))       # grey-green paint, rust where it has gone
IRON = mat('iron', (0.09, 0.085, 0.08), 0.55, 0.8, 0.5, 9.0, 0.2, (0.17, 0.08, 0.04))
YELLOW = mat('yellow', (0.62, 0.45, 0.06), 0.8, 0, 0.35, 7.0, 0.2)
BLACK = mat('black', (0.03, 0.03, 0.03), 0.8, 0, 0.3, 7.0, 0.2)
LAMP = mat('lamp', (1.0, 0.62, 0.25), 0.4, 0, 0, emit=6.0)
WHITE = mat('snow', (0.86, 0.88, 0.92), 0.7, 0, 0.12, 3.0, 0.5)

def obj(name, mesh_op, material, loc, scale=(1, 1, 1), rot=(0, 0, 0), **kw):
    mesh_op(location=loc, rotation=rot, **kw)
    o = bpy.context.active_object; o.name = name; o.scale = scale
    o.data.materials.append(material)
    return o
def box(name, material, lo, hi, bevel=0.0):
    c = [(lo[i] + hi[i]) / 2 for i in range(3)]; s = [(hi[i] - lo[i]) / 2 for i in range(3)]
    o = obj(name, bpy.ops.mesh.primitive_cube_add, material, c, s, size=2)
    if bevel > 0:
        bpy.ops.object.transform_apply(scale=True)
        md = o.modifiers.new('b', 'BEVEL'); md.width = bevel; md.segments = 2
    return o
def cyl(name, material, loc, r, depth, rot=(0, 0, 0), verts=20):
    return obj(name, bpy.ops.mesh.primitive_cylinder_add, material, loc, rot=rot, radius=r, depth=depth, vertices=verts)

D, W, H = 2.0, 5.0, 4.3                 # depth (x), width (y), height
DW, DH, REC = 3.4, 3.4, 0.5             # door opening and how deep it sits
# ---- the portal: a block with the recess cut out, thicker at the foot
body = box('portal', CONC, (0, -W / 2, 0), (D, W / 2, H), 0.06)
cut = box('cut', CONC_D, (D - REC, -DW / 2, -0.1), (D + 0.2, DW / 2, DH))
bm = body.modifiers.new('cut', 'BOOLEAN'); bm.operation = 'DIFFERENCE'; bm.object = cut
bpy.context.view_layer.objects.active = body
body.modifiers.move(len(body.modifiers) - 1, 0)
bpy.ops.object.modifier_apply(modifier='cut')
bpy.data.objects.remove(cut)
for sy in (-1, 1):                      # buttresses beside the door, leaning in
    b = box('buttress', CONC, (D - 0.55, sy * (W / 2 - 0.02) - 0.38, 0), (D + 0.12, sy * (W / 2 - 0.02) + 0.38, 2.6), 0.05)
    b.rotation_euler = (math.radians(-6 * sy), 0, 0)
box('sill', CONC_D, (D - REC, -DW / 2, 0), (D + 0.3, DW / 2, 0.08))
box('lintel', CONC, (D - 0.1, -DW / 2 - 0.45, DH + 0.02), (D + 0.16, DW / 2 + 0.45, DH + 0.55), 0.03)
n = 9                                    # warning stripes across the lintel
for i in range(n):
    y0 = -DW / 2 - 0.4 + i * (DW + 0.8) / n
    box('stripe', YELLOW if i % 2 == 0 else BLACK, (D + 0.155, y0 + 0.02, DH + 0.1), (D + 0.175, y0 + (DW + 0.8) / n - 0.02, DH + 0.47))
# ---- the two leaves
xf = D - REC + 0.14                      # front of the leaves
for sy in (-1, 1):
    y0, y1 = (sy * 0.02, sy * (DW / 2 - 0.03))
    box('leaf', STEEL, (D - REC + 0.02, min(y0, y1), 0.1), (xf, max(y0, y1), DH - 0.05), 0.015)
    for z in (0.16, DH - 0.2):          # a frame of flat bar top and bottom, and along the outer edge
        box('bar', STEEL, (xf, min(y0, y1) + 0.04, z), (xf + 0.035, max(y0, y1) - 0.04, z + 0.14))
    box('bar', STEEL, (xf, sy * (DW / 2 - 0.2), 0.16), (xf + 0.035, sy * (DW / 2 - 0.07), DH - 0.06))
    box('bar', STEEL, (xf, sy * 0.05, 0.16), (xf + 0.035, sy * 0.18, DH - 0.06))
    for k in range(13):                 # rivets
        z = 0.24 + k * (DH - 0.42) / 12
        for yy in (sy * (DW / 2 - 0.135), sy * 0.115):
            obj('rivet', bpy.ops.mesh.primitive_uv_sphere_add, IRON, (xf + 0.035, yy, z), radius=0.028, segments=8, ring_count=6)
    for z in (0.7, 1.75, 2.8):          # hinges
        cyl('hinge', IRON, (xf + 0.03, sy * (DW / 2 - 0.02), z), 0.07, 0.34)
# the locking wheel and its bolts, low on the right leaf so the number has the door to itself
wy, wz = -0.75, 0.95
obj('wheel', bpy.ops.mesh.primitive_torus_add, IRON, (xf + 0.16, wy, wz), rot=(0, math.radians(90), 0), major_radius=0.26, minor_radius=0.03)
cyl('hub', IRON, (xf + 0.1, wy, wz), 0.06, 0.2, (0, math.radians(90), 0))
for a in range(4):
    cyl('spoke', IRON, (xf + 0.16, wy, wz), 0.017, 0.5, (math.radians(45 * a + 22), 0, 0), 8)
for sy in (-1, 1):
    box('bolt', IRON, (xf + 0.02, sy * 0.3 - 0.3, 0.42), (xf + 0.07, sy * 0.3 + 0.3, 0.5))
# ---- cage lamp over the door, a conduit to it
cyl('lamp', LAMP, (D + 0.26, 0, DH + 0.78), 0.085, 0.2)
cyl('cage', IRON, (D + 0.26, 0, DH + 0.9), 0.11, 0.04)
box('arm', IRON, (D - 0.02, -0.03, DH + 0.86), (D + 0.3, 0.03, DH + 0.92))
box('conduit', IRON, (D + 0.0, W / 2 - 0.7, 0), (D + 0.05, W / 2 - 0.64, H - 0.3))
# ---- what lies on it
if SNOW:
    top = box('snow', WHITE, (0.0, -W / 2 + 0.05, H - 0.02), (D - 0.25, W / 2 - 0.05, H + 0.16), 0.07)
    for i in range(5):
        obj('drift', bpy.ops.mesh.primitive_uv_sphere_add, WHITE, (random.uniform(0.3, D - 0.5), random.uniform(-W / 2 + 0.5, W / 2 - 0.5), H + 0.1),
            (random.uniform(0.4, 0.8), random.uniform(0.5, 1.0), 0.16), radius=1.0, segments=14, ring_count=8)
for i in range(7):                       # stones that came down the face
    sy = random.choice((-1, 1))
    r = random.uniform(0.16, 0.42)
    o = obj('stone', bpy.ops.mesh.primitive_ico_sphere_add, CONC_D, (random.uniform(0.3, D + 0.2), sy * (W / 2 + random.uniform(-0.25, 0.1)) * (0.98 if i > 1 else 0.9), r * 0.55),
        (1.0, random.uniform(0.7, 1.2), random.uniform(0.55, 0.9)), (random.uniform(0, 3), random.uniform(0, 3), random.uniform(0, 3)), radius=r, subdivisions=2)
    dm = o.modifiers.new('d', 'DISPLACE'); tx = bpy.data.textures.new('t%d' % i, 'VORONOI'); tx.noise_scale = 0.5; dm.texture = tx; dm.strength = 0.12
for o in bpy.data.objects:
    if o.type == 'MESH':
        for p in o.data.polygons: p.use_smooth = o.name.startswith(('rivet', 'wheel', 'hub', 'spoke', 'hinge', 'lamp', 'cage', 'drift'))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print('saved', OUT)
