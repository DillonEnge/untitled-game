// The wind of air.gd, for shaders: the same swirls and the same numbers. AirView sets swirls.
uniform vec4 swirls = vec4(0.0);
const vec2 HALF = vec2(270.0, 144.0);
const float WIND = 14.0;
// How far the wind pushes rain sideways for each meter it falls, for each meter a second of wind. RAIN_LAG in air.gd over the cloud's height.
const float LEAN = 0.0275;
const float BASE = 40.0;

float stream(vec2 p) {
	return sin(PI * p.x) * (swirls.x * sin(PI * p.y) + swirls.z * sin(TAU * p.y)) + sin(TAU * p.x) * (swirls.y * sin(PI * p.y) + swirls.w * sin(TAU * p.y));
}

vec2 wind_at(vec2 at) {
	vec2 p = clamp(at / (HALF * 2.0) + 0.5, 0.0, 1.0);
	float here = stream(p);
	vec2 slope = vec2(stream(p + vec2(0.0, 0.01)) - here, here - stream(p + vec2(0.01, 0.0)));
	return slope * 100.0 / HALF.yx * WIND / 6.0 * HALF.y / PI;
}

// Where buildings stand. It is dry under a roof.
uniform vec2 roofs[8];

bool dry(vec3 at) {
	for (int i = 0; i < 8; i++) {
		vec2 off = abs(at.xz - roofs[i]);
		if (off.x < 4.0 && off.y < 3.0 && at.y < 4.5) {
			return true;
		}
	}
	return false;
}
