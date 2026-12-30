"""Tristan's building shells (assets/roofs/tb_*) as enterable buildings.   (A40)
Run: ~/tools/venv/bin/python tools/buildings.py [--ascii]     -> data/buildings.json
This file is the source; data/buildings.json is generated from it and read by scripts/systems/buildings.gd (generated
places, Sites), scripts/world/ext/shells.gd (drawing) and by map scripts through stamp() below (tools/maps/roadhouse.py).

A shell is the rendered outside of a whole building. Its footprint (manifest size) is the bounding box of the model, so
porches, steps and canopies lie inside the footprint and the walls do not always stand on its border. The plan says
what every tile of the footprint is. Rows are y (top = far side), columns are x; +x is screen right-down, +y left-down.
  #  wall                         _  floor inside
  D  outer door                   d  inner door (wood, open)        G / g  open gap in an outer / inner wall
  ,  porch, steps: paved, walkable, the shell fades here            :  open ground under a canopy, the shell fades here
  .  open ground inside the footprint: the shell stays
  x  blocked: the "block" prop stands there (default barrel)    -  |  railing along x / along y    P  see "legend" (a thing painted on the shell)
The main door is on the +x face (side "e") or the +y face (side "s"), where the picture shows it; "out" is the tile in
front of it outside the footprint: a path has to end there.
Layout props: [prop or [alternatives], x, y, r, {extra}], relative to the footprint. extra: any map prop key, and
"opt": probability, "c": loot table (container), "lock": n. Furniture with a front stands against the two far walls
(small x or small y) so that it faces the room and the camera; orient() sets its r from the wall and from the "front"
key of data/props.json, so the r written here only matters in a corner and for free-standing pieces.
"base" (generated): for every 12 px column of the picture the lowest opaque row; shells.gd sorts the strips by it."""
import json, os, sys
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
STEP = 12

B = {}
def building(id, **kw):
    B[id] = kw

# ---------------------------------------------------------------------------------------------- service station
building("tb_station", name="Filling station", kind="station", size=[13, 16], side="e", out=[8, 13], mat="concrete", floor="tiles_dark",
         porch="concrete", door="metal", legend={"P": {"prop": "g_gas_pump", "name": "Fuel pump"}}, block="w_warning_post",
         plan=["######.......",
               "#____G.......",
               "#____G.......",
               "#____#.......",
               "#____#.......",
               "#____#.......",
               "#____#.......",
               "###d###......",
               "#_____#::::..",
               "#_____#:::x..",
               "#_____#:::P..",
               "#_____#:::P..",
               "#_____#,::x..",
               "#_____D,:::..",
               "#_____#......",
               "#######......"],
         layouts=[dict(id="station", role="shop", keeper=[3, 12], free=[3, 4], props=[
             ["shelf", 1, 8], ["shelf", 2, 8], [["f_pantry_blue", "shelf"], 4, 8], ["shelf", 5, 8],
             [["f_sideboard", "crate"], 1, 9, 1, {"name": "Sideboard"}], [["w_fridge", "fridge"], 1, 10, 1, {"name": "Cooler"}],
             [["g_vending", "w_vending"], 1, 14, 0], ["counter", 4, 11, 1, {"name": "Shop counter"}], ["w_lantern_t", 4, 11, 0, {"zb": 6, "solid": False}],
             ["crate", 5, 14, 0, {"name": "Crate of fan belts"}], [["f_table_round", "table_round"], 2, 13, 0, {"opt": .7}],
             [["f_workbench", "w_workbench"], 1, 1, 0], [["f_tool_cabinet", "locker"], 3, 1, 0], [["f_lockers_red", "locker"], 2, 1, 0],
             ["barrel", 1, 4], ["scrap_pile", 1, 6, 0, {"opt": .8}], ["w_toolbox", 4, 5, 0, {"opt": .7}], [["w_floodlight", "lamp_floor"], 1, 3]]),
                  dict(id="station_ruin", role="ruin_shop", keeper=[3, 12], free=[3, 4], props=[
             ["shelf_empty", 1, 8], ["shelf_empty", 2, 8], [["f_pantry_blue", "shelf_empty"], 4, 8, 0, {"opt": .7}],
             [["g_vending", "w_vending"], 1, 14, 0, {"opt": .7}], ["counter", 4, 11, 1], ["rubble_pile", 2, 13, 0, {"opt": .6}],
             ["w_crate_broken", 1, 10, 0, {"opt": .7}], [["f_tool_cabinet", "locker"], 3, 1, 0, {"opt": .8}], ["scrap_pile", 1, 5],
             ["barrel", 1, 1], ["w_toxic_barrels", 2, 3, 0, {"opt": .5}], ["rubble_pile", 4, 4, 0, {"opt": .6}]])])

# ---------------------------------------------------------------------------------------------- diner
building("tb_diner", name="Diner", kind="diner", size=[8, 14], side="e", out=[8, 7], mat="plaster", floor="tiles_dark", porch="concrete", door="wood",
         plan=["#######.",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#_____D,",
               "#_____#,",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#_____#.",
               "#######."],
         layouts=[dict(id="diner", role="inn", keeper=[1, 4], free=[3, 11], props=[
             [["w_fridge", "fridge"], 1, 1, 0, {"name": "Diner fridge"}], [["f_dresser_kitchen", "shelf"], 2, 1, 0, {"name": "Bar dresser"}], ["stove", 3, 1, 0, {"name": "Range"}],
             ["counter", 2, 2, 1, {"name": "Counter"}], ["counter", 2, 4, 1, {"name": "Counter"}], ["counter", 2, 6, 1, {"name": "Counter"}],
             ["chair", 3, 3, 0, {"solid": False, "name": "Stool"}], ["chair", 3, 5, 0, {"solid": False, "name": "Stool"}],
             [["f_table_diner", "table_r"], 5, 2, 0, {"name": "Booth"}], ["chair", 4, 2, 0, {"solid": False}], ["chair", 4, 3, 0, {"solid": False}],
             [["f_table_diner", "table_r"], 5, 10, 0, {"name": "Booth"}], ["chair", 4, 10, 0, {"solid": False}], ["chair", 4, 11, 0, {"solid": False}],
             ["w_jukebox", 1, 9, 0], ["w_crate_bottles", 5, 1, 0, {"name": "Empties"}],
             ["bunk", 1, 11, 1, {"name": "Back-room cot", "use": ["pay(10)", "rest(8)"], "req": "money() >= 10", "req_fail": "A cot is 10 tokens a night, paid first."}],
             [["f_table_round", "table_round"], 3, 9, 0], ["w_lantern_t", 2, 4, 0, {"zb": 6, "solid": False}]]),
                  dict(id="diner_ruin", role="ruin_shop", keeper=[1, 4], free=[3, 11], props=[
             [["w_fridge", "fridge"], 1, 1, 0, {"opt": .7}], ["counter", 2, 2, 1], ["counter", 2, 4, 1], ["counter", 2, 6, 1, {"opt": .6}],
             [["f_table_diner", "table_r"], 5, 2, 0], [["f_table_diner", "table_r"], 5, 10, 0, {"opt": .7}], ["w_jukebox", 1, 9, 0, {"opt": .6}],
             ["rubble_pile", 3, 8, 0, {"opt": .7}], ["w_crate_broken", 1, 12, 0, {"opt": .7}], ["corpse_bag", 3, 11, 0, {"opt": .3, "solid": False, "c": "corpse_civilian", "name": "Remains"}],
             ["w_crate_bottles", 5, 1, 0, {"opt": .6}]])])

