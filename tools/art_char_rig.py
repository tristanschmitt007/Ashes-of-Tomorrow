"""Humanoid skeleton, IK and animation poses (26 frames) shared by bodies and layers."""
from art_char_lib import *

SHO, HIPY, KNEE, ANK = .175, .092, .485, .085
UA, FA, HA = .28, .245, .075
ARM_DIR = lambda s: _u(A([0, s * math.sin(math.radians(38)), -math.cos(math.radians(38))]))
def _u(v): return v / np.linalg.norm(v)
REST = {'pelvis': (0, 0, .94), 'spine': (0, 0, 1.04), 'chest': (0, 0, 1.18), 'neck': (-.01, 0, 1.45), 'head': (.0, 0, 1.53), 'prop': (0, 0, 0)}
J = {}
for n, s in (('L', 1), ('R', -1)):
    sh = A([-.005, s * SHO, 1.39]); d = ARM_DIR(s)
    J['sho' + n], J['elb' + n], J['wri' + n], J['hnd' + n] = sh, sh + d * UA, sh + d * (UA + FA), sh + d * (UA + FA + HA)
    J['hip' + n], J['kne' + n], J['ank' + n] = A([0, s * HIPY, .90]), A([.012, s * (HIPY + .004), KNEE]), A([-.012, s * (HIPY + .008), ANK])
    REST.update({'ua' + n: sh, 'fa' + n: J['elb' + n], 'hand' + n: J['wri' + n], 'th' + n: J['hip' + n], 'sh' + n: J['kne' + n], 'ft' + n: J['ank' + n], 'toe' + n: J['ank' + n] + A([.105, 0, -.06])})
BONES = list(REST)
TH, SH = np.linalg.norm(J['kneL'] - J['hipL']), np.linalg.norm(J['ankL'] - J['kneL'])

def ik(a, t, l1, l2, pole):
    d = t - a; L = np.linalg.norm(d); L2 = min(max(L, abs(l1 - l2) + .01), (l1 + l2) * .998); u = d / (L + 1e-9)
    p = pole - u * (pole @ u); p = p / (np.linalg.norm(p) + 1e-9)
    x = (l1 * l1 - l2 * l2 + L2 * L2) / (2 * L2); h = math.sqrt(max(l1 * l1 - x * x, 0))
    m = a + u * x + p * h; return m, a + u * L2

BASE = dict(root=(0, 0, 0), hip=(0, 0, 0), sp=(0, 0, 0), hd=(0, 0, 0), hr=(.17, -.215, .93), hl=(.31, .10, .955), hw=0.,
            fr=(-.05, -.115, ANK, -12, 0), fl=(.06, .115, ANK, 12, 0), wd=(.80, .12, -.55), cd=(.72, -.05, .5), rd=None, kp=0., er=(-.55, -.45, -.8), el=(-.25, .75, -.8), flash=0., sw=0.)

def solve(p):
    p = {**BASE, **p}; O = {}; r = A(p['root'], float)
    Rp = euler(*p['hip']); Op = A(REST['pelvis']) + r; O['pelvis'] = (Rp, Op)
    y, pi, ro = p['sp']; Rs = Rp @ euler(y * .4, pi * .45, ro * .5); Rc = Rs @ euler(y * .6, pi * .55, ro * .5)
    Os = Op + Rp @ (A(REST['spine']) - REST['pelvis']); O['spine'] = (Rs, Os)
    Oc = Os + Rs @ (A(REST['chest']) - REST['spine']); O['chest'] = (Rc, Oc)
    y, pi, ro = p['hd']; Rn = Rc @ euler(y * .4, pi * .4, ro * .4); Rh = Rn @ euler(y * .6, pi * .6, ro * .6)
    On = Oc + Rc @ (A(REST['neck']) - REST['chest']); O['neck'] = (Rn, On); O['head'] = (Rh, On + Rn @ (A(REST['head']) - REST['neck']))
    hands = {}
    for n, s, tg, el in (('L', 1, p['hl'], p['el']), ('R', -1, p['hr'], p['er'])):
        S = Oc + Rc @ (J['sho' + n] - A([0, s * p['sw'], p['sw'] * .3]) - REST['chest']); T = A(tg, float); w = p['hw']
        T = w * T + (1 - w) * (Oc + Rc @ (T - REST['chest'])); T[2] = max(T[2], .05)
        pole = Rc @ A(el, float); E_, H = ik(S, T, UA, FA + HA, pole)
        d0 = ARM_DIR(s); f0 = frame(d0, (1, 0, 0)); out = lambda d: np.cross(d, pole) * s
        # keep the inside of the elbow facing the bend
        def bendframe(d): 
            v = -(pole - d * (pole @ d)); return frame(d, v)
        Ru = bendframe((E_ - S) / UA) @ f0.T; Rf = bendframe((H - E_) / (FA + HA)) @ f0.T
        O['ua' + n] = (Ru, S); O['fa' + n] = (Rf, E_); Wp = E_ + Rf @ (J['wri' + n] - J['elb' + n]); O['hand' + n] = (Rf, Wp); hands[n] = H
    for n, s, f in (('L', 1, p['fl']), ('R', -1, p['fr'])):
        Hj = Op + Rp @ (J['hip' + n] - REST['pelvis']); T = A(f[:3], float)
        Rf = euler(f[3], f[4]); k = p['kp']; pole = (1 - k) * (euler(f[3] * .7) @ A([1, 0, 0.])) + k * A([.25, s * .35, 1.])
        K, An = ik(Hj, T, TH, SH, pole)
        t0 = frame(J['kne' + n] - J['hip' + n], (1, 0, 0)); s0 = frame(J['ank' + n] - J['kne' + n], (1, 0, 0))
        O['th' + n] = (frame(K - Hj, pole) @ t0.T, Hj); O['sh' + n] = (frame(An - K, pole) @ s0.T, K)
        O['ft' + n] = (Rf, An); tp = REST['toe' + n] - J['ank' + n]
        lift = f[5] if len(f) > 5 else 0
        O['toe' + n] = (euler(f[3], f[4] - lift), An + Rf @ tp)
    O['_hands'] = hands; O['_p'] = p
    return O

