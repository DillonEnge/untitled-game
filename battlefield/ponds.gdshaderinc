// The ponds on the +X half, as in Air.pond_spots(): the middle, and the full radius in y. The other half mirrors them.
uniform vec3 ponds[3];

// As Air.pond_at(): 0 in the middle of a pond, 1 on its uneven edge, and 9 away from all of them.
float pond_at(vec2 p) {
	for (int i = 0; i < 3; i++) {
		vec2 off = vec2(abs(p.x), p.y) - ponds[i].xz;
		float far = length(off);
		if (far < ponds[i].y * 1.25) {
			float turn = atan(off.y, off.x);
			float salt = ponds[i].x * 0.13 + ponds[i].z * 0.07;
			return far / (ponds[i].y * (0.78 + 0.12 * sin(turn * 2.0 + salt) + 0.07 * sin(turn * 3.0 + salt * 1.7) + 0.03 * sin(turn * 5.0 + salt * 2.3)));
		}
	}
	return 9.0;
}
