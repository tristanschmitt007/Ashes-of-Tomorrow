"""The city kit: puts the pictures of tools/art_kit.py into the game and writes data/kit.json.
Run: ~/tools/venv/bin/python -I tools/kit.py <folder with the raw pictures> [--only id,id] [--ascii]
A kit building is a building shell like those of tools/buildings.py (the closed house is the roof of a zone, ext/shells.gd
fades it), but its rooms are modelled too: a floor picture and single sprites for walls, pillars, wrecks and beds.
data/kit.json has for each: name, size, org (tile of the model's origin inside the footprint), roof, plan (letters as in
tools/buildings.py: # solid, _ inside, "," porch or driveway where the shell opens, . outside), base/step (sorting of the shell),
inner (rectangles that are indoors), flat [[prop, x, y, inside]], parts [[prop, x, y, inside]], blocks [[x, y, w, h, kind]]
(1 = nobody sees or shoots across, 2 = cover to shoot over), paved [[x, y, w]] (tiles whose paving is in the picture).
Maps use it through maplib.Map.kit(); the source of the ground plans is this file and tools/data/kit_plans.json."""
import zlib
import json, os, re, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
Image.MAX_IMAGE_PIXELS = None
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'); RAW = sys.argv[1]; STEP = 12
ONLY = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
PLANS = json.load(open(os.path.join(ROOT, 'tools/data/kit_plans.json')))

def grid(plan, x0, z0): return {(x0 + i, z0 + j): c for j, r in enumerate(plan) for i, c in enumerate(r)}

K = {}
fore = ('beet', 'laterne', 'poller', 'krankenwagen', 'schild')
K['k_mercy'] = dict(name='Mercy Hospital', raw='hosp', plan='hospital', flat=[('vorplatz', 0), ('boden', 1)], parts='boxes', outside=lambda n: n.startswith(fore),
                    inner=[[-21, -11, 43, 22]], base=['rand'], solid=lambda n: n in ('nord', 'west', 'sued', 'ost') or n.startswith('wand'))
K['k_union'] = dict(name='Union Car Park', raw='union', plan='union', flat=[('boden', 0)], outside=lambda n: n in ('schild', 'aussen'), inner=[[-21, -21, 51, 43]],
                    parts=['west', 'nord', 'kasse', 'rampe', 'sperre', 'sued', 'ost', 'turm', 'einfahrt', 'aussen', 'schild'] + ['pfeiler%d' % i for i in range(1, 9)] + ['auto%d' % i for i in range(1, 12)],
                    base=['einfahrt', 'aussen', 'sperre', 'schild'], solid=lambda n: n in ('turm', 'kasse') or n.startswith('pfeiler'))
K['k_orbit'] = dict(name='Orbit Car Park', raw='orbit', plan='orbit', flat=[('boden', 0)], outside=lambda n: n in ('schild', 'aussen'), inner=[[-26, -18, 53, 36]],
                    parts=['west', 'nord', 'kasse', 'rampe', 'sperre', 'sued', 'ost', 'treppe', 'einfahrt', 'aussen', 'schild'] + ['pfeiler%d' % i for i in range(1, 11)] + ['auto%d' % i for i in range(1, 14)],
                    base=['einfahrt', 'aussen', 'sperre', 'schild', 'rampe'], solid=lambda n: n in ('treppe', 'kasse') or n.startswith('pfeiler'))
K['k_foundry'] = dict(name='Foundry House', raw='foundry', plan='foundry', block=[-12, -9, 12, 14])
# towers: block = the walls, line = (x0, x1, z): where the canopy stands, z = the front; who stands under it is drawn before the house. extra = (x0, z0, x1, z1, letter)
K['k_meridian'] = dict(name='Meridian House', raw='meridian', block=[-16, -9, 15, 10], line=(-6, 5, 10), extra=[(-1, 8, 1, 10, '.'), (-5, 12, -3, 13, '#'), (3, 12, 5, 13, '#')])
K['k_vesper'] = dict(name='Vesper Tower', raw='vesper', block=[-14, -12, 15, 12], line=(-7, 6, 12), extra=[(-1, 10, 1, 12, '.'), (-6, 14, -4, 15, '#'), (4, 14, 6, 15, '#')])
K['k_beacon'] = dict(name='Beacon Tower', raw='beacon', block=[-16, -12, 16, 12], line=(-7, 6, 12), extra=[(-1, 10, 1, 12, '.'), (-6, 14, -4, 15, '#'), (4, 14, 6, 15, '#')])
K['k_kestrel'] = dict(name='The Kestrel', raw='kestrel', shell='kestrel_ruine', block=[-12, -10, 14, 12])
K['k_north'] = dict(name='North House', raw='north', shell='north_ruine', block=[-12, -9, 14, 12])
K['k_drywell'] = dict(name='Water tower', raw='tower', shell='tower_turm', flat=[('boden', 0)], block=[-8, -8, 8, 7])
K['k_gate'] = dict(name='The Count Gate', raw='gate', loose=[(-2, -10, 2, -5, 1), (-2, 5, 2, 10, 1), (2, -6, 7, -5, 1), (2, 5, 7, 6, 1), (3, -5, 4, -4, 2), (3, 0, 4, 5, 2)],     # tools/art_halden_gate.py: no rooms, no roof to open
                   flat=[('linie', 0)], parts=['nord', 'sued', 'bruecke', 'tor_nord', 'tor_sued', 'schranke1', 'schranke2'], outside=lambda n: True)
# houses: room = the door tile (front of the house), what the rough plan gets wrong, the room to be flooded from
for h, seed, door, fix in (('alder', (0, 0), (0, 4), {(-1, 4): '#', (-1, 3): '_', (0, 3): '_'}), ('solis', (0, 0), (-2, 4), {}),
                           ('aspen', (2, 0), (0, 4), {(1, 4): '#'}), ('dune', (0, 0), (-2, 4), {(-3, 4): '#'})):
    for sd in ('sued', 'ost'):
        K['k_%s_%s' % (h, 's' if sd == 'sued' else 'e')] = dict(name='House', raw='%s_%s' % (h, sd), plan=h, turn=sd == 'ost', flat=[('offen', 0)], parts=['front'], base=['front'], outside=lambda n: False,
                                                                   seed=seed, door=door, fix=fix, side='s' if sd == 'sued' else 'e')

# ---- the zoo (Afterlight, tools/data/zoo_jobs.py): rocks, a ring of bars, two glasshouses, stables. `grid` = the ground plan as it is, `loose` = boxes that stop people.
def runs(key, kind=1):
    P = PLANS[key]; out = []
    for j, row in enumerate(P['plan']):
        for m in re.finditer('#+', row): out.append((P['x0'] + m.start(), P['z0'] + j, P['x0'] + m.end(), P['z0'] + j + 1, kind))
    return out
def room(x0, z0, x1, z1, door, more=()):
    g = {(x, z): '#' if x in (x0, x1 - 1) or z in (z0, z1 - 1) else '_' for x in range(x0, x1) for z in range(z0, z1)}
    for a, b, c, d, ch in list(more) + [list(door) + [',']]: g.update({(x, z): ch for x in range(a, c) for z in range(b, d)})
    w, h = range(min(t[0] for t in g), max(t[0] for t in g) + 1), range(min(t[1] for t in g), max(t[1] for t in g) + 1)
    return {(x, z): g.get((x, z), '.') for x in w for z in h}
