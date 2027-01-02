"""Who lives in the Weltkauf, where they stand, and what they do all day (used by weltkauf_mall.py, weltkauf.py, weltkauf_deck.py, weltkauf_office.py).
Who they are: data/actors/weltkauf.json; what they say: data/dialogues/weltkauf.json."""
from maplib import daily
X, Y = (8, 20, 32, 44), (8, 18, 28, 38, 48)                   # the show rooms of Furniture
def rm(c, r, dx, dy): return X[c] + dx, Y[r] + dy

def mall(m, c):
    A = m.actor; day = {}
    def who(tpl, x, y, days=None, **kw):
        kw.setdefault("id", tpl); A(tpl, x, y, **kw)
        if days: day[kw["id"]] = days
    def bed(h, c_, r, n=0): return [h, "sleep", *rm(c_, r, 3, 1), n]
    IN = {"if": "not flag('wk_open')"}                       # those who stand outside once the gates are open (outside() below)
    # ---- Furniture
    who("wk_ottilie", *rm(0, 0, 3, 5), [[7, "stand", 34, 50, 2], [10, "seat", *rm(0, 0, 3, 1)], [12, "seat", *rm(2, 1, 2, 3)], [13, "seat", *rm(0, 0, 3, 1)], [22, "sleep", *rm(0, 1, 3, 1), 0]], face=2, **IN)
    who("wk_wiebke", *rm(3, 0, 4, 4), [[6, "work", *rm(2, 0, 3, 2), 6], [9, "stand", *rm(3, 0, 4, 4), 6], [12, "seat", *rm(2, 1, 2, 3)], [13, "stand", 27, 17, 6], [18, "seat", *rm(0, 2, 5, 2)], [22, "stand", *rm(3, 0, 4, 4), 6]], face=2)
    who("wk_jorn", *rm(0, 2, 6, 5), [[7, "stroll", 29, 47, 6], [12, "seat", *rm(2, 1, 5, 3)], [13, "seat", *rm(0, 2, 3, 1)], [22, "seat", *rm(0, 2, 5, 2)]], face=0)
    who("wk_hkid1", *rm(1, 2, 3, 4), [[7, "stand", *rm(1, 2, 3, 4), 1], [13, "stroll", 30, 27, 7], [20, "sleep", *rm(3, 0, 2, 1), 0]], scale=.66, face=1, **IN)
    who("wk_hkid2", *rm(1, 2, 5, 4), [[7, "stand", *rm(1, 2, 5, 4), 3], [13, "stroll", 42, 27, 6], [20, "sleep", *rm(3, 0, 5, 1), 0]], scale=.62, face=3, **IN)
    who("wk_teacher", *rm(1, 2, 4, 6), [[7, "stand", *rm(1, 2, 4, 6), 6], [13, "seat", *rm(3, 2, 5, 3)], [17, "seat", *rm(1, 1, 3, 1)], [21.5, "sleep", *rm(1, 2, 2, 1), 0]], face=6, **IN)
    who("wk_ida", *rm(1, 0, 6, 5), [[7, "work", *rm(1, 3, 3, 2), 6], [11, "stand", *rm(1, 0, 6, 5), 4], [15, "stand", 28, 13, 4], [19, "seat", *rm(1, 1, 3, 1)], [22, "sleep", *rm(2, 2, 3, 1), 1]], face=4)
    who("wk_moritz", *rm(1, 0, 6, 3), [[7, "work", 23, 52, 2], [11, "stand", *rm(1, 0, 6, 3), 4], [15, "stand", 29, 13, 4], [19, "seat", *rm(1, 1, 3, 1)], [22, "sleep", *rm(0, 1, 3, 1), 1]], face=4)
    who("wk_arno", *rm(0, 3, 6, 5), [[7, "stand", 18, 47, 0], [12, "seat", *rm(1, 3, 3, 3)], [14, "seat", *rm(0, 3, 2, 3)], [22, "seat", *rm(0, 3, 3, 1)]], face=0)
    who("wk_clara", *rm(1, 1, 6, 5), [[7, "work", *rm(3, 1, 3, 3), 6], [10, "seat", *rm(1, 1, 5, 3)], [12, "seat", *rm(1, 3, 3, 3)], [14, "seat", *rm(1, 1, 2, 3)], [22, "sleep", *rm(2, 2, 3, 1), 0]], face=0)
    who("wk_consult1", 27, 57, face=2); who("wk_consult2", 32, 57, face=2)
    # ---- the Tills
    who("wk_basil", 137, 48, [[7, "seat", 138, 47], [20, "stand", 139, 46, 2], [22, "sleep", 172, 39, 1]], face=0)
    who("wk_gerda", 133, 48, [[7, "seat", 134, 47], [13, "seat", 191, 43], [14, "seat", 134, 47], [20, "seat", 191, 43], [22, "sleep", 175, 39, 0]], face=0)
    who("wk_ulf", 145, 48, [[8, "seat", 146, 47], [12, "seat", 194, 43], [13, "seat", 146, 47], [21, "seat", 194, 43], [23, "sleep", 178, 39, 0]], face=0)
    who("wk_speck", 129, 51, [[7, "stand", 129, 51, 2], [20, "work", 192, 41, 6], [22, "sleep", 181, 39, 0]], face=2)
    who("wk_trude", 131, 31, [[7, "work", 129, 20, 4], [10, "work", 135, 31, 4], [13, "seat", 191, 43], [14, "work", 141, 20, 4], [17, "work", 147, 31, 4], [21, "sleep", 184, 39, 0]], face=4, **IN)
    who("wk_ruprecht", 166, 22, [[6, "stand", 165, 22, 4], [22, "stand", 165, 21, 4]], face=4)
    who("wk_tguard1", 138, 57, face=2); who("wk_tguard2", 143, 57, face=2)
    who("wk_tkid", 180, 46, [[7, "stroll", 180, 48, 5], [20, "sleep", 187, 39, 0]], scale=.66, face=2)
    # ---- Fashion
    who("wk_vogel", 63, 43, [[6, "work", 62, 43, 4], [13, "stand", 66, 31, 0], [14, "work", 62, 43, 4], [23.5, "sleep", 60, 36, 0]], face=0)
    who("wk_jette", 64, 40, [[6, "stand", 64, 40, 0], [10, "stroll", 66, 32, 3], [13, "stand", 64, 40, 0]], face=0)
    for i, (x, y, f) in enumerate(((75, 23, 2), (68, 16, 0), (80, 34, 3), (71, 36, 1), (63, 30, 0), (90, 25, 2))): who("wk_dummy", x, y, id="wk_dummy%d" % i, face=f, display=True, **{"if": "not flag('wk_dummies_off')"})
    # ---- the Under-Fourteens
    who("wk_fritzi", 70, 101, [[7, "stand", 70, 101, 2], [13, "stroll", 70, 104, 4], [15, "stand", 70, 101, 2], [21, "sleep", 60, 135, 0]], scale=.78, face=2, **{"if": "quest('wk_birthday') != 100"})
    who("wk_fritzi", 99, 78, [[7, "stand", 99, 78, 2], [13, "stroll", 98, 84, 5], [15, "stand", 99, 78, 2], [21, "sleep", 175, 39, 1]], id="wk_fritzi2", scale=.78, face=2, **{"if": "quest('wk_birthday') == 100"})       # grown up: she waits for nobody at the information desk, she works there
    who("wk_bruno", 87, 112, [[7, "stand", 87, 112, 0], [21.5, "stand", 86, 112, 0]], scale=.76, face=0)
    who("wk_mila", 84, 113, [[7, "stand", 84, 113, 0], [20, "sleep", 64, 135, 0]], scale=.68, face=0)
    who("wk_tick", 64, 113, [[7, "stand", 64, 113, 6], [12, "seat", 75, 142], [13, "stroll", 74, 108, 5], [20, "sleep", 64, 139, 0]], scale=.6, face=6)
    who("wk_tock", 68, 113, [[7, "stand", 68, 113, 6], [12, "seat", 75, 142], [13, "stroll", 74, 110, 5], [20, "sleep", 60, 139, 0]], scale=.6, face=6)
    who("wk_oskar", 74, 104, [[7, "stand", 75, 104, 6], [11, "stroll", 74, 116, 6], [17, "stand", 62, 106, 5], [20, "sleep", 68, 135, 0]], scale=.66, face=6)
    who("wk_lene", 79, 99, [[7, "stand", 79, 98, 5], [14, "stand", 78, 104, 6], [20, "sleep", 68, 139, 0]], scale=.64, face=5)
    # ---- the Viewers
    who("wk_testbild", 15, 104, [[6, "seat", 12, 102], [12, "stand", 15, 104, 4], [13, "seat", 12, 102]], face=4)
    for i, (y, h) in enumerate(((92, 1), (97, 2), (97, 2), (107, 3), (112, 1))): who("wk_viewer%s" % "fm"[i % 2], 15, y + 1, [[6, "seat", 12, y], [3, "seat", 12, y]][:1], id="wk_viewer_%d" % i, face=4)
    who("wk_rosa", 39, 97, [[6, "seat", 37, 94]], face=6)
    who("wk_lorenz", 10, 137, [[3, "sleep", 15, 132, 0], [8, "stand", 10, 137, 4], [14, "stand", 16, 139, 0], [17, "stand", 10, 137, 4]], face=4, **{"if": "not flag('wk_lorenz_out')"}); who("wk_lorenz", 40, 97, [[6, "seat", 37, 94]], id="wk_lorenz2", face=6, **{"if": "flag('wk_lorenz_out')"})
    # ---- the garden
    who("wk_florian", 137, 95, [[6, "work", 137, 95, 6], [9, "work", 139, 106, 6], [12, "stand", 128, 97, 2], [13, "work", 157, 140, 2], [17, "stand", 156, 119, 7], [20, "stand", 128, 97, 2]], face=2)
    for i, (x, y) in enumerate(((153, 112), (166, 118), (160, 124), (175, 121), (168, 102), (149, 127))): who("wk_snapper", x, y, id="wk_snapper%d" % i, face=(1, 2, 0, 2, 1, 0)[i])
    # ---- the arcades
    who("wk_isolde", 91, 72, [[8, "stand", 91, 72, 0], [20, "seat", 90, 76], [23, "stand", 91, 72, 0]], face=0)
    who("wk_stroller", 66, 76, [[8, "stroll", 66, 76, 8], [13, "seat", 58, 73], [15, "stroll", 76, 76, 7], [20, "seat", 74, 73]], id="wk_stroll1", face=2)
    who("wk_strollerm", 104, 90, [[8, "stroll", 104, 90, 7], [12, "seat", 101, 94], [14, "stroll", 104, 104, 7], [20, "seat", 101, 94]], id="wk_stroll2", face=2, **IN)
    who("wk_gatekeeper", 101, 130, [[6, "stand", 101, 130, 2], [12, "seat", 101, 122], [13, "stand", 101, 130, 2]], face=2, **IN)
    # ---- the Bargain Hunters
    H = {"if": c["HUNT"]}
    who("wk_ninety", 13, 73, face=0, **H)
    who("wk_hunter_r", 19, 70, id="wk_h_post1", face=0, **H); who("wk_hunter_r", 20, 76, id="wk_h_post2", face=0, **H)
    for i, (t, x, y) in enumerate((("wk_hunter", 30, 73), ("wk_hunter_b", 28, 74), ("wk_hunter_s", 28, 72), ("wk_hunter", 26, 73))): who(t, x, y, id="wk_h_a%d" % (i + 1), face=0, **H)
    for i, (t, x, y) in enumerate((("wk_hunter_b", 101, 30), ("wk_hunter", 99, 28), ("wk_hunter_s", 103, 28))): who(t, x, y, id="wk_h_b%d" % (i + 1), face=2, **H)
    # ---- what came up through the floor of the cold store
    LO = {"if": "not flag('wk_lodger_gone')"}; who("wk_lodger", 188, 17, id="wk_lodger", face=2, **LO); who("wk_lodger_s", 193, 21, id="wk_lodger1", face=3, **LO); who("wk_lodger_s", 181, 15, id="wk_lodger2", face=1, **LO)
    daily("weltkauf_mall", day)

