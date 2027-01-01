shader_type canvas_item;
// Things that stand in the tide (scripts/world/ext/tide.gd): what is under water is seen through it. `foot` is a picture one pixel high with,
// for every 24 px of the thing's picture, the height on the map where it meets the sand; the water climbs up from there.
#include "water.gdshaderinc"

uniform sampler2D foot : filter_linear, repeat_disable;		// r: map y of the foot, in px below `foot0`
uniform float foot0 = 0.0;
uniform vec2 span = vec2(0.0, 100.0);						// map x of its left edge, and its width
uniform float line = -1.0;									// how high the water stands on it, in map px
uniform float lies = 0.0;									// 1: it lies flat on the sand, the water simply stands over it

varying vec2 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec4 c = COLOR;
	if (line > 0.0) {
		vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);
		float ft = foot0 + texture(foot, vec2((wpos.x - span.x) / span.y, 0.5)).r;
		float lap = 1.1 * sin(TIME * 0.8 + texture(noise_tex, p * 0.07).b * 22.0) + 1.6 * (texture(noise_tex, vec2(wpos.x * 0.011 + TIME * 0.012, TIME * 0.02)).r - 0.5);
		float under = mix(wpos.y - (ft - line), line, lies) - lap;												// px below the surface, seen along the picture
		float cover = smoothstep(-0.7, 0.9, under);
		float depth = clamp(0.10 + under / 130.0, 0.0, 1.0);
		vec2 lean;
		vec4 w = water(p, depth, cover, TIME, lean);
		if (lies > 0.5) w = water(p, clamp(under / 100.0, 0.0, 1.0), cover, TIME, lean);		// as deep as the sheet shows it beside the thing
		c.rgb = mix(c.rgb, w.rgb, w.a * mix(clamp(0.62 + under / 60.0, 0.0, 1.0), 1.0, lies));
		float wet = smoothstep(-9.0, 0.0, under) * (1.0 - cover);								// a dark wet band above it
		c.rgb *= 1.0 - 0.35 * wet;
		float f = smoothstep(0.35, 0.60, texture(noise_tex, vec2(wpos.x * 0.013 - TIME * 0.02, TIME * 0.013)).g);
		c.rgb = mix(c.rgb, sky, (1.0 - lies) * 0.55 * f * (1.0 - smoothstep(0.6, 2.4, abs(under - 0.6))));
	}
	COLOR = c;
}