def dome():
    g = grid(PLANS['z_dome']['plan'], PLANS['z_dome']['x0'], PLANS['z_dome']['z0']); q = [(0, 0)]
    g.update({(x, z): ',' for x in range(-3, 3) for z in range(18, 20) if g[(x, z)] == '.'})
    while q:
        t = q.pop()
        if g.get(t) == '.': g[t] = '_'; q += [(t[0] + a, t[1] + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]
    return g
ALL = lambda n: True
K['z_lions'] = dict(name='Lion Rocks', raw='z_lions', loose=runs('z_lions'), parts=['a', 'b', 'c'], base=['a', 'b', 'c'], outside=ALL)
K['z_bears'] = dict(name='Bear Rocks', raw='z_bears', loose=runs('z_bears'), parts=['rock'], base=['rock'], outside=ALL)
K['z_boulders'] = dict(name='Boulders', raw='z', loose=runs('z_boulders', 2), parts=['boulders'], base=['boulders'], outside=ALL)
K['z_lagoon'] = dict(name='Lagoon', raw='z_lagoon', loose=runs('z_lagoon', 2), parts=['a', 'b'], base=['a', 'b'], outside=ALL)
K['z_elephant'] = dict(name='The Elephant', raw='z', loose=runs('z_elephant', 2), parts=['elephant'], base=['elephant'], outside=ALL)
K['z_platform'] = dict(name='Platform', raw='z', loose=[(-16, -4, -15, -3, 1), (-11, -4, -10, -3, 1), (-16, 0, -15, 1, 1), (-11, 0, -10, 1, 1)], parts=['platform'], outside=ALL)
K['z_shelter'] = dict(name='Shelter', raw='z', loose=[(-5, 14, -4, 15, 1), (6, 14, 7, 15, 1), (-5, 21, -4, 22, 1), (6, 21, 7, 22, 1), (-3, 19, -1, 21, 2)], parts=['shelter'], outside=ALL)
K['z_tank'] = dict(name='Water tank', raw='z', loose=[(10, -20, 16, -16, 1), (11, -21, 15, -15, 1)], parts=['tank'], outside=ALL)
K['z_gate'] = dict(name='Sage Zoo', raw='z_gate', parts=['wall_w', 'w', 'arch', 'bar', 'wall_e', 'e'], outside=ALL, low={'arch': (-8, 1, 8, 2)}, zb={'arch': 230},      # the sign lies across both pillars
                   loose=[(-15, -4, -7, 4, 1), (-7, -1, -4, 3, 1), (6, -4, 15, 4, 1), (4, -1, 6, 3, 1), (-20, 1, -15, 3, 1), (15, 1, 20, 3, 1), (-5, 3, -3, 4, 2), (-2, 3, 0, 4, 2), (1, 3, 3, 4, 2)])
K['z_barn'] = dict(name='Stable', raw='z_barn', shell='z_barn', grid=room(-17, -22, 7, -10, (-7, -11, -3, -8)), parts=['nw', 'se'], base=['nw', 'se'], solid=ALL, outside=lambda n: False, inner=[[-16, -21, 22, 10]])
K['z_dome'] = dict(name='The Aviary', raw='z_dome', shell='z_dome', grid=dome(), parts=['a', 'ring'], base=['a', 'ring'], solid=lambda n: False, outside=lambda n: False, inner=[[-14, -14, 28, 28]])
for kid, w, nm in (('palm_hall', 15, 'Palm House'), ('reptiles', 18, 'Reptile House')):
    K['z_' + kid] = dict(name=nm, raw='z_' + kid, shell='z_' + kid, flat=[('floor', 1)], parts=['n', 'w', 'mid1', 'mid2', 'se'], base=['se'], solid=ALL, outside=lambda n: False, inner=[[1 - w, -19, 2 * w - 2, 28]],
                         grid=room(-w, -20, w, 10, (-2, 9, 2, 13), [(-1, -19, 1, -7, '#'), (-1, -3, 1, 9, '#'), (-4, 10, -3, 12, '#'), (3, 10, 4, 12, '#')]))
# single things: name -> where its middle is (None: the middle of what one sees)
SINGLE = {n: None for n in ['zf_x20', 'zf_x6', 'zf_z20', 'zf_post', 'zf_gate', 'z_planter', 'z_wall_x', 'z_wall_z', 'z_bank_x', 'z_bank_z', 'z_muelleimer'] + ['z_sign_' + e for e in ('bears', 'lions', 'bison', 'savanna', 'reptiles', 'palm_hall', 'sky_cage', 'lagoon')]}
SINGLE['z_laterne'] = (0, 0)

# ---- the ships of Wrackhafen (Dry Dock and Low Tide, tools/ship_blend.py): hull and, flat on the sand, what has come off it. "foot" in
# tools/data/kit_plans.json = where the hull meets the sand, for the sea that climbs up it (scripts/world/ext/tide.gd)
for kid, plan, nm in (('atlas_a', 'atlas_a', 'The Atlas'), ('atlas_b', 'atlas_b', 'The Atlas'), ('elmo_a', 'elmo_a', 'The Saint Elmo'), ('elmo_b', 'elmo_b', 'The Saint Elmo'), ('oriole', 'oriole', 'The Oriole'),
                      ('mole', 'mole', 'The Mole'), ('brutus_g0', 'brutus_0', 'Tug'), ('brutus_g1', 'brutus_1', 'Tug'), ('marlin_o0', 'marlin_0', 'The Marlin'), ('marlin_g1', 'marlin_1', 'Trawler'), ('marlin_k0', 'marlin_0', 'Trawler'),
                      ('marlin_k1', 'marlin_1', 'Trawler'), ('kite_o0', 'kite_0', 'The Kite'), ('kite_o1', 'kite_1', 'The Kite'), ('kite_g0', 'kite_0', 'Sloop'), ('kite_k1', 'kite_1', 'Sloop'), ('wren_0', 'wren_0', 'Launch'), ('wren_1', 'wren_1', 'Launch'),
                      # other headings, for the beaches (scripts/systems/shore.gd), and the giant that lies on one of them
                      ('marlin_v2', 'marlin_2', 'Trawler'), ('marlin_v3', 'marlin_3', 'Trawler'), ('kite_v2', 'kite_2', 'Sloop'), ('kite_v3', 'kite_3', 'Sloop'), ('brutus_k2', 'brutus_2', 'Tug'), ('brutus_k3', 'brutus_3', 'Tug'),
                      ('oriole_1', 'oriole_1', 'Ferry'), ('mole_1', 'mole_1', 'Dredger'), ('bw_a', 'bw_a', 'The Blackwater'), ('bw_b', 'bw_b', 'The Blackwater'), ('bw_c', 'bw_c', 'The Blackwater')):
    if 'wf_' + plan in PLANS: K['wf_' + kid] = dict(name=nm, raw='wf_' + kid, loose=runs('wf_' + plan), flat=[('deb', 0)], parts=['hull'], base=['hull'], foot=dict(hull=PLANS['wf_' + plan]['foot']), outside=ALL)
# ---- Wrackhafen's own houses and harbour gear (tools/art_wrackhafen.py)
for h, door, nm in (('bone', (1, 3), 'Boat house'), ('tar', (-2, 3), 'Boat house'), ('green', (0, 3), 'Boat house'), ('anker', (-1, 4), 'Zum Anker'), ('box', (1, 2), 'Box house'), ('box2', (1, 2), 'Box house')):
    for sd in 'se':
        if 'wh_' + h in PLANS: K['wh_%s_%s' % (h, sd)] = dict(name=nm, raw='wh_%s_%s' % (h, sd), plan='wh_' + h, turn=sd == 'e', flat=[('offen', 0)], parts=['front'], base=['front'], outside=lambda n: False, seed=(0, 0), door=door, fix={}, side=sd)
SINGLE.update({'wh_' + n: None for n in ('hatch', 'bell', 'rack', 'nets', 'pots', 'buoy_r', 'buoy_g', 'sledge', 'stall_fish', 'stall_junk', 'sign', 'gangway', 'ladder', 'groyne', 'ribs', 'mussels', 'wrack', 'rope')})
SINGLE.update({'wh_' + n: None for n in ('plates', 'plates_b', 'hook', 'line_x', 'line_y', 'fence_x', 'fence_y', 'skiff_a_x', 'skiff_a_y', 'skiff_b_x', 'skiff_b_y', 'shells_x', 'shells_y')})
SINGLE.update(wh_machine=dict(size=(3, 1), mid=(0, 0), down=0), wh_helm=dict(size=(3, 1), mid=(0, -.1), down=0), wh_screw=dict(size=(3, 3), mid=(0, 0), down=0), wh_hook=dict(size=(2, 1), mid=(0, 0), down=0))
SINGLE.update({'wh_walk%d%s_%s' % (w, c, d): dict(size=(8, w) if d == 'x' else (w, 8), mid=(4, w / 2) if d == 'x' else (w / 2, 4), down=0) for w in (4, 5, 6) for c in 'ab' for d in 'xy'})
# ---- what lies on the beaches (tools/art_beach.py)
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for n, sz, mid in [('basket_' + c, (2, 1), (0, .1)) for c in 'abcde'] + [('hut_' + c, (2, 2), (0, 0)) for c in 'abcd'] + [('box_' + c, (6, 3), (0, 0)) for c in 'abc'] + [('pier_' + c, (6, 4), (0, 0)) for c in 'ab'] + [
                       ('swan', (3, 2), (0, 0)), ('groyne', (8, 1), (0, 0)), ('whale', (11, 3), (.3, .2)), ('log_a', (5, 1), (0, 0)), ('log_b', (3, 1), (0, 0)), ('pillbox', (5, 5), (0, 0)), ('brush', (4, 1), (0, 0)), ('ladder', (1, 1), (0, .6))]:
        SINGLE['be_%s_%s' % (n, d)] = dict(size=q(*sz), mid=q(*mid), down=0)
SINGLE.update(be_tower=dict(size=(3, 3), mid=(0, 0), down=0), be_castle=dict(size=(2, 2), mid=(0, 0), down=0), be_sign=dict(size=(2, 1), mid=(0, 0), down=0), be_mine=dict(size=(1, 1), mid=(0, 0), down=0), be_bottle=dict(size=(1, 1), mid=(0, 0), down=0),
              be_light=dict(size=(5, 6), mid=(0, .6), down=0))
SINGLE.update({'wh_' + n: (0, 0) for n in ('gauge', 'bollard', 'withy', 'lamp', 'oar_a', 'oar_b', 'oar_c')})
# a jetty: size in tiles, its middle in the model, where its near edges are, how far down (m) its piles stand in the mud
for n, sz, mid in (('x_deck', (8, 4), (4, 2)), ('x_side', (8, 1), (4, 3.5)), ('x_end', (1, 4), (7.5, 2)), ('y_deck', (4, 8), (2, 4)), ('y_side', (1, 8), (3.5, 4)), ('y_end', (4, 1), (2, 7.5))): SINGLE['wh_jetty_' + n] = dict(size=sz, mid=mid, down=0 if 'deck' in n else 1.95)
# ---- Gruenwehr in the Black Forest (tools/art_gruenwehr.py): giant firs below, decks and bridges in their crowns, log houses, the hedge
for h, door, nm in (('cab_a', (-1, 3), 'Cabin'), ('cab_b', (0, 3), 'Cabin'), ('cab_c', (1, 3), 'Cabin'), ('farm', (-2, 4), 'Swallowed farm')):
    for sd in 'se':
        if 'gw_' + h in PLANS: K['gw_%s_%s' % (h, sd)] = dict(name=nm, raw='gw_%s_%s' % (h, sd), plan='gw_' + h, turn=sd == 'e', flat=[('offen', 0)], parts=['front'], base=['front'], outside=lambda n: False, seed=(0, 0), door=door, fix={}, side=sd)
# ---- the houseboats of Drijfmarkt (tools/boat_blend.py, tools/data/boats.json): a hull and its deck, which are always there, and a cabin that opens like a house.
# One boat in several paints is one set of pictures with several roofs: dm_jun_s, dm_jun_s_ocker, ...
BOATS = json.load(open(os.path.join(ROOT, 'tools/data/boats.json')))
for h, (nm, pts) in {'jun_s': ('Houseboat', ('original', 'ocker', 'oliv')), 'jun_e': ('Houseboat', ('grau', 'oliv', 'ocker')), 'fin_s': ('Houseboat', ('ocker', 'grau')), 'fin_e': ('Houseboat', ('original', 'oliv')), 'way_s': ('Houseboat', ('original', 'grau')), 'way_e': ('Houseboat', ('oliv', 'ocker'))}.items():
    B = BOATS['dm_' + h]; K['dm_' + h] = dict(name=nm, raw='dm_' + h, shell='dm_%s_%s_shell' % (h, pts[0]), paints=pts[1:], boat=grid(B['plan'], B['x0'], B['z0']), grid={t: c if c in '#_,' else '.' for t, c in grid(B['plan'], B['x0'], B['z0']).items()},
                                              flat=[('side', 0), ('deck', 0)], parts=['hinten', 'front', 'rail', 'gear'], base=['front', 'rail', 'gear'], outside=lambda n: n in ('rail', 'gear'), door=B['door'], turn=False, side=h[-1])
# "fade": (from, to) metres above the ground (below it, when negative) between which the picture thins out into nothing
SINGLE.update(gw_fir_a=dict(size=(5, 5), mid=(0, 0), down=0, fade=(8.5, 13)), gw_fir_b=dict(size=(5, 5), mid=(0, 0), down=0, fade=(8.5, 13)), gw_fir_c=dict(size=(6, 6), mid=(0, 0), down=0, fade=(8.5, 13)), gw_fir_hollow=dict(size=(7, 7), mid=(0, 0), down=0, fade=(9, 13.5)))
for c in 'abc': SINGLE['gw_up_%s_low' % c] = dict(size=(5, 5), mid=(0, 0), down=0, fade=(-1.5, -11)); SINGLE['gw_up_%s_top' % c] = dict(size=(5, 5), mid=(0, 0), down=0, fade=(5.5, 9))
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for c in 'abc': SINGLE['gw_deck_%s_%s' % (c, d)] = dict(size=(4, 4), mid=(2, 2), down=0)
    for c in 'abo': SINGLE['gw_edge_%s_%s' % (c, d)] = dict(size=q(4, 1), mid=q(2, 3.5), down=0)
    for c in 'ab': SINGLE['gw_rail_%s_%s' % (c, d)] = dict(size=q(4, 1), mid=q(2, .5), down=0); SINGLE['gw_briar_%s_%s' % (c, d)] = dict(size=q(4, 2), mid=q(2, 1), down=0); SINGLE['gw_bed_%s_%s' % (c, d)] = dict(size=q(3, 2), mid=(0, 0), down=0)
    SINGLE['gw_bridge_%s_deck' % d] = dict(size=q(4, 2), mid=q(2, 1), down=0); SINGLE['gw_bridge_%s_far' % d] = dict(size=q(4, 1), mid=q(2, .5), down=0); SINGLE['gw_bridge_%s_near' % d] = dict(size=q(4, 1), mid=q(2, 1.5), down=0)
    SINGLE['gw_post_' + d] = dict(size=q(1, 2), mid=q(.5, 1), down=0); SINGLE['gw_table_' + d] = dict(size=q(8, 2), mid=(0, 0), down=0); SINGLE['gw_jars_' + d] = dict(size=q(3, 1), mid=(0, 0), down=0)
SINGLE.update(gw_briar_c=dict(size=(2, 2), mid=(1, 1), down=0), gw_briar_d=dict(size=(3, 3), mid=(1.5, 1.5), down=0), gw_kiln=dict(size=(5, 5), mid=(0, 0), down=0), gw_winch=dict(size=(3, 2), mid=(.2, 0), down=0, fade=(5, 8.5)), gw_lift=dict(size=(1, 1), mid=(0, 0), down=0, fade=(5, 8.5)),
              gw_walk=dict(size=(12, 1), mid=(0, 0), down=0), gw_oath=dict(size=(2, 1), mid=(0, 0), down=0), gw_gel=dict(size=(2, 1), mid=(.2, -.2), down=0), gw_sign=dict(size=(2, 1), mid=(0, 0), down=0), gw_hive=(0, 0), gw_lamp=(0, 0), gw_caps_a=(0, 0), gw_caps_b=(0, 0))
# ---- a home of one's own (tools/art_homes.py): Signal Box North with its dead rails, what one builds there, and the shelter of the family Brenner
SINGLE.update({'br_clock_x': dict(size=(2, 1), mid=(0, 0), down=0), 'br_clock_y': dict(size=(1, 2), mid=(0, 0), down=0)})
if 'hm_box' in PLANS: K['hm_box_s'] = dict(name='Signal Box North', raw='hm_box_s', plan='hm_box', turn=False, flat=[('offen', 0)], parts=['front'], base=['front'], outside=lambda n: False, seed=(0, 0), door=(-1, 4), fix={}, side='s')
SINGLE.update({'hm_%s_%s' % (n, d): dict(size=sz if d == 'x' else sz[::-1], mid=(0, 0), down=0) for n, sz in dict({'tr_' + k: (1, 1) for k in ('foreman', 'mother', 'stahl', 'choir', 'alien', 'walker', 'croc')}, track_a=(6, 3), track_b=(6, 3), buffer=(2, 3), van=(8, 3), flat=(8, 3), gard=(8, 3),
    gate_up=(5, 1), gate_dn=(5, 1), pal=(4, 1), tools=(3, 1), levers=(4, 1), desk=(2, 1), win_a=(4, 1), win_b=(4, 1), troph=(4, 1), grow=(3, 1), tank=(3, 2), calend=(1, 1)).items() for d in 'xy'})
SINGLE.update(hm_crane=dict(size=(3, 2), mid=(.8, .5), down=0), hm_sema_a=(0, 0), hm_sema_b=(0, 0), hm_watch=dict(size=(3, 3), mid=(0, 0), down=0), hm_shed=dict(size=(4, 3), mid=(0, 0), down=0), hm_peg=(0, 0), hm_chalk=(0, 0))
# ---- South Seven (tools/art_sued.py): _x drives towards +x, _b_ the other way
SINGLE.update({'sd_%s%s_%s' % (n, b, d): dict(size=sz if d == 'x' else sz[::-1], mid=(0, 0), down=0) for n, sz in dict(tank_a=(7, 4), tank_b=(7, 4), tank_c=(7, 4), carrier=(7, 3)).items() for b in ('', '_b') for d in 'xy'})
SINGLE.update({'sd_%s_%s' % (n, d): dict(size=sz if d == 'x' else sz[::-1], mid=(0, 0), down=0) for n, sz in dict(hoist=(3, 2), stones=(3, 1), phone=(1, 1), sign=(4, 1)).items() for d in 'xy'})
SINGLE.update(sd_plinth=dict(size=(12, 12), mid=(0, 0), down=0), sd_brass_a=dict(size=(3, 2), mid=(0, 0), down=0), sd_brass_b=dict(size=(2, 1), mid=(0, 0), down=0), sd_grease=dict(size=(2, 2), mid=(.2, .2), down=0))
# ---- the ten outposts (tools/art_outposts.py)
SINGLE.update({'op_%s_%s' % (n, d): dict(size=(w, h) if d == 'x' else (h, w), mid=(0, c) if d == 'x' else (c, 0), down=0) for n, (w, h, c) in dict(span=(14, 1, 0), booth=(3, 3, .1), bus=(11, 3, 0), logs=(5, 4, .2), planks=(4, 2, .1), saw=(7, 3, .5), frame=(3, 2, .15),
    silo=(13, 5, .1), lock_shut=(12, 2, 0), lock_open=(8, 7, -.3), windlass=(1, 1, .1)).items() for d in 'xy'})
SINGLE.update({'op_lock_%s_%s' % (n, d): dict(SINGLE['op_lock_%s_%s' % (n, d)], down=2.05) for n in ('shut', 'open') for d in 'xy'})
SINGLE.update({'op_%s_%s' % (n, d): dict(size=(w, h) if d == 'x' else (h, w), mid=(0, c) if d == 'x' else (c, 0), down=q) for n, (w, h, c, q) in dict(quay=(4, 1, -.5, 2.1), quayl=(4, 1, -.5, 2.1), cap=(4, 1, .5, .3), bank=(6, 1, -.5, 2.2), bankb=(6, 1, -.5, 2.2), lip=(6, 1, .5, 0),
    store=(4, 2, 0, 0), work=(3, 1, .1, 0), genset=(2, 2, 0, 0), block=(3, 1, 0, 0)).items() for d in 'xy'})
SINGLE.update(op_weir_low=dict(size=(12, 1), mid=(0, -.5), down=2.0), op_weir_top=dict(size=(12, 1), mid=(0, -.5), down=.6), op_foot_a=dict(size=(12, 2), mid=(0, 0), down=1.9), op_foot_b=dict(size=(6, 2), mid=(0, 0), down=.5), op_rail_a=dict(size=(12, 1), mid=(0, 0), down=.3), op_rail_b=dict(size=(6, 1), mid=(0, 0), down=.3))
SINGLE.update({'op_jack_%d' % k: dict(size=(7, 2), mid=(0, .2), down=0) for k in range(8)})
SINGLE.update(op_leg=dict(size=(2, 2), mid=(0, .5), down=0), op_mast=dict(size=(3, 3), mid=(0, .1), down=0), op_steeple=dict(size=(3, 3), mid=(0, 0), down=0), op_turntable=dict(size=(14, 14), mid=(0, 0), down=0), op_pole=(0, 0))
# ---- Drijfmarkt's own pieces (tools/art_drijfmarkt.py)
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for c in 'abc': SINGLE['dm_pont_%s_%s' % (c, d)] = dict(size=(4, 4), mid=(2, 2), down=0); SINGLE['dm_side_%s_%s' % (c, d)] = dict(size=q(4, 1), mid=q(2, 3.5), down=0); SINGLE['dm_rope_%s_%s' % (c, d)] = dict(size=q(4, 1), mid=q(2, .5), down=0); SINGLE['dm_row_%s_%s' % (c, d)] = dict(size=q(5, 2), mid=(0, 0), down=0)
    for c in 'ab': SINGLE['dm_garden_%s_%s' % (c, d)] = dict(size=q(6, 3), mid=(0, 0), down=0)
    SINGLE['dm_plank_' + d] = dict(size=q(1, 2), mid=(0, 0), down=0); SINGLE['dm_moor_' + d] = dict(size=q(2, 1), mid=(0, 0), down=0); SINGLE['dm_bulbs_' + d] = dict(size=q(8, 1), mid=q(4, .5), down=0); SINGLE['dm_fykes_' + d] = dict(size=q(4, 1), mid=q(2, .5), down=0); SINGLE['dm_ribs_' + d] = dict(size=q(22, 13), mid=(0, 0), down=0)
SINGLE.update(dm_waag=dict(size=(9, 9), mid=(0, .9), down=0), dm_mast=dict(size=(3, 3), mid=(0, 0), down=0), dm_arch=dict(size=(6, 1), mid=(0, 0), down=0), dm_arch_new=dict(size=(6, 1), mid=(0, 0), down=0), dm_rod=(0, 0), dm_cut=dict(size=(2, 1), mid=(0, 0), down=0), dm_steeple=dict(size=(7, 7), mid=(0, 0), down=0), dm_mill=dict(size=(8, 8), mid=(0, 0), down=0), dm_smoker=dict(size=(4, 2), mid=(.7, 0), down=0), dm_rain=dict(size=(3, 2), mid=(0, 0), down=0),
              dm_lamp=(0, 0), dm_pile=(0, 0), dm_pile_lit=(0, 0), dm_reed_a=dict(size=(3, 3), mid=(0, 0), down=0), dm_reed_b=dict(size=(2, 2), mid=(0, 0), down=0), dm_reed_c=(0, 0), dm_lily_a=dict(size=(4, 4), mid=(0, 0), down=0), dm_lily_b=dict(size=(3, 3), mid=(0, 0), down=0), **{'dm_stall_' + c: dict(size=(3, 2), mid=(0, 0), down=0) for c in ('veg', 'cloth', 'eel')}, **{'dm_board_%d' % i: dict(size=(3, 1), mid=(0, 0), down=0) for i in range(3)})
# ---- what stands in the drains under the towns (tools/art_drains.py)
SINGLE.update(dr_salt_a=dict(size=(1, 1), mid=(0, 0), down=0), dr_salt_b=dict(size=(2, 2), mid=(0, 0), down=0), dr_salt_c=dict(size=(2, 2), mid=(0, 0), down=0), dr_column=dict(size=(2, 2), mid=(0, 0), down=0), dr_bell_x=(0, 0), dr_bell_y=(0, 0), dr_bell_low=(0, 0), dr_cake=dict(size=(1, 1), mid=(0, 0), down=0), dr_ice=dict(size=(2, 2), mid=(0, 0), down=0))
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for n, sz, mid in (('crust', (3, 1), (1.5, .5)), ('tun', (3, 3), (0, 0)), ('feast', (6, 1), (0, 0)), ('bench', (3, 1), (0, 0)), ('wheel', (4, 3), (0, 0)), ('pump', (3, 1), (.1, 0)), ('main', (4, 1), (2, 0)), ('flush', (5, 1), (0, 0)), ('loco', (7, 3), (-1, 0)), ('shrine', (2, 1), (0, 0)),
                       ('skulls', (3, 1), (1.5, .3)), ('punt', (4, 1), (0, 0)), ('separator', (3, 2), (0, 0)), ('brickup', (2, 1), (0, 0)), ('brickup_open', (2, 1), (0, 0)), ('casks', (3, 1), (0, 0))): SINGLE['dr_%s_%s' % (n, d)] = dict(size=q(*sz), mid=q(*mid), down=0)
# ---- Talsperre Kaltwasser (tools/art_talsperre.py). ts_dn_*, ts_up_* and ts_crag_* are drawn by scripts/world/ext/dam.gd, which sets them by the origin of the model
for n in ('dn_a', 'dn_b', 'dn_g', 'dn_d', 'crag_x', 'crag_y'): SINGLE['ts_' + n] = dict(size=(1, 1), mid=(0, 0), down=0, fade=(-11, -23.5))
for n in ('up_a', 'up_b', 'up_g', 'up_d'): SINGLE['ts_' + n] = dict(size=(1, 1), mid=(0, 0), down=0, fade=(13, 17.5))
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for n, sz, mid in (('par', (4, 1), (0, 0)), ('par_b', (4, 1), (0, 0)), ('lamp', (1, 1), (0, 0)), ('tower', (5, 4), (0, 0)), ('cabin', (3, 2), (0, 0)), ('trafo', (4, 2), (0, 0)), ('bars', (6, 1), (0, 0)), ('pylon', (4, 4), (0, 0)), ('desk', (5, 1), (0, 0)), ('mimic', (6, 1), (0, .4)),
                       ('phone', (1, 1), (0, .4)), ('valve', (4, 2), (0, 0)), ('notch', (3, 1), (0, 0)), ('candles', (3, 2), (0, 0)), ('drown_a', (6, 5), (0, 0)), ('drown_b', (6, 4), (0, 0)), ('drown_c', (6, 4), (0, 0))): SINGLE['ts_%s_%s' % (n, d)] = dict(size=q(*sz), mid=q(*mid), down=0)
SINGLE.update(ts_control=dict(size=(14, 8), mid=(0, .1), down=0), ts_cable=dict(size=(8, 6), mid=(0, 0), down=0), ts_power=dict(size=(25, 9), mid=(0, .1), down=0), ts_gen=dict(size=(5, 5), mid=(0, 0), down=0), ts_gen_off=dict(size=(5, 5), mid=(0, 0), down=0), ts_plumb=dict(size=(2, 1), mid=(0, 0), down=0),
              ts_church_top=dict(size=(5, 5), mid=(0, 0), down=0), ts_church=dict(size=(5, 5), mid=(0, 0), down=0), ts_tunnel=dict(size=(18, 3), mid=(0, -.3), down=0), **{'ts_num_%d' % i: (0, 0) for i in (1, 2, 3, 4)}, **{'ts_pledge_' + c: (0, 0) for c in ('red', 'blue', 'yellow')})
# ---- Platform Nordstern (tools/art_nordstern.py, rig_build.py). The whole of it, seen from the flats or from its own deck, is cut by tools/rig_cut.py instead
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for n, sz, mid in (('boat', (3, 7), (0, 0)), ('bottles', (4, 1), (0, 0)), ('hatch', (4, 3), (0, 0)), ('pipes', (12, 6), (.6, 0)), ('pump', (6, 3), (0, .1)), ('rail', (4, 1), (0, -.4)), ('rail_b', (4, 1), (0, -.4)), ('run_a', (4, 1), (0, .5)), ('run_b', (4, 1), (0, .5)),
                       ('slid_a', (4, 3), (.1, 0)), ('slid_b', (4, 3), (.2, 0)), ('tags', (3, 1), (0, 0)), ('winch', (5, 3), (.2, .4))): SINGLE['np_%s_%s' % (n, d)] = dict(size=q(*sz), mid=q(*mid), down=0)
SINGLE.update(np_cage=dict(size=(4, 4), mid=(0, .3), down=0), np_clock=dict(size=(2, 1), mid=(.2, 0), down=0), np_derrick=dict(size=(14, 14), mid=(0, 0), down=0), np_derrick_low=dict(size=(14, 14), mid=(0, 0), down=0), np_boom=dict(size=(3, 3), mid=(0, 0), down=0), np_heli=dict(size=(24, 24), mid=(0, 0), down=0),
              np_kran_w=dict(size=(6, 14), mid=(-3, 0), down=0), np_kran_o=dict(size=(6, 14), mid=(3, 0), down=0), np_kran_top=dict(size=(12, 14), mid=(0, 0), down=0), np_kran_rope=dict(size=(1, 1), mid=(24, 0), down=0), np_sling=dict(size=(1, 1), mid=(0, 0), down=0), np_quarters=dict(size=(14, 30), mid=(0, 0), down=0),
              np_silo_a=dict(size=(4, 4), mid=(0, 0), down=0), np_silo_b=dict(size=(4, 4), mid=(0, 0), down=0), np_stage=dict(size=(8, 7), mid=(0, 1.3), down=0), np_third=dict(size=(4, 4), mid=(0, 0), down=0), np_valve=dict(size=(5, 3), mid=(0, -.3), down=0), np_vent=dict(size=(2, 2), mid=(0, 0), down=0),
              np_wreck=dict(size=(10, 9), mid=(0, -1.1), down=0), np_tail=dict(size=(5, 6), mid=(0, -5.2), down=0), np_eggs_a=dict(size=(3, 2), mid=(0, 0), down=0), np_eggs_b=dict(size=(3, 2), mid=(0, 0), down=0), **{'np_leg_%d' % i: dict(size=(10, 10), mid=(0, 0), down=0) for i in (1, 2, 3, 4)})
for d in 'xy':
    q = lambda w, h: (w, h) if d == 'x' else (h, w)
    for n, sz in (('ten', (7, 2)), ('last', (3, 2)), ('shaft_a', (2, 1)), ('shaft_b', (2, 1)), ('claws', (4, 1)), ('bones_a', (4, 2)), ('trail', (7, 2)), ('silt_a', (6, 2)), ('silt_b', (4, 2)), ('silt_c', (4, 3)), ('weed', (4, 1)), ('run_c', (4, 1)), ('gen_a', (3, 6)), ('gen_b', (3, 6))): SINGLE['np_%s_%s' % (n, d)] = dict(size=q(*sz), mid=(0, 0), down=0)
SINGLE.update(np_fire=dict(size=(12, 2), mid=(0, 0), down=0), np_cross=dict(size=(2, 2), mid=(0, 0), down=0), **{'np_bay_' + c: dict(size=(7, 2), mid=(0, 0), down=0) for c in 'abcdef'})
for d in 'xy': SINGLE['np_lane_' + d] = SINGLE['np_keep_' + d] = dict(size=(4, 2) if d == 'x' else (2, 4), mid=(0, 0), down=0)
SINGLE.update(np_den=dict(size=(5, 5), mid=(0, 0), down=0), np_bones_b=dict(size=(4, 3), mid=(0, 0), down=0), np_rim=dict(size=(10, 10), mid=(0, 0), down=0))
MARKET = ['back_' + c for c in ('red', 'blue', 'green', 'rust')] + ['veg', 'fish', 'eel', 'cloth', 'junk', 'rope', 'brolly', 'sausage', 'tins', 'lamps', 'herbs', 'tinker', 'bread', 'guns', 'empty']      # tools/art_market.py
SINGLE.update({'mk_%s_%s' % (n, d): dict(size=(3, 1) if d == 'x' else (1, 3), mid=(0, 0), down=0) for n in MARKET for d in 'xy'})
SINGLE.update(br_deck_a=dict(size=(6, 6), mid=(0, 0), down=0), br_deck_b=dict(size=(6, 5), mid=(0, 0), down=0), br_drum_x=dict(size=(3, 1), mid=(0, 0), down=0), br_drum_y=dict(size=(1, 3), mid=(0, 0), down=0), kz_dips_x=dict(size=(2, 1), mid=(0, 0), down=0), kz_dips_y=dict(size=(1, 2), mid=(0, 0), down=0))
SINGLE.update({'br_pier_' + n: (0, 0) for n in 'abc'})
# the places of the bosses (tools/art_lairs.py): (width along x, depth) of what has an _x and a _y, then what has one picture
for n, sz in dict(kwall_a=(4, 1), kwall_b=(4, 1), kwall_c=(4, 1), cwall_a=(4, 1), cwall_b=(4, 1), cwall_c=(4, 1), chair=(3, 2), bench_fa=(3, 1), bench_fb=(3, 1), bench_ba=(3, 1), bench_bb=(3, 1), table=(4, 2), rail=(2, 1), riser=(4, 2), piano=(2, 4), pane_a=(2, 1), pane_b=(2, 1), pane_c=(3, 1), pane_d=(2, 1),
                  shadow_a=(2, 2), shadow_b=(2, 2), shadow_c=(2, 2), helio=(1, 1), maptable=(5, 3), mapwall_a=(4, 1), mapwall_b=(4, 1), cradle=(2, 1), chairs=(4, 1), medplant=(3, 1), mainswitch=(2, 1), forms=(2, 1), ladle=(3, 2), moulds=(4, 1), unfinished=(3, 3), coats=(4, 1)).items():
    m_ = {'piano': (0, .25), 'unfinished': (-.08, .45)}.get(n, (0, 0)); SINGLE['bo_%s_x' % n] = dict(size=sz, mid=m_, down=0); SINGLE['bo_%s_y' % n] = dict(size=sz[::-1], mid=m_[::-1], down=0)
SINGLE.update({'bo_' + n: dict(size=sz, mid=(0, 0), down=0) for n, sz in dict(column_k=(1, 1), column_c=(1, 1), candelabra=(1, 1), chandelier=(3, 3), stalls_a=(3, 1), stalls_b=(3, 1), stalls_c=(3, 1), organ=(10, 2), console=(2, 2), podium=(1, 1), drums=(2, 2), player_a=(1, 1), player_b=(1, 1), player_c=(1, 1), harp=(1, 1),
                                                                       splash_a=(3, 3), splash_b=(2, 2), lectern=(1, 1), flag=(1, 1), footlights=(4, 1)).items()})
# the Weltkauf (tools/art_weltkauf.py, art_weltkauf_b.py): (width along x, depth) and where the middle of that lies in the model
for n, sz in dict({'arc_' + c: (4, 1) for c in 'abcdef'}, **{'gate_' + c: (12, 1) for c in ('home', 'food', 'toys', 'style')}, **{'w_%s_%s' % (k, c): (4, 1) for k in ('home', 'food', 'toys', 'style', 'radio') for c in 'ab'}, **{'%s_%s' % (k, c): (4, 1) for k in ('shelf', 'part') for c in 'abcd'}, **{'%s_%s' % (k, c): (4, 1) for k in ('cooler', 'cold', 'tvwall', 'glass', 'plants') for c in 'ab'},
                  **{'dum_' + c: (1, 1) for c in 'abcdef'}, **{'snap_' + c: (1, 1) for c in 'abc'}, **{'fac_' + c: (8, 1) for c in 'abc'}, **{n: (2, 1) for n in ('sofa_a', 'sofa_a_b', 'sofa_b', 'sofa_b_b')}, escal=(2, 7), banner=(10, 1), board=(2, 1), rollgate=(8, 1), ropes=(3, 1), till=(3, 1), till_b=(3, 1), freezer=(3, 1), trolley=(1, 1), trolley_t=(1, 1), trolleys=(3, 1), barricade=(4, 1), fruit=(3, 2), pallet=(1, 1),
                  armchair=(1, 1), armchair_b=(1, 1), dbed=(2, 2), bunk=(2, 1), kitchen=(4, 1), wallunit=(4, 1), rug_b=(3, 2), rug_c=(3, 2), tag=(1, 1), arrow_p=(2, 1), arrow_n=(2, 1), washing=(4, 1), bath=(3, 2), carpets=(3, 1), mattress=(2, 1), racklong=(3, 1), cabins=(4, 1), mirror3=(2, 1), shoewall=(4, 1), teddy=(2, 2), blocks=(3, 1), toyshelf=(4, 1), slide=(4, 1), rocket=(2, 1), border=(4, 1), trainset=(3, 2),
                  tvstack=(2, 1), showcase=(3, 1), radios=(4, 1), viewers=(3, 2), servo=(1, 1), car_a=(2, 4), car_b=(2, 4), car_c=(2, 4), car_d=(2, 4), car_e=(2, 4), komet=(2, 4), komet_off=(2, 4), van=(2, 4), carcover=(2, 4), bay=(3, 5), zebra=(4, 4), garage=(8, 1), switch=(2, 1), director=(3, 2), selle=(2, 1), boxes=(4, 1), studio=(3, 2), tapes=(4, 1), haus=(5, 1), gnomes=(2, 1), gnome=(1, 1), soil=(2, 1), barrier=(4, 1), valet=(3, 2), vault=(4, 1), entrance=(18, 2), pylon=(3, 2), shelter=(5, 2), raid=(4, 1), loot=(3, 1), arch=(1, 1)).items():
    m_ = {'fac_': (0, -.5), 'gara': (0, -.5), 'dire': (0, .1), 'entr': (0, -1.0), 'pylo': (0, -.45), 'stud': (0, .3)}.get(n[:4], (0, 0)); SINGLE['wk_%s_x' % n] = dict(size=sz, mid=m_, down=0); SINGLE['wk_%s_y' % n] = dict(size=sz[::-1], mid=m_[::-1], down=0)
SINGLE.update({'wk_' + n: dict(size=sz, mid=(0, 0), down=0) for n, sz in dict({'totem_' + k: (1, 1) for k in ('food', 'home', 'toys', 'style', 'radio', 'garden')}, **{'deck_' + c: (1, 1) for c in 'abcd'}, pillar=(1, 1), fountain=(6, 6), xmas=(3, 3), info=(4, 4), planter=(3, 3), palm=(1, 1), kiosk=(3, 3), clock=(1, 1), horn=(1, 1), bin=(1, 1), tins=(1, 1), nest=(5, 5), baskets=(1, 1), table_low=(2, 1), dining=(2, 2), rug_a=(3, 3), lamps=(2, 2), dumheap=(2, 2),
                                                                        dais=(3, 3), rackround=(2, 2), castle=(6, 6), ballpit=(5, 5), trunk=(3, 3), shed=(4, 3), cash=(2, 2), corner_s=(1, 1), corner_l=(1, 1)).items()})
# the Weltkauf as a building (tools/art_weltkauf_d.py): roofs reach half a metre further to the front than their tiles; the flank stands on the near side of them
SINGLE.update({'wk_roof_' + c: dict(size=(8, 8), mid=(0, -.5), down=.3) for c in 'abcdef'}); SINGLE.update({'wk_gh_' + c: dict(size=(8, 8), mid=(0, 0), down=0) for c in ('a', 'b', 'hole')}); SINGLE.update({'wk_ghr_' + c: dict(size=(8, 8), mid=(0, 0), down=0) for c in 'ab'})
SINGLE.update(wk_dome=dict(size=(13, 13), mid=(0, 0), down=.3), wk_flank_x=dict(size=(8, 1), mid=(0, 0), down=0), wk_flank_y=dict(size=(1, 8), mid=(0, -.5), down=0))
for n, w in dict({'rw_' + a + b: 4 for a in 'abcd' for b in 'wpsf'}, **{'rw3_' + a: 3 for a in 'abcd'}, lw2=2, lw3=3, lw7=7, lwdoor=3).items(): SINGLE['wk_%s_x' % n] = dict(size=(w, 1), mid=(0, 0), down=0); SINGLE['wk_%s_y' % n] = dict(size=(1, w), mid=(0, 0), down=0)
SINGLE.update({'fl_%s_%s' % (n, d): dict(size=(4, 1) if d == 'x' else (1, 4), mid=(0, 0), down=0) for n in ('bare', 'seed', 'turnip', 'potato') for d in 'xy'}); SINGLE['fl_scarecrow'] = (0, 0)
SINGLE.update(hd_list=dict(size=(3, 1), mid=(0, 0), down=0), **{'hd_%s_%d' % (n, i): dict(size=(3, 1), mid=(0, 0), down=0) for n in ('stall', 'table') for i in range(1, 9)})
for d in 'xy':
    for n, sz in (('issue', (4, 1)), ('scales', (1, 1)), ('rail', (4, 1)), ('wire', (9, 1)), ('blanket_a', (3, 1)), ('blanket_b', (3, 1))): SINGLE['hd_%s_%s' % (n, d)] = dict(size=sz if d == 'x' else sz[::-1], mid=(0, 0), down=0)
def thinned(im, j, a, b):
    """a picture that thins out between the heights a and b (metres): the trunk of a fir that goes on above what one sees, or down into the haze"""
    A = np.asarray(im).copy(); h = (j['anchor'][1] - np.arange(A.shape[0])) / (58.8 * j['s']); k = np.clip((b - h) / (b - a), 0, 1); k = k * k * (3 - 2 * k); A[..., 3] = (A[..., 3] * k[:, None]).astype(np.uint8); im = Image.fromarray(A, 'RGBA'); t = im.getchannel('A').point(lambda v: 255 if v > 3 else 0).getbbox()
    return im.crop(t), dict(j, anchor=[j['anchor'][0] - t[0], j['anchor'][1] - t[1]], h=min(j['h'], max(a, b, 0)))
def foot_line(F, ax, ay, w):
    """px from the top of a picture, for every 24 px of its width, where the thing stands on the ground"""
    out = []
    for i in range(math.ceil(w / 24)):
        d = i * 24 + 12 - ax; q = [(a, b) for a, b in zip(F, F[1:]) if a[0] <= d <= b[0]]
        y = q[0][0][1] + (q[0][1][1] - q[0][0][1]) * (d - q[0][0][0]) / max(1, q[0][1][0] - q[0][0][0]) if q else F[0][1] + (F[0][0] - d) / -2 if d < F[0][0] else F[-1][1] - (d - F[-1][0]) / 2
        out.append(round(ay + y, 1))
    return out
def drifted(im, at, s, size, seed):
    """a street of planks on sand: the sand has crept over it from both sides and lies on it in places, so that the ground itself is seen there"""
    A = np.asarray(im).astype(np.float32); y, x = np.mgrid[0:A.shape[0], 0:A.shape[1]].astype(np.float32); u, v = (x - at[0]) / s / 48, (y - at[1]) / s / 24; tx, ty = (u + v) / 2, (v - u) / 2
    def noise(k, n):
        r = np.random.RandomState((seed + n) % 2 ** 31).rand(64, 64).astype(np.float32); a, b = tx / k + 20, ty / k + 20; i, j = np.floor(a).astype(int), np.floor(b).astype(int); f, g = a - i, b - j; f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g); q = lambda i, j: r[i % 64, j % 64]
        return (q(i, j) * (1 - f) + q(i + 1, j) * f) * (1 - g) + (q(i, j + 1) * (1 - f) + q(i + 1, j + 1) * f) * g
    wide = min(size); across = ty if size[0] > size[1] else tx; side = np.clip(1 - np.minimum(across, wide - across) / 1.1, 0, 1); n = noise(1.5, 1) * .55 + noise(.5, 2) * .28 + noise(.13, 3) * .17
    A[..., 3] *= np.clip((n - .30 - .20 * side ** 1.5) / .07, 0, 1); return Image.fromarray(A.astype(np.uint8), 'RGBA')
