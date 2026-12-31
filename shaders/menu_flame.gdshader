shader_type canvas_item;
render_mode blend_add, unshaded;
// Camp fire of the title screen: three layers of rising noise inside a tongue-shaped mask.
uniform float power = 1.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 7.0) * 0.28 + n(p * 4.3 + 19.0) * 0.15 + n(p * 8.7) * 0.07; }
float tongue(vec2 u, float x, float w, float top, float seed) {
	float y = u.y / top;                                   // 0 at the logs, 1 at the tip
	float sway = (fbm(vec2(seed, u.y * 2.2 - TIME * 1.5)) - 0.5) * 0.75 * y;
	float d = abs(u.x - x - sway * w * 3.0) / (w * (1.0 - 0.75 * max(y, 0.0) - 0.8 * max(-y, 0.0)) + 0.001);
	float body = 1.0 - smoothstep(0.1, 1.0, d);
	float t = fbm(vec2(u.x * 7.0 + seed, u.y * 3.4 - TIME * 2.3));
	return clamp(body * (1.15 - y) * 1.25 * smoothstep(-0.14, 0.14, y) - (1.0 - t) * (0.45 + 0.95 * y), 0.0, 1.0);
}
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, (1.0 - UV.y) * 1.25 - 0.12);
	float k = 0.5 + 0.5 * n(vec2(TIME * 2.6, 3.0));
	float f = tongue(u, 0.02, 0.40, 0.86 + 0.16 * k, 1.7);
	f = max(f, tongue(u, -0.24, 0.27, 0.56 + 0.18 * n(vec2(TIME * 2.0, 9.0)), 5.1) * 0.9);
	f = max(f, tongue(u, 0.27, 0.26, 0.50 + 0.20 * n(vec2(TIME * 2.3, 14.0)), 8.3) * 0.9);
	vec3 c = mix(vec3(0.55, 0.07, 0.01), vec3(1.0, 0.36, 0.05), smoothstep(0.0, 0.32, f));
	c = mix(c, vec3(1.0, 0.76, 0.32), smoothstep(0.30, 0.70, f));
	c = mix(c, vec3(1.0, 0.93, 0.70), smoothstep(0.72, 1.05, f));
	COLOR = vec4(c * smoothstep(0.0, 0.30, f) * 0.80 * power, 1.0);
}
