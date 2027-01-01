"""Walls: python tools/art_env_walls.py [mat|name-prefix ...] -> assets/walls/<mat>_<mask>_<h>.png + manifest.json
Straight runs (mask 5, 10) also get optional alternates <name>_v1, _v2 (same anchors) to break repetition."""
import sys, os, json, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_env_lib import *
import art_env_lib as LIB
from art_env_tex import *
OUT = os.path.join(ROOT, 'assets/walls'); TPM = 256; TH = 666; TW = 256
EPS = .012; HF, HL = 2.6, .45
Y_, X_ = np.mgrid[0:TH, 0:TW].astype(float); Zm = Y_/TPM; Um = X_/TPM      # row 0 = floor
WIN = smooth(np.minimum(Um, 1-Um), .02, .16)
def T(seed, beta=1.8, lo=1, hi=1e9, **k): return fnoise(TH, TW, seed, beta, lo, hi, **k)

def grime(c, h, sd, vs, wet=1.):
    """shared dirt, periodic part (sd) + per tile part (vs, windowed)"""
    b = smooth(.32+.09*T(sd, 1.6, 1, 30)-Zm, -.12, .36); c = mix(c, col(44, 36, 26), b*.6)
    t = smooth(Zm-2.6+.35+.1*T(sd+1, 1.5, 1, 30), 0, .35); c = mix(c, col(52, 45, 36), t*.35)
    st = T(vs+2, 1.4, 3, 60, ay=.08)*WIN; c = mix(c, col(48, 40, 30), smooth(st, .5, 1.9)*.5*wet)
    bl = T(vs+3, 2.2, 1, 20)*WIN; c = c*(1-.2*smooth(bl, .2, 1.8))[..., None]
    return c, h

def dm(vs): return (0., .35, 1.)[(vs % 20 % 3)] if (vs % 1000)//20 in (5, 10) else .25

def t_concrete(vs):
    q = dm(vs)
    n, m = T(300, 1.9, 1), T(301, 1.2, 14)
    c = ramp(np.clip(.5+.11*n+.06*m, 0, 1), [(0, (84, 81, 75)), (.5, (117, 113, 104)), (1, (142, 137, 126))]); h = n*.6+m*.6
    pn = (Zm/.65); jz = np.abs(pn-np.round(pn))*.65*TPM; line = (1-smooth(jz, 1, 4))*(np.round(pn) > 0)*(np.round(pn) < 4)
    c = c*(np.array([.98, .92, 1.02, .95, 1])[np.clip(pn.astype(int), 0, 4)])[..., None]; c = c*(1-.4*line)[..., None]; h = h-line*2.5
    for u in (.25, .75):
        for z in (.33, .98, 1.63, 2.28):
            d = np.hypot((Um-u)*TPM, (Zm-z)*TPM); k = 1-smooth(d, 4, 6.5); c = c*(1-.55*k)[..., None]; h = h-k*3
    ck = cracks(TH, TW, vs+10, 9, 2.4, 14, .1+.35*q)*WIN; c = c*(1-.7*ck)[..., None]; h = h-4*ck
    S_ = T(vs+11, 2.1, 2, 40)*WIN-(1-q)*.9; sp = smooth(S_, 1.35, 1.5)
    ag = ramp(np.clip(.5+.25*T(vs+12, .9, 20), 0, 1), [(0, (62, 56, 48)), (1, (120, 112, 98))]); c = mix(c, ag, sp); h = h*(1-sp)+sp*(-5+T(vs+13, .9, 20)*1.6)
    rb = np.maximum(1-smooth(np.abs((Um*TPM) % 40-20), 2.5, 4), 1-smooth(np.abs((Zm*TPM) % 56-28), 2.5, 4))*smooth(S_, 1.6, 1.75)
    c = mix(c, col(104, 60, 34), rb); h = h+rb*4
    c = mix(c, col(112, 72, 42), smooth(T(vs+14, 1.5, 4, 60, ay=.1)*WIN, 1.5, 2.6)*.5)
    return grime(c, h, 303, vs)

