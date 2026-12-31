"""Fires, lamps, barriers, utilities, machinery, vehicles, market."""
from art_env_lib import *
from art_env_props_a import OL, GR, TE, YE, RE, CR, DK, UP, crt, _crate, _barrel, _goods
from PIL import ImageDraw, ImageFont, ImageFilter
pi = math.pi; cos, sin = math.cos, math.sin
STEN = 'SairaStencilOne-Regular.ttf'

def stones_ring(S, R, n, s=.09, col='#6d675d'):
    m = matte(col, .4, 6, edge=.4)
    for i in range(n): a = i/n*2*pi+S.r.uniform(-.08, .08); q = S.r.uniform(.8, 1.2)*s; S.rock(cos(a)*R, sin(a)*R, q*.45, q, q*S.r.uniform(.75, 1.1), q*.8, m, 2, .25)
def logs(S, n, L, r, z=.06, char=True):
    b = matte('#241d18', .5, 9, dirt=.1, edge=.5) if char else wood('#5a4330')
    for i in range(n): a = i/n*pi*2+S.r.uniform(-.2, .2); S.limb([(cos(a)*L, sin(a)*L, z), (cos(a)*L*.4, sin(a)*L*.4, z+.08), (-cos(a)*.03, -sin(a)*.03, z+.17)], [r, r*1.05, r*.8], b, 9, .2)
# The flames of a campfire and of a fire barrel are not in these pictures: the game draws them moving
# (scripts/world/ext/fire.gd, tools/art_fire.py). Here: the hearth with its glowing bed, and the same hearth gone cold.
def _hearth(S, lit):
    S.r.seed(sum(map(ord, 'campfire')))                      # both pictures show the same stones and logs
    S.cyl(0, 0, 0, .3, .02, matte('#2b2723' if lit else '#3b3936', .4), r2=.24, seg=26); stones_ring(S, .33, 11); logs(S, 6, .22, .035)
    for i in range(16):
        a = S.r.uniform(0, 6.3); q = S.r.uniform(0, .17); c = S.r.choice((0, 1, 2))
        m = emit(('#ff5a14', '#d63a0c', '#ff8c28')[c], 1.2) if lit else matte(('#5d5a56', '#474440', '#6f6c66')[c], .5)
        S.rock(cos(a)*q, sin(a)*q, .035, .03, .03, .025, m, 1, .3)
@prop(1, 1, rot=False)
def campfire(S): _hearth(S, True)
@prop(1, 1, rot=False)
def campfire_out(S): _hearth(S, False)
@prop(1, 1, rot=False)
def fire_barrel(S):
    m = rust(.1); S.cyl(0, 0, 0, .28, .8, m, seg=34, bevel=.01, dent=.02, rings=8, ribs=[(.34, .013, .014), (.67, .013, .014)]); torus(S, 0, 0, .8, .275, .013, m, 'z')
    S.cyl(0, 0, .785, .262, .02, emit('#d8480e', 1., .6, 12), seg=28, bevel=0)
    for i in range(9): a = -pi/4+(i-4)*.42; z = .16+.13*(i % 2); S.box(cos(a)*.281, sin(a)*.281, z, .012, .045, .055, emit('#ff7a20', 1.3), rot=(0, 0, a), bevel=.004)
    [S.box(S.r.uniform(-.1, .1), S.r.uniform(-.1, .1), .7, .04, .04, .32, matte('#231c17'), rot=(S.r.uniform(-.4, .4), S.r.uniform(-.4, .4), 0)) for _ in range(4)]
@prop(1, 1)
def lamp_post(S):
    m = metal('#4a524c', .5); S.cyl(0, 0, 0, .15, .1, matte('#6e6a61')); S.cyl(0, 0, .1, .085, .5, m, r2=.06); S.cyl(0, 0, .55, .05, 3.0, m, r2=.036, ribs=[(.02, .03, .03), (.5, .01, .02)])
    S.pipe([(0, 0, 3.5), (0, 0, 3.85), (0, -.55, 3.9)], .028, m, .25); S.lathe(0, -.6, 3.78, [(0, .16), (.05, .15), (.08, .09), (.22, .0), (.215, -.01), (.07, .07), (0, .08)], m); S.rock(0, -.6, 3.75, .10, .10, .09, emit('#ffc765', 2.), 2, 0, False)
    S.box(0, -.075, .75, .14, .06, .26, metal(DK, .4)); S.pipe([(0, -.07, 1.0), (.05, -.06, 1.6), (0, -.05, 2.4)], .009, matte('#1f1d1a'))
@prop(1, 1, rot=False)
def lamp_floor(S):
    m = metal('#6b5a34', .4); S.cyl(0, 0, 0, .17, .035, m, r2=.13); S.cyl(0, 0, .03, .015, 1.35, m, ribs=[(.4, .012, .012)]); c = matte('#c9a566', .2, 6, stains=.5, dirt=.2)
    n = NT('shade'); v = n.noise(n.vec, 6, 4); n.bsdf(srgb('#b08a4c'), .9, 0, None, n.ramp(v, [(.3, '#a86e2a'), (.7, '#e8b864')]), .75); S.lathe(0, 0, 1.28, [(.23, 0), (.235, .01), (.135, .29), (.13, .285), (.225, 0)], n.m, seg=30); S.rock(0, 0, 1.4, .05, .05, .06, emit('#ffe0a0', 2.5), 2, 0, False)
@prop(1, 1)
def lamp_bunker(S):
    m = metal('#5d625a', .45); S.box(0, 0, 0, .3, .3, .04, m); S.cyl(0, 0, .04, .03, 1.0, m); S.box(0, 0, 1.0, .5, .16, .1, m, bevel=.02); S.box(0, -.03, 1.08, .46, .13, .16, emit('#ffd08a', 1.6), bevel=.05)
    for x in (-.2, -.1, 0, .1, .2): S.pipe([(x, -.1, 1.08), (x, -.11, 1.26), (x, .05, 1.27), (x, .06, 1.08)], .008, steel(), .04)
    S.pipe([(-.23, -.11, 1.17), (.23, -.11, 1.17)], .008, steel()); S.pipe([(.1, .05, 1.02), (.12, .1, .5), (.13, .12, .02)], .012, matte('#22201c'))
def bag(S, x, y, z, w, d, h, m, rz=0., seedp=.02):
    i = len(S.o); S.box(0, 0, 0, w, d, h, m, bevel=h*.42, dent=seedp, rot=(0, S.r.uniform(-.04, .04), 0)); S.box(w*.49, 0, h*.35, .04, d*.5, h*.3, m, bevel=.01); S.box(-w*.49, 0, h*.35, .04, d*.5, h*.3, m, bevel=.01); S.group(i, (x, y, z), (0, 0, rz))
@prop(2, 1)
def sandbags(S):
    ms = [matte(c, .35, 9, stains=.5, bump=.7, dirt=.6) for c in ('#87785a', '#7a6b4e', '#8f8265', '#6d6348')]
    for r in range(4):
        n = 4-(r % 2)-(r == 3)*0
        for i in range(n):
            for k, y in enumerate((-.14, .16) if r < 3 else (0,)): bag(S, (i-(n-1)/2)*.47+S.r.uniform(-.02, .02), y, r*.145, .5, .32, .17, S.r.choice(ms), S.r.uniform(-.07, .07), .035)
@prop(2, 1)
def barricade(S):
    ws = [wood(c, .4) for c in ('#6a4e35', '#5c4630', '#77593a')]
    for x in (-.7, .65):
        for s in (-1, 1): S.box(x, s*.22, .5, .09, .09, 1.15, ws[0], rot=(s*.38, 0, 0), cen=True)
        S.box(x, 0, .12, .07, .6, .07, ws[1])
    for z, a in ((.3, .05), (.55, -.06), (.8, .03)): S.box(0, -.2+z*.13-.04, z, 1.85, .035, .15, S.r.choice(ws), rot=(-.38*0, a, S.r.uniform(-.03, .03)), jit=.008)
    S.corr(.3, -.27, .05, .7, .75, rust(.1), rot=(-.12, .15, 0)); S.box(-.45, -.25, .15, .5, .02, .45, metal(YE, .6), rot=(-.12, -.1, 0), dent=.03); torus(S, .72, -.28, .3, .24, .09, matte('#24231f', .4, dirt=.7), 'y', rot=(-.35, 0, 0))
    def bw(t): return (-.9+1.8*t, .02+.07*cos(t*60), 1.06+.07*sin(t*60))
    S.pipe([bw(i/110) for i in range(111)], .006, steel('#77736a'), 0, 5)
