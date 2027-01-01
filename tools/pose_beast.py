"""Movements for four-legged creatures whose model came with a walk alone (or with nothing but a skeleton).
Used by tools/art_tripo_chars.py --pose <kind>. Nothing of the clip in the file is used: every frame is posed here, from the rest
pose of the skeleton. A pose says where the body is, how the back, neck, head, jaw and tail are bent, and where each foot stands;
the legs are then worked out from the feet (two bones, the knee keeps to the side it bends to at rest), so that a foot on the ground
stays there, flat, while the body moves over it.
Axes of the model: +x forward, +y left, +z up. All lengths are in units of the model, all angles in degrees.
  pitch > 0 nose down    yaw > 0 to the left    roll > 0 left side up    heel > 0 heel (or wrist) up    toe > 0 tips down
  foot: x, y, z from its place at rest; b = 1: that place moves with the body (a leg in the air, a dead animal)
z = 0 means that the lowest point of the skin of that foot touches the ground, however heel and toes are turned (_settle looks after that).
plant: how a front (f) or hind foot (h) has to be turned to lie flat when the model stands on its claw tips; spread: the toes apart."""
import math
import bpy
import numpy as np
from mathutils import Matrix, Vector, Quaternion

# hip: the part of the body a leg hangs from follows by itself. leg = (upper bone, lower bone, foot, toes or None[, shoulder blade])
KIND = {
    "lurker": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::0_Right_Limb_0"], neck=["bone_4", "tripo::Head_0"], head="tripo::Head_1", jaw="tripo::Head_2",
                   tail=["bone_77", "bone_78", "bone_79", "bone_80"], center=(-.02, 0, .42),
                   legs=dict(fl=("bone_32", "bone_33", "bone_34", ["bone_35", "bone_37", "bone_40", "bone_43", "bone_46"], "bone_31"), fr=("bone_15", "bone_16", "bone_17", ["bone_18", "bone_20", "bone_23", "bone_26"], "bone_14"),
                             hl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                   plant=dict(f=dict(heel=-40, toe=-10, curl=-6, spread=.25), h=dict(heel=-8, toe=0, curl=0)),
                   damp={"bone_29": .55, "bone_49": .3, "bone_62": .45, "bone_75": .6}, moves="lurker"),
    "hound": dict(root="tripo::Root", spine=["tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Head_0", "tripo::Head_1"], head="tripo::Head_2", jaw=None,
                  tail=["bone_36", "bone_37", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2", "tripo::1_Left_Limb_0"], center=(-.02, 0, .40),
                  # its right front leg came without bones: they are mirrored from the left one
                  graft=dict(at=0.0, bones={"tripo::0_Right_Limb_0": "tripo::Spine_2", "tripo::0_Right_Limb_1": None, "tripo::0_Right_Limb_2": None, "tripo::0_Right_Limb_3": None, "tripo::0_Right_Limb_4": None, "tripo::0_Right_Limb_5": None, "bone_9": None, "bone_11": None, "bone_12": None}),
                  legs=dict(fl=("tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::0_Right_Limb_4", "tripo::0_Right_Limb_0"), fr=("m_tripo::0_Right_Limb_1", "m_tripo::0_Right_Limb_2", "m_tripo::0_Right_Limb_3", "m_tripo::0_Right_Limb_4", "m_tripo::0_Right_Limb_0"),
                            hl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                  damp={}, moves="hound"),
    "rat": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Head_0", "tripo::Head_1"], head="tripo::Head_2", jaw="bone_14",
                tail=["bone_2", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2", "bone_6"], center=(-.03, -.05, .34),
                legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "bone_17"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::Spine_3"),
                          hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                damp={}, drag=.30, moves="rat"),
    "brass": dict(root="tripo::Root", spine=["tripo::Spine_1", "tripo::Spine_2"], neck=["bone_4", "tripo::Head_0"], head="tripo::Head_1", jaw=None,
                  tail=["bone_32", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2"], center=(-.04, 0, .44),
                  legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "tripo::Spine_3"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "bone_17"),
                            hl=("bone_24", "bone_25", "bone_26", "bone_27"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                  copy={"tripo::1_Left_Limb_0": "bone_24", "tripo::1_Left_Limb_1": "bone_25", "tripo::1_Left_Limb_2": "bone_26"},
                  damp={"bone_16": .5, "bone_23": .5}, moves="brass"),
    "tusker": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Spine_3", "tripo::Spine_4"], head="tripo::Head_0", jaw=None,
                   tail=["bone_27", "bone_28", "tripo::Tail_0", "bone_30"], center=(-.06, 0, .38), graft=dict(at=-.02, bones={"tripo::1_Left_Limb_2": "tripo::1_Right_Limb_1", "tripo::1_Left_Limb_3": None}),
                   legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "bone_4"), fr=("tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::0_Right_Limb_4", "tripo::0_Right_Limb_0"),
                             hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "m_tripo::1_Left_Limb_2", "m_tripo::1_Left_Limb_3")),
                   damp={}, moves="tusker"),
    "bear": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Spine_3", "tripo::Head_0"], head="tripo::Head_1", jaw=None, tail=[], center=(-.08, -.01, .46),
                 legs=dict(fl=("tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", None, "tripo::0_Left_Limb_0"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", None, "bone_12"),
                           hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                 damp={}, moves="bear"),
}
FEET = ("fl", "fr", "hl", "hr")

