#!/usr/bin/env python3
"""Static validator for everything under data/ (no Godot needed).

    ~/tools/venv/bin/python tools/validate_data.py [--only cat[,cat]] [--quiet] [--by-file]

Loads every category exactly like scripts/core/db.gd (data/<cat>.json first, then data/<cat>/*.json
sorted by name, merged by id, later files win) and cross-checks all references. data/map_adds/*.json is
appended to the hand-made maps the way DB.map() does it, so added people, props and triggers are checked as part
of their map. Category "sites" checks data/sites.json (templates of generated places), data/buildings.json
(building shells) and the furniture facing of data/props.json. Quests with "template": true (job templates,
filled in by scripts/systems/quests.gd) are not asked for quest_set() calls.
Exit code 1 when there is at least one ERROR; warnings never fail. See docs/TESTING.md.
"""
import argparse, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATEGORIES = ["json", "dupes", "items", "actors", "assets", "dialogues", "quests", "maps", "daily", "longroad", "sites", "locations", "mods", "scripts"]
DTYPES = ["normal", "blunt", "fire", "energy", "electric", "poison", "psychic", "cold", "explosive"]
CANON_FACTIONS = ["directorate", "free_cities", "children_of_ash", "archive", "scrap_kings", "roots"]
LOC_TYPES = ["settlement", "town", "camp", "ruin", "dungeon", "bunker", "park", "landmark", "facility", "cave"]
QUEST_CATS = ["main", "side", "faction", "companion", "mutation"]
ITEM_TYPES = ["weapon", "armor", "ammo", "med", "food", "drink", "misc", "material", "book", "quest", "tech", "mutagen"]
WORLD_W, WORLD_H = 1500, 1250
# keys whose value is a condition / a list of effects (docs/ARCHITECTURE.md sections 4, 5, 7)
COND_KEYS = {"if", "req"}
EFFECT_KEYS = {"do", "fail_do", "read_do", "first_enter", "on_enter", "enter", "on_death", "use"}
TEXT_KEYS = {"text", "desc", "log", "name", "title", "req_fail", "used_text", "else", "barks", "unlock", "good", "bad", "look", "short"}
BUILTINS = set("abs absf absi min max mini maxi minf maxf clamp clampi clampf floor ceil round int float str bool sign pow sqrt "
               "randi randf randi_range randf_range snapped lerp fmod posmod is_nan typeof len String Vector2 Vector2i Color Array Dictionary".split())
# flags written by engine code rather than by data
ENGINE_FLAG_PREFIXES = ("dlg_", "chk_", "read_", "dead_", "gone_", "member_", "pz_")      # pz_<id>: a solved puzzle (scripts/systems/puzzles.gd)

findings = []          # (level, cat, file, id, msg)


def rel(p):
    return os.path.relpath(p, ROOT)


def err(cat, file, ident, msg):
    findings.append(("ERROR", cat, file, str(ident), msg))


def warn(cat, file, ident, msg):
    findings.append(("WARN", cat, file, str(ident), msg))


def D(x):
    return x if isinstance(x, dict) else {}


def A(x):
    return x if isinstance(x, list) else []


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


# ------------------------------------------------------------------ loading (mirror of db.gd)
def parse_json(path):
    """Strict parse. Returns (data, ok). Reports syntax errors and duplicate keys."""
    dup = []

    def hook(pairs):
        d = {}
        for k, v in pairs:
            if k in d:
                dup.append(k)
            d[k] = v
        return d

    def bad_const(c):
        raise ValueError("invalid constant %s" % c)
    try:
        txt = read(path)
        data = json.loads(txt, object_pairs_hook=hook, parse_constant=bad_const)
    except (ValueError, UnicodeDecodeError) as e:
        err("json", rel(path), "-", "JSON syntax error: %s" % e)
        return None, False
    for k in sorted(set(dup)):
        err("json", rel(path), k, "key '%s' appears twice in the same object (the first one is silently lost)" % k)
    return data, True


def db_cats():
    try:
        m = re.search(r"const CATS := \[(.*?)\]", read(os.path.join(ROOT, "scripts/core/db.gd")), re.S)
        cats = re.findall(r'"(\w+)"', m.group(1))
        if cats:
            return cats
    except Exception:
        pass
    return ["skills", "attrs", "traits", "backgrounds", "perks", "mutations", "items", "affixes", "actors", "loot", "dialogues", "quests",
            "factions", "locations", "regions", "encounters", "recipes", "lore", "statuses", "endings", "events", "vehicles"]


class Data:
    pass


def load_all():
    db = Data()
    db.cats = db_cats()
    db.src = {}            # cat -> {id: file}
    data_dir = os.path.join(ROOT, "data")
    for cat in db.cats:
        merged, src = {}, {}
        files = []
        single = os.path.join(data_dir, cat + ".json")
        if os.path.isfile(single):
            files.append(single)
        folder = os.path.join(data_dir, cat)
        if os.path.isdir(folder):
            files += [os.path.join(folder, f) for f in sorted(os.listdir(folder)) if f.endswith(".json")]
        for p in files:
            d, ok = parse_json(p)
            if not ok:
                continue
            if not isinstance(d, dict):
                err("json", rel(p), "-", "top level must be an object {id: definition}; db.gd ignores this file")
                continue
            for k, v in d.items():
                if k in src:
                    err("dupes", rel(p), k, "%s id '%s' is also defined in %s (this file overrides it)" % (cat, k, src[k]))
                if not isinstance(v, dict) and cat not in ("endings", "events", "vehicles"):
                    err("json", rel(p), k, "%s entry '%s' must be an object" % (cat, k))
                    continue
                merged[k] = v
                src[k] = rel(p)
        setattr(db, cat, merged)
        db.src[cat] = src
    # maps: one file per map, id = file name
    db.maps, db.map_file = {}, {}
    mdir = os.path.join(data_dir, "maps")
    if os.path.isdir(mdir):
        for f in sorted(os.listdir(mdir)):
            if not f.endswith(".json"):
                continue
            p = os.path.join(mdir, f)
            d, ok = parse_json(p)
            if ok and isinstance(d, dict):
                db.maps[f[:-5]] = d
                db.map_file[f[:-5]] = rel(p)
            elif ok:
                err("json", rel(p), "-", "a map file must be an object")
    lp = os.path.join(data_dir, "longroad.json")          # who and what waits in the far places (ext/longroad.gd)
    db.longroad = json.load(open(lp, encoding="utf-8")) if os.path.exists(lp) else {}
    # data/map_adds/*.json: {map id: {actors: [], props: [], triggers: [], zones: []}}, appended like DB.map() does
    db.map_adds = {}       # map id -> [files]
    adir = os.path.join(data_dir, "map_adds")
    if os.path.isdir(adir):
        for f in sorted(os.listdir(adir)):
            if not f.endswith(".json"):
                continue
            p = os.path.join(adir, f)
            d, ok = parse_json(p)
            if not ok:
                continue
            if not isinstance(d, dict):
                err("json", rel(p), "-", "a map_adds file must be an object {map id: {actors, props, triggers, zones}}; db.gd ignores this file")
                continue
            for mid, add in d.items():
                if not isinstance(add, dict):
                    err("json", rel(p), str(mid), "map_adds entry must be an object of lists (db.gd would stumble over a %s here)" % type(add).__name__)
                    continue
                if mid not in db.maps:
                    err("maps", rel(p), str(mid), "map_adds for map '%s', which has no file data/maps/%s.json (only hand-made maps take additions)" % (mid, mid))
                    continue
                for k, arr in add.items():
                    if not isinstance(arr, list):
                        warn("json", rel(p), "%s.%s" % (mid, k), "not a list: db.gd ignores it")
                        continue
                    if k == "hide":
                        known = {str(D(x).get("id")) for kk in ("props", "actors") for x in A(db.maps[mid].get(kk))}
                        for h in arr:
                            for i in A(D(h).get("ids")):
                                if i not in known:
                                    err("maps", rel(p), "%s.hide" % mid, "'%s' is no prop and nobody on this map" % i)
                        db.hides = getattr(db, "hides", []) + [(rel(p), mid, str(D(h).get("if", ""))) for h in arr]
                        continue
                    if k not in ("actors", "props", "triggers", "zones", "exits", "hazards", "patrols", "voices"):
                        warn("maps", rel(p), "%s.%s" % (mid, k), "unusual key for map_adds (expected actors, props, triggers, zones)")
                    db.maps[mid][k] = A(db.maps[mid].get(k)) + arr
                if rel(p) not in db.map_adds.setdefault(mid, []):
                    db.map_adds[mid].append(rel(p))
        for mid, files in db.map_adds.items():
            db.map_file[mid] += " (+ %s)" % ", ".join(files)
    w, _ok = parse_json(os.path.join(ROOT, "data", "weather.json"))
    db.weather = {k for k, v in D(w).items() if isinstance(v, dict)}
    db.start = {}
    sp = os.path.join(data_dir, "start.json")
    if os.path.isfile(sp):
        d, ok = parse_json(sp)
        db.start = D(d)
    # anything else under data/ that db.gd never loads
    scripts_txt = all_script_text()
    known = set(db.cats) | {"maps"}
    for name in sorted(os.listdir(data_dir)):
        p = os.path.join(data_dir, name)
        base = name[:-5] if name.endswith(".json") else name
        if base in known or name == "start.json":
            continue
        if os.path.isdir(p):
            js = [f for f in os.listdir(p) if f.endswith(".json")]
            for f in js:
                parse_json(os.path.join(p, f))
            if ("data/" + name) not in scripts_txt:
                (err if js else warn)("json", "data/" + name + "/", "-", "folder is not a category of db.gd (CATS) and no script mentions 'data/%s': its %d JSON file(s) are never loaded" % (name, len(js)))
        elif name.endswith(".json"):
            parse_json(p)
            if ("data/" + name) not in scripts_txt:
                err("json", "data/" + name, "-", "file is not a category of db.gd (CATS) and no script mentions it: never loaded")
    return db


_script_cache = None


def all_script_text():
    global _script_cache
    if _script_cache is None:
        parts = []
        for base in ("scripts",):
            for dp, _dn, fn in os.walk(os.path.join(ROOT, base)):
                for f in fn:
                    if f.endswith(".gd"):
                        try:
                            parts.append(read(os.path.join(dp, f)))
                        except Exception:
                            pass
        _script_cache = "\n".join(parts)
    return _script_cache


def manifest(name):
    p = os.path.join(ROOT, "assets", name, "manifest.json")
    try:
        return D(json.loads(read(p)))
    except Exception:
        return {}


def asset_ids(sub, ext):
    p = os.path.join(ROOT, "assets", sub)
    if not os.path.isdir(p):
        return set()
    return {f[:-len(ext)] for f in os.listdir(p) if f.endswith(ext)}


def asset_imported(sub, ident, ext):
    return os.path.isfile(os.path.join(ROOT, "assets", sub, ident + ext + ".import"))


def announced_ids():
    """ids promised in ARCHITECTURE.md (art that may still be rendering)."""
    try:
        return set(re.findall(r"[A-Za-z_][A-Za-z0-9_]*", read(os.path.join(ROOT, "docs/ARCHITECTURE.md"))))
    except Exception:
        return set()


# ------------------------------------------------------------------ expressions
def g_api():
    """{name: (min_args, max_args)} of every function of the G autoload."""
    api = {}
    try:
        txt = read(os.path.join(ROOT, "scripts/core/game.gd"))
    except Exception:
        return api
    for m in re.finditer(r"^func (\w+)\(([^)]*)\)", txt, re.M):
        params = [p for p in m.group(2).split(",") if p.strip()]
        need = len([p for p in params if "=" not in p])
        api[m.group(1)] = (need, len(params))
    return api


