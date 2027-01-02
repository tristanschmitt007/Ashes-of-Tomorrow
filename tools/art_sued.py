"""South Seven: what lies round a crossroads that a machine has held against everybody since 2073, as .blend files for tools/art_kit.py: tanks in three states, an armoured carrier, the round plinth in the middle
with its ammunition hoist, the heaps of cartridge cases, the white stones, the field telephone, the road sign, and the greasing things of the family Anstett.
Run: python -I tools/art_sued.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py; head: tools/art_homes.py)
Metres, x = right-down, z = left-down, h = up. Vehicles drive towards +x; _y drives towards +z, _b_ the other way."""
import sys, os
_h = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_homes.py'); _i = open(_h).read(); exec(compile(_i[:_i.index('# ---------------------------------------------------------------- Signal Box North')], _h, 'exec'))
OLIVE, OLIVD, SANDG, BURNT, RUST, RUBBER, GUNM, WHITEP, CONC, BRASSC, YEL = (.130, .145, .078), (.085, .095, .052), (.23, .205, .135), (.042, .036, .032), (.155, .062, .028), (.030, .029, .028), (.060, .062, .060), (.56, .55, .50), (.30, .29, .265), (.50, .34, .11), (.52, .36, .05)

def m_hulk(t, ob, uv, col):
    """army paint after a hundred and twenty-four winters: gone in patches, rust running down from them, soot and lichen"""
    mp = N(t, 'ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1, 1, .16); t.links.new(ob, mp.inputs[0]); run = noise_n(t, mp.outputs[0], 3.4, 7, .68); big = noise_n(t, ob, 1.25, 9, .66); q = math_n(t, 'ADD', math_n(t, 'MULTIPLY', big, .62), math_n(t, 'MULTIPLY', run, .42))
    rust = mix(t, ramp(t, noise_n(t, ob, 8, 5, .7), .36, .66), (.060, .024, .014), (.235, .098, .036)); pale = mix(t, .5, col, mix(t, noise_n(t, ob, 5, 4), (.62, .62, .60), (1.25, 1.22, 1.12)), 'MULTIPLY'); c = mix(t, ramp(t, q, .44, .53), pale, mix(t, .5, pale, (.085, .060, .040)))
    c = mix(t, ramp(t, q, .525, .565), c, rust); c = mix(t, math_n(t, 'MULTIPLY', ramp(t, noise_n(t, ob, 14, 5, .7), .64, .70), .55), c, (.30, .31, .22)); c = mix(t, math_n(t, 'MULTIPLY', ramp(t, noise_n(t, ob, .9, 6, .6), .52, .74), .55), c, (.022, .020, .018)); return dirt(t, ob, c, .5), noise_n(t, ob, 24, 3), .74
_new6 = new
def new(): _new6(); MAT['steel'] = material('hulk', m_hulk)
def seam(pts, col, r=.016, mat='steel'):
    """a weld along an edge"""
    for a, b in zip(pts, pts[1:]): pipe('a', mat, [a, b], r, tuple(c * .62 for c in col), 5)
def leaves(n, x0, z0, x1, z1, h, s=.10, col=LEAF, up=.25):
    """what has grown on it: small leaves at all angles"""
    for _ in range(n):
        x, z, y = R.uniform(x0, x1), R.uniform(z0, z1), h + R.random() ** 2 * up; a, b = R.uniform(0, 6.28), R.uniform(-.7, .9); q = s * R.uniform(.6, 1.3); d = Vector((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b))); w = d.cross(Vector((0, 0, 1))).normalized() * q * .36; p = Vector((x, z, y)); c = tone(col, .35)
        face('a', 'plain', [tuple(p), tuple(p + d * q * .5 + w), tuple(p + d * q), tuple(p + d * q * .5 - w)], c)
def grass(n, x0, z0, x1, z1, l=.45, col=(.19, .185, .070)):
    for _ in range(n):
        x, z = R.uniform(x0, x1), R.uniform(z0, z1); a = R.uniform(0, 6.28); q = l * R.uniform(.4, 1.2); e = R.uniform(.05, .4) * q; c = tone(col, .3); w = .012; dx, dz = math.cos(a), math.sin(a)
        face('a', 'plain', [(x - dz * w, z + dx * w, 0), (x + dz * w, z - dx * w, 0), (x + dx * e * .4 + dz * w * .7, z + dz * e * .4 - dx * w * .7, q * .6), (x + dx * e, z + dz * e, q)], c)
def plate(pts, col, mat='steel', k=.07): face('a', mat, pts, tone(col, k))
def prism(low, top, h0, h1, col, mat='steel', k=.06, lid=True):
    """walls between two outlines with the same number of corners"""
    n = len(low)
    for i in range(n): j = (i + 1) % n; plate([(*low[i], h0), (*low[j], h0), (*top[j], h1), (*top[i], h1)], col, mat, k)
    if lid: plate([(*p, h1) for p in top], col, mat, k)
def bolts(a, b, n, r=.022, col=OLIVD):
    for i in range(n): t = (i + .5) / n; p = [a[q] + (b[q] - a[q]) * t for q in range(3)]; box('a', 'steel', p[0] - r, p[1] - r, p[2] - r, p[0] + r, p[1] + r, p[2] + r, col)
def wheel(x, z, h, r, w, col, out=1, tyre=.10, spokes=8, mat='steel'):
    """a road wheel: rubber, dish, hub and nuts; out = which way the outer side looks"""
    pipe('a', 'plain', [(x, z - w / 2, h), (x, z + w / 2, h)], r, RUBBER, 26); e = z + out * w / 2
    pipe('a', mat, [(x, e, h), (x, e + out * .012, h)], r - tyre, col, 26); pipe('a', mat, [(x, e + out * .012, h), (x, e - out * .03, h)], (r - tyre) * .8, tuple(c * .7 for c in col), 22)
    pipe('a', mat, [(x, e, h), (x, e + out * .05, h), (x, e + out * .075, h)], [r * .32, r * .30, r * .16], col, 14)
    for i in range(spokes): a = 2 * math.pi * i / spokes; pipe('a', mat, [(x + math.cos(a) * r * .46, e, h + math.sin(a) * r * .46), (x + math.cos(a) * r * .46, e + out * .03, h + math.sin(a) * r * .46)], r * .055, GUNM, 6)
