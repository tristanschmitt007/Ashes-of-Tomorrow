"""Biome ground textures: python tools/art_biome_floors.py [ids...]  ->  assets/floors/<id>.webp (1024 px, 8x8 m, seamless).

Same method as tools/art_env_floors.py (periodic spectral noise, height shading with light from the upper left),
plus painted grass blades, leaves, flowers and moss cushions. `sheet` writes /tmp/a15/floors_sheet.png (iso preview).
"""
import sys, os
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_env_tex import *
import art_env_floors as E
OUT = E.OUT
N = E.N; M = E.M; X = E.X; Y = E.Y; F = E.F
stones = E.stones; soft_shadow = E.soft_shadow; dirt_base = E.dirt_base

def P(*cols): return np.array(cols, float) / 255.0

def blades(c, H, seed, n, pal, L=(8, 26), cov=None, bias=-.35, clumpk=2.4, wid=2, curl=.02, shadow=.82, tip=.6, base=.55, hval=3.0, jit=(.65, 1.15)):
    """Paint n grass blades (tapered strokes, lighter towards the tip, a small shadow to the lower right)."""
    r = rng(seed)
    px, py = r.uniform(0, N, n), r.uniform(0, N, n)
    if cov is not None:
        keep = cov[py.astype(int), px.astype(int)] > r.normal(bias, .55, n)
        px, py = px[keep], py[keep]
    n = len(px)
    if n == 0: return
    clump = F(seed + 1, 1.5, 6, 60) * clumpk
    a0 = clump[py.astype(int), px.astype(int)] + r.normal(0, .7, n)
    Ls = r.uniform(L[0], L[1], n); k = r.normal(0, curl, n)
    T = int(L[1] / .7) + 1
    t = np.arange(T) * .7
    aa = a0[:, None] + k[:, None] * t[None, :]
    xs = px[:, None] + np.cumsum(np.cos(aa), 1) * .7
    ys = py[:, None] + np.cumsum(np.sin(aa), 1) * .7
    valid = t[None, :] < Ls[:, None]
    ix = xs.astype(int) % N; iy = ys.astype(int) % N
    cols = pal[r.integers(len(pal), size=n)] * r.uniform(jit[0], jit[1], (n, 1))
    g = base + tip * t[None, :] / Ls[:, None]
    sm = np.ones((N, N)); sm[(iy[valid] - 2) % N, (ix[valid] + 2) % N] = shadow
    c *= sm[..., None]
    vals = (cols[:, None, :] * g[..., None])[valid]
    c[iy[valid], ix[valid]] = vals
    if wid >= 2:
        thick = (t[None, :] < Ls[:, None] * .7) & valid                 # the blade tapers: the tip is one pixel wide
        c[iy[thick], (ix[thick] + 1) % N] = (cols[:, None, :] * g[..., None])[thick] * .9
    H[iy[valid], ix[valid]] = hval

def stamp(c, H, seed, n, pal, L=(9, 16), ratio=(.42, .62), cov=None, bias=0., shadow=.72, kind='leaf', hval=2.0, jit=(.7, 1.15)):
    """Paint n small shapes: 'leaf' (pointed ellipse with a midrib), 'dot' (round petal or pebble), 'needle'."""
    r = rng(seed)
    for _ in range(n):
        x, y = r.uniform(0, N, 2)
        if cov is not None and cov[int(y), int(x)] < r.normal(bias, .6): continue
        Lh = r.uniform(*L) / 2; w = max(.6, Lh * r.uniform(*ratio)); a = r.uniform(0, np.pi)
        b = int(Lh) + 3
        ix = np.arange(int(x) - b, int(x) + b + 1) % N; iy = np.arange(int(y) - b, int(y) + b + 1) % N
        yy, xx = np.mgrid[-b:b + 1, -b:b + 1].astype(float)
        xx -= x - int(x); yy -= y - int(y)
        u = (xx * np.cos(a) + yy * np.sin(a)) / Lh; v = (-xx * np.sin(a) + yy * np.cos(a)) / w
        if kind == 'leaf':
            d = np.abs(v) / np.clip(1 - u * u, 1e-3, 1) ** .75
            m = smooth(1 - d, 0, .3) * (np.abs(u) < 1)
            tone = (1 - .28 * np.exp(-(v * w / .8) ** 2)) * (1 + .2 * v * r.choice([-1, 1])) * (1 + .1 * u)
        elif kind == 'needle':
            m = smooth(1 - np.abs(v), 0, .6) * (np.abs(u) < 1)
            tone = 1 + .15 * u
        else:
            d = np.sqrt(u * u + v * v)
            m = smooth(1 - d, 0, .35)
            tone = 1 + .25 * (-(xx) - yy) / (Lh * 2 + 1e-6) * .6
        colr = pal[r.integers(len(pal))] * r.uniform(*jit)
        if shadow < 1:
            sg = np.ix_((iy + 2) % N, (ix + 2) % N)
            c[sg] *= (1 - (1 - shadow) * m)[..., None]
        g = np.ix_(iy, ix)
        c[g] = c[g] * (1 - m[..., None]) + (colr * tone[..., None]) * m[..., None]
        H[g] = np.maximum(H[g], m * hval)

