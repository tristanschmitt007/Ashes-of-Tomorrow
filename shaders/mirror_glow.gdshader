shader_type canvas_item;
render_mode unshaded, blend_add;
// The lamps of what floats, seen again in the water by night: as shaders/mirror.gdshader, but the picture is nothing but light.
// the thing meets the water: `foot` has, for every strip of the picture, how far down that line is. Ripples break it up, the more the further away.
#include "water.gdshaderinc"

uniform sampler2D foot : filter_nearest, repeat_disable;		// r: px from the top of the picture, 0 = nothing there
uniform float strips = 2.0;									// how many values `foot` has, one every 24 px
uniform vec2 pic = vec2(100.0);								// size of the picture in map px
uniform float top = 0.0;									// the quad begins this far below the top of the picture
uniform float gap = 0.0;									// how far the water lies under the line, in map px
uniform float strength = 0.5;

varying vec2 wpos;
varying vec2 at;

void vertex() {
	at = UV * pic + vec2(0.0, top);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);
	int i = int(floor(at.x / 24.0));
	float fa = texelFetch(foot, ivec2(i, 0), 0).r;
	float fb = texelFetch(foot, ivec2(min(i + 1, int(strips) - 1), 0), 0).r;
	if (fa < 1.0 || fb < 1.0) discard;													// nothing stands there
	float ft = mix(fa, fb, fract(at.x / 24.0));
	float down = at.y - ft - gap * 2.0;														// px under the turned-over foot
	float far = clamp((at.y - ft - gap) / 260.0, 0.0, 1.0);
	float n1 = texture(noise_tex, vec2(p.x * 0.55 + p.y * 0.55, (p.x - p.y) * 0.10) + vec2(TIME * 0.014, TIME * 0.009)).g - 0.5;
	float n2 = texture(noise_tex, p * 0.9 - vec2(TIME * 0.021, 0.0)).r - 0.5;
	vec2 q = vec2(at.x + (n1 * 26.0 + n2 * 9.0) * (0.12 + far), ft - down + n2 * 14.0 * far);
	if (down < 0.0 || q.y < 0.0 || q.x < 0.0 || q.x > pic.x) discard;
	vec4 c = texture(TEXTURE, q / pic);
	c.a *= strength * (1.0 - 0.75 * far) * smoothstep(0.0, 5.0, down + 3.0) * (0.78 + 0.5 * n1);
	COLOR = c;																				// (COLOR arrives here already multiplied with the picture at UV, which is the one thing not wanted)
}
