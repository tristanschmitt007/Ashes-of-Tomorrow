"""Nature, debris, holes in the ground, laboratory, banners, monuments, big doors."""
from art_env_lib import *
from art_env_lib import _mats
from art_env_props_a import OL, GR, TE, YE, RE, CR, DK, UP, crt
from art_env_props_b import art, pilfont, STEN, wheel, stones_ring, bag, flange
from PIL import ImageDraw
pi = math.pi; cos, sin = math.cos, math.sin
ROCK = '#726a5e'
def stone(c=ROCK, sc=4): return matte(c, .45, sc, bump=.9, edge=.45, dirt=.55, stains=.35, bd=.03)

# ------------------------------------------------ debris
def heap(S, n, R, H, kinds, ry=1., smin=.05, smax=.18):
    """irregular mound: chunks sit on a cone-like surface, big ones low"""
    c = S.rock(0, 0, 0, R*.85, R*.85*ry, H*.85, stone('#5c5347', 6), 4, .35, flat=0.)
    for i in range(n):
        a = S.r.uniform(0, 2*pi); q = math.sqrt(S.r.random()); z = H*max(0, 1-q**1.4)*S.r.uniform(.75, 1.0); s = smin+(smax-smin)*S.r.random()**2; x, y = cos(a)*q*R, sin(a)*q*R*ry
        S.r.choice(kinds)(S, x, y, z, s)
def k_conc(S, x, y, z, s): S.rock(x, y, z+s*.2, s, s*S.r.uniform(.6, 1), s*S.r.uniform(.5, .9), stone(S.r.choice(('#85806f', '#77736a', '#8f8a7c')), 8), 2, .12)
def k_slab(S, x, y, z, s): S.box(x, y, z+.05, s*2.6, s*1.9, s*.5, stone(S.r.choice(('#85806f', '#77736a')), 8), rot=(S.r.uniform(-.6, .6), S.r.uniform(-.6, .6), S.r.uniform(0, 3)), jit=s*.22, bevel=.012, cen=True)
def k_brick(S, x, y, z, s): S.box(x, y, z+.04, .2, .1, .07, matte(S.r.choice(('#7a4836', '#6b3f31', '#8a5a44')), .3, 12), rot=(S.r.uniform(-.7, .7), S.r.uniform(-.7, .7), S.r.uniform(0, 3)), jit=.008, cen=True)
def k_rebar(S, x, y, z, s): a = S.r.uniform(0, 6.3); S.pipe([(x, y, z), (x+cos(a)*.1, y+sin(a)*.1, z+.2), (x+cos(a+.5)*.25, y+sin(a+.5)*.25, z+S.r.uniform(.25, .45))], .009, rust(), .08, 6)
def k_plank(S, x, y, z, s): S.box(x, y, z+.06, S.r.uniform(.4, .8), .1, .03, wood(S.r.choice(('#6a4e35', '#5c4630')), .4), rot=(S.r.uniform(-.3, .3), S.r.uniform(-.5, .5), S.r.uniform(0, 3)), jit=.01, cen=True)
def k_sheet(S, x, y, z, s): i = len(S.o); S.corr(0, 0, -.15, s*3, .35, S.r.choice((rust(), metal('#5d6a5c', .6), metal('#7a3526', .55)))); S.group(i, (x, y, z+.1), (S.r.uniform(.6, 1.5), S.r.uniform(-.4, .4), S.r.uniform(0, 6)))
def k_pipe(S, x, y, z, s): S.cyl(x, y, z+.06, S.r.uniform(.025, .05), S.r.uniform(.3, .7), S.r.choice((rust(), metal(GR, .5))), 'x', seg=12, rot=(0, S.r.uniform(-.5, .5), S.r.uniform(0, 3)))
def k_gear(S, x, y, z, s):
    i = len(S.o); m = S.r.choice((rust(), steel())); r = S.r.uniform(.07, .14); S.cyl(0, 0, 0, r, .035, m, seg=20, cen=True); S.cyl(0, 0, 0, r*.4, .06, m, seg=12, cen=True); [S.box(cos(a)*r, sin(a)*r, 0, .035, .03, .03, m, rot=(0, 0, a), bevel=.003, cen=True) for a in np.arange(0, 6.28, .52)]; S.group(i, (x, y, z+.05), (S.r.uniform(-1, 1), S.r.uniform(-1, 1), 0))
def k_can(S, x, y, z, s): S.cyl(x, y, z+.05, .04, .11, metal(S.r.choice((RE, YE, TE, '#7a7668')), .5), 'x', seg=14, rot=(0, S.r.uniform(-.6, .6), S.r.uniform(0, 3)))
@prop(1, 1, rot=False)
def rubble_pile(S): heap(S, 70, .42, .3, [k_conc, k_conc, k_slab, k_brick, k_brick, k_rebar], 1., .03, .11)
@prop(2, 2, rot=False)
def rubble_large(S):
    heap(S, 170, .9, .75, [k_conc, k_conc, k_slab, k_slab, k_brick, k_brick, k_rebar, k_plank], 1., .05, .2)
    S.box(.1, -.1, .75, 1.1, .7, .12, stone('#85806f', 8), rot=(.5, .35, .5), jit=.05, cen=True); [S.pipe([(.5+.1*i, -.1+.12*i, .85), (.7+.12*i, .1*i, .95+.08*i), (.85+.1*i, .05+.1*i, .85)], .01, rust(), .05, 6) for i in range(4)]; S.box(-.45, .2, .7, .14, .14, 1.1, stone('#7c786c', 8), rot=(.3, -.7, 0), jit=.02, cen=True)
@prop(2, 1)
def scrap_pile(S):
    heap(S, 75, .82, .42, [k_sheet, k_pipe, k_pipe, k_gear, k_can, k_can, k_plank, k_rebar, k_conc], .5, .06, .13); wheel(S, .55, -.3, .14, .24, .15); S.o[-1]; S.box(-.4, -.12, .3, .42, .34, .3, metal('#8f8a76', .5), rot=(.35, .3, .4), dent=.02, cen=True); torus(S, -.05, .02, .52, .2, .055, matte('#24221f', .4, dirt=.6), 'z', rot=(.4, .3, 0))
@prop(1, 1, rot=False)
def bone_pile(S):
    m = matte('#a39a80', .3, 9, stains=.5, dirt=.5, edge=.3); r = S.r
    for i in range(34):
        a, q = r.uniform(0, 6.3), math.sqrt(r.random())*.33; x, y, z = cos(a)*q, sin(a)*q, .03+.15*(1-q/.33)*r.random(); b, L, t = r.uniform(0, 6.3), r.uniform(.07, .19), r.uniform(-.35, .35); d = Vector((cos(b)*cos(t), sin(b)*cos(t), sin(t)))*L; p = Vector((x, y, z)); k = r.uniform(.009, .015)
        S.limb([p-d, p-d*.8, p-d*.4, p+d*.4, p+d*.8, p+d], [k*1.3, k*1.7, k, k, k*1.7, k*1.2], m, 7, .2)
    for i in range(7): x, y = r.uniform(-.2, .2), r.uniform(-.15, .2); torus(S, x, y, .1, .09, .007, m, 'x', 20, 6, (0, 0, r.uniform(-.6, .6)), 0, .6)
    for x, y, z, a in ((-.13, -.17, .16, -.5), (.16, -.06, .23, .7), (.02, .15, .2, 0)):
        i = len(S.o); S.rock(0, 0, 0, .085, .1, .085, m, 3, .06, False); S.box(0, -.075, -.07, .09, .075, .07, m, bevel=.02, taper=1.2, cen=True); k = matte('#191510', dirt=0); [S.rock(s*.034, -.088, -.012, .022, .02, .024, k, 2, 0, False) for s in (-1, 1)]; S.rock(0, -.1, -.045, .01, .015, .014, k, 1, 0, False); S.box(0, -.116, -.092, .06, .006, .018, matte('#6d654f'), bevel=0, cen=True); S.group(i, (x, y, z), (.25, .1, a))
@prop(2, 1)
def corpse_bag(S):
    m = matte('#33352e', .3, 6, rough=.45, spec=.5, dirt=.4, edge=.3, stains=.3)
    def sec(t):
        x = -.88+1.76*t; w = .29*(sin(pi*min(1, max(0, t*.93+.05)))**.42); h = .115+.06*math.exp(-((t-.12)/.07)**2)+.06*math.exp(-((t-.36)/.15)**2)+.05*math.exp(-((t-.93)/.05)**2)-.02*math.exp(-((t-.21)/.04)**2)
        return [(x, w*cos(a)*(1 if t > .01 else 1), max(.0, h+h*1.1*sin(a)*(1+.10*mnoise.noise((x*9, cos(a)*3, 1))))+.012*mnoise.noise((x*16, a*3, 5))+.005) for a in np.arange(0, 2*pi, 2*pi/30)]
    loft(S, [sec(t) for t in np.linspace(0, 1, 46)], m, ang=2.); z = [(-.8+.05*i, .015*sin(i), max(p[2] for p in sec((.08+.05*i)/1.76))+.004) for i in range(32)]; S.pipe(z, .009, steel('#8a8778'), 0, 5)
    for x in (-.4, .35): S.grid(lambda u, v: (x-.03+.06*u, *(lambda p: (p[1]*1.03, p[2]*1.03+.004))(min(sec((x+.88)/1.76)[2:14], key=lambda p: abs(p[1]-(v-.5)*.5)))), 1, 10, matte('#59492f'))
    S.box(.84, -.14, .14, .1, .006, .06, matte('#b3a987', dirt=.1), rot=(.8, 0, .3)); [S.cyl(x, s*.3, .13, .02, .1, matte('#59492f'), 'x', seg=8) for x in (-.5, .3) for s in (-1, 1)]
