shader_type canvas_item;
// Water that runs out of a pipe and falls into the channel (scripts/world/ext/sewer.gd). UV.y: 0 at the lip, 1 at the water.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 body : source_color = vec4(0.17, 0.16, 0.09, 1.0);
uniform vec4 shine : source_color = vec4(0.62, 0.64, 0.52, 1.0);
uniform float flow = 1.0;			// 1 a stream, 0.3 a few threads
uniform float seed = 0.0;

void fragment() {
	float x = UV.x + seed; float y = UV.y;
	float s = texture(noise_tex, vec2(x * 0.55, y * 0.10 - TIME * 0.42)).r * 0.6 + texture(noise_tex, vec2(x * 1.3 + 0.3, y * 0.16 - TIME * 0.63)).g * 0.4;
	float side = smoothstep(0.0, 0.16, UV.x) * (1.0 - smoothstep(0.84, 1.0, UV.x));
	float cut = mix(0.66, 0.30, flow) + 0.12 * y;							// it comes apart on its way down
	float a = smoothstep(cut - 0.10, cut + 0.12, s) * side;
	float hi = smoothstep(cut + 0.10, cut + 0.36, s);
	float foam = smoothstep(0.80, 1.0, y) * 0.5;
	COLOR = vec4(mix(body.rgb, shine.rgb, clamp(hi * 0.65 + foam, 0.0, 1.0)), a * (0.88 - 0.25 * hi));
}
