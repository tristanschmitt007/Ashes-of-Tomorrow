"""How people sit, lie and sleep (scripts/world/restsheet.gd, actor.gd settle(), ext/daily.gd, ext/sleep.gd): the figure
sits cross-legged, holds its hands to the fire, leans back, talks on a bench, crawls into its bed and breathes there.

usage: python art_sleep.py <glb> <figure id> [--frame 144] [--kind mummy|camp|blanket|rags] [--big 1.3] [--player] [--bag] [--only up,in:0] [--test cross:0,seat:1]
Writes one atlas assets/fx/rest_<id>.webp of cropped pictures and its line in assets/fx/rest.json:
  "s": times larger than on the map, "cells": [x, y, w, h, left, top] (left, top: from the ground point, the hip or the middle of
  the bag), "poses": {name: [first cell, pictures to move between, rows]}. Cell = first + row * pictures + number; 8 rows: the way it
  faces, 4 rows: along the tiles only (0, 2, 4, 6), 2 rows: in a bed (0, 6).
People: GROUND, BENCH, and lie, side, up (sitting up in it), bed, bunk (a blanket in a bed, on the upper bunk). --player: in (sitting up to lying down), lie,
side, bare (the same without a bag), kneel. --bag: the empty bag of the players, unrolled (rest_bedroll).
The cloth comes from bedding.py, the arms and fingers from art_tripo_chars.py. What the ground or the seat hides is left out,
and the shadow where somebody touches it is part of the picture. About 10 minutes for one of the people.
"""
import sys, os, json, math
A0 = sys.argv[1:]
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, 'art_tripo_chars.py')).read()
src = src.replace("and has('fire') and has('idle')", "and has('idle')").replace("set_clip('fire')", "set_clip('fire' if has('fire') else 'idle')")      # (the Hollows have never fired anything)
def arg(n, d=None): return A0[A0.index(n) + 1] if n in A0 else d
sys.argv = ['x', A0[0], A0[1], '--frame', arg('--frame', '144'), '--hands', '--extra']
__file__ = os.path.join(HERE, 'art_tripo_chars.py')
exec(compile(src[:src.index("\nif HANDS:\n    from mathutils.bvhtree")], 'chars', 'exec'), globals())      # the model, light, camera and pose helpers
from mathutils.bvhtree import BVHTree
from scipy import ndimage
import bmesh
sys.path.insert(0, HERE); import bedding as bed
OUTF = os.path.join(ROOT, 'assets', 'fx')
FW, FH, ANX, ANY = 208, 188, 104, 122
BIG = float(arg('--big', 1.0))                            # Oren: a larger bag
KIND = arg('--kind', 'mummy')                             # what this one sleeps in
SEAT_Z = 0.468

# ---- the figure without its backpack: what stands out behind the back is pressed flat, for it lies on it
B = arm.data.bones
sc.frame_set(0); ad.action = None
for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
bpy.context.view_layer.update()
sp_ = B['Spine01'].head_local; zlo = B['Hip'].head_local.z - 0.02; zhi = B['Head'].head_local.z + 0.02
for m in list(meshes):
    names = [g.name for g in m.vertex_groups]; mw = arm.matrix_world.inverted() @ m.matrix_world; mi = mw.inverted()
    tors = []
    for v in m.data.vertices:
        g = max(v.groups, key=lambda g_: g_.weight, default=None); n_ = names[g.group] if g else ''
        if any(t in n_ for t in ('Spine', 'Waist', 'Hip', 'Pelvis', 'Neck', 'Clavicle')):
            p = mw @ v.co
            if zlo < p.z < zhi: tors.append((v.index, p))
    fw = np.array([(p - sp_).dot(KF) for _, p in tors]); f98 = float(np.percentile(fw, 98)); back_ = min(0.075, 0.85 * f98)
    far = {i for (i, p), f_ in zip(tors, fw) if f_ < -back_}
    print('behind the back: %d of %d vertices, deepest %.3f, plane %.3f' % (len(far), len(tors), -fw.min(), back_), flush=True)
    for (i, p), f_ in zip(tors, fw):
        if i in far: m.data.vertices[i].co = mi @ (p + KF * (-back_ - f_ + (f_ + back_) * 0.06))

# ---- the ground space: metres, forward x, left y, up z, turned with the figure
gnd = bpy.data.objects.new('gnd', None); sc.collection.objects.link(gnd); gnd.parent = pivot
Rg = Matrix((KF, KL, KU)).transposed().to_4x4(); gnd.matrix_local = Rg
junk = []
def drop():
    for o in junk: bpy.data.objects.remove(o, do_unlink=True)
    junk.clear()
def into(o):
    sc.collection.objects.link(o); o.parent = gnd; o.matrix_parent_inverse = Matrix.Identity(4); junk.append(o); return o
def slab(x0, x1, y0, y1, z0, z1):
    """Something that hides what lies behind it and is not drawn itself."""
    me = bpy.data.meshes.new('b'); me.from_pydata([(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)], [], [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)])
    into(bpy.data.objects.new('b', me)).is_holdout = True