def raw(n):
    f = os.path.join(RAW, n + '.png')
    if not os.path.exists(f): return None, None
    return Image.open(f).convert('RGBA'), json.load(open(f[:-4] + '.json'))
def base_of(im, s, n=STEP):
    """for every n px (logical) of width the lowest row with something in it, in logical px from the top"""
    a = np.asarray(im.getchannel('A')) > 90; out = []
    for x in range(0, math.ceil(im.width / s), n):
        c = a[:, int(x * s):int((x + n) * s)].any(1); y = np.nonzero(c)[0]; out.append(round(float(y[-1]) / s, 1) if len(y) else 0.0)
    return out
def water_line(im, s, thin=7):
    """for every 24th px (logical) of width, exactly there, how far down the thing meets the water; ropes and oars that hang down do not count"""
    a = np.asarray(im.getchannel('A').filter(ImageFilter.MinFilter(thin)).filter(ImageFilter.MaxFilter(thin))) > 90; xs = np.nonzero(a.any(0))[0]; out = []
    for i in range(math.ceil(im.width / s / 24) + 1):
        x = xs[np.argmin(abs(xs - i * 24 * s))] if len(xs) else 0; near = len(xs) and abs(x - i * 24 * s) <= 24 * s; out.append(round(float(np.nonzero(a[:, x])[0][-1]) / s, 1) if near else 0.0)
    return out