def loop(pts, step):
    """equally spaced points along a closed line, each with its direction"""
    out, rest = [], 0.0
    for i, p in enumerate(pts):
        q = pts[(i + 1) % len(pts)]; L = math.dist(p, q); d = ((q[0] - p[0]) / L, (q[1] - p[1]) / L); s = rest
        while s < L: out.append((p[0] + d[0] * s, p[1] + d[1] * s, d)); s += step
        rest = s - L
    return out
def link(x, z, h, d, w, col, n):
    """one link of a track: n points away from the wheels"""
    c = tone(col, .25); beam('a', 'steel', (x - d[0] * .074, z, h - d[1] * .074), (x + d[0] * .074, z, h + d[1] * .074), w, .045, c, up=(n[0], 0, n[1]) if abs(n[1]) < .99 else (0, 0, 1)); q = .042
    beam('a', 'steel', (x + n[0] * q, z - w * .47, h + n[1] * q), (x + n[0] * q, z + w * .47, h + n[1] * q), .032, .05, c, up=(n[0], 0, n[1]))
def running(z, out, body, off=()):
    """wheels and track of one side; off = ranges of the track that are missing (part of the loop, 0..1)"""
    W = .54; xs = [-2.42 + .80 * i for i in range(7)]
    for x in xs: wheel(x, z, .42, .335, .44, tone(body, .15), out)
    for x in (-2.0, -.6, .9, 2.0): wheel(x, z, 1.00, .12, .30, tone(body, .1), out, .03, 4)
    wheel(3.02, z, .66, .30, .40, tone(body, .1), out); pipe('a', 'steel', [(-3.10, z - .22, .70), (-3.10, z + .22, .70)], .29, GUNM, 20)
    for i in range(12): a = 2 * math.pi * i / 12; beam('a', 'steel', (-3.10 + math.cos(a) * .27, z + out * .2, .70 + math.sin(a) * .27), (-3.10 + math.cos(a) * .36, z + out * .2, .70 + math.sin(a) * .36), .05, .05, GUNM)
    arc_ = lambda cx, ch, r, a0, a1, n=7: [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), ch + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    P = [(-2.5, .055), (2.5, .055)] + arc_(3.02, .66, .345, -60, 90) + [(1.5, 1.10), (.1, 1.12), (-1.4, 1.09)] + arc_(-3.10, .70, .37, 90, 245); L = loop(P, .157); m = len(L)
    for i, (x, h, d) in enumerate(L):
        if not any(a <= i / m <= b for a, b in off): link(x, z, h, d, W, mix3(RUST, GUNM, R.random() * .7), (d[1], -d[0]))
def mix3(a, b, t): return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))
def holed(p, n, r, col=(.012, .011, .010), rim=RUST):
    """where a shot went in: a dark round hole with its edge turned out; n = the way the plate looks"""
    n = Vector(n).normalized(); u = n.cross(Vector((0, 0, 1)) if abs(n.z) < .9 else Vector((1, 0, 0))).normalized(); v = n.cross(u); p = Vector(p); k = 11; Q = [p + n * .012 + (u * math.cos(2 * math.pi * i / k) + v * math.sin(2 * math.pi * i / k)) * r * R.uniform(.85, 1.15) for i in range(k)]
    face('a', 'plain', [tuple(q) for q in Q], col)
    for i in range(k): a, b = Q[i], Q[(i + 1) % k]; o = (a + b) / 2 - p; plate([tuple(a), tuple(b), tuple(b + o * .28 + n * .05), tuple(a + o * .32 + n * .045)], tone(rim, .3))
def gun(x, z, h, l, r, col, drop=0.0, muzzle=True):
    """a tank gun pointing to +x"""
    a = math.radians(-drop); D = (math.cos(a), math.sin(a)); P = lambda s: (x + D[0] * s, z, h + D[1] * s)
    pipe('a', 'steel', [P(0), P(.30), P(.34), P(l * .46), P(l * .47), P(l * .60), P(l * .61), P(l - .02)], [r * 1.9, r * 1.8, r * 1.15, r * 1.05, r * 1.55, r * 1.55, r, r * .92], col, 16)
    pipe('a', 'steel', [P(l - .14), P(l)], [r * 1.12, r * 1.12], col, 16); pipe('a', 'plain', [P(l + .001), P(l + .003)], r * .72, (.01, .01, .01), 14); [pipe('a', 'steel', [P(l * t), P(l * t + .05)], r * 1.2, tuple(c * .8 for c in col), 16) for t in (.2, .33, .72, .84)]
def hatch(x, z, h, r, col, open_=None):
    torus('a', 'steel', (x, z, h + .02), r, .045, tone(col, .06), 2, 20, 6); face('a', 'plain', [(x + r * math.cos(2 * math.pi * i / 16), z + r * math.sin(2 * math.pi * i / 16), h + .012) for i in range(16)], (.012, .011, .011) if open_ is not None else col)
    if open_ is None: pipe('a', 'steel', [(x, z, h + .01), (x, z, h + .055), (x, z, h + .075)], [r * .97, r * .95, r * .7], col, 18); beam('a', 'steel', (x - .08, z, h + .10), (x + .08, z, h + .10), .03, .03, GUNM)
    else:
        c, s = math.cos(open_), math.sin(open_); q = Vector((x + c * r, z + s * r, h + .05)); n = Vector((c * .35, s * .35, 1)).normalized(); w = Vector((-s, c, 0))
        for o, cc in ((0, col), (.04, tuple(v * .6 for v in col))): face('a', 'steel', [tuple(q + n * (r + r * math.sin(2 * math.pi * i / 16)) + w * r * math.cos(2 * math.pi * i / 16) + Vector((c, s, 0)) * o) for i in range(16)], cc)