def skin():
    """The figure as it lies now, in the ground space: vertices and triangles."""
    V, T = _world_verts(); G = np.array(gnd.matrix_world.inverted()); return V @ G[:3, :3].T + G[:3, 3], np.array([[int(i) for i in t] for t in T])
FALLEN = {}
def cover(key, edge, breath=0.0, top=0.40, kind=None, in_bed=False):
    """The upper half over the figure (reckoned once for each pose)."""
    kind = kind or KIND
    if key not in FALLEN: V, T = skin(); FALLEN[key] = bed.fall(kind, V, T, edge, BIG, top=top, bed=in_bed)
    for o in bed.upper(kind, FALLEN[key], BIG, breath, in_bed): into(o)
    under(edge + 0.05, FALLEN[key], kind)
def under(edge, sim, kind):
    """What lies under the cloth or below the ground is cut away: no toe, robe or pack comes through."""
    dg = bpy.context.evaluated_depsgraph_get(); gi = gnd.matrix_world.inverted(); sewn = kind in ('mummy', 'camp')
    P = sim[0]; n, m_ = P.shape[:2]; idx = np.arange(n * m_).reshape(n, m_)
    q4 = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], -1).reshape(-1, 4)
    tree = BVHTree.FromPolygons([Vector(v) for v in P.reshape(-1, 3)], [tuple(int(i) for i in f) for f in q4]); up_ = Vector((0, 0, 1))
    for m in meshes:
        ev = m.evaluated_get(dg); me = bpy.data.meshes.new_from_object(ev, depsgraph=dg); me.transform(gi @ ev.matrix_world)
        co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
        gone = co[:, 2] < 0.012
        gone |= (co[:, 0] > edge + (0.0 if sewn else 0.08)) & ((np.abs(co[:, 1]) < bed.half(kind, co[:, 0], BIG) + (0.07 if sewn else 0.0)) | (co[:, 0] > 0.1))
        for i in np.flatnonzero((co[:, 0] > edge) & (co[:, 2] >= 0.012)):
            p_ = Vector(co[i]); top_ = tree.ray_cast(Vector((p_.x, p_.y, 3.0)), -up_)[0]
            if top_ is None: gone[i] = gone[i] and p_.z < 0.28; continue
            g_ = me.vertices[int(i)].groups; b_ = m.vertex_groups[max(g_, key=lambda q: q.weight).group].name.lower() if len(g_) else ''
            free = any(w in b_ for w in ('head', 'neck', 'arm', 'hand', 'eye', 'facial', 'pinky', 'ring', 'mid1', 'mid2', 'mid3', 'index', 'thumb', 'clavicle', 'shoulder', 'spine02', 'spine2', 'chest'))
            if p_.z > top_.z + 0.05 and p_.z > 0.28: gone[i] = not free   # a face, an arm or a hand over the cloth stays, the skirt of a coat does not
            else: gone[i] = gone[i] or p_.z < top_.z + 0.05               # below it, or poking out of it
        bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(gone[v.index] for v in f.verts)], context='FACES')
        seen = set()                                                      # a chip of a strap or a pocket that hangs in the air over the bed goes, too
        for v0 in list(bm.verts):
            if v0 in seen or not v0.link_faces: continue
            isle, todo = [], [v0]; seen.add(v0)
            while todo:
                v_ = todo.pop(); isle.append(v_)
                for e_ in v_.link_edges:
                    w_ = e_.other_vert(v_)
                    if w_ not in seen: seen.add(w_); todo.append(w_)
            if len(isle) < 400 and all(q.co.x > edge for q in isle): bmesh.ops.delete(bm, geom=isle, context='VERTS')
        bm.to_mesh(me); bm.free()
        into(bpy.data.objects.new('cut', me)); m.hide_render = True

# ---- poses
hipb = arm.pose.bones[hipn]
def kmove(v):
    hipb.matrix = Matrix.Translation(v) @ hipb.matrix; kupd()
def kleg(side, at, pole, toe=None):
    """The ankle of that leg to `at` (armature space), the knee towards pole, the foot along toe."""
    th, ca, fo = pbn[side + '_Thigh'], pbn[side + '_Calf'], pbn[side + '_Foot']
    s_ = th.head.copy(); l1 = (ca.head - s_).length; l2 = (fo.head - ca.head).length
    v = at - s_; dist = max(abs(l1 - l2) + 1e-4, min((l1 + l2) * 0.998, v.length)); n = v.normalized()
    a1 = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist); h_ = math.sqrt(max(0.0, l1 * l1 - a1 * a1))
    p_ = pole - n * pole.dot(n); p_ = p_.normalized() if p_.length > 1e-5 else n.orthogonal().normalized()
    r_ = (ca.head - s_).rotation_difference(n * a1 + p_ * h_); th.matrix = Matrix.Translation(s_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-s_) @ th.matrix; kupd()
    e_ = ca.head.copy(); r_ = (fo.head - e_).rotation_difference(s_ + n * dist - e_)
    ca.matrix = Matrix.Translation(e_) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-e_) @ ca.matrix; kupd()
    if toe is not None:
        f0 = fo.head.copy(); d_ = pbn[side + '_ToeBase'].head - f0; r_ = d_.rotation_difference(toe)
        fo.matrix = Matrix.Translation(f0) @ r_.to_matrix().to_4x4() @ Matrix.Translation(-f0) @ fo.matrix; kupd()
