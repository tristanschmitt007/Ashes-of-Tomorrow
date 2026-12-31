"""Inventory icons (128 px, shown in 64 px slots) cut from the preview renders of the Tripo equipment models.

usage: art_tripo_icons.py [--sheet out.png]
Source: /mnt/project-files/assets/tripo/ausruestung/<name>_vorschau.png (600 px render on a flat dark background).
The background is keyed out from the picture border inwards, the object is fitted into the frame and gets the
dark contour and soft shadow of the older icons. Writes assets/ui/icons/t_<item>.png. The table below is the
mapping model -> icon id -> item ids; tools/apply_equipment.py writes the icon ids into the item data.
"""
import os, sys, glob
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage
SRC = '/mnt/project-files/assets/tripo/ausruestung/'
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'assets', 'ui', 'icons')
MAP = {  # model prefix -> [item ids]; the first id names the icon
 'eigen_01': ['revolver', 'revolver_long'], 'eigen_02': ['shotgun_pump', 'shotgun_combat', 'u_kingmaker'], 'eigen_03': ['crossbow'], 'eigen_04': ['flamer_makeshift', 'flamer', 'u_cinder_psalm'], 'eigen_05': ['machinegun_light'],
 'eigen_06': ['laser_rifle', 'laser_carbine', 'u_halden_lance'], 'eigen_07': ['coil_rifle'], 'eigen_08': ['chainblade'], 'eigen_09': ['power_fist'], 'eigen_10': ['mace_gear'],
 # the second batch of own designs: each stands for the weapons that shared one of the old drawn pictures
 'eigen_11': ['pistol_9mm', 'pistol_22', 'pistol_silenced', 'u_last_patrol'], 'eigen_12': ['pistol_heavy', 'pistol_machine'],
 'eigen_13': ['pistol_makeshift', 'pistol_flare', 'nail_driver', 'smg_makeshift'], 'eigen_14': ['shotgun_sawn', 'shotgun_pipe', 'shotgun_double'],
 'eigen_15': ['knife', 'shiv', 'knife_combat', 'knife_throwing', 'u_nest_tooth'], 'eigen_16': ['machete', 'cleaver', 'sword_scrap', 'blade_mono'],
 'eigen_17': ['laser_pistol', 'laser_cutter', 'coil_pistol', 'u_footnote'], 'eigen_18': ['machinegun', 'rivet_gun', 'minigun'],
 'eigen_19': ['launcher', 'launcher_grenade'], 'eigen_20': ['arc_projector', 'plasma_caster', 'alien_emitter'],
 'eigen_21': ['axe_fire'], 'eigen_22': ['pipe', 'club_nail', 'rebar'], 'eigen_23': ['shock_baton', 'baton'],
 'eigen_24': ['sledgehammer', 'hammer_power', 'u_registrar_stamp', 'u_grudge'], 'eigen_25': ['spear', 'spear_boar', 'u_thornmother'],
 'eigen_26': ['knuckles', 'knuckles_spiked', 'claw_glove', 'shock_glove', 'u_handshake'], 'eigen_27': ['molotov'], 'eigen_28': ['dynamite'],
 '01_': ['overalls'], '02_': ['medic_armor'], '03_': ['frame_harness'], '04_': ['diver_cuirass'], '05_': ['helmet'], '06_': ['helmet_combat'],
 '07_': ['gasmask'], '08_': ['helmet_visor'], '09_': ['flak_vest'], '10_': ['jacket'], '11_': ['combat_armor'], '12_': ['combat_armor_mk2'],
 '13_': ['power_frame_assault'], '14_': ['hazmat_heavy'], '15_': ['power_frame'], '16_': ['medic_frame'], '17_': ['helmet_riot'], '18_': ['gasmask_sealed'],
 '19_': ['welding_mask'], '20_': ['hazmat_hood'], '21_': ['leather_armor'], '22_': ['leather_reinforced'], '23_': ['utility_vest'], '24_': ['apron_armor'],
 '25_': ['rifle_assault', 'rifle_battle', 'smg_9mm', 'smg_45'], '26_': ['rifle_carbine'], '27_': ['rifle_hunting'], '28_': ['rifle_sniper', 'rifle_amr', 'u_three_seventeen'], '29_': ['bat_baseball'], '30_': ['tire_iron', 'e2_crowbar'],
 '31_': ['wrench'], '32_': ['club_wood'], '33_': ['grenade_frag'], '34_': ['grenade_plasma'], '35_': ['grenade_emp'], '36_': ['grenade_smoke'],
 '37_': ['plasma_pistol'], '38_': ['arc_pistol'],
 'muni_01': ['ammo_22'], 'muni_02': ['ammo_9mm'], 'muni_03': ['ammo_357'], 'muni_04': ['ammo_45'], 'muni_05': ['ammo_556'], 'muni_06': ['ammo_rifle'],
 'muni_07': ['ammo_762'], 'muni_08': ['ammo_50'], 'muni_09': ['ammo_shells'], 'muni_10': ['ammo_bolt'], 'muni_11': ['ammo_nail'], 'muni_12': ['ammo_flare'],
 'muni_13': ['ammo_fuel'], 'muni_14': ['ammo_40mm'], 'muni_15': ['ammo_rocket'], 'muni_16': ['ammo_cell'], 'muni_17': ['ammo_core'], 'muni_18': ['ammo_coil'],
}
SIZE = 128