def green_base(s, a, b, cc, grain=.08):
    n = F(s, 1.7, 2); m = F(s + 1, 1.2, 40); big = F(s + 2, 2.2, 1, 8)
    t = np.clip(.5 + .17 * n + .11 * m + .14 * big, 0, 1)
    return ramp(t, [(0, a), (.5, b), (1, cc)]) * (1 + grain * rng(s + 3).standard_normal((N, N)))[..., None], n * 2 + m * 1.4

# ---------------------------------------------------------------- the 15 grounds
def grass_lush():
    c, h = green_base(300, (22, 34, 16), (38, 58, 24), (56, 80, 32))
    H = h * .5
    pal = P((58, 98, 34), (76, 122, 42), (96, 142, 52), (44, 82, 30), (112, 150, 60), (66, 108, 44), (88, 120, 40))
    blades(c, H, 301, 52000, pal, (10, 30), F(302, 1.8, 2, 40), -1.2, 2.2)
    blades(c, H, 305, 16000, P((120, 162, 66), (136, 170, 78), (100, 150, 58)), (8, 20), F(306, 1.6, 3, 30), 0.2, 2.0, wid=1)
    clover = smooth(F(307, 2.0, 3, 20), 1.3, 1.9)
    stamp(c, H, 308, 5200, P((52, 104, 40), (70, 124, 50), (44, 92, 36)), (5, 8), (.8, 1), clover, 0.4, .85, 'dot')
    stamp(c, H, 309, 260, P((226, 226, 206), (236, 214, 110)), (3, 4.5), (.9, 1), None, 0, .9, 'dot')
    return c * (.62 + .38 * shade(H, .3))[..., None] * (1 + .08 * F(304, 2.2, 1, 6))[..., None]

def meadow():
    c, h = green_base(320, (34, 40, 18), (58, 68, 28), (84, 94, 40))
    H = h * .5
    pal = P((92, 126, 46), (118, 144, 56), (136, 156, 66), (78, 110, 40), (150, 160, 78), (108, 130, 50), (160, 150, 84))
    blades(c, H, 321, 46000, pal, (10, 30), F(322, 1.8, 2, 40), -1.1, 2.2)
    blades(c, H, 323, 9000, P((176, 160, 96), (190, 172, 108), (158, 150, 84)), (14, 34), F(324, 1.6, 3, 30), .5, 2.0, wid=1)      # seed stalks
    fl = F(325, 1.9, 3, 26)
    stamp(c, H, 326, 1500, P((238, 236, 222), (244, 240, 230)), (5, 7.5), (.85, 1), fl, .2, .85, 'dot', 3.5, (.9, 1.05))          # daisies
    stamp(c, H, 327, 1200, P((236, 200, 60), (244, 214, 84)), (4, 6), (.85, 1), F(328, 1.9, 3, 26), .3, .88, 'dot', 3.5, (.9, 1.05))  # buttercups
    stamp(c, H, 329, 900, P((150, 96, 190), (120, 110, 206), (196, 92, 150)), (4, 6.5), (.8, 1), F(330, 1.9, 3, 26), .4, .88, 'dot', 3.5, (.85, 1.05))
    stamp(c, H, 331, 500, P((208, 62, 44), (222, 84, 52)), (5, 7), (.85, 1), F(332, 1.9, 2, 14), .9, .88, 'dot', 3.5, (.9, 1.05))    # poppies
    return c * (.64 + .36 * shade(H, .3))[..., None] * (1 + .08 * F(333, 2.2, 1, 6))[..., None]

