shader_type spatial;
// The walls and floor of a dug trench. What stands in the opening of another trench is left out, so trenches that meet or cross make one.
render_mode specular_disabled;

#include "res://battlefield/hills.gdshaderinc"
uniform vec3 color : source_color = vec3(0.4);
// The middle of each dug trench and which way it runs, as in ground.gdshader.
uniform vec4 pits[64];
uniform int pit_count = 0;
varying vec3 at;
varying flat vec2 own;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	own = MODEL_MATRIX[3].xz;
	// at.y stays the height over the ground.
	VERTEX.y += hill_at(at.xz);
}

void fragment() {
	for (int i = 0; i < pit_count; i++) {
		vec4 pit = pits[i];
		vec2 off = at.xz - pit.xy;
		if (dot(off, off) > 36.0 || distance(pit.xy, own) < 0.1) {
			continue;
		}
		// Rules.floor_y, less the planks along the sides and on the floor.
		vec2 side = abs(vec2(dot(off, pit.zw), off.y * pit.z - off.x * pit.w));
		vec2 deep = (vec2(5.0, 1.0) - side) / vec2(0.9, 0.45);
		float low = min(deep.x, deep.y);
		if (low > 0.0 && at.y > 0.06 - 0.8 * min(low, 1.0)) {
			discard;
		}
	}
	ALBEDO = color;
	ROUGHNESS = 0.9;
}
