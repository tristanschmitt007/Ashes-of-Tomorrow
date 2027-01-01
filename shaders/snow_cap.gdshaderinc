// Snow on things (scripts/world/ext/sky.gd, cap). The camera looks down from above, so what lies on top of a thing is the
// upper part of its picture: snow reaches from every upper edge down as far as the thing is deep (cap_max), stays off faces
// that are in the shade of the picture, and on trees and bushes it sits on the upper side of every clump of needles. Its
// colour does not depend on the colour of what is under it, only on the light and shade there: white on black fir as well.
uniform float snow = 0.0;						// how much snow lies, 0..1
uniform float flat_k = 0.0;						// 1: a roof, white all over
uniform float top_k = 0.0;						// 1: a whole house: only where its second picture is white (top_tex) is there roof
uniform sampler2D top_tex : filter_linear, repeat_disable;
uniform float twig_k = 0.0;						// 1: a tree or bush
uniform float bark_k = 1.0;						// 1: keep it off red bark (trees)
uniform float cap_max = 7.0;					// how far down from an upper edge the snow reaches, logical px
uniform float cap_px = 2.0;						// texture px per logical px
uniform float own_k = 0.0;						// 1: there is a second picture of it, painted with snow on every bough (white_tex)
uniform float thin_k = 0.0;						// 1: that picture is buried in snow: take only the part of it that lies on top, more the more snow there is
uniform sampler2D white_tex : filter_linear_mipmap, repeat_disable;

float snow_hash(vec2 p) { return fract(sin(dot(p, vec2(41.37, 289.13))) * 24634.6345); }
float snow_patch(vec2 p) {							// soft uneven patches, 0..1: where a roof is still bare while there is little snow
	vec2 i = floor(p); vec2 f = p - i; f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x), mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float snow_lum(vec4 t) { return dot(t.rgb, vec3(0.3, 0.59, 0.11)) / max(t.a, 0.25); }

// run: how much of the thing there is above this pixel without a gap, logical px. lum: its own brightness, near: that of what
// surrounds it, above: that a little higher up, wide: that of the whole region. full: how much of the picture around it is thing.
vec3 snow_mix(vec3 c, float run, float lum, float near, float above, float wide, float full, float roof, vec2 world) {
	float n = fract(sin(dot(floor(world * 0.9), vec2(12.9898, 78.233))) * 43758.5453);
	float wave = 0.5 + 0.25 * sin(world.x * 0.071 + sin(world.y * 0.093) * 1.7) + 0.25 * sin(world.y * 0.113 - world.x * 0.037 + 1.3);
	float lump = 0.5 + 0.5 * sin(world.x * 0.31 + sin(world.y * 0.23 + world.x * 0.11) * 1.9);
	float w = max(wide, 0.035);
	float reach = cap_max * snow * (0.62 + 0.40 * wave + 0.22 * lump);
	float face = smoothstep(0.62, 1.02, near / w);														// steep faces are the dark ones
	float k = (1.0 - smoothstep(reach * 0.72, reach + 1.2, run)) * mix(face, 1.0, 1.0 - smoothstep(cap_max * 0.10 + 1.5, cap_max * 0.24 + 5.0, run));
	k *= smoothstep(0.0, 0.30, snow);
	float thing = (1.0 - twig_k) * (1.0 - flat_k);
	k *= mix(1.0, smoothstep(0.34, 0.74, full), thing);																	// ropes, struts and spokes hold hardly any
	if (twig_k > 0.0) {
		float crest = (near - above) / w;																		// the upper side of a clump: darker above it
		float t = 0.95 * crest + 0.55 * (lum / w - 1.0) + 0.30 * (near / w - 1.0) + 0.22 * (wave - 0.5) + 0.16 * (lump - 0.5);
		k = max(k * 0.9, twig_k * smoothstep(0.30 - 0.42 * snow, 0.62 - 0.50 * snow, t) * smoothstep(0.0, 0.4, snow)
			* mix(1.0 - smoothstep(2.0, 7.0, run), 1.0, smoothstep(0.62, 0.96, full))												// (an outline carries snow only where it faces up)
			* (1.0 - 0.85 * bark_k * smoothstep(1.16, 1.42, c.r / max(c.g, 0.02))));												// (little on a red trunk)
	}
	if (roof > 0.0) {																							// bare patches only while there is little of it
		float bare = 0.12 + 0.60 * snow_patch(world * vec2(0.013, 0.021)) + 0.28 * snow_patch(world * vec2(0.047, 0.071) + 17.0);
		k = max(k, roof * smoothstep(0.98 - snow * 2.30, 1.16 - snow * 2.30, bare + (n - 0.5) * 0.05));
	}
	float light = clamp(0.70 + 0.38 * (mix(near, lum, 0.55) / w - 1.0) + 0.09 * (n - 0.5) + 0.10 * (wave - 0.5), 0.0, 1.0);
	// a cushion on a thing has a shape of its own: a line where it ends against the snowy ground behind it, bright on top, in shade where it turns down
	light = mix(light, clamp((0.92 + 0.55 * (lum / max(near, 0.02) - 1.0)) * (1.0 - 0.62 * smoothstep(0.35, 1.05, run / max(reach, 1.0))) * mix(0.55, 1.0, smoothstep(0.7, 2.6, run)), 0.0, 1.0), thing * 0.85);
	k = smoothstep(0.22, 0.74, k + 0.20 * (n - 0.5) * (1.0 - abs(2.0 * k - 1.0)));													// a snow edge is rough, not soft
	return mix(c, mix(mix(vec3(0.57, 0.63, 0.73), vec3(0.40, 0.46, 0.58), thing), vec3(0.92, 0.94, 0.965), light), clamp(k, 0.0, 1.0) * 0.95);
}