def forest_floor():
    c, h = dirt_base(340, (30, 22, 15), (58, 42, 27), (86, 64, 42), .09)
    H = h * .6
    stamp(c, H, 341, 26000, P((128, 92, 52), (150, 108, 60), (104, 74, 44), (166, 124, 72), (92, 62, 38)), (9, 20), (.05, .09), None, 0, .86, 'needle', 1.5)
    tw = np.maximum(cracks(N, N, 342, 30, 1.6, 22, .22), 0)                                   # fallen twigs
    c = mix(c, col(52, 38, 28), tw * .85); H = H + tw * 3
    cones, C, A = stones(343, 150, 3, 7)
    c = mix(c, ramp(C, [(0, (60, 40, 26)), (1, (104, 74, 46))]), A); H = H + cones
    mo = smooth(F(344, 1.9, 2, 30) + .3 * F(345, 1.4, 20, 90), .55, 1.25)
    mc = ramp(np.clip(.5 + .25 * F(346, 1.5, 8, 200), 0, 1), [(0, (34, 56, 20)), (.5, (60, 90, 30)), (1, (92, 120, 44))])
    bump = F(347, 1.2, 30, 260)
    c = mix(c, mc * (1 + .12 * bump)[..., None], mo * .92); H = H + mo * (2 + bump * 1.2)
    stamp(c, H, 348, 2600, P((112, 70, 34), (140, 92, 40), (92, 58, 30), (160, 118, 52)), (9, 15), (.45, .62), None, 0, .78, 'leaf')
    return c * (shade(H, .38) * soft_shadow(cones, .4, 3))[..., None]

def moss():
    wx, wy = F(360, 1.8, 3) * 10, F(361, 1.8, 3) * 10
    f1, f2, i = worley(N, N, 1500, 362, warp=(wx, wy))
    e = np.clip(f2 - f1, 0, 16); r = rng(363); o = r.random(4000)[i % 4000]
    n = F(364, 1.7, 3); m = F(365, 1.2, 30, 400); big = F(366, 2.2, 1, 8)
    t = np.clip(.18 + .5 * o + .14 * n + .12 * big, 0, 1)
    c = ramp(t, [(0, (30, 52, 18)), (.4, (52, 84, 26)), (.75, (84, 116, 36)), (1, (118, 140, 54))])
    cush = smooth(e, 0, 9)
    h = cush * 7 + m * 1.6 + n * 1.5
    c = c * (.52 + .48 * cush)[..., None] * (1 + .10 * m)[..., None]
    dry = smooth(F(367, 2.0, 2, 24), 1.2, 2.0); c = mix(c, col(104, 96, 48), dry * .5)
    bare = smooth(F(368, 1.9, 3, 30), 1.55, 1.9)
    d, dh = dirt_base(369, (36, 28, 20), (60, 46, 32), (84, 66, 46))
    c = mix(c, d, bare); h = h * (1 - bare) + dh * bare
    H = np.zeros((N, N))
    stamp(c, H, 370, 900, P((98, 62, 32), (128, 86, 40), (146, 112, 50)), (8, 14), (.45, .62), None, 0, .8, 'leaf')
    return c * shade(h + H, .34)[..., None]

