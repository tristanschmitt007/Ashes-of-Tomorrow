"""Ashes of Tomorrow score. usage: audio_music.py [track ...]
Shared material: the ASH motif  D A Bb F E (rise of a fifth, a sigh, an unresolved fall), its answer D C A,
and the CLOCK motif (falling minor third, F D). 'ending' is the only cue where the motif resolves, in D major."""
import sys, time
from audio_lib import *
ASH = [0, 7, 8, 3, 2]; ANS = [0, -2, -5]; ASHMAJ = [0, 7, 9, 4, 2]
RH = [2, 1, 3, 2, 4]
def line(T, fn, t0, beat, root, degs, rh, g, pan=0, send=.5, hum=.02, over=1.0):
    t = t0
    for i, (d, r) in enumerate(zip(degs, rh)):
        if d is not None: T.add(fn(hz(root+d), r*beat*over), t+T.rng.normal(0, hum), g*T.rng.uniform(.82, 1.05), pan, send)
        t += r*beat
    return t
def pad(T, fn, t0, dur, notes, g, send=.5, **k):
    for m in notes: T.add(fn(hz(m), dur, T.rng, **k), t0, g/len(notes)**.5, 0, send)

def menu():
    T = Track(128, 11); r = T.rng; b = 1.0
    T.layer(T.drone(hz('D1'), 9, 1.0, .1), .11*T.lfo(2, .6, 1), .15)
    T.layer(T.drone(hz('A2'), 6, 1.5, .15), .03*T.env([(0, .3), (40, 1), (64, .5), (100, 1.1), (120, .3)]), .6)
    T.layer(T.noise(180, 900, .5), .012*T.lfo(5)*T.lfo(3, .3, 1), .4)
    ch = [['D3','A3','F4'], ['Bb2','F3','D4'], ['G2','D3','Bb3'], ['A2','E3','D4'], ['D3','A3','F4'], ['F2','C3','A3'], ['Eb2','Bb2','G3'], ['A2','E3','C#4']]
    for i, c in enumerate(ch):
        t = i*16; g = [.05, .07, .08, .08, .1, .12, .12, .08][i]
        pad(T, strings, t, 15, c, g, .6, a=4, r=4, bright=.7 if i < 4 else .95)
        T.add(cello(hz(c[0])/(1 if hz(c[0]) < 110 else 2), 14, r, 3, 4, .8), t, .09, -.1, .3)
        T.add(boom(r, 70, 36, 3.5, .15), t, .14 if i % 2 == 0 else .08, 0, .5)
    pf = lambda f, d: 1.5*piano(f, max(5, d*2.2), r, .4, .8)
    line(T, pf, 4, b, midi('D4'), ASH, RH, .2, -.15, .55); line(T, pf, 20, b, midi('D4'), ANS, [3, 3, 6], .16, -.1, .6)
    line(T, pf, 36, b, midi('D4'), ASH, RH, .2, -.15, .55); line(T, pf, 53, b, midi('D4'), [2, 3, -1, None, -5], [2, 1, 3, 1, 4], .16, .1, .6)
    ce = lambda f, d: cello(f, d, r, .5, 1.4, 1.2, .006)
    line(T, ce, 66, b, midi('D3'), ASH, [3, 1, 4, 2, 5], .15, .2, .5); line(T, ce, 82, b, midi('F3'), [0, 7, 9, 5, 4], [3, 1, 4, 2, 5], .15, .2, .5)
    line(T, pf, 98, b, midi('D5'), [5, 3, 2, 0, -2], [2, 1, 3, 2, 4], .11, -.3, .7); line(T, pf, 113, b, midi('D4'), [-5, -1, 2, -5], [2, 2, 3, 6], .15, 0, .7)
    for t, c in [(64, ['D4','A4']), (80, ['C4','F4']), (96, ['Bb3','G4'])]: pad(T, choir, t, 14, c, .07, .9, vow='oo', a=4, r=5)
    for t, n, p in [(10, 'D5', .6), (44, 'A4', -.6), (60, 'E5', .5), (90, 'Bb4', -.7), (118, 'C#5', .6)]: T.add(bowed(hz(n), 7, r, 5), t, .035, p, .9)
    for t in (30, 62, 94, 126): T.add(chime(hz('F4'), 7, r), t, .05, .5, .9); T.add(chime(hz('D4'), 9, r), t+1, .06, .45, .9)
    return T.master(5.5, .85, 3200, 1.4, .0011, air=8000)

