"""The Bonefield: camp of a Brute clan among bleached cattle bones and a wrecked convoy. Run: python tools/maps/bonefield.py
Team `bonefield` (wary, not hostile on sight); the champion Drum stands on his own team `bf_duel` so a duel angers nobody else.
Flags, quests, dialogues: prefix bf_ (data/dialogues/camps.json, data/quests/camps.json)."""
import sys, os, json, glob
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maplib import Map, ROOT

m = Map("bonefield", "The Bonefield", 60, 56, floor="ash", music="wasteland", amb="wind", region="iron_basin",
        weather=["overcast", "ash", "ash", "fog", "clear"], spawn_face=6,
        first_enter=["show_text('The Bonefield', 'A herd died here, all at once, a long time ago. Thousands of cattle, bleached white, lie where the ash fell on them, and the old road runs through the middle with a convoy still parked on it.\\n\\nSomebody has been tidying. The skulls are stacked. The long bones stand in rows. Between them burn fires too big for people your size.')",
                     "discover('bonefield')"])
R = m.rng
TEAM = "bonefield"
def ready(prop): return os.path.exists(os.path.join(ROOT, "assets/props/%s.png.import" % prop))
T_CAR = ready("t_car") and ready("t_car_r")
if not T_CAR: print("  note: t_car is not imported yet, using car_wreck (re-run this script after the import)")
def car(x, y, r=0, **kw):
    kw.setdefault("name", "Wreck")
    return m.prop("t_car" if T_CAR else "car_wreck", x, y, r, **kw)
ACTORS = {}
for f in glob.glob(os.path.join(ROOT, "data/actors/*.json")):
    try: ACTORS.update(json.load(open(f)))
    except Exception as e: print("  note: cannot read", f, e)
HIDE = "#b89474"                                         # hide shelters: the tent model, tanned
def shelter(x, y, r=0, **kw):
    kw.setdefault("name", "Hide shelter"); kw.setdefault("desc", "Cattle hide stretched over ribs taller than you. It smells of smoke and tallow.")
    return m.prop("tent", x, y, r, tint=HIDE, **kw)
def big_fire(x, y, **kw):
    """A Brute fire: three hearths pushed together, one big light."""
    for dx, dy in ((1, 0), (0, 1)): m.prop("campfire", x + dx, y + dy, unlit=True, name="Bone fire")
    return m.prop("campfire", x, y, light=dict(color="#ff8a3a", r=10, e=1.35, flicker=.4, z=.6, always=True), name="Bone fire", desc="They burn bone and fat. It gives a white, greasy flame.", **kw)
def totem(x, y):
    m.prop("tree_dead", x, y, name="Bone tree", desc="A dead tree hung with skulls on wire. Each skull has a mark scratched between the eyes. None of the marks repeat.", see_through=True)
def skull_post(x, y, r=0):
    m.prop("grave_marker", x, y, r, name="Skull post", desc="A cattle skull on a pole, facing outward. A warning, or a welcome. With Brutes it is hard to tell.")
def bones(x, y):
    if m.free(x, y): m.prop("bone_pile", x, y, name="Bones")

