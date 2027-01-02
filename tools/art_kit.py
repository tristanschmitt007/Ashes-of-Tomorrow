"""Renders Tristan's city kit (Afterlight, Parkline, Lifeline: .blend files made from his zips) to sprites, with the camera and the
suns of tools/art_tripo_props.py. One Blender session per file, many layers: a car park has thirty of them and its textures
take longer to load than a car takes to render.
usage: python -I tools/art_kit.py <file.blend[,more.blend]> <out dir> <jobs.json> [--threads 2] [--samples 24]
jobs: [{"out": name, "show": ["boden", ..] (layer names, [] = everything), "s": 2, "rest": "shadow" | "gone", "paint": "blau",
        "clips": [[x0, z0, x1, z1, h0, h1], ..] (metres from the origin: only what lies in one of these boxes), "low": metres (nothing above this height is needed),
        "alone": 1 (with clips: what is cut off throws no shadow), "cap": 1 (with clips: cuts are closed),
        "glow": {"glass": [r, g, b, strength, share]} (only the light these materials give, all else dark: a second picture for the night, tools/kit_glow.py),
        "yaw": degrees (the whole thing turned about its origin: figures, tools/art_weltkauf_fig.py), "half": [c, 1 | -1] (with clips: only what lies on this side of x + z = c), "fit": [a, b, length, "x" | "z", line] (with clips), "samples": n}]
"rest" is what happens to the layers not shown: "shadow" = unseen, but they keep casting their shadow, so that the single
sprites of a ground floor fit together; "gone" = as if they were not there (the roof of an open house).
Every job writes <out>.png, cropped to what is in it, and <out>.json {anchor: [px, px] (the ORIGIN of the piece, may lie outside
the picture), s, box: [x0, z0, x1, z1], h}. A picture that is there already is not made again. tools/kit.py puts them into the game."""
import bpy, bmesh, sys, os, math, json, time
from mathutils import Vector
A = sys.argv[1:]; SRC, OUT, JOBS = os.path.abspath(A[0].split(',')[0]), os.path.abspath(A[1]), json.load(open(A[2])); PX = 67.882
arg = lambda k, d: A[A.index(k) + 1] if k in A else d
BAND = 9e6                                              # pixels rendered at once: the denoiser holds a dozen floats for each
JOBS = [j for j in JOBS if not os.path.exists(os.path.join(OUT, j['out'] + '.png'))]
if not JOBS: print('nothing to do'); sys.exit()
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
for src in A[0].split(','):                             # several files with the same origin: a glasshouse, its roof and what grows on it
    with bpy.data.libraries.load(os.path.abspath(src)) as (a, b): b.objects = a.objects; b.materials = [m for m in a.materials if m.startswith(('chalk_', 'brick_'))]
    for o in b.objects:
        if o.type == 'MESH' and len(o.data.vertices): sc.collection.objects.link(o)
T = os.path.join(os.path.dirname(SRC), 'texturen')
for im in bpy.data.images:
    if im.source == 'FILE': im.filepath = os.path.join(T, os.path.basename(im.filepath.replace('\\', '/'))); im.reload(); assert im.size[0] > 0, im.filepath
