"""Talsperre Kaltwasser's own pieces as .blend files for tools/art_kit.py: the face of the dam (seen from its crest downwards, and from below), its gates and gate towers, the control
house, the power house, the cable car, pylons and transformers, the generators and the control desk, the belfry of the drowned village.
Run: python -I tools/art_talsperre.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py, whose materials and shapes are used here)
Metres, x = right-down, z = left-down, h = up. The dam runs along x; its dry side looks to +z. For ts_dn_* height 0 is the crest, for everything else the ground."""
import sys, os, math, json
_p = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_beach.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- bathers')], _p, 'exec'))
ALLH = [[-60, -60, 60, 60, -60, 60]]; LAMPS = {'glow': [1.0, .62, .28, 3.0, 1.0], 'glass': [1.0, .66, .32, 1.7, .62]}; GREENS = {'glow': [.35, 1.0, .50, 2.6, 1.0], 'glass': [1.0, .66, .32, 1.7, .62]}
DAM, DARK, PAINTG, PAINTR, BRASS, COPPER, ENAMEL, GREYG, STONE, MUD, SPRUCE = (.235, .228, .205), (.045, .045, .043), (.060, .115, .085), (.23, .050, .030), (.36, .25, .075), (.10, .20, .155), (.50, .48, .41), (.20, .215, .20), (.20, .19, .17), (.105, .085, .060), (.030, .050, .028)
_new2 = new
def new():
    """two more: concrete that has had water running down it for a hundred and fifty years, and rock"""
    _new2()
    for name, seam in (('dam', 1), ('rock', 0), ('mud', 0)):
        m = MAT[name] = bpy.data.materials.new(name); m.use_nodes = True; t = m.node_tree; b = t.nodes['Principled BSDF']; co = N(t, 'ShaderNodeTexCoord').outputs['Object']; col = N(t, 'ShaderNodeVertexColor', layer_name='Col').outputs['Color']; b.inputs['Roughness'].default_value = .9 if name != 'mud' else .55
        c = mix(t, .6, col, mix(t, noise_n(t, co, 1.3, 7, .62), (.62, .62, .62), (1.28, 1.26, 1.2)), 'MULTIPLY'); fine = noise_n(t, co, 11, 4)
        c = mix(t, .5, c, mix(t, fine, (.72, .72, .72), (1.2, 1.2, 1.2)), 'MULTIPLY')
        if seam:
            mp = N(t, 'ShaderNodeMapping'); mp.inputs['Scale'].default_value = (1, 1, .022); t.links.new(co, mp.inputs[0]); run = noise_n(t, mp.outputs[0], 1.9, 4, .6); mp2 = N(t, 'ShaderNodeMapping'); mp2.inputs['Scale'].default_value = (1, 1, .014); mp2.inputs['Location'].default_value = (7, 3, 0); t.links.new(co, mp2.inputs[0]); run2 = noise_n(t, mp2.outputs[0], 3.1, 4, .6)
            c = mix(t, math_n(t, 'MULTIPLY', ramp(t, run, .48, .66), .78), c, (.050, .052, .042)); c = mix(t, math_n(t, 'MULTIPLY', ramp(t, run2, .60, .72), .70), c, (.52, .50, .43))      # algae runs black, lime runs white
            s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(co, s.inputs[0]); fr = math_n(t, 'ABSOLUTE', math_n(t, 'SUBTRACT', math_n(t, 'FRACT', math_n(t, 'DIVIDE', math_n(t, 'ADD', s.outputs[2], 300.0), 1.5), 0), .5), 0); c = mix(t, math_n(t, 'MULTIPLY', ramp(t, fr, .485, .497), .55), c, (.07, .068, .060))      # lifts of a metre and a half
            c = mix(t, math_n(t, 'MULTIPLY', ramp(t, noise_n(t, co, .55, 6, .6), .56, .72), .55), c, (.055, .075, .032))                      # moss
        elif name == 'rock':
            g = N(t, 'ShaderNodeNewGeometry').outputs['Normal']; s = N(t, 'ShaderNodeSeparateXYZ'); t.links.new(g, s.inputs[0]); c = mix(t, math_n(t, 'MULTIPLY', ramp(t, math_n(t, 'ADD', s.outputs[2], math_n(t, 'MULTIPLY', fine, .55)), .86, .98), .93), c, (.60, .64, .70))      # old snow on every ledge
        bn = N(t, 'ShaderNodeBump', Strength=.6, Distance=.03); t.links.new(fine, bn.inputs['Height']); t.links.new(bn.outputs['Normal'], b.inputs['Normal']); t.links.new(c, b.inputs['Base Color'])
