"""Amber CRT portraits: art_char_portraits.py <id> [...] | all"""
import sys, time
from art_char_outfits import *
from art_char_outfits import _u, _mul
import art_char_creatures as C
OUTP = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/assets/portraits'
PF = dict(sex='m', skin=.46, w=1., long=1., jaw=1., chin=1., nose=1., nosew=1., brow=1., cheek=1., lip=1., age=.2, gaunt=0., open=.62, gaze=(0, 0), ba=0., bz=0., mc=0., stub=0., scars=(), paint=None, eb=1., ebv=.10, bags=.3, lipv=.8)
EC = lambda s, w=1.: A([.0715, s * .0315 * w, 1.6385])
def grey(v): return '#%02x%02x%02x' % ((int(max(0, min(1, v)) * 255),) * 3)
def face(p):
    F = {**PF, **p}; B = 'head'; f = F['sex'] == 'f'; w, j = F['w'], F['jaw'] * (.84 if f else 1.); sk = grey(F['skin']); c = dict(col=sk, rough=.52); a = F['age']; br = F['brow'] * (.55 if f else 1.)
    P_ = [ell((-.014, 0, 1.658), (.100, .077 * w, .088), B, k=.02, **c), ell((.028, 0, 1.640), (.0665, .064 * w, .078), B, k=.03, **c), ell((.031, 0, 1.578), (.053, .0475 * j, .047), B, k=.03, **c),
          cap((.0705, -.011 * j, 1.534), (.0705, .011 * j, 1.534), .0175 * F['chin'], None, B, k=.022, **c), cap((-.016, 0, 1.42), (-.008, 0, 1.58), .045 if f else .056, .044 if f else .054, 'neck', k=.025, **c), cap((.0755, 0, 1.578), (.071, 0, 1.550), .021, .020, B, k=.02, **c)]
    n, nw = F['nose'] * 1.0 + .35, 1.12 * F['nosew'] * (.88 if f else 1.)
    P_ += [cap((.0835, 0, 1.654), (.0995 + .012 * n, 0, 1.6045), .0074 * nw, .0092 * nw, B, k=.012, **c), ell((.1015 + .012 * n, 0, 1.6000), (.0100, .0104 * nw, .0090), B, k=.007, **c)]
    P_ += both(lambda nn, s: [cap((-.002, s * .058 * j, 1.585), (.050, s * .031 * j, 1.543), .0155, .016, B, k=.028, **c), cap((.0815, s * .012, 1.6605 + F['bz'] - F['ba'] * .004), (.062, s * .048 * w, 1.664 + F['bz'] + F['ba'] * .003), .0115 * br + .002, .010 * br + .002, B, k=.016, **c),
        ell((.058, s * .046 * w, 1.609), (.022, .017, .0135 * F['cheek']), B, k=.022, **c), ell((.0935, s * .0132 * nw, 1.5965), (.0110, .0068, .0076), B, k=.005, **c),
        ell((-.008, s * .077 * w, 1.624), (.020, .0065, .032), B, R=euler(s * 22, 0, 0) @ rot('y', -12), k=.006, **c), torus((-.008, s * .082 * w, 1.628), .0155, .0035, (.25, s, 0), B, k=.003, **c), ell((.002, s * .077 * w, 1.602), (.007, .006, .009), B, k=.005, **c),
        cap((-.02, s * .050, 1.585), (.030, s * .012, 1.435), .013, .009, 'neck', k=.02, **c), ell((.0765, s * .031 * w, 1.6195), (.012, .014, .0055 + .003 * F['bags']), B, k=.010, **c),
        ell((.0935, s * .0325 * w, 1.6385), (.0185, .0190, .0112), B, sub=True, k=.013), ell((.113, s * .0068 * nw, 1.5895), (.0065, .0034, .0034), B, sub=True, k=.003), ell((-.005, s * .092 * w, 1.622), (.009, .010, .013), B, sub=True, k=.004),
        cap((.096, s * .0175 * nw, 1.599), (.0830, s * .0355, 1.566), .0030, .0025, B, sub=True, k=.004 + .010 * a), *([ell((.072, s * (.071 - .006 * F['gaunt']), 1.580), (.020, .016, .021), B, sub=True, k=.018)] if F['gaunt'] > .2 else [])])
    z0, mc, lp = 1.5660, F['mc'], F['lip'] * (1.12 if f else .9); lc = grey(F['skin'] * F['lipv'] * (.78 if f else .92)); mw = .0290 * (.94 if f else 1.04); lk = dict(col=sk, rough=.34)
    P_ += both(lambda nn, s: [cap((.0935, s * .004, z0 + .0050), (.0800, s * mw, z0 + mc * .006), .0050 * lp, .0018, B, k=.004, **lk), cap((.0925, 0, z0 - .0060), (.0805, s * mw * .9, z0 - .001 + mc * .006), .0064 * lp, .0020, B, k=.004, **lk), cap((.1010, 0, z0 - .0004), (.0850, s * (mw + .002), z0 + mc * .0065), .0022, .0016, B, sub=True, k=.0025)])
    P_ += [cap((.1025, 0, 1.586), (.0995, 0, 1.575), .0016, None, B, sub=True, k=.004)]
    def disp(P):
        x, y, z = P.T; fr = np.clip((x - .02) / .03, 0, 1); d = .0006 * (noise(P, 260, 3) - .5) + .0009 * (noise(P, 70, 5) - .5) * (.6 + 1.2 * a)
        d += a * .0022 * np.exp(-((z - 1.697) / .017) ** 2) * fr * np.maximum(0, np.sin((z + .004 * noise(P, 30, 2) - .06 * np.abs(y) ** 1.5) * 620)) ** 2 * (np.abs(y) < .05)
        cf = np.exp(-(((np.abs(y) - .056) / .010) ** 2 + ((z - 1.638) / .014) ** 2)) * fr; d += a * .0026 * cf * np.maximum(0, np.sin((z - 1.638) / np.maximum(np.abs(y) - .035, .008) * 14)) ** 2
        d += a * .0020 * np.exp(-((np.abs(y) - .0065 - .1 * np.abs(z - 1.662)) / .0022) ** 2 - ((z - 1.664) / .011) ** 2) * fr + max(0, F['ba'] * -1) * 0
        d += a * .0018 * np.exp(-((z - 1.500) / .03) ** 2) * np.maximum(0, np.sin(z * 380)) ** 3
        for (p0, p1, r, dp) in F['scars']:
            q0, q1 = A(p0), A(p1); t = np.clip((P[:, 1:] - q0) @ (q1 - q0) / ((q1 - q0) @ (q1 - q0)), 0, 1); e = np.linalg.norm(P[:, 1:] - q0 - t[:, None] * (q1 - q0) + .0015 * (noise(P, 150, 1) - .5)[:, None], axis=1); d += dp * np.exp(-(e / r) ** 2) * fr - .4 * dp * np.exp(-((e - 1.9 * r) / r) ** 2) * fr
        return d
    def paint(st):
        P, col = st['P'], st['col']; x, y, z = P.T; ay = np.abs(y); fr = np.clip((x - .03) / .02, 0, 1)
        so = np.exp(-(((ay - .031) / .020) ** 2 + ((z - 1.636) / .013) ** 2)) * fr; m = 1 - (.22 + .30 * F['bags'] * (1 if True else 0)) * so
        sb = np.clip((1.588 - z) / .012, 0, 1) * np.clip((x + .01) / .03, 0, 1) * np.clip((z - 1.515) / .02, 0, 1) * (st['tags'] == '') ; lipm = np.exp(-(((y) / .024) ** 4 + ((z - 1.566) / .009) ** 4)); m *= 1 - F['stub'] * sb * (1 - .8 * lipm) * (.45 + .5 * noise(P, 420, 6))
        ly = np.clip(1 - (ay / mw) ** 2, 0, 1); zl = z0 + mc * .0065 * (ay / mw) ** 2; dl = z - zl; lm = np.clip(np.minimum((.0066 * lp * ly ** .8 - dl) / .0012, (dl + .0095 * lp * ly) / .0016), 0, 1) * (ay < mw) * (x > .06); m *= 1 - (1 - F['lipv'] * (.72 if f else .88)) * lm
        m *= 1 - .25 * a * np.clip(fbm(P, 60, 12) * 4 - 2.4, 0, 1)
        for (p0, p1, r, dp) in F['scars']:
            q0, q1 = A(p0), A(p1); t = np.clip((P[:, 1:] - q0) @ (q1 - q0) / ((q1 - q0) @ (q1 - q0)), 0, 1); e = np.linalg.norm(P[:, 1:] - q0 - t[:, None] * (q1 - q0), axis=1); m *= 1 + .45 * np.exp(-(e / r / 1.5) ** 2) * fr
        col *= m[:, None]
        if F['paint']: F['paint'](P, col)
    G = [group(P_, .0032, disp=disp, paint=paint, wear=.10, dirt=0, tau=.02, cav=1.0, seed=4)]
    # lids
    lid = []; 
    for s in (1, -1):
        c0 = EC(s, w); o = F['open']; t_ = .10 * F['ba']
        def up(P, c0=c0, s=s): q = P - c0; r = np.linalg.norm(q, axis=1); return np.maximum(np.abs(r - .0134) - .0012, (.0100 * o - .0036) - q[:, 2] + 11 * (np.abs(q[:, 1]) ** 2.0) * -.35 * (1 if o > .3 else .3) + s * q[:, 1] * t_)
        def lo(P, c0=c0, s=s): q = P - c0; r = np.linalg.norm(q, axis=1); return np.maximum(np.abs(r - .0133) - .0011, q[:, 2] + .0050 * (.6 + .4 * o) - 3.2 * q[:, 1] ** 2 * 1.0)
        lid += [Prim(q, c0 - .016, c0 + .016, B, k=.001, col=grey(F['skin'] * .86), rough=.4) for q in (up, lo)]
    G += [group(lid, .0017, wear=.05, dirt=0)]
    def eye(st):
        P = st['P']; s = np.where(P[:, 1] > 0, 1, -1); c0 = np.stack([np.full(len(P), .0715), s * .0315 * w, np.full(len(P), 1.6385)], 1); q = (P - c0) / .0122; g = _u(A([1, F['gaze'][0], F['gaze'][1]])); d = q @ g; col = np.full(len(P), .62); col[d > .860] = .16 if F.get('iris') is None else F['iris']; col[(d > .84) & (d < .875)] = .05; col[d > .965] = .008; st['col'][:] = col[:, None]; hl = np.linalg.norm(q - _u(A([.88, .22, .34])), axis=1) < .16; st['col'][hl] = 1; st['mat'][hl, 2] = 1.5
    G += [group([ell(EC(s, w), .0122, B, k=.0005, rough=.12) for s in (1, -1)], .0012, paint=eye, wear=0, dirt=0)]
    return G, F

