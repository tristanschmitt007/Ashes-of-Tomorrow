"""World props from 2D pictures and from the painter (trees, bushes, signs, machines, overgrowth decals).

    ~/tools/venv/bin/python tools/art_world2d.py photos [ids]     # Tristan's own pictures -> props
    ~/tools/venv/bin/python tools/art_world2d.py variants [ids]   # green / autumn / sick recolours of the trees and bushes
    ~/tools/venv/bin/python tools/art_world2d.py fresh [ids]      # <prop>_green: dark or brown trees and bushes in the green of the lush biomes
    ~/tools/venv/bin/python tools/art_world2d.py paint [ids]      # painted trees and bushes (the painter below)
    ~/tools/venv/bin/python tools/art_world2d.py snow [ids]       # the same firs, junipers and heather with snow on every bough: <id>_snow.png,
                                                                  # exactly over the green picture (scripts/world/ext/sky.gd blends the two)
    ~/tools/venv/bin/python tools/art_world2d.py decals [ids]     # flat overgrowth_* decals
    ~/tools/venv/bin/python tools/art_world2d.py sheet            # contact sheet /tmp/a15/sheet_*.png

All sprites are written at 2 px per logical px (manifest "s": 2), 1 m of height = 58.79 logical px, anchor at the
trunk base (tile centre at z = 0) on a 1x1 footprint, with a soft contact shadow (alpha <= 0.35). The pictures are
colour matched to the Tripo renders: measured on the pairs picture/render of the same object (car wreck, cactus,
agave, stump, mushrooms) the renders are about 0.77x as bright and 0.93x as saturated, with compressed highlights.
The manifest is updated by read-modify-write under fcntl.flock (render jobs write it all the time).
"""
import os, sys, json, math, fcntl, colorsys
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
SRC = '/mnt/project-files/assets/welt_vorlagen/'
OUT = os.path.join(ROOT, 'assets', 'props')
S = 2
PXM = 58.79            # logical px per metre of height

# id: (picture, height m, kind, options)
PHOTOS = {
    'tree_pine':         ('61_kiefer', 10.0, 'tree', {}),
    'tree_acacia':       ('62_akazie', 6.0, 'tree', {}),
    'tree_joshua':       ('63_joshuabaum', 4.5, 'tree', {}),
    'tree_birch':        ('64_birke', 8.0, 'tree', {}),
    'tree_dead_conifer': ('65_toter_nadelbaum', 8.0, 'tree', {}),
    'tree_dead_gnarled': ('66_toter_baum_knorrig', 6.0, 'tree', {}),
    'tree_dead_forked':  ('67_toter_baum_gegabelt', 6.5, 'tree', {}),
    'tree_dead_broken':  ('68_toter_baum_gebrochen', 5.0, 'tree', {}),
    'bush_desert_tree':  ('06_wuestenbaum', 3.0, 'bush', {}),
    'bush_thornfruit':   ('07_dornbusch_fruechte', 2.2, 'bush', {'halo': True}),
    'bush_sloe':         ('25_schlehenbusch', 2.2, 'bush', {'halo': True}),
    'bush_rosehip':      ('27_hagebuttenbusch', 1.5, 'bush', {'halo': True}),
    'bush_dead_thorn':   ('28_toter_dornbusch', 1.6, 'bush', {'halo': True}),
    'sign_motel':        ('69_schild_motel', 4.0, 'sign', {}),
    'sign_gas':          ('70_schild_gas', 3.6, 'sign', {}),
    'sign_trade':        ('71_schild_trade', 2.8, 'sign', {}),
    'sign_clinic':       ('72_schild_clinic', 3.0, 'sign', {}),
    'sign_stop':         ('73_schild_stop', 2.8, 'sign', {}),
    'sign_radiation':    ('74_schild_strahlung', 2.8, 'sign', {}),
    'sign_road_closed':  ('75_schild_road_closed', 2.8, 'sign', {}),
    'sign_shelter':      ('76_schild_shelter', 3.0, 'sign', {}),
    'w_vending':         ('41_getraenkeautomat', 1.9, 'box', {}),
    'w_terminal':        ('42_terminal', 1.5, 'box', {}),
    'w_gas_pump':        ('44_zapfsaeule', 1.8, 'box', {}),
}

# ---------------------------------------------------------------- helpers
def lum(rgb): return rgb @ np.array([0.299, 0.587, 0.114])

def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def blur(a, r):
    """Gaussian blur of a float array (2D) through Pillow."""
    im = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255

def dehalo(a):
    """Remove the pale semi-transparent halo some cut-outs carry: key on the halo colour, un-mix it from the edge."""
    rgb, al = a[..., :3], a[..., 3]
    sat = rgb.max(2) - rgb.min(2)
    m = (al > 0.2) & (al < 0.8) & (sat < 0.13) & (lum(rgb) > 0.62)
    if m.sum() < 500: return a
    B = np.median(rgb[m], axis=0)
    d = np.sqrt((((rgb - B) * np.array([1.0, 1.0, 1.3])) ** 2).sum(2))
    k = smooth(d, 0.10, 0.30)
    # un-mix the halo colour where the pixel is a blend of plant and halo
    kk = np.clip(k, 0.25, 1)[..., None]
    rgb2 = np.clip((rgb - (1 - kk) * B) / kk, 0, 1)
    al2 = np.clip(al * k * 1.25, 0, 1)
    out = np.dstack([rgb2, al2])
    return out

def clean_alpha(a, lo=0.10, hi=0.85):
    al = smooth(a[..., 3], lo, hi)
    out = a.copy(); out[..., 3] = al
    return out

def grade(rgb, gain=0.80, sat=0.94, gamma=1.08):
    """Colour match to the Tripo renders (darker, a little less saturated, highlights held back)."""
    c = np.clip(rgb, 0, 1) ** gamma * gain
    l = lum(c)[..., None]
    c = l + (c - l) * sat
    hi = np.clip(c - 0.62, 0, 1)
    c = c - hi * 0.45
    return np.clip(c, 0, 1)

def relight(rgb, al, amount=0.10):
    """A touch of key light from the upper left across the silhouette."""
    h, w = al.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ys, xs = np.nonzero(al > 0.3)
    if len(xs) == 0: return rgb
    cx, cy = xs.mean(), ys.mean(); rx, ry = max(8, xs.std() * 2), max(8, ys.std() * 2)
    g = np.clip(-(xx - cx) / rx * 0.7 - (yy - cy) / ry * 0.5, -1, 1)
    return np.clip(rgb * (1 + amount * g[..., None]), 0, 1)

def bbox(al, t=0.03):
    ys, xs = np.nonzero(al > t)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1

def resize(a, w, h):
    """Premultiplied Lanczos resize of a float RGBA array."""
    pm = a.copy(); pm[..., :3] *= pm[..., 3:4]
    chans = []
    for i in range(4):
        im = Image.fromarray((np.clip(pm[..., i], 0, 1) * 65535).astype(np.uint16).astype(np.int32), mode='I')
        chans.append(np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 65535)
    out = np.dstack(chans); out = np.clip(out, 0, 1)
    al = out[..., 3:4]
    out[..., :3] = np.where(al > 1e-4, out[..., :3] / np.maximum(al, 1e-4), 0)
    return np.clip(out, 0, 1)

def sharpen(a, amount=0.55, r=1.2):
    rgb = a[..., :3]
    out = a.copy()
    for i in range(3):
        b = blur(rgb[..., i], r)
        out[..., i] = np.clip(rgb[..., i] + (rgb[..., i] - b) * amount, 0, 1)
    return out

def base_info(al, frac=0.035):
    """Trunk base: x centre and width of the lowest part of the silhouette (frac of the height; signs on two posts use more)."""
    h, w = al.shape
    ys, xs = np.nonzero(al > 0.5)
    bottom = ys.max() + 1
    band = max(4, int(h * frac))
    m = al[bottom - band:bottom] > 0.5
    cols = np.nonzero(m.any(0))[0]
    return (cols.min() + cols.max() + 1) / 2.0, cols.max() + 1 - cols.min(), bottom

def shadow_layer(w, h, cx, cy, rx, ry, a_max, soft):
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2
    s = np.clip(1.2 - d, 0, 1)
    s = blur(s, soft)
    return np.clip(s, 0, 1) * a_max

def compose(a, kind, canopy=True, anchor=None, base_w=None):
    """Add margins and the contact shadow; return (image array, anchor in texture px).
    anchor / base_w (texture px) are given by the painter; for pictures they are measured from the silhouette."""
    al = a[..., 3]
    h, w = al.shape
    bx, bw, bottom = base_info(al, 0.14 if kind == 'sign' else 0.035)
    bw_l = bw / S
    lift = min(24.0, max(3.0, bw_l / 4.0)) * S                  # ground contact centre lies above the lowest pixel
    if kind == 'tree': lift = min(lift, 10 * S)
    if kind == 'sign': lift = 4.0 * S
    ax, ay = bx, bottom - lift
    if anchor is not None:
        ax, ay = anchor
        if base_w is not None: bw = base_w
    # shadow radii in texture px
    if kind == 'tree':
        rx = np.clip(bw * 1.3, 34 * S, 46 * S); a_max = 0.34
    elif kind == 'bush':
        ys, xs = np.nonzero(al > 0.5)
        rx = np.clip((xs.max() - xs.min()) * 0.36, 30 * S, 60 * S); a_max = 0.30
    elif kind == 'sign':
        rx = np.clip(bw * 0.75, 16 * S, 44 * S); a_max = 0.30
    else:
        rx = np.clip(bw * 0.62, 26 * S, 50 * S); a_max = 0.34
    ry = rx * 0.5
    pad_l = int(max(0, rx * 1.25 - ax)) + 4
    pad_r = int(max(0, ax + rx * 1.6 - w)) + 4
    pad_b = int(max(0, ay + ry * 1.5 - h)) + 4
    pad_t = 4
    W, H = w + pad_l + pad_r, h + pad_t + pad_b
    out = np.zeros((H, W, 4), np.float32)
    ax2, ay2 = ax + pad_l, ay + pad_t
    sh = shadow_layer(W, H, ax2 + rx * 0.16, ay2 + ry * 0.10, rx, ry, a_max, 5 * S)
    if kind == 'tree' and canopy:                                # faint pool of shade under the crown
        ys, xs = np.nonzero(al > 0.5)
        cw = (xs.max() - xs.min())
        rx2 = np.clip(cw * 0.33, 50 * S, 120 * S)
        sh2 = shadow_layer(W, H, ax2 + rx2 * 0.22, ay2 + rx2 * 0.07, rx2, rx2 * 0.5, 0.16, 12 * S)
        sh = np.clip(sh + sh2 * (1 - sh), 0, 0.35)
    out[..., 3] = sh
    out[..., :3] = np.array([0.035, 0.03, 0.025])
    # the object over the shadow
    sa = a[..., 3:4]
    reg = out[pad_t:pad_t + h, pad_l:pad_l + w]
    ra = reg[..., 3:4]
    na = sa + ra * (1 - sa)
    reg[..., :3] = np.where(na > 1e-4, (a[..., :3] * sa + reg[..., :3] * ra * (1 - sa)) / np.maximum(na, 1e-4), 0)
    reg[..., 3:4] = na
    # crop to content, keep anchor
    x0, y0, x1, y1 = bbox(out[..., 3], 0.012)
    x0 = max(0, x0 - 2); y0 = max(0, y0 - 2); x1 = min(W, x1 + 2); y1 = min(H, y1 + 2)
    out = out[y0:y1, x0:x1]
    # even size so that the logical size is whole
    if out.shape[0] % 2: out = np.pad(out, ((0, 1), (0, 0), (0, 0)))
    if out.shape[1] % 2: out = np.pad(out, ((0, 0), (0, 1), (0, 0)))
    return out, (ax2 - x0, ay2 - y0)

