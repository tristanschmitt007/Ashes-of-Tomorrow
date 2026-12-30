"""Animals, mutants with their own rigs, robots."""
from art_char_outfits import *
from art_char_outfits import _mul, _u
from art_char_rig import ik
SPECS = {}; I3 = np.eye(3)
def fk(rest, par, rots, R0=I3, O0=None, off=None):
    """rest order = parents first. rots[bone] = local rotation; off[bone] = extra translation in parent space"""
    O = {}
    for b in rest:
        p = par.get(b); r = rots.get(b, I3); d = A((off or {}).get(b, (0, 0, 0)), float)
        if p is None: O[b] = (R0 @ r, A(rest[b] if O0 is None else O0, float) + d)
        else: O[b] = (O[p][0] @ r, O[p][1] + O[p][0] @ (A(rest[b], float) - rest[p] + d))
    return O
def seg(a0, b0, a1, b1, p0, p1):
    """rotation taking segment a0-b0 (pole p0) to a1-b1 (pole p1)"""
    return frame(b1 - a1, p1) @ frame(b0 - a0, p0).T
def spec(id, geo, rest, pose, size=144, anchor=(72, 112), scale=1., **kw): SPECS[id] = dict(geo=geo, rest=rest, bones=list(rest), pose=pose, size=size, anchor=anchor, layer='body', scale=scale, bare=False, **kw)
def haz(f=9, a='#a8842a', b='#1d1b19', tag='haz'):
    def p(st):
        m = st['tags'] == tag; P = st['P']; s = np.sin((P[:, 0] + P[:, 1] + P[:, 2]) * f * 6.283 / 2) > 0; st['col'][m & s] = srgb(a); st['col'][m & ~s] = srgb(b)
    return p

# ---------------------------------------------------------------- quadrupeds
def quad_rig(q):
    """q: hip, chest (x,z), leg points"""
    R = {'hip': (q['hip'][0], 0, q['hip'][1]), 'mid': ((q['hip'][0] + q['chest'][0]) / 2, 0, (q['hip'][1] + q['chest'][1]) / 2), 'chest': (q['chest'][0], 0, q['chest'][1]), 'neck': (q['neck'][0], 0, q['neck'][1]), 'head': (q['head'][0], 0, q['head'][1]), 'jaw': (q['head'][0] + .02, 0, q['head'][1] - .02), 't1': (q['tail'][0], 0, q['tail'][1]), 't2': (q['tail2'][0], 0, q['tail2'][1])}
    for n, s in (('L', 1), ('R', -1)):
        for k in 'fb':
            for j, nm in enumerate(('u', 'l', 'p')): x, z = q[k][j]; R[k + nm + n] = (x, s * q['w'], z)
    par = {'mid': 'hip', 'chest': 'mid', 'neck': 'chest', 'head': 'neck', 'jaw': 'head', 't1': 'hip', 't2': 't1'}
    R = {k: A(v, float) for k, v in R.items()}
    paw0 = {k + n: A([q[k][3][0], s * q['w'], 0]) for k in 'fb' for n, s in (('L', 1), ('R', -1))}
    st = q['stride']
    def pose(i):
        p = dict(root=(0, 0, 0), rot=(0, 0, 0), mid=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), jaw=0, t1=(0, 0, 0), t2=(0, 0, 0)); paw = {k: (0, 0, 0, 0) for k in paw0}; body = 0
        if i < 4: b = [0, .7, 1, .4][i]; p.update(root=(0, 0, -.004 * b), chest=(0, 1.5 * b, 0), neck=([-4, 0, 5, 2][i], -3 * b, 0), head=([-5, 0, 6, 2][i], 2 * b, 0), t1=([-14, 4, 14, 2][i], 0, 0), t2=([-14, -4, 14, 8][i], 0, 0), jaw=6 * b)
        elif i < 12:
            t = (i - 4) / 8; c = math.cos(2 * math.pi * t); c2 = math.cos(4 * math.pi * t + .6)
            p.update(root=(0, 0, -.012 - q['bob'] * c2), rot=(2.5 * c, 1.2 * math.sin(4 * math.pi * t), 2 * c), mid=(-4 * c, 0, 0), chest=(-4 * c, 0, -2 * c), neck=(4 * c, 6 + 2 * c2, 0), head=(3 * c, -3 - 2 * c2, 0), t1=(8 * c, -6, 0), t2=(12 * math.sin(2 * math.pi * t), 0, 0), jaw=7)
            for k, ph in (('fL', 0), ('bR', .06), ('fR', .5), ('bL', .56)):
                u = (t + ph) % 1
                if u < .55: x = st * (1 - 2 * u / .55); paw[k] = (x, 0, 0, max(0, (u - .4) / .15) * 25)
                else: v = (u - .55) / .45; e = v * v * (3 - 2 * v); paw[k] = (-st + 2 * st * e, 0, q['lift'] * math.sin(math.pi * v), 45 * math.sin(math.pi * v) + 20 * (1 - v))
        elif i < 16:
            j = i - 12; L = q['lunge']
            p.update(root=[(-.10, 0, -.07), (L * .7, 0, .03), (L, 0, -.01), (L * .4, 0, -.02)][j], rot=[(0, 6, 0), (0, -14, 0), (0, 2, 0), (0, 0, 0)][j], neck=[(0, -14, 0), (0, 6, 0), (0, 16, 8), (6, 6, 0)][j], head=[(0, 6, 0), (0, -14, 0), (0, -6, 14), (0, 0, 0)][j], jaw=[12, 40, 8, 12][j], t1=[(0, 10, 0), (0, -20, 0), (10, -10, 0), (0, 0, 0)][j])
            f = [(0, 0, 0, 0), (L + .10, 0, .12, 20), (L + .05, 0, 0, 0), (L * .5, 0, 0, 0)][j]; paw['fL'] = f; paw['fR'] = (f[0] - .06, 0, f[2] * .6, f[3]); paw['bL'] = (L * .2 * (j == 2), 0, 0, 25 * (j in (1, 2))); paw['bR'] = (-.05, 0, 0, 25 * (j in (1, 2)))
        elif i < 19: j = i - 16; p.update(root=(-.02 * (j == 1), 0, -.03), rot=(0, 3, 0), neck=(0, [-10, -20, -14][j], 0), head=(0, [4, -4, 2][j], 0), jaw=[15, 38, 18][j], t1=(0, -14, 0))
        elif i < 21: j = i - 19; p.update(root=[(-.10, .02, -.05), (-.05, 0, -.06)][j], rot=[(10, -4, 8), (4, 2, 3)][j], mid=(12 - 8 * j, 0, 0), neck=[(24, -16, 0), (8, 14, 0)][j], head=[(16, -10, 14), (4, 10, 0)][j], jaw=[34, 10][j], t1=(0, 26, 0), t2=(0, 20, 0))
        else:
            j = i - 21; ro = [14, 42, 72, 88, 90][j]; H = q['hip'][1]; z = [-.08, -.4 * H, -.62 * H, -(H - q['side']), -(H - q['side'])][j]; body = [0, .5, 1, 1, 1][j]
            p.update(root=(0, [.0, .04, .08, .10, .10][j], z), rot=(0, [4, 5, 3, 0, 0][j], ro), neck=(0, [10, 14, 4, 0, 2][j], [0, 0, 8, 4, 0][j]), head=(0, [10, 6, 0, -8, -4][j], 0), jaw=[20, 26, 22, 18, 16][j], t1=(0, [20, 10, 0, 6, 10][j], 0), t2=(0, [10, 10, 4, 8, 10][j], 0))
            for n, s in (('L', 0), ('R', 1)): paw['f' + n] = (.10 + .06 * s, 0, .03 + .05 * s, 30); paw['b' + n] = (-.10 - .07 * s, 0, .04 + .04 * s, 30)
        Rb = euler(*p['rot']); Ob = R['hip'] + A(p['root'], float)
        O = fk(R, {**par, **{k + 'u' + n: ('chest' if k == 'f' else 'hip') for k in 'fb' for n in 'LR'}, **{k + 'l' + n: k + 'u' + n for k in 'fb' for n in 'LR'}, **{k + 'p' + n: k + 'l' + n for k in 'fb' for n in 'LR'}},
               {'mid': euler(*p['mid']), 'chest': euler(*p['chest']), 'neck': euler(*p['neck']), 'head': euler(*p['head']), 'jaw': euler(0, p['jaw'], 0), 't1': euler(p['t1'][0], p['t1'][1] + q.get('tailup', 0) * (i < 21), p['t1'][2]), 't2': euler(*p['t2'])}, Rb, Ob)
        for k in 'fb':
            for n, s in (('L', 1), ('R', -1)):
                a, b, c = R[k + 'u' + n], R[k + 'l' + n], R[k + 'p' + n]; S = O[k + 'u' + n][1]; dx, dy, dz, pit = paw[k + n]; T = paw0[k + n] + A([dx, dy + s * .01, dz])
                if body: T = (1 - body) * T + body * (Rb @ (paw0[k + n] + A([dx, 0, dz]) - R['hip']) + Ob); T[2] = max(T[2], .02)
                Rp = Rb @ euler(0, pit, 0) if body else euler(0, pit, 0); C = T + Rp @ (c - paw0[k + n]); po = (Rb if body else I3) @ A([-1., 0, .1] if k == 'f' else [1., 0, .1])
                E_, C2 = ik(S, C, np.linalg.norm(b - a), np.linalg.norm(c - b), po); p0 = A([-1., 0, .1] if k == 'f' else [1., 0, .1])
                O[k + 'u' + n] = (seg(a, b, S, E_, p0, po), S); O[k + 'l' + n] = (seg(b, c, E_, C2, p0, po), E_); O[k + 'p' + n] = (Rp, C2)
        return O
    return R, pose
