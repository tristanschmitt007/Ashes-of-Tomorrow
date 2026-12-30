"""Inventory icons for what the animals of ext/wildlife.gd leave behind (64 px, like the older icons).

usage: art_wild_icons.py
venison, venison_roast, hide_deer and pelt_wolf are recoloured from meat.png and leather.png (same shapes, so they
read as the same kind of thing); antlers is drawn here. Writes assets/ui/icons/<id>.png.
"""
import os, math, colorsys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'ui', 'icons')

def recolour(src, hue=None, sat=1.0, val=1.0, only=None, grain=0.0, seed=1):
    """hue: target hue 0..1 for the pixels picked by only(h, s, v) -> bool mask (default: all); sat and val scale."""
    im = Image.open(os.path.join(OUT, src + '.png')).convert('RGBA')
    a = np.asarray(im).astype(np.float32) / 255
    r, g, b, al = a[..., 0], a[..., 1], a[..., 2], a[..., 3]
    mx = a[..., :3].max(-1); mn = a[..., :3].min(-1); v = mx; s = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0)
    d = np.maximum(mx - mn, 1e-5)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    m = np.ones_like(v, bool) if only is None else only(h, s, v)
    h2 = np.where(m, h if hue is None else hue, h); s2 = np.where(m, np.clip(s * sat, 0, 1), s); v2 = np.where(m, np.clip(v * val, 0, 1), v)
    if grain > 0:
        rng = np.random.default_rng(seed); n = rng.random(v.shape).astype(np.float32)
        n = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.7))).astype(np.float32) / 255
        v2 = np.where(m, np.clip(v2 * (1 + (n - 0.5) * grain), 0, 1), v2)
    i = np.floor(h2 * 6).astype(int) % 6; f = h2 * 6 - np.floor(h2 * 6)
    p = v2 * (1 - s2); q = v2 * (1 - f * s2); t = v2 * (1 - (1 - f) * s2)
    rr = np.choose(i, [v2, q, p, p, t, v2]); gg = np.choose(i, [t, v2, v2, q, p, p]); bb = np.choose(i, [p, p, t, v2, v2, q])
    out = np.stack([rr, gg, bb, al], -1)
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')

def antlers():
    S = 8; W = 64 * S
    col = Image.new('RGBA', (W, W), (0, 0, 0, 0)); d = ImageDraw.Draw(col)
    def limb(pts, w0, w1, fill):
        n = len(pts)
        for i in range(n - 1):
            w = w0 + (w1 - w0) * i / max(1, n - 2)
            d.line([pts[i], pts[i + 1]], fill=fill, width=int(w * S))
            for p in (pts[i], pts[i + 1]): d.ellipse([p[0] - w * S / 2, p[1] - w * S / 2, p[0] + w * S / 2, p[1] + w * S / 2], fill=fill)
    def curve(p0, p1, p2, n=14):
        return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]) for t in np.linspace(0, 1, n)]
    def side(sx, fill, off=(0, 0)):
        X = lambda x: (32 + sx * x) * S + off[0]; Y = lambda y: y * S + off[1]
        beam = curve((X(3), Y(54)), (X(26), Y(46)), (X(22), Y(8)))
        limb(beam, 5.2, 2.2, fill)
        for k, (ln, ang) in zip((1, 4, 7, 10), ((12, -62), (13, -40), (11, -28), (8, -18))):
            bx, by = beam[k]; a = math.radians(ang)
            tip = (bx - sx * math.sin(a) * ln * S * -1 * 0 + sx * math.cos(a) * ln * S * 0.55, by + math.sin(a) * ln * S)
            mid = ((bx + tip[0]) / 2 + sx * 2.2 * S, (by + tip[1]) / 2 + 1.5 * S)
            limb(curve((bx, by), mid, tip, 8), 3.2, 1.4, fill)
        limb(curve((X(3), Y(54)), (X(8), Y(50)), (X(15), Y(44)), 6), 3.0, 1.6, fill)          # brow tine
    for sx in (-1, 1): side(sx, (58, 46, 34, 255), (0, int(1.2 * S)))                           # underside
    for sx in (-1, 1): side(sx, (214, 198, 164, 255))
    d.ellipse([24 * S, 50 * S, 40 * S, 61 * S], fill=(120, 96, 70, 255))                         # the piece of skull that holds them
    d.ellipse([26 * S, 51 * S, 38 * S, 58 * S], fill=(176, 158, 126, 255))
    a = np.asarray(col).astype(np.float32) / 255
    yy = np.mgrid[0:W, 0:W][0] / W
    a[..., :3] *= (1.08 - 0.3 * yy)[..., None]                                                   # lighter at the tips
    col = Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')
    al = col.split()[3]
    rim = al.filter(ImageFilter.MaxFilter(2 * S + 1))                                            # dark contour like the older icons
    base = Image.new('RGBA', (W, W), (22, 16, 12, 0)); base.putalpha(rim)
    sh = Image.new('RGBA', (W, W), (0, 0, 0, 0)); sh.putalpha(rim.filter(ImageFilter.GaussianBlur(1.5 * S)).point(lambda v: int(v * 0.45)))
    out = Image.new('RGBA', (W, W), (0, 0, 0, 0)); out.alpha_composite(sh, (0, int(1.5 * S)) if False else (0, 0)); out.alpha_composite(base); out.alpha_composite(col)
    return out.resize((64, 64), Image.LANCZOS)

if __name__ == '__main__':
    red = lambda h, s, v: (s > 0.35) & ((h < 0.06) | (h > 0.9))                                  # the flesh of meat.png, not its fat and bone
    recolour('meat', hue=0.985, sat=1.12, val=0.62, only=red).save(os.path.join(OUT, 'venison.png'))
    recolour('meat', hue=0.055, sat=0.85, val=0.5, only=red, grain=0.25, seed=3).save(os.path.join(OUT, 'venison_roast.png'))
    recolour('leather', hue=0.085, sat=0.62, val=1.42, grain=0.12, seed=5).save(os.path.join(OUT, 'hide_deer.png'))
    recolour('leather', hue=0.09, sat=0.12, val=1.18, grain=0.5, seed=7).save(os.path.join(OUT, 'pelt_wolf.png'))
    antlers().save(os.path.join(OUT, 'antlers.png'))
    names = ['venison', 'venison_roast', 'hide_deer', 'pelt_wolf', 'antlers']
    sheet = Image.new('RGBA', (len(names) * 200, 200), (40, 44, 40, 255))
    for i, n in enumerate(names): sheet.alpha_composite(Image.open(os.path.join(OUT, n + '.png')).convert('RGBA').resize((192, 192), Image.LANCZOS), (i * 200 + 4, 4))
    sheet.convert('RGB').save('/tmp/wild_icons.png'); print('wrote', names)