def t_brick(vs):
    q = dm(vs)
    R = 12; row = np.floor(Zm*R).astype(int); u = (Um*4+.5*(row % 2)) % 4; ci = np.floor(u).astype(int)
    r = rng(320); K = r.random((40, 4)); K2 = r.random((40, 4)); rv = rng(vs); D = rv.random((40, 4))
    wob = T(321, 1.5, 6, 60)*.9
    dx = np.minimum(u-ci, 1-(u-ci))*TPM/4; dz = np.minimum(Zm*R-row, 1-(Zm*R-row))*TPM/R; d = np.minimum(dx, dz)+wob
    b = smooth(d, 1.2, 3.2); k = K[row, ci]; k2 = K2[row, ci]
    c = ramp(np.clip(k*.8+.1+.12*T(322, 1.3, 8), 0, 1), [(0, (62, 40, 33)), (.45, (104, 62, 47)), (.8, (128, 80, 58)), (1, (136, 100, 78))])
    c = np.where((k2 > .9)[..., None], c*.62, c)
    mo = ramp(np.clip(.5+.2*T(323, 1.2, 10), 0, 1), [(0, (62, 57, 50)), (1, (112, 105, 93))])
    inside = (row > 0)*(ci*0+1) ; safe = (np.minimum(Um, 1-Um) > .13)
    gone = (D[row, ci] > .992-.02*q)*safe; chip = (D[row, ci] < .06+.05*q)*safe
    h = np.clip(d, 0, 6)*.75*b+T(324, 1.1, 14)*.7
    h = np.where(gone, -9+T(325, 1, 12), h); h = np.where(chip, h-3, h)
    c = mix(mo, c, b); c = np.where(gone[..., None], c*.33, c); c = np.where((chip & (b > .5))[..., None], c*1.25, c)
    pl = smooth(T(vs+5, 1.8, 2, 40)*WIN+.25*(Zm-1.3)-(1-q)*.8, 1.3, 1.4)      # leftover render
    c = mix(c, ramp(np.clip(.5+.15*T(326, 1.5, 4), 0, 1), [(0, (104, 98, 86)), (1, (142, 134, 118))]), pl); h = h*(1-pl)+pl*(6+T(327, 1.3, 10)*.5)
    ck = cracks(TH, TW, vs+7, 9, 2.6, 12, .3)*WIN; c = c*(1-.7*ck)[..., None]; h = h-ck*5
    ef = smooth(T(vs+9, 1.8, 2, 30)*WIN, 1., 2.4); c = mix(c, col(142, 134, 122), ef*.3)
    return grime(c, h, 328, vs)

def t_plaster(vs):
    n, m = T(340, 1.9, 1), T(341, 1.2, 14); z0 = 1.10
    up = ramp(np.clip(.5+.13*n+.04*m, 0, 1), [(0, (118, 112, 94)), (.5, (148, 142, 122)), (1, (166, 160, 140))])
    lo = ramp(np.clip(.5+.13*n+.04*m, 0, 1), [(0, (56, 68, 59)), (.5, (80, 93, 80)), (1, (100, 112, 97))])
    c = np.where((Zm < z0)[..., None], lo, up); h = m*.35+n*.4
    p = T(vs+4, 1.75, 2, 60)*WIN+.3*smooth(np.abs(Zm-z0), .5, 0)*WIN-(1-dm(vs))*.7; pe = smooth(p, 1.15, 1.22); de = smooth(p, 1.75, 1.85)
    sk = ramp(np.clip(.5+.2*T(342, 1.2, 8), 0, 1), [(0, (92, 84, 70)), (1, (128, 119, 102))]); rim = smooth(p, 1.02, 1.15)*(1-pe)
    c = mix(c, c*1.18, rim); c = mix(c, sk, pe); h = h-pe*2.5
    bc, bh = t_brick(vs); c = mix(c, bc*.9, de); h = h*(1-de)+de*(bh*.8-6)
    ck = cracks(TH, TW, vs+7, 16, 1.8, 14, .4)*WIN*(1-de); c = c*(1-.6*ck)[..., None]; h = h-ck*3
    c = mix(c, col(104, 78, 40), smooth(T(vs+8, 1.5, 3, 40, ay=.12)*WIN+.25*(Zm-1.6), 1.2, 2.6)*.6)
    return grime(c, h, 343, vs, .8)