def swamp_mud():
    n = F(380, 2.0, 2); m = F(381, 1.5, 12, 200)
    h = n * 5 + m * 2.4
    c = ramp(np.clip(.5 + .16 * n + .12 * m, 0, 1), [(0, (24, 22, 15)), (.5, (46, 40, 27)), (1, (70, 60, 40))])
    wet = smooth(-h, 2.5, 6.5)
    c = mix(c, col(22, 28, 22), wet * .9)
    mo = smooth(F(382, 1.9, 2, 30), .5, 1.4) * (1 - wet)
    c = mix(c, ramp(np.clip(.5 + .3 * F(383, 1.4, 12, 200), 0, 1), [(0, (36, 54, 22)), (1, (78, 104, 38))]), mo * .8)
    H = np.zeros((N, N))
    duck = wet * smooth(F(384, 1.8, 3, 40), -.2, .9)
    stamp(c, H, 385, 9000, P((96, 132, 46), (118, 150, 58), (78, 112, 40)), (3, 5), (.85, 1), duck * 3 - 1.2, 0, .95, 'dot', .6)
    blades(c, H, 386, 9000, P((70, 92, 38), (92, 108, 46), (120, 112, 62), (56, 76, 32)), (10, 28), mo * 3 - 1.5, 0, 2.2, wid=1)
    stamp(c, H, 387, 700, P((66, 48, 28), (88, 64, 34), (50, 38, 24)), (10, 16), (.4, .6), None, 0, .8, 'leaf')
    h2 = np.maximum(h, -6.5)
    s = shade(h2 + H, .3)
    spec = np.clip(s - 1.3, 0, 1) * .3 + wet * .08 * smooth(F(388, 2, 2, 30), -.5, 1.5)
    return c * s[..., None] + spec[..., None] * col(170, 190, 170)

def sand_wet():
    w = F(400, 2.2, 1, 10)
    rip = np.sin((X * 9 + Y * 3) / N * 2 * np.pi * 2 + w * 2.6 + F(401, 1.8, 8, 60) * .6)
    amp = smooth(F(402, 2.2, 1, 6), -1, 1)
    n = F(403, 1.7, 3); g = F(404, .5, 80)
    c = ramp(np.clip(.5 + .09 * rip * amp + .12 * n + .07 * g, 0, 1), [(0, (62, 58, 48)), (.5, (98, 90, 72)), (1, (134, 122, 96))])
    wet = smooth(F(405, 2.1, 1, 9) - rip * amp * .25, .2, 1.1)
    c = mix(c, col(58, 66, 68), wet * .62)
    H, C, A = stones(406, 380, 1.5, 6)
    shell = (C * 991) % 1 > .55
    stc = np.where(shell[..., None], ramp(C, [(0, (170, 160, 142)), (1, (226, 218, 200))]), ramp(C, [(0, (60, 58, 54)), (1, (112, 104, 92))]))
    c = mix(c, stc, A)
    weed = cracks(N, N, 407, 46, 2.2, 30, .16)
    c = mix(c, col(40, 46, 24), weed * .85)
    s = shade(rip * amp * 3 + n * 2 + g * .5 + H + weed * 2, .3) * soft_shadow(H, .3, 3)
    spec = wet * np.clip(s - 1.12, 0, 1) * .5
    return c * s[..., None] + spec[..., None] * col(190, 205, 210)

def salt_flat():
    wx, wy = F(420, 1.7, 3) * 16, F(421, 1.7, 3) * 16
    f1, f2, i = worley(N, N, 150, 422, warp=(wx, wy))
    e = f2 - f1; r = rng(423); o = r.random(600)[i % 600]
    n = F(424, 1.8, 2); g = F(425, .6, 80); big = F(426, 2.2, 1, 6)
    ridge = 1 - smooth(e, 1.5, 9)
    c = ramp(np.clip(.45 + .22 * o + .1 * n + .1 * big, 0, 1), [(0, (128, 118, 104)), (.5, (170, 162, 148)), (1, (206, 200, 188))])
    c = mix(c, col(226, 222, 212), ridge * .8)
    stain = smooth(F(427, 2.0, 2, 20), .8, 1.9); c = mix(c, col(150, 112, 86), stain * .35)
    ck = cracks(N, N, 428, 150, 1.2, 16, .9) * (1 - ridge)
    c = c * (1 - .35 * ck)[..., None]
    h = ridge * 5 + n * 1.2 + g * .6 - ck * 2
    return c * shade(h, .36)[..., None]

