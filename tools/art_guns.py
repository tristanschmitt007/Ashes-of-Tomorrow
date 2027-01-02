"""Guns that are modelled by hand in more detail than the small builders of tools/art_hands.py: bevelled parts, drilled jackets, links, leather, and
paint that is worn off where hands and edges are. Forward +X, up +Z, left +Y, in metres, the middle of the closed fist at the origin.
Used by tools/art_hands.py (source "make:right"); python tools/art_hands.py --test boss_right shows one in a minute."""
import bpy, bmesh, math
from mathutils import Vector, Matrix

# ---------------------------------------------------------------- materials
def stuff(name, col, rough=.55, metal=0.0, edge=None, grime=(.012, .010, .008), dirt=.75, chips=.5, scale=14.0, rmin=.0036, streak=None, bump=0.0, edge_metal=.9, edge_rough=.34, tone=.22):
    """A used surface. edge: what shows where it is worn (bare metal under paint, pale wood under varnish); it comes through along the edges and in chips.
    grime gathers in the corners. tone: how much the colour wanders over the piece. streak (x, y, z): the grain, as scales of the noise."""
    m = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; L = t.links.new; N = t.nodes.new; b = t.nodes['Principled BSDF']
    b.inputs['Metallic'].default_value = metal; b.inputs['Roughness'].default_value = rough
    co = N('ShaderNodeTexCoord')
    def noise(s, det=5, ro=.62, vec=None):
        n = N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = s; n.inputs['Detail'].default_value = det; n.inputs['Roughness'].default_value = ro
        if vec is not None:
            mp = N('ShaderNodeMapping'); mp.inputs['Scale'].default_value = vec; L(co.outputs['Object'], mp.inputs['Vector']); L(mp.outputs[0], n.inputs['Vector'])
        else: L(co.outputs['Object'], n.inputs['Vector'])
        return n.outputs[0]
    def ramp(src, a, c, lo=0.0, hi=1.0):
        r = N('ShaderNodeMapRange'); r.inputs['From Min'].default_value = a; r.inputs['From Max'].default_value = c; r.inputs['To Min'].default_value = lo; r.inputs['To Max'].default_value = hi; L(src, r.inputs['Value']); return r.outputs[0]
    def mth(op, a, c):
        q = N('ShaderNodeMath'); q.operation = op
        for i, v in enumerate((a, c)):
            if isinstance(v, (int, float)): q.inputs[i].default_value = v
            else: L(v, q.inputs[i])
        return q.outputs[0]
    def mix(f, A, B):
        x = N('ShaderNodeMix'); x.data_type = 'RGBA'; ins = [i for i in x.inputs if i.type == 'RGBA'][:2]; L(f, x.inputs[0])
        for i, v in zip(ins, (A, B)):
            if isinstance(v, tuple): i.default_value = (*v, 1)
            else: L(v, i)
        return [o for o in x.outputs if o.type == 'RGBA'][0]
    dark = tuple(c * (1 - tone * 1.6) for c in col); pale = tuple(min(1, c * (1 + tone * 1.9)) for c in col)
    c = mix(ramp(noise(scale * .6, 6, .7, streak), .36, .64), dark, pale)
    wear = None
    if edge is not None:
        bv = N('ShaderNodeBevel'); bv.samples = 6; bv.inputs['Radius'].default_value = rmin; ge = N('ShaderNodeNewGeometry')
        d = N('ShaderNodeVectorMath'); d.operation = 'DOT_PRODUCT'; L(bv.outputs[0], d.inputs[0]); L(ge.outputs['Normal'], d.inputs[1]); ed = ramp(d.outputs['Value'], .9985, .955)
        ng = noise(scale * 2.3, 7, .72); wear = mth('MINIMUM', mth('ADD', mth('MULTIPLY', ed, ramp(ng, .36, .50)), ramp(noise(scale, 8, .74), chips + .035, chips + .065)), 1.0)
        c = mix(wear, c, edge)
    ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 6; ao.inputs['Distance'].default_value = .035
    gr = mth('MULTIPLY', ramp(ao.outputs['AO'], .80, .30), dirt); gr = mth('MAXIMUM', gr, mth('MULTIPLY', ramp(noise(scale * .45, 6, .7), .56, .74), dirt * .55)); c = mix(gr, c, grime)
    L(c, b.inputs['Base Color'])
    if wear is not None:
        L(ramp(wear, 0, 1, metal, edge_metal), b.inputs['Metallic']); L(ramp(wear, 0, 1, rough, edge_rough), b.inputs['Roughness'])
    if bump:
        bu = N('ShaderNodeBump'); bu.inputs['Strength'].default_value = bump; bu.inputs['Distance'].default_value = .002; L(noise(scale * 4, 5, .7, streak), bu.inputs['Height']); L(bu.outputs[0], b.inputs['Normal'])
    return m

