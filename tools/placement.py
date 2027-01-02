"""Placement lint: does everything stand where somebody would have put it?
Run: ~/tools/venv/bin/python tools/placement.py [map ids | --dir DIR] [--rule R] [--list] [--max N]
     no arguments = every hand-made map in data/maps (with data/map_adds merged in), exit code 1 when a rule fails.
     --dir DIR    = every *.json in DIR (generated places written by tests/dump_maps.gd), summary per generator.
The rules come from mistakes the owner pointed at in screenshots. Each one is about how the place looks from the
camera (+x is screen right-down, +y is screen left-down, so "in front of" means larger x + y):
  plant_at_wall   a tree or a tall bush grows within a tile of a house wall, or right in front of a house
  sign_covered    a sign, a notice board or a clock is hidden by something that stands in front of it
  sign_crowded    a sign or a lamp stands directly beside a car, or a notice board has no free ground in front
  plant_on_road   a tree or a bush on a road, a path or a paved floor
  tall_at_path    a mast, a tank or a tower stands on a path or directly at its edge
  lone_bench      a bench outdoors with nothing to sit at: no wall or fence behind it, no fire, well, table or board near ("view": true on it = the view is the point)
  wrong_way       a cupboard, a desk or a machine with a front stands at a wall and cannot turn its back to it
  off_the_wall    a cupboard, a fridge or a shelf inside a house that does not stand against a wall
  indoors_out     furniture that belongs under a roof stands outside on soil
  pumps_bare      fuel pumps without a paved island under them
  plant_indoors   a tree or a bush inside a building
  chair_lost      a chair with nothing to sit at (no table, desk, stove, bed within two tiles) and no wall behind it
  bench_lost      the same for a bench inside a building (four and more together are rows for an audience)
  front_blocked   something stands directly in front of a cupboard, a shelf, a fridge, a desk or a control panel (a chair at a desk is fine)
  desk_bare       a desk nobody can sit at: no chair anywhere at it
  rock_on_road    a boulder on a road or on a paved floor somebody has to walk over
"""
import json, os, sys, glob, re
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PROPS = json.load(open(os.path.join(ROOT, 'assets/props/manifest.json')))
ROOFS = json.load(open(os.path.join(ROOT, 'assets/roofs/manifest.json')))
BUILD = json.load(open(os.path.join(ROOT, 'data/buildings.json')))
NATURE = json.load(open(os.path.join(ROOT, 'data/props.json')))            # what can be walked through although it stands there

SOIL = {"dirt", "grass_dry", "mud", "ash", "sand", "sand_wet", "farmland", "swamp_mud", "heather_ground", "leaf_litter", "forest_floor", "orchard_grass",
        "grass_lush", "meadow", "moss", "snow", "salt_flat", "glass_ground", "rock", "alpine_rock", "rubble"}
PAVED = {"gravel", "cobble", "asphalt", "concrete", "concrete_cracked"}
LAID = {"tiles_clinic", "tiles_dark", "carpet_red", "wood_planks", "metal_plate", "deck_steel", "metal_grate", "mall_terrazzo", "mall_lino", "mall_carpet", "mall_parquet", "mall_play"}
RULES = ["plant_at_wall", "sign_covered", "sign_crowded", "plant_on_road", "tall_at_path", "lone_bench", "wrong_way", "off_the_wall", "indoors_out", "pumps_bare", "plant_indoors", "chair_lost", "bench_lost", "front_blocked", "desk_bare", "rock_on_road"]

def base(n): return n[:-2] if n.endswith("_r") and n[:-2] in PROPS else n
def height(n): return float(PROPS.get(n, {}).get("height", 1.0))
TREE_RE = re.compile(r"^(tree_|g_oak|g_birch|g_pine|g_acacia|g_joshua|g_dead_|g_sapling|bush_desert_tree|bush_hazel)")
def is_tree(n): return bool(TREE_RE.match(n))
def is_bush(n): return (n.startswith("bush_") or n.startswith("g_bush_") or n in ("reed_clump", "g_reeds")) and not is_tree(n) and height(n) >= 1.1
def is_plant(n): return is_tree(n) or is_bush(n)
def is_sign(n): return n.startswith("sign_") or n in ("notice_board", "wall_clock_post")
def is_vehicle(n): return "wreck" in n or n in ("t_car", "w_tow_truck", "w_camper_bus", "cargo_container")
def is_lamp(n): return n in ("lamp_post", "w_streetlamp", "w_pole_lamp", "w_streetlamp_broken")
TALL = {"radio_mast", "windmill_small", "w_windpump", "w_watertower", "water_tank", "t_tower", "w_purifier"}
WALLFURN = {"fridge", "w_fridge", "shelf", "shelf_empty", "locker", "medical_cabinet", "f_wardrobe", "f_dresser_kitchen", "f_pantry_blue", "f_locker_green", "f_lockers_blue",
            "f_lockers_red", "f_tool_cabinet", "server_rack", "w_vending", "g_vending", "w_jukebox", "safe", "stove", "sink", "toilet", "f_sideboard", "fuse_box", "lever_panel"}
