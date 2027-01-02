"""Bastion Halden: capital of the Iron Directorate, on the pre-war streets under a slag mountain, half a day west of Eisenheim.
Run: ~/tools/venv/bin/python tools/maps/bastion_halden.py [--ascii]      -> data/maps/bastion_halden.json (needs data/kit.json, tools/kit.py)
Layout (tiles; +x = screen right-down, +y = screen left-down). The big houses stand at the back, in front of the mountain, and
face the one long street: what stands behind a car park of 23 m would never be seen. South of the street everything is low.
  x 10-68,  y 11-62   Union Car Park = the Issue Hall (market); its driveway ends at the street
  x 70-102, y 22-62   Foundry House (the Directorate) and Muster Square
  x 104-152, y 29-62  Mercy Hospital     x 156-172, y 36-51  water tower "Drywell" and the pump yard
  y 62-73             Ration Street, from the mountain to the Count Gate (x 174-178)
  x 6-72,  y 76-136   allotments and the numbered houses, two rows     x 75-84, y 74-137  Muster Way
  x 88-172, y 76-136  Census Hall, canteen, guest barracks, armoury, drill yard
  x 180-205           outside: the road from the east, the camp of the uncounted, the culvert
Under the town: tools/maps/halden_under.py."""
import sys, os, random
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib, buildings
from maplib import Map
for f in ("grass_lush", "farmland", "meadow", "asphalt_overgrown", "leaf_litter"):
    if f not in maplib.FLOORS: maplib.FLOORS.append(f)

W, H = 206, 146
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("bastion_halden", "Bastion Halden", W, H, floor="dirt", music="settlement", amb="town_day", region="iron_basin",
        weather=["overcast", "rain", "overcast", "clear", "fog", "ash"], spawn_face=6, border_force={"n": "tod", "w": "tod"}, on_enter=["shells()"],
        first_enter=["show_text('Bastion Halden', 'You smell it before you see it: coal smoke, cabbage and floor polish.\\n\\nThen the slag mountain, black and quite bare, and at its foot a pre-war town that nobody ever told to stop. The street is swept. The lamps are lit. Every door has a number, and every number is painted in the same grey, the colour of rain.\\n\\nThere is a wall. There is one gate in it. In front of the gate, on the other side of a painted line, some forty people are sitting on their luggage, and they have been sitting there for a long time.')",
                     "discover('bastion_halden')"])
m.rng = random.Random(388566)
THEFT = ["add_num('hd_thefts', 1)", "karma_add(-1)", say("Nobody saw you. In this town somebody will have counted it.", "dim")]
def light(x, y, c="#ffd9a0", r=6, e=.9, fl=.03, z=2.2): m.light(x, y, c, r, e, fl, z)

# ---------------------------------------------------------------- ground
m.patches("ash", 60, 2, 5); m.patches("grass_dry", 46, 2, 5); m.patches("gravel", 26, 1.5, 3.5); m.patches("rubble", 12, 1.5, 3, rect=(0, 0, W, 30))
m.fill(6, 6, 170, 56, "gravel"); m.patches("ash", 30, 2, 4, rect=(6, 4, 168, 26)); m.patches("dirt", 34, 1.5, 4, rect=(6, 26, 168, 36))
m.fill(6, 74, 70, 64, "grass_dry"); m.patches("grass_lush", 24, 2, 4.5, rect=(6, 76, 68, 60)); m.patches("dirt", 14, 1.5, 3, rect=(6, 76, 68, 60))
m.fill(85, 74, 91, 64, "dirt"); m.patches("gravel", 26, 2, 4, rect=(86, 76, 88, 60)); m.patches("grass_dry", 20, 1.5, 3.5, rect=(86, 76, 88, 60))
PV = "concrete_cracked"
m.fill(6, 62, 172, 2, PV); m.fill(6, 72, 172, 2, PV); m.fill(6, 64, 172, 8, "asphalt")                     # Ration Street
m.fill(178, 64, W - 178, 8, "asphalt"); m.patches(PV, 9, 1, 2, rect=(178, 64, W - 178, 8), only=["asphalt"])
m.fill(75, 74, 10, 64, PV); m.fill(77, 72, 6, 66, "asphalt"); m.fill(77, 138, 6, 8, "asphalt")            # Muster Way
m.fill(70, 44, 33, 18, PV); m.patches("cobble", 1, 7, 7, rect=(86, 54, 1, 1))                              # Muster Square
m.fill(8, 104, 67, 4, "gravel"); m.fill(8, 131, 67, 4, "gravel")                                           # Third Row, Sixth Row
m.fill(108, 74, 5, 62, "gravel"); m.fill(85, 97, 88, 4, "gravel")                                          # Works Lane, Drill Lane
m.fill(116, 103, 50, 31, "gravel"); m.patches("dirt", 14, 2, 4, rect=(116, 103, 50, 31)); m.patches("mud", 5, 1.5, 3, rect=(118, 105, 46, 27))
for y in (62, 73):
    for x in range(8, 176): m.keep.add((x, y))
for x in range(6, 206):
    for y in range(64, 72): m.keep.add((x, y))
for y in range(72, 146):
    for x in range(75, 85): m.keep.add((x, y))

# ---------------------------------------------------------------- the wall
m.wall(6, 138, 178, 138, "concrete"); m.wall(176, 8, 176, 57, "concrete"); m.wall(176, 78, 176, 138, "concrete"); m.wall(6, 136, 6, 138, "concrete")
G = m.kit("k_gate", 176, 68, id="hd_cgate", name="The Count Gate")
for n, t in (("nord", "Watch house"), ("sued", "Watch house")): G[n].update(name=t, desc="Concrete a metre thick, a slit for the eyes and a slit for the rifle. The steps are scrubbed.")
G["bruecke"].update(name="The Count Gate", desc="BASTION HALDEN. ONE LINE. ONE AT A TIME."); G["schranke1"].update(name="Barrier", desc="Up. Somebody has to decide it every morning."); G["schranke2"].update(name="Barrier", desc="Down, since 2079. It is repainted in spring.")
for y in (60.4, 75.6): light(178.6, y, "#fff0d0", 11, 1.15, .01, 7.5)
for x in range(77, 83): m.gap(x, 138)
m.prop("gate_big_closed", 77, 138, name="South gate", desc="Barred since the winter of the bread riot. A sign: USE THE COUNT GATE. ALL OTHER GATES ARE WALLS."); m.prop("gate_big_closed", 80, 138, name="South gate", desc="The same gate, the other half. The same sign.")
for x in (9, 30, 52, 70, 92, 116, 140, 164): m.prop("sandbags", x, 136, name="Firing step", desc="Clear fields of fire for six hundred metres, and every one of them measured.")
for y in (20, 84, 104, 124): m.prop("sandbags_r", 174, y)
for x, y in ((8, 134), (172, 134), (172, 78)): m.prop("w_floodlight", x, y, name="Wall light")

