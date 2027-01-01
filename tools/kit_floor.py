#!/usr/bin/env python3
"""The floor of the open kit houses without what stands on it.

The floor picture ("offen") of alder, aspen, dune and solis was cut from a picture of the whole open house: posts and slabs that stand IN the room
or in its doorway were painted flat on the floor, and people stood on top of them. They are in the "front" picture as well, which is only there as
long as nobody is inside. This takes them out of the floor: every upright piece of the front is found in the floor picture and covered with a patch
of the same floor (moved so that the joints of the tiles go on), and the light is matched to the surroundings.
Run once after tools/kit.py for these houses:  ~/tools/venv/bin/python tools/kit_floor.py [--look out.png]"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); P = ROOT + '/assets/props/'
TALL = 110          # px (two to a logical pixel): what goes up so far without a gap is a post, and not a bush

def main():
    M = json.load(open(P + 'manifest.json')); M = M.get('props', M); K = json.load(open(ROOT + '/data/kit.json')); K = K.get('houses', K); look = []
    at = lambda x, z: np.array([(x - z) * 48., (x + z) * 24.])
    for h in ('alder', 'aspen', 'dune', 'solis'):
        for d in 'se':
            k = 'k_%s_%s' % (h, d); e = K[k]; fn = P + k + '_offen.webp'; o = Image.open(fn).convert('RGBA'); O = np.asarray(o).astype(np.float32).copy(); F = np.asarray(Image.open(P + k + '_front.webp').convert('RGBA'))
            part = next(p for p in e['parts'] if p[0].endswith('_front')); mo, mf = M[k + '_offen'], M[k + '_front']; s = mo['s']; tx, tz = part[1] - e['org'][0], part[2] - e['org'][1]
            zero = np.array(mo['anchor']) - at(.5, .5); zf = np.array(mf['anchor']) - at(tx + mf['size'][0] / 2, tz + mf['size'][1] / 2); dx, dy = np.round((zero - zf) * s).astype(int)
            a = np.zeros(O.shape[:2], bool); H, W = a.shape; fa = F[..., 3] > 60
            y0, x0 = max(dy, 0), max(dx, 0); y1, x1 = min(dy + fa.shape[0], H), min(dx + fa.shape[1], W); a[y0:y1, x0:x1] = fa[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
            same = np.abs(O[y0:y1, x0:x1, :3] - F[y0 - dy:y1 - dy, x0 - dx:x1 - dx, :3]).sum(2)[a[y0:y1, x0:x1] & (O[y0:y1, x0:x1, 3] > 200)]
            core = nd.binary_opening(a, np.ones((TALL, 9))); m = nd.binary_dilation(core, np.ones((9, 9)), iterations=1); lab, n = nd.label(m); full = O[..., 3] > 250
            print(k, 'shift', dx, dy, 'same colours %.2f' % (same < 30).mean(), 'pieces', n)
            for i, q in enumerate(nd.find_objects(lab)):
                w, hh = q[1].stop - q[1].start, q[0].stop - q[0].start
                if w > 190: print('   left alone', w, hh); continue          # a whole wall or a garage
                my = slice(max(q[0].start - 14, 0), min(q[0].stop + 14, H)); mx = slice(max(q[1].start - 14, 0), min(q[1].stop + 14, W)); pm = (lab[my, mx] == i + 1) & (O[my, mx, 3] > 0); ring = nd.binary_dilation(pm, np.ones((3, 3)), iterations=10) & ~nd.binary_dilation(m, np.ones((3, 3)))[my, mx] & full[my, mx]
                if pm.sum() == 0: continue
                C = O[my, mx, :3]; ry, rx = np.nonzero(ring); best = (1e18, 0, 0); need = np.nonzero(pm | ring); bad = ~full | nd.binary_dilation(m, np.ones((3, 3)), iterations=3)
                # one joint further along both ways: 96 x 48 px is one tile of a metre
                for sy in range(-420, 421, 2):
                    for sx in range(-700, 701, 2):
                        if abs(sx) < w and abs(sy) < 40: continue
                        Y0, X0 = my.start + sy, mx.start + sx
                        if Y0 < 0 or X0 < 0 or my.stop + sy > H or mx.stop + sx > W: continue
                        if bad[Y0 + need[0][::37], X0 + need[1][::37]].any(): continue
                        df = O[Y0 + ry[::5], X0 + rx[::5], :3] - C[ry[::5], rx[::5]]; df = df - df.mean(0) * .8; c = float((df * df).mean())
                        if c < best[0] and not bad[Y0 + need[0], X0 + need[1]].any(): best = (c, sx, sy)
                if best[0] > 1e17: print('   no patch for', w, hh); continue
                _, sx, sy = best; S = O[my.start + sy:my.stop + sy, mx.start + sx:mx.stop + sx, :3]
                # the light: the difference on the ring, carried softly into the middle
                g = ring.astype(np.float32); D = np.stack([nd.gaussian_filter((C[..., c] - S[..., c]) * g, 22) for c in range(3)], 2) / (nd.gaussian_filter(g, 22)[..., None] + 1e-5)
                f = nd.gaussian_filter(nd.binary_dilation(pm, np.ones((3, 3)), iterations=2).astype(np.float32), 2.)[..., None]; f = np.where(pm[..., None], np.maximum(f, .97), f) * (O[my, mx, 3:] > 0)
                O[my, mx, :3] = C * (1 - f) + np.clip(S + D, 0, 255) * f; print('   piece', w, hh, 'at', q[1].start, q[0].start, 'from', sx, sy, 'cost %.0f' % best[0])
            im = Image.fromarray(O.clip(0, 255).astype(np.uint8), 'RGBA')
            if '--look' in sys.argv: look.append((o, im))
            else: im.save(fn, quality=92, method=6, exact=True)
    if look:
        w, hh = 900, 620; sh = Image.new('RGB', (w * 4, hh * 4), (90, 110, 90))
        for i, pair in enumerate(look):
            for j, im in enumerate(pair): t = im.copy(); t.thumbnail((w - 8, hh - 8)); sh.paste(t, ((i % 2 * 2 + j) * w, i // 2 * hh), t)
        sh.save(sys.argv[sys.argv.index('--look') + 1], quality=90)
if __name__ == '__main__': main()
