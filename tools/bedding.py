"""Sleeping bags and blankets for tools/art_sleep.py: painted cloth, sewn shells, and the way they fall over somebody.

KINDS: mummy (olive army bag with a hood and a zip), camp (an old rust-red camping bag with a checked lining), blanket (a
striped wool blanket on a straw mat), rags (a patchwork of canvas, leather and fur on a mat: raiders).
A bag is a padded lower half and an upper half that Blender's cloth solver lets fall over the figure; seams, puckers and
the turned-down edge are put on afterwards. Space: metres, x from head (-) to foot (+), y to the left, z up, the hip at 0.
"""
import math
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy import ndimage
from scipy.spatial import cKDTree

L0, L1 = -1.02, 1.05
TW, TH = 1536, 768                                   # a painted cloth: along the bag, across it
KINDS = {
    'mummy': {'w': 0.345, 'foot': 0.230, 'hood': True, 'baffle': 0.150, 'puff': 0.017, 'zip': True, 'pillow': 'sack', 'flap': 0.13},
    'camp': {'w': 0.375, 'foot': 0.290, 'hood': False, 'baffle': 0.230, 'puff': 0.013, 'zip': True, 'pillow': 'roll', 'flap': 0.20},
    'blanket': {'w': 0.360, 'foot': 0.340, 'hood': False, 'baffle': 0.0, 'puff': 0.0, 'zip': False, 'pillow': 'sack', 'flap': 0.15},
    'rags': {'w': 0.370, 'foot': 0.350, 'hood': False, 'baffle': 0.0, 'puff': 0.0, 'zip': False, 'pillow': 'roll', 'flap': 0.12},
}

# ---------------------------------------------------------------- paint
def fbm(rng, h, w, base, octaves=5, gain=0.55):
    """Cloudy noise 0..1, `base` lumps along the shorter side."""
    out = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0; n = base
    for _ in range(octaves):
        gh, gw = max(2, int(n)) + 3, max(2, int(n * w / h)) + 3
        g = rng.random((gh, gw)).astype(np.float32)
        z = ndimage.zoom(g, (h / (gh - 3), w / (gw - 3)), order=1)[:h, :w]
        out += z * amp; tot += amp; amp *= gain; n *= 2
    out /= tot; lo, hi = np.percentile(out, 1), np.percentile(out, 99)
    return np.clip((out - lo) / (hi - lo + 1e-6), 0, 1)
def _mix(a, b, k): return a * (1 - k[..., None]) + np.asarray(b, np.float32) * k[..., None]
def _rgb(h): return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255
def _stitch(im, mask, col, seed=0):
    im[mask] = im[mask] * 0.35 + np.asarray(col, np.float32) * 0.65
def paint_mat(kind):
    """What lies under a blanket: a straw tick with blue stripes, or a raider's hide."""
    rng = np.random.default_rng(21); h, w = TH, TW; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); big, mid, fine = fbm(rng, h, w, 3), fbm(rng, h, w, 16), rng.random((h, w)).astype(np.float32)
    if kind == 'blanket':
        im = _mix(np.broadcast_to(_rgb('#a3957a'), (h, w, 3)).copy(), _rgb('#8c7d61'), big); q = yy % 48
        for a, b in ((4, 10), (14, 17), (20, 23)): im = _mix(im, _rgb('#4a5666'), ((q >= a) & (q < b)).astype(np.float32) * (0.45 + 0.35 * mid))
        im *= (0.94 + 0.12 * (((xx + yy) % 4) < 2))[..., None]; bump = 0.5 * mid + 0.1 * fine
    else:
        hair = ndimage.gaussian_filter1d(rng.random((h, w)).astype(np.float32), 9, axis=1); hair = (hair - hair.min()) / (hair.max() - hair.min())
        im = _mix(np.broadcast_to(_rgb('#4a3826'), (h, w, 3)).copy(), _rgb('#a58a66'), np.clip(hair ** 1.5 * 0.8 + big * 0.35 - 0.1, 0, 1)); bump = hair * 1.2
    st = fbm(rng, h, w, 5); im *= (1.0 - 0.40 * np.clip((st - 0.62) * 4, 0, 1))[..., None]
    v = np.abs(yy / h * 2 - 1); im = _mix(im, _rgb('#46392a'), np.clip((v - 0.80) * 4 + (mid - 0.6), 0, 1) * 0.6)
    return np.clip(im, 0.01, 0.95), bump