def piece(name, build, turn=(False,), glow=None, clips=ALLH, s=2, samples=20):
    global TURN
    for t in turn:
        n = name + (('_y' if t else '_x') if len(turn) > 1 else '')
        if ONLY and n not in ONLY and name not in ONLY: continue
        R.seed(zlib.crc32(name.encode())); TURN = t; new(); build(); J = [dict(out=n, show=['a'], clips=clips, s=s, samples=samples)]
        if glow: J.append(dict(J[0], out=n + '_glow', glow=glow))
        save(n, J)
def slab(x0, z0, h0, x1, z1, h1, col=DAM, mat='dam', k=.05): box('a', mat, x0, z0, h0, x1, z1, h1, col, k)
def arc(x, z, h, r, a0, a1, n=12): return [(x + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), z + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)), h) for i in range(n + 1)]
def railing(a, b, h, col=GREYG, posts=1.2, top=1.0):
    d = math.dist(a[:2], b[:2]); n = max(1, round(d / posts)); P = lambda q, y: (a[0] + (b[0] - a[0]) * q, a[1] + (b[1] - a[1]) * q, h + y)
    for i in range(n + 1): pipe('a', 'steel', [P(i / n, 0), P(i / n, top)], .025, col, 5)
    for y in (.5, top): pipe('a', 'steel', [P(0, y), P(1, y)], .022, col, 5)
def bulkhead(x, z, h, out=(0, 1), lit=True):
    """a caged lamp on a wall"""
    pipe('a', 'steel', [(x, z, h), (x + out[0] * .10, z + out[1] * .10, h)], .12, TAR, 10); pipe('a', 'glow' if lit else 'glass', [(x + out[0] * .10, z + out[1] * .10, h), (x + out[0] * .26, z + out[1] * .26, h)], [.095, .05], (.9, .6, .25), 10)
    for a in (0, 90): c, s = math.cos(math.radians(a)) * .11, math.sin(math.radians(a)) * .11; pipe('a', 'steel', [(x + c * out[1], z + c * out[0], h + s), (x + out[0] * .3, z + out[1] * .3, h), (x - c * out[1], z - c * out[0], h - s)], .008, TAR, 4)

# ---------------------------------------------------------------- the face. Twelve metres each; from the crest down (dn) and from the ground up (up)
DEPTH, SLOPE, LEAN0 = 25.0, .30, 5.0
def zdn(h): return max(0.0, -h - LEAN0) * SLOPE
def zup(h): return -h * SLOPE
def sheet(z, h0, h1, x0=-6.0, x1=6.0, col=DAM, off=0.0, n=8, m=20, joint=True):
    grid('a', 'dam', lambda u, v: (x0 + (x1 - x0) * u, z(h0 + (h1 - h0) * v) + off, h0 + (h1 - h0) * v), n, m, col, .04)
    if joint:
        for x in (x0 + .03, x1 - .03): face('a', 'plain', [(x - .05, z(h0) + off + .012, h0), (x + .05, z(h0) + off + .012, h0), (x + .05, z(h1) + off + .012, h1), (x - .05, z(h1) + off + .012, h1)], (.03, .03, .028))
def catwalk(z, h, x0=-6.0, x1=6.0, w=1.1):
    beam('a', 'steel', (x0, z + w / 2, h), (x1, z + w / 2, h), w, .07, (.13, .12, .11)); railing((x0, z + w - .05), (x1, z + w - .05), h, (.17, .16, .15))
    for i in range(7): x = x0 + .4 + (x1 - x0 - .8) * i / 6; beam('a', 'steel', (x, z - .1, h - .75), (x, z + w - .1, h - .05), .07, .07, OXIDE)
def hole(x, z, h, w=1.1, t=2.1):
    """a steel door in the wall, with a lamp that is on"""
    for s in (-1, 1): box('a', 'dam', x + s * (w / 2 + .12) - .12, z - .3, h, x + s * (w / 2 + .12) + .12, z + .14, h + t + .2, DAM)
    box('a', 'dam', x - w / 2 - .24, z - .3, h + t, x + w / 2 + .24, z + .18, h + t + .26, DAM); box('a', 'steel', x - w / 2, z - .3, h, x + w / 2, z + .04, h + t, PAINTG); torus('a', 'steel', (x + .05, z + .10, h + 1.1), .16, .022, TAR, 1, 14, 5); bulkhead(x, z + .18, h + t + .55)
