"""Doors, furniture, medical, electronics, containers."""
from art_env_lib import *
pi = math.pi
OL, GR, TE, YE, RE, CR, DK = '#59604a', '#5f6566', '#4c6b60', '#8a7338', '#6e3024', '#8f8871', '#3a3b38'
def UP(t=0): return (pi/2-t, 0, 0)          # panel facing -Y, tilted back by t

# ------------------------------------------------ doors
E_ = .012
def _frame(S, kind):
    if kind == 'wood':
        m = wood('#5a412c', .3); wl = matte('#8d8672', stains=.5)
        for s in (-1, 1): S.box(s*(.455+E_/2), 0, 0, .09+E_, .3, 2.12, m)
        S.box(0, 0, 2.1, 1+2*E_, .3, .1, m); S.box(0, 0, 2.2, 1+2*E_, .29, .4, wl, bevel=.004)
        for s in (-1, 1): S.box(s*.44, -.155, 0, .1, .02, 2.16, m); 
        S.box(0, -.155, 2.1, 1, .02, .12, m)
    elif kind == 'metal':
        m = metal('#4d5450', .45); h = metal('#5a5f55', .5)
        for s in (-1, 1): S.box(s*(.45+E_/2), 0, 0, .1+E_, .3, 2.14, m)
        S.box(0, 0, 2.12, 1+2*E_, .3, .48, h, bevel=.006); S.box(0, -.155, 2.14, 1, .02, .05, m)
        S.bolts([(x, -.155, 2.5) for x in (-.4, -.2, 0, .2, .4)], steel(), .014)
        S.box(0, -.17, 2.26, .34, .03, .12, metal('#7a6a3a', .4)); S.box(.28, -.17, 2.29, .07, .05, .06, emit('#c23a22', .8))
    else:
        m = metal('#4b4e49', .4); c = matte('#77736a')
        for s in (-1, 1):
            S.box(s*(.44+E_/2), 0, 0, .12+E_, .34, 2.17, m, bevel=.02); S.box(s*.43, -.19, 0, .08, .06, 2.3, metal('#7d6a33', .5)); S.bolts([(s*.46, -.175, z) for z in (.2, .6, 1, 1.4, 1.8, 2.2)], steel(), .018)
        S.box(0, 0, 2.16, 1+2*E_, .34, .44, m, bevel=.02); S.bolts([(x, -.175, 2.5) for x in (-.3, -.1, .1, .3)], steel(), .018)
        S.box(0, -.2, 2.25, .3, .06, .13, metal(DK, .3)); S.box(0, -.235, 2.275, .22, .02, .07, emit('#e08a28', 1.1))

def _leaf(S, kind):
    """leaf in place, hinge at x=-.4"""
    i0 = len(S.o)
    if kind == 'wood':
        for k in range(5): S.box(-.328+k*.164, 0, .02, .158, .045, 2.06, wood(('#6d4d32', '#64462d', '#75563a')[k % 3], .4), bevel=.006, jit=.002)
        for z in (.28, 1.72): S.box(0, -.035, z, .8, .03, .14, wood('#543b27', .3))
        S.box(0, -.033, 1.0, .06, .02, 1.02, wood('#543b27', .3), rot=(0, .82, 0)) if 0 else None
        S.box(.31, -.045, .98, .07, .02, .2, rust(.1)); S.cyl(.31, -.075, 1.1, .024, .05, steel(), 'y'); [S.box(-.28, -.052, z+.04, .26, .012, .05, rust(.2)) for z in (.28, 1.72)]
        S.box(.05, -.04, 1.42, .3, .02, .16, wood('#7a6a50', .3, gray=.3), rot=(0, .07, 0))
    elif kind == 'metal':
        m = metal('#5b6a5e', .42, .6); S.box(0, 0, .02, .8, .05, 2.08, m, dent=.006, bevel=.008)
        for z, h in ((.2, .62), (.98, .28)): S.box(0, -.03, z, .62, .015, h, m, bevel=.006)
        S.box(0, -.032, 1.5, .4, .03, .3, metal(DK, .4)); [S.box(-.13+i*.065, -.05, 1.52, .018, .015, .26, steel()) for i in range(5)]
        S.box(.32, -.045, .98, .08, .03, .22, steel('#55534c')); S.pipe([(.32, -.05, 1.12), (.32, -.1, 1.12), (.2, -.1, 1.12)], .013, steel())
        [S.cyl(-.4, -.02, z, .022, .14, steel(), bevel=.004) for z in (.25, 1., 1.75)]
    else:
        m = metal('#565b54', .38, .7); S.box(0, 0, 0, .8, .14, 2.18, m, bevel=.02)
        for z in (.12, .66, 1.2, 1.74): S.box(0, -.085, z, .7, .05, .10, metal('#474b45', .4), bevel=.01)
        for x in (-.31, .31): S.box(x, -.085, .1, .1, .05, 1.98, metal('#474b45', .4), bevel=.01); S.bolts([(x, -.115, z) for z in (.17, .44, .71, .98, 1.25, 1.52, 1.79)], steel(), .02, .02)
        torus(S, 0, -.17, 1.04, .15, .018, metal(RE, .4)); S.cyl(0, -.13, 1.04, .035, .12, steel(), 'y'); [S.cyl(0, -.17, 1.04, .011, .3, steel(), 'x', rot=(0, a, 0)) for a in (.3, 1.35, 2.4)]
    return i0

