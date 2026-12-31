"""Snow on Blender models: used by art_boulders.py and art_lakes.py with --snow. Every material gets white wherever the surface looks
up and is open to the sky, with an uneven edge; plants get it in heaps on their upper half. The game blends the snowy picture with the
bare one as snow falls and melts (scripts/world/ext/sky.gd, shaders/snow_cap.gdshaderinc)."""
import bpy

WHITE = (0.80, 0.83, 0.88, 1.0)

def snow_all(above=None, plant='Dry veg'):
    """above: no snow below this height (the bed of a lake)."""
    for m in bpy.data.materials:
        t = m.node_tree if m.use_nodes else None
        b = next((n for n in t.nodes if n.type == 'BSDF_PRINCIPLED'), None) if t else None
        if b is None or m.get('snowed'): continue
        m['snowed'] = True
        N = t.nodes.new; L = t.links.new
        def math(op, a, b_=0.0, c=0.0, clamp=False):
            n = N('ShaderNodeMath'); n.operation = op; n.use_clamp = clamp
            for i, v in enumerate((a, b_, c)):
                if isinstance(v, (int, float)): n.inputs[i].default_value = v
                else: L(v, n.inputs[i])
            return n.outputs[0]
        def ramp(x, lo, hi):
            n = N('ShaderNodeMapRange'); n.interpolation_type = 'SMOOTHSTEP'; L(x, n.inputs['Value']); n.inputs['From Min'].default_value = lo; n.inputs['From Max'].default_value = hi; return n.outputs[0]
        geo = N('ShaderNodeNewGeometry'); sn = N('ShaderNodeSeparateXYZ'); L(geo.outputs['Normal'], sn.inputs[0]); sp = N('ShaderNodeSeparateXYZ'); L(geo.outputs['Position'], sp.inputs[0])
        no = N('ShaderNodeTexNoise'); L(geo.outputs['Position'], no.inputs['Vector']); no.inputs['Scale'].default_value = 3.4; no.inputs['Detail'].default_value = 5.0
        dn = math('SUBTRACT', no.outputs[0], 0.5)
        if m.name.startswith(plant): k = ramp(math('ADD', math('MULTIPLY', dn, 2.2), math('MULTIPLY', math('ABSOLUTE', sn.outputs[2]), 0.45)), -0.12, 0.30)
        else:
            ao = N('ShaderNodeAmbientOcclusion'); ao.samples = 8; ao.inputs['Distance'].default_value = 0.5
            k = math('MULTIPLY', ramp(math('ADD', sn.outputs[2], math('MULTIPLY', dn, 0.9)), 0.44, 0.60), ramp(ao.outputs['AO'], 0.30, 0.55))
        if above is not None: k = math('MULTIPLY', k, ramp(math('ADD', sp.outputs[2], math('MULTIPLY', dn, 0.05)), above, above + 0.03))
        mx = N('ShaderNodeMix'); mx.data_type = 'RGBA'; L(k, mx.inputs[0]); base = b.inputs['Base Color']
        ci = [i for i in mx.inputs if i.type == 'RGBA']
        if base.links: L(base.links[0].from_socket, ci[0])
        else: ci[0].default_value = base.default_value
        if m.name.startswith(plant):                                                        # no fresh green in the frost
            hs = N('ShaderNodeHueSaturation'); hs.inputs['Hue'].default_value = 0.46; hs.inputs['Saturation'].default_value = 0.55; hs.inputs['Value'].default_value = 1.25
            if base.links: L(base.links[0].from_socket, hs.inputs['Color']); L(hs.outputs[0], ci[0])
        ci[1].default_value = WHITE
        L([o for o in mx.outputs if o.type == 'RGBA'][0], base)
