shader_type canvas_item;
// Ground. One 8 m tile per floor type repeats over the map (UV = tile / 8); see DB.floor_mat() and tools/art_ph_floors.py.
//  * natural ground (mix_on 1): a second, shifted copy is woven in along the heights of the ground, so the tile does not
//    show as a pattern; built ground (setts, tiles, boards) keeps its grid.
//  * large soft changes in brightness and warmth over tens of metres.
//  * where one ground lies over another (vertex alpha: a smooth field that crosses one half where the two meet, see
//    scripts/world/ground.gd) the edge is pushed about by noise, up to most of a tile, and follows the height of the
//    upper ground: grass reaches in tufts, gravel in single stones. Along its edge the upper ground is a little darker.
//  * tone: MapView draws the grounds of one map towards each other in colour (DB.floor_tone).

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D hmap : repeat_enable, filter_linear_mipmap;
uniform float mix_on = 1.0;
uniform float edge_soft = 0.14;
uniform float edge_k = 1.0;
uniform vec3 tone = vec3(1.0);

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec3 far = texture(noise_tex, UV * 0.137).rgb;                         // one noise tile every 58 m
	vec3 mid = texture(noise_tex, UV * 0.731 + vec2(0.31, 0.57)).rgb;      // every 11 m
	vec3 c = texture(TEXTURE, UV).rgb;
	float h = texture(hmap, UV).r;
	if (mix_on > 0.5) {
		vec2 uv2 = UV * 0.911 + vec2(0.413, 0.271);                        // shifted, not turned: the light is baked into the tile
		vec3 c2 = texture(TEXTURE, uv2).rgb;
		float h2 = texture(hmap, uv2).r;
		float m = smoothstep(-0.10, 0.10, (far.r * 0.55 + mid.g * 0.45 - 0.5) * 2.2 + (h2 - h) * 0.55);
		c = mix(c, c2, m);
		h = mix(h, h2, m);
	}
	float macro = far.g * 0.62 + mid.b * 0.38;
	c *= 0.87 + 0.26 * macro;
	float warm = far.b - 0.5;
	c *= vec3(1.0 + 0.05 * warm, 1.0, 1.0 - 0.07 * warm);
	c *= tone;
	float e = vcol.a * 1.6 - 0.3;
	float n = texture(noise_tex, UV * 2.9).r * 0.55 + mid.r * 0.45;
	float ee = e + clamp((n - 0.5) * 2.2 * edge_k, -0.5, 0.5) + (h - 0.5) * 0.24;
	float a = smoothstep(0.5 - edge_soft, 0.5 + edge_soft, ee);
	float rim = (1.0 - smoothstep(0.5, 0.95, ee)) * (1.0 - smoothstep(0.9, 1.0, vcol.a));
	c *= 1.0 - 0.14 * rim;
	COLOR = vec4(c * vcol.rgb, a);
}
