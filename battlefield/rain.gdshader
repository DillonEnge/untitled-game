shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Each drop has a fixed place where it lands. It falls there on a slant with the wind, and only if the cloud it comes from
// rains hard enough for it: every drop has its own limit, so light rain is thin and a downpour is dense. It leaves the cloud at
// speed and gravity makes it faster all the way down.
#include "res://battlefield/wind.gdshaderinc"
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform float day = 1.0;
// Lightning on the drops.
uniform float flash = 0.0;
// Not 0: the drops fill a square this wide around the camera, for rain on foot.
uniform float around = 0.0;
const float SPEED = 30.0;
const float GRAVITY = 9.81;
varying float seen;

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float id = float(INSTANCE_ID);
	vec2 land = vec2(chance(id), chance(id + 0.37)) * HALF * 2.0 - HALF;
	if (around > 0.0) {
		land = CAMERA_POSITION_WORLD.xz + mod(land - CAMERA_POSITION_WORLD.xz, around) - around * 0.5;
	}
	vec2 lean = wind_at(land) * LEAN;
	float pour = texture(air_new, (land - lean * BASE) / (HALF * 2.0) + 0.5).b;
	bool falls = pour > 0.04 + 0.9 * chance(id + 0.71) && all(lessThan(abs(land), HALF));
	// The ones round the camera only need to fall the last part.
	float tall = around > 0.0 ? 20.0 : BASE;
	float speed = sqrt(SPEED * SPEED + 2.0 * GRAVITY * (BASE - tall)) * (0.85 + 0.3 * chance(id + 0.13));
	float lasts = (sqrt(speed * speed + 2.0 * GRAVITY * tall) - speed) / GRAVITY;
	float age = mod(TIME + chance(id + 0.59) * lasts, lasts);
	float high = tall - speed * age - 0.5 * GRAVITY * age * age;
	vec3 way = normalize(vec3(lean.x, -1.0, lean.y));
	vec3 at = vec3(land.x - lean.x * high, high, land.y - lean.y * high);
	float far = distance(CAMERA_POSITION_WORLD, at);
	// A drop is far thinner than a pixel from the table, so distance widens it, and it fades to match.
	float wide = max(0.012, far * 0.0011);
	seen = clamp(0.5 * 0.05 / wide, 0.16, 0.5) * smoothstep(1.0, 4.0, far);
	vec3 side = normalize(cross(way, vec3(0.0, 0.0, 1.0)));
	vec3 other = cross(way, side);
	// The model is 0.05 wide and 0.9 long. The faster it falls, the longer its streak.
	vec3 body = (side * VERTEX.x + other * VERTEX.z) * wide / 0.05 - way * VERTEX.y * (speed + GRAVITY * age) * 0.05 * (1.0 + far * 0.004);
	POSITION = falls && !dry(at) ? PROJECTION_MATRIX * VIEW_MATRIX * vec4(at + body, 1.0) : vec4(0.0, 0.0, 9.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.68, 0.76, 0.86) * mix(0.3, 1.0, day) + flash;
	ALPHA = seen;
}
