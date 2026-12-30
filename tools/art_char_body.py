"""Humanoid bodies, outfits, hair, weapons and mutation layers as SDF groups."""
from art_char_rig import *
from art_char_rig import _u

SKIN = {'fair': '#b98a6c', 'tan': '#a06f4e', 'dark': '#6b4631', 'pale': '#b7a596', 'old': '#ab8268'}
def both(f): return [q for n, s in (('L', 1), ('R', -1)) for q in _l(f(n, s))]
def _l(x): return x if isinstance(x, list) else [x]

# ---------------------------------------------------------------- body measures
def meas(sex, bulk=1.):
    if sex == 'm': m = dict(torso=[(0, .098, .150), (.12, .104, .158), (.30, .092, .142), (.42, .098, .148), (.66, .116, .172, .004), (.82, .110, .168), (.93, .080, .120, -.005), (1, .058, .066, -.008)],
                           ua=[(0, .050, .052), (.35, .053, .050), (.75, .042, .042), (1, .040, .040)], fa=[(0, .040, .041), (.25, .044, .042), (.8, .031, .030), (1, .028, .031)],
                           th=[(0, .086, .080), (.3, .084, .078), (.75, .061, .060), (1, .055, .054)], sh=[(0, .055, .052, .004), (.3, .058, .054, -.010), (.75, .040, .038, -.004), (1, .037, .036)], delt=.062, neck=.056)
    else: m = dict(torso=[(0, .100, .156), (.12, .103, .160), (.30, .076, .112), (.42, .076, .108), (.66, .094, .134, .004), (.82, .086, .126), (.93, .064, .092, -.005), (1, .048, .056, -.008)],
                   ua=[(0, .042, .043), (.35, .043, .041), (.75, .035, .035), (1, .034, .034)], fa=[(0, .034, .035), (.25, .036, .035), (.8, .026, .026), (1, .024, .026)],
                   th=[(0, .086, .080), (.3, .080, .074), (.75, .056, .055), (1, .050, .049)], sh=[(0, .050, .047, .004), (.3, .053, .049, -.010), (.75, .036, .034, -.004), (1, .033, .033)], delt=.051, neck=.046)
    if bulk != 1: m = {k: ([(s[0], s[1] * bulk, s[2] * bulk, *s[3:]) for s in v] if isinstance(v, list) else v * bulk) for k, v in m.items()}
    m['sex'] = sex; return m
TA, TB = (0, 0, .86), (0, 0, 1.475)
def torso_w(P):
    z = P[:, 2]; s = lambda a, b: np.clip((z - a) / (b - a), 0, 1); q = lambda t: t * t * (3 - 2 * t)
    a, b = q(s(.96, 1.08)), q(s(1.10, 1.24)); return {'pelvis': 1 - a, 'spine': a * (1 - b), 'chest': b}

def torso(M, inf=0, z0=.86, z1=1.475, secs=None, **kw):
    S = secs or M['torso']; L = TB[2] - TA[2]
    p = [loft((0, 0, TA[2]), TB, S, 'spine', inf=inf, wfn=torso_w, **kw)]
    if z0 > .86 or z1 < 1.475:
        q = p[0]; f = q.fn; q.fn = lambda P: np.maximum(f(P), np.maximum(z0 - P[:, 2], P[:, 2] - z1)); q.lo[2] = max(q.lo[2], z0); q.hi[2] = min(q.hi[2], z1)
    if M['sex'] == 'f' and z1 > 1.3: p += both(lambda n, s: ell((.072, s * .062, 1.285), (.052 + inf, .056 + inf, .055 + inf), 'chest', **{**kw, 'k': .05}))
    return p
def arms(M, inf=0, t0=0., t1=1., fa=(0, 1), **kw):
    r = []
    for n, s in (('L', 1), ('R', -1)):
        S, E_, W = J['sho' + n], J['elb' + n], J['wri' + n]
        r += [ell(S + A([0, -s * .010, -.016]), (M['delt'] + inf * .8, M['delt'] + inf * .5, M['delt'] + inf * .5), 'ua' + n, **{**kw, 'k': .06}), cap(A([-.018, s * .055, 1.448 + inf * .5]), S + A([-.005, -s * .02, .012]), .034 + inf * .6, .040 + inf * .6, 'chest', **{**kw, 'k': .06}), loft(S, E_ + (E_ - S) * .04, M['ua'], 'ua' + n, inf=inf, **{**kw, 'k': .03})]
        if fa: 
            F = M['fa']; a, b = fa
            r += [loft(E_ + (W - E_) * a, E_ + (W - E_) * b, _resec(F, a, b), 'fa' + n, inf=inf, **{**kw, 'k': .03})]
    return r
