shader_type canvas_item;
// Water running down the chute of a dam (scripts/world/ext/dam.gd). UV in metres: x across, y down from the lip.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 body : source_color = vec4(0.17, 0.215, 0.215, 1.0);
uniform vec4 white : source_color = vec4(0.76, 0.80, 0.81, 1.0);
uniform float flow = 0.6;			// 0.1 a few threads, 0.5 half of the slope is wet, 1 a sheet
uniform float len = 20.0;
uniform float wide = 9.6;
uniform float fade = 0.0;			// 1: it is lost in the mist at its foot

void fragment() {
	float y = UV.y; float x = UV.x;
	float s = sqrt(y + 0.6) * 4.2;									// it gets faster: the same pattern is drawn out further down
	float t = TIME * 2.6;
	float wob = (texture(noise_tex, vec2(x * 0.06, y * 0.03 - TIME * 0.05)).r - 0.5) * 0.7;
	float a = texture(noise_tex, vec2((x + wob) * 0.16, (s - t) * 0.055)).r;
	float b = texture(noise_tex, vec2((x + wob) * 0.47 + 0.3, (s - t * 1.25) * 0.090)).g;
	float c = texture(noise_tex, vec2(x * 1.30 + 0.7, (s - t * 1.5) * 0.150)).b;
	float n = a * 0.50 + b * 0.32 + c * 0.18;
	float lane = texture(noise_tex, vec2(x * 0.085 + 0.13, 0.37)).r * 0.75 + texture(noise_tex, vec2(x * 0.31, 0.71)).g * 0.25;		// where it likes to run when there is little of it
	float cut = mix(0.78, 0.30, flow) - (lane - 0.5) * 1.1 * (1.0 - flow);
	float side = smoothstep(0.0, 0.5, x) * (1.0 - smoothstep(wide - 0.5, wide, x));
	float film = smoothstep(cut - 0.16, cut + 0.02, n) * 0.62;
	float foam = smoothstep(cut + 0.02, cut + 0.20, n) * (0.55 + 0.45 * smoothstep(0.0, 9.0, y));
	float al = clamp(max(film, foam), 0.0, 1.0) * side * smoothstep(0.0, 0.25, y);
	if (fade > 0.5) al *= 1.0 - smoothstep(0.66, 0.98, y / len);
	else foam = max(foam, smoothstep(0.90, 1.0, y / len) * 0.8 * smoothstep(0.30, 0.6, n + flow * 0.2));
	COLOR = vec4(mix(body.rgb, white.rgb * (0.80 + 0.35 * c), clamp(foam, 0.0, 1.0)), al);
}