def paint(kind, part):
    """(rgb, bump) of a cloth; part: shell (outside), liner or mat. sRGB 0..1, rows across the bag, columns from head to foot."""
    if part == 'mat': return paint_mat(kind)
    K = KINDS[kind]; rng = np.random.default_rng({'mummy': 3, 'camp': 5, 'blanket': 7, 'rags': 11}[kind] + (50 if part == 'liner' else 0))
    h, w = TH, TW; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); ln = L1 - L0
    px = w / ln                                                                             # picture points per metre
    big, mid, fine = fbm(rng, h, w, 3), fbm(rng, h, w, 14), rng.random((h, w)).astype(np.float32)
    bump = np.zeros((h, w), np.float32)
    if kind in ('mummy', 'camp'):
        a, b, seam, thr = {('mummy', 'shell'): ('#5b5e41', '#6f6c4a', '#2e3022', '#8d8764'), ('mummy', 'liner'): ('#8f8061', '#a1916d', '#5a4e38', '#b9aa86'),
                           ('camp', 'shell'): ('#6e4636', '#805944', '#3c261e', '#b08a62'), ('camp', 'liner'): ('#8a7a5c', '#9a8a69', '#4c4232', '#b6a684')}[(kind, part)]
        im = _mix(np.broadcast_to(_rgb(a), (h, w, 3)).copy(), _rgb(b), big * 0.8)
        if kind == 'camp' and part == 'liner':                                              # a checked flannel
            for q, c, k in ((0.085, '#5d2a22', 0.55), (0.085, '#2c3440', 0.40)):
                off = 0.0 if c == '#5d2a22' else 0.045
                sx = (((xx / px + off) % q) < q * 0.36).astype(np.float32); sy = (((yy / px + off) % q) < q * 0.36).astype(np.float32)
                im = _mix(im, _rgb(c), np.clip(sx + sy, 0, 1.6) / 1.6 * k)
        weave = 0.5 + 0.5 * np.sin(xx * 1.9) * np.sin(yy * 1.9)
        im *= (0.93 + 0.10 * weave + 0.06 * (fine - 0.5))[..., None]; bump += weave * 0.10
        s_ = (xx / px) % K['baffle']; d_ = np.minimum(s_, K['baffle'] - s_) * px             # points from the next seam
        im = _mix(im, _rgb(seam), np.exp(-(d_ / 5.0) ** 2) * 0.75)
        im *= (1.0 + 0.10 * np.exp(-((d_ - 18) / 12.0) ** 2))[..., None]                      # the fold beside it catches the light
        _stitch(im, (d_ < 1.6) & ((yy % 9) < 5), _rgb(thr))
        im *= (1.0 - 0.14 * np.clip(1 - np.abs(yy / h * 2 - 1) * 1.15, 0, 1) * 0 - 0.10 * (np.abs(yy / h * 2 - 1) > 0.94))[..., None]
    elif kind == 'blanket':
        im = _mix(np.broadcast_to(_rgb('#75695a'), (h, w, 3)).copy(), _rgb('#8b7e69'), big * 0.8)
        for x0, x1, c in ((0.12, 0.19, '#5b2620'), (0.215, 0.235, '#2b3038'), (1.62, 1.72, '#5b2620'), (1.745, 1.765, '#2b3038'), (1.79, 1.86, '#5b2620')):
            im = _mix(im, _rgb(c), ((xx / px > x0) & (xx / px < x1)).astype(np.float32) * (0.78 + 0.16 * mid))
        fuzz = ndimage.gaussian_filter(fine, 0.8); fuzz = (fuzz - fuzz.mean()) / fuzz.std()
        rib = 0.5 + 0.5 * np.sin((xx + yy) * 1.1)
        im *= (1.0 + 0.055 * fuzz + 0.05 * (rib - 0.5))[..., None]; bump += 0.05 * fuzz + 0.12 * rib
        if part == 'liner': im *= 0.86
    else:                                                                                   # rags: pieces sewn together
        cols = ['#6b6148', '#4d3c2c', '#5a5a4a', '#74593c', '#463a33', '#7a6d55', '#54301f', '#4a4f45']
        im = np.zeros((h, w, 3), np.float32); edge = np.zeros((h, w), bool); wob = (fbm(rng, h, w, 5) - 0.5) * 26
        x = 0; col_i = 0
        while x < w:
            cw = int(rng.integers(150, 330)); y = -int(rng.integers(0, 120))
            while y < h:
                ch = int(rng.integers(150, 330)); m = (xx + wob >= x) & (xx + wob < x + cw) & (yy + wob * 0.8 >= y) & (yy + wob * 0.8 < y + ch)
                c = _rgb(cols[(col_i * 5 + int(rng.integers(0, 3))) % len(cols)]); col_i += 1; kind_ = int(rng.integers(0, 3))
                t = c * (0.86 + 0.28 * mid[m][:, None]) * float(rng.uniform(0.85, 1.12))
                if kind_ == 0: t = t * (0.93 + 0.14 * (((xx[m] + yy[m]) % 6) < 3))[:, None]     # twill
                elif kind_ == 1: t = t * (0.90 + 0.22 * fbm(rng, h, w, 40, 2)[m])[:, None]        # worn leather
                im[m] = t; er = ndimage.binary_erosion(m, iterations=7); edge |= m & ~er
                y += ch
            x += cw
        im = np.where(im.sum(axis=2, keepdims=True) == 0, _rgb('#4d3c2c'), im)
        core = ndimage.binary_erosion(edge, iterations=5); im = _mix(im, _rgb('#1c1712'), ndimage.gaussian_filter(core.astype(np.float32), 1.2) * 0.8)
        st = edge & (((xx * 0.7 + yy * 0.7) % 17) < 4); im = _mix(im, _rgb('#a39573'), ndimage.gaussian_filter(st.astype(np.float32), 0.6) * 0.7)
        bump += ndimage.gaussian_filter(edge.astype(np.float32), 3.0) * 0.8 + 0.1 * fine
        fur = np.clip(1 - np.abs(xx / px - 0.02) / 0.30, 0, 1)                               # a strip of fur at the head end
        if part == 'shell':
            hair = ndimage.gaussian_filter1d(rng.random((h, w)).astype(np.float32), 7, axis=1); hair = (hair - hair.min()) / (hair.max() - hair.min())
            fc = _mix(np.broadcast_to(_rgb('#3a2e24'), (h, w, 3)).copy(), _rgb('#94826a'), hair ** 2 * 1.2 * (0.5 + 0.5 * big))
            k = np.clip((fur - 0.12 + (hair - 0.5) * 0.5) * 5, 0, 1); im = im * (1 - k[..., None]) + fc * k[..., None]; bump += k * hair * 1.4
    # what the years did to it: pale where the sun lay on it, mud from below, stains, a mended place
    im = _mix(im, im.mean(axis=2, keepdims=True) * np.array([1.12, 1.06, 0.92], np.float32) + 0.05, np.clip(big * 1.5 - 0.6, 0, 1) * 0.35)
    v = np.abs(yy / h * 2 - 1); mud = np.clip((v - 0.72) / 0.28 + (mid - 0.55) * 1.1, 0, 1) * np.clip((v - 0.45) * 2, 0, 1)
    im = _mix(im, _rgb('#4a3d2c'), mud * 0.60)
    st = fbm(rng, h, w, 6); im *= (1.0 - 0.34 * np.clip((st - 0.70) * 5, 0, 1))[..., None]
    if part == 'shell' and kind != 'rags':
        for cx, cy, a_, b_, c in {'mummy': ((1.12, 0.36, 0.15, 0.11, '#4b4a37'), (1.66, 0.66, 0.10, 0.13, '#7a6a4c')), 'camp': ((0.95, 0.60, 0.17, 0.12, '#5b5347'),), 'blanket': ((1.05, 0.33, 0.16, 0.13, '#5c5f63'), (1.40, 0.70, 0.12, 0.10, '#6c4a33'))}[kind]:
            X = xx / px - cx; Y = yy / px - cy * h / px; X, Y = X * 0.98 + Y * 0.17, Y * 0.98 - X * 0.17
            d = np.maximum(np.abs(X) - a_ / 2, np.abs(Y) - b_ / 2) * px
            im = np.where((d < 0)[..., None], _rgb(c) * (0.85 + 0.3 * mid[..., None]) * (0.96 + 0.08 * (((xx + yy) % 5) < 2))[..., None], im)
            im = _mix(im, im * 0.45, np.exp(-(np.maximum(d, 0) / 4.0) ** 2) * (d >= 0)); bump += (d < 0) * 0.6
            _stitch(im, (np.abs(d + 6) < 1.7) & ((np.where(np.abs(X) / a_ > np.abs(Y) / b_, yy, xx) % 13) < 7), _rgb('#b5a98a'))
    if K['zip'] and part == 'shell':                                                        # the zip runs down one side and round the foot
        zy = h * 0.085; d = np.abs(yy - zy); im = _mix(im, _rgb('#26231c'), (d < 11).astype(np.float32) * 0.85)
        im = _mix(im, _rgb('#a08f63'), ((d < 4) & ((xx % 6) < 3)).astype(np.float32) * 0.8); bump += (d < 5) * 0.8
    return np.clip(im, 0.01, 0.95), bump

