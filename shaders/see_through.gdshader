shader_type canvas_item;
// The window in whatever stands between the camera and somebody the player can see (scripts/world/ext/ambient.gd,
// _fade_tall). A house, a wall, a wreck or a tower that hides him is shown slightly see-through as a whole (that is the
// node's own alpha), and around each person a soft oval opens in it, the way the old isometric games cut their walls:
// the character is seen clearly and the building stays a building. One material is shared by everything that is in
// the way, so the window is set once per frame. Lighting is left alone: 2D lights and the day/night tint still apply.

#include "snow_cap.gdshaderinc"

uniform vec2 hole[4];          // world positions (middle of the body) of up to four people
uniform int holes = 0;
uniform float inner = 46.0;    // logical px from the body: open
uniform float outer = 128.0;   // logical px: back to the object's own alpha
uniform float open_a = 0.07;   // what is left of the object in the middle of the window

varying vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR.rgb = snow_cap(COLOR.rgb, COLOR.a, SNOW_UP(UV, TEXTURE_PIXEL_SIZE), wpos);      // the snow stays on it
	float m = 1.0;
	for (int i = 0; i < 4; i++) {
		if (i >= holes) break;
		vec2 d = (wpos - hole[i]) * vec2(1.0, 0.7);      // taller than wide: a person, not a ball
		m = min(m, smoothstep(inner, outer, length(d)));
	}
	COLOR.a *= mix(open_a, 1.0, m);
}