INDOOR = {"bed", "bed_hospital", "fridge", "w_fridge", "shelf", "shelf_empty", "locker", "medical_cabinet", "stove", "sink", "toilet", "desk", "desk_terminal", "operating_table",
          "server_rack", "f_wardrobe", "f_dresser_kitchen", "f_pantry_blue", "f_locker_green", "f_lockers_blue", "f_lockers_red", "f_sideboard", "f_desk_metal", "w_jukebox",
          "console", "printer_terminal", "t_pc", "safe", "iv_stand", "f_trolley_med"}
FOCUS = {"campfire", "fire_barrel", "well", "w_well", "table", "table_round", "notice_board", "market_stall", "market_stall_b", "t_stall", "t_stall_r", "statue_broken",
         "w_barrel_stove", "cooking_pot", "f_table_round", "f_table_trestle", "f_table_drawer", "f_table_diner", "f_table_folding", "w_phonebooth", "w_vending",
         "g_vending", "gw_table_x", "gw_sign_leaves", "gw_kiln", "t_carousel", "t_ferris", "grave_marker", "water_pump", "w_purifier", "sign_stop"}
SHELTER = {"tent", "shack_wall_junk", "t_stall", "t_stall_r", "market_stall", "market_stall_b", "cargo_container", "w_camper_bus", "truck_wreck"}

# ---------------------------------------------------------------- which way furniture faces (the same rule as scripts/systems/facing.gd)
_F = json.load(open(os.path.join(ROOT, 'data/facing.json')))
FACING = {k: v for k, v in _F.items() if isinstance(v, list) and k[0] != "_"}
SEATS = set(_F["_seats"]); BENCHES = set(_F["_benches"]); DESKLIKE = set(_F["_desks"])
CUPBOARDS = set(_F["_fronts"]); DESKS = set(_F["_chairs_at"])
ROCKS = {"rock_small", "rock_large", "g_rock", "boulder", "rock_pile"}
DIRS = {"+y": (0, 1), "+x": (1, 0), "-y": (0, -1), "-x": (-1, 0)}
def sort_of(n):
    """2 = something one sits down at, 1 = something one sits and looks at, 0 = neither (kind() in scripts/systems/facing.gd)."""
    ks = (n, n[:-2] if n.endswith(("_r", "_x", "_y")) else n)
    return 2 if any(k in _F["_tables"] for k in ks) else 1 if any(k in _F["_focus"] for k in ks) else 0
def seat(x, y, sort):
    """Which way a chair on this tile looks: seat() in scripts/systems/facing.gd."""
    for k, far in ((2, 1), (2, 2), (1, 1), (1, 2)):
        best = ""; bs = 0.0
        for c, d in DIRS.items():
            if sort(x + d[0] * far, y + d[1] * far) != k: continue
            sc = 1.0 + sum(.3 for o in (1, -1) if sort(x + d[0] * far + d[1] * o, y + d[1] * far + d[0] * o) == k) + (.05 if c[0] == "+" else 0)
            if sc > bs: bs = sc; best = c
        if best: return best
    return ""
def bench_to(x, y, w, h, sort):
    for k, far in ((2, 1), (2, 2), (1, 1), (1, 2)):
        for c, d in DIRS.items():
            if (w > h) != (d[1] != 0): continue
            if any(sort(x + (i if w > h else 0) + d[0] * far, y + (0 if w > h else i) + d[1] * far) == k for i in range(max(w, h))): return c
    return ""
def desk_to(x, y, w, h, chair):
    for far in (1, 2):
        for c, d in DIRS.items():
            for k in range(w if d[1] else h):
                tx = x + (k if d[1] else 0) + (d[0] * far if d[0] < 0 else d[0] * (w - 1 + far)); ty = y + (0 if d[1] else k) + (d[1] * far if d[1] < 0 else d[1] * (h - 1 + far))
                if chair(tx, ty): return c
    return ""
SUF = ["", "_r", "_back", "_r_back"]
def _side(x, y, sz, d, wall):
    if d[0]: ts = [(x + sz[0] if d[0] > 0 else x - 1, y + j) for j in range(sz[1])]
    else: ts = [(x + i, y + sz[1] if d[1] > 0 else y - 1) for i in range(sz[0])]
    n = sum(1 for t in ts if wall(*t))
    return 2 if n == len(ts) else (1 if n else 0)