def _door(kind, st):
    def f(S):
        _frame(S, kind)
        if st == 'closed': i = _leaf(S, kind); S.group(i, loc=(0, -.02 if kind != 'blast' else 0, 0))
        elif kind == 'blast':       # leaf slid sideways into the jamb, only the edge shows; floor and head tracks
            m = metal('#474b45', .4); S.box(-.33, .02, 0, .14, .14, 2.16, m, bevel=.02); S.box(-.33, -.06, .6, .1, .04, .9, metal(YE, .5)); S.bolts([(-.33, -.09, z) for z in (.3, 1.7, 1.95)], steel(), .02, .02)
            S.box(0, 0, 0, .8, .2, .015, steel('#4a4842'), bevel=.004)
        else:
            i = _leaf(S, kind); S.group(i, loc=(.4, 0, 0)); S.group(i, loc=(-.4, .13, 0), rot=(0, 0, 1.42)); S.box(0, 0, 0, .82, .28, .012, wood('#4a3827', .3) if kind == 'wood' else steel('#4a4842'), bevel=.003)
    f.__name__ = f'door_{kind}_{st}'; return f
for k in ('wood', 'metal', 'blast'):
    for s in ('closed', 'open'): prop(1, 1)(_door(k, s))

# ------------------------------------------------ beds, seats, tables
def _matt(S, x, y, z, w, d, col, t=.13, blanket=None):
    """mattress with sag, pillow, crumpled blanket. head at -X end"""
    m = matte(col, .35, 5, stains=.6, bump=.6, dirt=.3)
    S.box(x, y, z, w, d, t, m, dent=.022, bevel=.03)
    S.box(x-w/2+.17, y, z+t-.01, .26, d*.62, .09, matte('#8c8670', .3, stains=.5), dent=.03, bevel=.035, taper=.86, rot=(0, 0, .08))
    if blanket:
        b = matte(blanket, .4, 7, stains=.4, dirt=.4); off = S.r.uniform(0, 50)
        def f(u, v):
            px = x-w*.12+u*w*.6; q = (v-.5)*(d+.30); zz = z+t+.018+.022*mnoise.noise((px*5+off, q*5, 0))+.012*mnoise.noise((px*14+off, q*12, 0)); e = abs(q)-d/2
            if e > 0: zz -= e*1.5; q = math.copysign(d/2+.02+.015*mnoise.noise((px*8, off, 0)), q)
            return (px+.05*mnoise.noise((off, v*4, 0)), y+q, zz)
        S.grid(f, 34, 26, b, thick=.015)
@prop(2, 1)
def bed(S):
    m = metal('#4e4a42', .6)
    for x, h in ((-.92, .92), (.92, .66)):
        for y in (-.4, .4): S.cyl(x, y, 0, .024, h, m, seg=12); S.rock(x, y, h+.02, .035, .035, .035, m, 2, 0, False)
        for z in (h-.05, h-.33): S.pipe([(x, -.4, z), (x, .4, z)], .014, m)
        for y in (-.24, -.08, .08, .24): S.pipe([(x, y, h-.33), (x, y, h-.05)], .009, m)
    for y in (-.4, .4): S.box(0, y, .3, 1.84, .03, .06, m)
    _matt(S, 0, 0, .33, 1.78, .78, '#9a9076', .15, '#5d4634')
@prop(2, 1)
def bed_hospital(S):
    m = metal('#8d9187', .3); w = matte('#a5a594', .2, stains=.35)
    for x in (-.8, .8):
        for y in (-.34, .34): torus(S, x, y, .06, .045, .016, matte('#26241f')); S.pipe([(x, y, .06), (x, y, .42)], .016, m)
    S.pipe([(-.8, -.34, .2), (.8, .34, .2)], .013, m); S.pipe([(-.8, .34, .2), (.8, -.34, .2)], .013, m); S.box(0, 0, .42, 1.8, .76, .05, m)
    i = len(S.o); _matt(S, 0, 0, .47, 1.78, .72, '#a3a18e', .12, '#7d9489')
    for x, h in ((-.93, 1.02), (.93, .82)): S.pipe([(x, -.38, .3), (x, -.38, h), (x, .38, h), (x, .38, .3)], .018, m, .1); S.box(x, 0, .52, .02, .7, h-.62, metal('#9c9f90', .25))
    for y in (-.4, .4): S.pipe([(-.35, y, .5), (-.35, y, .74), (.35, y, .74), (.35, y, .5)], .012, m); S.pipe([(-.35, y, .64), (.35, y, .64)], .009, m); [S.pipe([(x, y, .5), (x, y, .74)], .008, m) for x in (-.12, .12)]
    S.box(.945, -.02, .6, .01, .2, .15, matte('#b3ab90')); 
@prop(2, 1)
def bunk(S):
    m = metal('#535a4c', .5)
    for x in (-.94, .94):
        for y in (-.4, .4): S.box(x, y, 0, .05, .05, 1.78, m)
        for z in (.36, 1.28, 1.7): S.box(x, 0, z, .035, .8, .035, m)
    for z in (.34, 1.24):
        for y in (-.4, .4): S.box(0, y, z, 1.88, .03, .07, m)
        S.box(0, 0, z, 1.86, .78, .03, rust(.2)); _matt(S, 0, 0, z+.04, 1.78, .74, '#8f866e', .11, '#565b41' if z < 1 else '#66503a')
    for x in (.5, .8): S.pipe([(x, -.44, 0), (x, -.44, 1.6)], .013, m)
    for z in (.25, .5, .75, 1., 1.25): S.pipe([(.5, -.44, z), (.8, -.44, z)], .011, m)
    S.box(-.5, -.36, .0, .44, .3, .2, wood('#5f4a30'))
