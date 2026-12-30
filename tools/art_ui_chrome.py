"""Panels, buttons, slots, gauges, HUD chassis. usage: art_ui_chrome.py [group ...]"""
import sys
from art_ui_common import *
S = 4

def ctx(w, h, m=None, seed=1):
    yy, xx = grid(h * S, w * S)
    per = ((h - 2 * m) * S, (w - 2 * m) * S) if m else None
    return yy, xx, dict(period=per, off=(m * S, m * S) if m else (0, 0), seed=seed)

def panel():
    """Window frame: a slim gunmetal rim (12 px) around a dark plate. 9-slice margin stays 32."""
    w = h = 192; yy, xx, k = ctx(w, h, 32, 11)
    d = chbox(yy, xx, 1 * S, 1 * S, (w - 2) * S, (h - 2) * S, 8 * S)
    di = chbox(yy, xx, 12 * S, 12 * S, (w - 24) * S, (h - 24) * S, 4 * S)
    H = 3.6 * S * bevel(d, 3 * S)
    g = chbox(yy, xx, 5.5 * S, 5.5 * S, (w - 11) * S, (h - 11) * S, 6 * S)
    H -= .8 * S * np.exp(-(g / (.5 * S)) ** 2)                     # machined groove
    H -= 5.5 * S * ss(1.0 * S, -1.6 * S, di)                        # recessed centre
    pts = [(x * S, y * S) for x in (7.2, w - 7.2) for y in (7.2, h - 7.2)]
    for i, (x, y) in enumerate(pts): H = rivet(H, yy, xx, x, y, 2.3 * S, slot=.5 + i * 1.1)
    fr = steel(H, rust=.25, base=(62, 62, 58), drips=dripmask(yy, xx, pts, S, .5, 6), S=S, **k)
    k2 = dict(k); k2["seed"] = 31
    ce = steel(H, rust=.05, base=(31, 31, 28), S=S, spec=.10, scr=14, wear=.3, **k2) * .82
    rgb = mix(fr, ce, ss(.8 * S, -.8 * S, di + 1 * S))
    save(down(rgb, ss(.5 * S, -.5 * S, d), S), "panel.png")

def inset():
    w = h = 96; yy, xx, k = ctx(w, h, 16, 21)
    d = rbox(yy, xx, 0, 0, w * S, h * S, 5 * S); di = rbox(yy, xx, 5 * S, 5 * S, (w - 10) * S, (h - 10) * S, 4 * S)
    H = 1.6 * S * bevel(d, 2 * S) - 6 * S * ss(1.6 * S, -2.6 * S, di)
    fr = steel(H, rust=.45, base=(64, 59, 51), S=S, **k)
    k["seed"] = 24; ce = steel(H, rust=.10, base=(24, 22, 19), spec=.06, wear=.2, scr=5, S=S, **k) * .8
    sh = .55 + .45 * ss(0, 9 * S, np.minimum(yy - 6 * S, (xx - 6 * S) * 1.4))
    save(down(mix(fr, ce * sh[..., None], ss(S, -S, di)), ss(.5 * S, -.5 * S, d), S), "panel_inset.png")

def glass(yy, xx, x, y, w, h, r, seed, per=None, off=(0, 0), glow=1.):
    """amber CRT glass colour for a rect; returns rgb"""
    d = rbox(yy, xx, x, y, w, h, r); n = noise(yy.shape, 2 * S, seed, per, off) * .5 + noise(yy.shape, .6 * S, seed + 1, per, off) * .5
    v = ss(0, 26 * S, -d)
    base = mix(C(9, 6, 4), C(27, 17, 7), v * glow)
    scan = .90 + .10 * np.cos(2 * np.pi * yy / (2 * S))
    c = base * (scan * (1 + .05 * n))[..., None]
    rim = np.exp(-((d + 1.6 * S) / (1.1 * S)) ** 2) * ss(.2, -1, ((yy - y) / h + (xx - x) / w - 1))
    c = c + C(255, 190, 110) * (rim * .10)[..., None]
    return c, d

def screen():
    w = h = 128; yy, xx, k = ctx(w, h, 20, 41)
    d = rbox(yy, xx, 0, 0, w * S, h * S, 7 * S); di = rbox(yy, xx, 9 * S, 9 * S, (w - 18) * S, (h - 18) * S, 8 * S)
    H = 3 * S * bevel(d, 3 * S) - 4.5 * S * ss(1.4 * S, -3 * S, di) - .8 * S * np.exp(-((di - 4.6 * S) / (.5 * S)) ** 2)
    pts = [(x * S, y * S) for x in (6, w - 6) for y in (6, h - 6)]
    for i, (x, y) in enumerate(pts): H = rivet(H, yy, xx, x, y, 2.5 * S, slot=i * .9 + .4)
    fr = steel(H, rust=.40, base=(58, 54, 46), S=S, **k)
    gl, dg = glass(yy, xx, 9 * S, 9 * S, (w - 18) * S, (h - 18) * S, 8 * S, 5, k["period"], k["off"])
    rub = ss(1 * S, -.4 * S, di) * ss(-3.4 * S, -2 * S, di)
    fr = mix(fr, fr * .28, rub)
    save(down(mix(fr, gl, ss(-2 * S, -3 * S, di)), ss(.5 * S, -.5 * S, d), S), "screen.png")