def t_bunker(vs):
    n, m = T(360, 1.8, 1), T(361, 1.1, 12, ay=.4)
    c = ramp(np.clip(.5+.13*n+.05*m, 0, 1), [(0, (52, 58, 53)), (.5, (74, 81, 73)), (1, (98, 103, 92))]); h = n*.5+m*.2
    c = c*np.where((Um % 1) < .5, .96, 1.04)[..., None]
    du = np.minimum(Um % .5, .5-Um % .5)*TPM; s = 1-smooth(du, 1.2, 3); c = c*(1-.65*s)[..., None]; h = h-s*4
    dz = np.minimum(np.abs(Zm-1.26), np.minimum(np.abs(Zm-.22), np.abs(Zm-2.38)))
    rv = np.full((TH, TW), 99.)
    for u in (.05, .45, .55, .95):
        for z in np.arange(.06, 2.6, .13): rv = np.minimum(rv, np.hypot((Um-u)*TPM, (Zm-z)*TPM))
    for u in np.arange(.0625, 1, .125):
        for z in (.11, 1.26, 2.49): rv = np.minimum(rv, np.hypot((Um-u)*TPM, (Zm-z)*TPM))
    b = np.clip(1-(rv/5.5)**2, 0, 1); h = h+np.sqrt(b)*6; c = c*(1+.25*b)[..., None]*(1-.35*np.exp(-np.abs(rv-7)/2.5))[..., None]
    rm = T(362, 1.7, 2)*.35*1+T(vs+4, 1.7, 2)*WIN*.95+.35*np.exp(-rv/7)+.4*np.exp(-du/6)+.35*smooth(.5-Zm, 0, .5); r = smooth(rm, 1.15, 1.45)
    c = mix(c, ramp(np.clip(.5+.22*T(363, 1.2, 8), 0, 1), [(0, (46, 28, 19)), (.5, (92, 56, 34)), (1, (132, 88, 52))]), r); h = h+r*T(364, 1, 16)*.8
    c = mix(c, col(96, 58, 34), smooth(T(vs+5, 1.4, 4, 60, ay=.07)*WIN, .9, 2.2)*.55)
    return grime(c, h, 365, vs, .7)

def t_hull(vs, tide=1.52):
    """the inside of a ship or of a rig's leg: plates of a metre, welded; red lead above, and below the tide line what has grown on it"""
    n, m = T(380, 1.8, 1), T(381, 1.1, 12, ay=.4)
    c = ramp(np.clip(.5+.13*n+.06*m, 0, 1), [(0, (66, 48, 41)), (.5, (92, 66, 55)), (1, (116, 88, 75))]); h = n*.5+m*.2
    c = c*(1+.10*np.sign(np.sin(Um*2*np.pi))*np.where(Zm > 1.35, 1, -1))[..., None]                       # two plates side by side were not painted on the same day
    jz = np.abs(Zm-1.35)*TPM; ju = np.minimum(Um % .5, .5-Um % .5)*TPM; w = np.maximum(1-smooth(jz, 1.5, 4), (1-smooth(ju, 1.5, 4))*(np.abs((Um % 1)-.5) > .2)); c = c*(1-.28*w)[..., None]; h = h+w*3*(1+.4*T(382, 1, 20))      # weld seams
    rm = T(383, 1.7, 2)*.4+T(vs+4, 1.7, 2)*WIN*.9+.5*w; r = smooth(rm, .95, 1.35)
    c = mix(c, ramp(np.clip(.5+.22*T(384, 1.2, 8), 0, 1), [(0, (40, 22, 15)), (.5, (94, 52, 28)), (1, (146, 88, 48))]), r); h = h+r*T(385, 1, 16)*.9
    c = mix(c, col(58, 34, 22), smooth(T(vs+5, 1.4, 4, 60, ay=.07)*WIN, .8, 2.1)*.6)
    if tide <= 0: return grime(c, h, 365, vs, .8)
    tl = tide+.05*T(386, 1.4, 1, 20)+.03*T(vs+6, 1.4, 2, 40)*WIN                                            # the tide line: lime, then weed, then mussels
    lime = np.exp(-((Zm-tl)/.035)**2)*.75; c = mix(c, col(150, 146, 128), lime*np.clip(.6+.4*T(387, 1.2, 6), 0, 1))
    wet = smooth(tl-Zm, 0, .10); gr = ramp(np.clip(.5+.22*T(388, 1.2, 6)-.25*(tl-Zm), 0, 1), [(0, (20, 23, 19)), (.5, (36, 43, 28)), (1, (62, 70, 38))]); c = mix(c, gr, wet*.93); h = h+wet*T(389, 1, 10)*1.1
    rr = rng(vs+21); Y0, X0 = np.mgrid[0:TH, 0:TW]
    for _ in range(240):                                                                                     # mussels and barnacles, thicker further down
        if _ % 12 == 0: gu, gz = rr.uniform(.1, .9), (rr.random()**1.4)*1.35
        u, z = gu+rr.normal(0, .06), gz+rr.normal(0, .08); q = rr.uniform(1.8, 4.2)
        if not (.05 < u < .95 and .02 < z < tide-.08): continue
        x0, y0 = int(u*TPM), int(z*TPM); a, b = slice(max(0, y0-8), y0+9), slice(max(0, x0-8), x0+9); d = np.hypot((X0[a, b]-x0), (Y0[a, b]-y0)/1.3)/q; k = np.clip(1-d*d, 0, 1)
        cc = col(112, 108, 94) if rr.random() < .30 else col(24, 26, 33); c[a, b] = mix(c[a, b], cc*(.75+.35*k)[..., None] if isinstance(cc, np.ndarray) else cc, smooth(k, .05, .4)); h[a, b] = h[a, b]+np.sqrt(k)*5
    return grime(c, h, 365, vs, .5)

