shader_type canvas_item;
// Stains on the ground (scripts/world/ext/blood.gd, tools/art_blood.py). One quad of a MultiMesh per stain.
// COLOR = colour of the kind and how much of it is left; INSTANCE_CUSTOM = cell of the atlas, how far it has grown 0..1, how wet it is 0..1, how much snow lies under it 0..1.
uniform vec2 grid = vec2(8.0, 4.0);
uniform float thick_k = 0.36;            // what is left of the colour where it lies thick
uniform float shine = 0.55;
uniform float glow = 0.0;                // how much of it shines by itself ...
uniform float dark = 1.0;                // ... when the map is as dark as this
uniform vec3 dry_col : source_color = vec3(0.2, 0.1, 0.06);
uniform vec3 snow_col : source_color = vec3(0.75, 0.08, 0.06);
varying flat vec4 cu;
varying flat vec4 co;
varying flat vec2 ax;                    // where the axes of the picture point on the screen
varying flat vec2 ay;

void vertex() {
	cu = INSTANCE_CUSTOM;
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
	vec3 thin = mix(dry_col, co.rgb, 0.25 + 0.75 * wet);
	vec3 col = mix(thin, thin * thick_k, h * (0.55 + 0.45 * wet));
	vec2 n = (t.g * 2.0 - 1.0) * ax + (t.b * 2.0 - 1.0) * ay;
	float s = clamp(-n.x * 0.35 - n.y * 0.75, 0.0, 1.0);
	col += (vec3(0.80, 0.84, 0.88) * pow(s, 3.0) * 0.55 + vec3(0.030, 0.034, 0.040) * h) * wet * shine;
	float alpha = a * mix(0.62, 0.96, h);
	// on snow it soaks in: brighter, with a stained rim round it
	float soak = smoothstep(max(cut - 0.34, 0.012), cut + 0.02, t.a) * (1.0 - a);
	col = mix(col, mix(snow_col, snow_col * 0.42, h), cu.w * 0.85);
	alpha = max(alpha, soak * 0.42 * cu.w);
	COLOR = vec4(col * mix(1.0, 1.0 / max(dark, 0.08), glow), alpha * co.a);
}
