"""Figures of the Weltkauf whose every frame is built, not posed: the shop dummies that walk (the same body as the ones that stand, tools/art_weltkauf_b.py)
and the plant that bites. Two steps:
  python -I tools/art_weltkauf_fig.py <out dir> models          one .blend and one list of jobs (eight sides) for each column of the sheet
  python -I tools/art_weltkauf_fig.py <out dir> sheet <raw dir>  the pictures drawn by tools/art_kit.py put together -> assets/chars/tp_dummy, tp_dummy_f, tp_snapper (.webp) and their manifest entries
Sheets: 8 rows (facing k * 45 degrees) x 26 columns, docs/ART_SPEC.md: idle 0-3, walk 4-11, melee 12-15, shoot 16-18, hit 19-20, death 21-25."""
import sys, os, json, math
_o, _what = sys.argv[1], sys.argv[2]; _raw = sys.argv[3] if len(sys.argv) > 3 else ''
FIG = dict(tp_dummy=dict(frame=192, s=3, anchor=[96, 142]), tp_dummy_f=dict(frame=192, s=3, anchor=[96, 142]), tp_snapper=dict(frame=284, s=2, anchor=[142, 206]))
if _what == 'sheet':
    from PIL import Image
    ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); M = os.path.join(ROOT, 'assets/chars/manifest.json'); man = json.load(open(M))
    for n, f in FIG.items():
        if sys.argv[4:] and n not in sys.argv[4:]: continue
        F, s, (ax, ay) = f['frame'], f['s'], f['anchor']; S = Image.new('RGBA', (26 * F * s, 8 * F * s)); out = 0
        for c in range(26):
            for k in range(8):
                q = os.path.join(_raw, '%s_%02d_%d' % (n, c, k)); im = Image.open(q + '.png').convert('RGBA'); a = json.load(open(q + '.json'))['anchor']; x, y = round(ax * s - a[0]), round(ay * s - a[1])
                out = max(out, -x, -y, x + im.width - F * s, y + im.height - F * s); t = Image.new('RGBA', (F * s, F * s)); t.paste(im, (x, y)); S.paste(t, (c * F * s, k * F * s))
        S.save(os.path.join(ROOT, 'assets/chars', n + '.webp'), quality=90, method=5, exact=False); print(n, S.size, 'sticks out of its frame by', out, 'px' if out > 0 else '')
        man[n] = dict(frame=F, anchor=[ax, ay], layer='body', bare_head=False, flash=False, tripo=True, s=s)
    t = open(M).read(); ind = 1 if t[:4].startswith('{\n "') and not t[:5].startswith('{\n  ') else 0; open(M, 'w').write(json.dumps(man, indent=ind, sort_keys=list(man) == sorted(man)) + ('\n' if t.endswith('\n') else '')); sys.exit()
sys.argv = [sys.argv[0], _o, '-']
_f = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_weltkauf_b.py'); _g = open(_f).read()
exec(compile(_g[:_g.index('\ndef stand(')] , _f, 'exec')); ONLY = []
def figure(n, c, build):
    """column c of the sheet of n"""
    R.seed(hash_(n)); piece('%s_%02d' % (n, c), build)
    json.dump([{"out": '%s_%02d_%d' % (n, c, k), "show": ["a"], "s": FIG[n]['s'], "samples": 20, "yaw": (2 - k) * 45} for k in range(8)], open(os.path.join(_o, '%s_%02d.json' % (n, c)), 'w'))
def hash_(n): return sum(ord(c) * (i + 7) for i, c in enumerate(n))

