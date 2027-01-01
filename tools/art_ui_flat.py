"""Mutation emblems, status icons, cursors, logo, vignette, app icon. usage: art_ui_flat.py [mut|status|cursors|logo|vignette|icon]"""
import sys, math, glob
from art_ui_common import *
pi = math.pi
class Pen:
    """vector pen on a -1..1 canvas (y down), rasterised at n px"""
    def __init__(s, n): s.n = n; s.im = Image.new("L", (n, n)); s.d = ImageDraw.Draw(s.im)
    def t(s, p): return [((x * .5 + .5) * s.n, (y * .5 + .5) * s.n) for x, y in p]
    def L(s, p, w=.12, f=255, cyc=False):
        q = s.t(p + (p[:2] if cyc else [])); W = max(1, int(w * s.n / 2)); s.d.line(q, fill=f, width=W, joint="curve")
        for x, y in (q[0], q[-1]): s.d.ellipse([x - W / 2, y - W / 2, x + W / 2, y + W / 2], fill=f)
    def P(s, p, f=255): s.d.polygon(s.t(p), fill=f)
    def E(s, x, y, rx, ry=None, f=255): ry = ry or rx; (a, b), (c, d) = s.t([(x - rx, y - ry), (x + rx, y + ry)]); s.d.ellipse([a, b, c, d], fill=f)
    def R(s, x, y, w, h, f=255, r=.03): (a, b), (c, d) = s.t([(x - w / 2, y - h / 2), (x + w / 2, y + h / 2)]); s.d.rounded_rectangle([a, b, c, d], r * s.n / 2, fill=f)
    def A(s, x, y, r, a0, a1, w=.1, f=255, ry=None): s.L([(x + r * math.cos(math.radians(a)), y + (ry or r) * math.sin(math.radians(a))) for a in np.linspace(a0, a1, 40)], w, f)
def sm(p, n=8, cyc=True):
    """Catmull-Rom smoothing"""
    o = []; k = len(p)
    for i in range(k if cyc else k - 1):
        g = (lambda j: p[j % k]) if cyc else (lambda j: p[min(max(j, 0), k - 1)]); a, b, c, d = map(np.array, (g(i - 1), g(i), g(i + 1), g(i + 2)))
        for t in np.linspace(0, 1, n, endpoint=False): o.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3)))
    return o + ([] if cyc else [p[-1]])
def heart(x, y, s): return [(x + s * .062 * 16 * math.sin(t) ** 3, y - s * .062 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))) for t in np.linspace(0, 2 * pi, 60)]
def bolt(x, y, s): return [(x + s * a, y + s * b) for a, b in ((.15, -1), (-.5, .12), (-.06, .12), (-.2, 1), (.5, -.2), (.06, -.2), (.4, -1))]
def drop(x, y, s): return sm([(x, y - s), (x + s * .28, y - s * .42), (x + s * .6, y + s * .22), (x + s * .42, y + s * .75), (x, y + s * .95), (x - s * .42, y + s * .75), (x - s * .6, y + s * .22), (x - s * .28, y - s * .42)])
HEAD = sm([(-.05, -.78), (.38, -.66), (.58, -.3), (.52, .08), (.34, .34), (.38, .78), (-.28, .78), (-.26, .52), (-.50, .50), (-.54, .26), (-.70, .16), (-.54, -.12), (-.52, -.42), (-.36, -.68)])
def rot(p, a, x=0, y=0): c, s = math.cos(a), math.sin(a); return [(x + u * c - v * s, y + u * s + v * c) for u, v in p]
def bone(p, a, x, y, l, w, f=255): 
    p.P(rot([(-l, -w), (l, -w), (l, w), (-l, w)], a, x, y), f); [p.E(*rot([(s * l, t * w * 1.3)], a, x, y)[0], w * 1.55, f=f) for s in (1, -1) for t in (1, -1)]
MU = {}
def mu(col):
    def d(f): MU[f.__name__] = (f, col); return f
    return d
