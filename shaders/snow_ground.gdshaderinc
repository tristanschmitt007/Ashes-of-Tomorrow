// Where snow lies on the ground and how it looks: shared by the sheet over the map (sky_snow.gdshader), the ice of the lakes
// (water.gdshaderinc) and the grass that stands in it (flora_sway.gdshader), so that they all agree. p: tiles; nt: DB.floor_noise().

float snow_drifts(sampler2D nt, vec2 q) { return textureLod(nt, q * 0.043, 0.0).r * 0.6 + textureLod(nt, q * 0.14 + 0.4, 0.0).g * 0.4; }

// Above 0 snow lies there; the higher, the thicker. snow 0..1; swept 0..1: less stays on paved ground and on ice.
float snow_depth(sampler2D nt, vec2 p, float snow, float swept) {
	float n = snow_drifts(nt, p) * 0.74 + textureLod(nt, p * 0.41 + 0.2, 0.0).b * 0.17 + textureLod(nt, p * 0.9, 0.0).b * 0.09;
	return n - (mix(0.74, 0.16, snow) + 0.10 * swept * (1.0 - snow * 0.5));
}

vec3 snow_look(sampler2D nt, vec2 p, vec3 lit, vec3 dim) {
	float s = (snow_drifts(nt, p + vec2(0.6, 0.6)) - snow_drifts(nt, p - vec2(0.6, 0.6))) * 1.9;				// falls away towards us: in the shade
	float shade = clamp(0.60 + s + (textureLod(nt, p * 0.9, 0.0).b - 0.5) * 0.22, 0.0, 1.0);
	float spark = step(0.985, fract(sin(dot(floor(p * 26.0), vec2(12.9898, 78.233))) * 43758.5453)) * smoothstep(0.5, 0.9, shade);
	return mix(dim, lit, shade) + spark * 0.14;
}
