"""Painted ground cover for the flora layer (scripts/world/ext/flora.gd).

    ~/tools/venv/bin/python tools/art_flora.py              # paint every set, write sprites, atlas and manifest
    ~/tools/venv/bin/python tools/art_flora.py ferns reeds  # repaint only these sets (the atlas is always rebuilt)
    ~/tools/venv/bin/python tools/art_flora.py --sheet      # contact sheet only: /tmp/a02/sheet.png

Eighteen sets with fixed names (the contract with data/biomes.json): sward_lush, sward_dry (closed turf, patches
1.5 m across that overlap to a meadow without gaps), grass_dry, grass_lush, grass_tall, meadow_flowers,
weeds, ferns, reeds, heather, moss_tufts, ash_scrub, dead_grass, crop_stubble, mushrooms_small, rubble_weeds,
salt_scrub, ivy_ground. Six to ten variants each. No Blender: every plant is painted with numpy and Pillow as
tapered, curved strokes (dark roots, lit from the upper left, back blades darker than front blades), three times
supersampled. grass_tall also holds cuts of Tristan's own picture welt_vorlagen/26_praeriegras.png, colour matched
like the other pictures (tools/art_world2d.py: gain 0.80, saturation 0.94).

Output (2 texture px per logical px, 1 m across = 67.88 logical px, 1 m of height = 58.79 logical px):
    assets/flora/<sprite>.png     one plant each, cropped
    assets/flora/atlas.png        all of them in one texture (padded, colours bled into the transparent border)
    assets/flora/manifest.json    {"sprites": {name: {"anchor": [x, y] logical px, "s": 2, "h": metres,
                                   "size": [w, h] logical px, "rect": [x, y, w, h] atlas px}},
                                   "sets": {set: [[sprite, weight], ..]}, "place": {set: placement hints},
                                   "atlas": {"file": "atlas.png", "size": [w, h]}}
The manifest is written by read-modify-write under fcntl.flock on manifest.json.lock.
"""
import os, sys, json, math, fcntl, zlib, colorsys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
OUT = os.path.join(ROOT, 'assets', 'flora')
PHOTO = '/mnt/project-files/assets/welt_vorlagen/26_praeriegras.png'
TMP = '/tmp/a02'
S = 2                    # texture px per logical px
SS = 3                   # supersampling while painting
MX = 67.882 * S          # texture px per metre across the screen
MZ = 58.79 * S           # texture px per metre of height
PAD = 6                  # transparent border around every sprite in the atlas

SETS = ['grass_dry', 'grass_lush', 'grass_tall', 'meadow_flowers', 'weeds', 'ferns', 'reeds', 'heather', 'moss_tufts',
        'ash_scrub', 'dead_grass', 'crop_stubble', 'mushrooms_small', 'rubble_weeds', 'salt_scrub', 'ivy_ground', 'sward_lush', 'sward_dry']

# Placement hints read by flora.gd. n = plants per tile at biome density 1.0; clump = how patchy (0 even .. 1 islands);
# wall = extra density beside walls and fences; jitter = scatter inside the tile; grid = planted in rows (no scatter).
PLACE = {
    'grass_dry':       {'n': 5.0, 'clump': 0.55, 'wall': 0.5, 'scale': [0.8, 1.2]},
    'grass_lush':      {'n': 5.5, 'clump': 0.35, 'wall': 0.4, 'scale': [0.8, 1.2]},
    'grass_tall':      {'n': 1.2, 'clump': 0.75, 'wall': 0.9, 'scale': [0.78, 1.12]},
    'meadow_flowers':  {'n': 2.0, 'clump': 0.7, 'wall': 0.2, 'scale': [0.8, 1.15]},
    'weeds':           {'n': 1.8, 'clump': 0.6, 'wall': 1.6, 'scale': [0.75, 1.15]},
    'ferns':           {'n': 2.1, 'clump': 0.7, 'wall': 0.8, 'scale': [0.75, 1.15]},
    'reeds':           {'n': 1.8, 'clump': 0.8, 'wall': 0.3, 'scale': [0.8, 1.15]},
    'heather':         {'n': 2.2, 'clump': 0.65, 'wall': 0.2, 'scale': [0.8, 1.25]},
    'moss_tufts':      {'n': 2.2, 'clump': 0.6, 'wall': 1.4, 'scale': [0.7, 1.25]},
    'ash_scrub':       {'n': 1.2, 'clump': 0.7, 'wall': 0.6, 'scale': [0.8, 1.2]},
    'dead_grass':      {'n': 2.6, 'clump': 0.6, 'wall': 0.8, 'scale': [0.8, 1.2]},
    'crop_stubble':    {'n': 1.0, 'clump': 0.0, 'wall': 0.0, 'scale': [1.0, 1.0], 'grid': True, 'noflip': True},
    'mushrooms_small': {'n': 0.8, 'clump': 0.85, 'wall': 1.5, 'scale': [0.8, 1.2]},
    'rubble_weeds':    {'n': 1.4, 'clump': 0.6, 'wall': 1.2, 'scale': [0.8, 1.2]},
    'salt_scrub':      {'n': 1.4, 'clump': 0.7, 'wall': 0.2, 'scale': [0.8, 1.2]},
    'sward_lush':      {'n': 3.4, 'clump': 0.30, 'wall': 0.0, 'scale': [0.8, 1.15]},
    'sward_dry':       {'n': 3.0, 'clump': 0.45, 'wall': 0.0, 'scale': [0.8, 1.15]},
    'ivy_ground':      {'n': 1.5, 'clump': 0.6, 'wall': 2.4, 'scale': [0.8, 1.25]},
}

# Variants that should come up more or less often than the others, and sprites of one set that also grow in another:
# a few clumps of Tristan's prairie grass stand in every stretch of dry grass, and wisps fill the gaps between clumps.
WEIGHT = {'grass_dry_8': 3.0, 'grass_dry_9': 0.8, 'grass_lush_8': 3.0, 'grass_lush_9': 1.2}
GUESTS = {'grass_dry': [('grass_tall_p2', 0.28), ('grass_tall_p4', 0.24), ('grass_tall_p5', 0.3)],
          'dead_grass': [('grass_dry_8', 1.5), ('grass_tall_2', 0.2)],
          'grass_lush': [('grass_tall_1', 0.25), ('meadow_flowers_0', 0.3)]}

# ---------------------------------------------------------------- colour helpers
def C(*v): return np.array(v, dtype=np.float32) / 255.0
def mix(a, b, t): return a + (b - a) * t
def lum(c): return float(c[0] * 0.299 + c[1] * 0.587 + c[2] * 0.114)

def jit(c, rng, v=0.08, h=0.012, s=0.08):
    """A colour a little off: painters never use the same mix twice."""
    hh, ss, vv = colorsys.rgb_to_hsv(*[float(x) for x in np.clip(c, 0, 1)])
    hh = (hh + rng.uniform(-h, h)) % 1.0
    ss = min(1.0, max(0.0, ss * (1 + rng.uniform(-s, s))))
    vv = min(1.0, max(0.0, vv * (1 + rng.uniform(-v, v))))
    return np.array(colorsys.hsv_to_rgb(hh, ss, vv), dtype=np.float32)

def ramp(cols, t):
    """Colour along a stalk: cols = [root, .., tip], t = 0..1 (array)."""
    cols = np.asarray(cols, dtype=np.float32)
    x = np.clip(np.asarray(t, dtype=np.float32), 0, 1) * (len(cols) - 1)
    i = np.minimum(x.astype(int), len(cols) - 2)
    f = (x - i)[:, None]
    return cols[i] * (1 - f) + cols[i + 1] * f

def rgba(c, a=1.0):
    c = np.clip(c, 0, 1)
    return (int(c[0] * 255 + 0.5), int(c[1] * 255 + 0.5), int(c[2] * 255 + 0.5), int(max(0.0, min(1.0, a)) * 255 + 0.5))

def proj(u, v, z):
    """Ground position (u right, v towards the viewer, metres) and height z -> texture px relative to the anchor."""
    return np.stack([np.asarray(u) * MX, np.asarray(v) * MX * 0.5 - np.asarray(z) * MZ], axis=-1)

