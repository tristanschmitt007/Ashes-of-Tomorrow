"""People who have turned to salt, for the drains under Salzthron: made out of the figures of the game itself, so that one sees at once that they were people.
The brine takes the colour away and leaves the folds; crystals grow on whatever points up, icicles of salt hang from whatever points down, and the feet have grown together with the floor.
Run: python tools/art_salt_people.py          -> assets/props/dr_man_<a..h>.webp and their entries in assets/props/manifest.json"""
import json, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); C, S = 432, 3
# name: sheet, column, facing (0 = +x, 2 = +y towards the left of the screen, 1 straight at the camera)
WHO = dict(a=('tp_villager_m_x', 2, 1), b=('tp_villager_f', 19, 1), c=('tp_villager_f_y', 9, 2), d=('tp_villager_m', 0, 2), e=('tp_villager_f_x', 8, 1), f=('tp_scientist', 0, 1), g=('tp_villager_m', 19, 2), h=('tp_villager_f', 0, 0))
def salt(name, sheet, col, row):
    R = random.Random(name); N = np.random.default_rng(ord(name) * 77); im = Image.open(os.path.join(ROOT, 'assets/chars/%s.webp' % sheet)).convert('RGBA').crop((col * C, row * C, col * C + C, row * C + C)); A = np.asarray(im).astype(np.float32) / 255; al = A[..., 3]; l = A[..., :3] @ np.array([.3, .59, .11], np.float32)
    # the folds: what was darker than its surroundings stays darker, however dark the cloth was
    blur = lambda q, r: np.asarray(Image.fromarray(np.uint8(np.clip(q, 0, 1) * 255)).filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255
    w = np.maximum(blur(al, 9), 1e-3); rel = np.clip(l - blur(l * al, 9) / w, -.15, .13); side = np.linspace(.07, -.07, C)[None, :]                          # (the light comes from the upper left, as everywhere)
    grain = N.standard_normal((C // 3, C // 3)); grain = np.kron(grain, np.ones((3, 3)))[:C, :C]; lump = blur(N.random((C, C)), 5) - .5; v = np.clip(.60 + rel * 2.3 + side + .035 * grain + lump * 1.1, .16, .90)
    edge = np.clip(al - np.roll(al, -3, 0), 0, 1) * .0 + np.clip(al - np.roll(al, 4, 0), 0, 1) * .22; v = np.clip(v + edge, 0, .94)
    out = np.dstack([v * .985, v * .965, v * .905, al]); pic = Image.fromarray(np.uint8(out * 255), 'RGBA'); big = Image.new('RGBA', (C, C + 30)); big.paste(pic, (0, 0)); d = ImageDraw.Draw(big); M = al > .5; ys, xs = np.nonzero(M); foot = ys.max()
    def cube(x, y, s, k):
        a = R.uniform(-.5, .5); t = lambda f: tuple(int(255 * min(.96, f * k * q)) for q in (.985, .97, .92)) + (255,); u, w_ = (s * .9, s * (.35 + .2 * a)), (-s * .9, s * (.35 - .2 * a)); p = lambda *q: [(x + i, y + j) for i, j in q]; h = s * 1.1
        d.polygon(p((0, -h), (u[0], u[1] - h), (u[0] + w_[0], u[1] + w_[1] - h), (w_[0], w_[1] - h)), fill=t(.96)); d.polygon(p((w_[0], w_[1] - h), (u[0] + w_[0], u[1] + w_[1] - h), (u[0] + w_[0], u[1] + w_[1]), w_), fill=t(.78)); d.polygon(p((u[0], u[1] - h), (u[0] + w_[0], u[1] + w_[1] - h), (u[0] + w_[0], u[1] + w_[1]), u), fill=t(.55))
    top = [(x, y) for x, y in zip(xs, ys) if y > 2 and not M[y - 2, x]]; bot = [(x, y) for x, y in zip(xs, ys) if y < C - 3 and not M[y + 2, x] and y < foot - 50]
    for x, y in R.sample(bot, min(len(bot), 26)):                                                                                     # what has dripped from sleeves and hems
        n = R.uniform(8, 34); b = R.uniform(1.6, 3.4); d.polygon([(x - b, y - 2), (x + b, y - 2), (x + R.uniform(-.6, .6), y + n)], fill=(214, 210, 197, 255)); d.line([(x - b * .4, y), (x, y + n * .8)], fill=(240, 237, 226, 255), width=1)
    for x, y in R.sample(top, min(len(top), 46)): cube(x, y + 2, R.uniform(2, 5.5), R.uniform(.85, 1))
    for _ in range(70): i = R.randrange(len(xs)); cube(xs[i], ys[i], R.uniform(1.2, 3.2), R.uniform(.8, 1))
    for _ in range(190):                                                                                                               # the feet have grown into the floor
        a, q = R.uniform(0, 6.283), R.random() ** .6; cube(C / 2 + 50 * q * np.cos(a), foot - 9 + 23 * q * np.sin(a) + R.uniform(-14, 0) * (1 - q), R.uniform(2.5, 9) * (1.25 - .75 * q), R.uniform(.72, .98))
    sh = Image.new('RGBA', big.size); ImageDraw.Draw(sh).ellipse((C / 2 - 66, foot - 30, C / 2 + 66, foot + 26), fill=(10, 9, 7, 120)); res = Image.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)), big); bb = res.getbbox()
    res.crop(bb).save(os.path.join(ROOT, 'assets/props/dr_man_%s.webp' % name), quality=92, method=5); return dict(anchor=[round(216 / S - bb[0] / S, 2), round(336 / S - bb[1] / S, 2)], size=[1, 1], height=1.9, s=float(S), edge=[1.0, 1.0])
if __name__ == '__main__':
    p = os.path.join(ROOT, 'assets/props/manifest.json'); m = json.load(open(p))
    for n, (sh, c, r) in WHO.items(): m['dr_man_' + n] = salt(n, sh, c, r); print('dr_man_' + n, m['dr_man_' + n]['anchor'])
    open(p, 'w').write(json.dumps(dict(sorted(m.items())), indent=0, ensure_ascii=False))
