// Snow on things (scripts/world/ext/sky.gd, _dress): it lies wherever the picture ends a little higher up, so on every
// upper edge, and on a roof (flat_k) over the whole of it in patches.
uniform float snow = 0.0;						// how much snow lies, 0..1
uniform float flat_k = 0.0;						// 1: a roof
uniform float twig_k = 0.0;						// 1: a tree or bush, white on every twig that catches the light
uniform float cap_px = 2.0;						// texture px per logical px

// How much of the picture there is a little higher up: 1 everywhere, 0 under an upper edge. (A macro: TEXTURE cannot be
// handed to a function.)
#define SNOW_UP(uv, texel) (snow <= 0.0 ? 1.0 : min(min(texture(TEXTURE, uv - vec2(0.0, texel.y * 0.7 * cap_px)).a, texture(TEXTURE, uv - vec2(0.0, texel.y * 2.5 * cap_px)).a + 0.08), \
	min(texture(TEXTURE, uv - vec2(0.0, texel.y * 5.5 * cap_px)).a + 0.14, texture(TEXTURE, uv - vec2(0.0, texel.y * 9.5 * cap_px)).a + 0.24)))

vec3 snow_cap(vec3 c, float alpha, float up, vec2 world) {
	if (snow <= 0.0 || alpha < 0.05) return c;
	float n = fract(sin(dot(floor(world * 0.9), vec2(12.9898, 78.233))) * 43758.5453);
	float wave = 0.5 + 0.25 * sin(world.x * 0.071 + sin(world.y * 0.093) * 1.7) + 0.25 * sin(world.y * 0.113 - world.x * 0.037 + 1.3);
	float k = (1.0 - clamp(up, 0.0, 1.0)) * smoothstep(0.0, 0.45, snow);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	k = max(k, flat_k * smoothstep(1.0 - snow * 1.15, 1.25 - snow * 1.15, wave + (n - 0.5) * 0.18));
	k = max(k, twig_k * snow * 0.80 * smoothstep(0.10, 0.36, lum + (wave - 0.5) * 0.10));
	return mix(c, vec3(0.76, 0.80, 0.86) * (0.70 + 0.62 * lum + 0.08 * n), k * 0.88);
}
