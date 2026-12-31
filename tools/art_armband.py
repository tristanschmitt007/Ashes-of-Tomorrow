"""Recolours the red armband of the soldier figure to ochre in a sprite sheet (in place, lossless WebP or PNG)."""
import sys
import numpy as np
from PIL import Image

def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a[..., :3].max(-1); mn = a[..., :3].min(-1); d = mx - mn
    h = np.zeros_like(mx)
    k = d > 1e-6
    rc = k & (mx == r); gc = k & (mx == g) & ~rc; bc = k & ~rc & ~gc
    h[rc] = ((g - b)[rc] / d[rc]) % 6
    h[gc] = (b - r)[gc] / d[gc] + 2
    h[bc] = (r - g)[bc] / d[bc] + 4
    return h * 60, np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0), mx

def run(path, stats_only=False):
    im = Image.open(path).convert('RGBA')
    a = np.asarray(im).astype(np.float32) / 255
    h, s, v = hsv(a)
    al = a[..., 3]
    hd = np.minimum(h, 360 - h)                       # distance from pure red
    if stats_only:
        m = (al > 0.3) & (s > 0.3) & (v > 0.12)
        for lo, hi in ((0, 6), (6, 12), (12, 18), (18, 24), (24, 32), (32, 45)):
            mm = m & (hd >= lo) & (hd < hi)
            print(lo, hi, int(mm.sum()), 'sat %.2f val %.2f' % (s[mm].mean() if mm.any() else 0, v[mm].mean() if mm.any() else 0))
        return
    # weight: full for clear red, fading out towards skin tones (hue about 15 to 30 degrees, lower saturation)
    w = np.clip((12.5 - hd) / 5, 0, 1) * np.clip((s - 0.33) / 0.12, 0, 1) * (al > 0.02)
    # ochre: hue 40 degrees, a little less saturated, same brightness
    H, S, V = 40.0, np.clip(s * 0.78, 0, 1), np.clip(v * 1.05, 0, 1)
    c = V * S; x = c * (1 - abs((H / 60) % 2 - 1)); m0 = V - c
    och = np.stack([c + m0, x + m0, m0], -1)          # hue in [0, 60): (c, x, 0)
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - w[..., None]) + och * w[..., None]
    res = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    if path.endswith('.webp'): res.save(path, 'WEBP', quality=92, method=4, alpha_quality=100)       # as tools/art_tripo_chars.py saves them
    else: res.save(path)
    print(path, 'changed px', int((w > 0.05).sum()))

if __name__ == '__main__':
    for p in sys.argv[2:]: run(p, sys.argv[1] == 'stats')