@prop(2, 1)
def table(S):
    for i in range(4): S.box(0, -.3+i*.2, .72, 1.7, .194, .045, wood(('#6b4d32', '#5e4229', '#735538', '#664a30')[i], .4), jit=.004)
    for x in (-.72, .72):
        for y in (-.31, .31): S.box(x, y, 0, .08, .08, .72, wood('#54391f'), taper=1.1)
        S.box(x, 0, .6, .05, .6, .1, wood('#54391f'))
    for y in (-.31, .31): S.box(0, y, .6, 1.4, .035, .1, wood('#54391f'))
    S.cyl(-.35, .1, .765, .045, .1, metal('#7b776a', .4), seg=16); S.cyl(.3, -.12, .765, .11, .015, metal('#8a8676', .4), r2=.13); S.box(.5, .15, .765, .24, .16, .03, matte('#6e4b38'), rot=(0, 0, .4)); S.cyl(-.55, -.18, .765, .035, .22, glass('#4d6b48', .7), r2=.034, seg=14); S.cyl(-.55, -.18, .98, .013, .07, glass('#4d6b48', .7), seg=10)
@prop(1, 1, rot=False)
def table_round(S):
    w = wood('#66472d', .3); S.cyl(0, 0, .7, .44, .04, w, seg=40); S.cyl(0, 0, .66, .4, .04, w, seg=40); S.cyl(0, 0, .05, .05, .62, w, r2=.06, ribs=[(.3, .03, .05), (.75, .02, .04)])
    for a in range(4): S.limb([(0, 0, .22), (math.cos(a*pi/2+.4)*.18, math.sin(a*pi/2+.4)*.18, .14), (math.cos(a*pi/2+.4)*.33, math.sin(a*pi/2+.4)*.33, .03)], [.05, .035, .03], w)
    S.cyl(.12, .08, .74, .04, .09, metal('#6f7a70', .4), seg=16); S.box(-.12, -.1, .74, .2, .14, .012, matte('#a0967a'), rot=(0, 0, .5)); S.box(-.08, -.05, .752, .19, .13, .008, matte('#8f866c'), rot=(0, 0, -.2)); S.cyl(-.2, .17, .74, .07, .02, matte('#3f3b36'), r2=.08)
@prop(1, 1)
def chair(S):
    # sturdy enough to be seen under whoever sits on it: thick legs, a skirt round the seat, a back wider than the shoulders of most
    w = wood('#7a5836', .35); d = wood('#5f4329', .35)
    for x in (-.215, .215):
        S.box(x, -.205, 0, .055, .055, .44, d, jit=.003); S.box(x, .215, 0, .055, .055, .46, d, jit=.003); S.box(x, .235, .45, .05, .045, .55, d, rot=(-.10, 0, 0), jit=.003)
        S.box(x, 0, .17, .032, .38, .04, d); S.box(x, 0, .375, .035, .40, .07, d)
    for y in (-.205, .21): S.box(0, y, .375, .40, .032, .07, d)
    S.box(0, -.205, .21, .40, .03, .035, d)
    for x in (-.155, 0, .155): S.box(x, -.01, .445, .150, .50, .03, w, bevel=.006, jit=.004)
    for z in (.62, .80): S.box(0, .247 + (z - .62) * .10, z, .44, .024, .13, w, rot=(-.10, 0, 0), jit=.004)
@prop(2, 1)
def bench(S):
    for y in (-.13, .03, .19): S.box(0, y, .42, 1.7, .145, .045, wood('#654a31', .4), jit=.004)
    for x in (-.65, .65): S.box(x, .03, 0, .07, .4, .42, matte('#6e6a61'), taper=.85); 
@prop(2, 1)
def desk(S):
    m = metal('#5c6459', .4); S.box(0, 0, .72, 1.7, .78, .04, wood('#5e4530', .3)); S.box(0, .3, .2, 1.6, .03, .5, m)
    for x in (-.58, .58):
        S.box(x, 0, .04, .46, .7, .68, m)
        for i, h in enumerate((.17, .17, .28)): z = .7-sum((.17, .17, .28)[:i+1])-.012*i; S.box(x, -.355, z, .42, .025, h-.01, metal('#667062', .45)); S.box(x, -.375, z+h*.55, .12, .02, .02, steel())
    S.box(-.35, .05, .76, .3, .22, .03, matte('#a39a7e'), rot=(0, 0, .2)); S.box(-.3, .03, .79, .28, .2, .02, matte('#958a6c'), rot=(0, 0, -.1)); S.cyl(.55, .15, .76, .07, .02, metal(TE)); S.pipe([(.55, .15, .78), (.55, .2, 1.08), (.42, .05, 1.14)], .011, metal(TE)); S.cyl(.4, .03, 1.05, .1, .1, metal(TE), r2=.04)
    S.box(.1, -.18, .76, .3, .2, .012, matte('#8d8a78'), rot=(0, 0, .05)); S.cyl(.75, -.2, .76, .035, .08, matte('#7a7464'), seg=14)