# ---------------------------------------------------------------- ground
m.patches("sand", 24, 2, 5)
m.patches("dirt", 18, 2, 5)
m.patches("grass_dry", 14, 1.5, 3)
m.patches("rock", 8, 1.5, 3)
m.road([(30, 55), (30, 41), (39, 31), (48, 20), (59, 14)], "asphalt", 3)      # the old road
m.patches("rubble", 10, 1, 2, only=["asphalt"])
m.blob(26, 27, 5, "sand", .15)                                               # the ring
m.blob(26, 14, 5, "dirt", .2)                                                # before the throne
# ---------------------------------------------------------------- the way in (south) and the sentries
skull_post(27, 46); skull_post(33, 46, 1); big_fire(34, 44)
totem(24, 48); totem(36, 49)
m.actor("brute_warrior", 28, 44, id="bf_lugg", name="Lugg", team=TEAM, face=2, dialogue="bf_sentry")
m.actor("brute_runt", 32, 44, id="bf_sentry2", team=TEAM, face=2, dialogue="bf_sentry")
m.trigger("bf_stop", 26, 47, 9, 2, ["dialogue('bf_sentry')"], **{"if": "not flag('bf_guest') and not flag('bf_hostile')"})
m.actor("brute_hurler", 22, 41, id="bf_hurler1", team=TEAM, wander=1); m.actor("brute_hurler", 37, 40, id="bf_hurler2", team=TEAM, wander=1)
m.prop("rock_large", 20, 42); m.prop("rock_large", 38, 42); m.prop("rock_small", 23, 43, name="Throwing stones", desc="Sorted by weight. Somebody takes pride in this.")
# ---------------------------------------------------------------- the wrecked convoy on the road
m.prop("truck_wreck_r", 31, 35, name="Convoy truck", desc="Army green under the rust. The cab doors were torn off from outside.")
m.prop("cargo_container", 35, 32, name="Convoy container", desc="KESTREL 21. The Brutes use it as a larder. You do not look closely at what hangs inside.")
m.prop("truck_wreck", 40, 27, name="Convoy truck", desc="The load bed is full of cattle skulls, stacked like cannonballs.")
car(44, 23, 0, name="Escort car", desc="Four bullet holes in the door, from the inside out.")
m.prop("truck_wreck", 50, 17, name="Convoy truck", desc="The last one in the line. It almost made it out.")
m.container("footlocker", 33, 34, loot="bf_convoy", lock=40, name="Convoy lockbox", desc="Bolted under the truck bed, still padlocked. Brute fingers are too thick for the lock.")
m.container("crate_large", 43, 29, loot="bf_convoy", name="Convoy crate")
m.container("crate", 39, 34, items=[["canned_food", [1, 3]], ["water_clean", [1, 2]]], loot="junk", name="Convoy crate")
m.actor("bf_picker", 41, 30, id="bf_picker", team=TEAM, face=3, dialogue="bf_picker")
m.prop("crate", 42, 31, name="Picker's goods"); m.prop("sack_pile", 40, 31)
# ---------------------------------------------------------------- the ring and the great fire
big_fire(26, 21)
for a in range(0, 16):
    import math
    x = int(round(26 + 5.4 * math.cos(a * math.pi / 8))); y = int(round(27 + 5.4 * math.sin(a * math.pi / 8)))
    if a % 4 == 0: continue                                                   # four ways into the ring
    if a % 2: bones(x, y)
    elif m.free(x, y): m.prop("rock_small", x, y, name="Ring stone")
m.actor("bf_drum", 26, 27, id="bf_drum", team="bf_duel", face=2, dialogue="bf_drum",
        on_death=["set_flag('bf_duel_won')", "set_flag('bf_respect')", "say('Drum falls. Around the ring the Brutes hit the ground with their fists, once, all together.', 'quest')", "xp(120)"])
# ---------------------------------------------------------------- the throne of car parts (north)
m.prop("car_wreck", 24, 10, name="The throne", desc="A bench seat bolted onto an engine block, with two car doors welded on like wings. The chrome is polished. It is the only clean metal for a day in any direction.")
m.prop("scrap_pile", 22, 11); m.prop("scrap_pile", 28, 11, 1); m.prop("tank_trap", 23, 12); m.prop("tank_trap", 28, 13)
skull_post(22, 14); skull_post(30, 14, 1); big_fire(21, 16); big_fire(31, 16)
totem(20, 9); totem(32, 9)
m.actor("brute_chief", 26, 13, id="bf_hask", name="Hask Bonecounter", team=TEAM, face=2, dialogue="bf_hask", on_death=["set_flag('bf_hask_dead')", "quest_advance('bf_q_count', 90)"])
m.actor("brute_warrior", 30, 12, id="bf_guard", name="Hoard guard", team=TEAM, face=2)
m.container("crate_large", 32, 11, loot="bf_hoard", name="The hoard", desc="What the clan took off the road and did not eat.", use=["set_flag('bf_thief')", "say('You lift the lid. Somewhere behind you, somebody very large stops chewing.', 'bad')"])
m.container("crate", 33, 12, loot="bf_hoard", name="The hoard", use=["set_flag('bf_thief')"])
m.trigger("bf_hoard_warn", 31, 10, 5, 5, ["say('The hoard guard taps the crate with his club, then taps your chest, gently. The meaning is clear.', 'bad')"], stop=False,
          **{"if": "not flag('bf_hostile')"})