def eisenheim():
    T = Track(120, 23); r = T.rng
    T.layer(T.cloud([(hz('D1'), 1, .08), (hz('D2'), .7, .1), (hz('Eb2'), .35, .15), (hz('A2'), .25, .1), (hz('D3')*1.01, .12, .3), (hz('Ab3'), .07, .3)]), .1*T.lfo(3, .5, 1), .3)
    T.layer(T.cloud([(hz(n)*q, a, .5) for n, a in [('A4', 1), ('Bb4', .8), ('E5', .5), ('F5', .4)] for q in (1, 1.004)]), .013*T.env([(0, 0), (30, 1), (48, .1), (75, 1.3), (96, .2), (110, .8)]), 1)
    T.layer(T.noise(300, 1500, .6), .011*T.lfo(7)*T.lfo(4, .2, 1), .3)
    # clocks that start, falter and stop
    def clock(t0, n, per, f, pan, g):
        t = t0
        for i in range(n):
            q = i/n; T.add(tick(r, f*(1 if i % 2 else 1.12), .06, 480), t, g*(1-.5*q), pan, .55)
            t += per*(1+max(0, q-.6)**2*6+r.normal(0, .012))
        T.add(tick(r, f*.7, .09, 300), t+.35, g*.6, pan, .9)
    clock(3, 17, 1., 1750, -.45, .11); clock(41, 22, .75, 2300, .55, .07); clock(44, 14, 1., 1600, -.3, .09); clock(82, 19, 1., 1750, .1, .11)
    # town chime counts five, always five
    for i in range(5):
        T.add(chime(hz('F3'), 8, r), 22+i*2.5, .075, .25, .8); T.add(chime(hz('D3'), 9, r), 23.1+i*2.5, .085, .25, .8) if i == 4 else None
    for i in range(3): T.add(chime(hz('F3')*.97, 8, r), 100+i*3.1, .05-.01*i, -.35, 1.)
    mb = lambda f, d: mbox(f, 3.2, r, r.normal(-8, 14))
    line(T, mb, 12, .62, midi('D5'), ASH, RH, .085, .35, .8, .03); line(T, mb, 39, .7, midi('D5'), ASH[:4], [2, 1, 3.4, 2], .075, .35, .8, .05)
    line(T, mb, 67, .62, midi('D5'), [0, 7, 8, 6, 5, 3], [2, 1, 3, 2, 3, 4], .085, .3, .8, .03); line(T, mb, 111, .95, midi('D5'), [0, 7, 8], [2, 1.2, 3], .06, .3, .9, .06)
    pf = lambda f, d: piano(f, 7, r, .45, 2.5)
    for t, n in [(8, 'D2'), (31, 'Eb2'), (58, 'D2'), (59.5, 'A2'), (76, 'Bb1'), (92, 'A1'), (108, 'D2')]: T.add(pf(hz(n), 6), t, .2, -.2, .6)
    for t, c in [(28, ['D4','Eb4']), (54, ['A3','Bb3','E4']), (88, ['D4','F4','Ab4'])]: pad(T, strings, t, 9, c, .05, .9, a=5, r=4, bright=.55)
    pad(T, choir, 70, 10, ['D3','A3'], .05, 1, vow='oo', a=4, r=5); pad(T, choir, 84, 8, ['Eb3','Bb3'], .05, 1, vow='oo', a=3, r=5)
    for t, n, p in [(17, 'Ab4', -.7), (50, 'E4', .7), (80, 'D5', -.5), (105, 'Bb4', .6)]: T.add(bowed(hz(n), 6, r, 5), t, .04, p, .9)
    for t, p in [(36, .8), (64, -.8), (97, .7)]: T.add(scrape(r, 2.2, 410), t, .03, p, 1.2)
    for t in (0, 30, 60, 90): T.add(boom(r, 60, 34, 4, .1), t, .12, 0, .6)
    return T.master(6.5, .9, 2800, 1.7, .0016, air=7500)

def wasteland():
    T = Track(144, 37); r = T.rng; b = 1.0
    T.layer(T.drone(hz('D1'), 8, 1.1, .1), .09*T.lfo(3, .5, 1), .15); T.layer(T.drone(hz('D3'), 7, 1.3, .4), .018*T.lfo(5, 0, 1), .6)
    for lo, hi, k in [(250, 700, 5), (600, 1500, 7), (1300, 3000, 11)]: T.layer(T.noise(lo, hi, .5), .013*T.lfo(k)*T.lfo(k+4, .2, 1), .3)
    sl = lambda t, ns, g, p: T.add(slide([(hz(n), d) for n, d in ns], r, .7), t, g, p, .55)
    sl(6, [('D3', 2), ('A3', 1), ('Bb3', 3), ('F3', 2), ('E3', 5)], .2, -.2); sl(24, [('D3', 3), ('C3', 3), ('A2', 6)], .2, -.2)
    sl(42, [('D3', 2), ('A3', 1), ('C4', 3), ('A3', 1), ('G3', 1), ('F3', 5)], .2, -.2); sl(78, [('A3', 2), ('D4', 1), ('Eb4', 3), ('Bb3', 2), ('A3', 5)], .18, -.1)
    sl(96, [('G3', 2), ('F3', 1), ('D3', 3), ('C3', 1), ('D3', 6)], .2, -.2); sl(126, [('D3', 2), ('A3', 1), ('Bb3', 3), ('A3', 7)], .17, -.2)
    roots = ['D2','D2','Bb1','C2','D2','G1','Bb1','A1','D2']
    for i, n in enumerate(roots):
        t = i*16
        for k, (o, x) in enumerate([(0, 0), (12, 3), (7, 6), (12, 8), (0, 11)]):
            if 48 <= t < 64 and k > 2: continue
            T.add(pluck(hz(midi(n)+o), 5, r, .25, .5), t+x+r.normal(0, .03), .16*(1 if k == 0 else .6), .25, .4)
        T.add(cello(hz(n), 14, r, 4, 4, .6), t, .07, 0, .4)
    rd = lambda f, d: reed(f, d, r, .5, .7)
    line(T, rd, 58, b, midi('D4'), [7, 5, 3, 0], [2, 1, 1, 5], .05, .6, 1.1); line(T, rd, 68, b, midi('D4'), [3, 2, 0, -2, 0], [1.5, .5, 2, 1, 5], .05, .6, 1.1)
    line(T, rd, 112, b, midi('D4'), ASH, [2, 1, 3, 2, 4], .05, .6, 1.1)
    for t, c in [(64, ['G3','D4','Bb4']), (80, ['Bb3','F4','D4']), (96, ['A3','E4']), (112, ['D3','A3','F4'])]: pad(T, strings, t, 14, c, .065, .7, a=5, r=4, bright=.8)
    for t in range(0, 144, 8):
        if 32 <= t < 128: T.add(taiko(r, 62, 1.6, .3), t, .1, -.1, .6); T.add(taiko(r, 70, 1.2, .2), t+1.5, .05, .1, .6)
    for t, n, p in [(18, 'D4', .7), (38, 'A4', -.7), (75, 'Eb5', .6), (92, 'G4', -.6), (122, 'D5', .7), (138, 'A4', -.4)]: T.add(bowed(hz(n), 7, r, 5), t, .035, p, .9)
    for t, p in [(29, -.8), (55, .8), (88, -.7), (109, .8), (135, -.6)]: T.add(clank(r, 290, 2.5, 1.3), t, .035, p, 1.2)
    return T.master(4.8, .75, 3400, 1.6, .001, air=8500)

