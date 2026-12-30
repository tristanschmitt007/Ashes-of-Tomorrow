"""All humanoid outfits, hair, weapon and mutation layers. OUT[id]() -> list of Geo."""
from art_char_body import *
from art_char_body import _mul, _u, _l, _resec
OUT = {}; SPEC = {}
UP = (0, 0, 1)
def base_low(M, trouser, boot='#33261d', bh=.27, baggy=.010, seed=3, paint=None, amp=.009, shin=(0, .86), **bk):
    return [group(hips(M, baggy, col=trouser) + legs(M, baggy, sh=shin, col=trouser), .010, disp=folds(amp, seed), paint=paint, seed=seed, dirt=.55, dirt_z=.6, wear=.45), group(boots(M, boot, h=bh, **bk), .008, seed=seed + 1, dirt=.5, dirt_z=.25, wear=.45)]
JS = {'m': [(0, .120, .174), (.10, .118, .174), (.28, .106, .158), (.42, .106, .160), (.66, .120, .178, .004), (.82, .112, .168), (.93, .084, .118, -.005), (1, .064, .070, -.008)],
      'f': [(0, .118, .176), (.10, .114, .172), (.28, .086, .124), (.42, .086, .121), (.66, .102, .140, .004), (.82, .092, .128), (.93, .070, .092, -.005), (1, .056, .062, -.008)]}
def cuffs(M, col, inf=.015, a=.84, b=.95, **kw):
    r = .032 if M['sex'] == 'm' else .027
    return both(lambda n, s: cap(J['elb' + n] + (J['wri' + n] - J['elb' + n]) * a, J['elb' + n] + (J['wri' + n] - J['elb' + n]) * b, r + inf, None, 'fa' + n, col=col, k=.004, **kw))
def top(M, col, inf=.012, sl=.014, sleeve=(0, .93), secs=None, paint=None, extra=(), amp=.009, seed=11, z0=.86, wear=.45, upper_only=False, acol=None, **kw):
    t = torso(M, inf, secs=secs, z0=z0, col=col, **kw)
    a = arms(M, sl, fa=None if upper_only else sleeve, col=acol or col, **kw) if sleeve is not None else []
    return group(t + a + list(extra), .0095, disp=folds(amp, seed) if amp else None, paint=paint, seed=seed, wear=wear, tau=.016)
def skin_arms(M, col): return group(arms(M, 0, col=col, rough=.55), .009, wear=.15, dirt=.35, dirt_z=.1, tau=.016)
def hand(M, col, inf=0, **kw): return group(hands(M, col, inf=inf), .006, wear=.15, dirt=.3, dirt_z=.1, **kw)
def limb(j, n, t): 
    a, b = {'ua': ('sho', 'elb'), 'fa': ('elb', 'wri'), 'th': ('hip', 'kne'), 'sh': ('kne', 'ank')}[j]; return J[a + n] + (J[b + n] - J[a + n]) * t
def limb_band(M, j, n, t, inf, w, col, **kw):
    a = limb(j, n, 0); d = _u(limb(j, n, 1) - a); L = np.linalg.norm(limb(j, n, 1) - a)
    pr = loft(a, a + d * L, M[j], j + n, inf=0); return band(pr, inf, d, d @ (a + d * L * t), w, col=col, bone=j + n, k=.002, **kw)
def plate(M, j, n, t0, t1, inf, col, side=None, metal=.75, rough=.45, wrap=.6, th=.008, **kw):
    """curved limb plate covering the given side"""
    a, b = limb(j, n, 0), limb(j, n, 1); d = _u(b - a); s = 1 if n == 'L' else -1; side = A(side if side is not None else (.5, s, 0), float); side = _u(side - d * (side @ d))
    L = np.linalg.norm(b - a); o = loft(a, b, M[j], j + n, inf=inf)
    def fn(P):
        q = P - a; t = q @ d; r = q - t[:, None] * d; ca = (r @ side) / (np.linalg.norm(r, axis=1) + 1e-6)
        return np.maximum.reduce([o.fn(P), -(o.fn(P) + th), np.abs(t - L * (t0 + t1) / 2) - L * (t1 - t0) / 2, (math.cos(math.pi * wrap) - ca) * .05])
    return Prim(fn, o.lo - .02, o.hi + .02, j + n, col=col, metal=metal, rough=rough, k=.002, **kw)
def pauldron(M, n, col, r=.095, layers=1, metal=.75, rough=.45, drop=.055, trim=None):
    s = 1 if n == 'L' else -1; out = []; S = J['sho' + n] + A([0, s * .004, -.012]); ax = _u(A([0, s * .8, .75]))
    for i in range(layers):
        c = S + ARM_DIR(s) * drop * i; rr = r * (1 - .07 * i)
        def fn(P, c=c, rr=rr):
            q = (P - c) / A([1.08, 1, 1]); d = np.linalg.norm(q, axis=1); return np.maximum.reduce([d - rr, rr - .012 - d, .018 * 1 - (P - c) @ ax + .0])
        out.append(Prim(fn, c - rr * 1.1, c + rr * 1.1, 'ua' + n, col=col if i % 2 == 0 else _mul(col, .8), metal=metal, rough=rough, k=.002))
        if trim: out.append(Prim(lambda P, c=c, rr=rr: np.maximum(np.abs(np.linalg.norm((P - c) / A([1.08, 1, 1]), axis=1) - rr + .003) - .008, np.abs((P - c) @ ax - .022) - .006), c - rr * 1.1, c + rr * 1.1, 'ua' + n, col=trim, metal=metal, rough=.4, k=.001))
    return out
def sash(M, t, c, col='#2c2018', w=.017, side=1, secs=None, off=.014, base=.012):
    return band(torso(M, base, secs=secs), off, _u(A([0, .62 * side, .78])), .78 * c, w, col=col, k=.003, rough=.5)
def rust_paint(amount=.5, seed=0):
    def f(st):
        P = st['P']; m = st['mat'][:, 1] > .2; r = np.clip((fbm(P, 16, seed) - .5 + (amount - .5)) * 5, 0, 1) * m
        st['col'][:] = st['col'] * (1 - r[:, None]) + srgb('#6e3b1e') * r[:, None] * (0.7 + .6 * noise(P, 60, 3)[:, None]); st['mat'][:, 1] *= 1 - .8 * r; st['mat'][:, 0] += .35 * r
    return f
def chain(*fs):
    def f(st):
        for g in fs: g(st)
    return f

# ---------------------------------------------------------------- outfits
def jacket(sex, face=None):
    M = meas(sex); sk = SKIN['tan' if sex == 'm' else 'fair']; c1 = '#6c5333' if sex == 'm' else '#565540'; c2 = _mul(c1, .62)
    G = head(sex, sk, face) + [hand(M, sk)]
    G += base_low(M, '#474c50', paint=patches([((.07, .1, .50), (.07, .045, .06), '#7a664a'), ((-.05, -.1, .72), (.09, .04, .045), '#5a3f30')]))
    S = JS[sex]; t = torso(M, .012, secs=S)
    ex = cuffs(M, c2) + collar(M, .055, c2, .022) + [band(t[0], .008, UP, .885, .018, col=c2, k=.004)]
    ex += both(lambda n, s: shell(t[0], .009, box((.12, s * .078, 1.265), (.06, .037, .040), .004), bone='chest', col=_mul(c1, .85), k=.002))
    ex += both(lambda n, s: shell(t[0], .009, box((.12, s * .090, .955), (.06, .042, .042), .004), bone='pelvis', col=_mul(c1, .85), k=.002))
    pt = patches([((.0, SHO + .055, 1.32), (.08, .075, .042), '#7c3b27'), ((-.12, -.05, 1.20), (.05, .06, .065), '#4d5140'), (J['elbR'], (.06, .045, .055), '#3d3a34'), ((-.12, .06, 1.06), (.05, .045, .05), '#6b4a34')])
    G += [top(M, c1, secs=S, extra=ex, paint=chain(pt, lambda st: seam_x(st, .008, .35, (.86, 1.44))))]
    e = [sash(M, t, 1.20, secs=S)] + belt(M, .034, .985) + pouch((.02, -.185, .955), (.045, .022, .05), 'pelvis', '#5a4a33') + pouch((-.09, .165, .95), (.04, .025, .045), 'pelvis', '#4a4334', 30)
    e += pouch((-.145, -.02, 1.02), (.03, .06, .04), 'pelvis', '#4d4632')
    e += both(lambda n, s: plate(M, 'sh', n, -.08, .14, .026, '#4b3a28', (1, 0, 0), metal=0, rough=.6, wrap=.45)) + [limb_band(M, 'th', 'R', .35, .016, .012, '#2c2018'), box(limb('th', 'R', .38) + A([.0, -.098, 0]), (.035, .018, .055), .01, 'thR', col='#3b2c1e')]
    G += [group(e, .007, wear=.45, tau=.01)]
    G += [group([torus((.0, 0, 1.478), .066 if sex == 'm' else .058, .021, (.25, 0, 1), 'neck', col='#7a3524', k=.02), torus((.008, 0, 1.455), .078 if sex == 'm' else .070, .020, (.1, .15, 1), 'chest', col='#682d20', k=.02), cap((.085, .03, 1.44), (.122, .055, 1.33), .020, .016, 'chest', col='#682d20', k=.02)], .008, disp=folds(.007, 5, 24), wear=.4)]
    return G

def leather(sex):
    M = meas(sex); sk = SKIN['fair' if sex == 'm' else 'tan']; L = '#4e3423'; D = '#2f2119'
    G = head(sex, sk) + [hand(M, '#2c211a'), top(M, '#5a5748', .004, .008, (0, .9), extra=collar(M, .02, '#4c4a3e', .012))]
    G += base_low(M, '#3f3a31', '#2b1f18', .33)
    S = JS[sex]; t = torso(M, .012, secs=S); P_ = [torso(M, .012, secs=S, z0=.90, z1=1.40, col=L, rough=.45)]
    b = [q for p in P_ for q in p] + [band(t[0], .010, UP, z, .007, col=D, rough=.5, k=.002) for z in (.955, 1.10, 1.17)]
    b += both(lambda n, s: shell(t[0], .013, box((.13, s * .072, 1.275), (.09, .062, .072), .02), bone='chest', col=_mul(L, 1.15), rough=.4, k=.003))
    b += [shell(t[0], .013, box((-.13, 0, 1.27), (.09, .11, .08), .02), bone='chest', col=_mul(L, 1.05), rough=.4, k=.003)]
    G += [group(b, .008, disp=lambda P: .003 * (fbm(P, 20, 4) - .5), wear=.6)]
    e = both(lambda n, s: pauldron(M, n, _mul(L, 1.1), .093, 3, 0, .45, .040, D)) + both(lambda n, s: [plate(M, 'fa', n, .1, .88, .018, L, (.3, s, .3), 0, .45, .75), limb_band(M, 'fa', n, .3, .021, .008, D), limb_band(M, 'fa', n, .7, .021, .008, D),
        plate(M, 'th', n, .18, .62, .022, L, (.6, s, 0), 0, .45, .4), limb_band(M, 'th', n, .28, .018, .010, D), limb_band(M, 'th', n, .5, .018, .010, D), plate(M, 'sh', n, -.1, .7, .026, _mul(L, .9), (1, 0, 0), 0, .45, .45)])
    e += belt(M, .030, .985, D, .024) + pouch((.05, .175, .945), (.04, .024, .045), 'pelvis', '#5a4a33')
    e += [ell((.118 if sex == 'm' else .112, y, z), .008, 'spine', col='#9b8a5c', metal=.9, rough=.3, k=.001) for y in (-.06, -.02, .02, .06) for z in (1.035,)]
    return G + [group(e, .007, wear=.6, seed=9)]

