// The picture that mirror_view.gd draws from under the ground, looking up. It is flipped left to right.
uniform sampler2D mirror : source_color, filter_linear, repeat_disable;
uniform bool mirror_on = false;

// What a flat surface shows at this place on the screen. bend is how far waves push it aside.
vec3 mirrored(vec2 screen, vec2 bend, vec3 otherwise) {
	return mirror_on ? texture(mirror, clamp(vec2(1.0 - screen.x, screen.y) + bend, vec2(0.002), vec2(0.998))).rgb : otherwise;
}
