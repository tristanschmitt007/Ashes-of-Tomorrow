"""Movements for four-legged creatures whose model came with a walk alone (or with nothing but a skeleton).
Used by tools/art_tripo_chars.py --pose <kind>. Nothing of the clip in the file is used: every frame is posed here, from the rest
pose of the skeleton. A pose says where the body is, how the back, neck, head, jaw and tail are bent, and where each foot stands;
the legs are then worked out from the feet (two bones, the knee keeps to the side it bends to at rest), so that a foot on the ground
stays there, flat, while the body moves over it.
Axes of the model: +x forward, +y left, +z up. All lengths are in units of the model, all angles in degrees.
  pitch > 0 nose down    yaw > 0 to the left    roll > 0 left side up    heel > 0 heel (or wrist) up    toe > 0 tips down
  foot: x, y, z from its place at rest; b = 1: that place moves with the body (a leg in the air, a dead animal)
z = 0 means that the lowest point of the skin of that foot touches the ground, however heel and toes are turned (_settle looks after that).
plant: how a front (f) or hind foot (h) has to be turned to lie flat when the model stands on its claw tips; spread: the toes apart."""
import math
import bpy
import numpy as np
from mathutils import Matrix, Vector, Quaternion

# hip: the part of the body a leg hangs from follows by itself. leg = (upper bone, lower bone, foot, toes or None[, shoulder blade])
KIND = {
    "lurker": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::0_Right_Limb_0"], neck=["bone_4", "tripo::Head_0"], head="tripo::Head_1", jaw="tripo::Head_2",
                   tail=["bone_77", "bone_78", "bone_79", "bone_80"], center=(-.02, 0, .42),
                   legs=dict(fl=("bone_32", "bone_33", "bone_34", ["bone_35", "bone_37", "bone_40", "bone_43", "bone_46"], "bone_31"), fr=("bone_15", "bone_16", "bone_17", ["bone_18", "bone_20", "bone_23", "bone_26"], "bone_14"),
                             hl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                   plant=dict(f=dict(heel=-40, toe=-10, curl=-6, spread=.25), h=dict(heel=-8, toe=0, curl=0)),
                   damp={"bone_29": .55, "bone_49": .3, "bone_62": .45, "bone_75": .6}, moves="lurker"),
    "hound": dict(root="tripo::Root", spine=["tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Head_0", "tripo::Head_1"], head="tripo::Head_2", jaw=None,
                  tail=["bone_36", "bone_37", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2", "tripo::1_Left_Limb_0"], center=(-.02, 0, .40),
                  # its right front leg came without bones: they are mirrored from the left one
                  graft=dict(at=0.0, bones={"tripo::0_Right_Limb_0": "tripo::Spine_2", "tripo::0_Right_Limb_1": None, "tripo::0_Right_Limb_2": None, "tripo::0_Right_Limb_3": None, "tripo::0_Right_Limb_4": None, "tripo::0_Right_Limb_5": None, "bone_9": None, "bone_11": None, "bone_12": None}),
                  legs=dict(fl=("tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::0_Right_Limb_4", "tripo::0_Right_Limb_0"), fr=("m_tripo::0_Right_Limb_1", "m_tripo::0_Right_Limb_2", "m_tripo::0_Right_Limb_3", "m_tripo::0_Right_Limb_4", "m_tripo::0_Right_Limb_0"),
                            hl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                  damp={}, moves="hound"),
    "rat": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Head_0", "tripo::Head_1"], head="tripo::Head_2", jaw="bone_14",
                tail=["bone_2", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2", "bone_6"], center=(-.03, -.05, .34),
                legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "bone_17"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::Spine_3"),
                          hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                damp={}, drag=.30, moves="rat"),
    "brass": dict(root="tripo::Root", spine=["tripo::Spine_1", "tripo::Spine_2"], neck=["bone_4", "tripo::Head_0"], head="tripo::Head_1", jaw=None,
                  tail=["bone_32", "tripo::Tail_0", "tripo::Tail_1", "tripo::Tail_2"], center=(-.04, 0, .44),
                  legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "tripo::Spine_3"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "bone_17"),
                            hl=("bone_24", "bone_25", "bone_26", "bone_27"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                  copy={"tripo::1_Left_Limb_0": "bone_24", "tripo::1_Left_Limb_1": "bone_25", "tripo::1_Left_Limb_2": "bone_26"},
                  plant=dict(f=dict(toe=38), h=dict(toe=44)), damp={"bone_16": .5, "bone_23": .5}, moves="brass"),
    "tusker": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Spine_3", "tripo::Spine_4"], head="tripo::Head_0", jaw=None,
                   tail=["bone_27", "bone_28", "tripo::Tail_0", "bone_30"], center=(-.06, 0, .38), graft=dict(at=-.02, bones={"tripo::1_Left_Limb_2": "tripo::1_Right_Limb_1", "tripo::1_Left_Limb_3": None}),
                   legs=dict(fl=("tripo::0_Left_Limb_0", "tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", "bone_4"), fr=("tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", "tripo::0_Right_Limb_3", "tripo::0_Right_Limb_4", "tripo::0_Right_Limb_0"),
                             hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "m_tripo::1_Left_Limb_2", "m_tripo::1_Left_Limb_3")),
                   plant=dict(f=dict(toe=52), h=dict(toe=48)), damp={}, moves="tusker"),
    "bear": dict(root="tripo::Root", spine=["tripo::Spine_0", "tripo::Spine_1", "tripo::Spine_2"], neck=["tripo::Spine_3", "tripo::Head_0"], head="tripo::Head_1", jaw=None, tail=[], center=(-.08, -.01, .46),
                 legs=dict(fl=("tripo::0_Left_Limb_1", "tripo::0_Left_Limb_2", "tripo::0_Left_Limb_3", None, "tripo::0_Left_Limb_0"), fr=("tripo::0_Right_Limb_0", "tripo::0_Right_Limb_1", "tripo::0_Right_Limb_2", None, "bone_12"),
                           hl=("tripo::1_Left_Limb_0", "tripo::1_Left_Limb_1", "tripo::1_Left_Limb_2", "tripo::1_Left_Limb_3"), hr=("tripo::1_Right_Limb_0", "tripo::1_Right_Limb_1", "tripo::1_Right_Limb_2", "tripo::1_Right_Limb_3")),
                 plant=dict(h=dict(heel=35, toe=10)), damp={}, moves="bear"),
}
# Two models whose skeleton could not be used at all (legs without bones, one bone from hip to heel): they get one of their own (_build).
# face: where the model looks (degrees from +x; it is turned to +x first). Each part is a line of joints, skinned by how far a point of the
# mesh lies from its tip along the surface, so that a shell that hangs close over a knee stays with the body. below: everything lower than that
# belongs to the nearest leg. girth: how thick each of its pieces is. slabs: what lies
# beyond one or more planes (normal, distance) moves with that bone. turn: bone -> which value of a pose turns it.
KIND["beetle"] = dict(build=dict(face=-78, below=.20, parts={
        "fl": [(.15, .12, .365), (.165, .255, .255), (.265, .33, .075), (.29, .37, .005)], "fr": [(.20, -.06, .365), (.19, -.19, .255), (.275, -.235, .075), (.30, -.27, .005)],
        "ml": [(-.01, .12, .33), (-.01, .255, .255), (.015, .33, .075), (.05, .385, .005)], "mr": [(.03, -.10, .32), (-.03, -.225, .245), (.025, -.315, .075), (.03, -.38, .005)],
        "hl": [(-.195, .13, .285), (-.18, .275, .30), (-.265, .35, .075), (-.26, .42, .005)], "hr": [(-.20, -.14, .285), (-.26, -.285, .295), (-.375, -.29, .08), (-.39, -.37, .005)],
        "pl": [(.33, .165, .42), (.40, .25, .33), (.487, .135, .15)], "pr": [(.345, -.03, .42), (.45, -.095, .33), (.487, .035, .15)]},
        hang=dict(fl="front", fr="front", pl="head", pr="head"), girth=(.058, .085, .13), slabs=[("front", "body", (.13, .03, .40), [((1, 0, .12), .178)], .012), ("head", "front", (.27, .06, .44), [((1, 0, 0), .262), ((.7, 0, -1), -.272)], .012)]),
    spine=[], neck=["front"], head="head", jaw=None, tail=[], center=(-.06, .02, .36), turn={"pl0": dict(yaw=("pinch", 1)), "pr0": dict(yaw=("pinch", -1))}, damp={}, moves="beetle")
KIND["foreman"] = dict(build=dict(face=0, below=.33, parts={
        "fl": [(.08, .26, .41), (.165, .345, .285), (.21, .385, .095), (.215, .385, .0)], "fr": [(.09, -.12, .41), (.17, -.215, .285), (.225, -.265, .095), (.225, -.27, .0)],
        "hl": [(-.20, .25, .425), (-.26, .30, .29), (-.31, .34, .105), (-.315, .345, .0)], "hr": [(-.20, -.11, .425), (-.25, -.185, .295), (-.305, -.24, .105), (-.315, -.255, .0)],
        "torch": [(-.03, .31, .69), (.18, .37, .60), (.305, .42, .775), (.37, .42, .64), (.43, .41, .44)], "crane": [(-.01, -.05, .77), (.175, -.455, .87)], "hook": [(.178, -.455, .86), (.178, -.455, .44)]},
        hang=dict(torch="torso", crane="torso", hook="crane0"), slabs=[("torso", "body", (.0, .11, .51), [((0, 0, 1), .505)], .006)], rigid=True),
    spine=[], neck=[], head="torso", jaw=None, tail=[], center=(-.02, .10, .42), damp={}, moves="foreman", turn={"torso": dict(yaw=("turret", 1), pitch=("nod", 1), roll=("lean", 1)), "torch0": dict(pitch=("arm", 1), yaw=("armyaw", 1)), "torch1": dict(pitch=("elbow", 1)),
        "torch2": dict(pitch=("wrist", 1)), "crane0": dict(roll=("boom", 1), yaw=("boomyaw", 1)), "hook0": dict(pitch=("hookp", 1), roll=("hookr", 1))})
# The bosses of 2027 are made from a description and come without any skeleton (tools/art_tripo_chars.py gives them an empty one).
# The crocodile (laid out straight by hand before): its jaws stand wide open at rest, jaw -26 closes them. Seven joints in the tail, each a little later than the one before (wave).
KIND["croc"] = dict(build=dict(face=0, below=.055, parts={
        "fl": [(.262, .060, .122), (.232, .118, .088), (.315, .098, .028), (.375, .100, .0)], "fr": [(.262, -.060, .122), (.262, -.120, .086), (.285, -.088, .026), (.330, -.080, .0)],
        "hl": [(-.05, .062, .115), (-.012, .135, .094), (-.075, .118, .030), (-.055, .168, .0)], "hr": [(-.05, -.062, .115), (-.010, -.128, .094), (-.080, -.105, .030), (-.066, -.158, .0)],
        "tail": [(-.115, 0, .125), (-.175, 0, .121), (-.235, 0, .117), (-.295, 0, .112), (-.355, 0, .106), (-.415, 0, .097), (-.480, 0, .084), (-.545, 0, .066)]},
        hang=dict(fl="front", fr="front"), girth=(.050, .050, .10), root=.045, even=70, slabs=[("mid", "body", (.055, 0, .13), [((1, 0, 0), .055)], .07), ("front", "mid", (.185, 0, .13), [((1, 0, 0), .185)], .06), ("neck", "front", (.305, 0, .135), [((1, 0, 0), .306)], .018),
        ("head", "neck", (.368, 0, .138), [((1, 0, 0), .368)], .016), ("jaw", "head", (.392, 0, .118), [((1, 0, 0), .394), ((-.2195, 0, -.9756), -.2050)], .006), ("chain", "neck", (.338, .060, .078), [((0, 0, 1), 9)], .01)]),
    spine=["mid", "front"], neck=["neck"], head="head", jaw="jaw", tail=["tail%d" % i for i in range(7)], center=(-.04, 0, .125), damp={}, moves="croc", turn={"chain": dict(pitch=("ch", 1), roll=("chr", 1))})
KIND["croc_w"] = dict(KIND["croc"], moves="croc_w")      # the same one in the water (--water)
# The Choir: six arms to walk on, three heads that sing, two grown together on its back and a cloth over all of it. Everything that hangs or looks about has a bone of its own.
KIND["choir"] = dict(build=dict(face=0, below=.07, parts={
        "fl": [(.12, .180, .40), (.175, .240, .245), (.305, .225, .066), (.425, .232, .0)], "fr": [(.12, -.180, .40), (.175, -.240, .245), (.305, -.225, .066), (.425, -.232, .0)],
        "ml": [(-.115, .295, .42), (-.125, .345, .255), (-.130, .390, .070), (-.02, .432, .0)], "mr": [(-.115, -.295, .42), (-.125, -.345, .255), (-.130, -.390, .070), (-.02, -.432, .0)],
        "hl": [(-.29, .105, .36), (-.265, .140, .232), (-.430, .155, .066), (-.33, .185, .0)], "hr": [(-.29, -.105, .36), (-.265, -.140, .232), (-.430, -.155, .066), (-.33, -.185, .0)]},
        hang=dict(fl="front", fr="front"), girth=(.10, .085, .17), thick=dict(hl=(.135, .125, .18), hr=(.135, .125, .18)), root=.06, even=90, slabs=[("front", "body", (.03, 0, .42), [((1, 0, 0), .04)], .08), ("head", "front", (.215, 0, .49), [((1, 0, 0), .222), ((0, 1, 0), -.092), ((0, -1, 0), -.092), ((0, 0, 1), .375)], .018),
        ("head2", "front", (.205, .135, .46), [((0, 0, 1), .462), ((1, 0, 0), .190), ((0, 1, 0), .098)], .014), ("head3", "front", (.205, -.135, .46), [((0, 0, 1), .462), ((1, 0, 0), .190), ((0, -1, 0), .098)], .014),
        ("crier", "front", (.13, 0, .665), [((0, 0, 1), .672), ((1, 0, 0), .083), ((0, 1, 0), -.075), ((0, -1, 0), -.075)], .016), ("top", "crier", (.12, 0, .735), [((0, 0, 1), .738), ((1, 0, 0), .075), ((0, 1, 0), -.09), ((0, -1, 0), -.09)], .012),
        ("waveL", "top", (.125, .034, .785), [((0, 1, 0), .026), ((0, 0, 1), .775), ((1, 0, 0), .06)], .008), ("waveR", "top", (.125, -.034, .785), [((0, -1, 0), .026), ((0, 0, 1), .775), ((1, 0, 0), .06)], .008),
        ("sac", "body", (.02, 0, .31), [((0, 0, -1), -.262), ((0, 1, 0), -.145), ((0, -1, 0), -.145), ((-1, 0, 0), -.14), ((1, 0, 0), -.17)], .035), ("flap", "body", (-.335, 0, .49), [((0, 0, 1), 9)], .01)]),
    spine=["front"], neck=[], head="head", jaw=None, tail=[], center=(-.05, 0, .42), damp={}, moves="choir",
    turn={"head2": dict(pitch=("h2", 1), yaw=("h2y", 1), roll=("h2r", 1)), "head3": dict(pitch=("h3", 1), yaw=("h3y", 1), roll=("h3r", 1)), "crier": dict(pitch=("cr", 1), yaw=("cry", 1), roll=("crr", 1)), "top": dict(pitch=("to", 1), yaw=("toy", 1), roll=("tor", 1)),
        "waveL": dict(roll=("wl", 1), pitch=("wlp", 1)), "waveR": dict(roll=("wr", -1), pitch=("wrp", 1)), "sac": dict(pitch=("sac", 1), roll=("sacr", 1)), "flap": dict(pitch=("fla", 1), roll=("flar", 1))})
