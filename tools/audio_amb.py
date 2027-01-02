"""Ambience loops for Ashes of Tomorrow (circular rendering, exact seams). usage: audio_amb.py [id ...]"""
import sys
from audio_lib import *
from audio_sfx import voice, bark
def gust(T, lo, hi, k, g, send=.2):
    e = np.clip(T.lfo(k)*.6+T.lfo(k*2+1)*.3+T.lfo(k*3+2)*.25, 0, 2)**1.6; T.layer(T.noise(lo, hi, .35), g*e, send)
def rnd(T, n): return np.sort(T.rng.uniform(0, T.T, n))
def fin(T, target, **k):
    k = dict(rt=2, wet=.5, dark=4000, wob=0, drive=.1, hiss=0, air=12000)|k; global tonal; import audio_lib as A
    keep = A.tonal; A.tonal = lambda x: x
    try: return T.master(lufs=target, ceil=-2, **k)
    finally: A.tonal = keep
def wind():
    T = Track(48, 5); r = T.rng; T.layer(T.noise(60, 350, .6), .12*T.lfo(3, .4, 1), .1)
    gust(T, 200, 700, 4, .11); gust(T, 450, 1300, 3, .07); gust(T, 1200, 4500, 5, .03)
    for f, k in [(430, 5), (640, 7), (905, 4)]: T.layer(T.noise(f*.96, f*1.04), .05*(T.lfo(k)*T.lfo(k+3))**2, .4)   # whistling through wreckage
    for t in rnd(T, 14): T.add(fade(bp(r.standard_normal(secs(1.4)), 2500, 7500)*np.clip(smooth_rand(r, secs(1.4), 40), 0, 3)*adsr(secs(1.4), .5, r=.7)), t, r.uniform(.008, .03), r.uniform(-.8, .8), .2)   # blown grit
    for t in rnd(T, 5): T.add(clank(r, r.uniform(180, 420), 1.6, 1.5), t, .025, r.uniform(-.9, .9), 1.2)
    return fin(T, -22, low=40)
def bunker_hum():
    T = Track(40, 7); r = T.rng; T.layer(T.cloud([(50*k, a, .03) for k, a in [(1, 1), (2, .8), (3, .25), (4, .3), (6, .14), (8, .06), (12, .04)]]), .1, .1)
    T.layer(T.cloud([(118.3, 1, .4), (121, .5, .3)]), .025*T.lfo(5, .4, 1), .2); T.layer(T.noise(120, 900, .5), .05*T.lfo(3, .7, 1), .2); T.layer(T.noise(2000, 6000, .4), .006*T.lfo(4, .5, 1), .3)
    for t in rnd(T, 5): T.add(clank(r, r.uniform(110, 260), 2.2, 1.6), t, .035, r.uniform(-.9, .9), 1.4)
    for t in (9.2, 9.31, 9.55, 27.4, 27.5): T.add(spk(r), t, .012, .5, .6)   # failing tube
    return fin(T, -23, rt=3, wet=.7, dark=2800)
def spk(r): n = secs(.05); return bp(r.standard_normal(n), 1800, 7000)*(np.sign(np.sin(TAU*100*tt(n)))>0)*decay(n, .05)
def cave_drips():
    T = Track(50, 9); r = T.rng; T.layer(T.noise(50, 260, .5), .05*T.lfo(3, .5, 1), .3); T.layer(T.noise(280, 420), .012*T.lfo(5), .8); T.layer(T.noise(900, 3500, .5), .005*T.lfo(4, .5, 1), .3)
    for base, per, p, g in [(1150, 2.0833, -.5, .1), (760, 3.5714, .55, .12), (1720, 5.0, .1, .07)]:
        for i in range(round(50/per)): T.add(drip(r, base*r.uniform(.94, 1.07), .22), i*per+r.normal(0, .07), g*r.uniform(.4, 1), p, 1.1)
    for t in rnd(T, 26): T.add(drip(r, r.uniform(600, 2600), .15), t, r.uniform(.01, .05), r.uniform(-1, 1), 1.5)
    for t in rnd(T, 3): T.add(lp(r.standard_normal(secs(.7)), 600)*np.clip(smooth_rand(r, secs(.7), 35), 0, 3)*adsr(secs(.7), .1, r=.5), t, .06, r.uniform(-.8, .8), 1.3)
    return fin(T, -24, rt=5.5, wet=1., dark=3200, size=2)