CALLS = ["Anybody with a receipt?", "Everything must go. That's what it says.", "I smell soup.", "Two aisles down, then back. Ninety counts.", "Smile, you're on offer.", "Nothing personal. It's a sale.", "Somebody breathed. Over there.", "Hands where the tags are."]
HEARD = ["Hunters. Stand still. We're display.", "Don't look at them. Look at the lamp.", "Put the tin down. Slowly.", "Here they come again. Smile.", "Half past. They're punctual, one has to say that."]
PATROLS = [
    {"id": "wk_long", "who": ["wk_h_a1", "wk_h_a2", "wk_h_a3", "wk_h_a4"], "route": [[27, 73], [51, 77], [84, 77], [107, 79], [120, 77], [146, 77], [181, 76]], "back": True, "pause": [1, 4], "long": {"0": 14, "3": 6, "6": 10}, "speed": 1.35, "calls": CALLS, "heard": HEARD},
    {"id": "wk_cross", "who": ["wk_h_b1", "wk_h_b2", "wk_h_b3"], "route": [[98, 16], [98, 40], [98, 61], [86, 79], [52, 69], [30, 69], [30, 58], [30, 46], [42, 46], [42, 16], [30, 16], [18, 16], [18, 36], [30, 36], [30, 58], [36, 70], [82, 70], [98, 84], [98, 103], [98, 127], [106, 103], [106, 84], [106, 61], [98, 40]], "pause": [.5, 2.5], "long": {"0": 8, "11": 4, "19": 6}, "speed": 1.35, "calls": CALLS, "heard": HEARD}]

