shader_type canvas_item;
// Drops in the air (scripts/world/ext/blood.gd): one quad of a MultiMesh per drop, head at the right end, the tail runs out thin.
varying flat vec2 px;                    // length and width of the quad on the screen, for soft edges

void vertex() {
	px = vec2(length(MODEL_MATRIX[0].xy), length(MODEL_MATRIX[1].xy));
}

void fragment() {
	float l = UV.x;
	float half_w = 0.5 * mix(0.22, 1.0, smoothstep(0.0, 0.9, l));
	float r = 0.5 * px.y / max(px.x, 0.001);                    // the round head
	float head = max(0.0, l - (1.0 - r)) / max(r, 0.001);
	half_w *= sqrt(max(0.0, 1.0 - head * head));
	float d = half_w - abs(UV.y - 0.5);
	float w = max(fwidth(UV.y), 0.001);
	COLOR.rgb *= mix(1.15, 0.55, smoothstep(0.35, 1.0, l) * smoothstep(0.0, half_w + 0.001, d));      // thin where it is drawn out, dark where it is thick
	COLOR.a *= clamp(d / w + 0.5, 0.0, 1.0) * mix(0.35, 1.0, smoothstep(0.0, 0.6, l));
}