def crt(S, x, y, z, w=.46, scr='#ffae3c', body='#8b8268', st=1.5, broken=False):
    m = matte(body, .25, 8, stains=.35, rough=.6, edge=.3)
    S.box(x, y+.02, z+.05, w, .34, w*.82, m, bevel=.03); S.box(x, y+.24, z+.09, w*.72, .2, w*.62, m, bevel=.03, rot=(0, 0, 0)); S.box(x, y, z, w*.6, .26, .05, m)
    h = w*.6; S.box(x, y-.150, z+.12, w*.8, .02, h+.02, matte('#23211d', .2), bevel=.008)
    if broken: S.quad(x, y-.163, z+.13+h/2, w*.72, h*.9, matte('#0f100e', rough=.3)); 
    else: S.quad(x, y-.163, z+.13+h/2, w*.72, h*.9, screen(scr, st), UP(0))
    [S.cyl(x+w*(.28+.08*i), y-.155, z+.085, .011, .015, steel('#3a3934'), 'y', seg=8) for i in range(2)]
    for i in range(5): S.box(x-w*.3+i*.045, y+.05, z+.05+w*.82, .018, .2, .004, matte('#2a2722'), bevel=0)
@prop(2, 1)
def desk_terminal(S):
    m = metal('#575d52', .4); S.box(0, 0, .72, 1.7, .78, .04, metal('#6a6d5e', .35)); S.box(0, .3, .2, 1.6, .03, .5, m)
    S.box(-.6, 0, .02, .42, .7, .7, m); [S.box(-.6, -.36, .06+.22*i, .38, .02, .2, metal('#666c5e', .4)) for i in range(3)]; [S.box(-.6, -.378, .18+.22*i, .1, .015, .018, steel()) for i in range(3)]
    for y in (-.32, .32): S.box(.8, y, 0, .05, .05, .72, m)
    crt(S, .12, .1, .76, .58); S.box(.1, -.27, .76, .52, .19, .035, matte('#857c62', .25, rough=.6), rot=(.08, 0, 0)); [S.box(.1, -.33+.043*j, .797+.003*j, .46, .032, .012, matte('#4a4539'), bevel=.003) for j in range(4)]
    S.box(-.52, .12, .76, .44, .42, .16, matte('#7f775f', .25, rough=.6)); [S.box(-.52, -.095, .79+.05*i, .32, .012, .018, matte('#26241f')) for i in range(2)]; S.box(-.37, -.1, .885, .03, .01, .015, emit('#ff9a2a', 2))
    S.box(.62, -.05, .76, .22, .3, .01, matte('#a69d82'), rot=(0, 0, .2)); S.box(.64, -.02, .77, .22, .3, .01, matte('#978d70'), rot=(0, 0, -.1)); S.cyl(.7, .22, .76, .04, .09, matte('#6c3b2c'), seg=14); S.pipe([(.12, .4, .9), (.2, .42, .5), (.1, .4, .02)], .012, matte('#201e1b'))
def _goods(S, z, w, d, y=0.):
    x = -w/2+.08
    while x < w/2-.1:
        k = S.r.random(); s = S.r.uniform(.07, .16)
        if x+s > w/2-.02: break
        yy = y+S.r.uniform(-.1, .04)*d
        if k < .35: S.cyl(x+s/2, yy, z, s*.42, S.r.uniform(.09, .17), metal(S.r.choice((RE, OL, YE, '#7a7668', TE)), .45), seg=14)
        elif k < .6: S.box(x+s/2, yy, z, s*.95, d*.5, S.r.uniform(.08, .2), matte(S.r.choice(('#7c6446', '#6d5a40', '#86765a', '#5b6156'))), rot=(0, 0, S.r.uniform(-.2, .2)))
        elif k < .8: h = S.r.uniform(.12, .2); g = glass(S.r.choice(('#4d6b48', '#6b4a28', '#5a7a78')), .75); S.cyl(x+s/2, yy, z, .035, h, g, seg=12); S.cyl(x+s/2, yy, z+h-.01, .013, .06, g, seg=8)
        else: s *= .6
        x += s+S.r.uniform(.01, .07)
def _shelf(S, goods):
    m = metal('#565c57', .55)
    for x in (-.45, .45):
        for y in (-.19, .19): S.box(x, y, 0, .04, .04, 1.85, m, bevel=.004)
        S.pipe([(x, -.19, .3), (x, .19, 1.0)], .006, m)
    for i, z in enumerate((.12, .55, .98, 1.41, 1.8)):
        S.box(0, 0, z, .92, .42, .025, metal('#61675f', .5), dent=.008, rot=(0, .05 if not goods and i == 2 else 0, 0)); S.box(0, -.205, z-.02, .92, .012, .05, m, bevel=.003)
        if goods and i < 4: _goods(S, z+.028, .84, .4)
    if goods: S.box(-.15, 0, 1.828, .45, .32, .2, wood('#6b5338'))
@prop(1, 1)
def shelf(S): _shelf(S, True)
@prop(1, 1)
def shelf_empty(S):
    _shelf(S, False); S.cyl(-.2, -.05, .605, .045, .12, metal(RE, .6), 'x', seg=14); S.box(.2, 0, .147, .22, .2, .012, matte('#8d8468'), rot=(0, 0, .5))