# ---------------------------------------------------------------------------------------------- garage
building("tb_garage", name="Garage", kind="garage", size=[10, 7], side="e", out=[10, 4], mat="brick", floor="concrete", door="metal",
         plan=["##########",
               "#________#",
               "#________#",
               "#________#",
               "#________G",
               "#________G",
               "##########"],
         layouts=[dict(id="workshop", role="workshop", keeper=[4, 3], free=[6, 2], props=[
             [["f_workbench", "w_workbench"], 1, 1, 0, {"name": "Workbench"}], [["f_tool_cabinet", "locker"], 3, 1, 0], [["f_lockers_red", "locker"], 4, 1, 0],
             ["shelf", 5, 1, 0, {"name": "Parts shelf"}], ["machine_press", 6, 1, 0, {"opt": .8}], ["barrel", 8, 1],
             ["w_toolbox", 2, 1, 0, {"opt": .8, "solid": False}], ["scrap_pile", 1, 5, 0, {"opt": .7}], [["w_floodlight", "lamp_floor"], 1, 4]]),
                  dict(id="garage_ruin", role="ruin_store", keeper=[4, 3], free=[6, 2], props=[
             [["f_workbench", "w_workbench"], 1, 1, 0, {"opt": .7}], [["f_tool_cabinet", "locker"], 3, 1, 0, {"opt": .8}], ["shelf_empty", 5, 1],
             ["barrel", 8, 1], ["w_toxic_barrels", 6, 1, 0, {"opt": .5}], ["scrap_pile", 1, 5], ["rubble_pile", 5, 3, 0, {"opt": .6}],
             ["w_crate_broken", 2, 3, 0, {"opt": .6}], ["w_chest_locked", 1, 3, 0, {"opt": .35}]])])

# ---------------------------------------------------------------------------------------------- trader's shack with a counter under an awning
building("tb_shop", name="Trading post", kind="shop", size=[9, 9], side="s", out=[4, 9], mat="wood", floor="wood_planks", porch="wood_planks", door="wood",
         plan=["######--.",
               "#____#__.",
               "#____#__.",
               "#____#__.",
               "#____g__.",
               "#____#__.",
               "#____#__.",
               "####D#--.",
               "....,...."],
         layouts=[dict(id="shop", role="shop", keeper=[8, 3], free=[2, 4], props=[
             ["counter", 7, 1, 1, {"name": "Counter"}], ["counter", 7, 3, 1, {"name": "Counter"}], ["counter", 7, 5, 1, {"name": "Counter"}],
             ["shelf", 1, 1], ["shelf", 2, 1], [["f_pantry_blue", "shelf"], 3, 1], [["f_sideboard", "crate"], 1, 3, 1], ["crate_large", 1, 5], ["sack_pile", 1, 6],
             [["w_crate_wood", "crate"], 6, 1], ["sack_pile", 6, 6], ["w_lantern_t", 7, 3, 0, {"zb": 6, "solid": False}]]),
                  dict(id="shop_ruin", role="ruin_shop", keeper=[6, 3], free=[2, 4], props=[
             ["counter", 7, 1, 1], ["counter", 7, 3, 1], ["shelf_empty", 1, 1], ["shelf_empty", 2, 1], [["f_pantry_blue", "shelf_empty"], 3, 1, 0, {"opt": .6}],
             ["w_crate_broken", 1, 5, 0, {"opt": .7}], ["rubble_pile", 6, 6, 0, {"opt": .6}], [["w_crate_wood", "crate"], 6, 1, 0, {"opt": .6}], ["w_chest_locked", 1, 3, 0, {"opt": .3}]])])

# ---------------------------------------------------------------------------------------------- homes
building("tb_ranch", name="Ranch house", kind="home", size=[9, 12], side="e", out=[9, 6], mat="wood", floor="wood_planks", porch="concrete", door="wood",
         plan=["#######..",
               "#_____#..",
               "#_____#..",
               "#_____#..",
               "##d####..",
               "#_____#,,",
               "#_____D,,",
               "#_____#..",
               "#_____#..",
               "#_____#..",
               "#_____#..",
               "#######.."],
         layouts=[dict(id="home", role="house", free=[3, 2], props=[
             ["bed", 3, 1], [["f_wardrobe", "locker"], 1, 1, 0], ["footlocker", 5, 1, 0, {"c": "locker", "name": "Footlocker", "opt": .7}], [["f_lockers_red", "shelf_empty"], 1, 3, 1, {"opt": .5}],
             [["f_dresser_kitchen", "shelf"], 3, 5, 0], ["stove", 4, 5], [["f_pantry_blue", "shelf"], 1, 5, 1], [["f_sideboard", "crate"], 1, 7, 1],
             [["f_table_drawer", "table_r"], 3, 7, 0], ["chair", 2, 7, 0, {"solid": False}], ["chair", 4, 8, 0, {"solid": False}], ["w_lantern_t", 3, 7, 0, {"zb": 6, "solid": False}],
             [["w_crate_wood", "crate"], 1, 10, 0, {"opt": .5}], ["barrel", 5, 10, 0, {"opt": .4}]]),
                  dict(id="home_ruin", role="ruin_home", free=[3, 2], props=[
             ["bed", 3, 1, 0, {"opt": .8}], [["f_wardrobe", "locker"], 1, 1, 0, {"opt": .8}], ["footlocker", 5, 1, 0, {"c": "locker", "name": "Footlocker", "opt": .6}],
             [["f_dresser_kitchen", "shelf_empty"], 3, 5, 0, {"opt": .7}], [["w_fridge", "fridge"], 1, 5, 1, {"opt": .6}], [["f_table_drawer", "table_r"], 3, 7, 0, {"opt": .7}],
             ["rubble_pile", 4, 9, 0, {"opt": .7}], ["rubble_pile", 5, 3, 0, {"opt": .4}], ["corpse_bag", 2, 9, 0, {"opt": .25, "solid": False, "c": "corpse_civilian", "name": "Remains"}],
             ["w_crate_broken", 1, 10, 0, {"opt": .6}], ["w_medkit_box", 5, 7, 0, {"opt": .3}]])])