def settlement():
    b = 60/76; bar = 3*b; T = Track(48*bar, 41); r = T.rng
    H = [('D', 'm'), ('Bb', ''), ('F', ''), ('C', ''), ('D', 'm'), ('G', 'm'), ('A', '7'), ('D', 'm')]
    H2 = [('F', ''), ('C', ''), ('G', 'm'), ('D', 'm'), ('Bb', ''), ('F', ''), ('G', 'm'), ('A', '7')]
    form = [H, H, H2, H, H2, H]
    def voic(c, q):
        x = 48+NOTES[c]; x = x if x < 57 else x-12; th = 3 if q == 'm' else 4; return [x-12, x, x+7, x+12, x+12+th, x+19 if q != '7' else x+22]
    pats = [[0, 3, 4, 5, 4, 3], [0, 2, 3, 4, 5, 4], [0, 3, 5, 4, 3, 2]]
    for i in range(48):
        s = i//8; v = voic(*form[s][i % 8]); t = i*bar; p = pats[(i+s) % 3]; thin = s == 0 or (s == 5 and i % 8 > 4)
        for k in range(6):
            if thin and k in (1, 3): continue
            T.add(pluck(hz(v[p[k]]), 2.6, r, .42+.2*(k == 0), .45), t+k*b/2+(.022 if k % 2 else 0)+r.normal(0, .009), (.2 if k == 0 else .115)*r.uniform(.8, 1.1), -.35, .22)
        if s in (1, 2, 3, 4):
            for k in (1, 2):
                for j, m in enumerate(v[3:6]): T.add(pluck(hz(m), .9, r, .3, .9, .3), t+k*b+j*.013+r.normal(0, .008), .055, .45, .25)
            T.add(bassnote(hz(v[0]) if hz(v[0]) > 45 else 2*hz(v[0]), 2*b, r, .35, 1.1), t, .13, 0, .1)
            T.add(taiko(r, 85, .5, .15), t, .07, .05, .2); T.add(hat(r, .05, 2500, 7000), t+2*b, .025, .3, .3); T.add(hat(r, .04, 3000, 7000), t+b, .015, .3, .3)
        if s in (2, 3, 4) and i % 2 == 0:
            pad(T, strings, t, 2*bar-.3, v[2:5], .055, .5, a=1., r=1.4, bright=.7)
    rd = lambda f, d: reed(f, d*.96, r, .18, .5)
    D4 = midi('D4')
    A = [(0, 2), (7, 1), (8, 2), (7, 1), (3, 2), (5, 1), (2, 3), (3, 1), (2, 1), (0, 1), (-2, 2), (-5, 1), (-1, 2), (2, 1), (0, 3)]
    Bm = [(7, 2), (10, 1), (10, 1.5), (8, .5), (7, 1), (8, 2), (5, 1), (3, 3), (3, 1), (5, 1), (7, 1), (10, 2), (7, 1), (5, 1.5), (3, .5), (2, 1), (-1, 3)]
    for s, mel, g in [(1, A, .1), (2, Bm, .1), (3, A, .105)]:
        line(T, rd, s*8*bar, b, D4, [m[0] for m in mel], [m[1] for m in mel], g, .15, .35, .015)
    fid = lambda f, d: cello(f, d, r, .12, .35, 1.5, .006)
    line(T, fid, 4*8*bar, b, D4, [m[0] for m in Bm], [m[1] for m in Bm], .13, .3, .4, .015)
    line(T, rd, 4*8*bar, b, D4, [3, 2, 0, 0, 3, 5, 2, 2], [3]*8, .05, -.1, .5, .02)
    pf = lambda f, d: piano(f, 3.5, r, .5, 1.2)
    line(T, pf, 5*8*bar, b, D4+12, [m[0] for m in A], [m[1] for m in A], .1, .25, .45, .025); line(T, pf, 4*bar, b, D4+12, ANS, [3, 3, 6], .08, .25, .5)
    T.layer(T.drone(hz('D2'), 4, 1.5, .15), .018, .3)
    for _ in range(260): T.add(fade(hp(r.standard_normal(220), 1200)*np.exp(-np.arange(220)/r.uniform(12, 60)), .0002, .001), r.uniform(0, T.T), r.exponential(.012), r.uniform(-.6, .6), .15)  # brazier crackle
    return T.master(1.9, .6, 4200, .7, .0013, air=9500, hiss=-62)

