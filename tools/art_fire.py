#!/usr/bin/env python3
"""Animated fire for scripts/world/ext/fire.gd: flames, a spark, a puff of smoke.

    python tools/art_fire.py            writes assets/fx/flame.webp, flame_low.webp, ember.png, smoke.webp
                                        and their entries in assets/fx/manifest.json, and the pictures of the
                                        burning and the cold campfire for the dialogue window (assets/portraits)

flame.webp      a standing flame, 24 frames that loop, 8 by 3; one frame is 96 x 144 pixels at two pixels per logical
                pixel, the foot of the flame in the middle of the lower edge (a campfire, a barrel, a burning figure)
flame_low.webp  the same fire lower and wider, for ground that burns after a fire bottle
ember.png       a spark, drawn additively by the particles
smoke.webp      a soft puff, four variants side by side

The flame is no painting but a small simulation: hot gas in a flat box, fed by a few burning places on the ground, driven
upward by its own heat, cooling as it rises, with the eddies kept alive (vorticity confinement). The loop closes because
the first frames are faded out of what follows the last one. Colours follow the temperature. The picture is stored
premultiplied (the light it gives and how much it covers are independent), so it glows over dark ground and still
stands out by day: draw it with BLEND_MODE_PREMULT_ALPHA.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter, map_coordinates

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "fx")
N = 24                      # frames
FW, FH = 96, 144            # one frame
COLS = 8

def tile_noise(rng, n, octaves):
    """Tileable value noise n x n: a sum of smooth random grids whose cell counts divide n."""
    out = np.zeros((n, n), np.float32)
    amp = 1.0; tot = 0.0
    for cells in octaves:
        g = rng.random((cells, cells)).astype(np.float32)
        idx = np.arange(n) * cells / n
        i0 = np.floor(idx).astype(int); f = idx - i0; f = f * f * (3 - 2 * f); i1 = (i0 + 1) % cells
        a = g[i0][:, i0]; b = g[i0][:, i1]; c = g[i1][:, i0]; d = g[i1][:, i1]
        fy = f[:, None]; fx = f[None, :]
        out += amp * ((a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy)
        tot += amp; amp *= 0.55
    return out / tot

W, H = 128, 208             # cells of the box; row 0 is the ground

def burn(seed, sources, cool, buoy, conf, draft, top, sub, warm=140, over=8):
    """N temperature fields. sources: [x from the middle, half width, half height, heat]; cool: loss a step; buoy: lift;
    conf: how much the eddies are kept alive; draft: steady rise of the air; top: height from which it cools quickly;
    sub: steps a frame."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    u = np.zeros((H, W)); v = np.zeros((H, W)); T = np.zeros((H, W))
    KX, KY = np.meshgrid(np.fft.fftfreq(W) * 2 * np.pi, np.fft.fftfreq(H) * 2 * np.pi)
    K2 = KX ** 2 + KY ** 2; K2[0, 0] = 1
    ph = rng.random((len(sources), 3)) * 2 * np.pi
    carry = lambda q, au, av: map_coordinates(q, [yy - av, xx - au], order=1, mode="grid-wrap")
    out = []
    for s in range(warm + (N + over) * sub):
        S = np.zeros((H, W))
        for i, (sx, sw, sh, am) in enumerate(sources):
            f = 0.72 + 0.28 * np.sin(s * 0.19 + ph[i, 0]) + 0.22 * np.sin(s * 0.43 + ph[i, 1])
            cx = W / 2 + sx + 2.2 * np.sin(s * 0.11 + ph[i, 2])
            S = np.maximum(S, am * np.clip(f, 0.15, 1.2) * np.exp(-((xx - cx) / sw) ** 2 - ((yy - 9) / sh) ** 2))
        S *= 0.75 + gaussian_filter(rng.standard_normal((H, W)), 2.0, mode="wrap")
        S = np.clip(S, 0, 1.15)
        T = np.maximum(T, S)
        v = np.maximum(v, np.clip(S, 0, 1) * draft * 1.2) + buoy * T
        w = np.gradient(v, axis=1) - np.gradient(u, axis=0)
        gy, gx = np.gradient(np.abs(w)); n = np.hypot(gx, gy) + 1e-5
        u += conf * gy / n * w + 0.3 * gaussian_filter(rng.standard_normal((H, W)), 6, mode="wrap") * np.clip(T, 0, 1)
        v -= conf * gx / n * w
        damp = np.where(yy > H - 24, 0.8, np.where(yy < 4, 0.6, 0.992))
        U = np.fft.fft2(u * damp); V = np.fft.fft2(v * damp); D = (KX * U + KY * V) / K2
        u = np.real(np.fft.ifft2(U - KX * D)); v = np.real(np.fft.ifft2(V - KY * D))      # gas neither piles up nor vanishes
        vb = v + draft
        u, v, T = carry(u, u, vb), carry(v, u, vb), carry(T, u, vb)
        T = np.clip(T - cool * (0.35 + 0.65 * (1 - np.clip(T, 0, 1))) * (0.6 + 1.6 * (yy / top) ** 2), 0, 1.2)
        T[H - 20:] *= 0.8; T[:3] = 0
        if s >= warm and (s - warm) % sub == 0: out.append(T.copy())
    for i in range(over):
        k = (i + 0.5) / over; k = k * k * (3 - 2 * k)
        out[i] = out[i] * k + out[N + i] * (1 - k)
    return out[:N]