building("tb_farm", name="Farmhouse", kind="home", size=[7, 10], side="e", out=[7, 6], mat="wood", floor="wood_planks", porch="wood_planks", door="wood",
         plan=["#####..",
               "#___#,|",
               "#___#,|",
               "#___#,|",
               "#___#,|",
               "#___#,,",
               "#___D,,",
               "#___#,|",
               "#___#,|",
               "#####.."],
         layouts=[dict(id="home", role="house", free=[3, 3], props=[
             ["bed", 1, 1], [["f_wardrobe", "locker"], 3, 1, 0], ["stove", 1, 3, 1], [["f_dresser_kitchen", "shelf"], 1, 4, 1],
             [["f_table_round", "table_round"], 1, 6], ["chair", 2, 6, 0, {"solid": False}], ["w_lantern_t", 1, 6, 0, {"zb": 6, "solid": False}],
             [["f_sideboard", "crate"], 1, 7, 1], ["footlocker", 1, 8, 0, {"c": "locker", "name": "Footlocker", "opt": .7}], ["barrel", 3, 8, 0, {"opt": .5}]]),
                  dict(id="home_ruin", role="ruin_home", free=[3, 3], props=[
             ["bed", 1, 1, 0, {"opt": .8}], [["f_wardrobe", "locker"], 3, 1, 0, {"opt": .7}], ["stove", 1, 3, 1, {"opt": .6}], [["f_dresser_kitchen", "shelf_empty"], 1, 4, 1, {"opt": .7}],
             ["rubble_pile", 2, 4, 0, {"opt": .6}], ["rubble_pile", 1, 6, 0, {"opt": .5}], [["f_sideboard", "crate"], 1, 7, 1, {"opt": .6}], ["w_crate_broken", 3, 8, 0, {"opt": .6}],
             ["corpse_bag", 1, 5, 0, {"opt": .25, "solid": False, "c": "corpse_civilian", "name": "Remains"}]])])
building("tb_farm_porch", name="Homestead", kind="home", size=[10, 10], side="e", out=[10, 4], mat="wood", floor="wood_planks", porch="wood_planks", door="wood",
         plan=["#######...",
               "#_____#,,.",
               "#_____#,,.",
               "#_____#,,.",
               "#_____D,,,",
               "#_____#,,,",
               "#_____#,,.",
               "#_____#,,.",
               "#######,,.",
               "xx........"],
         layouts=[dict(id="home", role="house", free=[3, 6], props=[
             ["bed", 1, 1], [["f_wardrobe", "locker"], 3, 1, 0], [["f_dresser_kitchen", "shelf"], 4, 1, 0], ["stove", 5, 1],
             [["f_pantry_blue", "shelf"], 1, 3, 1], [["f_table_trestle", "table_r"], 3, 4, 0], ["chair", 2, 4, 0, {"solid": False}], ["chair", 4, 5, 0, {"solid": False}],
             [["f_sideboard", "crate"], 1, 5, 1], ["footlocker", 1, 7, 0, {"c": "locker", "name": "Footlocker", "opt": .7}], ["sack_pile", 5, 7, 0, {"opt": .6}],
             ["bench", 7, 7, 1, {"solid": False}], ["barrel", 8, 1, 0, {"name": "Rain barrel"}], ["w_lantern_t", 3, 4, 0, {"zb": 6, "solid": False}]]),
                  dict(id="inn", role="inn", keeper=[2, 1], free=[4, 6], props=[
             ["counter", 1, 2, 0, {"name": "Bar"}], ["counter", 3, 2, 0, {"name": "Bar"}], ["w_lantern_t", 3, 2, 0, {"zb": 6, "solid": False}],
             [["f_table_round", "table_round"], 4, 4], ["chair", 3, 4, 0, {"solid": False}], ["chair", 4, 5, 0, {"solid": False}],
             ["bunk", 1, 4, 1, {"name": "Guest bunk", "use": ["pay(10)", "rest(8)"], "req": "money() >= 10", "req_fail": "A bunk is 10 tokens a night, paid first."}],
             ["bunk", 1, 6, 1, {"name": "Guest bunk", "use": ["pay(10)", "rest(8)"], "req": "money() >= 10", "req_fail": "A bunk is 10 tokens a night, paid first."}],
             [["w_barrel_stove", "stove"], 5, 7, 0], [["w_crate_bottles", "crate"], 3, 7, 0, {"name": "Empties"}],
             [["f_table_trestle", "table_r"], 7, 6, 0, {"name": "Porch table"}], ["bench", 8, 6, 1, {"solid": False}], ["barrel", 8, 1, 0, {"name": "Rain barrel"}]]),
                  dict(id="home_ruin", role="ruin_home", free=[3, 6], props=[
             ["bed", 1, 1, 0, {"opt": .7}], [["f_wardrobe", "locker"], 3, 1, 0, {"opt": .7}], [["f_dresser_kitchen", "shelf_empty"], 4, 1, 0, {"opt": .7}],
             [["f_table_trestle", "table_r"], 3, 4, 0, {"opt": .6}], ["rubble_pile", 4, 7, 0, {"opt": .7}], ["rubble_pile", 2, 3, 0, {"opt": .5}],
             ["footlocker", 1, 7, 0, {"c": "locker", "name": "Footlocker", "opt": .6}], ["w_crate_broken", 5, 5, 0, {"opt": .6}], ["barrel", 8, 1, 0, {"opt": .6}]])])
