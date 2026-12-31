shader_type canvas_item;
render_mode unshaded;
// What hangs in the air: fog, blown sand, the haze of heavy rain (data/weather.json "veil"). Banks drift over the land and
// belong to it, not to the screen. It is thinner around the player, so that the game stays playable, and there is none in
// the room the player stands in.
#include "sky.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float amount = 0.0;
uniform vec4 col : source_color = vec4(0.65, 0.68, 0.67, 0.4);
uniform float banks = 0.7;						// 0 even .. 1 torn into banks
uniform vec2 drift = vec2(26.0, 5.0);			// px a second
uniform float near = 340.0;						// px around the player where one still sees
uniform float thin = 0.35;						// how much of it is left right beside the player
uniform float scale = 1.0;
uniform vec2 who;								// world position of the player

void fragment() {
	vec2 world = sky_world(UV);
	vec2 q = world * vec2(1.0, 1.7) / (2600.0 * scale);									// lies flat on the land
	vec2 t = drift * TIME * vec2(1.0, 1.7) / (2600.0 * scale);
	float bend = texture(noise_tex, q * 0.7 - t * 0.35).g - 0.5;
	float n = texture(noise_tex, q - t + bend * 0.10).r * 0.62 + texture(noise_tex, q * 2.7 - t * 1.9 + bend * 0.16).b * 0.38;
	float a = mix(1.0, smoothstep(0.30, 0.70, n) * 1.35, banks);
	float d = length((world - who) * vec2(1.0, 1.55));
	a *= mix(thin, 1.0, smoothstep(near * 0.25, near * 1.7, d));
	vec3 c = col.rgb * (0.88 + 0.24 * n) * (0.10 + 0.90 * lum);
	COLOR = vec4(c, clamp(a * col.a * amount, 0.0, 0.93) * (1.0 - sky_inside(world)));
}