def cut(path):
    im = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
    bg = np.median(np.concatenate([im[:4].reshape(-1, 3), im[-4:].reshape(-1, 3)]), axis=0)
    dist = np.abs(im - bg).max(axis=2)
    cand = dist < 11
    lab, n = ndimage.label(cand)
    edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    back = np.isin(lab, list(edge))
    alpha = (~back).astype(np.float32)
    alpha = ndimage.binary_opening(alpha > 0.5, iterations=1).astype(np.float32)        # drop specks
    alpha = ndimage.gaussian_filter(alpha, 0.8)
    alpha = np.clip((alpha - 0.35) / 0.4, 0, 1)
    rgba = np.dstack([im, alpha * 255]).astype(np.uint8)
    return Image.fromarray(rgba, 'RGBA')

def icon(src):
    im = cut(src)
    bb = im.getchannel('A').point(lambda v: 255 if v > 24 else 0).getbbox()
    im = im.crop(bb)
    s = (SIZE - 14) / max(im.size)
    im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(1.2, 60, 2))
    out = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    ox, oy = (SIZE - im.width) // 2, (SIZE - im.height) // 2
    a = Image.new('L', (SIZE, SIZE), 0); a.paste(im.getchannel('A'), (ox, oy))
    sh = a.filter(ImageFilter.GaussianBlur(4)).point(lambda v: int(v * 0.55))
    out.alpha_composite(Image.merge('RGBA', [Image.new('L', (SIZE, SIZE), 0)] * 3 + [Image.eval(sh, lambda v: v)]), (0, 0))
    shadow = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0)); shadow.putalpha(sh)
    out = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0)); out.alpha_composite(shadow, (2, 3))
    ring = a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(0.8)).point(lambda v: int(v * 0.8))
    contour = Image.new('RGBA', (SIZE, SIZE), (10, 12, 10, 0)); contour.putalpha(ring)
    out.alpha_composite(contour)
    out.alpha_composite(im, (ox, oy))
    return out

def main():
    files = sorted(glob.glob(SRC + '*_vorschau.png'))
    done = []
    for pre, ids in MAP.items():
        m = [f for f in files if os.path.basename(f).startswith(pre)]
        if not m: print('missing preview for', pre); continue
        ic = icon(m[0]); name = 't_' + ids[0]
        ic.save(os.path.join(OUT, name + '.png')); done.append((name, ic))
    print('icons written:', len(done))
    if '--sheet' in sys.argv:
        cols = 11; rows = (len(done) + cols - 1) // cols
        sheet = Image.new('RGBA', (cols * SIZE, rows * SIZE), (34, 40, 34, 255))
        for i, (n, ic) in enumerate(done): sheet.alpha_composite(ic, ((i % cols) * SIZE, (i // cols) * SIZE))
        sheet.save(sys.argv[sys.argv.index('--sheet') + 1])
main()
