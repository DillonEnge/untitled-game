// Living tissue. The light goes into it: it wraps past the edge of the shade in red, comes through thin parts from behind,
// and catches the outline. The renderer has no subsurface scattering of its own, so this works it out for each light.
// It takes no shadows, because its own would cut off the light that comes through.
uniform vec3 paint : source_color = vec3(0.95, 0.2, 0.45);
// The color of the light that has been through it, and how much gets through.
uniform vec3 under : source_color = vec3(1.0, 0.12, 0.1);
uniform float thin = 0.35;
// Light from inside, in time with the heart.
uniform float beat = 0.0;

// How much it shines, like anything damp.
varying float gloss;

void fragment() {
#ifdef GROWS
	if (along > grown) {
		discard;
	}
#endif
	ALBEDO = paint;
	ROUGHNESS = 0.6;
	gloss = 0.5;
#ifdef FACE
	vec4 skin = tone(paint, spot, COLOR.rgb);
	ALBEDO = skin.rgb;
	gloss = skin.w;
	// Pores, which only show close up.
	float fine = 1.0 - smoothstep(0.15, 0.5, length(fwidth(spot)) * 1.7);
	if (fine > 0.0) {
		vec3 bump = grain(spot * 1.9).yzw * 0.05 + grain(spot * 0.6).yzw * 0.02;
		NORMAL = normalize(NORMAL - fine * mat3(VIEW_MATRIX) * (MODEL_NORMAL_MATRIX * bump));
	}
#endif
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = under * beat * (0.12 + 0.6 * facing * facing);
}

void light() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float toward = dot(NORMAL, LIGHT);
	vec3 wrap = 0.15 * thin + 1.3 * thin * under;
	vec3 lit = clamp((toward + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0, 1.0);
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.4)), 0.0, 1.0), 2.5);
	float outline = pow(1.0 - facing, 3.5) * clamp(toward + 0.6, 0.0, 1.0);
	// Fading light turns red, because the red goes deepest.
	DIFFUSE_LIGHT += (lit * mix(under, vec3(1.0), smoothstep(-0.1, 0.7, toward)) + under * thin * 2.0 * through + 0.45 * outline) * LIGHT_COLOR * ATTENUATION / PI;
	// Two highlights, a wide soft one and a small wet one.
	float half_way = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	SPECULAR_LIGHT += gloss * (0.1 * pow(half_way, 14.0) + 0.14 * pow(half_way, 60.0)) * (0.4 + 0.6 * pow(1.0 - facing, 2.0)) * smoothstep(0.0, 0.2, toward) * LIGHT_COLOR * ATTENUATION;
}
