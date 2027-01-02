"""What grows, or should, in the fields of the towns, as .blend files for tools/art_kit.py: a ridge of ploughed earth (bare, with seedlings, with turnips), potato rows
and a scarecrow in a respirator.
Run: python -I tools/art_field.py <out dir> [name,name]     (folder "texturen" as for tools/art_wrackhafen.py)
Metres, x = right-down, z = left-down, h = up, the middle of the piece is the origin. A row is 4 by 1, both directions, and lies flat: people walk over it."""
import sys, os, math, json
_d = os.path.dirname(os.path.abspath(__file__)); _p = os.path.join(_d, 'art_talsperre.py'); _s = open(_p).read(); exec(compile(_s[:_s.index('# ---------------------------------------------------------------- the face.')], _p, 'exec'))
SOIL, LEAF, LEAFY, TURNIP, TOP, COAT, STRAW, WDD = (.084, .050, .024), (.11, .19, .05), (.24, .22, .07), (.50, .46, .38), (.26, .07, .13), (.13, .12, .095), (.42, .33, .14), (.46, .37, .27)
def ridge():
    """earth thrown up by a plough, with clods; its ends run into the next piece"""
    n, m = 64, 10; s = [R.uniform(0, 9) for _ in range(6)]
    H = lambda x, k: max(0, math.sin(k / m * math.pi)) ** 1.3 * (.125 + .022 * math.sin(x * 2.9 + s[0]) + .018 * math.sin(x * 7.3 + s[1] + k) + .012 * math.sin(x * 17 + s[2] * k)) + (R.uniform(0, .018) if 0 < k < m else -.004)
    P = [[(x, -.40 + .80 * k / m + .025 * math.sin(x * 3.7 + s[3]), H(x, k)) for k in range(m + 1)] for x in [-2 + 4 * i / n for i in range(n + 1)]]
    for i in range(n):
        for k in range(m): face('a', 'mud', [P[i][k], P[i + 1][k], P[i + 1][k + 1], P[i][k + 1]], tone(SOIL, .10))
    for _ in range(70): x, z = R.uniform(-1.98, 1.98), R.uniform(-.44, .44); r = R.uniform(.010, .036); pipe('a', 'mud', [(x, z, 0), (x, z, .02 + .10 * math.cos(z * 3.4) + r * .3), (x, z, .03 + .10 * math.cos(z * 3.4) + r)], [r, r, r * .4], tone(SOIL, .2), 6)
def blade(x, z, h, a, l, w, col, droop=.5, n=4):
    """one leaf that rises and bends over"""
    c = tone(col, .16); p = [(x + math.cos(a) * l * .62 * (i / n) ** 1.3, z + math.sin(a) * l * .62 * (i / n) ** 1.3, h + l * (i / n) * (1 - droop * (i / n) ** 1.6)) for i in range(n + 1)]; q = [w * math.sin(min(1, .18 + i / n * .95) * math.pi) for i in range(n + 1)]; s = (-math.sin(a), math.cos(a))
    for i in range(n): face('a', 'plain', [(p[i][0] + s[0] * q[i], p[i][1] + s[1] * q[i], p[i][2]), (p[i][0] - s[0] * q[i], p[i][1] - s[1] * q[i], p[i][2]), (p[i + 1][0] - s[0] * q[i + 1], p[i + 1][1] - s[1] * q[i + 1], p[i + 1][2]), (p[i + 1][0] + s[0] * q[i + 1], p[i + 1][1] + s[1] * q[i + 1], p[i + 1][2])], c)
def turnip(x, z, big=1.0, sick=0.0, g=.155):
    r = R.uniform(.055, .08) * big; pipe('a', 'plain', [(x, z, g - .04), (x, z, g), (x, z, g + r * .8), (x, z, g + r * 1.5), (x, z, g + r * 1.75)], [r * .6, r, r * 1.05, r * .7, r * .25], tone(TURNIP, .1), 11); pipe('a', 'plain', [(x, z, g + r * 1.25), (x, z, g + .002 + r * 1.52), (x, z, g + .005 + r * 1.78)], [r * .93, r * .72, r * .2], tone(TOP, .15), 11, cap=False)
    k = R.randint(5, 8); a0 = R.uniform(0, 6.3); [blade(x, z, g + .01 + r * 1.5, a0 + 6.28 * i / k + R.uniform(-.3, .3), R.uniform(.28, .44) * big, R.uniform(.040, .062), LEAFY if R.random() < .15 + sick else LEAF, R.uniform(.35, .75)) for i in range(k)]
