"""Small animals on four legs and the farm hen: one standing Tripo model each becomes a sheet of standing, walking, running, nibbling, sitting and lying.

usage: python -I tools/art_critters.py <folder with the models> [hare,fox,cat,dog,hen] [--test [col,col,..]]
Like the birds (tools/art_birds.py) the models get no skeleton: every leg is a chain of joints with soft weights, bent from the
paw up in the standing pose, then the back, the neck, the tail and the ears. The lowest point of every picture stands on the ground,
except in the air of a leap. Where the joints are is in KIND, in model units: the animal looks along +x, is one unit long, feet at z 0.
Output: assets/critters/<id>.webp, 8 rows (facing k * 45 deg, 0 = +x, 2 = +y) x 24 columns, three pixels per logical pixel, and the
entry in assets/critters/manifest.json. Columns:
  stand 0-3 (straight, looks left, looks right, head up) . walk 4-11 . run 12-17 . low 18-20 (nose down) . sit 21-22 . lie 23
"""
import bpy, sys, os, math, json
import numpy as np
from mathutils import Vector
from PIL import Image
args = sys.argv[1:]; TEST = '--test' in args
SRC = args[0]; WANT = (args[1] if len(args) > 1 and not args[1].startswith('--') else 'hare,fox,cat,dog,hen').split(',')
TC = [int(c) for c in args[-1].split(',')] if TEST and args[-1] != '--test' else [0, 1, 4, 6, 8, 10, 12, 13, 14, 15, 16, 17, 19, 21, 23]
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); OUT = os.path.join(ROOT, 'assets', 'critters'); os.makedirs(OUT, exist_ok=True)
SS, PX, NCOL = 3, 67.882, 24
D = math.radians
# file, yaw (turns the model so that it looks along +x), metres from nose to tail, frame, gain of the colours
# front and rear leg: (x of the top joint, heights of: top joint, second joint, third joint), x between which the leg reaches; neck, tail: (x, z) of the joint
KIND = {
    'hare': dict(file='53_hase.blend', yaw=-90, size=.62, frame=92, gain=1.0, front=(.22, .50, .35, .09), fx=(.10, .34), rear=(-.26, .50, .36, .21), rx=(-.46, -.10),
                 neck=(.27, .55), head=(.33, .62), ears=(.33, .74), tail=(-.37, .44), belly=.36, gait='hop'),
    'fox':  dict(file='54_fuchs.blend', yaw=-90, size=1.12, frame=136, gain=.92, front=(.24, .32, .22, .05), fx=(.15, .31), rear=(-.08, .33, .22, .13), rx=(-.20, .05),
                 neck=(.28, .40), head=(.36, .46), ears=None, tail=(-.15, .41), belly=.27, gait='trot'),
    'cat':  dict(file='56_katze.blend', yaw=90, size=.70, frame=100, gain=1.0, front=(.27, .42, .28, .06), fx=(.16, .38), rear=(-.19, .42, .27, .15), rx=(-.34, -.03),
                 neck=(.33, .50), head=(.38, .56), ears=None, tail=(-.23, .49), belly=.30, gait='trot'),
    'dog':  dict(file='57_hofhund.blend', yaw=-90, size=1.08, frame=136, gain=1.12, front=(.19, .40, .25, .05), fx=(.10, .29), rear=(-.24, .40, .27, .14), rx=(-.36, -.10),
                 neck=(.23, .52), head=(.31, .60), ears=None, tail=(-.355, .47), belly=.30, gait='trot'),
    'hen':  dict(file='55_huhn.blend', yaw=0, size=.50, frame=80, gain=1.0, front=(.20,), rear=(.20,), gait='hen'),
}
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def rot(P, c, axis, a):
    """Turns points round an axis through c; a may be one angle per point. Axis y, positive: the nose goes down, a leg swings back."""
    q = P - c; s_, c_ = np.sin(a), np.cos(a); o = q.copy(); i, j = {'y': (2, 0), 'z': (0, 1), 'x': (1, 2)}[axis]
    o[:, i] = q[:, i] * c_ - q[:, j] * s_; o[:, j] = q[:, i] * s_ + q[:, j] * c_
    return o + c