building("tb_shack", name="Plank shack", kind="hut", size=[4, 5], side="s", out=[2, 5], mat="wood", floor="wood_planks", door="wood",
         plan=["####",
               "#__#",
               "#__#",
               "#__#",
               "##D#"],
         layouts=[dict(id="hut", role="hut", free=[2, 2], props=[
             ["bed", 1, 1], [["w_barrel_stove", "stove"], 1, 2, 0], ["footlocker", 1, 3, 0, {"c": "locker", "name": "Footlocker"}]]),
                  dict(id="hut_ruin", role="ruin_home", free=[2, 2], props=[
             ["bed", 1, 1, 0, {"opt": .6}], ["w_crate_broken", 1, 3, 0, {"opt": .7}], ["footlocker", 1, 2, 0, {"c": "locker", "name": "Footlocker", "opt": .5}]])])

building("tb_caravan", name="Caravan", kind="hut", size=[3, 6], side="e", out=[3, 2], mat="scrap", floor="metal_plate", door="metal",
         plan=["###",
               "#_#",
               "#_D",
               "#_#",
               "#_#",
               "###"],
         layouts=[dict(id="hut", role="hut", free=[1, 2], props=[
             ["bed", 1, 3, 1], [["f_lockers_red", "footlocker"], 1, 1, 1, {"name": "Locker"}]]),
                  dict(id="hut_ruin", role="ruin_home", free=[1, 2], props=[
             ["bed", 1, 3, 1, {"opt": .6}], [["f_lockers_red", "footlocker"], 1, 1, 1, {"opt": .7}]])])

building("tb_container", name="Container house", kind="hut", size=[5, 8], side="e", out=[5, 2], mat="scrap", floor="metal_plate", porch="wood_planks", door="metal",
         plan=["####.",
               "#__#,",
               "#__D,",
               "#__#x",
               "#__#.",
               "#__#.",
               "#__#.",
               "####."],
         layouts=[dict(id="hut", role="hut", free=[2, 4], props=[
             [["f_locker_green", "locker"], 1, 1, 0], [["f_pantry_blue", "shelf"], 2, 1, 0], [["w_barrel_stove", "stove"], 1, 3, 0],
             ["bed", 1, 4, 1], ["footlocker", 1, 6, 0, {"c": "locker", "name": "Footlocker"}], ["crate", 2, 6, 0, {"opt": .6}]]),
                  dict(id="store", role="store", free=[2, 4], props=[
             [["f_locker_green", "locker"], 1, 1, 0], ["shelf", 2, 1, 0], ["crate_large", 1, 3], ["sack_pile", 1, 4], ["barrel", 1, 5],
             [["w_crate_wood", "crate"], 1, 6], ["w_ammo_box", 2, 6, 0, {"opt": .4, "lock": 35}]]),
                  dict(id="hut_ruin", role="ruin_store", free=[2, 4], props=[
             [["f_locker_green", "locker"], 1, 1, 0, {"opt": .8}], ["shelf_empty", 2, 1, 0], ["w_crate_broken", 1, 3, 0, {"opt": .7}], ["bed", 1, 4, 1, {"opt": .5}],
             ["w_trunk_duffel", 1, 6, 0, {"opt": .4}], ["rubble_pile", 2, 6, 0, {"opt": .5}]])])

# ---------------------------------------------------------------------------------------------- farm buildings
building("tb_barn", name="Barn", kind="barn", size=[14, 7], side="e", out=[14, 3], mat="wood", floor="dirt", door="wood",
         plan=["##############",
               "#____________#",
               "#____________#",
               "#____________G",
               "#____________G",
               "#____________#",
               "##############"],
         layouts=[dict(id="barn", role="store", free=[6, 3], keeper=[9, 2], props=[
             ["sack_pile", 1, 1], ["sack_pile", 2, 1], ["crate_large", 4, 1], ["crate_large", 5, 1, 0, {"opt": .7}], ["barrel", 7, 1], ["barrel", 8, 1, 0, {"opt": .7}],
             [["w_crate_wood", "crate"], 10, 1], [["f_tool_cabinet", "locker"], 11, 1, 0], [["f_table_trestle", "table_r"], 1, 3, 0, {"name": "Trestle"}],
             ["sack_pile", 3, 5, 0, {"opt": .7}], ["sack_pile", 4, 5, 0, {"opt": .5}], ["barrel", 9, 5, 0, {"opt": .6}], [["w_lantern", "lamp_floor"], 12, 1, 0, {"solid": False}]]),
                  dict(id="barn_ruin", role="ruin_store", free=[6, 3], keeper=[9, 2], props=[
             ["sack_pile", 1, 1, 0, {"opt": .6}], ["crate_large", 4, 1, 0, {"opt": .7}], ["barrel", 7, 1], ["w_crate_broken", 10, 1], [["f_tool_cabinet", "locker"], 11, 1, 0, {"opt": .6}],
             ["rubble_pile", 3, 3, 0, {"opt": .6}], ["w_chest_locked", 1, 5, 0, {"opt": .4}], ["w_trunk_duffel", 12, 1, 0, {"opt": .35}], ["bone_pile", 8, 4, 0, {"opt": .5, "solid": False}],
             ["w_crate_broken", 5, 5, 0, {"opt": .6}]])])

building("tb_greenhouse", name="Greenhouse", kind="greenhouse", size=[6, 9], side="s", out=[2, 9], mat="brick", floor="dirt", porch="concrete", door="wood",
         plan=["######",
               "#____#",
               "#____#",
               "#____#",
               "#____#",
               "#____#",
               "#____#",
               "##D###",
               "..,..."],
         layouts=[dict(id="greenhouse", role="greenhouse", free=[3, 5], keeper=[2, 4], props=[
             [["f_table_trestle", "table"], 2, 1, 1, {"name": "Potting bench"}], ["barrel", 1, 1, 0, {"name": "Water butt"}],
             [["g_bush_berry", "bush_sloe", "bush_dry"], 1, 2], ["w_spikefruit", 1, 3], [["g_bush_berry", "bush_sloe", "bush_dry"], 1, 4], ["w_rosette", 1, 5], ["w_spikefruit", 1, 6],
             ["w_rosette", 4, 2], [["g_fern", "w_rosette"], 4, 3], ["w_spikefruit", 4, 4], ["w_rosette", 4, 5],
             ["sack_pile", 4, 6, 0, {"name": "Seed sacks"}], [["w_crate_wood", "crate"], 4, 1, 0, {"opt": .6}]]),
                  dict(id="greenhouse_ruin", role="ruin_store", free=[3, 5], keeper=[2, 4], props=[
             [["f_table_trestle", "table"], 2, 1, 1, {"opt": .7}], [["g_bush_thorn", "bush_dry"], 1, 1], [["g_fern", "grass_tuft"], 1, 4, 0, {"solid": False}],
             [["g_bush_berry", "bush_dry"], 1, 6, 0, {"opt": .6}], [["g_weeds", "grass_tuft"], 4, 2, 0, {"solid": False}], [["g_bush_round", "bush_dry"], 4, 4],
             ["w_crate_broken", 4, 6, 0, {"opt": .7}], ["w_mushrooms", 3, 3, 0, {"solid": False, "opt": .6}]])])