AM, GR = (255, 172, 58), (150, 214, 66)
@mu(AM)
def ironhide(p): p.P(sm([(0, -.8), (.62, -.58), (.6, .1), (.36, .55), (0, .82), (-.36, .55), (-.6, .1), (-.62, -.58)])); [p.L([(-.7, y), (0, y + .14), (.7, y)], .07, 0) for y in (-.3, .05, .4)]; p.L([(0, -.9), (0, .9)], .06, 0); [p.E(s * .3, y, .055, f=0) for s in (1, -1) for y in (-.42, -.06, .28)]
@mu(AM)
def hollow_bones(p): bone(p, -pi / 4, 0, 0, .52, .2); p.P(rot([(-.42, -.085), (.42, -.085), (.42, .085), (-.42, .085)], -pi / 4), 0); [p.E(*rot([(u, 0)], -pi / 4)[0], .06) for u in (-.25, 0, .25)]
@mu(AM)
def tendon_coil(p):
    [p.L([(-.42, .5 - i * .3), (.42, .32 - i * .3)], .14) for i in range(4)]; [p.L([(.42, .32 - i * .3), (-.42, .2 - i * .3)], .06) for i in range(3)]; p.R(0, .72, 1.0, .16); p.R(0, -.74, 1.0, .16)
@mu(AM)
def siege_muscles(p): p.P(sm([(-.78, .62), (-.74, .18), (-.4, .06), (-.02, -.18), (.22, -.04), (.30, -.12), (.18, -.52), (.10, -.66), (.24, -.84), (.52, -.80), (.60, -.56), (.52, -.44), (.70, .04), (.62, .42), (.30, .56), (-.1, .60), (-.4, .72)])); p.L(sm([(-.02, .12), (.2, .24), (.42, .14)], cyc=False), .06, 0); p.L([(.20, -.60), (.38, -.60)], .05, 0); p.L(sm([(-.46, .3), (-.3, .36), (-.12, .3)], cyc=False), .05, 0)
def eye(p, x, y, s, pr=.34): p.P([(x + s * u, y + s * .55 * math.cos(u * pi / 2)) for u in np.linspace(-1, 1, 30)] + [(x + s * u, y - s * .55 * math.cos(u * pi / 2)) for u in np.linspace(1, -1, 30)]); p.E(x, y, s * .44, f=0); p.E(x, y, s * pr)
@mu(GR)
def nightglass_eyes(p): eye(p, 0, .18, .84, .36); p.E(0, .18, .07, .27, 0); p.E(0, -.58, .24); p.E(.12, -.66, .22, f=0); p.L([(-.6, -.4), (-.5, -.52)], .06); p.L([(.6, -.4), (.5, -.52)], .06)
@mu(GR)
def echo_sense(p): p.P(sm([(-.76, -.12), (-.66, -.5), (-.36, -.58), (-.14, -.34), (-.16, -.02), (-.36, .18), (-.40, .5), (-.62, .54), (-.68, .30)])); p.L(sm([(-.56, -.18), (-.46, -.38), (-.30, -.28), (-.38, -.06)], cyc=False), .06, 0); [p.A(-.42, -.04, r, -48, 48, .095) for r in (.52, .80, 1.08)]
@mu(GR)
def scent_reader(p): p.P(sm([(.1, -.8), (.34, -.4), (.72, .22), (.62, .5), (.36, .46), (.2, .6), (.0, .48), (-.02, -.3)])); p.E(.40, .34, .13, .08, 0); [p.L([(-.86 + i * .1, y + .09 * math.sin(i * 1.05)) for i in range(8)], .085) for y in (-.12, .2, .52)]
@mu(AM)
def future_twitch(p): p.R(0, -.74, 1.0, .14); p.R(0, .74, 1.0, .14); p.P([(-.42, -.62), (.42, -.62), (.06, 0), (.42, .62), (-.42, .62), (-.06, 0)]); p.P([(-.24, -.34), (.24, -.34), (0, -.02)], 0); p.P([(-.27, .54), (.27, .54), (0, .28)], 0); p.P(bolt(.66, 0, .34)); p.P(bolt(-.66, 0, .34))
@mu(GR)
def gill_lungs(p):
    p.L([(0, -.82), (0, -.22)], .14)
    for s in (1, -1): p.L([(0, -.3), (s * .26, -.1)], .11); p.P(sm([(s * .2, -.44), (s * .44, -.5), (s * .74, .1), (s * .76, .62), (s * .5, .66), (s * .16, .44), (s * .14, .0)])); [p.L(sm([(s * .24, y), (s * .46, y + .09), (s * .84, y + .02)], cyc=False), .07, 0) for y in (-.1, .13, .36)]
