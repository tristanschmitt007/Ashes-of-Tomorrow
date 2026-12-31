"""The Registry behind the First Door: cold drawers, telephone cabins, the Ledger, the Press and the Session Hall."""
from art_env_lib import *
pi, sin, cos = math.pi, math.sin, math.cos
PAPER, OAK, BLACK = '#b3a884', '#4a3320', '#191a1b'
def brass(): return metal('#a5813f', .08, .5, .34, .55, dirt=.35)
def leather(c='#3a2018'): return matte(c, .30, 7, .4, .45, .3, .3, '#1a0f0a', .3, .008, .35)

def _tag(S, x, y, z, w=.13, h=.075, name=True):
    """a paper card on a string"""
    q = S.r.uniform(-.14, .14); S.cyl(x, y-.012, z+h*.5, .003, .055, matte('#8a7b58'), seg=5, bevel=0)
    S.box(x, y-.016, z-h*.5, w, .006, h, matte(PAPER, .18, dirt=.2, stains=.15), rot=(S.r.uniform(-.12, .02), q, 0), bevel=0)
    if name: [S.box(x-.01, y-.0215, z-h*.5+.018+i*.018, w*(.72 if i else .5), .002, .005, matte('#2a241c'), rot=(0, q, 0), bevel=0) for i in range(3)]

def _front(S, x, y, z, w, h, k):
    """the front of a drawer: enamel, a frosted window with a light behind it, a handle and the tag"""
    m = metal(('#6d7a74', '#697670', '#727f77')[k % 3], .22, .55, .5, dirt=.35); S.box(x, y, z, w, .07, h, m, bevel=.022)
    gw, gh = w*.52, h*.42; gz = z+h*.40
    S.box(x, y-.032, gz, gw+.07, .02, gh+.07, steel('#86877f', .35), bevel=.012)
    lit = S.r.random(); S.quad(x, y-.0445, gz+.035+gh/2, gw, gh, _ice(.62 if lit > .12 else .12, S.r.randrange(6)))
    S.box(x, y-.055, z+h*.20, w*.42, .035, .035, steel('#9a9a92', .3), bevel=.014); [S.box(x+s*w*.17, y-.04, z+h*.20, .03, .04, .03, steel('#86877f', .3)) for s in (-1, 1)]
    S.box(x+w*.36, y-.037, gz+gh*.55, .07, .008, .05, brass(), bevel=.003); S.cyl(x+w*.36, y-.037, gz+.02, .011, .016, emit('#7fd6ff' if lit > .12 else '#c8452a', 2.2), 'y')
    _tag(S, x-w*.30, y-.05, z+h*.20-.015)
    for i in range(5): S.rock(x+S.r.uniform(-.5, .5)*w, y-.036, z+S.r.uniform(0, .02), S.r.uniform(.04, .11), .014, S.r.uniform(.008, .022), _frost(), 2, .3, False)

@cached
def _ice(e, v=0):
    """frost on a lit pane: the light of the drawer, crystals from the rim"""
    n = NT('ice'); uv = n.node('TexCoord').outputs['UV']; s = n.node('SeparateXYZ', {0: uv}); u, w = s.outputs[0], s.outputs[1]
    ed = n.ma('MAXIMUM', n.ma('ABSOLUTE', n.ma('SUBTRACT', u, .5)), n.ma('ABSOLUTE', n.ma('SUBTRACT', w, .5)))
    cr = n.noise(uv, 9, 6, .72, 1.2); f = n.step(n.add(ed, n.mul(cr, .34)), .42, .66)
    fc = n.vm('LENGTH', n.vm('MULTIPLY', n.vm('SUBTRACT', uv, (.5+.09*sin(v*2.4), .40+.05*cos(v*4.1), 0)), (2.5+.3*sin(v), 1.5, 0))); sh = n.mul(n.step(n.add(fc, n.mul(cr, .22)), .60, .30), .62)            # somebody's face, asleep
    c = n.mix(n.mix(srgb('#1c4048'), srgb('#8b857c'), sh), srgb('#b4ced4'), f); g = n.mul(n.add(.25, n.mul(f, .55)), e)
    return n.bsdf(c, .25, 0, n.bump(cr, .01, .5), n.mix(n.mix(srgb('#3f9fb8'), srgb('#35403f'), sh), srgb('#8fc4d2'), f), g, spec=.6)
