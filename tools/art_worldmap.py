#!/usr/bin/env python3
"""The world map: dark terrain relief of a drowned, burnt Central Europe, and the zones behind it. No text, no markers.

  python3 tools/art_worldmap.py            writes assets/ui/worldmap.webp (4500x3750) and assets/ui/worldmap_zones.png (1500x1250)
  python3 tools/art_worldmap.py --zones    only the zones

One map unit = one pixel of the zones = 0.8 km (1200 x 1000 km). The zones hold one biome per map unit (value = 16 * index in ZONES,
the same list as Travel.ZONES in scripts/systems/travel.gd). The picture is painted from them, and the game takes the biome of the
map the player arrives in from them, so what the map shows is what is there. Zones come from data/regions.json (nearest centre, with
ragged borders), height (rock, snow), distance to the sea (coast) and noise (woods, clearings, bogs); places with a hand-made map or a
biome of their own get a patch of that biome.
Needs numpy, scipy, pillow, numba.
"""
import glob, heapq, json, math, sys
import numba as nb
from art_ui_common import *
W, H = 1500, 1250; GS = 4; S3 = 3              # flow grid step, picture pixels per map unit
ZONES = ["sea", "wasteland", "coast", "heath", "ruins", "swamp", "plains", "forest", "deadzone", "mountains", "snowfield", "orchard", "overgrown"]
Z = {k: i for i, k in enumerate(ZONES)}
COAST = 12                                     # width of the shore strip in map units