# ---------------------------------------------------------------- shapes (real meshes: the depth pictures see them too)
def put(name, bm, m, smooth=32):
    me = bpy.data.meshes.new(name); bm.normal_update(); bm.to_mesh(me); bm.free(); me.materials.append(m)
    me.shade_smooth()
    try: me.set_sharp_from_angle(angle=math.radians(smooth))
    except AttributeError: pass
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
def block(name, x0, x1, y0, y1, z0, z1, m, bev=.004, seg=2, rot=None, cut=None):
    """a bevelled box; cut: f(x, y, z) -> (x, y, z) bends its corners before the bevel (wedges, tapers); rot: (axis, degrees, pivot)"""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        p = (x0 + (v.co.x + .5) * (x1 - x0), y0 + (v.co.y + .5) * (y1 - y0), z0 + (v.co.z + .5) * (z1 - z0)); v.co = cut(*p) if cut else p
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bev, .45 * min(abs(x1 - x0), abs(y1 - y0), abs(z1 - z0))), segments=seg, profile=.6, affect='EDGES')
    if rot: bmesh.ops.rotate(bm, verts=bm.verts, cent=rot[2], matrix=Matrix.Rotation(math.radians(rot[1]), 3, rot[0]))
    return put(name, bm, m)
def plate(name, P, y0, y1, m, bev=.003):
    """a flat piece cut out of sheet: the outline P in x, z, from y0 to y1"""
    bm = bmesh.new(); A = [bm.verts.new((x, y0, z)) for x, z in P]; B = [bm.verts.new((x, y1, z)) for x, z in P]; n = len(P)
    bm.faces.new(A); bm.faces.new(B[::-1]); [bm.faces.new((A[i], B[i], B[(i + 1) % n], A[(i + 1) % n])) for i in range(n)]; bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=2, profile=.6, affect='EDGES')
    return put(name, bm, m)
def turned(name, prof, m, at=(0, 0, 0), axis='X', n=28, flat=1.0, hex_=0):
    """a turned part: prof = [(along, radius), ...]"""
    k = hex_ or n; bm = bmesh.new(); R = []; ax = {'X': lambda a, u, v: (a, u, v), 'Y': lambda a, u, v: (u, a, v), 'Z': lambda a, u, v: (u, v, a)}[axis]
    for a, r in prof: R.append([bm.verts.new(Vector(at) + Vector(ax(a, r * math.cos(2 * math.pi * i / k), r * flat * math.sin(2 * math.pi * i / k)))) for i in range(k)])
    for A, B in zip(R, R[1:]): [bm.faces.new((A[i], A[(i + 1) % k], B[(i + 1) % k], B[i])) for i in range(k)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return put(name, bm, m)
def pipe(name, P, r, m, n=12, flat=1.0, steps=6, up=(0, 1, 0)):
    """a round bar or strap along a smooth curve through the points P; flat < 1: a strap"""
    P = [Vector(p) for p in P]; Q = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(0, i - 1)], P[i], P[i + 1], P[min(len(P) - 1, i + 2)]
        for s in range(steps): t = s / steps; Q.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    Q.append(P[-1]); bm = bmesh.new(); R = []; rf = r if callable(r) else (lambda t: r); K = len(Q)
    for i, p in enumerate(Q):
        d = (Q[min(K - 1, i + 1)] - Q[max(0, i - 1)]).normalized(); y = Vector(up); y = (y - d * y.dot(d)).normalized() if abs(d.dot(y)) < .98 else d.orthogonal().normalized(); u = d.cross(y); q = rf(i / (K - 1))
        R.append([bm.verts.new(p + y * q * math.cos(2 * math.pi * j / n) + u * q * flat * math.sin(2 * math.pi * j / n)) for j in range(n)])
    for A, B in zip(R, R[1:]): [bm.faces.new((A[j], A[(j + 1) % n], B[(j + 1) % n], B[j])) for j in range(n)]
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return put(name, bm, m, 60)
def coil(name, x0, x1, y, z, R, r, turns, m, n=7, per=14):
    K = int(turns * per); return pipe(name, [(x0 + (x1 - x0) * i / K, y + R * math.cos(2 * math.pi * i / per), z + R * math.sin(2 * math.pi * i / per)) for i in range(K + 1)], r, m, n, steps=1, up=(1, 0, 0))