def _frost(): return matte('#9fb0b3', .25, 22, .7, .85, .15, .25, '#7f9196', .4)

def _bank(S, kind):
    W, H = 2.94, 2.62; b = metal('#4e5854', .28, .5, dirt=.5)
    S.box(0, .06, .12, W, .80, H-.12, b, bevel=.02); S.box(0, .02, 0, W, .86, .13, metal('#33383a', .3), bevel=.01); S.box(0, .04, H, W, .84, .16, metal('#5c6660', .3), bevel=.02)
    cw, ch = W/3, (H-.22)/4
    for j in range(4):
        for i in range(3): _front(S, -W/2+(i+.5)*cw, -.355, .17+j*ch, cw-.05, ch-.05, i+j*2+(kind == 'b'))
    S.pipe([(-W/2+.1, .1, H+.27), (W/2-.1, .1, H+.27)], .055, metal('#6f7f86', .3)); S.pipe([(-W/2+.1, -.12, H+.24), (W/2-.1, -.12, H+.24)], .032, steel('#8d8f88'))
    for x in (-1.1, 0, 1.1): S.box(x, 0, H+.15, .07, .40, .20, metal('#33383a', .3)); torus(S, x+.3, .1, H+.27, .062, .012, brass(), 'x', 20, 6)
    S.box(-.98, -.43, H+.035, .62, .02, .10, metal('#23282a', .1), bevel=.004); S.text(-.98, -.444, H+.083, {'a': 'A 001-108', 'b': 'A 109-216'}[kind], .072, matte('#c9c3a6'), depth=.002)
    for i in range(7): x = S.r.uniform(-1.35, 1.35); S.rock(x, -.43+S.r.uniform(-.01, .01), 0, S.r.uniform(.03, .08), S.r.uniform(.02, .035), S.r.uniform(.008, .016), _frost(), 3, .4, False)      # (a few crumbs: a whole row looked like a cut edge)
@prop(3, 1)
def rg_drawers(S): _bank(S, 'a')
@prop(3, 1)
def rg_drawers_b(S): _bank(S, 'b')

@prop(1, 2)
def rg_drawer_open(S):
    """the two hundred and twelfth: drawn out, made up, empty"""
    b = metal('#4e5854', .28, .5, dirt=.5); S.box(0, .56, 0, .96, .80, 2.0, b, bevel=.02); S.box(0, .56, 2.0, .98, .84, .10, metal('#5c6660', .3), bevel=.02)
    _front(S, 0, .145, .10, .86, .52, 0); _front(S, 0, .145, 1.38, .86, .52, 1)
    S.box(0, .15, .72, .84, .04, .58, matte('#050708', .1, dirt=0), bevel=0); S.box(0, .13, .80, .70, .01, .42, emit('#123c48', .7))
    m = metal('#6d7a74', .22, .55, .5, dirt=.35); st = steel('#8a8b84', .32)
    [S.box(sx*.36, -.30, .74, .04, .92, .05, st) for sx in (-1, 1)]; S.box(0, -.32, .78, .74, .98, .05, m); [S.box(sx*.37, -.32, .80, .03, .98, .17, m, bevel=.01) for sx in (-1, 1)]
    S.box(0, -.31, .825, .66, .92, .09, matte('#a9aea6', .15, 6, .5, .9, .2, .2, '#7d8684', .3), dent=.016, bevel=.03); S.box(0, .02, .90, .44, .22, .07, matte('#b9bcb2', .12, dirt=.15), dent=.02, bevel=.03, taper=.86)
    def sh(u, v): x = (u-.5)*.72; y = -.74+v*.34; return (x, y, .925+.022*mnoise.noise((x*7, y*9, 2))+.03*(v > .8)*sin(v*30))
    S.grid(sh, 24, 14, matte('#8f9a98', .2, dirt=.2), thick=.012)
    S.box(0, -.83, .64, .84, .06, .46, m, bevel=.02); S.box(0, -.875, .80, .38, .035, .035, steel('#9a9a92', .3), bevel=.014); _tag(S, .0, -.885, .79, .24, .14)
    S.box(.30, -.865, .98, .10, .01, .06, brass(), bevel=.003); S.cyl(-.32, -.865, 1.0, .013, .018, emit('#ffb13a', 2.4), 'y'); S.cyl(0, -.40, 0, .05, .76, st)
    [S.rock(S.r.uniform(-.4, .4), .12, S.r.uniform(.70, .74), .16, .05, .03, _frost(), 2, .3, False) for _ in range(8)]