def tooltip():
    w = h = 64; yy, xx, k = ctx(w, h, 10, 51)
    d = chbox(yy, xx, 0, 0, w * S, h * S, 4 * S); di = chbox(yy, xx, 4 * S, 4 * S, (w - 8) * S, (h - 8) * S, 3 * S)
    H = 1.8 * S * bevel(d, 1.6 * S) - 1.8 * S * ss(.8 * S, -.8 * S, di)
    fr = steel(H, rust=.42, base=(96, 82, 58), S=S, scr=6, **k)
    ce = C(22, 19, 15) * (1 + .05 * noise(yy.shape, S, 3, k["period"], k["off"]))[..., None]
    ce = ce + C(*AMBER) * (.22 * np.exp(-((di + 1.2 * S) / (.45 * S)) ** 2))[..., None]
    save(down(mix(fr, ce, ss(.5 * S, -.5 * S, di)), ss(.5 * S, -.5 * S, d) * mix(1., .96, ss(S, -S, di)[..., None])[..., 0], S), "tooltip.png")

def key(w, h, m, seed, base, press=0., rust=.3, light=1., led=None, spec=.25, sock=True, bottom=True, texk=None):
    yy, xx, k = ctx(w, h, m, seed); k.update(period=(h * S, (w - 2 * m) * S), off=(0, m * S))   # short parts: tile only sideways
    d = rbox(yy, xx, 0, 0, w * S, h * S, 4.5 * S)
    y0 = 3 + press; hh = h - 6 - (0 if press else 1)
    dc = rbox(yy, xx, 3 * S, y0 * S, (w - 6) * S, hh * S, 3.5 * S)
    H = 1.2 * S * bevel(d, 1.2 * S) - 3 * S * ss(1.0 * S, 0, dc)
    H += (5.2 - press * 1.6) * S * bevel(dc, 4.2 * S) - 1.0 * S * ss(-3 * S, -(h * .5) * S, dc)   # dished cap
    fr = steel(H, rust=.4, base=(40, 37, 33), S=S, scr=0, **k)
    k["seed"] = seed + 50
    cap = steel(H, rust=rust + .14, drips=-2.4 * ss(-2 * S, -7 * S, dc), base=base, S=S, spec=spec, scr=10, **k) * light
    rgb = mix(fr, cap, ss(.4 * S, -.6 * S, dc))
    if led is not None:
        e = np.exp(-((dc - .5 * S) / (1.0 * S)) ** 2); rgb = rgb + C(*AMBER) * (led * e)[..., None]
        rgb = rgb + C(*AMBER) * (led * .10 * np.exp(-np.maximum(-dc, 0) / (5 * S)) * (dc < 0))[..., None]
    if press: rgb = rgb * (1 - .45 * np.exp(-np.maximum(yy - 3 * S, 0) / (4 * S)) * (dc < S))[..., None]
    return rgb, ss(.5 * S, -.5 * S, d), yy, xx

def buttons():
    b = (108, 98, 80)
    for n, kw in dict(normal=dict(base=b, light=.92), hover=dict(base=(134, 116, 84), light=1.06, led=.62), pressed=dict(base=(96, 82, 60), press=1.6, light=.80, led=.22),
                      disabled=dict(base=(58, 56, 52), light=.72, spec=.08, rust=.42)).items():
        rgb, a, *_ = key(96, 40, 12, 61, **({"rust": .16} | kw)); save(down(rgb, a, S), f"button_{n}.png")

def tabs():
    for n, on in (("on", 1), ("off", 0)):
        w, h, m = 96, 36, 12; yy, xx, k = ctx(w, h, m, 71); k.update(period=(h * S, (w - 2 * m) * S), off=(0, m * S))
        t = 0 if on else 4
        d = rbox(yy, xx, 0, t * S, w * S, (h + 20) * S, 6 * S); di = rbox(yy, xx, 4 * S, (t + 4) * S, (w - 8) * S, (h + 20) * S, 4 * S)
        H = 3 * S * bevel(d, 3 * S) - (1.4 if on else 2.2) * S * ss(.9 * S, -.9 * S, di)
        rgb = steel(H, drips=-1.6 * ss(-3 * S, -8 * S, di), rust=.34 if on else .48, base=(112, 98, 72) if on else (56, 52, 46), S=S, scr=10, **k) * (1. if on else .78)
        if on:
            e = np.exp(-((yy - 5.8 * S) / (.8 * S)) ** 2) * ss(9 * S, 14 * S, xx) * ss((w - 9) * S, (w - 14) * S, xx)
            rgb += C(*AMBER) * (e * .9)[..., None] + C(*AMBER) * (.10 * np.exp(-np.abs(yy - 6 * S) / (6 * S)))[..., None]
        else: rgb = rgb * mix(1., .55, ss((h - 8) * S, h * S, yy)[..., None])
        save(down(rgb, ss(.5 * S, -.5 * S, d), S), f"tab_{n}.png")

