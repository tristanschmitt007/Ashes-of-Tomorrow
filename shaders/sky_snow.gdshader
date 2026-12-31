shader_type canvas_item;
// Snow that lies (scripts/world/ext/sky.gd): one sheet over the whole map. It comes in patches that grow together, stays
// thinner on paved ground and leaves the ground under roofs and water alone. mask: see sky_wet.gdshader.
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 org;
uniform vec2 size = vec2(1.0);
uniform float snow = 0.0;						// 0 none .. 1 all white
uniform vec3 lit : source_color = vec3(0.88, 0.90, 0.93);
uniform vec3 dim : source_color = vec3(0.64, 0.69, 0.77);

float drifts(vec2 q) { return texture(noise_tex, q * 0.043).r * 0.6 + texture(noise_tex, q * 0.14 + 0.4).g * 0.4; }

void fragment() {
	vec2 p = UV * 8.0;
	vec4 m = texture(mask, (p - org) / size);
	float open = smoothstep(0.42, 0.62, m.r);
	if (open <= 0.0 || snow <= 0.0) discard;
	float h = drifts(p);
	float grain = texture(noise_tex, p * 0.9).b;
	float n = h * 0.74 + texture(noise_tex, p * 0.41 + 0.2).b * 0.17 + grain * 0.09;
	float line = mix(0.74, 0.16, snow) + 0.10 * m.b * (1.0 - snow * 0.5);
	float cover = smoothstep(-0.03, 0.05, n - line);
	float thick = smoothstep(0.0, 0.22, n - line);
	float s = (drifts(p + vec2(0.6, 0.6)) - drifts(p - vec2(0.6, 0.6))) * 1.9;								// falls away towards us: in the shade
	float shade = clamp(0.60 + s + (grain - 0.5) * 0.22, 0.0, 1.0);
	vec3 c = mix(dim, lit, shade);
	float spark = step(0.985, fract(sin(dot(floor(p * 26.0), vec2(12.9898, 78.233))) * 43758.5453)) * smoothstep(0.5, 0.9, shade);
	c += spark * 0.14;
	COLOR = vec4(c, open * cover * mix(0.55, 0.96, thick));
}
