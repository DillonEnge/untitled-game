shader_type spatial;
// Something flat that lies on the hills: a crater.
render_mode specular_disabled, skip_vertex_transform;
#include "res://battlefield/hills.gdshaderinc"
#include "res://battlefield/noise.gdshaderinc"
varying vec3 place;
uniform vec3 color : source_color = vec3(0.2);

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += hill_at(at.xz) + 0.02;
	place = at;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * NORMAL, 0.0)).xyz);
}

void fragment() {
	// Thrown clods of earth.
	vec4 broad = grain(place * 2.3);
	vec4 fine = grain(place * 9.0);
	ALBEDO = color * (0.45 + 0.7 * broad.x + 0.4 * fine.x);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(0.35 * broad.yzw + 0.3 * fine.yzw, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