def _cabin(S, no, lit):
    w = wood('#5b3a22', .3, .35); d = wood('#432a18', .25, .4); g = glass('#8ea49a' if not lit else '#e6d3a0', .30, '#ffcf82' if lit else None, .22 if lit else 0)
    S.box(0, .0, 0, .92, .92, .09, d); S.box(0, 0, 2.22, .96, .96, .16, d, bevel=.02); S.box(0, 0, 2.38, .84, .84, .06, w)
    S.box(0, .42, .09, .88, .05, 2.13, w); [S.box(sx*.43, sy*.43, .09, .07, .07, 2.13, d) for sx in (-1, 1) for sy in (-1, 1)]
    for sx in (-1, 1): S.box(sx*.43, 0, .09, .04, .80, .82, w); S.box(sx*.43, 0, .91, .012, .78, 1.25, g, bevel=0); [S.box(sx*.43, 0, z, .05, .80, .04, d) for z in (.90, 1.52, 2.10)]
    S.box(0, .37, 1.12, .24, .10, .34, matte(BLACK, .2, rough=.4, spec=.5), bevel=.02); S.cyl(0, .305, 1.26, .062, .015, steel('#a09c8c', .3), 'y', cen=True); S.box(-.17, .33, 1.18, .05, .06, .22, matte(BLACK, .2, rough=.35, spec=.5), bevel=.02)
    S.pipe([(-.17, .33, 1.18), (-.12, .25, .95), (0, .33, 1.08)], .008, matte(BLACK)); S.box(.20, .30, .98, .30, .22, .03, d); S.box(.2, .28, 1.01, .2, .15, .04, matte(PAPER, dirt=.3), rot=(0, 0, .2))
    if lit:
        S.cyl(0, .05, 2.17, .10, .05, emit('#ffd58c', 3.2)); [S.box(-.40+i*.055, -.38-.10*(i % 2), .10, .05, .05, 2.05, w, rot=(0, 0, .5 if i % 2 else -.5)) for i in range(3)]      # folded open
    else:
        for i in range(2):
            x = -.20+i*.40; S.box(x, -.43, .10, .38, .035, .80, w); S.box(x, -.43, .90, .32, .012, 1.22, g, bevel=0); [S.box(x+q*.18, -.43, .10, .035, .04, 2.05, d) for q in (-1, 1)]; [S.box(x, -.43, z, .38, .04, .04, d) for z in (.90, 1.52, 2.10)]
        S.box(.05, -.465, 1.05, .02, .03, .14, brass())
    S.box(0, -.485, 2.24, .30, .02, .12, brass(), bevel=.006); S.text(0, -.497, 2.30, no, .095, matte('#1c1710'), depth=.003)