V = "not flag('wk_open') and not flag('wk_rule')"
VOICE = {"name": "Loudspeaker", "every": [55, 110], "sfx": "mall_chime", "if": "not flag('wk_dark')", "lines": [
    {"if": V + " and not flag('wk_stay')", "text": "Dear customers. Today is the last day of the sale. Everything must go."},
    {"if": "flag('wk_stay')", "text": "Dear customers. Today is. Not. The last day of the sale."},
    {"if": V, "text": "The owner of the yellow Kadett, number plate DS-KA 44, is asked to come to the underground car park. Your lights are on."},
    {"if": V, "text": "Little Annegret is looking for her mummy. Little Annegret is waiting at the information desk. She has been so good."},
    {"if": V, "text": "Dear customers. Our gates close at eight o'clock. It is ten to eight."},
    {"if": V, "text": "Nobody is a prisoner here. You are merely. Unsold."},
    {"if": V, "text": "Today in our food hall: fresh. Fresh. Fresh."},
    {"if": V, "text": "Would a member of staff please come to the cold store. Would another. Member of staff please come to the cold store."},
    {"if": V, "text": "Stock on hand this morning: two hundred. And thirty-one. We congratulate Furniture."},
    {"if": V, "text": "We ask customers in leather jackets to put the goods back. We have seen you."},
    {"if": V, "text": "Smoking is. Allowed."},
    {"if": V, "text": "The weather for tomorrow: there is no announcement about tomorrow."},
    {"if": "flag('wk_stay')", "text": "Dear customers. The sale has been extended. By popular demand. By one hundred. Years."},
    {"if": "flag('wk_stay')", "text": "The gap under the main gate has been repaired. We apologise for the draught."},
    {"if": "num('wk_rule') == 1", "text": "This is Ottilie Lind speaking. The arrows apply to everybody now. Also to you, Basil."},
    {"if": "num('wk_rule') == 1", "text": "This is Furniture. Supper is at six. Everybody. I mean it."},
    {"if": "num('wk_rule') == 2", "text": "This is till five. A tin, heavy, is ten as of today. Whoever asks why pays eleven."},
    {"if": "num('wk_rule') == 2", "text": "Pfennig here. I have found the switch for the music. You will hear that I have found it."},
    {"if": "num('wk_rule') == 3", "text": "ATTENTION. This is the castle. Everybody over thirteen has to go to bed."},
    {"if": "num('wk_rule') == 3", "text": "Attention. Whoever has the E of SALE gives it back or there will be no more rocket."},
    {"if": "flag('wk_open')", "text": "Dear customers. Everything has gone."},
    {"if": "flag('wk_open')", "text": "The gates are open. They will stay. Open. Please take. Your children. With you."}],
    "at": [[8, {"if": V + " and not flag('wk_stay')", "text": "Good morning, dear customers. Today is the last day of the sale."}], [19.84, {"if": V, "text": "It is ten to eight. Please go to the tills."}], [20, {"if": V, "text": "Our gates are closed. We look forward to seeing you. Tomorrow."}]]}