# Two that walk upright: legs hl and hr, arms of three joints turned one by one (a?0 shoulder, a?1 elbow, a?2 hand). up: the arm away from the body; fore: forwards.
def _arms(n=3):
    out = {}
    for s, k in (("l", 1), ("r", -1)):
        out["a%s0" % s] = dict(pitch=("a%ss" % s, 1), yaw=("a%sf" % s, -k), roll=("a%su" % s, k)); out["a%s1" % s] = dict(pitch=("a%se" % s, 1), yaw=("a%si" % s, -k), roll=("a%sx" % s, k))
        if n > 2: out["a%s2" % s] = dict(pitch=("a%sh" % s, 1), yaw=("a%st" % s, -k))
    return out
KIND["surveyor"] = dict(build=dict(face=0, below=.10, parts={
        "hl": [(-.035, .046, .51), (-.014, .062, .315), (-.044, .072, .070), (.055, .080, .0)], "hr": [(-.035, -.046, .51), (-.014, -.062, .315), (-.044, -.072, .070), (.055, -.080, .0)],
        "al": [(-.036, .084, .765), (-.036, .172, .612), (.012, .246, .502), (.045, .274, .40)], "ar": [(-.036, -.084, .765), (-.036, -.172, .612), (.012, -.246, .502), (.045, -.274, .40)]},
        hang=dict(al="chest", ar="chest"), girth=(.070, .055, .09), thick=dict(al=(.046, .036, .09), ar=(.046, .036, .09)), even=50, slabs=[("waist", "body", (-.032, 0, .565), [((0, 0, 1), .572)], .022), ("chest", "waist", (-.032, 0, .645), [((0, 0, 1), .650)], .020), ("neck", "chest", (-.034, 0, .795), [((0, 0, 1), .806), ((0, 1, 0), -.05), ((0, -1, 0), -.05)], .012),
        ("head", "neck", (-.024, 0, .858), [((.45, 0, .89), .7450)], .008)]),
    spine=["waist", "chest"], neck=["neck"], head="head", jaw=None, tail=[], center=(-.03, 0, .54), damp={}, moves="surveyor", turn=_arms())
# What hangs on the Mother has joints of its own and arrives late: belly, apron before and behind, four torn hoses.
KIND["mother"] = dict(build=dict(face=0, below=.10, parts={
        "hl": [(-.03, .155, .385), (-.02, .188, .245), (-.070, .190, .078), (.045, .190, .0)], "hr": [(-.03, -.155, .385), (-.02, -.188, .245), (-.070, -.190, .078), (.045, -.190, .0)],
        "al": [(.03, .205, .785), (.022, .322, .628), (.060, .415, .490), (.085, .466, .385)], "ar": [(.03, -.205, .785), (.022, -.322, .628), (.060, -.415, .490), (.085, -.466, .385)],
        "h1l": [(-.035, .228, .930), (-.030, .275, .905), (-.050, .302, .770), (-.062, .306, .650)], "h1r": [(-.035, -.228, .930), (-.030, -.275, .905), (-.050, -.302, .770), (-.062, -.306, .650)],
        "h2l": [(-.110, .180, .865), (-.150, .215, .890), (-.185, .250, .760), (-.208, .268, .535)], "h2r": [(-.110, -.180, .865), (-.150, -.215, .890), (-.185, -.250, .760), (-.208, -.268, .535)],
        "apF": [(.150, 0, .430), (.150, 0, .250), (.142, 0, .060)], "apB": [(-.206, 0, .485), (-.210, 0, .290), (-.212, 0, .080)]},
        hang=dict(al="chest", ar="chest", h1l="chest", h1r="chest", h2l="chest", h2r="chest"), girth=(.150, .145, .17), root=.085, thick=dict(al=(.085, .060, .14), ar=(.085, .060, .14), h1l=(.034, .034, .034), h1r=(.034, .034, .034), h2l=(.034, .034, .034), h2r=(.034, .034, .034), apF=(.19, .19), apB=(.19, .19)), tight=("h1l", "h1r", "h2l", "h2r", "apF", "apB"), even=90,
        slabs=[("torso", "body", (-.01, 0, .50), [((0, 0, 1), .515)], .07), ("chest", "torso", (-.01, 0, .655), [((0, 0, 1), .668)], .06), ("belly", "torso", (.045, 0, .58), [((1, 0, 0), .085), ((0, 0, 1), .475), ((0, 0, -1), -.690)], .06),
        ("head", "chest", (.045, 0, .855), [((.8, 0, .6), .5450), ((0, 0, 1), .722), ((0, 1, 0), -.085), ((0, -1, 0), -.085)], .012)]),
    spine=["torso", "chest"], neck=[], head="head", jaw=None, tail=[], center=(-.02, 0, .42), damp={}, moves="mother", turn=dict(_arms(), belly=dict(pitch=("bel", 1), roll=("belr", 1), yaw=("bely", 1)), apF0=dict(pitch=("apf", .7), roll=("apfr", .7)), apF1=dict(pitch=("apf", .6), roll=("apfr", .6)), apB0=dict(pitch=("apb", .7), roll=("apbr", .7)), apB1=dict(pitch=("apb", .6), roll=("apbr", .6)),
        h1l1=dict(pitch=("ho", 1), roll=("hor", 1)), h1r1=dict(pitch=("ho", 1), roll=("hor", 1)), h2l1=dict(pitch=("hp", 1), roll=("hpr", 1)), h2r1=dict(pitch=("hp", 1), roll=("hpr", 1)), h1l2=dict(pitch=("ho", .7), roll=("hor", .7)), h1r2=dict(pitch=("ho", .7), roll=("hor", .7)), h2l2=dict(pitch=("hp", .7), roll=("hpr", .7)), h2r2=dict(pitch=("hp", .7), roll=("hpr", .7))))
# A plant that bites (the Weltkauf's Dionaea): roots and leaves stay where they are, the stalk has three joints, the trap opens above and below. Every leaf rises and sinks in its own direction.
LEAVES = dict(a=(58, .31), b=(34, .25), c=(-14, .25), d=(-80, .25), e=(-137, .29), f=(-160, .37), g=(134, .26))
def _leaf(k, far={"a": (.20, .337, .27), "b": (.34, .235, .14), "c": (.388, -.094, .128), "d": (.070, -.413, .16), "e": (-.306, -.282, .213), "f": (-.390, -.145, .31), "g": (-.275, .281, .173)}):
    c, s_ = math.cos(math.radians(LEAVES[k][0])), math.sin(math.radians(LEAVES[k][0])); return [(.085 * c - .01, .085 * s_ - .02, .275), (.235 * c - .005, .235 * s_ - .01, LEAVES[k][1] + .05), far[k]]
KIND["snapper"] = dict(build=dict(face=32, below=.0, parts=dict({"l" + k: _leaf(k) for k in LEAVES}, b1=[(-.050, -.035, .400), (-.110, -.066, .480), (-.190, -.105, .600)], b2=[(.050, .042, .370), (.100, .078, .440), (.165, .125, .545)]),
        hang=dict(b1="s1", b2="s1"), girth=(), root=.07, thick=dict({"l" + k: (.085, .115) for k in LEAVES}, b1=(.035, .065), b2=(.035, .065)), tight=tuple("l" + k for k in LEAVES) + ("b1", "b2"), even=40,
        slabs=[("s1", "body", (-.010, -.012, .300), [((0, 0, 1), .345)], .11), ("s2", "s1", (.010, .022, .460), [((0, 0, 1), .470)], .10), ("s3", "s2", (-.030, .005, .590), [((0, 0, 1), .600)], .07), ("head", "s3", (-.050, -.008, .690), [((0, 0, 1), .668)], .035),
        ("lid", "head", (-.060, -.008, .800), [((1, 0, 0), .0), ((-.148, 0, .989), .776)], .035), ("jaw", "head", (-.030, -.008, .775), [((1, 0, 0), .012), ((.148, 0, -.989), -.776), ((0, 0, 1), .650)], .022)]),
    spine=["s1", "s2", "s3"], neck=[], head="head", jaw="jaw", tail=[], center=(0, 0, .15), damp={}, moves="snapper",
    turn=dict({"l%s%d" % (k, i): dict(pitch=("l" + k, -math.cos(math.radians(LEAVES[k][0])) * q), roll=("l" + k, math.sin(math.radians(LEAVES[k][0])) * q)) for k in LEAVES for i, q in ((0, .6), (1, .8))},
        lid=dict(pitch=("lid", 1)), s1=dict(pitch=("s1", 1), yaw=("s1y", 1), roll=("s1r", 1)), s2=dict(pitch=("s2", 1), yaw=("s2y", 1), roll=("s2r", 1)), s3=dict(pitch=("s3", 1), yaw=("s3y", 1), roll=("s3r", 1)), b10=dict(pitch=("b1", 1), roll=("b1r", 1)), b11=dict(pitch=("b1", .7), roll=("b1r", .7)), b20=dict(pitch=("b2", 1), roll=("b2r", 1)), b21=dict(pitch=("b2", .7), roll=("b2r", .7))))
FEET = ("fl", "fr", "ml", "mr", "hl", "hr")

def rot(p=0.0, y=0.0, r=0.0):
    return (Matrix.Rotation(math.radians(y), 3, 'Z') @ Matrix.Rotation(math.radians(p), 3, 'Y') @ Matrix.Rotation(math.radians(r), 3, 'X'))
def about(R, at, M0, was):
    """the bone with rest matrix M0 and rest head `was`, turned by R, its head at `at`"""
    return Matrix.Translation(at) @ R.to_4x4() @ Matrix.Translation(-was) @ M0
def slerp(A, B, k): return A.to_quaternion().slerp(B.to_quaternion(), k).to_matrix()
def smooth(u): u = max(0.0, min(1.0, u)); return u * u * (3 - 2 * u)

def mix(a, b, k):
    """between two poses"""
    out = {}
    for key in set(a) | set(b):
        x, y = a.get(key, {} if key in FEET else 0.0), b.get(key, {} if key in FEET else 0.0)
        out[key] = {q: x.get(q, 0.0) * (1 - k) + y.get(q, 0.0) * k for q in set(x) | set(y)} if key in FEET else x * (1 - k) + y * k
    return out
def keys(ks, t):
    for (t0, a), (t1, b) in zip(ks, ks[1:]):
        if t <= t1: return mix(a, b, smooth((t - t0) / (t1 - t0)))
    return ks[-1][1]
def plus(a, **kw):
    out = {k: (dict(v) if isinstance(v, dict) else v) for k, v in a.items()}
    for k, v in kw.items(): out[k] = dict(out.get(k, {}), **v) if isinstance(v, dict) else v
    return out