def rot(p=0.0, y=0.0, r=0.0):
    return (Matrix.Rotation(math.radians(y), 3, 'Z') @ Matrix.Rotation(math.radians(p), 3, 'Y') @ Matrix.Rotation(math.radians(r), 3, 'X'))
def about(R, at, M0, was):
    """the bone with rest matrix M0 and rest head `was`, turned by R, its head at `at`"""
    return Matrix.Translation(at) @ R.to_4x4() @ Matrix.Translation(-was) @ M0
def slerp(A, B, k): return A.to_quaternion().slerp(B.to_quaternion(), k).to_matrix()
def smooth(u): u = max(0.0, min(1.0, u)); return u * u * (3 - 2 * u)

def mix(a, b, k):
    """between two poses"""
    out = {}
    for key in set(a) | set(b):
        x, y = a.get(key, {} if key in FEET else 0.0), b.get(key, {} if key in FEET else 0.0)
        out[key] = {q: x.get(q, 0.0) * (1 - k) + y.get(q, 0.0) * k for q in set(x) | set(y)} if key in FEET else x * (1 - k) + y * k
    return out
def keys(ks, t):
    for (t0, a), (t1, b) in zip(ks, ks[1:]):
        if t <= t1: return mix(a, b, smooth((t - t0) / (t1 - t0)))
    return ks[-1][1]
def plus(a, **kw):
    out = {k: (dict(v) if isinstance(v, dict) else v) for k, v in a.items()}
    for k, v in kw.items(): out[k] = dict(out.get(k, {}), **v) if isinstance(v, dict) else v
    return out