def turret(body, drop=0.0, holes=True, gone=False):
    """welded, flat, with a long bustle; its middle is the ring"""
    low = [(1.30, -.55), (1.30, .55), (.70, 1.28), (-1.15, 1.36), (-2.10, 1.02), (-2.10, -1.02), (-1.15, -1.36), (.70, -1.28)]; top = [(.86, -.44), (.86, .44), (.48, .98), (-1.05, 1.06), (-1.96, .84), (-1.96, -.84), (-1.05, -1.06), (.48, -.98)]
    prism(low, top, 0, .72, body); plate([(*p, 0.0) for p in low], tuple(c * .4 for c in body)); pipe('a', 'steel', [(0, 0, -.16), (0, 0, .02)], 1.02, GUNM, 30)
    [seam([(*low[i], .0), (*top[i], .72)], body) for i in range(8)]; seam([(*q, .722) for q in top + top[:1]], body); seam([(.1, -1.02, .724), (.1, 1.02, .724)], body, .010); seam([(-1.15, -1.05, .724), (-1.15, 1.05, .724)], body, .010)
    for x, z in ((.55, .7), (.55, -.7), (-1.75, .6), (-1.75, -.6), (-.9, .9), (-.9, -.9)): pipe('a', 'steel', [(x - .07, z, .72), (x - .05, z, .79), (x + .05, z, .79), (x + .07, z, .72)], .012, GUNM, 5)
    box('a', 'steel', -1.9, -.62, .72, -1.35, .3, .80, tone(body, .12)); [beam('a', 'steel', (-1.86 + .09 * i, -.56, .805), (-1.86 + .09 * i, .24, .805), .035, .02, GUNM) for i in range(6)]
    pipe('a', 'steel', [(1.14, 0, .36), (1.42, 0, .36), (1.50, 0, .36)], [.34, .30, .18], tone(body, .1), 14); box('a', 'steel', .92, -.44, .08, 1.28, .44, .62, body); gun(1.44, 0, .36, 4.35, .085, mix3(body, GUNM, .35), drop); pipe('a', 'plain', [(1.30, .30, .40), (1.36, .30, .40)], .035, (.01, .01, .01), 8)
    hatch(-.35, .46, .72, .31, body, 2.4); hatch(-.30, -.48, .72, .27, body); [box('a', 'glass', -.35 + .42 * math.cos(a) - .05, .46 + .42 * math.sin(a) - .05, .72, -.35 + .42 * math.cos(a) + .05, .46 + .42 * math.sin(a) + .05, .83, (.03, .05, .05)) for a in (-.9, 0, .9)]
    box('a', 'steel', .10, .26, .72, .46, .66, .96, body); face('a', 'glass', [(.465, .32, .78), (.465, .60, .78), (.465, .60, .92), (.465, .32, .92)], (.05, .03, .06)); pipe('a', 'steel', [(-1.25, -.2, .72), (-1.25, -.2, .98)], [.10, .07], GUNM, 10)
    for s in (-1, 1):
        for i in range(4): x = .30 - .17 * i; z = s * (1.22 + .03 * i); pipe('a', 'steel', [(x, z, .34), (x + .10, z + s * .17, .52)], .045, tuple(c * .8 for c in body), 8)
        bolts((.55, s * 1.13, .40), (-1.0, s * 1.22, .40), 7)
        for h in (.18, .36, .54): pipe('a', 'steel', [(-1.2, s * (1.42), h), (-2.25, s * 1.10, h), (-2.55, s * .75, h)], .014, GUNM, 5)
    for h in (.18, .36, .54): pipe('a', 'steel', [(-2.55, -.75, h), (-2.55, .75, h)], .014, GUNM, 5)
    for z in (-.75, -.25, .25, .75): pipe('a', 'steel', [(-2.10, z, .12), (-2.55, z, .18), (-2.55, z, .54)], .014, GUNM, 5)
    for z, c in ((-.5, (.15, .13, .08)), (.15, (.10, .11, .07))): pipe('a', 'plain', [(-2.32, z - .28, .30), (-2.32, z + .28, .30)], .13, c, 10)
    if not gone: pipe('a', 'steel', [(-1.7, .6, .70), (-1.72, .62, 1.4), (-1.85, .68, 2.3)], [.014, .010, .006], GUNM, 5)
    if holes: holed((.98, -.5, .44), (.9, -.45, .55), .10); holed((-.5, 1.21, .36), (0, 1, .4), .12)