// TEXTURE cannot be handed to a function, so this part is a macro: SNOW_ON(UV, TEXTURE_PIXEL_SIZE, world position); it changes COLOR.
#define SNOW_ON(uv, texel, world) if (own_k > 0.0) { \
	if (snow > 0.0) { \
		float s_w = 0.5 + 0.25 * sin(world.x * 0.071 + sin(world.y * 0.093) * 1.7) + 0.25 * sin(world.y * 0.113 - world.x * 0.037 + 1.3); \
		vec4 s_c = texture(white_tex, uv); float s_k = smoothstep(s_w * 0.34, s_w * 0.34 + 0.12, snow); \
		if (thin_k > 0.0) { \
			float s_t = mix(0.58, 0.36, smoothstep(0.30, 1.0, snow)) + 0.10 * (s_w - 0.5);					/* what is bright enough stays white, the rest are needles */ \
			float s_b = dot(s_c.rgb, vec3(0.3, 0.59, 0.11)); \
			s_k *= mix(1.0, smoothstep(s_t - 0.07, s_t + 0.07, s_b), thin_k * smoothstep(0.3, 0.8, COLOR.a)); \
		} \
		COLOR = vec4(mix(COLOR.rgb, s_c.rgb, s_k), mix(COLOR.a, s_c.a * COLOR.a / max(texture(TEXTURE, uv).a, 0.01), s_k)); \
	} \
} else if (snow > 0.0 && COLOR.a > 0.02) { \
	float s_y = texel.y * cap_px; float s_run = 0.0; float s_on = 1.0; float s_d = 0.0; float s_step = 1.1; float s_l = log2(max(cap_px, 1.0)); \
	for (int s_i = 0; s_i < 8; s_i++) { \
		s_d += s_step; \
		float s_v = uv.y - s_y * s_d; \
		s_on *= s_v < 0.0 ? 0.0 : smoothstep(0.12, 0.62, textureLod(TEXTURE, vec2(uv.x, s_v), clamp(float(s_i) * 0.55 - 1.0 + s_l, 0.0, 5.0)).a); \
		s_run += s_step * s_on; \
		s_step *= 1.62; \
	} \
	COLOR.rgb = mix(COLOR.rgb, snow_mix(COLOR.rgb, s_run, snow_lum(vec4(COLOR.rgb * COLOR.a, COLOR.a)), snow_lum(textureLod(TEXTURE, uv, 1.9 + s_l)), \
		snow_lum(textureLod(TEXTURE, uv - vec2(0.0, s_y * 9.0), 2.2 + s_l)), snow_lum(textureLod(TEXTURE, uv, 4.6 + s_l)), textureLod(TEXTURE, uv, 1.4 + s_l).a, \
		top_k > 0.0 ? flat_k * texture(top_tex, uv).r : flat_k, world), smoothstep(0.50, 0.85, texture(TEXTURE, uv).a));					/* (not on the shadow it throws) */ \
}
