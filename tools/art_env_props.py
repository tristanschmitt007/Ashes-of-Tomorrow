"""Props and doors: python tools/art_env_props.py [ids...] -> assets/props/<id>[_r].png + manifest.json
Builders live in art_env_props_{a,b,c,d,e,f}.py (AOT_HD=3: sharper). -s N/M renders shard N of M."""
import sys, os, json, fcntl, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from art_env_lib import *
import art_env_props_a, art_env_props_b, art_env_props_c, art_env_props_d, art_env_props_e, art_env_props_f
if __name__ == '__main__':
    a = sys.argv[1:]; ids = list(REG)
    back = '--back' in a                      # --back ids...: only the views from behind (<id>_back, <id>_r_back)
    if back: a.remove('--back')
    snow = '--snow' in a                      # --snow ids...: <id>[_r]_snow.png, the same with snow on it, for the picture that is there
    if snow: a.remove('--snow')
    if a and a[0] == '-s': n, m = map(int, a[1].split('/')); ids = ids[n::m]; a = a[2:]
    if a: ids = a
    setup(10); mp = ROOT+'/assets/props/manifest.json'
    for i in ids:
        t = time.time(); r = {}
        try:
            if snow:
                render_snow(i)
                if REG[i]['rot']: render_snow(i, True)
                continue
            if back:
                r[i+'_back'] = render_prop(i, False, True)
                if REG[i]['rot']: r[i+'_r_back'] = render_prop(i, True, True)
            else:
                r[i] = render_prop(i)
                if REG[i]['rot']: r[i+'_r'] = render_prop(i, True)
        except Exception as e:
            import traceback; traceback.print_exc(); print('FAIL', i, e, flush=True); [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type == 'MESH']; continue
        with open(mp+'.lock', 'w') as lk:
            fcntl.flock(lk, fcntl.LOCK_EX); man = json.load(open(mp)) if os.path.exists(mp) else {}
            man.update(r); json.dump(dict(sorted(man.items())), open(mp, 'w'), indent=0)
        print('OK', i, round(time.time()-t, 1), flush=True)
    try: os.remove(mp+'.lock')
    except OSError: pass