_mats = {}
def material(kind, part):
    k = kind + '_' + part
    if k in _mats: return _mats[k]
    im, bump = paint(kind, part)
    def img(name, a, data):
        t = bpy.data.images.new(name, TW, TH, alpha=False, float_buffer=data)
        if data: t.colorspace_settings.name = 'Non-Color'
        px_ = np.ones((TH, TW, 4), np.float32); px_[..., :3] = a if a.ndim == 3 else a[..., None]
        t.pixels.foreach_set(px_.ravel()); t.pack() if not data else None
        return t
    mt = bpy.data.materials.new(k); mt.use_nodes = True; nt = mt.node_tree; bs = nt.nodes['Principled BSDF']
    bs.inputs['Roughness'].default_value = 0.72 if kind == 'mummy' and part == 'shell' else 0.93
    if 'Specular IOR Level' in bs.inputs: bs.inputs['Specular IOR Level'].default_value = 0.30 if kind == 'mummy' and part == 'shell' else 0.12
    if kind in ('blanket', 'rags') and 'Sheen Weight' in bs.inputs: bs.inputs['Sheen Weight'].default_value = 0.12
    t1 = nt.nodes.new('ShaderNodeTexImage'); t1.image = img(k, im, False); t1.interpolation = 'Cubic'; t1.extension = 'EXTEND'
    t2 = nt.nodes.new('ShaderNodeTexImage'); t2.image = img(k + '_b', bump, True); t2.extension = 'EXTEND'
    bp = nt.nodes.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = 0.5; bp.inputs['Distance'].default_value = 0.004
    nt.links.new(t1.outputs['Color'], bs.inputs['Base Color']); nt.links.new(t2.outputs['Color'], bp.inputs['Height']); nt.links.new(bp.outputs['Normal'], bs.inputs['Normal'])
    _mats[k] = mt
    return mt

