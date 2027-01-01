#!/usr/bin/env python3
"""The steel deck of a ship or a rig: plates welded edge to edge, old grip paint, rust along the seams, lashing eyes.

    python tools/art_deck_floor.py      -> assets/floors/deck_steel.webp (2048 px = 8 m, seamless), assets/floors_h/deck_steel.webp (512 px)

Afterwards: tools/art_floor_tones.py and an import."""
import os, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 2048; M = N // 8
LIGHT = np.array([-0.64, 0.27, 0.72]); LIGHT /= np.linalg.norm(LIGHT)
fy, fx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.rfftfreq(N) * N, indexing="ij"); FR = np.hypot(fx, fy)

def noise(seed, lo, hi, beta=1.4, ax=1.0, ay=1.0):
    """periodic noise, mean 0, deviation 1, waves lo..hi to the tile"""
    r = np.random.default_rng(seed); q = np.hypot(fx * ax, fy * ay); amp = np.where((q >= lo) & (q <= hi), np.maximum(q, 1) ** -beta, 0)
    a = np.fft.irfft2(amp * np.exp(2j * np.pi * r.random(amp.shape)), s=(N, N)); return ((a - a.mean()) / a.std()).astype(np.float32)
def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a * (1 - t[..., None]) + np.asarray(b, np.float32) * t[..., None]
def rgb(*c): return np.array(c, np.float32) / 255

def main():
    Y, X = np.mgrid[0:N, 0:N].astype(np.float32); r = np.random.default_rng(8)
    wob = noise(1, 2, 9, 1.2) * 1.2
    PW, PH = 4 * M, 2 * M                                # a plate is four metres by two, every other row half a plate on
    row = (Y // PH).astype(int); xs = (X + (row % 2) * (PW // 2)) % N; lx, ly = xs % PW, Y % PH; col = (xs // PW).astype(int)
    d = np.minimum(np.minimum(lx, PW - lx), np.minimum(ly, PH - ly)) + wob          # px to the seam
    tint = r.uniform(.93, 1.07, (4, 2))[row, col]; warm = r.uniform(-.02, .02, (4, 2))[row, col]
    big, mid, fine = noise(2, 1, 6), noise(3, 5, 60, 1.2), noise(4, 120, 900, .3)
    c = np.stack([rgb(88, 91, 86)[k] * (1 + .07 * big + .05 * mid + .07 * fine) * tint for k in range(3)], -1); c[..., 0] += warm
    worn = smooth(noise(5, 2, 40, 1.15) + .5 * big + .35 * np.exp(-d / 40), 1.0, 1.9)          # where boots and boxes have been: bare steel
    steel = np.stack([rgb(112, 112, 106)[k] * (1 + .10 * noise(6, 30, 700, .7, .25, 2.2)) for k in range(3)], -1); c = mix(c, steel, worn * .55)
    rust = smooth(noise(7, 3, 120, 1.25) + 1.25 * np.exp(-np.maximum(d, 0) / 15) + .4 * worn, 1.35, 2.5)          # it starts at the seams
    rc = np.stack([(rgb(92, 58, 38)[k] * (1 + .22 * noise(9, 20, 500, .8))) for k in range(3)], -1); c = mix(c, rc, rust * .62)
    stain = smooth(noise(10, 1, 14, 1.5), .9, 2.2); c = mix(c, rgb(38, 36, 32), stain * .34)           # oil
    drip = smooth(noise(11, 2, 200, 1.0, .35, 3.0), 1.5, 2.8); c = mix(c, rgb(104, 66, 42), drip * .22)
    bead = np.exp(-(d / 4.2) ** 2); ripple = .5 + .5 * np.sin((X + Y) * 2 * np.pi / 16); h = bead * (2.6 + 1.0 * ripple) + fine * .30 + mid * .5 - rust * .9 + big * 1.5
    c = mix(c, rgb(60, 52, 44), np.exp(-(np.abs(d) / 9) ** 2) * .5)
    for j in range(4):                                   # lashing eyes, one to a plate: a pot sunk into it, with a bar across
        for i in range(2):
            cx = (i * PW + PW / 2 - (j % 2) * (PW // 2)) % N; cy = j * PH + PH / 2; dx, dy = (X - cx + N / 2) % N - N / 2, (Y - cy + N / 2) % N - N / 2; q = np.hypot(dx, dy); R = 21.0
            pot = 1 - smooth(q, R - 2, R + 1); c = mix(c, rgb(30, 27, 24), pot * .86); h = h - pot * 7 + np.exp(-((q - R - 3) / 2.5) ** 2) * 2.2; bar = pot * (1 - smooth(np.abs(dx * .7 + dy * .7), 2.6, 4.4)); c = mix(c, rgb(104, 82, 62), bar); h = h + bar * 7
    gy, gx = np.gradient(np.pad(h, 1, mode="wrap")); gx, gy = gx[1:-1, 1:-1] * .55, gy[1:-1, 1:-1] * .55
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); s = np.clip(n @ LIGHT, 0, None) / LIGHT[2]
    c = np.clip(c * (.34 + .66 * s)[..., None], 0, 1)
    Image.fromarray((c * 255 + .5).astype(np.uint8)).save(os.path.join(ROOT, "assets/floors/deck_steel.webp"), "WEBP", quality=88, method=4)
    hh = np.clip(.5 + .06 * (bead * 3 + mid * .6 - rust), 0, 1); hh = hh.reshape(512, 4, 512, 4).mean((1, 3)); g = (hh * 255).astype(np.uint8); Image.fromarray(np.stack([g] * 3, -1)).save(os.path.join(ROOT, "assets/floors_h/deck_steel.webp"), "WEBP", quality=90)
    print("deck_steel", [round(float(v), 3) for v in c.mean((0, 1))])
if __name__ == "__main__": main()
