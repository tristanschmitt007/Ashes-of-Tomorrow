"""Blender (bpy module, Cycles CPU) toolkit for the environment art: camera, light, geometry helpers, worn materials."""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix, Euler, noise as mnoise
from PIL import Image
PX, ZP = 67.882251, 58.7878
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
L_SUN = Vector((-.64, -.27, .72)).normalized()      # towards the light (blender coords): screen upper-left
K_SUN, K_AMB, K_FILL = .98, .40, .30
L_FILL = Vector((.85, -.45, .35)).normalized()
SS = max(2, int(os.environ.get('AOT_HD', '2')))
HD = int(os.environ.get('AOT_HD', '2'))    # texture pixels per logical pixel in the saved sprite (manifest key "s")
WALL = {'on': False}
TMP = f'/dev/shm/aot_env_{os.getpid()}.png'


def srgb(c):
    if isinstance(c, str):
        c = c.lstrip('#'); c = [int(c[i:i+2], 16)/255 for i in (0, 2, 4)]
    return tuple((v/12.92 if v <= .04045 else ((v+.055)/1.055)**2.4) for v in c[:3])+(1.,)


def setup(samples=28, sun=True):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; c = sc.cycles
    c.device = 'CPU'; c.samples = samples; c.use_denoising = True; c.use_adaptive_sampling = False
    c.max_bounces = 3; c.diffuse_bounces = 1; c.glossy_bounces = 2; c.transparent_max_bounces = 12; c.sample_clamp_indirect = 2
    sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.film_transparent = True; sc.render.use_persistent_data = False
    sc.render.filter_size = 1.2
    sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.render.image_settings.color_depth = '16'
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.98, 1, 1.04, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = K_AMB
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.type = 'ORTHO'; cam.rotation_euler = (math.radians(60), 0, math.radians(45)); cam.data.clip_end = 300
    if sun:
        for n, L, k, a, sh, cc in (('sun', L_SUN, K_SUN, 14, True, (1, .97, .91)), ('fill', L_FILL, K_FILL, 60, False, (.93, .97, 1))):
            d = bpy.data.lights.new(n, 'SUN'); d.energy = k*math.pi; d.angle = math.radians(a); d.color = cc; d.use_shadow = sh
            o = bpy.data.objects.new(n, d); o.rotation_euler = L.to_track_quat('Z', 'Y').to_euler(); sc.collection.objects.link(o)
    return sc


def proj(p):
    return (p[0]+p[1])*48, (p[0]-p[1])*24-p[2]*ZP