def t_hulldry(vs): return t_hull(vs, 0)

def img(name, a, data=False):
    h, w = a.shape[:2]; im = bpy.data.images.new(name, w, h, alpha=False, float_buffer=data)
    if data: im.colorspace_settings.name = 'Non-Color'
    q = np.ones((h, w, 4), np.float32); q[..., :3] = a if a.ndim == 3 else a[..., None]
    im.pixels.foreach_set(q.ravel()); im.update(); return im

def tex_mat(c, h, hs=1.):
    n = NT('tx'); uv = n.node('TexCoord').outputs['UV']
    a = n.node('TexImage', {'Vector': uv}, image=img('c', np.clip(c, 0, 1)), interpolation='Cubic').outputs[0]
    b = n.node('TexImage', {'Vector': uv}, image=img('h', h/40.+.5, True), interpolation='Cubic').outputs[0]
    return n.bsdf(a, normal=n.bump(b, 40/TPM*hs, 1.))

def flat_mat(rgb, var=.25):
    c = fnoise(TW, TW, 390, 1.7, 1); return tex_mat(np.array(rgb)/255.*(1+var*.4*c)[..., None], fnoise(TW, TW, 391, 1.3, 6)*.8)

def solid(S, mask, t, z0, z1, side, top, ext=EPS, ends=None, topface=True):
    """union of centre + arms, half thickness t. visible side faces, top and end caps. game coords -> blender"""
    e = .5+ext; xs = [-e, -t, t, e]; cell = np.zeros((3, 3), bool); cell[1, 1] = 1
    cell[0, 1] = mask & 1; cell[1, 2] = mask & 2; cell[2, 1] = mask & 4; cell[1, 0] = mask & 8      # [iy, ix]
    f = {'s': ([], [], []), 't': ([], [], []), 'e': ([], [], [])}
    def q(k, pts, uv):
        V, F, U = f[k]; i = len(V); V += [(x, -y, z) for x, y, z in pts]; U += uv; F.append((i, i+1, i+2, i+3))
    v0, v1 = z0/HFm, z1/HFm
    for iy in range(3):
        for ix in range(3):
            if not cell[iy, ix]: continue
            a, b, c, d = xs[ix], xs[ix+1], xs[iy], xs[iy+1]
            if topface: q('t', [(a, d, z1), (b, d, z1), (b, c, z1), (a, c, z1)], [(p+.5, r+.5) for p, r in ((a, d), (b, d), (b, c), (a, c))])
            if iy == 2 or not cell[iy+1, ix]: q('e' if iy == 2 else 's', [(a, d, z0), (b, d, z0), (b, d, z1), (a, d, z1)], [(a+.5, v0), (b+.5, v0), (b+.5, v1), (a+.5, v1)])
            if ix == 2 or not cell[iy, ix+1]: q('e' if ix == 2 else 's', [(b, d, z0), (b, c, z0), (b, c, z1), (b, d, z1)], [(.5-d, v0), (.5-c, v0), (.5-c, v1), (.5-d, v1)])
    for k, m in (('s', side), ('t', top), ('e', ends or side)):
        V, F, U = f[k]
        if F: S.mesh(V, F, m, uv=U)
HFm = TH/TPM

def context(S, mask, t, h):
    """invisible neighbour arms so AO at the tile edge equals AO in mid wall"""
    n0 = len(S.o); d = {1: (0, 1), 2: (1, 0), 4: (0, -1), 8: (-1, 0)}
    for b, (dx, dy) in d.items():
        if mask & b: S.box(dx*1.11, dy*1.11, 0, (1.2 if dx else 2*t), (1.2 if dy else 2*t), h, M['dark'], bevel=0)
    for o in S.o[n0:]: o.visible_camera = False
    ctx = S.o[n0:]; return ctx

M = {}
def mats(mat, vs):
    if 'dark' not in M:
        M['dark'] = flat_mat((30, 27, 24)); M['cut'] = flat_mat((36, 32, 28), .3)
        M['t_concrete'] = flat_mat((112, 107, 97)); M['t_plaster'] = flat_mat((122, 116, 102)); M['t_bunker'] = flat_mat((72, 75, 68)); M['t_hull'] = M['t_hulldry'] = flat_mat((66, 48, 40)); M['weedy'] = flat_mat((24, 28, 20), .6); M['t_brick'] = flat_mat((108, 103, 94))
    k = f'{mat}{vs}'
    if k not in M:
        c, h = globals()['t_'+mat](vs); M[k] = tex_mat(c, h, 1.)
    return M[k]