def mask_strings(s):
    """Returns (masked text with string contents blanked, error or None)."""
    out, i, n = [], 0, len(s)
    while i < n:
        ch = s[i]
        if ch in "'\"":
            q = ch
            out.append(q)
            i += 1
            closed = False
            while i < n:
                if s[i] == "\\" and i + 1 < n:
                    out.append("  ")
                    i += 2
                    continue
                if s[i] == q:
                    out.append(q)
                    i += 1
                    closed = True
                    break
                out.append(" ")
                i += 1
            if not closed:
                return "".join(out), "unterminated string"
        else:
            out.append(ch)
            i += 1
    m = "".join(out)
    depth = 0
    for ch in m:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth < 0:
                return m, "unbalanced ')'"
    if depth != 0:
        return m, "unbalanced '('"
    return m, None


def calls(s):
    """[(name, [arg source strings])] for every G-level call in an expression (method calls on values are skipped)."""
    m, e = mask_strings(s)
    if e:
        return [], e
    out = []
    for mt in re.finditer(r"(?<![\w.])([A-Za-z_]\w*)\s*\(", m):
        if mt.group(1) in ("and", "or", "not", "in", "if", "else"):
            continue
        i = mt.end()
        depth, start, args = 1, i, []
        while i < len(m) and depth > 0:
            c = m[i]
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
                if depth == 0:
                    break
            elif c == "," and depth == 1:
                args.append(s[start:i])
                start = i + 1
            i += 1
        last = s[start:i]
        if last.strip() or args:
            args.append(last)
        out.append((mt.group(1), args))
        if mt.group(1) == "only":               # only(cond, "effect", "otherwise"): the effects are strings of their own
            for a in args[1:]:
                more, e = calls(lit(a) or "")
                if e:
                    return out, "in only(): %s" % e
                out += more
    return out, None


def lit(arg):
    """String literal value of an argument, or None."""
    if arg is None:
        return None
    a = arg.strip()
    if len(a) >= 2 and a[0] == a[-1] and a[0] in "'\"" and mask_strings(a)[0][1:-1].strip() == "":
        return a[1:-1].replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n")
    return None


def num(arg):
    try:
        return float(arg.strip())
    except Exception:
        return None


def collect_exprs(db):
    """Every condition / effect string in the data: [(file, id, where, kind, text)]."""
    out = []
    api = g_api()

    def looks_like_call(s):
        m = re.match(r"^\s*([a-z_]\w*)\(.*\)\s*$", s, re.S)
        return bool(m) and m.group(1) in api

    def walk(node, file, ident, path, key):
        if isinstance(node, dict):
            for k, v in node.items():
                walk(v, file, ident, path + [str(k)], str(k))
        elif isinstance(node, list):
            if path and path[0] in ("dam", "tide") and len(node) == 2 and isinstance(node[0], str) and isinstance(node[1], (int, float)):
                out.append((file, ident, ".".join(path), "cond", node[0]))      # [condition, number]: scripts/world/ext/dam.gd value()
                return
            for i, v in enumerate(node):
                label = "%d" % i
                if isinstance(v, dict) and isinstance(v.get("id"), str):
                    label = v["id"]
                walk(v, file, ident, path + [label], key)
        elif isinstance(node, str):
            where = ".".join(path)
            if key in COND_KEYS:
                out.append((file, ident, where, "cond", node))
            elif key in EFFECT_KEYS:
                out.append((file, ident, where, "effect", node))
            elif key not in TEXT_KEYS and looks_like_call(node):
                out.append((file, ident, where, "effect?", node))

    for cat in db.cats:
        for ident, d in getattr(db, cat).items():
            walk(d, db.src[cat].get(ident, "data/" + cat), ident, [], "")
    for mid, d in db.maps.items():
        walk(d, db.map_file[mid], mid, [], "")
    walk(db.start, "data/start.json", "start", [], "")
    days, _ok = parse_json(os.path.join(ROOT, "data", "daily.json"))
    for mid, people in D(days).items():
        for aid, own in D(people).items():
            out += [("data/daily.json", "%s.%s" % (mid, aid), "day", "cond", c) for c in (own if isinstance(own, dict) else {}) if c]
    out += [("data/longroad.json", str(e.get("id")), k, "cond", e[k]) for e in A(D(db.longroad).get("places")) if isinstance(e, dict) for k in ("if", "gone") if k in e]
    talks, _ok = parse_json(os.path.join(ROOT, "data", "smalltalk.json"))
    out += [("data/smalltalk.json", "%d" % i, "if", "cond", t["if"]) for i, t in enumerate(A(talks)) if isinstance(t, dict) and "if" in t]
    return out


# ------------------------------------------------------------------ checks
def check_items(db, exprs):
    items = db.items
    sfile = lambda cat, i: db.src[cat].get(i, "data/" + cat)

    def need(file, ident, where, item):
        if not isinstance(item, str) or item not in items:
            err("items", file, ident, "%s: unknown item '%s'" % (where, item))

    for i, d in items.items():
        f = sfile("items", i)
        t = d.get("type")
        if t not in ITEM_TYPES:
            warn("items", f, i, "type '%s' is not one of the documented item types" % t)
        for k in ("name", "weight", "value"):
            if k not in d:
                warn("items", f, i, "missing '%s'" % k)
        w = D(d.get("weapon"))
        if w:
            if w.get("ammo") not in (None, ""):
                need(f, i, "weapon.ammo", w.get("ammo"))
            if w.get("skill") not in db.skills:
                err("items", f, i, "weapon.skill '%s' is not a skill id" % w.get("skill"))
            dm = w.get("dmg")
            if not (isinstance(dm, list) and len(dm) == 2 and all(isinstance(x, (int, float)) for x in dm) and dm[0] <= dm[1]):
                err("items", f, i, "weapon.dmg must be [min, max]")
            if w.get("dtype") not in (None, *DTYPES):
                err("items", f, i, "weapon.dtype '%s' is not a damage type" % w.get("dtype"))
            if w.get("status") not in (None, "") and w.get("status") not in db.statuses:
                err("items", f, i, "weapon.status '%s' is not a status id" % w.get("status"))
        if "armor" in d and D(d["armor"]).get("slot", "armor") not in ("armor", "head"):
            err("items", f, i, "armor.slot must be 'armor' or 'head'")
        if "pack" in d and ("armor" in d or "weapon" in d or not D(D(d["pack"]).get("mods")).get("carry", 0) > 0):
            err("items", f, i, "a pack needs mods.carry > 0 and is neither armor nor weapon")
        u = d.get("use")
        if isinstance(u, dict):
            for s in A(u.get("cure")):
                if s not in db.statuses:
                    err("items", f, i, "use.cure: unknown status '%s'" % s)
            for s in A(u.get("status")):
                sid = s[0] if isinstance(s, list) and s else s
                if sid not in db.statuses:
                    err("items", f, i, "use.status: unknown status '%s'" % sid)
        elif u is not None:
            err("items", f, i, "item 'use' must be an object {heal, do: [...], ...}")
    for a, d in db.actors.items():
        f = sfile("actors", a)
        for slot, it in D(d.get("eq")).items():
            need(f, a, "eq." + slot, it)
        for n, e in enumerate(A(d.get("inv"))):
            need(f, a, "inv[%d]" % n, e[0] if isinstance(e, list) and e else e)
        if "loot" in d and d["loot"] not in db.loot:
            err("items", f, a, "loot: unknown loot table '%s'" % d["loot"])
        st = D(d.get("barter")).get("stock")
        if st is not None and st not in db.loot:
            err("items", f, a, "barter.stock: unknown loot table '%s'" % st)
    for t, d in db.loot.items():
        f = sfile("loot", t)
        if not A(d.get("items")) and not A(d.get("always")):
            warn("items", f, t, "loot table has no items")
        for n, e in enumerate(A(d.get("items"))):
            if not (isinstance(e, list) and len(e) >= 2 and isinstance(e[0], str) and isinstance(e[1], (int, float))):
                err("items", f, t, "items[%d] must be [item id | '@table' | '', weight, n?, min_rarity?]" % n)
                continue
            if e[0] == "":
                continue
            if e[0].startswith("@"):
                if e[0][1:] not in db.loot:
                    err("items", f, t, "items[%d]: nested loot table '%s' does not exist" % (n, e[0]))
            else:
                need(f, t, "items[%d]" % n, e[0])
            if len(e) > 3 and e[3] not in ("", "common", "uncommon", "rare", "epic", "legendary", "unique"):
                err("items", f, t, "items[%d]: unknown rarity '%s'" % (n, e[3]))
        for n, e in enumerate(A(d.get("always"))):
            need(f, t, "always[%d]" % n, e[0] if isinstance(e, list) and e else e)

    def nests(t, seen):                      # endless @table recursion
        for e in A(D(db.loot.get(t)).get("items")):
            if isinstance(e, list) and e and isinstance(e[0], str) and e[0].startswith("@"):
                o = e[0][1:]
                if o in seen:
                    return True
                if o in db.loot and nests(o, seen | {o}):
                    return True
        return False
    for t in db.loot:
        if nests(t, {t}):
            err("items", sfile("loot", t), t, "loot table nests itself through '@table' (endless recursion in G.roll_loot)")
    for r, d in db.recipes.items():
        f = sfile("recipes", r)
        o = d.get("out")
        need(f, r, "out", o[0] if isinstance(o, list) and o else o)
        if not A(d.get("in")):
            warn("items", f, r, "recipe has no ingredients ('in')")
        for n, e in enumerate(A(d.get("in"))):
            need(f, r, "in[%d]" % n, e[0] if isinstance(e, list) and e else e)
        for n, e in enumerate(A(d.get("tools"))):
            need(f, r, "tools[%d]" % n, e)
        sk = d.get("skill")
        if isinstance(sk, list) and sk and sk[0] not in db.skills:
            err("items", f, r, "skill '%s' is not a skill id" % sk[0])
        if d.get("station") not in (None, "", "workbench", "chem", "campfire"):
            warn("items", f, r, "station '%s' is not workbench|chem|campfire" % d.get("station"))
    for b, d in db.backgrounds.items():
        f = sfile("backgrounds", b)
        for slot, it in D(d.get("eq")).items():
            need(f, b, "eq." + slot, it)
        for n, e in enumerate(A(d.get("items"))):
            need(f, b, "items[%d]" % n, e[0] if isinstance(e, list) and e else e)
    for mid, m in db.maps.items():
        f = db.map_file[mid]
        for p in A(m.get("props")):
            if not isinstance(p, dict):
                continue
            pid = "%s/%s" % (mid, p.get("id", "?"))
            c = D(p.get("container"))
            for n, e in enumerate(A(c.get("items"))):
                need(f, pid, "container.items[%d]" % n, e[0] if isinstance(e, list) and e else e)
            if "loot" in c and c["loot"] not in db.loot:
                err("items", f, pid, "container.loot: unknown loot table '%s'" % c["loot"])
            for holder in (c, D(p.get("door"))):
                if holder.get("key") not in (None, ""):
                    need(f, pid, "key", holder.get("key"))
    for file, ident, where, _kind, text in exprs:
        cs, e = calls(text)
        for name, args in cs:
            if name in ("give", "take", "has_item", "give_random", "wearing") and args:
                v = lit(args[0])
                if v is not None:
                    need(file, ident, "%s: %s()" % (where, name), v)