def render(bounds, sharpen=.35):
    """bounds: x0,y0,x1,y1 px relative to the origin projection. returns rgba uint8 array, anchor"""
    sc = bpy.context.scene; cam = sc.camera
    x0, y0, x1, y1 = [int(math.floor(v)) for v in bounds]; W, H = x1-x0, y1-y0
    sc.render.resolution_x, sc.render.resolution_y = W*SS, H*SS
    cam.data.ortho_scale = max(W, H)/PX
    R = Euler((math.radians(60), 0, math.radians(45))).to_matrix()
    cam.location = R@Vector(((x0+x1)/2/PX, -(y0+y1)/2/PX, 90))
    sc.render.filepath = TMP; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(TMP, check_existing=False); im.colorspace_settings.name = 'Non-Color'; im.alpha_mode = 'CHANNEL_PACKED'
    a = np.empty(W*SS*H*SS*4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
    a = a.reshape(H*SS, W*SS, 4)[::-1].astype(float)
    a[..., :3] *= a[..., 3:]
    if HD != SS: a = a.reshape(H, SS, W, SS, 4).mean((1, 3))
    if sharpen:
        from scipy.ndimage import gaussian_filter
        sg = .9 * (HD if HD == SS else 1)
        b = np.stack([gaussian_filter(a[..., i], sg) for i in range(3)], -1); bA = gaussian_filter(a[..., 3], sg)
        s = a[..., :3]+sharpen*(a[..., :3]-b/np.maximum(bA, .02)[..., None]*a[..., 3:])
        a[..., :3] = np.clip(s, 0, a[..., 3:])
    rgb = a[..., :3]/np.maximum(a[..., 3:], 1e-5)
    k = HD if HD == SS else 1
    return (np.clip(np.dstack([rgb, a[..., 3]]), 0, 1)*255+.5).astype(np.uint8), (-x0*k, -y0*k)      # anchor in texture pixels


def man_entry(anc, **kw):
    """Manifest entry: anchor in logical pixels plus "s" (texture pixels per logical pixel)."""
    k = HD if HD == SS else 1
    e = {'anchor': [round(anc[0]/k, 2), round(anc[1]/k, 2)]}; e.update(kw)
    if k > 1: e['s'] = k
    return e


def crop(a, anc, pad=1):
    ys, xs = np.where(a[..., 3] > 3)
    if not len(xs): return a, anc
    x0, x1, y0, y1 = max(xs.min()-pad, 0), xs.max()+1+pad, max(ys.min()-pad, 0), ys.max()+1+pad
    return a[y0:y1, x0:x1], (int(anc[0]-x0), int(anc[1]-y0))


# ------------------------------------------------------------------ node DSL
class NT:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
        s.out = s.t.nodes.new('ShaderNodeOutputMaterial'); s._c = {}
    def lk(s, a, inp):
        if a is None: return
        if isinstance(a, bpy.types.NodeSocket): s.t.links.new(a, inp)
        else:
            if inp.type == 'RGBA' and not isinstance(a, (int, float)) and len(a) == 3: a = (*a, 1)
            if inp.type == 'VECTOR' and hasattr(a, '__len__') and len(a) == 4: a = a[:3]
            inp.default_value = a
    def node(s, ty, ins=None, **at):
        n = s.t.nodes.new('ShaderNode'+ty)
        for k, v in at.items(): setattr(n, k, v)
        for k, v in (ins or {}).items(): s.lk(v, n.inputs[k])
        return n
    def ma(s, op, a, b=None, c=None, clamp=False):
        n = s.t.nodes.new('ShaderNodeMath'); n.operation = op; n.use_clamp = clamp
        s.lk(a, n.inputs[0]); s.lk(b, n.inputs[1]); s.lk(c, n.inputs[2]); return n.outputs[0]
    def add(s, a, b): return s.ma('ADD', a, b)
    def mul(s, a, b): return s.ma('MULTIPLY', a, b)
    def vm(s, op, a, b=None):
        n = s.t.nodes.new('ShaderNodeVectorMath'); n.operation = op
        s.lk(a, n.inputs[0]); s.lk(b, n.inputs[1])
        return n.outputs['Value'] if op in ('DOT_PRODUCT', 'LENGTH') else n.outputs[0]
    def step(s, a, lo, hi):
        n = s.t.nodes.new('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'
        s.lk(a, n.inputs[0]); n.inputs[1].default_value = lo; n.inputs[2].default_value = hi
        n.inputs[3].default_value = 0; n.inputs[4].default_value = 1; return n.outputs[0]
    def noise(s, v, scale, detail=4, rough=.55, dist=0):
        n = s.node('TexNoise', {'Vector': v, 'Scale': scale, 'Detail': detail, 'Roughness': rough, 'Distortion': dist}); return n.outputs[0]
    def mix(s, a, b, f, mode='MIX'):
        n = s.t.nodes.new('ShaderNodeMix'); n.data_type = 'RGBA'; n.blend_type = mode; n.clamp_factor = True
        for k, v in (('Factor_Float', f), ('A_Color', a), ('B_Color', b)):
            s.lk(v, [i for i in n.inputs if i.identifier == k][0])
        return [o for o in n.outputs if o.identifier == 'Result_Color'][0]
    def ramp(s, f, stops):
        n = s.t.nodes.new('ShaderNodeValToRGB'); s.lk(f, n.inputs[0]); e = n.color_ramp.elements
        while len(e) < len(stops): e.new(.5)
        for i, (p, c) in enumerate(stops): e[i].position = p; e[i].color = srgb(c)
        return n.outputs[0]
    def scale(s, c, f):
        """multiply colour by scalar socket"""
        n = s.t.nodes.new('ShaderNodeVectorMath'); n.operation = 'SCALE'; s.lk(c, n.inputs[0]); s.lk(f, n.inputs['Scale']); return n.outputs[0]
    @property
    def oi(s):
        if 'oi' not in s._c: s._c['oi'] = s.node('ObjectInfo')
        return s._c['oi']
    @property
    def vec(s):
        if 'v' not in s._c:
            c = s.node('TexCoord').outputs['Object']
            s._c['v'] = s.vm('ADD', c, s.vm('SCALE', s.oi.outputs['Location'], None)) if 0 else s.vm('ADD', c, s.scale((37., 17., 53.), s.oi.outputs['Random']))
        return s._c['v']
    @property
    def z(s):
        if 'z' not in s._c: s._c['z'] = s.node('SeparateXYZ', {0: s.node('NewGeometry').outputs['Position']}).outputs[2]
        return s._c['z']
    def edge(s, r=.018):
        b = s.node('Bevel', {'Radius': r}, samples=2); g = s.node('NewGeometry')
        return s.ma('SUBTRACT', 1., s.vm('DOT_PRODUCT', b.outputs[0], g.outputs['Normal']))
    def ao(s, d=.12):
        return s.node('AmbientOcclusion', {'Distance': d}, samples=2).outputs['AO']
    def bump(s, h, dist=.01, strength=.6):
        return s.node('Bump', {'Height': h, 'Distance': dist, 'Strength': strength}).outputs[0]
    def bsdf(s, color, rough=.8, metal=0., normal=None, emit=None, es=0, alpha=1., spec=.3):
        if WALL['on'] and emit is None:      # analytic, tile-periodic shading: no cast shadows, short range AO
            g = normal if normal is not None else s.node('NewGeometry').outputs['Normal']
            d = lambda L, k: s.mul(s.ma('MAXIMUM', s.vm('DOT_PRODUCT', g, tuple(L)), 0.), k)
            ao = s.node('AmbientOcclusion', {'Distance': .36}, samples=10).outputs['AO']
            i = s.add(s.mul(s.add(d(L_SUN, K_SUN), d(L_FILL, K_FILL)), s.add(.45, s.mul(ao, .55))), s.mul(ao, K_AMB))
            e = s.node('Emission', {'Color': color, 'Strength': i}); s.t.links.new(e.outputs[0], s.out.inputs[0]); return s.m
        n = s.node('BsdfPrincipled', {'Base Color': color, 'Roughness': rough, 'Metallic': metal, 'Alpha': alpha})
        n.inputs['Specular IOR Level'].default_value = spec
        if normal is not None: s.lk(normal, n.inputs['Normal'])
        if emit is not None: s.lk(emit, n.inputs['Emission Color']); s.lk(es, n.inputs['Emission Strength'])
        s.t.links.new(n.outputs[0], s.out.inputs[0]); return s.m


_mats = {}
def cached(f):
    def g(*a, **k):
        key = (f.__name__, a, tuple(sorted(k.items())))
        if key not in _mats: _mats[key] = f(*a, **k)
        return _mats[key]
    g.__name__ = f.__name__; return g

RUST = [(.25, '#23160f'), (.42, '#4a2c1a'), (.55, '#6e4124'), (.68, '#8d5a31'), (.8, '#a5764a')]
DIRT = '#3a2f22'

@cached
def metal(color='#5b625a', rust=.4, worn=.5, rough=.55, met=.0, dirt=.5, scale=1.):
    """painted metal with chipped edges, rust blooms, streaks and grime"""
    n = NT('metal'); v = n.vec; q = [int(color[i:i+2], 16) for i in (1, 3, 5)]; g = sum(q)/3; color = '#'+''.join('%02x' % int((k+(g-k)*.25)*.94) for k in q)
    n1 = n.noise(v, 2.6*scale, 5, .6); n2 = n.noise(v, 15*scale, 5, .65)
    st = n.noise(n.vm('MULTIPLY', v, (16, 16, 1.1)), 1., 3)
    e = n.edge(.016); ao = n.ao(.14)
    paint = n.scale(srgb(color), n.add(n.add(.45, n.mul(n1, .6)), n.mul(st, .5)))
    lift = n.step(n.add(e, n.mul(n2, .22)), .19, .30)
    c = n.mix(paint, srgb('#9a958a'), n.mul(lift, worn))
    f = n.add(n.add(n.mul(n1, .62), n.mul(n2, .38)), n.add(n.mul(e, .55), n.mul(n.ma('SUBTRACT', 1., ao), .10)))
    f = n.add(f, n.mul(n.ma('SUBTRACT', st, .5), .16)); f = n.add(f, n.mul(n.step(n.z, .35, .0), .06))
    t = .755-.42*rust
    rm = n.step(f, t, t+.055); halo = n.step(f, t-.10, t+.02)
    rc = n.ramp(n.add(n.mul(n2, .7), n.mul(n1, .3)), RUST)
    c = n.mix(c, n.mix(paint, srgb('#5a3a24'), .6), n.mul(halo, .55)); c = n.mix(c, rc, rm)
    c = n.mix(c, srgb(DIRT), n.mul(n.add(n.mul(n.step(n.add(n.z, n.mul(n1, -.5)), .25, -.3), .8), n.mul(n.ma('SUBTRACT', 1., ao), .9)), dirt))
    nb = n.bump(n.add(n.mul(n2, .5), n.mul(rm, n.mul(n2, .9))), .008, .55)
    return n.bsdf(c, n.ma('ADD', rough, n.mul(rm, .3), clamp=True), n.mul(n.ma('SUBTRACT', 1., rm), met), nb)

@cached
def rust(dark=0.):
    n = NT('rust'); v = n.vec; n1 = n.noise(v, 3, 5, .6); n2 = n.noise(v, 17, 5, .65); e = n.edge(.016)
    c = n.ramp(n.add(n.add(n.mul(n2, .6), n.mul(n1, .4)), n.mul(e, .35)), RUST)
    c = n.scale(c, n.add(.95-dark, n.mul(n.step(n1, .3, .7), .25))); c = n.mix(c, srgb('#1c1512'), n.mul(n.ma('SUBTRACT', 1., n.ao(.14)), .7))
    return n.bsdf(c, .85, 0, n.bump(n2, .012, .7))

@cached
def steel(color='#6f6f6a', rough=.42):
    """bare worn steel"""
    n = NT('steel'); v = n.vec; n1 = n.noise(v, 3, 4); n2 = n.noise(v, 22, 4); e = n.edge(.014)
    c = n.scale(srgb(color), n.add(n.add(.5, n.mul(n1, .8)), n.mul(e, 1.2)))
    c = n.mix(c, srgb('#4c3322'), n.mul(n.step(n.add(n.mul(n1, .6), n.mul(n2, .4)), .54, .64), .75))
    c = n.mix(c, srgb('#1b1815'), n.mul(n.ma('SUBTRACT', 1., n.ao(.12)), .8))
    return n.bsdf(c, rough, .45, n.bump(n2, .005, .4))

@cached
def wood(color='#6a4d33', var=.5, dirt=.5, dark=.35, gray=0.):
    """weathered timber, grain along the longest side of the box (object colour carries the axis)"""
    n = NT('wood'); ax = n.oi.outputs['Color']
    s = n.vm('SUBTRACT', (1., 1., 1.), n.vm('MULTIPLY', ax, (.945, .945, .945)))
    v = n.vm('MULTIPLY', n.vec, s)
    g = n.noise(v, 26, 5, .7, .4); g2 = n.noise(v, 70, 3, .6); n1 = n.noise(n.vec, 2.2, 4)
    e = n.edge(.014); ao = n.ao(.1)
    b = srgb(color)
    c = n.mix(tuple(x*dark for x in b[:3]), b, n.step(g, .32, .58)); c = n.mix(c, tuple(min(x*1.5, 1) for x in b[:3]), n.step(g2, .55, .75))
    c = n.mix(c, srgb('#8a8578'), n.add(gray, n.mul(n.step(n1, .5, .75), .3)))
    c = n.scale(c, n.add(1-var*.5, n.mul(n.oi.outputs['Random'], var)))
    c = n.mix(c, srgb('#9c8260'), n.mul(n.step(e, .10, .28), .5))
    c = n.mix(c, srgb('#1a130d'), n.mul(n.step(g, .36, .28), .8))
    c = n.mix(c, srgb(DIRT), n.mul(n.add(n.mul(n.step(n.add(n.z, n.mul(n1, -.4)), .2, -.25), .8), n.mul(n.ma('SUBTRACT', 1., ao), 1.0)), dirt))
    return n.bsdf(c, .85, 0, n.bump(n.add(g, n.mul(g2, .4)), .012, .7), spec=.15)

@cached
def matte(color='#77736a', var=.35, scale=6., bump=.5, rough=.9, dirt=.5, edge=.35, stain='#4a3a28', stains=.4, bd=.012, spec=.15):
    """concrete, plaster, cloth, rubber, bone, enamel ..."""
    n = NT('matte'); v = n.vec; n1 = n.noise(v, scale*.4, 5, .6); n2 = n.noise(v, scale*2.6, 5, .65); e = n.edge(.018)
    c = n.scale(srgb(color), n.add(1-var, n.mul(n.add(n.mul(n1, .5), n.mul(n2, .5)), var*2)))
    c = n.mix(c, srgb(stain), n.mul(n.step(n1, .5, .68), stains))
    c = n.mix(c, tuple(min(1, x*1.6) for x in srgb(color)[:3]), n.mul(n.step(n.add(e, n.mul(n2, .1)), .12, .3), edge))
    c = n.mix(c, srgb(DIRT), n.mul(n.add(n.mul(n.step(n.add(n.z, n.mul(n1, -.4)), .2, -.25), .8), n.mul(n.ma('SUBTRACT', 1., n.ao(.13)), .9)), dirt))
    return n.bsdf(c, rough, 0, n.bump(n2, bd, bump), spec=spec)

@cached
def emit(color, strength=1.5, var=.0, scale=8.):
    n = NT('emit'); c = srgb(color)
    st = strength if not var else n.mul(n.add(1-var, n.mul(n.noise(n.vec, scale, 3), var*2)), strength)
    return n.bsdf((0, 0, 0), .6, 0, None, c, st)

@cached
def slime():
    n = NT('slime'); g = n.noise(n.vec, 7, 4); c = n.mix(srgb('#3d6414'), srgb('#93c43a'), n.step(g, .38, .62))
    return n.bsdf(c, .18, 0, n.bump(g, .02, .6), c, .42, spec=.7)

@cached
def glass(color='#6f8f88', alpha=.35, emitc=None, es=0.):
    n = NT('glass'); v = n.vec; n1 = n.noise(v, 5, 5)
    c = n.mix(srgb(color), srgb('#5a5444'), n.mul(n.step(n1, .5, .7), .6))
    return n.bsdf(c, .12, 0, None, srgb(emitc) if emitc else None, es, n.add(alpha*.7, n.mul(n.step(n1, .4, .75), alpha*.8)), spec=.8)

@cached
def screen(color='#ffb040', strength=1.3, kind=0):
    """CRT face: scanlines plus rows of glyph-like blocks. uses UV 0..1"""
    n = NT('screen'); uv = n.node('TexCoord').outputs['UV']; s = n.node('SeparateXYZ', {0: uv}); u, w = s.outputs[0], s.outputs[1]
    rows = 9.
    r = n.mul(w, rows); fr = n.ma('FRACT', r); line = n.mul(n.step(fr, .25, .4), n.step(fr, .85, .7))
    cell = n.node('CombineXYZ', {0: n.ma('FLOOR', n.mul(u, 16.)), 1: n.ma('FLOOR', r)}).outputs[0]
    rnd = n.node('TexWhiteNoise', {'Vector': cell}).outputs[0]
    lenr = n.node('TexWhiteNoise', {'Vector': n.node('CombineXYZ', {0: 3.3, 1: n.ma('FLOOR', r)}).outputs[0]}).outputs[0]
    on = n.mul(n.ma('GREATER_THAN', rnd, .25), n.ma('LESS_THAN', u, n.add(.35, n.mul(lenr, .6))))
    mar = n.mul(n.mul(n.step(u, .06, .09), n.step(u, .94, .91)), n.mul(n.step(w, .06, .09), n.step(w, .94, .91)))
    g = n.add(.16, n.mul(n.mul(line, n.mul(on, mar)), .95))
    return n.bsdf((.01, .01, .01), .3, 0, None, srgb(color), n.mul(g, strength), spec=.5)


# ------------------------------------------------------------------ geometry
class Scene:
    """collects objects in blender coords. Front of a prop = -Y (screen lower-left), width along X."""
    def __init__(s, seed=1):
        s.o = []; s.r = random.Random(seed)
    def _obj(s, me, mat, loc=(0, 0, 0), rot=(0, 0, 0), smooth=False, axis=(0, 0, 0)):
        me.materials.clear(); me.materials.append(mat)
        if smooth: me.shade_smooth() if hasattr(me, 'shade_smooth') else [setattr(p, 'use_smooth', True) for p in me.polygons]
        o = bpy.data.objects.new('o%03d' % len(s.o), me); bpy.context.scene.collection.objects.link(o)
        o.matrix_world = Matrix.Translation(loc)@Euler(rot).to_matrix().to_4x4(); o.color = (*axis, 1); s.o.append(o); return o
    def mesh(s, verts, faces, mat, loc=(0, 0, 0), rot=(0, 0, 0), smooth=False, uv=None):
        me = bpy.data.meshes.new('m'); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
        if uv is not None:
            l = me.uv_layers.new()
            for lo in me.loops: l.data[lo.index].uv = uv[lo.vertex_index]
        d = np.ptp(np.array([tuple(v) for v in verts]), axis=0); ax = [0, 0, 0]; ax[int(np.argmax(d))] = 1
        return s._obj(me, mat, loc, rot, smooth, ax)
    def box(s, x, y, z, sx, sy, sz, mat, rot=(0, 0, 0), bevel=.012, dent=0., taper=1., jit=0., cen=False):
        """centre x,y ; z = bottom (cen=True: centre). rot about the centre. taper scales the top"""
        k = random.Random(len(s.o)*7+1); sx, sy, sz = sx+k.uniform(0, .003), sy+k.uniform(0, .003), sz+k.uniform(0, .003)     # no coplanar overlaps
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            t = taper if v.co.z > 0 else 1
            v.co = Vector((v.co.x*sx*t, v.co.y*sy*t, v.co.z*sz))+Vector([s.r.uniform(-jit, jit) for _ in range(3)])
        b = min(bevel, .45*min(sx, sy, sz))
        if dent:
            cuts = max(2, min(14, int(max(sx, sy, sz)/.12)))
            bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
            off = Vector((s.r.uniform(0, 99), s.r.uniform(0, 99), 0))
            for v in bm.verts: v.co += mnoise.noise_vector((v.co+off)*2.6)*dent
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .8]
            if b > .002: bmesh.ops.bevel(bm, geom=sharp, offset=b, segments=2, profile=.5, affect='EDGES')
        elif b > .001: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=b, segments=2, profile=.6, affect='EDGES')
        me = bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free()
        ax = [0, 0, 0]; ax[int(np.argmax([sx, sy, sz]))] = 1
        return s._obj(me, mat, (x, y, z if cen else z+sz/2), rot, False, ax)
    def cyl(s, x, y, z, r, h, mat, axis='z', r2=None, seg=28, bevel=.01, rot=(0, 0, 0), dent=0., cen=False, rings=0, ribs=()):
        """z = bottom for vertical, centre height for horizontal ones. ribs: [(pos along 0..1, extra radius, half width)]"""
        r2 = r if r2 is None else r2; b = min(bevel, r*.4, h*.4)
        prof = [(0, 0), (r-b, 0), (r-b*.3, b*.3), (r, b)]
        n = max(rings, 1); st = sorted(set([i/n for i in range(1, n)]))
        P = [(t, 0) for t in st]
        for p, e, w in ribs: P += [(p-w*1.6/h, 0), (p-w/h, e), (p+w/h, e), (p+w*1.6/h, 0)]
        for t, e in sorted(P): prof.append((r+(r2-r)*t+e, b+(h-2*b)*t))
        prof += [(r2, h-b), (r2-b*.3, h-b*.3), (r2-b, h), (0, h)]
        return s.lathe(x, y, z, prof, mat, axis, seg, rot, dent, cen or axis != 'z', h)
    def lathe(s, x, y, z, prof, mat, axis='z', seg=28, rot=(0, 0, 0), dent=0., cen=False, h=0, smooth=True):
        V, F = [], []; off = Vector((s.r.uniform(0, 99), 0, 0)); rows = []
        for (r, zz) in prof:
            zz -= h/2 if cen else 0
            if r < 1e-6: V.append(Vector((0, 0, zz))); rows.append([len(V)-1]); continue
            row = []
            for i in range(seg):
                a = i/seg*2*math.pi; p = Vector((r*math.cos(a), r*math.sin(a), zz))
                if dent: p += mnoise.noise_vector((p+off)*2.8)*dent
                V.append(p); row.append(len(V)-1)
            rows.append(row)
        for A, B in zip(rows, rows[1:]):
            for i in range(seg):
                j = (i+1) % seg
                if len(A) == 1 and len(B) == 1: continue
                if len(A) == 1: F.append((A[0], B[j], B[i]))
                elif len(B) == 1: F.append((A[i], A[j], B[0]))
                else: F.append((A[i], A[j], B[j], B[i]))
        R = {'z': Matrix.Identity(3), 'x': Euler((0, math.pi/2, 0)).to_matrix(), 'y': Euler((-math.pi/2, 0, 0)).to_matrix()}[axis]
        o = s.mesh([R@v for v in V], F, mat, (x, y, z), rot)
        if smooth:
            for p in o.data.polygons: p.use_smooth = True
            try: o.data.set_sharp_from_angle(angle=.6)
            except Exception: pass
        o.color = (*[1 if k == axis else 0 for k in 'xyz'], 1); return o
    def pipe(s, pts, r, mat, fillet=.08, seg=10):
        """tube through points with rounded corners"""
        P = [Vector(p) for p in pts]; Q = [P[0]]
        for a, b, c in zip(P, P[1:], P[2:]):
            d1, d2 = (a-b), (c-b); f = min(fillet, d1.length*.45, d2.length*.45); p, q = b+d1.normalized()*f, b+d2.normalized()*f
            for i in range(5):
                t = i/4; Q.append((1-t)**2*p+2*t*(1-t)*b+t*t*q)
        Q.append(P[-1]); V, F = [], []; up = None
        for i, p in enumerate(Q):
            t = (Q[min(i+1, len(Q)-1)]-Q[max(i-1, 0)]).normalized()
            if up is None: up = t.orthogonal()
            up = (up-t*up.dot(t)).normalized(); sd = t.cross(up)
            rr = r[min(i, len(r)-1)] if isinstance(r, (list, tuple)) else r
            for k in range(seg): a = k/seg*2*math.pi; V.append(p+(up*math.cos(a)+sd*math.sin(a))*rr)
        for i in range(len(Q)-1):
            for k in range(seg): j = (k+1) % seg; F.append((i*seg+k, i*seg+j, (i+1)*seg+j, (i+1)*seg+k))
        F += [tuple(range(seg))[::-1], tuple((len(Q)-1)*seg+k for k in range(seg))]
        return s.mesh(V, F, mat, smooth=True)
    def limb(s, pts, radii, mat, seg=8, rough=0.):
        """organic tapered tube"""
        V, F = [], []; P = [Vector(p) for p in pts]; up = None
        for i, p in enumerate(P):
            t = (P[min(i+1, len(P)-1)]-P[max(i-1, 0)]).normalized()
            if up is None: up = t.orthogonal()
            up = (up-t*up.dot(t)).normalized(); sd = t.cross(up)
            for k in range(seg):
                a = k/seg*2*math.pi; q = up*math.cos(a)+sd*math.sin(a)
                V.append(p+q*radii[i]*(1+rough*mnoise.noise((p+q*radii[i])*9)))
        n = len(P)
        for i in range(n-1):
            for k in range(seg): j = (k+1) % seg; F.append((i*seg+k, i*seg+j, (i+1)*seg+j, (i+1)*seg+k))
        F += [tuple(range(seg))[::-1], tuple((n-1)*seg+k for k in range(seg))]
        return s.mesh(V, F, mat, smooth=True)
    def rock(s, x, y, z, sx, sy, sz, mat, sub=3, amp=.35, facet=True, seed=None, freq=1.4, flat=None):
        """displaced icosphere, z = centre; flat: clamp local z from below"""
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); off = Vector((s.r.uniform(0, 99), s.r.uniform(0, 99), 0))
        planes = [(Vector([s.r.gauss(0, 1) for _ in range(3)]).normalized(), s.r.uniform(.62, .95)) for _ in range(12)] if facet else []
        for v in bm.verts:
            p = v.co.copy()
            for n, d in planes:
                k = p.dot(n)
                if k > d: p -= n*(k-d)*.92
            p *= 1+amp*mnoise.fractal((v.co+off)*freq, 1., 2., 4)
            v.co = Vector((p.x*sx, p.y*sy, p.z*sz))
            if flat is not None: v.co.z = max(v.co.z, flat)
        me = bpy.data.meshes.new('r'); bm.to_mesh(me); bm.free()
        o = s._obj(me, mat, (x, y, z), (0, 0, 0), True)
        if facet:
            try: o.data.set_sharp_from_angle(angle=.55)
            except Exception: pass
        return o
    def grid(s, f, nu, nv, mat, smooth=True, thick=0.):
        """surface f(u,v)->(x,y,z), u,v in 0..1"""
        V = [f(i/nu, j/nv) for j in range(nv+1) for i in range(nu+1)]; w = nu+1
        F = [(j*w+i, j*w+i+1, (j+1)*w+i+1, (j+1)*w+i) for j in range(nv) for i in range(nu)]
        o = s.mesh(V, F, mat, smooth=smooth, uv=[(i/nu, j/nv) for j in range(nv+1) for i in range(nu+1)])
        if thick: m = o.modifiers.new('s', 'SOLIDIFY'); m.thickness = thick; m.offset = 0
        return o
    def quad(s, x, y, z, w, h, mat, rot=(math.pi/2, 0, 0)):
        """uv mapped flat panel, default upright facing -Y"""
        return s.mesh([(-w/2, -h/2, 0), (w/2, -h/2, 0), (w/2, h/2, 0), (-w/2, h/2, 0)], [(0, 1, 2, 3)], mat, (x, y, z), rot, uv=[(0, 0), (1, 0), (1, 1), (0, 1)])
    def corr(s, x, y, z, w, h, mat, pitch=.09, amp=.018, rot=(0, 0, 0), ragged=0., bend=0., vertical=True, th=.006):
        """corrugated sheet, upright in the XZ plane, z = bottom"""
        n = int(w/pitch*8); off = s.r.uniform(0, 99)
        def f(u, v):
            top = h*(1-ragged*max(0, mnoise.noise((u*5+off, 0, 0))))
            xx, zz = (u-.5)*w, v*top
            q = u*w if vertical else v*h
            return (xx, amp*math.sin(q/pitch*2*math.pi)+bend*mnoise.noise((u*2+off, v*2, 3)), zz)
        o = s.grid(f, n if vertical else 8, 8 if vertical else int(h/pitch*8), mat, thick=th)
        o.matrix_world = Matrix.Translation((x, y, z))@Euler(rot).to_matrix().to_4x4(); return o
    def text(s, x, y, z, txt, size, mat, rot=(math.pi/2, 0, 0), depth=.004, font=None):
        c = bpy.data.curves.new('t', 'FONT'); c.body = txt; c.size = size; c.extrude = depth; c.align_x = 'CENTER'; c.align_y = 'CENTER'
        if font: c.font = bpy.data.fonts.load(os.path.join(ROOT, 'assets/fonts', font), check_existing=True)
        o = bpy.data.objects.new('t', c); bpy.context.scene.collection.objects.link(o); dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
        return s._obj(me, mat, (x, y, z), rot)
    def bolts(s, pts, mat, r=.012, h=.012, axis='y'):
        for p in pts: s.cyl(*p, r, h, mat, axis, seg=8, bevel=.003, cen=True)
    def group(s, i0, loc=(0, 0, 0), rot=(0, 0, 0), sc=1.):
        """transform everything added since index i0"""
        M = Matrix.Translation(loc)@Euler(rot).to_matrix().to_4x4()@Matrix.Scale(sc, 4)
        for o in s.o[i0:]: o.matrix_world = M@o.matrix_world
    def bounds(s, pad=14):
        dg = bpy.context.evaluated_depsgraph_get(); q = []; hi = 0
        for o in s.o:
            e = o.evaluated_get(dg); me = e.to_mesh(); n = len(me.vertices)
            if n:
                a = np.empty(n*3, np.float32); me.vertices.foreach_get('co', a); a = a.reshape(-1, 3)
                M = np.array(o.matrix_world); a = a@M[:3, :3].T+M[:3, 3]
                q.append([((a[:, 0]+a[:, 1])*48).min(), ((a[:, 0]-a[:, 1])*24-a[:, 2]*ZP).min(), ((a[:, 0]+a[:, 1])*48).max(), ((a[:, 0]-a[:, 1])*24-a[:, 2]*ZP).max()]); hi = max(hi, a[:, 2].max())
            e.to_mesh_clear()
        q = np.array(q); return (q[:, 0].min()-pad, q[:, 1].min()-pad, q[:, 2].max()+pad, q[:, 3].max()+pad), float(hi)
    def clear(s):
        for o in s.o: bpy.data.objects.remove(o)
        s.o = []; bpy.data.orphans_purge(do_local_ids=True) if False else None
        for m in [m for m in bpy.data.meshes if not m.users]: bpy.data.meshes.remove(m)


