shader_type canvas_item;
render_mode unshaded, blend_add;
// The light of panes (scripts/world/ext/lit.gd) in another colour than it was painted in.
uniform vec4 tint : source_color = vec4(1.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(tint.rgb * max(c.r, max(c.g, c.b)), c.a) * COLOR.a;
}
