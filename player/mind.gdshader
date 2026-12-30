shader_type canvas_item;

// The way into a unit and back. The view is pulled toward the middle, a rush of signal covers the jump, and new eyes open:
// a robot's from one bright line, a player's as lids. player/signal_view.gd runs it.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float pull = 0.0;
uniform float rush = 0.0;
// How far the eyes are open, and whose they are: 0 a robot's, 1 a player's.
uniform float open = 1.0;
uniform float lids = 0.0;
uniform float clock = 0.0;
// 1 leaves the streaks out, for a player who has flashes off.
uniform float calm = 0.0;
uniform vec3 team : source_color = vec3(0.2, 0.5, 1.0);

float chance(vec2 at) {
	vec3 p = fract(vec3(at.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (SCREEN_UV - 0.5) * vec2(wide, 1.0);
	float far = length(p);
	// A robot's picture still jumps while it starts.
	float raw = (1.0 - lids) * (1.0 - open);
	float row = chance(vec2(floor(SCREEN_UV.y * 48.0), floor(clock * 24.0)));
	vec2 at = SCREEN_UV + vec2((row - 0.5) * 0.12 * raw * step(0.6, row) * (1.0 - calm), 0.0);
	// Smeared along the way in, with the colors coming apart.
	vec3 color = vec3(0.0);
	float jitter = chance(FRAGCOORD.xy);
	for (int i = 0; i < 10; i++) {
		float part = (float(i) + jitter) / 10.0;
		vec2 spot = 0.5 + (at - 0.5) * (1.0 - part * pull * 0.4);
		vec2 split = (at - 0.5) * 0.035 * (pull + raw);
		color += vec3(textureLod(screen, spot + split, 0.0).r, textureLod(screen, spot, 0.0).g, textureLod(screen, spot - split, 0.0).b);
	}
	color /= 10.0;
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, grey * mix(vec3(1.0), team * 1.6 + 0.15, 0.6), max(pull * 0.8, raw * 0.9));
	color *= 1.0 - smoothstep(1.0 - 0.95 * pull, 1.25 - 0.8 * pull, far) * min(1.0, pull * 1.5);
	color *= 1.0 - raw * 0.35 * step(0.5, fract(FRAGCOORD.y / 4.0));
	// The eyes. The robot's line first grows sideways, and then opens.
	float high = mix(max(0.0, open * 1.25 - 0.25) * 0.75, open * 0.95 * (1.0 - 0.45 * p.x * p.x / (wide * wide * 0.25)), lids);
	float side = mix(min(1.0, open * 5.0) * wide * 0.55, 9.0, lids);
	float soft = mix(0.006, 0.02 + 0.16 * open, lids);
	float shown = open >= 1.0 ? 1.0 : (1.0 - smoothstep(high, high + soft, abs(p.y))) * step(abs(p.x), side);
	float line = (1.0 - lids) * step(0.001, open) * (1.0 - smoothstep(0.35, 0.8, open)) * exp(-abs(abs(p.y) - high) * 160.0) * step(abs(p.x), side);
	color = color * shown + mix(team, vec3(1.0), 0.6) * line;
	// The rush: streaks that fly out of a bright point.
	float turn = atan(p.y, p.x);
	float deep = 0.35 / (far + 0.03) + clock * 9.0;
	float lane = floor(turn * 28.0);
	float streak = pow(chance(vec2(lane, floor(deep * 0.6 + chance(vec2(lane, 3.0)) * 9.0))), 7.0) * smoothstep(0.02, 0.3, far);
	float ring = pow(0.5 + 0.5 * sin(deep * 2.4), 10.0) * 0.3 * smoothstep(0.05, 0.4, far);
	vec3 flow = team * 0.05 + (mix(team, vec3(1.0), streak * 0.6) * (streak * 1.8 + ring) + mix(team, vec3(1.0), 0.5) * 0.022 / (far + 0.02)) * (1.0 - calm);
	COLOR = vec4(mix(color, flow, rush), 1.0);
}