def W(x, y, z):                                         # metres in the ground space -> armature space (the hip is over the ground point)
    return ORG + (KF * x + KL * y + KU * z) / S
ORG = Vector()
def stand():
    global ORG
    kbody('idle', _ilo2); h_ = bone_pos(hipn); ORG = Vector((h_.x, h_.y, 0.0))
HIPX = -0.02
def sleeper(p, breath=0.0, bare=False):
    """p: 0 sitting upright, 1 lying. bare: without a bag, so lower, the hands on the belly."""
    def fn():
        stand(); e = p * p * (3 - 2 * p)
        kturn(hipn, -(14 + 73 * e), KL)
        kmove(W(HIPX, 0, 0.165 - 0.025 * e - (0.03 if bare else 0)) - hipb.head)
        # upright: the back is bent, the head looks ahead; lying: the head is raised by the pillow
        kturn('Waist', 14 * (1 - e) + 3 * breath, KL); kturn('Spine01', 10 * (1 - e) + 4 * e, KL); kturn('Head', 6 * (1 - e) + (8 if bare else 20) * e, KL); kturn('Head', 14 * e, KU)
        for sd, s_ in (('L', 1), ('R', -1)):
            kleg(sd, W(0.76 + 0.09 * e, s_ * (0.12 - 0.02 * e), 0.10), KU + KL * s_ * 0.5, KU * 0.12 + KF * 0.75 + KL * s_ * 0.65)
            sit = W(0.30, s_ * 0.16, 0.30); prop = W(-0.30, s_ * 0.33, 0.10); lie = W(-0.10, s_ * 0.10, 0.27 + 0.01 * breath) if bare else W(0.02, s_ * 0.21, 0.17)
            at = sit.lerp(prop, min(1, e * 2)) if e < 0.5 else prop.lerp(lie, (e - 0.5) * 2)
            khand(sd, at, KF * 0.8 - KU * 0.4 - KL * s_ * (0.2 + 0.5 * e), KL * -s_, KU * -0.2 + KL * s_ - KF * 0.5, 'loose')
    return fn
def on_side(s_=1):
    """Asleep on the side, the knees drawn up a little, one hand under the head, the other before the chest."""
    def fn():
        stand(); kturn(hipn, -88, KL); kturn(hipn, 76 * s_, KF)
        fr = KL * s_ if (KL * s_).dot(hipb.matrix.to_3x3() @ (hipb.bone.matrix_local.to_3x3().inverted() @ KF)) > 0 else -KL * s_      # where the belly points now
        for b_, d_ in (('Waist', 8), ('Spine01', 8), ('Head', 10)):
            kturn(b_, d_ if fr.dot(KL * s_) > 0 else -d_, KU * s_)
        kmove(W(HIPX, 0, 0.205) - hipb.head)
        hd_ = pbn['Head'].head - hipb.head; kturn(hipn, -math.degrees(math.atan2(hd_.dot(KL), -hd_.dot(KF))) * -1, KU)                # the head comes to lie on the pillow
        off = (pbn['Head'].head - ORG).dot(KL) * S; kmove(-KL * (off / S) - fr * (0.05 / S))
        lo_, up_ = ('L', 'R') if (pbn['R_Upperarm'].head - pbn['L_Upperarm'].head).dot(KU) > 0 else ('R', 'L')
        kleg(lo_, W(0.74, 0, 0.09) + fr * (0.00 / S), fr + KF * 0.2, KF * 0.6 + fr * 0.7)
        kleg(up_, W(0.64, 0, 0.17) + fr * (0.10 / S), fr + KF * 0.1, KF * 0.6 + fr * 0.7)
        khand(lo_, W(-0.62, 0, 0.12) + fr * (0.15 / S), -KF * 0.7 + fr * 0.2, KU, fr + KF * 0.4 - KU * 0.6, 'loose')
        khand(up_, W(-0.50, 0, 0.10) + fr * (0.22 / S), fr * 0.5 - KU * 0.6 - KF * 0.4, KF, fr * 0.6 + KU * 0.3 + KF * 0.9, 'loose')
    return fn

