"""What lies on the beaches (scripts/systems/shore.gd) as .blend files for tools/art_kit.py: wicker beach chairs, bathing huts, the lifeguard's tower, groynes, a whale, a mine,
containers and a pillbox the dune has let go of, what is left of a pier, a lighthouse, a swan.
Run: python -I tools/art_beach.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up. Height 0 is the sand; everything below it is cut away, so things can be sunk into it and tilted."""
import sys, os, math, json
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_drijfmarkt.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the streets')], _p, 'exec'))
_w = open(os.path.join(os.path.dirname(_p), 'art_wrackhafen.py')).read(); exec(compile(_w[_w.index('def container(layer'):_w.index('def containers(')], 'container', 'exec'))
DRY = [[-60, -60, 60, 60, 0, 60]]
SAND, WET, WICKER, BLEACH, CONC, RUST, WEED, WHITE_, REDP, TEALP, OCHREP, NAVYP = (.42, .34, .22), (.24, .19, .125), (.40, .29, .165), (.46, .42, .35), (.30, .29, .265), (.20, .085, .04), (.065, .085, .035), (.60, .58, .53), (.34, .045, .03), (.05, .20, .19), (.45, .27, .07), (.035, .07, .16)
from mathutils import Matrix
def moved(build, rot=(0, 0, 0), at=(0, 0, 0)):
    """builds something and then turns it about (x, z, h) axes in degrees and puts it somewhere (the whole thing tilts, as things in sand do)"""
    old = {k: list(v) for k, v in BUF.items()}; BUF.clear(); build(); new_ = dict(BUF); BUF.clear(); BUF.update(old)
    a, b, c = (math.radians(v) for v in rot); M = Matrix.Translation((at[0], -at[1], at[2])) @ Matrix.Rotation(c, 4, 'Z') @ Matrix.Rotation(-b, 4, 'Y') @ Matrix.Rotation(a, 4, 'X')
    if TURN: S = Matrix(((0, -1, 0, 0), (-1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))); M = S @ M @ S                 # the piece is mirrored, so is its tilt
    for k, F in new_.items(): BUF.setdefault(k, []).extend(([tuple(M @ Vector(q)) for q in p], col, uv) for p, col, uv in F)
def grid(layer, mat, f, n, m, col, k=.1, tint=None):
    """a surface f(u, v) in n by m pieces"""
    for i in range(n):
        for j in range(m): c = tone(tint(i, j) if tint else col, k); face(layer, mat, [f(i / n, j / m), f((i + 1) / n, j / m), f((i + 1) / n, (j + 1) / m), f(i / n, (j + 1) / m)], c)
def ball(at, r, col, n=12, m=8, squash=(1, 1, 1), mat='plain', k=.05): grid('a', mat, lambda u, v: tuple(at[a] + r * squash[a] * q for a, q in enumerate((math.sin(math.pi * v) * math.cos(2 * math.pi * u), math.sin(math.pi * v) * math.sin(2 * math.pi * u), math.cos(math.pi * v)))), n, m, col, k)
_new = new
def new():
    """with one material more: sand that thins out towards its edge (the V of its UVs is 1 in the middle and 0 at the edge)"""
    _new(); m = MAT['drift'] = bpy.data.materials.new('drift'); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = .95; co = N(t, 'ShaderNodeTexCoord').outputs; s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(co['UV'], s.inputs[0])
    g = noise_n(t, co['Object'], 9, 5, .65); t.links.new(mix(t, g, tuple(v * .72 for v in SAND), tuple(v * 1.12 for v in SAND)), b.inputs['Base Color']); t.links.new(ramp(t, math_n(t, 'ADD', s.outputs[1], math_n(t, 'MULTIPLY', math_n(t, 'SUBTRACT', g, .5), .9)), .10, .62), b.inputs['Alpha'])
def heap(x, z, r, h, col=None, n=36):
    """a drift of sand against something"""
    r *= 1.25; P = lambda a, q: (x + r * q * math.cos(6.283 * a / n) * (1 + .22 * math.sin(6.283 * a / n * 2 + x)), z + r * q * math.sin(6.283 * a / n) * (1 + .22 * math.cos(6.283 * a / n * 3 + z)), .004 + h * (1 - q * q) ** 1.6 * (1 + .25 * noise.noise(Vector((x + a * .2, z, q * 3)))))
    for i in range(n):
        for j in range(9): face('a', 'drift', [P(i, j / 9), P(i + 1, j / 9), P(i + 1, (j + 1) / 9), P(i, (j + 1) / 9)], SAND, [(i, 1 - j / 9), (i + 1, 1 - j / 9), (i + 1, 1 - (j + 1) / 9), (i, 1 - (j + 1) / 9)])