# ---------------------------------------------------------------- the Issue Hall (Union Car Park)
U = m.kit("k_union", 36, 34, id="hd_union", name="Issue Hall", enter=[say("The Issue Hall. Five decks of concrete overhead, lamps on wires, and some hundred people who keep their voices down. Every stall has a number. So has every customer.")]); T = U["T"]
def P(o, pid_, x, z, r=0, **kw): a, b = o["T"](x, z); return m.prop(pid_, a, b, r, **kw)
def C(o, pid_, x, z, r=0, **kw): a, b = o["T"](x, z); return m.container(pid_, a, b, r=r, **kw)
# The hall is laid out, not filled: eight numbered stalls stand in one row and look at one aisle (x 19-54, y 42-44), shelf and canvas behind (y 39), counter in front (y 41), the seller between (y 40); the wrecks keep their bays, and what a stall sells lies in the empty bay behind it.
# South of the aisle, from west to east: issue counter and scale, issue list with its waiting benches, the Director's desk, the fire, the carts in their bays, the stock cage.
# The bays along the north wall and in the middle are where those sleep who have no house: a bunk, a locker, a blanket on a line towards the next one.
for i, (x, nm, tx) in enumerate(((19, "soap and lamp oil", "Soap in bars, lamp oil in bottles, matches by the piece. A card in a frame: ONE PER BOOK. THE SCALE IS FINAL."), (23, "general stores", "Field grey, stencilled, stacked by size. The price of everything is painted on the board behind it, and has not changed since 2079."),
                             (27, "tins", "Tins in pyramids, labels to the front. The labels are honest, and that is why nobody likes to read them."), (35, "cloth and coats", "Coats without buttons on the left, buttons without coats on the right. Mending while you wait, and you will wait."),
                             (39, "boots", "Soling, sharpening, tools. Each pair of boots has a ticket, and the ticket has a witness."), (43, "bread", "Closed. The shutter card says at what minute it will open."),
                             (47, "turnips", "Turnips. Firm ones on the right. A card in a frame: ONE PER BOOK. THE SCALE IS FINAL."), (51, "Arms Directorate", "Weapons are sold unloaded and wrapped, like fish.")), 1):
    d_ = nm[0].upper() + nm[1:] + ". " + tx; m.prop("hd_stall_%d" % i, x, 39, name="Issue stall %d" % i, desc=d_, lint=False); m.prop("hd_table_%d" % i, x, 41, name="Issue stall %d" % i, desc=d_, lint=False, see_through=True)      # the seller stands between the two
def pile(*at, name="Stock", desc="Nailed shut and initialled over the nails."):
    for pid_, x, y in at: m.prop(pid_, x, y, name=name, desc=desc)
pile(("w_crate_bottles", 19, 38), ("barrel", 20, 38), ("barrel", 21, 38), name="Lamp oil", desc="Full ones left, empties right.")
pile(("crate_large", 26, 37), ("crate_large", 27, 37), ("crate", 28, 37), ("crate_large", 26, 36), ("crate", 27, 36), name="Stores for stalls 2 and 3"); pile(("crate", 39, 37), ("crate", 40, 37), ("crate_large", 40, 36), ("w_crate_wood", 41, 37), name="Leather and nails")
pile(("sack_pile", 47, 37), ("sack_pile", 48, 37), ("sack_pile", 49, 37), ("sack_pile", 47, 36), ("sack_pile", 48, 36), name="Sacks", desc="Turnips, grade B."); pile(("sack_pile", 43, 37), ("sack_pile", 44, 37), name="Flour", desc="Rye and something else. The something else is not on the label.")
pile(("crate_large", 51, 38), ("crate_large", 52, 38), ("crate", 53, 38), name="Arms Directorate", desc="Seal, counter-seal, and a hair glued across the lid.")
# where the books are stamped, and the scale beside it
m.prop("hd_issue_y", 17, 43, name="Issue counter", desc="Three windows behind bars. ONE BOOK. ONE PERSON. At window two the wood has been worn hollow by elbows.")
for y in (44, 46): m.prop("hd_rail_x", 19, y, name="Queue rail", desc="Four posts and a chain. It is taken in every evening and put out again to the centimetre.")
m.prop("hd_scales_y", 18, 48, id="hd_scale", name="Ration scale", dialogue="hd_scale", desc="A pre-war platform scale, polished every morning. The brass seal of the Supply Directorate hangs from the beam.")
pile(*[("sack_pile", 15, y) for y in (40, 41, 42)], *[("sack_pile", 16, y) for y in (40, 41)], ("sack_pile", 15, 47), ("sack_pile", 15, 48), name="Sacks", desc="Turnips, grade B. Weighed in, not yet weighed out.")
# the issue list and the benches in front of it
m.prop("hd_list", 26, 45, name="Issue list", desc="MONDAY SOAP. TUESDAY TURNIPS. WEDNESDAY TURNIPS. THURSDAY COMPLAINTS. FRIDAY LAMP OIL. Under NOW SERVING hang three numbers, and everybody in the hall can tell you which.", lint=False)
m.prop("banner_directorate", 25, 45, name="Banner", desc="Black and iron grey. ORDER REMEMBERS."); m.prop("wall_clock_post", 29, 45, name="Hall clock", desc="Six minutes fast, so that nobody is late.")
for y in (47, 49):
    for x in (25, 28): m.prop("bench", x, y, solid=False, face="-y", name="Waiting bench", desc="Numbered by the seat.")