def face_score(code, x, y, sz, wall):
    W = [0.0, 2.0, 4.0]
    if code in ("+x", "-x", "+y", "-y"):
        d = (1 if code == "+x" else -1 if code == "-x" else 0, 1 if code == "+y" else -1 if code == "-y" else 0)
        back = _side(x, y, sz, (-d[0], -d[1]), wall); front = _side(x, y, sz, d, wall)
        return W[back] - W[front] + (.5 if code[0] == "+" else 0), back
    if code in ("x", "y"):
        d = (1, 0) if code == "x" else (0, 1)
        a = _side(x, y, sz, d, wall); b = _side(x, y, sz, (-d[0], -d[1]), wall)
        return W[max(a, b)] - (4.0 if a == 2 and b == 2 else 0) + .5, max(a, b)
    if code == "cam":
        back = max(_side(x, y, sz, (-1, 0), wall), _side(x, y, sz, (0, -1), wall))
        return W[back] + .5, back
    return -99.0, 0
def face_pick(prop, r, x, y, wall, face=""):
    """(picture, back) as the game will draw it: back 2 = the whole back stands against a wall."""
    cur = prop + "_r" if r and prop + "_r" in PROPS else prop
    f = FACING.get(prop)
    if f is None or cur not in PROPS: return cur, 2
    cs = PROPS[cur].get("size", [1, 1]); best = cur; bs = -99.0; bb = 0
    for i, code in enumerate(f[:4]):
        nm = prop + SUF[i]
        if not code or nm not in PROPS or PROPS[nm].get("size", [1, 1]) != cs: continue
        sc, back = face_score(code, x, y, cs, wall)
        if face and code == face: return nm, back
        if nm == cur: sc += .25
        if sc > bs: bs = sc; best = nm; bb = back
    return best, bb

_BOX = {}; _ALPHA = {}
def _alpha(kind, n):
    """Opaque mask of a picture at one cell per logical pixel, and its anchor (cached)."""
    key = (kind, n)
    if key in _ALPHA: return _ALPHA[key]
    e = (PROPS if kind == "props" else ROOFS).get(n); out = None
    if e and "anchor" in e:
        for ext in (".png", ".webp"):
            p = os.path.join(ROOT, "assets", kind, n + ext)
            if os.path.exists(p):
                from PIL import Image
                import numpy as np
                im = Image.open(p).convert("RGBA").getchannel("A"); s = float(e.get("s", 1))
                if s != 1: im = im.resize((max(1, int(im.width / s)), max(1, int(im.height / s))), Image.BILINEAR)
                out = (np.asarray(im) > 60, float(e["anchor"][0]), float(e["anchor"][1]))
                break
    _ALPHA[key] = out
    return out

def sprite_box(n):
    """(x0, y0, x1, y1) of the opaque part of the picture in logical pixels, relative to the anchor (cached)."""
    if n in _BOX: return _BOX[n]
    a = _alpha("props", n); out = None
    if a is not None:
        import numpy as np
        ys, xs = np.nonzero(a[0])
        if len(xs): out = (xs.min() - a[1], ys.min() - a[2], xs.max() + 1 - a[1], ys.max() + 1 - a[2])
    _BOX[n] = out
    return out

def covered(mask_a, org_a, win, mask_b, org_b):
    """Share of the opaque pixels of picture a inside the screen window `win` that picture b covers. org = screen position of the picture's top-left."""
    import numpy as np
    x0 = int(max(win[0], org_a[0], org_b[0])); y0 = int(max(win[1], org_a[1], org_b[1]))
    x1 = int(min(win[2], org_a[0] + mask_a.shape[1], org_b[0] + mask_b.shape[1])); y1 = int(min(win[3], org_a[1] + mask_a.shape[0], org_b[1] + mask_b.shape[0]))
    wx0 = int(max(win[0], org_a[0])); wy0 = int(max(win[1], org_a[1])); wx1 = int(min(win[2], org_a[0] + mask_a.shape[1])); wy1 = int(min(win[3], org_a[1] + mask_a.shape[0]))
    if wx1 <= wx0 or wy1 <= wy0: return 0.0
    tot = int(mask_a[wy0 - int(org_a[1]):wy1 - int(org_a[1]), wx0 - int(org_a[0]):wx1 - int(org_a[0])].sum())
    if tot == 0 or x1 <= x0 or y1 <= y0: return 0.0
    a = mask_a[y0 - int(org_a[1]):y1 - int(org_a[1]), x0 - int(org_a[0]):x1 - int(org_a[0])]
    b = mask_b[y0 - int(org_b[1]):y1 - int(org_b[1]), x0 - int(org_b[0]):x1 - int(org_b[0])]
    return float((a & b).sum()) / tot

