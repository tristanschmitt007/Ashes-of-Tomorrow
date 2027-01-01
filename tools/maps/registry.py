"""The Registry behind the First Door: Cold Hall A, the Voice Room, the clerks' gallery, the Ledger hall with the Proof Press,
and the Session Hall behind the Second Door, where the main quest ends (docs/STORY.md section 6, docs/ARCHITECTURE.md section 25).
Run: python tools/maps/registry.py      -> data/maps/registry.json
num('reg_end') is what was decided (1 to 8, data/dialogues/registry.json); the map is entered again afterwards and the people
of that ending stand in the hall. The First Door then leads up and to the ending screen.
"""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from e2 import level, room, enclose, door, say, txt, LAMP_COLD, GLOW_GREEN

ICE = dict(color="#9fdcff", r=4.2, e=.62, flicker=.05, z=1.5, always=True)
WARM = dict(color="#ffcf8a", r=5.0, e=.85, flicker=.03, z=1.6)
DAY = dict(color="#ffe4b8", r=6.5, e=1.0, flicker=.03, z=2.8, always=True)      # the hall lights, on again after the town got up
WOKEN = "num('reg_end') == 1 or num('reg_end') == 2 or num('reg_end') == 6 or num('reg_end') == 8"
EMPTY = [
    "The drawers stand open. The sheets are still cold, and each has the shape of somebody in it.\n\nThe tags have been turned over. On the back, in the square hand: COLLECTED.",
    "Twelve drawers, twelve tags, nobody.\n\nOne of them has been made up again with the corners folded in. Somebody was brought up properly.",
    "The lights behind the panes are off. Meltwater runs down the enamel and along the floor to the grating.\n\nIt is the first time in this hall that you hear something drip.",
    "COLLECTED. COLLECTED. COLLECTED. The last tag says COLLECTED, UNDER PROTEST.\n\nYou can think of three people that might be.",
    "Empty. In the lowest drawer lies a wooden horse with three legs.\n\nIts owner has already been back for it once and been called away.",
]
TAGS = [
    "ALBERS, M. BAKER. IN KEEPING. / ALBERS, T. AGED 6. IN KEEPING. / BARTH, H. MIDWIFE. IN KEEPING.\n\nSomebody has hung the child's tag lower than the others, where a child could read it.",
    "BRUHN, O. ROOFER. / DIETZ, A. / DIETZ, F. / DIETZ, R. BROTHERS, WELL DIGGERS. IN KEEPING.\n\nThree drawers side by side. They asked to be registered together, says a note in the corner, and the request was granted.",
    "EBERT, L. SCHOOLTEACHER. IN KEEPING.\n\nOn the back of her tag, in the same square hand: SPOKE WHILE BEING CARRIED. ASKED WHO HAD THE CHILDREN. WAS TOLD.",
    "FALK, G. / FALK, I. / FENDRICH, P. RADIO WATCH. IN KEEPING.\n\nFendrich still has the headphones round his neck. You can see the cable through the ice.",
    "GRABOW, E. POTATOES. IN KEEPING.\n\nThat is what it says. One hundred and twenty-four years of forms, and the Registrar has put down what a man would have answered if you had asked him.",
    "HALLAS, DR. PHYSICIAN. IN KEEPING.\n\nHer hands are folded over a stethoscope. The tag says EFFECTS: ONE, NOT SURRENDERED.",
    "HARTMANN, J. / HARTMANN, S. MARRIED 13 OCTOBER 2197. IN KEEPING.\n\nThe two drawers share a hinge. Nobody ordered that.",
    "JANSEN, W. PUMP HOUSE, NIGHT SHIFT. IN KEEPING.\n\nHe was the first. He drank the water he was guarding.",
    "KLUGE, B. / KLUGE, N. / KOLB, V. COUNCIL. IN KEEPING.\n\nKolb is frowning. She frowned at every council meeting you ever sat through, and it turns out she does it asleep.",
    "LEHNERT, K. GATE WATCH. IN KEEPING.\n\nYour relief. He should have come up the ladder at four that morning. You waited for him.",
    "MOLL, A. / MOLL, C. / MOLL, D. / MOLL, E. IN KEEPING.\n\nFour of the seven Moll children. The other three are one drawer up.",
    "NIEHAUS, F. SMITH. IN KEEPING. / NOWAK, R. CARTER. IN KEEPING.\n\nNowak owes Niehaus for a wheel. They have been lying next to each other over it for months.",
    "PAULI, G. / PETERS, H. / QUANDT, L. GRAVEDIGGER. IN KEEPING.\n\nQuandt's tag has a second line. NO CURRENT DUTIES.",
    "RIEDEL, M. SCHOOLGIRL, AGED 11. IN KEEPING.\n\nShe is smiling. A pencil is frozen to her sleeve.",
    "SAUER, E. COUNCIL. HOLDER OF KEYS. IN KEEPING.\n\nThe keys are there too, in a paper envelope, with a receipt.",
    "TIETZ, U. / ULRICH, S. / VOGT, H. HERDSMAN. IN KEEPING.\n\nVogt's tag carries a remark. ASKED THAT THE GOATS BE SEEN TO. THE GOATS HAVE BEEN SEEN TO.",
    "WEAVER, A. / WEAVER, J. / WEAVER, P. CHILDREN. IN KEEPING.\n\nTheir mother's drawer is beside theirs. The Registrar has turned her so that she lies facing them.",
]