def bolt(x, y, z, axis, m, r=.0062, h=.005, sink=.001):
    s = 1 if axis[0] == '+' else -1; a = axis[1]; p = [(-sink * s, r * 1.45), (h * .22 * s, r * 1.45), (h * .22 * s, r), (h * s, r * .94)]; return turned('bolt', p, m, (x, y, z), a, hex_=6)

# ---------------------------------------------------------------- South Seven's left gun
def right():
    """Right of Way: the left gun of the War Walker of South Seven, cut off its arm with a torch and given a grip, a stock and a handle so that a strong
    person can carry it. What is left of the machine: the olive housing, the trunnion block with its hazard stripe and half a mounting ring, the recoil
    cylinder, cables that end nowhere. On the belt box somebody has riveted a small priority road sign."""
    olive = stuff('olive', (.060, .070, .036), .62, 0, (.20, .195, .18), chips=.57, scale=13, tone=.2); dark = stuff('dark', (.030, .032, .034), .44, .55, (.24, .235, .22), chips=.60, scale=17, tone=.25, dirt=.5)
    steel = stuff('steel', (.13, .13, .128), .36, .85, (.36, .35, .33), chips=.58, scale=22, tone=.3, dirt=.7, edge_rough=.25); burnt = stuff('burnt', (.060, .047, .044), .42, .8, (.17, .14, .12), chips=.56, scale=20, tone=.55, grime=(.008, .007, .007), dirt=.9)
    rust = stuff('rust', (.105, .046, .020), .85, .2, (.22, .19, .17), chips=.60, scale=18, tone=.5, bump=.5); brass = stuff('brass', (.36, .225, .070), .30, .9, (.55, .40, .18), chips=.62, scale=30, tone=.3, dirt=.6); cop = stuff('copper', (.30, .115, .05), .34, .9, (.5, .25, .13), chips=.62, scale=30)
    wood = stuff('wood', (.110, .046, .018), .52, 0, (.20, .105, .05), chips=.60, scale=9, streak=(.35, 5, 5), tone=.45, bump=.3, edge_metal=0, edge_rough=.6); leather = stuff('leather', (.085, .040, .018), .66, 0, (.17, .095, .05), chips=.60, scale=16, tone=.35, bump=.5, edge_metal=0, edge_rough=.7)
    rubber = stuff('rubber', (.016, .016, .017), .8, 0, (.05, .048, .045), chips=.62, scale=16, edge_metal=0, edge_rough=.8, dirt=.3); cloth = stuff('cloth', (.15, .13, .095), .95, 0, (.24, .21, .16), chips=.60, scale=20, streak=(1, 9, 9), tone=.35, bump=.8, edge_metal=0, edge_rough=.9)
    yel = stuff('yellow', (.52, .30, .018), .5, 0, (.13, .085, .05), chips=.55, scale=13, tone=.18, dirt=.8); white = stuff('white', (.46, .45, .40), .5, 0, (.13, .085, .05), chips=.56, scale=12, tone=.12, dirt=.8); black = stuff('black', (.008, .008, .008), 1.0, 0, dirt=0); black.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .05
    Z = .062                                                          # the axis of the barrel
    # ---- the housing: a lower tub with pressed ribs, a hinged cover, the feed block
    block('tub', -.115, .215, -.036, .036, .004, .084, olive, .006, 3); block('rail', -.118, .222, -.040, .040, .080, .090, dark, .002); block('keel', -.060, .205, -.024, .024, -.008, .006, dark, .003)
    plate('cover', [(-.085, .090), (-.085, .108), (-.070, .121), (.110, .121), (.135, .112), (.190, .112), (.190, .090)], -.033, .033, olive, .004)
    for x in (-.055, -.025, .005, .035, .065, .095): block('rib', x - .005, x + .005, -.027, .027, .119, .1245, olive, .002)
    turned('hinge', [(-.039, .0075), (.039, .0075)], steel, (.190, 0, .108), 'Y', 14); block('latch', -.097, -.080, -.012, .012, .098, .116, steel, .003)
    for s in (-1, 1):
        plate('sidepl', [(-.090, .018), (-.090, .070), (.050, .070), (.066, .056), (.066, .018)], s * .035, s * .0405, olive, .0018)
        for x, z in ((-.080, .062), (-.080, .026), (-.020, .062), (.045, .026), (-.020, .026)): bolt(x, s * .0400, z, ('+' if s > 0 else '-') + 'Y', steel)
        for x, z in ((.095, .070), (.195, .070), (.195, .016)): bolt(x, s * .0355, z, ('+' if s > 0 else '-') + 'Y', dark, .0072, .006)
    plate('number', [(-.062, .034), (-.062, .054), (-.004, .054), (-.004, .034)], -.0425, -.040, brass, .0008)
    for i in range(4): block('stamp', -.057 + .013 * i, -.049 + .013 * i, -.0432, -.0424, .038, .050, black, 0)
    # right side: where the cases come out, and the handle that is pulled
    block('port', .082, .158, -.0385, -.030, .036, .066, black, .001); plate('lip', [(.076, .030), (.076, .036), (.164, .036), (.164, .030)], -.050, -.035, steel, .002); turned('case', [(-.030, .0075), (.024, .0075), (.030, .0052)], brass, (.120, -.0365, .050), 'X', 12)
    block('slot', -.070, .060, -.0418, -.0395, .072, .078, black, 0); turned('pull', [(-.088, .0045), (-.050, .0045), (-.050, .0095), (-.046, .011), (-.040, .0095), (-.038, .0060)][::-1], steel, (.045, 0, .075), 'Y', 14)
    # left side: the mouth of the feed, the belt, the chute
    block('mouth', .060, .160, .030, .060, .058, .098, steel, .004); block('throat', .068, .152, .056, .0615, .066, .091, black, 0)
    # ---- what is left of the walker: trunnion block, hazard stripe, half a ring cut with a torch
    block('trunnion', .205, .262, -.050, .050, .006, .118, dark, .007, 3); block('band', .214, .253, -.0512, .0512, .0045, .1195, yel, .006, 3)
    for s in (-1, 1):
        for k in range(3): plate('stripe', [(.2165, .014 + .034 * k), (.2165, .030 + .034 * k), (.2505, .046 + .034 * k), (.2505, .030 + .034 * k)] if k < 2 else [(.2165, .082), (.2165, .098), (.2505, .114), (.2505, .098)], s * .0510, s * .0517, black, 0)
    R0, R1 = .046, .066; ring = [(.2335 + R1 * math.cos(a), .112 + R1 * math.sin(a)) for a in [math.radians(18 + 9 * i) for i in range(14)]] + [(.2335 + R0 * math.cos(a) * (1 + .03 * ((i * 5) % 3 - 1)), .112 + R0 * math.sin(a)) for i, a in enumerate([math.radians(135 - 9 * i) for i in range(14)])]
    plate('ring', ring, -.016, .016, rust, .003); [turned('ringbolt', [(-.021, .0068), (.021, .0068)], steel, (.2335 + .056 * math.cos(math.radians(a)), 0, .112 + .056 * math.sin(math.radians(a))), 'Y', hex_=6) for a in (38, 76, 114)]
    for a, h in ((18, .010), (135, .013)): [turned('slag', [(-.004, .002), (0, .005 + .002 * j), (.004, .002)], rust, (.2335 + (.050 + .007 * j) * math.cos(math.radians(a)), (-1) ** j * .007, .112 + (.050 + .007 * j) * math.sin(math.radians(a))), 'Y', 8) for j in range(3)]
    # ---- the jacket, drilled, over the barrel; then the barrel, finned, and what the walker used to knock people over with: the brake
    turned('sleeve', [(.255, .030), (.262, .039), (.272, .040), (.272, .036), (.578, .036), (.578, .040), (.590, .040), (.596, .034), (.600, .026)], dark, (0, 0, Z), n=36)
    for i in range(11):
        for j in range(8):
            a = 2 * math.pi * (j + .5 * (i % 2)) / 8; x = .290 + .0262 * i; c, s = math.cos(a), math.sin(a); bm = bmesh.new()
            for r_, d_ in ((.0080, .0366),):
                V = [bm.verts.new((x + 1.25 * r_ * math.cos(q), d_ * c - r_ * math.sin(q) * s, Z + d_ * s + r_ * math.sin(q) * c)) for q in [2 * math.pi * k / 12 for k in range(12)]]; bm.faces.new(V)
            put('hole', bm, black)
    turned('barrel', [(.595, .021), (.720, .0205), (.720, .0235), (.734, .0235), (.734, .0190), (.905, .0178)], burnt, (0, 0, Z), n=30)
    for i in range(7): turned('fin', [(0, .020), (.0015, .0300), (.0060, .0300), (.0075, .020)], burnt, (.610 + .0145 * i, 0, Z), n=30)
    turned('neck', [(.892, .0185), (.896, .0260), (.908, .0260), (.912, .0220)], steel, (0, 0, Z), n=30)
    br = lambda x0, w: [(x0, .0225), (x0 + .004, w), (x0 + .024, w), (x0 + .028, .0225)]
    for x0, w in ((.912, .0345), (.952, .0385), (.992, .0345)): turned('baffle', br(x0, w), burnt, (0, 0, Z), n=30, flat=.86)
    turned('core', [(.905, .0165), (1.022, .0165)], black, (0, 0, Z), n=20); [block('web', .912, 1.018, -.0045, .0045, Z + s * .020 - .010, Z + s * .020 + .010, burnt, .002) for s in (-1, 1)]; turned('bore', [(1.0195, .0125), (1.0215, .0125)], black, (0, 0, Z), n=20)
    # the recoil cylinder under the jacket, polished where the rod runs
    turned('cyl', [(.262, .015), (.266, .0190), (.420, .0190), (.424, .0215), (.436, .0215), (.440, .0165)], olive, (0, 0, .004), n=24); turned('rod', [(.436, .0078), (.700, .0078)], steel, (0, 0, .004), n=16); coil('spring', .442, .592, 0, .004, .0135, .0028, 11, steel)
    block('clamp', .690, .716, -.016, .016, -.008, .070, dark, .004); block('clamp2', .575, .596, -.018, .018, -.012, .040, dark, .004); [bolt(.703, s * .0158, .004, ('+' if s > 0 else '-') + 'Y', steel) for s in (-1, 1)]
    # ---- wood for the left hand, with cloth round it against the heat
    plate('hand', [(.262, -.016), (.262, .022), (.400, .022), (.408, .010), (.404, -.014), (.392, -.022), (.276, -.022)], -.0285, .0285, wood, .008)
    for i in range(5): turned('wrap', [(-.0062, .0262), (0, .0290), (.0062, .0262)], cloth, (.300 + .0118 * i, 0, -.0005), n=22, flat=.90)
    pipe('tail', [(.345, -.028, -.004), (.350, -.034, -.030), (.343, -.031, -.056), (.351, -.034, -.082)], lambda t: .0085 - .003 * t, cloth, 8, .28)
    # ---- grip, trigger, guard
    block('grip', -.020, .018, -.0165, .0165, -.088, .010, leather, .009, 3, cut=lambda x, y, z: (x - .30 * (.010 - z), y * (1.0 if z > -.04 else .92), z)); [block('lace', -.0245 - .012 * i, .0200 - .0125 * i, -.0178, .0178, -.018 - .0165 * i, -.0135 - .0165 * i, rubber, .002, rot=('Y', 12, (0, 0, -.015 - .0165 * i))) for i in range(4)]
    turned('cap', [(-.006, .014), (.002, .019), (.006, .018)], steel, (-.028, 0, -.090), 'Z', 18, .8); pipe('guard', [(.016, 0, -.004), (.022, 0, -.034), (.046, 0, -.045), (.074, 0, -.036), (.082, 0, -.004)], .0048, dark, 10, .6); pipe('trigger', [(.046, 0, .000), (.040, 0, -.016), (.046, 0, -.030)], .0042, steel, 8)
    # ---- the stock: a recoil tube with its spring, a strut, a leather cheek, a thick pad
    turned('tube', [(-.300, .0135), (-.140, .0135), (-.136, .0205), (-.116, .0230), (-.112, .0230)], steel, (0, 0, Z), n=22); coil('buffer', -.232, -.142, 0, Z, .0188, .0034, 7, dark)
    block('back', -.128, -.112, -.039, .039, .000, .102, dark, .005, 3); pipe('strut', [(-.118, 0, .008), (-.180, 0, .002), (-.250, 0, -.010), (-.292, 0, -.020)], .0085, dark, 12); plate('butt', [(-.286, -.044), (-.286, .094), (-.300, .100), (-.316, .096), (-.311, .030), (-.314, -.046), (-.300, -.050)], -.0215, .0215, wood, .006)
    plate('pad', [(-.311, -.046), (-.313, .030), (-.318, .095), (-.332, .092), (-.327, .028), (-.329, -.044)], -.0225, .0225, rubber, .005); [block('padrib', -.3335, -.318, -.0205, .0205, z, z + .004, black, 0) for z in (-.030, -.012, .006, .048, .066)]
    turned('cheek', [(-.285, .019), (-.280, .0245), (-.243, .0255), (-.238, .019)], leather, (0, 0, Z + .003), n=20); [turned('tie', [(-.0022, .0250), (0, .0272), (.0022, .0250)], cloth, (x, 0, Z + .003), n=18) for x in (-.274, -.262, -.249)]
    # ---- the carrying handle, a little to the left, with a wooden roll; sights
    pipe('carry', [(.020, .010, .120), (.022, .016, .160), (.036, .018, .176), (.090, .018, .178), (.144, .018, .176), (.160, .016, .160), (.164, .010, .116)], .0066, dark, 12); turned('roll', [(.046, .0095), (.050, .0142), (.090, .0158), (.130, .0142), (.134, .0095)], wood, (0, .018, .178), n=20)
    block('leaf', -.066, -.058, -.012, .012, .120, .146, dark, .002); block('notch', -.0672, -.0568, -.0025, .0025, .138, .1475, black, 0); block('post', .580, .588, -.003, .003, Z + .036, Z + .066, dark, .001); pipe('hood', [(.584, -.013, Z + .036), (.584, -.014, Z + .058), (.584, 0, Z + .072), (.584, .014, Z + .058), (.584, .013, Z + .036)], .0030, dark, 8, up=(1, 0, 0))
    # ---- the belt box on the left, its strap, the sign, and the belt that climbs out of it in its links
    bx = .110; by = .096
    block('boxb', bx - .082, bx + .082, by - .046, by + .046, -.118, .020, olive, .007, 3); block('boxlid', bx - .086, bx + .086, by - .050, by + .030, .016, .030, olive, .004); block('boxopen', bx - .050, bx + .050, by - .030, by + .026, .028, .0312, black, 0)
    for s in (-1, 1): block('boxrib', bx + s * .068 - .006, bx + s * .068 + .006, by - .0485, by + .0485, -.120, .016, olive, .003); block('hanger', bx + s * .052 - .008, bx + s * .052 + .008, .034, .056, -.004, .022, dark, .003)
    block('boxfoot', bx - .078, bx + .078, by - .040, by + .040, -.124, -.116, dark, .003); pipe('handle', [(bx - .090, by - .022, -.018), (bx - .104, by - .020, -.030), (bx - .104, by + .020, -.030), (bx - .090, by + .022, -.018)], .0042, steel, 8); block('clasp', bx + .080, bx + .091, by - .012, by + .012, -.012, .024, steel, .002)
    def dia(nm, a, y, t, m_, b_=.002): c = (bx, -.050); return plate(nm, [(c[0], c[1] - a), (c[0] + a, c[1]), (c[0], c[1] + a), (c[0] - a, c[1])], y, y + t, m_, b_)
    dia('signback', .0665, by + .046, .003, dark); dia('sign', .0645, by + .0485, .0022, white, .001); dia('signedge', .0535, by + .0500, .0014, black, 0); dia('signin', .0500, by + .0508, .0014, yel, .0005); [bolt(bx + x, by + .0515, -.050 + z, '+Y', steel, .0042, .004) for x, z in ((0, .054), (0, -.054), (.054, 0), (-.054, 0))]
    turned('dent', [(0, .0055), (.0012, .0040)], black, (bx + .019, by + .0521, -.036), 'Y', 12); turned('dent', [(0, .0085), (.0008, .0060)], steel, (bx + .019, by + .0518, -.036), 'Y', 12)
    arc = [(by - .004, .024), (by + .004, .050), (by - .002, .076), (by - .018, .092), (by - .036, .089), (by - .052, .080)]
    from itertools import accumulate
    pts = []
    for (y0, z0), (y1, z1) in zip(arc, arc[1:]):
        for s in range(8): pts.append((y0 + (y1 - y0) * s / 8, z0 + (z1 - z0) * s / 8))
    ln = [0] + list(accumulate(math.dist(a, b) for a, b in zip(pts, pts[1:]))); want = [.0052 + .0158 * i for i in range(7)]
    for w in want:
        k = min(range(len(pts)), key=lambda i: abs(ln[i] - w)); y, z = pts[k]; turned('round', [(-.046, .0058), (-.044, .0074), (-.041, .0060), (-.039, .0072), (.012, .0070), (.020, .0048), (.022, .0048), (.022, .0045), (.036, .0026), (.040, .0008)], brass, (bx, y, z), n=12)
        turned('tip', [(.0215, .0047), (.034, .0029), (.041, .0008)], cop, (bx, y, z), n=10); [turned('link', [(-.0040, .0080), (.0040, .0080)], dark, (bx + x, y, z), n=12) for x in (-.022, .003)]
    # ---- cables that used to go up the walker's arm
    pipe('cable', [(-.100, -.030, .096), (-.040, -.050, .104), (.060, -.056, .098), (.150, -.060, .104), (.215, -.046, .122)], .0062, rubber, 10); pipe('cable2', [(-.100, -.024, .102), (-.030, -.046, .112), (.050, -.046, .112), (.140, -.050, .116), (.222, -.030, .124)], .0048, rust, 10)
    for p in ((-.100, -.030, .096), (.215, -.046, .122)): turned('plug', [(-.010, .0105), (.008, .0105), (.012, .0070)], steel, p, n=12)
    pipe('loose', [(.262, -.030, .098), (.300, -.052, .104), (.335, -.056, .080), (.352, -.060, .048)], .0052, rubber, 10); [pipe('strand', [(.352, -.060, .048), (.356 + .004 * i, -.060 - .003 * i, .038), (.354 + .010 * i, -.066 + .008 * i, .026)], .0016, cop, 6, steps=3) for i in range(3)]
    # ---- the sling
    turned('eye', [(-.004, .0095), (.004, .0095)], steel, (-.290, .024, -.030), 'Y', 14); turned('eye', [(-.004, .0095), (.004, .0095)], steel, (.586, .022, .030), 'Y', 14)
    pipe('sling', [(-.290, .028, -.034), (-.240, .032, -.105), (-.130, .030, -.158), (.020, .026, -.176), (.180, .026, -.172), (.340, .028, -.140), (.480, .028, -.070), (.586, .026, .024)], .0145, leather, 10, .20); block('buckle', .300, .328, .008, .046, -.158, -.140, steel, .003, rot=('Y', -14, (.314, .026, -.149)))

