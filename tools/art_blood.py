#!/usr/bin/env python3
"""Stains for hits and deaths: assets/fx/blood.png, an atlas of 8 x 4 cells seen from straight above.

    ~/tools/venv/bin/python tools/art_blood.py [--size 320] [--sheet preview.png]

The colour is not in the picture (shaders/blood.gdshader takes it from the kind of creature): R = how thick it lies,
G, B = which way its surface leans (for the shine of what is wet), A = the field the outline is cut from. In the pools the field
falls from the middle outwards, so raising the cut makes the same pool smaller: that is how it grows.

cells   0-3  spray, light      4-7  spray, heavy (both start at the left edge and fly to the right)
        8-11 burst to all sides             12-15 a few drops near each other
        16-21 pools            22 a smear   23 the sole of a boot (toe to the right)
        24-27 single round drops            28-31 single drops that came in from the left
"""
import argparse
import math
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SS = 2


def blank(n):
    return np.zeros((n, n), np.float32)


def drop(m, x, y, r, stretch=1.0, ang=0.0, tail=0.0):
    """Adds a drop (cell units 0..1): an ellipse, with a tail that thins out behind it (against ang)."""
    n = m.shape[0]
    R = r * (max(stretch, 1.0) + tail * 2.2) + 2.0 / n
    x0, x1 = max(0, int((x - R) * n)), min(n, int((x + R) * n) + 2)
    y0, y1 = max(0, int((y - R) * n)), min(n, int((y + R) * n) + 2)
    if x1 <= x0 or y1 <= y0:
        return
    yy, xx = np.mgrid[y0:y1, x0:x1]
    dx, dy = xx / n - x, yy / n - y
    c, s = math.cos(ang), math.sin(ang)
    u, v = dx * c + dy * s, -dx * s + dy * c
    b = np.sqrt((u / stretch) ** 2 + v ** 2) / r
    k = np.clip(1.15 - b, 0, 1)
    if tail > 0:
        L = r * stretch + r * tail * 2.0
        w = r * 0.55 * np.clip(1 + u / L, 0, 1)                 # the tail points back to where it came from
        t = np.where((u < 0) & (u > -L), np.clip(1.15 - np.abs(v) / np.maximum(w, 1e-5), 0, 1), 0)
        k = np.maximum(k, t)
    m[y0:y1, x0:x1] = np.maximum(m[y0:y1, x0:x1], k.astype(np.float32))


def rag(rng, n, scale):
    """Soft noise, about -1..1."""
    g = rng.standard_normal((n, n)).astype(np.float32)
    g = nd.gaussian_filter(g, scale * n, mode="wrap")
    return g / (np.abs(g).max() + 1e-6)


def blob(m, rng, x, y, r, rough=0.35, sx=1.0):
    n = m.shape[0]
    yy, xx = np.mgrid[0:n, 0:n] / n
    a = np.arctan2(yy - y, (xx - x) / sx)
    d = np.hypot((xx - x) / sx, yy - y)
    R = np.full_like(a, r, dtype=np.float64)
    for k in range(2, 9):
        R += r * rough / k * rng.uniform(0.3, 1.0) * np.sin(k * a + rng.uniform(0, 6.283))
    np.maximum(m, np.clip((R - d) / (0.012 * 1.6) + 0.5, 0, 1), out=m)


def merge(m, soft):
    """Drops that touch run together."""
    n = m.shape[0]
    g = nd.gaussian_filter((m > 0.15).astype(np.float32), soft * n)
    return np.maximum((m > 0.15), g > 0.5)


def cell_from_mask(mask, round_px):
    """Thickness, lean and field of everything the mask covers."""
    n = mask.shape[0]
    d = nd.distance_transform_edt(mask)
    h = 1 - np.exp(-d / round_px)
    h = nd.gaussian_filter(h, 1.2 * SS)
    out = nd.distance_transform_edt(~mask)
    field = np.clip(0.5 + (d - out) / (5.0 * SS), 0, 1)
    return h, field


