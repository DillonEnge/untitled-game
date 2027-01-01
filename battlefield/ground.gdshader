shader_type spatial;
// Grass and mud on rolling hills, burned where war_view.gd says. Turf, clods and pebbles come from one picture of small bumps, read at several sizes.
render_mode specular_disabled;

// How high the small bumps of the ground are, and which way they slope. They repeat.
uniform sampler2D fine : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slopes : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
uniform vec3 mud : source_color = vec3(0.27, 0.21, 0.15);
uniform vec3 grass : source_color = vec3(0.23, 0.28, 0.13);
uniform vec3 straw : source_color = vec3(0.35, 0.35, 0.17);
uniform vec3 burnt : source_color = vec3(0.085, 0.07, 0.06);
// Red is how green the ground is, green is how burned, and blue is where a trench may be.
uniform sampler2D ground_map : filter_linear, repeat_disable;
const vec2 TABLE = vec2(540.0, 288.0);
// Where fires stand, on the ground.
uniform vec2 fires[24];
// 1 in the dark, when their light reaches farther.
uniform float night = 0.0;
// The clouds, as air_view.gd draws them, and the lamp or the moon that throws their shadows.
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform vec3 lamp = vec3(0.0, 360.0, 0.0);
uniform float cloud_shade = 0.0;
// The winding river, as in Rules.river_x, and half its width. river_view.gd draws its bed in the gap left here.
uniform vec4 bends = vec4(0.0);
uniform float river = 4.0;
// The middle of each dug trench and which way it runs. trench.sculta fills the opening left here.
uniform vec4 pits[64];
uniform int pit_count = 0;
varying vec3 at;
#include "res://battlefield/mirror.gdshaderinc"
#include "res://battlefield/hills.gdshaderinc"
#include "res://battlefield/ponds.gdshaderinc"
varying float top;

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), f.x), mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	top = NORMAL.y;
}

// The picture turned by some angle, so that its repeats do not line up between sizes.
vec2 turned(vec2 p, float angle, float wide) {
	return mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p / wide;
}

