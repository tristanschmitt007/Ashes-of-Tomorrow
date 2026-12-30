"""Floors: python tools/art_env_floors.py [ids...]  ->  assets/floors/<id>.png (512x512, 8x8 m, seamless)."""
import sys, os
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_env_tex import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'floors')
N = 1024          # work size, 128 px / m
M = N // 8
Y, X = np.mgrid[0:N, 0:N].astype(float)
def F(seed, beta=1.8, lo=1, hi=1e9, **k): return fnoise(N, N, seed, beta, lo, hi, **k)

def stones(seed, n, rmin, rmax, warp=2.5, angular=False):
    """scattered pebbles: returns height (px), id-random, mask"""
    r = rng(seed)
    H = np.zeros((N, N)); C = np.zeros((N, N)); A = np.zeros((N, N))
    wx, wy = F(seed+1, 1.4, 20, 160)*warp*.4, F(seed+2, 1.4, 20, 160)*warp*.4
    for _ in range(n):
        s = rmin + (rmax-rmin)*r.random()**3
        cx, cy = r.integers(0, N, 2); b = int(s*1.7)+3
        ix = np.arange(cx-b, cx+b+1) % N; iy = np.arange(cy-b, cy+b+1) % N
        g = np.ix_(iy, ix)
        yy, xx = np.mgrid[-b:b+1, -b:b+1].astype(float)
        xx = xx+wx[g]; yy = yy+wy[g]
        a = r.uniform(0, np.pi); e = r.uniform(.6, 1)
        u = (xx*np.cos(a)+yy*np.sin(a))/s; v = (-xx*np.sin(a)+yy*np.cos(a))/(s*e)
        p = r.uniform(2, 3.5)
        d = (np.abs(u)**p+np.abs(v)**p)**(1/p)
        h = np.clip(1-d**3, 0, 1)*s*.55
        if angular:
            k = r.integers(5, 8); an = np.sort(np.arange(k)/k*6.283+r.uniform(-.3, .3, k)); rr = r.uniform(.7, 1, k)
            d = np.max([(u*np.cos(q)+v*e*np.sin(q))/w for q, w in zip(an, rr)], 0)
            h = np.minimum(np.clip((1-d)*r.uniform(2, 4), 0, 1)*s*.45, s*(.36+u*r.uniform(-.2, .2)+v*r.uniform(-.2, .2)))*(d < 1)
        m = h > H[g]
        H[g] = np.where(m, h, H[g]); C[g] = np.where(m & (h > 0), r.random(), C[g])
        A[g] = np.maximum(A[g], smooth(1-d, 0, .12))
    return H, C, A

def soft_shadow(H, k=.5, d=5):
    # light comes from (-x,+y): shadow falls toward (+x,-y)
    s = blur(np.roll(np.roll(H, d, 1), -d, 0), d*.7)
    return 1-k*smooth(s-H, 0, 3)

def dirt_base(s, a, b, c, grain=.10):
    n = F(s, 1.7, 2); m = F(s+1, 1.2, 40); big = F(s+2, 2.2, 1, 8)
    t = np.clip(.5+.17*n+.11*m+.12*big, 0, 1)
    h = n*2.2+m*1.6
    return ramp(t, [(0, a), (.5, b), (1, c)])*(1+grain*rng(s+3).standard_normal((N, N)))[..., None], h

def dirt():
    c, h = dirt_base(10, (52, 40, 28), (96, 76, 52), (134, 110, 78))
    H, C, A = stones(11, 900, 1.5, 9)
    st = ramp(C, [(0, (72, 64, 54)), (1, (138, 124, 102))])
    ck = cracks(N, N, 15, 170, 1.6, 9, .25)
    h = h-ck*4+H*1.3
    c = mix(c, st, A)*(1-.45*ck[..., None])
    return c*(shade(h, .42)*soft_shadow(H, .4, 3))[..., None]