def metal(sex):
    M = meas(sex); sk = SKIN['tan']; Fe = '#7d7a74'; D = '#2f2a26'
    G = head(sex, sk) + [hand(M, '#33291f'), top(M, '#3e3a34', .008, .012, (0, .92), extra=collar(M, .03, '#4a4238', .018))]
    G += base_low(M, '#3a3833', '#2a221c', .33); S = JS[sex]; t = torso(M, .016, secs=S)
    b = both(lambda n, s: shell(t[0], .016, box((.13, s * .073, 1.285), (.10, .068, .085), .012), bone='chest', col=Fe if s > 0 else '#6f5540', metal=.8, rough=.4, k=.002))
    b += [shell(t[0], .014, box((.13, 0, 1.135), (.10, .125, .055), .01), bone='spine', col='#6d6a62', metal=.8, rough=.4, k=.002), shell(t[0], .018, box((.13, .01, 1.02), (.10, .11, .05), .01), bone='spine', col='#7b6b52', metal=.75, rough=.45, k=.002),
          shell(t[0], .016, box((-.13, .0, 1.27), (.10, .13, .10), .012), bone='chest', col='#6b6760', metal=.8, rough=.4, k=.002), shell(t[0], .012, box((-.13, .0, 1.09), (.10, .10, .07), .012), bone='spine', col='#75583e', metal=.7, rough=.5, k=.002)]
    b += [ell((.142, y, z), .008, 'chest' if z > 1.2 else 'spine', col='#b5ad9c', metal=.9, rough=.3, k=.001) for y in (-.1, .1, -.03, .03) for z in (1.345, 1.225)]
    b += both(lambda n, s: [plate(M, 'fa', n, .02, .92, .022, Fe if s < 0 else '#6d5238', (.3, s, .3), .8, .4, .62), plate(M, 'ua', n, .45, .85, .024, '#6f6a60', (.3, s, 0), .8, .4, .5),
        plate(M, 'th', n, .15, .72, .028, '#75716a' if s > 0 else '#6f5540', (.8, s * .7, 0), .8, .4, .42), plate(M, 'sh', n, -.02, .82, .028, Fe, (1, 0, 0), .8, .4, .5), ell(J['kne' + n] + A([.052, 0, .015]), (.030, .052, .058), 'sh' + n, col='#6f5540', metal=.8, rough=.4, k=.003),
        limb_band(M, 'th', n, .3, .02, .01, D), limb_band(M, 'sh', n, .5, .02, .01, D)])
    b += pauldron(M, 'L', Fe, .112, 3, .8, .4, .046, '#5a3a22') + pauldron(M, 'R', '#6f5540', .106, 2, .8, .4, .046, '#8d8576')
    b += [cap(J['shoL'] + A([x, .035, .085]), J['shoL'] + A([x, .055, .135]), .013, .003, 'uaL', col='#8d8576', metal=.8, rough=.4, k=.003) for x in (-.05, 0, .05)]
    b += belt(M, .034, .965, D, .022) + [torso_gorget(M)]
    return G + [group(b, .0075, paint=rust_paint(.42, 3), wear=.7, dirt=.3, seed=21)]
def torso_gorget(M):
    r = M['neck'] + .036; o = loft((-.012, 0, 1.425), (-.02, 0, 1.492), [(0, r + .02, r + .03), (1, r, r)], 'chest'); return Prim(lambda P: np.maximum(o.fn(P), -(o.fn(P) + .010)), o.lo, o.hi, 'chest', col='#6e6a62', metal=.8, rough=.4, k=.002)

def hazmat(sex):
    M = meas(sex); Y = '#8c7440'; D = '#24262a'; G = [hand(M, '#1f2226', .015)]
    G += [group(hips(M, .030, col=Y) + legs(M, .026, sh=(0, .9), col=Y), .010, disp=folds(.013, 3, 13), seed=3, dirt=.6, dirt_z=.7, wear=.4), group(boots(M, '#1f2226', '#111111', .34, .008), .008, dirt=.55, dirt_z=.3)]
    S = [(t, a + .018, b + .012, *r) for t, a, b, *r in JS[sex]]; tt = torso(M, .016, secs=S)
    G += [top(M, Y, .016, .026, (0, .95), secs=S, amp=.013, extra=cuffs(M, D, .022, .86, .97, rough=.4) + [band(tt[0], .008, UP, 1.0, .018, col=D, k=.003)], paint=lambda st: seam_x(st, .010, .3, (.9, 1.42)), rough=.6)]
    hood = [ell((-.006, 0, 1.640), (.118, .102, .112), 'head', col=Y, k=.03, rough=.55), cap((-.005, 0, 1.45), (0, 0, 1.58), .088, .088, 'neck', col=Y, k=.05, rough=.55), ell((.045, 0, 1.60), (.072, .072, .080), 'head', col=Y, k=.03)]
    G += [group(hood, .008, disp=folds(.006, 8, 20), wear=.35)]
    v = [shell(hood[0], .012, box((.12, 0, 1.645), (.08, .070, .040), .02), bone='head', col='#1b2a2c', rough=.08, k=.002), shell(hood[0], .008, box((.12, 0, 1.645), (.085, .080, .050), .02), bone='head', col='#2a2a28', rough=.5, k=.002),
         cyl((.095, 0, 1.575), (.142, 0, 1.560), .034, .006, 'head', col='#3a3c3c', rough=.4, k=.004), cyl((.140, 0, 1.561), (.150, 0, 1.558), .024, .003, 'head', col='#6d6a5c', metal=.6, rough=.4, k=.001)]
    v += both(lambda n, s: cyl((.085, s * .040, 1.572), (.110, s * .085, 1.556), .028, .005, 'head', col='#4b4f4a', rough=.4, k=.003))
    v += [cyl((-.185, y, 1.05), (-.185, y, 1.38), .052, .035, 'chest', col='#6e3a26' if y > 0 else '#56604f', metal=.4, rough=.45, k=.004) for y in (-.055, .055)] + [box((-.150, 0, 1.22), (.022, .11, .13), .01, 'chest', col=D, k=.003), cap((-.17, .05, 1.42), (-.08, .10, 1.50), .012, .012, 'chest', col=D, k=.005), cap((-.08, .10, 1.50), (.07, .08, 1.565), .012, .012, 'head', col=D, k=.005)]
    v += both(lambda n, s: band(tt[0], .012, _u(A([.0, 1, 0.12])), s * .095 + .16, .014, col=D, k=.002) if s > 0 else band(tt[0], .012, _u(A([.0, 1, -.12])), -.095 - .16, .014, col=D, k=.002))
    v += belt(M, .052, .985, D, .02) + pouch((.05, -.19, .95), (.04, .025, .05), 'pelvis', '#3b3d38') + [box((.158, .055, 1.27), (.014, .030, .042), .006, 'chest', col='#4a5046', k=.002), box((.172, .055, 1.285), (.004, .020, .014), .002, 'chest', col='#7fbf3a', emi=1.2, k=.001)]
    return G + [group(v, .007, wear=.35, dirt=.3)]

def villager(sex):
    M = meas(sex); sk = SKIN['fair']
    if sex == 'm':
        G = head(sex, sk) + [hand(M, sk), skin_arms(M, sk)]; S = JS['m']
        G += [top(M, '#7d745e', .006, .014, None, secs=None, extra=arms(M, .014, fa=(0, .30), col='#7d745e') + both(lambda n, s: cap(limb('fa', n, .22), limb('fa', n, .32), .058, .056, 'fa' + n, col='#6d654f', k=.006)) + collar(M, .03, '#6d654f', .014), paint=lambda st: seam_x(st, .006, .5))]
        v = torso(M, .012, secs=S, z0=.90, z1=1.44, col='#4b3a2a'); cut = Prim(lambda P: np.maximum(np.abs(P[:, 1]) - .018 - np.clip(P[:, 2] - 1.12, 0, 1) * .24, -P[:, 0]), (0, -.15, .8), (.3, .15, 1.6), 'chest', sub=True, k=.006)
        G += [group(v + [cut], .0095, disp=folds(.008, 9), wear=.5)] + base_low(M, '#4a4d42', '#3a2c20', .20, .014, paint=patches([((.07, -.1, .50), (.07, .045, .06), '#6a4a34')]))
        return G + [group(belt(M, .030, .975, '#6b5a3a', .014) + pouch((.0, -.18, .93), (.04, .022, .045), 'pelvis', '#5a4a33'), .007, wear=.5)]
    G = head(sex, sk) + [hand(M, sk), skin_arms(M, sk)]; B = '#5c6158'
    sec = [(0, .086, .120), (.18, .116, .172), (.55, .165, .205), (1, .205, .240)]
    G += [group(torso(M, .010, z0=.97, col=B) + arms(M, .012, fa=(0, .45), col=B) + skirt(1.02, .24, sec, col=B), .010, disp=chain_disp(folds(.008, 12), pleats(.016)), wear=.45, dirt=.6, dirt_z=.7, tau=.016)]
    G += [group(boots(M, '#3a2b20', h=.26), .008, dirt=.5), group(legs(M, .004, col='#4a4036'), .012)]
    ap = loft((0, 0, .40), (0, 0, 1.03), [(1 - t, a + .010, b + .010) for t, a, b in [(0, .090, .126), (.22, .122, .178), (.62, .160, .198), (1, .188, .222)]][::-1], 'pelvis', wfn=skirt_w(.99))
    G += [group([shell(ap, .010, box((.2, 0, .72), (.2, .135, .32), .02), bone='pelvis', wfn=skirt_w(.99), col='#8b8064', k=.003)], .009, disp=pleats(.012), wear=.5, dirt=.6, dirt_z=.9, seed=5)]
    G += [group(belt(M, .026, 1.02, '#4b3524', .018), .007), shawl(M, '#6d4632')]
    return G
