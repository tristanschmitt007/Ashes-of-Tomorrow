shader_type canvas_item;
// White water on the ground below a fall, and the streaks it leaves on a river (scripts/world/ext/dam.gd). UV in metres, it runs off in +y.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 white : source_color = vec4(0.70, 0.745, 0.75, 1.0);
uniform vec2 size = vec2(10.0);
uniform float flow = 0.6;
uniform float seed = 0.0;

void fragment() {
	vec2 p = UV + vec2(seed * 17.0, seed * 5.0);
	float u = UV.y / size.y;
	float sp = mix(1.9, 0.75, smoothstep(0.0, 0.5, u));
	vec2 wob = vec2(texture(noise_tex, p * 0.045 + vec2(0.0, -TIME * 0.02)).r, texture(noise_tex, p * 0.05 + 0.4 + vec2(0.0, -TIME * 0.02)).g) - 0.5;
	vec2 q = p + wob * 3.4;
	float a = texture(noise_tex, vec2(q.x * 0.20, q.y * 0.085 - TIME * 0.085 * sp)).r;
	float b = texture(noise_tex, vec2(q.x * 0.52 + 0.3, q.y * 0.21 - TIME * 0.19 * sp)).g;
	float c = texture(noise_tex, vec2(q.x * 1.25, q.y * 0.55 - TIME * 0.34 * sp)).b;
	float n = a * 0.44 + b * 0.34 + c * 0.22;
	float near = 1.0 - smoothstep(0.0, 0.42, u);							// boils where it lands
	float cut = mix(0.66, 0.40, near * flow) - 0.05 * flow;
	float al = smoothstep(cut, cut + 0.14, n) * mix(0.34, 0.95, near) * flow;
	float edge = smoothstep(0.0, 1.1, UV.x + (c - 0.5) * 1.2) * smoothstep(0.0, 1.1, size.x - UV.x + (b - 0.5) * 1.2);
	al *= edge * (1.0 - smoothstep(0.72, 1.0, u)) * smoothstep(0.0, 0.05, u);
	COLOR = vec4(white.rgb * (0.78 + 0.4 * c), clamp(al, 0.0, 1.0));
}
