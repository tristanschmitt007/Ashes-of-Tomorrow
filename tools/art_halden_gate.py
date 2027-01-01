"""The Count Gate of Bastion Halden as a .blend for tools/art_kit.py: two watch houses of concrete, a steel bridge with the name,
open steel doors and two barriers. Uses the materials of Tristan's hospital file, so that it matches the houses behind it.
Run: python -I tools/art_halden_gate.py <krankenhaus.blend> <out.blend>      then art_kit.py with tools/data/gate_jobs.json
Origin: the middle of the road in the line of the wall. +x = outside (east), z = south. The wall runs along z and is 1 m thick."""
import bpy, sys, os, math
SRC, OUT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
with bpy.data.libraries.load(SRC) as (a, b): b.materials = [m for m in a.materials if m.split('.')[0] in ('concrete', 'metalp', 'tint', 'slab', 'plank')]
M = bpy.data.materials
for m in M:                                              # the hospital's ochre paint is gone here: bare steel with rust
    if m.name.split('.')[0] != 'metalp': continue
    t = m.node_tree; b = t.nodes['Principled BSDF'].inputs['Base Color']; src = b.links[0].from_socket; h = t.nodes.new('ShaderNodeHueSaturation')
    h.inputs['Saturation'].default_value = .58; h.inputs['Value'].default_value = .62; t.links.new(src, h.inputs['Color']); t.links.new(h.outputs['Color'], b)
def mesh(layer, name, v, f, mat, col=None, bevel=0.0):
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f); me.update(); o = bpy.data.objects.new('%s:%s' % (layer, name), me); sc.collection.objects.link(o)
    if bevel: 
        md = o.modifiers.new('b', 'BEVEL'); md.width = bevel; md.segments = 2; md.limit_method = 'ANGLE'
        bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.modifier_apply(modifier='b'); o.select_set(False)
    o.data.materials.append(M[mat])
    if col:
        c = o.data.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
        for d in c.data: d.color = (*col, 1)
    return o
F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
def box(layer, name, x0, z0, h0, x1, z1, h1, mat='concrete', col=None, bevel=.03):      # tiles: x, z (south), h
    return mesh(layer, name, [(x0, -z1, h0), (x1, -z1, h0), (x1, -z0, h0), (x0, -z0, h0), (x0, -z1, h1), (x1, -z1, h1), (x1, -z0, h1), (x0, -z0, h1)], F, mat, col, bevel)
def bar(layer, name, p, q, r, mat='metalp', col=None, n=8):                              # a round bar from p to q (x, z, h)
    from mathutils import Vector
    a, b = Vector((p[0], -p[1], p[2])), Vector((q[0], -q[1], q[2])); d = (b - a).normalized(); u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized(); w = d.cross(u); v = []
    for c in (a, b):
        for k in range(n): t = 2 * math.pi * k / n; v.append(c + u * r * math.cos(t) + w * r * math.sin(t))
    return mesh(layer, name, v, [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)] + [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))], mat, col)
def text(layer, s, x, z, h, size, col, face='x'):
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = s; cu.font = FONT; cu.size = size; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.extrude = .015
    t = bpy.data.objects.new('t', cu); sc.collection.objects.link(t); t.location = (x, -z, h); t.rotation_euler = (math.pi / 2, 0, math.pi / 2 if face == 'x' else 0)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(t.evaluated_get(dg)); me.transform(t.matrix_world); bpy.data.objects.remove(t)
    o = bpy.data.objects.new('%s:text' % layer, me); sc.collection.objects.link(o); me.materials.clear(); me.materials.append(M['tint']); c = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    for d in c.data: d.color = (*col, 1)
FONT = bpy.data.fonts.load([os.path.join(ROOT, 'assets/fonts', f) for f in sorted(os.listdir(os.path.join(ROOT, 'assets/fonts'))) if 'stencil' in f.lower() or 'blackops' in f.lower().replace('-', '').replace(' ', '') or 'saira' in f.lower()][0])
WHITE, GREY, RED, BLACK, DARK = (.62, .60, .54), (.24, .26, .28), (.42, .07, .04), (.03, .03, .032), (.10, .11, .12)