def slots():
    w = h = 72
    for n in ("slot", "slot_hover", "slot_selected"):
        yy, xx, k = ctx(w, h, None, 81)
        d = chbox(yy, xx, 0, 0, w * S, h * S, 5 * S); di = rbox(yy, xx, 5 * S, 5 * S, (w - 10) * S, (h - 10) * S, 3 * S)
        H = 2.6 * S * bevel(d, 2 * S) - 6 * S * ss(1.2 * S, -2.4 * S, di)
        pts = [(x * S, y * S) for x in (4.2, w - 4.2) for y in (4.2, h - 4.2)]
        for x, y in pts: H = rivet(H, yy, xx, x, y, 1.9 * S)
        fb = {"slot": (70, 64, 55), "slot_hover": (112, 96, 68), "slot_selected": (150, 112, 54)}[n]
        fr = steel(H, rust=.44 if n == "slot" else .28, base=fb, S=S, **k)
        k["seed"] = 84; ce = steel(H, rust=.12, base=(34, 31, 27), spec=.06, wear=.2, scr=6, S=S, **k) * .85
        r = np.hypot(xx - w * S / 2, yy - h * S * .55) / (w * S / 2)
        ce = ce * (1.15 - .45 * np.clip(r, 0, 1.3))[..., None] * (.5 + .5 * ss(0, 8 * S, yy - 5 * S))[..., None]
        g = {"slot": 0, "slot_hover": .10, "slot_selected": .26}[n]
        ce = ce + C(*AMBER) * (g * ss(1.35, .3, r) + g * 1.3 * np.exp(-np.maximum(-di, 0) / (3 * S)))[..., None]
        rgb = mix(fr, ce, ss(.8 * S, -.8 * S, di))
        if n == "slot_selected": rgb = rgb + C(*AMBER) * (.85 * np.exp(-((di + .2 * S) / (.8 * S)) ** 2))[..., None]
        save(down(rgb, ss(.5 * S, -.5 * S, d), S), n + ".png")

def lampglow(yy, xx, cx, cy, r, col, on):
    d = np.hypot(xx - cx, yy - cy) / r; col = C(*col)
    b = mix(col * .18, col, ss(1.05, .1, d) * (1 if on else .25))
    if on: b = b + (1, .95, .75) * (ss(.6, 0, d) * .75)[..., None]
    hl = np.exp(-(((xx - cx + .35 * r) / (.28 * r)) ** 2 + ((yy - cy + .42 * r) / (.20 * r)) ** 2)); b = b + (hl * (.7 if on else .38))[..., None]
    fac = .5 + .5 * np.cos(np.arctan2(yy - cy, xx - cx) * 6); b = b * (.86 + .14 * fac * ss(.3, .9, d))[..., None]
    b = b + col * (.35 * np.exp(-(((xx - cx - .35 * r) / (.4 * r)) ** 2 + ((yy - cy - .5 * r) / (.25 * r)) ** 2)) * (1 if on else .4))[..., None]
    return b, d