# ---------------------------------------------------------------------------------------------- camp and service buildings
building("tb_infirmary", name="Infirmary hut", kind="infirmary", size=[12, 7], side="e", out=[12, 3], mat="scrap", floor="tiles_clinic", porch="wood_planks", door="metal",
         plan=["##########..",
               "#________#..",
               "#________#..",
               "#________D,,",
               "#________#,,",
               "#________#x.",
               "##########.."],
         layouts=[dict(id="clinic", role="clinic", keeper=[6, 4], free=[8, 4], props=[
             ["bed_hospital", 1, 1], ["iv_stand", 3, 1, 0, {"solid": False}], ["bed_hospital", 4, 1],
             ["medical_cabinet", 6, 1, 0, {"c": "medicine_cabinet", "lock": 45, "name": "Medicine cabinet"}], [["f_lockers_blue", "locker"], 7, 1, 1],
             ["sink", 1, 3, 1], [["f_lockers_red", "locker"], 1, 4, 0], ["operating_table", 3, 3, 0, {"opt": .6}], [["f_trolley_med", "crate"], 5, 3, 0],
             [["f_desk_metal", "desk"], 6, 5, 0, {"name": "Duty desk"}], ["w_desk_lamp", 6, 5, 0, {"zb": 6, "solid": False}], ["bed_hospital", 3, 5, 0, {"opt": .8}]]),
                  dict(id="barracks", role="barracks", keeper=[7, 3], free=[8, 4], props=[
             ["bunk", 1, 1], ["bunk", 3, 1], ["bunk", 5, 1, 0, {"opt": .7}], [["f_lockers_blue", "locker"], 7, 1, 1, {"name": "Lockers"}],
             ["locker", 1, 3, 1, {"c": "footlocker_military", "lock": 45, "name": "Arms locker"}], [["f_lockers_red", "locker"], 1, 4, 0],
             [["f_table_folding", "table_r"], 4, 3, 0], ["chair", 3, 3, 0, {"solid": False}], ["chair", 5, 4, 0, {"solid": False}], ["w_lantern_t", 4, 3, 0, {"zb": 6, "solid": False}],
             ["w_ammo_box", 8, 5, 0, {"lock": 40, "opt": .6}], ["footlocker", 3, 5, 0, {"c": "locker", "name": "Footlocker", "opt": .7}]]),
                  dict(id="clinic_ruin", role="ruin_clinic", keeper=[6, 4], free=[8, 4], props=[
             ["bed_hospital", 1, 1], ["bed_hospital", 4, 1, 0, {"opt": .6}], ["medical_cabinet", 7, 1, 0, {"c": "medicine_cabinet", "lock": 40, "name": "Medicine cabinet"}],
             [["f_trolley_med", "crate"], 6, 1, 0, {"opt": .7}], ["iv_stand", 3, 1, 0, {"solid": False, "opt": .6}], [["f_lockers_red", "locker"], 1, 4, 0, {"opt": .7}],
             ["operating_table", 4, 3, 0, {"opt": .5}], ["rubble_pile", 7, 5, 0, {"opt": .5}], ["w_medkit_box", 2, 5, 0, {"opt": .6}], ["shelf_empty", 1, 3, 1]])])
building("tb_brick", name="Brick blockhouse", kind="blockhouse", size=[10, 13], side="e", out=[10, 6], mat="brick", floor="concrete", porch="concrete", door="metal",
         plan=["#########.",
               "#_______#.",
               "#_______#.",
               "#_______#.",
               "####d####.",
               "#_______#,",
               "#_______D,",
               "#_______#,",
               "#_______#.",
               "#_______#.",
               "#_______#.",
               "#_______#.",
               "#########."],
         layouts=[dict(id="barracks", role="barracks", keeper=[5, 7], free=[6, 10], props=[
             ["locker", 1, 1, 0, {"c": "footlocker_military", "lock": 50, "name": "Arms locker"}], [["f_lockers_blue", "locker"], 2, 1, 1, {"name": "Lockers"}],
             ["w_ammo_box", 5, 1, 0, {"lock": 40, "opt": .7}], [["f_tool_cabinet", "shelf"], 6, 1, 0], ["crate_large", 7, 1, 0, {"opt": .7}], ["w_crate_wood", 7, 3, 0, {"opt": .6}],
             [["f_locker_green", "locker"], 1, 5, 0], [["f_lockers_red", "locker"], 2, 5, 0], ["bunk", 1, 7, 1], ["bunk", 1, 9, 1], ["bunk", 3, 11, 0, {"opt": .7}],
             [["f_table_folding", "table_r"], 4, 8, 0], ["chair", 3, 8, 0, {"solid": False}], ["chair", 5, 9, 0, {"solid": False}], ["w_lantern_t", 4, 8, 0, {"zb": 6, "solid": False}],
             [["f_desk_metal", "desk"], 5, 5, 0, {"name": "Duty desk"}], ["w_desk_lamp", 5, 5, 0, {"zb": 6, "solid": False}], ["footlocker", 6, 11, 0, {"c": "locker", "name": "Footlocker", "opt": .7}]]),
                  dict(id="hall", role="hall", keeper=[4, 6], free=[6, 10], props=[
             ["safe", 1, 1, 0, {"c": "safe", "lock": 65, "name": "Strongbox"}], ["shelf", 2, 1, 0, {"c": "pool_books", "name": "Ledger shelf"}], ["shelf", 3, 1], ["crate_large", 6, 1, 0, {"opt": .6}],
             [["f_desk_metal", "desk"], 5, 5, 0, {"name": "Clerk's desk"}], ["w_desk_lamp", 5, 5, 0, {"zb": 6, "solid": False}], [["f_wardrobe", "locker"], 1, 5, 0], [["f_sideboard", "crate"], 2, 5, 0],
             [["f_table_round", "table_round"], 4, 9], ["chair", 3, 9, 0, {"solid": False}], ["chair", 5, 9, 0, {"solid": False}], ["chair", 4, 10, 0, {"solid": False}],
             ["bench", 1, 8, 1, {"solid": False}], ["bench", 1, 10, 1, {"solid": False, "opt": .7}], [["f_locker_green", "locker"], 7, 5, 0, {"opt": .6}], [["w_lantern", "lamp_floor"], 7, 11, 0, {"solid": False}]]),
                  dict(id="blockhouse_ruin", role="ruin_office", keeper=[4, 6], free=[6, 10], props=[
             ["safe", 1, 1, 0, {"c": "safe", "lock": 55, "name": "Safe", "opt": .6}], ["shelf_empty", 2, 1], [["f_lockers_blue", "locker"], 5, 1, 1, {"opt": .7}],
             [["f_desk_metal", "desk"], 5, 5, 0, {"c": "desk", "name": "Desk"}], [["f_locker_green", "locker"], 1, 5, 0, {"opt": .7}], ["console_broken", 2, 5, 0, {"opt": .6}],
             ["rubble_pile", 3, 8, 0, {"opt": .7}], ["rubble_pile", 6, 9, 0, {"opt": .5}], ["w_flightcase", 1, 11, 0, {"opt": .4}], ["bunk", 1, 8, 1, {"opt": .6}],
             ["corpse_bag", 4, 10, 0, {"opt": .3, "solid": False, "c": "corpse_civilian", "name": "Remains"}], ["w_ammo_box", 7, 3, 0, {"opt": .4, "lock": 35}]])])

