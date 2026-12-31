"""Sewer parts (see art_env_props.py): pipe mouths, bars, vault ribs, sluices, manholes, sludge, litter.
A part for a back wall stands on the tile in front of the wall: the middle of the wall is at y = +1.0, its face near +0.86."""
from art_env_lib import *

def _brick(i=0): return matte(('#8f5c45', '#7d503c', '#9a6852', '#84573f')[i % 4], var=.45, scale=9, bump=.6, rough=.95, dirt=.5, stain='#2a2f1a', stains=.4)
def _sludge(): return matte('#29230f', var=.5, scale=5, bump=.35, rough=.6, dirt=.6, edge=.05, stain='#2f3a14', stains=.8, spec=.15)
def _algae(): return matte('#3f4d1c', var=.6, scale=8, bump=.4, rough=.5, dirt=.4, edge=.05, stain='#59652a', stains=.6, spec=.2)
def _weed(S, x, y, z, l, w=.02):
    """A strand of slime hanging from an edge."""
    k = S.r.uniform(-.03, .03); S.limb([(x, y, z), (x+k*.4, y-.015, z-l*.5), (x+k, y-.01, z-l)], [w, w*.8, w*.25], _algae() if S.r.random() < .55 else _sludge(), 6)

@prop(1, 1)
def sw_outlet(S):
    m = metal('#4a463c', .5, .35, dirt=.95); r = .40; z = .78
    S.lathe(0, 1.0, z, [(r*.86, 0), (r*.86, -.02), (r, -.02), (r, .62), (r*1.16, .62), (r*1.16, .74), (r*.88, .74), (r*.88, .02)], m, 'y', 36, rot=(0, 0, math.pi), h=0)
    S.cyl(0, .62, z, r*.87, .02, matte('#060605'), 'y', cen=True)
    S.box(0, .60, z-r*.86, r*1.05, .66, .16, _sludge(), bevel=.03)
    [S.box(x, .9, 0, .16, .3, z-r*.7, _brick(i), jit=.01) for i, x in enumerate((-.27, .27))]
    for i in range(15): a = S.r.uniform(-1.15, 1.15); _weed(S, math.sin(a)*r*1.06, .255+S.r.uniform(-.01, .02), z-math.cos(a)*r*1.05, S.r.uniform(.12, .5)*(1.25-abs(a)*.6), S.r.uniform(.012, .035))

@prop(1, 1)
def sw_bars(S):
    m = metal('#3a3932', .55, .3, dirt=.95); [S.cyl(-.44+i*.126, 0, 0, .021, 1.72+S.r.uniform(-.01, .01), m, seg=12) for i in range(8)]
    [S.box(0, -.005, z, 1.0, .055, .05, m, bevel=.005) for z in (.32, 1.05, 1.62)]; [S.box(x, 0, 0, .06, .09, 1.76, m) for x in (-.49, .49)]
    for i in range(16): _weed(S, S.r.uniform(-.46, .46), -.03, S.r.choice((.34, .34, 1.05)), S.r.uniform(.1, .3), S.r.uniform(.01, .028))
    [S.rock(S.r.uniform(-.42, .42), S.r.uniform(-.1, .06), 0, .13, .1, .08, _sludge(), 2) for _ in range(5)]

@prop(1, 1)
def door_grate_open(S):
    m = metal('#3a3932', .55, .3, dirt=.95); i0 = len(S.obs) if hasattr(S, 'obs') else None
    [S.box(x, 0, 0, .06, .09, 1.76, m) for x in (-.49, .49)]; S.box(0, 0, 1.70, 1.0, .09, .06, m)
    for i in range(7): S.cyl(-.47, -.08-i*.126, .05, .021, 1.6, m, seg=12)
    [S.box(-.47, -.46, z, .055, .86, .05, m, bevel=.005) for z in (.3, 1.0, 1.56)]
    for i in range(6): _weed(S, -.45, -S.r.uniform(.1, .8), S.r.choice((.34, 1.03)), S.r.uniform(.1, .25), .018)