def save_prop(pid, out, anchor, height, size=(1, 1), extra=None):
    im = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')
    os.makedirs(OUT, exist_ok=True)
    im.save(os.path.join(OUT, pid + '.png'), optimize=True)
    entry = {'anchor': [round(float(anchor[0]) / S, 1), round(float(anchor[1]) / S, 1)], 'size': list(size), 'height': round(height, 2), 's': S}
    if extra: entry.update(extra)
    manifest_update({pid: entry})
    return entry

def manifest_update(entries):
    mp = os.path.join(OUT, 'manifest.json')
    with open(mp + '.lock', 'w') as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        man = json.load(open(mp)) if os.path.exists(mp) else {}
        man.update(entries)
        tmp = mp + '.a15tmp'
        open(tmp, 'w').write(json.dumps(dict(sorted(man.items())), indent=0))
        os.replace(tmp, mp)

def load_rgba(path):
    return np.asarray(Image.open(path).convert('RGBA')).astype(np.float32) / 255

# ---------------------------------------------------------------- pictures -> props
def cut_photo(pid):
    """Clean, scaled, graded cut-out of one picture (no shadow yet): float RGBA at S px per logical px."""
    src, hm, kind, o = PHOTOS[pid]
    a = load_rgba(os.path.join(SRC, src + '.png'))
    if o.get('halo'): a = dehalo(a)
    a = clean_alpha(a, 0.12, 0.80) if kind in ('tree', 'bush') else clean_alpha(a, 0.20, 0.90)
    x0, y0, x1, y1 = bbox(a[..., 3], 0.05)
    a = a[y0:y1, x0:x1]
    th = int(round(hm * PXM * S)); tw = max(2, int(round(a.shape[1] * th / a.shape[0])))
    up = th / a.shape[0]
    a = resize(a, tw, th)
    if up > 1.15: a = sharpen(a, 0.5 if up < 1.7 else 0.7, 1.0 * up / 1.5)
    a[..., :3] = grade(a[..., :3])
    a[..., :3] = relight(a[..., :3], a[..., 3], 0.08)
    a[..., 3] = np.where(a[..., 3] < 0.04, 0, a[..., 3])
    return a

def do_photos(ids):
    for pid in ids or PHOTOS:
        src, hm, kind, o = PHOTOS[pid]
        a = cut_photo(pid)
        out, anchor = compose(a, kind)
        e = save_prop(pid, out, anchor, hm)
        print('photo', pid, out.shape[1], 'x', out.shape[0], e, flush=True)

