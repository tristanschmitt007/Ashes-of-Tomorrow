shader_type canvas_item;
// Haze over the ground beyond the map edge (scripts/world/ext/flora.gd). The mesh carries the fog colour and, in the
// vertex alpha, how deep in the haze a point lies (0 at the map edge, 1 where nothing can be seen any more).
// Two layers of slowly drifting noise break the edge of the haze into banks.

uniform sampler2D noise : repeat_enable, filter_linear;
varying vec2 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float a = COLOR.a;
	float n = texture(noise, wp / vec2(1500.0, 750.0) + TIME * vec2(0.007, 0.002)).r * 0.65
		+ texture(noise, wp / vec2(560.0, 280.0) - TIME * vec2(0.005, 0.003)).r * 0.35;
	a = clamp(a + (n - 0.5) * 1.5 * a * (1.0 - a) * 2.0, 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	COLOR = vec4(COLOR.rgb, a);
}