class Quad:
    """An animal on four legs. Legs: 0 front left, 1 front right, 2 rear left, 3 rear right (left = +y)."""
    def __init__(s, V, K):
        s.V, s.K = V, K; X, Y, Z = V.T; B = K['belly']; s.legs = []
        for front in (True, False):
            top = K['front'] if front else K['rear']; a, b = K['fx'] if front else K['rx']
            for side in (1, -1):
                low = (Z < .07) & (X > a) & (X < b) & (Y * side > 0.005); yc = float(np.median(Y[low]))
                lng = ss(a - .05, a + .01, X) if front else ss(b + .05, b - .03, X) * ss(a - .05, a, X)
                lat = ss(-.01, .035, Y * side)                                      # the other side stays
                cl = []                                                             # the middle of the leg at the height of each joint
                for z in top[1:]:
                    m = (np.abs(Z - z) < .02) & (X > a - .02) & (X < b + .02) & (np.abs(Y - yc) < .06); cl.append(float(np.median(X[m])) if m.sum() > 8 else top[0])
                j = [np.array([top[0], yc, top[1]]), np.array([cl[1], yc, top[2]]), np.array([cl[2], yc, top[3]])]
                w1 = ss(top[1] + .05, B - .02, Z) * lng * lat; w2 = ss(top[2] + .045, top[2] - .045, Z) * lng * lat; w3 = ss(top[3] + .03, top[3] - .03, Z) * lng * lat
                s.legs.append((j, (w1, w2, w3)))
        nx, nz = K['neck']; d = np.array([.62, .78]); hx, hz = K['head']
        s.neck = np.array([nx, 0, nz]); s.head = np.array([hx, 0, hz])
        t = (X - nx) * d[0] + (Z - nz) * d[1]; s.wn = ss(-.05, .07, t) * ss(B - .03, B + .08, Z); t2 = (X - hx) * d[0] + (Z - hz) * d[1]; s.wh = ss(-.05, .05, t2) * s.wn
        tx, tz = K['tail']; s.tail = np.array([tx, 0, tz]); inleg = np.maximum(s.legs[2][1][1], s.legs[3][1][1])
        s.wt = ss(tx + .02, tx - .05, X) * (1 - inleg) * np.where((X < K['rx'][0]) | (Z > B), 1, 0); s.wt2 = ss(tx - .10, tx - .22, X) * s.wt
        s.we = ss(K['ears'][1], K['ears'][1] + .08, Z) * ss(.2, .24, X) if K['ears'] else np.zeros(len(X))
        mx = (K['front'][0] + K['rear'][0]) / 2; s.mid = np.array([mx, 0, B + .15]); s.wf = ss(mx - .14, mx + .14, X)
    def pose(s, legs=((0, 0, 0),) * 4, spine=0, pitch=0, neck=0, head=0, look=0, tilt=0, tail=0, tail2=0, wag=0, ears=0, air=0.0, roll=0, sway=0, flat=0.0):
        P = s.V.copy()
        for (j, w), a in zip(s.legs, legs):
            for i in (2, 1, 0):
                if a[i]: P = rot(P, j[i], 'y', D(a[i]) * w[i])
        if ears: P = rot(P, np.array([s.K['ears'][0], 0, s.K['ears'][1]]), 'y', -D(ears) * s.we)
        for c, w, a in ((s.head, s.wh, head), (s.neck, s.wn, neck)):
            if a: P = rot(P, c, 'y', D(a) * w)
        if look: P = rot(P, s.neck, 'z', D(look) * (s.wh * .65 + s.wn * .35))
        if tilt: P = rot(P, s.head, 'x', D(tilt) * s.wh)
        if tail2: P = rot(P, s.tail + [-.14, 0, -.05], 'y', D(tail2) * s.wt2)
        if tail: P = rot(P, s.tail, 'y', D(tail) * s.wt)
        if wag: P = rot(P, s.tail, 'z', D(wag) * (s.wt * .5 + s.wt2 * .5))
        if spine: P = rot(P, s.mid, 'y', D(spine) * (s.wf - .5) * 2 * .5)                     # positive: the back is arched
        if sway: P = rot(P, s.mid, 'z', D(sway) * (s.wf - .5))
        if pitch: P = rot(P, s.mid, 'y', np.full(len(P), D(pitch)))
        if roll: P = rot(P, s.mid, 'x', np.full(len(P), D(roll)))
        P[:, 2] -= np.percentile(P[:, 2], .15) - air
        return P

