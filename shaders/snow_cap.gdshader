shader_type canvas_item;
// Things that stand in the snow: see snow_cap.gdshaderinc.
#include "snow_cap.gdshaderinc"

varying vec2 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() { COLOR.rgb = snow_cap(COLOR.rgb, COLOR.a, SNOW_UP(UV, TEXTURE_PIXEL_SIZE), wpos); }
