shader_type canvas_item;
// Thin vapour that lies on the water of a sewer (scripts/world/ext/sewer.gd). The picture is a mask with one pixel per tile:
// where the water is. Lamps and the flashlight light it, so a beam becomes visible above the channel.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.62, 0.68, 0.60, 1.0);
uniform float thick = 0.34;
varying vec2 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);			// metres on the ground
	vec2 q = vec2(p.x - p.y, (p.x + p.y) * 1.7);
	float a = texture(noise_tex, q * 0.035 + vec2(0.0060, -0.0022) * TIME).r;
	float b = texture(noise_tex, q * 0.081 + vec2(-0.0094, -0.0050) * TIME + 0.4).g;
	float veil = smoothstep(0.42, 0.92, a * 0.62 + b * 0.55);
	COLOR = vec4(tint.rgb, texture(TEXTURE, UV).r * veil * thick);
}
