"""Shared numpy toolkit for UI art: tileable noise, height-field shading, rusted steel."""
import os, numpy as np
from scipy import ndimage as ndi
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ui"); FONTS = os.path.join(ROOT, "assets", "fonts")
AMBER = (255, 182, 72)
G = ndi.gaussian_filter

def C(*c): return np.array(c, float) / 255.
def ss(a, b, x):
    t = np.clip((x - a) / (b - a + 1e-9), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, m):
    m = m[..., None] if np.ndim(m) == 2 else m
    return a * (1 - m) + b * m
def tileto(n, shape, off=(0, 0)):
    ys = (np.arange(shape[0]) - off[0]) % n.shape[0]; xs = (np.arange(shape[1]) - off[1]) % n.shape[1]
    return n[np.ix_(ys, xs)]
def noise(shape, sigma, seed, period=None, off=(0, 0)):
    p = period or shape
    n = G(np.random.default_rng(seed).standard_normal(p), sigma, mode="wrap")
    n = (n - n.mean()) / (n.std() + 1e-9)
    return tileto(n, shape, off)
def fbm(shape, sigma, seed, period=None, off=(0, 0), octs=5, gain=.6):
    t = 0; a = 1; s = 0
    for i in range(octs):
        t = t + a * noise(shape, max(sigma / 2 ** i, .5), seed + i * 17, period, off); s += a * a; a *= gain
    return t / s ** .5
def grid(h, w): return np.mgrid[0:h, 0:w].astype(float) + .5
def rbox(yy, xx, x, y, w, h, r=0.):
    """signed distance (negative inside) to a rounded box"""
    qx = np.abs(xx - x - w / 2) - w / 2 + r; qy = np.abs(yy - y - h / 2) - h / 2 + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def chbox(yy, xx, x, y, w, h, c):
    """chamfered box"""
    qx = np.abs(xx - x - w / 2) - w / 2; qy = np.abs(yy - y - h / 2) - h / 2
    return np.maximum(np.maximum(qx, qy), (qx + qy + c) * .7071)
def bevel(d, w):
    """height 0..1 rising inward from the edge of an sdf over w px (rounded)"""
    t = np.clip(-d / w, 0, 1); return np.sqrt(1 - (1 - t) ** 2)
