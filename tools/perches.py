#!/usr/bin/env python3
"""Where a bird can sit: reads the outline of trees, lamps, poles, wrecks, fences and signs and writes data/perches.json.

  {prop picture: [[dx, dy], ...]}   in logical pixels from the middle of the thing's foot; dy is negative (up)

A perch is a spot of the upper outline that is higher than what is beside it and carries a few pixels: the end of a branch,
the head of a lamp, the roof of a wreck. Leafy crowns give only their top. Run it again after one of these pictures changed.
Usage: tools/perches.py [--sheet out.jpg]      (used by scripts/world/ext/critters.gd)
"""
import json, os, sys
import numpy as np
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAN = json.load(open(f"{ROOT}/assets/props/manifest.json"))
BARE = ("dead", "snag", "winter", "broken")
WANT = ("tree_", "g_dead", "g_oak", "g_birch", "g_pine", "g_acacia", "g_joshua", "lamp_post", "w_streetlamp", "w_pole_lamp", "radio_mast", "sign_", "car_wreck", "truck_wreck",
        "w_wreck", "t_car", "w_fence", "fence_wood", "fence_chain", "k_mercy_laterne", "windmill", "tank_wreck", "bus_wreck")

def find(name):
    for e in (".webp", ".png"):
        p = f"{ROOT}/assets/props/{name}{e}"
        if os.path.exists(p): return p
    return None

def perches(name, me):
    p = find(name)
    if p is None: return []
    im = Image.open(p).convert("RGBA"); k = float(me.get("s", 1))
    a = np.asarray(im)[..., 3] > 120; h, w = a.shape
    top = np.where(a.any(0), a.argmax(0), h + 999).astype(float)            # the first row with something in it, per column
    ax, ay = me["anchor"][0]*k, me["anchor"][1]*k
    tree = name.startswith(("tree_", "g_")); bare = any(b in name for b in BARE)
    foot = (me["size"][0]+me["size"][1])*12*k                                # the near corner of the footprint lies this far below the middle
    half = max(1, int(1.6*k)); need = 3.0*k; gap = int((20 if tree else 26)*k); most = (6 if bare else 2) if tree else 4
    cand = []
    for x in range(half+1, w-half-1):
        seg = top[x-half:x+half+1]
        if seg.max() > h: continue
        if seg.max()-seg.min() > need: continue                              # too steep or too thin to stand on
        y = top[x]; near = top[max(0, x-int(9*k)):x+int(9*k)+1]
        if y > near.min()+1.5*k: continue                                    # not the highest thing around
        up = (ay-y)/k
        if up < 0.6*58.8: continue                                           # too low
        if tree and not bare and y > top.min()+h*.1: continue                # leaves: only the top of the crown
        cand.append((y, x))
    cand.sort(); out = []
    for y, x in cand:
        if all(abs(x-q) >= gap for _, q in out): out.append((y, x))
        if len(out) >= most: break
    return [[round((x-ax)/k, 1), round((y-ay)/k, 1)] for y, x in out]

def main():
    res = {}
    for n in sorted(MAN):
        if not n.startswith(WANT) or "anchor" not in MAN[n]: continue
        r = perches(n, MAN[n])
        if r: res[n] = r
    with open(f"{ROOT}/data/perches.json", "w") as f:
        f.write("{\n" + ",\n".join(f'"{k}": {json.dumps(v)}' for k, v in res.items()) + "\n}\n")
    print(len(res), "pictures,", sum(map(len, res.values())), "perches")
    if "--sheet" in sys.argv:
        cells = []
        for n, r in res.items():
            im = Image.open(find(n)).convert("RGBA"); k = float(MAN[n].get("s", 1)); ax, ay = MAN[n]["anchor"]
            bg = Image.new("RGB", im.size, (96, 92, 78)); bg.paste(im, (0, 0), im)
            from PIL import ImageDraw
            d = ImageDraw.Draw(bg)
            for x, y in r: d.ellipse([(x+ax-4)*k, (y+ay-4)*k, (x+ax+4)*k, (y+ay+4)*k], fill=(255, 60, 30))
            bg.thumbnail((220, 220)); cells.append(bg)
        W = 9; o = Image.new("RGB", (W*224, (len(cells)+W-1)//W*224))
        for i, c in enumerate(cells): o.paste(c, (i % W*224, i//W*224))
        o.save(sys.argv[sys.argv.index("--sheet")+1], quality=80)
main()
