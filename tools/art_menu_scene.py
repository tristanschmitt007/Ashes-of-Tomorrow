"""Title screen picture, step 1 of 2: the 3D scene (Cycles CPU).  Step 2 is tools/art_menu_comp.py.
usage: python tools/art_menu_scene.py <models dir> <out dir> [width] [samples] [passes: base,fire]
<models dir> is a flat folder with the *_godot.glb files named in PLACE below (project files, assets/tripo).
Writes base.exr (moonlight, with a distance layer) and fire.exr (only the camp fire), both from the same camera."""
import bpy, sys, math, os, random
from mathutils import Vector, Matrix, noise
MD, OUT = sys.argv[1], sys.argv[2]
W = int(sys.argv[3]) if len(sys.argv) > 3 else 800
SPP = int(sys.argv[4]) if len(sys.argv) > 4 else 24
PASSES = (sys.argv[5] if len(sys.argv) > 5 else "base,fire").split(",")
random.seed(317)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
COL = sc.collection

# ---------------------------------------------------------------- camera: level, so everything parallel to it stays a true rectangle
CAM_H, LENS, HORIZON = 1.0, 30.0, 520.0          # HORIZON in pixels of a 1600x900 picture
FX = 1600 * LENS / 36.0
def px(x, y, d):
    """World position of picture point (x, y) at distance d."""
    return Vector(((x - 800) * d / FX, d, CAM_H + (HORIZON - y) * d / FX))
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); COL.objects.link(cam); sc.camera = cam
cam.location = (0, 0, CAM_H); cam.rotation_euler = (math.radians(90), 0, 0)
cam.data.lens = LENS; cam.data.sensor_width = 36; cam.data.shift_y = (HORIZON - 450) / 1600.0; cam.data.clip_end = 400

# ---------------------------------------------------------------- materials
def nodes(name):
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree
    return m, nt, nt.nodes["Principled BSDF"]
def N(nt, t, **kw):
    n = nt.nodes.new(t)
    for k, v in kw.items():
        if k.startswith("i_"): n.inputs[k[2:]].default_value = v
        else: setattr(n, k, v)
    return n
def ramp(nt, src, stops):
    r = N(nt, "ShaderNodeValToRGB"); e = r.color_ramp.elements
    while len(e) < len(stops): e.new(0.5)
    for el, (p, c) in zip(e, stops): el.position = p; el.color = (*c, 1) if len(c) == 3 else c
    nt.links.new(src, r.inputs[0]); return r.outputs[0]
def metal(name, paint, rust=(0.10, 0.035, 0.014), amount=0.5, scale=6.0, rough=0.5):
    m, nt, b = nodes(name); L = nt.links.new
    tc = N(nt, "ShaderNodeTexCoord"); no = N(nt, "ShaderNodeTexNoise", i_Scale=scale, i_Detail=9.0, i_Roughness=0.68)
    L(tc.outputs["Object"], no.inputs["Vector"])
    geo = N(nt, "ShaderNodeNewGeometry")
    edge = ramp(nt, geo.outputs["Pointiness"], [(0.50, (0, 0, 0)), (0.56, (1, 1, 1))])
    add = N(nt, "ShaderNodeMath", operation="MULTIPLY_ADD"); L(edge, add.inputs[0]); add.inputs[1].default_value = 0.16; L(no.outputs["Fac"], add.inputs[2])
    mask = ramp(nt, add.outputs[0], [(1 - amount - 0.02, (0, 0, 0)), (1 - amount + 0.05, (1, 1, 1))])
    n2 = N(nt, "ShaderNodeTexNoise", i_Scale=scale * 5, i_Detail=6.0); L(tc.outputs["Object"], n2.inputs["Vector"])
    pc = ramp(nt, n2.outputs["Fac"], [(0.3, tuple(c * 0.6 for c in paint)), (0.7, paint)])
    rc = ramp(nt, n2.outputs["Fac"], [(0.3, tuple(c * 0.35 for c in rust)), (0.72, tuple(c * 1.8 for c in rust))])
    mix = N(nt, "ShaderNodeMix", data_type="RGBA"); L(mask, mix.inputs[0]); L(pc, mix.inputs[6]); L(rc, mix.inputs[7]); L(mix.outputs[2], b.inputs["Base Color"])
    b.inputs["Metallic"].default_value = 0.35
    rr = N(nt, "ShaderNodeMix", data_type="FLOAT"); L(mask, rr.inputs[0]); rr.inputs[2].default_value = rough; rr.inputs[3].default_value = 0.9; L(rr.outputs[0], b.inputs["Roughness"])
    bp = N(nt, "ShaderNodeBump", i_Strength=0.35, i_Distance=0.004); L(add.outputs[0], bp.inputs["Height"]); L(bp.outputs[0], b.inputs["Normal"])
    return m
