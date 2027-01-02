"""One-shot sound effects for Ashes of Tomorrow. usage: audio_sfx.py [id ...]"""
import sys, zlib
from audio_lib import *
def Z(d): return np.zeros(secs(d))
def put(y, x, t, g=1.):
    i = secs(t) if t else 0; m = min(len(x), len(y)-i)
    if m > 0: y[i:i+m] += x[:m]*g
    return y
def N(r, d): return r.standard_normal(secs(d))
def room(y, r, rt=.5, wet=.25, dark=3500, tail=None, slap=()):
    n = secs(rt*1.2); t = tt(n); h = sum(bp(r.standard_normal(n), lo, hi, 1)*10**(-3*t/(rt*m)) for lo, hi, m in [(60, 400, 1.1), (400, 1800, .9), (1800, 8000, .5)])
    h = lp(h, dark, 1); h /= np.sqrt((h**2).sum())
    for s, g in slap:
        if secs(s) < n: h[secs(s)] += g
    y = np.pad(y, (0, secs(tail if tail is not None else rt))); w = signal.fftconvolve(y, h)[:len(y)]; return fade(y+wet*w, .0005, .08)
def sweep(f0, f1, d, k=.05): t = tt(secs(d)); return np.sin(TAU*np.cumsum(f1+(f0-f1)*np.exp(-t/k))/SR)
def tone(f, d, amps=(1,), a=.004, r=.03): n = secs(d); return osc(f, amps, n)*adsr(n, a, r=r)
# -------- voices: glottal pulse source through moving formants
FV = [((730, 90), (1090, 110), (2440, 170)), ((530, 80), (1840, 120), (2480, 170)), ((400, 70), (1990, 120), (2550, 170)), ((570, 80), (840, 100), (2410, 170)), ((440, 70), (1020, 100), (2240, 170)), ((640, 90), (1190, 110), (2390, 170))]
def formant(x, F, sc=1.):
    return sum(reso(x, min(f*sc, 9000), f/b)*g for (f, b), g in zip(F, (1, .6, .3)))
def glottal(r, f, n, rough=.02, breath=.08, tilt=1.1):
    k = np.arange(1, 60); ff = f*(1+rough*smooth_rand(r, n, 70)+.01*smooth_rand(r, n, 6)); return osc(ff, k**-tilt, n)*(1+rough*6*smooth_rand(r, n, 45))+breath*r.standard_normal(n)
def morph(x, seq, sc=1.):
    """crossfade through formant sets; seq = [(pos 0..1, set)]"""
    n = len(x); u = np.linspace(0, 1, n); P = [p for p, _ in seq]; y = 0
    for i, (p, F) in enumerate(seq): y = y+formant(x, F, sc)*np.interp(u, P, np.eye(len(seq))[i])
    return y
def voice(r, f0, d, syl=4.5):
    """speech-like babble without words"""
    n = secs(d); m = max(2, int(d*syl)); t = np.linspace(0, m, n); f = f0*(1+.12*smooth_rand(r, n, 3)-.12*t/m)
    x = glottal(r, f, n, .015, .1); seq = [(p, FV[r.integers(6)]) for p in np.linspace(0, 1, m+1)]
    e = np.clip(np.sin(np.pi*(t % 1))**.6*r.uniform(.5, 1, m)[np.minimum(t.astype(int), m-1)], 0, 1); y = morph(x, seq)*e; y = y/(np.sqrt((y**2).mean())+1e-9)*.25
    for i in range(1, m):
        if r.random() < .6: put(y, bp(N(r, .07), 1800, 6000)*np.hanning(secs(.07)), i/m*d-.03, .1)
    return fade(y, .02, .06)
def bark(r, f=1.):
    y = Z(.75)
    for t0, g, q in [(0, 1, 1), (.36, .85, .94)]:
        d = .2; n = secs(d); u = np.linspace(0, 1, n); fr = f*q*(330+330*np.sin(np.pi*np.clip(u*1.3, 0, 1))**1.2); x = glottal(r, fr, n, .09, .5, .8)
        v = morph(x, [(0, ((420, 90), (950, 150), (2300, 300))), (.35, ((850, 130), (1500, 200), (2700, 350))), (1, ((450, 90), (900, 150), (2300, 300)))]); put(y, sat(nrm(v), 2.2)*adsr(n, .012, r=.12), t0, g)
        put(y, lp(N(r, .06), 900)*decay(secs(.06), .05), t0, .25)
    return y
def human(r, f0, seq, d, sc, arc, breath=.12, rough=.05):
    n = secs(d); u = np.linspace(0, 1, n); x = glottal(r, f0*np.interp(u, *arc), n, rough, breath, .95); return sat(nrm(morph(x, seq, sc)), 1.6)*adsr(n, .015, r=d*.55)
A_, E_, O_, U_ = FV[0], FV[1], FV[3], FV[5]
# -------- helpers
def step(r, kind):
    y = Z(.32); h = r.uniform(.9, 1.12)
    if kind == 'dirt':
        for t0, g in [(0, 1), (.085+r.uniform(0, .02), .7)]:
            put(y, lp(N(r, .1), 260)*decay(secs(.1), .08), t0, 1.6*g)
            for _ in range(26): put(y, bp(N(r, .012), 700, 4200*h, 1)*np.hanning(secs(.012)), t0+r.exponential(.028), g*r.uniform(.1, .5))
    if kind == 'concrete':
        for t0, g in [(0, 1), (.09+r.uniform(0, .015), .55)]:
            put(y, bp(N(r, .03), 900*h, 4500, 1)*decay(secs(.03), .022), t0, g*.8); put(y, sweep(190*h, 90, .07, .015)*decay(secs(.07), .06), t0, g*.8)
        put(y, bp(N(r, .13), 1500, 5000)*np.hanning(secs(.13)), .05, .12)
    if kind == 'metal':
        for t0, g in [(0, 1), (.095+r.uniform(0, .015), .5)]:
            put(y, clank(r, 175*h, .3, 1.1, 12), t0, g*.9); put(y, sweep(140, 75, .1, .02)*decay(secs(.1), .1), t0, g*.8); put(y, bp(N(r, .02), 1500, 6000)*decay(secs(.02), .015), t0, g*.35)
    if kind == 'wood':
        for t0, g in [(0, 1), (.09+r.uniform(0, .015), .6)]:
            put(y, modal([128*h, 211*h, 347*h, 562*h, 910], [1, .8, .5, .3, .15], [.12, .09, .06, .04, .03], .2, r, .001), t0, g); put(y, lp(N(r, .03), 2200)*decay(secs(.03), .025), t0, g*.5)
        if r.random() < .7: n = secs(.12); put(y, osc(380*h+90*smooth_rand(r, n, 20), np.arange(1, 9)**-1., n)*np.hanning(n), .12, .05)
    return room(y, r, .2, .12, tail=.05)
def gun(r, crack, body, f0, f1, d, tail, drive=2.5, bright=6000, act=True):
    y = Z(d+.1); y = put(y, hp(N(r, .03), 1500)*decay(secs(.03), .018), 0, crack); put(y, tv(N(r, d), lambda t, f: 1/(1+(f/(bright*np.exp(-t/.05)+350))**4)**.5)*decay(secs(d), d*.8), .001, body)
    put(y, sweep(f0, f1, d, .03)*decay(secs(d), d*.7), 0, 1.3); y = sat(y, drive)
    if act: put(y, clank(r, 1500, .07, .5, 8), .075, .12); put(y, clank(r, 1100, .08, .5, 8), .12, .1)
    return room(y, r, tail, .55, 2600, slap=[(.085, .25), (.19, .14)])
def whoosh(r, d, f0, f1, q=.9): n = secs(d); return tv(N(r, d), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(f0+(f1-f0)*np.sin(np.pi*np.clip(t/d, 0, 1))**2)))/q)**2))*np.sin(np.pi*np.linspace(0, 1, n))**2
def blip(f, d=.08, g=.3): return tone(f, d, [1, 0, g, 0, g*.4], .002, .03)
def latch(r, f=700, d=.18, g=1.): return clank(r, f, d, .8, 10)*g+np.pad(sweep(220, 110, .05, .01)*decay(secs(.05), .05), (0, max(0, secs(d)-secs(.05))))[:secs(d)]*.5*g
def creak(r, d, f=260, w=60):
    n = secs(d); fr = np.clip(f+w*smooth_rand(r, n, 4), 40, 3000); p = np.cumsum(fr/9)/SR; im = np.diff(np.floor(p*1.), prepend=0)*r.uniform(.5, 1, n); im = im+.02*r.standard_normal(n)*np.clip(smooth_rand(r, n, 9), 0, 1)
    return nrm(sum(reso(im, f*q, 18)*a for q, a in [(1, 1), (1.7, .8), (2.9, .6), (4.3, .4), (6.6, .2)]))*np.sin(np.pi*np.linspace(0, 1, n))**.5
