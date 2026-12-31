shader_type canvas_item;
// Things that stand in the snow: see snow_cap.gdshaderinc.
#include "snow_cap.gdshaderinc"

varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() { SNOW_ON(UV, TEXTURE_PIXEL_SIZE, wpos) }