def heather_ground():
    c, h = dirt_base(440, (34, 28, 24), (62, 52, 40), (96, 82, 60), .09)
    H = h * .5
    cov = F(441, 1.8, 2, 30) + .4 * F(442, 1.3, 20, 80)
    cush = smooth(cov, -.55, .25)
    leafc = ramp(np.clip(.5 + .3 * F(443, 1.3, 30, 300), 0, 1), [(0, (36, 44, 24)), (.5, (58, 64, 34)), (1, (84, 82, 48))])
    bump = F(444, 1.2, 40, 300)
    c = mix(c, leafc * (1 + .15 * bump)[..., None], cush * .95); H = H + cush * (3 + bump * 1.5)
    bloom = cush * smooth(F(445, 1.7, 4, 40), -.6, .6)
    stamp(c, H, 446, 30000, P((132, 66, 128), (156, 84, 148), (110, 56, 116), (176, 104, 164), (124, 78, 150)), (3, 5.5), (.7, 1), bloom * 3 - 1.3, 0, .92, 'dot', 4.2, (.8, 1.1))
    blades(c, H, 447, 7000, P((132, 116, 66), (152, 134, 84), (104, 98, 54)), (8, 22), -cov, 0, 2.2, wid=1)
    return c * (.6 + .4 * shade(H, .34))[..., None]

def glass_ground():
    """one dark pane: sand and clay run together, frozen in the middle of flowing, with hairline cracks, bubbles and a film of ash"""
    n = F(464, 2.0, 2, 10); m = F(465, 2.0, 3, 24); fine = F(467, 1.5, 20, 160)
    H = n * 26 + m * 7 + np.sin((X + 1.7 * Y) / N * 2 * np.pi * 3 + n * 2.6 + m * .8) * 5          # the melt flowed downhill in long tongues
    s = shade(H, .5)
    deep = np.clip(.42 + .06 * n + .08 * F(468, 1.9, 3, 24) + .22 * (s - 1), 0, 1)
    c = ramp(deep, [(0, (9, 13, 13)), (.45, (17, 31, 27)), (.8, (29, 54, 45)), (1, (44, 78, 63))])
    c = c * (.72 + .28 * s)[..., None]
    gloss = np.clip(s - 1.10, 0, 1) ** 1.4 * .42                                                      # the sky in it
    c = c + gloss[..., None] * col(142, 176, 168)
    wx, wy = F(460, 2.4, 2, 9) * 24, F(461, 2.4, 2, 9) * 24
    for cells, seed, wide, amt in ((15, 462, 1.0, .60), (75, 469, .7, .34)):                          # cracks that begin and end somewhere
        f1, f2, k = worley(N, N, cells, seed, warp=(wx, wy)); e = f2 - f1
        run = smooth(F(seed + 40, 1.9, 2, 14), -.1 if cells < 20 else .35, .9 if cells < 20 else 1.2)
        line = (1 - smooth(e, 0, 1.7 * wide)) * run
        c = c * (1 - .55 * (1 - smooth(np.roll(e, (2, 2), (0, 1)), 0, 3.2 * wide)) * run)[..., None] + (line * amt)[..., None] * col(126, 164, 150)
        r = rng(seed); o = r.random(200)
        c = c * (1 + .10 * (o[k % 200] - .5) * run)[..., None]                                       # one side of a crack lies a little lower
    r = rng(470)
    for _ in range(190):                                                                              # bubbles under the surface
        x, y = r.integers(0, N, 2); q = r.uniform(1.4, 4.6) * (1 if r.random() < .8 else 1.8); b = int(q) + 2
        yy, xx = np.mgrid[-b:b + 1, -b:b + 1].astype(float); d = np.sqrt(xx * xx + yy * yy) / q
        ring = np.exp(-((d - .85) / .22) ** 2) * (.45 - .55 * (xx + yy) / (2.8 * q)); g = np.ix_((y + np.arange(-b, b + 1)) % N, (x + np.arange(-b, b + 1)) % N)
        c[g] = np.clip(c[g] + (ring * .22)[..., None] * col(150, 190, 176), 0, 1)
    low = smooth(-n * .50 - m * .40 + .45 * F(471, 1.9, 3, 40), .35, 2.3)                              # ash and sand blown into the hollows
    grain = F(472, .7, 90, 500); dust = ramp(np.clip(.5 + .16 * fine + .20 * grain, 0, 1), [(0, (40, 41, 38)), (1, (82, 80, 71))])
    return mix(c, dust, np.clip(low * (.78 + .10 * fine + .12 * grain), 0, .82))

