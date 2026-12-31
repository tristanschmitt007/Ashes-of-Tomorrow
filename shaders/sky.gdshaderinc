// What the weather shaders share (scripts/world/ext/sky.gd): where a pixel of the screen lies in the world, and whether it
// belongs to the room the player stands in. World: logical px, one tile = 96 x 48, a wall is about 3.4 tiles high on screen.

uniform vec2 cam;								// world position in the middle of the screen
uniform vec2 view = vec2(1600.0, 900.0);		// size of the screen, logical px
uniform float zoom = 1.0;
uniform vec4 room = vec4(0.0);					// x0, y0, x1, y1 in tiles: the open room (none: x1 <= x0)
uniform float room_k = 0.0;						// 0..1: how far the roof is off
uniform float lum = 1.0;						// how light it is outside

vec2 sky_world(vec2 uv) { return cam + (uv - 0.5) * view / zoom; }

float sky_inside(vec2 world) {
	if (room_k <= 0.0 || room.z <= room.x) return 0.0;
	vec2 t = vec2(world.x / 96.0 + world.y / 48.0, world.y / 48.0 - world.x / 96.0);
	float lo = max(max(room.x - t.x, room.y - t.y), 0.0);
	float hi = min(min(room.z - t.x, room.w - t.y), 3.4);
	return smoothstep(-0.12, 0.12, hi - lo) * room_k;
}