def crunch(r, d=.12, lo=900, hi=5000, k=22):
    y = Z(d+.03)
    for _ in range(k): put(y, bp(N(r, .008), lo, hi, 1)*np.hanning(secs(.008)), r.uniform(0, d), r.uniform(.2, 1))
    return y
def creature(r, d, f, seq, arc, rough=.35, br=.5, sc=.75, sub=True):
    n = secs(d); u = np.linspace(0, 1, n); fr = f*np.interp(u, *arc); x = glottal(r, fr, n, rough*.35, br, .75)*(1+rough*np.sin(TAU*np.cumsum(fr*.5)/SR)) + (.7*glottal(r, fr*.507, n, .1, .1) if sub else 0)
    return sat(nrm(morph(x, seq, sc)), 2.4)
# -------- table
S = {}; LV = {}
def sfx(lv=-14):
    def d(f): S[f.__name__] = f; LV[f.__name__] = lv; return f
    return d
@sfx(-17)
def ui_click(r): return fade(put(put(Z(.09), tick(r, 1500, .05, 420), 0), tick(r, 1100, .04, 330), .028, .5))
@sfx(-25)
def ui_hover(r): return fade(tick(r, 2300, .035, 900))
@sfx(-19)
def ui_switch(r): return fade(put(put(Z(.16), latch(r, 950, .06, .5), 0), latch(r, 620, .1), .055))
@sfx(-19)
def ui_error(r): return lp(sat(put(put(Z(.36), tone(155, .13, 1/np.arange(1, 14)), 0), tone(116, .19, 1/np.arange(1, 14)), .15), 1.5), 2200)
@sfx(-19)
def ui_open(r): return room(put(put(put(Z(.38), whoosh(r, .28, 300, 1800), 0, 1.2), latch(r, 520, .15), .2, .7), blip(740, .06), .27, .12), r, .2, .15)
@sfx(-19)
def ui_close(r): return room(put(put(Z(.32), whoosh(r, .2, 1100, 350), 0, 1.), latch(r, 380, .18), .14, .9), r, .2, .15)
# Footsteps are no longer synthesised: they are recordings, prepared by tools/audio_steps.py (step_<surface><n>.ogg).
@sfx(-13)
def shot_pistol(r): return gun(r, 1.1, 1., 260, 75, .22, .7)
@sfx(-12)
def shot_rifle(r): return gun(r, 1.5, 1.2, 230, 60, .3, 1.1, 3.2, 8000)
@sfx(-12)
def shot_lever(r):
    """a revolver round out of a carbine, then the lever: down (ticks, the bolt comes back, the case rings away), up (the bolt shuts)"""
    y = np.pad(gun(r, 1.35, 1.1, 245, 68, .27, .95, 3.0, 7600, False), (0, secs(.35)))
    for i in range(5): put(y, tick(r, 1500+90*i, .02, 520), .315+.014*i, .10)
    put(y, latch(r, 820, .09), .385, .20); put(y, clank(r, 2600, .16, .5, 6), .50, .035); put(y, clank(r, 2900, .12, .5, 6), .58, .022)
    for i in range(4): put(y, tick(r, 1300-70*i, .02, 480), .545+.013*i, .09)
    return put(y, latch(r, 560, .13), .60, .26)
@sfx(-11.5)
def shot_shotgun(r): y = gun(r, .9, 1.7, 170, 42, .42, 1.1, 3.4, 5200, False); y = np.pad(y, (0, secs(.1))); put(y, latch(r, 620, .1), .62, .16); return put(y, latch(r, 480, .14), .78, .18)
@sfx(-14)
def shot_energy(r):
    d = .5; n = secs(d); t = tt(n); f = 180+1500*np.exp(-t/.06); y = osc(f*(1+.05*np.sin(TAU*63*t)), np.arange(1, 9)**-1.2, n)*decay(n, .5)+.5*np.sin(TAU*np.cumsum(f*1.51)/SR)*decay(n, .3)
    y += sum(put(Z(d), bp(N(r, .015), 1500, 7000)*decay(secs(.015), .012), x, .8) for x in r.exponential(.11, 14)); y = put(y, sweep(140, 48, .3, .05)*decay(secs(.3), .3), 0, .9); return room(lp(sat(y, 2), 7500), r, .8, .4, 3500)
@sfx(-11.5)
def shot_heavy(r):
    y = Z(.75)
    for i in range(6): put(y, gun(r, 1.2, 1.3, 180, 48, .16, .15, 3, 6000, False), i*.092, r.uniform(.85, 1))
    return room(y, r, 1.2, .4, 2400, slap=[(.11, .2)])
@sfx(-11)
def explosion(r):
    d = 2.2; y = tv(N(r, d), lambda t, f: 1/(1+(f/(5500*np.exp(-t/.12)+180))**3)**.5)*decay(secs(d), 1.9)*2; put(y, sweep(110, 26, d, .12)*decay(secs(d), 1.7), 0, 2.2); put(y, hp(N(r, .03), 1500)*decay(secs(.03), .02), 0, 1.2); y = sat(y, 2.6)
    for x in r.uniform(.35, 1.9, 24): put(y, clank(r, r.uniform(500, 2200), .12, 1, 6) if r.random() < .3 else crunch(r, .03, 500, 3000, 5), x, .13*(2.1-x))
    return room(y, r, 1.8, .4, 1800, .9)
@sfx(-17)
def swing(r): return whoosh(r, .32, 260, 1500)
@sfx(-14)
def hit_flesh(r): y = Z(.3); put(y, sweep(190, 62, .2, .02)*decay(secs(.2), .16), 0, 1.3); put(y, lp(N(r, .1), 900)*decay(secs(.1), .07), 0, 1.2); put(y, crunch(r, .06, 500, 2600, 14), .008, .6); return room(sat(y, 2), r, .2, .1)
@sfx(-14)
def hit_metal(r): return room(put(put(clank(r, 480, .7, .8, 18), sweep(210, 90, .1, .015)*decay(secs(.1), .1), 0, .8), hp(N(r, .015), 2500)*decay(secs(.015), .01), 0, .5), r, .5, .25)
@sfx(-18)
def miss(r):
    n = secs(.3); y = whoosh(r, .3, 500, 2600, .5); f = 2600*np.exp(-tt(n)/.25)+500; return room(y+.12*np.sin(TAU*np.cumsum(f*(1+.02*smooth_rand(r, n, 50)))/SR)*adsr(n, .03, r=.2), r, .4, .3)
@sfx(-17)
def reload(r):
    y = Z(1.05); put(y, latch(r, 820, .12), 0, .6); put(y, scrape(r, .22, 900), .1, .25); put(y, latch(r, 430, .16), .42, .9); put(y, latch(r, 1200, .06), .45, .3); put(y, scrape(r, .13, 1400), .68, .3); put(y, latch(r, 980, .14), .8, 1.); return room(y, r, .25, .12)
@sfx(-19)
def dry_fire(r): return room(put(put(Z(.14), latch(r, 1700, .06), 0), tick(r, 2600, .04, 800), .035, .5), r, .15, .1)
@sfx(-16)
def door_wood(r): y = Z(1.15); put(y, latch(r, 640, .1), 0, .5); put(y, creak(r, .75, 310, 90), .1, .45); put(y, modal([88, 143, 231, 390], [1, .8, .5, .3], [.25, .2, .12, .07], .35, r), .8, .9); put(y, lp(N(r, .06), 1500)*decay(secs(.06), .05), .8, .5); return room(y, r, .5, .25)
@sfx(-15)
def door_metal(r): y = Z(1.4); put(y, latch(r, 380, .2), 0, .7); put(y, creak(r, .8, 520, 150), .15, .3); put(y, scrape(r, .8, 300), .15, .3); put(y, clank(r, 120, 1., 1.3, 20), .95, 1.2); put(y, sweep(110, 50, .3, .04)*decay(secs(.3), .3), .95, .9); return room(y, r, 1.1, .35, 2800)
@sfx(-13)
def door_blast(r):
    d = 3.2; n = secs(d); y = Z(d+.6); put(y, clank(r, 90, 1.2, 1.2, 20), 0, .9); put(y, bp(N(r, .9), 1200, 7000)*adsr(secs(.9), .02, r=.8), .12, .35); e = adsr(secs(2.2), .3, r=.3); m = secs(2.2)
    put(y, (osc(43+9*np.clip(tt(m), 0, 1), np.arange(1, 30)**-.9, m)*.5+lp(r.standard_normal(m), 300)*.6*(1+.5*np.sign(np.sin(TAU*11*tt(m)))))*e, .7, .7); put(y, scrape(r, 2.1, 210), .7, .4); put(y, clank(r, 62, .8, 1.4, 24), 2.9, 1.5); put(y, sweep(95, 32, .8, .06)*decay(secs(.8), .8), 2.9, 1.6); return room(sat(y, 1.4), r, 2.2, .45, 2400, 1.3)