# ---------------------------------------------------------------- bathers
def basket(stripe, torn=0):
    """a wicker beach chair for two, open to +z"""
    def f():
        W = .62; back = [(-.40, .0), (-.43, .35), (-.50, .80), (-.52, 1.15), (-.44, 1.42), (-.22, 1.58), (.06, 1.60), (.30, 1.50)]; front = [(.38, .0), (.38, .30), (.36, .52), (.24, .80), (.12, 1.05), (.16, 1.30), (.30, 1.50)]
        wick = lambda i, j: tuple(v * (1.18 if (i + j) % 2 else .78) for v in WICKER)
        def prof(t, P): q = t * (len(P) - 1); i = min(len(P) - 2, int(q)); u = q - i; return P[i][0] * (1 - u) + P[i + 1][0] * u, P[i][1] * (1 - u) + P[i + 1][1] * u
        for s in (-1, 1):
            def side(u, v):
                (z0, h0), (z1, h1) = prof(v, back), prof(v, front); return (s * W * (1 - .04 * math.sin(v * 3)), z0 + (z1 - z0) * u, h0 + (h1 - h0) * u)
            if not (torn and s == 1): grid('a', 'plain', side, 12, 24, WICKER, .1, wick)
            else: grid('a', 'plain', lambda u, v: side(u, v * .62), 12, 15, WICKER, .1, wick)
            pipe('a', 'wood', [(s * W, z, h) for z, h in front], .026, WICKER, 6); pipe('a', 'wood', [(s * W, z, h) for z, h in back], .024, WICKER, 6)
        grid('a', 'plain', lambda u, v: (-W + 2 * W * u, *prof(v * (.55 if torn else 1), back)), 22, 30, WICKER, .1, wick); pipe('a', 'wood', [(-W, .30, 1.50), (W, .30, 1.50)], .028, WICKER, 6)
        st = lambda i, j: stripe if i % 2 else WHITE_
        inn = [(-.34, .46), (-.44, .85), (-.44, 1.2), (-.36, 1.38), (-.16, 1.50), (.06, 1.52), (.27, 1.45)]; grid('a', 'plain', lambda u, v: (-W + .05 + (2 * W - .1) * u, *prof(v * (.5 if torn else 1), inn)), 14, 14, WHITE_, .06, st)      # the lining
        box('a', 'wood', -W + .03, -.34, .12, W - .03, .34, .40, WICKER); grid('a', 'plain', lambda u, v: (-W + .05 + (2 * W - .1) * u, -.36 + .72 * v, .47 + .03 * math.sin(3.14 * v)), 14, 5, WHITE_, .06, st); box('a', 'plain', -W + .05, .33, .40, W - .05, .37, .48, stripe)
        for s in (-.3, .3): box('a', 'wood', s - .24, .36, .10, s + .24, .62, .30, WICKER); box('a', 'plain', s - .23, .38, .30, s + .23, .61, .35, stripe)          # foot rests, pulled out
        for s in (-1, 1): box('a', 'wood', s * W - .03, -.15, .78, s * W + .03, .25, .82, BLEACH)                         # arm rests
        pipe('a', 'plain', [(-W - .02, .1, 1.0), (-W - .05, .3, .9), (-W - .02, .36, .7)], .012, HEMP, 5)
    return f
for k, c in (('a', NAVYP), ('b', REDP), ('c', OCHREP)): many('be_basket_' + k, lambda c=c: (moved(basket(c), (R.uniform(-3, 2), R.uniform(-3, 3), R.uniform(-7, 7)), (0, 0, -.06)), heap(-.5, -.3, .8, .16)), XY, clips=DRY)
many('be_basket_d', lambda: (moved(basket(NAVYP, 1), (-9, 7, 11), (0, 0, -.14)), heap(.4, -.3, .9, .22)), XY, clips=DRY)
many('be_basket_e', lambda: (moved(basket(REDP), (0, 84, 24), (0, .1, .50)), heap(.2, .3, .9, .20)), XY, clips=DRY)
def hut(col, open_=False):
    """a bathing hut: tongue and groove, a stripe of colour and a stripe of white, a heart in the door"""
    def f():
        w, h, top = .95, 2.05, 2.75
        for i in range(12):
            a, b = -w + 2 * w * i / 12, -w + 2 * w * (i + 1) / 12; m = (a + b) / 2; c = tone(col if i % 2 else WHITE_, .12); hh = h + (top - h) * (1 - abs(m) / w)
            if not (open_ and 3 < i < 8): face('a', 'paint', [(a, w, .22), (b, w, .22), (b, w, hh), (a, w, hh)], c)
            else: face('a', 'paint', [(a, w, 1.95), (b, w, 1.95), (b, w, hh), (a, w, hh)], c)
            face('a', 'paint', [(a, -w, .22), (b, -w, .22), (b, -w, hh), (a, -w, hh)], c)
            for s in (-1, 1): face('a', 'paint', [(s * w, a, .22), (s * w, b, .22), (s * w, b, h), (s * w, a, h)], tone(col if i % 2 else WHITE_, .12))
        if open_:
            face('a', 'plain', [(-.33, w - .04, .22), (.33, w - .04, .22), (.33, w - .04, 1.95), (-.33, w - .04, 1.95)], (.012, .011, .010)); beam('a', 'paint', (-.33, w + .02, 1.05), (-.62, w + .58, 1.05), 1.7, .04, col, up=(.58, .29, 0))
        else:
            for x in (-.33, .33): beam('a', 'wood', (x, w + .02, .22), (x, w + .02, 1.97), .06, .03, WHITE_, up=(0, 1, 0))
            beam('a', 'wood', (-.35, w + .02, 1.97), (.35, w + .02, 1.97), .06, .03, WHITE_, up=(0, 1, 0)); ball((.0, w + .01, 1.62), .07, (.015, .012, .01), 8, 6, (1, .2, 1)); pipe('a', 'steel', [(.24, w + .05, 1.02), (.24, w + .05, 1.16)], .018, TAR, 6)
        for s in (-1, 1):
            for i in range(8): q = i / 8; p = (i + 1.15) / 8; x0, x1 = s * (w + .16) * (1 - q), s * (w + .16) * (1 - p); hx = lambda x: top + .05 - (top - h) * abs(x) / w; face('a', 'wood', [(x0, -w - .14, hx(x0)), (x0, w + .18, hx(x0)), (x1, w + .18, hx(x1) + .02), (x1, -w - .14, hx(x1) + .02)], tone((.42, .36, .30), .2))
            beam('a', 'wood', (0, w + .19, top + .07), (s * (w + .17), w + .19, h - .05), .11, .03, WHITE_, up=(0, 1, 0))
            torus('a', 'wood', (s * (w + .05), .55, .16), .20, .04, (.3, .22, .15), 0, 14, 6); torus('a', 'wood', (s * (w + .05), -.55, .16), .20, .04, (.3, .22, .15), 0, 14, 6)
        for i in range(3): beam('a', 'wood', (-.34, w + .12 + .22 * i, .20 - .07 * i), (.34, w + .12 + .22 * i, .20 - .07 * i), .20, .04, BLEACH)
    return f
