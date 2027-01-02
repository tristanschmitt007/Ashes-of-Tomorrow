shader_type canvas_item;
// Water that goes somewhere (scripts/world/ext/river.gd). UV: metres on the map, down the map (+y) is downstream. The surface is the one of
// water.gdshaderinc, carried along; on it long streaks, and white water below a weir that is drawn out and comes to rest further down.
#include "water.gdshaderinc"
uniform float run = 0.8;				// metres in a second
uniform vec4 body = vec4(0.0, 0.0, 10.0, 10.0);	// x0, x1: the sides; y0, y1: where this reach begins and ends
uniform float foam = 0.0;				// 1: it comes down a weir at y0
uniform float reach = 9.0;				// how far the white water goes
uniform vec2 jet = vec2(-99.0, -99.0);	// two sluices: white only below them (x)
uniform vec2 fade = vec2(0.0, 0.0);		// metres over which the beginning and the end of this reach go over into what lies under it
uniform vec4 under = vec4(0.0);			// shadow of a bridge: y0, y1, strength

varying vec2 slope_;
varying float wet_;

void fragment() {
	vec2 p = UV;
	float across = clamp((p.x - body.x) / max(body.y - body.x, 0.1), 0.0, 1.0);
	float mid = 1.0 - pow(abs(across * 2.0 - 1.0), 3.0);								// slower along the sides
	float side = min(p.x - body.x, body.y - p.x);
	float down = p.y - body.z;
	float t = TIME * run;
	float wob = (texture(noise_tex, vec2(p.x * 0.045, p.y * 0.030 - t * 0.010)).g - 0.5) * 1.2;
	vec2 q = vec2(p.x + wob, p.y - t);
	vec2 lean;
	vec4 w = water(vec2(p.x, p.y - t * 0.82), clamp(0.55 + side * 0.30, 0.0, 1.0), 1.0, TIME, lean);
	// broad lanes along the current: some run faster and are lighter; thin glints on them
	float a = texture(noise_tex, vec2(q.x * 0.17, q.y * 0.026)).r * 0.65 + texture(noise_tex, vec2(q.x * 0.43 + 0.3, (p.y - t * 1.25) * 0.060)).g * 0.35;
	float b = texture(noise_tex, vec2(q.x * 0.80 + 0.6, (p.y - t * 1.12) * 0.085)).b;
	float line = smoothstep(0.50, 0.68, a) * (0.35 + 0.65 * mid);
	vec3 c = w.rgb * (0.94 + 0.16 * line) + sky * (0.045 * line + 0.085 * line * smoothstep(0.55, 0.72, b));
	// white water: it boils at the foot, then it is drawn out into lanes of lace, then there are flakes
	float j = foam;
	if (jet.x > -50.0) j *= clamp(exp(-pow((p.x - jet.x - wob * 0.25) / (0.55 + down * 0.09), 2.0)) + exp(-pow((p.x - jet.y + wob * 0.25) / (0.55 + down * 0.09), 2.0)), 0.0, 1.0);
	float d1 = max(down, 0.0);
	float boil = texture(noise_tex, vec2(p.x * 0.30 + 0.06 * sin(TIME * 0.9 + p.x), (p.y - t * 0.9) * 0.20)).r * 0.60 + texture(noise_tex, vec2(p.x * 0.85, (p.y - t * 1.3) * 0.52) + 0.4).g * 0.40;
	float near = j * exp(-d1 / (reach * 0.16));
	if (jet.x > -50.0) near = clamp(near * 1.5 + 0.5 * j * exp(-d1 * 1.6), 0.0, 1.0);					// under a sluice it boils
	float churn = smoothstep(0.62 - 0.52 * near, 0.80 - 0.34 * near, boil) * smoothstep(0.03, 0.25, near);
	float lane = texture(noise_tex, vec2(q.x * 0.24 + 0.5, q.y * 0.034)).g * 0.6 + texture(noise_tex, vec2(q.x * 0.62, q.y * 0.085)).r * 0.4;
	float far_ = j * exp(-d1 / reach);
	float net1 = abs(texture(noise_tex, vec2(q.x * 0.72, q.y * 0.30)).b - 0.5);
	float net2 = abs(texture(noise_tex, vec2(q.x * 1.60 + 0.3, (p.y - t * 1.06) * 0.62)).r - 0.5);
	float f1 = fwidth(net1) * 1.5; float f2 = fwidth(net2) * 1.5;											// seen from far off a thin line gets wider and fainter, not ragged
	float lace = max(smoothstep(0.050 + f1, 0.004, net1) * 0.060 / (0.060 + f1), 0.75 * smoothstep(0.045 + f2, 0.004, net2) * 0.055 / (0.055 + f2));
	float web = lace * smoothstep(0.66 - 0.40 * far_, 0.80 - 0.36 * far_, lane) * smoothstep(0.02, 0.30, far_);
	float fl = texture(noise_tex, vec2(q.x * 1.7, q.y * 0.80)).r * 0.55 + texture(noise_tex, vec2(q.x * 0.25 + 0.2, q.y * 0.040)).b * 0.45;
	float flake = smoothstep(0.625, 0.665, fl) * (0.16 + 0.40 * far_);
	float white = clamp(churn + web * 0.80, 0.0, 1.0);
	vec3 wc = mix(vec3(0.46, 0.50, 0.47), vec3(0.78, 0.81, 0.79), smoothstep(0.35, 0.72, boil));
	c = mix(c, c * 0.8 + sky * 0.30, 0.55 * far_);														// full of air: lighter and milky
	c = mix(c, wc, clamp(white * 0.90 + flake, 0.0, 0.94));
	float lap = smoothstep(0.22, 0.02, side + 0.06 * sin(p.y * 2.3 - t * 2.0)) * (0.35 + 0.65 * smoothstep(0.40, 0.62, b));	// it licks at the stones
	c = mix(c, wc * 0.8, lap * 0.28);
	if (under.z > 0.0) c *= 1.0 - under.z * smoothstep(under.x - 0.25, under.x + 0.25, p.y) * (1.0 - smoothstep(under.y - 0.25, under.y + 0.25, p.y));
	float al = 1.0;
	if (fade.x > 0.0) al *= smoothstep(0.0, fade.x, down);
	if (fade.y > 0.0) al *= 1.0 - smoothstep(body.w - fade.y, body.w, p.y);
	COLOR = vec4(c, al);
	slope_ = lean;
	wet_ = al * (1.0 - white);
}

void light() {
	LIGHT = vec4(glitter(COLOR.rgb, LIGHT_COLOR.rgb * LIGHT_ENERGY, slope_, wet_), LIGHT_COLOR.a);
}