def town_day():
    T = Track(56, 13); r = T.rng; T.layer(T.noise(80, 500, .6), .035*T.lfo(3, .5, 1), .2); gust(T, 400, 2000, 4, .015)
    for i in range(46):   # distant murmur of people
        T.add(lp(voice(r, r.uniform(85, 210), r.uniform(.5, 1.8), syl=r.uniform(3.5, 5)), 1500), r.uniform(0, 56), r.uniform(.012, .03), r.uniform(-.9, .9), .9, .5)
    for t0, p, f in [(6, .6, 640), (30, .5, 610)]:
        for i in range(7): T.add(clank(r, f, .5, 1.1, 9), t0+i*.72+r.normal(0, .03), .04*(1 if i % 3 else .6), p, .9)     # smith
    for t0 in (18, 44):
        for i in range(9): x = lp(r.standard_normal(secs(.3)), 2600)-lp(r.standard_normal(secs(.3)), 500); T.add(x*adsr(secs(.3), .13, r=.14), t0+i*.42, .018, -.7, .7)   # hand saw
    for t in (12.5, 38.2): T.add(lp(bark(r), 1800), t, .05, -.8, 1.3)
    for t in rnd(T, 9): T.add(lp(nrm(taiko(r, r.uniform(130, 260), .25, .6)), 1800), t, .04, r.uniform(-.9, .9), .8)
    for t in (3, 25, 47): n = secs(1.3); T.add(np.sin(TAU*np.cumsum(510+90*smooth_rand(r, n, 5))/SR)*np.clip(smooth_rand(r, n, 14), 0, 1)*adsr(n, .3, r=.5), t, .012, .8, 1.)     # creaking sign
    for t in rnd(T, 5):
        for i in range(r.integers(2, 4)): n = secs(.24); k = np.arange(1, 14); T.add(osc(520*np.exp(-tt(n)*.9)*(1+.03*smooth_rand(r, n, 60)), bumps(k*500, [(1300, 400, 1), (2100, 400, .5)]), n)*adsr(n, .03, r=.12), t+i*.42, .016, .3, 1.4)  # crow
    return fin(T, -24, rt=1.4, wet=.6, dark=3600)
def night():
    T = Track(48, 17); r = T.rng; T.layer(T.noise(60, 400, .6), .05*T.lfo(3, .4, 1), .2); gust(T, 300, 1100, 3, .02)
    for f, per, n, p, g in [(3900, 1.2, 3, -.7, .012), (4350, .96, 2, .6, .01), (3300, 2., 5, .1, .007)]:
        m = secs(.038); chirp = np.sin(TAU*f*tt(m))*np.hanning(m)
        for i in range(round(48/per)):
            if (i*per) % 16 > 12.5: continue
            for j in range(n): T.add(chirp, i*per+j*.052, g*r.uniform(.8, 1.1), p, .25)
    for t0 in (9, 33): 
        for d, l in [(0, .3), (.55, .75)]: n = secs(l); T.add(np.sin(TAU*np.cumsum(345*(1+.04*np.sin(np.pi*tt(n)/l)))/SR)*np.hanning(n), t0+d, .045, .75, 1.4)
    n = secs(3.6); t = tt(n)/3.6; k = np.arange(1, 9); T.add(osc(300+190*np.sin(np.pi*np.clip(t*1.15, 0, 1))**.6+6*np.sin(TAU*5*t*3.6), k**-2., n)*np.hanning(n), 22, .02, -.8, 2.)
    for t in rnd(T, 3): T.add(clank(r, 210, 2, 1.7), t, .012, r.uniform(-.9, .9), 1.5)
    return fin(T, -26, rt=2.6, wet=.6)
