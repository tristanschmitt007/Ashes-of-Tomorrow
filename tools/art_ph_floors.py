#!/usr/bin/env python3
"""Ground textures from photo-scanned materials.

Sources: Poly Haven textures (https://polyhaven.com, licence CC0), fetched at 1K from the Hugging Face mirror
"hanshuo123i/polyhaven-textures-1k" (diffuse, OpenGL normal, displacement, ambient occlusion). Each floor of the game
is one 8 m x 8 m tile that repeats (MapView draws it with UV = tile / 8):

  assets/floors/<id>.webp      2048 px colour, lit with the same sun as the props (tools/art_tripo_props.py)
  assets/floors_h/<id>.webp     512 px height, used by shaders/floor.gdshader to let one ground grow into the next

How a tile is made:
  "stoch"  natural ground: the scan (a few metres wide) is laid out by lattice synthesis. Every lattice point shows the
           scan at its own random offset; the three nearest points are blended with sharpened, height-aware weights, so
           the seams run along stones and tufts and the 8 m tile does not repeat the scan.
  "tile"   built ground (setts, tiles, boards, plates): the scan repeats on its own grid, with large soft stains on top.
  "blend"  two of the above mixed by a noise mask and their heights (asphalt with grass in the cracks).
The colour is then moved most of the way to the mean of the old texture (tools/ph_floors_ref.json), so that biomes,
props and the colour grade keep their balance.

Usage:  art_ph_floors.py [--only id,id] [--src DIR] [--out DIR] [--px 2048] [--preview FILE]
"""
import argparse, json, math, os, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIRROR = "https://huggingface.co/datasets/hanshuo123i/polyhaven-textures-1k/resolve/main/%s/%s_%s_1k.%s"
LIGHT = np.array([-0.64, 0.27, 0.72], dtype=np.float32)          # to the sun, in map axes (x, y, up)
FILL = np.array([0.85, 0.45, 0.35], dtype=np.float32)
FILL /= np.linalg.norm(FILL)

# id: (source, metres the scan covers, mode, relief in metres, how far the colour moves to the old mean, extra)
FLOORS = {
    "dirt":              ("brown_mud_dry", 2.0, "stoch", 0.030, 0.55, {}),
    "ash":               ("rock_ground", 2.7, "stoch", 0.035, 0.75, {"sat": 0.45}),
    "asphalt":           ("road_damaged", 4.0, "stoch", 0.014, 0.85, {"sat": 0.45, "cracks": 0.9, "gain": 1.12}),
    "asphalt_overgrown": ("road_damaged", 4.0, "blend", 0.014, 0.6, {"b": "leafy_grass", "bm": 2.0, "cover": 0.36, "amode": "stoch", "asat": 0.4, "cracks": 1.0}),
    "carpet_red":        ("dirty_carpet", 2.0, "tile", 0.004, 0.9, {}),
    "cobble":            ("cobblestone_floor_07", 2.0, "tile", 0.045, 0.55, {"punch": 1.3}),
    "concrete":          ("ground_grey", 4.0, "stoch", 0.006, 0.75, {}),
    "concrete_cracked":  ("cracked_concrete", 4.0, "tile", 0.012, 0.7, {}),
    "farmland":          ("farm_soil", 2.0, "stoch", 0.040, 0.55, {}),
    "forest_floor":      ("forest_ground_04", 2.0, "blend", 0.035, 0.45, {"b": "forrest_ground_01", "bm": 2.0, "cover": 0.38, "amode": "stoch"}),
    "grass_dry":         ("sparse_grass", 2.0, "stoch", 0.045, 0.5, {}),
    "grass_lush":        ("leafy_grass", 2.0, "stoch", 0.045, 0.6, {"seed": 11}),
    "meadow":            ("forrest_ground_01", 2.0, "stoch", 0.040, 0.55, {}),
    "orchard_grass":     ("leafy_grass", 2.0, "stoch", 0.045, 0.6, {"seed": 23}),
    "moss":              ("rocky_terrain_02", 2.7, "stoch", 0.040, 0.5, {}),
    "heather_ground":    ("flower_scattered_dirt", 2.0, "stoch", 0.025, 0.5, {}),
    "gravel":            ("gray_rocks", 1.4, "stoch", 0.040, 0.65, {}),
    "leaf_litter":       ("dry_decay_leaves", 2.0, "stoch", 0.025, 0.5, {}),
    "metal_grate":       ("metal_grate_rusty", 1.0, "tile", 0.006, 0.8, {"sat": 0.5}),
    "metal_plate":       ("metal_plate_02", 2.0, "tile", 0.004, 0.75, {"sat": 0.6}),
    "mud":               ("brown_mud_03", 2.0, "stoch", 0.060, 0.55, {}),
    "rock":              ("rock_pitted_mossy", 2.7, "stoch", 0.040, 0.8, {"sat": 0.45}),
    "alpine_rock":       ("mossy_rock", 2.7, "stoch", 0.045, 0.6, {"sat": 0.7}),
    "rubble":            ("rubble", 2.0, "stoch", 0.060, 0.7, {}),
    "salt_flat":         ("mud_cracked_dry_03", 4.0, "tile", 0.020, 0.8, {"sat": 0.5}),
    "sand":              ("sand_01", 4.0, "stoch", 0.030, 0.5, {}),
    "sand_wet":          ("damp_sand", 2.7, "stoch", 0.015, 0.6, {}),
    "snow":              ("snow_02", 4.0, "stoch", 0.040, 0.6, {}),
    "swamp_mud":         ("mud_forest", 2.0, "stoch", 0.040, 0.6, {}),
    "tiles_clinic":      ("floor_tiles_06", 2.0, "tile", 0.003, 0.75, {"sat": 0.5}),
    "tiles_dark":        ("large_grey_tiles", 2.0, "tile", 0.005, 0.8, {}),
    "wood_planks":       ("old_wood_floor", 2.0, "tile", 0.006, 0.6, {}),
}

