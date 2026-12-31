shader_type canvas_item;
// Snow that lies (scripts/world/ext/sky.gd): one sheet over the whole map. It comes in patches that grow together, stays
// thinner on paved ground and leaves the ground under roofs and water alone. mask: see sky_wet.gdshader.
#include "snow_ground.gdshaderinc"

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 org;
uniform vec2 size = vec2(1.0);
uniform float snow = 0.0;						// 0 none .. 1 all white
uniform vec3 lit : source_color = vec3(0.88, 0.90, 0.93);
uniform vec3 dim : source_color = vec3(0.64, 0.69, 0.77);

void fragment() {
	vec2 p = UV * 8.0;
	vec4 m = texture(mask, (p - org) / size);
	float open = smoothstep(0.42, 0.62, m.r);
	if (open <= 0.0 || snow <= 0.0) discard;
	float d = snow_depth(noise_tex, p, snow, m.b);
	COLOR = vec4(snow_look(noise_tex, p, lit, dim), open * smoothstep(-0.03, 0.05, d) * mix(0.55, 0.96, smoothstep(0.0, 0.22, d)));
}