def _resec(S, a, b):
    T = [s[0] for s in S]; f = lambda t: [np.interp(t, T, [(list(s) + [0] * 5)[i] for s in S]) for i in range(1, 5)]
    return [(u, *f(a + (b - a) * u)) for u in (0, .33, .66, 1)]
def legs(M, inf=0, sh=(0, 1), hipk=.05, **kw):
    r = []
    for n, s in (('L', 1), ('R', -1)):
        H, K, An = J['hip' + n], J['kne' + n], J['ank' + n]
        r += [loft(H + A([0, 0, .05]), K + (K - H) * .03, M['th'], 'th' + n, inf=inf, **{**kw, 'k': hipk})]
        if sh: a, b = sh; r += [loft(K + (An - K) * a, K + (An - K) * b, _resec(M['sh'], a, b), 'sh' + n, inf=inf, **{**kw, 'k': .03})]
    return r
def hips(M, inf=0, **kw): return [loft((0, 0, .83), (0, 0, 1.03), [(0, .085, .14), (.35, .104, .158), (.7, .100, .152), (1, .092, .142)] if M['sex'] == 'm' else [(0, .085, .14), (.35, .104, .162), (.7, .094, .145), (1, .080, .122)], 'pelvis', inf=inf, **{**kw, 'k': .05})]
def hands(M, col, grip=True, inf=0, **kw):
    r = []; q = 1.0 if M['sex'] == 'm' else .88; q *= 1 + inf * 10
    for n, s in (('L', 1), ('R', -1)):
        W = J['wri' + n]; d = ARM_DIR(s); F = frame(d, (1, 0, 0)); B = 'hand' + n; pt = lambda u, v, w: W + F @ A([u, v * s, w])
        c = dict(col=col, k=.012, rough=.65, **kw)
        r += [cap(pt(-.02, 0, 0), pt(.03, 0, 0), .025 * q, .030 * q, B, **c), box(pt(.058, .0, .0), A([.036, .019, .036]) * q, .015, B, R=F, **c)]
        for i in range(4):   # curled fingers around the front
            w = (.030 - i * .020) * q
            r += [cap(pt(.088, -.002, w), pt(.104, -.022, w), .0115 * q, .011 * q, B, **c), cap(pt(.104, -.022, w), pt(.082, -.040, w), .011 * q, .010 * q, B, **c)]
        r += [cap(pt(.035, -.010, .032 * q), pt(.068, -.032, .040 * q), .013 * q, .011 * q, B, **c)]
    return r
def boots(M, col='#3a2b20', sole='#1c1814', h=.24, inf=0, **kw):
    r = []
    for n, s in (('L', 1), ('R', -1)):
        a = J['ank' + n]; y = a[1]; c = dict(col=col, rough=.6, **kw); u = 1 if M['sex'] == 'm' else .93
        r += [loft((a[0] - .004, y, .06), (a[0] + .004, y, h), [(0, .046 * u, .040 * u), (.4, .044 * u, .040 * u), (1, .053 * u, .048 * u, -.006)], 'sh' + n, inf=inf, k=.03, **c),
              loft((-.075, y, .042), (.10, y, .040), [(0, .036, .034), (.3, .052, .040, .010), (.7, .042, .044, .002), (1, .032, .046)], 'ft' + n, front=(0, 0, 1), k=.03, inf=inf, **c),
              ell((.112, y, .036), (.060, .047 * u, .034), 'toe' + n, k=.025, **c),
              box((-.028, y, .014), (.055, .040 * u, .014), .008, 'ft' + n, k=.004, col=sole, rough=.9), box((.088, y, .011), (.078, .047 * u, .011), .009, 'toe' + n, k=.004, col=sole, rough=.9)]
    return r

