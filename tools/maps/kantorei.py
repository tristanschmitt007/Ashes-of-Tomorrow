"""The Kantorei (Silent District): a concert hall in which everybody has put down a coat and gone up on the stage. Lair of boss_choir.
Run: python tools/maps/kantorei.py      -> data/maps/kantorei.json
The hall is 33 by 45 tiles; its two rear walls, the organ and the seats are tools/art_lairs.py. The Choir is four metres high and walks on its hands:
the gangway and the stage are kept clear for it."""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kladivo_works import level, room, enclose, door, say, txt, fixture, snap, LAMP_COLD, LAMP_WARM, GLOW_GREEN
from hollow_court import hall, ALWAYS


def build():
    m = level("kantorei", "The Kantorei", 64, 66, "plaster", "silent_district", music="dungeon_deep", amb="bunker_hum",
              ambient=[0.36, 0.33, 0.34], dark=12, spawn_face=5,
              first_enter=[txt("The Kantorei", "Every door stands open, and behind every door there is another one standing open. The posters in the foyer are for the sixth of November 2073: A REQUIEM, FOR FORTY THOUSAND VOICES.\\n\\nThat was a joke of the field unit, somebody has written underneath. It was going to be a loudspeaker test.\\n\\nFrom the hall comes one chord. It was there before you came in. You only notice it now because you have begun to hum it.")])
    # ---- floors
    room(m, 10, 8, 42, 52, "carpet_red")               # the hall
    room(m, 10, 8, 42, 22, "wood_planks")              # the stage
    room(m, 8, 54, 42, 63, "tiles_dark")               # foyer
    room(m, 24, 54, 28, 63, "carpet_red")
    room(m, 44, 11, 47, 63, "tiles_dark")              # the artists' corridor (the way round)
    room(m, 43, 59, 43, 60, "tiles_dark")
    room(m, 49, 11, 61, 20, "carpet_red")              # green room
    room(m, 49, 22, 61, 31, "wood_planks")             # instrument store
    room(m, 49, 33, 61, 42, "wood_planks")             # music library and the manager's desk
    room(m, 49, 44, 61, 57, "concrete")                # the field unit
    enclose(m, 90)
    hall(m, 10, 8, 8, 11, "k", "abacabab", "bacabaacaba", "bo_column_k")
    # ---- doors: they all stand open, except the ones nobody was meant to see
    for x in (17, 26, 35): door(m, x, 53, "wood", floor="carpet_red", open=True, name="Hall door", desc="STALLS. It is wedged open with a hymn book.")
    door(m, 43, 15, "wood", floor="wood_planks", open=True, name="Stage door", desc="SILENCE ON STAGE, says the lamp over it. It isn't lit. It doesn't have to be.")
    door(m, 48, 15, "wood", name="Green room"); door(m, 48, 26, "wood", name="Instrument store"); door(m, 48, 37, "wood", name="Library", desc="MUSIC LIBRARY. MANAGEMENT.")
    door(m, 48, 50, "metal", name="Field unit", desc="SIGNALS TRIALS UNIT 9. AUTHORISED PERSONNEL. The lock has been drilled out, from the inside. Cables as thick as an arm go in under it.")
    # ---- the stage
    m.prop("bo_organ", 22, 9, id="kt_organ", name="The organ", desc="Five towers of pipes. The field unit has screwed its loudspeakers to the front. No air goes through the pipes any more. They sound all the same.", text="You put your hand flat on the case. It goes on through your arm and into your teeth: one chord, a hundred and twenty-four years of it.\\n\\nOn the key desk beside it every stop has been pulled out.")
    for x in (12, 16, 34, 38): m.prop("bo_riser_x", x, 9, name="Choir risers", desc="Three steps for the singers. They have gone. Their shoes stand where they stood, each pair very neatly beside the next.")
    m.prop("bo_console", 31, 12, name="Key desk", desc="Four rows of keys. All the white ones have been held down with a strip of adhesive tape.")
    m.actor("boss_choir", 26, 14, id="kt_choir", face=2)
    fixture(m, "boss_choir", "kt_mast", 20, 12)
    m.prop("bo_podium", 26, 21, name="Conductor's stand", see_through=True, desc="The score is open at the last page. At the end there is no double bar. Somebody has written over it: DA CAPO.")
    n = 0
    for r, k in ((4.2, 7), (6.4, 10), (8.6, 12)):                                   # the orchestra sat in three arcs round the conductor; the middle has been trodden flat
        for i in range(k):
            a = math.radians(8 + 164 * i / (k - 1)); x, y = round(26 + r * 1.25 * math.cos(a)), round(21 - r * .82 * math.sin(a))
            if abs(x - 26) < 5 or not m.free(x, y) or not m.free(x - 1, y) or not m.free(x + 1, y): continue
            n += 1; m.prop("bo_player_" + "abacb"[n % 5], x, y, name="Music desk", lint=False, solid=False, desc="The part is on the stand. The instrument was laid down with care, as one lays down something one is going to pick up again.")
    m.prop("bo_piano_x", 13, 16, name="Concert grand", desc="It stood nearer to the middle until something leaned on it."); m.prop("bo_drums", 38, 13, name="Kettledrums", desc="One skin has been gone through by a hand. It was larger than a hand."); m.prop("bo_harp", 16, 13, name="Harp", desc="It still has most of its strings. They are all moving, a very little.")
    for x in (11, 15, 19, 30, 34, 38): m.prop("bo_footlights", x, 23, name="Footlights", solid=False, lit=ALWAYS, lint=False, desc="Brass shells. Two lamps in each strip have given up.")
    for x in (14, 21, 31, 38): m.light(x, 21, color="#ffc27a", r=8, e=1.2, flicker=.05, z=.8)
    m.light(26, 12, color="#ffe2b0", r=13, e=1.5, flicker=.03, z=4.0)
    # ---- the stalls: thirteen rows, a gangway five wide down the middle
    for k in range(13):
        y = 25 + 2 * k
        for i, x in enumerate((12, 15, 18, 21, 29, 32, 35, 38)):
            if x == 32 and y in (31, 33): continue                                  # the chandelier came down here
            kind = "c" if (x in (29, 35) and y in (31, 33)) or (k * 7 + i * 3) % 13 == 0 else "ab"[(k * 3 + i * 5) % 7 > 3]
            m.prop("bo_stalls_" + kind, x, y, name="Row %d" % (k + 1), lint=False, desc="Every seat is taken: by a coat, by a hat, and on top of the hat a pair of headphones, laid down as neatly as clothes before a bath. The people aren't under them. They're on the stage." if kind != "c" else "Somebody got up from here in a hurry. It is the only row where anybody did.")
    m.prop("bo_chandelier", 32, 31, name="Fallen chandelier", see_through=True, desc="Eleven hundred pieces of glass. They hum too.")
    for i, x in enumerate((14, 20, 31, 37)): m.actor("boss_chorister", x, 46, id="kt_row12_%d" % (i + 1), face=6)
    for y in (29, 38, 47): m.light(26, y, color="#ffb070", r=10, e=.8, flicker=.04, z=3.0)
    for x, y in ((12, 32), (12, 44), (40, 27), (40, 40)): m.light(x, y, color="#ffb870", r=8, e=.9, flicker=.06, z=3.4)
    m.trigger("kt_hall", 24, 50, 5, 2, [say("The seats are full of coats. At the far end, in front of the organ, something is standing that was once the audience.", "quest")])
    # ---- foyer: posters, the box office, the bar; the ushers still tear tickets
    m.exit(24, 63, 5, 1, to="world"); m.spawn("default", 26, 61); m.spawn("from_world", 26, 61)
    for x in (13, 21, 31, 39): m.prop("bo_column_k", x, 57, name="Column", lint=False)
    m.prop("counter", 9, 55, name="Box office", text="HOUSE FULL.\\n\\nOn the counter lies the seating plan. Every seat has been crossed out in pencil, one at a time, by somebody who pressed harder with each of them. Row twelve has been crossed out twice.")
    m.container("safe", 8, 58, items=[["coin", 190], ["val_ring", 2], ["junk_forms", 1]], lock=50, name="Box office safe")
    for y in (60,): m.prop("bo_coats_x", 9, y, name="Cloakroom", desc="Not many. Most of them kept their coats on, because the heating had gone. They only took them off when they went up."); m.prop("bo_coats_x", 9, 62, name="Cloakroom", desc="Row two. The last hook has a policeman's cap on it.")
    m.prop("notice_board", 19, 54, name="Tonight", text="THE KANTOREI\\nSATURDAY, 6 NOVEMBER 2073, 20:00\\n\\nA REQUIEM, FOR FORTY THOUSAND VOICES\\nwith the kind assistance of SIGNALS TRIALS UNIT 9\\n\\nHeadsets are provided. Please put them on when the light goes green. Please do not take them off.\\n\\nTHERE WILL BE NO INTERVAL.")
    m.prop("bench", 16, 54); m.prop("bench", 29, 54); m.prop("bench", 15, 63, view=True); m.prop("bench", 31, 63, view=True)
    m.prop("counter", 39, 54, name="Foyer bar", desc="SEKT. MINERAL WATER. PRETZELS. A row of glasses has been poured and is still waiting for the interval."); m.container("fridge", 41, 54, items=[["wine_prewar", 2], ["water_clean", 1], ["canned_fish", 1]], name="Bar cupboard"); m.prop("f_table_round", 38, 60, name="Bar table"); m.prop("chair", 37, 60, view=True, solid=False); m.prop("chair", 39, 60, view=True, solid=False)
    for x in (18, 34): m.prop("bo_candelabra", x, 58, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM))
    m.light(26, 58, color="#ffcf90", r=7, e=.7, z=3.2)
    for i, (x, y, f) in enumerate(((15, 58, 1), (35, 61, 3), (29, 56, 2))): m.actor("hollow_usher", x, y, id="kt_usher%d" % (i + 1), face=f)
    # ---- the artists' corridor and its rooms
    for y in (14, 28, 42, 56): m.prop("lamp_bunker", 47, y)
    m.prop("crate_large", 44, 32, name="Flight case", desc="DOUBLE BASS 3. FRAGILE."); m.prop("crate_large", 44, 46, name="Flight case", desc="HEADSETS, 2000. Empty."); m.prop("bench", 44, 22); m.prop("sack_pile", 47, 62)
    for x in (50, 53, 56): m.prop("desk", x, 11, name="Dressing table", desc="Powder, hairpins, a mirror with a photograph in its frame. In the photograph everybody is smiling in the same way."); m.prop("chair", x, 12, view=True, solid=False)
    m.prop("bo_coats_x", 57, 19, name="Evening dress", desc="Black, black, black, and one in red."); m.container("f_wardrobe", 60, 11, items=[["val_ring", 1], ["val_watch", 1]], name="Soloist's wardrobe", desc="A star has been painted on the door, and another one over it, larger."); m.prop("f_sideboard", 50, 19, name="Buffet"); m.prop("bo_candelabra", 61, 15, name="Standard lamp", lit=ALWAYS, light=dict(LAMP_WARM))
    m.prop("bench", 54, 16); m.prop("f_table_round", 54, 15, name="Low table")
    for x, y in ((50, 23), (52, 23), (54, 23)): m.prop("bo_player_b", x, y, name="Cello", lint=False)
    m.prop("bo_drums", 59, 23, name="Kettledrums"); m.prop("bo_harp", 57, 23, name="Harp"); m.prop("bo_piano_y", 50, 28, name="Practice piano"); m.prop("shelf", 57, 31, name="Strings and reeds"); m.container("crate_large", 60, 30, items=[["wire", 4], ["adhesive", 1], ["wood", 3]], name="Instrument maker's box"); m.prop("lamp_floor", 61, 27, light=dict(LAMP_WARM))
    for x in (49, 52, 55): m.prop("rg_drawers", x, 33, name="Scores", desc="Requiems, mostly, towards the end.")
    m.prop("desk", 58, 37, name="Manager's desk", use=["lore('bs_choir')", "xp(60)"], text="A letter to the owners, not sent:\\n\\n...regret that the Unit has now asked for the hall on a permanent basis. The first rehearsal went very well. They put on the headsets and came in together on the note without a conductor. I have never heard anything so clean.\\n\\nWhat I have not been able to get from the Unit is a time at which they will stop.")
    m.prop("rg_chair_chief", 58, 36, name="Manager's chair", view=True, solid=False); m.container("safe", 61, 34, items=[["coin", 240], ["val_medal", 1], ["power_cell", 1]], lock=60, name="Management safe"); m.prop("f_table_drawer", 52, 39, name="Copyist's table", desc="Forty thousand copies of one page with one note on it."); m.prop("chair", 52, 38, view=True, solid=False); m.prop("lamp_floor", 60, 41, light=dict(LAMP_WARM))
    # ---- the field unit: where it is fed from
    for x in (49, 51, 53, 55): m.prop("server_rack", x, 44, name="Transmitter rack", desc="CHANNEL %d. Valves the size of milk bottles, all of them lit." % ((x - 47) // 2), light=dict(GLOW_GREEN))
    fixture(m, "boss_choir", "kt_clock", 58, 45)
    m.prop("console", 51, 48, name="Mixing desk", desc="Two hundred sliders, and every one of them pushed up to the stop."); m.prop("chair", 51, 49, view=True, solid=False, name="Engineer's chair"); m.prop("radio_set", 55, 48, name="Line to the schedule office", text="AWAITING INSTRUCTIONS\\nAWAITING INSTRUCTIONS\\nAWAITING INSTRUCTIONS\\n\\nIt has been printing that every seventeen minutes, and the paper ran out in 2081.")
    m.container("f_locker_green", 61, 46, items=[["electronics", 4], ["wire", 3], ["coil_pistol", 1], ["ammo_coil", 10]], lock=40, name="Unit 9 locker"); m.container("footlocker", 61, 51, items=[["medkit", 1], ["stim", 1], ["grenade_emp", 2]], name="Operator's footlocker")
    m.prop("bed", 50, 55, name="Camp bed"); m.prop("bed", 50, 57, name="Camp bed"); m.prop("corpse_bag", 53, 56, name="The operator", text="He took the headset off. It is lying beside him, and he is the only one in the building who has kept his shoes on.\\n\\nIn his notebook, on the last page: It is not loud. That is the mistake everybody makes. It is only very, very patient. 03:17 IT TAKES A BREATH."); m.prop("lamp_bunker", 61, 55, light=dict(LAMP_COLD)); m.prop("generator", 58, 56, name="Unit generator")
    m.meta["boss"] = {"kt_choir": {"summon": snap(m, [(16, 48), (36, 48), (14, 42), (38, 42)])}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("kantorei", "OK" if build() else "HAS PROBLEMS")