# ---------------------------------------------------------------- hair strands
class Hair:
    def __init__(s): s.C, s.R, s.V = [], [], []
    def add(s, pts, rad, val): s.C.append(pts.astype(np.float32)); s.R.append(rad.astype(np.float32)); s.V.append(np.broadcast_to(val, pts.shape[:2]).astype(np.float32))
SC, SR = A([-.014, 0, 1.658]), A([.100, .077, .088])
def grow(H, region, n, length, dirf, val=.1, r=.00042, steps=9, grav=0., curl=0., cs=60, inf=.0, seed=1, clump=.35, w=1., jitter=.25, taper=.3, vvar=.35):
    """strands on the scalp ellipsoid. region(P)->prob 0..1, dirf(P,N)->direction, length scalar or fn(P)"""
    rg = np.random.default_rng(seed); U = rg.normal(size=(n * 6, 3)); U /= np.linalg.norm(U, axis=1, keepdims=True); R_ = SR * A([1, w, 1]); P = SC + U * (R_ + inf); P = P[rg.random(len(P)) < region(P)][:n]; n = len(P)
    if n == 0: return
    N = (P - SC) / (R_ ** 2); N /= np.linalg.norm(N, axis=1, keepdims=True); L = (length(P) if callable(length) else np.full(n, length)) * rg.uniform(.75, 1.1, n); D = dirf(P, N) + jitter * rg.normal(size=(n, 3)) * .5; D /= np.linalg.norm(D, axis=1, keepdims=True)
    cl = np.stack([noise(P, 38, seed + i) - .5 for i in range(3)], 1) * 2; D = D + clump * cl; D /= np.linalg.norm(D, axis=1, keepdims=True)
    pts = [P]; p = P.copy(); d = D.copy(); st = (L / (steps - 1))[:, None]
    for i in range(steps - 1):
        d = d + A([0, 0, -grav]) * (st / .02) + (curl * 2 * np.stack([noise(p, cs, seed + 20 + j) - .5 for j in range(3)], 1) if curl else 0); d /= np.linalg.norm(d, axis=1, keepdims=True); p = p + d * st
        q = (p - SC) / (R_ + .004 + inf); k = np.linalg.norm(q, axis=1); m = (k < 1); p[m] = SC + (p[m] - SC) / k[m][:, None]
        # keep out of neck and shoulders
        nk = np.hypot(p[:, 0] + .012, p[:, 1]); m = (nk < .062) & (p[:, 2] < 1.57); f = (.062 / np.maximum(nk, 1e-4))[m]; p[m, 0] = (p[m, 0] + .012) * f - .012; p[m, 1] *= f
        zs = 1.475 - .34 * np.maximum(np.abs(p[:, 1]) - .05, 0) - 1.2 * np.maximum(np.abs(p[:, 0] + .01) - .07, 0); m = p[:, 2] < zs; o = np.hypot(p[m, 0], p[m, 1]); p[m, 2] = np.maximum(p[m, 2], zs[m] - .02); 
        pts.append(p.copy())
    pts = np.stack(pts, 1); t = np.linspace(0, 1, steps); H.add(pts, r * (1 - (1 - taper) * t)[None] * np.ones((n, 1)), (val * (1 + vvar * rg.normal(size=n)).clip(.4, 1.9) * (1 + .5 * cl[:, 0]))[:, None])
def reg(front=1.698, side=1.655, back=1.575, soft=.006, extra=None):
    def f(P):
        x = P[:, 0]; z = np.interp(x, [-.11, -.06, -.02, .02, .045, .07, .09], [back, back + .01, side - .03, side, front - .012, front, front + .004]) + .010 * (np.abs(P[:, 1]) - .02) * (P[:, 0] > .05); v = np.clip((P[:, 2] - z) / soft, 0, 1)
        return v * extra(P) if extra else v
    return f