class Rig:
    def __init__(self, arm, kind):
        self.arm, self.k = arm, KIND[kind]; self.skins = [o for o in bpy.data.objects if o.type == "MESH" and o.find_armature() == arm]
        if "graft" in self.k: self._graft(**self.k["graft"])
        if "build" in self.k: self._build(**self.k["build"])
        B = arm.data.bones; self.B = B; self.order = [b.name for b in B]
        self.M = {b.name: b.matrix_local.copy() for b in B}; self.par = {b.name: (b.parent.name if b.parent else None) for b in B}
        self.head = {b.name: b.head_local.copy() for b in B}; self.C0 = Vector(self.k["center"]); self.moves = MOVES[self.k["moves"]]; self.legs = {}
        for f, l in self.k.get("legs", {}).items():
            up, lo, ft, toe = l[:4]; ts = [toe] if isinstance(toe, str) else list(toe or [])
            J = [self.head[up], self.head[lo], self.head[ft], sum((self.head[t] for t in ts), Vector()) / len(ts) if ts else self.head[ft] + Vector((.07, 0, -.055))]
            self.legs[f] = dict(up=up, lo=lo, ft=ft, toes=ts, J=J, blade=l[4] if len(l) > 4 else None, L=((J[1] - J[0]).length, (J[2] - J[1]).length))
        for f, J in self.k.get("build", {}).get("parts", {}).items():
            if f in FEET: J = [Vector(j) for j in J]; self.legs[f] = dict(up=f + "0", lo=f + "1", ft=f + "2", toes=[], J=J, blade=None, L=((J[1] - J[0]).length, (J[2] - J[1]).length))
        self.kid = {b.name: b.children[0].name for b in B if len(b.children) == 1}; self.floor = self._ground()
        if "build" not in self.k: self._clean(self.skins)
        self._soles()
        ad = arm.animation_data
        if ad:
            ad.action = None
            for t in ad.nla_tracks: t.mute = True

    def _ground(self): return min((self.arm.matrix_world.inverted() @ m.matrix_world @ v.co).z for m in self.skins for v in m.data.vertices)
    def _soles(self):
        """the skin of each foot, every point with the bone it hangs on most: what touches the ground is read off it"""
        for l in self.legs.values():
            top = l["toes"] or []; l["sub"] = [b for b in self.order if b == l["ft"] or b in top or any(self._under(b, t) for t in top)]; l["pts"] = {}
        for m in self.skins:
            nm = {g.index: g.name for g in m.vertex_groups}; mw = self.arm.matrix_world.inverted() @ m.matrix_world; own = {b: l for l in self.legs.values() for b in l["sub"]}
            for v in m.data.vertices:
                if not v.groups: continue
                b = nm.get(max(v.groups, key=lambda g: g.weight).group)
                if b in own: own[b]["pts"].setdefault(b, []).append((*(mw @ v.co), 1.0))
        if self.k.get("drag"):                                     # the skin of the tail and of all the rest, to lay a long tail on the floor
            t0 = self.k["tail"][0]; own = {}
            for m in self.skins:
                nm = {g.index: g.name for g in m.vertex_groups}; mw = self.arm.matrix_world.inverted() @ m.matrix_world
                for v in m.data.vertices:
                    b = nm.get(max(v.groups, key=lambda g: g.weight).group) if v.groups else None
                    if b in self.B: own.setdefault(b, []).append((*(mw @ v.co), 1.0))
            tail = [b for b in self.order if b == t0 or self._under(b, t0)]; self.tail = tail
            self.skin = {"tail": {b: np.array(v).T for b, v in own.items() if b in tail and b != t0}, "body": {b: np.array(v).T for b, v in own.items() if b not in tail}}
        for l in self.legs.values():                               # tip: the front half of a toe; the rest of it belongs to the ball of the foot
            l["pts"] = {b: np.array(v).T for b, v in l["pts"].items()}; l["tip"] = {}
            for t in l["toes"]:
                h = np.array(self.head[t])[:, None]; own_ = [b for b in l["sub"] if (b == t or self._under(b, t)) and b in l["pts"]]; far = max([np.linalg.norm(l["pts"][b][:3] - h, axis=0).max() for b in own_] or [1.0])
                for b in own_: l["tip"][b] = np.linalg.norm(l["pts"][b][:3] - h, axis=0) > far * .5
    def _under(self, b, t):
        q = self.par[b]
        while q is not None and q != t: q = self.par[q]
        return q == t
    def sole(self, f, P):
        """the points of the skin of a foot, in the pose P"""
        return np.concatenate([(np.array(P[b] @ self.M[b].inverted()) @ v)[:3] for b, v in self.legs[f]["pts"].items()], axis=1)
    def _settle(self, f, a, j0, R, P, q, body, Rb):
        """the leg, its foot turned flat when it is near the ground, and set down so far that its lowest point is where z says"""
        a = dict(a); l = self.legs[f]; b = a.get("b", 0.0); z = a.get("z", 0.0); k = (1 - smooth((z - .02) / .07)) * (1 - min(1.0, b * 2)); pl = self.k.get("plant", {}).get(f[0], {})
        for n in ("heel", "toe", "curl", "spread"): a[n] = a.get(n, 0.0) + k * pl.get(n, 0.0)
        if b >= .5: self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P); return
        mine = {t: [x for x in l["sub"] if x == t or self._under(x, t)] for t in l["toes"]}; a["each"] = {}; 
        def low(bs, tip):
            m = 9.0
            for x in bs:
                if x not in l["pts"]: continue
                z_ = self._at(l, x, P)[2]; z_ = z_ if x not in l["tip"] else z_[l["tip"][x] == tip]
                if z_.size: m = min(m, z_.min() - self.floor)
            return m
        for i in range(5):
            self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
            e = (low(l["sub"], False) if k >= 1 and l["toes"] else self.sole(f, P)[2].min() - self.floor) - z
            if abs(e) < .0006: break
            a["z"] = a.get("z", 0.0) - e
        if k > 0:                                                  # every toe by itself: up or down until it lies on the ground
            for t in l["toes"]:
                lo, hi = -50.0, 50.0                                # (lo: tip up)
                for i in range(9):
                    m = (lo + hi) / 2; a["each"][t] = m; self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
                    if low(mine[t], True) < 0: hi = m
                    else: lo = m
                a["each"][t] = k * (lo + hi) / 2
            self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
            if k < 1:
                e = self.sole(f, P)[2].min() - self.floor - z; a["z"] = a.get("z", 0.0) - e; self._leg(f, a, j0, R, P, q, body, Rb); self._tips(l, a, R, P)
        self.off[f] = self.sole(f, P)[2].min() - self.floor - z
    def _at(self, l, b, P): return (np.array(P[b] @ self.M[b].inverted()) @ l["pts"][b])[:3]
    def _tips(self, l, a, R, P):
        """the further joints of the toes"""
        for b in l["sub"]:
            if b == l["ft"] or b in l["toes"]: continue
            q = self.par[b]; R[b] = R[q] @ rot(a.get("curl", 0.0)); P[b] = about(R[b], (P[q] @ self.M[q].inverted()) @ self.head[b], self.M[b], self.head[b])

    def _graft(self, at, bones):
        """a leg the skeleton forgot: these bones of the other side, mirrored at y = at (named m_..), and the skin round them weighted as over there.
        bones: name -> the bone it hangs on; None = the mirrored parent"""
        from mathutils.kdtree import KDTree
        arm = self.arm; bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT"); eb = arm.data.edit_bones; flip = lambda v: Vector((v.x, 2 * at - v.y, v.z))
        for n, hang in bones.items():
            q = eb[n]; e = eb.new("m_" + n); e.head, e.tail = flip(q.head), flip(q.tail); e.roll = -q.roll; e.parent = eb[hang] if hang else eb["m_" + q.parent.name]
        bpy.ops.object.mode_set(mode="OBJECT"); cnt = 0
        for m in self.skins:
            vg = m.vertex_groups; src = {vg[n].index: vg.new(name="m_" + n) for n in bones if n in vg}; mw = arm.matrix_world.inverted() @ m.matrix_world; co = [mw @ v.co for v in m.data.vertices]
            t = KDTree(len(co)); [t.insert(c, i) for i, c in enumerate(co) if c.y > at]; t.balance(); new = []
            for i, c in enumerate(co):
                if c.y > at: continue
                _, j, d = t.find(flip(c))
                if d is None or d > .06: continue
                w = {e.group: e.weight for e in m.data.vertices[j].groups if e.group in src and e.weight > 0}
                if w: new.append((i, w))
            for i, w in new:
                tot = min(1.0, sum(w.values())); gs = [(e.group, e.weight) for e in m.data.vertices[i].groups]
                for g, x in gs: vg[g].add([i], x * (1 - tot), "REPLACE")
                for g, x in w.items(): src[g].add([i], x, "REPLACE")
                cnt += 1
        print("grafted", len(bones), "bones,", cnt, "vertices", flush=True)

    def _build(self, face, below, parts, hang, slabs, rigid=False, girth=(), thick={}, root=.03, tight=(), even=0):
        """a skeleton of our own: see KIND["beetle"]"""
        import heapq
        arm = self.arm; turn_ = Matrix.Rotation(math.radians(-face), 4, 'Z')
        for m in self.skins: mw = arm.matrix_world.inverted() @ m.matrix_world; m.data.transform(mw.inverted() @ turn_ @ mw); m.data.update()
        bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT"); eb = arm.data.edit_bones
        for b in list(eb): eb.remove(b)
        def new(n, a, b, par): e = eb.new(n); e.head, e.tail = Vector(a), Vector(b); e.parent = eb[par] if par else None
        new("body", self.k["center"], Vector(self.k["center"]) + Vector((0, 0, .1)), None)
        for n, par, at, _, _ in slabs: new(n, at, Vector(at) + Vector((.1, 0, 0)), par)
        for n, J in parts.items():
            for i in range(len(J) - 1): new("%s%d" % (n, i), J[i], J[i + 1], hang.get(n, "body") if i == 0 else "%s%d" % (n, i - 1))
        bpy.ops.object.mode_set(mode="OBJECT"); self.k["root"] = "body"; names = [b.name for b in arm.data.bones]
        for m in self.skins:
            mw = arm.matrix_world.inverted() @ m.matrix_world; C = np.array([mw @ v.co for v in m.data.vertices]); key = {}; to = np.empty(len(C), int)
            for i, c in enumerate(np.round(C, 5)): to[i] = key.setdefault(tuple(c), len(key))          # the seams of the texture split points: joined again for the way along the surface
            W = np.empty((len(key), 3)); W[to] = C; near = [set() for _ in key]
            for e in m.data.edges:
                a, b = to[e.vertices[0]], to[e.vertices[1]]
                if a != b: near[a].add(b); near[b].add(a)
            best = np.full(len(W), 9.0); who = np.full(len(W), -1); S = {}; P = list(parts)
            put = {g.index for g in m.vertex_groups if g.name.startswith("on_")}; loose = np.zeros(len(W), bool)      # a thing in a hand is no part of the arm: the way along the skin does not begin on it
            for v in m.data.vertices if put else ():
                if any(g.group in put and g.weight > 0 for g in v.groups): loose[to[v.index]] = True
            for k, n in enumerate(P):
                J = np.array(parts[n]); seg = np.linalg.norm(np.diff(J, axis=0), axis=1); cum = np.concatenate(([0], np.cumsum(seg))); far = np.full(len(W), 9.0); far[:] = np.inf
                tip = int(np.argmin(np.linalg.norm(W - J[-1], axis=1) + loose * 9)); far[tip] = 0; q = [(0.0, tip)]; reach = cum[-1] * (1.04 if n in tight else 1.35)      # tight: a hose or an apron that is sewn to the body: no further along the surface than its own length
                while q:
                    d, i = heapq.heappop(q)
                    if d > far[i] or d > reach: continue
                    for j in near[i]:
                        e = d + np.linalg.norm(W[i] - W[j])
                        if e < far[j]: far[j] = e; heapq.heappush(q, (e, j))
                ds, ss = [], []                                     # how far from the line of joints, and how far along it
                for i in range(len(J) - 1):
                    v = J[i + 1] - J[i]; t = ((W - J[i]) @ v) / (v @ v); u = np.clip(t, 0, 1); ds.append(np.linalg.norm(W - J[i] - u[:, None] * v, axis=1)); ss.append(cum[i] + (np.minimum(t, 1) if i == 0 else u) * seg[i])
                ds, ss = np.array(ds), np.array(ss); i = ds.argmin(axis=0); d = ds[i, range(len(W))]; S[k] = (ss[i, range(len(W))], cum)
                ok = (far <= reach) | ((W[:, 2] < below) & (n in FEET)); th = thick.get(n, girth if n in FEET else ()); ok &= d < (np.array(tuple(th) + (.16,) * 9)[i] if th else .16); d = np.where(ok, d, 9.0); w = d < best; best[w] = d[w]; who[w] = k
            G = np.zeros((len(W), len(names))); ix = {n: i for i, n in enumerate(names)}; base = np.zeros((len(W), len(names))); base[:, ix["body"]] = 1
            for n, par, at, planes, soft in slabs:
                t = np.ones(len(W))
                for nrm, off in planes: t = np.minimum(t, np.clip((W @ np.array(nrm) - off) / soft * .5 + .5, 0, 1))
                t = t[:, None]; one = np.zeros(len(names)); one[ix[n]] = 1; base = base * (1 - t) + one * t
            soft = .006 if rigid else .016
            G[who < 0] = base[who < 0]
            for k, n in enumerate(P):
                w = who == k; s_, cum = S[k]; s_ = s_[w]; A = np.zeros((w.sum(), len(names)))
                rt = np.clip((s_ + .006) / (.012 if rigid else root), 0, 1)
                for i in range(len(cum) - 1):
                    a = 1.0 if i == 0 else np.clip((s_ - cum[i]) / soft * .5 + .5, 0, 1); b = 1.0 if i == len(cum) - 2 else 1 - np.clip((s_ - cum[i + 1]) / soft * .5 + .5, 0, 1); A[:, ix["%s%d" % (n, i)]] = a * b
                A /= np.maximum(1e-6, A.sum(axis=1))[:, None]; par = np.zeros(len(names)); h = hang.get(n, "body"); par[ix[h]] = 1; rt = rt * rt * (3 - 2 * rt); G[w] = A * rt[:, None] + (par if h not in ("body",) else base[w]) * (1 - rt)[:, None]
            if even:                                                # evened out along the surface, so that no patch of skin is torn off by its neighbour
                from scipy.sparse import coo_matrix, diags
                e = np.array([(to[a.vertices[0]], to[a.vertices[1]]) for a in m.data.edges]); e = e[e[:, 0] != e[:, 1]]; e = np.unique(np.sort(e, axis=1), axis=0)
                N_ = coo_matrix((np.ones(len(e) * 2), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), shape=(len(W), len(W))).tocsr(); N_ = diags(1 / np.maximum(1, np.asarray(N_.sum(axis=1)).ravel())) @ N_; lone = np.asarray(N_.sum(axis=1)).ravel() < .5
                keep = G[lone].copy()
                for _ in range(even): G = .4 * G + .6 * (N_ @ G)
                G[lone] = keep; G /= np.maximum(1e-9, G.sum(axis=1))[:, None]
            on = {g.index: g.name[3:] for g in m.vertex_groups if g.name.startswith("on_")}                          # added pieces (hair, a chain, the thing in a hand) say themselves what they hang on
            for v in m.data.vertices if on else ():
                w = [(ix[on[g.group]], g.weight) for g in v.groups if g.group in on and g.weight > 0]
                if w: G[to[v.index]] = 0; G[to[v.index]][[i for i, _ in w]] = np.array([x for _, x in w]) / sum(x for _, x in w)
            m.vertex_groups.clear(); vg = [m.vertex_groups.new(name=n) for n in names]; G = G[to]
            for j in range(len(names)):
                for i in np.nonzero(G[:, j] > .002)[0]: vg[j].add([int(i)], float(G[i, j]), "REPLACE")
            self.parts = (m.name, who[to], P)
        print("built", len(names), "bones", {n: int((who == k).sum()) for k, n in enumerate(P)}, flush=True)

    def _clean(self, meshes, far=.16):
        """the skins were weighted by machine: a claw here and there also hangs on a bone at the other end of the animal"""
        B = self.B; n = 0; seg = {b.name: (b.head_local, b.tail_local) for b in B}
        for m in meshes:
            vg = m.vertex_groups; nm = {g.index: g.name for g in vg if g.name in seg}; mw = self.arm.matrix_world.inverted() @ m.matrix_world
            for v in m.data.vertices:
                gs = [(g.group, g.weight) for g in v.groups if g.weight > 0 and g.group in nm]
                if len(gs) < 2: continue
                c = mw @ v.co; ds = []
                for g, w in gs:
                    a, b = seg[nm[g]]; ab = b - a; t = max(0.0, min(1.0, (c - a).dot(ab) / max(1e-12, ab.dot(ab)))); ds.append((c - a - ab * t).length)
                keep = [i for i, d in enumerate(ds) if d <= max(far * .4, min(ds) * 2.6)]
                if len(keep) == len(gs): continue
                n += 1; tot = sum(gs[i][1] for i in keep)
                for i, (g, w) in enumerate(gs):
                    if i not in keep: vg[g].remove([v.index])
                    else: vg[g].add([v.index], w / tot if tot > 1e-6 else 1.0 / len(keep), "REPLACE")
        print("cleaned", n, "vertices", flush=True)

    def solve(self, p):
        k, M, R, P = self.k, self.M, {}, {}                       # R: how far each bone is turned from its rest, P: where it is
        g = lambda n: p.get(n, 0.0)
        Rb = rot(g("pitch"), g("yaw"), g("roll")); d = Vector((g("dx"), g("dy"), g("dz"))); body = lambda v: self.C0 + d + Rb @ (v - self.C0)
        bend = {}
        for b in k["spine"]: n = len(k["spine"]); bend[b] = rot(g("bend") / n, g("bendy") / n, g("twist") / n)
        for b in k["neck"]: n = len(k["neck"]); bend[b] = rot(g("neck") / n, g("necky") / n, g("neckr") / n)
        bend[k["head"]] = rot(g("head"), g("heady"), g("headr"))
        if k["jaw"]: bend[k["jaw"]] = rot(g("jaw"))
        for b, t in k.get("turn", {}).items(): bend[b] = rot(*(g(t[a][0]) * t[a][1] if a in t else 0.0 for a in ("pitch", "yaw", "roll")))
        for i, b in enumerate(k["tail"]): n = len(k["tail"]); bend[b] = rot(-g("tail") / n, g("taily") / n * (1 + .5 * i) + g("wave") * (.35 + .65 * i / max(1, n - 1)) * sn(g("wph") - .105 * i))
        first = {l["up"]: f for f, l in self.legs.items()}; blade = {l["blade"]: f for f, l in self.legs.items() if l["blade"]}; done = set()
        for b in self.order:
            if b in done: continue
            q = self.par[b]
            if q is None: R[b] = Rb; P[b] = about(Rb, body(self.head[b]), M[b], self.head[b]); continue
            at = (P[q] @ M[q].inverted()) @ self.head[b]
            if b in first: self._settle(first[b], p.get(first[b], {}), at, R, P, q, body, Rb); done |= {self.legs[first[b]][x] for x in ("up", "lo")} | set(self.legs[first[b]]["sub"]); continue
            r = R[q]
            if b in k.get("copy", {}): o = k["copy"][b]; R[b] = R[o]; P[b] = P[o] @ M[o].inverted() @ M[b]; continue      # a second bone for the same part
            if b in blade: r = r @ rot(-max(-25.0, min(35.0, p.get(blade[b], {}).get("x", 0.0) * 90)))
            if b in bend: r = r @ bend[b]
            if k.get("drag") and b == k["tail"][0]:                     # a long tail that lies on the floor stays there, whatever the body does
                yw = math.atan2(Rb[1][0], Rb[0][0]); dz = at.z - self.head[b].z; r = Matrix.Rotation(yw, 3, 'Z') @ rot(-math.degrees(math.asin(max(-.95, min(.95, dz / k["drag"]))))) @ bend[b]
            if b in k["damp"]: gp = self.par[q]; r = slerp(R[gp], R[q], k["damp"][b])
            R[b] = r; P[b] = about(r, at, M[b], self.head[b])
        if k.get("drag"): self._lay_tail(P, p)
        return P

    def _low(self, part, P): return min(((np.array(P[b] @ self.M[b].inverted()) @ v)[2].min() for b, v in self.skin[part].items()), default=0.0)
    def _lay_tail(self, P, p):
        """a long tail touches the floor (or hangs `tailz` above it), whatever the body does: it is turned at its root, up or down"""
        t0 = self.k["tail"][0]; at = P[t0].to_translation(); end = P[self.tail[-1]].to_translation() - at; end.z = 0
        ax = end.normalized().cross(Vector((0, 0, 1))) if end.length > .02 else Vector((0, 1, 0)); was = {b: P[b].copy() for b in self.tail}
        aim = (self._low("body", P) if p.get("ground") else self.floor) + p.get("tailz", 0.0) + .002; lo, hi = -70.0, 70.0
        for i in range(12):
            e = (lo + hi) / 2; T = Matrix.Translation(at) @ Matrix.Rotation(math.radians(e), 4, ax) @ Matrix.Translation(-at)
            for b in self.tail: P[b] = T @ was[b]
            if self._low("tail", P) < aim: lo = e
            else: hi = e

    off = {}
    def _leg(self, f, a, j0, R, P, parent, body, Rb):
        l = self.legs[f]; J = l["J"]; M = self.M; g = lambda n: a.get(n, 0.0); off = Vector((g("x"), g("y"), g("z"))); b = g("b")
        ball = (J[3] + off).lerp(body(J[3] + off), b); frame = slerp(Matrix.Identity(3), Rb, b); L1, L2 = l["L"]; top = (L1 + L2) * .985
        heel = g("heel")
        while True:                                                # a leg stretched out lifts its heel before the foot leaves the ground
            Rf = frame @ rot(heel, g("yaw")); j2 = ball + Rf @ (J[2] - J[3])
            if (j2 - j0).length <= top or heel >= max(g("heel"), min(60.0, g("heel") + 45)): break
            heel += 3.0
        v = j2 - j0
        if v.length > top: j2 = j0 + v.normalized() * top; ball = j2 + Rf @ (J[3] - J[2]); v = j2 - j0
        lo = abs(L1 - L2) * 1.05 + 1e-4
        if v.length < lo: v = v.normalized() * lo; j2 = j0 + v; ball = j2 + Rf @ (J[3] - J[2])
        D = v.length; n = v.normalized(); rv = J[2] - J[0]; rn = rv.normalized(); pole = (J[1] - J[0]) - rn * (J[1] - J[0]).dot(rn)
        pole = rv.rotation_difference(v).to_matrix() @ pole if b < .5 else R[parent] @ pole
        pole = pole - n * pole.dot(n); pole.normalize()
        c = (L1 * L1 + D * D - L2 * L2) / (2 * L1 * D); c = max(-1.0, min(1.0, c)); j1 = j0 + n * (L1 * c) + pole * (L1 * math.sqrt(1 - c * c))
        Rp = R[parent]
        def turn(rest, now): q = (Rp @ rest).rotation_difference(now); return q.to_matrix() @ Rp
        for bone, r, at, was in ((l["up"], turn(J[1] - J[0], j1 - j0), j0, J[0]), (l["lo"], turn(J[2] - J[1], j2 - j1), j1, J[1]), (l["ft"], Rf, j2, J[2])):
            R[bone] = r; P[bone] = about(r, at, M[bone], was)
        for t in l["toes"]:
            d = self.head[self.kid[t]] - self.head[t] if t in self.kid else Vector((1, 0, 0)); fan = math.degrees(math.atan2(d.y, max(.01, d.x))) * g("spread") if len(l["toes"]) > 1 else 0.0
            r = frame @ rot(g("toe") + a.get("each", {}).get(t, 0.0), g("yaw") + fan); hd = P[l["ft"]] @ M[l["ft"]].inverted() @ self.head[t]
            R[t] = r; P[t] = about(r, hd, M[t], self.head[t])

    def apply(self, name, t):
        p = self.now = self.moves[name](t); self.off = {}
        P = self.P = self.solve(p); pb = self.arm.pose.bones
        for b in self.order:
            q = self.par[b]; base = self.M[b] if q is None else P[q] @ (self.M[q].inverted() @ self.M[b])
            pb[b].matrix_basis = base.inverted() @ P[b]
        self.ground = bool(p.get("ground", 0.0))

