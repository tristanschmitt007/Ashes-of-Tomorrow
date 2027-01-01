shader_type canvas_item;
// A tree seen from above its tip (scripts/world/ext/height.gd): the further down, the more air is between it and the eye.
uniform vec4 haze : source_color = vec4(0.17, 0.21, 0.19, 1.0);
uniform float near = 0.06;				// haze at the tip
uniform float far = 0.80;				// and at the foot
uniform float dark = 0.74;

void fragment() {
	vec4 c = COLOR;
	float k = mix(near, far, smoothstep(0.0, 0.85, UV.y));
	COLOR = vec4(mix(c.rgb * dark, haze.rgb, k), c.a);
}