def fur(amp=.010, f=(26, 60, 40), seed=0): return lambda P: -amp * (np.abs(noise(P + .02 * noise(P, 12, 5)[:, None], A(f, float), seed) - .5) * 2 - .4)
def quad_body(q, R, col, belly, dark, g=1., fl=.012, eye='#1a120c', ears='flop', emi=0.):
    s = q['s']; hz, cz = q['hip'][1], q['chest'][1]; hx, cx = q['hip'][0], q['chest'][0]
    c = dict(col=col, rough=.85); T = [ell((hx + .01, 0, hz - .015 * s), (.125 * s * g, .085 * s * g, .110 * s * g), 'hip', k=.05, **c), ell(((hx * .55 + cx * .45), 0, (hz + cz) / 2 - .005), (.17 * s, .070 * s * g, .085 * s * g), 'mid', k=.06, **c), ell((cx - .05 * s, 0, cz - .035 * s), (.165 * s, .095 * s * g, .135 * s), 'chest', k=.06, **c)]
    nk, hd = R['neck'], R['head']; T += [cap(R['chest'] + A([.05 * s, 0, .02]), hd - A([.03 * s, 0, .01]), .088 * s * g, .062 * s, 'neck', k=.06, **c)]
    for n, y in (('L', 1), ('R', -1)):
        for k in 'fb':
            a, b, d = R[k + 'u' + n], R[k + 'l' + n], R[k + 'p' + n]; pw = A([q[k][3][0], y * q['w'], 0]); r = [.052, .034, .025] if k == 'f' else [.070, .040, .024]; r = [x * s * (g if j == 0 else 1) for j, x in enumerate(r)]
            T += [cap(a + A([0, 0, .02 * s]), b, r[0], r[1], k + 'u' + n, k=.035, **c), cap(b, d, r[1] * .95, r[2], k + 'l' + n, k=.02, **c), cap(d, pw + A([.0, 0, .028 * s]), r[2], r[2] * .95, k + 'p' + n, k=.015, **c), ell(pw + A([.018 * s, 0, .021 * s]), A([.040, .028, .022]) * s, k + 'p' + n, k=.012, **c)]
    def paint(st):
        P, N = st['P'], st['N']; m = np.clip((-N[:, 2] - .1) * 1.6, 0, 1) * (P[:, 2] > .3 * hz); m = m[:, None]; st['col'][:] = st['col'] * (1 - m) + srgb(belly) * m
        b = np.clip(N[:, 2] * 1.4 - .3 + .8 * (fbm(P, 8, 3) - .5), 0, 1)[:, None] * (P[:, 2] > .7 * hz)[:, None]; st['col'][:] = st['col'] * (1 - .7 * b) + srgb(dark) * .7 * b
        l = np.clip((.22 * s - P[:, 2]) / (.2 * s), 0, .6)[:, None]; st['col'][:] = st['col'] * (1 - l) + srgb(dark) * l
    return T, paint
def dog_head(R, s, col, dark, ears, muz=1., eye='#120c08', emi=0., nosec='#171210'):
    h = R['head']; at = lambda x, y, z: h + A([x, y, z]) * s; c = dict(col=col, rough=.8)
    p = [ell(at(.035, 0, .018), A([.082, .066, .064]) * s, 'head', k=.03, **c), cap(at(.08, 0, .0), at(.08 + .105 * muz, 0, -.018), .040 * s, .026 * s, 'head', k=.03, **c), ell(at(.05, .040, -.005), A([.05, .03, .04]) * s, 'head', k=.02, **c), ell(at(.05, -.040, -.005), A([.05, .03, .04]) * s, 'head', k=.02, **c)]
    for y in (1, -1):
        if ears == 'flop': p += [cap(at(.005, y * .055, .062), at(-.005, y * .092, .045), .020 * s, .022 * s, 'head', col=dark, k=.014), cap(at(-.005, y * .092, .045), at(.018, y * .098, -.012), .020 * s, .012 * s, 'head', col=dark, k=.01)]
        elif ears == 'prick': p += [cap(at(-.005, y * .046, .058), at(-.030, y * .068, .150), .026 * s, .005 * s, 'head', col=dark, k=.012)]
        else: p += [ell(at(-.012, y * .062, .060), A([.012, .036, .036]) * s, 'head', col='#8f6a5e', k=.008)]
    j = [cap(at(.06, 0, -.032), at(.075 + .085 * muz, 0, -.046), .026 * s, .016 * s, 'jaw', col=col, k=.02)]
    d = [ell(at(.088 + .112 * muz, 0, -.004), A([.014, .016, .012]) * s, 'head', col=nosec, rough=.3)] + [ell(at(.095, y * .0410, .032), A([.010] * 3) * s, 'head', col=eye, rough=.1, emi=emi) for y in (1, -1)] + [cap(at(.07, 0, -.028), at(.07 + .080 * muz, 0, -.040), .013 * s, .010 * s, 'jaw', col='#8a4038', rough=.4)]
    d += [cap(at(.085 + .085 * muz, y * .016, -.030), at(.085 + .085 * muz, y * .015, -.052), .005 * s, .002 * s, 'head', col='#d8ccb0') for y in (1, -1)] + [cap(at(.075 + .075 * muz, y * .013, -.040), at(.077 + .078 * muz, y * .013, -.022), .0045 * s, .002 * s, 'jaw', col='#d8ccb0') for y in (1, -1)]
    return p, j, d

DQ = dict(s=1., hip=(-.27, .47), chest=(.17, .49), neck=(.27, .54), head=(.355, .665), tail=(-.375, .51), tail2=(-.50, .60), w=.075, f=[(.20, .43), (.155, .26), (.195, .085), (.205, 0)], b=[(-.27, .43), (-.20, .27), (-.345, .15), (-.315, 0)], stride=.14, lift=.07, bob=.012, lunge=.14, side=.11)
def dog(teeth=True):
    R = quad_rig(DQ)[0]; col, dk = '#66492f', '#2f221a'; T, pt = quad_body(DQ, R, col, '#a08560', dk, 1.14); p, j, d = dog_head(R, 1.14, col, dk, 'flop', .92); d = d if teeth else d[:4]
    if not teeth: d[1:3] = [ell(R['head'] + A([.106, y * .0455, .036]), .0135, 'head', col='#0c0806', rough=.05) for y in (1, -1)]
    t = [cap(R['t1'] + A([.04, 0, 0]), R['t2'], .030, .026, 't1', col=col, k=.03), cap(R['t2'], R['t2'] + A([-.09, 0, .10]), .027, .010, 't2', col=dk, k=.02)]
    g = [group(T + p + t, .0095, disp=fur(.011), paint=pt, wear=.45, dirt=.3, tau=.025), group(j, .007, wear=.3), group(d, .0055, wear=.1, dirt=0)]
    ch = [q for q in T if q.bone in ('chest', 'mid')]; L = '#7b2f1c'; k = dict(col=L, rough=.5, k=.003)
    h = [band(ch, .016, (1, 0, 0), .04, .020, bone='chest', **k), band(ch + [q for q in T if q.bone == 'neck'], .016, _u(A([.75, 0, .66])), .75 * .27 + .66 * .53, .018, bone='chest', **k), shell(ch, .018, box((.12, 0, .62), (.10, .026, .08), .005), bone='chest', **k), shell(ch, .018, box((.16, 0, .36), (.13, .022, .08), .005), bone='chest', **k)]
    h += [box((.045, 0, .612), (.022, .030, .012), .006, 'chest', col='#2a201a', k=.002), cyl((.315, 0, .455), (.325, 0, .450), .018, .003, 'neck', col='#c99a3c', metal=.9, rough=.25, k=.001)] + both(lambda n, s: box((.03, s * .108, .48), (.045, .018, .038), .010, 'chest', col='#4f5138', k=.002))
    return g + [group(h, .0065, wear=.45)]