class Rig:
    def __init__(self, arm, kind):
        self.arm, self.k = arm, KIND[kind]; self.skins = [o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == arm]
        if "graft" in self.k: self._graft(**self.k["graft"])
        B = arm.data.bones; self.B = B; self.order = [b.name for b in B]
        self.M = {b.name: b.matrix_local.copy() for b in B}; self.par = {b.name: (b.parent.name if b.parent else None) for b in B}
        self.head = {b.name: b.head_local.copy() for b in B}; self.C0 = Vector(self.k["center"]); self.moves = MOVES[self.k["moves"]]; self.legs = {}
        for f, l in self.k["legs"].items():
            up, lo, ft, toe = l[:4]; ts = [toe] if isinstance(toe, str) else list(toe or [])
            J = [self.head[up], self.head[lo], self.head[ft], sum((self.head[t] for t in ts), Vector()) / len(ts) if ts else self.head[ft] + Vector((.07, 0, -.055))]
            self.legs[f] = dict(up=up, lo=lo, ft=ft, toes=ts, J=J, blade=l[4] if len(l) > 4 else None, L=((J[1] - J[0]).length, (J[2] - J[1]).length))
        self.kid = {b.name: b.children[0].name for b in B if len(b.children) == 1}; self.floor = self._ground()
        self._clean(self.skins); self._soles()
        ad = arm.animation_data
        if ad:
            ad.action = None
            for t in ad.nla_tracks: t.mute = True

    def _ground(self): return min((self.arm.matrix_world.inverted() @ m.matrix_world @ v.co).z for m in self.skins for v in m.data.vertices)
    def _soles(self):
        """the skin of each foot, every point with the bone it hangs on most: what touches the ground is read off it"""
        for l in self.legs.values():
            top = l["toes"] or []; l["sub"] = [b for b in self.order if b == l["ft"] or b in top or any(self._under(b, t) for t in top)]; l["pts"] = {}
        for m in self.skins:
            nm = {g.index: g.name for g in m.vertex_groups}; mw = self.arm.matrix_world.inverted() @ m.matrix_world; own = {b: l for l in self.legs.values() for b in l["sub"]}
            for v in m.data.vertices:
                if not v.groups: continue
                b = nm.get(max(v.groups, key=lambda g: g.weight).group)
                if b in own: own[b]["pts"].setdefault(b, []).append((*(mw @ v.co), 1.0))
        for l in self.legs.values():                               # tip: the front half of a toe; the rest of it belongs to the ball of the foot
            l["pts"] = {b: np.array(v).T for b, v in l["pts"].items()}; l["tip"] = {}
            for t in l["toes"]:
                h = np.array(self.head[t])[:, None]; own_ = [b for b in l["sub"] if (b == t or self._under(b, t)) and b in l["pts"]]; far = max([np.linalg.norm(l["pts"][b][:3] - h, axis=0).max() for b in own_] or [1.0])
                for b in own_: l["tip"][b] = np.linalg.norm(l["pts"][b][:3] - h, axis=0) > far * .5
    def _under(self, b, t):
        q = self.par[b]
        while q is not None and q != t: q = self.par[q]
        return q == t
    def sole(self, f, P):
        """the points of the skin of a foot, in the pose P"""
        return np.concatenate([(np.array(P[b] @ self.M[b].inverted()) @ v)[:3] for b, v in self.legs[f]["pts"].items()], axis=1)
    def _settle(self, f, a, j0, R, P, q, body, Rb):
        """the leg, its foot turned flat when it is near the ground, and set down so far that its lowest point is where z says"""
        a = dict(a); l = self.legs[f]; b = a.get("b", 0.0); z = a.get("z", 0.0); k = (1 - smooth((z - .02) / .07)) * (1 - min(1.0, b * 2)); pl = self.k.get("plant", {}).get(f[0], {})
        for n in ("heel", "toe", "curl", "spread"): a[n] = a.get(n, 0.0) + k * pl.get(n, 0.0)
        if b >= .5: self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P); return
        mine = {t: [x for x in l["sub"] if x == t or self._under(x, t)] for t in l["toes"]}; a["each"] = {}; 
        def low(bs, tip):
            m = 9.0
            for x in bs:
                if x not in l["pts"]: continue
                z_ = self._at(l, x, P)[2]; z_ = z_ if x not in l["tip"] else z_[l["tip"][x] == tip]
                if z_.size: m = min(m, z_.min() - self.floor)
            return m
        for i in range(5):
            self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
            e = (low(l["sub"], False) if k >= 1 and l["toes"] else self.sole(f, P)[2].min() - self.floor) - z
            if abs(e) < .0006: break
            a["z"] = a.get("z", 0.0) - e
        if k > 0:                                                  # every toe by itself: up or down until it lies on the ground
            for t in l["toes"]:
                lo, hi = -50.0, 50.0                                # (lo: tip up)
                for i in range(9):
                    m = (lo + hi) / 2; a["each"][t] = m; self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
                    if low(mine[t], True) < 0: hi = m
                    else: lo = m
                a["each"][t] = k * (lo + hi) / 2
            self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
            if k < 1:
                e = self.sole(f, P)[2].min() - self.floor - z; a["z"] = a.get("z", 0.0) - e; self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
        self.off[f] = self.sole(f, P)[2].min() - self.floor - z
    def _at(self, l, b, P): return (np.array(P[b] @ self.M[b].inverted()) @ l["pts"][b])[:3]
    def _tips(self, l, a, R, P):
        """the further joints of the toes"""
        for b in l["sub"]:
            if b == l["ft"] or b in l["toes"]: continue
            q = self.par[b]; R[b] = R[q] @ rot(a.get("curl", 0.0)); P[b] = about(R[b], (P[q] @ self.M[q].inverted()) @ self.head[b], self.M[b], self.head[b])

    def _graft(self, at, bones):
        """a leg the skeleton forgot: these bones of the other side, mirrored at y = at (named m_..), and the skin round them weighted as over there.
        bones: name -> the bone it hangs on; None = the mirrored parent"""
        from mathutils.kdtree import KDTree
        arm = self.arm; bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT"); eb = arm.data.edit_bones; flip = lambda v: Vector((v.x, 2 * at - v.y, v.z))
        for n, hang in bones.items():
            q = eb[n]; e = eb.new("m_" + n); e.head, e.tail = flip(q.head), flip(q.tail); e.roll = -q.roll; e.parent = eb[hang] if hang else eb["m_" + q.parent.name]
        bpy.ops.object.mode_set(mode="OBJECT"); cnt = 0
        for m in self.skins:
            vg = m.vertex_groups; src = {vg[n].index: vg.new(name="m_" + n) for n in bones if n in vg}; mw = arm.matrix_world.inverted() @ m.matrix_world; co = [mw @ v.co for v in m.data.vertices]
            t = KDTree(len(co)); [t.insert(c, i) for i, c in enumerate(co) if c.y > at]; t.balance(); new = []
            for i, c in enumerate(co):
                if c.y > at: continue
                _, j, d = t.find(flip(c))
                if d is None or d > .06: continue
                w = {e.group: e.weight for e in m.data.vertices[j].groups if e.group in src and e.weight > 0}
                if w: new.append((i, w))
            for i, w in new:
                tot = min(1.0, sum(w.values())); gs = [(e.group, e.weight) for e in m.data.vertices[i].groups]
                for g, x in gs: vg[g].add([i], x * (1 - tot), "REPLACE")
                for g, x in w.items(): src[g].add([i], x, "REPLACE")
                cnt += 1
        print("grafted", len(bones), "bones,", cnt, "vertices", flush=True)

    def _clean(self, meshes, far=.16):
        """the skins were weighted by machine: a claw here and there also hangs on a bone at the other end of the animal"""
        B = self.B; n = 0; seg = {b.name: (b.head_local, b.tail_local) for b in B}
        for m in meshes:
            vg = m.vertex_groups; nm = {g.index: g.name for g in vg if g.name in seg}; mw = self.arm.matrix_world.inverted() @ m.matrix_world
            for v in m.data.vertices:
                gs = [(g.group, g.weight) for g in v.groups if g.weight > 0 and g.group in nm]
                if len(gs) < 2: continue
                c = mw @ v.co; ds = []
                for g, w in gs:
                    a, b = seg[nm[g]]; ab = b - a; t = max(0.0, min(1.0, (c - a).dot(ab) / max(1e-12, ab.dot(ab)))); ds.append((c - a - ab * t).length)
                keep = [i for i, d in enumerate(ds) if d <= max(far * .4, min(ds) * 2.6)]
                if len(keep) == len(gs): continue
                n += 1; tot = sum(gs[i][1] for i in keep)
                for i, (g, w) in enumerate(gs):
                    if i not in keep: vg[g].remove([v.index])
                    else: vg[g].add([v.index], w / tot if tot > 1e-6 else 1.0 / len(keep), "REPLACE")
        print("cleaned", n, "vertices", flush=True)

    def solve(self, p):
        k, M, R, P = self.k, self.M, {}, {}                       # R: how far each bone is turned from its rest, P: where it is
        g = lambda n: p.get(n, 0.0)
        Rb = rot(g("pitch"), g("yaw"), g("roll")); d = Vector((g("dx"), g("dy"), g("dz"))); body = lambda v: self.C0 + d + Rb @ (v - self.C0)
        bend = {}
        for b in k["spine"]: n = len(k["spine"]); bend[b] = rot(g("bend") / n, g("bendy") / n, g("twist") / n)
        for b in k["neck"]: n = len(k["neck"]); bend[b] = rot(g("neck") / n, g("necky") / n, g("neckr") / n)
        bend[k["head"]] = rot(g("head"), g("heady"), g("headr"))
        if k["jaw"]: bend[k["jaw"]] = rot(g("jaw"))
        for i, b in enumerate(k["tail"]): n = len(k["tail"]); bend[b] = rot(-g("tail") / n, g("taily") / n * (1 + .5 * i))
        first = {l["up"]: f for f, l in self.legs.items()}; blade = {l["blade"]: f for f, l in self.legs.items() if l["blade"]}; done = set()
        for b in self.order:
            if b in done: continue
            q = self.par[b]
            if q is None: R[b] = Rb; P[b] = about(Rb, body(self.head[b]), M[b], self.head[b]); continue
            at = (P[q] @ M[q].inverted()) @ self.head[b]
            if b in first: self._settle(first[b], p.get(first[b], {}), at, R, P, q, body, Rb); done |= {self.legs[first[b]][x] for x in ("up", "lo")} | set(self.legs[first[b]]["sub"]); continue
            r = R[q]
            if b in k.get("copy", {}): o = k["copy"][b]; R[b] = R[o]; P[b] = P[o] @ M[o].inverted() @ M[b]; continue      # a second bone for the same part
            if b in blade: r = r @ rot(-max(-25.0, min(35.0, p.get(blade[b], {}).get("x", 0.0) * 90)))
            if b in bend: r = r @ bend[b]
            if k.get("drag") and b == k["tail"][0]:                     # a long tail that lies on the floor stays there, whatever the body does
                yw = math.atan2(Rb[1][0], Rb[0][0]); dz = at.z - self.head[b].z; r = Matrix.Rotation(yw, 3, 'Z') @ rot(-math.degrees(math.asin(max(-.95, min(.95, dz / k["drag"]))))) @ bend[b]
            if b in k["damp"]: gp = self.par[q]; r = slerp(R[gp], R[q], k["damp"][b])
            R[b] = r; P[b] = about(r, at, M[b], self.head[b])
        return P

    off = {}
    def _leg(self, f, a, j0, R, P, parent, body, Rb):
        l = self.legs[f]; J = l["J"]; M = self.M; g = lambda n: a.get(n, 0.0); off = Vector((g("x"), g("y"), g("z"))); b = g("b")
        ball = (J[3] + off).lerp(body(J[3] + off), b); frame = slerp(Matrix.Identity(3), Rb, b); L1, L2 = l["L"]; top = (L1 + L2) * .985
        heel = g("heel")
        while True:                                                # a leg stretched out lifts its heel before the foot leaves the ground
            Rf = frame @ rot(heel, g("yaw")); j2 = ball + Rf @ (J[2] - J[3])
            if (j2 - j0).length <= top or heel >= max(g("heel"), min(60.0, g("heel") + 45)): break
            heel += 3.0
        v = j2 - j0
        if v.length > top: j2 = j0 + v.normalized() * top; ball = j2 + Rf @ (J[3] - J[2]); v = j2 - j0
        lo = abs(L1 - L2) * 1.05 + 1e-4
        if v.length < lo: v = v.normalized() * lo; j2 = j0 + v; ball = j2 + Rf @ (J[3] - J[2])
        D = v.length; n = v.normalized(); rv = J[2] - J[0]; rn = rv.normalized(); pole = (J[1] - J[0]) - rn * (J[1] - J[0]).dot(rn)
        pole = rv.rotation_difference(v).to_matrix() @ pole if b < .5 else R[parent] @ pole
        pole = pole - n * pole.dot(n); pole.normalize()
        c = (L1 * L1 + D * D - L2 * L2) / (2 * L1 * D); c = max(-1.0, min(1.0, c)); j1 = j0 + n * (L1 * c) + pole * (L1 * math.sqrt(1 - c * c))
        Rp = R[parent]
        def turn(rest, now): q = (Rp @ rest).rotation_difference(now); return q.to_matrix() @ Rp
        for bone, r, at, was in ((l["up"], turn(J[1] - J[0], j1 - j0), j0, J[0]), (l["lo"], turn(J[2] - J[1], j2 - j1), j1, J[1]), (l["ft"], Rf, j2, J[2])):
            R[bone] = r; P[bone] = about(r, at, M[bone], was)
        for t in l["toes"]:
            d = self.head[self.kid[t]] - self.head[t] if t in self.kid else Vector((1, 0, 0)); fan = math.degrees(math.atan2(d.y, max(.01, d.x))) * g("spread") if len(l["toes"]) > 1 else 0.0
            r = frame @ rot(g("toe") + a.get("each", {}).get(t, 0.0), g("yaw") + fan); hd = P[l["ft"]] @ M[l["ft"]].inverted() @ self.head[t]
            R[t] = r; P[t] = about(r, hd, M[t], self.head[t])

    def apply(self, name, t):
        p = self.now = self.moves[name](t); self.off = {}
        P = self.P = self.solve(p); pb = self.arm.pose.bones
        for b in self.order:
            q = self.par[b]; base = self.M[b] if q is None else P[q] @ (self.M[q].inverted() @ self.M[b])
            pb[b].matrix_basis = base.inverted() @ P[b]
        self.ground = bool(p.get("ground", 0.0))

