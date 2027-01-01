shader_type canvas_item;
// The sea over the tidal flats (scripts/world/ext/tide.gd). One sheet lies over the whole shore; the bed is a picture of heights in
// metres, and there is water wherever it lies below `level`. What the sea has just left is wet and dark for a while.
#include "water.gdshaderinc"

uniform sampler2D bed_tex : filter_linear, repeat_disable;
uniform vec2 size = vec2(100.0);							// of the map, in tiles
uniform float level = 0.0;
uniform float top = 2.0;									// how high it comes: everything below it is wet sand
uniform float surf = 0.0;									// open sea: rows of breakers run up the beach (0 = sheltered flats, 1 = an ordinary day, 1.7 = a storm)

uniform bool own = false;								// seen from somewhere else (ext/rig.gd): the sheet has a place and a turn of its own

varying vec2 wpos;
varying vec2 slope;
varying float wetness;

void vertex() { wpos = own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

void fragment() {
	vec2 p = vec2(wpos.y / 48.0 + wpos.x / 96.0, wpos.y / 48.0 - wpos.x / 96.0);			// metres on the ground
	vec4 bt = textureLod(bed_tex, p / size, 0.0);
	float bed = bt.r;
	float smooth_bed = bed;
	float n = texture(noise_tex, p * 0.115).r * 0.6 + texture(noise_tex, p * 0.36 + 0.4).g * 0.4;
	// ripples the last tide has left in the sand: crests that bend and fork, in some places and not in others
	float bend = texture(noise_tex, p * 0.045).b * 9.0 + texture(noise_tex, p * 0.17 + 0.3).r * 4.5;
	float crest = 0.5 + 0.5 * sin((p.x * 0.30 + p.y) * 8.2 + bend * 2.4);
	float where_ = smoothstep(0.42, 0.60, texture(noise_tex, p * 0.027 + 0.6).g);
	float rib = mix(0.5, crest, 0.35 + 0.65 * where_);
	bed += (n - 0.5) * 0.30 + (rib - 0.5) * 0.055;
	float lap = 0.016 * sin(TIME * 0.8 + texture(noise_tex, p * 0.07).b * 22.0) + 0.010 * sin(TIME * 0.37 + p.x * 0.20);
	float swing = texture(noise_tex, p * 0.021 + 0.2).b * 15.0;
	lap += surf * (0.030 * sin(TIME * 0.62 + swing) + 0.012 * sin(TIME * 0.97 + swing * 1.7));				// runs up, and draws back
	float d = level + lap - bed;
	if (bed > top + 0.5) discard;
	float cover = smoothstep(-0.012, 0.030, d);
	float wet = smoothstep(-0.85, -0.02, d) * smoothstep(top + 0.15, top - 0.25, bed);
	float depth = clamp(d / 1.7, 0.0, 1.0);
	vec2 lean;
	vec4 w = water(p, depth, cover, TIME, lean);
	w.a *= mix(smoothstep(0.0, 0.16, d + 0.02), 1.0, 0.25);												// a film at first
	// two thin lines of foam: where it runs up, and the one before
	float f = smoothstep(0.40, 0.66, texture(noise_tex, p * 0.55 + vec2(TIME * 0.010, 0.0)).g);
	float foam = (1.0 - smoothstep(0.0, 0.030, abs(d - 0.022))) * f + 0.5 * (1.0 - smoothstep(0.0, 0.020, abs(d - 0.110 - 0.02 * sin(TIME * 0.5)))) * f;
	w.rgb = mix(w.rgb, sky * 1.05, 0.55 * foam * cover);
	if (surf > 0.0 && cover > 0.0) {
		// breakers: lines along the shore (g = metres from the land) that wander in, white in front, a torn veil behind, and none in deep water
		float sd = level - smooth_bed;
		float ph = (bt.g + (texture(noise_tex, p * 0.014 + 0.7).g - 0.5) * 5.0 + (n - 0.5) * 0.8) / 8.5 + TIME * 0.085;
		float u = fract(ph);
		float id = floor(ph) * 0.37;
		float tear = texture(noise_tex, p * 0.24 + vec2(id, TIME * 0.012)).g * 0.6 + texture(noise_tex, p * 0.71 + vec2(0.0, id)).r * 0.4;
		float here = smoothstep(0.36, 0.60, texture(noise_tex, p * 0.017 + vec2(id, id * 1.7)).g + 0.14 * surf);			// not along the whole beach at once
		float lip = smoothstep(0.0, 0.035, u) * (1.0 - smoothstep(0.05, 0.16, u));
		float veil = smoothstep(0.05, 0.10, u) * (1.0 - smoothstep(0.12, 0.72, u));
		float reach = smoothstep(0.0, 0.10, sd) * (1.0 - smoothstep(0.45 + 0.25 * surf, 0.85 + 0.45 * surf, sd));
		float white = (lip * smoothstep(0.30, 0.50, tear) * 0.95 + veil * smoothstep(0.50, 0.68, tear) * 0.60) * here * reach;
		float edge = (1.0 - smoothstep(0.0, 0.055, d)) * smoothstep(0.44, 0.60, tear) * 0.75;								// what it leaves at the edge
		white = clamp(max(white, edge) * min(surf, 1.3), 0.0, 0.92);
		w.rgb = mix(w.rgb, sky * 1.45 + 0.05, white);
		w.a = max(w.a, white * cover);
		lean *= 1.0 - white;
	}
	slope = lean;
	float dark = wet * (0.27 + 0.13 * (1.0 - rib) + 0.10 * (n - 0.5));
	// pools that stand in the ripples, they mirror a little
	float pool = smoothstep(0.34, 0.12, rib + (n - 0.5) * 0.9) * smoothstep(-0.42, -0.04, d) * (1.0 - cover);
	pool = max(pool, smoothstep(0.43, 0.37, texture(noise_tex, p * 0.052 + 0.15).r * 0.75 + n * 0.25) * smoothstep(-1.1, -0.25, d) * (1.0 - cover));		// and in the hollows
	float a = w.a + dark * (1.0 - w.a);
	vec3 ground = mix(vec3(0.0), sky * 0.42, pool * 0.55);
	COLOR = vec4(mix(ground, w.rgb, w.a / max(a, 0.001)), a);
	wetness = max(w.a, pool * 0.4);
}

void light() {
	LIGHT = vec4(glitter(COLOR.rgb, LIGHT_COLOR.rgb * LIGHT_ENERGY, slope, wetness), LIGHT_COLOR.a);
}