def plain(name, col, rough=0.5, metal_=0.0, emit=None, power=0.0):
    m, nt, b = nodes(name)
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal_
    if emit: b.inputs["Emission Color"].default_value = (*emit, 1); b.inputs["Emission Strength"].default_value = power
    return m

# ---------------------------------------------------------------- imported models: file, height or length in metres, x, distance, turn
def load(name, size, loc, rot=0.0, axis=2, sink=0.0, tilt=(0, 0)):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MD, name + "_godot.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.name.startswith("Icos"): o.hide_render = True
    ms = [o for o in new if o.type == "MESH" and not o.name.startswith("Icos")]
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in ms for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)]); hi = Vector([max(p[i] for p in pts) for i in range(3)])
    s = size / (hi - lo)[axis]
    for o in ms:                                  # the full scans have up to 1.5 million triangles
        n = len(o.data.polygons)
        if n > 160000:
            m = o.modifiers.new("d", "DECIMATE"); m.ratio = 160000 / n
    e = bpy.data.objects.new("e_" + name, None); COL.objects.link(e)
    for o in new:
        if o.parent is None:
            o.parent = e; o.matrix_parent_inverse = Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z)))
    e.scale = (s, s, s); e.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(rot)); e.location = (loc[0], loc[1], loc[2] - sink if len(loc) > 2 else -sink)
    return e, ms
PLACE = [
    # name, size, x, distance, turn, axis, sink
    ("06_uhrturm", 17.5, 4.3, 42, -78, 2, 0.3),
    ("27_fachwerkhaus", 8.8, 9.6, 19, -118, 2, 0.1),
    ("28_ruine", 8.2, 12.5, 29, -100, 2, 0.2),
    ("04_wohnhaus", 7.2, -5.6, 27, -62, 2, 0.1),
    ("58_ziegelbau_sandsaecke", 6.4, -13.5, 25, -50, 2, 0.1),
    ("60_fabrikruine", 11, -9.5, 52, 30, 2, 0.2),
    ("17_wasserturm", 15, 17.5, 55, 20, 2, 0.2),
    ("87_strassenlampe_kaputt", 5.6, 5.6, 12.5, 200, 2, 0.05),
    ("66_toter_baum_knorrig", 5.2, 7.6, 10.2, 40, 2, 0.1),
    ("67_toter_baum_gegabelt", 7.5, -2.6, 33, 10, 2, 0.1),
    ("16_autowrack_ausgebrannt", 4.4, 5.6, 9.2, 205, 0, 0.12),
    ("30_autowrack", 4.5, -2.3, 15.5, 28, 0, 0.1),
    ("101_schutt_efeu", 3.4, 4.6, 16.5, 0, 0, 0.3),
    ("101_schutt_efeu", 4.4, -5.0, 19, 120, 0, 0.3),
    ("77_holzkiste", 0.62, 2.95, 5.9, 25, 2, 0.02),
    ("02_kiste_seesack", 0.95, 2.62, 4.75, 100, 1, 0.01),
    ("96_dornbusch", 0.9, 0.35, 8.5, 0, 2, 0.05),
    ("96_dornbusch", 0.8, 4.0, 7.4, 80, 2, 0.05),
]
if os.environ.get("QUICK") != "1":
    for n, s, x, d, r, ax, sink in PLACE: load(n, s, (x, d), r, ax, sink)