for k, c, o in (('a', TEALP, 0), ('b', REDP, 1), ('c', OCHREP, 0), ('d', NAVYP, 0)): many('be_hut_' + k, lambda c=c, o=o: (moved(hut(c, o), (R.uniform(-2, 1), R.uniform(-3, 3), R.uniform(-3, 3)), (0, 0, -.05)), heap(-.9, -.6, .9, .25)), XY, clips=DRY)
def tower():
    """number seven: where the lifeguard sat"""
    L = 1.15; P = 2.55
    for x in (-1, 1):
        for z in (-1, 1): pipe('a', 'wood', [(x * (L + .22), z * (L + .22), -.3), (x * L, z * L, P)], .085, BLEACH, 8)
    for a, b in (((-1, 1), (1, 1)), ((1, -1), (1, 1)), ((-1, -1), (1, -1)), ((-1, -1), (-1, 1))):
        for s in (0, 1): (x0, z0), (x1, z1) = (a, b) if s else (b, a); beam('a', 'wood', (x0 * (L + .19), z0 * (L + .19), .35), (x1 * (L + .03), z1 * (L + .03), P - .25), .10, .035, WHITE_, up=(0, 1, 0) if z0 == z1 else (1, 0, 0))
    for i in range(12): beam('a', 'wood', (-1.5 + 3 * (i + .5) / 12, -1.5, P + .03), (-1.5 + 3 * (i + .5) / 12, 1.7, P + .03), .24, .05, BLEACH)
    w = .98
    for i in range(10):
        a, b = -w + 2 * w * i / 10, -w + 2 * w * (i + 1) / 10
        for lo, hi, c in ((P + .05, P + .62, WHITE_), (P + .62, P + .82, REDP), (P + .82, P + 1.95, WHITE_)):
            if not (hi > P + 1 and 2 < i < 8): face('a', 'paint', [(a, w - .25, lo), (b, w - .25, lo), (b, w - .25, hi), (a, w - .25, hi)], tone(c, .1)); face('a', 'paint', [(w, a - .25, lo), (w, b - .25, lo), (w, b - .25, hi), (w, a - .25, hi)], tone(c, .1))
            elif hi > P + 1: [face('a', 'paint', [q(a, lo2), q(b, lo2), q(b, hi2), q(a, hi2)], tone(WHITE_, .1)) for lo2, hi2 in ((P + .82, P + .95), (P + 1.68, P + 1.95)) for q in (lambda s, hh: (s, w - .25, hh), lambda s, hh: (w, s - .25, hh))]
            face('a', 'paint', [(a, -w - .25, lo), (b, -w - .25, lo), (b, -w - .25, hi), (a, -w - .25, hi)], tone(c, .1)); face('a', 'paint', [(-w, a - .25, lo), (-w, b - .25, lo), (-w, b - .25, hi), (-w, a - .25, hi)], tone(c, .1))
    box('a', 'plain', -w + .05, -w - .2, P + .1, w - .05, w - .32, P + 1.66, (.014, .014, .015)); beam('a', 'paint', (-.55, w - .2, P + 1.3), (.5, w - .05, P + 1.22), .68, .03, TEALP, up=(0, 1, .2))        # dark inside, one shutter still hanging
    for i in range(9): x = -1.25 + 2.5 * (i + .5) / 9; beam('a', 'steel', (x, -1.5, P + 2.22 - .0 * i), (x, 1.15, P + 1.96), .285, .03, (.30, .31, .30))
    for s in (-1, 1):
        for z in (.8, 1.6): beam('a', 'wood', (s * 1.42, z, P), (s * 1.42, z, P + .95), .07, .07, WHITE_)
        beam('a', 'wood', (s * 1.42, -1.4, P + .95), (s * 1.42, 1.65, P + .92), .08, .05, WHITE_)
    beam('a', 'wood', (-1.42, 1.64, P + .94), (.42, 1.64, P + .94), .08, .05, WHITE_); beam('a', 'wood', (.42, 1.62, P), (.42, 1.62, P + .95), .07, .07, WHITE_)
    for s in (.55, 1.2): beam('a', 'wood', (s, 2.85, 0), (s, 1.62, P + .2), .09, .05, BLEACH)                            # the ladder
    for i in range(8): q = (i + .6) / 8.5; beam('a', 'wood', (.52, 2.85 - 1.23 * q, P * q), (1.23, 2.85 - 1.23 * q, P * q), .09, .035, BLEACH)
    pipe('a', 'steel', [(-1.3, -1.3, P), (-1.3, -1.3, P + 4.1)], .03, (.3, .3, .3), 6); drape('a', [[(-1.3 + .28 * i, -1.3 + .05 * math.sin(i * 1.4), P + 4.0 - .03 * i) for i in range(5)], [(-1.3 + .26 * i, -1.3 + .12 * math.sin(i * 1.1), P + 3.3 - .09 * i) for i in range(5)]], REDP, n=8)
    text('a', '7', .0, w - .22, P + .33, .5, NAVYP); lifebuoy('a', -.72, w - .25, P + .45, (0, 1))