@prop(1, 1)
def fence_wood(S):
    for x in (-.42, .4): S.box(x, .03, 0, .09, .09, 1.2, wood('#564330', .3, gray=.2), jit=.01)
    for i in range(6): S.box(-.415+i*.166, -.045, S.r.uniform(0, .05), .13, .026, S.r.uniform(.85, 1.15) if i != 3 else .55, wood(S.r.choice(('#6d563f', '#7a6349', '#5d4a37')), .4, gray=.3), rot=(0, S.r.uniform(-.05, .05), 0), jit=.012)
    for z in (.28, .82): S.box(0, -.015, z, 1.02, .035, .09, wood('#5f4a36', .3, gray=.2))
@prop(1, 1)
def fence_chain(S):
    m = metal('#6b706b', .5)
    for x in (-.49, .49): S.cyl(x, 0, 0, .026, 1.95, m); S.box(x, 0, 0, .12, .12, .06, matte('#6e6a61')); S.pipe([(x, 0, 1.93), (x, -.14, 2.12)], .012, m)
    for z in (.1, 1.88): S.pipe([(-.49, 0, z), (.49, 0, z)], .014, m)
    w = steel('#77786f'); p = .075; n = 13; H = 1.76
    for s in (-1, 1):
        for k in range(-26, 42):
            x0 = k*p-.49; a, b = [], []
            t0, t1 = max(0, (-.48-x0)*s if s > 0 else (x0-.48)), min(H, (.48-x0) if s > 0 else (x0+.48))
            if t1-t0 > .02: S.pipe([(x0+s*t0, s*.004, .11+t0), (x0+s*t1, s*.004, .11+t1)], .0042, w, 0, 4)
    for y, z in ((-.05, 1.99), (-.095, 2.05), (-.14, 2.11)): S.pipe([(-.49, y, z), (0, y, z-.02), (.49, y, z)], .005, w, 0, 5); [S.box(x+y, y, z-.015, .035, .012, .012, w, rot=(.6, .7, 0), bevel=0) for x in (-.35, -.18, 0, .17, .34)]
def pilfont(sz, f=STEN): return ImageFont.truetype(os.path.join(ROOT, 'assets/fonts', f), sz)
def art(w, h, bg, draw, noise_=.05, seed=0):
    im = Image.new('RGB', (w, h), bg); draw(ImageDraw.Draw(im), im); a = np.asarray(im).astype(float)/255; r = np.random.default_rng(seed); from scipy.ndimage import gaussian_filter as g
    k = g(r.standard_normal((h, w)), 6); k /= k.std(); k2 = g(r.standard_normal((h, w)), 1.5); k2 /= k2.std(); a = a*(1+noise_*(k+k2))[..., None]; m = np.clip(k*.7+k2*.5-1.1, 0, 1)[..., None]; return a*(1-m*.6)+np.array([.32, .24, .16])*m*.6
@prop(1, 1)
def sign_post(S):
    S.box(0, .02, 0, .09, .09, 1.95, wood('#594431', .3, gray=.2), jit=.01)
    for z, a, w, s, t in ((1.6, .06, .8, 1, 'WEST'), (1.32, -.05, .72, -1, 'WELL'), (1.05, .04, .62, 1, '17 KM')):
        m = wood(S.r.choice(('#7a6040', '#6d553a')), .3, gray=.2); q = w/2; prof = [(-q, -.09), (q-.1, -.09), (q, 0), (q-.1, .09), (-q, .09)]; prof = [(p*s, r) for p, r in prof]
        i = len(S.o); o = extr(S, prof, -.018, .018, m, .005); S.text(-.03*s, -.021, 0, t, .135, matte('#2a221a', .2), font=STEN); S.group(i, (.03*s, -.05, z), (0, a, 0))
    stones_ring(S, .13, 6, .07)
@prop(2, 1)
def notice_board(S):
    w = wood('#5b442f', .3); [S.box(x, 0, 0, .1, .1, 1.9, w) for x in (-.75, .75)]
    for i in range(5): S.box(0, 0, .75+i*.19, 1.5, .035, .184, wood('#7a6143', .4), jit=.003)
    for z in (.7, 1.7): S.box(0, -.01, z, 1.6, .07, .07, w)
    for s in (-1, 1): S.box(0, s*.13, 1.86, 1.8, .34, .03, wood('#4d3a29', .4), rot=(s*.5*-1, 0, 0))
    r = S.r; font = pilfont(20, 'ShareTechMono-Regular.ttf')
    for i, (x, z, pw, ph, t) in enumerate(((-.5, 1.42, .28, .36, 'WANTED'), (-.18, 1.35, .24, .3, 'WATER'), (.12, 1.46, .22, .26, 'WORK'), (.45, 1.36, .32, .4, 'MISSING'), (-.45, .97, .3, .24, 'TRADE'), (-.08, .98, .22, .28, 'CURFEW'), (.3, .92, .24, .2, 'RATIONS'))):
        def dr(d, im): 
            W, H = im.size; d.text((W/2, 14), t, font=font, fill=(60, 30, 22), anchor='mm')
            if i in (0, 3): d.rectangle((W*.28, 28, W*.72, H*.62), fill=(70, 60, 48)); d.ellipse((W*.4, H*.26, W*.6, H*.46), fill=(130, 112, 88)); d.rectangle((W*.34, H*.46, W*.66, H*.62), fill=(50, 45, 38))
            for y in range(int(H*.68) if i in (0, 3) else 30, H-10, 8): d.line((10, y, W-10-r.randint(0, 25), y), fill=(70, 60, 48), width=3)
        S.quad(x, -.024-.004*i, z, pw, ph, image_mat('note%d' % i, art(int(pw*380), int(ph*380), r.choice(((176, 162, 128), (164, 148, 112), (150, 142, 122))), dr, .05, i)), (pi/2, r.uniform(-.12, .12), 0)); S.cyl(x, -.05, z+ph/2-.03, .01, .012, steel(), 'y', seg=6)
@prop(1, 1)
def water_pump(S):
    m = metal(RE, .5, .6); S.cyl(0, 0, 0, .3, .1, matte('#6e6a61'), seg=30); S.cyl(0, 0, .1, .12, .05, m); S.cyl(0, 0, .15, .075, .6, m, ribs=[(.3, .012, .02)]); S.cyl(0, 0, .72, .11, .28, m, ribs=[(.1, .02, .02), (.9, .02, .02)]); S.cyl(0, 0, 1.0, .06, .12, m, r2=.03)
    S.pipe([(0, -.08, .85), (0, -.28, .87), (0, -.33, .74)], .035, m, .1); S.pipe([(0, .05, 1.06), (0, .13, 1.12), (.02, .32, 1.0), (.04, .42, .62)], .018, m, .06); S.pipe([(0, 0, 1.0), (0, 0, 1.18)], .012, steel()); S.box(0, .05, 1.1, .03, .2, .04, m)
    S.cyl(0, -.34, .09, .12, .24, metal('#767a72', .45), r2=.145, seg=22); S.cyl(0, -.34, .29, .125, .01, matte('#3c4a46', rough=.1), seg=22); torus(S, 0, -.34, .33, .145, .008, steel(), 'z')