def drain(x, z, h0, h1):
    """a pipe with a beard of lime"""
    pipe('a', 'steel', [(x, z(h1) - .2, h1), (x, z(h1) + .28, h1)], .11, TAR, 10)
    for i in range(5): y = h1 - .15 - (h1 - h0) * .18 * i; w = .10 + .045 * i; face('a', 'plain', [(x - w, z(y) + .035, y), (x + w, z(y) + .035, y), (x + w * 1.25, z(y - (h1 - h0) * .18) + .03, y - (h1 - h0) * .18), (x - w * 1.3, z(y - (h1 - h0) * .18) + .03, y - (h1 - h0) * .18)], tuple(v * (1 - .1 * i) for v in (.50, .47, .38)))
def cornice():
    slab(-6, -.6, -.55, 6, .62, 0); slab(-6, -.3, -1.05, 6, .30, -.55)
    for i in range(6): x = -5 + 2 * i; face('a', 'dam', [(x - .22, .58, -.55), (x + .22, .58, -.55), (x + .22, .03, -1.9), (x - .22, .03, -1.9)], DAM); [face('a', 'dam', [(x + s, .58, -.55), (x + s, .0, -.55), (x + s, .0, -1.9)], tuple(v * .8 for v in DAM)) for s in (-.22, .22)]
def dn_a():
    sheet(zdn, -DEPTH, 0); cornice(); catwalk(zdn(-13), -13); hole(1.6, zdn(-12), -12.93); drain(-3.4, zdn, -9.5, -3.2); drain(4.3, zdn, -24, -16.5)
def dn_b():
    sheet(zdn, -DEPTH, 0); cornice(); catwalk(zdn(-13), -13); x = -1.4
    for s in (-.24, .24): pipe('a', 'steel', [(x + s, zdn(h) + .30, h) for h in (1.0, -3, -5, -9, -13, -19, -DEPTH)], .03, (.20, .17, .14), 5)
    for i in range(78): h = .8 - i * .33; pipe('a', 'steel', [(x - .24, zdn(h) + .30, h), (x + .24, zdn(h) + .30, h)], .017, (.20, .17, .14), 4, cap=False)
    for i in range(22): h = -2.2 - i * 1.0; pipe('a', 'steel', [(x + a * .36, zdn(h) + .30 + b, h) for a, b in ((-.7, 0), (-1, .35), (-.6, .68), (0, .78), (.6, .68), (1, .35), (.7, 0))], .014, (.20, .17, .14), 4, cap=False)
    for a in (-1, 0, 1): pipe('a', 'steel', [(x + a * .36, zdn(h) + .30 + (.35 if a else .78), h) for h in (-2.2, -5, -9, -14, -23.2)], .012, (.20, .17, .14), 4)
    drain(3.0, zdn, -12.5, -5.0)
    for i in range(3): text('a', ('-5', '-10', '-15')[i], 4.9, zdn(-5.3 - 5 * i) + .05, -5.5 - 5 * i, .55, (.48, .46, .40), 1)
def leaf(z, h0, h1, col=PAINTR, w=4.9):
    """the gate: a curved plate with its ribs"""
    Z = lambda v: z + .9 * math.sin(math.pi * v) ** .8 * .6; grid('a', 'steel', lambda u, v: (-w + 2 * w * u, Z(v), h0 + (h1 - h0) * v), 10, 8, col, .07)
    for i in range(11): x = -w + .1 + (2 * w - .2) * i / 10; pipe('a', 'steel', [(x, Z(v / 8) + .08, h0 + (h1 - h0) * v / 8) for v in range(9)], .06, tuple(q * .85 for q in col), 6)
    for v in (.12, .5, .88): beam('a', 'steel', (-w, Z(v) + .16, h0 + (h1 - h0) * v), (w, Z(v) + .16, h0 + (h1 - h0) * v), .14, .22, tuple(q * .8 for q in col))
