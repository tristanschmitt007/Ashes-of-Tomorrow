"""What waits in the far places (data/longroad.json): the woman of glass, the telegraph of Heath Halt, the nest under the
mine, the laid table of the Sweet Communion and the papers for the early vans."""
from art_env_lib import *
import numpy as np
pi, sin, cos = math.pi, math.sin, math.cos
HERE = os.path.dirname(os.path.abspath(__file__))
def brass(): return metal('#a5813f', .08, .5, .34, .55, dirt=.35)

@cached
def bottle(a0=.40, tint='#2c6a48', g0=.16):
    """thick old green glass: dark where one looks along the wall, light goes in at one side and comes out at the other"""
    n = NT('bottle'); lw = n.node('LayerWeight', {'Blend': .42}).outputs['Facing']
    c = n.noise(n.vec, 3.2, 4, .55, .4); f = n.noise(n.vec, 14, 3, .5)
    col = n.mix(n.mix(srgb(tint), srgb('#5f9c78'), n.mul(n.step(c, .45, .75), .5)), srgb('#07190f'), n.step(lw, .22, .80))
    g = n.mul(n.step(c, .55, .80), g0)
    return n.bsdf(col, .05, 0, n.bump(n.add(c, n.mul(f, .15)), .02, .4), srgb('#6fd096'), g, n.add(a0, n.mul(n.step(lw, .10, .60), .55)), 1.)

@cached
def _pool():
    """the light that has gone through her: a soft green patch on the ground"""
    n = NT('pool'); uv = n.node('TexCoord').outputs['UV']; d = n.vm('LENGTH', n.vm('SUBTRACT', uv, (.5, .5, 0)))
    f = n.mul(n.step(n.add(d, n.mul(n.noise(uv, 5, 3), .16)), .56, .16), .34)
    return n.bsdf((0, 0, 0), .9, 0, None, srgb('#58c888'), .55, f, 0.)

def _load(S, name, mat, loc, turn, sc=1.):
    q = np.load(os.path.join(HERE, 'data', name)); v = q['v'].astype(np.float64)/4000*sc; c, s = cos(turn), sin(turn)
    p = np.stack([v[:, 0]*c-v[:, 1]*s+loc[0], v[:, 0]*s+v[:, 1]*c+loc[1], v[:, 2]+loc[2]], 1)
    return S.mesh([tuple(a) for a in p], [tuple(int(i) for i in t) for t in q['f']], mat, smooth=True)

@prop(2, 2, rot=False)
def lr_glass_woman(S):
    g = bottle(); d = bottle(.55, '#234f39', .10)
    # the well: a ring of stones, one piece
    n = 11
    for r in range(3):
        for i in range(n):
            a = (i+(r % 2)*.5)*2*pi/n; x, y = .30+cos(a)*.50, .22+sin(a)*.50
            S.rock(x, y, .02+r*.21, .30, .26, .23, d, 2, .22, False)
    S.lathe(.30, .22, .64, [(.40, 0), (.62, 0), (.64, .05), (.60, .09), (.40, .09), (.38, .04)], g, seg=30)
    S.lathe(.30, .22, .30, [(0, 0), (.38, 0), (.38, .01), (0, .012)], bottle(.8, '#0f2a1e', 0.), seg=24)
    for s in (-1, 1): S.box(.30+s*.52, .30, .02, .09, .09, 1.62, d, bevel=.02)
    S.cyl(.30, .30, 1.56, .055, 1.12, g, 'x', cen=True); S.pipe([(.92, .30, 1.56), (.98, .30, 1.56), (.98, .30, 1.36), (1.06, .30, 1.36)], .016, g)
    S.limb([(.30, .26, 1.52), (.31, .22, 1.1), (.30, .20, .82)], [.012, .012, .012], g, 6)
    # the bucket at her foot, a wave of glass standing in it
    S.lathe(-.40, -.62, 0, [(0, 0), (.115, 0), (.155, .27), (.165, .28), (.145, .27), (.11, .02)], g, seg=22)
    S.lathe(-.40, -.62, .19, [(0, .015), (.07, .03), (.13, .05), (.135, .0), (0, -.01)], bottle(.6, '#4f9a72', .3), seg=20)
    S.limb([(-.32, -.60, .22), (-.27, -.55, .33), (-.24, -.60, .39), (-.26, -.66, .36)], [.05, .032, .018, .006], bottle(.6, '#4f9a72', .3), 8)
    S.pipe([(-.54, -.62, .27), (-.50, -.62, .40), (-.40, -.62, .45), (-.30, -.62, .40), (-.26, -.62, .27)], .009, g)
    # the woman, the palm turned to the hill
    _load(S, 'glass_woman.npz', g, (-.62, -.28, 0), -pi*.5+.25, 1.0)
    # the light that has gone through her
    only_camera(S.quad(-.80, -.78, .006, .66, .44, _pool(), rot=(0, 0, .5)))
    for i in range(26): a = S.r.uniform(0, 6.28); S.rock(cos(a)*S.r.uniform(.6, .95), sin(a)*S.r.uniform(.6, .95), -.01, *(S.r.uniform(.03, .09) for _ in range(3)), g, 1, .5, True)