@sfx(-18)
def lock_open(r):
    y = Z(.6)
    for t in (0, .11, .19, .3): put(y, tick(r, 2400+t*2000, .04, 900), t, .5)
    return room(put(y, latch(r, 560, .2), .4, 1.2), r, .25, .15)
@sfx(-18)
def lock_fail(r): y = Z(.5); put(y, tick(r, 2300, .04, 900), 0, .5); put(y, scrape(r, .15, 1700), .06, .35); put(y, tick(r, 3300, .05, 1500), .22, .9); put(y, latch(r, 300, .14), .27, .6); return room(y, r, .2, .1)
@sfx(-18)
def pickup(r): y = Z(.32); put(y, whoosh(r, .2, 300, 1300), 0, .8); put(y, lp(N(r, .06), 700)*decay(secs(.06), .05), .12, 1.); put(y, latch(r, 1050, .1), .14, .35); return room(y, r, .15, .1)
@sfx(-18)
def coins(r):
    y = Z(.65)
    for t in np.cumsum(r.uniform(.02, .085, 9)): f = r.uniform(2300, 3700); put(y, modal([f, f*1.52, f*2.27], [1, .6, .3], [.13, .09, .05], .16, r, .0004), t, r.uniform(.4, 1))
    return room(lp(y, 8500), r, .2, .1)
@sfx(-18)
def heal(r):
    y = Z(1.3); put(y, bp(N(r, .28), 1400, 5500)*adsr(secs(.28), .01, r=.2), .05, .35); put(y, latch(r, 1300, .06), 0, .4)
    for i, m in enumerate(('D4', 'A4', 'D5')): put(y, tone(hz(m), .8, [1, .2, .08], .06, .6), .3+i*.1, .28)
    return room(y, r, .7, .35)
@sfx(-19)
def eat(r): 
    y = Z(1.05)
    for t in (0, .32, .62): put(y, crunch(r, .14, 700, 3800, 28), t, .8); put(y, formant(lp(N(r, .14), 1500), U_)*np.hanning(secs(.14)), t+.06, .3)
    return lp(put(y, sweep(260, 120, .1, .04)*np.hanning(secs(.1)), .92, .3), 5000)
@sfx(-19)
def drink(r):
    y = Z(1.2)
    for t in (.05, .38, .7): n = secs(.17); u = np.linspace(0, 1, n); put(y, np.sin(TAU*np.cumsum(240+420*u**2)/SR)*np.hanning(n), t, .7); put(y, bp(r.standard_normal(n), 350, 1500)*np.hanning(n), t, .35); put(y, drip(r, 520, .08), t+.13, .35)
    return put(y, formant(N(r, .22), A_)*np.hanning(secs(.22)), .97, .04)
@sfx(-17)
def geiger(r):
    y = Z(.9)
    for t in np.sort(np.concatenate([r.uniform(0, .85, 13), r.normal(.4, .08, 9)])): n = secs(.006); put(y, np.sin(TAU*2600*tt(n))*decay(n, .005)+.6*r.standard_normal(n)*decay(n, .002), max(0, t), r.uniform(.5, 1))
    return fade(y)
@sfx(-15)
def mutate(r):
    d = 2.3; n = secs(d); t = tt(n); y = creature(r, d, 70, [(0, O_), (.5, A_), (1, U_)], ([0, .5, 1], [1, 1.7, .7]), .5, .6, .7)*np.sin(np.pi*np.linspace(0, 1, n))**1.2*.5
    for q in (1, 1.06, 1.5, 1.59): y += .13*np.sin(TAU*np.cumsum(147*q*(1+.5*np.linspace(0, 1, n)**2)*(1+.01*np.sin(TAU*7*t)))/SR)*np.linspace(0, 1, n)**1.5*np.minimum(1, (d-t)/.1)
    for x in r.uniform(.3, 1.9, 26): put(y, drip(r, r.uniform(180, 600), .1) if r.random() < .5 else crunch(r, .04, 400, 2200, 8), x, .25)
    put(y, sweep(120, 38, .4, .05)*decay(secs(.4), .4), 1.88, 1.); return room(sat(y, 1.3), r, 1.4, .4, 2600)
@sfx(-15)
def level_up(r):
    y = Z(2.6); put(y, boom(r, 90, 45, 1.5, .4), 0, .6); put(y, clank(r, 240, 1.4, 1.2), 0, .25)
    for i, m in enumerate(('D4', 'A4', 'B4', 'F#5')): put(y, chime(hz(m), 2., r), .05+i*.17, .5); put(y, brass(hz(m)/2, 1.3-i*.12, r, .15, .7, 1.2, .7), .05+i*.17, .22)
    return room(y, r, 1.6, .35)
@sfx(-17)
def quest_update(r):
    y = Z(1.8)
    for i, (m, x) in enumerate([('D4', 0), ('A4', .2), ('Bb4', .34)]): put(y, piano(hz(m), 1.4, r, .3, .8), x, .6); put(y, chime(hz(m), 1.4, r), x, .2)
    for i in range(5): put(y, tick(r, 1700, .03, 600), i*.055, .22)
    return room(y, r, 1.1, .3)
@sfx(-17)
def radio_voice(r):
    d = 1.7; n = secs(d); t = tt(n); v = Z(d); put(v, voice(r, 128, .8, 5.5), .1, 1.); put(v, voice(r, 119, .6, 5.), .98, 1.); v = nrm(v)
    a = signal.hilbert(v); y = (a*np.exp(1j*TAU*(70+45*smooth_rand(r, n, 2))*t)).real*(.75+.25*np.sin(TAU*37*t)); s = bp(r.standard_normal(n), 400, 3400)*(.12+.12*np.clip(smooth_rand(r, n, 12), 0, 2)); y = bp(sat(y+s, 2.4), 380, 2900, 3)
    put(y, tick(r, 1500, .04, 700), 0, .5); put(y, bp(N(r, .12), 500, 3300)*decay(secs(.12), .16), d-.13, .6); return fade(y, .003, .02)
@sfx(-19)
def printer(r):
    y = Z(1.75)
    for l in range(3):
        t = l*.57
        for k in range(int(.42*78)):
            if r.random() < .85: put(y, bp(N(r, .007), 1300, 6000, 1)*decay(secs(.007), .006)+tone(810, .007, [1, .5]), t+k/78, r.uniform(.4, .8)*(.6+.4*np.sin(k*.9)))
        m = secs(.42); put(y, osc(190, 1/np.arange(1, 12), m)*adsr(m, .01, r=.02), t, .025); put(y, scrape(r, .1, 600), t+.44, .4); put(y, latch(r, 500, .06), t+.51, .4)
    return room(lp(y, 6500), r, .15, .1)
@sfx(-21)
def terminal_beep(r): return room(put(put(Z(.17), blip(988, .07), 0), blip(1319, .08), .08), r, .1, .08)
@sfx(-15)
def clock_stop(r):
    y = Z(3.2)
    for i, t in enumerate((0, .5, 1.0, 1.62)): put(y, tick(r, 1750 if i % 2 else 2000, .08, 480), t, 1.-.12*i)
    put(y, latch(r, 300, .3), 2.05, .9); put(y, modal([1180, 1811, 2703], [1, .5, .3], [.9, .6, .3], 1., r), 2.05, .12); put(y, chime(hz('D3')*.98, 2., r), 2.08, .9); return room(y, r, 2.4, .4, 2600, 1.4)
@sfx(-15)
def hurt_m(r): return room(human(r, 138, [(0, U_), (.3, A_), (1, O_)], .36, 1., ([0, .2, 1], [1.15, 1.35, .8])), r, .25, .1)
@sfx(-15)
def hurt_f(r): return room(human(r, 262, [(0, U_), (.3, A_), (1, E_)], .32, 1.17, ([0, .2, 1], [1.1, 1.4, .85])), r, .25, .1)
def dying(r, f, sc):
    y = Z(1.5); put(y, human(r, f, [(0, A_), (.4, A_), (1, O_)], .95, sc, ([0, .12, .5, 1], [1.2, 1.5, 1.05, .6]), .2, .1), 0, 1.); n = secs(.55); put(y, nrm(formant(r.standard_normal(n), U_, sc)*np.hanning(n)), .85, .16); put(y, lp(N(r, .2), 220)*decay(secs(.2), .16), 1.18, 1.8); return room(y, r, .5, .18)