WQ = dict(DQ, s=1.15, hip=(-.31, .56), chest=(.20, .60), neck=(.32, .63), head=(.42, .70), tail=(-.43, .58), tail2=(-.56, .46), w=.082, f=[(.23, .52), (.17, .32), (.215, .10), (.23, 0)], b=[(-.31, .52), (-.21, .33), (-.39, .19), (-.355, 0)], stride=.17, lift=.08, lunge=.18, side=.12)
def wolf():
    R = quad_rig(WQ)[0]; col, dk = '#686560', '#2c2a27'; T, pt0 = quad_body(WQ, R, col, '#8d877c', dk, .78); p, j, d = dog_head(R, 1.12, col, dk, 'prick', 1.15, '#ffd07a', 1.6)
    r = np.random.default_rng(3); sp = [cap((x, 0, np.interp(x, [-.3, .2, .34], [.63, .70, .735])), (x - .05, r.uniform(-.015, .015), np.interp(x, [-.3, .2, .34], [.63, .70, .735]) + r.uniform(.035, .07)), .024, .003, 'hip' if x < -.18 else 'mid' if x < 0 else 'chest' if x < .28 else 'neck', col='#2f2c29', k=.015) for x in np.linspace(-.28, .36, 15)]
    t = [cap(R['t1'] + A([.05, 0, 0]), R['t2'], .034, .036, 't1', col=col, k=.03), cap(R['t2'], R['t2'] + A([-.10, 0, -.13]), .036, .008, 't2', col=dk, k=.02)]
    ribs = lambda P: -.008 * np.clip(np.sin((P[:, 0] + .25 * P[:, 2]) * 150), -.2, 1) * np.exp(-((P[:, 0] - .07) / .13) ** 4) * (np.abs(P[:, 1]) > .04) * (P[:, 2] > .42) * (P[:, 2] < .64)
    def pt(st):
        pt0(st); s = np.clip(fbm(st['P'], 7, 21) * 6 - 3.9, 0, .85)[:, None]; st['col'][:] = st['col'] * (1 - s) + srgb('#6e3a30') * s
    g = [group(T + p + t + sp, .0095, disp=lambda P: fur(.014)(P) + ribs(P), paint=pt, wear=.6, dirt=.3, tau=.025, cav=1.6), group(j, .007, wear=.3), group(d, .0055, wear=.1, dirt=0)]
    return g + [group([cap((-.10 + .06 * i, .07, .60 - .01 * i), (-.12 + .06 * i, .105, .66 + .02 * (i % 2)), .014, .003, 'mid' if i < 2 else 'chest', col='#b5a98c', k=.004) for i in range(4)], .006, wear=.4)]
RQ = dict(tailup=9, s=.92, hip=(-.20, .30), chest=(.13, .27), neck=(.21, .28), head=(.29, .30), tail=(-.32, .25), tail2=(-.52, .13), w=.080, f=[(.15, .22), (.105, .125), (.155, .05), (.165, 0)], b=[(-.19, .24), (-.11, .15), (-.23, .07), (-.19, 0)], stride=.09, lift=.045, bob=.010, lunge=.18, side=.11)
def rat():
    R = quad_rig(RQ)[0]; col, dk = '#5d5044', '#2e2722'; T, pt0 = quad_body(RQ, R, col, '#8f7a68', dk, 1.12); p, j, d = dog_head(R, .98, col, dk, 'round', .92, '#c03020', .8, '#a86a60')
    T += [ell((-.13, 0, .285), (.17, .105, .125), 'mid', col=col, k=.05), ell((-.22, 0, .27), (.12, .11, .12), 'hip', col=col, k=.05)]; h = R['head']
    tl = [cap((-.29, 0, .25), R['t2'], .028, .018, 't1', col='#9a7264', k=.02), cap(R['t2'], (-.70, .03, .045), .018, .012, 't2', col='#9a7264', k=.01), cap((-.70, .03, .045), (-.86, .11, .03), .012, .004, 't2', col='#9a7264', k=.01)]
    def pt(st):
        pt0(st); s = np.clip(fbm(st['P'], 9, 31) * 6 - 3.8, 0, .9)[:, None]; st['col'][:] = st['col'] * (1 - s) + srgb('#9a5a50') * s
    d += [box(h + A([.165, y * .007, -.050]), (.004, .006, .020), .002, 'head', col='#d8c070') for y in (1, -1)] + [cap(h + A([.15, y * .02, -.012]), h + A([.14, y * (.09), -.012 + z]), .0022, .001, 'head', col='#c8c0b0') for y in (1, -1) for z in (-.02, .012, .035)]
    return [group(T + p, .009, disp=fur(.013, (30, 60, 50)), paint=pt, wear=.55, dirt=.35, tau=.025), group(tl, .007, disp=lambda P: .002 * np.sin(P[:, 0] * 420), wear=.3), group(j, .006, wear=.3), group(d, .004, wear=.1, dirt=0)]
for id, q, g in (('dog', DQ, dog), ('wolf_ash', WQ, wolf), ('rat_giant', RQ, rat)): r, p = quad_rig(q); spec(id, g, r, p, scale=dict(dog=1.10, wolf_ash=1.12, rat_giant=1.2)[id])

# ---------------------------------------------------------------- many-legged
def bug_rig(segs, legs, h, head, stride, lift, wave=0, lunge=.12, flip=True, extra={}):
    """segs: [(name,(x,y,z))] first is root; legs: [(seg, hip, foot, phase)]"""
    R = {n: A(p, float) for n, p in [*segs, *extra.items()]}; par = {segs[i][0]: segs[i - 1][0] for i in range(1, len(segs))}; par.update({n: v for n, v in head.items() if v}); hp = {}
    for i, (sg, a, f, ph) in enumerate(legs):
        a, f = A(a, float), A(f, float); m = (a * .55 + f * .45); m[2] = a[2] + h; R['a%d' % i] = a; R['b%d' % i] = m; hp[i] = (sg, a, m, f, ph)
    def pose(i):
        root = A([0, 0, 0.]); rot = (0, 0, 0); rs = {}; feet = {k: A([0, 0, 0.]) for k in hp}; body = 0; md = 0
        sn = [s[0] for s in segs]
        if i < 4: b = [0, .7, 1, .5][i]; root[2] = -.010 * b; rs['head'] = euler([-4, 2, 6, 0][i], 3 * b, 0); md = 6 * b; [rs.__setitem__(n, euler([1, 2, -1, -2][i] * wave * .25, 0, 0)) for n in sn[1:] if n != 'head']
        elif i < 12:
            t = (i - 4) / 8; root[2] = .008 * math.cos(4 * math.pi * t) - .006; rot = (2 * math.sin(2 * math.pi * t), 0, 2 * math.cos(2 * math.pi * t))
            for j, n in enumerate(sn[1:]): rs[n] = euler(wave * math.sin(2 * math.pi * (t - j * .17)), 0, 0)
            for k, (_, a, m, f, ph) in hp.items():
                u = (t + ph) % 1
                if u < .55: feet[k] = A([stride * (1 - 2 * u / .55), 0, 0])
                else: v = (u - .55) / .45; e = v * v * (3 - 2 * v); feet[k] = A([stride * (2 * e - 1), 0, lift * math.sin(math.pi * v)])
        elif i < 16: j = i - 12; root[:] = [(-.07, 0, -.01), (lunge * .7, 0, .05), (lunge, 0, .0), (lunge * .3, 0, 0)][j]; rot = [(0, -8, 0), (0, -14, 0), (0, 7, 0), (0, 0, 0)][j]; rs['head'] = euler(0, [-10, -14, 12, 4][j], 0); md = [22, 30, -8, 4][j]
        elif i < 19: j = i - 16; rot = (0, [-6, -12, -8][j], 0); root[2] = .02; rs['head'] = euler(0, -8, 0); md = [18, 30, 20][j]
        elif i < 21: j = i - 19; root[:] = [(-.08, .02, .02), (-.03, 0, -.02)][j]; rot = [(8, -10, 10), (3, 4, 3)][j]; rs['head'] = euler(14 - 8 * j, -10, 0); md = 20
        else:
            j = i - 21; ro = ([18, 70, 130, 170, 176] if flip else [5, 8, 10, 11, 12])[j]; body = ([0, .6, 1, 1, 1] if flip else [.0, .3, .6, .8, .9])[j]; z = R[sn[0]][2]
            root[2] = ([.02, .05, .03, -.04, -.05] if flip else [-.03, -.35 * z, -.55 * z, -.66 * z, -.68 * z])[j]; rot = (0, 0, ro); root[1] = -.02 * j; md = 16
            for j2, n in enumerate(sn[1:]): rs[n] = euler(wave * .8 * (j / 4) * (1 if j2 % 2 else -.6), 0, 0)
            for k, (_, a, m, f, ph) in hp.items():
                y = np.sign(a[1]); cu = [0, .3, .6, .85, 1][j]; feet[k] = (A([.02 * math.sin(k * 5), -y * abs(f[1]) * .55 * cu, -.02 * cu]) if flip else A([.06 * math.sin(k * 7), y * .10 * cu, 0]))
        Rb = euler(*rot); Ob = R[sn[0]] + root; rs['mL'] = euler(md, 0, 0); rs['mR'] = euler(-md, 0, 0)
        core = {k: v for k, v in R.items() if k[0] not in 'ab' or not k[1:].isdigit()}; O = fk(core, par, rs, Rb, Ob)
        for k, (sg, a, m, f, ph) in hp.items():
            S = O[sg][1] + O[sg][0] @ (a - R[sg]); T = f + feet[k]
            if body: T = (1 - body) * T + body * (O[sg][0] @ (f + feet[k] - R[sg]) + O[sg][1]); T[2] = max(T[2], .015)
            U = O[sg][0]; p0 = A([0, 0, 1.]); po = _u((1 - body) * p0 + body * (U @ p0) + 1e-4); K, F_ = ik(S, T, np.linalg.norm(m - a), np.linalg.norm(f - m), po)
            O['a%d' % k] = (seg(a, m, S, K, p0, po), S); O['b%d' % k] = (seg(m, f, K, F_, p0, po), K)
        return O
    return R, pose, hp
