shader_type spatial;
// Crude oil running down its bed: slick streaks that drift fastest in the middle, a rainbow film, scum along the banks,
// and the bank's shadow on it. river_view.gd gives each point its way from the middle in UV.x and its way downstream in UV.y, in meters.

#include "res://battlefield/mirror.gdshaderinc"
uniform vec3 lamp = vec3(0.0, 360.0, 0.0);
// Half the width of the oil, and how far it lies under the ground.
uniform float half_width = 3.6;
uniform float depth = 0.8;
const float PERIOD = 5.0;

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float ripple(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), f.x), mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// Long streaks with small waves on them.
float slick(vec2 p) {
	p += vec2(500.0, 500.0);
	p.x += 1.4 * ripple(p * vec2(0.3, 0.16));
	return ripple(p * vec2(1.0, 0.22)) * 0.65 + ripple(p * vec2(2.3, 0.8) + 31.0) * 0.35;
}

// The middle outruns the edges, which would stretch the streaks without end. So two copies take turns, and each starts over unseen.
float flow(vec2 p, float speed) {
	float turn = fract(TIME / PERIOD);
	float other = fract(turn + 0.5);
	float a = slick(p - vec2(0.0, speed * PERIOD * (turn - 0.5)));
	float b = slick(p - vec2(0.0, speed * PERIOD * (other - 0.5)) + vec2(17.0, 43.0));
	return mix(a, b, abs(turn * 2.0 - 1.0));
}

void fragment() {
	float across = clamp(abs(UV.x) / half_width, 0.0, 1.0);
	float speed = mix(0.5, 2.6, 1.0 - across * across);
	float here = flow(UV, speed);
	float right = flow(UV + vec2(0.25, 0.0), speed);
	float down = flow(UV + vec2(0.0, 0.25), speed);
	vec3 up = normalize(vec3((here - right) * 1.3, 1.0, (here - down) * 1.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 color = mix(vec3(0.02, 0.008, 0.03), vec3(0.155, 0.07, 0.205), smoothstep(0.3, 0.75, here));
	vec3 film = 0.5 + 0.5 * cos(6.283 * (here * 2.2 + graze + vec3(0.0, 0.33, 0.67)));
	color += film * (0.03 + 0.1 * graze) * smoothstep(0.45, 0.7, here);
	// Scum drags along the banks.
	color = mix(color, vec3(0.27, 0.2, 0.25), smoothstep(0.8, 0.98, across + (here - 0.5) * 0.35) * 0.6);
	// The oil lies in its bed: dark under the banks, and in the shadow of the one the light comes over.
	float lee = UV.x + depth * clamp(lamp.x / max(lamp.y, 1.0), -4.0, 4.0);
	float shade = smoothstep(half_width - 0.2, half_width + 0.5, abs(lee));
	color *= (1.0 - 0.65 * shade) * mix(1.0, 0.5, smoothstep(0.7, 1.0, across));
	ALBEDO = color;
	SPECULAR = 0.8 * (1.0 - shade);
	ROUGHNESS = 0.22;
	// Oil is nearly black, so it mirrors better than water. The walls of the bed hide the far view near the banks.
	float slant = 1.0 - clamp(dot(vec3(0.0, 1.0, 0.0), normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz)), 0.0, 1.0);
	EMISSION = mirrored(SCREEN_UV, up.xz * 0.05, vec3(0.03, 0.028, 0.04)) * (0.1 + 0.8 * pow(slant, 4.0)) * (1.0 - 0.7 * smoothstep(0.75, 1.0, across));
}
