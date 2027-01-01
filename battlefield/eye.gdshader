shader_type spatial;
// An eye of a player. It looks along -Z.
render_mode shadows_disabled, fog_disabled;
#include "res://battlefield/noise.gdshaderinc"
// How wide the iris and the pupil are, for an eyeball of 1.
const float IRIS = 0.37;
const float PUPIL = 0.15;
const vec3 LAMP = vec3(0.0, 300.0, 0.0);
varying vec3 spot;

void vertex() {
	spot = normalize(VERTEX);
}

void fragment() {
	float out_from = length(spot.xy) + step(0.0, spot.z) * 2.0;
	float soft = max(fwidth(out_from), 0.012);
	// The white is never white: it is warm, and redder in the corners.
	vec3 paint = mix(vec3(0.78, 0.71, 0.64), vec3(0.66, 0.43, 0.36), smoothstep(0.5, 0.95, abs(spot.x)));
	// Threads run from the pupil to the dark ring around the iris.
	vec2 around = spot.xy / max(length(spot.xy), 0.001);
	float thread = grain(vec3(around * 7.0, out_from * 3.0)).x;
	float part = clamp((out_from - PUPIL) / (IRIS - PUPIL), 0.0, 1.0);
	vec3 iris = mix(vec3(0.4, 0.37, 0.29), vec3(0.23, 0.29, 0.31), smoothstep(0.0, 0.6, part)) * (0.5 + 1.0 * thread);
	iris *= 1.0 - 0.8 * smoothstep(0.7, 1.0, part);
	paint = mix(iris, paint, smoothstep(IRIS - soft, IRIS + soft + 0.02, out_from));
	paint *= smoothstep(PUPIL - soft, PUPIL + soft, out_from);
	// The lids shade it, the upper one most.
	paint *= mix(1.0, 0.5, smoothstep(0.08, 0.42, spot.y)) * mix(1.0, 0.65, smoothstep(0.25, 0.6, -spot.y));
	ALBEDO = paint;
	// The clear front of the eye stands out over the iris, and catches the lamp.
	float bulge = 1.0 - smoothstep(IRIS * 0.8, IRIS * 1.25, out_from);
	NORMAL = normalize(mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * (spot + vec3(spot.xy, 0.0) * 0.8 * bulge)));
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	// The lamp over the table, as the eye mirrors it.
	vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 mirrored = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	EMISSION = vec3(0.9, 0.86, 0.78) * smoothstep(0.974, 0.992, dot(mirrored, normalize(LAMP - here)));
}