def shadow_mat(maxa=.34, dist=.38, k=.85):
    n = NT('shadow'); ao = n.node('AmbientOcclusion', {'Distance': dist}, samples=8).outputs['AO']
    a = n.ma('MINIMUM', n.mul(n.ma('SUBTRACT', 1., ao), k), maxa)
    t = n.node('BsdfTransparent'); e = n.node('Emission', {'Color': srgb('#0c0a08'), 'Strength': 1.})
    m = n.node('MixShader', {0: a}); n.t.links.new(t.outputs[0], m.inputs[1]); n.t.links.new(e.outputs[0], m.inputs[2])
    n.t.links.new(m.outputs[0], n.out.inputs[0]); return n.m


def only_camera(o):
    for a in ('visible_diffuse', 'visible_glossy', 'visible_transmission', 'visible_shadow', 'visible_volume_scatter'):
        setattr(o, a, False)


# ------------------------------------------------------------------ registry + shared props parts
REG = {}
def prop(w, h, rot=True, shadow=True, hole=None, solid=True):
    """register builder. size w x h tiles; rot: also render <id>_r; hole: (x0,y0,x1,y1) opening in the ground (blender coords)"""
    def d(f):
        REG[f.__name__] = dict(f=f, size=(w, h), rot=rot, shadow=shadow, hole=hole); return f
    return d

