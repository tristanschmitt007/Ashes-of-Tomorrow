shader_type canvas_item;
// What a figure holds in its hand, laid over the figure (scripts/world/actor.gd). The figure and the thing each have a
// second picture that says how near every pixel is to the camera (<sheet>_d.png, made by tools/art_tripo_chars.py --hands
// and tools/art_hands.py). A pixel of the thing is drawn only where nothing of the figure lies in front of it: so the
// fingers close round the grip, a sleeve crosses the stock, and what is behind the back stays behind it.

uniform sampler2D body_d : filter_nearest, hint_default_black;
uniform sampler2D held_d : filter_nearest, hint_default_black;
uniform vec4 cell = vec4(0.0, 0.0, 26.0, 8.0);	// column and row of the frame the body shows, columns and rows of its sheet
uniform vec3 fr = vec3(72.0, 112.0, 144.0);		// the feet in the frame, the size of the frame, in logical px
uniform vec2 at = vec2(0.0);					// the hand, from the feet
uniform float k = 0.5;							// scale and turn of the sprite
uniform float turn = 0.0;
uniform float wz = 0.0;							// how near the hand is, metres
uniform float dz = 1.0;							// range of the thing's own depth picture, metres
uniform vec2 butt = vec2(0.0);					// a long gun: the way from the hand to its stock on the picture, length 1; else 0
const float LIFT = 0.88;						// gun metal is nearly black: its shadows are lifted (1 = as painted)
const float SHARP = -0.75;						// a finer mipmap than the size on screen asks for: small things stay crisp
const vec4 RIM = vec4(0.02, 0.02, 0.025, 0.85);	// a thin dark edge round the thing, or a trigger guard or a magazine is lost on the ground
const float BODY_R = 0.75;						// range of the figures' depth sheets, metres (DEPTH_R in the tool)
varying vec2 lp;
varying vec4 vc;

void vertex() {
	vc = COLOR;
	vec2 v = VERTEX * k;
	lp = at + vec2(cos(turn) * v.x - sin(turn) * v.y, sin(turn) * v.x + cos(turn) * v.y) + fr.xy;
}

// How far the thing is seen past one pixel of the figure: 1 in front of it (or where there is no figure), 0 behind it.
float seen(vec2 texel, float px, float mine) {
	if (texel.x < 0.0 || texel.y < 0.0 || texel.x >= px || texel.y >= px) return 1.0;	// (never a neighbour's frame)
	float b = texelFetch(body_d, ivec2(cell.xy * px + texel), 0).r * 255.0;
	return b < 0.5 ? 1.0 : smoothstep(-0.007, 0.003, mine - ((b - 1.0) / 253.0 * 2.0 - 1.0) * BODY_R);
}

void fragment() {
	vec2 px1 = TEXTURE_PIXEL_SIZE / k * 0.4;	// (k: one pixel of the picture in logical px)
	vec4 t = texture(TEXTURE, UV, SHARP);
	float o = max(max(texture(TEXTURE, UV + vec2(px1.x, 0.0)).a, texture(TEXTURE, UV - vec2(px1.x, 0.0)).a), max(texture(TEXTURE, UV + vec2(0.0, px1.y)).a, texture(TEXTURE, UV - vec2(0.0, px1.y)).a));
	float rim = max(0.0, o - t.a) * RIM.a;
	float al = t.a + rim * (1.0 - t.a);
	COLOR = vc * vec4(mix(RIM.rgb, pow(t.rgb, vec3(LIFT)), al > 0.001 ? t.a / al : 0.0), al);
	if (lp.x >= 0.0 && lp.y >= 0.0 && lp.x < fr.z && lp.y < fr.z) {
		float h = texture(held_d, UV).r * 255.0;
		float rimk = 0.0;
		if (h < 0.5) {	// the soft edge of the thing has no depth of its own: it goes with what it is the edge of
			vec2 e = 1.6 / vec2(textureSize(held_d, 0));	// (the depth picture is coarser than the colours)
			h = max(max(texture(held_d, UV + vec2(e.x, 0.0)).r, texture(held_d, UV - vec2(e.x, 0.0)).r), max(texture(held_d, UV + vec2(0.0, e.y)).r, texture(held_d, UV - vec2(0.0, e.y)).r)) * 255.0;
			rimk = 0.015;
		}
		if (h > 0.5) {
			float near = wz + ((h - 1.0) / 253.0 * 2.0 - 1.0) * dz - rimk;
			// the stock sits in a soft shoulder or under the arm: it sinks in a little instead of coming out on the other side
			near -= clamp((dot(lp - fr.xy - at, butt) - 4.0) * 0.012, 0.0, 0.10);
			// the four pixels of the figure round this place, mixed: the edge of a finger stays as smooth as the finger
			float px = float(textureSize(body_d, 0).x) / cell.z;
			vec2 q = lp / fr.z * px - 0.5; vec2 o = floor(q); q -= o;
			COLOR.a *= mix(mix(seen(o, px, near), seen(o + vec2(1.0, 0.0), px, near), q.x), mix(seen(o + vec2(0.0, 1.0), px, near), seen(o + vec2(1.0, 1.0), px, near), q.x), q.y);
		}
	}
}