def w2s(x, y): return ((x - y) * 48.0, (x + y) * 24.0)

class M:
    def __init__(self, d):
        self.d = d; self.w = int(d["w"]); self.h = int(d["h"]); self.id = d.get("id", "?")
        fk = d.get("floor_key", {}); wk = d.get("wall_key", {})
        self.fl = [[fk.get(c, "") for c in row.ljust(self.w)] for row in d.get("floor", [])]
        self.wl = [[wk.get(c, "") for c in row.ljust(self.w)] for row in d.get("walls", [])]
        self.low = set()
        for bx, by, bw, bh, kind in d.get("blocks", []):            # the walls inside a house of the city kit
            if kind != 1:                                           # a parapet: nothing hides behind it, but a cupboard may lean on it
                self.low |= {(i, j) for j in range(by, by + bh) for i in range(bx, bx + bw)}; continue
            for j in range(by, by + bh):
                for i in range(bx, bx + bw):
                    if 0 <= j < len(self.wl) and 0 <= i < len(self.wl[j]) and self.wl[j][i] == "": self.wl[j][i] = "block"
        self.outdoor = bool(d.get("outdoor", True))
        self.props = []
        self.doors = set()
        self.sit_at = {}                                                    # tile -> 2 a table, 1 a stove, -1 a chair (map_view.gd: _find_seats)
        for p in d.get("props", []):
            n = p.get("prop", ""); k = -1 if base(n) in SEATS else sort_of(n)
            if not k or "lift" in p: continue
            sz = PROPS.get(n + "_r" if int(p.get("r", 0)) == 1 and n + "_r" in PROPS else n, {}).get("size", [1, 1])
            for j in range(sz[1]):
                for i in range(sz[0]):
                    t = (int(p["x"]) + i, int(p["y"]) + j)
                    if k > self.sit_at.get(t, -2): self.sit_at[t] = k
        sort = lambda x, y: self.sit_at.get((x, y), 0)
        for p in d.get("props", []):
            if "door" in p: self.doors.add((int(p["x"]), int(p["y"])))
            if "prop" not in p: continue
            n = p["prop"]; r = int(p.get("r", 0))
            pic = n + "_r" if r and n + "_r" in PROPS else n
            if n != base(n) and base(n) in FACING: r = 1      # a map may name the turned picture outright
            n = base(n)
            back = 2
            if n in FACING and "state_sprite" not in p:
                x, y = int(p["x"]), int(p["y"]); to = str(p.get("face", "")); sz = PROPS.get(pic, {}).get("size", [1, 1])
                if not to and n in DESKLIKE: to = desk_to(x, y, sz[0], sz[1], lambda tx, ty: sort(tx, ty) == -1)
                code = seat(x, y, sort) if n in SEATS and not to else ""
                if code and n + SUF[FACING[n].index(code)] in PROPS: pic = n + SUF[FACING[n].index(code)]
                else: pic, back = face_pick(n, r, x, y, lambda tx, ty: self.wall(tx, ty) != "", to)
            sw, sh = PROPS.get(pic, {}).get("size", [1, 1])
            if p.get("lint") is False: sw, sh = PROPS.get(pic, {}).get("size", [1, 1]); self.quiet = getattr(self, "quiet", []) + [(int(p["x"]), int(p["y"]))]
            self.props.append(dict(n=n, pic=pic, back=back, x=int(p["x"]), y=int(p["y"]), w=sw, h=sh, src=p, solid=p.get("solid", NATURE.get(n, {}).get("solid", not p.get("flat", False))), shell=bool(p.get("sh"))))
        self.zones = [z for z in d.get("zones", []) if all(k in z for k in "xywh")]
        self.roofed = [z for z in self.zones if z.get("roof") or z.get("indoor")]
        self.shells = [z for z in self.zones if str(z.get("roof", "")).startswith("tb_")]
        self.rooms = [z for z in self.zones if z.get("roof") and not str(z.get("id", "")).endswith("_shell")] + [z for z in self.zones if z.get("indoor")]
        self.occ = {}
        for p in self.props:
            for j in range(p["h"]):
                for i in range(p["w"]): self.occ.setdefault((p["x"] + i, p["y"] + j), []).append(p)
    def floor(self, x, y): return self.fl[y][x] if 0 <= y < len(self.fl) and 0 <= x < len(self.fl[y]) else ""
    def wall(self, x, y): return self.wl[y][x] if 0 <= y < len(self.wl) and 0 <= x < len(self.wl[y]) else ""
    def in_zone(self, x, y, zs, grow=0):
        for z in zs:
            if z["x"] - grow <= x < z["x"] + z["w"] + grow and z["y"] - grow <= y < z["y"] + z["h"] + grow: return z
        return None
    def tiles(self, p): return [(p["x"] + i, p["y"] + j) for j in range(p["h"]) for i in range(p["w"])]
    def rect(self, p):
        b = sprite_box(p["pic"])
        if b is None: return None
        cx, cy = w2s(p["x"] + p["w"] * .5, p["y"] + p["h"] * .5)
        return (cx + b[0], cy + b[1], cx + b[2], cy + b[3])
    def depth(self, p): return p["x"] + p["w"] * .5 + p["y"] + p["h"] * .5
    def pic(self, p):
        """(mask, screen x, screen y of the top-left) of a prop's picture."""
        a = _alpha("props", p["pic"])
        if a is None: return None
        cx, cy = w2s(p["x"] + p["w"] * .5, p["y"] + p["h"] * .5)
        return (a[0], (cx - a[1], cy - a[2]))
    def roof_pic(self, z):
        rn = "%s_%dx%d" % (z.get("roof"), z["w"], z["h"])
        a = _alpha("roofs", rn)
        if a is None: return None
        ox, oy = w2s(z["x"], z["y"])
        return (a[0], (ox - a[1], oy - a[2]))
    def house_wall(self, x, y):
        """A wall tile that belongs to a roofed building (not a palisade or a ruin's loose wall)."""
        return self.wall(x, y) != "" and self.in_zone(x, y, self.roofed) is not None