def alpine_rock():
    wx, wy = F(480, 1.8, 3) * 16, F(481, 1.8, 3) * 16
    f1, f2, i = worley(N, N, 70, 482, warp=(wx, wy))
    r = rng(483); gx, gy = r.normal(0, .15, (2, 400)); o = r.random(400)
    n = F(484, 1.75, 3); m = F(485, 1.2, 30)
    e = np.clip(f2 - f1, 0, 14)
    h = n * 6 + m * 1.6 + e * .7 + gx[i % 400] * f1 * .6
    strata = np.sin((X * .6 + Y) / N * 2 * np.pi * 9 + F(486, 2.0, 2, 14) * 3)
    h += strata * 1.3
    c = ramp(np.clip(.3 + .4 * o[i % 400] * .6 + .13 * n + .09 * m + .04 * strata, 0, 1), [(0, (62, 64, 68)), (.5, (104, 106, 110)), (1, (150, 150, 152))])
    lich = smooth(F(487, 1.9, 3, 40), 1.1, 1.7)
    c = mix(c, ramp(np.clip(.5 + .4 * F(488, 1.3, 20, 200), 0, 1), [(0, (120, 124, 60)), (1, (170, 150, 70))]), lich * .6)
    turf = smooth(F(489, 2.0, 2, 16) - e * .03, 1.2, 1.7)
    c = mix(c, col(72, 86, 44), turf * .85)
    H, C, A = stones(490, 1400, 2, 12, 1.2, True)
    c = mix(c, ramp(C, [(0, (84, 86, 90)), (1, (146, 146, 150))]), A * .9)
    return c * shade(h + H * 1.1 + turf * 2, .34)[..., None] * (.6 + .4 * smooth(e, 0, 7))[..., None] * soft_shadow(H, .4, 4)[..., None]

def snow():
    w = F(500, 2.3, 1, 8)
    rip = np.sin((X * 7 + Y * 4) / N * 2 * np.pi * 2 + w * 2.2)
    n = F(501, 2.1, 1, 30); g = F(502, .6, 90, 400)
    h = n * 9 + rip * 1.6 + g * .5
    s = shade(h, .28)
    c = ramp(np.clip(.5 + (s - 1) * .9 + .04 * n, 0, 1), [(0, (108, 128, 160)), (.35, (164, 178, 200)), (.6, (206, 212, 222)), (1, (236, 238, 240))])
    c = c + (np.clip(g - 2.2, 0, 1) * .5)[..., None]                                  # sparkle
    bare = smooth(F(503, 1.9, 3, 26) - n * .3, 1.5, 1.8)
    rc = E.rock() if False else ramp(np.clip(.5 + .25 * F(504, 1.6, 4), 0, 1), [(0, (52, 52, 54)), (1, (104, 102, 100))])
    c = mix(c, rc * shade(F(505, 1.7, 4) * 5, .4)[..., None], bare)
    H = np.zeros((N, N))
    blades(c, H, 506, 1600, P((128, 112, 70), (150, 132, 84), (100, 92, 56)), (8, 20), bare * 3 - 1.0 + F(507, 1.9, 3, 26) * .5, .6, 2.2, wid=1, shadow=.9)
    return c

def orchard_grass():
    c, h = green_base(520, (30, 36, 16), (50, 60, 24), (72, 84, 34))
    H = h * .5
    pal = P((80, 110, 38), (100, 130, 46), (118, 142, 54), (66, 96, 34), (134, 146, 62), (92, 116, 42))
    blades(c, H, 521, 44000, pal, (10, 28), F(522, 1.8, 2, 40), -1.1, 2.2)
    lf = F(523, 1.8, 2, 14)
    stamp(c, H, 524, 3600, P((150, 44, 30), (176, 60, 34), (128, 36, 30), (196, 96, 40), (164, 78, 36), (110, 50, 30)), (9, 15), (.5, .7), lf, .1, .74, 'leaf', 3.5)
    stamp(c, H, 525, 240, P((168, 34, 30), (190, 52, 36), (150, 60, 34)), (8, 10), (.9, 1), lf, .2, .6, 'dot', 6, (.85, 1.1))      # windfall apples
    blades(c, H, 526, 9000, P((120, 150, 60), (138, 160, 72)), (8, 18), None, 0, 2.0, wid=1)
    return c * (.62 + .38 * shade(H, .3))[..., None] * (1 + .08 * F(527, 2.2, 1, 6))[..., None]

