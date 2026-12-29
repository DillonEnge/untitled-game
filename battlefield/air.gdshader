shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_premul_alpha, fog_disabled;

// Draws Air's grid as clouds and fog. Red is cloud and green is fog, both halved. Blue is how hard it rains.
// The numbers and heights match thickness() in air.gd. Noise only shapes air too thin to hide anything.
uniform sampler2D air_old : filter_linear, repeat_disable;
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform float blend = 1.0;
uniform sampler3D puff : filter_linear, repeat_enable;
// Which cells rain can fall through. AirView marks them with room to spare.
uniform sampler2D busy : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Where the light comes from.
uniform vec3 lamp = vec3(0.0, 360.0, 0.0);
uniform float day = 1.0;
// Where lightning lights the cloud from inside, and how hard in w.
uniform vec4 strike = vec4(0.0);
uniform int steps = 24;
// Where the lowest air worth drawing starts: the ground with fog about, or the cloud base without.
uniform float low = 0.0;
// False when there is no fog on the whole table.
uniform bool misty = true;
const vec3 SIZE = vec3(270.0, 60.0, 144.0);
// Where clouds begin, and where fog ends. Between them there is only rain.
const float CLOUD_LOW = 38.0;
const float FOG_TOP = 16.0;
const float CLOUD_THICK = 0.24;
const float FOG_THICK = 0.2;
varying vec3 world;
#include "res://battlefield/wind.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// The thickness here in x, and how dark the cloud is in y.
vec2 look(vec3 p) {
	// Each way out of empty air comes before the next cost. None of them changes the picture.
	if (p.y <= CLOUD_LOW && (!misty || p.y >= FOG_TOP)) {
		return vec2(0.0);
	}
	vec2 uv = p.xz / (SIZE.xz * 2.0) + 0.5;
	vec2 a = mix(texture(air_old, uv).rg, texture(air_new, uv).rg, blend) * 2.0;
	float c = max(0.0, a.r - 0.15);
	// No puff lifts the top of a cloud by more than 3.9 m.
	if (p.y < 17.0 ? a.g <= 0.0 : c <= 0.0 || p.y >= CLOUD_LOW + 13.9 + 10.0 * min(1.0, c)) {
		return vec2(0.0);
	}
	// The puffs only billow. The wind in Air moves the cloud itself.
	vec3 at = p + vec3(0.0, TIME * 0.8, 0.0);
	float n = 0.62 * texture(puff, at * 0.012).r + 0.38 * texture(puff, at * 0.041).r;
	if (p.y < 17.0) {
		float wisp = mix(0.35 + 1.3 * smoothstep(0.35, 0.65, n), 1.0, smoothstep(0.3, 0.7, a.g));
		return vec2(FOG_THICK * a.g * (1.0 - smoothstep(8.0, FOG_TOP, p.y)) * wisp, 0.0);
	}
	float top = CLOUD_LOW + 6.0 + 10.0 * min(1.0, c) + 7.0 * (n - 0.45);
	float ragged = mix(1.6 * smoothstep(0.42, 0.6, n), 1.0, smoothstep(0.15, 0.5, c));
	float body = smoothstep(CLOUD_LOW, CLOUD_LOW + 3.0, p.y) * (1.0 - smoothstep(top, top + 4.0, p.y));
	return vec2(CLOUD_THICK * c * body * ragged, smoothstep(0.6, 1.1, c));
}

