shader_type spatial;
// Panes of glass: clear when looked through squarely, a mirror at a slant, with light caught in the cut edges.
// What it mirrors is worked out here from where hall.sculta has it, so it needs no second picture of the hall.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;

// The case from corner to corner, how thick its glass is, and whether it is open below.
uniform vec3 low = vec3(-272.8, 0.0, -146.8);
uniform vec3 high = vec3(272.8, 62.5, 146.8);
uniform float pane = 2.5;
uniform bool open = true;
// How wide its edges look, and how much of the view a meter of glass takes.
uniform float edge = 0.6;
uniform float dense = 0.02;
// Where the lamp is, and how bright in w.
uniform vec4 lamp = vec4(0.0);
uniform vec3 lamp_color = vec3(1.0);
// From on foot in the case, the glass mirrors the dim battlefield and not the hall.
uniform bool inside = false;
// Where it was hit, how often, and how much of its strength is gone, 1 for all.
uniform vec3 blows[24];
uniform int count = 0;
uniform float lost = 0.0;
varying vec3 at;
varying vec3 local;
varying vec3 normal_at;
varying vec3 side_at;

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

// How far along a line it enters and leaves a box.
vec2 crossing(vec3 from, vec3 way, vec3 a, vec3 b) {
	vec3 one = (a - from) / way;
	vec3 two = (b - from) / way;
	vec3 near = min(one, two);
	vec3 far = max(one, two);
	return vec2(max(max(near.x, near.y), near.z), min(min(far.x, far.y), far.z));
}

// 1 where two sides of a box meet. A spot on a side is nearly 0 from it, and the next nearest side makes the edge.
float seam(vec3 p, vec3 a, vec3 b, float soft) {
	vec3 gap = abs(min(p - a, b - p));
	if (open) {
		gap.y = abs(b.y - p.y);
	}
	float to_edge = max(min(gap.x, gap.y), min(max(gap.x, gap.y), gap.z));
	return 1.0 - smoothstep(edge - soft, edge + soft, to_edge);
}

vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// How much of a crack shows at a spot on a side. Each blow has a star of cracks around it. The weaker the glass, the farther
// they run, and the more they join up into shards. soft is how much of the glass one pixel covers.
float cracks(vec3 p, vec3 side, float soft) {
	vec3 blow = blows[0];
	for (int i = 1; i < count; i++) {
		blow = distance(p, blows[i]) < distance(p, blow) ? blows[i] : blow;
	}
	vec3 way = abs(side);
	bool lid = way.y > 0.5;
	vec2 q = lid ? p.xz : (way.x > 0.5 ? p.zy : p.xy);
	vec2 off = q - (lid ? blow.xz : (way.x > 0.5 ? blow.zy : blow.xy));
	float far = distance(p, blow);
	float reach = 2.5 + 24.0 * lost;
	float wide = 0.04 + 0.02 * lost;
	// The star: nine cracks, each of its own length, that bend on their way.
	float seed = dot(blow, vec3(3.1, 5.7, 7.3));
	float turn = atan(off.y, off.x) / TAU * 9.0 + 0.12 * sin(far * 0.9 + seed) + 0.05 * sin(far * 3.1 + seed * 2.0);
	float ray = floor(turn);
	float aside = abs(turn - ray - 0.5) / 9.0 * TAU * length(off);
	float runs = reach * (0.35 + 0.65 * hash(vec2(mod(ray, 9.0), floor(seed))).x);
	float star = (1.0 - smoothstep(wide * 0.5, wide + soft, aside)) * (1.0 - smoothstep(runs * 0.7, runs, far));
	// Crushed where it was hit.
	star = max(star, 0.7 * (1.0 - smoothstep(0.15, 0.6 + 0.4 * lost, far)));
	// The shards: the borders between spots strewn over the side.
	float spread = reach * 0.85 * smoothstep(0.1, 0.7, lost);
	if (far > spread) {
		return star;
	}
	vec2 cell = q / 3.6;
	vec2 near = vec2(9.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 spot = floor(cell) + vec2(float(x), float(y));
			float to = distance(cell, spot + hash(spot + way.xy * 7.0));
			near = to < near.x ? vec2(to, near.x) : vec2(near.x, min(near.y, to));
		}
	}
	float shard = 1.0 - smoothstep(wide * 0.5, wide + soft, (near.y - near.x) * 1.8);
	return max(star, shard * (1.0 - smoothstep(spread * 0.7, spread, far)));
}

void vertex() {
	side_at = NORMAL;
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
	// How much glass is looked through. A line comes in on the outside and out on the inside, or the other way round.
	vec3 way = mix(look, vec3(0.00001), lessThan(abs(look), vec3(0.00001)));
	vec3 in_low = low + pane;
	vec3 in_high = high - pane;
	if (open) {
		in_low.y = -1000.0;
	}
	vec2 hollow = crossing(local, way, in_low, in_high);
	float through = crossing(local, way, low, high).y;
	if (hollow.y > max(hollow.x, 0.0) + 0.01) {
		through = min(through, max(hollow.x, 0.0));
	}
	vec3 off = min(local - low, high - local);
	bool within = min(min(off.x, open ? off.x : off.y), min(off.z, high.y - local.y)) > pane * 0.5;
	float soft = max(max(fwidth(local.x), fwidth(local.y)), max(fwidth(local.z), 0.02));
	// The edges of the side looked at, and through the glass those of its other side.
	vec3 beyond = local + look * through;
	float rim = within ? seam(local, in_low, in_high, soft) : seam(local, low, high, soft);
	rim = max(rim, 0.55 * (within ? seam(beyond, low, high, soft) : seam(beyond, in_low, in_high, soft)));
	// The green of glass shows where there is much of it: at a slant, and most of all along the edges.
	float light = 0.45 + 0.55 * lamp.w;
	float body = 0.02 + 0.75 * (1.0 - exp(-through * dense));
	vec3 color = vec3(0.1, 0.42, 0.34) * light * body + shine;
	float solid = body + mirror * 0.5;
	ALBEDO = mix(color, vec3(0.3, 0.56, 0.5) * light * 0.55 + shine, rim);
	ALPHA = clamp(mix(solid, 0.5, rim), 0.0, 1.0);
	if (count > 0) {
		// A crack catches the light from all sides, and cracked glass goes milky.
		float crack = cracks(local, side_at, soft) * 0.85;
		float milk = 0.12 * lost;
		ALBEDO = mix(ALBEDO + vec3(0.7, 0.85, 0.82) * light * milk, vec3(0.78, 0.93, 0.9) * light * 0.85, crack);
		ALPHA = clamp(max(ALPHA + milk, crack), 0.0, 1.0);
	}
}
