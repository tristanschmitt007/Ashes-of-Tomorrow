shader_type canvas_item;
// Water floors. The mesh (scripts/world/ground.gd) lies over the ground around it: vertex alpha is the smoothed field
// "here is water" (the shore is where it crosses one half, pushed about by noise), red is a much wider field, the depth.
// Along the shore the ground is wet and dark, and the water has a thin moving edge.
#include "water.gdshaderinc"

varying vec4 vcol;
varying vec2 slope;
varying float wetness;

void vertex() { vcol = COLOR; }

void fragment() {
	vec2 p = UV * 8.0;
	float n = texture(noise_tex, UV * 2.9).r * 0.6 + texture(noise_tex, UV * 0.93 + 0.4).g * 0.4;
	float lap = (ice > 0.0 ? 0.0 : 0.012) * sin(TIME * speed * 0.9 + texture(noise_tex, UV * 0.7).b * 24.0);			// the edge comes and goes by a hand's breadth
	float e = vcol.a + (n - 0.5) * 0.30 + lap;
	float cover = smoothstep(0.465, 0.535, e);
	float wet = smoothstep(0.30, 0.47, e - lap) * (1.0 - cover);
	float depth = clamp((e - 0.5) * 0.9, 0.0, 0.45) + 0.55 * smoothstep(0.35, 0.95, vcol.r);
	vec2 lean;
	vec4 w = water(p, depth, cover, TIME, lean);
	slope = lean;
	float edge = smoothstep(0.485, 0.515, e) * (1.0 - smoothstep(0.525, 0.56, e)) * smoothstep(0.42, 0.62, texture(noise_tex, UV * 4.3 + TIME * speed * 0.006).b);
	w.rgb += sky * 0.10 * edge * (1.0 - step(0.02, ice));
	float a = w.a + wet * 0.42 * (1.0 - w.a);
	COLOR = vec4(w.rgb * w.a / max(a, 0.001), a);											// (wet ground: black, thinly)
	wetness = w.a;
}

void light() {
	LIGHT = vec4(glitter(COLOR.rgb, LIGHT_COLOR.rgb * LIGHT_ENERGY, slope, wetness), LIGHT_COLOR.a);
}