def hull(body, skirt=(1, 1, 0, 1, 1, 1), skirt2=(1, 0, 1, 1, 0, 1), off=(), deck=True, ring=False):
    for z in (-1.38, 1.38): running(z, 1 if z > 0 else -1, body, off if z > 0 else ())
    prof = [(-3.42, .55), (-3.35, 1.46), (1.55, 1.50), (3.46, 1.02), (3.50, .88), (2.75, .42), (-3.10, .40)]; d = tuple(c * .8 for c in body)      # the side of the hull
    for s in (-1, 1): face('a', 'steel', [(x, s * 1.07, h) for x, h in prof], tone(d, .05))
    for (x, h), (u, v) in zip(prof, prof[1:] + prof[:1]):
        w = 1.74 if min(h, v) > .8 and min(x, u) > -3.4 and not (x > 3.4 and u > 3.4) else 1.07; plate([(x, -w, h), (x, w, h), (u, w, v), (u, -w, v)], body)
    for s in (-1, 1):                                                                   # the sponsons over the tracks, mudguards, skirts
        plate([(-3.35, s * 1.74, 1.46), (1.55, s * 1.74, 1.50), (1.55, s * 1.74, 1.18), (-3.35, s * 1.74, 1.18)], body); plate([(1.55, s * 1.74, 1.50), (3.46, s * 1.74, 1.02), (3.46, s * 1.74, .98), (1.55, s * 1.74, 1.18)], body); plate([(-3.35, s * 1.08, 1.18), (1.55, s * 1.08, 1.18), (1.55, s * 1.74, 1.18), (-3.35, s * 1.74, 1.18)], d)
        for i, on in enumerate(skirt if s > 0 else skirt2):
            a = -3.30 + 1.10 * i; b = a + 1.07; bend = R.uniform(-.02, .10)
            if on: plate([(a, s * 1.77, 1.22), (b, s * 1.77, 1.22), (b - .02, s * (1.77 + bend), .66 + R.uniform(-.02, .05)), (a + .02, s * (1.77 + bend * .4), .66)], tone(body, .12)); bolts((a + .1, s * 1.785, 1.14), (b - .1, s * 1.785, 1.14), 4, .018)
        plate([(3.46, s * 1.08, 1.0), (3.46, s * 1.74, 1.0), (3.72, s * 1.74, .80), (3.72, s * 1.08, .80)], tone(body, .15))
        pipe('a', 'steel', [(3.02, s * .86, 1.16), (3.10, s * .86, 1.24)], [.10, .11], GUNM, 12); pipe('a', 'glass', [(3.101, s * .86, 1.241), (3.11, s * .86, 1.25)], .085, (.10, .12, .11), 12)
        pipe('a', 'steel', [(3.50, s * .55, .72), (3.62, s * .55, .72), (3.62, s * .55, .62)], .035, GUNM, 7); box('a', 'plain', -3.44, s * 1.02 - .06, 1.06, -3.36, s * 1.02 + .06, 1.16, (.22, .03, .02))
    seam([(1.55, -1.74, 1.502), (1.55, 1.74, 1.502)], body); seam([(3.462, -1.74, 1.02), (3.462, 1.74, 1.02)], body); [seam([(-3.35, s * 1.74, 1.462), (1.55, s * 1.74, 1.502), (3.46, s * 1.74, 1.022)], body, .018) for s in (-1, 1)]; seam([(-1.75, -1.7, 1.474), (-1.75, 1.7, 1.474)], body, .012)
    for i in range(3): beam('a', 'steel', (2.05 + .32 * i, -1.45, 1.375 - .078 * i), (2.05 + .32 * i, -.55, 1.375 - .078 * i), .26, .06, GUNM if i % 2 else RUST, up=(.25, 0, 1))      # spare links on the bow
    pipe('a', 'steel', [(3.3, -.5, 1.09), (3.0, -.1, 1.17), (2.9, .9, 1.19), (2.5, 1.3, 1.29)], .020, GUNM, 6)                                                                      # the tow rope
    if deck:
        for i in range(5):                                                              # louvres over the engine, and the exhausts
            for j in (-.62, .62): x = -3.1 + .28 * i; beam('a', 'steel', (x, j - .48, 1.50), (x, j + .48, 1.50), .17, .05, tuple(c * .75 for c in body), up=(.5, 0, 1))
        for s in (-1, 1): box('a', 'steel', -3.5, s * .7 - .28, .92, -3.38, s * .7 + .28, 1.24, RUST); [beam('a', 'steel', (-3.52, s * .7 - .26, h), (-3.52, s * .7 + .26, h), .03, .03, RUST) for h in (.98, 1.06, 1.14)]
        pipe('a', 'steel', [(-1.6, 1.52, 1.53), (.9, 1.52, 1.55)], .022, GUNM, 6); beam('a', 'wood', (-2.9, -1.5, 1.52), (-1.5, -1.5, 1.53), .05, .05, TIMBL); beam('a', 'steel', (-1.5, -1.5, 1.53), (-1.28, -1.5, 1.53), .22, .03, GUNM)
        hatch(1.05, .58, 1.50, .28, body, -.6); [box('a', 'glass', 1.42, .58 + o - .07, 1.50, 1.5, .58 + o + .07, 1.59, (.03, .05, .05)) for o in (-.2, 0, .2)]
        for x in (-.9, -.5, 1.9): box('a', 'steel', x, -1.68, 1.48, x + .3, -1.28, 1.68 if x < 0 else 1.44, tone(body, .15))
    if ring: pipe('a', 'plain', [(-.15, 0, 1.485), (-.15, 0, 1.51)], 1.04, (.012, .010, .010), 30); torus('a', 'steel', (-.15, 0, 1.52), 1.07, .05, RUST, 2, 30, 6); [pipe('a', 'steel', [(-.15 + math.cos(a) * .98, math.sin(a) * .98, 1.53), (-.15 + math.cos(a) * .98, math.sin(a) * .98, 1.60)], .018, GUNM, 5) for a in [2 * math.pi * i / 24 for i in range(24)] if R.random() < .6]
    holed((2.55, .42, 1.262), (.25, 0, 1), .09)
def tank_a():
    hull(OLIVE); moved(lambda: turret(OLIVE), (0, 0, -7), (-.15, 0, 1.52)); holed((1.1, 1.79, 1.0), (0, 1, 0), .11); grass(260, -3.6, 1.5, 3.8, 2.0); grass(160, 3.3, -1.7, 3.9, 1.7); leaves(160, -3.3, .2, -1.9, 1.5, 1.52); leaves(70, 2.0, -1.5, 3.3, .2, 1.1, up=.15)
    label('114', -.9, 1.25 if not TURN else 1.25, 1.98, .34, (.50, .48, .40), 'plain', 'Barlow', .004)
def tank_b():
    """burnt out; the left track has run off its wheels and lies before it"""
    c = mix3(BURNT, RUST, .42); hull(c, (0, 1, 0, 0, 1, 0), (0, 0, 1, 0, 0, 1), off=((0, .16), (.28, .98))); moved(lambda: turret(c, 9), (0, 2, 38), (-.15, 0, 1.52)); P = Vector((3.0, 1.45, .05))
    for i in range(38):
        x = 2.7 + .155 * i; z = 1.42 + .55 * (i / 38) ** 2 + .05 * math.sin(i * .5)
        if x < 7.0: link(x, z, .05 + .02 * (i % 2), (1, 0), .54, mix3(RUST, GUNM, R.random() * .5), (0, 1))
    for _ in range(4): holed((R.uniform(-2.8, 1.2), 1.752, R.uniform(1.26, 1.40)), (0, 1, 0), R.uniform(.05, .09))
    holed((1.0, -1.0, 1.52), (0, 0, 1), .22); grass(240, -3.6, 1.6, 3.2, 2.1); leaves(200, -2.9, -1.4, -1.2, .6, 1.52, .09, (.10, .115, .038)); rubbish(26, -3.4, 1.5, 3.4, 2.1, .07, BURNT)