def farmland():
    c, h = dirt_base(540, (34, 25, 17), (64, 48, 32), (94, 72, 48), .11)
    per = N / 20.0                                                            # 20 furrows per 8 m: 40 cm apart
    ph = (Y + F(541, 2.2, 1, 6) * 5) / per * 2 * np.pi
    fur = np.cos(ph)
    h = h * .8 + fur * 5.5
    c = c * (1 + .14 * fur)[..., None]
    clod, C, A = stones(542, 2600, 2, 7, 2)
    c = mix(c, ramp(C, [(0, (52, 38, 26)), (1, (100, 78, 54))]), A * .8)
    H = np.zeros((N, N))
    ridge = smooth(fur, .2, .9)
    r = rng(543)
    n = 9000                                                                  # stubble: short pale stalks standing on the ridges
    px = r.uniform(0, N, n); row = r.integers(0, 20, n); py = (row * per + r.normal(0, 2.2, n)) % N
    for x, y in zip(px, py):
        L = r.uniform(4, 10); a = r.normal(-.9, .5)
        t = np.arange(0, L, .7)
        ix = (x + np.cos(a) * t).astype(int) % N; iy = (y + np.sin(a) * t).astype(int) % N
        p = np.array((176, 150, 92)) / 255 * r.uniform(.7, 1.1)
        c[(iy + 2) % N, (ix + 2) % N] *= .8
        c[iy, ix] = p * (.7 + .4 * t / L)[:, None]; H[iy, ix] = 3
    weed = smooth(F(544, 1.9, 3, 30), 1.2, 1.8)
    blades(c, H, 545, 5000, P((70, 104, 40), (92, 124, 48), (58, 90, 36)), (8, 20), weed * 3 - 1.2, 0, 2.2)
    return c * (shade(h + clod + H, .36) * soft_shadow(clod, .35, 3))[..., None]

def asphalt_overgrown():
    c = E.asphalt() * 1.0
    wide = np.maximum(cracks(N, N, 560, 12, 5.5, 30, .75), cracks(N, N, 561, 60, 2.6, 14, .35))
    grow = np.clip(blur(wide, 5) * 2.2 + smooth(F(562, 1.9, 2, 24), .9, 1.6), 0, 1)
    d, dh = dirt_base(563, (34, 28, 20), (58, 46, 32), (80, 66, 46))
    c = mix(c, d * shade(dh, .4)[..., None], np.clip(wide * 1.2, 0, 1))
    mo = smooth(F(564, 1.9, 3, 40) + grow * 1.2, 1.0, 1.7)
    mc = ramp(np.clip(.5 + .3 * F(565, 1.3, 20, 300), 0, 1), [(0, (38, 62, 22)), (.5, (64, 96, 32)), (1, (98, 126, 46))])
    bump = F(566, 1.2, 40, 300)
    c = mix(c, mc * (1 + .14 * bump)[..., None] * shade(bump * 2, .4)[..., None], mo * .92)
    H = np.zeros((N, N))
    pal = P((62, 104, 36), (82, 126, 44), (104, 146, 54), (48, 86, 32), (120, 150, 62))
    blades(c, H, 567, 30000, pal, (9, 26), grow * 3.2 - 1.7, 0, 2.3)
    stamp(c, H, 568, 900, P((66, 112, 40), (88, 132, 50)), (6, 10), (.8, 1), grow * 3 - 1.4, 0, .82, 'dot', 2.5)                  # broad weed leaves
    stamp(c, H, 569, 220, P((236, 206, 70), (232, 232, 214)), (3.5, 5), (.9, 1), grow * 3 - 1.4, 0, .9, 'dot', 3.5, (.9, 1.05))   # dandelions
    return c * (.7 + .3 * shade(H, .3))[..., None]