def prop_frame(O, kind):
    """World frame of a held weapon: x = barrel/blade direction, z = up."""
    p = O['_p']; h = O['_hands']; H = h['R']
    if kind == 'long': d = A(p['rd'], float) if p['rd'] is not None else h['L'] + A([0, 0, .02]) - H
    elif kind == 'club': d = A(p['cd'], float)
    else: d = A(p['wd'], float)
    F = frame(d, (0, 0, 1.))
    if kind == 'blade': F = F @ rot('x', 38)   # tilt so the flat of the blade is seen
    return F, H
    
def _foot(ph, s, S=.29):
    """walk foot: ph 0 = heel strike, .6 = toe off"""
    ph %= 1; heel, ball = A([-.05, 0, -ANK]), A([.105, 0, -ANK])
    if ph < .6:
        x = S - ph / .6 * 2 * S; pit = 0; lift = 0; piv = heel
        if ph < .12: pit = -20 * (1 - ph / .12)
        elif ph > .36: pit = 38 * ((ph - .36) / .24) ** 1.3; piv = ball; lift = pit
        R = euler(0, pit); a = A([x, 0, ANK]) + A([piv[0], 0, piv[2]]) - R @ piv
    else:
        t = (ph - .6) / .4; e = t * t * (3 - 2 * t); pit = 38 + 14 * math.sin(math.pi * min(t * 1.6, 1)) - (58) * e; lift = 25 * (1 - t)
        a = A([-S + .06 + (2 * S - .06) * e, 0, ANK + .065 * (1 - t) + .085 * math.sin(math.pi * t)])
    return (a[0], s * (.075 + .01), a[2], s * 7, pit, lift)