# ---------------------------------------------------------------- shapes
def half(kind, x, big=1.0):
    """Half the width of the bag at x (numpy)."""
    K = KINDS[kind]; x = np.asarray(x, np.float64) / big
    t = np.clip((x + 0.15) / (L1 + 0.15), 0, 1); w = K['w'] + (K['foot'] - K['w']) * t ** 1.25
    if K['hood']:
        neck = np.clip((x + 0.62) / 0.30, 0, 1); neck = neck * neck * (3 - 2 * neck); w = w * neck + 0.275 * (1 - neck)      # narrower round the head
    def end(d, r): return np.sqrt(np.clip(1 - (1 - np.clip(d / r, 0, 1)) ** 2, 0, 1))
    rf, rh = {'mummy': (0.17, 0.27), 'camp': (0.10, 0.07), 'blanket': (0.10, 0.09), 'rags': (0.16, 0.15)}[kind]
    k = np.minimum(end(L1 - x, rf), 1); q = np.minimum(end(x - L0, rh), 1)
    if kind == 'rags':                                                                       # a hide: legs, a waist, a frayed edge
        w = w + 0.055 * np.exp(-((x - 0.62) / 0.14) ** 2) + 0.050 * np.exp(-((x + 0.60) / 0.13) ** 2) - 0.045 * np.exp(-((x - 0.02) / 0.30) ** 2) + 0.020 * np.sin(x * 23.0) * np.sin(x * 9.1 + 1.0)
    return np.maximum(0.004, w - rf * (1 - k) - rh * (1 - q)) * big

def grid(name, P, mats, uv=None, two=None):
    """A sheet from P (n x m x 3); uv the same (n x m x 2); two: faces (n-1 x m-1) that show the second material."""
    n, m = P.shape[:2]; idx = np.arange(n * m).reshape(n, m)
    f = np.stack([idx[:-1, :-1], idx[1:, :-1], idx[1:, 1:], idx[:-1, 1:]], axis=-1).reshape(-1, 4)
    me = bpy.data.meshes.new(name); me.from_pydata(P.reshape(-1, 3).tolist(), [], f.tolist())
    for mt in mats: me.materials.append(mt)
    me.polygons.foreach_set('use_smooth', np.ones(len(f), bool))
    if two is not None: me.polygons.foreach_set('material_index', two.reshape(-1).astype(np.int32))
    if uv is not None:
        l = me.uv_layers.new(name='uv'); l.data.foreach_set('uv', uv.reshape(-1, 2)[f.reshape(-1)].astype(np.float32).ravel())
    me.update()
    return bpy.data.objects.new(name, me)
def uv_of(x, v, big): return np.stack([np.clip((x / big - L0) / (L1 - L0), 0.002, 0.998), np.clip(v * 0.5 + 0.5, 0.004, 0.996)], axis=-1)
_N = np.random.default_rng(9).random((64, 64))
def noise(x, y, f):
    """Smooth noise -0.5..0.5, f lumps a metre."""
    x = (np.asarray(x) + 8) * f; y = (np.asarray(y) + 8) * f; i = np.floor(x).astype(int); j = np.floor(y).astype(int); a = x - i; b = y - j
    a = a * a * (3 - 2 * a); b = b * b * (3 - 2 * b); g = lambda p, q: _N[p % 64, q % 64]
    return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b - 0.5