def geiger_storm():
    T = Track(45, 19); r = T.rng; T.layer(T.noise(40, 300, .5), .13*T.lfo(4, .5, 1), .3); gust(T, 300, 1400, 5, .11); gust(T, 1500, 6000, 7, .04)
    dens = 9+30*(T.lfo(3)*T.lfo(5, .3, 1))**2; c = np.cumsum(dens)/SR; u = np.arange(int(c[-1]))+r.random(int(c[-1]))
    for t in np.searchsorted(c, u)/SR: T.add(gclick(r), t, r.uniform(.05, .13), .15, .12)
    for t, g in [(7, .6), (21, 1), (36, .8)]: n = secs(6); x = lp(r.standard_normal(n), 170, 3)*np.clip(.6+smooth_rand(r, n, 5), 0, 3)*adsr(n, .25, r=5); T.add(nrm(x), t, .4*g, r.uniform(-.5, .5), .8)
    T.layer(T.cloud([(f, a, .8) for f, a in [(733, 1), (741, .8), (1099, .4)]]), .014*T.lfo(4)**2, .8)
    return fin(T, -21, rt=3, low=35)
def gclick(r): n = secs(.006); return np.sin(TAU*r.uniform(2300, 3000)*tt(n))*decay(n, .005)+.5*r.standard_normal(n)*decay(n, .002)
def machinery():
    T = Track(36, 29); r = T.rng; per = .75; T.layer(T.cloud([(48, 1, .1), (96, .7, .1), (144, .4, .2), (233, .25, .3), (466, .08, .5)]), .07, .1)
    T.layer(T.noise(200, 2200, .5), .045*(.45+.55*(.5+.5*np.sin(TAU*48*T.t/T.T))**2), .3)
    for i in range(48):
        t = i*per; T.add(taiko(r, 58, .6, .8), t, .16, -.2, .4); T.add(clank(r, 300 if i % 2 else 265, .5, 1.5, 9), t+per*.5+r.normal(0, .006), .06, .4, .5)
        if i % 4 == 2: n = secs(.6); T.add(bp(r.standard_normal(n), 900, 5000)*adsr(n, .03, r=.45), t+.2, .045, .7, .5)    # steam valve
        for j in range(4): T.add(tick(r, 1350, .03, 700), t+j*per/4, .018, -.6, .4)
    for t in (10, 28): T.add(scrape(r, 1.6, 520), t, .05, .3, 1.)
    return fin(T, -21, rt=1.8, dark=3400, drive=.6)
def radio_static():
    T = Track(40, 31); r = T.rng; T.layer(T.noise(350, 3300, .2), .06*T.lfo(5, .5, 1)*(1+.4*np.interp(T.t, np.linspace(0, T.T, 2001), np.append(z := np.clip(r.standard_normal(2000), -1.5, 2), z[0]))), 0)
    f = 900+500*np.sin(TAU*2*T.t/T.T)+260*np.sin(TAU*5*T.t/T.T); ph = np.cumsum(f)/SR; ph *= round(ph[-1])/ph[-1]; h = np.sin(TAU*ph)*T.lfo(3)*T.lfo(4); T.layer(np.stack([h, h]), .02, 0)   # heterodyne whistle
    for t0 in (5, 17.5, 29): T.add(bp(voice(r, 120, 3.2, syl=4.6)*(.6+.4*np.sin(TAU*31*tt(secs(3.2)))), 500, 2400), t0, .05, 0, 0)
    for i, n in enumerate([0, 7, 8, 3, 2]): m = secs(.5); T.add(np.sin(TAU*hz(74+n)*tt(m))*adsr(m, .01, r=.1), 34+i*.55, .012, 0, 0)     # numbers station plays the motif
    for t in rnd(T, 60): T.add(fade(bp(r.standard_normal(secs(.02)), 600, 6000)*decay(secs(.02), .015)), t, r.exponential(.07), 0, 0)
    return fin(T, -24, wet=0., low=250, air=5000)
