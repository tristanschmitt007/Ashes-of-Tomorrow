"""Platform Nordstern, the open deck, twenty metres over the sea.
Run: ~/tools/venv/bin/python tools/maps/nordstern_top.py [--ascii]      -> data/maps/nordstern_top.json
The deck is x 20-91, y 20-75, its middle (and that of the rig) is (56, 48). Quarters x 22-35, y 42-71 with the door at (36, 58); derrick round (58, 42); crane round (78, 64), its hook over the sea at (102, 64);
helideck round (46, 81), outside the front edge; flare at the far end of its arm, which starts at (86, 26), with the valve at (82, 26). What lies below is platform_nordstern.json at this minute (scripts/world/ext/rig.gd)."""
import sys, os, random, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import maplib
from maplib import Map
W, H = 116, 100
def say(t, kind="info"): return "say('%s', '%s')" % (t.replace("'", "\\'"), kind)
m = Map("nordstern_top", "The deck of the Nordstern", W, H, floor="", music="wasteland", amb="wind", region="drowned_coast", biome="coast", weather=["overcast", "fog", "rain", "overcast", "clear", "storm"], spawn_face=2, lean=3.5, on_enter=["shells()"],
        first_enter=["show_text('The deck', 'Wind. After that, for a while, nothing else.\\n\\nThen the size of it. One could hold a market up here, and a fair beside it. The tower in the middle goes up until it stops being a tower and is only lines. A yellow crane is holding a container out over the sea, at arm\\'s length, and has been doing so for sixteen years. At the edge lies a helicopter with its legs under it, like something that has flown against a window.\\n\\nAnd on the long arm at the far corner the flame stands, as tall as a house, and roars, and bends down to you when the wind lets it.\\n\\nSomebody has hung out washing.')", "set_flag('ns_been_up')", "xp(60)"])
m.rng = R = random.Random(198111); P = m.prop; C = m.container; S, G = "deck_steel", "metal_grate"
OIL = dict(color="#ffb668", r=6, e=1.0, flicker=.12, z=1.4); LAMP = dict(color="#ffd9a0", r=8, e=1.0, flicker=.03, z=3.2)
m.fill(20, 20, 72, 56, S); [m.fill(*r, G) for r in ((41, 35, 6, 5), (60, 66, 6, 5), (55, 39, 6, 6), (38, 21, 16, 6), (78, 28, 8, 2))]      # gratings where something may run down: round the hatches, the well, under the silos, in front of the valve
OCT = [(x, y) for x in range(34, 58) for y in range(69, 93) if abs(x + .5 - 46) <= 11 and abs(y + .5 - 81) <= 11 and abs(x + .5 - 46) + abs(y + .5 - 81) <= 15.3]
for x, y in OCT: m.fl[y][x] = S
m.meta["rig"] = {"body": {"pic": "np_body", "x": 56, "y": 48, "drop": 20}, "below": {"map": "platform_nordstern", "at": [146, 78], "here": [56, 48], "drop": 20, "things": [["np_cage", 80, 85]]},
                 "flares": [{"id": "ns", "x": 95.8, "y": 17.3, "h": 9.3, "size": 7.5, "r": 52, "if": "not flag('ns_dark') and not flag('ns_burnt')", "low": "flag('ns_low') or flag('ns_salv')"}],
                 "plumb": [{"pic": "np_kran_rope", "x": 102, "y": 64, "h": 24.95, "up": -24.95, "if": "not flag('ns_dropped')"}, {"pic": "np_sling", "x": 102, "y": 64, "h": 24.95, "up": -25.9, "if": "not flag('ns_dropped')"}, {"len": 42, "x": 102, "y": 64, "h": 24.95, "if": "flag('ns_dropped')"}]}