def spray(rng, n, heavy):
    m = blank(n)
    count = 120 if heavy else 42
    spread = 0.27 if heavy else 0.17
    for _ in range(count):
        a = rng.normal(0, spread)
        t = rng.beta(1.3, 2.0 if heavy else 1.7)
        x, y = 0.06 + t * 0.88 * math.cos(a), 0.5 + (0.03 + t * 0.88) * math.sin(a)
        r = (0.0105 if heavy else 0.0085) * rng.lognormal(0, 0.55) * (1.25 - 0.75 * t)
        drop(m, x, y, min(r, 0.034), 1.2 + 2.4 * t * rng.uniform(0.5, 1.2), a, rng.uniform(0, 3.0) * t)
    for _ in range(420 if heavy else 210):                           # the fine rain between them
        a = rng.normal(0, spread * 1.25)
        t = rng.beta(1.5, 1.6)
        drop(m, 0.05 + t * 0.90 * math.cos(a), 0.5 + (0.02 + t * 0.90) * math.sin(a), 0.0031 * rng.lognormal(0, 0.35), 1.2 + 1.6 * t, a)
    for _ in range(7 if heavy else 2):                               # threads: a string of fluid that broke up
        a = rng.normal(0, spread * 0.8)
        x, y = 0.08, 0.5
        t0, ln = rng.uniform(0.0, 0.35), rng.uniform(0.12, 0.38)
        for q in np.linspace(0, 1, 26):
            tt = t0 + ln * q
            wob = 0.010 * math.sin(q * 9 + a * 40)
            drop(m, x + tt * math.cos(a), y + tt * math.sin(a) + wob, 0.0075 * (1.35 - q) * rng.uniform(0.7, 1.25), 1.5, a)
    if heavy:
        blob(m, rng, 0.19, 0.5, 0.062, 0.6, 1.5)
        for _ in range(5):
            blob(m, rng, 0.14 + rng.uniform(0, 0.25), 0.5 + rng.normal(0, 0.05), rng.uniform(0.016, 0.034), 0.6, 1.4)
    return merge(m, 0.0035), 5.5 * SS


def burst(rng, n):
    m = blank(n)
    for _ in range(110):
        a = rng.uniform(0, 6.283)
        t = abs(rng.normal(0, 0.42))
        if t > 1:
            continue
        r = 0.0105 * rng.lognormal(0, 0.55) * (1.2 - 0.7 * t)
        drop(m, 0.5 + 0.46 * t * math.cos(a), 0.5 + 0.46 * t * math.sin(a), min(r, 0.034), 1.1 + 2.0 * t, a, rng.uniform(0, 2.4) * t)
    for _ in range(300):
        a = rng.uniform(0, 6.283)
        t = min(1.0, abs(rng.normal(0, 0.5)))
        drop(m, 0.5 + 0.46 * t * math.cos(a), 0.5 + 0.46 * t * math.sin(a), 0.0031 * rng.lognormal(0, 0.35), 1.1 + 1.6 * t, a)
    for _ in range(4):
        blob(m, rng, 0.5 + rng.normal(0, 0.035), 0.5 + rng.normal(0, 0.035), rng.uniform(0.022, 0.05), 0.6)
    return merge(m, 0.004), 6.0 * SS


def drips(rng, n):
    m = blank(n)
    for _ in range(int(rng.integers(5, 10))):
        x, y = 0.5 + rng.normal(0, 0.17), 0.5 + rng.normal(0, 0.17)
        r = rng.uniform(0.020, 0.052)
        drop(m, x, y, r, rng.uniform(1.0, 1.25), rng.uniform(0, 6.28))
        for _ in range(int(rng.integers(0, 6))):                     # the crown of small ones round a drop that fell
            a = rng.uniform(0, 6.28)
            drop(m, x + math.cos(a) * r * 1.6, y + math.sin(a) * r * 1.6, r * rng.uniform(0.10, 0.24), 1.5, a)
    return merge(m, 0.003), 5.0 * SS