# ---------------------------------------------------------------- the movements: name -> f(t), t from 0 to 1
def gait(ph, duty, A, h, heel=35.0, hang=40.0, mid=0.0):
    """one foot through one step: on the ground from +A to -A, then through the air to the front again, the toes hanging"""
    ph %= 1.0
    if ph < duty: u = ph / duty; return dict(x=mid + A - 2 * A * u, z=0.0, heel=heel * smooth((u - .55) / .45), toe=0.0)
    v = (ph - duty) / (1 - duty); return dict(x=mid - A + 2 * A * smooth(v), z=h * math.sin(math.pi * v) ** .8, heel=heel * (1 - v) + 18 * math.sin(math.pi * v), toe=hang * math.sin(math.pi * min(1.0, v * 1.15)) - 14 * smooth((v - .6) / .4), curl=14 * math.sin(math.pi * v))
def sn(t, ph=0.0): return math.sin(2 * math.pi * (t + ph))

LURK = dict(duty=.66, f=.150, h=.160)                        # the creeping walk: how long a foot stays down, and how far it travels (both ways, in body lengths)
def lurker():
    stand = dict(dz=-.045, pitch=2.0, neck=6.0, head=2.0, tail=-4.0, fl=dict(x=.035), fr=dict(x=-.03), hl=dict(x=-.035), hr=dict(x=.05))
    def idle(t): return plus(stand, dz=-.045 - .007 * sn(t), pitch=2 + .7 * sn(t), neck=6 + 2.5 * sn(t, .1), head=2 - 2 * sn(t, .2), neckr=1.5 * sn(t, .3), taily=7 * sn(t, .15), tail=-4 + 2 * sn(t, .4))
    def listen(t):
        # the head comes up, turns to one side and then to the other, tilted, and goes down to the ground again
        up = plus(stand, dz=-.035, pitch=-2, neck=-16, head=6, taily=10)
        return keys([(0, idle(0)), (.17, plus(up, necky=14, heady=22, headr=14)), (.38, plus(up, necky=18, heady=30, headr=20, neck=-18)), (.55, plus(up, necky=-12, heady=-20, headr=-12, taily=-8)),
                     (.75, plus(up, necky=-18, heady=-30, headr=-18, neck=-12, taily=-12)), (1, plus(stand, neck=20, head=12, jaw=6))], t)
    def walk(t):
        # creeping: foot by foot, hind left, front left, hind right, front right. Three of them are on the ground nearly all the time
        t = t * 2 % 1.0; o = dict(dz=-.066 + .005 * math.cos(4 * math.pi * t), pitch=3 + 1.0 * sn(2 * t, .1), roll=3 * sn(t, .05), bendy=7 * sn(t, .25), neck=14 + 3 * sn(2 * t), head=2, necky=-4 * sn(t, .25), taily=-14 * sn(t, .2), tail=-2)
        for f, ph in (("hl", 0), ("fl", .26), ("hr", .5), ("fr", .76)): o[f] = gait(ph + t, LURK["duty"], LURK["f"] if f[0] == "f" else LURK["h"], .030 if f[0] == "f" else .022, heel=30 if f[0] == "f" else 18, hang=14 if f[0] == "f" else 16, mid=-.005 if f[0] == "f" else .02)
        return o
    def run(t):
        t = t * 2 % 1.0; o = dict(dz=-.03 + .03 * sn(t, .1), dx=0.0, pitch=8 * sn(t, .62), bend=-16 * sn(t, .30), neck=10 - 6 * sn(t, .62), head=-2, tail=8 * sn(t, .5), jaw=6)
        for f, ph in (("hl", .0), ("hr", .08), ("fl", .46), ("fr", .56)): o[f] = gait(ph + t, .34, .19, .10, heel=48, hang=46, mid=.03 if f[0] == "h" else .0)
        return o
    wind = plus(stand, dx=-.10, dz=-.085, pitch=5, bend=-10, neck=-8, head=-2, jaw=12, tail=10, fl=dict(x=.03), fr=dict(x=.0))
    leap = plus(stand, dx=.10, dz=.075, pitch=-30, bend=-6, neck=26, head=10, jaw=34, tail=-14, fl=dict(x=.13, y=.03, z=.27, heel=-28, toe=-38, curl=-8), fr=dict(x=.06, y=-.03, z=.33, heel=-20, toe=-30, curl=-8), hl=dict(x=-.03, heel=30), hr=dict(x=.05, heel=22))
    slash = plus(stand, dx=.22, dz=-.035, pitch=4, bend=4, neck=4, head=-4, jaw=38, tail=6, fl=dict(x=.27, y=-.03, z=.01, heel=16, toe=18, curl=16), fr=dict(x=.20, y=.0, z=.05, heel=24, toe=30, curl=18), hl=dict(x=.0, heel=45), hr=dict(x=.07, heel=36))
    back = plus(stand, dx=.10, dz=-.05, pitch=3, neck=6, jaw=16, fl=dict(x=.13), fr=dict(x=.07, z=.03, heel=20, toe=26), hl=dict(x=-.01, heel=16), hr=dict(x=.06, heel=8))
    def attack(t): return keys([(0, stand), (.2, wind), (.44, leap), (.58, slash), (.8, back), (1, stand)], t)
    hurt = plus(stand, dx=-.07, dz=-.05, pitch=-7, roll=9, yaw=6, bendy=-10, neck=-14, necky=-16, head=-6, heady=-20, headr=-14, jaw=30, taily=16, fl=dict(x=-.02, z=.10, heel=20, toe=46, curl=20), fr=dict(x=-.04), hl=dict(x=-.05), hr=dict(x=.02))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # falling: the front legs give way, it goes down on its right side, and what is left of the tension leaves the legs
    k1 = plus(stand, dx=.02, dz=-.14, pitch=15, roll=8, neck=14, head=10, jaw=26, tail=-10, fl=dict(x=.03, heel=30), fr=dict(x=-.10, heel=70, toe=10), hl=dict(x=-.03), hr=dict(x=.06), ground=1)
    k2 = plus(k1, dy=-.05, dz=-.20, pitch=2, roll=34, neck=10, necky=-10, jaw=22, fl=dict(x=.07, y=-.04, z=.05, heel=34, toe=34, b=.5), fr=dict(x=.06, y=.05, z=.13, heel=50, toe=30, b=.6), hl=dict(x=-.02, y=-.03, z=.0, heel=20, b=.3), hr=dict(x=.08, y=.04, z=.10, heel=30, b=.5))
    # (on its right side: what was left falls to the right, so the left legs come down over the right ones)
    # The legs stretch out fore and aft: straight down from the body they would look, seen from the belly side, as if it stood.
    lie = dict(ground=1, dy=-.12, roll=80, yaw=5, pitch=1, neck=2, necky=-8, head=2, heady=-10, jaw=20, tail=-6, taily=14, bend=2, fl=dict(x=.16, y=-.10, z=.10, heel=10, toe=30, curl=16, b=1), fr=dict(x=.10, y=.07, z=.06, heel=34, toe=40, curl=22, b=1),
               hl=dict(x=-.10, y=-.10, z=.06, heel=70, toe=70, curl=10, b=1), hr=dict(x=-.02, y=.07, z=.05, heel=58, toe=64, curl=16, b=1))
    last = plus(lie, roll=92, neck=-8, necky=-12, head=-6, heady=-16, jaw=16, fl=dict(x=.22, y=-.16, z=.12, heel=-14, toe=16, curl=18, b=1), fr=dict(x=.15, y=.08, z=.05, heel=22, toe=36, curl=24, b=1), hl=dict(x=-.17, y=-.16, z=.09, heel=86, toe=92, curl=8, b=1), hr=dict(x=-.05, y=.08, z=.03, heel=64, toe=70, curl=14, b=1))
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.6, plus(lie, roll=62)), (.8, lie), (1, last)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, rest=lambda t: {})