# ---------------------------------------------------------------- loading
def fetch(src_dir, name, kind):
    for ext in (("png", "jpg") if kind == "disp" else ("jpg", "png")):
        p = os.path.join(src_dir, "%s_%s.%s" % (name, kind, ext))
        if os.path.exists(p) and os.path.getsize(p) > 1000: return p
    import requests
    for ext in (("png", "jpg") if kind == "disp" else ("jpg", "png")):
        try:
            r = requests.get(MIRROR % (name, name, kind, ext), timeout=120)
        except Exception:
            continue
        if r.status_code == 200 and len(r.content) > 1000:
            p = os.path.join(src_dir, "%s_%s.%s" % (name, kind, ext))
            with open(p, "wb") as f: f.write(r.content)
            return p
    return None

def load_scan(src_dir, name, px):
    """Returns diffuse (linear-ish 0..1 RGB), normal (map axes), height 0..1, ao 0..1, all px x px."""
    out = {}
    for kind in ("diff", "nor_gl", "disp", "ao"):
        p = fetch(src_dir, name, kind)
        if p is None:
            if kind in ("diff", "nor_gl"): raise SystemExit("missing %s of %s" % (kind, name))
            out[kind] = None
            continue
        im = Image.open(p)
        if kind == "disp":
            a = np.asarray(im).astype(np.float32)
            if a.ndim == 3: a = a[..., 0]
            a = (a - a.min()) / max(1e-6, float(a.max() - a.min()))
            im2 = Image.fromarray((a * 65535).astype(np.uint16)).resize((px, px), Image.LANCZOS)
            out[kind] = np.asarray(im2).astype(np.float32) / 65535.0
        elif kind == "ao":
            out[kind] = np.asarray(im.convert("L").resize((px, px), Image.LANCZOS)).astype(np.float32) / 255.0
        else:
            out[kind] = np.asarray(im.convert("RGB").resize((px, px), Image.LANCZOS)).astype(np.float32) / 255.0
    n = out["nor_gl"] * 2.0 - 1.0
    n[..., 1] *= -1.0                                  # OpenGL green points up the picture; map y runs down it
    n /= np.maximum(1e-6, np.linalg.norm(n, axis=2, keepdims=True))
    h = out["disp"]
    if h is None: h = out["diff"].mean(axis=2)
    lo, hi = np.percentile(h, 1), np.percentile(h, 99)
    h = np.clip((h - lo) / max(1e-6, hi - lo), 0.0, 1.0)
    ao = out["ao"] if out["ao"] is not None else np.ones_like(h)
    return out["diff"], n.astype(np.float32), h.astype(np.float32), ao