class Hen:
    """A bird on two legs: body, neck and two thin legs with a hock that bends backwards."""
    def __init__(s, V, K):
        s.V, s.K = V, K; X, Y, Z = V.T; s.legs = []
        for side in (1, -1):
            m = (Z > .07) & (Z < .12) & (Y * side > 0); yc = float(np.median(Y[m])); lat = ss(-.01, .03, Y * side) * ss(.02, .07, X)
            s.legs.append(([np.array([.10, yc, .30]), np.array([.185, yc, .15]), np.array([.235, yc, .03])], (ss(.30, .18, Z) * lat, ss(.17, .13, Z) * lat, ss(.045, .02, Z) * lat)))
        s.leg = ss(.215, .165, Z); s.hip = np.array([.08, 0, .30])
        t = (X - .20) * .55 + (Z - .44) * .83; front = ss(.02, .16, X); s.w = [ss(a, b, t) * front for a, b in ((-.02, .12), (.08, .2), (.18, .28))]       # the neck bends in three places
        s.c = [np.array(c) for c in ((.20, 0, .46), (.27, 0, .58), (.34, 0, .70))]; s.wt = ss(-.2, -.34, X) * ss(.38, .5, Z); s.tail = np.array([-.24, 0, .5])
    def pose(s, legs=((0, 0, 0),) * 2, pitch=0, neck=0, look=0, tilt=0, tail=0, air=0.0, roll=0, down=False):
        P = s.V.copy(); nk = neck if isinstance(neck, tuple) else (neck * .4, neck * .3, neck * .3)
        for (j, w), a in zip(s.legs, legs):
            for i in (2, 1, 0):
                if a[i]: P = rot(P, j[i], 'y', D(a[i]) * w[i])
        for i in (2, 1, 0):
            if nk[i]: P = rot(P, s.c[i], 'y', D(nk[i]) * s.w[i])
        if look: P = rot(P, s.c[2], 'z', D(look) * (s.w[2] * .7 + s.w[1] * .3))
        if tilt: P = rot(P, s.c[2], 'x', D(tilt) * s.w[2])
        if tail: P = rot(P, s.tail, 'y', D(tail) * s.wt)
        body = 1 - s.leg
        if pitch: P = rot(P, s.hip, 'y', D(pitch) * body)
        if roll: P = rot(P, s.hip, 'x', D(roll) * body)
        if down: k = s.leg[:, None]; P = P * (1 - k) + (np.array([.06, 0, .33]) + (P - [.2, 0, .1]) * .2) * k                                                # the legs are under the feathers
        P[:, 2] -= np.percentile(P[:, 2], .15) - air
        return P

def hen_columns(q):
    P = [q.pose(), q.pose(look=48, neck=-6), q.pose(look=-52, tilt=10), q.pose(neck=-16, pitch=-5, tail=-6)]
    def leg(p, A, lift):
        p %= 1.0
        if p < .6: return (-A + 2 * A * p / .6, 0, -(-A + 2 * A * p / .6) * .8)
        u = (p - .6) / .4; a = A * math.cos(math.pi * u); f = math.sin(math.pi * u) * lift; return (a - f * .55, f * 1.25, f * .5)
    for i in range(8):                                                                      # the head stays behind for a moment and then jerks forward
        f = i / 8; g = (f * 2) % 1.0; jerk = g / .6 if g < .6 else 1 - (g - .6) / .4
        P.append(q.pose((leg(f, 26, 42), leg(f + .5, 26, 42)), pitch=2 + 2 * math.sin(4 * math.pi * f), neck=(12 - 26 * jerk, 0, -8 + 20 * jerk), roll=3 * math.sin(2 * math.pi * f)))
    for i in range(6):
        f = i / 6; P.append(q.pose((leg(f, 44, 62), leg(f + .5, 44, 62)), pitch=13, neck=(34, 4, -26), tail=-10, roll=7 * math.sin(2 * math.pi * f), air=.035 * abs(math.sin(2 * math.pi * f))))
    for a in ((34, 40, 34, 24), (37, 44, 36, 28), (27, 30, 26, 18)): P.append(q.pose(pitch=a[0], neck=a[1:], tail=6))
    P += [q.pose(down=True, neck=(-4, 0, 4)), q.pose(down=True, neck=(-4, 0, 4), look=44), q.pose(down=True, neck=(-26, 20, 26), look=-20, tail=8)]
    assert len(P) == NCOL
    return P