@sfx(-15)
def death_m(r): return dying(r, 128, 1.)
@sfx(-15)
def death_f(r): return dying(r, 245, 1.17)
@sfx(-15)
def creature_growl(r): d = 1.1; return room(creature(r, d, 62, [(0, U_), (.5, A_), (1, O_)], ([0, .4, 1], [.85, 1.3, .8]))*adsr(secs(d), .2, r=.5), r, .5, .2)
@sfx(-15)
def creature_die(r): d = 1.2; y = creature(r, d, 150, [(0, A_), (.3, E_), (1, O_)], ([0, .15, .5, 1], [1.4, 1.9, 1., .35]), .5, .6, .85)*adsr(secs(d), .02, r=.8); y = np.pad(y, (0, secs(.3))); put(y, lp(N(r, .25), 300)*decay(secs(.25), .2), 1.05, 1.8); return room(y, r, .5, .2)
@sfx(-18)
def beetle_click(r):
    y = Z(.6)
    for t in np.concatenate([np.arange(9)*.026, .33+np.arange(7)*.03]): put(y, modal([1450, 2380, 3900], [1, .7, .35], [.018, .013, .008], .025, r, .0003), t+r.uniform(0, .004), r.uniform(.6, 1))
    n = secs(.5); return room(y+.12*tv(r.standard_normal(n+secs(.1))[:len(y)], lambda t, f: np.exp(-((f-2900)/900)**2))*np.clip(np.sin(TAU*31*tt(len(y))), 0, 1)*np.hanning(len(y)), r, .2, .15)
@sfx(-16)
def hollow_moan(r):
    d = 2.6; n = secs(d); e = np.sin(np.pi*np.linspace(0, 1, n))**1.3; y = 0
    for f, g in [(98, 1.), (103.5, .7), (147, .35)]: y = y+g*human(r, f, [(0, FV[4]), (.45, O_), (.7, U_), (1, FV[4])], d, .88, ([0, .4, 1], [.9, 1.12, .78]), .35, .07)
    return room(y*e, r, 2., .6, 2200, 1.2)
@sfx(-19)
def robot_beep(r):
    y = Z(.55)
    for f, t, d in [(1046, 0, .06), (784, .08, .06), (1480, .16, .05), (1175, .26, .18)]: n = secs(d); put(y, osc(f*(1+.015*np.sin(TAU*60*tt(n))), [1, 0, .33, 0, .2], n)*adsr(n, .002, r=.015), t, .6)
    return room(lp(sat(y, 1.5), 5500), r, .15, .12)
@sfx(-18)
def robot_servo(r):
    d = .75; n = secs(d); u = np.linspace(0, 1, n); f = 170+330*np.interp(u, [0, .2, .75, 1], [0, 1, 1.15, .1]); y = osc(f, np.array([1, .3, .7, .2, .5, .1, .3, .1, .2]), n)*.5+osc(f*3.02, [1, .4, .2], n)*.3; y = lp(y, 3800)*adsr(n, .03, r=.08)*(1+.15*np.sin(TAU*np.cumsum(f/6)/SR)); y += bp(r.standard_normal(n), 1500, 5000)*.05*adsr(n, .03, r=.1)
    y = np.pad(y, (0, secs(.15))); put(y, latch(r, 420, .12), d-.03, .6); return room(put(y, latch(r, 700, .06), 0, .4), r, .2, .1)
@sfx(-18)
def dog_bark(r): return room(bark(r), r, .5, .2)
@sfx(-16)
def alarm(r): n = secs(2.4); t = tt(n); f = 430+230*np.abs(signal.sawtooth(TAU*t/1.2+.001, .72)*.5+.5); y = osc(f, np.arange(1, 14)**-.9, n); return room(bp(sat(y, 2), 300, 3200)*adsr(n, .05, r=.12), r, 1.6, .4, 2500)
@sfx(-17)
def spark(r):
    y = Z(.55)
    for t0, d in [(0, .11), (.17, .06), (.27, .16)]: n = secs(d); put(y, bp(r.standard_normal(n), 1200, 8500)*(np.clip(signal.sawtooth(TAU*100*tt(n)), 0, 1)**.5)*decay(n, d*2)+.3*osc(100, np.ones(30)*.1, n), t0, 1.)
    for t in r.uniform(0, .5, 22): put(y, bp(N(r, .004), 2500, 9000, 1), t, .5)
    return fade(sat(y, 1.5))
@sfx(-16)
def water_splash(r):
    d = .8; y = tv(N(r, d), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(2600*np.exp(-t/.25)+500)))/1.3)**2))*decay(secs(d), .75)*np.minimum(1, tt(secs(d))/.015); put(y, lp(N(r, .15), 300)*decay(secs(.15), .12), 0, 1.2)
    for t in r.exponential(.2, 34)+.05: put(y, drip(r, r.uniform(450, 1900), r.uniform(.04, .1)), min(t, .7), r.uniform(.05, .28))
    return room(y, r, .3, .15)
@sfx(-19)
def turn_start(r): y = Z(.55); put(y, taiko(r, 95, .4, .7), 0, .7); put(y, latch(r, 760, .1), .0, .3); put(y, blip(hz('D5'), .12, .15), .07, .25); put(y, blip(hz('A5'), .16, .15), .16, .2); return room(y, r, .35, .2)
@sfx(-13)
def combat_start(r):
    y = Z(1.9); put(y, whoosh(r, .4, 200, 1500), 0, .5); put(y, boom(r, 120, 36, 1.4, .6), .36, 1.1); put(y, clank(r, 150, 1.4, 1., 20), .36, .5)
    for m in ('D2', 'D3', 'Ab3', 'Eb4'): put(y, brass(hz(m), 1., r, .04, .5, 2.2), .36, .28)
    return room(y, r, 1.6, .35, 3000)
@sfx(-13)
def crit(r): y = Z(.75); put(y, sweep(240, 45, .5, .03)*decay(secs(.5), .45), 0, 1.4); put(y, crunch(r, .1, 500, 3500, 26), 0, .9); put(y, lp(N(r, .12), 1300)*decay(secs(.12), .1), 0, 1.2); y = sat(y, 2.4); put(y, clank(r, 620, .6, .7, 14), .01, .35); return room(y, r, .9, .35)
@sfx(-17)
def footlocker(r): y = Z(1.); put(y, latch(r, 880, .1), 0, .7); put(y, latch(r, 820, .1), .13, .7); put(y, creak(r, .45, 640, 160), .28, .25); put(y, clank(r, 190, .4, 1.4, 14), .72, .7); return room(y, r, .3, .2)
@sfx(-19)
def save(r):
    y = Z(1.05); m = secs(.5); put(y, latch(r, 520, .12), 0, .7); put(y, osc(118+30*np.minimum(1, tt(m)/.15), 1/np.arange(1, 10), m)*adsr(m, .08, r=.12), .08, .1)
    for i in range(6): put(y, latch(r, 1100, .03), .12+i*.062, .22*r.uniform(.6, 1))
    put(y, blip(hz('A4'), .1, .1), .66, .3); put(y, blip(hz('D5'), .2, .1), .77, .3); return room(y, r, .3, .15)
# -------- wolves and deer (A40)
@sfx(-19)
def wolf_howl(r):
    """one long level howl: quick rise, long hold with a slow sag, soft fall; a second, lower voice joins late"""
    def one(f0, d, seed_shift):
        n = secs(d); u = np.linspace(0, 1, n); f = f0*np.interp(u, [0, .1, .22, .7, .9, 1], [.6, .93, 1., .975, .9, .7])*(1+.003*smooth_rand(r, n, 4))
        x = glottal(r, f, n, .01, .035, 1.7); y = nrm(morph(x, [(0, U_), (.25, O_), (.8, O_), (1, U_)], .85))
        return y*np.interp(u, [0, .08, .25, .75, 1], [0, .5, 1, .8, 0])
    y = Z(4.4); put(y, one(392, 3.2, 0), 0, 1.); put(y, one(311, 2.7, 1), 1.4, .55)
    return room(lp(y, 3200), r, 2.4, .5, 2400)
@sfx(-20)
def wolf_growl(r): d = .95; return room(creature(r, d, 78, [(0, U_), (.45, O_), (1, U_)], ([0, .5, 1], [.92, 1.12, .86]), .7, .35, .7)*adsr(secs(d), .12, r=.4), r, .4, .15)
@sfx(-17)
def wolf_yelp(r): d = .3; return room(creature(r, d, 610, [(0, E_), (.4, A_), (1, E_)], ([0, .2, 1], [1.15, 1.5, .7]), .12, .3, 1., False)*adsr(secs(d), .008, r=.2), r, .4, .2)
@sfx(-19)
def deer_bleat(r):
    d = .5; n = secs(d); u = np.linspace(0, 1, n); f = 430*np.interp(u, [0, .2, 1], [.95, 1.1, .82])*(1+.03*np.sin(TAU*24*u*d))
    x = glottal(r, f, n, .05, .22, 1.); y = nrm(morph(x, [(0, E_), (.5, A_), (1, E_)], 1.25)); return room(sat(y, 1.5)*adsr(n, .02, r=.28), r, .35, .15)
