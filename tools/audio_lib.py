"""Shared synthesis library for Ashes of Tomorrow audio. All sound is synthesised here; no samples.
Loops are rendered in a circular buffer (events, reverb, filters and tape wobble all wrap), so the seam is exact."""
import os, subprocess
import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d, uniform_filter1d, map_coordinates
SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'audio')
TAU = 2*np.pi
NOTES = {'C':0,'C#':1,'Db':1,'D':2,'D#':3,'Eb':3,'E':4,'F':5,'F#':6,'Gb':6,'G':7,'G#':8,'Ab':8,'A':9,'A#':10,'Bb':10,'B':11}
def hz(n):
    if not isinstance(n, str): return 440*2**((n-69)/12)
    return 440*2**((NOTES[n[:-1]]+12*(int(n[-1])+1)-69)/12)
def midi(n): return NOTES[n[:-1]]+12*(int(n[-1])+1)
def db(x): return 10**(x/20)
def secs(d): return max(1, int(round(d*SR)))
def tt(n): return np.arange(n)/SR

# ---------------------------------------------------------------- basic dsp
def bp(x, lo, hi, o=2):
    return signal.sosfilt(signal.butter(o, [lo, min(hi, SR*.49)], 'band', fs=SR, output='sos'), x)
def lp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, 'low', fs=SR, output='sos'), x)
def hp(x, f, o=2): return signal.sosfilt(signal.butter(o, f, 'high', fs=SR, output='sos'), x)
def reso(x, f, q):
    b, a = signal.iirpeak(f, q, fs=SR); return signal.lfilter(b, a, x)
def circ_eq(x, gain):
    """zero-phase circular EQ; gain(f)->linear"""
    n = x.shape[-1]; X = np.fft.rfft(x); return np.fft.irfft(X*gain(np.fft.rfftfreq(n, 1/SR)), n)
