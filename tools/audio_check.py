"""Validate assets/audio. usage: audio_check.py [--spec DIR] : table of measurements, optional spectrogram PNGs"""
import sys, glob
from audio_lib import *
def spec(x, path, title=''):
    from PIL import Image, ImageDraw
    m = x.mean(0); f, t, Z = signal.stft(m, SR, nperseg=8192, noverlap=8192-max(256, len(m)//1400)); P = 20*np.log10(np.abs(Z)+1e-7)
    ys = np.geomspace(30, 16000, 360); P = P[np.clip(np.searchsorted(f, ys), 0, len(f)-1)][::-1]
    P = P[:, np.linspace(0, P.shape[1]-1, 1300).astype(int)]; v = np.clip((P+95)/70, 0, 1)
    im = Image.fromarray((np.stack([np.clip(v*2, 0, 1), np.clip(v*2-.7, 0, 1), np.clip(np.sin(v*3)*.6, 0, 1)], -1)*255).astype('u1')); d = ImageDraw.Draw(im); d.text((5, 3), title, fill='white')
    for h in (50, 100, 200, 500, 1000, 2000, 5000, 10000): d.text((1262, 353-360*np.log(h/30)/np.log(16000/30)), str(h), fill='cyan')
    im.save(path)
if __name__ == '__main__':
    sd = sys.argv[sys.argv.index('--spec')+1] if '--spec' in sys.argv else None; bad = 0; tot = 0
    for kind in ('music', 'amb', 'sfx'):
        print(f'{kind:<18} dur   KB  LUFS  peak    dc   | seam: jump/p99.9 step, level diff dB, hf-click | centroid %>5k  quiet..loud(10s)')
        for p in sorted(glob.glob(f'{ROOT}/{kind}/*.ogg')):
            nch = 1 if kind == 'sfx' else 2; info = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=channels,sample_rate', '-of', 'csv=p=0', p], capture_output=True, text=True).stdout.strip()
            x = load(p, nch); L = lufs(x, kind == 'sfx'); pk = 20*np.log10(np.abs(x).max()+1e-9); dc = np.abs(x.mean(1)).max(); kb = os.path.getsize(p)/1024; tot += kb; e = []
            if info != f'{SR},{nch}': e.append('FORMAT '+info)
            if pk > -.3: e.append('PEAK')
            if dc > .002: e.append('DC')
            if L < -40: e.append('SILENT')
            m = x.mean(0); F = np.abs(np.fft.rfft(m))**2; fr = np.fft.rfftfreq(len(m), 1/SR); cen = (F*fr).sum()/F.sum(); hi = F[fr > 5000].sum()/F.sum()*100; s = ''
            if kind != 'sfx':
                st = np.abs(np.diff(x, axis=1)); j = np.abs(x[:, 0]-x[:, -1]).max()/np.quantile(st, .999); w = secs(.5); ld = 20*np.log10(np.sqrt((x[:, :w]**2).mean())/np.sqrt((x[:, -w:]**2).mean()))
                y = np.roll(x, x.shape[1]//2, 1)[:, x.shape[1]//2-SR:x.shape[1]//2+SR]; h = np.abs(signal.sosfiltfilt(signal.butter(4, 6000, 'high', fs=SR, output='sos'), y)); ck = h[:, SR-100:SR+100].max()/(np.quantile(h, .999)+1e-9)
                if j > 1.5 or (ck > 2.5 and h[:, SR-100:SR+100].max() > 1.5e-3): e.append('SEAM')
                q = [lufs(x[:, i:i+10*SR]) for i in range(0, x.shape[1]-10*SR+1, 10*SR)]; s = f'{j:5.2f} {ld:5.1f} {ck:5.2f} {20*np.log10(h[:, SR-100:SR+100].max()+1e-9):4.0f}dB |{cen:6.0f} {hi:5.2f}  {min(q):.0f}..{max(q):.0f}'
                if sd and kind == 'music': spec(x, f'{sd}/{os.path.basename(p)[:-4]}.png', os.path.basename(p))
            else:
                s = f'{cen:6.0f} {hi:5.1f} start {np.abs(x[:, 0]).max():.3f} end {np.abs(x[:, -1]).max():.3f}'
                if np.abs(x[:, -1]).max() > .02: e.append('END')
            bad += len(e); print(f'{os.path.basename(p)[:-4]:<16}{x.shape[1]/SR:6.2f}{kb:6.0f}{L:6.1f}{pk:6.1f} {dc:.5f} |{s} {" ".join(e)}')
    print(f'total {tot/1024:.1f} MB, {bad} problems')
