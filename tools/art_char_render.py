"""Render character sheets: art_char_render.py [--threads N] [--samples N] <id> [<id> ...] | all | humans | layers | creatures"""
import sys, json, fcntl, time
from art_char_outfits import *
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); OUTD = ROOT + '/assets/chars'
SPECS = {}
def human(mod=None, sw=0., prop=None):
    Pp = poses()
    def f(i):
        p = {**Pp[i], 'sw': sw}
        if mod: p = mod(dict(BASE, **p), i)
        O = solve(p); O['prop'] = prop_frame(O, prop or 'short'); return O
    return f
def add3(a, b): return tuple(x + y for x, y in zip(a, b))
def m_hollow(p, i):
    if i < 21:
        p['sp'] = add3(p['sp'], (0, 20, 0)); p['hd'] = add3(p['hd'], (0, -16, 6)); p['root'] = add3(p['root'], (-.05, 0, -.05))
        if i < 12: p['hr'] = add3(p['hr'], (.02, -.05, .06)); p['hl'] = add3(p['hl'], (-.04, .12, .05))
    return p
def m_brute(p, i):
    if i < 21:
        p['sp'] = add3(p['sp'], (0, 16, 0)); p['hd'] = add3(p['hd'], (0, -10, 0)); p['root'] = add3(p['root'], (-.05, 0, -.04))
        if i < 12: p['hr'] = add3(p['hr'], (.05, -.17, .02)); p['hl'] = add3(p['hl'], (-.02, .27, .02))
        for k, s in (('fr', -1), ('fl', 1)): p[k] = (p[k][0], p[k][1] + s * .05, *p[k][2:])
    return p
def m_oren(p, i):
    if i < 12: p['hr'] = add3(p['hr'], (.03, -.08, .02)); p['hl'] = add3(p['hl'], (-.02, .12, .02)); p['sp'] = add3(p['sp'], (0, 5, 0)); p['hd'] = add3(p['hd'], (0, -5, 0))
    return p
HF = human(sw=.024)
def hspec(id, **kw): return {**dict(geo=OUT[id], rest=REST, bones=BONES, pose=human(sw=.024 if id[:2] == 'f_' else 0.), size=144, anchor=(72, 112), layer='body', scale=1., bare=not any(x in id for x in ('soldier', 'cultist', 'hazmat'))), **kw}
for i in OUT: SPECS[i] = hspec(i)
SPECS['m_mutant'].update(scale=1.14, size=176, anchor=(88, 138), pose=human(m_oren), bare=False)
SPECS['hollow'].update(pose=human(m_hollow), bare=False)
SPECS['hollow_brute'].update(scale=1.34, size=224, anchor=(112, 172), pose=human(m_brute), bare=False)
HOLD = dict(hold=OUT['f_jacket'], hpose=HF)
for i, f in HAIR.items(): SPECS[i] = dict(hspec('f_jacket'), geo=f, layer='hair', **HOLD)
for i, (f, k) in WEAP.items(): SPECS[i] = dict(hspec('f_jacket'), geo=f, layer='weapon', pose=human(sw=.024, prop=k), flash=(lambda i=i: flash(i)) if i in ('w_pistol', 'w_rifle', 'w_heavy') else None, **HOLD)
for i, f in MUTS.items(): SPECS[i] = dict(hspec('f_jacket'), geo=f, layer='mutation', variants=3 if i == 'mut_arc' else 1, **HOLD)
SPECS['mut_arc']['glow'] = .09; SPECS['mut_sunskin']['glow'] = .085; SPECS['mut_eyes']['glow'] = .16; SPECS['mut_choir']['glow'] = .08
LAYERS = [*HAIR, *WEAP, *MUTS]; HUMANS = list(OUT)
try:
    import art_char_creatures as C; SPECS.update(C.SPECS); CREATURES = list(C.SPECS)
except ImportError: CREATURES = []

def build(sp):
    n = sp.get('variants', 1); return [merge(sp['geo'](v) if n > 1 else sp['geo'](), sp['bones']) for v in range(n)]
def glow(st, V, N, g, R):
    m = g.mat[:, 2] > 0
    if not m.any(): return None
    v = V[m] @ R.T; n = N[m] @ R.T; f = np.clip((n @ st.M[:, 2]) * 1.5, 0, 1) * g.mat[m, 2]; p = np.round(st.project(v) - .5).astype(int); s = st.size; H = np.zeros((s, s, 4)); ok = ((p >= 0) & (p < s)).all(1)
    for c in range(3): np.maximum.at(H[..., c], (p[ok, 1], p[ok, 0]), f[ok] * np.sqrt(g.col[m][ok, c]))
    np.maximum.at(H[..., 3], (p[ok, 1], p[ok, 0]), f[ok])
    return sum(gaussian_filter(H, (q, q, 0)) * w for q, w in ((1.2, .5), (3.2, 1.0)))
def add_glow(a, G, k=.30):
    al = np.clip(G[..., 3] * k, 0, .55); rgb = np.clip(G[..., :3] / np.maximum(G[..., 3:], 1e-6), 0, 1); o = a[..., 3] + al * (1 - a[..., 3])
    pre = a[..., :3] * a[..., 3:] * (1 - al[..., None] * .6) + rgb * al[..., None]; return np.dstack([np.clip(pre / np.maximum(o, 1e-4)[..., None], 0, 1), np.where(o < .02, 0, o)])