def g_lp(fc, o=2): return lambda f: 1/np.sqrt(1+(f/fc)**(2*o))
def g_hp(fc, o=2): return lambda f: (f/fc)**o/np.sqrt(1+(f/fc)**(2*o))
def tv(x, gain, nper=1024):
    """time varying filter; gain(t[:],f[:,None])->linear"""
    f, t, Z = signal.stft(x, SR, nperseg=nper, noverlap=nper*3//4)
    y = signal.istft(Z*gain(t[None, :], f[:, None]), SR, nperseg=nper, noverlap=nper*3//4)[1]
    return np.pad(y, (0, max(0, len(x)-len(y))))[:len(x)]
def sat(x, d=1.): return np.tanh(x*d)/np.tanh(d)
def nrm(x, p=1.): return x*(p/(np.max(np.abs(x))+1e-12))
def adsr(n, a, d=.0, s=1., r=.05):
    a, d, r = [max(1, int(v*SR)) for v in (a, d, r)]
    e = np.interp(np.arange(n), [0, a, a+d], [0, 1, s])
    e = e*e*(3-2*e) if s == 1 else e
    k = min(r, n); w = np.linspace(1, 0, k); e[-k:] *= w*w*(3-2*w)
    return e
def fade(x, a=.002, r=.01):
    x = x.copy(); a = min(len(x), secs(a)); r = min(len(x), secs(r))
    x[:a] *= np.linspace(0, 1, a); x[-r:] *= np.linspace(1, 0, r)**2; return x
def decay(n, t60): return 10**(-3*tt(n)/t60)
_tab = {}
def osc(f, amps, n, ph=0.):
    """band limited wavetable oscillator, f scalar or array"""
    amps = np.asarray(amps, float); key = amps.tobytes()
    if key not in _tab:
        if len(_tab) > 300: _tab.clear()
        S = np.zeros(4097, complex); m = min(len(amps), 4000); S[1:m+1] = -1j*amps[:m]
        t = np.fft.irfft(S, 8192)*4096; _tab[key] = np.append(t, t[0])
    t = _tab[key]; f = np.broadcast_to(f, (n,))
    p = ((np.cumsum(f)/SR+ph) % 1)*8192; i = p.astype(np.int64); i[i > 8191] = 8191; r = p-i
    return t[i]*(1-r)+t[i+1]*r
def nh(f, top=9000, mx=90): return np.arange(1, max(2, min(mx, int(min(top, SR*.45)/f)))+1)
def smooth_rand(rng, n, rate, circ=False):
    m = max(4, int(n/SR*rate)+4); p = rng.standard_normal(m); x = np.linspace(0, m-3.01, n)
    i = x.astype(int); r = x-i; r = r*r*(3-2*r); return p[i]*(1-r)+p[i+1]*r
def modal(freqs, amps, t60s, dur, rng, strike=.0015):
    n = secs(dur); t = tt(n); y = np.zeros(n)
    for f, a, d in zip(freqs, amps, t60s):
        if f < SR*.45: y += a*np.sin(TAU*f*t+rng.uniform(0, .5))*10**(-3*t/d)
    k = secs(strike); y[:k] *= np.linspace(0, 1, k); return fade(y, .0001, .02)

# ---------------------------------------------------------------- instruments (return mono, or stereo (2,n))
def bumps(f, L):
    return .12+sum(a*np.exp(-((f-c)/w)**2) for c, w, a in L)
CELLO = [(220, 110, 1.), (440, 150, .8), (900, 300, .45), (1900, 700, .22)]
VOWEL = {'ah': [(700, 140, 1.), (1120, 170, .6), (2600, 350, .22)], 'oo': [(320, 110, 1.), (780, 130, .35), (2400, 300, .06)],
         'oh': [(450, 120, 1.), (850, 150, .5), (2500, 300, .1)], 'ee': [(290, 90, 1.), (2200, 250, .4), (2950, 300, .25)],
         'uh': [(600, 130, 1.), (1200, 180, .45), (2450, 300, .15)], 'eh': [(530, 120, 1.), (1800, 220, .5), (2500, 300, .25)]}
def cello(f, dur, rng, a=.5, r=.9, bright=1., vib=.004):
    n = secs(dur+r); t = tt(n); k = nh(f, 7000)
    v = vib*np.clip((t-.4)/1.2, 0, 1)*np.sin(TAU*(5.1+rng.uniform(-.4, .4))*t+rng.uniform(0, 6))
    fr = f*(1+v+.0012*smooth_rand(rng, n, 3))
    am = k**-1.*bumps(k*f, CELLO)*np.exp(-k*f/(2600*bright)); am /= np.sqrt((am**2).sum())
    y = osc(fr, am, n, rng.random())
    ns = bp(rng.standard_normal(n), 700, 4200)*.035*bright
    return (y*(1+.08*smooth_rand(rng, n, 6))+ns)*adsr(n, a, r=r)
def strings(f, dur, rng, a=2., r=2.5, bright=.8, vo=4):
    out = np.zeros((2, secs(dur+r)))
    for i in range(vo):
        y = cello(f*2**(rng.normal(0, 5)/1200), dur, rng, a*rng.uniform(.8, 1.2), r, bright, .003)
        p = (i+.5)/vo; out += np.stack([y*np.cos(p*np.pi/2), y*np.sin(p*np.pi/2)])
    return out/np.sqrt(vo)
def choir(f, dur, rng, vow='ah', a=1.8, r=2.5, vo=5):
    n = secs(dur+r); t = tt(n); k = nh(f, 5500); out = np.zeros((2, n))
    am = k**-.9*bumps(k*f, VOWEL[vow])**1.3; am /= np.sqrt((am**2).sum())
    for i in range(vo):
        fr = f*2**((rng.normal(0, 7)+9*np.sin(TAU*rng.uniform(4.6, 5.7)*t+rng.uniform(0, 6))+9*smooth_rand(rng, n, 2))/1200)
        y = osc(fr, am, n, rng.random())*(1+.15*smooth_rand(rng, n, 3)); p = (i+.5)/vo
        out += np.stack([y*np.cos(p*np.pi/2), y*np.sin(p*np.pi/2)])
    br = sum(bp(rng.standard_normal(n), c-w, c+w)*g for c, w, g in VOWEL[vow])*.05
    return (out/np.sqrt(vo)+br)*adsr(n, a, r=r)
def bowed(f, dur, rng, r=3., rough=1.):
    """bowed sheet metal / singing plate: inharmonic partials each swelling separately"""
    n = secs(dur+r); t = tt(n); y = np.zeros(n)
    for i, q in enumerate([1, 1.503, 2.01, 2.76, 3.94, 5.40, 6.83]):
        fi = f*q*(1+rng.normal(0, .003)); a = .8**i/(1+(fi/1700)**2)
        if fi > 7000: continue
        w = np.clip(.55+.45*smooth_rand(rng, n, .9), 0, 2)
        dt = rng.uniform(.4, 2.2); gl = np.cumsum(fi*(1+.002*smooth_rand(rng, n, 1.5)))/SR
        y += a*w*(np.sin(TAU*gl)+.7*np.sin(TAU*(gl+dt*t)+1))
    y += rough*.35*reso(rng.standard_normal(n), min(f*2.76, 6000), 25)*np.clip(.5+.6*smooth_rand(rng, n, 5), 0, 2)
    return .4*y*adsr(n, dur*.45, r=r)
def piano(f, dur, rng, soft=.35, wob=0.):
    """felted, slightly broken upright"""
    n = secs(dur); t = tt(n); y = np.zeros(n); B = 3e-4*(f/260)
    for k in range(1, 15):
        fk = k*f*np.sqrt(1+B*k*k)
        if fk > 6000: break
        a = np.exp(-soft*(k-1))*(.35+abs(np.sin(k*np.pi/7.3)))
        d = max(.25, 7*(200/f)**.5/(1+.35*k)); det = rng.normal(0, .6)*wob
        for c in (-.35, .5): y += a*np.sin(TAU*fk*2**((c*1.6+det)/1200)*t+rng.uniform(0, .4))*(.75*10**(-3*t/d)+.25*10**(-3*t/(d*2.5)))
    th = lp(rng.standard_normal(n), 420)*decay(n, .09)*1.1
    y = (y*.45+th)*np.minimum(1, t/.004); return fade(y, .001, min(.6, dur*.4))
def mbox(f, dur, rng, det=0.):
    f = f*2**(det/1200)
    return modal([f, f*2.003, f*3.01, f*5.41, f*8.2], [1, .25, .16, .13, .04], [dur, dur*.6, dur*.35, .3, .1], dur, rng, .001)*.7
def chime(f, dur, rng):
    q = [.5, 1, 1.19, 1.5, 2, 2.52, 3.01, 4.17, 5.43]
    return modal([f*x*(1+rng.normal(0, .001)) for x in q]+[f*1.004, f*.5*1.003], [.5, .8, .5, .3, .5, .2, .18, .1, .05, .4, .3],
                 [dur, dur*.8, dur*.65, dur*.5, dur*.4, dur*.3, dur*.2, dur*.12, dur*.08, dur*.8, dur], dur, rng, .002)*.45
def pluck(f, dur, rng, bright=.5, damp=.5, pos=.18, body=True):
    """Karplus-Strong string with a wooden body"""
    n = secs(dur); P = SR/f-.5*1; D = int(P); fr = P-D; g = 10**(-3/(f*max(.4, dur*(1.4-damp*.8))))
    ex = np.zeros(n); m = D+2; e = lp(rng.standard_normal(m*2), 900+7500*bright, 1)[m:]; e -= e.mean(); ex[:m] = e
    c = int(D*pos); ex[c:] -= .8*ex[:-c].copy() if c else 0
    a = np.zeros(D+3); a[0] = 1; a[D] = -g*.5*(1-fr); a[D+1] = -g*.5; a[D+2] = -g*.5*fr
    y = signal.lfilter([1], a, ex)
    if body: y = y+.8*reso(y, 105, 3)+.7*reso(y, 215, 5)+.3*reso(y, 430, 6)
    return fade(hp(y/(np.sqrt(np.mean(y[:6000]**2))+1e-9)*.33, 45), .0008, min(.5, dur*.4))
def slide(notes, rng, bright=.6):
    """lonely slide string: [(f,dur)] glides between pitches, decaying energy re-plucked"""
    n = secs(sum(d for _, d in notes)+2); fr = np.zeros(n); e = np.zeros(n); i = 0; prev = notes[0][0]
    for f, d in notes:
        m = secs(d); t = tt(n-i); g = np.clip(t/.16, 0, 1); g = g*g*(3-2*g)
        fr[i:] = prev*(f/prev)**g*(1+.006*np.clip(t-.35, 0, 1)*np.sin(TAU*5*t)); e[i:] = e[i:]*np.exp(-t/.02)+np.exp(-t/1.6)*np.minimum(1, t/.006); prev = f; i += m
    k = nh(notes[0][0], 5000, 40); a1 = np.sin(k*.5)*k**-1.5; a2 = np.sin(k*.6)*k**-.9
    b = np.clip(e, 0, 1)**2*bright
    y = osc(fr, a1, n)*(1-b)+osc(fr, a2, n)*b
    return fade(sat(y*e*1.2, 1.3), .003, .8)*.6
def reed(f, dur, rng, r=.25, scoop=.5, trem=1., a=.09):
    """harmonica / pump-reed"""
    n = secs(dur+r); t = tt(n); k = nh(f, 6500)
    am = k**-.75*np.where(k % 2 == 1, 1, .62)*(.2+np.exp(-((k*f-1150)/800)**2)+.4*np.exp(-((k*f-2600)/600)**2)); am /= np.sqrt((am**2).sum())
    fr = f*2**((-scoop*90*np.exp(-t/.07)+3*smooth_rand(rng, n, 4))/1200)
    y = osc(fr, am, n)+.75*osc(fr*2**(7/1200), am, n, .3)
    e = adsr(n, a, r=r)*(1-.16*trem*np.clip((t-.5)*2, 0, 1)*(1+np.sin(TAU*5.3*t)))
    return .55*(y+.05*bp(rng.standard_normal(n), 1200, 5000))*e*(1+.05*smooth_rand(rng, n, 5))
def brass(f, dur, rng, a=.08, r=.3, drive=1.6, bright=1.):
    n = secs(dur+r); k = nh(f, 6500); e = adsr(n, a, .35, .72, r)
    lo = k**-1.*np.exp(-k*f/500); hi = k**-1.*np.exp(-k*f/(2100*bright)); y = 0
    for c in (-7, 0, 6):
        fr = f*2**((c+3*smooth_rand(rng, n, 3)-25*np.exp(-tt(n)/.04))/1200); p = rng.random()
        y = y+osc(fr, lo, n, p)*(1-e)+osc(fr, hi, n, p)*e
    return sat(y*.45*e, drive)*.7
def bassnote(f, dur, rng, bright=1., drive=2.):
    n = secs(dur+.05); t = tt(n); k = nh(f, 4000); e = np.exp(-t/(dur*.6))
    b = np.exp(-t/.09); y = osc(f, k**-1.*np.exp(-k*f/220), n)*(1-b)+osc(f*1.003, k**-1.*np.exp(-k*f/(1100*bright)), n)*b
    return fade(sat(y*e, drive)*.7+.4*np.sin(TAU*f*t)*e, .003, .05)
def boom(rng, f0=95, f1=34, dur=2.2, click=.3):
    n = secs(dur); t = tt(n); fr = f1+(f0-f1)*np.exp(-t/.05)
    y = np.sin(TAU*np.cumsum(fr)/SR)*decay(n, dur)+click*lp(rng.standard_normal(n), 700)*decay(n, .12)
    return fade(sat(y, 1.4), .0015, .1)
def taiko(rng, f=78, dur=1.1, hard=1.):
    n = secs(dur); t = tt(n); y = 0
    for q, a, d in [(1, 1, 1), (1.59, .5, .55), (2.14, .35, .4), (2.65, .22, .3), (3.5, .12, .2)]:
        y = y+a*np.sin(TAU*np.cumsum(f*q*(1+.35*hard*np.exp(-t/.018)))/SR)*decay(n, dur*d)
    y = y+hard*.8*bp(rng.standard_normal(n), 200, 2200)*decay(n, .07); return fade(sat(y*.7, 1.6), .0008, .08)
def clank(rng, f=420, dur=1.2, dark=1., nm=14):
    fs = f*np.sort(np.concatenate([[1], rng.uniform(1.2, 11, nm-1)])); am = rng.uniform(.4, 1, nm)*(fs/f)**(-.6*dark)
    y = modal(fs, am, dur*rng.uniform(.4, 1, nm)*(fs/f)**-.45, dur, rng, .0008); n = len(y)
    y = nrm(y)+.5*bp(rng.standard_normal(n), 900, 5000)*decay(n, .03); return fade(sat(y, 1.2), .0004, .05)*.7
def scrape(rng, dur=1.5, f=700):
    n = secs(dur); x = rng.standard_normal(n)*np.clip(.4+smooth_rand(rng, n, 30), 0, 3)
    y = sum(reso(x, f*q, 30)*a for q, a in [(1, 1), (1.41, .8), (2.13, .7), (3.3, .4), (4.9, .2)])
    return nrm(y)*adsr(n, dur*.4, r=dur*.5)*.5
def hat(rng, dur=.07, lo=4500, hi=10000):
    n = secs(dur); return fade(bp(rng.standard_normal(n), lo, hi)*decay(n, dur), .0005, .01)
def snarl(rng, dur=.28):
    """scrap snare: dented sheet + noise"""
    n = secs(dur); y = bp(rng.standard_normal(n), 350, 5200)*decay(n, dur)*.9+.6*np.sin(TAU*np.cumsum(170+120*np.exp(-tt(n)/.012))/SR)*decay(n, .16)
    y += .35*modal([311, 742, 1213, 1877], [1, .7, .5, .3], [.25, .2, .14, .1], dur, rng); return fade(sat(y, 1.5), .0006, .03)*.8
def tick(rng, f=1900, dur=.05, body=520):
    n = secs(dur); return fade(modal([f, f*1.63, f*2.4, body], [.7, .5, .3, .8], [.03, .02, .012, .045], dur, rng, .0003)+.25*hp(rng.standard_normal(n), 2500)*decay(n, .008), .0002, .008)
def drip(rng, f=900, dur=.25):
    n = secs(dur); t = tt(n); return fade(np.sin(TAU*np.cumsum(f*(1+.9*(1-np.exp(-t/.05))))/SR)*decay(n, dur*.7), .002, .02)

# ---------------------------------------------------------------- track: circular mix buffer
class Track:
    def __init__(s, T, seed):
        s.N = secs(T); s.T = s.N/SR; s.rng = np.random.default_rng(seed); s.dry = np.zeros((2, s.N)); s.snd = np.zeros((2, s.N)); s.t = np.arange(s.N)/SR
    def add(s, y, t, g=1., pan=0., send=.35, dry=1.):
        if y.ndim == 1:
            a = (np.clip(pan, -1, 1)+1)*np.pi/4; y = np.stack([y*np.cos(a), y*np.sin(a)])
        elif pan: y = y*np.array([[min(1, 1-pan)], [min(1, 1+pan)]])
        i = int(round(t*SR)) % s.N; y = y*g
        while y.shape[1]:
            m = min(y.shape[1], s.N-i); s.dry[:, i:i+m] += y[:, :m]*dry; s.snd[:, i:i+m] += y[:, :m]*send; y = y[:, m:]; i = 0
    def env(s, pts):
        """periodic smooth automation [(sec,val)]"""
        p = sorted(pts); x = [q[0] for q in p]; v = [q[1] for q in p]
        x = [x[-1]-s.T]+x+[x[0]+s.T]; v = [v[-1]]+v+[v[0]]
        lt = np.arange(0, s.T, .02); i = np.clip(np.searchsorted(x, lt, 'right')-1, 0, len(x)-2); x = np.array(x); v = np.array(v)
        r = (lt-x[i])/np.maximum(1e-6, x[i+1]-x[i]); r = r*r*(3-2*r); y = v[i]*(1-r)+v[i+1]*r
        return np.interp(s.t, np.append(lt, s.T), np.append(y, y[0]))
    def lfo(s, cycles, lo=0., hi=1., ph=None):
        ph = s.rng.uniform(0, 1) if ph is None else ph
        return lo+(hi-lo)*(.5+.5*np.sin(TAU*(round(cycles)*s.t/s.T+ph)))
    def cloud(s, parts):
        """circular drone: every partial (f,amp,bw Hz) is a narrow noise lump, so it breathes and never repeats inside the loop"""
        M = s.N//2+1; out = []
        S = np.zeros((2, M), complex)
        for f, a, bw in parts:
            c = f*s.T; w = max(bw*s.T, .6); lo = int(max(1, c-4*w)); hi = int(min(M-1, c+4*w))+1; b = np.arange(lo, hi)
            if hi <= lo: continue
            m = np.exp(-.5*((b-c)/w)**2); common = s.rng.standard_normal(len(b))+1j*s.rng.standard_normal(len(b))
            for ch in (0, 1):
                z = m*(.7*common+.7*(s.rng.standard_normal(len(b))+1j*s.rng.standard_normal(len(b))))
                S[ch, lo:hi] += a*z/np.sqrt((np.abs(z)**2).sum())*s.N/np.sqrt(2)
        return np.fft.irfft(S, s.N)
    def drone(s, f, n=10, tilt=1.2, bw=.12, det=.0025, inh=0.):
        return s.cloud([(f*k*(1+inh*k*k)*(1+d*s.rng.uniform(.6, 1.4)), k**-tilt*s.rng.uniform(.6, 1.2), bw*(1+.2*k)) for k in range(1, n+1) for d in (-det, det)])
    def noise(s, lo, hi, tilt=0.):
        """circular band noise, unit rms"""
        f = np.fft.rfftfreq(s.N, 1/SR); g = g_hp(lo, 3)(f)*g_lp(hi, 3)(f)*np.maximum(f, 20)**-tilt; g[0] = 0
        c = s.rng.standard_normal((2, len(f)))+1j*s.rng.standard_normal((2, len(f)))
        c[1] = .5*c[0]+.866*c[1]; y = np.fft.irfft(c*g, s.N); return y/np.sqrt((y**2).mean())
    def layer(s, y, g=1., send=.3): 
        y = y*g; s.dry += y; s.snd += y*send
    def ir(s, rt, dark=3500, pre=.02, size=1.):
        n = secs(min(rt*1.3, s.T*.9)); t = tt(n); out = []
        for c in (0, 1):
            x = s.rng.standard_normal(n); y = 0
            for lo, hi, m in [(40, 250, 1.1), (250, 1000, 1.), (1000, 3000, .7), (3000, 9000, .38)]: y = y+bp(x, lo, hi, 1)*10**(-3*t/(rt*m))
            y = lp(y, dark, 1)*(1-np.exp(-t/(.03*size)))
            for _ in range(9):
                i = secs(s.rng.uniform(.006, .09)*size); y[i] += s.rng.uniform(-1, 1)*3
            y = np.concatenate([np.zeros(secs(pre)), y]); out.append(y/np.sqrt((y**2).sum()))
        return np.stack(out)
    def master(s, rt=4., wet=.8, dark=3500, size=1., wob=.0008, drive=.6, hiss=-68, air=9000, low=28, lufs=-18, ceil=-1.5):
        h = s.ir(rt, dark, size=size); H = np.fft.rfft(h, s.N) if h.shape[1] <= s.N else None
        x = s.dry+wet*np.fft.irfft(np.fft.rfft(s.snd)*H, s.N)
        if wob:
            n = np.arange(s.N); d = 0
            for r, a in [(.35, 1.), (.83, .6), (2.1, .25), (6.3, .08)]:
                k = max(1, round(r*s.T)); d = d+a*wob*SR/(TAU*r)*np.sin(TAU*(k*n/s.N+s.rng.random()))
            x = np.stack([map_coordinates(c, [n+d], order=3, mode='grid-wrap') for c in x])
        x = circ_eq(x, lambda f: g_hp(low, 2)(f)*g_lp(air, 1)(f)/(1+.25*np.exp(-((np.log2(np.maximum(f, 1)/3200))/.8)**2)))
        x = tonal(x); x = x/np.sqrt((x**2).mean())*db(-18)
        if drive: x = np.tanh(x*(1+drive*2))/(1+drive*2)
        if hiss: x = x+s.noise(900, 8000)*db(hiss)
        x -= x.mean(1, keepdims=True); return level(x, lufs, ceil, True)

# ---------------------------------------------------------------- loudness
BAL = {31: -13, 63: -4, 125: 0, 250: 0, 500: -2, 1000: -6, 2000: -11, 4000: -18, 8000: -28}
def tonal(x, k=.7):
    """master EQ: pull octave balance towards a warm but audible-on-small-speakers curve"""
    F = (np.abs(np.fft.rfft(x))**2).sum(0); f = np.fft.rfftfreq(x.shape[1], 1/SR); c = np.array(list(BAL)); L = np.array([10*np.log10(F[(f > q/1.414) & (f <= q*1.414)].sum()+1e-9) for q in c])
    d = np.array(list(BAL.values()))-L; g = np.clip(k*(d-d[2:6].mean()), -11, 8); g[-2:] = np.minimum(g[-2:], [6, 4]); print('   eq', dict(zip(c.tolist(), g.round(1).tolist())), flush=True)
    return circ_eq(x, lambda q: db(np.interp(np.log2(np.maximum(q, 15)), np.log2(c), g)))
_k1 = ([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, .73248077421585])
_k2 = ([1, -2, 1], [1, -1.99004745483398, .99007225036621])
def _kw(x):
    if SR != 48000: x = signal.resample_poly(x, 160, 147, axis=-1)
    return signal.lfilter(*_k2, signal.lfilter(*_k1, x))
def lufs(x, momentary_max=False):
    x = np.atleast_2d(x); h = 19200
    if momentary_max: x = np.pad(x, ((0, 0), (secs(.4), secs(.4))))
    y = _kw(x)**2; c = np.cumsum(np.pad(y, ((0, 0), (1, 0))), 1); i = np.arange(0, y.shape[1]-h, 1200 if momentary_max else 4800)
    p = ((c[:, i+h]-c[:, i])/h).sum(0); L = lambda q: -.691+10*np.log10(q+1e-15)
    if momentary_max: return L(p.max())
    q = p[L(p) > -70]
    if not len(q): return -99.
    return L(q[L(q) > L(q.mean())-10].mean())
def limit(x, ceil, circ):
    x = np.atleast_2d(x); c = db(ceil); w = secs(.004)*2+1; m = 'wrap' if circ else 'nearest'
    pk = np.maximum(np.abs(x).max(0), 1e-9); g = np.minimum(1, c/pk); g = -maximum_filter1d(-g, w, mode=m); return x*uniform_filter1d(g, w, mode=m)
def level(x, target, ceil=-1.5, circ=False, maxred=99):
    for _ in range(5):
        g = target-lufs(x, not circ); pk = 20*np.log10(np.abs(x).max()+1e-12); g = min(g, ceil+maxred-pk); x = limit(x*db(g), ceil, circ)
        if abs(g) < .1: break
    return x
def quiet_starts(x, span, k=6):
    """candidate rotations that put the file edge on a calm zero crossing: the codec has no context there"""
    n = secs(span); y = np.roll(x, n, 1)[:, :n]; hf = np.abs(np.diff(y, 2, axis=1, append=0, prepend=0)).max(0); hf[[0, 1, -1, -2]] = 0
    c = uniform_filter1d((y**2).sum(0), 600)**.5+4*np.abs(y).max(0)+20*np.abs(np.gradient(y, axis=1)).max(0)+20*maximum_filter1d(hf, 600); c[:300] = c[-300:] = 9e9
    for _ in range(k):
        i = int(np.argmin(c)); yield np.roll(x, n-i, 1); c[max(0, i-secs(span/25)):i+secs(span/25)] = 9e9
def seam_hf(x):
    """peak above 6 kHz in the 200 samples around the wrap point"""
    y = np.concatenate([x[:, -SR//2:], x[:, :SR//2]], 1); h = np.abs(signal.sosfiltfilt(signal.butter(4, 6000, 'high', fs=SR, output='sos'), y)); return h[:, SR//2-100:SR//2+100].max()
def encode(x, p, q):
    subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', str(len(x)), '-i', '-', '-map_metadata', '-1', '-fflags', '+bitexact', '-c:a', 'libvorbis', '-q:a', str(q), p], input=x.T.astype('<f4').tobytes(), check=True)
def save(kind, name, x, q=5):
    p = os.path.join(ROOT, kind, name+'.ogg'); os.makedirs(os.path.dirname(p), exist_ok=True); x = np.atleast_2d(x); assert np.isfinite(x).all(), name
    if kind != 'sfx':      # keep the rotation whose decoded seam is cleanest
        best = 9
        for y in quiet_starts(x, 1.2 if kind == 'music' else 6):
            t = f'/tmp/_aot_{name}.ogg'; encode(y, t, q); e = seam_hf(load(t))
            if e < best: best, x = e, y
            os.remove(t)
        if not os.path.exists(p+'.import'):      # Godot imports ogg with loop off by default
            open(p+'.import', 'w').write('[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[params]\n\nloop=true\nloop_offset=0\nbpm=0\nbeat_count=0\nbar_beats=4\n')
    encode(x, p, q); print(f'{kind}/{name} {x.shape[1]/SR:.2f}s {os.path.getsize(p)//1024}K', flush=True)
def load(p, ch=2):
    return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', p, '-f', 'f32le', '-'], capture_output=True, check=True).stdout, '<f4').reshape(-1, ch).T