@prop(2, 2, rot=True)
def well(S):
    ms = [matte(c, .35, 7, edge=.35) for c in ('#77706a', '#69635a', '#857d70')]
    for r in range(4):
        n = 15
        for i in range(n): a = (i+.5*(r % 2))/n*2*pi; S.box(cos(a)*.66, sin(a)*.66, r*.19, .24, .27, .185, S.r.choice(ms), rot=(0, 0, a), jit=.018, bevel=.03)
    for i in range(12): a = i/12*2*pi; S.box(cos(a)*.66, sin(a)*.66, .76, .32, .36, .07, ms[2], rot=(0, 0, a), jit=.012, bevel=.02)
    S.cyl(0, 0, .3, .55, .01, matte('#12181a', rough=.08, spec=.8)); w = wood('#5b442f', .3)
    for x in (-.74, .74): S.box(x, 0, 0, .1, .1, 1.95, w)
    S.cyl(0, 0, 1.45, .06, 1.44, w, 'x'); S.cyl(0, 0, 1.45, .085, .3, matte('#8a7a58', .3, 20), 'x'); S.pipe([(.8, 0, 1.45), (.92, 0, 1.45), (.92, -.15, 1.3), (1.0, -.15, 1.3)], .014, steel()); S.pipe([(.02, -.08, 1.45), (.02, -.08, .98)], .01, matte('#8a7a58'))
    S.cyl(.02, -.08, .72, .11, .24, wood('#6b5034'), r2=.13, ribs=[(.2, .006, .015), (.8, .006, .015)]); S.pipe([(-.1, -.08, .94), (.02, -.08, 1.06), (.14, -.08, .94)], .007, steel())
    for s in (-1, 1):
        for k in range(4): S.box(0, s*(.1+k*.15), 2.02-k*.09, 1.85-S.r.uniform(0, .1), .19, .025, wood(S.r.choice(('#54402c', '#614b34')), .4, gray=.2), rot=(-s*.55, 0, S.r.uniform(-.02, .02)), jit=.006)
@prop(2, 2)
def water_tank(S):
    m = metal('#5a6e66', .5, .6); f = rust(.05)
    for x in (-.6, .6):
        for y in (-.6, .6): S.box(x, y, 0, .09, .09, 1.35, f)
    for z in (.15, 1.25):
        for s in (-1, 1): S.box(0, s*.6, z, 1.2, .05, .07, f); S.box(s*.6, 0, z, .05, 1.2, .07, f)
    S.pipe([(-.6, -.63, .2), (.6, -.63, 1.25)], .015, f); S.pipe([(.6, -.63, .2), (-.6, -.63, 1.25)], .015, f); S.pipe([(.63, -.6, .2), (.63, .6, 1.25)], .015, f); S.pipe([(.63, .6, .2), (.63, -.6, 1.25)], .015, f)
    S.box(0, 0, 1.32, 1.5, 1.5, .06, wood('#5b4733')); S.cyl(0, 0, 1.38, .72, 1.35, m, seg=48, dent=.012, rings=8, ribs=[(.04, .015, .02), (.35, .012, .015), (.68, .012, .015), (.97, .015, .02)]); S.cyl(0, 0, 2.72, .75, .28, m, r2=.08, seg=48); S.cyl(0, 0, 2.98, .1, .08, m)
    S.pipe([(.3, -.62, 1.5), (.3, -.8, 1.5), (.3, -.8, .5), (.3, -.95, .5)], .035, f, .1); torus(S, .3, -.88, .62, .07, .012, metal(RE), 'z'); [S.pipe([(x, -.76, 1.35), (x, -.76, 2.7)], .012, f) for x in (-.35, -.1)]; [S.pipe([(-.35, -.76, 1.5+.2*i), (-.1, -.76, 1.5+.2*i)], .01, f) for i in range(6)]
    S.text(-.0, -.735, 2.05, 'H2O', .3, matte('#a69d83', stains=.6), font=STEN) if 0 else None
@prop(2, 1)
def generator(S):
    m = metal(YE, .42, .7); d = metal(DK, .4)
    for y in (-.32, .32): S.box(0, y, 0, 1.7, .09, .1, d)
    S.box(-.3, 0, .12, .9, .62, .66, m, bevel=.03, dent=.005); [S.box(-.3-.3+i*.075, -.315, .3, .03, .02, .34, matte('#151411')) for i in range(9)]
    S.cyl(.4, 0, .45, .24, .55, metal('#5f6360', .4), 'x', ribs=[(.15, .02, .02), (.5, .02, .02), (.85, .02, .02)]); S.box(.4, 0, .1, .4, .4, .14, d); S.box(.78, 0, .2, .12, .4, .6, d, bevel=.02)
    S.box(-.3, 0, .78, .8, .45, .14, metal(OL, .45), bevel=.04); S.cyl(-.5, 0, .92, .05, .04, steel()); S.pipe([(.05, .15, .7), (.18, .15, .75), (.18, .15, 1.2)], .035, rust(), .1); S.cyl(.18, .15, .9, .07, .22, rust(.1))
    S.box(.42, -.05, .72, .36, .3, .22, metal(GR, .35), bevel=.02); S.cyl(.34, -.21, .84, .05, .02, emit('#e0a040', .8), 'y'); S.cyl(.46, -.21, .84, .05, .02, matte('#b5ad92'), 'y'); S.cyl(.55, -.21, .77, .015, .03, emit('#d23a1c', 1.6), 'y'); S.pipe([(.6, -.2, .76), (.75, -.4, .4), (.7, -.45, .02), (.4, -.48, .02)], .016, matte('#1d1b18'), .15)
@prop(1, 1)
def transformer(S):
    m = metal('#5e6b62', .5); S.box(0, 0, 0, .8, .7, .1, matte('#6e6a61')); S.box(0, 0, .1, .56, .44, .95, m, bevel=.03); 
    for s in (-1, 1): [S.box(-.22+i*.088, s*.29, .2, .025, .14, .72, m, bevel=.008) for i in range(6)]
    [S.box(.34, -.15+i*.1, .2, .12, .025, .72, m, bevel=.008) for i in range(4)]; S.box(0, 0, 1.05, .6, .48, .05, m); c = matte('#6d4a36', .2, rough=.3, spec=.6)
    for x in (-.18, 0, .18): S.cyl(x, 0, 1.1, .035, .32, c, ribs=[(t, .03, .012) for t in (.15, .35, .55, .75)]); S.cyl(x, 0, 1.42, .015, .07, steel()); S.pipe([(x, 0, 1.47), (x*1.3, .2, 1.52), (x*1.5, .42, 1.3)], .009, matte('#1d1b18'))
    S.cyl(-.2, .16, 1.22, .09, .5, m, 'x'); y = matte('#a88a32', stains=.5); extr(S, [(-.11, .55), (.11, .55), (0, .75)], -.375, -.367, y, .003); S.text(0, -.38, .625, '!', .15, matte('#1a1814'), font=STEN)
@prop(1, 1)
def server_rack(S):
    m = metal('#41464a', .3, .6); S.box(0, .03, 0, .7, .7, 1.95, m, bevel=.012); S.box(0, -.325, .06, .6, .02, 1.82, matte('#141412'))
    z = .1
    while z < 1.75:
        h = S.r.choice((.09, .09, .14, .2)); k = S.r.random(); S.box(0, -.335, z, .56, .03, h-.012, metal(S.r.choice(('#555a58', '#4a4e4e', '#63655c')), .22), bevel=.004) if k > .12 else None
        if k > .12:
            for i in range(S.r.randint(3, 9)): S.box(.24-i*.03, -.353, z+h*.5, .012, .006, .012, emit(S.r.choice(('#7fd63a', '#ffa528', '#ffa528', '#d6391e', '#2a2a22')), 1.6), bevel=0)
            [S.box(-.2+i*.02, -.352, z+.015, .008, .005, h-.045, matte('#0f0f0d'), bevel=0) for i in range(7)]
        z += h
    for i in range(3): S.pipe([(-.12+i*.1, -.34, S.r.uniform(.4, 1.6)), (-.1+i*.1, -.42, S.r.uniform(.5, 1.)), (-.15+i*.12, -.38, .3), (-.1+i*.1, -.34, .12)], .011, matte(('#5a2418', '#26241f', '#5c5330')[i]), .12)
    [S.box(-.2+i*.1, .05, 1.95, .05, .4, .008, matte('#141412'), bevel=0) for i in range(5)]