# ---------------------------------------------------------------- the movements: name -> f(t), t from 0 to 1
def gait(ph, duty, A, h, heel=35.0, hang=40.0, mid=0.0):
    """one foot through one step: on the ground from +A to -A, then through the air to the front again, the toes hanging"""
    ph %= 1.0
    if ph < duty: u = ph / duty; return dict(x=mid + A - 2 * A * u, z=0.0, heel=heel * smooth((u - .55) / .45), toe=0.0)
    v = (ph - duty) / (1 - duty); return dict(x=mid - A + 2 * A * smooth(v), z=h * math.sin(math.pi * v) ** .8, heel=heel * (1 - v) + 18 * math.sin(math.pi * v), toe=hang * math.sin(math.pi * min(1.0, v * 1.15)) - 14 * smooth((v - .6) / .4), curl=14 * math.sin(math.pi * v))
def sn(t, ph=0.0): return math.sin(2 * math.pi * (t + ph))

LURK = dict(duty=.66, f=.150, h=.160)                        # the creeping walk: how long a foot stays down, and how far it travels (both ways, in body lengths)
def lurker():
    stand = dict(dz=-.045, pitch=2.0, neck=6.0, head=2.0, tail=-4.0, fl=dict(x=.035), fr=dict(x=-.03), hl=dict(x=-.035), hr=dict(x=.05))
    def idle(t): return plus(stand, dz=-.045 - .007 * sn(t), pitch=2 + .7 * sn(t), neck=6 + 2.5 * sn(t, .1), head=2 - 2 * sn(t, .2), neckr=1.5 * sn(t, .3), taily=7 * sn(t, .15), tail=-4 + 2 * sn(t, .4))
    def listen(t):
        # the head comes up, turns to one side and then to the other, tilted, and goes down to the ground again
        up = plus(stand, dz=-.035, pitch=-2, neck=-16, head=6, taily=10)
        return keys([(0, idle(0)), (.17, plus(up, necky=14, heady=22, headr=14)), (.38, plus(up, necky=18, heady=30, headr=20, neck=-18)), (.55, plus(up, necky=-12, heady=-20, headr=-12, taily=-8)),
                     (.75, plus(up, necky=-18, heady=-30, headr=-18, neck=-12, taily=-12)), (1, plus(stand, neck=20, head=12, jaw=6))], t)
    def walk(t):
        # creeping: foot by foot, hind left, front left, hind right, front right. Three of them are on the ground nearly all the time
        t = t * 2 % 1.0; o = dict(dz=-.066 + .005 * math.cos(4 * math.pi * t), pitch=3 + 1.0 * sn(2 * t, .1), roll=3 * sn(t, .05), bendy=7 * sn(t, .25), neck=14 + 3 * sn(2 * t), head=2, necky=-4 * sn(t, .25), taily=-14 * sn(t, .2), tail=-2)
        for f, ph in (("hl", 0), ("fl", .26), ("hr", .5), ("fr", .76)): o[f] = gait(ph + t, LURK["duty"], LURK["f"] if f[0] == "f" else LURK["h"], .030 if f[0] == "f" else .022, heel=30 if f[0] == "f" else 18, hang=14 if f[0] == "f" else 16, mid=-.005 if f[0] == "f" else .02)
        return o
    def run(t):
        t = t * 2 % 1.0; o = dict(dz=-.03 + .03 * sn(t, .1), dx=0.0, pitch=8 * sn(t, .62), bend=-16 * sn(t, .30), neck=10 - 6 * sn(t, .62), head=-2, tail=8 * sn(t, .5), jaw=6)
        for f, ph in (("hl", .0), ("hr", .08), ("fl", .46), ("fr", .56)): o[f] = gait(ph + t, .34, .19, .10, heel=48, hang=46, mid=.03 if f[0] == "h" else .0)
        return o
    wind = plus(stand, dx=-.10, dz=-.085, pitch=5, bend=-10, neck=-8, head=-2, jaw=12, tail=10, fl=dict(x=.03), fr=dict(x=.0))
    leap = plus(stand, dx=.10, dz=.075, pitch=-30, bend=-6, neck=26, head=10, jaw=34, tail=-14, fl=dict(x=.13, y=.03, z=.27, heel=-28, toe=-38, curl=-8), fr=dict(x=.06, y=-.03, z=.33, heel=-20, toe=-30, curl=-8), hl=dict(x=-.03, heel=30), hr=dict(x=.05, heel=22))
    slash = plus(stand, dx=.22, dz=-.035, pitch=4, bend=4, neck=4, head=-4, jaw=38, tail=6, fl=dict(x=.27, y=-.03, z=.01, heel=16, toe=18, curl=16), fr=dict(x=.20, y=.0, z=.05, heel=24, toe=30, curl=18), hl=dict(x=.0, heel=45), hr=dict(x=.07, heel=36))
    back = plus(stand, dx=.10, dz=-.05, pitch=3, neck=6, jaw=16, fl=dict(x=.13), fr=dict(x=.07, z=.03, heel=20, toe=26), hl=dict(x=-.01, heel=16), hr=dict(x=.06, heel=8))
    def attack(t): return keys([(0, stand), (.2, wind), (.44, leap), (.58, slash), (.8, back), (1, stand)], t)
    hurt = plus(stand, dx=-.07, dz=-.05, pitch=-7, roll=9, yaw=6, bendy=-10, neck=-14, necky=-16, head=-6, heady=-20, headr=-14, jaw=30, taily=16, fl=dict(x=-.02, z=.10, heel=20, toe=46, curl=20), fr=dict(x=-.04), hl=dict(x=-.05), hr=dict(x=.02))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # falling: the front legs give way, it goes down on its right side, and what is left of the tension leaves the legs
    k1 = plus(stand, dx=.02, dz=-.14, pitch=15, roll=8, neck=14, head=10, jaw=26, tail=-10, fl=dict(x=.03, heel=30), fr=dict(x=-.10, heel=70, toe=10), hl=dict(x=-.03), hr=dict(x=.06), ground=1)
    k2 = plus(k1, dy=-.05, dz=-.20, pitch=2, roll=34, neck=10, necky=-10, jaw=22, fl=dict(x=.07, y=-.04, z=.05, heel=34, toe=34, b=.5), fr=dict(x=.06, y=.05, z=.13, heel=50, toe=30, b=.6), hl=dict(x=-.02, y=-.03, z=.0, heel=20, b=.3), hr=dict(x=.08, y=.04, z=.10, heel=30, b=.5))
    # (on its right side: what was left falls to the right, so the left legs come down over the right ones)
    # The legs stretch out fore and aft: straight down from the body they would look, seen from the belly side, as if it stood.
    lie = dict(ground=1, dy=-.12, roll=80, yaw=5, pitch=1, neck=2, necky=-8, head=2, heady=-10, jaw=20, tail=-6, taily=14, bend=2, fl=dict(x=.16, y=-.10, z=.10, heel=10, toe=30, curl=16, b=1), fr=dict(x=.10, y=.07, z=.06, heel=34, toe=40, curl=22, b=1),
               hl=dict(x=-.10, y=-.10, z=.06, heel=70, toe=70, curl=10, b=1), hr=dict(x=-.02, y=.07, z=.05, heel=58, toe=64, curl=16, b=1))
    last = plus(lie, roll=92, neck=-8, necky=-12, head=-6, heady=-16, jaw=16, fl=dict(x=.22, y=-.16, z=.12, heel=-14, toe=16, curl=18, b=1), fr=dict(x=.15, y=.08, z=.05, heel=22, toe=36, curl=24, b=1), hl=dict(x=-.17, y=-.16, z=.09, heel=86, toe=92, curl=8, b=1), hr=dict(x=-.05, y=.08, z=.03, heel=64, toe=70, curl=14, b=1))
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.6, plus(lie, roll=62)), (.8, lie), (1, last)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, rest=lambda t: {})

def quad(crouch=.02, stag=.035, low=4.0, head=0.0, tail=0.0, wag=6.0, step=(.11, .12), lift=.05, four=False, duty=.54, stride=.17, leap=.09, flex=14.0, listen=None, attack=None, jaw=1.0, lie=None, knee=None, swing=1.0, roll=2.0, fall=-.08):
    """the movements most four-legged animals share. low, head: how neck and head are held; wag: the tail; four: walks foot by foot (heavy animals) instead of in pairs"""
    stand = dict(dz=-crouch, neck=low, head=head, tail=tail, fl=dict(x=stag), fr=dict(x=-stag * .8), hl=dict(x=-stag), hr=dict(x=stag * 1.1))
    def idle(t): return plus(stand, dz=-crouch - .005 * sn(t), pitch=.5 * sn(t), neck=low + 2.0 * sn(t, .1), head=head - 1.6 * sn(t, .2), neckr=1.2 * sn(t, .3), necky=1.5 * sn(t, .4), taily=wag * sn(t, .15), tail=tail + 1.5 * sn(t, .4))
    def walk(t):
        t = t * 2 % 1.0; o = dict(dz=-crouch - .008 + .006 * math.cos(4 * math.pi * t), pitch=1.0 * sn(2 * t, .1), roll=roll * sn(t, .05), bendy=4 * swing * sn(t, .25), neck=low + 3 + 2.5 * sn(2 * t), head=head, necky=-3 * swing * sn(t, .25), taily=-wag * sn(t, .2), tail=tail + 2)
        for f, ph in ((("hl", 0), ("fl", .25), ("hr", .5), ("fr", .75)) if four else (("fl", 0), ("hr", .05), ("fr", .5), ("hl", .55))): o[f] = gait(ph + t, duty, step[0] if f[0] == "f" else step[1], lift, heel=26, hang=34, mid=.005)
        return o
    def run(t):
        t = t * 2 % 1.0; o = dict(dz=-crouch - .01 + .03 * sn(t, .1), pitch=.5 * flex * sn(t, .62), bend=-flex * sn(t, .30), neck=low * .6 - 5 * sn(t, .62), head=head - 2, tail=tail - 16 + 8 * sn(t, .5), jaw=8 * jaw)
        for f, ph in (("hl", .0), ("hr", .08), ("fl", .46), ("fr", .56)): o[f] = gait(ph + t, .34, stride, leap, heel=44, hang=44, mid=.03 if f[0] == "h" else .0)
        return o
    if attack is None:
        # a bite: back on the haunches, forward with the whole body, a shake of the head
        wind = plus(stand, dx=-.08, dz=-crouch - .05, pitch=3, bend=-6, neck=-10, head=8, tail=tail + 8, jaw=10 * jaw)
        jump = plus(stand, dx=.10, dz=-crouch + .03, pitch=-12, bend=-4, neck=6, head=-6, jaw=30 * jaw, tail=tail - 12, fl=dict(x=.15, z=.11, heel=10, toe=26, curl=10), fr=dict(x=.07, z=.07, heel=24, toe=34, curl=12), hl=dict(x=-.03, heel=26), hr=dict(x=.04, heel=20))
        bite = plus(stand, dx=.19, dz=-crouch - .02, pitch=3, neck=16, head=4, heady=16, headr=18, necky=8, jaw=6 * jaw, tail=tail - 6, fl=dict(x=.20), fr=dict(x=.14), hl=dict(x=.05, heel=16), hr=dict(x=.12, heel=10))
        away = plus(stand, dx=.09, dz=-crouch - .03, neck=10, heady=-10, headr=-10, jaw=12 * jaw, fl=dict(x=.12), fr=dict(x=.05, z=.03, heel=16, toe=20), hl=dict(x=.02, heel=6), hr=dict(x=.08))
        attack = (wind, jump, bite, away)
    def strike(t): w, j, b, a = (plus(stand, **q) for q in attack); return keys([(0, stand), (.2, w), (.44, j), (.58, b), (.8, a), (1, stand)], t)
    hurt = plus(stand, dx=-.06, dz=-crouch - .04, pitch=-5, roll=8, yaw=5, bendy=-10, neck=low - 14, necky=-14, head=head - 4, heady=-18, headr=-12, jaw=26 * jaw, taily=14, tail=tail + 14, fl=dict(x=-.01, z=.09, heel=20, toe=40, curl=16), fr=dict(x=-.04), hl=dict(x=-.04), hr=dict(x=.02))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    k1 = plus(stand, dx=.02, dz=-crouch - .13, pitch=14, roll=8, neck=low + 8, head=head + 8, jaw=22 * jaw, tail=tail + 6, fl=dict(x=.03, heel=30), fr=dict(x=-.10, heel=66, toe=10), hl=dict(x=-.03), hr=dict(x=.06), ground=1)
    if knee: k1 = plus(k1, **knee)                            # (a head that hangs low: not into the ground, or the whole animal would be lifted)
    k2 = plus(k1, dy=fall * .4, dz=-crouch - .18, pitch=2, roll=34, necky=-10, fl=dict(x=.07, y=-.04, z=.05, heel=34, toe=34, b=.5), fr=dict(x=.06, y=.05, z=.13, heel=50, toe=30, b=.6), hl=dict(x=-.02, y=-.03, heel=20, b=.3), hr=dict(x=.08, y=.04, z=.10, heel=30, b=.5))
    l1 = dict(ground=1, dy=fall, roll=80, yaw=5, pitch=1, neck=2, necky=-8, head=2, heady=-10, jaw=20 * jaw, tail=-4, taily=14, bend=2, fl=dict(x=.15, y=-.10, z=.09, heel=10, toe=30, curl=14, b=1), fr=dict(x=.09, y=.05, z=.06, heel=30, toe=40, curl=18, b=1),
              hl=dict(x=-.09, y=-.10, z=.06, heel=60, toe=64, curl=10, b=1), hr=dict(x=-.01, y=.05, z=.05, heel=50, toe=58, curl=14, b=1))
    l2 = plus(l1, roll=92, neck=-8, necky=-12, head=-6, heady=-14, jaw=16 * jaw, fl=dict(x=.20, y=-.15, z=.11, heel=-10, toe=16, curl=16, b=1), fr=dict(x=.14, y=.06, z=.05, heel=20, toe=36, curl=20, b=1), hl=dict(x=-.15, y=-.15, z=.08, heel=76, toe=84, curl=8, b=1), hr=dict(x=-.04, y=.06, z=.03, heel=56, toe=64, curl=12, b=1))
    if lie: l1, l2 = plus(l1, **lie), plus(l2, **lie)
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.6, plus(l1, roll=62)), (.8, l1), (1, l2)], t)
    up = plus(stand, neck=low - 16, head=head + 4)
    look = listen or [(.17, plus(up, necky=14, heady=20, headr=8)), (.38, plus(up, necky=16, heady=26, headr=12)), (.55, plus(up, necky=-12, heady=-18, headr=-8)), (.75, plus(up, necky=-16, heady=-26, headr=-12)), (.9, plus(stand, neck=low + 24, head=head + 8))]
    def listening(t): return keys([(0, idle(0))] + [(u, plus(stand, **q)) for u, q in look] + [(1, idle(0))], t)
    return dict(idle=idle, listen=listening, walk=walk, run=run, attack=strike, hit=hit, die=die, rest=lambda t: {})