def check_actors(db, exprs):
    sfile = lambda cat, i: db.src[cat].get(i, "data/" + cat)
    for a, d in db.actors.items():
        f = sfile("actors", a)
        for k in ("name", "sprite", "team"):
            if k not in d:
                warn("actors", f, a, "missing '%s'" % k)
        for k in D(d.get("attrs")):
            if k not in db.attrs:
                err("actors", f, a, "attrs: unknown attribute '%s'" % k)
        for k in D(d.get("skills")):
            if k not in db.skills:
                err("actors", f, a, "skills: unknown skill '%s'" % k)
        if d.get("dialogue") not in (None, "") and d.get("dialogue") not in db.dialogues:
            err("actors", f, a, "dialogue '%s' does not exist" % d.get("dialogue"))
        for m in A(d.get("muts")):
            if m not in db.mutations:
                err("actors", f, a, "muts: unknown mutation '%s'" % m)
        nat = D(d.get("natural"))
        if nat and nat.get("skill") not in db.skills:
            err("actors", f, a, "natural.skill '%s' is not a skill id" % nat.get("skill"))
    for mid, m in db.maps.items():
        for n, a in enumerate(A(m.get("actors"))):
            if isinstance(a, dict) and a.get("tpl") not in db.actors:
                err("actors", db.map_file[mid], "%s/%s" % (mid, a.get("id", "a%d" % (n + 1))), "unknown actor template '%s'" % a.get("tpl"))
    for e, d in db.encounters.items():
        f = sfile("encounters", e)
        for n, a in enumerate(A(d.get("actors"))):
            tpl = a[0] if isinstance(a, list) and a else a
            if tpl not in db.actors:
                err("actors", f, e, "actors[%d]: unknown actor template '%s'" % (n, tpl))
        reg = d.get("region")
        for r in (A(reg) if isinstance(reg, list) else ([] if reg in ("any", None) else [reg])):
            if r not in db.regions:
                err("actors", f, e, "region '%s' does not exist" % r)
        if d.get("kind") not in ("hostile", "neutral", "merchant", "event"):
            warn("actors", f, e, "kind '%s' is not hostile|neutral|merchant|event" % d.get("kind"))
    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            if name in ("spawn", "add_companion") and args:
                v = lit(args[0])
                if v is not None and v not in db.actors:
                    err("actors", file, ident, "%s: %s(): unknown actor template '%s'" % (where, name, v))


def check_assets(db, exprs):
    chars = manifest("chars")
    announced = announced_ids()
    portraits = asset_ids("portraits", ".png")
    icons = asset_ids("ui/icons", ".png")
    sfx, music, amb = asset_ids("audio/sfx", ".ogg"), asset_ids("audio/music", ".ogg"), asset_ids("audio/amb", ".ogg")
    sfile = lambda cat, i: db.src[cat].get(i, "data/" + cat)
    not_imported = set()

    def asset(cat_dir, pool, ext, ident, file, who, what, allow_announced=True):
        if ident in pool:
            if not asset_imported(cat_dir, ident, ext):
                not_imported.add("assets/%s/%s%s" % (cat_dir, ident, ext))
            return
        if allow_announced and ident in announced:
            warn("assets", file, who, "%s '%s' is announced in ARCHITECTURE.md but its file does not exist yet" % (what, ident))
        else:
            err("assets", file, who, "unknown %s '%s'" % (what, ident))

    for a, d in db.actors.items():
        f = sfile("actors", a)
        sp = d.get("sprite")
        if sp is not None:
            if sp in chars and D(chars[sp]).get("first"):
                err("assets", f, a, "sprite '%s' is a further sheet of somebody (movements only), not a figure" % sp)
            elif sp in chars:
                ext = ".png" if os.path.isfile(os.path.join(ROOT, "assets/chars", str(sp) + ".png")) else ".webp"      # high resolution sheets are WebP
                if not os.path.isfile(os.path.join(ROOT, "assets/chars", str(sp) + ext)):
                    err("assets", f, a, "sprite '%s' is in the manifest but assets/chars/%s.png (or .webp) is missing" % (sp, sp))
                elif not asset_imported("chars", sp, ext):
                    not_imported.add("assets/chars/%s%s" % (sp, ext))
            elif sp in announced:
                warn("assets", f, a, "sprite '%s' is announced in ARCHITECTURE.md but not in assets/chars/manifest.json yet (actor is invisible)" % sp)
            else:
                err("assets", f, a, "unknown sprite '%s' (not in assets/chars/manifest.json)" % sp)
        if d.get("portrait") not in (None, ""):
            asset("portraits", portraits, ".png", d["portrait"], f, a, "portrait")
        for k, v in D(d.get("sfx")).items():
            asset("audio/sfx", sfx, ".ogg", v, f, a, "sfx (sfx.%s)" % k, False)
        nat = D(d.get("natural"))
        if nat.get("sfx") not in (None, ""):
            asset("audio/sfx", sfx, ".ogg", nat["sfx"], f, a, "sfx (natural.sfx)", False)
    for i, d in db.items.items():
        f = sfile("items", i)
        if "icon" in d:
            asset("ui/icons", icons, ".png", d["icon"], f, i, "icon", False)
        elif i not in icons:
            warn("assets", f, i, "no 'icon' given and assets/ui/icons/%s.png does not exist (falls back to misc.png)" % i)
        elif not asset_imported("ui/icons", i, ".png"):
            not_imported.add("assets/ui/icons/%s.png" % i)
        w = D(d.get("weapon"))
        if w.get("sfx") not in (None, ""):
            asset("audio/sfx", sfx, ".ogg", w["sfx"], f, i, "sfx (weapon.sfx)", False)
        u = D(d.get("use"))
        if u.get("sfx") not in (None, ""):
            asset("audio/sfx", sfx, ".ogg", u["sfx"], f, i, "sfx (use.sfx)", False)
    for dl, d in db.dialogues.items():
        f = sfile("dialogues", dl)
        if d.get("portrait") not in (None, ""):
            asset("portraits", portraits, ".png", d["portrait"], f, dl, "portrait")
        for nid, n in D(d.get("nodes")).items():
            if isinstance(n, dict) and n.get("portrait") not in (None, ""):
                asset("portraits", portraits, ".png", n["portrait"], f, "%s/%s" % (dl, nid), "portrait")
    for mid, m in db.maps.items():
        f = db.map_file[mid]
        if m.get("music") not in (None, ""):
            asset("audio/music", music, ".ogg", m["music"], f, mid, "music", False)
        if m.get("amb") not in (None, ""):
            asset("audio/amb", amb, ".ogg", m["amb"], f, mid, "amb", False)
    for r, d in db.regions.items():
        if d.get("music") not in (None, ""):
            asset("audio/music", music, ".ogg", d["music"], sfile("regions", r), r, "music", False)
    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            v = lit(args[0]) if args else None
            if v in (None, ""):
                continue
            if name == "sfx":
                asset("audio/sfx", sfx, ".ogg", v, file, ident, "sfx (%s)" % where, False)
            elif name == "music":
                asset("audio/music", music, ".ogg", v, file, ident, "music (%s)" % where, False)
    for p in sorted(not_imported):
        warn("assets", p, "-", "file is used by data but has no .import beside it: ResourceLoader cannot load it until the lead imports the project")


def check_dialogues(db, exprs):
    referenced = set()
    for d in db.actors.values():
        if d.get("dialogue"):
            referenced.add(d["dialogue"])
    for k, d in db.props.items():                                          # kinds that can be spoken to wherever they stand (a campfire)
        if isinstance(d, dict) and d.get("dialogue"):
            referenced.add(d["dialogue"])
            if d["dialogue"] not in db.dialogues:
                err("dialogues", "data/props.json", k, "dialogue '%s' does not exist" % d["dialogue"])
    for mid, m in db.maps.items():
        for kind in ("actors", "props"):
            for e in A(m.get(kind)):
                if isinstance(e, dict) and e.get("dialogue") not in (None, ""):
                    referenced.add(e["dialogue"])
                    if e["dialogue"] not in db.dialogues:
                        err("dialogues", db.map_file[mid], "%s/%s" % (mid, e.get("id", "?")), "dialogue '%s' does not exist" % e["dialogue"])
    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            if name == "dialogue" and args and lit(args[0]) is not None:
                referenced.add(lit(args[0]))
                if lit(args[0]) not in db.dialogues:
                    err("dialogues", file, ident, "%s: dialogue('%s') does not exist" % (where, lit(args[0])))
    special = {"end", "barter", ""}
    for dl, d in db.dialogues.items():
        f = db.src["dialogues"].get(dl, "data/dialogues")
        nodes = D(d.get("nodes"))
        if not nodes:
            err("dialogues", f, dl, "dialogue has no 'nodes'")
            continue
        starts = []
        st = d.get("start", "start")
        if isinstance(st, list):
            for n, e in enumerate(st):
                if not isinstance(e, dict) or "to" not in e:
                    err("dialogues", f, dl, "start[%d] must be {if?, to}" % n)
                else:
                    starts.append(e["to"])
            if st and all(isinstance(e, dict) and e.get("if") for e in st):
                starts.append("start")           # engine default when no entry matches
                if "start" not in nodes:
                    err("dialogues", f, dl, "every 'start' entry is conditional and there is no node 'start' to fall back to")
        elif isinstance(st, str):
            starts.append(st)
        else:
            err("dialogues", f, dl, "'start' must be a node id or a list of {if?, to}")
        for s in starts:
            if s not in nodes and s not in special:
                err("dialogues", f, dl, "start target '%s' does not exist" % s)
        edges, ends = {}, set()
        for nid, n in nodes.items():
            who = "%s/%s" % (dl, nid)
            if not isinstance(n, dict):
                err("dialogues", f, who, "node must be an object")
                continue
            out = []
            if "text" not in n and "goto" not in n:
                warn("dialogues", f, who, "node has no 'text'")
            t = n.get("text")
            if isinstance(t, list) and t and all(isinstance(e, dict) and e.get("if") for e in t):
                warn("dialogues", f, who, "every text variant is conditional: the node can show an empty text")
            if "goto" in n:
                g = n["goto"]
                if g in special:
                    ends.add(nid)
                elif g not in nodes:
                    err("dialogues", f, who, "goto target '%s' does not exist" % g)
                    ends.add(nid)
                else:
                    out.append(g)
                if n.get("options"):
                    warn("dialogues", f, who, "node has both 'goto' and 'options': the options are never shown")
            else:
                opts = A(n.get("options"))
                if not opts:
                    ends.add(nid)                # engine shows an automatic [End] line
                has_dumb = any(isinstance(o, dict) and o.get("dumb") for o in opts)
                for k, o in enumerate(opts):
                    ow = "%s option %d" % (who, k + 1)
                    if not isinstance(o, dict):
                        err("dialogues", f, ow, "option must be an object")
                        continue
                    if not o.get("text"):
                        warn("dialogues", f, ow, "option has no 'text'")
                    for key in ("to", "fail"):
                        if key not in o:
                            if key == "to":
                                ends.add(nid)
                            continue
                        tg = o[key]
                        if tg in special:
                            ends.add(nid)
                        elif tg not in nodes:
                            err("dialogues", f, ow, "'%s' target '%s' does not exist" % (key, tg))
                        else:
                            out.append(tg)
                    if "skill" in o:
                        sk = o["skill"]
                        if not (isinstance(sk, list) and len(sk) == 2 and isinstance(sk[1], (int, float))):
                            err("dialogues", f, ow, "'skill' must be [skill id, dc]")
                        elif sk[0] not in db.skills:
                            err("dialogues", f, ow, "unknown skill '%s'" % sk[0])
                    if "attr" in o:
                        at = o["attr"]
                        if not (isinstance(at, list) and len(at) == 2 and isinstance(at[1], (int, float))):
                            err("dialogues", f, ow, "'attr' must be [ATTR, min]")
                        elif at[0] not in db.attrs:
                            err("dialogues", f, ow, "unknown attribute '%s'" % at[0])
                    if "fail" in o and "skill" not in o and "attr" not in o:
                        warn("dialogues", f, ow, "'fail' without 'skill' or 'attr' is never used")
                    if "fail_do" in o and "fail" not in o and ("skill" in o or "attr" in o):
                        warn("dialogues", f, ow, "'fail_do' without 'fail': the option is disabled instead of failing, fail_do never runs")
                # soft lock: every option that can be visible may be disabled (ESC does not close a dialogue)
                voices = [("", [o for o in opts if isinstance(o, dict) and not o.get("dumb")])]
                if has_dumb:
                    voices.append((" for INT <= 3", [o for o in opts if isinstance(o, dict) and (o.get("dumb") or o.get("any"))]))
                for label, vs in voices:
                    can_disable = [o for o in vs if ("cost" in o) or (("skill" in o or "attr" in o) and "fail" not in o)]
                    safe = [o for o in vs if o not in can_disable and "if" not in o and not o.get("once")]
                    if can_disable and not safe:
                        err("dialogues", f, who, "possible dead end%s: every option can be hidden or disabled (cost / skill / attr without 'fail'); add an unconditional way out" % label)
            edges[nid] = out
        # reachability
        seen, todo = set(), [s for s in starts if s in nodes]
        while todo:
            c = todo.pop()
            if c in seen:
                continue
            seen.add(c)
            todo += edges.get(c, [])
        for nid in nodes:
            if nid not in seen:
                warn("dialogues", f, "%s/%s" % (dl, nid), "node cannot be reached from the start")
        # can every reachable node get to an end?
        can_end = set(ends)
        changed = True
        while changed:
            changed = False
            for nid, out in edges.items():
                if nid not in can_end and any(o in can_end for o in out):
                    can_end.add(nid)
                    changed = True
        for nid in nodes:
            if nid in seen and nid in edges and nid not in can_end:
                err("dialogues", f, "%s/%s" % (dl, nid), "no way out: from this node the conversation can never reach 'end'")
        if dl not in referenced and ('"dialogue": "%s"' % dl) not in all_script_text() and dl not in {str(e.get("dialogue")) for e in A(D(db.longroad).get("places")) if isinstance(e, dict)}:
            warn("dialogues", f, dl, "dialogue is not used by any actor template, map actor, prop or dialogue() effect")