def kneeler(p, reach):
    """p: 0 standing, 1 on both knees; reach: how far ahead the hands are."""
    def fn():
        stand(); h0_ = hipb.head.copy(); e = p
        kturn(hipn, 22 * e, KL); kmove(W(-0.16 * e, 0, (1 - e) * (h0_ - ORG).dot(KU) * S + e * 0.52) - hipb.head)
        kturn('Waist', 20 * e + 14 * reach * e, KL); kturn('Head', -14 * e, KL)
        for sd, s_ in (('L', 1), ('R', -1)):
            kn = e if sd == 'R' else max(0.0, e * 1.35 - 0.35)
            kleg(sd, W(-0.02 * (1 - kn) - 0.50 * kn, s_ * 0.12, 0.13 - 0.02 * kn), KF + KL * s_ * 0.3 - KU * 0.3 * kn, KF * (1 - kn) - KU * (0.35 + 0.6 * kn) - KF * 0.25 * kn)
            khand(sd, W(0.10 + 0.25 * e + 0.32 * reach, s_ * (0.26 - 0.04 * e), 0.75 * (1 - e) + 0.20 * e), KF * 0.8 - KU * 0.6, KL * -s_, KL * s_ - KF * 0.4 + KU * 0.1, 'loose')
    return fn

GROUND = {'cross': 3, 'fire': 3, 'warm': 3, 'back': 2, 'doze': 2, 'down': 2}      # how somebody sits on the ground, and how many pictures it has to move between
BENCH = {'seat': 3, 'lean': 3, 'talk': 3, 'drop': 2}                               # the same on a bench or chair; down, drop: on the way down
def sitter(how, k=0):
    """Pose number k of that way to sit: the hip over the ground point, the hands where they rest."""
    def fn():
        stand(); high = how in BENCH; h0_ = (hipb.head - ORG).dot(KU) * S
        def torso(lean, waist, spine, head, turn=0.0, tilt=0.0):
            kturn(hipn, lean, KL); kturn('Waist', waist, KL); kturn('Spine01', spine, KL); kturn('Head', head, KL)
            if turn: kturn('Head', turn * 0.75, KU); kturn('Spine01', turn * 0.25, KU)
            if tilt: kturn('Head', tilt, KF)
        def legs(pts):                                             # (ankle x, y, z, pole forward, out, up, toe out, toe down) for the left and the right
            for sd, s_, (x, y, z, pf, po, pu, to, td) in zip('LR', (1, -1), pts): kleg(sd, W(x, s_ * y, z), KF * pf + KL * s_ * po + KU * pu, KF * (1 - abs(to) * 0.4) + KL * s_ * to - KU * td)
        def hands(pts):                                            # (x, y, z), fingers along, palm
            for sd, s_, (at, fd, pm, el) in zip('LR', (1, -1), pts):
                m_ = lambda v: KF * v[0] + KL * s_ * v[1] + KU * v[2]
                khand(sd, W(at[0], s_ * at[1], at[2]), m_(fd), m_(pm), m_(el), 'loose')
        hz = 0.105 if not high else SEAT_Z + 0.088
        br = (0, 1.5, 0.5)[k]
        if how == 'cross':                                         # cross-legged, the forearms on the thighs
            torso(-6, 13 - br, 11 + (4 if k == 2 else 0), -6 + (6 if k == 2 else 0), (0, 24, -10)[k]); kmove(W(-0.02, 0, hz) - hipb.head)
            legs(((0.27, -0.06, 0.075, 0.55, 1.0, 0.12, -0.9, 0.1), (0.35, -0.02, 0.07, 0.55, 1.0, 0.10, -0.9, 0.1)))
            a = ((0.36, 0.24, 0.235), (0.6, -0.45, -0.25), (0.15, -0.2, -1.0), (-0.5, 0.8, -0.2))
            b = ((0.30, 0.05, 0.20), (0.5, -0.8, 0.0), (0.0, -0.2, 1.0), (-0.5, 0.8, -0.2))
            hands((a, a) if k != 2 else (a, b))
        elif how == 'fire':                                        # the arms round the knees
            torso(-10, 22 - br, 14, -14 + (3 if k == 2 else 0), (0, -22, 12)[k], (0, 0, 7)[k]); kmove(W(-0.03, 0, hz) - hipb.head)
            legs(((0.40, 0.12, 0.10, 0.15, 0.16, 1.0, 0.28, 0.10), (0.46, 0.13, 0.10, 0.15, 0.20, 1.0, 0.34, 0.10)))
            hands((((0.41, 0.03, 0.335), (0.25, -0.95, -0.15), (-0.8, -0.1, 0.1), (-0.4, 0.8, -0.4)), ((0.44, 0.03, 0.29), (0.25, -0.95, -0.15), (-0.8, -0.1, 0.1), (-0.4, 0.8, -0.4))))
        elif how == 'warm':                                        # the hands to the flames
            torso(-4, 22 + (3, 0, 5)[k], 16, -14, (0, 8, 0)[k]); kmove(W(-0.03, 0, hz) - hipb.head)
            legs(((0.44, 0.17, 0.10, 0.10, 0.42, 1.0, 0.35, 0.10), (0.36, 0.18, 0.10, 0.10, 0.50, 1.0, 0.40, 0.10)))
            y, z, x = ((0.13, 0.42, 0.56), (0.035, 0.40, 0.50), (0.15, 0.36, 0.60))[k]
            fd = (0.9, -0.15, 0.35) if k != 1 else (0.95, -0.1, 0.25); pm = (0.35, -0.1, -0.9) if k != 1 else (0.0, -1.0, 0.0)
            q = ((x, y, z), fd, pm, (-0.3, 0.7, -0.7)); hands((q, q))
        elif how == 'back':                                        # leaning back on the hands, one leg stretched out
            torso(-30, 8, 10, 10 + (0, -8)[k], (0, 26)[k]); kmove(W(0.0, 0, hz) - hipb.head)
            legs(((0.86, 0.13, 0.085, 0.0, 0.35, 1.0, 0.45, -0.75), (0.50, 0.13, 0.10, 0.1, 0.22, 1.0, 0.30, 0.10)))
            q = ((-0.33, 0.24, 0.075), (-0.75, 0.5, -0.1), (0, 0, -1.0), (-0.9, 0.35, 0.3)); hands((q, q if k == 0 else ((0.26, 0.17, 0.40), (0.8, -0.2, -0.45), (0.0, -0.2, -1.0), (-0.5, 0.8, -0.3))))
        elif how == 'doze':                                        # asleep over the knees
            torso(-8, 27 - br * 1.4, 19, 24 - br, 0, 6); kmove(W(-0.03, 0, hz) - hipb.head)
            legs(((0.40, 0.12, 0.10, 0.15, 0.14, 1.0, 0.28, 0.10), (0.43, 0.12, 0.10, 0.15, 0.18, 1.0, 0.30, 0.10)))
            hands((((0.37, -0.04, 0.44), (0.2, -1.0, 0.0), (0.0, 0.0, -1.0), (0.1, 1.0, -0.2)), ((0.40, -0.04, 0.47), (0.2, -1.0, 0.0), (0.0, 0.0, -1.0), (0.1, 1.0, -0.2))))
        elif how == 'down':                                        # stooping, then a hand on the ground
            torso((38, 16)[k], (18, 14)[k], (10, 10)[k], (-20, -10)[k]); kmove(W((-0.10, -0.10)[k], 0, (0.60, 0.33)[k]) - hipb.head)
            legs((((0.12, 0.13, 0.11, 0.9, 0.25, 0.5, 0.25, 0.10), (0.02, 0.14, 0.13, 0.9, 0.3, 0.4, 0.25, 0.25)), ((0.30, 0.14, 0.10, 0.4, 0.25, 1.0, 0.25, 0.10), (0.24, 0.15, 0.11, 0.4, 0.3, 1.0, 0.25, 0.10)))[k])
            kn = ((0.34, 0.17, 0.50), (0.5, -0.2, -0.8), (-0.2, -0.3, -0.9), (-0.6, 0.6, 0.2)); hands((kn, (((-0.02, 0.30, 0.38), (0.2, 0.2, -1.0), (-0.9, 0.0, -0.3), (-0.8, 0.5, 0.2)), ((-0.24, 0.30, 0.08), (0.2, 0.8, -0.3), (0, 0, -1.0), (-0.9, 0.3, 0.3)))[k]))
        elif how == 'seat':                                        # upright, the hands on the thighs
            torso(-5, 8 - br, 7, -2 + (0, 0, 10)[k], (0, 28, -6)[k]); kmove(W(-0.02, 0, hz) - hipb.head)
            legs(((0.40, 0.15, 0.10, 1.0, 0.25, 0.7, 0.32, 0.10), (0.31, 0.17, 0.11, 1.0, 0.32, 0.7, 0.36, 0.13)))
            a = ((0.29, 0.15, SEAT_Z + 0.185), (0.85, -0.35, -0.1), (0.05, -0.1, -1.0), (-0.6, 0.7, -0.1)); b = ((0.21, 0.13, SEAT_Z + 0.19), (0.7, -0.6, -0.05), (0.05, -0.1, -1.0), (-0.6, 0.7, -0.1)); hands((a, b))
        elif how == 'lean':                                        # the elbows on the knees, the hands folded
            torso(12 + (0, 1, -3)[k], 20 - br, 12, -22 + (0, 4, 10)[k], (0, 14, 0)[k]); kmove(W(-0.02, 0, hz) - hipb.head)
            legs(((0.37, 0.19, 0.10, 1.0, 0.32, 0.7, 0.36, 0.10), (0.33, 0.20, 0.10, 1.0, 0.36, 0.7, 0.40, 0.10)))
            y = (0.030, 0.030, 0.045)[k]; q = ((0.55, y, SEAT_Z + 0.11 + (0, 0, 0.03)[k]), (0.55, -0.55, -0.5), (0.1, -1.0, 0.2), (-0.5, 0.75, -0.6)); hands((q, q))
        elif how == 'talk':                                        # turned to the neighbour, one hand speaks
            torso(-3, 7, 6, -2, (34, 26, 38)[k], (0, 4, -3)[k]); kmove(W(-0.02, 0, hz) - hipb.head)
            legs(((0.38, 0.17, 0.10, 1.0, 0.35, 0.7, 0.42, 0.10), (0.40, 0.13, 0.10, 1.0, 0.18, 0.7, 0.20, 0.10)))
            a = ((0.27, 0.16, SEAT_Z + 0.185), (0.85, -0.35, -0.1), (0.05, -0.1, -1.0), (-0.6, 0.7, -0.1))
            b = (((0.38, 0.12, SEAT_Z + 0.36), (0.8, -0.1, 0.45), (0.1, -0.5, 0.85), (-0.5, 0.6, -0.7)), ((0.34, 0.24, SEAT_Z + 0.44), (0.65, 0.35, 0.65), (0.4, -0.3, 0.8), (-0.4, 0.7, -0.7)), ((0.28, 0.12, SEAT_Z + 0.20), (0.8, -0.4, 0.0), (0.05, -0.1, -1.0), (-0.6, 0.7, -0.1)))[k]; hands((a, b))
        elif how == 'drop':                                        # half standing, half sitting
            torso((40, 26)[k], (12, 12)[k], 8, (-24, -16)[k]); kmove(W((-0.04, -0.03)[k], 0, (0.76, 0.62)[k]) - hipb.head)
            legs(((0.24, 0.15, 0.10, 1.0, 0.25, 0.5, 0.30, 0.10), (0.18, 0.16, 0.11, 1.0, 0.30, 0.5, 0.34, 0.12)))
            q = ((0.30, 0.17, (0.74, 0.68)[k]), (0.7, -0.3, -0.6), (-0.1, -0.2, -0.9), (-0.7, 0.6, 0.1)); hands((q, q))
    return fn

