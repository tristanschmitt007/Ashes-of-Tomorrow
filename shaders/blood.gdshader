shader_type canvas_item;
// Stains on the ground (scripts/world/ext/blood.gd, tools/art_blood.py). One quad of a MultiMesh per stain.
// COLOR = colour of the kind and how much of it is left; INSTANCE_CUSTOM = cell of the atlas + 32 * its kind, how far it has grown 0..1, how wet it is 0..1, how much snow lies under it 0..1.
// All kinds share one material, so that a fight never needs a new one (a long frame on the first hit).
uniform vec2 grid = vec2(8.0, 4.0);
uniform vec4 kind_dry[8];                // colour when dry; w: what is left of the colour where it lies thick
uniform vec4 kind_snow[8];               // colour on snow; w: shine
uniform vec4 kind_glow[8];               // x: how much of it shines by itself ...
uniform float dark = 1.0;                // ... when the map is as dark as this
varying flat vec4 cu;
varying flat vec4 co;
varying flat vec4 k_dry;
varying flat vec4 k_snow;
varying flat float k_glow;
varying flat vec2 ax;                    // where the axes of the picture point on the screen
varying flat vec2 ay;

void vertex() {
	cu = INSTANCE_CUSTOM;
	int k = clamp(int(cu.x / 32.0 + 0.001), 0, 7);
	cu.x -= float(k) * 32.0;
	k_dry = kind_dry[k];
	k_snow = kind_snow[k];
	k_glow = kind_glow[k].x;
	co = COLOR;
	ax = normalize(MODEL_MATRIX[0].xy);
	ay = normalize(MODEL_MATRIX[1].xy);
	UV = (UV + vec2(mod(cu.x, grid.x), floor(cu.x / grid.x))) / grid;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float cut = 1.0 - clamp(cu.y, 0.0, 1.0) * 0.92;             // grown to the full: everything above 0.08
	float px = max(fwidth(t.a), 0.004);
	float a = smoothstep(cut - px * 0.5, cut + max(px, 0.05), t.a);
	float h = t.r * smoothstep(cut, cut + 0.30, t.a);           // the rim is thin, also of a pool that still grows
	float wet = cu.z;
	vec3 thin = mix(k_dry.rgb, co.rgb, 0.25 + 0.75 * wet);
	vec3 col = mix(thin, thin * k_dry.a, h * (0.55 + 0.45 * wet));
	vec2 n = (t.g * 2.0 - 1.0) * ax + (t.b * 2.0 - 1.0) * ay;
	float s = clamp(-n.x * 0.35 - n.y * 0.75, 0.0, 1.0);
	col += (vec3(0.80, 0.84, 0.88) * pow(s, 3.0) * 0.55 + vec3(0.030, 0.034, 0.040) * h) * wet * k_snow.a;
	float alpha = a * mix(0.62, 0.96, h);
	// on snow it soaks in: brighter, with a stained rim round it
	float soak = smoothstep(max(cut - 0.34, 0.012), cut + 0.02, t.a) * (1.0 - a);
	col = mix(col, mix(k_snow.rgb, k_snow.rgb * 0.42, h), cu.w * 0.85);
	alpha = max(alpha, soak * 0.42 * cu.w);
	COLOR = vec4(col * mix(1.0, 1.0 / max(dark, 0.08), k_glow), alpha * co.a);
}
