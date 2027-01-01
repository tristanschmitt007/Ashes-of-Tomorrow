"""The houseboats of Drijfmarkt (Dry Dock, made from Tristan's zip) as .blend files for tools/art_kit.py, with a job file beside each.
usage: python -I tools/boat_blend.py <dir of the .gltf files> <out dir> [name,name]     (a folder "texturen" with the boats' textures must lie, or be linked, in the out dir)
name = <jun|fin|way>_<s|e>_<paint>: s = the boarding side looks left-down (+z), e = right-down (+x).
What is done to a boat: it grows a little, so that its cabin is a whole number of tiles deep; its deck comes to height 0, the height of the pontoons;
what lies under the water line is cut off; the near railing is opened in front of the door; and its loose pieces are sorted into the layers
"hull", "far" (walls at the back, the open door), "near" (walls in front), "inside", "rail" (near railing), "back" (railing at the back), "gear" (what stands on deck), "roof".
Writes tools/data/boats.json: for every boat and side which tile is what (see tools/kit.py)."""
import bpy, bmesh, sys, os, math, json
from mathutils import Matrix, Vector
SRC, OUT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]); ONLY = sys.argv[3].split(',') if len(sys.argv) > 3 else None
WATER = -.76                                            # metres: the water under the decks of the whole town
# file, growth, deck height, shift (x, z) that puts the door in the middle of a tile and the walls in the middle of theirs, door (x0, x1)
BOATS = {'jun': ('juniper', 1.194, .756, (-.034, .5), (-1.03, .25)), 'fin': ('red_finch', 1.13, 1.19, (.404, .5), (-1.44, -.16)), 'way': ('wayfarer', 1.15, .757, (.3625, 0), (-1.39, -.11))}
PAINTS = {'jun_s': ('original', 'ocker', 'oliv'), 'jun_e': ('grau', 'oliv', 'ocker'), 'fin_s': ('ocker', 'grau'), 'fin_e': ('original', 'oliv'), 'way_s': ('original', 'grau'), 'way_e': ('oliv', 'ocker')}

def islands(me):
    """vertex indices of every loose piece, with its box"""
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.layers.int.new('lay'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=.0005); seen, out = set(), []
    for v in bm.verts:
        if v in seen: continue
        st, c = [v], []; seen.add(v)
        while st:
            a = st.pop(); c.append(a)
            for e in a.link_edges:
                q = e.other_vert(a)
                if q not in seen: seen.add(q); st.append(q)
        f = {f for a in c for f in a.link_faces}; P = [a.co for a in c]; out.append(([min(p[i] for p in P) for i in range(3)], [max(p[i] for p in P) for i in range(3)], f))
    return bm, out