# ---------------------------------------------------------------- weather: played over the ambience of the place (scripts/world/ext/sky.gd)
def patter(T, n, lo, hi, g, send=.15, dur=.03):
    """single drops hitting things: leaves, tin, stone; short, each with its own pitch and place"""
    r = T.rng; m = secs(dur)
    for t in r.uniform(0, T.T, n):
        f = np.exp(r.uniform(np.log(lo), np.log(hi))); y = (np.sin(TAU*f*tt(m)*(1+.25*tt(m)/dur))*.5+bp(r.standard_normal(m), f*.7, min(f*1.6, 15000)))*decay(m, dur*r.uniform(.4, .9))
        T.add(y, t, g*r.exponential(.6), r.uniform(-1, 1), send)
def rain_light():
    T = Track(40, 41); T.layer(T.noise(2600, 11000, .45), .055*T.lfo(3, .75, 1), .1); T.layer(T.noise(500, 2600, .5), .03*T.lfo(2, .7, 1), .15); T.layer(T.noise(70, 300, .6), .02*T.lfo(3, .5, 1), .1)
    patter(T, 900, 1100, 5200, .055); patter(T, 160, 420, 1300, .06, .3, .05); return fin(T, -27, rt=1.2, wet=.4, dark=5200)
def rain_heavy():
    T = Track(44, 43); T.layer(T.noise(900, 9500, .5), .16*T.lfo(3, .72, 1), .12); T.layer(T.noise(220, 1100, .5), .085*T.lfo(4, .6, 1), .15); T.layer(T.noise(45, 220, .5), .05*T.lfo(3, .5, 1), .1); gust(T, 700, 5200, 5, .06)
    patter(T, 1500, 900, 4200, .07); patter(T, 420, 300, 950, .085, .3, .06); return fin(T, -21, rt=1.4, wet=.45, dark=4600)
def rain_roof():
    """rain as one hears it under a roof: the drumming overhead, a gutter, nothing of the hiss"""
    T = Track(40, 47); T.layer(T.noise(90, 520, .4), .10*T.lfo(3, .75, 1), .3); T.layer(T.noise(520, 1500, .8), .028*T.lfo(4, .6, 1), .3); patter(T, 1100, 190, 620, .075, .4, .06)
    for i in range(34): T.add(drip(T.rng, T.rng.uniform(420, 700), .16), i*40/34+T.rng.normal(0, .06), .05, .6, .9)
    return fin(T, -26, rt=1.1, wet=.7, dark=1900)
def sandstorm():
    T = Track(48, 53); r = T.rng; T.layer(T.noise(45, 260, .5), .16*T.lfo(3, .5, 1), .1); gust(T, 180, 900, 5, .20); gust(T, 500, 2100, 7, .13); gust(T, 3000, 11000, 6, .10)
    for f, k in [(310, 5), (465, 7), (700, 4), (1040, 9)]: T.layer(T.noise(f*.95, f*1.05), .075*(T.lfo(k)*T.lfo(k+3))**2, .4)
    for t in rnd(T, 60): n = secs(r.uniform(.5, 1.4)); T.add(fade(bp(r.standard_normal(n), 3500, 11000)*np.clip(smooth_rand(r, n, 45), 0, 3)*np.hanning(n)), t, r.uniform(.03, .09), r.uniform(-.9, .9), .1)
    for t in rnd(T, 7): T.add(clank(r, r.uniform(150, 380), 1.4, 1.5), t, .04, r.uniform(-.9, .9), 1.)
    return fin(T, -20, rt=1.8, low=38, dark=5000)
def snow_wind():
    T = Track(44, 59); T.layer(T.noise(60, 320, .6), .09*T.lfo(3, .45, 1), .2); gust(T, 240, 800, 4, .07); T.layer(T.noise(2500, 8000, .7), .010*T.lfo(5, .3, 1), .2)
    for f, k in [(380, 4), (560, 6)]: T.layer(T.noise(f*.97, f*1.03), .035*(T.lfo(k)*T.lfo(k+3))**2, .6)
    return fin(T, -26, rt=2.4, dark=2600)