def setpose(fn, k_):
    HINT.clear()
    for b in arm.pose.bones: b.matrix_basis = Matrix.Identity(4)
    fn(); arm.location = (-S * ORG.x, -S * ORG.y, 0); arm.rotation_euler = (0, 0, 0); arm.scale = (S, S, S)
    pivot.rotation_euler = (0, 0, -math.radians(k_ * 45) + math.radians(YAW)); kupd()
def show(fig, pad=None):
    for m in meshes: m.hide_render = not fig
    if pad: into(bed.pillow(pad, BIG)); into(bed.lower(pad, BIG))

# ---- pictures
sc.render.resolution_x, sc.render.resolution_y = FW * SS, FH * SS
cam_d.sensor_fit = 'HORIZONTAL'; cam_d.ortho_scale = FW / PX
cam.location = up * ((ANY - FH / 2) / PX) + right * ((FW / 2 - ANX) / PX) + back * 20
import tempfile
tmpf = os.path.join(tempfile.gettempdir(), 'rest_%s.png' % out_id)
def touch(P, face, planes):
    """The soft dark where something touches the ground or the seat. planes: (height, reach above it, how dark, None or the box x0, x1, y0, y1)."""
    st = 0.02; n = 150; out = np.zeros((FH * SS, FW * SS), np.float32); yy, xx = np.mgrid[0:FH * SS, 0:FW * SS].astype(np.float32); a = -math.radians(face * 45)
    for z, reach, dark, lim in planes:
        q = P[(P[:, 2] > z - 0.12) & (P[:, 2] < z + reach)]
        if not len(q): continue
        w_ = 1 - np.clip((q[:, 2] - z) / reach, 0, 1); H = np.zeros((n, n), np.float32); i = (q[:, 0] / st + n / 2).astype(int); j = (q[:, 1] / st + n / 2).astype(int); ok = (i >= 0) & (j >= 0) & (i < n) & (j < n)
        np.maximum.at(H, (i[ok], j[ok]), w_[ok]); H = ndimage.grey_closing(H, size=(5, 5)); H = np.maximum(ndimage.gaussian_filter(H, 2.6), 0.75 * ndimage.gaussian_filter(H, 5.0))
        sx = (xx / SS - ANX) / 48; sy = (yy / SS - ANY + z * 58.8) / 24; X, Y = (sx + sy) / 2, (sy - sx) / 2                                   # the map under this point of the picture
        c, s_ = math.cos(a), math.sin(a); fx = X * c - Y * s_; fy = -(X * s_ + Y * c)                                                      # ahead of the figure and to its left
        A = ndimage.map_coordinates(H, [fx / st + n / 2, fy / st + n / 2], order=1, cval=0.0) * dark
        if lim is not None: A *= (fx > lim[0]) & (fx < lim[1]) & (fy > lim[2]) & (fy < lim[3])
        out = np.maximum(out, A)
    return np.clip(out * 1.35, 0, 0.62)