# -------- the drains (scripts/world/ext/sewer.gd)
def _plop(r, f, wet):
    y = Z(.9); put(y, drip(r, f, r.uniform(.05, .09)), .0, 1.); put(y, drip(r, f*1.55, .03), .055, .35); put(y, bp(N(r, .03), 1800, 5200, 1), 0, .12); return room(y, r, 1.7, wet, 3600)
@sfx(-24)
def drip1(r): return _plop(r, 980, .55)
@sfx(-24)
def drip2(r): return _plop(r, 720, .6)
@sfx(-25)
def drip3(r): return _plop(r, 1340, .5)
@sfx(-22)
def water_swirl(r):
    """something long turns over under the surface: a slow swell, a few bubbles, no splash"""
    d = 2.1; n = secs(d); u = np.linspace(0, 1, n); y = tv(N(r, d), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(260+240*np.sin(np.pi*np.minimum(1, t/1.7)))))/1.1)**2))*np.sin(np.pi*u)**1.6
    for t in np.sort(r.uniform(.35, 1.5, 16)): put(y, drip(r, r.uniform(180, 520), r.uniform(.05, .12)), t, r.uniform(.05, .22))
    return room(y, r, 1.5, .4, 1800)
@sfx(-21)
def pipe_groan(r):
    """old iron taking up a load somewhere else in the vaults"""
    d = 3.2; n = secs(d); u = np.linspace(0, 1, n); f = 58*np.interp(u, [0, .3, .55, 1], [1., 1.22, .92, 1.05])*(1+.02*smooth_rand(r, n, 3)); x = sum(np.sin(TAU*np.cumsum(f*k)/SR+k)*a for k, a in ((1, 1.), (2.02, .5), (3.1, .4), (5.3, .22), (7.9, .12)))
    y = x*np.interp(u, [0, .15, .5, .7, 1], [0, .8, .5, .9, 0])*(.6+.4*smooth_rand(r, n, 9)); put(y, clank(r, 130, 1.4, 1.5, 12), 1.1, .5); return room(sat(y, 1.6), r, 2.6, .55, 1400)
@sfx(-14)
def sluice(r):
    """a wheel that has not been turned for years, a gate coming up, and then the water going"""
    y = Z(4.6)
    for i in range(5): put(y, creak(r, .5, 300+i*22, 90), .05+i*.42, .4); put(y, latch(r, 520, .08), .42+i*.42, .5)
    put(y, clank(r, 110, 1.4, 1.6, 16), 2.15, .9); n = secs(2.9); u = np.linspace(0, 1, n)
    put(y, tv(N(r, 2.9), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(420+900*np.minimum(1, t/1.2))))/1.5)**2))*np.interp(u, [0, .25, .7, 1], [0, 1, .8, 0]), 1.7, 1.); return room(y, r, 1.8, .35, 2600)
# -------- the Sage Zoo (scripts/world/ext/zoo.gd)
@sfx(-16)
def zoo_bell(r):
    """the feeding bell: cast iron, cracked, struck four times by hand"""
    y = Z(6.2); f = 356.
    for i, t in enumerate((.02, .95, 1.9, 2.9)): put(y, modal([f*.5, f, f*1.19, f*1.51, f*2.01, f*2.74, f*3.02, f*4.1], [.35, 1., .55, .4, .5, .3, .2, .12], [2.9, 2.3, 1.9, 1.5, 1.1, .7, .5, .3], 3., r, .0008), t, r.uniform(.8, 1.)); put(y, tick(r, 2600, .04, 700), t, .35)
    return room(lp(y, 6800), r, 2.2, .35, 3000)
@sfx(-16)
def hm_bell(r):
    """the fifth bell of Signal Box North: a brass cup, struck by a small hammer seven times, a breath, and seven times again"""
    y = Z(6.6); f = 1180.
    for i in range(14):
        t = .05 + i*.235 + (1.05 if i > 6 else 0) + r.uniform(-.012, .012); put(y, modal([f, f*2.02, f*2.76, f*4.1, f*5.43], [1., .5, .42, .2, .12], [1.5, .9, .6, .3, .18], 1.7, r, .0006), t, r.uniform(.78, 1.)*(1.25 if i in (6, 13) else 1)); put(y, tick(r, 3900, .02, 900), t, .25); put(y, tick(r, 700, .03, 300), t+.05, .12)
    return room(lp(y, 9000), r, .9, .22, 3600)
@sfx(-15)
def bear_roar(r):
    """a big chest: a rising growl that opens into a roar and breaks off in a huff"""
    d = 2.3; y = Z(3.4); put(y, creature(r, d, 62, [(0, U_), (.22, O_), (.4, A_), (.75, A_), (1, U_)], ([0, .25, .45, .8, 1], [.8, 1.05, 1.42, 1.2, .7]), .75, .4, .8)*adsr(secs(d), .3, r=.5), 0, 1.)
    put(y, creature(r, d*.9, 41, [(0, U_), (.5, O_), (1, U_)], ([0, .5, 1], [.9, 1.2, .8]), .8, .3, .7)*adsr(secs(d*.9), .25, r=.5), .06, .7); put(y, lp(N(r, .35), 900)*np.hanning(secs(.35)), 2.45, .5); return room(sat(y, 1.5), r, 1.9, .3, 2200)
@sfx(-20)
def gate_slide(r):
    """an iron gate on two wheels: it starts, rolls along the rail over the joints, and knocks against the post"""
    y = Z(2.7); put(y, creak(r, .35, 420, 120), .02, .35); n = secs(1.9); u = np.linspace(0, 1, n); put(y, tv(N(r, 1.9), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(210+160*np.sin(np.pi*np.minimum(1, t/1.9)))))/1.2)**2))*np.sin(np.pi*u)**.5, .12, .8)
    for t in (.42, .8, 1.18, 1.56): put(y, clank(r, 260, .2, 1.3, 8), t, .25)
    put(y, clank(r, 170, .9, 1.4, 16), 2.02, .8); put(y, latch(r, 640, .1), 2.12, .5); return room(y, r, .7, .2, 2600)
# -------- Wrackhafen (scripts/world/ext/tide.gd)
@sfx(-17)
def tide_bell(r):
    """a ship's bell on a post by the jetty, far off over wet sand: single strokes, slow, with a little wind in them"""
    y = Z(9.5); f = 523.
    for i, t in enumerate((.02, 2.3, 4.6)): put(y, modal([f*.5, f, f*1.2, f*1.5, f*2., f*2.66, f*3.01, f*4.2], [.5, 1., .5, .28, .42, .16, .14, .06], [4.2, 3.4, 2.6, 2., 1.5, .9, .6, .35], 4.6, r, .0006), t, r.uniform(.86, 1.)); put(y, tick(r, 2100, .03, 600), t, .18)
    n = secs(9.5); put(y, lp(N(r, 9.5), 420)*(.5+.5*np.sin(TAU*.11*tt(n)+1))*.05, 0, 1.); return room(lp(y, 4200), r, 3.2, .45, 2200)
@sfx(-15)
def water_big(r):
    """a wave that takes one's feet away: a rush, a blow, and then everything from under water"""
    d = 4.2; n = secs(d); u = np.linspace(0, 1, n); y = tv(N(r, d), lambda t, f: np.exp(-((np.log2(np.maximum(f, 20)/(300+1700*np.exp(-((t-.75)/.42)**2))))/1.6)**2))*np.interp(u, [0, .12, .2, .32, .7, 1], [.05, .5, 1., .5, .22, 0]); put(y, sweep(120, 38, .7, .12)*decay(secs(.7), .5), .72, 1.3)
    for t in r.uniform(1.1, 3.4, 60): put(y, sweep(r.uniform(260, 420), r.uniform(520, 900), .07, .03)*np.hanning(secs(.07)), t, r.uniform(.03, .16))
    lo = lp(y, 520); k = np.interp(u, [0, .24, .34, .85, 1], [0, 0, 1, 1, .4]); return room(y*(1-k)+lo*1.5*k, r, 1.6, .3, 2400)
