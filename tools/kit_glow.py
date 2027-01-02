"""Windows with a lamp behind them: takes the renders "<name>_glow" of tools/art_kit.py (job key "glow": only the light the panes give) and
puts them into the game as a second picture of a ship (assets/props/<name>_glow.webp) or a house (assets/roofs/<roof>_glow.webp). The
manifest entry of the thing gets "glow": [numbers of the 24 px strips with light in them]. scripts/world/ext/lit.gd shows them at night.
usage: python -I tools/kit_glow.py <raw dir> [--only a,b] [--fox] [--dark]      (--dark: paint the lenses of --only unlit in the day picture; --fox: no lamp but foxfire in a jar, as in Gruenwehr: pale green)"""
import sys, os, json, glob, re
import numpy as np
from PIL import Image, ImageFilter
Image.MAX_IMAGE_PIXELS = None
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); RAW = sys.argv[1]
only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
FOX = '--fox' in sys.argv; PANE, HALO = ((.66, .95, .60), (.42, 1, .50)) if FOX else ((.96, .70, .38), (1, .62, .28))
if '--dark' in sys.argv:                                     # a lamp that is off by day: its lens in the day picture becomes unlit glass (needs the glow picture in the game)
    for n in only:
        p = os.path.join(ROOT, 'assets/props', n + '.webp'); day = Image.open(p).convert('RGBA'); g = Image.open(p[:-5] + '_glow.webp').convert('L'); m = g.point(lambda v: 255 if v > 90 else 0).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(.8)); b = m.getbbox()
        d = np.asarray(day, np.float32).copy(); Y, X = np.mgrid[0:d.shape[0], 0:d.shape[1]]; u, v = (X - b[0]) / (b[2] - b[0]), (Y - b[1]) / (b[3] - b[1]); r = np.hypot(u - .5, v - .5) * 2
        glass = np.stack([(44 + 26 * (1 - v) + 10 * np.cos(r * 20)) * k for k in (.86, .95, 1.0)], -1) + (np.exp(-((u - .34) / .10) ** 2 - ((v - .34) / .16) ** 2) * 90)[..., None]; w = np.asarray(m, np.float32)[..., None] / 255
        d[..., :3] = d[..., :3] * (1 - w) + glass * w; Image.fromarray(d.clip(0, 255).astype('uint8')).save(p, quality=92, method=6); print('  unlit by day:', n, b)
    sys.exit()
PANE0, HALO0 = PANE, HALO; OTHER = {('bo_cradle', 'bo_mainswitch'): ((1, .30, .18), (1, .14, .07)), ('bo_medplant',): ((.66, .95, .60), (.42, 1, .50)), ('bo_ladle', 'bo_moulds'): ((1, .55, .16), (1, .36, .08))}      # a warning lamp, a pilot lamp, steel
FILES = {'props': os.path.join(ROOT, 'assets/props/manifest.json'), 'roofs': os.path.join(ROOT, 'assets/roofs/manifest.json')}
MAN = {k: json.load(open(f, encoding='utf-8')) for k, f in FILES.items()}
for f in sorted(glob.glob(os.path.join(RAW, '*_glow.png'))):
    n = os.path.basename(f)[:-9]
    if only and n not in only: continue
    if n.startswith('dm_') and n.endswith('_shell'): todo = [('roofs', k) for k in MAN['roofs'] if re.match(n[:-6] + r'(_[a-z]{2,})?_\d+x\d+$', k)]      # one boat in several paints
    elif n in MAN['props']: todo = [('props', n)]
    else:
        c = [k for k in MAN['roofs'] if k.rsplit('_', 1)[0] == n.replace('_shell', '')]
        if len(c) != 1: print('  ! nothing in the game is called', n); continue
        todo = [('roofs', c[0])]
    PANE, HALO = next((c for k, c in OTHER.items() if n.startswith(k)), (PANE0, HALO0))
    for cat, name in todo:
        day = Image.open(os.path.join(ROOT, 'assets', cat, name + '.webp')).convert('RGBA'); me = MAN[cat][name]; s = float(me.get('s', 1)); g = Image.open(f).convert('RGBA')
        A = np.asarray(day.getchannel('A')) > 128; B = np.asarray(g.getchannel('A')) > 128
        def off(dx, dy):                                     # how badly the two outlines fit with this shift
            H, W = min(A.shape[0], B.shape[0] + dy) - max(0, dy), min(A.shape[1], B.shape[1] + dx) - max(0, dx)
            return float(np.mean(A[max(0, dy):max(0, dy) + H:3, max(0, dx):max(0, dx) + W:3] != B[max(0, -dy):max(0, -dy) + H:3, max(0, -dx):max(0, -dx) + W:3]))
        thin = n.startswith(('ts_dn', 'ts_up', 'ts_crag')); ox = oy = 0      # these fade out in the haze: fitted by the origin of the model, and their light thins out with them
        if thin: j = json.load(open(f[:-4] + '.json')); ox, oy = (round(me['anchor'][i] * s - j['anchor'][i]) for i in (0, 1))
        bad, dx, dy = min((off(x, y), x, y) for x in range(ox - 4, ox + 5) for y in range(oy - 4, oy + 5)); assert bad < (.3 if thin else .01), (n, bad, day.size, g.size)
        L = np.zeros((day.height, day.width, 3), np.float32); q = np.asarray(g, np.float32) / 255; q = q[..., :3] * q[..., 3:]
        y0, x0 = max(0, dy), max(0, dx); h, w = min(day.height - y0, q.shape[0] - max(0, -dy)), min(day.width - x0, q.shape[1] - max(0, -dx)); L[y0:y0 + h, x0:x0 + w] = q[max(0, -dy):max(0, -dy) + h, max(0, -dx):max(0, -dx) + w]
        hot = np.clip((L.max(2) - .62) / .36, 0, 1)[..., None]; L *= 1 - hot * (1 - np.array(PANE))      # a pane is a yellow lamp behind dirty glass, not a hole in the night
        m = Image.fromarray((hot[..., 0] * 255).astype('uint8'))
        for r, k in ((4, .20), (15, .16)): L += np.asarray(m.filter(ImageFilter.GaussianBlur(r * s)), np.float32)[..., None] / 255 * k * np.array(HALO)
        if thin: L *= np.asarray(day.getchannel('A'), np.float32)[..., None] / 255
        L[L < .012] = 0; im = Image.fromarray((np.clip(L, 0, 1) * 255).astype('uint8')); st = int(24 * s); v = L.max(2).max(0)
        me['glow'] = [i for i in range((day.width + st - 1) // st) if v[i * st:(i + 1) * st].max() > .05]; p = os.path.join(ROOT, 'assets', cat, name + '_glow.webp'); im.save(p, quality=88, method=5)
        print('%-26s shift %d,%d  %d of %d strips  %d KB' % (name, dx, dy, len(me['glow']), (day.width + st - 1) // st, os.path.getsize(p) // 1024))
json.dump(dict(sorted(MAN['props'].items())), open(FILES['props'], 'w'), indent=0); json.dump(MAN['roofs'], open(FILES['roofs'], 'w'), indent=1)
