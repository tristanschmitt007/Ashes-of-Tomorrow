"""Shared numpy texture toolkit (periodic noise, worley, lighting) for floors and walls."""
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates


def rng(seed):
    return np.random.default_rng(seed)


def fnoise(h, w, seed, beta=1.8, lo=1.0, hi=1e9, ax=1.0, ay=1.0, per_m=None):
    """Periodic spectral noise, normalised to 0 mean / 1 std. lo..hi = band in cycles per image width.
    ax/ay > 1 stretch the features along that axis."""
    r = rng(seed)
    f = np.fft.rfft2(r.standard_normal((h, w)))
    ky = np.fft.fftfreq(h)[:, None] * w * ay
    kx = np.fft.rfftfreq(w)[None, :] * w * ax
    k = np.sqrt(kx * kx + ky * ky)
    k[0, 0] = 1e9
    a = k ** (-beta / 1.0) * (k >= lo) * np.exp(-(k / hi) ** 2)
    n = np.fft.irfft2(f * a, s=(h, w))
    n -= n.mean()
    return n / (n.std() + 1e-9)


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def worley(h, w, n, seed, pts=None, aniso=(1, 1), warp=None):
    """Periodic voronoi. returns F1, F2 (pixels), cell id."""
    r = rng(seed)
    if pts is None:
        # best-candidate-ish: jittered
        g = int(np.ceil(np.sqrt(n * w / h)))
        gy = max(1, int(round(n / g)))
        jx, jy = np.meshgrid(np.arange(g), np.arange(gy))
        pts = np.stack([(jx.ravel() + .5 + r.uniform(-.42, .42, g * gy)) / g * w,
                        (jy.ravel() + .5 + r.uniform(-.42, .42, g * gy)) / gy * h], 1)
    pts = np.mod(pts, [w, h])
    t = cKDTree(pts, boxsize=[w, h])
    yy, xx = np.mgrid[0:h, 0:w].astype(float)
    if warp is not None:
        xx = xx + warp[0]
        yy = yy + warp[1]
    q = np.stack([np.mod(xx, w).ravel(), np.mod(yy, h).ravel()], 1)
    d, i = t.query(q, k=2)
    return d[:, 0].reshape(h, w), d[:, 1].reshape(h, w), i[:, 0].reshape(h, w)


def blur(a, s):
    return gaussian_filter(a, s, mode='wrap')


def cracks(h, w, seed, n=14, width=1.5, warp=9, keep=.55):
    """Periodic organic crack mask 0..1."""
    wx = fnoise(h, w, seed + 1, 1.6, 3) * warp
    wy = fnoise(h, w, seed + 2, 1.6, 3) * warp
    f1, f2, _ = worley(h, w, n, seed, warp=(wx, wy))
    e = f2 - f1
    wv = width * np.clip(.7 + .5 * fnoise(h, w, seed + 3, 1.5, 6), .15, 2)
    c = 1 - smooth(e, wv * .4, wv * 1.6)
    k = smooth(fnoise(h, w, seed + 4, 2.2, 1, 12), .6 - keep * 1.6, .6 - keep * 1.6 + .5)
    return c * k


def shade(height, strength=1.0, L=(-.55, .55, .63)):
    """Lambert shading term around 1.0 from a height map (px units)."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * .5 * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * .5 * strength
    nz = 1 / np.sqrt(gx * gx + gy * gy + 1)
    d = (-gx * L[0] - gy * L[1] + L[2]) * nz
    return np.clip(d, 0, None) / L[2]


def col(*c):
    return np.array(c, float) / 255.0


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


def ramp(t, stops):
    """stops: [(pos, (r,g,b)0-255)]"""
    p = [s[0] for s in stops]
    return np.stack([np.interp(t, p, [s[1][i] / 255 for s in stops]) for i in range(3)], -1)
