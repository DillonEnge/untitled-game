shader_type spatial;
// The crude in the glass pipe. pipe_view.gd says how far it has come, how full the pipe still is, and how far it has run.
// Each length has its distance from the pump in INSTANCE_CUSTOM.x and its own in y, in meters.
render_mode cull_disabled;

uniform float front = 0.0;
uniform float level = 1.0;
uniform float run = 0.0;
// The round of it in pipe.sculta.
const float MIDDLE = 0.42;
const float ROUND = 0.25;
varying vec3 local;
varying float along;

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
	local = VERTEX;
	along = INSTANCE_CUSTOM.x + (VERTEX.x / 6.0 + 0.5) * INSTANCE_CUSTOM.y;
}

void fragment() {
	float high = local.y - MIDDLE;
	// The front leans back at the top, and a pipe that runs dry keeps the last of it along the bottom.
	float top = (level * 2.0 - 1.0) * ROUND + 0.02 * sin(along * 1.7 + TIME * 3.0);
	if (along + high * 2.0 > front || level < 0.99 && high > top) {
		discard;
	}
	float at = along - run + 900.0;
	float slick = ripple(vec2(at * 0.55, high * 5.0 + local.z * 4.0 + 20.0)) * 0.65 + ripple(vec2(at * 1.7, high * 11.0 + 50.0)) * 0.35;
	vec3 color = mix(vec3(0.035, 0.012, 0.055), vec3(0.4, 0.14, 0.55), smoothstep(0.38, 0.75, slick));
	// Bubbles go along near the top.
	vec2 p = vec2(at * 1.6, 0.0);
	float bubble = step(0.72, chance(vec2(floor(p.x), 3.0))) * smoothstep(0.32, 0.2, length(vec2(fract(p.x) - 0.5, (high - 0.12) * 1.6 / 0.35)));
	color = mix(color, vec3(0.75, 0.5, 0.9), bubble * 0.7);
	// Bright where it pushes forward.
	color = mix(color, vec3(0.6, 0.35, 0.75), smoothstep(1.2, 0.0, front - along - high * 2.0) * 0.6);
	if (!FRONT_FACING) {
		NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	}
	ALBEDO = color;
	EMISSION = color * 0.3;
	ROUGHNESS = 0.25;
	SPECULAR = 0.7;
}
