shader_type canvas_item;
// Wind for the flora layer (scripts/world/ext/flora.gd). Tips move, roots stay: every vertex is pushed sideways in
// proportion to its height above the root of its plant. A steady lean along the wind, a quick flutter on top of it,
// and gust fronts that travel across the map as slow, bent waves. `wind` is set from the weather (calm 0.3 .. storm 2.2).
// Lighting is left alone: the plants take the 2D lights and the day/night CanvasModulate like every other sprite.

uniform float wind = 0.6;
uniform vec2 wind_dir = vec2(0.97, 0.24);   // screen direction the gusts travel in (normalised)
uniform float px_scale = 1.0;                // texture px per logical px in the item's own space (2 for atlas sprites)
uniform float mesh_mode = 0.0;               // 1: chunk mesh, the height above the root comes in COLOR.a (x 96 px)
                                             // 0: single sprite with its root at local y = 0

void vertex() {
	float h;       // height above the root, logical px
	vec2 wp;       // where the plant stands in the world
	if (mesh_mode > 0.5) {
		h = COLOR.a * 96.0;
		COLOR.a = 1.0;
		wp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy + vec2(0.0, h);
	} else {
		h = max(0.0, -VERTEX.y) / px_scale;
		wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	}
	float along = dot(wp, wind_dir);
	float across = dot(wp, vec2(-wind_dir.y, wind_dir.x));
	// gust fronts: about 1500 px apart, 250 px per second, bent so that they never look like a ruler line
	float g = sin(along * 0.0042 - TIME * 1.05 + sin(across * 0.0031 + TIME * 0.11) * 1.8);
	g = smoothstep(-0.15, 1.0, g);
	float flutter = sin(TIME * 2.3 + wp.x * 0.031 + wp.y * 0.047) * 0.6 + sin(TIME * 4.3 + wp.x * 0.083 - wp.y * 0.029) * 0.4;
	float lean = wind * (0.02 + 0.11 * g);
	float sway = wind * (0.022 + 0.045 * g) * flutter;
	float d = h * (lean + sway);
	// taller plants bend rather than shear: the push grows a little faster than the height
	d *= 0.75 + h * 0.006;
	VERTEX.x += d * px_scale * sign(wind_dir.x);
	VERTEX.y += abs(d) * 0.22 * px_scale;     // a bent stalk is a little lower
}
