shader_type spatial;
// A mark on the ground: a ring for an order, an aim or a landing. It follows the hills, and shows under the clouds.
render_mode unshaded, skip_vertex_transform, shadows_disabled;
#include "res://battlefield/hills.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y += hill_at(at.xz);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