def geography():
    """Height in metres, sea mask and river mask (the outline every place in data/locations was put on)."""
    yy, xx = grid(H, W); u, v = xx / W, yy / H; f = lambda sg, sd, o=6, g=.58: fbm((H, W), sg, sd, octs=o, gain=g)
    wx = f(60, 1) * .018; wy = f(60, 2) * .018; U, V = u + wx, v + wy
    # --- elevation (metres, roughly)
    rid = 1 - np.abs(f(46, 11, 6, .55)) * .9; rid2 = 1 - np.abs(f(20, 17, 5, .6)) * .8
    alps = ss(.76, .93, V + .05 * np.sin(U * 5 + .6) + .03 * (U - .5)); up = lambda cx, cy, rx, ry, a, th=0.: a * np.exp(-((((U - cx) * math.cos(th) + (V - cy) * math.sin(th)) / rx) ** 2 + ((-(U - cx) * math.sin(th) + (V - cy) * math.cos(th)) / ry) ** 2))
    hills = sum(up(*q) for q in ((.13, .52, .09, .13, .9, .5), (.30, .47, .10, .07, .8, -.4), (.46, .40, .06, .05, .95), (.60, .52, .15, .055, 1.0, .5), (.74, .47, .15, .05, 1.1, -.35), (.68, .66, .07, .13, .8, -.7), (.90, .60, .10, .06, 1.1, .3), (.22, .70, .055, .11, 1.1, .1), (.38, .66, .10, .05, .5, -.3)))
    E = 60 + 150 * ss(.25, .6, V) + 620 * hills * (.45 + .55 * rid) + 2700 * alps * (.30 + .52 * rid + .26 * rid2) + 38 * f(40, 23) + 14 * f(9, 27)
    E += -330 * ss(.275, .10, V + .030 * f(70, 31, 4) + .05 * np.sin(U * 9 + 1) - .12 * np.exp(-((U - .33) / .055) ** 2) * 0) + 90 * np.exp(-(((U - .345) / .05) ** 2 + ((V - .12) / .12) ** 2)); E -= 260 * np.exp(-(((U - .02) / .10) ** 2 + ((V - .33) / .12) ** 2))
    for x0, l in ((.17, .16), (.43, .15), (.62, .13), (.80, .10)): E -= 105 * np.exp(-((U - x0 - .05 * np.sin(V * 16 + x0 * 20)) / .013) ** 2) * ss(.24 + l, .2, V)   # drowned river mouths
    E = np.where((V > .55) | (E > 20), np.maximum(E, 6 + 0 * E) if False else E, E); lab, nl = ndi.label(E < 0); keep = np.unique(lab[0]); sea = np.isin(lab, keep[keep > 0]) & (E < 0); E = np.where((E < 0) & ~sea, 4., E)
    # --- rivers by priority flood
    e = E[::GS, ::GS].copy(); s = sea[::GS, ::GS]; h, w = e.shape; e += np.random.default_rng(3).random((h, w)) * 14 + 26 * noise((h, w), 2.2, 5) + 22 * noise((h, w), 6, 6); done = np.zeros((h, w), bool); par = -np.ones((h, w, 2), int); q = []; order = []
    for i in range(h):
        for j in range(w):
            if s[i, j]: done[i, j] = True; (0 < i < h - 1 and 0 < j < w - 1 and not s[max(i - 1, 0):i + 2, max(j - 1, 0):j + 2].all()) and heapq.heappush(q, (e[i, j], i, j))
            elif i == h - 1 or j in (0, w - 1): done[i, j] = True; heapq.heappush(q, (e[i, j] + (240 if j in (0, w - 1) else 900), i, j))
    while q:
        z, i, j = heapq.heappop(q); order.append((i, j))
        for di, dj in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            a, b = i + di, j + dj
            if 0 <= a < h and 0 <= b < w and not done[a, b]: done[a, b] = True; par[a, b] = (i, j); heapq.heappush(q, (max(z + .01, e[a, b]), a, b))
    acc = np.ones((h, w)) * (.6 + .5 * ss(300, 1800, e))
    for i, j in reversed(order):
        a, b = par[i, j]
        if a >= 0: acc[a, b] += acc[i, j]
    S = 2; ri = Image.new("L", (W * S, H * S)); rd = ImageDraw.Draw(ri); jx = f(7, 41, 3) * 1.6; jy = f(7, 43, 3) * 1.6; TH = 210; head = (acc > TH) & ~s; child = np.zeros((h, w), int)
    for i, j in zip(*np.nonzero(head)):
        a, b = par[i, j]
        if a >= 0: child[a, b] += 1
    seen = np.zeros((h, w), bool)
    for i, j in sorted(zip(*np.nonzero(head & (child == 0))), key=lambda p: -acc[p]):
        P = [(i, j)]; 
        while True:
            a, b = par[P[-1]]
            if a < 0: break
            P.append((a, b))
            if seen[a, b] or s[a, b]: break
            seen[a, b] = True
        if len(P) < 5: continue
        A = np.array(P, float); X = A[:, 1] * GS + 2; Y = A[:, 0] * GS + 2; k = 1.7; e0 = (X[0], Y[0], X[-1], Y[-1]); X, Y = ndi.gaussian_filter1d(X, k, mode="nearest"), ndi.gaussian_filter1d(Y, k, mode="nearest"); X[-1], Y[-1] = e0[2:]
        iy, ix = np.clip(Y.astype(int), 0, H - 1), np.clip(X.astype(int), 0, W - 1); X = X + jx[iy, ix]; Y = Y + jy[iy, ix]; wd = np.clip(.8 + 2.9 * ((np.array([acc[p] for p in P]) / 9000) ** .5), .8, 4.4)
        for t in range(len(P) - 1): ww = wd[t] * S; rd.line([(X[t] * S, Y[t] * S), (X[t + 1] * S, Y[t + 1] * S)], fill=255, width=max(1, int(round(ww)))); ww > 3 and rd.ellipse([X[t] * S - ww / 2, Y[t] * S - ww / 2, X[t] * S + ww / 2, Y[t] * S + ww / 2], fill=255)
    riv = np.asarray(ri.resize((W, H), Image.LANCZOS)) / 255.
    return E, sea, riv