def quad(crouch=.02, stag=.035, low=4.0, head=0.0, tail=0.0, wag=6.0, step=(.11, .12), lift=.05, four=False, duty=.54, stride=.17, leap=.09, flex=14.0, listen=None, attack=None, jaw=1.0, lie=None, swing=1.0, roll=2.0, fall=-.08):
    """the movements most four-legged animals share. low, head: how neck and head are held; wag: the tail; four: walks foot by foot (heavy animals) instead of in pairs"""
    stand = dict(dz=-crouch, neck=low, head=head, tail=tail, fl=dict(x=stag), fr=dict(x=-stag * .8), hl=dict(x=-stag), hr=dict(x=stag * 1.1))
    def idle(t): return plus(stand, dz=-crouch - .005 * sn(t), pitch=.5 * sn(t), neck=low + 2.0 * sn(t, .1), head=head - 1.6 * sn(t, .2), neckr=1.2 * sn(t, .3), necky=1.5 * sn(t, .4), taily=wag * sn(t, .15), tail=tail + 1.5 * sn(t, .4))
    def walk(t):
        t = t * 2 % 1.0; o = dict(dz=-crouch - .008 + .006 * math.cos(4 * math.pi * t), pitch=1.0 * sn(2 * t, .1), roll=roll * sn(t, .05), bendy=4 * swing * sn(t, .25), neck=low + 3 + 2.5 * sn(2 * t), head=head, necky=-3 * swing * sn(t, .25), taily=-wag * sn(t, .2), tail=tail + 2)
        for f, ph in ((("hl", 0), ("fl", .25), ("hr", .5), ("fr", .75)) if four else (("fl", 0), ("hr", .05), ("fr", .5), ("hl", .55))): o[f] = gait(ph + t, duty, step[0] if f[0] == "f" else step[1], lift, heel=26, hang=34, mid=.005)
        return o
    def run(t):
        t = t * 2 % 1.0; o = dict(dz=-crouch - .01 + .03 * sn(t, .1), pitch=.5 * flex * sn(t, .62), bend=-flex * sn(t, .30), neck=low * .6 - 5 * sn(t, .62), head=head - 2, tail=tail - 16 + 8 * sn(t, .5), jaw=8 * jaw)
        for f, ph in (("hl", .0), ("hr", .08), ("fl", .46), ("fr", .56)): o[f] = gait(ph + t, .34, stride, leap, heel=44, hang=44, mid=.03 if f[0] == "h" else .0)
        return o
    if attack is None:
        # a bite: back on the haunches, forward with the whole body, a shake of the head
        wind = plus(stand, dx=-.08, dz=-crouch - .05, pitch=3, bend=-6, neck=-10, head=8, tail=tail + 8, jaw=10 * jaw)
        jump = plus(stand, dx=.10, dz=-crouch + .03, pitch=-12, bend=-4, neck=6, head=-6, jaw=30 * jaw, tail=tail - 12, fl=dict(x=.15, z=.11, heel=10, toe=26, curl=10), fr=dict(x=.07, z=.07, heel=24, toe=34, curl=12), hl=dict(x=-.03, heel=26), hr=dict(x=.04, heel=20))
        bite = plus(stand, dx=.19, dz=-crouch - .02, pitch=3, neck=16, head=4, heady=16, headr=18, necky=8, jaw=6 * jaw, tail=tail - 6, fl=dict(x=.20), fr=dict(x=.14), hl=dict(x=.05, heel=16), hr=dict(x=.12, heel=10))
        away = plus(stand, dx=.09, dz=-crouch - .03, neck=10, heady=-10, headr=-10, jaw=12 * jaw, fl=dict(x=.12), fr=dict(x=.05, z=.03, heel=16, toe=20), hl=dict(x=.02, heel=6), hr=dict(x=.08))
        attack = (wind, jump, bite, away)
    def strike(t): w, j, b, a = (plus(stand, **q) for q in attack); return keys([(0, stand), (.2, w), (.44, j), (.58, b), (.8, a), (1, stand)], t)
    hurt = plus(stand, dx=-.06, dz=-crouch - .04, pitch=-5, roll=8, yaw=5, bendy=-10, neck=low - 14, necky=-14, head=head - 4, heady=-18, headr=-12, jaw=26 * jaw, taily=14, tail=tail + 14, fl=dict(x=-.01, z=.09, heel=20, toe=40, curl=16), fr=dict(x=-.04), hl=dict(x=-.04), hr=dict(x=.02))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    k1 = plus(stand, dx=.02, dz=-crouch - .13, pitch=14, roll=8, neck=low + 8, head=head + 8, jaw=22 * jaw, tail=tail + 6, fl=dict(x=.03, heel=30), fr=dict(x=-.10, heel=66, toe=10), hl=dict(x=-.03), hr=dict(x=.06), ground=1)
    k2 = plus(k1, dy=fall * .4, dz=-crouch - .18, pitch=2, roll=34, necky=-10, fl=dict(x=.07, y=-.04, z=.05, heel=34, toe=34, b=.5), fr=dict(x=.06, y=.05, z=.13, heel=50, toe=30, b=.6), hl=dict(x=-.02, y=-.03, heel=20, b=.3), hr=dict(x=.08, y=.04, z=.10, heel=30, b=.5))
    l1 = dict(ground=1, dy=fall, roll=80, yaw=5, pitch=1, neck=2, necky=-8, head=2, heady=-10, jaw=20 * jaw, tail=-4, taily=14, bend=2, fl=dict(x=.15, y=-.10, z=.09, heel=10, toe=30, curl=14, b=1), fr=dict(x=.09, y=.05, z=.06, heel=30, toe=40, curl=18, b=1),
              hl=dict(x=-.09, y=-.10, z=.06, heel=60, toe=64, curl=10, b=1), hr=dict(x=-.01, y=.05, z=.05, heel=50, toe=58, curl=14, b=1))
    l2 = plus(l1, roll=92, neck=-8, necky=-12, head=-6, heady=-14, jaw=16 * jaw, fl=dict(x=.20, y=-.15, z=.11, heel=-10, toe=16, curl=16, b=1), fr=dict(x=.14, y=.06, z=.05, heel=20, toe=36, curl=20, b=1), hl=dict(x=-.15, y=-.15, z=.08, heel=76, toe=84, curl=8, b=1), hr=dict(x=-.04, y=.06, z=.03, heel=56, toe=64, curl=12, b=1))
    if lie: l1, l2 = plus(l1, **lie), plus(l2, **lie)
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.6, plus(l1, roll=62)), (.8, l1), (1, l2)], t)
    up = plus(stand, neck=low - 16, head=head + 4)
    look = listen or [(.17, plus(up, necky=14, heady=20, headr=8)), (.38, plus(up, necky=16, heady=26, headr=12)), (.55, plus(up, necky=-12, heady=-18, headr=-8)), (.75, plus(up, necky=-16, heady=-26, headr=-12)), (.9, plus(stand, neck=low + 24, head=head + 8))]
    def listening(t): return keys([(0, idle(0))] + [(u, plus(stand, **q)) for u, q in look] + [(1, idle(0))], t)
    return dict(idle=idle, listen=listening, walk=walk, run=run, attack=strike, hit=hit, die=die, rest=lambda t: {})