# the Director of Supply, in the middle of his own market: he looks at the stalls, and whoever comes in from the street has to go round him
m.prop("f_desk_metal", 36, 47, name="Director of Supply", desc="A desk in the middle of the hall, where everybody can see it and he can see everybody. Two trays: IN, and IN AGAIN."); m.prop("rg_ledger", 38, 47, name="Supply ledger", desc="Sacks out, sacks in, sacks that were lighter than they ought to have been.", dialogue="hd_ledger", id="hd_ledger", lint=False)
m.prop("chair", 36, 48, solid=False, face="-y"); m.prop("banner_directorate", 35, 47, name="Banner", desc="Black and iron grey. ORDER REMEMBERS."); m.prop("banner_directorate", 40, 47, name="Banner", desc="Black and iron grey. ORDER REMEMBERS.")
# the one warm place
m.prop("fire_barrel", 48, 47, name="Fire barrel", desc="The only warm place in the hall, and the only one without a number.")
for pid_, x, y in (("bench", 48, 45), ("bench", 48, 49), ("bench_r", 46, 47), ("bench_r", 50, 47)): m.prop(pid_, x, y, solid=False, name="Bench", desc="Not numbered. People still sit in the same places.")
# the carts stand in bays, like everything here that has wheels
m.prop("handcart_sacks", 47, 51, name="Issue cart", desc="Forty sacks, forty tags."); m.prop("handcart", 47, 53, name="Handcart", desc="Property of cart number nine."); m.prop("handcart_bottles", 50, 51, name="Milk cart", desc="Powdered milk, stirred at five in the morning. Returned bottles are counted twice."); m.prop("w_crate_bottles", 50, 53, name="Empties"); m.prop("w_crate_bottles", 51, 53, name="Empties")
# the stock cage in the corner behind the ramp
for x in range(57, 64): m.prop("fence_chain", x, 46, name="Stock cage", desc="Wire, two metres high. The gate is open during issue hours.", lint=False)
for y in (47, 48, 51, 52, 53): m.prop("fence_chain_r", 57, y, name="Stock cage", desc="Wire, two metres high. The gate is open during issue hours.", lint=False)
m.container("crate_large", 59, 47, items=[["canned_food", 3], ["cloth", 2]], lock=35, name="Stock crate 114", desc="Nailed, roped, sealed, and written down in three places.", use=THEFT + ["set_flag('hd_stole_hall')"]); m.container("w_crate_wood", 61, 47, items=[["duct_tape", 1], ["scrap_metal", 3], ["wire", 2]], lock=20, name="Stock crate 115", use=THEFT)
pile(("crate_large", 60, 47), ("crate", 62, 47), ("crate_large", 63, 47), ("crate_large", 63, 48), ("crate", 63, 49), ("crate_large", 63, 51), ("crate_large", 63, 52), ("crate", 62, 52), ("crate_large", 59, 53), ("crate", 60, 53), ("crate_large", 61, 53), ("crate_large", 63, 53), name="Stock crate")
# the sorting room in the other corner: what comes in from the villages is taken apart here
for x, n in ((56, "Sorting table"), (59, "Sorting table")): m.prop("f_table_trestle_r", x, 16, name=n, desc="Coats without buttons on the left, buttons without coats on the right.")
for x, n in ((56, "Mending table"), (59, "Mending table")): m.prop("f_table_trestle_r", x, 20, name=n, desc="Thimbles on hooks, each with a name over it.")
for x, y in ((56, 21), (59, 21), (60, 21), (57, 17)): m.prop("chair", x, y, solid=False, face="-y")
pile(("crate_large", 63, 14), ("crate_large", 63, 15), ("crate", 63, 16), ("w_crate_wood", 62, 14), ("crate", 61, 14), ("crate_large", 63, 20), ("crate", 63, 21), name="Coats, unsorted", desc="A label on a string: village, house, date. The date is always a Monday.")
# the sleeping places
HALL = []                                                          # the bunks, for the days below
for x, y, bl in ((17, 14, 19), (20, 14, 22), (23, 14, 24), (25, 14, 27), (28, 14, 30), (36, 14, 38), (39, 14, 0), (44, 14, 46), (47, 14, 0), (28, 30, 30), (36, 30, 38), (39, 30, 0), (47, 30, 49)):
    m.prop("bunk_r", x, y, name="Bunk", desc="A number on the post, and under the number, in pencil, a name."); HALL.append((x, y))
    if x not in (23,): m.prop("footlocker", x + 1, y, name="Locker", desc="Everything that is not in the book.")
    if bl: m.prop("hd_blanket_%s_y" % "ab"[len(HALL) % 2], bl, y, name="Blanket", desc="A line, two blankets. It is not a wall. People treat it as one.", lint=False)
m.prop("w_barrel_stove", 32, 14, name="Stove", desc="For the sleepers. One log an hour, and the log is entered."); m.prop("bench", 31, 16, solid=False, name="Bench")
# light: wires from pillar to pillar, lamps at the counters
for y in (28, 38):
    for x in (22, 30, 38): m.prop("hd_wire_x", x, y, solid=False, name="Hall lamps", lint=False)
# the floor of the hall is one picture, and a picture takes sixteen lights at most: these eleven, the fire, the stove, the player's own; they burn all day, there are five decks overhead
for x, y, r, e in ((26.5, 41, 10.5, 1.25), (34.5, 41, 10.5, 1.25), (42.5, 41, 10.5, 1.25), (50.5, 43, 9, 1.05), (28, 29.5, 11, 1.1), (43, 29.5, 11, 1.1), (19, 45.5, 7.5, 1.15), (58.5, 18.5, 8.5, 1.1), (60.5, 50, 7.5, 1.0), (23, 17.5, 9, .9), (44, 17.5, 9, .9)): m.light(x, y, "#ffd9a0", r, e, .015, 2.6, always=True)
m.prop("w_lantern", 62, 20, name="Lantern", lint=False, unlit=True); m.prop("banner_directorate", 30, 53, name="Banner", desc="Black and iron grey. ORDER REMEMBERS.")
for a, it in (("auto4", [["scrap_metal", 2], ["cloth", 1]]), ("auto7", [["wire", 2], ["duct_tape", 1]]), ("auto3", [["scrap_metal", 1], ["wire", 1]])):
    if a in U: U[a].update(name="Wreck", container={"items": it}, desc="It has stood in bay %s since the last morning. The tyres went long ago; somebody keeps the windscreen clean." % a[4:])
for a in ("auto1", "auto2", "auto5", "auto6", "auto8", "auto9", "auto10", "auto11"):
    if a in U: U[a].update(name="Wreck", desc="Bay by bay, exactly between the lines. Nobody has parked badly here for seventy years.")

# ---------------------------------------------------------------- Muster Square and Foundry House
F = m.kit("k_foundry", 86, 32, id="hd_foundry", name="Foundry House", inside=False)
m.prop("statue_broken", 85, 54, name="The Quartermaster", desc="A bronze man with a ladle. The head was lost in the war and has been replaced by a lamp, which is lit at six.")
for x, y in ((72, 46), (100, 46), (72, 60)): m.prop("w_streetlamp", x, y)
for x in (76, 80, 91, 95): m.prop("banner_directorate", x, 46, name="Banner of the Directorate", desc="Black and iron grey. ORDER REMEMBERS.")
m.prop("notice_board", 92, 58, name="Notice board", use="window('jobs')", desc="Work, posted against signature.")
m.prop("wall_clock_post", 78, 57, name="Square clock", desc="It is right. It has a man for it.")
m.prop("sign_post", 90, 47, name="Sign", desc="FOUNDRY HOUSE. FIRST DIRECTOR. BY APPOINTMENT, IN TRIPLICATE.")
for x in (82, 89): m.prop("bench_r", x, 53, solid=False); m.prop("bench_r", x, 56, solid=False)
m.prop("sandbags", 80, 49); m.prop("sandbags", 90, 49)

# ---------------------------------------------------------------- Mercy Hospital
M = m.kit("k_mercy", 128, 42, id="hd_mercy", name="Mercy Hospital", enter=[say("Mercy Hospital, ground floor. Clean sheets, cold hands. A sign: PATIENTS WILL BE WELL BY FRIDAY.")])
x0, y0 = M["T"](-22, 11)
for x in range(105, 152):
    for y in range(53, 62): m.fl[y][x] = "asphalt"
m.fill(118, 26, 20, 4, PV)
CLIN = {"regal%d" % n: ([["bandage", 2]] if n % 3 == 0 else [["cloth", 2]] if n % 3 == 1 else None) for n in range(1, 16)}
for n, it in CLIN.items():
    if n in M: M[n].update(name="Ward shelf", container=dict({"loot": "junk"} if it is None else {"items": it}), use=THEFT, desc="Folded, stacked, labelled. The labels are dated and the dates are recent.")
for n, it, lk in (("regal6", [["painkiller", 2], ["antibiotics", 1]], 45), ("regal8", [["stim", 1], ["medkit", 1]], 50), ("regal9", [["antirad", 2]], 45)):
    if n in M: M[n].update(name="Pharmacy cabinet", container=dict(items=it, lock=lk), use=THEFT + ["set_flag('hd_stole_pharmacy')"], desc="Behind glass, behind a lock, behind a ledger.")
for n in range(1, 14):
    if "bett%d" % n in M: M["bett%d" % n].update(name="Hospital bed", desc="Made with military corners. A card at the foot: a number, a date, FIT.")