OBJ = [o for o in bpy.data.objects if o.type == 'MESH' and o.name in sc.collection.objects]
lay = lambda o: o.name.split(':')[0]
sc.render.engine = 'CYCLES'; c = sc.cycles; c.samples = int(arg('--samples', 24)); c.use_denoising = True; c.device = 'CPU'; c.transparent_max_bounces = 12
r = sc.render; r.threads_mode = 'FIXED'; r.threads = int(arg('--threads', 2)); r.film_transparent = True; sc.view_settings.view_transform = 'Standard'; r.use_persistent_data = True
r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'; r.image_settings.compression = 15
cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam; cd.type = 'ORTHO'; cd.sensor_fit = 'HORIZONTAL'; cd.clip_end = 900
cam.rotation_euler = (math.radians(60), 0, math.radians(45)); R = cam.rotation_euler.to_matrix()
for dv, e, col, ang in (((-.64, -.27, .72), 3.2, (1, .95, .86), 14), ((.85, -.45, .35), .8, (.8, .86, 1), 50)):
    l = bpy.data.lights.new('s', 'SUN'); l.energy = e; l.color = col; l.angle = math.radians(ang); o = bpy.data.objects.new('s', l); sc.collection.objects.link(o); o.rotation_euler = Vector(dv).normalized().to_track_quat('Z', 'Y').to_euler()
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; g = w.node_tree.nodes['Background']; g.inputs[0].default_value = (.32, .33, .36, 1); g.inputs[1].default_value = .55
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
SUNS = [(o.data, o.data.energy) for o in bpy.data.objects if o.type == 'LIGHT']
def glow(G):
    """windows with a lamp behind them: every pane by itself, a share of them, some brighter than others. None = daylight again."""
    for l, e in SUNS: l.energy = 0 if G else e
    g.inputs[1].default_value = 0 if G else .55
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        N, L = m.node_tree.nodes, m.node_tree.links; out = next((n for n in N if n.type == 'OUTPUT_MATERIAL'), None); k = m.name.split('.')[0]
        if out is None or not out.inputs[0].links: continue
        if 'day' not in m: m['day'] = out.inputs[0].links[0].from_node.name
        if not G or k not in G: L.new(N[m['day']].outputs[0], out.inputs[0]); continue
        r_, g_, b_, st, share = G[k]; ge = N.new('ShaderNodeNewGeometry'); ra = N.new('ShaderNodeMapRange'); em = N.new('ShaderNodeEmission')
        ra.inputs[1].default_value = 1 - share; ra.inputs[2].default_value = 1; ra.inputs[3].default_value = .45 * st; ra.inputs[4].default_value = st; ra.clamp = False
        cut = N.new('ShaderNodeMath'); cut.operation = 'GREATER_THAN'; cut.inputs[1].default_value = 1 - share; mu = N.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'
        L.new(ge.outputs['Random Per Island'], ra.inputs[0]); L.new(ge.outputs['Random Per Island'], cut.inputs[0]); L.new(ra.outputs[0], mu.inputs[0]); L.new(cut.outputs[0], mu.inputs[1])
        em.inputs[0].default_value = (r_, g_, b_, 1); L.new(mu.outputs[0], em.inputs[1]); L.new(em.outputs[0], out.inputs[0])
CO = {}
for o in OBJ:
    n = len(o.data.vertices); v = np.empty(n * 3, np.float32); o.data.vertices.foreach_get('co', v); CO[o.name] = v.reshape(-1, 3)
