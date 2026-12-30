shader_type spatial;
// The players and their cables. The haze over the battlefield does not reach them.
render_mode shadows_disabled, fog_disabled;
#include "res://battlefield/flesh.gdshaderinc"

// How far the end of a cable at its heart has moved. The rest of it follows less and less.
uniform vec3 pull = vec3(0.0);
const vec3 END = vec3(-153.2, 25.0, -4.3);

void vertex() {
	if (pull != vec3(0.0)) {
		VERTEX += pull * (1.0 - smoothstep(3.0, 26.0, distance(VERTEX, END)));
	}
}
