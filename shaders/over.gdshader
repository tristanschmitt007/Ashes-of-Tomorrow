shader_type canvas_item;
// The hands of somebody who stands behind a counter, drawn once more over the counter (scripts/world/actor.gd, _over_show).
// The depth sheet of the figure (<sheet>_d.png, tools/art_tripo_chars.py --hands) says for every pixel how far it reaches towards
// the camera; with the place on the picture that is a point in space. Kept is what lies beyond the edge of the board and not below it.

uniform sampler2D body_d : filter_nearest, hint_default_black;
uniform vec4 cell = vec4(0.0, 0.0, 26.0, 8.0);	// column and row of the frame, columns and rows of the sheet
uniform vec3 fr = vec3(72.0, 112.0, 144.0);		// the feet in the frame, the size of the frame, in logical px
uniform vec2 dir = vec2(0.0, 1.0);				// where the figure looks, on the map
uniform float edge = 0.42;						// how far ahead of it the board begins, metres
const float PX = 67.882;						// logical px to a metre on the picture
const float BODY_R = 0.75;						// range of the depth sheets, metres
const float LOW = 0.80;							// nothing lower than this lies on a counter
varying vec4 vc;

void vertex() { vc = COLOR; }

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 p = (UV * vec2(cell.z, cell.w) - cell.xy) * fr.z;	// where in the frame
	float keep = 0.0;
	if (t.a > 0.01 && p.x >= 0.0 && p.y >= 0.0 && p.x < fr.z && p.y < fr.z) {
		float n = float(textureSize(body_d, 0).y) / cell.w;
		ivec2 o = ivec2(cell.xy * n);
		ivec2 q = ivec2(p / fr.z * n);
		// the soft rim of the figure has no depth of its own: it goes with the nearest pixel that has one
		float b = 0.0;
		for (int i = 0; i < 9 && b < 0.5; i++) {
			ivec2 e = i == 0 ? ivec2(0) : (i < 5 ? ivec2((i % 2) * (i < 3 ? 1 : -1), ((i + 1) % 2) * (i < 3 ? 1 : -1)) : ivec2(i < 7 ? 1 : -1, i % 2 == 0 ? 1 : -1));
			b = texelFetch(body_d, o + clamp(q + e, ivec2(0), ivec2(int(n) - 1)), 0).r * 255.0;
		}
		if (b > 0.5) {
			float c = ((b - 1.0) / 253.0 * 2.0 - 1.0) * BODY_R / 1.1547;		// towards the camera along the ground
			float s = (p.x - fr.x) / PX;										// to the right of the picture
			float v = -(p.y - fr.y) / PX;										// up on the picture
			float h = (v + 0.5 * c) / 0.8660;									// height above the ground
			vec2 w = vec2(c + s, c - s) * 0.70711;								// on the map, from the feet
			keep = smoothstep(edge - 0.015, edge + 0.015, dot(w, dir)) * step(LOW, h);
		}
	}
	COLOR = vc * vec4(t.rgb, t.a * keep);
}