def small():
    # toggle switches
    for on in (1, 0):
        w, h = 64, 32; yy, xx, k = ctx(w, h, None, 91)
        d = rbox(yy, xx, 0, 0, w * S, h * S, 5 * S); sl = rbox(yy, xx, 12 * S, 10 * S, 40 * S, 12 * S, 6 * S)
        H = 2.4 * S * bevel(d, 2 * S) - 5 * S * ss(.8 * S, -1.2 * S, sl)
        for x in (6, w - 6): H = rivet(H, yy, xx, x * S, 16 * S, 2.4 * S, slot=.7 + x)
        rgb = steel(H, rust=.38, base=(74, 68, 58), S=S, scr=14, **k); rgb = mix(rgb, rgb * .22, ss(.4 * S, -.6 * S, sl))
        led = np.exp(-(rbox(yy, xx, 14 * S if on else 32 * S, 12.5 * S, 18 * S, 7 * S, 3 * S).clip(0) / (1.1 * S)) ** 2)
        rgb += (C(*AMBER) * .85 if on else C(80, 26, 16) * .5) * (led * (sl < 0))[..., None]
        cx = 42 if on else 22
        dk = np.hypot(xx - cx * S, yy - 16 * S); shw = np.exp(-(np.hypot(xx - (cx + 1.5) * S, yy - 18.5 * S) / (10 * S)) ** 6)
        rgb *= (1 - .6 * shw)[..., None]
        Hk = 5 * S * bevel(dk - 9.5 * S, 4 * S) + 2.2 * S * bevel(dk - 5 * S, 2.5 * S) + .5 * S * np.cos(np.arctan2(yy - 16 * S, xx - cx * S) * 18) * ss(6 * S, 8 * S, dk)
        kn = steel(Hk, rust=.12, base=(150, 136, 108), S=S, scr=6, seed=95, spec=.45)
        rgb = mix(rgb, kn, ss(9.8 * S, 9.1 * S, dk)); save(down(rgb, ss(.5 * S, -.5 * S, d), S), f"switch_{'on' if on else 'off'}.png")
    # checkboxes
    for on in (1, 0):
        w = 28; yy, xx, k = ctx(w, w, None, 101)
        d = rbox(yy, xx, 0, 0, w * S, w * S, 4 * S); di = rbox(yy, xx, 5 * S, 5 * S, 18 * S, 18 * S, 2 * S)
        H = 2.4 * S * bevel(d, 2 * S) - 4 * S * ss(.8 * S, -1.6 * S, di)
        rgb = steel(H, rust=.35, base=(82, 75, 62), S=S, scr=6, **k); rgb = mix(rgb, C(16, 11, 7) + rgb * .15, ss(.6 * S, -.8 * S, di))
        if on:
            im = Image.new("L", (w * S, w * S)); ImageDraw.Draw(im).line([(8.5 * S, 14 * S), (12.5 * S, 18.5 * S), (20 * S, 8.5 * S)], fill=255, width=int(3 * S), joint="curve")
            m = G(np.asarray(im) / 255., .5 * S); rgb = rgb + C(*AMBER) * (G(m, 2 * S) * .8)[..., None]; rgb = mix(rgb, C(255, 206, 120), m)
        save(down(rgb, ss(.5 * S, -.5 * S, d), S), f"checkbox_{'on' if on else 'off'}.png")
    # slider grabber
    w, h = 20, 28; yy, xx, k = ctx(w, h, None, 111); d = rbox(yy, xx, S, S, (w - 2) * S, (h - 2) * S, 4 * S)
    H = 5 * S * bevel(d, 4 * S) + .9 * S * np.cos((yy / S - 14) * 2 * np.pi / 3.2) * ss(-3 * S, -4.5 * S, d) * (np.abs(yy / S - 14) > 2.4)
    rgb = steel(H, rust=.18, base=(140, 124, 94), S=S, scr=4, spec=.4, **k)
    ln = ss(1.1 * S, .6 * S, np.abs(yy - 14 * S)) * ss(-2.5 * S, -3.5 * S, d); rgb = mix(rgb, C(255, 176, 66), ln)
    save(down(rgb, ss(.5 * S, -.5 * S, d), S), "slider_grabber.png")
    w, h = 14, 32; yy, xx, k = ctx(w, h, 4, 121); d = rbox(yy, xx, S, S, (w - 2) * S, (h - 2) * S, 2.5 * S)
    save(down(steel(3 * S * bevel(d, 3 * S), rust=.22, base=(112, 98, 76), S=S, scr=3, **k), ss(.5 * S, -.5 * S, d), S), "scroll_grabber.png")
    # progress bars
    w, h, m = 64, 18, 5; yy, xx, k = ctx(w, h, m, 131); d = rbox(yy, xx, 0, 0, w * S, h * S, 3.5 * S); di = rbox(yy, xx, 3 * S, 3 * S, (w - 6) * S, (h - 6) * S, 2 * S)
    H = 1.8 * S * bevel(d, 1.6 * S) - 4 * S * ss(.7 * S, -1.2 * S, di); rgb = steel(H, rust=.35, base=(78, 71, 60), S=S, scr=3, **k)
    rgb = mix(rgb, C(14, 11, 9) + rgb * .12, ss(.5 * S, -.7 * S, di)); save(down(rgb, ss(.5 * S, -.5 * S, d), S), "progress_bg.png")
    for n, c in dict(red=(176, 38, 24), amber=(236, 150, 44), green=(110, 158, 52), blue=(66, 122, 150)).items():
        c = C(*c); d3 = rbox(yy, xx, 3.4 * S, 3.4 * S, (w - 6.8) * S, (h - 6.8) * S, 1.8 * S); t = (yy / S - 3) / (h - 6)
        v = .55 + .75 * np.exp(-((t - .32) / .2) ** 2) - .25 * ss(.6, 1, t)
        nn = noise(yy.shape, 1.2 * S, 7, k["period"], k["off"]); rgb = c * (v * (1 + .05 * nn))[..., None] + (1, .9, .7) * (.22 * np.exp(-((t - .22) / .07) ** 2))[..., None]
        save(down(rgb, ss(.5 * S, -.5 * S, d3), S), f"progress_fill_{n}.png")
    # jewel lamps
    for on in (1, 0):
        w = 22; yy, xx, k = ctx(w, w, None, 141); r = np.hypot(xx - 11 * S, yy - 11 * S)
        H = 3 * S * bevel(r - 10.4 * S, 2.4 * S) - 3 * S * ss(8 * S, 7 * S, r)
        rgb = steel(H, rust=.25, base=(120, 108, 84), S=S, scr=0, **k)
        b, _ = lampglow(yy, xx, 11 * S, 11 * S, 7.2 * S, (150, 226, 60) if on else (70, 84, 34), on)
        rgb = mix(rgb, b, ss(7.4 * S, 6.8 * S, r))
        if on: rgb = rgb + C(150, 226, 60) * (.35 * np.exp(-((r - 7.5 * S) / (2.5 * S)) ** 2))[..., None]
        save(down(rgb, ss(10.8 * S, 10.2 * S, r), S), f"ap_lamp_{'on' if on else 'off'}.png")