def quilt(kind, x, big):
    """0 on a seam, 1 between two."""
    b = KINDS[kind]['baffle']
    if b <= 0: return np.zeros_like(np.asarray(x, float))
    return np.abs(np.sin(np.pi * (np.asarray(x) / big - L0) / b)) ** 0.55
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def lower(kind, big=1.0, x_to=None):
    """The padded half on the ground; the inside shows, with a hood round the head end if it has one. x_to: rolled out up to there."""
    K = KINDS[kind]; n, m = 150, 61; t = np.linspace(0, 1, n); xe = L1 if x_to is None else x_to / big
    x = L0 + (xe - L0) * (0.5 - 0.5 * np.cos(np.pi * t) if x_to is None else (1 - np.cos(np.pi * t / 2)) * 0.35 + t * 0.65)
    v = np.linspace(-1, 1, m); v = np.sign(v) * np.abs(v) ** 0.75; X, V = np.meshgrid(x * big, v, indexing='ij')
    W = half(kind, X, big); Y = W * V
    # the distance to the outline
    xs = np.linspace(L0, L1, 500) * big; ws = half(kind, xs, big); ring = np.concatenate([np.stack([xs, ws], 1), np.stack([xs, -ws], 1), np.stack([np.full(60, L0 * big), np.linspace(-1, 1, 60) * ws[0]], 1), np.stack([np.full(60, L1 * big), np.linspace(-1, 1, 60) * ws[-1]], 1)])
    d = cKDTree(ring).query(np.stack([X, Y], -1).reshape(-1, 2))[0].reshape(X.shape); d = np.maximum(0, d - 0.003); d[:, 0] = d[:, -1] = d[-1] = d[0] = 0.0
    thick = {'mummy': 0.050, 'camp': 0.045, 'blanket': 0.062, 'rags': 0.034}[kind] * big
    z = thick * np.sqrt(np.clip(1 - (1 - np.clip(d / 0.035, 0, 1)) ** 2, 0, 1)) + K['puff'] * big * (quilt(kind, X, big) - 0.4) * smooth(0, 0.05, d) + (0.020 if kind == 'blanket' else 0.012) * noise(X, Y, 7) * smooth(0, 0.03, d)
    if K['hood']:
        hd = 1 - smooth(-0.60, -0.40, X / big); h_ = np.sqrt(np.clip(1 - (1 - np.clip(d / 0.045, 0, 1)) ** 2, 0, 1)) * (1 - 0.9 * smooth(0.055, 0.135, d))
        z = np.maximum(z, 0.115 * big * h_ * hd * (1 + 0.35 * noise(X, Y, 9)) + z * (1 - h_ * hd))
    P = np.stack([X, Y * (1 + 0.02 * noise(X, Y, 3)), 0.004 + z], -1)
    rim = smooth(0.052, 0.040, d) if K['hood'] else smooth(0.026, 0.018, d)
    mid = (rim[:-1, :-1] + rim[1:, 1:] + rim[1:, :-1] + rim[:-1, 1:]) / 4 < 0.5
    if kind in ('blanket', 'rags'): return grid('lower', P, [material(kind, 'mat')], uv_of(X, V, big))
    return grid('lower', P, [material(kind, 'shell'), material(kind, 'liner')], uv_of(X, V, big), mid)

def pillow(kind, big=1.0, top=0.115):
    """A stuffed sack, or a rolled-up jacket."""
    K = KINDS[kind]; cx = -0.735 * big
    if K['pillow'] == 'sack':
        u, v = np.meshgrid(np.linspace(0, 2 * np.pi, 49), np.linspace(-np.pi / 2, np.pi / 2, 27), indexing='ij')
        sg = lambda q, e: np.sign(q) * np.abs(q) ** e
        x = 0.125 * sg(np.cos(v), 0.6) * sg(np.cos(u), 0.7); y = 0.20 * sg(np.sin(v), 0.8); z = 0.060 * sg(np.cos(v), 0.65) * sg(np.sin(u), 0.9)
        w = 1 + 0.12 * noise(x + z, y, 11)
        dent = 0.030 * np.exp(-(y / 0.10) ** 2 - (x / 0.10) ** 2) * (z > 0)
        P = np.stack([cx + x * w, y * w, top - 0.030 + z * w * 1.15 - dent], -1)
        return grid('pillow', P, [material('blanket' if kind != 'blanket' else 'camp', 'liner')], np.stack([0.4 + u / 12, 0.5 + v / 6], -1))
    turns = 2.4; a, y = np.meshgrid(np.linspace(0, turns * 2 * np.pi, 170), np.linspace(-1, 1, 25), indexing='ij')
    r = 0.030 + 0.045 * a / a.max(); r = r * (1 + 0.10 * noise(y * 0.5, a * 0.1, 8)) * (1 - 0.10 * y * y); yy = y * 0.21 * (1 + 0.03 * noise(a, y, 2))
    P = np.stack([cx + np.cos(a) * r * 1.25, yy, top - 0.030 + np.sin(a) * r * 0.80], -1)
    return grid('pillow', P, [material('rags' if kind == 'camp' else 'mummy', 'liner' if kind == 'camp' else 'shell')], np.stack([0.25 + a / 40, 0.5 + y * 0.3], -1))