def _console(S, broken):
    m = metal('#5b645a', .4 if not broken else .6, .6); d = metal(DK, .35)
    extr(S, [(-.3, 0), (.36, 0), (.36, 1.18), (.2, 1.18), (.06, .86), (-.34, .74), (-.34, .66), (-.24, .6), (-.24, 0)], -.86, .86, m, .012, 'yz')
    for x in (-.55, 0, .55):
        S.box(x, -.245, .08, .5, .012, .48, metal('#667063', .45), bevel=.006)
        i = len(S.o); S.box(0, 0, 0, .5, .02, .27, d, cen=True)
        S.quad(0, -.0115, 0, .42, .2, matte('#0c0d0c', rough=.2) if broken and x != .55 else screen('#ffae3c' if x else '#8fce4a', 1.5 if not broken else .35)); S.group(i, (x, .125, 1.025), (-.41, 0, 0))
    r = S.r
    for x in np.arange(-.78, .8, .075):
        for j in range(3):
            y = -.28+j*.1; z = .765+(y+.34)*.3; k = r.random()
            if broken and k > .55: continue
            if k < .5: S.box(x, y, z, .035, .045, .018, matte(r.choice(('#a09674', '#7a2f22', '#3d3b34', '#57705e')), dirt=.2), rot=(.29, 0, 0), bevel=.004)
            elif k < .7: S.cyl(x, y, z, .015, .025, emit(r.choice(('#ffa030', '#d23a1c', '#8fd040')), 1.3 if not broken else .1), seg=10)
            else: S.cyl(x, y, z, .02, .035, matte('#1b1a17'), seg=12)
    if broken:
        S.box(-.1, -.3, .62, .5, .02, .4, m, rot=(.5, .2, .1), dent=.04); [S.pipe([(x, -.24, .4), (x+.05, -.4, .3+.1*x), (x+.1, -.42, .02), (x+.25, -.44, .02)], .01, matte(c), .1) for x, c in ((-.3, '#5a2418'), (-.15, '#26241f'), (0, '#5c5330'))]
        for i in range(14): a = r.uniform(-.8, .8); S.box(a, -.42+r.uniform(-.06, .06), 0, r.uniform(.03, .09), .05, .02, S.r.choice((m, d, matte('#1a1c1a', rough=.2))), rot=(0, 0, r.uniform(0, 3)))
        S.box(-.25, -.242, .1, .4, .02, .4, matte('#11100e'))
@prop(2, 1)
def console(S): _console(S, False)
@prop(2, 1)
def console_broken(S): _console(S, True)
def flange(S, x, y, z, r, ax, m): S.cyl(x, y, z, r*1.55, .05, m, ax, cen=True, bevel=.006); 
@prop(2, 1)
def pipe_cluster(S):
    a, b, c = metal('#5c6a60', .5), rust(), metal('#7a5a35', .5)
    S.pipe([(-.95, .1, .35), (.95, .1, .35)], .16, a, 0, 24); [flange(S, x, .1, .35, .16, 'x', a) for x in (-.9, -.05, .9)]; [S.box(x, .1, 0, .1, .3, .2, matte('#6e6a61')) for x in (-.6, .6)]
    S.pipe([(-.95, -.25, .14), (.2, -.25, .14), (.2, -.25, .95), (.95, -.25, .95)], .07, b, .16, 16); [flange(S, *p, .07, q, b) for p, q in (((-.4, -.25, .14), 'x'), ((.2, -.25, .6), 'z'), ((.7, -.25, .95), 'x'))]
    S.pipe([(-.95, .3, .8), (-.3, .3, .8), (-.3, .3, 1.15), (.95, .3, 1.15)], .055, c, .13, 14); S.pipe([(-.55, .1, .5), (-.55, .1, 1.0)], .04, a); torus(S, -.55, .1, 1.02, .12, .015, metal(RE), 'z'); [S.cyl(-.55, .1, 1.02, .01, .24, steel(), 'x', rot=(0, 0, q)) for q in (0, pi/2)]
    [S.box(x, .3, 0, .05, .05, z, b) for x, z in ((-.8, .76), (.5, 1.1))]; S.box(.8, -.25, 0, .05, .05, .88, b); S.cyl(.45, -.34, .97, .06, .04, matte('#b3ab8e'), 'y'); S.cyl(-.0, .1, .53, .05, .1, a)
@prop(1, 1)
def vent(S):
    m = metal('#6c7270', .42, .6); S.box(0, 0, 0, .78, .62, .72, m, bevel=.012, dent=.006); S.box(0, -.315, .08, .64, .015, .56, matte('#10100e'))
    [S.box(0, -.325, .11+i*.075, .62, .05, .012, m, rot=(.6, 0, 0), bevel=.002) for i in range(7)]; [S.box(x, -.325, .06, .045, .025, .6, m) for x in (-.33, .33)]; [S.box(0, -.325, z, .7, .025, .045, m) for z in (.05, .63)]; S.cyl(0, 0, .72, .22, .1, m); S.cyl(0, 0, .81, .19, .02, matte('#10100e')); [S.box(0, 0, .825, .36, .06, .012, steel(), rot=(.3, 0, a)) for a in (0, pi/3, 2*pi/3)]
@prop(1, 1)
def valve_wheel(S):
    m = metal('#566058', .5); S.box(0, .1, 0, .5, .4, .06, matte('#6e6a61')); S.pipe([(0, .15, 0), (0, .15, .85), (0, .15, 1.0)], .08, m, 0, 18); S.cyl(0, .15, .62, .13, .22, m); S.cyl(0, .15, .06, .13, .05, m); S.cyl(0, .15, 1.0, .09, .03, m); S.cyl(0, 0, .73, .05, .25, m, 'y'); r = metal(RE, .35, .7)
    torus(S, 0, -.17, .73, .25, .024, r); S.cyl(0, -.17, .73, .05, .05, r, 'y'); [S.box(0, -.17, .73, .5, .022, .035, r, rot=(0, a, 0), cen=True) for a in (.3, .3+pi/3, .3+2*pi/3)]; S.pipe([(-.3, .15, .3), (-.08, .15, .3)], .035, m); S.pipe([(.08, .15, .45), (.35, .15, .45), (.35, .15, 0)], .035, m)
@prop(1, 1)
def fuse_box(S):
    m = metal('#5f665d', .45); [S.box(x, .1, 0, .05, .05, 1.5, rust(.1)) for x in (-.24, .24)]; S.box(0, .02, .75, .6, .18, .75, m, bevel=.012); S.box(0, -.075, .79, .52, .01, .67, matte('#1c1b17'))
    for r in range(3):
        for i in range(4): k = S.r.random(); S.cyl(-.18+i*.12, -.09, .9+r*.2, .035, .05, matte('#a79f86' if k > .25 else '#201e1a', rough=.4), 'y', seg=14); S.cyl(-.18+i*.12, -.117, .9+r*.2, .014, .012, emit('#ff9c30' if k > .5 else '#381a10', 1.3), 'y', seg=8)
    S.box(-.52, -.19, .75, .42, .02, .75, m, rot=(0, 0, .75)) if 0 else S.box(-.42, -.22, .76, .02, .5, .73, m, rot=(0, 0, -.45), bevel=.006)
    for i, x in enumerate((-.15, 0, .15)): S.pipe([(x, .02, .76), (x, .04, .4), (x*1.6, .06, .02)], .017, matte('#25231f' if i != 1 else '#5a2418'), .1)