def chain_disp(*f): return lambda P: sum(g(P) for g in f)
def pleats(a, n=14, z1=1.0):
    def f(P):
        th = np.arctan2(P[:, 1], P[:, 0]) + .6 * (noise(P, 5, 2) - .5); return a * np.clip((z1 - P[:, 2]) / .5, 0, 1) * (np.abs(np.sin(th * n / 2)) - .5)
    return f
def shawl(M, col, drop=0, fr=True):
    q = 1 if M['sex'] == 'm' else .88; z = 1.25 - drop
    S = [(t, a + .022, b + .020, *r) for t, a, b, *r in JS[M['sex']]]; g = torso(M, .014, secs=S, z0=z, z1=1.47, col=col)
    g += both(lambda n, s: [cap(J['sho' + n] + A([0, -s * .03, 0]), limb('ua', n, .50), .078 * q, .083 * q, 'ua' + n, col=col, k=.09)])
    hem = Prim(lambda P: P[:, 2] - (z - .02 + .10 * np.clip(np.abs(P[:, 1]) - .16, 0, 1) - (0 if drop == 0 else .0) + .015 * np.sin(np.arctan2(P[:, 1], P[:, 0]) * 9)), (-.35, -.5, 1.), (.35, .5, z + .1), 'chest', sub=True, k=.004)
    kn = [ell((.112 * q, .01, 1.405), (.026, .030, .026), 'chest', col=_mul(col, .75), k=.006), cap((.125 * q, .02, 1.40), (.150 * q, .045, 1.28), .016, .024, 'chest', col=_mul(col, .85), k=.006), cap((.125 * q, .0, 1.40), (.150 * q, -.030, 1.30), .015, .022, 'chest', col=_mul(col, .85), k=.006)] if fr else []
    return group(g + [hem] + kn, .009, disp=folds(.012, 15, 14), wear=.5, seed=17, tau=.022)

def coat_parts(M, col, z1=.42, inf=.018, split=.05, secs=None, flare=1., sl=.018, clp=.06, z0=1.02, **kw):
    """long coat, open at the front below the chest"""
    S = [(t, a + .006, b + .004, *r) for t, a, b, *r in JS[M['sex']]]; f = flare
    k = 1 if M['sex'] == 'm' else .96
    sec = [(0, .112 * k, .162 * k), (.2, .132 * k, .186 * k), (.6, .160 * f, .212 * f), (1, .182 * f, .236 * f)]
    g = torso(M, inf - .006, secs=S, z0=.98, col=col, **kw) + arms(M, sl, fa=(0, .95), col=col, **kw) + skirt(z0, z1, sec, split=.08, col=col, **kw)
    return g, Prim(lambda P: np.maximum(np.abs(P[:, 1]) - np.where(P[:, 2] < 1.0, .035 + (1.0 - P[:, 2]) * .12, .035 + np.clip(P[:, 2] - 1.0, 0, 1) * .10), .02 - P[:, 0]), (0, -.2, z1 - .1), (.35, .2, 1.62), 'chest', sub=True, k=.008), torso(M, inf - .006, secs=S)
def lapels(M, col, inf=.02): 
    o = torso(M, inf, secs=JS[M['sex']])[0]
    return both(lambda n, s: Prim(lambda P: np.maximum.reduce([o.fn(P) - .012, np.abs(P[:, 1] * s - .075 - (P[:, 2] - 1.25) * .16) - .022 - np.clip(P[:, 2] - 1.12, 0, 1) * .05, np.abs(P[:, 2] - 1.27) - .15, .03 - P[:, 0]]), (0, -.2, 1.1), (.2, .2, 1.45), 'chest', col=col, k=.002))

def merchant(sex):
    M = meas(sex); sk = SKIN['dark' if sex == 'm' else 'tan']; c = '#4e3a2c' if sex == 'm' else '#4a3340'
    G = head(sex, sk) + [hand(M, sk)] + base_low(M, '#55503e', '#33241a', .33)
    G += [top(M, '#8c7c58', .003, 0, None, extra=collar(M, .03, '#8c7c58', .010)), group(torso(M, .010, z0=.93, z1=1.38, col='#6b2f22'), .009, paint=lambda st: seam_x(st, .006, .4), wear=.4)]
    p, cut, t = coat_parts(M, c, .36); ex = cuffs(M, _mul(c, .65), .024, .74, .96) + collar(M, .075, _mul(c, .7), .026)
    G += [group(p + ex + [cut], .0095, disp=folds(.010, 14), wear=.5, dirt=.6, dirt_z=.7, tau=.016)]
    e = lapels(M, _mul(c, 1.25)) + [sash(M, t, 1.18, '#7a5c38', .022, 1, JS[sex], .026)] + belt(M, .022, .985, '#2c2018', .018, '#b08d3e')
    e += [box((-.02, -.245, .90), (.085, .042, .075), .02, 'pelvis', col='#6b4c2c', rough=.5), box((-.02, -.252, .935), (.090, .044, .045), .018, 'pelvis', col='#573c22', k=.002, rough=.5), box((-.02, -.299, .915), (.012, .005, .014), .003, 'pelvis', col='#b08d3e', metal=.9, rough=.3, k=.001)]
    e += [box((-.200, 0, 1.24), (.065, .125, .150), .03, 'chest', col='#5f5a40'), box((-.205, 0, 1.345), (.072, .130, .055), .025, 'chest', col='#4c4833', k=.003), cyl((-.205, -.19, 1.435), (-.205, .19, 1.435), .050, .02, 'chest', col='#7b5a44', k=.003), cyl((-.205, -.11, 1.435), (-.205, -.09, 1.435), .054, .004, 'chest', col='#2c2018', k=.001), cyl((-.205, .09, 1.435), (-.205, .11, 1.435), .054, .004, 'chest', col='#2c2018', k=.001),
          box((-.275, .05, 1.20), (.02, .045, .05), .012, 'chest', col='#4c4833', k=.003), cyl((-.21, .165, 1.12), (-.21, .165, 1.23), .036, .01, 'chest', col='#8a8272', metal=.7, rough=.4, k=.002)]
    e += both(lambda n, s: cyl((.075, s * .028, 1.462), (.108, s * .030, 1.452), .024, .005, 'chest', col='#a3813a', metal=.8, rough=.35, k=.002)) + [torus((-.0, 0, 1.462), .075, .008, (.1, 0, 1), 'chest', col='#2c2018', k=.002)]
    return G + [group(e, .0075, wear=.5, seed=31)]

def soldier(sex):
    M = meas(sex); c = '#4c4e4d'; d = '#353736'; red = '#7a2b1c'; blk = '#1c1b1b'; sk = SKIN['fair']
    G = head(sex, sk, brows=False) + [hand(M, blk)] + base_low(M, '#3e4040', blk, .38, .014, rough=.4) if False else head(sex, sk) + [hand(M, blk)] + base_low(M, '#3e4040', blk, .38, .014)
    S = [(t, a + .003, b + .003, *r) for t, a, b, *r in JS[sex]]; sec = [(0, .112, .164), (.4, .128, .184), (1, .142, .200)]
    if sex == 'f': sec = [(0, .090, .128), (.4, .122, .180), (1, .134, .194)]
    t = torso(M, .012, secs=S)
    G += [group(torso(M, .012, secs=S, z0=.98, col=c) + arms(M, .016, fa=(0, .93), col=c) + skirt(1.03, .72, sec, split=.03, col=c) + cuffs(M, d, .022, .70, .96) + collar(M, .05, d, .020, open=False), .0095, disp=folds(.008, 6), wear=.35, dirt=.45, tau=.016,
              paint=lambda st: (seam_x(st, .007, .35, (.75, 1.44)), None))]
    e = [limb_band(M, 'ua', 'L', .52, .026, .038, red)] + belt(M, .030, 1.0, blk, .022, '#8a8d8f') + [sash(M, t, 1.20, blk, .016, -1, S, .016)]
    e += [shell(t[0], .016, box((.13, .0, 1.265), (.10, .115, .095), .02), bone='chest', col='#3d403f', metal=.55, rough=.45, k=.003), box((.150, .0, 1.30), (.010, .010, .036), .003, 'chest', col=red, k=.001), box((.150, .0, 1.315), (.010, .030, .008), .003, 'chest', col=red, k=.001),
          shell(t[0], .014, box((-.13, 0, 1.26), (.10, .12, .10), .02), bone='chest', col='#3d403f', metal=.55, rough=.45, k=.003)]
    e += pauldron(M, 'L', '#484a49', .096, 2, .6, .45, .045, '#6b7073') + pauldron(M, 'R', '#484a49', .096, 2, .6, .45, .045, '#6b7073')
    e += [q for y in (-.115, -.06, .06, .115) for q in pouch((.118 - abs(y) * .35, y, .955), (.022, .024, .038), 'pelvis', '#2b2d2c', -y * 200)]
    e += both(lambda n, s: [plate(M, 'sh', n, -.04, .55, .030, '#3d403f', (1, 0, 0), .5, .45, .45), ell(J['kne' + n] + A([.050, 0, .02]), (.026, .046, .050), 'sh' + n, col='#353837', metal=.5, rough=.5, k=.003)])
    e += [box((-.165, 0, 1.04), (.04, .10, .05), .015, 'spine', col='#2b2d2c')]
    # helmet: low dome, flared nape guard, brow ridge, half mask
    hd = [ell((-.012, 0, 1.662), (.120, .102, .098), 'head', col='#434645', metal=.6, rough=.4, k=.02), Prim(lambda P: P[:, 2] - 1.660 - np.where(P[:, 0] < .02, (P[:, 0] - .02) * .55, 0) , (-.3, -.3, 1.4), (.3, .3, 1.9), 'head', sub=True, k=.004)]
    hd2 = [Prim(lambda P: np.maximum(np.abs(hd[0].fn(P) - .002) - .008, np.abs(P[:, 2] - (1.662 + np.where(P[:, 0] < .02, (P[:, 0] - .02) * .55, 0))) - .009), (-.15, -.13, 1.55), (.14, .13, 1.70), 'head', col='#303332', metal=.6, rough=.4, k=.002),
           box((.112, 0, 1.692), (.012, .022, .020), .004, 'head', col=red, k=.002),
           ell((.056, 0, 1.578), (.066, .060, .054), 'head', col='#23262a', rough=.45, k=.01)] + both(lambda n, s: cyl((.085, s * .030, 1.572), (.112, s * .058, 1.560), .021, .005, 'head', col='#4d5255', metal=.5, rough=.4, k=.003))
    return G + [group(hd, .007, wear=.4), group(hd2, .006, wear=.4), group(e, .0075, wear=.45, seed=41)]

