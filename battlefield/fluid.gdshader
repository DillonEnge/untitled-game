shader_type spatial;
// The liquid the heart floats in. The mesh is only the room for it. Where a line of sight enters and leaves the liquid is
// worked out here, so its top can rock, what lies deeper in it is dimmer, and light plays over the heart.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled;

// The room, from corner to corner. heart_fluid.sculta has it.
const vec3 LOW = vec3(-8.28, 1.75, -12.28);
const vec3 HIGH = vec3(8.28, 31.25, 12.28);
const float LEVEL = 29.3;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.12, 0.72, 0.6);
// How much a meter of it hides.
uniform float murk = 0.06;
// 1 by day.
uniform float day = 1.0;
// How hard the heart beats now. It rocks the liquid and lights it from inside.
uniform float beat = 0.0;
varying vec3 at;
varying vec3 local;

void vertex() {
	local = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float chance(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 17.0);
}

float level(vec2 p) {
	return LEVEL + 0.16 * sin(p.x * 0.55 + TIME * 1.3) + 0.14 * sin(p.y * 0.42 - TIME * 1.05) + 0.06 * sin(p.x * 1.4 + p.y * 1.1 + TIME * 2.3)
		+ 0.05 * beat * sin(length(p) * 1.6 - TIME * 6.0);
}

// Bright lines where the rocking top gathers the light.
float net(vec2 p) {
	for (int i = 0; i < 3; i++) {
		p += 0.6 * sin(p.yx * (1.1 + 0.5 * float(i)) + TIME * vec2(0.7, 0.6) + float(i) * 2.1);
	}
	return pow(1.0 - abs(sin(p.x) + sin(p.y)) * 0.5, 7.0);
}

// Slow threads of thicker liquid.
float threads(vec3 p) {
	p += 1.3 * sin(p.yzx * 0.33 + TIME * vec3(0.21, 0.17, 0.25));
	p += 0.7 * sin(p.zxy * 0.71 - TIME * vec3(0.19, 0.27, 0.15));
	return 0.5 + 0.5 * sin(p.x * 0.6 + p.z * 0.5) * sin(p.y * 0.35 + p.x * 0.2);
}

// Bubbles rising in one sheet of the liquid. Each column has its own pace.
float bubbles(vec2 p, float sheet) {
	p.x /= 1.3;
	float column = floor(p.x);
	float pace = 1.2 + 1.8 * chance(vec2(column, sheet));
	p.y = (p.y - TIME * pace) / 5.0;
	vec2 cell = vec2(column, floor(p.y) + sheet * 37.0);
	if (chance(cell) > 0.45) {
		return 0.0;
	}
	float size = 0.07 + 0.13 * chance(cell + 11.0);
	vec2 off = (fract(p) - vec2(0.3 + 0.4 * chance(cell + 5.0) + 0.06 * sin(TIME * 3.0 + cell.y), 0.5)) * vec2(1.3, 5.0);
	float far = length(off) / size;
	// A bright outline, and a glint near its top.
	return smoothstep(1.0, 0.85, far) * (0.25 + 0.75 * smoothstep(0.55, 0.95, far)) + smoothstep(0.35, 0.1, length(off / size - vec2(-0.3, 0.35)));
}

void fragment() {
	vec3 look = normalize(at - CAMERA_POSITION_WORLD);
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depth_tex, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	// From this spot on the glass to the first solid thing, and to the far side.
	float solid = length(seen.xyz / seen.w) - length(at - CAMERA_POSITION_WORLD);
	vec3 way = mix(look, vec3(0.00001), lessThan(abs(look), vec3(0.00001)));
	vec3 out_at = (mix(LOW, HIGH, step(0.0, way)) - local) / way;
	float leave = min(min(out_at.x, out_at.y), out_at.z);
	float enter = 0.0;
	bool top = local.y > level(local.xz);
	if (top) {
		// Through the air first, then down on the surface.
		if (look.y > -0.001) {
			discard;
		}
		enter = (LEVEL - local.y) / look.y;
		enter = max(0.0, (level((local + look * enter).xz) - local.y) / look.y);
		if (enter > min(leave, solid)) {
			discard;
		}
	} else if (look.y > 0.001) {
		leave = min(leave, (LEVEL - local.y) / look.y);
	}
	float thick = max(0.0, min(leave, solid) - enter);
	bool on_heart = solid < leave;
	vec3 from = local + look * enter;
	vec3 to = from + look * thick;
	float hides = 1.0 - exp(-thick * murk * (0.6 + 0.8 * threads(from + look * min(thick, 5.0) * 0.6)));

	// Light comes down from the top and fades on the way. The heart adds its own.
	float high = clamp((mix(from.y, to.y, 0.5) - LOW.y) / (LEVEL - LOW.y), 0.0, 1.0);
	float light = (0.6 + 0.4 * day) * mix(0.5, 1.0, high * high);
	vec3 color = tint * light * 2.0 + vec3(1.0, 0.16, 0.2) * beat * 0.25;
	// Shafts of light from the top.
	vec3 middle = mix(from, to, 0.4);
	color += tint * 1.2 * day * high * pow(0.5 + 0.5 * sin(middle.x * 1.1 + middle.y * 0.18 + sin(middle.z * 0.7 + TIME * 0.4) * 1.5), 5.0);
	vec3 extra = vec3(0.0);
	// Small things only shimmer from far away, so they fade.
	float close = 1.0 - smoothstep(0.1, 0.4, fwidth(local.x) + fwidth(local.y) + fwidth(local.z));
	if (on_heart) {
		float deep = clamp((LEVEL - to.y) / 26.0, 0.0, 1.0);
		extra += vec3(0.5, 1.0, 0.85) * net(to.xz * 0.55 + to.y * vec2(0.16, 0.11)) * 0.5 * (1.0 - 0.7 * deep) * (0.2 + 0.8 * day) * (0.3 + 0.7 * close) * (1.0 - hides);
	}
	if (!top) {
		float side = abs(abs(local.x) - HIGH.x) < 0.05 ? 1.0 : 0.0;
		for (int i = 0; i < 3; i++) {
			float in_by = 0.4 + 2.2 * float(i);
			vec3 p = from + look * in_by;
			if (in_by < thick && p.y < LEVEL - 0.3) {
				extra += vec3(0.6, 1.0, 0.9) * bubbles(vec2(mix(p.x, p.z, side), p.y), float(i) + 7.0 * side) * (0.35 - 0.08 * float(i)) * (0.35 + 0.65 * day) * close;
			}
		}
		// A bright line where the top meets the glass.
		float line = 1.0 - smoothstep(0.0, max(0.22, fwidth(local.y) * 2.5), level(local.xz) - local.y);
		extra += vec3(0.6, 1.0, 0.9) * line * 0.8 * (0.3 + 0.7 * day);
	} else {
		// The top: brighter at a slant, with light running along the waves.
		float slant = pow(1.0 - abs(look.y), 4.0);
		extra += vec3(0.55, 0.95, 0.85) * (0.05 + 0.4 * slant + 0.22 * net(from.xz * 0.5) * (0.3 + 0.7 * close)) * (0.25 + 0.75 * day);
		hides = max(hides, 0.3);
	}
	ALBEDO = color * hides + extra;
	ALPHA = hides;
}