def leg_geo(hp, r, col, tip, spikes=True):
    g = []
    for k, (_, a, m, f, ph) in hp.items(): 
        g += [cap(a, m, r * 1.25, r, 'a%d' % k, col=col, rough=.45, metal=.15, k=.006), ell(m, r * 1.3, 'b%d' % k, col=_mul(col, .8), k=.008), cap(m, f, r * .95, r * .25, 'b%d' % k, col=tip, rough=.4, k=.006)]
        if spikes: g += [cap(m * (1 - t) + f * t, m * (1 - t) + f * t + _u(A([-.3, np.sign(a[1]), .6])) * r * 2, r * .45, r * .1, 'b%d' % k, col=tip, k=.004) for t in (.25, .5)]
    return g
BLEG = [('body', (x, s * .13, .20), (fx, s * fy, 0), ph) for s, p in ((1, 0), (-1, .5)) for x, fx, fy, ph in ((.13, .27, .33, p), (-.01, -.01, .38, p + .5), (-.15, -.26, .34, p))]
BR, BP, BH = bug_rig([('body', (0, 0, .24)), ('head', (.22, 0, .22))], BLEG, .13, {'mL': 'head', 'mR': 'head'}, .10, .07, extra={'mL': (.30, .045, .2), 'mR': (.30, -.045, .2)})
def beetle():
    c = '#3a3431'; sh = '#514a45'
    b = [ell((-.06, 0, .24), (.24, .165, .115), 'body', col=c, rough=.4, metal=.3), ell((.17, 0, .235), (.10, .125, .085), 'body', col=c, rough=.4, metal=.3, k=.015), ell((.26, 0, .215), (.080, .080, .058), 'head', col=c, rough=.4, metal=.3, k=.01)]
    r = np.random.default_rng(5); sl = [box((x, y, .335 - 1.5 * y * y - .9 * (x + .06) ** 2), (r.uniform(.035, .06), r.uniform(.03, .05), .018), .006, 'body', R=euler(r.uniform(-40, 40), -x * 50, -y * 190), col=sh if i % 3 else '#6a4a36', metal=.5, rough=.5, k=.012) for i, (x, y) in enumerate([(x + r.uniform(-.02, .02), y + r.uniform(-.01, .01)) for x in (-.24, -.15, -.05, .04) for y in (-.105, -.04, .04, .105)])]
    sl += [cap((.16, y, .30), (.20 + .03 * (y == 0), y * 1.3, .37), .022, .004, 'body', col=sh, metal=.5, rough=.4, k=.012) for y in (-.07, 0, .07)]
    def pt(st):
        P = st['P']; n = np.abs(noise(P + .02 * noise(P, 20, 3)[:, None], 13, 8) - .5); m = (n < .020) & (P[:, 2] > .20) & (P[:, 0] < .10) & (st['cur'] < .1); st['col'][m] = srgb('#c04a18'); st['mat'][m, 2] = .7; rust_paint(.35, 2)(st); s = (np.abs(P[:, 1]) < .007) & (P[:, 0] < .08) & (P[:, 2] > .28); st['col'][s] *= .25
    g = [group(b + sl, .0085, disp=lambda P: .008 * (fbm(P, 22, 2) - .5), paint=pt, wear=.6, dirt=.2, cav=1.6), group(leg_geo(BH, .027, '#403936', '#201c1a'), .0065, wear=.5)]
    m = both(lambda n, s: [cap((.30, s * .045, .20), (.385, s * .075, .20), .020, .015, 'm' + n, col='#2a2321', metal=.4, rough=.3), cap((.385, s * .075, .20), (.44, s * .018, .205), .015, .004, 'm' + n, col='#7a6a58', metal=.4, rough=.3, k=.006), ell((.315, s * .052, .240), .014, 'head', col='#d06a20', emi=.8), cap((.30, s * .03, .26), (.40, s * .13, .36), .006, .003, 'head', col='#2a2321')])
    return g + [group(m, .0055, wear=.4, dirt=0)]
spec('slag_beetle', beetle, BR, BP, scale=1.18, glow=.12)
CS = [('s2', (0, 0, .20)), ('s1', (.17, 0, .21)), ('head', (.33, 0, .22))]
CSB = [('s3', (-.17, 0, .19)), ('s4', (-.33, 0, .17)), ('s5', (-.47, 0, .15))]
CX = {'s1': .17, 's2': 0., 's3': -.17, 's4': -.33}
CLEG = [(n, (x + dx, s * .075, .19), (x + dx * 2.4 + .01, s * fy, 0), (i * .5 + j * .25 + (0 if s > 0 else .5)) % 1) for s in (1, -1) for i, (n, x, fy) in enumerate((('s1', .17, .30), ('s2', 0, .33), ('s3', -.17, .32), ('s4', -.33, .27))) for j, dx in enumerate((.045, -.045))]
CR, CP, CH = bug_rig(CS + CSB, CLEG, .15, {'s3': 's2', 'mL': 'head', 'mR': 'head'}, .07, .06, 7, .16, False, {'mL': (.40, .035, .2), 'mR': (.40, -.035, .2)})
def crawler():
    c = '#5a5a50'; gl = '#7dff5a'; seg = [('s1', .17, .092), ('s2', 0, .100), ('s3', -.17, .094), ('s4', -.33, .080), ('s5', -.47, .056)]
    b = [ell((x, 0, .205 - .002 * i), (.105 if i < 4 else .10, r, r * .80), n, col=c, rough=.35, k=.022) for i, (n, x, r) in enumerate(seg)] + [ell((.35, 0, .215), (.085, .078, .058), 'head', col=c, rough=.35, k=.015), cap((-.52, 0, .16), (-.64, 0, .20), .026, .006, 's5', col=c, k=.02)]
    pl = [ell((x - .02, 0, .225 + .004 * i), (.085, r * 1.05, r * .80), n, col='#46473f', rough=.4, k=.004) for i, (n, x, r) in enumerate(seg)]
    def pt(st):
        P = st['P']; v = (np.abs(noise(P, 16, 5) - .5) < .022) & (P[:, 2] > .16); st['col'][v] = srgb('#57c23c'); st['mat'][v, 2] = .8; u = np.clip((.19 - P[:, 2]) / .05, 0, 1)[:, None] * .6; st['col'][:] = st['col'] * (1 - u) + srgb('#7d8f5a') * u
    e = [ell((x, s * r * .82, .245), (.020, .013, .015), n, col=gl, emi=2.2, k=.001) for n, x, r in seg[:4] for s in (1, -1)] + [ell((x, 0, .205 + r * .80), (.024, .014, .012), n, col=gl, emi=1.6, k=.001) for n, x, r in seg[:4]] + [ell((.395 - .02 * i, s * (.022 + .022 * i), .250 - .004 * i), .0105, 'head', col='#d8ff9a', emi=2.5, k=.001) for i in range(3) for s in (1, -1)]
    m = both(lambda n, s: [cap((.41, s * .035, .195), (.475, s * .055, .185), .016, .012, 'm' + n, col='#2c2a24', rough=.3), cap((.475, s * .055, .185), (.52, s * .012, .180), .012, .003, 'm' + n, col='#8d8a5a', rough=.3, k=.006)]) + [cap((.40, s * .03, .26), (.50, s * .13, .35), .006, .004, 'head', col='#6a6a55') for s in (1, -1)] + [cap((.50, s * .13, .35), (.60, s * .20, .29), .004, .002, 'head', col='#6a6a55') for s in (1, -1)]
    return [group(b + pl, .008, disp=lambda P: .005 * (fbm(P, 30, 2) - .5), paint=pt, wear=.5, dirt=.15, cav=1.5), group(leg_geo(CH, .0135, '#77775f', '#3a392e', False), .0055, wear=.4), group(e, .005, wear=0, dirt=0), group(m, .005, wear=.3, dirt=0)]
spec('glow_crawler', crawler, CR, CP, glow=.13, scale=1.15)

# ---------------------------------------------------------------- robots
def rb(c, h, bone, col, rd=.012, R=None, metal=.55, rough=.5, **kw): return box(c, h, rd, bone, R=R, col=col, metal=metal, rough=rough, k=.002, **kw)
def rc(a, b, r, bone, col, rd=.005, metal=.6, rough=.45, **kw): return cyl(a, b, r, rd, bone, col=col, metal=metal, rough=rough, k=.002, **kw)
def rg(p, vox=.0085, r=.40, hz=9, seed=2, **kw): return group([setattr(q, 'rigid', True) or q for q in p], vox, paint=chain(haz(hz), rust_paint(r, seed)), **{**dict(wear=.6, dirt=.4, dirt_z=.5, seed=seed, tau=.004, disp=lambda P: .003 * (fbm(P, 12, seed) - .5)), **kw})
def track(bone, y, x0, x1, r, w, col='#2b2927', lug=.04, ph=0):
    """closed belt around two wheels, with lugs at phase ph"""
    p = [box(((x0 + x1) / 2, y, r), ((x1 - x0) / 2 + r, w, r), r * .98, bone, col=col, rough=.8, k=.002)]; L = x1 - x0; per = 2 * L + 2 * math.pi * r; n = int(per / lug)
    for i in range(n):
        d = ((i + ph) * per / n) % per
        if d < L: c, a = (x1 - d, 2 * r), 0
        elif d < L + math.pi * r: t = (d - L) / r; c, a = (x0 - r * math.sin(t), r + r * math.cos(t)), t
        elif d < 2 * L + math.pi * r: c, a = (x0 + d - L - math.pi * r, 0), 0
        else: t = (d - 2 * L - math.pi * r) / r; c, a = (x1 + r * math.sin(t), r - r * math.cos(t)), t
        nx, nz = (0, 1 if d < L else -1) if a == 0 else ((c[0] - (x0 if d < L + math.pi * r else x1)) / r, (c[1] - r) / r)
        F = frame((nx, 0, nz), (0, 1, 0)); p.append(box((c[0] + nx * .004, y, max(c[1] + nz * .004, .006)), (.010, .014 if lug < .06 else .022, w * 1.02)[0:1] + ((.012, w * 1.02) if lug < .06 else (.020, w * 1.02)), .004, bone, R=F, col=_mul(col, .75), rough=.85, k=.001))
    return p