def check_quests(db, exprs):
    set_stages = {}       # quest -> {stage}
    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            if name == "since" and args:                # since('<quest>', stage) or since('<flag>'): days since it ended, or since it was set
                q = lit(args[0])
                st = num(args[1]) if len(args) > 1 else None
                if q in db.quests and st is not None and str(int(st)) not in D(db.quests[q].get("stages")):
                    err("quests", file, ident, "%s: since('%s', %d): the quest has no stage %d" % (where, q, st, st))
                elif q not in db.quests and st is not None:
                    err("quests", file, ident, "%s: since('%s', %d): unknown quest" % (where, q, st))
                continue
            if name not in ("quest_set", "quest", "quest_done") or not args:
                continue
            q = lit(args[0])
            if q is None:
                continue
            if q not in db.quests:
                err("quests", file, ident, "%s: %s('%s'): unknown quest" % (where, name, q))
                continue
            if name == "quest_set" and len(args) > 1:
                n = num(args[1])
                if n is None:
                    continue
                st = str(int(n))
                set_stages.setdefault(q, set()).add(st)
                if st not in D(db.quests[q].get("stages")):
                    err("quests", file, ident, "%s: quest_set('%s', %s): the quest has no stage %s" % (where, q, st, st))
        for m in re.finditer(r"quest\(\s*['\"](\w+)['\"]\s*\)\s*(>=|==|<=|!=|>|<)\s*(\d+)", text):
            q, op, n = m.group(1), m.group(2), int(m.group(3))
            stages = [int(s) for s in D(D(db.quests.get(q)).get("stages")) if str(s).isdigit()]
            if not stages:
                continue
            if op == "==" and n != 0 and n not in stages:
                warn("quests", file, ident, "%s: quest('%s') == %d can never be true (stages: %s)" % (where, q, n, sorted(stages)))
            if op in (">=", ">") and n > max(stages) - (1 if op == ">" else 0):
                warn("quests", file, ident, "%s: quest('%s') %s %d can never be true (highest stage is %d)" % (where, q, op, n, max(stages)))
    scripts_txt = all_script_text()

    def later(q, s):
        """The stage follows by itself: `next` of a count, `late` of a deadline, or the guest of the quest died (data/longroad.json)."""
        st = D(D(db.quests[q]).get("stages"))
        if any(str(D(x).get(k)) == str(s) for x in st.values() for k in ("next", "late")):
            return True
        gu = D(D(db.longroad).get("guests"))
        return any(str(gu.get(g)) == str(s) and any(("guest_join('%s', '%s')" % (g, q)) in json.dumps(x) for x in db.dialogues.values()) for g in gu)
    for q, d in db.quests.items():
        f = db.src["quests"].get(q, "data/quests")
        stages = D(d.get("stages"))
        if not stages:
            err("quests", f, q, "quest has no stages")
            continue
        if d.get("cat") not in QUEST_CATS:
            warn("quests", f, q, "cat '%s' is not one of %s" % (d.get("cat"), "|".join(QUEST_CATS)))
        if "name" not in d:
            warn("quests", f, q, "missing 'name'")
        if d.get("loc") not in (None, "") and d.get("loc") not in db.locations:
            warn("quests", f, q, "loc '%s' is not a location id" % d.get("loc"))
        in_code = re.search(r"quest_set\(\s*\"%s\"" % re.escape(q), scripts_txt) is not None
        if d.get("template"):            # a job template: quests.gd copies it and sets the stages of the copy itself
            in_code = True
        ending = False
        for s, sd in stages.items():
            if not str(s).isdigit():
                err("quests", f, q, "stage key '%s' is not a number" % s)
                continue
            sd = D(sd)
            if "log" not in sd:
                warn("quests", f, "%s stage %s" % (q, s), "stage has no 'log' text")
            if sd.get("done") or sd.get("failed"):
                ending = True
            if s not in set_stages.get(q, set()) and not in_code and not later(q, s):
                warn("quests", f, "%s stage %s" % (q, s), "stage is never set by any quest_set() in the data")
        if not ending:
            warn("quests", f, q, "no stage has 'done' or 'failed': the quest can never be completed")


def prop_sprite(p, man):
    n = p.get("prop", "")
    if int(p.get("r", 0) or 0) == 1 and (n + "_r") in man:
        n += "_r"
    return n


def map_grids(m, props_man):
    """(wall grid, blocked-by-terrain grid, prop-blocked dict tile->prop id)."""
    w, h = int(m.get("w", 0)), int(m.get("h", 0))
    fk, wk = D(m.get("floor_key")), D(m.get("wall_key"))
    fl, wl = A(m.get("floor")), A(m.get("walls"))
    terr = [[False] * w for _ in range(h)]
    wall = [[False] * w for _ in range(h)]
    for y in range(h):
        frow = fl[y] if y < len(fl) and isinstance(fl[y], str) else ""
        wrow = wl[y] if y < len(wl) and isinstance(wl[y], str) else ""
        for x in range(w):
            ft = fk.get(frow[x], "") if x < len(frow) else ""
            if ft in ("", "water", "toxic_deep"):
                terr[y][x] = True
            if x < len(wrow) and wk.get(wrow[x], "") != "":
                wall[y][x] = True
    for q in ([] if m.get("drowns") else A(m.get("patches"))):             # floors that change: what may stand there is judged by the floor that comes  (not where the map is meant to be shut off then: "drowns")
        for y in range(int(q["y"]), int(q["y"]) + int(q["h"])):
            for x in range(int(q["x"]), int(q["x"]) + int(q["w"])):
                if 0 <= x < w and 0 <= y < h:
                    terr[y][x] = q.get("floor", "") in ("", "water", "toxic_deep")
    pb = {}
    for p in A(m.get("props")):
        if not isinstance(p, dict) or "door" in p or "if" in p or "x" not in p or "y" not in p:
            continue
        flat = bool(p.get("flat", False))
        if not p.get("solid", not flat):
            continue
        size = D(props_man.get(prop_sprite(p, props_man))).get("size", [1, 1])
        for dy in range(int(size[1])):
            for dx in range(int(size[0])):
                pb[(int(p["x"]) + dx, int(p["y"]) + dy)] = p.get("id", p.get("prop", "?"))
    return wall, terr, pb


