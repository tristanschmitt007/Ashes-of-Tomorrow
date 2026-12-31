"""Thins the full scans out for tools/art_menu_scene.py.  usage: python tools/art_menu_models.py <in dir> <out dir> <names...>"""
import bpy, sys, os
for n in sys.argv[3:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(sys.argv[1], n + "_godot.glb"))
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        t = len(o.data.polygons)
        if t > 160000:
            m = o.modifiers.new("d", "DECIMATE"); m.ratio = 160000 / t
    bpy.ops.export_scene.gltf(filepath=os.path.join(sys.argv[2], n + "_godot.glb"), export_apply=True)
    print("THIN", n, flush=True)
