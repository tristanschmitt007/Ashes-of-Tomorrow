shader_type canvas_item;
// What lies far below a town in the crowns of trees (scripts/world/ext/height.gd): the floor of the forest, dim and blue with the air between.
// With `mist` > 0 it is the same sheet as a bank of haze that drifts between the trunks.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D moss_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 haze : source_color = vec4(0.17, 0.21, 0.19, 1.0);
uniform float deep = 0.50;
uniform float mist = 0.0;
uniform vec2 drift = vec2(0.0060, -0.0022);
varying vec2 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);			// metres on the ground
	if (mist > 0.0) {
		vec2 q = vec2(p.x - p.y, (p.x + p.y) * 1.7);
		float a = texture(noise_tex, q * 0.0120 + drift * TIME).r;
		float b = texture(noise_tex, q * 0.0310 - drift.yx * 1.6 * TIME + 0.4).g;
		COLOR = vec4(haze.rgb * 1.25, smoothstep(0.30, 0.95, a * 0.66 + b * 0.50) * mist);
	} else {
		vec3 c = texture(TEXTURE, p / 8.0).rgb;
		vec3 m = texture(moss_tex, p / 7.0).rgb;
		float n = texture(noise_tex, p * 0.021).r * 0.7 + texture(noise_tex, p * 0.083).g * 0.3;
		c = mix(c, m, smoothstep(0.42, 0.62, n));
		c *= 0.55 + 0.5 * texture(noise_tex, p * 0.011 + 0.3).b;
		COLOR = vec4(mix(c * 0.62, haze.rgb, deep), 1.0);
	}
}