@prop(1, 1)
def lever_panel(S):
    m = metal('#5b6359', .42); S.box(0, .08, 0, .5, .3, .06, m); S.box(0, .12, .05, .34, .16, .75, m); S.box(0, .06, .72, .66, .22, .62, m, bevel=.02); S.box(0, -.055, .76, .58, .01, .53, metal(DK, .3))
    for i, (x, a) in enumerate(((-.18, .6), (0, -.7), (.18, .6))):
        S.box(x, -.065, .84, .05, .012, .3, matte('#0f0f0d')); S.pipe([(x, -.06, .99), (x, -.06-.2*cos(a), .99+.2*sin(a))], .014, steel()); S.rock(x, -.06-.21*cos(a), .99+.21*sin(a), .035, .035, .035, matte('#8a2a1e' if i != 1 else '#a08430', dirt=.1, rough=.4), 2, 0, False); S.cyl(x, -.065, 1.22, .022, .02, emit('#d23a1c' if a > 0 else '#8fd040', 1.5), 'y', seg=12)
    S.pipe([(.2, .15, .75), (.24, .2, .4), (.22, .2, .02)], .025, matte('#1f1d1a'))
@prop(3, 1)
def conveyor(S):
    m = metal('#55605a', .5); 
    for y in (-.36, .36): S.box(0, y, .58, 2.9, .06, .16, m)
    for x in (-1.25, 0, 1.25): [S.box(x, y, 0, .07, .06, .6, m) for y in (-.36, .36)]; S.box(x, 0, .2, .05, .7, .05, m)
    b = matte('#2f2d29', .4, 12, rough=.7, dirt=.4); [S.cyl(x, 0, .67, .065, .66, steel(), 'y') for x in (-1.4, 1.4)]; S.box(0, 0, .715, 2.8, .62, .02, b, dent=.01); [S.box(-1.3+i*.26, 0, .733, .015, .6, .012, matte('#45413a'), bevel=0) for i in range(11)]
    [S.cyl(-1.2+i*.3, 0, .6, .045, .66, steel(), 'y') for i in range(9)]; S.box(.9, -.48, .5, .36, .2, .3, metal(YE, .4)); S.cyl(.9, -.6, .65, .05, .03, matte('#8a2a1e'), 'y')
    S.box(-.7, .02, .737, .34, .3, .2, matte('#7c6446', .3)); S.box(-.7, .02, .938, .06, .3, .004, matte('#9d8c62'), bevel=0); S.rock(.2, 0, .79, .1, .08, .06, rust()); S.box(.5, .05, .737, .2, .16, .12, metal(TE), rot=(0, 0, .4))
@prop(2, 1)
def workbench(S):
    w = wood('#66492f', .4); [S.box(0, -.26+i*.17, .82, 1.8, .165, .07, w, jit=.003) for i in range(4)]; d = wood('#4d3826', .3)
    for x in (-.8, .8): [S.box(x, y, 0, .1, .1, .82, d) for y in (-.26, .26)]; S.box(x, 0, .2, .06, .5, .08, d)
    S.box(0, 0, .22, 1.6, .5, .03, d); S.box(-.4, 0, .25, .4, .3, .22, metal(RE, .5)); _goods(S, .25, .7, .3, 0) if 0 else S.box(.35, .02, .25, .45, .34, .2, wood('#6b5338')); S.box(0, .3, .89, 1.8, .03, .6, wood('#5b4530', .3)); k = steel('#77756c')
    for x, L in ((-.7, .3), (-.58, .24), (-.46, .34), (.1, .26)): S.box(x, .275, 1.4-L, .025, .02, L, k); S.box(x, .275, 1.4-L, .07, .022, .04, k)
    S.pipe([(-.2, .27, 1.1), (-.2, .26, 1.35), (0, .26, 1.35), (0, .27, 1.1)], .012, k); torus(S, .4, .27, 1.25, .1, .02, matte('#26241f')); S.box(.68, .275, 1.12, .2, .02, .28, matte('#9f977c'))
    v = metal(TE, .4, .8); S.cyl(-.62, -.16, .89, .07, .06, v); S.box(-.62, -.2, .95, .12, .26, .1, v, bevel=.02); S.box(-.62, -.36, .94, .16, .04, .13, v); S.pipe([(-.62, -.36, .97), (-.62, -.45, .97)], .014, k); S.pipe([(-.72, -.45, .97), (-.52, -.45, .97)], .009, k)
    S.box(.1, -.1, .89, .3, .2, .11, metal('#6a6e66')); [S.cyl(.02+i*.08, -.12, 1.0, .015, .05, k) for i in range(3)]; S.box(.5, -.18, .89, .28, .035, .02, k, rot=(0, 0, .5)); S.cyl(.68, .06, .89, .05, .12, metal(YE)); S.box(.4, .1, .89, .1, .1, .08, matte('#5a2418'))
@prop(2, 1)
def machine_press(S):
    m = metal('#4d6660', .42, .7); d = metal(DK, .4); S.box(0, 0, 0, 1.5, .86, .16, d, bevel=.02); S.box(0, .05, .16, 1.1, .7, .55, m, bevel=.03); S.box(0, -.02, .71, .9, .6, .08, steel()); [S.box(x, .05, .71, .2, .55, 1.0, m, bevel=.03) for x in (-.48, .48)]
    S.box(0, .05, 1.62, 1.24, .66, .5, m, bevel=.04); S.cyl(0, -.02, 1.2, .1, .46, steel('#8a8a82')); S.box(0, -.02, 1.1, .56, .42, .14, metal(YE, .4)); S.cyl(0, .05, 2.1, .2, .16, m); S.cyl(.69, .05, 1.85, .3, .1, d, 'x', seg=36, ribs=[(.5, .02, .02)]); S.cyl(.76, .05, 1.85, .07, .08, steel(), 'x')
    [S.box(-.18+i*.12, -.31, .3, .07, .02, .25, matte('#141311')) for i in range(4)]; S.box(-.48, -.27, 1.05, .15, .08, .3, d); [S.cyl(-.48, -.32, 1.12+.07*i, .02, .025, emit(c, 1.), 'y', seg=12) for i, c in enumerate(('#7a1d12', '#8fd040', '#ffa030'))]; S.box(0, -.31, 1.78, .5, .02, .14, metal(YE, .4)); [S.box(-.2+i*.1, -.323, 1.78, .035, .006, .14, matte('#1b1a16'), rot=(0, .5, 0), bevel=0) for i in range(5)]
    S.box(.05, -.05, .79, .4, .24, .02, rust())
@prop(6, 2)
def cargo_container(S):
    m = metal('#6b3f2e', .5, .6); f = metal('#5a3426', .55); L, W, H = 5.8, 1.9, 2.3
    S.box(0, 0, .1, L-.1, W-.1, H-.18, m); 
    for y in (-1, 1): S.corr(0, y*(W/2-.03), .14, L-.2, H-.28, m, pitch=.24, amp=.03)
    S.corr(-(L/2-.03), 0, .14, W-.2, H-.28, m, pitch=.24, amp=.03, rot=(0, 0, pi/2)); 
    S.grid(lambda u, v: ((u-.5)*(L-.1), (v-.5)*(W-.1), H-.05+.018*sin(u*24*2*pi)), 200, 6, m)
    for x in (-L/2, L/2):
        for y in (-W/2, W/2): S.box(x-math.copysign(.06, x), y-math.copysign(.06, y), 0, .13, .13, H, f); [S.box(x-math.copysign(.07, x), y-math.copysign(.07, y), z, .17, .17, .13, steel('#5b554c')) for z in (0, H-.12)]
        [S.box(x-math.copysign(.05, x), 0, z, .1, W, .12, f) for z in (.03, H-.12)]
    for y in (-W/2, W/2): [S.box(0, y-math.copysign(.05, y), z, L, .1, .12, f) for z in (.03, H-.12)]
    for s in (-1, 1):
        S.box(L/2-.02, s*.42, .16, .05, .8, H-.32, m, dent=.01)
        for q in (.2, .62): S.cyl(L/2+.03, s*q, .15, .018, H-.32, steel()); [S.box(L/2+.03, s*q, z, .05, .09, .05, steel()) for z in (.25, 1.1, H-.4)]; S.box(L/2+.045, s*q-.06*s, 1.05, .02, .2, .03, steel())
    t = matte('#a59a80', stains=.7, dirt=.2); S.text(-1.7, -W/2-.012, 1.55, 'KESTREL 21', .42, t, font=STEN); S.text(2.0, -W/2-.012, 1.75, '0417-B', .18, t, font=STEN)
