"""Level P of the Weltkauf: the car park under it, where the Valets have moved three hundred and ten cars by ten centimetres every night since 2073.
Run: ~/tools/venv/bin/python tools/maps/weltkauf_deck.py      -> data/maps/weltkauf_deck.json (people, talk, quests: data/*/weltkauf.json; docs/ARCHITECTURE.md section 48)
Layout: one hall x 6-99, y 20-84; rows of bays along x, each five deep, with lanes of seven between them; pillars A B C D stand on the edge of the lanes. North of the hall: the round door of the strong room (x 68-71) behind pillar D (it is a map of its own, weltkauf_vault, built here too),
the machine room with the main switch (x 82-99, y 6-17), the Valets' own room (x 20-37, y 6-17). Stairs up to the mall in the north-west, the ramp up to the street in the south."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from kladivo_works import level, room, enclose, door, say, txt
import weltkauf_people
ALWAYS = {"from": 0, "to": 24}; DARK, LIT = "flag('wk_dark')", "not flag('wk_dark')"
m = level("weltkauf_deck", "Weltkauf, Level P", 106, 90, "concrete", "rhine_republics", music="dungeon_bunker", amb="cave_drips", cut_reach=26, ambient=[.37, .385, .39], dark=8, spawn_face=1, flora=False,
          first_enter=[txt("Level P", "It is dark, and it smells of wax.\n\nYou had expected wrecks. But they stand there as if somebody had bought them this morning: petrol, cream, orange, row behind row, with chrome in which you can see your own lamp. There is not a speck of dust on any of them.\n\nSomewhere at the back something rolls, quite softly, for about ten centimetres. Then a hand brake is pulled on.")])
m.rng = R = random.Random(310); P = m.prop
room(m, 6, 20, 99, 84, "asphalt")
room(m, 82, 6, 99, 17, "metal_plate"); room(m, 20, 6, 37, 17, "wood_planks")
enclose(m)
# ---------------------------------------------------------------- rows of bays
def lane_arrow(x, y, a): P("wk_arrow_%s_%s" % a, x, y, lint=False)
CARS = "abcde"; CASE = {}
KEEP = {("A", 2): "komet", ("C", 9): "van", ("D", 21): "empty"}
ROWS = [("A", 20, 1), ("B", 32, 0), ("B2", 37, 1), ("C", 49, 0), ("C2", 54, 1), ("D", 66, 0), ("D2", 71, 1)]         # first tile of the five, 1 = nose to the lane in the south
n = 0
for name, y, south in ROWS:
    for i in range(23):
        x = 20 + 3 * i
        if name == "A" and (62 <= x <= 76 or x >= 86): continue                         # kept free in front of the strong room and the machine room
        P("wk_bay_x", x, y, lint=False); n += 1; key = KEEP.get((name, i))
        if key == "komet":
            K = dict(id="wk_komet", name="Yellow Komet, DS-KA 44", lint=False)
            P("wk_komet_x", x, y, desc="Its lights are on. They have been on for a hundred and twenty-four years. Somebody is sitting at the wheel, very upright, with her seat belt on. One does not look for long.", lit=ALWAYS, **dict(K, **{"if": "quest('wk_komet') < 100"})); m.light(x + 1, y + 6, "#ffe2a0", 6, .9, .0, .7, **{"if": "quest('wk_komet') < 100"}); continue
        if key == "empty": continue
        if key == "van": P("wk_van_x", x, y, id="wk_van", dialogue="wk_van", name="Delivery van, HOLZ-HOFER", lint=False, desc="Row C, bay 212. A chair is painted on the side of it. A delivery note is stuck behind the wiper, and the Valets have laminated it."); continue
        if name == "D" and 14 <= i <= 16: continue
        r = R.random()
        if r < .10: continue
        if r < .34: P("wk_carcover_x", x, y, lint=False, name="A car under its cloth", desc=R.choice(("On the cloth there is a number, in chalk. Under it somebody has written: sleeps badly.", "The cloth has been washed. It smells of soap.", "One can see by the folds that it is tucked in every evening.")))
        else:
            d = dict(name="Car", lint=False, desc=R.choice(("Waxed. In the ashtray there is a toffee, still in its paper.", "On the back seat lies a coat, folded. The Valets have not touched it. They dust round it.", "Eleven kilometres on the clock. Three of them were the way here.", "A child has drawn a face in the window, from the inside. They clean only the outside.", "There is a note behind the windscreen wiper: PLEASE COME BACK. WE HAVE RUN OUT OF WAX.")))
            if R.random() < .09: m.container("wk_car_%s_x" % R.choice(CARS), x, y, loot="wk_trunk", lock=30, use=["add_num('wk_deck_theft', 1)", "karma_add(-1)", say("Somewhere a torch goes on. It waits. Then it goes off again.", "dim")], **d)
            else: P("wk_car_%s_x" % R.choice(CARS), x, y, **d)
P("wk_zebra_x", 9, 43, lint=False); P("wk_zebra_x", 9, 60, lint=False)
# pillars: one letter for each part of the hall, on the edge of the lanes
for k, x in enumerate((19, 37, 55, 73, 89)):
    for y in (30, 42, 47, 59, 64, 76): P("wk_deck_" + "abcd"[min(3, k)], x, y, lint=False, name="Pillar", desc="REMEMBER YOUR LETTER. They all did.") if m.free(x, y) else None
# lanes: arrows in white
for y in (27, 44, 61, 79):
    for x in (26, 46, 66, 86): P("wk_arrow_p_x", x, y, lint=False, name="Arrow") if y in (27, 61) else P("wk_arrow_n_x", x, y, lint=False, name="Arrow")
# ---------------------------------------------------------------- where one comes in
P("stairs_up", 8, 20, name="Up to the Weltkauf", id="wk_up", to="map:weltkauf_mall:from_deck", desc="Music comes down, a little too slowly."); m.spawn("default", 10, 24); m.spawn("from_mall", 10, 24)
P("wk_barrier_x", 8, 33, lint=False, name="Barrier", desc="PLEASE TAKE A TICKET. The boom goes up if one only looks as if one might have a car.", lit=ALWAYS); P("wk_valet_x", 14, 33, lint=False, name="The booth", desc="A hundred and ninety keys on hooks, and each of them knows its car. On the shelf there is a book with half tickets, one under the other, and every half is waiting for its other.", lit=ALWAYS)
P("w_vending", 7, 27, face="e", lint=False, id="wk_machine", dialogue="wk_machine", name="Ticket machine", desc="TAKE TICKET. The slot has been polished until it lost its edges.")
P("wk_trolleys_x", 13, 21, lint=False, name="Trolleys", desc="One Mark deposit. They know what is owed for each."); P("wk_bin", 17, 21, lint=False, name="Bin"); P("wk_board_x", 11, 39, lint=False, name="Price list", text="LEVEL P\n\nFirst hour . . . . . . . . 1.00\nEach further hour . . . . . .50\nDay maximum . . . . . . 1.00\nLost ticket . . . . . . day maximum\n\nTHE MANAGEMENT ACCEPTS NO LIABILITY FOR ARTICLES LEFT IN THE CAR.\n\n(Under it, by hand: WE DO.)", lit=ALWAYS)
P("wk_horn", 18, 46, name="Loudspeaker", desc="Down here they take off their caps when it speaks.", tannoy=True, lit=ALWAYS, lint=False, **{"if": LIT}); P("wk_horn", 60, 46, name="Loudspeaker", tannoy=True, lit=ALWAYS, lint=False, **{"if": LIT})
# the ramp
for x in range(40, 48): m.wl[85][x] = None; m.fl[85][x] = "asphalt"; m.fl[86][x] = "asphalt"
m.exit(40, 85, 8, 2, to="map:weltkauf:from_deck", label="Up the ramp"); m.spawn("from_ramp", 44, 82); P("wk_barrier_x", 42, 80, lint=False, name="Barrier", desc="EXIT. PLEASE INSERT PAID TICKET.", lit=ALWAYS)
m.trigger("wk_ticket1", 6, 29, 13, 3, ["dialogue('wk_barrier')"], **{"if": "not flag('wk_deck_ok') and not hostile_to_player('wk_valets')"})
m.trigger("wk_ticket2", 36, 77, 16, 2, ["dialogue('wk_barrier')"], **{"if": "not flag('wk_deck_ok') and not hostile_to_player('wk_valets')"})
m.trigger("wk_ticket3", 19, 25, 2, 7, ["dialogue('wk_barrier')"], **{"if": "not flag('wk_deck_ok') and not hostile_to_player('wk_valets')"})
# ---------------------------------------------------------------- the Valets' room
door(m, 28, 18, "metal", floor="concrete", name="Staff", desc="STAFF. PLEASE WIPE YOUR FEET. They mean it."); m.fl[19][28] = "concrete"; m.wl[19][28] = None
for i in range(4): P("wk_bunk_x", 21 + 3 * i, 6, lint=False, name="Bunk bed", desc="A sheet pulled tight enough to bounce a coin on. Over each bed hangs a photograph of a car.")
P("wk_kitchen_x", 33, 6, lint=False, name="Kitchen", station="cooking", desc="A show kitchen that never got as far as the show."); P("wk_dining", 32, 11, lint=False, name="Table", desc="Nineteen cups, upside down, in a row."); P("workbench", 21, 15, name="Workbench", face="n", lint=False, desc="Wax, leather, tooth brushes, and a tyre gauge in a velvet box.", station="workbench"); m.container("locker", 20, 11, loot="bk_supply_t2", name="Spare bulbs", desc="Sixty-one burnt-out headlamp bulbs, each in cotton wool, each with a date. And two new ones.", lock=35); P("shelf", 37, 15, 0, face="w", name="Gloves", desc="White, darned, in pairs.")
P("lamp_floor", 31, 15); m.light(28, 12, "#ffcf98", 7, .8, .02, 3.0, **{"if": LIT})
# ---------------------------------------------------------------- the strong room
for x in range(68, 72): m.wl[19][x] = None; m.fl[19][x] = "asphalt"
m.block(68, 19, 4, 1, 1)
V = dict(lint=False, name="Strong room", desc="STADTSPARKASSE, WELTKAUF BRANCH. As round as the moon and as thick as an arm is long. It has been shut since ten to eight.")
P("wk_vault_x", 68, 19, id="wk_vault", to="map:weltkauf_vault:default", **dict(V, **{"if": "flag('wk_vault_open')"})); P("wk_vault_x", 68, 19, id="wk_vault_shut", dialogue="wk_vaultdoor", **dict(V, **{"if": "not flag('wk_vault_open')"}))
P("wk_van_y", 68, 21, lint=False, name="A van, badly parked", desc="Across three bays. PLEASE NOTE: THIS VEHICLE WILL BE TOWED. The note is from 2074.", **{"if": "not flag('wk_van_gone')"})
m.light(70, 22, "#bfe0ff", 5, .6, .1, 2.6, **{"if": LIT})
m.spawn("from_vault", 66, 24)
# ---------------------------------------------------------------- the machine room
door(m, 90, 18, "metal", floor="concrete", name="Machine room", desc="A yellow door. HUM ALONG IF YOU LIKE, somebody has written on it, a long time ago.", lock=30); m.fl[19][90] = "concrete"; m.wl[19][90] = None
P("wk_switch_x", 88, 6, lint=False, id="wk_switch", dialogue="wk_mainswitch", name="Main switch", desc="A lever as long as an arm, painted red. IN CASE OF POWER FAILURE ALL GATES WILL OPEN.", lit=ALWAYS, **{"if": LIT}); P("wk_switch_x", 88, 6, lint=False, id="wk_switch_off", dialogue="wk_mainswitch", name="Main switch", desc="Down.", **{"if": DARK})
for x in (83, 93, 96): P("transformer", x, 7, lint=False, name="Transformer", desc="Warm, like an animal.")
P("generator", 84, 12, lint=False, name="The machine", desc="It has run since the first of March 2071. They oil it on Sundays and tell it what the week was like.", lit=ALWAYS); P("generator", 95, 12, lint=False, name="The second machine", desc="It has been standing still since 2120. They oil it too, so that it does not feel it."); P("shelf", 99, 9, 1, face="w", name="Oil", desc="Forty cans. Thirty-eight are empty."); m.container("crate", 98, 16, loot="bk_supply_t2", name="Fuses"); P("console", 82, 15, 0, face="e", lint=False, name="Gauges", desc="All of them in the green. Somebody has gone over the green with a brush.")
m.light(89, 9, "#ffb070", 6, .8, .04, 2.2, **{"if": LIT}); m.light(97, 10, "#ff6a48", 4, .5, .3, 1.8)
# ---------------------------------------------------------------- the far corner: nobody moves the cars here any more
for x, y in ((84, 79), (90, 78), (94, 82), (92, 74), (96, 77)): m.blob(x, y, 2.4, "mud"); P("water_puddle", x, y, lint=False, name="Water", desc="It comes up through the drain. It is not deep. Not everywhere.")
for x, y, k in ((91, 78, "w_wreck_sedan"), (95, 72, "w_wreck_burnt"), (86, 80, "w_wreck_flipped")): P(k, x, y, lint=False, name="Towed", desc="Without its wheels, without its seats. Beside it lies a wheel brace, and beside that a hand.") if m.free(x, y) else None
P("bone_pile", 97, 80, name="Bones", solid=False); P("wk_barricade_y", 82, 77, lint=False, name="Barrier", desc="LEVEL P, PART D2: CLOSED FOR CLEANING. Since the winter of '66.")
m.container("corpse_bag", 98, 75, items=[["ammo_shells", 8], ["coin", 34], ["junk_cigarettes", 1]], name="One of the Hunters", desc="He had a price tag on. Somebody has added something to it with a claw.")
m.light(93, 79, "#8ab0a0", 5, .35, .3, 1.5)
# lamps: one in each lane that burns, one that would like to
for x, y, f in ((12, 25, .0), (24, 29, .0), (48, 29, .25), (78, 29, .0), (24, 46, .2), (44, 46, .0), (66, 46, .0), (88, 46, .3), (14, 56, .0), (34, 63, .0), (56, 63, .3), (78, 63, .0), (44, 79, .0), (22, 79, .0), (64, 79, .4)): m.light(x, y, "#dfe8d0", 7, .62, f, 3.2, **{"if": LIT})
m.zone("wk_deck_staff", 20, 6, 18, 12, name="Staff room", indoor=True, ambient=[.45, .42, .37]); m.zone("wk_deck_power", 82, 6, 18, 12, name="Machine room", indoor=True, ambient=[.30, .28, .25]); m.zone("wk_deck_dark", 0, 0, 106, 90, name="Weltkauf, Level P", indoor=True, ambient=[.09, .095, .10], amb_if=DARK)
weltkauf_people.deck(m, dict(DARK=DARK, LIT=LIT))
m.meta["tannoy"] = dict(weltkauf_people.VOICE, lines=weltkauf_people.VOICE["lines"][1:3] + weltkauf_people.VOICE["lines"][:1])
m.meta["patrols"] = weltkauf_people.DECKROUNDS
# ================================================================ behind the round door
v = level("weltkauf_vault", "Strong room", 22, 20, "concrete", "rhine_republics", music="dungeon_bunker", amb="cave_drips", ambient=[.40, .39, .35], dark=6, spawn_face=5, flora=False)
v.rng = random.Random(41); room(v, 4, 4, 17, 15, "tiles_dark"); enclose(v)
for x in (4, 8, 12): v.prop("wk_boxes_x", x, 4, lint=False, name="Safe deposit boxes", desc="Two hundred doors as big as a hand. Behind some of them there are love letters, and behind one a tooth.")
for y, k in ((6, "The lower row. Somebody began on it with a spoon."), (10, "KRANZ, E. Two hundred Marks for a yellow dress, and a lock of hair in tissue paper.")): v.container("wk_boxes_y", 4, y, loot="wk_vault_box", lock=45, lint=False, name="Safe deposit boxes", desc=k)
v.container("wk_cash", 9, 8, loot="wk_vault", lint=False, name="The takings of the last day", desc="Forty-one thousand Marks in bundles. They are good for lighting a stove. What lies under them is good for more.")
v.container("safe", 17, 5, items=[["wk_pricer", 1], ["ammo_nail", 60]], lock=60, id="wk_opening", name="Opening day", desc="On it a brass plate: FOR OUR HUNDREDTH ANNIVERSARY. That was in 2171. Nobody had the key any more.")
v.prop("desk", 13, 11, name="Counting table", desc="A till roll eleven metres long. It comes out right.", lint=False); v.prop("chair", 13, 10, view=True, solid=False, face="s", lint=False); v.prop("lamp_floor", 16, 12)
v.exit(8, 15, 4, 1, to="map:weltkauf_deck:from_vault", label="Out through the round door")
v.spawn("default", 10, 13); v.light(10, 9, "#ffd890", 8, .9, .02, 2.8)
if __name__ == "__main__":
    print("weltkauf_vault", "OK" if v.validate() else "HAS PROBLEMS"); v.save()
    ok = m.validate(); m.save(); print("weltkauf_deck", "OK" if ok else "HAS PROBLEMS", len(m.props), "props", len(m.actors), "actors", n, "bays")