def build(name):
    b, side, paint = name.split('_'); lit = paint == 'glow'; file, k, deck, (sx, sz), (d0, d1) = BOATS[b]; bpy.ops.wm.read_factory_settings(use_empty=True)
    for l in ('rumpf', 'dach'): bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, '%s_%s_%s_%s.gltf' % (file, PAINTS[b + '_' + side][0] if lit else paint, 'licht' if lit else 'dunkel', l)))
    M = Matrix.Translation((sx, -sz, 0)) @ Matrix.Scale(k, 4) @ Matrix.Translation((0, 0, -deck)); cells = {}; d0, d1 = d0 * k + sx, d1 * k + sx; cab = None; made = 0
    obs = [o for o in bpy.data.objects if o.type == 'MESH']; kind = lambda o: o.name.split('.')[0]
    boxes = {}
    for o in obs: me = o.data.copy(); me.transform(M @ o.matrix_world); o.data = me; o.parent = None; o.matrix_world = Matrix.Identity(4); boxes[kind(o)] = [[f([v.co[i] for v in q.data.vertices]) for i in range(3)] for f in (min, max) for q in [o]]
    bm, isl = islands(next(o for o in obs if kind(o) == 'Cabin').data); W = [(lo[0], -hi[1], hi[0], -lo[1]) for lo, hi, _ in isl if hi[2] - lo[2] > 2.4 * k]; bm.free(); X0, Z0, X1, Z1 = min(w[0] for w in W), min(w[1] for w in W), max(w[2] for w in W), max(w[3] for w in W)      # the four walls
    (hx0, hy0, _), (hx1, hy1, _) = boxes['Hull']; edge = -hy0; inner = [1e9, 1e9, -1e9, -1e9]
    solids = []; hull = []
    for o in obs:
        bm, isl = islands(o.data); lay = bm.faces.layers.int['lay']; names = ['hull', 'far', 'near', 'inside', 'rail', 'gear', 'roof', 'back', 'gone']
        for lo, hi, F in isl:
            x0, z0, h0, x1, z1, h1 = lo[0], -hi[1], lo[2], hi[0], -lo[1], hi[2]; n = kind(o)
            if n == 'Hull': w = 'hull'; hull.append((x0, z0, x1, z1, h1, len(F)))
            elif n == 'Roof': w = 'roof'
            elif n == 'Interior': w = 'inside'; solids.append((x0, z0, x1, z1, h0, h1))
            elif n == 'Cabin':
                end = x0 > X1 - .55 if side == 's' else x1 < X0 + .55
                w = 'near' if z0 > Z1 - .55 or end else 'far'
            else:
                end = x0 > hx1 - 1.3 if side == 's' else x1 < hx0 + 1.3
                at = z0 > edge - (.5 if b != 'fin' else .75) or (b == 'fin' and side == 's' and x0 > hx1 - 4.6 and z0 > .0 and h1 < 1.2 and (x1 - x0 > 2 or x1 - x0 < .2))
                w = 'rail' if at or end and h1 < 1.3 else 'back' if z1 < -edge + .9 + 2 * sz or (x1 < hx0 + 1.3 if side == 's' else x0 > hx1 - 1.3) and h1 < 1.3 else 'gear'
                if w == 'gear' and h1 > .45 and h1 < 1.6: solids.append((x0, z0, x1, z1, h0, h1))
            for f in F: f[lay] = names.index(w)
        # the gap in the railing, one tile and a half wide
        for c in (d0 - .12, d1 + .12): bmesh.ops.bisect_plane(bm, geom=list({g for f in bm.faces if f[lay] == 4 for g in (f, *f.edges, *f.verts)}), plane_co=(c, 0, 0), plane_no=(1, 0, 0)) if any(f[lay] == 4 for f in bm.faces) else None
        for f in bm.faces:
            m = f.calc_center_median()
            if f[lay] == 4 and d0 - .12 < m.x < d1 + .12 and -m.y > edge - .6 and m.z > .05: f[lay] = 8
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, WATER), plane_no=(0, 0, -1), clear_outer=True)
        if side == 'e': bm.transform(Matrix.Rotation(math.radians(90), 4, 'Z'))
        mats = list(o.data.materials)
        for i, n in enumerate(names[:-1]):
            c = bm.copy(); l2 = c.faces.layers.int['lay']; bmesh.ops.delete(c, geom=[f for f in c.faces if f[l2] != i], context='FACES')
            if c.faces:
                me = bpy.data.meshes.new('m'); c.to_mesh(me); [me.materials.append(m) for m in mats]; q = bpy.data.objects.new('%s:%d' % (n, made), me); made += 1; bpy.context.scene.collection.objects.link(q)
            c.free()
        bpy.data.objects.remove(o)
    for m in bpy.data.materials:                          # the vertex colours belong to the paint
        if not m.use_nodes: continue
        nt = m.node_tree; bs = next((x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'), None)
        if bs is None: continue
        inp = bs.inputs['Base Color']; bs.inputs['Metallic'].default_value = 0; [nt.links.remove(l) for l in list(bs.inputs['Metallic'].links)]; ca = next((x.color_attributes[0].name for x in bpy.data.meshes if len(x.color_attributes) and m.name in [y.name for y in x.materials if y]), None)
        if not ca: continue
        vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = ca; mx = nt.nodes.new('ShaderNodeVectorMath'); mx.operation = 'MULTIPLY'
        if inp.links:
            src = inp.links[0].from_socket
            if src.node.type in ('MIX', 'MIX_RGB') and any(i.is_linked and i.links[0].from_node.type in ('VERTEX_COLOR', 'ATTRIBUTE') for i in src.node.inputs): continue
            nt.links.new(src, mx.inputs[0])
        else: mx.inputs[0].default_value = inp.default_value[:3]
        nt.links.new(vc.outputs['Color'], mx.inputs[1]); nt.links.new(mx.outputs[0], inp)
    for im in bpy.data.images:
        if im.source == 'FILE' and im.packed_file: im.unpack(method='REMOVE')
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, 'dm_%s.blend' % name), compress=True)
    # ---- which tile is what: # wall or furniture, _ room, , door, d deck, g something standing on deck
    from mathutils.geometry import intersect_point_line
    H = next(o for o in bpy.data.objects if o.name.startswith('hull')); dg = bpy.context.evaluated_depsgraph_get(); g = {}
    def over(x, z, tx, tz): return max(0, min(x[1], tx + 1) - max(x[0], tx)) * max(0, min(z[1], tz + 1) - max(z[0], tz))
    C0, C1, R0, R1 = (math.floor(v) for v in (X0 + .07, X1 - .07, Z0 + .07, Z1 - .07))
    dt = math.floor((d0 + d1) / 2)
    for tx in range(math.floor(hx0) - 1, math.ceil(hx1) + 1):
        for tz in range(math.floor(-hy1) - 1, math.ceil(edge) + 1):
            n = 0
            for a in range(5):
                for c in range(5):
                    x, z = tx + .1 + .2 * a, tz + .1 + .2 * c; p = Vector((x, -z, 5.)) if side == 's' else Vector((z, x, 5.))
                    ok, loc, *_r = H.ray_cast(p, Vector((0, 0, -1))); n += ok and loc.z > -.12
            ch = 'd' if n >= (17 if tz > 0 else 20) else '.'
            if C0 <= tx <= C1 and R0 <= tz <= R1: ch = '#' if tx in (C0, C1) or tz in (R0, R1) else '_'
            if (tx, tz) == (dt, R1): ch = ','
            if ch == '_' and max([over((s[0], s[2]), (s[1], s[3]), tx, tz) for s in solids if s[5] > .35 and s[4] < 1.2 and s[5] - s[4] > .1] or [0]) > .34: ch = '#'
            if ch == 'd' and max([over((s[0], s[2]), (s[1], s[3]), tx, tz) for s in solids] or [0]) > .22: ch = 'g'
            g[(tx, tz)] = ch
    if side == 'e': g = {(z, -x - 1): c for (x, z), c in g.items()}
    xs, zs = [t[0] for t in g], [t[1] for t in g]; plan = [''.join(g[(x, z)] for x in range(min(xs), max(xs) + 1)) for z in range(min(zs), max(zs) + 1)]
    if (b, side) == ('fin', 'e'): i, r = 1 - min(xs), 4 - min(zs); plan[r] = plan[r][:i] + '#' + plan[r][i + 1:]      # the locker stands on the free floor
    door = (dt, R1) if side == 's' else (R1, -dt - 1); dp = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'data', 'boats.json'); D = json.load(open(dp)) if os.path.exists(dp) else {}
    D['dm_%s_%s' % (b, side)] = dict(x0=min(xs), z0=min(zs), door=door, cabin=[round(v, 2) for v in (X0, Z0, X1, Z1)], plan=plan)
    with open(dp, 'w') as f: f.write('{\n' + ',\n'.join(' %s: %s' % (json.dumps(a), json.dumps(c)) for a, c in sorted(D.items())) + '\n}\n')
    # ---- the pictures
    n0 = 'dm_%s_%s' % (b, side); c0 = [X0 - .05, Z0 - .05, X1 + .05, Z1 + .05]; c0 = c0 if side == 's' else [c0[1], -c0[2], c0[3], -c0[0]]
    J = [dict(out='%s_%s_shell' % (n0, paint), show=['far', 'near', 'roof'], clips=[[-30, -30, 30, 30, -.01, 30]], s=2, samples=20)]
    if lit: G = {'light': [1.0, .60, .26, 1.9, .9], 'lamp': [1.0, .62, .28, 3.0, 1.0]}; J = [dict(out=n0 + '_shell_glow', show=['far', 'near', 'roof'], clips=[[-30, -30, 30, 30, -.01, 30]], s=2, samples=20, glow=G), dict(out=n0 + '_gear_glow', show=['gear'], s=2, samples=20, glow=G)]
    elif paint == PAINTS[b + '_' + side][0]:
        J += [dict(out=n0 + '_side', show=['hull'], clips=[[-30, -30, 30, 30, -2, .0]], s=2, samples=20), dict(out=n0 + '_deck', show=['hull', 'back'], clips=[[-30, -30, 30, 30, -.02, 1.35]], s=2, samples=20), dict(out=n0 + '_hinten', show=['hull', 'far', 'inside'], clips=[c0 + [-.02, 9]], alone=1, rest='gone', s=2, samples=20),
              dict(out=n0 + '_front', show=['near'], clips=[[-30, -30, 30, 30, -.01, .42]], alone=1, rest='gone', s=2, samples=20), dict(out=n0 + '_rail', show=['rail'], s=2, samples=20), dict(out=n0 + '_gear', show=['gear'], s=2, samples=20)]
    json.dump(J, open(os.path.join(OUT, 'dm_%s.json' % name), 'w')); print('BOAT', name, 'door', door); print('\n'.join(plan))
names = [f'{k}_{p}' for k, v in PAINTS.items() for p in (*v, 'glow')]
for n in names:
    if not ONLY or n in ONLY: build(n)