def single(rng, n, fast):
    m = blank(n)
    if fast:
        drop(m, 0.60, 0.5, 0.15, rng.uniform(1.4, 1.9), 0.0, rng.uniform(1.0, 1.7))
        for _ in range(int(rng.integers(2, 5))):
            drop(m, rng.uniform(0.84, 0.95), 0.5 + rng.normal(0, 0.07), rng.uniform(0.015, 0.04), 1.8, 0)
    else:
        blob(m, rng, 0.5, 0.5, 0.25, 0.10)
        for _ in range(int(rng.integers(7, 15))):
            a = rng.uniform(0, 6.28)
            q = rng.uniform(0.29, 0.42)
            drop(m, 0.5 + math.cos(a) * q, 0.5 + math.sin(a) * q, rng.uniform(0.014, 0.036), 1.6, a, rng.uniform(0, 1.0))
    return merge(m, 0.004), 12.0 * SS


def pool(rng, n):
    """A field that falls from the middle outwards in fingers and bays; its outline at any height is a pool."""
    yy, xx = np.mgrid[0:n, 0:n] / n - 0.5
    ang = rng.uniform(0, 6.283)
    c, s = math.cos(ang), math.sin(ang)
    u, v = xx * c + yy * s, (-xx * s + yy * c) * rng.uniform(1.10, 1.45)
    d = np.hypot(u, v) / 0.45
    w = 0.42 * rag(rng, n, 0.095) + 0.13 * rag(rng, n, 0.032) + 0.035 * rag(rng, n, 0.013)
    f = 1 - d + w * np.clip(d * 1.6, 0.25, 1)
    f = np.clip(f, 0, 1) * np.clip((0.485 - np.maximum(np.abs(xx), np.abs(yy))) / 0.06, 0, 1)
    lab, k = nd.label(f > 0.08)                                       # one pool, no islands
    if k > 1:
        f = np.where(lab == lab[n // 2, n // 2], f, 0)
    edge = nd.distance_transform_edt(f > 0.08)
    h = 1 - np.exp(-edge / (11.0 * SS))
    h = nd.gaussian_filter(h, 1.5 * SS) + 0.03 * rag(rng, n, 0.02)
    return np.clip(h, 0, 1), f.astype(np.float32)


def smear(rng, n):
    m = blank(n)
    for i in range(46):
        y = 0.5 + rng.normal(0, 0.075)
        x0, ln = rng.uniform(0.08, 0.30), rng.uniform(0.25, 0.62)
        for q in np.linspace(0, 1, 40):
            if rng.random() < q * 0.75:
                continue
            drop(m, x0 + ln * q, y + 0.03 * math.sin(q * 3 + i), 0.0065 * (1.2 - 0.6 * q), 2.6, 0)
    blob(m, rng, 0.2, 0.5, 0.075, 0.5, 1.3)
    return merge(m, 0.003), 7.0 * SS


def boot(rng, n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    u, v = xx - 0.5, yy - 0.5
    sole = np.hypot((u - 0.13) / 0.235, (v + 0.012) / 0.125) < 1
    heel = np.hypot((u + 0.27) / 0.115, v / 0.095) < 1
    tread = (np.sin(u * 150 + np.abs(v) * 60) > -0.35)
    wear = rag(rng, n, 0.03) > -0.22
    return ((sole | heel) & tread & wear), 3.5 * SS


def bodies():
    """assets/fx/bodies.json: where the middle of a dead body lies, metres from its feet, for all eight ways it can face."""
    import json
    base = os.path.join(ROOT, "assets/chars")
    man = json.load(open(os.path.join(base, "manifest.json")))
    out = {}
    for k, e in sorted(man.items()):
        p = os.path.join(base, k + ".webp")
        if not e.get("tripo") or e.get("layer", "body") != "body" or not os.path.exists(p):
            continue
        f, sc = int(e["frame"]), int(e.get("s", 1))
        im = Image.open(p)
        if im.height != f * sc * 8 or im.width < 26 * f * sc:
            continue
        a = np.asarray(im.getchannel("A").crop((25 * f * sc, 0, 26 * f * sc, f * sc * 8)), np.float32)
        row = []
        for i in range(8):
            q = a[i * f * sc:(i + 1) * f * sc] > 100
            if not q.any():
                row.append([0, 0])
                continue
            yy, xx = np.nonzero(q)
            dx, dy = xx.mean() / sc - e["anchor"][0], yy.mean() / sc - e["anchor"][1] + 8      # it lies a hand above the ground
            row.append([round((dx / 48 + dy / 24) / 2, 2), round((dy / 24 - dx / 48) / 2, 2)])
        out[k] = row
    with open(os.path.join(ROOT, "assets/fx/bodies.json"), "w") as fo:
        fo.write("{\n" + ",\n".join('"%s": %s' % (k, json.dumps(v)) for k, v in out.items()) + "\n}\n")
    print("bodies", len(out))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--size", type=int, default=320)
    ap.add_argument("--out", default=os.path.join(ROOT, "assets/fx/blood.png"))
    ap.add_argument("--sheet", default="")
    ap.add_argument("--bodies", action="store_true", help="only work out where the bodies lie (after new figure sheets)")
    a = ap.parse_args()
    if a.bodies:
        return bodies()
    n = a.size * SS
    out = np.zeros((4 * a.size, 8 * a.size, 4), np.float32)
    for i in range(32):
        rng = np.random.default_rng(700 + i)
        if 16 <= i < 22:
            h, f = pool(rng, n)
        else:
            if i < 8: mask, rp = spray(rng, n, i >= 4)
            elif i < 12: mask, rp = burst(rng, n)
            elif i < 16: mask, rp = drips(rng, n)
            elif i == 22: mask, rp = smear(rng, n)
            elif i == 23: mask, rp = boot(rng, n)
            else: mask, rp = single(rng, n, i >= 28)
            mask[:3 * SS] = mask[-3 * SS:] = False
            mask[:, :3 * SS] = mask[:, -3 * SS:] = False
            h, f = cell_from_mask(mask, rp)
        gy, gx = np.gradient(h * 9.0 * SS)
        px = np.stack([h, 0.5 + 0.5 * np.clip(-gx, -1, 1), 0.5 + 0.5 * np.clip(-gy, -1, 1), f], -1).astype(np.float32)
        px = px.reshape(a.size, SS, a.size, SS, 4).mean((1, 3))
        px[:2, :, 3] = px[-2:, :, 3] = 0
        px[:, :2, 3] = px[:, -2:, 3] = 0
        y, x = divmod(i, 8)
        out[y * a.size:(y + 1) * a.size, x * a.size:(x + 1) * a.size] = px
    img = np.clip(out * 255 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(img, "RGBA").save(a.out, optimize=True)
    print(a.out, img.shape)
    if a.sheet:
        f, h = out[..., 3], out[..., 0]
        al = np.clip((f - 0.08) / 0.1, 0, 1)[..., None] * (0.6 + 0.4 * h[..., None])
        col = np.array([.42, .03, .025]) * (1 - h[..., None]) + np.array([.16, .008, .008]) * h[..., None]
        nx, ny = out[..., 1] * 2 - 1, out[..., 2] * 2 - 1
        spec = np.clip(-nx * .5 - ny * .6, 0, 1)[..., None] ** 3 * .5
        g = np.array([.42, .37, .30])
        Image.fromarray((np.clip(g * (1 - al) + (col + spec) * al, 0, 1) ** (1 / 1.5) * 255).astype(np.uint8)).save(a.sheet)


if __name__ == "__main__":
    main()