def overlap(a, b):
    w = min(a[2], b[2]) - max(a[0], b[0]); h = min(a[3], b[3]) - max(a[1], b[1])
    return w * h if w > 0 and h > 0 else 0.0

def crown(p, m):
    """The part of a plant that hides things: the upper two thirds of a tree, all of a bush."""
    r = m.rect(p)
    if r is None: return None
    if is_tree(p["n"]): return (r[0], r[1], r[2], r[1] + (r[3] - r[1]) * .62)
    return r

def on_way(m, x, y):
    """A gravel or cobbled way somebody walks or drives: at most seven tiles wide and much longer than that."""
    if m.floor(x, y) not in PAVED: return False
    def run(dx, dy):
        n = 1
        for s in (1, -1):
            k = 1
            while k < 24 and m.floor(x + dx * k * s, y + dy * k * s) in PAVED: k += 1
            n += k - 1
        return n
    a = run(1, 0); b = run(0, 1)
    return min(a, b) <= 7 and max(a, b) >= 2.5 * min(a, b)

def lint(d):
    m = M(d); out = []
    def add(rule, p, msg, culprit=None):
        if p["src"].get("lint") is False or (culprit or p)["src"].get("lint") is False: return      # placed like this on purpose (the map script says why)
        out.append((rule, p["x"], p["y"], p["n"], msg, id((culprit or p)["src"])))
    m.by_id = {id(p["src"]): p["src"] for p in m.props}
    sort = lambda x, y: m.sit_at.get((x, y), 0)
    beside = lambda ts: [(t[0] + dx, t[1] + dy) for t in ts for dx, dy in DIRS.values() if (t[0] + dx, t[1] + dy) not in ts]
    solid = lambda t: m.wall(*t) != "" or t in m.low
    for p in m.props:
        n = p["n"]; ts = m.tiles(p)
        if n in SEATS and "face" not in p["src"] and not seat(p["x"], p["y"], sort) and not any(solid(t) for t in beside(ts)): add("chair_lost", p, "nothing to sit at and no wall behind it")
        if n in BENCHES and (not m.outdoor or m.in_zone(p["x"], p["y"], m.rooms)) and not p["src"].get("view") and not any(solid(t) for t in beside(ts)) and not bench_to(p["x"], p["y"], p["w"], p["h"], sort) and len({id(q["src"]) for dx in range(-6, 7) for dy in range(-6, 7) for q in m.occ.get((p["x"] + dx, p["y"] + dy), []) if q["n"] in BENCHES}) < 4: add("bench_lost", p, "stands free in the room")
        if n in DESKS and not any(q["n"] in SEATS for dx in range(-2, p["w"] + 2) for dy in range(-2, p["h"] + 2) for q in m.occ.get((p["x"] + dx, p["y"] + dy), [])): add("desk_bare", p, "no chair at it")
        if n in CUPBOARDS:
            code = next((c for c, sf in zip(FACING.get(n, []), SUF) if n + sf == p["pic"]), "")
            d = DIRS.get(code)
            if d:
                fr = [(t[0] + d[0], t[1] + d[1]) for t in ts if (t[0] + d[0], t[1] + d[1]) not in ts]
                hid = [q for t in fr for q in m.occ.get(t, []) if q is not p and q["solid"] and not q["src"].get("lift") and height(q["pic"]) > .25 and q["n"] not in SEATS and "door" not in q["src"] and not q["n"].startswith("door")]
                if hid: add("front_blocked", p, "%s at %d,%d stands before it" % (hid[0]["n"], hid[0]["x"], hid[0]["y"]))
                elif all(solid(t) for t in fr): add("front_blocked", p, "its front is a wall")
        if n in ROCKS and p["solid"] and not p["shell"] and "name" not in p["src"] and (on_way(m, p["x"], p["y"]) or m.floor(p["x"], p["y"]) in LAID or m.floor(p["x"], p["y"]) in PAVED and m.floor(p["x"], p["y"]) != "gravel"): add("rock_on_road", p, "on %s" % m.floor(p["x"], p["y"]))
    if not m.outdoor:
        for p in m.props:
            if is_tree(p["n"]): add("plant_indoors", p, "a tree underground")
        return out
    road = lambda x, y: m.floor(x, y) in PAVED
    def run(x, y, dx, dy):
        k = 1
        while k < 12 and road(x + dx * k, y + dy * k): k += 1
        j = 1
        while j < 12 and road(x - dx * j, y - dy * j): j += 1
        return k + j - 1
    def is_path(x, y):
        """A paved strip at most three tiles wide that runs on for a while: somebody walks here."""
        if not road(x, y): return False
        a = run(x, y, 1, 0); b = run(x, y, 0, 1)
        if min(a, b) > 3 or max(a, b) < 6: return False
        # narrow all along, not the one narrow spot where a stray patch of concrete touches a yard
        dx, dy = (1, 0) if a >= b else (0, 1); n = 1
        for sgn in (1, -1):
            k = 1
            while k < 8 and road(x + dx * k * sgn, y + dy * k * sgn) and run(x + dx * k * sgn, y + dy * k * sgn, dy, dx) <= 3: k += 1
            n += k - 1
        return n >= 6
    signs = [p for p in m.props if is_sign(p["n"])]
    for p in m.props:
        n = p["n"]; ts = m.tiles(p)
        if p["shell"]: continue
        # ---- plants and houses
        if is_plant(n):
            if m.in_zone(p["x"], p["y"], m.rooms) and not any("greenhouse" in str(z.get("roof", "")) or "greenhouse" in str(z.get("id", "")) or str(z.get("kind", "")) == "greenhouse" for z in [m.in_zone(p["x"], p["y"], m.rooms)]):
                z = m.in_zone(p["x"], p["y"], m.rooms)
                if m.floor(p["x"], p["y"]) in LAID: add("plant_indoors", p, "inside %s" % z.get("name", z.get("id")))
            elif m.in_zone(p["x"], p["y"], m.shells): pass          # inside a shell footprint: handled by the shell's own plan
            else:
                near = any(m.house_wall(p["x"] + dx, p["y"] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1))
                front = is_tree(n) and any(m.house_wall(p["x"] - k, p["y"]) or m.house_wall(p["x"], p["y"] - k) for k in (2,))
                if near: add("plant_at_wall", p, "touches a house wall")
                elif front: add("plant_at_wall", p, "stands right in front of a house")
                elif m.in_zone(p["x"], p["y"], m.shells, 1) and not m.in_zone(p["x"], p["y"], m.shells): add("plant_at_wall", p, "touches a building")
            if m.floor(p["x"], p["y"]) in LAID and not m.in_zone(p["x"], p["y"], m.rooms): add("plant_on_road", p, "on %s" % m.floor(p["x"], p["y"]))
            elif road(p["x"], p["y"]) and p["solid"] and is_path(p["x"], p["y"]): add("plant_on_road", p, "blocks a path (%s)" % m.floor(p["x"], p["y"]))
        # ---- tall things and paths
        if n in TALL and n != "t_tower":
            def strip(t, dx, dy):
                k = 0
                while k < 8 and road(t[0] + dx * (k + 1), t[1] + dy * (k + 1)): k += 1
                return k
            on = [t for t in ts if is_path(*t)]
            edge = [t for t in ts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (t[0] + dx, t[1] + dy) not in ts and is_path(t[0] + dx, t[1] + dy)]
            if on or edge: add("tall_at_path", p, "on the path" if on else "at the edge of the path")      # a narrow way somebody walks, not a yard or a square
        # ---- benches
        if n == "bench" and not p["src"].get("view") and not m.in_zone(p["x"], p["y"], m.rooms):
            back = any(m.in_zone(t[0], t[1], m.shells, 1) for t in ts) or any(m.wall(t[0] + dx, t[1] + dy) != "" or any(q is not p and (q["n"].startswith(("fence", "gw_edge", "gw_rail", "gw_trunk")) or q["n"] in ("sandbags", "barricade", "shack_wall_junk")
                       or q["w"] * q["h"] >= 4 and height(q["pic"]) >= 2.0 and q["solid"] and "wreck" not in q["n"]) for q in m.occ.get((t[0] + dx, t[1] + dy), []))
                       for t in ts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            focus = any(q["n"] in FOCUS or is_tree(q["n"]) and height(q["n"]) >= 4 for dx in range(-3, 4) for dy in range(-3, 4) for t in ts[:1] for q in m.occ.get((t[0] + dx, t[1] + dy), []))
            if not back and not focus: add("lone_bench", p, "nothing behind it and nothing to sit at")
        # ---- furniture
        if (n in WALLFURN or n in FACING) and m.in_zone(p["x"], p["y"], m.rooms) and m.floor(p["x"], p["y"]) not in SOIL and p["back"] != 2:
            at_wall = any(m.wall(t[0] + dx, t[1] + dy) != "" or (t[0] + dx, t[1] + dy) in m.low for t in ts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if n in FACING and at_wall: add("wrong_way", p, "stands at a wall but cannot turn its back to it (picture %s)" % p["pic"])
            elif n in WALLFURN and not at_wall:
                side = any(q["n"] in WALLFURN or q["n"].startswith("counter") for t in ts for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) for q in m.occ.get((t[0] + dx, t[1] + dy), []) if q is not p)
                if not side: add("off_the_wall", p, "stands free in the room")
        if n in INDOOR and not m.in_zone(p["x"], p["y"], m.zones, 1) and m.floor(p["x"], p["y"]) in SOIL:
            if not any(q["n"] in SHELTER for dx in range(-3, 4) for dy in range(-3, 4) for q in m.occ.get((p["x"] + dx, p["y"] + dy), [])):
                if not any(m.wall(p["x"] + dx, p["y"] + dy) != "" for dx in range(-2, 3) for dy in range(-2, 3)): add("indoors_out", p, "outside on %s" % m.floor(p["x"], p["y"]))
        if n in ("w_gas_pump", "g_gas_pump") and not m.in_zone(p["x"], p["y"], m.shells):
            isl = lambda x, y: m.floor(x, y) in ("concrete", "concrete_cracked")
            if any(q["n"] == "pump_island" for q in m.occ.get((p["x"], p["y"]), [])): pass      # on a raised island
            elif not isl(p["x"], p["y"]): add("pumps_bare", p, "stands on %s" % m.floor(p["x"], p["y"]))
            elif not (isl(p["x"] - 1, p["y"]) and isl(p["x"] + 1, p["y"]) or isl(p["x"], p["y"] - 1) and isl(p["x"], p["y"] + 1)) or sum(isl(p["x"] + dx, p["y"] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)) < 6:
                add("pumps_bare", p, "its island is a single strip of concrete")
        # ---- signs
        if is_sign(n) or is_lamp(n):
            for t in ts:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        for q in m.occ.get((t[0] + dx, t[1] + dy), []):
                            if q is not p and is_vehicle(q["n"]): add("sign_crowded", p, "directly beside %s" % q["n"]); break
    seen = set()
    out = [o for o in out if not (o[:5] in seen or seen.add(o[:5]))]
    for p in signs:
        r = m.rect(p); pa = m.pic(p)
        if r is None or pa is None or p["shell"]: continue
        head = (r[0], r[1], r[2], r[1] + (r[3] - r[1]) * .6)          # the panel, not the posts
        for q in m.props:
            if q is p or m.depth(q) <= m.depth(p) or abs(q["x"] - p["x"]) > 14 or abs(q["y"] - p["y"]) > 14: continue
            if not (is_plant(q["n"]) or is_vehicle(q["n"]) or height(q["n"]) >= 2.2): continue
            if q["n"].startswith("fence") or q["shell"]: continue
            qa = m.pic(q)
            if qa and covered(pa[0], pa[1], head, qa[0], qa[1]) > .3: add("sign_covered", p, "hidden by %s at %d,%d" % (q["n"], q["x"], q["y"]), q if is_plant(q["n"]) else None)
        for z in m.roofed:
            if z["x"] + z["y"] + (z["w"] + z["h"]) * .5 <= m.depth(p) or m.in_zone(p["x"], p["y"], [z], 0): continue
            za = m.roof_pic(z)
            if za is None: continue
            apron = (r[0], r[3] - 6, r[2], r[3] + 60)                  # the ground somebody would stand on to read it
            if covered(pa[0], pa[1], head, za[0], za[1]) > .3: add("sign_covered", p, "hidden by the house %s" % z.get("name", z.get("id")))
            elif p["n"] == "notice_board":
                import numpy as np
                full = (np.ones((int(apron[3] - apron[1]), int(apron[2] - apron[0])), bool), (apron[0], apron[1]))
                if covered(full[0], full[1], apron, za[0], za[1]) > .35: add("sign_crowded", p, "squeezed behind the house %s" % z.get("name", z.get("id")))
    lint.last = m
    return out

def culprits(d):
    """[(finding, prop dict of d["props"] that should move)] for map definition d."""
    res = lint(d)
    return [(o[:5], lint.last.by_id.get(o[5])) for o in res]

def fix(d):
    """Take away unnamed plants that grow against a wall, block a path, hide a sign or stand indoors. For maps that are
    kept as data only (their script no longer reproduces them); maps built by a script are tidied by maplib.Map.tidy().
    Returns how many were removed."""
    gone = 0
    for _ in range(4):
        drop = []
        for f, src in culprits(d):
            if src is None or f[0] not in ("plant_at_wall", "plant_on_road", "sign_covered", "plant_indoors"): continue
            if not is_plant(base(src.get("prop", ""))) or any(k in src for k in ("name", "desc", "text", "c", "lint", "container", "use")) or not re.match(r"^p\d+$", str(src.get("id", "p0"))): continue
            if not any(src is q for q in drop): drop.append(src)
        if not drop: break
        d["props"] = [p for p in d["props"] if not any(p is q for q in drop)]; gone += len(drop)
    return gone

def load_hand(mid):
    d = json.load(open(os.path.join(ROOT, "data", "maps", mid + ".json")))
    for f in sorted(glob.glob(os.path.join(ROOT, "data", "map_adds", "*.json"))):
        a = json.load(open(f)).get(mid, {})
        for k in ("props", "zones"):
            if isinstance(a.get(k), list): d[k] = d.get(k, []) + a[k]
    return d

def main():
    args = sys.argv[1:]; only = None; mx = 12; show = True
    if "--rule" in args: only = args[args.index("--rule") + 1]; del args[args.index("--rule"):args.index("--rule") + 2]
    if "--max" in args: mx = int(args[args.index("--max") + 1]); del args[args.index("--max"):args.index("--max") + 2]
    total = {}; maps = []
    if "--fix" in args:                       # --fix ids...: rewrite data/maps/<id>.json without the offending wild plants
        for mid in [a for a in args if not a.startswith("--")]:
            fn = os.path.join(ROOT, "data", "maps", mid + ".json"); d = json.load(open(fn)); n = fix(d)
            if n:                             # written the way tools/maplib.py writes maps: one prop to a line
                with open(fn, "w") as f:
                    f.write("{\n" + ",\n".join(' %s: %s' % (json.dumps(k), json.dumps(v) if k not in ("floor", "walls", "props", "actors", "zones", "triggers", "exits")
                            else "[\n  " + ",\n  ".join(json.dumps(e) for e in v) + "\n ]") for k, v in d.items()) + "\n}\n")
            print("%s: %d plants taken away" % (mid, n))
        return
    if "--dir" in args:
        dr = args[args.index("--dir") + 1]
        for f in sorted(glob.glob(os.path.join(dr, "*.json"))): maps.append((os.path.basename(f)[:-5], json.load(open(f))))
        show = "--list" in args
    else:
        ids = [a for a in args if not a.startswith("--")] or sorted(os.path.basename(f)[:-5] for f in glob.glob(os.path.join(ROOT, "data", "maps", "*.json")))
        maps = [(i, load_hand(i)) for i in ids]
    by_gen = {}
    for mid, d in maps:
        res = [o for o in lint(d) if only in (None, o[0])]
        g = d.get("_gen", "hand")
        by_gen.setdefault(g, {"maps": 0})["maps"] += 1
        for o in res:
            total[o[0]] = total.get(o[0], 0) + 1
            by_gen[g][o[0]] = by_gen[g].get(o[0], 0) + 1
        if show and res:
            print("%s: %d" % (mid, len(res)))
            for o in res[:mx]: print("   %-14s %3d,%-3d %-20s %s" % o[:5])
            if len(res) > mx: print("   ... %d more" % (len(res) - mx))
    print("PLACEMENT: %d maps, %s" % (len(maps), ", ".join("%s %d" % (r, total.get(r, 0)) for r in RULES if total.get(r, 0)) or "nothing found"))
    if "--dir" in args:
        for g in sorted(by_gen): print("   %-9s %3d maps  %s" % (g, by_gen[g]["maps"], ", ".join("%s %d" % (r, by_gen[g][r]) for r in RULES if by_gen[g].get(r))))
    return 1 if total else 0

if __name__ == "__main__":
    sys.exit(main())
