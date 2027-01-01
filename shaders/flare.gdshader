shader_type canvas_item;
render_mode blend_add, unshaded;
// A gas flare (scripts/world/ext/rig.gd): a flame as long as a bus that has burned for sixteen years. It tears itself off at its tip, and the wind leans on it.
uniform float power = 1.0;									// 0 = out, .35 = turned down, 1 = as it always was
uniform float wind = 0.5;									// how far it leans to the right
float h(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 7.0) * 0.28 + n(p * 4.3 + 19.0) * 0.15 + n(p * 8.7) * 0.07; }
void fragment() {
	vec2 u = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);				// the nozzle is at (-.55, .06)
	u -= vec2(-0.55, 0.06);
	float y = u.y / (0.30 + 0.60 * power);
	float gust = n(vec2(TIME * 0.9, 2.0)) * 0.6 + n(vec2(TIME * 2.3, 8.0)) * 0.4;
	float bow = (wind * (0.85 + 0.5 * gust)) * pow(max(y, 0.0), 1.55) * 0.95;
	float roll = (fbm(vec2(u.y * 3.1 - TIME * 2.1, 4.0)) - 0.5) * 0.52 * smoothstep(0.05, 0.9, y);
	float x = u.x - bow - roll;
	float wide = 0.045 + 0.30 * pow(clamp(y, 0.0, 1.0), 0.72) * (1.0 - 0.45 * y);
	float body = 1.0 - smoothstep(0.15, 1.0, abs(x) / wide);
	float tear = fbm(vec2(x * 5.5 + TIME * 0.35, u.y * 5.2 - TIME * 3.4));
	float f = clamp(body * 1.55 - (1.0 - tear) * (0.30 + 1.30 * max(y, 0.0)) - smoothstep(0.72, 1.12, y), 0.0, 1.0) * smoothstep(-0.02, 0.03, u.y);
	// rags that have come loose
	float rag = fbm(vec2(x * 3.2, u.y * 3.0 - TIME * 2.6) + 11.0);
	f = max(f, 0.8 * smoothstep(0.60, 0.72, rag) * (1.0 - smoothstep(0.2, 1.0, abs(x) / (wide * 1.15))) * smoothstep(0.55, 0.80, y) * (1.0 - smoothstep(1.05, 1.35, y)));
	vec3 c = mix(vec3(0.42, 0.05, 0.01), vec3(1.0, 0.33, 0.05), smoothstep(0.0, 0.30, f));
	c = mix(c, vec3(1.0, 0.70, 0.26), smoothstep(0.26, 0.62, f));
	c = mix(c, vec3(1.0, 0.95, 0.76), smoothstep(0.62, 1.0, f));
	c = mix(c, vec3(0.30, 0.42, 0.95), (1.0 - smoothstep(0.0, 0.10, y)) * 0.55);			// blue where it leaves the pipe
	float edge = smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.93, UV.x) * smoothstep(0.0, 0.08, UV.y);
	COLOR = vec4(c * smoothstep(0.0, 0.26, f) * edge * smoothstep(0.0, 0.05, power), 1.0);
}