@prop(1, 1)
def rg_cabin(S): _cabin(S, '209', False)
@prop(1, 1)
def rg_cabin_b(S): _cabin(S, '211', False)
@prop(1, 1)
def rg_cabin_213(S): _cabin(S, '213', True)

def _mic(S, x, y, z):
    S.cyl(x, y, z, .05, .025, matte(BLACK, rough=.4)); S.pipe([(x, y, z), (x, y+.01, z+.18), (x, y-.05, z+.29)], .007, steel('#77766e'), .06); S.cyl(x, y-.075, z+.285, .020, .06, steel('#3a3a38', .5), 'y', cen=True)
@prop(3, 1)
def rg_table(S):
    """a third of the long table of the Session Hall; the public sees the panelled front"""
    o, d = wood(OAK, .25, .3), wood('#33220f', .2, .35); S.box(0, .02, .74, 3.0, .86, .07, o, bevel=.012); S.box(0, .02, .812, 2.94, .66, .006, leather('#24382c'), bevel=0)
    S.box(0, -.30, .08, 3.0, .05, .66, o); S.box(0, -.29, 0, 3.0, .10, .10, d); S.box(0, -.33, .67, 3.0, .04, .07, d)
    for i in range(4): x = -1.125+i*.75; S.box(x, -.335, .15, .60, .02, .46, d, bevel=.008); S.box(x, -.348, .19, .52, .02, .38, o, bevel=.016)
    [S.box(-1.5+i*.75, -.345, .08, .06, .05, .64, d) for i in range(5)]; [S.box(s*1.45, .05, 0, .08, .66, .74, d) for s in (-1, 1)]
    for i in range(3):
        x = -1.0+i; _mic(S, x, .06, .818); S.box(x+.03, .28, .819, .34, .24, .006, matte(PAPER, .15, dirt=.2), rot=(0, 0, S.r.uniform(-.1, .1)), bevel=0); S.box(x, -.20, .818, .30, .07, .055, d, bevel=.01); S.box(x, -.238, .826, .26, .004, .036, brass(), bevel=.002)
    for x in (-.5, .5): S.cyl(x, .12, .818, .07, .02, brass()); S.pipe([(x, .12, .83), (x, .12, 1.12)], .010, brass()); S.box(x, .09, 1.10, .30, .13, .075, _bankers(), bevel=.03, taper=.7); S.box(x, .09, 1.092, .26, .09, .01, emit('#ffd98e', 2.2), bevel=0)
def _bankers():
    n = NT('bankers'); return n.bsdf(srgb('#1f5a38'), .18, 0, None, srgb('#2f8a52'), .28, spec=.8)

def _seat(S, chief):
    d, l = wood('#33220f', .2, .35), leather('#3b1f17' if not chief else '#20342a'); hi = 1.32 if not chief else 1.62
    for sx in (-1, 1): S.box(sx*.27, -.24, 0, .06, .06, .66, d); S.box(sx*.27, .26, 0, .06, .06, hi, d, rot=(-.05, 0, 0)); S.box(sx*.29, 0, .64, .07, .58, .05, d, bevel=.018); S.box(sx*.27, 0, .12, .035, .48, .035, d)
    S.box(0, 0, .36, .58, .56, .07, d); S.box(0, -.01, .42, .50, .50, .09, l, dent=.012, bevel=.03)
    S.box(0, .285, .56, .50, .07, hi-.70, l, rot=(-.05, 0, 0), dent=.010, bevel=.03); S.box(0, .32, hi-.14, .62, .07, .14, d, bevel=.03); [S.bolts([(sx*.235, .235, z) for z in np.arange(.62, hi-.2, .09)], brass(), .010) for sx in (-1, 1)]
    if chief: S.box(0, .285, hi, .40, .06, .16, d, bevel=.04); S.box(0, .245, hi-.105, .36, .012, .085, brass(), bevel=.004); S.text(0, .236, hi-.062, 'PRESIDING', .050, matte('#1c1710'), depth=.003); [S.cyl(sx*.30, .30, hi-.02, .035, .09, brass()) for sx in (-1, 1)]
