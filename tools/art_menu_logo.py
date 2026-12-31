"""Title lettering: plain bone letters that crumble into ash towards the right.  usage: python tools/art_menu_logo.py <out png>"""
import sys, os
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter as gf
FD = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/fonts/")
W, H = 1480, 380                                        # shown at half this size
rng = np.random.default_rng(317)
def fbm(s, oct=6, seed=1):
    r = np.random.default_rng(seed); o = np.zeros((H, W), np.float32); a = 1; t = 0
    for _ in range(oct):
        g = r.random((int(H / s) + 3, int(W / s) + 3)).astype(np.float32); o += a * cv2.resize(g, (W, H), interpolation=cv2.INTER_CUBIC); t += a; a *= .6; s = max(s / 2, 1.5)
    return o / t
im = Image.new("L", (W, H)); d = ImageDraw.Draw(im)
def text(s, x, y, size, font, width):
    """Draws s from x to x + width with even gaps between the letters."""
    f = ImageFont.truetype(FD + font, size); ws = [f.getlength(c) for c in s]; gap = (width - sum(ws)) / (len(s) - 1)
    for c, w in zip(s, ws): d.text((x, y), c, font=f, fill=255); x += w + gap
text("ASHES OF", 34, 18, 104, "BarlowCondensed-SemiBold.ttf", 560)
text("TOMORROW", 30, 128, 212, "SairaStencilOne-Regular.ttf", 1290)
m = np.asarray(im, np.float32) / 255
xx = np.linspace(0, 1, W)[None, :]; yy = np.linspace(0, 1, H)[:, None]
n = fbm(70, 7, 3); g = fbm(9, 4, 8)
e = (n - .5) * 1.5 + (g - .5) * .7                      # crumbling: more of it to the right and at the top
thr = np.clip((xx - .62) / .34, 0, 1) ** 1.4 * .62 - .55
keep = np.clip((e - thr) / .035 + .5, 0, 1)
wear = np.clip((fbm(7, 4, 21) - .27) / .10, 0, 1) * .35 + .65      # small chips everywhere
body = m * keep
rim = np.clip(gf(m * (1 - keep), 3.0) * 2.2, 0, 1) * body        # glowing edge next to what is gone
rim = np.clip(rim * 1.6 - .25, 0, 1) * np.clip((xx - .45) / .2, 0, 1)
# flakes: bits of the letters carried off to the upper right
fl = np.zeros((H, W), np.float32); em = np.zeros((H, W), np.float32)
ys, xs = np.nonzero((m > .5) & (keep < .5))
for i in rng.integers(0, len(ys), 1300):
    t = rng.random() ** 1.7; x = xs[i] + t * 330 + rng.normal(0, 8); y = ys[i] - t * 120 + rng.normal(0, 20) * (.3 + t); r = (1 - t * .75) * rng.uniform(.8, 4.6)
    p = np.array([[x + np.cos(a) * r * rng.uniform(.5, 1.3), y + np.sin(a) * r * rng.uniform(.4, 1.1)] for a in np.linspace(0, 6.28, 7)[:-1]])
    cv2.fillPoly(em if rng.random() < .16 else fl, [np.round(p * 16).astype(np.int32)], float(rng.uniform(.35, 1) * (1 - t * .5)), cv2.LINE_AA, 4)
shade = (.80 + .20 * (1 - yy)) * (.86 + .28 * (fbm(120, 6, 5) - .2)) * wear
bone = np.array([222, 212, 186], np.float32) / 255; ember = np.array([255, 120, 34], np.float32) / 255
col = bone * shade[..., None]; col = col * (1 - rim[..., None]) + ember * rim[..., None]
A = np.maximum(body, np.maximum(fl * .85, em)); isf = (np.maximum(fl, em) > body)[..., None]
col = np.where(isf, np.where((em > fl)[..., None], ember, bone * .72), col)
glow = gf(rim + em * .8, 9) * .55; sh = np.clip(gf(body, 14) * .75, 0, 1)      # soft dark halo keeps it readable on any sky
out = np.zeros((H, W, 4), np.float32); a1 = np.clip(A, 0, 1); bgA = np.clip(sh + glow, 0, 1) * (1 - a1)
bgc = ember * (glow / np.maximum(sh + glow, 1e-4))[..., None]
out[..., 3] = a1 + bgA; out[..., :3] = (col * a1[..., None] + bgc * bgA[..., None]) / np.maximum(out[..., 3:4], 1e-4)
Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