m.trigger("bf_hoard_theft", 27, 8, 12, 11, ["say('HOARD-THIEF! The word goes round the fires faster than you can run.', 'bad')", "set_flag('bf_hostile')", "start_combat('bonefield')"],
          once=False, **{"if": "flag('bf_thief') and not flag('bf_hostile') and not check('stealth', 50)"})
# ---------------------------------------------------------------- shelters
shelter(13, 17); shelter(10, 23, 1); shelter(12, 29); shelter(38, 12, 1); shelter(43, 15); shelter(17, 34, 1)
big_fire(15, 26); big_fire(41, 18)
m.actor("brute_runt", 16, 28, id="bf_runt", team=TEAM, wander=3)
m.actor("brute_warrior", 40, 16, id="bf_warrior", team=TEAM, wander=2)
m.prop("cooking_pot", 14, 25, name="Clan pot", desc="Big enough to bathe in. The stew is mostly marrow.", use=["say('A runt hands you a ladle the size of a spade. It is the best stew you have had in a year. You decide not to ask.')", "feed(40)", "heal(4)", "sfx('eat')"])
m.prop("sack_pile", 12, 20); m.prop("barrel", 45, 14)
# shaman
shelter(14, 36, 0, name="Ash-Mother's shelter", desc="Hung with wire, bottle glass and the little bones of birds. It rattles when nobody is near it.")
m.prop("barrel_toxic", 13, 39, name="Glow barrel", desc="She feeds the fire from it, a spoon at a time."); m.prop("mushroom_glow", 16, 39); m.prop("mushroom_glow", 12, 37)
m.container("sack_pile", 17, 37, loot="bf_shaman", name="Herb sacks")
m.actor("brute_shaman", 15, 39, id="bf_vey", name="Ash-Mother Vey", team=TEAM, face=3, dialogue="bf_vey")
# ---------------------------------------------------------------- the pen
for x in range(44, 51):
    m.prop("fence_wood", x, 34);
    if x not in (47,): m.prop("fence_wood", x, 39)
for y in range(35, 39):
    m.prop("fence_wood", 44, y, 1); m.prop("fence_wood", 50, y, 1)
m.prop("water_puddle", 46, 36); m.prop("sack_pile", 49, 35, name="Fodder")
if "tusker" in ACTORS:
    m.actor("tusker", 46, 37, id="bf_pen1", team=TEAM, ai="civilian", wander=1); m.actor("tusker", 48, 36, id="bf_pen2", team=TEAM, ai="civilian", wander=1)
else:
    print("  note: actor template 'tusker' does not exist yet, the pen stays empty (re-run this script later)")
    m.prop("bone_pile", 47, 36, name="Gnawed bones", desc="The pen is empty today. Whatever lives in it eats bones, and is out being walked.")
m.prop("sign_post", 43, 40, name="Pen marker", desc="A plank with a drawing burnt into it: a boar with too many tusks, and a small figure running away from it.")
# ---------------------------------------------------------------- bones, bones, bones
for cx, cy, n in ((8, 8, 14), (50, 6, 12), (52, 46, 14), (8, 46, 14), (6, 30, 8), (54, 28, 8), (40, 48, 8), (18, 4, 8)):
    for _ in range(n): bones(int(R.gauss(cx, 3)), int(R.gauss(cy, 3)))
for x, y in ((6, 12), (48, 4), (55, 40), (10, 50), (4, 36), (56, 24), (16, 46), (46, 50)):
    if m.free(x, y): totem(x, y)
m.scatter(["bone_pile"], 90)
m.scatter(["rock_small", "rock_large", "rubble_pile", "bush_dry", "tree_dead_b"], 46)
m.scatter(["grass_tuft", "bush_dry", "grass_tuft"], 50)
m.scatter(["blood_stain"], 6, (10, 8, 40, 36))
# ---------------------------------------------------------------- ways in and out
m.spawn("default", 30, 52); m.spawn("from_world", 30, 53); m.spawn("east", 57, 14)
m.exit(26, 55, 9, 1, "world", name="Old road, south"); m.exit(59, 10, 1, 9, "world", name="Old road, east")
m.save()