def hound(): return quad(crouch=.045, low=12, head=0, tail=2, wag=5, step=(.155, .155), duty=.47, lift=.065, stride=.20, leap=.09, flex=18, jaw=0.0)
def brass():
    return quad(crouch=.045, low=2, head=2, tail=-14, wag=22, step=(.155, .155), duty=.48, lift=.065, stride=.20, leap=.08, flex=14, jaw=0.0, swing=.7, lie=dict(necky=5, heady=6, neck=10))
def rat():
    # it sits up, its front feet off the ground, and smells the air; then it goes on with its nose on the floor
    sit = dict(dx=-.05, dz=.055, pitch=-34, bend=-8, neck=8, head=12, fl=dict(x=.03, z=.25, heel=40, toe=60, curl=16), fr=dict(x=.01, z=.23, heel=46, toe=60, curl=16), hl=dict(x=-.01), hr=dict(x=.02))
    d = quad(crouch=.02, stag=.025, low=6, head=2, tail=0, wag=7, step=(.13, .13), duty=.50, lift=.05, stride=.165, leap=.06, flex=16, swing=1.3, fall=-.05,
                listen=[(.17, plus(sit, necky=6)), (.38, plus(sit, head=2, heady=14, headr=8)), (.55, plus(sit, head=14, heady=-12, headr=-6)), (.75, dict(neck=22, head=12, heady=8)), (.9, dict(neck=24, head=14, heady=-10))])
    run = d["run"]; d["run"] = lambda t: plus(run(t), tailz=.07 + .03 * sn(2 * t, .2))      # running it carries its tail
    return d
def tusker():
    a = dict(dx=-.08, dz=-.045, pitch=5, bend=-3, neck=18, head=10, tail=6)
    b = dict(dx=.11, dz=-.035, pitch=7, neck=20, head=8, tail=-16, fl=dict(x=.13, z=.03, heel=20, toe=26), fr=dict(x=.05, heel=10), hl=dict(x=-.04, heel=28), hr=dict(x=.03, heel=22))
    c = dict(dx=.17, dz=.01, pitch=-10, roll=5, neck=-15, head=-12, heady=10, headr=12, tail=-10, fl=dict(x=.17, z=.10, heel=16, toe=30), fr=dict(x=.14), hl=dict(x=.0, heel=26), hr=dict(x=.06, heel=18))
    d = dict(dx=.08, dz=-.03, pitch=2, neck=6, head=2, heady=-8, fl=dict(x=.11), fr=dict(x=.07), hl=dict(x=-.01), hr=dict(x=.05))
    root = [(.17, dict(neck=24, head=14, necky=8)), (.38, dict(neck=28, head=6, necky=8, headr=6)), (.55, dict(neck=24, head=16, necky=-8)), (.75, dict(neck=28, head=6, necky=-8, headr=-6)), (.9, dict(neck=-8, head=-2, heady=12))]
    return quad(crouch=.03, stag=.03, low=5, head=4, tail=0, wag=10, step=(.135, .135), lift=.055, four=True, duty=.64, stride=.18, leap=.07, flex=8, swing=.6, roll=1.6, jaw=0.0, knee=dict(neck=-10, head=-6, pitch=10), listen=root, attack=(a, b, c, d), fall=-.05, lie=dict(necky=4, heady=4))
def bear():
    # it rises on its hind legs and comes down with both paws
    a = dict(dx=-.05, dz=-.05, pitch=-6, neck=-6, head=8, fl=dict(x=.02), fr=dict(x=.0))
    b = dict(dx=-.02, dz=.14, pitch=-46, bend=-10, neck=30, head=16, fl=dict(x=.06, y=.03, z=.46, heel=-30), fr=dict(x=-.02, y=-.03, z=.52, heel=-20), hl=dict(x=-.02, heel=0), hr=dict(x=.03, heel=0))
    c = dict(dx=.10, dz=-.03, pitch=2, bend=4, neck=12, head=6, fl=dict(x=.17, heel=6), fr=dict(x=.13, y=.03, z=.03, heel=16), hl=dict(x=-.01, heel=16), hr=dict(x=.05, heel=10))
    d = dict(dx=.05, dz=-.03, neck=8, head=2, heady=-12, fl=dict(x=.10), fr=dict(x=.03), hl=dict(x=-.02), hr=dict(x=.04))
    sniff = [(.17, dict(neck=-10, head=-10, heady=12)), (.38, dict(neck=-14, head=-16, heady=18, headr=6)), (.55, dict(neck=-10, head=-12, heady=-12)), (.75, dict(neck=-12, head=-14, heady=-20, headr=-8)), (.9, dict(neck=20, head=12))]
    return quad(crouch=.025, stag=.03, low=8, head=4, step=(.15, .15), lift=.055, four=True, duty=.64, stride=.185, leap=.07, flex=12, swing=1.0, roll=3.0, jaw=0.0, knee=dict(neck=-12, head=-10, pitch=9), listen=sniff, attack=(a, b, c, d), fall=-.05)