def hound(): return quad(crouch=.03, low=12, head=0, tail=2, wag=5, step=(.12, .12), lift=.055, stride=.19, leap=.09, flex=18, jaw=0.0)
def brass():
    return quad(crouch=.034, low=2, head=2, tail=-14, wag=22, step=(.11, .095), lift=.05, stride=.17, leap=.08, flex=14, jaw=0.0, swing=.7, lie=dict(necky=5, heady=6, neck=10))
def rat():
    # it sits up, its front feet off the ground, and smells the air; then it goes on with its nose on the floor
    sit = dict(dx=-.05, dz=.055, pitch=-34, bend=-8, neck=8, head=12, fl=dict(x=.03, z=.25, heel=40, toe=60, curl=16), fr=dict(x=.01, z=.23, heel=46, toe=60, curl=16), hl=dict(x=-.01), hr=dict(x=.02))
    return quad(crouch=.012, stag=.025, low=6, head=2, tail=0, wag=7, step=(.085, .085), lift=.04, stride=.13, leap=.06, flex=16, swing=1.3, fall=-.05,
                listen=[(.17, plus(sit, necky=6)), (.38, plus(sit, head=2, heady=14, headr=8)), (.55, plus(sit, head=14, heady=-12, headr=-6)), (.75, dict(neck=22, head=12, heady=8)), (.9, dict(neck=24, head=14, heady=-10))])