for J in JOBS:
    glow(J.get('glow')); t0 = time.time(); c.samples = int(J.get('samples', arg('--samples', 24))); S = float(J.get('s', 2)); show = J.get('show') or []; low = J.get('low'); cut = []
    for o in OBJ:
        on = not lay(o).startswith('decke') and (not show or lay(o) in show)
        o.visible_camera = on; o.hide_render = not on and J.get('rest', 'shadow') == 'gone'
        if o.get('farbe'): o.data.materials[0] = bpy.data.materials['%s_%s' % (o['farbe'], J.get('paint', 'original'))]
    seen = [o for o in OBJ if o.visible_camera]
    if not seen: print('  ! nothing in', J['out'], show); continue
    if J.get('clips'):                                   # what stands in front of the room of an open house: copies, the files stay whole
        for o in seen:
            for x0, z0, x1, z1, h0, h1 in J['clips']:
                m = o.data.copy(); bm = bmesh.new(); bm.from_mesh(m)
                for co, no in (((x0, 0, 0), (-1, 0, 0)), ((x1, 0, 0), (1, 0, 0)), ((0, -z0, 0), (0, 1, 0)), ((0, -z1, 0), (0, -1, 0)), ((0, 0, h0), (0, 0, -1)), ((0, 0, h1), (0, 0, 1))):
                    if bm.verts:
                        q = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=True)
                        if J.get('cap'):                 # (corners that only look joined are joined first, or the edge of the cut is no ring)
                            vs = [v for v in q['geom_cut'] if isinstance(v, bmesh.types.BMVert)]; bmesh.ops.remove_doubles(bm, verts=vs, dist=.0008)
                            bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary and all(abs((v.co - Vector(co)).dot(Vector(no))) < .0012 for v in e.verts)], sides=0)      # a cut through rock is rock
                if J.get('half') and bm.verts:          # only the half towards the camera (1) or away from it (-1), divided where x + z = c
                    c_, sg = J['half']; bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(c_, 0, 0), plane_no=(-sg, sg, 0), clear_outer=True)
                if J.get('fit'):                        # a section of a fence, brought to whole metres: [a, b, length, axis, line] = from a..b to 0..length along the axis, the line to .5
                    f0, f1, ln, ax, at = J['fit']
                    for vv in bm.verts:
                        if ax == 'x': vv.co.x = (vv.co.x - f0) * ln / (f1 - f0); vv.co.y = vv.co.y + at - .5
                        else: vv.co.y = -((-vv.co.y - f0) * ln / (f1 - f0)); vv.co.x = vv.co.x - at + .5
                if J.get('cap'):                        # where two pieces share a wall (the post at the corner of two fences) one of them is enough: two in one place shade each other black
                    had, two = set(), []
                    for f in bm.faces:
                        k = tuple(sorted(tuple(round(c_, 3) for c_ in v.co) for v in f.verts)); two.append(f) if k in had else had.add(k)
                    if two: bmesh.ops.delete(bm, geom=two, context='FACES')
                if bm.faces: bm.to_mesh(m); q = bpy.data.objects.new('cut', m); sc.collection.objects.link(q); cut.append(q); q.location = R @ Vector((0, 0, .004))      # a hair towards the camera: the picture is the same, and the whole piece behind it does not shade it
                bm.free()
            o.visible_camera = False                     # the whole thing still throws its shadow, unless the job says "alone" (the inside of a house without its roof)
            if J.get('alone'): o.hide_render = True
        if not cut: print('  ! nothing in the boxes of', J['out']); continue
        P = np.concatenate([np.array([v.co[:] for v in q.data.vertices], np.float32).reshape(-1, 3) for q in cut])
    else: P = np.concatenate([CO[o.name] for o in seen])
    yaw = math.radians(J.get('yaw', 0))
    if 'yaw' in J:
        for o in OBJ: o.rotation_euler[2] = yaw
        P = np.stack([P[:, 0] * math.cos(yaw) - P[:, 1] * math.sin(yaw), P[:, 0] * math.sin(yaw) + P[:, 1] * math.cos(yaw), P[:, 2]], 1)
    if low: P = P[P[:, 2] <= low]
    sx, sy = (P[:, 0] + P[:, 1]) * 48, (P[:, 0] - P[:, 1]) * 24 - P[:, 2] * 58.79
    x0, y0, x1, y1 = math.floor(sx.min()) - 4, math.floor(sy.min()) - 4, math.ceil(sx.max()) + 4, math.ceil(sy.max()) + 4
    W, H = int((x1 - x0) * S), int((y1 - y0) * S); n = max(1, math.ceil(W * H / BAND)); part = []; full = Image.new('RGBA', (W, H))
    r.resolution_x, r.resolution_y = W, H; cd.ortho_scale = max(W / S, 1) / PX
    cam.location = R @ Vector((1, 0, 0)) * ((x0 + W / S / 2) / PX) + R @ Vector((0, 1, 0)) * (-(y0 + H / S / 2) / PX) + R @ Vector((0, 0, 1)) * 400
    r.use_border = r.use_crop_to_border = n > 1
    for k in range(n):
        a, b_ = round(H * k / n), round(H * (k + 1) / n); a_, b2 = max(0, a - 24), min(H, b_ + 24)      # a margin, so that the denoiser leaves no seam
        if n > 1: r.border_min_x, r.border_max_x, r.border_min_y, r.border_max_y = 0, 1, 1 - b2 / H, 1 - a_ / H
        f = os.path.join(OUT, '_%s_%d_of_%d.png' % (J['out'], k, n)); part.append(f)      # a large picture that was broken off goes on where it stopped
        if not os.path.exists(f): r.filepath = f[:-4] + '_.png'; bpy.ops.render.render(write_still=True); os.replace(r.filepath, f); print('  ', J['out'], k + 1, 'of', n, '%.0f s' % (time.time() - t0), flush=True)
        im = Image.open(f).convert('RGBA'); full.paste(im.crop((0, a - a_, im.width, a - a_ + b_ - a)), (0, a))
    for q in cut: bpy.data.objects.remove(q)
    for f in part: os.remove(f)
    bb = full.getchannel('A').point(lambda v: 255 if v > 6 else 0).getbbox()
    if bb is None: print('  ! empty', J['out']); continue
    full = full.crop(bb); full.save(os.path.join(OUT, J['out'] + '.png'), compress_level=2)
    json.dump({'anchor': [round(-x0 * S - bb[0], 1), round(-y0 * S - bb[1], 1)], 's': S, 'box': [round(float(P[:, 0].min()), 2), round(float(-P[:, 1].max()), 2), round(float(P[:, 0].max()), 2), round(float(-P[:, 1].min()), 2)], 'h': round(float(P[:, 2].max()), 2)}, open(os.path.join(OUT, J['out'] + '.json'), 'w'))
    print('%-28s %5dx%-5d %6.0f s' % (J['out'], full.width, full.height, time.time() - t0), flush=True)