# ---------------------------------------------------------------- the canvas
class Sprite:
    """Collects strokes in texture px around the anchor (0, 0), paints them back to front, supersampled."""
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.ops = []        # (depth, order, kind, data, colour)
        self.soft = []       # soft blobs under everything: (cx, cy, rx, ry, colour, alpha, blur)
        self.h = 0.0
        self._n = 0

    def poly(self, depth, pts, col, a=1.0):
        self._n += 1
        self.ops.append((depth, self._n, 'p', np.asarray(pts, dtype=np.float32), rgba(col, a)))

    def line(self, depth, pts, col, w=1.0, a=1.0):
        self._n += 1
        self.ops.append((depth, self._n, 'l', (np.asarray(pts, dtype=np.float32), w), rgba(col, a)))

    def disc(self, depth, cx, cy, rx, ry, col, a=1.0):
        self._n += 1
        self.ops.append((depth, self._n, 'e', (cx, cy, rx, ry), rgba(col, a)))

    def blob(self, cx, cy, rx, ry, col, alpha, blur):
        self.soft.append((cx, cy, rx, ry, col, alpha, blur))

    def shadow(self, r, a=0.30, dx=0.03, dv=0.02):
        """Soft contact shadow under a plant of ground radius r metres, pushed away from the light (to the lower right)."""
        self.blob((dx + r * 0.12) * MX, dv * MX * 0.5 + r * MX * 0.06, r * MX * 1.05, r * MX * 0.5, C(8, 7, 5), a, r * MX * 0.22 + 2)

    def stroke(self, pts, w, cols, depth, light=0.0, cap=True):
        """Tapered stroke along the centre line pts (N+1, 2) with widths w (N+1) and segment colours cols (N, 3)."""
        pts = np.asarray(pts, dtype=np.float32)
        n = len(pts) - 1
        d = np.gradient(pts, axis=0)
        ln = np.hypot(d[:, 0], d[:, 1]) + 1e-6
        nrm = np.stack([-d[:, 1] / ln, d[:, 0] / ln], axis=1)
        w = np.maximum(np.asarray(w, dtype=np.float32), 0.0)
        L = pts - nrm * w[:, None] * 0.5
        R = pts + nrm * w[:, None] * 0.5
        cols = np.asarray(cols, dtype=np.float32)
        if cols.ndim == 1: cols = np.repeat(cols[None, :], n, axis=0)
        for i in range(n):
            if max(w[i], w[i + 1]) >= 0.9:
                self.poly(depth, [L[i], R[i], R[i + 1], L[i + 1]], cols[i])
            self.line(depth, [pts[i], pts[i + 1]], cols[i], min(1.0, max(w[i], w[i + 1])))
        if light > 0.0:
            # the edge that faces the light (upper left) is a shade brighter
            side = L if nrm[n // 2, 0] * -0.8 + nrm[n // 2, 1] * -0.6 < 0 else R
            for i in range(n):
                if w[i] < 2.2: continue
                e0 = pts[i] + (side[i] - pts[i]) * 0.62; e1 = pts[i + 1] + (side[i + 1] - pts[i + 1]) * 0.62
                self.line(depth, [e0, e1], np.clip(cols[i] * (1 + light) + light * 0.06, 0, 1), max(0.7, w[i] * 0.26))

    def render(self):
        xs, ys = [], []
        for _, _, k, d, _ in self.ops:
            if k == 'p': xs += [d[:, 0].min(), d[:, 0].max()]; ys += [d[:, 1].min(), d[:, 1].max()]
            elif k == 'l': xs += [d[0][:, 0].min() - d[1], d[0][:, 0].max() + d[1]]; ys += [d[0][:, 1].min() - d[1], d[0][:, 1].max() + d[1]]
            else: xs += [d[0] - d[2], d[0] + d[2]]; ys += [d[1] - d[3], d[1] + d[3]]
        for cx, cy, rx, ry, _, _, bl in self.soft:
            xs += [cx - rx - bl * 2, cx + rx + bl * 2]; ys += [cy - ry - bl * 2, cy + ry + bl * 2]
        x0 = int(math.floor(min(xs))) - 3; x1 = int(math.ceil(max(xs))) + 3
        y0 = int(math.floor(min(ys))) - 3; y1 = int(math.ceil(max(ys))) + 3
        x0 -= x0 % 2; y0 -= y0 % 2                     # keep the anchor on a whole logical pixel
        w, h = x1 - x0, y1 - y0
        w += w % 2; h += h % 2
        im = Image.new('RGBA', (w * SS, h * SS), (0, 0, 0, 0))
        dr = ImageDraw.Draw(im)
        off = np.array([-x0, -y0], dtype=np.float32)
        for _, _, k, d, col in sorted(self.ops, key=lambda o: (o[0], o[1])):
            if k == 'p':
                dr.polygon([tuple(p) for p in ((d + off) * SS)], fill=col)
            elif k == 'l':
                p = (d[0] + off) * SS
                dr.line([tuple(p[0]), tuple(p[1])], fill=col, width=max(1, int(round(d[1] * SS))))
            else:
                cx, cy, rx, ry = d
                dr.ellipse([(cx - rx - x0) * SS, (cy - ry - y0) * SS, (cx + rx - x0) * SS, (cy + ry - y0) * SS], fill=col)
        top = np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255.0
        out = np.zeros((h, w, 4), dtype=np.float32)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        for cx, cy, rx, ry, col, alpha, bl in self.soft:
            m = (((xx - (cx - x0)) / max(rx, 1)) ** 2 + ((yy - (cy - y0)) / max(ry, 1)) ** 2 < 1.0).astype(np.float32)
            m = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(bl))).astype(np.float32) / 255.0 * alpha
            out = over(np.dstack([np.broadcast_to(col, (h, w, 3)), m]), out)
        out = over(top, out)
        return out, (-x0, -y0)

def over(a, b):
    """a over b, float RGBA, straight alpha."""
    aa = a[..., 3:4]; ba = b[..., 3:4]
    oa = aa + ba * (1 - aa)
    rgb = np.where(oa > 1e-5, (a[..., :3] * aa + b[..., :3] * ba * (1 - aa)) / np.maximum(oa, 1e-5), 0)
    return np.dstack([rgb, oa])

def finish(img, anchor, grain_seed, ao=0.22):
    """Painterly finish: paper grain, darker towards the root, tight crop. Returns (uint8 RGBA, anchor in texture px)."""
    h, w = img.shape[:2]
    rng = np.random.default_rng(grain_seed)
    g = rng.normal(0, 1, (h, w)).astype(np.float32)
    g = np.asarray(Image.fromarray(np.clip(g * 40 + 128, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))).astype(np.float32) / 255.0 - 0.5
    rgb = img[..., :3] * (1 + g[..., None] * 0.22)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - anchor[0]) / (0.30 * MX)) ** 2 + ((yy - anchor[1]) / (0.20 * MZ)) ** 2)
    rgb = rgb * (1 - ao * np.clip(1 - d, 0, 1) ** 1.5)[..., None]
    out = np.dstack([np.clip(rgb, 0, 1), img[..., 3]])
    al = out[..., 3]
    ys, xs = np.nonzero(al > 0.02)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    x0 -= (x0 - anchor[0]) % 2; y0 -= (y0 - anchor[1]) % 2
    x0 = max(0, x0); y0 = max(0, y0)
    if (x1 - x0) % 2: x1 = min(w, x1 + 1)
    if (y1 - y0) % 2: y1 = min(h, y1 + 1)
    out = out[y0:y1, x0:x1]
    return (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), (anchor[0] - x0, anchor[1] - y0)

# ---------------------------------------------------------------- building blocks
def curve(L, th0, th1, n, phi, base, rng=None, wav=0.0, z0=0.0, bend=1.3):
    """Centre line of a stalk of length L metres: angle from the vertical th0 at the root, th1 at the tip, growing
    towards azimuth phi on the ground (0 = screen right, pi/2 = towards the viewer). Returns (pts px, u, v, z)."""
    t = np.linspace(0, 1, n + 1)
    th = th0 + (th1 - th0) * t ** bend
    if wav and rng is not None: th = th + wav * np.sin(t * math.pi * rng.uniform(1.2, 2.6) + rng.uniform(0, 6.28)) * t
    tm = (th[:-1] + th[1:]) * 0.5
    r = np.concatenate([[0.0], np.cumsum(np.sin(tm) * L / n)])
    z = z0 + np.concatenate([[0.0], np.cumsum(np.cos(tm) * L / n)])
    u = base[0] + r * math.cos(phi); v = base[1] + r * math.sin(phi)
    return proj(u, v, z), u, v, z

def shade_of(pts, base_u, rad, depth_f):
    """Light from the upper left: stalks that lean left and stand on the left of the clump are brighter, the back row is dimmer."""
    dx = pts[-1, 0] - pts[0, 0]; dy = pts[0, 1] - pts[-1, 1]
    lean = -dx / (abs(dx) + abs(dy) + 1e-6)
    return 1.0 + 0.16 * lean - 0.13 * (base_u / max(rad, 1e-3)) - 0.20 * (1 - depth_f)

def blade(sp, base, L, phi, th0, th1, w0, cols, depth_f, rad, light=0.25, prof=0.75, wtip=0.35, n=None, wav=0.05, bend=1.3, depth=None, dark_root=0.45):
    rng = sp.rng
    n = n or max(4, int(L * MZ / 9))
    pts, u, v, z = curve(L, th0, th1, n, phi, base, rng, wav, bend=bend)
    t = np.linspace(0, 1, n + 1)
    w = wtip + (w0 - wtip) * (1 - t) ** prof
    tm = (t[:-1] + t[1:]) * 0.5
    sh = shade_of(pts, base[0], rad, depth_f)
    c = ramp(cols, tm) * sh
    c = c * (1 - dark_root * np.clip(1 - tm / 0.28, 0, 1) ** 1.4)[:, None]        # dark roots
    c = c * (1 + rng.normal(0, 0.035, (n, 1)))                                    # dry brush
    sp.stroke(pts, w, c, base[1] if depth is None else depth, light)
    sp.h = max(sp.h, float(z.max()))
    return pts, z

def in_disc(rng, r, squash=1.0):
    a = rng.uniform(0, 2 * math.pi); d = r * math.sqrt(rng.uniform(0, 1))
    return np.array([math.cos(a) * d, math.sin(a) * d * squash]), a, d / max(r, 1e-6)

def tuft(sp, r, H, n, pals, w=(1.5, 2.8), spread=0.5, bendr=(0.25, 1.1), droop=0.12, root=None, center=(0.0, 0.0), light=0.25, hmin=0.5, dark_root=0.45):
    """A clump of n blades on a ground disc of radius r metres, tallest in the middle, fanning outwards."""
    rng = sp.rng
    tips = []
    for i in range(n):
        p, a, d = in_disc(rng, r)
        base = (center[0] + p[0], center[1] + p[1])
        L = H * rng.uniform(hmin, 1.0) * (1 - 0.35 * d)
        phi = a + rng.normal(0, 0.7) if d > 0.15 else rng.uniform(0, 6.28)
        th0 = rng.uniform(0.0, 0.22) + spread * d * 0.5
        th1 = th0 + rng.uniform(*bendr)
        if rng.uniform() < droop: th1 += rng.uniform(0.6, 1.3)
        cols = pals[int(rng.integers(len(pals)))]
        cols = [jit(c, rng, 0.10, 0.012, 0.10) for c in cols]
        depth_f = (p[1] + r) / (2 * r)
        pts, z = blade(sp, base, L, phi, th0, th1, rng.uniform(*w), cols, depth_f, r, light=light, dark_root=dark_root)
        tips.append((pts, base, depth_f))
    if root is not None:
        sp.blob(center[0] * MX, center[1] * MX * 0.5 - 0.02 * MZ, r * MX * 0.95, r * MX * 0.5, root, 0.72, r * MX * 0.16 + 1.5)
    return tips

def seed_head(sp, pts, depth, col, size=1.0, n=9, depth_f=1.0):
    """Loose panicle along the last part of a stalk: short spikelets that leave it at a shallow angle and hang a little."""
    rng = sp.rng
    k = len(pts)
    a = max(1, int(k * 0.62))
    seg = pts[a:]
    if len(seg) < 2: return
    for i in range(n):
        f = rng.uniform(0, 1)
        j = f * (len(seg) - 1); j0 = int(j); j1 = min(len(seg) - 1, j0 + 1)
        if j1 == j0: j0 -= 1
        p = seg[j0] + (seg[j1] - seg[j0]) * (j - j0)
        d = seg[j1] - seg[j0]; ln = math.hypot(d[0], d[1]) + 1e-6
        t = np.array([d[0], d[1]]) / ln
        nrm = np.array([-t[1], t[0]])
        side = rng.choice([-1, 1])
        L = rng.uniform(1.8, 4.2) * size * (1 - 0.45 * f)
        ang = rng.uniform(0.3, 0.85)
        q = p + (t * math.cos(ang) + nrm * side * math.sin(ang)) * L + np.array([0, rng.uniform(0, 0.9) * size])
        c = jit(col, rng, 0.14, 0.01, 0.12) * (0.80 + 0.20 * depth_f) * (1.08 if nrm[0] * side < 0 else 0.92)
        sp.line(depth + 0.0005, [p, q], c, rng.uniform(0.8, 1.25) * min(1.0, size * 0.6 + 0.4))