def beetle():
    """six legs: three of them (front and hind on one side, the middle one on the other) are always on the ground"""
    TRI = (("fl", .0), ("mr", .03), ("hl", .06), ("fr", .5), ("ml", .53), ("hr", .56)); stand = dict(dz=-.012, pinch=4.0)
    def idle(t): return plus(stand, dz=-.012 - .006 * sn(t), pitch=.5 * sn(t, .1), head=2.5 * sn(t, .2), heady=2.5 * sn(t, .45), pinch=5 + 5 * sn(t, .3))
    def listen(t):
        up = plus(stand, dz=.0, pitch=-7, neck=-5, head=-10)
        return keys([(0, idle(0)), (.17, plus(up, heady=12, necky=5, pinch=24)), (.38, plus(up, heady=16, necky=7, pinch=2)), (.55, plus(up, heady=-10, necky=-5, pinch=26)), (.75, plus(up, heady=-16, necky=-7, pinch=2)), (1, idle(0))], t)
    def step(t, A, duty, lift, **kw):
        t = t * 2 % 1.0; o = dict(dz=-.018 + .007 * math.cos(4 * math.pi * t), roll=1.6 * sn(t, .05), yaw=1.8 * sn(t, .3), pitch=.8 * sn(2 * t), head=2 * sn(2 * t, .2), pinch=6 + 4 * sn(t), **kw)
        for f, ph in TRI: o[f] = gait(ph + t, duty, A, lift, heel=10, hang=0)
        return o
    def walk(t): return step(t, .115, .56, .06)
    def run(t): return plus(step(t, .145, .50, .075), pinch=22 + 6 * sn(t * 2), neck=3)
    wind = plus(stand, dx=-.07, dz=-.005, pitch=-11, neck=-6, head=-10, pinch=40, fl=dict(x=-.02), fr=dict(x=-.02, z=.03))
    jump = plus(stand, dx=.10, dz=.012, pitch=-5, neck=2, head=2, pinch=44, fl=dict(x=.10, z=.05), fr=dict(x=.12, z=.03), ml=dict(x=.04), mr=dict(x=.05))
    snap = plus(stand, dx=.15, dz=-.03, pitch=4, neck=5, head=9, pinch=-13, fl=dict(x=.12), fr=dict(x=.12), ml=dict(x=.07), mr=dict(x=.08), hl=dict(x=.02), hr=dict(x=.03))
    away = plus(stand, dx=.06, dz=-.02, head=-4, heady=8, pinch=-6, fl=dict(x=.06, z=.03), fr=dict(x=.06), ml=dict(x=.03), mr=dict(x=.03, z=.03))
    def attack(t): return keys([(0, stand), (.2, wind), (.44, jump), (.58, snap), (.8, away), (1, stand)], t)
    hurt = plus(stand, dx=-.06, dz=-.03, pitch=-7, roll=11, yaw=7, neck=-5, head=-14, heady=-12, pinch=34, fl=dict(x=-.02, y=-.02, z=.09), ml=dict(z=.04), hr=dict(x=-.03))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # it topples over, rocks on its back, and the legs close over the belly
    def legs(x, y, z, b, n=1.0): return {f: dict(x=(x if f[0] == "f" else -x if f[0] == "h" else 0.0) * n, y=(-y if f[1] == "l" else y), z=z + (.02 if f in ("fl", "mr", "hl") else 0.0), b=b) for f in FEET}
    k1 = plus(stand, dz=-.10, roll=26, pitch=4, pinch=30, head=-8, ground=1, **{k: dict(v) for k, v in legs(.03, -.03, .02, .3).items()})
    k2 = plus(stand, ground=1, roll=92, yaw=4, pinch=36, head=-14, **legs(.05, -.03, .05, 1))
    k3 = plus(stand, ground=1, roll=196, yaw=6, pinch=20, head=-12, neck=-4, **legs(-.02, .05, .09, 1))
    last = plus(stand, ground=1, roll=170, yaw=5, pinch=-6, head=6, neck=4, **legs(-.05, .13, .13, 1))
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.62, k3), (.8, plus(last, roll=164)), (1, last)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, rest=lambda t: {})
def foreman():
    """a crane on four legs: it sets one foot after the other, the cab turns on its ring, the hook swings behind every movement"""
    stand = dict(dz=-.018)
    def idle(t): return plus(stand, dz=-.018 - .004 * sn(t), turret=2.5 * sn(t, .2), hookp=3 * sn(t, .1), hookr=3 * sn(t, .35), arm=2 * sn(t, .3), elbow=-3 * sn(t, .4), boom=.8 * sn(t, .6))
    def listen(t):
        q = lambda a, **kw: plus(stand, turret=a, **kw)
        return keys([(0, idle(0)), (.17, q(24, hookr=9, hookp=-5)), (.38, q(34, nod=4, hookr=-5, elbow=-8)), (.55, q(-10, hookr=-10, hookp=6)), (.75, q(-32, nod=4, hookr=5, elbow=8)), (1, idle(0))], t)
    def step(t, A, duty, lift, order, **kw):
        t = t * 2 % 1.0; o = dict(dz=-.036 + .007 * math.cos(8 * math.pi * t), roll=1.6 * sn(t, .10), pitch=.8 * sn(2 * t, .1), turret=-2.5 * sn(t, .2), hookp=8 * sn(2 * t, .15), hookr=6 * sn(t, .3), elbow=2.5 * sn(2 * t, .3), arm=1.5 * sn(2 * t), boom=1.0 * sn(2 * t, .2), **kw)
        for f, ph in order: o[f] = gait(ph + t, duty, A, lift, heel=0, hang=0, mid=-.035 if f[0] == "f" else .03)      # (its feet stand far out: they step under it)
        return o
    def walk(t): return step(t, .080, .70, .055, (("hl", 0), ("fl", .25), ("hr", .5), ("fr", .75)))
    def run(t): return step(t, .095, .55, .070, (("fl", 0), ("hr", .06), ("fr", .5), ("hl", .56)), nod=3)
    wind = plus(stand, dx=-.03, dz=-.03, pitch=-2, turret=34, arm=-22, elbow=-26, wrist=-10, boom=-7, hookr=-16, hookp=8)
    jump = plus(stand, dx=.03, dz=-.01, pitch=2, turret=-8, arm=-14, elbow=-34, wrist=-20, boom=-4, hookr=22, hookp=-10, fl=dict(x=.03, z=.03))
    hit_ = plus(stand, dx=.06, dz=-.045, pitch=5, turret=-34, arm=16, elbow=22, wrist=12, boom=3, hookr=34, hookp=-18, fl=dict(x=.06), fr=dict(x=.02))
    away = plus(stand, dx=.03, dz=-.03, pitch=1, turret=-16, arm=6, elbow=6, hookr=-14, hookp=10, fl=dict(x=.03, z=.02))
    def attack(t): return keys([(0, stand), (.2, wind), (.44, jump), (.58, hit_), (.8, away), (1, stand)], t)
    hurt = plus(stand, dx=-.035, dz=-.035, pitch=-4, roll=5, turret=12, nod=-4, arm=-10, elbow=-12, boom=-3, hookr=18, hookp=14, fl=dict(x=-.02, z=.035))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # a leg gives way, then all of them: it sits down on its belly, the cab turns to the side, arm and hook hang
    k1 = plus(stand, dz=-.07, roll=-8, pitch=5, turret=6, arm=8, elbow=10, hookr=16, hookp=-12, fr=dict(x=.05, y=-.04), hr=dict(x=-.02, y=-.03))
    k2 = plus(stand, dz=-.15, roll=-11, pitch=8, turret=-8, arm=22, elbow=18, boom=-2, hookr=-12, hookp=10, fl=dict(x=.03, y=.03), fr=dict(x=.07, y=-.06), hl=dict(x=-.03, y=.03), hr=dict(x=-.05, y=-.05))
    last = plus(k2, dz=-.235, roll=-8, pitch=10, turret=-24, nod=6, lean=-3, arm=34, elbow=16, wrist=-14, boom=-3, hookr=8, hookp=-8, fl=dict(x=.06, y=.05), fr=dict(x=.09, y=-.07), hl=dict(x=-.05, y=.05), hr=dict(x=-.07, y=-.06))
    def die(t): return keys([(0, hurt), (.2, k1), (.45, k2), (.7, plus(last, dz=-.245)), (1, last)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, rest=lambda t: {})
def croc():
    """low between its elbows, a wave running through the whole length of it, from the neck to the tip of the tail; what it does fast it does with the jaws"""
    feet = dict(fl=dict(x=-.012, y=.014), fr=dict(x=.022, y=-.036), hl=dict(x=-.006), hr=dict(x=.008))
    stand = dict(dz=-.016, head=4.0, jaw=-25.0, tail=13.0, **feet)
    F = lambda **kw: {f: dict(feet[f], x=feet[f]["x"] + kw.get(f, {}).pop("x", 0.0), **kw.get(f, {})) for f in ("fl", "fr", "hl", "hr")}
    def idle(t): return plus(stand, dz=-.016 - .0035 * sn(t), pitch=.35 * sn(t, .1), head=4 - 1.0 * sn(t, .1), jaw=-24.5 + 1.5 * sn(t, .15), heady=1.4 * sn(t, .4), wave=2.6, wph=t, ch=3 * sn(t, .3), chr=4 * sn(2 * t, .1))
    def listen(t):
        # it raises its head and lets the jaws fall open, as crocodiles do in the sun, and looks to both sides out of them
        up = plus(stand, dz=-.008, pitch=-2, neck=-9, head=-3, jaw=-6)
        return keys([(0, idle(0)), (.17, plus(up, necky=9, heady=12, bendy=5, taily=-14, ch=10)), (.38, plus(up, necky=12, heady=17, bendy=7, jaw=0, taily=-20, ch=4)), (.55, plus(up, necky=-7, heady=-10, jaw=-2, taily=10, ch=9)), (.75, plus(up, necky=-12, heady=-17, bendy=-7, jaw=-9, taily=20, ch=5)), (1, idle(0))], t)
    def step(t, duty, A, lift, sway, order, **kw):
        t = t * 2 % 1.0
        o = plus(stand, **dict(dict(dz=-.014 + .0045 * math.cos(4 * math.pi * t), yaw=sway * .55 * sn(t, .25), bendy=-sway * 1.7 * sn(t, .25), necky=sway * .75 * sn(t, .25), heady=sway * .35 * sn(t, .18), roll=2.2 * sn(t, .05), pitch=.6 * sn(2 * t, .2), wave=sway * .95, wph=t + .30,
                 taily=sway * 1.1 * sn(t, .22), tail=14, head=4 + 1.2 * sn(2 * t), jaw=-24.5, ch=9 * sn(2 * t, .35), chr=9 * sn(t, .4)), **kw))
        for f, ph in order: g = gait(ph + t, duty, A, lift, heel=32, hang=24); g["x"] += feet[f]["x"]; g["y"] = feet[f].get("y", 0.0); o[f] = g
        return o
    def walk(t): return step(t, .62, .050, .030, 7.5, (("hl", 0), ("fl", .46), ("hr", .5), ("fr", .96)))
    def run(t): return plus(step(t, .46, .064, .044, 9.5, (("hl", 0), ("fr", .04), ("hr", .5), ("fl", .54))), jaw=-11 + 3 * sn(4 * t), neck=-4, dz=-.006 + .008 * sn(4 * t), ch=-16 + 12 * sn(4 * t, .3))
    # it draws itself together like a spring, goes off, snaps, and shakes what it has
    wind = plus(stand, dx=-.050, dz=-.030, pitch=-1, bendy=-16, necky=-14, heady=-12, neck=-3, head=3, jaw=-8, taily=40, ch=-10, **F(fl=dict(x=.0), fr=dict(x=-.012)))
    jump = plus(stand, dx=.055, dz=.012, pitch=-7, bendy=7, necky=4, neck=-5, head=-3, jaw=8, taily=-12, ch=26, **F(fl=dict(x=.055, z=.034, heel=10), fr=dict(x=.035, z=.024, heel=20), hl=dict(x=-.022, heel=24), hr=dict(x=.0, heel=18)))
    bite = plus(stand, dx=.100, dz=-.020, pitch=3, bendy=13, necky=14, heady=12, headr=24, neck=4, head=7, jaw=-27, taily=-44, ch=-22, **F(fl=dict(x=.080), fr=dict(x=.062), hl=dict(x=.020, heel=14), hr=dict(x=.035, heel=10)))
    shake = plus(stand, dx=.080, dz=-.018, pitch=1, bendy=-10, necky=-16, heady=-14, headr=-26, neck=2, head=5, jaw=-27, taily=30, ch=14, chr=20, **F(fl=dict(x=.075), fr=dict(x=.055), hl=dict(x=.016, heel=8), hr=dict(x=.03, heel=8)))
    away = plus(stand, dx=.040, dz=-.016, bendy=5, necky=7, heady=6, headr=10, jaw=-25, taily=-12, **F(fl=dict(x=.05), fr=dict(x=.03, z=.015, heel=14), hl=dict(x=.01), hr=dict(x=.02)))
    def attack(t): return keys([(0, stand), (.22, wind), (.44, jump), (.56, bite), (.72, shake), (.86, away), (1, stand)], t)
    hurt = plus(stand, dx=-.035, dz=-.022, pitch=-3, roll=8, yaw=5, bendy=-14, neck=-12, necky=-12, head=-2, heady=-14, headr=-14, jaw=4, taily=36, ch=20, **F(fl=dict(x=-.01, z=.03, heel=20), fr=dict(x=-.02), hl=dict(x=-.02), hr=dict(x=.01)))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # it rears, thrashes round on its own length and comes to rest on its back, the pale belly up
    k1 = plus(stand, ground=1, dz=-.02, pitch=-4, roll=26, bendy=18, necky=14, jaw=6, taily=-46, tail=4, fl=dict(x=.02, z=.03, b=.5), hl=dict(x=.0, z=.02, b=.5))
    k2 = plus(stand, ground=1, roll=96, yaw=6, bendy=-5, necky=-4, heady=-4, head=2, jaw=0, taily=8, tail=0, **{f: dict(x=.0, y=-.02 if f[1] == "l" else .02, z=.02, b=1) for f in ("fl", "fr", "hl", "hr")})
    k3 = plus(k2, roll=168, yaw=9, bendy=12, necky=8, heady=6, jaw=-8, taily=-26)
    last = plus(k2, roll=178, yaw=8, bendy=8, necky=10, heady=8, head=2, jaw=-13, taily=-20, chr=60, fl=dict(x=.03, y=.030, z=.03, b=1), fr=dict(x=.02, y=-.055, z=.02, b=1), hl=dict(x=-.03, y=.035, z=.03, b=1), hr=dict(x=-.02, y=-.045, z=.025, b=1))
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.62, k3), (.8, plus(last, roll=172, taily=14, bendy=-4)), (1, last)], t)
    # the two announced blows (sp1: the tail goes once all the way round behind it; sp2: it rolls on its own axis with what it holds)
    low = {f: dict(x=.0, y=-.02 if f[1] == "l" else .02, z=.02, b=1) for f in ("fl", "fr", "hl", "hr")}
    t1 = plus(stand, dz=-.026, yaw=-12, roll=-4, bendy=-20, necky=-12, heady=-14, headr=8, jaw=-4, taily=58, ch=12, **F(fl=dict(x=.02, z=.02, heel=14), hr=dict(x=-.01)))
    t2 = plus(stand, dz=-.010, yaw=6, roll=6, bendy=8, necky=-16, heady=-16, jaw=4, taily=8, tail=2, ch=-16, **F(hl=dict(x=.02, z=.03, heel=20), fr=dict(x=.03)))
    t3 = plus(stand, dz=-.020, yaw=24, roll=5, bendy=24, necky=6, heady=4, headr=-8, jaw=2, taily=-72, ch=-20, **F(fl=dict(x=-.02), hr=dict(x=.03, z=.02, heel=18)))
    t4 = plus(stand, dz=-.016, yaw=12, roll=2, bendy=10, necky=4, heady=6, jaw=-16, taily=-40, ch=8, **F(hl=dict(x=-.01), fr=dict(x=.01, z=.015, heel=12)))
    def sp1(t): return keys([(0, stand), (.26, t1), (.42, t2), (.56, t3), (.70, plus(t3, taily=-58, yaw=21)), (.86, t4), (1, stand)], t)
    def sp2(t):
        return keys([(0, stand), (.14, plus(bite, bendy=-6, necky=-4, heady=-4, taily=12)), (.26, plus(stand, ground=1, roll=70, dx=.05, bendy=-10, necky=-6, jaw=-27, taily=34, **low)), (.44, plus(stand, ground=1, roll=180, dx=.05, bendy=9, necky=8, heady=8, jaw=-27, taily=-40, **low)),
                     (.62, plus(stand, ground=1, roll=290, dx=.05, bendy=-9, necky=-10, heady=-8, jaw=-27, taily=40, **low)), (.76, plus(stand, ground=1, roll=356, dx=.05, dz=-.03, bendy=8, necky=9, jaw=-27, taily=-22)), (1, plus(stand, roll=360))], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, sp1=sp1, sp2=sp2, rest=lambda t: {})
def croc_w():
    """in the water: legs folded back, the tail does the work; what shows above the surface is decided by --water"""
    m = croc(); legs = dict(fl=dict(x=-.07, z=-.012, heel=30), fr=dict(x=-.04, z=-.012, heel=30), hl=dict(x=-.09, z=-.015, heel=40), hr=dict(x=-.09, z=-.015, heel=40))
    still = dict(dz=0, pitch=-4, neck=2, head=3, jaw=-27, tail=4, **legs)
    def idle(t): return plus(still, dz=.0035 * sn(t), heady=2.5 * sn(t, .2), wave=2.5, wph=t)
    def walk(t): return plus(still, yaw=2.5 * sn(2 * t, .25), bendy=-7 * sn(2 * t, .25), necky=3.5 * sn(2 * t, .25), wave=9, wph=2 * t + .2, dz=.003 * sn(4 * t))
    hold = plus(still, neck=-7, head=-2, jaw=-12, pitch=-5)
    def run(t): return plus(hold, heady=13 * sn(2 * t), headr=16 * sn(2 * t, .2), necky=9 * sn(2 * t, .05), roll=6 * sn(2 * t, .15), wave=9, wph=2 * t, dz=.008 * sn(4 * t))
    hurt = plus(still, pitch=-5, roll=12, bendy=-12, neck=-9, necky=-12, heady=-12, headr=-14, jaw=5, taily=34)
    def hit(t): return keys([(0, still), (.35, hurt), (1, still)], t)
    return dict(idle=idle, walk=walk, run=run, attack=m["attack"], hit=hit, die=m["die"], sp1=m["sp1"], sp2=m["sp2"], rest=m["rest"])
