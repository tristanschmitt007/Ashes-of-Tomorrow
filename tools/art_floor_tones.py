#!/usr/bin/env python3
"""The average colour of every ground texture, for scripts/world/ground.gd (tones()).

    python tools/art_floor_tones.py          writes data/floor_tones.json

The game draws the grounds of one map a little towards each other in colour; for that it has to know what colour each
ground is on average, and it cannot ask the graphics card for that in a test without a window. Run again after any
ground texture in assets/floors/ has changed (tests/t_ground.gd compares the file with the textures it finds).
"""
import json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "floors")
OUT = os.path.join(ROOT, "data", "floor_tones.json")

def mean(path):
    im = Image.open(path).convert("RGB").resize((1, 1), Image.BOX)
    return [round(c / 255.0, 3) for c in im.getpixel((0, 0))]

def main():
    rows = {}
    for f in sorted(os.listdir(SRC)):
        base, ext = os.path.splitext(f)
        if ext in (".webp", ".png"): rows[base] = mean(os.path.join(SRC, f))
    lines = ['{', ' "_doc": "Average colour of every ground texture in assets/floors (red, green, blue, 0..1). Written by tools/art_floor_tones.py, read by DB.floor_rgb().",', ' "tones": {']
    keys = sorted(rows)
    for i, k in enumerate(keys):
        lines.append('  %s: %s%s' % (json.dumps(k), json.dumps(rows[k]), "," if i < len(keys) - 1 else ""))
    lines += [' }', '}']
    with open(OUT, "w") as fh: fh.write("\n".join(lines) + "\n")
    print("wrote %d grounds to %s" % (len(rows), os.path.relpath(OUT, ROOT)))

if __name__ == "__main__":
    sys.exit(main())
