"""Cuts a very large picture (tools/art_kit.py) into squares for scripts/world/ext/rig.gd and leaves the empty ones out.
Run: python tools/rig_cut.py <dir> <name> [--mask]     reads <dir>/<name>.png, .json and, if there is one, <name>_glow.png -> assets/rig/<name>_<col>_<row>.webp, assets/rig/<name>.json
--mask: also where there is something in it, one letter for 32 by 32 pixels of the world
--alt x,y x,y x,y ...: a second set of the squares in which something is missing: what lies inside this outline (pixels of the picture) -> <name>_alt_<col>_<row>.webp"""
import sys, os, json
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
D, N = sys.argv[1:3]; CUT = 1024; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'rig'); os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    if f.startswith(N + '_') and f.split('.')[0][len(N) + 1:].replace('glow_', '').replace('alt_', '').replace('_', '').isdigit(): os.remove(os.path.join(OUT, f))
me = json.load(open(f'{D}/{N}.json')); im = Image.open(f'{D}/{N}.png').convert('RGBA'); g = None
if os.path.exists(f'{D}/{N}_glow.png'):
    gm = json.load(open(f'{D}/{N}_glow.json')); g0 = Image.open(f'{D}/{N}_glow.png').convert('RGBA'); g = Image.new('RGB', im.size); o = [round(a - b) for a, b in zip(me['anchor'], gm['anchor'])]; bl = Image.new('RGB', g0.size); bl.paste(g0, (0, 0), g0); g.paste(bl, o)
tiles = []
for y in range(0, im.height, CUT):
    for x in range(0, im.width, CUT):
        t = im.crop((x, y, min(im.width, x + CUT), min(im.height, y + CUT)))
        if t.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox() is None: continue
        t.save(f'{OUT}/{N}_{x // CUT}_{y // CUT}.webp', quality=90, method=6, alpha_quality=95); lit = 0
        if g:
            q = g.crop((x, y, min(im.width, x + CUT), min(im.height, y + CUT)))
            if np.asarray(q).max() > 24: q.save(f'{OUT}/{N}_glow_{x // CUT}_{y // CUT}.webp', quality=88, method=6); lit = 1
        tiles.append([x // CUT, y // CUT, lit])
if '--alt' in sys.argv:
    from PIL import ImageDraw, ImageChops
    P = [tuple(float(v) for v in q.split(',')) for q in sys.argv[sys.argv.index('--alt') + 1:] if ',' in q]; L = Image.new('L', im.size, 255); ImageDraw.Draw(L).polygon(P, fill=0); al = im.copy(); al.putalpha(ImageChops.multiply(im.getchannel('A'), L)); bx = (min(p[0] for p in P), min(p[1] for p in P), max(p[0] for p in P), max(p[1] for p in P))
    for c, r, _ in tiles:
        b = (c * CUT, r * CUT, min(im.width, c * CUT + CUT), min(im.height, r * CUT + CUT))
        if b[2] > bx[0] and b[0] < bx[2] and b[3] > bx[1] and b[1] < bx[3]: al.crop(b).save(f'{OUT}/{N}_alt_{c}_{r}.webp', quality=90, method=6, alpha_quality=95); print('without it:', c, r)
out = {'anchor': me['anchor'], 's': me['s'], 'cut': CUT, 'tiles': tiles}
if '--mask' in sys.argv:
    k = 32 * me['s']; a = np.asarray(im.getchannel('A')); h, w = int(np.ceil(im.height / k)), int(np.ceil(im.width / k)); M = []
    for j in range(h): M.append(''.join('1' if (a[int(j * k):int((j + 1) * k), int(i * k):int((i + 1) * k)] > 90).mean() > .22 else '0' for i in range(w)))
    out['mask'] = M
json.dump(out, open(f'{OUT}/{N}.json', 'w'), indent=0); print(N, im.size, len(tiles), 'squares', sum(os.path.getsize(f'{OUT}/{f}') for f in os.listdir(OUT) if f.startswith(N + '_')) // 1024, 'kB')