def choir():
    """six arms, one after the other like a wave from behind to the front, and everything on it swings and looks about by itself"""
    stand = dict(dz=-.014, head=3.0, wl=4.0, wr=4.0)
    def life(t, k=1.0):
        return dict(h2=4 * k * sn(t, .60), h2y=10 * k * sn(t, .05), h2r=5 * k * sn(t, .3), h3=5 * k * sn(t, .35), h3y=-10 * k * sn(t, .75), h3r=5 * k * sn(t, .9), cr=4 * k * sn(t, .1), crr=5 * k * sn(t, .3), cry=8 * k * sn(t, .55), to=6 * k * sn(t, .25), tor=7 * k * sn(t, .45), toy=8 * k * sn(t, .7),
                    wl=4 + 16 * k * sn(t, .15), wr=4 + 16 * k * sn(t, .65), wlp=8 * k * sn(t, .4), wrp=8 * k * sn(t, .9), sac=3 * k * sn(t, .2), sacr=3.5 * k * sn(t, .5), fla=2 * k * sn(t, .35), flar=3 * k * sn(t, .6))
    def idle(t): return plus(stand, dz=-.014 - .006 * sn(t), pitch=.5 * sn(t, .1), heady=6 * sn(t, .3), head=3 - 3.5 * sn(t, .2), headr=3 * sn(t, .5), bend=.8 * sn(t, .05), **life(t))
    def listen(t):
        # one head after the other turns the same way, until all of them look at the same thing
        q = lambda a, b, c, e, f, h=-4.0: plus(stand, heady=a, h2y=b, h3y=c, cry=e, toy=f, head=h, h2=-3, h3=-3, wl=-14, wr=-14, cr=-4)
        return keys([(0, idle(0)), (.17, q(20, 4, 0, 0, 0)), (.38, q(24, 30, 24, 24, 34)), (.55, q(-12, 24, 10, 22, 34, 4)), (.75, q(-24, -24, -30, -24, -34)), (1, idle(0))], t)
    def step(t, duty, A, lift, k, **kw):
        t = t * 2 % 1.0; o = plus(dict(dz=-.026 + .006 * math.cos(12 * math.pi * t), yaw=1.8 * sn(t, .25), roll=2.4 * sn(t, .05), pitch=.9 * sn(2 * t), bendy=-5 * sn(t, .25), heady=4 * sn(t, .25), headr=3 * sn(t, .1), head=4 + 4 * sn(2 * t, .2)), **life(t, k)); o["sac"] = 5 * k * sn(2 * t, .3); o["sacr"] = 6 * k * sn(t, .2); o["fla"] = 5 + 5 * k * sn(2 * t, .15); o["flar"] = 5 * k * sn(t, .3); o.update(kw)
        for f, ph in (("hl", .0), ("ml", -.17), ("fl", -.34), ("hr", .5), ("mr", .33), ("fr", .16)): o[f] = gait(ph + t, duty, A, lift, heel=16, hang=12)
        return o
    def walk(t): return step(t, .67, .072, .060, .9)
    def run(t): return step(t, .56, .090, .085, 1.4, head=-6, wl=24, wr=24, to=8)
    # it rears up on its four hind arms, all mouths to the ceiling, and comes down with both fists
    wind = plus(stand, dx=-.05, dz=-.045, pitch=-3, bend=-5, head=9, h2=8, h3=8, cr=10, to=14, wl=-26, wr=-26, sac=8, fla=10, fl=dict(x=-.02), fr=dict(x=-.03, z=.03, heel=20))
    jump = plus(stand, dx=-.02, dz=.045, pitch=-19, bend=-15, head=-14, h2=-10, h3=-12, cr=-8, to=-14, wl=34, wr=34, sac=-14, fla=-4, fl=dict(x=.03, y=.02, z=.30, heel=-26), fr=dict(x=.01, y=-.02, z=.34, heel=-20))
    slam = plus(stand, dx=.075, dz=-.060, pitch=7, bend=7, head=7, h2=8, h3=10, cr=14, to=22, wl=-20, wr=-20, sac=14, sacr=6, fla=22, fl=dict(x=.085, y=-.01), fr=dict(x=.07, y=.01), ml=dict(x=.02), mr=dict(x=.02), hl=dict(x=.0, heel=14), hr=dict(x=.02, heel=10))
    rest_ = plus(slam, dx=.065, dz=-.050, pitch=4, bend=4, head=2, h2=2, h3=2, cr=2, to=-4, sac=-6, fla=4, wl=8, wr=8)
    away = plus(stand, dx=.030, dz=-.028, pitch=1, head=-4, h2=-4, heady=-7, wl=10, wr=10, fl=dict(x=.05, z=.02), fr=dict(x=.045))
    def attack(t): return keys([(0, stand), (.22, wind), (.45, jump), (.57, slam), (.70, rest_), (.86, away), (1, stand)], t)
    hurt = plus(stand, dx=-.045, dz=-.030, pitch=-5, roll=6, yaw=4, bendy=-8, head=-10, heady=-14, h2=-12, h2y=-18, h3=-14, h3y=16, cr=-14, crr=12, to=-18, tor=14, wl=40, wr=30, sac=-10, fla=12, fl=dict(x=-.03, z=.05, heel=20), fr=dict(x=-.03))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # one arm after the other buckles; it comes down on what hangs under it, and the heads sink one by one
    k1 = plus(stand, ground=1, dz=-.09, roll=8, pitch=6, bendy=8, head=8, heady=12, h2=10, h3=-8, cr=12, crr=-10, to=14, wl=30, wr=-10, fl=dict(x=.03, y=.04), ml=dict(y=.03), fr=dict(x=.0), sac=8)
    k2 = plus(stand, ground=1, dz=-.15, roll=10, pitch=3, head=14, heady=-8, h2=18, h2y=-8, h3=16, cr=18, crr=-12, to=26, tor=-14, wl=-10, wr=-30, sac=-12, sacr=-10, fl=dict(x=.04, y=.02, z=.02, heel=10), fr=dict(x=.03, y=-.03), ml=dict(y=.01, z=.03, b=.3), mr=dict(y=-.03), hl=dict(x=-.02, y=.01), hr=dict(x=-.03, y=-.03))
    last = plus(k2, dz=-.20, dy=-.04, roll=24, pitch=4, yaw=-4, bendy=-7, head=20, heady=-14, headr=-12, h2=24, h2y=-10, h3=20, h3y=-10, cr=24, crr=-20, to=44, tor=-24, wl=-34, wr=-46, sac=-12, sacr=-20, fla=8,
                fl=dict(x=.02, y=-.03, z=-.02, heel=40, b=1), ml=dict(x=.01, y=-.04, z=-.02, heel=46, b=1), hl=dict(x=-.02, y=-.03, z=-.01, heel=44, b=1), fr=dict(x=.03, y=-.04), mr=dict(x=.01, y=-.05), hr=dict(x=-.03, y=-.04))
    def die(t): return keys([(0, hurt), (.2, k1), (.42, k2), (.7, plus(last, roll=27)), (1, last)], t)
    # sp1: it stands up as tall as its arms are long and all of them scream; sp2: it goes up in the air with the whole of its weight, and comes down
    def sp1(t):
        q = 1.0 if .30 < t < .80 else 0.0; sh = lambda k, ph: k * q * sn(5 * t, ph)
        up = plus(stand, dx=-.01, dz=.050, pitch=-9, bend=-9, head=-22, h2=-20, h2y=14, h3=-20, h3y=-14, cr=-18, to=-20, wl=52, wr=52, sac=-8, fla=20)
        return plus(keys([(0, stand), (.22, plus(stand, dz=-.055, pitch=4, bend=6, head=14, h2=12, h3=12, cr=14, to=18, wl=-30, wr=-30, sac=8)), (.40, up), (.72, plus(up, dz=.044, pitch=-7)), (.88, plus(stand, dz=-.03, head=8, h2=6, h3=6, wl=-8, wr=-8)), (1, stand)], t),
                    headr=sh(7, .1), h2r=sh(9, .4), h3r=sh(9, .8), crr=sh(8, .2), tor=sh(10, .6), roll=sh(1.2, .3), sacr=sh(7, .5), flar=sh(6, .9))
    air = {f: dict(z=.11, heel=24) for f in ("fl", "fr", "ml", "mr", "hl", "hr")}; wide = dict(fl=dict(x=.05, y=.03), fr=dict(x=.05, y=-.03), ml=dict(y=.035), mr=dict(y=-.035), hl=dict(x=-.03, y=.02), hr=dict(x=-.03, y=-.02))
    def sp2(t): return keys([(0, stand), (.24, plus(stand, dz=-.085, pitch=2, head=-8, h2=-6, h3=-6, wl=-20, wr=-20, sac=10)), (.42, plus(stand, dz=.120, pitch=-5, head=-12, h2=-14, h3=-14, cr=-12, to=-16, wl=48, wr=48, sac=-18, fla=-10, **air)),
                             (.56, plus(stand, dz=-.115, pitch=3, head=14, h2=16, h3=16, cr=18, to=26, wl=-36, wr=-36, sac=10, fla=34, **wide)), (.68, plus(stand, dz=-.080, pitch=1, head=-2, h2=-5, h3=-5, cr=-6, to=-8, wl=10, wr=10, sac=-6, fla=2, **wide)), (.84, plus(stand, dz=-.050, head=6, h2=4, h3=4)), (1, stand)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, sp1=sp1, sp2=sp2, rest=lambda t: {})
def surveyor():
    """it lopes: the weight falls from one long leg onto the other, hips, back, neck and head follow one after the other like a whip drawn slowly through water. The left hand swings free, the right one carries the thing with the three claws"""
    arm = dict(als=4, alu=-17, ale=-20, ali=6, alh=6, ars=10, aru=-12, are=-46, ari=8, arh=-16)                # left: hanging, a little bent; right: the thing at the hip, its claws forwards and down
    stand = dict(dz=-.026, dy=-.008, roll=-1.5, bend=5, bendy=-3, neck=9, head=-13, hl=dict(x=.028, yaw=7), hr=dict(x=-.030, y=-.006, yaw=-9), **arm)
    def idle(t):
        # the weight goes over to the other leg and comes back; the free hand plays; the head hangs over to one side and slowly rights itself
        return plus(stand, dz=-.026 - .006 * sn(t, .1), dy=-.008 - .010 * sn(t, .05), roll=-1.5 - 2.2 * sn(t, .05), yaw=2.5 * sn(t, .2), bend=5 + 2.4 * sn(t, .2), bendy=-3 - 4 * sn(t, .25), neck=9 + 3 * sn(t, .32), necky=4 * sn(t, .35), head=-13 - 3 * sn(t, .4), heady=7 * sn(t, .42), headr=8 * sn(t, .2),
                    als=4 + 4 * sn(t, .35), alu=-17 - 2 * sn(t, .1), ale=-24 + 9 * sn(t, .45), alh=8 + 18 * sn(t, .6), alt=14 * sn(2 * t, .1), ars=10 + 3 * sn(t, .3), are=-46 + 5 * sn(t, .42), arh=-16 - 5 * sn(t, .55))
    def listen(t):
        q = lambda y, r, n=0.0, **kw: plus(stand, bendy=-3 + y * .30, necky=y * .35, heady=y * .9, headr=r, neck=9 + n, **kw)
        return keys([(0, idle(0)), (.17, q(24, 14, -3, ale=-40, alh=20)), (.38, q(38, 30, 8, dz=-.034, als=-14, ale=-62, alh=-16, alt=10)), (.55, q(4, 36, 16, dz=-.045, bend=10, als=-24, ale=-76, alh=12)), (.75, q(-36, -24, 2, ars=-4, are=-60, yaw=-5)), (1, idle(0))], t)
    def step(t, duty, A, lift, lean, k, **kw):
        t = t * 2 % 1.0; s = lambda ph, n=1: sn(n * t, ph)                                                # k: how much everything swings
        o = dict(dz=-.050 + .017 * math.cos(4 * math.pi * (t - .05)), dx=.008 * s(.1, 2), dy=-.017 * s(.27), pitch=lean * .5 + 1.5 * s(.15, 2), roll=3.6 * k * s(.30), yaw=8.5 * k * s(.25),
                 bend=5 + lean * .6 + 3.0 * s(.20, 2), bendy=-15 * k * s(.21), twist=-3.5 * k * s(.24), neck=11 + 4.0 * s(.08, 2), necky=3.5 * k * s(.12), head=-16 - lean * .8 - 4.0 * s(.98, 2), heady=4.5 * k * s(.12), headr=-4.5 * k * s(.20), **arm)
        # the free arm: shoulder first, then the elbow, then the hand, each later than the one before; the other one carries weight and moves half as far
        o["als"] = 7 - 25 * k * s(.25); o["alu"] = -15 + 3 * s(.1, 2); o["ale"] = -24 - 17 * k * s(.14); o["ali"] = 6 + 5 * k * s(.2); o["alh"] = 8 + 20 * k * s(.02); o["alt"] = 8 * k * s(.1)
        o["ars"] = 9 + 12 * k * s(.22); o["aru"] = -12 + 2 * s(.6, 2); o["are"] = -46 + 8 * k * s(.12); o["arh"] = -15 - 7 * k * s(.03); o.update(kw)
        for f, ph in (("hl", 0), ("hr", .5)): o[f] = gait(ph + t, duty, A, lift, heel=46, hang=36, mid=.012)
        return o
    def walk(t): return step(t, .56, .162, .080, 3.0, 1.0)
    def run(t):
        o = step(t, .42, .200, .140, 15.0, 1.25); u = t * 2 % 1.0
        return plus(o, dz=-.058 + .026 * math.cos(4 * math.pi * (u - .12)), als=34 - 20 * sn(u, .25), ale=-20 - 12 * sn(u, .12), alu=-4, ars=-22 + 9 * sn(u, .22), are=-36 + 6 * sn(u, .1), arh=-16)
    # the shot: it folds up like a heron, the thing drawn back beside the head; the long arm goes out, the head lies down along it; the kick runs through the whole body to the other hand
    wind = plus(stand, dx=-.045, dz=-.060, pitch=-2, roll=3, yaw=-20, bend=7, bendy=-20, neck=4, head=-6, heady=28, headr=10, ars=26, aru=8, are=-118, ari=-4, arh=10, als=-44, alu=-14, ale=-30, alh=-20, hl=dict(x=.035), hr=dict(x=-.055, yaw=-24))
    aim = plus(stand, dx=.035, dz=-.052, pitch=3, yaw=14, bend=7, bendy=16, neck=12, necky=-8, head=-10, heady=-16, headr=-16, ars=-63, aru=4, are=-25, ari=-19, arh=-9, als=34, alu=6, ale=-46, alh=24, hl=dict(x=.085), hr=dict(x=-.060, yaw=-22, heel=14))
    shot = plus(aim, dx=.006, dz=-.040, pitch=-3, bend=-5, bendy=8, neck=2, head=-16, headr=-8, ars=-70, aru=-1, are=-18, ari=-14, arh=-10, als=48, ale=-64, alh=-10)
    back = plus(aim, dx=.024, dz=-.058, bend=9, neck=14, head=-12, headr=-22, ars=-58, aru=4, are=-30, ari=-19, arh=-4, als=22, ale=-34, alh=34)
    away = plus(stand, dx=.016, dz=-.034, yaw=4, bendy=2, heady=-8, headr=-6, ars=-11, aru=-18, are=-42, ari=-4, arh=-10, als=12, ale=-30, alh=14, hl=dict(x=.060), hr=dict(x=-.040))
    def attack(t): return keys([(0, stand), (.24, wind), (.45, aim), (.56, shot), (.70, back), (.86, away), (1, stand)], t)
    hurt = plus(stand, dx=-.050, dz=-.045, pitch=-8, roll=6, yaw=10, bend=-13, bendy=-18, neck=-12, head=-8, heady=-26, headr=-22, als=-52, alu=26, ale=-64, alh=-24, ars=-20, aru=18, are=-58, arh=12, hl=dict(x=.045), hr=dict(x=-.080, yaw=-18, heel=12))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # the knees fold, it sits back on its heels, and then the long body goes over backwards; the hand does not let go
    k1 = plus(stand, ground=1, dz=-.17, dx=-.02, pitch=6, roll=5, bend=14, bendy=8, neck=16, head=12, headr=14, als=-6, alu=0, ale=-30, alh=20, ars=-10, aru=0, are=-30, arh=6, hl=dict(x=.03, heel=20), hr=dict(x=-.02, heel=34))
    k2 = plus(stand, ground=1, dz=-.30, dx=-.07, pitch=-24, bend=-6, bendy=10, neck=-14, head=-12, heady=14, als=30, alu=18, ale=-26, ars=26, aru=24, are=-24, hl=dict(x=.03, y=.03, heel=12), hr=dict(x=-.01, y=-.03, heel=30))
    last = dict(ground=1, dx=.10, pitch=-88, yaw=6, roll=4, bend=-3, bendy=8, neck=-10, head=4, heady=30, headr=14, als=30, alu=34, ale=-20, ali=10, alh=-14, ars=47, aru=45, are=19, ari=49, arh=31, art=6, hl=dict(x=.06, y=.05, z=.11, heel=24, b=1), hr=dict(x=.02, y=-.045, z=.02, heel=30, b=1))
    def die(t): return keys([(0, hurt), (.2, k1), (.4, k2), (.62, plus(last, pitch=-76, heady=10, alu=20)), (.8, plus(last, pitch=-85)), (1, last)], t)
    # sp1: it holds the thing upright before its face, the other hand opens over it, and everything holds its breath; sp2: the long arm straight up, and then it drops like a plumb line
    def sp1(t):
        q = 1.0 if .35 < t < .80 else 0.0; up = plus(stand, dz=.004, pitch=-2, bend=-7, neck=-6, head=-12, als=-72, alu=18, ale=-44, ali=14, alh=-40, ars=-52, aru=-18, are=-92, ari=14, arh=-24, hl=dict(x=.020, heel=16), hr=dict(x=-.022, heel=16))
        return plus(keys([(0, stand), (.20, plus(stand, dz=-.070, pitch=3, bend=12, neck=16, head=10, als=-20, ale=-84, alu=-24, ars=8, are=-84, aru=-18)), (.42, up), (.74, plus(up, neck=2, head=-8, alh=-20, arh=-14, dz=-.006)), (1, stand)], t), headr=9 * q * sn(3 * t), alt=16 * q * sn(3 * t, .2), alh=8 * q * sn(5 * t), bendy=4 * q * sn(2 * t, .2))
    def sp2(t): return keys([(0, stand), (.24, plus(stand, dz=-.010, roll=-4, bend=-7, bendy=-10, neck=-8, head=-16, heady=-10, ars=-146, aru=4, are=-20, ari=0, arh=-14, als=-10, ale=-60, alh=-20, hr=dict(x=-.03))), (.40, plus(stand, dz=.006, roll=-5, bend=-10, bendy=-12, neck=-12, head=-18, heady=-10, headr=10, ars=-164, aru=6, are=-10, ari=0, arh=-16, als=6, ale=-70, alh=10, hr=dict(x=-.03, heel=14))),
                             (.54, plus(stand, dx=.045, dz=-.075, pitch=6, yaw=10, bend=18, bendy=14, neck=12, head=-14, headr=-12, ars=-71, aru=1, are=-23, ari=-15, arh=-7, als=36, alu=4, ale=-40, alh=26, hl=dict(x=.095), hr=dict(x=-.065, heel=24))),
                             (.72, plus(stand, dx=.034, dz=-.060, pitch=4, yaw=8, bend=14, bendy=10, neck=12, head=-16, headr=-16, ars=-69, aru=-7, are=-24, ari=-12, arh=-18, als=26, alu=0, ale=-52, alh=6, hl=dict(x=.090), hr=dict(x=-.062, heel=20))), (1, stand)], t)
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, sp1=sp1, sp2=sp2, rest=lambda t: {})
def mother():
    """half a ton on two legs like gateposts: the whole of her goes over each foot, and what hangs on her (belly, apron, hoses) arrives a moment later"""
    stand = dict(dz=-.008, alu=-8, aru=-8, ale=-8, are=-8, apf=-4, apb=4, hl=dict(x=.012, yaw=7), hr=dict(x=-.012, yaw=-7))
    def idle(t): return plus(stand, dz=-.008 - .005 * sn(t), dy=.007 * sn(t, .2), bend=1.4 * sn(t, .1), twist=1.2 * sn(t, .2), bel=-2.2 * sn(t, .0), head=4 * sn(t, .25), heady=7 * sn(t, .4), headr=4 * sn(t, .1), alu=-8 + 4 * sn(t, .15), aru=-8 + 4 * sn(t, .25), alh=12 * sn(t, .3), arh=12 * sn(t, .6), ale=-8 + 5 * sn(t, .35), are=-8 + 5 * sn(t, .5),
                          ho=3 * sn(t, .4), hp=3 * sn(t, .5), hor=3 * sn(t, .3), hpr=3 * sn(t, .35), apfr=2 * sn(t, .35), apbr=2 * sn(t, .4))
    def listen(t):
        q = lambda y, r, **kw: plus(stand, bendy=y * .5, heady=y, headr=r, **kw)
        return keys([(0, idle(0)), (.17, q(18, 6, head=-8, alf=20, hor=6)), (.38, q(24, 12, head=-12, alf=30, alh=-20, hor=-3)), (.55, q(-6, -4, head=6, arf=10, hor=-6)), (.75, q(-24, -12, head=-10, arf=30, arh=-20, hor=4)), (1, idle(0))], t)
    def step(t, duty, A, lift, k, **kw):
        t = t * 2 % 1.0; c2 = lambda ph: math.cos(4 * math.pi * (t + ph))
        o = dict(dz=-.020 + .012 * c2(0), dy=-.036 * sn(t, .30), roll=5.0 * k * sn(t, .30), yaw=6 * sn(t, .25), twist=-5.5 * k * sn(t, .16), bendy=-6 * sn(t, .20), pitch=2 + 1.2 * sn(2 * t, .1), bend=3 + 2 * sn(2 * t, .9), head=-4 + 6 * sn(2 * t, .9), headr=-4 * sn(t, .22), heady=3 * sn(t, .1), alh=12 * sn(2 * t, .1), arh=12 * sn(2 * t, .6), ale=-10 + 5 * sn(2 * t, .2), are=-10 + 5 * sn(2 * t, .7),
                 bel=-4.5 * k * c2(-.07), belr=-6 * k * sn(t, .18), bely=-3 * k * sn(t, .15), apf=-15 + 6 * k * c2(-.10), apfr=7 * k * sn(t, .15), apb=14 - 6 * k * c2(-.08), apbr=7 * k * sn(t, .15), ho=9 * k * sn(2 * t, .15), hor=8 * k * sn(t, .12), hp=11 * k * sn(2 * t, .08), hpr=10 * k * sn(t, .08))
        o["alf"] = -6 - 20 * sn(t, .22); o["arf"] = -6 + 20 * sn(t, .22); o["alu"] = -6 + 7 * k * sn(2 * t, .2); o["aru"] = -6 + 7 * k * sn(2 * t, .7); o.update(kw)
        for f, ph in (("hl", 0), ("hr", .5)): o[f] = dict(gait(ph + t, duty, A, lift, heel=16, hang=8), yaw=6 if f == "hl" else -6)
        return o
    def walk(t): return step(t, .60, .085, .048, 1.0)
    def run(t): return step(t, .54, .105, .062, 1.25, pitch=8, alf=22 - 14 * sn(2 * t, .22), arf=22 + 14 * sn(2 * t, .22), ale=-30, are=-30)
    # both arms go up, she leans back, and then all of her comes forward at once
    wind = plus(stand, dx=-.035, dz=-.022, pitch=-6, bend=-9, head=-14, alu=34, aru=34, ale=-24, are=-24, alf=-6, arf=-6, bel=5, apf=-10, apb=2, ho=12, hp=12, hl=dict(x=.0, yaw=8), hr=dict(x=-.05, yaw=-8))
    jump = plus(stand, dx=.02, dz=-.004, pitch=-4, bend=-8, head=-20, alu=44, aru=44, ale=-34, are=-34, alf=30, arf=30, alh=-30, arh=-30, bel=-6, apf=-20, apb=8, ho=-8, hp=-4, hl=dict(x=.075, z=.035, yaw=8, heel=-10), hr=dict(x=-.035, yaw=-8))
    slam = plus(stand, dx=.085, dz=-.045, pitch=11, bend=14, head=10, alu=-18, aru=-18, alf=58, arf=58, ale=6, are=6, alh=26, arh=26, bel=8, belr=3, apf=-30, apb=26, ho=-26, hp=-24, hl=dict(x=.10, yaw=8), hr=dict(x=-.01, yaw=-8, heel=18))
    jel = plus(slam, dx=.075, dz=-.036, pitch=9, bend=10, head=2, alf=46, arf=46, bel=-6, belr=-2, apf=-16, apb=12, ho=10, hp=12)
    away = plus(stand, dx=.040, dz=-.024, pitch=3, bend=4, head=-4, alf=18, arf=18, bel=3, apf=-14, apb=10, ho=-5, hp=-5, hl=dict(x=.085, yaw=8), hr=dict(x=.0, yaw=-8))
    def attack(t): return keys([(0, stand), (.22, wind), (.44, jump), (.56, slam), (.68, jel), (.86, away), (1, stand)], t)
    hurt = plus(stand, dx=-.035, dz=-.020, pitch=-5, roll=5, bendy=-12, twist=7, head=-12, heady=-22, headr=-10, alu=24, aru=10, alf=24, ale=-16, arh=-26, bel=-7, belr=6, apf=-16, apb=-2, ho=16, hp=16, hor=-10, hpr=-10, hl=dict(x=.02, yaw=8), hr=dict(x=-.065, yaw=-8))
    def hit(t): return keys([(0, stand), (.35, hurt), (1, stand)], t)
    # her legs will not have it any longer: she sits down, rocks, and rolls over on her back with the feet in the air
    k1 = plus(stand, ground=1, dz=-.09, pitch=5, roll=-7, bend=8, head=14, alu=18, aru=-10, alf=10, bel=6, apf=-20, apb=14, hl=dict(x=.02), hr=dict(x=.02, y=-.02))
    k2 = plus(stand, ground=1, dz=-.16, dx=-.05, pitch=-22, roll=3, bend=-6, head=-10, alu=32, aru=28, ale=-20, are=-20, alf=20, arf=16, bel=-7, apf=-20, apb=6, hl=dict(x=.10, z=.06, heel=-16, b=.5), hr=dict(x=.09, z=.05, heel=-16, b=.5))
    last = dict(ground=1, dx=.10, pitch=-90, yaw=5, roll=7, bend=-6, bendy=6, head=4, heady=24, headr=14, alu=26, aru=38, alf=-20, arf=-26, ale=-10, are=-14, alh=-30, arh=-26, bel=-4, belr=5, apf=12, apb=0, ho=-14, hp=-6, hl=dict(x=.04, y=.03, z=.02, heel=14, b=1), hr=dict(x=.0, y=-.04, z=-.01, heel=20, b=1))
    def die(t): return keys([(0, hurt), (.2, k1), (.42, k2), (.64, plus(last, pitch=-97, roll=3, bel=8)), (.82, plus(last, pitch=-86, roll=6, bel=-8)), (1, last)], t)
    # sp1: one foot comes up as high as it will go, and she puts it down; sp2: she leans back, calls, and brings up what she has in her
    s1 = plus(stand, dy=.045, dz=-.014, roll=-9, bendy=8, bend=-5, head=-8, headr=8, alu=30, aru=40, ale=-22, are=-22, bel=-5, belr=7, apf=-46, apfr=10, apb=6, ho=8, hp=8, hor=-8, hpr=-8, hl=dict(x=.010, yaw=7), hr=dict(x=.060, z=.150, heel=-6, yaw=-9))
    s2 = plus(stand, dx=.02, dy=-.030, dz=-.055, roll=7, bend=13, bendy=-6, head=14, headr=-6, alu=-4, aru=-12, alf=14, arf=10, ale=-4, are=-4, bel=9, belr=-8, apf=-8, apfr=-8, apb=24, ho=-26, hp=-28, hor=10, hpr=10, hl=dict(x=-.005, yaw=7), hr=dict(x=.070, yaw=-9))
    def sp1(t): return keys([(0, stand), (.20, plus(stand, dy=.035, dz=-.022, roll=-5, hr=dict(x=-.01, z=.03, heel=10, yaw=-7), head=4)), (.42, s1), (.54, s2), (.66, plus(s2, dz=-.040, roll=4, bend=8, head=2, bel=-8, belr=6, apf=-18, apb=6, ho=12, hp=14)), (.84, plus(stand, dy=-.01, dz=-.022, bel=4, belr=-3, hr=dict(x=.045, yaw=-8), ho=-5, hp=-5)), (1, stand)], t)
    lean = plus(stand, dx=-.045, dz=-.018, pitch=-7, bend=-13, head=-26, alu=46, aru=46, ale=-30, are=-30, alf=-14, arf=-14, alh=-26, arh=-26, bel=7, apf=-8, apb=0, ho=16, hp=14, hl=dict(x=.03, yaw=9), hr=dict(x=-.04, yaw=-9))
    def sp2(t):
        q = 1.0 if .22 < t < .50 else 0.0; o = keys([(0, stand), (.26, lean), (.48, plus(lean, head=-30, bel=11, bend=-15)), (.60, plus(stand, dx=.065, dz=-.042, pitch=10, bend=17, head=22, alu=16, aru=16, alf=-16, arf=-16, ale=-24, are=-24, bel=-10, apf=-28, apb=20, ho=-24, hp=-24, hl=dict(x=.07, yaw=9), hr=dict(x=-.03, yaw=-9, heel=14))),
                                                      (.74, plus(stand, dx=.055, dz=-.036, pitch=9, bend=14, head=14, alu=10, aru=10, alf=-8, arf=-8, ale=-20, are=-20, bel=5, apf=-18, apb=12, ho=6, hp=6, hl=dict(x=.07, yaw=9), hr=dict(x=-.03, yaw=-9, heel=10))), (1, stand)], t)
        return plus(o, belr=6 * q * sn(5 * t), headr=5 * q * sn(4 * t, .3))
    return dict(idle=idle, listen=listen, walk=walk, run=run, attack=attack, hit=hit, die=die, sp1=sp1, sp2=sp2, rest=lambda t: {})