building("tb_campgate", name="Camp gate", kind="gate", size=[5, 14], side="e", out=[5, 6], mat="wood", floor="dirt", porch="dirt", door="wood",
         plan=["####.",
               "####.",
               "####.",
               "..#..",
               "..#..",
               "..#..",
               "..,..",
               "..,..",
               "..#..",
               "..#..",
               "..#..",
               "####.",
               "####.",
               "####."],
         layouts=[dict(id="gate", role="gate", props=[])])

building("tb_factory", name="Factory hall", kind="ruin", size=[20, 13], side="e", out=[20, 3], mat="concrete", floor="concrete_cracked", door="metal",
         plan=["####################",
               "#____#_____________#",
               "#____d_____________#",
               "#____#_____________G",
               "######_____________G",
               "#__________________#",
               "#__________________#",
               "#__________________#",
               "#__________________#",
               "#__________________#",
               "#__________________#",
               "#__________________#",
               "####################"],
         layouts=[dict(id="factory_ruin", role="ruin_factory", keeper=[9, 6], free=[12, 8], props=[
             [["f_desk_metal", "desk"], 1, 1, 0, {"c": "desk", "name": "Foreman's desk"}], [["f_locker_green", "locker"], 3, 1, 0, {"opt": .8}], ["safe", 4, 1, 0, {"c": "safe", "lock": 55, "name": "Pay safe", "opt": .6}],
             ["shelf_empty", 1, 3, 1, {"opt": .7}],
             ["machine_press", 7, 1], ["machine_press", 10, 1, 0, {"opt": .8}], ["generator", 13, 1, 0, {"opt": .7}], [["f_tool_cabinet", "locker"], 16, 1, 0], [["f_lockers_blue", "locker"], 17, 1, 1, {"opt": .7}],
             [["f_workbench", "w_workbench"], 1, 6, 0, {"name": "Workbench"}], [["f_lockers_red", "locker"], 1, 9, 1, {"opt": .7}], ["scrap_pile", 1, 11, 0],
             ["machine_press", 6, 6, 0, {"opt": .7}], ["scrap_pile", 10, 8, 0, {"opt": .7}], ["w_toxic_barrels", 14, 6, 0, {"opt": .6}], ["barrel", 16, 6, 0, {"opt": .6}],
             ["rubble_pile", 16, 3], ["rubble_pile", 15, 5, 0, {"opt": .7}], ["rubble_pile", 8, 10, 0, {"opt": .7}], ["rubble_pile", 12, 4, 0, {"opt": .5}],
             ["w_crate_wood", 4, 11, 0, {"opt": .7}], ["crate_large", 5, 11, 0, {"opt": .6}], ["w_chest_locked", 18, 11, 0, {"opt": .45}], ["w_crate_broken", 13, 11, 0, {"opt": .7}],
             ["w_trunk_duffel", 17, 9, 0, {"opt": .35}], ["bone_pile", 11, 6, 0, {"solid": False, "opt": .5}], [["g_rubble_ivy", "rubble_pile"], 6, 9, 0, {"opt": .6}]]),
                  dict(id="works", role="workshop", keeper=[9, 6], free=[12, 8], props=[
             [["f_desk_metal", "desk"], 1, 1, 0, {"name": "Foreman's desk"}], [["f_locker_green", "locker"], 3, 1, 0], ["safe", 4, 1, 0, {"c": "safe", "lock": 60, "name": "Pay safe"}],
             ["machine_press", 7, 1], ["machine_press", 10, 1], ["generator", 13, 1], [["f_tool_cabinet", "locker"], 16, 1, 0], [["f_lockers_blue", "locker"], 17, 1, 1],
             [["f_workbench", "w_workbench"], 1, 6, 0, {"name": "Workbench"}], [["f_workbench", "w_workbench"], 1, 9, 0, {"name": "Workbench"}], ["scrap_pile", 1, 11, 0],
             ["machine_press", 6, 6], ["scrap_pile", 10, 8, 0], ["barrel", 16, 6], ["barrel", 17, 6, 0, {"opt": .6}], ["w_crate_wood", 4, 11], ["crate_large", 5, 11],
             [["w_floodlight", "lamp_floor"], 12, 1], [["w_floodlight", "lamp_floor"], 8, 11]])])


# ================================================================================================ helpers
def manifest(cat):
    p = os.path.join(ROOT, 'assets', cat, 'manifest.json')
    return json.load(open(p)) if os.path.exists(p) else {}

def rkey(id):
    w, h = B[id]["size"]
    return "%s_%dx%d" % (id, w, h)

def ch(id, x, y):
    w, h = B[id]["size"]
    return B[id]["plan"][y][x] if 0 <= x < w and 0 <= y < h else " "

WALK = "_DdGg,:."
DEFAULTS = json.load(open(os.path.join(ROOT, "data", "props.json")))
def first(names, props):
    if isinstance(names, str): names = [names]
    for n in names:
        if n in props: return n
    return ""

def psize(props, name, r):
    n = name + "_r" if r and name + "_r" in props else name
    return props.get(n, {}).get("size", [1, 1])