@mu(GR)
def filter_blood(p): p.P(drop(0, 0, .86)); [p.L([(-.7, y), (.7, y)], .055, 0) for y in (.0, .2)]; [p.L([(x, .0), (x, .2)], .05, 0) for x in (-.3, -.1, .1, .3)]; p.A(0, .30, .32, 40, 110, .08, 0)
@mu(GR)
def sump_gut(p): p.P(sm([(-.30, -.86), (-.04, -.86), (-.02, -.44), (.34, -.52), (.72, -.16), (.66, .42), (.22, .78), (-.34, .70), (-.62, .44), (-.84, .52), (-.84, .22), (-.56, .10), (-.30, .16), (-.28, -.3)])); p.L([(-.36 + i * .1, .12 + .07 * math.sin(i * 1.3)) for i in range(10)], .07, 0); [p.E(x, y, q, f=0) for x, y, q in ((-.06, .42, .10), (.26, .34, .07), (.12, .58, .06))]
@mu(GR)
def sunskin(p): [p.P(rot([(.58, -.1), (.92, 0), (.58, .1)], a)) for a in np.arange(12) * pi / 6]; p.E(0, 0, .52); p.P(sm([(-.3, .3), (-.28, -.1), (.02, -.32), (.34, -.34), (.32, .02), (.08, .28)]), 0); p.L([(-.36, .38), (.22, -.22)], .06)
@mu(AM)
def cold_heart(p): p.P(heart(0, -.02, .9)); [p.L(rot([(-.42, 0), (.42, 0)], a, 0, -.08), .075, 0) for a in np.arange(3) * pi / 3 + pi / 6]; [p.L(rot([(.30, -.12), (.2, 0), (.30, .12)], a, 0, -.08), .05, 0) for a in np.arange(6) * pi / 3 + pi / 6]
@mu(GR)
def rapid_knit(p): p.L(sm([(-.52, .5), (-.2, .1), (.12, -.08), (.5, -.5)], cyc=False), .1); [p.L(rot([(0, -.24), (0, .24)], -pi / 4 + .1, x, y), .09) for x, y in ((-.4, .34), (-.16, .07), (.1, -.08), (.34, -.3))]; p.A(0, 0, .82, 10, 80, .09); p.A(0, 0, .82, 190, 260, .09); p.P([(.98, .22), (.64, .16), (.86, -.12)]); p.P([(-.98, -.22), (-.64, -.16), (-.86, .12)])
@mu(AM)
def spare_heart(p): p.P(heart(.26, -.2, .62)); p.P(heart(-.2, .18, .74), 0); p.P(heart(-.22, .2, .62)); p.L([(-.8, .16), (-.42, .16), (-.32, -.02), (-.16, .36), (-.06, .16), (.3, .16)], .055, 0)
@mu(AM)
def scar_memory(p): p.P(HEAD); [p.L([(x, -.52 + o), (x + .34, -.02 + o)], .085, 0) for x, o in ((-.30, .06), (-.06, 0), (.16, .02))]; p.L([(-.3, .14), (.42, -.40)], .05, 0)
@mu(AM)
def bone_bloom(p): [(p.P(rot([(.18, -.09), (.62, -.075), (.94, 0), (.62, .075), (.18, .09)], a)), p.P(rot([(.18, -.05), (.58, -.05), (.70, 0), (.58, .05), (.18, .05)], a + pi / 8))) for a in np.arange(8) * pi / 4]; p.E(0, 0, .30); p.E(-.1, -.03, .07, .09, 0); p.E(.1, -.03, .07, .09, 0); p.L([(-.07, .14), (.07, .14)], .05, 0)
@mu(GR)
def arc_nerves(p): p.E(0, 0, .28); [p.L(rot([(.2, 0), (.42, .08), (.56, -.07), (.86, .04)], a), .08) for a in np.arange(6) * pi / 3 + .2]; [p.L(rot([(.56, -.07), (.76, -.26)], a), .055) for a in np.arange(6) * pi / 3 + .2]; p.P(bolt(0, 0, .24), 0)
@mu(GR)
def static_veil(p): p.E(0, -.46, .24); p.P(sm([(-.2, -.18), (.2, -.18), (.5, .1), (.54, .8), (-.54, .8), (-.5, .1)])); [p.R(0, y, 2, .05, 0) for y in np.arange(-.72, .8, .19)]; [p.L([(s * x, y), (s * (x + l), y)], .06) for s in (1, -1) for x, y, l in ((.66, -.34, .16), (.60, .06, .28), (.70, .42, .14), (.44, -.6, .22))]
@mu(GR)
def living_battery(p): p.R(0, .08, .86, 1.24, r=.1); p.R(0, -.66, .36, .2); p.R(0, .08, .66, 1.04, 0, r=.06); p.L([(-.3, .1), (-.14, .1), (-.05, -.24), (.07, .42), (.15, .1), (.3, .1)], .09); [p.L([(s * .62, y), (s * .82, y - .1)], .07) for s in (1, -1) for y in (-.2, .12, .44)]
@mu(AM)
def magnetic_grip(p): p.A(0, .12, .46, 0, 180, .32); [p.R(s * .46, -.14, .32, .54, r=0) for s in (1, -1)]; [p.R(s * .46, -.2, .4, .055, 0) for s in (1, -1)]; [p.A(0, -.44, r, 205, 335, .07, ry=r * .8) for r in (.28, .50)]
@mu(GR)
def choir_link(p):
    N = [(0, -.56), (-.54, .36), (.54, .36)]; [p.L([N[i], N[(i + 1) % 3]], .08) for i in range(3)]; [p.E(x, y, .33, f=0) for x, y in N]; [(p.E(x, y - .08, .15), p.P(sm([(x - .12, y + .07), (x + .12, y + .07), (x + .24, y + .27), (x - .24, y + .27)]))) for x, y in N]; p.E(0, .06, .11)