def snapper():
    """rooted: it leans, looks about without eyes, closes its mouth on nothing, and then goes the whole length of its stalk at once"""
    L = lambda t, n=3.0, up=0.0, ph=.13: {"l" + k: up + n * sn(t, ph * i) for i, k in enumerate(LEAVES)}
    def idle(t): return dict(s1=2.0 * sn(t), s1r=2.5 * sn(t, .25), s2=-2.5 * sn(t, .08), s2r=-3.0 * sn(t, .33), s3=3.0 * sn(t, .16), s3r=3.0 * sn(t, .4), head=2 + 4.0 * sn(t, .24), heady=5 * sn(t, .5), headr=4 * sn(t, .1), jaw=-9 - 6.0 * sn(2 * t, .1), lid=4 + 3.0 * sn(2 * t, .18), b1=6 * sn(t, .2), b1r=7 * sn(t, .45), b2=-6 * sn(t, .1), b2r=7 * sn(t, .7), **L(t))
    def listen(t):
        # it turns to one side and then to the other, and swallows
        q = lambda y, r, jaw, lid, **kw: dict(dict(s1y=y * .2, s2y=y * .3, s3y=y * .3, heady=y * .5, headr=r, jaw=jaw, lid=lid, s1r=-y * .10, s2r=-y * .12, s1=3, s2=-4, head=6), **dict(L(t, 4.0), **kw))
        return keys([(0, idle(0)), (.15, q(34, 10, -4, 0)), (.30, q(46, 18, 0, -4, s3=-10, head=-4)), (.42, q(30, 6, -25, 18, s3=6, head=14)), (.55, q(-4, -4, -27, 19, s3=-8, head=2)), (.70, q(-40, -14, -6, 2)), (.84, q(-44, -18, 1, -5, s3=-8, head=-6)), (1, idle(0))], t)
    def still(t): return idle(0)
    wind = dict(s1=-26, s2=-24, s3=10, head=14, heady=-6, headr=-8, jaw=10, lid=-10, b1=16, b2=18, **L(0, 0, 15))
    fly = dict(s1=34, s2=26, s3=6, head=-26, jaw=12, lid=-14, b1=-24, b2=-26, **L(0, 0, -8))
    bite = dict(s1=54, s2=34, s3=10, head=-32, headr=14, jaw=-27, lid=20, b1=-30, b2=-30, **L(0, 0, -14))
    shake = dict(s1=46, s1r=8, s2=30, s2r=12, s3=6, s3r=10, head=-26, heady=-12, headr=-30, jaw=-27, lid=20, b1=-8, b2=-10, **L(0, 0, 4))
    drag = dict(s1=12, s1r=-5, s2=6, s2r=-8, s3=-8, head=4, heady=10, headr=18, jaw=-25, lid=18, b1=10, b2=10, **L(0, 0, 8))
    def attack(t): return keys([(0, idle(0)), (.24, wind), (.40, fly), (.52, bite), (.66, shake), (.84, drag), (1, idle(0))], t)
    hurt = dict(s1=-18, s1r=14, s2=-22, s2r=16, s3=-14, s3r=10, head=-14, heady=-20, headr=24, jaw=8, lid=-12, b1=22, b1r=-14, b2=20, b2r=-16, **L(0, 0, 20))
    def hit(t): return keys([(0, idle(0)), (.35, hurt), (1, idle(0))], t)
    # it rears, the stalk gives way in the middle, and the head comes down beside the roots with its mouth open
    k1 = dict(s1=-22, s1r=-12, s2=-26, s2r=-10, s3=-18, head=-22, headr=-20, jaw=14, lid=-16, b1=18, b2=18, **L(0, 0, 30))
    k2 = dict(s1=34, s1r=18, s2=46, s2r=12, s3=20, head=6, headr=20, jaw=2, lid=-4, b1=-20, b2=-20, **L(0, 0, 4))
    last = dict(s1=66, s1r=24, s2=58, s2r=12, s3=16, s3r=6, head=-20, heady=16, headr=34, jaw=3, lid=-3, b1=-34, b1r=20, b2=-40, b2r=-16, la=-14, lb=-6, lc=-6, ld=-8, le=-14, lf=-30, lg=-10)
    def die(t): return keys([(0, hurt), (.22, k1), (.45, k2), (.62, plus(last, s1=4, s2=2, head=-6, jaw=6)), (.76, plus(last, s1=-5, s2=-3, jaw=-8)), (1, last)], t)
    return dict(idle=idle, listen=listen, walk=still, run=still, attack=attack, hit=hit, die=die, rest=lambda t: {})
def stride(kind):
    """how far the animal gets in one round of its legs, walking and running, in units of the model: what a foot on the ground says. The game lets the legs keep time with that."""
    out = []
    for c in ("walk", "run"):
        f = MOVES[kind][c]; d = []
        for i in range(200):
            a, b = f(i / 400), f(i / 400 + .0025)
            for n in FEET:
                p, q = a.get(n, {}), b.get(n, {})
                if p.get("z", 0) == 0 and q.get("z", 0) == 0 and p.get("x", 0) > q.get("x", 0): d.append((p["x"] - q["x"]) / .0025 * .5)
        d.sort(); out.append(d[len(d) // 2] if d else 0)
    return out
MOVES = {"lurker": lurker(), "hound": hound(), "rat": rat(), "brass": brass(), "tusker": tusker(), "bear": bear(), "beetle": beetle(), "foreman": foreman(), "croc": croc(), "croc_w": croc_w(), "choir": choir(), "surveyor": surveyor(), "mother": mother(), "snapper": snapper()}
