shader_type canvas_item;
// The bank of a pond in a biome with snow (scripts/world/ext/lakes.gd): the picture without snow and the one with it, blended where
// snow lies on the ground around it.
#include "snow_ground.gdshaderinc"
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D white_tex : filter_linear_mipmap, repeat_disable;
uniform float snow = 0.0;

varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	if (snow > 0.0) {
		vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);
		vec4 w = texture(white_tex, UV);
		COLOR = mix(COLOR, w, smoothstep(-0.10, 0.02, snow_depth(noise_tex, p, snow, 0.0)));
	}
}