m.meta["voices"] = [{"id": "flare", "amb": "flare", "x": 92, "y": 21, "db": -7, "fall": .35, "reach": 70, "if": "not flag('ns_dark') and not flag('ns_burnt')"}]
# ---- what was built
P("np_quarters", 22, 42, id="nt_quarters", name="The quarters", desc="Three storeys for forty-seven men, and on top of them a room of glass. There's a light in it."); m.exit(36, 58, 1, 2, "map:nordstern_quarters:deck", name="Into the quarters"); m.spawn("quarters", 38, 59)
P("np_derrick_low", 51, 35, id="nt_derrick0", solid=False, name="The derrick", desc="Between its feet the hole goes down, three thousand metres of it, and what comes up goes along that pipe to the flame."); P("np_derrick", 51, 35, id="nt_derrick", solid=False, zb=14, name="The derrick", desc="Thirty-eight metres. The pipes still stand in it, all leaning to the same side, like people on a tram.")
for a in ((51, 35), (63, 35), (51, 47), (63, 47)): m.block(*a, 2, 2, 1)
m.block(56, 40, 4, 4, 2); m.block(59, 49, 3, 3, 2)
P("np_kran_w", 72, 57, id="nt_crane", solid=False, name="The crane", dialogue="ns_crane", desc="HARRIER 07. It was lifting a container when it happened, and nobody ever told it that it could put it down."); P("np_kran_o", 78, 57, id="nt_crane2", solid=False, name="The crane", dialogue="ns_crane"); P("np_kran_top", 72, 57, id="nt_crane3", solid=False, zb=14, see_through=True)
for x in (72, 81): m.block(x, 57, 3, 14, 2)
m.light(80, 63, "#ffc878", 5, .9, .08, 10.5, **{"if": "not flag('ns_wim_down')"})
P("np_heli", 34, 69, flat=True, solid=False, id="nt_pad", name="The helideck"); P("np_wreck", 41, 75, solid=False, id="nt_wreck", zb=3, name="The helicopter", dialogue="ns_heli", desc="NORTH SEA HELICOPTERS. It came at two in the night to fetch eleven people, and it was told that there were only the dead left to fetch. It landed anyway."); m.block(43, 76, 6, 7, 2)
P("np_boom", 85, 25, id="nt_boom", name="The arm of the flare", desc="Thirteen metres out over nothing. There's a walkway on it. She used to go out there, she says, when she was fifty."); P("np_valve", 80, 25, id="nt_valve", name="The valve", dialogue="ns_valve", desc="A pipe as thick as a thigh and two red wheels. In the lee of some tin stands a chair with a blanket on it. You can see from the plates where the feet go.", light=dict(OIL)); m.keep.update((x, y) for x in range(77, 89) for y in range(28, 34))
for x, y in ((66, 33), (66, 26)): P("np_pipes_x", x, y, name="Drill pipe", desc="Nine metres the length. When the wind's right they play, all of them, one note.")
for n, x in (("a", 39), ("b", 44), ("a", 49)): P("np_silo_%s" % n, x, 22, name="Silo", desc="CEMENT. It's all one piece by now.")
P("np_winch_x", 24, 24, name="Anchor winch", desc="The cable hangs straight down. It was cut, or it parted; at any rate it was a relief to somebody."); P("np_winch_x", 84, 70, name="Anchor winch")
P("np_hatch_x", 42, 36, id="nt_stair_a", name="Stair A", to="map:nordstern_machine:stair_a", desc="Down to the machine deck. STAIR A. MIND THE SLOPE, somebody has added."); m.spawn("stair_a", 44, 41); P("np_hatch_x", 61, 67, id="nt_stair_b", name="Stair B", to="map:nordstern_machine:stair_b", desc="Down to the workshop."); m.spawn("stair_b", 63, 72)
C("np_boat_y", 21, 33, id="nt_boat", loot="ns_boat", name="Lifeboat two", desc="The one that never left. Its door stands open. Inside there are twenty-four rations of everything, or there were, and twenty-four places, each with a belt.")
for x, y in ((37, 44), (37, 48), (88, 42), (88, 46)): P("np_vent", x, y, name="A vent", desc="It breathes. In, mostly.")
T = ("#c9a46a", "#8fa7b0", "#b0786a")
for i, (x, y, kw) in enumerate(((49, 55, {}), (49, 58, {}), (49, 55, dict(lift=2.6, solid=False, zb=30)), (57, 58, {}))): P("cargo_container", x, y, name="Container", desc=("NORDSTERN, GALLEY. Empty tins, rinsed and sorted by size.", "NORDSTERN, LAUNDRY.", "It was put up there by the crane, and there it stays.", "NORDSTERN. Somebody has cut a window in it, and then thought better of it.")[i], tint=T[i % 3], **kw)
P("crate_large", 57, 61, name="Deck cargo"); P("crate_large", 57, 62, name="Deck cargo"); P("crate", 58, 61, name="Deck cargo"); P("crate", 58, 62, name="Deck cargo"); C("crate", 59, 61, loot="ns_gear", name="Deck cargo")
# ---- what was painted on it: where a man may walk, where the containers stand (within reach of the crane), what has to stay clear
for i, (x, y) in enumerate(((49, 55), (49, 58), (49, 61), (57, 55), (57, 58), (57, 61))): P("np_bay_" + "abcdef"[i], x, y, flat=True, solid=False, name="Bay %s" % "ABCDEF"[i])
for x, y in ((46, 39), (46, 58), (46, 64), (66, 64), (46, 28), (64, 28), (64, 22)): P("np_cross", x, y, flat=True, solid=False, name="Walkway")
for x, y in ((38, 58), (42, 58), (48, 64), (52, 64), (56, 64), (60, 64), (68, 64), (48, 28), (52, 28), (56, 28), (60, 28), (66, 22), (70, 22), (74, 22)): P("np_lane_x", x, y, flat=True, solid=False, name="Walkway", desc="Two yellow lines. Whoever stayed between them had nothing to fear from the crane.")
for x, y in ((46, 41), (46, 45), (46, 49), (46, 53), (46, 60), (46, 66), (46, 30), (46, 34), (66, 66), (64, 24)): P("np_lane_y", x, y, flat=True, solid=False, name="Walkway", desc="Two yellow lines. Whoever stayed between them had nothing to fear from the crane.")
for x, y in ((42, 39), (61, 70), (59, 52)): P("np_keep_x", x, y, flat=True, solid=False, name="KEEP CLEAR")
for x, y in ((70, 57), (70, 61), (70, 66)): P("np_keep_y", x, y, flat=True, solid=False, name="KEEP CLEAR", desc="The crane goes up and down here on its rails. Went.")
# ---- what she has made of it
P("water_tank", 36, 53, name="Rain", desc="From the roof, through a stocking."); P("bench", 68, 73, view=True, name="A bench", desc="From here one sees the coast. There's a mark on the rail, where a lamp goes."); P("lamp_post", 37, 56, name="The lamp by the door", light=dict(LAMP)); P("lamp_post", 65, 72, name="A lamp", light=dict(LAMP)); P("lamp_post", 41, 39, name="A lamp", light=dict(LAMP))
P("barrel", 84, 74, name="Grease"); P("barrel", 85, 74, name="Grease"); C("w_toolbox", 78, 26, loot="ns_tools2", name="Her toolbox", desc="Every spanner but one.", use=["add_num('ns_took', 1)"])
m.light(29, 73, "#ffc878", 4.5, .8, .05, 5.2); P("np_fire", 24, 72, id="nt_fire", lit={}, name="The fire stair", desc="A door on each floor, and a landing in front of it. The one on the second floor has no handle on this side; on the first floor it has, and it has been oiled."); m.exit(36, 72, 1, 1, "map:nordstern_quarters:fire", name="Up the fire stair"); m.spawn("fire", 37, 73)
# ---- the edges
for x in range(20, 92, 4):
    P("np_rail_x", x, 19, solid=False, name="The rail")
    if not 32 <= x <= 55: P("np_rail_x", x, 75, name="The rail", desc="Twenty metres of air, and then the sea, or the sand, depending on when you look.")
