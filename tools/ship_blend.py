"""Makes one .blend for tools/art_kit.py out of the glTF files of a ship (Dry Dock and Low Tide, made from Tristan's zips).

usage: python -I tools/ship_blend.py <out.blend> <yaw 0|90|180|270> <clip height | no> <layer>=<file.gltf> [<layer>=<file.gltf> ...]
The ship is turned about its origin (yaw 0: bow towards +x, 90: bow towards -y on the map, that is up and to the right, 180: bow to -x, 270: bow to +y),
everything below the clip height is cut away (the keel lies in the sand), the vertex colours are multiplied into the base colour, and every object is named
after its layer. A folder "texturen" must lie (or be linked) beside the .blend. Give a slice list as <layer>=<a.gltf>,<b.gltf>."""
import bpy, bmesh, sys, os, math
from mathutils import Matrix
OUT, YAW, CLIP = sys.argv[1], float(sys.argv[2]), sys.argv[3]
bpy.ops.wm.read_factory_settings(use_empty=True); n = 0
for a in sys.argv[4:]:
    layer, files = a.split('=', 1)
    for f in files.split(','):
        was = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f)
        for o in [o for o in bpy.data.objects if o not in was]:
            if o.type != 'MESH': continue
            me = o.data if o.data.users == 1 else o.data.copy(); o.data = me; me.transform(Matrix.Rotation(math.radians(YAW), 4, 'Z') @ o.matrix_world); o.parent = None; o.matrix_world = Matrix.Identity(4)
            if CLIP != 'no':
                bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, float(CLIP)), plane_no=(0, 0, -1), clear_outer=True); bm.to_mesh(me); bm.free()
            if not len(me.polygons): bpy.data.objects.remove(o); continue
            o.name = '%s:%d' % (layer, n); n += 1; ca = me.color_attributes[0].name if len(me.color_attributes) else None
            for m in me.materials:
                if m is None or m.get('coloured') or not ca: continue
                m['coloured'] = 1; nt = m.node_tree; bs = next(x for x in nt.nodes if x.type == 'BSDF_PRINCIPLED'); inp = bs.inputs['Base Color']; bs.inputs['Metallic'].default_value = 0
                for l in list(bs.inputs['Metallic'].links): nt.links.remove(l)
                vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = ca; mx = nt.nodes.new('ShaderNodeVectorMath'); mx.operation = 'MULTIPLY'
                if inp.links:
                    src = inp.links[0].from_socket
                    if src.node.type in ('MIX', 'MIX_RGB') and any(k.is_linked and k.links[0].from_node.type in ('VERTEX_COLOR', 'ATTRIBUTE') for k in src.node.inputs): continue      # the importer has done it
                    nt.links.new(src, mx.inputs[0])
                else: mx.inputs[0].default_value = inp.default_value[:3]
                nt.links.new(vc.outputs['Color'], mx.inputs[1]); nt.links.new(mx.outputs[0], inp)
for o in list(bpy.data.objects):
    if o.type != 'MESH': bpy.data.objects.remove(o)
for im in bpy.data.images:
    if im.source == 'FILE' and im.packed_file: im.unpack(method='REMOVE')
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT), compress=True)
import numpy as np
P = np.concatenate([np.array([v.co[:] for v in o.data.vertices]) for o in bpy.data.objects]); print('SHIP', OUT, len(bpy.data.objects), 'objects', P.min(0).round(2), P.max(0).round(2), [os.path.basename(i.filepath) for i in bpy.data.images][:6])