# ---------------------------------------------------------------- periodic noise
def pnoise(px, rng, octaves=((1, 1.0), (2, 0.6), (3, 0.4), (5, 0.25))):
    """Smooth noise 0..1 that repeats exactly over the picture."""
    y, x = np.mgrid[0:px, 0:px].astype(np.float32) / px
    v = np.zeros((px, px), dtype=np.float32)
    for f, amp in octaves:
        for _ in range(3):
            fx, fy = rng.integers(-f, f + 1), rng.integers(-f, f + 1)
            if fx == 0 and fy == 0: fx = f
            v += amp * np.cos(2 * math.pi * (fx * x + fy * y) + rng.uniform(0, 2 * math.pi))
    v = (v - v.min()) / (v.max() - v.min())
    return v

# ---------------------------------------------------------------- laying out
def lay_tile(maps, px, reps):
    return [np.tile(m, (reps, reps) + (1,) * (m.ndim - 2)) for m in maps]

def lay_stoch(maps, px, cell_px, rng):
    diff, nor, h, ao = maps
    s = diff.shape[0]
    n = max(3, int(round(px / cell_px)))
    c = px / n
    yy, xx = np.mgrid[0:px, 0:px].astype(np.float32)
    warp = 0.38 * c
    gx = (xx + (pnoise(px, rng) - 0.5) * 2 * warp) / c
    gy = (yy + (pnoise(px, rng) - 0.5) * 2 * warp) / c
    i = np.floor(gx).astype(np.int32); j = np.floor(gy).astype(np.int32)
    fx = gx - i; fy = gy - j
    lower = (fx + fy) < 1.0
    vi = [np.where(lower, i, i + 1), np.where(lower, i + 1, i), np.where(lower, i, i + 1)]
    vj = [np.where(lower, j, j + 1), np.where(lower, j, j + 1), np.where(lower, j + 1, j)]
    wb = [np.where(lower, 1 - fx - fy, fx + fy - 1), np.where(lower, fx, 1 - fx), np.where(lower, fy, 1 - fy)]
    ox = rng.integers(0, s, size=(n, n)); oy = rng.integers(0, s, size=(n, n))
    xi = xx.astype(np.int32); yi = yy.astype(np.int32)
    acc = [np.zeros((px, px) + m.shape[2:], dtype=np.float32) for m in maps]
    wsum = np.zeros((px, px), dtype=np.float32)
    for k in range(3):
        a = np.mod(vi[k], n); b = np.mod(vj[k], n)
        sx = np.mod(xi + ox[b, a], s); sy = np.mod(yi + oy[b, a], s)
        hk = h[sy, sx]
        w = np.power(np.clip(wb[k], 0.0, 1.0), 2.2) * np.power(0.12 + hk, 3.0) + 1e-6
        wsum += w
        for q, m in enumerate(maps):
            sm = m[sy, sx]
            acc[q] += sm * (w[..., None] if sm.ndim == 3 else w)
    out = []
    for q, m in enumerate(acc):
        out.append(m / (wsum[..., None] if m.ndim == 3 else wsum))
    out[1] /= np.maximum(1e-6, np.linalg.norm(out[1], axis=2, keepdims=True))
    return out