# ---------------------------------------------------------------- ground: wet cobbles with puddles, ash and grit
def ground():
    bpy.ops.mesh.primitive_plane_add(size=160, location=(0, 60, 0)); g = bpy.context.object
    m, nt, b = nodes("ground"); L = nt.links.new
    geo = N(nt, "ShaderNodeNewGeometry"); P = geo.outputs["Position"]
    v = N(nt, "ShaderNodeTexVoronoi", feature="DISTANCE_TO_EDGE", i_Scale=5.2, i_Randomness=0.55); L(P, v.inputs["Vector"])
    vc = N(nt, "ShaderNodeTexVoronoi", i_Scale=5.2, i_Randomness=0.55); L(P, vc.inputs["Vector"])
    big = N(nt, "ShaderNodeTexNoise", i_Scale=0.55, i_Detail=5.0, i_Roughness=0.6); L(P, big.inputs["Vector"])
    fine = N(nt, "ShaderNodeTexNoise", i_Scale=38.0, i_Detail=6.0, i_Roughness=0.7); L(P, fine.inputs["Vector"])
    stone = ramp(nt, v.outputs["Distance"], [(0.02, (0, 0, 0)), (0.16, (0.8, 0.8, 0.8)), (0.45, (1, 1, 1))])
    dirt = ramp(nt, big.outputs["Fac"], [(0.50, (0, 0, 0)), (0.60, (1, 1, 1))])
    pud = ramp(nt, big.outputs["Fac"], [(0.40, (1, 1, 1)), (0.455, (0, 0, 0))])
    h1 = N(nt, "ShaderNodeMix", data_type="FLOAT"); L(dirt, h1.inputs[0]); L(stone, h1.inputs[2]); h1.inputs[3].default_value = 0.85
    h2 = N(nt, "ShaderNodeMath", operation="MULTIPLY_ADD"); L(fine.outputs["Fac"], h2.inputs[0]); h2.inputs[1].default_value = 0.35; L(h1.outputs[0], h2.inputs[2])
    h3 = N(nt, "ShaderNodeMix", data_type="FLOAT"); L(pud, h3.inputs[0]); L(h2.outputs[0], h3.inputs[2]); h3.inputs[3].default_value = 0.8
    bp = N(nt, "ShaderNodeBump", i_Strength=0.9, i_Distance=0.035); L(h3.outputs[0], bp.inputs["Height"]); L(bp.outputs[0], b.inputs["Normal"])
    sep = N(nt, "ShaderNodeSeparateColor"); L(vc.outputs["Color"], sep.inputs[0])
    sc_ = ramp(nt, sep.outputs[0], [(0.0, (0.035, 0.033, 0.03)), (1.0, (0.11, 0.10, 0.085))])
    dc = ramp(nt, fine.outputs["Fac"], [(0.3, (0.03, 0.024, 0.018)), (0.7, (0.10, 0.082, 0.062))])
    c1 = N(nt, "ShaderNodeMix", data_type="RGBA"); L(stone, c1.inputs[0]); c1.inputs[6].default_value = (0.012, 0.010, 0.008, 1); L(sc_, c1.inputs[7])
    c2 = N(nt, "ShaderNodeMix", data_type="RGBA"); L(dirt, c2.inputs[0]); L(c1.outputs[2], c2.inputs[6]); L(dc, c2.inputs[7])
    c3 = N(nt, "ShaderNodeMix", data_type="RGBA"); L(pud, c3.inputs[0]); L(c2.outputs[2], c3.inputs[6]); c3.inputs[7].default_value = (0.008, 0.008, 0.007, 1)
    L(c3.outputs[2], b.inputs["Base Color"])
    r = N(nt, "ShaderNodeMix", data_type="FLOAT"); L(pud, r.inputs[0]); r.inputs[2].default_value = 0.62; r.inputs[3].default_value = 0.04; L(r.outputs[0], b.inputs["Roughness"])
    g.data.materials.append(m)
ground()
rubm = plain("rubble", (0.09, 0.08, 0.07), 0.9)
def rocks(n, area, smin, smax):
    for _ in range(n):
        x = random.uniform(area[0], area[1]); y = random.uniform(area[2], area[3]); s = random.uniform(smin, smax) ** 1.0
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=s, location=(x, y, s * 0.3)); o = bpy.context.object
        for vv in o.data.vertices: vv.co *= random.uniform(0.75, 1.15)
        o.scale = (1, random.uniform(0.6, 1), random.uniform(0.4, 0.8)); o.rotation_euler = (0, 0, random.uniform(0, 6)); o.data.materials.append(rubm)
rocks(70, (-0.6, 5.5, 3.6, 9.5), 0.012, 0.05); rocks(60, (-6, 9, 11, 24), 0.05, 0.25)