@nb.njit(cache=False)
def _erode(z, sea, n, k, m, dif):
    """Stream power erosion: water runs down the steepest way and cuts valleys, slopes creep. Ridges and side valleys come from this."""
    h, w = z.shape; N = h * w
    dy = np.array([0, 1, 0, -1, 1, 1, -1, -1]); dx = np.array([1, 0, -1, 0, 1, -1, 1, -1]); dd = np.array([1., 1., 1., 1., 1.4142, 1.4142, 1.4142, 1.4142])
    area = np.ones(N)
    for it in range(n):
        done = np.zeros(N, np.uint8); par = -np.ones(N, np.int64); dist = np.ones(N); order = np.empty(N, np.int64); c = 0
        q = [(0., np.int64(0))]; q.pop()
        for i in range(h):
            for j in range(w):
                if sea[i, j] or i == 0 or j == 0 or i == h - 1 or j == w - 1:
                    done[i * w + j] = 1; heapq.heappush(q, (z[i, j], np.int64(i * w + j)))
        while len(q):
            e, p = heapq.heappop(q); order[c] = p; c += 1; i = p // w; j = p % w
            for t in range(8):
                a = i + dy[t]; b = j + dx[t]
                if a < 0 or b < 0 or a >= h or b >= w: continue
                r = a * w + b
                if done[r]: continue
                done[r] = 1; par[r] = p; dist[r] = dd[t]; heapq.heappush(q, (max(e + 1e-3, z[a, b]), np.int64(r)))
        area[:] = 1.
        for t in range(N - 1, -1, -1):
            p = order[t]
            if par[p] >= 0: area[par[p]] += area[p]
        for t in range(N):
            p = order[t]; r = par[p]
            if r < 0: continue
            i = p // w; j = p % w; zr = z[r // w, r % w]; fa = k * area[p] ** m / dist[p]
            if z[i, j] > zr: z[i, j] = (z[i, j] + fa * zr) / (1 + fa)
        y = z.copy()
        for i in range(1, h - 1):
            for j in range(1, w - 1): z[i, j] = y[i, j] + dif * (y[i - 1, j] + y[i + 1, j] + y[i, j - 1] + y[i, j + 1] - 4 * y[i, j])
    return z, area.reshape(h, w)

def relief(E, sea, riv):
    """The height field after rain and rivers: E roughened, then eroded."""
    rug = ss(40, 700, G(E, 10))
    z = np.maximum(E, 0) * 1.0 + (22 + 150 * rug) * (1 - np.abs(fbm((H, W), 16, 211, octs=5, gain=.6))) + 26 * fbm((H, W), 5, 212, octs=4)
    z = np.where(sea, -5., np.maximum(z, 2.)) - 40 * G(riv, 2.2) * ~sea
    z, area = _erode(z.astype(np.float64), sea, 14, .035, .5, .035)
    # the eight directions of the flow show as straight furrows: bend them
    yy, xx = np.mgrid[0:H, 0:W].astype(float); bx = 1.8 * fbm((H, W), 7, 221, octs=3) ; by = 1.8 * fbm((H, W), 7, 222, octs=3); far = ss(1, 8, ndi.distance_transform_edt(~sea))
    at = [yy + by * far, xx + bx * far]; z = ndi.map_coordinates(z, at, order=1, mode="nearest"); area = np.exp(ndi.map_coordinates(np.log(area), at, order=1, mode="nearest"))
    return np.where(sea, -5., z), area

def region_ids():
    reg = json.load(open(os.path.join(ROOT, "data/regions.json"))); ids = [k for k in reg if isinstance(reg[k], dict) and reg[k].get("center")]
    yy, xx = grid(H, W); px = xx + 15 * fbm((H, W), 22, 301, octs=5, gain=.62); py = yy + 15 * fbm((H, W), 22, 302, octs=5, gain=.62)
    d = np.stack([np.hypot(px - reg[k]["center"][0], py - reg[k]["center"][1]) for k in ids]); return ids, reg, np.argmin(d, 0), d