@prop(1, 1)
def door_grate_closed(S):
    """The same bars as a door: a lock box and a hinge post (door type "grate")."""
    sw_bars(S); m = metal('#5a4a34', .5, .35, dirt=.8); S.box(.36, -.05, .82, .2, .07, .24, m, bevel=.01); S.cyl(.36, -.095, .93, .03, .02, matte('#0a0a09'), 'y', seg=16)

@prop(1, 1)
def sw_rib(S):
    n = 21; h = .118
    for k in range(n):
        z = k*h; t = max(0., z-1.35); out = .42*t*t+.10*t; tilt = min(.9, .62*t)
        for j in range(2 if k % 2 else 3):
            w = (.5/2 if k % 2 else .5/3)-.012; x = -.25+(j+.5)*(.5/2 if k % 2 else .5/3)
            S.box(x, .80-out, z, w, .26, h-.014, _brick(S.r.randrange(4)), rot=(tilt, 0, 0), bevel=.008, jit=.008)
        S.box(0, .82-out, z, .47, .2, h+.01, matte('#3a352c', dirt=.8), rot=(tilt, 0, 0), bevel=0)
    S.box(0, .80, 0, .6, .34, .16, matte('#57544a', dirt=.8, stain='#1d2412', stains=.7), bevel=.02)
    for i in range(9): x = S.r.uniform(-.24, .24); _weed(S, x, .655, S.r.uniform(.3, 1.3), S.r.uniform(.15, .5), S.r.uniform(.01, .025))

def _sluice(S, up):
    m = metal('#454b42', .45, .35, dirt=.9); c = matte('#6b675c', dirt=.75, stain='#1d2412', stains=.6)
    [S.box(x, .42, 0, .12, .16, 1.7, m) for x in (-.43, .43)]; S.box(0, .42, 1.66, 1.0, .2, .12, m); S.box(0, .55, 0, 1.0, .16, .12, c)
    z = .72 if up else .06; S.box(0, .40, z, .78, .05, .92, metal('#4e4636', .5, .3, dirt=.95), bevel=.01); [S.box(0, .365, z+.12+i*.3, .78, .03, .06, m) for i in range(3)]
    S.cyl(0, .42, 1.0, .026, .95 if not up else 1.35, steel('#55534c')); S.cyl(0, .42, 1.78, .1, .1, m)
    torus(S, 0, .42, 1.93, .27, .022, metal('#7c2f22', .45), 'z'); [S.cyl(0, .42, 1.93, .013, .54, metal('#7c2f22', .45), 'x', rot=(0, 0, q), cen=True) for q in (.2, .2+math.pi/2)]
    [_weed(S, S.r.uniform(-.36, .36), .36, z+S.r.uniform(.02, .5), S.r.uniform(.1, .3), S.r.uniform(.01, .025)) for _ in range(12)]
@prop(1, 1)
def sw_sluice(S): _sluice(S, False)
@prop(1, 1)
def sw_sluice_open(S): _sluice(S, True)

def _cover(S, x, y, z, m, tilt=0.):
    S.cyl(x, y, z, .35, .045, m, rot=(tilt, 0, 0), seg=40, bevel=.008)
    if not tilt:
        torus(S, x, y, z+.047, .30, .012, m, 'z', 40, 6); torus(S, x, y, z+.047, .15, .01, m, 'z', 28, 6)
        [S.box(x+math.cos(q)*.225, y+math.sin(q)*.225, z+.04, .13, .02, .014, m, rot=(0, 0, q), bevel=.002) for q in [i*math.pi/6 for i in range(12)]]; [S.cyl(x+dx, y, z+.043, .025, .006, matte('#0a0a09'), seg=12) for dx in (-.24, .24)]
def _rim(S):
    c = matte('#6a665b', dirt=.6, stain='#2c2a1c', stains=.5); torus(S, 0, 0, .0, .43, .05, c, 'z', 44, 8)
