"""Writes the icon ids of tools/art_tripo_icons.py into the item data (text edit, one item per line stays as it is)."""
import os, re, json, glob, importlib.util, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
src = open(os.path.join(ROOT, 'tools', 'art_tripo_icons.py')).read()
MAP = eval(src[src.index('MAP = {') + 6:src.index('\nSIZE')])
want = {}
for pre, ids in MAP.items():
    for i in ids: want[i] = 't_' + ids[0]
done = set()
for f in sorted(glob.glob(os.path.join(ROOT, 'data', 'items', '*.json'))):
    lines = open(f).read().split('\n'); ch = False
    for n, ln in enumerate(lines):
        m = re.match(r'\s*"([a-z0-9_]+)":\s*\{', ln)
        if not m or m.group(1) not in want: continue
        iid = m.group(1); ic = want[iid]
        if '"icon":' in ln: new = re.sub(r'"icon":\s*"[^"]*"', '"icon": "%s"' % ic, ln, count=1)
        else: new = re.sub(r'("type":\s*"[^"]*")', r'\1, "icon": "%s"' % ic, ln, count=1)
        if new != ln: lines[n] = new; ch = True
        done.add(iid)
    if ch: open(f, 'w').write('\n'.join(lines))
    json.load(open(f))
print('icons set on', len(done), 'items; not found:', sorted(set(want) - done))
