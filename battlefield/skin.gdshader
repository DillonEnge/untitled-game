shader_type spatial;
// The players and their cables. The haze over the battlefield does not reach them.
render_mode shadows_disabled, fog_disabled;
#define GROWS
// How the player leans, which takes the plug at the chest along, and how much of the cable has grown out of the heart.
uniform mat4 lean = mat4(1.0);
uniform float grown = 1.0;
varying float along;
#include "res://battlefield/flesh.gdshaderinc"

// How far the end of a cable at its heart has moved. The rest of it follows less and less.
uniform vec3 pull = vec3(0.0);
const vec3 END = vec3(-153.2, 25.0, -4.3);

void vertex() {
	along = VERTEX.z < 144.0 ? 0.5 * VERTEX.z / 144.0 : 0.5 + 0.5 * clamp((VERTEX.x + 157.0) / 139.0, 0.0, 1.0);
	VERTEX = mix(VERTEX, (lean * vec4(VERTEX, 1.0)).xyz, smoothstep(-90.0, -24.0, VERTEX.x));
	if (pull != vec3(0.0)) {
		VERTEX += pull * (1.0 - smoothstep(3.0, 26.0, distance(VERTEX, END)));
	}
}
