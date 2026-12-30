"""The Fallen Star (Silent District, hidden): a trench of fused earth, what lies at the end of it, and who comes to look at 03:00.
Run: python tools/maps/fallen_star.py      -> data/maps/fallen_star.json
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from maplib import Map
from kladivo_works import say, txt

GLOW = dict(color="#9fffd0", r=7, e=.8, flicker=.05, z=1.2, always=True)


def build():
    m = Map("fallen_star", "The Fallen Star", 40, 34, floor="ash", region="silent_district", music="dungeon_deep", amb="wind", weather=["clear", "fog"],
            first_enter=[txt("The Fallen Star", "No bird has crossed this hollow in your lifetime, and the wind goes round it.\n\nA trench runs across the ash, straight as a ruled line, and the earth along it has been fused to something like black glass. It was not dug. Something came in low, a long time ago, and stopped.\n\nAt the far end the trench ends in a shape that is not a rock and not a machine.")])
    m.patches("rock", 10, 1.5, 3.5)
    m.patches("gravel", 8, 1.5, 3)
    # the trench: fused earth from the south-east up to the thing
    m.road([(33, 29), (27, 23), (20, 16), (13, 9)], "rock", width=3)
    m.road([(33, 29), (27, 23), (20, 16), (13, 9)], "concrete_cracked", width=1)
    m.blob(11, 7, 3.5, "concrete_cracked", rough=.15)
    # ---- the thing at the end of the trench
    m.prop("crater", 9, 5, name="The end of the trench", solid=False, flat=True)
    m.prop("rock_large", 10, 6, id="fs_thing", name="The thing in the trench", light=dict(GLOW),
           text="It is the size of a wardrobe and has three legs, folded. The surface is neither metal nor stone and takes no scratch from your knife.\n\nThere is no door, no seam, no writing. But the ash has never settled on it, and when you lay your palm flat against it you feel, very faintly and a long way down, something keeping count.")
    m.light(12, 8, **GLOW)
    # ---- the Surveyor (stands here from 03:00 to 04:00 only)
    m.actor("boss_surveyor", 14, 10, id="fs_surveyor", face=2)
    m.prop("tank_trap", 15, 9, id="fs_tripod", name="Three marks", solid=False, flat=True,
           text="Three small round dents in the fused earth, a pace apart, as the feet of a tripod would leave. They are worn smooth. Whatever stands here has stood here on a great many nights.")
    # ---- a place to wait, and somebody who waited
    m.prop("campfire", 24, 12, id="fs_vigil", name="Cold fire ring", unlit=True, desc="Somebody kept watch here, night after night. The stones face the end of the trench.",
           use=[say("You sit down by the dead fire with your back to a stone, and watch the end of the trench, and wait for the dead hour."), "wait_until(3)"])
    m.prop("tent", 26, 10, name="Prospector's tent", desc="Canvas gone to lace. Inside, a bedroll and a tin plate, set out tidily.")
    m.container("footlocker", 27, 12, items=[["val_watch", 1], ["water_clean", 1], ["junk_tape", 1], ["coin", 14]], name="Prospector's box")
    m.prop("grave_marker", 23, 9, name="A notebook, under a stone", use=["lore('bs_surveyor')", "xp(40)"],
           text="Night 1. Nothing.\nNight 4. Nothing. The wind goes round.\nNight 9. 03:00 exactly. Tall. Did not see it arrive. It writes something down and at 04:00 it is not there.\nNight 10. Same.\nNight 23. I asked it what it counts. It told me in my own voice. I will not write down what it said.\nNight 24. It wants a paper off me that I do not have yet.\n\nThe rest of the pages are strokes, in fives.")
    m.prop("bone_pile", 25, 13, name="The prospector", desc="He is sitting against the stone, facing the trench. He died waiting, and not, by the look of it, unhappily.")
    # ---- dressing
    m.prop("sign_radiation", 31, 30, name="Old warning sign", desc="The paint has gone. Somebody has scratched a single stroke into the metal, and under it, later, four more.")
    m.scatter(["rock_small", "rock_large"], 14, floors=["ash", "gravel", "rock"])
    m.scatter(["grass_tuft"], 6, floors=["ash", "gravel"])
    m.exit(28, 33, 10, 1, to="world")
    m.spawn("default", 33, 31); m.spawn("from_world", 33, 31)
    m.trigger("fs_hush", 22, 14, 8, 8, [say("It is very quiet. You notice that you have been walking in step with something, and stop, and it stops.", "quest")])
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("fallen_star", "OK" if build() else "HAS PROBLEMS")