def wheel(S, x, y, z, R=.33, w=.2, flat=False, ax='y', hub='#77736a'):
    t = matte('#262421', .4, 9, dirt=.7, edge=.4); torus(S, x, y, z, R-w*.38, w*.42, t, ax, 36, 12); S.cyl(x, y, z, R*.66, w*.6, rust(.1), ax, seg=26); S.cyl(x, y, z, R*.42, w*.74, metal(hub, .5), ax, seg=22); S.cyl(x, y, z, .05, w*.9, steel(), ax, seg=12)
def rr3(cx, cy, hx, hy, r, z, k=5): return [(cx+x, cy+y, z) for x, y in rrect(hx, hy, r, k)]
def car_body(S, m, st, hw):
    """st: (x, zbottom, ztop, halfwidth factor)"""
    secs = [[(x, y, (zb+zt)/2+z) for y, z in rrect(hw*f, (zt-zb)/2, .13, 5)] for x, zb, zt, f in st]; return loft(S, secs, m, dent=.018, ang=.9)
@prop(4, 2)
def car_wreck(S):
    m = metal('#56645f', .66, .7, dirt=.6); d = matte('#12110f', .3, dirt=.1); ch = steel('#7f7c72')
    car_body(S, m, [(-2.08, .42, .72, .78), (-2.0, .3, .86, .92), (-1.6, .28, .93, 1), (-.9, .27, .97, 1.02), (.2, .27, .96, 1.02), (.9, .28, .93, 1), (1.6, .3, .86, .97), (1.98, .34, .78, .9), (2.08, .42, .68, .78)], .83)
    loft(S, [rr3(-.45, 0, 1.18, .74, .2, .93), rr3(-.42, 0, 1.0, .68, .2, 1.15), rr3(-.38, 0, .78, .6, .18, 1.36)], d, dent=.01)
    loft(S, [rr3(-.38, 0, .80, .62, .2, 1.34), rr3(-.38, 0, .82, .63, .22, 1.38), rr3(-.38, 0, .7, .54, .22, 1.435), rr3(-.38, 0, .4, .3, .2, 1.45)], m, dent=.03)
    for s in (-1, 1):
        for a, b in (((.68, .69), (.36, .57)), ((-.5, .745), (-.42, .615)), ((-1.52, .67), (-1.1, .56))): S.pipe([(a[0], s*a[1], .94), ((a[0]+b[0])/2+.03, s*((a[1]+b[1])/2+.012), 1.17), (b[0], s*b[1], 1.36)], .035, m, 0, 8)
        S.pipe([(-1.98, s*.80, .70), (1.9, s*.80, .66)], .012, ch); S.box(-.45, s*.853, .78, .16, .02, .03, ch); [S.box(x, s*.848, .4, .012, .012, .5, d, bevel=0) for x in (.55, -.48, -1.35)]
        for x in (-1.32, 1.28): S.cyl(x, s*.785, .36, .40, .14, d, 'y', seg=30)
    wheel(S, -1.32, -.86, .3); wheel(S, 1.28, .86, .3); wheel(S, -1.32, .86, .3); S.box(1.28, -.74, 0, .3, .3, .2, matte('#77706a')); S.cyl(1.28, -.86, .34, .15, .05, rust(), 'y')
    S.pipe([(2.1, -.72, .44), (2.17, -.4, .42), (2.17, .5, .42), (2.1, .72, .46)], .05, ch, .1); S.box(2.05, 0, .52, .05, .9, .18, d); [S.box(2.08, -.36+i*.12, .52, .02, .03, .18, ch) for i in range(7)]
    for y in (-.6, .6): S.cyl(2.04, y, .64, .1, .07, ch, 'x'); S.cyl(2.075, y, .64, .08, .02, glass('#8a9088', .9) if y > 0 else d, 'x')
    [S.box(-2.08, y, .56, .04, .16, .12, matte('#5a1a14', rough=.3)) for y in (-.6, .6)]; S.box(1.25, .1, .955, 1.05, 1.2, .025, m, rot=(0, -.13, .04), dent=.04)
    S.rock(-.3, .2, 1.45, .2, .16, .03, matte('#5a5040'), 2, .3); 
    for i in range(12): S.box(S.r.uniform(-1.9, 1.9), -.98+S.r.uniform(-.06, .06), 0, .07, .05, .02, rust(), rot=(0, 0, S.r.uniform(0, 3)))
@prop(6, 2)
def truck_wreck(S):
    m = metal('#5c6148', .52, .7, dirt=.6); d = matte('#12110f', .3, dirt=.1); fr = rust(.15); w = wood('#5e4a36', .4, gray=.2)
    for y in (-.4, .4): S.box(-.1, y, .55, 5.5, .1, .16, fr)
    loft(S, [rr3(1.25, 0, .72, .88, .1, .7), rr3(1.25, 0, .74, .9, .1, 1.0), rr3(1.25, 0, .72, .88, .12, 1.35), rr3(1.2, 0, .6, .8, .14, 1.95), rr3(1.2, 0, .45, .66, .14, 2.03)], m, dent=.02)
    secs = [[(x, y, (zb+zt)/2+z) for y, z in rrect(h, (zt-zb)/2, .12, 5)] for x, zb, zt, h in ((1.8, .72, 1.36, .6), (2.4, .72, 1.3, .55), (2.72, .74, 1.22, .5), (2.78, .8, 1.14, .44))]; loft(S, secs, m, dent=.018)
    for s in (-1, 1):
        extr(S, [(.75, 1.4), (1.66, 1.4), (1.56, 1.84), (.82, 1.84)], s*.835, s*.868, d, .004); S.box(1.15, s*.905, 1.2, .15, .02, .03, steel()); [S.box(x, s*.898, .75, .012, .012, .6, d, bevel=0) for x in (.66, 1.74)]
        S.grid(lambda u, v: (2.35+.52*cos(pi*(1-u)), s*(.52+v*.38), .66+.40*sin(pi*u)), 18, 3, m, thick=.03); S.cyl(2.5, s*.72, 1.16, .1, .12, m, 'x'); S.cyl(2.565, s*.72, 1.16, .08, .02, glass('#8a9088', .9) if s > 0 else d, 'x')
    i = len(S.o); S.quad(0, 0, 0, 1.3, .46, glass('#39423e', .92)); S.group(i, (1.905, 0, 1.63), (0, 0, pi/2)); S.group(i) ; 
    S.o[-1].matrix_world = Matrix.Translation((1.905, 0, 1.64))@Euler((0, -.2, 0)).to_matrix().to_4x4()@Euler((pi/2, 0, pi/2)).to_matrix().to_4x4()
    S.box(2.79, 0, .84, .03, .75, .32, d); [S.box(2.81, -.33+k*.11, .82, .025, .035, .36, m) for k in range(7)]; S.box(2.88, 0, .55, .1, 1.7, .16, fr, dent=.02)
    for x, sd in ((2.35, 1), (-1.2, 1), (-2.05, 1), (2.35, -1), (-1.2, -1), (-2.05, -1)):
        if (x, sd) == (-2.05, -1): S.cyl(x, sd*.72, .42, .17, .08, rust(), 'y'); continue
        wheel(S, x, sd*.72, .42, .42, .26)
    S.box(-1.2, 0, .72, 3.2, 1.8, .08, fr); [S.box(-1.2, -.8+k*.2, .8, 3.2, .19, .03, w, jit=.004) for k in range(9)]
    for s in (-1, 1):
        for z in (.88, 1.08, 1.28):
            if not (s == -1 and z == 1.28): S.box(-1.2, s*.89, z, 3.2, .03, .16, w, jit=.008, rot=(0, .0, 0))
        [S.box(x, s*.92, .75, .06, .04, .75, fr) for x in (-2.7, -1.9, -1.1, -.3, .3)]
    [S.box(.36, 0, z, .03, 1.75, .16, w, jit=.006) for z in (.88, 1.08, 1.28)]
    for x in (-2.65, -1.4): S.pipe([(x, -.9, 1.4), (x, -.88, 1.95), (x, -.5, 2.25), (x, .5, 2.25), (x, .88, 1.95), (x, .9, 1.4)], .022, fr, .25)
    c = matte('#5d5a43', .4, 6, stains=.6, bump=.8); S.grid(lambda u, v: (-2.72+u*1.45, .92*-cos(pi*(.33+.67*v)), 1.42+.86*sin(pi*(.33+.67*v))**.6-.07*sin(pi*u)*sin(pi*v)+.03*mnoise.noise((u*5, v*7, 1))), 22, 28, c, thick=.015)
    _crate(S, .6, .5, '#6d543a', .83, -.4, .3, .2); _barrel(S, RE, .25, .75, -.15, -.45, .83)
