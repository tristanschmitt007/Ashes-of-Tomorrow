"""jobs.py <s> <prefix>: job files for art_kit, one per blend: z_<blend>.json"""
import json,sys
S=float(sys.argv[1]); PRE=sys.argv[2]; J={}
ALL=[[-40,-40,40,40,-1,40]]
def j(blend,out,s=2,samples=20,**k): J.setdefault(blend,[]).append(dict(out=PRE+out,s=round(s*S,3),samples=samples if S>=.9 else 8,**k))
# the fence: all plots have the same one (the signs are their own)
j('bears_zaun','zf_x20',clips=[[-17.95,-32,3.5,-28.5,-1,9]],fit=[-17.95,3.5,20,'x',-30]); j('bears_zaun','zf_x6',clips=[[-17.95,-32,-10.8,-28.5,-1,9]],fit=[-17.95,-10.8,6,'x',-30])
j('bears_zaun','zf_z20',clips=[[-26,-18.85,-24.5,-.05,-1,9]],fit=[-18.85,-.05,20,'z',-25]); j('bears_zaun','zf_post',cap=1,alone=1,clips=[[-25.4,-30.4,-24.6,-29.6,-1,9]],fit=[-25.5,-24.5,1,'x',-30])
j('bears_zaun','zf_gate',clips=[[-3,29.4,3,30.5,-1,9]],fit=[-3,3,6,'x',30])
for e in ('bears','lions','bison','savanna','reptiles','palm_hall','sky_cage'): j(e+'_zaun','z_sign_'+e,clips=[[-9.5,30.52,-1,31.4,-1,9]])
j('lagoon_bau','z_sign_lagoon',clips=[[6,24.5,10,25.2,.0,2.6]])
j('lions_bau','z_lions_a',1.5,16,clips=[[-40,-40,40,-7.5,-1,40],[-40,-7.5,-7,40,-1,40]]); j('lions_bau','z_lions_b',1.5,16,cap=1,clips=[[-7,-7.5,-3.3,40,-1,40]]); j('lions_bau','z_lions_c',1.5,16,cap=1,clips=[[-.2,-7.5,40,40,-1,40]])
j('bears_bau','z_bears_rock',1.5,16,clips=[[-40,-40,40,-5,-1,40]]); j('bears_bau','z_platform',clips=[[-16.5,-5,-9,2.5,-1,9]]); j('bears_bau','z_boulders',1.5,clips=[[-18.5,11,12,17,-1,9]])
j('savanna_bau','z_barn',1.5,16,clips=[[-18.5,-24,9,-9,-1,20]]); j('savanna_bau','z_tank',clips=[[9.5,-23,18,-14,-1,20]]); j('savanna_bau','z_shelter',clips=[[-7,12,9,23,-1,9]])
j('savanna_bau','z_barn_nw',1.5,16,cap=1,alone=1,clips=[[-18.5,-24,9,-21.0,-1,4.2],[-18.5,-21.0,-16.0,-9,-1,4.2]]); j('savanna_bau','z_barn_se',1.5,16,cap=1,alone=1,clips=[[-16.0,-11.4,-8.2,-9,-1,.9],[-2.8,-11.4,9,-9,-1,.9],[5.4,-21.0,9,-11.4,-1,.9]])
j('lagoon_bau','z_lagoon_a',1.5,16,clips=ALL,half=[0,-1]); j('lagoon_bau','z_lagoon_b',1.5,16,clips=ALL,half=[0,1])
j('sky_cage_bau','z_dome_a',1.5,16,clips=[[-40,-40,40,40,-1,22.5]],half=[-.7,-1]); j('sky_cage_bau','z_dome',1.5,16); j('sky_cage_bau','z_dome_ring',1.5,16,clips=[[-40,-40,40,40,-1,.9]],half=[0,1])
for e,w in (('palm_hall',14.4),('reptiles',17.8)):
    b=e+'_bau'; n='z_'+e; k=dict(alone=1)
    j(b,n+'_floor',1.5,12,clips=[[-w-1,-19.5,w+1,9.3,-1,.06]],**k); j(b,n+'_n',1.5,16,cap=1,clips=[[-w-1,-20,w+1,-18.4,.06,9]],**k); j(b,n+'_w',1.5,16,cap=1,clips=[[-w-1,-18.4,-w+.9,8.6,.06,9]],**k)
    j(b,n+'_mid1',1.5,16,cap=1,clips=[[-1.6,-18.4,1.6,-7,.06,9]],**k); j(b,n+'_mid2',1.5,16,cap=1,clips=[[-1.6,-3,1.6,8.4,.06,9]],**k)
    j(b,n+'_se',1.5,16,cap=1,clips=[[-w+.9,8.4,-3.2,9.6,.06,.95],[3.2,8.4,w+1,9.6,.06,.95],[w-.9,-18.4,w+1,8.4,.06,.95],[-4.5,9.6,-2.8,12.2,.06,.95],[2.8,9.6,4.5,12.2,.06,.95]],**k)
    j(b+'+',n,1.5,16,show=[],clips=[[-w-4,-21,w+4,11.3,-1,30],[-4.7,11.3,4.7,12.9,-1,30]])
j('palm_hall_bau','z_planter',clips=[[-13.5,11.5,-4.5,16.2,-1,9]])
j('zoo_gate_bau','z_gate_w',cap=1,alone=1,clips=[[-15,-5,-4.7,8,-1,6.2],[-4.7,-5,-3.2,2.3,-1,6.2]]); j('zoo_gate_bau','z_gate_e',cap=1,alone=1,clips=[[4.7,-5,15,8,-1,6.2],[3.2,-5,4.7,2.3,-1,6.2]]); j('zoo_gate_bau','z_gate_arch',cap=1,alone=1,clips=[[-3.2,-5,3.2,8,3.4,6.2],[-10,-5,10,8,6.2,20]]); j('zoo_gate_bau','z_gate_bar',clips=[[-4.7,2.3,4.7,8,0,1.8]])
j('zoo_gate_bau','z_gate_wall_w',clips=[[-21,-5,-15,8,-1,20]]); j('zoo_gate_bau','z_gate_wall_e',clips=[[15,-5,21,8,-1,20]])
j('mara_bau','z_elephant',1.5,20); j('zoomauer_10m','z_wall_x'); j('zoomauer_quer','z_wall_z')
for n in ('zoo_bank_x','zoo_bank_z','zoo_laterne','zoo_muelleimer'): j(n,n.replace('zoo_','z_'))
for b in J: json.dump(J[b],open('/tmp/lead/zoo/%s%s.json'%(PRE,b),'w'))
# the closed glasshouses: all layers in one picture; merged by merge.py
print(len(J),sum(map(len,J.values())),' '.join(J))