# ---------------------------------------------------------------- recolours
def rgb2hsv(c):
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx = c.max(-1); mn = c.min(-1); d = mx - mn
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.maximum(d, 1e-6), 0); gc = np.where(m, (mx - g) / np.maximum(d, 1e-6), 0); bc = np.where(m, (mx - b) / np.maximum(d, 1e-6), 0)
    h = np.where(mx == r, bc - gc, np.where(mx == g, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0
    s = np.where(mx > 1e-6, d / np.maximum(mx, 1e-6), 0)
    return h, s, mx

def hsv2rgb(h, s, v):
    i = np.floor(h * 6.0); f = h * 6.0 - i
    p = v * (1 - s); q = v * (1 - s * f); t = v * (1 - s * (1 - f))
    i = i.astype(int) % 6
    r = np.choose(i, [v, q, p, p, t, v]); g = np.choose(i, [t, v, v, q, p, p]); b = np.choose(i, [p, p, t, v, v, q])
    return np.dstack([r, g, b])

def foliage_mask(rgb, lo=0.115, hi=0.47, smin=0.14):
    """Soft mask of leaf pixels: yellow-green to green hues with some saturation (trunks are orange-brown or grey)."""
    h, s, v = rgb2hsv(rgb)
    m = smooth(h, lo - 0.03, lo + 0.02) * (1 - smooth(h, hi - 0.03, hi + 0.03)) * smooth(s, smin - 0.06, smin + 0.06)
    return m

# variant: (hue target 0..1, hue pull 0..1, sat mul, val mul, jitter)
LOOKS = {
    'green':  (0.270, 0.85, 1.45, 0.92, 0.025),
    'autumn': (0.075, 0.90, 1.70, 1.12, 0.045),
    'sick':   (0.150, 0.70, 0.55, 0.80, 0.020),
    'fresh':  (0.262, 0.75, 1.15, 1.75, 0.025),       # for pictures that are nearly black or brown: the green of the painted trees next to them
}
# base prop -> {suffix: (look, mask params)}; the mask is widened for trees whose foliage is yellowish in the picture
VARIANTS = {
    'tree_pine':   {'green': {}, 'blight': {'look': 'sick'}},
    'tree_birch':  {'green': {'lo': 0.07}, 'autumn': {'lo': 0.07}, 'sick': {'lo': 0.07}},
    'tree_acacia': {'green': {'lo': 0.09}, 'autumn': {'lo': 0.09}, 'sick': {'lo': 0.09}},
    'tree_joshua': {'green': {'lo': 0.10}},
    'bush_sloe':   {'green': {'lo': 0.10}, 'autumn': {'lo': 0.10}},
    'bush_rosehip': {'green': {'lo': 0.10}, 'autumn': {'lo': 0.10}, 'sick': {'lo': 0.10}},
    'bush_thornfruit': {'green': {'lo': 0.10}},
}

# the same for finished props (no picture of Tristan's to start from): prop -> mask params; the result is <prop>_green with the entry of the prop
FRESH = {'g_oak': {'smin': 0.05, 'lo': 0.19}, 'g_birch': {'lo': 0.07}, 'g_bush_round': {'lo': 0.09}, 'g_acacia': {'lo': 0.09}, 'g_sapling': {'lo': 0.09}, 'g_bush_berry': {'lo': 0.09, 'smin': 0.08}, 'g_pine': {'lo': 0.115, 'smin': 0.10}}

def do_fresh(ids):
    man = json.load(open(os.path.join(OUT, 'manifest.json')))
    for base in ids or FRESH:
        a = np.asarray(Image.open(os.path.join(OUT, base + '.png')).convert('RGBA')).astype(np.float32) / 255
        l = lum(a[..., :3][a[..., 3] > 0.8]).mean()
        ht, pull, sm, vm, jit = LOOKS['fresh']; LOOKS['_'] = (ht, pull, sm, float(np.clip(0.285 / l, 1.0, 2.1)), jit)
        b = recolour(a, '_', seed=len(base) * 7, **FRESH[base])
        Image.fromarray((np.clip(b, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, base + '_green.png'), optimize=True)
        manifest_update({base + '_green': dict(man[base])}); print('fresh', base, round(float(l), 3), flush=True)

def recolour(a, look, lo=0.115, hi=0.47, smin=0.14, seed=1):
    ht, pull, sm, vm, jit = LOOKS[look]
    rgb = a[..., :3]
    m = foliage_mask(rgb, lo, hi, smin)
    h, s, v = rgb2hsv(rgb)
    rng = np.random.default_rng(seed)
    hh, ww = h.shape
    # low-frequency variation so that the crown is not one flat hue
    n = rng.random((max(2, hh // 48), max(2, ww // 48))).astype(np.float32)
    n = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((ww, hh), Image.BICUBIC)).astype(np.float32) / 255 - 0.5
    dh = ((ht + n * jit * 2 - h + 0.5) % 1.0) - 0.5
    h2 = (h + dh * pull) % 1.0
    s2 = np.clip(s * sm + (0.10 if sm > 1 else 0.0), 0, 0.70 if look == 'green' else 0.90)
    v2 = np.clip(v * vm * (1 + n * 0.12), 0, 1)
    if look == 'green': v2 = np.where(v2 > 0.52, 0.52 + (v2 - 0.52) * 0.45, v2)      # fresh leaves are not neon
    c2 = hsv2rgb(h2, s2, v2)
    out = a.copy()
    out[..., :3] = rgb * (1 - m[..., None]) + c2 * m[..., None]
    return out

def do_variants(ids):
    for base, vs in VARIANTS.items():
        if ids and base not in ids: continue
        src, hm, kind, o = PHOTOS[base]
        a = cut_photo(base)
        for suf, par in vs.items():
            par = dict(par); look = par.pop('look', suf)
            b = recolour(a, look, seed=hash(base + suf) % 9999, **par)
            out, anchor = compose(b, kind)
            pid = '%s_%s' % (base, suf)
            e = save_prop(pid, out, anchor, hm)
            print('variant', pid, e, flush=True)

# ---------------------------------------------------------------- contact sheet
def do_sheet(ids, name='sheet'):
    man = json.load(open(os.path.join(OUT, 'manifest.json')))
    ids = ids or [k for k in man if k.split('_')[0] in ('tree', 'bush', 'sign', 'overgrowth', 'reed') or k in ('w_vending', 'w_terminal', 'w_gas_pump')]
    ims = []
    for k in ids:
        p = os.path.join(OUT, k + '.png')
        if not os.path.exists(p) or k not in man: continue
        im = Image.open(p).convert('RGBA'); s = man[k].get('s', 1)
        im = im.resize((max(1, im.width // s), max(1, im.height // s)), Image.LANCZOS)
        ims.append((k, im, man[k]))
    if not ims: return
    H = max(im.height for _, im, _ in ims) + 40
    W = sum(im.width + 16 for _, im, _ in ims) + 16
    sheet = Image.new('RGBA', (W, H), (92, 84, 66, 255))
    from PIL import ImageDraw
    d = ImageDraw.Draw(sheet); x = 16
    for k, im, me in ims:
        y = H - 30 - im.height
        ax, ay = me['anchor']
        d.polygon([(x + ax, y + ay - 24), (x + ax + 48, y + ay), (x + ax, y + ay + 24), (x + ax - 48, y + ay)], outline=(140, 130, 100, 255))
        sheet.alpha_composite(im, (x, y))
        d.text((x, H - 14), k, fill=(255, 255, 160, 255))
        # a 1.78 m person for scale
        d.line([(x + ax + 30, y + ay), (x + ax + 30, y + ay - 105)], fill=(255, 80, 80, 255), width=2)
        x += im.width + 16
    os.makedirs('/tmp/a15', exist_ok=True)
    sheet.convert('RGB').save('/tmp/a15/%s.png' % name)
    print('sheet', '/tmp/a15/%s.png' % name, sheet.size)

# ================================================================ the painter: trees, bushes and decals of our own
# A plant is built in view space (x = metres across the screen, d = metres towards the viewer, z = metres up) and drawn
# with the game's projection (camera 30 degrees above the horizon): a skeleton of tapering limbs with bark, then leaves
# as thousands of small dabs sorted back to front. Every dab is lit by the key light from the upper left, shadowed by
# the leaf clusters that stand between it and the light, and coloured from a three-step palette (shadow, mid, lit).
PXR = 67.882          # logical px per metre across the screen
PXD = 33.941          # logical px that a metre towards the viewer moves a point down the screen
LKEY = np.array([-0.64, -0.20, 0.72]); LKEY = LKEY / np.linalg.norm(LKEY)
LFILL = np.array([0.28, 0.92, 0.35]); LFILL = LFILL / np.linalg.norm(LFILL)
UP = np.array([0.0, 0.0, 1.0])

def proj(p):
    p = np.asarray(p, float)
    return p[..., 0] * PXR * S, (-p[..., 2] * PXM + p[..., 1] * PXD) * S

def unit(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v) + 1e-9)

class Cv:
    """Premultiplied RGBA canvas addressed in projected pixel coordinates (origin = the plant's base)."""
    def __init__(s, x0, y0, x1, y1):
        s.x0, s.y0 = int(math.floor(x0)), int(math.floor(y0))
        s.w, s.h = int(math.ceil(x1)) - s.x0, int(math.ceil(y1)) - s.y0
        s.c = np.zeros((s.h, s.w, 4), np.float32)
    def blend(s, x, y, m, col):
        x -= s.x0; y -= s.y0
        h, w = m.shape
        xa, ya = max(0, x), max(0, y); xb, yb = min(s.w, x + w), min(s.h, y + h)
        if xa >= xb or ya >= yb: return
        mm = m[ya - y:yb - y, xa - x:xb - x, None]
        if np.ndim(col) == 3: col = col[ya - y:yb - y, xa - x:xb - x]
        reg = s.c[ya:yb, xa:xb]
        reg *= (1 - mm)
        reg[..., :3] += col * mm
        reg[..., 3:] += mm
    def straight(s):
        out = s.c.copy(); a = out[..., 3:4]
        out[..., :3] = np.where(a > 1e-4, out[..., :3] / np.maximum(a, 1e-4), 0)
        return np.clip(out, 0, 1)

_BARK = None
def bark_tex():
    global _BARK
    if _BARK is None:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from art_env_tex import fnoise
        _BARK = (fnoise(256, 256, 77, 1.4, 4, 90, ax=2.6, ay=0.5) * 0.6 + fnoise(256, 256, 78, 1.0, 24, 120) * 0.3).astype(np.float32)
    return _BARK

def limb(cv, a, b, ra, rb, base, dark=1.0, furrow=0.22, pj=proj, rs=None):
    """One branch segment as a shaded cylinder with bark furrows. a, b: points; ra, rb: radii in metres (rs = px per metre)."""
    ax, ay = pj(a); bx, by = pj(b)
    k = PXR * S if rs is None else rs
    ra *= k; rb *= k
    r = max(ra, rb) + 2
    x0, x1 = int(min(ax, bx) - r), int(max(ax, bx) + r) + 1
    y0, y1 = int(min(ay, by) - r), int(max(ay, by) + r) + 1
    yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy + 1e-6; L = math.sqrt(L2)
    t = np.clip(((xx - ax) * dx + (yy - ay) * dy) / L2, 0, 1)
    dist = np.hypot(xx - (ax + t * dx), yy - (ay + t * dy))
    rr = ra + (rb - ra) * t
    m = np.clip(rr - dist + 0.5, 0, 1)
    lat = np.clip(((xx - ax) * dy - (yy - ay) * dx) / L / np.maximum(rr, 0.6), -1, 1)
    pd = (dx - dy) * 0.7071 / L                         # how much the + side of the limb faces the light (upper left)
    sh = 0.68 + 0.40 * lat * pd - 0.22 * lat * lat
    if r > 5: sh = sh * (1 + furrow * bark_tex()[(yy.astype(int) // 2) % 256, xx.astype(int) % 256])
    col = np.asarray(base, np.float32)[None, None, :] * (sh * dark)[..., None]
    cv.blend(x0, y0, m.astype(np.float32), np.clip(col, 0, 1))

def branch(rng, p, d, length, r0, level, sp, segs, tips):
    """Recursive skeleton. sp: seg, wig, lift[], taper, levels, kids[], from, ang[], ratio."""
    n = max(2, int(round(length / sp['seg'])))
    pts = [np.array(p, float)]; d = unit(d)
    lift = sp['lift'][min(level, len(sp['lift']) - 1)]
    for i in range(n):
        d = unit(d + rng.normal(0, sp['wig'], 3) + UP * lift)
        pts.append(pts[-1] + d * length / n)
    rad = np.linspace(r0, r0 * sp['taper'], n + 1)
    segs.append((pts, rad, level))
    if level >= sp['levels']:
        tips.append((pts[-1], level)); return
    k = sp['kids'][min(level, len(sp['kids']) - 1)]
    for j in range(k):
        last = j == k - 1
        t = 1.0 if last else rng.uniform(sp['from'], 1.0)
        i = min(n, max(1, int(round(t * n))))
        dd = unit(pts[i] - pts[i - 1])
        ang = math.radians(rng.normal(sp['ang'][min(level, len(sp['ang']) - 1)], 9)) * (0.45 if last else 1.0)
        perp = unit(np.cross(dd, rng.normal(0, 1, 3)))
        nd = dd * math.cos(ang) + perp * math.sin(ang)
        branch(rng, pts[i], nd, length * sp['ratio'] * rng.uniform(0.8, 1.15), rad[i] * (0.74 if last else 0.58), level + 1, sp, segs, tips)
    if sp.get('mid_tips') and level >= 1: tips.append((pts[n // 2], level))

def crown_dabs(rng, clusters, per_m2, squash=0.85, shell=0.45):
    P, I = [], []
    for ci, (c, r) in enumerate(clusters):
        n = max(3, int(per_m2 * 4 * r * r))
        v = rng.normal(0, 1, (n, 3)); v /= np.linalg.norm(v, axis=1, keepdims=True)
        rad = r * rng.uniform(0, 1, n) ** shell
        P.append(np.asarray(c) + v * rad[:, None] * np.array([1, 1, squash])); I.append(np.full(n, ci))
    return np.concatenate(P), np.concatenate(I)

def crown_light(P, I, clusters, amb=0.30):
    C = np.array([c for c, r in clusters]); R = np.array([r for c, r in clusters])
    centre = (C * R[:, None] ** 2).sum(0) / (R ** 2).sum()
    n1 = (P - C[I]) / R[I][:, None]
    n2 = P - centre; n2 /= (np.linalg.norm(n2, axis=1, keepdims=True) + 1e-6)
    n = n1 * 0.65 + n2 * 0.5; n /= (np.linalg.norm(n, axis=1, keepdims=True) + 1e-6)
    key = np.clip(n @ LKEY, 0, 1); fill = np.clip(n @ LFILL, 0, 1)
    occ = np.zeros(len(P))
    for c, r in clusters:                                # shadow of the clusters between the leaf and the light
        v = np.asarray(c) - P; t = v @ LKEY
        dist = np.linalg.norm(v - t[:, None] * LKEY, axis=1)
        occ += np.clip(1 - dist / (r * 1.05), 0, 1) * np.clip(t / r - 0.35, 0, 1.2)
    return amb + 0.86 * key * np.exp(-0.75 * occ) + 0.15 * fill * np.exp(-0.3 * occ)

def leaf_cols(rng, light, pal, jit=0.13):
    """pal = (shadow, mid, lit) rgb 0..255 -> one colour per dab from its light."""
    t = np.clip((light - 0.26) / 0.80, 0, 1)[:, None]
    sh, mid, lit = [np.array(c, float) / 255 for c in pal]
    c = np.where(t < 0.5, sh + (mid - sh) * (t / 0.5), mid + (lit - mid) * ((t - 0.5) / 0.5))
    c = c * rng.uniform(1 - jit, 1 + jit, (len(t), 1)) + rng.normal(0, 0.016, (len(t), 3))
    return np.clip(c, 0, 1).astype(np.float32)

_MASKS = {}
def leaf_masks(Lpx, Wpx, nrot=12, kind='leaf'):
    key = (round(Lpx, 1), round(Wpx, 1), nrot, kind)
    if key in _MASKS: return _MASKS[key]
    out = []
    for k in range(nrot):
        a = math.pi * k / nrot
        b = int(max(Lpx, Wpx) / 2) + 2
        yy, xx = np.mgrid[-b:b + 1, -b:b + 1].astype(np.float32)
        u = (xx * math.cos(a) + yy * math.sin(a)) / (Lpx / 2); v = (-xx * math.sin(a) + yy * math.cos(a)) / (Wpx / 2)
        if kind == 'leaf': d = np.abs(v) / np.clip(1 - u * u, 1e-3, 1) ** 0.7
        elif kind == 'needle': d = np.abs(v) / np.clip(1 - np.abs(u), 1e-3, 1) ** 0.5
        else: d = np.sqrt(u * u + v * v)
        m = np.clip((1 - d) * 2.2, 0, 1) * (np.abs(u) < 1)
        sh = (1 + 0.17 * (-(xx + yy) / (b * 1.4))) * (1 - (0.10 if kind == 'leaf' else 0.0) * np.exp(-(v * 2.5) ** 2))
        out.append((m.astype(np.float32), sh.astype(np.float32)[..., None]))
    _MASKS[key] = out
    return out

def stamp_dabs(cv, P, cols, masks, rng, order=None, ang=None, pj=proj, kind=None):
    """Stamp one dab per point, far ones first. ang (screen radians per dab) orients the dab, else it is random. kind: 1 where the dab is
    snow; masks then holds the twelve turns of the leaf and after them the twelve of the snow."""
    px, py = pj(P)
    if order is None: order = np.argsort(P[:, 1], kind='stable')
    n = len(masks) if kind is None else len(masks) // 2
    ri = rng.integers(0, n, len(P)) if ang is None else (np.round((np.asarray(ang) % math.pi) / math.pi * n).astype(int) % n)
    if kind is not None: ri = ri + n * kind
    for i in order:
        m, sh = masks[ri[i]]
        h, w = m.shape
        cv.blend(int(px[i]) - w // 2, int(py[i]) - h // 2, m, cols[i] * sh)

def bounds(points, margin=24):
    px, py = proj(np.asarray(points))
    return px.min() - margin, py.min() - margin, px.max() + margin, py.max() + margin

def roots(cv, rng, r, bark, n=6):
    for k in range(n):
        a = rng.uniform(0, 2 * math.pi)
        tip = np.array([math.cos(a) * r * 2.0, math.sin(a) * r * 1.5, 0.0])
        limb(cv, np.array([0, 0, r * 1.2]), tip, r * 0.45, r * 0.12, bark, 0.9)

def shell_points(rng, c, rx, rz, n, zmin=-0.3, lobes=0.16, rlo=0.76, dmin=0.5):
    """n points on a lumpy ellipsoid shell around c (the crown's envelope), no two closer than dmin."""
    pts = []; ph = rng.uniform(0, 6.28, 2); tries = 0
    while len(pts) < n:
        v = unit(rng.normal(0, 1, 3))
        if v[2] < zmin: continue
        az = math.atan2(v[1], v[0])
        k = 1 + lobes * math.sin(3 * az + ph[0]) + lobes * 0.6 * math.sin(5 * az + ph[1] + v[2] * 3)
        q = np.asarray(c, float) + v * np.array([rx, rx, rz]) * k * rng.uniform(rlo, 1.0)
        if any(np.linalg.norm(q - p_) < dmin for p_ in pts):
            tries += 1
            if tries > 150: dmin *= 0.9; tries = 0
            continue
        pts.append(q)
    return pts

def limbs_to(rng, tp, tr, attach, targets, segs, n_main=6, sag=0.22):
    """Limbs from the upper trunk to the foliage clusters: a few main limbs (farthest point sampling), the rest fork off them."""
    T = [np.asarray(t, float) for t in targets]
    i0 = int((len(tp) - 1) * attach)
    mains = [int(np.argmax([t[2] for t in T]))]
    while len(mains) < min(n_main, len(T)):
        dm = [min(np.linalg.norm(t - T[m]) for m in mains) for t in T]
        mains.append(int(np.argmax(dm)))
    polys = []
    for mi in mains:
        t = T[mi]
        j = len(tp) - 1 if mi == mains[0] else int(np.clip(round(i0 + (len(tp) - 1 - i0) * rng.uniform(0.0, 1.0)), i0, len(tp) - 1))
        o = np.asarray(tp[j], float); d = t - o; L = np.linalg.norm(d)
        ctrl = o + d * 0.45 + UP * sag * L + rng.normal(0, 0.06 * L, 3)
        s_ = np.linspace(0, 1, 8)[:, None]
        pts = (1 - s_) ** 2 * o + 2 * (1 - s_) * s_ * ctrl + s_ ** 2 * t
        pts[1:-1] += rng.normal(0, 0.03 * L, (6, 3))
        rad = np.linspace(tr[j] * rng.uniform(0.5, 0.68), 0.028, 8)
        polys.append((list(pts), rad)); segs.append((list(pts), rad, 1))
    for k, t in enumerate(T):
        if k in mains: continue
        best = None
        for pts, rad in polys:
            for qi in range(2, len(pts)):
                dd = np.linalg.norm(t - pts[qi])
                if best is None or dd < best[0]: best = (dd, pts[qi], rad[qi])
        L, o, rp = best
        ctrl = o + (t - o) * 0.5 + UP * 0.15 * L + rng.normal(0, 0.08 * L, 3)
        s_ = np.linspace(0, 1, 5)[:, None]
        pts = (1 - s_) ** 2 * o + 2 * (1 - s_) * s_ * ctrl + s_ ** 2 * t
        segs.append((list(pts), np.linspace(max(0.02, rp * 0.6), 0.014, 5), 2))

def twigs(rng, clusters, segs, n=5):
    for c, r in clusters:
        for k in range(n):
            v = unit(rng.normal(0, 1, 3) + UP * 0.4)
            mid = c + v * r * 0.45 + rng.normal(0, 0.05 * r, 3)
            segs.append(([np.asarray(c, float), mid, c + v * r * 0.92], np.array([0.012, 0.008, 0.004]), 3))

LIFT = 0.84

_BOX = {'keep': None, 'last': None}             # the snowy picture is cut out exactly like the green one

def finish(cv, kind, height, base_r):
    a = cv.straight()
    ax, ay = -cv.x0, -cv.y0
    al = a[..., 3]
    ys, xs = np.nonzero(al > 0.03)
    x0, y0, x1, y1 = _BOX['keep'] or (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
    _BOX['last'] = (x0, y0, x1, y1)
    a = a[y0:y1, x0:x1].copy()
    a[..., :3] = np.clip(a[..., :3], 0, 1) ** LIFT       # open the shade side: a wood of these must not read as night at noon
    return compose(a, kind, True, (ax - x0, ay - y0), max(8.0, base_r * 2 * PXR * S * 1.5))

def snow_dabs(rng, P, up, inner, Lpx, Wpx):
    """Points where snow lies -> (colour, masks). up 0..1: how flat it lies there, inner 0..1: how far out on the plant."""
    t = np.clip(0.30 + 0.62 * up * (0.45 + 0.55 * inner) + rng.normal(0, 0.045, len(P)), 0, 1)[:, None]
    c = np.array([0.50, 0.57, 0.68]) + (np.array([0.93, 0.95, 0.975]) - np.array([0.50, 0.57, 0.68])) * t
    return c.astype(np.float32), leaf_masks(Lpx * S, Wpx * S, 12, 'blob')

# ---------------------------------------------------------------- broadleaf trees and shrubs
def paint_broadleaf(seed, sp):
    rng = np.random.default_rng(seed)
    segs, tips = [], []
    stems = sp.get('stems', 1)
    cr = sp['cr']
    if 'crown' in sp:                                    # a trunk, and limbs reaching into a crown envelope
        cz, rx, rz, ncl = sp['crown']
        Ht = sp['trunk']; n = 9
        lean = sp.get('lean', (0.04, 0.0))
        tp = [np.array([lean[0] * z + 0.07 * sp['r'] / 0.3 * math.sin(z * 1.3 + seed), lean[1] * z, z]) for z in np.linspace(0, Ht, n + 1)]
        tr = np.linspace(sp['r'], sp.get('r_top', sp['r'] * 0.42), n + 1)
        segs.append((tp, tr, 0))
        centre = np.array([tp[-1][0] * 0.7, 0.0, cz])
        targets = shell_points(rng, centre, rx, rz, ncl, sp.get('zmin', -0.3), sp.get('lobes', 0.16), 0.78, cr * 1.0)
        inner = shell_points(rng, centre, rx * 0.45, rz * 0.45, max(2, ncl // 5), -0.3, 0.1, 0.2, cr * 0.9)
        limbs_to(rng, tp, tr, sp.get('attach', 0.72), targets + inner, segs, sp.get('mains', 6))
        clusters = [(p, cr * rng.uniform(0.8, 1.2)) for p in targets] + [(p, cr * 1.15) for p in inner]
        twigs(rng, clusters, segs, 5)
    else:
        for si in range(stems):
            if stems == 1: d0 = unit(np.array(sp.get('lean', (0.03, 0, 1.0))) + rng.normal(0, 0.03, 3)); p0 = np.zeros(3)
            else:
                a = 2 * math.pi * (si + rng.uniform(-.3, .3)) / stems; tilt = math.radians(rng.uniform(*sp['tilt']))
                d0 = np.array([math.cos(a) * math.sin(tilt), math.sin(a) * math.sin(tilt), math.cos(tilt)]); p0 = np.array([math.cos(a), math.sin(a), 0]) * sp['r'] * 2
            branch(rng, p0, d0, sp['trunk'] * rng.uniform(0.9, 1.1), sp['r'], 0, sp, segs, tips)
        clusters = [(p + rng.normal(0, 0.10, 3) * cr, cr * rng.uniform(0.75, 1.2)) for p, lvl in tips]
    for c, r in sp.get('extra', []): clusters.append((np.array(c, float), r))
    P, I = crown_dabs(rng, clusters, sp['dens'], sp.get('squash', 0.85))
    keep = rng.random(len(P)) < sp.get('keep', 1.0)
    P, I = P[keep], I[keep]
    okz = P[:, 2] > sp.get('floor', 0.25)
    P, I = P[okz], I[okz]
    light = crown_light(P, I, clusters, sp.get('amb', 0.29))
    light = light * (1 + rng.normal(0, 0.07, len(clusters)))[I]          # every clump has its own tone
    cols = leaf_cols(rng, light, sp['pal'], 0.10)
    if 'pal2' in sp:                                     # a second leaf colour in patches (autumn, sickness)
        C = np.array([c for c, r in clusters])
        patch = (np.sin(C[:, 0] * 1.9 + seed) + np.cos(C[:, 2] * 2.3 + seed * 1.7) + rng.normal(0, 0.5, len(C))) > sp.get('pal2_at', 0.3)
        sel = patch[I] ^ (rng.random(len(P)) < 0.12)
        cols[sel] = leaf_cols(rng, light[sel], sp['pal2'])
    allp = [q for pts, rad, lvl in segs for q in pts] + list(P)
    cv = Cv(*bounds(allp, 30))
    L, W = sp['leaf']
    masks = leaf_masks(L * S, W * S, 12, sp.get('leaf_kind', 'leaf'))
    cd = float(np.median([c[1] for c, r in clusters]))
    back = P[:, 1] < cd - 0.1 * cr
    stamp_dabs(cv, P[back], cols[back] * 0.9, masks, rng)
    bark = np.array(sp['bark'], float) / 255
    if stems == 1: roots(cv, rng, sp['r'], bark, sp.get('roots', 6))
    zc = min(c[2] - r for c, r in clusters)              # where the shade of the crown begins
    for pts, rad, lvl in sorted(segs, key=lambda s: s[2]):
        for i in range(len(pts) - 1):
            z = (pts[i][2] + pts[i + 1][2]) / 2
            dk = 1.0 if z < zc else max(0.62, 1.0 - 0.28 * (z - zc))
            r0, r1 = rad[i], rad[i + 1]
            if lvl == 0 and stems == 1 and i == 0: r0 = r0 * 1.35       # the root flare
            limb(cv, pts[i], pts[i + 1], r0, r1, bark, dk, sp.get('furrow', 0.22))
    front = ~back
    stamp_dabs(cv, P[front], cols[front], masks, rng)
    if 'fruit' in sp:
        n, fr, fc = sp['fruit']
        fm = leaf_masks(fr * 2 * PXR * S, fr * 2 * PXR * S, 1, 'dot')[0]
        cand = np.nonzero(front & (light > 0.45))[0]
        if len(cand):
            for i in rng.choice(cand, min(n, len(cand)), replace=False):
                x, y = proj(P[i]); h, w = fm[0].shape
                yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
                g = 1.0 + 0.45 * (-(xx - w / 2) - (yy - h / 2)) / w
                c = (np.array(fc, float) / 255 * rng.uniform(0.8, 1.1))[None, None, :] * g[..., None]
                cv.blend(int(x) - w // 2, int(y) - h // 2, fm[0], np.clip(c, 0, 1).astype(np.float32))
    top = max(q[2] for q in allp)
    return finish(cv, sp.get('kind', 'tree'), top, sp['r'] * (1 if stems == 1 else 3)) + (top,)

# ---------------------------------------------------------------- conifers
def paint_spruce(seed, sp):
    rng = np.random.default_rng(seed)
    H = sp['h']; R = sp['R']; r0 = sp['r']
    bark = np.array(sp['bark'], float) / 255
    P, Lt, Ang = [], [], []
    sn = np.random.default_rng(seed + 900); SP, SU, SI, SA = [], [], [], []          # snow on the boughs, with dice of its own
    z = sp['first']
    while z < H - 0.25:
        f = 1 - z / H
        nb = max(3, int(round(4 + 4 * f)))
        ph = rng.uniform(0, 2 * math.pi)
        for b in range(nb):
            if rng.random() > sp.get('keep', 1.0): continue
            a = ph + 2 * math.pi * b / nb + rng.normal(0, 0.18)
            o = np.array([math.cos(a), math.sin(a), 0.0])
            Lb = R * (f ** 0.85) * rng.uniform(0.78, 1.1) + 0.12
            n = max(6, int(Lb * sp['dens']))
            s = rng.uniform(0.05, 1, n) ** 0.8
            sag = -0.42 * Lb * s * s + 0.10 * Lb * s + (0.10 * Lb * np.clip(s - 0.8, 0, 1) * 4)     # droops, the tip turns up again
            wd = (0.05 + 0.26 * Lb * (1 - 0.55 * s)) * rng.normal(0, 0.5, n)                           # width of the spray across the bough
            side = np.array([-o[1], o[0], 0.0])
            hang = -np.abs(rng.normal(0, 0.10, n)) * (0.5 + Lb * 0.25)
            q = np.array([0, 0, z]) + o[None, :] * (s * Lb)[:, None] + side[None, :] * wd[:, None] + UP[None, :] * (sag + hang)[:, None]
            nrm = o[None, :] * 0.5 + UP[None, :] * (0.95 + hang[:, None] * 7.0)
            nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
            key = np.clip(nrm @ LKEY, 0, 1); fill = np.clip(nrm @ LFILL, 0, 1)
            inner = 0.42 + 0.58 * s                                                                   # the whorls above shade the inside
            tipl = 0.10 * np.clip(s - 0.75, 0, 1) * 4                                                # fresh growth at the tips
            Lt.append(0.20 + 0.92 * key * inner * (0.8 + 0.2 * z / H) + 0.13 * fill * inner + tipl + rng.normal(0, 0.05))
            P.append(q)
            dv = o * 1.0 + UP * (-0.84 * s.mean() + 0.1)                                              # needles follow the droop of the bough
            sx, sy = proj(dv); Ang.append(np.full(n, math.atan2(sy, sx)) + rng.normal(0, 0.45, n))
            if sp.get('snow'):
                m = max(4, int(Lb * sp['snow'])); ss = sn.uniform(0.16, 1.0, m) ** 0.75
                lie = np.sin(ss * 17.0 + sn.uniform(0, 6.3)) + sn.normal(0, 0.5, m) > -0.62              # in heaps, with green between them
                ss = ss[lie]; m = len(ss); w2 = (0.02 + 0.13 * Lb * (1 - 0.6 * ss)) * sn.normal(0, 0.5, m)
                sg = -0.42 * Lb * ss * ss + 0.10 * Lb * ss + (0.10 * Lb * np.clip(ss - 0.8, 0, 1) * 4)
                SP.append(np.array([0, 0, z]) + o[None, :] * (ss * Lb)[:, None] + side[None, :] * w2[:, None] + UP[None, :] * (sg + sn.uniform(0.02, 0.07, m))[:, None])
                SU.append(np.clip(0.92 - 0.35 * ss * sn.uniform(0.3, 1.2, m), 0, 1)); SI.append(ss); SA.append(np.full(m, math.atan2(sy, sx)) + sn.normal(0, 0.22, m))
        z += sp['step'] * (0.55 + 0.6 * f) * rng.uniform(0.85, 1.15)
    if sp.get('snow'):                                                                                 # and on the leader
        m = 26; h = sn.uniform(0, 1, m)
        SP.append(np.array([0, 0, H - 0.62]) + np.stack([sn.normal(0, 0.05, m) * (1.2 - h), sn.normal(0, 0.03, m), h * 0.75], 1)); SU.append(np.full(m, 0.9)); SI.append(np.full(m, 0.9)); SA.append(sn.uniform(1.1, 2.0, m))
    tn = int(40 * sp.get('keep', 1.0)) + 8                                                            # the leader
    q = np.array([0, 0, H]) + rng.normal(0, 0.07, (tn, 3)) * np.array([1, 1, 3.0]) - UP * 0.25
    P.append(q); Lt.append(np.full(tn, 0.85)); Ang.append(rng.uniform(1.2, 1.9, tn))
    P = np.concatenate(P); Lt = np.concatenate(Lt); Ang = np.concatenate(Ang)
    keepz = P[:, 2] > 0.15
    P, Lt, Ang = P[keepz], Lt[keepz], Ang[keepz]
    cols = leaf_cols(rng, Lt, sp['pal'], 0.11)
    if 'pal2' in sp:
        sel = (np.sin(P[:, 2] * 1.7 + seed) + np.cos(P[:, 0] * 2.9) + rng.normal(0, 0.6, len(P))) > sp.get('pal2_at', 0.5)
        cols[sel] = leaf_cols(rng, Lt[sel], sp['pal2'], 0.12)
    cv = Cv(*bounds(list(P) + [np.zeros(3), np.array([0, 0, H])], 30))
    L, W = sp['leaf']
    masks = leaf_masks(L * S, W * S, 12, 'needle')
    if SP:
        SP = np.concatenate(SP); ok = SP[:, 2] > 0.15; SP = SP[ok]
        sc, sm = snow_dabs(sn, SP, np.concatenate(SU)[ok], np.concatenate(SI)[ok], 7.6, 4.0)
        masks = masks + sm; Ang = np.concatenate([Ang % math.pi, np.concatenate(SA)[ok] % math.pi])         # both kinds of dab in one order, far ones first
        P = np.concatenate([P, SP]); cols = np.concatenate([cols, sc]); kind = np.r_[np.zeros(len(P) - len(SP), int), np.ones(len(SP), int)]
    else: kind = None
    back = P[:, 1] < -0.05
    stamp_dabs(cv, P[back], cols[back] * 0.88, masks, rng, None, Ang[back], kind=None if kind is None else kind[back])
    roots(cv, rng, r0, bark, 5)
    zs = np.linspace(0, H * 0.97, 16)
    for i in range(len(zs) - 1):
        ra = r0 * (1 - zs[i] / H) ** 0.8 + 0.012; rb = r0 * (1 - zs[i + 1] / H) ** 0.8 + 0.012
        if i == 0: ra *= 1.3
        limb(cv, (0.02 * math.sin(zs[i]), 0, zs[i]), (0.02 * math.sin(zs[i + 1]), 0, zs[i + 1]), ra, rb, bark, 1.0 if zs[i] < sp['first'] else 0.7)
    front = ~back
    stamp_dabs(cv, P[front], cols[front], masks, rng, None, Ang[front], kind=None if kind is None else kind[front])
    return finish(cv, 'tree', H, r0) + (H,)

# ---------------------------------------------------------------- willow
def paint_willow(seed, sp):
    rng = np.random.default_rng(seed)
    segs = []
    cz, rx, rz, ncl = sp['crown']
    Ht = sp['trunk']; n = 8
    tp = [np.array([0.10 * z + 0.08 * math.sin(z * 1.6 + seed), 0.0, z]) for z in np.linspace(0, Ht, n + 1)]
    tr = np.linspace(sp['r'], sp['r'] * 0.6, n + 1)
    segs.append((tp, tr, 0))
    centre = np.array([tp[-1][0], 0.0, cz])
    targets = shell_points(rng, centre, rx, rz, ncl, 0.05, 0.14, 0.8, 0.7)
    limbs_to(rng, tp, tr, 0.7, targets, segs, 7, 0.38)
    bark = np.array(sp['bark'], float) / 255
    P, Lt, Ang = [], [], []
    starts = [p for p in targets for _ in range(sp['strands'])]
    for pts, rad, lvl in segs:                               # strands also hang from the outer half of every limb
        if lvl >= 1:
            for q in pts[len(pts) // 2:]:
                for _ in range(max(1, sp['strands'] // 3)): starts.append(q)
    for p in starts:
        if rng.random() > sp.get('keep', 1.0): continue
        p = np.asarray(p, float) + rng.normal(0, 0.16, 3)
        out = unit(np.array([p[0] - centre[0], p[1] - centre[1], 0.0]) + rng.normal(0, 0.35, 3) * np.array([1, 1, 0]))
        Ls = min(rng.uniform(*sp['hang']), max(0.4, p[2] - rng.uniform(0.3, 0.9)))
        n_ = int(Ls * sp['dens'])
        if n_ < 3: continue
        s_ = np.linspace(0, 1, n_)
        q = p[None, :] + out[None, :] * (0.45 * (1 - np.exp(-s_ * 2.5)))[:, None] * rng.uniform(0.4, 1.2) + UP[None, :] * (0.12 * np.sin(s_ * 2.4) - s_ * Ls)[:, None]
        q[:, 0] += rng.normal(0, 0.09) * np.sin(s_ * 3 + rng.uniform(0, 6))
        q += rng.normal(0, 0.03, q.shape)
        nrm = out[None, :] * 0.9 + UP[None, :] * (0.75 - 0.75 * s_[:, None])
        nrm /= np.linalg.norm(nrm, axis=1, keepdims=True)
        key = np.clip(nrm @ LKEY, 0, 1); fill = np.clip(nrm @ LFILL, 0, 1)
        rim = np.clip(np.linalg.norm((q[:, :2] - centre[:2]), axis=1) / (rx + 1e-6), 0, 1.2)       # strands deep inside the dome are in shade
        Lt.append(0.24 + 0.80 * key * (0.35 + 0.65 * rim) + 0.16 * fill * rim - 0.06 * s_ + rng.normal(0, 0.05))
        P.append(q); Ang.append(rng.normal(math.pi / 2, 0.30, n_))
    clusters = [(p + UP * 0.05, sp['cr'] * rng.uniform(0.8, 1.2)) for p in targets]
    Pc, Ic = crown_dabs(rng, clusters, sp['cdens'], 0.7)
    P.append(Pc); Lt.append(crown_light(Pc, Ic, clusters, 0.24)); Ang.append(rng.uniform(0, math.pi, len(Pc)))
    P = np.concatenate(P); Lt = np.concatenate(Lt); Ang = np.concatenate(Ang)
    cols = leaf_cols(rng, Lt, sp['pal'], 0.10)
    allp = [q for pts, rad, lvl in segs for q in pts] + list(P)
    cv = Cv(*bounds(allp, 30))
    L, W = sp['leaf']
    masks = leaf_masks(L * S, W * S, 12, 'leaf')
    back = P[:, 1] < centre[1] - 0.3
    stamp_dabs(cv, P[back], cols[back] * 0.86, masks, rng, None, Ang[back])
    roots(cv, rng, sp['r'], bark, 7)
    for pts, rad, lvl in sorted(segs, key=lambda s: s[2]):
        for i in range(len(pts) - 1):
            z = (pts[i][2] + pts[i + 1][2]) / 2
            r0 = rad[i] * (1.35 if (lvl == 0 and i == 0) else 1.0)
            limb(cv, pts[i], pts[i + 1], r0, rad[i + 1], bark, 1.0 if z < Ht * 0.8 else 0.74, 0.3)
    front = ~back
    stamp_dabs(cv, P[front], cols[front], masks, rng, None, Ang[front])
    top = max(q[2] for q in allp)
    return finish(cv, 'tree', top, sp['r']) + (top,)

# ---------------------------------------------------------------- small plants
def paint_reeds(seed, sp):
    rng = np.random.default_rng(seed)
    blades = []
    for k in range(sp['n']):
        a = rng.uniform(0, 2 * math.pi); rr = sp['rad'] * math.sqrt(rng.uniform(0, 1))
        p = np.array([math.cos(a) * rr, math.sin(a) * rr * 0.8, 0.0])
        d = unit(np.array([math.cos(a) * 0.16 * rr / sp['rad'] + rng.normal(0, 0.07), rng.normal(0, 0.05), 1.0]))
        Lb = rng.uniform(*sp['len']); bend = rng.normal(0, 0.16)
        pts = [p]
        for i in range(7):
            d = unit(d + np.array([bend * 0.22, 0, -0.035 * i * abs(bend) * 4]))
            pts.append(pts[-1] + d * Lb / 7)
        blades.append((p[1], pts, rng.random(), rng.random() < sp['dry'], k < sp['tails']))
    allp = [q for b in blades for q in b[1]]
    cv = Cv(*bounds(allp, 26))
    for d_, pts, tone, dry, tail in sorted(blades, key=lambda b: b[0]):
        c = np.array(sp['dry_col'] if dry else sp['col'], float) / 255 * (0.72 + 0.5 * tone)
        w = 0.011 if not tail else 0.007
        for i in range(len(pts) - 1):
            t0, t1 = i / 7, (i + 1) / 7
            limb(cv, pts[i], pts[i + 1], w * (1 - 0.75 * t0), w * (1 - 0.75 * t1), c * (0.6 + 0.5 * t0), 1.0, 0)
        if tail:                                             # cattail: a brown club below the tip
            a_, b_ = pts[5], pts[6]
            limb(cv, a_ + (b_ - a_) * 0.1, a_ + (b_ - a_) * 0.95, 0.024, 0.022, np.array(sp['tail_col'], float) / 255, 1.0, 0.3)
    top = max(q[2] for q in allp)
    return finish(cv, 'bush', top, sp['rad'] * 0.8) + (top,)

def paint_fern(seed, sp):
    rng = np.random.default_rng(seed)
    P, Lt, Ang, stems = [], [], [], []
    for k in range(sp['n']):
        a = 2 * math.pi * (k + rng.uniform(-.35, .35)) / sp['n']
        o = np.array([math.cos(a), math.sin(a), 0.0]); side = np.array([-o[1], o[0], 0.0])
        Lf = rng.uniform(*sp['len']); up0 = rng.uniform(0.9, 1.5)
        n = 26
        s = np.linspace(0.04, 1, n)
        axis = o[None, :] * (s * Lf * 0.8)[:, None] + UP[None, :] * (up0 * Lf * 1.45 * (s - 0.72 * s * s))[:, None]
        stems.append((o[1], axis))
        wd = 0.20 * Lf * np.sin(np.clip(s * 1.15, 0, 1) * math.pi) ** 0.8 + 0.012
        for sgn in (-1, 1):
            for j in range(3):
                q = axis + side[None, :] * (sgn * wd * (j + 0.6) / 3)[:, None] + UP[None, :] * (-0.10 * wd * (j + 1) / 3)[:, None]
                P.append(q)
                nrm = unit(UP * 1.0 + o * 0.35)
                Lt.append(np.full(n, 0.34 + 0.62 * max(0.0, float(nrm @ LKEY)) + 0.14 * max(0.0, float(nrm @ LFILL))) * (0.78 + 0.3 * s) * (1 - 0.10 * j))
                sx, sy = proj(side * sgn + o * 0.45); Ang.append(np.full(n, math.atan2(sy, sx)) + rng.normal(0, 0.12, n))
    P = np.concatenate(P); Lt = np.concatenate(Lt); Ang = np.concatenate(Ang)
    cols = leaf_cols(rng, Lt, sp['pal'], 0.10)
    cv = Cv(*bounds(list(P) + [np.zeros(3)], 22))
    masks = leaf_masks(sp['leaf'][0] * S, sp['leaf'][1] * S, 12, 'leaf')
    stemc = np.array(sp['stem'], float) / 255
    back = P[:, 1] < 0
    stamp_dabs(cv, P[back], cols[back] * 0.85, masks, rng, None, Ang[back])
    for d_, axis in sorted(stems, key=lambda t: t[0]):
        for i in range(0, len(axis) - 2, 2): limb(cv, axis[i], axis[i + 2], 0.008, 0.006, stemc, 1.0, 0)
    stamp_dabs(cv, P[~back], cols[~back], masks, rng, None, Ang[~back])
    top = float(P[:, 2].max())
    return finish(cv, 'bush', top, 0.25) + (top,)

def paint_bramble(seed, sp):
    rng = np.random.default_rng(seed)
    canes, P, Lt = [], [], []
    for k in range(sp['n']):
        a = rng.uniform(0, 2 * math.pi)
        o = np.array([math.cos(a), math.sin(a), 0.0])
        reach = rng.uniform(*sp['reach']); peak = rng.uniform(*sp['peak'])
        s = np.linspace(0, 1, 16)
        pts = o[None, :] * (s * reach)[:, None] + UP[None, :] * (peak * 4 * s * (1 - s) * (1 - 0.25 * s) + 0.03)[:, None] + rng.normal(0, 0.015, (16, 3))
        canes.append((o[1], pts))
        for i in range(2, 16):
            m = rng.integers(2, 5)
            q = pts[i][None, :] + rng.normal(0, 0.075, (m, 3))
            q[:, 2] = np.maximum(q[:, 2], 0.03)
            P.append(q)
            nrm = unit(UP + o * 0.3 * (2 * s[i] - 1))
            Lt.append(np.full(m, 0.32 + 0.66 * max(0.0, float(nrm @ LKEY)) * (0.55 + 0.45 * pts[i][2] / sp['peak'][1]) + 0.14))
    P = np.concatenate(P); Lt = np.concatenate(Lt)
    cols = leaf_cols(rng, Lt, sp['pal'], 0.14)
    cv = Cv(*bounds(list(P) + [np.zeros(3)], 22))
    masks = leaf_masks(sp['leaf'][0] * S, sp['leaf'][1] * S, 12, 'leaf')
    cane = np.array(sp['cane'], float) / 255
    back = P[:, 1] < 0
    stamp_dabs(cv, P[back], cols[back] * 0.85, masks, rng)
    for d_, pts in sorted(canes, key=lambda t: t[0]):
        for i in range(len(pts) - 1): limb(cv, pts[i], pts[i + 1], 0.012 * (1 - i / 22), 0.012 * (1 - (i + 1) / 22), cane, 1.0, 0)
    stamp_dabs(cv, P[~back], cols[~back], masks, rng)
    if 'fruit' in sp:
        n, fr, fc = sp['fruit']
        fm = leaf_masks(fr * 2 * PXR * S, fr * 2 * PXR * S, 1, 'dot')[0]
        for i in rng.choice(np.nonzero(~back)[0], min(n, int((~back).sum())), replace=False):
            x, y = proj(P[i]); h, w = fm[0].shape
            c = np.array(fc[rng.integers(len(fc))], float) / 255
            cv.blend(int(x) - w // 2, int(y) - h // 2, fm[0], (c[None, None, :] * fm[1] * fm[1]).astype(np.float32))
    top = float(P[:, 2].max())
    return finish(cv, 'bush', top, 0.4) + (top,)

def paint_mound(seed, sp):
    """Low rounded plants made of leaf clusters only: heather cushion, juniper column, ivy over rubble."""
    rng = np.random.default_rng(seed)
    clusters = [(np.array(c, float) + rng.normal(0, 0.03, 3), r * rng.uniform(0.9, 1.1)) for c, r in sp['clusters']]
    cv_pts = [np.array(c) + np.array([dx * r, dy * r, dz * r]) for c, r in clusters for dx in (-1, 1) for dy in (-1, 1) for dz in (-1, 1)]
    cv = Cv(*bounds(cv_pts + [np.zeros(3)], 22))
    if 'stones' in sp:
        for k in range(sp['stones']):
            a = rng.uniform(0, 2 * math.pi); rr = rng.uniform(0.1, sp['stone_r'])
            p = np.array([math.cos(a) * rr, math.sin(a) * rr * 0.8, rng.uniform(0.05, 0.22)])
            g = rng.uniform(0.34, 0.5)
            limb(cv, p, p + rng.normal(0, 0.12, 3) * np.array([1, 1, 0.4]), rng.uniform(0.10, 0.2), rng.uniform(0.08, 0.16), np.array([g, g * 0.97, g * 0.92]), 1.0, 0.5)
    P, I = crown_dabs(rng, clusters, sp['dens'], sp.get('squash', 0.6), sp.get('shell', 0.45))
    ok = P[:, 2] > 0.02
    P, I = P[ok], I[ok]
    light = crown_light(P, I, clusters, sp.get('amb', 0.30))
    cols = leaf_cols(rng, light, sp['pal'], 0.13)
    if 'bloom' in sp:                                        # flowers sit on the lit top of the cushion
        frac, bpal = sp['bloom']
        sel = (light > 0.55) & (rng.random(len(P)) < frac)
        cols[sel] = leaf_cols(rng, light[sel], bpal, 0.12)
    masks = leaf_masks(sp['leaf'][0] * S, sp['leaf'][1] * S, 12, sp.get('leaf_kind', 'leaf'))
    kind = None; top = float(P[:, 2].max())
    if 'snow' in sp:
        sn = np.random.default_rng(seed + 900)
        nz = np.array([(P[i, 2] - clusters[I[i]][0][2]) / clusters[I[i]][1] for i in range(len(P))])                   # 1 on top of its clump
        lump = np.sin(P[:, 0] * 11.0 + seed) + np.sin(P[:, 2] * 9.0 + P[:, 0] * 5.0)
        sel = np.nonzero((nz + 0.16 * lump + sn.normal(0, 0.12, len(P)) > sp['snow']) & (light > 0.30))[0]
        SP = P[sel] + np.array([0, 0.03, 0.04]); sc, sm = snow_dabs(sn, SP, np.clip(nz[sel], 0.2, 1), np.clip(light[sel] * 1.3, 0, 1), 5.4, 3.8)
        P = np.concatenate([P, SP]); cols = np.concatenate([cols, sc]); masks = masks + sm
        kind = np.r_[np.zeros(len(P) - len(SP), int), np.ones(len(SP), int)]
    stamp_dabs(cv, P, cols, masks, rng, kind=kind)
    return finish(cv, 'bush', top, sp.get('base_r', 0.3)) + (top,)

# ---------------------------------------------------------------- species
OAK_BARK = (86, 70, 54); BEECH_BARK = (112, 110, 102); APPLE_BARK = (78, 62, 50); WILLOW_BARK = (84, 74, 58); SPRUCE_BARK = (82, 62, 48)
G_OAK = ((20, 36, 16), (56, 94, 32), (128, 158, 60))
G_BEECH = ((24, 46, 16), (68, 114, 34), (150, 178, 66))
G_APPLE = ((24, 42, 18), (62, 102, 36), (134, 162, 68))
G_SPRUCE = ((12, 28, 20), (34, 66, 40), (86, 122, 70))
G_WILLOW = ((36, 54, 20), (92, 124, 42), (172, 188, 84))
G_HAZEL = ((30, 54, 18), (74, 118, 36), (142, 172, 66))
AUT_GOLD = ((84, 44, 14), (176, 108, 26), (232, 176, 56))
AUT_COPPER = ((78, 30, 14), (160, 70, 24), (214, 120, 44))
RED_ORCH = ((66, 18, 16), (138, 36, 26), (198, 70, 40))
SICK = ((52, 46, 28), (104, 94, 50), (150, 138, 78))
OAK = dict(crown=(5.7, 3.3, 2.9, 40), trunk=4.6, r=0.32, r_top=0.15, attach=0.55, mains=7, cr=0.72, dens=210, leaf=(5.0, 3.3), pal=G_OAK, bark=OAK_BARK, furrow=0.3, lobes=0.2)
BEECH = dict(crown=(6.6, 2.7, 3.8, 56), trunk=8.2, r=0.27, r_top=0.07, attach=0.42, mains=9, cr=0.66, dens=220, leaf=(4.2, 2.8), pal=G_BEECH, bark=BEECH_BARK, furrow=0.08, zmin=-0.45)
APPLE = dict(crown=(3.0, 1.9, 1.45, 22), trunk=2.1, r=0.16, r_top=0.09, attach=0.6, mains=5, cr=0.46, dens=230, leaf=(4.4, 3.0), pal=G_APPLE, bark=APPLE_BARK, furrow=0.3, roots=5,
             lean=(0.07, 0.0), zmin=-0.2)
SAPLING = dict(crown=(2.15, 0.62, 0.95, 9), trunk=2.7, r=0.04, r_top=0.012, attach=0.4, mains=5, cr=0.26, dens=190, leaf=(4.4, 3.0), pal=G_HAZEL, bark=(120, 112, 96), furrow=0.0,
               roots=0, keep=0.8, zmin=-0.5)
HAZEL = dict(stems=8, tilt=(12, 38), trunk=1.5, r=0.030, seg=0.3, wig=0.08, lift=[0.02, 0.10, 0.05], taper=0.55, levels=2, kids=[3, 2], **{'from': 0.5}, ang=[30, 34], ratio=0.62,
             cr=0.40, dens=190, leaf=(5.0, 4.0), pal=G_HAZEL, bark=(84, 70, 54), mid_tips=True, furrow=0.0, kind='bush', floor=0.12)
SPRUCE = dict(h=11.0, R=2.5, r=0.24, first=1.2, step=0.5, dens=230, leaf=(5.6, 1.9), pal=G_SPRUCE, bark=SPRUCE_BARK)
WILLOW = dict(crown=(4.9, 2.7, 2.0, 16), trunk=2.6, r=0.36, strands=10, hang=(2.2, 4.4), dens=32, cr=0.5, cdens=120, leaf=(5.2, 1.7), pal=G_WILLOW, bark=WILLOW_BARK)
def V(base, **kw):
    d = dict(base); d.update(kw); return d

PAINTED = {
    # id: (function, spec, seed)
    'tree_oak':          (paint_broadleaf, OAK, 11),
    'tree_oak_autumn':   (paint_broadleaf, V(OAK, pal=AUT_GOLD, pal2=AUT_COPPER, pal2_at=0.2, keep=0.9), 11),
    'tree_oak_sick':     (paint_broadleaf, V(OAK, pal=SICK, keep=0.38, amb=0.34), 11),
    'tree_beech':        (paint_broadleaf, BEECH, 23),
    'tree_beech_autumn': (paint_broadleaf, V(BEECH, pal=AUT_COPPER, pal2=AUT_GOLD, pal2_at=0.5), 23),
    'tree_apple':        (paint_broadleaf, V(APPLE, fruit=(46, 0.05, (176, 40, 30))), 31),
    'tree_apple_red':    (paint_broadleaf, V(APPLE, pal=RED_ORCH, pal2=G_APPLE, pal2_at=1.0, fruit=(70, 0.05, (206, 44, 30))), 37),
    'tree_sapling':      (paint_broadleaf, SAPLING, 41),
    'tree_spruce':       (paint_spruce, SPRUCE, 51),
    'tree_spruce_sick':  (paint_spruce, V(SPRUCE, pal=((40, 30, 20), (96, 66, 36), (150, 110, 60)), pal2=G_SPRUCE, pal2_at=0.9, keep=0.62), 51),
    'tree_willow':       (paint_willow, WILLOW, 61),
    'bush_hazel':        (paint_broadleaf, HAZEL, 71),
    'bush_bramble':      (paint_bramble, dict(n=13, reach=(0.5, 1.15), peak=(0.5, 1.15), leaf=(5.0, 3.4), pal=((24, 40, 18), (52, 84, 30), (104, 132, 52)), cane=(96, 52, 44),
                                              fruit=(26, 0.028, ((40, 22, 44), (30, 18, 36), (140, 30, 40)))), 81),
    'reed_clump':        (paint_reeds, dict(n=58, rad=0.36, len=(1.2, 2.1), dry=0.25, tails=7, col=(84, 112, 46), dry_col=(160, 140, 84), tail_col=(84, 52, 30)), 91),
    'bush_fern':         (paint_fern, dict(n=13, len=(0.75, 1.1), leaf=(7.0, 2.4), pal=((22, 44, 16), (50, 92, 28), (110, 148, 50)), stem=(70, 84, 36)), 101),
    'bush_heather':      (paint_mound, dict(clusters=[((0, 0, 0.16), 0.30), ((-0.24, 0.05, 0.12), 0.24), ((0.22, 0.10, 0.12), 0.24), ((0.05, -0.2, 0.13), 0.22), ((0.0, 0.25, 0.10), 0.2)],
                                            dens=420, squash=0.62, leaf=(3.0, 1.8), pal=((30, 36, 22), (60, 66, 36), (96, 96, 56)),
                                            bloom=(0.62, ((84, 36, 84), (140, 70, 132), (188, 112, 176))), base_r=0.3), 111),
    'bush_juniper':      (paint_mound, dict(clusters=[((0, 0, 0.3), 0.34), ((0.03, 0, 0.7), 0.32), ((-0.02, 0, 1.1), 0.28), ((0.02, 0, 1.45), 0.22), ((0, 0, 1.75), 0.15), ((0.2, 0.1, 0.45), 0.22), ((-0.2, -0.05, 0.6), 0.2)],
                                            dens=330, squash=1.15, leaf=(4.4, 1.5), leaf_kind='needle', pal=((14, 30, 26), (36, 64, 50), (82, 112, 86)), base_r=0.28), 121),
    'bush_ivy_mound':    (paint_mound, dict(clusters=[((0, 0, 0.3), 0.5), ((-0.38, 0.1, 0.2), 0.36), ((0.4, 0.12, 0.2), 0.34), ((0.05, 0.36, 0.14), 0.3), ((0.1, -0.3, 0.3), 0.3)],
                                            dens=230, squash=0.7, shell=0.25, leaf=(5.2, 4.2), pal=((14, 34, 16), (32, 68, 28), (78, 116, 52)), stones=7, stone_r=0.62, base_r=0.5), 131),
}

def do_paint(ids):
    for pid in ids or PAINTED:
        fn, sp, seed = PAINTED[pid]
        out, anchor, top = fn(seed, sp)
        e = save_prop(pid, out, anchor, float(top))
        print('paint', pid, out.shape[1], 'x', out.shape[0], e, flush=True)

# what grows where snow lies -> how much of it: snow dabs per metre of bough, or how high on a clump they begin
SNOWY = {'tree_spruce': 82, 'tree_spruce_sick': 66, 'bush_juniper': 0.10, 'bush_heather': 0.0}

def frosty(c):
    # needles in the cold: darker, greyer and a little blue
    g = lum(np.array(c, float)); return tuple((np.array(c, float) * 0.5 + g * np.array([0.90, 1.0, 1.06]) * 0.5) * 0.86)

def do_snow(ids):
    for pid in ids or SNOWY:
        fn, sp, seed = PAINTED[pid]
        _BOX['keep'] = None; plain, _, _ = fn(seed, sp)
        _BOX['keep'] = _BOX['last']; out, _, _ = fn(seed, V(sp, snow=SNOWY[pid], **{k: tuple(frosty(c) for c in sp[k]) for k in ('pal', 'pal2') if k in sp})); _BOX['keep'] = None
        old = Image.open(os.path.join(OUT, pid + '.png')).size
        assert out.shape == plain.shape and old == (out.shape[1], out.shape[0]), (pid, old, out.shape, plain.shape)
        Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, pid + '_snow.png'), optimize=True)
        print('snow', pid, old, flush=True)

# ---------------------------------------------------------------- flat decals: painted top-down, then laid onto the ground plane
DK = 140.0            # top-down px per metre

def td(p):
    p = np.asarray(p, float)
    return p[..., 0] * DK, p[..., 1] * DK

def to_iso(cv, E):
    """Top-down canvas covering E x E metres (centred on the origin) -> isometric RGBA at S px per logical px, anchor at the centre."""
    a = cv.c.copy()                                       # premultiplied
    W, H = int(E * 96 * S), int(E * 48 * S)
    k1, k2 = DK / (96.0 * S), DK / (48.0 * S)
    n = a.shape[0]
    cu = n / 2 - k1 * W / 2 - k2 * H / 2; cvv = n / 2 + k1 * W / 2 - k2 * H / 2
    chans = []
    for i in range(4):
        im = Image.fromarray(a[..., i].astype(np.float32), mode='F')
        chans.append(np.asarray(im.transform((W, H), Image.AFFINE, (k1, k2, cu, -k1, k2, cvv), Image.BICUBIC)))
    out = np.clip(np.dstack(chans), 0, 1)
    al = out[..., 3:4]
    out[..., :3] = np.where(al > 1e-4, out[..., :3] / np.maximum(al, 1e-4), 0)
    out = np.clip(out, 0, 1)
    ys, xs = np.nonzero(out[..., 3] > 0.02)
    x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
    x0 -= x0 % 2; y0 -= y0 % 2
    out = out[y0:y1, x0:x1]
    if out.shape[0] % 2: out = np.pad(out, ((0, 1), (0, 0), (0, 0)))
    if out.shape[1] % 2: out = np.pad(out, ((0, 0), (0, 1), (0, 0)))
    return out, (W / 2 - x0, H / 2 - y0)

def blob_mask(n, seed, r0=0.36, rough=0.22):
    """Irregular soft patch in an n x n canvas."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from art_env_tex import fnoise
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    d = np.hypot(xx - n / 2, yy - n / 2) / n
    nz = fnoise(n, n, seed, 1.9, 1, 14).astype(np.float32)
    return smooth(r0 + rough * nz * 0.5 - d, 0.0, 0.07)

def walk(rng, p, a, length, step=0.05, turn=0.35):
    pts = [np.array([p[0], p[1], 0.0])]
    for i in range(int(length / step)):
        a += rng.normal(0, turn)
        pts.append(pts[-1] + np.array([math.cos(a), math.sin(a), 0.0]) * step)
    return pts

def td_canvas(E):
    n = int(E * DK)
    return Cv(-n / 2, -n / 2, n / 2, n / 2), n

def td_dabs(cv, rng, P, cols, masks, shadow=0.4):
    P = np.asarray(P, float)
    order = rng.permutation(len(P))
    px, py = td(P)
    ri = rng.integers(0, len(masks), len(P))
    for i in order:
        m, sh = masks[ri[i]]
        h, w = m.shape
        x, y = int(px[i]) - w // 2, int(py[i]) - h // 2
        if shadow > 0: cv.blend(x + 2, y + 3, m * shadow, np.zeros(3, np.float32))
        cv.blend(x, y, m, cols[i] * sh)

def decal_ivy(seed):
    rng = np.random.default_rng(seed)
    E = 2.6; cv, n = td_canvas(E)
    o = rng.uniform(-0.3, 0.3, 2)
    P = []; stem = np.array([52, 40, 28]) / 255
    for k in range(11):
        pts = walk(rng, o + rng.normal(0, 0.12, 2), rng.uniform(0, 6.28), rng.uniform(0.6, 1.15), 0.05, 0.3)
        for i in range(len(pts) - 1): limb(cv, pts[i], pts[i + 1], 0.012, 0.010, stem, 1.0, 0, td, DK)
        for i, q in enumerate(pts):
            for _ in range(2 if i < len(pts) * 0.7 else 1): P.append(q + np.append(rng.normal(0, 0.05, 2), 0))
        if rng.random() < 0.7:
            j = rng.integers(3, len(pts) - 2)
            side = walk(rng, pts[j][:2], rng.uniform(0, 6.28), rng.uniform(0.3, 0.6), 0.05, 0.35)
            for i in range(len(side) - 1): limb(cv, side[i], side[i + 1], 0.009, 0.008, stem, 1.0, 0, td, DK)
            P += [q + np.append(rng.normal(0, 0.04, 2), 0) for q in side]
    P = np.array(P)
    lt = 0.45 + 0.4 * rng.random(len(P)) - 0.18 * np.clip(np.linalg.norm(P[:, :2] - o, axis=1) - 0.7, 0, 1)
    cols = leaf_cols(rng, lt, ((14, 34, 16), (34, 72, 28), (82, 122, 52)), 0.14)
    td_dabs(cv, rng, P, cols, leaf_masks(13, 11, 12, 'leaf'), 0.45)
    return to_iso(cv, E)

def decal_moss(seed):
    rng = np.random.default_rng(seed)
    E = 2.2; cv, n = td_canvas(E)
    mask = blob_mask(n, seed, 0.30, 0.3)
    P = rng.uniform(-E / 2, E / 2, (2600, 2))
    ix = np.clip(((P[:, 0] + E / 2) * DK).astype(int), 0, n - 1); iy = np.clip(((P[:, 1] + E / 2) * DK).astype(int), 0, n - 1)
    keep = mask[iy, ix] > rng.uniform(0.15, 0.9, len(P))
    P = np.c_[P[keep], np.zeros(keep.sum())]
    lt = 0.35 + 0.5 * rng.random(len(P))
    cols = leaf_cols(rng, lt, ((26, 46, 16), (58, 90, 28), (112, 138, 50)), 0.12)
    td_dabs(cv, rng, P, cols, leaf_masks(12, 10, 6, 'dot'), 0.3)
    return to_iso(cv, E)

def decal_roots(seed):
    rng = np.random.default_rng(seed)
    E = 2.8; cv, n = td_canvas(E)
    bark = np.array([78, 62, 46]) / 255
    o = rng.uniform(-0.2, 0.2, 2); a0 = rng.uniform(0, 6.28)
    polys = []
    for k in range(6):
        a = a0 + 2 * math.pi * k / 6 + rng.normal(0, 0.3)
        pts = walk(rng, o, a, rng.uniform(0.7, 1.25), 0.07, 0.22)
        polys.append((pts, 0.055))
        if rng.random() < 0.8:
            j = rng.integers(3, len(pts) - 3)
            polys.append((walk(rng, pts[j][:2], a + rng.choice([-1, 1]) * rng.uniform(0.5, 1.0), rng.uniform(0.3, 0.6), 0.07, 0.25), 0.03))
    for pts, r in polys:                                      # the shadow first, then the root
        for i in range(len(pts) - 1):
            t0, t1 = i / len(pts), (i + 1) / len(pts)
            sh = np.array([0.03, 0.03, 0.0])
            limb(cv, pts[i] + sh, pts[i + 1] + sh, r * (1 - 0.85 * t0) * 1.15, r * (1 - 0.85 * t1) * 1.15, np.zeros(3), 1.0, 0, td, DK)
    cv.c *= 0.42                                              # shadow strength
    for pts, r in polys:
        for i in range(len(pts) - 1):
            t0, t1 = i / len(pts), (i + 1) / len(pts)
            limb(cv, pts[i], pts[i + 1], r * (1 - 0.85 * t0), r * (1 - 0.85 * t1), bark * rng.uniform(0.9, 1.1), 1.0, 0.3, td, DK)
    P = np.c_[rng.normal(0, 0.35, (60, 2)) + o, np.zeros(60)]
    td_dabs(cv, rng, P, leaf_cols(rng, 0.4 + 0.4 * rng.random(60), ((26, 46, 16), (58, 90, 28), (112, 138, 50))), leaf_masks(10, 8, 6, 'dot'), 0.2)
    return to_iso(cv, E)

def decal_cracks(seed):
    rng = np.random.default_rng(seed)
    E = 2.8; cv, n = td_canvas(E)
    o = rng.uniform(-0.25, 0.25, 2); a0 = rng.uniform(0, 6.28)
    dark = np.array([20, 18, 16]) / 255; rim = np.array([120, 112, 100]) / 255
    cr = []
    for k in range(4):
        pts = walk(rng, o, a0 + 2 * math.pi * k / 4 + rng.normal(0, 0.35), rng.uniform(0.7, 1.25), 0.05, 0.5)
        cr.append((pts, 0.016))
        for b in range(2):
            j = rng.integers(2, len(pts) - 2)
            cr.append((walk(rng, pts[j][:2], rng.uniform(0, 6.28), rng.uniform(0.2, 0.55), 0.05, 0.55), 0.009))
    for pts, r in cr:
        for i in range(len(pts) - 1):
            t0 = i / len(pts)
            limb(cv, pts[i] + np.array([-0.008, -0.008, 0]), pts[i + 1] + np.array([-0.008, -0.008, 0]), r * 1.6 * (1 - 0.7 * t0), r * 1.6 * (1 - 0.7 * t0), rim, 1.0, 0, td, DK)
    cv.c *= 0.35
    for pts, r in cr:
        for i in range(len(pts) - 1):
            t0, t1 = i / len(pts), (i + 1) / len(pts)
            limb(cv, pts[i], pts[i + 1], r * (1 - 0.7 * t0), r * (1 - 0.7 * t1), dark, 1.0, 0, td, DK)
    greens = ((30, 52, 20), (66, 104, 36), (118, 148, 58))
    for pts, r in cr:                                         # weeds grow out of the cracks: tufts of blades and a few broad leaves
        for q in pts[1::2]:
            if rng.random() < 0.6: continue
            c0 = q[:2] + rng.normal(0, 0.02, 2)
            for b in range(rng.integers(5, 12)):
                a = rng.uniform(0, 6.28); L = rng.uniform(0.05, 0.14)
                col = leaf_cols(rng, np.array([rng.uniform(0.3, 1.0)]), greens)[0]
                mid = c0 + np.array([math.cos(a), math.sin(a)]) * L * 0.5; tip = c0 + np.array([math.cos(a + 0.25), math.sin(a + 0.25)]) * L
                limb(cv, np.append(c0, 0), np.append(mid, 0), 0.008, 0.006, col * 0.75, 1.0, 0, td, DK)
                limb(cv, np.append(mid, 0), np.append(tip, 0), 0.006, 0.002, col, 1.0, 0, td, DK)
    L_ = [q + np.append(rng.normal(0, 0.05, 2), 0) for pts, r in cr for q in pts[2::4]]
    if L_:
        L_ = np.array(L_)
        td_dabs(cv, rng, L_, leaf_cols(rng, 0.4 + 0.5 * rng.random(len(L_)), greens), leaf_masks(11, 8, 12, 'leaf'), 0.35)
        fl = L_[rng.random(len(L_)) < 0.3] + np.append(rng.normal(0, 0.03, 2), 0)
        if len(fl): td_dabs(cv, rng, fl, np.tile(np.array([[0.92, 0.80, 0.26]], np.float32), (len(fl), 1)), leaf_masks(6, 6, 1, 'dot'), 0.3)
    return to_iso(cv, E)

def decal_leaves(seed, pal=((96, 26, 18), (164, 56, 28), (212, 120, 44))):
    rng = np.random.default_rng(seed)
    E = 2.6; cv, n = td_canvas(E)
    P = rng.normal(0, 0.42, (420, 2)); P = P[np.linalg.norm(P, axis=1) < E / 2 - 0.12]
    P = np.c_[P, np.zeros(len(P))]
    cols = leaf_cols(rng, 0.3 + 0.7 * rng.random(len(P)), pal, 0.16)
    br = rng.random(len(P)) < 0.2
    cols[br] = leaf_cols(rng, 0.3 + 0.6 * rng.random(int(br.sum())), ((60, 40, 22), (110, 76, 36), (150, 116, 56)), 0.12)
    td_dabs(cv, rng, P, cols, leaf_masks(15, 9, 12, 'leaf'), 0.4)
    return to_iso(cv, E)

DECALS = {
    'overgrowth_ivy_a': (decal_ivy, 201), 'overgrowth_ivy_b': (decal_ivy, 202),
    'overgrowth_moss_a': (decal_moss, 211), 'overgrowth_moss_b': (decal_moss, 212),
    'overgrowth_roots_a': (decal_roots, 221), 'overgrowth_roots_b': (decal_roots, 222),
    'overgrowth_cracks_a': (decal_cracks, 231), 'overgrowth_cracks_b': (decal_cracks, 232),
    'overgrowth_leaves_red': (decal_leaves, 241),
    'overgrowth_leaves': (lambda seed: decal_leaves(seed, ((84, 52, 20), (150, 104, 36), (206, 164, 66))), 242),
}

def do_decals(ids):
    for pid in ids or DECALS:
        fn, seed = DECALS[pid]
        out, anchor = fn(seed)
        e = save_prop(pid, out, anchor, 0.0)
        print('decal', pid, out.shape[1], 'x', out.shape[0], e, flush=True)

if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'photos'
    ids = sys.argv[2:]
    if cmd == 'photos': do_photos(ids)
    elif cmd == 'variants': do_variants(ids)
    elif cmd == 'fresh': do_fresh(ids)
    elif cmd == 'sheet':
        nm = 'sheet'
        if ids and ids[0].startswith('--name='): nm = ids[0][7:]; ids = ids[1:]
        do_sheet(ids, nm)
    elif cmd == 'paint': do_paint(ids)
    elif cmd == 'snow': do_snow(ids)
    elif cmd == 'decals': do_decals(ids)
    else:
        print(__doc__)