if "krankenwagen" in M: M["krankenwagen"].update(name="Ambulance", desc="It runs. It is washed on Saturdays and goes out on Mondays, and it comes back with one more than it left with.")
P(M, "elevator", -3, -8, id="hd_lift", name="Laundry lift", dialogue="hd_lift", desc="LINEN ONLY. The brass is worn bright by hands, and the cage is as long as a stretcher.")
P(M, "handcart", 1, -4, name="Linen cart", desc="Sheets, folded. The bottom ones are damp.")
P(M, "w_desk_lamp", -5, 5, zb=6, solid=False); P(M, "w_lantern", 5, 3, name="Ward lamp"); P(M, "w_lantern", -14, 3, name="Ward lamp"); P(M, "w_lantern", 17, 1, name="Ward lamp"); P(M, "w_lantern", -13, -8, name="Ward lamp"); P(M, "w_lantern", 8, -4, name="Ward lamp")

# ---------------------------------------------------------------- the pump yard under the water tower
D = m.kit("k_drywell", 164, 44, id="hd_drywell", name="Drywell", inside=False)
m.fill(154, 52, 21, 9, PV)
m.prop("w_generator", 158, 54, id="hd_pump", name="Pump house motor", dialogue="hd_pump", desc="It turns. It has turned since before the war, and it has begun to sound as if it were swallowing something.")
m.prop("water_tank", 170, 53, name="Settling tank", desc="A film of something on the water, and under the film a slow, steady suck."); m.prop("pipe_cluster", 161, 54); m.prop("valve_wheel", 164, 54, name="Main valve", desc="A tin tag: DO NOT. Below it, in pencil: DON'T.")
m.prop("w_workbench", 155, 56, 0, name="Fitter's bench"); m.prop("w_toolbox", 157, 58); m.prop("barrel", 172, 56); m.prop("barrel", 173, 57); m.prop("w_streetlamp", 166, 59)
m.prop("sw_manhole", 168, 57, id="hd_shaft", name="Intake shaft", dialogue="hd_shaft", flat=True, solid=False, desc="An iron lid, a rung ladder, and a smell of copper.")

# ---------------------------------------------------------------- Ration Street
for x in range(12, 174, 18):
    if not (28 <= x <= 44): m.prop("w_streetlamp", x, 62)
    m.prop("w_streetlamp", x + 9, 73)
for x, y, t in ((26, 63, "RATION STREET. KEEP RIGHT. KEEP MOVING."), (72, 74, "MUSTER WAY. HOUSES 1 TO 40."), (112, 63, "HOSPITAL. QUIET BY ORDER 12."), (154, 73, "ARMS DIRECTORATE. DO NOT WHISTLE.")):
    m.prop("sign_post", x, y, name="Sign", desc=t)
for x in (20, 60, 140): m.prop("bench", x, 73, solid=False); m.prop("fire_barrel", x + 3, 73, name="Fire barrel")
m.prop("w_newsbox", 104, 62, name="News box", text="THE COUNT\nDaily paper of Bastion Halden\n\nWe were 4,118 this morning. We were 4,119 yesterday. The Census Directorate is looking into it.\n\nTURNIPS: adequate.\nWATER: tastes as it should. Citizens who taste copper are to report their mouths.\nWEATHER: grey, as ordered.\n\nThe First Director speaks on the Square at noon. Attendance is voluntary and will be recorded.", container=None)
m.prop("w_phonebooth", 105, 73, name="Telephone box", desc="It has a dial tone. You listen to it for a while. Then you notice that it breathes.")
m.prop("handcart_sacks", 50, 63, name="Issue cart", desc="Forty sacks, forty tags."); m.prop("handcart", 122, 73, name="Handcart", desc="Property of cart number nine.")
for x, y in ((16, 63), (63, 63), (122, 63), (144, 63), (94, 73), (56, 73), (132, 73)): m.prop("banner_directorate", x, y, name="Banner", desc="Black and iron grey. ORDER REMEMBERS.")
m.prop("w_wreck_sedan", 50, 64, name="Wreck", desc="Pushed to the kerb, parallel to it, and chalked with the date of the pushing."); m.prop("w_wreck_van_yellow", 150, 66, name="Post van", desc="The last post is still inside, sorted."); m.prop("t_car", 118, 70, name="Wreck", desc="A family car. The child seat has been taken out and given a number."); m.prop("w_wreck_wagon_red", 86, 64, name="Wreck", desc="Parked where it stopped. They painted a bay around it.")
m.prop("truck_wreck", 126, 64, name="Count lorry", desc="A clean grey lorry with benches in the back. It goes out to the villages on Mondays."); m.prop("barricade", 160, 64, name="Barrier"); m.prop("barricade", 160, 71, name="Barrier"); m.prop("sandbags_r", 163, 64); m.prop("sandbags_r", 163, 70); m.prop("tank_trap", 166, 64); m.prop("tank_trap", 166, 71)
m.prop("fire_barrel", 100, 72, name="Fire barrel"); m.prop("fire_barrel", 36, 73, name="Fire barrel"); m.prop("water_pump", 70, 74, name="Street pump", desc="Chained at nine, unchained at five."); m.prop("crate_large", 48, 73); m.prop("crate", 49, 73); m.prop("barrel", 64, 73); m.prop("handcart_bottles", 84, 73, name="Milk cart"); m.prop("notice_board", 134, 62, name="Order board", desc="ORDER 12: QUIET. ORDER 13: COPPER TASTE IS TO BE REPORTED BY MOUTH. ORDER 14: SEE ORDER 12."); m.prop("bench", 98, 73, solid=False); m.prop("bench", 38, 73, solid=False)
for x, y in ((58, 67), (103, 67), (147, 69), (24, 69)): m.prop("sw_manhole", x, y, flat=True, solid=False, name="Manhole", desc="Welded. Somebody has laid an ear-shaped clean spot on it.")
for x, y in ((33, 66), (71, 70), (95, 69), (112, 65), (139, 68), (170, 70), (54, 71), (80, 90), (79, 118), (110, 92)): m.prop("water_puddle", x, y)
m.prop("truck_wreck", 15, 59, name="Lorry", desc="Out of the way, washed, on blocks. The licence plate has been kept up to date.")

# ---------------------------------------------------------------- allotments
CROP = {"turnip": ("Turnips", "A numbered tag on every tenth one."), "potato": ("Potatoes", "Earthed up with a ruler. The ruler is stuck in the end of the row."), "seed": ("Seedlings", "Sown on the date in the ORDER. They came up on a date of their own."), "bare": ("Ploughed earth", "Harvested, counted, carried to the Issue Hall.")}
BEDS = (("turnip", "turnip", "bare", "seed"), ("potato", "potato", "potato", "seed"), ("turnip", "potato", "turnip", "potato"), ("bare", "bare", "seed", "seed"), ("turnip", "turnip", "turnip", "bare"))
for i, x in enumerate((9, 21, 33, 45, 57)):
    m.fill(x, 78, 9, 6, "farmland"); m.yard(x - 1, 77, 11, 8, gaps=[(x + 4, 84)])
    for k, y in enumerate((79, 80, 81, 82)):
        for x1 in (x, x + 4): r = BEDS[i][k]; m.prop("fl_%s_x" % r, x1, y, name=CROP[r][0], desc=CROP[r][1], flat=True, solid=False, lint=False)
    m.prop("w_crate_wood", x + 8, 83) if i % 2 else m.prop("barrel", x, 78, name="Rain barrel")
