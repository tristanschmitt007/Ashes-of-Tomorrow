"""Footsteps from real recordings (Kenney "Impact Sounds" and "RPG Audio", both CC0, www.kenney.nl).
Cuts every recording to the step itself, evens out the loudness and writes assets/audio/sfx/step_<surface><n>.ogg.
usage: python tools/audio_steps.py [--src /tmp/lead/steps] [--only surface,...]
The recordings are fetched once into <src>/kenney and <src>/rpg (public mirrors of the two packs); needs ffmpeg."""
import os, sys, subprocess, urllib.request, wave, argparse
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "sfx")
MIRROR = {"kenney": "https://raw.githubusercontent.com/Gyrth/SketchyRenderer/master/Sounds/",
          "rpg": "https://raw.githubusercontent.com/CodingQuests/2D-Roguelike-Tutorial-youtube/main/Assets/Audio/"}
SR = 44100
def K(name, n=5): return [("kenney", "%s_%03d" % (name, i)) for i in range(n)]
def R(*ids): return [("rpg", "footstep%02d" % i) for i in ids]
# surface: (recordings, optional second layer mixed under them, gain of that layer, loudness, longest length in s)
SURFACES = {
    "concrete": (K("footstep_concrete"), None, 0.0, 1.00, 0.20),
    "wood":     (K("footstep_wood"), None, 0.0, 0.90, 0.28),
    "carpet":   ([("kenney", "footstep_carpet_000"), ("kenney", "footstep_carpet_001"), ("kenney", "footstep_carpet_003")], None, 0.0, 0.70, 0.18),
    "grass":    (K("footstep_grass"), None, 0.0, 0.85, 0.40),
    "snow":     (K("footstep_snow"), None, 0.0, 0.85, 0.38),
    "dirt":     (R(1, 2, 4, 6, 9), None, 0.0, 0.90, 0.30),
    "gravel":   (R(0, 3, 5, 7, 8), None, 0.0, 0.95, 0.30),
    "metal":    (K("footstep_concrete"), K("impactMetal_medium"), 0.34, 1.00, 0.30),     # a boot on plate: the step plus a quiet ring
    "mud":      (R(4, 9, 2, 6, 1), K("impactSoft_medium"), 0.42, 0.90, 0.32),           # soft ground: the step plus a dull thud
}

def fetch(src, pack, name):
    d = os.path.join(src, pack); os.makedirs(d, exist_ok=True)
    ogg = os.path.join(d, name + ".ogg")
    if not os.path.exists(ogg) or os.path.getsize(ogg) < 1000:
        with urllib.request.urlopen(MIRROR[pack] + name + ".ogg", timeout=60) as r: data = r.read()
        if data[:4] != b"OggS": raise SystemExit("not an ogg file: " + name)
        open(ogg, "wb").write(data)
    wav = ogg[:-4] + ".wav"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", ogg, "-ac", "1", "-ar", str(SR), wav], check=True)
    w = wave.open(wav); a = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0; w.close()
    return a

def trim(a, longest):
    """From just before the first sound to where it has died away, with a short fade at both ends."""
    env = np.abs(a); pk = float(env.max())
    if pk <= 0: return a
    on = np.where(env > pk * 0.04)[0]
    s = max(0, int(on[0]) - int(0.002 * SR))
    sm = np.convolve(env, np.ones(441) / 441, mode="same")
    tail = np.where(sm > pk * 0.004)[0]      # keep the quiet rustle after the step itself
    e = min(len(a), max(int(tail[-1]) + int(0.03 * SR), s + int(0.14 * SR)), s + int(longest * SR))
    a = a[s:e].copy()
    fi, fo = int(0.001 * SR), min(len(a) // 2, int(0.05 * SR))
    a[:fi] *= np.linspace(0, 1, fi); a[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    return a

def loud(a):
    """Loudness of the loudest tenth of a second."""
    n = int(0.1 * SR)
    if len(a) <= n: return float(np.sqrt((a ** 2).mean()))
    c = np.cumsum(np.concatenate([[0.0], a.astype(np.float64) ** 2]))
    return float(np.sqrt((c[n:] - c[:-n]).max() / n))

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--src", default="/tmp/lead/steps"); ap.add_argument("--only", default="")
    g = ap.parse_args(); only = [x for x in g.only.split(",") if x]
    for surf, (recs, layer, lg, level, longest) in SURFACES.items():
        if only and surf not in only: continue
        for i, (pack, name) in enumerate(recs):
            a = trim(fetch(g.src, pack, name), longest)
            a = a / max(1e-6, loud(a)) * 0.11
            if layer is not None:
                b = trim(fetch(g.src, layer[i % len(layer)][0], layer[i % len(layer)][1]), longest)
                b = b / max(1e-6, loud(b)) * 0.11 * lg
                n = max(len(a), len(b)); m = np.zeros(n, np.float32); m[:len(a)] += a; m[:len(b)] += b; a = m
            a = a * level
            pk = float(np.abs(a).max())
            if pk > 0.89: a = a * (0.89 / pk)
            tmp = os.path.join(g.src, "_step.wav")
            w = wave.open(tmp, "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes()); w.close()
            out = os.path.join(OUT, "step_%s%d.ogg" % (surf, i + 1))
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", out], check=True)
            print("step_%s%d  %.2f s  peak %.2f  from %s%s" % (surf, i + 1, len(a) / SR, float(np.abs(a).max()), name, (" + " + layer[i % len(layer)][1]) if layer else ""))

if __name__ == "__main__":
    main()