walkphase = lambda f: (f - 4) % 4 if 4 <= f < 12 else 0
# pip
PR = {'base': (0, 0, .14), 'body': (0, 0, .24), 'head': (0, 0, .56), 'aL': (.02, .17, .43), 'fL': (.09, .19, .30), 'aR': (.02, -.17, .43), 'fR': (.09, -.19, .30)}; PR = {k: A(v, float) for k, v in PR.items()}
PP = {'body': 'base', 'head': 'body', 'aL': 'body', 'fL': 'aL', 'aR': 'body', 'fR': 'aR'}
def pip_pose(i):
    r = {}; R0 = I3; O0 = PR['base'].copy(); e = lambda *a: euler(*a)
    if i < 4: b = [0, .7, 1, .4][i]; r = {'head': e([-14, 0, 14, 6][i], -4 + 4 * b, [0, 6, 0, -5][i]), 'aL': e(0, -8 - 6 * b), 'aR': e(0, -8 + 4 * b)}
    elif i < 12: t = 2 * math.pi * (i - 4) / 8; O0[2] += .006 * math.sin(2 * t); r = {'body': e(0, 4 + 1.5 * math.sin(2 * t), 1.5 * math.sin(t)), 'head': e(5 * math.sin(t), -4 - 2.5 * math.sin(2 * t + 1), 3 * math.sin(t + 1)), 'aL': e(0, 14 * math.sin(t)), 'aR': e(0, -14 * math.sin(t))}
    elif i < 16: j = i - 12; O0[0] += [-.05, .04, .10, .03][j]; r = {'body': e([-16, 10, 22, 6][j], [-8, 6, 10, 2][j]), 'aR': e(0, [40, -60, -82, -30][j]), 'fR': e(0, [-50, -10, 4, -10][j]), 'head': e([14, -6, -16, 0][j], 0)}
    elif i < 19: j = i - 16; O0[0] -= .03 * (j == 1); r = {'body': e(0, [-3, -9, -5][j]), 'aR': e(0, [-70, -80, -72][j]), 'fR': e(0, -16), 'head': e(0, [4, 8, 5][j], 6)}
    elif i < 21: j = i - 19; O0[0] -= [.07, .03][j]; R0 = e([8, 3][j], [-9, 3][j], [7, -2][j]); r = {'head': e([22, 10][j], [-18, 10][j], 12), 'aL': e(0, -60 + 30 * j), 'aR': e(0, -50 + 30 * j)}
    else: j = i - 21; q = [.15, .45, .8, 1.03, 1][j]; R0 = e(0, 0, 84 * q); O0 += A([0, -.05 * q, .06 * q]); r = {'head': e(20 * q, 24 * q, 14 * q), 'aL': e(0, -30 * q), 'aR': e(0, 40 * q), 'fL': e(0, 20 * q)}
    return fk(PR, PP, r, R0, O0)
def pip(ph=0):
    dead = ph == 4; ph = ph % 4
    ye, gr, dk = '#8d7a3c', '#6b6c62', '#2c2c2a'
    g = track('base', .135, -.12, .12, .075, .040, ph=ph / 4) + track('base', -.135, -.12, .12, .075, .040, ph=ph / 4) + [rb((0, 0, .13), (.13, .10, .05), 'base', '#4a4944')] + [rc((x, s * .15, .075), (x, s * .183, .075), .045 if x else .030, 'base', gr) for x in (-.12, 0, .12) for s in (1, -1)]
    b = [rb((0, 0, .355), (.115, .135, .135), 'body', ye, .035, metal=.3), rb((.112, 0, .30), (.012, .095, .045), 'body', '#5a5b52', .006), *[rb((.124, 0, .278 + .018 * i), (.004, .075, .004), 'body', dk, .002) for i in range(3)], rb((0, 0, .232), (.122, .142, .018), 'body', ye, .005, tag='haz', metal=.2), rb((-.125, 0, .37), (.03, .085, .085), 'body', '#565a50', .012),
         rb((.116, .055, .405), (.005, .040, .028), 'body', '#d0c8a8', .003, metal=0), rb((.121, .055, .405), (.002, .026, .004), 'body', '#7a2b1c', .001, metal=0), rc((.113, -.065, .40), (.124, -.065, .40), .020, 'body', '#a34a22'), rc((0, 0, .48), (0, 0, .56), .030, 'body', dk), rc((-.02, -.137, .33), (-.02, -.150, .33), .03, 'body', gr)]
    h = [rb((.015, 0, .635), (.095, .115, .070), 'head', ye, .035, metal=.3), rb((-.02, 0, .708), (.06, .08, .010), 'head', gr, .006), rc((.10, .028, .640), (.140, .028, .640), .056, 'head', gr), rc((.10, -.072, .650), (.125, -.072, .650), .026, 'head', gr), rc((-.03, .088, .70), (-.045, .092, .84), .0055, 'head', dk, .002), ell((-.045, .092, .845), .013, 'head', col='#b5321c', emi=1.0, k=.001), rb((.075, .028, .702), (.055, .062, .006), 'head', ye, .004, R=euler(0, 12), metal=.3), rc((.0, -.112, .635), (.0, -.135, .635), .035, 'head', dk), rc((.0, .112, .635), (.0, .135, .635), .035, 'head', dk)]
    ey = [ell((.136, .028, .640), (.014, .043, .043), 'head', col='#ffc45a', emi=1.7, k=.001), ell((.146, .028, .640), (.008, .018, .018), 'head', col='#fff3cc', emi=3, k=.001), ell((.123, -.072, .650), (.009, .017, .017), 'head', col='#ff9a3a', emi=1.2, k=.001)]
    a = []
    for n, s in (('L', 1), ('R', -1)):
        A0, F0 = PR['a' + n], PR['f' + n]; a += [ell(A0, .032, 'a' + n, col=gr, metal=.6), cap(A0, F0, .017, .017, 'a' + n, col=dk, metal=.5, rough=.5), ell(F0, .024, 'f' + n, col=gr, metal=.6), cap(F0, F0 + A([.10, 0, -.02]), .018, .020, 'f' + n, col=ye, metal=.3), *[cap(F0 + A([.10, y * .5, -.02]), F0 + A([.155, y, -.02 + z]), .009, .006, 'f' + n, col=gr, metal=.7, rough=.4) for y, z in ((.022, 0), (-.022, 0), (0, .024))]]
    if dead:
        for q in ey: q.col, q.emi = q.col * .10, 0
    return [rg(g, .0075, .35), rg(b, .007, .36), rg(h, .0065, .33), rg(a, .006, .3), group(ey, .005, wear=0, dirt=0)]
spec('robot_pip', pip, PR, pip_pose, variants=5, vmap=lambda f: 4 if f >= 24 else walkphase(f), glow=.13, scale=1.15)

