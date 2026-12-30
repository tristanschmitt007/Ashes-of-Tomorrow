"""Roof sprites for building footprints: python art_roofs.py <type>_<w>x<h> ...  (types: gable_rust, gable_tile, flat_concrete)
Writes assets/roofs/<name>.png and assets/roofs/manifest.json {name: {anchor:[px,py], size:[w,h]}}.
anchor = pixel of the footprint's (0,0) tile corner at z=0 (game coords, projection of docs/ART_SPEC.md)."""
import bpy, bmesh, sys, os, math, json
from mathutils import Vector
from PIL import Image
PX = 67.882; SS = 2; Z0 = 2.56
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'roofs')
os.makedirs(OUT, exist_ok=True)

def rgb(h):
    h = h.lstrip('#'); c = [int(h[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c] + [1]

def mat_nodes(name):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N = nt.nodes; L = nt.links
    bsdf = N['Principled BSDF']; tc = N.new('ShaderNodeTexCoord')
    return m, nt, N, L, bsdf, tc

def ramp(N, cols):
    r = N.new('ShaderNodeValToRGB'); el = r.color_ramp.elements
    while len(el) < len(cols): el.new(.5)
    for e, (p, c) in zip(el, cols): e.position = p; e.color = rgb(c)
    return r

def m_rust(seed):
    m, nt, N, L, b, tc = mat_nodes('rust')
    mp = N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value = (seed * 3.1, seed * 1.7, 0); L.new(tc.outputs['UV'], mp.inputs[0])
    wave = N.new('ShaderNodeTexWave'); wave.inputs['Scale'].default_value = 2.6; wave.inputs['Distortion'].default_value = .15; L.new(mp.outputs[0], wave.inputs[0])
    br = N.new('ShaderNodeTexBrick'); br.inputs['Scale'].default_value = 1; br.inputs['Brick Width'].default_value = .95; br.inputs['Row Height'].default_value = 1.9
    br.inputs['Mortar Size'].default_value = .012; br.inputs['Color1'].default_value = (.35, .35, .35, 1); br.inputs['Color2'].default_value = (1, 1, 1, 1); br.inputs['Mortar'].default_value = (0, 0, 0, 1)
    L.new(mp.outputs[0], br.inputs[0])
    n1 = N.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 1.6; n1.inputs['Detail'].default_value = 9; n1.inputs['Roughness'].default_value = .68; L.new(mp.outputs[0], n1.inputs[0])
    n2 = N.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 9; n2.inputs['Detail'].default_value = 5; L.new(mp.outputs[0], n2.inputs[0])
    mixf = N.new('ShaderNodeMath'); mixf.operation = 'ADD'; L.new(n1.outputs['Fac'], mixf.inputs[0])
    sc = N.new('ShaderNodeMath'); sc.operation = 'MULTIPLY'; sc.inputs[1].default_value = .22; L.new(br.outputs['Color'], sc.inputs[0]); L.new(sc.outputs[0], mixf.inputs[1])
    r = ramp(N, [(.36, '#3d4a47'), (.47, '#56605a'), (.53, '#5a3620'), (.62, '#7b4320'), (.74, '#93562a'), (.9, '#3a2416')]); L.new(mixf.outputs[0], r.inputs[0])
    d = N.new('ShaderNodeMixRGB'); d.blend_type = 'MULTIPLY'; d.inputs[0].default_value = .55; L.new(r.outputs[0], d.inputs[1])
    r2 = ramp(N, [(.3, '#4a4038'), (.7, '#ffffff')]); L.new(n2.outputs['Fac'], r2.inputs[0]); L.new(r2.outputs[0], d.inputs[2])
    d2 = N.new('ShaderNodeMixRGB'); d2.blend_type = 'MULTIPLY'; d2.inputs[0].default_value = 1; L.new(d.outputs[0], d2.inputs[1]); L.new(br.outputs['Fac'], N.new('ShaderNodeInvert').inputs[1])
    inv = [n for n in N if n.type == 'INVERT'][0]; L.new(inv.outputs[0], d2.inputs[2])
    L.new(d2.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .78; b.inputs['Metallic'].default_value = .25
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .9; bump.inputs['Distance'].default_value = .035; L.new(wave.outputs['Fac'], bump.inputs['Height']); L.new(bump.outputs[0], b.inputs['Normal'])
    return m

def m_tile(seed):
    m, nt, N, L, b, tc = mat_nodes('tile')
    mp = N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value = (seed * 2.3, seed * .9, 0); L.new(tc.outputs['UV'], mp.inputs[0])
    br = N.new('ShaderNodeTexBrick'); br.inputs['Scale'].default_value = 1; br.inputs['Brick Width'].default_value = .24; br.inputs['Row Height'].default_value = .2
    br.inputs['Mortar Size'].default_value = .014; br.inputs['Mortar Smooth'].default_value = .6; br.inputs['Bias'].default_value = -.1
    br.inputs['Color1'].default_value = rgb('#6b3324'); br.inputs['Color2'].default_value = rgb('#4a261c'); br.inputs['Mortar'].default_value = rgb('#1c1512')
    L.new(mp.outputs[0], br.inputs[0])
    n1 = N.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 1.3; n1.inputs['Detail'].default_value = 8; n1.inputs['Roughness'].default_value = .7; L.new(mp.outputs[0], n1.inputs[0])
    r = ramp(N, [(.4, '#ffffff'), (.58, '#7d7a5e'), (.75, '#3b4a2c')]); L.new(n1.outputs['Fac'], r.inputs[0])
    d = N.new('ShaderNodeMixRGB'); d.blend_type = 'MULTIPLY'; d.inputs[0].default_value = .85; L.new(br.outputs['Color'], d.inputs[1]); L.new(r.outputs[0], d.inputs[2])
    L.new(d.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .9
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = 1; bump.inputs['Distance'].default_value = .05; bump.invert = True; L.new(br.outputs['Fac'], bump.inputs['Height']); L.new(bump.outputs[0], b.inputs['Normal'])
    return m

def m_noise(name, cols, scale=2.2, rough=.92, seed=0):
    m, nt, N, L, b, tc = mat_nodes(name)
    mp = N.new('ShaderNodeMapping'); mp.inputs['Location'].default_value = (seed * 1.3, seed * 2.9, seed); L.new(tc.outputs['Object'], mp.inputs[0])
    n1 = N.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = scale; n1.inputs['Detail'].default_value = 10; n1.inputs['Roughness'].default_value = .7; L.new(mp.outputs[0], n1.inputs[0])
    r = ramp(N, cols); L.new(n1.outputs['Fac'], r.inputs[0]); L.new(r.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = rough
    bump = N.new('ShaderNodeBump'); bump.inputs['Strength'].default_value = .5; bump.inputs['Distance'].default_value = .03; L.new(n1.outputs['Fac'], bump.inputs['Height']); L.new(bump.outputs[0], b.inputs['Normal'])
    return m

def quad(bm, uvl, pts, uvs, mi):
    vs = [bm.verts.new(p) for p in pts]; f = bm.faces.new(vs); f.material_index = mi
    for l, uv in zip(f.loops, uvs): l[uvl].uv = uv
    return f

def build(kind, w, h):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; seed = (w * 7 + h * 13) % 17
    me = bpy.data.meshes.new('roof'); ob = bpy.data.objects.new('roof', me); sc.collection.objects.link(ob)
    bm = bmesh.new(); uvl = bm.loops.layers.uv.new('UV')
    o = .28
    # game coords (gx, gy) -> blender (gx, -gy)
    def P(gx, gy, z): return Vector((gx, -gy, z))
    x0, x1, y0, y1 = -o, w + o, -o, h + o
    if kind.startswith('gable'):
        me.materials.append(m_rust(seed) if kind == 'gable_rust' else m_tile(seed)); me.materials.append(m_noise('wood', [(.3, '#2e2118'), (.55, '#4c3626'), (.8, '#6a4d33')], 5, seed=seed))
        along_x = w >= h
        half = (h if along_x else w) / 2 + o; rise = half * .62; zr = Z0 + rise; sl = math.hypot(half, rise); th = .09
        if along_x:
            ym = h / 2
            A = [(P(x0, y0, Z0), P(x1, y0, Z0), P(x1, ym, zr), P(x0, ym, zr)), (P(x1, y1, Z0), P(x0, y1, Z0), P(x0, ym, zr), P(x1, ym, zr))]
            ln = x1 - x0
            for i, q in enumerate(A): quad(bm, uvl, q, [(0 + i * 3.3, 0), (ln + i * 3.3, 0), (ln + i * 3.3, sl), (0 + i * 3.3, sl)], 0)
            for xx, s in ((x0 + .12, -1), (x1 - .12, 1)):
                pts = [P(xx, y0 + .15, Z0 - .02), P(xx, y1 - .15, Z0 - .02), P(xx, ym, zr - .1)]
                if s < 0: pts.reverse()
                quad(bm, uvl, pts, [(0, 0), (1, 0), (.5, 1)], 1)
            # fascia under eaves
            for yy in (y0, y1):
                quad(bm, uvl, [P(x0, yy, Z0), P(x0, yy, Z0 - th), P(x1, yy, Z0 - th), P(x1, yy, Z0)][::(1 if yy == y1 else -1)], [(0, 0), (0, .1), (ln, .1), (ln, 0)], 1)
        else:
            xm = w / 2
            A = [(P(x0, y1, Z0), P(x0, y0, Z0), P(xm, y0, zr), P(xm, y1, zr)), (P(x1, y0, Z0), P(x1, y1, Z0), P(xm, y1, zr), P(xm, y0, zr))]
            ln = y1 - y0
            for i, q in enumerate(A): quad(bm, uvl, q, [(0 + i * 3.3, 0), (ln + i * 3.3, 0), (ln + i * 3.3, sl), (0 + i * 3.3, sl)], 0)
            for yy, s in ((y0 + .12, -1), (y1 - .12, 1)):
                pts = [P(x0 + .15, yy, Z0 - .02), P(x1 - .15, yy, Z0 - .02), P(xm, yy, zr - .1)]
                if s > 0: pts.reverse()
                quad(bm, uvl, pts, [(0, 0), (1, 0), (.5, 1)], 1)
            for xx in (x0, x1):
                quad(bm, uvl, [P(xx, y0, Z0), P(xx, y0, Z0 - th), P(xx, y1, Z0 - th), P(xx, y1, Z0)][::(1 if xx == x0 else -1)], [(0, 0), (0, .1), (ln, .1), (ln, 0)], 1)
        top = zr
    else:
        me.materials.append(m_noise('conc', [(.25, '#4b4a45'), (.5, '#6c6a62'), (.7, '#7f7c72'), (.9, '#3d3a33')], 1.8, seed=seed))
        me.materials.append(m_noise('tar', [(.3, '#1d1c1b'), (.6, '#2f2d2a'), (.85, '#44403a')], 3.5, seed=seed))
        x0, x1, y0, y1 = -.16, w + .16, -.16, h + .16; zt = Z0 + .32; pw = .22
        quad(bm, uvl, [P(x0 + pw, y0 + pw, Z0 + .1), P(x1 - pw, y0 + pw, Z0 + .1), P(x1 - pw, y1 - pw, Z0 + .1), P(x0 + pw, y1 - pw, Z0 + .1)][::-1], [(0, 0)] * 4, 1)
        def boxq(ax0, ay0, ax1, ay1, za, zb):
            c = [P(ax0, ay0, 0), P(ax1, ay0, 0), P(ax1, ay1, 0), P(ax0, ay1, 0)]
            lo = [v + Vector((0, 0, za)) for v in c]; hi = [v + Vector((0, 0, zb)) for v in c]
            quad(bm, uvl, hi[::-1], [(0, 0)] * 4, 0)
            for i in range(4):
                j = (i + 1) % 4; quad(bm, uvl, [lo[j], lo[i], hi[i], hi[j]], [(0, 0)] * 4, 0)
        boxq(x0, y0, x1, y0 + pw, Z0 - .1, zt); boxq(x0, y1 - pw, x1, y1, Z0 - .1, zt); boxq(x0, y0 + pw, x0 + pw, y1 - pw, Z0 - .1, zt); boxq(x1 - pw, y0 + pw, x1, y1 - pw, Z0 - .1, zt)
        top = zt
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    # screen bounds
    pts = [(v.co.x, -v.co.y, v.co.z) for v in me.vertices]
    sx = [(x - y) * 48 for x, y, z in pts]; sy = [(x + y) * 24 - z * 58.79 for x, y, z in pts]
    L_, R_, T_, B_ = math.floor(min(sx)) - 3, math.ceil(max(sx)) + 3, math.floor(min(sy)) - 3, math.ceil(max(sy)) + 3
    W, H = R_ - L_, B_ - T_
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = True; sc.cycles.device = 'CPU'
    sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.resolution_x = W * SS; sc.render.resolution_y = H * SS; sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam
    cd.type = 'ORTHO'; cd.sensor_fit = 'HORIZONTAL'; cd.ortho_scale = W / PX; cd.clip_end = 300
    cam.rotation_euler = (math.radians(60), 0, math.radians(45)); Rm = cam.rotation_euler.to_matrix()
    up, back, right = Rm @ Vector((0, 1, 0)), Rm @ Vector((0, 0, 1)), Rm @ Vector((1, 0, 0))
    cxs, cys = (L_ + R_) / 2, (T_ + B_) / 2
    cam.location = right * (cxs / PX) + up * (-cys / PX) + back * 100
    def sun(d, e, col, ang):
        ld = bpy.data.lights.new('s', 'SUN'); ld.energy = e; ld.color = col; ld.angle = math.radians(ang)
        lo = bpy.data.objects.new('s', ld); sc.collection.objects.link(lo); lo.rotation_euler = Vector(d).normalized().to_track_quat('Z', 'Y').to_euler()
    sun((-.64, -.27, .72), 3.0, (1, .95, .86), 12); sun((.85, -.45, .35), .7, (.8, .86, 1), 50)
    wd = bpy.data.worlds.new('w'); sc.world = wd; wd.use_nodes = True; wd.node_tree.nodes['Background'].inputs[1].default_value = .45
    name = '%s_%dx%d' % (kind, w, h); tmp = '/tmp/roof_%s.png' % name
    sc.render.filepath = tmp; bpy.ops.render.render(write_still=True)
    im = Image.open(tmp).convert('RGBA'); im.save(os.path.join(OUT, name + '.png'))        # kept at SS: high resolution art
    return name, {'anchor': [-L_, -T_], 'size': [w, h], 's': SS}

import fcntl
mp = os.path.join(OUT, 'manifest.json')
for a in sys.argv[1:]:
    kind, dims = a.rsplit('_', 1); w, h = [int(v) for v in dims.split('x')]
    n, e = build(kind, w, h); print('roof', n, e, flush=True)
    with open(mp + '.lock', 'w') as lk:                      # several render jobs write this manifest at the same time
        fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)) if os.path.exists(mp) else {}
        man[n] = e; json.dump(man, open(mp, 'w'), indent=1)