def zones(z, sea, riv):
    ids, reg, rid, _ = region_ids(); R = {k: rid == i for i, k in enumerate(ids)}
    out = np.zeros((H, W), np.uint8)
    for i, k in enumerate(ids): out[rid == i] = Z[reg[k]["biome"]]
    f = lambda sg, sd: fbm((H, W), sg, sd, octs=5, gain=.6)
    zs = G(z, 2); low = zs < 900; woods = f(30, 61); bog = f(24, 62); clear = f(20, 63); is_ = lambda *k: np.isin(out, [Z[q] for q in k])
    out[is_("wasteland", "plains", "orchard", "swamp") & (woods > 1.05) & low] = Z["forest"]
    out[is_("deadzone", "heath") & (woods > 1.75) & low] = Z["forest"]
    out[is_("forest") & (clear > 1.35) & (woods < .9)] = Z["plains"]
    out[is_("wasteland") & (clear > 1.6)] = Z["plains"]
    out[is_("plains", "forest") & (bog > 1.5) & (zs < 420)] = Z["swamp"]
    # height: rock above the trees, snow above the rock (on every range, not only in the Alps)
    hn = zs + 120 * f(9, 64)
    alp = R["alpine_vaults"]
    out[(hn > 1080) & ~is_("deadzone") | (hn > 1250)] = Z["mountains"]
    out[alp & (hn < 620)] = Z["forest"]
    out[hn > 1560] = Z["snowfield"]
    ds = ndi.distance_transform_edt(~sea) + 3.6 * f(14, 65).clip(-1.6, 2.2)
    out[(ds < COAST) & ~is_("mountains", "snowfield")] = Z["coast"]
    # no crumbs: the most frequent zone of the neighbourhood
    votes = np.stack([G((out == i).astype(np.float32), 1.6) for i in range(len(ZONES))]); out = np.argmax(votes, 0).astype(np.uint8)
    # places whose map is fixed: hand-made maps, and places with a biome of their own
    locs = {}; sites = json.load(open(os.path.join(ROOT, "data/sites.json"))); yy, xx = grid(H, W); wob = f(5, 66)
    for p in sorted(glob.glob(os.path.join(ROOT, "data/locations/*.json"))): locs.update({k: v for k, v in json.load(open(p)).items() if isinstance(v, dict) and "x" in v})
    for k, l in locs.items():
        own = l.get("site", {}).get("biome") or sites.get("places", {}).get(k, {}).get("biome") or l.get("biome"); r = 11
        mp = os.path.join(ROOT, "data/maps/%s.json" % (l.get("map") or k))
        if os.path.exists(mp):
            m = json.load(open(mp))
            if not m.get("outdoor"): continue
            own = m.get("biome") or reg[l["region"]]["biome"]; r = 8
        own = {"glassfield": "heath"}.get(own, own)                                     # country too small for a colour of its own on the map
        if own in Z: out[np.hypot(xx - l["x"], yy - l["y"]) + 2 * wob < r] = Z[own]
    out[sea] = 0
    return out, ids, rid, locs

def up(a, order=1):
    """map units -> picture pixels, slabwise to keep memory down"""
    im = Image.fromarray(a.astype(np.float32)); return np.asarray(im.resize((W * S3, H * S3), Image.BICUBIC if order > 1 else Image.BILINEAR))
def nz(sigma, seed, octs=5, gain=.6):
    """noise in picture pixels, big features made small and enlarged"""
    t = np.zeros((H * S3, W * S3), np.float32); s = 0; a = 1.
    for i in range(octs):
        sg = max(sigma / 2 ** i, .7); q = max(1, int(sg / 1.5)); h, w = H * S3 // q + 2, W * S3 // q + 2
        n = noise((h, w), sg / q, seed + 13 * i).astype(np.float32)
        t += a * np.asarray(Image.fromarray(n).resize((W * S3, H * S3), Image.BICUBIC)); s += a * a; a *= gain
    return t / s ** .5
def light(h, k, az=(-.62, -.62), alt=.56):
    gy, gx = np.gradient(h); gx = gx * k; gy = gy * k; L = np.array([az[0], az[1], alt]); L /= np.linalg.norm(L)
    return (-gx * L[0] - gy * L[1] + L[2]) / np.sqrt(gx * gx + gy * gy + 1) / L[2]
def cells(step, seed, jit=.42):
    """a field of round crowns: 1 in the middle of a crown, 0 between them"""
    h, w = H * S3, W * S3; r = np.random.default_rng(seed); gh, gw = int(h / step) + 3, int(w / step) + 3
    jx = r.uniform(-jit, jit, (gh, gw)).astype(np.float32); jy = r.uniform(-jit, jit, (gh, gw)).astype(np.float32); sz = r.uniform(.55, 1., (gh, gw)).astype(np.float32); return _cells(h, w, step, jx, jy, sz)
@nb.njit(parallel=True)
def _cells(h, w, step, jx, jy, sz):
    out = np.zeros((h, w), np.float32)
    for y in nb.prange(h):
        for x in range(w):
            gy = y / step + 1; gx = x / step + 1; b = 0.
            for i in range(int(gy) - 1, int(gy) + 2):
                for j in range(int(gx) - 1, int(gx) + 2):
                    if i < 0 or j < 0 or i >= jx.shape[0] or j >= jx.shape[1]: continue
                    d2 = (gy - i - .5 - jy[i, j]) ** 2 + (gx - j - .5 - jx[i, j]) ** 2; v = 1 - d2 / (.62 * sz[i, j]) ** 2
                    if v > b: b = v
            out[y, x] = b ** .5
    return out

