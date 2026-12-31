shader_type canvas_item;
render_mode blend_mul, unshaded;
// Lies over the lit screen of the field terminal: scan lines, darker corners, a slow band of brightness.
uniform vec2 size = vec2(480.0, 390.0);
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float line = 0.86 + 0.14 * sin(UV.y * size.y * 2.0944);
	float vig = 1.0 - 0.55 * smoothstep(0.55, 1.35, length(q * vec2(0.92, 0.96)));
	float band = 1.0 - 0.07 * smoothstep(0.16, 0.0, abs(fract(UV.y - TIME * 0.09) - 0.5));
	vec2 e = min(UV, 1.0 - UV) * size;
	float edge = smoothstep(2.0, 26.0, min(e.x, e.y));      // the painted glass takes over at the rim
	COLOR = vec4(vec3(mix(1.0, line * vig * band, edge)), 1.0);
}
