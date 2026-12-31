shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, blend_premul_alpha, fog_disabled;

// Draws Air's grid as clouds and fog. Red is cloud and green is fog, both halved. Blue is how hard it rains.
// The numbers and heights match thickness() in air.gd. Noise only shapes air too thin to hide anything.
uniform sampler2D air_old : filter_linear, repeat_disable;
uniform sampler2D air_new : filter_linear, repeat_disable;
uniform float blend = 1.0;
uniform sampler3D puff : filter_linear, repeat_enable;
// The wind each swirl makes at full strength, two swirls to a picture. With swirls they add up to wind_at(), for far less work.
uniform sampler2D gust_a : filter_linear, repeat_disable;
uniform sampler2D gust_b : filter_linear, repeat_disable;
// How long the wind carries a puff before a new one takes its place, in seconds.
const float RIDE = 14.0;
// Which cells rain can fall through. AirView marks them with room to spare.
uniform sampler2D busy : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// Where the light comes from.
uniform vec3 lamp = vec3(0.0, 360.0, 0.0);
uniform float day = 1.0;
// Where lightning lights the cloud from inside, and how hard in w.
uniform vec4 strike = vec4(0.0);
uniform int steps = 24;
// Where the lowest air worth drawing starts: the ground with fog about, or the cloud base without.
uniform float low = 0.0;
// False when there is no fog on the whole table.
uniform bool misty = true;
// They thin out at the end of a match, so nothing hides the heart that stops.
uniform float thin = 0.0;
// The glass case round each heart: where along the table, and whether it is whole. The air behind one is drawn before its glass and
// the air before one after it, or the clouds behind would cover the glass. behind is on in the picture that comes first.
uniform vec4 cases = vec4(0.0);
uniform bool behind = false;
const vec3 CASE = vec3(9.5, 16.0, 13.5);
const vec3 SIZE = vec3(270.0, 60.0, 144.0);
// Where clouds begin, and where fog ends. Between them there is only rain.
const float CLOUD_LOW = 38.0;
const float FOG_TOP = 16.0;
const float CLOUD_THICK = 0.48;
const float FOG_THICK = 0.2;
varying vec3 world;
#include "res://battlefield/wind.gdshaderinc"

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// How far the wind has carried the puffs here: two sets, since one that rode for ever would be torn to threads. Each fades out
// before it starts over.
void ride(vec2 uv, out vec2 a, out vec2 b) {
	vec4 ga = texture(gust_a, uv) * swirls.xxyy;
	vec4 gb = texture(gust_b, uv) * swirls.zzww;
	vec2 wind = ga.xy + ga.zw + gb.xy + gb.zw;
	vec2 turn = fract(TIME / RIDE + vec2(0.0, 0.5));
	a = wind * (turn.x - 0.5) * RIDE;
	b = wind * (turn.y - 0.5) * RIDE + 41.0;
}

vec2 grid(vec3 p) {
	// The edges of the grid's round patches are torn a little, by less than the width of a cell.
	vec2 torn = texture(puff, vec3(p.x, p.y * 1.5, p.z) * 0.009).bb - texture(puff, vec3(p.z, p.y * 1.5, p.x) * 0.013 + 0.5).br;
	vec2 uv = (p.xz + torn * 26.0) / (SIZE.xz * 2.0) + 0.5;
	return mix(texture(air_old, uv).rg, texture(air_new, uv).rg, blend) * 2.0;
}