# ---------------------------------------------------------------- the fall of the cloth
def _collider(name, V, F, thick=0.012):
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.modifiers.new('c', 'COLLISION'); o.collision.thickness_outer = thick; o.collision.thickness_inner = 0.05; o.collision.cloth_friction = 12.0
    return o
def _solid(V, F, size=0.016, reach=None):
    """One closed skin round a figure of many pieces (what lies far from the cloth is left away)."""
    me = bpy.data.meshes.new('skin'); me.from_pydata(V.tolist(), [], F.tolist()); o = bpy.data.objects.new('skin', me); bpy.context.scene.collection.objects.link(o)
    r = o.modifiers.new('r', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = size
    s = o.modifiers.new('s', 'SMOOTH'); s.iterations = 4; s.factor = 0.5
    bpy.context.view_layer.update(); ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m2 = ev.to_mesh()
    P = np.empty(len(m2.vertices) * 3, np.float32); m2.vertices.foreach_get('co', P); P = P.reshape(-1, 3).astype(np.float64)
    m2.calc_loop_triangles(); T = np.empty(len(m2.loop_triangles) * 3, np.int32); m2.loop_triangles.foreach_get('vertices', T); T = T.reshape(-1, 3)
    ev.to_mesh_clear(); bpy.data.objects.remove(o, do_unlink=True)
    return P, T

HEM = 0.09                                           # so far a blanket reaches beyond the feet
def fall(kind, V, F, edge, big=1.0, frames=50, slant=0.0, top=0.40, bed=False):
    """The upper half, fallen over the body (V, F in the bag's space), from the foot end up to x = edge. Returns (P, X, V).
    bed: over somebody on a mattress whose sides drop 40 cm to the floor."""
    K = KINDS[kind]; sc = bpy.context.scene; free = kind in ('blanket', 'rags')
    hem = HEM if not bed else -0.19                       # in a bed it ends before the footboard
    keep = (V[:, 0] > edge - 0.25)
    F = F[keep[F].all(axis=1)]; used = np.unique(F); mp = np.zeros(len(V), int); mp[used] = np.arange(len(used)); B, T = _solid(V[used], mp[F])
    B[:, 2] = np.maximum(B[:, 2], 0.0)
    if bed:
        hw, z0 = 0.43, -0.40; bx = np.array([[a, b, c] for a in (-1.05, 1.02) for b in (-hw, hw) for c in (z0, 0.0)]); q = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        lv, lf = bx, np.array(q)
    if not bed: low = lower(kind, big); lv = np.empty(len(low.data.vertices) * 3, np.float32); low.data.vertices.foreach_get('co', lv); lv = lv.reshape(-1, 3).astype(np.float64); lf = np.array([p.vertices[:] for p in low.data.polygons]); bpy.data.objects.remove(low, do_unlink=True)
    cols = [_collider('body', B, T), _collider('pad', lv, np.concatenate([lf[:, :3], lf[:, [0, 2, 3]]]), 0.008), _collider('floor', np.array([[-3, -3, -0.4 * bed], [3, -3, -0.4 * bed], [3, 3, -0.4 * bed], [-3, 3, -0.4 * bed]]), np.array([[0, 1, 2], [0, 2, 3]]), 0.006)]
    dx = 0.0165 * big; n = int(((L1 + (hem if free else 0)) * big - edge) / dx) + 1; x = np.linspace(edge, (L1 + (hem if free else -0.004)) * big, n)
    m = int(1.25 * 2 * K['w'] * big / dx) | 1; v = np.linspace(-1, 1, m); X, U = np.meshgrid(x, v, indexing='ij')
    # how high the body is along x: the cloth starts as a tunnel over it
    hi = np.array([B[(np.abs(B[:, 0] - a) < 0.05)][:, 2].max(initial=0.05) for a in x]); hi = ndimage.maximum_filter1d(hi, 7); hi = np.minimum(ndimage.gaussian_filter1d(hi, 3), top) + 0.055
    if free:                                                       # a blanket is a flat sheet that drops from above and hangs over
        # (narrower towards the feet, where it is tucked in, with worn round corners and an edge that is not straight)
        wd = (K['w'] + (0.27 if not bed else 0.30)) * big * (1 - (0.30 if not bed else 0.0) * smooth(0.15, 1.0, X / big)) * (1 + 0.09 * noise(X, np.sign(U), 4))
        P0 = np.stack([X, U * wd, np.broadcast_to(hi.max() + 0.02 + 0.0 * X, X.shape) + 0.012 * noise(X, U, 5)], -1)
        rc = 0.20 * big; xe = x[-1]; a = np.clip((np.abs(P0[..., 1]) - (wd - rc)) / rc, 0, 1); b = np.clip((X - (xe - rc)) / rc, 0, 1)
        P0[..., 1] -= np.sign(U) * rc * (a - a * np.sqrt(1 - b * b / 2)); P0[..., 0] -= rc * (b - b * np.sqrt(1 - a * a / 2))
        P0[..., 0] += 0.045 * noise(U, X * 0.2, 3) * smooth(0.2, 1.0, X / big) + 0.03 * noise(U, X * 0.2, 3) + slant * U
    else:
        W = half(kind, X, big) * 0.985; a = (1 - (U * 0.5 + 0.5)) * np.pi
        z_ = (hi * np.sqrt(np.clip(1 - (1 - np.clip((x[-1] - x) / 0.11, 0, 1)) ** 2, 0, 1)))[:, None]
        P0 = np.stack([X + slant * U, W * np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.8, 0.034 * big + z_ * np.sin(a) ** 0.75 * (1 + 0.05 * noise(X, U, 6))], -1)
    o = grid('cloth', P0, []); sc.collection.objects.link(o)
    c = o.modifiers.new('cloth', 'CLOTH'); s = c.settings; s.quality = 7; s.mass = 0.35; s.air_damping = 2.0
    stiff = {'mummy': (9, 1.6), 'camp': (12, 3.0), 'blanket': (12, 0.6), 'rags': (14, 2.2)}[kind]
    s.tension_stiffness = s.compression_stiffness = stiff[0]; s.shear_stiffness = 4; s.bending_stiffness = stiff[1]; s.tension_damping = s.compression_damping = 6; s.bending_damping = 0.8
    c.collision_settings.collision_quality = 3; c.collision_settings.distance_min = 0.006; c.collision_settings.use_self_collision = True; c.collision_settings.self_distance_min = 0.006
    if not free:
        g = o.vertex_groups.new(name='pin'); pin = np.zeros((n, m), bool); pin[:, 0] = pin[:, -1] = True; pin[-1, :] = True
        g.add(np.flatnonzero(pin.ravel()).tolist(), 1.0, 'REPLACE'); s.vertex_group_mass = 'pin'
        if K['puff'] > 0: s.use_pressure = True; s.uniform_pressure_force = 0.12 if kind == 'mummy' else 0.05
    c.point_cache.frame_start = 1; c.point_cache.frame_end = frames + 5
    f0 = sc.frame_current
    for f in range(1, frames + 1): sc.frame_set(f)
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = ev.to_mesh(); P = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', P); P = P.reshape(n, m, 3).astype(np.float64); ev.to_mesh_clear()
    for q in [o] + cols: bpy.data.objects.remove(q, do_unlink=True)
    sc.frame_set(f0)
    return P, X, U

def _fine(A, k=2):
    return np.stack([_fine2(A[..., i], k) for i in range(A.shape[-1])], -1) if A.ndim == 3 else _fine2(A, k)
def _fine2(a, k):
    n, m = a.shape; i = np.linspace(0, n - 1, (n - 1) * k + 1); j = np.linspace(0, m - 1, (m - 1) * k + 1)
    return ndimage.map_coordinates(a, np.meshgrid(i, j, indexing='ij'), order=3, mode='nearest')
def normals(P):
    a = np.gradient(P, axis=0); b = np.gradient(P, axis=1); n = np.cross(a, b); return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)