# guard: digitigrade walker
GR = {'pel': (0, 0, .92), 'tor': (0, 0, 1.05), 'head': (.12, 0, 1.52), 'gun': (.02, -.36, 1.36), 'gf': (.02, -.36, 1.10), 'cl': (.02, .36, 1.36), 'cf': (.02, .38, 1.06)}
for n, s in (('L', 1), ('R', -1)): GR.update({'u' + n: (0, s * .17, .88), 'l' + n: (.17, s * .18, .56), 'm' + n: (-.12, s * .19, .26), 'p' + n: (.0, s * .19, .05)})
GR = {k: A(v, float) for k, v in GR.items()}; GP = {'tor': 'pel', 'head': 'tor', 'gun': 'tor', 'gf': 'gun', 'cl': 'tor', 'cf': 'cl'}
def guard_pose(i):
    e = euler; r = {'gf': e(0, -72), 'cf': e(0, -50), 'gun': e(0, 14), 'cl': e(0, 10)}; O0 = GR['pel'].copy(); R0 = I3; ft = {'L': [.04, 0, 0, 0], 'R': [-.04, 0, 0, 0]}
    O0[2] -= .03
    if i < 4: b = [0, .7, 1, .4][i]; O0[2] -= .006 * b; r.update(head=e([-18, 0, 18, 8][i], 2), tor=e([-3, 0, 3, 1][i], 1))
    elif i < 12:
        t = (i - 4) / 8; s, c = math.sin(2 * math.pi * t), math.cos(2 * math.pi * t); O0[2] -= .02 + .022 * math.cos(4 * math.pi * t - .5); O0[1] -= .035 * s; R0 = e(4 * c, 3, -2.5 * s); r.update(tor=e(-6 * c, 2 + 1.5 * math.cos(4 * math.pi * t), 2 * s), head=e(3 * c, 0)); r['gf'] = e(0, -72 + 3 * math.cos(4 * math.pi * t)); r['cl'] = e(0, 10 - 10 * c)
        for n, ph in (('R', 0), ('L', .5)):
            u = (t + ph) % 1
            if u < .58: ft[n] = [.24 * (1 - 2 * u / .58), 0, 0, 0 if u < .45 else 20 * (u - .45) / .13]
            else: v = (u - .58) / .42; q = v * v * (3 - 2 * v); ft[n] = [.24 * (2 * q - 1), 0, .13 * math.sin(math.pi * v), 26 * math.sin(math.pi * v)]
    elif i < 16: j = i - 12; O0[0] += [-.06, .04, .12, .04][j]; O0[2] -= .05; r.update(tor=e([26, -6, -34, -12][j], [-4, 6, 14, 4][j]), cl=e([20, 0, -14, 0][j], [30, -56, -72, -20][j]), cf=e(0, [-80, -30, -6, -40][j]), head=e([-22, 4, 28, 8][j], 0)); ft = {'L': [[0, .16, .24, .14][j], 0, 0, 0], 'R': [-.14, 0, 0, 0]}
    elif i < 19: j = i - 16; O0[0] -= [.0, .045, .02][j]; O0[2] -= .05; r.update(tor=e(-4, [2, -4, 0][j]), gun=e(3, [-14, -18, -15][j]), gf=e(0, [-76, -78, -76][j]), head=e(4, 0)); ft = {'L': [.14, 0, 0, 0], 'R': [-.14, 0, 0, 0]}
    elif i < 21: j = i - 19; O0 += A([[-.09, -.03][j], .02, -.05]); R0 = e(6, [-7, 4][j], [5, -2][j]); r.update(tor=e([16, 6][j], [-10, 8][j], 6), head=e([20, 4][j], [-10, 12][j], 8), cl=e(0, -20)); ft = {'L': [.1, 0, 0, 0], 'R': [-.14, 0, 0, 0]}
    else:
        j = i - 21; q = [.12, .4, .8, 1, 1][j]; O0 += A([[.02, .05, .02, .0, .0][j], 0, [-.12, -.34, -.56, -.70, -.69][j]]); R0 = e(6 * q, [6, 12, 20, 12, 12][j], 8 * q); r = {'tor': e(10 * q, [6, 22, 44, 66, 63][j], 6 * q), 'head': e(14 * q, [10, 14, 10, -16, -8][j], 10 * q), 'gun': e(-16 * q, -20 - 95 * q), 'gf': e(0, -60 + 28 * q), 'cl': e(24 * q, -10 - 112 * q), 'cf': e(0, -50 + 20 * q)}; ft = {'L': [.10 + .02 * j, .06 * q, 0, 0], 'R': [-.12, -.08 * q, 0, 0]}
    O = fk({k: v for k, v in GR.items() if k[0] not in 'ulmp' or k == 'pel'}, GP, r, R0, O0)
    for n, s in (('L', 1), ('R', -1)):
        a, b, c, d = (GR[k + n] for k in 'ulmp'); S = O['pel'][1] + O['pel'][0] @ (a - GR['pel']); f = ft[n]; T = A([d[0] + f[0], d[1] + f[1], f[2]]); Rf = e(0, f[3]); An = T + Rf @ A([0, 0, d[2]])
        L1, L2, L3 = np.linalg.norm(b - a), np.linalg.norm(c - b), np.linalg.norm(d - c); lean = _u((c - d) + A([-(An[0] - S[0]) * .25 - .10 * max(0, .75 - S[2]), 0, 0])); C = An + lean * L3; K, C2 = ik(S, C, L1, L2, A([1., 0, .1])); pz = A([1., 0, .1])
        O['u' + n] = (seg(a, b, S, K, pz, pz), S); O['l' + n] = (seg(b, c, K, C2, pz, pz), K); O['m' + n] = (seg(c, d, C2, An, pz, pz), C2); O['p' + n] = (Rf, An)
    return O
def guard():
    st, dk, rd = '#5e6262', '#2b2d2e', '#7a2b1c'; p = [rb((0, 0, .93), (.12, .15, .07), 'pel', dk, .03), rc((0, 0, .98), (0, 0, 1.08), .085, 'pel', '#4b4d4c')]
    p += [rb((.0, 0, 1.27), (.17, .235, .20), 'tor', st, .06), rb((.150, 0, 1.30), (.05, .17, .13), 'tor', '#6b6f6c', .03, R=euler(0, -14)), rb((.205, .085, 1.31), (.010, .045, .05), 'tor', '#454846', .004, R=euler(0, -14)), rb((.196, -.07, 1.37), (.010, .06, .012), 'tor', rd, .003, R=euler(0, -14), metal=.2), rb((.02, 0, 1.095), (.155, .205, .024), 'tor', st, .006, tag='haz', metal=.2), rb((-.20, 0, 1.30), (.06, .16, .15), 'tor', '#47494a', .02), *[rc((-.235, s * .09, 1.40), (-.255, s * .09, 1.60), .028, 'tor', dk) for s in (1, -1)], *[rb((-.262, 0, 1.24 + .035 * i), (.006, .12, .008), 'tor', dk, .003) for i in range(5)]]
    h = [rb((.12, 0, 1.545), (.10, .095, .060), 'head', '#6b6f6c', .03), rb((.13, 0, 1.600), (.105, .085, .010), 'head', '#4a4d4c', .008), rb((.215, 0, 1.550), (.012, .078, .024), 'head', dk, .008), rc((.08, .095, 1.55), (.08, .115, 1.55), .03, 'head', dk), rc((.05, -.07, 1.6), (.03, -.075, 1.76), .006, 'head', dk, .002)]
    ey = [rb((.226, 0, 1.552), (.005, .062, .009), 'head', '#ff3a1c', .004, emi=2.6), ell((.225, .045, 1.552), (.010, .014, .014), 'head', col='#ffb08a', emi=3, k=.001)]
    for n, s, B_, F_ in (('L', 1, 'cl', 'cf'), ('R', -1, 'gun', 'gf')): p += [rc((.02, s * .22, 1.40), (.02, s * .30, 1.40), .06, 'tor', dk), rb((.01, s * .345, 1.42), (.10, .070, .085), B_, st, .035), rb((.01, s * .345, 1.505), (.095, .068, .008), B_, rd if s > 0 else st, .005, metal=.3), rc((.02, s * .36, 1.36), (.02, s * .365, 1.10), .042, B_, '#4b4d4c'), rc((.02, s * .315, 1.09), (.02, s * .42, 1.09), .058, F_, dk)]
    p += [rb((.02, -.365, .92), (.062, .058, .15), 'gf', '#565a58', .015), *[rc((.02 + .026 * math.cos(a), -.365 + .026 * math.sin(a), .80), (.02 + .026 * math.cos(a), -.365 + .026 * math.sin(a), .58), .012, 'gf', dk, .003) for a in (0, 1.57, 3.14, 4.71)], rc((.02, -.365, .69), (.02, -.365, .705), .047, 'gf', st), rb((-.06, -.365, .90), (.03, .05, .07), 'gf', '#5b5236', .008)]
    p += [rb((.02, .38, .93), (.055, .055, .12), 'cf', st, .015), rb((.09, .39, .96), (.014, .115, .20), 'cf', '#5a5d5a', .01, tag='haz', metal=.2), *[cap((.02 + x, .38 + y, .82), (.02 + x * 1.6, .38 + y * 1.6, .70), .018, .008, 'cf', col=dk, metal=.7, rough=.4) for x, y in ((-.03, -.03), (-.03, .03), (.03, 0))]]
    for n, s in (('L', 1), ('R', -1)):
        a, b, c, d = (GR[k + n] for k in 'ulmp'); p += [rc(a + A([0, -.05 * s, 0]), a + A([0, .05 * s, 0]), .075, 'u' + n, dk), cap(a, b, .062, .048, 'u' + n, col=st, metal=.55, rough=.5), rc(b - A([0, .06, 0]), b + A([0, .06, 0]), .058, 'l' + n, dk), cap(b, c, .045, .036, 'l' + n, col='#4b4d4c', metal=.6, rough=.45), rb(b * .55 + c * .45 + A([.045, 0, .045]), (.02, .055, .12), 'l' + n, st, .01, R=euler(0, 43)), rc(c - A([0, .05, 0]), c + A([0, .05, 0]), .045, 'm' + n, dk), cap(c, d + A([0, 0, .01]), .036, .034, 'm' + n, col=st, metal=.55, rough=.5), cap(a + A([-.07, 0, -.05]), b + A([-.05, 0, -.03]), .016, .016, 'u' + n, col='#8c8a80', metal=.8, rough=.3),
            rb(d + A([.02, 0, -.018]), (.10, .070, .028), 'p' + n, dk, .012), *[rb(d + A([.14, y, -.028]), (.055, .022, .020), 'p' + n, '#4b4d4c', .008) for y in (-.045, .045)], rb(d + A([-.10, 0, -.028]), (.04, .03, .020), 'p' + n, '#4b4d4c', .008)]
    return [rg(p, .0095, .36, 7, dirt_z=.7), rg(h, .008, .36), group(ey, .005, wear=0, dirt=0)]
spec('robot_guard', guard, GR, guard_pose, size=192, anchor=(96, 148), glow=.13)