def dungeon_bunker():
    b = .75; T = Track(160*b, 53); r = T.rng
    T.layer(T.cloud([(49.0, 1, .04), (98.05, .7, .05), (147.1, .3, .05), (196.2, .22, .06), (294, .1, .1), (392.5, .05, .15), (588, .025, .2)]), .085*T.lfo(4, .7, 1), .15)
    T.layer(T.drone(hz('D1'), 6, 1., .1), .06*T.env([(0, .2), (30, 1), (60, .4), (90, 1.2), (110, .3)]), .2)
    T.layer(T.noise(150, 600, .5), .02*T.lfo(6, .3, 1), .3); T.layer(T.noise(1800, 5000, .5), .004*T.lfo(9), .4)
    # tired pump: 5-beat machine cycle against the 4-beat pulse
    for i in range(160):
        t = i*b; sec = i//32
        if i % 5 == 0: T.add(taiko(r, 52, .9, .5), t, .13, -.2, .35); T.add(hat(r, .3, 500, 2600)*.6, t+b*.5, .05*(1 if sec else .5), -.25, .5)
        if i % 5 == 3 and sec in (1, 2, 3, 4): T.add(clank(r, 215, 1.1, 1.6), t, .045, .5, .6)
        if sec in (1, 3, 4) and i % 4 in (0, 1.5, 3): T.add(bassnote(hz('D1') if i % 16 < 12 else hz('Eb1'), .5, r, .4, 1.5), t, .13, 0, .15)
        if sec in (2, 3) and i % 2: T.add(tick(r, 3100, .03, 900), t+b/2, .025, .65, .5)
    br = lambda f, d: cello(f, d, r, .5, 1.2, 1.1, .005)
    line(T, br, 24, b, midi('D2'), ASH, [4, 2, 6, 4, 8], .17, .1, .5); line(T, br, 72, b, midi('D2'), [0, 7, 8, 6, 1], [4, 2, 6, 4, 10], .18, .1, .5)
    bl = lambda f, d: osc(f, [1, .1, .05], secs(.9))*adsr(secs(.9), .02, r=.5)
    for t in (12, 45, 60, 93, 108): line(T, bl, t, b, midi('F5'), [0, -3], [1, 2], .03, -.6, 1.3)   # clock motif as a dead intercom chime
    for t, c in [(18, ['D3','Eb3','A3']), (42, ['C#3','D3','Ab3']), (66, ['D3','F3','Ab3','E4']), (90, ['Eb3','Bb3','D4'])]: pad(T, strings, t, 12, c, .075, .7, a=5, r=4, bright=.65)
    for t, n, p in [(6, 'Eb4', .7), (36, 'A4', -.7), (54, 'D4', .6), (84, 'Ab4', -.6), (102, 'C#5', .7)]: T.add(bowed(hz(n), 6, r, 4, 1.5), t, .042, p, .8)
    for t, p, f in [(15, .8, 160), (33, -.8, 240), (51, .7, 130), (79, -.7, 190), (99, .8, 260), (115, -.5, 145)]: T.add(clank(r, f, 3, 1.2, 20), t, .075, p, 1.2)
    for t in (28, 87): T.add(scrape(r, 3, 330), t, .045, -.5, 1.2)
    for t in (0, 24, 48, 72, 96): T.add(boom(r, 75, 32, 4, .2), t, .17, 0, .6)
    return T.master(4.2, .8, 2900, 1.3, .0009, drive=.9, air=8000)

def dungeon_deep():
    T = Track(135, 67); r = T.rng
    T.layer(T.cloud([(hz('D1')*.98, 1, .15), (hz('A1'), .5, .2), (hz('Eb2'), .3, .3), (hz('D2'), .3, .1)]), .11*T.lfo(4, .4, 1), .2)
    T.layer(T.cloud([(f*q, a, 1.2) for f, a in [(311, .6), (466, 1), (622, .7), (880, .4), (1244, .2)] for q in (1, 1.011)]), .015*T.lfo(5)*T.lfo(2, .2, 1), 1.)
    for v, k in [(700, 9), (1100, 11), (450, 7)]: T.layer(T.noise(v*.88, v*1.12), .011*T.lfo(k)*T.lfo(k*3+1, .2, 1), .8)   # breathing rock
    def gl(f0, f1, dur, g, p):   # sinking choir
        n = secs(dur); fr = f0*(f1/f0)**np.linspace(0, 1, n); k = nh(f0, 4000); am = k**-1.*bumps(k*f0, VOWEL['oo'])
        for c in (-11, 3, 13): T.add(nrm(osc(fr*2**((c+12*smooth_rand(r, n, 1.5))/1200), am, n, r.random()))*adsr(n, dur*.4, r=dur*.45), p, g, c/18, 1.)
    gl(hz('D4'), hz('A3'), 12, .035, 10); gl(hz('F4'), hz('Bb3'), 12, .035, 13); gl(hz('Eb4'), hz('A3'), 14, .04, 58); gl(hz('Ab4'), hz('D4'), 14, .03, 61); gl(hz('D4'), hz('Ab3'), 15, .045, 104); gl(hz('A4'), hz('Eb4'), 15, .03, 106)
    ch = lambda f, d: chime(f, 9, r)
    line(T, ch, 26, 1.35, midi('D4'), ASH, RH, .075, -.3, 1., .06); line(T, ch, 82, 1.35, midi('D4'), [0, 7, 8, 1], [2, 1, 4, 5], .08, .3, 1., .06); line(T, ch, 122, 1.35, midi('D3'), [3, 0], [2, 4], .09, 0, 1., .03)
    ce = lambda f, d: cello(f, d, r, 1.2, 2.5, .8, .008)
    line(T, ce, 44, 1.35, midi('D2'), [0, 1, 0, -4], [4, 3, 4, 6], .15, .1, .7); line(T, ce, 92, 1.35, midi('D2'), [0, 7, 8, 6], [3, 2, 4, 6], .15, -.1, .7)
    for i in range(34): 
        t = r.uniform(0, 135); T.add(drip(r, hz(['D5','F5','A5','Eb6','Bb5'][r.integers(5)]), .3), t, r.uniform(.01, .035), r.uniform(-.9, .9), 1.4)
    for k, t in enumerate([0, 1.1, 27, 28.1, 54, 55.1, 81, 82, 90, 90.95, 99, 99.9, 108, 108.8, 115, 115.7]): T.add(boom(r, 58, 33, 2.4, .1), t, .19 if k % 2 == 0 else .12, 0, .5)
    for t, n, p in [(5, 'Bb3', -.7), (20, 'E4', .7), (40, 'D4', -.5), (52, 'Ab4', .8), (76, 'Eb4', -.8), (98, 'B4', .6), (118, 'D4', -.6)]: T.add(bowed(hz(n), 8, r, 5, 1.3), t, .05, p, 1.)
    for t, p in [(35, .9), (70, -.9), (112, .9)]: T.add(clank(r, 105, 3.5, 1.5, 16), t, .05, p, 1.4)
    pad(T, strings, 100, 16, ['D3','Eb3','Ab3','A3'], .08, .8, a=8, r=4, bright=.6)
    return T.master(8, .95, 2500, 2.2, .0014, air=7000)