@prop(1, 1, rot=False)
def sw_manhole(S): _rim(S); _cover(S, 0, 0, .0, metal('#48463f', .6, .7, dirt=.6))
@prop(1, 1, rot=False, hole=(-.36, -.36, .36, .36))
def sw_manhole_open(S):
    m = metal('#48463f', .6, .7, dirt=.6)
    S.lathe(0, 0, -2.2, [(.36, 0), (.36, 2.2), (.47, 2.2), (.47, 0)], _brick(0), 'z', 40, h=0)
    S.cyl(0, 0, -2.2, .36, .02, matte('#060606')); [S.cyl(0, .30, -.18-i*.28, .014, .3, steel('#4c4a44'), 'x', cen=True) for i in range(6)]

@prop(1, 1, rot=False, solid=False)
def sw_sludge_a(S):
    for i in range(34): a = S.r.uniform(0, 6.28); d = .40*S.r.random()**.6; S.rock(math.cos(a)*d, math.sin(a)*d, -.012, S.r.uniform(.10, .26), S.r.uniform(.08, .2), S.r.uniform(.016, .034), _algae() if i % 4 == 0 else _sludge(), 3, .2, False)
@prop(1, 1, rot=False, solid=False)
def sw_sludge_b(S):
    for i in range(36): S.rock(-.46+i*.026, S.r.uniform(-.16, .16)*(1-abs(i-18)/24), -.012, S.r.uniform(.08, .18), S.r.uniform(.06, .15), S.r.uniform(.014, .028), _algae() if i % 4 == 0 else _sludge(), 3, .2, False)

def _litter(S, n):
    c = ('#3e5a3a', '#5a3a22', '#7a8a86')
    for i in range(n):
        x, y, q = S.r.uniform(-.38, .38), S.r.uniform(-.36, .36), S.r.uniform(0, 6.28); k = i % 5
        if k == 0: S.lathe(x, y, .045, [(0, 0), (.04, .005), (.042, .15), (.016, .2), (.016, .26), (0, .262)], glass(c[S.r.randrange(3)], .75), 'x', 14, rot=(0, 0, q), h=0)
        elif k == 1: S.cyl(x, y, .038, .036, .11, metal('#7d6a55', .8), 'x', rot=(0, 0, q), seg=14, dent=.01)
        elif k == 2: S.rock(x, y, 0, .15, .1, .05, matte(('#4c4636', '#3b3f44', '#57402f')[S.r.randrange(3)], rough=1.), 2, .5, False)
        elif k == 3: S.box(x, y, .005, .34, .06, .022, wood('#4a3a28', dirt=.8), rot=(0, S.r.uniform(-.08, .08), q))
        else: S.quad(x, y, .012, .14, .1, matte('#8d8569', dirt=.7), rot=(S.r.uniform(-.1, .1), 0, q))
    [S.rock(S.r.uniform(-.4, .4), S.r.uniform(-.35, .35), -.01, .16, .12, .025, _sludge(), 2, .3, False) for _ in range(5)]
@prop(1, 1, rot=False, solid=False)
def sw_litter_a(S): _litter(S, 11)
@prop(1, 1, rot=False, solid=False)
def sw_litter_b(S): _litter(S, 8)
@prop(1, 1, rot=False, solid=False)
def sw_nest(S):
    for i in range(70): a = S.r.uniform(0, 6.28); d = S.r.uniform(.12, .40); S.limb([(math.cos(a)*d, math.sin(a)*d, S.r.uniform(.01, .10)), (math.cos(a+.7)*d*1.05, math.sin(a+.7)*d*1.05, S.r.uniform(.02, .12))], [.009, .005], matte(('#6a5638', '#4b4234', '#3a352c')[i % 3]), 5)
    for i in range(8): a = i*.785; S.rock(math.cos(a)*.3, math.sin(a)*.3, 0, .2, .14, .09, matte(('#463f33', '#3b3f44', '#54412f')[i % 3], rough=1.), 2, .5, False)
    [S.limb([(S.r.uniform(-.2, .2), S.r.uniform(-.2, .2), .05), (S.r.uniform(-.3, .3), S.r.uniform(-.3, .3), .08)], [.013, .011], matte('#a39a80'), 6) for _ in range(6)]
