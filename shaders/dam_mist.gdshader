shader_type canvas_item;
// Haze between a wall one looks down from and the valley at its foot (scripts/world/ext/dam.gd). `down_tex`: how far below the edge a place lies.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D down_tex : repeat_disable, filter_linear;
uniform vec4 haze : source_color = vec4(0.21, 0.24, 0.26, 1.0);
uniform float mist = 0.5;
uniform float flat_ = 0.0;
uniform vec2 size = vec2(100.0);
uniform float ring = 40.0;
uniform vec2 drift = vec2(0.0060, -0.0022);
varying vec2 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);			// metres on the ground
	vec2 q = vec2(p.x - p.y, (p.x + p.y) * 1.7);
	float a = texture(noise_tex, q * 0.0120 + drift * TIME).r;
	float b = texture(noise_tex, q * 0.0310 - drift.yx * 1.6 * TIME + 0.4).g;
	float n = a * 0.66 + b * 0.50;
	float k;
	if (flat_ > 0.5) k = smoothstep(0.30, 0.95, n);
	else {
		float d = texture(down_tex, (p + ring) / (size + 2.0 * ring)).r;
		k = smoothstep(0.16, 0.95, d + (n - 0.55) * 0.55) * smoothstep(0.02, 0.22, d);
	}
	COLOR = vec4(haze.rgb * 1.2, k * mist);
}