# ---------------------------------------------------------------- the dummy: it has one way of standing, and it keeps it as long as it can
REST = dict(lean=0, yaw=0, nod=0, kl=0, hl=-3, hr=6, kr=7, sl=-6, sr=14, el=16, er=52, or_=13, ol=10)
def dpose(c):
    P = dict(REST); tilt = side = drop = 0.0; push = 0.0
    if c < 4: P.update(yaw=(0, 0, 14, 14)[c], nod=(0, 0, 0, -6)[c])
    elif c < 12:                                            # stiff legs, the arms stay as somebody once arranged them
        t = 6.2832 * (c - 4) / 8; h = 21 * math.sin(t); P.update(hl=h, hr=-h, kl=max(0, 16 * math.sin(t + 1.9)), kr=max(0, 16 * math.sin(t + 1.9 + 3.14)), sl=-6 - 5 * math.sin(t), sr=14 + 5 * math.sin(t), lean=5); side = 3.5 * math.cos(t)
    elif c < 16: k = c - 12; P.update([dict(sl=70, sr=80, el=40, er=40, lean=-5), dict(sl=150, sr=158, el=20, er=18, lean=-9), dict(sl=72, sr=66, el=6, er=4, lean=17, hl=18, kl=22), dict(sl=44, sr=40, el=12, er=10, lean=12, hl=10, kl=12)][k])
    elif c < 19: P.update(sr=(50, 84, 70)[c - 16], er=8)
    elif c < 21: P.update(lean=(-16, -9)[c - 19], sl=(26, 12)[c - 19], sr=(44, 30)[c - 19], yaw=(-24, -10)[c - 19])
    else: k = c - 21; tilt = (14, 42, 74, 86, 86)[k]; push = (.05, .35, .72, .84, .84)[k]; drop = (0, 0, 0, .10, .10)[k]; P.update(sl=(40, 70, 90, 104, 104)[k], sr=(50, 84, 110, 126, 126)[k], el=20, er=20, hl=(4, 10, 14, 6, 6)[k], yaw=(0, 20, 40, 64, 64)[k], ol=14, or_=20)
    return P, tilt, side, push, drop