def check_maps(db, exprs):
    props_man, roofs_man, walls_man = manifest("props"), manifest("roofs"), manifest("walls")
    announced = announced_ids()
    floors = asset_ids("floors", ".png") | asset_ids("floors", ".webp") | {"toxic_deep"}
    wall_mats = {re.sub(r"_\d+_.*$", "", k) for k in walls_man}
    scripts_txt = all_script_text()
    used_maps = set()
    if db.start.get("map"):
        used_maps.add(db.start["map"])
    for d in db.locations.values():
        if d.get("map"):
            used_maps.add(d["map"])

    def target(file, who, to, what):
        if to == "world":
            return
        parts = str(to).split(":")
        if parts[0] != "map" or len(parts) < 2:
            err("maps", file, who, "%s '%s' must be 'world' or 'map:<map id>:<spawn>'" % (what, to))
            return
        mid = parts[1]
        spawn = parts[2] if len(parts) > 2 else "default"
        used_maps.add(mid)
        if mid == "@OUT" and who.startswith("wreck_"): return             # the inside of a wreck: Shore.ensure_inside() puts the beach there
        if mid.startswith("s_") and mid[2:] in db.locations: return      # a generated place, built when somebody walks in
        if mid not in db.maps:
            if ('"%s"' % mid) in scripts_txt:
                warn("maps", file, who, "%s -> map '%s' has no file (a script mentions the id, maybe a runtime map)" % (what, mid))
            else:
                err("maps", file, who, "%s -> map '%s' does not exist (data/maps/%s.json)" % (what, mid, mid))
        elif spawn not in D(db.maps[mid].get("spawns")):
            err("maps", file, who, "%s -> map '%s' has no spawn '%s' (has: %s)" % (what, mid, spawn, ", ".join(sorted(D(db.maps[mid].get("spawns"))))))

    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            if name in ("goto_map", "visited") and args and lit(args[0]) is not None:
                mid = lit(args[0])
                if name == "goto_map":
                    sp = lit(args[1]) if len(args) > 1 else "default"
                    target(file, ident, "map:%s:%s" % (mid, sp if sp is not None else "default"), "%s: goto_map()" % where)
                elif mid not in db.maps and ('"%s"' % mid) not in scripts_txt:
                    err("maps", file, ident, "%s: visited('%s'): map does not exist" % (where, mid))

    for mid, m in db.maps.items():
        f = db.map_file[mid]
        if m.get("id") != mid:
            err("maps", f, mid, "'id' is '%s' but the file name says '%s'" % (m.get("id"), mid))
        try:
            w, h = int(m["w"]), int(m["h"])
        except Exception:
            err("maps", f, mid, "missing or invalid 'w' / 'h'")
            continue
        fl = A(m.get("floor"))
        if len(fl) != h or any(not isinstance(r, str) or len(r) != w for r in fl):
            err("maps", f, mid, "'floor' must be %d rows of %d characters" % (h, w))
        wl = A(m.get("walls"))
        if wl and (len(wl) != h or any(not isinstance(r, str) or len(r) != w for r in wl)):
            err("maps", f, mid, "'walls' must be %d rows of %d characters" % (h, w))
        used_f = set("".join(r for r in fl if isinstance(r, str)))
        for ch, ft in D(m.get("floor_key")).items():
            if ch in used_f and ft not in floors:
                err("maps", f, mid, "floor '%s' (key '%s') is not available in assets/floors" % (ft, ch))
        for ch in used_f - set(D(m.get("floor_key"))) - {" "}:
            warn("maps", f, mid, "floor character '%s' is not in floor_key (those tiles are void)" % ch)
        used_w = set("".join(r for r in wl if isinstance(r, str)))
        for ch, wm in D(m.get("wall_key")).items():
            if ch in used_w and wm not in wall_mats:
                err("maps", f, mid, "wall material '%s' (key '%s') is not available in assets/walls" % (wm, ch))
        for ch in used_w - set(D(m.get("wall_key"))) - {".", " "}:
            warn("maps", f, mid, "wall character '%s' is not in wall_key (no wall is built there)" % ch)
        if m.get("region") not in (None, "") and m.get("region") not in db.regions:
            warn("maps", f, mid, "region '%s' is not in data/regions.json" % m.get("region"))
        for wk in A(m.get("weather")):
            if wk not in db.weather:
                err("maps", f, mid, "weather kind '%s' is not in data/weather.json" % wk)
        for n, q in enumerate(A(m.get("patches"))):
            if not isinstance(q, dict) or any(not isinstance(q.get(k), int) for k in ("x", "y", "w", "h")) or (q.get("floor") and q["floor"] not in floors):
                err("maps", f, mid, "patches[%d] needs x, y, w, h and a floor from assets/floors" % n)
        wall, terr, pb = map_grids(m, props_man)

        def inside(x, y):
            return 0 <= x < w and 0 <= y < h

        def why_blocked(x, y):
            if not inside(x, y):
                return "outside the map"
            if wall[y][x]:
                return "inside a wall"
            if terr[y][x]:
                return "on a void / water tile"
            if (x, y) in pb:
                return "on the solid prop '%s'" % pb[(x, y)]
            return ""
        # props
        ids = {}
        for n, p in enumerate(A(m.get("props"))):
            if not isinstance(p, dict):
                err("maps", f, mid, "props[%d] must be an object" % n)
                continue
            pid = p.get("id", "p%d" % (n + 1))
            who = "%s/%s" % (mid, pid)
            if pid in ids:
                err("maps", f, who, "duplicate prop id")
            ids[pid] = True
            if not (isinstance(p.get("x"), (int, float)) and isinstance(p.get("y"), (int, float))):
                err("maps", f, who, "prop has no x / y")
                continue
            if not inside(int(p["x"]), int(p["y"])) and p.get("solid", True):                       # (scenery nobody can touch, such as the roofs behind a front, may stand outside)
                err("maps", f, who, "prop at %s,%s is outside the map" % (p["x"], p["y"]))
            if "door" in p:
                dt = D(p["door"]).get("type", "wood")
                for stt in ("open", "closed"):
                    if ("door_%s_%s" % (dt, stt)) not in props_man:
                        err("maps", f, who, "door type '%s': sprite door_%s_%s is not in assets/props/manifest.json" % (dt, dt, stt))
            elif "prop" in p:
                if p["prop"] not in props_man:
                    if p["prop"] in announced:
                        warn("maps", f, who, "prop '%s' is announced in ARCHITECTURE.md but not in assets/props/manifest.json yet (invisible)" % p["prop"])
                    else:
                        err("maps", f, who, "prop '%s' is not in assets/props/manifest.json" % p["prop"])
            if "state_sprite" in p and p["state_sprite"] not in props_man:
                err("maps", f, who, "state_sprite '%s' is not in assets/props/manifest.json" % p["state_sprite"])
            if "to" in p:
                target(f, who, p["to"], "prop 'to'")
            if p.get("container") is not None and not isinstance(p["container"], dict):      # null switches a default of data/props.json off
                err("maps", f, who, "'container' must be an object (or null to switch the default of data/props.json off)")
        for z in A(m.get("zones")):
            if isinstance(z, dict) and z.get("roof"):
                rn = "%s_%sx%s" % (z["roof"], z.get("w"), z.get("h"))
                if rn not in roofs_man:
                    warn("maps", f, "%s/zone %s" % (mid, z.get("id", "?")), "roof '%s' is not in assets/roofs/manifest.json (building has no exterior)" % rn)
        # spawns
        spawns = D(m.get("spawns"))
        if "default" not in spawns:
            err("maps", f, mid, "missing spawns.default")
        for sn, sp in spawns.items():
            if not (isinstance(sp, list) and len(sp) == 2):
                err("maps", f, "%s/spawn %s" % (mid, sn), "spawn must be [x, y]")
                continue
            why = why_blocked(int(sp[0]), int(sp[1]))
            if why:
                err("maps", f, "%s/spawn %s" % (mid, sn), "spawn %s,%s is %s" % (sp[0], sp[1], why))
        # actors
        aids = {}
        for n, a in enumerate(A(m.get("actors"))):
            if not isinstance(a, dict):
                continue
            aid = a.get("id", "a%d" % (n + 1))
            who = "%s/%s" % (mid, aid)
            if aid in aids:
                err("maps", f, who, "duplicate actor id")
            aids[aid] = True
            if not (isinstance(a.get("x"), (int, float)) and isinstance(a.get("y"), (int, float))):
                err("maps", f, who, "actor has no x / y")
                continue
            why = why_blocked(int(a["x"]), int(a["y"]))
            if why.startswith("on the solid prop"):
                warn("maps", f, who, "actor at %s,%s stands %s (the engine moves it to a free tile nearby)" % (a["x"], a["y"], why))
            elif why and not (a.get("swims") and why.startswith("on a void")):
                err("maps", f, who, "actor at %s,%s is %s (the engine moves it to some free tile nearby)" % (a["x"], a["y"], why))
        # exits and triggers
        for n, e in enumerate(A(m.get("exits"))):
            if not isinstance(e, dict):
                continue
            who = "%s/exit %d" % (mid, n + 1)
            target(f, who, e.get("to", "world"), "exit")
            x, y, ew, eh = int(e.get("x", -1)), int(e.get("y", -1)), int(e.get("w", 1)), int(e.get("h", 1))
            if not inside(x, y) or not inside(x + ew - 1, y + eh - 1):
                err("maps", f, who, "exit rectangle %d,%d %dx%d leaves the map" % (x, y, ew, eh))
            elif all(wall[j][i] or terr[j][i] for j in range(y, y + eh) for i in range(x, x + ew)):
                err("maps", f, who, "every tile of the exit is blocked: it can never be entered")
        noid = 0
        tids = {}
        for n, t in enumerate(A(m.get("triggers"))):
            if not isinstance(t, dict):
                continue
            who = "%s/trigger %s" % (mid, t.get("id", n + 1))
            if "id" not in t:
                noid += 1
            elif t["id"] in tids:
                err("maps", f, who, "duplicate trigger id (the second one never fires once the first has)")
            tids[t.get("id")] = True
            if not inside(int(t.get("x", -1)), int(t.get("y", -1))):
                err("maps", f, who, "trigger is outside the map")
            if not t.get("do"):
                warn("maps", f, who, "trigger has no 'do'")
        if noid > 1:
            err("maps", f, mid, "%d triggers have no 'id': they share one 'done' entry, so only the first one ever fires" % noid)
        # reachability from the default spawn (doors count as passable)
        if "default" in spawns and isinstance(spawns["default"], list) and len(spawns["default"]) == 2:
            sx, sy = int(spawns["default"][0]), int(spawns["default"][1])
            if inside(sx, sy):
                seen, todo = {(sx, sy)}, [(sx, sy)]
                for sn in A(m.get("apart")):          # parts of a map that a jump leads to: their spawns are ways in as well
                    sp = spawns.get(sn)
                    if isinstance(sp, list) and len(sp) == 2 and (int(sp[0]), int(sp[1])) not in seen:
                        seen.add((int(sp[0]), int(sp[1])))
                        todo.append((int(sp[0]), int(sp[1])))
                while todo:
                    x, y = todo.pop()
                    o = y & 1
                    for nx, ny in ((x + 1, y), (x - 1, y), (x - 1 + o, y - 1), (x + o, y - 1), (x - 1 + o, y + 1), (x + o, y + 1)):
                        if inside(nx, ny) and (nx, ny) not in seen and not wall[ny][nx] and not terr[ny][nx] and (nx, ny) not in pb:
                            seen.add((nx, ny))
                            todo.append((nx, ny))
                for sn, sp in spawns.items():
                    if isinstance(sp, list) and len(sp) == 2 and (int(sp[0]), int(sp[1])) not in seen and not why_blocked(int(sp[0]), int(sp[1])):
                        warn("maps", f, "%s/spawn %s" % (mid, sn), "spawn cannot be reached on foot from spawns.default")
                for n, e in enumerate(A(m.get("exits"))):
                    if isinstance(e, dict):
                        x, y, ew, eh = int(e.get("x", -1)), int(e.get("y", -1)), int(e.get("w", 1)), int(e.get("h", 1))
                        if not any((i, j) in seen for j in range(y, y + eh) for i in range(x, x + ew)):
                            warn("maps", f, "%s/exit %d" % (mid, n + 1), "exit cannot be reached on foot from spawns.default")
                for n, a in enumerate(A(m.get("actors"))):
                    if isinstance(a, dict) and isinstance(a.get("x"), (int, float)) and isinstance(a.get("y"), (int, float)):
                        if (int(a["x"]), int(a["y"])) not in seen and not why_blocked(int(a["x"]), int(a["y"])):
                            warn("maps", f, "%s/%s" % (mid, a.get("id", "a%d" % (n + 1))), "actor cannot be reached on foot from spawns.default")
    for mid in db.maps:
        if mid not in used_maps and ('"%s"' % mid) not in scripts_txt and not mid.startswith("wreck_"):
            warn("maps", db.map_file[mid], mid, "no location, exit, prop or goto_map() leads to this map")


