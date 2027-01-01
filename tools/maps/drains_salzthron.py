"""The Brine Drains under Salzthron (quest sa_count).
Run: python tools/maps/drains_salzthron.py            -> data/maps/drains_salzthron.json
x 6-20, y 6-17 the clerk's landing; x 24-58, y 5-19 the gallery where those stand who could not pay; x 61-72, y 5-17 the chamberlain's office with the cage;
y 22-27 the brine channel (x 6-72); x 24-58, y 31-46 the evaporation pans; x 6-20, y 31-47 the drip; x 64-69, y 28-52 the outfall.
`sa_in` counts how often one has come in: now and then a figure stands somewhere else. `sa_free`: Tilla is gone. `sa_sold`: she has been handed over. `sa_empty`: all of them have been carried up."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maps.drains import *
STAND, CARRIED = "not flag('sa_empty')", "flag('sa_empty')"
WHITE = dict(color="#e9e2cc", r=7.5, e=1.3, flicker=.05, z=2.0, always=True)

def build():
    m = drain("drains_salzthron", "The Brine Drains", 76, 56, "salt_kingdoms", ("The brine drains", "Everything down here is white, and the white creaks when you walk on it.\n\nThe salt kings boil brine, and what they don't boil runs away under the town. It's been doing that for so long that the drains have grown narrower. Nothing rots here. That's practical, people say, and then they talk about something else."),
              water_look="brine", ambient=[.30, .31, .31], dark=14, on_enter=["add_num('sa_in', 1)"])
    m.mat = "rock"; m.mats = [(60, 4, 73, 18, "concrete")]; S = "salt_flat"
    room(m, 6, 6, 20, 17, S); room(m, 24, 5, 58, 19, "rock"); room(m, 61, 5, 72, 17, "tiles_dark"); room(m, 6, 21, 72, 28, S); room(m, 6, 23, 72, 26, W)
    for x in (12, 40, 65): room(m, x, 23, x + 1, 26, G)
    for x, y in ((12, 18), (12, 19), (12, 20), (13, 18), (13, 19), (13, 20), (40, 20), (41, 20), (66, 18), (66, 19), (66, 20)): room(m, x, y, x, y, S)
    room(m, 24, 31, 58, 46, S); room(m, 40, 29, 41, 30, S)
    for y in (33, 40):
        for x in (26, 34, 43, 51): room(m, x, y, x + 5, y + 4, W)
    room(m, 6, 31, 20, 47, S); room(m, 12, 29, 13, 30, S); room(m, 9, 36, 17, 43, W)
    room(m, 64, 29, 69, 52, S); room(m, 65, 27, 67, 52, W); room(m, 65, 27, 67, 28, G)
    for x, y, r in ((26, 7, 2), (33, 6, 1.5), (57, 18, 2), (47, 6, 1.6), (25, 18, 1.8), (41, 19, 2)): m.blob(x, y, r, S, only=("rock",))
    enclose(m)
    # ---------------- the landing
    up(m, 8, 6, "map:s_salzthron:under", "Ladder to the street", "Every rung has grown to twice its thickness. They scrape it off in spring.")
    m.prop("f_desk_metal", 13, 8, name="Counting desk", desc="A lamp, a ledger, an abacus, and a plate with crumbs on it. There's a second plate, and it's clean."); m.prop("w_desk_lamp", 14, 8, solid=False, name="Lamp", light=dict(color="#ffd9a0", r=6, e=1.3, flicker=0, z=1.2, always=True)); m.prop("chair", 13, 9, solid=False)
    m.prop("shelf", 16, 6, id="sa_ledgers", name="Ledgers", text="THE STANDING. In a small upright hand, every evening for twenty-two years:\n\nCounted. 311.\nCounted. 311.\nCounted. 311.\n\nThen, since the third of September:\n\nCounted. 312.\nCounted. 312. Recounted.\nCounted. 312. I have bought new spectacles.", use=["set_flag('sa_ledger')"], desc="Salt's got into the bindings. They crunch when you open them.")
    m.prop("notice_board", 18, 6, id="sa_law", name="The Salt Law", text="BY THE GRACE OF SALT.\n\n1. Who owes the King salt and cannot pay shall stand under the Drip.\n2. He shall stand ninety days. Then the debt is paid.\n3. A debt that is not paid passes to the eldest child in its fourteenth year.\n4. For every day that the King makes use of a subject without cause he owes him a day labourer's wage. (This article has not yet been needed.)", use=["set_flag('sa_law_read')"], desc="Carved in a slab of rock salt. People have licked the corners round.")
    m.prop("crate", 6, 13, name="Sandwich box", desc="Empty, except for a note: *cheese on Thursdays?*"); m.prop("dr_salt_a", 18, 14); m.prop("dr_salt_b", 6, 15, name="Salt"); lamps(m, [(11, 6), (20, 11)], light=WHITE, name="Salt lamp", desc="A hollow crystal with a flame in it.")
    # ---------------- the gallery
    num = (7, 19, 23, 38, 41, 66, 82, 97, 103, 118, 140, 155, 171, 188, 207, 219, 224, 236, 251, 268, 277, 290, 302, 311); k = 0; kind = "abcdefghdacgbhfe"
    say_ = ("He's got one hand up, as if he'd just thought of something.", "She's looking at her shoes. She'd have liked to have worn better ones.", "You can see the crease in the trousers. He'd had them pressed.", "There's a plate round the neck, and behind the salt the face has gone soft, like something left out in the rain.", "Sixty sacks, it says on the plate. It'd have been sixty-one, but they let him off one for good behaviour.", "Somebody has put a scarf on this one. It's a new scarf.")
    for y in (7, 11, 15):
        for i, x in enumerate((27, 31, 35, 39, 44, 48, 52, 56)):
            if (x, y) == (48, 15): k += 1; continue                         # (here stands the one too many)
            c = kind[(i * 5 + y * 3) % 16]; cond = STAND + (" and int(num('sa_in')) %% 3 != %d" % (k % 3) if k % 6 == 4 else "")
            if num[k] == 140: m.prop("dr_man_a", x, y, id="sa_father", name="Number 140", dialogue="sa_father", desc="A tall man. He's holding his hand out, a little way from his side and low down, at about the height where a child would be.", **{"if": STAND})
            else: m.prop("dr_man_" + c, x, y, name="Number %d" % num[k], desc=say_[k % 6], **{"if": cond})
            k += 1
    for x, y, q in ((29, 9, 1), (42, 13, 2), (54, 9, 0)): m.prop("dr_man_" + "gcf"[q], x, y, name="Number %d" % (45 + 31 * q), desc="You could've sworn that there was a gap here.", **{"if": STAND + " and int(num('sa_in')) %% 3 == %d" % q})
    m.prop("dr_man_e", 49, 15, id="sa_312", name="Number 312", desc="Small. It's got its arms crossed over its chest and its chin down, as one does when one's cold. Somebody has put a slice of bread in front of it. It's a cheese one.", **{"if": "flag('sa_sold')"})
    m.actor("sa_tilla", 48, 15, id="sa_tilla", face=3, **{"if": "not flag('sa_free') and not flag('sa_sold') and not flag('sa_empty')"})
    for x, y in ((24, 5), (57, 17), (24, 17)): m.prop("dr_salt_b", x, y, name="Salt")
    m.prop("notice_board", 42, 5, name="Plates", text="Three hundred and eleven brass hooks in the wall. On every one hangs a card: a name, a number of sacks, and a date. The dates are all the same kind of date. They're all a long time ago.\n\nNo. 140. Joost Tiller. Six sacks. To stand ninety days, from 2 March 2190.\n\nThat was seven years ago.", use=["set_flag('sa_card')"], id="sa_cards", desc="A wall full of brass hooks.", **{"if": STAND})
    m.prop("notice_board", 46, 5, name="Empty hooks", desc="Three hundred and eleven brass hooks. Somebody's taken the cards down and given them back.", **{"if": CARRIED})
    lamps(m, [(25, 10), (34, 5), (50, 5), (58, 12), (44, 19)], light=dict(WHITE, r=6, e=1.0), name="Salt lamp", desc="A hollow crystal with a flame in it."); [m.light(x, y, color="#dfe6e4", r=6.5, e=1.15, flicker=.03, z=2.6, always=True) for x, y in ((29, 8), (37, 9), (46, 8), (54, 9), (30, 15), (38, 15), (50, 15), (56, 15))]; m.zone("sa_gallery", 24, 5, 35, 15, name="The Standing", indoor=True)
    m.trigger("sa_first", 36, 16, 10, 4, [say("There are people standing here. In rows. They're all looking at you, and not one of them blinks.")], **{"if": STAND}); m.trigger("sa_later", 36, 16, 10, 4, [say("You'd have said that the tall one stood further to the left, the last time.")], stop=False, **{"if": STAND + " and num('sa_in') >= 2"})
    # ---------------- the chamberlain
    m.prop("desk", 65, 8, name="The chamberlain's desk", container={"items": [["sa_key", 1], ["coin", 35]], "lock": 40}, use=["karma_add(-1)"], id="sa_desk", desc="Nothing on it but a pen, an inkwell and a pair of scales. The drawer's locked."); m.prop("w_desk_lamp", 66, 8, solid=False, name="Lamp", light=dict(color="#ffd9a0", r=6, e=1.3, flicker=0, z=1.2, always=True))
    m.prop("elevator", 70, 5, name="The King's cage", desc="Up there it's a throne. Down here it's the bottom of one: an iron basket on a rope as thick as your arm. A petitioner who lies goes down a metre. There's a dent in the floor under it, and it's been polished."); m.prop("f_sideboard", 61, 12, name="Files", container={"loot": "sa_files"}); m.prop("bench", 64, 17, solid=False, name="Petitioners' bench", desc="Hard, and half a hand too low."); m.prop("locker", 72, 14, 1, name="Guards' locker", container={"loot": "locker"})
    lamps(m, [(61, 7), (72, 10)], light=COLD, name="Lamp"); m.door(66, 18, "metal", name="Chamberlain's office", desc="PETITIONS: TUESDAYS. It's always been Tuesdays."); m.zone("sa_office", 61, 5, 12, 13, name="Chamberlain's office", indoor=True)
    # ---------------- the channel, the pans
    for x, y, r in ((18, 21, 0), (24, 21, 0), (31, 21, 0), (46, 21, 0), (53, 21, 0), (20, 27, 0), (30, 27, 0), (48, 27, 0), (56, 27, 0)): m.prop("dr_crust_x", x, y, name="Salt crust", solid=False)
    for y in (33, 40):
        for x in (26, 34, 43, 51): m.prop("dr_crust_x", x + 1, y - 1, name="Salt crust", solid=False); m.prop("dr_crust_y", x - 1, y + 1, name="Salt crust", solid=False)
    for x, y, c in ((32, 38, "b"), (49, 31, "c"), (57, 38, "b"), (24, 45, "c"), (40, 45, "b")): m.prop("dr_salt_" + c, x, y, name="Raked salt", desc="White, a hundredweight, and not one footprint on it.")
    m.prop("handcart_sacks", 41, 38, name="Cart with sacks"); m.prop("sack_pile", 24, 31, name="Sacks"); m.prop("f_table_trestle_r", 46, 46, name="Table", desc="Rakes, clogs, and a jug of water with a lid on it."); m.prop("w_crate_wood", 57, 44, name="Crate", container={"loot": "toolbox"})
    lamps(m, [(25, 38), (41, 32), (50, 38), (33, 46), (28, 21), (50, 28), (70, 21), (7, 28), (58, 21)], light=dict(WHITE, r=7), name="Salt lamp", desc="A hollow crystal with a flame in it."); m.zone("sa_pans", 24, 31, 35, 16, name="The pans", indoor=True)
    # ---------------- the drip
    m.prop("notice_board", 8, 31, name="Notice", text="THE DRIP. Ninety days.\n\nThe condemned shall keep still. It is over sooner.\n\nIt isn't, somebody has written underneath.")
    for i, (x, y) in enumerate(((10, 35), (13, 34), (16, 35), (7, 39), (19, 40), (12, 45))): m.prop("dr_man_" + "gbdhca"[i], x, y, name="Not yet numbered", desc="You can still see the buttons.", **{"if": STAND})
    for i, (x, y) in enumerate(((15, 45), (18, 37), (7, 43))): m.actor("hollow_clerk", x, y, id="sa_drip%d" % i, name="Somebody who's stood too long", tint="#efece2", face=(6, 4, 0)[i])
    m.prop("dr_salt_a", 6, 47, name="Salt"); m.prop("bone_pile", 19, 46, name="Somebody who didn't keep still", container={"items": [["coin", 22], ["lockpick", 1]]}); m.light(13, 39, color="#cfe0e6", r=8, e=.9, always=True); lamps(m, [(20, 33)], light=dict(WHITE, r=5), name="Salt lamp"); m.zone("sa_dripz", 6, 31, 15, 17, name="The Drip", indoor=True)
    m.trigger("sa_tap", 11, 29, 4, 3, [say("It drips. Not in one place: everywhere, out of the whole ceiling, and every drop leaves a little bit of itself behind.")])
    # ---------------- the outfall
    for x in (65, 66, 67): m.prop("sw_bars", x, 46, name="Bars")
    m.door(64, 46, "grate", id="sa_out", name="Outfall grate", lock=50, key="sa_key", desc="Grown together with the wall, but the lock's been oiled. Behind it one can hear wind."); room(m, 64, 46, 64, 46, S)
    for x in (68, 69): m.prop("sw_bars", x, 46, name="Bars")
    m.exits.append({"x": 64, "y": 52, "w": 1, "h": 1, "to": "map:s_salzthron:from_world", "name": "Out to the salt marsh"}); m.light(64, 50, **dict(DAY, r=6.5, shaft=dict(r=0))); lamps(m, [(69, 34), (69, 41)], light=dict(WHITE, r=6), name="Salt lamp")
    m.actor("giant_rat", 69, 31, id="sa_rat1", wander=2); m.actor("giant_rat", 64, 40, id="sa_rat2", wander=2)
    # ---------------- who is alive
    m.actor("sa_wendelin", 15, 10, id="sa_wendelin", face=2); m.actor("sa_kern", 67, 10, id="sa_kern", face=2); m.actor("sa_guard", 63, 15, id="sa_guard", face=7); m.actor("sa_ortwin", 41, 42, id="sa_ortwin", face=0); m.actor("sa_hedda", 32, 32, id="sa_hedda", face=2)
    m.meta["voices"] = [{"id": "sa_moan", "sfx": "hollow_moan", "x": 13, "y": 40, "db": -8, "fall": .9, "reach": 30, "wall": 5, "gap": [14, 40], "if": "alive('sa_drip0') or alive('sa_drip1') or alive('sa_drip2')"}]
    m.spawns = {"default": [9, 8], "ladder": [9, 8], "gallery": [41, 18], "river": [64, 50]}
    m.seats((65, 7), name="Chair")
    return m

if __name__ == "__main__":
    build().save()