def clothes(P, kind, col, hat):
    """what it wears, on the same joints that dummy() has"""
    D = lambda a, o=0: Vector((math.sin(math.radians(o)), math.sin(math.radians(a)) * math.cos(math.radians(o)), -math.cos(math.radians(a)) * math.cos(math.radians(o)))); V = lambda *a: Vector(a)
    hip = V(0, 0, .96 - .02 * (abs(P['hl']) + abs(P['hr'])) / 20); up = V(0, math.sin(math.radians(P['lean'])), math.cos(math.radians(P['lean']))); ch = hip + up * .42; dk = tuple(v * .62 for v in col); N_ = 22
    leg = [(lambda a, d1, d2: (a, a + d1 * .44, a + d1 * .44 + d2 * .40))(hip + V(s_ * .085, 0, -.02), D(h, s_ * 3), D(h - k, s_)) for s_, h, k in ((-1, P['hl'], P['kl']), (1, P['hr'], P['kr']))]
    def shell(rows, c2):                                    # rows: (middle, half width, half depth)
        grid('a', 'plain', lambda u, v: (lambda i, f: tuple(rows[i][0] * (1 - f) + rows[i + 1][0] * f + V(math.cos(6.2832 * u) * (rows[i][1] * (1 - f) + rows[i + 1][1] * f), math.sin(6.2832 * u) * (rows[i][2] * (1 - f) + rows[i + 1][2] * f), 0)))(min(len(rows) - 2, int(v * (len(rows) - 1))), v * (len(rows) - 1) - min(len(rows) - 2, int(v * (len(rows) - 1)))), N_, (len(rows) - 1) * 3, c2, .04)
    shell([(hip + up * .02, .198, .150), (hip + up * .16, .172, .130), (hip + up * .30, .190, .142), (hip + up * .44, .196, .142), (hip + up * .52, .140, .105), (hip + up * .565, .070, .064)], col)
    for s_, sh, o, el in ((-1, P['sl'], P['ol'], P['el']), (1, P['sr'], P['or_'], P['er'])):
        a = ch + V(s_ * .165, 0, .075); e = a + D(sh, s_ * o) * .28; w = e + D(sh + el, s_ * o * .6) * .25
        if kind == 'suit': ball(tuple(a + V(0, 0, .006)), .083, col, 13, 9); pipe('a', 'plain', [tuple(a + V(-s_ * .05, 0, .02)), tuple(a), tuple(e)], [.066, .080, .056], col, 11); ball(tuple(e), .056, col, 10, 7); pipe('a', 'plain', [tuple(e), tuple(e + (w - e) * .86)], [.056, .050], col, 11); pipe('a', 'plain', [tuple(e + (w - e) * .84), tuple(e + (w - e) * .95)], [.044, .042], (.42, .40, .34), 10)
        else: ball(tuple(a), .072, col, 11, 8)
    if kind == 'suit':
        shell([(hip - V(0, 0, .17), .205, .165), (hip + up * .03, .200, .152)], col)                       # the tails of the jacket
        for a, k_, f in leg: pipe('a', 'plain', [tuple(a + V(0, 0, .06)), tuple(a + (k_ - a) * .3), tuple(k_)], [.098, .096, .074], dk, 12); ball(tuple(k_), .074, dk, 10, 7); pipe('a', 'plain', [tuple(k_), tuple(f)], [.074, .070], dk, 12)
        for a, k_, f in leg: pipe('a', 'plain', [tuple(f + V(0, -.06, -.070)), tuple(f + V(0, .05, -.072)), tuple(f + V(0, .215, -.088))], [.054, .056, .040], (.035, .030, .028), 10)
        q = lambda h, z: tuple(hip + up * h + V(0, z, 0)); face('a', 'plain', [tuple(hip + up * .545 + V(-.045, .096, 0)), tuple(hip + up * .545 + V(.045, .096, 0)), tuple(hip + up * .30 + V(0, .150, 0))], (.44, .42, .36)); pipe('a', 'plain', [q(.535, .104), q(.44, .140), q(.33, .152)], [.012, .018, .010], (.30, .035, .03), 6); [ball(q(h, .150 if h > .2 else .140), .010, (.3, .27, .15), 6, 5) for h in (.26, .18, .10)]
    else:
        kn = (leg[0][1] + leg[1][1]) / 2; dz = abs(leg[0][1].y - leg[1][1].y) / 2; w_ = hip + up * .12; f = lambda t: w_ * (1 - t) + (kn - V(0, 0, .12)) * t
        shell([(f(1.0), .285, .20 + dz), (f(.62), .255, .185 + dz * .75), (f(.28), .215, .165 + dz * .3), (w_, .170, .130)], col); shell([(hip + up * .10, .176, .136), (hip + up * .14, .174, .133)], dk)
    if hat: t = hip + up * .58 + up * .17 + up * .055 + V(0, .03 * P['nod'] / 20, 0); pipe('a', 'plain', [tuple(t), tuple(t + up * .012)], .175, dk, 24); pipe('a', 'plain', [tuple(t), tuple(t + up * .04), tuple(t + up * .115), tuple(t + up * .13)], [.106, .106, .090, .05], col, 20); pipe('a', 'plain', [tuple(t + up * .012), tuple(t + up * .035)], .110, (.28, .035, .03), 20)
    pipe('a', 'plain', [tuple(hip + up * .46 + V(.05, .145, 0)), tuple(hip + up * .33 + V(.075, .165, 0))], .004, CRM, 4); g = hip + up * .30 + V(.08, .172, 0); face('a', 'plain', [tuple(g + V(-.035, 0, .035)), tuple(g + V(.035, 0, .035)), tuple(g + V(.035, 0, -.055)), tuple(g + V(-.035, 0, -.055))], (.46, .36, .08))      # its price
def dfig(c, skin, kind, col, hat):
    P, tilt, side, push, drop = dpose(c)
    def b(): dummy(0, 0, 0, P, skin, None); clothes(P, kind, col, hat)
    return lambda: moved(b, (-tilt, side, 0), (0, push, drop))
for c in range(26): figure('tp_dummy', c, dfig(c, 'c', 'suit', (.085, .085, .100), True)); figure('tp_dummy_f', c, dfig(c, 'c', 'dress', (.26, .045, .05), False))