def torus(S, x, y, z, R, r, mat, axis='y', seg=32, ts=10, rot=(0, 0, 0), a0=0., a1=1.):
    V, F = [], []; full = a1-a0 > .999; n = seg if full else seg+1
    for i in range(n):
        a = (a0+(a1-a0)*i/seg)*2*math.pi
        for k in range(ts):
            b = k/ts*2*math.pi; q = R+r*math.cos(b); c = r*math.sin(b)
            p = {'z': (q*math.cos(a), q*math.sin(a), c), 'y': (q*math.cos(a), c, q*math.sin(a)), 'x': (c, q*math.cos(a), q*math.sin(a))}[axis]; V.append(p)
    for i in range(seg if full else seg):
        for k in range(ts):
            j = (i+1) % n; F.append((i*ts+k, i*ts+(k+1) % ts, j*ts+(k+1) % ts, j*ts+k))
    return S.mesh(V, F, mat, (x, y, z), rot, smooth=True)

def rrect(hx, hy, r, k=4):
    """rounded rectangle outline"""
    P = []; r = min(r, hx*.98, hy*.98)
    for cx, cy, a0 in ((hx-r, hy-r, 0), (-hx+r, hy-r, 90), (-hx+r, -hy+r, 180), (hx-r, -hy+r, 270)):
        for i in range(k+1): a = math.radians(a0+90*i/k); P.append((cx+r*math.cos(a), cy+r*math.sin(a)))
    return P