# ---------------------------------------------------------------- wires across the street
wire = plain("wire", (0.01, 0.01, 0.01), 0.7)
def cable(pts, r, sag, mat=wire):
    cu = bpy.data.curves.new("cable", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = r
    for a, b in zip(pts, pts[1:]):
        sp = cu.splines.new("POLY"); sp.points.add(24)
        for i in range(25):
            t = i / 24; p = Vector(a).lerp(Vector(b), t); p.z -= sag * 4 * t * (1 - t); sp.points[i].co = (*p, 1)
    o = bpy.data.objects.new("cable", cu); COL.objects.link(o); cu.materials.append(mat); return o
cable([(-9, 20, 7.6), (8.4, 18, 7.0)], 0.022, 1.2); cable([(-9, 20.3, 7.0), (8.4, 18.4, 6.5)], 0.02, 1.7)
cable([(-5, 26, 6.5), (4.6, 41, 8.5)], 0.025, 1.0); cable([(5.4, 12.5, 5.3), (9.0, 17.5, 6.3)], 0.015, 0.5)

# ---------------------------------------------------------------- the survivor, sitting at the fire
FIRE = Vector((0.93, 4.85, 0))
def survivor():
    e, ms = load("01_spielfigur_animiert", 1.0, (0, 0), 0)
    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][-1]
    for t in arm.animation_data.nla_tracks: t.mute = True
    act = [a for a in bpy.data.actions if a.name.split(".")[0] == "hurt"][0]
    arm.animation_data.action = act; arm.animation_data.action_slot = act.slots[0]
    sc.frame_set(150); bpy.context.view_layer.update()
    e.scale = (1.8,) * 3; e.rotation_euler = (0, 0, math.radians(180 + 24)); e.location = (0, 0, 0)
    for o in e.children: o.matrix_parent_inverse = Matrix.Identity(4)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get(); zs = []
    for o in ms:
        ev = o.evaluated_get(dg); me = ev.to_mesh(); zs += [(ev.matrix_world @ v.co).z for v in me.vertices]; ev.to_mesh_clear()
    e.location = (2.08, 5.0, -min(zs) - 0.01)
survivor()
load("27_scharfschuetze_holz", 1.15, (2.98, 5.30, 0.0), -30, 1, 0, (74, 0))[0].location.z = 0.56

def hound():
    e, ms = load("03_mutierter_hund_rigged", 1.7, (-0.1, 15.0), -62, 0)
    return e, ms
hound()

# ---------------------------------------------------------------- camp fire: ring of stones, logs, embers
char = plain("char", (0.018, 0.013, 0.010), 0.9); stone = metal("stone", (0.05, 0.046, 0.042), (0.02, 0.018, 0.016), .45, 9.0, .9)
em, ent, eb = nodes("embers")
en = N(ent, "ShaderNodeTexNoise", i_Scale=22.0, i_Detail=5.0); er = ramp(ent, en.outputs["Fac"], [(0.52, (0, 0, 0)), (0.72, (1, 1, 1))])
eb.inputs["Base Color"].default_value = (0.01, 0.008, 0.006, 1); eb.inputs["Emission Color"].default_value = (1.0, 0.22, 0.03, 1); ent.links.new(er, eb.inputs["Emission Strength"])
def fire_place():
    for i in range(11):
        a = i / 11 * math.tau + random.uniform(-.1, .1); r = 0.33
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=random.uniform(.065, .1), location=FIRE + Vector((math.cos(a) * r, math.sin(a) * r, 0.035))); o = bpy.context.object
        for v in o.data.vertices: v.co *= .80 + .45 * noise.noise(v.co * 14 + Vector((i * 3.1, 0, 0))) + .22 * abs(noise.noise(v.co * 40))
        o.scale.z = .75; o.data.materials.append(stone); bpy.ops.object.shade_smooth()
    for i in range(7):
        a = i / 7 * math.tau + .3; foot = FIRE + Vector((math.cos(a) * .24, math.sin(a) * .24, .02)); top = FIRE + Vector((math.cos(a + 2.6) * .05, math.sin(a + 2.6) * .05, random.uniform(.22, .32)))
        d = top - foot; bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=random.uniform(.022, .034), depth=d.length, location=(foot + top) / 2); o = bpy.context.object
        o.rotation_euler = d.to_track_quat("Z", "Y").to_euler(); o.data.materials.append(em if i % 2 else char); bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.2, location=FIRE); o = bpy.context.object; o.scale.z = .22; o.data.materials.append(em)