@prop(2, 1)
def lr_telegraph(S):
    w = wood('#4a2c18', .4, .3, .5); b = brass(); k = steel('#2b2b2a', .4); pa = matte('#b9a981', .2, dirt=.25, stains=.3)
    S.box(0, .02, .70, 1.72, .74, .055, w, bevel=.02); S.box(0, .02, .58, 1.56, .62, .12, w, bevel=.01)
    for x in (-.74, .74):
        for y in (-.24, .28): S.lathe(x, y, 0, [(.03, 0), (.045, .06), (.028, .12), (.040, .40), (.034, .58)], w, seg=14)
    S.box(-.42, -.30, .60, .46, .02, .085, w, bevel=.006); S.lathe(-.42, -.32, .642, [(0, 0), (.018, 0), (.018, .02), (0, .024)], b, 'y', seg=10)
    # the register: a box with clockwork, two rollers and the reel of tape above it
    S.box(-.18, .06, .755, .46, .30, .05, w, bevel=.012); S.box(-.18, .06, .805, .36, .20, .20, b, bevel=.012)
    S.quad(-.18, -.045, .905, .26, .12, glass('#6b7468', .5)); [torus(S, -.26+i*.08, -.03, .90, .035+.012*(i % 2), .006, b, 'y', 16, 6) for i in range(3)]
    for s in (-1, 1): S.box(-.18+s*.10, .06, 1.0, .02, .03, .30, k, bevel=.004)
    S.cyl(-.18, .06, 1.24, .135, .024, pa, 'y', cen=True, seg=30); S.cyl(-.18, .045, 1.24, .15, .006, b, 'y', cen=True, seg=30); S.cyl(-.18, .075, 1.24, .15, .006, b, 'y', cen=True, seg=30)
    # the key on its slate, wires
    S.box(.30, -.10, .755, .22, .13, .022, matte('#2b2d2c'), bevel=.008); S.box(.30, -.10, .795, .17, .022, .014, b, rot=(0, .07, 0)); S.lathe(.385, -.10, .80, [(0, 0), (.026, 0), (.03, .015), (.012, .03), (0, .034)], matte('#1a1512', rough=.4), seg=14)
    S.pipe([(.20, -.06, .775), (.10, .20, .775), (-.02, .22, .79)], .006, matte('#5a2d1c')); S.pipe([(.40, -.06, .775), (.52, .24, .775), (.60, .36, .40), (.62, .38, .02)], .007, matte('#3a3a30'))
    # a lamp that went out, a cap
    S.lathe(.66, .14, .755, [(.075, 0), (.08, .02), (.02, .04), (.05, .09), (.05, .13), (.018, .15)], b, seg=18); S.lathe(.66, .14, .90, [(.03, 0), (.05, .06), (.032, .15), (.026, .22)], glass('#8b9488', .4), seg=16)
    S.lathe(.42, .20, .755, [(0, 0), (.115, 0), (.12, .05), (.13, .085), (.06, .10), (0, .10)], matte('#26304a', .3, rough=.95), seg=22)
    # the tape runs over the edge and lies in a heap
    def tape(pts, wd=.017):
        for a, c in zip(pts, pts[1:]):
            a, c = Vector(a), Vector(c); d = (c-a); s_ = d.cross(Vector((0, 0, 1))); s_ = (s_.normalized() if s_.length > 1e-4 else Vector((1, 0, 0)))*wd
            S.mesh([tuple(a-s_), tuple(a+s_), tuple(c+s_), tuple(c-s_)], [(0, 1, 2, 3)], pa)
    tape([(-.05, -.06, .93), (.0, -.16, .90), (.0, -.28, .80), (-.01, -.36, .77), (-.02, -.40, .70), (-.03, -.42, .45), (-.02, -.43, .20), (.02, -.44, .08)])
    p = [(.02, -.44, .08)]
    for i in range(150):
        a = i*.62+S.r.uniform(-.4, .4); q = .05+.19*S.r.random(); p.append((.04+cos(a)*q*1.5, -.42+sin(a)*q*.6, .012+.13*S.r.random()*(1-q*3.2)))
    tape(p, .015)