def gauge():
    w = 110; c = 55 * S; yy, xx, k = ctx(w, w, None, 151); r = np.hypot(xx - c, yy - c) / S
    ang = np.degrees(np.arctan2(xx - c, -(yy - c)))    # 0 = up, clockwise
    H = 5 * S * bevel((r - 54) * S, 5 * S) - 7 * S * ss(46.5, 43.5, r)
    for a in (45, 135, 225, 315): H = rivet(H, yy, xx, c + 50 * S * np.sin(np.radians(a)), c + 50 * S * np.cos(np.radians(a)), 2.1 * S, slot=a)
    rgb = steel(H, rust=.42, base=(86, 78, 64), S=S, scr=20, **k)
    n = fbm(yy.shape, 7 * S, 152); f = noise(yy.shape, S, 153)
    face = C(206, 186, 142) * (1 + .05 * n + .02 * f)[..., None]
    face = mix(face, C(112, 74, 36), ss(.6, 2.2, n) * .5); face = mix(face, C(96, 66, 36), ss(30, 46, r) * .5)
    ink = np.zeros(yy.shape); col = np.zeros(rgb.shape); cm = np.zeros(yy.shape)
    ring = ss(33.2, 33.8, r) * ss(39.8, 39.2, r)
    for a0, a1, cc in ((-120, -60, (150, 36, 22)), (-60, 20, (200, 134, 40)), (20, 120, (92, 122, 48))):
        m = ring * ((ang >= a0) & (ang < a1)); col += C(*cc) * m[..., None]; cm += m
    face = mix(face, col / np.maximum(cm, 1e-3)[..., None] * (1 + .06 * n)[..., None], cm * .9 * ss(2.6, 1.2, np.abs(n + .3 * f)))
    for i in range(25):
        a = np.radians(-120 + i * 10); M = i % 6 == 0; u = (xx - c) * np.sin(a) - (yy - c) * np.cos(a); v = np.abs((xx - c) * np.cos(a) + (yy - c) * np.sin(a))
        ink = np.maximum(ink, ss((1.0 if M else .55) * S, (.6 if M else .3) * S, v) * ss(28 * S if M else 32.5 * S, 28.6 * S if M else 33 * S, u) * (u < 40 * S))
    face = mix(face, C(26, 18, 12), ink * .9)
    sh = np.exp(-np.maximum(44.5 - np.hypot(xx / S - 57.5, yy / S - 59), 0) / 5); face = face * (1 - .72 * sh)[..., None] * .86
    rgb = mix(rgb, face, ss(44.8, 44, r))
    hl = ss(43, 40, r) * ss(48, 52, np.hypot(xx / S - 74, yy / S - 90)); rgb = rgb + (1, .95, .85) * (hl * .075)[..., None]
    save(down(rgb, ss(54.6, 53.8, r), S), "gauge.png")
    # needle: pointing up, pivot in the centre
    dx = (xx - c) / S; y = (c - yy) / S; hw = np.interp(y, [-13, -12, -6, 0, 36, 38.5], [1.2, 2.4, 2.0, 1.7, .55, 0], left=-1, right=-1)
    dn = np.abs(dx) - hw; a = ss(.35, -.15, dn) * (y > -13) * (y < 38.5)
    alb = mix(C(30, 20, 15), C(196, 44, 22), ss(20, 21, y)); alb = alb * (1.25 - .5 * ss(-.4, .4, dx))[..., None]
    Hh = 4 * S * bevel((r - 6) * S, 3 * S); hub = steel(rivet(Hh, yy, xx, c, c, 2.4 * S, slot=.6), seed=161, rust=.15, base=(110, 96, 70), S=S, scr=0, spec=.4)
    hm = ss(6.1, 5.6, r); rgb = mix(alb, hub, hm); a = np.maximum(a, hm)
    s = np.exp(-np.maximum(np.maximum(np.abs(dx - 1.6) - np.maximum(hw, .3), 0), 0) ** 2 / 2) * (y > -14) * (y < 37) * .35; s = np.maximum(s, .4 * ss(8.5, 5, np.hypot(dx - 1.2, y + 1.8)))
    A = a + s * (1 - a); rgb = rgb * (a / np.maximum(A, 1e-4))[..., None]; save(down(rgb, A, S), "needle.png")