def scan(id):
    """Lowest opaque row per STEP logical pixels of the shell picture (-1 = empty column)."""
    man = manifest('roofs'); k = rkey(id)
    path = os.path.join(ROOT, 'assets', 'roofs', k + '.png')
    if k not in man or not os.path.exists(path): return None
    from PIL import Image
    import numpy as np
    s = int(man[k].get("s", 1))
    a = np.asarray(Image.open(path).convert("RGBA"))[:, :, 3] > 40
    H, W = a.shape; out = []
    for x0 in range(0, W, STEP * s):
        col = a[:, x0:x0 + STEP * s].any(axis=1)
        ys = np.nonzero(col)[0]
        out.append(int(ys[-1] // s) if len(ys) else -1)
    return out

def orient(id, props):
    """Furniture pictures have a front (data/props.json "front": "x" = the plain picture faces +x and the r picture +y;
    "y" = the plain picture faces +y and the r picture shows the back). Sets r of every piece that stands at a far wall
    so that its back is to that wall, and returns notes about pieces that cannot be turned right. Tables have no back."""
    notes = []
    for lay in B[id]["layouts"]:
        for p in lay["props"]:
            nm = first(p[0], props); f = DEFAULTS.get(nm, {}).get("front", "")
            if f == "" or nm.startswith("f_table"): continue
            while len(p) < 4: p.append(0)
            def at_wall(r):
                """'w', 'n', 'wn' or '': the far walls the whole footprint touches with picture r."""
                sw, sh = psize(props, nm, r); s = ""
                if any(ch(id, p[1] + i, p[2] + j) != "_" for i in range(sw) for j in range(sh)): return None
                if all(ch(id, p[1] - 1, p[2] + j) == "#" for j in range(sh)): s += "w"
                if all(ch(id, p[1] + i, p[2] - 1) == "#" for i in range(sw)): s += "n"
                return s
            faces = {0: "w" if f == "x" else "n", 1: "n" if f == "x" else "back"}      # the wall the back belongs to
            ok = [r for r in (0, 1) if at_wall(r) is not None and faces[r] in at_wall(r)]
            if p[3] in ok: continue
            if ok: p[3] = ok[0]
            elif f == "y" and (at_wall(0) or "") == "": p[3] = 0                       # a desk may stand free, front to the room
            else: notes.append("%s: %s at (%d, %d) r %d does not stand with its back to a far wall (%s)" % (lay["id"], nm, p[1], p[2], p[3], at_wall(p[3]) or "free"))
    return notes

def check(id, props):
    """Plan and layouts make sense: sizes, known props, nothing in a wall, every floor tile and the keeper reachable from "out"."""
    d = B[id]; w, h = d["size"]; errs = []
    if len(d["plan"]) != h or any(len(r) != w for r in d["plan"]): return ["plan is not %dx%d" % (w, h)]
    doors = [(x, y) for y in range(h) for x in range(w) if ch(id, x, y) in ("DG" if d["kind"] != "gate" else ",")]
    if not doors: errs.append("no outer door")
    for lay in d["layouts"]:
        solid = set()
        for y in range(h):
            for x in range(w):
                if ch(id, x, y) in "#x-|P": solid.add((x, y))
        for p in lay["props"]:
            nm = first(p[0], props)
            if nm == "": errs.append("%s: no sprite for %s" % (lay["id"], p[0])); continue
            r = p[3] if len(p) > 3 else 0; ex = p[4] if len(p) > 4 else {}
            sw, sh = psize(props, nm, r)
            for j in range(sh):
                for i in range(sw):
                    t = (p[1] + i, p[2] + j)
                    if ch(id, *t) not in "_,:": errs.append("%s: %s at %s stands on '%s'" % (lay["id"], nm, t, ch(id, *t)))
                    if ex.get("solid", DEFAULTS.get(nm, {}).get("solid", True)) and "zb" not in ex:
                        if t in solid and ch(id, *t) == "_": errs.append("%s: %s at %s overlaps another solid prop" % (lay["id"], nm, t))
                        solid.add(t)
        ox, oy = d["out"]; seen = {(ox, oy)}; q = [(ox, oy)]
        while q:
            x, y = q.pop()
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (nx, ny) in seen or (nx, ny) in solid or ch(id, nx, ny) not in WALK: continue
                if ch(id, nx, ny) == "." and ch(id, x, y) == ".": continue          # only the building itself is searched
                seen.add((nx, ny)); q.append((nx, ny))
        for y in range(h):
            for x in range(w):
                if ch(id, x, y) in "_DdGg" and (x, y) not in solid and (x, y) not in seen: errs.append("%s: tile %s cannot be reached" % (lay["id"], (x, y)))
        for key in ("keeper", "free"):
            if key in lay and ch(id, *lay[key]) == "." and tuple(lay[key]) not in solid: continue      # stands outside, in front of the building
            if key in lay and tuple(lay[key]) not in seen: errs.append("%s: %s %s is not reachable or not free" % (lay["id"], key, lay[key]))
    return errs

def stamp(m, id, ox, oy, layout=None, name=None, door=None, zone=None, ground=None, zid=None, skip=()):
    """Puts building `id` on a maplib Map with its footprint corner at (ox, oy). layout: id of one of its layouts or None
    (walls, floors and doors only: furnish it yourself). door: options for the main door. zone: extra keys for the inner zone.
    ground: floor for the open tiles of the footprint (None = leave). Returns {"door", "out", "keeper", "free", "t": f(x, y) -> map tile}."""
    d = B[id]; w, h = d["size"]; props = manifest('props')
    T = lambda x, y: (ox + x, oy + y)
    zid = zid or "b_%s_%d_%d" % (id, ox, oy)
    main = None; gap = False; ix0 = iy0 = 10 ** 6; ix1 = iy1 = -1
    for y in range(h):
        for x in range(w):
            c = d["plan"][y][x]; mx, my = T(x, y)
            m.keep.add((mx, my))
            if c in "#_DdGg":
                ix0 = min(ix0, x); iy0 = min(iy0, y); ix1 = max(ix1, x); iy1 = max(iy1, y)
            if c == "#": m.wl[my][mx] = d["mat"]; m.fl[my][mx] = d["floor"]      # the house floor runs under its walls
            elif c in "_dgG": m.fl[my][mx] = d["floor"]; m.wl[my][mx] = ""
            elif c in ",x-|P" and d.get("porch"): m.fl[my][mx] = d["porch"]
            elif c in ".:" and ground: m.fl[my][mx] = ground
            if c == "D":
                m.fl[my][mx] = d["floor"]
                o = dict(open=False, name="Door"); o.update(door or {})
                if main is None or gap: m.door(mx, my, d.get("door", "wood"), **o); main = (mx, my); gap = False
                else: m.door(mx, my, d.get("door", "wood"), name="Door")
            elif c == "d": m.door(mx, my, "wood", open=True, name="Door")
            elif c == "G" and main is None: main = (mx, my); gap = True
            elif c == "x": m.prop(d.get("block", "barrel"), mx, my, sh=1, light=None)
            elif c in "-|": m.prop(d.get("rail", "fence_wood"), mx, my, 1 if c == "|" else 0, sh=1)
            elif c == "P":
                e = dict(d["legend"]["P"]); m.prop(e.pop("prop"), mx, my, sh=1, **e)
    m.zones.append(dict(id=zid + "_shell", x=ox, y=oy, w=w, h=h, roof=id, indoor=False, name=name or d["name"]))
    z = dict(id=zid, x=ox + ix0, y=oy + iy0, w=ix1 - ix0 + 1, h=iy1 - iy0 + 1, name=name or d["name"]); z.update(zone or {}); m.zones.append(z)
    lay = next((l for l in d["layouts"] if l["id"] == layout), None)
    if lay:
        for p in lay["props"]:
            nm = first(p[0], props)
            if nm == "" or p[0] in skip: continue
            ex = dict(p[4]) if len(p) > 4 else {}
            ex.pop("opt", None)
            if "c" in ex or "lock" in ex:
                c = {}
                if "c" in ex: c["loot"] = ex.pop("c")
                if "lock" in ex: c["lock"] = ex.pop("lock")
                ex["container"] = c
            m.prop(nm, ox + p[1], oy + p[2], p[3] if len(p) > 3 else 0, **ex)
    ee = m.meta.setdefault("on_enter", [])
    if "shells()" not in ee: ee.append("shells()")
    out = T(*d["out"]); m.keep.add(out)
    return dict(door=main, out=out, keeper=T(*lay["keeper"]) if lay and "keeper" in lay else None, free=T(*lay["free"]) if lay and "free" in lay else None, t=T, zone=z)

def orient_map(m, quiet=False):
    """The same as orient() for the hand-placed furniture of a maplib Map: turns every piece with a "front" (data/props.json)
    so that its back is to the far wall it stands at. Returns the notes about pieces it could not turn."""
    props = manifest('props'); notes = []
    def wall(x, y): return m.inside(x, y) and m.wl[y][x] != ""
    occ = {}
    for p in m.props:
        if "prop" in p and p.get("solid", True) and "zb" not in p:
            sw, sh = psize(props, p["prop"], p.get("r", 0))
            for j in range(sh):
                for i in range(sw): occ.setdefault((p["x"] + i, p["y"] + j), p)
    for p in m.props:
        nm = p.get("prop", ""); f = DEFAULTS.get(nm, {}).get("front", "")
        if f == "" or nm.startswith("f_table"): continue
        def at_wall(r):
            sw, sh = psize(props, nm, r); s = ""
            for j in range(sh):
                for i in range(sw):
                    t = (p["x"] + i, p["y"] + j)
                    if wall(*t) or occ.get(t, p) is not p: return None
            if all(wall(p["x"] - 1, p["y"] + j) for j in range(sh)): s += "w"
            if all(wall(p["x"] + i, p["y"] - 1) for i in range(sw)): s += "n"
            return s
        faces = {0: "w" if f == "x" else "n", 1: "n" if f == "x" else "back"}
        r0 = 1 if p.get("r") else 0
        ok = [r for r in (0, 1) if at_wall(r) is not None and faces[r] in at_wall(r)]
        if r0 in ok: continue
        if ok:
            p.pop("r", None)
            if ok[0]: p["r"] = 1
            if not quiet: print("  turned %s at (%d, %d): r %d -> %d" % (nm, p["x"], p["y"], r0, ok[0]))
        elif f == "y" and (at_wall(0) or "") == "": p.pop("r", None)
        else: notes.append("%s at (%d, %d) r %d does not stand with its back to a far wall (%s)" % (nm, p["x"], p["y"], r0, at_wall(r0) or "free"))
    for n in notes: print("  ! " + n)
    return notes

def ascii(id):
    d = B[id]; props = manifest('props')
    for lay in d["layouts"]:
        g = [list(r) for r in d["plan"]]
        for p in lay["props"]:
            nm = first(p[0], props); r = p[3] if len(p) > 3 else 0
            sw, sh = psize(props, nm, r)
            for j in range(sh):
                for i in range(sw):
                    if 0 <= p[2] + j < len(g) and 0 <= p[1] + i < len(g[0]): g[p[2] + j][p[1] + i] = "o" if (len(p) < 5 or p[4].get("solid", True)) else "'"
        for key, c in (("keeper", "K"), ("free", "F")):
            if key in lay: g[lay[key][1]][lay[key][0]] = c
        print("%s / %s" % (id, lay["id"])); print("\n".join("   " + "".join(r) for r in g))

if __name__ == "__main__":
    props = manifest('props'); roofs = manifest('roofs'); bad = 0
    out = {"_doc": {"doc": "GENERATED by tools/buildings.py (edit that file, not this one). Building shells of assets/roofs/tb_* as enterable buildings: plan (# wall, _ floor, D door, d inner door, G g gaps, , porch, : under a canopy, . open ground, x - | blocked, P painted thing), layouts with furniture, base (lowest opaque pixel row per 12 px column of the picture, for depth sorting)."}}
    for id, d in B.items():
        e = dict(d)
        errs = orient(id, props) + check(id, props)
        for er in errs: print("  ! %s: %s" % (id, er)); bad += 1
        e["roof"] = rkey(id)
        base = scan(id)
        if base is None: print("  ~ %s: shell picture %s is not rendered yet" % (id, rkey(id)))
        else: e["base"] = base; e["step"] = STEP
        out[id] = e
        if "--ascii" in sys.argv: ascii(id)
    path = os.path.join(ROOT, "data", "buildings.json")
    with open(path, "w") as f:
        f.write("{\n" + ",\n".join(' %s: %s' % (json.dumps(k), json.dumps(v)) for k, v in out.items()) + "\n}\n")
    print("buildings: %d -> data/buildings.json%s" % (len(B), "" if not bad else "   (%d PROBLEMS)" % bad))