def shade(h, alb, spec=.35, gloss=24, ao=.05, aor=8, L=(-.5, -.72, .8), mode="nearest"):
    gy, gx = np.gradient(h)
    n = np.stack([-gx, -gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    L = np.array(L, float); L /= np.linalg.norm(L)
    d = np.maximum(n @ L, 0) / L[2]
    H = L + [0, 0, 1]; H /= np.linalg.norm(H)
    s = np.maximum(n @ H, 0) ** gloss - H[2] ** gloss
    occ = np.clip(1 - ao * np.maximum(G(h, aor, mode=mode) - h, 0), .15, 1)
    sp = spec if np.ndim(spec) == 0 else spec[..., None]
    return alb * (.22 + .78 * d)[..., None] * occ[..., None] + sp * np.maximum(s, -.06)[..., None] * np.array([1, .93, .8])
def scratches(shape, n, seed, period=None, off=(0, 0), lmax=60, w=1):
    p = period or shape; im = Image.new("L", (p[1], p[0])); d = ImageDraw.Draw(im); r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = r.random(2) * (p[1], p[0]); a = r.normal(.5, .6); l = r.random() ** 2 * lmax + 6; v = int(r.integers(60, 220))
        for ox in (-p[1], 0, p[1]):
            for oy in (-p[0], 0, p[0]):
                d.line([(x + ox, y + oy), (x + ox + l * np.cos(a), y + oy + l * np.sin(a))], fill=v, width=w)
    return tileto(np.asarray(im) / 255., shape, off)
RUST = [C(38, 22, 15), C(92, 47, 22), C(146, 80, 34)]
def steel(h, seed, base=(66, 62, 54), rust=.5, wear=1., period=None, off=(0, 0), S=4, spec=.3, drips=None, scr=40, grime=.5):
    """returns shaded RGB for height field h (supersampled S)."""
    sh = h.shape; kw = dict(period=period, off=off); base = C(*base)
    big = fbm(sh, 9 * S, seed, **kw); fine = fbm(sh, 1.6 * S, seed + 5, **kw, octs=4); gr = noise(sh, .6, seed + 9, **kw)
    r = np.random.default_rng(seed + 3).standard_normal(period or sh); st = G(r, (12 * S, .7 * S), mode="wrap"); st = tileto(st / st.std(), sh, off)
    cav = G(h, 3 * S) - h                      # >0 in cavities
    cx = np.maximum(h - G(h, 1.2 * S), 0)      # convex edges
    m = big * .55 + fine * .35 + st * .32 + np.clip(cav, 0, 3 * S) * .22 / S
    if drips is not None: m = m + drips
    t = 1.35 - rust * 1.7
    rm = ss(t, t + .55, m); halo = ss(t - .7, t + .1, m)
    alb = base * (1 + .09 * big + .035 * fine + .03 * gr + .03 * st)[..., None]
    alb = alb * (1 - .28 * halo)[..., None] + C(60, 34, 18) * (.22 * halo)[..., None]
    rc = mix(mix(RUST[0], RUST[1], ss(-1, .4, fine)), RUST[2], ss(.3, 1.8, fine + .35 * gr))
    alb = mix(alb, rc, rm * .93)
    sc = scratches(sh, scr, seed + 4, lmax=18 * S, w=max(1, S // 3), **kw) if scr else 0
    em = np.clip(ss(.10 * S, .42 * S, cx) * ss(-1.0, .6, fine + .5 * gr) * wear + sc * .35 * (1 - rm), 0, 1)
    alb = mix(alb, C(150, 140, 122), em * .62)
    gm = ss(0, 1.4 * S, cav) * grime; alb = alb * (1 - .6 * gm)[..., None]
    h2 = h + rm * (.16 * S + .07 * S * fine) + .014 * S * gr + .016 * S * fine + .05 * S * big - (sc * .15 * S if scr else 0)
    return shade(h2, alb, spec=spec * (1 - .8 * rm) + .25 * em, ao=.16 / S, aor=3 * S)
def dome(yy, xx, cx, cy, r, z):
    q = np.clip(1 - ((xx - cx) ** 2 + (yy - cy) ** 2) / r ** 2, 0, 1); return z * np.sqrt(q)
def rivet(h, yy, xx, cx, cy, r, z=None, slot=None):
    """adds rivet (or slotted screw when slot=angle) with a pressed ring"""
    z = z or r * .55; d = np.hypot(xx - cx, yy - cy)
    h = h - .35 * z * np.exp(-((d - r * 1.15) / (r * .22)) ** 2)
    if slot is None: return h + dome(yy, xx, cx, cy, r, z)
    head = z * .8 * ss(r, r * .72, d); a = slot
    u = (xx - cx) * -np.sin(a) + (yy - cy) * np.cos(a)
    return h + head - z * .9 * ss(r * .22, r * .1, np.abs(u)) * (d < r * .9)
def dripmask(yy, xx, pts, S, amt=1.0, ln=22):
    m = np.zeros(yy.shape)
    for cx, cy in pts:
        dy = yy - cy; m += amt * np.exp(-((xx - cx) / (2.2 * S)) ** 2) * np.where(dy > 0, np.exp(-dy / (ln * S)), np.exp(-(dy / (2.5 * S)) ** 2))
    return m
def down(rgb, a, S):
    """premultiplied box downsample -> PIL RGBA"""
    a = np.broadcast_to(a, rgb.shape[:2]).astype(float); H, W = a.shape[0] // S, a.shape[1] // S
    p = np.dstack([np.clip(rgb, 0, 1) * a[..., None], a])[:H * S, :W * S].reshape(H, S, W, S, 4).mean((1, 3))
    al = p[..., 3:]; c = np.where(al > 1e-4, p[..., :3] / np.maximum(al, 1e-4), 0)
    return Image.fromarray((np.dstack([c, al]) * 255 + .5).clip(0, 255).astype(np.uint8), "RGBA")
def save(im, name):
    p = os.path.join(OUT, name); os.makedirs(os.path.dirname(p), exist_ok=True); im.save(p); print(name, im.size)
def font(n, s): return ImageFont.truetype(os.path.join(FONTS, n), s)
def textmask(shape, items, S):
    """items: (x,y,text,size,fontfile[,anchor]) in final px"""
    im = Image.new("L", (shape[1], shape[0])); d = ImageDraw.Draw(im)
    for it in items: d.text((it[0] * S, it[1] * S), it[2], fill=255, font=font(it[4], int(it[3] * S)), anchor=it[5] if len(it) > 5 else "mm")
    return np.asarray(im) / 255.
def sheet(paths, out, cell=96, cols=10, bg=(34, 31, 28), scale=1):
    n = len(paths); rows = -(-n // cols); im = Image.new("RGB", (cols * cell, rows * (cell + 12)), bg); d = ImageDraw.Draw(im)
    for i, p in enumerate(paths):
        a = Image.open(p).convert("RGBA"); a = a.resize((int(a.width * scale), int(a.height * scale)), Image.LANCZOS if scale != int(scale) else Image.NEAREST)
        x, y = i % cols * cell, i // cols * (cell + 12); im.paste(a, (x + (cell - a.width) // 2, y + (cell - a.height) // 2), a)
        d.text((x + 3, y + cell - 1), os.path.basename(p)[:-4][:16], fill=(190, 170, 130))
    im.save(out)