def tusker():
    a = dict(dx=-.08, dz=-.045, pitch=5, bend=-3, neck=18, head=10, tail=6)
    b = dict(dx=.11, dz=-.035, pitch=7, neck=20, head=8, tail=-16, fl=dict(x=.13, z=.03, heel=20, toe=26), fr=dict(x=.05, heel=10), hl=dict(x=-.04, heel=28), hr=dict(x=.03, heel=22))
    c = dict(dx=.17, dz=.01, pitch=-10, roll=5, neck=-15, head=-12, heady=10, headr=12, tail=-10, fl=dict(x=.17, z=.10, heel=16, toe=30), fr=dict(x=.14), hl=dict(x=.0, heel=26), hr=dict(x=.06, heel=18))
    d = dict(dx=.08, dz=-.03, pitch=2, neck=6, head=2, heady=-8, fl=dict(x=.11), fr=dict(x=.07), hl=dict(x=-.01), hr=dict(x=.05))
    root = [(.17, dict(neck=24, head=14, necky=8)), (.38, dict(neck=28, head=6, necky=8, headr=6)), (.55, dict(neck=24, head=16, necky=-8)), (.75, dict(neck=28, head=6, necky=-8, headr=-6)), (.9, dict(neck=-8, head=-2, heady=12))]
    return quad(crouch=.015, stag=.03, low=5, head=4, tail=0, wag=10, step=(.085, .085), lift=.045, four=True, duty=.64, stride=.145, leap=.07, flex=8, swing=.6, roll=1.6, jaw=0.0, listen=root, attack=(a, b, c, d), fall=-.05, lie=dict(necky=4, heady=4))