VOICES = [
    {"id": "fountain", "amb": "weir", "x": 102, "y": 71, "db": -19, "fall": .9, "reach": 22, "if": "not flag('wk_dark')"},
    {"id": "screens1", "sfx": "radio_voice", "x": 10, "y": 100, "db": -13, "fall": .9, "gap": [1, 5], "if": "not flag('wk_dark')"},
    {"id": "screens2", "sfx": "radio_voice", "x": 42, "y": 92, "db": -15, "fall": .9, "gap": [2, 7], "if": "not flag('wk_dark')"},
    {"id": "cold", "amb": "cave_drips", "x": 184, "y": 18, "db": -8, "fall": .6, "reach": 24},
    {"id": "machine", "amb": "machinery", "x": 11, "y": 136, "db": -18, "fall": 1.2, "reach": 16, "if": "not flag('wk_dark')"}]

# ---------------------------------------------------------------- level P
DECKROUNDS = [
    {"id": "wk_round1", "who": ["wk_v1", "wk_v2"], "route": [[14, 27], [60, 28], [92, 27], [92, 45], [60, 45], [18, 45], [14, 30]], "pause": [1, 3], "long": {"1": 6, "4": 6}, "speed": 1.15, "calls": ["B7. Ten centimetres.", "Gloves on.", "*Gently*.", "Whose turn is it to polish the Komet?"]},
    {"id": "wk_round2", "who": ["wk_v3", "wk_v4", "wk_v5"], "route": [[14, 62], [52, 62], [80, 62], [80, 78], [44, 78], [16, 78]], "pause": [1, 3], "long": {"1": 6, "3": 8}, "speed": 1.15, "calls": ["C17. Hand brake off.", "And... *stop*.", "Something's splashing, back there. We don't clean back there.", "Two hundred and eleven. Good evening, two hundred and eleven."]}]