def swing(p, A, flex, front, duty=.62, lead=0.0):
    """The three joints of a leg at phase p (0..1): on the ground it goes from front to back, then it is lifted and brought forward."""
    p %= 1.0
    if p < duty: return (-A + 2 * A * p / duty + lead, 0, 0)
    u = (p - duty) / (1 - duty); a = A * math.cos(math.pi * u); f = math.sin(math.pi * u) * flex
    return (a + lead - f * .25, -f * .7, f * 1.3) if front else (a + lead - f * .35, f * 1.0, -f * .75)

def columns(q, kind):
    g = q.K['gait']; P = []; hare = g == 'hop'; dog = kind == 'dog'
    # ---- standing
    if hare:                                                                               # a hare that stands still sits on its hind feet, the back round
        fold = ((8, 0, 0), (8, 0, 0), (-38, 62, -66), (-38, 62, -66))
        P += [q.pose(fold, spine=10, pitch=-13, neck=8, tail=-20), q.pose(fold, spine=10, pitch=-13, neck=8, look=40, tail=-20), q.pose(fold, spine=10, pitch=-13, neck=8, look=-46, ears=14, tail=-20),
              q.pose(((16, 0, 0), (16, 0, 0), (-34, 62, -64), (-34, 62, -64)), spine=6, pitch=-25, neck=8, tail=-16)]
    else:
        t = {'cat': (18, 10), 'fox': (6, 0), 'dog': (-4, 0)}[kind]
        P += [q.pose(tail=t[0], tail2=t[1]), q.pose(look=44, tail=t[0], tail2=t[1], wag=12), q.pose(look=-50, tilt=6, tail=t[0], tail2=t[1], wag=-10), q.pose(neck=-16, head=8, tail=t[0] - 8)]
    # ---- walking: rear left, front left, rear right, front right
    for i in range(8):
        f = i / 8
        if hare:                                                                           # the slow hop: the front feet reach, then the hind feet follow together
            r = math.sin(2 * math.pi * f); c = math.cos(2 * math.pi * f); up = max(0, r)
            fr = (-22 * c - 4, -18 * up, 34 * up); rr = (-26 + 26 * math.cos(2 * math.pi * (f - .42)), 30 - 20 * math.cos(2 * math.pi * (f - .42)), -32 + 22 * math.cos(2 * math.pi * (f - .42)))
            P.append(q.pose((fr, fr, rr, rr), spine=8 + 10 * math.cos(2 * math.pi * (f - .5)), pitch=-7 - 5 * r, neck=4 + 4 * c, tail=-10, ears=8, air=.025 * up)); continue
        A = {'cat': 21, 'fox': 23, 'dog': 22}[kind]; L = [swing(f + .25 + .62 / 2, A, 44, True), swing(f + .75 + .62 / 2, A, 44, True), swing(f + .62 / 2, A * .95, 40, False), swing(f + .5 + .62 / 2, A * .95, 40, False)]
        b = math.cos(4 * math.pi * f); w = math.sin(2 * math.pi * f)
        P.append(q.pose(L, neck=(4 if kind != 'dog' else 0) + 2.5 * b, sway=4 * w, tail={'cat': 6, 'fox': 2, 'dog': -14}[kind] + 2 * b, tail2={'cat': 8, 'fox': -4, 'dog': -8}[kind], wag=9 * w))
    # ---- running: a gallop, the hare in long leaps
    for i in range(6):
        f = i / 6; c = math.cos(2 * math.pi * f); s_ = math.sin(2 * math.pi * f)           # f 0: stretched out in the air, .5: gathered
        AF, AR, SP = (46, 48, 26) if hare else (40, 40, 18) if kind == 'cat' else (38, 38, 13)
        def fl(d): a = math.cos(2 * math.pi * (f - d)); bend = max(0, -math.sin(2 * math.pi * (f - d)))
        L = []
        for d in (.0, .07):
            a = math.cos(2 * math.pi * (f - d)); up = max(0.0, math.sin(2 * math.pi * (f - d) + math.pi)); L.append((-AF * a + 2, -34 * up, 62 * up))
        for d in (.0, .05):
            a = math.cos(2 * math.pi * (f - d)); up = max(0.0, math.sin(2 * math.pi * (f - d))); L.append((AR * a - 8 - 10 * up, 52 * up + 8 * (1 - a), -44 * up - 8 * (1 - a)))
        air = (.09 if hare else .05) * max(0, c) ** .8 + .035 * max(0, -c)
        P.append(q.pose(L, spine=-SP * c + 3, pitch=(7 if hare else 5) * s_, neck=(10 if hare else 8) + 6 * c, head=-4, tail=(-18 if hare else 14) + 8 * s_, tail2=0 if hare else 8 * c, ears=52 if hare else 0, air=air))
    # ---- nose to the ground
    if hare:
        for i in range(3): P.append(q.pose(((14, -46, 34), (14, -46, 34), (-38, 62, -62), (-38, 62, -62)), spine=14, pitch=4, neck=(52, 58, 48)[i], head=(20, 12, 26)[i], look=(0, 6, -8)[i], ears=(74, 66, 80)[i], tail=-22))
    else:
        cr = {'cat': (34, 14), 'fox': (46, 16), 'dog': (48, 14)}[kind]
        for i in range(3): P.append(q.pose(((4, -24, 20), (10, -30, 22), (-6, 6, -4), (2, 2, -2)), spine=5, pitch=5, neck=cr[0] + (0, 6, 3)[i], head=cr[1] + (4, -4, 6)[i], look=(0, 9, -12)[i], tail=(8, 12, 4)[i], wag=(0, 8, -8)[i]))
    # ---- sitting, lying
    if hare:
        P += [q.pose(((34, -16, 10), (40, -22, 14), (-32, 66, -70), (-32, 66, -70)), spine=4, pitch=-40, neck=14, head=14, tail=-10), q.pose(((34, -16, 10), (40, -22, 14), (-32, 66, -70), (-32, 66, -70)), spine=4, pitch=-40, neck=14, head=14, look=38, tail=-10)]
        P.append(q.pose(((24, -106, 40), (24, -106, 40), (-52, 98, -92), (-52, 98, -92)), spine=8, pitch=2, neck=6, ears=66, tail=-24))
    else:
        si = ((29, 0, 0), (27, 0, 0), (-34, 78, -74), (-34, 78, -74)); k = {'cat': (-33, 20, -30), 'fox': (-31, 18, 14), 'dog': (-30, 18, 30)}[kind]
        P += [q.pose(si, spine=3, pitch=k[0], neck=k[1], head=8, tail=k[2], tail2=10), q.pose(si, spine=3, pitch=k[0], neck=k[1], head=8, look=42, tail=k[2], tail2=10, wag=20)]
        ly = ((16, -100, 26), (10, -94, 26), (-58, 104, -92), (-58, 104, -92)); P.append(q.pose(ly, spine=3, pitch=0, neck=6, head=6, tail=-6, tail2=-10, wag=26))
    assert len(P) == NCOL
    return P

