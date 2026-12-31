shader_type canvas_item;
// The water of a pond or lake with a modelled bank (tools/art_lakes.py, scripts/world/ext/lakes.gd). The picture is a mask in the
// projection of the map: red = how deep, green = how much of the pixel is water nothing stands in front of.
#include "water.gdshaderinc"

varying vec2 wpos;
varying vec2 slope;
varying float wetness;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);			// metres on the ground
	float lap = (ice > 0.0 ? 0.004 : 0.018) * sin(TIME * speed * 0.9 + texture(noise_tex, p * 0.09).b * 24.0);
	float depth = clamp(m.r + lap * (1.0 - m.r), 0.0, 1.0);
	vec2 lean;
	vec4 w = water(p, depth, m.g, TIME, lean);
	slope = lean;
	w.a *= mix(smoothstep(0.0, 0.10, depth + 0.03), 1.0, step(0.02, ice));												// the last hand's breadth is only a film
	COLOR = w;
	wetness = w.a;
}

void light() {
	LIGHT = vec4(glitter(COLOR.rgb, LIGHT_COLOR.rgb * LIGHT_ENERGY, slope, wetness), LIGHT_COLOR.a);
}
