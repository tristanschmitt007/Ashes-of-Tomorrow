"""World map: aged military survey sheet of a drowned, burnt Central Europe. 1500x1250 px = 1200x1000 km. No text, no markers."""
import heapq, math
from art_ui_common import *
W, H = 1500, 1250; GS = 4                       # flow grid step
def main():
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
    # --- paint
    pap = C(196, 174, 128) * (1 + .035 * f(120, 51) + .025 * f(3, 53, 3))[..., None]; r = np.random.default_rng(9); lnd = lambda m, col, a: None
    stops = [(0, (150, 146, 104)), (90, (164, 156, 108)), (260, (186, 166, 110)), (560, (180, 144, 90)), (1000, (154, 114, 74)), (1700, (142, 108, 82)), (2500, (188, 172, 152)), (3300, (214, 206, 190))]
    land = np.stack([np.interp(E + 40 * f(16, 57, 4), [a for a, _ in stops], [c[i] for _, c in stops]) for i in range(3)], -1) / 255; img = mix(pap, land * (pap / C(196, 174, 128)), .72)
    gy, gx = np.gradient(G(E, 1.3)); z = .034 * (1 - .52 * ss(900, 2200, G(E, 8))); n = np.stack([-gx * z, -gy * z, np.ones_like(E)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); L = np.array([-.55, -.6, .58]); L /= np.linalg.norm(L); sh = (n @ L) / L[2]
    gy, gx = np.gradient(G(E, 6)); z2 = .07 * (1 - .6 * ss(900, 2200, G(E, 8))); n2 = np.stack([-gx * z2, -gy * z2, np.ones_like(E)], -1); n2 /= np.linalg.norm(n2, axis=-1, keepdims=True); sh = .6 * sh + .4 * (n2 @ L) / L[2]; img = img * np.clip(.30 + .70 * sh, .34, 1.32)[..., None]
    # contour lines
    for lv, wd, al in ((100, .55, .20), (500, .8, .34)):
        es = G(E, 1.6) / lv; g = np.hypot(*np.gradient(es)) + 1e-5; d = np.abs(es - np.round(es)) / g; img = mix(img, C(84, 50, 28), ss(wd + .5, wd - .3, d) * al * ss(.42, .16, g) * (np.round(es) > 0))
    img = mix(img, C(48, 62, 62), riv * .82)
    # dead forests: hand-inked bare trunks in burnt patches
    fo = f(34, 61, 5); fm = ss(.55, 1.1, fo) * ss(1500, 900, E) * ~sea * ss(20, 60, E); img = mix(img, C(92, 78, 56), fm * .40); T = Image.new("L", (W * 2, H * 2)); td = ImageDraw.Draw(T)
    for y in np.arange(8, H - 4, 8.2):
        for x in np.arange(6, W - 4, 9.):
            X, Y = x + r.normal(0, 2.4), y + r.normal(0, 2.); i, j = int(np.clip(Y, 0, H - 1)), int(np.clip(X, 0, W - 1))
            if fm[i, j] < .45 or riv[i, j] > .1 or r.random() < .16: continue
            k = r.uniform(5.5, 8.5) * 2; X *= 2; Y *= 2; l = r.normal(0, 1.4); td.line([(X, Y), (X + l, Y - k)], fill=235, width=2)
            for t, s_ in ((.42, 1), (.6, -1), (.78, 1)): r.random() < .85 and td.line([(X + l * t, Y - k * t), (X + l * t + s_ * k * .30, Y - k * t - k * .22)], fill=205, width=1)
            td.line([(X, Y), (X + k * .5, Y + 1)], fill=90, width=1)
    img = mix(img, C(44, 30, 20), np.asarray(T.resize((W, H), Image.BOX)) / 255. * .95)
    # burnt/glassed plains: stippled scorch with radial strokes
    B = Image.new("L", (W * 2, H * 2)); bd = ImageDraw.Draw(B); sc = np.zeros((H, W))
    for cx, cy, rr in ((.36, .33, 30), (.56, .34, 24), (.12, .40, 34), (.80, .37, 28), (.44, .56, 22), (.66, .78, 20), (.90, .48, 18), (.27, .58, 19)):
        cx, cy = cx * W, cy * H; d = np.hypot(xx - cx, yy - cy) * (1 + .10 * f(18, int(rr * 7), 4)); sc = np.maximum(sc, ss(rr * 1.35, rr * .2, d) * .75)
        for _ in range(int(rr * 7)): a = r.random() * 6.283; q0 = rr * r.uniform(.45, 1.0); q1 = q0 + rr * r.uniform(.08, .5); bd.line([((cx + q0 * math.cos(a)) * 2, (cy + q0 * math.sin(a)) * 2), ((cx + q1 * math.cos(a)) * 2, (cy + q1 * math.sin(a)) * 2)], fill=int(r.uniform(80, 200)), width=1)
    img = img * (1 - .55 * sc * ~sea)[..., None]; img = mix(img, C(40, 24, 16), np.asarray(B.resize((W, H), Image.BOX)) / 255. * .7 * ~sea)
    # --- the sea that came: wash, water-lines, ghost of the old coast
    ds = ndi.distance_transform_edt(sea); dl = ndi.distance_transform_edt(~sea); dp = np.clip(-E / 300, 0, 1); sc_ = mix(C(128, 138, 122), C(62, 82, 84), np.clip(.25 + dp * .9 + .05 * f(50, 71), 0, 1)) * (1 + .03 * f(2.5, 73, 3))[..., None]
    wl = 0
    for i, d0 in enumerate((4, 9, 15.5, 23.5, 33)): wl = np.maximum(wl, ss(.95, .3, np.abs(ds + .9 * jx * .4 - d0)) * (.62 - i * .10))
    sc_ = mix(sc_, C(36, 50, 52), wl); es = G(E, 5); g = np.hypot(*np.gradient(es)) + 1e-4; oc = ss(1.1, .4, np.abs(es + 118) / g) * ((np.arctan2(yy - H * .1, 1) * 0 + (xx + yy * .6) % 13) < 8) * (ds > 6); sc_ = mix(sc_, C(170, 160, 124), oc * .55)
    dr = ss(-1.2, .8, f(6, 77, 3)) * (((xx * .5 + yy) % 7) < 1.1) * (es > -118) * (ds > 5); sc_ = mix(sc_, C(150, 150, 122), dr * .28); a = ss(-.3, .8, G(sea.astype(float), .7) * 2 - 1 + .5); img = mix(img, sc_, a)
    img = mix(img, C(30, 26, 22), ss(1.5, .5, np.abs(ds - dl + .5)) * .9)
    # --- grid 100 km = 125 px, ticks every 25 km, neat-line frame
    gd = np.minimum(np.abs((xx + .5) % 125 - .5), np.abs((yy + .5) % 125 - .5)); img = mix(img, C(40, 30, 24), ss(1., .2, gd) * .34 * ss(-1.6, .2, f(5, 81, 3)))
    ed = np.minimum.reduce([xx, yy, W - xx, H - yy]); per = np.where((ed == xx) | (ed == W - xx), yy, xx); fr = ((ed > 13) & (ed < 14.4)) | ((ed > 20) & (ed < 20.9)); ck = (ed >= 14.4) & (ed <= 20) & ((per // 31.25) % 2 < 1); img = mix(img, pap * .95, ((ed < 20) * .9)); img = mix(img, C(38, 28, 20), (fr | ck) * .82)
    # --- age: folds, stains, coffee ring, scorched corner, tears
    fold = np.zeros((H, W)); lt = np.zeros((H, W))
    for c, ax in ((W / 4, 0), (W / 2, 0), (3 * W / 4, 0), (H / 3, 1), (2 * H / 3, 1)):
        q = (xx if ax == 0 else yy) - c + .9 * noise((H, W), 14, int(c)) * .6; fold = np.maximum(fold, np.exp(-(q / 1.3) ** 2) * .55 + np.exp(-((q - 3) / 7) ** 2) * .20); lt = np.maximum(lt, np.exp(-((q + 3.5) / 3.) ** 2) * .28 + np.exp(-(q / .9) ** 2) * ss(.5, 1.6, noise((H, W), 5, int(c) + 1)) * .9)
    img = img * (1 - .55 * fold)[..., None]; img = mix(img, C(222, 206, 164), lt * .55)
    for x in (W / 4, W / 2, 3 * W / 4):
        for y in (H / 3, 2 * H / 3): d = np.hypot((xx - x), (yy - y)) + 2.6 * noise((H, W), 2.5, int(x + y)); img = mix(img, C(226, 212, 172), ss(8, 3, d) * .8)
    for cx, cy, R0, al in ((.845, .19, 60, .34), (.105, .845, 52, .22)):
        d = np.hypot(xx - cx * W, yy - cy * H) + 1.2 * noise((H, W), 9, int(R0)); m = np.exp(-((d - R0) / 2.4) ** 2) + .55 * np.exp(-((d - R0 + 5) / 5) ** 2) + .16 * (d < R0); img = img * (1 - al * m * (.65 + .35 * ss(-1, 1, noise((H, W), 25, 5))))[..., None] * mix(1., C(255, 236, 205), (m * al * .8)[..., None])
    st = f(80, 91, 5); m = ss(.9, 1.5, st) * .20 + np.exp(-((st - .95) / .05) ** 2) * .17; img = img * (1 - m[..., None] * (1 - C(160, 116, 66)))
    sp = ss(3.35, 3.8, noise((H, W), 1.5, 95)) + ss(3.6, 3.9, noise((H, W), 3.2, 97)); img = mix(img, C(66, 40, 22), np.clip(sp, 0, 1) * .55)
    e2 = ed + 7 * f(24, 99, 5); img = img * (1 - .42 * np.exp(-np.maximum(e2, 0) / 45))[..., None]; img = mix(img, C(34, 20, 12), ss(5, 0, e2) * .85); cn = np.hypot(xx - W, yy - H) + 16 * f(26, 103, 5); img = mix(img, C(58, 32, 16), ss(190, 95, cn) * .7); img = mix(img, C(16, 10, 7), ss(105, 78, cn) * .95)
    img = img * (1 + .022 * noise((H, W), .7, 105) + .02 * noise((H, W), (.6, 7), 107))[..., None]; img = np.clip(img, 0, 1); img = mix(img, img.mean(-1, keepdims=True) * C(255, 232, 190), .16) * .90
    save(Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)), "worldmap.png")
main()