COL = {"wasteland": (98, 76, 56), "coast": (128, 114, 88), "heath": (90, 74, 84), "ruins": (90, 87, 84), "swamp": (58, 66, 46), "plains": (110, 100, 70), "forest": (46, 58, 34),
       "deadzone": (62, 58, 50), "mountains": (110, 101, 92), "snowfield": (206, 212, 220), "orchard": (92, 82, 48), "overgrown": (74, 82, 58)}
RTINT = {"ash_plains": (104, 100, 97), "silent_district": (54, 52, 54), "amber_railway": (112, 90, 62), "iron_basin": (94, 72, 58), "salt_kingdoms": (126, 116, 88), "bavarian_dead_zone": (70, 66, 48)}

def paint(E, z, area, sea, riv, zn, ids, rid):
    yy, xx = grid(H * S3, W * S3).astype(np.float32); f1 = nz(9, 401); f2 = nz(40, 402); f3 = nz(2.2, 403, 3); f4 = nz(120, 404)
    # soft masks of the zones, borders frayed by less than a map unit
    ox = (xx / S3 + .55 * f1).clip(0, W - 1).astype(np.int32); oy = (yy / S3 + .55 * nz(9, 405)).clip(0, H - 1).astype(np.int32); zz = zn[oy, ox]
    M = {}
    for i, k in enumerate(ZONES):
        if (zn == i).any(): M[k] = G((zz == i).astype(np.float32), 2.0)
    tot = sum(M.values()); M = {k: m / tot for k, m in M.items()}; O = np.zeros_like(xx); m_ = lambda k: M.get(k, O)
    # height: eroded relief plus crags in the picture's own resolution
    zu = up(z, 3); rough = ss(150, 1100, up(G(z, 8)))
    ridge = 1 - np.abs(nz(26, 411, 6, .62)); ridge2 = 1 - np.abs(nz(9, 412, 4, .6))
    crag = (.35 + rough) * (1 - .55 * m_("swamp") - .45 * m_("snowfield") - .4 * m_("coast"))
    h = zu + crag * (46 * ridge + 20 * ridge2) + 5 * f1
    crown = cells(6.2, 421); trees = np.clip(m_("forest") * 1.1 - .55 * ss(.6, 1.3, nz(14, 422)), 0, 1); rows = cells(7.5, 423, .16); orch = m_("orchard") * ss(-.9, .1, nz(26, 424)); scrub = cells(8.5, 425) * ss(.35, 1.1, nz(18, 426)) * (.8 * m_("plains") + .6 * m_("overgrown") + .7 * m_("swamp") + .35 * m_("wasteland") + .35 * m_("coast") + .45 * m_("heath") + .35 * m_("mountains") * ss(1300, 900, zu))
    veg = np.maximum(np.maximum(trees * crown, orch * rows), scrub); h2 = h + 15 * veg
    steep = 1 - .66 * ss(500, 1500, up(G(z, 12)))                 # high ranges are lit softer, or half of them would be black
    sh = .52 * light(h2, .046 * steep) + .30 * light(G(h, 5), .075 * steep) + .18 * light(G(h, 18), .13 * steep)
    cav = G(h, 7) - h; cav2 = G(h, 26) - h; occ = np.clip(1 - (.0070 * np.maximum(cav, 0) + .0028 * np.maximum(cav2, 0)) * (.4 + .6 * steep), .42, 1); crest = np.clip(-cav / 45, 0, 1)
    # ground colours
    col = np.zeros((H * S3, W * S3, 3), np.float32); ru = {k: G((rid == i).astype(np.float32), 5) for i, k in enumerate(ids)}
    for k, m in M.items():
        if k == "sea": continue
        c = np.broadcast_to(C(*COL[k]).astype(np.float32), col.shape)
        for r, t in RTINT.items():
            if k in ("wasteland", "plains", "deadzone"): c = mix(c, C(*t).astype(np.float32), up(ru[r]).clip(0, 1) * .85)
        col += c * m[..., None]
    earth = 1 + .10 * f2 + .07 * f1 + .05 * f3 + .07 * f4; col *= earth[..., None]
    warm = ss(-.6, 1.4, nz(60, 431)) * (1 - m_("snowfield")); col = mix(col, col * np.array([1.18, .96, .78], np.float32), warm * .3)
    flat = ss(9, 2, np.hypot(*np.gradient(G(zu, 4)))) ; dust = flat * ss(-.2, 1.2, f2) * (m_("wasteland") + m_("plains") + m_("deadzone") + .6 * m_("heath")); col = mix(col, C(134, 120, 98), dust * .34)      # dust lies in the plains
    rock = ss(5, 20, np.hypot(*np.gradient(G(zu, 2)))) * (1 - m_("snowfield") * .4); col = mix(col, C(104, 88, 74) * (1 + .12 * f1)[..., None], rock * .42 * (1 - trees * .6))
    # what makes each country itself
    col = mix(col, C(34, 47, 25) * (1 + .22 * f1)[..., None], (trees * (.45 + .55 * crown)).clip(0, 1) * .92)
    col = mix(col, C(98, 50, 36) * (1 + .20 * f1)[..., None], (orch * ss(.1, .8, rows)) * .8)
    col = mix(col, C(58, 60, 36), scrub * .62)
    salt = up(ru["salt_kingdoms"]) * m_("plains") * ss(.75, 1.35, nz(34, 441)) * flat; col = mix(col, C(196, 190, 178), salt * .75)
    glass = m_("heath") * ss(.55, 1.1, nz(22, 442)); col = mix(col, C(26, 44, 40), glass * .8); gl = glass * ss(1.6, 2.4, nz(1.8, 443, 2)); col = mix(col, C(150, 190, 172), gl * .8)
    pools = m_("swamp") * ss(.45, .75, nz(12, 444)) ; col = mix(col, C(24, 34, 38), pools * .85)
    tox = m_("deadzone") * ss(1.0, 1.7, nz(20, 445)); col = mix(col, C(92, 98, 34), tox * .55); col = mix(col, C(26, 24, 24), m_("deadzone") * ss(.5, 1.4, nz(30, 446)) * .55)
    slag = m_("wasteland") * ss(.8, 1.6, nz(24, 447)); col = mix(col, C(48, 42, 40), slag * .6); col = mix(col, C(118, 68, 44), m_("wasteland") * ss(.9, 1.7, nz(17, 448)) * .45)
    ice = m_("mountains") * ss(1000, 1650, zu + 170 * f1 - 5 * np.maximum(cav, 0)) ; col = mix(col, C(196, 202, 210), ice * .75)
    bare = m_("snowfield") * ss(16, 34, np.hypot(*np.gradient(G(h, 1.5)))) ; col = mix(col, C(84, 80, 80), bare * .72)
    # dead cities: blocks and streets, turned a little from place to place
    town = (m_("ruins") + .8 * m_("overgrown")).clip(0, 1); an = .35 + .5 * np.tanh(f4); a = xx * np.cos(an.mean()) + yy * np.sin(an.mean()) + 2.5 * f2; b = -xx * np.sin(an.mean()) + yy * np.cos(an.mean()) + 2.5 * nz(40, 451)
    st = np.minimum(np.abs((a % 15) - 7.5), np.abs((b % 11) - 5.5)); av = np.minimum(np.abs((a % 75) - 37), np.abs((b % 66) - 33)); bid = (np.floor(a / 15 + .5) * 71 + np.floor(b / 11 + .5) * 131) % 17 / 17.
    dens = ss(-.7, .9, nz(70, 453) + .6 * nz(22, 454)); blk = ss(.8, 1.7, st) * ss(-.2, .7, nz(13, 452) * .8 + bid - .9 + 1.5 * dens) * (.35 + .65 * dens); col = mix(col, C(74, 68, 62) * (1 + .14 * f1 + .1 * f3)[..., None], town * .55); col = mix(col, C(106, 101, 95) * (.6 + .6 * bid)[..., None], town * blk * .72); col = mix(col, C(38, 36, 36), town * ss(2.2, 1.2, av) * (.25 + .45 * dens))
    sh = sh + .4 * town * blk * (light(blk * 6., .4) - 1)
    # craters
    r = np.random.default_rng(77); bu = np.zeros_like(xx); dz = np.isin(zn, [Z["deadzone"], Z["wasteland"], Z["heath"]]); n = 0
    while n < 40:
        cx, cy = r.uniform(30, W - 30), r.uniform(30, H - 30)
        if not dz[int(cy), int(cx)]: continue
        n += 1; rr = (r.uniform(2, 6) if n > 6 else r.uniform(9, 14)) * S3; cx *= S3; cy *= S3; q = np.s_[int(max(cy - 3 * rr, 0)):int(cy + 3 * rr), int(max(cx - 3 * rr, 0)):int(cx + 3 * rr)]
        d = np.hypot(xx[q] - cx, yy[q] - cy) / rr + .07 * f1[q] + .05 * f2[q]; bu[q] += np.where(d < 1, .5 - 1.5 * (1 - d * d), .5 * np.exp(-((d - 1) / .3) ** 2)).astype(np.float32)
    bu = G(bu, 1.5); sh = sh + .8 * (light(bu * 16, .22) - 1); col = col * (1 - .4 * np.clip(-bu, 0, 1))[..., None]
    lit = np.clip(.20 + .80 * sh, .20, 1.6) * occ * (1 + .2 * crest * steep * (1 - m_("snowfield"))); img = col * lit[..., None]
    img = mix(img, C(84, 98, 122) * (.75 + .5 * lit)[..., None], m_("snowfield") * ss(.8, .35, lit) * (1 - .5 * bare) * .6)      # shade on snow is blue
    # rivers: dark water with a pale bank
    rv = up(riv, 3).clip(0, 1); bank = np.clip(G(rv, 3.5) * 1.9, 0, 1); img = mix(img, img * .62 + C(52, 58, 40) * .30, bank * .7); img = mix(img, C(26, 38, 50), ss(.22, .62, rv) * .95)
    small = up(np.log(area) , 1); img = mix(img, img * .72, ss(5.6, 8.2, small) * (1 - m_("snowfield")) * .3)
    # the sea: deep blue, light over the shelf, surf at the shore
    su = up(G(sea.astype(np.float32), .8), 3) + .10 * f1 * .6; land = ss(.56, .44, su); ds = up(ndi.distance_transform_edt(sea)); dp = np.clip(-up(E, 3) / 300, 0, 1)
    deep = mix(C(38, 52, 66), C(17, 23, 40), ss(.02, .75, dp + .05 * f2)); deep = deep * (1 + .05 * f1 + .06 * f2 + .03 * f3)[..., None]
    deep = mix(deep, C(84, 98, 98), np.exp(-np.maximum(ds - .5, 0) / 4.2) * .75); deep = mix(deep, C(58, 72, 78), np.exp(-ds / 15) * .5 * ss(-1.4, 1, f2))
    img = mix(deep, img, land); img = mix(img, C(168, 158, 130), ss(.30, .47, su) * ss(.62, .5, su) * .38)
    lum = img.mean(-1, keepdims=True); img = lum + (img - lum) * .74; img = np.clip(img * np.array([1.0, .97, .93]), 0, 1)
    v = np.minimum.reduce([xx, yy, W * S3 - xx, H * S3 - yy]) / S3; img = img * (.45 + .55 * ss(0, 34, v))[..., None]
    return img

def main():
    E, sea, riv = geography(); z, area = relief(E, sea, riv); zn, ids, rid, locs = zones(z, sea, riv)
    Image.fromarray((zn * 16).astype(np.uint8)).save(os.path.join(OUT, "worldmap_zones.png"), optimize=True)
    cnt = np.bincount(zn.ravel(), minlength=len(ZONES)); print({k: "%.1f%%" % (100 * cnt[i] / max(1, cnt[1:].sum())) for i, k in enumerate(ZONES) if i})
    for i, k in enumerate(ids):
        c = np.bincount(zn[(rid == i) & (zn > 0)], minlength=len(ZONES)); print("  %-20s" % k, ", ".join("%s %d%%" % (ZONES[j], 100 * c[j] / c.sum()) for j in np.argsort(-c) if c[j] > .01 * c.sum()))
    if "--zones" in sys.argv: return
    im = Image.fromarray((np.clip(paint(E, z, area, sea, riv, zn, ids, rid), 0, 1) * 255 + .5).astype(np.uint8))
    im.save(os.path.join(OUT, "worldmap.webp"), quality=90, method=6)
if __name__ == "__main__": main()