@prop(1, 1)
def grave_marker(S):
    S.rock(0, .0, 0, .36, .46, .17, stone('#55483a', 6), 4, .3, False, flat=0.); w = wood('#5d4833', .3, gray=.3); S.box(0, .36, 0, .09, .05, 1.0, w, rot=(-.06, .05, 0), jit=.01); S.box(.01, .325, .68, .5, .04, .08, w, rot=(0, .09, 0), jit=.01); S.pipe([(-.05, .3, .69), (.06, .29, .76), (.06, .39, .7), (-.05, .4, .75), (-.05, .3, .77), (.06, .3, .68)], .008, matte('#8a7a58'), 0, 6)
    S.lathe(0, .35, .96, [(.15, 0), (.14, .06), (.1, .12), (.04, .15), (0, .153), (0, .14), (.09, .11), (.13, .05), (.14, 0)], metal(OL, .5), rot=(.15, .2, 0)); [S.rock(cos(a)*.38, sin(a)*.46, .04, .07, .06, .06, stone(), 2) for a in np.arange(.2, 6.2, .62)]; S.cyl(.1, -.2, .1, .035, .1, metal('#7a7668', .6), seg=12)
@prop(1, 1, rot=False)
def tank_trap(S):
    m = rust(.05); q = .07
    for ax in (Vector((1, 1, 1)), Vector((-1, .35, .95)), Vector((.3, -1, .95))):
        R = ax.to_track_quat('Z', 'Y').to_euler()
        for o, s in (((0, 0), (.018, .15)), ((-.075, 0), None), ((.075, 0), None)):
            i = len(S.o); S.box(0, 0, 0, .15 if s else .02, .02 if s else .13, 1.35, m, bevel=.004, cen=True); S.o[-1].location.x = 0; S.o[-1].matrix_world = Matrix.Translation((0, 0, .5))@R.to_matrix().to_4x4()@Matrix.Translation((0, 0, 0) if s else (o[0], 0, 0))
    S.rock(0, 0, .5, .12, .12, .12, m, 2, .1)