def loft(S, secs, mat, smooth=True, dent=0., ang=.7, cap=True):
    """secs: list of equal length loops of 3d points"""
    n = len(secs[0]); V = [Vector(p) for s in secs for p in s]; off = Vector((S.r.uniform(0, 99), 0, 0))
    if dent: V = [v+mnoise.noise_vector((v+off)*2.3)*dent for v in V]
    F = [(i*n+k, i*n+(k+1) % n, (i+1)*n+(k+1) % n, (i+1)*n+k) for i in range(len(secs)-1) for k in range(n)]
    if cap: F += [tuple(range(n))[::-1], tuple((len(secs)-1)*n+k for k in range(n))]
    o = S.mesh(V, F, mat, smooth=smooth)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); bm.to_mesh(o.data); bm.free()
    if smooth: o.data.set_sharp_from_angle(angle=ang)
    return o

def extr(S, prof, y0, y1, mat, bevel=.015, plane='xz'):
    """extrude a polygon in XZ along Y (or 'yz' along X, 'xy' along Z)"""
    f = {'xz': lambda a, b, t: (a, t, b), 'yz': lambda a, b, t: (t, a, b), 'xy': lambda a, b, t: (a, b, t)}[plane]
    bm = bmesh.new(); A = [bm.verts.new(f(a, b, y0)) for a, b in prof]; B = [bm.verts.new(f(a, b, y1)) for a, b in prof]; n = len(prof)
    bm.faces.new(A); bm.faces.new(B[::-1])
    for i in range(n): bm.faces.new((A[i], B[i], B[(i+1) % n], A[(i+1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, profile=.6, affect='EDGES')
    me = bpy.data.meshes.new('e'); bm.to_mesh(me); bm.free()
    return S._obj(me, mat, axis=(1, 0, 0))

def tube_frame(S, w, d, z0, z1, r, mat):
    for x in (-w/2, w/2):
        for y in (-d/2, d/2): S.cyl(x, y, z0, r, z1-z0, mat, seg=10, bevel=.003)

def tris(S, T, mat, smooth=False):
    """many separate triangles [(a,b,c)]"""
    V = [p for t in T for p in t]; return S.mesh(V, [(i, i+1, i+2) for i in range(0, len(V), 3)], mat, smooth=smooth)

_im = {}
def image_mat(key, rgb, rough=.9, es=0., bump=0.):
    """material from an HxWx3 0..1 sRGB array (row 0 = top), uv mapped"""
    k = ('img', key)
    if k in _mats: return _mats[k]
    h, w = rgb.shape[:2]; im = bpy.data.images.new(key, w, h, alpha=False); q = np.ones((h, w, 4), np.float32); q[..., :3] = np.clip(rgb[::-1], 0, 1); im.pixels.foreach_set(q.ravel()); im.update()
    n = NT(key); c = n.node('TexImage', {'Vector': n.node('TexCoord').outputs['UV']}, image=im).outputs[0]
    n2 = n.noise(n.vec, 9, 5); c = n.scale(c, n.add(.65, n.mul(n2, .7))); c = n.mix(c, srgb(DIRT), n.mul(n.step(n.noise(n.vec, 2.5, 4), .5, .7), .4))
    n.bsdf(c, rough, 0, n.bump(n2, .01, .4), *( (c, es) if es else ()), spec=.12); _mats[k] = n.m; return n.m

def flame(S, x, y, z, h, r, n=7):
    a = emit('#e8560e', 1.5, .4); b = emit('#ffb038', 1.7, .3); S.rock(x, y, z+h*.12, r*.7, r*.7, h*.16, emit('#ff8a20', 1.5, .4), 2, .2, False)
    for i in range(n):
        an = S.r.uniform(0, 6.28); d = S.r.uniform(0, r*.7); hh = h*S.r.uniform(.45, 1)*(1-d/r*.5); P, R = [], []
        px, py = x+math.cos(an)*d, y+math.sin(an)*d; sw = S.r.uniform(-.06, .06)
        for k in range(7):
            t = k/6; P.append((px+sw*math.sin(t*5)*t-(px-x)*t*.6, py+sw*math.cos(t*4)*t-(py-y)*t*.6, z+hh*t)); R.append(max(.002, r*.42*((.62+1.6*t-2.22*t*t) if t < .97 else .01)))
        S.limb(P, R, b if i % 3 == 0 else a, 8)

def render_snow(name, turn=False):
    """<name>[_r]_snow.png: the same piece with snow on it (art_snow.py), in the frame of the picture that is there already. False: it
    was built differently and does not fit that picture any more."""
    import json, art_snow
    nm = name + ('_r' if turn else ''); e = json.load(open(ROOT + '/assets/props/manifest.json'))[nm]; old = np.array(Image.open(f'{ROOT}/assets/props/{nm}.png').convert('RGBA')); k = int(e.get('s', 1))
    d = REG[name]; S = Scene(sum(map(ord, name))); d['f'](S)
    if turn: S.group(0, rot=(0, 0, math.pi / 2))
    bd, hi = S.bounds()
    if d['shadow'] and not d['hole']:
        m = _mats.get('shadow') or _mats.setdefault('shadow', shadow_mat()); o = S.mesh([(-6, -6, .0), (6, -6, .0), (6, 6, .0), (-6, 6, .0)], [(0, 1, 2, 3)], m); only_camera(o)
        q = 26; bd = (min(bd[0], -20)-q, bd[1], max(bd[2], 20)+q, bd[3]+q)
    art_snow.snow_all()
    a, anc = render(bd); S.clear(); h, w = old.shape[:2]; out = np.zeros_like(old)
    x, y = int(round(anc[0] - e['anchor'][0] * HD)), int(round(anc[1] - e['anchor'][1] * HD))      # where the old picture begins on the new one
    a = np.pad(a, ((max(0, -y), h), (max(0, -x), w), (0, 0))); y, x = max(0, y), max(0, x); out[:] = a[y:y + h, x:x + w]
    A, B = out[..., 3] > 140, old[..., 3] > 140; fit = (A & B).sum() / max(1, (A | B).sum())
    if k != HD or fit < .93: print('   does not fit', nm, 'x%d' % k, round(float(fit), 3), flush=True); return False
    Image.fromarray(out).save(f'{ROOT}/assets/props/{nm}_snow.png'); print('   ', nm, round(float(fit), 3), flush=True); return True


def render_prop(name, turn=False, back=False):
    """turn: the picture <name>_r (a quarter turn). back: the same piece seen from behind (<name>_back, <name>_r_back), for
    furniture that stands against one of the two near walls and has to face the room, away from the camera."""
    d = REG[name]; S = Scene(sum(map(ord, name))); d['f'](S); w, h = d['size']
    ang = (math.pi/2 if turn else 0) + (math.pi if back else 0)
    if ang: S.group(0, rot=(0, 0, ang))
    if turn: w, h = h, w
    bd, hi = S.bounds()
    ex = []
    if d['hole']:
        x0, y0, x1, y1 = d['hole']; 
        if turn: x0, y0, x1, y1 = -y1, x0, -y0, x1
        hm = _mats.get('hold')
        if hm is None: n = NT('hold'); q = n.t.nodes.new('ShaderNodeHoldout'); n.t.links.new(q.outputs[0], n.out.inputs[0]); hm = _mats['hold'] = n.m
        B = 9
        for a in ((-B, -B, x0, B), (x1, -B, B, B), (x0, -B, x1, y0), (x0, y1, x1, B)):
            if a[2]-a[0] > 1e-3 and a[3]-a[1] > 1e-3: o = S.mesh([(a[0], a[1], 0), (a[2], a[1], 0), (a[2], a[3], 0), (a[0], a[3], 0)], [(0, 1, 2, 3)], hm); only_camera(o)
    elif d['shadow']:
        m = _mats.get('shadow') or _mats.setdefault('shadow', shadow_mat()); o = S.mesh([(-6, -6, .0), (6, -6, .0), (6, 6, .0), (-6, 6, .0)], [(0, 1, 2, 3)], m); only_camera(o)
        q = 26; bd = (min(bd[0], -20)-q, bd[1], max(bd[2], 20)+q, bd[3]+q)
    a, anc = render(bd); a[a[..., 3] < 3] = 0; a, anc = crop(a, anc); S.clear()
    Image.fromarray(a).save(f'{ROOT}/assets/props/{name}{"_r" if turn else ""}{"_back" if back else ""}.png')
    return man_entry(anc, size=[w, h], height=round(max(hi, 0), 2))