def raider(sex):
    M = meas(sex, 1.05 if sex == 'm' else 1.); sk = SKIN['fair' if sex == 'm' else 'tan']; V = '#3a2a22'; rd = '#7e2517'
    G = head(sex, sk, dict(brow=1.25, jaw=1.08)) ; hp = G[0]; m = (np.abs(hp.V[:, 2] - 1.640) < .013) & (hp.V[:, 0] > .02); hp.col[m] = srgb(rd) * .8
    G += [hand(M, sk), skin_arms(M, sk)] + base_low(M, '#4c4436', '#2a201a', .33, .014, paint=patches([((.06, -.1, .62), (.08, .05, .05), '#6a2c1e'), ((-.06, .1, .55), (.07, .05, .07), '#2e2c28')]))
    if sex == 'f': G += [top(M, '#5e584b', .004, 0, None, z0=.92)]
    else: G += [group(torso(M, 0, col=sk, rough=.55), .0095, wear=.15, dirt=.4)]
    S = JS[sex]; v = torso(M, .014, secs=S, z0=.93, z1=1.45, col=V); cut = Prim(lambda P: np.maximum(np.abs(P[:, 1]) - .030 - np.clip(P[:, 2] - 1.05, 0, 1) * .12, -P[:, 0]), (0, -.15, .8), (.3, .15, 1.6), 'chest', sub=True, k=.006)
    G += [group(v + [cut] + collar(M, .05, '#4d3a2c', .026), .0095, disp=folds(.008, 19), wear=.6)]
    e = pauldron(M, 'R', '#6f5540', .118, 2, .8, .4, .05, '#9a917f') + pauldron(M, 'L', '#1d1c1b', .100, 3, 0, .8, .035, '#33302c')
    e += [cap(J['shoR'] + A([x, -.045, .085]), J['shoR'] + A([x * 1.2, -.085, .150]), .014, .002, 'uaR', col='#a39a88', metal=.8, rough=.35, k=.003) for x in (-.06, 0, .06)]
    e += [limb_band(M, 'fa', 'R', t, .012, .016, '#7b7058') for t in (.25, .42, .6)] + [plate(M, 'fa', 'L', .05, .9, .018, '#6b6760', (.3, 1, .3), .8, .4, .6), limb_band(M, 'ua', 'R', .75, .010, .010, rd)]
    e += belt(M, .034, .975, '#2c2018', .026, '#8a8170') + [sash(M, None, 1.2, '#2c2018', .02, -1, S, .016)]
    e += [torus((.10 - abs(i) * .006, -.13 + i * .026 + .06, .925 - .03 * math.cos(i * .5)), .012, .0045, (1, i % 2, 0), 'pelvis', col='#8c867a', metal=.9, rough=.35, k=.001) for i in range(-2, 4)]
    e += both(lambda n, s: [ell(J['kne' + n] + A([.052, 0, .015]), (.030, .056, .062), 'sh' + n, col='#6b4a30', metal=.7, rough=.45, k=.003), plate(M, 'sh', n, .05, .75, .030, '#5d5348', (1, 0, 0), .7, .5, .4)])
    e += [box((.140, -.075, 1.28), (.012, .038, .05), .006, 'chest', R=rot('x', 8), col='#8c7a55', metal=.6, rough=.45)] + [cap((.150, -.075 + y, 1.29), (.150, -.075 + y * 1.4, 1.315), .006, .004, 'chest', col=rd, k=.001) for y in (-.02, 0, .02)] + [box((.150, -.075, 1.283), (.005, .025, .006), .002, 'chest', col=rd, k=.001)]
    return G + [group(e, .0075, paint=rust_paint(.42, 8), wear=.6, seed=51)]

def cultist(sex):
    M = meas(sex); a = '#77736b' if sex == 'm' else '#6d6a66'; dk = '#454240'; sk = '#9a948c'
    G = head(sex, sk, dict(gaunt=1)) ; h = G[0]; m = (np.abs(h.V[:, 1]) < .010) & (h.V[:, 0] > .05); h.col[m] = srgb('#2a2624')
    G += [hand(M, sk), group(boots(M, '#3a332c', h=.2), .008, dirt=.5)]
    sec = [(0, .112, .164), (.2, .128, .180), (.55, .160, .208), (1, .195, .238)]
    if sex == 'f': sec = [(0, .090, .128), (.2, .122, .174), (.55, .156, .200), (1, .188, .228)]
    slv = both(lambda n, s: loft(limb('fa', n, .1), limb('fa', n, .98), [(0, .052, .050), (.6, .066, .060), (1, .082, .068)], 'fa' + n, col=a, k=.03)) + both(lambda n, s: loft(limb('fa', n, .75), limb('fa', n, 1.1), [(0, .050, .046), (1, .070, .056)], 'fa' + n, sub=True, k=.005))
    adds = [q for q in slv if not q.sub]; sb = [q for q in slv if q.sub]
    G += [group(torso(M, .014, secs=JS[sex], z0=.98, col=a) + arms(M, .016, fa=(0, .3), col=a) + adds + skirt(1.03, .13, sec, col=a) + sb, .010, disp=chain_disp(folds(.010, 22), pleats(.014, 12)), wear=.55, dirt=.55, dirt_z=.8, tau=.016)]
    # front panel
    ap = loft((0, 0, .25), (0, 0, 1.03), [(1 - t, x + .012, y + .012) for t, x, y in sec][::-1], 'pelvis'); w = skirt_w(1.0)
    G += [group([shell(ap, .012, box((.2, 0, .64), (.2, .065, .40), .01), bone='pelvis', wfn=w, col=dk, k=.003), shell(torso(M, .016, secs=JS[sex]), .010, box((.2, 0, 1.2), (.2, .055, .22), .01), bone='chest', wfn=torso_w, col=dk, k=.02)], .009, disp=pleats(.010), wear=.6, dirt=.5, dirt_z=.8, paint=lambda st: st['col'].__setitem__((np.abs(np.hypot(st['P'][:, 1], st['P'][:, 2] - 1.27) - .035) < .007) & (st['P'][:, 0] > 0), srgb('#a8562a')))]
    G += [shawl(M, _mul(a, .8), 0, False)]
    o = [ell((-.012, 0, 1.650), (.120, .100, .115), 'head', k=.03, col=a), cap((-.03, 0, 1.45), (-.015, 0, 1.60), .090, .094, 'neck', k=.05, col=a), ell((-.09, 0, 1.68), (.05, .04, .05), 'head', k=.05, col=a), ell((.078, 0, 1.635), (.09, .068, .100), 'head', sub=True, k=.02), ell((-.0, 0, 1.63), (.098, .082, .100), 'head', sub=True, k=.01)]
    G += [group(o, .008, disp=folds(.007, 25, 18), wear=.5)]
    e = [torus((0, 0, 1.0), .150 if sex == 'm' else .135, .013, (.06, 0, 1), 'spine', sx=.78, col='#8d7a55', k=.004), cap((.12, .05, .99), (.150, .06, .76), .012, .010, 'pelvis', wfn=skirt_w(.99), col='#8d7a55', k=.004), ell((.152, .06, .74), .018, 'pelvis', wfn=skirt_w(.99), col='#8d7a55', k=.004)]
    e += [cap((.135, y, 1.36 - abs(y) * -.6), (.140, y * .7, 1.33), .007, .005, 'chest', col='#b5a98c', k=.002) for y in (-.05, -.025, 0, .025, .05)]
    return G + [group(e, .0065, wear=.5)]

def scientist(sex, glasses=True):
    M = meas(sex); sk = SKIN['fair' if sex == 'm' else 'dark']; c = '#a5a28c'
    G = head(sex, sk) + [hand(M, sk)] + base_low(M, '#4b463c', '#2c231d', .14, .010)
    G += [top(M, '#6b7a70', .004, 0, None, extra=collar(M, .028, '#7c8a80', .010), paint=lambda st: seam_x(st, .013, .45, (.9, 1.44)))]
    p, cut, t = coat_parts(M, c, .46, .016, flare=.96, sl=.014); G += [group(p + cuffs(M, _mul(c, .85), .018) + [cut] + collar(M, .045, _mul(c, .9), .020), .0095, disp=folds(.008, 34), wear=.4, dirt=.7, dirt_z=.8, tau=.016, paint=patches([((.13, -.10, .84), (.08, .06, .07), _mul(c, .82)), ((.13, .10, .84), (.08, .06, .07), _mul(c, .82)), (J['elbL'], (.07, .05, .05), '#6d5b44')]))]
    e = lapels(M, _mul(c, 1.08), .018) + [box((.137, .080, 1.27), (.008, .024, .032), .003, 'chest', col='#8f8b78'), box((.147, .080, 1.275), (.004, .015, .016), .002, 'chest', col='#a35a1e', k=.001)]
    e += [cap((.143, .062 + i * .012, 1.305), (.145, .062 + i * .012, 1.335), .004, None, 'chest', col=q, k=.001) for i, q in enumerate(('#7a2b1c', '#2c3c50', '#c0b080'))]
    e += [sash(M, t, 1.16, '#4a3626', .014, -1, JS[sex], .020), box((-.02, .245, .90), (.08, .036, .065), .012, 'pelvis', col='#4f4a35'), box((-.02, .250, .925), (.084, .038, .042), .010, 'pelvis', col='#403c2b', k=.002)]
    if glasses: e += [torus((.094, s * .031, 1.640), .0165, .0032, (1, s * .25, 0), 'head', col='#2a2420', metal=.5, rough=.3, k=.001) for s in (1, -1)] + [cap((.080, s * .046, 1.643), (.0, s * .080, 1.645), .003, None, 'head', col='#2a2420', k=.001) for s in (1, -1)] + [cap((.098, -.013, 1.643), (.098, .013, 1.643), .003, None, 'head', col='#2a2420', k=.001)]
    return G + [group(e, .0055, wear=.35)]