many('be_tower', tower, clips=DRY)
def castle():
    """a sand castle, patted smooth this morning"""
    for x, z, r, h in ((0, 0, .34, .34), (-.42, .30, .15, .42), (.44, .28, .15, .40), (.38, -.36, .15, .44), (-.40, -.34, .15, .40), (0, 0, .15, .66)):
        grid('a', 'plain', lambda u, v: (x + r * (1.12 - .12 * v) * math.cos(6.283 * u), z + r * (1.12 - .12 * v) * math.sin(6.283 * u), h * v), 14, 4, WET, .05); face('a', 'plain', [(x + r * math.cos(.4488 * i), z + r * math.sin(.4488 * i), h) for i in range(14)], WET)
        for i in range(6): a = 1.047 * i; box('a', 'plain', x + r * .82 * math.cos(a) - .025, z + r * .82 * math.sin(a) - .025, h, x + r * .82 * math.cos(a) + .025, z + r * .82 * math.sin(a) + .025, h + .05, WET)
    for (a, b), (c, d) in zip(((-.42, .30), (.44, .28), (.38, -.36), (-.40, -.34)), ((.44, .28), (.38, -.36), (-.40, -.34), (-.42, .30))): beam('a', 'plain', (a, b, .12), (c, d, .12), .10, .26, WET)
    torus('a', 'plain', (0, 0, -.02), .78, .07, WET, 2, 26, 6); pipe('a', 'wood', [(0, 0, .66), (0, 0, 1.0)], .008, BLEACH, 5); face('a', 'plain', [(0, 0, .98), (.20, .02, .93), (0, 0, .86)], REDP)
    for i in range(16): a = 6.283 * i / 16; ball((.60 * math.cos(a), .60 * math.sin(a), .02), .028, WHITE_, 6, 4, (1, 1, .5))
many('be_castle', castle, clips=DRY)
def swan():
    """a pedal boat in the shape of a swan"""
    hull = lambda s: [(-1.25, 0, .0), (-.9, .55, 0), (0, .72, 0), (.8, .55, 0), (1.3, 0, 0)]
    def shell(u, v):
        t = 2 * u - 1; wid = .78 * (1 - abs(t) ** 2.4) ** .6; a = math.pi * v; return (1.35 * t, wid * math.cos(a), .62 - .62 * math.sin(a) ** .8 + .20 * max(0, -t) ** 2 + .12 * max(0, t) ** 2)
    grid('a', 'paint', shell, 26, 14, (.64, .62, .57), .04)
    for s in (-1, 1): grid('a', 'paint', lambda u, v: (-1.2 + 1.9 * u, s * (.70 + .14 * math.sin(3.14 * v)) * (1 - .45 * abs(u - .55) ** 2), .50 + .50 * v * (1 - (u - .2) * .6)), 12, 7, (.66, .64, .59), .05)        # wings
    nk = [(1.05, 0, .55), (1.30, 0, .95), (1.22, 0, 1.35), (1.00, 0, 1.68), (1.02, 0, 1.96), (1.22, 0, 2.08), (1.42, 0, 1.98)]; pipe('a', 'paint', nk, [.24, .19, .14, .12, .12, .15, .10], (.66, .64, .59), 12); pipe('a', 'paint', [(1.42, 0, 1.98), (1.66, 0, 1.86)], [.085, .02], (.50, .20, .03), 8)
    for s in (-1, 1): ball((1.30, s * .115, 2.06), .032, (.01, .01, .01), 8, 6)
    ball((1.43, 0, 2.04), .06, (.02, .02, .02), 8, 6)
    for s in (-.3, .3): box('a', 'plain', -.55, s - .24, .36, -.05, s + .24, .46, REDP); beam('a', 'plain', (-.56, s, .46), (-.72, s, .95), .46, .05, REDP, up=(1, 0, .3))
    pipe('a', 'steel', [(.45, -.45, .42), (.45, .45, .42)], .03, RUST, 6); [box('a', 'plain', .38, s - .08, .38, .52, s + .08, .46, TAR) for s in (-.3, .3)]
many('be_swan', lambda: (moved(swan, (11, -7, 0), (0, 0, -.16)), heap(-.9, .5, 1.0, .24), heap(.7, -.6, .8, .2)), XY, clips=DRY)
def sign():
    for x in (-.55, .55): beam('a', 'wood', (x, 0, -.2), (x + .03, .02, 1.95), .09, .09, BLEACH)
    beam('a', 'paint', (-.82, .07, 1.38), (.84, .07, 1.42), .86, .035, WHITE_, up=(0, 1, 0)); text('a', 'NO BATHING', 0, .10, 1.62, .23, REDP); text('a', 'AFTER 18:00', 0, .10, 1.36, .20, NAVYP); text('a', 'THE MANAGEMENT', 0, .10, 1.13, .11, NAVYP)