def check_sites(db, exprs):
    """data/sites.json (templates of scripts/systems/sites.gd), data/buildings.json (building shells, generated by
    tools/buildings.py) and the "front" key of furniture in data/props.json."""
    S = D(getattr(db, "sites", {}))
    f = "data/sites.json"
    props_man, roofs_man, walls_man = manifest("props"), manifest("roofs"), manifest("walls")
    floors = asset_ids("floors", ".png") | asset_ids("floors", ".webp")
    wall_mats = {re.sub(r"_\d+_.*$", "", k) for k in walls_man}
    loot = D(getattr(db, "loot", {}))
    props_def = D(getattr(db, "props", {}))
    try:
        gens = re.findall(r'"(\w+)"', re.search(r"const GENS := \[(.*?)\]", read(os.path.join(ROOT, "scripts/systems/sites.gd")), re.S).group(1))
    except Exception:
        gens = []
    try:
        B = D(json.loads(read(os.path.join(ROOT, "data/buildings.json"))))
    except Exception:
        B = {}
    B = {k: v for k, v in B.items() if isinstance(v, dict) and "plan" in v}

    def has_prop(names):
        return [n for n in ([names] if isinstance(names, str) else A(names)) if n in props_man]

    # ---- types, places
    for k, d in D(S.get("types")).items():
        if gens and D(d).get("gen") not in gens:
            err("sites", f, "types.%s" % k, "gen '%s' is not a generator of sites.gd (%s)" % (D(d).get("gen"), ", ".join(gens)))
        if k not in LOC_TYPES:
            warn("sites", f, "types.%s" % k, "'%s' is not a location type" % k)
    for k, d in D(S.get("places")).items():
        if k.startswith("_"):
            continue
        if k not in db.locations:
            err("sites", f, "places.%s" % k, "'%s' is not a location id" % k)
        if gens and "gen" in D(d) and D(d)["gen"] not in gens:
            err("sites", f, "places.%s" % k, "gen '%s' is not a generator of sites.gd (%s)" % (D(d)["gen"], ", ".join(gens)))
    # ---- rooms
    for role, room in D(S.get("rooms")).items():
        room = D(room)
        if room.get("floor") and room["floor"] not in floors:
            err("sites", f, "rooms.%s" % role, "floor '%s' is not available in assets/floors" % room["floor"])
        if room.get("keeper") and room["keeper"] not in D(S.get("people")):
            err("sites", f, "rooms.%s" % role, "keeper '%s' is not in people" % room["keeper"])
        for n, it in enumerate(A(room.get("items"))):
            if not isinstance(it, list) or len(it) < 2:
                err("sites", f, "rooms.%s" % role, "items[%d] must be [prop | [alternatives], side, {options}]" % n)
                continue
            ok = has_prop(it[0])
            if not ok:
                err("sites", f, "rooms.%s" % role, "items[%d]: no sprite in assets/props for %s" % (n, it[0]))
                continue
            side, o = str(it[1]), D(it[2] if len(it) > 2 else {})
            if side not in ("c", "t", "on", "bar") and (side == "" or any(c not in "nwes" for c in side)):
                err("sites", f, "rooms.%s" % role, "items[%d] %s: side '%s' must be walls out of n w e s, or c, t, on, bar" % (n, ok[0], side))
            if "c" in o and o["c"] not in loot:
                err("sites", f, "rooms.%s" % role, "items[%d] %s: unknown loot table '%s'" % (n, ok[0], o["c"]))
            front = D(props_def.get(ok[0])).get("front", "")
            if front and side not in ("c", "t", "on", "bar") and not ok[0].startswith("f_table"):
                if front == "y" and all(c in "we" for c in side):
                    err("sites", f, "rooms.%s" % role, "items[%d] %s shows only its back at the walls '%s' (front 'y': use n)" % (n, ok[0], side))
                elif any(c in "es" for c in side):
                    warn("sites", f, "rooms.%s" % role, "items[%d] %s has a front and would turn its back to the viewer at a near wall ('%s')" % (n, ok[0], side))
    # ---- people, crews, themes, features, lore, styles
    for role, d in D(S.get("people")).items():
        d = D(d)
        for k in ("m", "f"):
            for tpl in A(d.get(k)):
                if tpl not in db.actors:
                    err("sites", f, "people.%s" % role, "unknown actor template '%s'" % tpl)
        if d.get("dialogue") and d["dialogue"] not in db.dialogues:
            err("sites", f, "people.%s" % role, "unknown dialogue '%s'" % d["dialogue"])
        st = D(d.get("barter")).get("stock")
        if isinstance(st, str) and st not in loot:
            err("sites", f, "people.%s" % role, "barter stock '%s' is not a loot table" % st)
    for k, d in D(S.get("crews")).items():
        d = D(d)
        who = [a[0] for a in A(d.get("actors")) if isinstance(a, list) and a] + ([d["boss"]] if d.get("boss") else [])
        if isinstance(d.get("extra"), list) and d["extra"]:
            who.append(d["extra"][0])
        for tpl in who:
            if tpl not in db.actors:
                err("sites", f, "crews.%s" % k, "unknown actor template '%s'" % tpl)
    for k, d in D(S.get("themes")).items():
        d = D(d)
        if d.get("entrance") and d["entrance"] not in props_man:
            err("sites", f, "themes.%s" % k, "entrance prop '%s' has no sprite" % d["entrance"])
        for tpl in A(d.get("enemies")):
            if tpl not in db.actors:
                err("sites", f, "themes.%s" % k, "unknown actor template '%s'" % tpl)
    for k, d in D(S.get("features")).items():
        for n, pr in enumerate(A(D(d).get("props"))):
            if isinstance(pr, list) and pr and not has_prop(pr[0]):
                err("sites", f, "features.%s" % k, "props[%d]: no sprite in assets/props for %s" % (n, pr[0]))
    for k, ids in D(S.get("lore")).items():
        for lid in A(ids):
            if lid not in D(getattr(db, "lore", {})):
                err("sites", f, "lore.%s" % k, "unknown lore id '%s'" % lid)
    shells = D(S.get("shells"))
    for k, d in shells.items():
        d = D(d)
        sizes = A(d.get("sizes")) or [[d.get("w"), d.get("h")]]
        if not any(("%s_%sx%s" % (k, s[0], s[1])) in roofs_man for s in sizes if isinstance(s, list) and len(s) == 2):
            err("sites", f, "shells.%s" % k, "no roof picture %s_<w>x<h> in assets/roofs for the sizes %s" % (k, sizes))
        if d.get("mat") and d["mat"] not in wall_mats:
            err("sites", f, "shells.%s" % k, "wall material '%s' is not available in assets/walls" % d["mat"])
    for k, d in D(S.get("styles")).items():
        d = D(d)
        for key in ("wall", "work_mat"):
            if d.get(key) and d[key] not in wall_mats:
                err("sites", f, "styles.%s" % k, "%s '%s' is not available in assets/walls" % (key, d[key]))
        for key in ("street", "square"):
            if d.get(key) and d[key] not in floors:
                err("sites", f, "styles.%s" % k, "%s '%s' is not available in assets/floors" % (key, d[key]))
        for key in ("homes", "public", "work"):
            for r in ([d[key]] if isinstance(d.get(key), str) else A(d.get(key))):
                if r not in shells:
                    err("sites", f, "styles.%s" % k, "%s: roof '%s' is not in shells" % (key, r))
        for key in ("guard", "folk_m", "folk_f"):
            for tpl in A(d.get(key)):
                if tpl not in db.actors:
                    err("sites", f, "styles.%s" % k, "%s: unknown actor template '%s'" % (key, tpl))
        if d.get("names") and d["names"] not in D(S.get("names")):
            err("sites", f, "styles.%s" % k, "names '%s' is not in names" % d["names"])
    # ---- tb: where the building shells stand
    tb = D(S.get("tb"))
    def shell(who, sid, layout=None):
        if sid not in B:
            err("sites", f, who, "building shell '%s' is not in data/buildings.json" % sid)
        elif layout is not None and layout not in [D(l).get("id") for l in A(B[sid].get("layouts"))]:
            err("sites", f, who, "building shell '%s' has no layout '%s'" % (sid, layout))
    for key in ("village_column", "town_column"):
        for n, col in enumerate(A(tb.get(key))):
            for spec in A(col):
                m = re.match(r"^(\w+)(?::(\w+))?(?:@(\w+))?$", str(spec))
                if not m:
                    err("sites", f, "tb.%s[%d]" % (key, n), "'%s' must read role[:keeper][@tb | @<shell id>]" % spec)
                    continue
                if m.group(1) not in D(S.get("rooms")):
                    err("sites", f, "tb.%s[%d]" % (key, n), "'%s': role '%s' is not in rooms" % (spec, m.group(1)))
                if m.group(3) and m.group(3) != "tb":
                    shell("tb.%s[%d]" % (key, n), m.group(3))
    for sid in A(tb.get("camp")):
        shell("tb.camp", sid)
    for pair in A(tb.get("ruin")):
        if isinstance(pair, list) and len(pair) == 2:
            shell("tb.ruin", pair[0], pair[1])
        else:
            err("sites", f, "tb.ruin", "entries must be [shell id, layout id]")
    for k, v in D(tb.get("farm")).items():
        for sid in ([v] if isinstance(v, str) else A(v)):
            shell("tb.farm.%s" % k, sid)
    for role, ch in D(tb.get("chance")).items():
        if role not in D(S.get("rooms")):
            warn("sites", f, "tb.chance", "role '%s' is not in rooms" % role)
    # ---- data/buildings.json
    bf = "data/buildings.json"
    for bid, d in B.items():
        size = A(d.get("size"))
        plan = A(d.get("plan"))
        if len(size) != 2 or len(plan) != size[1] or any(not isinstance(r, str) or len(r) != size[0] for r in plan):
            err("sites", bf, bid, "plan must be %s rows of %s characters" % (size[1:] or "?", size[:1] or "?"))
            continue
        if d.get("roof") not in roofs_man:
            err("sites", bf, bid, "roof picture '%s' is not in assets/roofs/manifest.json" % d.get("roof"))
        if d.get("mat") not in wall_mats:
            err("sites", bf, bid, "wall material '%s' is not available in assets/walls" % d.get("mat"))
        for key in ("floor", "porch"):
            if d.get(key) and d[key] not in floors:
                err("sites", bf, bid, "%s '%s' is not available in assets/floors" % (key, d[key]))
        if d.get("block") and d["block"] not in props_man:
            err("sites", bf, bid, "block prop '%s' has no sprite" % d["block"])
        for lay in A(d.get("layouts")):
            lay = D(lay)
            who = "%s/%s" % (bid, lay.get("id"))
            for n, pr in enumerate(A(lay.get("props"))):
                if not isinstance(pr, list) or len(pr) < 3:
                    err("sites", bf, who, "props[%d] must be [prop | [alternatives], x, y, r, {extra}]" % n)
                    continue
                ok = has_prop(pr[0])
                if not ok:
                    err("sites", bf, who, "props[%d]: no sprite in assets/props for %s" % (n, pr[0]))
                    continue
                x, y = int(pr[1]), int(pr[2])
                if not (0 <= x < size[0] and 0 <= y < size[1]) or plan[y][x] not in "_,:":
                    err("sites", bf, who, "props[%d] %s at (%d, %d) does not stand on floor, porch or canopy ground" % (n, ok[0], x, y))
                ex = D(pr[4] if len(pr) > 4 else {})
                if "c" in ex and ex["c"] not in loot:
                    err("sites", bf, who, "props[%d] %s: unknown loot table '%s'" % (n, ok[0], ex["c"]))
                front = D(props_def.get(ok[0])).get("front", "")
                r = int(pr[3]) if len(pr) > 3 else 0
                if front and not ok[0].startswith("f_table") and 0 < x and 0 < y:
                    west, north = plan[y][x - 1] == "#", plan[y - 1][x] == "#"
                    faces = ("x" if r == 0 else "y") if front == "x" else ("y" if r == 0 else "back")
                    if faces == "back" or (faces == "x" and north and not west) or (faces == "y" and west and not north):
                        warn("sites", bf, who, "props[%d] %s at (%d, %d) r %d does not stand with its back to its wall (run tools/buildings.py)" % (n, ok[0], x, y, r))
    # ---- furniture facing
    for pid, d in props_def.items():
        if isinstance(d, dict) and "front" in d:
            if d["front"] not in ("x", "y"):
                err("sites", db.src["props"].get(pid, "data/props.json"), pid, "front must be 'x' or 'y'")
            elif (pid + "_r") not in props_man:
                warn("sites", db.src["props"].get(pid, "data/props.json"), pid, "has a front but no turned picture %s_r" % pid)
    for mid, m in db.maps.items():
        wl = A(m.get("walls"))
        def is_wall(x, y):
            return 0 <= y < len(wl) and isinstance(wl[y], str) and 0 <= x < len(wl[y]) and wl[y][x] not in (".", " ")
        for pr in A(m.get("props")):
            if not isinstance(pr, dict) or "prop" not in pr or "x" not in pr:
                continue
            front = D(props_def.get(pr["prop"])).get("front", "")
            if not front or str(pr["prop"]).startswith("f_table"):
                continue
            r = 1 if int(pr.get("r", 0) or 0) == 1 else 0
            size = D(props_man.get(prop_sprite(pr, props_man))).get("size", [1, 1])
            x, y = int(pr["x"]), int(pr["y"])
            west = all(is_wall(x - 1, y + j) for j in range(int(size[1])))
            north = all(is_wall(x + i, y - 1) for i in range(int(size[0])))
            west_any = any(is_wall(x - 1, y + j) for j in range(int(size[1])))
            north_any = any(is_wall(x + i, y - 1) for i in range(int(size[0])))
            faces = ("x" if r == 0 else "y") if front == "x" else ("y" if r == 0 else "back")
            if faces == "back" or (faces == "x" and north and not west_any) or (faces == "y" and west and not north_any):
                warn("sites", db.map_file[mid], pr.get("id", pr["prop"]), "%s at (%d, %d) r %d does not stand with its back to its wall (front '%s')" % (pr["prop"], x, y, r, front))


def check_locations(db, exprs):
    sfile = lambda cat, i: db.src[cat].get(i, "data/" + cat)
    for l, d in db.locations.items():
        f = sfile("locations", l)
        if d.get("region") not in db.regions:
            err("locations", f, l, "unknown region '%s'" % d.get("region"))
        x, y = d.get("x"), d.get("y")
        if not (isinstance(x, (int, float)) and isinstance(y, (int, float))):
            err("locations", f, l, "missing x / y")
        elif not (0 <= x <= WORLD_W and 0 <= y <= WORLD_H):
            err("locations", f, l, "coordinates %s,%s are outside the %dx%d world map" % (x, y, WORLD_W, WORLD_H))
        if d.get("map") not in (None, ""):
            if d["map"] not in db.maps:
                err("locations", f, l, "map '%s' does not exist (data/maps/%s.json)" % (d["map"], d["map"]))
            else:
                sp = d.get("spawn", "from_world")
                if sp not in D(db.maps[d["map"]].get("spawns")):
                    warn("locations", f, l, "map '%s' has no spawn '%s' (the player arrives at 'default')" % (d["map"], sp))
        if d.get("type") not in LOC_TYPES:
            warn("locations", f, l, "type '%s' is not one of the documented location types" % d.get("type"))
        if d.get("faction") not in (None, "") and d["faction"] not in db.factions and d["faction"] not in CANON_FACTIONS:
            warn("locations", f, l, "faction '%s' is not a faction id" % d["faction"])
        if "name" not in d:
            warn("locations", f, l, "missing 'name'")
    for r, d in db.regions.items():
        f = sfile("regions", r)
        c = d.get("center")
        if c is not None and not (isinstance(c, list) and len(c) == 2 and 0 <= c[0] <= WORLD_W and 0 <= c[1] <= WORLD_H):
            err("locations", f, r, "region center %s is outside the %dx%d world map" % (c, WORLD_W, WORLD_H))
        for wk in A(d.get("weather")):
            if wk not in db.weather:
                err("locations", f, r, "weather kind '%s' is not in data/weather.json" % wk)
    for fa, d in db.factions.items():
        if d.get("hq") not in (None, "") and d["hq"] not in db.locations:
            warn("locations", sfile("factions", fa), fa, "hq '%s' is not a location id" % d["hq"])
    st = db.start
    if st:
        if st.get("map") not in db.maps:
            err("locations", "data/start.json", "start", "start map '%s' does not exist" % st.get("map"))
        elif st.get("spawn", "default") not in D(db.maps[st["map"]].get("spawns")):
            err("locations", "data/start.json", "start", "start spawn '%s' does not exist on map '%s'" % (st.get("spawn"), st["map"]))
        for l in A(st.get("known")):
            if l not in db.locations:
                warn("locations", "data/start.json", "start", "known location '%s' is not defined in data/locations" % l)
        for fa in D(st.get("rep")):
            if fa not in db.factions and fa not in CANON_FACTIONS:
                warn("locations", "data/start.json", "start", "rep: '%s' is not a faction id" % fa)
    for file, ident, where, _kind, text in exprs:
        cs, _e = calls(text)
        for name, args in cs:
            if name == "discover" and args and lit(args[0]) is not None and lit(args[0]) not in db.locations:
                err("locations", file, ident, "%s: discover('%s'): unknown location" % (where, lit(args[0])))