@prop(1, 1)
def locker(S):
    m = metal('#55655f', .42, .6)
    S.box(0, .02, .05, .84, .44, 1.8, m, bevel=.012, dent=.004); S.box(0, .02, 0, .8, .4, .06, metal(DK))
    for x in (-.21, .21):
        S.box(x, -.21, .1, .39, .025, 1.7, metal('#5e7068' if x < 0 else '#596a62', .45), dent=.007, bevel=.006)
        for z in (1.55, 1.6, 1.65, .3, .35): S.box(x, -.226, z, .2, .008, .018, matte('#171613'), bevel=0)
        S.box(x+.13, -.232, .95, .03, .03, .14, steel()); S.box(x-.08, -.226, 1.38, .12, .006, .06, matte('#9f977d'))
    for x in (-.36, .36): S.box(x, .02, 1.85, .06, .4, .01, m)
def _crate(S, s, h, col, z0=0., x=0., y=0., rz=0., lid=True):
    i = len(S.o); w = wood(col, .35); d = wood('#4f3a26', .3); n = max(4, int(h/.13))
    S.box(0, 0, .02, s-.07, s-.07, h-.04, wood('#2a1f15'))
    for k in range(n):
        z = .01+k*(h-.02)/n; b = (h-.02)/n-.012
        for sx, sy, wx, wy in ((0, -1, s-.03, .022), (1, 0, .022, s-.03), (0, 1, s-.03, .022), (-1, 0, .022, s-.03)): S.box(sx*(s/2-.025), sy*(s/2-.025), z, wx, wy, b, w, jit=.002, bevel=.005)
    for sx in (-1, 1):
        for sy in (-1, 1): S.box(sx*(s/2-.045), sy*(s/2-.008), 0, .09, .02, h, d, bevel=.004); S.box(sx*(s/2-.008), sy*(s/2-.045), 0, .02, .09, h, d, bevel=.004)
    for sx, sy in ((0, -1), (1, 0)):
        for z in (.0, h-.09): S.box(sx*(s/2-.007), sy*(s/2-.007), z, s if sy else .022, s if sx else .022, .09, d, bevel=.004)
    L = math.hypot(s-.18, h-.18); a = math.atan2(h-.18, s-.18)
    S.box(0, -(s/2-.007), h/2, L, .018, .08, d, rot=(0, -a, 0), bevel=.004, cen=True)
    S.box(s/2-.007, 0, h/2, .018, L, .08, d, rot=(a, 0, 0), bevel=.004, cen=True)
    if lid:
        for k in range(5): S.box(0, -s/2+(k+.5)*s/5, h, s, s/5-.01, .024, w, jit=.003, bevel=.005)
        for xx in (-s*.33, s*.33): S.box(xx, 0, h+.022, .09, s-.02, .02, d, bevel=.004)
    S.bolts([(sx*(s/2-.045), -(s/2+.003), z) for sx in (-1, 1) for z in (.045, h-.045)], rust(.2), .01, .008); S.group(i, (x, y, z0), (0, 0, rz))
@prop(1, 1, rot=False)
def crate(S): _crate(S, .74, .62, '#775a3b')
@prop(1, 1, rot=False)
def crate_large(S): _crate(S, .92, .95, '#6d543a'); S.text(0, -.468, .5, 'B-7', .2, matte('#24201a'), font='SairaStencilOne-Regular.ttf')
def _barrel(S, col, r=.29, h=.88, x=0, y=0, z=0, rust_=.5, band=None):
    m = metal(col, rust_, .6); S.cyl(x, y, z, r, h, m, seg=36, bevel=.012, dent=.012, rings=8, ribs=[(.03, .012, .012), (.34, .014, .014), (.67, .014, .014), (.97, .012, .012)])
    S.cyl(x, y, z+h-.022, r-.022, .004, m, seg=32, bevel=0); torus(S, x, y, z+h, r-.004, .012, m, 'z'); S.cyl(x+.14, y-.1, z+h-.02, .035, .025, steel(), seg=14); S.cyl(x-.17, y+.1, z+h-.02, .02, .02, steel(), seg=12)
    if band: S.cyl(x, y, z+h*.40, r+.0025, h*.21, band, seg=36, bevel=.002)
@prop(1, 1, rot=False)
def barrel(S): _barrel(S, '#5b5f4c')
@prop(1, 1, rot=False)
def barrel_toxic(S):
    _barrel(S, '#8a7634', band=metal('#2c2b27', .45)); g = slime()
    S.text(0, -.297, .45, '!', .2, matte('#a8924a'), font='SairaStencilOne-Regular.ttf')
    S.cyl(0, 0, .862, .255, .012, g, seg=30, bevel=.004)
    for a, L in ((-1.75, .5), (-1.35, .28), (-.35, .62), (.1, .3), (-2.4, .35)):
        c, s = math.cos(a), math.sin(a); S.limb([(c*.24, s*.24, .885), (c*.29, s*.29, .89), (c*.312, s*.312, .85), (c*.312, s*.312, .86-L*.6), (c*.31, s*.31, .86-L)], [.03, .045, .032, .014, .024], g, 10, .5)
    def pud(u, v): a = u*2*pi; q = v*(.40+.1*mnoise.noise((math.cos(a)*1.6, math.sin(a)*1.6, 2))); return (.08+q*math.cos(a), -.1+q*math.sin(a), .006+.006*(1-v))
    S.grid(pud, 40, 5, g)