def grass_dry():
    c, h = dirt_base(20, (44, 36, 24), (80, 66, 42), (108, 92, 60))
    r = rng(21); H = h*.5; cov = F(22, 1.8, 2, 40); 
    pal = [np.array(p)/255 for p in ((132, 116, 66), (104, 98, 54), (152, 134, 84), (84, 86, 48), (118, 96, 54), (70, 66, 38))]
    n = 30000
    px, py = r.uniform(0, N, n), r.uniform(0, N, n)
    keep = cov[py.astype(int), px.astype(int)] > r.normal(-.35, .55, n)
    clump = F(23, 1.5, 6, 60)*2.4
    for x, y in zip(px[keep], py[keep]):
        a = clump[int(y), int(x)]+r.normal(0, .7); L = r.uniform(8, 26); k = r.normal(0, .02)
        t = np.arange(0, L, .7)
        aa = a+k*t
        xs = x+np.cumsum(np.cos(aa))*.7; ys = y+np.cumsum(np.sin(aa))*.7
        ix, iy = xs.astype(int) % N, ys.astype(int) % N
        p = pal[r.integers(len(pal))]*r.uniform(.65, 1.15)
        g = (.55+.6*t/L)[:, None]
        c[(iy-2) % N, (ix+2) % N] *= .82
        c[iy, ix] = p*g; c[iy, (ix+1) % N] = p*g*.92
        H[iy, ix] = 3
    return c*(.6+.4*shade(H, .3))[..., None]*(1+.07*F(24, 2.2, 1, 6))[..., None]

def mud():
    n = F(30, 2.0, 2); m = F(31, 1.5, 12, 200)
    h = n*5+m*2.2
    r = rng(33)      # wheel ruts / footprints
    for _ in range(90):
        x, y, a = r.uniform(0, N), r.uniform(0, N), r.uniform(0, 6.28)
        dx = (X-x+N/2) % N-N/2; dy = (Y-y+N/2) % N-N/2
        u = dx*np.cos(a)+dy*np.sin(a); v = -dx*np.sin(a)+dy*np.cos(a)
        h -= 7*np.exp(-((u/14)**4+(v/6)**4))
    c = ramp(np.clip(.5+.16*n+.12*m, 0, 1), [(0, (38, 29, 21)), (.5, (68, 53, 38)), (1, (94, 76, 56))])
    wet = smooth(-h, 5, 10)
    c = mix(c, col(46, 44, 38), wet*.8)
    h2 = np.maximum(h, -8.5)
    s = shade(h2, .3)
    spec = np.clip(s-1.35, 0, 1)*.35+wet*.10*smooth(F(35, 2, 2, 30), -.5, 1.5)
    return c*s[..., None]+spec[..., None]*col(200, 200, 190)

def ash():
    n = F(40, 2.0, 2); m = F(41, 1.3, 30)
    dunes = np.sin((X*3+Y*5)/N*2*np.pi*3+F(42, 2.2, 1, 12)*1.6)
    c = ramp(np.clip(.5+.13*n+.1*m+.05*dunes, 0, 1), [(0, (62, 60, 58)), (.5, (100, 97, 92)), (1, (134, 131, 125))])
    H, C, A = stones(43, 420, 1.2, 8)
    c = mix(c, ramp(C, [(0, (24, 22, 21)), (.8, (52, 46, 42)), (1, (110, 66, 42))]), A*.95)
    bits = smooth(F(44, .4, 60), 2.3, 2.8)
    c = mix(c, col(30, 28, 26), bits*.8)
    return c*(shade(n*3.2+m*1.1+dunes*3+H, .3)*soft_shadow(H, .3, 3))[..., None]

def sand():
    w = F(50, 2.2, 1, 10)
    rip = np.sin((X*10+Y*4)/N*2*np.pi*2+w*2.4+F(51, 1.8, 8, 60)*.5)
    amp = smooth(F(52, 2.2, 1, 6), -1, 1)
    n = F(53, 1.7, 3); g = F(54, .5, 80)
    c = ramp(np.clip(.5+.08*rip*amp+.12*n+.07*g, 0, 1), [(0, (92, 72, 44)), (.5, (142, 116, 76)), (1, (176, 150, 104))])
    H, C, A = stones(55, 160, 1.5, 7)
    c = mix(c, ramp(C, [(0, (86, 74, 58)), (1, (130, 114, 90))]), A)
    return c*(shade(rip*amp*3.2+n*2+g*.5+H, .3)*soft_shadow(H, .3, 3))[..., None]