def known_mods(db):
    """(exact keys, prefix keys, exact flags, flag prefixes) read by code: ARCHITECTURE.md section 3 plus a grep of scripts/."""
    exact = set("skill_all skill_points max_hp max_hp_pct ap ap_first_round ap_move ap_aimed ac dr_all dt_all taken_pct dmg_pct melee_dmg to_hit "
                "to_hit_melee to_hit_ranged aim_pct crit crit_mult sneak_dmg_pct sequence sight bright_penalty carry carry_pct regen rad_resist "
                "med_pct hunger_pct thirst_pct price_pct xp_pct wear_pct stability mut_slots".split())
    for a in db.attrs:
        exact.add("attr_" + a)
    for s in db.skills:
        exact.add("skill_" + s)
        exact.add("dmg_pct_" + s)
    for t in DTYPES:
        exact |= {"dr_" + t, "dt_" + t, "taken_pct_" + t}
    flags = set("ironhide rapid_knit spare_heart scar_memory bone_bloom shared_pain night_vision fearless mechanical".split())
    txt = all_script_text()
    prefixes, fprefixes = set(), {"immune_"}
    for m in re.finditer(r"\bmod\(\s*[\w.\[\]\"']+\s*,\s*\"(\w+)\"\s*(\+)?", txt):
        (prefixes if m.group(2) else exact).add(m.group(1))
    for m in re.finditer(r"\bhas_flag\(\s*[\w.\[\]\"']+\s*,\s*\"(\w+)\"\s*(\+)?", txt):
        (fprefixes if m.group(2) else flags).add(m.group(1))
    documented_prefixes = {"attr_", "skill_", "dr_", "dt_", "taken_pct_", "dmg_pct_"}
    return exact, prefixes - documented_prefixes, flags, fprefixes


def check_daily(db, exprs):
    """data/daily.json (what people of hand-made maps do all day) and data/smalltalk.json (ext/daily.gd)."""
    f = "data/daily.json"
    days, ok = parse_json(os.path.join(ROOT, f))
    man = manifest("props")
    need = {"post": 0, "stand": 2, "stroll": 2, "seat": 2, "fire": 2, "sleep": 2, "lie": 2, "work": 2, "guard": 1, "round": 0, "inside": 4, "sell": 3, "browse": 1}
    counters = tuple(D(parse_json(os.path.join(ROOT, "data/stalls.json"))[0]).get("counters", {}))
    ids = {}
    places = D(parse_json(os.path.join(ROOT, "data/props.json"))[0])
    for mid, people in D(days).items():
        m = db.maps.get(mid)
        if m is None:
            err("daily", f, mid, "no map with this id")
            continue
        w, h = int(m.get("w", 0)), int(m.get("h", 0))
        wall, terr, pb = map_grids(m, man)
        at, fires = {}, []
        for p in A(m.get("props")):
            if not isinstance(p, dict) or "x" not in p:
                continue
            sz = D(man.get(prop_sprite(p, man))).get("size", [1, 1])
            for dy in range(int(sz[1])):
                for dx in range(int(sz[0])):
                    at.setdefault((int(p["x"]) + dx, int(p["y"]) + dy), []).append(str(p.get("prop", "")))
            if p.get("prop") == "campfire" or p.get("station") == "campfire":
                fires.append((int(p["x"]), int(p["y"])))
            if "cot" in p:                       # a bunk that is part of a bigger picture
                at.setdefault((int(p["x"]), int(p["y"])), []).append("bunk")
            own = D(places.get(prop_sprite(p, man)))             # places to sit or lie that data/props.json gives a big picture: whoever names one of its tiles gets the nearest of them
            for kind, as_ in (("seats", "bench"), ("cots", "bunk")):
                if own.get(kind):
                    for dy in range(int(sz[1])):
                        for dx in range(int(sz[0])): at.setdefault((int(p["x"]) + dx, int(p["y"]) + dy), []).append(as_)
        ids[mid] = {a.get("id") for a in A(m.get("actors")) if isinstance(a, dict)}
        for aid, own in D(people).items():
            who = "%s.%s" % (mid, aid)
            if aid not in ids[mid]:
                err("daily", f, who, "nobody with this id is placed on the map")
            for day in ([own] if isinstance(own, list) else list(D(own).values())):
                last = -1.0
                for e in A(day):
                    if not isinstance(e, list) or len(e) < 2 or e[1] not in need or len(e) < 2 + need[e[1]]:
                        err("daily", f, who, "bad entry %s (known: %s)" % (json.dumps(e), ", ".join(need)))
                        continue
                    if not (0 <= e[0] < 24) or e[0] <= last:
                        err("daily", f, who, "the hours must rise from 0 to 24: %s" % json.dumps(e))
                    last = e[0]
                    for q in ([] if e[1] in ("post", "round") else e[2] if e[1] in ("guard", "browse") else [e[2:4]] + list(A(e[5]) if e[1] == "sell" and len(e) > 5 else [])):
                        x, y = int(q[0]), int(q[1])
                        if not (0 <= x < w and 0 <= y < h):
                            err("daily", f, who, "%s is outside the map" % json.dumps(e))
                            continue
                        here = at.get((x, y), [])
                        near = any(max(abs(x - a), abs(y - b)) <= 3 for a, b in fires)
                        if e[1] == "seat" and not any(k.startswith(("bench", "chair", "wh_bollard")) for k in here):
                            err("daily", f, who, "%s: no bench or chair stands there (%s)" % (json.dumps(e), ", ".join(here) or "nothing"))
                        elif e[1] == "fire" and not near:
                            err("daily", f, who, "%s: no campfire there" % json.dumps(e))
                        elif e[1] == "sleep" and not near and not any(k.startswith(("bed", "bunk")) for k in here):
                            err("daily", f, who, "%s: no bed and no campfire there (%s)" % (json.dumps(e), ", ".join(here) or "nothing"))
                        elif e[1] in ("stand", "work", "guard", "stroll", "lie", "inside", "sell", "browse") and (wall[y][x] or terr[y][x] or (x, y) in pb):
                            err("daily", f, who, "%s: that tile is blocked by %s" % (json.dumps(e), pb.get((x, y), "a wall or water")))
                        elif e[1] == "sell":
                            dx, dy = ((1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1))[int(e[4]) % 8]
                            if not any(k.startswith(counters) for n in (1, 2) for k in at.get((x + dx * n, y + dy * n), [])):
                                err("daily", f, who, "%s: no counter of data/stalls.json in front of %d, %d" % (json.dumps(e), x, y))
    f = "data/smalltalk.json"
    talks, ok = parse_json(os.path.join(ROOT, f))
    kinds = {"any", "folk", "raider", "soldier", "trader", "pilgrim", "scholar"} | set(db.actors) | {str(D(a).get("team", "")) for a in db.actors.values()}
    for s in ids.values():
        kinds |= s
    known = {"a", "b", "lines", "fire", "hostile", "map", "weather", "from", "to", "if", "w", "alone"}
    for i, t in enumerate(A(talks)):
        who = "%d" % i
        if isinstance(t, dict) and t.get("alone") and A(t.get("lines")):
            pass                             # said by one who sits up at night: any one of the lines
        elif not isinstance(t, dict) or len(A(D(t).get("lines"))) < 2:
            err("daily", f, who, "needs lines: at least two, spoken in turn by a and b")
            continue
        for k in set(t) - known:
            err("daily", f, who, "unknown key '%s'" % k)
        for k in ("a", "b"):
            if t.get(k, "any") not in kinds:
                err("daily", f, who, "%s: nobody is called or looks like '%s'" % (k, t.get(k)))
        if any(len(str(x)) > 110 for x in t["lines"]):
            warn("daily", f, who, "a line is longer than 110 letters: too long to read over a head")
        if ("from" in t) != ("to" in t):
            err("daily", f, who, "from and to belong together")
        if "map" in t and t["map"] not in db.maps:
            err("daily", f, who, "no map '%s'" % t["map"])
        for x in A(t.get("weather")):
            if x not in db.weather:
                err("daily", f, who, "no weather '%s'" % x)


def check_longroad(db, exprs):
    """data/longroad.json: who and what waits in the far places (ext/longroad.gd)."""
    f = "data/longroad.json"
    man = manifest("props")
    seen = []
    for e in A(D(db.longroad).get("places")):
        w = str(e.get("id"))
        if w in seen:
            err("longroad", f, w, "id used twice")
        if e.get("loc") not in db.locations:
            err("longroad", f, w, "loc '%s' is not a location id" % e.get("loc"))
        if ("tpl" in e) == ("prop" in e):
            err("longroad", f, w, "needs either 'tpl' or 'prop'")
        if "tpl" in e and e["tpl"] not in db.actors:
            err("longroad", f, w, "unknown actor template '%s'" % e["tpl"])
        if "prop" in e and e["prop"] not in man:
            err("longroad", f, w, "no picture for the prop '%s'" % e["prop"])
        if "dialogue" in e and e["dialogue"] not in db.dialogues:
            err("longroad", f, w, "unknown dialogue '%s'" % e["dialogue"])
        if "by" in e and e["by"][0] not in seen:
            err("longroad", f, w, "'by' names '%s', which does not stand before it in the list" % e["by"][0])
        for i in A(D(e.get("container")).get("items")):
            if i[0] not in db.items:
                err("longroad", f, w, "unknown item '%s'" % i[0])
        seen.append(w)
    for g, s in D(D(db.longroad).get("guests")).items():
        if g not in db.actors:
            err("longroad", f, g, "guest without an actor template")