def old(sex):
    M = meas(sex, .94); sk = SKIN['old']; f = dict(cheek=1.3, nose=1.35, jaw=.92, browcol='#a39c90', eyecol='#50585a')
    G = head(sex, sk, f) + [hand(M, sk)]
    h = G[0]; P = h.V; wr = (np.abs(np.sin(P[:, 2] * 330)) < .3) & (P[:, 2] > 1.665) & (P[:, 2] < 1.71) & (P[:, 0] > .05); h.col[wr] *= .72; wr = (np.abs(np.abs(P[:, 1]) - .026 - (1.605 - P[:, 2]) * .35) < .0035) & (P[:, 2] < 1.608) & (P[:, 2] > 1.56) & (P[:, 0] > .06); h.col[wr] *= .6
    if sex == 'm':
        c = '#5c5748'; G += base_low(M, '#4c4538', '#3a2c20', .16, .016) + [top(M, '#7c7460', .003, 0, None, extra=collar(M, .03, '#7c7460', .010))]
        p, cut, t = coat_parts(M, c, .66, .018, flare=.95); G += [group(p + cuffs(M, _mul(c, .75), .022) + [cut] + collar(M, .05, _mul(c, .8), .022), .0095, disp=folds(.012, 44), wear=.55, dirt=.6, dirt_z=.8, tau=.016, paint=patches([((.0, -SHO - .05, 1.28), (.08, .07, .05), '#6a4634'), ((.14, .11, .86), (.08, .06, .07), '#6b6a50'), (J['elbL'], (.07, .05, .06), '#6b4a30')]))]
        return G + [group(belt(M, .018, .97, '#6b5a3a', .012) + [torus((0, 0, 1.468), .066, .022, (.2, 0, 1), 'neck', col='#5b3a3a', k=.02), cap((.07, -.03, 1.45), (.13, -.05, 1.24), .022, .022, 'chest', col='#5b3a3a', k=.02)], .008, disp=folds(.006, 3, 24), wear=.5)]
    B = '#4d4a55'; sec = [(0, .088, .124), (.18, .118, .174), (.55, .165, .205), (1, .200, .236)]
    G += [group(torso(M, .012, z0=.97, col=B) + arms(M, .014, fa=(0, .93), col=B) + skirt(1.02, .15, sec, col=B), .010, disp=chain_disp(folds(.009, 47), pleats(.014, 12)), wear=.5, dirt=.6, dirt_z=.7, tau=.016), group(boots(M, '#3a2b20', h=.2), .008)]
    return G + [shawl(M, '#7b6a4a', .10), group(belt(M, .028, 1.02, '#3a2c20', .015) + pouch((.06, -.15, .95), (.035, .03, .045), 'pelvis', '#6b4c2c'), .007, wear=.5)]

def bark(col='#6c6a62', amp=.016, seed=5):
    def d(P):
        q = P + .03 * np.stack([noise(P, 9, seed + i) for i in range(3)], 1); r = np.abs(noise(q, A([30, 30, 8.]), seed) - .5) * 2; return -amp * (r - .35)
    def p(st):
        r = fbm(st['P'], A([26, 26, 9.]), seed); st['col'][:] = st['col'] * (.55 + .9 * r[:, None]); m = st['cur'] < -.12; st['col'][m] *= .6
        g = np.clip(fbm(st['P'], 9, seed + 4) * 4 - 2.4, 0, .5)[:, None]; st['col'][:] = st['col'] * (1 - g) + srgb('#4d5a38') * g
    return d, p
def mutant():
    M = meas('m', 1.24); M['neck'] = .075; sk = '#77756b'; dd, pp = bark(); c = '#4a3a2b'
    f = dict(brow=1.7, jaw=1.3, chin=1.5, cheek=1.5, nose=1.4, nosew=1.5, w=1.08, eyecol='#d8a030', browcol='#4a4840', lipcol='#5a564c')
    p, e, br = head_prims('m', sk, f); bumps = [ell(c0, r, 'head', col=sk, k=.02) for c0, r in (((-.04, .045, 1.710), .034), ((.02, -.050, 1.700), .030), ((-.08, -.02, 1.690), .034), ((.045, .022, 1.705), .020), ((-.03, -.02, 1.722), .030), ((.035, .055, 1.665), .020), ((.01, -.066, 1.655), .020))]
    nk = [cap((-.02, 0, 1.40), (-.005, 0, 1.58), .078, .066, 'neck', col=sk, k=.05)]
    G = [group(p + bumps + nk, .0065, disp=lambda P: .85 * dd(P), paint=pp, wear=.25, cav=1.8), group(e, .0045, wear=0, dirt=0)]
    hh = hands(M, sk); 
    G += [group(hh, .006, disp=lambda P: .3 * dd(P), paint=pp, cav=1.5)]
    for i in (0,): G += [group([q for n, s in (('L', 1), ('R', -1)) for q in [cap(limb('fa', n, .95), limb('fa', n, 1.35), .046, .044, 'hand' + n, col=sk, k=.02)]] + arms(M, 0, col=sk), .009, disp=dd, paint=pp, cav=1.6, dirt=.2)]
    G += base_low(M, '#4a463a', '#3a2c20', .28, .012); G += [group(torso(M, .004, col='#7a7058') + collar(M, .02, '#7a7058', .012), .0095, disp=folds(), wear=.5)]
    S = [(t, a * 1.2, b * 1.18, *r) for t, a, b, *r in JS['m']]; M2 = {**M}
    sec = [(0, .140, .200), (.2, .156, .215), (.6, .180, .235), (1, .200, .255)]
    g = torso(M, .012, secs=S, z0=.98, col=c) + arms(M, .018, fa=(0, .42), col=c) + skirt(1.03, .30, sec, split=.1, col=c) + collar(M, .06, _mul(c, .7), .026)
    cut = Prim(lambda P: np.maximum(np.abs(P[:, 1]) - np.where(P[:, 2] < 1.0, .05 + (1.0 - P[:, 2]) * .12, .05 + np.clip(P[:, 2] - 1.0, 0, 1) * .10), .02 - P[:, 0]), (0, -.25, .2), (.35, .25, 1.62), 'chest', sub=True, k=.008)
    G += [group(g + both(lambda n, s: cap(limb('fa', n, .34), limb('fa', n, .46), .068, .066, 'fa' + n, col=_mul(c, .75), k=.005)) + [cut], .010, disp=folds(.012, 61), wear=.6, dirt=.6, dirt_z=.8, tau=.016, paint=patches([((-.16, .06, 1.2), (.08, .07, .08), '#5d5a3c'), ((.0, .27, 1.3), (.1, .08, .06), '#6b3b2a'), ((.16, -.14, .75), (.1, .07, .08), '#5a5240')]))]
    e = [torus((.103, s * .034, 1.640), .0185, .0032, (1, s * .2, 0), 'head', col='#9a7c3a', metal=.8, rough=.3, k=.001) for s in (1, -1)] + [cap((.108, -.014, 1.645), (.108, .014, 1.645), .003, None, 'head', col='#9a7c3a', metal=.8, k=.001)] + [cap((.088, s * .05, 1.645), (.0, s * .09, 1.65), .003, None, 'head', col='#9a7c3a', metal=.8, k=.001) for s in (1, -1)]
    e += [sash(M, None, 1.18, '#3a2a1c', .018, 1, S, .018)] + [box((.0, -.285, .92), (.075, .035, .095), .008, 'pelvis', col='#5b2f22', rough=.5), box((.0, -.285, .92), (.070, .040, .088), .003, 'pelvis', col='#b5a67f', k=.001), box((.0, -.255, .92), (.078, .012, .098), .004, 'pelvis', col='#5b2f22', k=.001), cyl((-.17, .06, 1.12), (-.17, .15, 1.42), .03, .005, 'chest', col='#b5a67f'), cyl((-.18, .0, 1.12), (-.18, .05, 1.45), .026, .005, 'chest', col='#a3946c')]
    return G + [group(e, .006, wear=.45)]

def hollow():
    M = meas('m', .80); M['torso'] = [(0, .070, .125), (.12, .078, .125), (.30, .056, .092), (.42, .062, .100), (.66, .092, .138, .004), (.82, .086, .138), (.93, .058, .095, -.005), (1, .044, .048, -.008)]; M['delt'] = .046
    sk = '#a89e92'; f = dict(eye=0, nose=.4, jaw=.86, cheek=1.6, brow=1.1, lipcol='#5a3a36', gaunt=1)
    p, e, br = head_prims('m', sk, f); mouth = [ell((.092, 0, 1.566), (.022, .024, .011), 'head', sub=True, k=.006)]
    def pnt(st):
        P = st['P']; v = np.abs(noise(P, A([22, 22, 12.]), 4) - .5) < .025; st['col'][v] *= A([.72, .66, .78]); k = np.exp(-(((P[:, 0] - .08) / .03) ** 2 + ((np.abs(P[:, 1]) - .031) / .017) ** 2 + ((P[:, 2] - 1.638) / .014) ** 2)); st['col'][:] *= 1 - .75 * k[:, None]; m = (P[:, 2] > 1.553) & (P[:, 2] < 1.578) & (np.abs(P[:, 1]) < .024) & (P[:, 0] > .068); st['col'][m] = srgb('#2a1414')
    G = [group(p + mouth, .0065, paint=pnt, wear=.2, cav=1.8)]
    ribs = lambda P: -.006 * np.clip(np.sin((P[:, 2] + .35 * np.abs(P[:, 1])) * 165), -.3, 1) * np.exp(-((P[:, 2] - 1.24) / .09) ** 4) * (np.abs(P[:, 1]) < .16)
    sp = [ell((-.080 + (.018 if z > 1.35 else 0) + (.03 if z < 1.15 else 0), 0, z), (.018, .014, .014), 'chest' if z > 1.2 else 'spine', col=sk, k=.012) for z in np.arange(1.0, 1.46, .045)]
    b = torso(M, 0, col=sk, rough=.45) + arms(M, 0, col=sk, rough=.45) + legs(M, 0, col=sk, rough=.45) + hips(M, 0, col=sk) + sp + both(lambda n, s: [cap((.055, s * .03, 1.425), (.03, s * .14, 1.435), .011, None, 'chest', col=sk, k=.012), ell(J['elb' + n], .040, 'fa' + n, col=sk, k=.02), ell(J['kne' + n] + A([.01, 0, 0]), .052, 'sh' + n, col=sk, k=.02)])
    b[0].hi[2] = 1.5
    G += [group([q for q in b], .009, disp=ribs, paint=pnt, wear=.25, cav=2.2, dirt=.45, tau=.016)]
    feet = both(lambda n, s: [loft((-.06, J['ank' + n][1], .035), (.10, J['ank' + n][1], .025), [(0, .030, .026), (.4, .040, .032), (1, .018, .044)], 'ft' + n, front=UP, col=sk), cap(J['ank' + n], J['ank' + n] + A([.0, 0, -.04]), .034, .032, 'ft' + n, col=sk)] + [cap((.10, J['ank' + n][1] + y, .018), (.15 - abs(y) * .4, J['ank' + n][1] + y * 1.2, .012), .013, .009, 'toe' + n, col=sk, k=.01) for y in (-.032, -.011, .011, .032)])
    G += [group(feet, .008, paint=pnt, dirt=.5, dirt_z=.2)]
    cl = []
    for n, s in (('L', 1), ('R', -1)):
        F = frame(ARM_DIR(s), (1, 0, 0)); W = J['wri' + n]; pt = lambda u, v, w: W + F @ A([u, v * s, w])
        cl += [box(pt(.04, 0, 0), (.036, .016, .036), .014, 'hand' + n, R=F, col=sk, k=.012)] + [q for i in range(4) for w in [.030 - i * .020] for q in (cap(pt(.075, 0, w), pt(.135, -.012, w * 1.5), .010, .009, 'hand' + n, col=sk, k=.008), cap(pt(.135, -.012, w * 1.5), pt(.195, -.045, w * 1.6), .008, .003, 'hand' + n, col='#4a3f38', k=.004))] + [cap(pt(.03, -.01, .03), pt(.10, -.04, .055), .010, .004, 'hand' + n, col=sk, k=.01)]
    G += [group(cl, .006, wear=.2)]
    sec = [(0, .090, .138), (.4, .108, .150), (1, .118, .158)]
    G += [group(skirt(.98, .66, sec, split=.02, col='#4a4033') + [torus((0, 0, .955), .132, .012, (0, 0, 1), 'pelvis', sx=.7, col='#2f261d', k=.006)] + [Prim(lambda P: .70 + .09 * np.abs(noise(P * A([1, 1, .1]), 14, 3)) * 2 - .06 - P[:, 2], (-.3, -.3, .5), (.3, .3, .9), 'pelvis', sub=True, k=.004)], .009, disp=pleats(.012), wear=.6, dirt=.6)]
    return G

