shader_type spatial;
// The players and their cables. The haze over the battlefield does not reach them.
render_mode shadows_disabled, fog_disabled;
#define GROWS
#define FACE
#include "res://battlefield/noise.gdshaderinc"
// 1 for the models in assets/human, whose paint is baked into its vertices.
uniform float face = 0.0;
varying vec3 spot;

// The color of the skin here, and in w how much it shines.
vec4 tone(vec3 base, vec3 p, vec3 baked) {
	if (face > 0.5) {
		return vec4(baked * vec3(1.04, 0.97, 0.9) * (0.97 + 0.06 * grain(p * 0.9).x), 0.4);
	}
	return vec4(base * (0.96 + 0.08 * grain(p * 0.12).x), 0.4);
}
// How the player leans, which takes the plug at the chest along, and how much of the cable has grown out of the heart.
uniform mat4 lean = mat4(1.0);
uniform float grown = 1.0;
varying float along;
#include "res://battlefield/flesh.gdshaderinc"

// How far the end of a cable at its heart has moved. The rest of it follows less and less.
uniform vec3 pull = vec3(0.0);
const vec3 END = vec3(-153.2, 25.0, -4.3);

void vertex() {
	// The hands have a map of their skin, so that its grain goes along with them.
	spot = face > 0.5 && UV != vec2(0.0) ? vec3(UV * 400.0, 0.0) : VERTEX;
	along = VERTEX.z < 144.0 ? 0.5 * VERTEX.z / 144.0 : 0.5 + 0.5 * clamp((VERTEX.x + 157.0) / 139.0, 0.0, 1.0);
	VERTEX = mix(VERTEX, (lean * vec4(VERTEX, 1.0)).xyz, smoothstep(-90.0, -24.0, VERTEX.x));
	if (pull != vec3(0.0)) {
		VERTEX += pull * (1.0 - smoothstep(3.0, 26.0, distance(VERTEX, END)));
	}
}