@prop(1, 1)
def footlocker(S):
    m = metal(OL, .4, .7); S.box(0, 0, .02, .84, .46, .3, m, bevel=.012); S.box(0, 0, .32, .86, .48, .11, metal('#626a52', .4, .7), bevel=.03)
    for x in (-.27, .27): S.box(x, -.245, .27, .06, .02, .1, steel()); S.box(x, 0, .428, .05, .48, .008, metal(DK))
    S.box(0, -.243, .26, .1, .025, .13, steel('#7a7462')); S.pipe([(-.44, -.08, .22), (-.47, -.08, .2), (-.47, .08, .2), (-.44, .08, .22)], .01, steel()); S.pipe([(.44, -.08, .22), (.47, -.08, .2), (.47, .08, .2), (.44, .08, .22)], .01, steel())
    S.text(0, -.236, .14, '0417', .11, matte('#a39c80'), font='SairaStencilOne-Regular.ttf')
@prop(1, 1)
def safe(S):
    m = metal('#444b49', .3, .8); S.box(0, .02, .05, .66, .58, .78, m, bevel=.025); S.box(0, -.28, .1, .56, .04, .68, metal('#525a57', .3, .8), bevel=.015)
    [S.cyl(-.29, -.29, z, .022, .12, steel()) for z in (.18, .55)]; S.cyl(.02, -.315, .52, .07, .04, steel('#8a8574'), 'y'); S.cyl(.02, -.34, .52, .045, .03, matte('#24221e'), 'y')
    S.cyl(.02, -.32, .33, .025, .06, steel(), 'y'); [S.cyl(.02, -.35, .33, .011, .24, steel('#8a8574'), 'x', rot=(0, a, 0)) for a in (.5, .5+pi/3, .5+2*pi/3)]
    [S.box(x, y, 0, .1, .1, .06, matte('#23211d')) for x in (-.24, .24) for y in (-.2, .22)]
@prop(1, 1)
def fridge(S):
    m = metal('#9a957f', .36, .5, rough=.4); S.box(0, .03, .06, .68, .6, 1.62, m, bevel=.05); S.box(0, -.285, .1, .64, .07, 1.0, m, bevel=.03, dent=.004); S.box(0, -.285, 1.13, .64, .07, .52, m, bevel=.03)
    for z, h in ((.7, .3), (1.18, .22)): S.pipe([(-.25, -.32, z), (-.25, -.37, z+.02), (-.25, -.37, z+h), (-.25, -.32, z+h+.02)], .013, steel('#8a8778'), .03)
    S.box(.14, -.325, 1.5, .2, .01, .05, steel('#8a8778')); S.box(0, 0, 0, .6, .5, .07, matte('#22201c')); S.box(.1, -.324, .75, .13, .004, .17, matte('#a59c80'), rot=(0, .1, 0))
@prop(1, 1)
def stove(S):
    m = metal('#8f8a76', .42, .5, rough=.4); d = metal('#2f2e2a', .4); S.box(0, .02, .05, .7, .6, .8, m, bevel=.015); S.box(0, .02, .85, .72, .62, .035, d); S.box(0, .3, .88, .7, .05, .22, m)
    for x in (-.17, .17):
        for y in (-.13, .16): torus(S, x, y, .893, .09, .012, steel('#33302b'), 'z'); torus(S, x, y, .893, .045, .01, steel('#33302b'), 'z')
    S.box(0, -.29, .2, .6, .03, .46, m); S.box(0, -.31, .3, .4, .01, .22, matte('#12110f', rough=.3)); S.pipe([(-.24, -.3, .6), (-.24, -.35, .6), (.24, -.35, .6), (.24, -.3, .6)], .012, steel())
    [S.cyl(-.26+i*.13, -.3, .76, .025, .035, matte('#25231f'), 'y', seg=14) for i in range(5)]; S.box(0, -.29, .06, .6, .02, .1, m)
    S.cyl(-.17, .16, .905, .1, .11, metal('#565a58', .3), seg=22); S.pipe([(-.17, .06, .99), (-.17, -.16, 1.01)], .012, matte('#1e1c19'))
@prop(1, 1)
def sink(S):
    e = matte('#a3a08e', .22, 5, stains=.45, rough=.4, stain='#6b4a2c')
    S.box(0, .05, .1, .62, .44, .62, metal('#7d8071', .45)); [S.box(x, -.18, .14, .28, .02, .54, metal('#878a79', .45)) for x in (-.15, .15)]; [S.box(x, -.2, .42, .02, .02, .08, steel()) for x in (-.04, .04)]
    for y, d in ((-.19, .08), (.25, .1)): S.box(0, y+.03, .72, .7, d, .13, e, bevel=.02)
    for x in (-.31, .31): S.box(x, .05, .72, .08, .5, .13, e, bevel=.02)
    S.box(0, .05, .72, .6, .4, .03, matte('#6f6a58', stains=.7)); S.cyl(0, .05, .75, .03, .006, matte('#111'), seg=12) if 0 else S.cyl(0, .05, .75, .03, .006, steel('#2a2824'), seg=12)
    S.box(0, .3, .82, .7, .03, .26, e); S.pipe([(0, .26, .84), (0, .26, 1.04), (0, .1, 1.04), (0, .1, .98)], .015, steel('#8a887a'), .05); [S.cyl(x, .24, .85, .02, .05, steel('#8a887a'), seg=8) for x in (-.13, .13)]
