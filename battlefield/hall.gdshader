shader_type spatial;
// The match hall with its lights down. What light it has is fixed, a little stronger round the table than at the seats, and
// the lamp over the table spills some on what is near. It costs no light source.
render_mode unshaded, fog_disabled;
#include "res://battlefield/noise.gdshaderinc"

uniform vec3 paint : source_color = vec3(0.5);
uniform float glow = 0.0;
// 1 for flags and banners, whose folds would hardly show in so little light.
uniform float cloth = 0.0;
// What it is made of: 1 polished wood, 2 carpet, 3 polished metal, 0 the rest.
uniform float stuff = 0.0;
// Where the lamp is, and how bright in w.
uniform vec4 lamp = vec4(0.0);
uniform vec3 lamp_color = vec3(1.0);
// 1 for those in the audience. Their instances say on which side the neighbor they whisper with sits, -1 or 1 or 0 for none,
// then a number of their own and one that both of a pair have.
uniform float alive = 0.0;
varying vec3 normal_at;
varying vec3 at;

float chance(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// Someone keeps a pose for a while, then moves to the next, -1 to 1.
float pose(float who, float beat) {
	float t = TIME / beat + who * 7.0;
	return mix(chance(floor(t) + who * 91.0), chance(floor(t) + 1.0 + who * 91.0), smoothstep(0.0, 0.14, fract(t))) * 2.0 - 1.0;
}

void vertex() {
	if (alive > 0.5) {
		float side = INSTANCE_CUSTOM.x;
		float who = INSTANCE_CUSTOM.y;
		float pair = INSTANCE_CUSTOM.z;
		// Now and then a pair put their heads together. One of them talks.
		float t = TIME / 9.0 + pair * 5.0;
		float turn = floor(t) + pair * 57.0;
		float close = abs(side) * step(chance(turn), 0.16) * smoothstep(0.0, 0.12, fract(t)) * (1.0 - smoothstep(0.86, 1.0, fract(t)));
		float talks = step(0.0, side * (chance(turn + 13.0) - 0.5));
		// The head turns on its neck.
		float yaw = mix(0.4 * pose(who + 0.6, 7.0), side * 1.1, close) * smoothstep(280.0, 299.0, VERTEX.y);
		VERTEX.xz = vec2(VERTEX.x * cos(yaw) - VERTEX.z * sin(yaw), VERTEX.x * sin(yaw) + VERTEX.z * cos(yaw));
		// The back leans from the hips, to a side and forward.
		float up = smoothstep(140.0, 290.0, VERTEX.y);
		float lean = up * mix(0.07 * pose(who, 13.0), side * (0.2 + 0.12 * talks), close);
		float bow = up * (0.06 + 0.07 * pose(who + 0.3, 17.0) + close * talks * 0.025 * sin(TIME * 6.0 + who * 9.0));
		float high = VERTEX.y - 140.0;
		VERTEX.xy = vec2(VERTEX.x * cos(lean) + high * sin(lean), 140.0 + high * cos(lean) - VERTEX.x * sin(lean));
		high = VERTEX.y - 140.0;
		VERTEX.yz = vec2(140.0 + high * cos(bow) + VERTEX.z * sin(bow), VERTEX.z * cos(bow) - high * sin(bow));
	}
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_at = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(normal_at);
	float key = 0.5 + 0.35 * n.y + 0.15 * abs(n.z);
	float pool = mix(0.34, 0.7, 1.0 - smoothstep(400.0, 1900.0, length(at.xz)));
	vec3 to = lamp.xyz - at;
	float spill = lamp.w * (0.25 + 0.75 * max(dot(n, normalize(to)), 0.0)) / (1.0 + dot(to, to) / 160000.0);
	key *= 1.0 + cloth * 0.8 * dot(n, vec3(0.75, 0.35, 0.56));
	vec3 light = key * pool * vec3(0.9, 0.92, 1.0) + spill * lamp_color;
	// A little more on faces and hands than the hall has, or nobody would see them move.
	light *= 1.0 + 0.8 * alive;
	vec3 color = paint * COLOR.rgb;
	vec3 shine = vec3(0.0);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - at);
	if (stuff > 2.5) {
		// It mirrors a dark hall with the lamp in it.
		vec3 back = reflect(-eye, n);
		color *= 0.55 + 0.6 * smoothstep(-0.5, 0.9, back.y);
		shine = paint * (pow(max(dot(back, normalize(to)), 0.0), 40.0) * 2.0 + 0.16 * pow(1.0 - abs(dot(n, eye)), 3.0));
	} else if (stuff > 1.5) {
		// Pile: it glints when seen along, and footsteps have pressed it both ways.
		float pile = grain(at * 0.35).x;
		color *= (0.72 + 0.5 * pile) * (0.88 + 0.24 * grain(at * 0.011).x) * (1.0 + 0.5 * pow(1.0 - abs(dot(n, eye)), 3.0));
	} else if (stuff > 0.5) {
		// The grain runs up a wall and along a floor or a rim. Each board has its own.
		vec3 along = abs(n.y) > 0.6 ? at.zxy : at;
		along.xz *= 0.055;
		along.y *= 0.0045;
		float warp = grain(along * vec3(0.5, 1.0, 0.5)).x;
		float ring = 0.5 + 0.5 * sin((along.x + along.z) * 4.0 + warp * 14.0);
		float pore = grain(along * vec3(14.0, 9.0, 14.0)).x;
		color *= 0.76 + 0.2 * ring + 0.24 * pore;
		vec3 back = reflect(-eye, normalize(n + 0.02 * (pore - 0.5)));
		shine = lamp_color * (lamp.w > 0.0 ? 0.35 : 0.0) * pow(max(dot(back, normalize(to)), 0.0), 60.0) + 0.05 * pow(1.0 - abs(dot(n, eye)), 4.0);
	} else if (alive > 0.5 || cloth > 0.5) {
		color *= 0.86 + 0.28 * grain(at * 0.5).x;
	}
	ALBEDO = color * mix(light, vec3(1.5), glow) + shine * (1.0 - glow);
}