def shot(face, planes):
    """Renders what is set up; the contact shadow lies under it."""
    sc.render.filepath = tmpf; bpy.ops.render.render(write_still=True); im = np.asarray(Image.open(tmpf).convert('RGBA'), np.float32) / 255
    V = []
    dg = bpy.context.evaluated_depsgraph_get(); gi = np.array(gnd.matrix_world.inverted())
    for o in [m for m in meshes if not m.hide_render] + [o for o in junk if not o.is_holdout]:
        me = o.evaluated_get(dg).to_mesh(); co = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', co); M = gi @ np.array(o.evaluated_get(dg).matrix_world); V.append(co.reshape(-1, 3) @ M[:3, :3].T + M[:3, 3]); o.evaluated_get(dg).to_mesh_clear()
    sh = touch(np.concatenate(V), face, planes) if planes else np.zeros(im.shape[:2], np.float32)
    a = im[..., 3]; al = a + sh * (1 - a); rgb = im[..., :3] * (a / np.maximum(al, 1e-4))[..., None]
    return Image.fromarray((np.concatenate([rgb, al[..., None]], -1) * 255 + 0.5).astype(np.uint8), 'RGBA')

FLOOR = (0.0, 0.16, 0.85, None)
def p_ground(how):
    def f(face, k): setpose(sitter(how, k), face); show(True); slab(-3, 3, -3, 3, -0.02, 0.0); return [FLOOR]
    return f