def brows(H, F, r=.0005):
    rg = np.random.default_rng(2)
    for s in (1, -1):
        n = int(230 * F['eb']); t = rg.random(n); y = .010 + .037 * t; z = 1.6625 + F['bz'] + .0045 * np.sin(np.clip(t * 1.25, 0, 1) * math.pi * .8) + (t - .45) * .017 * (F['ba'] + .25) + rg.normal(0, .0017, n) * (1 - .55 * t) * F['eb']; x = .0955 - 7.0 * y ** 2 * 1.0 + .003 * (F['brow'] - 1) * 2
        P = np.stack([x, s * y * F['w'], z], 1); d = np.stack([np.full(n, .15), s * (.55 + .5 * t), .7 - 1.0 * t], 1); d /= np.linalg.norm(d, axis=1, keepdims=True); L = .0085; pts = np.stack([P + d * L * k + A([0, 0, -.0012]) * k * k for k in np.linspace(0, 1, 4)], 1); H.add(pts, np.full((n, 4), r * .95), F['ebv'])
def beardh(H, F, n=5000, L=.018, val=.1, must=True, seed=5, r=.0005, full=1.):
    """project random points on lower face using simple ellipsoid jaw model"""
    rg = np.random.default_rng(seed); th = rg.uniform(-1.75, 1.75, n); z = rg.uniform(1.522, 1.612, n); j = F['jaw']; up = np.interp(np.abs(th), [0, .30, .55, 1.0, 1.75], [1.557, 1.558, 1.567, 1.586, 1.625]); keep = z < up
    if must: 
        m = int(n * .16); th2 = rg.uniform(-.36, .36, m); z2 = rg.uniform(1.575, 1.584, m) - np.abs(th2) * .024
    t = np.clip((1.62 - z) / .1, 0, 1); rx = np.interp(z, [1.52, 1.54, 1.57, 1.60, 1.62], [.070, .088, .090, .088, .085]); ry = np.interp(z, [1.52, 1.545, 1.58, 1.62], [.035, .052, .063, .068]) * j
    P = np.stack([rx * np.cos(th) ** 1 * 1.0, ry * np.sin(th), z], 1)[keep]; N = np.stack([np.cos(th), np.sin(th), np.full(n, -.25)], 1)[keep]; Ls = np.full(len(P), L) * (.5 + .9 * np.exp(-(th[keep] / .6) ** 2)) * full
    if must: P2 = np.stack([.0965 - .30 * np.abs(th2) ** 2 * .10, .072 * np.sin(th2), z2], 1); N2 = np.stack([np.full(m, .45), np.sign(th2) * .6, np.full(m, -.6)], 1); P = np.concatenate([P, P2]); N = np.concatenate([N, N2]); Ls = np.concatenate([Ls, np.full(m, min(L, .014) * .8)])
    D = N * .6 + A([.1, 0, -.85]) + .22 * rg.normal(size=P.shape); D /= np.linalg.norm(D, axis=1, keepdims=True); k = np.linspace(0, 1, 5); pts = np.stack([P + D * (Ls * t)[:, None] + A([0, 0, -.25]) * (Ls * t * t)[:, None] for t in k], 1); H.add(pts, r * (1 - .6 * k)[None] * np.ones((len(P), 1)), (val * (1 + .4 * rg.normal(size=len(P))).clip(.4, 2))[:, None])
back = lambda P, N: np.stack([-np.ones(len(P)), np.zeros(len(P)), np.zeros(len(P))], 1) * .8 + N * .5
upf = lambda P, N: N * 1.0 + A([.15, .1, .25])
down_ = lambda P, N: np.stack([-.25 + 0 * P[:, 0], np.sign(P[:, 1]) * .6, -.4 + 0 * P[:, 0]], 1) + N * .35
def part(y0, k=.9): return lambda P, N: np.stack([-.22 - .25 * (P[:, 0] > .03), np.sign(P[:, 1] - y0) * k, -.25 + 0 * P[:, 0]], 1) + N * .45