@prop(1, 1)
def rg_chair(S): _seat(S, False)
@prop(1, 1)
def rg_chair_chief(S): _seat(S, True)

@prop(2, 1)
def rg_clerk(S):
    """the clerk's desk: a green screen, the seals' sockets, a telephone with its receiver off the hook"""
    o, d = wood(OAK, .25, .3), wood('#33220f', .2, .35); S.box(0, 0, .74, 1.8, .80, .06, o); S.box(0, -.34, .06, 1.76, .05, .68, d); S.box(0, 0, 0, 1.7, .66, .08, d); [S.box(s*.84, 0, .08, .06, .70, .66, d) for s in (-1, 1)]
    for x in (-.55, 0, .55): S.box(x, -.37, .16, .46, .02, .48, o, bevel=.014)
    b = metal('#59625a', .2, .5, dirt=.35); S.box(-.35, .10, .80, .62, .50, .46, b, bevel=.04); S.box(-.35, -.155, .85, .50, .03, .36, matte('#15181a', rough=.4), bevel=.02); S.quad(-.35, -.173, 1.03, .43, .30, screen('#7dffa0', 1.7)); S.box(-.35, -.24, .80, .52, .16, .035, matte('#77745f', .2, rough=.5), rot=(.08, 0, 0))
    S.box(.42, -.12, .80, .46, .24, .03, brass(), bevel=.008); [(S.cyl(.42+(i-1)*.15, -.12, .826, .058, .012, matte('#0d0d0c'), seg=26), torus(S, .42+(i-1)*.15, -.12, .838, .058, .007, steel('#b1a987', .3), 'z', 26, 6)) for i in range(3)]
    k = matte(BLACK, .2, rough=.35, spec=.5); S.box(.62, .20, .80, .24, .22, .10, k, bevel=.03, taper=.8); S.cyl(.62, .13, .87, .05, .02, steel('#a09c8c', .3)); [S.box(.62+s*.10, .22, .90, .03, .06, .035, k) for s in (-1, 1)]
    S.limb([(.24, .20, .83), (.10, .17, .845), (-.0, .15, .83)], [.034, .02, .034], k, 12); S.pipe([(.24, .20, .83), (.34, .30, .81), (.52, .24, .84)], .008, k)
    S.box(.05, .02, .80, .24, .32, .012, matte(PAPER, dirt=.2), rot=(0, 0, .15))

@prop(2, 1)
def rg_ledger(S):
    """the Ledger: drawers of black glass with brass plates"""
    d = metal('#2a2d30', .12, .4, .4, dirt=.25); S.box(0, .08, 0, 1.98, .74, 2.30, d, bevel=.02); S.box(0, .06, 2.30, 2.0, .80, .10, metal('#3b3f42', .15), bevel=.02); S.box(0, .04, 0, 2.0, .80, .10, metal('#1f2224', .2), bevel=.01)
    n = NT('blackglass'); gl = n.bsdf(srgb('#07090b'), .08, 0, None, srgb('#0d2a33'), .35, spec=.9)
    for j in range(7):
        for i in range(4):
            x, z = -.735+i*.49, .16+j*.303; S.box(x, -.30, z, .455, .05, .27, gl, bevel=.012); S.box(x, -.332, z+.16, .20, .012, .055, brass(), bevel=.004); S.box(x, -.3405, z+.18, .13, .002, .009, matte('#1c1710'), bevel=0); S.cyl(x, -.345, z+.075, .016, .03, brass(), 'y')
            if S.r.random() < .55: S.box(x+.17, -.329, z+.05, .018, .006, .018, emit('#8fe0ff', 2.0), bevel=0)
    S.box(0, -.28, 2.335, .5, .02, .035, emit('#4f9fb8', .8), bevel=0)

