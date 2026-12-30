"""Turn the amber CRT look into green phosphor (Tristan's choice): portraits, screen panel, mutation emblems.
Idempotent: only amber/orange hues are rotated."""
import os, glob, colorsys
import numpy as np
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets')
def conv(path, strength=1.0):
    im = Image.open(path).convert('RGBA'); a = np.asarray(im).astype(np.float32) / 255
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = a[..., :3].max(-1); mn = a[..., :3].min(-1); sat = (mx - mn) / (mx + 1e-6)
    amber = (r >= g) & (g >= b) & (sat > .25)          # hue between red and yellow
    hue_ok = amber & ((g - b) > .35 * (r - b))          # leave pure reds (rust red, blood) alone
    lum = .45 * r + .45 * g + .1 * b
    gr = np.stack([lum * .30, np.minimum(1, lum * 1.12 + .02 * (lum > .05)), lum * .46], -1)
    w = (hue_ok * np.clip((sat - .25) / .25, 0, 1) * strength)[..., None]
    a[..., :3] = a[..., :3] * (1 - w) + gr * w
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path)
for p in glob.glob(ROOT + '/portraits/*.png') + [ROOT + '/ui/screen.png', ROOT + '/ui/tooltip.png'] + glob.glob(ROOT + '/ui/mut/*.png'):
    conv(p)
print('ok')