def hud():
    global S; S0, S = S, 3
    W, Hh = 1600, 150; yy, xx = grid(Hh * S, W * S); X, Y = xx / S, yy / S
    wells = [(16, 14, 250, 122, 0), (282, 14, 420, 122, 1), (718, 14, 300, 122, 0), (1034, 14, 280, 34, 0), (1034, 56, 280, 80, 0), (1330, 14, 254, 122, 0)]
    # chassis outline: stepped top edge (housings around the outer blocks stand higher), chamfered corners
    top = np.interp(X, [0, 8, 268, 276, 706, 714, 1022, 1030, 1318, 1326, 1592, 1600], [10, 1, 1, 5, 5, 1, 1, 5, 5, 1, 1, 10])
    d = np.maximum.reduce([(top - Y), Y - 149.5, .5 - X, X - 1599.5, (Y - X - 144) * .7, (Y + X - 1744) * .7]) * S
    H = 5 * S * bevel(d, 3.5 * S)
    for x in (274, 710, 1026, 1322): H -= 1.8 * S * np.exp(-((X - x) / .55) ** 2)      # seams between modules
    dw = np.full(yy.shape, 1e9)
    for x, y, w, h, g in wells:
        q = rbox(yy, xx, x * S, y * S, w * S, h * S, 5 * S); dw = np.minimum(dw, q)
    H += 1.5 * S * ss(4.2 * S, 2.6 * S, dw) * ss(-.5, .5, dw)                 # raised bezel around wells
    H -= 8 * S * ss(.6 * S, -2.6 * S, dw)
    pts = []
    for x, y, w, h, g in wells:
        if h > 40: pts += [(x + 6, y - 7.2), (x + w - 6, y - 7.2), (x + 6, y + h + 7.4), (x + w - 6, y + h + 7.4)]
    pts += [(x, 143.4) for x in (90, 141, 192, 360, 626, 790, 948, 1104, 1244, 1390, 1524)]
    for i, (x, y) in enumerate(pts): H = rivet(H, yy, xx, x * S, y * S, 2.7 * S, slot=(i * 1.3) if i % 2 == 0 else None)
    # vertical bolts in the seams
    sp = [(x, y) for x in (274, 710, 1026, 1322) for y in (24, 126)]
    # engraved plates
    F = "BarlowCondensed-SemiBold.ttf"
    plates = [(492, 143.2, 92, "NACHRICHTEN  ·  LOG"), (868, 143.2, 74, "WAFFE  ·  ARM"), (1174, 143.2, 96, "KONTROLLE  ·  TYP 7"), (1457, 143.2, 92, "DRUCK  ·  STRAHLUNG"),
              (141, 7.4, 78, "ZUSTAND  ·  VITA"), (868, 7.4, 108, "EISENHEIMER WERKE 1961")]
    pm = np.zeros(yy.shape)
    for x, y, w, t in plates: pm = np.maximum(pm, ss(.4 * S, -.4 * S, rbox(yy, xx, (x - w / 2) * S, (y - 4.6) * S, w * S, 9.2 * S, 1.5 * S)))
    tx = textmask(yy.shape, [(x, y - .3, t, 8.2, F) for x, y, w, t in plates], S)
    H = mix(H[..., None], np.full(H.shape + (1,), 5.9 * S), pm)[..., 0] - tx * .5 * S
    dr = dripmask(yy, xx, [(x * S, y * S) for x, y in pts], S, .7, 5)
    rgb = steel(H, seed=201, rust=.50, base=(80, 74, 62), S=S, drips=dr - 2 * pm, scr=420)
    # olive paint remains on two modules
    n = fbm(yy.shape, 7 * S, 211) + .5 * fbm(yy.shape, 1.5 * S, 215)
    pa = ss(.1, .5, n + .3) * (((X > 276) & (X < 706)) | ((X > 1030) & (X < 1318))) * (dw > 0) * (1 - pm)
    rgb = mix(rgb, rgb * C(150, 165, 112) * 1.5, pa * .75)
    brass = steel(H, seed=221, rust=.05, base=(132, 104, 56), S=S, scr=90, spec=.35)
    rgb = mix(rgb, brass, pm); rgb = mix(rgb, C(24, 16, 9), tx * .85)
    # warning stripes (chipped)
    for x0, x1, y0, y1 in ((20, 74, 139.5, 147), (1540 - 14, 1580, 139.5, 147), (286, 352, 7.0, 10.6), (634, 698, 7.0, 10.6), (1040, 1100, 7.0, 10.6), (1250, 1310, 7.0, 10.6)):
        m = ((X > x0) & (X < x1) & (Y > y0) & (Y < y1)) * ss(-.9, -.4, n + .2)
        for px, py in pts: m = m * (np.hypot(X - px, Y - py) > 3.6)
        st = ss(-.12, .12, np.sin((X + Y) * 2 * np.pi / 11)); lum = rgb.mean(-1, keepdims=True) / .27
        rgb = mix(rgb, mix(C(30, 26, 22), C(196, 140, 34), st) * np.clip(lum, .3, 1.7) * .8, m * .85)
    # wells
    wn = fbm(yy.shape, 8 * S, 231) * .5 + noise(yy.shape, .8 * S, 235) * .3
    for x, y, w, h, g in wells:
        q = rbox(yy, xx, x * S, y * S, w * S, h * S, 5 * S)
        ins = C(25, 22, 19) * (1 + .10 * wn)[..., None]
        ins = ins * (.42 + .58 * ss(0, 9 * S, np.minimum(yy - y * S, (xx - x * S) * 1.5)))[..., None]
        ins = ins + C(150, 120, 80) * (.16 * np.exp(-((q + 2.2 * S) / (.8 * S)) ** 2) * ss(.9, 1.3, (Y - y) / h + (X - x) / w * .4))[..., None]
        if g:
            gl, _ = glass(yy, xx, (x + 4) * S, (y + 4) * S, (w - 8) * S, (h - 8) * S, 7 * S, 241)
            ins = mix(ins * .6, gl, ss(-3.5 * S, -4.5 * S, q))
        rgb = mix(rgb, ins, ss(-.4 * S, -1.8 * S, q))
    # armoured cables running in the seams
    a = ss(.4 * S, -.4 * S, d)
    for sx in (274, 1026, 1322):
        cx = sx + 1.0 * np.sin(Y / 15 + sx); dc = (X - cx) / 3.1
        m = ss(1.05, .9, np.abs(dc)) * ss(28, 29, Y) * ss(122, 121, Y); shd = np.exp(-(np.maximum(np.abs(X - cx - 1.6) - 2.6, 0) / 1.2) ** 2) * ss(28, 30, Y) * ss(124, 122, Y)
        rgb = rgb * (1 - .6 * shd)[..., None]
        ri = .5 + .5 * np.cos((Y + dc * .8) * 2 * np.pi / 2.6); v = np.sqrt(np.clip(1 - dc ** 2, 0, 1)) * (.35 + .75 * ri) * (1.15 - .55 * dc)
        rgb = mix(rgb, (C(118, 84, 48) if sx != 1026 else C(96, 92, 84)) * v[..., None], m)
    Hc = np.zeros(yy.shape); cm = np.zeros(yy.shape)
    for x, y in sp:
        q = rbox(yy, xx, (x - 4.6) * S, (y - 5) * S, 9.2 * S, 10 * S, 1.5 * S); Hc += 3 * S * bevel(q, 1.5 * S) * (q < 0); Hc = rivet(Hc, yy, xx, x * S, y * S, 2.2 * S, slot=x + y); cm = np.maximum(cm, ss(.4 * S, -.4 * S, q))
    rgb = mix(rgb, steel(Hc, seed=251, rust=.35, base=(96, 88, 72), S=S, scr=60), cm)
    save(down(rgb, a, S), "hud_bar.png"); S = S0