@prop(2, 1)
def rg_files(S):
    """the clerks' paper copy of everything"""
    m = metal('#5a6058', .35, .5); [S.box(x, 0, 0, .05, .66, 2.55, m, bevel=.006) for x in (-.96, 0, .96)]; S.box(0, .31, 0, 1.9, .02, 2.55, metal('#454b45', .35))
    for j in range(7):
        z = .06+j*.41; S.box(0, 0, z-.03, 1.92, .66, .03, m, bevel=.004)
        if j == 6: break
        for side in (-1, 1):
            x = side*.48-.42
            while x < side*.48+.38:
                w = S.r.uniform(.035, .085); h = S.r.uniform(.27, .33); c = S.r.choice(('#8c7f60', '#7a6d50', '#6c4a38', '#59624f', '#a0946f', '#5a5146'))
                if S.r.random() < .10: x += w*1.8; continue
                S.box(x+w/2, S.r.uniform(-.06, .0), z, w-.006, .46, h, matte(c, .25, dirt=.3), rot=(0, S.r.uniform(-.05, .05), 0), bevel=.004, jit=.003)
                if S.r.random() < .5: S.box(x+w/2, -.275, z+h*.55, w*.6, .012, .07, matte('#c2b894', dirt=.15), bevel=0)
                x += w
    for i in range(3): S.box(-.5+i*.5, S.r.uniform(-.1, .1), 2.50, .36, .28, .16+.05*i, matte('#8a7a58', dirt=.4), rot=(0, 0, S.r.uniform(-.3, .3)))

@prop(2, 2)
def rg_press(S):
    """the Proof Press: a bed of type under a lid of type; it closes over a sleeper like a book"""
    b = metal('#3f4644', .22, .6, .42, dirt=.35); st = steel('#7f7f77', .3); S.box(0, -.10, 0, 1.86, 1.26, .20, metal('#2b2f2f', .3), bevel=.02); S.box(0, -.10, .20, 1.74, 1.10, .46, b, bevel=.03)
    S.box(0, -.10, .66, 1.80, 1.16, .07, st, bevel=.012); S.box(0, -.10, .725, 1.62, .98, .02, matte('#0d0f10', rough=.4), bevel=0)
    def type_(cx, cy, cz, rot, seed):
        r = random.Random(seed); i0 = len(S.o)
        for j in range(12):
            for i in range(21): S.box(-.77+i*.077, -.445+j*.081, 0, .066, .068, r.uniform(.018, .040), (st, brass(), steel('#5b5b55', .3))[r.randrange(5) % 3 if r.random() < .4 else 0], bevel=.004)
        S.group(i0, loc=(cx, cy, cz), rot=rot)
    type_(0, -.10, .735, (0, 0, 0), 4)
    a = math.radians(68); hy, hz = .50, .82                                                  # the lid stands open on its hinge
    i0 = len(S.o); S.box(0, 0, 0, 1.80, 1.10, .16, b, bevel=.03); S.box(0, 0, .16, 1.5, .8, .06, metal('#4d5653', .2), bevel=.02); [S.cyl(x, y, .22, .035, .05, brass()) for x in (-.6, 0, .6) for y in (-.25, .25)]
    S.group(i0, loc=(0, -.57, 0)); S.group(i0, rot=(-a, 0, 0)); S.group(i0, loc=(0, hy, hz))
    i1 = len(S.o); r = random.Random(8); [S.box(-.77+i*.077, -.57-.445+j*.081, -.035, .066, .068, r.uniform(.020, .040), st if r.random() < .8 else brass(), bevel=.004) for j in range(12) for i in range(21)]; S.group(i1, rot=(-a, 0, 0)); S.group(i1, loc=(0, hy, hz))
    for sx in (-1, 1): S.cyl(sx*.86, .50, .82, .09, .12, st, 'x', cen=True); S.box(sx*.88, .52, 0, .14, .30, .86, b, bevel=.02); S.pipe([(sx*.80, .70, .10), (sx*.80, .74, .9), (sx*.62, .62, 1.5)], .035, brass(), .1)
    S.box(-.62, -.76, .30, .42, .06, .26, metal('#59625a', .2), bevel=.01); S.quad(-.62, -.792, .45, .34, .18, screen('#7dffa0', 1.5)); S.box(.35, -.75, .36, .62, .02, .10, brass(), bevel=.004); S.text(.35, -.763, .41, 'PROOF PRESS', .066, matte('#1c1710'), depth=.003)
    for i in range(5): S.pipe([(-.7+i*.35, .60, .3), (-.7+i*.35, .85, .5), (-.6+i*.30, .92, .02)], .022, matte('#1d1c1a'), .1)