# ---------------------------------------------------------------- the plant: it cannot walk, it can wait
def snap(op, fwd=0.0, dip=0.0, roll=0.0, dead=0.0):
    """op: how far the jaws are open (degrees), fwd: how far the stem leans over (m), dip: how much lower the head is"""
    def b():
        L, M_ = tuple(a * (1 - dead) + q * dead for a, q in zip(LEAF, (.12, .085, .035))), tuple(a * (1 - dead) + q * dead for a, q in zip(MEAT, (.14, .05, .04)))
        for i in range(11):
            a = i * .5712; l = R.uniform(.75, 1.20); q = lambda t, e: (l * t * math.cos(a) - e * .20 * math.sin(3.14 * min(1, t + .1)) * math.sin(a), l * t * math.sin(a) + e * .20 * math.sin(3.14 * min(1, t + .1)) * math.cos(a), .05 + (.34 - .2 * dead) * math.sin(t * 2.6)); [face('a', 'plain', [q(j / 6, 0), q(j / 6, e), q((j + 1) / 6, e), q((j + 1) / 6, 0)], tone(L, .25)) for j in range(6) for e in (-1, 1)]
        H = 1.72 - dip; P = [(0, 0, 0), (-.13 + roll * .2, -.10 + fwd * .1, .30 * H), (.02 + roll * .6, -.10 + fwd * .45, .68 * H), (.05 + roll, .02 + fwd * .94, .93 * H), (.05 + roll, .10 + fwd, H)]; pipe('a', 'plain', P, [.14, .11, .10, .12, .15], L, 12); cx, cz, ch = .05 + roll, .08 + fwd, H; ball((cx, cz - .02, ch), .165, L, 14, 10)
        [pipe('a', 'plain', [(x, z, h), (x + R.uniform(-.06, .06), z + .05, h + .08)], [.018, .003], (.34, .32, .16), 5) for x, z, h in ((P[1][0] - .1, P[1][1], P[1][2]), (P[1][0] + .1, P[1][1], P[1][2] + .12), (P[2][0] - .09, P[2][1], P[2][2] - .1), (P[2][0] + .1, P[2][1], P[2][2] + .1))]
        tip = math.radians(-34 * min(1, fwd) + 40 * dead)
        for s in (-1, 1):
            A_ = math.radians(s * op) + tip; ca, sa = math.cos(A_), math.sin(A_)
            def f(u, v, off=0.0): r, t = v, 6.2832 * u; x, y = .54 * r * math.cos(t), .62 + .62 * r * math.sin(t); dome = (.27 - off) * (1 - r * r) * s; return (cx + x, cz + y * ca - dome * sa, ch + y * sa + dome * ca)
            grid('a', 'plain', lambda u, v: f(u, v), 28, 7, L, .15); grid('a', 'plain', lambda u, v: f(u, v, .06), 28, 7, M_, .12)
            for i in range(24):
                t = 6.2832 * i / 24
                if math.sin(t) < -.55: continue
                p = f(i / 24, 1.0); n_ = Vector((0, -sa, ca)) * -s; pipe('a', 'plain', [p, tuple(Vector(p) + n_ * .21 + Vector((.07 * math.cos(t), .07 * math.sin(t) * ca, .07 * math.sin(t) * sa)))], [.020, .003], (.42, .40, .24), 5)
        if op > 22 and not dead: [pipe('a', 'glass', [(cx + x, cz + .9 * math.cos(math.radians(op)), ch - .9 * math.sin(math.radians(op)) + .30), (cx + x, cz + .92 * math.cos(math.radians(op)), ch - .9 * math.sin(math.radians(op)) - .05)], [.016, .004], (.28, .30, .16), 5) for x in (-.2, .14)]
    return b
SN = [dict(op=15), dict(op=17, roll=.03), dict(op=20, fwd=.03, roll=.05), dict(op=17, roll=.02)]
SN += [SN[(i // 2) % 4] for i in range(8)]
SN += [dict(op=44, fwd=-.18, dip=-.06), dict(op=62, fwd=.25, dip=.05), dict(op=30, fwd=.95, dip=.72), dict(op=5, fwd=.90, dip=.66)]
SN += [dict(op=40, fwd=.1), dict(op=55, fwd=.2), dict(op=40, fwd=.1)] + [dict(op=34, fwd=-.28, dip=.08, roll=-.16), dict(op=24, fwd=-.12, roll=-.08)]
SN += [dict(op=50, fwd=-.1, roll=.15, dip=.1, dead=.2), dict(op=42, fwd=.35, roll=.4, dip=.55, dead=.45), dict(op=36, fwd=.60, roll=.62, dip=1.05, dead=.7), dict(op=30, fwd=.70, roll=.70, dip=1.36, dead=.9), dict(op=28, fwd=.70, roll=.70, dip=1.40, dead=1.0)]
for c, q in enumerate(SN): figure('tp_snapper', c, snap(**q))
