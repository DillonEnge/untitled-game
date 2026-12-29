shader_type spatial;
// Panes of glass: clear when looked through squarely, a mirror at a slant, with light caught in the cut edges.
// What it mirrors is worked out here from where hall.sculta has it, so it needs no second picture of the hall.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;

// Half the size of the case, with its top's height in y, and how wide its edges look.
uniform vec3 size = vec3(270.5, 60.0, 144.5);
uniform float edge = 0.9;
// Where the lamp is, and how bright in w.
uniform vec4 lamp = vec4(0.0);
uniform vec3 lamp_color = vec3(1.0);
// From on foot in the case, the glass mirrors the dim battlefield and not the hall.
uniform bool inside = false;
varying vec3 at;
varying vec3 local;
varying vec3 normal_at;

float band(float x, float middle, float half_wide, float soft) {
	return 1.0 - smoothstep(half_wide - soft, half_wide + soft, abs(x - middle));
}

// The hall as seen from a spot along a direction.
vec3 hall(vec3 from, vec3 dir) {
	if (dir.y < 0.0) {
		return vec3(0.02, 0.018, 0.014);
	}
	vec3 wall = vec3(0.03, 0.04, 0.07);
	// The backdrop behind each player: slats, a banner to each side, and the lit title.
	float to_back = 960.0 / max(abs(dir.z), 0.0001);
	vec3 back = from + dir * to_back;
	if (abs(back.x) < 1020.0 && back.y < 680.0) {
		vec3 color = mix(vec3(0.05, 0.028, 0.017), vec3(0.11, 0.065, 0.035), band(fract(back.x / 74.0), 0.5, 0.18, 0.05));
		float banner = band(abs(back.x), 780.0, 95.0, 4.0) * band(back.y, 280.0, 310.0, 6.0);
		color = mix(color, back.z > 0.0 ? vec3(0.05, 0.14, 0.36) : vec3(0.34, 0.06, 0.05), banner);
		return color + vec3(0.4, 0.31, 0.16) * band(back.x, 0.0, 480.0, 60.0) * band(back.y, 560.0, 45.0, 25.0);
	}
	// The panels of light in the ceiling.
	vec3 up = from + dir * (1482.0 - from.y) / max(dir.y, 0.0001);
	if (abs(up.x) < 2600.0 && abs(up.z) < 1600.0) {
		float across = max(band(up.z, 0.0, 45.0, 14.0), band(abs(up.z), 420.0, 45.0, 14.0)) * band(up.x, 0.0, 750.0, 14.0);
		float along = band(abs(up.x), 1700.0, 45.0, 14.0) * band(up.z, 0.0, 950.0, 14.0);
		return wall * 0.7 + vec3(1.0, 0.95, 0.82) * max(across, along);
	}
	// Pale pillars along the walls.
	vec3 side = from + dir * min(1580.0 / max(abs(dir.z), 0.0001), 2580.0 / max(abs(dir.x), 0.0001));
	float pillar = abs(side.x) > 2500.0 ? max(band(abs(side.z), 1200.0, 45.0, 8.0), band(abs(side.z), 400.0, 45.0, 8.0)) : max(band(abs(side.x), 1400.0, 45.0, 8.0), band(abs(side.x), 2100.0, 45.0, 8.0));
	return mix(wall, vec3(0.16, 0.15, 0.13), pillar);
}

void vertex() {
	local = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_at = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec3 n = normalize(normal_at);
	// No large pane is quite flat, so what it mirrors bends a little.
	n = normalize(n + 0.004 * vec3(sin(at.z * 0.051 + at.y * 0.09), sin(at.x * 0.043 + at.z * 0.031), sin(at.x * 0.047 + at.y * 0.11)));
	vec3 back = reflect(look, n);
	float slant = 1.0 - abs(dot(look, n));
	float mirror = 0.08 + 0.92 * pow(slant, 5.0);
	vec3 shine = (inside ? vec3(0.03, 0.028, 0.025) * (0.4 + lamp.w) : hall(at, back) * 1.9) * mirror;
	// The lamp: a hot spot, and a soft streak round it.
	float facing = max(dot(back, normalize(lamp.xyz - at)), 0.0);
	shine += lamp_color * lamp.w * (pow(facing, 3000.0) * 0.9 + pow(facing, 160.0) * 0.12) * min(1.0, mirror * 8.0);
	// A spot on a pane is nearly 0 from one side of the case. The next nearest side is where two panes meet.
	vec3 gap = abs(vec3(size.x - abs(local.x), size.y - local.y, size.z - abs(local.z)));
	float seam = max(min(gap.x, gap.y), min(max(gap.x, gap.y), gap.z));
	float soft = max(fwidth(seam), 0.02);
	float rim = 1.0 - smoothstep(edge - soft, edge + soft, seam);
	// The green of thick glass shows in the edges, and a little at a slant.
	float light = 0.45 + 0.55 * lamp.w;
	float body = mix(0.03, 0.16, slant * slant * slant);
	vec3 color = vec3(0.1, 0.17, 0.155) * light * body + shine;
	float solid = body + mirror * 0.5;
	ALBEDO = mix(color, vec3(0.3, 0.56, 0.5) * light * 0.55 + shine, rim);
	ALPHA = clamp(mix(solid, 0.5, rim), 0.0, 1.0);
}