for L, s in (('nord', -1), ('sued', 1)):                 # the two watch houses, 4 x 4 m, 6.4 m high, on both sides of an 11 m opening
    z0, z1 = (-9.6, -5.6) if s < 0 else (5.6, 9.6); zi = z1 if s < 0 else z0; m = (z0 + z1) / 2
    box(L, 'sockel', -2.3, z0 - .15, 0, 2.3, z1 + .15, .55, bevel=.05); box(L, 'haus', -2, z0, .5, 2, z1, 4.3)
    box(L, 'decke', -2.45, z0 - .45, 4.3, 2.45, z1 + .45, 4.62, 'slab')
    for x in (-2.15, 2.15):                              # the parapet of the platform with firing slits
        for k in range(3): box(L, 'zinne', x - .17, z0 - .15 + k * 1.52, 4.6, x + .17, z0 - .15 + k * 1.52 + 1.24, 5.7)
        box(L, 'kappe', x - .2, z0 - .3, 5.68, x + .2, z1 + .3, 5.82, 'metalp')
    for z in (z0 + .02, z1 - .02): box(L, 'bruest', -2, z - .17, 4.6, 2, z + .17, 5.7); box(L, 'kappe', -2.1, z - .2, 5.68, 2.1, z + .2, 5.82, 'metalp')
    for a, b in ((-1.9, z0 + .2), (1.9, z0 + .2), (-1.9, z1 - .2), (1.9, z1 - .2)): bar(L, 'pfosten', (a, b, 5.7), (a, b, 7.35), .07)
    o = box(L, 'dach', -2.7, z0 - .6, 7.35, 2.7, z1 + .6, 7.47, 'metalp', bevel=.02)
    for k in range(18): bar(L, 'rippe', (-2.7, z0 - .5 + k * .305, 7.49), (2.7, z0 - .5 + k * .305, 7.49), .045, n=6)
    for h in (1.55, 2.9): box(L, 'schlitz', 1.97, m - .95, h, 2.06, m + .95, h + .42, 'tint', BLACK, 0); box(L, 'sturz', 1.95, m - 1.15, h + .42, 2.2, m + 1.15, h + .58)
    for zz in (z0 - .02, z1 + .02): box(L, 'schlitz', -.9, zz - .04, 2.9, .9, zz + .04, 3.3, 'tint', BLACK, 0)
    box(L, 'tuer', -1.9, zi - .05, .55, -.75, zi + .05, 2.65, 'metalp.003' if 'metalp.003' in M else 'metalp'); box(L, 'stufe', -2.1, zi - .5, 0, -.6, zi + .5, .32, 'slab')
    for k in range(7):                                   # black and yellow at the height of a bumper
        box(L, 'warn', 2.3, z0 - .1 + k * .6, .08, 2.34, z0 - .1 + k * .6 + .32, .48, 'tint', (.55, .38, .05), 0)
    bar(L, 'mast', (1.7, m, 7.4), (1.7, m, 8.5), .05); box(L, 'strahler', 1.55, m - .45, 8.3, 1.95, m + .45, 8.75, 'metalp'); box(L, 'glas', 1.95, m - .38, 8.36, 1.98, m + .38, 8.69, 'tint', (.9, .86, .7), 0)
    # sandbags on the platform
    for k in range(8): box(L, 'sack', 1.3, z0 + .25 + k * .44, 4.62, 1.85, z0 + .66 + k * .44, 4.9, 'tint', (.30, .26, .18), .1)
    for k in range(7): box(L, 'sack', 1.35, z0 + .45 + k * .44, 4.9, 1.8, z0 + .86 + k * .44, 5.15, 'tint', (.27, .235, .165), .1)
    # the steel doors, folded back against the wall outside
    d0, d1 = (z0 - .2, z1 + .1) if s < 0 else (z0 - .1, z1 + .2); T = 'tor_' + L
    w = 5.0; a, b_ = (zi - .3, zi - .12) if s < 0 else (zi + .12, zi + .3)
    lx = 2.45; box(T, 'blatt', lx, a, .25, lx + w, b_, 4.1, 'metalp.005' if 'metalp.005' in M else 'metalp')
    for h in (.3, 2.1, 3.9): box(T, 'riegel', lx, a - .06, h, lx + w, b_ + .06, h + .16, 'metalp')
    for k in range(6): box(T, 'strebe', lx + k * (w - .12) / 5, a - .05, .25, lx + k * (w - .12) / 5 + .12, b_ + .05, 4.1, 'metalp')
    bar(T, 'kreuz', (lx + .1, b_ + .05, .4), (lx + w - .1, b_ + .05, 2.05), .045); bar(T, 'kreuz', (lx + .1, b_ + .05, 3.9), (lx + w - .1, b_ + .05, 2.2), .045)
    for h in (.8, 3.4): bar(T, 'angel', (lx - .15, (a + b_) / 2, h - .25), (lx - .15, (a + b_) / 2, h + .25), .13)