@mu(AM)
def borrowed_voice(p): p.P(sm([(-.8, .0), (-.42, -.34), (-.14, -.40), (0, -.31), (.14, -.40), (.42, -.34), (.8, 0), (.4, .40), (0, .50), (-.4, .40)])); p.P(sm([(-.60, .0), (0, -.13), (.60, 0), (0, .24)]), 0); [p.L([(x, .05 - h), (x, .05 + h)], .055) for x, h in ((-.3, .03), (-.15, .09), (0, .13), (.15, .09), (.3, .03))]; [p.A(0, .1, r, 235, 305, .07) for r in (.72, .9)]
@mu(AM)
def shared_pain(p):
    for s in (1, -1): p.E(s * .56, -.42, .2); p.P(sm([(s * .42, -.16), (s * .7, -.16), (s * .88, .14), (s * .84, .76), (s * .34, .76), (s * .30, .14)]))
    p.P([(math.cos(a) * r, .12 + math.sin(a) * r) for i in range(16) for a, r in ((i * pi / 8, .46 if i % 2 == 0 else .30),)], 0); p.P([(math.cos(a) * r, .12 + math.sin(a) * r) for i in range(16) for a, r in ((i * pi / 8, .37 if i % 2 == 0 else .15),)])
@mu(GR)
def quiet_mind(p): p.P(HEAD); p.L([(.02 + (.04 + .021 * t) * math.cos(t), -.24 + (.04 + .021 * t) * math.sin(t)) for t in np.linspace(0, 4.4 * pi, 80)], .07, 0)
def mut():
    N = 64; S = 8; n = N * S; yy, xx = grid(n, n); c = n / 2; r = np.hypot(xx - c, yy - c) / S
    H = 3.2 * S * bevel((r - 31) * S, 3 * S) - 3 * S * ss(27.2, 25.6, r) + .8 * S * np.exp(-((r - 23.8) / .6) ** 2)
    for a in range(8): H = rivet(H, yy, xx, c + 29 * S * math.cos(a * pi / 4 + pi / 8), c + 29 * S * math.sin(a * pi / 4 + pi / 8), 1.25 * S)
    ring = steel(H, 301, rust=.38, base=(92, 82, 66), S=S, scr=20); disc = steel(H, 305, rust=.06, base=(34, 31, 27), S=S, scr=30, spec=.12, wear=.2) * (1.25 - .5 * np.clip(r / 26, 0, 1))[..., None]; base = mix(ring, disc, ss(26.6, 25.8, r))
    for k, (f, col) in MU.items():
        p = Pen(n); f(p); m = np.asarray(p.im.resize((int(n * .70),) * 2, Image.LANCZOS)) / 255.; M = np.zeros((n, n)); o = (n - m.shape[0]) // 2; M[o:o + m.shape[0], o:o + m.shape[0]] = m
        cc = C(*col); dt = ndi.distance_transform_edt(M > .5); h = 2.2 * S * np.sqrt(np.clip(dt / (1.8 * S), 0, 1)); al = cc * (1.08 - .42 * (yy / n))[..., None] * (1 + .07 * fbm((n, n), 4 * S, 9))[..., None]
        g = shade(G(h, S * .3), al, spec=.35, gloss=14, ao=.02, aor=S * 2); im = base * (1 - .62 * ss(0, .5, np.roll(G(M, S * .9), (S, S // 2), (0, 1))))[..., None]
        im = im + cc * (G(M, 3.2 * S) * .30)[..., None] * ss(27, 24, r)[..., None]; im = mix(im, g, G(M, S * .18)); save(down(im, ss(31.4, 30.8, r), S), f"mut/{k}.png")
ST = {}
def stt(col):
    def d(f): ST[f.__name__] = (f, col); return f
    return d
@stt((146, 208, 60))
def poisoned(p): p.E(0, -.22, .56, .5); p.R(0, .38, .56, .5); p.E(-.24, -.16, .16, f=0); p.E(.24, -.16, .16, f=0); p.P([(0, .02), (.1, .2), (-.1, .2)], 0); [p.L([(x, .36), (x, .66)], .07, 0) for x in (-.12, .12)]
@stt((206, 44, 30))
def bleeding(p): p.P(drop(-.14, -.06, .82)); p.P(drop(.56, .44, .40), 0); p.P(drop(.58, .46, .34))
@stt((255, 140, 36))
def burning(p): p.P(sm([(.05, -.95), (.2, -.5), (.56, -.2), (.66, .3), (.4, .8), (0, .92), (-.42, .8), (-.66, .32), (-.5, -.1), (-.3, .05), (-.22, -.4)])); p.P(sm([(.04, -.02), (.28, .36), (.18, .74), (-.12, .76), (-.24, .44)]), 0)
@stt((255, 206, 84))
def stunned(p):
    def star(x, y, s): p.P([(x + s * r * math.sin(i * pi / 5), y - s * r * math.cos(i * pi / 5)) for i in range(10) for r in ((1, .42)[i % 2],)])
    star(-.1, .12, .68); star(.66, -.54, .34); star(-.68, -.62, .27)
@stt((180, 220, 50))
def irradiated(p): p.E(0, 0, .19); [p.P([(0, 0)] + [(.92 * math.cos(math.radians(a)), .92 * math.sin(math.radians(a))) for a in np.linspace(c - 30, c + 30, 12)]) for c in (30, 150, 270)]; p.E(0, 0, .30, f=0); p.E(0, 0, .2)
@stt((226, 200, 150))
def crippled(p): bone(p, -pi / 4, 0, 0, .58, .15); p.L([(-.16, -.42), (.06, -.12), (-.12, .1), (.2, .42)], .15, 0)
@stt((224, 150, 60))
def hungry(p): p.P(rot([(-.1, -.1), (.1, -.1), (.13, .85), (-.13, .85)], -.0, -.42, 0)); [p.L([(-.42 + x, -.8), (-.42 + x, -.3)], .11) for x in (-.24, 0, .24)]; p.L([(-.62, -.24), (-.22, -.24)], .14); p.P(sm([(.36, -.86), (.66, -.5), (.62, .0), (.52, .1), (.36, .1)])); p.P([(.32, 0), (.54, 0), (.56, .85), (.30, .85)])
@stt((96, 166, 200))
def thirsty(p): p.P([(-.56, -.72), (.56, -.72), (.42, .8), (-.42, .8)]); p.P([(-.40, -.6), (.40, -.6), (.33, .12), (-.33, .12)], 0); p.P(drop(0, -.26, .30))
@stt((150, 160, 200))
def tired(p): [p.L([(x, y), (x + s, y), (x, y + s), (x + s, y + s)], w) for x, y, s, w in ((-.72, -.04, .74, .2), (.16, -.72, .5, .15))]
@stt((206, 160, 84))
def encumbered(p): p.P([(-.46, -.3), (.46, -.3), (.78, .8), (-.78, .8)]); p.A(0, -.5, .24, 0, 360, .16); p.L([(0, -.02), (0, .5)], .14, 0); p.P([(-.28, .3), (.28, .3), (0, .64)], 0)
@stt((140, 170, 120))
def sneaking(p): eye(p, 0, 0, .92, .28); p.L([(-.72, .72), (.72, -.72)], .3, 0); p.L([(-.72, .72), (.72, -.72)], .14)
@stt((236, 214, 120))
def lamp(p):
    q = -pi / 5                                                                               # a hand lamp, head up to the right, and its rays
    p.P(rot([(-.86, -.15), (.02, -.15), (.02, .15), (-.86, .15)], q)); p.P(rot([(.02, -.15), (.34, -.36), (.34, .36), (.02, .15)], q)); p.R(*rot([(-.46, 0)], q)[0], .16, .16, 0)
    [p.L(rot([(.52, y0), (.94, y1)], q), .09) for y0, y1 in ((-.30, -.56), (0, 0), (.30, .56))]
@stt((220, 120, 90))
def addicted(p): q = -pi / 4; p.P(rot([(-.42, -.2), (.36, -.2), (.36, .2), (-.42, .2)], q)); p.P(rot([(-.2, -.1), (.26, -.1), (.26, .1), (-.2, .1)], q), 0); p.L(rot([(.36, 0), (1.05, 0)], q), .08); p.L(rot([(-.42, 0), (-.84, 0)], q), .12); [p.L(rot([(x, -w), (x, w)], q), .13) for x, w in ((-.46, .34), (-.88, .22))]
@stt((170, 200, 70))
def infected(p): p.E(0, 0, .44); [(p.L(rot([(.4, 0), (.76, 0)], a), .1), p.E(*rot([(.80, 0)], a)[0], .13)) for a in np.arange(8) * pi / 4]; p.E(-.14, -.1, .11, f=0); p.E(.16, .1, .09, f=0)
@stt((190, 184, 170))
def blind(p): p.P([(u * .9, .1 - .45 * math.cos(u * pi / 2)) for u in np.linspace(-1, 1, 30)] + [(u * .9, .1 + .34 * math.cos(u * pi / 2)) for u in np.linspace(1, -1, 30)]); p.P([(-1, -.42), (1, -.16), (1, .30), (-1, .04)], 0); p.P([(-1, -.32), (1, -.06), (1, .20), (-1, -.06)])
@stt((240, 170, 70))
def knockdown(p): p.E(-.62, .34, .23); p.L([(-.3, .42), (.36, .42), (.84, .5)], .28); p.L([(-.9, .80), (.9, .80)], .1); p.P([(.0, .16), (-.3, -.3), (-.12, -.3), (-.12, -.86), (.12, -.86), (.12, -.3), (.3, -.3)])
@stt((120, 170, 190))
def defending(p): p.P(sm([(0, -.88), (.7, -.62), (.66, .12), (.38, .6), (0, .9), (-.38, .6), (-.66, .12), (-.7, -.62)])); p.P(sm([(0, -.64), (.5, -.46), (.46, .08), (.26, .42), (0, .62)]), 0)
def status():
    N, S = 28, 12; n = N * S; yy, xx = grid(n, n); d = rbox(yy, xx, 0, 0, n, n, 5 * S)
    for k, (f, col) in ST.items():
        p = Pen(n); f(p); q = int(n * .74); m = np.asarray(p.im.resize((q, q), Image.LANCZOS)) / 255.; M = np.zeros((n, n)); o = (n - q) // 2; M[o:o + q, o:o + q] = m; cc = C(*col)
        im = (C(24, 21, 18) + .10 * cc)[None, None] * (1.15 - .4 * yy / n)[..., None]; e = np.exp(-((d + 1.0 * S) / (.75 * S)) ** 2); im = mix(im, cc * .55, e * .9); im = im + cc * (G(M, 2.2 * S) * .22)[..., None]
        h = 1.2 * S * np.sqrt(np.clip(ndi.distance_transform_edt(M > .5) / (1.1 * S), 0, 1)); g = shade(G(h, S * .3), cc * (1.15 - .35 * yy / n)[..., None], spec=.2, gloss=10, ao=0); im = mix(im, g, M); save(down(im, ss(.4 * S, -.4 * S, d), S), f"status/{k}.png")
def cursors():
    N, S = 32, 12; n = N * S
    def crosshair(p): p.A(0, 0, .56, 0, 360, .11); [p.L(rot([(.36, 0), (.90, 0)], a), .11) for a in np.arange(4) * pi / 2]; p.E(0, 0, .09)
    def arrow(p): p.P([(-.90, -.90), (-.90, .52), (-.54, .20), (-.28, .80), (-.02, .68), (-.28, .10), (.20, .06)])
    def move(p): p.A(0, .1, .66, 0, 360, .11, ry=.36); p.P([(0, .22), (-.30, -.26), (-.11, -.26), (-.11, -.84), (.11, -.84), (.11, -.26), (.30, -.26)])
    def talk(p): p.P(sm([(-.82, -.2), (-.5, -.72), (.5, -.72), (.82, -.2), (.5, .3), (.06, .36), (-.42, .82), (-.38, .32), (-.62, .22)])); [p.E(x, -.2, .1, f=0) for x in (-.36, 0, .36)]
    def use(p): 
        p.P([(r * math.cos(a), r * math.sin(a)) for i in range(8) for o, r in ((-.30, .62), (-.19, .88), (.19, .88), (.30, .62)) for a in (i * pi / 4 + o,)]); p.E(0, 0, .30, f=0)
    def exit_(p): p.L([(-.1, -.76), (-.74, -.76), (-.74, .76), (-.1, .76)], .14); p.P([(-.38, -.14), (.26, -.14), (.26, -.46), (.90, 0), (.26, .46), (.26, .14), (-.38, .14)])
    def blocked(p): p.A(0, 0, .70, 0, 360, .2); p.L([(-.46, -.46), (.46, .46)], .2)
    for k, f, c in (("default", arrow, (255, 190, 92)), ("move", move, (255, 184, 80)), ("talk", talk, (255, 200, 110)), ("attack", crosshair, (226, 58, 34)), ("use", use, (178, 208, 84)), ("exit", exit_, (255, 184, 80)), ("blocked", blocked, (196, 60, 40))):
        p = Pen(n); f(p); M = np.asarray(p.im) / 255.; yy, xx = grid(n, n); h = 1.5 * S * np.sqrt(np.clip(ndi.distance_transform_edt(M > .5) / (1.4 * S), 0, 1)); g = shade(G(h, S * .3), C(*c) * (1.1 - .25 * yy / n)[..., None] * (1 + .05 * fbm((n, n), 3 * S, 5))[..., None], spec=.3, gloss=12, ao=0)
        o = ss(1.5 * S, .9 * S, ndi.distance_transform_edt(M < .5)); save(down(mix(np.broadcast_to(C(20, 13, 8), g.shape), g, M), o, S), f"cursor_{k}.png")
def logo():
    S = 3; w, h = 900, 220; n = (h * S, w * S); F = "SairaStencilOne-Regular.ttf"; im = Image.new("L", (n[1], n[0])); d = ImageDraw.Draw(im)
    def line(t, y, W, tr=0):
        s = 40 * S; L = lambda s: sum(font(F, s).getlength(c) for c in t) + tr * S * (len(t) - 1)
        while L(s + 2) < W * S: s += 2
        f = font(F, s); x = (n[1] - L(s)) / 2; b = f.getbbox("O")
        for c in t: d.text((x, y * S - b[1]), c, fill=255, font=f); x += f.getlength(c) + tr * S
        return (b[3] - b[1]) / S
    h2 = line("TOMORROW", 92, 850, 3); h1 = line("ASHES OF", 18, 400, 12); yy, xx = grid(*n); X, Y = xx / S, yy / S; m = np.asarray(im) / 255.
    bar = np.zeros(n)
    for x0, x1 in ((28, 226), (674, 872)):
        for y0, t in ((40, 7), (54, 3)): bar = np.maximum(bar, (X > x0) & (X < x1) & (Y > y0) & (Y < y0 + t))
    m = np.maximum(m, bar); sd = ndi.distance_transform_edt(m < .5) - ndi.distance_transform_edt(m > .5)
    e = sd + .55 * S * fbm(n, 5 * S, 401) + .32 * S * fbm(n, 1.4 * S, 405); pit = fbm(n, 4 * S, 411) + .5 * fbm(n, 1.1 * S, 415); e = np.maximum(e - .2 * S, (pit - 2.75) * 3 * S); a = ss(.6 * S, -.6 * S, e)
    H = 3.2 * S * bevel(e, 3 * S); dr = .45 * ss(100, 215, Y)
    rgb = steel(H, 421, base=(186, 158, 112), rust=.58, S=S, scr=260, spec=.4, drips=dr - .15) * 1.15
    rgb = rgb * (1.12 - .25 * ss(0, 220, Y))[..., None]; sh = np.roll(G(a, 2.4 * S), (3 * S, 2 * S), (0, 1)) * .85; gl = G(a, 9 * S) * .55; bk = np.clip(np.maximum(sh, gl), 0, 1); A = a + bk * (1 - a)
    c = (rgb * a[..., None] + C(14, 9, 6) * (bk * (1 - a))[..., None]) / np.maximum(A, 1e-3)[..., None]; save(down(c, A, S), "logo.png")
def vignette():
    h, w = 450, 800; yy, xx = grid(h, w); u, v = (xx / w - .5) * 2, (yy / h - .5) * 2; r = (np.abs(u) ** 2.6 + np.abs(v) ** 2.6) ** (1 / 2.6); n = fbm((h, w), 60, 501) * .018 + fbm((h, w), 8, 505) * .003; a = .80 * ss(.62, 1.22, r + n * ss(.5, 1, r)); a = a + np.random.default_rng(1).uniform(-.5, .5, (h, w)) / 255
    save(Image.fromarray((np.dstack([np.broadcast_to(C(10, 6, 3), (h, w, 3)), np.clip(a, 0, 1)]) * 255 + .5).astype(np.uint8), "RGBA"), "vignette.png")
def icon():
    S = 4; N = 256; n = N * S; yy, xx = grid(n, n); c = n / 2; r = np.hypot(xx - c, yy - c) / S; d = rbox(yy, xx, 4 * S, 4 * S, n - 8 * S, n - 8 * S, 40 * S)
    H = 9 * S * bevel(d, 9 * S) + 5 * S * bevel((r - 108) * S, 8 * S) - 13 * S * ss(93, 86, r)
    for sx in (1, -1):
        for sy in (1, -1): H = rivet(H, yy, xx, c + sx * 94 * S, c + sy * 94 * S, 10 * S, slot=sx + sy * .7)
    st = steel(H, 601, rust=.52, base=(96, 88, 74), S=S, scr=120); nz = fbm((n, n), 22 * S, 605); f = fbm((n, n), 3 * S, 607)
    face = mix(C(255, 178, 64), C(150, 74, 20), ss(20, 92, r)) * (1 + .07 * nz + .03 * f)[..., None]; face = mix(face, C(70, 34, 14), ss(1.0, 2.2, nz + .3 * f) * .7)
    ink = np.zeros((n, n))
    def bar(a, l0, l1, w0, w1): 
        u = ((xx - c) * math.sin(a) - (yy - c) * math.cos(a)) / S; v = np.abs((xx - c) * math.cos(a) + (yy - c) * math.sin(a)) / S; t = np.clip((u - l0) / (l1 - l0), 0, 1); return ss(.6, -.6, v - (w0 + (w1 - w0) * t)) * (u > l0) * (u < l1)
    for i in range(12): ink = np.maximum(ink, bar(i * pi / 6, 60 if i % 3 == 0 else 68, 80, 5 if i % 3 == 0 else 2.6, 5 if i % 3 == 0 else 2.6))
    hd = np.maximum(bar(math.radians(98.5), -14, 52, 6.5, 4.5), bar(math.radians(102), -18, 76, 4.6, 2.4)); hd = np.maximum(hd, ss(9.6, 8.6, r))
    # crack through the glass
    p = Pen(n); rn = np.random.default_rng(2)
    for a0, l in ((-2.2, .68), (-1.5, .5), (-2.9, .55), (2.4, .4), (-.6, .35)):
        q = [(-.22, -.26)]; a = a0
        for _ in range(7): a += rn.normal(0, .3); q.append((q[-1][0] + l / 7 * math.cos(a), q[-1][1] + l / 7 * math.sin(a)))
        p.L(q, .008, 200)
    face = mix(face, C(26, 14, 8), ink * .92); face = face * (1 - .45 * np.roll(G(hd, 2.5 * S), (4 * S, 3 * S), (0, 1)))[..., None]; face = mix(face, C(22, 13, 9), hd); ck = np.asarray(p.im) / 255.; face = face + (1, .9, .7) * (ck * .5)[..., None]; face = face * (1 - .7 * np.exp(-np.maximum(87 - np.hypot(xx / S - 131, yy / S - 133), 0) / 7))[..., None]
    im = mix(st, face, ss(88, 86.8, r)); im = im + C(255, 150, 50) * (.30 * np.exp(-((r - 88) / 9) ** 2) * (r > 87))[..., None]; save(down(im, ss(.6 * S, -.6 * S, d), S), "icon.png")
if __name__ == "__main__":
    for k in sys.argv[1:] or ["mut", "status", "cursors", "logo", "vignette", "icon"]: globals()[k]()
