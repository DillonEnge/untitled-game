shader_type spatial;
// The wall of the pipe: clear from the front, and its owner's color toward the edges.
render_mode depth_draw_never, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.5);

void fragment() {
	float slant = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(tint, vec3(1.0), 0.25);
	ALPHA = 0.16 + 0.6 * slant * slant;
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	RIM = 0.5;
}