def p_bench(how):
    def f(face, k):
        setpose(sitter(how, k), face); show(True); slab(-3, 3, -3, 3, -0.02, 0.0)
        if how != 'drop': slab(-0.29, 0.17, -1.5, 1.5, SEAT_Z - 0.05, SEAT_Z - 0.003)
        return [FLOOR] + ([(SEAT_Z, 0.13, 0.8, (-0.29, 0.17, -0.6, 0.6))] if how != 'drop' else [])
    return f
def air(k): return (0.0, 0.016)[k]                        # breathing out and in
def p_lie(face, k): setpose(sleeper(1.0), face); show(True, KIND); cover('lie', -0.36 * BIG, air(k)); return [FLOOR]
def p_side(face, k):
    s_ = 1 if face in (0, 6) else -1                       # the face to the camera
    setpose(on_side(s_), face); show(True, KIND); cover('side%d' % s_, -0.34 * BIG, air(k), 0.5); return [FLOOR]
def p_up(face, k): setpose(sleeper(0.0), face); show(True, KIND); cover('up', 0.10 * BIG, 0.0, 0.47); return [FLOOR]
def p_bed(bars, ladder=False):
    """Under a blanket on a mattress; the bars at both ends of the bed (post height, rails: metres above the mattress) stand before it."""
    def f(face, k):
        setpose(sleeper(1.0), face); show(True); cover('bed', -0.36 * BIG, air(k), 0.40, 'blanket', True)
        for x, h, rails, w_ in bars:
            for y in (-0.4, 0.4): slab(x - w_, x + w_, y - w_, y + w_, -0.5, h)
            for z in rails: slab(x - 0.014, x + 0.014, -0.4, 0.4, z - 0.014, z + 0.014)
            if len(rails) > 1:
                for y in (-0.24, -0.08, 0.08, 0.24): slab(x - 0.009, x + 0.009, y - 0.009, y + 0.009, rails[1], rails[0])
        if ladder:
            for x in (0.5, 0.8): slab(x - 0.014, x + 0.014, 0.425, 0.62, -0.5, 0.21)
        return []
    return f
def p_in(face, k):
    p = k / 5.0; e = p * p * (3 - 2 * p); setpose(sleeper(p), face); show(True, KIND); cover('in%d' % k, (0.10 - 0.46 * e) * BIG, 0.0, 0.47 - 0.07 * e); return [FLOOR]