@prop(1, 1)
def lr_bundle(S):
    k = metal('#3d4a45', .4, .5); pn = matte('#a9a08a', .22, 30, .3, .9, .3, .2, '#7a6f58', .25); pw = matte('#c9c3b2', .15, 30, .3, .9, .15); st = matte('#7d6a48')
    S.box(0, .02, .16, .80, .62, .035, k, bevel=.01); [S.cyl(x, y, .075, .075, .035, matte('#1c1c1b'), 'y', cen=True) for x in (-.30, .30) for y in (-.24, .28)]
    S.pipe([(-.38, .30, .18), (-.38, .33, .80), (-.30, .33, .86), (.30, .33, .86), (.38, .33, .80), (.38, .30, .18)], .016, k)
    def pile(x, y, z, h, a, m):
        i0 = len(S.obs) if hasattr(S, 'obs') else None
        for i in range(max(3, int(h/.018))): S.box(x+S.r.uniform(-.006, .006), y+S.r.uniform(-.006, .006), z+i*.018, .33, .25, .0172, m if i % 3 else pw, rot=(0, 0, a+S.r.uniform(-.03, .03)), bevel=.004)
        for d in (0, 1): S.box(x, y, z-.002, (.337 if d else .012), (.012 if d else .257), h+.008, st, rot=(0, 0, a), bevel=.002)
    pile(-.19, -.10, .195, .22, .03, pw); pile(.19, -.09, .195, .20, -.05, pw); pile(-.17, .17, .195, .23, .02, pw); pile(.20, .18, .195, .21, .06, pw)
    pile(-.02, .04, .425, .17, .32, pw)
    # the top one has browned; headline, columns, a picture
    c, s = cos(.32), sin(.32); T = lambda u, v, w, h, m, z=.601: S.box(-.02+u*c-v*s, .04+u*s+v*c, z, w, h, .002, m, rot=(0, 0, .32), bevel=0)
    T(0, 0, .328, .248, pn, .599); ink = matte('#2a261f'); T(0, .095, .27, .026, ink); T(0, .066, .24, .006, ink)
    [T(-.12+i*.06, -.03-.004*j*0-j*.014+.05, .048, .005, ink) for i in range(4) for j in range(9)]; T(.075, -.01, .10, .07, matte('#6b6452'), .6015)
    S.box(.24, -.255, .34, .17, .006, .11, matte('#b79a55', dirt=.4), rot=(-.12, .05, 0), bevel=.002); [S.box(.24, -.262, .41-i*.03, .11-i*.02, .003, .010, ink, rot=(-.12, .05, 0), bevel=0) for i in range(2)]

