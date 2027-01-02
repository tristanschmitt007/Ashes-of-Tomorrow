"""The flags of the outposts that change hands: eight sides, eight pictures of one wave each, seen by the camera of the figures: assets/props/op_flags.webp (rows: SIDES, columns: the wave). The staff is the left edge, its top
18 px below the upper edge of a cell; scripts/world/ext/front.gd hangs them on the piece op_pole (tools/art_outposts.py).
Run: ~/tools/venv/bin/python tools/art_flags.py [--draft]      -> assets/props/op_flags.webp and /tmp/flags.jpg; --emblems only the cloths"""
import sys, os, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import numpy as np
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); DRAFT = '--draft' in sys.argv
SIDES = ['directorate', 'free_cities', 'children_of_ash', 'archive', 'scrap_kings', 'roots', 'raiders', 'brutes']; W, H, K = 660, 420, 3; N = 8; CELL = (168, 168); S = 1 if DRAFT else 2
WHITE, GOLD, RED, INK = (206, 200, 182), (196, 152, 52), (168, 52, 36), (24, 22, 20)
def P(pts, cx, cy, s): return [((cx + x * s) * K, (cy + y * s) * K) for x, y in pts]
def cloth(side):
    """the cloth flat on a table, K times too large"""
    base = {'directorate': (38, 50, 70), 'free_cities': (38, 92, 80), 'children_of_ash': (88, 30, 27), 'archive': (200, 192, 168), 'scrap_kings': (146, 84, 34), 'roots': (52, 84, 46), 'raiders': (34, 31, 29), 'brutes': (112, 98, 66)}[side]
    im = Image.new('RGB', (W * K, H * K), base); d = ImageDraw.Draw(im); R = lambda a, b, c, e, col: d.rectangle([a * K, b * K, c * K, e * K], fill=col); O = lambda x, y, r, col=None, line=None, w=1: d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=col, outline=line, width=w * K); G = lambda pts, col: d.polygon(pts, fill=col); cx, cy = 320, 205
    if side == 'directorate':
        R(18, 18, W - 18, 26, WHITE); R(18, H - 26, W - 18, H - 18, WHITE); R(W - 26, 18, W - 18, H - 18, WHITE); R(18, 18, 26, H - 18, WHITE); O(cx, cy - 20, 118, None, WHITE, 16); [R(cx + x - 15, cy - 98 + abs(x) * .22, cx + x + 15, cy + 58 - abs(x) * .22, WHITE) for x in (-52, 0, 52)]; R(70, 334, W - 70, 352, RED)
    elif side == 'free_cities':
        R(0, 0, W, 92, GOLD); R(0, 102, W, 112, WHITE); O(cx, 262, 104, GOLD); R(cx - 130, 292, cx + 130, 400, base); [R(cx + x, 292 - h, cx + x + w, 292, INK) for x, h, w in ((-78, 62, 40), (-30, 104, 42), (20, 78, 52))]; [R(cx + x + 9 + 15 * i, 292 - h + 12 + 20 * j, cx + x + 16 + 15 * i, 292 - h + 22 + 20 * j, GOLD) for x, h, n in ((-78, 62, 2), (-30, 104, 4), (20, 78, 3)) for i in range(2) for j in range(n)]
        d.line([((cx - 150 + 6 * i) * K, (322 + 9 * math.sin(i * .28)) * K) for i in range(51)], fill=WHITE, width=12 * K)
    elif side == 'children_of_ash':
        O(cx, cy, 142, INK); O(cx, cy, 142, None, WHITE, 12); fl = lambda k, col: G(P([(0, -1.0), (.20, -.42), (.46, -.62), (.52, -.05), (.80, -.28), (.66, .45), (.28, .80), (-.28, .80), (-.66, .45), (-.80, -.30), (-.50, -.05), (-.42, -.58), (-.16, -.38)], cx, cy + 12 + 26 * (1 - k), 118 * k), col); fl(1.0, (176, 58, 30)); fl(.62, (214, 112, 40)); fl(.32, (230, 178, 84)); [d.line([((500 + 120 * t / 20) * K, (150 + 46 * j + 10 * math.sin(t * .5 + j)) * K) for t in range(21)], fill=WHITE, width=9 * K) for j in range(3)]
    elif side == 'archive':
        T = (38, 92, 88); R(0, 0, 70, H, T); R(82, 0, 92, H, T); cx = 372
        for s in (-1, 1): G(P([(0, -.34), (s * .35, -.55), (s * 1.0, -.46), (s * 1.0, .46), (s * .35, .38), (0, .58)], cx, cy, 150), T); G(P([(s * .05, -.27), (s * .36, -.45), (s * .92, -.38), (s * .92, .36), (s * .36, .28), (s * .05, .44)], cx, cy, 150), base); [d.line(P([(s * .16, -.20 + .16 * j), (s * .40, -.28 + .16 * j), (s * .82, -.23 + .16 * j)], cx, cy, 150), fill=T, width=6 * K) for j in range(4)]
        d.line(P([(0, -.34), (0, .58)], cx, cy, 150), fill=T, width=9 * K)
    elif side == 'scrap_kings':
        Y = (214, 172, 62); c2 = (cx, 262); n = 12
        G([((c2[0] + math.cos(a) * r) * K, (c2[1] + math.sin(a) * r) * K) for i in range(n) for a, r in ((2 * math.pi * (i + .00) / n, 84), (2 * math.pi * (i + .14) / n, 108), (2 * math.pi * (i + .42) / n, 108), (2 * math.pi * (i + .56) / n, 84))], INK); O(*c2, 46, base); [R(c2[0] - 6 if k else c2[0] - 46, c2[1] - 46 if k else c2[1] - 6, c2[0] + 6 if k else c2[0] + 46, c2[1] + 46 if k else c2[1] + 6, INK) for k in (0, 1)]; O(*c2, 15, INK)
        G(P([(-1, .5), (-1.12, -.45), (-.55, .02), (0, -.75), (.55, .02), (1.12, -.45), (1, .5)], cx, 108, 118), Y); [O(cx + x * 118, 108 + y * 118, 13, Y) for x, y in ((-1.12, -.50), (0, -.80), (1.12, -.50))]; R(cx - 118, 150, cx + 118, 166, INK); [R(0, y, W, y + 10, INK) for y in (378, 400)]
    elif side == 'roots':
        C = (196, 180, 120); random.seed(4); O(cx, 128, 78, C); [O(cx + x, 128 + y, r, C) for x, y, r in ((-66, 22, 50), (68, 20, 52), (-30, -44, 48), (36, -42, 50))]; G(P([(-.16, 0), (.16, 0), (.13, .8), (-.13, .8)], cx, 180, 100), C); R(70, 262, W - 70, 270, C)
        def root(x, y, a, w, n):
            if n == 0: return
            l = 34 * (.82 + .3 * random.random()); x2, y2 = x + math.sin(a) * l * 1.25, y + math.cos(a) * l * .74; d.line([(x * K, y * K), (x2 * K, y2 * K)], fill=C, width=int(w * K)); O(x2, y2, w * .48, C); root(x2, y2, a + random.uniform(-.35, .35), w * .78, n - 1); random.random() < .62 and root(x2, y2, a + random.choice((-.8, .8)), w * .6, n - 2 if n > 1 else 0)
        for a in (-1.25, -.75, -.25, .25, .75, 1.25): root(cx + a * 22, 262, a, 17, 5)
    elif side == 'raiders':
        C = (182, 172, 150); O(cx, 168, 108, C); G(P([(-.62, 0), (.62, 0), (.50, .86), (-.50, .86)], cx, 222, 100), C); [O(cx + s * 44, 180, 30, base) for s in (-1, 1)]; G(P([(0, -.3), (.2, .2), (-.2, .2)], cx, 236, 70), base); [R(cx - 42 + 21 * i, 268, cx - 34 + 21 * i, 312, base) for i in range(5)]; [d.line([((cx - s * 210) * K, 92 * K), ((cx + s * 210) * K, 346 * K)], fill=(150, 48, 32), width=24 * K) for s in (-1, 1)]; d.text((470 * K, 330 * K), '', fill=C)
    else:
        C = (52, 36, 26); O(cx, 262, 92, C); [(d.line(P([(0, 0), (x * 1.0, y)], cx + x * 62, 236, 100), fill=C, width=int(w * K)), O(cx + x * 162, 236 + y * 100, w * .52, C)) for x, y, w in ((-.78, -1.05, 40), (-.28, -1.42, 42), (.22, -1.46, 42), (.66, -1.20, 38))]; d.line(P([(0, 0), (1.05, -.42)], cx + 62, 262, 100), fill=C, width=44 * K); O(cx + 167, 220, 23, C); [d.line([((78 + 22 * i) * K, 60 * K), ((72 + 22 * i) * K, 132 * K)], fill=C, width=9 * K) for i in range(4)]; d.line([(66 * K, 112 * K), (158 * K, 78 * K)], fill=C, width=9 * K)
    im = im.resize((W, H), Image.LANCZOS); rnd = np.random.default_rng(SIDES.index(side) + 3); a = np.asarray(im).astype(np.float32)
    def noise(n, sig): x = Image.fromarray((rnd.random((max(2, H // n), max(2, W // n))) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(sig)); return np.asarray(x).astype(np.float32) / 255 - .5
    weave = ((np.indices((H, W))[1] % 3 == 0) * .05 + (np.indices((H, W))[0] % 3 == 0) * .05); g = 1 + .34 * noise(90, 18) + .30 * noise(24, 4) + .26 * noise(5, 1) - weave; a *= g[..., None]; stain = np.clip(noise(70, 12) * 4.0 - .55, 0, 1)[..., None] * .55; a = a * (1 - stain) + np.array((58, 46, 32)) * stain; fade = np.clip((np.indices((H, W))[1] / W - .55) * .5, 0, .25)[..., None]; a = a * (1 - fade) + (a.mean(axis=2, keepdims=True) * .5 + 70) * fade
    al = Image.new('L', (W, H), 255); q = ImageDraw.Draw(al); random.seed(SIDES.index(side) * 7 + 1); x = W; y = 0; torn = {'raiders': 90, 'brutes': 110, 'children_of_ash': 60, 'scrap_kings': 44}.get(side, 22)        # the free end is torn, some more than others
    while y < H: h = random.uniform(8, 34); dd = random.random() ** 2 * torn; q.polygon([(W, y), (W - dd, y + h / 2), (W, y + h)], fill=0); y += h * .8
    for _ in range({'raiders': 5, 'brutes': 4, 'directorate': 1}.get(side, 2)): hx, hy, hr = random.uniform(90, W - 60), random.uniform(40, H - 40), random.uniform(5, 15); q.ellipse([hx - hr, hy - hr * .8, hx + hr, hy + hr], fill=0)
    im = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA'); im.putalpha(al); return im
TMP = '/tmp/op_flags'; os.makedirs(TMP, exist_ok=True)
for s in SIDES: cloth(s).save('%s/%s.png' % (TMP, s))
sh = Image.new('RGB', (4 * 340, 2 * 226), (70, 64, 58))
for i, s in enumerate(SIDES): t = Image.open('%s/%s.png' % (TMP, s)).resize((330, 210)); sh.paste(t, (i % 4 * 340 + 5, i // 4 * 226 + 8), t)
sh.save('/tmp/flag_cloths.jpg', quality=90)
if '--emblems' in sys.argv: raise SystemExit
import bpy
from mathutils import Vector
PX = 67.882; bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 12 if DRAFT else 40; sc.cycles.use_denoising = False; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3; sc.render.film_transparent = True; sc.render.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x, sc.render.resolution_y = CELL[0] * S, CELL[1] * S; cd = bpy.data.cameras.new('c'); cam = bpy.data.objects.new('c', cd); sc.collection.objects.link(cam); sc.camera = cam; cd.type = 'ORTHO'; cd.ortho_scale = CELL[0] / PX; cam.rotation_euler = (math.radians(60), 0, math.radians(45)); M = cam.rotation_euler.to_matrix()
# the top of the staff edge lands at (6, 18) of the cell: shift the camera so
off = M @ Vector(((CELL[0] / 2 - 6) / PX, -(CELL[1] / 2 - 18) / PX, 0)); cam.location = M @ Vector((0, 0, 30)) + off
for nm, rot, e, col in (('key', (50, 0, 135), 3.4, (1, .93, .82)), ('fill', (60, 0, -20), .9, (.75, .82, 1)), ('rim', (-55, 0, 45), 1.2, (1, .9, .8))): l = bpy.data.lights.new(nm, 'SUN'); l.energy = e; l.color = col; l.angle = .5; o = bpy.data.objects.new(nm, l); sc.collection.objects.link(o); o.rotation_euler = [math.radians(a) for a in rot]
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.32, .33, .36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .75
m = bpy.data.materials.new('cloth'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .95; ti = t.nodes.new('ShaderNodeTexImage'); t.links.new(ti.outputs['Color'], b.inputs['Base Color']); t.links.new(ti.outputs['Alpha'], b.inputs['Alpha']); b.inputs['Specular IOR Level'].default_value = .1
L, B = 2.05, 1.30; nx, nz = 60, 26; me = bpy.data.meshes.new('f'); me.from_pydata([(0, 0, 0)] * ((nx + 1) * (nz + 1)), [], [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(nz) for i in range(nx)]); uv = me.uv_layers.new(name='uv')
for p in me.polygons:
    for li in p.loop_indices: v = me.loops[li].vertex_index; uv.data[li].uv = ((v % (nx + 1)) / nx, 1 - (v // (nx + 1)) / nz)
me.materials.append(m); me.shade_smooth(); fo = bpy.data.objects.new('f', me); sc.collection.objects.link(fo)
def wave(k):
    """the cloth at step k of N: it flies to the right of the picture, ripples run along it and it sinks a little towards its free end"""
    ph = 2 * math.pi * k / N; u = Vector((1, 1, 0)).normalized(); n = Vector((1, -1, 0)).normalized()
    for j in range(nz + 1):
        for i in range(nx + 1):
            s, v = i / nx, j / nz; a = s ** .8; y = .165 * a * math.sin(6.4 * s * 1.35 - ph + v * .9) + .07 * a * math.sin(6.3 * s * 2.6 - 2 * ph + v * 2.1 + 1); dz = -.20 * s ** 1.6 + .05 * a * math.sin(6.3 * s - ph + .8) - v * B + .03 * a * math.sin(9 * v + ph); c = u * (L * s * (.965 - .03 * a * math.cos(ph + 2 * s))) + n * y + Vector((0, 0, dz)); me.vertices[j * (nx + 1) + i].co = c
    me.update()
out = Image.new('RGBA', (CELL[0] * S * N, CELL[1] * S * len(SIDES)), (0, 0, 0, 0))
for r, s in enumerate(SIDES):
    ti.image = bpy.data.images.load('%s/%s.png' % (TMP, s), check_existing=False)
    for k in range(N if not DRAFT else 2): wave(k * (1 if not DRAFT else 3)); sc.render.filepath = TMP + '/r.png'; bpy.ops.render.render(write_still=True); out.paste(Image.open(TMP + '/r.png').convert('RGBA'), (k * CELL[0] * S, r * CELL[1] * S))
    print('FLAG', s, flush=True)
if not DRAFT: out.save(os.path.join(ROOT, 'assets', 'props', 'op_flags.webp'), 'WEBP', quality=92, method=5)
q = Image.new('RGB', out.size, (70, 64, 58)); q.paste(out, (0, 0), out); q = q.crop((0, 0, CELL[0] * S * (2 if DRAFT else N), q.height)); q.save('/tmp/flags.jpg', quality=90)