# ---------------------------------------------------------------- light
def shade(diff, nor, h, ao, relief_px):
    lam = np.clip((nor * LIGHT).sum(axis=2), 0.0, None) / LIGHT[2]
    fill = np.clip((nor * FILL).sum(axis=2), 0.0, None) / FILL[2]
    # cast shadows: march towards the sun over the height field
    d = LIGHT[:2] / np.linalg.norm(LIGHT[:2])
    rise = LIGHT[2] / np.linalg.norm(LIGHT[:2])              # height gained per pixel walked towards the sun
    sh = np.zeros_like(h)
    hp = h * relief_px
    steps = int(min(28, max(6, relief_px * 1.6)))
    for k in range(1, steps + 1):
        dx = int(round(d[0] * k * 1.5)); dy = int(round(d[1] * k * 1.5))
        if dx == 0 and dy == 0: continue
        q = np.roll(hp, shift=(-dy, -dx), axis=(0, 1))
        sh = np.maximum(sh, (q - hp) - k * 1.5 * rise)
    shadow = np.clip(sh / max(1.0, relief_px * 0.12), 0.0, 1.0)
    sun = lam * (1.0 - 0.62 * shadow)
    light = 0.40 + 0.52 * sun + 0.10 * fill
    occl = 0.35 + 0.65 * ao
    return diff * (light * occl)[..., None]

def saturate(rgb, k):
    g = (rgb * np.array([0.3, 0.59, 0.11], dtype=np.float32)).sum(axis=2, keepdims=True)
    return g + (rgb - g) * k

def punch(rgb, k):
    """A little more local contrast: scans are flat next to the rendered props."""
    from scipy.ndimage import uniform_filter
    lum = rgb.mean(axis=2)
    wide = uniform_filter(lum, size=41, mode="wrap")
    fine = uniform_filter(lum, size=5, mode="wrap")
    gain = 1.0 + k * (0.55 * (lum - wide) + 0.35 * (lum - fine)) / np.maximum(0.05, lum)
    return rgb * np.clip(gain, 0.55, 1.6)[..., None]

def cracks(px, rng, cell_m=1.6, width_px=3.2, keep=0.7):
    """Tileable crack network for hard ground: warped Voronoi edges, partly erased. 1 inside a crack."""
    from scipy.spatial import cKDTree
    n = max(2, int(round(8.0 / cell_m)))
    g = (np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing="ij"), -1).reshape(-1, 2) + rng.random((n * n, 2))) / n
    pts = np.concatenate([g + (dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1)])
    yy, xx = (np.mgrid[0:px, 0:px].astype(np.float32) + 0.5) / px
    oc = ((2, 1.0), (5, 0.6), (11, 0.4), (23, 0.25), (47, 0.15))
    wy = pnoise(px, rng, oc) - 0.5; wx = pnoise(px, rng, oc) - 0.5
    q = np.stack([yy + wy * 0.09, xx + wx * 0.09], -1).reshape(-1, 2)
    d, _ = cKDTree(pts).query(q, k=2)
    e = (d[:, 1] - d[:, 0]).reshape(px, px) * px
    wid = width_px * (0.45 + 1.1 * pnoise(px, rng, ((3, 1.0), (7, 0.6))))
    line = np.clip(1.0 - e / np.maximum(0.6, wid), 0.0, 1.0)
    gate = pnoise(px, rng, ((1, 1.0), (2, 0.8), (4, 0.5)))
    return (line * np.clip((gate - (1.0 - keep)) * 7.0 + 0.5, 0.0, 1.0)).astype(np.float32)