def leaf(sp, base3, L, phi, th0, th1, wmax, col, depth, depth_f=1.0, rad=0.3, n=7, prof=0.9, vein=True, tipw=0.0, dark=0.72):
    """A broad leaf: lit half and shaded half split along the midrib. base3 = (u, v, z)."""
    rng = sp.rng
    pts, u, v, z = curve(L, th0, th1, n, phi, (base3[0], base3[1]), rng, 0.04, z0=base3[2])
    t = np.linspace(0, 1, n + 1)
    w = np.maximum(wmax * np.sin(np.pi * np.clip(t, 0, 1) ** prof) ** 0.75, tipw) + 0.4
    d = np.gradient(pts, axis=0); ln = np.hypot(d[:, 0], d[:, 1]) + 1e-6
    nrm = np.stack([-d[:, 1] / ln, d[:, 0] / ln], axis=1)
    Lp = pts - nrm * w[:, None] * 0.5; Rp = pts + nrm * w[:, None] * 0.5
    sh = shade_of(pts, base3[0], rad, depth_f)
    lit_left = (nrm[n // 2, 0] * 0.8 + nrm[n // 2, 1] * 0.6) > 0      # is the L side the one that faces the light?
    c_hi = np.clip(col * sh * 1.12, 0, 1); c_lo = np.clip(col * sh * dark, 0, 1)
    for i in range(n):
        k = 1 + rng.normal(0, 0.04)
        sp.poly(depth, [Lp[i], pts[i], pts[i + 1], Lp[i + 1]], (c_hi if lit_left else c_lo) * k)
        sp.poly(depth, [pts[i], Rp[i], Rp[i + 1], pts[i + 1]], (c_lo if lit_left else c_hi) * k)
    if vein and wmax > 3.0:
        for i in range(n): sp.line(depth, [pts[i], pts[i + 1]], np.clip(col * sh * 1.32 + 0.03, 0, 1), 0.55)
    sp.h = max(sp.h, float(z.max()))
    return pts, z

def flower(sp, p, depth, r, col, centre=None, depth_f=1.0):
    """A small bloom: lit upper left, shaded lower right, optional eye."""
    rng = sp.rng
    c = jit(col, rng, 0.08, 0.012, 0.10) * (0.84 + 0.16 * depth_f)
    sp.disc(depth, p[0] + r * 0.14, p[1] + r * 0.16, r, r * 0.82, c * 0.66)
    sp.disc(depth, p[0], p[1], r * 0.92, r * 0.76, c)
    sp.disc(depth, p[0] - r * 0.28, p[1] - r * 0.26, r * 0.48, r * 0.38, np.clip(c * 1.18 + 0.05, 0, 1))
    if centre is not None: sp.disc(depth, p[0], p[1], max(0.6, r * 0.34), max(0.55, r * 0.3), centre)

def stone(sp, u, v, size, col, depth=None):
    """A small faceted stone or brick shard on the ground: top face light, left face mid, right face dark."""
    rng = sp.rng
    k = int(rng.integers(5, 8))
    ang = np.sort(rng.uniform(0, 2 * math.pi, k))
    rad = size * rng.uniform(0.6, 1.0, k)
    base = np.stack([u + np.cos(ang) * rad, v + np.sin(ang) * rad * 0.9], axis=1)
    hgt = size * rng.uniform(0.45, 0.8)
    top = base * 1.0; top[:, 0] = u + (base[:, 0] - u) * 0.72; top[:, 1] = v + (base[:, 1] - v) * 0.72
    pb = proj(base[:, 0], base[:, 1], 0.0); pt = proj(top[:, 0], top[:, 1], hgt)
    depth = v if depth is None else depth
    c = jit(col, rng, 0.12, 0.01, 0.15)
    for i in range(k):
        j = (i + 1) % k
        mid = (ang[i] + (ang[j] if j else ang[j] + 2 * math.pi)) * 0.5
        if math.sin(mid) < -0.25: continue                                    # back faces
        f = 0.60 + 0.30 * max(0.0, -math.cos(mid))                            # faces that look left catch more light
        sp.poly(depth, [pb[i], pb[j], pt[j], pt[i]], c * f)
    sp.poly(depth, pt, np.clip(c * 1.12, 0, 1))
    sp.h = max(sp.h, hgt)

# ---------------------------------------------------------------- palettes (neutral daylight; the game multiplies its own light)
DRY = [[C(46, 38, 20), C(104, 88, 46), C(146, 124, 70), C(172, 150, 96)],
       [C(44, 38, 20), C(96, 86, 44), C(132, 118, 62), C(160, 142, 86)],
       [C(40, 40, 20), C(78, 82, 40), C(112, 112, 56), C(150, 136, 78)],
       [C(50, 38, 22), C(116, 90, 50), C(154, 122, 72), C(180, 152, 104)]]
LUSH = [[C(20, 34, 18), C(46, 78, 38), C(74, 108, 50), C(110, 136, 66)],
        [C(22, 36, 18), C(54, 84, 38), C(86, 116, 50), C(124, 144, 72)],
        [C(18, 32, 20), C(40, 72, 40), C(62, 100, 52), C(94, 128, 66)],
        [C(28, 38, 18), C(70, 88, 40), C(104, 118, 52), C(140, 146, 78)]]
TALL = [[C(50, 40, 20), C(120, 98, 50), C(160, 132, 76), C(184, 158, 106)],
        [C(46, 42, 22), C(98, 96, 48), C(140, 126, 66), C(170, 150, 96)],
        [C(52, 40, 22), C(130, 100, 54), C(170, 136, 80), C(190, 162, 112)]]
DEAD = [[C(48, 42, 32), C(98, 86, 64), C(128, 114, 88), C(146, 134, 108)],
        [C(44, 40, 32), C(88, 80, 62), C(116, 106, 84), C(136, 126, 102)],
        [C(50, 42, 30), C(108, 90, 62), C(138, 118, 84), C(152, 136, 104)]]
ASHG = [[C(34, 32, 30), C(72, 70, 66), C(104, 102, 96), C(134, 132, 124)],
        [C(36, 32, 28), C(80, 72, 62), C(112, 104, 92), C(140, 134, 122)]]
REED = [[C(30, 36, 18), C(66, 84, 38), C(98, 116, 52), C(134, 140, 74)],
        [C(36, 36, 18), C(86, 88, 42), C(124, 120, 58), C(158, 146, 84)],
        [C(28, 36, 20), C(58, 80, 40), C(86, 108, 52), C(120, 132, 70)]]
WEED = [[C(22, 34, 18), C(50, 80, 36), C(78, 106, 46), C(104, 128, 60)],
        [C(26, 34, 18), C(62, 82, 38), C(94, 108, 50), C(120, 126, 64)]]
SAGE = [[C(42, 46, 36), C(92, 104, 82), C(122, 134, 106), C(150, 158, 130)],
        [C(46, 44, 36), C(104, 106, 84), C(134, 136, 108), C(160, 160, 136)]]
STRAW = [[C(70, 56, 30), C(140, 116, 64), C(168, 142, 84), C(182, 158, 104)]]

# ---------------------------------------------------------------- the sixteen sets
def g_grass_dry(sp, i):
    rng = sp.rng
    r = [0.16, 0.20, 0.24, 0.13, 0.22, 0.18, 0.26, 0.15, 0.08, 0.32][i]
    H = [0.30, 0.38, 0.44, 0.24, 0.34, 0.42, 0.36, 0.28, 0.20, 0.24][i]
    pals = DRY if i % 3 else DRY[:2] + DRY[3:]
    sp.shadow(r, 0.26 if i != 8 else 0.16)
    nb = [0, 0, 0, 0, 0, 0, 0, 0, 22, 170][i] or int(70 + r * 330)
    tips = tuft(sp, r, H, nb, pals, w=(1.4, 2.7), spread=0.75, bendr=(0.3, 1.2), droop=0.16, root=C(26, 22, 12) if i != 8 else None)
    for pts, base, df in tips:
        if rng.uniform() < (0.20 if i % 2 else 0.08):
            seed_head(sp, pts, base[1], C(176, 156, 108), 0.75, 6, df)

def g_grass_lush(sp, i):
    rng = sp.rng
    r = [0.17, 0.22, 0.26, 0.14, 0.24, 0.19, 0.28, 0.16, 0.09, 0.33][i]
    H = [0.26, 0.34, 0.42, 0.22, 0.30, 0.38, 0.33, 0.25, 0.18, 0.24][i]
    sp.shadow(r, 0.30 if i != 8 else 0.18)
    nb = [0, 0, 0, 0, 0, 0, 0, 0, 26, 210][i] or int(90 + r * 420)
    tuft(sp, r, H, nb, LUSH, w=(1.6, 3.2), spread=0.8, bendr=(0.3, 1.3), droop=0.20, root=C(12, 22, 10) if i != 8 else None)
    if i % 4 == 3:
        for k in range(int(rng.integers(3, 7))):                                 # clover and plantain leaves low in the clump
            p, a, d = in_disc(rng, r * 0.9)
            leaf(sp, (p[0], p[1], 0.0), rng.uniform(0.06, 0.10), a, 0.7, 1.35, rng.uniform(5, 8), jit(C(52, 96, 40), rng), p[1] + 0.02, (p[1] + r) / (2 * r), r, n=5)

def sward(sp, i, pals, root, H, bend):
    """A piece of closed turf: blades of about one height, evenly over a patch with a ragged edge."""
    rng = sp.rng
    r = [0.74, 0.62, 0.80, 0.68, 0.56, 0.76][i % 6]
    lob = [rng.uniform(0, 6.28) for _ in range(3)]
    n = int(1150 * r * r / 0.55)
    for k in range(n):
        p, a, d = in_disc(rng, r)
        rim = 0.80 + 0.12 * math.sin(a * 2 + lob[0]) + 0.08 * math.sin(a * 5 + lob[1])         # where the patch ends in this direction
        if d > rim and rng.uniform() < 0.35 + 3.0 * (d - rim): continue
        L = H * rng.uniform(0.55, 1.1) * (1.0 + 0.18 * math.sin(p[0] * 9 + lob[2]) * math.cos(p[1] * 7 + lob[0])) * (1 - 0.35 * max(0.0, d - 0.6))
        cols = [jit(c, rng, 0.11, 0.014, 0.10) for c in pals[int(rng.integers(len(pals)))]]
        th0 = rng.uniform(0.0, 0.35); phi = rng.uniform(0, 6.28)
        blade(sp, (p[0], p[1]), L, phi, th0, th0 + rng.uniform(*bend), rng.uniform(1.5, 2.9), cols, 0.85, r, light=0.25, dark_root=0.55)
    sp.blob(0, 0, r * MX * 0.78, r * MX * 0.39, root, 0.50, r * MX * 0.14)

def g_sward_lush(sp, i):
    sward(sp, i, LUSH if i % 3 else [LUSH[0], LUSH[1], LUSH[1], LUSH[3]], C(14, 24, 11), [0.20, 0.17, 0.23, 0.19, 0.15, 0.25][i % 6], (0.3, 1.3))

def g_sward_dry(sp, i):
    sward(sp, i, DRY if i % 2 else [DRY[0], DRY[1], DRY[2], DRY[2]], C(30, 26, 14), [0.19, 0.16, 0.22, 0.18, 0.15, 0.23][i % 6], (0.3, 1.2))

def g_grass_tall(sp, i):
    rng = sp.rng
    r = [0.20, 0.26, 0.16, 0.23][i % 4]
    H = [1.05, 1.30, 0.85, 1.15][i % 4]
    green = i % 2 == 1                       # every second clump is still green: wet meadows, river banks
    low = (LUSH[1:] if green else TALL[:2] + [LUSH[3]])
    high = ([REED[0], REED[2], LUSH[3]] if green else TALL)
    sp.shadow(r, 0.30)
    tuft(sp, r * 0.9, H * 0.45, int(70 + r * 220), low, w=(1.4, 2.6), spread=0.9, bendr=(0.4, 1.3), droop=0.2, root=C(18, 24, 12) if green else C(28, 22, 12))
    tips = tuft(sp, r * 0.7, H, int(46 + r * 150), high, w=(1.3, 2.2), spread=0.55, bendr=(0.15, 0.75), droop=0.05, hmin=0.62)
    for pts, base, df in tips:
        if rng.uniform() < 0.62:
            seed_head(sp, pts, base[1], C(150, 150, 104) if green else C(168, 148, 112), 1.25, 16, df)

def g_meadow_flowers(sp, i):
    rng = sp.rng
    r = [0.20, 0.24, 0.17, 0.26, 0.22, 0.19, 0.25, 0.21][i % 8]
    H = [0.30, 0.36, 0.26, 0.40, 0.33, 0.30, 0.38, 0.34][i % 8]
    kinds = [('daisy', C(214, 208, 190), C(186, 150, 44)), ('butter', C(196, 164, 48), None), ('knap', C(128, 92, 142), C(84, 56, 98)),
             ('poppy', C(158, 50, 38), C(30, 22, 20)), ('yarrow', C(206, 200, 182), None), ('corn', C(82, 100, 152), C(50, 56, 100)),
             ('daisy', C(214, 208, 190), C(186, 150, 44)), ('butter', C(200, 170, 56), None)]
    kind, col, eye = kinds[i % 8]
    sp.shadow(r, 0.28)
    tuft(sp, r, H * 0.85, int(70 + r * 300), LUSH, w=(1.5, 2.9), spread=0.85, bendr=(0.3, 1.3), droop=0.2, root=C(12, 22, 10))
    n = int(rng.integers(7, 14))
    for k in range(n):
        p, a, d = in_disc(rng, r * 0.85)
        L = H * rng.uniform(0.85, 1.35)
        df = (p[1] + r) / (2 * r)
        pts, z = blade(sp, (p[0], p[1]), L, a + rng.normal(0, 0.6), rng.uniform(0, 0.2), rng.uniform(0.15, 0.6), 1.3, [jit(c, rng) for c in WEED[0]], df, r, light=0.0, wtip=0.7, prof=0.4)
        tip = pts[-1]
        if kind == 'yarrow':
            for q in range(int(rng.integers(7, 12))):
                flower(sp, tip + np.array([rng.normal(0, 3.4), rng.normal(0, 1.5)]), p[1] + 0.002, rng.uniform(1.4, 2.1), col, None, df)
        elif kind == 'poppy':
            flower(sp, tip, p[1] + 0.002, rng.uniform(4.2, 5.6), col, eye, df)
        elif kind == 'butter':
            flower(sp, tip, p[1] + 0.002, rng.uniform(2.8, 3.8), col, None, df)
        else:
            flower(sp, tip, p[1] + 0.002, rng.uniform(3.3, 4.6), col, eye, df)

def g_weeds(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.22, 0.24, 0.20, 0.24, 0.26, 0.22, 0.25, 0.21][v]
    sp.shadow(r, 0.30)
    sp.blob(0, -0.02 * MZ, r * MX * 0.8, r * MX * 0.42, C(14, 20, 12), 0.6, r * MX * 0.15 + 1.5)
    tuft(sp, r * 0.95, 0.15, 30, WEED + [DRY[2]], w=(1.2, 2.2), spread=1.0, bendr=(0.4, 1.4), droop=0.3)
    if v in (0, 3, 6):          # dock: big ribbed leaves, some of them going brown, a rusty seed spike
        for k in range(int(rng.integers(10, 16))):
            p, a, d = in_disc(rng, r * 0.3)
            a = rng.uniform(0, 6.28)
            col = jit(C(52, 78, 40), rng, 0.16, 0.02, 0.12)
            if rng.uniform() < 0.18: col = jit(C(96, 78, 42), rng, 0.12)
            leaf(sp, (p[0], p[1], 0.0), rng.uniform(0.14, 0.32), a, rng.uniform(0.25, 0.8), rng.uniform(1.1, 1.9), rng.uniform(8, 15), col, p[1] + math.sin(a) * 0.08, (math.sin(a) + 1) / 2, r)
        for k in range(int(rng.integers(1, 4)) if v != 6 else 0):
            p, a, d = in_disc(rng, r * 0.2)
            pts, z = blade(sp, (p[0], p[1]), rng.uniform(0.40, 0.66), rng.uniform(0, 6.28), 0.03, rng.uniform(0.1, 0.35), 2.2, [C(40, 40, 22), C(92, 70, 40), C(112, 66, 40)], 1.0, r, wtip=1.0, prof=0.5)
            seed_head(sp, pts, p[1], C(118, 64, 40), 1.1, 30, 1.0)
    elif v in (1, 4):           # dandelion rosette with a few blooms and a clock
        for k in range(int(rng.integers(12, 18))):
            a = rng.uniform(0, 6.28)
            leaf(sp, (0.0, 0.0, 0.0), rng.uniform(0.11, 0.22), a, rng.uniform(0.9, 1.2), rng.uniform(1.45, 1.75), rng.uniform(4.5, 7.5), jit(C(56, 84, 42), rng, 0.14, 0.02, 0.12), math.sin(a) * 0.10, (math.sin(a) + 1) / 2, r, n=6)
        for k in range(int(rng.integers(2, 5))):
            p, a, d = in_disc(rng, r * 0.4)
            pts, z = blade(sp, (p[0], p[1]), rng.uniform(0.12, 0.26), a, 0.05, rng.uniform(0.1, 0.5), 1.3, [C(60, 80, 40), C(110, 124, 70)], 1.0, r, wtip=0.8, prof=0.3, light=0)
            if rng.uniform() < 0.3: flower(sp, pts[-1], p[1] + 0.12, rng.uniform(2.8, 3.6), C(190, 188, 178), None)
            else: flower(sp, pts[-1], p[1] + 0.12, rng.uniform(2.2, 3.0), C(196, 158, 40), C(172, 124, 30))
    else:                       # nettle and fireweed: ragged stems, leaves all the way up, hanging a little
        fire = v in (5, 7)
        for k in range(int(rng.integers(5, 10))):
            p, a, d = in_disc(rng, r * 0.7)
            L = rng.uniform(0.26, 0.48) * (1.45 if fire else 1.0)
            df = (p[1] + r) / (2 * r)
            pts, z = blade(sp, (p[0], p[1]), L, a, 0.03, rng.uniform(0.1, 0.5), 1.8, [C(32, 40, 24), C(60, 78, 42), C(86, 100, 54)], df, r, wtip=0.9, prof=0.5, n=12, light=0)
            for j in range(2, 12):
                f = j / 12.0
                uq = p[0] + (pts[j][0] - pts[0][0]) / MX
                zq = float(z[j])
                for q in range(2):
                    if rng.uniform() < 0.15: continue
                    col = jit(C(50, 80, 42), rng, 0.16, 0.02, 0.14) * (0.78 + 0.34 * f)
                    leaf(sp, (uq, p[1], zq), rng.uniform(0.05, 0.085) * (1.2 - f * 0.6), rng.uniform(0, 6.28), rng.uniform(1.0, 1.4), rng.uniform(1.7, 2.3), rng.uniform(3.6, 5.6) * (1.1 - f * 0.4), col, p[1] + 0.001 * j, df, r, n=4, vein=False)
            if fire and rng.uniform() < 0.75:       # fireweed: the first thing that flowers on burnt ground
                top = pts[8:]
                for q in range(int(rng.integers(10, 18))):
                    f = rng.uniform(0, 1)
                    jj = min(len(top) - 2, int(f * (len(top) - 1)))
                    pp = top[jj] + (top[jj + 1] - top[jj]) * rng.uniform(0, 1) + np.array([rng.normal(0, 1.6) * (1.1 - f), rng.normal(0, 0.6)])
                    flower(sp, pp, p[1] + 0.02, rng.uniform(1.1, 1.8) * (1.15 - 0.5 * f), C(150, 70, 124), None, df)

def frond(sp, base, L, phi, H, col, depth, depth_f, rad, pin=0.085, n=16):
    """One fern frond: an arching rachis with pinnae left and right that shorten towards the tip."""
    rng = sp.rng
    t = np.linspace(0, 1, n + 1)
    R = math.sqrt(max(L * L - H * H, 1e-4))
    rr = R * t
    z = H * (2.2 * t - 1.35 * t * t) / 0.85
    u = base[0] + rr * math.cos(phi); v = base[1] + rr * math.sin(phi)
    pts = proj(u, v, z)
    sh = shade_of(pts, base[0], rad, depth_f)
    stem_c = np.clip(col * 0.6 * sh, 0, 1)
    px, py = -math.sin(phi), math.cos(phi)                   # across the frond, on the ground
    for j in range(2, n + 1):
        f = t[j]
        ln = pin * min(1.0, f / 0.22) * (1.0 - f) ** 0.75 + 0.008
        for sd in (-1, 1):
            droop = 0.30 * ln
            a = np.array([u[j], v[j], z[j]])
            fwd = 0.35 * ln
            b = a + np.array([sd * px * ln + math.cos(phi) * fwd, sd * py * ln + math.sin(phi) * fwd, -droop])
            pa = proj(a[0], a[1], a[2]); pb = proj(b[0], b[1], b[2])
            mid = (pa + pb) * 0.5 + np.array([0, -0.6])
            lit = 1.22 if (pb[0] - pa[0]) * -0.8 + (pb[1] - pa[1]) * -0.6 > 0 else 0.78
            c = jit(col, rng, 0.10, 0.012, 0.08) * sh * lit * (0.82 + 0.3 * f)
            d = pb - pa; dl = math.hypot(d[0], d[1]) + 1e-6
            nn = np.array([-d[1], d[0]]) / dl
            wd = max(0.9, 3.2 * (1 - f * 0.6))
            sp.poly(depth + 0.0001 * j, [pa - nn * wd * 0.3, mid - nn * wd * 0.5, pb, mid + nn * wd * 0.5, pa + nn * wd * 0.3], c)
    for j in range(n):
        sp.line(depth + 0.0001 * j, [pts[j], pts[j + 1]], stem_c, 1.0 if j < n * 0.6 else 0.7)
    sp.h = max(sp.h, float(z.max()))

def g_ferns(sp, i):
    rng = sp.rng
    v = i % 8
    R = [0.38, 0.47, 0.34, 0.52, 0.43, 0.37, 0.50, 0.40][v]
    H = [0.30, 0.44, 0.28, 0.62, 0.36, 0.42, 0.70, 0.34][v]
    base_col = [C(64, 110, 46), C(58, 102, 48), C(74, 116, 46), C(54, 100, 48), C(124, 98, 46), C(66, 108, 44), C(58, 106, 52), C(106, 110, 50)][v]
    sp.shadow(R * 0.6, 0.32)
    sp.blob(0, -0.02 * MZ, R * MX * 0.45, R * MX * 0.24, C(12, 20, 10), 0.7, R * MX * 0.1 + 1.5)
    n = int(rng.integers(8, 13))
    for k in range(n):
        phi = 2 * math.pi * (k + rng.uniform(-0.35, 0.35)) / n
        L = math.hypot(R, H) * rng.uniform(0.72, 1.05)
        hh = H * rng.uniform(0.55, 1.0) * (0.75 + 0.25 * (1 - abs(math.cos(phi))))
        df = (math.sin(phi) + 1) / 2
        frond(sp, (0.02 * math.cos(phi), 0.02 * math.sin(phi)), L, phi, hh, jit(base_col, rng, 0.12, 0.015, 0.1), math.sin(phi) * 0.12, df, R, pin=rng.uniform(0.07, 0.10))
    for k in range(int(rng.integers(0, 3))):      # young fronds still rolled up
        p, a, d = in_disc(rng, 0.05)
        pts, z = blade(sp, (p[0], p[1]), H * rng.uniform(0.5, 0.8), a, 0.05, 2.6, 2.0, [C(40, 60, 28), C(86, 112, 50), C(120, 130, 60)], 1.0, R, wtip=1.2, prof=0.4, bend=3.0, depth=0.05)

def g_reeds(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.16, 0.22, 0.13, 0.25, 0.19, 0.15, 0.23, 0.18][v]
    H = [1.45, 1.80, 1.25, 1.95, 1.60, 1.35, 1.70, 1.55][v]
    pals = REED if v not in (2, 5) else [REED[1], TALL[0]]
    sp.shadow(r, 0.30)
    sp.blob(0, -0.03 * MZ, r * MX * 0.9, r * MX * 0.48, C(14, 18, 10), 0.7, r * MX * 0.16 + 1.5)
    tuft(sp, r, H * 0.42, int(26 + r * 100), pals, w=(2.2, 3.8), spread=0.5, bendr=(0.2, 0.9), droop=0.25)
    n = int(7 + r * 50)
    for k in range(n):
        p, a, d = in_disc(rng, r * 0.85)
        df = (p[1] + r) / (2 * r)
        L = H * rng.uniform(0.6, 1.0)
        cols = [jit(c, rng, 0.1) for c in pals[int(rng.integers(len(pals)))]]
        th1 = rng.uniform(0.04, 0.26)
        phi = a + rng.normal(0, 0.8)
        pts, z = blade(sp, (p[0], p[1]), L, phi, 0.02, th1, rng.uniform(2.4, 3.4), cols, df, r, wtip=1.1, prof=0.5, n=14, wav=0.02)
        for j in range(int(rng.integers(2, 5))):                   # long leaves leaving the stem
            f = rng.uniform(0.18, 0.72)
            jj = int(f * 14)
            ub = p[0] + (pts[jj][0] - pts[0][0]) / MX
            ph2 = rng.uniform(0, 6.28)
            sp._leafmark = sp._n                                  # only this leaf is lifted, not the stems and the tuft before it
            lb, lz = blade(sp, (ub, p[1]), L * rng.uniform(0.28, 0.5), ph2, rng.uniform(0.25, 0.5), rng.uniform(1.3, 2.4), rng.uniform(2.6, 4.2), cols[1:] + [cols[-1]], df, r, wtip=0.4, prof=0.9, n=9, depth=p[1] + 0.0005, dark_root=0.0)
            off = np.array([0.0, -float(z[jj]) * MZ])
            # lift the leaf to where it leaves the stem
            for op_i in range(len(sp.ops) - 1, -1, -1):
                o = sp.ops[op_i]
                if o[1] <= sp._leafmark: break
                if o[2] == 'p': sp.ops[op_i] = (o[0], o[1], o[2], o[3] + off, o[4])
                elif o[2] == 'l': sp.ops[op_i] = (o[0], o[1], o[2], (o[3][0] + off, o[3][1]), o[4])
            sp._leafmark = sp._n
            sp.h = max(sp.h, float(z[jj]) + float(lz.max()))
        sp._leafmark = sp._n
        if rng.uniform() < (0.5 if v not in (2,) else 0.25) and L > H * 0.72:       # cattail
            k0 = 9; k1 = 12
            a0 = pts[k0]; a1 = pts[k1]
            d = a1 - a0; dl = math.hypot(d[0], d[1]) + 1e-6
            nn = np.array([-d[1], d[0]]) / dl
            wd = rng.uniform(4.6, 6.2)
            cb = jit(C(74, 46, 26), rng, 0.12) * (0.82 + 0.18 * df)
            q = [a0 + (a1 - a0) * f for f in np.linspace(0, 1, 6)]
            ws = [0.55, 0.95, 1.0, 1.0, 0.95, 0.5]
            Lp = [q[m] - nn * wd * ws[m] * 0.5 for m in range(6)]; Rp = [q[m] + nn * wd * ws[m] * 0.5 for m in range(6)]
            sp.poly(p[1] + 0.001, Lp + Rp[::-1], cb)
            sp.poly(p[1] + 0.0011, [q[m] - nn * wd * ws[m] * 0.42 for m in range(6)] + [q[m] - nn * wd * ws[m] * 0.08 for m in range(5, -1, -1)], np.clip(cb * 1.5 + 0.03, 0, 1))
            sp.poly(p[1] + 0.0011, [q[m] + nn * wd * ws[m] * 0.2 for m in range(6)] + [q[m] + nn * wd * ws[m] * 0.5 for m in range(5, -1, -1)], cb * 0.62)

def g_heather(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.24, 0.30, 0.20, 0.34, 0.27, 0.22, 0.32, 0.26][v]
    H = [0.26, 0.34, 0.22, 0.40, 0.30, 0.24, 0.36, 0.28][v]
    bloom = [C(152, 74, 146), C(168, 88, 158), C(138, 62, 134), C(176, 104, 168), C(150, 70, 142), C(116, 88, 82), C(162, 78, 150), C(144, 66, 138)][v]
    sp.shadow(r, 0.32)
    sp.blob(0, -H * 0.25 * MZ, r * MX * 0.85, r * MX * 0.42 + H * MZ * 0.25, C(22, 22, 16), 0.80, r * MX * 0.10 + 1.5)
    lumps = [(rng.uniform(0, 6.28), rng.uniform(0.15, 0.4)) for _ in range(3)]       # the cushion is never a clean dome
    n = int(120 + r * 460)
    for k in range(n):
        p, a, d = in_disc(rng, r)
        df = (p[1] + r) / (2 * r)
        bump = 1.0 + sum(amp * math.cos((a - a0) * (2 + q)) for q, (a0, amp) in enumerate(lumps)) * 0.35
        L = H * math.sqrt(max(0.05, 1 - d * d * 0.85)) * rng.uniform(0.6, 1.05) * bump
        phi = a + rng.normal(0, 0.5)
        th0 = 0.1 + 0.6 * d
        pts, z = blade(sp, (p[0], p[1]), L, phi, th0, th0 + rng.uniform(0.0, 0.5), 1.5, [C(30, 28, 20), jit(C(52, 58, 36), rng), jit(C(74, 88, 50), rng)], df, r, wtip=0.9, prof=0.3, n=6, light=0.2, dark_root=0.35)
        if rng.uniform() < (0.14 if v != 5 else 0.75): continue                    # a sprig without bloom
        for q in range(int(rng.integers(3, 7))):
            f = rng.uniform(0.55, 1.0)
            j = min(5, int(f * 6))
            pp = pts[j] + (pts[j + 1] - pts[j]) * (f * 6 - j) + np.array([rng.normal(0, 0.9), rng.normal(0, 0.6)])
            lightf = 0.95 - 0.30 * (p[0] / r) - 0.30 * (1 - df) + 0.35 * (f - 0.75)
            c = jit(bloom, rng, 0.12, 0.02, 0.15) * lightf
            sp.disc(p[1] + 0.001, pp[0], pp[1], rng.uniform(0.7, 1.15), rng.uniform(0.7, 1.1), c)

def g_moss_tufts(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.20, 0.28, 0.16, 0.32, 0.24, 0.18, 0.30, 0.22][v]
    base_c = [C(50, 72, 32), C(56, 78, 34), C(44, 66, 34), C(62, 80, 36), C(52, 74, 38), C(74, 82, 40), C(46, 70, 32), C(58, 74, 40)][v]
    sp.shadow(r * 0.9, 0.20, 0.02, 0.01)
    cush = []
    for k in range(int(rng.integers(4, 8))):
        p, a, d = in_disc(rng, r * 0.7)
        cush.append((p[0], p[1], r * rng.uniform(0.22, 0.48), rng.uniform(0.02, 0.05)))
    for (cu, cv, cr, ch) in cush:
        pc = proj(cu, cv, 0.0)
        sp.disc(cv - 0.2, pc[0] + 1.0, pc[1] - ch * MZ * 0.3 + 0.8, cr * MX, cr * MX * 0.5 + ch * MZ * 0.3, base_c * 0.36)
    for (cu, cv, cr, ch) in cush:
        n = int(300 * (cr / 0.15) ** 2)
        for k in range(n):
            p, a, d = in_disc(rng, cr)
            z = ch * math.sqrt(max(0.0, 1 - d * d))
            pp = proj(cu + p[0], cv + p[1], z)
            lightf = 0.86 - 0.26 * (p[0] / cr) - 0.26 * (p[1] / cr) + rng.normal(0, 0.12)
            c = jit(base_c, rng, 0.10, 0.025, 0.14) * np.clip(lightf, 0.4, 1.25)
            rr = rng.uniform(0.6, 1.3)
            sp.disc(cv - 0.1 + 0.0001 * k, pp[0], pp[1], rr, rr * 0.75, c)
        sp.h = max(sp.h, ch)
    for k in range(int(rng.integers(3, 9))):                 # spore stalks: tiny rust-brown hairs
        cu, cv, cr, ch = cush[int(rng.integers(len(cush)))]
        p, a, d = in_disc(rng, cr * 0.7)
        b0 = proj(cu + p[0], cv + p[1], ch * 0.8); b1 = proj(cu + p[0] + rng.normal(0, 0.006), cv + p[1], ch + rng.uniform(0.02, 0.045))
        sp.line(cv + 0.2, [b0, b1], jit(C(120, 84, 48), rng, 0.15), 0.6)
    if v in (2, 5, 7):
        tuft(sp, r * 0.5, 0.10, 14, [LUSH[3], DRY[2]], w=(1.2, 1.8), spread=1.0)

def twig(sp, base, L, phi, th, depth, depth_f, rad, col, w, lvl, leaf_col=None, leaf_p=0.0, ash=0.0, z0=0.0):
    """A woody twig that forks: used for the scrub sets."""
    rng = sp.rng
    n = 5
    pts, u, v, z = curve(L, th, th + rng.uniform(-0.25, 0.4), n, phi, base, rng, 0.12, z0=z0)
    t = np.linspace(0, 1, n + 1)
    ws = w * (1 - 0.45 * t)
    sh = shade_of(pts, base[0], rad, depth_f)
    c = np.repeat((jit(col, rng, 0.1) * sh)[None, :], n, axis=0)
    sp.stroke(pts, ws, c, depth, 0.0)
    if ash > 0:
        for j in range(n):
            sp.line(depth, [pts[j] + np.array([-0.3, -ws[j] * 0.4]), pts[j + 1] + np.array([-0.3, -ws[j + 1] * 0.4])], np.clip(col * 1.9 + 0.12, 0, 1), max(0.6, ws[j] * 0.35), ash)
    sp.h = max(sp.h, float(z.max()))
    if leaf_col is not None:
        for j in range(1, n + 1):
            if rng.uniform() < leaf_p:
                leaf(sp, (u[j], v[j], z[j]), rng.uniform(0.03, 0.055), rng.uniform(0, 6.28), rng.uniform(0.6, 1.4), rng.uniform(1.2, 2.0), rng.uniform(2.6, 4.0), jit(leaf_col, rng, 0.14, 0.015, 0.15), depth + 0.0002, depth_f, rad, n=3, vein=False)
    if lvl > 0:
        for k in range(int(rng.integers(2, 4))):
            j = int(rng.integers(2, n + 1))
            twig(sp, (u[j], v[j]), L * rng.uniform(0.5, 0.75), phi + rng.normal(0, 1.1), th + rng.uniform(0.2, 0.75), depth + 0.0001, depth_f, rad, col, w * 0.62, lvl - 1, leaf_col, leaf_p, ash, z0=float(z[j]))

def g_ash_scrub(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.22, 0.28, 0.18, 0.30, 0.24, 0.20, 0.26, 0.22][v]
    H = [0.34, 0.46, 0.28, 0.62, 0.40, 0.30, 0.54, 0.36][v]
    sp.shadow(r, 0.26)
    sp.blob(0.0, 0.0, r * MX * 0.9, r * MX * 0.42, C(120, 116, 108), 0.30, r * MX * 0.2 + 2)      # a drift of ash at the foot
    tuft(sp, r, H * 0.42, int(30 + r * 110), ASHG + [DEAD[1]], w=(1.2, 2.2), spread=1.0, bendr=(0.4, 1.4), droop=0.3, root=C(22, 20, 18))
    for k in range(int(rng.integers(3, 6))):
        p, a, d = in_disc(rng, r * 0.45)
        df = (p[1] + r) / (2 * r)
        twig(sp, (p[0], p[1]), H * rng.uniform(0.45, 0.7), a + rng.normal(0, 0.5), rng.uniform(0.05, 0.5), p[1], df, r, C(52, 46, 42), rng.uniform(2.0, 3.0), 2,
             leaf_col=C(118, 114, 98) if v % 2 == 0 else C(96, 88, 66), leaf_p=0.22 if v % 3 else 0.08, ash=0.55)

def g_dead_grass(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.20, 0.25, 0.16, 0.28, 0.22, 0.18, 0.26, 0.21][v]
    H = [0.22, 0.30, 0.18, 0.36, 0.26, 0.20, 0.32, 0.24][v]
    sp.shadow(r, 0.22)
    sp.blob(0, 0, r * MX * 0.9, r * MX * 0.45, C(34, 28, 20), 0.55, r * MX * 0.16 + 1.5)
    lay = rng.uniform(0, 6.28)                                       # the wind laid it all one way
    n = int(60 + r * 300)
    for k in range(n):
        p, a, d = in_disc(rng, r)
        df = (p[1] + r) / (2 * r)
        flat = rng.uniform() < 0.55
        L = H * rng.uniform(0.6, 1.2) * (1.5 if flat else 1.0)
        phi = lay + rng.normal(0, 0.55) if flat else a + rng.normal(0, 0.8)
        th0 = rng.uniform(0.5, 1.0) if flat else rng.uniform(0.0, 0.4)
        th1 = rng.uniform(1.35, 1.62) if flat else th0 + rng.uniform(0.3, 1.2)
        cols = [jit(c, rng, 0.1, 0.01, 0.12) for c in DEAD[int(rng.integers(len(DEAD)))]]
        blade(sp, (p[0], p[1]), L, phi, th0, th1, rng.uniform(1.3, 2.4), cols, df, r, light=0.2, dark_root=0.35)

def g_crop_stubble(sp, i):
    rng = sp.rng
    v = i % 6
    # rows run along the world x axis: on screen to the lower right, 2:1
    ax = np.array([1.0, 1.0]) / math.sqrt(2.0)          # world +x in (u, v) ground axes (v is not yet foreshortened)
    ay = np.array([-1.0, 1.0]) / math.sqrt(2.0)
    for row in (-0.33, 0.0, 0.33):
        sp_n = 9
        for k in range(sp_n):
            s = (k + 0.5) / sp_n - 0.5 + rng.normal(0, 0.012)
            if rng.uniform() < (0.10 + 0.08 * v): continue
            g = ax * s * 1.0 + ay * (row + rng.normal(0, 0.012))
            for q in range(int(rng.integers(2, 5))):
                b = g + rng.normal(0, 0.012, 2)
                L = rng.uniform(0.07, 0.16)
                df = (b[1] + 0.5) / 1.0
                cols = [jit(c, rng, 0.12, 0.01, 0.12) for c in STRAW[0]]
                blade(sp, (b[0], b[1]), L, rng.uniform(0, 6.28), rng.uniform(0.0, 0.35), rng.uniform(0.1, 0.6), rng.uniform(1.8, 2.6), cols, df, 0.5, wtip=1.5, prof=0.3, n=3, light=0.2, dark_root=0.5)
            pg = proj(g[0], g[1], 0.0)
            sp.blob(pg[0] + 1.5, pg[1] + 1.0, 5.0, 2.6, C(10, 8, 6), 0.30, 2.0)
    for k in range(int(rng.integers(8, 16))):               # straw left lying between the rows
        g = ax * rng.uniform(-0.5, 0.5) + ay * rng.uniform(-0.45, 0.45)
        a = rng.uniform(0, 6.28); L = rng.uniform(0.06, 0.16)
        p0 = proj(g[0], g[1], 0.0); p1 = proj(g[0] + math.cos(a) * L, g[1] + math.sin(a) * L, 0.0)
        sp.line(g[1] - 1.0, [p0, p1], jit(C(150, 126, 76), rng, 0.15), rng.uniform(0.7, 1.2), 0.9)
    sp.h = max(sp.h, 0.16)

def g_mushrooms_small(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.12, 0.16, 0.10, 0.18, 0.14, 0.12, 0.17, 0.13][v]
    cap_c = [C(132, 92, 56), C(150, 112, 70), C(110, 70, 48), C(176, 160, 132), C(140, 84, 50), C(168, 150, 110), C(96, 62, 46), C(150, 138, 96)][v]
    glow = v in (3, 7)
    sp.shadow(r, 0.24)
    sp.blob(0, 0, r * MX * 0.85, r * MX * 0.42, C(24, 20, 14), 0.5, r * MX * 0.18 + 1.5)
    tuft(sp, r, 0.09, 10, [DRY[2], DEAD[0]], w=(1.1, 1.8), spread=1.0)
    ms = []
    for k in range(int(rng.integers(3, 8))):
        p, a, d = in_disc(rng, r * 0.8)
        ms.append((p[1], p[0], rng.uniform(0.05, 0.11) * (1.2 - 0.3 * d)))
    for (pv, pu, hh) in sorted(ms):
        lean = rng.normal(0, 0.15)
        b = proj(pu, pv, 0.0); t = proj(pu + lean * hh, pv, hh)
        sw = max(1.6, hh * MZ * 0.20)
        stem = C(188, 176, 150) if not glow else C(170, 190, 150)
        sp.poly(pv, [b + [-sw * 0.6, 0], b + [sw * 0.6, 0], t + [sw * 0.45, 0], t + [-sw * 0.45, 0]], stem * 0.80)
        sp.poly(pv, [b + [-sw * 0.6, 0], b + [-sw * 0.05, 0], t + [-sw * 0.05, 0], t + [-sw * 0.45, 0]], stem)
        cr = hh * MZ * rng.uniform(0.42, 0.62)
        c = jit(cap_c, rng, 0.12, 0.012, 0.12)
        sp.disc(pv + 0.0005, t[0], t[1] + cr * 0.16, cr * 0.98, cr * 0.36, c * 0.42)                       # gills in shadow
        m = 12
        dome = [(t[0] + math.cos(math.pi * q / m) * cr, t[1] + cr * 0.12 - math.sin(math.pi * q / m) * cr * 0.72) for q in range(m + 1)]
        sp.poly(pv + 0.001, dome, c * 0.80)
        sp.poly(pv + 0.0011, [(t[0] - cr * 0.1 + math.cos(math.pi * (0.25 + 0.75 * q / m)) * cr * 0.9, t[1] + cr * 0.08 - math.sin(math.pi * (0.25 + 0.75 * q / m)) * cr * 0.70) for q in range(m + 1)], c)
        sp.disc(pv + 0.0012, t[0] - cr * 0.36, t[1] - cr * 0.36, cr * 0.28, cr * 0.16, np.clip(c * 1.3 + 0.06, 0, 1))
        if glow: sp.disc(pv + 0.0013, t[0] + cr * 0.2, t[1] - cr * 0.2, cr * 0.12, cr * 0.09, C(170, 214, 120))
        sp.h = max(sp.h, hh + cr / MZ)

def g_rubble_weeds(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.22, 0.26, 0.18, 0.28, 0.24, 0.20, 0.27, 0.23][v]
    sp.shadow(r, 0.26)
    sp.blob(0, 0, r * MX * 0.9, r * MX * 0.45, C(40, 36, 32), 0.45, r * MX * 0.2 + 2)
    for k in range(int(rng.integers(5, 10))):
        p, a, d = in_disc(rng, r * 0.9)
        kind = rng.uniform()
        col = C(112, 108, 100) if kind < 0.55 else (C(122, 64, 48) if kind < 0.85 else C(84, 82, 80))
        stone(sp, p[0], p[1], rng.uniform(0.025, 0.065), col)
    for k in range(int(rng.integers(3, 6))):
        p, a, d = in_disc(rng, r * 0.75)
        df = (p[1] + r) / (2 * r)
        if rng.uniform() < 0.5:        # thistle: jagged grey-green leaves around a short stem
            for q in range(int(rng.integers(5, 9))):
                ph = rng.uniform(0, 6.28)
                leaf(sp, (p[0], p[1], 0.0), rng.uniform(0.09, 0.17), ph, rng.uniform(0.5, 1.0), rng.uniform(1.2, 1.7), rng.uniform(3.5, 5.5), jit(C(82, 104, 76), rng, 0.14), p[1] + math.sin(ph) * 0.04, df, r, n=5)
            if rng.uniform() < 0.6:
                pts, z = blade(sp, (p[0], p[1]), rng.uniform(0.22, 0.42), a, 0.03, rng.uniform(0.1, 0.4), 1.8, [C(44, 52, 36), C(86, 100, 70)], df, r, wtip=1.0, prof=0.4, light=0)
                flower(sp, pts[-1], p[1] + 0.05, rng.uniform(2.2, 3.0), C(132, 84, 132), None, df)
        else:
            tuft(sp, 0.07, rng.uniform(0.16, 0.30), 18, [DRY[2], WEED[1], DEAD[0]], w=(1.2, 2.2), spread=1.0, center=(p[0], p[1]))

def g_salt_scrub(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.22, 0.28, 0.18, 0.30, 0.24, 0.20, 0.26, 0.23][v]
    H = [0.22, 0.30, 0.18, 0.38, 0.26, 0.20, 0.34, 0.24][v]
    red = v in (1, 4, 6)
    for k in range(int(rng.integers(3, 6))):                # salt crust on the ground
        p, a, d = in_disc(rng, r * 0.9)
        pc = proj(p[0], p[1], 0.0)
        sp.blob(pc[0], pc[1], rng.uniform(0.05, 0.11) * MX, rng.uniform(0.03, 0.05) * MX, C(206, 202, 190), rng.uniform(0.25, 0.5), 2.2)
    sp.shadow(r * 0.8, 0.24)
    sp.blob(0, -H * 0.2 * MZ, r * MX * 0.7, r * MX * 0.36 + H * MZ * 0.2, C(34, 36, 28), 0.6, r * MX * 0.12 + 1.5)
    for k in range(int(30 + r * 150)):
        p, a, d = in_disc(rng, r * 0.8)
        df = (p[1] + r) / (2 * r)
        L = H * math.sqrt(max(0.1, 1 - d * d * 0.8)) * rng.uniform(0.6, 1.05)
        cols = [jit(c, rng, 0.1) for c in SAGE[int(rng.integers(2))]]
        if red and rng.uniform() < 0.6: cols = [C(50, 34, 28), jit(C(112, 68, 54), rng), jit(C(134, 88, 68), rng), jit(C(150, 114, 94), rng)]
        pts, z = blade(sp, (p[0], p[1]), L, a + rng.normal(0, 0.6), 0.1 + 0.6 * d, 0.3 + 0.7 * d + rng.uniform(0, 0.4), rng.uniform(2.0, 3.2), cols, df, r, wtip=1.5, prof=0.35, n=6, light=0.3, dark_root=0.4)
        for q in range(int(rng.integers(1, 4))):            # stubby side joints
            j = int(rng.integers(2, 6))
            e = pts[j] + np.array([rng.choice([-1, 1]) * rng.uniform(2.0, 4.5), -rng.uniform(1.5, 4.5)])
            sp.line(p[1] + 0.0002, [pts[j], e], np.clip(cols[2] * shade_of(pts, p[0], r, df), 0, 1), rng.uniform(1.5, 2.3))
    for k in range(int(rng.integers(10, 22))):              # salt grains caught in the twigs
        p, a, d = in_disc(rng, r * 0.8)
        pc = proj(p[0], p[1], rng.uniform(0, 0.03))
        sp.disc(p[1] + 0.3, pc[0], pc[1], rng.uniform(0.6, 1.1), rng.uniform(0.5, 0.8), C(222, 218, 206), rng.uniform(0.5, 0.9))

def g_ivy_ground(sp, i):
    rng = sp.rng
    v = i % 8
    r = [0.38, 0.48, 0.32, 0.54, 0.44, 0.36, 0.50, 0.40][v]
    base_c = [C(38, 70, 36), C(34, 64, 38), C(44, 76, 38), C(36, 66, 34), C(42, 72, 40), C(80, 62, 38), C(38, 68, 38), C(46, 74, 36)][v]
    sp.blob(0, 0, r * MX * 0.75, r * MX * 0.38, C(8, 12, 6), 0.46, r * MX * 0.16 + 2)
    nv = int(rng.integers(6, 11))
    for k in range(nv):
        a = 2 * math.pi * (k + rng.uniform(-0.4, 0.4)) / nv
        pos = np.array([0.0, 0.0]); L = r * rng.uniform(0.55, 1.05)
        steps = max(3, int(L / 0.04))
        prev = proj(pos[0], pos[1], 0.0)
        for s_ in range(steps):
            a += rng.normal(0, 0.30)
            pos = pos + np.array([math.cos(a), math.sin(a)]) * 0.04
            cur = proj(pos[0], pos[1], 0.004)
            sp.line(-1.0, [prev, cur], C(34, 28, 18), 1.2)
            prev = cur
            for q in range(int(rng.integers(1, 4))):
                la = a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.6)
                ll = rng.uniform(0.05, 0.095) * (1.0 - 0.4 * s_ / steps)
                c = jit(base_c if rng.uniform() < 0.9 else C(98, 68, 40), rng, 0.16, 0.02, 0.15)
                g = pos + rng.normal(0, 0.012, 2)
                ivy_leaf(sp, g, ll, la, c, g[1] + rng.uniform(0, 0.01))
    sp.h = max(sp.h, 0.05)

def ivy_leaf(sp, g, L, a, col, depth):
    """A lobed leaf lying nearly flat: lit half and shaded half, pale midrib and side veins."""
    rng = sp.rng
    ca, sa = math.cos(a), math.sin(a)
    shape_l = [(0.0, 0.0), (0.10, 0.46), (0.34, 0.60), (0.48, 0.38), (0.74, 0.40), (1.0, 0.0)]
    tilt = rng.uniform(0.0, 0.03)
    def P(x, y):
        return proj(g[0] + (x * ca - y * sa) * L, g[1] + (x * sa + y * ca) * L, 0.006 + tilt * x)
    left = [P(x, y) for x, y in shape_l]
    right = [P(x, -y) for x, y in shape_l]
    mid_n = P(0.5, 0.3) - P(0.5, -0.3)
    lit_left = (mid_n[0] * -0.8 + mid_n[1] * -0.6) > 0
    hi = np.clip(col * 1.16, 0, 1); lo = col * 0.72
    sp.poly(depth, left, hi if lit_left else lo)
    sp.poly(depth, right, lo if lit_left else hi)
    vein = np.clip(col * 1.55 + 0.05, 0, 1)
    sp.line(depth, [P(0, 0), P(0.95, 0)], vein, 0.6)
    if L > 0.065:
        sp.line(depth, [P(0.12, 0), P(0.36, 0.44)], vein, 0.45); sp.line(depth, [P(0.12, 0), P(0.36, -0.44)], vein, 0.45)

GEN = {'grass_dry': (g_grass_dry, 10), 'grass_lush': (g_grass_lush, 10), 'grass_tall': (g_grass_tall, 4), 'meadow_flowers': (g_meadow_flowers, 8),
       'weeds': (g_weeds, 8), 'ferns': (g_ferns, 8), 'reeds': (g_reeds, 8), 'heather': (g_heather, 8), 'moss_tufts': (g_moss_tufts, 8),
       'ash_scrub': (g_ash_scrub, 8), 'dead_grass': (g_dead_grass, 8), 'crop_stubble': (g_crop_stubble, 6), 'mushrooms_small': (g_mushrooms_small, 8),
       'rubble_weeds': (g_rubble_weeds, 8), 'salt_scrub': (g_salt_scrub, 8), 'ivy_ground': (g_ivy_ground, 8),
       'sward_lush': (g_sward_lush, 6), 'sward_dry': (g_sward_dry, 6)}

def paint(set_name, i):
    fn, _ = GEN[set_name]
    sp = Sprite(zlib.crc32(('%s_%d' % (set_name, i)).encode()))
    sp._leafmark = 0
    fn(sp, i)
    img, anchor = sp.render()
    out, anchor = finish(img, anchor, zlib.crc32(('g%s%d' % (set_name, i)).encode()), ao=0.0 if set_name in ('crop_stubble', 'ivy_ground', 'moss_tufts', 'sward_lush', 'sward_dry') else 0.22)
    return out, anchor, round(max(0.04, sp.h), 2)

# ---------------------------------------------------------------- Tristan's prairie grass
def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def photo_sprites():
    """Cuts of welt_vorlagen/26_praeriegras.png: the whole clump and wedges of it, cream background keyed out,
    colour matched to the rendered props (darker, a little less saturated), resampled to 2 px per logical px."""
    if not os.path.exists(PHOTO): return []
    a = np.asarray(Image.open(PHOTO).convert('RGBA')).astype(np.float32) / 255.0
    rgb, al = a[..., :3].copy(), a[..., 3].copy()
    l = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    sat = rgb.max(2) - rgb.min(2)
    m = (al > 0.3) & (sat < 0.13) & (l > 0.62)
    B = np.median(rgb[m], axis=0) if m.sum() > 500 else np.array([0.9, 0.87, 0.81], dtype=np.float32)
    # the picture stands on a cream card that also shows between the stalks: key it out and un-mix it from the edges
    d = np.sqrt((((rgb - B) * np.array([1.0, 1.0, 1.25])) ** 2).sum(2))
    h, w = al.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    low = smooth(yy, 540.0, 590.0)                               # near the ground the card is shaded: key harder there
    k = smooth(d, 0.05 + 0.07 * low, 0.14 + 0.16 * low)
    kk = np.clip(k, 0.75, 1)[..., None]
    rgb = np.clip((rgb - (1 - kk) * B) / kk, 0, 1)
    al = np.clip(al * k * 1.1, 0, 1)
    al = al * (1 - smooth(yy, 598.0, 607.0))                     # nothing below the root
    al = smooth(al, 0.06, 0.85)
    # colour match (tools/art_world2d.py grade): gamma 1.08, gain 0.80, saturation 0.94, highlights held back
    c = np.clip(rgb, 0, 1) ** 1.08 * 0.80
    ll = (c @ np.array([0.299, 0.587, 0.114], dtype=np.float32))[..., None]
    c = ll + (c - ll) * 0.94
    c = c - np.clip(c - 0.62, 0, 1) * 0.45
    c = c * np.array([0.97, 1.0, 0.93], dtype=np.float32)          # the plumes of the picture are a little pink for the Iron Basin: towards straw
    bx, by = 262.0, 600.0                                        # where the clump leaves the ground
    c = c * (1 - 0.38 * np.clip(1 - (by - yy) / 130.0, 0, 1) ** 1.3)[..., None]   # dark roots like the painted sets
    c = c * (1.0 + 0.07 * np.clip((bx - xx) / 220.0, -1, 1))[..., None]            # a touch of key light from the left
    ang = np.degrees(np.arctan2(xx - bx, by - yy))               # 0 = straight up, negative = left
    rad = np.hypot(xx - bx, by - yy)
    out = []
    #        name    wedge (deg)   height m, mirror
    cuts = [('p0', (-90, 90), 1.30, False), ('p1', (-90, 90), 1.05, True), ('p2', (-75, -4), 1.10, False), ('p3', (-26, 28), 1.20, False),
            ('p4', (2, 75), 1.05, False), ('p5', (-42, 10), 0.90, True)]
    for name, (a0, a1), hm, mirror in cuts:
        wgt = smooth(ang, a0 - 7, a0 + 7) * (1 - smooth(ang, a1 - 7, a1 + 7)) if (a0, a1) != (-90, 90) else np.ones_like(ang)
        core = 1 - smooth(rad, 30, 80)                           # every cut keeps the root
        if (a0, a1) != (-90, 90):
            mid = (a0 + a1) * 0.5
            wgt = np.maximum(wgt, core * (1 - smooth(np.abs(ang - mid * 0.4), 50, 80)))
        img = np.dstack([c, al * wgt])
        ys, xs = np.nonzero(img[..., 3] > 0.04)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        crop = img[y0:y1, x0:x1]
        if mirror: crop = crop[:, ::-1]
        ph = int(round(hm * MZ * (y1 - y0) / (by - y0)))
        sc = ph / float(y1 - y0)
        pw = max(2, int(round((x1 - x0) * sc)))
        pm = crop.copy(); pm[..., :3] *= pm[..., 3:4]
        small = np.asarray(Image.fromarray((np.clip(pm, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBa').resize((pw, ph), Image.LANCZOS).convert('RGBA')).astype(np.float32) / 255.0
        # sharpen a little: the picture is reduced four times
        bl = np.asarray(Image.fromarray((small[..., :3] * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.0))).astype(np.float32) / 255.0
        small[..., :3] = np.clip(small[..., :3] + (small[..., :3] - bl) * 0.5, 0, 1)
        ax = ((x1 - 1 - bx) if mirror else (bx - x0)) * sc
        ay = (by - y0) * sc
        # canvas with room for the contact shadow, anchor on a whole logical pixel
        mrg = 14
        cw = pw + 2 * mrg; chh = ph + mrg
        cw += cw % 2; chh += chh % 2
        can = np.zeros((chh, cw, 4), dtype=np.float32)
        ox = mrg + (int(round(ax)) % 2); oy = (int(round(ay)) % 2)
        can[oy:oy + ph, ox:ox + pw] = small
        anc = (int(round(ax)) + ox, int(round(ay)) + oy)
        gy, gx = np.mgrid[0:chh, 0:cw].astype(np.float32)
        rr = 0.17 * MX
        sh = (((gx - anc[0] - 4) / rr) ** 2 + ((gy - anc[1] - 1) / (rr * 0.5)) ** 2 < 1).astype(np.float32)
        sh = np.asarray(Image.fromarray((sh * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(np.float32) / 255.0 * 0.30
        can = over(can, np.dstack([np.zeros((chh, cw, 3), dtype=np.float32) + 0.03, sh]))
        u8 = (np.clip(can, 0, 1) * 255 + 0.5).astype(np.uint8)
        out.append(('grass_tall_' + name, u8, anc, round(hm, 2)))
    return out

# ---------------------------------------------------------------- atlas and manifest
def bleed(img, n=PAD):
    """Spread the colour of the edge pixels into the transparent surroundings so that linear filtering and mipmaps
    never pull in black."""
    rgb = img[..., :3].astype(np.float32); al = img[..., 3].astype(np.float32) / 255.0
    acc = rgb * al[..., None]; wsum = al.copy()
    for _ in range(n):
        a2 = np.zeros_like(acc); w2 = np.zeros_like(wsum)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            a2 += np.roll(acc, (dy, dx), (0, 1)); w2 += np.roll(wsum, (dy, dx), (0, 1))
        grow = (wsum < 1e-3) & (w2 > 1e-3)
        acc[grow] = a2[grow] / w2[grow][:, None]; wsum[grow] = 1.0
        acc[~grow & (wsum >= 1e-3)] = acc[~grow & (wsum >= 1e-3)]
    out = img.copy()
    solid = wsum > 1e-3
    fill = np.where(al[..., None] > 1e-3, rgb, np.where(solid[..., None], acc / np.maximum(wsum, 1e-3)[..., None], 0))
    out[..., :3] = np.clip(fill, 0, 255).astype(np.uint8)
    return out

def pack(sprites):
    """Shelf packing, tallest first. sprites: {name: uint8 RGBA}. Returns (atlas uint8, {name: (x, y, w, h)})."""
    order = sorted(sprites, key=lambda n: (-sprites[n].shape[0], n))
    W = 2048
    x = y = 0; rowh = 0; rects = {}
    for n in order:
        h, w = sprites[n].shape[:2]
        if x + w + 2 * PAD > W:
            x = 0; y += rowh; rowh = 0
        rects[n] = (x + PAD, y + PAD, w, h)
        x += w + 2 * PAD; rowh = max(rowh, h + 2 * PAD)
    H = y + rowh
    H = int(2 ** math.ceil(math.log2(H))) if H > 1024 else 1024
    atlas = np.zeros((H, W, 4), dtype=np.uint8)
    for n in order:
        rx, ry, w, h = rects[n]
        cell = np.zeros((h + 2 * PAD, w + 2 * PAD, 4), dtype=np.uint8)
        cell[PAD:PAD + h, PAD:PAD + w] = sprites[n]
        atlas[ry - PAD:ry + h + PAD, rx - PAD:rx + w + PAD] = bleed(cell)
    return atlas, rects

def sheet(man):
    """Contact sheet on the real ground textures, as large as the game shows the sprites at 2560x1440 (1.6 real px per logical px)."""
    os.makedirs(TMP, exist_ok=True)
    cell_w, cell_h = 230, 330
    sets = [s for s in SETS if s in man.get('sets', {})]
    cols = 11
    W = cols * cell_w + 150; H = len(sets) * cell_h
    grounds = {'grass_dry': 'grass_dry', 'grass_tall': 'grass_dry', 'dead_grass': 'dirt', 'ash_scrub': 'ash', 'rubble_weeds': 'rubble', 'reeds': 'mud',
               'salt_scrub': 'sand', 'crop_stubble': 'dirt', 'weeds': 'dirt', 'mushrooms_small': 'dirt', 'ivy_ground': 'concrete_cracked', 'heather': 'dirt', 'moss_tufts': 'rock'}
    out = Image.new('RGB', (W, H), (40, 36, 30))
    dr = ImageDraw.Draw(out)
    for r, s in enumerate(sets):
        gp = os.path.join(ROOT, 'assets', 'floors', grounds.get(s, 'grass_dry') + '.webp')
        if os.path.exists(gp):
            g = Image.open(gp).convert('RGB').resize((512, 512))
            for gx in range(0, W, 512): out.paste(g, (gx, r * cell_h))
        dr.rectangle([0, r * cell_h, W, r * cell_h + 1], fill=(0, 0, 0))
        dr.text((6, r * cell_h + 6), s, fill=(255, 255, 255))
        for k, (nm, wgt) in enumerate(man['sets'][s][:cols]):
            im = Image.open(os.path.join(OUT, nm + '.png')).convert('RGBA')
            e = man['sprites'][nm]
            im = im.resize((int(im.width * 0.8), int(im.height * 0.8)), Image.LANCZOS)
            px = 150 + k * cell_w + cell_w // 2 - int(e['anchor'][0] * 1.6)
            py = r * cell_h + cell_h - 40 - int(e['anchor'][1] * 1.6)
            out.paste(im, (px, py), im)
    # the game multiplies daylight (0.93, 0.9, 0.84) over everything
    arr = np.asarray(out).astype(np.float32) * np.array([0.93, 0.9, 0.84])
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(os.path.join(TMP, 'sheet.png'))
    print('sheet', os.path.join(TMP, 'sheet.png'), out.size)

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    os.makedirs(OUT, exist_ok=True)
    mp = os.path.join(OUT, 'manifest.json')
    if '--sheet' in sys.argv:
        sheet(json.load(open(mp))); return
    todo = args or SETS
    done = {}                # name -> (set, anchor, h)
    for s in todo:
        fn, n = GEN[s]
        for i in range(n):
            img, anchor, hm = paint(s, i)
            name = '%s_%d' % (s, i)
            Image.fromarray(img, 'RGBA').save(os.path.join(OUT, name + '.png'))
            done[name] = (s, anchor, hm)
        if s == 'grass_tall':
            for name, img, anchor, hm in photo_sprites():
                Image.fromarray(img, 'RGBA').save(os.path.join(OUT, name + '.png'))
                done[name] = (s, anchor, hm)
        print('painted', s)
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        try: man = json.load(open(mp))
        except Exception: man = {}
        man.setdefault('sprites', {}); man.setdefault('sets', {})
        for s in todo:                                   # forget the old variants of a repainted set
            for nm in [n for n in man['sprites'] if man['sprites'][n].get('set') == s]: del man['sprites'][nm]
        for name, (s, anchor, hm) in done.items():
            man['sprites'][name] = {'anchor': [anchor[0] / S, anchor[1] / S], 's': S, 'h': hm, 'set': s}
        for s in SETS:
            names = sorted(n for n in man['sprites'] if man['sprites'][n].get('set') == s)
            if not names: continue
            # Tristan's own clumps carry the tall grass; the painted ones fill in
            man['sets'][s] = [[n, WEIGHT.get(n, 3 if '_p' in n[len(s):] else 1)] for n in names]
            for g, gw in GUESTS.get(s, []):
                if g in man['sprites']: man['sets'][s].append([g, gw])
        man['place'] = PLACE
        imgs = {n: np.asarray(Image.open(os.path.join(OUT, n + '.png')).convert('RGBA')) for n in man['sprites']}
        atlas, rects = pack(imgs)
        Image.fromarray(atlas, 'RGBA').save(os.path.join(OUT, 'atlas.png'))
        for n, (x, y, w, h) in rects.items():
            man['sprites'][n]['rect'] = [int(x), int(y), int(w), int(h)]
            man['sprites'][n]['size'] = [w / S, h / S]
        man['atlas'] = {'file': 'atlas.png', 'size': [int(atlas.shape[1]), int(atlas.shape[0])]}
        tmp = mp + '.tmp'
        json.dump(man, open(tmp, 'w'), indent=1)
        os.replace(tmp, mp)
    print('manifest: %d sprites in %d sets, atlas %dx%d' % (len(man['sprites']), len(man['sets']), atlas.shape[1], atlas.shape[0]))
    sheet(man)

if __name__ == '__main__':
    main()
