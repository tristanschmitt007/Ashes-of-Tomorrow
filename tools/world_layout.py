#!/usr/bin/env python3
"""World layout helper for data/locations/*.json (pixels of assets/ui/worldmap_zones.png, 1500x1250).

  ~/tools/venv/bin/python tools/world_layout.py check            validate every location file (exit code 1 on errors)
  ~/tools/venv/bin/python tools/world_layout.py assign [seed]    give coordinates to entries of data/locations/world.json
                                                                 that have no "x"/"y" yet (existing ones never move)
  ~/tools/venv/bin/python tools/world_layout.py plot OUT.png     plot all locations over the (downscaled) map
  ~/tools/venv/bin/python tools/world_layout.py stats            markdown tables: counts by type and by region

Rules that `check` enforces and `assign` obeys:
  * a location stands on land: not on the sea of the zones picture, not in the margin
  * its region is the region with the nearest centre (data/regions.json "center")
  * at least MIN_DIST px to every other location, at least RESERVED_DIST px to the reserved first-region places
Optional placement hints in an entry without coordinates (removed when coordinates are written):
  "_near": [x, y, radius]   only positions inside that circle      "_coast": true   only positions close to the sea
  "_far": true              as far from every other place as possible (hidden places)
"""
import json, math, os, random, sys
from PIL import Image, ImageDraw

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
MAP = os.path.join(ROOT, 'assets/ui/worldmap_zones.png')      # biome of every map unit, 0 = sea (tools/art_worldmap.py)
PICTURE = os.path.join(ROOT, 'assets/ui/worldmap.webp')
LOC_DIR = os.path.join(ROOT, 'data/locations')
WORLD = os.path.join(LOC_DIR, 'world.json')
MIN_DIST = 16
RESERVED_DIST = 14
MARGIN = 44                       # the dark rim of the map
# places of the first region owned by other files (ARCHITECTURE.md section 8); used when their files do not exist yet
RESERVED = {"eisenheim": (455, 540), "kreuzweg": (512, 528), "rustpit": (486, 566), "bonefield": (424, 508), "bastion_halden": (388, 566), "meridian_quarter": (930, 372), "sage_zoo": (226, 718), "wrackhafen": (452, 269), "gruenwehr": (318, 905)}
TYPES = ["settlement", "town", "camp", "ruin", "dungeon", "bunker", "park", "landmark", "facility", "cave"]
POPULATED = ("settlement", "town")
TYPE_COLOR = {"settlement": (90, 255, 120), "town": (255, 255, 255), "camp": (255, 90, 60), "ruin": (170, 170, 170), "dungeon": (200, 60, 255),
              "bunker": (60, 160, 255), "park": (255, 120, 220), "landmark": (255, 220, 60), "facility": (60, 230, 230), "cave": (160, 100, 40)}

_img = None
def img():
    global _img
    if _img is None: _img = Image.open(MAP).convert('L')
    return _img

def water_px(x, y):
    return img().getpixel((int(x), int(y))) == 0
def is_land(x, y, strict=True):
    """True when (x, y) is a usable place: inside the margin, not in the sea. strict also tests the pixels around it."""
    w, h = img().size
    if x < MARGIN or y < MARGIN or x >= w - MARGIN or y >= h - MARGIN: return False
    pts = [(0, 0)] + ([(3, 0), (-3, 0), (0, 3), (0, -3)] if strict else [])
    for dx, dy in pts:
        if water_px(x + dx, y + dy): return False
    return True
def near_sea(x, y, d=26):
    for k in range(16):
        a = k * math.pi / 8
        px, py = x + math.cos(a) * d, y + math.sin(a) * d
        if 0 <= px < 1500 and 0 <= py < 620 and water_px(px, py): return True
    return False

def regions():
    d = json.load(open(os.path.join(ROOT, 'data/regions.json')))
    return {k: tuple(v["center"]) for k, v in d.items() if "center" in v}
def region_of(x, y, reg=None):
    reg = reg or regions()
    return min(reg, key=lambda k: (reg[k][0] - x) ** 2 + (reg[k][1] - y) ** 2)