def _office(S, st):
    fr = wood('#4d5b43', .2, .35); wl = matte('#8d8672', stains=.4); gr = wood('#56694b', .15, .3, .7)
    for s in (-1, 1): S.box(s*.467, 0, 0, .112, .3, 2.12, fr); S.box(s*.45, -.157, 0, .11, .02, 2.16, fr)
    S.box(0, 0, 2.1, 1.024, .3, .1, fr); S.box(0, 0, 2.2, 1.024, .29, .4, wl, bevel=.004); S.box(0, -.157, 2.1, 1, .02, .12, fr)
    i = len(S.o); S.box(0, 0, .02, .8, .045, 2.06, gr, bevel=.006)
    for z, h in ((.16, .72), (1.02, .92)): S.box(0, -.028, z, .60, .015, h, wood('#4f6145', .15, .3, .7), bevel=.008); S.box(0, -.036, z+.05, .50, .015, h-.10, gr, bevel=.014)
    S.cyl(.33, -.065, 1.0, .030, .06, brass(), 'y', cen=True); S.cyl(.33, -.03, 1.0, .042, .012, brass(), 'y', cen=True); S.cyl(.33, -.032, .90, .010, .01, matte('#0d0d0c'), 'y', cen=True); [S.cyl(-.4, -.02, z, .020, .12, brass(), bevel=.004) for z in (.25, 1., 1.75)]
    if st == 'closed': S.group(i, loc=(0, -.02, 0))
    else: S.group(i, loc=(.4, 0, 0)); S.group(i, loc=(-.4, .13, 0), rot=(0, 0, 1.42)); S.box(0, 0, 0, .82, .28, .012, wood('#4a3827', .3), bevel=.003)
@prop(1, 1)
def door_office_closed(S): _office(S, 'closed')
@prop(1, 1)
def door_office_open(S): _office(S, 'open')

