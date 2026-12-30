shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Rings where drops land round a camera on foot. Each one picks a new place every time it is over.
#include "res://battlefield/wind.gdshaderinc"
#include "res://battlefield/hills.gdshaderinc"
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform float day = 1.0;
uniform float flash = 0.0;
uniform float around = 24.0;
const float LAST = 0.28;
varying float age;

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float beat = TIME / LAST + chance(id);
	age = fract(beat);
	float turn = mod(floor(beat), 97.0);
	vec2 land = vec2(chance(id + turn * 1.7), chance(id + 0.37 + turn * 2.3)) * around;
	land = CAMERA_POSITION_WORLD.xz + mod(land - CAMERA_POSITION_WORLD.xz, around) - around * 0.5;
	float pour = texture(air_new, (land - wind_at(land) * LEAN * BASE) / (HALF * 2.0) + 0.5).b;
	bool falls = pour > 0.04 + 0.9 * chance(id + 0.71) && all(lessThan(abs(land), HALF));
	vec3 at = vec3(land.x, 0.05 + hill_at(land), land.y) + vec3(VERTEX.x, 0.0, VERTEX.z) * mix(0.06, 0.34, sqrt(age));
	POSITION = falls && !dry(vec3(land.x, 0.0, land.y)) ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
}

void fragment() {
	float far = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.72, 0.8, 0.9) * mix(0.3, 1.0, day) + flash;
	ALPHA = smoothstep(0.55, 0.8, far) * (1.0 - smoothstep(0.85, 1.0, far)) * (1.0 - age) * 0.6;
}
