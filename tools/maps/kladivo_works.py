"""Kladivo Works (Bohemian Ring): the dead factory that still builds Foremen for Morgenrot. Lair of boss_foreman.
Run: python tools/maps/kladivo_works.py      -> data/maps/kladivo_works.json
Also holds the helpers shared by the other boss lairs (hollow_court.py, mutterschacht.py, fallen_star.py).
Rooms are carved as floor rectangles into a void map; enclose() then walls every void tile that touches floor.
"""
import sys, os, json
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
from maplib import Map

BOSSES = json.load(open(os.path.join(ROOT, 'data', 'bosses.json')))


def level(id, name, w, h, mat, region, **meta):
    meta.setdefault("outdoor", False); meta.setdefault("cutaway", "all"); meta.setdefault("weather", ["clear"])
    m = Map(id, name, w, h, floor="", region=region, **meta)
    m.mat = mat; m.mats = []
    return m

def room(m, x0, y0, x1, y1, floor):
    """Carve an interior rectangle (inclusive corners)."""
    m.fill(x0, y0, x1 - x0 + 1, y1 - y0 + 1, floor)

def enclose(m, solid=0):
    """Walls round every floor. solid: a gap between rooms of at most so many tiles becomes masonry (it would show as a black hole in the floor)."""
    for y in range(m.h):
        for x in range(m.w):
            if m.fl[y][x] != "": continue
            if any(m.inside(x + dx, y + dy) and m.fl[y + dy][x + dx] != "" for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                mat = m.mat
                for (a, b, c, d, mm) in m.mats:
                    if a <= x <= c and b <= y <= d: mat = mm
                m.wl[y][x] = mat
    if not solid: return
    seen = set()
    for y0 in range(m.h):
        for x0 in range(m.w):
            if (x0, y0) in seen or m.fl[y0][x0] != "" or m.wl[y0][x0]: continue
            part, q, rim = [], [(x0, y0)], False; seen.add((x0, y0))
            while q:
                x, y = q.pop(); part.append((x, y))
                for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if not m.inside(a, b): rim = True
                    elif (a, b) not in seen and m.fl[b][a] == "" and not m.wl[b][a]: seen.add((a, b)); q.append((a, b))
            if not rim and len(part) <= solid:
                for x, y in part: m.wall(x, y, x, y, m.mat)

def door(m, x, y, type="metal", floor="concrete", **kw):
    m.fl[y][x] = floor
    return m.door(x, y, type, **kw)

def say(text, kind="info"):
    assert "'" not in text and '"' not in text, text
    return "say('%s', '%s')" % (text, kind)

def txt(title, text):
    assert "'" not in text and "'" not in title, text
    return "show_text('%s', '%s')" % (title, text.replace("\n", "\\n"))

def fixture(m, tpl, fid, x, y, r=0, piece=None, **over):
    """Places a fixture of a boss definition (data/bosses.json) by hand; the boss extension then leaves it alone. piece = another picture than the definition has."""
    f = dict(next(f for f in BOSSES[tpl]["fixtures"] if f["id"] == fid))
    prop = f.pop("prop"); f.pop("near", None); f.pop("far", None)
    f.update(over)
    return m.prop(piece or prop, x, y, r, **f)

def snap(m, pts):
    """Moves every point to the nearest free floor tile (summon points and hazard spots must be standable)."""
    out = []
    for (x, y) in pts:
        best = None
        for j in range(m.h):
            for i in range(m.w):
                if not m.free(i, j) or [i, j] in out: continue
                d = (i - x) ** 2 + (j - y) ** 2
                if best is None or d < best[0]: best = (d, i, j)
        out.append([best[1], best[2]])
    return out

LAMP_RED = dict(color="#ff5a40", r=5, e=.6, flicker=.25, z=2.2)
LAMP_COLD = dict(color="#bfe0ff", r=6, e=.7, flicker=.06, z=2.4)
LAMP_WARM = dict(color="#ffc070", r=6, e=.8, flicker=.1, z=2.2)
GLOW_GREEN = dict(color="#5aff8a", r=3.5, e=.7, flicker=.12, z=1.0, always=True)
GLOW_SLAG = dict(color="#ff8a30", r=5, e=.9, flicker=.3, z=0.6, always=True)


def build():
    m = level("kladivo_works", "Kladivo Works", 44, 42, "brick", "bohemian_ring", music="dungeon_bunker", amb="bunker_hum",
              ambient=[0.40, 0.35, 0.33], dark=10, spawn_face=0,
              first_enter=[txt("Kladivo Works", "The gate has rusted open. Inside, against all sense, the works are running.\n\nNot well. One line in twenty still moves. But somewhere ahead metal is being poured, and has been poured, to an order nobody cancelled, every day since 2073.\n\nA time clock by the door shows a row of cards. Every card is punched IN. None is punched OUT.")])
    # ---- floors
    room(m, 17, 33, 27, 40, "concrete_cracked")        # gate hall
    room(m, 20, 26, 24, 32, "concrete")                # corridor to the pouring floor
    room(m, 4, 28, 13, 35, "wood_planks")              # works office
    room(m, 14, 34, 16, 34, "concrete")                # office passage
    room(m, 30, 27, 39, 35, "metal_plate")             # assembly hall
    room(m, 28, 34, 29, 34, "concrete")                # assembly passage
    room(m, 10, 7, 34, 24, "metal_plate")              # the pouring floor
    room(m, 10, 8, 34, 8, "metal_grate")               # crane rail
    room(m, 22, 9, 22, 24, "metal_grate")              # slag channel
    room(m, 13, 16, 31, 16, "metal_grate")
    room(m, 3, 7, 7, 12, "concrete")                   # breaker room
    room(m, 9, 10, 9, 10, "concrete")
    room(m, 5, 13, 6, 27, "concrete_cracked")          # west service corridor
    room(m, 41, 4, 41, 31, "metal_grate")              # maintenance crawlway (the way round)
    room(m, 23, 4, 40, 4, "metal_grate")
    room(m, 40, 31, 40, 31, "metal_grate")
    room(m, 16, 1, 28, 5, "concrete")                  # dispatch bay behind the Foreman
    enclose(m, 90)
    for x, y in ((14, 12), (29, 12), (14, 20), (29, 20)): m.wall(x, y, x + 1, y + 1, "concrete")      # pillars: cover on the pouring floor
    # ---- doors
    door(m, 22, 25, "blast", floor="metal_grate", open=True, name="Pouring floor door", desc="POURING FLOOR. AUTHORISED SHIFT ONLY. HARD HATS.")
    door(m, 8, 10, "metal", name="Breaker room")
    door(m, 22, 6, "metal", floor="metal_grate", lock=60, key="bs_estop_key", name="Dispatch door", desc="DISPATCH. The Foreman stands with its back to this door. The supervisor key fits it.")
    # ---- gate hall
    m.exit(20, 40, 5, 1, to="world")
    m.spawn("default", 22, 38); m.spawn("from_world", 22, 38)
    m.prop("wall_clock_post", 18, 34, name="Time clock", text="A works time clock with a rack of cards. The names have faded. Every card is punched IN at 05:58 on the sixth of November 2073.\n\nThe last slot holds a fresh card, blank, and the machine has already inked its ribbon.")
    m.prop("lamp_bunker", 26, 34); m.prop("lamp_bunker", 18, 39)
    m.prop("notice_board", 24, 33, name="Production order", text="STANDING ORDER 1 (MORGENROT)\n\nThe works will build and dispatch one overseer unit, pattern FOREMAN, per quarter, until further notice.\n\nUnits walk to their post. Units that do not arrive are replaced.\n\nNo further notice was ever posted beneath it.")
    m.prop("crate_large", 26, 37, name="Outgoing crate", desc="MORGENROT, BY HAND OF UNIT 5."); m.prop("barrel", 17, 37); m.prop("barrel", 17, 38)
    # ---- works office: the three pieces of paper the Foreman believes in
    m.prop("desk_terminal", 6, 29, id="kw_dispatch", name="Dispatch printer", desc="WORKS OFFICE. ORDERS AND COUNTERSIGNATURE. The stamp drum still turns.", once=True, used_text="The stamp drum has run dry.",
           req="skill('computing') >= 45 or skill('science') >= 55", req_fail="The printer wants an order number in a format nobody has typed for a century. Somebody good with old machines could work it out.",
           use=[say("You key in a stand-down order. The drum turns twice: issued, countersigned. The machine does not ask who you are. Nobody ever did.", "good"), "sfx('printer')", "give('bs_work_order')", "xp(100)"], light=dict(GLOW_GREEN))
    m.prop("desk", 9, 29, id="kw_roster_desk", name="Roster typewriter", desc="The shift roster for the pouring floor is still in the typewriter, at the line for RELIEF SUPERVISOR.", once=True, used_text="The roster has been amended.",
           req="skill('persuasion') >= 35 or skill('pickpocket') >= 35 or attr('INT') >= 6", req_fail="You could type a name on the roster. Making it look as if it had always been there takes a forger, a talker or a clear head.",
           use=[say("You type your own name on the line for RELIEF SUPERVISOR, in the same faded ribbon, and date it a hundred and twenty-four years ago.", "good"), "give('bs_shift_roster')", "xp(60)"])
    m.container("locker", 12, 29, items=[["bs_supervisor_tape", 1], ["junk_forms", 2], ["val_watch", 1]], lock=35, name="Supervisor locker", desc="KRAL, J. - SUPERVISOR. A padlock gone soft with rust.")
    m.container("corpse_bag", 5, 34, items=[["bs_estop_key", 1], ["junk_cigarettes", 1]], name="Supervisor Kral", desc="He sat down against the wall with his hard hat in his lap. The key chain is still round his neck.")
    m.prop("chair", 6, 30, view=True, solid=False); m.prop("chair", 9, 30, view=True, solid=False); m.prop("shelf", 4, 31, face="e"); m.prop("lamp_floor", 12, 34, light=dict(LAMP_WARM))
    m.prop("notice_board", 10, 28, name="Safety notice", text="IN AN EMERGENCY\n\n1. ISOLATE THE CRANE RAIL (breaker room, west).\n2. PRESS THE EMERGENCY STOP (pouring floor, south-west post). KEY: SUPERVISOR.\n3. DO NOT ARGUE WITH THE FOREMAN. IT IS FOLLOWING ITS ORDERS. FIND BETTER ORDERS.")
    # ---- assembly hall: the next Foreman, half built
    m.prop("conveyor", 31, 29); m.prop("conveyor", 34, 29); m.prop("machine_press", 37, 28)
    m.prop("generator", 31, 33, name="Line motor", desc="It turns one belt in twenty. That is enough.")
    m.prop("bo_unfinished_x", 34, 31, name="Unfinished unit", desc="Four legs and an empty cab on the assembly stand. A plate on the hull: FOREMAN, DESTINATION MORGENROT. The paint is this week's.")
    m.prop("crate_large", 38, 34); m.prop("lamp_bunker", 30, 28); m.light(35, 31, color="#ffd9a0", r=6, e=.9, flicker=.03, z=3.2)
    m.container("footlocker", 39, 31, items=[["electronics", 2], ["scrap_metal", 4], ["wire", 2], ["tool_kit", 1]], name="Fitter's box")
    m.prop("vent", 40, 31, id="kw_crawl", name="Maintenance crawlway", solid=False, flat=True, text="A grating has been lifted off and never put back. The crawlway behind it runs north along the outside of the pouring floor. Somebody small used to go this way to grease the crane without being seen by it.")
    # ---- breaker room and west corridor
    fixture(m, "boss_foreman", "kw_breaker", 3, 8, piece="bo_mainswitch_y", lit={"from": 0, "to": 24})
    m.prop("transformer", 3, 11); m.prop("lamp_bunker", 7, 7, light=dict(LAMP_COLD))
    m.prop("barrel", 5, 20); m.prop("rubble_pile", 6, 24, solid=False, flat=True)
    # ---- the pouring floor
    m.actor("boss_foreman", 22, 9, id="kw_foreman", face=4)
    m.actor("boss_shift_unit", 11, 14, id="kw_unit1", face=2); m.actor("boss_shift_unit", 33, 14, id="kw_unit2", face=6)
    fixture(m, "boss_foreman", "kw_estop_post", 11, 23)
    for x, y in ((12, 9), (32, 9)): m.light(x, y, **LAMP_RED)
    for x, y in ((22, 13), (22, 19), (16, 16), (28, 16)): m.light(x, y, **GLOW_SLAG)
    for x in (13, 17, 26, 30): m.prop("machine_press", x, 7, name="Forging press", desc="Four hundred tonnes. It comes down once a minute on nothing at all.")
    # the casting line, across the floor: the ladle by the channel, the moulds behind it on their bogies, filled from the middle
    HOT = dict(color="#ff8a3a", r=4, e=.9, flicker=.12, z=.9)
    m.prop("bo_ladle_x", 25, 12, name="Casting ladle", desc="Nine tonnes of steel, still liquid. It is skimmed every hour by something that does not mind the heat.", lit={"from": 0, "to": 24}, light=dict(HOT), see_through=True)
    for x in (16, 25): m.prop("bo_moulds_x", x, 17, name="Ingot moulds", desc="Four moulds on a bogie. Two are black, two are not black yet.", lit={"from": 0, "to": 24}, light=dict(HOT, r=3.5))
    m.prop("scrap_pile", 10, 17, name="Charge", desc="Scrap for the next melt: bed frames, railings, a bicycle."); m.prop("barrel", 10, 20); m.prop("barrel", 10, 21); m.prop("crate_large", 33, 21, name="Castings"); m.prop("crate", 34, 20); m.prop("pipe_cluster", 33, 18)
    m.prop("lamp_bunker", 10, 24); m.prop("lamp_bunker", 34, 24)
    m.trigger("kw_floor", 20, 23, 5, 2, [say("The pouring floor. Heat comes off it in slow waves. On a rail under the roof something with four legs and a hook is doing a job, and a red lamp under its cab is sweeping the floor like a lighthouse.", "quest")])
    # ---- dispatch bay (reached with the supervisor key, or round the crawlway)
    m.container("safe", 17, 2, items=[["power_cell", 2], ["electronics", 4], ["coin", 180], ["steel_plate", 3]], lock=55, name="Dispatch safe")
    m.container("crate_large", 27, 2, items=[["scrap_metal", 8], ["ammo_762", 30], ["grenade_emp", 1]], name="Spares crate")
    m.prop("notice_board", 20, 1, name="Dispatch ledger", use=["lore('bs_foreman')", "xp(60)"], text="DISPATCHED TO MORGENROT, ON FOOT\n\nUnit 1 - 2073 - arrived.\nUnit 2 - 2101 - arrived.\nUnit 3 - 2140 - not arrived. Replaced.\nUnit 4 - 2141 - arrived.\nUnit 5 - in build.\n\nA unit takes nineteen days to walk to the Basin. Nothing on the road has ever stopped one for long.")
    m.prop("lamp_bunker", 24, 1, light=dict(LAMP_COLD)); m.prop("crate", 25, 5)
    m.meta["boss"] = {"kw_foreman": {"summon": snap(m, [(11, 11), (11, 18), (33, 11), (33, 18)]),
                                     "hazards": {"steam": snap(m, [(16, 13), (23, 15), (28, 13), (18, 19), (26, 19), (23, 21)])}}}
    ok = m.validate()
    m.save()
    return ok


if __name__ == "__main__":
    print("kladivo_works", "OK" if build() else "HAS PROBLEMS")