many('be_sign', lambda: moved(sign, (-4, 5, 0)), clips=DRY)

# ---------------------------------------------------------------- what the sea has put there
def groyne():
    """a row of posts that runs out into the water, 7.5 long"""
    for i in range(23):
        x = -3.6 + 7.2 * i / 22; h = .95 - .0 * i + .22 * math.sin(i * 2.7) + R.uniform(-.14, .14)
        if R.random() < .07: h *= .35
        z = R.uniform(-.05, .05); r = R.uniform(.125, .165); dx, dz = R.uniform(-.05, .05), R.uniform(-.06, .06); g = h * .58
        pipe('a', 'wood', [(x, z, -.1), (x + dx * .6, z + dz * .6, g)], [r * 1.02, r], (.13, .145, .085), 9); pipe('a', 'wood', [(x + dx * .6, z + dz * .6, g), (x + dx, z + dz, h)], [r, r * .93], tuple(v * .72 for v in BLEACH), 9); face('a', 'wood', [(x + dx + r * .9 * math.cos(.785 * q), z + dz + r * .9 * math.sin(.785 * q), h + .004) for q in range(8)], tone((.38, .34, .28), .2))
        for _ in range(5): a = R.uniform(0, 6.283); ball((x + r * math.cos(a), z + r * math.sin(a), R.uniform(.05, g)), R.uniform(.025, .05), R.choice(((.05, .05, .055), (.40, .38, .33), WEED)), 6, 4)
many('be_groyne', groyne, XY, clips=DRY)
def whale():
    """eleven metres of it; the skull alone is as long as a sofa"""
    B = (.50, .46, .36); N_ = 40
    spine = lambda t: (-5.4 + 8.2 * t, .25 * math.sin(t * 3.0), .30 + .42 * math.sin(math.pi * min(1, t * 1.15)))
    for i in range(N_):
        t = i / (N_ - 1); x, z, h = spine(t); r = .07 + .13 * math.sin(math.pi * min(1, .12 + t)) ; ball((x, z, h), r, B, 9, 6, (.72, 1, 1), k=.1); beam('a', 'plain', (x, z, h), (x - .08, z, h + .18 + r * 1.6), .05, .09, B, up=(1, 0, 0)); [beam('a', 'plain', (x, z, h), (x, z + s * (.12 + r * 1.9), h - .02), .07, .05, B) for s in (-1, 1)]
    for i in range(13):
        t = .50 + .035 * i; x, z, h = spine(t); big = math.sin(math.pi * (.16 + .74 * i / 12))
        for s in (-1, 1):
            if R.random() < .12: continue
            tip = R.uniform(.72, 1.0); P = [(x - .25 * q * big, z + s * (.10 + 1.15 * big * math.sin(q * 2.0) ** .8), h + .55 * big * math.sin(q * 2.9) - (h + .05) * max(0, q - .55) * 2.0 + .25 * big) for q in [tip * k / 9 for k in range(10)]]
            pipe('a', 'plain', P, [.055 * (1.15 - .6 * k / 9) for k in range(10)], B, 7)
    for s in (-1, 1):                                                                       # the jaws: two long bows
        pipe('a', 'plain', [(2.85 + 2.9 * q, .25 + s * (.18 + .62 * math.sin(math.pi * (.15 + .78 * q))), .16 + .10 * math.sin(q * 3)) for q in [k / 11 for k in range(12)]], [.13 - .06 * k / 11 for k in range(12)], B, 9)
    grid('a', 'plain', lambda u, v: (2.55 + 3.2 * u, .22 + (1 - u) ** .6 * .62 * math.sin(math.pi * (v - .5)), .48 + .50 * (1 - u) ** .8 * math.cos(math.pi * (v - .5)) + .12 * math.sin(u * 3)), 18, 12, B, .07); ball((2.65, .22, .62), .46, B, 12, 8, (.7, 1.3, .9)); [ball((3.05, .22 + s * .56, .62), .13, (.05, .045, .035), 8, 6) for s in (-1, 1)]
    heap(-2.5, .2, 1.3, .16); heap(1.2, -.4, 1.6, .2); heap(4.4, .6, 1.0, .14)
many('be_whale', whale, XY, clips=DRY, samples=24)
def mine():
    """a sea mine out of a war before the last one"""
    def f():
        ball((0, 0, .36), .52, (.13, .075, .045), 22, 14, mat='steel'); torus('a', 'steel', (0, 0, .36), .525, .022, (.10, .06, .04), 2, 26, 6)
        for a, b in [(0, 90)] + [(60 * i, 38) for i in range(6)] + [(60 * i + 30, -8) for i in range(6)]:
            d = Vector((math.cos(math.radians(b)) * math.cos(math.radians(a)), math.cos(math.radians(b)) * math.sin(math.radians(a)), math.sin(math.radians(b)))); p = Vector((0, 0, .36)); pipe('a', 'steel', [p + d * .50, p + d * .60], [.055, .05], RUST, 8); pipe('a', 'plain', [p + d * .60, p + d * .70, p + d * .72], [.036, .034, .01], (.16, .15, .12), 8)
        for s in (-1, 1): pipe('a', 'steel', [(s * .16, 0, .86), (s * .13, 0, .99), (-s * .0, 0, 1.03)], .018, RUST, 6)
    moved(f, (14, -20, 30), (0, 0, -.05)); heap(-.3, .3, .8, .22)
    for i in range(9): torus('a', 'steel', (.55 + .11 * i, .15 + .05 * math.sin(i), .03 + .01 * (i % 2)), .06, .014, RUST, 2 if i % 2 else 1, 10, 5)