def P_(id):
    H = Hair(); O = None; F = {}; pose = dict(yaw=24, hd=(-6, 2, 0)); g = lambda **k: grow(H, **k); G = []
    J_ = lambda f, *a, **k: f(*a, **k)[2:]     # outfit without the sprite head
    if id == 'player_m1':
        G, F = face(dict(age=.08, skin=.50, jaw=.98, open=.70, ba=-.1, mc=.15, stub=.10, brow=.9, bags=.15)); O = J_(jacket, 'm'); g(region=reg(), n=9000, length=lambda P: .030 + .030 * (P[:, 2] > 1.72), dirf=lambda P, N: N * .7 + A([.35, .55, .15]), val=.10, grav=.10, clump=.6)
    elif id == 'player_m2':
        G, F = face(dict(age=.75, skin=.44, jaw=1.12, w=1.05, chin=1.1, nose=1.2, nosew=1.2, open=.50, ba=.5, mc=-.25, bags=.8, brow=1.25, ebv=.12, eb=1.2, stub=.35)); O = J_(leather, 'm'); g(region=lambda P: reg(1.735, 1.668, 1.575)(P) * .55, n=5000, length=.006, dirf=upf, val=.16, r=.0005); beardh(H, F, 8000, .030, .17)
    elif id == 'player_m3':
        G, F = face(dict(age=.3, skin=.28, w=1.0, jaw=1.05, nose=1.0, nosew=1.35, lip=1.35, cheek=1.2, open=.60, ba=.25, mc=.05, ebv=.03, brow=1.1, scars=[((-.050, 1.612), (-.036, 1.582), .0012, .0012)])); O = J_(raider, 'm')
        dr = np.random.default_rng(3); g(region=reg(1.704, 1.655, 1.57), n=3500, length=.012, dirf=back, val=.03)
        for q in range(46):   # tied-back locks
            u = dr.normal(size=3); u[2] = abs(u[2]) + .15; u /= np.linalg.norm(u); p0 = SC + u * (SR + .004)
            if reg(1.704, 1.655, 1.60)(p0[None])[0] < .5: continue
            pts = [p0]; d = _u(A([-1, u[1] * .2, .25]) + u * .4)
            for i in range(13): d = _u(d + A([-.05, -np.sign(pts[-1][1]) * .05 * (i < 5), -.16]) + dr.normal(0, .05, 3)); p = pts[-1] + d * .017; e = (p - SC) / (SR + .010); k = np.linalg.norm(e); p = SC + (p - SC) / k if k < 1 else p; pts.append(p)
            H.add(A(pts)[None], np.linspace(.0062, .0038, 14)[None], A([.045 + .03 * dr.random()])[:, None])
    elif id == 'player_f1':
        G, F = face(dict(sex='f', age=.05, skin=.55, open=.74, ba=-.25, mc=.12, w=.97, lip=1.1, bags=.15, eb=.7, ebv=.12)); O = J_(jacket, 'f'); g(region=reg(1.700, 1.640, 1.56), n=12000, length=lambda P: .085 + .045 * (P[:, 2] > 1.69), dirf=part(.022), val=.17, grav=.34, clump=.45, r=.00045)
    elif id == 'player_f2':
        G, F = face(dict(sex='f', age=.85, skin=.47, open=.52, ba=.15, mc=-.12, gaunt=.7, cheek=1.35, bags=.7, eb=.7, ebv=.25, jaw=1.05, lip=.8)); O = J_(merchant, 'f'); g(region=reg(1.703, 1.645, 1.55), n=14000, length=.21, steps=15, dirf=lambda P, N: back(P, N) + A([0, 0, .1]) + np.stack([0 * P[:, 0], np.sign(P[:, 1]) * .35, 0 * P[:, 0]], 1), val=.42, grav=.55, clump=.35, curl=.10, r=.00045)
    elif id == 'player_f3':
        G, F = face(dict(sex='f', age=.2, skin=.29, open=.62, ba=.55, mc=-.05, w=.99, lip=1.45, nosew=1.25, cheek=1.35, jaw=1.08, eb=.8, ebv=.03, scars=[((.030, 1.690), (.040, 1.648), .0011, .0012), ((.043, 1.622), (.047, 1.600), .0011, .0012)])); O = J_(metal, 'f'); g(region=lambda P: reg(1.702)(P) * .7, n=6000, length=.0035, dirf=upf, val=.03); g(region=lambda P: reg(1.702)(P) * np.clip(1.4 - np.abs(P[:, 1]) / .018, 0, 1), n=5000, length=.050, dirf=lambda P, N: N + A([-.25, 0, .3]), val=.06, r=.0006, clump=.35, jitter=.3)
    elif id == 'mara_voss':
        G, F = face(dict(sex='f', age=.52, skin=.52, open=.50, ba=.50, mc=-.28, gaunt=.45, cheek=1.2, bags=.5, jaw=1.10, lip=1.0, lipv=.55, w=.97, long=1.03, eb=.8, ebv=.10, chin=1.05)); O = J_(scientist, 'f', glasses=False); g(region=reg(1.705, 1.640, 1.56), n=13000, length=.075, dirf=lambda P, N: A([-1, 0, .15]) + N * .12, val=.13, grav=.0, clump=.15, jitter=.08, r=.0004, vvar=.7)
        g(region=lambda P: reg(1.700, 1.66, 1.6)(P) * np.exp(-((P[:, 1] - .035) / .010) ** 2), n=1200, length=.085, dirf=lambda P, N: A([-1, 0, .15]) + N * .15, val=.62, clump=.1, jitter=.05); rg = np.random.default_rng(8); u = rg.normal(size=(2500, 3)); u /= np.linalg.norm(u, axis=1, keepdims=True); c = A([-.128, 0, 1.700]); t = np.cross(u, A([1, .2, .1])); k = np.linspace(-.6, .6, 7); q = np.stack([u * np.cos(x * 1.2) + t * np.sin(x * 1.2) for x in k], 1); H.add(c + q * .034, np.full(q.shape[:2], .0006), (.14 * (1 + .5 * rg.normal(size=2500)).clip(.4, 2))[:, None]); pose = dict(yaw=20, hd=(-4, 0, 0))
    elif id == 'elias_reed':
        G, F = face(dict(age=.35, skin=.42, open=.44, ba=.6, mc=-.15, gaunt=.8, cheek=1.2, stub=.65, jaw=1.02, nose=1.15, brow=1.2, bags=.6, gaze=(.18, 0), scars=[((-.040, 1.694), (-.030, 1.652), .0017, .0022), ((-.030, 1.624), (-.040, 1.572), .0018, .0024), ((-.040, 1.572), (-.034, 1.550), .0015, .0018)])); O = J_(old, 'm'); g(region=reg(1.704), n=10000, length=lambda P: .042 + .03 * noise(P, 25, 4), dirf=lambda P, N: N * .7 + A([.45, -.35, .1]), val=.07, grav=.20, clump=.95, curl=.12, jitter=.35); pose = dict(yaw=30, hd=(-10, 5, -3))
    elif id == 'ada_flint':
        G, F = face(dict(sex='f', age=.22, skin=.40, open=.56, ba=.65, mc=.38, cheek=1.35, jaw=1.12, lip=1.2, lipv=.55, eb=.85, ebv=.05, bags=.45, nosew=1.05, scars=[((-.006, 1.622), (.012, 1.614), .0012, .0016)], paint=lambda P, c: c.__imul__(np.where((np.abs(P[:, 2] - 1.606 - .0 * P[:, 1]) < .0025) & (P[:, 1] > .026) & (P[:, 1] < .056) & (P[:, 0] > .03) | (np.abs(P[:, 2] - 1.598) < .0022) & (P[:, 1] > .030) & (P[:, 1] < .054) & (P[:, 0] > .03), .18, 1.)[:, None]))); O = J_(raider, 'f')
        g(region=lambda P: reg(1.702)(P) * (P[:, 1] > .012), n=6500, length=.0035, dirf=upf, val=.07); g(region=lambda P: reg(1.702, 1.64, 1.56)(P) * (P[:, 1] <= .018), n=11000, length=lambda P: .13 + .05 * (P[:, 2] > 1.71), steps=12, dirf=lambda P, N: A([.15, -.9, .25]) + N * .6, val=.10, grav=.26, clump=.6, curl=.05); G += [group([torus((-.004, .083, 1.590 - .010 * i), .0055, .0012, (1, .2, 0), 'head', col='#d0d0d0', metal=.9, rough=.2, k=.0005) for i in range(2)] + [torus((.1085, .0125, 1.6055), .0042, .0009, (0, 1, .3), 'head', col='#d0d0d0', metal=.9, rough=.2, k=.0005)], .0012, wear=0, dirt=0)]; pose = dict(yaw=26, hd=(-14, -4, 5))
    elif id == 'm_villager':
        G, F = face(dict(age=.45, skin=.48, w=1.06, nose=1.25, nosew=1.35, jaw=1.0, open=.62, ba=-.35, mc=.1, bags=.5, stub=.35, ebv=.12, cheek=1.2)); O = J_(villager, 'm'); g(region=reg(1.708, 1.66), n=8000, length=.030, dirf=lambda P, N: A([.6, -.3, -.1]) + N * .5, val=.14, grav=.2, clump=.7); beardh(H, F, 0 + 900, .012, .12); G += [group([ell((-.022, 0, 1.722), (.108, .088, .052), 'head', col=grey(.36), k=.02), cap((.055, -.03, 1.712), (.055, .03, 1.712), .030, None, 'head', col=grey(.33), k=.02), ell((.092, 0, 1.706), (.052, .062, .008), 'head', col=grey(.30), k=.006)], .004, disp=folds(.006, 3, 24), wear=.5, dirt=0)]; pose = dict(yaw=22, hd=(-2, 3, 4))
    elif id == 'f_villager':
        G, F = face(dict(sex='f', age=.3, skin=.53, w=1.03, open=.68, ba=-.55, mc=-.05, bags=.4, eb=.75, ebv=.13, nose=1.05)); O = J_(villager, 'f'); g(region=lambda P: reg(1.700, 1.65)(P) * (P[:, 0] > .040), n=2500, length=.045, dirf=part(0), val=.14, grav=.2, clump=.3)
        q = ell((-.016, 0, 1.655), (.114, .092, .106), 'head', col=grey(.45), k=.02); cut = Prim(lambda P: np.maximum(-(P[:, 0] - .030 + .35 * (P[:, 2] - 1.70)), P[:, 2] - 1.712), (-.0, -.2, 1.4), (.2, .2, 1.75), 'head', sub=True, k=.006); G += [group([q, cap((-.03, 0, 1.60), (-.02, 0, 1.49), .078, .062, 'neck', col=grey(.45), k=.03), cap((.02, 0, 1.52), (.052, 0, 1.505), .040, .022, 'head', col=grey(.45), k=.02), cap((.06, .0, 1.51), (.075, .03, 1.44), .013, .016, 'chest', col=grey(.42), k=.01), cap((.06, .0, 1.51), (.075, -.02, 1.45), .012, .015, 'chest', col=grey(.42), k=.01), cut, ell((.02, 0, 1.63), (.068, .072, .09), 'head', sub=True, k=.004)], .004, disp=folds(.007, 9, 22), wear=.4, dirt=0, paint=lambda st: st['col'].__imul__(np.where((np.sin(st['P'][:, 1] * 260) * np.sin((st['P'][:, 0] + st['P'][:, 2]) * 260)) > .62, .45, 1.)[:, None]))]
    elif id == 'm_merchant':
        G, F = face(dict(age=.4, skin=.26, w=1.05, jaw=1.08, open=.55, ba=-.3, mc=.65, nosew=1.35, lip=1.2, cheek=1.35, ebv=.03, eb=1.2, bags=.4)); O = J_(merchant, 'm'); beardh(H, F, 7000, .016, .05, full=1.2); g(region=reg(1.700), n=4000, length=.006, dirf=upf, val=.03)
        G += [group([ell((-.012, 0, 1.728), (.100, .084, .075), 'head', col=grey(.30), k=.012), ell((-.010, 0, 1.712), (.175, .150, .010), 'head', col=grey(.27), k=.01), torus((-.012, 0, 1.722), .088, .007, (0, 0, 1), 'head', sx=1.15, col=grey(.10), k=.003)], .004, disp=lambda P: .010 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 2) * 0 + .003 * fbm(P, 30, 2), wear=.6, dirt=0)]; pose = dict(yaw=26, hd=(-8, -2, -6))
    elif id == 'f_merchant':
        G, F = face(dict(sex='f', age=.5, skin=.42, w=1.04, open=.48, ba=.1, mc=.5, cheek=1.4, jaw=1.12, chin=1.1, lip=1.05, lipv=.6, bags=.5, ebv=.06, nose=1.2)); O = J_(merchant, 'f'); g(region=reg(1.705, 1.64, 1.55), n=13000, length=lambda P: .075 + .03 * noise(P, 30, 7), steps=12, dirf=lambda P, N: N * .9 + A([-.2, 0, .2]), val=.09, grav=.10, curl=.75, cs=85, clump=.8, r=.00055)
        G += [group([torus((.050 - .010, s * .036, 1.728), .024, .006, (.75, s * .25, .62), 'head', col='#b0a080', metal=.8, rough=.3, k=.001) for s in (1, -1)] + [ell((.046, s * .036, 1.732), (.012, .022, .022), 'head', col=grey(.05), rough=.05, k=.001) for s in (1, -1)] + [torus((-.014, 0, 1.706), .086, .006, (.28, 0, 1), 'head', sx=1.18, col=grey(.08), k=.002)], .003, wear=.4, dirt=0)]; pose = dict(yaw=24, hd=(-8, 3, 5))
    elif id in ('m_soldier', 'f_soldier'):
        s = id[0]; G, F = face(dict(sex=s, age=.3 if s == 'm' else .12, skin=.48 if s == 'm' else .54, open=.48, ba=.55, mc=-.3, jaw=1.12, gaunt=.4, ebv=.08, bags=.5, stub=.2 if s == 'm' else 0, brow=1.2)); O = J_(soldier, s)
        if s == 'f': O[-2].col[:] *= 1  # mask stays on both; female trooper wears it lowered
        pose = dict(yaw=20 if s == 'm' else 30, hd=(-4, 3, 0))
        if s == 'f': g(region=reg(1.70, 1.63, 1.56), n=5000, length=.055, dirf=lambda P, N: A([-.5, 0, -.6]) + N * .1, val=.4, clump=.1, jitter=.1)
        O = [o for o in O]; m = O[-2]
        if s == 'm': pass
        else:   # drop the respirator so that the face is visible
            keep = ~((m.V[:, 2] < 1.625) & (m.V[:, 0] > .0)); q = keep[m.F].all(1); m.F = m.F[q]
    elif id == 'm_raider':
        def pt(P, c): m = (np.abs(P[:, 1] - .031) < .010 + .25 * np.abs(P[:, 2] - 1.64) * 0) & (P[:, 0] > .03) & (P[:, 2] > 1.585) & (P[:, 2] < 1.715); c[m] *= .16; m = (np.abs(P[:, 1] + .031) < .010) & (P[:, 0] > .03) & (P[:, 2] > 1.585) & (P[:, 2] < 1.715); c[m] *= .16
        G, F = face(dict(age=.4, skin=.48, w=1.08, jaw=1.22, chin=1.25, brow=1.5, nose=1.1, nosew=1.4, open=.58, ba=.95, mc=-.5, bags=.6, stub=.4, ebv=.08, eb=1.1, paint=pt, scars=[((-.02, 1.590), (-.03, 1.560), .0014, .002)])); O = J_(raider, 'm'); g(region=lambda P: reg(1.702)(P) * .5, n=3000, length=.003, dirf=upf, val=.09); g(region=lambda P: reg(1.702)(P) * np.clip(1.5 - np.abs(P[:, 1]) / .012, 0, 1), n=6000, length=.085, dirf=lambda P, N: N + A([-.1, 0, .2]), val=.16, r=.0007, clump=.30, jitter=.2); beardh(H, {**F}, 2500, .03, .1, must=False, full=1.); pose = dict(yaw=22, hd=(-8, 6, 0))
    elif id == 'f_raider':
        G, F = face(dict(sex='f', age=.12, skin=.50, open=.66, ba=.8, mc=.25, gaunt=.6, cheek=1.3, lipv=.35, eb=.6, ebv=.05, bags=.9, paint=lambda P, c: c.__imul__(np.where((np.abs(P[:, 2] - 1.6385) < .013 - .05 * np.abs(np.abs(P[:, 1]) - .031)) & (P[:, 0] > .028), .14, 1.)[:, None]))); O = J_(raider, 'f'); rg = np.random.default_rng(6); g(region=reg(1.700, 1.65), n=9000, length=lambda P: .05 + .05 * noise(P, 22, 9), dirf=lambda P, N: N * 1.1 + A([-.1, 0, .25]), val=.24, r=.0007, clump=1.1, jitter=.2, grav=.03); pose = dict(yaw=28, hd=(-16, 4, -8))
    elif id in ('m_cultist', 'f_cultist'):
        s = id[0]; pt = (lambda P, c: (c.__setitem__((np.abs(P[:, 1]) < .0085) & (P[:, 0] > .03), .035), c.__setitem__((np.abs(P[:, 2] - 1.6385) < .006) & (np.abs(P[:, 1]) > .024) & (P[:, 0] > .03), .035))) if s == 'm' else (lambda P, c: c.__setitem__((P[:, 0] > .02) & (np.abs(P[:, 1]) > .010) & (np.abs(np.abs(P[:, 1]) - .031) < .0035) & (P[:, 2] < 1.63) & (P[:, 2] > 1.545), .04))
        G, F = face(dict(sex=s, age=.6 if s == 'm' else .1, skin=.62, gaunt=1. if s == 'm' else .5, open=.42 if s == 'm' else .85, ba=.2 if s == 'm' else -.4, mc=-.1, cheek=1.3, bags=1., eb=.25, ebv=.3, lipv=.5, iris=.45, paint=pt, gaze=(0, 0) if s == 'm' else (0, .10))); O = J_(cultist, s); pose = dict(yaw=20 if s == 'm' else 26, hd=(-6, 9, 0) if s == 'm' else (-10, -4, 6))
    elif id == 'm_scientist':
        G, F = face(dict(age=.55, skin=.55, gaunt=.5, long=1., nose=1.3, jaw=.90, chin=.95, open=.62, ba=-.4, mc=-.05, bags=.6, ebv=.2, w=.96)); O = J_(scientist, 'm'); g(region=lambda P: reg(1.735, 1.655, 1.565)(P), n=6500, length=.045, dirf=lambda P, N: N * .8 + A([-.3, 0, 0]), val=.32, curl=.35, grav=.08, clump=.8); beardh(H, F, 2600, .020, .3, full=.9, must=True); pose = dict(yaw=24, hd=(-6, 5, -4))
    elif id == 'f_scientist':
        G, F = face(dict(sex='f', age=.18, skin=.24, w=1., lip=1.35, nosew=1.2, open=.70, ba=-.2, mc=.2, bags=.3, ebv=.03, eb=.8)); O = J_(scientist, 'f'); g(region=reg(1.703, 1.645, 1.56), n=16000, length=lambda P: .062, steps=11, dirf=lambda P, N: N * 1.2 + A([0, 0, .1]), val=.045, curl=1.1, cs=130, clump=.6, r=.0006); pose = dict(yaw=22, hd=(-8, 0, 4))
    elif id == 'm_old':
        G, F = face(dict(age=1.25, skin=.50, gaunt=1.1, nose=1.5, nosew=1.4, jaw=.92, open=.42, ba=-.6, mc=-.2, bags=1.2, ebv=.55, eb=1.4, cheek=1.3, lip=.6)); O = J_(old, 'm'); g(region=lambda P: reg(1.745, 1.655, 1.57)(P) * .8, n=4000, length=.05, dirf=lambda P, N: N * .7 + A([-.3, 0, -.2]), val=.6, grav=.1, curl=.2, clump=.7); beardh(H, F, 9000, .055, .58, full=1.1); pose = dict(yaw=24, hd=(-6, 7, 0))
    elif id == 'f_old':
        G, F = face(dict(sex='f', age=1.3, skin=.52, gaunt=.9, nose=1.35, nosew=1.2, open=.46, ba=-.5, mc=.45, bags=1.2, ebv=.5, eb=.6, cheek=1.6, lip=.6, chin=1.1)); O = J_(old, 'f'); g(region=reg(1.708, 1.645, 1.56), n=12000, length=.07, dirf=lambda P, N: A([-1, 0, .25]) + N * .3, val=.62, clump=.35, jitter=.2, r=.0005); rg = np.random.default_rng(8); u = rg.normal(size=(2500, 3)); u /= np.linalg.norm(u, axis=1, keepdims=True); c = A([-.100, 0, 1.738]); t = np.cross(u, A([.2, .2, 1])); q = np.stack([u * np.cos(x) + t * np.sin(x) for x in np.linspace(-.7, .7, 7)], 1); H.add(c + q * .034, np.full(q.shape[:2], .0006), (.6 * (1 + .4 * rg.normal(size=2500)).clip(.4, 1.6))[:, None]); pose = dict(yaw=26, hd=(-8, 8, 5))
    if F: brows(H, F)
    return G + (O or []), H, pose

