"""Bag pictures of the clothes that only bosses leave behind: the existing pictures in another cloth or hide.
The weapons, the cap, the wig and the headset have models of their own: tools/art_hands.py <id> --icon <name>.

usage: art_boss_items.py"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'ui', 'icons')
def dye(src, out, col, keep=.0, gain=1.0, lo=.0, scales=0.0, only=None, weave=0.0):
    """col: the colour the cloth takes (0..1), keep: how much of the old colour stays, gain: brightness, scales: horn plates of a hide, weave: threads, only: (r, g, b) test for the part that is dyed"""
    a = np.asarray(Image.open(os.path.join(D, src + '.png')).convert('RGBA')).astype(np.float32) / 255; rgb, al = a[..., :3], a[..., 3:]
    lum = rgb @ np.array([.3, .59, .11]); l = np.clip(lum * gain + lo, 0, 1); h, w = lum.shape; yy, xx = np.mgrid[0:h, 0:w]
    if scales: s = np.abs(np.sin((xx + 2.5 * np.sin(yy * .45)) * .62)) * np.abs(np.sin(yy * .50)); l = l * (1 - scales + scales * 1.5 * s)
    if weave: l = l * (1 - weave * .5 * ((xx + yy) % 4 < 2) - weave * .5 * ((xx - yy) % 6 < 2))
    new = l[..., None] * np.array(col) / max(col) * (1 - keep) + rgb * gain * keep
    m = np.ones_like(l) if only is None else ndimage.gaussian_filter(only(rgb).astype(np.float32), .7)
    o = np.clip(new * m[..., None] + rgb * (1 - m[..., None]), 0, 1); Image.fromarray((np.concatenate([o, al], 2) * 255).astype(np.uint8), 'RGBA').save(os.path.join(D, out + '.png')); print(out)
if __name__ == '__main__':
    brown = lambda c: c[..., 0] > c[..., 2] * 1.35                 # leather and cloth, not the steel and brass on it
    dye('t_overalls', 't_boss_coverall', (.80, .84, .86), gain=1.45, only=lambda c: c[..., 0] > c[..., 2] * 1.25)
    dye('t_leather_armor', 't_boss_cradle', (.80, .62, .56), gain=1.35, keep=.1)
    dye('t_jacket', 't_boss_swaddle', (.88, .82, .66), gain=1.6, weave=.28)
    dye('coat', 't_boss_coat', (.50, .55, .46), gain=.95, only=lambda c: (c[..., 0] < .75) & (c[..., 1] < .55))
    dye('t_leather_reinforced', 't_boss_croc', (.46, .47, .33), gain=.95, lo=.06, scales=.42)
