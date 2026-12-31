shader_type canvas_item;
// A white animal: the picture of its brown relative without the colour and much lighter, the shading of the coat stays (actor.gd, "pale" in data/actors).
uniform float pale : hint_range(0.0, 1.0) = 0.9;

varying vec4 own;

void vertex() { own = COLOR; }

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float l = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	vec3 white = vec3(0.95, 0.965, 1.0) * clamp(pow(l, 0.46) * 1.06, 0.0, 0.94);
	COLOR = vec4(mix(t.rgb, white, pale), t.a) * own;
}