def row(kind):
    def b():
        ridge()
        if kind == 'seed':
            for i in range(17): x = -1.9 + .235 * i + R.uniform(-.03, .03); a = R.uniform(0, 6.3); [blade(x, R.uniform(-.02, .02), .16, a + 2.1 * k, R.uniform(.09, .17), .024, LEAF, .5, 3) for k in range(3)] if R.random() < .82 else None
        if kind == 'turnip':
            for i in range(11): x = -1.85 + .37 * i + R.uniform(-.05, .05); turnip(x, R.uniform(-.05, .05), R.uniform(.8, 1.15), .15) if R.random() < .88 else None
        if kind == 'potato':
            for i in range(9):
                x = -1.8 + .45 * i + R.uniform(-.05, .05)
                for s in range(3): a = R.uniform(0, 6.3); u, v = x + .07 * math.cos(a), .05 * math.sin(a); h = R.uniform(.26, .44); pipe('a', 'plain', [(x, 0, .14), (u, v, h)], .007, (.12, .15, .05), 4); [blade(u + R.uniform(-.03, .03), v + R.uniform(-.03, .03), h * R.uniform(.55, 1), R.uniform(0, 6.3), R.uniform(.11, .19), .042, LEAFY if R.random() < .25 else LEAF, .8, 3) for _ in range(11)]
    return b
def scarecrow():
    """a coat on a cross, straw in the sleeves, and over the sack that is its head an old respirator"""
    beam('a', 'wood', (0, 0, 0), (0, 0, 1.55), .07, .07, WDD, up=(1, 0, 0)); beam('a', 'wood', (-.72, 0, 1.33), (.74, .03, 1.40), .055, .055, WDD)
    n = 14; lv = [(.52, .30, .20), (.80, .245, .165), (1.06, .215, .145), (1.30, .235, .14), (1.42, .15, .10)]
    for (h0, a0, b0), (h1, a1, b1) in zip(lv, lv[1:]):
        for i in range(n):
            if h0 < .7 and i in (3, 4): continue                                                           # it hangs open below
            P = lambda q, a, b, h: (a * math.cos(6.283 * q / n) * (1 + .09 * math.sin(q * 2.5)), b * math.sin(6.283 * q / n) * (1 + .09 * math.sin(q * 2.5)), h + (.06 * math.sin(q * 1.7) if h < .6 else 0)); face('a', 'plain', [P(i, a0, b0, h0), P(i + 1, a0, b0, h0), P(i + 1, a1, b1, h1), P(i, a1, b1, h1)], tone(COAT, .07))
    for s in (-1, 1):
        pipe('a', 'plain', [(s * .16, 0, 1.36), (s * .38, 0, 1.37), (s * .56, .02, 1.33), (s * .62, .03, 1.28)], [.085, .075, .085, .095], COAT, 10)
        for _ in range(16): a = R.uniform(-.5, .5); pipe('a', 'plain', [(s * .60, .03, 1.31), (s * (.60 + R.uniform(.10, .20)), .03 + .13 * a, 1.30 - R.uniform(.02, .17))], [.008, .003], tone(STRAW, .2), 4)
    for _ in range(18): a = R.uniform(0, 6.28); pipe('a', 'plain', [(.1 * math.cos(a), .1 * math.sin(a), .75), (.17 * math.cos(a), .15 * math.sin(a), R.uniform(.36, .52))], [.008, .003], tone(STRAW, .2), 4)
    pipe('a', 'plain', [(0, 0, 1.40), (0, .01, 1.47), (0, .01, 1.60), (0, .0, 1.72), (0, -.01, 1.78)], [.07, .125, .135, .11, .03], (.27, .22, .14), 14); torus('a', 'plain', (0, 0, 1.445), .085, .014, (.3, .24, .14), 2, 14, 5)
    for s in (-1, 1): pipe('a', 'steel', [(s * .055, .10, 1.62), (s * .060, .145, 1.62)], [.046, .046], (.10, .10, .095), 12); pipe('a', 'glass', [(s * .060, .142, 1.62), (s * .060, .150, 1.62)], [.036, .034], (.05, .065, .06), 12)
    pipe('a', 'plain', [(0, .09, 1.53), (0, .15, 1.52)], [.085, .06], (.065, .066, .062), 12); pipe('a', 'steel', [(0, .145, 1.52), (0, .22, 1.50)], [.052, .052], (.10, .115, .085), 12)
    pipe('a', 'plain', [(0, -.01, 1.715), (0, -.01, 1.735)], [.235, .225], (.085, .07, .05), 16); pipe('a', 'plain', [(0, -.01, 1.73), (.01, -.02, 1.86), (.01, -.03, 1.88)], [.125, .115, .07], (.085, .07, .05), 14)
    for i in range(3): x, l = (-.64, .66, .30)[i], (.30, .26, .2)[i]; pipe('a', 'plain', [(x, .02, 1.30), (x + .01, .03, 1.30 - l)], .004, (.3, .28, .2), 4); pipe('a', 'steel', [(x + .01, .03, 1.30 - l), (x + .012, .03, 1.19 - l)], [.033, .034], (.30, .29, .26), 9)      # tins on strings
for n, k in (('bare', 'bare'), ('seed', 'seed'), ('turnip', 'turnip'), ('potato', 'potato')): piece('fl_' + n, row(k), (False, True))
piece('fl_scarecrow', scarecrow)