@sfx(-15)
def ship_horn(r):
    """the steam horn of a small ferry: two notes that do not quite agree, one long blast, and the echo from the other hulls"""
    d = 4.4; n = secs(d); t = tt(n); wob = 1+.0035*np.sin(TAU*4.6*t)+.02*(np.exp(-t/.12)-.6*np.clip(t-3.7, 0, 1)); y = Z(8.4); x = sum(np.sin(TAU*np.cumsum(f*wob*k)/SR+k)*a/k**.72 for f, a in ((146.8, 1.), (185.6, .8), (73.4, .55)) for k in range(1, 15))
    x = sat(nrm(x)*1.2, 1.6)*adsr(n, .16, r=.5)+bp(N(r, d), 500, 2600)*.05*adsr(n, .05, r=.4); put(y, lp(x, 2600), .02, 1.); put(y, lp(x, 900), .95, .16); put(y, lp(x, 600), 2.1, .09); return room(y, r, 3.4, .4, 1900)
@sfx(-20)
def hedge(r):
    """the hedge round Gruenwehr turning over at five in the morning: canes that creak slowly, a long dry rustle that comes round and goes"""
    d = 6.4; n = secs(d); u = np.linspace(0, 1, n); y = Z(d)
    leaf = bp(N(r, d), 1400, 7000)*(np.clip(lp(np.abs(N(r, d)), 7)*9, 0, 1.6)**2); y += leaf*np.interp(u, [0, .12, .4, .7, 1], [0, .5, 1, .6, 0])*.5
    y += bp(N(r, d), 180, 900)*np.interp(u, [0, .2, .5, 1], [0, .5, .9, 0])*.10
    for t, l, f in ((.3, 1.5, 96), (1.3, 1.9, 71), (2.6, 1.3, 118), (3.1, 2.1, 62), (4.5, 1.2, 84)): put(y, creak(r, l, f, f*.35), t, r.uniform(.35, .6))
    for t in np.sort(r.uniform(.6, 5.4, 26)): put(y, tick(r, r.uniform(700, 2200), .05, 300), t, r.uniform(.05, .22))
    return room(y, r, 1.2, .22, 3200)
# -------- small animals (scripts/world/ext/critters.gd)
CR_ = ((1250, 260), (1900, 380), (3100, 600)); CO_ = ((900, 240), (1500, 340), (2800, 600))
def _caw(r, f, d, g=1.):
    """one caw: a hoarse throat that opens and shuts, more rasp than tone"""
    n = secs(d); u = np.linspace(0, 1, n); fr = f*np.interp(u, [0, .18, .6, 1], [.82, 1.08, 1., .74]); x = glottal(r, fr, n, .11, .55, .62)*(1+.55*np.sin(TAU*np.cumsum(fr*.25)/SR))
    return sat(nrm(morph(x, [(0, CO_), (.25, CR_), (.7, CR_), (1, CO_)])), 2.1)*adsr(n, .018, r=d*.3)*g
@sfx(-20)
def crow_caw1(r):
    y = Z(1.5)
    for t, g in ((.02, .9), (.5, 1.), (.98, .75)): put(y, _caw(r, r.uniform(470, 500), r.uniform(.27, .33)), t, g)
    return room(y, r, 1.3, .22, 3000)
@sfx(-21)
def crow_caw2(r):
    y = Z(.8); put(y, _caw(r, 430, .46), .02, 1.); return room(y, r, 1.5, .26, 2800)
@sfx(-22)
def crow_alarm(r):
    """several at once, fast and short: something has come too near"""
    y = Z(1.9)
    for t in np.sort(r.uniform(0, 1.35, 9)): put(y, _caw(r, r.choice([455, 510, 560])*r.uniform(.97, 1.03), r.uniform(.16, .24)), t, r.uniform(.45, 1.))
    return room(y, r, 1.3, .24, 3000)
@sfx(-25)
def crow_croak(r):
    """low and to itself, out of a closed beak"""
    y = Z(.9); put(y, creature(r, .5, 105, [(0, CO_), (.5, CR_), (1, CO_)], ([0, .5, 1], [1, 1.1, .8]), .9, .3, .8, False)*adsr(secs(.5), .04, r=.2), .02, 1.); return room(y, r, .8, .2, 2400)
def _flaps(r, d, rate, n_birds, lo=180, hi=1500):
    y = Z(d+.3)
    for b in range(n_birds):
        t = r.uniform(0, .45); k = rate*r.uniform(.9, 1.12); g = r.uniform(.5, 1)
        while t < d:
            w = .6/k; put(y, bp(N(r, w), lo, hi*r.uniform(.8, 1.2), 1)*np.hanning(secs(w))**1.4, t, g*np.interp(t/d, [0, .12, .5, 1], [.7, 1., .5, .06])); put(y, tick(r, r.uniform(1700, 2600), .02, 700), t+w*.5, .05*g); t += 1/k
    return y
@sfx(-22)
def wings_flock(r): return room(lp(_flaps(r, 1.9, 8.5, 5), 1900), r, .7, .15, 2000)
@sfx(-25)
def wings_one(r): return room(lp(_flaps(r, .9, 8., 1), 1900), r, .5, .12, 2000)
@sfx(-23)
def wings_pigeon(r):
    """pigeons clap their wings over their backs when they leave the ground"""
    y = _flaps(r, 1.5, 10.5, 5, 260, 2400)
    for t in np.sort(r.uniform(0, .7, 12)): put(y, hp(N(r, .018), 900)*decay(secs(.018), .01), t, r.uniform(.4, .9))
    return room(lp(y, 3000), r, .7, .15, 2600)
@sfx(-19)
def pigeon_coo(r):
    """oo-ROO-coo, blown up in the throat"""
    y = Z(2.3)
    for t, d, f, g in ((.02, .32, 395, .6), (.42, .62, 440, 1.), (1.16, .4, 380, .8), (1.66, .36, 372, .6)):
        n = secs(d); u = np.linspace(0, 1, n); fr = f*(1+.07*np.sin(np.pi*u)+.012*smooth_rand(r, n, 20)); put(y, (osc(fr, [1, .22, .06], n)*(1+.35*np.sin(TAU*np.cumsum(np.full(n, 23.))/SR))+.12*bp(N(r, d), 300, 900, 1)[:n])*adsr(n, .05, r=d*.35), t, g)
    return room(lp(y, 1500), r, .6, .15, 1600)
def _mew(r, f, d, top=1.5):
    n = secs(d); u = np.linspace(0, 1, n); fr = f*np.interp(u, [0, .25, .6, 1], [1., top, top*.86, .8]); x = glottal(r, fr, n, .035, .22, .9)
    return sat(nrm(morph(x, [(0, ((1400, 400), (2600, 600), (4200, 900))), (.4, ((2100, 500), (3300, 700), (4800, 900))), (1, ((1300, 400), (2500, 600), (4000, 900)))])), 1.5)*adsr(n, .02, r=d*.4)
@sfx(-22)
def gull_cry1(r):
    y = Z(2.9); put(y, _mew(r, 700, .62, 1.7), .02, .9)
    for i in range(5): put(y, _mew(r, 830-i*16, .27, 1.45), .78+i*.37, 1.-.11*i)
    return room(y, r, 1.6, .25, 3600)
@sfx(-23)
def gull_cry2(r): y = Z(1.1); put(y, _mew(r, 640, .75, 1.75), .02, 1.); return room(y, r, 1.6, .28, 3600)
def _bok(r, f, d, up=1.25, rough=.05):
    """one cluck: short, out of the throat, the beak opens at the end"""
    n = secs(d); u = np.linspace(0, 1, n); x = glottal(r, f*np.interp(u, [0, .5, 1], [.9, up, .8]), n, rough, .3, .8)
    return sat(nrm(morph(x, [(0, ((620, 200), (1300, 300), (2700, 500))), (.5, ((1000, 260), (1900, 350), (3100, 600))), (1, ((560, 200), (1200, 300), (2500, 500)))])), 1.7)*adsr(n, .008, r=d*.5)
@sfx(-27)
def hen_cluck1(r):
    y = Z(2.3); t = .02
    for g in (.7, .6, .9, .7, 1.): put(y, _bok(r, r.uniform(300, 350), r.uniform(.07, .1)), t, g); t += r.uniform(.24, .5)
    return room(y, r, .4, .12, 3200)
@sfx(-27)
def hen_cluck2(r):
    """a long drawn question, then two short ones"""
    y = Z(1.9); put(y, _bok(r, 290, .5, 1.5, .03), .02, .8); put(y, _bok(r, 340, .09), .85, .9); put(y, _bok(r, 325, .08), 1.2, .7); return room(y, r, .4, .12, 3200)
@sfx(-23)
def hen_alarm(r):
    """somebody has walked through the flock: cackling, and wings beaten against the ground"""
    y = Z(2.); t = .01
    while t < 1.5: l = r.random() < .3; put(y, _bok(r, r.uniform(430, 560), .28 if l else r.uniform(.07, .11), 1.5 if l else 1.3, .09), t, r.uniform(.6, 1.)); t += .34 if l else r.uniform(.1, .17)
    return room(put(y, _flaps(r, .9, 11., 2, 250, 2400), 0, .5), r, .5, .14, 3000)
