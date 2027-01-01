shader_type canvas_item;
// The cloud over the foot of a fall (scripts/world/ext/dam.gd): it stands, and it goes on rising.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.72, 0.76, 0.77, 1.0);
uniform float e = 0.6;
uniform float seed = 0.0;

void fragment() {
	vec2 c = vec2((UV.x - 0.5) * 2.0, (UV.y - 0.72) / (UV.y < 0.72 ? 0.72 : 0.28));
	float r = length(c);
	float a = texture(noise_tex, UV * vec2(0.42, 0.55) + vec2(seed + TIME * 0.006, TIME * 0.050)).r;
	float b = texture(noise_tex, UV * vec2(1.10, 1.30) + vec2(-TIME * 0.010, seed + TIME * 0.095)).g;
	float n = a * 0.62 + b * 0.38;
	float al = (1.0 - smoothstep(0.15, 1.0, r + (n - 0.5) * 0.9)) * smoothstep(0.25, 0.75, n + 0.15);
	al *= smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x) * smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.88, UV.y);
	COLOR = vec4(tint.rgb, al * e);
}