// How full of cloud this place is, 0 to 1. c is the cloud of the grid here, and a and b are from ride(). grown is how far each of
// the two sets of puffs has risen: one sinks back while the other swells, as real heaps do, so neither is ever a blur of both.
float heap(vec3 p, float c, vec2 a, vec2 b, vec2 grown, bool close) {
	float h = (p.y - CLOUD_LOW) / (SIZE.y - CLOUD_LOW);
	if (c <= 0.0 || h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	vec3 pa = vec3(p.x - a.x, p.y, p.z - a.y);
	vec3 pb = vec3(p.x - b.x, p.y, p.z - b.y);
	// The heaps are 35 m wide. Less cloud makes fewer of them, not lower ones: a thin sheet would look like a pancake.
	vec3 wide = vec3(0.0071, 0.002, 0.0071);
	float tower = max(texture(puff, pa * wide).r * grown.x, texture(puff, pb * wide).r * grown.y);
	float full = smoothstep(0.0, 0.6, c);
	float x = clamp((tower - mix(0.8, -0.35, full)) / 0.6, 0.0, 1.0);
	float d = x * (2.0 - x) * mix(0.75, 1.02, full) - h;
	if (d <= 0.0) {
		return 0.0;
	}
	// Smaller heaps on the big ones, and smaller ones on those.
	float which = grown.x / (grown.x + grown.y);
	float lump = mix(texture(puff, pb * 0.017 + 0.37).r, texture(puff, pa * 0.017).r, which);
	d -= (1.0 - lump) * 0.42;
	if (close && d > 0.0 && d < 0.35) {
		vec3 rise = vec3(0.0, TIME * 0.02, 0.0);
		float fine = mix(texture(puff, pb * 0.045 - rise).g, texture(puff, pa * 0.045 - rise).g, which);
		d -= (1.0 - fine) * 0.16 * (1.0 - d / 0.35);
	}
	// The foot is flat and soft.
	return smoothstep(0.0, 0.2, d) * smoothstep(0.0, 0.12, h + 0.05 * lump);
}

float mist(vec3 p, float g, vec2 a) {
	vec3 at = vec3(p.x - a.x, p.y + TIME * 0.8, p.z - a.y);
	float n = 0.62 * texture(puff, at * 0.006).b + 0.38 * texture(puff, at * 0.02).b;
	float wisp = mix(0.35 + 1.3 * smoothstep(0.35, 0.65, n), 1.0, smoothstep(0.3, 0.7, g));
	// It ends in swells and hollows, never in a line.
	float swell = (texture(puff, vec3(at.x * 0.0071, TIME * 0.01, at.z * 0.0071)).r - 0.45) * 13.0;
	return FOG_THICK * g * (1.0 - smoothstep(5.0, FOG_TOP, p.y - swell)) * (1.0 - smoothstep(FOG_TOP - 4.0, FOG_TOP, p.y)) * wisp;
}

// The curtain of rain under a cloud, leaning with the wind. It dims what is behind it but never hides it, so it has no part in sight.
float curtain(vec3 p) {
	if (p.y > BASE || texture(busy, p.xz / (SIZE.xz * 2.0) + 0.5).r < 0.5) {
		return 0.0;
	}
	vec2 lean = wind_at(p.xz) * LEAN;
	vec2 from = p.xz - lean * (BASE - p.y);
	float pour = texture(air_new, from / (SIZE.xz * 2.0) + 0.5).b;
	if (pour < 0.02) {
		return 0.0;
	}
	// Bands that fall: narrow across, long down.
	float band = texture(puff, vec3(from.x * 0.022, p.y * 0.006 + TIME * 0.22, from.y * 0.022)).b;
	return pour * pour * (0.25 + 1.6 * smoothstep(0.38, 0.62, band));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 dir = normalize(world - eye);
	vec3 lo = (vec3(-SIZE.x, low, -SIZE.z) - eye) / dir;
	vec3 hi = (SIZE - eye) / dir;
	vec3 a = min(lo, hi);
	vec3 b = max(lo, hi);
	float start = max(0.0, max(a.x, max(a.y, a.z)));
	float end = min(b.x, min(b.y, b.z));
	vec4 solid = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depth_tex, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	end = min(end, length(solid.xyz / solid.w));
	vec2 through = vec2(1e6, -1.0);
	for (int i = 0; i < 2; i++) {
		if ((i == 0 ? cases.y : cases.w) > 0.5) {
			vec3 middle = vec3(i == 0 ? cases.x : cases.z, 16.5, 0.0);
			vec3 one = (middle - CASE - eye) / dir;
			vec3 two = (middle + CASE - eye) / dir;
			vec3 near = min(one, two);
			vec3 far = max(one, two);
			vec2 part = vec2(max(max(near.x, near.y), near.z), min(min(far.x, far.y), far.z));
			if (part.x < part.y && part.y > 0.0 && part.x < through.x) {
				through = part;
			}
		}
	}
	if (behind) {
		if (through.y < 0.0) {
			discard;
		}
		start = max(start, through.y);
	} else if (through.y > 0.0) {
		end = min(end, max(through.x, 0.0));
	}
	float span = max(0.0, end - start);
	// Uneven first steps hide the layers. They change with every picture, so the eye sees them as smooth and not as grain.
	vec2 speck = FRAGCOORD.xy + 5.588238 * mod(floor(TIME * 120.0), 64.0);
	float shift = fract(52.9829189 * fract(dot(speck, vec2(0.06711056, 0.00583715))));
	// Long flat views take short steps near the eye and long ones far off.
	float bend = 1.0 + smoothstep(60.0, 200.0, span);
	// The part of the way between cloud and fog takes few steps, so those two keep theirs. enter and leave are where it lies.
	vec2 gap = (vec2(CLOUD_LOW, misty ? FOG_TOP : low) - eye.y) / dir.y - start;
	float enter = clamp(min(gap.x, gap.y), 0.0, span);
	float leave = clamp(max(gap.x, gap.y), 0.0, span);
	float saved = (leave - enter) * 0.7;
	float walk = span - saved;
	// Night, then a low lamp, then full day.
	float low_lamp = smoothstep(0.0, 0.35, day);
	float full = smoothstep(0.35, 1.0, day);
	vec3 bright = mix(mix(vec3(0.22, 0.27, 0.42), vec3(0.98, 0.62, 0.38), low_lamp), vec3(1.0, 0.97, 0.91), full);
	vec3 dark = mix(mix(vec3(0.10, 0.12, 0.21), vec3(0.38, 0.29, 0.34), low_lamp), vec3(0.50, 0.53, 0.59), full);
	float left = 1.0;
	float from = 0.0;
	vec3 col = vec3(0.0);
	float rain = 0.0;
	// What the match counts as lost sight along this line, whatever shape the cloud is drawn in.
	float lost = 0.0;
	float first = 1.0 - abs(2.0 * fract(TIME / RIDE) - 1.0);
	vec2 grown = smoothstep(0.0, 1.0, min(vec2(1.0), 2.0 * vec2(first, 1.0 - first)));
	// Cloud glows round the lamp, and a little away from it.
	float facing = dot(dir, normalize(lamp - eye - dir * start));
	float glow = 0.75 + 0.9 * pow(max(0.0, facing), 6.0) + 0.15 * max(0.0, -facing);
	for (int i = 0; i < steps && (left > 0.03 || lost < 2.2) && span > 0.0; i++) {
		float to = walk * pow((float(i) + 1.0) / float(steps), bend);
		to += to > enter ? min((to - enter) / 0.3 * 0.7, saved) : 0.0;
		vec3 p = eye + dir * (start + mix(from, to, shift));
		float pace = to - from;
		from = to;
		rain += curtain(p) * pace * left;
		if (p.y <= CLOUD_LOW && (!misty || p.y >= FOG_TOP)) {
			continue;
		}
		if (p.y > CLOUD_LOW) {
			// From the middle of the step and the plain grid, as the match does it, or its edge would be grain.
			vec3 m = eye + dir * (start + to - 0.5 * pace);
			vec2 at = m.xz / (SIZE.xz * 2.0) + 0.5;
			float dense = max(0.0, mix(texture(air_old, at).r, texture(air_new, at).r, blend) * 2.0 - 0.15);
			lost += CLOUD_THICK * dense * pace * smoothstep(CLOUD_LOW, CLOUD_LOW + 3.0, m.y) * (1.0 - smoothstep(6.0, 10.0, m.y - CLOUD_LOW - 10.0 * min(1.0, dense)));
			// Nothing more to draw, but whether it blocks sight still has to be known.
			if (left <= 0.03) {
				continue;
			}
		}
		vec2 air = grid(p);
		float c = max(0.0, air.r - 0.15);
		if (p.y < CLOUD_LOW ? air.g <= 0.0 : c <= 0.0) {
			continue;
		}
		vec2 wa;
		vec2 wb;
		ride(p.xz / (SIZE.xz * 2.0) + 0.5, wa, wb);
		vec3 shine;
		float thick;
		if (p.y < CLOUD_LOW) {
			thick = mist(p, air.g, wa);
			lost += thick * pace;
			shine = mix(dark, bright, exp(-thick * 14.0));
		} else {
			float d = heap(p, c, wa, wb, grown, true);
			// Between the heaps of a solid cloud lies a lower deck, because the match says that nobody sees through there.
			float deck = 0.0;
			if (c > 0.12 && d < 0.5) {
				float rough = texture(puff, vec3(p.x - wa.x, p.y * 2.0, p.z - wa.y) * 0.017).r;
				deck = 0.4 * smoothstep(0.12, 0.6, c) * smoothstep(0.0, 4.0, p.y - CLOUD_LOW) * (1.0 - smoothstep(1.0, 5.0, p.y - CLOUD_LOW - 9.0 * rough * min(1.0, c + 0.3)));
			}
			thick = max(d * 0.4 * smoothstep(0.0, 0.4, c), deck);
			if (thick <= 0.0) {
				continue;
			}
			// Light comes in through the cloud between here and the lamp.
			// It always comes a little from
			// one side, or a lamp straight above would light every heap flat.
			vec3 way = normalize(normalize(lamp - p) + vec3(-0.55, 0.0, -0.35));
			float shade = 0.0;
			float gone = 0.0;
			for (int k = 0; k < 3; k++) {
				float reach = 1.6 * pow(2.4, float(k));
				vec3 q = p + way * (gone + reach * 0.5);
				gone += reach;
				shade += heap(q, c, wa, wb, grown, false) * reach;
			}
			// Straight through, and what is left after it has bounced about inside.
			float lit = 0.8 * exp(-shade * 0.3) + 0.2 * exp(-shade * 0.05);
			float h = (p.y - CLOUD_LOW) / (SIZE.y - CLOUD_LOW);
			float heavy = smoothstep(0.7, 1.2, c);
			vec3 sky = dark * mix(0.4, 0.85, h * h) * mix(1.0, 0.6, heavy)
					* (0.45 + 1.1 * texture(puff, vec3(p.x - wa.x, p.y, p.z - wa.y) * 0.011).b);
			shine = sky + bright * lit * glow * mix(1.4, 0.95, heavy);
		}
		if (strike.w > 0.0) {
			vec3 off = p - strike.xyz;
			shine += vec3(0.8, 0.87, 1.0) * strike.w * exp(-dot(off, off) / 1200.0);
		}
		float part = 1.0 - exp(-thick * pace);
		col += left * part * shine;
		left *= 1.0 - part;
	}
	// What blocks sight in the match is always solid, and what does not is never quite: whoever can be reached can be made out.
	float solidity = min(max(min(1.0, (1.0 - left) / 0.96), smoothstep(1.6, 2.2, lost)), mix(0.7, 1.0, smoothstep(1.3, 2.1, lost)));
	float veil = 0.55 * (1.0 - exp(-rain * 0.03));
	vec3 wet = mix(dark, bright, 0.35) + vec3(0.5, 0.55, 0.65) * strike.w * 0.25 * exp(-dot(world.xz - strike.xz, world.xz - strike.xz) / 20000.0);
	ALBEDO = (col / max(1.0 - left, 0.02) * solidity + wet * veil * (1.0 - solidity)) * (1.0 - thin);
	ALPHA = (solidity + veil * (1.0 - solidity)) * (1.0 - thin);
}