def render(id, frames=range(26), dirs=range(8), threads=2, samples=5, batch=13):
    sp = SPECS[id]; t0 = time.time(); gs = build(sp); hold = merge(sp['hold'](), BONES) if 'hold' in sp else None; fl = merge(sp['flash'](), sp['bones']) if sp.get('flash') else None
    s = sp['size']; frames = list(frames); dirs = list(dirs); sheet = np.zeros((s * len(dirs), s * len(frames), 4)); worst = 0
    for b in range(0, len(frames), batch):
        fr = frames[b:b + batch]; st = Stage(size=s, anchor=sp['anchor'], threads=threads, samples=samples, slots=len(fr), pad=6); D = []
        for x, f in enumerate(fr):
            g = gs[sp['vmap'](f) if 'vmap' in sp else f % len(gs)]; O = sp['pose'](f); V = skin(g, sp['rest'], O) * sp['scale']; V[:, 2] = np.maximum(V[:, 2], .002); parts = [(g, V)]
            if fl is not None and f == 17: parts.append((fl, skin(fl, sp['rest'], O)))
            for q, (gg, VV) in enumerate(parts): st.add('b%d_%d' % (x, q), Geo(VV, gg.F, gg.col, gg.mat, 0, 0), rest=gg.V)
            if hold is not None: st.add('h%d' % x, Geo(skin(hold, REST, sp['hpose'](f)), hold.F, hold.col, hold.mat, 0, 0), holdout=True, rest=hold.V)
            D.append([(gg, VV, mesh_normals(VV, gg.F)) for gg, VV in parts])
        for y, k in enumerate(dirs):
            R = dir_rot(k)
            for nm in st.objs: st.place(nm, int(nm[1:].split('_')[0]), k)
            fs, cl = st.strip(); worst = max(worst, max(cl))
            for x, a in enumerate(fs):
                if cl[x] > .05: print('CLIP', id, 'frame', fr[x], 'dir', k, round(cl[x], 2), flush=True)
                if sp['layer'] == 'body':
                    W = D[x][0][1] @ R.T; h = W[:, 2].copy(); W[:, 2] = 0; a = over_shadow(a, contact_shadow(st.project(W), h, s))
                for gg, VV, NN in D[x]:
                    G = glow(st, VV, NN, gg, R)
                    if G is not None: a = add_glow(a, G, sp.get('glow', .30))
                sheet[y * s:(y + 1) * s, (b + x) * s:(b + x + 1) * s] = a
    print('DONE', id, sheet.shape, 'verts', len(gs[0].V), 'time %.0f' % (time.time() - t0), 'maxclip', round(worst, 2), flush=True); return to8(sheet)
def manifest(id):
    sp = SPECS[id]; p = OUTD + '/manifest.json'
    with open('/dev/shm/aot_char_manifest.lock', 'w') as l:
        fcntl.flock(l, fcntl.LOCK_EX); m = json.load(open(p)) if os.path.exists(p) else {}
        m[id] = dict(frame=sp['size'], anchor=list(sp['anchor']), layer=sp['layer'])
        if sp['layer'] == 'body': m[id]['bare_head'] = bool(sp.get('bare', False))
        json.dump(dict(sorted(m.items())), open(p, 'w'), indent=1)
def clipcheck(id):
    """Geometric check that no vertex leaves the frame in any pose and direction."""
    sp = SPECS[id]; gs = build(sp); M = A([[.70710678, -.35355339, .61237244], [.70710678, .35355339, -.61237244], [0, .8660254, .5]]); bad = []; s = sp['size']; fl = merge(sp['flash'](), sp['bones']) if sp.get('flash') else None
    for f in range(26):
        O = sp['pose'](f); V = np.concatenate([np.maximum(skin(g, sp['rest'], O), [-9, -9, 0]) for g in gs[:1]] + ([skin(fl, sp['rest'], O)] if fl is not None and f == 17 else [])) * sp['scale']
        for k in range(8):
            q = V @ dir_rot(k).T @ M; x = sp['anchor'][0] + q[:, 0] * PX; y = sp['anchor'][1] - q[:, 1] * PX; m = min(x.min(), y.min(), s - x.max(), s - y.max())
            if m < .5: bad.append((f, k, round(m, 1)))
    print('CHECK', id, 'verts', len(gs[0].V), bad if bad else 'ok', flush=True)
if __name__ == '__main__':
    a = sys.argv[1:]; kw = {}
    while a and a[0].startswith('--'): kw[a[0][2:]] = int(a[1]); a = a[2:]
    ids = [j for i in a for j in dict(all=[*HUMANS, *LAYERS, *CREATURES], humans=HUMANS, layers=LAYERS, creatures=CREATURES).get(i, [i])]
    if kw.pop('check', 0): [clipcheck(i) for i in ids]; sys.exit()
    for i in ids: im = render(i, **kw); im.save(OUTD + '/%s.png' % i, optimize=True); manifest(i)
