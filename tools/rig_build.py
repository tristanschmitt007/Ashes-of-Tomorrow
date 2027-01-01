"""Puts Tristan's crane (harrier/fertig/kran.blend) and one of his helicopter wrecks (afterlight/fertig/hubschrauber) where they stand on Platform Nordstern, as .blend files with the
origin of the rig, so that tools/art_kit.py can render them together with np_full, or by themselves.
Run: python -I tools/rig_build.py <harrier/fertig> <hubschrauber> <out dir>
writes kran_rig.blend (leaning with the rig, for np_full), kran_deck.blend (upright, origin = between its feet: layers sockel_w, sockel_o, oben, seile, for the deck), heli_rig.blend, heli_deck.blend, heli_tail.blend."""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix
KR, HE, OUT = sys.argv[1:4]; DECK, LEAN = 20.0, 2.48
KRAN, HELI, HOOK, TIP = (22.0, 16.0), (-10.0, 32.5), 1.0, Vector((24, 0, 24.95))            # metres from the middle of the rig; the height of the hook over the deck
K = Matrix.Rotation(math.radians(LEAN), 4, 'Y') @ Matrix.Rotation(math.radians(-LEAN), 4, 'X')      # the lean of the rig, as in tools/art_nordstern.py
def put(M, lay, out, mat=None):
    for o in [o for o in bpy.data.objects if o.type == 'MESH']:
        l = lay(o)
        if l is None: bpy.data.objects.remove(o); continue
        W = M(o) @ o.matrix_world; me = o.data.copy(); me.transform(W); n = bpy.data.objects.new('%s:%s' % (l, o.name), me); bpy.context.scene.collection.objects.link(n); bpy.data.objects.remove(o)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, out)); print('BLEND', out)
def kran(rig):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(os.path.join(KR, 'kran.blend')) as (a, b): b.objects = a.objects
    for o in b.objects: bpy.context.scene.collection.objects.link(o)
    at = Matrix.Translation((KRAN[0], -KRAN[1], DECK)) if rig else Matrix.Identity(4); L = K if rig else Matrix.Identity(4); q = (TIP.z - HOOK) / 15.95
    T = L @ at @ TIP; hang = Matrix.Translation(T) @ Matrix.Translation(-TIP)
    def M(o):
        l = o.name.split(':')[0]
        if l == 'haken': return hang @ Matrix.Translation((0, 0, HOOK - 9))
        if l == 'seile': return hang @ Matrix.Translation(TIP) @ Matrix.Diagonal((1, 1, q, 1)) @ Matrix.Translation(-TIP)
        return L @ at
    def lay(o):
        l = o.name.split(':')[0]
        if l.startswith('decke') or l == 'schienen' and rig: return None
        return 'a' if rig else {'schienen': 'sockel', 'sockel': 'sockel', 'drehkranz': 'oben', 'oberteil': 'oben', 'seile': 'seile', 'haken': 'seile'}[l]
    put(M, lay, 'kran_rig.blend' if rig else 'kran_deck.blend')
def heli(what, file, M):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for f in file: bpy.ops.import_scene.gltf(filepath=os.path.join(HE, f + '.gltf'))
    for o in bpy.data.objects: o.select_set(False)
    for m in bpy.data.materials:                        # it has lain in salt air for sixteen years: duller, and brown where it was bright
        if not m.use_nodes: continue
        t = m.node_tree; b = next((n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if b is None: continue
        b.inputs['Roughness'].default_value = .85; c = b.inputs['Base Color']; no = t.nodes.new('ShaderNodeTexNoise'); no.inputs['Scale'].default_value = 1.9; no.inputs['Detail'].default_value = 7; tc = t.nodes.new('ShaderNodeTexCoord'); t.links.new(tc.outputs['Object'], no.inputs['Vector'])
        r = t.nodes.new('ShaderNodeMapRange'); r.inputs[1].default_value, r.inputs[2].default_value = .50, .64; t.links.new(no.outputs[0], r.inputs[0]); x = t.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.inputs[7].default_value = (.10, .045, .022, 1); t.links.new(r.outputs[0], x.inputs[0])
        if c.links: t.links.new(c.links[0].from_socket, x.inputs[6])
        else: x.inputs[6].default_value = c.default_value
        t.links.new(x.outputs[2], c)
        for l in list(b.inputs['Metallic'].links): t.links.remove(l)
        b.inputs['Metallic'].default_value = .15
    put(lambda o: M, lambda o: 'a', what)
os.makedirs(OUT, exist_ok=True); kran(True); kran(False)
turn = Matrix.Rotation(math.radians(-38), 4, 'Z')
heli('heli_rig.blend', ['heron17'], K @ Matrix.Translation((HELI[0], -HELI[1], DECK + .15)) @ turn); heli('heli_deck.blend', ['heron17'], turn); heli('heli_tail.blend', ['heron17_heck'], Matrix.Translation((8.4, 2.5, 0)))
