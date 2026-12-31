"""Title screen picture, step 2 of 2: sky, moon, fog and colour.
usage: python tools/art_menu_comp.py <dir with base.exr fire.exr> <out dir>
Writes menu_base.webp (everything but the fire) and menu_fire.webp (what the fire adds; the menu adds it with a flicker)."""
import os, sys
import cv2, numpy as np, OpenEXR
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, zoom
D, OUT = sys.argv[1], sys.argv[2]
def rd(n):
    ch = {k: v for p in OpenEXR.File(os.path.join(D, n + ".exr")).parts for k, v in p.channels.items()}
    pick = lambda end: next(v for k, v in ch.items() if k.endswith(end)).pixels.astype(np.float32)
    c = pick("Combined") if any(k.endswith("Combined") for k in ch) else np.stack([pick("Combined." + x) for x in "RGBA"], -1)
    m = [v.pixels for k, v in ch.items() if "Mist" in k]
    return c, (m[0].astype(np.float32).reshape(c.shape[:2] + (-1,))[..., :1] if m else None)
(base, mist), (fire, _) = rd("base"), rd("fire")
H, W = base.shape[:2]; S = W / 1600.0
rng = np.random.default_rng(317)
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32) / S          # picture coordinates, 1600x900
def fbm(sx, sy, octaves=6, seed=0, gain=0.55):
    r = np.random.default_rng(seed); out = np.zeros((H, W), np.float32); a = 1.0; t = 0
    for _ in range(octaves):
        gh, gw = int(np.ceil(900 / sy)) + 4, int(np.ceil(1600 / sx)) + 4
        g = r.random((gh, gw)).astype(np.float32)
        out += a * cv2.remap(cv2.resize(g, None, fx=8, fy=8, interpolation=cv2.INTER_CUBIC), (xx / sx + 1) * 8, (yy / sy + 1) * 8, cv2.INTER_LINEAR)
        t += a; a *= gain; sx /= 2.03; sy /= 2.03
    return out / t
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
C = lambda *c: np.array(c, np.float32)
# --- sky
MX, MY, MR = 1120.0, 178.0, 62.0
warp = fbm(300, 160, 4, 5) - .5
cl = fbm(520, 120, 7, 11, .58) + warp * .25
dens = ss(.42, .66, cl)
rm = np.hypot(xx - MX, yy - MY)
grad = ss(-50, 560, yy)[..., None]
sky = C(.0035, .0085, .0105) * (1 - grad) + C(.030, .060, .056) * grad
glow = (np.exp(-rm / 120) * .20 + np.exp(-rm / 380) * .085)[..., None]
sky = sky + glow * C(.62, .92, .82)
stars = np.zeros((H, W), np.float32); n = 420
sx_, sy_ = rng.integers(0, W, n), rng.integers(0, int(H * .5), n); stars[sy_, sx_] = rng.random(n) ** 3 * 5
stars = gf(stars, .5 * S) * 1.5; sky += (stars * (1 - dens) * ss(80, 330, rm))[..., None] * C(.8, .95, 1)
mt = fbm(46, 46, 5, 3); disc = ss(MR + .9, MR - .9, rm)
shade = .55 + .6 * ss(.35, .65, mt); limb = np.sqrt(np.clip(1 - (rm / MR) ** 2, 0, 1)) * .35 + .65
moon = (disc * shade * limb)[..., None] * C(.62, .74, .62)
sky = sky + moon
lit = np.exp(-rm / 190)[..., None]
edge = np.clip(gf(dens, 5 * S) - dens * .6, 0, 1)[..., None]
cloud = C(.006, .012, .013) + C(.024, .040, .037) * grad + lit * C(.07, .115, .10) * (.35 + 1.6 * edge)
sky = sky * (1 - dens[..., None] * .86) + cloud * dens[..., None] * .86
# --- far hills
ridge = 497 - 26 * (fbm(260, 9000, 5, 21)[0] - .5) * 2 - 6
hill = ss(-1, 1, yy - ridge[None, :])[..., None]
sky = sky * (1 - hill) + C(.020, .040, .037) * hill
# --- scene with fog
a = base[..., 3:4]; z = np.clip(mist, 0, 1) * 200.0
wob = fbm(420, 90, 5, 31)[..., None]
f = 1 - np.exp(-np.clip(z - 7.0, 0, None) / 46 * (.55 + .9 * wob))
low = np.exp(-np.clip((520 - yy), 0, None) / 120)[..., None]
f = np.clip(f * (.62 + .5 * low), 0, .93)
fogc = C(.013, .028, .027) + (np.exp(-np.hypot((xx - MX) * .8, yy - 330) / 420) * .055)[..., None] * C(.7, 1, .9)
b = base[..., :3] * (1 - f) + fogc * f * a + sky * (1 - a)
# mist lying in the street
band = np.exp(-((yy - 548 + warp * 50) / 40) ** 2)[..., None] * ss(12, 30, z) * ss(.35, .7, fbm(360, 60, 5, 41))[..., None]
b = b * (1 - band * .55) + fogc * 1.7 * band * .55
# eyes of the hound come from the game (they blink)
# --- fire
FXY = (1056.0, 740.0)                        # middle of the flames
rf = np.hypot(xx - FXY[0], (yy - FXY[1]) * 1.1)
fr = fire[..., :3] * (1 - f * .8)
air = (np.exp(-rf / 80) * .10 + np.exp(-rf / 260) * .032)[..., None] * C(1, .40, .11)
fr = fr * .72 + air
def bloom(im, th, amt):
    hi = np.clip(im - th, 0, 4); o = sum(np.stack([gf(hi[..., i], s * S) for i in range(3)], -1) for s in (4, 14, 40)); return im + o * amt
b = bloom(b, .35, .18); fr = bloom(fr, .6, .14)
# --- tone: filmic curve on the sum, so fire = picture with fire - picture without
def tone(x):
    x = np.clip(x, 0, None) * 1.85
    y = (x * (2.51 * x + .03)) / (x * (2.43 * x + .59) + .14)
    return np.clip(y, 0, 1) ** (1 / 2.2)
vig = 1 - .42 * ss(.55, 1.15, np.hypot((xx - 860) / 900, (yy - 470) / 560))[..., None]
def grade(x):
    y = tone(x * vig); l = y.mean(-1, keepdims=True)
    y = l + (y - l) * .92
    return np.clip(y, 0, 1)
A, B = grade(b), grade(b + fr)
gr = gf(rng.normal(0, 1, (H, W)).astype(np.float32), .6 * S)[..., None] * .012
A = np.clip(A + gr, 0, 1); F = np.clip(B - (A - gr), 0, 1)
dith = lambda im: Image.fromarray(np.clip(im * 255 + rng.random(im.shape), 0, 255).astype(np.uint8))
os.makedirs(OUT, exist_ok=True)
dith(A).save(os.path.join(OUT, "menu_base.webp"), quality=93, method=6); dith(F).save(os.path.join(OUT, "menu_fire.webp"), quality=90, method=6)
if len(sys.argv) > 3: Image.fromarray((np.clip(A + F, 0, 1) * 255).astype(np.uint8)).save(sys.argv[3])      # both together, to look at