def rubble():
    c, h = dirt_base(60, (42, 38, 34), (76, 70, 62), (104, 96, 84))
    H, C, A = stones(61, 3400, 2.5, 40, 1.2, True)
    kind = (C*997) % 1
    st = ramp(C, [(0, (76, 74, 70)), (1, (126, 122, 112))])
    st = np.where((kind > .84)[..., None], ramp(C, [(0, (84, 56, 44)), (1, (118, 82, 64))]), st)
    st = st*(1+.1*F(63, 1.2, 20))[..., None]; st = mix(st, col(104, 92, 72), smooth(F(65, 1.8, 3), -.8, 1.6)*.6)
    c = mix(c, st, A)
    return c*(shade(h+H*1.2+F(64, 1.3, 30)*.7, .4)*soft_shadow(H, .55, 6))[..., None]

def rock():
    wx, wy = F(70, 1.8, 3)*14, F(71, 1.8, 3)*14
    f1, f2, i = worley(N, N, 90, 72, warp=(wx, wy))
    r = rng(73); gx, gy = r.normal(0, .16, (2, 400)); o = r.random(400)
    n = F(74, 1.75, 3); m = F(75, 1.2, 30)
    e = np.clip(f2-f1, 0, 14)
    h = n*7+m*1.6+e*.7+gx[i]*f1*.6
    f1b, f2b, ib = worley(N, N, 700, 76, warp=(wx*.6, wy*.6))
    h += np.clip(f2b-f1b, 0, 6)*.5
    c = ramp(np.clip(.3+.4*o[i]*.6+.13*n+.09*m, 0, 1), [(0, (44, 40, 37)), (.5, (82, 75, 68)), (1, (118, 108, 97))])
    return c*shade(h, .32)[..., None]*(.55+.45*smooth(e, 0, 7))[..., None]

def gravel():
    H, C, A = stones(80, 15000, 3, 11, 2)
    c, h = dirt_base(81, (40, 36, 31), (62, 56, 48), (84, 76, 66))
    st = ramp(C, [(0, (70, 66, 60)), (.6, (108, 102, 92)), (1, (146, 134, 116))])
    c = mix(c, st, A)*(1+.09*F(82, 2.2, 1, 10))[..., None]
    return c*(shade(h*.5+H*1.6, .42)*soft_shadow(H, .5, 3))[..., None]

def asphalt():
    g = F(90, .35, 90); n = F(91, 2.0, 1, 40); f = F(92, .8, 50)
    ck = np.maximum(cracks(N, N, 93, 16, 3.2, 26, .5), cracks(N, N, 97, 260, 1.5, 7, .12))
    patch = smooth(F(95, 2.4, 2, 9)+.12*F(94, 1.4, 12), 1.35, 1.45)
    c = ramp(np.clip(.5+.11*n+.12*g, 0, 1), [(0, (40, 40, 40)), (.5, (68, 67, 65)), (1, (104, 101, 96))])
    c = mix(c, c*.8, patch)
    dust = smooth(F(96, 2.0, 2, 40), .3, 1.8)
    c = mix(c, col(112, 96, 72), dust*.42)
    oil = smooth(F(98, 2.2, 3, 14), 1.7, 2.1); c = c*(1-.4*oil)[..., None]
    c = mix(c, col(30, 27, 23), ck*.85)
    return c*shade(g*.9+f*.6-ck*5+patch*2, .35)[..., None]

def _conc(s, base=1.):
    n = F(s, 1.9, 1); m = F(s+1, 1.3, 25); st = F(s+2, 2.1, 2, 30)
    c = ramp(np.clip(.5+.12*n+.06*m, 0, 1), [(0, (78, 76, 71)), (.5, (112, 109, 101)), (1, (138, 134, 124))])*base
    stain = smooth(st, .5, 1.6)
    c = mix(c, col(74, 62, 48), stain*.4)
    rust = smooth(F(s+3, 2, 4, 40), 1.7, 2.6); c = mix(c, col(106, 64, 36), rust*.5)
    pit = smooth(F(s+4, .7, 60, 260), 2.2, 2.7)
    return c*(1-.35*pit)[..., None], m*.7+n*.6-pit*2

