// Value noise in space, 0 to 1, with its slope in yzw.
float speck(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1137, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z * 17.0);
}

vec4 grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec3 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	float a = speck(i);
	float b = speck(i + vec3(1.0, 0.0, 0.0));
	float c = speck(i + vec3(0.0, 1.0, 0.0));
	float d = speck(i + vec3(1.0, 1.0, 0.0));
	float e = speck(i + vec3(0.0, 0.0, 1.0));
	float g = speck(i + vec3(1.0, 0.0, 1.0));
	float h = speck(i + vec3(0.0, 1.0, 1.0));
	float k = speck(i + vec3(1.0));
	vec3 one = vec3(b - a, c - a, e - a);
	vec3 two = vec3(a - b - c + d, a - c - e + h, a - b - e + g);
	float three = -a + b + c - d + e - g - h + k;
	float value = a + one.x * u.x + one.y * u.y + one.z * u.z + two.x * u.x * u.y + two.y * u.y * u.z + two.z * u.z * u.x + three * u.x * u.y * u.z;
	return vec4(value, du * (one + two.xyz * u.yzx + two.zxy * u.zxy + three * u.yzx * u.zxy));
}

// Stones lying side by side, one in each square. x is how high this point is on its stone, 0 in the gaps, and y is the stone's own shade, 0 to 1.
vec2 stones(vec2 p) {
	vec2 cell = floor(p);
	float first = 9.0;
	float second = 9.0;
	float shade = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 at_cell = cell + vec2(float(x), float(y));
			vec2 off = at_cell + 0.15 + 0.7 * vec2(speck(vec3(at_cell, 3.0) + 400.0), speck(vec3(at_cell, 11.0) + 400.0)) - p;
			float far = dot(off, off);
			if (far < first) {
				second = first;
				first = far;
				shade = speck(vec3(at_cell, 23.0) + 400.0);
			} else {
				second = min(second, far);
			}
		}
	}
	return vec2(smoothstep(0.0, 0.35, sqrt(second) - sqrt(first)), shade);
}