def combat():
    b = 60/126; bar = 4*b; T = Track(40*bar, 71); r = T.rng; s = b/4
    T.layer(T.drone(hz('D1'), 8, 1., .15), .05, .2)
    kit = dict(k=[taiko(r, 60, .8, 1.1) for _ in range(3)], l=[taiko(r, 92, .6, .9) for _ in range(3)], h=[taiko(r, 128, .45, .8) for _ in range(3)], s=[snarl(r) for _ in range(3)], c=[clank(r, f, .8, 1.2) for f in (260, 340, 410)], t=[hat(r, d) for d in (.04, .05, .09)])
    def hit(k, t, g, p, sd=.2): T.add(kit[k][r.integers(3)], t+r.normal(0, .003), g*r.uniform(.85, 1.08), p, sd)
    roots = ['D','D','D','D','Bb','Bb','C','C','D','D','Eb','Eb','D','D','C','A']
    for i in range(40):
        t = i*bar; sec = i//8; brk = sec == 3; full = sec in (1, 2, 4); q = i % 8
        for k in range(16):
            tk = t+k*s
            if not brk or i % 8 >= 4:
                if k in (0, 6, 10): hit('k', tk, .34 if k == 0 else .25, 0, .15)
                if k in (3, 13, 14) and full: hit('l', tk, .15, -.35)
                if k in (5, 11, 15) and sec in (2, 4): hit('h', tk, .11, .4)
                if k in (4, 12): hit('s', tk, .2 if full else .12, .08, .3)
                if k % 2 == 0 or full: hit('t', tk, (.05 if k % 4 == 2 else .024), .35, .12)
            elif k in (0, 8): hit('k', tk, .28, 0, .6)
            if k == 8 and i % 2 and not brk: hit('c', tk, .12, -.5, .4)
            if q == 7 and k >= 8: hit('lh'[k % 2], tk, .1+.015*(k-8), (k-12)/8)
        rt = roots[(i-8) % 16] if sec else 'D'; o = 1; f = hz(midi(rt+str(o))); f = f*2 if f < 34 else f
        for k, acc in zip([0, 3, 6, 8, 10, 12, 14], [1, .8, .9, .7, .9, .7, .8]):
            if brk and q < 4 and k: continue
            ff = f*2 if f < 50 else f
            T.add(bassnote(ff*(2 if k in (6, 14) else 1), 2.3*s if k < 8 else 1.7*s, r, 1.1 if full else .7, 2.4), t+k*s, .17*acc, 0, .08)
        if full or (brk and q >= 4):    # string ostinato
            for k in range(8):
                m = midi(rt+'3')+[0, 0, 7, 0, 8 if rt in 'DA' else 7, 7, 3 if rt == 'D' else 5, 2][k]; T.add(cello(hz(m), s*1.2, r, .015, .07, 1.5, 0), t+2*k*s, .12, .3, .25); T.add(cello(hz(m-12), s*1.2, r, .015, .07, 1.4, 0), t+2*k*s, .1, -.3, .2)
    hn = lambda f, d: brass(f, d*.9, r, .06, .25, 1.8)
    for st, g in [(16, .16), (32, .17)]:
        line(T, hn, st*bar, b, midi('D3'), ASH, [4, 2, 6, 2, 2], g, -.1, .4, .006); line(T, hn, (st+4)*bar, b, midi('D3'), [3, 2, 0, -2, -5 if st == 32 else 1], [4, 2, 4, 2, 4], g, -.1, .4, .006)
        line(T, hn, st*bar, b, midi('D2'), ASH, [4, 2, 6, 2, 2], g*.8, .1, .3, .006); line(T, hn, (st+4)*bar, b, midi('D2'), [3, 2, 0, -2, -5], [4, 2, 4, 2, 4], g*.8, .1, .3, .006)
    for i in (8, 12, 28, 36): pad(T, choir, i*bar, 3.6*bar, ['D4','A4'] if i != 12 else ['Eb4','Bb4'], .07, .7, vow='ah', a=.5, r=.8)
    for i in (24, 26): T.add(bowed(hz('D4' if i == 24 else 'Eb4'), 2.4, r, 2, 1.5), i*bar, .07, .3*(25-i), .8); line(T, lambda f, d: chime(f, 3, r), (i+1)*bar, b, midi('D4'), [3, 0], [1, 2], .08, .3, .8)
    for i in range(0, 40, 8): T.add(boom(r, 110, 36, 2.5, .6), i*bar, .3, 0, .4); T.add(clank(r, 170, 2.5, 1), i*bar, .12, .2, .6)
    for i in (7, 15, 31): T.add(bowed(hz('A3'), 1.6, r, .3, 2)[:secs(1.9)], (i)*bar, .08, 0, .5)
    return T.master(1.8, .5, 3800, .9, .0004, drive=1.1, air=9500, low=34, lufs=-16.5)

