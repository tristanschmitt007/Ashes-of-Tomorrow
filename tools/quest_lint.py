#!/usr/bin/env python3
"""Quest lint (A28): reads data/quests/*.json together with every script string in data/ and the GDScript sources
and reports what a player could never finish.

    ~/tools/venv/bin/python tools/quest_lint.py                 full report
    ~/tools/venv/bin/python tools/quest_lint.py -q              only errors, warnings and the summary line
    ~/tools/venv/bin/python tools/quest_lint.py --quest kw_     only quests whose id contains the text
    ~/tools/venv/bin/python tools/quest_lint.py --epilogue      only the table of epilogue flags
    ~/tools/venv/bin/python tools/quest_lint.py --strict        warnings count as failures too (exit code 1)

Checks
  ERROR  quest_set / quest_advance of a quest or stage that does not exist; broken quest data (stage keys, types);
         "next" / "late" pointing at a missing stage; a counter or marker the game cannot read.
  WARN   quest that nothing starts; stage that nothing sets (unreachable); stage that is only set from a later
         stage of the same quest (quest_set never moves back); stage that leads nowhere (not final, and no later
         stage is ever set); quest without an end; conditions that ask for a stage that does not exist;
         flags that are read but that nothing sets; epilogue flags that nothing sets.
  INFO   flags that are set but never read; quests that cannot fail; counts.
Exit code 1 if there are errors (or warnings with --strict), else 0. The tool only reads; broken or half-written
files are reported and skipped.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ENGINE_FLAG_PREFIX = ("dlg_", "chk_", "read_", "dead_", "gone_", "member_")
COUNTER_KEYS = ("kill", "collect", "visit", "flag", "if")
MARK_KEYS = ("actor", "name", "prop", "map", "to")
STAGE_KEYS = {"log", "xp", "do", "done", "failed", "obj", "count", "next", "hours", "late", "mark", "loc", "if", "note", "_doc"}

RE_QSET = re.compile(r"""\bquest_set\(\s*['"]([A-Za-z0-9_]+)['"]\s*,\s*(\d+)""")
RE_QADV = re.compile(r"""\bquest_advance\(\s*['"]([A-Za-z0-9_]+)['"]\s*,\s*(\d+)""")
RE_QCMP = re.compile(r"""\bquest\(\s*['"]([A-Za-z0-9_]+)['"]\s*\)\s*(==|>=|<=|!=|>|<)\s*(\d+)""")
RE_QANY = re.compile(r"""\b(quest|quest_done|quest_active|quest_failed|quest_count|quest_hours_left|quest_track|quest_fail|quest_deadline)\(\s*['"]([A-Za-z0-9_]+)['"]""")
RE_FSET = re.compile(r"""\b(set_flag|add_num|set_num)\(\s*['"]([A-Za-z0-9_]+)['"]\s*(?:,\s*([^)]*))?\)""")
RE_FGET = re.compile(r"""(?<![A-Za-z0-9_])(flag|num)\(\s*['"]([A-Za-z0-9_]+)['"]\s*\)""")
RE_GD_STATE = re.compile(r"""state\[\s*"flags"\s*\]\[\s*"([A-Za-z0-9_]+)"\s*\]\s*=""")
RE_LITERAL = re.compile(r'"([a-z][a-z0-9_]{2,})"')
# flag names a script builds at run time: set_flag(id + "_dead"), set_flag("dead_" + id), "%s_betrayed" % id, set_flag("%s_%s" % [id, how])
RE_DYN_SUFFIX = re.compile(r'(?:set_flag\(|\[\s*"flags"\s*\]\[)[^"\n]*?\+\s*"(_[a-z0-9_]+)"')
RE_DYN_PREFIX = re.compile(r'(?:set_flag\(|\[\s*"flags"\s*\]\[)\s*(?:String\()?"([a-z][a-z0-9_]*_)"\s*\+')
RE_DYN_FMT_SUFFIX = re.compile(r'"%s(_[a-z0-9_]+)"\s*%')
RE_DYN_FMT_PREFIX = re.compile(r'"([a-z][a-z0-9_]*_)%s"\s*%')
RE_DYN_FMT_BOTH = re.compile(r'set_flag\(\s*"%s_%s"\s*%\s*\[\s*\w+\s*,\s*(\w+)\s*\]')
RE_WORD_LIST = re.compile(r'\[((?:\s*"[a-z0-9_]+"\s*,?)+)\]\.has\(\s*(\w+)\s*\)')


class Lint:
    def __init__(self):
        self.errors, self.warns, self.infos = [], [], []
        self.quests = {}        # id -> def
        self.qfile = {}         # id -> file
        self.strings = []       # (file, path, text) of every string in data/
        self.gd = {}            # file -> source
        self.sets = {}          # (quest, stage) -> [where]
        self.advs = {}          # (quest, stage) -> [where]
        self.cmps = []          # (quest, op, stage, where)
        self.qrefs = []         # (quest, where)
        self.flag_set = {}      # flag -> [where]
        self.flag_get = {}      # flag -> [where]
        self.literals = {}      # literal -> first gd file that contains it
        self.dyn_suffix = {}    # "_dead" -> where a script builds "<something>_dead"
        self.dyn_prefix = {}    # "dead_" -> where

    def err(self, where, text): self.errors.append("%s: %s" % (where, text))
    def warn(self, where, text): self.warns.append("%s: %s" % (where, text))
    def info(self, where, text): self.infos.append("%s: %s" % (where, text))

    # ------------------------------------------------------------ loading
    def load(self):
        for path in sorted(glob.glob(os.path.join(ROOT, "data", "**", "*.json"), recursive=True)):
            rel = os.path.relpath(path, ROOT)
            try:
                with open(path, encoding="utf-8") as fh:
                    data = json.load(fh)
            except (OSError, ValueError) as ex:
                self.warn(rel, "cannot be read as JSON, skipped (%s)" % str(ex)[:80])
                continue
            if rel.replace(os.sep, "/").startswith("data/quests/"):
                if not isinstance(data, dict):
                    self.err(rel, "a quest file must be an object of quests")
                else:
                    for qid, qd in data.items():
                        if qid.startswith("_"):
                            continue
                        if qid in self.quests:
                            self.err(rel, "quest '%s' is also defined in %s" % (qid, self.qfile[qid]))
                        self.quests[qid] = qd
                        self.qfile[qid] = rel
            self._walk(rel, "", data)
        for path in sorted(glob.glob(os.path.join(ROOT, "scripts", "**", "*.gd"), recursive=True)) + \
                sorted(glob.glob(os.path.join(ROOT, "tests", "*.gd"))):
            rel = os.path.relpath(path, ROOT)
            try:
                with open(path, encoding="utf-8") as fh:
                    self.gd[rel] = fh.read()
            except OSError:
                continue

    def _walk(self, rel, path, node):
        if isinstance(node, dict):
            for k, v in node.items():
                self._walk(rel, "%s/%s" % (path, k) if path else str(k), v)
        elif isinstance(node, list):
            for i, v in enumerate(node):
                self._walk(rel, "%s[%d]" % (path, i), v)
        elif isinstance(node, str):
            self.strings.append((rel, path, node))

    # ------------------------------------------------------------ references
    def scan(self):
        for rel, path, text in self.strings:
            if "(" not in text:
                continue
            self._scan_text(text, "%s %s" % (rel, _short(path)), rel, path)
        for rel, src in self.gd.items():
            is_test = rel.startswith("tests")
            for n, line in enumerate(src.split("\n"), 1):
                code = _strip_comment(line)
                if not is_test:
                    for m in RE_LITERAL.finditer(code):
                        self.literals.setdefault(m.group(1), rel)
                    if "(" in code:
                        self._scan_text(code, "%s:%d" % (rel, n), rel, "", script=True)
                    for m in RE_GD_STATE.finditer(code):
                        self.flag_set.setdefault(m.group(1), []).append("%s:%d" % (rel, n))
                    if "set_flag" in code or '"flags"' in code:
                        self._scan_dynamic(code, rel, n, src)

    def _scan_dynamic(self, code, rel, n, src):
        where = "%s:%d" % (rel, n)
        for rx, store in ((RE_DYN_SUFFIX, self.dyn_suffix), (RE_DYN_FMT_SUFFIX, self.dyn_suffix),
                          (RE_DYN_PREFIX, self.dyn_prefix), (RE_DYN_FMT_PREFIX, self.dyn_prefix)):
            for m in rx.finditer(code):
                store.setdefault(m.group(1), where)
        m = RE_DYN_FMT_BOTH.search(code)
        if m:
            # set_flag("%s_%s" % [id, how]): the words `how` may be are listed in the same function, as [..].has(how)
            lines = src.split("\n")
            i = n - 1
            while i > 0 and not lines[i].startswith(("func ", "static func ")):
                i -= 1
                for wl in RE_WORD_LIST.finditer(lines[i]):
                    if wl.group(2) == m.group(1):
                        for word in re.findall(r'"([a-z0-9_]+)"', wl.group(1)):
                            self.dyn_suffix.setdefault("_" + word, where)

    def _scan_text(self, text, where, rel, path, script=False):
        for m in RE_QSET.finditer(text):
            self.sets.setdefault((m.group(1), int(m.group(2))), []).append((where, rel, path))
        for m in RE_QADV.finditer(text):
            self.advs.setdefault((m.group(1), int(m.group(2))), []).append((where, rel, path))
        for m in RE_QCMP.finditer(text):
            self.cmps.append((m.group(1), m.group(2), int(m.group(3)), where))
        for m in RE_QANY.finditer(text):
            self.qrefs.append((m.group(2), where))
        for m in RE_FSET.finditer(text):
            arg = (m.group(3) or "").strip()
            if m.group(1) == "set_flag" and arg in ("false", "0"):
                continue                      # clearing a flag does not make it true
            self.flag_set.setdefault(m.group(2), []).append(where)
        if not script:
            for m in RE_FGET.finditer(text):
                self.flag_get.setdefault(m.group(2), []).append(where)

    # ------------------------------------------------------------ quest checks
    def real_quests(self):
        return {q: d for q, d in self.quests.items() if isinstance(d, dict) and not d.get("template")}

    def stage_ids(self, qd):
        out = []
        st = qd.get("stages")
        if isinstance(st, dict):
            for k in st:
                if str(k).lstrip("-").isdigit():
                    out.append(int(k))
        return sorted(out)

    def setters(self, qid, n):
        """Everything that can put quest qid on stage n: [(where, kind, from_stage or None)]."""
        out = []
        for where, rel, path in self.sets.get((qid, n), []):
            out.append((where, "set", self._own_stage(qid, rel, path)))
        for where, rel, path in self.advs.get((qid, n), []):
            out.append((where, "advance", self._own_stage(qid, rel, path)))
        qd = self.quests.get(qid, {})
        for k, sd in (qd.get("stages") or {}).items():
            if not isinstance(sd, dict) or not str(k).isdigit():
                continue
            if _int(sd.get("next")) == n and "count" in sd:
                out.append(("stage %s next" % k, "next", int(k)))
            if _int(sd.get("late")) == n and "hours" in sd:
                out.append(("stage %s late" % k, "late", int(k)))
        if any(("quest_set(\"%s\"" % qid) in src or ("quest_set('%s'" % qid) in src for src in self.gd.values()) and not out:
            out.append(("script (dynamic stage)", "script", None))
        return out

    def _own_stage(self, qid, rel, path):
        """Stage of qid whose own `do` holds this effect (None when the effect lives elsewhere)."""
        if self.qfile.get(qid) != rel:
            return None
        m = re.match(r"^%s/stages/(\d+)/do" % re.escape(qid), path)
        return int(m.group(1)) if m else None

    def check_quests(self, only=""):
        quests = self.real_quests()
        for qid, qd in sorted(self.quests.items()):
            where = "%s %s" % (self.qfile[qid], qid)
            if not isinstance(qd, dict):
                self.err(where, "quest is not an object")
                continue
            if only and only not in qid:
                continue
            st = qd.get("stages")
            if not isinstance(st, dict) or not st:
                self.err(where, "quest has no stages")
                continue
            for k, sd in st.items():
                if not str(k).isdigit() or int(k) <= 0:
                    self.err(where, "stage key '%s' is not a positive number" % k)
                elif not isinstance(sd, dict):
                    self.err(where, "stage %s is not an object" % k)
                else:
                    self._check_stage_keys(where, qd, k, sd)
            if qd.get("template"):
                if not isinstance(qd.get("job"), dict):
                    self.err(where, "template quest without a \"job\" object")
                continue
            ids = self.stage_ids(qd)
            finals = [n for n in ids if isinstance(st[str(n)], dict) and (st[str(n)].get("done") or st[str(n)].get("failed"))]
            dones = [n for n in ids if isinstance(st[str(n)], dict) and st[str(n)].get("done")]
            reach = {}
            for n in ids:
                ss = self.setters(qid, n)
                # a setter inside the quest's own later (or same) stage can never fire: quest_set only moves forward
                good = [s for s in ss if s[2] is None or s[2] < n]
                reach[n] = (ss, good)
            started = any(k in ("set", "script") and f is None for n in ids for (_w, k, f) in reach[n][0])
            if not any(reach[n][0] for n in ids):
                self.warn(where, "nothing starts this quest (no quest_set for any of its stages)")
                continue
            if not started:
                self.warn(where, "only quest_advance() touches this quest, and that never starts one")
            for n in ids:
                ss, good = reach[n]
                if not ss:
                    self.warn(where, "stage %d is unreachable: nothing sets it" % n)
                elif not good:
                    self.warn(where, "stage %d is unreachable: it is only set from stage %s of the same quest, and quests never move back"
                              % (n, ", ".join(sorted({str(s[2]) for s in ss}))))
            if not finals:
                self.warn(where, "quest has no final stage (\"done\" or \"failed\")")
            elif not dones:
                self.warn(where, "quest can only fail: no stage has \"done\"")
            elif not any(reach[n][1] for n in dones):
                self.warn(where, "quest can never be completed: none of its \"done\" stages is reachable")
            for n in ids:
                if n in finals or not reach[n][1]:
                    continue
                if not any(reach[m][1] for m in ids if m > n):
                    self.warn(where, "stage %d leads nowhere: it is not final and nothing sets a later stage" % n)
            if dones and not [n for n in finals if n not in dones]:
                self.info(where, "cannot fail")
        # references from outside
        for (qid, n), wl in sorted(list(self.sets.items()) + list(self.advs.items())):
            if only and only not in qid:
                continue
            if qid not in self.quests:
                if not qid.startswith("job_"):
                    for where, rel, _p in wl:
                        (self.err if rel.startswith("data") else self.warn)(where, "sets stage %d of unknown quest '%s'" % (n, qid))
            elif qid in quests and n not in self.stage_ids(quests[qid]):
                for where, rel, _p in wl:
                    (self.err if rel.startswith("data") else self.warn)(where, "sets stage %d of quest '%s', which has no such stage" % (n, qid))
            elif qid not in quests:
                for where, _rel, _p in wl:
                    self.warn(where, "sets a stage of the template quest '%s' (templates are never played directly)" % qid)
        for qid, op, n, where in self.cmps:
            if only and only not in qid:
                continue
            if qid not in quests:
                continue
            ids = self.stage_ids(quests[qid])
            if not ids:
                continue
            if op == "==" and n != 0 and n not in ids:
                self.warn(where, "asks for quest('%s') == %d, but the quest has no stage %d" % (qid, n, n))
            elif op in (">=", ">") and n > max(ids):
                self.warn(where, "asks for quest('%s') %s %d, but its last stage is %d" % (qid, op, n, max(ids)))
        seen = set()
        for qid, where in self.qrefs:
            if qid in self.quests or qid.startswith("job_") or (qid, where) in seen or (only and only not in qid):
                continue
            seen.add((qid, where))
            (self.err if where.startswith("data") else self.warn)(where, "refers to unknown quest '%s'" % qid)

    def _check_stage_keys(self, where, qd, k, sd):
        st = qd["stages"]
        n = int(k)
        if "log" in sd and not isinstance(sd["log"], str):
            self.err(where, "stage %s: \"log\" must be text" % k)
        if not qd.get("template") and not str(sd.get("log", "")).strip():
            self.warn(where, "stage %s has no log text: the journal and the HUD have nothing to show" % k)
        if sd.get("done") and sd.get("failed"):
            self.err(where, "stage %s is both done and failed" % k)
        for key in ("next", "late"):
            if key in sd:
                t = _int(sd[key])
                if t is None or str(t) not in st:
                    self.err(where, "stage %s: \"%s\" points at stage %s, which does not exist" % (k, key, sd[key]))
                elif t <= n:
                    self.err(where, "stage %s: \"%s\" points back at stage %d (quests only move forward)" % (k, key, t))
        if "next" in sd and "count" not in sd:
            self.warn(where, "stage %s has \"next\" without \"count\": it never fires" % k)
        if "late" in sd and "hours" not in sd:
            self.warn(where, "stage %s has \"late\" without \"hours\": it never fires" % k)
        if "hours" in sd:
            if not isinstance(sd["hours"], (int, float)) or sd["hours"] <= 0:
                self.err(where, "stage %s: \"hours\" must be a positive number" % k)
            if sd.get("done") or sd.get("failed"):
                self.warn(where, "stage %s is final and has a deadline" % k)
        if "count" in sd:
            cl = sd["count"] if isinstance(sd["count"], list) else [sd["count"]]
            for c in cl:
                if not isinstance(c, dict) or not any(x in c for x in COUNTER_KEYS):
                    self.err(where, "stage %s: a counter needs one of %s" % (k, ", ".join(COUNTER_KEYS)))
                elif "n" in c and (not isinstance(c["n"], int) or c["n"] < 0):
                    self.err(where, "stage %s: counter \"n\" must be a whole number" % k)
            if sd.get("done") or sd.get("failed"):
                self.warn(where, "stage %s is final and has counters" % k)
        if "mark" in sd:
            ml = sd["mark"] if isinstance(sd["mark"], list) else [sd["mark"]]
            for m in ml:
                if not isinstance(m, dict) or not any(x in m for x in MARK_KEYS):
                    self.err(where, "stage %s: a marker needs one of %s" % (k, ", ".join(MARK_KEYS)))
                elif "map" in m and ("x" not in m or "y" not in m) and "actor" not in m and "prop" not in m and "name" not in m:
                    self.err(where, "stage %s: a marker on a map needs \"x\" and \"y\"" % k)
                elif m.get("as", "target") not in ("target", "ready"):
                    self.err(where, "stage %s: marker \"as\" must be target or ready" % k)
        for key in sd:
            if key not in STAGE_KEYS:
                self.info(where, "stage %s: unknown key \"%s\"" % (k, key))

    # ------------------------------------------------------------ flags
    def flag_origin(self, flag):
        """Where a flag comes from: list of setters, or a note for engine and script flags, or []."""
        if flag in self.flag_set:
            return self.flag_set[flag]
        if flag.startswith(ENGINE_FLAG_PREFIX):
            return ["engine (%s...)" % flag.split("_")[0]]
        if flag in self.literals:
            return ["script %s (name appears in the code)" % self.literals[flag]]
        for suf, where in sorted(self.dyn_suffix.items(), key=lambda x: -len(x[0])):
            if flag.endswith(suf) and len(flag) > len(suf):
                return ['script %s (builds "<id>%s")' % (where, suf)]
        for pre, where in sorted(self.dyn_prefix.items(), key=lambda x: -len(x[0])):
            if flag.startswith(pre) and len(flag) > len(pre):
                return ['script %s (builds "%s<id>")' % (where, pre)]
        return []

    def check_flags(self):
        for flag in sorted(self.flag_get):
            if not self.flag_origin(flag):
                wl = self.flag_get[flag]
                self.warn(wl[0], "flag '%s' is read (%d place%s) but nothing sets it" % (flag, len(wl), "" if len(wl) == 1 else "s"))
        unread = [f for f in sorted(self.flag_set) if f not in self.flag_get and f not in self.literals]
        for f in unread:
            self.info(self.flag_set[f][0], "flag '%s' is set but never read" % f)

    def epilogue(self):
        """[(flag, origin list)] for every flag data/endings.json reads."""
        flags = {}
        for rel, _path, text in self.strings:
            if rel.replace(os.sep, "/") != "data/endings.json":
                continue
            for m in RE_FGET.finditer(text):
                flags[m.group(2)] = True
        return [(f, self.flag_origin(f)) for f in sorted(flags)]

    def story_flags(self):
        """Flag names of the table in docs/STORY.md section 12."""
        path = os.path.join(ROOT, "docs", "STORY.md")
        out = []
        try:
            with open(path, encoding="utf-8") as fh:
                text = fh.read()
        except OSError:
            return out
        m = re.search(r"^#+\s*12[.\s].*?$(.*?)(?=^#+\s*13[.\s]|\Z)", text, re.M | re.S)
        if not m:
            return out
        for line in m.group(1).split("\n"):
            if line.startswith("|"):
                cell = line.split("|")[1]
                for f in re.findall(r"`([a-z][a-z0-9_<>]*)`", cell):
                    if "<" in f or f in out:
                        continue
                    out.append(f)
        return out


def _int(v):
    try:
        return int(v)
    except (TypeError, ValueError):
        return None


def _strip_comment(line):
    """A GDScript line without its comment (a # inside a string stays)."""
    quote = ""
    for i, ch in enumerate(line):
        if quote:
            if ch == quote and line[i - 1] != "\\":
                quote = ""
        elif ch in "\"'":
            quote = ch
        elif ch == "#":
            return line[:i]
    return line


def _short(path):
    return path if len(path) <= 70 else path[:34] + "..." + path[-33:]


def main(argv):
    quiet = "-q" in argv
    strict = "--strict" in argv
    only = ""
    if "--quest" in argv and argv.index("--quest") + 1 < len(argv):
        only = argv[argv.index("--quest") + 1]
    lint = Lint()
    lint.load()
    lint.scan()
    lint.check_quests(only)
    if not only:
        lint.check_flags()
    epi = lint.epilogue()
    open_epi = [f for f, o in epi if not o]
    if "--epilogue" in argv:
        _print_epilogue(lint, epi)
        return 0
    for e in lint.errors:
        print("ERROR  " + e)
    for w in lint.warns:
        print("WARN   " + w)
    if not quiet:
        for i in lint.infos:
            print("INFO   " + i)
        if not only:
            _print_epilogue(lint, epi)
    real = lint.real_quests()
    print("QUEST LINT: %d quests (%d templates) in %d files, %d stage setters, %d flags read, %d set; %d error(s), %d warning(s), %d epilogue flag(s) open"
          % (len(real), len(lint.quests) - len(real), len(set(lint.qfile.values())), len(lint.sets) + len(lint.advs),
             len(lint.flag_get), len(lint.flag_set), len(lint.errors), len(lint.warns), len(open_epi)))
    return 1 if lint.errors or (strict and lint.warns) else 0


def _print_epilogue(lint, epi):
    print("EPILOGUE FLAGS (read by data/endings.json): %d, of which %d have nothing that sets them" % (len(epi), len([1 for _f, o in epi if not o])))
    for f, origin in epi:
        if origin:
            print("  set   %-28s %s%s" % (f, origin[0], "  (+%d)" % (len(origin) - 1) if len(origin) > 1 else ""))
    for f, origin in epi:
        if not origin:
            print("  OPEN  %s" % f)
    story = lint.story_flags()
    if story:
        names = {f for f, _o in epi}
        unread = [f for f in story if f not in names]
        if unread:
            print("  listed in docs/STORY.md section 12 but not read by any epilogue: %s" % ", ".join(unread))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
