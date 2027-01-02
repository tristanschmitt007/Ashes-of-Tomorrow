shader_type canvas_item;
// The river where it slides down a weir (scripts/world/ext/river.gd). UV in metres: x across, y down the slope from the sill.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 body : source_color = vec4(0.15, 0.17, 0.12, 1.0);
uniform vec4 white : source_color = vec4(0.80, 0.83, 0.82, 1.0);
uniform float len = 2.6;
uniform float flow = 1.0;
uniform float soft = 0.35;					// over how many metres it goes over into the water at its foot

void fragment() {
	float y = UV.y; float x = UV.x;
	float s = sqrt(y + 0.25) * 2.6; float t = TIME * 2.3;								// faster and faster: the pattern is drawn out
	float a = texture(noise_tex, vec2(x * 0.42, (s - t) * 0.085)).r;
	float b = texture(noise_tex, vec2(x * 1.15 + 0.3, (s - t * 1.15) * 0.150)).g;
	float c = texture(noise_tex, vec2(x * 2.60 + 0.7, (s - t * 1.3) * 0.260)).b;
	float n = a * 0.42 + b * 0.34 + c * 0.24;
	float k = clamp(y / len, 0.0, 1.0);
	float lane = texture(noise_tex, vec2(x * 0.14 + 0.13, 0.37)).r;						// where it is thin one sees the planks
	float foam = smoothstep(0.60 - 0.34 * k, 0.78 - 0.26 * k, n + (lane - 0.5) * 0.30);
	foam = max(foam, smoothstep(0.80, 1.0, k) * smoothstep(0.30, 0.52, n + 0.12));
	float film = mix(0.80, 0.62, k) * smoothstep(0.16, 0.34, n + lane * 0.2);
	vec3 col = mix(body.rgb * (0.75 + 0.75 * b), white.rgb * (0.78 + 0.34 * c), clamp(foam, 0.0, 1.0));
	col += white.rgb * 0.30 * smoothstep(0.10, 0.0, abs(k - 0.03)) * smoothstep(0.35, 0.6, b);		// the bright line where it bends over the sill
	COLOR = vec4(col, clamp(max(film, foam), 0.0, 0.97) * smoothstep(0.0, 0.06, y + 0.03) * (1.0 - smoothstep(len - soft, len, y)) * flow);
}