def sea():
    """an open beach: seven breakers in a minute, each comes in, falls over, and runs back through the shells"""
    T = Track(56, 61); r = T.rng; T.layer(T.noise(45, 260, .5), .045*T.lfo(4, .6, 1), .15); T.layer(T.noise(300, 1500, .6), .016*T.lfo(5, .5, 1), .2); gust(T, 300, 1100, 3, .018)
    at = np.arange(8)*7.0+r.uniform(-.9, .9, 8)
    for i, t in enumerate(at):
        k = r.uniform(.65, 1.25); p = r.uniform(-.35, .35); n = secs(7.5); u = tt(n); w = r.standard_normal(n)
        swell = np.clip(u/2.6, 0, 1)**2*np.clip((3.6-u)/.9, 0, 1)                                                     # it gathers itself
        fall = np.clip((u-2.5)/.30, 0, 1)*np.exp(-np.clip(u-2.8, 0, None)/.85)                                         # and falls over
        run = np.clip((u-2.9)/.8, 0, 1)*np.exp(-np.clip(u-3.7, 0, None)/1.25)*np.clip((7.5-u)/1.5, 0, 1)               # foam, up the sand
        rough = .7+.5*np.clip(smooth_rand(r, n, 22), 0, 2)
        y = lp(w, 420)*swell*1.3+bp(w, 90, 1500)*fall*1.9*rough+bp(r.standard_normal(n), 1100, 7800)*(fall*1.5+run*1.25)*rough
        T.add(y, t, .105*k, p, .25)
        m = secs(2.6); q = bp(r.standard_normal(m), 2600, 8200)*np.clip(smooth_rand(r, m, 60), 0, 3)*np.hanning(m)      # shells, going back with the water
        T.add(q, t+5.4, .020*k, -p, .2)
    return fin(T, -23, rt=1.5, wet=.3, low=36, dark=7500)
def hull():
    """inside the Blackwater: a flywheel with an anvil on it, a dynamo, plates that work, water that stands"""
    T = Track(48, 67); r = T.rng; T.layer(T.cloud([(50*k, a, .03) for k, a in [(1, 1), (2, .6), (3, .3), (4, .2), (6, .1)]]), .060, .1); T.layer(T.noise(60, 300, .5), .035*T.lfo(5, .6, 1), .3)
    for i in range(20):
        t = i*2.4; T.add(boom(r, 74, 36, 1.3, .12), t, .17, 0, .5); T.add(clank(r, 128+3*(i % 3), 1.1, 2.2), t+.03, .030, .15, 1.)
    for t in rnd(T, 9): T.add(lp(scrape(r, r.uniform(.8, 1.9), r.uniform(170, 420)), 1400), t, .030, r.uniform(-.9, .9), 1.4)
    for t in rnd(T, 16): T.add(drip(r, r.uniform(500, 1500), .2), t, r.uniform(.01, .03), r.uniform(-1, 1), 1.5)
    return fin(T, -25, rt=2.6, wet=.7, dark=2400, size=2)
def weir():
    """under the wall of Kaltwasser: one gate a hand's breadth open, twenty metres of falling water, and the ground that answers"""
    T = Track(44, 71); r = T.rng; T.layer(T.noise(38, 150, .5), .085*T.lfo(6, .8, 1), .2); T.layer(T.noise(180, 900, .5), .050*T.lfo(5, .75, 1), .25); T.layer(T.noise(1200, 6500, .7), .021*T.lfo(7, .6, 1), .3)
    for t in rnd(T, 46): n = secs(r.uniform(.35, 1.1)); T.add(bp(r.standard_normal(n), 300, 2600)*np.hanning(n)*np.clip(smooth_rand(r, n, 30), 0, 2), t, r.uniform(.02, .06), r.uniform(-.8, .8), .3)
    T.layer(T.cloud([(50, .5, .02), (100, .25, .02)]), .020, .1)
    return fin(T, -25, rt=1.8, wet=.35, low=34, dark=6000)
