"""Grey and mossy rocks for the cold biomes, from the picture of the layered sandstone block (assets/props/w_rock_sandstone.png):
the same shape in grey stone, once bare and once with moss on what faces up. Orange desert stone beside black alpine
walls looked like a mistake.   usage: python tools/art_rocks.py"""
import os, json
import numpy as np
from PIL import Image
from scipy import ndimage
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); P = os.path.join(ROOT, 'assets', 'props')
src = Image.open(os.path.join(P, 'w_rock_sandstone.png')).convert('RGBA')
a = np.asarray(src).astype(np.float32) / 255; al = a[:, :, 3]
lum = a[:, :, :3] @ np.array([0.30, 0.59, 0.11], np.float32)
m = al > 0.5; lo, hi = np.percentile(lum[m], 2), np.percentile(lum[m], 98); t = np.clip((lum - lo) / (hi - lo), 0, 1)
rng = np.random.default_rng(7)
def noise(s):
    n = ndimage.gaussian_filter(rng.standard_normal(lum.shape), s); return (n - n.min()) / (n.max() - n.min())
def ramp(t_, c0, c1): return np.array(c0)[None, None] * (1 - t_[:, :, None]) + np.array(c1)[None, None] * t_[:, :, None]
grey = ramp(t ** 0.95, (0.070, 0.074, 0.080), (0.47, 0.475, 0.475)) * (0.86 + 0.28 * noise(9))[:, :, None]
# lichen: pale flecks
li = np.clip((noise(3.0) - 0.60) * 8, 0, 1) * np.clip((t - 0.45) * 3, 0, 1); grey = grey * (1 - 0.35 * li[:, :, None]) + np.array((0.50, 0.52, 0.44)) * 0.35 * li[:, :, None]
def save(name, rgb):
    out = np.dstack([np.clip(rgb, 0, 1), al]); Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save(os.path.join(P, name + '.png'))
save('w_rock_grey', grey)
# moss lies on the bright upper faces, thick at their middle, thin towards the breaks
top = ndimage.gaussian_filter(np.clip((t - 0.42) * 3.2, 0, 1), 2.2); k = np.clip((top * (0.35 + 0.95 * noise(7)) - 0.28) * 4.0, 0, 1) * np.clip(ndimage.gaussian_filter(m.astype(np.float32), 1.5) * 2 - 1, 0, 1)
grain = 0.72 + 0.56 * noise(1.1); moss = ramp(np.clip(t * 1.05, 0, 1), (0.050, 0.058, 0.030), (0.262, 0.290, 0.140)) * grain[:, :, None]
save('w_rock_moss', grey * (1 - k[:, :, None]) + moss * k[:, :, None])
mp = os.path.join(P, 'manifest.json'); s = open(mp).read(); man = json.loads(s)
for n in ('w_rock_grey', 'w_rock_moss'): man[n] = dict(man['w_rock_sandstone'])
open(mp, 'w').write(json.dumps(dict(sorted(man.items())), indent=0))
print('done')