def _woken(S, kind, out):
    """the same bank after the town got up: the lights behind the panes are off, some drawers stand open and empty, meltwater on the floor"""
    W, H = 2.94, 2.62; b = metal('#4e5854', .28, .5, dirt=.5); dk = matte('#07090a', .1, dirt=0); st = steel('#8a8b84', .32); r = S.r
    S.box(0, .06, .12, W, .80, H-.12, b, bevel=.02); S.box(0, .02, 0, W, .86, .13, metal('#33383a', .3), bevel=.01); S.box(0, .04, H, W, .84, .16, metal('#5c6660', .3), bevel=.02)
    cw, ch = W/3, (H-.22)/4
    for j in range(4):
        for i in range(3):
            x, z = -W/2+(i+.5)*cw, .17+j*ch; w, h = cw-.05, ch-.05; d = out.get((i, j), 0)
            if d:
                S.box(x, -.335, z+.02, w-.03, .012, h-.04, dk, bevel=0)
                m = metal('#6d7a74', .22, .55, .5, dirt=.35); [S.box(x+s*(w/2-.03), -.33-d/2, z+.05, .025, d, .17, m, bevel=.006) for s in (-1, 1)]; S.box(x, -.33-d/2, z+.03, w-.06, d, .03, st)
                S.box(x, -.33-d/2, z+.06, w-.12, d-.03, .07, matte('#a9aea6', .15, 6, .5, .9, .2, .2, '#7d8684', .3), dent=.014, bevel=.02)
                q = r.uniform(0, 9)
                def sh(u, v, x=x, z=z, d=d, w=w, q=q): X = (u-.5)*(w-.14); Y = -.35-v*(d-.05); return (x+X, Y, z+.135+.035*mnoise.noise((X*6+q, Y*8, q))+.05*max(0, sin(v*5+u*3+q))*(1-abs(2*u-1)))
                S.grid(sh, 26, 18, matte('#94a09d', .2, dirt=.2), thick=.010)
            y = -.355-d; _dark_front(S, x, y, z, w, h, i+j*2+(kind == 'b'))
    S.pipe([(-W/2+.1, .1, H+.27), (W/2-.1, .1, H+.27)], .055, metal('#6f7f86', .3)); S.pipe([(-W/2+.1, -.12, H+.24), (W/2-.1, -.12, H+.24)], .032, steel('#8d8f88'))
    for x in (-1.1, 0, 1.1): S.box(x, 0, H+.15, .07, .40, .20, metal('#33383a', .3)); torus(S, x+.3, .1, H+.27, .062, .012, brass(), 'x', 20, 6)
    S.box(-.98, -.43, H+.035, .62, .02, .10, metal('#23282a', .1), bevel=.004); S.text(-.98, -.444, H+.083, {'a': 'A 001-108', 'b': 'A 109-216'}[kind], .072, matte('#c9c3a6'), depth=.002)
    wet = matte('#141a1b', .1, rough=.05, spec=.9, dirt=0)
    for i in range(7): S.rock(r.uniform(-1.3, 1.3), -.52+r.uniform(-.08, .10), 0, r.uniform(.14, .34), r.uniform(.07, .16), .006, wet, 3, .25, False)

def _dark_front(S, x, y, z, w, h, k):
    """a front whose light is off: the pane is thawed, wet and black, the lamp on the plate is green, the tag has been turned over"""
    m = metal(('#6d7a74', '#697670', '#727f77')[k % 3], .22, .55, .5, dirt=.35); S.box(x, y, z, w, .07, h, m, bevel=.022); gw, gh = w*.52, h*.42; gz = z+h*.40
    S.box(x, y-.032, gz, gw+.07, .02, gh+.07, steel('#86877f', .35), bevel=.012); S.box(x, y-.040, gz+.035, gw, .008, gh, matte('#10191b', .15, rough=.12, spec=.9, dirt=.1), bevel=0)
    for i in range(5): q = x+S.r.uniform(-.45, .45)*gw; l = S.r.uniform(.03, gh*.9); S.box(q, y-.0455, gz+.035, S.r.uniform(.006, .014), .002, l, matte('#33474a', .1, rough=.1, spec=.8), bevel=0)
    S.box(x, y-.055, z+h*.20, w*.42, .035, .035, steel('#9a9a92', .3), bevel=.014); [S.box(x+s*w*.17, y-.04, z+h*.20, .03, .04, .03, steel('#86877f', .3)) for s in (-1, 1)]
    S.box(x+w*.36, y-.037, gz+gh*.55, .07, .008, .05, brass(), bevel=.003); S.cyl(x+w*.36, y-.037, gz+.02, .011, .016, emit('#8dff9a', 1.6), 'y'); _tag(S, x-w*.30, y-.05, z+h*.20-.015, name=S.r.random() < .5)

@prop(3, 1)
def rg_drawers_woken(S): _woken(S, 'a', {(0, 0): .34, (1, 1): .42, (2, 0): .22, (2, 2): .30})
@prop(3, 1)
def rg_drawers_woken_b(S): _woken(S, 'b', {(0, 1): .38, (1, 0): .28, (2, 1): .18, (0, 2): .24, (1, 3): .20})