@sfx(-24)
def cat_meow(r):
    d = .85; n = secs(d); u = np.linspace(0, 1, n); x = glottal(r, 520*np.interp(u, [0, .2, .55, 1], [.85, 1.25, 1.2, .8]), n, .015, .08, .95)
    return room(nrm(morph(x, [(0, ((380, 120), (1100, 250), (2600, 400))), (.22, ((600, 150), (2500, 300), (3500, 500))), (.6, ((1050, 200), (1900, 300), (3100, 500))), (1, ((480, 150), (1000, 250), (2500, 400)))]))*adsr(n, .06, r=.3), r, .5, .14, 3400)
@sfx(-30)
def cat_purr(r):
    """breath in, breath out, the rattle a little lower on the way in"""
    d = 2.6; n = secs(d); t = tt(n); f = np.where((t % 1.3) < .65, 25., 28.)*(1+.05*smooth_rand(r, n, 4)); pu = np.clip(np.sin(TAU*np.cumsum(f)/SR), 0, 1)**4
    return fade(nrm(bp(r.standard_normal(n)*pu, 90, 700, 1)+.1*lp(bp(r.standard_normal(n)*pu, 700, 1800, 1), 1500))*(.55+.45*np.sin(TAU*t/1.3-.6)**2), .2, .4)
@sfx(-20)
def dog_woof(r):
    """one bark, not meant badly"""
    y = Z(.45); put(y, bark(r, .72)[:secs(.33)]*adsr(secs(.33), .002, r=.06), .01, 1.); return room(y, r, .5, .16, 3000)
@sfx(-24)
def fox_bark(r):
    """hoarse, three times, from far off in the night"""
    y = Z(2.2)
    for i, t in enumerate((.02, .55, 1.06)): d = .26; n = secs(d); u = np.linspace(0, 1, n); x = glottal(r, 640*np.interp(u, [0, .3, 1], [.8, 1.2, .75]), n, .16, .9, .7); put(y, sat(nrm(morph(x, [(0, ((700, 200), (1500, 300), (2900, 500))), (.4, ((1100, 250), (2000, 350), (3300, 600))), (1, ((600, 200), (1400, 300), (2700, 500)))])), 2.2)*adsr(n, .01, r=.15), t, 1.-.12*i)
    return room(y, r, 1.6, .3, 2600)
@sfx(-21)
def rat_squeak(r):
    y = Z(.7)
    for t in (.01, .11, .34, .42): d = r.uniform(.04, .08); put(y, osc(r.uniform(2900, 3600)*(1+.18*np.sin(np.pi*np.linspace(0, 1, secs(d)))), [1, .35, .12], secs(d))*np.hanning(secs(d)), t, r.uniform(.5, 1))
    return room(y, r, .5, .25, 5000)
@sfx(-24)
def bat_squeak(r):
    y = Z(.8)
    for t in np.cumsum(r.uniform(.05, .1, 7)): put(y, sweep(8200, 5200, .016, .005)*np.hanning(secs(.016)), t, r.uniform(.4, 1))
    return room(y, r, .7, .3, 7000)
@sfx(-26)
def fish_plop(r):
    y = Z(.5); put(y, sweep(260, 620, .07, .03)*decay(secs(.07), .05), .01, 1.); put(y, sweep(420, 880, .04, .02)*decay(secs(.04), .03), .1, .4); put(y, bp(N(r, .16), 500, 2600, 1)*decay(secs(.16), .07), .01, .35); return room(y, r, .6, .2, 3000)
def _roll(r, d, f0, rough, lumps):
    """thunder running along the clouds: low noise in lumps that overlap, darker the longer it goes on"""
    n = secs(d); u = np.linspace(0, 1, n); x = tv(N(r, d), lambda t, f: 1/(1+(np.maximum(f, 20)/(f0*(1-.72*np.minimum(1, t/d))+45))**3))
    e = np.zeros(n)
    for t, g, w in lumps: e += g*np.exp(-.5*((u*d-t)/w)**2)*(u*d < t)+g*np.exp(-np.maximum(0, u*d-t)/(w*3.2))*(u*d >= t)
    return x*e*(1-rough+rough*np.clip(1+smooth_rand(r, n, 11), 0, 3))*np.interp(u, [0, .7, 1], [1, .8, 0])
def _crack(r, d=.5):
    """the tearing sound right after a near flash"""
    n = secs(d); y = np.zeros(n); 
    for t in np.sort(r.exponential(.09, 26)).clip(0, d*.8): m = secs(.05); put(y, hp(r.standard_normal(m), 700)*decay(m, .03), t, r.uniform(.3, 1.))
    return y+hp(r.standard_normal(n), 1600)*decay(n, .22)*.5
@sfx(-10)
def thunder_near1(r):
    y = Z(6.8); put(y, _crack(r, .55), .02, 1.); put(y, boom(r, 88, 30, 2.6), .1, 1.2); put(y, _roll(r, 6.4, 900, .5, [(.15, 1., .1), (.9, .7, .3), (1.8, .8, .3), (3.1, .45, .5)]), .05, 1.1); return room(sat(y, 1.5), r, 2.4, .3, 2600)
@sfx(-10)
def thunder_near2(r):
    y = Z(6.2); put(y, _crack(r, .32), .02, .8); put(y, _crack(r, .5), .34, 1.); put(y, boom(r, 74, 27, 3.), .42, 1.3); put(y, _roll(r, 5.6, 760, .6, [(.45, 1., .12), (1.5, .75, .35), (2.9, .5, .5)]), .05, 1.1); return room(sat(y, 1.5), r, 2.6, .3, 2300)
@sfx(-17)
def thunder_far1(r): return room(_roll(r, 8.5, 210, .5, [(.9, .7, .5), (2.4, 1., .5), (4.3, .6, .8), (6., .3, .8)]), r, 3., .4, 700)
@sfx(-17)
def thunder_far2(r): return room(_roll(r, 7., 260, .6, [(.5, 1., .35), (1.9, .5, .5), (3.6, .7, .7)]), r, 3., .4, 800)
@sfx(-18)
def thunder_far3(r): return room(_roll(r, 9.5, 170, .4, [(1.6, .6, .9), (3.8, 1., .8), (6.4, .5, 1.)]), r, 3.4, .45, 600)
# -------- the drains under the towns (tools/maps/drains_*.py)
_FO = {'m': ((260, 60), (900, 200), (2200, 300)), 'u': ((330, 60), (760, 90), (2240, 170)), 'o': ((450, 75), (880, 95), (2380, 170)), 'a': ((680, 90), (1120, 110), (2440, 170))}
def _choir(r, tune, beat, who, last=False):
    """people who have sung the same thing for a very long time: each a little late, a little flat, and all of them breathing in at once.
    tune = phrases of (note, beats, vowel); who = (semitones, loudness, size of the head)"""
    T = sum(b for ph in tune for _, b, _ in ph)*beat+1.2; y = Z(T+.4)
    for off, g, sc in who:
        late = r.uniform(0, .11); det = r.normal(0, .16); t0 = .5
        for ph in tune:
            d = sum(b for _, b, _ in ph)*beat; n = secs(d); ed = np.cumsum([0]+[b for _, b, _ in ph])*beat; tl = tt(n); f = np.zeros(n)
            for (nt, b, _), a in zip(ph, ed): f[min(n-1, secs(a) if a else 0):] = midi(nt)+off+det+r.normal(0, .07)
            k = secs(.13); f = np.convolve(np.pad(f, (k, k), 'edge'), np.hanning(2*k+1)/k, 'same')[k:-k] if k else f
            vib = np.clip((tl-.3)/.8, 0, 1)*.16*np.sin(TAU*r.uniform(4.3, 5.4)*tl+r.uniform(0, 6)); f = f+vib-.22*np.clip((tl-d+.7)/.7, 0, 1)
            x = glottal(r, 440*2**((f-69)/12), n, .006, .035, 1.35); seq = []
            for (_, b, vo), a in zip(ph, ed): seq += [(min(1, (a+.03)/d), _FO[vo]), (min(1, (a+b*beat*.85)/d), _FO[vo])]
            e = np.ones(n)
            for a in ed[1:-1]: e -= .28*np.exp(-((tl-a)/.05)**2)
            x = morph(x, seq, sc)*e; x = x/(np.sqrt((x**2).mean())+1e-9)*.2; put(y, fade(x, .16, .42 if not last else .8), t0+late, g); t0 += d
            put(y, bp(N(r, .3), 900, 4200)*np.hanning(secs(.3)), t0-.27+late, .018*g)
    return y
