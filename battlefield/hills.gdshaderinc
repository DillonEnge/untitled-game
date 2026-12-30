// The height of the hills, as in Rules.ground(). war_view.gd fills the picture: one point for each corner of the net.
uniform sampler2D hill_map : filter_nearest, repeat_disable, hint_default_black;

float hill_at(vec2 p) {
	vec2 grid = clamp((p + vec2(270.0, 144.0)) / 4.0, vec2(0.0), vec2(134.999, 71.999));
	ivec2 cell = ivec2(grid);
	vec2 inside = grid - vec2(cell);
	float near = texelFetch(hill_map, cell, 0).r;
	float far = texelFetch(hill_map, cell + ivec2(1), 0).r;
	if (inside.x > inside.y) {
		float side = texelFetch(hill_map, cell + ivec2(1, 0), 0).r;
		return near + (side - near) * inside.x + (far - side) * inside.y;
	}
	float side = texelFetch(hill_map, cell + ivec2(0, 1), 0).r;
	return near + (side - near) * inside.y + (far - side) * inside.x;
}