m.prop("fl_scarecrow", 41, 78, name="Scarecrow", desc="It wears a number, like everybody.", lint=False); m.prop("sign_post", 31, 76, name="Sign", desc="ALLOTMENTS 1 TO 5. WHAT GROWS HERE HAS BEEN COUNTED."); m.prop("w_well", 69, 79, name="Street well", desc="The rope is new. The cup is on a chain. The chain has a number.")

# ---------------------------------------------------------------- the numbered houses
ROOM = {   # column and row in the ground plan of data/kit.json (python: json.load(open("data/kit.json"))["k_alder_s"]["plan"])
    "alder_s": [("stove", 5, 2, 0), ("f_dresser_kitchen", 6, 2, 0), ("fridge", 7, 2, 0), ("shelf", 9, 2, 0), ("f_wardrobe", 11, 2, 0), ("f_table_round", 9, 5, 0), ("chair", 8, 5, 0), ("chair", 10, 5, 0), ("bed", 2, 6, 1), ("bed", 11, 6, 1), ("lamp_floor", 12, 4, 0)],
    "solis_s": [("bed", 2, 1, 1), ("f_wardrobe", 3, 1, 0), ("stove", 5, 1, 0), ("f_dresser_kitchen", 6, 1, 0), ("fridge", 7, 1, 0), ("shelf", 9, 1, 0), ("bed", 2, 5, 1), ("f_table_round", 8, 5, 0), ("chair", 7, 5, 0), ("chair", 9, 5, 0), ("f_sideboard", 12, 5, 0), ("bed", 13, 6, 1), ("lamp_floor", 4, 8, 0)],
    "aspen_s": [("stove", 8, 2, 0), ("f_dresser_kitchen", 9, 2, 0), ("fridge", 10, 2, 0), ("shelf", 12, 2, 0), ("f_wardrobe", 14, 2, 0), ("f_table_round", 11, 5, 0), ("chair", 10, 5, 0), ("chair", 12, 5, 0), ("bed", 7, 6, 1), ("bed", 14, 6, 1), ("lamp_floor", 9, 7, 0)],
    "dune_s": [("stove", 5, 2, 0), ("f_dresser_kitchen", 6, 2, 0), ("fridge", 7, 2, 0), ("shelf", 9, 2, 0), ("f_wardrobe", 11, 2, 0), ("f_wardrobe", 3, 6, 0), ("bed", 2, 6, 1), ("bed", 2, 8, 1), ("f_table_round", 8, 6, 0), ("chair", 7, 6, 0), ("chair", 9, 6, 0), ("bed", 11, 8, 1), ("lamp_floor", 5, 9, 0)],
    "dune_e": [("stove", 6, 2, 0), ("f_dresser_kitchen", 7, 2, 0), ("shelf", 9, 2, 0), ("f_wardrobe", 3, 5, 0), ("f_wardrobe", 4, 5, 0), ("bed", 2, 5, 1), ("bed", 2, 8, 1), ("f_table_round", 6, 7, 0), ("chair", 5, 7, 0), ("chair", 7, 7, 0), ("bed", 7, 11, 0), ("lamp_floor", 9, 4, 0)]}
def house(kind, side, x, y, no, name, enter=None):
    k = m.kit("k_%s_%s" % (kind, side), x, y, id="hd_h%02d" % no, name=name, enter=enter); ox, oy = k["at"]
    for p, a, b, r in ROOM["%s_%s" % (kind, side)]:
        kw = {"use": THEFT} if p in ("f_wardrobe", "fridge", "f_sideboard", "shelf") else {"solid": False} if p == "chair" else {}
        m.prop(p, ox + a, oy + b, r, **kw)
    dx, dy = k["K"]["door"]
    m.prop("sign_post", ox + dx + (2 if side == "s" else 1), oy + dy + (1 if side == "s" else 2), name="House %d" % no, desc="A grey board with a white %d. %s" % (no, name.split(",")[1].strip().capitalize() + "."))
    return k
h1 = house("alder", "s", 18, 93, 1, "House 1, Uhl")
h2 = house("solis", "s", 40, 93, 2, "House 2, Pietsch")
h3 = house("dune", "s", 60, 93, 3, "House 3, Grote")
h4 = house("aspen", "s", 21, 120, 4, "House 4, Kunze")
h5 = house("alder", "s", 41, 120, 5, "House 5, unoccupied", enter=[say("Two beds, made. Two bowls, washed. On the table lies a form with a black edge, and dust on the form.", "dim")])
h6 = house("solis", "s", 61, 120, 6, "House 6, Dreher")
h7 = house("dune", "e", 96, 124, 7, "House 7, officers")

# ---------------------------------------------------------------- Census Hall, canteen, guest barracks, armoury
c = buildings.stamp(m, "tb_brick", 90, 79, name="Census Hall", door=dict(open=True, name="Census Hall"), zone={"enter": [say("The Census Hall. Under the boards something heavy goes down, pauses, and comes up again: the old machines, stamping. You feel each one in your teeth.")]})
t = c["t"]
for n, x, y in (("rg_clerk", 2, 6), ("rg_clerk", 5, 6)): a, b = t(x, y); m.prop(n, a, b, name="Census desk", desc="A rest for the chin, a rest for the forehead, and between them the thing that looks at you.")
for n, x, y in (("rg_files", 1, 1), ("rg_files", 3, 1), ("rg_files", 5, 1)): a, b = t(x, y); m.prop(n, a, b, name="Household files", desc="A drawer for each street. Some of the drawers have been taken out, and the gap has been painted over.")
a, b = t(6, 9); m.prop("stairs_down", a, b, id="hd_count_stairs", name="Stairs to the Count Room", dialogue="hd_count_stairs", desc="Stone steps, older than the hall. A chain across them, and a soldier beside the chain.")
a, b = t(1, 9); m.prop("bench", a, b, solid=False); a, b = t(1, 11); m.prop("bench", a, b, solid=False); a, b = t(4, 11); m.prop("w_lantern", a, b); a, b = t(7, 1); m.prop("safe", a, b, id="hd_census_safe", name="Census safe", desc="Grey, waist high. The key for it is on the Colonel's belt.", container=dict(items=[["coin", [90, 140]], ["hd_count_key", 1]], lock=70), use=THEFT + ["set_flag('hd_robbed_census')"])
for y in (83, 87): m.prop("hd_rail_x", 102, y, name="Queue rail", desc="Four posts and a chain.")
m.prop("banner_directorate", 101, 82); m.prop("banner_directorate", 101, 88); m.prop("sign_post", 107, 88, name="Sign", desc="CENSUS HALL. BIRTHS MONDAY. DEATHS TUESDAY. CORRECTIONS NEVER.")
d = buildings.stamp(m, "tb_diner", 118, 79, layout="diner", name="Canteen No. 1", door=dict(open=True), zone={"enter": [say("Canteen Number One. Turnip soup, turnip bread, turnip coffee. The windows are clean and the benches are full, and nobody complains, because complaints are Thursdays.")]})
gb = buildings.stamp(m, "tb_brick", 138, 79, layout="barracks", name="Guest Barracks", door=dict(open=True), zone={"enter": [say("The Guest Barracks. A bunk, a hook, a number. Lights out at ten; the lights do it themselves.")]})
ar = buildings.stamp(m, "tb_garage", 156, 80, layout="workshop", name="Works garage")
m.prop("w_watertower", 158, 90, name="Cistern"); m.prop("motorcycle", 168, 82, name="Dispatch rider's machine", desc="Oiled, fuelled, chained."); m.prop("w_tow_truck", 164, 92, name="Recovery lorry", desc="WORKS DIRECTORATE on both doors. It starts on the third try, and only for the corporal.")
m.prop("sign_post", 127, 86, name="Sign", desc="CANTEEN No. 1. BOOK, BOWL, SPOON, IN THAT ORDER."); m.prop("sign_post", 149, 86, name="Sign", desc="GUESTS. TEN TOKENS THE NIGHT. YOU WILL BE WOKEN.")