def brute():
    M = meas('m', 1.42); M['neck'] = .09; M['ua'] = [(t, a * 1.15, b * 1.15) for t, a, b in M['ua']]; M['fa'] = [(t, a * 1.35, b * 1.35) for t, a, b in M['fa']]; M['delt'] = .115
    M['torso'] = [(0, .140, .190), (.12, .155, .205), (.30, .160, .200, .015), (.42, .162, .205, .012), (.66, .180, .245, -.005), (.82, .165, .250, -.03), (.93, .130, .195, -.045), (1, .09, .110, -.03)]
    sk = '#9a8d80'; f = dict(nose=.3, jaw=1.35, chin=1.3, cheek=1.5, brow=1.8, w=.98, lipcol='#5a3a36'); p, e, br = head_prims('m', sk, f)
    def pnt(st):
        P = st['P']; v = np.abs(noise(P, A([18, 18, 10.]), 4) - .5) < .03; st['col'][v] *= A([.70, .55, .62]); k = np.exp(-(((P[:, 0] - .08) / .03) ** 2 + ((np.abs(P[:, 1]) - .031) / .018) ** 2 + ((P[:, 2] - 1.638) / .015) ** 2)); st['col'][:] *= 1 - .8 * k[:, None]
        s = np.clip(fbm(P, 8, 9) * 5 - 3.1, 0, .8)[:, None]; st['col'][:] = st['col'] * (1 - s) + srgb('#6b3a34') * s; m = (P[:, 2] > 1.548) & (P[:, 2] < 1.578) & (np.abs(P[:, 1]) < .032) & (P[:, 0] > .068); st['col'][m] = srgb('#241010')
    G = [group(p + [ell((.095, 0, 1.563), (.024, .032, .013), 'head', sub=True, k=.006)] + [ell(c, r, 'head', col=sk, k=.02) for c, r in (((-.03, .05, 1.72), .035), ((-.07, -.03, 1.70), .04))], .0065, paint=pnt, cav=1.6)]
    G += [group([cap((.090, y, 1.578 if i % 2 else 1.552), (.094, y, 1.562 if i % 2 else 1.570), .0045, .002, 'head', col='#c0b08a', k=.001) for i, y in enumerate(np.linspace(-.026, .026, 8))], .0035, wear=0, dirt=0)]
    tum = [ell(c, r, b, col='#8f6f66', k=.04) for c, r, b in (((-.17, .12, 1.36), .085, 'chest'), ((-.19, .02, 1.42), .075, 'chest'), ((-.15, .20, 1.28), .06, 'chest'), ((-.16, -.08, 1.30), .055, 'chest'), (J['shoL'] + A([-.02, .05, .05]), .075, 'uaL'), (limb('fa', 'R', .3) + A([0, -.05, 0]), .05, 'faR'))]
    b = torso(M, 0, col=sk) + arms(M, 0, col=sk) + hips(M, 0, col=sk) + legs(M, 0, col=sk) + tum + both(lambda n, s: [ell((.10, s * .10, 1.28), (.085, .105, .075), 'chest', col=sk, k=.03), cap((-.06, s * .06, 1.47), J['sho' + n] + A([0, 0, .03]), .08, .085, 'chest', col=sk, k=.06)])
    G += [group(b, .011, disp=lambda P: .010 * (fbm(P, 14, 3) - .5), paint=pnt, cav=2, dirt=.45, tau=.02)]
    fe = both(lambda n, s: [loft((-.09, J['ank' + n][1], .045), (.13, J['ank' + n][1], .035), [(0, .045, .045), (.4, .06, .055), (1, .030, .070)], 'ft' + n, front=UP, col=sk), cap(J['ank' + n] + A([0, 0, .05]), J['ank' + n] + A([.0, 0, -.03]), .058, .055, 'ft' + n, col=sk)] + [ell((.15, J['ank' + n][1] + y, .024), (.035, .018, .022), 'toe' + n, col=sk, k=.01) for y in (-.05, -.017, .017, .05)]); G += [group(fe, .009, paint=pnt, dirt=.5, dirt_z=.2)]
    cl = []
    for n, s in (('L', 1), ('R', -1)):
        F = frame(ARM_DIR(s), (1, 0, 0)); W = J['wri' + n]; pt = lambda u, v, w: W + F @ A([u * 1.25, v * s * 1.3, w * 1.45])
        cl += [box(pt(.045, 0, 0), (.060, .036, .062), .03, 'hand' + n, R=F, col=sk, k=.02)] + [q for i in range(4) for w in [.033 - i * .022] for q in (cap(pt(.08, 0, w), pt(.120, -.015, w * 1.2), .021, .018, 'hand' + n, col=sk, k=.01), cap(pt(.120, -.015, w * 1.2), pt(.135, -.050, w * 1.2), .017, .007, 'hand' + n, col='#5a4a40', k=.008))] + [cap(pt(.02, -.01, .03), pt(.08, -.045, .05), .020, .012, 'hand' + n, col=sk, k=.015)]
    G += [group(cl, .0085, wear=.3)]
    sec = [(0, .150, .205), (.4, .160, .215), (1, .168, .225)]
    G += [group(skirt(.99, .60, sec, split=.02, col='#443a2e') + [torus((0, 0, .97), .205, .018, (0, 0, 1), 'pelvis', sx=.76, col='#4d4a44', metal=.6, rough=.5, k=.004)] + [Prim(lambda P: .64 + .16 * noise(P * A([1, 1, .1]), 12, 3) - .06 - P[:, 2], (-.35, -.35, .5), (.35, .35, .9), 'pelvis', sub=True, k=.004)], .010, disp=pleats(.012), wear=.6, dirt=.6)]
    e = [limb_band(M, 'fa', n, .85, .012, .02, '#5d5a54', metal=.8, rough=.45) for n in 'LR'] + [torus(limb('fa', 'R', .85) + A([.01 * i, -.06 - .004 * i, -.06 - .035 * i]), .020, .006, (i % 2, 1 - i % 2, 0), 'faR', col='#6b665c', metal=.9, rough=.4, k=.001) for i in range(4)]
    return G + [group(e, .008, paint=rust_paint(.5, 2))]

for n, f in dict(jacket=jacket, leather=leather, metal=metal, hazmat=hazmat, villager=villager, merchant=merchant, soldier=soldier, raider=raider, cultist=cultist, scientist=scientist, old=old).items():
    for s in 'mf': OUT[s + '_' + n] = (lambda f=f, s=s: f(s))
OUT['m_mutant'] = mutant; OUT['hollow'] = hollow; OUT['hollow_brute'] = brute

# ================================================================= hair (light grey, tinted by the game)
HG = '#a5a29d'
def scalp(inf, col=HG, dx=0, dz=0): return ell((-.012 + dx, 0, 1.655 + dz), (.100 + inf, .078 + inf, .090 + inf), 'head', col=col, rough=.6)
def hairline(front=1.700, side=1.640, back=1.555, k=.012):
    """keeps hair above a line running from the forehead over the ears to the nape"""
    def fn(P):
        x = P[:, 0]; z = np.interp(x, [-.09, -.045, -.015, .02, .045, .075, .10], [back, back + .015, side - .025, side, front - .012, front, front + .004]); return P[:, 2] - z
    return Prim(fn, (-.3, -.3, 1.2), (.3, .3, 1.9), 'head', sub=True, k=k)
def strands(amp=.010, n=15, sweep=0., part=None, seed=0):
    def f(P):
        q = P - HC; th = np.arctan2(q[:, 1], q[:, 2] + .06) if part is None else np.arctan2(q[:, 1] - part, q[:, 2] + .06)
        a = th * n + sweep * q[:, 0] * 40 + 5 * noise(P, 11, seed); r = np.abs(np.sin(a)) * (.35 + noise(P, 24, seed + 8)); return -amp * .75 * (r - .4) - amp * 1.1 * (noise(P, A([20, 34, 24.]), seed + 3) - .5)
    return f
def hpaint(root=.55):
    def f(st):
        c = np.clip(st['cur'] * 1.6, -.6, .5); st['col'][:] = st['col'] * (.88 + c)[:, None]
    return f
def hgroup(p, **kw): kw = {**dict(disp=strands(), paint=hpaint(), wear=.18, dirt=0, cav=1.4, tau=.02), **kw}; return group(p, .0055, **kw)
def hair_short(): return [hgroup([scalp(.017), ell((.055, .012, 1.725), (.045, .055, .024), 'head', col=HG, k=.02), ell((-.02, 0, 1.735), (.075, .060, .026), 'head', col=HG, k=.02), hairline()], disp=strands(.010, 13, .8))]
def hair_long():
    w = lambda P: (lambda t: {'head': 1 - t, 'neck': t * .5, 'chest': t * .5})(np.clip((1.56 - P[:, 2]) / .16, 0, 1))
    bk = [loft((-.045, 0, 1.70), (-.085, 0, 1.36), [(0, .060, .085), (.35, .062, .098), (.75, .046, .112), (1, .022, .080)], 'head', wfn=w, col=HG, rough=.45, k=.03)]
    sd = both(lambda n, s: [cap((.035, s * .070, 1.70), (.018, s * .090, 1.57), .024, .023, 'head', col=HG, k=.03, rough=.45), cap((.018, s * .090, 1.57), (.055, s * .098, 1.40), .024, .013, 'head', wfn=w, col=HG, k=.03, rough=.45)])
    fr = both(lambda n, s: cap((.060, s * .012, 1.735), (.070, s * .060, 1.690), .020, .014, 'head', col=HG, k=.02, rough=.45))
    fc = Prim(lambda P: np.maximum(np.maximum(np.abs(P[:, 1]) - .056, P[:, 2] - 1.700), .03 - P[:, 0]), (0, -.1, 1.3), (.2, .1, 1.71), 'head', sub=True, k=.01)
    return [hgroup([scalp(.018)] + fr + [hairline(1.700, 1.60, 1.50)], disp=strands(.010, 13)), hgroup(bk + sd + [fc], disp=lambda P: -.010 * (np.abs(np.sin(np.arctan2(P[:, 1], -P[:, 0] + .03) * 9 + 1.6 * noise(P, 9, 2))) - .4))]