def tank_c():
    """what was inside it went off: the turret lies beside it, upside down enough to see the ring"""
    c = mix3(OLIVD, RUST, .55); hull(c, (1, 1, 0, 0, 1, 0), (1, 0, 0, 1, 0, 1), ring=True); moved(lambda: turret(mix3(BURNT, RUST, .55), 0, gone=True), (24, -17, 62), (-1.05, 1.15, 1.72)); [beam('a', 'steel', (-.15 + math.cos(a) * .5, math.sin(a) * .5, 1.5), (-.15 + math.cos(a) * 1.2, math.sin(a) * 1.2, 1.75 + R.random() * .3), .30, .02, RUST) for a in (-1.9, -1.3, -.5, .2)]
    grass(260, -3.6, 1.5, 3.8, 2.1); leaves(130, .6, -1.5, 2.2, .3, 1.5); rubbish(30, -3.2, 1.4, 3.6, 2.2, .08, RUST)
def carrier():
    """eight wheels, a ramp at the back that somebody got down in time"""
    B = mix3(OLIVE, SANDG, .25); low = [(3.05, -1.05), (3.05, 1.05), (-3.15, 1.05), (-3.15, -1.05)]; mid = [(3.30, -1.38), (3.30, 1.38), (-3.25, 1.38), (-3.25, -1.38)]; top = [(1.55, -1.02), (1.55, 1.02), (-3.10, 1.02), (-3.10, -1.02)]; prism(low, mid, .62, 1.12, tuple(v * .85 for v in B)); prism(mid, top, 1.12, 2.02, B)
    for s in (-1, 1):
        for i, x in enumerate((-2.35, -1.05, 1.05, 2.25)):
            if s > 0 and i == 2: pipe('a', 'steel', [(x, s * 1.02, .52), (x, s * 1.28, .52)], .16, RUST, 12); continue
            flat = .05 if i % 2 else 0; wheel(x, s * 1.28, .56 - flat, .56, .34, tone(B, .12), s, .20, 6)
        plate([(-2.95, s * 1.39, 1.16), (2.9, s * 1.39, 1.16), (2.9, s * 1.60, 1.10), (-2.95, s * 1.60, 1.10)], tone(B, .1)); pipe('a', 'steel', [(-2.4, s * 1.28, 1.55), (.6, s * 1.28, 1.55)], .02, GUNM, 6)
        for x in (-2.2, -1.3, -.4): box('a', 'glass', x - .12, s * 1.17 - .05, 1.66, x + .12, s * 1.17 + .05, 1.74, (.03, .045, .045))
        pipe('a', 'steel', [(2.95, s * .95, 1.18), (3.34, s * .95, 1.18)], .10, GUNM, 12)
    for i in range(4): plate([(2.37, -.72 + .38 * i, 1.63), (2.37, -.42 + .38 * i, 1.63), (1.99, -.42 + .38 * i, 1.825), (1.99, -.72 + .38 * i, 1.825)], (.03, .045, .045), 'glass')
    pipe('a', 'steel', [(.5, 0, 2.02), (.5, 0, 2.34), (.5, 0, 2.42)], [.52, .46, .30], B, 20); pipe('a', 'steel', [(.9, 0, 2.24), (2.5, 0, 2.30)], [.045, .03], GUNM, 10); hatch(-.9, .45, 2.02, .30, B, 1.2); hatch(-.9, -.45, 2.02, .30, B); hatch(-2.2, 0, 2.02, .42, B, 2.9)
    plate([(-3.27, -.85, .68), (-3.27, .85, .68), (-3.18, .85, 1.86), (-3.18, -.85, 1.86)], (.014, .013, .012), 'plain'); moved(lambda: box('a', 'steel', -1.55, -.84, 0, 0, .84, .07, tone(B, .1)), (0, -22, 0), (-3.30, 0, .64)); [beam('a', 'steel', (-3.35 - .36 * i, -.7, .60 - .145 * i), (-3.35 - .36 * i, .7, .60 - .145 * i), .05, .03, GUNM) for i in range(4)]
    for i in range(4): seam([(*low[i], .62), (*mid[i], 1.12), (*top[i], 2.02)], B)
    seam([(*q, 2.024) for q in top + top[:1]], B); seam([(*q, 1.124) for q in mid + mid[:1]], B); seam([(-.15, -1.02, 2.024), (-.15, 1.02, 2.024)], B, .010); seam([(-1.75, -1.02, 2.024), (-1.75, 1.02, 2.024)], B, .010)
    for s in (-1, 1):                                                                   # a door in the side, rungs, tools, the exhaust
        D = lambda x, h: (x, s * (1.385 - (h - 1.12) * .40), h); [beam('a', 'steel', D(a, b), D(c, e), .05, .03, tone(B, .1), up=(0, s, .4)) for a, b, c, e in ((.75, 1.18, .75, 1.94), (1.35, 1.18, 1.35, 1.80), (.75, 1.94, 1.25, 1.94))]; beam('a', 'steel', D(.84, 1.5), D(1.0, 1.5), .03, .05, GUNM)
        beam('a', 'wood', D(-2.9, 1.28), D(-1.7, 1.28), .05, .05, TIMBL); beam('a', 'steel', D(-1.7, 1.28), D(-1.45, 1.28), .22, .03, GUNM, up=(0, s, .4)); [pipe('a', 'steel', [D(1.55 + .3 * i, 1.26), D(1.57 + .3 * i, 1.34), D(1.73 + .3 * i, 1.34), D(1.75 + .3 * i, 1.26)], .013, GUNM, 5) for i in range(3)]
    pipe('a', 'steel', [(-2.9, 1.10, 1.95), (-1.9, 1.12, 1.93), (-1.75, 1.12, 2.02)], .075, RUST, 10); plate([(3.0, -1.0, 1.36), (3.0, 1.0, 1.36), (3.34, 1.0, 1.22), (3.34, -1.0, 1.22)], tone(B, .15)); [box('a', 'steel', -2.9 + .55 * i, -.9, 2.02, -2.5 + .55 * i, -.62, 2.16, tone(B, .2)) for i in range(2)]
    for x, h in ((-1.6, 1.52), (-.7, 1.40), (.25, 1.62)): holed((x, 1.38 - (h - 1.12) * .40, h), (0, 1, .4), .085)
    grass(240, -3.3, 1.45, 3.4, 1.9); leaves(150, -3.0, -.9, -1.4, .9, 2.02, .09); label('SAN', -1.9, 1.60, 1.34, .26, (.50, .47, .40), 'plain', 'Barlow', .004)