# ---------------------------------------------------------------- drill yard
m.yard(116, 103, 50, 31, prop="fence_chain", gaps=[(138, 103), (139, 103), (140, 103), (141, 103), (116, 118), (116, 119)])
for i in range(4):
    m.prop("tent", 146 + i * 4, 106, name="Conscripts' tent", desc="Six men, six kit bags, six pairs of boots in a row.")
    m.prop("tent", 146 + i * 4, 111, name="Conscripts' tent")
m.prop("campfire", 142, 110, id="hd_yard_fire", name="Yard fire"); m.prop("bench", 142, 107, solid=False); m.prop("bench_r", 139, 110, solid=False)
for i in range(5): m.prop("tank_trap", 120 + i * 3, 131, name="Target", desc="Painted with a face. Somebody has given each face a different moustache."); m.prop("sandbags", 119 + i * 3, 126)
m.prop("w_ammo_box", 133, 127, container=dict(items=[["ammo_rifle", [4, 8]]], lock=40), use=THEFT, name="Range box"); m.prop("w_wreck_van_yellow", 160, 118); m.prop("cargo_container", 150, 128, name="Arms store", desc="ARMS DIRECTORATE. Welded shut on the side you can reach."); m.prop("radio_mast", 161, 128, name="Radio mast"); m.prop("banner_directorate", 128, 105); m.prop("crate_large", 157, 126); m.prop("crate", 158, 125)
for x, y in ((118, 105), (164, 105), (118, 132), (164, 132)): m.prop("w_floodlight", x, y, name="Yard light")

# ---------------------------------------------------------------- the Count Gate and what waits outside it
m.prop("f_desk_metal", 169, 61, name="Folding table", desc="Squared to the wall. A ledger, a pencil, a second pencil."); m.prop("fire_barrel", 171, 75); m.prop("sandbags_r", 186, 59); m.prop("sandbags_r", 186, 75)
m.prop("sign_stop", 187, 63); m.prop("sign_post", 187, 73, name="Sign", desc="BASTION HALDEN. STOP. BE COUNTED. THE LINE IS PAINTED FOR YOUR SAFETY."); m.prop("tank_trap", 189, 62); m.prop("tank_trap", 191, 74)
m.blob(192, 90, 12, "mud", .25); m.patches("dirt", 8, 1.5, 3, rect=(180, 78, 24, 26))
for x, y in ((183, 80), (188, 78), (194, 80), (199, 84), (182, 90), (184, 96), (199, 92), (196, 99)): m.prop("tent", x, y, name="Tent of the uncounted", desc="Two blankets and a door off its hinges. The door is locked.")
m.prop("campfire", 191, 88, id="hd_camp_fire", name="The uncounted's fire"); m.prop("bench", 190, 85, solid=False); m.prop("bench_r", 194, 88, solid=False); m.prop("bench_r", 188, 88, solid=False)
m.prop("handcart_sacks", 186, 86, name="Handcart", desc="A sewing machine, a birdcage, a clock. Everything a household needs, except the house."); m.prop("w_trunk_duffel", 197, 88, name="Luggage"); m.prop("w_trunk_duffel", 187, 92, name="Luggage"); m.prop("cooking_pot", 192, 86, solid=True, name="Soup pot", desc="Mostly water. It is stirred with great care.")
m.prop("grave_marker", 200, 104, solid=False, name="Grave", desc="A board, a name, and under the name, scratched: '1'. She was counted in the end."); m.prop("grave_marker", 202, 105, solid=False); m.prop("grave_marker", 198, 105, solid=False)
m.prop("t_car_r", 190, 58, name="Wreck", desc="It was turned round to leave."); m.prop("w_wreck_burnt", 198, 60, name="Wreck")
m.fill(177, 118, 8, 4, "mud"); m.fill(178, 119, 3, 2, "gravel")
m.prop("sw_outlet", 178, 119, id="hd_culvert", name="Storm culvert", dialogue="hd_culvert", desc="A pipe as high as your chest, under the wall. The grille has been sawn through and hung back on wire, very neatly.")
m.prop("g_reeds", 181, 121, solid=False); m.prop("g_reeds", 180, 118, solid=False); m.prop("g_reeds", 183, 119, solid=False)

# ---------------------------------------------------------------- the salvage yard behind the water tower: all metal is brought here, weighed, sorted and pressed
m.fill(155, 10, 18, 17, "gravel"); m.yard(154, 9, 20, 19, prop="fence_chain", gaps=[(x, 27) for x in range(161, 166)], name="Salvage yard", desc="Wire, two metres high. It keeps the metal in.")
for car, x, y, n, t2 in (("w_wreck_sedan_r", 156, 10, "Sedan", "Four doors, no glass. Chalked on the bonnet: 640 KG, SEATS TO BUNKS."), ("w_wreck_wagon_red_r", 159, 10, "Estate car", "Chalked on the roof: 710 KG, GLASS FIRST."), ("t_car_r", 162, 10, "Family car", "Chalked on the door: 590 KG. Under it, smaller: and one doll, returned."), ("car_wreck_r", 165, 10, "Burnt-out car", "Chalked on what is left: 310 KG."), ("w_wreck_flipped", 168, 10, "Overturned car", "It came in like this. Turning it over is on the list.")): m.prop(car, x, y, name=n, desc=t2, lint=False)
m.prop("sign_post", 157, 17, name="Sign", desc="IRON."); m.prop("sign_post", 157, 22, name="Sign", desc="COPPER. WEIGHED TWICE.")
for x, y in ((155, 17), (156, 18), (155, 19), (156, 20)): m.prop("scrap_pile_r", x, y, name="Iron heap", desc="Sorted by weight, then by rust.", lint=False)
for x, y in ((155, 22), (156, 23), (155, 24)): m.prop("scrap_pile_r", x, y, name="Copper heap", desc="Wire, kettles, a church bell in pieces. Somebody is posted here at night.", lint=False)
m.prop("machine_press_r", 172, 18, name="Baling press", desc="A car goes in. What comes out fits under a bed."); m.prop("workbench_r", 172, 21, name="Stripping bench"); m.prop("w_toolbox", 172, 24, name="Tool box", container=dict(loot="junk"), use=THEFT)
for x, y in ((170, 11), (171, 11), (172, 11), (172, 12), (172, 13)): m.prop("crate_large", x, y, name="Sorted parts", desc="Stencilled: TO THE WORKS, WITH RECEIPT.", lint=False)
m.prop("f_desk_metal", 158, 26, name="Weigh table", desc="Every find gets a line in the book. Every line gets a signature. Nobody has asked for one back yet."); m.prop("hd_scales_x", 160, 26, name="Scales", desc="Sealed with lead by the Census Office."); m.prop("w_floodlight", 156, 26, name="Yard light"); m.prop("w_floodlight", 171, 16, name="Yard light")
m.prop("sign_post", 160, 29, name="Sign", desc="SALVAGE YARD. ALL METAL BELONGS TO THE LINE. FINDERS WILL BE THANKED BY NAME.")