# ---------------------------------------------------------------- head
HC = A([0, 0, 1.645])
FACE = dict(w=1., jaw=1., chin=1., nose=1., nosew=1., brow=1., cheek=1., lip=1., eye=1., ear=1., age=0., lipcol=None, eyecol='#3a2c20', gaunt=0., browcol='#2a2018', open=1.)
def head_prims(sex='m', skin='#a87a5c', f=None):
    F = {**FACE, **(f or {})}; B = 'head'; c = dict(col=skin, rough=.55); w = F['w']; fem = sex == 'f'; j = F['jaw'] * (.86 if fem else 1)
    dk = '#%02x%02x%02x' % tuple(int(int(skin[i:i+2], 16) * .55) for i in (1, 3, 5))
    p = [ell((-.012, 0, 1.655), (.100, .078 * w, .090), B, k=.02, **c), ell((.030, 0, 1.625), (.066, .066 * w, .080), B, k=.03, **c),
         ell((.036, 0, 1.572), (.054, .052 * j, .048), B, k=.035, **c), cap((.070, -.014 * j, 1.538), (.070, .014 * j, 1.538), .021 * F['chin'], None, B, k=.025, **c)]
    p += [cap((-.012, 0, 1.43), (-.004, 0, 1.57), .056 if not fem else .046, .054 if not fem else .044, 'neck', k=.03, **c)]
    p += both(lambda n, s: [cap((.012, s * .056 * j, 1.578), (.052, s * .034 * j, 1.545), .017, .017, B, k=.03, **c),
        cap((.078, s * .012, 1.660), (.066, s * .046 * w, 1.660), .013 * F['brow'], .011 * F['brow'], B, k=.018, **c), ell((.060, s * .043 * w, 1.606), (.024, .020, .017 * F['cheek']), B, k=.025, **c),
        ell((-.006, s * .078 * w, 1.622), (.021, .009, .031 * F['ear']), B, k=.008, **c),
        ell((.092, s * .031 * w, 1.638), (.018, .018, .0115), B, sub=True, k=.014)])
    n = F['nose']
    p += [cap((.088, 0, 1.646), (.099 + .012 * n, 0, 1.612), .008, .0115 * F['nosew'], B, k=.012, **c), ell((.096, 0, 1.606), (.014, .017 * F['nosew'], .009), B, k=.008, **c)]
    lc = F['lipcol'] or ('#8a4a40' if fem else '#8a5a48')
    p += [ell((.084, 0, 1.578), (.0125, .023, .0055 * F['lip']), B, k=.006, col=lc, rough=.5), ell((.083, 0, 1.568), (.0125, .019, .0060 * F['lip']), B, k=.006, col=lc, rough=.5)]
    e = both(lambda n, s: [ell((.0735, s * .031 * w, 1.6385), .0118, B, k=.001, col='#b8ada0', rough=.2), ell((.0815, s * .0305 * w, 1.6385), .0048, B, k=.001, col=F['eyecol'], rough=.1)])
    br = both(lambda n, s: cap((.0905, s * .014, 1.660), (.076, s * .046 * w, 1.664), .0048, .0032, B, k=.004, col=F['browcol']))
    return p, e, br
def head(sex='m', skin='#a87a5c', f=None, vox=.0065, brows=True):
    p, e, br = head_prims(sex, skin, f)
    def paint(st):
        P, c = st['P'], st['col']; cheeks = np.exp(-(((P[:, 0] - .08) / .03) ** 2 + ((np.abs(P[:, 1]) - .035) / .02) ** 2 + ((P[:, 2] - 1.60) / .02) ** 2))
        c *= 1 + cheeks[:, None] * A([.25, -.05, -.05]); stub = np.clip((1.60 - P[:, 2]) / .03, 0, 1) * np.clip(P[:, 0] / .04, 0, 1) * (P[:, 2] > 1.52)
        if sex == 'm': c *= 1 - .28 * stub[:, None]
        sk = np.exp(-(((P[:, 0] - .08) / .03) ** 2 + ((np.abs(P[:, 1]) - .031) / .017) ** 2 + ((P[:, 2] - 1.638) / .012) ** 2)); c *= 1 - .35 * sk[:, None]
    return [group(p, vox, paint=paint, wear=.12, dirt=.18, tau=.02, cav=.8, seed=4), group(e + (br if brows else []), .003 if vox < .005 else .0045, wear=0, dirt=0)]

# ---------------------------------------------------------------- cloth
def folds(amp=.009, seed=0, f=16):
    """Cloth folds: warped ridges, stronger near elbows, knees and waist."""
    jo = [(J[k + n], .10) for k in ('elb', 'kne') for n in 'LR'] + [(A([0, 0, 1.03]), .16)] + [(J['sho' + n], .09) for n in 'LR'] + [(J['ank' + n] + A([0, 0, .1]), .10) for n in 'LR']
    def fn(P):
        w = .35 + sum(np.exp(-((P - c) ** 2).sum(1) / (r * r)) for c, r in jo) * .9
        q = P + .05 * np.stack([noise(P, 6, seed + 1), noise(P, 6, seed + 2), noise(P, 6, seed + 3)], 1)
        a = np.abs(noise(q, A([f * .8, f * .8, f * 1.7]), seed) - .5) * 2; b = noise(q, A([f * 1.6, f * 1.6, f * .7]), seed + 7) - .5
        return amp * np.clip(w, 0, 1.3) * (1.5 * a - .6 + .6 * b)
    return fn