def plinth():
    """a round of concrete twelve metres across, poured for it; it has walked its round on it so long that one sees where"""
    n = 72; r1 = 6.0; P = lambda r, a, h: (r * math.cos(a), r * math.sin(a), h)
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        for q, (r, s, c) in enumerate(((0, 1.2, .95), (1.2, 2.5, 1.0), (2.5, 3.6, .92), (3.6, 4.9, .62), (4.9, 5.55, .95), (5.55, r1, 1.02))):
            dip = lambda u: .10 - (.055 * math.exp(-((u - 4.25) / .55) ** 2)); wob = lambda u, v: .012 * math.sin(v * 9 + u * 3); f = 1 + .10 * math.sin(i * 1.7 + q) * (q == 3); col = tuple(v * c * f for v in CONC)
            if q == 5 and i % 6 < 3: col = mix3(YEL, CONC, .45)
            face('a', 'dam', [P(r, a, dip(r) + wob(r, a)), P(s, a, dip(s) + wob(s, a)), P(s, b, dip(s) + wob(s, b)), P(r, b, dip(r) + wob(r, b))][::1] if r else [P(0, a, .1), P(s, a, .1), P(s, b, .1)], tone(col, .05))
        face('a', 'dam', [P(r1, a, .1), P(r1, b, .1), P(r1 + .05, b, -.05), P(r1 + .05, a, -.05)], tone(CONC, .08))
    for i in range(14):                                                                 # its steps in the concrete, the same ones every time
        a = 2 * math.pi * (i + .3) / 14; r = 4.25 + (.32 if i % 2 else -.32); c, s = math.cos(a), math.sin(a); H_ = .122 - .055 * math.exp(-((r - 4.25) / .55) ** 2); q = [(u * .34, v * .24) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; face('a', 'plain', [(r * c - s * u + c * v, r * s + c * u + s * v, H_) for u, v in q], (.10, .094, .085))
        for k in (-.2, 0, .2): face('a', 'plain', [(r * c - s * (k + e) + c * v, r * s + c * (k + e) + s * v, H_ + .004) for e, v in ((-.03, -.22), (.03, -.22), (.03, .22), (-.03, .22))], (.055, .052, .048))
    def crack(x, z, a, l, w=.03):
        for _ in range(int(l / .22)):
            if math.hypot(x, z) > 5.7: return
            b = a + R.uniform(-.7, .7); u, v = x + math.cos(b) * .22, z + math.sin(b) * .22; beam('a', 'plain', (x, z, .098 if abs(math.hypot(x, z) - 4.25) > .7 else .07), (u, v, .098 if abs(math.hypot(u, v) - 4.25) > .7 else .07), w, .012, (.045, .042, .036)); x, z = u, v; w = max(.012, w * .97)
    for _ in range(11): a = R.uniform(0, 6.28); r = R.uniform(.5, 4); crack(r * math.cos(a), r * math.sin(a), R.uniform(0, 6.28), R.uniform(1.5, 5))
    for a in range(8): w = 2 * math.pi * a / 8; pipe('a', 'steel', [P(1.9, w, .10), P(1.9, w, .13)], .07, RUST, 10)
    def flat(s, x, z, size, col): f = bpy.data.curves.new('t', 'FONT'); f.body = s; f.size = size; f.align_x = f.align_y = 'CENTER'; fo = os.path.join(ROOT, 'assets/fonts'); f.font = bpy.data.fonts.load(os.path.join(fo, [q for q in sorted(os.listdir(fo)) if q.endswith('.ttf') and 'barlow' in q.lower()][-1]), check_existing=True); o = bpy.data.objects.new('t', f); bpy.context.scene.collection.objects.link(o); o.location = (x, -z, .116); bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); me.transform(o.matrix_world); bpy.data.objects.remove(o); [BUF.setdefault(('a', 'plain'), []).append(([tuple(me.vertices[i].co) for i in p.vertices], col, [(0, 0)] * len(p.vertices))) for p in me.polygons]
    flat('SÜD 7', 0, .2, 1.15, (.40, .38, .31)); [leaves(5, 5.75 * math.cos(a) - .25, 5.75 * math.sin(a) - .25, 5.75 * math.cos(a) + .25, 5.75 * math.sin(a) + .25, .09, .09, up=.08) for a in [R.gauss(1.1, .8) for _ in range(70)]]
def brass(big=True):
    """what it has fired: cases, green at the bottom of the heap and yellow on top"""
    n, r, H = (900, 1.25, .55) if big else (380, .8, .30)
    for i in range(n):
        q = math.sqrt(R.random()); a = R.uniform(0, 6.28); x, z = q * r * math.cos(a), q * r * .8 * math.sin(a); h = H * max(0, 1 - q * 1.05) ** 1.1 * R.uniform(.75, 1.02) + .02; b, t = R.uniform(0, 6.28), R.uniform(-.35, .35); d = (math.cos(b) * math.cos(t), math.sin(b) * math.cos(t), math.sin(t)); l = R.uniform(.11, .16); c = mix3(BRASSC, (.12, .20, .13), R.random() ** 1.3 * (.9 - .5 * h / H)) if R.random() > .12 else mix3(BRASSC, (.7, .5, .2), .4)
        pipe('a', 'brass' if R.random() < .7 else 'plain', [(x - d[0] * l / 2, z - d[1] * l / 2, h - d[2] * l / 2), (x + d[0] * l * .28, z + d[1] * l * .28, h + d[2] * l * .28), (x + d[0] * l / 2, z + d[1] * l / 2, h + d[2] * l / 2)], [.019, .018, .012], c, 7)
    grid('a', 'plain', lambda u, v: (v * r * .92 * math.cos(2 * math.pi * u), v * r * .74 * math.sin(2 * math.pi * u), H * .86 * max(0, 1 - v * 1.05) ** 1.1 + .005), 24, 8, (.15, .13, .06), .2)