@prop(2, 2, rot=False, solid=False)
def lr_nest(S):
    cloth = [matte(c, .3, 9, .8, 1., .7, .5) for c in ('#463f33', '#3b3f44', '#54412f', '#5c5648', '#3f2f28')]
    for i in range(46):
        a = S.r.uniform(0, 6.28); d = S.r.uniform(.56, .86); h = .30*(1-abs(d-.72)/.22); S.rock(cos(a)*d, sin(a)*d*.95, S.r.uniform(-.02, max(.0, h*.6)), S.r.uniform(.22, .44), S.r.uniform(.14, .26), S.r.uniform(.07, .15), cloth[i % 5], 3, .55, False)
    for i in range(24): a = S.r.uniform(0, 6.28); d = S.r.uniform(0, .55); S.rock(cos(a)*d, sin(a)*d, -.03, .34, .28, .07, cloth[(i*3) % 5], 2, .5, False)
    for i in range(150):
        a = S.r.uniform(0, 6.28); d = S.r.uniform(.34, .90); z = .06+.22*(1-min(1, abs(d-.72)/.3)); S.limb([(cos(a)*d, sin(a)*d, S.r.uniform(.01, z)), (cos(a+.35)*d*1.03, sin(a+.35)*d*1.03, S.r.uniform(.02, z+.06))], [.011, .006], matte(('#7a6644', '#574c3b', '#3a352c')[i % 3]), 5)
    for a in (.5, 2.6, 4.4): S.pipe([(cos(a+t*.22)*(.74+.05*sin(t*2)), sin(a+t*.22)*(.74+.05*sin(t*2)), .26+.03*cos(t*3)) for t in range(6)], .019, matte('#8b7850'))
    for a, d in ((.2, .74), (2.2, .80), (3.7, .70), (5.3, .78)):              # helmets
        S.lathe(cos(a)*d, sin(a)*d, .20, [(.15, 0), (.145, .015), (.125, .06), (.08, .11), (0, .125)], matte(('#8a6a2a', '#6b6f66')[int(a) % 2], .4, dirt=.8, rough=.6), seg=20, rot=(S.r.uniform(-.5, .5), S.r.uniform(-.5, .5), 0))
    for i in range(44): a = i*.143+S.r.uniform(-.04, .04); S.lathe(cos(a)*.56, sin(a)*.54, .15+S.r.uniform(0, .05), [(0, 0), (.017, 0), (.017, .006), (0, .008)], (brass(), steel('#b9b9b2', .2))[i % 2], seg=8, rot=(S.r.uniform(-.8, .8), S.r.uniform(-.8, .8), 0))
    for i in range(7): S.limb([(S.r.uniform(-.4, .4), S.r.uniform(-.4, .4), .05), (S.r.uniform(-.5, .5), S.r.uniform(-.5, .5), .09)], [.016, .012], matte('#a89f86'), 6)
    # lamp number seven, licked clean
    b = brass(); S.lathe(.02, -.05, .05, [(.075, 0), (.08, .02), (.078, .10), (.07, .11)], b, seg=22); S.lathe(.02, -.05, .16, [(.06, 0), (.06, .11)], glass('#c9d2c4', .45), seg=20)
    S.lathe(.02, -.05, .16, [(0, 0), (.012, .0), (.008, .035), (0, .05)], emit('#ffc06a', 5.), seg=10)
    for i in range(5): S.cyl(.02+cos(i*1.257)*.066, -.05+sin(i*1.257)*.066, .16, .005, .11, b, seg=6)
    S.lathe(.02, -.05, .27, [(.078, 0), (.08, .02), (.05, .05), (.045, .12), (.02, .13)], b, seg=22); torus(S, .02, -.05, .44, .035, .006, b, 'y', 14, 6)
    # the eleven tags on their nail
    S.box(-.62, .62, 0, .09, .07, .92, wood('#3c2d20', .5, .8), rot=(.05, -.08, .3)); S.cyl(-.66, .55, .80, .007, .07, steel(), 'y', cen=True)
    for i in range(11): q = -.9+i*.18; S.lathe(-.66+sin(q)*.085, .535-.004*i, .73-cos(q)*.075, [(0, 0), (.026, 0), (.026, .004), (0, .005)], b, 'y', seg=12)