# turret
TR = {k: A(v, float) for k, v in {'base': (0, 0, .1), 'yaw': (0, 0, .62), 'head': (0, 0, .80), 'bar': (.20, 0, .82)}.items()}; TP = {'yaw': 'base', 'head': 'yaw', 'bar': 'head'}
def turret_pose(i):
    y = pi = 0; ro = 0; b = 0; R0 = I3; off = {}
    if i < 4: y = [-16, -4, 14, 4][i]
    elif i < 12: y = 22 * math.sin(2 * math.pi * (i - 4) / 8)
    elif i < 16: y = [-18, 12, 26, 6][i - 12]; pi = [-4, 8, 10, 2][i - 12]
    elif i < 19: b = [0, -.07, -.03][i - 16]; pi = [0, -4, -2][i - 16]
    elif i < 21: y = [18, 6][i - 19]; pi = [-14, 8][i - 19]; ro = [8, -3][i - 19]
    else: j = i - 21; y = [6, 14, 22, 26, 26][j]; pi = [-10, 10, 26, 34, 32][j]; ro = [4, 10, 16, 20, 19][j]; off['head'] = (0, -.01 * j, -.018 * j)
    off['bar'] = (b, 0, 0); return fk(TR, TP, {'yaw': euler(y), 'head': euler(0, pi, ro)}, R0, None, off)
def turret(dead=0):
    gr, dk, st = '#5c6058', '#2b2c2a', '#6d6f69'; p = [rc((0, 0, 0), (0, 0, .05), .26, 'base', dk, .01), rc((0, 0, .05), (0, 0, .085), .22, 'base', gr, .008, tag='haz')]
    for i in range(3):
        a = i * 2.094 + .4; c, s = math.cos(a), math.sin(a); p += [cap((c * .30, s * .30, .035), (c * .09, s * .09, .44), .030, .036, 'base', col=gr, metal=.55, rough=.5), rc((c * .30, s * .30, 0), (c * .30, s * .30, .04), .065, 'base', dk), rc((c * .30, s * .30, .04), (c * .30, s * .30, .065), .022, 'base', st)]
    p += [rc((0, 0, .06), (0, 0, .56), .070, 'base', st), rc((0, 0, .30), (0, 0, .34), .085, 'base', dk), rc((0, 0, .54), (0, 0, .60), .125, 'base', dk), cap((.08, .05, .10), (.09, .07, .50), .012, .012, 'base', col='#7a4a2a', metal=.2)]
    p += [rc((0, 0, .60), (0, 0, .655), .135, 'yaw', st), rb((0, .165, .76), (.07, .020, .12), 'yaw', gr, .01), rb((0, -.165, .76), (.07, .020, .12), 'yaw', gr, .01), rc((0, -.20, .80), (0, .20, .80), .04, 'yaw', dk)]
    h = [rb((.0, 0, .82), (.19, .135, .095), 'head', gr, .035), rb((.02, 0, .918), (.14, .10, .012), 'head', '#4a4d46', .008), rb((-.19, 0, .82), (.03, .10, .07), 'head', dk, .012), rb((.17, 0, .845), (.045, .12, .045), 'head', st, .012, R=euler(0, 18)), rc((.18, -.085, .895), (.225, -.085, .895), .032, 'head', dk), rb((-.06, .170, .76), (.08, .035, .06), 'head', '#5b5236', .01), rb((-.04, 0, .82), (.018, .139, .099), 'head', '#7a2b1c', .03, metal=.3)]
    h += [q for y in (.055, -.055) for q in (rc((.18, y, .80), (.50, y, .80), .019, 'bar', dk), rc((.22, y, .80), (.36, y, .80), .029, 'bar', st), rc((.48, y, .80), (.53, y, .80), .025, 'bar', dk))]
    ey = [ell((.224, -.085, .895), (.012, .024, .024), 'head', col='#3a1a14' if dead else '#ff3a1c', emi=0 if dead else 2.4, k=.001)]
    g = [rg(p, .0085, .42, 8), rg(h, .008, .38, 8), group(ey, .005, wear=0, dirt=0)]
    if dead: [x.col.__imul__(A([.55, .52, .5])) for x in g]
    return g
def tflash():
    return [group([q for y in (.055, -.055) for q in ([cap((.53, y, .80), (.66, y, .80), .032, .004, 'bar', col='#ffcf70', emi=4, k=.02)] + [cap((.53, y, .80), (.58, y + math.cos(a) * .07, .80 + math.sin(a) * .07), .014, .003, 'bar', col='#ff9a30', emi=3, k=.015) for a in (.5, 2.1, 3.7, 5.2)])], .006, wear=0, dirt=0)]
spec('turret', turret, TR, turret_pose, variants=2, vmap=lambda f: int(f >= 22), glow=.13, flash=tflash)
def gflash(): return [group([cap((.02, -.365, .58), (.02, -.365, .44), .042, .005, 'gf', col='#ffcf70', emi=4, k=.02)] + [cap((.02, -.365, .58), (.02 + math.cos(a) * .09, -.365 + math.sin(a) * .09, .52), .018, .003, 'gf', col='#ff9a30', emi=3, k=.015) for a in (.3, 1.6, 2.8, 4.1, 5.3)], .006, wear=0, dirt=0)]
SPECS['rat_giant'].update(size=168, anchor=(84, 131))
SPECS['robot_guard']['flash'] = gflash
def pflash(): F0 = PR['fR']; return [group([cap(F0 + A([.16, 0, -.02]), F0 + A([.25, 0, -.02]), .020, .004, 'fR', col='#bfe0ff', emi=4, k=.01)] + [cap(F0 + A([.16, 0, -.02]), F0 + A([.22, math.cos(a) * .06, -.02 + math.sin(a) * .06]), .008, .002, 'fR', col='#8fc4ff', emi=3, k=.005) for a in (.5, 2, 3.4, 4.9)], .005, wear=0, dirt=0)]
SPECS['robot_pip']['flash'] = pflash

# foreman (boss)
FR = {k: A(v, float) for k, v in {'base': (0, 0, .45), 'cab': (-.05, 0, .85), 'eye': (.42, .22, 1.62), 'b1': (.10, -.28, 1.85), 'b2': (.55, -.30, 2.62), 'b3': (1.10, -.30, 1.95), 'g1': (.18, .62, 1.35), 'g2': (.60, .66, 1.12)}.items()}
FP = {'cab': 'base', 'eye': 'cab', 'b1': 'cab', 'b2': 'b1', 'b3': 'b2', 'g1': 'cab', 'g2': 'g1'}
def fore_pose(i):
    e = euler; r = {}; R0 = I3; O0 = FR['base'].copy()
    if i < 4: b = [0, .7, 1, .4][i]; r = {'cab': e([-3, 0, 3, 1][i]), 'eye': e([-14, 2, 14, 4][i], 4 * b), 'b1': e(0, -2 * b), 'b2': e(0, 3 * b), 'b3': e(0, [-4, 0, 5, 2][i]), 'g1': e(0, 3 * b), 'g2': e(0, -4 * b)}
    elif i < 12: t = 2 * math.pi * (i - 4) / 8; O0[2] += .012 * math.sin(2 * t); R0 = e(0, 1.0 * math.sin(2 * t + 1), .8 * math.sin(t)); r = {'cab': e(2 * math.sin(t), 1.2 * math.sin(2 * t)), 'eye': e(8 * math.sin(t), 0), 'b1': e(0, 2 * math.sin(2 * t)), 'b2': e(0, -3 * math.sin(2 * t)), 'b3': e(0, 8 * math.sin(t)), 'g1': e(0, 4 * math.sin(t)), 'g2': e(0, -5 * math.sin(t))}
    elif i < 16: j = i - 12; O0[0] += [-.08, .02, .08, .02][j]; r = {'cab': e([18, 4, -14, -6][j], [-4, 0, 5, 2][j]), 'b1': e(0, [-26, 4, 34, 18][j]), 'b2': e(0, [-20, -26, -14, -6][j]), 'b3': e(0, [-20, 10, -10, 0][j]), 'eye': e([-16, 0, 12, 6][j], [-6, 6, 14, 6][j]), 'g1': e(0, [20, 6, -10, 0][j])}
    elif i < 19: j = i - 16; O0[0] -= [0, .05, .02][j]; r = {'cab': e([-10, -12, -10][j], [0, -3, -1][j]), 'g1': e(-4, [-26, -34, -28][j]), 'g2': e(0, [6, 10, 7][j]), 'eye': e(8, 2), 'b1': e(0, -10), 'b2': e(0, -6)}
    elif i < 21: j = i - 19; O0[0] -= [.08, .03][j]; R0 = e([4, 1][j], [-4, 2][j], [3, -1][j]); r = {'cab': e([12, 5][j], [-5, 4][j], 4), 'eye': e([26, 8][j], [-16, 14][j]), 'b1': e(0, -14 + 10 * j), 'b2': e(0, 14 - 6 * j), 'b3': e(0, 26 - 10 * j), 'g1': e(8, -20)}
    else: j = i - 21; q = [.12, .4, .8, 1.03, 1][j]; O0[2] -= .06 * q; R0 = e(0, 2 * q, 5 * q); r = {'cab': e(12 * q, 17 * q, 10 * q), 'eye': e(20 * q, 44 * q, 10 * q), 'b1': e(-6 * q, 62 * q), 'b2': e(0, -20 * q), 'b3': e(0, -46 * q), 'g1': e(6 * q, 20 * q), 'g2': e(0, 30 * q)}
    return fk(FR, FP, r, R0, O0)