# ---------------------------------------------------------------- green and rubble
[m.prop(t, x, y) for t, x, y in (("tree_dead", 29, 86), ("tree_dead_b", 71, 89), ("tree_birch_autumn", 8, 101), ("tree_birch_autumn", 30, 113), ("tree_dead", 72, 113))]; [m.prop(t, x, y) for t, x, y in (("tree_birch_autumn", 11, 109), ("tree_oak_autumn", 31, 110), ("tree_birch_autumn", 51, 109), ("tree_oak_autumn", 71, 110))]; m.scatter(["bush_dry", "bush_rosehip_autumn", "g_bush_round"], 40, (8, 86, 66, 48))
m.scatter(["tree_dead", "tree_dead_b", "tree_pine_sick"], 26, (180, 104, 24, 40)); m.scatter(["tree_dead", "tree_pine_sick"], 16, (180, 4, 24, 54)); m.scatter(["rock_small", "rubble_pile", "bush_dry"], 40, (178, 4, 27, 140))
m.scatter(["rubble_pile", "rock_small", "bush_dry"], 26, (8, 8, 140, 20)); m.scatter(["bush_dry", "g_weeds", "grass_tuft"], 60, (8, 12, 164, 46)); m.scatter(["bush_dry", "grass_tuft", "g_weeds"], 60, (86, 76, 88, 60))

# ---------------------------------------------------------------- people
def A(tpl, x, y, face=2, id=None, **kw): return m.actor(tpl, x, y, id=id or tpl, face=face, **kw)
A("a38_brenner", 169, 63, 1)
for n, (x, y, f) in enumerate(((173, 63, 0), (173, 73, 0), (181, 65, 0), (181, 71, 0), (82, 47, 1), (91, 47, 1), (103, 85, 0), (T(-3, 24)[0], T(-3, 24)[1], 1), (111, 63, 1)), 1): A("hd_guard", x, y, f, "hd_guard%d" % n)
A("hd_reuss", 86, 47, 1); A("hd_wieland", 37, 48, 6); A("hd_grote", 17, 48, 0); A("hd_matthes", 24, 40, 2); A("hd_bohm", 52, 40, 2); A("hd_kunze", 48, 40, 2)
A("hd_quandt", *M["T"](-10, 4), 1); A("hd_orderly", *M["T"](9, 0), 1, "hd_orderly1"); A("hd_orderly", *M["T"](-14, -4), 1, "hd_orderly2"); A("hd_dreher", 162, 57, 1)
A("hd_uhl", *t(4, 5), 1); A("hd_vaultguard", *t(5, 10), 7, "hd_stairguard"); a, b = d["keeper"]; A("hd_pietsch", a, b, 0); a, b = gb["t"](6, 6); A("hd_lauterbach", a, b, 0)
A("hd_krall", 128, 109, 1)
for i in range(4): A("hd_conscript", 124 + i * 2, 113, 5, "hd_conscript%d" % (i + 1))
FOLK = [("hd_townsman", (20, 40), 0), ("hd_townswoman", (28, 40), 0), ("hd_townsman", (36, 40), 0), ("hd_townswoman", (40, 40), 0), ("hd_townswoman", (105, 85), 1), ("hd_townsman", (106, 85), 1), ("hd_townsman", (60, 70), 4), ("hd_townswoman", (96, 60), 3), ("hd_townsman", (42, 86), 3), ("hd_townswoman", (31, 105), 4), ("hd_townsman", (120, 74), 3), ("hd_townswoman", (87, 58), 3), ("hd_townsman", (28, 67), 6), ("hd_townswoman", (52, 69), 6), ("hd_townsman", (110, 68), 6), ("hd_townswoman", (135, 67), 6), ("hd_townsman", (99, 71), 1), ("hd_townswoman", (37, 72), 1), ("hd_townswoman", (47, 48), 0), ("hd_townsman", (27, 48), 0), ("hd_townsman", (30, 48), 0), ("hd_townswoman", (58, 18), 0),
        ("hd_townsman", (19, 45), 0), ("hd_townswoman", (20, 45), 0), ("hd_townsman", (22, 45), 0), ("hd_townswoman", (23, 43), 0)]; assert len(FOLK) == 26      # 1-4 sell, 19 sits by the fire, 20 and 21 wait, 22 sorts coats, 23-26 queue
for i, (tp, (x, y), wd) in enumerate(FOLK, 1): A(tp, x, y, 4 if i > 22 else 2, "hd_folk%d" % i, **({"wander": wd} if wd else {}))
A("hd_townswoman", 16, 44, 0, "hd_issue_clerk", name="Issue clerk")
m.props[:] = [p for p in m.props if not (p.get("prop") in ("bush_dry", "g_weeds", "grass_tuft", "rock_small", "rubble_pile") and 154 <= p["x"] < 174 and 9 <= p["y"] < 28)]          # nothing grows in the yard
A("hd_townsman", 171, 21, 0, "hd_salvager", name="Salvage man"); A("hd_townswoman", 158, 25, 2, "hd_weigher", name="Weigh clerk")
A("hd_walburga", 190, 87, 1, **{"if": "not flag('hd_walburga_in')"}); A("hd_pim", 186, 100, 0)
for i, (tp, x, y) in enumerate((("hd_outman", 193, 86), ("hd_outwoman", 189, 90), ("hd_outman", 197, 90), ("hd_outwoman", 184, 83), ("hd_outman", 194, 94), ("hd_outwoman", 200, 88)), 1): A(tp, x, y, 2, "hd_out%d" % i, wander=2)