def patches(items):
    """items: (center, radius, normal-ish axis size..., colour) -> square-ish cloth patches with stitched dark border"""
    def paint(st):
        P, c = st['P'], st['col']
        for ctr, (hx, hy, hz), col in items:
            q = np.abs(P - A(ctr)) / A([hx, hy, hz]); m = q.max(1)
            ins = m < 1; c[ins] = srgb(col); ed = (m > .86) & (m < 1.1); c[ed] *= .45
    return paint
def seam_x(st, w=.006, dark=.35, z=(.8, 1.5), front=True, tags=None):
    P = st['P']; m = (np.abs(P[:, 1]) < w) & (P[:, 2] > z[0]) & (P[:, 2] < z[1]) & (P[:, 0] > 0)
    if tags is not None: m &= np.isin(st['tags'], tags)
    st['col'][m] *= dark

def skirt_w(z0, zk=.50):
    def f(P):
        y = P[:, 1]; z = P[:, 2]; l = 1 / (1 + np.exp(-y / .035)); t = np.clip((z0 - z) / .22, 0, 1); t = t * t * (3 - 2 * t)
        s = np.clip((zk + .06 - z) / .22, 0, 1); s = .75 * s * s * (3 - 2 * s); bk = np.where(P[:, 0] < 0, .85, 1.)
        t = t * bk; r = {'pelvis': 1 - t}
        for n, w in (('L', l), ('R', 1 - l)): r['th' + n] = t * w * (1 - s); r['sh' + n] = t * w * s
        return r
    return f
def skirt(z0, z1, secs, split=0, back_split=0, **kw):
    L0 = z0 - z1; up = .06; o = [(0, secs[0][1] * .72, secs[0][2] * .72)] + [((s[0] * L0 + up) / (L0 + up), *s[1:]) for s in secs]   # tuck the top inside the waist
    o = [(1 - s[0], *s[1:]) for s in o][::-1]
    p = [loft((0, 0, z1), (0, 0, z0 + up), o, 'pelvis', wfn=skirt_w(z0 - .03), k=.055, **kw)]
    inner = loft((0, 0, z1 - .05), (0, 0, z0 - .14), [(1 - s[0], max(s[1] - .038, .02), max(s[2] - .038, .02), *s[3:]) for s in secs][::-1], 'pelvis', sub=True, k=.006); p.append(inner)  # secs run top (0) to hem (1)
    if split:
        def fn(P): 
            w = split * np.clip((z0 - .04 - P[:, 2]) / (z0 - z1), 0, 1); return np.where(P[:, 0] > 0, np.abs(P[:, 1]) - w, .2)
        p.append(Prim(fn, (0, -.2, z1 - .1), (.4, .2, z0), 'pelvis', sub=True, k=.01))
    return p
def pouch(c, h, bone, col='#54452f', yaw=0): 
    R = rot('z', yaw); c = A(c, float); h = A(h, float)
    return [box(c, h, .008, bone, R=R, col=col, k=.003), box(c + R @ A([.004, 0, h[2] * .55]), h * A([1.05, 1.06, .5]), .006, bone, R=R, col=_mul(col, .8), k=.002), box(c + R @ A([h[0] + .004, 0, h[2] * .1]), (.004, .008, .009), .003, bone, R=R, col='#8a7a55', metal=.7, rough=.4, k=.001)]
def _mul(h, f): 
    c = [int(h.lstrip('#')[i:i+2], 16) for i in (0, 2, 4)]; return '#%02x%02x%02x' % tuple(int(min(255, x * f)) for x in c)
def belt(M, inf=.012, z=1.0, col='#2e2118', w=.02, buckle='#8d7b4e'):
    t = torso(M)[0]; return [band(t, inf, (0, 0, 1), z, w, col=col, k=.003, rough=.5), box((.10 + inf + (.0 if M['sex'] == 'm' else -.012), 0, z), (.008, .022, .018), .005, 'pelvis', col=buckle, metal=.8, rough=.4, k=.001)]
def collar(M, h=.05, col='#444444', out=.018, open=True, z=1.445, bone='chest', **kw):
    r = M['neck'] + out; p = [loft((-.012, 0, z - .03), (-.020, 0, z + h), [(0, r + .018, r + .022), (.5, r + .006, r + .008), (1, r + .012, r + .010)], bone, col=col, k=.01, **kw), loft((-.012, 0, z - .0), (-.020, 0, z + h + .05), [(0, r - .012, r - .012), (1, r + .006, r + .004)], bone, sub=True, k=.006)]
    if open: p.append(Prim(lambda P: np.where(P[:, 0] > 0, np.abs(P[:, 1]) - .012 - .5 * np.clip(P[:, 2] - z, 0, 1), .2), (0, -.15, z - .04), (.2, .15, z + h + .06), bone, sub=True, k=.006))
    return p