def foreman(v=0):
    ph, dead = (v, 0) if v < 4 else (0, 1); ye, dk, st, rd = '#8a6f30', '#2a2826', '#5b5a55', '#6d3320'
    b = track('base', .56, -.48, .48, .24, .15, lug=.11, ph=ph / 4) + track('base', -.56, -.48, .48, .24, .15, lug=.11, ph=ph / 4) + [rc((x, s * .60, .24), (x, s * .725, .24), r, 'base', st, .012) for x, r in ((-.48, .17), (-.16, .11), (.16, .11), (.48, .17)) for s in (1, -1)] + [rc((x, s * .72, .24), (x, s * .745, .24), .05, 'base', dk) for x in (-.48, .48) for s in (1, -1)]
    b += [rb((0, 0, .42), (.58, .42, .17), 'base', '#4a4842', .03), rb((.62, 0, .38), (.05, .46, .15), 'base', ye, .015, tag='haz', metal=.2), rb((-.60, 0, .42), (.05, .38, .12), 'base', dk, .015), rc((-.05, 0, .58), (-.05, 0, .70), .36, 'base', dk, .02), rb((0, .56, .52), (.62, .17, .018), 'base', ye, .008), rb((0, -.56, .52), (.62, .17, .018), 'base', ye, .008)]
    c = [rb((-.08, 0, 1.12), (.44, .42, .40), 'cab', ye, .07, metal=.35), rb((.32, .05, 1.10), (.08, .30, .24), 'cab', '#4b4a45', .02), *[rb((.405, .05, .96 + .065 * i), (.008, .25, .016), 'cab', dk, .004) for i in range(5)], rb((-.05, 0, .755), (.46, .44, .045), 'cab', ye, .01, tag='haz', metal=.2), rb((-.54, 0, 1.08), (.12, .36, .32), 'cab', '#55534d', .03), *[rb((-.665, 0, .90 + .07 * i), (.008, .28, .018), 'cab', dk, .005) for i in range(6)],
         *[rc((-.55, y, 1.35), (-.58, y, 1.86), .050, 'cab', rd, .008) for y in (.18, .30)], *[rc((-.58, y, 1.84), (-.60, y, 1.96), .062, 'cab', dk, .008) for y in (.18, .30)], rb((-.10, .05, 1.54), (.30, .30, .04), 'cab', '#4b4a45', .015), rb((.02, .430, 1.22), (.20, .012, .13), 'cab', '#6f5a2a', .006), rb((.02, .444, 1.24), (.12, .004, .018), 'cab', '#c9b88a', .002, metal=0), rb((.02, .444, 1.19), (.08, .004, .012), 'cab', '#c9b88a', .002, metal=0), rc((-.20, .42, 1.05), (-.20, .46, 1.05), .07, 'cab', st),
         rc((.10, -.42, 1.20), (.10, -.52, 1.20), .10, 'cab', dk), rb((.05, -.28, 1.66), (.17, .16, .18), 'cab', '#5b4f30', .025), rc((.30, .22, 1.52), (.42, .22, 1.62), .05, 'cab', dk), *[cap((-.40, s * .30, 1.50), (.30, s * .36, 1.50), .012, None, 'cab', col=st, metal=.7) for s in (1,)]]
    e_ = [rc((.40, .22, 1.64), (.66, .22, 1.60), .175, 'eye', st, .015), rc((.62, .22, 1.606), (.69, .22, 1.595), .190, 'eye', ye, .012), rc((.34, .22, 1.65), (.42, .22, 1.635), .11, 'eye', dk, .01), rb((.60, .22, 1.80), (.13, .15, .010), 'eye', ye, .006, R=euler(0, 9)), *[cap((.70, .22 + y, 1.45), (.695, .22 + y, 1.74), .007, None, 'eye', col=dk, metal=.7) for y in (-.09, 0, .09)]]
    def boom(a, b_, n, w, col=ye):
        a, b_ = A(a, float), A(b_, float); d = b_ - a; L = np.linalg.norm(d); F = frame(d, (0, 0, 1.)); m = (a + b_) / 2; q = [rb(m + F @ A([0, s1 * w, s2 * w]), (L / 2, .022, .022), n, col, .006, R=F) for s1 in (1, -1) for s2 in (1, -1)]; k = max(2, int(L / .17))
        for i in range(k):
            t0, t1 = -L / 2 + L * i / k, -L / 2 + L * (i + 1) / k
            for s1 in (1, -1): q.append(cap(m + F @ A([t0, s1 * w, w * (1 if i % 2 else -1)]), m + F @ A([t1, s1 * w, w * (-1 if i % 2 else 1)]), .013, None, n, col=_mul(col, .7), metal=.5)); q.append(cap(m + F @ A([t0, w * (1 if i % 2 else -1), s1 * w]), m + F @ A([t1, w * (-1 if i % 2 else 1), s1 * w]), .013, None, n, col=_mul(col, .7), metal=.5))
        return q
    a = boom(FR['b1'], FR['b2'], 'b1', .085) + boom(FR['b2'], FR['b3'], 'b2', .070) + [rc(FR['b1'] - A([0, .15, 0]), FR['b1'] + A([0, .15, 0]), .10, 'b1', dk), rc(FR['b2'] - A([0, .13, 0]), FR['b2'] + A([0, .13, 0]), .10, 'b2', dk), rc(FR['b3'] - A([0, .11, 0]), FR['b3'] + A([0, .11, 0]), .08, 'b3', dk)]
    a += [cap(A([.02, -.28, 2.02]), A([.36, -.30, 2.42]), .036, None, 'b1', col=st, metal=.7, rough=.35), cap(A([.30, -.30, 2.36]), A([.50, -.30, 2.72]), .020, None, 'b1', col='#a5a298', metal=.9, rough=.25)]
    c3 = FR['b3']; a += [cap(c3, c3 - A([0, 0, .20]), .026, None, 'b3', col=st, metal=.8), rb(c3 - A([0, 0, .27]), (.085, .10, .075), 'b3', ye, .015, tag='haz', metal=.2)]
    for k in range(4): t = k * 1.571 + .785; o = A([math.cos(t), math.sin(t), 0]); a += [cap(c3 + o * .07 - A([0, 0, .33]), c3 + o * .20 - A([0, 0, .47]), .036, .028, 'b3', col=dk, metal=.7, rough=.4), cap(c3 + o * .20 - A([0, 0, .47]), c3 + o * .07 - A([0, 0, .68]), .030, .008, 'b3', col='#6d6a62', metal=.8, rough=.35)]
    g1, g2 = FR['g1'], FR['g2']; a += [rc(A([.18, .40, 1.35]), g1 + A([0, .08, 0]), .09, 'g1', dk), cap(g1, g2, .065, .055, 'g1', col=st, metal=.6, rough=.45), rb((g1 + g2) / 2 + A([0, 0, .06]), (.15, .06, .03), 'g1', ye, .01, R=frame(g2 - g1, (0, 0, 1.))), rc(g2 - A([0, .08, 0]), g2 + A([0, .08, 0]), .075, 'g2', dk), rb(g2 + A([.16, 0, 0]), (.12, .065, .065), 'g2', '#5b4f30', .015), rc(g2 + A([.26, 0, 0]), g2 + A([.42, 0, 0]), .036, 'g2', st), rc(g2 + A([.40, 0, 0]), g2 + A([.50, 0, 0]), .022, 'g2', '#8a5a30'), rc(g2 + A([.02, .07, .10]), g2 + A([.24, .07, .10]), .045, 'g2', rd)]
    ey = [ell((.688, .22, 1.596), (.035, .150, .150), 'eye', col='#3b2a14' if dead else '#ffb640', emi=0 if dead else 1.5, k=.001), ell((.712, .22, 1.592), (.02, .06, .06), 'eye', col='#2a1c10' if dead else '#fff0c0', emi=0 if dead else 3, k=.001), rc((-.10, .05, 1.57), (-.10, .05, 1.66), .05, 'cab', '#4a2a10' if dead else '#ff8a20', emi=0 if dead else 1.5)]
    kw = dict(dirt_z=.9)
    return [rg(b, .015, .45, 4, **kw), rg(c, .014, .42, 4, **kw), rg(e_, .012, .4, 4, **kw), rg(a, .0105, .42, 4, seed=6, **kw), group(ey, .010, wear=0, dirt=0)]
def fflash(): g2 = FR['g2']; return [group([cap(g2 + A([.50, 0, 0]), g2 + A([.86, 0, -.01]), .055, .006, 'g2', col='#ff9a30', emi=3, k=.02), cap(g2 + A([.50, 0, 0]), g2 + A([.70, 0, 0]), .036, .006, 'g2', col='#cfe6ff', emi=5, k=.02)] + [cap(g2 + A([.6, 0, 0]), g2 + A([.76, math.cos(a) * .13, math.sin(a) * .13]), .02, .003, 'g2', col='#ff7a20', emi=2.5, k=.02) for a in (.4, 1.7, 3, 4.2, 5.4)], .009, wear=0, dirt=0)]
spec('foreman', foreman, FR, fore_pose, size=352, anchor=(176, 262), variants=5, vmap=lambda f: 4 if f >= 23 else walkphase(f), glow=.12, flash=fflash)