# ------------------------------------------------ nature
class Tree:
    def __init__(s, S): s.S, s.V, s.F, s.tips = S, [], [], []
    def limb(s, P, R, seg=7):
        up = None; b = len(s.V); P = [Vector(p) for p in P]
        for i, p in enumerate(P):
            t = (P[min(i+1, len(P)-1)]-P[max(i-1, 0)]).normalized(); up = t.orthogonal() if up is None else up; up = (up-t*up.dot(t)).normalized(); sd = t.cross(up)
            for k in range(seg): a = k/seg*2*pi; q = up*cos(a)+sd*sin(a); s.V.append(p+q*R[i]*(1+.22*mnoise.noise((p+q*R[i])*7)))
        for i in range(len(P)-1):
            for k in range(seg): j = (k+1) % seg; s.F.append((b+i*seg+k, b+i*seg+j, b+(i+1)*seg+j, b+(i+1)*seg+k))
    def grow(s, p, d, L, r, dep, bend=.3, up=.05, n=8, kids=(2, 4), broken=.25):
        P, R = [Vector(p)], [r]; d = Vector(d).normalized(); q = s.S.r
        for i in range(n):
            d = (d+Vector([q.gauss(0, bend*.4) for _ in range(3)])+Vector((0, 0, up))).normalized(); P.append(P[-1]+d*L/n); R.append(max(.0065, r*(1-.72*(i+1)/n)))
        s.limb(P, R, 10 if r > .06 else 6 if r > .015 else 4); s.tips.append((P[-1], d, dep))
        if dep <= 0: return
        for k in range(q.randint(*kids)):
            i = q.randint(max(2, n//3), n); a = q.uniform(0, 6.3); o = d.orthogonal(); o.rotate(Matrix.Rotation(a, 3, d)); s.grow(P[i], d*q.uniform(.4, .9)+o*q.uniform(.6, 1), L*q.uniform(.42, .7), R[i]*q.uniform(.55, .8), dep-1, bend, up, max(4, n-1), kids, broken)
    def done(s, m): return s.S.mesh(s.V, s.F, m, smooth=True)
def bark(c='#7a6a59'): return matte(c, .55, 10, bump=1., edge=.3, dirt=.3, bd=.03, stain='#2b221b', stains=.6)
def roots(S, T, r, n=6):
    for i in range(n): a = i/n*6.28+S.r.uniform(-.3, .3); L = S.r.uniform(.25, .45); T.limb([(cos(a)*r*.4, sin(a)*r*.4, .28), (cos(a)*r*1.1, sin(a)*r*1.1, .1), (cos(a)*L*.8, sin(a)*L*.8, .03), (cos(a)*L*1.1, sin(a)*L*1.1, -.03)], [r*.6, r*.5, r*.3, r*.1], 7)
@prop(1, 1, rot=False)
def tree_dead(S):
    S.r.seed(12); T = Tree(S); roots(S, T, .17); q = S.r
    P = [(0, 0, 0), (.02, .02, .5), (-.05, .04, 1.1), (.06, -.02, 1.8), (.03, .05, 2.5), (.14, 0, 3.2), (.1, .1, 4.0), (.2, .05, 4.7)]; R = [.2, .155, .14, .125, .105, .08, .05, .015]; T.limb(P, R, 12)
    for z, a, L in ((1.5, .4, 1.3), (1.9, 3.0, 1.6), (2.3, 1.6, 1.5), (2.6, 5.0, 1.5), (3.0, 3.9, 1.3), (3.3, .6, 1.25), (3.7, 2.4, 1.), (4.1, 5.4, .8)): i = min(6, int(z/.62)); p = Vector(P[i]).lerp(Vector(P[i+1]), .5); p.z = z; T.grow(p, (cos(a), sin(a), .55), L, .06*(1.25-z*.14), 3, .45, .05, 7, (2, 3))
    T.done(bark())
@prop(1, 1, rot=False)
def tree_dead_b(S):
    S.r.seed(5); T = Tree(S); roots(S, T, .24, 7); P = [(0, 0, 0), (0, .03, .5), (.08, 0, 1.0), (.1, .05, 1.5)]; T.limb(P, [.3, .22, .2, .19], 14)
    T.limb([(.1, .05, 1.4), (.35, .1, 2.0), (.5, 0, 2.7), (.8, .05, 3.3), (.95, .1, 3.9)], [.15, .12, .1, .07, .02], 11); T.limb([(.08, .05, 1.4), (-.15, 0, 2.0), (-.2, .1, 2.5), (-.3, .12, 2.9)], [.16, .14, .12, .10], 11)
    for p, a, L, r in (((.5, 0, 2.7), .2, 1.2, .05), ((.35, .1, 2.0), 5.2, 1.1, .05), ((.8, .05, 3.3), 2.2, 1.1, .045), ((-.2, .1, 2.5), 2.8, 1.5, .06), ((-.15, 0, 2.), 4.2, 1.1, .05), ((-.28, .12, 2.8), 1.2, 1., .04), ((.9, .1, 3.7), 5.4, .8, .03)): T.grow(p, (cos(a), sin(a), .5), L, r, 3, .5, .04, 7, (2, 3))
    for i in range(6): T.limb([(-.3+.03*i-.07, .12+.02*(i % 3), 2.85), (-.32+.035*i-.07, .12+.02*(i % 3), 3.05+.07*(i % 3))], [.025, .003], 5)
    T.done(bark('#6f665c')); k = matte('#15110e', dirt=0); S.rock(.14, -.16, 1.05, .07, .05, .13, k, 2, .2, False); S.rock(.19, -.14, 1.05, .06, .05, .11, k, 2, .2, False)
def needles(c, c2):
    n = NT('needle'); g = n.noise(n.vec, 3, 3); n.bsdf(n.mix(srgb(c), srgb(c2), n.step(g, .4, .62)), .8, spec=.1); return n.m
@prop(1, 1, rot=False)
def tree_pine_sick(S):
    S.r.seed(8); q = S.r; T = Tree(S); H = 5.4; roots(S, T, .13, 5); tr = lambda z: Vector((.07*sin(z*.9), .05*sin(z*1.3+1), z)); T.limb([tr(z) for z in np.linspace(0, H, 14)], [.16*(1-z/H)+.012 for z in np.linspace(0, H, 14)], 10); N = []; D = []
    z = 1.0
    while z < H-.1:
        k = (1-(z/H))**.8; n = q.randint(4, 6)
        for i in range(n):
            if q.random() < (.45 if z < 2.2 else .12): 
                a = q.uniform(0, 6.3); p = tr(z); T.limb([p, p+Vector((cos(a)*.25, sin(a)*.25, .03))], [.018, .004], 4); continue
            a = i/n*6.28+q.uniform(-.4, .4); L = (1.35*k+.18)*q.uniform(.65, 1.1); p = tr(z); P = [p+Vector((cos(a)*L*t, sin(a)*L*t, .12*t*L-.42*t*t*L)) for t in np.linspace(0, 1, 7)]; T.limb(P, [.028*k+.006]*2+[.02*k+.005]*2+[.008]*3, 5); full = q.uniform(.35, 1)
            for j in range(1, 7):
                for sd in (-1, 1):
                    b = a+sd*q.uniform(.6, 1.1); l2 = L*.42*(1-j/9)*q.uniform(.6, 1.1); e = P[j]+Vector((cos(b)*l2, sin(b)*l2, -.15*l2)); T.limb([P[j], e], [.006, .003], 3)
                    for t in np.arange(.05, 1.0, .028/max(l2, .1)*1.1):
                        if q.random() > full: continue
                        c = P[j].lerp(e, t); w = b+q.uniform(-1.5, 1.5); nl = q.uniform(.07, .13); u = Vector((cos(w)*nl, sin(w)*nl, q.uniform(-.09, .035))); s = Vector((-sin(w), cos(w), 0))*.011; (N if q.random() < .72 else D).append((c-s, c+s, c+u))
        z += q.uniform(.2, .3)
    for i in range(120): p = tr(H-q.uniform(0, .35)); w = q.uniform(0, 6.3); N.append((p+Vector((-sin(w)*.01, cos(w)*.01, 0)), p-Vector((-sin(w)*.01, cos(w)*.01, 0)), p+Vector((cos(w)*.1, sin(w)*.1, .06))))
    T.done(bark('#6a584a')); tris(S, N, needles('#3c4528', '#5a5a30')); tris(S, D, needles('#6e5230', '#7d6238'))
@prop(1, 1, rot=False)
def bush_dry(S):
    T = Tree(S); q = S.r
    for i in range(15): a = i/15*6.3+q.uniform(-.2, .2); T.grow((cos(a)*.04, sin(a)*.04, 0), (cos(a)*q.uniform(.3, 1), sin(a)*q.uniform(.3, 1), q.uniform(.5, 1.1)), q.uniform(.35, .6), .013, 2, .4, .02, 5, (2, 4))
    L = []
    for p, d, k in T.tips:
        for _ in range(q.randint(0, 3)): w = q.uniform(0, 6.3); u = Vector((cos(w), sin(w), q.uniform(-.4, .5)))*.045; s = Vector((-sin(w), cos(w), 0))*.013; c = p-d*q.uniform(0, .1); L += [(c-s*.1, c+u*.5+s, c+u), (c-s*.1, c+u, c+u*.5-s)]
    T.done(bark('#8f7859')); tris(S, L, needles('#7a6a3a', '#8a7a4c'))
@prop(1, 1, rot=False)
def grass_tuft(S):
    q = S.r; A, B = [], []
    for i in range(230):
        a = q.uniform(0, 6.3); r = q.random()**1.5*.17; p = Vector((cos(a)*r, sin(a)*r, 0)); h = q.uniform(.14, .42)*(1-r*1.6); l = q.uniform(.05, .22); b = a+q.uniform(-.8, .8); d = Vector((cos(b), sin(b), 0)); s = Vector((-sin(b), cos(b), 0))*.007; L = A if q.random() < .6 else B; p1 = p+d*l*.3+Vector((0, 0, h*.65)); p2 = p+d*l+Vector((0, 0, h*q.uniform(.8, 1.05))); L += [(p-s, p+s, p1+s*.7), (p-s, p1+s*.7, p1-s*.7), (p1-s*.7, p1+s*.7, p2)]
    tris(S, A, needles('#7d7040', '#8f8250')); tris(S, B, needles('#5c5e34', '#6f6a3c'))
@prop(1, 1, rot=False)
def mushroom_glow(S):
    n = NT('cap'); g = n.noise(n.vec, 13, 3); cap = n.bsdf(srgb('#3c5a36'), .5, 0, None, n.mix(srgb('#1d5a30'), srgb('#7be05a'), n.step(g, .5, .62)), .55, spec=.4); st = matte('#8c927a', .25, 12, dirt=.3); gl = emit('#7fe05a', 1.1); S.rock(0, 0, 0, .3, .27, .07, stone('#40392e', 7), 3, .3, False, flat=0.)
    for x, y, h, r in ((0, .03, .46, .15), (.17, -.07, .3, .11), (-.17, -.05, .34, .1), (.07, -.2, .18, .075), (-.08, -.2, .13, .055), (.24, .12, .2, .07), (-.24, .13, .22, .08), (.3, -.18, .1, .04)):
        lx, ly = x*.35, y*.35; S.limb([(x*.85, y*.85, 0), (x+lx*.2, y+ly*.2, h*.5), (x+lx*.5, y+ly*.5, h)], [r*.3, r*.2, r*.16], st, 9); S.lathe(x+lx*.5, y+ly*.5, h-.02, [(0, r*.75), (r*.4, r*.68), (r*.8, r*.36), (r, -.01), (r*.93, -.02)], cap, seg=20, rot=(-ly*2, lx*2, 0)); S.lathe(x+lx*.5, y+ly*.5, h-.02, [(r*.93, -.02), (r*.2, r*.12), (0, r*.12)], gl, seg=20, rot=(-ly*2, lx*2, 0))
@prop(1, 1, rot=False)
def rock_small(S): S.rock(-.05, .05, .1, .27, .22, .2, stone(), 4, .22, flat=-.1); S.rock(.2, -.12, .06, .12, .1, .1, stone(), 3, .25); S.rock(-.2, -.2, .03, .07, .06, .05, stone(), 2)
@prop(2, 2, rot=False)
def rock_large(S): S.r.seed(4); m = stone(ROCK, 2.4); S.rock(-.1, .1, .42, .78, .66, .85, m, 5, .24, flat=-.45, freq=1.1); S.rock(.5, -.38, .2, .42, .36, .4, m, 4, .25, flat=-.2); S.rock(-.62, -.42, .12, .27, .24, .22, m, 4, .25); [S.rock(S.r.uniform(-.9, .9), -.85+S.r.uniform(-.05, .15), .03, .06, .05, .05, m, 2) for _ in range(5)]

# ------------------------------------------------ flat decals and holes
def alpha_flat(S, R, fn_col, th=0., rough=.3, spec=.5, freq=1.6, amax=.9, seed=0., soft=.05, squash=1.):
    n = NT('decal'); v = n.vm('ADD', n.node('TexCoord').outputs['Object'], (seed, seed*.7, 0)); p = n.node('TexCoord').outputs['Object']; d = n.vm('LENGTH', n.vm('MULTIPLY', p, (1/R, 1/R/squash, 0.))); g = n.noise(v, freq, 5, .6)
    f = n.add(n.ma('SUBTRACT', 1., d), n.mul(n.ma('SUBTRACT', g, .5), 1.5)); a = n.mul(n.step(f, .22-soft, .22+soft), amax); c, r, e = fn_col(n, v, f, g); n.bsdf(c, r, 0, None, e, 1. if e is not None else 0, a, spec=spec)
    S.mesh([(-R*1.15, -R*1.15, .004), (R*1.15, -R*1.15, .004), (R*1.15, R*1.15, .004), (-R*1.15, R*1.15, .004)], [(0, 1, 2, 3)], n.m)
@prop(1, 1, rot=False, shadow=False)
def water_puddle(S):
    def c(n, v, f, g): w = n.noise(n.vm('MULTIPLY', v, (1., 1., 1.)), 2.2, 2); rim = n.step(f, .42, .24); return n.mix(srgb('#1d2624'), srgb('#3a3026'), rim), .08, n.mix(n.mix((0, 0, 0), srgb('#3b4a48'), n.step(w, .45, .62)), (0, 0, 0), rim)
    alpha_flat(S, .5, c, freq=2.0, amax=.86, seed=3.1)
@prop(1, 1, rot=False, shadow=False)
def blood_stain(S):
    def c(n, v, f, g): return n.mix(srgb('#430f0a'), srgb('#240807'), n.step(f, .25, .6)), .35, None
    alpha_flat(S, .42, c, freq=2.6, amax=.88, seed=8.4, soft=.03, spec=.35); m = matte('#2c0b08', .3, 9, rough=.35, dirt=0, spec=.4)
    for i in range(26): a = S.r.gauss(-.6, .7); q = S.r.uniform(.3, .58); r = S.r.uniform(.006, .022); S.cyl(cos(a)*q, sin(a)*q, 0, r, .003, m, seg=10, bevel=.0005)
@prop(2, 2, rot=False, shadow=False)
def crater(S):
    n = NT('crater'); p = n.node('TexCoord').outputs['Object']; v = n.vec; d = n.vm('LENGTH', n.vm('MULTIPLY', p, (1., 1., 0.))); g = n.noise(v, 5, 6, .65); g2 = n.noise(v, 22, 4); c = n.ramp(n.add(n.mul(g, .6), n.mul(g2, .4)), [(.3, '#2f261c'), (.5, '#5c4b37'), (.7, '#83705a')])
    c = n.mix(c, srgb('#1c1814'), n.mul(n.step(n.add(d, n.mul(g, .3)), .75, .25), .8)); a = n.step(n.add(d, n.mul(n.ma('SUBTRACT', g, .5), .55)), 1.0, .82); n.bsdf(c, .95, 0, n.bump(n.add(g, n.mul(g2, .4)), .03, .8), alpha=a, spec=.1)
    def f(u, w): x, y = (u-.5)*2.1, (w-.5)*2.1; r = math.hypot(x, y); q = r/.72; z = (-.42*(1-q*q) if q < 1 else 0)+.13*math.exp(-((r-.74)/.13)**2)+.07*mnoise.fractal((x*3, y*3, 2), 1, 2, 4)*math.exp(-((r-.6)/.4)**2); return (x, y, z)
    S.grid(f, 90, 90, n.m); st = stone(sc=7)
    for i in range(38): a = S.r.uniform(0, 6.3); r = S.r.gauss(.76, .1); s = S.r.uniform(.02, .075); S.rock(cos(a)*r, sin(a)*r, .1*math.exp(-((r-.74)/.13)**2)+s*.3, s, s*.9, s*.8, st, 2)
def deep(c='#77736a', d=1.7, sc=6):
    k = ('deep', c, d)
    if k not in _mats: n = NT('deep'); g = n.noise(n.vec, sc, 5); f = n.add(.06, n.mul(n.step(n.z, -d*.8, .15), .8)); n.bsdf(n.scale(n.scale(srgb(c), n.add(.5, g)), f), .9, 0, n.bump(g, .01, .5), spec=.1); _mats[k] = n.m
    return _mats[k]
def pit(S, x0, y0, x1, y1, d, m):
    S.mesh([(x0, y0, 0), (x0, y1, 0), (x0, y1, -d), (x0, y0, -d)], [(0, 1, 2, 3)], m); S.mesh([(x0, y1, 0), (x1, y1, 0), (x1, y1, -d), (x0, y1, -d)], [(0, 1, 2, 3)], m); S.mesh([(x0, y0, -d), (x1, y0, -d), (x1, y1, -d), (x0, y1, -d)], [(0, 1, 2, 3)], matte('#050504', dirt=0))
@prop(1, 2, hole=(-.42, -.9, .42, .9))
def stairs_down(S):
    m = deep('#8a857a', 1.5); pit(S, -.42, -.9, .42, .9, 1.9, deep('#6d685e', 1.5))
    for i in range(8): S.box(0, .79-i*.22, -.0-.14*(i+1)-1.0, .84, .23, 1.1, m, bevel=.01); S.box(0, .70-i*.22, -.14*(i+1)+.092, .84, .035, .02, deep('#8a7a40', 1.3), bevel=.003)
    c = matte('#7c786c', .3, 6); [S.box(s*.46, 0, 0, .09, 1.96, .12, c) for s in (-1, 1)]; S.box(0, -.94, 0, 1.0, .08, .12, c); r = metal(YE, .5); 
    for s in (-1, 1): S.pipe([(s*.46, -.92, .1), (s*.46, -.92, .92), (s*.46, .75, .92), (s*.46, .75, .1)], .018, r); S.pipe([(s*.46, -.92, .5), (s*.46, .75, .5)], .013, r); S.pipe([(s*.46, -.1, .1), (s*.46, -.1, .92)], .015, r)
    S.pipe([(-.46, -.92, .9), (.46, -.92, .9)], .018, r); S.pipe([(-.46, -.92, .5), (.46, -.92, .5)], .013, r)
@prop(1, 2)
def stairs_up(S):
    c = matte('#7f7a6e', .3, 6, stains=.5); k = 9
    for i in range(k): S.box(0, -.88+i*.205, 0, .84, .215, .19*(i+1), c, bevel=.012); S.box(0, -.97+i*.205, .19*(i+1), .84, .03, .008, metal(YE, .5), bevel=.002)
    for s in (-1, 1): extr(S, [(-.99, 0), (.96, 0), (.96, 1.86), (.75, 1.86), (-.99, .27)], s*.42-.045, s*.42+.045, c, .012, 'yz'); r = metal('#4d5450', .5); S.pipe([(s*.42, -.93, .2), (s*.42, -.93, 1.12), (s*.42, .82, 2.72), (s*.42, .92, 2.72), (s*.42, .92, 1.8)], .02, r, .05); [S.pipe([(s*.42, y, .3+(y+.99)*.914), (s*.42, y, 1.07+(y+.93)*.914)], .013, r) for y in (-.35, .25)]
@prop(1, 1, hole=(-.36, -.36, .36, .36))
def ladder_down(S):
    pit(S, -.36, -.36, .36, .36, 2.2, deep('#6a665c', 1.6)); r = metal('#6b706b', .5); q = deep('#8a8a80', 1.4); f = metal('#4d5450', .5)
    for s in (-1, 1): S.box(s*.42, 0, 0, .12, .96, .05, f); S.box(0, s*.42, 0, .96, .12, .05, f); S.pipe([(s*.17, .28, -2), (s*.17, .28, 0)], .017, q); S.pipe([(s*.17, .28, 0), (s*.17, .28, .8), (s*.17, .44, .8), (s*.17, .44, .03)], .018, metal(YE, .5), .1)
    [S.pipe([(-.17, .28, -.12-.24*i), (.17, .28, -.12-.24*i)], .013, q) for i in range(8)]; [S.pipe([(-.17, .28, z), (.17, .28, z)], .013, r) for z in (.12, .36)]; S.bolts([(x, y, .053) for x in (-.42, .42) for y in (-.42, 0, .42)], steel(), .014, .012, 'z')
@prop(1, 1)
def ladder_up(S):
    r = metal(YE, .5); [S.pipe([(s*.19, .1, 0), (s*.19, .28, 2.75)], .021, r) for s in (-1, 1)]; [S.pipe([(-.19, .1+.18*z/2.75, z), (.19, .1+.18*z/2.75, z)], .014, r) for z in np.arange(.22, 2.7, .27)]; [S.box(s*.19, .1, 0, .1, .14, .03, steel()) for s in (-1, 1)]
    for z in (.9, 2.1): [S.pipe([(s*.19, .1+.18*z/2.75, z), (s*.19, .46, z)], .012, steel()) for s in (-1, 1)]; S.box(0, .47, z-.04, .5, .025, .08, metal(DK, .4))
def _hatch(S, op):
    f = metal('#4d5450', .5); m = metal('#5b6259', .42, .7)
    if op: pit(S, -.34, -.34, .34, .34, 2.0, deep('#6a665c', 1.5)); q = deep('#8a8a80', 1.3); [S.pipe([(s*.15, .27, -2), (s*.15, .27, -.02)], .016, q) for s in (-1, 1)]; [S.pipe([(-.15, .27, -.1-.24*i), (.15, .27, -.1-.24*i)], .012, q) for i in range(8)]
    for s in (-1, 1): S.box(s*.40, 0, 0, .12, .92, .1, f); S.box(0, s*.40, 0, .92, .12, .1, f)
    S.bolts([(x, y, .105) for x in (-.4, -.13, .13, .4) for y in (-.4, .4)]+[(x, y, .105) for x in (-.4, .4) for y in (-.13, .13)], steel(), .016, .014, 'z')
    i = len(S.o); S.box(0, 0, 0, .74, .74, .06, m, bevel=.015); S.box(0, 0, .055, .5, .5, .025, m, bevel=.01); torus(S, 0, 0, .15, .14, .016, metal(RE, .4), 'z'); S.cyl(0, 0, .06, .03, .1, steel()); [S.cyl(0, 0, .15, .01, .28, steel(), 'x', rot=(0, 0, a)) for a in (.4, .4+pi/2)]
    if op: S.box(0, 0, -.03, .6, .6, .035, rust()); S.group(i, (0, .42, .47), (1.83-pi*0, 0, 0)); S.pipe([(.3, .36, .1), (.3, .43, .5)], .014, steel())
    else: S.group(i, (0, 0, .09)); [S.cyl(x, .38, .13, .025, .1, steel(), 'x') for x in (-.22, .22)]
@prop(1, 1)
def hatch_closed(S): _hatch(S, False)
@prop(1, 1, hole=(-.36, -.36, .36, .36))
def hatch_open(S): _hatch(S, True)
@prop(1, 1)
def bridge_plank(S):
    [S.box(s*.36, 0, -.0, .1, 1.0, .05, wood('#4d3a29', .3)) for s in (-1, 1)]
    for i in range(6): S.box(S.r.uniform(-.02, .02), -.418+i*.167, .05, .97, .15, .035, wood(S.r.choice(('#6d563f', '#7a6349', '#5d4a37')), .5, gray=.2), rot=(0, 0, S.r.uniform(-.025, .025)), jit=.006); S.bolts([(x, -.418+i*.167, .087) for x in (-.36, .36)], rust(), .009, .006, 'z')

# ------------------------------------------------ laboratory
def body(S, m, x0, y, z, lying=True, sc=1.):
    """rough human shape along +X (head at x0)"""
    q = lambda x, dy, dz: (x0+x*sc, y+dy*sc, z+dz*sc)
    S.rock(*q(.1, 0, .03), .1*sc, .078*sc, .09*sc, m, 3, .03, False); S.limb([q(.2, 0, .01), q(.3, 0, .02), q(.45, 0, .04), q(.62, 0, .02), q(.78, 0, .02)], [.05*sc, .15*sc, .16*sc, .12*sc, .14*sc], m, 14)
    for s in (-1, 1): S.limb([q(.32, s*.17, .02), q(.55, s*.22, .02), q(.8, s*.18, .06)], [.05*sc, .043*sc, .03*sc], m, 8); S.limb([q(.78, s*.07, .02), q(1.15, s*.09, .04), q(1.55, s*.08, .01), q(1.62, s*.09, .07)], [.075*sc, .055*sc, .035*sc, .03*sc], m, 8)
def _cryo(S, op):
    m = metal('#7f877d', .28, .5); d = metal('#3b4040', .3); ic = matte('#9fb0aa', .3, 10, dirt=.1)
    S.box(0, 0, 0, 1.8, .72, .12, d, bevel=.02); [S.box(x, 0, .1, .22, .6, .22, m, bevel=.03) for x in (-.6, .6)]
    def ring(x, s, z0=0): return [(x, .37*s*cos(a), .52+.26*s*sin(a)) for a in np.linspace(pi, 2*pi, 15)]
    o = [ring(x, s) for x, s in ((-.94, .7), (-.9, .93), (-.8, 1), (.8, 1), (.9, .93), (.94, .7))]; V = [p for r in o for p in r]; n = 15; S.mesh(V+[], [(i*n+k, i*n+k+1, (i+1)*n+k+1, (i+1)*n+k) for i in range(5) for k in range(n-1)], m, smooth=True); S.mesh(o[0], [tuple(range(n))], m); S.mesh(o[-1], [tuple(range(n))[::-1]], m)
    S.box(0, 0, .44, 1.66, .6, .06, matte('#4c5a55', .3, 8) if op else ic, bevel=.03)
    for s in (-1, 1): S.box(0, s*.345, .48, 1.84, .07, .08, m, bevel=.015); S.box(s*.9, 0, .48, .09, .7, .08, m, bevel=.015)
    if op: [S.box(-.6+.3*i, 0, .5, .27, .5, .035, matte('#3d4844', .3, 8), bevel=.015) for i in range(5)]; S.box(-.7, 0, .52, .2, .3, .07, matte('#55625c'), bevel=.03); [S.pipe([(x, -.1, .54), (x+.1, -.42, .5), (x+.2, -.46, .12), (x+.4, -.47, .02)], .013, matte(c), .1) for x, c in ((-.2, '#26241f'), (0, '#5a2418'))]
    else: body(S, matte('#6f7d74', .3, 9, dirt=.1), -.8, 0, .55, sc=.96)
    i = len(S.o); g = glass('#8fc0ae', .30, '#6fd0a8', .12) if not op else glass('#8fc0ae', .28)
    P = [[(x, .31*s*cos(a), .3*s*sin(a)) for a in np.linspace(0, pi, 17)] for x, s in ((-.84, .75), (-.76, .97), (-.5, 1), (0, 1), (.5, 1), (.76, .97), (.84, .75))]; V = [p for r in P for p in r]; n = 17; S.mesh(V, [(i_*n+k, i_*n+k+1, (i_+1)*n+k+1, (i_+1)*n+k) for i_ in range(6) for k in range(n-1)], g, smooth=True)
    for x in (-.8, -.27, .27, .8): S.pipe([(x, .325*cos(a)*(1 if abs(x) < .7 else .92), .315*sin(a)*(1 if abs(x) < .7 else .92)) for a in np.linspace(0, pi, 15)], .02, m, 0, 8)
    [S.pipe([(-.82, s*.32, .01), (.82, s*.32, .01)], .02, m) for s in (-1, 1)]
    if op: S.group(i, (0, .33, .56), (-1.25, 0, 0)); S.group(i, (0, .0, .0)); 
    else: S.group(i, (0, 0, .55))
    if op:
        for o in S.o[i:]: o.matrix_world = Matrix.Translation((0, .33, .58))@Matrix.Rotation(1.75*-1, 4, 'X')@Matrix.Translation((0, -.32, -.0))@Matrix.Translation((0, 0, 0))@(Matrix.Rotation(1.25, 4, 'X')@Matrix.Translation((0, -.33, -.56))@o.matrix_world)
    S.box(.55, -.40, .16, .42, .1, .26, d, bevel=.015); S.quad(.5, -.452, .31, .2, .12, screen('#9fe06a' if not op else '#d6401e', 1.3)); [S.cyl(.66+.05*k, -.455, .3, .013, .015, emit(c, 1.3 if not op else .5), 'y', seg=8) for k, c in enumerate(('#8fd040', '#ffa030'))]
    S.pipe([(-.7, .3, .3), (-.7, .46, .3), (-.7, .46, .02)], .04, metal(TE, .4), .08); S.pipe([(-.45, .3, .3), (-.45, .46, .3), (-.45, .46, .02)], .03, rust(), .08)
@prop(2, 1)
def cryo_pod(S): _cryo(S, False)
@prop(2, 1)
def cryo_pod_open(S): _cryo(S, True)
@prop(1, 1)
def specimen_tank(S):
    m = metal('#5a665f', .4, .6); S.cyl(0, 0, 0, .42, .34, m, seg=36, bevel=.03, ribs=[(.5, .015, .04)]); S.cyl(0, 0, .34, .37, .08, m, seg=36); S.cyl(0, 0, 1.78, .38, .2, m, seg=36, bevel=.03); S.cyl(0, 0, 1.97, .22, .1, m); 
    sk = matte('#8a8f6a', .35, 9, dirt=0, stains=.3); S.limb([(0, .03, .75), (.02, .08, .95), (0, .09, 1.15), (0, .03, 1.32)], [.05, .12, .11, .06], sk, 14); S.rock(.01, -.03, 1.42, .13, .14, .15, sk, 3, .12, False); [S.limb([(s*.11, .05, 1.2), (s*.19, -.06, 1.05), (s*.08, -.16, 1.16)], [.035, .028, .018], sk, 8) for s in (-1, 1)]; [S.limb([(s*.06, .06, .82), (s*.13, -.12, .86), (s*.07, -.06, .6)], [.05, .036, .015], sk, 8) for s in (-1, 1)]; [S.rock(s*.05, -.15, 1.42, .022, .02, .026, matte('#0f120a', rough=.2), 2, 0, False) for s in (-1, 1)]
    n = NT('liq'); v = n.vec; g = n.noise(v, 2.5, 3); lw = n.node('LayerWeight', {'Blend': .35}).outputs['Facing']; n.bsdf(srgb('#3c6a1c'), .1, 0, None, n.mix(srgb('#4a8a1e'), srgb('#9fd84a'), n.step(g, .4, .65)), n.add(.12, n.mul(lw, .35)), n.add(.24, n.mul(lw, .45)), spec=.8); S.cyl(0, 0, .42, .34, 1.36, n.m, seg=40, bevel=.002); S.o[-1].visible_shadow = False
    [S.cyl(cos(a)*.36, sin(a)*.36, .4, .018, 1.4, steel(), seg=8) for a in np.arange(.5, 6.6, pi/2)]; [S.rock(S.r.uniform(-.2, .2), S.r.uniform(-.24, -.1), S.r.uniform(.5, 1.7), .014, .014, .014, emit('#b9f070', .9), 1, 0, False) for _ in range(14)]
    S.box(0, -.41, .1, .26, .06, .2, metal(DK, .3)); S.quad(0, -.442, .2, .18, .1, screen('#9fe06a', 1.3)); [S.pipe([(s*.15, .1, 2.0), (s*.2, .3, 2.05), (s*.25, .44, 1.7), (s*.25, .44, .02)], .035, rust() if s > 0 else metal(TE), .12) for s in (-1, 1)]
@prop(1, 1, rot=False)
def turret_base(S):
    m = metal('#555d50', .42, .7); S.cyl(0, 0, 0, .46, .12, matte('#77736a', .3, 7), seg=8); S.cyl(0, 0, .12, .36, .3, m, r2=.28, seg=8, bevel=.015); S.cyl(0, 0, .42, .3, .07, metal(DK, .4), seg=36); S.cyl(0, 0, .49, .24, .06, steel(), seg=36)
    for a in np.arange(pi/8, 6.3, pi/4): S.box(cos(a)*.38, sin(a)*.38, .1, .1, .06, .24, m, rot=(0, -.25, a)); S.cyl(cos(a)*.41, sin(a)*.41, .12, .018, .03, steel(), seg=6, bevel=.003)
    [S.cyl(cos(a)*.27, sin(a)*.27, .49, .014, .014, steel(), seg=8, bevel=.003) for a in np.arange(0, 6.28, .52)]; S.cyl(0, 0, .55, .08, .1, matte('#171613')); [S.pipe([(.05*k, -.03, .6), (.1*k+.02, -.12, .72), (.16*k, -.26, .58), (.2*k, -.33, .5)], .01, matte(c), .05) for k, c in ((-1, '#5a2418'), (.6, '#26241f'), (1.4, '#5c5330'))]; S.box(.0, -.345, .18, .2, .06, .16, metal(DK, .3)); S.cyl(-.05, -.385, .26, .018, .02, emit('#d23a1c', 1.5), 'y'); S.cyl(.05, -.385, .26, .018, .02, matte('#2a2a22'), 'y')
@prop(2, 2)
def elevator(S):
    m = metal('#596058', .5); d = metal(DK, .4); H = 2.55; S.box(0, 0, 0, 1.84, 1.84, .07, steel('#5b5a54')); [S.box(-.75+.3*i, 0, .07, .03, 1.7, .01, m, bevel=0) for i in range(6)]
    for x in (-.88, .88):
        for y in (-.88, .88): S.box(x, y, 0, .1, .1, H, m)
    for z in (H-.1, 1.15): 
        S.box(0, .88, z, 1.8, .06, .1, m); S.box(-.88, 0, z, .06, 1.8, .1, m)
        if z > 2: S.box(0, -.88, z, 1.8, .06, .1, m); S.box(.88, 0, z, .06, 1.8, .1, m)
    S.corr(0, .87, .08, 1.7, 1.1, m, pitch=.12, amp=.012); S.corr(-.87, 0, .08, 1.7, 1.1, m, pitch=.12, amp=.012, rot=(0, 0, pi/2)); w = steel('#6b6a62')
    for k in range(17): S.pipe([(-.8+.1*k, .88, 1.2), (-.8+.1*k, .88, 2.45)], .006, w, 0, 5); S.pipe([(-.88, -.8+.1*k, 1.2), (-.88, -.8+.1*k, 2.45)], .006, w, 0, 5)
    for k in range(12): S.pipe([(-.83, .88, 1.3+.1*k), (.83, .88, 1.3+.1*k)], .006, w, 0, 5); S.pipe([(-.88, -.83, 1.3+.1*k), (-.88, .83, 1.3+.1*k)], .006, w, 0, 5)
    [S.box(-.82+.055*k, -.88, .1, .015, .03, 2.3, metal(YE, .5)) for k in range(7)]
    for z in (.4, 1.2, 2.0): [S.pipe([(-.82+.055*k, -.9, z+(.1 if k % 2 else -.1)), (-.82+.055*(k+1), -.9, z+(-.1 if k % 2 else .1))], .009, metal(YE, .5), 0, 5) for k in range(6)]
    S.box(0, 0, H-.02, .3, 1.84, .1, m); S.cyl(0, 0, H+.2, .19, .1, d, 'y', seg=30, ribs=[(.1, .02, .01), (.9, .02, .01)]); [S.box(0, s*.12, H+.05, .2, .03, .26, m) for s in (-1, 1)]; [S.cyl(x, 0, H+.18, .012, .9, steel(), seg=6) for x in (-.18, .18)]
    S.box(.7, .8, 1.2, .2, .1, .34, metal(OL, .3)); [S.cyl(.7, .74, 1.3+.09*i, .025, .02, emit(c, 1.3), 'y') for i, c in enumerate(('#d23a1c', '#ffa030'))]; S.box(0, -.93, 2.47, .4, .03, .1, d); S.quad(0, -.948, 2.52, .3, .07, screen('#ffae3c', 1.6))

# ------------------------------------------------ banners, statue, masts
def _banner(S, key, bg, draw, seed):
    a = art(300, 660, bg, draw, .05, seed); a = a*np.linspace(1.05, .8, 660)[:, None, None]; n = image_mat('ban_'+key, a, .95); m = metal('#4b4a42', .5); w = .62; H = 2.6
    S.cyl(0, .05, 0, .2, .07, m, seg=8); S.cyl(0, .05, .07, .022, H-.05, m); S.pipe([(-.38, .02, H-.12), (.38, .02, H-.12)], .017, m); S.lathe(0, .05, H, [(.02, 0), (.035, .03), (0, .13)], m, seg=8); [S.rock(s*.39, .02, H-.12, .028, .028, .028, m, 2, 0, False) for s in (-1, 1)]
    off = seed*7.3
    def f(u, v): x = (u-.5)*w*(1-.05*v); z = H-.14-(1-v)*1.52; b = 1-v; return (x, -.02-.045*b*sin(u*9+b*3+off)-.05*b*mnoise.noise((u*2+off, b*2, 0)), z+.05*b*mnoise.noise((u*7+off, 0, 3))*(1 if v < .08 else .15)+(.09*abs(u-.5)*2*(v < .02)))
    S.grid(f, 40, 60, n, thick=.008); [S.pipe([(x, -.02, H-.13), (x, .03, H-.09), (x, .04, H-.14)], .007, matte('#8a7a58'), .02, 5) for x in (-.27, -.09, .09, .27)]
@prop(1, 1)
def banner_directorate(S):
    def d(g, im):
        W, H = im.size; c = (176, 166, 140); g.rectangle((14, 14, W-15, H-15), outline=c, width=5); cx, cy = W//2, 230; g.ellipse((cx-92, cy-92, cx+92, cy+92), outline=c, width=14)
        for i, h in enumerate((44, 66, 44)): x = cx-44+44*i; g.rectangle((x-11, cy-h, x+11, cy+h), fill=c)
        g.rectangle((cx-120, cy+118, cx+120, cy+132), fill=(140, 44, 32)); g.text((cx, 430), 'ORDER', font=pilfont(62), fill=c, anchor='mm'); g.text((cx, 500), 'ENDURES', font=pilfont(48), fill=c, anchor='mm')
    _banner(S, 'dir', (48, 54, 58), d, 2)
@prop(1, 1)
def banner_ash(S):
    def d(g, im):
        W, H = im.size; c = (158, 146, 128); r = (150, 56, 30); cx, cy = W//2, 270; g.ellipse((cx-105, cy-105, cx+105, cy+105), fill=(28, 25, 23), outline=c, width=9)
        g.polygon([(cx, cy-88), (cx+30, cy-20), (cx+52, cy-44), (cx+62, cy+34), (cx+30, cy+70), (cx-30, cy+70), (cx-62, cy+34), (cx-46, cy-30), (cx-22, cy-4)], fill=r); g.polygon([(cx, cy-10), (cx+22, cy+32), (cx+10, cy+66), (cx-10, cy+66), (cx-22, cy+32)], fill=(204, 142, 62))
        for y in (440, 470, 500): g.line((60, y, W-60, y+14), fill=c, width=8)
        for x in range(0, W, 30): g.polygon([(x, H), (x+15, H-55-(x*37 % 40)), (x+30, H)], fill=(20, 18, 17))
    _banner(S, 'ash', (70, 30, 25), d, 4)
@prop(1, 1)
def banner_freecities(S):
    def d(g, im):
        W, H = im.size; c = (190, 172, 118); cx = W//2; g.rectangle((0, 0, W, 90), fill=(150, 120, 58)); g.rectangle((0, 100, W, 108), fill=c); g.pieslice((cx-88, 170, cx+88, 346), 180, 360, fill=(188, 134, 52))
        for x, h, w in ((-74, 70, 38), (-22, 120, 44), (40, 92, 40)): g.rectangle((cx+x, 330-h, cx+x+w, 330), fill=(36, 48, 42)); [g.rectangle((cx+x+8+j*15, 330-h+14+k*20, cx+x+14+j*15, 330-h+23+k*20), fill=c) for j in range(2) for k in range(int(h/24))]
        g.rectangle((50, 330, W-50, 344), fill=c); [g.regular_polygon((cx-70+i*70, 420, 26), 5, rotation=0, fill=c) for i in range(3)]; g.text((cx, 510), 'FREE CITIES', font=pilfont(42), fill=c, anchor='mm')
    _banner(S, 'free', (62, 88, 76), d, 6)
@prop(2, 2)
def statue_broken(S):
    c = stone('#7d8076', 5); b = stone('#76705f', 5); cu = matte('#5c7065', .4, 7, stains=.55, stain='#5a4a34', edge=.5, bump=.6)
    S.box(0, .15, 0, 1.3, 1.3, .2, b, bevel=.03, dent=.012); S.box(0, .15, .2, 1.0, 1.0, .75, b, bevel=.02, dent=.01, taper=.94); S.box(0, .15, .95, 1.08, 1.08, .1, b, bevel=.025, dent=.01); S.box(0, -.34, .4, .6, .02, .34, metal('#6a5a34', .5)); S.text(0, -.353, .57, 'THE FIRST CITIZEN', .062, matte('#b3a67a'), font=STEN)
    for s, y in ((-1, .08), (1, .28)): S.limb([(s*.14, y-.16, 1.08), (s*.14, y-.02, 1.1), (s*.14, y, 1.3), (s*.13, y*.7+.05, 1.62), (s*.1, .17, 1.95)], [.06, .085, .078, .1, .125], cu, 12)
    loft(S, [[(1.0*w*cos(a)*(1+.06*sin(a*5)), .19+d*sin(a)*(1+.06*sin(a*5)), z+.03*mnoise.noise((cos(a)*4, sin(a)*4, z))) for a in np.arange(0, 6.28, .2)] for z, w, d in ((1.42, .34, .27), (1.7, .28, .22), (1.95, .22, .17), (2.1, .21, .16), (2.3, .29, .18), (2.42, .33, .18), (2.5, .27, .15))], cu)
    S.rock(-.02, .19, 2.49, .24, .14, .09, stone('#6d675c', 8), 3, .4); [S.pipe([(x, .19, 2.4), (x+.02, .17, 2.62), (x*1.6, .12, 2.75+x)], .013, rust(), .05, 6) for x in (-.12, 0, .1)]; S.limb([(-.31, .19, 2.40), (-.43, .12, 2.1), (-.36, -.06, 1.92)], [.075, .065, .05], cu, 10); S.rock(-.35, -.09, 1.9, .06, .06, .06, cu, 2, .1)
    S.limb([(.31, .19, 2.4), (.42, .2, 2.24), (.45, .19, 2.14)], [.09, .08, .075], cu, 10); S.rock(.452, .19, 2.13, .07, .07, .04, stone('#6d675c', 8), 2, .3); torus(S, 0, .19, 1.98, .215, .022, cu, 'z'); [S.box(k*.07, .015-.0*k, 2.15, .05, .02, .3, cu, rot=(.12, k*.35, 0), bevel=.006) for k in (-1, 1)]
    i = len(S.o); S.rock(0, 0, 0, .19, .21, .24, cu, 4, .05, False); S.box(0, -.19, -.03, .05, .08, .1, cu, bevel=.02, cen=True); S.box(0, -.17, .06, .26, .05, .035, cu, bevel=.015, cen=True); S.box(0, -.18, -.12, .11, .04, .03, cu, bevel=.012, cen=True); S.lathe(0, 0, .06, [(.26, 0), (.21, .03), (.2, .13), (.12, .19), (0, .2)], cu, seg=24); k = matte('#22302a', dirt=0); [S.rock(s*.075, -.185, .015, .03, .02, .017, k, 2, 0, False) for s in (-1, 1)]; S.group(i, (.62, -.68, .2), (.35, 1.15, .35))
    for _ in range(16): k_conc(S, S.r.uniform(-.8, .9), S.r.uniform(-.9, -.55), 0, S.r.uniform(.03, .09))
    S.limb([(-.75, -.75, .07), (-.5, -.8, .09), (-.3, -.68, .06)], [.07, .06, .045], cu, 10)
def lattice(S, w0, w1, H, m, n, r=.018, z0=0.):
    c = [(-1, -1), (1, -1), (1, 1), (-1, 1)]; W = lambda z: w0+(w1-w0)*(z-z0)/(H-z0); lv = [z0+(H-z0)*(1-(1-i/n)**1.25) for i in range(n+1)]
    for x, y in c: S.pipe([(x*W(z0), y*W(z0), z0), (x*W(H), y*W(H), H)], r*1.5, m, 0, 8)
    for a, b in zip(lv, lv[1:]):
        for k in range(4): (x, y), (p, q) = c[k], c[(k+1) % 4]; S.pipe([(x*W(b), y*W(b), b), (p*W(b), q*W(b), b)], r*.8, m, 0, 5); S.pipe([(x*W(a), y*W(a), a), (p*W(b), q*W(b), b)], r*.65, m, 0, 5); S.pipe([(p*W(a), q*W(a), a), (x*W(b), y*W(b), b)], r*.65, m, 0, 5)
@prop(2, 2)
def windmill_small(S):
    m = metal('#6d6a5e', .6); lattice(S, .72, .1, 4.9, m, 6); [S.box(x, y, 0, .22, .22, .1, matte('#77736a')) for x in (-.72, .72) for y in (-.72, .72)]; S.box(0, 0, 4.0, .75, .75, .04, wood('#5b4530')); i = len(S.o)
    S.cyl(0, 0, 0, .1, .4, metal(RE, .5), 'y'); S.cyl(0, -.3, 0, .07, .16, steel(), 'y'); torus(S, 0, -.32, 0, .5, .01, steel(), 'y', 40, 6); torus(S, 0, -.32, 0, .84, .01, steel(), 'y', 48, 6); b = [metal('#7d7a6c', .6), rust(), metal('#6d7a70', .6)]
    for k in range(14):
        if k in (4, 9): S.pipe([(0, -.32, 0), (sin(k/14*2*pi)*.6, -.32, cos(k/14*2*pi)*.6)], .008, steel(), 0, 5); continue
        a = k/14*2*pi+.1; j = len(S.o); S.grid(lambda u, v: ((u-.5)*(.1+.2*v), .05*(u-.5)*2*(1-.3*v), .2+.72*v), 4, 6, b[k % 3], thick=.008); S.group(j, (0, -.32, 0), (0, a, 0))
    S.pipe([(0, .2, 0), (0, 1.0, .05)], .02, steel()); S.mesh([(0, .75, -.05), (0, 1.35, -.28), (0, 1.35, .42), (0, .75, .15)], [(0, 1, 2, 3)], metal(RE, .5)); S.o[-1].modifiers.new('s', 'SOLIDIFY').thickness = .012; S.group(i, (0, 0, 5.0), (0, 0, .25)); S.pipe([(0, 0, 4.9), (0, 0, 0)], .014, steel()); S.cyl(0, 0, 0, .08, .5, metal(TE, .5)); S.pipe([(0, 0, .4), (0, -.3, .4), (0, -.3, .3)], .03, metal(TE, .5))
@prop(2, 2)
def radio_mast(S):
    m = metal('#7a4434', .5); m2 = metal('#8a8674', .5); H = 6.2; lattice(S, .3, .14, H, m, 14, .015); S.box(0, 0, 0, .85, .85, .12, matte('#77736a', .3, 6)); S.pipe([(0, 0, H), (0, 0, H+1.2)], .016, steel()); [S.box(0, 0, z, .5, .5, .03, m2) for z in (3.0, H)]
    for z, w in ((H+.4, .4), (H+.75, .28)): S.pipe([(-w, 0, z), (w, 0, z)], .009, steel()); [S.pipe([(x*w, 0, z-.12), (x*w, 0, z+.12)], .007, steel()) for x in (-1, -.5, .5, 1)]
    for z, a, r in ((4.6, -.5, .33), (3.6, .6, .26)): i = len(S.o); S.lathe(0, 0, 0, [(0, 0), (r*.5, .03), (r*.85, .1), (r, .16), (r*.97, .165), (r*.83, .115), (r*.5, .045), (0, .015)], m2, seg=32); S.pipe([(0, 0, .02), (0, 0, .24)], .01, steel()); S.cyl(0, 0, .22, .03, .05, matte(DK)); S.group(i, (.16*sin(a)*0, -.2, z), (pi/2-.15, 0, a))
    S.cyl(0, 0, H+1.2, .035, .07, emit('#e0341a', 2.2)); S.box(-.62, -.45, 0, .5, .4, .85, metal(OL, .45), bevel=.02); S.box(-.62, -.655, .1, .42, .015, .68, metal('#626a52', .45)); S.cyl(-.5, -.67, .68, .02, .02, emit('#8fd040', 1.5), 'y'); S.pipe([(-.4, -.4, .5), (-.25, -.25, .5), (-.24, -.24, 3.)], .016, matte('#1d1b18'))
    for x, y in ((-.92, .92), (.92, .92), (.92, -.92)): S.pipe([(x, y, .05), (x*.17, y*.17, 5.0)], .005, steel(), 0, 5); S.box(x, y, 0, .14, .14, .1, matte('#77736a'))

# ------------------------------------------------ monumental doors, 3 tiles wide
def _gate(S, op):
    p = [wood(c, .4, gray=.15) for c in ('#5c4630', '#6a4e35', '#513d2b')]; r = rust(); m = metal('#5d6a5c', .6)
    for s in (-1, 1):
        S.box(s*1.33, 0, 0, .3, .34, 3.3, wood('#4d3a28', .3), jit=.012, bevel=.03); [S.box(s*1.33, 0, z, .35, .39, .09, r) for z in (.3, 1.5, 2.8)]; S.box(s*1.33, 0, 3.3, .4, .44, .07, r); [S.cyl(s*1.33+dx, 0, 3.36, .02, .28, r, r2=.002, seg=6, bevel=0) for dx in (-.1, .1)]; stones = [S.rock(s*1.33+S.r.uniform(-.14, .14), -.2, .05, .1, .08, .09, stone(), 2) for _ in range(3)]
    S.box(0, 0, 2.95, 2.4, .2, .22, wood('#4d3a28', .3), jit=.01); S.cyl(-.8, -.12, 2.72, .06, .12, steel(), seg=12) if 0 else None
    S.box(0, -.12, 2.86, .9, .03, .36, m, dent=.015); S.text(0, -.142, 3.04, 'HOLD', .27, matte('#b3a67a', stains=.6), font=STEN)
    for s in (-1, 1):
        i = len(S.o); W = 1.14      # leaf hinged at x=0, extends +X
        for k in range(6): S.box(W/6*(k+.5), 0, .06, W/6-.01, .06, S.r.uniform(2.55, 2.8), p[S.r.randint(0, 2)], jit=.007)
        for z in (.35, 1.4, 2.4): S.box(W/2, -.05, z, W, .04, .13, r if z != 1.4 else wood('#4d3a28', .3)); S.bolts([(W/6*(k+.5), -.075, z+.065) for k in range(6)], steel(), .018, .016)
        S.box(W/2, -.045, 1.38, 1.5, .03, .11, wood('#4d3a28', .3), rot=(0, -.75*1, 0), cen=True) if 0 else None
        S.corr(W*.55, -.055, .5, .8, .85, m if s < 0 else r, pitch=.09); S.box(W*.4, -.07, 1.62, .55, .02, .6, metal(RE if s > 0 else YE, .6), rot=(0, .08*s, 0), dent=.02)
        S.box(W-.06, -.08, 1.3, .06, .05, .3, steel())
        M = Matrix.Translation((s*-1.17*-1 if s > 0 else -1.17, 0, 0))
        for o in S.o[i:]:
            A = o.matrix_world.copy()
            if s > 0: A = Matrix.Scale(-1, 4, (1, 0, 0))@A
            if op: A = Matrix.Rotation(1.38*(-1 if s > 0 else 1), 4, 'Z')@A
            o.matrix_world = M@A
    if not op: S.box(0, -.12, 1.05, 1.5, .1, .14, wood('#4d3a28', .3), jit=.01); [S.box(x, -.12, 1.0, .05, .16, .24, r) for x in (-.5, .5)]
@prop(3, 1)
def gate_big_closed(S): _gate(S, False)
@prop(3, 1)
def gate_big_open(S): _gate(S, True)
def _blast(S, op):
    H = 4.1; c = matte('#6b685f', .35, 3, stains=.6, bump=.7, stain='#3f3226', bd=.02); m = metal('#4a5150', .34, .8, scale=.8); d = metal('#33383a', .35, .8); hz = metal('#94782c', .5, .8); k = metal('#22221f', .3); R_ = emit('#e0301a', 1.8)
    for s in (-1, 1):
        extr(S, [(-.42, 0), (.45, 0), (.45, H), (-.22, H), (-.34, H-.35), (-.34, .5), (-.42, .35)], min(s*1.02, s*1.5), max(s*1.02, s*1.5), c, .02, 'yz'); [S.box(s*1.26, -.345, z, .49, .02, .025, matte('#3a362f'), bevel=0) for z in (1.3, 2.3, 3.3)]
        S.box(s*1.06, -.36, 0, .1, .1, 3.3, d, bevel=.015); S.bolts([(s*1.06, -.415, z) for z in np.arange(.15, 3.3, .22)], steel(), .02, .02)
        S.box(s*1.3, -.40, 2.55, .2, .1, .26, k); S.cyl(s*1.3, -.45, 2.68, .065, .07, R_, 'y'); S.pipe([(s*1.42, -.38, .02), (s*1.42, -.38, 3.7)], .03, rust()); S.pipe([(s*1.35, -.37, .02), (s*1.35, -.37, 2.5)], .018, metal(TE, .5))
    extr(S, [(-.36, 3.3), (.45, 3.3), (.45, H), (-.22, H), (-.36, H-.3)], -1.06, 1.06, c, .02, 'yz'); S.box(0, -.37, 3.26, 2.2, .1, .14, d, bevel=.015); S.bolts([(x, -.425, 3.33) for x in np.arange(-.95, 1, .19)], steel(), .02, .02)
    S.box(0, -.39, 3.48, 1.0, .06, .3, k, bevel=.015); S.text(0, -.424, 3.63, 'AUTHORITY SECTOR', .10, emit('#e09a38', .9), font=STEN); S.box(0, -.35, 0, 2.1, .3, .03, steel('#4a4842'))
    def half(s, x0):       # door half from the centre line (x=0) outwards to s*1.0, shifted by x0
        i = len(S.o); S.box(s*.5, -.1, .02, .995, .34, 3.26, m, bevel=.02)
        for z in (.55, 1.0, 2.6, 3.0): S.box(s*.5, -.3, z, .98, .07, .11, d, bevel=.015); S.bolts([(s*x, -.34, z+.055) for x in np.arange(.08, 1, .14)], steel(), .02, .02)
        S.box(s*.95, -.3, .5, .1, .07, 2.6, d, bevel=.015); S.box(s*.02, -.29, .02, .04, .05, 3.2, d, bevel=.01)
        n = 5
        for q in range(n):      # worn hazard chevrons
            extr(S, [(s*(q/n), .08), (s*((q+.5)/n), .08), (s*min(1, (q+1.0)/n), .44), (s*((q+.5)/n), .44)], -.285, -.275, hz if q % 1 == 0 else k, .002)
        for z in (1.35, 2.15): S.cyl(s*.78, -.33, z, .055, .36, steel('#8a897e'), 'x'); S.box(s*.6, -.32, z-.09, .1, .12, .18, d, bevel=.015)
        return i
    if op:
        for s in (-1, 1):
            i = len(S.o); S.box(s*.93, -.1, .02, .22, .34, 3.26, m, bevel=.02); [S.box(s*.90, -.3, z, .18, .07, .11, d, bevel=.015) for z in (.55, 1.0, 2.6, 3.0)]; [S.box(s*.8, -.1, z, .1, .2, .3, steel(), bevel=.02) for z in (.6, 1.55, 2.5)]
            S.box(s*.835, -.28, .08, .02, .02, .36, hz)
        S.box(0, .1, 3.2, 1.7, .5, .08, k); [S.box(x, -.05, 3.17, .3, .06, .04, emit('#d8301a', 1.4)) for x in (-.4, .4)]; S.box(0, -.05, .0, 1.7, .5, .02, metal('#4a4842', .5))
        S.text(1.27, -.352, 1.75, '2', .62, matte('#a8432c', .3, 7, stains=.6), font=STEN)
    else:
        for s in (-1, 1): half(s, 0)
        S.cyl(0, -.30, 1.80, .70, .08, d, 'y', seg=56, bevel=.02); S.cyl(0, -.345, 1.80, .62, .05, m, 'y', seg=56); S.bolts([(cos(a)*.66, -.35, 1.8+sin(a)*.66) for a in np.arange(0, 6.28, pi/8)], steel(), .024, .03)
        S.text(0, -.375, 1.80, '2', 1.12, metal('#b8ad90', .38, .8), depth=.012, font=STEN); torus(S, 0, -.37, 1.8, .57, .012, metal('#8a2f20', .4), 'y', 56)
@prop(3, 1)
def blast_door_big_closed(S): _blast(S, False)
@prop(3, 1)
def blast_door_big_open(S): _blast(S, True)

@prop(1, 1, rot=False, shadow=False)
def pump_island(S):
    """One metre of a filling-station island: a raised concrete slab with a kerb worn round. Laid flat in a row under
    the pumps (m.prop("pump_island", x, y, flat=True, solid=False)), so pumps never stand loose on the road."""
    c = matte('#8a877b', .32, 5, stains=.55, rough=.92, stain='#3b342a'); k = matte('#9a9482', .3, 7, stains=.35, rough=.9)
    S.box(0, 0, 0, 1.0, 1.0, .11, c, bevel=.03, dent=.004)
    for x, y, sx, sy in ((0, -.47, .98, .06), (0, .47, .98, .06), (-.47, 0, .06, .98), (.47, 0, .06, .98)): S.box(x, y, .0, sx, sy, .13, k, bevel=.018, dent=.003)
    for i in range(5): S.rock(S.r.uniform(-.35, .35), S.r.uniform(-.35, .35), .11, .03, .03, .008, matte('#5f5b50'), 1, .2, False)
