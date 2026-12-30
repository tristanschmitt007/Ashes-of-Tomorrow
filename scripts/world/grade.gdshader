shader_type canvas_item;
// Final colour grade: desaturated, dark, slightly green shadows, vignette and film grain.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform float strength = 1.0;
void fragment() {
	vec3 src = texture(screen_texture, SCREEN_UV).rgb;
	vec3 c = src;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, 0.80);
	c = pow(max(c, vec3(0.0)), vec3(1.12));
	c *= vec3(1.04, 1.0, 0.90);
	c = mix(c, c * vec3(0.80, 0.97, 0.86), smoothstep(0.45, 0.0, l) * 0.6);
	vec2 q = SCREEN_UV - 0.5;
	float v = smoothstep(0.92, 0.28, length(q * vec2(1.0, 0.92)));
	c *= mix(0.42, 1.0, v);
	float n = fract(sin(dot(floor(SCREEN_UV * vec2(1600.0, 900.0)) + floor(TIME * 24.0) * 7.13, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * 0.045;
	COLOR = vec4(mix(src, c, strength), 1.0);
}