def load_all():
    """All location files merged: {id: (entry, file name)}."""
    out = {}
    for f in sorted(os.listdir(LOC_DIR)):
        if not f.endswith('.json'): continue
        for k, v in json.load(open(os.path.join(LOC_DIR, f))).items(): out[k] = (v, f)
    return out

def save_world(d):
    reg = list(regions())
    order = sorted(d, key=lambda k: (reg.index(d[k]["region"]) if d[k].get("region") in reg else 99, TYPES.index(d[k]["type"]) if d[k].get("type") in TYPES else 99, k))
    with open(WORLD, 'w') as f:
        f.write("{\n" + ",\n".join(' %s: %s' % (json.dumps(k), json.dumps(d[k], ensure_ascii=False)) for k in order) + "\n}\n")

def check(verbose=True):
    reg = regions(); allp = load_all(); errs = []
    pts = {k: (v["x"], v["y"]) for k, (v, _) in allp.items() if "x" in v and "y" in v}
    for k, (v, f) in allp.items():
        if k not in pts: errs.append("%s (%s): no coordinates" % (k, f)); continue
        x, y = pts[k]
        if v.get("type") not in TYPES: errs.append("%s: unknown type %r" % (k, v.get("type")))
        if v.get("region") not in reg: errs.append("%s: unknown region %r" % (k, v.get("region")))
        elif region_of(x, y, reg) != v["region"]: errs.append("%s: at %d,%d lies in %s, not in %s" % (k, x, y, region_of(x, y, reg), v["region"]))
        if not is_land(x, y, strict=False): errs.append("%s: %d,%d is water, border or outside the map" % (k, x, y))
        for key in ("name", "desc"):
            if not v.get(key): errs.append("%s: missing %s" % (k, key))
    ids = list(pts)
    for i, a in enumerate(ids):
        for b in ids[i + 1:]:
            d = math.dist(pts[a], pts[b])
            if d < MIN_DIST: errs.append("%s and %s are only %.1f px apart" % (a, b, d))
    for k, (v, f) in allp.items():                                # a town that moves: every mooring is a place like any other
        for x, y in v.get("moorings", []):
            if region_of(x, y, reg) != v["region"] or not is_land(x, y, strict=False): errs.append("%s: its mooring %d,%d is water or in another region" % (k, x, y))
            for a in ids:
                if a != k and math.dist(pts[a], (x, y)) < MIN_DIST: errs.append("%s: its mooring %d,%d is too near %s" % (k, x, y, a))
    for rk, rp in RESERVED.items():
        for a in ids:
            if a == rk or (a in RESERVED and a in pts): continue
            d = math.dist(pts[a], rp)
            if d < RESERVED_DIST: errs.append("%s is only %.1f px from reserved %s" % (a, d, rk))
    if verbose:
        for e in errs: print("  !", e)
        print("locations: %d in %d files, %d problems" % (len(allp), len({f for _, f in allp.values()}), len(errs)))
    return errs

def assign(seed=11):
    rng = random.Random(seed)
    reg = regions()
    d = json.load(open(WORLD))
    fixed = [(v["x"], v["y"]) for v, _ in load_all().values() if "x" in v and "y" in v] + list(RESERVED.values())
    todo = [k for k, v in d.items() if "x" not in v or "y" not in v]
    todo.sort(key=lambda k: (0 if "_near" in d[k] else 1 if d[k].get("_coast") else 3 if d[k].get("_far") else 2))
    cells = {}
    def cell(r):                                   # all usable pixels of a region on a 3 px grid
        if r not in cells:
            cells[r] = [(x, y) for y in range(MARGIN, 1250 - MARGIN, 3) for x in range(MARGIN, 1500 - MARGIN, 3) if region_of(x, y, reg) == r and is_land(x, y)]
        return cells[r]
    for k in todo:
        v = d[k]; cand = cell(v["region"])
        if "_near" in v:
            nx, ny, nr = v["_near"]; cand = [p for p in cand if math.dist(p, (nx, ny)) <= nr]
        if v.get("_coast"):
            c2 = [p for p in cand if near_sea(*p)]
            cand = c2 or cand
        best, best_d = None, -1
        tries = 400 if v.get("_far") else 40      # Mitchell's best candidate: a few random tries, keep the loneliest one
        for _ in range(tries):
            if not cand: break
            p = rng.choice(cand)
            dm = min(math.dist(p, q) for q in fixed)
            # stay off the cell border a little so that places do not hug their neighbours' regions
            if dm > best_d: best, best_d = p, dm
        if best is None or best_d < max(MIN_DIST, RESERVED_DIST) + 2:
            print("  ! no room for", k, "in", v["region"], "(best distance %.1f)" % best_d); continue
        v["x"], v["y"] = int(best[0]), int(best[1])
        for h in ("_near", "_coast", "_far"): v.pop(h, None)
        fixed.append(best)
    save_world(d)
    print("assigned %d of %d" % (sum(1 for k in todo if "x" in d[k]), len(todo)))

