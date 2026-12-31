"""Stencil digits for the numbers painted on bunker doors: assets/decals/digits.png, ten cells of 120 x 160 px.

    python tools/art_digits.py

White paint with the wear baked into the alpha (chips, scratches, a thinner coat towards the bottom). The game tints
and shears them onto a door (scripts/world/ext/doorsigns.gd).
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
CW, CH = 120, 160
font = ImageFont.truetype(os.path.join(ROOT, 'assets', 'fonts', 'SairaStencilOne-Regular.ttf'), 168)
rng = np.random.default_rng(1957)

def noise(w, h, cell):
    a = rng.random((h // cell + 2, w // cell + 2)).astype(np.float32)
    return np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)).astype(np.float32) / 255

sheet = Image.new('RGBA', (CW * 10, CH), (0, 0, 0, 0))
for d in range(10):
    m = Image.new('L', (CW * 2, CH * 2), 0)
    dr = ImageDraw.Draw(m)
    l, t, r, b = dr.textbbox((0, 0), str(d), font=font)
    sc = min((CW * 2 - 16) / (r - l), (CH * 2 - 16) / (b - t))
    big = Image.new('L', (r - l + 8, b - t + 8), 0)
    ImageDraw.Draw(big).text((4 - l, 4 - t), str(d), font=font, fill=255)
    big = big.resize((int(big.width * sc), int(big.height * sc)), Image.LANCZOS)
    m.paste(big, ((CW * 2 - big.width) // 2, (CH * 2 - big.height) // 2))
    m = m.resize((CW, CH), Image.LANCZOS)
    a = np.asarray(m).astype(np.float32) / 255
    chips = noise(CW, CH, 5) * 0.55 + noise(CW, CH, 14) * 0.45          # flaked paint
    a *= np.clip((chips - 0.25) / 0.1, 0.0, 1.0)
    streak = np.asarray(Image.fromarray((rng.random((2, 14)) * 255).astype(np.uint8)).resize((CW, CH), Image.BICUBIC)).astype(np.float32) / 255
    a *= 0.8 + 0.2 * np.clip((streak - 0.2) / 0.4, 0.0, 1.0)          # runs where water came down the door
    a *= np.linspace(1.0, 0.8, CH)[:, None]
    a *= 0.9
    shade = 0.86 + 0.14 * noise(CW, CH, 9)
    px = np.zeros((CH, CW, 4), np.uint8)
    px[..., 0] = px[..., 1] = px[..., 2] = (255 * shade).astype(np.uint8)
    px[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    sheet.paste(Image.fromarray(px, 'RGBA'), (d * CW, 0))
os.makedirs(os.path.join(ROOT, 'assets', 'decals'), exist_ok=True)
sheet.save(os.path.join(ROOT, 'assets', 'decals', 'digits.png'))
print('digits', sheet.size)