fire_place()

# ---------------------------------------------------------------- the field console the menu runs on
CD = 2.25                                         # distance of its front
SCR = (112, 322, 592, 712)                        # screen opening in 1600x900 pixels: also SCREEN in scripts/ui/main_menu.gd
def rrect(x0, y0, x1, y1, r, n=8):
    """Rounded rectangle in picture pixels, as points (x, y)."""
    out = []
    for cx, cy, a0 in ((x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n); out.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return out
def ring(outer, inner, d_out, d_in, mat, name="ring"):
    """Band between two outlines with the same number of points; d = distance from the camera at the console scale."""
    def P(p, d): q = px(p[0], p[1], CD); return (q.x, d, q.z)
    n = len(outer); vs = [P(p, d_out) for p in outer] + [P(p, d_in) for p in inner]
    fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    me = bpy.data.meshes.new(name); me.from_pydata(vs, [], fs); o = bpy.data.objects.new(name, me); COL.objects.link(o); me.materials.append(mat); return o
def box(x0, y0, x1, y1, d0, d1, mat, bev=0.006):
    a, b = px(x0, y1, CD), px(x1, y0, CD)
    bpy.ops.mesh.primitive_cube_add(size=1, location=((a.x + b.x) / 2, (d0 + d1) / 2, (a.z + b.z) / 2)); o = bpy.context.object
    o.scale = (b.x - a.x, d1 - d0, b.z - a.z); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    m = o.modifiers.new("b", "BEVEL"); m.width = bev; m.segments = 3; bpy.ops.object.shade_smooth(); o.data.materials.append(mat); return o
def disc(x, y, r, d0, d1, mat, bev=0.002, verts=40):
    p = px(x, y, CD); R = r * CD / FX
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=R, depth=d1 - d0, location=(p.x, (d0 + d1) / 2, p.z), rotation=(math.radians(90), 0, 0)); o = bpy.context.object
    m = o.modifiers.new("b", "BEVEL"); m.width = bev; m.segments = 2; m.limit_method = "ANGLE"; bpy.ops.object.shade_smooth(); o.data.materials.append(mat); return o