many('be_mine', mine, clips=DRY)
def log(k):
    """a tree that has been at sea"""
    def f():
        n = (9, 7)[k]; L = (4.4, 3.0)[k]; P = [(-L / 2 + L * i / n, .14 * math.sin(i * 1.3 + k), .20 + .10 * math.sin(i * .8 + k)) for i in range(n + 1)]; r0 = (.25, .17)[k]; pipe('a', 'wood', P, [r0 * (1 - .55 * i / n) for i in range(n + 1)], BLEACH, 12)
        for _ in range((11, 6)[k]): a = R.uniform(-.4, 3.5); l = R.uniform(.35, .85); q = P[0]; pipe('a', 'wood', [q, (q[0] - .20, q[1] + .5 * l * math.cos(a), q[2] + .5 * l * math.sin(a)), (q[0] - .30 - .2 * R.random(), q[1] + l * math.cos(a + .2), max(.02, q[2] + l * math.sin(a + .2)))], [r0 * .42, r0 * .24, .015], BLEACH, 7)
        for i in (4, 5, 6)[:3 - k]: q = P[i]; a = R.uniform(.3, 2.6); l = R.uniform(.5, 1.0); pipe('a', 'wood', [q, (q[0] + .2, q[1] + l * .5 * math.cos(a), q[2] + l * .5 * math.sin(a)), (q[0] + .45, q[1] + l * math.cos(a), q[2] + l * .8 * math.sin(a))], [.07, .05, .02], BLEACH, 6)
        heap(-L / 2 + .3, .2, .7, .12); [pipe('a', 'plain', [(x, R.uniform(-.25, .25), .33), (x + .05, R.uniform(-.4, .4), .02)], .012, WEED, 4) for x in [R.uniform(-L / 2, L / 2) for _ in range(14)]]
    return f
many('be_log_a', log(0), XY, clips=DRY); many('be_log_b', log(1), XY, clips=DRY)
def box_(col, tilt, spill):
    """a container that came ashore by itself and has begun to sink"""
    def f():
        def c(): container('a', -3.03, -1.22, 0, 'x', col, ln=6.06, holes=(('e', .1, 2.34, .1, 2.5),) if spill else ()); lid('a', -3.03, -1.22, 3.03, 1.22, 2.56, col); corners('a', -3.03, -1.22, 3.03, 1.22, 0, 2.59, col); box('a', 'plain', -2.9, -1.1, .05, 2.6, 1.1, 2.45, (.013, .012, .011)) if spill else None; [beam('a', 'steel', (3.05, 1.22, 1.3), (3.05 + 1.1 * math.cos(1.9 * s), 1.22 * 1 + 1.1 * math.sin(1.0), 1.3), 2.3, .05, col, up=(0, .3, 0)) for s in (0,)] if spill else None
        moved(c, *tilt); heap(-2.2, .9, 1.5, .5); heap(.2, 1.5, 1.2, .25); heap(-2.0, -1.0, 1.4, .5)
        if spill:
            for _ in range(7): moved(lambda: box('a', 'wood', -.22, -.17, 0, .22, .17, .32, (.42, .31, .19)), (R.uniform(-20, 20), R.uniform(-20, 20), R.uniform(0, 90)), (3.4 + R.random() * 1.0, R.uniform(-.9, 1.1), 0))
    return f
many('be_box_a', box_((.155, .045, .028), ((7, 9, 0), (0, 0, -.55)), 0), XY, clips=DRY); many('be_box_b', box_((.04, .085, .15), ((-4, -6, 0), (0, 0, -.35)), 1), XY, clips=DRY); many('be_box_c', box_((.20, .135, .03), ((16, -12, 0), (0, 0, -.9)), 0), XY, clips=DRY)
def pillbox():
    """it stood on top of the dune when there was a dune under it"""
    def f():
        A = [(-2.3, -1.5), (-1.5, -2.2), (1.5, -2.2), (2.3, -1.5), (2.3, 1.1), (1.3, 2.1), (-1.3, 2.1), (-2.3, 1.1)]; H = 2.3
        for i, (a, b) in enumerate(zip(A, A[1:] + A[:1])):
            n = max(1, int(math.dist(a, b) / .5)); slit = i in (4, 5, 6)
            for k in range(n):
                p, q = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in (k / n, (k + 1) / n)]
                for lo, hi in (((0, .55), (.55, 1.1), (1.62, H)) if slit else ((0, .6), (.6, 1.2), (1.2, 1.8), (1.8, H))): face('a', 'plain', [(*p, lo), (*q, lo), (*q, hi), (*p, hi)], tone(CONC, .07))
                if slit: p2, q2 = [(v[0] * .82, v[1] * .82) for v in (p, q)]; face('a', 'plain', [(*p, 1.1), (*q, 1.1), (*q2, 1.22), (*p2, 1.22)], tone(CONC, .05)); face('a', 'plain', [(*p, 1.62), (*q, 1.62), (*q2, 1.5), (*p2, 1.5)], tuple(v * .5 for v in CONC)); face('a', 'plain', [(*p2, 1.2), (*q2, 1.2), (*q2, 1.52), (*p2, 1.52)], (.01, .01, .01))
        O = [(x * 1.10, z * 1.10) for x, z in A]; face('a', 'plain', [(*p, H + .36) for p in O], tone(CONC, .03))
        for p, q in zip(O, O[1:] + O[:1]): face('a', 'plain', [(*p, H), (*q, H), (*q, H + .36), (*p, H + .36)], tone(CONC, .06))
        for _ in range(9): x, z = R.uniform(-2, 2), R.uniform(-1.9, 1.9); heap_(x, z, H + .36)
        for _ in range(6): x = R.uniform(-1.8, 1.8); pipe('a', 'steel', [(x, 2.25, H + .1), (x + .1, 2.55, H + .2), (x + .12, 2.62, H - .05)], .014, RUST, 5)
    def heap_(x, z, h): r = R.uniform(.2, .5); face('a', 'plain', [(x + r * math.cos(.785 * i) * R.uniform(.7, 1.2), z + r * math.sin(.785 * i) * R.uniform(.7, 1.2), h + .012) for i in range(8)], R.choice((WEED, SAND, (.12, .13, .06))))
    moved(f, (-13, 9, 0), (0, 0, -.35)); heap(-2.1, -1.0, 2.2, 1.0); heap(-1.6, 1.8, 1.5, .4); heap(1.9, 2.0, 1.2, .2)