void fragment() {
	float off = at.x - bends.x * sin(at.z * bends.y) - bends.z * sin(at.z * bends.w);
	if (top > 0.5 && abs(off) < river + 0.1) {
		discard;
	}
	// sky_view.gd draws the bowl of a pond in the opening.
	float pond = pond_at(at.xz);
	if (top > 0.5 && pond < 1.0) {
		discard;
	}
	if (top > 0.5 && texture(ground_map, at.xz / TABLE + 0.5).b > 0.01) {
		for (int i = 0; i < pit_count; i++) {
			vec2 off = at.xz - pits[i].xy;
			vec2 side = abs(vec2(dot(off, pits[i].zw), off.y * pits[i].z - off.x * pits[i].w));
			if (side.x < 5.1 && side.y < 1.35) {
				discard;
			}
		}
	}
	// The last meters lean toward the river, so the light of the lamp tells one bank from the other.
	float lean = top > 0.5 ? 1.0 - smoothstep(river + 0.5, river + 6.0, abs(off)) : 0.0;
	if (lean > 0.0) {
		NORMAL = normalize((VIEW_MATRIX * vec4(-sign(off) * lean * 0.6, 1.0, 0.0, 0.0)).xyz);
	}
	vec2 broad_at = turned(at.xz, 0.4, 31.0);
	vec2 clod_at = turned(at.xz, 1.3, 5.3);
	vec2 blade_at = turned(at.xz, 2.5, 1.15);
	float facet = clamp((texture(fine, broad_at).r - 0.5) * 1.5 + 0.5, 0.0, 1.0);
	float clod = clamp((texture(fine, clod_at).r - 0.5) * 1.6 + 0.5, 0.0, 1.0);
	float blade = texture(fine, blade_at).r;
	vec4 marks = texture(ground_map, at.xz / TABLE + 0.5);
	float burn = smoothstep(0.1, 0.8, marks.g + (clod - 0.5) * 0.35 * smoothstep(0.02, 0.2, marks.g));
	vec3 color = mix(grass, straw, smoothstep(0.3, 0.8, patches(at.xz / 27.0 + 50.0) * 0.75 + facet * 0.25));
	color = mix(color, straw * 1.1, smoothstep(0.55, 0.85, patches(at.xz / 3.7 + 9.0)) * 0.35);
	// Low ground is lush and high ground dry, so the hills read from straight above.
	color *= mix(vec3(0.72, 0.84, 0.8), vec3(1.4, 1.28, 1.05), smoothstep(0.0, 9.0, at.y));
	// Bare mud along a pond, and where a slope is too steep for turf.
	float green = marks.r * smoothstep(1.0, 1.0 + 0.14 * (0.6 + facet), pond) - 0.5 * smoothstep(0.9, 0.8, top);
	// Turf wears through at its low places first, so its edge is ragged.
	float turf = smoothstep(0.38, 0.56, green + (clod - 0.5) * 0.5 + (blade - 0.5) * 0.25);
	vec3 soil = mud * (0.62 + 0.5 * clod + 0.35 * blade);
	// Pebbles.
	soil = mix(soil, vec3(0.36, 0.33, 0.29), smoothstep(0.66, 0.74, blade) * 0.55);
	color = mix(soil, color * (0.62 + 0.45 * blade + 0.4 * clod), turf);
	color = mix(color, burnt * (0.5 + 0.9 * blade), burn * 0.92);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))), 0.18);
	ALBEDO = color * (0.86 + 0.28 * facet);
	if (top > 0.5) {
		vec2 bump = (texture(slopes, clod_at).xy - 0.5) * mix(1.5, 0.9, turf) + (texture(slopes, blade_at).xy - 0.5) * mix(0.9, 1.3, turf);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz);
	}
	// Where the way to the light passes the clouds.
	vec2 over = at.xz + (lamp.xz - at.xz) * 43.0 / max(lamp.y, 60.0);
	ALBEDO *= 1.0 - cloud_shade * smoothstep(0.1, 0.7, texture(air_new, over / TABLE + 0.5).r * 2.0);
	// Rain darkens the ground and stands in puddles, which dry last and shine back what light there is.
	float wet = texture(air_new, at.xz / TABLE + 0.5).a;
	ALBEDO *= mix(1.0, 0.55, smoothstep(0.05, 0.6, wet));
	float puddle = smoothstep(0.7, 0.75, patches(at.xz / 2.3 + 20.0) * 0.6 + patches(at.xz / 9.0) * 0.4 + 0.07 * wet) * smoothstep(0.25, 0.6, wet);
	// Water runs off the hills. The mirror only fits level ground anyway.
	puddle *= 1.0 - smoothstep(0.4, 1.2, at.y);
	ALBEDO = mix(ALBEDO, vec3(0.13, 0.17, 0.21), puddle * 0.8);
	// Damp and stained by the oil.
	ALBEDO *= mix(1.0, 0.6, lean * lean);
	if (top < 0.5) {
		// The cut side of the ground: turf over layers of earth.
		float down = hill_at(at.xz) - at.y;
		ALBEDO = mix(ALBEDO, mud * (0.55 + 0.25 * chance(vec2(floor(down * 0.9 + 0.3 * sin(at.x * 0.13 + at.z * 0.17)), 3.0))), step(0.35, down));
	}
	ROUGHNESS = 1.0;
	float heat = 0.0;
	for (int i = 0; i < 24; i++) {
		vec2 off = at.xz - fires[i];
		heat += exp(-dot(off, off) / mix(26.0, 70.0, night));
	}
	EMISSION = vec3(0.9, 0.3, 0.07) * min(heat, 1.0) * (0.45 + 0.25 * facet) * mix(1.0, 1.6, night);
	if (puddle > 0.01) {
		float slant = 1.0 - clamp(normalize(CAMERA_POSITION_WORLD - at).y, 0.0, 1.0);
		EMISSION += mirrored(SCREEN_UV, vec2(facet - 0.5, clod - 0.5) * 0.004, vec3(0.03, 0.035, 0.045)) * puddle * (0.08 + 0.8 * pow(slant, 4.0));
	}
}