def boss():
    e = 60/138/1; bar = 7*e/1.; e = e/1.; T = Track(32*bar, 83); r = T.rng; s = e/2
    T.layer(T.cloud([(hz('D1'), 1, .2), (hz('D2'), .6, .2), (hz('Eb2'), .3, .4), (hz('Ab2'), .15, .4)]), .06, .3)
    T.layer(T.noise(200, 900, .5), .014*T.lfo(8), .4)
    K = [taiko(r, 48, 1.1, 1.2) for _ in range(3)]; L = [taiko(r, 84, .7, 1) for _ in range(3)]; A = [clank(r, f, 1.6, .9, 18) for f in (330, 450, 390)]; S = [snarl(r, .34) for _ in range(3)]; Hh = [hat(r, .06, 3500, 9000) for _ in range(3)]
    p = lambda a, t, g, pn, sd=.25: T.add(a[r.integers(3)], t+r.normal(0, .004), g*r.uniform(.88, 1.06), pn, sd)
    R = ['D','D','Eb','D','D','F','Eb','C#']
    for i in range(32):
        t = i*bar; sec = i//8; q = i % 8; calm = sec == 2 and q < 5; rt = R[q]
        for k in ([0] if calm else [0, 4, 7, 10]): p(K, t+k*s, .36 if k == 0 else .27, 0, .3)     # 2+2+3 limp
        if not calm:
            for k in (2, 3, 6, 9, 12, 13): p(L, t+k*s, .13 if k % 2 else .17, -.3 if k % 2 else .3)
            p(S, t+4*s, .17, .05); p(S, t+11*s, .2, .05); p(A, t+(8 if i % 2 else 0)*s, .13, .5, .6)
            if sec in (1, 3):
                for k in range(14): p(Hh, t+k*s, .045 if k % 4 == 0 else .025, .4, .15)
            f = hz(rt+'2'); [T.add(bassnote(f if k != 11 else f*2**(1/12), 1.7*s if k < 10 else 2.5*s, r, 1.2, 3), t+k*s, .16, 0, .1) for k in (0, 2, 4, 6, 7, 10, 11)]
        else: T.add(bassnote(hz(rt+'2')/1., 2.4, r, .8, 2.5), t, .2, 0, .4)
        if sec in (1, 3) or (sec == 0 and q >= 4):
            m = midi(rt+'3')
            for k in range(7): T.add(cello(hz(m+[0, 1, 0, 7, 6, 3, 1][k]), s*1.5, r, .015, .08, 1.5, 0), t+2*k*s, .11, .35, .25); T.add(cello(hz(m-12+[0, 1, 0, 7, 6, 3, 1][k]), s*1.5, r, .015, .08, 1.4, 0), t+2*k*s, .1, -.35, .25)
    br = lambda o: (lambda f, d: brass(f*o, d*.95, r, .08, .35, 2.2, 1.1))
    for st in (8, 24):
        for o, g in [(1, .15), (.5, .15)]: line(T, br(o), st*bar, bar, midi('D3'), ASH, [1, .5714, 1.4286, 1, 0.9], g, -.1, .45, .006); line(T, br(o), (st+4)*bar+bar*.9, bar, midi('D3'), [8, 7, 6, 3, 1], [.5714, .4286, 1, .5, .6], g, .1, .45, .006)
        for j, c in enumerate([['D4','A4','D5'], ['Eb4','Bb4','D5'], ['D4','F4','A4'], ['C#4','Ab4','E5']]): pad(T, choir, (st+2*j)*bar, 2*bar-.4, c, .13, .7, vow='ah', a=.35, r=.7)
    for j, c in enumerate([['D3','A3'], ['Eb3','A3']]): pad(T, choir, (16+2.5*j)*bar, 2.3*bar, c, .13, 1., vow='oo', a=1.2, r=1.5)
    line(T, lambda f, d: chime(f, 5, r), 16*bar+.0, bar, midi('D4'), ASH, [.7, .5, 1.3, 1, 1.4], .12, .2, .9, .01)
    for i in (0, 4, 8, 16, 21, 24, 28): T.add(boom(r, 90, 30, 3.5, .5), i*bar, .32, 0, .5); T.add(clank(r, 95, 3.5, .9, 22), i*bar, .14, -.2, .8)
    for i, n in [(2, 'Ab3'), (6, 'Eb4'), (18, 'A3'), (20, 'Eb4'), (31, 'C#4')]: T.add(bowed(hz(n), 2.2, r, 1.2, 2), i*bar, .08, .4 if i % 4 else -.4, .7)
    return T.master(2.8, .6, 3400, 1.4, .0006, drive=1.4, air=9000, low=30, lufs=-16.5)