def hoist():
    """the ammunition hoist: a shaft with a lid, a frame, a chain of trays that goes down to the post below, and an arm that laid the belts in"""
    box('a', 'dam', -1.3, -.95, 0, 1.3, .95, .34, CONC); box('a', 'plain', -1.0, -.66, .33, .55, .66, .352, (.012, .012, .012)); bolts((-1.2, .96, .2), (1.2, .96, .2), 9, .03, GUNM)
    for x in (-1.05, .62):
        for z in (-.74, .74): beam('a', 'steel', (x, z, .3), (x, z, 2.9), .12, .12, mix3(YEL, RUST, .35)); beam('a', 'steel', (x, z, .8), (x, -z, 1.9), .05, .05, mix3(YEL, RUST, .5)) if z > 0 else None
    for z in (-.74, .74): beam('a', 'steel', (-1.12, z, 2.86), (.70, z, 2.86), .12, .14, mix3(YEL, RUST, .35)); beam('a', 'steel', (-1.05, z, 1.0), (.62, z, 2.3), .05, .05, mix3(YEL, RUST, .5))
    for x in (-1.05, .62): beam('a', 'steel', (x, -.795, 2.872), (x, .795, 2.872), .135, .15, mix3(YEL, RUST, .35)); pipe('a', 'steel', [(x * .55 - .15, -.72, 2.70), (x * .55 - .15, .72, 2.70)], .15, GUNM, 16)
    for s in (-.42, .30):
        for z in (-.46, .46): pipe('a', 'steel', [(s, z, .2), (s, z, 2.7)], .022, GUNM, 6)
        for i in range(6):
            h = .45 + .40 * i + (.2 if s > 0 else 0)
            if h > 2.55: continue
            box('a', 'steel', s - .15, -.44, h, s + .15, .44, h + .03, RUST)
            if i % 3 != 1: [pipe('a', 'brass', [(s - .10 + .05 * (k % 5), -.36 + .18 * (k // 5), h + .06), (s - .10 + .05 * (k % 5), -.20 + .18 * (k // 5), h + .06)], .02, BRASSC, 7) for k in range(20)]
    box('a', 'steel', .78, -.42, .34, 1.20, .42, 1.25, OLIVE); [pipe('a', 'plain', [(1.205, -.2 + .2 * i, .98), (1.225, -.2 + .2 * i, .98)], .05, c, 10) for i, c in enumerate(((.30, .04, .03), (.30, .22, .04), (.05, .16, .06)))]; beam('a', 'steel', (1.0, .0, 1.25), (1.0, .0, 2.2), .10, .10, GUNM); beam('a', 'steel', (1.0, 0, 2.15), (2.3, .15, 2.45), .12, .14, mix3(YEL, RUST, .4)); beam('a', 'steel', (2.3, .15, 2.45), (2.75, .22, 1.95), .10, .10, mix3(YEL, RUST, .4)); [beam('a', 'steel', (2.75, .22 + o, 1.97), (2.86, .22 + o * 1.5, 1.66), .035, .05, GUNM) for o in (-.10, .10)]
    for k in range(26): t = k / 25; pipe('a', 'brass', [(2.80 - .35 * math.sin(t * 2.4), .12 + .1 * math.sin(t * 5), 1.66 - 1.56 * t), (2.80 - .35 * math.sin(t * 2.4), .30 + .1 * math.sin(t * 5), 1.66 - 1.56 * t)], .017, BRASSC, 6)
    face('a', 'plain', [(-.9, .811, 2.42), (.4, .811, 2.42), (.4, .811, 2.74), (-.9, .811, 2.74)], (.42, .31, .05)); label('AMMUNITION', -.25, .815, 2.58, .17, (.03, .03, .03), 'plain', 'Barlow', .004); grass(90, -1.5, .96, 1.5, 1.25)
def stones():
    """the line: field stones, white, painted every spring"""
    x = -1.5
    while x < 1.45:
        r = R.uniform(.15, .25); x += r; z = R.uniform(-.06, .06); o = R.random() * 9
        grid('a', 'plain', lambda u, v: (x + r * math.sin(math.pi * v) * math.cos(2 * math.pi * u) * (1 + .18 * math.sin(3 * u * 6.28 + o)), z + r * .85 * math.sin(math.pi * v) * math.sin(2 * math.pi * u) * (1 + .15 * math.cos(2 * u * 6.28 + o)), r * .52 + r * .72 * math.cos(math.pi * v)), 12, 8, WHITEP, .12, tint=lambda i, j: (.62, .61, .56) if j < 5 or (i * 7 + j) % 5 else (.20, .19, .17)); x += r + R.uniform(.02, .16)
    grass(120, -1.5, -.25, 1.5, .25, .22)
def phone():
    """a field telephone in a box on a post, with a roof, and a board in a schoolchild's hand"""
    beam('a', 'wood', (0, 0, 0), (.03, 0, 1.55), .13, .13, TIMB); box('a', 'wood', -.24, -.02, 1.02, .24, .24, 1.50, TIMBL); box('a', 'plain', -.20, .235, 1.06, .20, .246, 1.46, (.03, .03, .028)); [beam('a', 'wood', (s * .02, .14, 1.68), (s * .36, .14, 1.50), .46, .03, TIMB, up=(0, 0, 1)) for s in (-1, 1)]
    box('a', 'paint', -.13, .10, 1.10, .13, .27, 1.34, OLIVD); pipe('a', 'plain', [(-.15, .30, 1.36), (-.12, .31, 1.40), (.12, .31, 1.40), (.15, .30, 1.36)], [.035, .022, .022, .035], (.02, .02, .02), 8); torus('a', 'brass', (0, .28, 1.20), .05, .012, BRASSC, 1, 14, 5); pipe('a', 'steel', [(.13, .18, 1.2), (.20, .18, 1.2), (.20, .18, 1.12)], .01, GUNM, 5); pipe('a', 'plain', [(-.10, .05, 1.1), (-.16, .0, .5), (-.3, -.1, .02), (-.8, -.3, .015), (-1.3, -.2, .015)], .010, (.03, .03, .03), 5)
    beam('a', 'wood', (-.52, .09, .66), (.52, .07, .68), .30, .028, (.50, .47, .40), up=(0, 1, 0)); label('THIS FAR', 0, .105, .67, .17, (.30, .035, .025), 'plain', 'Barlow', .006); grass(60, -.4, -.3, .4, .4, .3)
def sign():
    """the last direction sign, with what it has had to put up with"""
    for x in (-1.5, 1.5): pipe('a', 'steel', [(x, 0, 0), (x, 0, 3.5)], .07, (.26, .27, .26), 12); beam('a', 'steel', (x, -.02, .6), (x, -1.1, .02), .06, .06, (.24, .25, .24))
    c = (.030, .062, .145); box('a', 'steel', -2.1, .07, 1.55, 2.1, .11, 3.45, c, .03)
    for a, b in (((-2.05, 1.6), (2.05, 1.6)), ((-2.05, 3.4), (2.05, 3.4)), ((-2.05, 1.6), (-2.05, 3.4)), ((2.05, 1.6), (2.05, 3.4)), ((-2.0, 2.5), (2.0, 2.5))): beam('a', 'plain', (a[0], .118, a[1]), (b[0], .118, b[1]), .03, .03, (.50, .50, .46), up=(0, 1, 0))
    label('APFELHAIN', -.35, .122, 3.08, .36, (.54, .54, .50), 'plain', 'Barlow', .004); label('SOUTH 7', -.45, .122, 2.72, .24, (.54, .54, .50), 'plain', 'Barlow', .004); label('WHITE CITY', -.25, .122, 2.10, .34, (.54, .54, .50), 'plain', 'Barlow', .004); label('NO THROUGH TRAFFIC', -.15, .122, 1.76, .17, (.55, .40, .08), 'plain', 'Barlow', .004)
    for s, h in ((1, 2.95), (-1, 2.05)): beam('a', 'plain', (1.55, .12, h - .15), (1.55, .12, h + .2), .07, .012, (.54, .54, .50), up=(0, 1, 0)); [beam('a', 'plain', (1.55, .12, h + .22), (1.55 + q * .16, .12, h + .05), .07, .012, (.54, .54, .50), up=(0, 1, 0)) for q in (-1, 1)]
    for _ in range(17): holed((R.uniform(-1.95, 1.95), .113, R.uniform(1.65, 3.35)), (0, 1, 0), R.uniform(.025, .06), (.20, .21, .20))
    grass(90, -1.7, -.3, 1.7, .3)
def grease():
    """Sunday: a drum of grease on a sack barrow, the gun, rags, a stool"""
    pipe('a', 'steel', [(0, 0, .12), (0, 0, .92)], .29, (.20, .055, .035), 22); [torus('a', 'steel', (0, 0, h), .295, .018, (.20, .055, .035), 2, 22, 5) for h in (.13, .38, .66, .91)]; pipe('a', 'plain', [(0, 0, .86), (0, 0, .875)], .27, (.26, .17, .05), 20); label('GREASE', 0, .30, .52, .13, (.48, .45, .36), 'plain', 'Barlow', .004)
    for s in (-.24, .24): beam('a', 'steel', (s, -.32, .05), (s, -.42, 1.35), .035, .035, GUNM); pipe('a', 'plain', [(s * 1.35, -.34, .15), (s * 1.6, -.34, .15)], .15, RUBBER, 16)
    beam('a', 'steel', (-.24, -.42, 1.33), (.24, -.42, 1.33), .035, .035, GUNM); box('a', 'steel', -.26, -.34, .05, .26, .28, .075, GUNM); [beam('a', 'steel', (-.24, -.34 - .077 * (h - .05), h), (.24, -.34 - .077 * (h - .05), h), .03, .03, GUNM) for h in (.45, .85)]
    pipe('a', 'steel', [(.62, .05, .46), (.62, .55, .47)], .045, (.32, .32, .30), 12); pipe('a', 'steel', [(.62, .55, .47), (.62, .72, .47)], .012, GUNM, 6); beam('a', 'steel', (.62, .08, .50), (.55, .42, .66), .025, .025, GUNM); pipe('a', 'plain', [(.62, .72, .47), (.55, .9, .3), (.7, 1.0, .05), (.9, .9, .02)], .012, (.02, .02, .02), 6)
    box('a', 'wood', .38, .0, .40, .86, .62, .435, TIMBL); [beam('a', 'wood', (x, z, 0), (x, z, .4), .04, .04, TIMB) for x in (.42, .82) for z in (.05, .57)]; [grid('a', 'plain', lambda u, v, c0=c0: (.46 + c0 + .16 * u, .30 + .30 * v, .445 - (.0 if v < .8 else (v - .8) * 1.6) + .012 * math.sin(u * 9 + v * 7)), 8, 10, c) for c0, c in ((0, (.34, .30, .24)), (.14, (.30, .12, .09)))]
# ----------------------------------------------------------------
four('sd_tank_a', tank_a); four('sd_tank_b', tank_b); four('sd_tank_c', tank_c); four('sd_carrier', carrier)
piece('sd_plinth', plinth); piece('sd_brass_a', brass); piece('sd_brass_b', lambda: brass(False)); piece('sd_hoist', hoist, BOTH); piece('sd_stones', stones, BOTH); piece('sd_phone', phone, BOTH); piece('sd_sign', sign, BOTH); piece('sd_grease', grease)