def glass_green(yy, xx, x, y, w, h, r, seed, glow=1.):
    """dark green phosphor glass for a rect; returns rgb and its sdf"""
    d = rbox(yy, xx, x, y, w, h, r); n = noise(yy.shape, 2 * S, seed) * .5 + noise(yy.shape, .6 * S, seed + 1) * .5
    v = ss(0, 30 * S, -d)
    base = mix(C(3, 8, 5), C(8, 25, 15), v * glow)
    scan = .91 + .09 * np.cos(2 * np.pi * yy / (2 * S))
    c = base * (scan * (1 + .05 * n))[..., None]
    rim = np.exp(-((d + 1.5 * S) / (1.0 * S)) ** 2) * ss(.2, -1, ((yy - y) / h + (xx - x) / w - 1))
    return c + C(120, 255, 170) * (rim * .07)[..., None], d

HUD2_W, HUD2_H = 1296, 104
HUD2_WELLS = [(8, 9, 326, 86, 1), (342, 9, 362, 86, 1), (712, 9, 240, 86, 1), (960, 9, 328, 26, 0), (960, 39, 328, 56, 0)]
def hud2():
    """Compact console: 1296x104, three green screens (vitals, log, weapon), action point strip, key field."""
    global S; S0, S = S, 3
    W, Hh = HUD2_W, HUD2_H; yy, xx = grid(Hh * S, W * S); X, Y = xx / S, yy / S
    d = np.maximum.reduce([.5 - Y, Y - (Hh + 2), .5 - X, X - (W - .5), (9 - X - Y) * .7071, (X - Y - (W - 9)) * .7071]) * S
    H = 4 * S * bevel(d, 3 * S)
    seams = (338, 708, 956)
    for x in seams: H -= 1.5 * S * np.exp(-((X - x) / .5) ** 2)
    dw = np.full(yy.shape, 1e9)
    for x, y, w, h, g in HUD2_WELLS: dw = np.minimum(dw, rbox(yy, xx, x * S, y * S, w * S, h * S, 4 * S))
    H += 1.1 * S * ss(3.2 * S, 1.8 * S, dw) * ss(-.5, .5, dw)                 # thin raised bezel
    H -= 7 * S * ss(.5 * S, -2.2 * S, dw)
    pts = [(x, y) for x in seams for y in (4.6, Hh - 4.6)] + [(4.8, Hh - 4.6), (W - 4.8, Hh - 4.6)]
    for i, (x, y) in enumerate(pts): H = rivet(H, yy, xx, x * S, y * S, 2.0 * S, slot=i * 1.7 + .3)
    rgb = steel(H, seed=311, rust=.24, base=(60, 61, 58), S=S, scr=260, spec=.34, grime=.6)
    # a worn brass strip along the top edge
    strip = ss(.5, .0, np.abs(Y - 4.3) - 1.1) * (X > 16) * (X < W - 16)
    for x in seams: strip = strip * (np.abs(X - x) > 7)
    n = fbm(yy.shape, 5 * S, 321)
    brass = steel(H, seed=331, rust=.04, base=(120, 96, 52), S=S, scr=120, spec=.4)
    rgb = mix(rgb, brass, strip * (.55 + .25 * ss(-.6, .6, n)))
    wn = fbm(yy.shape, 8 * S, 341) * .5 + noise(yy.shape, .8 * S, 345) * .3
    for i, (x, y, w, h, g) in enumerate(HUD2_WELLS):
        q = rbox(yy, xx, x * S, y * S, w * S, h * S, 4 * S)
        ins = C(15, 17, 15) * (1 + .10 * wn)[..., None]
        ins = ins * (.45 + .55 * ss(0, 7 * S, np.minimum(yy - y * S, (xx - x * S) * 1.5)))[..., None]
        ins = ins + C(120, 150, 120) * (.13 * np.exp(-((q + 2.0 * S) / (.7 * S)) ** 2) * ss(.9, 1.3, (Y - y) / h + (X - x) / w * .4))[..., None]
        if g:
            gl, _ = glass_green(yy, xx, (x + 3) * S, (y + 3) * S, (w - 6) * S, (h - 6) * S, 5 * S, 351 + i)
            ins = mix(ins * .6, gl, ss(-2.6 * S, -3.4 * S, q))
        rgb = mix(rgb, ins, ss(-.4 * S, -1.6 * S, q))
    save(down(rgb, ss(.4 * S, -.4 * S, d), S), "hud_bar2.png"); S = S0