def upper(kind, sim, big=1.0, breath=0.0, bed=False):
    """The sewn cloth from what fall() returned: baffles, puckered seams, breathing, and its head end turned down. Objects."""
    K = KINDS[kind]; P, X, U = sim; P = ndimage.gaussian_filter(P, (0.7, 0.7, 0), mode='nearest'); P, X, U = _fine(P), _fine(X), _fine(U)
    N = normals(P); N *= np.where(N[..., 2:3].mean() < 0, -1, 1)
    side = smooth(1.0, 0.90, np.abs(U)); q = quilt(kind, X, big)
    puck = np.sin(U * 95 + 9 * noise(X, U, 3)) * np.exp(-(q / 0.35) ** 2) if K['baffle'] else 0.0
    d = K['puff'] * big * (q - 0.35) * side + 0.0022 * puck * side + 0.004 * noise(X, U * 0.4, 22) * side
    d = d + breath * np.exp(-((X / big + 0.22) / 0.20) ** 2 - (U / 0.55) ** 2)
    P = P + N * d[..., None]; P[..., 2] = np.maximum(P[..., 2], 0.012 if not bed else -0.39)
    if kind in ('blanket', 'rags'): UV = lambda x, u: uv_of(L0 * big + (x - X[0, 0]) * (L1 - L0) * big / (X[-1, 0] - X[0, 0]), u, big)      # the whole blanket lies on it, not only the part the bag would show
    else: UV = lambda x, u: uv_of(x, u, big)
    out = [grid('upper', P, [material(kind, 'shell')], UV(X, U))]
    # its edge is turned down: from the edge back over the cloth, the lining outside, a soft roll where it bends
    fl = K['flap'] * big; r = (0.016 if K['puff'] else 0.010) * big
    n = P.shape[0]; ds = np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1), axis=0)])
    k = 26; rows = []; cols = np.arange(P.shape[1]); fz = fl * (0.86 + 0.5 * noise(U[0] * 0.5, 0 * U[0], 5))
    N2 = ndimage.gaussian_filter(N, (3, 3, 0), mode='nearest'); T0 = P[4] - P[0]; T0 /= np.linalg.norm(T0, axis=-1, keepdims=True) + 1e-9
    for i in range(k):
        t = i / (k - 1)
        if t < 0.28:                                               # round the bend
            a = (t / 0.28) * math.pi - math.pi / 2; rows.append(P[0] + N2[0] * (r * (1 + math.sin(a))) - T0 * (r * math.cos(a)) * 1.1)
        else:
            s = (t - 0.28) / 0.72 * fz; idx = np.array([np.interp(s[c], ds[:, c], np.arange(n)) for c in cols])
            co = [idx, cols]; base = np.stack([ndimage.map_coordinates(P[..., e], co, order=1) for e in range(3)], -1); nn = np.stack([ndimage.map_coordinates(N2[..., e], co, order=1) for e in range(3)], -1)
            lift = 2 * r * (1 - 0.72 * ((t - 0.28) / 0.72) ** 3) + 0.006 * noise(U[0] * 0.6, np.full_like(U[0], t), 9)
            if i == k - 1: lift = lift * 0.25
            rows.append(base + nn * np.asarray(lift)[..., None])
    Q = np.stack(rows); Q[..., 2] = np.maximum(Q[..., 2], 0.014 if not bed else -0.39); XX = X[0][None] + np.linspace(0, fl, k)[:, None]; two = np.ones((k - 1, Q.shape[1] - 1), bool)
    # (inside round the bend belongs to the lining as well)
    out.append(grid('flap', Q, [material(kind, 'shell'), material(kind, 'liner')], UV(XX, U[:1].repeat(k, 0)), two))
    return out

