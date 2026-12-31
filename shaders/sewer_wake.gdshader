shader_type canvas_item;
// The wake of something that swims under the surface of a sewer (scripts/world/ext/sewer.gd): a low hump, a vee behind it.
// UV: a square of ground, centre = the swimmer. dir: which way it goes (ground axes).
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec2 dir = vec2(1.0, 0.0);
uniform float size = 6.0;			// metres across
uniform float amp = 0.0;			// 0 nothing to see .. 1
uniform float pace = 0.0;			// 0 lies still .. 1 swims
uniform sampler2D where : filter_nearest;	// one pixel a tile: white where the water is
uniform vec2 at = vec2(0.0);		// where it is, in tiles
uniform vec4 lit : source_color = vec4(0.94, 0.96, 0.82, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float along = -dot(p, dir); float across = dot(p, vec2(-dir.y, dir.x));					// along: metres behind it
	float n = texture(noise_tex, p * 0.35 + TIME * 0.03).r - 0.5;
	float r = length(p);
	// the vee: two arms that open behind it, each a crest and a trough
	float arm = abs(across) - (0.10 + along * 0.36);
	float w = 0.05 + 0.05 * max(along, 0.0);
	float vee = (exp(-pow(arm / w, 2.0)) - 0.8 * exp(-pow((arm + w * 1.8) / w, 2.0))) * smoothstep(-0.05, 0.25, along) * exp(-along * 0.75);
	// what it does while it lies still: slow rings
	float ring = sin(r * 11.0 - TIME * 2.6) * exp(-r * 1.9);
	// the back itself, just under the surface: darker than the water, with a wet edge
	float back = exp(-pow(across / 0.13, 2.0)) * smoothstep(-0.12, 0.05, along) * (1.0 - smoothstep(0.75, 1.15, along));
	float h = mix(ring * 0.55, vee, pace) * (1.0 + n * 1.2);
	float light = clamp(h, 0.0, 1.0) * 0.72; float dark = clamp(-h, 0.0, 1.0) * 0.45 + back * 0.55;
	float wet = step(0.9, texture(where, (at + p) / vec2(textureSize(where, 0))).r);
	float a = wet * max(light, dark) * amp * (1.0 - smoothstep(size * 0.36, size * 0.5, r));
	COLOR = vec4(light > dark ? lit.rgb : vec3(0.01, 0.012, 0.008), a);
}
