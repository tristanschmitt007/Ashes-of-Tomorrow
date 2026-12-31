shader_type canvas_item;
render_mode blend_add, unshaded;
// Sparks in the air (scripts/world/ext/blood.gd): the same quad as a drop. A thin bright streak that fades towards its tail.
void fragment() {
	float d = 0.5 * smoothstep(0.0, 0.8, UV.x) * sqrt(max(0.0, 1.0 - pow(max(0.0, UV.x - 0.8) / 0.2, 2.0))) - abs(UV.y - 0.5);
	float core = clamp(d / max(fwidth(UV.y), 0.001) + 0.5, 0.0, 1.0);
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.95, 0.8), smoothstep(0.7, 1.0, UV.x) * 0.6);
	COLOR.a *= core * mix(0.08, 1.0, UV.x * UV.x);
}