_WHO = [(-12, 1., .94), (-12, .9, .98), (-12, .8, .91), (-12, .7, 1.), (-24, .55, .86), (0, .8, 1.13), (0, .7, 1.17), (0, .6, 1.1), (-5, .35, .95), (7, .22, 1.16)]
_VERSE = [[('D4', 2, 'o'), ('E4', 1, 'o'), ('F4', 2, 'a'), ('E4', 1, 'o'), ('D4', 2, 'u'), ('A3', 1, 'm'), ('D4', 3, 'o')], [('F4', 2, 'a'), ('G4', 1, 'a'), ('A4', 2, 'a'), ('G4', 1, 'o'), ('F4', 2, 'o'), ('D4', 1, 'u'), ('E4', 3, 'm')],
          [('A4', 2, 'a'), ('A4', 1, 'a'), ('A#4', 2, 'a'), ('A4', 1, 'o'), ('G4', 2, 'o'), ('E4', 1, 'u'), ('F4', 3, 'o')]]
@sfx(-19)
def dr_choir(r):
    """a wedding party behind a wall: three lines of the verse and the fourth, which stops one note before the end"""
    return room(lp(_choir(r, _VERSE+[[('G4', 2, 'a'), ('F4', 1, 'o'), ('E4', 2, 'o'), ('F4', 1, 'u'), ('E4', 3, 'm')]], .62, _WHO), 3400), r, 3.0, .6, 1900)
@sfx(-18)
def dr_last(r):
    """the sixth verse: the same tune with the note that was missing, and then a house full of people who have finished"""
    return room(lp(_choir(r, _VERSE+[[('G4', 2, 'a'), ('F4', 1, 'o'), ('E4', 2, 'o'), ('C#4', 1, 'u'), ('D4', 7, 'm')]], .66, _WHO, True), 3600), r, 3.6, .6, 2000)
@sfx(-21)
def dr_tread(r):
    """a treadwheel with four people in it: forty steps a minute, wet oak, and an axle that wants grease; eight steps, the seam lies in the quiet before the first"""
    y = Z(12.0)
    for i in range(8):
        t = .18+i*1.5
        for k in range(4): a = t+r.normal(.03*k, .022); put(y, lp(sweep(r.uniform(150, 190), r.uniform(62, 80), .16, .03)*decay(secs(.16), .12)+.25*N(r, .16)*decay(secs(.16), .05), 900), max(0, a), r.uniform(.5, .9))
        put(y, creak(r, .55, r.uniform(150, 190), r.uniform(70, 95)), t+.28, .20 if i % 2 else .13); put(y, bp(N(r, .5), 500, 2600)*np.hanning(secs(.5)), t+.55, .035)
    return room(y, r, 1.4, .3, 1700)[:secs(12.0)]
@sfx(-20)
def dr_beam(r):
    """a beam pump: steam in, the beam over, the valve shut, and the water it has lifted running away"""
    y = Z(10.4)
    for i in range(4):
        t = .1+i*2.6; n = secs(.9); u = np.linspace(0, 1, n); put(y, bp(N(r, .9), 700, 5200)*(u**.3)*(1-u)**1.6, t, .22); put(y, lp(sweep(96, 44, .5, .07)*decay(secs(.5), .4), 400), t+.05, 1.1); put(y, clank(r, 210, .22, 1.3, 9), t+1.28, .30); put(y, lp(sweep(80, 40, .4, .06)*decay(secs(.4), .3), 300), t+1.30, .8)
        n = secs(1.5); put(y, bp(N(r, 1.5), 240, 1500)*np.hanning(n), t+.9, .12)
    return room(y, r, 1.6, .3, 2200)[:secs(10.4)]
# -------- the Weltkauf (scripts/world/ext/tannoy.gd, display.gd)
@sfx(-17)
def mall_chime(r):
    """the chime before an announcement: three struck bars, a loudspeaker, a click, and then somebody breathes in"""
    y = Z(3.3); put(y, tick(r, 900, .04, 300), .0, .25)
    for t, f in ((.06, 698.5), (.48, 880.), (.90, 587.3)): put(y, modal([f, f*2.76, f*5.4, f*1.003], [1., .22, .06, .5], [1.5, .5, .2, 1.3], 1.7, r, .002), t, .8)
    put(y, tick(r, 1100, .03, 350), 2.35, .22); n = secs(.55); put(y, bp(N(r, .55), 700, 3400)*np.linspace(0, 1, n)**2*(1-np.linspace(0, 1, n)**9), 2.5, .10)
    y = bp(sat(y*1.3, 1.5), 320, 3800, 1)+bp(N(r, 3.3), 900, 3000)*.006; return room(y, r, 2.6, .45, 2600)
@sfx(-26)
def dummy_step(r):
    """a hollow foot of fibreglass is put down, carefully, and a joint turns"""
    y = Z(.6); put(y, creak(r, .28, 900, 220), .0, .12); put(y, modal([190, 412, 655, 1130], [1., .6, .3, .15], [.10, .07, .05, .03], .22, r, .002), .26, 1.); put(y, tick(r, 1700, .03, 420), .262, .3); return room(lp(y, 3600), r, .9, .3, 2400)
@sfx(-15)
def dummy_fall(r):
    """a shop dummy comes apart: the body, an arm, the head that rolls"""
    y = Z(1.9); K = lambda f, d=.3: modal([f, f*2.1, f*3.4, f*5.8], [1., .6, .35, .18], [.16, .10, .07, .04], d, r, .001)
    for t, f, g in ((.02, 150, 1.), (.10, 260, .6), (.24, 210, .5), (.31, 420, .35), (.52, 330, .4), (.60, 300, .25)): put(y, K(f*r.uniform(.95, 1.05)), t, g)
    for i in range(7): put(y, K(380+18*i, .16), .78+.13*i-.006*i*i, .26*.82**i)
    return room(sat(y, 1.3), r, .8, .22, 3200)
@sfx(-15)
def plant_snap(r):
    """two leaves as big as doors close on something: a rush of air, a wet clap, teeth that find their places"""
    y = Z(.9); n = secs(.12); put(y, bp(N(r, .12), 300, 2600)*np.linspace(0, 1, n)**2, .0, .5); put(y, lp(sweep(190, 60, .22, .03)*decay(secs(.22), .16), 900), .11, 1.2); put(y, bp(N(r, .10), 500, 3200)*decay(secs(.10), .06), .11, .8)
    for t in np.sort(r.uniform(.14, .34, 11)): put(y, tick(r, r.uniform(900, 1900), .03, 420), t, r.uniform(.08, .25))
    put(y, creak(r, .4, 170, 40), .40, .18); return room(y, r, .6, .18, 3000)
@sfx(-14)
def shutter_alarm(r):
    """the gates at the entrance: two notes, quickly, six times, and then eight metres of steel"""
    y = Z(5.2)
    for i in range(12): put(y, osc(1480 if i % 2 else 1175, [1, .4, .3, .1], secs(.15))*adsr(secs(.15), .004, r=.02), .02+i*.16, .30)
    for i in range(14): put(y, clank(r, 180+6*i, .18, 1.4, 9), 1.15+i*.075, .18+.02*i)
    put(y, clank(r, 96, 1.9, 1.7, 20), 2.24, 1.4); put(y, lp(sweep(120, 34, .6, .07)*decay(secs(.6), .45), 500), 2.24, 1.4); put(y, clank(r, 140, 1.1, 1.5, 14), 2.42, .5); return room(sat(y, 1.5), r, 3.0, .45, 2600)
@sfx(-17)
def cash_ding(r):
    """a mechanical till: keys, the bell, the drawer"""
    y = Z(1.3); [put(y, latch(r, 900, .06), .02+.09*i, .35) for i in range(3)]; put(y, clank(r, 300, .18, 1., 9), .32, .6); put(y, modal([2093, 5240, 8300], [1., .3, .1], [.8, .3, .1], .9, r, .0006), .36, .5); put(y, bp(N(r, .18), 400, 2400)*np.hanning(secs(.18)), .44, .3); put(y, clank(r, 210, .2, 1.2, 9), .60, .6); return room(y, r, .6, .15, 4200)
if __name__ == '__main__':
    import audio_lib as L
    for k in sys.argv[1:] or S:
        x = np.asarray(S[k](np.random.default_rng(zlib.crc32(k.encode())))); x = hp(x, 28); x = lp(x, 13000, 1); a = np.abs(x)/np.abs(x).max(); i = np.argmax(a > .003); j = len(a)-np.argmax(a[::-1] > .0008); x = fade(x[max(0, i-20):j], .0004, .015)
        x -= x.mean()*1.; x = fade(x, .0004, .004); x = level(x, LV[k], min(-1.5, LV[k]+14), False, 7)[0]; w = np.hanning(len(x)); L.save('sfx', k, x-w*x.sum()/w.sum(), 5)
