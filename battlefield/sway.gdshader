shader_type spatial;
// Grass, scrub and trees: leaves that bend in the wind, let some light through, and are darker where they shade each other.
render_mode cull_disabled, specular_disabled;
#include "res://battlefield/noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(1.0);
// How high and how wide the plant is, in meters.
uniform vec2 size = vec2(1.0);
// How far its top swings in a fresh wind, in meters.
uniform float give = 0.1;
// Which way the wind blows, 0 to 1 strong.
uniform vec2 wind = vec2(0.3, 0.1);
// How much of the light from behind comes through.
uniform float thin = 1.0;
varying vec3 at;
varying float open;
// Which way the whole plant faces here, as if it were one round thing. Single blades would flicker between light and dark.
varying vec3 puff;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = clamp(VERTEX.y / size.x, 0.0, 1.2);
	// Gusts run over the table with the wind, and each plant trembles in its own time.
	float gust = 0.5 + 0.5 * sin(dot(foot.xz, vec2(0.11, 0.07)) - TIME * 1.1) * sin(dot(foot.xz, vec2(-0.05, 0.13)) - TIME * 0.7);
	float own = TIME * 3.1 + foot.x * 2.3 + foot.z * 1.7;
	vec2 push = wind * (0.35 + gust) + vec2(sin(own), cos(own * 0.83)) * (0.05 + 0.12 * length(wind));
	vec3 swing = vec3(push.x, 0.0, push.y) * give * high * high;
	// Boughs and blades also move a little on their own.
	swing.y += give * 0.25 * high * sin(own * 1.3 + VERTEX.x * 4.0 + VERTEX.z * 3.0) * length(wind);
	float big = dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * swing / max(big, 0.0001);
	puff = normalize(MODEL_NORMAL_MATRIX * vec3(VERTEX.x, size.y * (0.5 + 0.5 * high), VERTEX.z));
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Near the stem and low down it is dark.
	open = clamp(length(VERTEX.xz) / (size.y * (1.06 - min(high, 0.95))), 0.0, 1.0) * 0.6 + high * 0.4;
}

void fragment() {
	vec4 fine = grain(at * 7.0);
	float tone = mix(0.55, 1.25, open) * (0.82 + 0.36 * fine.x);
	// New growth at the tips is yellower.
	ALBEDO = paint * COLOR.rgb * tone * mix(vec3(0.92, 0.98, 1.0), vec3(1.15, 1.08, 0.8), open * open);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(normalize(puff), 0.0)).xyz, 0.65) - 0.12 * (VIEW_MATRIX * vec4(fine.yzw, 0.0)).xyz);
	BACKLIGHT = vec3(0.16, 0.21, 0.05) * thin * open;
	ROUGHNESS = 1.0;
}
