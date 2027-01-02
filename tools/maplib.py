"""Map authoring helper. A map script builds a Map and calls save(); the result is data/maps/<id>.json.
See docs/ARCHITECTURE.md (Maps) for the JSON format. Coordinates are tiles: +x = screen right-down, +y = screen left-down.
Buildings whose front must face the camera have their doors on the +x or +y side.
"""
import json, os, random, math, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
PROPS = json.load(open(os.path.join(ROOT, 'assets/props/manifest.json')))
ROOFS = json.load(open(os.path.join(ROOT, 'assets/roofs/manifest.json'))) if os.path.exists(os.path.join(ROOT, 'assets/roofs/manifest.json')) else {}
KIT = json.load(open(os.path.join(ROOT, 'data/kit.json'))) if os.path.exists(os.path.join(ROOT, 'data/kit.json')) else {}      # tools/kit.py
DATA = json.load(open(os.path.join(ROOT, 'data/props.json')))          # what a prop is by nature: flat things and things one walks over
FLOORS = ["dirt", "grass_dry", "mud", "ash", "sand", "rubble", "rock", "gravel", "asphalt", "concrete", "concrete_cracked", "tiles_clinic", "tiles_dark",
          "metal_plate", "metal_grate", "wood_planks", "carpet_red", "cobble", "water", "toxic", "deck_steel"]
WALLS = ["concrete", "brick", "scrap", "plaster", "bunker", "wood", "rock", "hull", "hulldry"]
FLAT = {"water_puddle", "blood_stain", "crater", "bridge_plank", "stairs_down", "ladder_down", "hatch_open", "hatch_closed"}
NON_SOLID = FLAT | {"grass_tuft", "mushroom_glow", "bush_dry", "bone_pile", "stairs_up", "ladder_up", "corpse_bag", "grave_marker"}
LIGHTS = {"campfire": dict(color="#ff9a4a", r=7, e=1.1, flicker=.35, z=.4, always=True), "fire_barrel": dict(color="#ff9a4a", r=6, e=1.0, flicker=.35, z=1.0, always=True),
          "lamp_post": dict(color="#ffcf8a", r=8, e=1.0, flicker=.05, z=3.6), "lamp_floor": dict(color="#ffd9a0", r=5, e=.9, flicker=.03, z=1.5),
          "lamp_bunker": dict(color="#ffe9b0", r=6, e=.9, flicker=.08, z=2.2), "barrel_toxic": dict(color="#6dff5a", r=3.5, e=.7, flicker=.1, z=.6, always=True),
          "mushroom_glow": dict(color="#5affb0", r=2.5, e=.6, flicker=.1, z=.2, always=True), "desk_terminal": dict(color="#5aff8a", r=3, e=.6, flicker=.12, z=1.0, always=True),
          "printer_terminal": dict(color="#5aff8a", r=3, e=.6, flicker=.12, z=1.0, always=True), "console": dict(color="#5aff8a", r=3, e=.5, flicker=.1, z=1.0, always=True),
          "server_rack": dict(color="#6ab0ff", r=2.5, e=.4, flicker=.2, z=1.2, always=True), "specimen_tank": dict(color="#5affb0", r=4, e=.8, flicker=.05, z=1.2, always=True),
          "cryo_pod": dict(color="#8ad0ff", r=3, e=.6, flicker=.05, z=1.0, always=True)}