def worldmap():
    b = 60/88; bar = 4*b; T = Track(48*bar, 97); r = T.rng
    T.layer(T.drone(hz('D2'), 7, 1.3, .12), .035*T.lfo(3, .5, 1), .4); T.layer(T.noise(300, 1400, .6), .009*T.lfo(5)*T.lfo(8, .3, 1), .3)
    C = [['D2','A2','D3','E3','A3'], ['Bb1','F2','D3','F3','A3'], ['F2','C3','F3','A3','C4'], ['C2','G2','D3','E3','G3'], ['G1','D2','Bb2','D3','A3'], ['D2','A2','D3','F3','A3'], ['Eb2','Bb2','D3','G3','Bb3'], ['A1','E2','B2','D3','E3']]
    for i in range(48):
        c = C[(i//2) % 8]; t = i*bar; sec = i//8; 
        pt = [2, 3, 4, 3, 2, 4, 3, 4] if i % 2 == 0 else [2, 4, 3, 2, 3, 4, 2, 3]
        for k in range(8):
            if sec == 0 and k % 2: continue
            if sec == 3 and k % 4: continue
            T.add(pluck(hz(c[pt[k]])*(2 if sec in (2, 4) and k in (2, 5) else 1), 2.2, r, .4, .6), t+k*b/2+r.normal(0, .008), .1*(1.25 if k == 0 else .8), -.3 if k % 2 else .3, .35)
        if sec: 
            for k, g in [(0, .15), (1.5, .08), (2.5, .1)]: T.add(taiko(r, 66, .8, .35), t+k*b, g, 0, .35)
            for k in range(4): T.add(hat(r, .06, 2200, 6500), t+(k+.5)*b, .018, .4, .3)
            T.add(bassnote(hz(c[0]) if hz(c[0]) > 45 else hz(c[0])*2, b*2.5, r, .3, 1.2), t, .12, 0, .15)
        if i % 2 == 0: pad(T, strings, t, 2*bar-.5, c[1:4] if sec < 2 else c[2:], .05+.022*(sec in (2, 4)), .6, a=2, r=2.5, bright=.8)
    ce = lambda f, d: cello(f, d, r, .3, .8, 1.3, .006)
    line(T, ce, 8*bar, b, midi('D3'), ASH+ANS, [4, 2, 6, 4, 8, 3, 3, 2], .14, .1, .5); line(T, ce, 16*bar, b, midi('D3'), [0, 7, 8, 7, 5, 3, 0, 2, 3, 7], [4, 2, 2, 4, 4, 4, 4, 2, 2, 4], .15, .1, .5)
    line(T, ce, 32*bar, b, midi('D3'), [12, 10, 7, 8, 7, 3, 5, 2], [4, 2, 6, 4, 4, 4, 4, 4], .15, .1, .5); line(T, ce, 32*bar, b, midi('D3'), [3, 2, 0, 0, -2, -4, -4, -5], [4, 2, 6, 4, 4, 4, 4, 4], .1, -.2, .5)
    pf = lambda f, d: piano(f, 5, r, .4, .8)
    line(T, pf, 25*bar, b, midi('D4'), ASH, [2, 1, 3, 2, 8], .15, .2, .6); line(T, pf, 29*bar, b, midi('D4'), ANS, [2, 2, 8], .13, .2, .6); line(T, pf, 41*bar, b, midi('D5'), ASH, [2, 1, 3, 2, 6], .1, .2, .7)
    line(T, lambda f, d: reed(f, d, r, .4), 20*bar, b, midi('D4'), [7, 5, 3, 2, 0], [4, 3, 1, 4, 4], .045, -.5, .9)
    for t, n, p in [(3, 'D5', .6), (13, 'A4', -.6), (24, 'E5', .6), (30, 'D5', -.6), (43, 'A4', .5)]: T.add(bowed(hz(n), 6, r, 4, .8), t*bar, .03, p, .9)
    for i in range(0, 48, 8): T.add(boom(r, 70, 36, 3, .15), i*bar, .16, 0, .5)
    return T.master(3.4, .7, 3800, 1.2, .0009, air=9000)

def mall():
    """the Weltkauf: a bossa for buying in, F major, from a tape that has been running since 1 March 2071. Twice in each round the tape drags; the vibraphone plays the ASH motif
    as if it were a pretty tune (ASHMAJ), and the second time round one hears what it really is. All of it comes from a ceiling loudspeaker into nine hundred metres of hall."""
    b = 60/92; bar = 4*b; T = Track(40*bar, 2071); r = T.rng
    V = {'F': [5, 9, 12, 16], 'D7': [2, 6, 12, 15], 'Gm': [-5, 10, 14, 17], 'C7': [0, 10, 14, 16], 'Am': [-3, 7, 12, 16], 'Dm': [2, 9, 12, 17], 'Bb': [-2, 9, 14, 17], 'Bbm': [-2, 8, 13, 17], 'Ab': [-4, 7, 12, 15], 'Db': [1, 8, 12, 17]}      # (root, three voices) above C3
    A = ['F', 'F', 'D7', 'D7', 'Gm', 'C7', 'F', 'C7']; B = ['Bb', 'Bbm', 'Am', 'Ab', 'Gm', 'C7', 'Am', 'D7']; C = ['Bb', 'Bbm', 'Am', 'Dm', 'Db', 'C7', 'F', 'F']
    form = A+A+B+A+C; org = lambda f, d: (osc(f, [1, .5, .22, .0, .1], secs(d+.1))*(1+.12*np.sin(TAU*6.1*tt(secs(d+.1)))))*adsr(secs(d+.1), .02, .1, .8, .08)*.5
    for i, c in enumerate(form):
        v = V[c]; t = i*bar; root = 48+v[0]; lo = root-12 if root > 45 else root
        for q, n, d in ((0, lo, 1.4), (1.5, lo+7, .5), (2, lo+7, 1.4), (3.5, lo, .5)): T.add(bassnote(hz(n), d*b, r, .25, 1.05), t+q*b, .15, 0, .12)
        for q in ((0, 1.5, 3) if i % 2 == 0 else (.5, 2, 3.5)):
            for j, n in enumerate(v[1:]): T.add(pluck(hz(48+n), .7, r, .32, .85, .3), t+q*b+j*.006+r.normal(0, .004), .075, .4, .3)
        for q in range(8): T.add(hat(r, .045, 3000, 7500), t+q*b/2, .020 if q % 2 else .012, -.45, .2)
        for q in ((0, 1.5, 3) if i % 2 == 0 else (1, 2.5)): T.add(tick(r, 1500, .05, 700), t+q*b, .030, -.2, .3)       # a rim click: clave
        if i >= 8: pad(T, strings, t, bar-.05, [60+n for n in v[1:]], .050 if i < 32 else .07, .6, a=.5, r=.8, bright=.6)
        if 16 <= i < 24 or i >= 32: [T.add(org(hz(60+n), .28), t+q*b, .022, .15, .3) for n in v[1:] for q in (0, 1.5, 2.5)]
    vib = lambda f, d: (mbox(f, max(2.2, d*1.6), r)*(1+.28*np.sin(TAU*5.4*tt(secs(max(2.2, d*1.6))))))
    F4 = midi('F4'); m1, r1 = [0, 7, 9, 4, 2, None, 2, 4, 7, 5, None], [1.5, 2.5, 3, 1, 4, 4, 1.5, 1.5, 1, 6, 6]; m2, r2 = [0, 7, 9, 4, 2, None, 5, 7, 5, 4, 0, None], [1.5, 2.5, 3, 1, 4, 4, 1, 1, 2, 3, 5, 4]
    line(T, vib, 0, b, F4, m1, r1, .17, -.1, .5); line(T, vib, 8*bar, b, F4, m2, r2, .17, -.1, .5)
    fl = lambda f, d: osc(f*(1+.006*np.sin(TAU*5.1*tt(secs(d)))*np.clip(tt(secs(d))*3-.5, 0, 1)), [1, .28, .10, .03], secs(d))*adsr(secs(d), .07, r=.12)*.7+bp(r.standard_normal(secs(d)), 1500, 5000)*.03*adsr(secs(d), .05, r=.1)
    line(T, fl, 16*bar, b, F4, [9, 8, 7, 5, 4, 3, 2, None, 2, 4, 5, 7, 9, 12, None], [3, 1, 3, 1, 3, 1, 3, 1, 1.5, 1.5, 1, 3, 1, 4, 4], .11, .25, .6)
    line(T, vib, 24*bar, b, F4, [0, 7, 8, 3, 2, None, 2, 3, 7, 5, None], r1, .17, -.1, .5)                                    # the same tune, and now it is the other one
    line(T, fl, 32*bar, b, F4, [9, 8, 7, 9, 8, 7, 5, 4, 0, None], [3, 1, 4, 3, 1, 4, 4, 4, 6, 2], .11, .25, .6); line(T, vib, 36*bar, b, F4+12, [0, -5, -3, None], [1.5, 2.5, 4, 8], .1, -.4, .7)
    n = np.arange(T.N); d = np.zeros(T.N)                                                                                    # the tape drags, and hurries afterwards to catch up
    for at, dep, w in ((14.5*bar, .34, 1.5), (30*bar, .62, 2.6), (38.6*bar, .22, 1.0)): x = (T.t-at)/w; d -= dep*SR*.5*(np.tanh(x)-np.tanh((T.t-at-4*w)/(w*2)))
    for k in ('dry', 'snd'): setattr(T, k, np.stack([map_coordinates(c, [n+d], order=3, mode='grid-wrap') for c in getattr(T, k)]))
    return T.master(4.2, .95, 2600, 2.2, .0032, drive=1.3, hiss=-58, air=3600, low=150, lufs=-21)

def ending():
    b = .9; bar = 4*b; T = Track(40*bar, 101); r = T.rng
    T.layer(T.drone(hz('D2'), 7, 1.3, .12), .03*T.env([(0, .5), (70, 1.3), (110, 1), (138, .4)]), .4); T.layer(T.noise(300, 1500, .6), .007*T.lfo(5), .3)
    C = [['D2','A2','F#3','A3'], ['B1','F#2','D3','A3'], ['G1','D2','B2','A3'], ['A1','E2','D3','A3'], ['D2','A2','F#3','A3'], ['F#2','C#3','A3','E4'], ['G2','D3','B3','D4'], ['A1','E2','C#3','G3'],
         ['Bb1','F2','D3','A3'], ['F2','C3','A3','F4'], ['G1','D2','Bb2','F3'], ['A1','E2','C#3','E3'], ['D2','A2','F#3','D4'], ['B1','F#2','D3','F#3'], ['G1','D2','B2','G3'], ['A1','E2','C#3','A3'],
         ['D2','A2','F#3','A3'], ['G1','D2','B2','D3'], ['D2','A2','D3','E3'], ['D2','A2','D3','A3']]
    pf = lambda f, d: piano(f, max(4, d*1.6), r, .38, .5)
    for i, c in enumerate(C):
        t = i*2*bar; lv = np.interp(i, [0, 4, 8, 12, 15, 17, 19], [.3, .5, .8, 1, 1, .6, .25])
        for k, m in enumerate([0, 1, 2, 3, 2, 1, 2, 3]): T.add(pf(hz(c[m]), 3), t+k*b+r.normal(0, .015), .12*(1.2 if k == 0 else .75), -.2, .5)
        if i >= 3: pad(T, strings, t, 2*bar-.4, c[1:], .13*lv, .6, a=2, r=2.5, bright=.7+.4*lv); T.add(cello(hz(c[0]), 2*bar-.5, r, 1.2, 2, .8), t, .11*lv, 0, .3)
        if 11 <= i <= 16: pad(T, choir, t, 2*bar-.5, [midi(x)+12 for x in c[2:]], .1*lv, .9, vow='ah' if i > 12 else 'oo', a=2, r=2.5); T.add(boom(r, 80, 36, 3, .3), t, .16, 0, .5)
        if 8 <= i <= 15:
            for k, g in [(0, .13), (3, .07), (4, .1)]: T.add(taiko(r, 64, 1, .3), t+k*b, g, 0, .5)
    hi = lambda f, d: piano(f, max(4, d*2), r, .35, .5)
    line(T, hi, 2*bar, b, midi('D4'), ASHMAJ, [2, 1, 3, 2, 6], .17, .1, .6); line(T, hi, 6*bar, b, midi('D4'), [0, -1, -5], [3, 3, 6], .14, .1, .6)
    line(T, lambda f, d: reed(f, d, r, .5, .4), 10*bar, b, midi('D4'), [4, 7, 9, 11, 9, 7, 4], [2, 2, 3, 1, 4, 2, 8], .06, .4, .8)
    ce = lambda f, d: cello(f, d, r, .35, 1, 1.3, .006)
    line(T, ce, 16*bar, b, midi('D3'), ASH+[3, 2, -1], [4, 2, 6, 4, 6, 4, 2, 4], .17, .15, .5)
    for o, g, p in [(12, .15, .2), (0, .13, -.2)]: line(T, ce, 24*bar, b, midi('D3')+o, [0, 7, 9, 4, 2, 7, 9, 11, 12], [4, 2, 6, 2, 2, 4, 4, 4, 9], g, p, .55)
    line(T, hi, 33*bar, b, midi('D5'), ASHMAJ[:4], [2, 1, 3, 4], .1, .1, .7); line(T, hi, 36*bar, b, midi('D4'), [4, 0], [2, 7], .12, .1, .7)
    for t, n in [(8, 'A4'), (28, 'D5'), (60, 'E5'), (120, 'A4'), (136, 'D5')]: T.add(bowed(hz(n), 6, r, 4, .5), t, .022, .5, 1)
    for i, n in enumerate(['A3','D4','D4']): T.add(chime(hz(n), 8, r), 38*bar+i*2*b, .05, -.3, .9)
    # the clocks run again
    for k in range(20): T.add(tick(r, 1750 if k % 2 else 1960, .06, 480), 34*bar+k*b, .05*np.sin(np.pi*(k+1)/21), -.4, .4)
    return T.master(4., .75, 4000, 1.3, .0008, air=9500)

ALL = dict(mall=mall, menu=menu, eisenheim=eisenheim, wasteland=wasteland, settlement=settlement, dungeon_bunker=dungeon_bunker, dungeon_deep=dungeon_deep, combat=combat, boss=boss, worldmap=worldmap, ending=ending)
if __name__ == '__main__':
    for k in sys.argv[1:] or ALL: t = time.time(); save('music', k, ALL[k](), 4.5); print('   rendered in %.0fs' % (time.time()-t), flush=True)