def plot(out, scale=0.8):
    reg = regions(); allp = load_all()
    im = Image.open(PICTURE).convert('RGB').resize(img().size); dr = ImageDraw.Draw(im)
    for y in range(0, 1250, 6):                    # region borders
        for x in range(0, 1500, 6):
            r = region_of(x, y, reg)
            if region_of(x + 6, y, reg) != r or region_of(x, y + 6, reg) != r: dr.rectangle([x, y, x + 2, y + 2], fill=(20, 20, 20))
    for k, c in reg.items():
        dr.line([c[0] - 9, c[1], c[0] + 9, c[1]], fill=(0, 0, 0), width=2); dr.line([c[0], c[1] - 9, c[0], c[1] + 9], fill=(0, 0, 0), width=2)
        dr.text((c[0] + 6, c[1] - 16), k, fill=(0, 0, 0))
    for k, p in RESERVED.items():
        if k not in allp: dr.ellipse([p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5], outline=(255, 0, 0), width=2)
    for k, (v, _) in allp.items():
        if "x" not in v: continue
        col = TYPE_COLOR.get(v.get("type"), (255, 0, 0)); x, y = v["x"], v["y"]
        dr.ellipse([x - 5, y - 5, x + 5, y + 5], fill=col, outline=(0, 0, 0))
        if v.get("faction"): dr.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(0, 0, 0))
    for i, (t, col) in enumerate(TYPE_COLOR.items()):
        dr.rectangle([50, 50 + i * 16, 62, 62 + i * 16], fill=col, outline=(0, 0, 0)); dr.text((68, 50 + i * 16), t, fill=(255, 255, 255))
    im = im.resize((int(1500 * scale), int(1250 * scale)), Image.LANCZOS)
    im.save(out); print("plot ->", out)

def stats():
    reg = json.load(open(os.path.join(ROOT, 'data/regions.json'))); allp = load_all()
    print("| Region | " + " | ".join(TYPES) + " | total | populated | dungeons (tier) |"); print("|---|" + "---|" * (len(TYPES) + 3))
    tot = {t: 0 for t in TYPES}; tp = td = 0
    for rk, rv in reg.items():
        row = {t: 0 for t in TYPES}; pop = dun = 0
        for k, (v, _) in allp.items():
            if v.get("region") != rk: continue
            row[v["type"]] += 1; tot[v["type"]] += 1
            pop += v["type"] in POPULATED; dun += "tier" in v
        tp += pop; td += dun
        print("| %s | %s | %d | %d | %d |" % (rv.get("name", rk), " | ".join(str(row[t]) for t in TYPES), sum(row.values()), pop, dun))
    print("| **all** | %s | %d | %d | %d |" % (" | ".join(str(tot[t]) for t in TYPES), sum(tot.values()), tp, td))

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "check": sys.exit(1 if check() else 0)
    elif cmd == "assign": assign(int(sys.argv[2]) if len(sys.argv) > 2 else 11); sys.exit(1 if check() else 0)
    elif cmd == "plot": plot(sys.argv[2] if len(sys.argv) > 2 else "/tmp/a11/world_plot.png")
    elif cmd == "stats": stats()
    else: print(__doc__)