def check_mods(db, exprs):
    exact, prefixes, flags, fprefixes = known_mods(db)
    txt = all_script_text()
    sfile = lambda cat, i: db.src[cat].get(i, "data/" + cat)

    def literal_in_code(k):
        return ('"%s"' % k) in txt

    def block(file, who, d, where):
        d = D(d)
        mods = d.get("mods")
        if mods is not None and not isinstance(mods, dict):
            err("mods", file, who, "%s'mods' must be an object {key: number}" % where)
            mods = {}
        for k, v in D(mods).items():
            if not isinstance(v, (int, float)) or isinstance(v, bool):
                err("mods", file, who, "%smods.%s must be a number (is %r)" % (where, k, v))
            if k in exact or any(k.startswith(p) for p in prefixes):
                continue
            if literal_in_code(k):
                continue
            hint = ""
            for pre, pool, what in (("attr_", db.attrs, "attribute"), ("skill_", db.skills, "skill"), ("dmg_pct_", db.skills, "skill"),
                                    ("dr_", DTYPES, "damage type"), ("dt_", DTYPES, "damage type"), ("taken_pct_", DTYPES, "damage type")):
                if k.startswith(pre) and k[len(pre):] not in pool:
                    hint = " ('%s' is not a %s id)" % (k[len(pre):], what)
                    break
            err("mods", file, who, "%smod key '%s' is not read by any code%s" % (where, k, hint))
        fl = d.get("flags")
        if fl is not None and not isinstance(fl, list):
            err("mods", file, who, "%s'flags' must be a list" % where)
            fl = []
        for k in A(fl):
            if k in flags or literal_in_code(k):
                continue
            pre = [p for p in fprefixes if isinstance(k, str) and k.startswith(p)]
            if pre:
                if pre[0] == "immune_" and k[len("immune_"):] not in db.statuses:
                    err("mods", file, who, "%sflag '%s': '%s' is not a status id" % (where, k, k[len("immune_"):]))
                continue
            err("mods", file, who, "%sflag '%s' is not read by any code" % (where, k))

    for cat in ("perks", "traits", "backgrounds", "statuses", "actors"):
        for i, d in getattr(db, cat).items():
            block(sfile(cat, i), i, d, "")
    for i, d in db.items.items():
        if "armor" in d:
            block(sfile("items", i), i, d["armor"], "armor.")
        if "pack" in d:
            block(sfile("items", i), i, d["pack"], "pack.")
    wflags = set(re.findall(r"flags\", \[\]\)\.has\(\"(\w+)\"\)", txt)) | set(re.findall(r"\"flags\"\]\.has\(\"(\w+)\"\)", txt))
    for i, d in list(db.items.items()) + [(a, {"weapon": x.get("natural")}) for a, x in db.actors.items() if x.get("natural")]:
        for k in A(D(d.get("weapon")).get("flags")):
            if k not in wflags and ('"%s"' % k) not in txt:
                f = sfile("items", i) if i in db.items else sfile("actors", i)
                err("mods", f, i, "weapon flag '%s' is not read by any code" % k)
    for i, d in db.affixes.items():
        f = sfile("affixes", i)
        block(f, i, d, "")
        if d.get("for", "weapon") not in ("weapon", "armor"):
            err("mods", f, i, "'for' must be weapon or armor")
        for key in ("only", "not"):
            for o in A(d.get(key)):
                # melee / ranged / a weapon skill, plus whatever trait names the affix code mentions (ammo, burst, armor, head, ...)
                if o not in ("melee", "ranged") and o not in db.skills and ('"%s"' % o) not in txt:
                    err("mods", f, i, "%s: '%s' is not melee, ranged, a skill id or a trait the affix code knows" % (key, o))
        for k in D(d.get("weapon")):
            if k not in ("dmg_pct", "dmg", "ap", "crit", "pen", "acc", "range", "mag", "dtype", "status", "flags") and ('"%s"' % k) not in txt:
                err("mods", f, i, "weapon.%s is not an affix key that code reads" % k)
    for i, d in db.mutations.items():
        f = sfile("mutations", i)
        for n, lv in enumerate(A(d.get("levels"))):
            block(f, i, lv, "levels[%d]." % n)
        for sp in A(d.get("specs")):
            block(f, i, sp, "specs[%s]." % D(sp).get("id", "?"))
        for sy in A(d.get("synergy")):
            block(f, i, sy, "synergy[%s]." % D(sy).get("with", "?"))
            if D(sy).get("with") not in db.mutations:
                err("mods", f, i, "synergy with unknown mutation '%s'" % D(sy).get("with"))
        for o in A(d.get("incompatible")):
            if o not in db.mutations:
                err("mods", f, i, "incompatible: unknown mutation '%s'" % o)
        if len(A(d.get("levels"))) == 0:
            warn("mods", f, i, "mutation has no 'levels'")
    for i, d in db.perks.items():
        f = sfile("perks", i)
        rq = D(d.get("req"))
        for a in D(rq.get("attrs")):
            if a not in db.attrs:
                err("mods", f, i, "req.attrs: unknown attribute '%s'" % a)
        for s in D(rq.get("skills")):
            if s not in db.skills:
                err("mods", f, i, "req.skills: unknown skill '%s'" % s)
        for p in A(rq.get("perks")):
            if p not in db.perks:
                err("mods", f, i, "req.perks: unknown perk '%s'" % p)
        if not d.get("mods") and not d.get("flags"):
            warn("mods", f, i, "perk has neither 'mods' nor 'flags' (fine only if code checks has_perk('%s'))" % i if ('"%s"' % i) not in txt else "")
    for i in list(findings):
        if i[4] == "":
            findings.remove(i)


def check_scripts(db, exprs):
    api = g_api()
    maps_or_code = lambda v: v in db.maps or ('"%s"' % v) in all_script_text()
    windows = asset_ids("../scripts/ui/windows", ".gd")
    ref = {
        "skill": ("skill", db.skills), "check": ("skill", db.skills), "train": ("skill", db.skills),
        "attr": ("attribute", db.attrs), "acheck": ("attribute", db.attrs),
        "has_mut": ("mutation", db.mutations), "knows_mut": ("mutation", db.mutations), "mutate": ("mutation", db.mutations), "grant_mut": ("mutation", db.mutations),
        "has_perk": ("perk", db.perks), "perk": ("perk", db.perks), "has_trait": ("trait", db.traits), "bg": ("background", db.backgrounds),
        "add_status": ("status", db.statuses), "cure": ("status", db.statuses), "lore": ("lore entry", db.lore),
        "companion": ("actor template", db.actors), "remove_companion": ("actor template", db.actors), "loyalty": ("actor template", db.actors),
    }
    set_flags, read_flags = set(), {}
    code = all_script_text()
    for file, ident, where, kind, text in exprs:
        if kind == "effect?":
            warn("scripts", file, ident, "%s: looks like an effect but the key is not one the engine documents (do, use, enter, ...): %s" % (where, text[:60]))
        cs, e = calls(text)
        if e:
            err("scripts", file, ident, "%s: %s in: %s" % (where, e, text[:90]))
            continue
        if re.search(r"(?<![=!<>])=(?!=)", mask_strings(text)[0]):
            err("scripts", file, ident, "%s: assignment '=' is not allowed in an expression: %s" % (where, text[:90]))
        if kind == "effect" and not cs:
            warn("scripts", file, ident, "%s: effect does not call anything: %s" % (where, text[:60]))
        for name, args in cs:
            if name not in api:
                if name not in BUILTINS:
                    err("scripts", file, ident, "%s: %s() is not a function of G (scripts/core/game.gd)" % (where, name))
                continue
            lo, hi = api[name]
            if not (lo <= len(args) <= hi):
                err("scripts", file, ident, "%s: %s() takes %s argument(s), got %d" % (where, name, lo if lo == hi else "%d to %d" % (lo, hi), len(args)))
                continue
            v = lit(args[0]) if args else None
            if v is None:
                continue
            if name in ref:
                what, pool = ref[name]
                if v not in pool:
                    err("scripts", file, ident, "%s: %s('%s'): unknown %s" % (where, name, v, what))
            elif name in ("rep", "rep_add", "member"):
                if v not in db.factions:
                    if v in CANON_FACTIONS:
                        warn("scripts", file, ident, "%s: %s('%s'): faction is canon but not defined in data/factions.json yet" % (where, name, v))
                    else:
                        err("scripts", file, ident, "%s: %s('%s'): unknown faction" % (where, name, v))
            elif name == "ending":
                if v not in db.endings:
                    warn("scripts", file, ident, "%s: ending('%s') is not defined in data/endings.json" % (where, v))
            elif name == "window":
                if v not in windows:
                    warn("scripts", file, ident, "%s: window('%s'): scripts/ui/windows/%s.gd does not exist (player sees 'not available in this build')" % (where, v, v))
            elif name == "weather":
                if v not in db.weather:
                    err("scripts", file, ident, "%s: weather('%s') is not in data/weather.json" % (where, v))
            elif name == "gender":
                if v not in ("m", "f"):
                    err("scripts", file, ident, "%s: gender('%s') must be 'm' or 'f'" % (where, v))
            elif name in ("set_flag", "add_num"):
                set_flags.add(v)
            elif name in ("flag", "num"):
                read_flags.setdefault(v, (file, ident, where))
            elif name == "since" and v not in db.quests:
                read_flags.setdefault(v, (file, ident, where))
    for fl, (file, ident, where) in sorted(read_flags.items()):
        if fl in set_flags or fl.startswith(ENGINE_FLAG_PREFIXES) or ('"%s"' % fl) in code:
            continue
        warn("scripts", file, ident, "%s: flag '%s' is read but never set by any set_flag() / add_num() in the data" % (where, fl))


CHECKS = [("items", check_items), ("actors", check_actors), ("assets", check_assets), ("dialogues", check_dialogues), ("quests", check_quests),
          ("maps", check_maps), ("daily", check_daily), ("longroad", check_longroad), ("sites", check_sites), ("locations", check_locations), ("mods", check_mods), ("scripts", check_scripts)]


def main():
    ap = argparse.ArgumentParser(description="Validate all game data under data/.")
    ap.add_argument("--only", default="", help="comma separated categories: " + ", ".join(CATEGORIES))
    ap.add_argument("--quiet", action="store_true", help="print errors and the summary only (no warnings)")
    ap.add_argument("--by-file", action="store_true", help="group the findings by file instead of by category")
    args = ap.parse_args()
    only = [c.strip() for c in args.only.split(",") if c.strip()]
    for c in only:
        if c not in CATEGORIES:
            print("unknown category '%s' (known: %s)" % (c, ", ".join(CATEGORIES)))
            return 2
    db = load_all()
    exprs = collect_exprs(db)
    for cat, fn in CHECKS:
        if only and cat not in only:
            continue
        try:
            fn(db, exprs)
        except Exception as e:                                  # one malformed file must not hide everything else
            import traceback
            tb = traceback.extract_tb(e.__traceback__)[-1]
            err(cat, "tools/validate_data.py", "-", "validator crashed in this category (%s: %s at line %d); data has an unexpected shape" % (type(e).__name__, e, tb.lineno))
    shown = [f for f in findings if (not only or f[1] in only)]
    seen, uniq = set(), []
    for f in shown:
        if f not in seen:
            seen.add(f)
            uniq.append(f)
    shown = uniq
    counts = {c: [0, 0] for c in CATEGORIES}
    for lvl, cat, _f, _i, _m in shown:
        counts[cat][0 if lvl == "ERROR" else 1] += 1
    visible = [f for f in shown if f[0] == "ERROR" or not args.quiet]
    sizes = ", ".join("%d %s" % (len(getattr(db, c)), c) for c in db.cats if getattr(db, c))
    print("validate_data: %s, %d maps, %d expressions" % (sizes, len(db.maps), len(exprs)))
    if args.by_file:
        for file in sorted({f[2] for f in visible}):
            print("\n%s" % file)
            for lvl, cat, _f, ident, msg in sorted((f for f in visible if f[2] == file), key=lambda f: (f[0], f[1], f[3])):
                print("  %-5s [%s] %s: %s" % (lvl, cat, ident, msg))
    else:
        for cat in CATEGORIES:
            rows = [f for f in visible if f[1] == cat]
            if not rows:
                continue
            print("\n== %s: %d error(s), %d warning(s)" % (cat, counts[cat][0], counts[cat][1]))
            for lvl, _c, file, ident, msg in sorted(rows, key=lambda f: (f[0], f[2], f[3])):
                print("  %-5s %s [%s] %s" % (lvl, file, ident, msg))
    print("\nSUMMARY   %-10s %7s %9s" % ("category", "errors", "warnings"))
    for cat in CATEGORIES:
        if only and cat not in only:
            continue
        print("          %-10s %7d %9d" % (cat, counts[cat][0], counts[cat][1]))
    te, tw = sum(c[0] for c in counts.values()), sum(c[1] for c in counts.values())
    print("VALIDATE %s: %d error(s), %d warning(s)" % ("FAILED" if te else "OK", te, tw))
    return 1 if te else 0


if __name__ == "__main__":
    sys.exit(main())
