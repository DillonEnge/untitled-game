shader_type spatial;
// The liquid of a broken heart case, or the oil of a torn pipe, on the ground, and the wet mark it leaves. spill_view.gd works out where it runs.
render_mode depth_draw_never, shadows_disabled, skip_vertex_transform, specular_schlick_ggx;

uniform sampler2D before : filter_linear, repeat_disable;
uniform sampler2D after : filter_linear, repeat_disable;
uniform float blend = 0.0;
uniform vec3 tint : source_color = vec3(0.12, 0.72, 0.6);
// 1 by day, and 1 once the ground is dry again.
uniform float day = 1.0;
uniform float dry = 0.0;
// How many cells its field has to a side, and how wide each is.
uniform float cells = 38.0;
uniform float wide = 2.4;
uniform float lift = 0.05;
// 1 for oil: dark, slick, without foam, and gone only when the mark is.
uniform float oil = 0.0;
varying vec2 uv;
varying vec2 flat_at;

vec4 water(vec2 p) {
	return mix(texture(before, p), texture(after, p), blend);
}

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

void vertex() {
	// From the middle of the first cell to the middle of the last.
	uv = (UV * (cells - 1.0) + 0.5) / cells;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at.y = water(uv).r + lift;
	flat_at = at.xz;
	float step_by = 1.0 / cells;
	vec3 up = normalize(vec3(water(uv - vec2(step_by, 0.0)).r - water(uv + vec2(step_by, 0.0)).r, 2.0 * wide, water(uv - vec2(0.0, step_by)).r - water(uv + vec2(0.0, step_by)).r));
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
}

void fragment() {
	vec4 here = water(uv);
	float close = 1.0 - smoothstep(0.1, 0.5, fwidth(flat_at.x) + fwidth(flat_at.y));
	float wave = ripple(flat_at * 1.3 + TIME * vec2(1.7, 1.1)) + ripple(flat_at * 2.9 - TIME * vec2(1.3, 2.1)) * 0.5;
	vec2 slope = (vec2(wave, ripple(flat_at * 1.3 - TIME * 1.4 + 40.0)) - 0.6) * 0.35 * close;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	float there = smoothstep(mix(0.03, 0.006, oil), mix(0.22, 0.035, oil), here.g);
	// White where it runs fast, and along the front.
	float foam = smoothstep(4.0, 13.0, here.a) * smoothstep(0.45, 1.0, wave) + 0.6 * smoothstep(0.02, 0.1, here.g) * (1.0 - smoothstep(0.1, 0.5, here.g)) * smoothstep(1.0, 4.0, here.a);
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 color = mix(tint * 0.55, tint * 0.3, smoothstep(0.3, 4.0, here.g));
	color = mix(color, vec3(0.8, 0.95, 0.9), clamp(foam, 0.0, 0.85));
	// Nearly black, with a rainbow film where it is looked at from the side.
	vec3 film = 0.5 + 0.5 * cos(6.283 * (wave * 0.9 + graze + vec3(0.0, 0.33, 0.67)));
	color = mix(color, mix(vec3(0.03, 0.012, 0.045), vec3(0.13, 0.055, 0.18), smoothstep(0.55, 1.05, wave)) + film * (0.03 + 0.2 * graze) * smoothstep(0.6, 1.1, wave), oil);
	// The mark is only dark earth.
	float mark = here.b * (1.0 - dry) * 0.42;
	float body = there * mix(0.55, 0.9, smoothstep(0.1, 3.0, here.g));
	// It is lost at the edge of its field, and fades out before that.
	vec2 rim = min(uv, 1.0 - uv);
	float inside = smoothstep(0.02, 0.12, min(rim.x, rim.y));
	body = mix(body, there * 0.95 * (1.0 - dry), oil);
	ALPHA = max(body, mark * (1.0 - there)) * inside;
	ALBEDO = mix(vec3(0.02, 0.05, 0.045), color, there);
	EMISSION = (1.0 - oil) * there * (tint * 0.12 + vec3(0.5, 0.75, 0.7) * graze * 0.6) * (0.35 + 0.65 * day);
	ROUGHNESS = mix(0.5, 0.12, there);
	SPECULAR = mix(0.6, 0.8, oil) * there;
}
