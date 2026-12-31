shader_type canvas_item;
render_mode unshaded;
// Everything that falls or flies: rain, snow, ash, sand (data/weather.json "fall"). A full-screen sheet of streaks in up to
// three depths. They belong to the world, not to the glass: they stay where they are when the camera moves, and none
// falls into the room the player stands in.
#include "sky.gdshaderinc"

uniform float amount = 0.0;						// 0 none .. 1 all of it
uniform vec4 col : source_color = vec4(0.8, 0.85, 1.0, 0.3);
uniform vec2 dir = vec2(-0.2, 1.0);				// the way it goes
uniform float len = 46.0;						// px: length of a streak (a flake: about twice its half width)
uniform float wide = 1.1;						// px: half width
uniform float speed = 1300.0;					// px a second
uniform float sway = 0.0;						// px: how far a flake drifts from side to side
uniform float gap = 30.0;						// px between two columns: small = dense
uniform int layers = 3;

float h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
float h2(vec2 v) { return fract(sin(dot(v, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 world = sky_world(UV);
	vec2 d = normalize(dir);
	vec2 q0 = vec2(dot(world, vec2(d.y, -d.x)), dot(world, d)) * zoom;
	float sum = 0.0;
	for (int i = 0; i < layers; i++) {
		float fi = float(i);
		float s = 1.25 - 0.32 * fi;														// near, middle, far
		vec2 q = q0 * (1.06 - 0.06 * fi) + fi * 137.0;
		float gw = gap * s;
		float c = floor(q.x / gw);
		float rc = h1(c + fi * 71.0);
		float per = (len * 3.0 + 220.0) * s * (0.8 + 0.5 * rc);							// px between two streaks of a column
		float y = q.y / per - TIME * speed * s * (0.85 + 0.3 * h1(c * 1.7 + 3.0)) / per + rc * 19.0;
		float r = floor(y);
		float f = y - r;
		float e = h2(vec2(c, r) + fi * 13.0);
		if (e > amount) continue;
		float side = (0.2 + 0.6 * h2(vec2(r, c + 5.0))) * gw;
		float dx = q.x - c * gw - side + (sway > 0.0 ? sin(TIME * (0.6 + e) + e * 40.0 + y * 2.0) * min(sway * s, gw * 0.18) : 0.0);
		float along = (f - 0.5) * per;													// px from the middle of the streak
		float half_l = len * s * 0.5;
		float body;
		if (len < 20.0) {
			body = 1.0 - smoothstep(0.35, 1.0, length(vec2(dx / (wide * s), along / max(half_l, wide * s))));
		} else {
			float t = clamp((along + half_l) / (2.0 * half_l), 0.0, 1.0);				// 0 tail .. 1 head
			body = (1.0 - smoothstep(0.2, 1.0, abs(dx) / (wide * s))) * step(abs(along), half_l) * t * (0.35 + 0.65 * smoothstep(1.0, 0.92, t));
		}
		sum += body * (1.0 - 0.24 * fi) * (0.55 + 0.45 * h2(vec2(r + 9.0, c)));
	}
	COLOR = vec4(col.rgb * (0.28 + 0.72 * lum), clamp(sum, 0.0, 1.0) * col.a * (1.0 - sky_inside(world)));
}