def turbines():
    """inside it: three machines that have never stopped, one of them coughs; further off, water that drips"""
    T = Track(48, 73); r = T.rng; T.layer(T.cloud([(50*k, a, .02) for k, a in [(1, 1), (2, .55), (3, .18), (4, .22), (6, .10), (8, .05)]]), .060, .1); T.layer(T.cloud([(116.5, .5, .1), (233, .2, .1)]), .018*T.lfo(4, .5, 1), .3); T.layer(T.noise(50, 240, .5), .030*T.lfo(5, .6, 1), .3)
    for i in range(12):
        t = i*4.0+r.uniform(-.25, .25)
        for k in range(2 if i % 3 else 3): T.add(boom(r, 92, 52, .5, .10), t+.21*k, .055, .3, .8)
    for t in rnd(T, 20): T.add(drip(r, r.uniform(600, 1600), .2), t, r.uniform(.008, .022), r.uniform(-1, 1), 1.8)
    for t in rnd(T, 5): T.add(clank(r, r.uniform(140, 300), 1.3, 1.8), t, .020, r.uniform(-.9, .9), 1.4)
    return fin(T, -26, rt=2.8, wet=.6, dark=2600, size=2)
def flare():
    """a gas flame seven metres high at the end of an arm: it roars, flaps in the wind and now and then catches its breath"""
    T = Track(40, 79); r = T.rng
    T.layer(T.noise(45, 190, .6), .090*T.lfo(9, .5, 1), .1); T.layer(T.noise(160, 750, .5), .050*T.lfo(37, .45, 1)*T.lfo(5, .7, 1), .15); T.layer(T.noise(900, 4200, .7), .012*T.lfo(61, .4, 1)*T.lfo(7, .5, 1), .2)
    for t in rnd(T, 90): n = secs(r.uniform(.10, .30)); T.add(bp(r.standard_normal(n), 70, 520)*np.hanning(n)**.7, t, r.uniform(.05, .15), r.uniform(-.4, .4), .25)       # it flaps
    for t in rnd(T, 6): n = secs(1.1); T.add(bp(r.standard_normal(n), 50, 260)*adsr(n, .08, r=.9), t, .20, r.uniform(-.3, .3), .5)                                       # a gulp of gas
    return fin(T, -24, rt=1.2, wet=.25, low=34, dark=4200)
def mall_hum():
    """the halls of the Weltkauf: ballasts of old tubes, the big fans, and two hundred people who do not want to be heard"""
    T = Track(54, 2073); r = T.rng; T.layer(T.cloud([(100*k, a, .03) for k, a in [(1, .5), (2, 1), (3, .3), (4, .5), (6, .25), (8, .12), (12, .05)]]), .022*T.lfo(3, .7, 1), .2); T.layer(T.noise(60, 420, .6), .055*T.lfo(4, .7, 1), .3); T.layer(T.noise(700, 2600, .5), .006*T.lfo(5, .5, 1), .5)
    for i in range(34): T.add(lp(voice(r, r.uniform(90, 230), r.uniform(.4, 1.6), syl=r.uniform(3.2, 4.8)), 1100), r.uniform(0, 54), r.uniform(.006, .018), r.uniform(-.9, .9), 1.5, .25)
    for t in rnd(T, 7): n = secs(1.6); T.add(np.sin(TAU*np.cumsum(1180+70*smooth_rand(r, n, 7))/SR)*np.clip(smooth_rand(r, n, 11), 0, 1)*adsr(n, .3, r=.6), t, .006, r.uniform(-.8, .8), 1.4)       # a trolley with one bad wheel, somewhere
    for t in rnd(T, 5): T.add(lp(clank(r, r.uniform(240, 520), 1.1, 1.3, 9), 2200), t, .020, r.uniform(-.9, .9), 1.6)
    for t in (8.1, 8.22, 8.5, 33.0, 33.06, 47.3): T.add(spk(r), t, .010, .5, .8)
    return fin(T, -27, rt=4.2, wet=1.1, dark=2600, size=2.2)
ALL = dict(mall_hum=mall_hum, flare=flare, weir=weir, turbines=turbines, sea=sea, hull=hull, rain_light=rain_light, rain_heavy=rain_heavy, rain_roof=rain_roof, sandstorm=sandstorm, snow_wind=snow_wind, wind=wind, bunker_hum=bunker_hum, cave_drips=cave_drips, town_day=town_day, night=night, geiger_storm=geiger_storm, machinery=machinery, radio_static=radio_static)
if __name__ == '__main__':
    for k in sys.argv[1:] or ALL: save('amb', k, ALL[k](), 4)