def console():
    paint = metal("c_paint", (0.085, 0.105, 0.075), amount=0.42, scale=5); dark = metal("c_dark", (0.03, 0.03, 0.028), amount=0.3, scale=9, rough=0.4)
    brass = plain("brass", (0.35, 0.22, 0.09), 0.35, 1.0); black = plain("bak", (0.012, 0.011, 0.010), 0.32); steel = metal("steel", (0.2, 0.19, 0.17), amount=0.4, scale=30, rough=0.35)
    x0, y0, x1, y1 = SCR
    # housing: front plate made of a wide band around the opening, then the box behind it
    out = rrect(x0 - 62, y0 - 58, x1 + 62, y1 + 128, 34); lip = rrect(x0 - 26, y0 - 24, x1 + 26, y1 + 24, 40); mid = rrect(x0 - 18, y0 - 16, x1 + 18, y1 + 16, 36); op = rrect(x0, y0, x1, y1, 30)
    back = rrect(x0 - 70, y0 - 66, x1 + 70, y1 + 136, 40)
    ring(back, out, CD + 0.025, CD, paint); ring(back, back, CD + 0.60, CD + 0.025, paint); ring(out, lip, CD, CD, paint)
    ring(lip, mid, CD, CD - 0.016, dark); ring(mid, op, CD - 0.016, CD + 0.035, dark)
    # glass, slightly domed
    p0, p1 = px(x0 - 4, y1 + 4, CD), px(x1 + 4, y0 - 4, CD); n = 24; vs = []; fs = []
    for j in range(n + 1):
        for i in range(n + 1):
            u, v = i / n * 2 - 1, j / n * 2 - 1
            vs.append((p0.x + (p1.x - p0.x) * i / n, CD + 0.036 - 0.022 * (1 - u * u) * (1 - v * v), p0.z + (p1.z - p0.z) * j / n))
    for j in range(n):
        for i in range(n): a = j * (n + 1) + i; fs.append((a, a + 1, a + n + 2, a + n + 1))
    me = bpy.data.meshes.new("glass"); me.from_pydata(vs, [], fs); o = bpy.data.objects.new("glass", me); COL.objects.link(o)
    for p in me.polygons: p.use_smooth = True
    me.materials.append(plain("glass", (0.004, 0.012, 0.007), 0.16))
    # strip under the screen: gauge, knobs, switches, lamps, name plate
    yy = y1 + 76
    box(x0 - 20, y1 + 40, x1 + 20, y1 + 112, CD - 0.006, CD + 0.02, dark, 0.004)
    for kx, r in ((x1 - 14, 25), (x1 - 80, 25), (x1 - 136, 16)):
        disc(kx, yy, r + 5, CD - 0.012, CD, steel); disc(kx, yy, r, CD - 0.05, CD - 0.01, black, 0.005, 28); 
        box(kx - 2, yy - r + 3, kx + 2, yy - 2, CD - 0.052, CD - 0.049, plain("mark", (0.6, 0.5, 0.3), .6), 0.0004)
    disc(x0 + 22, yy, 30, CD - 0.022, CD, brass, 0.004); disc(x0 + 22, yy, 25, CD - 0.024, CD, plain("dial", (0.45, 0.36, 0.2), .5, 0, (1.0, .55, .16), .25), 0.001)
    nd = box(x0 + 21, yy - 20, x0 + 23, yy + 2, CD - 0.026, CD - 0.0245, plain("needle", (.3, .02, .01), .5), 0.0002); nd.rotation_euler = (0, math.radians(-38), 0)
    for i in range(3):
        kx = x0 + 88 + i * 34; disc(kx, yy + 4, 11, CD - 0.012, CD, steel); s = disc(kx, yy - 3 if i != 1 else yy + 11, 4.5, CD - 0.045, CD - 0.01, steel, .001, 14); s.rotation_euler[0] += math.radians(24 if i != 1 else -24)
    for i, c in enumerate(((1, .10, .03), (.2, 1, .35))):
        disc(x0 + 206 + i * 34, yy, 10, CD - 0.012, CD, brass); disc(x0 + 206 + i * 34, yy, 7, CD - 0.018, CD - .01, plain("lamp%d" % i, c, .3, 0, c, 1.6 if i else .5), .002)
    pm = plain("plate", (0.30, 0.24, 0.13), 0.5, 0.3, (.30, .24, .13), .10); cx = (x0 + x1) / 2
    box(cx - 92, y0 - 55, cx + 92, y0 - 30, CD - 0.006, CD, pm, 0.0015)
    tc = bpy.data.curves.new("txt", "FONT"); tc.body = "FIELD TERMINAL  03-17"; tc.align_x = "CENTER"; tc.size = 23 * CD / FX; tc.extrude = 0.0004
    tc.font = bpy.data.fonts.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/fonts/BarlowCondensed-SemiBold.ttf"))
    q = px(cx, y0 - 35.5, CD); to = bpy.data.objects.new("txt", tc); COL.objects.link(to); to.location = (q.x, CD - 0.0066, q.z); to.rotation_euler = (math.radians(90), 0, 0); tc.materials.append(black)
    for bx, by in ((x0 - 44, y0 - 40), (x1 + 44, y0 - 40), (x0 - 44, y1 + 108), (x1 + 44, y1 + 108), (x0 - 44, (y0 + y1) / 2), (x1 + 44, (y0 + y1) / 2)):
        disc(bx, by, 9, CD - 0.008, CD, steel, .003, 6 if by > y1 else 24)
        bpy.context.object.rotation_euler[1] = random.uniform(0, 1)
    # pipe and cables on the right side, pedestal
    for k in range(3):
        a = px(x1 + 66, y1 - 60 + k * 34, CD); b = px(x1 + 96 + k * 13, 930, CD)
        cu = bpy.data.curves.new("hose", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 0.011 - k * .002; sp = cu.splines.new("BEZIER"); sp.bezier_points.add(1)
        q = sp.bezier_points; q[0].co = (a.x, CD + .14 + k * .05, a.z); q[0].handle_right = (a.x + .11, CD + .14 + k * .05, a.z + .02); q[0].handle_left = (a.x - .1, CD + .14, a.z)
        q[1].co = (b.x, CD + .16, b.z); q[1].handle_left = (b.x + .02, CD + .16, b.z + .22); q[1].handle_right = (b.x, CD + .16, b.z - .2)
        o = bpy.data.objects.new("hose", cu); COL.objects.link(o); cu.materials.append(black if k != 1 else plain("hose_r", (.16, .03, .015), .6))
    box(x0 + 40, y1 + 130, x1 - 40, 1100, CD + .08, CD + .5, paint, .01)
console()

# ---------------------------------------------------------------- light
def light(kind, name, loc, energy, col, size=0.1, target=None, grp="base", angle=None):
    l = bpy.data.lights.new(name, kind); l.energy = energy; l.color = col
    if kind == "SUN": l.angle = size
    elif kind == "AREA": l.size = size
    else: l.shadow_soft_size = size
    if angle: l.spot_size = math.radians(angle); l.spot_blend = 1.0
    o = bpy.data.objects.new(name, l); COL.objects.link(o); o.location = loc; o["grp"] = grp
    if target is not None: o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o
COLD = (0.50, 0.78, 0.80)
light("SUN", "moon", (16, 60, 26), 0.75, COLD, .02, (0, 0, 0))                    # behind the town: rims and long shadows
light("SUN", "skyfill", (-20, -10, 30), 0.10, (0.45, .70, .72), .6, (0, 20, 0))
light("SPOT", "dial", (-1, 24, 6), 7000, (0.75, .95, .75), .5, (4.3, 42, 6.6), angle=20)
light("AREA", "console_rim", (-2.6, 1.2, 2.6), 14, COLD, .8, (-.8, 2.2, 1))
o = light("POINT", "screen_glow", px(352, 517, CD - .07), 0.35, (.12, 1, .32), .05); o.visible_glossy = False      # the lit screen on its own bezel
light("POINT", "fire1", FIRE + Vector((0, -.05, .42)), 24, (1.0, .40, .11), .13, grp="fire")
light("POINT", "fire2", FIRE + Vector((.05, .05, .9)), 34, (1.0, .46, .15), .2, grp="fire")
light("AREA", "fire_console", FIRE + Vector((-.9, -2.7, .7)), 7, (1.0, .42, .12), .7, (-.9, 2.2, 1.0), grp="fire")
wd = bpy.data.worlds.new("w"); sc.world = wd; wd.use_nodes = True
bg = wd.node_tree.nodes["Background"]; bg.inputs[0].default_value = (0.20, 0.36, 0.38, 1)

# ---------------------------------------------------------------- render
sc.render.engine = "CYCLES"; cy = sc.cycles; cy.samples = SPP; cy.use_denoising = True; cy.max_bounces = 5; cy.sample_clamp_indirect = 3; cy.use_adaptive_sampling = True; cy.adaptive_threshold = .02
sc.render.threads_mode = "FIXED"; sc.render.threads = 4; sc.render.use_persistent_data = True
sc.render.resolution_x = W; sc.render.resolution_y = W * 9 // 16; sc.render.film_transparent = True
sc.view_settings.view_transform = "Raw"; sc.render.image_settings.color_depth = "16"; sc.render.image_settings.color_mode = "RGBA"
sc.view_layers[0].use_pass_mist = True; wd.mist_settings.start = 0; wd.mist_settings.depth = 200; wd.mist_settings.falloff = "LINEAR"
try: sc.render.image_settings.media_type = "MULTI_LAYER_IMAGE"
except Exception: pass
sc.render.image_settings.file_format = "OPEN_EXR_MULTILAYER"
def render(name):
    sc.render.filepath = os.path.join(OUT, name + ".exr"); bpy.ops.render.render(write_still=True); print("DONE", name, flush=True)
emit_mats = [m for m in bpy.data.materials if m.node_tree and "Principled BSDF" in m.node_tree.nodes and m.name.startswith(("lamp", "dial"))]
for p in PASSES:
    for o in bpy.data.objects:
        if o.type == "LIGHT": o.hide_render = o["grp"] != p
    bg.inputs[1].default_value = 0.06 if p == "base" else 0.0
    for m in emit_mats: m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value *= 1.0 if p == "base" else 0.0
    if p == "base":
        for l in list(eb.inputs["Emission Strength"].links): ent.links.remove(l)
        eb.inputs["Emission Strength"].default_value = 0
    else:
        k = N(ent, "ShaderNodeMath", operation="MULTIPLY"); k.inputs[1].default_value = 3.0; ent.links.new(er, k.inputs[0]); ent.links.new(k.outputs[0], eb.inputs["Emission Strength"])
    render(p)