BAY = A([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - .47
def crt(im, id, gain=1., gamma=.86, lo=.01):
    """amber monochrome CRT look"""
    a = np.asarray(im).astype(np.float32) / 255; L = (a[..., :3] @ A([.3, .55, .15])); al = a[..., 3]; h = L.shape[0] // 192; dn = lambda x: x.reshape(192, h, 192, h).mean((1, 3)); L, al = dn(L * al), dn(al)
    v = L[al > .5]; hi = np.percentile(L[40:135, 45:147][al[40:135, 45:147] > .5], 98.5) if id not in SPECIAL else np.percentile(v, 99.3); L = np.clip((L - lo) / (hi - lo) * gain, 0, 1.15) ** gamma; b = gaussian_filter(L, 1.0); L = L + .55 * (L - b)
    y, x = np.mgrid[:192, :192] / 191. - .5; rg = np.random.default_rng(seed_of(id)); bg = .07 + .11 * np.exp(-((x + .12) ** 2 + (y + .10) ** 2) / .08) + .015 * np.sin(y * 60) ; L = np.maximum(L * al, 0) + bg * (1 - al)
    L = np.clip(L, 0, 1); L = L + .22 * gaussian_filter(np.maximum(L - .55, 0), 3.5) + .05 * gaussian_filter(L, 8); L *= 1 - 1.0 * (x ** 2 + y ** 2) ** 1.2; L += .018 * rg.normal(size=L.shape)
    n = 12.; j, i = np.mgrid[:192, :192]; L = np.floor(np.clip(L, 0, 1) * n + .5 + BAY[j % 4, i % 4] * .85) / n
    L = L * np.where(j % 2 == 0, 1.03, .80) * np.where(j % 64 == 21, .93, 1.); L = np.clip(L, 0, 1)
    ks = A([0, .25, .5, .78, 1.]); cs = A([[0x12, 0x0a, 0x02], [0x4c, 0x27, 0x07], [0x98, 0x55, 0x12], [0xe0, 0x8c, 0x28], [0xff, 0xb6, 0x48]]); o = np.stack([np.interp(L, ks, cs[:, c]) for c in range(3)], 2); return Image.fromarray(o.astype(np.uint8), 'RGB')

def studio(S=576, samples=40, threads=1, look=(.0, 0, 1.600), dist=1.7, width=.405, elev=3, key=(-.72, .52, .52), rim=(.85, .35, -.5), fill=.05, ke=4.2, re=3.6):
    st = Stage(size=S, anchor=(S // 2, S // 2), ss=1, samples=samples, threads=threads, ground=False, cam=1); bpy = st.bpy; from mathutils import Vector
    cd = st.cam.data; cd.type = 'PERSP'; cd.sensor_fit = 'HORIZONTAL'; cd.angle = 2 * math.atan(width / 2 / dist); e = math.radians(elev); d = A([math.cos(e), 0, math.sin(e)]); st.cam.location = A(look) + d * dist; q = Vector(d).to_track_quat('Z', 'Y'); st.cam.rotation_mode = 'QUATERNION'; st.cam.rotation_quaternion = q; M = A(q.to_matrix())
    st.sun(_u(M @ A(key)), ke, (1, 1, 1), 9); st.sun(_u(M @ A(rim)), re, (1, 1, 1), 14); w = bpy.data.worlds.new('w'); st.sc.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (1, 1, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = fill
    st.pm = st._material(.18, 130); return st
def add_hair(st, H, xf):
    if not H.C: return
    bpy = st.bpy; hc = bpy.data.hair_curves.new('h'); ns = [c.shape[1] for c in H.C for _ in range(c.shape[0])]; hc.add_curves(ns); P = np.concatenate([xf(c.reshape(-1, 3)) for c in H.C]).astype(np.float32); hc.attributes['position'].data.foreach_set('vector', P.ravel())
    r = hc.attributes.get('radius') or hc.attributes.new('radius', 'FLOAT', 'POINT'); r.data.foreach_set('value', np.concatenate([x.ravel() for x in H.R])); v = hc.attributes.new('val', 'FLOAT', 'POINT'); v.data.foreach_set('value', np.concatenate([x.ravel() for x in H.V]))
    m = bpy.data.materials.new('hair'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; at = t.nodes.new('ShaderNodeAttribute'); at.attribute_name = 'val'; t.links.new(at.outputs['Fac'], b.inputs['Base Color']); b.inputs['Roughness'].default_value = .42; b.inputs['Specular IOR Level'].default_value = .4; hc.materials.append(m)
    o = bpy.data.objects.new('h', hc); st.sc.collection.objects.link(o)
def headxf(O): 
    R, T = O['head']; Rc, Tc = O['chest']; r0, c0 = A(REST['head']), A(REST['chest'])
    def f(P): a = (P - r0) @ R.T + T; b = (P - c0) @ Rc.T + Tc; w = np.clip((1.53 - P[:, 2]) / .12, 0, 1)[:, None]; return a * (1 - w) + b * w
    return f
def human_portrait(id):
    VK[0] = .62; G, H, ps = P_(id); f = id[0] == 'f' or id in ('player_f1', 'player_f2', 'player_f3', 'mara_voss', 'ada_flint'); O = solve(dict(hip=(ps['yaw'], 0, 0), hd=ps['hd'], sp=(0, 2, 0), hr=(.05, -.25, .87), hl=(.05, .25, .87), sw=.032 if f else .006)); O['prop'] = (I3, (0, 0, 0)); st = studio(); sm = st._material(.05, 300)
    for nm, gs, mt in (('face', G[:3], sm), ('rest', G[3:], st.pm)): g = merge(gs, BONES); st.add(nm, Geo(skin(g, REST, O), g.F, g.col, g.mat, 0, 0), mat=mt, rest=g.V)
    add_hair(st, H, headxf(O)); return st.render(raw=True)
I3 = np.eye(3)
def body_portrait(geo, rest, O, st, mat=None, H=None, xf=None):
    g = merge(geo, list(rest)); st.add('b', Geo(skin(g, rest, O), g.F, g.col, g.mat, 0, 0), mat=mat or st.pm, rest=g.V)
    if H: add_hair(st, H, xf)
    return st.render(raw=True)
def turn(O, yaw, c=(0, 0, 0)): R = rot('z', yaw); return {k: (R @ v[0], R @ A(v[1])) for k, v in O.items() if k[0] != '_'}
def fur_curves(g, bones_rest, n=26000, L=.013, seed=1):
    rg = np.random.default_rng(seed); a = g.V[g.F]; ar = np.linalg.norm(np.cross(a[:, 2] - a[:, 0], a[:, 3] - a[:, 1]), axis=1); f = rg.choice(len(ar), n, p=ar / ar.sum()); u, v = rg.random((2, n, 1)); P = (a[f, 0] * (1 - u) + a[f, 1] * u) * (1 - v) + (a[f, 3] * (1 - u) + a[f, 2] * u) * v; N = mesh_normals(g.V, g.F)[g.F[f, 0]]; return P, N, g.col[g.F[f, 0]] @ A([.3, .55, .15])
def special(id):
    VK[0] = .55
    if id == 'oren':
        O = solve(dict(hip=(24, 0, 0), sp=(0, 6, 0), hd=(-8, 2, 4), hr=(.05, -.34, .9), hl=(.05, .34, .9))); O['prop'] = (I3, (0, 0, 0)); return body_portrait(mutant(), REST, O, studio(look=(.02, 0, 1.585), width=.48, ke=2.8, key=(-.8, .45, .35)))
    if id == 'hollow':
        O = solve(dict(hip=(22, 0, 0), sp=(0, 16, 0), hd=(-8, -10, 9), hr=(.22, -.20, 1.30), hl=(.18, .30, 1.0))); O['prop'] = (I3, (0, 0, 0)); return body_portrait(hollow(), REST, O, studio(look=(.05, .02, 1.545), width=.50, key=(-.75, .55, .35)))
    if id == 'brass':
        VK[0] = .42; O = C.quad_rig(C.DQ)[1](2); O = turn(O, 24); G = C.dog(teeth=False); g = merge(G[:2], list(C.DQ and C.SPECS['dog']['rest'])); P, N, c = fur_curves(g, None, 60000); D = N * .45 + A([-.8, 0, -.25]); D /= np.linalg.norm(D, axis=1, keepdims=True); rg = np.random.default_rng(1); D += .18 * rg.normal(size=D.shape)
        w = g.W; R = np.stack([O[b][0] for b in g.bones]); T = np.stack([O[b][1] - O[b][0] @ C.SPECS['dog']['rest'][b] for b in g.bones]); from scipy.spatial import cKDTree; ix = cKDTree(g.V).query(P)[1]; hd = C.SPECS['dog']['rest']['head']; muz = np.clip(((P - hd)[:, 0] - .05) / .06, 0, 1) * (P[:, 2] > .55); ey = np.minimum(*[np.linalg.norm(P - hd - A([.109, y * .047, .036]), axis=1) for y in (1, -1)]); L = .017 * (1 - .75 * muz) * np.clip((ey - .013) / .035, .02, 1); H = Hair(); bi = w[0][ix, 0]
        def xp(Q): return np.einsum('nij,nj->ni', R[bi], Q) + T[bi]
        H.add(np.stack([xp(P + D * (L * t)[:, None] + A([0, 0, -.006]) * t * t) for t in (0, .35, .7, 1)], 1), np.tile([.0007, .0006, .0004, .0002], (len(P), 1)), (c * 1.35 * (1 + .35 * rg.normal(size=len(P))).clip(.4, 2))[:, None]); h = O['head'][1]
        st = studio(look=(h[0] + .02, h[1] + .015, h[2] - .015), width=.42, elev=6, key=(-.5, .6, .7), ke=5); return body_portrait(G, C.SPECS['dog']['rest'], O, st, None, H, lambda P: P)
    if id == 'pip':
        O = turn(C.pip_pose(2), 14); st = studio(look=(0, 0, .56), width=.50, elev=5, dist=2.2); return body_portrait(C.pip(), C.PR, O, st)
    if id == 'foreman':
        O = turn(C.fore_pose(0), 24); st = studio(look=(.3, .12, 1.62), width=1.75, elev=4, dist=6, key=(-.6, .6, .5)); return body_portrait(C.foreman(), C.FR, O, st)
    from PIL import ImageDraw, ImageFont
    F_ = os.path.dirname(OUTP) + '/fonts/VT323-Regular.ttf'; rest = {'a': A([0, 0, 0.])}; O = {'a': (rot('z', 20), A([0, 0, 0.]))}; VK[0] = .5; bx, cy_ = C.rb, C.rc
    if id == 'computer':
        im = Image.new('L', (520, 400), 0); d = ImageDraw.Draw(im); f = ImageFont.truetype(F_, 50); [d.text((26, 18 + 46 * i), t, fill=255, font=f) for i, t in enumerate(('ARCHIVE NODE 07', '---------------', 'MEMORY  61% OK', 'UPLINK  LOST', '', '> QUERY READY', '> _'))]; T = np.asarray(gaussian_filter(np.asarray(im).astype(float), .8)) / 255
        def scr(st):
            P = st['P']; u = np.clip(((P[:, 1] + .150) / .300 * 520).astype(int), 0, 519); v = np.clip(((.115 - P[:, 2]) / .230 * 400).astype(int), 0, 399); k = T[v, u]; st['col'][:] = (.05 + .95 * k)[:, None]; st['mat'][:, 2] = .35 + 1.5 * k; st['mat'][:, 0] = .2
        g = [group([bx((-.10, 0, 0), (.16, .205, .165), 'a', '#77746a', .035, metal=.1), bx((-.24, 0, 0), (.14, .15, .12), 'a', '#66635a', .03, metal=.1), bx((.062, 0, .005), (.03, .172, .135), 'a', '#0', .02, sub=True) if 0 else box((.075, 0, .005), (.045, .168, .130), .03, 'a', sub=True, k=.006), *[bx((-.12, 0, .168), (.10, .01, .003), 'a', '#2b2a28', .002)], bx((.055, -.13, -.148), (.012, .03, .006), 'a', '#3a3834', .003), cy_((.058, .15, -.148), (.072, .15, -.148), .009, 'a', '#2b2a28')], .005, wear=.6, dirt=.4, dirt_z=.1), group([ell((-.035, 0, .005), (.095, .30, .26), 'a', col='#101010', rough=.15)] , .004, paint=scr, wear=0, dirt=0), group([ell((.066, -.165, -.148), .006, 'a', col='#ffffff', emi=2)], .002, wear=0, dirt=0)]
        # clip the screen dome to the opening
        s = g[1]; k = (np.abs(s.V[:, 1]) < .172) & (np.abs(s.V[:, 2] - .005) < .134) & (s.V[:, 0] > -.03); s.F = s.F[k[s.F].all(1)]
        kb = [bx((.24, 0, -.205), (.10, .20, .016), 'a', '#6a675e', .01, metal=.1)] + [bx((.175 + .034 * r, -.165 + .030 * c + .007 * r, -.185), (.013, .0125, .010), 'a', '#8c887c' if (r * 7 + c) % 9 else '#4a4842', .004, metal=0) for r in range(5) for c in range(12)]
        g += [group(kb, .005, wear=.5, dirt=.5, dirt_z=.1), group([bx((0, 0, -.25), (.5, .7, .025), 'a', '#4a4640', .01)], .012, wear=.7, dirt=.4, dirt_z=9)]; return body_portrait(g, rest, O, studio(look=(0, 0, -.03), width=.60, elev=12, dist=2.2, ke=2.6, re=2.5))
    if id == 'radio':
        im = Image.new('L', (520, 200), 0); d = ImageDraw.Draw(im); f = ImageFont.truetype(F_, 48); [d.line([(20 + i * 24, 90), (20 + i * 24, 90 + (40 if i % 5 == 0 else 22))], fill=255, width=5) for i in range(21)]; [d.text((10 + i * 118, 28), t, fill=255, font=f) for i, t in enumerate(('60', '75', '90', '105', '12'))]; d.line([(318, 10), (318, 190)], fill=255, width=9); T = np.asarray(im).astype(float) / 255
        def dial(st): P = st['P']; u = np.clip(((P[:, 1] + .010) / .16 * 520).astype(int), 0, 519); v = np.clip(((.085 - P[:, 2]) / .060 * 200).astype(int), 0, 199); k = T[v, u]; st['col'][:] = (.16 + .84 * k)[:, None]; st['mat'][:, 2] = .5 + 1.4 * k
        g = [group([bx((0, 0, 0), (.075, .190, .130), 'a', '#6b6a58', .025, metal=.3), bx((.076, .070, .055), (.008, .092, .040), 'a', '#3a3932', .006), *[bx((.078, .070, -.018 - .015 * i), (.006, .085, .0045), 'a', '#24231f', .002) for i in range(6)], *[cy_((.07, y, z), (.105, y, z), r, 'a', '#2b2a26', .005) for y, z, r in ((-.095, .055, .034), (-.060, -.040, .020), (-.120, -.040, .020))], *[bx((.106, y, z + r * .55), (.003, .003, r * .4), 'a', '#d8d0b8', .001, metal=0) for y, z, r in ((-.095, .055, .034), (-.060, -.040, .020), (-.120, -.040, .020))], *[bx((.03 * a, .19 * b, .128 * c), (.025, .012, .018), 'a', '#8a8878', .006) for a in (1, -1) for b in (1, -1) for c in (1, -1)],
              cap((0, .15, .13), (0, .15, .20), .008, None, 'a', col='#2b2a26'), cap((0, -.15, .13), (0, -.15, .20), .008, None, 'a', col='#2b2a26'), cap((0, .15, .20), (0, -.15, .20), .011, None, 'a', col='#3a2f24'), cap((-.03, -.165, .12), (-.03, -.215, .42), .0045, .0028, 'a', col='#a8a698', metal=.8, rough=.3), *[cy_((.076, y, -.095), (.086, y, -.095), .008, 'a', '#8a8878', .002) for y in (-.05, -.08, -.11, -.14)]], .004, wear=.7, dirt=.35, dirt_z=.1, paint=rust_paint(.35, 4)), group([bx((.083, .070, .055), (.003, .082, .031), 'a', '#808080', .002)], .0022, paint=dial, wear=0, dirt=0)]
        g += [group([bx((0, 0, -.155), (.5, .7, .025), 'a', '#4a4640', .01)], .012, wear=.7, dirt=.4, dirt_z=9)]; return body_portrait(g, rest, O, studio(look=(0, 0, .055), width=.56, elev=10, dist=2.2, ke=3.2, re=2.5))
IDS = ['player_m1', 'player_m2', 'player_m3', 'player_f1', 'player_f2', 'player_f3', 'mara_voss', 'elias_reed', 'pip', 'oren', 'brass', 'ada_flint', 'm_villager', 'f_villager', 'm_merchant', 'f_merchant', 'm_soldier', 'f_soldier', 'm_raider', 'f_raider', 'm_cultist', 'f_cultist', 'm_scientist', 'f_scientist', 'm_old', 'f_old', 'hollow', 'foreman', 'computer', 'radio']
SPECIAL = ('pip', 'oren', 'brass', 'hollow', 'foreman', 'computer', 'radio')
if __name__ == '__main__':
    ids = IDS if 'all' in sys.argv else [a for a in sys.argv[1:] if a in IDS]
    for i in ids:
        t = time.time(); im = special(i) if i in ('pip', 'oren', 'brass', 'hollow', 'foreman', 'computer', 'radio') else human_portrait(i); (im.save(os.environ['AOT_RAW'] + '/raw_%s.png' % i) if 'AOT_RAW' in os.environ else None); crt(im, i, *((.82, 1.05) if i == 'oren' else ())).save(OUTP + '/%s.png' % i); print('PORTRAIT', i, round(time.time() - t), flush=True)
