"""Contact sheets and test rooms for the environment art.
 python tools/art_env_check.py floors|sheet <ids>|room <mat> ...   -> /tmp/aot_env/*.png"""
import sys, os, json, glob
import numpy as np
from PIL import Image, ImageDraw
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets'); T = '/tmp/aot_env'; os.makedirs(T, exist_ok=True)

def floor_img(fid, x0, y0, x1, y1, ox, oy, W, H, pick=None):
    """projected floor for game rect; pick(x,y)->mask"""
    a = np.asarray(Image.open(f'{R}/floors/{fid}.png').convert('RGB')).astype(float)
    py, px = np.mgrid[0:H, 0:W]+.5
    s = (px-ox)/48; t = (py-oy)/24
    x = (s+t)/2; y = (t-s)/2
    u = (x/8*512-.5) % 512; v = (y/8*512-.5) % 512
    iu, iv = u.astype(int), v.astype(int); fu, fv = (u-iu)[..., None], (v-iv)[..., None]
    g = lambda i, j: a[j % 512, i % 512]
    c = (g(iu, iv)*(1-fu)+g(iu+1, iv)*fu)*(1-fv)+(g(iu, iv+1)*(1-fu)+g(iu+1, iv+1)*fu)*fv
    m = (x >= x0) & (x < x1) & (y >= y0) & (y < y1)
    return np.dstack([c, m*255]).astype(np.uint8)

def floors():
    ids = sorted(os.path.basename(f)[:-4] for f in glob.glob(R+'/floors/*.png'))
    W, H = 480, 250; im = Image.new('RGB', (W*4, H*((len(ids)+3)//4)), (20, 20, 20)); d = ImageDraw.Draw(im)
    for k, i in enumerate(ids):
        c = floor_img(i, -50, -50, 50, 50, W/2, 0, W, H-14)
        p = (k % 4*W, k//4*H); im.paste(Image.fromarray(c[..., :3]), p); d.text((p[0]+4, p[1]+H-13), i, fill=(255, 255, 255))
    im.save(T+'/floors.png')

def sheet(ids, out='sheet', bg=(58, 54, 48), scale=1, W=1500):
    m = json.load(open(R+'/props/manifest.json')); x = y = 6; rowh = 0; items = []
    for i in ids:
        if i not in m: continue
        im = Image.open(f'{R}/props/{i}.png'); im = im.resize((im.width*scale, im.height*scale), 0) if scale > 1 else im
        w = max(im.width, 70)+10
        if x+w > W: x = 6; y += rowh+18; rowh = 0
        items.append((i, im, x, y)); x += w; rowh = max(rowh, im.height)
    S = Image.new('RGB', (W, y+rowh+18), bg); d = ImageDraw.Draw(S)
    for i, im, x, y in items: S.paste(im, (x, y), im); d.text((x, y+im.height+2), i, fill=(230, 220, 190))
    S.save(f'{T}/{out}.png')

def room(mat, floor, props=(), grid=None, low=(), out=None, doors=None, zoom=1):
    """grid: list of strings, # wall, d door (along x), D door (along y)"""
    wm = json.load(open(R+'/walls/manifest.json')); pm = json.load(open(R+'/props/manifest.json')) if os.path.exists(R+'/props/manifest.json') else {}
    h, w = len(grid), len(grid[0]); ox = h*48+40; oy = 170; W, H = (w+h)*48+80, (w+h)*24+220
    base = Image.new('RGBA', (W, H), (14, 13, 12, 255))
    f = Image.fromarray(floor_img(floor, -.5, -.5, w-.5, h-.5, ox, oy, W, H), 'RGBA'); base.alpha_composite(f)
    q = []
    con = lambda x, y: 0 <= x < w and 0 <= y < h and grid[y][x] in '#dD'
    for y in range(h):
        for x in range(w):
            c = grid[y][x]
            if c == '#':
                k = con(x, y-1)*1+con(x+1, y)*2+con(x, y+1)*4+con(x-1, y)*8
                n = f'{mat}_{k}_{"low" if (x, y) in low else "full"}'
                alt = f'{n}_v{(x*7+y*3) % 3}'; n = alt if alt in wm else n
                q.append((x+y, f'{R}/walls/{n}.png', wm[n]['anchor'], x, y))
            elif c in 'dD':
                n = (doors or 'door_metal_closed')+('_r' if c == 'D' else ''); q.append((x+y, f'{R}/props/{n}.png', pm[n]['anchor'], x, y))
    for n, x, y in props: q.append((x+y+.01, f'{R}/props/{n}.png', pm[n]['anchor'], x, y))
    for _, p, a, x, y in sorted(q, key=lambda t: t[0]):
        im = Image.open(p).convert('RGBA'); px, py = round(ox+(x-y)*48-a[0]), round(oy+(x+y)*24-a[1])
        l = Image.new('RGBA', base.size); l.paste(im, (px, py)); base.alpha_composite(l)
    if zoom > 1: base = base.resize((W*zoom, H*zoom), 0)
    base.convert('RGB').save(f'{T}/{out or "room_"+mat}.png')

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'floors': floors()
    elif a[0] == 'sheet': sheet(a[1:])