def runs(mask, face):
    """visible face segments for clad walls: list of (axis, a0, a1) along the wall. face 'y' (+y side) or 'x' (+x side)"""
    t = .15
    if face == 'y': L, Rr, F, B = mask & 8, mask & 2, mask & 4, mask & 1
    else: L, Rr, F, B = mask & 1, mask & 4, mask & 2, mask & 8
    a, b = (-.5 if L else -t), (.5 if Rr else t)
    return ([(a, -t), (t, b)] if F else [(a, b)]), ([(a, -t), (t, b)] if B else [(a, b)])

def clad(S, mat, mask, h, vs, low):
    """wood boards / scrap sheets on a dark core"""
    r = random.Random(vs*31+mask*7+(1 if mat == 'wood' else 2)); S.r = r; t = .15; core = .085
    ch = h if low else h-(.12 if mat == 'wood' else .22)
    cm = wood('#3b2c20', .3) if mat == 'wood' else rust(.35)
    solid(S, mask, core, 0, ch, cm, M['cut'] if low else (wood('#4a3827', .3) if mat == 'wood' else rust(.2)), topface=True)
    if mat == 'wood' and not low:
        pass
    pal = [('#6a4e35', .0), ('#5c4630', .1), ('#77593a', .0), ('#5f5344', .45), ('#4d3a29', .1)]
    spal = [('m', '#5a6257'), ('m', '#64564a'), ('r',), ('r',), ('m', '#565d60'), ('m', '#6f6648'), ('s',), ('m', '#5e4038')]
    def smat():
        k = r.choice(spal); return rust(r.choice((0., .15))) if k[0] == 'r' else steel('#66665f') if k[0] == 's' else metal(k[1], .55, .6)
    for face in 'yx':
        fr, bk = runs(mask, face)
        for side, segs in ((1, fr), (-1, bk)):
            for a, b in segs:
                w = b-a
                if w < .05: continue
                i0 = len(S.o)
                if mat == 'wood':
                    n = max(1, round(w/.2)); bw = w/n
                    for i in range(n):
                        c, g = r.choice(pal); hh = h if low else h-r.uniform(0, .13)*(1 if r.random() < .8 else 2.2); y = -(core+.022+r.uniform(0, .012))
                        if not low and side == 1 and r.random() < .07:      # broken board
                            z1 = r.uniform(.5, 1.2); S.box(a+bw*(i+.5), y, 0, bw-.012, .035, z1, wood(c, .5, gray=g), jit=.012); S.box(a+bw*(i+.5), y, z1+.3, bw-.012, .035, hh-z1-.3, wood(c, .5, gray=g), jit=.012)
                        else: S.box(a+bw*(i+.5), y, 0, bw-.012, .035, hh, wood(c, .5, gray=g), rot=(0, 0, 0), jit=.003 if low else .006, bevel=.007)
                        if low: S.box(a+bw*(i+.5), y, h-.003, bw-.014, .033, .006, M['cut'], bevel=0)
                    if side == 1 and not low:
                        for z in (.35, 2.05): S.box((a+b)/2, -(core+.065), z, w, .035, .13, wood('#5a432e', .25), bevel=.004)
                        for z in (.415, 2.115):
                            for i in range(n):
                                for dx in (-.04, .04): S.cyl(a+bw*(i+.5)+dx, -(core+.084), z+dx*.4, .008, .008, steel('#4a4038'), 'y', seg=6, bevel=0)
                    elif side == 1: S.box((a+b)/2, -(core+.065), .28, w, .035, .13, wood('#5a432e', .25), bevel=.004)
                else:
                    n = 1 if w < .45 else r.choice((2, 2, 3)); cuts = [0]+sorted(min(.8, max(.2, (i+r.uniform(-.25, .25))/n)) for i in range(1, n))+[1]
                    for i in range(n):
                        x0, x1 = a+w*cuts[i], a+w*cuts[i+1]; ww = x1-x0; hh = h if low else h-r.uniform(0, .3); y = -(core+.028+.012*(i % 2)); k = r.random()
                        if k < .6: S.corr((x0+x1)/2, y, 0, ww, hh, smat(), pitch=r.choice((.07, .09, .11)), amp=.014, bend=.0, vertical=True)
                        else: S.box((x0+x1)/2, y, 0, ww-.006, .02, hh, smat(), dent=0 if low else .012, bevel=.004)
                        if low: S.box((x0+x1)/2, y, h-.004, ww-.004, .03, .008, M['cut'], bevel=0)
                    if side == 1 and not low:
                        z = r.uniform(1.75, 2.1); S.box((a+b)/2, -(core+.052), z, w, .025, .06, rust(.1), bevel=.004)
                        for q in range(max(1, int(w/.24))): S.cyl(a+(q+.5)*w/max(1, int(w/.24)), -(core+.068), z+.03, .013, .012, steel(), 'y', seg=8, bevel=.003)
                        if w > .5:
                            pw, ph = r.uniform(.22, .45), r.uniform(.25, .6); px = r.uniform(a+pw/2+.03, b-pw/2-.03); pz = r.uniform(.2, 1.15)
                            S.box(px, -(core+.055), pz, pw, .018, ph, smat(), rot=(0, r.uniform(-.12, .12), 0), dent=.012, bevel=.004)
                            for dx in (-1, 1):
                                for dz in (.06, ph-.06): S.cyl(px+dx*(pw/2-.04), -(core+.068), pz+dz, .011, .014, steel(), 'y', seg=8, bevel=.003)
                Rz = Matrix.Rotation(0 if side == 1 else math.pi, 4, 'Z')
                if side == -1:      # mirrored so that a..b keeps its place
                    Rz = Matrix.Scale(-1, 4, (0, 1, 0))
                if face == 'x': Rz = Matrix.Rotation(math.pi/2, 4, 'Z')@Matrix.Scale(-1, 4, (1, 0, 0))@Rz if 1 else Rz
                for o in S.o[i0:]: o.matrix_world = Rz@o.matrix_world

