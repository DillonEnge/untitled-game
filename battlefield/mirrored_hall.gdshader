shader_type sky;
// What metal and polish mirror: the dim hall, its panels of light, and the glow of the table below. Nobody sees it directly.

float band(float x, float middle, float half_wide, float soft) {
	return 1.0 - smoothstep(half_wide - soft, half_wide + soft, abs(x - middle));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 color = mix(vec3(0.05, 0.045, 0.04), vec3(0.1, 0.115, 0.15), smoothstep(-0.2, 0.6, d.y));
	// Warm wood behind the players, and the pale pillars.
	color += vec3(0.07, 0.04, 0.02) * band(d.y, 0.1, 0.3, 0.2) * smoothstep(0.5, 0.9, abs(d.z));
	if (d.y > 0.05) {
		vec2 up = d.xz / d.y;
		float panels = max(band(up.y, 0.0, 0.1, 0.08), band(abs(up.y), 0.5, 0.1, 0.08)) * band(up.x, 0.0, 1.0, 0.1);
		panels = max(panels, band(abs(up.x), 1.5, 0.12, 0.08) * band(up.y, 0.0, 1.2, 0.1));
		color += vec3(1.5, 1.4, 1.2) * panels;
		// The lamp.
		color += vec3(5.0, 4.6, 4.0) * smoothstep(0.96, 0.995, dot(d, normalize(vec3(0.35, 0.9, 0.1))));
	}
	COLOR = color;
}