def deck(m, c):
    A = m.actor; day = {}
    def who(tpl, x, y, days=None, **kw):
        kw.setdefault("id", tpl); A(tpl, x, y, **kw)
        if days: day[kw["id"]] = days
    who("wk_kurbel", 15, 36, [[5, "stand", 15, 36, 2], [13, "seat", 32, 11], [14, "stand", 15, 36, 2]], face=2)
    for i, (x, y) in enumerate(((16, 27), (17, 28), (18, 62), (18, 63), (19, 61))): who("wk_valet_%s" % "mfmfm"[i], x, y, id="wk_v%d" % (i + 1), face=0)
    who("wk_valet_m", 12, 31, [[0, "stand", 12, 31, 6]], id="wk_v6", face=6); who("wk_valet_f", 9, 32, [[0, "stand", 9, 32, 6]], id="wk_v7", face=6); who("wk_valet_m", 24, 12, [[6, "sleep", 21, 6, 0], [14, "work", 21, 14, 2], [22, "stand", 27, 21, 2]], id="wk_v8", face=2)
    who("wk_valet_f", 30, 10, [[6, "sleep", 24, 6, 0], [14, "seat", 32, 11], [16, "work", 33, 8, 6], [22, "stand", 38, 30, 2]], id="wk_v9", face=2); who("wk_valet_m", 46, 79, [[0, "stand", 46, 79, 2]], id="wk_v10", face=2)
    who("cellar_lurker", 93, 80, id="wk_deck_l1", face=4); who("cellar_lurker", 88, 78, id="wk_deck_l2", face=5)
    daily("weltkauf_deck", day)

def office(m):
    m.actor("wk_secretary", 8, 5, id="wk_secretary", face=2)

# ---------------------------------------------------------------- outside
def outside(m, c):
    A = m.actor; day = {}
    def who(tpl, x, y, days=None, **kw):
        kw.setdefault("id", tpl); A(tpl, x, y, **kw)
        if days: day[kw["id"]] = days
    O, H = {"if": "flag('wk_open')"}, {"if": c["HUNT"]}
    who("wk_joost", 56, 17, [[5, "stand", 56, 17, 4], [21, "lie", 58, 15]], face=4)
    for i, (t, x, y, f) in enumerate((("wk_hunter", 16, 18, 1), ("wk_hunter_b", 20, 17, 2), ("wk_hunter_s", 22, 20, 4), ("wk_hunter", 15, 23, 7), ("wk_hunter_b", 27, 22, 0), ("wk_hunter_s", 11, 15, 2))): who(t, x, y, id="wk_o%d" % (i + 1), face=f, **H)
    # those who have come out: they have never stood under a sky
    who("wk_ottilie", 49, 15, [[7, "stand", 49, 15, 2], [19, "stand", 46, 12, 6]], id="wk_out_ottilie", face=2, **O); who("wk_hkid1", 52, 20, [[7, "stroll", 53, 22, 5], [20, "stand", 47, 12, 6]], id="wk_out_hanne", scale=.66, face=2, **O); who("wk_hkid2", 50, 22, [[7, "stroll", 49, 25, 5], [20, "stand", 44, 12, 6]], id="wk_out_jorn", scale=.62, face=3, **O)
    who("wk_gatekeeper", 41, 12, [[0, "stand", 41, 12, 2]], id="wk_out_emmerich", face=2, **O); who("wk_trude", 57, 18, [[7, "stand", 57, 18, 7], [20, "stand", 43, 12, 6]], id="wk_out_trude", face=5, **O); who("wk_strollerm", 38, 20, [[7, "stroll", 40, 24, 8], [20, "stand", 48, 12, 6]], id="wk_out_stroll", face=2, **O); who("wk_teacher", 62, 24, [[8, "stand", 62, 24, 1], [18, "stand", 45, 13, 6]], id="wk_out_fips", face=1, **O)
    daily("weltkauf", day)