@prop(4, 2)
def lr_long_table(S):
    cl = matte('#b7ac98', .25, 14, .6, .95, .35, .4, '#7a2f24', .35); w = wood('#4d3826', .5, .6)
    S.box(0, 0, .72, 3.60, .92, .035, w, bevel=.01); [S.box(x, 0, 0, .09, .74, .72, w, bevel=.01) for x in (-1.45, 0, 1.45)]
    S.box(0, 0, .757, 3.66, .98, .012, cl, bevel=.004)
    def hang(y, s):
        N = 120; v = []; f = []
        for i in range(N+1):
            x = -1.83+3.66*i/N; q = .018*sin(i*.55)+.010*sin(i*1.31+1); d = .26+.05*sin(i*.21)+.02*sin(i*.9)
            v += [(x, y, .766), (x, y+s*(.012+q*.4), .64), (x, y+s*(.03+q), .766-d)]
            if i: b = 3*i; f += [(b-3, b, b+1, b-2), (b-2, b+1, b+2, b-1)]
        S.mesh(v, f, cl, smooth=True)
    hang(-.49, -1); hang(.49, 1)
    for x, s in ((-1.83, -1), (1.83, 1)):
        v = [(x, -.49+.98*i/20, .766) for i in range(21)]+[(x+s*(.02+.012*sin(i)), -.49+.98*i/20, .52+.03*sin(i*.7)) for i in range(21)]; S.mesh(v, [(i, i+1, i+22, i+21) for i in range(20)], cl, smooth=True)
    red = matte('#7a1420', .35, 5, .3, .28, .1, .1, '#3a0a10', .3, .006, .6); stem = matte('#4a4a28'); en = matte('#a9aa9e', .2, 6, .2, .35, .3); tin = steel('#7f7f77', .4)
    def fruit(x, y, z, r=.052):
        S.lathe(x, y, z, [(0, .01), (r*.55, 0), (r*.98, r*.65), (r*.95, r*1.15), (r*.5, r*1.75), (r*.12, r*1.62), (0, r*1.55)], red, seg=16, rot=(S.r.uniform(-.4, .4), S.r.uniform(-.4, .4), 0)); S.limb([(x, y, z+r*1.5), (x+.01, y, z+r*2.2)], [.004, .003], stem, 5)
    for i in range(6):
        x = -1.50+i*.60
        for y in (-.34, .34):
            S.lathe(x, y, .770, [(0, .002), (.075, 0), (.115, .018), (.12, .022), (.10, .012), (0, .008)], en, seg=26); S.box(x+.155, y, .770, .016, .15, .004, tin, rot=(0, 0, S.r.uniform(-.1, .1)))
            S.box(x-.02, y*(.62 if y > 0 else .60), .772, .10, .004, .055, matte('#c7bfa6', .1), rot=(-.35 if y < 0 else .35, 0, 0), bevel=0)
            if S.r.random() < .7: fruit(x, y, .778)
            else: [S.rock(x+S.r.uniform(-.05, .05), y+S.r.uniform(-.05, .05), .780, .014, .010, .006, matte('#3b1a12'), 1, .2, False) for _ in range(9)]
            S.lathe(x+.13, y*.72, .770, [(.028, 0), (.036, .09), (.032, .09), (.026, .01)], glass('#7f8a80', .45), seg=14)
    for x in (-1.0, .15, 1.2):
        S.lathe(x, 0, .770, [(.06, 0), (.065, .015), (.03, .05), (.16, .11), (.21, .16), (.20, .165), (.14, .12), (0, .08)], tin, seg=26); [fruit(x+cos(a)*q, sin(a)*q, .872+h) for a, q, h in ((0, .10, 0), (1.3, .11, 0), (2.5, .10, 0), (3.8, .11, 0), (5.1, .10, 0), (.6, .03, .06), (2.9, .05, .065))]
    for x in (-.42, .70):
        S.lathe(x, .02, .770, [(.05, 0), (.052, .012), (.012, .03), (.012, .12), (.03, .14)], brass(), seg=16); S.cyl(x, .02, .91, .016, .13, matte('#c9bda0')); flame(S, x, .02, 1.045, .07, .014, 4)
    for y in (-.80, .80):
        S.box(0, y, .40, 3.30, .26, .045, w, bevel=.012); [S.box(x, y, 0, .06, .22, .40, w, bevel=.008) for x in (-1.4, 0, 1.4)]
