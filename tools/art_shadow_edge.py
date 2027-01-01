"""Props whose soft ground shadow is cut off by the lower edge of the picture (a straight line in snow and on light ground): lets the
shadow run out before the edge. Roots and trunks stay. Run: ~/tools/venv/bin/python tools/art_shadow_edge.py    (pictures that are fine are not touched)"""
import json, os
import numpy as np
from PIL import Image
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); N = 64
for k, e in sorted(json.load(open(os.path.join(ROOT, 'assets/props/manifest.json'))).items()):
    p = os.path.join(ROOT, 'assets/props', k + '.png')
    if k.startswith(('k_', 'rk_', 'cl_', 'lk_')) or not os.path.exists(p): continue
    im = Image.open(p).convert('RGBA'); a = np.asarray(im).copy(); al = a[:, :, 3].astype(float)
    if not (20 < (al[-1] > 12).sum() and al[-1].max() < 235): continue
    n = min(N, im.height // 5); t = np.clip(np.arange(n)[::-1] / (n - 1), 0, 1); t = t * t * (3 - 2 * t)       # 1 at the top of the strip, 0 in the last row
    solid = np.clip((al[-n:] - 70) / 110, 0, 1)                                                              # a shadow is never that dense
    al[-n:] = al[-n:] * (t[:, None] * (1 - solid) + solid); a[:, :, 3] = np.clip(al + .5, 0, 255).astype(np.uint8); Image.fromarray(a, 'RGBA').save(p, optimize=True); print(k, n)