def hair_mohawk():
    cr = [cap((x, 0, z), (x2, 0, z2), .026, .010, 'head', col=HG, k=.045, rough=.6) for x, z, x2, z2 in ((.062, 1.722, .092, 1.762), (.030, 1.738, .045, 1.782), (-.005, 1.744, -.005, 1.790), (-.040, 1.738, -.056, 1.784), (-.072, 1.715, -.105, 1.768), (-.095, 1.680, -.140, 1.718), (-.102, 1.635, -.150, 1.655), (-.095, 1.590, -.135, 1.592))]
    return [group([scalp(.0045, '#8e8b86'), hairline(1.705)], .0055, wear=.5, dirt=0), hgroup(cr, disp=lambda P: -.004 * (np.abs(np.sin(np.arctan2(P[:, 2] - 1.64, P[:, 0]) * 17 + 3 * noise(P, 20, 1))) - .5))]
def hair_bun(): return [hgroup([scalp(.013), hairline(1.705, 1.625, 1.56)], disp=lambda P: -.006 * (np.abs(np.sin(np.arctan2(P[:, 1], P[:, 2] - 1.60) * 13 + noise(P, 8, 1))) - .4)), hgroup([ell((-.115, 0, 1.725), (.046, .052, .046), 'head', col=HG, k=.01, rough=.45), torus((-.088, 0, 1.710), .032, .012, (-1, 0, .5), 'head', col='#7a6a58', k=.004)] + both(lambda n, s: cap((.050, s * .068, 1.67), (.048, s * .078, 1.575), .008, .004, 'head', col=HG, k=.008)), disp=lambda P: -.006 * (np.abs(np.sin(np.arctan2(P[:, 1], P[:, 2] - 1.725) * 3 + (P[:, 0]) * 90)) - .5))]
def beard(len_=1., col=HG):
    p = [ell((.040, 0, 1.560), (.060, .060, .050), 'head', col=col), cap((.076, 0, 1.545), (.082, 0, 1.545 - .035 * len_), .032, .020, 'head', col=col, k=.03)] + both(lambda n, s: [cap((.030, s * .062, 1.60), (.050, s * .045, 1.555), .017, .022, 'head', col=col, k=.02), cap((.094, s * .006, 1.592), (.084, s * .030, 1.574), .0085, .006, 'head', col=col, k=.006)])
    cut = [Prim(lambda P: 1.592 + np.clip((.05 - P[:, 0]) * 1.2, -.03, .06) - P[:, 2] - 0 * P[:, 0], (-.3, -.3, 1.2), (.3, .3, 1.9), 'head', sub=True, k=.004)]
    up = Prim(lambda P: -(P[:, 2] - (1.590 + np.clip((.055 - P[:, 0]) * .9, 0, .06) + .010 * (np.abs(P[:, 1]) < .035) * (P[:, 0] > .07))), (-.3, -.3, 1.54), (.3, .3, 1.9), 'head', sub=True, k=.003)
    lips = ell((.105, 0, 1.573), (.022, .017, .0065), 'head', sub=True, k=.003)
    return hgroup(p + [up, lips], disp=lambda P: -.006 * (np.abs(np.sin(np.arctan2(P[:, 1], P[:, 0]) * 16 + 3 * noise(P, 20, 4))) - .4))
def hair_beard_short(): return hair_short() + [beard()]
def hair_shaved(): return [group([scalp(.0045, '#a5a29c'), hairline(1.700)], .0055, paint=lambda st: st['col'].__imul__((.7 + .6 * noise(st['P'], 120, 2))[:, None]), wear=.3, dirt=0)]

# ================================================================= weapons (prop space: +x muzzle, +z up, origin = right grip)
GM, WD, DK = '#4d5054', '#5e3d22', '#232425'
def _g(p, **kw): return group(p, .0052, **{**dict(wear=.6, dirt=.3, dirt_z=-9, seed=3), **kw})
def B(c, h, col=GM, rd=.004, R=None, metal=.7, rough=.4, **kw): return box(c, h, rd, 'prop', R=R, col=col, metal=metal, rough=rough, k=.002, **kw)
def Y(a, b, r, col=GM, metal=.7, rough=.35, rd=.002, **kw): return cyl(a, b, r, rd, 'prop', col=col, metal=metal, rough=rough, k=.002, **kw)
def w_pistol(): return [_g([B((0, 0, -.012), (.018, .014, .048), WD, .006, rot('y', -14), metal=0, rough=.6), B((.062, 0, .044), (.095, .014, .019)), B((.062, 0, .064), (.095, .010, .004), DK), Y((.15, 0, .046), (.185, 0, .046), .010, DK), B((.05, 0, .014), (.028, .005, .004), DK), B((-.028, 0, .068), (.006, .009, .008), DK)])]
def w_rifle(): return [_g([B((-.012, 0, -.022), (.017, .013, .045), WD, .006, rot('y', -18), metal=0, rough=.6), B((.05, 0, .030), (.115, .017, .028)), B((-.165, 0, .012), (.095, .016, .030), WD, .008, rot('y', -5), metal=0, rough=.55), B((-.262, 0, .000), (.010, .018, .046), DK, metal=0), B((.255, 0, .030), (.105, .020, .023), WD, .008, metal=0, rough=.55),
    Y((.15, 0, .040), (.585, 0, .040), .0095, DK), Y((.545, 0, .040), (.600, 0, .040), .014, DK), B((.52, 0, .060), (.006, .004, .018), DK), B((.085, 0, -.030), (.024, .010, .055), DK, .004, rot('y', 14)), Y((-.01, 0, .082), (.15, 0, .082), .017, DK), B((.02, 0, .066), (.008, .008, .012), DK), B((.11, 0, .066), (.008, .008, .012), DK), B((.23, 0, .030), (.012, .023, .026), '#77705f'), B((.05, -.022, .038), (.014, .012, .006), '#8a8577')])]
def w_heavy(): return [_g([B((-.012, 0, -.022), (.018, .015, .045), DK, .006, rot('y', -18), metal=.2), B((.06, 0, .036), (.150, .034, .044), '#565a55', .008), B((-.150, 0, .022), (.080, .022, .034), '#4a4438', .008, metal=.2), B((-.232, 0, .012), (.012, .026, .056), DK, metal=0), Y((.20, 0, .042), (.56, 0, .042), .034, '#5d5a50'), Y((.52, 0, .042), (.605, 0, .042), .022, DK), Y((.07, -.075, -.052), (.07, .075, -.052), .066, '#4c5140', .4, .5), Y((.07, -.080, -.052), (.07, .080, -.052), .022, DK),
    B((.10, 0, .100), (.060, .008, .007), DK), B((.05, 0, .090), (.006, .007, .016), DK), B((.15, 0, .090), (.006, .007, .016), DK)] + [Y((.24 + i * .055, 0, .042), (.255 + i * .055, 0, .042), .040, DK) for i in range(5)] + [Y((.30, .0, -.040), (.30, 0, .0), .016, WD, 0, .6), Y((.28, .044, .06), (.55, .044, .06), .008, '#8a5a30')])]
def w_blade():
    def bl(P):
        x = P[:, 0]; w = np.interp(x, [.05, .12, .36, .47, .53], [.020, .023, .034, .028, .001]); c = np.interp(x, [.05, .36, .53], [0, .004, .022]); z = P[:, 2] - c; y = np.abs(P[:, 1]); t = np.interp(z / (w + 1e-4), [-1, .4, 1], [.0025, .007, .007])
        return np.maximum.reduce([np.abs(z) - w, y - t, .05 - x, x - .53])
    return [_g([Prim(bl, (.04, -.02, -.05), (.54, .02, .06), 'prop', col='#9a9a96', metal=.8, rough=.3, k=.001), B((.045, 0, 0), (.008, .012, .034), '#6d5a34'), Y((-.075, 0, 0), (.04, 0, 0), .015, '#3a2618', 0, .7, .006), Y((-.085, 0, 0), (-.07, 0, 0), .019, '#6d5a34')] + [Y((x, 0, 0), (x + .008, 0, 0), .0175, '#1f1712', 0, .8) for x in (-.05, -.02, .01)], paint=lambda st: st['col'].__setitem__(st['P'][:, 2] < np.interp(st['P'][:, 0], [.05, .36, .53], [-.012, -.021, 0]) - np.where(st['P'][:, 0] < .06, 9, 0), srgb('#d0cfc8')))]
def w_club():
    nails = [cap((x, 0, 0), (x + .008, math.cos(a) * .058, math.sin(a) * .058), .0045, .003, 'prop', col='#a8a296', metal=.8, rough=.4, k=.001) for x, a in ((.40, .3), (.43, 2.4), (.46, 4.4), (.37, 3.6), (.48, 1.3), (.41, 5.4), (.36, 1.6))]
    return [_g([loft((-.10, 0, 0), (.52, 0, 0), [(0, .018, .018), (.05, .014, .014), (.35, .017, .017), (.8, .033, .033), (1, .030, .030)], 'prop', front=(0, 0, 1), col='#6d4a2a', rough=.7)] + nails + [Y((x, 0, 0), (x + .012, 0, 0), .034, '#6b6760') for x in (.33, .44)] + [Y((x, 0, 0), (x + .014, 0, 0), .0185, '#2b221b', 0, .8) for x in (-.07, -.045, -.02, .005, .03)])]
def flash(kind):
    x = {'w_pistol': .195, 'w_rifle': .605, 'w_heavy': .59}[kind]; z = .042; q = {'w_pistol': .8, 'w_rifle': 1., 'w_heavy': 1.25}[kind]
    p = [cap((x, 0, z), (x + .08 * q, 0, z), .024 * q, .004, 'prop', col='#ffcf70', emi=4, k=.02)] + [cap((x, 0, z), (x + .05 * q, math.cos(a) * .075 * q, z + math.sin(a) * .075 * q), .014, .003, 'prop', col='#ff9a30', emi=3, k=.015) for a in (.5, 1.8, 3.2, 4.4, 5.6)] + [ell((x + .02, 0, z), .026 * q, 'prop', col='#fff0c0', emi=6, k=.01)]
    return [group(p, .005, wear=0, dirt=0)]