@prop(2, 1)
def motorcycle(S):
    k = metal('#33332f', .4); r = metal(RE, .42, .7); s = steel('#77746b')
    for x in (-.62, .64):
        torus(S, x, 0, .31, .26, .052, matte('#24221f', .4, dirt=.7), 'y', 40); torus(S, x, 0, .31, .21, .014, s, 'y', 36); S.cyl(x, 0, .31, .05, .12, s, 'y'); [S.pipe([(x, -.03, .31), (x+cos(a)*.21, 0, .31+sin(a)*.21)], .004, s, 0, 4) for a in np.arange(0, 6.28, .45)]
    for y in (-.075, .075): S.pipe([(.64, y, .31), (.42, y, .82), (.38, y, .92)], .02, s); S.pipe([(-.62, y, .31), (-.2, y*1.2, .32), (-.1, y*1.2, .34)], .018, k); S.pipe([(-.6, y*1.3, .34), (-.42, y*1.3, .66)], .022, s)
    S.pipe([(.4, 0, .82), (-.1, 0, .72), (-.5, 0, .68)], .024, k); S.pipe([(.4, 0, .78), (.22, 0, .3), (-.12, 0, .28), (-.2, 0, .68)], .022, k)
    S.box(.04, 0, .28, .34, .2, .2, s, bevel=.04); S.cyl(.08, 0, .46, .075, .2, metal('#5c5a52', .4), ribs=[(t, .022, .008) for t in (.15, .3, .45, .6, .75, .9)], rot=(0, .15, 0)); S.cyl(-.02, -.12, .36, .09, .06, s, 'y')
    S.box(.14, 0, .7, .44, .22, .2, r, bevel=.09, taper=.75); S.cyl(.14, 0, .89, .03, .02, s); S.box(-.3, 0, .72, .5, .22, .09, matte('#3a2a1e', .3, dirt=.3), bevel=.04, dent=.012); S.grid(lambda u, v: (-.62+.34*cos(.4+u*2.0), (v-.5)*.15, .31+.34*sin(.4+u*2.0)), 14, 3, r, thick=.012); S.grid(lambda u, v: (.64+.34*cos(.7+u*1.9), (v-.5)*.13, .31+.34*sin(.7+u*1.9)), 14, 3, r, thick=.012)
    S.pipe([(.3, -.34, .98), (.36, -.14, 1.0), (.36, .14, 1.0), (.3, .34, .98)], .014, s, .05); [S.cyl(.29, y, .98, .022, .12, matte('#1b1a17'), 'y') for y in (-.33, .33)]; S.cyl(.47, 0, .84, .08, .11, k, 'x'); S.cyl(.53, 0, .84, .068, .02, glass('#9a9a88', .9), 'x')
    S.pipe([(.12, -.08, .5), (.24, -.13, .34), (.05, -.15, .2), (-.75, -.15, .24)], [.02]*8+[.032]*20, s, .1); S.box(-.42, -.18, .42, .34, .13, .26, matte('#4e3a26', .3), bevel=.03); S.pipe([(-.05, -.12, .25), (-.1, -.3, .01)], .012, s)
    S.group(0, rot=(.13, 0, 0)); S.group(0, (0, .04, .0))