def gatebay(z, top, lip, bottom, dry):
    """a gate between two piers, and its chute"""
    for s in (-1, 1):
        pts = [(h, max(2.6 - .0 * h, z(h) + 1.5)) for h in [top - (top - bottom) * i / 16 for i in range(17)]]
        for i in range(16):
            (h1, z1), (h0, z0) = pts[i], pts[i + 1]; xa, xb = s * 4.95, s * 6.0
            face('a', 'dam', [(xa, z1, h1), (xb, z1, h1), (xb, z0, h0), (xa, z0, h0)], tone(DAM, .04)); face('a', 'dam', [(xa, z1, h1), (xa, z(h1) - 2.5, h1), (xa, z(h0) - 2.5, h0), (xa, z0, h0)], tone(tuple(v * .8 for v in DAM), .04)); face('a', 'dam', [(xb, z1, h1), (xb, z(h1) - .2, h1), (xb, z(h0) - .2, h0), (xb, z0, h0)], tone(DAM, .04))
        face('a', 'dam', [(s * 4.95, 2.6, top), (s * 6, 2.6, top), (s * 6, -.6, top), (s * 4.95, -.6, top)], DAM)
    leaf(-1.3, lip - .1, top - .9); wet = (.13, .135, .12) if not dry else (.20, .195, .17)
    grid('a', 'dam', lambda u, v: (-4.95 + 9.9 * u, (-.9 + (z(lip - .8) + 1.0) * min(1, v * 9) if v < 1 / 9 else z(lip + (bottom - lip) * v) + .10), lip - .15 * min(1, v * 9) + (bottom - lip + .15) * v), 8, 36, wet, .05)
    face('a', 'plain', [(-4.95, -2.2, top - .9), (4.95, -2.2, top - .9), (4.95, -2.2, lip), (-4.95, -2.2, lip)], (.01, .01, .01))
def dn_g(dry):
    def f():
        gatebay(zdn, 0, -5.2, -DEPTH, dry); slab(-5, -.6, -.75, 5, .55, 0); beam('a', 'steel', (-5, .62, -.5), (5, .62, -.5), .12, .5, OXIDE)
        if dry:          # nothing has run here for a hundred years
            for _ in range(46): x, h = R.uniform(-4.7, 4.7), R.uniform(-DEPTH, -6.5); r = R.uniform(.12, .42); [pipe('a', 'plain', [(x, zdn(h) + .1, h), (x + r * math.cos(a), zdn(h) + .1 + r * .7 * abs(math.sin(a)), h + r * .9)], [.02, .004], tone(R.choice(((.07, .10, .03), (.12, .11, .04))), .2), 4) for a in [R.uniform(0, 6.28) for _ in range(7)]]
    return f
def up_a():
    sheet(zup, 0, DEPTH, m=20); slab(-6, -.35, 0, 6, .9, .55); catwalk(zup(14), 14); hole(-2.5, zup(0) + .55, .5); [slab(-3.3, .9 + .32 * i, 0, -1.7, 1.22 + .32 * i, .46 - .14 * i) for i in range(3)]; drain(3.2, zup, 1.6, 8.0); drain(-4.6, zup, 9, 13)
def up_b():
    sheet(zup, 0, DEPTH, m=20); slab(-6, -.35, 0, 6, .9, .55); catwalk(zup(14), 14); drain(-3.0, zup, .6, 5.2); drain(1.2, zup, 2, 10.5)
    for i in range(4): text('a', ('5', '10', '15', '20')[i], 4.4, zup(4.8 + 5 * i) + .10, 4.7 + 5 * i, .6, (.48, .46, .40), 1)
    for i in range(7): x = -5.6 + 1.1 * i; box('a', 'wood', x, 1.0, 0, x + .9, 1.9, .7 + .7 * (i % 2), None)
def up_g(dry):
    def f():
        for s in (-1, 1):
            for i in range(16):
                h0, h1 = DEPTH * i / 16, DEPTH * (i + 1) / 16; xa, xb = s * 4.95, s * 6.0; face('a', 'dam', [(xa, zup(h0) + 1.5, h0), (xb, zup(h0) + 1.5, h0), (xb, zup(h1) + 1.5, h1), (xa, zup(h1) + 1.5, h1)], tone(DAM, .04))
                for x in (xa, xb): face('a', 'dam', [(x, zup(h0) + 1.5, h0), (x, zup(h0) - .2, h0), (x, zup(h1) - .2, h1), (x, zup(h1) + 1.5, h1)], tone(tuple(v * .85 for v in DAM), .04))
            slab(s * 5.475 - .525, .5, 0, s * 5.475 + .525, 6.0, 2.3)
        grid('a', 'dam', lambda u, v: (-4.95 + 9.9 * u, zup(DEPTH * v) + .10, DEPTH * v), 8, 32, (.13, .135, .12) if not dry else (.20, .195, .17), .05)
        if dry:
            for _ in range(40): x, h = R.uniform(-4.7, 4.7), R.uniform(.2, DEPTH); r = R.uniform(.12, .42); [pipe('a', 'plain', [(x, zup(h) + .1, h), (x + r * math.cos(a), zup(h) + .1 + r * .7 * abs(math.sin(a)), h + r * .9)], [.02, .004], tone(R.choice(((.07, .10, .03), (.12, .11, .04))), .2), 4) for a in [R.uniform(0, 6.28) for _ in range(7)]]
            for r_ in range(4):                                       # stones, in rows, as high as one can reach
                for i in range(22): x = -4.6 + .44 * i + R.uniform(-.06, .06); ball((x, .55 + .36 * r_ + R.uniform(-.05, .05), .10), R.uniform(.12, .18), tone(STONE, .2), 7, 5, (1, .9, .7), 'plain')
    return f