# ================================================================= mutations
def _surf_line(M, pts, r, col, emi, bone): return [cap(a, b, r, r * .8, bone, col=col, emi=emi, k=.004) for a, b in zip(pts[:-1], pts[1:])]
def mut_ironhide():
    M = meas('f'); c = '#9a9b9a'; e = []
    for n, s in (('L', 1), ('R', -1)):
        e += pauldron(M, n, c, .086, 3, .9, .3, .036) + [plate(M, 'fa', n, t, t + .22, .026 + .004 * i, _mul(c, 1 - .12 * (i % 2)), (.4, s, .3), .9, .28, .58) for i, t in enumerate((.05, .30, .55, .78))] + [plate(M, 'ua', n, t, t + .24, .026, c, (.3, s, 0), .9, .3, .5) for t in (.48, .74)]
    e += [ell((-.115 - .0 * i, 0, z), (.022, .050 - .006 * i, .028), 'chest', col=c, metal=.9, rough=.3, k=.002) for i, z in enumerate((1.36, 1.30, 1.24))] + both(lambda n, s: [ell((.03, s * .072, 1.585), (.032, .014, .022), 'head', col=c, metal=.9, rough=.28, k=.002), ell((-.01, s * .080, 1.66), (.030, .014, .026), 'head', col=c, metal=.9, rough=.28, k=.002)])
    return [group(e, .0065, wear=.6, dirt=.05, paint=rust_paint(.22, 4))]
def mut_eyes(): return [group(both(lambda n, s: [ell((.0885, s * .031, 1.6385), (.009, .0150, .0095), 'head', col='#d6fff0', emi=3.5, k=.001), cap((.086, s * .044, 1.638), (.070, s * .062, 1.632), .0035, .002, 'head', col='#9fe8d8', emi=1.8, k=.001), cap((.088, s * .032, 1.628), (.084, s * .036, 1.606), .003, .0018, 'head', col='#9fe8d8', emi=1.6, k=.001)]), .0032, wear=0, dirt=0)]
def mut_arc(v=0):
    r = np.random.default_rng(50 + v); e = []; 
    for n, s in (('L', 1), ('R', -1)):
        for j, m in (('ua', 1), ('fa', 2)):
            a, b = limb(j, n, 0), limb(j, n, 1.12 if j == 'fa' else 1); d = _u(b - a); F = frame(d, (1, 0, 0))
            for q in range(m):
                th = r.uniform(0, 6.3); pts = []; 
                for t in np.linspace(.05, 1, 6): th += r.uniform(-1.1, 1.1); rr = (.062 if j == 'ua' else .056) + r.uniform(0, .022); pts.append(a + (b - a) * t + F[:, 1] * math.cos(th) * rr + F[:, 2] * math.sin(th) * rr)
                e += _surf_line(None, pts, .0042, '#9fd0ff', 3.5, j + n)
        H = J['hnd' + n]
        for q in range(2): e += _surf_line(None, [H + r.normal(0, .035, 3) for _ in range(4)], .0032, '#cfe6ff', 3, 'hand' + n)
    for q in range(3):
        th = r.uniform(-1.2, 1.2); pts = []
        for z in np.linspace(1.42, 1.12, 6): th += r.uniform(-.5, .5); pts.append(A([.135 * math.cos(th), .17 * math.sin(th), z + r.uniform(-.02, .02)]))
        e += _surf_line(None, pts, .0042, '#9fd0ff', 3.2, 'chest')
    return [group(e, .0042, wear=0, dirt=0)]
def mut_bone():
    c = '#c9bd9c'; e = [cap((-.105 if z < 1.38 else -.085, 0, z), (-.105 - h, 0, z + .5 * h), .020, .003, 'chest' if z > 1.18 else 'spine', col=c, k=.008) for z, h in ((1.44, .055), (1.385, .075), (1.32, .085), (1.255, .080), (1.19, .070), (1.125, .055), (1.06, .040))]
    for n, s in (('L', 1), ('R', -1)):
        S = J['sho' + n]; d = ARM_DIR(s)
        e += [cap(S + A([x, s * .030, .035]), S + A([x * 1.5, s * (.055 + h * .3), .055 + h]), .020, .003, 'ua' + n, col=c, k=.008) for x, h in ((-.045, .035), (0, .055), (.045, .035))]
        o = _u(A([-.55, s * .5, .1]) - d * (A([-.55, s * .5, .1]) @ d)); e += [cap(limb('fa', n, t) + o * .035, limb('fa', n, t - .10) + o * (.055 + h), .015, .003, 'fa' + n, col=c, k=.008) for t, h in ((.12, .045), (.34, .040), (.56, .032), (.78, .024))]
        e += [cap((.055, s * .060, 1.668), (.030, s * .082, 1.705), .011, .003, 'head', col=c, k=.006), cap((.045, s * .052, 1.560), (.030, s * .078, 1.545), .010, .003, 'head', col=c, k=.006)]
    return [group(e, .006, wear=.5, dirt=.1, dirt_z=9, cav=1.6)]
def mut_sunskin():
    r = np.random.default_rng(9); e = []; col = '#ffb52e'
    def branch(p, d, F, L, rad, bone, n0, off, dep=0):
        pts = [p]
        # walks along limb surface in (t, angle)
    for n, s in (('L', 1), ('R', -1)):
        for j, t1 in (('ua', 1.), ('fa', 1.25)):
            a, b = limb(j, n, 0), limb(j, n, 1); d = _u(b - a); F = frame(d, (1, 0, 0)); R0 = .056 if j == 'ua' else .050
            def pt(t, th): rr = R0 - (.012 * t if j == 'fa' else .004 * t); return a + (b - a) * t + (F[:, 1] * math.cos(th) + F[:, 2] * math.sin(th)) * rr
            for q in range(3):
                th = q * 2.09 + r.uniform(-.4, .4); pts = [pt(0, th)]
                for t in np.linspace(.15, t1, 7):
                    th += r.uniform(-.45, .45); pts.append(pt(t, th))
                    if r.random() < .5: e += _surf_line(None, [pt(t, th), pt(t + .08, th + .45), pt(t + .16, th + .6)], .0030, col, 1.8, j + n)
                e += _surf_line(None, pts, .0042, col, 2.2, j + n if t1 <= 1 else j + n)
        e += _surf_line(None, [(.03, s * .055, 1.47), (.045, s * .056, 1.53), (.060, s * .052, 1.58), (.076, s * .048, 1.61), (.066, s * .060, 1.65)], .0036, col, 2.2, 'head') + _surf_line(None, [(.060, s * .052, 1.58), (.030, s * .070, 1.60), (.0, s * .078, 1.57)], .003, col, 1.8, 'head') + _surf_line(None, [(.080, s * .020, 1.695), (.068, s * .035, 1.72), (.03, s * .05, 1.742)], .003, col, 1.8, 'head')
        e += _surf_line(None, [(.118, s * .015, 1.40), (.128, s * .045, 1.34), (.130, s * .07, 1.27), (.122, s * .09, 1.20)], .0045, col, 2, 'chest') + _surf_line(None, [(-.112, s * .02, 1.40), (-.122, s * .06, 1.33), (-.120, s * .07, 1.24), (-.110, s * .05, 1.15)], .0045, col, 2, 'chest')
    return [group(e, .0042, wear=0, dirt=0)]
def mut_gills():
    c = '#3f7f78'; e = []
    for n, s in (('L', 1), ('R', -1)):
        for i in range(4): x = .030 - i * .018; e += [cap((x, s * .058, 1.555 - i * .012), (x - .030, s * (.082 + .006 * i), 1.535 - i * .014), .012, .005, 'neck', col=c if i % 2 else '#6db0a0', rough=.3, k=.003)]
        for i in range(4): a = i * .42 - .3; e += [cap((.0, s * .078, 1.60), (-.045 - .035 * math.cos(a), s * (.105), 1.60 + .075 * math.sin(a) + .015), .009, .004, 'head', col='#59a090' if i % 2 else c, rough=.3, k=.014)]
        d = ARM_DIR(s); o = _u(A([-.6, s * .45, .1]) - d * (A([-.6, s * .45, .1]) @ d))
        for i in range(6): t = .12 + i * .13; e += [cap(limb('fa', n, t) + o * .03, limb('fa', n, t - .13) + o * (.110 - .008 * i), .010, .004, 'fa' + n, col=c if i % 2 else '#6db0a0', rough=.3, k=.014)]
    return [group(e, .0052, wear=.4, dirt=0, cav=1.4)]
def mut_choir():
    r = np.random.default_rng(4); e = []; c = '#3b2e3e'
    for i in range(11):
        th = i / 11 * 6.283 + .28; p = A([-.012 + .092 * math.cos(th), .076 * math.sin(th), 1.700]); h = r.uniform(.055, .085) * (1.15 if abs(math.cos(th)) < .6 else .95); o = A([math.cos(th), math.sin(th), 0])
        m = p + o * .030 + A([0, 0, h * .45]); t = p + o * .020 + A([0, 0, h]); e += [cap(p, m, .015, .010, 'head', col=c, rough=.35, k=.012), cap(m, t, .010, .0025, 'head', col=c, rough=.35, k=.006)]
        if i % 2: e += [ell(m + o * .008, .0065, 'head', col='#c04a7a', emi=1.6, k=.001)]
    e += [cap((-.10, 0, 1.68), (-.095, 0, 1.52), .016, .012, 'head', col=c, k=.015), cap((-.095, 0, 1.52), (-.11, 0, 1.36), .013, .010, 'chest', col=c, k=.015)] + both(lambda n, s: [cap((-.09, s * .02, 1.56), (-.095, s * .10, 1.42), .012, .005, 'chest', col=c, k=.012), cap((.066, s * .060, 1.70), (.058, s * .066, 1.63), .009, .003, 'head', col=c, k=.01)])
    return [group(e, .0052, disp=lambda P: .004 * (noise(P, 60, 2) - .5), wear=.5, dirt=0)]
HAIR = {f.__name__: f for f in (hair_short, hair_long, hair_mohawk, hair_bun, hair_beard_short, hair_shaved)}
WEAP = {'w_pistol': (w_pistol, 'short'), 'w_rifle': (w_rifle, 'long'), 'w_heavy': (w_heavy, 'long'), 'w_blade': (w_blade, 'blade'), 'w_club': (w_club, 'club')}
MUTS = {f.__name__: f for f in (mut_ironhide, mut_eyes, mut_arc, mut_bone, mut_sunskin, mut_gills, mut_choir)}