def save(im, cat, name):
    p = os.path.join(ROOT, 'assets', cat, name + '.webp'); im.save(p, quality=91, alpha_quality=100, method=5); saved.append(p)
def load(p): return json.load(open(os.path.join(ROOT, p)))
saved = []; PM, RM = load('assets/props/manifest.json'), load('assets/roofs/manifest.json')
KP = os.path.join(ROOT, 'data/kit.json'); OUT = {k: v for k, v in json.load(open(KP)).items() if k != '_doc'} if os.path.exists(KP) else {}

for kid, D in K.items():
    if ONLY and kid not in ONLY: continue
    shell, sj = raw(D.get('shell', D['raw'] + '_shell'))
    if shell is None and not ('loose' in D and raw(D['raw'] + '_' + D['parts'][0])[0]): print('  ~', kid, 'is not rendered yet'); continue
    # ---- the plan
    if 'loose' in D:
        L = D['loose']; g = {(x, z): '.' for x in range(min(b[0] for b in L), max(b[2] for b in L)) for z in range(min(b[1] for b in L), max(b[3] for b in L))}
        g.update({(x, z): '#' for b in L for x in range(b[0], b[2]) for z in range(b[1], b[3])})
    elif 'grid' in D: g = dict(D['grid'])
    elif 'plan' in D and 'block' not in D:
        P = PLANS[D['plan']]; g = grid(P['plan'], P['x0'], P['z0'])
        if 'door' in D:                                  # a house: walls from the model, the room flooded from inside
            g = {t: '#' if c in '#o' else '.' for t, c in g.items()}
            g.update({t: ('#' if c == '#' else '.') for t, c in D['fix'].items()}); q = [D['seed']]; dx, dz = D['door']; g[(dx, dz)] = ','
            while q:
                t = q.pop()
                if g.get(t) != '.': continue
                g[t] = '_'; q += [(t[0] + a, t[1] + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            for k in (1, 2):                              # two steps of path in front of the door
                if g.get((dx, dz + k), '.') == '.': g[(dx, dz + k)] = ','
            if D['turn']: g = {(z, x): c for (x, z), c in g.items()}
    else:
        x0, z0, x1, z1 = D['block']; g = {(x, z): '#' for x in range(x0, x1) for z in range(z0, z1)}
        for a, b, c, d, ch in D.get('extra', []): g.update({(x, z): ch for x in range(a, c) for z in range(b, d)})
        if 'extra' in D: z1 = max(t[1] for t in g) + 1; g = {(x, z): g.get((x, z), '.') for x in range(x0, x1) for z in range(z0, z1)}
    # ---- the pieces
    parts = D.get('parts', []); boxes = {}
    if parts == 'boxes': boxes = {n: b for n, b in PLANS[D['plan']]['teile'].items() if n not in ('boden', 'vorplatz')}; parts = list(boxes)
    x0, z0 = min(t[0] for t in g), min(t[1] for t in g); x1, z1 = max(t[0] for t in g) + 1, max(t[1] for t in g) + 1
    got = {}
    for n in [f[0] for f in D.get('flat', [])] + list(parts):
        im, j = raw('%s_%s' % (D['raw'], n))
        if im is None: print('  ~', kid, n, 'is missing'); continue
        got[n] = (im, j)
    if 'front' in got and 'offen' in got:                # what stands in front of an open room: the shape is its own, the colours are those of the whole picture
        (fi, fj), (oi, oj) = got['front'], got['offen']; dx, dy = round(oj['anchor'][0] - fj['anchor'][0]), round(oj['anchor'][1] - fj['anchor'][1])
        skin = oi.crop((dx, dy, dx + fi.width, dy + fi.height)); al = np.minimum(np.asarray(skin.getchannel('A')), np.asarray(fi.getchannel('A'))); skin.putalpha(Image.fromarray(al)); got['front'] = (skin, fj)
    W, H = x1 - x0, z1 - z0; at = lambda x, z: ((x - z) * 48.0, (x + z) * 24.0)
    def back_line(j, width, s):
        """for every pixel column the row where the room ends at the back"""
        ax, ay = j['anchor']; room = [(at(x, z)[0], at(x, z)[1]) for (x, z), c in g.items() if c == '_']
        line = {u: min(y + abs(u - x) / 2 for x, y in room if abs(u - x) <= 48) for u in range(int(min(x for x, y in room)) - 47, int(max(x for x, y in room)) + 48) if any(abs(u - x) <= 48 for x, y in room)}
        a, b = min(line), max(line); foot = lambda u: line[u] if u in line else line[a] + (a - u) / 2 if u < a else line[b] + (u - b) / 2
        return np.array([foot(round((i - ax) / s)) for i in range(width)]) * s + ay
    if 'door' in D and 'offen' in got:                   # an open house: the floor lies flat, the walls behind it stand (bushes at the back of the house belong behind them)
        im, j = got['offen']; s = j['s']; ax, ay = j['anchor']; px = back_line(j, im.width, s); al = np.asarray(im.getchannel('A')); row = np.arange(im.height)[:, None]
        fl, bk = im.copy(), im.copy(); fl.putalpha(Image.fromarray(np.where(row >= px[None, :] - 5 * s, al, 0).astype(np.uint8))); bk.putalpha(Image.fromarray(np.where(row <= px[None, :] + 1, al, 0).astype(np.uint8)))
        got['offen'] = (fl, j); bb = bk.getchannel('A').getbbox(); bk = bk.crop((0, bb[1], im.width, bb[3])); got['hinten'] = (bk, dict(j, anchor=[ax, ay - bb[1]])); parts = ['hinten'] + list(parts)
        foot_of = [round((min(float(px[int(x * s)]), float(px[min(im.width, int((x + 24) * s)) - 1])) - bb[1]) / s - 14, 1) for x in range(0, math.ceil(im.width / s), 24)]      # 14 further back: a bed that stands against the wall is in front of it
    if 'boat' in D and 'hinten' in got: im, j = got['hinten']; s = j['s']; px = back_line(j, im.width, s); foot_of = [round(min(float(px[int(x * s)]), float(px[min(im.width, int((x + 24) * s)) - 1])) / s, 1) for x in range(0, math.ceil(im.width / s), 24)]
    if 'boat' in D and 'hinten' in got:                  # the counter (or the locker, in a boat that lies the other way) once more by itself: who stands behind it is behind it
        im, j = got['hinten']; s = j['s']; u0, v0, u1, v1, hh = dict(jun_s=(1.42, -.71, 2.58, 1.71, 1.05), fin_s=(1.96, -.65, 3.06, 1.65, 1.0), way_s=(2.64, -1.17, 3.76, 1.17, 1.02), jun_e=(1.41, 3.94, 2.21, 4.52, 1.44), fin_e=(1.47, 4.4, 2.22, 4.95, 1.36), way_e=(1.45, 5.11, 2.22, 5.66, 1.39))[kid[3:8]]; q = lambda x, z, h: (j['anchor'][0] + at(x, z)[0] * s, j['anchor'][1] + (at(x, z)[1] - h * 58.8) * s)
        mk = Image.new('L', im.size, 0); ImageDraw.Draw(mk).polygon([q(u0, v1, -.02), q(u1, v1, -.02), q(u1, v0, -.02), q(u1, v0, hh), q(u0, v0, hh), q(u0, v1, hh)], fill=255)
        t = im.copy(); t.putalpha(Image.fromarray(np.minimum(np.asarray(im.getchannel('A')), np.asarray(mk)))); bb = t.getchannel('A').getbbox(); got['tisch'] = (t.crop(bb), dict(j, anchor=[j['anchor'][0] - bb[0], j['anchor'][1] - bb[1]], box=[u0, v0, u1, v1], h=hh)); parts = list(parts) + ['tisch']
    E = dict(name=D['name'], size=[W, H], org=[-x0, -z0], roof='%s_%dx%d' % (kid, W, H))
    if 'side' in D: E['side'] = D['side']
    if shell:
        ox, oy = at(x0, z0); s = sj['s']; save(shell, 'roofs', E['roof'])
        RM[E['roof']] = dict(anchor=[round(sj['anchor'][0] / s + ox, 1), round(sj['anchor'][1] / s + oy, 1)], size=[W, H], s=s)
        E['base'], E['step'] = base_of(shell, s), STEP
        if 'line' in D:                                  # the canopy: as if the front of the house were all there is
            a, b, zf = D['line']; u0, v0 = sj['anchor'][0] / s, sj['anchor'][1] / s
            for i, v in enumerate(E['base']):
                x = ((i + .5) * STEP - u0) / 48 + zf
                if (a - 5) <= x <= b + 1 and v: E['base'][i] = min(v, round(v0 + (x + zf) * 24, 1))
    else: del E['roof']
    if 'loose' in D: BL = {(x, z): b[4] for b in D['loose'] for x in range(b[0], b[2]) for z in range(b[1], b[3])}
    flat, plist, hi, kinds = [], [], {}, {}
    for n, ins in D.get('flat', []):
        if n not in got: continue
        im, j = got[n]; s = j['s']; nm = '%s_%s' % (kid, n); save(im, 'props', nm); cx, cy = at(.5, .5)
        PM[nm] = dict(anchor=[round(j['anchor'][0] / s + cx, 1), round(j['anchor'][1] / s + cy, 1)], size=[1, 1], height=0, s=s); flat.append([nm, -x0, -z0, ins])
        # tiles whose ground is painted: the middle of the tile is in the picture
        al = np.asarray(im.getchannel('A'))
        for (x, z) in g:
            px, py = at(x + .5, z + .5); u, v = int(j['anchor'][0] + px * s), int(j['anchor'][1] + py * s)
            if 0 <= u < im.width and 0 <= v < im.height and al[v, u] > 150: hi[(x, z)] = 1
    for n in parts:
        if n not in got: continue
        im, j = got[n]; s = j['s']; b = D.get('low', {}).get(n) or boxes.get(n, j['box']); h = boxes[n][4] if n in boxes else j['h']; nm = '%s_%s' % (kid, n)
        tx, tz, ex, ez = math.floor(b[0] + .1), math.floor(b[1] + .1), math.ceil(b[2] - .1), math.ceil(b[3] - .1); ex, ez = max(ex, tx + 1), max(ez, tz + 1)
        cx, cy = at((tx + ex) / 2, (tz + ez) / 2); save(im, 'props', nm)
        PM[nm] = dict(anchor=[round(j['anchor'][0] / s + cx, 1), round(j['anchor'][1] / s + cy, 1)], size=[ex - tx, ez - tz], height=round(h, 2), s=s)
        if n in D.get('foot', {}): PM[nm]['foot'] = foot_line(D['foot'][n], j['anchor'][0] / s, j['anchor'][1] / s, im.width / s)
        if n == 'hinten': PM[nm]['base'] = foot_of
        elif n in D.get('base', []): PM[nm]['base'] = base_of(im, s, 24)
        else: PM[nm]['edge'] = [round(b[2] - tx, 2), round(b[3] - tz, 2)]
        plist.append([nm, tx - x0, tz - z0, 0 if D['outside'](n) else 1])
        if n == 'hinten' or 'loose' in D: continue
        kind = 1 if D.get('solid', lambda n: h >= 1.9)(n) or (h >= 1.9 and n not in ('west', 'nord', 'sued', 'ost', 'rampe', 'einfahrt', 'aussen', 'schild')) else 2
        for x in range(math.floor(b[0]), math.ceil(b[2])):
            for z in range(math.floor(b[1]), math.ceil(b[3])):
                if g.get((x, z)) == '#' and min(x + 1, b[2]) - max(x, b[0]) > .15 and min(z + 1, b[3]) - max(z, b[1]) > .15: kinds[(x, z)] = 1 if kind == 1 or kinds.get((x, z)) == 1 else 2
    E['plan'] = [''.join(g.get((x, z), '.') for x in range(x0, x1)) for z in range(z0, z1)]
    E['flat'], E['parts'] = flat, plist
    if D.get('zb'): E['zb'] = {'%s_%s' % (kid, n): v for n, v in D['zb'].items()}
    if D.get('inner'): E['inner'] = [[a - x0, b - z0, c, d] for a, b, c, d in D['inner']]
    elif 'door' in D:
        r = [t for t, c in g.items() if c == '_']; a, b = min(t[0] for t in r), min(t[1] for t in r); E['inner'] = [[a - x0, b - z0, max(t[0] for t in r) + 1 - a, max(t[1] for t in r) + 1 - b]]
        dx, dz = D['door'] if not D['turn'] else D['door'][::-1]; E['door'] = [dx - x0, dz - z0]
    if 'loose' in D: kinds = BL
    bl = []; dflt = 1 if not plist or 'door' in D else 2
    for z in range(z0, z1):
        x = x0
        while x < x1:
            if g.get((x, z)) != '#': x += 1; continue
            k = kinds.get((x, z), dflt); a = x
            while x < x1 and g.get((x, z)) == '#' and kinds.get((x, z), dflt) == k: x += 1
            bl.append([a - x0, z - z0, x - a, 1, k])
    E['blocks'] = bl
    pv = []
    for z in range(z0, z1):
        x = x0
        while x < x1:
            if (x, z) not in hi: x += 1; continue
            a = x
            while x < x1 and (x, z) in hi: x += 1
            pv.append([a - x0, z - z0, x - a])
    E['paved'] = pv; OUT[kid] = E
    if 'boat' in D:                                      # what stands on deck is in the way; `deck` = where there are boards under one's feet ([x, y, width])
        E['blocks'] += [[x - x0, z - z0, 1, 1, 2] for (x, z), c in sorted(D['boat'].items()) if c == 'g']; E['deck'] = []
        for z in range(z0, z1):
            for a in re.finditer('[^.]+', ''.join(D['boat'].get((x, z), '.') for x in range(x0, x1))): E['deck'].append([a.start(), z - z0, a.end() - a.start()])
        for pt in D['paints']:
            sh, j2 = raw('%s_%s_shell' % (D['raw'], pt)); k2 = '%s_%s' % (kid, pt); F = dict(E, of=kid, roof='%s_%dx%d' % (k2, W, H)); q = j2['s']; ox, oy = at(x0, z0); save(sh, 'roofs', F['roof']); F['base'] = base_of(sh, q); OUT[k2] = F
            RM[F['roof']] = dict(anchor=[round(j2['anchor'][0] / q + ox, 1), round(j2['anchor'][1] / q + oy, 1)], size=[W, H], s=q)
    if 1: print('%-12s %dx%d  %d parts  %d blocks' % (kid, W, H, len(plist), len(bl)))
    if '--ascii' in sys.argv: print('\n'.join(E['plan']))

for n, mid in SINGLE.items():
    if ONLY and n not in ONLY: continue
    im, j = raw(n)
    if im is None: continue
    if isinstance(mid, dict) and 'fade' in mid: im, j = thinned(im, j, *mid['fade'])
    b, s = j['box'], j['s']; w, d = b[2] - b[0], b[3] - b[1]
    sz = None
    if isinstance(mid, dict): sz, mid, down = list(mid['size']), mid['mid'], mid['down']; w, d = sz
    elif mid is not None: w = d = .6
    if 'blanket' in n: w, d = (w, .1) if w > d else (.1, d)          # cloth on a line: sorted by where it hangs, or it lies over the bed beside it
    sz = sz or [max(1, round(w)), max(1, round(d))]; cx, cz = mid or ((b[0] + b[2]) / 2, (b[1] + b[3]) / 2); ux, uy = (cx - cz) * 48, (cx + cz) * 24
    if n.startswith('wh_walk'): im = drifted(im, j['anchor'], s, sz, zlib.crc32(n.encode()))
    if n.startswith('gw_edge_'):                          # the edge of a deck: what hangs below it is drawn under all planks (scripts/world/ext/height.gd), the railing among the people
        A = np.asarray(im).copy(); yy, xx = np.mgrid[0:A.shape[0], 0:A.shape[1]]; u = (xx - j['anchor'][0]) / s; v = (yy - j['anchor'][1]) / s; deep = v > (u / 2 if n[-1] == 'x' else -u / 2) + 4.03 * 48 - 1; L = A.copy(); L[..., 3] = np.where(deep, A[..., 3], 0); A[..., 3] = np.where(deep, 0, A[..., 3])
        low = Image.fromarray(L, 'RGBA'); save(low, 'props', n + '_low'); PM[n + '_low'] = dict(anchor=[round(j['anchor'][0] / s + ux, 1), round(j['anchor'][1] / s + uy, 1)], size=sz, height=0, s=s); im = Image.fromarray(A, 'RGBA')
        if n.startswith('gw_edge_o'): continue
    save(im, 'props', n); PM[n] = dict(anchor=[round(j['anchor'][0] / s + ux, 1), round(j['anchor'][1] / s + uy, 1)], size=sz, height=round(j['h'], 2), s=s, edge=[round(sz[0] / 2 + w / 2, 2), round(sz[1] / 2 + d / 2, 2)])
    if re.match('dm_(pile|reed|ribs)', n): PM[n]['line'] = base_of(im, s, 24)      # it stands or swims in the water: where its picture meets the surface, for what the water mirrors (ext/afloat.gd)
    if re.match('dm_(row|garden|mill|steeple)', n): ln = water_line(im, s); k = range(len(ln)); PM[n]['water'] = [round(max(ln[i], max(ln[i - 1] if i else 0, ln[i + 1] if i + 1 < len(ln) else 0) - 14), 1) if 'row' in n else ln[i] if ln[i] > max(ln) - (110 if n == 'dm_mill' else 160) else 0.0 for i in k]
    if 'jetty' in n and down:                            # its piles go down to the mud: that far below its edge the sea begins to climb
        ax, ay = PM[n]['anchor']; k = .5 if n[9:] in ('x_side', 'y_end') else -.5; PM[n]['foot'] = [round(ay + (i * 24 + 12 - ax) * k + 24 + down * 58.8, 1) for i in range(math.ceil(im.width / s / 24))]
    if n.startswith('np_leg'): ax, ay = PM[n]['anchor']; PM[n]['foot'] = [round(ay + 156 * max(0, 1 - ((i * 24 + 12 - ax) / 318) ** 2) ** .5, 1) for i in range(math.ceil(im.width / s / 24))]      # round: that is where the sand begins
for new, old in ((PM, 'props'), (RM, 'roofs')):                  # the lit windows (tools/kit_glow.py) stay with their house
    for k, v in json.load(open(os.path.join(ROOT, 'assets', old, 'manifest.json'))).items():
        if 'glow' in v and k in new: new[k].setdefault('glow', v['glow'])
json.dump(dict(sorted(PM.items())), open(os.path.join(ROOT, 'assets/props/manifest.json'), 'w'), indent=0)
json.dump(RM, open(os.path.join(ROOT, 'assets/roofs/manifest.json'), 'w'), indent=1)
with open(KP, 'w') as f:
    doc = 'City kit: buildings with modelled rooms. Generated by tools/kit.py (see there), read by scripts/systems/buildings.gd and tools/maplib.py.'
    f.write('{\n "_doc": %s' % json.dumps(doc) + ''.join(',\n %s: %s' % (json.dumps(k), json.dumps(v)) for k, v in sorted(OUT.items())) + '\n}\n')
if saved:
    import subprocess; subprocess.run([sys.executable, '-I', os.path.join(ROOT, 'tools/imp_bc7.py')] + saved, check=True)
print(len(saved), 'pictures')