DNC = [[-6.0, -3, 6.0, 20, -DEPTH, 1.3]]; UPC = [[-6.0, -20, 6.0, 8, 0, DEPTH]]
piece('ts_dn_a', dn_a, glow=LAMPS, clips=DNC, s=1.5, samples=16); piece('ts_dn_b', dn_b, clips=DNC, s=1.5, samples=16); piece('ts_dn_g', dn_g(0), clips=DNC, s=1.5, samples=16); piece('ts_dn_d', dn_g(1), clips=DNC, s=1.5, samples=16)
piece('ts_up_a', up_a, glow=LAMPS, clips=UPC, s=1.5, samples=16); piece('ts_up_b', up_b, clips=UPC, s=1.5, samples=16); piece('ts_up_g', up_g(0), clips=UPC, s=1.5, samples=16); piece('ts_up_d', up_g(1), clips=UPC, s=1.5, samples=16)
ROCK = (.172, .178, .186)
def rocky(x, h, seed=0.0, per=12.0):
    """broken rock: (how far it stands out, how light it is). Blocks in two sizes with dark joints between them; repeats itself every `per` metres, so that pieces fit side by side"""
    a = 2 * math.pi * x / per; r = per / (2 * math.pi); cx, cz = r * math.cos(a), r * math.sin(a); n = lambda k, kh, s: noise.noise(Vector((cx * k + s + seed, cz * k - s, h * kh + s)))
    wx, wh = .7 * n(.45, .4, 7.3), .8 * n(.5, .45, 2.9)
    def blocks(k, kh, s, edge):
        d, pts = noise.voronoi(Vector((cx * k + wx * k + s + seed, cz * k + s, (h + wh) * kh))); q = pts[0]; return min(1, (d[1] - d[0]) / edge), (math.sin(q[0] * 12.9 + q[1] * 78.2 + q[2] * 37.7) * 43758.5) % 1
    g, v = blocks(.62, .36, 3.0, .16); g2, v2 = blocks(1.7, 1.05, 9.0, .14); big = 1.25 * n(.22, .16, 1.7) + .55 * n(.6, .5, 5.1); fine = n(3.1, 2.6, 4.4)
    return big + .62 * v + .22 * g + .20 * v2 + .09 * g2 + .07 * fine, (.58 + .42 * g) * (.74 + .26 * g2) * (.88 + .24 * v) * (.92 + .16 * v2) * (1 + .22 * n(.9, .25, 8.8))
def crag():
    """the mountain the dam is built into, where it drops away: twelve metres of it"""
    n, m = 110, 220; V = {}
    for i in range(n + 1):
        for j in range(m + 1): x, h = -6 + 12 * i / n, -DEPTH * j / m; d, c = rocky(x, h); V[i, j] = ((x, .2 + (d + .3) * min(1, j / m * 14 + .05) - h * .14, h), c)
    for i in range(n):
        for j in range(m):
            q = [V[i, j], V[i + 1, j], V[i + 1, j + 1], V[i, j + 1]]; c = sum(k[1] for k in q) / 4; col = tuple(v * c for v in ROCK); q = [k[0] for k in q]; face('a', 'rock', q[:3], col); face('a', 'rock', [q[0], q[2], q[3]], col)
    face('a', 'rock', [(-6, -1, 0), (6, -1, 0), (6, .35, 0), (-6, .35, 0)], ROCK)
    for _ in range(16): h = -R.uniform(1, 20); x = R.uniform(-5.6, 5.6); z = .5 + rocky(x, h)[0] - h * .14; [pipe('a', 'plain', [(x, z, h), (x + R.uniform(-.4, .4), z + R.uniform(.1, .5), h + R.uniform(.15, .6))], [.02, .004], tone(SPRUCE, .3), 4) for _ in range(14)]
piece('ts_crag_x', crag, (False,), clips=[[-6, -3, 6, 20, -DEPTH, .6]], s=1.5, samples=16); piece('ts_crag_y', crag, (True,), clips=[[-3, -6, 20, 6, -DEPTH, .6]], s=1.5, samples=16)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art_talsperre_b.py')).read())
