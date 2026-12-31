// Water, seen from above at the game's angle. p: metres on the ground (one tile = one metre), depth 0 (shore) .. 1 (deep),
// cover 0..1: how much of this pixel is water. Used by shaders/water.gdshader (water floors, scripts/world/ground.gd) and
// shaders/lake.gdshader (the banks of tools/art_lakes.py). The surface only drifts and trembles: no waves, no current.

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.16, 0.15, 0.10);
uniform vec3 deep : source_color = vec3(0.035, 0.045, 0.04);
uniform vec3 sky : source_color = vec3(0.42, 0.45, 0.46);		// what the surface mirrors
uniform float murk = 0.72;								// how much of the ground is hidden where it is shallow
uniform float mirror = 0.30;							// how strongly it mirrors
uniform float scum = 0.0;								// film and dirt on it, 0..1
uniform vec3 scum_col : source_color = vec3(0.13, 0.14, 0.05);
uniform float glow = 0.0;								// toxic water gives a little light of its own
uniform float speed = 1.0;
uniform float rain = 0.0;								// 0..1: rings of falling drops

float w_n(vec2 q) { return texture(noise_tex, q).r; }

// Height of the surface: small ripples in two sheets that drift across each other, on a slow swell. Ripples are longer
// across the view than along it, as they look from a low camera. q: metres, turned so that x runs across the picture.
float w_h(vec2 q, float t) {
	return texture(noise_tex, q * vec2(0.115, 0.335) + vec2(0.0110, 0.0052) * t).g * 0.30
		+ texture(noise_tex, q * vec2(0.150, 0.470) + vec2(-0.0084, 0.0091) * t + 0.37).b * 0.20
		+ texture(noise_tex, q * vec2(0.040, 0.085) + vec2(0.0021, -0.0017) * t).r * 0.50;
}

float w_ring(vec2 p, float t) {
	vec2 c = floor(p); vec2 f = p - c;
	float a = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
	float b = fract(a * 57.31 + 0.13);
	float ph = fract(t * (0.75 + 0.5 * a) + b);
	float cyc = floor(t * (0.75 + 0.5 * a) + b);
	vec2 at = 0.25 + 0.5 * vec2(fract(a * 91.7 + cyc * 0.618), fract(b * 37.3 + cyc * 0.381));
	float d = distance(f, at);
	return (1.0 - smoothstep(0.0, 0.045, abs(d - ph * 0.30))) * (1.0 - ph) * (1.0 - ph);
}

vec4 water(vec2 p, float depth, float cover, float now, out vec2 slope) {
	float t = now * speed;
	const float ST = 0.10;
	vec2 q = vec2(p.x - p.y, p.x + p.y) * 0.7071;
	float h = w_h(q, t);
	vec2 g = vec2(w_h(q + vec2(ST, 0.0), t) - h, w_h(q + vec2(0.0, ST), t) - h) / ST;		// slope of the surface, mostly within +-0.4
	slope = g;
	float far = w_n(p * 0.031 + 0.21);
	float d = clamp(depth + (far - 0.5) * 0.22 + g.y * 0.10, 0.0, 1.0);
	vec3 c = mix(shallow, deep, smoothstep(0.0, 1.0, d));
	// light that gathers on the bottom of the shallows
	float net = abs(texture(noise_tex, p * 0.41 + g * 0.03 + vec2(0.017, 0.008) * t).g - texture(noise_tex, p * 0.37 + g * 0.03 - vec2(0.011, 0.016) * t).b);
	c += shallow * 0.55 * (1.0 - smoothstep(0.0, 0.055, net)) * (1.0 - smoothstep(0.05, 0.55, d));
	// the sky: more of it on the side of a ripple that leans away from us (down the picture is +x +y)
	float lean = g.y;
	float m = mirror * (0.72 + 0.56 * smoothstep(-0.55, 0.55, lean)) * (0.65 + 0.7 * far);
	c = mix(c, sky, clamp(m, 0.0, 0.8));
	float glint = smoothstep(0.24, 0.42, lean) * smoothstep(0.42, 0.72, w_n(p * 0.093 - vec2(0.004, 0.002) * t));
	c += sky * 0.20 * glint;
	if (scum > 0.0) {
		float s = texture(noise_tex, p * 0.083 + g * 0.012 + vec2(0.0016, 0.0009) * t).b * 0.6 + texture(noise_tex, p * 0.29 + vec2(0.0016, 0.0009) * t).r * 0.4;
		float k = smoothstep(0.62 - 0.30 * scum, 0.70 - 0.22 * scum, s) * (0.55 + 0.45 * texture(noise_tex, p * 1.3).g);
		c = mix(c, scum_col * (0.75 + 0.6 * texture(noise_tex, p * 0.9).r), 0.85 * k);
	}
	if (rain > 0.0) c += sky * 0.30 * rain * (w_ring(p * 1.6, now) + w_ring(p * 2.3 + 0.5, now + 0.4));
	c += shallow * glow * (0.35 + 0.65 * smoothstep(0.35, 0.7, h * 0.6));
	return vec4(c, cover * mix(murk, 0.985, smoothstep(0.0, 0.42, d)));
}

// What a lamp does on it: the crests that lean towards us throw its light back in short bright dashes.
vec3 glitter(vec3 water_col, vec3 lamp, vec2 slope, float cover) {
	float k = smoothstep(0.02, 0.42, slope.y) * (1.0 - 0.6 * smoothstep(0.10, 0.45, abs(slope.x)));
	return water_col * lamp + lamp * k * cover * (0.09 + 0.55 * mirror);
}