# ---------------------------------------------------------------- rock
NR = 64
def n3(seed, beta, lo, hi, sz=1.):
    r = rng(seed); nz = NR*3; f = np.fft.rfftn(r.standard_normal((nz, NR, NR)))
    kz = np.fft.fftfreq(nz)[:, None, None]*NR*sz; ky = np.fft.fftfreq(NR)[None, :, None]*NR; kx = np.fft.rfftfreq(NR)[None, None, :]*NR
    k = np.sqrt(kx**2+ky**2+kz**2); k[0, 0, 0] = 1e9
    a = np.fft.irfftn(f*k**-beta*(k >= lo)*np.exp(-(k/hi)**2), s=(nz, NR, NR)); a -= a.mean(); return a/a.std()
def samp(a, p):
    return map_coordinates(a, [p[:, 2]*NR, p[:, 1]*NR, p[:, 0]*NR], order=1, mode='grid-wrap')
_r3 = {}
def nz3(*k):
    if k not in _r3: _r3[k] = n3(*k)
    return _r3[k]

def rockwall(S, mask, h, vs, low):
    base = nz3(401, 2.6, 1, 9, 1.0); fine = nz3(402, 1.9, 5, 40, 1.5); vx = nz3(403, 2.6, 1, 7); extra = nz3(410+vs % 97, 2.6, 1, 8)
    e = .5+EPS; o = .455; x0, x1 = (-e if mask & 8 else -o), (e if mask & 2 else o); y0, y1 = (-e if mask & 1 else -o), (e if mask & 4 else o)
    res = 62; nx, ny = int((x1-x0)*res), int((y1-y0)*res); nzz = int(h*res) if low else int(h*50)
    gx, gy, gz = np.linspace(x0, x1, nx+1), np.linspace(y0, y1, ny+1), np.linspace(0, h, nzz+1)
    def patch(P, N): return P.reshape(-1, 3), P.shape[0], P.shape[1]
    faces = []
    A = np.stack(np.meshgrid(gx, gz), -1); faces.append(np.dstack([A[..., 0], np.full(A.shape[:2], y1), A[..., 1]]))
    A = np.stack(np.meshgrid(gy[::-1], gz), -1); faces.append(np.dstack([np.full(A.shape[:2], x1), A[..., 0], A[..., 1]]))
    A = np.stack(np.meshgrid(gx, gy[::-1]), -1); faces.append(np.dstack([A[..., 0], A[..., 1], np.full(A.shape[:2], h)]))
    for fi, P in enumerate(faces):
        sh = P.shape[:2]; p = P.reshape(-1, 3).copy()
        # rounding of open corners and of the crown, taper
        R = .2; ex = np.maximum(p[:, 0]-(x1-R), 0)*(not mask & 2)-np.maximum((x0+R)-p[:, 0], 0)*(not mask & 8)
        ey = np.maximum(p[:, 1]-(y1-R), 0)*(not mask & 4)-np.maximum((y0+R)-p[:, 1], 0)*(not mask & 1)
        ez = 0*ex if low else np.maximum(p[:, 2]-(h-R), 0)
        L = np.sqrt(ex**2+ey**2+ez**2); k = np.where(L > R, R/np.maximum(L, 1e-6), 1)
        p[:, 0] += ex*(k-1); p[:, 1] += ey*(k-1); p[:, 2] += ez*(k-1)
        nrm = np.stack([ex, ey, ez], 1)/np.maximum(L, R)[:, None]
        q = np.stack([p[:, 0]+.5, p[:, 1]+.5, p[:, 2]], 1)
        wx = np.minimum(p[:, 0]+.5, .5-p[:, 0]) if 1 else 0; wy = np.minimum(p[:, 1]+.5, .5-p[:, 1])
        W = np.ones(len(p))
        if mask & 10: W *= smooth(wx, .03, .22)
        if mask & 5: W *= smooth(wy, .03, .22)
        b, f, v, x = samp(base, q), samp(fine, q), samp(vx, q), samp(extra, q)*W
        led = np.abs(b*.55+x*.95); ridge = 1-led
        d = .018*b+.068*x+.028*ridge+.013*f-.03
        out = nrm*d[:, None]
        if low: out[:, 2] = 0
        side = 1-smooth(p[:, 2], h-.5, h) if not low else 1
        p[:, 0] += out[:, 0]; p[:, 1] += out[:, 1]; p[:, 2] += out[:, 2]
        if not low: p[:, 2] += (.035*v+.03*x+.006*f)*smooth(p[:, 2], h-.45, h)
        # colour
        t = np.clip(.5+.08*b+.12*x+.13*f+.07*v, 0, 1); c = ramp(t, [(0, (46, 41, 36)), (.5, (92, 83, 72)), (1, (130, 119, 104))])
        c = c*(.62+.38*smooth(led, .02, .35))[:, None]
        c = mix(c.reshape(-1, 1, 3), col(110, 78, 50), (smooth(.5*v+x+.4*f, .7, 2.0)*.3).reshape(-1, 1)).reshape(-1, 3)
        c = c*(1-.45*(1-smooth(p[:, 2], 0, .35)))[:, None]
        if fi == 2: c = (c*.38) if not low else c*0+np.array(col(38, 34, 30))*(1+.12*f+.1*v)[:, None]
        elif not low: c = c*(1-.62*smooth(p[:, 2], h-.42, h-.04))[:, None]
        nw = sh[1]; idx = np.arange(sh[0]*sh[1]).reshape(sh)
        F = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
        me = bpy.data.meshes.new('rk'); me.vertices.add(len(p)); me.vertices.foreach_set('co', (p*[1, -1, 1]).astype(np.float32).ravel())
        me.loops.add(F.size); me.loops.foreach_set('vertex_index', F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start', np.arange(0, F.size, 4, dtype=np.int32)); me.update(calc_edges=True); me.validate()
        at = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); cc = np.ones((len(p), 4), np.float32); cl = np.clip(c, 0, 1); cc[:, :3] = np.where(cl <= .04045, cl/12.92, ((cl+.055)/1.055)**2.4)
        at.data.foreach_set('color', cc.ravel())
        S._obj(me, M['rock'], smooth=True)

