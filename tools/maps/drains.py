"""What all the drains under the towns share (tools/maps/drains_*.py): floors, masonry along the water, litter, lamps.
A channel is a strip of "water" with a walkway on one or both sides; ribs and pipe mouths come by themselves where water stands at a back wall."""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
maplib.FLOORS += [f for f in ("snow", "salt_flat", "moss", "swamp_mud") if f not in maplib.FLOORS]      # (26 letters in all)
from maps.e2 import room, enclose, txt
OIL = dict(color="#ffb060", r=6.5, e=1.25, flicker=.18, z=1.0, always=True)
CANDLE = dict(color="#ffa050", r=3.4, e=.8, flicker=.3, z=.5, always=True)
DEAD = dict(color="#d2b46a", r=4.4, e=.8, flicker=.55, z=2.0, always=True)
COLD = dict(color="#cfe0e6", r=7, e=1.1, flicker=.03, z=2.2, always=True)
DAY = dict(color="#b7c6cf", r=5.5, e=1.8, z=2.4, shaft=dict(r=.55, h=3.0))
F, W, G = "concrete_cracked", "water", "metal_grate"
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
def drain(id, name, w, h, region, first, **kw):
    m = Map(id, name, w, h, floor="", outdoor=False, cutaway="all", region=region, weather=["clear"], spawn_face=2, sewer=True,
            **dict(dict(music="dungeon_deep", amb="cave_drips", ambient=[.20, .22, .21], dark=16, water_look="sewage", first_enter=["show_text('%s', '%s')" % (first[0].replace("'", "\\'"), first[1].replace("'", "\\'").replace("\n", "\\n"))]), **kw))
    m.mat = "brick"; m.mats = []; m.seed_ = random.Random(id); return m
def disc(m, cx, cy, r, floor, r0=-1):
    for y in range(int(cy - r) - 1, int(cy + r) + 2):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            d = ((x + .5 - cx) ** 2 + (y + .5 - cy) ** 2) ** .5
            if r0 < d <= r: m.fl[y][x] = floor
def taken(m):
    t = set(m.keep)
    for p in m.props:
        if "prop" not in p: continue
        w, h = m.size(p["prop"], p.get("r", 0)) if hasattr(m, "size") else (1, 1); t |= {(p["x"] + i, p["y"] + j) for i in range(w) for j in range(h)}
    for a in m.actors: t.add((a["x"], a["y"]))
    return t
def masonry(m, every=4, skip=()):
    """ribs of the vault and pipe mouths wherever the water stands at a wall behind it or to the left"""
    R, T = m.seed_, taken(m); wet = lambda x, y: m.inside(x, y) and m.fl[y][x] == W; wall = lambda x, y: m.inside(x, y) and bool(m.wl[y][x])
    for dx, dy, r in ((0, -1, 0), (-1, 0, 1)):
        done = set()
        for y in range(m.h):
            for x in range(m.w):
                if (x, y) in done or not (wet(x, y) and wall(x + dx, y + dy)): continue
                run = []; a, b = x, y
                while wet(a, b) and wall(a + dx, b + dy): run.append((a, b)); done.add((a, b)); a, b = a + (r == 0), b + (r == 1)
                if len(run) < 2: continue
                for i, t in enumerate(run):
                    if t in T or any(u[0] <= t[0] <= u[2] and u[1] <= t[1] <= u[3] for u in skip): continue
                    if i % every == 1: m.prop("sw_rib", *t, r)
                    elif i % every == 3 and R.random() < .55: m.prop("sw_outlet", *t, r)
def dirt(m, n, kinds=("sw_sludge_a", "sw_sludge_b", "sw_litter_a", "sw_litter_b", "water_puddle"), rect=None, only=(F,)):
    R, T = m.seed_, taken(m); x0, y0, x1, y1 = rect or (1, 1, m.w - 2, m.h - 2); S = [(x, y) for y in range(y0, y1 + 1) for x in range(x0, x1 + 1) if m.fl[y][x] in only and not m.wl[y][x] and (x, y) not in T]; R.shuffle(S)
    for (x, y), k in zip(S[:n], [R.choice(kinds) for _ in range(n)]): m.prop(k, x, y)
def lamps(m, pts, light=DEAD, name="Drain lamp", desc="It's been about to go out since before the war."):
    for x, y in pts: m.prop("lamp_bunker", x, y, light=light, name=name, desc=desc)
def up(m, x, y, to, name, desc): m.prop("ladder_up", x, y, to=to, name=name, desc=desc); m.light(x, y + 1, **DAY)
