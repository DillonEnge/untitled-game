shader_type spatial;
// A pond, as sky_view.gd shapes it, with the way out from its middle in UV: a stony bed seen through the water, with the net of light that waves throw on it, rings where rain falls,
// and the picture of what stands over it.
render_mode specular_disabled;
#include "res://battlefield/mirror.gdshaderinc"
#include "res://battlefield/noise.gdshaderinc"

uniform vec3 shallow : source_color = vec3(0.36, 0.34, 0.24);
uniform vec3 deep : source_color = vec3(0.05, 0.2, 0.24);
// Air's grid, as in air.gdshader. Blue is how hard it rains.
uniform sampler2D air_new : filter_linear, repeat_disable;
// 1 by day. The net of light needs the lamp, and is faint by the moon.
uniform float day = 1.0;
const vec2 TABLE = vec2(540.0, 288.0);
varying vec3 at;
varying vec2 out_by;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_by = UV;
}

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

vec2 waves(vec2 p) {
	return vec2(sin(p.x * 1.3 + p.y * 0.7 + TIME * 1.1) + 0.6 * sin(p.x * 2.9 - p.y * 2.1 + TIME * 1.9),
		sin(p.y * 1.5 - p.x * 0.6 + TIME * 0.9) + 0.6 * sin(p.y * 3.1 + p.x * 1.7 - TIME * 1.6));
}

// Bright lines where waves gather the light, in a net that never stands still.
float net(vec2 p) {
	p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	for (int i = 0; i < 4; i++) {
		p += (0.75 - 0.12 * float(i)) * sin(p.yx * (1.1 + 0.55 * float(i)) + TIME * vec2(0.8, 0.65) + float(i) * 2.1);
	}
	float line = 1.0 - abs(sin(p.x * 0.8) + sin(p.y * 0.8)) * 0.5;
	return pow(line, 9.0);
}

// Rings round falling drops, as a slope.
vec2 rings(vec2 p, float rain) {
	vec2 cell = floor(p);
	float when = TIME * 1.4 + chance(cell + 90.0);
	vec2 off = p - cell - 0.3 - 0.4 * vec2(chance(cell + floor(when)), chance(cell + floor(when) + 40.0));
	float age = fract(when);
	float far = length(off);
	float ring = smoothstep(0.05, 0.0, abs(far - age * 0.3)) * (1.0 - age);
	return off / max(far, 0.01) * ring * step(chance(cell + floor(when) + 7.0), rain);
}

void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	float close = 1.0 - smoothstep(0.15, 0.6, fwidth(at.x) + fwidth(at.z));
	float rain = texture(air_new, at.xz / TABLE + 0.5).b;
	vec2 slope = waves(at.xz) * 0.022 * close + rings(at.xz * 1.6, rain * 1.5) * 0.5 * close;
	vec3 up = normalize(vec3(-slope.x, 1.0, -slope.y));
	// The bed lies up to 1.6 m under the middle, and shifts as the view does.
	float depth = 1.6 * (1.0 - dot(out_by, out_by));
	vec3 down = refract(look, up, 0.75);
	vec2 bed = at.xz + down.xz / max(-down.y, 0.3) * depth;
	vec2 pebble = stones(bed * 2.1);
	float stone = pebble.y * (0.4 + 0.6 * pebble.x);
	float murk = 1.0 - exp(-depth * 1.1);
	vec3 color = mix(shallow * mix(1.0, 0.75 + 0.5 * stone, close), deep, murk);
	// Up close it is a sharp net. From the table it would be a pattern of tiles, so only a shimmer is left.
	float light = mix(0.12, net(bed * 1.3) + 0.4 * net(bed * 2.1 + 9.0), 0.25 + 0.75 * close) * mix(0.35, 1.0, day) * (1.0 - 0.5 * murk);
	color *= 1.0 + 1.1 * light;
	color += vec3(0.03, 0.055, 0.05) * light;
	float slant = 1.0 - clamp(dot(-look, up), 0.0, 1.0);
	float shine = 0.06 + 0.94 * pow(slant, 5.0);
	// Rain breaks up the picture.
	shine *= 1.0 - 0.5 * clamp(rain, 0.0, 1.0);
	ALBEDO = color * (1.0 - shine);
	ROUGHNESS = 1.0;
	EMISSION = mirrored(SCREEN_UV, slope * 0.35, vec3(0.05, 0.07, 0.1) + vec3(0.12, 0.15, 0.17) * day) * shine;
}