# ---------------------------------------------------------------- their days (curfew at ten: who has no house lives in the Issue Hall, in the bays between the wrecks)
BED = {n: [(p["x"], p["y"]) for p in m.props if p.get("prop") == "bed" and k["at"][0] <= p["x"] < k["at"][0] + k["size"][0] and k["at"][1] <= p["y"] < k["at"][1] + k["size"][1]] for n, k in enumerate((h1, h2, h3, h4, h5, h6, h7), 1)}
SEAT = {n: [(p["x"], p["y"]) for p in m.props if p.get("prop") == "chair" and k["at"][0] <= p["x"] < k["at"][0] + k["size"][0] and k["at"][1] <= p["y"] < k["at"][1] + k["size"][1]] for n, k in enumerate((h1, h2, h3, h4, h5, h6, h7), 1)}
CAN = [(p["x"], p["y"]) for p in m.props if p.get("prop") == "chair" and 118 <= p["x"] < 126 and 79 <= p["y"] < 93]
BUNK = [(p["x"], p["y"]) for p in m.props if p.get("prop") == "bunk" and 138 <= p["x"] < 148]
def day(wake, bed, at, noon=None, eve=None): return [[wake, "post"]] + ([[12, "seat", *noon], [13, "post"]] if noon else []) + ([[19, "seat", *eve]] if eve else []) + [[bed, "sleep", *at]]
DAYS = {"a38_brenner": day(6, 22.5, BED[7][0], CAN[0]), "hd_reuss": day(7, 22, BED[7][1], None, SEAT[7][0]), "hd_wieland": [[7, "seat", 36, 48], [12, "seat", *CAN[1]], [13, "seat", 36, 48], [19, "seat", *SEAT[7][1]], [22.8, "sleep", *BED[7][2]]],
        "hd_grote": day(6, 21, BED[3][0], None, SEAT[3][0]), "hd_bohm": day(7, 22, BED[3][1], CAN[2], SEAT[3][1]), "hd_matthes": day(6.5, 21.5, BUNK[0]), "hd_kunze": day(6.5, 22, BED[4][0], None, SEAT[4][0]),
        "hd_dreher": day(6, 22.5, BED[6][0], CAN[3], SEAT[6][0]), "hd_uhl": day(7, 22, BED[1][0], None, SEAT[1][0]), "hd_pietsch": day(5, 23, BED[2][0]), "hd_krall": [[5.5, "post"], [19, "fire", 142, 110], [22, "sleep", *BUNK[1]]]}
for i in range(1, 5): DAYS["hd_conscript%d" % i] = [[6, "post"], [12, "fire", 142, 110], [13, "post"], [19, "fire", 142, 110], [22, "sleep", 142, 110]]
for i, (n, b) in enumerate(((2, 1), (2, 2), (4, 1), (6, 1), (6, 2), (1, 1), (3, 2)), 1): DAYS["hd_folk%d" % i] = [[round(6 + i * .15, 2), "post"]] + ([[19, "seat", *SEAT[n][1]]] if b == 1 else [[19, "stroll", 60 + i * 9, 72, 5]]) + [[round(21 + i * .2, 2), "sleep", *BED[n][b]]]
ROLL = [(18, 16), (21, 16), (26, 16), (29, 16), (37, 16), (45, 16)]; HOMELESS = ["hd_folk%d" % i for i in range(8, 27)]           # thirteen bunks; the rest have a bedroll beside one
AT = {"hd_folk19": ["seat", 48, 49], "hd_folk20": ["seat", 25, 47], "hd_folk21": ["seat", 28, 49], "hd_folk22": ["work", 57, 17, 6]}
for k, n in enumerate(HOMELESS):
    i = k + 8; x, y = HALL[k] if k < len(HALL) else ROLL[k - len(HALL)]; eve = (x + 1, 18) if y < 20 else (x, 34)
    DAYS[n] = [[round(6 + (i % 5) * .2, 2), *AT.get(n, ["post"])], [round(20 + (i % 4) * .3, 2), *(["seat", 31, 16] if k in (4, 5) else ["seat", *((48, 45), (46, 47), (50, 47), (48, 49))[k // 3 % 4]] if k % 3 == 0 else ["stroll", *eve, 2])], [round(21.6 + (i % 6) * .1, 2), *(["sleep", x, y] if k < len(HALL) else ["lie", x, y, 2])]]
DAYS["hd_issue_clerk"] = [[6.5, "post"], [19, "stroll", 78, 70, 4], [21.3, "sleep", *BUNK[2]]]
for j, i in enumerate((5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 20)):                                     # noon: the First Director speaks, attendance is voluntary and recorded
    e = DAYS["hd_folk%d" % i]; e[1:1] = [[11.5, "stand", 81 + (j % 6) * 2, 51 + (j // 6), 6], [12.5, *e[0][1:]]]
SELL = {"hd_folk1": 19, "hd_matthes": 23, "hd_folk2": 27, "hd_folk3": 35, "hd_folk4": 39, "hd_kunze": 47, "hd_bohm": 51}                   # who sells stands behind the counter and has something to do there (ext/trade.gd)
for n, x in SELL.items(): DAYS[n] = [[e[0], "sell", x + 1, 40, 2, [[x, 40], [x + 2, 40]]] if e[1] == "post" else e for e in DAYS[n]]
STOPS = [[x + k, 42, 6] for x in (19, 23, 27, 35, 39, 47, 51) for k in (0, 2)]                            # who buys goes from stall to stall
for n, a, b in (("hd_folk8", 7.5, 11.5), ("hd_folk9", 14, 18), ("hd_folk11", 8, 11.5), ("hd_folk13", 13, 17), ("hd_folk15", 9, 11.5), ("hd_folk16", 15, 19), ("hd_folk12", 12.5, 15), ("hd_folk17", 9.5, 13.5), ("hd_folk18", 15.5, 19.5)):
    e = DAYS[n]; back = [q for q in e if q[0] <= b][-1][1:]; DAYS[n] = sorted([q for q in e if not a <= q[0] <= b] + [[a, "browse", STOPS[sum(map(ord, n)) % 5:] + STOPS[:sum(map(ord, n)) % 5]], [b, *back]], key=lambda q: q[0])
for i in range(1, 7): DAYS["hd_out%d" % i] = [[6.5, "post"], [round(18.5 + i * .1, 2), "fire", 191, 88], [21.8, "sleep", 191, 88]]
DAYS["hd_salvager"] = [[6.2, "work", 171, 21, 0], [11, "work", 171, 18, 0], [13, "work", 171, 22, 0], [19, "stroll", 132, 72, 4], [22, "lie", 47, 16, 2]]; DAYS["hd_weigher"] = [[6.6, "post"], [18.8, "stroll", 120, 72, 4], [21.8, "lie", 40, 16, 2]]
DAYS["hd_folk9"][0] = [6.8, "work", 38, 83, 6]; DAYS["hd_folk10"][0] = [6, "work", 27, 83, 6]                    # two who hoe the allotments
DAYS["hd_walburga"] = [[6, "post"], [22.5, "sleep", 191, 88]]
maplib.daily("bastion_halden", DAYS)

# ---------------------------------------------------------------- ways in and out
m.spawn("default", 171, 68); m.spawn("from_world", 201, 68); m.spawn("culvert", 182, 120); m.spawn("lift", *M["T"](0, -6)); m.spawn("shaft", 167, 58); m.spawn("count", *t(4, 9))
m.exit(W - 1, 62, 1, 12, "world", name="East road, to Eisenheim")
m.trigger("hd_gate_t", 176, 64, 2, 8, ["dialogue('hd_gate')"], **{"if": "not flag('hd_counted') and not flag('hd_gate_open')"})

if "--ascii" in sys.argv:
    b = m.blocked(); at = {(a["x"], a["y"]): "@" for a in m.actors}
    for j in range(0, H, 1): print("%3d %s" % (j, "".join(at.get((i, j), "#" if b[j][i] else {"asphalt": "=", "concrete_cracked": "-", "gravel": ":", "farmland": "f"}.get(m.fl[j][i], " ")) for i in range(W))))
m.seats((92, 84), (95, 84), prop="rg_chair"); m.seats((143, 85), (169, 60), name="Chair")       # the census clerks, the guard room, the gate
for p in m.props:                                                  # every lamp shade of the hall burns when it gets dark
    if p.get("prop", "").startswith("hd_") and "glow" in maplib.PROPS.get(p["prop"], {}): p.setdefault("lit", {})
m.save()