RAMP = [(0.0, (0.0, 0.0, 0.0)), (0.12, (0.22, 0.03, 0.0)), (0.30, (0.72, 0.15, 0.01)), (0.50, (1.0, 0.40, 0.05)),
        (0.72, (1.0, 0.68, 0.17)), (0.92, (1.0, 0.88, 0.46)), (1.2, (1.0, 0.97, 0.78))]

def flames(fields, cells):
    """The temperature fields as pictures of FW x FH: `cells` is how many cells the frame is wide."""
    out = []
    xs = [a for a, _ in RAMP]
    x0 = (W - cells) // 2; ch = int(round(cells * FH / FW))
    side = np.clip(np.minimum(np.arange(cells), np.arange(cells)[::-1]) / 5.0, 0, 1)[None, :]
    foot = np.clip((np.arange(ch) - 2) / 8.0, 0, 1)[:, None] ** 0.7           # it comes out of the wood, not off a line
    for T in fields:
        t = (np.clip(T, 0, 1.2)[:ch, x0:x0 + cells] * side * foot)[::-1]
        px = np.dstack([np.interp(t, xs, [c[k] for _, c in RAMP]) for k in range(3)] + [np.clip(t / 0.5, 0, 1) ** 1.2 * 0.62])
        im = [np.asarray(Image.fromarray(px[..., k].astype(np.float32)).resize((FW, FH), Image.LANCZOS)) for k in range(4)]
        out.append(Image.fromarray((np.clip(np.dstack(im), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA"))
    return out

def sheet(frames, path):
    rows = (len(frames) + COLS - 1) // COLS
    sh = Image.new("RGBA", (COLS * FW, rows * FH), (0, 0, 0, 0))
    for i, fr in enumerate(frames): sh.paste(fr, ((i % COLS) * FW, (i // COLS) * FH))
    sh.save(path, lossless=True, exact=True, method=6)
    return sh

def ember(path):
    n = 16
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    d = np.hypot(xx - n / 2 + 0.5, yy - n / 2 + 0.5) / (n / 2)
    a = np.clip(1 - d, 0, 1) ** 1.6
    px = np.dstack([np.full_like(a, 1.0), 0.55 + 0.4 * a, 0.15 + 0.5 * a ** 2, a])
    Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8), "RGBA").save(path)

def smoke(path):
    rng = np.random.default_rng(77)
    n = 64
    out = Image.new("RGBA", (n * 4, n), (0, 0, 0, 0))
    for k in range(4):
        nz = tile_noise(rng, n, (4, 8, 16))
        yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
        d = np.hypot(xx - n / 2 + 0.5, yy - n / 2 + 0.5) / (n / 2)
        a = np.clip(1 - d ** 1.4, 0, 1) * np.clip(0.35 + nz * 1.1, 0, 1)
        a = np.clip(a, 0, 1) ** 1.3 * 0.85
        g = 0.42 + 0.3 * nz
        px = np.dstack([g, g * 0.98, g * 0.95, a])
        out.paste(Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8), "RGBA"), (k * n, 0))
    out.save(path, lossless=True, method=6)

def portrait(prop, flame, path):
    """The green picture of a fire for the dialogue window, like the faces of tools/art_tripo_portraits.py."""
    n = 192
    base = Image.open(os.path.join(ROOT, "assets", "props", prop + ".png")).convert("RGBA")
    k = 1.45; base = base.resize((int(base.width * k), int(base.height * k)), Image.LANCZOS)
    b = np.asarray(base).astype(np.float32) / 255
    v = np.zeros((n, n), np.float32)
    x0 = (n - b.shape[1]) // 2; y0 = n - b.shape[0] - 6
    ys = slice(max(0, y0), min(n, y0 + b.shape[0])); xs = slice(max(0, x0), min(n, x0 + b.shape[1]))
    c = b[ys.start - y0:ys.stop - y0, xs.start - x0:xs.stop - x0]
    lum = c[..., :3] @ np.array([0.3, 0.55, 0.15], np.float32)
    v[ys, xs] = np.clip(lum * 1.5, 0, 0.75) * c[..., 3]
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    if flame is not None:
        glow = np.exp(-((xx - n / 2) / 70) ** 2 - ((yy - 128) / 52) ** 2)
        v = v * (0.7 + 0.8 * glow) + glow * 0.07
        f = np.asarray(flame.resize((int(FW * 1.05), int(FH * 0.98)), Image.LANCZOS)).astype(np.float32) / 255
        fl = np.zeros((n, n), np.float32); h, w_ = f.shape[:2]; fx = (n - w_) // 2; fy = 139 - h
        g = f[max(0, -fy):, :, :3] @ np.array([0.45, 0.45, 0.1], np.float32)
        fl[max(0, fy):max(0, fy) + g.shape[0], fx:fx + w_] = g
        v = np.maximum(v, np.clip(fl * 1.25, 0, 1))
    vig = np.clip(1.2 - np.hypot(xx - n / 2, yy - n / 2) / (n * 0.75), 0, 1)
    v = np.clip(v * np.where(yy % 2 == 0, 1.0, 0.80) * (0.75 + 0.25 * vig), 0, 1)
    lo = np.array([0.008, 0.045, 0.022]); hi = np.array([0.34, 1.0, 0.54])
    rgb = lo + (hi - lo) * v[..., None] ** 1.05 + np.clip(v[..., None] - 0.82, 0, 1) * np.array([1.6, 0.0, 1.2])
    out = Image.fromarray((np.clip(rgb, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB")
    soft = np.asarray(out.filter(ImageFilter.GaussianBlur(2.2))) * 0.6
    out = Image.blend(out, Image.fromarray(np.maximum(np.asarray(out), soft.astype(np.uint8))), 0.6)
    out.convert("RGBA").save(path)

def main():
    os.makedirs(OUT, exist_ok=True)
    tall = flames(burn(8, [(-19, 9, 5, 0.85), (-6, 13, 7, 1.05), (9, 12, 7, 1.05), (21, 8, 5, 0.85)], 0.014, 0.13, 0.16, 0.3, 95.0, 2), 76)
    sheet(tall, os.path.join(OUT, "flame.webp"))
    sheet(flames(burn(8, [(-30, 9, 4, 0.9), (-15, 11, 6, 1.0), (1, 11, 6, 1.05), (16, 11, 6, 1.0), (31, 9, 4, 0.85)], 0.020, 0.11, 0.20, 0.3, 80.0, 2), 94), os.path.join(OUT, "flame_low.webp"))
    ember(os.path.join(OUT, "ember.png"))
    smoke(os.path.join(OUT, "smoke.webp"))
    por = os.path.join(ROOT, "assets", "portraits")
    portrait("campfire", tall[1], os.path.join(por, "campfire.png"))
    portrait("campfire_out", None, os.path.join(por, "campfire_out.png"))
    man = {"flame": {"frame": [FW, FH], "frames": N, "cols": COLS, "s": 2, "foot": [FW // 2, FH - 9]},
           "flame_low": {"frame": [FW, FH], "frames": N, "cols": COLS, "s": 2, "foot": [FW // 2, FH - 9]},
           "ember": {"size": [16, 16]}, "smoke": {"frame": [64, 64], "frames": 4, "cols": 4}}
    with open(os.path.join(OUT, "manifest.json"), "w") as fh: json.dump(man, fh, indent=1); fh.write("\n")
    print("wrote flame.webp, flame_low.webp, ember.png, smoke.webp and manifest.json to assets/fx")

if __name__ == "__main__":
    sys.exit(main())