def rolled(kind, p, big=1.0):
    """The bag without anybody, p of it rolled out (0 tied up, below 1): what lies flat and the roll at its far end. Objects."""
    K = KINDS[kind]; ln = (L1 - L0) * big; x1 = L0 * big + 0.24 * big + (ln - 0.24 * big) * p; out = []
    if p > 0.02: out.append(lower(kind, big, x1))
    turns = math.sqrt(max(0.05, 1 - p)); r = (0.050 + 0.105 * turns) * big; n = 170; cx = x1 + r * 0.45
    w = float(half(kind, np.array([min(max(x1, L0 * big + 0.3), L1 * big - 0.16)]), big)[0]) * 0.97 if p > 0.02 else K['w'] * 0.90 * big
    u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(-1, 1, 33), indexing='ij'); a = u * 2 * np.pi * (1.0 + 2.4 * turns); rr = r * (0.30 + 0.70 * u); y = v * w
    f = 1 + 0.07 * noise(a * 0.3, y, 4) + 0.05 * noise(y * 3, a * 0.2, 5) - 0.10 * np.maximum(0, np.abs(v) - 0.75)
    f *= 1 - (0.16 * (np.exp(-((v - 0.5) / 0.09) ** 2) + np.exp(-((v + 0.5) / 0.09) ** 2)) if p < 0.02 else 0.0)                    # the straps cut into it
    P = np.stack([cx - np.sin(a - np.pi) * rr * f, y * (1 + 0.02 * np.sin(a)), r + 0.004 + np.cos(a - np.pi) * rr * f * -1], -1); P[..., 2] = np.maximum(P[..., 2], 0.006)
    out.append(grid('roll', P, [material(kind, 'liner'), material(kind, 'shell')], uv_of(L0 * big + ln * (0.2 + 0.75 * (a % 6.0) / 6.0), v, big), np.broadcast_to((u[:-1, :-1] > 1 - 1.02 / (1.0 + 2.4 * turns)), (n - 1, 32))))
    if p < 0.02:
        for sy in (-0.5, 0.5):
            t, q = np.meshgrid(np.linspace(0, 2 * np.pi, 60), np.linspace(-1, 1, 3), indexing='ij'); rs = r * 0.90
            out.append(grid('strap', np.stack([cx + np.cos(t) * rs, np.full_like(t, sy * w) + 0.017 * q, r + 0.004 + np.sin(t) * rs], -1), [material('rags', 'mat')], np.stack([0.1 + t / 60, 0.5 + q * 0.02], -1)))
    return out
