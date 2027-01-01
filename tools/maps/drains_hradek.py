"""The Cold Cellars under Hradek (quest hr_sixth).
Run: python tools/maps/drains_hradek.py            -> data/maps/drains_hradek.json
x 5-20, y 5-17 the cooperage under the cover; x 22-60, y 5-20 the lager hall with its gutter of spilt beer; x 62-66, y 5-27 the gallery of tun nine, which ends at a door
that was bricked up in 2073; x 68-76, y 5-14 the ice; the gutter runs down x 24-25 to the returns basin (25, 32); x 32-45, y 31-33 the drain from there to the kitchen (x 46-52)
of the festival cellar (x 55-76, y 29-50), where a wedding is still going on; x 6-16, y 28-44 a maturing tunnel that has fallen in.
`hr_open`: the brick is broken. `hr_quiet`: they have finished (sung to the end, or killed)."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from maps.drains import *
SING, QUIET = "not flag('hr_quiet')", "flag('hr_quiet')"
HALL = dict(color="#e8b870", r=7.5, e=1.15, flicker=.22, z=2.3, always=True)

def build():
    m = drain("drains_hradek", "The Cold Cellars", 80, 56, "bohemian_ring", ("The cold cellars", "It's eight degrees down here, winter and summer, and it smells of bread.\n\nHradek is built on beer. That's not a way of speaking: under the castle there are more cellars than there are houses on top, and through the longest of them runs a gutter with everything in it that has dripped, foamed over or been spilt since 1540. It runs quite fast."),
              water_look="lager", amb="cave_drips", ambient=[.25, .235, .21])
    m.mat = "rock"; m.mats = [(4, 4, 21, 18, "brick"), (45, 29, 53, 37, "plaster"), (53, 28, 77, 51, "plaster")]; C = "cobble"
    room(m, 5, 5, 20, 17, C); room(m, 22, 5, 60, 20, C); room(m, 61, 10, 61, 13, C); room(m, 62, 5, 66, 27, C); room(m, 68, 5, 76, 14, "tiles_dark"); m.blob(72, 9, 3.4, "snow", only=("tiles_dark",))
    disc(m, 25, 32, 7.6, C); disc(m, 25, 32, 4.9, W); room(m, 26, 21, 26, 26, C); room(m, 24, 14, 25, 27, W); room(m, 24, 12, 58, 13, W)
    room(m, 31, 12, 32, 13, G); room(m, 46, 12, 47, 13, G); room(m, 24, 25, 25, 25, G)
    room(m, 30, 31, 45, 32, W); room(m, 32, 33, 45, 33, C); room(m, 31, 31, 32, 32, G)
    room(m, 46, 30, 52, 36, "tiles_dark"); room(m, 54, 29, 76, 50, "wood_planks"); room(m, 65, 28, 66, 28, C); room(m, 65, 29, 66, 32, "carpet_red"); room(m, 58, 33, 66, 34, "carpet_red"); room(m, 58, 33, 59, 46, "carpet_red")
    room(m, 6, 28, 15, 44, "rock"); room(m, 16, 32, 18, 33, "rock"); m.blob(10, 39, 3, "dirt", only=("rock",))
    for x, y in ((21, 11), (67, 9), (53, 33), (45, 33)): room(m, x, y, x, y, C)
    enclose(m)
    # ---------------- the cooperage
    up(m, 8, 5, "map:s_hradek:under", "Ladder to the street", "It comes out between the market stalls. The rungs are sticky.")
    m.door(21, 11, "wood", name="Cellar door", desc="Oak, a hand thick, to keep the cold in. Somebody's nailed a horseshoe on it. On the inside.")
    m.prop("desk", 12, 8, name="Cellar mistress's desk", desc="Invoices, corks, and a plate with half a pretzel."); m.prop("w_desk_lamp", 13, 8, light=dict(color="#ffd9a0", r=5.5, e=1.15, flicker=0, z=1.2, always=True), solid=False, name="Lamp")
    m.prop("shelf", 15, 5, id="hr_books", name="Cellar books", text="CELLAR BOOK, 2073, in a big square hand:\n\n14 May. Walled up the festival cellar at the wish of the gentlemen inside. For a fortnight, till it's blown over. They have food for three weeks. They are singing.\n28 May. Knocked. They are singing.\n14 June. They are singing.\n\nAfter that there's one line a year. The hands change. The words don't. The last one is from May, and it's in Radka Holub's handwriting: They are singing.", use=["set_flag('hr_book')"], desc="A hundred and twenty-four years of temperatures.")
    m.prop("f_workbench", 17, 11, name="Cooper's bench", container={"loot": "toolbox"}); m.prop("dr_casks_x", 15, 15, name="New casks", desc="They still smell of the wood."); m.prop("barrel", 10, 15, name="Cask, half a cask", desc="The staves stand in a ring, held together by one hoop and by the good will of the cooper."); m.prop("crate_large", 6, 14, name="Staves"); m.prop("stove", 5, 9, 1, name="Stove", light=dict(color="#ff9a4a", r=4.5, e=1.0, flicker=.2, z=1.0, always=True))
    m.prop("f_lockers_blue", 18, 5, 1, name="Lockers of the night shift", container={"loot": "hr_locker"}, desc="Six. Five of them are empty, and the key's in the door."); m.prop("bench", 12, 17, solid=False, name="Bench")
    m.prop("notice_board", 10, 5, name="Roster", text="NIGHT SHIFT, LAGER HALL\n\nHanus -- crossed out\nPetr B. -- crossed out\nPetr K. -- crossed out\nDorota -- crossed out, twice\nOld Hanus -- crossed out\nVitek\n\nUnder it: DOUBLE PAY. Under that, in pencil: it isn't about the pay.")
    lamps(m, [(13, 5), (20, 16)], light=dict(OIL, r=7.5, e=1.2), name="Cellar lamp", desc="Brass, and polished.")
    # ---------------- the lager hall
    for i, x in enumerate((24, 28, 32, 36, 40, 44, 48, 52)): m.prop("dr_tun_x", x, 5, name="Tun %s" % ("one two three four five six seven eight".split()[i]), desc=("Nine metres round. Once a year somebody small gets in through the little door, with a brush and a candle, and sings, so that they know outside that he's still breathing.", "It's asleep. That's what they say of lager: it's lying down. You can hear it turn over.")[i % 2])
    for x in (28, 33, 38, 44, 49, 54): m.prop("dr_casks_x", x, 17, name="Casks", desc="For the council. For the castle. For Friday.")
    m.prop("pipe_cluster", 57, 5, solid=True, name="Cooling pipes"); m.prop("f_table_trestle_r", 40, 10, name="Tasting table", desc="Eight jugs, eight mugs, a piece of bread to begin again with."); m.prop("water_pump", 57, 9, name="Beer pump", desc="One stroke, one mug. There's a tin on it for honest people. It's nearly empty.", use=["only(money() >= 2, \"pay(2)\", \"say('You have a look at the tin, and at your purse, and leave it.')\")", "only(num('hr_mug') < 3, \"give('beer_dark', 1)\")", "add_num('hr_mug', 1)"])
    m.prop("sack_pile", 59, 17, name="Malt"); m.prop("sack_pile", 59, 19, name="Malt"); m.prop("handcart", 24, 17, name="Hand cart")
    lamps(m, [(27, 9), (35, 9), (44, 9), (52, 9), (59, 11), (23, 19), (37, 20), (48, 20), (26, 26)], light=dict(OIL, r=7.5, e=1.55), name="Cellar lamp", desc="Brass, and polished. Every second one's out, to save the oil.")
    m.zone("hr_lager", 22, 5, 39, 16, name="Lager hall", indoor=True); m.zone("hr_cooper", 5, 5, 16, 13, name="Cooperage", indoor=True)
    # ---------------- tun nine and the door that isn't one
    m.prop("dr_tun_y", 62, 21, id="hr_nine", name="Tun nine", desc="It stands on its own, at the end, next to the wall. Somebody's put a wreath on it. COUNCIL ONLY, it says, and underneath: seventeen medals.")
    m.prop("dr_brickup_x", 65, 28, id="hr_brick", name="Bricked-up door", dialogue="hr_brick", desc="A good sandstone arch with bad brick in it. Somebody was in a hurry, and hasn't come back to scrape off the mortar.", solid=True, **{"if": "not flag('hr_open')"})
    m.prop("dr_brickup_open_x", 65, 28, id="hr_gap", name="Hole in the brick", solid=False, desc="It's a fortnight's wall. It's held for a hundred and twenty-four years because nobody leant on it.", **{"if": "flag('hr_open')"})
    m.prop("chair", 66, 17, solid=False, name="Night watchman's chair", desc="Pushed back to the wall. There's a mug beside it, and it's lying on its side."); m.prop("w_lantern", 66, 16, solid=False, name="Lantern", light=dict(CANDLE, r=4.5, e=1.0), desc="Still burning. He can't have been gone long.")
    lamps(m, [(64, 7), (66, 24)], light=dict(DEAD, r=5.5, e=1.0), name="Cellar lamp", desc="It dips, now and then. Every time at the same place in the tune."); m.trigger("hr_hear", 62, 15, 5, 4, [say("Now you can hear it properly. There are a lot of them, men and women, and they're singing in parts. It's coming through the brick.")], **{"if": SING})
    m.trigger("hr_hear0", 24, 9, 6, 5, [say("There's singing, somewhere. It's so low that you thought at first it was the pipes.")], stop=False, **{"if": SING})
    # ---------------- the ice
    m.door(67, 9, "metal", name="Ice cellar", desc="The handle's so cold that it holds on to you."); [m.prop("dr_ice", x, y, name="Ice", desc="It comes out of the castle pond in January, and it's still January in here.") for x, y in ((69, 5), (72, 5), (75, 5), (75, 8), (75, 11))]; m.prop("fridge", 69, 13, name="Meat safe", container={"loot": "hr_cold"}); m.light(72, 10, **COLD); m.prop("crate", 71, 13, name="Crate", container={"loot": "hr_cold"})
    # ---------------- the returns
    m.prop("bone_pile", 31, 34, id="hr_master", name="Somebody with spectacles", container={"items": [["hr_page", 1], ["val_watch", 1]]}, use=["only(quest('hr_sixth') >= 10 and quest('hr_sixth') < 30, \"quest_set('hr_sixth', 30)\")"], desc="He's sitting with his back to the wall and his feet in the gutter, in a good black coat. He was on his way *in*. Under the coat, where it's stayed dry, is a satchel.")
    lamps(m, [(30, 27), (18, 35)], light=dict(DEAD, r=6.5, e=1.15), name="Cellar lamp", desc="Brass, green."); m.prop("lamp_bunker", 38, 33, light=dict(DEAD, r=5, e=.9), name="Cellar lamp", solid=False)
    m.prop("sign_post", 28, 25, name="Board", text="RETURNS. Everything that has foamed over, run out, gone sour or come back is collected here, and sold as soap.\n\nDO NOT DRINK.\n\nUnder it, in different hands: It's all right. -- It's all right really. -- Tastes of soap.")
    m.trigger("hr_basin", 24, 25, 4, 2, [say("The gutter ends in a round basin, and the beer goes round in it, slowly, with a skin of foam as thick as a mattress. From the drain on the far side comes the singing.")], stop=False, **{"if": SING})
    for x, y in ((45, 31), (45, 32)): m.prop("sw_bars", x, y, 1, name="Bars")
    m.door(45, 33, "grate", id="hr_grate", name="Kitchen grate", lock=45, desc="It opens inwards, and it's been locked from the inside. There are candle stubs on the sill, and a spoon. Somebody tried the hinge with a spoon.")
    m.actor("cellar_lurker", 39, 33, id="hr_lurker", name="Lurker in the drain", face=4)      # it has come up the drain after the beer; it hears the singing and nothing else
    # ---------------- the fallen tunnel
    m.prop("rubble_large", 7, 29, name="Fallen roof"); m.prop("rubble_pile", 13, 42, name="Fallen roof"); m.prop("rubble_pile", 6, 41, name="Fallen roof"); m.prop("dr_tun_y", 7, 34, name="Burst tun", desc="Nobody's fetched it, since there's nothing in it any more. Something lives in it, though, and has made itself a door."); m.prop("barrel", 12, 30, name="Cask"); m.prop("w_crate_bottles", 13, 31, name="Bottles nobody fetched", container={"loot": "hr_bottles"}); m.prop("sw_nest", 9, 40, solid=False, name="Nest", container={"loot": "wl_rat"}); m.prop("w_mushrooms", 14, 38, solid=False, name="Cellar mushrooms", container={"items": [["mushroom_grey", 3]]})
    m.actor("slag_beetle", 11, 36, id="hr_beetle1", face=2); m.actor("slag_beetle", 9, 42, id="hr_beetle2", face=5); m.light(11, 36, color="#9ab060", r=5, e=.7, flicker=.1, always=True)
    # ---------------- the kitchen
    m.door(53, 33, "wood", id="hr_kitchen", name="Kitchen door", desc="With a round window, so that the waiters don't meet."); m.prop("stove", 47, 30, name="Range"); m.prop("sink", 48, 30, name="Sink", desc="A hundred and twenty plates, washed, and stacked, and not taken out again."); m.prop("f_pantry_blue", 50, 30, 1, name="Larder", container={"loot": "hr_larder"}, desc="Food for three weeks, for forty-one. They were careful with it. There's a list on the door, with portions, and the portions get smaller, and at the bottom it says *sing instead*.", use=["set_flag('hr_list')"]); m.prop("table", 49, 34, name="Table"); m.prop("lamp_bunker", 52, 30, light=dict(DEAD, r=5, e=.9), name="Lamp")
    m.zone("hr_kit", 46, 30, 7, 7, name="Kitchen", indoor=True)
    # ---------------- the wedding
    m.prop("dr_feast_y", 58, 36, name="High table", lit={}, light=dict(color="#ffb060", r=7, e=1.25, flicker=.2, z=1.2, always=True), desc="White cloth, fir branches, and paper roses. There are two glasses in the middle that haven't been touched. You touch them once the song's over.")
    for y in (36, 41, 46):
        for x in (62, 69): m.prop("dr_feast_x", x, y, name="Wedding table", lit={}, light=dict(color="#ffb060", r=6.0, e=1.05, flicker=.22, z=1.2, always=True), desc=("Somebody's lit the candles. They'd have had to bring a good many candles, in 2073. They've been making them, since: there's a pot with a wick in it, and you'd rather not know what of.", "Forty-one places. Name cards in a beautiful round hand. Aunt Ludmila has been put as far from Uncle Oldrich as the room allows.")[(x + y) % 2])
        for x in (62, 65, 69, 72): m.prop("dr_bench_x", x, y + 2, solid=False, name="Bench", desc="Nobody's sitting. You stand for this one.")
    m.prop("w_jukebox", 57, 30, name="Music machine", text="It's been switched off for a very long time. There's a record on it: SIX DOORS, as sung at every wedding in Hradek. Somebody has scratched it with a shoe. It must've stuck at the end of the fifth verse for most of an hour before they did.", use=["set_flag('hr_juke')"], desc="Chrome, and a few paper streamers.")
    m.prop("dr_cake", 62, 31, id="hr_cake", name="The cake", container={"items": [["hr_knife", 1]]}, use=["only(not flag('hr_quiet'), \"set_hostile('hr_wedding')\")", "only(not flag('hr_quiet'), \"say('Somebody has stopped singing. It is the first time in a hundred and twenty-four years. Then they have all stopped.', 'combat')\")"], desc="Five storeys, and as hard as plaster. The knife's standing beside it with a ribbon round the handle. They won't like it if anybody cuts before the song's over. Nobody does, at a wedding.")
    for x, y in ((75, 30), (75, 44)): m.prop("f_sideboard", x, y, name="Sideboard", container={"loot": "hr_gifts"}, desc="The presents. Most of them haven't been unpacked.")
    m.prop("f_wardrobe", 72, 29, 1, name="Coats", container={"loot": "hr_coats"}, desc="Forty-one coats with forty-one numbers, and nobody at the desk.")
    lamps(m, [(56, 29), (69, 29), (55, 48)], light=HALL, name="Hall lamp", desc="There's a little wheel in the gutter that keeps it going. It turns with the beer.")
    G_ = [(62, 35), (64, 35), (67, 35), (70, 35), (63, 37), (69, 37), (62, 40), (66, 40), (71, 40), (64, 42), (68, 45)]
    die = lambda: dict(on_death=["add_num('hr_dead', 1)", "only(num('hr_dead') >= %d, \"set_flag('hr_quiet')\")" % (len(G_) + 2), "only(num('hr_dead') >= %d and quest('hr_sixth') < 100, \"quest_set('hr_sixth', 110)\")" % (len(G_) + 2)])
    live = {"if": SING, "team": "hr_wedding"}
    m.actor("hollow_usher", 57, 38, id="hr_bride", name="The bride", face=0, dialogue="hr_bride", tint="#f2efe2", scale=.95, **die(), **live); m.actor("hollow_usher", 57, 40, id="hr_groom", name="The groom", face=0, dialogue="hr_bride", tint="#8a8c90", scale=1.04, **die(), **live)
    for i, (x, y) in enumerate(G_): m.actor("hollow_clerk", x, y, id="hr_guest%d" % i, name=("Wedding guest", "Aunt Ludmila", "Uncle Oldrich", "Bridesmaid", "Wedding guest", "The groom's father")[i % 6] if i < 6 else "Wedding guest", face=4, dialogue="hr_bride", tint=("#c9c4b8", "#b8c0c4", "#c8b8b0", "#bcc4b0")[i % 4], scale=(1, .94, 1.03, .97)[i % 4], **die(), **live)
    for i, (x, y) in enumerate([(57, 38), (57, 40)] + G_): m.prop("bone_pile", x, y, solid=False, name=("The bride", "The groom")[i] if i < 2 else "Wedding guest", desc=("She's sat down. She's got his hand.", "He's sat down. He's got hers.")[i] if i < 2 else "Sat down, with both elbows on the table, like somebody who's had a long evening and a good one.", **{"if": QUIET})
    m.zone("hr_hall", 54, 29, 23, 22, name="Festival cellar", indoor=True)
    m.trigger("hr_enter", 55, 30, 22, 4, [say("They're standing at the tables with their faces to the bride, and they don't turn round. Nobody turns round during the song.")], **{"if": SING})
    # ---------------- who works here
    day = {"if": "not night()"}
    m.actor("hr_radka", 12, 10, id="hr_radka", face=2); m.actor("hr_vitek", 59, 14, id="hr_vitek", face=4); m.actor("hr_lada", 15, 12, id="hr_lada", face=6, **day); m.actor("hr_bozena", 42, 11, id="hr_bozena", face=6, **day)
    m.meta["voices"] = [{"id": "hr_song", "sfx": "dr_choir", "x": 64, "y": 38, "db": -2, "fall": .42, "reach": 64, "wall": 7, "gap": [2.5, 5], "if": SING}]
    dirt(m, 16, kinds=("water_puddle", "sw_litter_b"), only=(C,))
    m.spawns = {"default": [9, 7], "ladder": [9, 7], "brick": [65, 26], "hall": [65, 31], "basin": [27, 25]}
    m.seats((12, 7), name="Chair")
    return m

if __name__ == "__main__":
    build().save()