PRESS = dict(color="#a8d8a0", r=6.5, e=.75, flicker=.06, z=2.9)

def registry():
    m = level("registry", "The Registry", 46, 76, "bunker", music="dungeon_deep", amb="bunker_hum",
              ambient=[.27, .30, .36], dark=14, spawn_face=6, own_talk=True,
              first_enter=["set_flag('a38_door_seen')", txt("Behind the First Door", "The great door swings half shut behind you and stops there, as if it had thought better of it.\n\nIt is very cold and very clean. The dark ahead is full of small blue windows, row over row, and from all of them together comes a sound like a great many people breathing slowly.\n\nSomewhere further in, a telephone is ringing.")])
    # ---- floors
    room(m, 19, 67, 26, 71, "concrete")                 # inside the First Door
    room(m, 7, 43, 38, 65, "metal_plate"); room(m, 20, 43, 25, 65, "tiles_clinic")      # Cold Hall A
    room(m, 21, 66, 24, 66, "concrete")
    room(m, 21, 28, 24, 41, "tiles_dark"); room(m, 21, 42, 24, 42, "tiles_dark")        # corridor
    room(m, 7, 29, 19, 40, "wood_planks")               # Voice Room
    room(m, 26, 29, 38, 40, "tiles_dark")               # the clerks' gallery
    room(m, 7, 17, 15, 26, "metal_plate")               # the Press
    room(m, 17, 17, 38, 26, "tiles_dark"); room(m, 21, 17, 24, 26, "carpet_red")        # the Ledger
    room(m, 10, 3, 35, 15, "wood_planks"); room(m, 15, 5, 31, 13, "carpet_red")         # Session Hall
    enclose(m)
    # the flooded stairs: Halls B and C
    m.fill(33, 43, 6, 3, "water")
    # ---- doors
    door(m, 20, 34, "wood", floor="wood_planks", name="Voice Room", desc="VOICE ROOM. CALLS ARE LIMITED TO THREE MINUTES.")
    door(m, 25, 34, "metal", floor="tiles_dark", name="Clerks' gallery", desc="CLERKS. NO ADMITTANCE WITHOUT A PENCIL.")
    door(m, 22, 27, "office", floor="wood_planks", id="reg_second_door", name="The Second Door", desc="A door of an ordinary size, painted office green. There is nothing on it at all, not even a number. That was the joke the staff made about it.")
    door(m, 16, 21, "blast", floor="metal_plate", name="Pressroom", desc="PRESSROOM. THE OPERATOR REMAINS OUTSIDE THE YELLOW LINE.")
    door(m, 22, 16, "office", floor="wood_planks", name="Session Hall", desc="SESSION HALL. Someone has polished the handle.")
    # ---- inside the First Door
    m.prop("blast_door_big_open", 21, 71, id="reg_first_door", name="The First Door", dialogue="reg_leave", desc="Layered steel, open by the width of a wagon. Behind it lies the way up.")
    m.light(22, 69, color="#fff0c8", r=6, e=.8, flicker=.04, z=3.0); m.prop("notice_board", 19, 67, name="House rules", text="TO ALL STAFF OF THE REGISTRY\n\n1. Voices are to be kept down. They can hear you. (They cannot. Keep your voice down anyway.)\n2. A tag may be read. A tag may not be removed.\n3. Drawer 212 is NOT to be used for lunch.\n4. Anyone who counts the drawers aloud will be asked to stop. The Registrar does not need help.\n5. The green door is an ordinary door. Please stop asking.")
    # ---- Cold Hall A: eighteen banks of twelve
    n = 0
    asleep, up = {"if": "not (%s)" % WOKEN}, {"if": WOKEN}
    for j, y in enumerate((47, 53, 59)):
        for i, x in enumerate((9, 12, 15, 28, 31, 34)):
            k = "rg_drawers" if (i + j) % 2 == 0 else "rg_drawers_b"; w = k.replace("drawers", "drawers_woken")
            if (i, j) == (2, 2):
                m.prop(k, x, y, id="reg_brandt", name="Drawers, B", dialogue="reg_brandt", desc="BRANDT, J. CLOCKMAKER. IN KEEPING.", light=dict(ICE), **asleep)
                m.prop(w, x, y, name="Drawers, B", text="BRANDT, J. CLOCKMAKER.\n\nThe drawer is empty. IN KEEPING has been struck out with a ruler, and beside it, in the square hand: LEFT ON FOOT. LATE FOR WORK.", light=dict(DAY), **up)
            else:
                m.prop(k, x, y, name="Drawers", text=TAGS[n % len(TAGS)], light=dict(ICE) if i in (1, 2, 3, 4) else None, **asleep)
                m.prop(w, x, y, name="Drawers", text=EMPTY[n % len(EMPTY)], light=dict(DAY) if i in (1, 2, 3, 4) else None, **up); n += 1
    for p in m.props:
        if p.get("light", 0) is None: del p["light"]
    m.prop("rg_drawer_open", 26, 45, id="reg_212", name="Drawer 212", dialogue="reg_212", desc="An open drawer, made up and empty. There is a tag on the handle.", light=dict(ICE, r=3.0))
    for x, y in ((19, 65), (26, 65), (19, 50), (26, 56), (7, 56), (38, 56)): m.prop("lamp_bunker", x, y, light=dict(LAMP_COLD, r=5))
    m.prop("stairs_down", 35, 44, name="Stairs to Halls B and C", solid=True, text="HALL B. HALL C.\n\nBlack water stands three steps below the edge and does not move. A chain hangs across, and on the chain a tag in the square hand:\n\nFAILURE OF 2 MARCH 2140. FOUR HUNDRED AND SIX PERSONS. NOT IN KEEPING.\n\nUnderneath, much smaller, in the same hand: THE REGISTRAR REGRETS. IT HAS KEPT THE LIGHTS ON.", light=dict(color="#5fb0c8", r=4, e=.6, flicker=.3, z=.2, always=True))
    m.prop("pipe_cluster", 8, 43); m.prop("vent", 11, 43); m.prop("server_rack", 14, 43); m.prop("server_rack", 15, 43); m.prop("console", 29, 43, id="reg_temp", name="Hall control", text="COLD HALL A\nTEMPERATURE: AS ORDERED\nPERSONS IN KEEPING: 211\nPERSONS EXPECTED: 212\nPERSONS COUNTED: 213\n\nTHE DISCREPANCY HAS BEEN NOTED 11 TIMES.")
    # ---- the Voice Room
    for i in range(10):
        x = 8 + i; no = 206 + i
        if no == 213: m.prop("rg_cabin_213", x, 29, id="reg_cabin", name="Cabin 213", dialogue="reg_voice", desc="The folding door stands open and the light is on. The telephone is ringing: twice, and then it waits.", light=dict(WARM, r=4.4, always=True))
        else: m.prop("rg_cabin" if i % 2 else "rg_cabin_b", x, 29, name="Cabin %d" % no, desc=("The line hums. Behind the hum somebody is asleep." if i % 3 else "OUT OF ORDER, says a card in the window. The card is older than you are."))
    m.prop("bench", 9, 34); m.prop("bench", 13, 34); m.prop("bench", 9, 37); m.prop("bench", 13, 37); m.prop("lamp_floor", 18, 38, light=dict(WARM)); m.prop("lamp_floor", 7, 32, light=dict(WARM, r=4))
    m.prop("desk", 16, 40, name="Exchange", text="VOICE ROOM, EXCHANGE\n\nThe operator's book is open. For 124 years there are no calls in it. Then, on 14 October 2197, a new hand begins, square and even:\n\n03:41  CABIN 213 ASKS WHAT DAY IT IS. WAS TOLD.\n03:42  CABIN 213 ASKS AGAIN.\n09:10  CABIN 213 ASKS TO SPEAK TO ITSELF. THERE IS NO FORM FOR THIS. CONNECTED.\n\nAfter that the calls stop being numbered.")
    m.light(10, 22, **PRESS)
    m.light(11, 35, color="#ffcf8a", r=7, e=.55, flicker=.02, z=2.9)
    # ---- the clerks' gallery: a paper copy of everything
    for x in (26, 28, 30, 32, 34, 36): m.prop("rg_files", x, 29, name="Paper copy", desc="Files to the ceiling, in the order in which things happened. The Registrar prints everything once.")
    for x in (28, 30): m.prop("rg_files", x, 33, name="Paper copy", desc="CORRESPONDENCE, INTERNAL. The last hundred shelves are one voice writing to itself, and answering, politely.")
    m.prop("rg_files", 34, 33, id="reg_file_am", name="Files: AMENDMENTS", dialogue="reg_file_am", desc="AMENDMENTS, 2071 to date. One folder. It is newer than everything round it.")
    m.prop("rg_files", 36, 33, id="reg_file_deaths", name="Files: CERTIFICATES", dialogue="reg_file_deaths", desc="CERTIFICATES OF DEATH, STAFF AND CORRESPONDENTS.")
    m.prop("printer_terminal", 37, 38, id="reg_vigil", name="Clerk's terminal", dialogue="reg_vigil", desc="A keyboard, a green screen, and a chair nobody has sat in for 124 years. The cursor stops blinking when you come near."); m.prop("chair", 37, 39)
    m.prop("rg_clerk", 27, 38, name="Clerk's desk", text="Under the blotter lies a sheet that was never filed:\n\nDRAFT. NOT SENT.\n\nTo the Standing Committee: The Registrar has counted the persons of Eisenheim every night for 124 years. It has counted births on 611 occasions. It begs to report that it now looks forward to 03:17.\n\nThe last line is struck out twice and written again underneath.", light=dict(GLOW_GREEN))
    m.container("safe", 38, 31, r=1, items=[["medkit", 2], ["stim", 2], ["antirad", 1], ["ammo_9mm", 30]], lock=45, name="Staff safe"); m.prop("lamp_floor", 26, 36, light=dict(WARM)); m.prop("lamp_floor", 33, 40, light=dict(WARM, r=5)); m.prop("lamp_floor", 32, 34, light=dict(WARM, r=5)); m.prop("lamp_floor", 38, 35, light=dict(WARM, r=5)); m.light(31, 31, **dict(LAMP_COLD, r=6)); m.light(36, 31, **dict(LAMP_COLD, r=6))
    # ---- corridor
    m.prop("wall_clock_post", 21, 30, name="Corridor clock", desc="The first clock you have seen in months that is running. It is exactly right, and you have no way of knowing how you know."); m.prop("bench", 24, 36, 1, name="Waiting bench", desc="WITNESSES, says the plate. It is worn in one place, as if somebody had sat here and listened for the door.")
    m.light(22, 38, **dict(LAMP_COLD, r=5)); m.light(22, 30, color="#d8ffd0", r=4.5, e=.8, flicker=.02, z=2.2)
    # ---- the Ledger
    for x in (17, 19, 26, 28, 30, 32, 34, 36): m.prop("rg_ledger", x, 17, name="The Ledger", desc="Drawers of black glass, each with a brass plate and a card. MINISTERIALRAT. GENERALMAJOR. DONOR, FIRST CLASS. AND FAMILY.")
    for x in (27, 30, 33): m.prop("rg_ledger", x, 21, name="The Ledger", desc="A drawer stands a finger open. Inside is no person, only a slip of black glass, warm. When you lean close it draws breath to speak.")
    m.prop("console", 36, 25, id="reg_ledger_desk", name="Ledger index", text="THE LEDGER\nENTRIES: 11,400\nAWAKE: 12\nVESSELS REGISTERED: 11,188\nVESSELS REQUIRED: 11,400\n\nAMENDMENT 1: THE COUNT IS DECLARED COMPLETE AT ITS PRESENT FIGURE.\nSTATUS: PENDING, HEARING CALLED.\n\nFIRST PRINT RUN, ON SIGNATURE: 211. LIST ATTACHED.\n\nThe list has two columns. On the left are names you do not know. On the right is your town.")
    m.prop("lamp_floor", 20, 25, light=dict(WARM, r=4.5)); m.prop("lamp_floor", 26, 25, light=dict(WARM, r=4.5)); m.light(33, 19, color="#8fd8f0", r=6, e=.7, flicker=.1, z=1.6, always=True); m.light(29, 19, color="#8fd8f0", r=6, e=.6, flicker=.1, z=1.6, always=True); m.prop("lamp_floor", 38, 22, light=dict(WARM, r=5))
    m.trigger("reg_second", 21, 24, 4, 3, ["quest_set('main_second_door', maxi(quest('main_second_door'), 20))", say("The green door opens for the seals in your pack before you touch it. Behind it the air is warm, and smells of floor polish.", "quest")])
    # ---- the Press
    m.prop("rg_press", 9, 19, id="reg_press", name="The Proof Press", dialogue="reg_press", desc="A bed of type under a lid of type. It closes over a sleeper like a book.", light=dict(color="#7dffa0", r=3.4, e=.5, flicker=.1, z=1.0, always=True))
    m.prop("fuse_box", 7, 25, 1, id="reg_press_power", name="Press supply", dialogue="reg_press", desc="A cabinet with a glass front. PRESSROOM, MAIN. USHERS, CHARGING."); m.prop("specimen_tank", 13, 17, name="Ink", desc="It is not ink.", light=dict(color="#5affb0", r=3, e=.45, flicker=.05, z=1.2, always=True)); m.prop("pipe_cluster", 13, 25); m.prop("corpse_bag", 10, 24, name="A long parcel", desc="A proof that did not take. There is a tag on it, and on the tag a name, and under the name a second name, and both are struck out."); m.prop("lamp_bunker", 14, 23, light=dict(color="#ff8a60", r=4.5, e=.6, flicker=.2, z=2.2))
    # ---- the Session Hall
    for i in range(12): m.prop("rg_chair", 17 + i, 5, name="A chair of the Committee", desc=("CHAIR. DR. W. ADELUNG. The leather is worn. Nobody has ever sat in it." if i == 5 else "An empty chair behind a microphone. The microphone is breathing."))
    for i in range(4): m.prop("rg_table", 17 + i * 3, 6, name="The Committee's table", desc="Twelve microphones, twelve blotters, twelve sharpened pencils.", light=dict(WARM, r=4.4, e=.8, z=1.3, always=True))
    m.prop("rg_chair_chief", 12, 9, 1, face="+x", id="reg_chair", name="The thirteenth chair", dialogue="a38_hearing", desc="A high-backed chair at the head of the room, with a small brass plate: PRESIDING.", light=dict(WARM, r=3.6, always=True))
    m.prop("rg_clerk", 31, 9, id="reg_clerk", name="The clerk's desk", desc="A green screen, three round sockets, and a telephone with its receiver off the hook. Somebody at the other end is listening.", light=dict(GLOW_GREEN))
    for x in (17, 20, 25, 28): m.prop("bench", x, 12, view=True, name="Gallery", desc="Benches for the public. There has never been any.")
    for x, y in ((10, 3), (35, 3), (10, 15), (35, 15)): m.prop("lamp_floor", x, y, light=dict(WARM, r=5.5))
    for x in (18, 27): m.light(x, 10, color="#ffd9a0", r=7, e=.7, flicker=.02, z=2.6)
    ush = {"if": "num('reg_end') == 0 or num('reg_end') == 7"}
    m.actor("reg_usher", 19, 14, id="reg_usher_a", face=6, **ush); m.actor("reg_usher", 26, 14, id="reg_usher_b", face=6, **ush)
    # ---- afterwards
    def after(k, *who):
        for tpl, x, y, f, extra in who: m.actor(tpl, x, y, face=f, **dict(extra, **{"if": k}))
    woken = "num('reg_end') == 1 or num('reg_end') == 2 or num('reg_end') == 6"
    P = lambda i, n, **k: dict(id=i, name=n, dialogue="reg_woken", **k)
    after(woken, ("reg_townsman", 21, 56, 2, P("reg_a_brandt", "Josef Brandt")), ("reg_townswoman", 24, 61, 2, P("reg_a_sauer", "Elke Sauer")), ("reg_townsman", 20, 62, 0, P("reg_a_lehnert", "Karl Lehnert")),
          ("reg_townswoman", 23, 50, 2, P("reg_a_hallas", "Dr. Hallas")), ("reg_townsman", 11, 50, 4, P("reg_a_dietz", "Rolf Dietz")), ("reg_townswoman", 30, 56, 2, P("reg_a_ebert", "Lotte Ebert")),
          ("reg_child", 29, 57, 6, P("reg_a_riedel", "Mia Riedel")), ("reg_child", 31, 57, 5, P("reg_a_weaver", "Paul Weaver")), ("reg_townsman", 33, 50, 4, P("reg_a_grabow", "Emil Grabow")), ("reg_townswoman", 14, 56, 0, P("reg_a_moll", "Anna Moll")),
          ("reg_townsman", 25, 65, 6, P("reg_a_jansen", "Willi Jansen")), ("reg_townswoman", 20, 46, 2, P("reg_a_hartmann", "Sanne Hartmann")), ("reg_townsman", 21, 45, 2, P("reg_a_hartmann2", "Jonas Hartmann")))
    G = lambda i, n: dict(id=i, name=n, dialogue="reg_guests")
    after("num('reg_end') == 3", ("reg_soldier", 21, 64, 2, G("reg_g31", "Directorate Officer")), ("reg_soldier", 24, 64, 2, G("reg_g32", "Directorate Guard")), ("reg_soldier", 20, 55, 0, G("reg_g33", "Directorate Guard")), ("reg_soldier", 25, 55, 4, G("reg_g34", "Directorate Guard")), ("reg_soldier", 22, 45, 2, G("reg_g35", "Census Clerk")))
    after("num('reg_end') == 4", ("reg_pilgrim", 22, 63, 2, G("reg_g41", "Bearer of the Flame")), ("reg_pilgrim", 21, 58, 2, G("reg_g42", "Child of Ash")), ("reg_pilgrim", 24, 57, 2, G("reg_g43", "Child of Ash")), ("reg_pilgrim", 22, 51, 6, G("reg_g44", "Child of Ash")), ("reg_pilgrim", 23, 47, 6, G("reg_g45", "Child of Ash")))
    after("num('reg_end') == 5", ("reg_reader", 22, 63, 2, G("reg_g51", "Archive Reader")), ("reg_reader", 20, 57, 4, G("reg_g52", "Archive Reader")), ("reg_reader", 25, 51, 0, G("reg_g53", "Archive Copyist")))
    after("num('reg_end') == 8", ("reg_townsman", 21, 56, 2, G("reg_g81", "Josef Brandt")), ("reg_townswoman", 24, 61, 2, G("reg_g82", "Elke Sauer")), ("reg_townsman", 20, 62, 2, G("reg_g83", "Karl Lehnert")), ("reg_townswoman", 23, 50, 2, G("reg_g84", "Dr. Hallas")), ("reg_townsman", 11, 50, 4, G("reg_g85", "Rolf Dietz")))
    after("num('reg_end') == 9", ("reg_scrapper", 21, 63, 2, G("reg_g91", "Scrap King Foreman")), ("reg_scrapper", 24, 57, 4, G("reg_g92", "Scrap King Hauler")), ("reg_scrapper", 18, 51, 4, G("reg_g93", "Scrap King Hauler")), ("reg_scrapper", 27, 50, 0, G("reg_g94", "Scrap King Hauler")))
    # ---- spawns
    m.spawn("default", 22, 69); m.spawn("chair", 14, 9); m.spawn("hall", 22, 47)
    m.seats((16, 39), name="Chair"); m.seats((27, 37), (31, 8), prop="rg_chair", name="Clerk's chair")
    return m.save()

if __name__ == "__main__":
    print("registry", "OK" if registry() else "HAS PROBLEMS")