def _joints(step, w=2.):
    a = np.abs((X+step/2) % step-step/2); b = np.abs((Y+step/2) % step-step/2)
    return np.minimum(a, b)

def concrete():
    c, h = _conc(100)
    r = rng(107); S = 2*M; idx = (X//S+(Y//S)*4).astype(int); c = c*(r.uniform(.9, 1.07, 16)[idx])[..., None]
    j = 1-smooth(_joints(S)+F(106, 1.3, 10)*.5, 1.5, 3.2)
    ck = cracks(N, N, 108, 9, 1.4, 30, .12)
    halo = np.exp(-_joints(S)/14)*.16
    c = c*(1-.62*j-halo)[..., None]; c = c*(1-.55*ck)[..., None]
    return c*shade(h-j*3-ck*3, .4)[..., None]

def concrete_cracked():
    c, h = _conc(110, .95)
    ck = np.maximum(cracks(N, N, 111, 22, 3.6, 22, .75), cracks(N, N, 112, 240, 1.7, 9, .28))
    wx, wy = F(113, 1.8, 3)*20, F(114, 1.8, 3)*20
    _, _, i = worley(N, N, 22, 111, warp=(fnoise(N, N, 112, 1.6, 3)*22, fnoise(N, N, 113, 1.6, 3)*22))
    r = rng(115); lvl = r.uniform(0, 1, 60)[i]
    c = c*(.88+.18*lvl)[..., None]
    hole = smooth(F(116, 1.9, 4, 60), 1.35, 1.6)
    d, dh = dirt_base(117, (46, 38, 28), (80, 68, 50), (112, 98, 74))
    c = mix(c, d, hole); h = h*(1-hole)+(dh*.7-6)*hole
    c = c*(1-.75*ck)[..., None]
    H, C, A = stones(118, 500, 1.5, 9); A = A*smooth(blur(np.maximum(hole, ck*.8), 12), .03, .2)
    c = mix(c, ramp(C, [(0, (90, 88, 82)), (1, (136, 132, 122))]), A)
    return c*(shade(h-ck*6+H*A, .4))[..., None]

def _tiles(s, step, base_a, base_b, grout, missing, checker=False, dirty=1.):
    k = N//step; ix, iy = (X//step).astype(int), (Y//step).astype(int); r = rng(s)
    d = np.minimum(np.minimum(X % step, step-1-X % step), np.minimum(Y % step, step-1-Y % step))
    v = r.normal(0, 1, (k, k))[iy, ix]
    c = np.ones((N, N, 3))*base_a
    if checker: c = np.where((((ix+iy) % 2) == 1)[..., None], base_b, c)
    else: c = np.where((r.random((k, k))[iy, ix] > .9)[..., None], base_b, c)
    c = c*(1+.05*v+.05*F(s+1, 1.6, 3))[..., None]
    tx, ty = r.normal(0, .035, (2, k, k)); 
    h = np.clip(d, 0, 4)*.8+tx[iy, ix]*(X % step-step/2)*.3+ty[iy, ix]*(Y % step-step/2)*.3
    g = 1-smooth(d, 1.2, 2.6)
    # cracked tiles
    ck = cracks(N, N, s+2, 420, 1.3, 5, .9)*(r.random((k, k)) > .86)[iy, ix]
    mis = (r.random((k, k))+.18*F(s+3, 2.2, 1, 6)[step//2::step, step//2::step] > 1.0-missing+.12)[iy, ix]
    c = mix(c, grout, g); c = c*(1-.6*ck)[..., None]
    b, bh = _conc(s+5, .62)
    c = np.where(mis[..., None], b, c); h = np.where(mis, bh*.8-3, h-ck*2)
    dirt = smooth(F(s+20, 1.9, 2), -.2, 2.2)*dirty
    c = mix(c, col(66, 54, 38), dirt*.62)
    c = c*(1-.10*np.exp(-d/8)*dirty)[..., None]
    return c, h

def tiles_clinic():
    c, h = _tiles(120, M//2, col(134, 142, 130), col(96, 116, 108), col(62, 60, 52), .07)
    drip = smooth(F(121, 2, 3, 30), 1.9, 2.3); c = mix(c, col(70, 26, 18), drip*.45)
    return c*shade(h, .4)[..., None]

def tiles_dark():
    c, h = _tiles(140, M//2, col(62, 64, 64), col(92, 84, 72), col(30, 28, 26), .05, True, .8)
    return c*shade(h, .4)[..., None]

def _metal(s, a, b, rust):
    n = F(s, 1.8, 2); scr = F(s+1, 1.0, 12, 400, ax=.12, ay=1.6)
    c = mix(a, b, np.clip(.5+.2*n, 0, 1))*(1+.05*scr)[..., None]
    rm = F(s+2, 1.7, 3); rr = smooth(rm, 1.0-rust*1.6, 1.8-rust*1.6)
    rc = ramp(np.clip(.5+.25*F(s+3, 1.2, 14), 0, 1), [(0, (48, 29, 20)), (.5, (92, 56, 34)), (1, (128, 86, 52))])
    return mix(c, rc, rr*.85), rr

def metal_plate():
    S = 2*M; ix, iy = (X//S).astype(int), (Y//M).astype(int)
    off = (iy % 2)*M; xs = (X+off) % N; ix = (xs//S).astype(int); r = rng(150)
    c, rr = _metal(151, col(74, 77, 77), col(104, 106, 102), .35)
    c = c*r.uniform(.82, 1.12, (8, 4))[iy, ix][..., None]
    lx, ly = xs % S, Y % M
    d = np.minimum(np.minimum(lx, S-1-lx), np.minimum(ly, M-1-ly))
    # diamond tread
    p = 16; u = (X+Y) % (2*p); v = (X-Y) % (2*p); q = ((X+Y)//(2*p)+(X-Y)//(2*p)) % 2
    a = np.where(q == 0, np.exp(-(((u-p)/10)**4+((v-p)/3)**2)), np.exp(-(((u-p)/3)**2+((v-p)/10)**4)))
    tread = (r.random((8, 4)) > .4)[iy, ix]*smooth(d, 10, 14)
    h = a*3*tread*(1-.4*rr)+F(155, 1.5, 6)*.8
    seam = 1-smooth(d, 1.2, 3)
    rx = np.minimum(np.abs((lx-10+20) % 40-20), 99); 
    dd = np.full((N, N), 99.)
    for cx in range(12, S, 58):
        for cy in (11, M-12): dd = np.minimum(dd, np.hypot(lx-cx, ly-cy))
    riv = np.clip(1-(dd/4.5)**2, 0, 1)
    h = h+riv*5-seam*6
    c = c*(1-.6*seam)[..., None]*(1-.3*np.exp(-np.maximum(dd-4, 0)/3)*(riv <= 0))[..., None]
    c = mix(c, c*1.18, a*tread*.6)
    grime = smooth(F(156, 2, 2), .3, 2); c = mix(c, col(40, 34, 27), grime*.5)
    return c*shade(h, .4)[..., None]

def metal_grate():
    S = M; b = np.minimum(X % S, S-1-X % S); bb = np.minimum(Y % S, S-1-Y % S)
    c, rr = _metal(161, col(88, 90, 88), col(112, 112, 106), .45)
    p = 12.8; px = np.abs((X % p)-p/2); q = 32; py = np.abs((Y % q)-q/2)
    bar = np.maximum(1-smooth(px, 1.6, 2.8), 1-smooth(py, 2, 3.2))
    fr = np.maximum(1-smooth(b, 6, 7.5), 1-smooth(bb, 6, 7.5))
    bar = np.maximum(bar, fr)
    deep = ramp(np.clip(.5+.2*F(163, 1.9, 2), 0, 1), [(0, (12, 12, 12)), (1, (30, 28, 24))])
    pipe = np.exp(-(((Y-300-20*0) % 512-60)/26)**4)*(.7+.5*np.cos(((Y-300) % 512-60)/26*1.3-.6)); deep = deep+pipe[..., None]*col(44, 30, 20)
    pipe2 = np.exp(-(((X-150) % 1024-60)/16)**4); deep = deep+pipe2[..., None]*col(26, 34, 32)
    sh = np.roll(np.roll(bar, 5, 1), -5, 0); deep = deep*(1-.5*sh)[..., None]
    h = np.maximum(1-(px/2.8)**2, 0)*2*(1-fr)+fr*3
    return mix(deep, c*shade(h, .4)[..., None]*(1.0-.25*(rr))[..., None], bar)

def wood_planks():
    W = 32; k = N//W; row = (Y//W).astype(int); r = rng(170)
    L = 3*M+M//3; off = r.integers(0, N, k)[row]
    xs = (X+off) % N; cuts = 3; seg = np.minimum((xs//(N/cuts)).astype(int), cuts-1); lx = xs % (N/cuts); L = N/cuts
    v = r.random((k, cuts))[row, seg]; hue = r.random((k, cuts))[row, seg]
    g = F(171, 1.1, 8, 420, ax=.05, ay=1.); 
    shift = r.integers(0, N, (k, cuts))[row, seg]
    gi = g[Y.astype(int), (X.astype(int)+shift) % N]
    wav = np.sin((Y % W)*.55+F(172, 1.8, 3, 40, ax=.3)*3+v*20)
    c = ramp(np.clip(.25+.4*v+.13*gi+.06*wav, 0, 1), [(0, (46, 32, 21)), (.5, (92, 67, 43)), (1, (134, 106, 74))])
    c = mix(c, c.mean(-1, keepdims=True)*col(250, 244, 230), (hue > .6)*.5)
    d = np.minimum(Y % W, W-1-Y % W); e = np.minimum(lx, L-1-lx)
    gap = np.maximum(1-smooth(d, .8, 2.6), 1-smooth(e, 1, 3))
    miss = (r.random((k, cuts)) > .965)[row, seg]
    kn = smooth(F(173, 1.2, 14, 70, ax=.6), 2.5, 3.1); c = c*(1-.55*kn)[..., None]
    nail = np.zeros((N, N))
    for y0 in (9, 22):
        for x0 in (9, L-10): nail = np.maximum(nail, 1-smooth(np.hypot(lx-x0, Y % W-y0), 1.4, 2.8))
    c = mix(c, col(48, 32, 24), nail*.8)
    c = c*(1-.8*gap)[..., None]; c = np.where(miss[..., None], c*.25, c)
    dirt = smooth(F(174, 1.9, 2), .2, 2.2); c = mix(c, col(58, 48, 36), dirt*.5)
    h = np.clip(d, 0, 4)*.7+gi*.8-gap*3
    return c*shade(h, .4)[..., None]

def carpet_red():
    n = F(180, 1.9, 2); g = F(181, .5, 90)
    c = ramp(np.clip(.5+.12*n+.11*g, 0, 1), [(0, (48, 20, 17)), (.5, (84, 36, 30)), (1, (112, 58, 48))])
    P = M; u = (X % P)/P-.5; v = (Y % P)/P-.5     # worn lozenge pattern, 1 m
    a = np.abs(np.abs(u)+np.abs(v)-.40); b2 = np.abs(np.abs(u)+np.abs(v)-.12)
    pat = np.maximum(1-smooth(a, .012, .03), .8*(1-smooth(b2, .02, .04)))
    dg = np.hypot(np.abs(u)-.5, np.abs(v)-.5); pat = np.maximum(pat, .8*(1-smooth(dg, .035, .055)))
    wear = smooth(F(182, 1.9, 2), -.8, 1.4)
    c = mix(c, col(142, 104, 58), pat*(.75-.55*wear))
    c = mix(c, col(92, 74, 56), smooth(F(183, 1.8, 2), .7, 2.2)*.65)
    weave = ((X.astype(int)//2+Y.astype(int)//2) % 2)*.06
    tear = smooth(F(184, 1.7, 5), 2.3, 2.5); c = mix(c, col(48, 43, 37), tear*.9)
    return c*(shade(g*.6+n-tear*4, .4)*(1-weave))[..., None]

def cobble():
    wx, wy = F(190, 1.7, 6, 90)*3, F(191, 1.7, 6, 90)*3
    r = rng(192); rows = 40; cols = 32; pts = []
    for j in range(rows):
        for i in range(cols): pts.append(((i+.5*(j % 2)+r.uniform(-.16, .16))*N/cols, (j+.5+r.uniform(-.13, .13))*N/rows))
    f1, f2, i = worley(N, N, 0, 0, pts=np.array(pts), warp=(wx, wy))
    e = f2-f1; o = r.random(len(pts))[i]; o2 = r.random(len(pts))[i]
    st = smooth(e, 2.5, 6)
    c = ramp(np.clip(.2+.6*o+.1*F(193, 1.2, 20), 0, 1), [(0, (62, 58, 54)), (.6, (102, 95, 86)), (1, (134, 122, 106))])
    c = np.where((o2 > .85)[..., None], c*col(255, 218, 190), c)
    d, dh = dirt_base(194, (34, 29, 22), (56, 48, 35), (76, 68, 46))
    miss = o2 < .03; st = np.where(miss, 0, st)
    moss = smooth(F(195, 1.9, 2), .7, 2); d = mix(d, col(62, 66, 34), moss*.6)
    c = mix(d, c, st); h = np.minimum(e, 13)**.7*2*st+F(196, 1.3, 20)*.9
    return c*shade(h, .42)[..., None]

def water():
    a = F(200, 2.4, 2, 30); b = F(201, 1.9, 6, 120, ax=1.2, ay=.8); s = a*7+b*2.2
    ca = np.abs(F(203, 2.0, 5, 50)); 
    c = ramp(np.clip(.5+.18*F(202, 2.3, 1, 12)+.04*b, 0, 1), [(0, (24, 32, 29)), (.5, (44, 55, 47)), (1, (72, 80, 62))])
    sh = shade(s, .22); sp = np.clip(sh-1.16, 0, 1)
    c = c*(.45+.55*sh)[..., None]+sp[..., None]*col(170, 180, 160)*.5
    scum = smooth(F(204, 1.7, 3), 1.2, 2.2)*smooth(F(205, .8, 30), -1, .5); c = mix(c, col(96, 92, 58), scum*.5)
    return c+((1-smooth(ca, 0, .09))*.05)[..., None]*col(190, 200, 170)

def toxic():
    a = F(210, 2.2, 2, 40); b = F(211, 1.8, 6, 100)
    band = np.sin(a*3+b*.6)
    c = ramp(np.clip(.5+.22*a+.14*band, 0, 1), [(0, (24, 38, 12)), (.45, (50, 72, 22)), (.8, (90, 120, 34)), (1, (150, 174, 66))])
    r = rng(213); h = a*4+b*1.5
    for _ in range(220):
        x, y = r.uniform(0, N, 2); R = 3+11*r.random()**3
        d = np.hypot((X-x+N/2) % N-N/2, (Y-y+N/2) % N-N/2)/R
        h = h+np.where(d < 1, np.sqrt(np.clip(1-d*d, 0, 1))*R*.8, 0)
        c = mix(c, col(150, 188, 60), np.exp(-((d-1)*5)**2)*.6); c = mix(c, col(80, 112, 26), (d < .92)*.35)
    scum = smooth(F(212, 1.7, 3), .9, 1.9); c = mix(c, col(46, 44, 20), scum*.7)
    sh = shade(h, .26)
    return c*(.4+.6*sh)[..., None]+np.clip(sh-1.3, 0, 1)[..., None]*col(210, 230, 150)*.4

IDS = 'dirt grass_dry mud ash sand rubble rock gravel asphalt concrete concrete_cracked tiles_clinic tiles_dark metal_plate metal_grate wood_planks carpet_red cobble water toxic'.split()
if __name__ == '__main__':
    for i in (sys.argv[1:] or IDS):
        c = np.clip(globals()[i](), 0, 1)
        if os.environ.get('AOT_HD', '2') != '2': c = c.reshape(N//2, 2, N//2, 2, 3).mean((1, 3))
        lum = (c@[.3, .59, .11]).mean()
        c = c*np.clip(lum, .27, .44)/lum if not .27 <= lum <= .44 and i not in ('carpet_red', 'toxic', 'water') else c
        for ext in ('.png', '.png.import'):
            try: os.remove(os.path.join(OUT, i+ext))
            except OSError: pass
        Image.fromarray((np.clip(c, 0, 1)*255+.5).astype(np.uint8)).save(os.path.join(OUT, i+'.webp'), 'WEBP', quality=90, method=4)      # 1024 px, lossy: a third of the PNG size
        print(i, round(float(lum), 3), flush=True)