class Map:
    def __init__(self, id, name, w, h, floor="dirt", **meta):
        self.id, self.name, self.w, self.h = id, name, w, h
        self.fl = [[floor] * w for _ in range(h)]
        self.wl = [[""] * w for _ in range(h)]
        self.props, self.actors, self.zones, self.exits, self.triggers = [], [], [], [], []
        self.spawns = {}
        self.meta = dict(outdoor=True, music="wasteland", amb="wind"); self.meta.update(meta)
        self._n = 0; self._auto = []
        import zlib
        self.rng = random.Random(zlib.crc32(id.encode()) & 0xffff)      # not hash(id): Python salts string hashes per run, and the same script then scattered a different wood every time
        self.keep = set()            # tiles that scatter() must leave free (roads, door fronts)

    # ---------------- floors
    def inside(self, x, y): return 0 <= x < self.w and 0 <= y < self.h
    def fill(self, x, y, w, h, floor):
        for j in range(y, y + h):
            for i in range(x, x + w):
                if self.inside(i, j): self.fl[j][i] = floor
    def blob(self, cx, cy, r, floor, rough=.35, only=None):
        ph = [self.rng.random() * 6.28 for _ in range(4)]
        for j in range(int(cy - r - 2), int(cy + r + 3)):
            for i in range(int(cx - r - 2), int(cx + r + 3)):
                if not self.inside(i, j): continue
                a = math.atan2(j - cy, i - cx); d = math.hypot(i - cx, j - cy)
                rr = r * (1 + rough * (math.sin(a * 2 + ph[0]) * .5 + math.sin(a * 3 + ph[1]) * .3 + math.sin(a * 5 + ph[2]) * .2))
                if d <= rr and (only is None or self.fl[j][i] in only): self.fl[j][i] = floor
    def patches(self, floor, n, rmin=1.5, rmax=4, rect=None, only=None):
        x0, y0, w, h = rect or (0, 0, self.w, self.h)
        for _ in range(n):
            self.blob(x0 + self.rng.random() * w, y0 + self.rng.random() * h, self.rng.uniform(rmin, rmax), floor, only=only)
    def road(self, pts, floor, width=2, keep=True):
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = int(max(abs(bx - ax), abs(by - ay))) * 2 + 1
            for k in range(n + 1):
                t = k / n; px, py = ax + (bx - ax) * t, ay + (by - ay) * t
                for j in range(int(math.floor(py - width / 2 + .5)), int(math.floor(py + width / 2 + .5))):
                    for i in range(int(math.floor(px - width / 2 + .5)), int(math.floor(px + width / 2 + .5))):
                        if self.inside(i, j):
                            self.fl[j][i] = floor
                            if keep: self.keep.add((i, j))
    # ---------------- walls and buildings
    def wall(self, x0, y0, x1, y1, mat):
        for j in range(min(y0, y1), max(y0, y1) + 1):
            for i in range(min(x0, x1), max(x0, x1) + 1):
                if self.inside(i, j): self.wl[j][i] = mat
    def box(self, x, y, w, h, mat):
        self.wall(x, y, x + w - 1, y, mat); self.wall(x, y + h - 1, x + w - 1, y + h - 1, mat)
        self.wall(x, y, x, y + h - 1, mat); self.wall(x + w - 1, y, x + w - 1, y + h - 1, mat)
    def door(self, x, y, type="wood", **kw):
        self.wl[y][x] = ""
        d = dict(type=type, open=kw.pop("open", False))
        for k in ("lock", "key", "req", "req_fail"):
            if k in kw: d[k] = kw.pop(k)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)): self.keep.add((x + dx, y + dy))
        return self._add(dict(x=x, y=y, door=d, name=kw.pop("name", "Door"), **kw))
    def gap(self, x, y):
        self.wl[y][x] = ""
    def building(self, id, x, y, w, h, mat="brick", floor="wood_planks", roof=None, name=None, doors=(), **zone):
        """Walled room with a zone (roof hidden when the player is inside). doors: [(x, y, type, {opts})] in map coordinates."""
        self.fill(x, y, w, h, floor); self.box(x, y, w, h, mat)
        for d in doors:
            self.door(d[0], d[1], d[2] if len(d) > 2 else "wood", **(d[3] if len(d) > 3 else {}))
        z = dict(id=id, x=x, y=y, w=w, h=h, name=name or id)
        if roof:
            z["roof"] = roof
            if "%s_%dx%d" % (roof, w, h) not in ROOFS: print("  ! roof sprite missing: %s_%dx%d  (render it: tools/art_roofs.py or art_tripo_props.py)" % (roof, w, h))
        z.update(zone); self.zones.append(z)
        for j in range(y, y + h):
            for i in range(x, x + w): self.keep.add((i, j))
        return z
    def kit(self, kid, x, y, id=None, name=None, pave="concrete_cracked", enter=None, inside=True, grass=False, **zone):
        """A building of the city kit (data/kit.json) with its model's origin on tile (x, y). Returns {part: its map prop}, so
        that the caller can make a wreck or a shelf something to search: h["auto3"]["container"] = {...}. The map needs
        on_enter=["shells()"]. `T(px, py)` in the result turns metres of the model into tiles of the map."""
        K = KIT[kid]; kn = len(K.get("of", kid)) + 1; ox, oy = x - K["org"][0], y - K["org"][1]; w, h = K["size"]; zid = id or kid; out = {"T": lambda a, b: (x + a, y + b), "at": (ox, oy), "size": (w, h), "K": K}
        if "roof" in K: z = dict(id=zid, x=ox, y=oy, w=w, h=h, name=name or K["name"], roof=kid, indoor=False); z.update(zone); self.zones.append(z)
        for n, (a, b, c, d) in enumerate(K.get("inner", []) if inside else []):
            q = dict(id="%s_in%s" % (zid, n or ""), x=ox + a, y=oy + b, w=c, h=d, name=name or K["name"], indoor=True)
            if enter and not n: q["enter"] = enter
            self.zones.append(q)
        for a, b, c in K["paved"]:
            for i in range(c):
                if self.inside(ox + a + i, oy + b) and pave: self.fl[oy + b][ox + a + i] = pave
        for j, row in enumerate(K["plan"]):
            for i, ch in enumerate(row):
                t = (ox + i, oy + j)
                if ch != "." : self.keep.add(t)
                if ch in "#_," and self.inside(*t) and pave: self.fl[t[1]][t[0]] = pave
        self.meta.setdefault("blocks", []).extend([ox + a, oy + b, c, d, k] for a, b, c, d, k in K["blocks"])
        for n, a, b, ins in K["flat"]: out[n[kn:]] = self.prop(n, ox + a, oy + b, flat=True, solid=False, shell=zid if ins else "", id="%s_%s" % (zid, n[kn:]))
        for n, a, b, ins in K["parts"]: out[n[kn:]] = self.prop(n, ox + a, oy + b, solid=False, shell=zid if ins else "", id="%s_%s" % (zid, n[kn:]), **({"thin": True} if grass else {}), **({"zb": K["zb"][n]} if n in K.get("zb", {}) else {}))
        return out
    def block(self, x, y, w=1, h=1, kind=1):
        """Tiles nobody can walk on, without a picture of their own: 1 = nobody sees across either, 2 = cover."""
        self.meta.setdefault("blocks", []).append([x, y, w, h, kind])
    def zone(self, id, x, y, w, h, **kw):
        z = dict(id=id, x=x, y=y, w=w, h=h, indoor=kw.pop("indoor", False)); z.update(kw); self.zones.append(z); return z
    # ---------------- objects
    def _add(self, p):
        self._n += 1
        if "id" not in p: p["id"] = "p%d" % self._n; self._auto.append(p)
        self.props.append(p); return p
    def size(self, prop, r=0):
        n = prop + "_r" if r and prop + "_r" in PROPS else prop
        return PROPS.get(n, {}).get("size", [1, 1])
    def prop(self, prop, x, y, r=0, **kw):
        if prop not in PROPS: print("  ! unknown prop", prop)
        p = dict(prop=prop, x=x, y=y)
        if r: p["r"] = 1
        if prop in FLAT: p["flat"] = True
        if prop in NON_SOLID: p["solid"] = False
        by_nature = DATA.get(prop, {})
        if by_nature.get("flat"): p["flat"] = True
        if by_nature.get("solid") is False: p["solid"] = False
        if prop in LIGHTS and "light" not in kw and not kw.pop("unlit", False): p["light"] = dict(LIGHTS[prop])
        p.update(kw)
        return self._add(p)
    def seats(self, *at, prop="chair", **kw):
        """Chairs where somebody sits: seats((x, y), ...). They turn to the table or desk beside them by themselves (scripts/systems/facing.gd)."""
        for x, y in at: self.prop(prop, x, y, **dict(dict(solid=False), **kw))
    def stall(self, goods, x, y, back="red", along="x", name="Stall", desc="", lamp=True, **kw):
        """A market stall (tools/art_market.py), 3 tiles wide and 3 deep: shelf and canvas behind, a tile for whoever sells, the counter in front.
        along="x": it faces +y (x, y = the back left corner), "y": it faces +x. Returns what a day entry wants: {"sell": [x, y, face, [[x, y], ...]]
        for the seller, "front": [[x, y, face], ...] for those who look at the goods (data/daily.json: "sell", "browse")."""
        q = (lambda a, b: (x + a, y + b)) if along == "x" else (lambda a, b: (x + b, y + a))
        self.prop("mk_back_%s_%s" % (back, along), x, y, name=name, desc=desc, lint=False, **{k: v for k, v in kw.items() if k == "if"}); self.prop("mk_%s_%s" % (goods, along), *q(0, 2), name=name, desc=desc, lint=False, see_through=True, lit={}, **kw)
        if lamp: self.light(*q(1, 1), "#ffc888", 4, .7, .04, 1.9)
        self.keep.update(q(a, b) for a in range(3) for b in (1, 3))
        f = 2 if along == "x" else 0
        return {"sell": [*q(1, 1), f, [list(q(0, 1)), list(q(2, 1))]], "front": [[*q(a, 3), (f + 4) % 8] for a in range(3)]}
    def light(self, x, y, color="#ffc070", r=5, e=1.0, flicker=0.0, z=1.5, always=False, **kw):
        return self._add(dict(x=x, y=y, solid=False, light=dict(color=color, r=r, e=e, flicker=flicker, z=z, always=always), **kw))
    def container(self, prop, x, y, items=None, loot=None, r=0, **kw):
        c = {}
        if items: c["items"] = items
        if loot: c["loot"] = loot
        for k in ("lock", "key"):
            if k in kw: c[k] = kw.pop(k)
        return self.prop(prop, x, y, r, container=c, **kw)
    def free(self, x, y, w=1, h=1):
        for j in range(y, y + h):
            for i in range(x, x + w):
                if not self.inside(i, j) or self.wl[j][i] or (i, j) in self.keep or self.fl[j][i] in ("water", ""): return False
                if (i, j) in self._occupied(): return False
        return True
    def _occupied(self):
        occ = set()
        for p in self.props:
            if "prop" not in p: occ.add((p["x"], p["y"])); continue
            sw, sh = self.size(p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw): occ.add((p["x"] + i, p["y"] + j))
        for a in self.actors: occ.add((a["x"], a["y"]))
        return occ
    def scatter(self, props, n, rect=None, floors=None, **kw):
        """Place n random props from the list on free tiles (never on roads, in buildings or in front of doors).
        floors: only on these floor types (e.g. plants only on soil). Use it for nature and rubble at the edges;
        things people put somewhere (barrels, crates, furniture) belong in deliberate groups, see row() and fence()."""
        x0, y0, w, h = rect or (0, 0, self.w, self.h); out = []
        occ = self._occupied()
        for _ in range(n * 30):
            if len(out) >= n: break
            pr = self.rng.choice(props); r = self.rng.randint(0, 1)
            sw, sh = self.size(pr, r)
            x = self.rng.randint(x0, x0 + w - sw); y = self.rng.randint(y0, y0 + h - sh)
            ok = True
            for j in range(y, y + sh):
                for i in range(x, x + sw):
                    if not self.inside(i, j) or self.wl[j][i] or (i, j) in self.keep or (i, j) in occ or self.fl[j][i] in ("water", ""): ok = False
                    elif floors is not None and self.fl[j][i] not in floors: ok = False
            if ok:
                out.append(self.prop(pr, x, y, r, **kw)); out[-1]["_sc"] = True
                for j in range(sh):
                    for i in range(sw): occ.add((x + i, y + j))
        return out
    def row(self, prop, x, y, dx, dy, n, r=0, **kw):
        """n props in a straight line, step (dx, dy): market rows, graves, avenues of trees."""
        out = []
        for k in range(n):
            sw, sh = self.size(prop, r)
            if self.free(x + dx * k, y + dy * k, sw, sh): out.append(self.prop(prop, x + dx * k, y + dy * k, r, **dict(kw)))
        return out
    def fence(self, x0, y0, x1, y1, prop="fence_wood", gaps=(), **kw):
        """Straight axis-aligned fence. Pieces along x use the plain sprite, pieces along y the _r one. gaps: tiles left open (gates)."""
        if y0 == y1:
            for x in range(min(x0, x1), max(x0, x1) + 1):
                if (x, y0) not in gaps and self.free(x, y0): self.prop(prop, x, y0, **dict(kw))
        else:
            for y in range(min(y0, y1), max(y0, y1) + 1):
                if (x0, y) not in gaps and self.free(x0, y): self.prop(prop, x0, y, 1, **dict(kw))
    def yard(self, x, y, w, h, prop="fence_wood", gaps=(), **kw):
        """Fence around the rectangle x..x+w-1, y..y+h-1 (pieces stand on the border tiles)."""
        self.fence(x, y, x + w - 1, y, prop, gaps, **kw); self.fence(x, y + h - 1, x + w - 1, y + h - 1, prop, gaps, **kw)
        self.fence(x, y + 1, x, y + h - 2, prop, gaps, **kw); self.fence(x + w - 1, y + 1, x + w - 1, y + h - 2, prop, gaps, **kw)
    def actor(self, tpl, x, y, **kw):
        a = dict(tpl=tpl, x=x, y=y); a.update(kw); self.actors.append(a); return a
    def exit(self, x, y, w, h, to="world", **kw):
        e = dict(x=x, y=y, w=w, h=h, to=to); e.update(kw); self.exits.append(e)
        for j in range(y, y + h):
            for i in range(x, x + w): self.keep.add((i, j))
    def spawn(self, name, x, y): self.spawns[name] = [x, y]; self.keep.add((x, y))
    def trigger(self, id, x, y, w, h, do, **kw):
        t = dict(id=id, x=x, y=y, w=w, h=h, do=do); t.update(kw); self.triggers.append(t)

    # ---------------- output
    def blocked(self):
        b = [[bool(self.wl[j][i]) or self.fl[j][i] in ("water", "") for i in range(self.w)] for j in range(self.h)]
        for x, y, w, h, _k in self.meta.get("blocks", []):
            for j in range(y, y + h):
                for i in range(x, x + w):
                    if self.inside(i, j): b[j][i] = True
        for p in self.props:
            if "door" in p:
                d = p["door"]; b[p["y"]][p["x"]] = False; continue
            if p.get("solid", not p.get("flat", False)) and ("prop" in p or "size" in p):
                sw, sh = self.size(p["prop"], p.get("r", 0)) if "prop" in p else p["size"]
                for j in range(sh):
                    for i in range(sw):
                        if self.inside(p["x"] + i, p["y"] + j): b[p["y"] + j][p["x"] + i] = True
        return b
    def validate(self):
        keep = self.fl; self.fl = [list(r) for r in keep]           # as the map is when everything that can happen to its floor has (drowns: it is meant to be shut off then)
        for q in ([] if self.meta.get("drowns") else self.meta.get("patches", [])): self.fill(q["x"], q["y"], q["w"], q["h"], q["floor"])
        try: return self._validate()
        finally: self.fl = keep
    def _validate(self):
        b = self.blocked(); ok = True
        if "default" not in self.spawns: print("  ! no default spawn"); return False
        sx, sy = self.spawns["default"]
        if b[sy][sx]: print("  ! default spawn blocked"); ok = False
        seen = {(sx, sy)}; q = [(sx, sy)]
        for n in getattr(self, "apart", ()): seen.add(tuple(self.spawns[n])); q.append(tuple(self.spawns[n]))      # parts of the map that only a goto_map leads to
        while q:
            x, y = q.pop(); o = y & 1
            for nx, ny in ((x + 1, y), (x - 1, y), (x - 1 + o, y - 1), (x + o, y - 1), (x - 1 + o, y + 1), (x + o, y + 1)):
                if self.inside(nx, ny) and not b[ny][nx] and (nx, ny) not in seen: seen.add((nx, ny)); q.append((nx, ny))
        def near(x, y, w=1, h=1):
            return any((i, j) in seen for j in range(y - 1, y + h + 1) for i in range(x - 1, x + w + 1))
        for n, (x, y) in self.spawns.items():
            if (x, y) not in seen: print("  ! spawn unreachable:", n); ok = False
        for e in self.exits:
            if not any((i, j) in seen for j in range(e["y"], e["y"] + e["h"]) for i in range(e["x"], e["x"] + e["w"])): print("  ! exit unreachable:", e); ok = False
        for a in self.actors:
            if (a["x"], a["y"]) not in seen and not a.get("swims"): print("  ! actor unreachable or blocked:", a["tpl"], a["x"], a["y"]); ok = False
        for p in self.props:
            if any(k in p for k in ("use", "dialogue", "container", "door", "to", "text")):
                sw, sh = self.size(p["prop"], p.get("r", 0)) if "prop" in p else (1, 1)
                if not near(p["x"], p["y"], sw, sh): print("  ! interactive prop unreachable:", p.get("id"), p.get("prop", "door"), p["x"], p["y"]); ok = False
            if "prop" in p and not p.get("flat") and p.get("solid", True):
                sw, sh = self.size(p["prop"], p.get("r", 0))
                for j in range(sh):
                    for i in range(sw):
                        if self.inside(p["x"] + i, p["y"] + j) and self.wl[p["y"] + j][p["x"] + i]: print("  ! prop inside wall:", p.get("prop"), p["x"], p["y"]); ok = False
        seen_t = {}
        for p in self.props:
            if "prop" in p and not p.get("flat") and p.get("solid", True) and "door" not in p:
                sw, sh = self.size(p["prop"], p.get("r", 0))
                for j in range(sh):
                    for i in range(sw):
                        t = (p["x"] + i, p["y"] + j)
                        if t in seen_t and seen_t[t] is not p and not (p.get("if") and seen_t[t].get("if")): print("  ~ solid props overlap at", t, ":", seen_t[t].get("prop"), "and", p.get("prop"))
                        seen_t[t] = p
        ids = [p["id"] for p in self.props if not any(p is q for q in self._auto)]                  # (the others get theirs in _stable_ids)
        if len(ids) != len(set(ids)): print("  ! duplicate prop ids"); ok = False
        return ok
    def _letters(self):
        """The letter of every floor. There are 26: a floor nobody walks on here makes room, the last of the common ones first."""
        fs = list(FLOORS)
        for f in FLOORS[20::-1]:
            if len(fs) > 26 and not any(f in row for row in self.fl): fs.remove(f)
        return {f: "abcdefghijklmnopqrstuvwxyz"[i] for i, f in enumerate(fs[:26])}
    def _dict(self):
        fk = self._letters(); wk = {m: "CBSPKWRHD"[i] for i, m in enumerate(WALLS)}
        d = dict(id=self.id, w=self.w, h=self.h, outdoor=self.meta.get("outdoor", True), floor_key={v: k for k, v in fk.items()}, wall_key={v: k for k, v in wk.items()},
                 floor=["".join(fk.get(f, " ") if f else " " for f in row) for row in self.fl], walls=["".join(wk[m] if m else "." for m in row) for row in self.wl],
                 zones=self.zones, props=self.props, blocks=self.meta.get("blocks", []))
        return d
    def tidy(self):
        """Placement rules (tools/placement.py). Scattered plants that break one are taken away: nothing random may grow against
        a house wall, block a path or hide a sign. What somebody placed on purpose is only reported."""
        import placement
        gone = 0; left = []
        for _ in range(4):
            left = []; drop = []
            for f, src in placement.culprits(self._dict()):
                if src is not None and (src.get("_sc") or f[0] == "sign_covered" and placement.is_plant(src.get("prop", "")) and src.get("_sc")) and f[0] in ("plant_at_wall", "plant_on_road", "sign_covered", "plant_indoors", "rock_on_road"):
                    if not any(src is q for q in drop): drop.append(src)
                else: left.append(f)
            if not drop: break
            self.props = [p for p in self.props if not any(p is q for q in drop)]; gone += len(drop)
        if gone: print("  placement: %d scattered plants and boulders taken away (at a wall, on a path or in front of a sign)" % gone)
        for f in left: print("  ~ placement %-14s %3d,%-3d %-18s %s" % f)
        return left
    def _stable_ids(self):
        """A saved game knows a prop by its id, and the automatic ones (p12) are just the order of creation: one bench
        added early in a script would hand every later crate, door and bed the saved state of its neighbour. So a prop
        that is still the same thing on the same tile keeps the id it had when the map was last written, and only new
        or moved props get new numbers, above all the old ones."""
        import re
        auto = re.compile(r"^p\d+$"); pool = {}; top = 0
        key = lambda p: (p.get("prop") or "door:" + str((p.get("door") or {}).get("type", "")), p.get("x"), p.get("y"))
        try: old = json.load(open(os.path.join(ROOT, "data", "maps", self.id + ".json"))).get("props", [])
        except (OSError, ValueError): old = []
        for p in old:
            i = str(p.get("id", ""))
            if auto.match(i): top = max(top, int(i[1:])); pool.setdefault(key(p), []).append(i)
        if not old: return
        fresh = []; given = {p["id"] for p in self.props if not any(p is q for q in self._auto) and auto.match(str(p.get("id", "")))}      # (a thing that was moved can be given its old number by hand)
        pool = {k: [i for i in v if i not in given] for k, v in pool.items()}
        for p in self.props:
            if not auto.match(str(p.get("id", ""))) or p["id"] in given and not any(p is q for q in self._auto): continue
            q = pool.get(key(p))
            if q: p["id"] = q.pop(0)
            else: fresh.append(p)
        for p in fresh: top += 1; p["id"] = "p%d" % top
    def save(self):
        if self.meta.get("outdoor", True): self.tidy()
        for p in self.props: p.pop("_sc", None)
        self._stable_ids()
        fk = {}; rows = []
        fk = self._letters()
        for row in self.fl:
            for f in row:
                if f and f not in fk: raise SystemExit("unknown floor " + f)
            rows.append("".join(fk[f] if f else " " for f in row))
        wk = {m: "CBSPKWRHD"[i] for i, m in enumerate(WALLS)}
        wrows = ["".join(wk[m] if m else "." for m in row) for row in self.wl]
        ok = self.validate()
        d = dict(id=self.id, name=self.name, w=self.w, h=self.h)
        d.update(self.meta)
        d.update(floor_key={v: k for k, v in fk.items()}, floor=rows, wall_key={v: k for k, v in wk.items()}, walls=wrows,
                 zones=self.zones, props=self.props, actors=self.actors, exits=self.exits, spawns=self.spawns, triggers=self.triggers)
        path = os.path.join(ROOT, "data", "maps", self.id + ".json")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write("{\n" + ",\n".join(' %s: %s' % (json.dumps(k), json.dumps(v) if k not in ("floor", "walls", "props", "actors", "zones", "triggers", "exits")
                    else "[\n  " + ",\n  ".join(json.dumps(e) for e in v) + "\n ]") for k, v in d.items()) + "\n}\n")
        print("map %s: %dx%d, %d props, %d actors, %d zones -> %s%s" % (self.id, self.w, self.h, len(self.props), len(self.actors), len(self.zones), os.path.relpath(path, ROOT), "" if ok else "   (VALIDATION PROBLEMS)"))
        return ok

def daily(map_id, people):
    """Writes the days of a map's people into data/daily.json (format: scripts/world/ext/daily.gd), one line for each person; the other maps stay as they are."""
    p = os.path.join(ROOT, "data/daily.json"); d = json.load(open(p, encoding="utf-8")); d[map_id] = people; line = lambda k, v: "  %s: %s" % (json.dumps(k), json.dumps(v, ensure_ascii=False))
    with open(p, "w", encoding="utf-8") as f: f.write("{\n" + ",\n".join(' %s: {\n%s\n }' % (json.dumps(m), ",\n".join(line(k, v) for k, v in q.items())) if isinstance(q, dict) else " %s: %s" % (json.dumps(m), json.dumps(q, ensure_ascii=False)) for m, q in d.items()) + "\n}\n")