for i, y in enumerate(range(20, 76, 4)):
    P("np_rail_y", 19, y, solid=False, name="The rail"); P("np_rail_b_y" if i in (5, 10) else "np_rail_y", 91, y, name="The rail", desc="Something has bent it outwards. Or inwards, and it's been bent back.")
m.spawn("default", 44, 41)
m.actor("ns_wim", 74, 72, id="ns_wim_deck", face=2, **{"if": "flag('ns_wim_down') and not flag('ns_wim_home')"})
from maps.nordstern_in import AWAY, UNITS
m.meta["on_enter"] = ["shells()"] + UNITS; m.actor("ns_unit_deck", 66, 50, id="ns_unit2", face=6)
maplib.daily("nordstern_top", {"ns_unit2": [[0, "guard", [[67, 48], [72, 22], [47, 30], [40, 47]]]]})
m.actor("ns_ruta_valve", 84, 29, id="ns_ruta_valve", face=6, **{"if": "not flag('ns_ruta_gone') and " + AWAY})
for i, (x, y) in enumerate(((36, 30), (88, 56), (60, 73))): m.actor("ns_climber", x, y, id="ns_up%d" % i, wander=5, **{"if": "flag('ns_dark')"})      # nothing keeps them below any more
if __name__ == "__main__": m.save()
