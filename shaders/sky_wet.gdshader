shader_type canvas_item;
// Wet ground (scripts/world/ext/sky.gd): one sheet over the whole map. While `wet` grows the ground gets darker, then
// puddles stand where the noise is low, first on asphalt and mud, hardly any on sand. Rings of drops while it rains.
// mask, one texel a tile: red = open sky over dry land, green = how well water stands on this ground, blue = hard ground.
#include "water.gdshaderinc"

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 org;								// tile of the first texel
uniform vec2 size = vec2(1.0);					// tiles
uniform float wet = 0.0;

varying vec2 slope;
varying float shine;

void fragment() {
	vec2 p = UV * 8.0;
	vec4 m = texture(mask, (p - org) / size);
	float open = smoothstep(0.47, 0.53, m.r);
	if (open <= 0.0 || wet <= 0.0) discard;
	// a wide field that makes the hollows, a finer one that frays their edges
	float n = texture(noise_tex, p * 0.052).r * 0.70 + texture(noise_tex, p * 0.171 + 0.31).g * 0.24 + texture(noise_tex, p * 0.63 + 0.7).b * 0.06;
	float line = mix(0.78, 0.515, smoothstep(0.12, 1.0, wet) * (0.35 + 0.65 * m.g)) + (1.0 - m.g) * 0.13;
	float e = n - line;
	float cover = smoothstep(0.0, 0.010, e) * open;
	float depth = smoothstep(0.0, 0.07, e);
	vec2 q = vec2(p.x - p.y, p.x + p.y) * 0.7071;
	const float ST = 0.10;
	float h = w_h(q, TIME * 0.7);
	vec2 lean = vec2(w_h(q + vec2(ST, 0.0), TIME * 0.7) - h, w_h(q + vec2(0.0, ST), TIME * 0.7) - h) / ST;
	slope = lean;
	// a puddle is a dark mirror: the sky in it, brighter and darker over metres, hardly any ripple
	float cloud = texture(noise_tex, p * 0.019 + vec2(0.002, 0.001) * TIME).g;
	vec4 w;
	w.rgb = mix(shallow, deep, depth);
	w.rgb = mix(w.rgb, sky, clamp(mirror * (0.35 + 1.5 * cloud) + lean.y * 0.05, 0.0, 0.8));
	w.rgb += sky * 0.32 * rain * (w_ring(p * 1.7, TIME) + w_ring(p * 2.6 + 0.5, TIME + 0.4)) * smoothstep(0.0, 0.03, e);
	w.a = cover * mix(murk, 0.93, depth);
	float rim = smoothstep(-0.05, 0.0, e) * 0.18;
	float damp = (smoothstep(0.0, 0.7, wet) * (0.20 + 0.10 * m.b) + rim * wet) * open;
	// drops that burst on wet hard ground
	float drops = rain * open * m.b * smoothstep(0.1, 0.5, wet) * (1.0 - cover) * (w_ring(p * 2.9 + 0.2, TIME * 1.7) + w_ring(p * 3.7, TIME * 1.9 + 0.5)) * 0.30;
	float a = w.a + damp * (1.0 - w.a);
	vec3 c = w.rgb * w.a / max(a, 0.001) + sky * drops;
	COLOR = vec4(c, clamp(a + drops * 0.5, 0.0, 1.0));
	shine = w.a + 0.35 * m.b * smoothstep(0.1, 0.6, wet) * open * (1.0 - w.a);
}

void light() {
	// a lamp lies on wet ground as a soft shine, a little broken by the ripples
	vec3 lamp = LIGHT_COLOR.rgb * LIGHT_ENERGY;
	float k = 0.07 + 0.10 * smoothstep(-0.10, 0.45, slope.y);
	LIGHT = vec4(COLOR.rgb * lamp * 0.8 + lamp * shine * k, LIGHT_COLOR.a);
}