// The curtain of rain under a cloud, leaning with the wind. It dims what is behind it but never hides it, so it has no part in sight.
float curtain(vec3 p) {
	if (p.y > BASE || texture(busy, p.xz / (SIZE.xz * 2.0) + 0.5).r < 0.5) {
		return 0.0;
	}
	vec2 lean = wind_at(p.xz) * LEAN;
	vec2 from = p.xz - lean * (BASE - p.y);
	float pour = texture(air_new, from / (SIZE.xz * 2.0) + 0.5).b;
	if (pour < 0.02) {
		return 0.0;
	}
	// Bands that fall: narrow across, long down.
	float band = texture(puff, vec3(from.x * 0.045, p.y * 0.012 + TIME * 0.35, from.y * 0.045)).r;
	return pour * pour * (0.25 + 1.6 * smoothstep(0.38, 0.62, band));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(world - eye);
	vec3 lo = (vec3(-SIZE.x, low, -SIZE.z) - eye) / dir;
	vec3 hi = (SIZE - eye) / dir;
	vec3 a = min(lo, hi);
	vec3 b = max(lo, hi);
	float start = max(0.0, max(a.x, max(a.y, a.z)));
	float end = min(b.x, min(b.y, b.z));
	vec4 solid = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depth_tex, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	end = min(end, length(solid.xyz / solid.w));
	float span = max(0.0, end - start);
	float shift = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	// Long flat views take short steps near the eye and long ones far off.
	float bend = 1.0 + smoothstep(60.0, 200.0, span);
	// The part of the way between cloud and fog takes few steps, so those two keep theirs. enter and leave are where it lies.
	vec2 gap = (vec2(CLOUD_LOW, FOG_TOP) - eye.y) / dir.y - start;
	float enter = clamp(min(gap.x, gap.y), 0.0, span);
	float leave = clamp(max(gap.x, gap.y), 0.0, span);
	float saved = (leave - enter) * 0.7;
	float walk = span - saved;
	// Night, then a low lamp, then full day.
	float low_lamp = smoothstep(0.0, 0.35, day);
	float full = smoothstep(0.35, 1.0, day);
	vec3 bright = mix(mix(vec3(0.22, 0.27, 0.42), vec3(0.98, 0.62, 0.38), low_lamp), vec3(1.0, 0.97, 0.91), full);
	vec3 dark = mix(mix(vec3(0.10, 0.12, 0.21), vec3(0.38, 0.29, 0.34), low_lamp), vec3(0.50, 0.53, 0.59), full);
	float left = 1.0;
	float from = 0.0;
	vec3 col = vec3(0.0);
	float rain = 0.0;
	for (int i = 0; i < steps && left > 0.03 && span > 0.0; i++) {
		float to = walk * pow((float(i) + 1.0) / float(steps), bend);
		to += to > enter ? min((to - enter) / 0.3 * 0.7, saved) : 0.0;
		vec3 p = eye + dir * (start + mix(from, to, shift));
		vec2 air = look(p);
		rain += curtain(p) * (to - from) * left;
		if (air.x > 0.0005) {
			float lit = exp(-look(p + normalize(lamp - p) * 5.0).x * 7.0) * (1.0 - 0.75 * air.y);
			float part = 1.0 - exp(-air.x * (to - from));
			// The heavier the cloud, the darker. A storm shows from far off.
			vec3 shine = mix(dark, bright, lit) * mix(1.0, 0.32, air.y * smoothstep(18.0, 23.0, 61.0 - p.y));
			if (strike.w > 0.0) {
				vec3 off = p - strike.xyz;
				shine += vec3(0.8, 0.87, 1.0) * strike.w * exp(-dot(off, off) / 1200.0);
			}
			col += left * part * shine;
			left *= 1.0 - part;
		}
		from = to;
	}
	// Air that hides nothing is drawn thinner than it is, and air that hides is drawn solid. Sight ends at a loss of 2.
	float lost = -log(max(left, 0.001));
	float solidity = 1.0 - exp(-lost * lost / 1.6);
	float veil = 0.55 * (1.0 - exp(-rain * 0.03));
	vec3 wet = mix(dark, bright, 0.35) + vec3(0.5, 0.55, 0.65) * strike.w * 0.25 * exp(-dot(world.xz - strike.xz, world.xz - strike.xz) / 20000.0);
	ALBEDO = col * solidity / max(1.0 - left, 0.001) + wet * veil * (1.0 - solidity);
	ALPHA = solidity + veil * (1.0 - solidity);
}