B = 'bruecke'                                            # the bridge: two girders, a plank walk, the name on the outside
for x in (-.75, .75):
    box(B, 'gurt', x - .09, -5.7, 4.72, x + .09, 5.7, 4.9, 'metalp'); box(B, 'gurt', x - .09, -5.7, 5.62, x + .09, 5.7, 5.76, 'metalp')
    for k in range(13): z = -5.6 + k * 11.2 / 12; bar(B, 'pfosten', (x, z, 4.8), (x, z, 5.7), .05)
    for k in range(12): z = -5.6 + k * 11.2 / 12; e = z + 11.2 / 12; bar(B, 'strebe', (x, z if k % 2 else e, 4.85), (x, e if k % 2 else z, 5.65), .035)
for k in range(40): box(B, 'bohle', -.72, -5.66 + k * .283, 4.9, .72, -5.66 + k * .283 + .25, 4.96, 'plank', bevel=0)
box(B, 'schild', .9, -4.9, 4.55, 1.0, 4.9, 6.25, 'tint', GREY, .02); box(B, 'rahmen', .86, -5.0, 4.47, 1.04, 5.0, 4.57, 'metalp'); box(B, 'rahmen', .86, -5.0, 6.23, 1.04, 5.0, 6.33, 'metalp')
text(B, 'BASTION HALDEN', 1.03, 0, 5.62, 1.02, WHITE); text(B, 'ONE LINE.  ONE AT A TIME.', 1.03, 0, 4.86, .40, WHITE)
for z in (-3.2, 3.2): bar(B, 'arm', (1.0, z, 6.3), (1.9, z, 6.75), .035); box(B, 'lampe', 1.65, z - .22, 6.55, 2.05, z + .22, 6.75, 'metalp')
for i, (z, up) in enumerate(((-4.7, True), (4.7, False))):      # the barriers: one is always up
    S = 'schranke%d' % (i + 1); d = 1 if z < 0 else -1
    box(S, 'kasten', 3.3, z - .28, 0, 3.9, z + .28, 1.15, 'tint', DARK, .04); box(S, 'gewicht', 3.35, z - d * .95, .75, 3.85, z - d * .35, 1.2, 'metalp')
    n = 9; L = 4.4
    for k in range(n):
        t0, t1 = k * L / n, (k + 1) * L / n; c = math.radians(74 if up else 1.5); p = lambda t: (3.6, z + d * t * math.cos(c), 1.02 + t * math.sin(c))
        bar(S, 'baum', p(t0), p(t1), .065, 'tint', RED if k % 2 == 0 else WHITE)
box('linie', 'strich', 4.9, -5.2, 0, 5.15, 5.2, .012, 'tint', (.66, .65, .6), 0)
bpy.ops.wm.save_as_mainfile(filepath=OUT); print('saved', OUT, len(bpy.data.objects))