@prop(1, 1)
def toilet(S):
    e = matte('#a6a291', .2, 5, stains=.5, rough=.35, stain='#64472a')
    loft(S, [[(x*s, y*q-.08+o, z) for x, y in rrect(.19, .27, .19, 6)] for s, q, o, z in ((.62, .62, .06, 0), (.55, .55, .06, .12), (.72, .75, .03, .24), (1., 1., 0, .37), (1.02, 1.02, 0, .40))], e)
    o = [(x*1.0, y*1.0-.08) for x, y in rrect(.19, .27, .19, 6)]; inn = [(x*.66, y*.7-.09) for x, y in rrect(.19, .27, .19, 6)]
    loft(S, [[(x, y, .40) for x, y in o], [(x, y, .425) for x, y in o], [(x, y, .425) for x, y in inn], [(x*.7, y*.7-.02, .3) for x, y in inn]], matte('#7f6b4c', stains=.5, rough=.5), cap=False)
    S.cyl(0, -.09, .3, .11, .01, matte('#2c2a20', rough=.2), seg=20); S.box(0, .27, .38, .42, .2, .38, e, bevel=.025); S.box(0, .27, .76, .45, .22, .035, e, bevel=.012); S.box(-.13, .16, .68, .07, .02, .02, steel()); S.grid(lambda u, v: ((u-.5)*.36, .15+.02*math.sin(v*3), .42+v*.38), 6, 6, matte('#75634a', stains=.5), thick=.02)
@prop(1, 1)
def medical_cabinet(S):
    m = metal('#94988a', .3, .5); S.box(0, .08, .05, .76, .36, 1.72, m, bevel=.012); S.box(0, -.09, .95, .68, .02, .74, matte('#1f2421', rough=.4))
    for z in (.98, 1.2, 1.43): S.box(0, -.105, z, .66, .05, .012, steel('#8a8d82')); i = len(S.o); _goods(S, z+.012, .6, .1, -.11)
    for x in (-.17, .17):
        S.box(x, -.145, .94, .335, .012, .77, glass('#8fb0a6', .22), bevel=0)
        for dx in (-.155, .155): S.box(x+dx, -.15, .94, .03, .022, .77, m, bevel=.004)
        for z in (.94, 1.68): S.box(x, -.15, z, .335, .022, .035, m, bevel=.004)
        S.box(x, -.115, .1, .335, .03, .78, m); S.box(x-.13*(1 if x > 0 else -1), -.14, .72, .018, .025, .12, steel())
    r = matte('#8a2a1e', dirt=.3); S.box(-.17, -.134, .36, .055, .008, .19, r); S.box(-.17, -.134, .427, .19, .008, .055, r)
@prop(1, 1)
def iv_stand(S):
    m = steel('#8c8d86')
    for a in range(5): c, s = math.cos(a*2*pi/5+.3), math.sin(a*2*pi/5+.3); S.pipe([(0, 0, .11), (c*.27, s*.27, .07)], .012, m); torus(S, c*.27, s*.27, .035, .025, .012, matte('#22201c'))
    S.cyl(0, 0, .08, .014, 1.75, m, seg=10); S.pipe([(-.16, 0, 1.87), (-.16, 0, 1.82), (.16, 0, 1.82), (.16, 0, 1.87)], .009, m, .03); S.box(0, -.03, 1.05, .16, .1, .22, matte('#7f8a80', .25)); S.quad(0, -.082, 1.19, .1, .05, screen('#9ad04a', 1.2))
    S.box(-.16, 0, 1.52, .13, .045, .26, glass('#a8a27c', .8), bevel=.02, taper=.8); S.box(.16, 0, 1.56, .12, .045, .22, glass('#6e1f17', .9), bevel=.02, taper=.8)
    S.pipe([(-.16, 0, 1.52), (-.15, -.05, 1.3), (-.03, -.09, 1.2), (.1, -.12, .8), (.2, -.16, .5)], .006, glass('#a8a27c', .8), .1, 6); S.pipe([(.16, 0, 1.56), (.18, -.04, 1.2), (.24, -.12, .7)], .006, matte('#5a1a14'), .1, 6)
@prop(2, 1)
def operating_table(S):
    m = steel('#84867e'); g = matte('#4d5f55', .3, rough=.5, stains=.5, stain='#4a1710')
    S.box(0, 0, 0, .9, .5, .06, metal('#5f6660', .4), bevel=.02); S.cyl(0, 0, .05, .11, .55, metal('#7d847c', .35), ribs=[(.5, .02, .05)]); S.box(0, 0, .6, 1.5, .5, .06, m)
    for x, w in ((-.72, .34), (-.12, .8), (.6, .6)): S.box(x, 0, .66, w-.02, .58, .09, g, bevel=.03, dent=.008)
    for y in (-.31, .31): S.box(0, y, .62, 1.5, .02, .04, m)
    for x in (-.35, .3): S.box(x, 0, .665, .06, .63, .095, matte('#3d2a1c', edge=.6)); S.box(x, -.33, .68, .05, .015, .06, steel())
    S.box(-.2, -.5, .72, .45, .13, .03, m, rot=(0, 0, .15)) ; S.pipe([(-.2, -.3, .64), (-.2, -.45, .72)], .014, m)
    S.pipe([(-.75, .36, 0), (-.75, .36, 1.85), (-.4, .1, 1.95)], .024, metal('#7d847c', .4), .2); S.cyl(-.35, .06, 1.80, .24, .1, metal('#8a8f85', .3), r2=.1); S.cyl(-.35, .06, 1.79, .2, .015, emit('#ffe2a8', 1.6))