# ---------------------------------------------------------------- Sundown, the lever-action rifle
def used(m, tint=(1, 1, 1), grey=0.0, edge=None, grime=(.016, .011, .007), dirt=.8, rough=0.0, edge_rough=.25, rmin=.0022, chips=.60, scale=20.0):
    """Ages a material that came with a model: its picture times the colours of the corners, darkened (tint) and greyed, dirt in the corners, and along
    the edges what lies under it (edge)."""
    t = m.node_tree; L = t.links.new; N = t.nodes.new; b = next(n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'); c = b.inputs['Base Color']; co = N('ShaderNodeTexCoord')
    def mix(f, A, B, kind='MIX'):
        x = N('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = kind; ins = [i for i in x.inputs if i.type == 'RGBA'][:2]
        if isinstance(f, (int, float)): x.inputs[0].default_value = f
        else: L(f, x.inputs[0])
        for i, v in zip(ins, (A, B)):
            if isinstance(v, tuple): i.default_value = (*v[:3], 1)
            else: L(v, i)
        return [o for o in x.outputs if o.type == 'RGBA'][0]
    def ramp(src, a, z):
        r = N('ShaderNodeMapRange'); r.inputs['From Min'].default_value = a; r.inputs['From Max'].default_value = z; L(src, r.inputs['Value']); return r.outputs[0]
    def noise(s):
        n = N('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = s; n.inputs['Detail'].default_value = 6; n.inputs['Roughness'].default_value = .7; L(co.outputs['Object'], n.inputs['Vector']); return n.outputs[0]
    col = c.links[0].from_socket if c.links else tuple(c.default_value)      # (the importer has already put the picture and the colours of the corners together)
    col = mix(1.0, col, tint, 'MULTIPLY'); h = N('ShaderNodeHueSaturation'); h.inputs['Saturation'].default_value = 1 - grey; L(col, h.inputs['Color']); col = h.outputs[0]
    col = mix(ramp(noise(scale * .5), .35, .68), mix(1.0, col, (.66, .66, .66), 'MULTIPLY'), col)
    if edge:
        bv = N('ShaderNodeBevel'); bv.samples = 6; bv.inputs['Radius'].default_value = rmin; ge = N('ShaderNodeNewGeometry'); d = N('ShaderNodeVectorMath'); d.operation = 'DOT_PRODUCT'; L(bv.outputs[0], d.inputs[0]); L(ge.outputs['Normal'], d.inputs[1])
        q = N('ShaderNodeMath'); q.operation = 'MULTIPLY'; L(ramp(d.outputs['Value'], .998, .95), q.inputs[0]); L(ramp(noise(scale * 2.2), .38, .52), q.inputs[1]); q2 = N('ShaderNodeMath'); q2.operation = 'MAXIMUM'; L(q.outputs[0], q2.inputs[0]); L(ramp(noise(scale), chips + .03, chips + .06), q2.inputs[1])
        col = mix(q2.outputs[0], col, edge)
    ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 6; ao.inputs['Distance'].default_value = .030; g = N('ShaderNodeMath'); g.operation = 'MULTIPLY'; g.inputs[1].default_value = dirt; L(ramp(ao.outputs['AO'], .82, .30), g.inputs[0]); col = mix(g.outputs[0], col, grime)
    L(col, c)
    if rough and not b.inputs['Roughness'].links: b.inputs['Roughness'].default_value = min(1.0, b.inputs['Roughness'].default_value + rough)
def sundown(glb, fine=False, open_=False):
    """The western rifle Tristan had made ("Sundown"): walnut with chequering, saddle leather, a brass frame with a sun on it, an octagon barrel. Here it gets
    a hundred years of use. open_: lever down, bolt back, hammer cocked (the middle of the model's own animation).
    fine: "Seven Good Reasons": older, darker wood, a silvered frame, and a bright magazine tube on which somebody has cut a list, and has gone on cutting after line seven."""
    bpy.ops.import_scene.gltf(filepath=glb); O = bpy.data.objects
    for o in list(O): o.animation_data_clear(); o.rotation_mode = 'QUATERNION'; o.rotation_quaternion = (1, 0, 0, 0)
    O['Slide'].location = (-.101, 0, .009); O['Spur'].location = (-.166, 0, -.01531); O['Lever'].location = (-.091, 0, -.044)
    if open_: O['Slide'].location.x = -.132; O['Lever'].rotation_quaternion = (.817, 0, -.577, 0); O['Spur'].rotation_quaternion = (.976, 0, -.220, 0)
    grip = Vector((-.2150, 0, -.0400))                                 # the middle of the fist round the wrist of the stock
    for o in list(O): o.location -= grip
    pale = (.40, .39, .37); M = bpy.data.materials
    used(M['Walnut'], (.66, .53, .44) if not fine else (.34, .27, .25), .12, (.19, .10, .050), rmin=.004, chips=.62, scale=10); used(M['Leather'], (.72, .64, .58), .10, (.20, .11, .06), rmin=.003, rough=.05)
    used(M['Bronze'], (.88, .78, .46) if not fine else (.80, .80, .82), .02 if not fine else .92, (.66, .49, .20) if not fine else (.60, .59, .56), chips=.63); used(M['Bluing'], (.60, .62, .68), .25, pale, chips=.59)
    for k in ('Edge', 'Bright', 'Patina', 'Oil'): used(M[k], (.72, .72, .74), .2, pale)
    if not fine: return
    shine = stuff('tube', (.36, .355, .34), .26, .92, (.52, .51, .48), chips=.60, scale=22, tone=.2, dirt=.5, rmin=.0020); cut = stuff('cut', (.020, .012, .006), .75, .2, None, dirt=.2)
    T, R = -.0269 - grip.z, .0108; turned('tube', [(.271, R - .0006), (.272, R), (.457, R), (.458, R - .0006)], shine, (-grip.x, 0, T), n=30)
    for s in (-1, 1):                                                  # a stroke for the number, then the words: seven neat ones, three more in a worse hand
        for i in range(10):
            x = .2785 + .0178 * i - grip.x; tidy = i < 7
            block('no', x, x + .0012, s * R - .0003, s * R + .0004, T - .0058, T + .0058, cut, 0, rot=None if tidy else ('Y', 10 * (-1) ** i, Vector((x, 0, T))))
            for k in range(3 if tidy else 2):
                z = T + .0045 - .0045 * k + (0 if tidy else .0012 * (-1) ** i); w = .0118 - .0011 * ((i * 3 + k * 5) % 4); y = math.sqrt(max(0, R ** 2 - (z - T) ** 2))
                block('word', x + .0028, x + .0028 + w, s * y - .0004, s * y + .0005, z - .0007, z + .0007, cut, 0, rot=None if tidy else ('Y', (6, -8, 5)[i % 3], Vector((x + .008, 0, z))))