def _stall(S, cloth, seed):
    w = wood('#5b4530', .3); S.r.seed(seed)
    for x in (-.92, .92): S.box(x, -.72, 0, .07, .07, 1.95, w, jit=.006); S.box(x, .55, 0, .07, .07, 2.3, w, jit=.006)
    [S.box(0, -.62+i*.16, .8, 1.84, .155, .035, wood('#6f543a', .4), jit=.003) for i in range(4)]; S.box(0, -.7, .1, 1.78, .03, .66, wood('#4d3a29', .3)); [S.box(-.75+i*.3, -.72, .06, .28, .025, .74, wood('#66503a', .4), jit=.005) for i in range(6)]
    S.box(0, .5, .8, 1.8, .3, .03, w); S.box(0, .5, 1.25, 1.8, .26, .03, w)
    A, B = [np.array(c) for c in cloth]; W = 512; a = np.zeros((W, W, 3)); st = (np.arange(W)//64) % 2; a[:] = np.where(st[None, :, None] == 1, A, B)/255.; rr = np.random.default_rng(seed); from scipy.ndimage import gaussian_filter as g; k = g(rr.standard_normal((W, W)), 12); k /= k.std(); a *= (1+.12*k)[..., None]; a[g(rr.standard_normal((W, W)), 5) > .125] *= .35
    mt = image_mat('aw%d' % seed, a)
    def f(u, v): z = 2.32-.46*v-.09*sin(pi*v)*(.5+.5*abs(cos(u*pi*1)))+.012*mnoise.noise((u*8, v*5, seed)); y = .62-1.52*v; return ((u-.5)*2.08, y, z)
    S.grid(f, 30, 20, mt, thick=.01)
    def f2(u, v): return ((u-.5)*2.08, -.9-.02*sin(u*20), 1.86-v*(.17+.05*abs(sin(u*8*pi)))+.012*mnoise.noise((u*8, 5, seed)))
    S.grid(f2, 64, 5, mt, thick=.01)
@prop(2, 2)
def market_stall(S):
    _stall(S, ((92, 46, 36), (136, 124, 98)), 3)
    for x, c in ((-.62, '#7a3a22'), (-.2, '#8a7a34'), (.22, '#5d6b38')):
        S.box(x, -.42, .835, .38, .46, .07, wood('#7a6143')); [S.rock(x+S.r.uniform(-.14, .14), -.42+S.r.uniform(-.17, .17), .92+S.r.uniform(0, .04), .05, .05, .045, matte(c, .4, 8, dirt=.2), 2, .15, False) for _ in range(20)]
    S.cyl(.66, -.4, .835, .1, .02, steel()); S.box(.66, -.4, .85, .14, .12, .2, metal(TE)); S.cyl(.66, -.47, .98, .05, .02, matte('#b5ad92'), 'y'); _goods(S, .83, 1.7, .25, .5); _goods(S, 1.28, 1.7, .25, .5); [S.pipe([(x, -.5, 2.05), (x, -.5, 1.8)], .025, matte('#6b3a26')) for x in (-.6, -.5, -.4)]
@prop(2, 2)
def market_stall_b(S):
    _stall(S, ((60, 74, 66), (112, 105, 84)), 9); k = steel('#77756c'); _goods(S, .83, 1.7, .25, .5); _goods(S, 1.28, 1.7, .25, .5)
    S.box(-.6, -.42, .835, .4, .3, .22, metal(OL)); S.box(-.6, -.42, 1.055, .42, .32, .03, metal(OL)); 
    for i in range(3): S.box(-.05+.02*i, -.6+i*.14, .84, .5, .035, .04, wood('#5a3c24'), rot=(0, 0, .1)); S.cyl(.2+.02*i, -.575+i*.14, .865, .014, .5, k, 'x', rot=(0, 0, .1))
    S.box(.65, -.45, .835, .22, .2, .14, matte('#7c6446')); [S.cyl(.6+.05*i, -.43, .975, .012, .05, steel('#8a7a3a'), seg=8) for i in range(3)]; torus(S, .7, -.76, .45, .2, .06, matte('#24221f'), 'y'); S.pipe([(-.7, -.6, 1.95), (-.7, -.6, 1.6)], .006, k); S.cyl(-.7, -.6, 1.42, .07, .18, glass('#a8752c', .8, '#ffa838', .8)); S.cyl(-.7, -.6, 1.6, .08, .03, metal(DK))
@prop(2, 1)
def counter(S):
    S.box(0, .02, .06, 1.9, .62, .92, wood('#543d29', .3)); [S.box(-.84+i*.187, -.3, .1, .18, .025, .84, wood('#66492f', .4)) for i in range(10)]; S.box(0, 0, .98, 2.0, .78, .055, wood('#75553a', .2), bevel=.015); S.box(0, -.31, .02, 1.9, .05, .12, wood('#3b2a1c')); S.pipe([(-.9, -.42, .2), (.9, -.42, .2)], .018, steel('#8a7a4a')); [S.pipe([(x, -.42, .2), (x, -.3, .2)], .012, steel()) for x in (-.8, 0, .8)]
    r = metal('#6d6a5a', .35, .8); S.box(-.6, .08, 1.035, .36, .34, .16, r, bevel=.02); S.box(-.6, .16, 1.19, .34, .16, .14, r, bevel=.03); [S.cyl(-.7+.05*i, -.04+.05*j, 1.195, .015, .02, matte('#b3ab8e'), seg=8) for i in range(5) for j in range(2)]
    [S.cyl(x, y, 1.035, .035, .24, glass(c, .8), r2=.033, seg=14) for x, y, c in ((.2, .15, '#4d6b48'), (.32, .2, '#6b4a28'), (.45, .13, '#5a7a78'))]; [S.cyl(x, y, 1.27, .013, .07, glass(c, .8), seg=10) for x, y, c in ((.2, .15, '#4d6b48'), (.32, .2, '#6b4a28'), (.45, .13, '#5a7a78'))]; [S.cyl(x, -.15, 1.035, .035, .09, glass('#9aa39a', .5), r2=.042, seg=14) for x in (.1, .7)]; S.box(.72, .12, 1.035, .24, .18, .03, matte('#5a2a20'))
@prop(1, 1, rot=False)
def cooking_pot(S):
    stones_ring(S, .3, 9, .08); logs(S, 5, .2, .03); flame(S, 0, 0, .05, .22, .14, 7); m = metal('#2f2e2b', .35, .5); t = rust(.1)
    for a in (-.5, 1.6, 3.7): S.pipe([(cos(a)*.42, sin(a)*.42, 0), (cos(a)*-.02, sin(a)*-.02, 1.2)], .017, t)
    S.pipe([(0, 0, 1.14), (0, 0, .82)], .007, steel()); S.lathe(0, 0, .34, [(0, 0), (.12, .01), (.2, .08), (.225, .18), (.21, .28), (.225, .3), (.205, .3), (.195, .26), (0, .25)], m, seg=32); S.cyl(0, 0, .585, .195, .012, matte('#6b4a26', .4, 12, rough=.3), seg=28); [S.rock(S.r.uniform(-.12, .12), S.r.uniform(-.12, .12), .6, .025, .025, .015, matte(S.r.choice(('#8a5a2c', '#5d6b38'))), 1) for _ in range(9)]
    S.pipe([(-.21, 0, .6), (-.12, 0, .78), (0, 0, .83), (.12, 0, .78), (.21, 0, .6)], .008, steel(), .1); S.pipe([(.05, .02, .58), (.17, .12, .85)], .012, wood('#6b5034'))
@prop(1, 1, rot=False)
def sack_pile(S):
    ms = [matte(c, .3, 12, stains=.5, bump=.8) for c in ('#8d7a57', '#7d6b4a', '#97876a')]
    for x, y, z, a in ((-.2, .12, 0, .2), (.2, .16, 0, -.3), (.02, -.18, 0, .1), (0, .06, .2, .5)): bag(S, x, y, z, .5, .36, .24, ms[S.r.randint(0, 2)], a, .05)
    i = len(S.o); S.lathe(0, 0, 0, [(0, 0), (.13, .01), (.17, .1), (.165, .28), (.11, .38), (.05, .41), (.09, .47), (.03, .46), (0, .44)], ms[2], dent=.03, seg=20); S.group(i, (.27, -.22, 0), (0, .06, 0)); torus(S, .295, -.22, .41, .05, .012, matte('#5a4a30'), 'z')
@prop(2, 2)
def tent(S):
    c = matte('#66644a', .35, 5, stains=.6, bump=.7, stain='#3e3624'); H, W, L = 1.5, .92, .95
    def side(s): return lambda u, v: ((u-.5)*2*L+(.05*(v)*(1 if u > .5 else -1) if u in (0, 1) else 0), s*(W*v+.0), H*(1-v)-.10*sin(pi*v)*(.6+.4*cos(u*2*pi))-.05*sin(pi*u)*(1-v)+.012*mnoise.noise((u*9, v*7, s*3)))
    for s in (-1, 1): S.grid(side(s), 34, 22, c, thick=.012)
    S.grid(lambda u, v: (-L+.03, (u-.5)*2*W*v, H*(1-v)), 12, 12, c)
    S.mesh([(L-.35, -W*.94, .01), (L-.35, W*.94, .01), (L-.35, 0, H*.95)], [(0, 1, 2)], matte('#16140f', dirt=0))
    for s in (-1, 1):       # rolled door flaps at the open +X end
        S.grid(lambda u, v: (L-.02+.10*u*sin(v*3)+.03*mnoise.noise((u*4, v*5, s)), s*(W*v-u*.34*v*(1-.3*v)), H*(1-v)-.02), 8, 16, c, thick=.012)
    w = wood('#5b4530'); [S.cyl(x, 0, 0, .025, H+.1, w) for x in (-L, L)]; rp = matte('#8a7a58')
    for x in (-L, L): S.pipe([(x, 0, H+.02), (x*1.02+math.copysign(.0, x), 0, H)], .008, rp)
    for s in (-1, 1):
        for x in (-.75, 0, .75): S.pipe([(x, s*.78, .2), (x*1.02, s*.985, .02)], .007, rp); S.cyl(x*1.02, s*.985, 0, .013, .1, w, seg=8)
    S.box(L-.2, -.1, 0, .5, .5, .03, matte('#5a4634', .3, 9)); S.box(.2, -W*.52, H*.38, .3, .012, .26, matte('#7a6a4a', .3), rot=(-1.02+pi/2-.52, 0, .05)) if 0 else None
    S.rock(-.4, -.98, .05, .09, .07, .06, matte('#6d675d')); S.group(0, rot=(0, 0, -pi/2))
@prop(2, 1)
def shack_wall_junk(S):
    w = wood('#564330', .3, gray=.15); [S.box(x, .14, 0, .08, .08, h, w, jit=.008) for x, h in ((-.92, 2.2), (0, 2.1), (.9, 2.3))]; [S.box(0, .08, z, 1.9, .05, .08, w) for z in (.4, 1.9)]
    S.corr(-.55, .02, 0, .85, 2.05, metal('#5d6a5c', .6), rot=(0, .03, 0)); S.corr(.18, -.01, .1, .7, 1.75, rust(), rot=(0, -.05, 0)); S.box(.68, .01, 0, .52, .025, 2.15, metal('#6d5a45', .6), dent=.03); S.box(-.25, -.03, .9, .5, .02, .6, metal('#7a3526', .55), rot=(0, .12, 0), dent=.03)
    S.box(.55, -.03, .75, .75, .025, .15, wood('#6a4e35', .3), rot=(0, .3, 0)); torus(S, -.62, -.12, .3, .25, .085, matte('#24221f', .4, dirt=.7), 'y', rot=(-.25, 0, 0)); S.cyl(.68, -.035, 1.55, .26, .02, metal(YE, .5), 'y', seg=8); S.box(-.7, -.02, 1.55, .3, .02, .3, matte('#10100e')); [S.box(-.7+dx, -.035, 1.52, .02, .02, .36, rust()) for dx in (-.08, .04)]
    S.bolts([(x, -.02, z) for x in (-.9, -.5, .0, .4) for z in (.44, 1.92)], steel(), .013)
