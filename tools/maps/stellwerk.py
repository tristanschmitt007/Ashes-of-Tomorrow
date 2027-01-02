"""Signal Box North, which can become the player's home: the brick box over its dead rails, the yard, and the lever room upstairs.
Run: ~/tools/venv/bin/python tools/maps/stellwerk.py      -> data/maps/stellwerk_nord.json, data/maps/stellwerk_up.json (people, talk, quests: data/*/homes.json; what can be built: data/homes.json; docs/ARCHITECTURE.md section 49)
Layout outside: the box x 24-39, y 14-23 with its door at x 31; track 1 along y 28-30 right across the map, track 2 along y 33-35 with the goods van (Minna Pfeil lives in it) and the flat wagon; the fire in the yard at x 31, y 39; the road at y 52-55.
What the player can build stands here with "if": "home('<id>')", and where it does not stand yet a stake with a chalk cross says so and opens the house book: palisade with its gate (x 16-49, y 9-45), watch platform, water crane, garden, generator with lamps, and inside bench, stove and beds.
Inside (ground floor): relay room x 25-33 (lockers, bench, beds), kitchen x 35-38 (stove, table, stairs up), y 15-22."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
from kladivo_works import level, room, enclose, say, txt
H, ALWAYS = "sbn", {"from": 0, "to": 24}
def has(b): return "home('%s')" % b
OWN, MINNA, OTT = has("own"), "not flag('hm_minna_gone')", "not flag('hm_ott_done')"
BOOK = "home_book()"
# ================================================================ outside
W, HH = 72, 62
m = Map("stellwerk_nord", "Signal Box North", W, HH, floor="dirt", music="wasteland", amb="wind", region="iron_basin", biome="wasteland", weather=["overcast", "clear", "overcast", "rain", "fog", "clear"], spawn_face=6, home=H, on_enter=["shells()"],
        first_enter=[txt("Signal Box North", "A brick box with a glass room on top, and round it a fan of rails that lead everywhere and have not led anybody anywhere for a hundred and twenty-four years.\n\nThere is smoke from a goods van. There is a light in the glass room. And at the wall of the box stand four men who have not come for the view.\n\nOn every post, on every door, on the buffer stop: a clock face in chalk, hands at seventeen past three.")])
m.rng = R = random.Random(317); P = m.prop
m.patches("grass_dry", 26, 1.2, 3.6); m.patches("ash", 9, 1, 2.6, rect=(0, 26, W, 14)); m.patches("rubble", 7, .8, 1.8)
# ballast under the rails, cinders in the yard, the path to the road
m.fill(0, 27, W, 5, "gravel"); m.fill(18, 32, W - 18, 5, "gravel"); m.fill(18, 24, 31, 3, "ash"); m.fill(22, 37, 26, 6, "ash"); m.fill(29, 24, 5, 4, "gravel"); m.fill(29, 43, 5, 9, "gravel"); m.fill(0, 52, W, 4, "asphalt"); m.fill(0, 51, W, 1, "concrete_cracked"); m.fill(0, 56, W, 1, "concrete_cracked"); m.fill(29, 51, 5, 1, "gravel")
m.patches("grass_dry", 10, .8, 1.6, rect=(0, 50, W, 8), only=["asphalt", "concrete_cracked"]); m.patches("grass_dry", 9, .7, 1.4, rect=(19, 27, 50, 10), only=["gravel"])
for x in range(W): [m.keep.add((x, y)) for y in (28, 29, 30, 53, 54)]
for y in range(24, 52): [m.keep.add((x, y)) for x in range(29, 34)]
# ---- the box
h = m.kit("hm_box_s", 32, 19, id="box", name="Signal Box North", pave="wood_planks", enter=txt("The relay room", "It smells of oil, dust and soup. On the wall the plan of a line with forty-one stations. Somebody has crossed out forty of them, in pencil, one every few years."))
TX = lambda s: dict(lint=False, **s)
# relay room: lockers and bench along the back, beds along the left wall
for i, x in enumerate((25, 26, 27)): P("locker", x, 15, id="hm_store" if not i else "hm_store_%d" % (i + 1), name="Lockers", lint=False, use="home_store()", face="s", desc="Three steel lockers, number 1 to 3. What lies in here stays here, and the bench can reach it.")
P("hm_tools_x", 29, 15, lint=False, solid=False, name="Tools", desc="Every tool hangs on its own outline. Two outlines are empty, and one of them is of an axe.", zb=-1, **{"if": has("bench")}); P("workbench", 29, 15, lint=False, id="hm_bench", name="Workbench", use="home_craft()", desc="It takes what it needs out of the lockers. One only has to do the work.", **{"if": has("bench")})
P("hm_chalk", 30, 16, lint=False, flat=True, solid=False, name="Room for a workbench", use=BOOK, **{"if": "not " + has("bench")})
for n, y in ((1, 17), (2, 19), (3, 21)):
    P("bed", 25, y, lint=False, id="hm_bunk_%d" % n, name="Bed", desc="Three planks, one mattress, one blanket, folded.", **{"if": has("bunk%d" % n)}); P("footlocker_r", 27, y, lint=False, name="Box", desc="For boots, letters and teeth.", **{"if": has("bunk%d" % n)}); P("hm_chalk", 26, y, lint=False, flat=True, solid=False, name="Room for a bed", use=BOOK, **{"if": "not " + has("bunk%d" % n)})
P("f_table_trestle", 31, 18, lint=False, name="Table", desc="The line plan lies on it, with cups on the four corners. Under one of them is Eisenheim."); m.seats((30, 18), (32, 19)); m.light(31, 19, "#ffc888", 6, .8, .03, 2.1, **{"if": has("power")}); P("lamp_floor", 33, 15, lint=False, name="Lamp", lit={"from": 17, "to": 8})
# kitchen
P("sink", 35, 15, lint=False, face="s", name="Sink", desc="The tap says COLD. That is a statement."); P("stove", 36, 15, lint=False, face="s", id="hm_stove", name="Stove", use="home_cook()", lit=ALWAYS, light=dict(color="#ff9040", r=4, e=.7, flicker=.2, z=.8), desc="It draws. One can cook on it, and the whole house smells of it until morning.", **{"if": has("stove")}); P("hm_chalk", 36, 16, lint=False, flat=True, solid=False, name="Room for a stove", use=BOOK, **{"if": "not " + has("stove")})
P("shelf", 37, 15, lint=False, face="s", name="Shelf", desc="Forty-one enamel signs with the names of forty-one stations, stacked like plates."); P("stairs_up", 38, 16, lint=False, id="hm_up", name="Up to the lever room", to="map:stellwerk_up:from_below", desc="Steep, and polished by a hundred years of people in a hurry."); P("f_table_round", 36, 20, lint=False, name="Table", desc="Somebody has cut a game of mill into it. White was winning."); m.seats((35, 20), (37, 20), (36, 21))
# ---- rails
for i in range(12): P("hm_track_%s_x" % ("b" if i in (0, 3, 8, 11) else "a"), i * 6, 28, lint=False, flat=True, solid=False, name="Track 1", desc="Rust on top, and under the rust, if one scratches, steel. It would still do.")
P("hm_buffer_x", 18, 33, lint=False, name="Buffer stop", desc="The end of Track 2. In chalk: 3:17. And under it, in another hand: WHY?")
for i in range(9): P("hm_track_%s_x" % ("b" if i in (1, 5, 6) else "a"), 20 + i * 6, 33, lint=False, flat=True, solid=False, name="Track 2", desc="A siding. Wagons were put here until somebody needed them.")
P("hm_van_x", 35, 33, lint=False, id="hm_van", name="Goods van", dialogue="hm_van", lit={"from": 17, "to": 7}, desc="NORD 7 31 04. Somebody lives in it: there is a curtain, and a shoe scraper."); m.light(39, 36, "#ffb878", 4, .6, .05, 1.6, **{"if": MINNA})
G = has("garden"); P("hm_gard_x", 24, 33, lint=False, id="hm_garden", name="Garden", use="home_garden()", desc="Five beds on a flat wagon: beans, cabbage, carrots. It is the only train in the Basin that is on time.", **{"if": G}); P("hm_flat_x", 24, 33, lint=False, name="Flat wagon", desc="Empty. It would hold a good deal of earth.", use=BOOK, **{"if": "not " + G})
P("hm_sema_a", 47, 26, lint=False, id="hm_arm_a", name="Semaphore", desc="The arm is up: stop. They are coming.", lit=ALWAYS, **{"if": "home_alarm()"}); P("hm_sema_b", 47, 26, lint=False, id="hm_arm_b", name="Semaphore", desc="The arm is down: line clear. It has been pulled every day for a hundred and twenty-four years, in case somebody asks.", lit=ALWAYS, **{"if": "not home_alarm()"})
# ---- what one can build in the yard; a stake where there is room for it
def spot(b, prop, x, y, name, desc, peg=None, **kw):
    P(prop, x, y, lint=False, id="hm_" + b, name=name, desc=desc, **dict(kw, **{"if": has(b)})); px, py = peg or (x, y); P("hm_peg", px, py, lint=False, name="Room for %s" % name.lower().replace("the ", "a "), use=BOOK, desc="A stake with a chalk cross. Look it up in the house book.", **{"if": "not " + has(b)})
spot("water", "hm_crane", 19, 24, "Water crane", "It once filled locomotives in four minutes. It fills a kettle in rather less.", peg=(20, 25), use="home_water()"); spot("power", "generator", 41, 15, "Generator", "It runs on anything that burns and on two thirds of what does not.", peg=(41, 15)); spot("watch", "hm_watch", 43, 39, "Watch platform", "Four posts, a roof, a ladder, and somebody up there who is *not* asleep.", peg=(44, 41), lit={"from": 18, "to": 7, "if": "home('power')"})
for x, y in ((28, 43), (34, 43), (34, 25), (22, 32), (44, 32), (42, 18)): P("gw_lamp" if 0 else "lamp_post", x, y, lint=False, name="Lamp", light=dict(color="#ffcf8a", r=8, e=1.15, flicker=.05, z=1.5), **{"if": has("power")})
LENS = "home('watch') and home('power')"; m.light(44, 48, r=8, color="#ffe9bd", e=1.15, flicker=.02, z=.2, **{"if": LENS}); m.light(44, 42, r=5, color="#ffe9bd", e=.8, flicker=.02, z=1.2, **{"if": LENS})      # what the searchlight shows: the road before the palisade
F = dict(lint=False, name="Palisade", desc="Old sleepers, set on end, with wire on top. They have carried heavier things.", **{"if": has("fence")})
for i in range(8): P("hm_pal_x", 17 + 4 * i, 9, **F)
for i in range(9): P("hm_pal_y", 16, 9 + 4 * i, **F); P("hm_pal_y", 49, 9 + 4 * i, **F)
for x in (17, 21, 25, 34, 38, 42): P("hm_pal_x", x, 45, **F)
P("hm_pal_x", 46, 45, **F); P("hm_gate_up_x", 29, 45, lint=False, solid=False, name="Barrier", desc="From the level crossing at Ober-Neudorf. It goes up by itself when it likes somebody.", **{"if": has("fence")}); P("hm_peg", 28, 45, lint=False, name="Room for a palisade", use=BOOK, desc="A stake with a chalk cross, and from it a string that runs all the way round the yard.", **{"if": "not " + has("fence")}); P("hm_peg", 34, 45, lint=False, name="Room for a palisade", use=BOOK, **{"if": "not " + has("fence")})
# ---- the yard
P("campfire", 31, 39, lint=False, id="hm_fire", name="Fire", desc="It has burned a ring into the cinders that is older than most marriages."); m.seats((30, 40), (32, 40), prop="bench", name="Bench", lint=False) if 0 else None
for x, y, r in ((30, 37, 0), (33, 39, 1)): P("bench", x, y, r, lint=False, name="Bench", solid=False, desc="A plank on two rail chairs.")
P("w_woodpile" if "w_woodpile" in maplib.PROPS else "crate_large", 26, 38, lint=False, name="Firewood", desc="Sleepers, sawn. They burn slowly and smell of journeys."); P("crate", 27, 39, lint=False, name="Crate", desc="Nails, mostly bent. A tin with straightened ones."); P("barrel_rusty" if "barrel_rusty" in maplib.PROPS else "crate", 41, 24, lint=False, name="Barrel"); m.container("footlocker", 40, 37, loot="crate", lint=False, name="Trunk", desc="M. PFEIL, it says on the lid. NORTH DISTRICT.", owner="Minna")
# ---- land round it: a wreck on Track 1 in the east, poles along the line, the road
P("hm_van_x", 56, 28, lint=False, name="Goods van", desc="NORD 7 31 19. It is not lived in by anybody one would like to meet: inside hang nine hooks."); m.container("crate_large", 58, 32, loot="crate", lint=False, name="Crate", desc="Broken open on one side. Whoever it was did not find the other side."); P("hm_buffer_x", 1, 33, lint=False, name="Buffer stop", desc="Nothing behind it, and nothing in front.")
for x in (4, 20 - 8, 52, 64): P("pole_power" if "pole_power" in maplib.PROPS else "w_streetlamp_broken", x, 25, lint=False, name="Telegraph pole", desc="Four wires. Three are down. The fourth hums, a little, and one should not put it down to the wind.", id="hm_pole_%d" % x)
for x, y, k in ((8, 50, "w_wreck_wagon_green"), (60, 57, "car_wreck")): P(k if k in maplib.PROPS else "car_wreck", x, y, lint=False, name="Wreck")
m.scatter(["rock_small", "rock_small", "bush_dry"], 16, rect=(0, 0, W, 24), floors=["dirt", "grass_dry"]); m.scatter(["tree_dead", "tree_dead_b", "bush_dry", "rock_small"], 12, rect=(0, 58, W, 4), floors=["dirt", "grass_dry"]); m.scatter(["tree_dead", "bush_dry"], 10, rect=(1, 1, W - 2, 7), floors=["dirt", "grass_dry"])
m.scatter(["grass_tuft", "bush_dry"], 22, floors=["grass_dry"])
# ---- people
m.actor("hm_minna", 38, 37, id="hm_minna", face=3, **{"if": MINNA})
for i, (t, x, y, f) in enumerate((("hm_ott", 32, 26, 6), ("hm_tax_a", 30, 25, 7), ("hm_tax_b", 34, 26, 5), ("hm_tax_b", 28, 26, 7))): m.actor(t, x, y, id="hm_ott" if not i else "hm_tax_%d" % i, face=f, **{"if": OTT})
for i, (x, y, f) in enumerate(((30, 42, 2), (44, 44, 1))): m.actor("hm_guard", x, y, id="hm_guard_%d" % (i + 1), face=f, **{"if": has("guard%d" % (i + 1))})
m.actor("ss_walker_calm", 36, 47, id="ss_seven_home", face=1, **{"if": "flag('ss_home')"})
m.spawn("default", 31, 50); m.spawn("from_world", 31, 50); m.spawn("from_up", 37, 18); m.spawn("book", 31, 25); m.spawn("bed", 27, 18); m.spawn("raid", 31, 57)
m.exit(0, 58, W, 4, to="world", name="Out into the Basin"); m.exit(0, 0, W, 2, to="world", name="Out into the Basin"); m.exit(0, 40, 2, 18, to="world", name="Out into the Basin"); m.exit(W - 2, 38, 2, 20, to="world", name="Out into the Basin")
m.save()
# ================================================================ the lever room
u = level("stellwerk_up", "Signal Box North, lever room", 22, 16, "brick", "iron_basin", music="settlement", amb="wind_indoor" if 0 else "wind", ambient=[.50, .49, .46], dark=7, spawn_face=5, flora=False, home=H, parent="stellwerk_nord",
          first_enter=[txt("The lever room", "Glass on two sides, and behind the glass the whole country, as grey as it is.\n\nTwelve levers stand in a row like a school class. Over them five little clocks, and each of them shows something else. Only the fifth one is going, and it says that the next train is late.")])
P = u.prop
room(u, 3, 3, 16, 10, "wood_planks"); enclose(u)
for i in range(3): P("hm_win_%s_x" % "aba"[i], 5 + 4 * i, 3, lint=False, solid=False, zb=-14, name="Window", desc="One sees four roads from here, and one can count who comes along them.")
P("hm_levers_x", 7, 4, lint=False, id="hm_levers", name="Levers", dialogue="hm_levers", desc="Twelve. Three of them still do something."); P("hm_desk_x", 12, 5, lint=False, id="hm_desk", name="House book", use=BOOK, lit={"from": 16, "to": 8}, light=dict(color="#ffd890", r=5, e=.8, flicker=.02, z=1.2), desc="Every train since 1926, and then every day since there were none. The last pages are empty. That is meant as an invitation."); P("chair", 13, 4, view=True, face="s", solid=False, lint=False, name="Chair")
P("hm_troph_y", 3, 3, lint=False, solid=False, zb=-14, id="hm_wall", name="A board for what one has brought home", desc="Brass plates, and nothing on them yet.", **{"if": has("wall")}); P("hm_troph_y", 3, 7, lint=False, solid=False, zb=-14, name="A board for what one has brought home", desc="Brass plates, and nothing on them yet.", **{"if": has("wall")})
for i, (k, flag_, n, d) in enumerate((("foreman", "foreman_dead", "A hook", "It belonged to the Foreman. So did most of what hung on it."), ("mother", "mother_dead", "A jaw", "From Mutterschacht. It has one tooth more every time one counts."), ("stahl", "stahl_dead", "A cap", "General Stahl took it off for nobody."), ("choir", "choir_dead", "Three masks", "They are not masks."), ("alien", "surveyor_dead", "A skull", "It looks at the sky, whichever way one hangs it."), ("walker", "warwalker_dead", "A gun barrel", "Number 7. There were, then, at least six others."), ("croc", "croc_dead", "A tooth", "As long as a forearm. It was the smallest one."))):
    P("hm_tr_%s_y" % k, 3, 3 + i, lint=False, solid=False, zb=24 * (3 - i % 4) + 6, name=n, desc=d, **{"if": "home_trophy('%s') and %s" % (k, has("wall"))})
P("hm_chalk", 4, 6, lint=False, flat=True, solid=False, name="Room for a board on the wall", use=BOOK, **{"if": "not " + has("wall")})
B = has("bed"); P("bed", 14, 9, lint=False, id="hm_bed", name="Your bed", use="home_sleep()", desc="Under the window. One sees them coming from here, lying down.", **{"if": B}); P("hm_chalk", 14, 9, lint=False, flat=True, solid=False, name="Room for a bed", use=BOOK, **{"if": "not " + B}); P("footlocker_r", 16, 9, lint=False, name="Box", desc="For what one puts into one's pockets in the morning.", **{"if": B}); P("lamp_floor", 16, 8, lint=False, name="Lamp", lit={"from": 17, "to": 8}, **{"if": B})
P("stairs_down", 4, 9, lint=False, id="hm_down", name="Down", to="map:stellwerk_nord:from_up"); P("w_barrel_stove" if 0 else "stove", 16, 4, lint=False, face="s", name="Stove", desc="Small, round and very sure of itself.", lit=ALWAYS, light=dict(color="#ff9040", r=3.5, e=.6, flicker=.2, z=.8)); P("shelf", 15, 3, lint=False, face="s", name="Bell codes", desc="One beat: attention. Two, pause, one: train entering section. Seven, pause, seven: that page is missing.")
u.light(9, 7, "#ffe0b0", 8, .8, .02, 2.3, **{"if": has("power")}); u.light(9, 4, "#c8d4d8", 9, .7, .0, 2.0)
u.spawn("default", 6, 9); u.spawn("from_below", 6, 9); u.spawn("bed", 14, 8); u.spawn("book", 12, 7)
u.save()