def p_bare(face, k): setpose(sleeper(min(1.0, k / 5.0), (0, 0, 0, 0, 0, 0, 1.0)[k], True), face); show(True); slab(-3, 3, -3, 3, -0.02, 0.0); return [FLOOR]
def p_kneel(face, k): setpose(kneeler(*[(0.5, 0.0), (1.0, 0.0), (1.0, 0.5), (1.0, 1.0)][k]), face); show(True); slab(-3, 3, -3, 3, -0.02, 0.0); return [FLOOR]
def p_roll(face, k):
    setpose(stand, face); show(False)
    if k < 5:
        for o in bed.rolled(KIND, k / 5.0, BIG): into(o)
    else:
        show(False, KIND)
        if 'empty' not in FALLEN: b_ = np.array([[x, y, z] for x in (-0.2, 0.8) for y in (-0.1, 0.1) for z in (0.0, 0.05)], float); FALLEN['empty'] = bed.fall(KIND, b_, np.array([[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]), -0.40 * BIG, BIG)
        for o in bed.upper(KIND, FALLEN['empty'], BIG): into(o)
    return [FLOOR]
PLAN = [(h, n, 8, p_ground(h)) for h, n in GROUND.items()] + [(h, n, 4, p_bench(h)) for h, n in BENCH.items()] + [('up', 1, 4, p_up), ('left', 1, 4, lambda face, k: p_roll(face, 5)), ('lie', 2, 4, p_lie), ('side', 2, 4, p_side), ('bed', 2, 2, p_bed([(-0.92, 0.47, (0.39, 0.11), 0.024), (0.92, 0.21, (0.13, -0.15), 0.024)])),
                                                                       ('bunk', 2, 2, p_bed([(-0.94, 0.39, (0.31,), 0.025), (0.94, 0.39, (0.31,), 0.025)], True))]
if '--player' in A0: PLAN = [('kneel', 4, 8, p_kneel), ('in', 6, 4, p_in), ('lie', 2, 4, p_lie), ('side', 2, 4, p_side), ('bare', 7, 4, p_bare)]
if '--bag' in A0: PLAN = [('roll', 6, 4, p_roll)]
FACES = {8: list(range(8)), 4: [0, 2, 4, 6], 2: [0, 6]}

if '--test' in A0:                                        # a sheet to look at: these pictures, all their rows
    want = [q.split(':') for q in arg('--test').split(',')]; rows_ = max(r for h, n, r, f in PLAN if h in [q[0] for q in want]); rows_ = min(rows_, int(arg('--rows', 8)))
    im = Image.new('RGBA', (FW * SS * len(want), FH * SS * rows_), (92, 84, 70, 255))
    for c, (h, k) in enumerate(want):
        n, rr, f = [(n, r, f) for h_, n, r, f in PLAN if h_ == h][0]
        for r in range(min(rr, rows_)): pl = f(FACES[rr][r], int(k)); im.alpha_composite(shot(FACES[rr][r], pl), (c * FW * SS, r * FH * SS)); drop()
    im.convert('RGB').save('/tmp/rest_%s.jpg' % out_id, quality=90); print('done', out_id); sys.exit()

cells, poses = [], {}
ONLY = arg('--only', '').split(',') if '--only' in A0 else []      # --only up,in:0: these poses (or one picture of a pose) anew, the others as they are on the sheet
if ONLY:
    old_n = 'rest_bedroll' if '--bag' in A0 else 'rest_' + out_id; old_m = json.load(open(os.path.join(OUTF, 'rest.json')))[old_n]; old_s = Image.open(os.path.join(OUTF, old_n + '.webp')).convert('RGBA')
for name, n, rr, f in PLAN:
    poses[name] = [len(cells), n, rr]
    for face in FACES[rr]:
        for k in range(n):
            if ONLY and name not in ONLY and '%s:%d' % (name, k) not in ONLY:
                x, y, w_, h_, l_, t_ = old_m['cells'][old_m['poses'][name][0] + FACES[rr].index(face) * n + k]; cells.append((old_s.crop((x, y, x + w_, y + h_)), l_, t_)); continue
            im = shot(face, f(face, k)); drop(); a = np.asarray(im)[..., 3] > 3; ys, xs = np.flatnonzero(a.any(1)), np.flatnonzero(a.any(0))
            x0, y0 = max(0, xs[0] - 2), max(0, ys[0] - 2); w_, h_ = (xs[-1] + 3 - x0 + 3) // 4 * 4, (ys[-1] + 3 - y0 + 3) // 4 * 4; cells.append((im.crop((x0, y0, x0 + w_, y0 + h_)), int(x0 - ANX * SS), int(y0 - ANY * SS)))
    print(name, len(cells), flush=True)
# side by side on one sheet, the tall ones first
area = sum(c[0].width * c[0].height for c in cells); W_ = min(4096, max(512, int(math.sqrt(area * 1.05)) // 256 * 256 + 256)); at = [None] * len(cells); x = y = row_h = 0
for i in sorted(range(len(cells)), key=lambda i: (-cells[i][0].height, -cells[i][0].width)):
    c = cells[i][0]
    if x + c.width > W_: x = 0; y += row_h; row_h = 0
    at[i] = (x, y); x += c.width; row_h = max(row_h, c.height)
sheet = Image.new('RGBA', (W_, (y + row_h + 3) // 4 * 4), (0, 0, 0, 0))
for c, p in zip(cells, at): sheet.paste(c[0], p)
name = 'rest_bedroll' if '--bag' in A0 else 'rest_' + out_id
os.makedirs(OUTF, exist_ok=True); sheet.save(os.path.join(OUTF, name + '.webp'), 'WEBP', quality=96 if ONLY else 93, method=4, alpha_quality=100)
import fcntl
with open(os.path.join(tempfile.gettempdir(), 'rest.lock'), 'w') as lk:
    fcntl.flock(lk, fcntl.LOCK_EX); mp = os.path.join(OUTF, 'rest.json'); man = json.load(open(mp)) if os.path.exists(mp) else {}
    man[name] = {'s': SS, 'poses': poses, 'cells': [[*p, c[0].width, c[0].height, c[1], c[2]] for c, p in zip(cells, at)]}
    with open(mp, 'w') as fh: fh.write('{\n' + ',\n'.join('"%s": %s' % (k, json.dumps(man[k], separators=(',', ':'))) for k in sorted(man)) + '\n}\n')
print('done', name, sheet.size, len(cells))