def leaf_litter():
    c, h = dirt_base(580, (28, 21, 15), (50, 38, 26), (74, 56, 38), .08)
    H = h * .4
    pal = P((120, 72, 32), (150, 96, 38), (96, 58, 30), (170, 124, 48), (134, 60, 30), (184, 140, 62), (84, 52, 30), (156, 84, 34), (110, 84, 40))
    stamp(c, H, 581, 9000, pal * .78, (10, 17), (.45, .66), None, 0, .72, 'leaf', 1.5)
    stamp(c, H, 582, 8000, pal, (10, 18), (.45, .66), None, 0, .68, 'leaf', 3.0)
    tw = cracks(N, N, 583, 26, 1.5, 22, .16)
    c = mix(c, col(46, 34, 26), tw * .85); H = H + tw * 3
    stamp(c, H, 584, 500, P((70, 100, 36), (92, 120, 44)), (6, 10), (.7, 1), F(585, 1.9, 3, 30), 1.0, .85, 'dot', 2)
    return c * (.58 + .42 * shade(H, .42))[..., None] * (1 + .06 * F(586, 2.2, 1, 6))[..., None]

IDS = 'grass_lush meadow forest_floor moss swamp_mud sand_wet salt_flat heather_ground glass_ground alpine_rock snow orchard_grass farmland asphalt_overgrown leaf_litter'.split()
# target mean brightness window per id (default .27 to .44 as for the other floors)
LUM = {'snow': (.58, .70), 'salt_flat': (.44, .52), 'forest_floor': (.26, .31), 'swamp_mud': (.17, .24), 'glass_ground': (.13, .20), 'leaf_litter': (.255, .31),
       'sand_wet': (.30, .38), 'grass_lush': (.27, .33), 'meadow': (.33, .40), 'moss': (.275, .32), 'orchard_grass': (.29, .35), 'heather_ground': (.23, .30),
       'alpine_rock': (.36, .44), 'farmland': (.22, .30), 'asphalt_overgrown': (.24, .32)}

def sheet(ids):
    """Isometric preview of the given floors (3x3 tiles of each) on one sheet."""
    ims = []
    for i in ids:
        p = os.path.join(OUT, i + '.webp')
        if not os.path.exists(p): continue
        t = np.asarray(Image.open(p).convert('RGB')).astype(float) / 255
        Wt = 6; w, h = Wt * 96, Wt * 48
        yy, xx = np.mgrid[0:h, 0:w].astype(float)
        gx = (xx - w / 2) / 96 + yy / 48; gy = yy / 48 - (xx - w / 2) / 96
        m = (gx >= 0) & (gx < Wt) & (gy >= 0) & (gy < Wt)
        u = (gx / 8 * N).astype(int) % N; v = (gy / 8 * N).astype(int) % N
        im = np.where(m[..., None], t[v, u], np.array([.1, .1, .1]))
        ims.append((i, Image.fromarray((im * 255).astype(np.uint8))))
    cols = 3; rows = (len(ims) + cols - 1) // cols
    W, Hh = 6 * 96, 6 * 48 + 18
    sh = Image.new('RGB', (W * cols, Hh * rows), (26, 26, 26))
    from PIL import ImageDraw
    d = ImageDraw.Draw(sh)
    for k, (i, im) in enumerate(ims):
        x, y = (k % cols) * W, (k // cols) * Hh
        sh.paste(im, (x, y)); d.text((x + 6, y + 4), i, fill=(255, 255, 160))
    os.makedirs('/tmp/a15', exist_ok=True)
    sh.save('/tmp/a15/floors_sheet.png'); print('sheet', sh.size)

if __name__ == '__main__':
    args = sys.argv[1:]
    if args and args[0] == 'sheet':
        sheet(args[1:] or IDS); sys.exit()
    for i in (args or IDS):
        c = np.clip(globals()[i](), 0, 1)
        lum = (c @ [.3, .59, .11]).mean()
        lo, hi = LUM.get(i, (.27, .44))
        if not lo <= lum <= hi: c = c * np.clip(lum, lo, hi) / lum
        Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, i + '.webp'), 'WEBP', quality=90, method=4)
        print(i, round(float(lum), 3), flush=True)
