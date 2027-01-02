#!/usr/bin/env python3
"""The floors of the Weltkauf: polished terrazzo of the arcades, the vinyl of the food hall, the carpet of the departments, the parquet of the show rooms, the mats of the toy department.

    python tools/art_mall_floors.py [name,name]     -> assets/floors/mall_*.webp (2048 px = 8 m, seamless), assets/floors_h/mall_*.webp (512 px)

Afterwards: tools/art_floor_tones.py and an import. Hundred and twenty-four years of feet: every one of them has its worn ways, its stains and its dust."""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_deck_floor import noise, smooth, mix, rgb, N, M, LIGHT, ROOT
Y, X = np.mgrid[0:N, 0:N].astype(np.float32)
def lit(h, k=.55):
    gy, gx = np.gradient(np.pad(h, 1, mode="wrap")); n = np.stack([-gx[1:-1, 1:-1] * k, -gy[1:-1, 1:-1] * k, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); return np.clip(n @ LIGHT, 0, None) / LIGHT[2]
def put(name, c, h, k=.55):
    c = np.clip(c * (.34 + .66 * lit(h, k))[..., None], 0, 1); Image.fromarray((c * 255 + .5).astype(np.uint8)).save(os.path.join(ROOT, "assets/floors/%s.webp" % name), "WEBP", quality=88, method=4)
    hh = np.clip(.5 + .05 * (h - h.mean()) / (h.std() + 1e-6), 0, 1).reshape(512, 4, 512, 4).mean((1, 3)); g = (hh * 255).astype(np.uint8); Image.fromarray(np.stack([g] * 3, -1)).save(os.path.join(ROOT, "assets/floors_h/%s.webp" % name), "WEBP", quality=90)
    print(name, [round(float(v), 3) for v in c.mean((0, 1))])
def shade(col, *ns):
    """a colour with noises of their weights on it"""
    f = 1 + sum(w * n for w, n in ns); return np.stack([np.asarray(col, np.float32)[..., k] * f for k in range(3)], -1)
def wear(c, seed, dirt=(46, 42, 35), k=.5, lo=.7, hi=2.1):
    """dust that lies in big soft clouds, and stains with an edge"""
    a = smooth(noise(seed, 1, 12, 1.4), lo, hi); c = mix(c, rgb(*dirt), a * k); s = noise(seed + 1, 2, 30, 1.5); ring = np.exp(-((s - 1.75) / .10) ** 2); return mix(c, rgb(*[v * .7 for v in dirt]), np.clip(smooth(s, 1.75, 1.95) * .35 + ring * .30, 0, 1) * k * 1.3)
def joints(d, w=2.2): return np.exp(-(d / w) ** 2)
def cracks(seed, sharp=.045, where=None):
    n = noise(seed, 2, 50, 1.5); m = smooth(noise(seed + 1, 1, 6, 1.2), .25, 1.3) if where is None else where; return np.exp(-(n / sharp) ** 2) * m

def terrazzo():
    T = 2 * M; lx, ly = X % T, Y % T; d = np.minimum(np.minimum(lx, T - lx), np.minimum(ly, T - ly)); r = np.random.default_rng(3); tint = r.uniform(.95, 1.05, (4, 4))[(Y // T).astype(int), (X // T).astype(int)]
    c = np.stack([rgb(150, 142, 122)[k] * tint for k in range(3)], -1)
    dia = np.abs(lx - T / 2) + np.abs(ly - T / 2); corner = np.minimum(lx, T - lx) + np.minimum(ly, T - ly)                                       # a dark lozenge at every corner, a green frame round every slab
    frame = smooth(d, 34, 37) * (1 - smooth(d, 84, 87)); c = mix(c, rgb(74, 92, 80) * 1.0, frame * .88); loz = 1 - smooth(corner, 116, 119); c = mix(c, rgb(58, 46, 40), loz * .92)
    for seed, col, t in ((5, (196, 188, 168), 1.25), (6, (70, 62, 54), 1.45), (7, (128, 84, 66), 1.75), (8, (96, 112, 104), 1.8)): c = mix(c, rgb(*col), smooth(noise(seed, 90, 260, .2), t, t + .28) * .72)                                  # the chips in it
    br = joints(d - 36, 1.7) + joints(d - 85, 1.7) + joints(corner - 117, 1.9); c = mix(c, rgb(122, 98, 52), np.clip(br, 0, 1) * .85)         # brass strips
    gap = joints(d, 2.0); c = mix(c, rgb(40, 36, 30), gap * .8); cr = cracks(11); c = mix(c, rgb(34, 30, 26), cr * .75)
    mid = noise(12, 4, 60, 1.2); c = shade(c, (.035, mid), (.05, noise(13, 1, 6))); c = wear(c, 14, (58, 52, 42), .34, .5, 2.4)
    put("mall_terrazzo", c, -gap * 2.2 - cr * 2.4 + br * .5 + noise(15, 100, 700, .4) * .10, .5)
def lino():
    T = M // 2; ix, iy = (X // T).astype(int), (Y // T).astype(int); lx, ly = X % T, Y % T; d = np.minimum(np.minimum(lx, T - lx), np.minimum(ly, T - ly)); r = np.random.default_rng(9); q = (ix + iy) % 2
    c = np.where(q[..., None] == 0, rgb(146, 140, 120), rgb(92, 112, 98)) * r.uniform(.93, 1.07, (16, 16))[iy, ix][..., None]; c = np.where((r.random((16, 16)) < .05)[iy, ix][..., None], rgb(112, 104, 88), c)        # some were replaced, once
    c = shade(c, (.06, noise(21, 30, 400, .7, .4, 1.6)), (.05, noise(22, 1, 8))); lost = (r.random((16, 16)) < .045)[iy, ix] & (d > 1.5 + 2.2 * noise(23, 20, 120, 1)); c = np.where(lost[..., None], shade(rgb(70, 62, 50) * np.ones_like(c), (.14, noise(24, 20, 300, .6))), c)   # the glue shows where one is gone
    gap = joints(d, 1.6); c = mix(c, rgb(44, 40, 33), gap * .7); way = smooth(noise(25, 1, 5, 1.1, 1, 2.5), .2, 1.6); c = mix(c, rgb(104, 96, 80), way * .35); sc = smooth(noise(26, 6, 260, .9, .2, 4.0), 2.2, 3.0); c = mix(c, rgb(36, 33, 28), sc * .5)     # the black strokes of trolley wheels
    c = wear(c, 27, (54, 46, 34), .42, .5, 2.3); put("mall_lino", c, -gap * 1.8 - lost * 1.6 + noise(28, 60, 500, .5) * .18, .5)
def carpet():
    c = rgb(62, 70, 82) * np.ones((N, N, 3), np.float32); T = M; lx, ly = (X % T) - T / 2, (Y % T) - T / 2; k = ((X // T) + (Y // T)) % 2; q = np.maximum(np.abs(lx), np.abs(ly)); a = np.abs(lx) + np.abs(ly)
    ring = ((a < 84) & (a > 66)) | (a < 26); sq = (q > 104) & (q < 114); wob = .18 * noise(31, 200, 900, .2)                                          # woven squares and rings, as everything had in 2070
    c = mix(c, rgb(136, 96, 52), np.clip(ring * (k == 0) * .72 + wob * ring, 0, 1)); c = mix(c, rgb(112, 54, 44), np.clip(ring * (k == 1) * .72, 0, 1)); c = mix(c, rgb(40, 46, 56), sq * .6)
    weave = np.sin(X * 2 * np.pi / 8) * np.sin(Y * 2 * np.pi / 8); pile = noise(32, 250, 1000, .1); c = shade(c, (.10, pile), (.05, weave), (.05, noise(33, 1, 8)))
    way = smooth(noise(34, 1, 5, 1.1, 2.2, 1), .1, 1.5); c = mix(c, rgb(84, 80, 74), way * .55); hole = smooth(noise(35, 4, 60, 1.3), 2.15, 2.4); c = mix(c, shade(rgb(92, 82, 64) * np.ones_like(c), (.16, noise(36, 60, 500, .4))), hole * .9); c = wear(c, 37, (44, 38, 30), .36, .6, 2.4)
    put("mall_carpet", c, pile * .55 + weave * .5 - hole * 2.2 - way * .4, .55)
def parquet():
    """herring-bone: staves of half a metre by an eighth"""
    w = M // 8; n = 4; u, v = (X + Y) / np.sqrt(2), (X - Y) / np.sqrt(2)                                # laid along the edges would show the game's raster; but diagonal staves do not close over the tile, so it lies square
    i, j = np.floor(X / w).astype(int), np.floor(Y / w).astype(int); s = (i - j) % (2 * n); hor = s < n; bx = np.where(hor, i - s, i); by = np.where(hor, j, j - (2 * n - 1 - s)); bx %= N // w; by %= N // w
    lx = np.where(hor, X - (i - s) * w, X - i * w); ly = np.where(hor, Y - j * w, Y - (j - (2 * n - 1 - s)) * w); L = n * w; a, b = np.where(hor, lx, ly), np.where(hor, ly, lx); d = np.minimum(np.minimum(a, L - a), np.minimum(b, w - b))
    r = np.random.default_rng(41); t = r.uniform(.80, 1.18, (N // w, N // w, 2)); o = t[by, bx, hor.astype(int)]; gx, gy = noise(42, 20, 600, .8, .12, 3.2), noise(42, 20, 600, .8, .12, 3.2).T; g = np.where(hor, gx, gy)
    c = shade(rgb(112, 76, 46) * np.ones((N, N, 3), np.float32) * o[..., None], (.10, g), (.05, noise(43, 1, 9))); gap = joints(d, 1.5); c = mix(c, rgb(30, 20, 13), gap * .85); dull = smooth(noise(44, 1, 7, 1.2), .0, 1.6); c = mix(c, rgb(104, 88, 68), dull * .42)
    gone = (r.random((N // w, N // w, 2)) < .012)[by, bx, hor.astype(int)]; c = np.where(gone[..., None], shade(rgb(40, 33, 26) * np.ones_like(c), (.15, noise(45, 30, 300, .6))), c); c = wear(c, 46, (40, 32, 24), .36, .6, 2.4); put("mall_parquet", c, -gap * 2.2 - gone * 2.5 + g * .22 + (o - 1) * 2.0, .5)
def play():
    """foam mats that hook into each other like a jigsaw"""
    T = M; r = np.random.default_rng(51); cols = np.array([rgb(138, 54, 44), rgb(150, 116, 50), rgb(56, 90, 116), rgb(74, 108, 66)]); ids = np.array([[(x + 2 * y + (x * y) % 3) % 4 for x in range(8)] for y in range(8)])
    tooth = lambda s: 11 * np.sign(np.sin(s * 2 * np.pi / (T / 4))) * smooth(np.abs(np.sin(s * 2 * np.pi / (T / 4))), .12, .4); xs, ys = (X + tooth(Y)) % N, (Y + tooth(X)) % N; ix, iy = (xs // T).astype(int), (ys // T).astype(int); d = np.minimum(np.minimum(xs % T, T - xs % T), np.minimum(ys % T, T - ys % T))
    c = cols[ids[iy, ix]] * r.uniform(.9, 1.1, (8, 8))[iy, ix][..., None]; gone = (r.random((8, 8)) < .08)[iy, ix]; c = np.where(gone[..., None], rgb(84, 78, 66), c); c = shade(c, (.05, noise(52, 120, 900, .3)), (.07, noise(53, 1, 9))); dot = np.sin(X * 2 * np.pi / 16) * np.sin(Y * 2 * np.pi / 16); gap = joints(d, 2.0); c = mix(c, rgb(34, 30, 26), gap * .75)
    pale = smooth(noise(54, 1, 10, 1.3), .2, 1.8); c = mix(c, rgb(128, 118, 100), pale * .40); c = wear(c, 55, (48, 42, 34), .45, .5, 2.3); put("mall_play", c, -gap * 2.6 + dot * .35 * ~gone - gone * 3 + noise(56, 8, 60) * .5, .5)
ALL = {f.__name__: f for f in (terrazzo, lino, carpet, parquet, play)}
if __name__ == "__main__":
    for n in (sys.argv[1].split(",") if len(sys.argv) > 1 else ALL): ALL[n]()