GROUPS = dict(panel=panel, inset=inset, screen=screen, tooltip=tooltip, buttons=buttons, tabs=tabs, slots=slots, small=small, gauge=gauge, hud=hud, hud2=hud2)
def preview(out):
    im = Image.new("RGB", (1400, 760), (52, 48, 42)); 
    def np9(n, x, y, w, h, m):
        s = Image.open(f"{OUT}/{n}.png"); W, Hh = s.size; r = Image.new("RGBA", (w, h))
        for (sx0, sx1, dx0, dx1) in ((0, m, 0, m), (m, W - m, m, w - m), (W - m, W, w - m, w)):
            for (sy0, sy1, dy0, dy1) in ((0, m, 0, m), (m, Hh - m, m, h - m), (Hh - m, Hh, h - m, h)):
                r.paste(s.crop((sx0, sy0, sx1, sy1)).resize((dx1 - dx0, dy1 - dy0), Image.BILINEAR), (dx0, dy0))
        im.paste(r, (x, y), r)
    def p(n, x, y): s = Image.open(f"{OUT}/{n}.png"); im.paste(s, (x, y), s)
    np9("panel", 10, 10, 560, 420, 32); np9("panel_inset", 50, 50, 200, 160, 16); np9("screen", 270, 50, 260, 160, 20); np9("tooltip", 270, 230, 200, 80, 10)
    d = ImageDraw.Draw(im); f = font("BarlowCondensed-SemiBold.ttf", 22)
    for i, b in enumerate(("normal", "hover", "pressed", "disabled")):
        np9("button_" + b, 600, 10 + 50 * i, 190, 42, 12); d.text((695, 31 + 50 * i), "END TURN", fill=(28, 18, 8) if i < 3 else (90, 86, 78), font=f, anchor="mm"); p("button_" + b, 810, 10 + 50 * i)
    np9("tab_on", 600, 230, 130, 36, 12); np9("tab_off", 730, 230, 130, 36, 12)
    for i, s in enumerate(("slot", "slot_hover", "slot_selected")): p(s, 600 + 80 * i, 280)
    for i, s in enumerate(("switch_on", "switch_off", "checkbox_on", "checkbox_off", "slider_grabber", "ap_lamp_on", "ap_lamp_off")): p(s, 850 + i % 2 * 70, 280 + i // 2 * 36)
    np9("scroll_grabber", 1000, 280, 14, 90, 4); np9("progress_bg", 1030, 280, 200, 18, 5)
    for i, c in enumerate(("red", "amber", "green", "blue")): np9("progress_bg", 1030, 305 + 24 * i, 200, 18, 5); np9("progress_fill_" + c, 1030, 305 + 24 * i, 150 - i * 20, 18, 5)
    g = Image.open(f"{OUT}/gauge.png"); im.paste(g, (950, 10), g); n = Image.open(f"{OUT}/needle.png").rotate(40, Image.BICUBIC); im.paste(g, (1080, 10), g); im.paste(n, (1080, 10), n); im.paste(Image.open(f"{OUT}/needle.png"), (1210, 10), Image.open(f"{OUT}/needle.png"))
    h = Image.open(f"{OUT}/hud_bar.png"); im.paste(h.crop((0, 0, 1000, 150)), (0, 440), h.crop((0, 0, 1000, 150))); h2 = h.crop((600, 0, 1600, 150)); im.paste(h2, (0, 600), h2); im.save(out)
if __name__ == "__main__":
    for g in sys.argv[1:] or GROUPS: GROUPS[g]()
    preview("/tmp/ui_prev.png")