def build(name, mat, mask, low, vs):
    S = Scene(vs); h = HL if low else HF; tk = .15; cut = M.get('cut')
    if mat == 'rock':
        if 'rock' not in M:
            mats('concrete', 7000); n = NT('rock'); a = n.node('Attribute', attribute_name='Col').outputs['Color']; M['rock'] = n.bsdf(a)
        rockwall(S, mask, h, vs, low); tk = .45
    elif mat in ('wood', 'scrap'):
        mats('concrete', 7000); clad(S, mat, mask, h, vs, low)
    else:
        m = mats(mat, vs); cut = M['cut']; top = M['t_'+mat]
        if mat == 'concrete': L = [(.15, 0, h)]
        elif mat == 'brick': L = [(.142, 0, h if low else 2.5)]+([] if low else [(.165, 2.5, 2.6)])
        elif mat == 'plaster': L = [(.145, 0, h), (.162, 0, .11)]+([] if low else [(.160, 1.08, 1.13), (.158, 2.5, 2.6)])
        elif mat == 'bunker': L = [(.132, 0, h), (.152, 0, .22)]+([] if low else [(.148, 1.18, 1.34), (.155, 2.38, 2.6)])
        elif mat in ('hull', 'hulldry'): L = [(.118, 0, h)]+([] if low else [(.158, 1.02, 1.07), (.158, 2.02, 2.07), (.15, 2.5, 2.6)])
        if mat in ('hull', 'hulldry') and mask in (5, 10):                                                                # a frame every metre
            for s_ in (-1, 1):
                for z0, z1, ma in ([(0, min(h, 1.5), M['weedy']), (1.5, h, M['t_hull'])] if mat == 'hull' else [(0, h, M['t_hull'])]):
                    if z1 > z0: S.box(0 if mask == 10 else s_*.145, s_*.145 if mask == 10 else 0, z0, .035 if mask == 10 else .09, .09 if mask == 10 else .035, z1-z0, ma, bevel=0); S.box(0 if mask == 10 else s_*.19, s_*.19 if mask == 10 else 0, z0, .12 if mask == 10 else .02, .02 if mask == 10 else .12, z1-z0, ma, bevel=0)
        for i, (t, z0, z1) in enumerate(L):
            sd = m
            if mat == 'brick' and i == 1: sd = M['t_brick']
            if mat == 'plaster' and i > 0: sd = wd if (wd := M.setdefault('trim', flat_mat((66, 58, 46)))) else m
            solid(S, mask, t, z0, z1, sd, cut if (low and z1 == h) else top, ext=EPS+.002*i)
    bd, _ = S.bounds(4); ctx = context(S, mask, tk, h)
    g = S.mesh([(-.5, -.5, .001), (.5, -.5, .001), (.5, .5, .001), (-.5, .5, .001)], [(0, 1, 2, 3)], M.setdefault('shadow', shadow_mat(.3, .3, .8))); only_camera(g)
    b2 = (min(bd[0], -50), bd[1], max(bd[2], 50), max(bd[3], 26))
    a, anc = render(b2, .25); a, anc = crop(a, anc); S.clear()
    Image.fromarray(a).save(f'{OUT}/{name}.png'); return anc