many('be_pillbox', pillbox, XY, clips=DRY)
def pier(k):
    """six metres of what was a pier: piles, cross beams, and as much of the deck as the winters have left"""
    def f():
        H = 2.1
        for x in (-2.2, .2, 2.6):
            for z in (-1.5, 1.5):
                h = H + R.choice((0, .0, .7, 1.1)) - (1.1 if k and R.random() < .4 else 0); dx = R.uniform(-.08, .08); pipe('a', 'wood', [(x, z, -.1), (x + dx * .5, z, .95)], [.19, .17], (.12, .135, .08), 10); pipe('a', 'wood', [(x + dx * .5, z, .95), (x + dx, z, h)], [.17, .155], tuple(v * .75 for v in BLEACH), 10)
                [ball((x + .18 * math.cos(a), z + .18 * math.sin(a), R.uniform(.05, .9)), R.uniform(.03, .06), R.choice(((.05, .05, .055), (.4, .38, .33))), 6, 4) for a in [R.uniform(0, 6.283) for _ in range(9)]]
            beam('a', 'wood', (x, -1.75, H - .14), (x, 1.75, H - .14 - .3 * k * R.random()), .16, .22, BLEACH)
            if R.random() < .7: beam('a', 'wood', (x + .1, -1.45, .5), (x + .1, 1.45, H - .3), .14, .05, BLEACH, up=(1, 0, 0))
        for z in (-1.1, 0, 1.1):
            if R.random() < .85: beam('a', 'wood', (-3.0, z, H - .01), (3.0, z, H - .01 - .25 * k * R.random()), .12, .16, BLEACH)
        for i in range(22):
            x = -2.95 + 5.9 * i / 21
            if R.random() < (.24, .62)[k]: continue
            a, b = -1.75 + R.choice((0, 0, .8 * k)), 1.75 - R.choice((0, 0, 1.1)); beam('a', 'wood', (x, a, H + .09), (x + R.uniform(-.05, .05), b, H + .09 - R.choice((0, 0, .25 * k))), .24, .05, BLEACH, k=.26)
        for i in range(3): x = R.uniform(-2.8, 2.8); beam('a', 'wood', (x, R.uniform(-2.2, 0), .05), (x + R.uniform(-.8, .8), R.uniform(.4, 2.4), .12), .2, .05, BLEACH)
        if not k: [beam('a', 'wood', (x, -1.68, H + .1), (x, -1.68, H + 1.0), .07, .07, WHITE_) for x in (-2.6, -.9, .8, 2.5)]; beam('a', 'wood', (-2.8, -1.68, H + 1.0), (2.7, -1.68, H + .96), .09, .05, WHITE_)
    return f
many('be_pier_a', pier(0), XY, clips=DRY, samples=22); many('be_pier_b', pier(1), XY, clips=DRY, samples=22)
def duneline():
    """brushwood stuck into the sand in a row, so that the dune stays at home"""
    for i in range(74): x = -2 + 4 * i / 73 + R.uniform(-.03, .03); h = R.uniform(.55, .98); pipe('a', 'wood', [(x, R.uniform(-.05, .05), 0), (x + R.uniform(-.12, .12), R.uniform(-.14, .14), h)], [.014, .006], tone((.24, .19, .13), .25), 5)
    for h in (.28, .55): pipe('a', 'steel', [(-2, .02, h), (0, .03, h - .03), (2, .02, h)], .007, TAR, 4)
    heap(-1.1, -.25, .8, .2); heap(.8, -.3, .9, .24)
many('be_brush', duneline, XY, clips=DRY)
def bottle():
    """a bottle with a letter in it, somewhat larger than life so that it can be found"""
    def f():
        pipe('a', 'glass', [(0, 0, 0), (0, 0, .30), (0, 0, .36), (0, 0, .41), (0, 0, .52)], [.075, .078, .065, .030, .028], (.05, .13, .07), 16); pipe('a', 'plain', [(0, 0, .52), (0, 0, .57)], [.03, .034], (.38, .25, .13), 10); pipe('a', 'plain', [(.01, 0, .05), (.01, 0, .31)], .042, (.62, .56, .42), 10)
    moved(f, (62, 18, 30), (0, .05, .04)); heap(0, .28, .35, .07); [pipe('a', 'plain', [(R.uniform(-.3, .3), R.uniform(-.2, .4), .02), (R.uniform(-.3, .3), R.uniform(-.2, .4), .03)], .012, WEED, 4) for _ in range(16)]