# ---------------------------------------------------------------- scene
def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def light(sc):
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 32; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
    sc.render.film_transparent = True; sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'; sc.view_settings.view_transform = 'Standard'; sc.view_settings.look = 'None'
    cd = bpy.data.cameras.new('cam'); cam = bpy.data.objects.new('cam', cd); sc.collection.objects.link(cam); sc.camera = cam; cd.type = 'ORTHO'; cd.clip_end = 100; cam.rotation_euler = (D(60), 0, D(45))
    def sun(name, r, energy, col, angle):
        d = bpy.data.lights.new(name, 'SUN'); d.energy = energy; d.color = col; d.angle = D(angle); o = bpy.data.objects.new(name, d); sc.collection.objects.link(o); o.rotation_euler = [D(a) for a in r]
    sun('key', (50, 0, 135), 3.4, (1.0, .93, .82), 25); sun('fill', (60, 0, -20), .9, (.75, .82, 1.0), 60); sun('rim', (-55, 0, 45), 1.2, (1.0, .9, .8), 30)
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.32, .33, .36, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .55
    return cam, cd

for kind in WANT:
    K = KIND[kind]; bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, K['file'])); sc = bpy.context.scene
    ob = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    for o in list(bpy.data.objects):
        if o is not ob: bpy.data.objects.remove(o)
    ob.data.transform(ob.matrix_world); ob.parent = None; ob.matrix_world.identity(); me = ob.data; n = len(me.vertices)
    V = np.empty(n * 3, np.float64); me.vertices.foreach_get('co', V); V = V.reshape(-1, 3); V = rot(V, np.zeros(3), 'z', np.full(n, D(K['yaw'])))
    V[:, 0] -= (V[:, 0].min() + V[:, 0].max()) / 2; V /= V[:, 0].max() - V[:, 0].min(); V[:, 2] -= V[:, 2].min()
    low = V[:, 2] < .06; fr = low & (V[:, 0] > 0.0 if kind != 'fox' else V[:, 0] > .1); re_ = low & ~fr; md = lambda m: [float(np.percentile(V[m, i], 2) + np.percentile(V[m, i], 98)) / 2 for i in (0, 1)]
    if kind != 'hen': (ax_, ay_), (bx_, by_) = md(fr), md(re_); V = rot(V, np.zeros(3), 'z', np.full(n, -math.atan2(ay_ - by_, ax_ - bx_)))         # a model that stands a little askew is straightened
    low = V[:, 2] < .05; V[:, 1] -= (np.percentile(V[low, 1], 2) + np.percentile(V[low, 1], 98)) / 2
    q = Hen(V, K) if kind == 'hen' else Quad(V, K); print(kind, 'joints', [[round(float(c), 2) for c in jj] for j, _ in q.legs for jj in j][:12:3], flush=True)
    P_ = hen_columns(q) if kind == 'hen' else columns(q, kind); FR = K['frame']; AN = (FR // 2, int(round(FR * .62))); F2 = FR * SS
    bs = next(x for x in me.materials[0].node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); bs.inputs['Roughness'].default_value = .78; bs.inputs['Specular IOR Level'].default_value = .2
    nt = me.materials[0].node_tree; tex = next(x for x in nt.nodes if x.type == 'TEX_IMAGE'); hs = nt.nodes.new('ShaderNodeHueSaturation'); hs.inputs['Saturation'].default_value = .88; hs.inputs['Value'].default_value = K['gain']
    nt.links.new(tex.outputs['Color'], hs.inputs['Color']); nt.links.new(hs.outputs['Color'], bs.inputs['Base Color'])
    cam, cd = light(sc); R = cam.rotation_euler.to_matrix(); up = R @ Vector((0, 1, 0)); bk = R @ Vector((0, 0, 1)); piv = bpy.data.objects.new('piv', None); sc.collection.objects.link(piv); ob.parent = piv
    sc.render.resolution_x = sc.render.resolution_y = F2; cd.ortho_scale = FR / PX; cam.location = up * ((AN[1] - FR / 2) / PX) + bk * 20; piv.scale = (K['size'],) * 3
    cols = range(NCOL) if not TEST else TC; dirs = range(8) if not TEST else (0, 7, 2)
    if TEST: sc.cycles.samples = 10
    sheet = Image.new('RGBA', (F2 * len(cols), F2 * len(dirs)), (0, 0, 0, 0)); cx = (K['front'][0] + K['rear'][0]) / 2
    for ci, c in enumerate(cols):
        me.vertices.foreach_set('co', (P_[c] - [cx, 0, 0]).astype(np.float32).ravel()); me.update()
        for ki, k in enumerate(dirs):
            piv.rotation_euler = (0, 0, -D(k * 45)); sc.render.filepath = '/tmp/crit_%s.png' % kind; bpy.ops.render.render(write_still=True)
            sheet.paste(Image.open(sc.render.filepath).convert('RGBA'), (ci * F2, ki * F2))
    a = np.asarray(sheet)[:, :, 3]; edge = [(x, y) for y in range(len(dirs)) for x in range(len(cols)) for t in [a[y * F2:(y + 1) * F2, x * F2:(x + 1) * F2]] if (t[[0, -1]] > 30).any() or (t[:, [0, -1]] > 30).any()]
    print('%s %s, frames that touch the edge: %d %s' % (kind, sheet.size, len(edge), edge[:6]), flush=True)
    if TEST: bg = Image.new('RGBA', sheet.size, (112, 106, 94, 255)); bg.alpha_composite(sheet); bg.convert('RGB').save('/tmp/crit_test_%s.jpg' % kind, quality=90); continue
    sheet.save(os.path.join(OUT, kind + '.webp'), 'WEBP', quality=92, method=4, alpha_quality=100)
    mp = os.path.join(OUT, 'manifest.json'); man = json.load(open(mp)) if os.path.exists(mp) else {}
    man[kind] = {'frame': FR, 'anchor': list(AN), 's': SS, 'cols': NCOL, 'h': round(K['size'] * .6, 2), 'anims': {'stand': [0, 4], 'walk': [4, 8], 'run': [12, 6], 'low': [18, 3], 'sit': [21, 2], 'lie': [23, 1]}}
    with open(mp + '.' + kind, 'w') as fh: json.dump(man, fh, indent=1, sort_keys=True)
    os.replace(mp + '.' + kind, mp)
print('done')
