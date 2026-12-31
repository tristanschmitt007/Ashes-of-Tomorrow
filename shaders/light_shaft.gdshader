shader_type canvas_item;
render_mode blend_add, unshaded;
// Daylight that falls through a hole in the vault (scripts/world/ext/sewer.gd). UV.y: 0 at the hole, 1 on the floor.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float top = 0.34;			// width at the hole and on the floor, parts of the picture
uniform float foot = 0.80;
uniform float strength = 0.30;

void fragment() {
	float w = mix(top, foot, UV.y);
	float d = clamp(abs(UV.x - 0.5) * 2.0 / w, 0.0, 1.0);
	float core = pow(1.0 - d * d, 2.0);
	float dust = texture(noise_tex, vec2(UV.x * 0.30 + TIME * 0.004, UV.y * 0.22 - TIME * 0.010)).r * 0.7 + 0.55 * texture(noise_tex, vec2(UV.x * 0.9, UV.y * 0.7 + TIME * 0.016)).g;
	float ends = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.72, 1.0, UV.y + 0.10 * d));
	COLOR = vec4(COLOR.rgb, COLOR.a * core * ends * strength * (0.45 + 0.75 * dust) * (1.0 - 0.45 * UV.y));
}