def bear():
    # it rises on its hind legs and comes down with both paws
    a = dict(dx=-.05, dz=-.05, pitch=-6, neck=-6, head=8, fl=dict(x=.02), fr=dict(x=.0))
    b = dict(dx=-.02, dz=.14, pitch=-46, bend=-10, neck=30, head=16, fl=dict(x=.06, y=.03, z=.46, heel=-30), fr=dict(x=-.02, y=-.03, z=.52, heel=-20), hl=dict(x=-.02, heel=0), hr=dict(x=.03, heel=0))
    c = dict(dx=.10, dz=-.03, pitch=2, bend=4, neck=12, head=6, fl=dict(x=.17, heel=6), fr=dict(x=.13, y=.03, z=.03, heel=16), hl=dict(x=-.01, heel=16), hr=dict(x=.05, heel=10))
    d = dict(dx=.05, dz=-.03, neck=8, head=2, heady=-12, fl=dict(x=.10), fr=dict(x=.03), hl=dict(x=-.02), hr=dict(x=.04))
    sniff = [(.17, dict(neck=-10, head=-10, heady=12)), (.38, dict(neck=-14, head=-16, heady=18, headr=6)), (.55, dict(neck=-10, head=-12, heady=-12)), (.75, dict(neck=-12, head=-14, heady=-20, headr=-8)), (.9, dict(neck=20, head=12))]
    return quad(crouch=.012, stag=.03, low=8, head=4, step=(.10, .09), lift=.045, four=True, duty=.64, stride=.15, leap=.07, flex=12, swing=1.0, roll=3.0, jaw=0.0, listen=sniff, attack=(a, b, c, d), fall=-.05)
def stride(kind):
    """how far the animal gets in one round of its legs, walking and running, in units of the model: what a foot on the ground says. The game lets the legs keep time with that."""
    out = []
    for c in ("walk", "run"):
        f = MOVES[kind][c]; d = []
        for i in range(200):
            a, b = f(i / 400), f(i / 400 + .0025)
            for n in FEET:
                p, q = a.get(n, {}), b.get(n, {})
                if p.get("z", 0) == 0 and q.get("z", 0) == 0 and p.get("x", 0) > q.get("x", 0): d.append((p["x"] - q["x"]) / .0025 * .5)
        d.sort(); out.append(d[len(d) // 2] if d else 0)
    return out
MOVES = {"lurker": lurker(), "hound": hound(), "rat": rat(), "brass": brass(), "tusker": tusker(), "bear": bear()}
