shader_type canvas_item;
// Water that shoots out of a sluice and falls (scripts/world/ext/river.gd). UV: x across 0..1, y along it 0..1.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 body : source_color = vec4(0.30, 0.34, 0.28, 1.0);
uniform vec4 white : source_color = vec4(0.82, 0.85, 0.83, 1.0);
uniform float seed = 0.0;

void fragment() {
	float x = UV.x; float y = UV.y; float t = TIME * 1.9; float s = sqrt(y + 0.05) * 1.5;
	float a = texture(noise_tex, vec2(x * 0.34 + seed, (s - t) * 0.16)).r * 0.55 + texture(noise_tex, vec2(x * 0.90 + seed * 1.7, (s - t * 1.2) * 0.30)).g * 0.45;
	float rag = 0.10 + 0.16 * y;														// it frays on its way
	float side = smoothstep(0.0, rag, x - 0.22 * (a - 0.4) * y) * (1.0 - smoothstep(1.0 - rag, 1.0, x + 0.22 * (a - 0.4) * y));
	float w = smoothstep(0.52 - 0.30 * y, 0.74 - 0.26 * y, a);
	float al = side * mix(0.90, smoothstep(0.20, 0.46, a), y * 0.8) * smoothstep(0.0, 0.05, y) * (1.0 - smoothstep(0.82, 1.0, y));
	COLOR = vec4(mix(body.rgb * (0.7 + 0.8 * a), white.rgb, w), al);
}