@prop(1, 1)
def printer_terminal(S):
    m = metal('#8a8b78', .28, .5); d = matte('#24231f'); S.box(0, .08, .04, .8, .56, .95, m, bevel=.03); S.box(0, .08, 0, .74, .5, .06, d)
    extr(S, [(-.2, .99), (.36, .99), (.36, 1.62), (.10, 1.62), (-.05, 1.12), (-.2, 1.08)], -.4, .4, m, .02, 'yz')
    S.box(0, .005, 1.35, .64, .03, .44, d, rot=(-.29, 0, 0), cen=True); S.quad(0, -.018, 1.355, .56, .36, screen('#ffb040', 1.7), UP(.29))
    S.box(0, -.13, 1.085, .6, .13, .025, d, rot=(.05, 0, 0)); [S.box(-.25+.05*i, -.155+.045*j, 1.103+.003*j, .038, .032, .016, matte('#a09674' if (i+j) % 5 else '#7a2f22'), bevel=.004) for i in range(11) for j in range(3)]
    S.box(0, -.21, .72, .62, .04, .2, metal('#72786a', .3)); S.box(0, -.235, .76, .5, .02, .035, d); p = matte('#c2b996', .12, dirt=.15, stains=.15)
    S.grid(lambda u, v: ((u-.5)*.34, -.235-.14*v-.05*v*v, .79-.02*v-.24*v*v), 6, 12, p, thick=.006); [S.box(0, -.255-.035*i, .782-.018*i, .24-.05*(i % 2), .012, .003, matte('#4a4335'), rot=(.5+.2*i, 0, 0), bevel=0) for i in range(3)]
    S.box(0, -.205, .3, .6, .02, .32, metal('#7f806e', .35)); r = matte('#8f2d20', dirt=.2); S.box(-.18, -.22, .43, .045, .01, .14, r); S.box(-.18, -.22, .477, .14, .01, .045, r); [S.box(.12, -.22, .36+.05*i, .2, .008, .018, d) for i in range(5)]
    [S.cyl(.3, -.232, .86-.06*i, .014, .012, emit(c, 1.5), 'y', seg=10) for i, c in enumerate(('#8fd040', '#ffa030'))]; S.pipe([(.36, .3, 1.5), (.36, .42, 1.3), (.36, .42, 0)], .02, d)
@prop(1, 1)
def radio_set(S):
    w = wood('#5d452e', .3); S.box(0, 0, .66, .86, .5, .04, w); [S.box(x, y, 0, .06, .06, .66, w) for x in (-.37, .37) for y in (-.19, .19)]; S.box(0, 0, .2, .8, .44, .03, w); S.box(-.15, 0, .23, .3, .3, .24, metal(OL, .5)); 
    m = metal('#4f5846', .32, .7); S.box(-.06, .05, .7, .6, .34, .36, m, bevel=.02); S.box(-.06, -.125, .73, .54, .02, .3, metal('#2f322c', .25))
    S.cyl(-.2, -.14, .92, .065, .02, emit('#e89a34', .9), 'y'); S.cyl(-.02, -.14, .92, .065, .02, emit('#e89a34', .9), 'y'); [S.box(x, -.152, .93, .006, .004, .06, matte('#1a1815'), rot=(0, .5, 0), bevel=0) for x in (-.2, -.02)]
    [S.cyl(-.27+.085*i, -.145, .79, .02, .035, matte('#14130f'), 'y', seg=12) for i in range(5)]; S.box(.14, -.14, .86, .1, .015, .14, matte('#1b1a17')); S.box(.33, -.05, .7, .13, .2, .06, matte('#23211c')); S.pipe([(.33, -.12, .8), (.33, .04, .8)], .02, matte('#1c1a17')); [S.cyl(.33, y, .75, .03, .05, matte('#1c1a17')) for y in (-.12, .04)]
    S.pipe([(.24, -.12, .8), (.28, -.2, .72), (.33, -.15, .78)], .007, matte('#1c1a17')); S.pipe([(-.3, .18, 1.06), (-.3, .18, 1.75)], [.008]*2, steel()); torus(S, -.3, .18, 1.3, .07, .006, steel(), 'y'); S.box(.18, -.17, .7, .2, .12, .006, matte('#a89f82'), rot=(0, 0, .3))
@prop(1, 1)
def wall_clock_post(S):
    m = metal('#3f4c46', .35, .7); S.cyl(0, 0, 0, .2, .08, m, r2=.17); S.cyl(0, 0, .08, .12, .3, m, r2=.06); S.cyl(0, 0, .35, .05, 1.55, m, ribs=[(.05, .025, .03), (.5, .012, .02), (.95, .025, .03)])
    S.cyl(0, 0, 2.18, .30, .2, m, 'y', seg=40, bevel=.02); S.cyl(0, -.104, 2.18, .262, .012, emit('#d8c48c', .55, .15), 'y', seg=40, bevel=.003); S.cyl(0, .104, 2.18, .262, .012, matte('#a59a78'), 'y', seg=40)
    k = matte('#171512', dirt=0)
    for i in range(12): a = i*pi/6; S.box(math.sin(a)*.215, -.114, 2.18+math.cos(a)*.215, .016 if i % 3 else .024, .006, .05, k, rot=(0, a, 0), bevel=0, cen=True)
    for a, L, w in ((.35, .14, .024), (-1.0, .2, .016)): S.box(math.sin(a)*L/2, -.12, 2.18+math.cos(a)*L/2, w, .006, L, k, rot=(0, a, 0), bevel=0, cen=True)
    S.cyl(0, 0, 2.46, .06, .1, m, r2=.01); S.pipe([(-.2, 0, 1.75), (0, 0, 1.68), (.2, 0, 1.75)], .014, m); 
