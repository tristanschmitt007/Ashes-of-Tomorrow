shader_type canvas_item;
render_mode blend_add, unshaded;
// Mist that drifts through the street of the title screen.
float h(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * vec2(5.0, 2.6);
	float a = n(p + vec2(TIME * 0.045, 0.0)) * 0.55 + n(p * 2.3 + vec2(TIME * 0.08, 4.0)) * 0.3 + n(p * 5.1 - vec2(TIME * 0.05, 1.0)) * 0.15;
	a = smoothstep(0.40, 0.85, a) * smoothstep(0.0, 0.45, UV.y) * smoothstep(1.0, 0.55, UV.y) * smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.8, UV.x);
	COLOR = vec4(vec3(0.42, 0.60, 0.56) * a * 0.26, 1.0);
}
