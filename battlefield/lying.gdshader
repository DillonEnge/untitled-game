shader_type spatial;
// Something flat that lies on the hills: a crater.
render_mode specular_disabled, skip_vertex_transform;
#include "res://battlefield/hills.gdshaderinc"
uniform vec3 color : source_color = vec3(0.2);

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += hill_at(at.xz) + 0.02;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 1.0;
}
