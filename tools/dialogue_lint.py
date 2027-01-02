#!/usr/bin/env python3
"""Dialogue lint for Ashes of Tomorrow.

    ~/tools/venv/bin/python tools/dialogue_lint.py                 # every file in data/dialogues + data/rumours.json
    ~/tools/venv/bin/python tools/dialogue_lint.py generic camps   # only these files (name without .json)
    options: --quiet (errors and the summary only)   --info (also list INFO findings)   --stats (table per dialogue)
             --json (machine readable)   --strict (exit code 1 on warnings too)

It reads the same schema as scripts/ui/windows/dialogue.gd (docs/ARCHITECTURE.md section 5 plus the additions listed at
the top of that script) and walks every dialogue the way the window does, once for a normal player and once for a
player with INT 3 or less. One line per finding: `LEVEL file [dialogue/node] message`.

ERROR   the conversation breaks: a target that does not exist, a node without any way to the end, a node where every
        offered line may be disabled (the window then adds its own [Leave] line, but the author clearly forgot an
        exit), unknown skill / attribute / region / location ids, script strings that cannot parse, rumours that
        point at nothing or at a hidden place.
WARNING the conversation works but something is off: nodes nobody can reach, a start list or text list without a
        default, the INT <= 3 voice loses its exit, keys the window does not read (typos), unknown {placeholders},
        `fail` without a check, words from other games, a generic dialogue that breaks the contract.
INFO    worth a look: implicit ends, exits that depend on a condition, lines repeated in one node.
Exit code 1 when there is at least one ERROR.
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
DLG_DIR = os.path.join(ROOT, "data", "dialogues")
RUMOURS = os.path.join(ROOT, "data", "rumours.json")
SPECIAL = {"end", "barter", ""}

DLG_KEYS = {"name", "portrait", "start", "nodes", "barks", "shared", "about"}
NODE_KEYS = {"text", "speaker", "portrait", "do", "goto", "options"}
OPT_KEYS = {"text", "dumb_text", "to", "if", "once", "skill", "attr", "cost", "tag", "dumb", "any", "do", "fail", "fail_do"}
PLACEHOLDERS = {"name", "time", "hours", "bg", "rumour", "region", "Region", "place", "faction", "Faction", "about", "hazard", "rule", "daytime",
                "op_name", "op_owner", "op_Owner", "op_short", "op_who", "op_rival", "op_foe", "op_Foe", "op_why", "op_target", "op_target_owner", "op_line", "op_news", "op_want", "op_pay", "op_when", "op_prize"}   # op_*: the posts (scripts/systems/fronts.gd)
# never in this universe (docs/BRIEF.md); "caps" only as a word of its own
FOREIGN = [r"vault[- ]tec", r"pip[- ]?boy", r"\bbrahmin", r"deathclaw", r"radscorpion", r"\bnuka\b", r"brotherhood of steel",
           r"super mutant", r"\borcs?\b", r"\bzombies?\b", r"bottle ?caps?\b", r"\bstimpa(c|k)", r"\bghouls?\b"]
FOREIGN_CASE = [r"\bV\.?A\.?T\.?S\b", r"\bS\.P\.E\.C\.I\.A\.L\b"]
GENERIC_IDS = ["generic_settler", "generic_guard", "generic_merchant", "generic_innkeeper", "generic_doctor", "generic_farmer",
               "generic_scavenger", "generic_elder", "generic_mechanic", "generic_preacher", "generic_soldier", "generic_scrapper",
               "generic_archivist", "generic_warden", "generic_caravaneer", "generic_child"]

findings = []          # (level, file, where, message)


def add(level, file, where, msg):
    findings.append((level, file, where, msg))


def rel(p):
    return os.path.relpath(p, ROOT)


def load(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh, object_pairs_hook=lambda pairs: _no_dupes(pairs, path))
    except Exception as e:                                     # noqa: BLE001
        add("ERROR", rel(path), "-", "cannot read: %s" % e)
        return None


def _no_dupes(pairs, path):
    d = {}
    for k, v in pairs:
        if k in d:
            add("ERROR", rel(path), k, "key '%s' appears twice in one object (the first one is lost)" % k)
        d[k] = v
    return d


def load_cat(cat):
    """Merged dictionary of data/<cat>.json and data/<cat>/*.json, like scripts/core/db.gd."""
    out = {}
    single = os.path.join(ROOT, "data", cat + ".json")
    if os.path.isfile(single):
        try:
            out.update(json.load(open(single, encoding="utf-8")))
        except Exception:                                      # noqa: BLE001
            pass
    d = os.path.join(ROOT, "data", cat)
    if os.path.isdir(d):
        for f in sorted(os.listdir(d)):
            if f.endswith(".json"):
                try:
                    out.update(json.load(open(os.path.join(d, f), encoding="utf-8")))
                except Exception:                              # noqa: BLE001
                    pass
    return out


# ------------------------------------------------------------------ script strings
def g_api():
    api = {}
    try:
        txt = open(os.path.join(ROOT, "scripts", "core", "game.gd"), encoding="utf-8").read()
    except OSError:
        return api
    for m in re.finditer(r"^func (\w+)\(([^)]*)\)", txt, re.M):
        params = [p for p in m.group(2).split(",") if p.strip()]
        api[m.group(1)] = (len([p for p in params if "=" not in p]), len(params))
    return api


def mask(s):
    """Text with string contents blanked, or None when quotes or brackets do not balance."""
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
                return None
        else:
            out.append(ch)
            i += 1
    m = "".join(out)
    depth = 0
    for ch in m:
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth < 0:
                return None
    return m if depth == 0 else None


def calls(s):
    """[(function name, [argument source strings])] of every call on G in an expression."""
    m = mask(s)
    if m is None:
        return None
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
    return out


def lit(arg):
    a = arg.strip()
    if len(a) >= 2 and a[0] == a[-1] and a[0] in "'\"":
        return a[1:-1]
    return None


BUILTINS = {"int", "float", "str", "min", "max", "abs", "clamp", "floor", "ceil", "round", "randi", "randf", "len", "bool",
            "maxi", "mini", "maxf", "minf", "clampi", "clampf", "absi", "sign", "String", "range", "Vector2", "Vector2i"}


class World:
    def __init__(self):
        self.api = g_api()
        self.skills = load_cat("skills")
        self.attrs = load_cat("attrs")
        self.regions = load_cat("regions")
        self.locations = load_cat("locations")
        self.factions = load_cat("factions")
        self.items = load_cat("items")
        self.quests = load_cat("quests")


def check_expr(w, file, where, text, kind):
    if not isinstance(text, str):
        add("ERROR", file, where, "%s must be a string, found %s" % (kind, type(text).__name__))
        return
    cs = calls(text)
    if cs is None:
        add("ERROR", file, where, "%s does not parse (quotes or brackets): %s" % (kind, text[:80]))
        return
    if re.search(r"(?<![=!<>])=(?!=)", mask(text) or ""):
        add("ERROR", file, where, "%s contains an assignment '=': %s" % (kind, text[:80]))
    for name, args in cs:
        if name in BUILTINS:
            continue
        if w.api and name not in w.api:
            add("ERROR", file, where, "%s calls %s(), which G does not have" % (kind, name))
            continue
        if w.api:
            lo, hi = w.api[name]
            if not lo <= len(args) <= hi:
                add("ERROR", file, where, "%s: %s() takes %s argument(s), found %d" % (kind, name, lo if lo == hi else "%d to %d" % (lo, hi), len(args)))
        a0 = lit(args[0]) if args else None
        if a0 is None:
            continue
        if name == "discover":
            if a0 not in w.locations:
                add("ERROR", file, where, "discover('%s'): no such location" % a0)
            elif w.locations[a0].get("hidden"):
                add("ERROR", file, where, "discover('%s'): a hidden place must not be given away in talk" % a0)
        elif name == "in_region" and a0 not in w.regions:
            add("ERROR", file, where, "in_region('%s'): no such region" % a0)
        elif name in ("rep", "member", "rep_add") and w.factions and a0 not in w.factions:
            add("ERROR", file, where, "%s('%s'): no such faction" % (name, a0))
        elif name in ("skill", "check", "train") and a0 not in w.skills:
            add("ERROR", file, where, "%s('%s'): no such skill" % (name, a0))
        elif name in ("attr", "acheck") and a0 not in w.attrs:
            add("ERROR", file, where, "%s('%s'): no such attribute" % (name, a0))
        elif name in ("give", "take", "has_item", "give_random", "wearing") and w.items and a0 not in w.items:
            add("ERROR", file, where, "%s('%s'): no such item" % (name, a0))
        elif name in ("quest", "quest_set", "quest_done", "quest_advance") and w.quests and a0 not in w.quests:
            add("ERROR", file, where, "%s('%s'): no such quest" % (name, a0))
        elif name == "rumour" and a0 not in ("", "far") and a0 not in w.regions:
            add("ERROR", file, where, "rumour('%s'): use '', 'far' or a region id" % a0)


def check_text(file, where, text, what="text"):
    if not isinstance(text, str):
        return
    for m in re.finditer(r"\{(\w+)\}", text):
        if m.group(1) not in PLACEHOLDERS:
            add("WARNING", file, where, "%s uses the unknown placeholder {%s}" % (what, m.group(1)))
    low = text.lower()
    for pat in FOREIGN + FOREIGN_CASE:
        mt = re.search(pat, text if pat in FOREIGN_CASE else low)
        if mt:
            add("WARNING", file, where, "%s uses '%s', a word that does not belong to this universe" % (what, mt.group(0)))
    if re.search(r"[^\n ] {2,}[^\n ]", text):
        add("INFO", file, where, "%s has a double space" % what)
    if text != text.strip():
        add("INFO", file, where, "%s starts or ends with white space" % what)


def texts_of(node):
    t = node.get("text", "")
    if isinstance(t, list):
        return [e if isinstance(e, str) else e.get("text", "") for e in t if isinstance(e, (str, dict))]
    return [t] if isinstance(t, str) else []


# ------------------------------------------------------------------ one dialogue
def offered(opts, dumb):
    """Options a player of this voice can ever see (scripts/ui/windows/dialogue.gd, _goto)."""
    has_dumb = any(o.get("dumb") for o in opts)
    out = []
    for o in opts:
        if o.get("dumb") and not dumb:
            continue
        if dumb and has_dumb and not o.get("dumb") and not o.get("any"):
            continue
        out.append(o)
    return out


def can_be_disabled(o):
    return "cost" in o or (("skill" in o or "attr" in o) and "fail" not in o)


def always_there(o):
    return "if" not in o and not o.get("once") and not can_be_disabled(o)


_CMP = re.compile(r"^(.*?)\s*(>=|<=|==|!=|>|<)\s*(.*)$")
_OPPOSITE = {">=": "<", "<": ">=", ">": "<=", "<=": ">", "==": "!=", "!=": "=="}


def _bare(c):
    c = c.strip()
    while c.startswith("(") and c.endswith(")") and _balanced(c[1:-1]):
        c = c[1:-1].strip()
    return c


def _balanced(c):
    depth = 0
    for ch in c:
        depth += ch == "("
        depth -= ch == ")"
        if depth < 0:
            return False
    return depth == 0


def complement(a, b):
    """True when two conditions can never both be false: X / not X, and a simple comparison with its opposite."""
    a, b = _bare(a), _bare(b)
    for x, y in ((a, b), (b, a)):
        if x.startswith("not ") and _bare(x[4:]) == y:
            return True
    if " and " in a or " or " in a or " and " in b or " or " in b:
        return False
    ma, mb = _CMP.match(a), _CMP.match(b)
    if ma and mb and ma.group(1).strip() == mb.group(1).strip() and ma.group(3).strip() == mb.group(3).strip():
        return _OPPOSITE[ma.group(2)] == mb.group(2)
    return False


def steady(o):
    """A line that is there whenever its condition holds."""
    return not o.get("once") and not can_be_disabled(o)


def targets(o):
    out = [o.get("to", "end")]
    if "fail" in o and ("skill" in o or "attr" in o):
        out.append(o["fail"])
    return out


def lint_dialogue(w, file, did, d, stats):
    if not isinstance(d, dict):
        add("ERROR", file, did, "a dialogue must be an object")
        return
    nodes = d.get("nodes")
    if not isinstance(nodes, dict) or not nodes:
        add("ERROR", file, did, "dialogue has no 'nodes'")
        return
    for k in d:
        if k not in DLG_KEYS:
            add("WARNING", file, did, "key '%s' is not read by the dialogue window" % k)
    # ---- start
    starts = []
    st = d.get("start", "start")
    if isinstance(st, str):
        starts.append(st)
    elif isinstance(st, list):
        for i, e in enumerate(st):
            if not isinstance(e, dict) or "to" not in e:
                add("ERROR", file, did, "start[%d] must be {if?, to}" % i)
                continue
            starts.append(e["to"])
            if "if" in e:
                check_expr(w, file, "%s/start[%d]" % (did, i), e["if"], "if")
            elif i != len(st) - 1:
                add("WARNING", file, did, "start[%d] has no 'if': the %d entries after it are never used" % (i, len(st) - 1 - i))
        if st and all(isinstance(e, dict) and e.get("if") for e in st):
            starts.append("start")
            if "start" not in nodes:
                add("ERROR", file, did, "every start entry is conditional and there is no node 'start' to fall back to")
            else:
                add("WARNING", file, did, "start list has no default entry (falls back to the node 'start')")
    else:
        add("ERROR", file, did, "'start' must be a node id or a list of {if?, to}")
    for s in starts:
        if s not in nodes and s not in SPECIAL:
            add("ERROR", file, did, "start target '%s' does not exist" % s)
    for i, b in enumerate(d.get("barks", []) if isinstance(d.get("barks"), list) else []):
        bw = "%s/barks[%d]" % (did, i)
        if isinstance(b, dict):
            if "if" in b:
                check_expr(w, file, bw, b["if"], "if")
            check_text(file, bw, b.get("text", ""), "bark")
            if not b.get("text"):
                add("WARNING", file, bw, "bark has no text")
        else:
            check_text(file, bw, b, "bark")
    # ---- nodes
    n_opts = n_checks = n_words = 0
    for nid, n in nodes.items():
        who = "%s/%s" % (did, nid)
        if not isinstance(n, dict):
            add("ERROR", file, who, "node must be an object")
            continue
        for k in n:
            if k not in NODE_KEYS:
                add("WARNING", file, who, "key '%s' is not read by the dialogue window" % k)
        if "text" not in n and "goto" not in n:
            add("WARNING", file, who, "node has no 'text'")
        t = n.get("text")
        if isinstance(t, list):
            for i, e in enumerate(t):
                if isinstance(e, dict):
                    if "if" in e:
                        check_expr(w, file, "%s text[%d]" % (who, i), e["if"], "if")
                    elif i != len(t) - 1:
                        add("WARNING", file, who, "text[%d] has no 'if': the variants after it are never shown" % i)
                elif isinstance(e, str) and i != len(t) - 1:
                    add("WARNING", file, who, "text[%d] is a plain string: the variants after it are never shown" % i)
            if t and all(isinstance(e, dict) and e.get("if") for e in t):
                add("WARNING", file, who, "every text variant is conditional: the node can show nothing")
        for tx in texts_of(n):
            check_text(file, who, tx)
            n_words += len(tx.split())
        for e in n.get("do", []) if isinstance(n.get("do"), list) else ([n["do"]] if "do" in n else []):
            check_expr(w, file, who, e, "do")
        if "goto" in n:
            if n["goto"] not in nodes and n["goto"] not in SPECIAL:
                add("ERROR", file, who, "goto target '%s' does not exist" % n["goto"])
            if n.get("options"):
                add("WARNING", file, who, "node has 'goto' and 'options': the options are never shown")
            continue
        opts = n.get("options", [])
        if not isinstance(opts, list):
            add("ERROR", file, who, "'options' must be a list")
            continue
        if not opts:
            add("INFO", file, who, "no options: the window shows its own [End] line")
        seen_text = {}
        for i, o in enumerate(opts):
            ow = "%s option %d" % (who, i + 1)
            if not isinstance(o, dict):
                add("ERROR", file, ow, "option must be an object")
                continue
            n_opts += 1
            for k in o:
                if k not in OPT_KEYS:
                    add("WARNING", file, ow, "key '%s' is not read by the dialogue window" % k)
            if not o.get("text"):
                add("WARNING", file, ow, "option has no 'text'")
            check_text(file, ow, o.get("text", ""), "option")
            check_text(file, ow, o.get("dumb_text", ""), "dumb_text")
            n_words += len(str(o.get("text", "")).split())
            if "to" not in o:
                add("INFO", file, ow, "option has no 'to': it ends the conversation")
            for key in ("to", "fail"):
                if key in o and o[key] not in nodes and o[key] not in SPECIAL:
                    add("ERROR", file, ow, "'%s' target '%s' does not exist" % (key, o[key]))
            if "if" in o:
                check_expr(w, file, ow, o["if"], "if")
            for key in ("do", "fail_do"):
                v = o.get(key, [])
                for e in v if isinstance(v, list) else [v]:
                    check_expr(w, file, ow, e, key)
            for key, table, label in (("skill", w.skills, "skill"), ("attr", w.attrs, "attribute")):
                if key in o:
                    v = o[key]
                    n_checks += 1
                    if not (isinstance(v, list) and len(v) == 2 and isinstance(v[1], (int, float))):
                        add("ERROR", file, ow, "'%s' must be [id, value]" % key)
                    elif v[0] not in table:
                        add("ERROR", file, ow, "unknown %s '%s'" % (label, v[0]))
            if "cost" in o and not isinstance(o["cost"], (int, float)):
                add("ERROR", file, ow, "'cost' must be a number of tokens")
            if "fail" in o and "skill" not in o and "attr" not in o:
                add("WARNING", file, ow, "'fail' without 'skill' or 'attr' is never used")
            if "fail_do" in o and "fail" not in o:
                add("WARNING", file, ow, "'fail_do' without 'fail' never runs (the line is disabled instead of failing)")
            if o.get("dumb") and o.get("any"):
                add("INFO", file, ow, "'dumb' and 'any' together: 'dumb' wins, a normal player never sees the line")
            if o.get("dumb") and o.get("dumb_text"):
                add("WARNING", file, ow, "'dumb_text' on a 'dumb' line is never used (the line is only shown to INT <= 3)")
            if o.get("to") == nid and not o.get("do") and not o.get("once") and "skill" not in o and "attr" not in o \
                    and not n.get("do") and not o.get("cost"):
                add("INFO", file, ow, "leads back to its own node without any effect")
            key = (o.get("text", ""), o.get("if", ""), bool(o.get("dumb")))
            if o.get("text") and key in seen_text:
                add("INFO", file, ow, "same line as option %d of this node" % (seen_text[key] + 1))
            seen_text.setdefault(key, i)
        # per voice: can the player get stuck here?
        for dumb in (False, True):
            vis = offered([o for o in opts if isinstance(o, dict)], dumb)
            label = " for INT <= 3" if dumb else ""
            if opts and not vis:
                if dumb:
                    add("WARNING", file, who, "nothing is offered to INT <= 3 here (add 'dumb' or 'any' lines)")
                continue
            if any(can_be_disabled(o) for o in vis) and not any(always_there(o) for o in vis):
                add("ERROR", file, who, "possible dead end%s: every line here can be hidden or disabled (cost, or a check without 'fail')" % label)
    # ---- graph, per voice
    for dumb in (False, True):
        label = " for INT <= 3" if dumb else ""
        edges, sure, ends, sure_ends, pairs = {}, {}, set(), set(), {}
        for nid, n in nodes.items():
            if not isinstance(n, dict):
                continue
            if "goto" in n:
                g = n["goto"]
                if g in SPECIAL or g not in nodes:
                    ends.add(nid)
                    sure_ends.add(nid)
                    edges[nid], sure[nid] = [], []
                else:
                    edges[nid], sure[nid] = [g], [g]
                continue
            opts = [o for o in n.get("options", []) if isinstance(o, dict)] if isinstance(n.get("options", []), list) else []
            vis = offered(opts, dumb)
            if not vis:
                ends.add(nid)
                sure_ends.add(nid)                             # the automatic [End] line
            out, s_out = [], []
            for o in vis:
                for tg in targets(o):
                    if tg in SPECIAL or tg not in nodes:
                        ends.add(nid)
                        if always_there(o) and tg == o.get("to", "end"):
                            sure_ends.add(nid)
                    else:
                        out.append(tg)
                        if always_there(o) and tg == o.get("to", "end"):
                            s_out.append(tg)
            edges[nid], sure[nid] = out, s_out
            cond = [o for o in vis if isinstance(o.get("if"), str) and steady(o)]
            for i, o1 in enumerate(cond):                      # X / not X: one of the two lines is always offered
                for o2 in cond[i + 1:]:
                    if complement(o1["if"], o2["if"]):
                        pairs.setdefault(nid, []).append((o1.get("to", "end"), o2.get("to", "end")))
        seen, todo = set(), [s for s in starts if s in nodes]
        while todo:
            c = todo.pop()
            if c in seen:
                continue
            seen.add(c)
            todo += edges.get(c, [])
        if not dumb:
            reach_normal = set(seen)
            for nid in nodes:
                if nid not in seen:
                    stats["unreached"] = stats.get("unreached", 0) + 1
        else:
            for nid in nodes:
                if nid not in seen and nid not in reach_normal:
                    add("WARNING", file, "%s/%s" % (did, nid), "node cannot be reached from the start")
        for kind, e_map, e_ends in (("hard", edges, ends), ("sure", sure, sure_ends)):
            ok = set(e_ends)
            changed = True
            while changed:
                changed = False
                for nid, out in e_map.items():
                    if nid in ok:
                        continue
                    both = kind == "sure" and any(all(t in ok or t in SPECIAL or t not in nodes for t in pr) for pr in pairs.get(nid, []))
                    if any(o in ok for o in out) or both:
                        ok.add(nid)
                        changed = True
            for nid in sorted(seen):
                if nid in ok:
                    continue
                if kind == "hard":
                    add("ERROR", file, "%s/%s" % (did, nid), "no way out%s: from this node the conversation can never reach the end" % label)
                elif nid in _reaches(edges, ends):
                    add("INFO", file, "%s/%s" % (did, nid), "the way out%s depends on a condition, a price, a check or a one-time line" % label)
    stats["nodes"] = len(nodes)
    stats["options"] = n_opts
    stats["checks"] = n_checks
    stats["words"] = n_words
    stats["dumb"] = sum(1 for n in nodes.values() if isinstance(n, dict) for o in n.get("options", []) or []
                        if isinstance(o, dict) and (o.get("dumb") or o.get("dumb_text")))
    if did.startswith("generic_"):
        lint_generic(file, did, d, starts)


def _reaches(edges, ends):
    ok = set(ends)
    changed = True
    while changed:
        changed = False
        for nid, out in edges.items():
            if nid not in ok and any(o in ok for o in out):
                ok.add(nid)
                changed = True
    return ok


def lint_generic(file, did, d, starts):
    """The contract of wave 3: any NPC, four openings, six topics, reactions, rumours."""
    nodes = d["nodes"]
    if "name" in d or "portrait" in d:
        add("WARNING", file, did, "a generic dialogue must not fix 'name' or 'portrait' (the speaker brings both)")
    openings = set(s for s in starts if s in nodes)
    if len(openings) < 4:
        add("WARNING", file, did, "contract: needs at least 4 openings, has %d" % len(openings))
    hub = max(nodes.values(), key=lambda n: len(n.get("options", []) or []) if isinstance(n, dict) else 0)
    topics = [o for o in hub.get("options", []) if o.get("to") not in ("end",)]
    if len(topics) < 6:
        add("WARNING", file, did, "contract: needs at least 6 topics in its main node, has %d" % len(topics))
    blob = json.dumps(d)
    for what, pat in (("the region", r"in_region\(|\{region\}|\{about\}|\{hazard\}"), ("faction standing", r"npc_rep\(|npc_standing\(|npc_member\(|fac_standing\(|rep\("),
                      ("visible mutations", r"visible_mut\(|mut_view\("), ("the time of day", r"night\(\)|hour\(\)"),
                      ("rumours", r"rumour\(")):
        if not re.search(pat, blob):
            add("WARNING", file, did, "contract: does not react to %s" % what)
    if "{npc}" in blob:
        add("WARNING", file, did, "contract: {npc} must not be used")
    if not re.search(r'"dumb(_text)?"', blob):
        add("WARNING", file, did, "no line for INT <= 3")


# ------------------------------------------------------------------ rumours
def lint_rumours(w, dialogue_ids):
    if not os.path.isfile(RUMOURS):
        return 0
    file = rel(RUMOURS)
    d = load(RUMOURS)
    if not isinstance(d, dict):
        return 0
    count = 0
    ids = {}

    def one(r, where, region):
        nonlocal count
        if not isinstance(r, dict):
            add("ERROR", file, where, "a rumour must be an object {id, text, loc?, if?, do?}")
            return
        count += 1
        rid = r.get("id")
        if not rid:
            add("ERROR", file, where, "rumour has no 'id' (needed to remember that it was told)")
        elif rid in ids:
            add("ERROR", file, where, "rumour id '%s' is used twice (also %s)" % (rid, ids[rid]))
        else:
            ids[rid] = where
        if not r.get("text"):
            add("ERROR", file, where, "rumour has no text")
        check_text(file, where, r.get("text", ""), "rumour")
        for k in r:
            if k not in ("id", "text", "loc", "if", "do", "w"):
                add("WARNING", file, where, "key '%s' is not read by G.rumour()" % k)
        loc = r.get("loc")
        if loc is not None:
            if loc not in w.locations:
                add("ERROR", file, where, "loc '%s' is not a location" % loc)
            else:
                L = w.locations[loc]                                    # a hidden one (the lair of a boss) gets no mark by a rumour, it is only seen from further off: Game.rumour()
                if region and region in w.regions and L.get("region") != region:
                    add("INFO", file, where, "loc '%s' lies in %s, the rumour is told in %s" % (loc, L.get("region"), region))
        if "if" in r:
            check_expr(w, file, where, r["if"], "if")
        for e in r.get("do", []):
            check_expr(w, file, where, e, "do")

    regs = d.get("regions", {})
    for rid, block in regs.items():
        if rid not in w.regions:
            add("ERROR", file, rid, "'%s' is not a region" % rid)
        if not isinstance(block, dict):
            add("ERROR", file, rid, "region block must be an object")
            continue
        for key in ("about", "hazard"):
            lines = block.get(key, [])
            if not lines:
                add("WARNING", file, rid, "region has no '%s' lines ({%s} stays empty there)" % (key, key))
            for i, t in enumerate(lines):
                check_text(file, "%s/%s[%d]" % (rid, key, i), t, key)
        rs = block.get("rumours", [])
        if len(rs) < 3:
            add("WARNING", file, rid, "region has only %d rumour(s)" % len(rs))
        if not any(isinstance(r, dict) and r.get("loc") for r in rs):
            add("WARNING", file, rid, "no rumour of this region reveals a location")
        for i, r in enumerate(rs):
            one(r, "%s/%s" % (rid, r.get("id", i) if isinstance(r, dict) else i), rid)
    for rid in w.regions:
        if rid not in regs:
            add("WARNING", file, rid, "region has no rumours")
    for i, r in enumerate(d.get("any", [])):
        one(r, "any/%s" % (r.get("id", i) if isinstance(r, dict) else i), "")
    for fid, block in d.get("factions", {}).items():
        if fid != "" and w.factions and fid not in w.factions:
            add("ERROR", file, "factions/" + fid, "'%s' is not a faction" % fid)
        for i, t in enumerate(block.get("rule", []) if isinstance(block, dict) else []):
            check_text(file, "factions/%s/rule[%d]" % (fid, i), t, "rule")
    for k in d:
        if k not in ("regions", "any", "factions", "none", "about"):
            add("WARNING", file, k, "top-level key '%s' is not read by the game" % k)
    return count


# ------------------------------------------------------------------ main
def main(argv):
    flags = set(a for a in argv if a.startswith("--"))
    names = [a[:-5] if a.endswith(".json") else a for a in argv if not a.startswith("--")]
    w = World()
    files = sorted(f for f in os.listdir(DLG_DIR) if f.endswith(".json")) if os.path.isdir(DLG_DIR) else []
    if names:
        missing = [n for n in names if n + ".json" not in files and n != "rumours"]
        for n in missing:
            add("ERROR", "data/dialogues/%s.json" % n, "-", "no such dialogue file")
        files = [f for f in files if f[:-5] in names]
    stats, owner = {}, {}
    for f in files:
        path = os.path.join(DLG_DIR, f)
        d = load(path)
        if not isinstance(d, dict):
            if d is not None:
                add("ERROR", rel(path), "-", "top level must be an object {dialogue id: dialogue}")
            continue
        for did, dl in d.items():
            if did in owner:
                add("ERROR", rel(path), did, "dialogue id is also defined in %s (the later file wins)" % owner[did])
            owner[did] = rel(path)
            stats[did] = {"file": f}
            lint_dialogue(w, rel(path), did, dl, stats[did])
    n_rum = 0
    if not names or "rumours" in names:
        n_rum = lint_rumours(w, set(owner))
    if not names or "generic" in names:
        gfile = "data/dialogues/generic.json"
        if os.path.isfile(os.path.join(ROOT, gfile)):
            for gid in GENERIC_IDS:
                if gid not in owner:
                    add("ERROR", gfile, gid, "contract: the generic dialogue '%s' is missing" % gid)
    order = {"ERROR": 0, "WARNING": 1, "INFO": 2}
    findings.sort(key=lambda x: (order[x[0]], x[1], x[2]))
    count = {"ERROR": 0, "WARNING": 0, "INFO": 0}
    per_file = {}
    for lv, f, _w, _m in findings:
        count[lv] += 1
        per_file.setdefault(f, {"ERROR": 0, "WARNING": 0, "INFO": 0})[lv] += 1
    if "--json" in flags:
        print(json.dumps({"findings": [dict(level=a, file=b, where=c, message=e) for a, b, c, e in findings], "count": count, "stats": stats}, indent=1))
        return 1 if count["ERROR"] else 0
    for lv, f, where, msg in findings:
        if lv == "INFO" and "--info" not in flags:
            continue
        if lv == "WARNING" and "--quiet" in flags:
            continue
        print("%-7s %s [%s] %s" % (lv, f, where, msg))
    if "--stats" in flags:
        print("\n%-28s %-14s %5s %7s %6s %5s %6s" % ("dialogue", "file", "nodes", "options", "checks", "dumb", "words"))
        for did in sorted(stats, key=lambda k: (stats[k]["file"], k)):
            s = stats[did]
            print("%-28s %-14s %5d %7d %6d %5d %6d" % (did, s["file"], s.get("nodes", 0), s.get("options", 0), s.get("checks", 0), s.get("dumb", 0), s.get("words", 0)))
    print("\n%-34s %6s %8s %5s" % ("file", "errors", "warnings", "info"))
    all_files = sorted(set([rel(os.path.join(DLG_DIR, f)) for f in files]) | set(per_file) | (set([rel(RUMOURS)]) if n_rum else set()))
    for f in all_files:
        c = per_file.get(f, {"ERROR": 0, "WARNING": 0, "INFO": 0})
        print("%-34s %6d %8d %5d" % (f, c["ERROR"], c["WARNING"], c["INFO"]))
    tot_nodes = sum(s.get("nodes", 0) for s in stats.values())
    tot_opts = sum(s.get("options", 0) for s in stats.values())
    print("DIALOGUE LINT: %d file(s), %d dialogue(s), %d nodes, %d options, %d rumour(s): %d error(s), %d warning(s), %d info" % (
        len(files), len(stats), tot_nodes, tot_opts, n_rum, count["ERROR"], count["WARNING"], count["INFO"]))
    if count["ERROR"] or ("--strict" in flags and count["WARNING"]):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