CAPM = .05
CAP = dict(hull=(.9, .9, .9), hulldry=(.9, .9, .9), brick=(1.05, 1.05, 1.04), bunker=(.59, .60, .59), concrete=(1.05, 1.05, 1.05), plaster=(.61, .595, .58), scrap=(.76, .78, .76), wood=(.92, .92, .82))      # as light as the strip round it: measured
def cap(name, mat, low, vs):
    """the top of a wall that is two tiles thick: from the middle of four wall tiles to the middle, drawn with the front one of them (map_view.gd,
    _build_walls). It also covers the strips the four of them lay towards each other, so two kinds of wall back to back have one top; the edge is soft"""
    S = Scene(vs); h = (HL if low else HF)-(0 if low or mat not in ('wood', 'scrap') else .12 if mat == 'wood' else .22); t = -CAPM; mats(mat if mat not in ('wood', 'scrap') else 'concrete', 7000)
    m = M['cut'] if low else wood('#4a3827', .3) if mat == 'wood' else rust(.2) if mat == 'scrap' else M['t_'+mat]
    S.mesh([(-1+t, t, h+.001), (-t, t, h+.001), (-t, 1-t, h+.001), (-1+t, 1-t, h+.001)], [(0, 1, 2, 3)], m)
    bd, _ = S.bounds(4); a, anc = render((min(bd[0], -50), bd[1], max(bd[2], 50), max(bd[3], 26)), .25); a, anc = crop(a, anc); S.clear()
    a = a.copy(); a[..., :3] = np.clip(a[..., :3]*np.array((1.16, 1.14, 1.11) if low else CAP[mat]), 0, 255).astype(a.dtype)
    c = a[..., 3] > 128; yy, xx = np.mgrid[:a.shape[0], :a.shape[1]].astype(float); k = (xx[c].max()-xx[c].min()+1)/(96*(1+2*CAPM))
    lx, ly = (xx-(xx[c].min()+xx[c].max())/2)/k/48, (yy-(yy[c].min()+yy[c].max())/2)/k/24; x, y = (lx+ly)/2, (ly-lx)/2      # from the middle of the piece, in tiles
    f = np.clip((.5+CAPM-np.maximum(abs(x), abs(y)))/(2*CAPM), 0, 1); a[..., 3] = (a[..., 3]*f).astype(a.dtype)
    Image.fromarray(a).save(f'{OUT}/{name}.png'); return anc

MATS = 'concrete brick scrap plaster bunker wood rock hull hulldry'.split()
if __name__ == '__main__':
    LIB.WALL['on'] = True; setup(9, sun=False)
    mp = OUT+'/manifest.json'; want = sys.argv[1:]; man = {}
    for mi, mat in enumerate(MATS):
        for mask in range(16):
            for hh in ('full', 'low'):
                for v in range(3 if mask in (5, 10) else 1):
                    n = f'{mat}_{mask}_{hh}'+(f'_v{v}' if v else '')
                    if want and not any(n.startswith(w) for w in want): continue
                    man[n] = LIB.man_entry(build(n, mat, mask, hh == 'low', 1000+mi*1000+mask*20+v))
        for hh in ('full', 'low'):
            n = f'{mat}_cap_{hh}'
            if mat != 'rock' and (not want or any(n.startswith(w) for w in want)): man[n] = LIB.man_entry(cap(n, mat, hh == 'low', 9000+mi))
        print(mat, flush=True)
    old = json.load(open(mp)) if os.path.exists(mp) else {}
    old.update(man); json.dump(dict(sorted(old.items())), open(mp, 'w'), indent=0)