def bake(fid, spec, src_dir, px, ref):
    src, metres, mode, relief, pull, extra = spec
    rng = np.random.default_rng(sum(ord(ch) * (i + 7) for i, ch in enumerate(fid)) + int(extra.get("seed", 0)))
    ppm = px / 8.0
    def one(name, m, md):
        spx = int(round(m * ppm))
        maps = list(load_scan(src_dir, name, spx))
        if md == "tile":
            reps = int(round(8.0 / m))
            return lay_tile(maps, px, reps)
        return lay_stoch(maps, px, m * ppm * 0.55, rng)
    def crack(maps):
        if "cracks" not in extra: return maps
        ck = cracks(px, rng) * float(extra["cracks"])
        maps = list(maps)
        maps[0] = maps[0] * (1.0 - 0.62 * ck[..., None]); maps[2] = np.clip(maps[2] - 0.5 * ck, 0.0, 1.0)
        return maps
    if mode == "blend":
        a = crack(one(src, metres, extra.get("amode", "tile")))
        if "asat" in extra: a[0] = saturate(a[0], float(extra["asat"]))
        b = one(extra["b"], float(extra.get("bm", 2.0)), "stoch")
        cover = float(extra.get("cover", 0.4))
        nz = pnoise(px, rng, ((1, 1.0), (2, 0.8), (4, 0.6), (7, 0.4), (13, 0.25)))
        # the second ground takes the low places of the first (cracks, joints) and whole patches where the noise is high
        t = (nz - (1.0 - cover)) * 3.2 + (0.5 - a[2]) * 1.3 + (b[2] - 0.5) * 0.8
        mask = np.clip(t * 7.0 + 0.5, 0.0, 1.0)
        maps = [a[q] * (1 - (mask[..., None] if a[q].ndim == 3 else mask)) + b[q] * (mask[..., None] if a[q].ndim == 3 else mask) for q in range(4)]
        maps[1] /= np.maximum(1e-6, np.linalg.norm(maps[1], axis=2, keepdims=True))
        maps[2] = np.maximum(a[2] * (1 - mask), b[2] * mask * 0.9 + a[2] * (1 - mask) * 0.5)
    else:
        maps = crack(one(src, metres, mode))
    diff, nor, h, ao = maps
    col = shade(diff, nor, h, ao, relief * ppm)
    if mode != "stoch":
        st = pnoise(px, rng, ((1, 1.0), (2, 0.7), (3, 0.5)))
        gr = pnoise(px, rng, ((4, 1.0), (7, 0.7), (11, 0.5)))
        col *= (0.86 + 0.22 * st + 0.08 * (gr - 0.5))[..., None]
    if "sat" in extra: col = saturate(col, float(extra["sat"]))
    col = punch(col, float(extra.get("punch", 1.0)))
    if fid in ref:
        want = np.array(ref[fid]["mean"], dtype=np.float32)
        have = col.reshape(-1, 3).mean(axis=0)
        target = have * (1 - pull) + want * pull
        col = col * (target / np.maximum(1e-4, have))
    col = np.clip(col * float(extra.get("gain", 1.0)), 0.0, 1.0)
    return col, h

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", default="")
    ap.add_argument("--src", default="/tmp/lead/ph/src")
    ap.add_argument("--out", default=os.path.join(ROOT, "assets"))
    ap.add_argument("--px", type=int, default=2048)
    ap.add_argument("--preview", default="")
    a = ap.parse_args()
    os.makedirs(a.src, exist_ok=True)
    os.makedirs(os.path.join(a.out, "floors"), exist_ok=True)
    os.makedirs(os.path.join(a.out, "floors_h"), exist_ok=True)
    ref = json.load(open(os.path.join(ROOT, "tools", "ph_floors_ref.json")))
    ids = [i for i in a.only.split(",") if i] or list(FLOORS)
    prev = []
    for fid in ids:
        col, h = bake(fid, FLOORS[fid], a.src, a.px, ref)
        im = Image.fromarray((col * 255.0 + 0.5).astype(np.uint8))
        im.save(os.path.join(a.out, "floors", fid + ".webp"), quality=92, method=6)
        hh = Image.fromarray((np.clip(h, 0, 1) * 255.0 + 0.5).astype(np.uint8)).resize((512, 512), Image.LANCZOS)
        hh.save(os.path.join(a.out, "floors_h", fid + ".webp"), lossless=True)
        print("floor", fid, FLOORS[fid][0], FLOORS[fid][2], flush=True)
        if a.preview: prev.append((fid, im.resize((512, 512), Image.LANCZOS)))
    if a.preview and prev:
        w = 6
        sheet = Image.new("RGB", (w * 516, ((len(prev) + w - 1) // w) * 516), (10, 10, 10))
        for i, (fid, im) in enumerate(prev): sheet.paste(im, ((i % w) * 516, (i // w) * 516))
        sheet.save(a.preview, quality=88)

if __name__ == "__main__":
    main()