def poses():
    P = []
    for i in range(4):
        b = [0, .6, 1, .5][i]; q = [0, .7, .4, -.4][i]
        P.append(dict(root=(0, .006 * q, -.022 + .003 * b), hip=(-7, 0, 1.0), sp=(-5, 3 - 1.4 * b, -1), hd=(10, 1 + 1.2 * b, 0),
                      hr=(.17, -.215, .93 + .009 * b), hl=(.31, .10, .955 + .009 * b)))
    for i in range(8):
        t = i / 8; c = math.cos(2 * math.pi * t); s = math.sin(2 * math.pi * t); c2 = math.cos(4 * math.pi * (t - .05))
        # t=0: right heel strike, left arm forward
        P.append(dict(root=(.012, .020 * -math.sin(2 * math.pi * (t + .02)), -.036 - .019 * c2), hip=(7 * c, 4, -3.2 * s), sp=(-13 * c, 5, 3.5 * s), hd=(6 * c, -4 + 1.2 * c2, 0),
                      hr=(.13 - .13 * c, -.235, .935 + .02 * abs(c)), hl=(.25 + .11 * c, .13, .95 + .015 * c), fr=_foot(t, -1), fl=_foot(t + .5, 1)))
    st = dict(fr=(-.20, -.13, ANK, -28, 0), fl=(.20, .12, ANK, 8, 0))
    P += [dict(st, root=(-.07, -.02, -.07), hip=(-22, 2, 0), sp=(-34, -2, -3), hd=(46, 0, 0), hr=(-.10, -.40, 1.36), hl=(.28, .13, 1.22), er=(-.3, -.8, -.5), wd=(-.10, -.7, .06), cd=(-.10, -.7, .06), rd=(.62, .25, .5)),
          dict(st, root=(.03, 0, -.08), hip=(2, 7, 0), sp=(4, 6, 0), hd=(0, -6, 0), hr=(.40, -.27, 1.36), hl=(.16, .26, 1.18), er=(-.3, -.8, -.5), wd=(.45, -.8, .0), cd=(.45, -.8, .0), rd=(.1, .85, .35), fr=(-.18, -.13, ANK + .02, -20, 14, 14)),
          dict(st, root=(.13, .01, -.10), hip=(20, 9, 0), sp=(24, 10, 2), hd=(-34, -10, 0), hr=(.47, -.03, 1.20), hl=(.0, .31, 1.10), wd=(.93, .25, -.12), cd=(.72, -.05, -.42), rd=(-.05, .85, .3), fr=(-.18, -.13, ANK + .05, -10, 30, 30), fl=(.24, .12, ANK, 8, 0)),
          dict(st, root=(.07, .01, -.07), hip=(12, 6, 0), sp=(18, 9, 2), hd=(-24, -8, 0), hr=(.33, .07, 1.02), hl=(.10, .28, 1.05), wd=(.6, .6, -.45), cd=(.6, .6, -.35), rd=(.3, .85, .1), fr=(-.17, -.13, ANK + .02, -14, 14, 14), fl=(.21, .12, ANK, 8, 0))]
    ai = dict(root=(-.01, 0, -.045), hip=(-20, 2, 0), sp=(-10, 3, 0), hd=(24, 5, -4), hw=1., hr=(.30, -.10, 1.345), hl=(.51, .03, 1.315), er=(-.1, -.7, -.7), el=(0, .35, -1), wd=(1, .03, .02), cd=(.8, .1, -.2),
              fr=(-.17, -.13, ANK, -30, 0), fl=(.17, .11, ANK, 5, 0))
    P += [ai, dict(ai, root=(-.035, 0, -.05), sp=(-13, -3, 0), hd=(24, 4, -4), hr=(.215, -.10, 1.325), hl=(.445, .03, 1.300), wd=(1, .03, .03), flash=1.), dict(ai, root=(-.02, 0, -.045), sp=(-11, 1, 0), hr=(.285, -.10, 1.35), hl=(.495, .03, 1.32), wd=(1, .03, .04))]
    P += [dict(root=(-.09, .02, -.06), hip=(8, -7, 3), sp=(16, -14, 6), hd=(-10, -14, 6), hr=(.20, -.34, 1.10), hl=(.26, .24, 1.12), fr=(-.24, -.13, ANK, -20, 0), fl=(.10, .12, ANK, 10, -8), wd=(.7, -.5, .2), cd=(.6, -.5, .4)),
          dict(root=(-.05, .01, -.09), hip=(2, 6, 2), sp=(8, 16, 3), hd=(-6, 10, 4), hr=(.20, -.22, .98), hl=(.24, .05, 1.10), fr=(-.20, -.13, ANK, -20, 0), fl=(.08, .12, ANK, 10, 0), wd=(.75, -.1, -.4), cd=(.7, -.2, .3))]
    P += [dict(root=(-.10, .01, -.13), hip=(6, -8, 3), sp=(10, -12, 5), hd=(-6, 12, 5), hr=(.18, -.36, 1.06), hl=(.24, .26, 1.10), fr=(-.14, -.14, ANK, -20, 0), fl=(.12, .13, ANK, 12, 0), wd=(.6, -.6, .1), cd=(.5, -.6, .3)),
          dict(root=(-.20, .0, -.44), hip=(8, -30, 5), sp=(8, -8, 6), hd=(-4, 22, 5), hr=(.12, -.42, 1.12), hl=(.18, .36, 1.16), fr=(.04, -.15, ANK, -22, 0), fl=(.22, .14, ANK, 14, -8), wd=(.4, -.8, .1), cd=(.3, -.8, .3)),
          dict(root=(-.16, .0, -.70), hip=(8, -58, 4), sp=(4, -10, 5), hd=(0, 26, 4), hr=(.05, -.46, 1.22), hl=(.10, .44, 1.28), fr=(.34, -.17, ANK + .01, -26, -14), fl=(.50, .16, ANK + .03, 18, -25), kp=.35, wd=(.1, -.9, .05), cd=(.1, -.9, .1)),
          dict(root=(-.07, .0, -.805), hip=(6, -84, 2), sp=(2, -6, 3), hd=(4, 14, 4), hw=1., hr=(-.34, -.50, .16), hl=(-.18, .50, .22), fr=(.56, -.20, .10, -34, -50), fl=(.74, .15, .12, 28, -62), kp=.8, er=(0, -1, .1), el=(0, 1, .1), wd=(-.15, -.6, -.1), cd=(.45, -.4, -.05), rd=(.5, -.35, 0)),
          dict(root=(-.05, .0, -.815), hip=(6, -90, 0), sp=(2, 1, 3), hd=(26, 2, 6), hw=1., hr=(-.30, -.52, .06), hl=(-.02, .44, .06), fr=(.50, -.24, .08, -50, -62), fl=(.76, .14, .07, 40, -68), kp=.75, er=(0, -1, .1), el=(-.2, 1, .1), wd=(.55, -.35, 0), cd=(.6, -.3, 0), rd=(.6, -.3, 0))]
    assert len(P) == 26; return P

def dir_rot(k): return rot('z', -45 * k)