many('be_bottle', bottle, clips=DRY, s=3)
def light():
    """a lighthouse: five rings, red and white, and a lantern nobody has lit"""
    H = 15.5; r = lambda t: 2.35 - 1.05 * t ** .8; n = 30
    for j in range(40):
        t, u = j / 40, (j + 1) / 40; c = REDP if int(t * 5) % 2 == 0 else WHITE_
        for i in range(n): a, b = 6.283 * i / n, 6.283 * (i + 1) / n; face('a', 'paint', [(r(t) * math.cos(a), r(t) * math.sin(a), H * t), (r(t) * math.cos(b), r(t) * math.sin(b), H * t), (r(u) * math.cos(b), r(u) * math.sin(b), H * u), (r(u) * math.cos(a), r(u) * math.sin(a), H * u)], tone(c, .05), [(a * r(t) / 2, H * t / 2), (b * r(t) / 2, H * t / 2), (b * r(u) / 2, H * u / 2), (a * r(u) / 2, H * u / 2)])
    pipe('a', 'plain', [(0, 0, 0), (0, 0, .5)], [2.62, 2.5], CONC, 30); pipe('a', 'plain', [(0, 0, H), (0, 0, H + .22)], [1.95, 2.0], CONC, 30)
    for i in range(20): a = 6.283 * i / 20; pipe('a', 'steel', [(1.9 * math.cos(a), 1.9 * math.sin(a), H + .2), (1.9 * math.cos(a), 1.9 * math.sin(a), H + 1.2)], .022, (.5, .5, .48), 5)
    for h in (.7, 1.2): torus('a', 'steel', (0, 0, H + h), 1.9, .024, (.5, .5, .48), 2, 40, 5)
    pipe('a', 'paint', [(0, 0, H + .2), (0, 0, H + .9)], 1.12, WHITE_, 24); pipe('a', 'glow', [(0, 0, H + 1.05), (0, 0, H + 1.55), (0, 0, H + 2.0)], [.30, .46, .30], (.9, .6, .25), 16)
    for i in range(12): a = 6.283 * i / 12; pipe('a', 'steel', [(1.08 * math.cos(a), 1.08 * math.sin(a), H + .9), (1.08 * math.cos(a), 1.08 * math.sin(a), H + 2.3)], .03, REDP, 5)
    for h in (.92, 1.6, 2.3): torus('a', 'steel', (0, 0, H + h), 1.08, .03, REDP, 2, 30, 5)
    pipe('a', 'paint', [(0, 0, H + 2.3), (0, 0, H + 2.75), (0, 0, H + 3.05), (0, 0, H + 3.2)], [1.28, .75, .22, .2], REDP, 24); ball((0, 0, H + 3.3), .2, REDP); pipe('a', 'steel', [(0, 0, H + 3.4), (0, 0, H + 4.3)], .02, TAR, 5)
    for t, a in ((.30, 62), (.56, 28), (.80, 50)): q = math.radians(a); R0 = r(t) + .02; c, s_ = math.cos(q), math.sin(q); P = lambda o, h: (R0 * c - o * s_, R0 * s_ + o * c, H * t + h); face('a', 'plain', [P(-.26, -.42), P(.26, -.42), P(.26, .42), P(-.26, .42)], (.012, .013, .015)); [beam('a', 'wood', P(a0, -.45), P(a0, .45), .07, .08, WHITE_, up=(c, s_, 0)) for a0 in (-.29, 0, .29)]; [beam('a', 'wood', P(-.32, h0), P(.32, h0), .07, .08, WHITE_, up=(c, s_, 0)) for h0 in (-.45, .45)]
    box('a', 'plain', -.75, 2.0, 0, .75, 3.1, 2.5, WHITE_); box('a', 'wood', -.48, 3.08, .12, .48, 3.14, 2.1, TEALP); beam('a', 'plain', (-.9, 2.55, 2.58), (.9, 2.55, 2.58), 1.3, .16, CONC); [box('a', 'plain', -.7, 3.1 + .3 * i, 0, .7, 3.4 + .3 * i, .24 - .12 * i, CONC) for i in range(2)]
    heap(-2.0, 1.2, 1.4, .5); heap(1.8, 1.6, 1.3, .35)
many('be_light', light, clips=DRY, samples=24, glow=True, s=1.5)
def ladder():
    """an iron ladder that leans on a hull"""
    for s in (-.24, .24): pipe('a', 'steel', [(s, 1.15, 0), (s, .05, 4.3)], .034, (.20, .16, .12), 6)
    for k in range(13): h = .3 + .31 * k; pipe('a', 'steel', [(-.24, 1.15 - 1.1 * h / 4.3, h), (.24, 1.15 - 1.1 * h / 4.3, h)], .022, (.24, .17, .11), 5)
    drape('a', [[(-.1 + .07 * i, .12, 4.1) for i in range(4)], [(-.12 + .09 * i, .9 + .05 * i, .5) for i in range(4)]], (.16, .14, .10), n=5)
many('be_ladder', ladder, XY, clips=DRY)
